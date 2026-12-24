//! Goo Fishing: somebody who plays with care meets every goo there is, and careless hands meet far fewer.

mod common;
use common::{open, press_spot, read};
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

fn content(name: &str) -> Value {
    let game: Value = serde_json::from_str(&read("goo-fishing", "game.json")).unwrap();
    game["content"][name].clone()
}
fn number(of: &Value, name: &str) -> f64 {
    of[name].as_f64().unwrap_or_else(|| panic!("{name} is {}", of[name]))
}
fn quiet(seed: u64) -> Player {
    let mut game = open("goo-fishing", 0, seed).unwrap();
    let told: Vec<String> = content("tale").as_object().unwrap().keys().cloned().collect();
    game.act(&json!(["set", { "told": told }])).unwrap();
    game
}
fn met(state: &Value) -> usize {
    state["book"].as_object().unwrap().len()
}

#[derive(Clone, Copy, PartialEq, Debug)]
enum Hands {
    /// Casts beside a shadow, waits for the float to go under, and lets go while it tugs
    Careful,
    /// Casts right on top of somebody, and never lets go of the line
    Rough,
    /// Presses all the time
    Hasty,
}

/// Plays on in the water that's open, for so many seconds at most, until it says it's done.
fn fish(game: &mut Player, hands: Hands, most: f64, done: impl Fn(&Value) -> bool) -> f64 {
    let (mut seconds, mut held, mut idle) = (0.0, false, 0.0);
    let mut turn = 0;
    while seconds < most {
        let state = game.state();
        if done(&state) {
            break;
        }
        if state["screen"] == "photo" {
            press_spot(game, "go");
            idle = 0.0;
            continue;
        }
        let line = &state["line"];
        let does = line["does"].as_str().unwrap_or("");
        let mut want = false;
        turn += 1;
        match does {
            "" => {
                // Beside the closest one that isn't afraid
                if let Some(s) = state["shadows"].as_array().unwrap().iter().filter(|s| number(s, "shy") == 0.0).max_by(|a, b| {
                    // (Somebody new first, then the closest)
                    let worth = |s: &Value| number(s, "z") + if state["book"].get(s["id"].as_str().unwrap()).is_none() { 20.0 } else { 0.0 };
                    worth(a).total_cmp(&worth(b))
                }) {
                    let off = if hands == Hands::Rough { 0.0 } else if number(s, "x") > 0.0 { -1.4 } else { 1.4 };
                    let mark = [number(s, "x") + off, number(s, "z")];
                    game.act(&json!(["set", { "mark": mark }])).unwrap();
                    game.key(" ").unwrap();
                    game.key_up(" ");
                }
            }
            "bite" => {
                if hands != Hands::Hasty || turn % 5 == 0 {
                    game.key(" ").unwrap();
                    held = true;
                }
                want = true;
            }
            "reel" => want = hands != Hands::Careful || !(line["tug"] == true || line["warn"] == true),
            _ if hands == Hands::Hasty && turn % 5 == 0 => {
                game.key(" ").unwrap();
                game.key_up(" ");
            }
            _ => {}
        }
        if want != held && does == "reel" {
            if want { game.key(" ").unwrap(); } else { game.key_up(" "); }
            held = want;
        }
        if does != "reel" && does != "bite" && held {
            game.key_up(" ");
            held = false;
        }
        game.frame(0.1).unwrap();
        seconds += 0.1;
        idle += 0.1;
        if hands == Hands::Careful {
            assert!(idle < 90.0, "nobody came in 90 seconds: {state}");
        }
    }
    game.key_up(" ");
    seconds
}

#[test]
fn every_goo_can_be_met_over_the_year() {
    let mut game = quiet(5);
    let all = content("fish");
    let mut seconds = 0.0;
    let has = |list: &Value, n: usize| list.as_array().unwrap().iter().any(|v| v.as_u64() == Some(n as u64));
    // A year or a few, one hour after another, always where somebody new is
    for hour in 0..64 {
        let state = game.state();
        if met(&state) == 40 {
            break;
        }
        let (now, season) = (state["hour"].as_u64().unwrap() as usize, state["season"].as_u64().unwrap() as usize);
        for water in 0..5 {
            let new = |state: &Value| all.as_array().unwrap().iter().filter(|f| has(&f["waters"], water) && has(&f["seasons"], season) && has(&f["hours"], now) && state["book"].get(f["id"].as_str().unwrap()).is_none()).count();
            let state = game.state();
            if met(&state) < content("waters")[water]["opens"].as_u64().unwrap() as usize || new(&state) == 0 {
                continue;
            }
            if state["screen"] != "map" { press_spot(&mut game, "map"); }
            press_spot(&mut game, &format!("water{water}"));
            seconds += fish(&mut game, Hands::Careful, 150.0, |state| state["screen"] == "water" && new(state) == 0);
            if game.state()["screen"] == "photo" { press_spot(&mut game, "go"); }
        }
        if game.state()["screen"] == "map" { press_spot(&mut game, "water0"); }
        if !game.state()["line"].is_null() { press_spot(&mut game, "map"); press_spot(&mut game, "water0"); }
        press_spot(&mut game, "nap");
        assert!(hour < 63, "the book isn't full after four years: {}", met(&game.state()));
    }
    let state = game.state();
    println!("40 met in {:.0} minutes, {} visits, {} slips, {} wishes", seconds / 60.0, state["visits"], state["slips"], state["wishes"]);
    assert!((12.0..240.0).contains(&(seconds / 60.0)), "it takes {} minutes", seconds / 60.0);
}

#[test]
fn careless_hands_meet_fewer() {
    let visits = |hands: Hands| -> i64 {
        (1..3).map(|seed| {
            let mut game = quiet(seed);
            press_spot(&mut game, "water0");
            fish(&mut game, hands, 300.0, |_| false);
            game.state()["visits"].as_i64().unwrap()
        }).sum()
    };
    let (careful, rough, hasty) = (visits(Hands::Careful), visits(Hands::Rough), visits(Hands::Hasty));
    println!("visits: careful {careful}, rough {rough}, hasty {hasty}");
    assert!(careful >= 20, "{careful} visits in 10 minutes");
    assert!(rough * 3 < careful * 2 && hasty * 2 < careful, "careful {careful}, rough {rough}, hasty {hasty}");
}

#[test]
fn a_strong_one_slips_away_from_a_tight_line_and_comes_back() {
    let mut game = quiet(2);
    press_spot(&mut game, "water0");
    let one = json!({ "id": "mayor", "long": 60, "size": 1.0, "deep": 2, "x": 0.3, "z": -6.0, "to": [0.3, -6.0], "turn": 0.0, "swim": 0.0, "does": "held", "shy": 0.0, "rest": 0.0, "pace": 0.7 });
    let line = json!({ "does": "reel", "x": 0.3, "z": -6.0, "t": 0.0, "who": 0, "dips": 0, "wait": 0.0, "tight": 0.0, "most": 0.0, "early": 0, "tug": true, "next": 9.0, "warn": false, "side": 1.0, "hold": true });
    game.act(&json!(["set", { "shadows": [one], "line": line }])).unwrap();
    game.key(" ").unwrap();
    for _ in 0..60 { game.frame(0.033).unwrap(); }
    game.key_up(" ");
    let state = game.state();
    assert!(state["line"].is_null() && state["slips"] == 1 && state["screen"] == "water", "{state}");
    // Nothing is lost: it's still in the water, and soon curious again
    assert!(state["shadows"][0]["id"] == "mayor" && number(&state["shadows"][0], "shy") > 0.0);
    for _ in 0..240 { game.frame(0.033).unwrap(); }
    assert_eq!(number(&game.state()["shadows"][0], "shy"), 0.0);
}

#[test]
fn a_finger_casts_and_the_book_stays() {
    let mut game = quiet(3);
    press_spot(&mut game, "water0");
    game.pointer(PointerPhase::Down, 0.4, 0.8).unwrap();
    game.pointer(PointerPhase::Move, 0.5, 0.7).unwrap();
    game.pointer(PointerPhase::Up, 0.5, 0.7).unwrap();
    let state = game.state();
    assert_eq!(state["line"]["does"], "fly");
    assert!(number(&state["line"], "x").abs() < 0.3, "it lands under the finger: {}", state["line"]);
    fish(&mut game, Hands::Careful, 200.0, |state| met(state) >= 3 && state["screen"] == "water");
    let mut again = open("goo-fishing", 0, 3).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    assert_eq!(again.state()["book"], game.state()["book"]);
    assert_eq!(met(&again.state()), 3);
    press_spot(&mut again, "map");
    press_spot(&mut again, "water1");
    assert_eq!(again.state()["water"], 1);
}
