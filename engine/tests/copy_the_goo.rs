//! Copy the Goo: a bot that only sees what's drawn dresses every guest right, and one with a small memory does worse as they
//! go on.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Form, Player, Solid};
use serde_json::{Value, json};
use std::collections::HashSet;

fn at(level: i64, today: i64) -> Player {
    let mut game = open("copy-the-goo", 0, 5).unwrap();
    // (So a goo looks as it should at once, rather than after a moment of moving)
    game.set_calm(true);
    game.set_today(today);
    game.act(&json!(["set", { "talk": [], "told": ["start", "land1", "land2", "end"], "tries": today,
        "trek": { "screen": "map", "page": 0, "level": 1, "reached": level.max(1), "stars": [], "day": 0 } }])).unwrap();
    press_spot(&mut game, if level == 0 { "today" } else { "play" });
    game
}
fn state(game: &Player, name: &str) -> Value {
    game.state()[name].clone()
}
fn until(game: &mut Player, phase: &str) {
    for _ in 0..1000 {
        if state(game, "phase") == phase { return; }
        game.frame(0.05).unwrap(); common::moment(&game);
    }
    panic!("it never came to {phase}");
}
fn parts(game: &Player) -> Vec<String> {
    game.state()["plan"]["parts"].as_array().unwrap().iter().map(|p| p.as_str().unwrap().to_string()).collect()
}
fn wait_for_checks(game: &mut Player) {
    for _ in 0..80 { game.frame(0.05).unwrap(); common::moment(&game); }
}

/// What there is to see of a solid thing, wherever it stands and whichever way it's turned.
fn like(solid: &Solid) -> Vec<String> {
    let size = solid.size.map(|s| (s * 50.0).round() / 50.0);
    // (A goo's shape, eyes, mood, and marks are each a thing to remember)
    if let (Form::Goo, Some(face)) = (solid.form, solid.face) {
        let mood = format!("mood {:.1} {:.1} {:.1} {:.1}", face.lids, face.curve, face.mouth, face.brow);
        return vec![format!("shape {:.1?}", solid.size), format!("eyes {:?}", face.eyes), mood, format!("marks {}", solid.round)];
    }
    vec![format!("{:?} {size:?} {:.2} {:.2?}", solid.form, solid.round, solid.color)]
}
fn seen(game: &mut Player, left: Option<bool>) -> HashSet<String> {
    game.items(false).unwrap();
    // (Of two guests, those left or right of the middle)
    game.scene().unwrap().solids.iter().filter(|s| s.at[2] > -2.2 && left.is_none_or(|left| (s.at[0] < 0.0) == left)).flat_map(like).collect()
}

/// Dresses the goo as whoever remembers what was drawn would: what fits best of all there is for each part.
fn dress_from_sight(game: &mut Player) {
    let two = game.state()["plan"]["guests"].as_array().unwrap().len() > 1;
    let side = two.then(|| state(game, "ask") == 0);
    let target = seen(game, side);
    until(game, "dress");
    game.items(true).unwrap();
    for (i, part) in parts(game).iter().enumerate() {
        let options: Vec<String> = game.state()["options"][part].as_array().unwrap().iter().map(|v| v.as_str().unwrap().into()).collect();
        let mut best = (f64::MIN, 0);
        let without = { let mut mine = game.state()["mine"].clone(); mine.as_object_mut().unwrap().remove(part); set(game, json!({ "mine": mine })); seen(game, None) };
        for n in 0..options.len() {
            press_spot(game, &format!("part{i}"));
            press_spot(game, &format!("wear{n}"));
            let with = seen(game, None);
            let new: Vec<_> = with.difference(&without).collect();
            let found = new.iter().filter(|one| target.contains(**one)).count() as f64;
            // (Nothing new is as good as a guess)
            let fit = if new.is_empty() { 0.2 } else { found / new.len() as f64 };
            if fit > best.0 { best = (fit, n); }
        }
        press_spot(game, &format!("part{i}"));
        press_spot(game, &format!("wear{}", best.1));
    }
}
fn set(game: &mut Player, what: Value) {
    game.act(&json!(["set", what])).unwrap();
}

#[test]
fn every_guest_can_be_copied_from_what_is_shown() {
    let mut wrong = Vec::new();
    for (level, today) in (1..=30).map(|n| (n, 3)).chain((31..=75).step_by(2).map(|n| (n, 4))).chain((20_000..20_005).map(|day| (0, day))) {
        let mut game = at(level, today);
        until(&mut game, "look");
        for _ in 0..20 { game.frame(0.05).unwrap(); common::moment(&game); }
        dress_from_sight(&mut game);
        press_spot(&mut game, "done");
        wait_for_checks(&mut game);
        if state(&game, "stars") != 3 { wrong.push(format!("{level}: {} {} for {}", state(&game, "right"), state(&game, "mine"), state(&game, "plan"))); }
    }
    assert!(wrong.is_empty(), "{}", wrong.join("\n"));
}

/// How many stars somebody gets who remembers so many parts, and guesses the rest.
fn stars(level: i64, today: i64, kept: usize) -> i64 {
    let mut game = at(level, today);
    until(&mut game, "dress");
    let look = game.state()["plan"]["guests"][state(&game, "ask").as_u64().unwrap() as usize]["look"].clone();
    // (Two guests at once take up twice the room in a memory)
    let kept = kept / game.state()["plan"]["guests"].as_array().unwrap().len();
    let mut luck = (level * 31 + today * 7) as usize;
    for (i, part) in parts(&game).iter().enumerate() {
        let options = game.state()["options"][part].as_array().unwrap().clone();
        luck = luck * 48271 % 2147483647;
        let n = if i < kept { options.iter().position(|v| *v == look[part]).unwrap() } else { luck / 64 % options.len() };
        press_spot(&mut game, &format!("part{i}"));
        press_spot(&mut game, &format!("wear{n}"));
    }
    press_spot(&mut game, "done");
    wait_for_checks(&mut game);
    state(&game, "stars").as_i64().unwrap()
}

#[test]
fn a_small_memory_earns_fewer_stars_as_guests_go_on() {
    let earned = |from: i64, to: i64, kept: usize| {
        let all: Vec<i64> = (from..=to).flat_map(|n| [1, 2, 3, 4].map(|today| stars(n, today, kept))).collect();
        all.iter().sum::<i64>() as f64 / all.len() as f64
    };
    let parts = [(1, 10), (11, 20), (21, 30), (55, 64)].map(|(from, to)| earned(from, to, 3));
    assert!(parts[0] > parts[1] + 0.2 && parts[1] > parts[2] + 0.1 && parts[2] > parts[3] - 0.25, "{parts:?}");
    // Nobody gets far by guessing
    let guessed = earned(1, 30, 0);
    assert!(guessed < 0.5, "guessing earns {guessed} stars");
}

#[test]
fn what_was_right_stays_on_and_another_look_always_gets_there() {
    let mut game = at(20, 1);
    until(&mut game, "dress");
    assert!(game.spots().iter().any(|s| s.id == "peek"));
    // Done does nothing but point out what's missing
    press_spot(&mut game, "done");
    assert_eq!(state(&game, "phase"), "dress");
    let look = game.state()["plan"]["guests"][0]["look"].clone();
    let names = parts(&game);
    let choose = |game: &mut Player, i: usize, right: bool| {
        let options = game.state()["options"][&names[i]].as_array().unwrap().clone();
        let n = options.iter().position(|v| (*v == look[&names[i]]) == right).unwrap();
        press_spot(game, &format!("part{i}"));
        press_spot(game, &format!("wear{n}"));
    };
    for i in 0..names.len() { choose(&mut game, i, i == 0); }
    press_spot(&mut game, "done");
    wait_for_checks(&mut game);
    assert_eq!((state(&game, "stars"), game.state()["trek"]["reached"].clone()), (json!(0), json!(20)));
    press_spot(&mut game, "look");
    let mut again = open("copy-the-goo", 0, 5).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    until(&mut again, "dress");
    assert_eq!(again.state()["mine"][&names[0]], look[&names[0]], "what was right stays on");
    for i in 1..names.len() { choose(&mut again, i, true); }
    press_spot(&mut again, "done");
    wait_for_checks(&mut again);
    assert_eq!((state(&again, "stars"), again.state()["trek"]["reached"].clone()), (json!(2), json!(21)));
    press_spot(&mut again, "on");
    assert_eq!(again.state()["trek"]["level"], 21);
}

#[test]
fn todays_guest_is_the_same_for_everybody() {
    let (one, mut two) = (at(0, 20_100), at(0, 20_100));
    assert_eq!((state(&one, "plan"), state(&one, "options")), (state(&two, "plan"), state(&two, "options")));
    assert_ne!(state(&one, "plan"), state(&at(0, 20_101), "plan"));
    until(&mut two, "look");
    dress_from_sight(&mut two);
    press_spot(&mut two, "done");
    wait_for_checks(&mut two);
    press_spot(&mut two, "week");
    assert_eq!(two.state()["diary"]["days"], json!([[20_100, 2]]));
    press_spot(&mut two, "map");
    assert_eq!(two.state()["trek"]["screen"], "map");
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("copy-the-goo", || {
        stars(3, 1, 9);
    });
}

#[test]
fn everything_there_is_can_be_put_on_by_hand_and_in_a_demo() {
    let mut game = at(1, 3);
    let mut show = open("copy-the-goo", 0, 5).unwrap();
    show.set_demo(true);
    until(&mut game, "dress");
    until(&mut show, "dress");
    for (part, all) in common::content_of("copy-the-goo")["parts"].as_object().unwrap() {
        let all: Vec<_> = all.as_array().unwrap()[1..].to_vec();
        for (n, one) in all.iter().enumerate() {
            let worn = json!({ "phase": "dress", "part": 0, "ask": 0, "mine": {}, "options": { part: all }, "plan": { "parts": [part], "guests": [{ "color": "pink", "look": { part: one } }], "seconds": 5, "choices": 4, "name": "Test" } });
            set(&mut game, worn.clone());
            press_spot(&mut game, &format!("wear{n}"));
            assert_eq!(state(&game, "mine")[part], *one);
            set(&mut show, worn);
            for _ in 0..80 {
                if state(&show, "mine")[part] == *one { break; }
                show.frame(0.05).unwrap();
            }
            assert_eq!(state(&show, "mine")[part], *one, "the demo doesn't put on {one}");
        }
    }
}
