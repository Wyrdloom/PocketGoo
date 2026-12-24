//! Goo Marble: somebody who tips with care gets out of every maze with all its sparks, and somebody who tips as far as it goes
//! falls much more.

mod common;
use common::{open, press_spot, read};
use fabric_engine_web::{Player, PointerPhase::{Down, Move, Up}};
use serde_json::{Value, json};
use std::collections::{HashMap, VecDeque};

const WIDE: f64 = 1.5;
type Cell = (usize, i64, i64);

fn content(name: &str) -> Value {
    let game: Value = serde_json::from_str(&read("goo-marble", "game.json")).unwrap();
    game["content"][name].clone()
}
fn number(of: &Value, name: &str) -> f64 {
    of[name].as_f64().unwrap_or_else(|| panic!("{name} is {}", of[name]))
}
/// A game in the maze with that number.
fn at_maze(n: usize, seed: u64) -> Player {
    let mut game = open("goo-marble", 0, seed).unwrap();
    let told: Vec<String> = content("tale").as_object().unwrap().keys().cloned().collect();
    let stars = vec![1; n.saturating_sub(1).min(16)];
    game.act(&json!(["set", { "told": told, "trek": { "screen": "map", "page": 0, "level": 1, "reached": n, "stars": stars, "day": 0 } }])).unwrap();
    press_spot(&mut game, "play");
    assert_eq!(game.state()["trek"]["level"], n);
    game
}

#[derive(Clone, Copy)]
struct Ferry {
    floor: usize,
    from: [f64; 2],
    to: [f64; 2],
    size: [f64; 2],
    every: f64,
}
impl Ferry {
    /// Where its middle is, in rows and columns.
    fn at(&self, time: f64) -> [f64; 2] {
        let part = 0.5 - 0.5 * (time / self.every * std::f64::consts::TAU).cos();
        [self.from[0] + (self.to[0] - self.from[0]) * part, self.from[1] + (self.to[1] - self.from[1]) * part]
    }
    /// Whether some of it comes to a square.
    fn comes_to(&self, (f, r, c): Cell) -> bool {
        let near = |i: usize, v: i64| v as f64 > self.from[i].min(self.to[i]) - self.size[i] / 2.0 - 0.4 && (v as f64) < self.from[i].max(self.to[i]) + self.size[i] / 2.0 + 0.4;
        f == self.floor && near(0, r) && near(1, c)
    }
}
#[derive(Clone, Copy, Debug)]
enum Go {
    Roll,
    Drop,
    Ferry(usize),
}

struct Maze {
    floors: Vec<Vec<Vec<char>>>,
    ferries: Vec<Ferry>,
    rails: bool,
    hubs: Vec<Cell>,
    middle: f64,
}
impl Maze {
    fn new(state: &Value) -> Self {
        let maze = &state["maze"];
        let floors: Vec<Vec<Vec<char>>> = maze["floors"].as_array().unwrap().iter().map(|f| f.as_array().unwrap().iter().map(|r| r.as_str().unwrap().chars().collect()).collect()).collect();
        let ferries = maze["moves"].as_array().unwrap().iter().map(|m| {
            let v: Vec<f64> = m.as_array().unwrap().iter().map(|v| v.as_f64().unwrap()).collect();
            let half = [(v[4] - 1.0) / 2.0, (v[3] - 1.0) / 2.0];
            Ferry { floor: v[0] as usize, from: [v[1] + half[0], v[2] + half[1]], to: [v[5] + half[0], v[6] + half[1]], size: [v[4], v[3]], every: v[7] }
        }).collect();
        Self { floors, ferries, rails: maze["rails"] != 0, hubs: maze["arms"].as_array().unwrap().iter().map(|a| (a[0].as_u64().unwrap() as usize, a[1].as_i64().unwrap(), a[2].as_i64().unwrap())).collect(), middle: number(state, "wide_c") }
    }
    fn letter(&self, (f, r, c): Cell) -> char {
        usize::try_from(r).ok().and_then(|r| self.floors.get(f)?.get(r)?.get(usize::try_from(c).ok()?).copied()).unwrap_or(' ')
    }
    fn all(&self, letter: char) -> Vec<Cell> {
        let mut out = Vec::new();
        for (f, rows) in self.floors.iter().enumerate() { for (r, row) in rows.iter().enumerate() { for (c, s) in row.iter().enumerate() { if *s == letter { out.push((f, r as i64, c as i64)); } } } }
        out
    }
    fn near(&self, state: &Value) -> Cell {
        let b = &state["ball"];
        let f = (0..self.floors.len()).find(|f| number(b, "y") > -(*f as f64) * 3.2 - 0.3).unwrap_or(self.floors.len() - 1);
        (f, (number(b, "z") / WIDE).round() as i64, (number(b, "x") / WIDE + self.middle).round() as i64)
    }
    /// The squares to roll over to get somewhere, each with how it's reached.
    fn way(&self, from: Cell, to: Cell, open: bool) -> Option<Vec<(Cell, Go)>> {
        let stands = |at: Cell| !matches!(self.letter(at), ' ' | '=' | '#' | 'o') && (open || self.letter(at) != 'D') && !self.hubs.contains(&at);
        let mut before: HashMap<Cell, (Cell, Go)> = HashMap::new();
        let mut next = VecDeque::from([from]);
        while let Some(at) = next.pop_front() {
            if at == to {
                let mut way = Vec::new();
                let mut at = at;
                while at != from { let (b, how) = before[&at]; way.push((at, how)); at = b; }
                way.reverse();
                return Some(way);
            }
            let (f, r, c) = at;
            let mut steps = Vec::new();
            for (dr, dc) in [(-1, 0), (1, 0), (0, -1), (0, 1)] {
                let there = (f, r + dr, c + dc);
                // (Nobody rolls against the arrows)
                let against = |s: char| matches!((s, dr, dc), ('>', 0, -1) | ('<', 0, 1) | ('^', 1, 0) | ('v', -1, 0));
                if stands(there) && !against(self.letter(there)) && !against(self.letter(at)) { steps.push((there, Go::Roll)); }
                let below = (f + 1, r + dr, c + dc);
                if (self.letter(there) == '=' || !self.rails && self.letter(there) == ' ') && f + 1 < self.floors.len() && stands(below) { steps.push((below, Go::Drop)); }
                for (i, ferry) in self.ferries.iter().enumerate() {
                    if !ferry.comes_to(there) || stands(there) { continue; }
                    for (f2, rows) in self.floors.iter().enumerate().filter(|(f2, _)| *f2 == f) {
                        for r2 in 0..rows.len() as i64 { for c2 in 0..rows[0].len() as i64 {
                            let end = (f2, r2, c2);
                            if stands(end) && [(-1, 0), (1, 0), (0, -1), (0, 1)].iter().any(|(a, b)| ferry.comes_to((f2, r2 + a, c2 + b)) && !stands((f2, r2 + a, c2 + b))) { steps.push((end, Go::Ferry(i))); }
                        } }
                    }
                }
            }
            for (to, how) in steps {
                if to != from && !before.contains_key(&to) { before.insert(to, (at, how)); next.push_back(to); }
            }
        }
        None
    }
}

struct Went {
    out: bool,
    seconds: f64,
    falls: i64,
    sparks: i64,
    stars: i64,
}

/// Rolls through a maze, for its sparks first. Without care, it's tipped as far as it goes toward the next square.
fn play(mut game: Player, care: bool, most: f64) -> Went {
    let maze = Maze::new(&game.state());
    let mut seconds = 0.0;
    let mut riding = false;
    let (mut way, mut goal): (Vec<(Cell, Go)>, Option<Cell>) = (Vec::new(), None);
    let mut falls = 0;
    game.touch(1, Down, 0.5, 1.0).unwrap();
    loop {
        let state = game.state();
        let done = state["phase"] == "done";
        if done || seconds > most {
            let sparks = state["sparks"].as_array().unwrap().iter().filter(|s| s[3] == true).count() as i64;
            return Went { out: done, seconds, falls: state["falls"].as_i64().unwrap(), sparks, stars: state["won"].as_i64().unwrap() };
        }
        if state["falls"].as_i64().unwrap() != falls { falls = state["falls"].as_i64().unwrap(); goal = None; riding = false; }
        let b = &state["ball"];
        let (at, speed) = ([number(b, "z") / WIDE, number(b, "x") / WIDE + maze.middle], [number(b, "vz"), number(b, "vx")]);
        let here = maze.near(&state);
        let open = number(&state, "open") > 0.95;
        let reached = goal.is_some_and(|g| here == g && (at[0] - g.1 as f64).hypot(at[1] - g.2 as f64) < 0.3);
        if reached || goal.is_none() || way.is_empty() {
            // The closest spark that's left, then a button, then the way out
            let gone: Vec<Cell> = state["sparks"].as_array().unwrap().iter().filter(|s| s[3] == true).map(|s| (s[0].as_u64().unwrap() as usize, s[1].as_i64().unwrap(), s[2].as_i64().unwrap())).collect();
            let back = |at: Cell| maze.all('G').first().is_some_and(|g| maze.way(at, *g, true).is_some());
            let mut best: Option<(usize, Cell)> = None;
            for spark in maze.all('*').into_iter().filter(|s| !gone.contains(s) && back(*s)) {
                if let Some(w) = maze.way(here, spark, open) { let much = w.len() + 100 * spark.0 + w.iter().filter(|(_, how)| matches!(how, Go::Drop)).count() * 100; if best.is_none_or(|(n, _)| much < n) { best = Some((much, spark)); } }
            }
            let button = maze.all('B').first().copied().filter(|b| state["pressed"] != true && maze.way(here, *b, open).is_some());
            goal = match (best, button) {
                // (A door that's opening is waited for)
                _ if state["pressed"] == true && !open => None,
                (Some((n, spark)), button) if n < 100 || button.is_none() => Some(spark),
                (_, Some(button)) => Some(button),
                _ => maze.all('G').first().copied(),
            };
            way = goal.and_then(|g| maze.way(here, g, open)).unwrap_or_default();
        }
        while let Some(((_, r, c), Go::Roll)) = way.first().copied() {
            // On to the next square once it's over this one
            if way.len() > 1 && (at[0] - r as f64).hypot(at[1] - c as f64) < if care { 0.22 } else { 0.4 } { way.remove(0); } else { break; }
        }
        let mut to = [0.0, 0.0];
        let (mut quick, mut along) = (1.0, [0.0, 0.0]);
        if let Some((cell, how)) = way.first().copied() {
            to = [cell.1 as f64, cell.2 as f64];
            match how {
                Go::Roll => if (at[0] - to[0]).hypot(at[1] - to[1]) > 1.5 { goal = None; },
                Go::Drop => if here.0 == cell.0 { way.remove(0); },
                Go::Ferry(i) => {
                    // It waits at the edge, rolls on when the ferry is beside it, and off when that's at the other side
                    let ferry = maze.ferries[i];
                    let now = ferry.at(number(&state, "time"));
                    let soon = ferry.at(number(&state, "time") + 0.05);
                    let gap = |from: [f64; 2]| (0..2).map(|k| ((from[k] - now[k]).abs() - ferry.size[k] / 2.0).max(0.0)).fold(0.0, |a, b| a + b);
                    let floor = [here.1 as f64, here.2 as f64];
                    let on = (at[0] - now[0]).abs() < ferry.size[0] / 2.0 + 0.1 && (at[1] - now[1]).abs() < ferry.size[1] / 2.0 + 0.1 && maze.letter(here) == ' ';
                    if on { riding = true; }
                    let still = (soon[0] - now[0]).hypot(soon[1] - now[1]) < 0.05;
                    if riding { if gap(to) > 0.62 { to = now; along = [0, 1].map(|k| (soon[k] - now[k]) / 0.05 * WIDE); } else { quick = 1.5; } } else if gap(floor) < 0.62 && (still || gap(at) == 0.0) { to = now; quick = 1.5; } else { to = floor; }
                    if riding && maze.letter(here) != ' ' { riding = false; way.remove(0); }
                }
            }
        }
        let far = [to[0] - at[0], to[1] - at[1]];
        let tip: [f64; 2] = if care {
            let long = far[0].hypot(far[1]).max(0.01);
            let pace = (long * 3.0).min(2.2) * quick;
            std::array::from_fn(|i| ((far[i] / long * pace + along[i] - speed[i]) * 0.55).clamp(-1.0, 1.0))
        } else {
            let long = far[0].hypot(far[1]).max(0.01);
            far.map(|v| v / long)
        };
        game.touch(1, Move, 0.5 + 0.2 * tip[1] as f32, 1.0 + 0.2 * tip[0] as f32).unwrap();
        if std::env::var("TRACE").is_ok() { println!("{seconds:.2} at {at:.2?} y {:.2} v {speed:.1?} to {to:.2?} {:?} riding {riding} ferries {:.2?} tip {tip:.1?} {}", number(b, "y"), way.first(), maze.ferries.iter().map(|f| f.at(number(&state, "time"))).collect::<Vec<_>>(), state["phase"]); }
        game.frame(0.033).unwrap();
        common::moment(&game);
        seconds += 0.033;
    }
}

#[test]
#[ignore = "It only prints one maze"]
fn one_maze() {
    play(at_maze(std::env::var("MAZE").unwrap().parse().unwrap(), 1), true, 40.0);
}

fn at_once<T: Send>(jobs: usize, job: impl Fn(usize) -> T + Sync) -> Vec<T> {
    let job = &job;
    std::thread::scope(|scope| {
        let runs: Vec<_> = (0..4).map(|k| scope.spawn(move || (k..jobs).step_by(4).map(|i| (i, job(i))).collect::<Vec<_>>())).collect();
        let mut all: Vec<(usize, T)> = runs.into_iter().flat_map(|run| run.join().unwrap()).collect();
        all.sort_by_key(|(i, _)| *i);
        all.into_iter().map(|(_, t)| t).collect()
    })
}

#[test]
#[ignore = "It only prints how each maze goes"]
fn how_each_maze_goes() {
    let began = std::time::Instant::now();
    let to: usize = std::env::var("MAZES").ok().and_then(|v| v.parse().ok()).unwrap_or(40);
    let all = at_once(to, |i| (play(at_maze(i + 1, 1), true, 240.0), play(at_maze(i + 1, 1), false, 90.0)));
    for (i, (well, badly)) in all.iter().enumerate() {
        println!("{:2} {:24} care: {} {:.0} s, {} falls, {} sparks | none: {} {:.0} s, {} falls, {} sparks, {} stars", i + 1, at_maze(i + 1, 1).state()["maze"]["name"], if well.out { "out" } else { "STILL IN" }, well.seconds, well.falls, well.sparks, badly.out, badly.seconds, badly.falls, badly.sparks, badly.stars);
    }
    println!("{:?}", began.elapsed());
}

#[test]
fn care_gets_out_of_every_maze_and_tipping_as_far_as_it_goes_falls_more() {
    let all = at_once(26, |i| (play(at_maze(i + 1, 1), true, 240.0), play(at_maze(i + 1, 1), false, 40.0)));
    let (mut well, mut badly) = (0.0, 0.0);
    for (i, (care, none)) in all.iter().enumerate() {
        assert!(care.out && care.sparks == 3, "maze {} isn't done after {:.0} s, with {} falls and {} sparks", i + 1, care.seconds, care.falls, care.sparks);
        well += care.falls as f64 / care.seconds;
        badly += none.falls as f64 / none.seconds;
    }
    // The first two have rails all round, to learn in. In the rest, somebody who doesn't slow down is worse off
    let as_good: Vec<usize> = (2..all.len()).filter(|i| all[*i].1.stars >= 3).map(|i| i + 1).collect();
    println!("three stars without care: {as_good:?}");
    assert!(as_good.len() <= 3, "no care is as good in mazes {as_good:?}");
    let three = all.iter().filter(|(care, _)| care.stars == 3).count();
    println!("{three} of 26 with three stars; falls a minute: {:.2} with care, {:.2} without", well * 60.0 / 26.0, badly * 60.0 / 26.0);
    assert!(three >= 20, "{three} of 26 with three stars");
    assert!(badly > well * 3.0 && badly > 0.5, "falls a minute: {} with care, {} without", well * 60.0 / 26.0, badly * 60.0 / 26.0);
}

#[test]
fn a_fall_goes_back_to_the_last_flag_at_once_with_everything_kept() {
    let mut game = at_maze(4, 1);
    for _ in 0..30 { game.frame(0.02).unwrap(); }
    // Onto the flag, over a spark that's found, then off the edge
    let state = game.state();
    let maze = Maze::new(&state);
    let flag = maze.all('F')[0];
    let place = |cell: Cell| [(cell.2 as f64 - maze.middle) * WIDE, cell.1 as f64 * WIDE];
    let ball = |at: [f64; 2], y: f64| json!({ "x": at[0], "y": y, "z": at[1], "vx": 0.0, "vy": 0.0, "vz": 0.0, "size": 0.8, "name": "goo" });
    let spark = maze.all('*')[0];
    game.act(&json!(["set", { "ball": ball(place(spark), 0.41) }])).unwrap();
    for _ in 0..5 { game.frame(0.02).unwrap(); }
    game.act(&json!(["set", { "ball": ball(place(flag), 0.41) }])).unwrap();
    for _ in 0..5 { game.frame(0.02).unwrap(); }
    assert_eq!(game.state()["flag"], json!([flag.0, flag.1, flag.2]));
    game.act(&json!(["set", { "ball": ball([50.0, 0.0], 0.4) }])).unwrap();
    let mut seconds = 0.0;
    while game.state()["falls"] == 0 || game.state()["phase"] != "roll" { game.frame(0.02).unwrap(); seconds += 0.02; assert!(seconds < 3.0, "{}", game.state()); }
    let state = game.state();
    assert!((number(&state["ball"], "x") - place(flag)[0]).abs() < 0.1 && (number(&state["ball"], "z") - place(flag)[1]).abs() < 0.1, "{}", state["ball"]);
    assert_eq!(state["sparks"].as_array().unwrap().iter().filter(|s| s[3] == true).count(), 1);
    // And it's all there when it's opened again
    let mut again = open("goo-marble", 0, 1).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    assert_eq!((&again.state()["flag"], &again.state()["sparks"], &again.state()["falls"]), (&state["flag"], &state["sparks"], &state["falls"]));
    again.frame(0.02).unwrap();
}

#[test]
fn keys_and_a_finger_tip_the_same_way() {
    let mut keys = at_maze(1, 1);
    keys.key("ArrowRight").unwrap();
    let mut finger = at_maze(1, 1);
    finger.touch(1, Down, 0.5, 1.0).unwrap();
    finger.touch(1, Move, 0.8, 1.0).unwrap();
    for game in [&mut keys, &mut finger] {
        for _ in 0..40 { game.frame(0.02).unwrap(); }
        assert!(number(&game.state()["ball"], "vx") > 0.8 && game.state()["tip"][0].as_f64().unwrap() > 0.9, "{}", game.state()["ball"]);
    }
    keys.key_up("ArrowRight");
    finger.touch(1, Up, 0.8, 1.0).unwrap();
    for game in [&mut keys, &mut finger] {
        for _ in 0..40 { game.frame(0.02).unwrap(); }
        assert!(game.state()["tip"][0].as_f64().unwrap().abs() < 0.05, "it levels out");
    }
}

/// Whatever is pressed on the way out, before the end card, the win stays.
#[test]
fn no_press_on_the_way_out_loses_the_win() {
    common::keeps_its_wins_from("goo-marble", |state| state["phase"] != "roll", || {
        assert!(play(at_maze(4, 1), true, 60.0).out);
    });
}
