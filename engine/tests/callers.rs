//! Goos who drop by with a question (`src/shared/callers.rhai`), in every game that has them.

mod common;
use common::*;
use fabric_engine_web::Player;
use serde_json::{Value, json};

const NOON: i64 = 1_800_000_000;

fn content(id: &str) -> Value {
    serde_json::from_str::<Value>(&read(id, "game.json")).unwrap()["content"].clone()
}

/// The games with callers, and their callers.
fn with_callers() -> Vec<(String, Vec<Value>)> {
    // (goo-valley has visitors of its own under the same name)
    games().into_iter().filter_map(|(id, _)| Some((id.clone(), content(&id)["callers"].as_array().filter(|all| all[0]["picks"].is_array())?.clone()))).collect()
}

fn hush(game: &mut Player) {
    while game.spots().iter().any(|s| s.id == "skip") {
        press_spot(game, "skip");
    }
}

fn set(game: &mut Player, what: Value) {
    game.act(&json!(["set", what])).unwrap();
}

/// The first goals done, and nothing in the way (the zoo begins with an egg to hatch).
fn settle(game: &mut Player) {
    set(game, json!({ "goal": 2 }));
    if !game.state()["show"].is_null() {
        set(game, json!({ "show": null }));
    }
}

/// A game past its story, with the first goals done.
fn begun(id: &str) -> Player {
    let mut game = open(id, 0, 5).unwrap();
    game.set_clock(NOON);
    game.frame(0.05).unwrap();
    hush(&mut game);
    settle(&mut game);
    set(&mut game, json!({ "coins": 5000 }));
    game
}

fn has(game: &Player, id: &str) -> bool {
    game.spots().iter().any(|s| s.id == id)
}

#[test]
fn every_answer_to_every_caller_does_what_it_says() {
    for (id, callers) in with_callers() {
        let people = content(&id)["people"].clone();
        for (n, caller) in callers.iter().enumerate() {
            let name = format!("{id}, {}", caller["id"]);
            assert!(people[caller["who"].as_str().unwrap()].is_object(), "{name}: nobody by that name");
            assert!(caller["picks"].as_array().unwrap().iter().any(|p| p["cost"].is_null()), "{name}: an answer has to be free");
            if let Some(after) = caller["after"].as_str() {
                let (first, pick) = after.split_once(' ').unwrap();
                assert!(["0", "1"].contains(&pick) && callers.iter().any(|c| c["id"] == first), "{name}: comes after nobody");
            }
            for pick in 0..2 {
                let mut game = begun(&id);
                set(&mut game, json!({ "caller": { "n": n, "open": false, "on": 0 } }));
                press_spot(&mut game, "caller");
                let before = game.state();
                press_spot(&mut game, &format!("answer {pick}"));
                let after = game.state();
                let (what, cost) = (&caller["picks"][pick], caller["picks"][pick]["cost"].as_f64().unwrap_or(0.0));
                assert!(after["caller"].is_null(), "{name}: still there after answer {pick}");
                assert_eq!(after["met"], json!([format!("{} {pick}", caller["id"].as_str().unwrap())]), "{name}");
                let change = after["coins"].as_f64().unwrap() - before["coins"].as_f64().unwrap();
                match what["gives"].as_str().unwrap() {
                    "coins" => assert!(change > 0.0, "{name}: brought no coins"),
                    "later" => {
                        assert_eq!(change, -cost, "{name}");
                        assert!(after["owed"][0]["n"].as_f64().unwrap() > cost, "{name}: pays back less than it cost");
                        for _ in 0..1600 {
                            game.frame(0.05).unwrap();
                            hush(&mut game);
                        }
                        assert_eq!(game.state()["owed"], json!([]), "{name}: never paid back");
                    }
                    _ => assert!(change >= -cost, "{name}: cost more than it said"),
                }
                game.frame(0.05).unwrap();
            }
        }
    }
}

#[test]
fn a_caller_comes_after_the_first_goals_and_waits_as_long_as_it_takes() {
    for (id, _) in with_callers() {
        let mut game = open(&id, 0, 5).unwrap();
        game.set_clock(NOON);
        let wait = |game: &mut Player, seconds: usize| {
            for _ in 0..seconds * 20 {
                game.frame(0.05).unwrap();
                hush(game);
            }
        };
        wait(&mut game, 60);
        assert!(!has(&game, "caller"), "{id}: somebody came before there was anything to see");
        settle(&mut game);
        wait(&mut game, 45);
        assert!(has(&game, "caller"), "{id}: nobody came");
        wait(&mut game, 60);
        let who = game.state()["caller"]["n"].clone();
        game.key("c").unwrap();
        assert!(has(&game, "answer 0"), "{id}: C doesn't open it");
        press_spot(&mut game, "caller later");
        assert!(has(&game, "caller") && game.state()["caller"]["n"] == who, "{id}: left when told to wait");
        // A controller alone finds it, opens it, and answers: its buttons are Jump, the arrows, and Enter
        game.key("Jump").unwrap();
        let find = |game: &mut Player, wanted: &str| {
            let mut turn = 7_u32;
            for _ in 0..2000 {
                if game.focused_spot().as_deref() == Some(wanted) { return; }
                turn = turn.wrapping_mul(1_103_515_245).wrapping_add(12345);
                let key = ["ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight"][(turn >> 16) as usize % 4];
                game.key(key).unwrap();
                game.key_up(key);
            }
            panic!("{id}: a controller doesn't reach {wanted}");
        };
        find(&mut game, "caller");
        game.key("Enter").unwrap();
        set(&mut game, json!({ "coins": 90000 }));
        find(&mut game, "answer 1");
        game.key("Enter").unwrap();
        assert!(!has(&game, "caller") && !has(&game, "answer 1"), "{id}: a controller doesn't answer");
        // (And back out of the buttons, or Enter would press whichever is chosen)
        game.key("Jump").unwrap();
        // Without the coins for an answer nothing happens, and they stay
        let paid = content(&id)["callers"].as_array().unwrap().iter().position(|c| !c["picks"][0]["cost"].is_null()).unwrap();
        set(&mut game, json!({ "coins": 0, "caller": { "n": paid, "open": true, "on": 0 } }));
        game.key("Enter").unwrap();
        assert!(has(&game, "answer 0"), "{id}: answered without paying");
    }
}

#[test]
fn somebody_new_comes_before_anybody_again_and_a_second_visit_needs_the_first() {
    for (id, callers) in with_callers() {
        let mut game = begun(&id);
        let mut came = vec![];
        for _ in 0..callers.len() + 3 {
            set(&mut game, json!({ "call_in": 0.0 }));
            if game.state()["star"].is_number() {
                set(&mut game, json!({ "star": 5 }));
            }
            game.frame(0.05).unwrap();
            hush(&mut game);
            let state = game.state();
            let Some(n) = state["caller"]["n"].as_u64() else { panic!("{id}: nobody came after {came:?}") };
            let caller = &callers[n as usize];
            if let Some(after) = caller["after"].as_str() {
                assert!(state["met"].as_array().unwrap().contains(&json!(after)), "{id}: {} came too soon", caller["id"]);
            }
            assert_ne!(came.last(), Some(&n), "{id}: the same one twice in a row");
            came.push(n);
            set(&mut game, json!({ "coins": 90000 }));
            press_spot(&mut game, "caller");
            press_spot(&mut game, "answer 0");
        }
        let fresh = (0..came.len()).take_while(|&n| !came[..n].contains(&came[n])).count();
        assert!(fresh >= 4, "{id}: {came:?}");
    }
}

#[test]
fn a_game_saved_before_there_were_callers_opens_and_gets_them() {
    for (id, _) in with_callers() {
        let mut saved: Value = serde_json::from_str(&begun(&id).save()).unwrap();
        let state = saved["state"].as_object_mut().unwrap();
        for new in ["caller", "met", "owed", "call_in", "last_call", "deal", "invited"] {
            state.remove(new);
        }
        let mut game = open(&id, 0, 5).unwrap();
        game.set_clock(NOON);
        assert!(game.restore(&saved.to_string()).unwrap(), "{id}: an old save didn't open");
        for _ in 0..900 {
            game.frame(0.05).unwrap();
            hush(&mut game);
        }
        assert!(has(&game, "caller"), "{id}: nobody came");
        assert!(game.state()["coins"].as_f64().unwrap() > 4000.0, "{id}: lost its coins");
    }
}
