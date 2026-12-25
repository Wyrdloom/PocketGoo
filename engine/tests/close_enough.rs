//! Close Enough: every answer can be reached on its line and is worth 100, somebody who knows a little beats the other three
//! more often than not, a careless guesser doesn't, and today's are the same for everybody.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

fn enter(seed: u64) -> Player {
    let mut game = open("close-enough", 0, seed).unwrap();
    game.set_today(20_811);
    game.act(&json!(["set", { "talk": [] }])).unwrap();
    game
}

fn number(value: &Value) -> f64 { value.as_f64().unwrap() }

/// Where a number is on a question's line, worked out without the game.
fn place(q: &Value) -> f64 {
    let (v, low, high) = (number(&q["answer"]), number(&q["low"]), number(&q["high"]));
    if number(&q["step"]) == 0.0 { (v / low).ln() / (high / low).ln() } else { (v - low) / (high - low) }
}

/// Plays a round, guessing at a place for each question, and gives everybody's sums.
fn round(game: &mut Player, mut guess: impl FnMut(&Value, i64) -> f64) -> Vec<i64> {
    while game.state()["tops"]["screen"] == "play" {
        let state = game.state();
        let x = guess(&state["q"], state["tops"]["at"].as_i64().unwrap()).clamp(0.0, 1.0) * 0.833 + 0.0835;
        game.items(true).unwrap();
        press(game, x as f32, 0.9);
        for id in ["guess", "next", "next"] { game.act(&json!(["spot", id])).unwrap(); }
    }
    game.state()["sums"].as_array().unwrap().iter().map(|v| v.as_i64().unwrap()).collect()
}

/// Every question there is, asked in turn: a guess at the very place gets all the points.
#[test]
fn every_answer_is_on_its_line_and_worth_a_hundred() {
    let data: Value = serde_json::from_str(&read("close-enough", "game.json")).unwrap();
    let mut game = enter(1);
    game.act(&json!(["spot", "topic7"])).unwrap();
    let (mut all, mut held) = (0, vec![]);
    for (t, topic) in data["content"]["topics"].as_array().unwrap().iter().enumerate() {
        for (i, q) in data["content"][topic[0].as_str().unwrap()].as_array().unwrap().iter().enumerate() {
            let q = json!({ "at": [t, i], "says": q[0], "answer": q[1], "low": q[2], "high": q[3], "step": q[4], "unit": q[5], "why": q[6] });
            let marks = game.state()["marks"].clone();
            game.act(&json!(["set", { "q": q, "place": place(&q), "phase": "ask", "marks": marks }])).unwrap();
            game.items(true).unwrap();
            game.act(&json!(["spot", "guess"])).unwrap();
            assert_eq!(game.state()["got"][0], 100, "{q}");
            game.act(&json!(["spot", "next"])).unwrap();
            assert!(game.status().unwrap().status.contains("100 points"));
            assert!((place(&q) - 0.5).abs() > 0.04, "The line begins on the answer: {q}");
            held.push(place(&q));
            all += 1;
        }
    }
    let middle = held.iter().filter(|p| (0.4..0.6).contains(*p)).count();
    println!("{all} questions, {middle} with the answer in the middle fifth, on average at {:.2}", held.iter().sum::<f64>() / f64::from(all));
    assert!(all >= 200 && middle * 3 < all as usize);
}

#[test]
fn knowing_a_little_wins_and_always_the_middle_does_not() {
    let mut firsts = [0, 0];
    let mut sums = [0; 5];
    for seed in 0..60 {
        for careless in [false, true] {
            let mut game = enter(seed);
            game.act(&json!(["spot", "topic7"])).unwrap();
            // Off by a fifteenth of the line on average
            let got = round(&mut game, |q, at| if careless { 0.5 } else { place(q) + [0.12, -0.04, 0.06, -0.1, 0.02, -0.08, 0.05][((at + seed as i64) % 7) as usize] });
            if got[0] >= *got.iter().max().unwrap() { firsts[usize::from(careless)] += 1; }
            sums[if careless { 4 } else { 0 }] += got[0];
            if !careless { for i in 1..4 { sums[i] += got[i]; } }
        }
    }
    println!("first {} and {} times of 60; a round: you {}, Pip {}, Dash {}, Slosh {}, always the middle {}", firsts[0], firsts[1], sums[0] / 60, sums[1] / 60, sums[2] / 60, sums[3] / 60, sums[4] / 60);
    assert!(firsts[0] > 40 && firsts[1] < 12, "{firsts:?}");
}

#[test]
fn today_is_the_same_for_everybody_with_the_same_guesses() {
    let today = [1, 99].map(|seed| {
        let mut game = enter(seed);
        game.act(&json!(["spot", "today"])).unwrap();
        round(&mut game, |_, _| 0.5);
        game
    });
    assert_eq!(today[0].state()["sums"], today[1].state()["sums"]);
    assert_eq!(today[0].state()["diary"]["streak"], 1);
    let saved = today[0].save();
    let mut again = enter(1);
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state()["tops"]["known"], today[0].state()["tops"]["known"]);
}

#[test]
fn sliding_keys_and_small_steps_all_move_the_guess() {
    let mut game = enter(2);
    game.act(&json!(["spot", "topic0"])).unwrap();
    let q = json!({ "at": [0, 0], "says": "?", "answer": 10, "low": 2, "high": 24, "step": 1, "unit": "", "why": "!" });
    game.act(&json!(["set", { "q": q, "place": 0.5 }])).unwrap();
    let at = |game: &Player| (number(&game.state()["place"]) * 22.0).round() + 2.0;
    game.key("ArrowRight").unwrap();
    assert_eq!(at(&game), 14.0);
    // Held, it goes on by itself
    for _ in 0..30 { game.frame(0.05).unwrap(); }
    assert!(at(&game) > 17.0);
    game.key_up("ArrowRight");
    game.act(&json!(["spot", "less"])).unwrap();
    game.items(true).unwrap();
    game.pointer(PointerPhase::Down, 0.5, 0.9).unwrap();
    game.pointer(PointerPhase::Move, 0.0835, 0.9).unwrap();
    game.pointer(PointerPhase::Up, 0.0835, 0.9).unwrap();
    assert_eq!(at(&game), 2.0);
    game.key("Enter").unwrap();
    for _ in 0..70 { game.frame(0.05).unwrap(); }
    assert_eq!(game.state()["phase"], "told");
}

/// The player's open round stays out of a demo, whichever of its questions they're on.
#[test]
fn a_demo_leaves_the_players_questions() { demo_leaves_the_players_questions("close-enough", enter(8)); }
