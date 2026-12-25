//! Goo Hockey: neither end has an advantage, better goos beat worse ones, every match ends, and no puck gets through a paddle
//! or a wall, or lies where nobody can reach it.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};

fn num(value: &Value) -> f64 { value.as_f64().unwrap() }

/// A match on a table, with a goo of some level at each end, or a person (-1).
fn between(table: usize, near: i64, far: i64, seed: u64) -> Player {
    let mut game = open("goo-hockey", 0, seed).unwrap();
    game.act(&json!(["spot", "two"])).unwrap();
    game.act(&json!(["set", { "table": table }])).unwrap();
    game.act(&json!(["spot", "play"])).unwrap();
    let mut pads = game.state()["pads"].clone();
    pads[0]["level"] = near.into();
    pads[1]["level"] = far.into();
    game.act(&json!(["set", { "pads": pads }])).unwrap();
    game
}

/// Whether everything is where it can be.
fn fits(state: &Value, place: &str) {
    for p in state["pucks"].as_array().unwrap() {
        let (x, z) = (num(&p["x"]).abs(), num(&p["z"]).abs());
        assert!(x <= 0.91 && z <= 1.62, "a puck got out {place}: {p}");
        assert!(z <= 1.41 || x < 0.76, "a puck got into the end wall {place}: {p}");
        for (s, pad) in state["pads"].as_array().unwrap().iter().enumerate() {
            let apart = (num(&p["x"]) - num(&pad["x"])).hypot(num(&p["z"]) - num(&pad["z"]));
            assert!(apart > 0.2, "a puck is inside paddle {s} {place}: {p}");
        }
    }
}

/// Plays to the end of the match, and gives who won, the goals of each end, and how many seconds it took.
fn play_out(game: &mut Player, place: &str) -> (i64, [i64; 2], f64) {
    let (mut goals, mut last) = ([0; 2], [0; 2]);
    for i in 0..20_000 {
        if i % 8 == 0 {
            let state = game.state();
            for s in 0..2 {
                let now = state["score"][s].as_i64().unwrap();
                goals[s] += (now - last[s]).max(0);
                last[s] = now;
            }
            if state["phase"] == "over" { return (state["winner"].as_i64().unwrap(), goals, i as f64 * 0.04); }
            fits(&state, place);
        }
        game.frame(0.04).unwrap(); common::moment(&game);
    }
    panic!("the match {place} never ends");
}

#[test]
fn neither_end_has_an_advantage_and_matches_end() {
    let all = many(12, |i| {
        let level = (i % 4) as i64;
        play_out(&mut between(i % 8, level, level, i as u64 * 31 + 1), &format!("of {level} at table {}", i % 8))
    });
    let (near, far): (i64, i64) = (all.iter().map(|a| a.1[0]).sum(), all.iter().map(|a| a.1[1]).sum());
    let longest = all.iter().map(|a| a.2).fold(0.0, f64::max);
    println!("{near} goals to {far}, {:.0} s on average, {longest:.0} at most", all.iter().map(|a| a.2).sum::<f64>() / all.len() as f64);
    let part = near as f64 / (near + far) as f64;
    assert!((0.34..0.66).contains(&part), "the near end scored {near}, and the far one {far}");
    assert!(longest < 600.0, "a match took {longest} s");
}

#[test]
fn each_goo_beats_the_one_before() {
    let all = many(18, |i| {
        // (Half of them from each end)
        let (level, near) = (i as i64 / 6 + 1, i % 2 == 0);
        let (a, b) = if near { (level, level - 1) } else { (level - 1, level) };
        let (winner, ..) = play_out(&mut between((i * 3) % 8, a, b, i as u64 + 5), "between two levels");
        (level, (winner == 0) == near)
    });
    for level in 1..4 {
        let won = all.iter().filter(|(l, won)| *l == level && *won).count();
        println!("level {level} won {won} of 6");
        assert!(won >= 5, "level {level} won only {won} of 6 against the one before");
    }
}

/// A person's finger, in the view, for a place on the table. Two players see it from straight above.
fn finger(x: f64, z: f64) -> (f32, f32) { ((0.5 + x * 0.435) as f32, (0.8 + z * 0.435) as f32) }

#[test]
fn two_fingers_each_move_the_paddle_of_their_own_half() {
    let mut game = between(0, -1, -1, 3);
    game.act(&json!(["wait", 3.2])).unwrap();
    let (a, b) = (finger(0.4, 1.0), finger(-0.4, -1.0));
    // The far one first, so the first finger isn't always the near player's
    game.touch(0, PointerPhase::Down, b.0, b.1).unwrap();
    game.touch(5, PointerPhase::Down, a.0, a.1).unwrap();
    game.act(&json!(["wait", 0.4])).unwrap();
    let at = |game: &Player, s: usize| { let p = game.state()["pads"][s].clone(); (num(&p["x"]), num(&p["z"])) };
    let (near, far) = (at(&game, 0), at(&game, 1));
    assert!((near.0 - 0.4).abs() < 0.06 && (near.1 - 0.88).abs() < 0.08, "the near paddle is at {near:?}");
    assert!((far.0 + 0.4).abs() < 0.06 && (far.1 + 0.88).abs() < 0.08, "the far paddle is at {far:?}");
    // Both reach over the middle, and neither paddle leaves its half
    game.touch(5, PointerPhase::Move, b.0, b.1).unwrap();
    game.touch(0, PointerPhase::Move, a.0, a.1).unwrap();
    game.act(&json!(["wait", 0.6])).unwrap();
    assert!(at(&game, 0).1 >= 0.17 && at(&game, 1).1 <= -0.17);
    // One lifts, and the other still plays
    game.touch(0, PointerPhase::Up, a.0, a.1).unwrap();
    let c = finger(-0.6, 0.7);
    game.touch(5, PointerPhase::Move, c.0, c.1).unwrap();
    game.act(&json!(["wait", 0.5])).unwrap();
    assert!((at(&game, 0).0 + 0.6).abs() < 0.06, "the near paddle stopped following");
}

#[test]
fn wild_fingers_never_push_a_puck_through_anything_or_leave_it_stuck() {
    for table in 0..8 {
        let mut game = between(table, -1, -1, 40 + table as u64);
        let mut random = Random::new(table as u64);
        game.act(&json!(["wait", 3.2])).unwrap();
        let mut spot = |far: bool| finger(random.below(200) as f64 / 100.0 - 1.0, (random.below(150) as f64 / 100.0) * if far { -1.0 } else { 1.0 });
        for (id, far) in [(0, false), (3, true)] { let (x, y) = spot(far); game.touch(id, PointerPhase::Down, x, y).unwrap(); }
        for i in 0..3000 {
            // Fingers jump across their half at once, and some moments are long
            if i % 7 == 0 { for (id, far) in [(0, false), (3, true)] { let (x, y) = spot(far); game.touch(id, PointerPhase::Move, x, y).unwrap(); } }
            game.frame(if i % 5 == 0 { 0.05 } else { 0.016 }).unwrap(); common::moment(&game);
            let state = game.state();
            if state["phase"] == "over" { break; }
            fits(&state, &format!("at table {table}"));
        }
    }
}

#[test]
fn a_puck_that_nobody_hits_comes_back_to_both_ends() {
    for table in 0..8 {
        // Both paddles stay at home at the side, out of the way
        let mut game = between(table, -1, -1, 9);
        game.act(&json!(["wait", 3.2])).unwrap();
        let (mut still, mut ends) = (0.0, [false; 2]);
        for _ in 0..3000 {
            game.frame(0.02).unwrap(); common::moment(&game);
            let state = game.state();
            let Some(p) = state["pucks"].get(0) else { continue };
            ends[usize::from(num(&p["z"]) < 0.0)] = true;
            still = if num(&p["vx"]).hypot(num(&p["vz"])) < 0.12 && state["phase"] == "play" { still + 0.02 } else { 0.0 };
            assert!(still < 4.0, "the puck lies still at table {table}");
        }
        assert_eq!(ends, [true; 2], "the puck never left one end of table {table}");
    }
}

#[test]
fn a_puck_pressed_into_a_corner_or_wall_slips_out() {
    for (x, z) in [(0.8, 1.3), (-0.86, 0.6), (0.6, 1.38), (0.0, 0.3)] {
        let mut game = between(0, -1, -1, 2);
        game.act(&json!(["wait", 3.2])).unwrap();
        let mut puck = game.state()["pucks"][0].clone();
        for (name, v) in [("x", x), ("z", z), ("vx", 0.0), ("vz", 0.0)] { puck[name] = v.into(); }
        game.act(&json!(["set", { "pucks": [puck] }])).unwrap();
        let (fx, fy) = finger(x, z + 0.12);
        game.touch(0, PointerPhase::Down, 0.5, 1.2).unwrap();
        game.touch(0, PointerPhase::Move, fx, fy).unwrap();
        for _ in 0..200 { game.frame(0.02).unwrap(); common::moment(&game); fits(&game.state(), "beside a wall"); }
        let p = game.state()["pucks"][0].clone();
        assert!((num(&p["x"]) - x).hypot(num(&p["z"]) - z) > 0.12, "the puck is still where it was pressed: {p}");
    }
}

/// Someone who follows the puck with a finger, sees it `late` frames late, and pushes through it when it's in reach.
fn person(game: &mut Player, late: usize) {
    let (mut seen, mut down) = (Vec::new(), false);
    for i in 0..30_000 {
        let state = game.state();
        if state["phase"] == "over" { return; }
        if let Some(p) = state["pucks"].get(0) { seen.push((num(&p["x"]), num(&p["z"]), num(&p["vz"]))); }
        if i % 2 == 0 && !seen.is_empty() {
            let (x, z, vz) = seen[seen.len().saturating_sub(late + 1)];
            let pad = &state["pads"][0];
            let behind = num(&pad["z"]) > z + 0.1;
            let (tx, tz) = if z > 0.0 && vz.abs() < 1.6 && behind { (x * 0.95, z - 0.15) } else if z > 0.0 && !behind { (x + 0.36 * if x > 0.0 { -1.0 } else { 1.0 }, z + 0.45) } else { (x * 0.45, 1.12) };
            // (The table leans back a little for one player, which this ignores as a rough aim does)
            let (fx, fy) = finger(tx.clamp(-0.85, 0.85), (tz + 0.12).clamp(0.1, 1.5));
            game.touch(0, if down { PointerPhase::Move } else { PointerPhase::Down }, fx, fy).unwrap();
            down = true;
        }
        game.frame(1.0 / 60.0).unwrap(); common::moment(&game);
    }
    panic!("the match never ends");
}

fn cup_match(round: usize, seed: u64) -> Player {
    let mut game = open("goo-hockey", 0, seed).unwrap();
    game.act(&json!(["set", { "stars": vec![3; round] }])).unwrap();
    game.act(&json!(["spot", "cup"])).unwrap();
    game.act(&json!(["spot", format!("stop{}", round + 1)])).unwrap();
    if !game.state()["talk"].as_array().unwrap().is_empty() { game.act(&json!(["spot", "skip"])).unwrap(); }
    game
}

#[test]
fn a_person_wins_the_first_match_and_keeps_it_and_keeping_still_loses() {
    let mut won = 0;
    for seed in 1..=6 {
        let mut game = cup_match(0, seed);
        person(&mut game, 14);
        let state = game.state();
        if state["winner"] == 0 {
            won += 1;
            assert_eq!(state["hat"], "bow");
            let mut again = open("goo-hockey", 0, seed).unwrap();
            assert!(again.restore(&game.save()).unwrap());
            again.act(&json!(["wait", 1.0])).unwrap();
            again.act(&json!(["spot", "next"])).unwrap();
            assert_eq!(again.state()["round"], 1, "it goes on to the second match");
            assert_eq!(again.state()["stars"].as_array().unwrap().len(), 1);
        } else {
            // A lost match only asks to be played again
            game.act(&json!(["wait", 1.0])).unwrap();
            game.act(&json!(["spot", "again"])).unwrap();
            assert_eq!(game.state()["round"], 0);
        }
    }
    println!("a person won {won} of 6 against Pip");
    assert!(won >= 4, "a person won only {won} of 6 first matches");
    let mut lost = 0;
    for seed in 1..=4 {
        let mut game = cup_match(0, seed);
        play_out(&mut game, "with nobody at one end");
        lost += i64::from(game.state()["winner"] == 1);
    }
    assert_eq!(lost, 4, "keeping still won");
}

#[test]
fn the_top_player_can_use_keys_and_words_turn_upright() {
    let mut game = between(0, -1, -1, 3);
    game.act(&json!(["wait", 3.2])).unwrap();
    let x = |game: &Player, s: usize| num(&game.state()["pads"][s]["x"]);
    game.key("a").unwrap();
    game.key("ArrowRight").unwrap();
    game.act(&json!(["wait", 0.3])).unwrap();
    assert!(x(&game, 0) > 0.2 && x(&game, 1) < -0.2, "each has keys of their own");
    game.key_up("a");
    game.key("2:ArrowRight").unwrap();
    game.act(&json!(["wait", 0.4])).unwrap();
    assert!(x(&game, 1) > 0.0, "a second controller moves the top paddle");
    assert_eq!(game.state()["upright"], true);
    game.key("p").unwrap();
    assert_eq!(game.state()["phase"], "hold");
    game.act(&json!(["spot", "on"])).unwrap();
    assert_eq!(game.state()["phase"], "play");
}

#[test]
#[ignore = "prints how matches go, for tuning"]
fn lab() {
    let set = |name: &str, or: i64| std::env::var(name).ok().and_then(|v| v.parse().ok()).unwrap_or(or);
    let (a, b, tables, seeds) = (set("A", 2), set("B", 2), set("TABLES", 8), set("SEEDS", 1));
    for table in 0..tables as usize {
        for seed in 0..seeds as u64 {
            let mut game = between(table, a, b, seed * 13 + 1);
            let (mut goals, mut own, mut slip, mut last) = ([0; 2], 0, 0, json!([0, 0]));
            let mut frames = 0;
            let start = std::time::Instant::now();
            while frames < 6000 && game.state()["phase"] != "over" {
                let before = game.state();
                for _ in 0..3 { game.frame(1.0 / 30.0).unwrap(); common::moment(&game); frames += 1; }
                let now = game.state();
                if now["score"] != last { last = now["score"].clone(); for s in 0..2 { goals[s] += i64::from(num(&now["score"][s]) > num(&before["score"][s])); } }
                if num(&before["half"]) > 6.8 && num(&now["half"]) < 0.3 { slip += 1; }
                if num(&before["clock"]) < 60.0 && num(&now["clock"]) >= 60.0 { own += 1; }
            }
            println!("table {table}: {goals:?} goals in {:.0} s, {own} games over a minute, {slip} slips, winner {}, {:.2} ms a frame", frames as f64 / 30.0, game.state()["winner"], start.elapsed().as_secs_f64() * 1000.0 / frames as f64);
        }
    }
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins_from("goo-hockey", |state| state["phase"] == "over", || {
        let won = (1..=6).any(|seed| {
            let mut game = cup_match(0, seed);
            person(&mut game, 14);
            game.state()["winner"] == 0
        });
        assert!(won);
    });
}

#[test]
fn a_demo_plays_match_after_match_by_itself() {
    let mut game = open("goo-hockey", 0, 3).unwrap();
    // (The goos behind the menu aren't it)
    game.set_demo(true);
    game.frame(0.04).unwrap();
    let table = game.state()["table"].as_u64().unwrap();
    for n in 0..2 {
        let mut frames = 0;
        while game.state()["phase"] != "over" {
            game.frame(0.04).unwrap();
            frames += 1;
            assert!(frames < 20_000, "match {n} never ended: {}", game.state());
            assert!(!game.pointer(PointerPhase::Down, 0.5, 0.95).unwrap());
        }
        let state = game.state();
        assert_eq!([state["pads"][0]["level"].clone(), state["pads"][1]["level"].clone()], [json!(3), json!(3)], "it isn't the hardest goo at both ends");
        assert_eq!(state["show"], false);
        for _ in 0..200 { game.frame(0.04).unwrap(); }
        assert_ne!(game.state()["phase"], "over", "no next match began");
        assert_eq!(game.state()["table"].as_u64().unwrap(), (table + n + 1) % 8);
    }
}
