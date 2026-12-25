//! Paint Fight: whole matches between goos and people, in every arena.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};

const ARENAS: usize = 8;

fn num(value: &Value) -> f64 { value.as_f64().unwrap() }

/// A match in an arena, against a goo, or between two people (`foe` is None).
fn begin(arena: usize, foe: Option<usize>, seed: u64) -> Player {
    let mut game = open("paint-fight", 0, seed).unwrap();
    press_spot(&mut game, if foe.is_some() { "solo" } else { "two" });
    let mut vs = game.state()["vs"].clone();
    vs["arena"] = arena.into();
    vs["foe"] = foe.unwrap_or(0).into();
    game.act(&json!(["set", { "vs": vs }])).unwrap();
    press_spot(&mut game, "play");
    game
}

const WAYS: [(i32, i32); 8] = [(0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1)];

/// Somebody with four keys to run with and one to splat.
struct Hand { side: usize, keys: [&'static str; 4], splat: &'static str, careless: bool, way: Option<usize>, until: f64, to: (usize, usize), random: Random }

impl Hand {
    fn new(side: usize, careless: bool, seed: u64) -> Self {
        let (keys, splat) = if side == 0 { (["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft"], "Enter") } else { (["w", "d", "s", "a"], " ") };
        Self { side, keys, splat, careless, way: None, until: 0.0, to: (99, 99), random: Random::new(seed) }
    }

    /// Runs to the closest place with a good deal to paint, as a player who looks where they go does.
    /// A careless one runs anywhere.
    fn play(&mut self, game: &mut Player, state: &Value) {
        let time = num(&state["time"]);
        if time < self.until { return; }
        let goo = &state["goos"][self.side];
        let (x, z) = (num(&goo["x"]), num(&goo["z"]));
        let open: Vec<&[u8]> = state["open"].as_array().unwrap().iter().map(|row| row.as_str().unwrap().as_bytes()).collect();
        let floor = &state["floor"];
        let shut = |c: i32, r: i32| !(0..20).contains(&c) || !(0..26).contains(&r) || open[r as usize][c as usize] == b'#';
        let way = if self.careless {
            self.until = time + 0.9;
            Some((self.random.part() * 8.0) as usize % 8)
        } else {
            self.until = time + 0.15;
            let mine = self.side as u64 + 1;
            let worth = |c: i32, r: i32| if shut(c, r) { 0.0 } else { match floor[r as usize][c as usize].as_u64().unwrap() { 0 => 1.0, w if w == mine => 0.0, _ => 1.5 } };
            // How far every square is, around the walls
            let mut far = [[u32::MAX; 20]; 26];
            let mut next = std::collections::VecDeque::from([(x as usize, z as usize)]);
            far[z as usize][x as usize] = 0;
            while let Some((c, r)) = next.pop_front() {
                for (dx, dz) in [(0, -1), (1, 0), (0, 1), (-1, 0)] {
                    let (nc, nr) = (c as i32 + dx, r as i32 + dz);
                    if !shut(nc, nr) && far[nr as usize][nc as usize] == u32::MAX { far[nr as usize][nc as usize] = far[r][c] + 1; next.push_back((nc as usize, nr as usize)); }
                }
            }
            let mut best = (f64::MIN, (x as usize, z as usize));
            for r in 0..26 { for c in 0..20 {
                let steps = far[r][c];
                if !(2..u32::MAX).contains(&steps) { continue; }
                let around: f64 = (-1..2).flat_map(|dr| (-1..2).map(move |dc| (dc, dr))).map(|(dc, dr)| worth(c as i32 + dc, r as i32 + dr)).sum();
                // (It rather goes where it was going)
                let good = around / (f64::from(steps) + 2.0) + if self.to == (c, r) { 0.4 } else { 0.0 } + self.random.part() * 0.05;
                if good > best.0 { best = (good, (c, r)); }
            } }
            self.to = best.1;
            // Back along the way there, to its first few squares
            let mut at = self.to;
            while far[at.1][at.0] > 1 && far[at.1][at.0] != u32::MAX {
                let now = far[at.1][at.0];
                let Some(&(dx, dz)) = [(0, -1), (1, 0), (0, 1), (-1, 0)].iter().find(|(dx, dz)| { let (c, r) = (at.0 as i32 + dx, at.1 as i32 + dz); !shut(c, r) && far[r as usize][c as usize] == now - 1 }) else { break };
                at = ((at.0 as i32 + dx) as usize, (at.1 as i32 + dz) as usize);
            }
            let (dx, dz) = (at.0 as f64 + 0.5 - x, at.1 as f64 + 0.5 - z);
            let sign = |d: f64| if d.abs() < 0.3 { 0 } else { d.signum() as i32 };
            WAYS.iter().position(|&way| way == (sign(dx), sign(dz)))
        };
        if way != self.way {
            for key in self.keys { game.key_up(key); }
            if let Some((dx, dz)) = way.map(|i| WAYS[i]) {
                for (held, key) in [(dz < 0, 0), (dx > 0, 1), (dz > 0, 2), (dx < 0, 3)] { if held { game.key(self.keys[key]).unwrap(); } }
            }
            self.way = way;
        }
        game.key_up(self.splat);
        if num(&goo["ink"]) >= 1.0 { game.key(self.splat).unwrap(); }
    }
}

/// Plays until the end card, and gives how much each side covered.
fn play(game: &mut Player, mut hands: Vec<Hand>) -> (f64, f64) {
    for _ in 0..1600 {
        let state = game.state();
        if state["phase"] == "play" { for hand in &mut hands { hand.play(game, &state); } }
        if state["vs"]["screen"] == "over" {
            let all = num(&state["total"]);
            return (num(&state["count_of"][0]) / all, num(&state["count_of"][1]) / all);
        }
        game.frame(0.05).unwrap();
        moment(game);
    }
    panic!("the match never ends: {}", game.state()["phase"]);
}

fn mean(all: impl Iterator<Item = f64>) -> f64 { let all: Vec<f64> = all.collect(); all.iter().sum::<f64>() / all.len() as f64 }

#[test]
fn neither_side_has_an_advantage() {
    // The arenas are the same after half a turn, squares and starts both
    for arena in 0..ARENAS {
        let state = begin(arena, None, 1).state();
        for r in 0..26 { for c in 0..20 { assert_eq!(state["floor"][r][c], state["floor"][25 - r][19 - c], "arena {arena} at {r} {c}"); } }
        assert_eq!(num(&state["goos"][0]["x"]) + num(&state["goos"][1]["x"]), 20.0);
        assert_eq!(num(&state["goos"][0]["z"]) + num(&state["goos"][1]["z"]), 26.0);
    }
    let all = many(ARENAS * 4, |i| play(&mut begin(i % ARENAS, None, i as u64 + 5), vec![Hand::new(0, false, i as u64 * 2 + 1), Hand::new(1, false, i as u64 * 2 + 2)]));
    let (blue, red) = (mean(all.iter().map(|m| m.0)), mean(all.iter().map(|m| m.1)));
    let won = all.iter().filter(|m| m.0 > m.1).count();
    println!("two equal players: blue covers {blue:.3} and wins {won} of {}, red covers {red:.3}", all.len());
    assert!((blue - red).abs() < 0.06, "{blue} {red}");
    assert!((8..=24).contains(&won), "blue won {won} of 32");
}

#[test]
fn each_goo_is_clearly_harder_than_the_one_before() {
    let went = [0, 1, 2].map(|foe| {
        let all = many(ARENAS * 2, |i| play(&mut begin(i % ARENAS, Some(foe), i as u64 * 7 + 3), vec![Hand::new(0, false, i as u64 + 9)]));
        let (you, goo) = (mean(all.iter().map(|m| m.0)), mean(all.iter().map(|m| m.1)));
        let won = all.iter().filter(|m| m.0 > m.1).count();
        println!("against goo {foe}: you cover {you:.3}, it covers {goo:.3}, and you win {won} of 16");
        (won, you / (you + goo))
    });
    assert!(went[0].1 > went[1].1 + 0.04 && went[1].1 > went[2].1 + 0.04, "{went:?}");
    assert!(went[0].0 >= 13, "the easy goo is too hard: {went:?}");
    assert!(went[2].0 >= 1, "the hard goo can't be beaten: {went:?}");
}

#[test]
fn careless_running_does_clearly_worse() {
    let all = many(ARENAS, |i| {
        let seed = i as u64 + 40;
        (play(&mut begin(i, Some(0), seed), vec![Hand::new(0, true, seed)]), play(&mut begin(i, Some(0), seed), vec![Hand::new(0, false, seed)]))
    });
    let (careless, careful) = (mean(all.iter().map(|m| m.0.0)), mean(all.iter().map(|m| m.1.0)));
    println!("careless covers {careless:.3}, careful {careful:.3}");
    assert!(careful > careless + 0.1, "{careless} {careful}");
}

#[test]
fn a_thumb_on_each_half_runs_its_own_goo() {
    let mut game = begin(0, None, 2);
    while game.state()["phase"] != "play" { game.frame(0.05).unwrap(); }
    let before = game.state();
    game.touch(1, PointerPhase::Down, 0.5, 1.3).unwrap();
    game.touch(2, PointerPhase::Down, 0.5, 0.3).unwrap();
    game.touch(1, PointerPhase::Move, 0.6, 1.3).unwrap();
    game.touch(2, PointerPhase::Move, 0.4, 0.3).unwrap();
    for _ in 0..20 { game.frame(0.05).unwrap(); }
    let after = game.state();
    let moved = |side: usize| num(&after["goos"][side]["x"]) - num(&before["goos"][side]["x"]);
    assert!(moved(0) > 3.0 && moved(1) < -3.0, "{} {}", moved(0), moved(1));
    assert!((moved(0) + moved(1)).abs() < 0.01, "one is quicker than the other");
}

#[test]
fn a_match_goes_on_the_same_after_the_game_is_opened_again() {
    for arena in 0..ARENAS {
        let mut game = begin(arena, Some(1), 4);
        game.act(&json!(["wait", 21.0])).unwrap();
        let mut again = open("paint-fight", 0, 4).unwrap();
        assert!(again.restore(&game.save()).unwrap());
        assert_eq!(game.state(), again.state(), "in arena {arena}");
        // It can be played to its end
        for _ in 0..1200 { if again.state()["vs"]["screen"] == "over" { break; } again.frame(0.05).unwrap(); }
        assert_eq!(again.state()["vs"]["screen"], "over", "in arena {arena}");
    }
}

#[test]
fn the_cup_keeps_what_was_won_and_a_lost_match_takes_nothing() {
    let mut game = open("paint-fight", 0, 9).unwrap();
    let skip = |game: &mut Player| while game.spots().iter().any(|s| s.id == "skip") { press_spot(game, "skip"); };
    for n in 0..ARENAS {
        press_spot(&mut game, "cup");
        press_spot(&mut game, &format!("stop{}", n + 1));
        skip(&mut game);
        for won in [false, true] {
            game.act(&json!(["set", { "phase": "tell", "told_part": 1.0, "count_of": if won { [90, 10] } else { [10, 90] } }])).unwrap();
            for _ in 0..400 { if game.state()["vs"]["screen"] == "over" { break; } game.frame(0.05).unwrap(); }
            skip(&mut game);
            for _ in 0..30 { game.frame(0.05).unwrap(); }
            let vs = game.state()["vs"].clone();
            assert_eq!(vs["stars"].as_array().unwrap().len(), n + usize::from(won), "after match {}", n + 1);
            let saved = game.save();
            game = open("paint-fight", 0, 9).unwrap();
            assert!(game.restore(&saved).unwrap());
            assert_eq!(game.state()["vs"], vs);
            press_spot(&mut game, if won { "menu" } else { "again" });
        }
    }
}

/// Each match of the cup plays on to its end after its story.
#[test]
fn every_cup_match_plays_on_after_its_story() { many(ARENAS, |n| play(&mut cup_at("paint-fight", n, 4), vec![Hand::new(0, true, n as u64)])); }

/// Somebody who runs anywhere wins against the cup's hardest goos in the end, and for others nothing changes.
#[test]
fn nobody_is_stuck_in_the_cup() {
    let tries = many(2, |i| { let n = HARDEST[i]; wins_in_the_end("paint-fight", n, n as u64 + 3, 12, |game, seed| { play(game, vec![Hand::new(0, true, seed)]); }) });
    println!("running anywhere wins after {tries:?} matches");
    stays_the_same("paint-fight", 7, 5, |game, seed| { play(game, vec![Hand::new(0, false, seed)]); });
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("paint-fight", || {
        let won = (1..=6).any(|seed| {
            let mut game = begin(0, Some(0), seed);
            let mut vs = game.state()["vs"].clone();
            (vs["mode"], vs["round"]) = ("cup".into(), 0.into());
            game.act(&json!(["set", { "vs": vs }])).unwrap();
            let end = play(&mut game, vec![Hand::new(0, false, seed)]);
            end.0 > end.1
        });
        assert!(won);
    });
}

#[test]
fn a_demo_plays_every_arena_by_itself() {
    let mut game = open("paint-fight", 0, 4).unwrap();
    // (Whatever was being looked at, it starts from the menu)
    press_spot(&mut game, "solo");
    game.set_demo(true);
    let (mut frames, mut matches, mut was_over) = (0, 0, false);
    let (mut splats, mut used, mut claimed, mut fell, mut rose) = ([0; 2], 0, false, false, false);
    let mut was = [(10.0, 24.0), (10.0, 2.0)];
    while matches <= ARENAS {
        game.frame(0.05).unwrap();
        frames += 1;
        // (What it shows is drawn without a fault)
        if frames % 10 == 0 { game.items(false).unwrap(); }
        assert!(frames < 30_000, "the demo is stuck: {}", game.state());
        let state = game.state();
        // (Nothing pressed reaches it, and no story waits to be read)
        assert!(!game.pointer(PointerPhase::Down, 0.88, 1.5).unwrap() && !game.key("Enter").unwrap());
        assert!(!game.is_finished() && state["talk"].as_array().unwrap().is_empty());
        let screen = state["vs"]["screen"].as_str().unwrap();
        if screen == "play" {
            assert_eq!(state["vs"]["foe"], 3, "it isn't the hardest goo");
            assert_eq!(state["vs"]["arena"], matches % ARENAS);
            for s in 0..2 {
                let goo = &state["goos"][s];
                let now = (num(&goo["x"]), num(&goo["z"]));
                if state["phase"] == "play" {
                    if num(&goo["air"]) > 0.36 { splats[s] += 1; }
                    // (Through a door, to the same place across)
                    if state["vs"]["arena"] == 3 && (now.0 - was[s].0).hypot(now.1 - was[s].1) > 3.0 { used += 1; }
                }
                was[s] = now;
            }
            claimed |= state["owners"].as_array().unwrap().iter().any(|f| f[2].as_i64() != Some(0));
            fell |= state["fallen"].as_i64() == Some(3);
            rose |= state["up"] == true;
        }
        let over = screen == "over";
        if over && !was_over {
            matches += 1;
            println!("arena {}: {:?} covered", state["vs"]["arena"], state["count_of"]);
        }
        was_over = over;
    }
    println!("splats {splats:?}, doors {used}");
    assert!(splats[0] > 5 && splats[1] > 5, "a side hardly splatted: {splats:?}");
    assert!(used > 0, "no door was ever used");
    assert!(claimed && fell && rose, "a fountain, the falling edge, or the walls were never seen: {claimed} {fell} {rose}");
    assert!(game.state()["goos"][0]["at"].is_array(), "blue's thumb doesn't show");
}

/// Two computer painters once only painted over each other along the far wall, and never got to the near half.
#[test]
fn the_computer_keeps_moving_and_covers_both_halves() {
    // (The first arena, at the frame rate and among the seeds that videos are filmed with)
    many(3, |i| {
        let seed = [3, 4, 7][i];
        let mut game = open("paint-fight", 0, seed).unwrap();
        game.set_demo(true);
        let mut was: Option<(f64, [(f64, f64); 2])> = None;
        let mut farthest = [0.0_f64; 2];
        for _ in 0..3000 {
            game.frame(1.0 / 30.0).unwrap();
            let state = game.state();
            if state["phase"] != "play" { continue; }
            let time = num(&state["time"]);
            let now = [0, 1].map(|s| (num(&state["goos"][s]["x"]), num(&state["goos"][s]["z"])));
            let (since, from) = *was.get_or_insert((time, now));
            for s in 0..2 { farthest[s] = farthest[s].max((now[s].0 - from[s].0).hypot(now[s].1 - from[s].1)); }
            // Every few seconds, each has got somewhere
            if time - since >= 4.0 {
                assert!(farthest[0] > 3.0 && farthest[1] > 3.0, "seed {seed}: one stayed in one spot before {time:.0} s: {farthest:?}");
                (was, farthest) = (Some((time, now)), [0.0; 2]);
            }
            if time >= 30.0 {
                for half in [0..13, 13..26] {
                    let bare = half.clone().flat_map(|r| (0..20).map(move |c| (r, c))).filter(|&(r, c)| state["floor"][r][c] == 0).count();
                    assert!(bare < 50, "seed {seed}: {bare} squares of rows {half:?} are still bare at 30 s");
                }
                return;
            }
        }
        panic!("seed {seed}: the match never got to 30 s");
    });
}
