//! The games made from the concept sheets, played by test players that show they can be won, and that careless play can't.

mod common;
use common::*;
use fabric_engine_web::Player;
use serde_json::{Value, json};

fn run_for(game: &mut Player, seconds: f32) {
    for _ in 0..(seconds / 0.05) as usize {
        game.frame(0.05).unwrap();
    }
}

fn num(value: &Value, name: &str) -> f64 {
    value[name].as_f64().unwrap_or_else(|| panic!("no number {name}"))
}

fn list<'a>(value: &'a Value, name: &str) -> &'a Vec<Value> {
    value[name].as_array().unwrap()
}

/// Holds the arrow keys that go closest to a direction, and lets go of the others.
fn steer(game: &mut Player, down: &mut Vec<&'static str>, dx: f64, dz: f64) {
    let much = dx.hypot(dz);
    let mut keys = Vec::new();
    if much > 0.02 {
        if dx / much > 0.38 { keys.push("ArrowRight") } else if dx / much < -0.38 { keys.push("ArrowLeft") }
        if dz / much > 0.38 { keys.push("ArrowDown") } else if dz / much < -0.38 { keys.push("ArrowUp") }
    }
    for key in down.iter().filter(|k| !keys.contains(k)) {
        game.key_up(key);
    }
    for key in keys.iter().filter(|k| !down.contains(k)) {
        game.key(key).unwrap();
    }
    *down = keys;
}

/// Plays Goo Merge: spends everything, merges all it can, puts swords in front, and fights. Gives the battles it took to
/// reach each stage.
fn merge_battles(stages: i64, seed: u64, fights: usize, merging: bool) -> Vec<i64> {
    let mut game = open("goo-merge", 0, seed).unwrap();
    let mut reached = vec![1];
    for _ in 0..fights {
        for round in 0.. {
            assert!(round < 200, "it never stops buying");
            let state = game.state();
            let team = state["team"].as_array().unwrap();
            let pair = team.iter().enumerate().find_map(|(i, a)| team[i + 1..].iter().find(|b| merging && a["kind"] == b["kind"] && a["level"] == b["level"]).map(|b| (a["at"].clone(), b["at"].clone())));
            if let Some((a, b)) = pair {
                game.act(&json!(["spot", format!("c{a}")])).unwrap();
                game.act(&json!(["spot", format!("c{b}")])).unwrap();
                continue;
            }
            let swords = team.iter().filter(|t| t["kind"] == "sword").count();
            let kind = if swords * 2 <= team.len() + 1 { "sword" } else { "wand" };
            let coins = state["coins"].as_i64().unwrap();
            game.act(&json!(["spot", kind])).ok();
            if game.state()["coins"].as_i64().unwrap() == coins {
                break;
            }
        }
        game.act(&json!(["spot", "fight"])).unwrap();
        for _ in 0..1200 {
            game.frame(0.05).unwrap();
            if game.state()["phase"] != "fight" {
                break;
            }
        }
        assert_ne!(game.state()["phase"], "fight", "a battle never ends");
        run_for(&mut game, 1.0);
        game.act(&json!(["spot", "on"])).unwrap();
        let stage = game.state()["stage"].as_i64().unwrap();
        reached.push(stage);
        if stage > stages {
            break;
        }
    }
    reached
}

#[test]
fn goo_merge_goes_on_by_merging_and_gets_stuck_without() {
    std::thread::scope(|all| {
        for seed in 1..4 {
            all.spawn(move || {
                let reached = merge_battles(14, seed, 24, true);
                assert!(reached.last() > Some(&14), "seed {seed} got stuck: {reached:?}");
            });
        }
        all.spawn(|| {
            let reached = merge_battles(14, 1, 24, false);
            assert!(reached.last() < Some(&10), "it's as good without merging: {reached:?}");
        });
    });
}

#[test]
fn goo_merge_only_merges_the_same_kind_and_number() {
    let mut game = open("goo-merge", 0, 1).unwrap();
    let one = |id: i64, kind: &str, level: i64, at: i64| json!({ "id": id, "kind": kind, "level": level, "at": at });
    game.act(&json!(["set", { "team": [one(901, "sword", 1, 0), one(902, "sword", 1, 1), one(903, "wand", 1, 2), one(904, "sword", 2, 3)] }])).unwrap();
    let found = |game: &Player, at: i64| list(&game.state(), "team").iter().find(|t| t["at"] == at).map(|t| (t["kind"].as_str().unwrap().to_string(), t["level"].as_i64().unwrap()));
    // Different kinds or numbers change places
    game.act(&json!(["carry", "c0", "c2"])).unwrap();
    assert_eq!((found(&game, 0), found(&game, 2)), (Some(("wand".into(), 1)), Some(("sword".into(), 1))));
    game.act(&json!(["carry", "c2", "c3"])).unwrap();
    assert_eq!((found(&game, 3), found(&game, 2)), (Some(("sword".into(), 1)), Some(("sword".into(), 2))));
    game.act(&json!(["carry", "c1", "c3"])).unwrap();
    assert_eq!((found(&game, 3), found(&game, 1)), (Some(("sword".into(), 2)), None));
    game.act(&json!(["carry", "c0", "c14"])).unwrap();
    assert_eq!((found(&game, 14), found(&game, 0)), (Some(("wand".into(), 1)), None));
}

/// Plays stages of Goo Vacuum by going for the most it can absorb close by, or wandering, and gives how each one ended.
fn vacuum(seed: u64, stage: i64, clever: bool) -> (bool, f64, f64) {
    let mut game = open("goo-vacuum", 0, seed).unwrap();
    if stage > 1 {
        game.act(&json!(["set", { "phase": "won", "wait": 0.0, "stage": stage - 1 }])).unwrap();
        game.act(&json!(["spot", "on"])).unwrap();
    }
    let mut down = Vec::new();
    let (mut eaten, mut since) = (0, 0);
    for tick in 0..2000 {
        let state = game.state();
        if state["phase"] != "play" {
            break;
        }
        let (x, z, size) = (num(&state, "x"), num(&state, "z"), num(&state, "size"));
        let (mut dx, mut dz) = (1.0, if tick / 60 % 2 == 0 { 0.6 } else { -1.0 });
        let now = state["eaten"].as_i64().unwrap();
        (eaten, since) = if now > eaten { (now, 0) } else { (now, since + 1) };
        // (After a while with nothing, it goes somewhere else for a moment, as a person would)
        if clever && since % 50 < 36 {
            let all = || list(&state, "things").iter().chain(list(&state, "goos"));
            let worth = |t: &&Value| num(t, "s").powi(2) / ((num(t, "x") - x).hypot(num(t, "z") - z) + 0.6);
            if let Some(t) = all().filter(|t| num(t, "s") <= size * 0.86).max_by(|a, b| worth(a).total_cmp(&worth(b))) {
                (dx, dz) = (num(t, "x") - x, num(t, "z") - z);
                let far = dx.hypot(dz).max(0.01);
                (dx, dz) = (dx / far, dz / far);
            }
            for t in all().filter(|t| num(t, "s") > size * 0.86) {
                let (fx, fz) = (x - num(t, "x"), z - num(t, "z"));
                let far = fx.hypot(fz).max(0.1);
                let near = (size + num(t, "s")) * 0.5 + if t["kind"].is_null() { 1.6 } else { 0.3 };
                if far < near {
                    dx += (fx - fz) / far * 1.2;
                    dz += (fz + fx) / far * 1.2;
                }
            }
        }
        steer(&mut game, &mut down, dx, dz);
        game.frame(0.05).unwrap();
    }
    let state = game.state();
    (state["phase"] == "won", num(&state, "time"), num(&state, "size"))
}

#[test]
fn goo_vacuum_is_won_by_going_for_what_fits_and_not_by_wandering() {
    std::thread::scope(|all| {
        for stage in [1, 6] {
            let wins: Vec<_> = (1..9).map(|seed| all.spawn(move || vacuum(seed, stage, true).0)).collect();
            let won = wins.into_iter().map(|w| w.join().unwrap()).filter(|w| *w).count();
            assert!(won >= if stage == 1 { 7 } else { 3 }, "stage {stage} was won {won} times of 8");
        }
        for seed in 1..4 {
            all.spawn(move || assert!(!vacuum(seed, 1, false).0, "seed {seed} was won by wandering"));
        }
    });
}

#[test]
fn goo_vacuum_absorbs_what_fits_and_is_bumped_by_what_does_not() {
    let mut game = open("goo-vacuum", 0, 1).unwrap();
    let put = |kind: &str, s: f64| json!(["set", { "x": 0.0, "z": 0.0, "size": 1.0, "eaten": 0, "goos": [], "things": [{ "kind": kind, "x": 0.9, "z": 0.0, "s": s }] }]);
    game.act(&put("rock", 0.65)).unwrap();
    run_for(&mut game, 0.6);
    let state = game.state();
    assert!(state["eaten"] == 1 && num(&state, "size") > 1.0 && list(&state, "things").is_empty(), "{state}");
    game.act(&put("tree", 1.5)).unwrap();
    run_for(&mut game, 0.6);
    let state = game.state();
    assert!(state["eaten"] == 0 && num(&state, "size") == 1.0 && num(&state, "x") < 0.0, "{state}");
}

/// Digs a level's tunnels in order, the last one opening the pool, and gives the ending with the goo and stars that made it.
fn dig(level: usize, digs: &[Vec<[f64; 2]>]) -> (String, i64, i64, usize) {
    let mut game = open("goo-escape", 0, 1).unwrap();
    game.act(&json!(["set", { "level": level, "phase": "lost", "wait": 0.0 }])).unwrap();
    game.act(&json!(["spot", "again"])).unwrap();
    for line in digs {
        // (From the home up, so the pool opens last)
        let points: Vec<Value> = line.iter().rev().flat_map(|p| [json!(p[0] * 0.05), json!(0.2 + p[1] * 0.05)]).collect();
        game.act(&Value::Array([vec![json!("pull")], points].concat())).ok();
    }
    run_for(&mut game, 25.0);
    let state = game.state();
    (state["phase"].as_str().unwrap().into(), state["saved"].as_i64().unwrap(), state["all"].as_i64().unwrap(), list(&state, "found").iter().filter(|f| **f == true).count())
}

#[test]
fn goo_escape_is_won_by_going_around_and_a_straight_tunnel_misses_stars() {
    let game: Value = serde_json::from_str(&std::fs::read_to_string("../webapp/root_files/game-data/goo-escape/game.json").unwrap()).unwrap();
    std::thread::scope(|all| {
        let levels = game["content"]["levels"].as_array().unwrap();
        for (level, plan) in levels.iter().enumerate() {
            let digs: Vec<Vec<[f64; 2]>> = serde_json::from_value(plan["digs"].clone()).unwrap();
            let straight = vec![vec![digs[0][0], *digs[0].last().unwrap()]];
            // (The levels come again the other way round)
            let other: Vec<Vec<[f64; 2]>> = digs.iter().map(|d| d.iter().map(|p| [20.0 - p[0], p[1]]).collect()).collect();
            for (level, digs) in [(level, digs), (level + levels.len(), other)] {
                all.spawn(move || {
                    let (ending, saved, whole, stars) = dig(level, &digs);
                    assert!(ending == "won" && stars == 3, "level {}: {ending} with {saved} of {whole} and {stars} stars", level + 1);
                });
            }
            all.spawn(move || {
                let (ending, _, _, stars) = dig(level, &straight);
                assert!(ending != "won" || stars < 3, "level {} is as good with a straight tunnel", level + 1);
            });
        }
    });
}

#[test]
fn goo_traffic_is_solved_by_its_solution_and_counts_a_slide_once() {
    for level in 0..4 {
        for seed in 1..4 {
            let data: Value = serde_json::from_str(&common::read("goo-traffic", "game.json")).unwrap();
            let puzzle = fabric_engine_web::kit::make("parking", &data["levels"][level], &Value::Null, "", seed).unwrap();
            let mut game = open("goo-traffic", level, seed).unwrap();
            assert_eq!(game.state()["cars"], puzzle["cars"], "it isn't the same puzzle");
            let way: Vec<(usize, i64)> = serde_json::from_value(puzzle["solution"].clone()).unwrap();
            assert_eq!(way.len() as u64, puzzle["moves"].as_u64().unwrap());
            for (car, to) in way {
                assert!(!game.status().unwrap().finished);
                let c = game.state()["cars"][car].clone();
                let (row, col) = (c["row"].as_i64().unwrap(), c["col"].as_i64().unwrap());
                let (r, c) = if c["down"] == true { (to, col) } else { (row, to) };
                game.act(&json!(["drag", row, col, r, c])).unwrap();
            }
            let state = game.state();
            assert!(game.status().unwrap().won && state["slides"] == puzzle["moves"], "level {level}, seed {seed}: {state}");
        }
    }
}

/// Draws a line in a level of Goo Rescue, and gives the ending, what ended it, and the stars.
fn rescue(level: usize, line: &[[f64; 2]]) -> (String, String, i64) {
    let mut game = open("goo-rescue", 0, 1).unwrap();
    game.act(&json!(["set", { "level": level, "phase": "lost", "wait": 0.0 }])).unwrap();
    game.act(&json!(["spot", "again"])).unwrap();
    let points: Vec<Value> = line.iter().flat_map(|p| [json!(p[0] * 0.05), json!(0.2 + p[1] * 0.05)]).collect();
    game.act(&Value::Array([vec![json!("pull")], points].concat())).unwrap();
    assert_eq!(game.state()["phase"], "watch", "level {}: that isn't a line", level + 1);
    run_for(&mut game, 8.0);
    let state = game.state();
    let ending = state["phase"].as_str().unwrap().to_string();
    game.act(&json!(["wait", 1.0])).unwrap();
    let stars = if ending == "won" { state["stars"][level].as_i64().unwrap() } else { 0 };
    (ending, state["by"].as_str().unwrap().into(), stars)
}

#[test]
fn goo_rescue_needs_a_line_that_shields_every_goo_and_touches_stone() {
    let game: Value = serde_json::from_str(&read("goo-rescue", "game.json")).unwrap();
    std::thread::scope(|all| {
        let levels = game["content"]["levels"].as_array().unwrap();
        for (level, plan) in levels.iter().enumerate() {
            let line: Vec<[f64; 2]> = serde_json::from_value(plan["line"].clone()).unwrap();
            // (The levels come again the other way round)
            let other: Vec<[f64; 2]> = line.iter().map(|p| [20.0 - p[0], p[1]]).collect();
            for (level, line) in [(level, line), (level + levels.len(), other)] {
                all.spawn(move || {
                    let ended = rescue(level, &line);
                    assert!(ended.0 == "won" && ended.2 == 3, "level {}: {ended:?}", level + 1);
                });
            }
            all.spawn(move || assert_eq!(rescue(level, &[[15.6, 0.6], [18.4, 0.6]]).0, "lost", "level {} is won without a shield", level + 1));
        }
        // A roof that touches nothing falls
        all.spawn(|| assert_eq!(rescue(0, &[[6.6, 12.0], [13.4, 12.0]]).0, "lost"));
    });
}

#[test]
fn goo_screw_can_always_be_won_and_careless_play_runs_out_of_holes() {
    let lost = std::sync::atomic::AtomicUsize::new(0);
    std::thread::scope(|all| {
        for stage in [1, 2, 3, 5, 8, 12, 16, 20] {
            let lost = &lost;
            all.spawn(move || for seed in 1..4_u64 {
                let mut game = open("goo-screw", 0, seed).unwrap();
                game.act(&json!(["set", { "stage": stage - 1, "phase": "won", "wait": 0.0 }])).unwrap();
                game.act(&json!(["spot", "on"])).unwrap();
                let first = game.save();
                let state = game.state();
                assert!(list(&state, "screws").len() == list(&state, "boxes").len() * 3 && list(&state, "plates").len() > 3, "stage {stage}: {state}");
                for id in list(&state, "way") {
                    game.act(&json!(["spot", format!("s{id}")])).unwrap_or_else(|e| panic!("stage {stage}, seed {seed}: {e}"));
                }
                assert_eq!(game.state()["phase"], "won", "stage {stage}, seed {seed}");
                // Takes whatever comes first
                game.restore(&first).unwrap();
                let mut turn = seed as usize;
                while game.state()["phase"] == "play" {
                    let free: Vec<_> = game.spots().iter().map(|s| s.id.clone()).collect();
                    turn = turn.wrapping_mul(31) + 7;
                    game.act(&json!(["spot", free[turn / 8 % free.len()]])).unwrap();
                }
                if stage > 4 && game.state()["phase"] == "lost" { lost.fetch_add(1, std::sync::atomic::Ordering::Relaxed); }
            });
        }
    });
    let lost = lost.into_inner();
    assert!(lost > 9, "careless play only lost {lost} of 15");
}

/// Digs by always going the way with the fewest swings, as `cheapest` counts them, picking up gems when there's time.
fn mine(seed: u64, mines: usize, planned: bool) -> (usize, i64) {
    let mut game = open("goo-miner", 0, seed).unwrap();
    let (mut won, mut turn) = (0, seed as usize);
    for _ in 0..mines {
        while game.state()["phase"] == "dig" {
            let state = game.state();
            let rows: Vec<Vec<i64>> = list(&state, "rows").iter().map(|row| row.as_array().unwrap().iter().map(|b| b["hp"].as_i64().unwrap()).collect()).collect();
            let goal: (usize, usize) = serde_json::from_value(state["goal"].clone()).unwrap();
            // How many swings it is from each block to the crystal, that block's own included
            let high = rows.len();
            let mut far = vec![vec![i64::MAX / 4; 7]; high];
            far[goal.0][goal.1] = rows[goal.0][goal.1];
            for _ in 0..high * 7 {
                let mut same = true;
                for r in 0..high {
                    for c in 0..7_usize {
                        for (y, x) in [(r + 1, c), (r.wrapping_sub(1), c), (r, c + 1), (r, c.wrapping_sub(1))] {
                            if y < high && x < 7 && far[y][x] + rows[r][c].max(0) < far[r][c] { far[r][c] = far[y][x] + rows[r][c].max(0); same = false; }
                        }
                    }
                }
                if same { break; }
            }
            let spots: Vec<(String, usize, usize)> = game.spots().iter().map(|s| { let (r, c) = s.id.split_once(',').unwrap(); (s.id.clone(), r.parse().unwrap(), c.parse().unwrap()) }).collect();
            assert!(!spots.is_empty(), "nothing can be reached: {state}");
            turn = turn.wrapping_mul(6_364_136_223_846_793_005).wrapping_add(1);
            let id = if planned { spots.iter().min_by_key(|(_, r, c)| far[*r][*c]).unwrap().0.clone() } else { spots[(turn >> 33) % spots.len()].0.clone() };
            // (Black rock answers no more than once)
            let done = game.act(&json!(["spot", id]));
            assert!(done.is_ok() || !planned, "{done:?}");
            run_for(&mut game, 0.6);
        }
        won += usize::from(game.state()["phase"] == "won");
        run_for(&mut game, 1.2);
        game.act(&json!(["spot", "shop"])).unwrap();
        while game.act(&json!(["spot", "pick"])).is_ok() || game.act(&json!(["spot", "lamp"])).is_ok() || game.act(&json!(["spot", "arm"])).is_ok() {}
        game.act(&json!(["spot", "on"])).unwrap();
    }
    (won, game.state()["gems"].as_i64().unwrap())
}

#[test]
fn goo_miner_can_always_be_won_by_planning_and_not_by_luck() {
    std::thread::scope(|all| {
        for seed in 1..5 {
            all.spawn(move || assert_eq!(mine(seed, 16, true).0, 16, "seed {seed}"));
            all.spawn(move || { let won = mine(seed, 8, false).0; assert!(won < 4, "seed {seed}: luck won {won} of 8") });
        }
    });
}

/// Launches at Goo Siege's castles. A careful player tries many shots from the same place and takes the best; a careless one
/// always launches the same. Gives whether it won and the shots it had left.
fn siege(stage: i64, seed: u64, careful: bool) -> (bool, i64) {
    let mut game = open("goo-siege", 0, seed).unwrap();
    game.act(&json!(["set", { "stage": stage - 1, "phase": "won", "wait": 0.0 }])).unwrap();
    game.act(&json!(["spot", "next"])).unwrap();
    let foes = |state: &Value| list(state, "things").iter().filter(|t| t["kind"] == "foe").count();
    // (A castle stands until something hits it)
    let first = game.state();
    assert!(foes(&first) as i64 == first["all"].as_i64().unwrap(), "stage {stage}, seed {seed}: some were beaten before a shot");
    let shoot = |game: &mut Player, ammo: usize, angle: f64, power: f64| {
        game.act(&json!(["set", { "angle": angle, "power": power, "chosen": ammo }])).unwrap();
        game.key(" ").unwrap();
        game.key_up(" ");
        for _ in 0..160 {
            game.frame(0.05).unwrap();
            if game.state()["phase"] != "fly" { break; }
        }
    };
    while game.state()["phase"] == "aim" {
        let state = game.state();
        let ammo: Vec<i64> = serde_json::from_value(state["ammo"].clone()).unwrap();
        if !careful {
            shoot(&mut game, ammo.iter().position(|n| *n > 0).unwrap(), 38.0, 0.35);
            continue;
        }
        let saved = game.save();
        let mut best = (usize::MAX, 0, 0.0, 0.0);
        'all: for kind in (0..3).filter(|k| ammo[*k] > 0) {
            for angle in [4.0, 12.0, 20.0, 30.0, 45.0, 62.0] {
                for power in [0.55, 0.75, 0.95] {
                    shoot(&mut game, kind, angle, power);
                    let left = foes(&game.state());
                    if left < best.0 { best = (left, kind, angle, power); }
                    game.restore(&saved).unwrap();
                    if left == 0 { break 'all; }
                }
            }
        }
        shoot(&mut game, best.1, best.2, best.3);
    }
    let state = game.state();
    (state["phase"] == "won", list(&state, "ammo").iter().filter_map(Value::as_i64).sum())
}

#[test]
fn goo_sieges_castles_stand_until_theyre_hit_and_good_aim_brings_them_down() {
    let lost = std::sync::atomic::AtomicUsize::new(0);
    std::thread::scope(|all| {
        for stage in [1, 2, 3, 4, 5, 7, 9, 12, 15, 20] {
            let lost = &lost;
            all.spawn(move || {
                let seed = stage as u64 % 4 + 1;
                assert!(siege(stage, seed, true).0, "stage {stage} can't be won");
                lost.fetch_add(usize::from(!siege(stage, seed, false).0), std::sync::atomic::Ordering::Relaxed);
            });
        }
    });
    let lost = lost.into_inner();
    assert!(lost > 4, "careless play only lost {lost} of 10");
}

/// Digs for treasure: goes for gems that are worth their time, turns back while there's battery enough, and buys what's
/// cheapest. Gives the sites it finished, the seconds it took, and how often it was towed.
fn excavate(seed: u64, sites: i64, minutes: f64, careful: bool) -> (i64, f64, usize) {
    let mut game = open("goo-excavator", 0, seed).unwrap();
    let (mut down, mut towed, mut time) = (Vec::new(), 0, 0.0);
    while time < minutes * 60.0 {
        let state = game.state();
        if state["phase"] == "won" {
            if state["site"].as_i64().unwrap() >= sites { return (sites, time, towed); }
            steer(&mut game, &mut down, 0.0, 0.0);
            run_for(&mut game, 1.2);
            game.act(&json!(["spot", "on"])).unwrap();
            continue;
        }
        if !state["to"].is_null() { game.frame(0.05).unwrap(); time += 0.05; continue; }
        let at = (num(&state, "x").round() as usize, num(&state, "y").round() as i64);
        if at.1 < 0 {
            if let Some(id) = ["drill", "battery", "hold", "engine"].iter().min_by_key(|id| { let n = state[**id].as_i64().unwrap(); if n > 5 { 99 } else { n } }) { game.act(&json!(["spot", *id])).ok(); }
            if num(&game.state(), "left") < 23.0 + num(&game.state(), "battery") * 12.0 { steer(&mut game, &mut down, 0.0, 0.0); game.frame(0.05).unwrap(); time += 0.05; continue; }
        }
        let state = game.state();
        let grid = |name: &str| -> Vec<Vec<i64>> { serde_json::from_value(state[name].clone()).unwrap() };
        let (ground, ore) = (grid("ground"), grid("ore"));
        let high = ground.len();
        let (pace, drill) = (3.6 + num(&state, "engine") * 0.7, 1.0 + num(&state, "drill") * 0.55);
        let step = |kind: i64| if kind == 5 { 1e9 } else { 1.0 / pace + 0.06 + [0.0, 0.2, 0.42, 0.85, 1.6][kind as usize] / drill };
        // Seconds from here to everywhere, and the first step of the way. Row 0 is the grass.
        let mut far = vec![vec![1e9; 10]; high + 1];
        let mut first = vec![vec![(0, 0); 10]; high + 1];
        let from = (at.0, (at.1 + 1) as usize);
        far[from.1][from.0] = 0.0;
        let mut line = std::collections::VecDeque::from([from]);
        while let Some((c, r)) = line.pop_front() {
            for (dc, dr) in [(0_i64, 1_i64), (1, 0), (-1, 0), (0, -1)] {
                let (nc, nr) = (c as i64 + dc, r as i64 + dr);
                if !(0..10).contains(&nc) || !(0..=high as i64).contains(&nr) { continue; }
                let (nc, nr) = (nc as usize, nr as usize);
                let to = far[r][c] + step(if nr == 0 { 0 } else { ground[nr - 1][nc] });
                if to < far[nr][nc] - 1e-9 { far[nr][nc] = to; first[nr][nc] = if (c, r) == from { (dc, dr) } else { first[r][c] }; line.push_back((nc, nr)); }
            }
        }
        let home = (0..10).min_by(|a, b| far[0][*a].total_cmp(&far[0][*b])).unwrap();
        let (left, room) = (num(&state, "left"), 6 + state["hold"].as_i64().unwrap() * 4);
        let cargo = list(&state, "cargo").len() as i64;
        let mut to = (home, 0);
        if careful && cargo < room && state["chest"] == false || !careful {
            let mut best = 0.0;
            for r in 1..=high { for c in 0..10 {
                let n = if cargo < room || ore[r - 1][c] == 9 { ore[r - 1][c] } else { 0 };
                let worth = [0.0, 10.0, 25.0, 60.0, 150.0, 0.0, 0.0, 0.0, 0.0, 600.0][n as usize] / (far[r][c] + 1.0);
                // (And back up again, mostly through its own tunnel)
                let back = far[r][c] + far[0][home] + (r as f64 - from.1 as f64).abs() / pace * 1.6 + 3.0;
                if worth > best && (back < left || at.1 < 0 && back < left + 1.0 || !careful) { best = worth; to = (c, r); }
            } }
        }
        let go = first[to.1][to.0];
        if go == (0, 0) && at.1 >= 0 { break; }
        let was = at;
        steer(&mut game, &mut down, go.0 as f64, go.1 as f64);
        for _ in 0..80 {
            game.frame(0.05).unwrap();
            time += 0.05;
            let state = game.state();
            if !state["to"].is_null() || (num(&state, "x").round() as usize, num(&state, "y").round() as i64) != was { break; }
        }
        if at.1 > 2 && num(&game.state(), "y") < -0.5 { towed += 1; }
    }
    (game.state()["site"].as_i64().unwrap() - 1, time, towed)
}

#[test]
fn goo_excavators_treasure_needs_trips_and_upgrades() {
    std::thread::scope(|all| {
        for seed in 1..5 {
            all.spawn(move || {
                let (sites, time, towed) = excavate(seed, 4, 25.0, true);
                assert!(sites == 4 && time > 240.0, "seed {seed}: {sites} sites in {time:.0} seconds, towed {towed} times");
                // (Never turning back costs all the gems, and it takes longer)
                let (one, never) = (excavate(seed, 1, 25.0, true), excavate(seed, 1, 25.0, false));
                assert!(never.2 > 0 && never.1 > one.1, "seed {seed}: {one:?}, and {never:?} without turning back");
            });
        }
    });
}

/// Runs a race in Goo Bridge: gathers `take` planks at a time and lays them. Gives the place it came in and the seconds.
fn bridge(race: i64, seed: u64, take: usize) -> (i64, f64) {
    let mut game = open("goo-bridge", 0, seed).unwrap();
    game.act(&json!(["set", { "race": race - 1, "phase": "won", "wait": 0.0 }])).unwrap();
    game.act(&json!(["spot", "on"])).unwrap();
    let (mut down, mut time, mut going) = (Vec::new(), 0.0, false);
    while time < 240.0 {
        let state = game.state();
        if state["phase"] == "won" || state["phase"] == "lost" { return (state["place"].as_i64().unwrap(), time); }
        let me = &state["racers"][0];
        let (x, z, planks, isle) = (num(me, "x"), num(me, "z"), me["planks"].as_u64().unwrap() as usize, me["isle"].as_u64().unwrap() as usize);
        let edge = state["starts"][isle].as_f64().unwrap() - 9.0;
        // The bridge that's furthest along in its own planks
        let lane = (0..3).max_by_key(|l| state["bridges"][isle][*l].as_array().unwrap().iter().filter(|w| **w == 0).count()).unwrap();
        let left = state["bridges"][isle][lane].as_array().unwrap().iter().filter(|w| **w != 0).count();
        if planks == 0 { going = false; }
        if planks >= take.min(left) { going = true; }
        let mid = [-2.7, 0.0, 2.7][lane];
        let to = if take == 0 { (0.0, 0.0) } else if going {
            if z > edge + 0.3 && (x - mid).abs() > 0.35 { (mid - x, (edge + 0.6 - z).min(0.4)) } else { (if (x - mid).abs() > 0.15 { mid - x } else { 0.0 }, -1.0) }
        } else if z < edge { (0.0, 1.0) } else {
            state["slots"][isle].as_array().unwrap().iter().filter(|s| s["who"] == 0 && num(s, "back") <= num(&state, "time")).map(|s| (num(s, "x") - x, num(s, "z") - z)).min_by(|a, b| a.0.hypot(a.1).total_cmp(&b.0.hypot(b.1))).unwrap_or((0.0, 0.0))
        };
        steer(&mut game, &mut down, to.0, to.1);
        game.frame(0.05).unwrap();
        time += 0.05;
    }
    (0, time)
}

#[test]
fn a_goo_bridge_race_is_won_by_building_and_lost_by_standing_still() {
    std::thread::scope(|all| {
        for race in [1, 2, 3, 5, 8, 12, 20] {
            all.spawn(move || {
                let won = (1..6).filter(|seed| bridge(race, *seed, 9).0 == 1).count();
                assert!(won >= if race < 6 { 5 } else { 3 }, "race {race}: {won} of 5 won");
                assert!(bridge(race, 1, 0).0 > 1, "race {race} was won without moving");
                // (Taking planks one at a time is too slow for the later ones)
                if race > 7 { assert!((1..4).any(|seed| bridge(race, seed, 1).0 > 1), "race {race} was won one plank at a time"); }
            });
        }
    });
}

/// Runs Goo Evolution's roads. A clever player works out each gate, eats what's smaller, and goes around the rest. One who
/// doesn't look goes through any gate. Gives how many roads it won, trying none again.
fn evolve(seed: u64, roads: i64, clever: bool) -> (i64, Vec<String>) {
    let mut game = open("goo-evolution", 0, seed).unwrap();
    let (mut won, mut said, mut down) = (0, Vec::new(), Vec::new());
    for road in 1..=roads {
        loop {
            let state = game.state();
            if state["phase"] == "won" || state["phase"] == "lost" { break; }
            let (x, z, power, time) = (num(&state, "x"), num(&state, "z"), num(&state, "power"), num(&state, "time"));
            let ahead: Vec<&Value> = list(&state, "rows").iter().filter(|r| r["done"] == false && num(r, "z") < z + 0.2 && num(r, "z") > z - 16.0).collect();
            let after = |g: &Value| { let n = g["n"].as_f64().unwrap(); match g["op"].as_str().unwrap() { "+" => power + n, "x" => power * n, "-" => power - n, _ => power / n } };
            // What's worth going to first, and what mustn't be near
            let mut to = 0.0;
            if let Some(r) = ahead.first() {
                to = match r["kind"].as_str().unwrap() {
                    "drop" => num(r, "x"),
                    "gates" if clever => if after(&r["gates"][0]) > after(&r["gates"][1]) { -1.3 } else { 1.3 },
                    "gates" => if road % 2 == 0 { -1.3 } else { 1.3 },
                    "spikes" => if num(r, "x") > 0.1 { -1.2 } else { 1.2 },
                    "ball" => { let there = ((time + (z - num(r, "z")) / 6.2) * num(r, "fast") + num(r, "start")).sin() * 1.9; if there > 0.0 { -1.9 } else { 1.9 } }
                    _ => if power >= num(r, "n") || !clever { num(r, "x") } else { -num(r, "x") },
                };
            }
            steer(&mut game, &mut down, if (to - x).abs() > 0.12 { to - x } else { 0.0 }, 0.0);
            game.frame(0.03).unwrap();
        }
        let state = game.state();
        said.push(format!("{}/{}", state["power"], state["king"]));
        steer(&mut game, &mut down, 0.0, 0.0);
        run_for(&mut game, 1.2);
        if state["phase"] == "won" { won += 1; game.act(&json!(["spot", "t0"])).unwrap(); } else { game.act(&json!(["set", { "phase": "won", "choice": ["shell"], "wait": 0.0 }])).unwrap(); game.act(&json!(["spot", "t0"])).unwrap(); }
    }
    (won, said)
}

#[test]
fn goo_evolutions_kings_fall_to_good_choices() {
    let careless = std::sync::atomic::AtomicI64::new(0);
    std::thread::scope(|all| {
        for seed in 1..6 {
            let careless = &careless;
            all.spawn(move || {
                let (won, said) = evolve(seed, 12, true);
                assert!(won >= 11, "seed {seed}: won {won} of 12: {said:?}");
                careless.fetch_add(evolve(seed, 12, false).0, std::sync::atomic::Ordering::Relaxed);
            });
        }
    });
    let careless = careless.into_inner();
    assert!(careless < 36, "any gate will do: {careless} of 60 won");
}

/// Works a farm in Goo Harvest: cuts what's closest, sells when the basket is full, and buys what's cheapest, saving for new
/// fields. Gives the farms it finished, and the seconds each took.
fn harvest(seed: u64, farms: usize, minutes: f64) -> Vec<f64> {
    let mut game = open("goo-harvest", 0, seed).unwrap();
    let (mut down, mut time, mut began, mut took) = (Vec::new(), 0.0, 0.0, Vec::new());
    let mut selling = false;
    while time < minutes * 60.0 && took.len() < farms {
        let state = game.state();
        if state["phase"] == "won" {
            took.push(time - began);
            began = time;
            steer(&mut game, &mut down, 0.0, 0.0);
            run_for(&mut game, 1.2);
            game.act(&json!(["spot", "on"])).unwrap();
            continue;
        }
        let (x, z, now, coins) = (num(&state, "x"), num(&state, "z"), num(&state, "time"), state["coins"].as_i64().unwrap());
        let carried: i64 = list(&state, "held").iter().filter_map(Value::as_i64).sum();
        let room = 20 + state["basket"].as_i64().unwrap() * 15;
        if carried >= room { selling = true; }
        if carried == 0 { selling = false; }
        let fields = list(&state, "fields");
        let shut = fields.iter().filter(|f| f["open"] == false).min_by_key(|f| f["cost"].as_i64());
        // (An upgrade is bought when it's cheap beside the next field)
        let level = |id: &str| state[id].as_i64().unwrap();
        let price = |id: &str| match id { "cut" => 45, "basket" => 30, _ => 40 } * (level(id) + 1) * (level(id) + 2) / 2;
        let next = ["basket", "cut", "feet"].into_iter().filter(|id| level(id) < 8).min_by_key(|id| price(id));
        if let Some(id) = next { if coins >= price(id) && shut.is_none_or(|f| price(id) * 2 < f["cost"].as_i64().unwrap()) { game.act(&json!(["spot", id])).unwrap(); continue; } }
        let away = |px: f64, pz: f64| (px - x, pz - z);
        let mut to = if selling { away(0.0, 1.5) } else if let Some(f) = shut.filter(|f| coins + f["paid"].as_i64().unwrap() >= f["cost"].as_i64().unwrap() && carried < room) {
            let (fx, fz) = (num(f, "x"), num(f, "z"));
            let to = away(fx - 2.0 * fx.signum(), fz - 2.6 * fz.signum());
            if to.0.hypot(to.1) < 0.6 { (0.0, 0.0) } else { to }
        } else {
            let needs = |c: usize| list(&state, "sold")[c].as_i64() < list(&state, "order")[c].as_i64();
            let mut best = (1e9, (0.0, 0.0));
            for f in fields.iter().filter(|f| f["open"] == true) {
                let crop = f["crop"].as_u64().unwrap() as usize;
                for (k, ripe) in f["ripe"].as_array().unwrap().iter().enumerate() {
                    let to = away(num(f, "x") + ((k % 7) as f64 - 3.0) * 0.78, num(f, "z") + ((k / 7) as f64 - 2.5) * 0.78);
                    let far = to.0.hypot(to.1) + (ripe.as_f64().unwrap() - now).max(0.0) * 3.0 + if needs(crop) || shut.is_some() { 0.0 } else { 40.0 } - [0.0, 3.0, 5.0, 7.0][crop];
                    if far < best.0 { best = (far, to); }
                }
            }
            best.1
        };
        // Around the barn
        let (tx, tz) = (x + to.0, z + to.1);
        if z < 0.75 && tz > 0.6 || z > -2.1 && tz < -1.0 {
            // First to a side of the barn, and then along it
            to = if (-2.95..2.0).contains(&x) { (if (if tx.abs() < 1.0 { x } else { tx }) < -0.4 { -1.0 } else { 1.0 }, 0.0) } else if (tx - x).abs() < 1.5 && x.signum() == tx.signum() { to } else { (0.0, (tz - z).signum()) };
        }
        steer(&mut game, &mut down, to.0, to.1);
        game.frame(0.05).unwrap();
        time += 0.05;
        
    }
    took
}

#[test]
fn goo_harvests_farms_can_be_finished_in_a_sitting() {
    std::thread::scope(|all| {
        for seed in 1..4 {
            all.spawn(move || {
                let took = harvest(seed, 2, 20.0);
                assert!(took.len() == 2 && took.iter().all(|t| (120.0..600.0).contains(t)), "seed {seed}: farms took {took:.0?} seconds");
            });
        }
    });
}

#[test]
fn goo_factorys_belts_can_all_be_laid_with_the_keys_alone() {
    let mut game = open("goo-factory", 0, 1).unwrap();
    for stage in 1..=42 {
        let state = game.state();
        assert_eq!(state["stage"], stage);
        for (i, path) in list(&state, "answer").iter().enumerate() {
            let cells: Vec<(i64, i64)> = serde_json::from_value(path.clone()).unwrap();
            let to = |game: &mut Player, (r, c): (i64, i64)| {
                for _ in 0..20 {
                    let at: (i64, i64) = serde_json::from_value(game.state()["at"].clone()).unwrap();
                    let key = if at.0 < r { "ArrowDown" } else if at.0 > r { "ArrowUp" } else if at.1 < c { "ArrowRight" } else if at.1 > c { "ArrowLeft" } else { break };
                    game.key(key).unwrap();
                    game.key_up(key);
                }
            };
            to(&mut game, cells[0]);
            game.key(" ").unwrap();
            for cell in &cells[1..] { to(&mut game, *cell); }
            game.key_up(" ");
            assert_eq!(game.state()["belts"][i].as_array().unwrap().len(), cells.len(), "stage {stage}, belt {i}");
        }
        assert_eq!(game.state()["phase"], "run", "stage {stage}");
        run_for(&mut game, 5.5);
        let state = game.state();
        assert_eq!((&state["phase"], list(&state, "stars").last().unwrap()), (&json!("won"), &json!(3)), "stage {stage}");
        game.act(&json!(["spot", "next"])).unwrap();
    }
}

#[test]
fn a_finger_lays_goo_factorys_belts_and_takes_them_away() {
    let mut game = open("goo-factory", 0, 1).unwrap();
    game.act(&json!(["set", { "stage": 3, "phase": "won", "wait": 0.0 }])).unwrap();
    game.act(&json!(["spot", "next"])).unwrap();
    let state = game.state();
    let cells: Vec<(f64, f64)> = serde_json::from_value(state["answer"][0].clone()).unwrap();
    // Where the script says a square is seen
    let mut pull = vec![json!("pull")];
    let (rows, cols) = (num(&state, "rows"), num(&state, "cols"));
    let (wide, up) = ((cols + 0.9).max(rows * 0.86 + 0.6), 12.1 / (12.1_f64.hypot(7.0)));
    for (r, c) in &cells {
        pull.push(json!(0.5 + (c - (cols - 1.0) / 2.0) / wide));
        pull.push(json!(0.75 + (r - (rows - 1.0) / 2.0) * up / wide));
    }
    game.act(&json!(pull)).unwrap();
    let laid = |game: &Player| game.state()["belts"][0].as_array().unwrap().len();
    assert_eq!(laid(&game), cells.len());
    assert!(cells.len() > 2);
    game.act(&json!(["press", pull[3], pull[4]])).unwrap();
    assert_eq!(laid(&game), 0);
    assert_eq!(game.undo(), Ok(true));
    assert_eq!(laid(&game), cells.len());
}

/// Runs an outpost: gathers what the next thing needs, builds, and stays by the keep at night. Gives how the ten nights went.
fn outpost(seed: u64, builds: bool, nights: i64) -> (i64, usize, String) {
    let mut game = open("goo-outpost", 0, seed).unwrap();
    let (mut down, mut lost, mut log) = (Vec::new(), 0, String::new());
    let mut day = 0;
    for _ in 0..40_000 {
        let state = game.state();
        let phase = state["phase"].as_str().unwrap();
        if state["day"].as_i64().unwrap() > nights { return (nights, lost, log); }
        if phase == "won" { return (10, lost, log); }
        if phase == "lost" {
            lost += 1;
            if lost > 6 { break; }
            steer(&mut game, &mut down, 0.0, 0.0);
            run_for(&mut game, 1.2);
            game.act(&json!(["spot", "on"])).unwrap();
            continue;
        }
        let sites = list(&state, "sites");
        if day != state["day"].as_i64().unwrap() { day = state["day"].as_i64().unwrap(); log += &format!(" {}", sites.iter().map(|s| s["level"].to_string()).collect::<String>()); }
        let (x, z) = (num(&state, "x"), num(&state, "z"));
        let away = |to: (f64, f64)| (to.0 - x, to.1 - z);
        let mut to = (0.0, 0.0);
        if phase == "night" || !builds { if builds && x.hypot(z) > 2.6 { to = (-x, -z); } } else {
            // What's next: a hut, a tower, a quarry, and then whatever has the lowest level
            let next = [7, 1, 4, 8].into_iter().find(|i| sites[*i]["level"] == 0).unwrap_or_else(|| (0..9).filter(|i| sites[*i]["level"].as_i64().unwrap() < [5, 4, 4, 4, 4, 4, 4, 3, 3][*i]).min_by_key(|i| (sites[*i]["level"].as_i64().unwrap() * 2 + i64::from(*i == 0 || *i > 6), *i)).unwrap_or(0));
            let s = &sites[next];
            let level = s["level"].as_u64().unwrap() as usize;
            let cost = match next { 0 => [10 + level as i64 * 12, 14 + level as i64 * 16], 7 => [[14, 0], [18, 10], [26, 22]][level.min(2)], 8 => [[16, 4], [22, 12], [30, 26]][level.min(2)], _ => [[10, 0], [12, 10], [20, 22], [32, 38]][level.min(3)] };
            let need = (cost[0] - s["paid"][0].as_i64().unwrap() - state["wood"].as_i64().unwrap(), cost[1] - s["paid"][1].as_i64().unwrap() - state["stone"].as_i64().unwrap());
            if need.0 <= 0 && need.1 <= 0 {
                let (sx, sz) = (num(s, "x"), num(s, "z"));
                let ring = match next { 0 => (0.0, 2.3), 7 | 8 => (sx, sz + 1.15), _ => (sx * 0.76, sz * 0.76) };
                to = away(ring);
                if to.0.hypot(to.1) < 0.5 { to = (0.0, 0.0); }
            } else {
                let kind = if need.0 > 0 { "tree" } else { "rock" };
                if let Some(n) = list(&state, "nodes").iter().filter(|n| n["kind"] == kind && n["left"] != 0).map(|n| away((num(n, "x"), num(n, "z")))).min_by(|a, b| a.0.hypot(a.1).total_cmp(&b.0.hypot(b.1))) { if n.0.hypot(n.1) > 1.3 { to = n; } }
            }
            // Around the keep
            if x.hypot(z) < 1.7 && to.0 * x + to.1 * z < 0.0 { to = (-z, x); }
        }
        steer(&mut game, &mut down, to.0, to.1);
        game.frame(0.05).unwrap();
    }
    (game.state()["day"].as_i64().unwrap() - 1, lost, log)
}

#[test]
fn goo_outposts_ten_nights_can_be_held_by_building() {
    std::thread::scope(|all| {
        for seed in 1..5 {
            all.spawn(move || {
                let (nights, lost, log) = outpost(seed, true, 10);
                assert!(nights == 10 && lost < 3, "seed {seed}: {nights} nights, the keep fell {lost} times:{log}");
                let idle = outpost(seed, false, 10).0;
                assert!(idle < 5, "seed {seed}: {idle} nights without building anything");
            });
        }
    });
}

/// Guards the village. A good player taps ahead of the lowest blob that no burst will catch, and a careless one taps right on
/// it. Gives the waves it held and its score.
fn sky_guard(seed: u64, ahead: bool, most: i64) -> (i64, i64) {
    let mut game = open("goo-sky-guard", 0, seed).unwrap();
    let mut wait = 0.0;
    loop {
        let state = game.state();
        let wave = state["wave"].as_i64().unwrap();
        if state["phase"] == "lost" { return (wave - 1, state["score"].as_i64().unwrap()); }
        if state["phase"] == "won" {
            if wave >= most { return (wave, state["score"].as_i64().unwrap()); }
            run_for(&mut game, 1.0);
            game.act(&json!(["spot", "on"])).unwrap();
            continue;
        }
        game.frame(0.05).unwrap();
        wait -= 0.05;
        if wait > 0.0 { continue; }
        let state = game.state();
        let at = |f: &Value, later: f64| { let part = (num(f, "part") + num(f, "speed") * later).min(1.0); (num(f, "fx") + (num(f, "tx") - num(f, "fx")) * part, num(f, "fy") + (1.25 - num(f, "fy")) * part) };
        let mut falls: Vec<&Value> = list(&state, "falls").iter().filter(|f| f["kind"] != "gift" && at(f, 0.0).1 > 0.15).collect();
        falls.sort_by(|a, b| at(b, 0.0).1.total_cmp(&at(a, 0.0).1));
        for f in falls {
            let slings = [0.06_f64, 0.5, 0.94];
            let mut later = 0.0;
            for _ in 0..4 { let p = at(f, later); later = slings.iter().map(|s| (s - p.0).hypot(1.18 - p.1)).fold(9.0, f64::min) / 1.5 + 0.15; }
            let p = at(f, if ahead { later } else { 0.0 });
            // Something's already on its way there
            let taken = list(&state, "shots").iter().any(|s| (num(s, "tx") - p.0).hypot(num(s, "ty") - p.1) < 0.09) || list(&state, "bursts").iter().any(|b| num(b, "age") < 0.5 && (num(b, "x") - p.0).hypot(num(b, "y") - p.1) < 0.08);
            if taken || p.1 > 1.18 { continue; }
            game.act(&json!(["press", p.0, p.1])).unwrap();
            wait = 0.35;
            break;
        }
    }
}

#[test]
fn goo_sky_guards_village_lasts_longer_when_you_aim_ahead() {
    std::thread::scope(|all| {
        for seed in 1..6 {
            all.spawn(move || {
                let (good, careless) = (sky_guard(seed, true, 10).0, sky_guard(seed, false, 10).0);
                assert!(good > 9 && careless < 10, "seed {seed}: {good} waves aiming ahead, and {careless} aiming at them");
                assert!(careless > 2, "seed {seed}: the first waves are too hard, {careless}");
            });
        }
    });
}

/// Plays the ten questions of a reasoning game at every level, checking each one with `right`, which works out the answer
/// without the game's help. Every option has to be different, and answering them all has to finish the round.
fn ten_questions(game_id: &str, right: fn(&Value) -> Option<usize>) {
    std::thread::scope(|all| {
        for level in 0..3 {
            all.spawn(move || {
                for seed in 1..16 {
                    let mut game = open(game_id, level, seed).unwrap();
                    let mut seen = Vec::new();
                    for at in 0..10 {
                        let state = game.state();
                        let q = &state["q"];
                        let place = format!("{game_id} level {level} seed {seed} question {at}: {q}");
                        let options = list(q, "options");
                        for (i, o) in options.iter().enumerate() { assert!(!options[..i].contains(o), "two options are the same in {place}"); }
                        let answer = right(q).unwrap_or_else(|| panic!("no single answer in {place}"));
                        assert_eq!(q["answer"], answer, "{place}");
                        assert!(!seen.contains(&q["key"]), "asked twice: {place}");
                        seen.push(q["key"].clone());
                        // The first is answered wrong, which shows the answer and waits for Next
                        let pick = if at == 0 { (answer + 1) % options.len() } else { answer };
                        game.act(&json!(["spot", pick.to_string()])).unwrap();
                        run_for(&mut game, 1.5);
                        if at == 0 {
                            assert_eq!(game.state()["at"], 0, "it went on by itself after a wrong answer");
                            game.act(&json!(["spot", "next"])).unwrap();
                        }
                    }
                    assert!(game.has_won(), "{game_id} level {level} seed {seed} didn't finish");
                    assert_eq!(game.state()["right"], 9);
                }
            });
        }
    });
}

/// The one option that `fits`, or nothing when it isn't exactly one
fn only(q: &Value, fits: impl Fn(&Value) -> bool) -> Option<usize> {
    let all: Vec<usize> = list(q, "options").iter().enumerate().filter(|(_, o)| fits(o)).map(|(i, _)| i).collect();
    if all.len() == 1 { Some(all[0]) } else { None }
}

#[test]
fn pattern_grids_answer_is_the_only_one_that_follows_every_rule() {
    ten_questions("pattern-grid", |q| {
        let cells = list(q, "cells");
        let n = |f: &Value, part: &str| f[part].as_i64().unwrap();
        only(q, |o| ["shape", "shade", "n", "size"].iter().all(|part| {
            let at = |r: usize, c: usize| if r * 3 + c == 8 { n(o, part) } else { n(&cells[r * 3 + c], part) };
            let rows: Vec<[i64; 3]> = (0..3).map(|r| [at(r, 0), at(r, 1), at(r, 2)]).collect();
            // What the first two rows do, the third has to do as well
            let sorted = |r: [i64; 3]| { let mut r = r; r.sort_unstable(); r };
            let same_rows = rows[0] == rows[1];
            let flat = |r: [i64; 3]| r[0] == r[1] && r[1] == r[2];
            if same_rows { rows[2] == rows[0] }
            else if flat(rows[0]) && flat(rows[1]) { flat(rows[2]) }
            else if sorted(rows[0]) == sorted(rows[1]) { sorted(rows[2]) == sorted(rows[0]) }
            else { rows.iter().all(|r| r[0] + r[1] == r[2]) }
        }))
    });
}

#[test]
fn what_comes_nexts_answer_follows_its_rule() {
    ten_questions("what-comes-next", |q| {
        let line: Vec<i64> = list(q, "list").iter().map(|n| n.as_i64().unwrap()).collect();
        let step = |l: &[i64]| l.windows(2).map(|w| w[1] - w[0]).collect::<Vec<_>>();
        let even = |l: &[i64]| l.windows(2).all(|w| w[0] == w[1]);
        only(q, |o| {
            let mut l = line.clone();
            l.push(o.as_i64().unwrap());
            let (one, two) = (step(&l), step(&step(&l)));
            match q["kind"].as_str().unwrap() {
                "add" | "less" => even(&one),
                "growing" | "shrinking" | "squares" => even(&two),
                "cubes" => even(&step(&two)),
                "double" => l.windows(2).all(|w| w[1] == w[0] * 2),
                "triple" => l.windows(2).all(|w| w[1] == w[0] * 3),
                "sum" => l.windows(3).all(|w| w[2] == w[0] + w[1]),
                "turns" => one.windows(3).all(|w| w[2] == w[0]),
                "pairs" => l.windows(5).all(|w| w[4] - w[2] == w[2] - w[0]),
                "twice" => even(&l.windows(2).map(|w| w[1] - w[0] * 2).collect::<Vec<_>>()),
                kind => panic!("no rule for {kind}"),
            }
        })
    });
}

#[test]
fn turned_arounds_answer_is_the_only_figure_that_can_be_turned_to_fit() {
    ten_questions("turned-around", |q| {
        type Block = [i64; 3];
        let read = |v: &Value| -> Vec<Block> { v.as_array().unwrap().iter().map(|p| [0, 1, 2].map(|k| p[k].as_i64().unwrap())).collect() };
        let settle = |l: &[Block]| { let low = [0, 1, 2].map(|k| l.iter().map(|p| p[k]).min().unwrap()); let mut l: Vec<Block> = l.iter().map(|p| [0, 1, 2].map(|k| p[k] - low[k])).collect(); l.sort_unstable(); l };
        // Every way to turn a figure, by quarter turns about two of the axes
        let ways = |l: Vec<Block>| {
            let mut all = vec![settle(&l)];
            let mut i = 0;
            while i < all.len() {
                for next in [all[i].iter().map(|p| [p[2], p[1], -p[0]]).collect::<Vec<_>>(), all[i].iter().map(|p| [p[0], -p[2], p[1]]).collect()] { let next = settle(&next); if !all.contains(&next) { all.push(next); } }
                i += 1;
            }
            all
        };
        let all = ways(read(&q["top"]));
        only(q, |o| { let o = settle(&read(o)); assert!(o != all[0], "one is the same without turning"); all.contains(&o) })
    });
}

#[test]
fn block_counts_answer_is_how_many_blocks_there_are() {
    ten_questions("block-count", |q| { let sum: i64 = list(q, "pile").iter().flat_map(|r| r.as_array().unwrap()).map(|n| n.as_i64().unwrap()).sum(); only(q, |o| o.as_i64() == Some(sum)) });
}

#[test]
fn fold_and_punchs_answer_is_the_sheet_unfolded() {
    ten_questions("fold-and-punch", |q| {
        let read = |v: &Value| -> Vec<[i64; 2]> { v.as_array().unwrap().iter().map(|p| [p[0].as_i64().unwrap(), p[1].as_i64().unwrap()]).collect() };
        let mut holes = read(&q["spots"]);
        // Each fold, from the last, gives every hole a twin where there was paper
        for (fold, before) in list(q, "folds").iter().zip(list(q, "steps")).rev() {
            let (at, before) = (fold["at"].as_i64().unwrap(), read(before));
            let side = usize::from(matches!(fold["way"].as_str().unwrap(), "left" | "right"));
            for mut twin in holes.clone() { twin[side] = at * 2 - 1 - twin[side]; if before.contains(&twin) { holes.push(twin); } }
        }
        holes.sort_unstable();
        only(q, |o| { let mut o = read(o); o.sort_unstable(); o == holes })
    });
}
