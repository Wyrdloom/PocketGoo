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
        // A boss leaves a gift to choose, once
        let bosses = (game.state()["stage"].as_i64().unwrap() - 1) / 5;
        if game.state()["phase"] == "gift" { game.act(&json!(["spot", "gift0"])).unwrap(); }
        let had: i64 = game.state()["gifts"].as_object().unwrap().values().filter_map(Value::as_i64).sum();
        assert_eq!((had, &game.state()["phase"]), (bosses, &json!("plan")));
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

#[test]
fn goo_merges_bucket_tips_once_and_an_older_save_gets_its_gifts() {
    let mut game = open("goo-merge", 0, 1).unwrap();
    let one = |id: i64, level: i64, at: i64| json!({ "id": id, "kind": "sword", "level": level, "at": at });
    game.act(&json!(["set", { "stage": 9, "team": [one(901, 4, 0)], "foes": [one(801, 5, 1), one(802, 5, 2)] }])).unwrap();
    game.act(&json!(["spot", "fight"])).unwrap();
    // (Everybody holds out for long enough to fill it)
    let mut fighters = game.state()["fighters"].clone();
    for f in fighters.as_array_mut().unwrap() { f["hp"] = json!(400.0); }
    game.act(&json!(["set", { "fighters": fighters }])).unwrap();
    let health = |game: &Player| list(&game.state(), "fighters").iter().filter(|f| f["mine"] == false).filter_map(|f| f["hp"].as_f64()).sum::<f64>();
    let before = health(&game);
    let _ = game.act(&json!(["spot", "splash"]));
    assert_eq!(health(&game), before, "it has to fill first");
    for _ in 0..60 { game.frame(0.05).unwrap(); }
    assert_eq!(game.state()["splash"], 1.0);
    let before = health(&game);
    game.act(&json!(["spot", "splash"])).unwrap();
    assert!(health(&game) < before - 20.0 && game.state()["splash"] == -1.0);
    // From before there were gifts: one for each boss beaten since
    game.act(&json!(["set", { "stage": 12, "phase": "won", "wait": 0.0, "gifts": null }])).unwrap();
    game.act(&json!(["spot", "on"])).unwrap();
    for left in [1, 0] {
        assert_eq!(game.state()["phase"], "gift");
        game.act(&json!(["spot", "gift1"])).unwrap();
        assert_eq!(game.state()["phase"] == "gift", left > 0);
    }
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
            all.spawn(move || {
                let (ending, saved, whole, stars) = dig(level, &digs);
                assert!(ending == "won" && stars == 3, "level {}: {ending} with {saved} of {whole} and {stars} stars", level + 1);
            });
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

/// Hints lead out in the fewest slides.
#[test]
fn goo_traffic_hints_lead_out() {
    for level in 0..4 {
        let mut game = open("goo-traffic", level, 2).unwrap();
        let least = game.state()["least"].as_u64().unwrap();
        let mut slides = 0;
        while !game.status().unwrap().finished {
            slides += 1;
            assert!(slides <= least, "level {level}: more than {least} slides");
            for _ in 0..2 { game.act(&json!(["spot", "hint"])).unwrap(); }
            let state = game.state();
            let c = state["cars"][state["tip"]["car"].as_u64().unwrap() as usize].clone();
            let (row, col, to) = (c["row"].as_i64().unwrap(), c["col"].as_i64().unwrap(), state["tip"]["to"].as_i64().unwrap());
            let (r, c) = if c["down"] == true { (to, col) } else { (row, to) };
            game.act(&json!(["drag", row, col, r, c])).unwrap();
            assert!(game.state()["tip"].is_null());
        }
        assert_eq!(slides, least);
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
            all.spawn(move || {
                let ended = rescue(level, &line);
                assert!(ended.0 == "won" && ended.2 == 3, "level {}: {ended:?}", level + 1);
            });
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
                // (It's put together a plate at a time)
                for _ in 0..40 { if game.state()["phase"] == "build" { game.frame(0.05).unwrap(); } }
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
                    let free: Vec<_> = game.spots().iter().filter(|s| s.id != "hint").map(|s| s.id.clone()).collect();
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
fn goo_miner_frees_friends_and_pays_more_for_gems_in_a_row() {
    let mut game = open("goo-miner", 0, 2).unwrap();
    // A mine from before there was anything hidden goes on, and its friends count from the first
    let rows = {
        let block = |gem: i64, has: Value| json!({ "hp": 1, "most": 1, "kind": "dirt", "gem": gem, "bomb": false, "has": has });
        let mut rows = game.state()["rows"].clone();
        rows[0][3] = block(1, Value::Null);
        rows[1][3] = block(1, Value::Null);
        rows[2][3] = block(0, json!("friend"));
        rows[3][3] = block(1, Value::Null);
        rows
    };
    game.act(&json!(["set", { "rows": rows, "goal": [7, 0], "swings": 9, "friends": null, "stuck": null, "streak": null, "found": 0 }])).unwrap();
    let mut found = Vec::new();
    for r in 0..4 {
        game.act(&json!(["spot", format!("{r},3")])).unwrap();
        run_for(&mut game, 0.6);
        found.push(game.state()["found"].as_i64().unwrap());
    }
    assert_eq!(found, [5, 15, 15, 20]);
    assert_eq!((&game.state()["friends"], &game.state()["swings"]), (&json!(1), &json!(9 - 4 + 2)));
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

/// How a site in Goo Excavator went: the seconds it took, how often it was towed, and its stars.
#[derive(Debug)]
struct Dig { time: f64, towed: usize, stars: i64 }

/// Digs `sites` sites from the one the game is at: goes for gems that are worth their time, turns back while there's battery
/// enough, and buys what's cheapest. It takes both tiles before the piece, finds the key when there's a door in the way, and
/// backs away from gas. A careless one goes on until it's towed. Stops after `minutes`.
fn excavate(game: &mut Player, sites: usize, minutes: f64, careful: bool) -> Vec<Dig> {
    let (mut down, mut digs, mut dig, mut all) = (Vec::new(), Vec::new(), Dig { time: 0.0, towed: 0, stars: 0 }, 0.0);
    while all < minutes * 60.0 {
        let state = game.state();
        if state["talk"].as_array().is_some_and(|t| !t.is_empty()) {
            steer(game, &mut down, 0.0, 0.0);
            game.act(&json!(["spot", "skip"])).unwrap();
            continue;
        }
        if state["phase"] == "won" {
            let site = state["site"].as_u64().unwrap() as usize;
            dig.stars = state["stars"][site - 1].as_i64().unwrap_or(0);
            digs.push(std::mem::replace(&mut dig, Dig { time: 0.0, towed: 0, stars: 0 }));
            if digs.len() == sites { return digs; }
            steer(game, &mut down, 0.0, 0.0);
            run_for(game, 1.2);
            game.act(&json!(["spot", "on"])).unwrap();
            continue;
        }
        let mut frame = |game: &mut Player| { game.frame(0.05).unwrap(); dig.time += 0.05; all += 0.05; };
        if !state["to"].is_null() { frame(game); continue; }
        let at = (num(&state, "x").round() as usize, num(&state, "y").round() as i64);
        if at.1 < 0 {
            if let Some(id) = ["drill", "battery", "hold", "engine"].iter().min_by_key(|id| { let n = state[**id].as_i64().unwrap(); if n > 5 { 99 } else { n } }) { game.act(&json!(["spot", *id])).ok(); }
            if num(&game.state(), "left") < 23.0 + num(&game.state(), "battery") * 12.0 { steer(game, &mut down, 0.0, 0.0); frame(game); continue; }
        }
        let state = game.state();
        let grid = |name: &str| -> Vec<Vec<i64>> { serde_json::from_value(state[name].clone()).unwrap() };
        let (ground, ore) = (grid("ground"), grid("ore"));
        let high = ground.len();
        let (pace, drill) = (3.6 + num(&state, "engine") * 0.7, 1.0 + num(&state, "drill") * 0.55);
        let key = state["key"] == true;
        let step = |kind: i64| 1.0 / pace + 0.06 + match kind {
            1..=4 => [0.2, 0.42, 0.85, 1.6][kind as usize - 1] / drill,
            6 => 2.4 / drill,
            7 => 2.0 / pace,
            8 => 5.0,
            10 if !key => 1e9,
            11 => 0.9 / drill + 7.5,
            12 => 0.3,
            5 | 9 => 1e9,
            _ => 0.0,
        };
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
                if to < far[nr][nc] - 1e-9 && to < 1e8 { far[nr][nc] = to; first[nr][nc] = if (c, r) == from { (dc, dr) } else { first[r][c] }; line.push_back((nc, nr)); }
            }
        }
        let home = (0..10).min_by(|a, b| far[0][*a].total_cmp(&far[0][*b])).unwrap();
        let (left, room) = (num(&state, "left"), 6 + state["hold"].as_i64().unwrap() * 4);
        let cargo = list(&state, "cargo").len() as i64;
        let tiles = ore.iter().flatten().any(|n| *n == 7);
        let mut to = (home, 0);
        // Gas that's lit is waited for two squares away
        let near_gas = |c: usize, r: usize| list(&state, "fuses").iter().any(|f| (num(f, "c") - c as f64).abs().max((num(f, "r") + 1.0 - r as f64).abs()) < 2.0);
        if careful && !list(&state, "fuses").is_empty() {
            if !near_gas(from.0, from.1) { steer(game, &mut down, 0.0, 0.0); frame(game); continue; }
            to = (0..=high).flat_map(|r| (0..10).map(move |c| (c, r))).filter(|(c, r)| !near_gas(*c, *r)).min_by(|a, b| far[a.1][a.0].total_cmp(&far[b.1][b.0])).unwrap();
        } else if state["chest"] == false {
            let mut best = 0.0;
            // Boulders around what it's after are blown open with the gas beside them
            let shut = (1..=high).any(|r| (0..10).any(|c| ore[r - 1][c] == 9 && far[r][c] > 1e8));
            let opens = |c: usize, r: usize| shut && ground[r - 1][c] == 8 && (r.max(2) - 2..(r + 1).min(high)).any(|a| (c.max(1) - 1..(c + 2).min(10)).any(|b| ground[a][b] == 5));
            for r in 1..=high { for c in 0..10 {
                let worth = match ore[r - 1][c] { _ if opens(c, r) => 200.0, 9 if tiles => 0.0, 9 => 600.0, 8 => 400.0, 7 => 300.0, n if n > 0 && cargo < room => [10.0, 25.0, 60.0, 150.0][n as usize - 1], _ => 0.0 } / (far[r][c] + 1.0);
                // (And back up again, mostly through its own tunnel)
                let back = far[r][c] + (far[0][home] + (r as f64 - from.1 as f64).abs() / pace) * 1.6 + 3.0;
                if worth > best && (back < left || at.1 < 0 && back < left + 1.0 || !careful) { best = worth; to = (c, r); }
            } }
        }
        let go = first[to.1][to.0];
        if go == (0, 0) { if at.1 < 0 || near_gas(from.0, from.1) { steer(game, &mut down, 0.0, 0.0); frame(game); continue; } break; }
        let was = (at, ground);
        steer(game, &mut down, go.0 as f64, go.1 as f64);
        for _ in 0..80 {
            frame(game);
            let state = game.state();
            if !state["to"].is_null() || (num(&state, "x").round() as usize, num(&state, "y").round() as i64) != was.0 || !list(&state, "fuses").is_empty() || state["digging"] == false && json!(was.1) != state["ground"] { break; }
        }
        if at.1 > 2 && num(&game.state(), "y") < -0.5 { dig.towed += 1; }
    }
    digs
}

/// Goo Excavator at a site, with each upgrade bought `up` times.
fn dig_site(site: i64, up: i64, seed: u64) -> Player {
    let mut game = open("goo-excavator", 0, seed).unwrap();
    game.act(&json!(["set", { "site": site - 1, "phase": "won", "wait": 0.0, "talk": [], "told": ["site1"], "drill": up, "hold": up, "engine": up, "battery": up }])).unwrap();
    if site > 1 { game.act(&json!(["spot", "on"])).unwrap(); } else { game.act(&json!(["set", { "site": 1, "phase": "dig" }])).unwrap(); }
    game
}

/// Its ground and what's in it, for a message.
fn ground_of(game: &Player) -> String {
    let state = game.state();
    list(&state, "ground").iter().zip(list(&state, "ore")).map(|(row, own)| format!("{row} {own}")).collect::<Vec<_>>().join("\n")
}

#[test]
fn every_goo_excavator_site_can_be_finished_with_both_tiles() {
    std::thread::scope(|all| {
        for site in 1..=9 {
            all.spawn(move || for seed in 1..3 {
                // (With what somebody who came this far has bought)
                let mut game = dig_site(site, (site - 1) / 2, seed);
                let digs = excavate(&mut game, 1, 6.0, true);
                println!("site {site}, seed {seed}: {digs:?}, coins {}", game.state()["coins"]);
                assert!(digs.len() == 1, "site {site}, seed {seed}: stuck at {}, {}\n{}", game.state()["x"], game.state()["y"], ground_of(&game));
                assert!(site > 8 || digs[0].stars == 3, "site {site}, seed {seed}: {digs:?}");
            });
        }
    });
}

#[test]
fn goo_excavators_story_takes_trips_and_upgrades() {
    std::thread::scope(|all| {
        for seed in 1..4 {
            all.spawn(move || {
                let mut game = open("goo-excavator", 0, seed).unwrap();
                let digs = excavate(&mut game, 8, 25.0, true);
                let time: f64 = digs.iter().map(|d| d.time).sum();
                println!("seed {seed}: {time:.0} seconds, {digs:?}");
                let state = game.state();
                assert!(digs.len() == 8 && time > 300.0, "seed {seed}: {time:.0} seconds, {digs:?}");
                // It ends with the Goo-Go-Round, and the next site is open
                assert_eq!((list(&state, "told").contains(&json!("found8")), &state["reached"], &state["stars"]), (true, &json!(9), &json!(vec![3; 8])));
                // (Never turning back costs all the gems, and it takes longer)
                let [one, never] = [true, false].map(|careful| excavate(&mut dig_site(1, 0, seed), 4, 12.0, careful));
                let time = |digs: &[Dig]| digs.iter().map(|d| d.time).sum::<f64>();
                println!("seed {seed}: {:.0} seconds, and {:.0} without turning back, {never:?}", time(&one), time(&never));
                assert!(never.iter().any(|d| d.towed > 0) && (never.len() < 4 || time(&never) > time(&one)), "seed {seed}: {one:?}, and {never:?} without turning back");
            });
        }
    });
}

/// Goo Excavator on a site of these rows, with the machine at a square of it and nobody talking.
fn dig_rows(rows: &[[i64; 10]], x: f64, y: f64) -> Player {
    let mut game = open("goo-excavator", 0, 1).unwrap();
    game.act(&json!(["set", { "talk": [], "ground": rows, "ore": vec![[0; 10]; rows.len()], "x": x, "y": y, "shown": y, "goal": [0, 0] }])).unwrap();
    game
}

#[test]
fn goo_excavators_dangers_do_what_they_say() {
    let square = |game: &Player, c: usize, r: usize| game.state()["ground"][r][c].as_i64().unwrap();
    let hold = |game: &mut Player, key: &str, seconds: f32| { game.key(key).unwrap(); run_for(game, seconds); game.key_up(key); };
    let solid = [1; 10];
    // Loose stones wait a moment, then fall, and only hurt who's under them
    let mut rows = vec![solid; 8];
    rows[2][4] = 6;
    (rows[3][4], rows[4][4]) = (0, 0);
    let mut under = dig_rows(&rows, 4.0, 4.0);
    run_for(&mut under, 0.5);
    assert_eq!(square(&under, 4, 2), 6);
    run_for(&mut under, 1.0);
    assert!(num(&under.state(), "left") < 24.0 - 6.0 - 1.0 && square(&under, 4, 2) == 0, "{}", under.state()["left"]);
    let mut beside = dig_rows(&rows, 4.0, 4.0);
    hold(&mut beside, "ArrowRight", 0.7);
    run_for(&mut beside, 1.0);
    assert!(num(&beside.state(), "left") > 21.0 && square(&beside, 4, 4) == 6);
    // Water runs down into a tunnel, none of it lost, and takes the battery down faster
    let mut rows = vec![solid; 10];
    rows[2] = [1, 1, 7, 7, 7, 1, 1, 1, 1, 1];
    for row in rows.iter_mut().skip(3).take(4) { row[3] = 0; }
    rows[6] = [1, 0, 0, 0, 0, 0, 1, 1, 1, 1];
    let mut wet = dig_rows(&rows, 5.0, 6.0);
    run_for(&mut wet, 2.0);
    let water = |game: &Player| game.state()["ground"].as_array().unwrap().iter().flat_map(|r| r.as_array().unwrap()).filter(|k| **k == 7).count();
    assert_eq!((water(&wet), square(&wet, 3, 2)), (3, 0));
    let mut swim = dig_rows(&[[7; 10]; 4], 4.0, 2.0);
    run_for(&mut swim, 2.0);
    assert!(num(&swim.state(), "left") < 20.5, "{}", swim.state()["left"]);
    // It cools embers into ground, which costs a lot of battery to dig through while they're hot
    let mut rows = vec![solid; 6];
    (rows[1][4], rows[2][4], rows[3][4]) = (7, 0, 11);
    let mut cooled = dig_rows(&rows, 0.0, 5.0);
    run_for(&mut cooled, 1.0);
    assert_eq!((square(&cooled, 4, 3), water(&cooled)), (2, 0));
    let mut hot = dig_rows(&rows, 4.0, 2.0);
    hot.act(&json!(["set", { "ground": [solid, solid, [1, 1, 1, 1, 0, 1, 1, 1, 1, 1], [1, 1, 1, 1, 11, 1, 1, 1, 1, 1], solid] }])).unwrap();
    hold(&mut hot, "ArrowDown", 1.2);
    assert!(num(&hot.state(), "left") < 24.0 - 7.0 - 1.0);
    // Sand slides into the tunnel behind, but never onto the machine
    let mut rows = vec![solid; 8];
    for row in rows.iter_mut().take(4) { *row = [12; 10]; }
    let mut sand = dig_rows(&rows, 4.0, -1.0);
    hold(&mut sand, "ArrowDown", 2.4);
    run_for(&mut sand, 0.4);
    let at = num(&sand.state(), "y").round() as usize;
    assert!(at > 2 && square(&sand, 4, at) == 0 && (0..at).any(|r| square(&sand, 4, r) == 12), "{at}, {}", ground_of(&sand));
    // Gas goes off a moment after it's touched, breaks boulders but not walls, and hurts whoever stays
    let mut rows = vec![solid; 6];
    rows[2] = [1, 1, 1, 5, 8, 0, 0, 0, 0, 1];
    rows[3][4] = 9;
    for (away, least, most) in [(false, 0.0, 16.0), (true, 20.0, 24.0)] {
        let mut gas = dig_rows(&rows, 5.0, 2.0);
        hold(&mut gas, "ArrowLeft", 0.1);
        assert_eq!(gas.state()["fuses"].as_array().unwrap().len(), 1);
        if away { hold(&mut gas, "ArrowRight", 0.8); } else { run_for(&mut gas, 0.8); }
        run_for(&mut gas, 0.8);
        let left = num(&gas.state(), "left");
        assert!((least..most).contains(&left), "away {away}: {left}");
        assert_eq!((square(&gas, 3, 2), square(&gas, 4, 2), square(&gas, 4, 3)), (0, 0, 9));
    }
    // A door stays shut without the key
    let mut rows = vec![solid; 4];
    rows[1] = [1, 1, 1, 1, 0, 10, 0, 1, 1, 1];
    let mut door = dig_rows(&rows, 4.0, 1.0);
    hold(&mut door, "ArrowRight", 0.6);
    assert_eq!(num(&door.state(), "x"), 4.0);
    door.act(&json!(["set", { "key": true }])).unwrap();
    hold(&mut door, "ArrowRight", 0.6);
    assert!(num(&door.state(), "x") > 4.5);
}

#[test]
fn goo_excavator_puts_back_what_a_towed_machine_was_carrying() {
    let mut game = dig_site(2, 0, 1);
    let marks = game.state()["marks"].clone();
    let at = |mark: &Value| (mark[0].as_u64().unwrap() as usize, mark[1].as_u64().unwrap() as usize);
    let ((c, r), goal) = (at(&marks[1]), at(&game.state()["goal"]));
    let mut ore = game.state()["ore"].clone();
    ore[r][c] = json!(0);
    ore[goal.1][goal.0] = json!(0);
    game.act(&json!(["set", { "talk": [], "ore": ore, "bag": [1], "chest": true, "cargo": [1, 1], "y": 5.0, "left": 0.1 }])).unwrap();
    run_for(&mut game, 0.3);
    let state = game.state();
    assert_eq!((&state["ore"][r][c], &state["ore"][goal.1][goal.0], &state["chest"], num(&state, "y")), (&json!(7), &json!(9), &json!(false), -1.0));
    assert_eq!((state["bag"].as_array().unwrap().len(), state["cargo"].as_array().unwrap().len()), (0, 0));
}

#[test]
fn goo_excavator_opens_a_save_from_before_its_eight_sites() {
    // (The site it was at, whether it was won, then where it goes on, what's open, and the pieces that are home)
    for (site, won, to, reached, home) in [(1, false, 1, 1, 0), (4, false, 4, 4, 3), (4, true, 5, 5, 4), (12, false, 8, 12, 7)] {
        let mut game = open("goo-excavator", 0, 3).unwrap();
        let old = json!({
            "site": site, "coins": 500, "drill": 3, "hold": 2, "engine": 1, "battery": 2, "trips": 9, "phase": if won { "won" } else { "dig" }, "x": 4.0, "y": 1.0, "to": null, "way": [0, 1], "cargo": [1, 2], "left": 9.0, "chest": false, "time": 60.0,
            "wait": 0.0, "dug": 0.2, "digging": true, "stick": null, "pull": [0.0, 0.0], "low": 0.0, "shown": 1.0, "ground": vec![[1; 10]; 28], "ore": vec![[0; 10]; 28], "goal": 3
        });
        let mut saved: Value = serde_json::from_str(&game.save()).unwrap();
        saved["state"] = old;
        assert!(game.restore(&saved.to_string()).unwrap());
        run_for(&mut game, 0.2);
        game.items(false).unwrap();
        let state = game.state();
        assert_eq!((&state["site"], &state["reached"], &state["coins"], &state["drill"], &state["battery"]), (&json!(to), &json!(reached), &json!(535), &json!(3), &json!(2)));
        assert_eq!(state["stars"].as_array().unwrap().iter().filter(|s| **s == 1).count(), home);
        assert!(!state["talk"].as_array().unwrap().is_empty());
        // Any site that's been reached is on the map
        run_for(&mut game, 0.5);
        game.act(&json!(["spot", "skip"])).unwrap();
        game.act(&json!(["spot", "map"])).unwrap();
        let spots: Vec<String> = game.spots().iter().map(|s| s.id.clone()).collect();
        assert_eq!((spots.iter().filter(|s| s.starts_with("stop")).count(), spots.contains(&"far".to_string())), (reached.min(8), reached > 8));
        game.act(&json!(["spot", "stop1"])).unwrap();
        assert_eq!((&game.state()["site"], &game.state()["phase"]), (&json!(1), &json!("dig")));
    }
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
        let left = state["bridges"][isle][lane].as_array().unwrap().iter().filter(|w| **w != 0 && **w != 9).count();
        if planks == 0 { going = false; }
        if planks >= take.min(left) { going = true; }
        let mid = [-2.7, 0.0, 2.7][lane];
        let to = if take == 0 { (0.0, 0.0) } else if going {
            if z > edge + 0.3 && (x - mid).abs() > 0.35 { (mid - x, (edge + 0.6 - z).min(0.4)) } else { (if (x - mid).abs() > 0.15 { mid - x } else { 0.0 }, -1.0) }
        } else if z < edge { (0.0, 1.0) } else {
            state["slots"][isle].as_array().unwrap().iter().filter(|s| s["who"] == 0 && num(s, "back") <= num(&state, "time")).map(|s| (num(s, "x") - x, num(s, "z") - z)).min_by(|a, b| a.0.hypot(a.1).total_cmp(&b.0.hypot(b.1))).unwrap_or((0.0, 0.0))
        };
        // (It lets a rolling ball go by, as anybody would)
        let ball = ((num(&state, "time") * 1.15 + isle as f64 * 2.0).sin() * 3.9, edge + 1.05);
        let to = if race > 3 && (x - ball.0).abs() < 1.5 && z > ball.1 && z < ball.1 + 1.5 && to.1 < 0.0 { (0.0, 1.0) } else { to };
        steer(&mut game, &mut down, to.0, to.1);
        game.frame(0.05).unwrap();
        time += 0.05;
    }
    (0, time)
}

#[test]
fn a_goo_bridge_race_is_won_by_building_and_lost_by_standing_still() {
    std::thread::scope(|all| {
        for race in [1, 2, 3, 5, 8, 9, 12, 13, 20] {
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

/// The later races of Goo Bridge: one with everything in it, begun.
fn late_bridge() -> Player {
    let mut game = open("goo-bridge", 0, 2).unwrap();
    game.act(&json!(["set", { "race": 10, "phase": "won", "wait": 0.0 }])).unwrap();
    game.act(&json!(["spot", "on"])).unwrap();
    game.act(&json!(["set", { "phase": "race", "count": 0.0 }])).unwrap();
    game
}

fn set_racers(game: &mut Player, change: impl Fn(&mut Value)) {
    let mut racers = game.state()["racers"].clone();
    change(&mut racers);
    game.act(&json!(["set", { "racers": racers }])).unwrap();
}

#[test]
fn goo_bridges_raft_carries_a_goo_across_without_planks() {
    let mut game = late_bridge();
    let state = game.state();
    let (isle, lane) = (list(&state, "gaps").len() - 1, state["raft"].as_u64().unwrap() as usize);
    let x = [-2.7, 0.0, 2.7][lane];
    let edge = num(&json!({ "z": state["starts"][isle] }), "z") - 9.0;
    set_racers(&mut game, |all| {
        for i in 0..3 { all[i]["x"] = json!(-3.9); all[i]["z"] = json!(-1.0); }
        all[0]["isle"] = json!(isle); all[0]["x"] = json!(x); all[0]["z"] = json!(edge - 0.6); all[0]["lane"] = json!(lane);
    });
    game.act(&json!(["set", { "time": 0.0 }])).unwrap();
    let mut down = Vec::new();
    for _ in 0..400 {
        // (Standing still until it's nearly there, and then walking off, with no planks at any time)
        let me = game.state()["racers"][0].clone();
        let near = num(&me, "z") < edge - list(&state, "gaps")[isle].as_f64().unwrap() * 0.62 + 1.8;
        steer(&mut game, &mut down, 0.0, if near { -1.0 } else { 0.0 });
        game.frame(0.05).unwrap();
        if game.state()["phase"] == "won" { return; }
    }
    panic!("The raft never got there: {}", game.state()["racers"][0]);
}

#[test]
fn goo_bridges_wings_are_fast_and_the_purple_goo_comes_after_planks() {
    let far = |wings: bool| {
        let mut game = late_bridge();
        set_racers(&mut game, |all| { all[0]["fast"] = json!(if wings { 5.0 } else { 0.0 }); });
        let mut down = Vec::new();
        for _ in 0..20 { steer(&mut game, &mut down, 0.0, -1.0); game.frame(0.05).unwrap(); }
        -num(&game.state()["racers"][0], "z")
    };
    assert!(far(true) > far(false) * 1.25);
    let mut game = late_bridge();
    set_racers(&mut game, |all| {
        all[0]["planks"] = json!(4); all[0]["z"] = json!(-4.0);
        all[1]["planks"] = json!(9); all[1]["x"] = json!(-2.6); all[1]["z"] = json!(-4.0);
    });
    run_for(&mut game, 2.0);
    assert_eq!(game.state()["racers"][0]["planks"], 0, "it walks into somebody who stands still");
}

/// Goes past whatever is being said in Goo Evolution.
fn evolution_listens(game: &mut Player) {
    if !list(&game.state(), "talk").is_empty() { game.act(&json!(["spot", "skip"])).unwrap(); }
}

/// Runs the road in Goo Evolution that's open. A clever player works out each gate, eats what's smaller, and goes around the
/// rest. One who doesn't look goes through any gate and into anybody. Gives the state it ends in.
fn run_road(game: &mut Player, clever: bool) -> Value {
    evolution_listens(game);
    let mut down = Vec::new();
    loop {
        let state = game.state();
        if state["phase"] == "won" || state["phase"] == "lost" {
            steer(game, &mut down, 0.0, 0.0);
            run_for(game, 1.2);
            return state;
        }
        let (x, z, power, time) = (num(&state, "x"), num(&state, "z"), num(&state, "power"), num(&state, "time"));
        let rows = list(&state, "rows");
        let near = |r: &&Value| r["done"] == false && num(r, "z") < z + 0.2 && num(r, "z") > z - 16.0;
        let ahead: Vec<&Value> = rows.iter().filter(near).filter(|r| r["kind"] != "hole" && r["kind"] != "wind").collect();
        let after = |g: &Value| { let n = num(g, "n"); match g["op"].as_str().unwrap() { "+" => power + n, "x" => power * n, "-" => power - n, _ => power / n } };
        // When it'll be there
        let then = |r: &Value| time + (z - num(r, "z")) / 6.2;
        let mut to = 0.0;
        if let Some(r) = ahead.first() {
            let turn = (num(r, "z").abs() as i64 / 3) % 2 == 0;
            to = match r["kind"].as_str().unwrap() {
                "drop" => num(r, "x"),
                "gates" => {
                    let left = if clever { after(&r["gates"][0]) > after(&r["gates"][1]) } else { turn };
                    let changed = clever && r["swap"] == true && (then(r) * 1.35).cos() < 0.0;
                    if left != changed { -1.3 } else { 1.3 }
                }
                "spikes" => {
                    let there = |at: f64| ahead.iter().any(|o| o["kind"] == "spikes" && (num(o, "z") - num(r, "z")).abs() < 0.5 && (num(o, "x") - at).abs() < 1.1);
                    [0.0, -1.9, 1.9, -1.3, 1.3].into_iter().filter(|at| !there(*at)).min_by(|a, b| (a - x).abs().total_cmp(&(b - x).abs())).unwrap()
                }
                "ball" => { let there = (then(r) * num(r, "fast") + num(r, "start")).sin() * 1.9; if there > 0.0 { -1.9 } else { 1.9 } }
                _ => {
                    let beside: Vec<&&Value> = ahead.iter().filter(|o| o["kind"] == "foes" && (num(o, "z") - num(r, "z")).abs() < 0.5).collect();
                    let prey = beside.iter().filter(|o| power >= num(o, "n")).max_by(|a, b| num(a, "n").total_cmp(&num(b, "n")));
                    if !clever { if turn { num(r, "x") } else { -num(r, "x") } } else if let Some(prey) = prey { num(prey, "x") } else if beside.len() > 1 { 0.0 } else { -num(r, "x") }
                }
            };
        }
        // Half of the road is missing here, or soon
        if clever && let Some(hole) = rows.iter().find(|r| r["kind"] == "hole" && num(r, "z") > z - 3.0 && num(r, "z") - num(r, "long") < z) {
            let side = num(hole, "side");
            if to * side > -0.4 { to = -0.9 * side; }
        }
        steer(game, &mut down, if (to - x).abs() > 0.12 { to - x } else { 0.0 }, 0.0);
        game.frame(0.03).unwrap();
    }
}

/// Opens a road in Goo Evolution as if the one before was just won.
fn road_at(game: &mut Player, road: i64) {
    game.act(&json!(["set", { "road": road - 1, "phase": "won", "choice": ["shell"], "wait": 0.0, "talk": [], "traits": { "start": 0, "magnet": 0, "shell": -1, "hungry": 0, "lucky": 0 } }])).unwrap();
    game.act(&json!(["spot", "t0"])).unwrap();
}

/// The ten roads made by hand are won with three stars by playing well, even with nothing taken along, and only the first few
/// by going anywhere.
#[test]
fn goo_evolutions_ten_roads_are_won_by_good_choices_alone() {
    let mut game = open("goo-evolution", 0, 1).unwrap();
    let mut said = Vec::new();
    let mut lucky = Vec::new();
    for road in 1..=10 {
        for clever in [true, false] {
            if road > 1 { road_at(&mut game, road); } else { game = open("goo-evolution", 0, 1).unwrap(); }
            assert_eq!(game.state()["traits"]["shell"], 0);
            let end = run_road(&mut game, clever);
            said.push(format!("road {road} {clever}: {} of {}, best {}, stars {}, {:.0}s", end["power"], end["king"], end["best"], end["won"], num(&end, "time")));
            if clever { assert!(end["phase"] == "won" && end["won"] == 3, "{said:#?}"); } else if end["phase"] == "won" { lucky.push(road); }
        }
    }
    assert!(lucky.iter().all(|road| *road < 4), "{lucky:?} won by going anywhere: {said:#?}");
}

/// The tale goes on from road to road, then the endless ones follow. Taking things along can't save careless play for long.
#[test]
fn goo_evolution_goes_on_past_its_ten_roads() {
    let careless = std::sync::atomic::AtomicI64::new(0);
    std::thread::scope(|all| {
        for seed in 1..6 {
            let careless = &careless;
            all.spawn(move || {
                let mut game = open("goo-evolution", 0, seed).unwrap();
                let mut said = Vec::new();
                for road in 1..=20 {
                    assert_eq!(game.state()["road"], road);
                    let end = run_road(&mut game, true);
                    said.push(format!("{road}: {}/{}", end["power"], end["king"]));
                    assert_eq!(end["phase"], "won", "seed {seed}: {said:?}");
                    evolution_listens(&mut game);
                    game.act(&json!(["spot", "t0"])).unwrap();
                }
                assert_eq!((list(&game.state(), "stars").len(), &game.state()["reached"]), (10, &json!(21)));
                // The same roads again, with all of that taken along
                let mut game = open("goo-evolution", 0, seed).unwrap();
                for road in 1..=20 {
                    if run_road(&mut game, false)["phase"] == "won" { if road > 3 { careless.fetch_add(1, std::sync::atomic::Ordering::Relaxed); } } else {
                        game.act(&json!(["set", { "phase": "won", "choice": ["start", "magnet", "shell", "hungry", "lucky"], "wait": 0.0 }])).unwrap();
                    }
                    evolution_listens(&mut game);
                    game.act(&json!(["spot", format!("t{}", (seed + road) % 3)])).unwrap();
                }
            });
        }
    });
    let careless = careless.into_inner();
    assert!(careless < 30, "going anywhere won {careless} of 85 later roads");
}

/// The map opens any road that's been reached, keeps the best stars, and a road won before gives nothing more to take along.
#[test]
fn goo_evolution_keeps_its_stars_on_the_map() {
    let mut game = open("goo-evolution", 0, 1).unwrap();
    for _ in 1..=2 {
        assert_eq!(run_road(&mut game, true)["phase"], "won");
        evolution_listens(&mut game);
        assert!(!game.spots().iter().any(|spot| spot.id == "map"), "leaving now would lose what's to be chosen");
        game.act(&json!(["spot", "t0"])).unwrap();
    }
    evolution_listens(&mut game);
    run_for(&mut game, 1.0);
    let was = num(&game.state(), "z");
    game.act(&json!(["spot", "map"])).unwrap();
    run_for(&mut game, 1.0);
    assert_eq!(num(&game.state(), "z"), was, "the road waits while the map is open");
    let stops: Vec<_> = game.spots().iter().filter(|spot| spot.id.starts_with("stop")).map(|spot| spot.id.clone()).collect();
    assert_eq!(stops, ["stop1", "stop2", "stop3"]);
    game.act(&json!(["spot", "close"])).unwrap();
    assert_eq!(game.state()["phase"], "run");
    game.act(&json!(["key", "m"])).unwrap();
    game.act(&json!(["spot", "stop1"])).unwrap();
    assert_eq!(game.state()["talk"], json!([]), "nobody says it twice");
    game.act(&json!(["set", { "best": 100_000 }])).unwrap();
    let traits = game.state()["traits"].clone();
    assert_eq!(run_road(&mut game, true)["won"], 1);
    assert_eq!((&game.state()["stars"], &game.state()["choice"], &game.state()["reached"]), (&json!([3, 3]), &json!([]), &json!(3)));
    game.act(&json!(["spot", "go"])).unwrap();
    assert_eq!((&game.state()["road"], &game.state()["traits"]), (&json!(2), &traits));
}

/// Wind carries the goo off, a hole takes a quarter, and gates that change places give what's in front of it as it goes through.
#[test]
fn goo_evolution_has_wind_holes_and_gates_that_change_places() {
    let on_road = |rows: Value| {
        let mut game = open("goo-evolution", 0, 1).unwrap();
        evolution_listens(&mut game);
        game.act(&json!(["set", { "rows": rows, "power": 100 }])).unwrap();
        game
    };
    let mut game = on_road(json!([{ "kind": "wind", "z": 0.0, "way": 1, "long": 40.0, "done": false }]));
    run_for(&mut game, 2.0);
    assert!(num(&game.state(), "x") > 1.2);
    game.key("ArrowLeft").unwrap();
    run_for(&mut game, 1.0);
    assert!(num(&game.state(), "x") < -2.0, "it can still get to both sides");
    for (side, left) in [(-1, 75), (1, 100)] {
        let mut game = on_road(json!([{ "kind": "hole", "z": -6.0, "side": side, "long": 8.0, "done": false }]));
        game.key("ArrowRight").unwrap();
        run_for(&mut game, 0.2);
        game.key_up("ArrowRight");
        if side < 0 { game.act(&json!(["set", { "aim": -1.0 }])).unwrap(); } else { game.act(&json!(["set", { "aim": -0.5 }])).unwrap(); }
        run_for(&mut game, 4.0);
        assert_eq!(game.state()["power"], left);
        assert_eq!(num(&game.state(), "x") > 0.0, side < 0, "it's back on the road");
    }
    for z in [-8.0, -16.0, -24.0] {
        let mut game = on_road(json!([{ "kind": "gates", "z": z, "swap": true, "gates": [{ "op": "+", "n": 1 }, { "op": "+", "n": 2 }], "done": false }]));
        game.act(&json!(["set", { "aim": -1.3 }])).unwrap();
        let mut time = 0.0;
        while game.state()["power"] == 100 { game.frame(0.03).unwrap(); time = num(&game.state(), "time"); assert!(time < 9.0); }
        assert_eq!(game.state()["power"], if (time * 1.35).cos() > 0.0 { 101 } else { 102 });
    }
}

/// A game kept from before the ten roads goes on at its road, with everything it took along and a star for each road won.
#[test]
fn goo_evolution_opens_a_save_from_before_its_ten_roads() {
    for (road, phase) in [(1, "run"), (4, "run"), (7, "won"), (10, "won"), (14, "run"), (14, "lost"), (14, "won")] {
        let mut game = open("goo-evolution", 0, 3).unwrap();
        let mut kept: Value = serde_json::from_str(&game.save()).unwrap();
        let state = kept.get_mut("state").expect("a save has its state").as_object_mut().unwrap();
        for new in ["stars", "reached", "won", "before", "told", "talk", "said", "quiet", "best", "blown"] { state.remove(new); }
        state["road"] = json!(road);
        state["phase"] = json!(phase);
        state["traits"]["magnet"] = json!(road - 1);
        if phase == "won" { state["choice"] = json!(["shell", "lucky", "start"]); }
        assert!(game.restore(&kept.to_string()).unwrap());
        game.items(false).unwrap();
        evolution_listens(&mut game);
        let won = phase == "won";
        let now = game.state();
        assert_eq!((&now["road"], &now["traits"]["magnet"], list(&now, "stars").len() as i64), (&json!(road), &json!(road - 1), (road - 1 + i64::from(won)).min(10)));
        if won { run_for(&mut game, 1.0); game.act(&json!(["spot", "t0"])).unwrap(); assert_eq!(game.state()["traits"]["shell"], 1); }
        assert_eq!(run_road(&mut game, true)["phase"], "won", "road {road} {phase}");
    }
}

/// Tumble and Flicker are freed where they're kept, and the goo is ready for the King of Gloom at the end.
#[test]
fn goo_evolution_tells_its_tale_once() {
    let mut game = open("goo-evolution", 0, 1).unwrap();
    for (road, who) in [(4, "tumble"), (8, "flicker"), (10, "king")] {
        road_at(&mut game, road);
        assert!(!list(&game.state(), "talk").is_empty(), "road {road} begins with a line");
        run_road(&mut game, true);
        let talk = list(&game.state(), "talk").clone();
        assert!(talk.iter().any(|line| line[0] == who), "{talk:?}");
        for _ in &talk {
            run_for(&mut game, 0.5);
            game.act(&json!(["spot", "next"])).unwrap();
        }
        assert_eq!(game.state()["talk"], json!([]));
        road_at(&mut game, road);
        assert_eq!(game.state()["talk"], json!([]), "nobody says it twice");
    }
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
fn goo_harvests_visitors_pay_more_and_golden_plants_shine() {
    let mut game = open("goo-harvest", 0, 1).unwrap();
    // (Set as in a farm from before there were visitors)
    game.act(&json!(["set", { "x": 3.3, "z": 1.3, "held": [20, 0, 0, 0], "next_ask": null, "helped": null, "asks": null, "golden": null }])).unwrap();
    let mut came = false;
    for _ in 0..400 {
        game.frame(0.05).unwrap();
        came |= !game.state()["asks"].is_null();
        if came && game.state()["helped"] == 1 { break; }
    }
    let state = game.state();
    let sold = state["sold"][0].as_i64().unwrap();
    assert!(sold > 0 && state["coins"] == sold * 6 && list(&state, "held")[0] == 20 - sold, "{state}");
    // Cutting the golden one pays there and then
    game.act(&json!(["set", { "x": -4.0, "z": -4.6, "golden": [0, 24], "held": [0, 0, 0, 0], "coins": 0 }])).unwrap();
    run_for(&mut game, 0.2);
    assert!(game.state()["golden"].is_null() && game.state()["coins"].as_i64() > Some(0));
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

/// Any factory can be played again from the map for the stars it missed, and a look at the map leaves the belts where they are.
/// A game kept from before there was a map has all its stars on it.
#[test]
fn goo_factorys_map_goes_back_to_any_factory_and_keeps_every_star() {
    let mut game = open("goo-factory", 0, 1).unwrap();
    game.act(&json!(["set", { "stage": 4, "stars": [3, 1, 2], "trek": null }])).unwrap();
    game.act(&json!(["spot", "again"])).unwrap_err();
    game.frame(0.05).unwrap();
    let state = game.state();
    assert_eq!((&state["trek"]["stars"], &state["trek"]["reached"]), (&json!([3, 1, 2]), &json!(4)), "{}", state["trek"]);
    let laid = |game: &mut Player| {
        let state = game.state();
        let mut at = state["at"].clone();
        for path in list(&state, "answer") {
            for (i, cell) in path.as_array().unwrap().iter().enumerate() {
                for _ in 0..20 {
                    let ((r, c), (to_r, to_c)): ((i64, i64), (i64, i64)) = (serde_json::from_value(at.clone()).unwrap(), serde_json::from_value(cell.clone()).unwrap());
                    let key = if r < to_r { "ArrowDown" } else if r > to_r { "ArrowUp" } else if c < to_c { "ArrowRight" } else if c > to_c { "ArrowLeft" } else { break };
                    game.key(key).unwrap();
                    game.key_up(key);
                    at = game.state()["at"].clone();
                }
                if i == 0 { game.key(" ").unwrap(); }
            }
            game.key_up(" ");
        }
    };
    // Back to the second, for three stars there
    game.key("m").unwrap();
    game.act(&json!(["spot", "stop2"])).unwrap();
    assert_eq!(game.state()["stage"], 2);
    laid(&mut game);
    assert_eq!(game.state()["phase"], "run");
    run_for(&mut game, 5.5);
    let state = game.state();
    assert_eq!((&state["trek"]["stars"], &state["stars"], &state["trek"]["reached"]), (&json!([3, 3, 2]), &json!([3, 3, 2]), &json!(4)));
    // The map's own button goes on to the one that's next, and a look at the map changes nothing there
    game.act(&json!(["spot", "map"])).unwrap();
    game.act(&json!(["spot", "play"])).unwrap();
    assert_eq!(game.state()["stage"], 4);
    game.key("h").unwrap();
    game.key("h").unwrap();
    let belts = game.state()["belts"].clone();
    assert!(belts.as_array().unwrap().iter().any(|b| b.as_array().unwrap().len() > 2), "{belts}");
    game.act(&json!(["spot", "map"])).unwrap();
    game.act(&json!(["spot", "shut"])).unwrap();
    assert_eq!(game.state()["belts"], belts);
}

/// A map leads back to every level that was won, with its stars, also for a game kept from before there was a map. Going there
/// takes nothing away, and the map isn't offered once something's on its way, so nobody loses a try by it.
#[test]
fn a_map_leads_back_to_every_level_that_was_won() {
    for (id, level, first) in [("goo-escape", "level", 0), ("goo-rescue", "level", 0), ("pull-the-goo", "room", 0), ("goo-factory", "stage", 1), ("goo-tower", "stage", 1)] {
        let mut game = open(id, 0, 1).unwrap();
        // (Goo Tower kept its stars by the level's number)
        let stars = if id == "goo-tower" { json!({ level: first + 3, "got": { "1": 3, "3": 2 }, "trek": null }) } else { json!({ level: first + 3, "stars": [3, 1, 2], "trek": null }) };
        game.act(&json!(["set", stars])).unwrap();
        game.key("m").unwrap();
        let state = game.state();
        assert_eq!((&state["trek"]["screen"], &state["trek"]["stars"], &state["trek"]["reached"]), (&json!("map"), &json!([3, 1, 2]), &json!(4)), "{id}");
        // One that isn't open yet stays shut
        game.act(&json!(["spot", "stop5"])).ok();
        assert_eq!(game.state()["trek"]["screen"], "map", "{id}");
        game.act(&json!(["spot", "stop2"])).unwrap();
        let state = game.state();
        assert_eq!((&state["trek"]["screen"], &state[level], &state["trek"]["reached"], &state["trek"]["stars"]), (&json!("play"), &json!(first + 1), &json!(4), &json!([3, 1, 2])), "{id}");
        // The next one is still there to go on with, and the map closes on the same level
        game.act(&json!(["spot", "map"])).unwrap();
        game.act(&json!(["spot", "shut"])).unwrap();
        assert_eq!(game.state()[level], first + 1, "{id}");
        game.act(&json!(["spot", "map"])).unwrap();
        game.act(&json!(["spot", "play"])).unwrap();
        assert_eq!(game.state()[level], first + 3, "{id}");
        run_for(&mut game, 0.5);
        match id {
            "goo-escape" => game.act(&json!(["pull", 0.5, 0.8, 0.5, 0.9])).unwrap(),
            "goo-tower" => { game.key(" ").unwrap(); }
            "pull-the-goo" => { let pin = game.spots().iter().find(|s| s.id.starts_with("pin")).unwrap().id.clone(); game.act(&json!(["spot", pin])).unwrap() }
            _ => continue,
        };
        game.key("m").unwrap();
        assert_eq!(game.state()["trek"]["screen"], "play", "{id}: the map stopped a try");
    }
}

/// One moment of somebody playing Goo Outpost: by day gathering what the next thing needs and building it, and by night staying
/// by the lighthouse on the side they come from. In fog, that's beside a tower.
fn outpost_moment(game: &mut Player, down: &mut Vec<&'static str>, builds: bool, guards: bool) {
    let state = game.state();
    let sites = list(&state, "sites");
    let (x, z) = (num(&state, "x"), num(&state, "z"));
    let away = |to: (f64, f64)| (to.0 - x, to.1 - z);
    let mut to = (0.0, 0.0);
    if state["phase"] == "night" {
        let near = list(&state, "foes").iter().map(|f| (num(f, "x"), num(f, "z"))).min_by(|a, b| a.0.hypot(a.1).total_cmp(&b.0.hypot(b.1)));
        if let Some(f) = near && guards {
            let far = f.0.hypot(f.1).max(0.1);
            // A step back from whoever's too close
            to = if away(f).0.hypot(away(f).1) < 1.6 { (-away(f).0, -away(f).1) } else { away((f.0 / far * 2.6, f.1 / far * 2.6)) };
            // Off the red circle of a stomp, and to a tower full of goo when nobody's by it
            if let Some(m) = list(&state, "marks").iter().find(|m| m["site"] == -1 && away((num(m, "x"), num(m, "z"))).0.hypot(away((num(m, "x"), num(m, "z"))).1) < num(m, "r") + 0.6) {
                to = (-away((num(m, "x"), num(m, "z"))).0, -away((num(m, "x"), num(m, "z"))).1);
            } else if let Some(s) = sites.iter().find(|s| s["stuck"].as_f64().unwrap_or(0.0) > 0.0 && list(&state, "foes").iter().all(|f| (num(f, "x") - num(s, "x")).hypot(num(f, "z") - num(s, "z")) > 2.4)) {
                to = away((num(s, "x") * 0.76, num(s, "z") * 0.76));
            }
            if to.0.hypot(to.1) < 0.4 { to = (0.0, 0.0); }
        }
    } else if builds {
        // What's next: a hut, a tower, a quarry, and then whatever has the lowest level
        let level = |i: usize| sites[i]["level"].as_i64().unwrap();
        let next = [7, 1, 4, 8].into_iter().find(|i| level(*i) == 0).or_else(|| (0..9).filter(|i| level(*i) < [5, 4, 4, 4, 4, 4, 4, 3, 3][*i]).min_by_key(|i| (level(*i) * 2 + i64::from(*i == 0 || *i > 6), *i)));
        if let Some(next) = next {
            let (s, l) = (&sites[next], level(next) as usize);
            let cost = match next { 0 => [10 + l as i64 * 12, 14 + l as i64 * 16], 7 => [[14, 0], [18, 10], [26, 22]][l], 8 => [[16, 4], [22, 12], [30, 26]][l], _ => [[10, 0], [12, 10], [20, 22], [32, 38]][l] };
            let need = [("tree", "wood", 0), ("rock", "stone", 1)].map(|(kind, store, i)| (kind, cost[i] - s["paid"][i].as_i64().unwrap() - state[store].as_i64().unwrap()));
            let dry = state["tonight"]["twist"] != "flood";
            let short = need.into_iter().find(|(kind, n)| *n > 0 && (dry || *kind == "tree"));
            if let Some((kind, _)) = short {
                let node = list(&state, "nodes").iter().filter(|n| n["kind"] == kind && n["left"] != 0).map(|n| away((num(n, "x"), num(n, "z")))).min_by(|a, b| a.0.hypot(a.1).total_cmp(&b.0.hypot(b.1)));
                if let Some(n) = node && n.0.hypot(n.1) > 1.3 { to = n; }
            } else {
                let (sx, sz) = (num(s, "x"), num(s, "z"));
                to = away(match next { 0 => (0.0, 2.3), 7 | 8 => (sx, sz + 1.15), _ => (sx * 0.76, sz * 0.76) });
                if to.0.hypot(to.1) < 0.5 { to = (0.0, 0.0); }
            }
        }
    }
    // Around the lighthouse
    if x.hypot(z) < 1.7 && to.0 * x + to.1 * z < 0.0 { to = (-z, x); }
    steer(game, down, to.0, to.1);
    // (It decides about as often as a person does)
    for _ in 0..4 { game.frame(0.055).unwrap(); }
}

/// Plays a day and its night to the end. Gives the stars, or 0 when the light went out.
fn outpost_night(game: &mut Player, builds: bool, guards: bool) -> i64 {
    let mut down = Vec::new();
    if game.state()["talk"] != json!([]) { game.act(&json!(["spot", "skip"])).unwrap(); }
    if !builds { game.act(&json!(["spot", "defend"])).unwrap(); }
    for _ in 0..6000 {
        let phase = game.state()["phase"].clone();
        if phase == "won" || phase == "lost" {
            steer(game, &mut down, 0.0, 0.0);
            if game.state()["talk"] != json!([]) { game.act(&json!(["spot", "skip"])).unwrap(); }
            run_for(game, 1.3);
            return if phase == "won" { game.state()["won"].as_i64().unwrap() } else { 0 };
        }
        outpost_moment(game, &mut down, builds, guards);
    }
    panic!("the night never ends: {}", game.state())
}

/// Goes to a night, with the outpost its data gives for it.
fn outpost_at(seed: u64, night: i64) -> Player {
    let mut game = open("goo-outpost", 0, seed).unwrap();
    game.act(&json!(["set", { "day": night - 1, "phase": "won", "wait": 0.0, "talk": [] }])).unwrap();
    game.act(&json!(["spot", "on"])).unwrap();
    assert_eq!(game.state()["day"], night);
    game
}

/// All ten nights in a row, with what's built by day. The ship comes, everybody has had their say, and the nights go on.
#[test]
fn goo_outposts_ten_nights_can_be_held_by_building() {
    std::thread::scope(|all| {
        for seed in 1..5 {
            all.spawn(move || {
                let mut game = open("goo-outpost", 0, seed).unwrap();
                let mut lost = Vec::new();
                while game.state()["day"] != 11 {
                    let day = game.state()["day"].as_i64().unwrap();
                    if outpost_night(&mut game, true, true) == 0 { lost.push(day); }
                    assert!(lost.len() < 5, "seed {seed}: the light went out on nights {lost:?}");
                    game.act(&json!(["spot", "on"])).unwrap();
                }
                let state = game.state();
                assert!(list(&state, "stars").len() == 10 && list(&state, "stars").iter().all(|s| s.as_i64().unwrap() > 0), "{}", state["stars"]);
                assert!(list(&state, "told").iter().any(|part| part == "held10"));
                assert!(outpost_night(&mut game, true, true) > 0, "seed {seed}: the first night after the ship is too hard");
            });
        }
    });
}

/// Each night can be held with the outpost its data gives, and from the fifth on, standing still loses nearly all of them.
#[test]
fn goo_outposts_nights_can_each_be_held_but_not_by_standing_still() {
    std::thread::scope(|all| {
        for night in 1..=10 {
            all.spawn(move || {
                let held = |seed, plays| outpost_night(&mut outpost_at(seed as u64 + 1, night), plays, plays) > 0;
                assert!(enough(3, 4, |seed| held(seed, true)), "night {night} was held less than 3 times of 4 by playing well");
                // (Before the fifth, standing still may do)
                assert!(night < 5 || enough(3, 4, |seed| !held(seed, false)), "night {night} was held twice of 4 or more by standing still");
            });
        }
    });
}

/// A foe close to the lighthouse, as they are once they've landed.
fn outpost_foe(kind: &str, x: f64, z: f64, hp: f64) -> Value {
    json!({ "id": 900, "kind": kind, "x": x, "z": z, "hp": hp, "most": hp, "hurt": 0.0, "hit": 0.6, "shield": if kind == "shell" { 2 } else { 0 }, "called": false })
}

/// What each night's twist does: a flood leaves no stone, towers see far in fog only near you, only your shots break a shield,
/// a thief gives back what it took, the captain calls for help, and the ship's night ends by the clock.
#[test]
fn goo_outposts_nights_each_have_their_twist() {
    let night = |n: i64, set: Value| {
        let mut game = outpost_at(1, n);
        game.act(&json!(["spot", "skip"])).unwrap();
        game.act(&json!(["spot", "defend"])).unwrap();
        game.act(&json!(["set", { "coming": [] }])).unwrap();
        game.act(&json!(["set", set])).unwrap();
        game
    };
    let mut names: Vec<_> = (1..=10).map(|n| outpost_at(1, n).state()["tonight"]["name"].clone()).collect();
    names.dedup();
    assert_eq!(names.len(), 10);

    // Captain Snuff stomps on whoever stands beside him, a red circle first. (As an older save has him)
    let beside = |x: f64| {
        let mut game = night(5, json!({ "x": x, "z": 5.0, "fire": 99.0, "foes": [outpost_foe("snuff", 0.0, 6.0, 500.0)] }));
        let mut shown = 0;
        for _ in 0..260 {
            game.frame(0.02).unwrap();
            let state = game.state();
            if num(&state, "dizzy") > 0.0 { break; }
            if !list(&state, "marks").is_empty() { shown += 1; }
        }
        (num(&game.state(), "dizzy") > 0.0, shown)
    };
    assert!(beside(1.6).0 && beside(1.6).1 > 20, "{:?}", beside(1.6));
    assert!(!beside(7.0).0);
    // From further off he throws goo at a tower, which is stuck till somebody stands beside it
    let mut game = night(5, json!({ "x": 0.0, "z": -6.0, "fire": 99.0, "foes": [outpost_foe("snuff", 2.0, 7.0, 500.0)] }));
    let stuck = |game: &Player| list(&game.state(), "sites").iter().find(|s| s["stuck"].as_f64().unwrap_or(0.0) > 0.0).cloned();
    for _ in 0..200 { if stuck(&game).is_some() { break; } run_for(&mut game, 0.05); }
    let tower = stuck(&game).expect("no tower was ever hit");
    game.act(&json!(["set", { "x": num(&tower, "x") * 0.76, "z": num(&tower, "z") * 0.76, "foes": [outpost_foe("foe", -2.0, -11.0, 500.0)] }])).unwrap();
    run_for(&mut game, 1.6);
    assert!(stuck(&game).is_none());

    // The flood: a whole day beside a rock gives nothing, and neither does the quarry
    let mut game = outpost_at(1, 4);
    game.act(&json!(["spot", "skip"])).unwrap();
    let rock = list(&game.state(), "nodes").iter().find(|n| n["kind"] == "rock").unwrap().clone();
    game.act(&json!(["set", { "x": rock["x"], "z": rock["z"] }])).unwrap();
    run_for(&mut game, 8.0);
    assert!(game.state()["stone"] == 0 && num(&game.state(), "wood") > 0.0, "{}", game.state()["stone"]);
    game.act(&json!(["spot", "defend"])).unwrap();
    assert_eq!(game.state()["stone"], 0);

    // Fog: the tower at 2.15, 3.72 shoots at a goo 4 away from it only when you're near
    for (x, z, shoots) in [(-8.0, -5.0, false), (0.5, 3.0, true)] {
        let mut game = night(6, json!({ "x": x, "z": z, "fire": 99.0, "foes": [outpost_foe("foe", 4.2, 7.2, 500.0)] }));
        game.frame(0.05).unwrap();
        assert_eq!(!list(&game.state(), "shots").is_empty(), shoots, "from {x}, {z}");
    }

    // A shield: a tower's shot takes little, two of yours break it, and then it's like any other
    let hit = |shield: i64, mine: bool| {
        let mut foe = outpost_foe("shell", 0.0, 9.0, 50.0);
        foe["shield"] = json!(shield);
        let mut game = night(9, json!({ "x": -9.0, "z": 0.0, "foes": [foe], "shots": [{ "x": 0.0, "y": 0.5, "z": 9.1, "to": 900, "power": 2.0, "mine": mine }] }));
        game.frame(0.05).unwrap();
        let foe = game.state()["foes"][0].clone();
        (50.0 - num(&foe, "hp"), foe["shield"].as_i64().unwrap())
    };
    let (scratch, kept) = hit(2, false);
    assert!(scratch > 0.0 && scratch < 0.5 && kept == 2);
    assert_eq!((hit(2, true), hit(1, true), hit(0, true), hit(0, false)), ((0.0, 1), (0.0, 0), (2.0, 0), (2.0, 0)));

    // A thief fills its sack, and gives it all back when it's popped
    let mut game = night(7, json!({ "x": 0.0, "z": 9.0, "fire": 999.0, "wood": 30, "stone": 5, "foes": [outpost_foe("thief", -2.7, 1.25, 9000.0)] }));
    for _ in 0..20 { game.frame(0.05).unwrap(); if game.state()["foes"][0]["loot"].is_array() { break; } }
    assert_eq!(game.state()["foes"][0]["loot"], json!([12, 5]));
    let had = num(&game.state(), "wood");
    assert!(had < 20.0);
    let mut foe = game.state()["foes"][0].clone();
    foe["hp"] = json!(0.1);
    game.act(&json!(["set", { "foes": [foe], "shots": [{ "x": foe["x"], "y": 0.5, "z": foe["z"], "to": 900, "power": 2.0, "mine": true }] }])).unwrap();
    game.frame(0.05).unwrap();
    assert!(num(&game.state(), "wood") >= had + 12.0, "{}", game.state()["wood"]);

    // The captain
    let mut game = night(5, json!({ "x": 0.0, "z": -9.0, "foes": [outpost_foe("snuff", 0.0, 9.0, 60.0)], "shots": [{ "x": 0.0, "y": 0.5, "z": 9.1, "to": 900, "power": 40.0, "mine": true }] }));
    game.frame(0.05).unwrap();
    game.frame(0.05).unwrap();
    assert_eq!(list(&game.state(), "foes").len(), 4, "he calls three");

    // The ship comes at sunrise, whoever's still there
    let mut game = night(10, json!({ "night": 74.8, "foes": [outpost_foe("foe", 0.0, 12.0, 9000.0)] }));
    assert_eq!(game.state()["phase"], "night");
    run_for(&mut game, 0.5);
    assert_eq!((&game.state()["phase"], &game.state()["talk"][0][0]), (&json!("won"), &json!("tansy")));
}

/// A crate gives what's in it once. Whoever is found goes along, carries, and is there again the next time that day is played.
#[test]
fn goo_outposts_days_bring_a_crate_and_somebody_to_find() {
    let mut game = outpost_at(1, 2);
    game.act(&json!(["spot", "skip"])).unwrap();
    let state = game.state();
    game.act(&json!(["set", { "x": state["crate"]["x"], "z": state["crate"]["z"], "wood": 0, "stone": 0, "nodes": [] }])).unwrap();
    for _ in 0..3 { game.frame(0.05).unwrap(); }
    assert_eq!((&game.state()["wood"], &game.state()["stone"], &game.state()["crate"]), (&json!(0), &json!(12), &json!(null)));
    game.act(&json!(["set", { "x": state["lost"]["x"], "z": state["lost"]["z"] }])).unwrap();
    game.frame(0.05).unwrap();
    assert_eq!((&game.state()["saved"], &game.state()["lost"]["found"]), (&json!([2]), &json!(true)));
    let (x, z) = (num(&game.state(), "x"), num(&game.state(), "z"));
    game.act(&json!(["set", { "work": 0.0, "nodes": [{ "kind": "tree", "x": x, "z": z, "left": 8, "back": 0.0, "look": 0 }] }])).unwrap();
    game.frame(0.05).unwrap();
    assert_eq!(game.state()["wood"], 2);
    game.act(&json!(["set", { "day": 1, "phase": "won", "wait": 0.0 }])).unwrap();
    game.act(&json!(["spot", "on"])).unwrap();
    assert_eq!(game.state()["lost"]["found"], true);
}

/// The map opens each night that's been reached, as the outpost was that morning. It keeps the best stars and the best outpost.
#[test]
fn goo_outpost_keeps_its_stars_and_outposts_on_the_map() {
    let mut game = open("goo-outpost", 0, 1).unwrap();
    for _ in 0..3 {
        assert!(outpost_night(&mut game, true, true) > 0);
        game.act(&json!(["spot", "on"])).unwrap();
    }
    game.act(&json!(["spot", "skip"])).unwrap();
    let levels = |game: &Player| list(&game.state(), "sites").iter().map(|s| s["level"].as_i64().unwrap()).collect::<Vec<_>>();
    let (stars, built) = (game.state()["stars"].clone(), levels(&game));
    game.act(&json!(["spot", "map"])).unwrap();
    let stops: Vec<_> = game.spots().iter().filter(|spot| spot.id.starts_with("stop")).map(|spot| spot.id.clone()).collect();
    assert_eq!(stops, ["stop1", "stop2", "stop3", "stop4"]);
    let clock = game.state()["clock"].clone();
    run_for(&mut game, 1.0);
    assert_eq!(game.state()["clock"], clock, "the day waits while the map is open");
    game.act(&json!(["spot", "stop3"])).unwrap();
    assert_eq!((&game.state()["day"], &game.state()["phase"], &game.state()["talk"]), (&json!(3), &json!("day"), &json!([])), "and nobody says it twice");
    assert_ne!(levels(&game), built);
    // Held with one star and nothing new built, which takes nothing away
    game.act(&json!(["spot", "defend"])).unwrap();
    game.act(&json!(["set", { "coming": [], "foes": [], "hp": 1 }])).unwrap();
    run_for(&mut game, 1.5);
    assert_eq!((&game.state()["won"], &game.state()["stars"], &game.state()["reached"]), (&json!(1), &stars, &json!(4)));
    game.act(&json!(["spot", "on"])).unwrap();
    assert_eq!((&game.state()["day"], levels(&game)), (&json!(4), built));
}

/// When the light goes out, it can be lit again: the night goes on with whoever was there farther off, and is worth one star.
#[test]
fn goo_outposts_light_can_be_lit_again() {
    let mut game = outpost_at(1, 3);
    game.act(&json!(["set", { "talk": [] }])).unwrap();
    game.act(&json!(["spot", "defend"])).unwrap();
    game.act(&json!(["set", { "hp": 1, "coming": [], "foes": [outpost_foe("foe", 0.0, -1.5, 90.0), outpost_foe("foe", 12.0, 0.0, 90.0)] }])).unwrap();
    for _ in 0..60 { if game.state()["phase"] == "lost" { break; } run_for(&mut game, 0.1); }
    assert_eq!(game.state()["phase"], "lost");
    run_for(&mut game, 1.2);
    game.act(&json!(["spot", "light"])).unwrap();
    let state = game.state();
    assert_eq!((&state["phase"], list(&state, "foes").len()), (&json!("night"), 2));
    assert!(num(&state, "hp") > 5.0 && list(&state, "foes").iter().all(|f| num(f, "x").hypot(num(f, "z")) > 8.9), "{state}");
    game.act(&json!(["set", { "foes": [] }])).unwrap();
    run_for(&mut game, 0.2);
    assert_eq!((&game.state()["phase"], &game.state()["won"]), (&json!("won"), &json!(1)));
}

/// A game kept from before the lighthouse goes on at its day with all that was built, and a star for every night it held.
#[test]
fn goo_outpost_opens_a_save_from_before_its_nights() {
    for (post, day, phase, now, stars) in [(1, 6, "day", 6, 5), (1, 6, "night", 6, 5), (1, 3, "lost", 3, 2), (1, 10, "won", 11, 10), (3, 4, "day", 4, 10)] {
        let mut game = open("goo-outpost", 0, 3).unwrap();
        let mut saved: Value = serde_json::from_str(&game.save()).unwrap();
        {
            let old = saved["state"].as_object_mut().unwrap();
            for new in ["stars", "reached", "dawns", "talk", "said", "told", "quiet", "before", "won", "pan", "tonight"] { old.remove(new); }
            for (i, level) in [2, 2, 1, 1, 1, 1, 1, 1, 1].into_iter().enumerate() { old["sites"][i]["level"] = json!(level); }
            old["sites"][0]["paid"] = json!([7, 3]);
            let wave = json!([{ "kind": "king", "at": 0.4, "side": 90 }]);
            old.extend(json!({ "post": post, "day": day, "phase": phase, "wood": 20, "stone": 9, "sides": [90], "wave": wave, "coming": wave, "night": 2.0, "foes": [{ "id": 1, "kind": "king", "x": 0.0, "z": 5.0, "hp": 9.0, "most": 9.0, "hurt": 0.0, "hit": 0.6 }], "shots": [{ "x": 0.0, "y": 1.0, "z": 0.0, "to": 1, "power": 1.0, "age": 0.0 }] }).as_object().unwrap().clone());
        }
        assert!(game.restore(&saved.to_string()).unwrap());
        game.items(false).unwrap();
        run_for(&mut game, 0.5);
        let state = game.state();
        assert_eq!((&state["day"], &state["phase"], list(&state, "stars").len()), (&json!(now), &json!("day"), stars), "post {post}, day {day}, {phase}");
        assert_eq!((&state["wood"], &state["stone"], &state["sites"][0]["level"]), (&json!(27), &json!(12), &json!(2)), "nothing that was built or half paid is lost");
        assert_eq!(state["talk"][0][0], "wick");
        game.act(&json!(["spot", "skip"])).unwrap();
        run_for(&mut game, 0.5);
        game.act(&json!(["spot", "defend"])).unwrap();
        run_for(&mut game, 3.0);
        assert_eq!(game.state()["phase"], "night");
    }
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
        // (The wave may have ended just now)
        if wait > 0.0 || game.state()["phase"] != "play" { continue; }
        let state = game.state();
        let at = |f: &Value, later: f64| { let part = (num(f, "part") + num(f, "speed") * later).min(1.0); (num(f, "fx") + (num(f, "tx") - num(f, "fx")) * part, num(f, "fy") + (1.25 - num(f, "fy")) * part) };
        let mut falls: Vec<&Value> = list(&state, "falls").iter().filter(|f| f["kind"] != "gift" && f["kind"] != "friend" && at(f, 0.0).1 > 0.15).collect();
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

/// The giant shows what it's about to do for most of a second. Left alone it costs houses, and burst right then, it loses two.
#[test]
fn goo_sky_guards_giant_shows_its_throws_and_can_be_caught_out() {
    let wave = |hp: i64| {
        let mut game = open("goo-sky-guard", 0, 1).unwrap();
        game.act(&json!(["set", { "wave": 5, "coming": [], "falls": [{ "kind": "boss", "fx": 0.5, "fy": -0.04, "tx": 0.39, "part": 0.2, "speed": 0.03, "hp": hp, "safe": 0.0, "turn": 0 }] }])).unwrap();
        game
    };
    let giant = |game: &Player| list(&game.state(), "falls").iter().find(|f| f["kind"] == "boss").cloned().unwrap();
    let mut game = wave(5);
    let (mut shown, mut most) = (0, 0);
    for _ in 0..500 { game.frame(0.02).unwrap(); shown = if giant(&game)["act"] == "drop" { shown + 1 } else { 0 }; most = most.max(shown); }
    let standing = list(&game.state(), "houses").iter().filter(|h| **h == json!(true)).count();
    assert!(most > 40 && standing < 6, "shown for {most}, {standing} houses left");
    let mut game = wave(5);
    while giant(&game)["act"] != "drop" { game.frame(0.02).unwrap(); }
    let g = giant(&game);
    game.act(&json!(["set", { "bursts": [{ "x": 0.5 - 0.11 * num(&g, "part"), "y": -0.04 + 1.29 * num(&g, "part"), "age": 0.3, "long": 1.15, "most": 0.1, "id": 1 }] }])).unwrap();
    game.frame(0.02).unwrap();
    assert_eq!((giant(&game)["hp"].as_i64(), giant(&game)["act"].as_str()), (Some(3), Some("")));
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
                        // A wrong answer gives a second look. The first question gets two, which shows the answer and waits for Next
                        for wrong in 1..=[2, 1].get(at).copied().unwrap_or(0) {
                            game.act(&json!(["spot", ((answer + wrong) % options.len()).to_string()])).unwrap();
                        }
                        if at == 0 {
                            run_for(&mut game, 1.5);
                            assert_eq!(game.state()["at"], 0, "it went on by itself after two wrong answers in {place}");
                            game.act(&json!(["spot", "next"])).unwrap();
                        } else {
                            game.act(&json!(["spot", answer.to_string()])).unwrap();
                            run_for(&mut game, state["q"]["show"].as_f64().unwrap_or(1.3) as f32 + 0.2);
                        }
                    }
                    assert!(game.has_won(), "{game_id} level {level} seed {seed} didn't finish");
                    assert_eq!((&game.state()["right"], &game.state()["second"]), (&json!(8), &json!(1)));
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
        let top = read(&q["top"]);
        let same = ways(top.clone());
        let mirrored = ways(top.iter().map(|p| [-p[0], p[1], p[2]]).collect());
        assert!(!same.contains(&mirrored[0]), "it's the same as its mirror image");
        let all = if q["flips"] == true { mirrored } else { same };
        only(q, |o| { let o = settle(&read(o)); assert!(o != settle(&top), "one is the same without turning"); all.contains(&o) })
    });
}

#[test]
fn block_counts_answer_is_how_many_blocks_there_are() {
    ten_questions("block-count", |q| {
        let pile: Vec<i64> = list(q, "pile").iter().flat_map(|r| r.as_array().unwrap()).map(|n| n.as_i64().unwrap()).collect();
        let sum: i64 = pile.iter().sum();
        // (Or how many more would fill the crate they're in, which is as high as the highest stack)
        let right = if q["fill"] == true { pile.len() as i64 * pile.iter().max().unwrap() - sum } else { sum };
        only(q, |o| o.as_i64() == Some(right))
    });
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

/// A friend who lands safely builds a house again, and a village that falls tries the same wave once more with every house.
#[test]
fn goo_sky_guards_last_house_is_hit_once_before_it_falls() {
    let mut game = open("goo-sky-guard", 0, 1).unwrap();
    let falling = |on: f64| json!([{ "kind": "spike", "fx": on, "fy": 1.1, "tx": on, "part": 0.5, "speed": 1.0, "hp": 1, "safe": 0.0, "turn": 0 }]);
    let one = json!([false, false, true, false, false, false]);
    game.act(&json!(["set", { "houses": one, "coming": [{ "kind": "spike", "at": 90.0 }], "falls": falling(0.61) }])).unwrap();
    run_for(&mut game, 2.0);
    assert_eq!((game.state()["held"].clone(), game.state()["houses"].clone()), (json!(false), one.clone()), "an empty lot was hit");
    for phase in ["play", "lost"] {
        game.act(&json!(["set", { "falls": falling(0.39) }])).unwrap();
        run_for(&mut game, 4.0);
        assert_eq!(game.state()["phase"], phase);
    }
}

#[test]
fn goo_sky_guard_gives_houses_back() {
    let mut game = open("goo-sky-guard", 0, 1).unwrap();
    let friend = json!([{ "kind": "friend", "fx": 0.5, "fy": -0.04, "tx": 0.5, "part": 0.95, "speed": 0.1, "hp": 1, "safe": 0.0, "turn": 0 }]);
    game.act(&json!(["set", { "wave": 8, "score": 900, "from": 700, "houses": [true, false, false, false, false, false], "coming": [], "falls": friend }])).unwrap();
    run_for(&mut game, 1.0);
    assert_eq!(list(&game.state(), "houses").iter().filter(|h| **h == true).count(), 3, "one for the friend and one for a wave with nothing hit: {}", game.state());
    game.act(&json!(["set", { "phase": "lost", "wait": 0.0, "wave": 8, "trek": { "screen": "play", "page": 0, "level": 8, "reached": 8, "stars": [], "day": 0 } }])).unwrap();
    game.act(&json!(["spot", "on"])).unwrap();
    let state = game.state();
    assert_eq!((&state["wave"], &state["phase"], &state["score"]), (&json!(8), &json!("play"), &json!(700)));
    assert!(list(&state, "houses").iter().all(|h| *h == true));
}

/// When time runs out in Goo Vacuum, everything absorbed stays, and there's more time for one star.
#[test]
fn goo_vacuum_goes_on_after_its_time_is_up() {
    let mut game = open("goo-vacuum", 0, 1).unwrap();
    game.act(&json!(["set", { "time": 79.9, "got": 5.0, "golden": true, "goos": [] }])).unwrap();
    run_for(&mut game, 1.5);
    assert_eq!(game.state()["phase"], "lost");
    game.act(&json!(["spot", "more"])).unwrap();
    assert!(game.state()["phase"] == "play" && num(&game.state(), "got") >= 5.0);
    let all = num(&game.state(), "all");
    game.act(&json!(["set", { "got": all }])).unwrap();
    run_for(&mut game, 0.2);
    assert_eq!((&game.state()["phase"], &game.state()["stars"]), (&json!("won"), &json!(2)), "one for the bar and one for the golden goo");
}

/// Coming second in Goo Bridge goes on to the next race, and coming third doesn't.
#[test]
fn goo_bridge_goes_on_from_second_place() {
    for (place, spot, race) in [(2, "on", 4), (2, "again", 3), (3, "again", 3)] {
        let mut game = open("goo-bridge", 0, 1).unwrap();
        game.act(&json!(["set", { "race": 3, "phase": "lost", "place": place, "winner": 1, "wait": 0.0 }])).unwrap();
        game.act(&json!(["spot", spot])).unwrap();
        assert_eq!((&game.state()["race"], &game.state()["phase"]), (&json!(race), &json!("ready")), "place {place}, {spot}");
    }
}

/// Games saved before these were added go on where they were.
#[test]
fn saves_from_before_the_new_places_still_open() {
    for (id, stage, new) in [
        ("goo-multiplier", "stage", &["plan", "tries", "par", "stars", "passed", "trek"][..]),
        ("goo-vacuum", "stage", &["more", "late", "golden", "chain", "last", "strong", "stars", "trek"]),
        ("goo-bridge", "race", &["gold", "stars", "tries", "winner", "trek"]),
        ("goo-sky-guard", "wave", &["chains", "fired", "hit", "why", "trek", "main", "fallen"]),
    ] {
        let mut game = open(id, 0, 5).unwrap();
        let mut saved: Value = serde_json::from_str(&game.save()).unwrap();
        fn strip(value: &mut Value, new: &[&str]) {
            match value {
                Value::Object(map) => { for key in new { map.remove(*key); } map.values_mut().for_each(|v| strip(v, new)); }
                Value::Array(all) => all.iter_mut().for_each(|v| strip(v, new)),
                _ => {}
            }
        }
        strip(&mut saved, new);
        game.restore(&saved.to_string()).unwrap();
        game.act(&json!(["set", { stage: 4 }])).unwrap();
        let mut down = Vec::new();
        for i in 0..160 { steer(&mut game, &mut down, if i / 20 % 2 == 0 { 0.4 } else { -0.4 }, -1.0); game.frame(0.05).unwrap(); if id == "goo-sky-guard" && i % 10 == 0 { game.act(&json!(["press", 0.2 + (i % 70) as f64 * 0.01, 0.6])).ok(); } }
        assert_eq!(game.state()[stage], 4, "{id}");
        game.items(false).unwrap();
    }
}

/// These games counted their stages before they had a map: a save from then keeps them all, with its stars, and any can be
/// played again for more without losing the way on.
#[test]
fn stages_won_before_there_was_a_map_are_on_it() {
    for (id, stage) in [("goo-multiplier", "stage"), ("goo-vacuum", "stage"), ("goo-bridge", "race"), ("goo-survivor", "night"), ("goo-sky-guard", "wave")] {
        let mut game = open(id, 0, 5).unwrap();
        let mut saved: Value = serde_json::from_str(&game.save()).unwrap();
        let state = saved["state"].as_object_mut().unwrap();
        state.remove("trek");
        state.remove("main");
        for (key, value) in [(stage, json!(12)), ("phase", json!("won")), ("place", json!(1)), ("wait", json!(0.0)), ("sum", json!(17)), ("score", json!(900)), ("best", json!(1200))] { state.insert(key.into(), value); }
        game.restore(&saved.to_string()).unwrap();
        game.act(&json!(["spot", "map"])).unwrap();
        let trek = game.state()["trek"].clone();
        assert_eq!((&trek["reached"], &trek["page"]), (&json!(13), &json!(1)), "{id}");
        assert_eq!(list(&trek, "stars").iter().map(|s| s.as_i64().unwrap()).sum::<i64>(), if id == "goo-sky-guard" { 12 } else { 17 }, "{id}");
        game.act(&json!(["spot", "stop10"])).unwrap();
        let state = game.state();
        assert_eq!((&state[stage], &state["trek"]["reached"], state["phase"] == "won"), (&json!(10), &json!(13), false), "{id}");
        // (A later night of Goo Survivor begins with upgrades to choose)
        for _ in 0..10 { if game.act(&json!(["spot", "pick0"])).is_err() { break; } }
        // (The map in the middle of a stage stops it, and Back goes on with it)
        run_for(&mut game, 0.2);
        game.key("m").unwrap();
        let time = game.state()["time"].clone();
        run_for(&mut game, 0.5);
        assert_eq!(game.state()["time"], time, "{id}");
        game.act(&json!(["spot", "shut"])).unwrap();
        run_for(&mut game, 0.2);
        assert!(num(&game.state(), "time") > time.as_f64().unwrap() && game.state()[stage] == 10, "{id}");
        game.act(&json!(["set", { "phase": "won", "wait": 0.0 }])).unwrap();
        game.act(&json!(["spot", if id == "goo-survivor" { "go" } else { "on" }])).unwrap();
        assert_eq!(game.state()[stage], 11, "{id}");
        // (The night watch goes on with the score it had)
        if id == "goo-sky-guard" {
            assert_eq!(game.state()["score"], 0);
            game.key("m").unwrap();
            game.act(&json!(["spot", "play"])).unwrap();
            assert_eq!((&game.state()["wave"], &game.state()["score"], &game.state()["best"]), (&json!(13), &json!(900), &json!(1200)));
        }
    }
}

/// Each try at a road lost in Goo Evolution begins with more power, until it's won or left.
#[test]
fn goo_evolution_begins_a_lost_road_with_more() {
    let mut game = open("goo-evolution", 0, 1).unwrap();
    evolution_listens(&mut game);
    let first = num(&game.state(), "power");
    game.act(&json!(["set", { "king": 9999 }])).unwrap();
    assert_eq!(run_road(&mut game, true)["phase"], "lost");
    let mut on = open("goo-evolution", 0, 1).unwrap();
    assert!(on.restore(&game.save()).unwrap());
    game.act(&json!(["spot", "again"])).unwrap();
    assert!(num(&game.state(), "power") > first);
    // Or it's passed for one star
    on.act(&json!(["spot", "on"])).unwrap();
    assert_eq!((&on.state()["phase"], &on.state()["won"], &on.state()["stars"]), (&json!("won"), &json!(1), &json!([1])));
}
