//! True or Goo: every fact comes and can be learned, what's missed comes back, a swipe answers only when it goes far enough,
//! and today's ten are the same for everybody. Its topics are shared with Close Enough (`shared/topics.rhai`).

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};
use std::collections::BTreeSet;

fn enter(seed: u64) -> Player {
    let mut game = open("true-or-goo", 0, seed).unwrap();
    game.set_today(20_811);
    game.act(&json!(["set", { "talk": [] }])).unwrap();
    game
}

/// Plays the round that's on, answering as told, and gives which questions it had and how many were right.
fn round(game: &mut Player, mut answer: impl FnMut(&Value) -> bool) -> (Vec<Value>, usize) {
    let mut asked = vec![];
    while game.state()["tops"]["screen"] == "play" {
        let q = game.state()["q"].clone();
        asked.push(q["at"].clone());
        game.act(&json!(["spot", if answer(&q) { "true" } else { "goo" }])).unwrap();
        game.act(&json!(["spot", "next"])).unwrap();
    }
    game.act(&json!(["set", { "talk": [] }])).unwrap();
    let right = game.state()["marks"].as_array().unwrap().iter().filter(|m| **m == true).count();
    (asked, right)
}

#[test]
fn the_facts_are_many_and_as_often_goo_as_not() {
    let data: Value = serde_json::from_str(&read("true-or-goo", "game.json")).unwrap();
    let (mut all, mut good) = (0, 0);
    for topic in data["content"]["topics"].as_array().unwrap() {
        let list = data["content"][topic[0].as_str().unwrap()].as_array().unwrap();
        let yes = list.iter().filter(|f| f[0] == true).count();
        assert!(yes * 10 > list.len() * 3 && yes * 10 < list.len() * 7, "{topic}: {yes} of {}", list.len());
        all += list.len();
        good += yes;
    }
    println!("{good} of {all} are true");
    assert!(all >= 300);
}

/// Somebody who knows them all sees every one within as many rounds as they take, and saying true to everything does worse.
#[test]
fn every_fact_can_be_learned_and_careless_answers_do_worse() {
    let mut game = enter(3);
    let mut seen = BTreeSet::new();
    for _ in 0..38 {
        game.act(&json!(["spot", if seen.is_empty() { "topic7" } else { "more" }])).unwrap();
        let (asked, right) = round(&mut game, |q| q["good"] == true);
        assert_eq!(right, 10);
        seen.extend(asked.iter().map(Value::to_string));
    }
    assert_eq!(seen.len(), 371);
    assert!(game.state()["told"].as_array().unwrap().contains(&json!("all")));

    let mut game = enter(4);
    let mut right = 0;
    for i in 0..20 { game.act(&json!(["spot", if i == 0 { "topic7" } else { "more" }])).unwrap(); right += round(&mut game, |_| true).1; }
    println!("always true: {right} of 200");
    // (What was missed is asked again, so somebody who never learns gets fewer than half)
    assert!((55..125).contains(&right));
}

#[test]
fn what_was_missed_comes_back_and_a_save_keeps_it() {
    let mut game = enter(5);
    game.act(&json!(["spot", "topic1"])).unwrap();
    let (missed, right) = round(&mut game, |q| q["good"] != true);
    assert_eq!((right, missed.len()), (0, 10));
    let saved = game.save();
    let mut game = enter(5);
    assert!(game.restore(&saved).unwrap());
    game.act(&json!(["spot", "more"])).unwrap();
    let (asked, _) = round(&mut game, |q| q["good"] == true);
    assert_eq!(asked.iter().filter(|q| missed.contains(q)).count(), 3);
    assert!(asked.iter().all(|q| q[0] == 1));
}

#[test]
fn today_is_the_same_for_everybody_and_no_fact_comes_twice_in_a_month() {
    let mut seen = BTreeSet::new();
    let (mut one, mut two) = (enter(1), enter(99));
    for day in 20_811..20_841 {
        let mut lists = vec![];
        for game in [&mut one, &mut two] {
            game.set_today(day);
            if game.state()["tops"]["screen"] == "end" { game.act(&json!(["spot", "home"])).unwrap(); }
            game.act(&json!(["spot", "today"])).unwrap();
            lists.push(round(game, |_| true).0);
        }
        assert_eq!(lists[0], lists[1]);
        seen.extend(lists[0].iter().map(Value::to_string));
    }
    assert_eq!(seen.len(), 300);
    assert_eq!(one.state()["diary"]["streak"], 30);
}

#[test]
fn a_swipe_answers_only_when_it_goes_far_enough() {
    let mut game = enter(6);
    game.act(&json!(["spot", "topic0"])).unwrap();
    let mut swipe = |from: f32, to: f32| {
        game.items(true).unwrap();
        game.pointer(PointerPhase::Down, from, 0.9).unwrap();
        game.pointer(PointerPhase::Move, to, 0.9).unwrap();
        game.pointer(PointerPhase::Up, to, 0.9).unwrap();
        (game.state()["phase"].clone(), game.state()["picked"].clone())
    };
    assert_eq!(swipe(0.5, 0.62).0, "ask");
    assert_eq!(swipe(0.5, 0.2), (json!("told"), json!(false)));
    // A tap right after doesn't turn the card away unread, and a later one does
    assert_eq!(swipe(0.5, 0.5).0, "told");
    for _ in 0..20 { game.frame(0.05).unwrap(); }
    game.items(true).unwrap();
    press(&mut game, 0.5, 0.9);
    assert_eq!(game.state()["phase"], "ask");
    game.key("ArrowRight").unwrap();
    assert_eq!(game.state()["picked"], true);
}

/// The player's open round stays out of a demo, whichever of its questions they're on.
#[test]
fn a_demo_leaves_the_players_questions() { demo_leaves_the_players_questions("true-or-goo", enter(8)); }
