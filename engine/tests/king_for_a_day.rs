//! King for a Day: somebody who minds the arrows does far better than somebody who doesn't, every visit and memory can be
//! met, no day takes anything away, and what was won is kept.

mod common;
use common::{keeps_its_wins, moment, open, press_spot};
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};
use std::collections::HashSet;

struct Luck(u64);
impl Luck {
    fn below(&mut self, n: u64) -> u64 {
        self.0 = self.0.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        (self.0 >> 33) % n
    }
}

fn begin(seed: u64) -> Player {
    let mut game = open("king-for-a-day", 0, seed).unwrap();
    game.act(&json!(["set", { "talk": [], "told": ["start"] }])).unwrap();
    game
}
/// Goes on to the next visitor, through supper and the week's end, and says whether there is one within the day.
fn go_on(game: &mut Player, days: usize) -> bool {
    for _ in 0..200 {
        let state = game.state();
        if state["talk"].as_array().is_some_and(|t| !t.is_empty()) {
            press_spot(game, "skip");
        } else if state["phase"] == "visit" {
            if state["walk"].as_f64().unwrap() >= 0.5 { return true; }
        } else if state["phase"] == "reply" {
            press_spot(game, "next");
        } else {
            if state["stars"].as_array().unwrap().len() >= days { return false; }
            press_spot(game, "on");
        }
        game.frame(0.05).unwrap();
        moment(game);
    }
    panic!("nobody comes");
}
/// Reads the arrows as a person does, one or two to a mood, and answers for the mood that's furthest off.
fn careful(state: &Value) -> &'static str {
    let moods: Vec<f64> = state["moods"].as_array().unwrap().iter().map(|v| v.as_f64().unwrap()).collect();
    let after = |side: &str| -> f64 {
        moods.iter().enumerate().map(|(i, mood)| {
            let change = state["now"][side][2][i].as_f64().unwrap();
            let seen = change.signum() * if change == 0.0 { 0.0 } else if change.abs() > 2.0 { 3.0 } else { 1.5 };
            (mood + seen - 10.0).abs().powi(3)
        }).sum()
    };
    if after("y") < after("n") { "yes" } else { "no" }
}
/// Plays some days, and gives the stars, the muddles, and who came. `slips` in a hundred answers are by chance.
fn play(seed: u64, days: usize, slips: u64) -> (Player, i64, usize, HashSet<String>) {
    play_for(seed, days, slips, careful)
}
fn play_for(seed: u64, days: usize, slips: u64, choose: impl Fn(&Value) -> &'static str) -> (Player, i64, usize, HashSet<String>) {
    let (mut game, mut luck, mut came) = (begin(seed), Luck(seed * 31 + 7), HashSet::new());
    let mut muddles = 0;
    while go_on(&mut game, days) {
        let state = game.state();
        came.insert(state["now_id"].as_str().unwrap().to_string());
        let side = if luck.below(100) < slips { ["yes", "no"][luck.below(2) as usize] } else { choose(&state) };
        press_spot(&mut game, side);
        if game.state()["muddle"] != "" { muddles += 1; }
        assert!(came.len() < 1000);
    }
    let stars = game.state()["stars"].as_array().unwrap().iter().map(|s| s.as_i64().unwrap()).sum();
    (game, stars, muddles, came)
}

#[test]
fn minding_the_moods_does_far_better() {
    let (mut good, mut poor) = ((0, 0), (0, 0));
    for seed in 1..=4 {
        let (_, stars, muddles, _) = play(seed, 20, 12);
        good = (good.0 + stars, good.1 + muddles);
        let (_, stars, muddles, _) = play(seed, 20, 100);
        poor = (poor.0 + stars, poor.1 + muddles);
    }
    println!("80 days: careful {good:?}, by chance {poor:?} (stars, muddles)");
    assert!(good.0 >= 155, "careful play earns two stars or more on most days: {good:?}");
    assert!(good.1 <= 7, "careful play seldom ends in a muddle: {good:?}");
    assert!(poor.0 <= 120 && poor.1 >= 28, "answers by chance do much worse: {poor:?}");
}

#[test]
fn everybody_comes_and_every_story_ends_both_ways() {
    let (mut found, mut came) = (HashSet::new(), HashSet::new());
    let data: Value = serde_json::from_str(&common::read("king-for-a-day", "game.json")).unwrap();
    for seed in 1..=3 {
        let (game, _, _, who) = play(seed + 20, 60, 70);
        came.extend(who);
        found.extend(game.state()["found"].as_array().unwrap().iter().map(|m| m.as_str().unwrap().to_string()));
    }
    // Every kind of muddle, by somebody who's after it
    for mood in 0..4 {
        for up in [1.0, -1.0] {
            let toward = |state: &Value| { let change = |side: &str| state["now"][side][2][mood].as_f64().unwrap() * up; if change("y") > change("n") { "yes" } else { "no" } };
            let (game, _, _, _) = play_for(40 + mood as u64, 14, 0, toward);
            found.extend(game.state()["found"].as_array().unwrap().iter().map(|m| m.as_str().unwrap().to_string()));
        }
    }
    let visits = data["content"]["visits"].as_object().unwrap();
    let missed: Vec<_> = visits.keys().filter(|id| !came.contains(*id)).collect();
    println!("{} visits, never came: {missed:?}", visits.len());
    assert!(visits.len() >= 120 && missed.is_empty(), "{missed:?}");
    let memories: Vec<_> = data["content"]["memories"].as_array().unwrap().iter().map(|m| m["id"].as_str().unwrap()).filter(|id| !found.contains(*id)).collect();
    assert!(memories.iter().all(|id| id.starts_with("week")), "not found: {memories:?}");
}

/// Every way a week can go has its memory.
#[test]
fn weeks_have_their_own_ends() {
    for (moods, stars, muddles, want) in [
        ([15, 10, 10, 10], [2, 2, 2, 2], 0, "week fun"), ([10, 15, 10, 9], [2, 2, 2, 2], 1, "week rest"), ([9, 10, 15, 10], [1, 1, 1, 1], 0, "week food"),
        ([9, 10, 10, 15], [2, 2, 2, 2], 0, "week order"), ([10, 10, 10, 10], [3, 3, 3, 3], 0, "week golden"), ([10, 10, 10, 10], [1, 1, 1, 1], 3, "week muddle"),
    ] {
        let mut game = begin(4);
        let still = json!(["Yes", "Fine.", [0, 0, 0, 0]]);
        game.act(&json!(["set", { "day": 5, "came": 9, "moods": moods, "stars": stars, "muddles": muddles, "now": { "w": "tuck", "s": "Hm?", "n": still, "y": still } }])).unwrap();
        assert!(go_on(&mut game, 9));
        game.act(&json!(["set", { "day": 5, "came": 9, "moods": moods, "now": { "w": "tuck", "s": "Hm?", "n": still, "y": still } }])).unwrap();
        press_spot(&mut game, "yes");
        let state = game.state();
        // (The weather may move one mood by one)
        assert_eq!(state["week"], want);
        press_spot(&mut game, "next");
        press_spot(&mut game, "skip");
        press_spot(&mut game, "on");
        assert_eq!(game.state()["phase"], "week");
        assert!(game.state()["found"].as_array().unwrap().contains(&json!(want)));
        press_spot(&mut game, "on");
        assert_eq!((game.state()["day"].clone(), game.state()["phase"].clone()), (json!(6), json!("visit")));
    }
}

#[test]
fn a_muddle_takes_nothing_away() {
    let mut game = begin(3);
    game.act(&json!(["set", { "day": 4, "stars": [2, 3, 1], "found": ["moon tea"] }])).unwrap();
    let before = game.state();
    game.act(&json!(["set", { "moods": [19, 10, 10, 10], "now": { "w": "tuck", "s": "Hm?", "n": ["No", "No.", [0, 0, 0, 0]], "y": ["Yes", "Oh!", [4, 0, 0, 0]] } }])).unwrap();
    for _ in 0..20 { game.frame(0.05).unwrap(); }
    press_spot(&mut game, "yes");
    let state = game.state();
    assert_eq!(state["muddle"], "high fun");
    let len = |v: &Value| v.as_array().unwrap().len();
    assert!(len(&state["found"]) > len(&before["found"]) && len(&state["stars"]) == len(&before["stars"]) + 1);
    // The next day starts in the middle again
    press_spot(&mut game, "next");
    press_spot(&mut game, "skip");
    press_spot(&mut game, "on");
    assert_eq!((game.state()["day"].clone(), game.state()["moods"].clone()), (json!(5), json!([10, 10, 10, 10])));
}

#[test]
fn a_day_is_kept_whatever_is_pressed() {
    keeps_its_wins("king-for-a-day", || {
        let mut game = begin(8);
        while go_on(&mut game, 1) {
            let side = careful(&game.state());
            press_spot(&mut game, side);
        }
    });
}

#[test]
fn sliding_keys_and_saves() {
    let mut game = begin(5);
    assert!(go_on(&mut game, 9));
    // A small slide is no answer, and a long one is
    game.act(&json!(["pull", 0.4, 0.7, 0.46, 0.7])).unwrap_or(());
    assert_eq!(game.state()["phase"], "visit");
    game.act(&json!(["pull", 0.4, 0.7, 0.75, 0.7])).unwrap();
    assert_eq!((game.state()["phase"].clone(), game.state()["side"].clone()), (json!("reply"), json!("y")));
    let saved = game.save();
    let mut again = open("king-for-a-day", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state(), game.state());
    again.key(" ").unwrap();
    assert!(go_on(&mut again, 9));
    again.key("n").unwrap();
    assert_eq!((again.state()["phase"].clone(), again.state()["side"].clone()), (json!("reply"), json!("n")));
    // Left alone, the next visitor comes by themselves
    for _ in 0..240 { again.frame(0.05).unwrap(); }
    assert_eq!(again.state()["came"], 2);
    assert_eq!(again.state()["phase"], "visit");
    // The album opens over anything, and closes again
    again.key("a").unwrap();
    assert_eq!(again.state()["page"], 0);
    press_spot(&mut again, "after");
    press_spot(&mut again, "shut");
    assert_eq!(again.state()["phase"], "visit");
}

/// A visitor who's leaned and let go of comes back to the middle a little at a time, answered or not.
#[test]
fn a_visitor_who_is_let_go_of_never_jumps() {
    for (to, answered) in [(0.62, false), (0.8, true), (0.2, true)] {
        let mut game = begin(3);
        assert!(go_on(&mut game, 1));
        for _ in 0..40 { game.frame(0.05).unwrap(); }
        game.pointer(PointerPhase::Down, 0.5, 0.8).unwrap();
        game.pointer(PointerPhase::Move, to, 0.8).unwrap();
        let mut was = game.state()["lean"].as_f64().unwrap();
        assert!(was.abs() > 0.4);
        game.pointer(PointerPhase::Up, to, 0.8).unwrap();
        for _ in 0..60 {
            let now = game.state()["lean"].as_f64().unwrap();
            assert!((now - was).abs() < 0.2, "slid to {to}, it jumps from {was} to {now}");
            was = now;
            game.frame(1.0 / 60.0).unwrap();
        }
        assert_eq!(was, 0.0, "slid to {to}");
        assert_eq!(game.state()["phase"] == "reply", answered, "slid to {to}");
    }
}
