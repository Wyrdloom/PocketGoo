//! Goo Typist: an ordinary typist wins at the usual speed, a slow one on Calm with only the screen's keys, whoever presses
//! anything does much worse, and nothing ever ends a level or takes it back to the start.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

const LEVELS: i64 = 32;
const STEP: f32 = 0.05;

fn enter(level: i64, speed: i64) -> Player {
    let mut game = open("goo-typist", 0, 1).unwrap();
    game.act(&json!(["set", { "talk": [], "told": ["start", "land1", "land2", "land3", "end"], "speed": speed, "trek": map_of(level, (level.min(LEVELS) - 1) / 8) }])).unwrap();
    game.act(&json!(["spot", if level > LEVELS { "play".into() } else { format!("stop{level}") }])).unwrap();
    game
}

/// The letter to type now: the next of the word that's begun, or how the lowest goo's begins.
fn next_letter(state: &Value) -> Option<String> {
    let goos = state["goos"].as_array().unwrap();
    let low = |a: &&Value, b: &&Value| a["y"].as_f64().unwrap().total_cmp(&b["y"].as_f64().unwrap());
    let goo = goos.iter().find(|g| g["id"] == state["target"]).or_else(|| goos.iter().max_by(low))?;
    let at = goo["n"].as_u64().unwrap() as usize;
    Some(goo["words"][0].as_str().unwrap()[at..=at].to_string())
}

/// Plays with so many letters a second and a mistake every so many letters. Gives the stars and the rests, or `None` when it
/// isn't won in so many seconds.
fn play(game: &mut Player, letters: f32, wrong_each: usize, taps: bool, seconds: f32) -> Option<(i64, i64)> {
    let (mut wait, mut typed) = (0.6, 0);
    let mut time = 0.0;
    while time < seconds {
        time += STEP;
        game.frame(STEP).unwrap();
        moment(game);
        if game.state()["phase"] == "won" {
            return Some((game.state()["trek"]["stars"].as_array().unwrap().last().unwrap().as_i64().unwrap(), game.state()["rests"].as_i64().unwrap()));
        }
        wait -= STEP;
        if wait > 0.0 { continue; }
        if let Some(letter) = next_letter(&game.state()) {
            typed += 1;
            let letter = if wrong_each > 0 && typed % wrong_each == 0 { "x".to_string() } else { letter };
            if taps { press_spot(game, &format!("k{letter}")); } else { game.key(&letter).unwrap(); game.key_up(&letter); }
            moment(game);
            wait += 1.0 / letters;
        } else {
            wait = 0.25;
        }
    }
    None
}

#[test]
fn an_ordinary_typist_wins_at_the_usual_speed() {
    let results: Vec<_> = (1..=LEVELS).chain([33, 40, 47, 56, 70]).map(|level| (level, play(&mut enter(level, 1), 3.2, 25, false, 400.0).expect("it takes too long"))).collect();
    println!("{results:?}");
    assert!(results.iter().filter(|r| r.1.0 == 3).count() * 10 >= results.len() * 8, "too few with three stars");
    assert!(results.iter().filter(|r| r.1.1 > 0).count() <= 2, "too many rests");
}

#[test]
fn a_slow_thumb_wins_on_calm_with_the_keys_on_the_screen() {
    let results: Vec<_> = [1, 4, 8, 12, 16, 20, 24, 29, 32, 45].map(|level| (level, play(&mut enter(level, 0), 1.3, 15, true, 900.0).expect("it takes too long"))).into();
    println!("{results:?}");
    assert!(results.iter().all(|r| r.1.1 == 0), "a slow typist has to rest on Calm");
    assert!(results.iter().filter(|r| r.1.0 == 3).count() >= 7);
}

#[test]
fn quick_is_for_quick_typists() {
    let fast: i64 = [6, 14, 22, 30, 50].iter().map(|level| play(&mut enter(*level, 2), 6.0, 40, false, 300.0).unwrap().0).sum();
    let slow: i64 = [6, 14, 22, 30, 50].iter().map(|level| play(&mut enter(*level, 2), 1.6, 40, false, 900.0).map_or(0, |r| r.0)).sum();
    println!("{fast} stars against {slow}");
    assert!(fast >= 13 && slow <= fast - 5);
}

#[test]
fn pressing_anything_does_much_worse_and_nothing_ends_a_level() {
    for level in [3, 16, 28] {
        let mut game = enter(level, 1);
        let mut turn = 9_u32;
        for i in 0..2400 {
            game.frame(STEP).unwrap();
            if i % 5 == 0 {
                turn = turn.wrapping_mul(1_103_515_245).wrapping_add(12345);
                game.key(&char::from(b'a' + ((turn >> 16) % 26) as u8).to_string()).unwrap();
            }
        }
        let state = game.state();
        assert!(state["rests"].as_i64().unwrap() > 0 && state["phase"] == "play", "level {level}: random keys do too well");
        // Somebody who begins to type then still wins
        assert_eq!(play(&mut game, 3.2, 0, false, 500.0).expect("a setback can't be made up for").0, 1);
    }
}

#[test]
fn no_two_words_in_the_air_begin_alike_and_all_can_be_spelled() {
    for level in 1..=LEVELS + 12 {
        let mut game = enter(level, 1);
        let keys = game.state()["plan"]["keys"].as_str().unwrap().to_string();
        for i in 0..500 {
            game.frame(STEP).unwrap();
            let state = game.state();
            let mut first: Vec<String> = Vec::new();
            for goo in state["goos"].as_array().unwrap() {
                for word in goo["words"].as_array().unwrap() {
                    let word = word.as_str().unwrap();
                    assert!(word.chars().all(|c| keys.contains(c)), "level {level} has no key for {word}");
                }
                if goo["kind"] != "big" { first.extend(goo["words"].as_array().unwrap().iter().map(|w| w.as_str().unwrap()[..1].to_string())); } else { first.push(goo["words"][0].as_str().unwrap()[..1].to_string()); }
            }
            let all = first.len();
            first.sort(); first.dedup();
            assert_eq!(all, first.len(), "level {level}: two words begin alike");
            if i % 9 == 0 && let Some(letter) = next_letter(&state) { game.key(&letter).unwrap(); }
        }
    }
}

#[test]
fn two_thumbs_type_and_a_held_key_counts_once() {
    let mut game = enter(5, 1);
    game.act(&json!(["set", { "goos": [{ "id": 90, "words": ["pop"], "n": 0, "x": 0.5, "y": 0.4, "pace": 1.0, "kind": "", "look": 0 }], "left": 3, "next": 9.0 }])).unwrap();
    let at = |game: &Player, id: &str| game.spots().iter().find(|s| s.id == id).unwrap().middle();
    let (p, o) = (at(&game, "kp"), at(&game, "ko"));
    game.touch(1, PointerPhase::Down, p.0, p.1).unwrap();
    for _ in 0..10 { game.frame(STEP).unwrap(); }
    assert_eq!(game.state()["goos"][0]["n"], 1);
    game.touch(2, PointerPhase::Down, o.0, o.1).unwrap();
    game.frame(STEP).unwrap();
    assert_eq!(game.state()["goos"][0]["n"], 2);
    game.touch(1, PointerPhase::Up, p.0, p.1).unwrap();
    game.touch(2, PointerPhase::Up, o.0, o.1).unwrap();
    game.frame(STEP).unwrap();
    assert_eq!((game.state()["goos"][0]["n"].clone(), game.state()["wrong"].clone()), (json!(2), json!(0)));
    // Down and up between two frames counts too
    game.touch(1, PointerPhase::Down, p.0, p.1).unwrap();
    game.touch(1, PointerPhase::Up, p.0, p.1).unwrap();
    assert!(game.state()["goos"].as_array().unwrap().is_empty());
}

#[test]
fn a_controller_can_win_on_calm() {
    let mut game = enter(3, 0);
    // One step or press each fifth of a second
    for i in 0..9000 {
        game.frame(STEP).unwrap();
        if game.state()["phase"] == "won" { break; }
        if i % 4 != 0 { continue; }
        let Some(letter) = next_letter(&game.state()) else { continue };
        let place = |id: &str| game.spots().iter().find(|s| s.id == id).map(|s| s.middle());
        let to = place(&format!("k{letter}")).unwrap();
        let here = game.focused_spot().and_then(|id| place(&id)).unwrap();
        let (dx, dy) = (to.0 - here.0, to.1 - here.1);
        let key = if dy.abs() > 0.07 { if dy > 0.0 { "ArrowDown" } else { "ArrowUp" } } else if dx.abs() > 0.03 { if dx > 0.0 { "ArrowRight" } else { "ArrowLeft" } } else { "Enter" };
        game.key(key).unwrap();
        game.key_up(key);
    }
    assert_eq!((game.state()["phase"].clone(), game.state()["rests"].clone()), (json!("won"), json!(0)));
}

#[test]
fn a_save_goes_on_and_each_day_is_the_same_for_all() {
    let mut game = enter(18, 1);
    for _ in 0..200 { game.frame(STEP).unwrap(); }
    let mut again = open("goo-typist", 0, 1).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    assert_eq!(again.state(), game.state());
    assert!(play(&mut again, 4.0, 0, false, 400.0).is_some());
    let today = |seed: u64| {
        let mut game = open("goo-typist", 0, seed).unwrap();
        game.set_today(20_811);
        game.act(&json!(["set", { "talk": [], "trek": map_of(3, 0) }])).unwrap();
        game.act(&json!(["spot", "today"])).unwrap();
        for _ in 0..100 { game.frame(STEP).unwrap(); }
        (game.state()["goos"].clone(), game.state()["plan"].clone())
    };
    assert_eq!(today(1), today(99));
}

/// Whatever is pressed between the last word and the end card, the win stays.
#[test]
fn no_press_after_the_last_word_loses_the_win() {
    keeps_its_wins("goo-typist", || { play(&mut enter(2, 1), 5.0, 0, false, 200.0).unwrap(); });
}
