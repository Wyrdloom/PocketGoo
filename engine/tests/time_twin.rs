//! Time Twin: every room can be left, only with a twin, hints lead out from anywhere, and nobody is ever stuck.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Form, Player, Random};
use serde_json::{Value, json};

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}

/// A room at its start, with all the story told.
fn at_level(level: i64) -> Player {
    let data: Value = serde_json::from_str(&common::read("time-twin", "game.json")).unwrap();
    let told: Vec<String> = data["content"]["tale"].as_object().unwrap().keys().cloned().collect();
    let mut game = open("time-twin", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told, "trek": common::map_of(level, 0) }));
    press_spot(&mut game, "play");
    assert_eq!(game.state()["trek"]["level"], level);
    game
}

fn tap_key(game: &mut Player, key: &str) {
    game.key(key).unwrap();
    game.key_up(key);
}

fn step(game: &mut Player, letter: char) {
    tap_key(game, match letter { 'u' => "ArrowUp", 'r' => "ArrowRight", 'd' => "ArrowDown", 'l' => "ArrowLeft", _ => " " });
}

fn rewind(game: &mut Player) {
    press_spot(game, "rewind");
    wait_for(game, "the end of the rewind", |s| s["back"].is_null());
}

fn wait_for(game: &mut Player, what: &str, mut ready: impl FnMut(&Value) -> bool) {
    for _ in 0..20_000 {
        if ready(&game.state()) {
            return;
        }
        game.frame(0.05).unwrap(); common::moment(&game);
    }
    panic!("it never comes to {what}: {}", game.state());
}

/// Plays whole runs, with a rewind between them.
fn play(game: &mut Player, ways: &Value) {
    for (i, way) in ways.as_array().unwrap().iter().enumerate() {
        if i > 0 {
            rewind(game);
        }
        way.as_str().unwrap().chars().for_each(|letter| step(game, letter));
    }
}

/// Runs something for many levels, on a few threads.
fn each<T: Send>(levels: impl Iterator<Item = i64>, run: impl Fn(i64) -> T + Sync) -> Vec<T> {
    let levels: Vec<i64> = levels.collect();
    std::thread::scope(|scope| {
        let runs: Vec<_> = (0..4)
            .map(|n| {
                let (levels, run) = (&levels, &run);
                scope.spawn(move || levels.iter().skip(n).step_by(4).map(|&level| run(level)).collect::<Vec<_>>())
            })
            .collect();
        runs.into_iter().flat_map(|run| run.join().unwrap()).collect()
    })
}

/// Lets it think until it knows whether there's a way out.
fn think(game: &mut Player) -> String {
    wait_for(game, "knowing whether there's a way", |s| ["way", "lost", "far"].contains(&s["state"].as_str().unwrap()));
    game.state()["state"].as_str().unwrap().into()
}

/// Presses Hint for the way and again to go it, until the room is done.
fn follow_hints(game: &mut Player, level: i64) {
    for _ in 0..400 {
        if game.state()["won"] != 0 {
            wait_for(game, "the end of the room", |s| s["trek"]["screen"] == "end");
            return;
        }
        press_spot(game, "hint");
        wait_for(game, "a hint", |s| !s["back"].is_array() && (s["tip"] != "" || s["state"] == "lost" || s["won"] != 0) && s["asked"] == false);
        press_spot(game, "hint");
        wait_for(game, "the step that was shown", |s| s["back"].is_null());
    }
    let s = game.state();
    panic!("the hints of {level} go on forever: {} {} {} {} {}", s["runs"], s["known"], s["state"], s["tip"], s["owed"]);
}

#[test]
fn every_room_can_be_left_in_the_steps_it_says() {
    // (Past 240, the made rooms come round again from another side)
    each((1..=240).chain((241..1700).step_by(23)), |level| {
        let mut game = at_level(level);
        let plan = game.state()["plan"].clone();
        play(&mut game, &plan["ways"]);
        let state = game.state();
        assert_eq!((&state["won"], state["film"].as_array().unwrap().len() as i64 - 1), (&json!(3), plan["par"].as_i64().unwrap()), "level {level}: {plan}");
        wait_for(&mut game, "the end of the room", |s| s["trek"]["screen"] == "end");
        assert_eq!(game.state()["trek"]["reached"], level + 1);
    });
}

#[test]
fn nobody_gets_out_of_a_room_with_one_twin_too_few() {
    each(1..=30, |level| {
        let mut game = at_level(level);
        let mut plan = game.state()["plan"].clone();
        plan["selves"] = json!(1);
        set(&mut game, json!({ "plan": plan, "known": [], "state": "new" }));
        wait_for(&mut game, "finding no way", |s| s["state"] == "seek" || s["state"] == "way" || s["state"] == "lost");
        assert_ne!(game.state()["state"], "way", "level {level} needs no twin");
    });
}

#[test]
fn hints_lead_out_from_anywhere_and_a_dead_end_is_told() {
    let lost = each(1..=48, |level| {
        let mut game = at_level(level);
        let mut random = Random::new(level as u64 * 71);
        // Some steps anywhere first
        for run in 0..1 + random.below(game.state()["plan"]["selves"].as_u64().unwrap() as usize) {
            if run > 0 && (game.state()["film"].as_array().unwrap().len() < 2 || game.state()["won"] != 0) {
                break;
            }
            if run > 0 {
                rewind(&mut game);
            }
            for _ in 0..random.below(12) + 2 {
                step(&mut game, ['u', 'r', 'd', 'l', '.'][random.below(5)]);
            }
        }
        if game.state()["won"] != 0 {
            return false;
        }
        let lost = think(&mut game) == "lost";
        if lost {
            press_spot(&mut game, "good");
            assert_ne!(think(&mut game), "lost", "level {level} goes back to where there's a way");
        }
        follow_hints(&mut game, level);
        lost
    });
    let lost = lost.iter().filter(|&&l| l).count();
    assert!((8..=40).contains(&lost), "{lost} of 48 were lost, which leaves something untested");
}

#[test]
fn careless_steps_leave_hardly_any_room() {
    let out = each(4..=40, |level| {
        let mut game = at_level(level);
        let mut random = Random::new(level as u64 * 13 + 1);
        let plan = game.state()["plan"].clone();
        // A few tries, each as long as anybody would need
        for _ in 0..5 {
            for run in 0..plan["selves"].as_i64().unwrap() {
                if run > 0 && game.state()["film"].as_array().unwrap().len() > 1 && game.state()["won"] == 0 {
                    rewind(&mut game);
                }
                for _ in 0..plan["par"].as_i64().unwrap() * 2 {
                    if game.state()["won"] != 0 {
                        return 1;
                    }
                    step(&mut game, ['u', 'r', 'd', 'l', '.'][random.below(5)]);
                }
            }
            press_spot(&mut game, "again");
            press_spot(&mut game, "again");
        }
        0
    });
    assert!(out.iter().sum::<i32>() <= 2, "careless steps got out of {} of 37 rooms", out.iter().sum::<i32>());
}

#[test]
fn undo_goes_back_through_a_rewind_and_a_saved_room_goes_on() {
    let mut game = at_level(10);
    let first = game.state();
    let ways = first["plan"]["ways"].clone();
    play(&mut game, &json!([ways[0], ways[1].as_str().unwrap()[..6]]));
    let saved = game.save();
    let mut again = open("time-twin", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    again.frame(0.1).unwrap();
    assert_eq!((&again.state()["runs"], &again.state()["film"]), (&game.state()["runs"], &game.state()["film"]));
    let steps = ways[0].as_str().unwrap().len() + 6 + 1;
    for _ in 0..steps {
        press_spot(&mut again, "undo");
    }
    let now = again.state();
    assert_eq!((&now["runs"], &now["film"]), (&first["runs"], &first["film"]));
    assert!(again.spots().iter().any(|s| s.id == "undo"));
    play(&mut again, &ways);
    assert_eq!(again.state()["won"], 3);
}

#[test]
fn a_twin_waits_at_a_shut_door_and_a_promise_must_be_kept() {
    let mut game = at_level(3);
    let ways = game.state()["plan"]["ways"].clone();
    ways[0].as_str().unwrap().chars().for_each(|c| step(&mut game, c));
    assert_eq!(game.state()["owed"].as_array().unwrap().len(), 1, "walking through a shut door is a promise");
    rewind(&mut game);
    // Nobody opens it, so the twin waits before it
    for _ in 0..12 {
        step(&mut game, '.');
    }
    let film = game.state()["film"].clone();
    let twin = film.as_array().unwrap().last().unwrap()[3].as_i64().unwrap();
    assert!(twin < ways[0].as_str().unwrap().len() as i64);
    follow_hints(&mut game, 3);
}

#[test]
fn a_tap_walks_there_and_a_swipe_is_one_step() {
    let mut game = at_level(2);
    let before = game.state()["film"].as_array().unwrap().len();
    game.act(&json!(["pull", 0.5, 0.75, 0.62, 0.75])).unwrap();
    assert_eq!(game.state()["film"].as_array().unwrap().len(), before + 1);
    assert_eq!(game.state()["runs"], json!(["r"]));
    // (Nothing says where a square is drawn, so presses go down the board until one sends somebody off)
    for y in 25..60 {
        game.act(&json!(["press", 0.36, y as f32 / 50.0])).ok();
        if game.state()["queue"].as_array().unwrap().len() > 2 {
            break;
        }
    }
    let far = game.state()["queue"].as_array().unwrap().len();
    assert!(far > 2, "a tap sends somebody off");
    wait_for(&mut game, "the square that was tapped", |s| s["queue"].as_array().unwrap().is_empty());
    assert_eq!(game.state()["film"].as_array().unwrap().len(), before + 1 + far);
}

#[test]
#[ignore = "It only prints times"]
fn how_long_thinking_takes() {
    for level in [4, 10, 13, 20, 27, 29, 30, 33, 36, 39, 40, 48, 60, 77] {
        let mut game = at_level(level);
        for letter in "rudlrudl.".chars() {
            step(&mut game, letter);
        }
        let (mut frames, mut most, began) = (0, std::time::Duration::ZERO, std::time::Instant::now());
        while !["way", "lost", "far"].contains(&game.state()["state"].as_str().unwrap()) {
            let one = std::time::Instant::now();
            game.frame(0.016).unwrap(); common::moment(&game);
            most = most.max(one.elapsed());
            frames += 1;
        }
        println!("{level}: {} after {frames} frames, {:?} in all, {most:?} at most", game.state()["state"], began.elapsed());
    }
}

#[test]
fn a_level_opened_after_starting_over_looks_as_it_does_in_a_new_game() {
    let blocks = |game: &mut Player| {
        game.items(false).unwrap();
        let solids = game.scene().unwrap().solids;
        solids.iter().filter(|s| s.form == Form::Block).map(|s| (s.at, s.size, s.color)).collect::<Vec<_>>()
    };
    let (mut new, mut old) = (at_level(1), at_level(35));
    let before = blocks(&mut old);
    old.reset().unwrap();
    old.act(&json!(["set", { "talk": [] }])).unwrap();
    press_spot(&mut old, "play");
    old.act(&json!(["set", { "talk": [] }])).unwrap();
    assert_eq!(old.state()["trek"]["level"], 1);
    let after = blocks(&mut old);
    assert_ne!(before, after);
    assert_eq!(after, blocks(&mut new));
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("time-twin", || {
        let mut game = at_level(2);
        let ways = game.state()["plan"]["ways"].clone();
        play(&mut game, &ways);
        for _ in 0..200 { game.frame(0.05).unwrap(); common::moment(&game); }
    });
}
