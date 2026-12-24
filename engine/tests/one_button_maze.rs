//! One Button Maze: every night can be walked in the steps it says and in no fewer by the rules as they're worked out here on
//! their own, nobody gets stuck, what's drawn agrees with where one can walk, and one key plays it from the first screen on.

mod common;
use common::{map_of, moment, open, press, press_spot, read};
use fabric_engine_web::{Form, Player, Random};
use serde_json::{Value, json};
use std::collections::{HashMap, HashSet, VecDeque};

/// How many mazes there are before they come around again.
const NIGHTS: i64 = 300;

/// Up, right, down, left: how the row and the column change.
const WAYS: [(i32, i32); 4] = [(-1, 0), (0, 1), (1, 0), (0, -1)];

struct Maze { wide: i32, deep: i32, open: Vec<u8>, start: (i32, usize), goal: i32, stars: Vec<i32>, gates: Vec<(i32, usize, i32)>, clocks: Vec<Vec<i32>>, doors: Vec<(i32, i32)>, best: i64, presses: i64 }

/// Where somebody is: the place, the way they face, the stars they have, and the beat.
#[derive(Clone, Copy, PartialEq, Eq, Hash, Debug)]
struct Now { at: i32, way: usize, stars: u32, beat: i32 }

#[derive(PartialEq, Debug)]
enum Next { On(Now), Home, Woken }

fn maze(game: &Player) -> Maze {
    let p = game.state()["plan"].clone();
    let n = |v: &Value| v.as_i64().unwrap() as i32;
    let list = |v: &Value| v.as_array().unwrap().iter().map(n).collect::<Vec<i32>>();
    Maze {
        wide: n(&p["w"]), deep: n(&p["d"]), open: list(&p["open"]).iter().map(|&o| o as u8).collect(), start: (n(&p["start"]), n(&p["way"]) as usize), goal: n(&p["goal"]), stars: list(&p["stars"]),
        gates: p["gates"].as_array().unwrap().iter().map(|g| (n(&g[0]), n(&g[1]) as usize, n(&g[2]))).collect(),
        clocks: p["clocks"].as_array().unwrap().iter().map(list).collect(),
        doors: p["doors"].as_array().unwrap().iter().map(|d| (n(&d[0]), n(&d[1]))).collect(),
        best: p["best"].as_i64().unwrap(), presses: p["presses"].as_i64().unwrap(),
    }
}

impl Maze {
    fn beside(&self, at: i32, way: usize) -> i32 {
        let (r, c) = (at / self.wide + WAYS[way].0, at % self.wide + WAYS[way].1);
        assert!(r >= 0 && c >= 0 && r < self.deep && c < self.wide, "a way leads out of the maze");
        r * self.wide + c
    }
    fn is_open(&self, at: i32, way: usize) -> bool { self.open[at as usize] >> way & 1 == 1 }
    fn choices(&self, at: i32, way: usize) -> Vec<usize> {
        let mut all: Vec<_> = [0, 1, 3].iter().map(|by| (way + by) % 4).filter(|&w| self.is_open(at, w)).collect();
        if all.is_empty() { all.push((way + 2) % 4); }
        all.truncate(2);
        all
    }
    /// Where somebody who comes to a place really is, as a moon door leads to its other half.
    fn through(&self, at: i32, way: usize) -> (i32, usize) {
        for &(a, b) in &self.doors { for (one, other) in [(a, b), (b, a)] {
            if at == one { return (other, ((0..4).find(|&w| self.is_open(other, w)).unwrap() + 2) % 4); }
        } }
        (at, way)
    }
    fn middle(&self, at: i32) -> (f32, f32) {
        (((at % self.wide) as f32 - (self.wide - 1) as f32 / 2.0) * 1.5, ((at / self.wide) as f32 - (self.deep - 1) as f32 / 2.0) * 1.5)
    }
    fn step(&self, now: Now, press: bool) -> Next {
        let all = self.choices(now.at, now.way);
        let way = all[usize::from(press && all.len() > 1)];
        let to = self.beside(now.at, way);
        let beat = (now.beat + 1) % 6;
        let shut = self.gates.iter().any(|&(at, w, k)| (now.beat + k) % 6 < 3 && ((at, w) == (now.at, way) || (at == to && (w + 2) % 4 == way)));
        let reach = if shut { now.at } else { to };
        for clock in &self.clocks {
            let (was, is) = (clock[now.beat as usize], clock[beat as usize]);
            if is == reach || (was == reach && is == now.at) { return Next::Woken; }
        }
        if shut { return Next::On(Now { beat, ..now }); }
        let (at, way) = self.through(to, way);
        let stars = self.stars.iter().position(|&s| s == at).map_or(now.stars, |i| now.stars | 1 << i);
        if at == self.goal && stars + 1 == 1 << self.stars.len() { Next::Home } else { Next::On(Now { at, way, stars, beat }) }
    }
    fn begin(&self) -> Now { Now { at: self.start.0, way: self.start.1, stars: 0, beat: 0 } }
    /// The presses of the shortest way home.
    fn solve(&self, from: Now) -> Option<Vec<bool>> {
        let mut seen: HashMap<Now, Option<(Now, bool)>> = HashMap::from([(from, None)]);
        let mut line = VecDeque::from([from]);
        while let Some(now) = line.pop_front() {
            for press in [false, true] {
                match self.step(now, press) {
                    Next::Woken => {}
                    Next::Home => {
                        let mut way = vec![press];
                        let mut at = now;
                        while let Some((before, press)) = seen[&at] { way.push(press); at = before; }
                        way.reverse();
                        return Some(way);
                    }
                    Next::On(next) => { seen.entry(next).or_insert_with(|| { line.push_back(next); Some((now, press)) }); }
                }
            }
        }
        None
    }
}

fn at_night(night: i64) -> Player {
    let mut data: Value = serde_json::from_str(&read("one-button-maze", "game.json")).unwrap();
    // Each night has a seed that works at the first try, so nobody waits for a maze
    data["recipe"]["tries"] = json!(1);
    let mut game = Player::new(&data.to_string(), &read("one-button-maze", "script.rhai"), 0, 5, "").unwrap();
    let told: Vec<_> = data["content"]["tale"].as_object().unwrap().keys().cloned().collect();
    let mut trek = map_of(night.max(1), 0);
    trek["stars"] = json!(vec![1; night.max(1) as usize - 1]);
    game.act(&json!(["set", { "talk": [], "told": told, "trek": trek }])).unwrap();
    press_spot(&mut game, if night == 0 { "today" } else { "play" });
    assert_eq!(game.state()["trek"]["level"], night);
    game
}
fn tap(game: &mut Player) { game.key(" ").unwrap(); game.key_up(" "); game.frame(0.01).unwrap(); }
fn number(game: &Player, name: &str) -> i64 { game.state()[name].as_i64().unwrap() }
fn beat(game: &Player) -> i64 { number(game, "t") % 6 }
/// Lets time go by until the next step begins, or somebody gets home.
fn next_step(game: &mut Player) { step(game, false) }
/// The same, telling `keeps_its_wins` of each moment once it's `certain` to get home.
fn step(game: &mut Player, certain: bool) {
    let steps = number(game, "steps");
    for _ in 0..200 {
        game.frame(0.05).unwrap();
        if certain { moment(game); }
        if number(game, "steps") != steps || number(game, "won") > 0 { return; }
    }
    panic!("no step comes: {}", game.state());
}
/// Walks home by the presses of `solve`, each given while it's on its way to the place where it counts.
fn walk(game: &mut Player, push: impl Fn(&mut Player)) {
    let maze = maze(game);
    let way = maze.solve(maze.begin()).unwrap();
    // The first choice comes at the first step, before anything can be pressed, so it has to be the one without
    assert!(!way[0] || maze.choices(maze.start.0, maze.start.1).len() < 2, "the best way starts with a press nobody can make");
    let mut at = maze.begin();
    // (After a story, presses count a moment later, so nobody sets off by hurrying it on)
    for _ in 0..20 { game.frame(0.05).unwrap(); }
    push(game);
    // The last move is the choice at the last crossing on the way
    let mut last = 0;
    for (i, &press) in way.iter().enumerate() {
        if maze.choices(at.at, at.way).len() > 1 { last = i; }
        if let Next::On(next) = maze.step(at, press) { at = next; }
    }
    at = maze.begin();
    for (i, &press) in way.iter().enumerate() {
        match maze.step(at, press) {
            Next::On(next) => at = next,
            Next::Home => { step(game, true); return; }
            Next::Woken => panic!("the way wakes up"),
        }
        let turn = way[i + 1] && maze.choices(at.at, at.way).len() > 1;
        if turn != (game.state()["turning"] == true) { push(game); }
        step(game, i > last);
    }
}
fn each(nights: impl Iterator<Item = i64>, check: impl Fn(i64) + Sync) {
    let all: Vec<_> = nights.collect();
    std::thread::scope(|scope| for k in 0..4 { let (check, all) = (&check, &all); scope.spawn(move || all.iter().skip(k).step_by(4).for_each(|&n| check(n))); });
}

#[test]
fn every_night_takes_the_steps_it_says_and_no_fewer() {
    each((0..=60).chain((61..=NIGHTS + 1).step_by(7)), |night| {
        let maze = maze(&at_night(night));
        let way = maze.solve(maze.begin()).unwrap_or_else(|| panic!("night {night} has no way"));
        assert_eq!(way.len() as i64, maze.best, "night {night}");
        // Without the button nobody gets home
        let mut at = maze.begin();
        for _ in 0..600 { match maze.step(at, false) { Next::On(next) => at = next, Next::Home => panic!("night {night} walks itself"), Next::Woken => break } }
        assert!(maze.presses >= if (1..3).contains(&night) { 1 } else { 2 }, "night {night}");
    });
}

#[test]
fn nobody_gets_stuck() {
    each(1..=45, |night| {
        let maze = maze(&at_night(night));
        let (mut seen, mut line) = (HashSet::from([maze.begin()]), vec![maze.begin()]);
        while let Some(at) = line.pop() {
            for press in [false, true] { if let Next::On(next) = maze.step(at, press) && seen.insert(next) { line.push(next); } }
        }
        // From wherever somebody can be there's a way home at some beat, and waking up changes the beat
        let places: HashSet<_> = seen.iter().map(|n| (n.at, n.way, n.stars)).collect();
        for (at, way, stars) in places {
            assert!((0..6).any(|beat| maze.solve(Now { at, way, stars, beat }).is_some()), "night {night} is stuck at {at}");
        }
    });
}

/// The game against the rules here, pressing at random, waking up included.
#[test]
fn the_game_keeps_to_the_rules_and_random_presses_earn_little() {
    let earned = std::sync::Mutex::new((0, 0));
    each((1..=45).step_by(2), |night| {
        let mut game = at_night(night);
        let maze = maze(&game);
        let mut random = Random::new(night as u64 + 5);
        tap(&mut game);
        for _ in 0..220 {
            if number(&game, "won") > 0 { break; }
            if random.below(3) == 0 { tap(&mut game); }
            let (from, to, slips, was) = (number(&game, "at") as i32, number(&game, "to") as i32, number(&game, "slips"), beat(&game));
            let shut = game.state()["waits"] == true;
            next_step(&mut game);
            let (at, rang) = (number(&game, "at") as i32, number(&game, "slips") > slips);
            // Somebody wakes up just when a clock comes to the same place, or past, unless they woke up a moment ago
            let reach = if shut { from } else { to };
            let meets = maze.clocks.iter().any(|c| { let (a, b) = (c[was as usize], c[(was as usize + 1) % 6]); b == reach || (a == reach && b == from) });
            assert!(!rang || meets, "night {night} rings for nothing");
            if rang { continue; }
            if number(&game, "won") > 0 { assert_eq!(to, maze.goal); break; }
            assert_eq!((beat(&game) - was).rem_euclid(6), 1, "night {night}");
            assert_eq!(at, if shut { from } else { maze.through(to, 0).0 }, "night {night}");
            // The next step goes where the rules say
            let next = number(&game, "to") as i32;
            assert!(next == at || (0..4).any(|w| maze.is_open(at, w) && maze.beside(at, w) == next), "night {night} walks through a wall");
        }
        let mut all = earned.lock().unwrap();
        all.0 += number(&game, "won");
        all.1 += 3;
    });
    let (won, of) = *earned.lock().unwrap();
    println!("random presses earn {won} of {of}");
    assert!(won * 2 < of, "random presses earn {won} of {of}");
}

#[test]
fn the_best_way_earns_three_stars_at_every_speed() {
    each(0..=45, |night| {
        let mut game = at_night(night);
        for _ in 0..night % 3 { game.key("s").unwrap(); game.key_up("s"); }
        let best = maze(&game).best;
        walk(&mut game, tap);
        assert_eq!((number(&game, "steps"), number(&game, "won"), number(&game, "slips")), (best, 3, 0), "night {night}");
    });
}

/// Every wall that's drawn stands where one can't walk, and there's one wherever one can't, in all four ways.
#[test]
fn walls_and_gates_are_drawn_where_they_are() {
    let data: Value = serde_json::from_str(&read("one-button-maze", "game.json")).unwrap();
    let is = |color: [f32; 4], hex: &str| (0..3).all(|i| (color[i] - f32::from(u8::from_str_radix(&hex[1 + i * 2..3 + i * 2], 16).unwrap()) / 255.0).abs() < 0.03);
    for night in [2, 5, 11, 20, 27, 35, 40] {
        let mut game = at_night(night);
        let maze = maze(&game);
        let color = data["content"]["lands"][(night as usize - 1) / 8]["wall"].as_str().unwrap();
        game.items(false).unwrap();
        let solids = game.scene().unwrap().solids;
        let walls: Vec<_> = solids.iter().filter(|s| s.form == Form::Block && is(s.color, color) && (s.at[1] - 0.22).abs() < 0.01).collect();
        assert!(walls.len() > 4, "night {night} has {} walls", walls.len());
        let edge = |at: i32, way: usize| { let (x, z) = maze.middle(at); (x + WAYS[way].1 as f32 * 0.75, z + WAYS[way].0 as f32 * 0.75) };
        for at in 0..maze.wide * maze.deep { for way in 0..4 {
            let (x, z) = edge(at, way);
            let wall = walls.iter().any(|s| (s.at[0] - x).abs() < s.size[0] / 2.0 - 0.05 && (s.at[2] - z).abs() < s.size[2] / 2.0 - 0.05);
            assert_eq!(wall, !maze.is_open(at, way), "night {night}, place {at}, way {way}");
            assert!(!maze.is_open(at, way) || maze.is_open(maze.beside(at, way), (way + 2) % 4), "night {night}: a way goes only one way");
        } }
        // A gate's posts stand across the way it shuts
        for &(at, way, _) in &maze.gates {
            let (x, z) = edge(at, way);
            let posts: Vec<_> = solids.iter().filter(|s| s.form == Form::Can && is(s.color, "#ff5f7a") && (s.at[0] - x).abs() < 0.6 && (s.at[2] - z).abs() < 0.6).collect();
            assert_eq!(posts.len(), 5, "night {night}");
            let long = |axis: usize| posts.iter().map(|s| s.at[axis]).fold(f32::MIN, f32::max) - posts.iter().map(|s| s.at[axis]).fold(f32::MAX, f32::min);
            assert!(if way % 2 == 0 { long(0) > 0.9 && long(2) < 0.1 } else { long(2) > 0.9 && long(0) < 0.1 }, "night {night}: a gate stands the wrong way");
        }
    }
}

/// One key, or one finger anywhere, from the first screen on: the story, the map, and three nights.
#[test]
fn one_button_plays_it_all() {
    for finger in [false, true] {
        let mut game = open("one-button-maze", 0, 5).unwrap();
        let push = |game: &mut Player| if finger { press(game, 0.5, 0.36); game.frame(0.01).unwrap(); } else { tap(game); };
        for night in 1..=3 {
            for _ in 0..80 {
                if game.state()["trek"]["screen"] == "play" && game.state()["talk"].as_array().unwrap().is_empty() { break; }
                for _ in 0..5 { game.frame(0.1).unwrap(); }
                push(&mut game);
            }
            assert_eq!((number(&game, "won"), &game.state()["trek"]["level"]), (0, &json!(night)), "finger {finger}");
            walk(&mut game, push);
            assert_eq!(number(&game, "won"), 3);
            for _ in 0..60 { game.frame(0.05).unwrap(); if game.state()["trek"]["screen"] == "end" { break; } }
            game.frame(0.05).unwrap();
        }
    }
}

/// Held down, the button stops for a rest, whose choices come by one after the other.
#[test]
fn holding_the_button_opens_a_menu_it_can_use() {
    let mut game = at_night(5);
    tap(&mut game);
    game.key(" ").unwrap();
    for _ in 0..30 { game.frame(0.05).unwrap(); }
    assert_eq!(game.state()["paused"], true);
    game.key_up(" ");
    let steps = number(&game, "steps");
    for _ in 0..200 { game.frame(0.05).unwrap(); if number(&game, "scan") == 2 { break; } }
    assert_eq!((number(&game, "scan"), number(&game, "steps")), (2, steps));
    tap(&mut game);
    assert_eq!((number(&game, "speed"), &game.state()["paused"]), (1, &json!(true)));
}

#[test]
fn blink_leads_home() {
    each([3, 12, 22, 30, 38].into_iter(), |night| {
        let mut game = at_night(night);
        tap(&mut game);
        press_spot(&mut game, "rest");
        press_spot(&mut game, "guide");
        assert!(game.save().len() < 100_000, "{}", game.save().len());
        // Follows the light over the way that's best
        let maze = maze(&game);
        for _ in 0..90 {
            if number(&game, "won") > 0 { break; }
            game.items(false).unwrap();
            let light = game.scene().unwrap().solids.iter().find(|s| s.form == Form::Ball && s.at[1] > 0.7 && (s.size[0] - 0.34).abs() < 0.01).map(|s| (s.at[0], s.at[2]));
            if let Some((x, z)) = light {
                let (mut at, mut way) = maze.through(number(&game, "to") as i32, number(&game, "way") as usize);
                let mut on = maze.choices(at, way);
                while on.len() < 2 { (at, way) = maze.through(maze.beside(at, on[0]), on[0]); on = maze.choices(at, way); }
                let (cx, cz) = maze.middle(at);
                let near = |w: usize| (cx + WAYS[w].1 as f32 * 0.95 - x).hypot(cz + WAYS[w].0 as f32 * 0.95 - z);
                if (near(on[1]) < near(on[0])) != (game.state()["turning"] == true) { tap(&mut game); }
            }
            next_step(&mut game);
        }
        assert!(number(&game, "won") >= 2, "night {night}: Blink leads nowhere, {} steps, best {}", number(&game, "steps"), maze.best);
    });
}

#[test]
fn a_night_goes_on_from_its_save() {
    let mut game = at_night(30);
    tap(&mut game);
    for _ in 0..3 { next_step(&mut game); }
    let mut later = open("one-button-maze", 0, 5).unwrap();
    assert!(later.restore(&game.save()).unwrap());
    for _ in 0..4 { next_step(&mut game); next_step(&mut later); }
    for name in ["at", "way", "got", "t", "steps"] { assert_eq!(number(&game, name), number(&later, name), "{name}"); }
}

#[test]
fn todays_night_is_the_same_for_everybody() {
    let mut other = open("one-button-maze", 0, 99).unwrap();
    while other.spots().iter().any(|s| s.id == "skip") { press_spot(&mut other, "skip"); }
    press_spot(&mut other, "today");
    assert_eq!(at_night(0).state()["plan"], other.state()["plan"]);
}

#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("one-button-maze", || {
        let mut game = at_night(4);
        walk(&mut game, tap);
        for _ in 0..70 { game.frame(0.05).unwrap(); moment(&game); }
    });
}

/// Finds a seed for each of the nights that makes a maze at the first try, for the `seeds` in game.json.
#[test]
#[ignore]
fn find_seeds() {
    let found = std::sync::Mutex::new(std::collections::BTreeMap::new());
    each(1..=NIGHTS, |night| {
        let mut data: Value = serde_json::from_str(&read("one-button-maze", "game.json")).unwrap();
        data["recipe"]["tries"] = json!(1);
        let script = read("one-button-maze", "script.rhai").replacen("game.load(1);", "", 1).replacen("game.trek.screen = \"map\";", "", 1);
        for seed in 1.. {
            data["content"]["seeds"] = json!(vec![seed; NIGHTS as usize]);
            let Ok(mut game) = Player::new(&data.to_string(), &script, 0, 5, "") else { panic!("the script stops") };
            let mut trek = map_of(night, 0);
            trek["stars"] = json!(vec![1; night as usize - 1]);
            if game.act(&json!(["set", { "talk": [], "told": ["start", "land1", "land2", "land3", "land4", "wild", "end"], "trek": trek }])).is_err() { continue; }
            let Some((x, y)) = game.spots().iter().find(|s| s.id == "play").map(|s| s.middle()) else { panic!("no play") };
            game.pointer(fabric_engine_web::PointerPhase::Down, x, y).unwrap();
            if game.pointer(fabric_engine_web::PointerPhase::Up, x, y).is_ok() && game.state()["plan"]["best"].is_i64() { found.lock().unwrap().insert(night, seed); break; }
        }
    });
    println!("seeds {:?}", found.lock().unwrap().values().collect::<Vec<_>>());
}

/// How long the slowest mazes take to make, for looking at by hand.
#[test]
#[ignore]
fn show_times() { for night in [1, 20, 34, 40, 58, 0] { let now = std::time::Instant::now(); at_night(night); println!("time {night} {} ms", now.elapsed().as_millis()); } }
