//! Nobody stays stuck: however carelessly somebody played before, pressing Hint and nothing else leads to the end.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};

/// Presses Hint, and waits until it has thought.
fn hint(game: &mut Player, press: &dyn Fn(&mut Player)) {
    press(game);
    for _ in 0..4000 {
        if game.state().get("seek").is_none_or(Value::is_null) { return; }
        game.frame(0.05).unwrap();
    }
    panic!("it thinks forever: {}", game.state());
}

#[test]
fn color_sorts_hints_sort_everything_from_anywhere() {
    std::thread::scope(|all| {
        for level in 0..6 {
            all.spawn(move || for seed in 1..4 {
                let mut game = open("color-sort", level, seed).unwrap();
                let mut random = Random::new(seed * 7 + level as u64);
                let jars = game.state()["jars"].as_array().unwrap().len();
                for _ in 0..random.below(160) {
                    if game.is_finished() { break; }
                    // (A press that does nothing is no mistake)
                    let id = random.below(jars).to_string();
                    game.act(&json!(["spot", id])).ok();
                }
                for _ in 0..160 {
                    if game.is_finished() { break; }
                    hint(&mut game, &|game| { game.key("h").unwrap(); game.key_up("h"); });
                }
                assert!(game.has_won(), "level {level}, seed {seed}: {}", game.state());
            });
        }
    });
}

/// Boards with some careless screws, up to a lost one, which is taken back.
#[test]
fn goo_screws_hints_take_every_board_apart_from_anywhere() {
    let back = std::sync::atomic::AtomicUsize::new(0);
    std::thread::scope(|all| {
        for stage in [1, 4, 7, 12, 16, 20, 28] {
            let back = &back;
            all.spawn(move || for seed in 1..4 {
                let mut game = open("goo-screw", 0, seed).unwrap();
                game.act(&json!(["set", { "stage": stage - 1, "phase": "won", "wait": 0.0 }])).unwrap();
                press_spot(&mut game, "on");
                while game.state()["phase"] == "build" { game.frame(0.05).unwrap(); }
                let mut random = Random::new(seed * 13 + stage);
                for _ in 0..random.below(40) + 4 {
                    if game.state()["phase"] != "play" { break; }
                    let free: Vec<_> = game.spots().iter().filter(|s| s.id != "hint").map(|s| s.id.clone()).collect();
                    press_spot(&mut game, &free[random.below(free.len())]);
                }
                if game.state()["phase"] == "lost" {
                    for _ in 0..20 { game.frame(0.05).unwrap(); }
                    let was = game.state()["taken"].as_i64().unwrap();
                    hint(&mut game, &|game| press_spot(game, "back"));
                    assert!(game.state()["taken"].as_i64().unwrap() <= was);
                    back.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                }
                for _ in 0..200 {
                    if game.state()["phase"] == "won" { break; }
                    assert_eq!(game.state()["phase"], "play", "a hint lost board {stage}, seed {seed}");
                    hint(&mut game, &|game| press_spot(game, "hint"));
                }
                assert_eq!(game.state()["phase"], "won", "board {stage}, seed {seed}: {}", game.state());
            });
        }
    });
    assert!(back.into_inner() > 5, "careless play should run out of holes");
}

#[test]
fn goo_knights_hints_beat_every_guard_from_anywhere() {
    for stage in (1..=30).chain([33, 38, 45, 60]) {
        let mut game = open("goo-knight", 0, stage as u64).unwrap();
        game.act(&json!(["set", { "stage": stage - 1, "phase": "won", "talk": [], "told": (1..=stage).map(|n| format!("stage{n}")).collect::<Vec<_>>() }])).unwrap();
        press_spot(&mut game, "go");
        let mut random = Random::new(stage as u64);
        for _ in 0..random.below(12) {
            if game.state()["phase"] == "lost" { press_spot(&mut game, "back"); }
            if game.state()["phase"] != "play" { break; }
            let rooms: Vec<_> = game.spots().iter().filter(|s| s.id.starts_with("room")).map(|s| s.id.clone()).collect();
            press_spot(&mut game, &rooms[random.below(rooms.len())]);
        }
        if game.state()["phase"] == "lost" { press_spot(&mut game, "back"); }
        for _ in 0..90 {
            if game.state()["phase"] == "won" { break; }
            press_spot(&mut game, "hint");
        }
        assert_eq!(game.state()["phase"], "won", "stage {stage}: {}", game.state());
    }
}

#[test]
fn goo_factorys_hints_lay_every_belt_whatever_lies_there() {
    for stage in (1..=20).chain([24, 31, 45, 70]) {
        let mut game = open("goo-factory", 0, 3).unwrap();
        game.act(&json!(["set", { "stage": stage - 1, "phase": "won", "wait": 0.0 }])).unwrap();
        press_spot(&mut game, "next");
        // Belts laid by hand over half the floor, from every chute to where they please
        let mut random = Random::new(stage as u64);
        for _ in 0..6 {
            let mut pull = vec![json!("pull")];
            for _ in 0..5 { pull.push(json!(0.1 + random.below(80) as f64 / 100.0)); pull.push(json!(0.3 + random.below(90) as f64 / 100.0)); }
            game.act(&json!(pull)).ok();
        }
        for _ in 0..40 {
            if game.state()["phase"] != "play" { break; }
            press_spot(&mut game, "hint");
        }
        assert_eq!(game.state()["phase"], "run", "stage {stage}: {}", game.state());
        for _ in 0..120 { game.frame(0.05).unwrap(); }
        assert_eq!(game.state()["stars"].as_array().unwrap().last(), Some(&json!(2)), "three stars are for a factory without hints");
    }
}

/// Games kept from before there were hints still open, and play on.
#[test]
fn games_kept_from_before_the_hints_go_on() {
    for (id, new) in [("color-sort", vec!["past", "tip", "seek", "hints"]), ("goo-screw", vec!["order", "tip", "seek", "hints"]), ("goo-knight", vec!["past", "tip", "hints"]), ("goo-factory", vec!["tip", "hints"]), ("pull-the-goo", vec!["order", "out", "tip"]), ("goo-escape", vec!["digs"]), ("goo-rescue", vec!["way"]), ("goo-helpers", vec![])] {
        let mut game = open(id, 0, 1).unwrap();
        let mut saved: Value = serde_json::from_str(&game.save()).unwrap();
        for key in new { saved["state"].as_object_mut().unwrap().remove(key).unwrap_or_else(|| panic!("{id} has no {key}")); }
        assert!(game.restore(&saved.to_string()).unwrap());
        game.items(false).unwrap();
        for _ in 0..12 {
            if game.state()["talk"].as_array().is_some_and(|talk| !talk.is_empty()) { press_spot(&mut game, "next"); continue; }
            if id != "color-sort" && !game.spots().iter().any(|s| s.id == "hint") { break; }
            hint(&mut game, &|game| if id == "color-sort" { game.key("h").unwrap(); game.key_up("h"); } else { press_spot(game, "hint"); });
            game.items(false).unwrap();
        }
        assert!(game.undo().unwrap() || !["color-sort", "goo-knight", "goo-factory"].contains(&id), "{id}: something was done");
    }
}

fn frames(game: &mut Player, seconds: f64) {
    for _ in 0..(seconds / 0.05) as usize { game.frame(0.05).unwrap(); }
}

/// Whatever pins were pulled first, the hints get the gems to the goo.
#[test]
fn pull_the_goos_hints_win_every_room() {
    std::thread::scope(|all| {
        for room in [1, 6, 21, 41] {
            all.spawn(move || {
                let mut game = open("pull-the-goo", 0, room as u64).unwrap();
                game.act(&json!(["set", { "room": room - 1, "phase": "won" }])).unwrap();
                press_spot(&mut game, "next");
                frames(&mut game, 1.0);
                let pins: Vec<_> = game.spots().iter().filter(|s| s.id.starts_with("pin")).map(|s| s.id.clone()).collect();
                press_spot(&mut game, &pins[room as usize % pins.len()]);
                for _ in 0..60 {
                    match game.state()["phase"].as_str().unwrap() { "won" => break, "lost" => press_spot(&mut game, "show"), _ => press_spot(&mut game, "hint") }
                    frames(&mut game, 1.5);
                }
                assert_eq!(game.state()["phase"], "won", "room {room}");
            });
        }
    });
}

/// What a hint draws in Goo Escape and Goo Rescue is a way that works, for a finger that follows it.
#[test]
fn the_dashes_of_a_hint_lead_home() {
    let follow = |id: &str, level: i64| {
        let mut game = open(id, 0, 3).unwrap();
        game.act(&json!(["set", { "level": level - 1, "phase": "won", "wait": 0.0 }])).unwrap();
        press_spot(&mut game, "next");
        press_spot(&mut game, "hint");
        let state = game.state();
        assert_eq!(state["show"], true);
        let lines = if id == "goo-escape" { state["digs"].clone() } else { json!([state["way"]]) };
        for line in lines.as_array().unwrap() {
            let mut line = line.as_array().unwrap().clone();
            // (Digging begins at home, and opens the pool last)
            if id == "goo-escape" { line.reverse(); }
            let mut pull = vec![json!("pull")];
            for at in line { pull.push(json!(at[0].as_f64().unwrap() * 0.05)); pull.push(json!(0.2 + at[1].as_f64().unwrap() * 0.05)); }
            game.act(&json!(pull)).unwrap();
        }
        for _ in 0..80 {
            if game.state()["phase"] == "won" { return; }
            frames(&mut game, 0.5);
        }
        panic!("{id}, level {level}: {}", game.state()["phase"]);
    };
    std::thread::scope(|all| {
        for part in 0..4 {
            all.spawn(move || for level in [0, 2, 4, 7, 9, 13, 18].into_iter().filter(|level| level % 4 == part) { follow("goo-escape", level); follow("goo-rescue", level); });
        }
    });
}

/// Goo Helpers shows one more job each time, all of them ones of the way that wins.
#[test]
fn goo_helpers_hints_show_the_way_a_job_at_a_time() {
    let mut game = open("goo-helpers", 0, 1).unwrap();
    for stage in [3, 9, 16, 24, 31] {
        game.act(&json!(["set", { "talk": [], "stage": stage - 1, "phase": "won", "wait": 1.0, "told": ["land0", "land1", "land2", "land3", "endless"] }])).unwrap();
        press_spot(&mut game, "next");
        game.act(&json!(["set", { "talk": [] }])).unwrap();
        press_spot(&mut game, "hint");
        assert_eq!(game.state()["hinted"], 1);
        // They stay while it's tried again, and a new level begins without any
        press_spot(&mut game, "begin");
        frames(&mut game, 1.0);
        press_spot(&mut game, "again");
        assert_eq!(game.state()["hinted"], 1, "level {stage}");
        game.items(false).unwrap();
        for _ in 0..30 { if game.state()["hinted"] == 0 { break; } press_spot(&mut game, "hint"); game.items(false).unwrap(); }
        assert_eq!(game.state()["hinted"], 0, "level {stage}: after the last one they go");
    }
}

/// In Five a Day, two wrong answers go away once a game, and one question can count double.
#[test]
fn five_a_days_helpers_work_once_a_game() {
    let mut game = open("five-a-day", 0, 5).unwrap();
    press_spot(&mut game, "half");
    let state = game.state();
    let gone = state["gone"].as_array().unwrap().clone();
    let right = state["asked"][0]["right"].clone();
    assert_eq!(gone.len(), 2);
    assert!(!gone.contains(&right));
    assert!(gone.iter().all(|a| game.spots().iter().all(|s| s.id != a.as_str().unwrap())), "one that's gone can't be picked");
    press_spot(&mut game, "double");
    for round in 0..5 {
        let right = game.state()["asked"][round]["right"].as_str().unwrap().to_string();
        press_spot(&mut game, &right);
        if round < 4 { press_spot(&mut game, "next"); assert_eq!(game.state()["gone"], json!([])); }
    }
    assert_eq!((&game.state()["right"], &game.state()["points"]), (&json!(5), &json!(6)));
    // One saved before there were points goes on counting
    let mut game = open("five-a-day", 0, 5).unwrap();
    let right = game.state()["asked"][0]["right"].as_str().unwrap().to_string();
    let mut save: Value = serde_json::from_str(&game.save()).unwrap();
    for new in ["points", "gone", "halved", "double"] { save["state"].as_object_mut().unwrap().remove(new); }
    assert!(game.restore(&save.to_string()).unwrap());
    press_spot(&mut game, &right);
    assert_eq!(game.state()["points"], 1);
}

/// Out of moves in Goo Match, the same board goes on with five more, and only the level's gift is lost.
#[test]
fn goo_match_goes_on_when_the_moves_run_out() {
    let mut game = open("goo-match", 0, 4).unwrap();
    game.act(&json!(["set", { "moves": 0, "phase": "lost" }])).unwrap();
    game.items(false).unwrap();
    let before = game.state();
    game.act(&json!(["cell", 0, 0])).unwrap();
    let after = game.state();
    assert_eq!((&after["phase"], &after["moves"], &after["stage"]), (&json!("rest"), &json!(5), &before["stage"]));
    assert_eq!((&after["cells"], &after["goals"]), (&before["cells"], &before["goals"]));
    let mut goals = after["goals"].clone();
    for goal in goals.as_array_mut().unwrap() { goal["left"] = json!(0); }
    game.act(&json!(["set", { "goals": goals, "phase": "fall", "time": 0.0 }])).unwrap();
    frames(&mut game, 8.0);
    let won = game.state();
    assert_eq!((&won["phase"], &won["tools"], &won["gift"]), (&json!("won"), &before["tools"], &json!("")));
    game.items(false).unwrap();
}
