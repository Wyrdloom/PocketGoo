//! Goo Detective: every case has exactly one answer, the reasoning the game shows is sound and reaches it, guessing is worse than
//! thinking but never gets stuck, and what's kept.

mod common;
use common::{open, press_spot, read};
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};
use std::collections::HashSet;

const GAME: &str = "goo-detective";
const CASES: usize = 40;
const HONEST: i64 = 1;
const FIBBING: i64 = 2;
const MUDDLED: i64 = 4;

/// The hand-made cases, in order.
fn cases() -> Vec<Value> {
    let content = serde_json::from_str::<Value>(&read(GAME, "game.json")).unwrap()["content"].take();
    (1..=4).flat_map(|land| content[format!("cases{land}")].as_array().unwrap().clone()).collect()
}

/// A game with its story told, and the first `won` cases solved.
fn game(won: usize, seed: u64) -> Player {
    let mut player = open(GAME, 0, seed).unwrap();
    let best: serde_json::Map<_, _> = (1..=won).map(|n| (n.to_string(), json!(1))).collect();
    player.act(&json!(["set", { "best": best, "told": ["land1", "land2", "land3", "land4", "end"] }])).unwrap();
    player
}

fn open_case(player: &mut Player, n: usize) {
    press_spot(player, "cases");
    let land = format!("land{}", (n - 1) / 10);
    if has(player, &land) {
        press_spot(player, &land);
    }
    press_spot(player, &format!("stop{n}"));
}

fn now(player: &Player) -> Value {
    let state = player.state();
    state["games"][state["mode"].as_str().unwrap()].clone()
}

fn has(player: &Player, id: &str) -> bool {
    player.spots().iter().any(|spot| spot.id == id)
}

fn number(value: &Value) -> i64 {
    value.as_i64().unwrap_or_else(|| panic!("{value} is no whole number"))
}

fn list(value: &Value) -> &Vec<Value> {
    value.as_array().unwrap()
}

/// Whether a fact is true, worked out apart from the game's own script.
fn is_true(case: &Value, fact: &Value, kinds: &[i64], culprit: i64) -> bool {
    let a = || number(&fact[1]);
    let b = || number(&fact[2]);
    let kind = |i: i64| kinds[i as usize];
    match fact[0].as_str().unwrap() {
        "did" => culprit == a(),
        "not" => culprit != a(),
        "two" => culprit == a() || culprit == b(),
        "has" => case["items"][culprit as usize] == fact[1],
        "hasnt" => case["items"][culprit as usize] != fact[1],
        "next" => (culprit - a()).abs() == 1,
        "above" => culprit < a(),
        "below" => culprit > a(),
        "end" => culprit == 0 || culprit == kinds.len() as i64 - 1,
        "fib" => kind(a()) == FIBBING,
        "hon" => kind(a()) == HONEST,
        "same" => kind(a()) == kind(b()),
        "diff" => kind(a()) != kind(b()),
        "count" => kinds.iter().filter(|k| **k == FIBBING).count() as i64 == a(),
        "cfib" => kind(culprit) == FIBBING,
        "chon" => kind(culprit) == HONEST,
        "mix" => kinds.iter().filter(|k| **k == MUDDLED).count() == 1,
        other => panic!("no fact is called {other}"),
    }
}

/// Every answer that fits a case, by trying them all.
fn answers(case: &Value) -> Vec<(Vec<i64>, i64)> {
    let n = number(&case["n"]) as usize;
    let choices: &[i64] = if case["mix"] == true { &[HONEST, FIBBING, MUDDLED] } else { &[HONEST, FIBBING] };
    let mut found = Vec::new();
    for code in 0..choices.len().pow(n as u32) {
        let kinds: Vec<i64> = (0..n).map(|i| choices[code / choices.len().pow(i as u32) % choices.len()]).collect();
        for culprit in 0..n as i64 {
            let fits = list(&case["notes"]).iter().all(|f| is_true(case, f, &kinds, culprit))
                && (0..n).all(|i| {
                    let says = list(&case["says"][i]);
                    let right = says.iter().filter(|f| is_true(case, f, &kinds, culprit)).count();
                    match kinds[i] {
                        HONEST => right == says.len(),
                        FIBBING => right == 0,
                        _ => says.len() == 2 && right == 1,
                    }
                });
            if fits {
                found.push((kinds.clone(), culprit));
            }
        }
    }
    found
}

/// Checks that a case has one answer, that it's the one the game knows, and that nobody calls itself a fibber.
fn answer(case: &Value, at: &str) -> (Vec<i64>, i64) {
    let mut found = answers(case);
    assert_eq!(found.len(), 1, "{at}: {found:?} for {case}");
    let answer = found.pop().unwrap();
    assert_eq!(json!(answer.0), case["k"], "{at}");
    assert_eq!(json!(answer.1), case["c"], "{at}");
    for (i, says) in list(&case["says"]).iter().enumerate() {
        assert!((1..=2).contains(&list(says).len()), "{at}");
        for fact in list(says) {
            assert!(!(["fib", "hon"].contains(&fact[0].as_str().unwrap()) && fact[1] == json!(i)), "{at}: {i} says {fact}");
            assert!(!list(&case["notes"]).contains(fact), "{at}: {i} says what's known already");
        }
    }
    answer
}

/// Fills in the notes with an answer and closes the case.
fn close(player: &mut Player, kinds: &[i64], culprit: i64) {
    if has(player, "hush") {
        press_spot(player, "hush");
    }
    press_spot(player, "clear");
    for (i, kind) in kinds.iter().enumerate() {
        for _ in 0..[0, 1, 2, 0, 3][*kind as usize] {
            press_spot(player, &format!("mark{i}"));
        }
    }
    press_spot(player, &format!("who{culprit}"));
    press_spot(player, "check");
    player.items(false).unwrap();
}

/// Goes through the reasoning of a solved case, and checks that each step keeps the answer and rules something out.
fn follow(player: &mut Player, case: &Value, at: &str) -> usize {
    let (kinds, culprit) = answer(case, at);
    let left = |known: &Value| list(&known["k"]).iter().map(|k| number(k).count_ones()).sum::<u32>() + number(&known["c"]).count_ones();
    press_spot(player, "why");
    let mut before = u32::MAX;
    for steps in 1..40 {
        let why = player.state()["why"].clone();
        let words = why["words"].as_str().unwrap();
        for (i, kind) in kinds.iter().enumerate() {
            assert!(number(&why["d"]["k"][i]) & kind != 0, "{at}: \"{words}\" is wrong about {i}");
        }
        assert!(number(&why["d"]["c"]) & (1 << culprit) != 0, "{at}: \"{words}\" is wrong about who did it");
        assert!(left(&why["d"]) < before, "{at}: \"{words}\" says nothing new");
        assert!(words.len() < 330 && !words.contains("  ") && !words.contains("So .") && !words.contains("means ."), "{at}: {words}");
        before = left(&why["d"]);
        player.items(false).unwrap();
        press_spot(player, "more");
        if why["done"] == true {
            assert_eq!(before as usize, kinds.len() + 1, "{at}: the reasoning stops early at \"{words}\"");
            return steps;
        }
    }
    panic!("{at}: the reasoning doesn't end");
}

/// Waits for a made case.
fn made(player: &mut Player, at: &str) -> Value {
    for _ in 0..6000 {
        if player.state()["screen"] == "play" {
            return now(player);
        }
        player.frame(1.0 / 60.0).unwrap(); common::moment(&player);
    }
    panic!("{at}: no case found");
}

#[test]
fn every_case_has_one_answer_that_reasoning_reaches() {
    let cases = cases();
    assert_eq!(cases.len(), CASES);
    let mut player = game(CASES, 1);
    let mut titles = HashSet::new();
    for (i, case) in cases.iter().enumerate() {
        let at = format!("case {}", i + 1);
        let (kinds, culprit) = answer(&case["g"], &at);
        assert!(titles.insert(case["title"].to_string()), "{at}: its title comes twice");
        open_case(&mut player, i + 1);
        player.items(false).unwrap();
        close(&mut player, &kinds, culprit);
        assert_eq!(player.state()["best"][(i + 1).to_string()], 3, "{at}");
        follow(&mut player, &case["g"], &at);
        press_spot(&mut player, "done");
        press_spot(&mut player, "close");
    }
}

#[test]
fn hints_alone_close_every_case_and_mend_wrong_notes() {
    let mut random = Random::new(3);
    let mut player = game(CASES, 2);
    for n in (1..=CASES).step_by(3) {
        open_case(&mut player, n);
        let count = number(&now(&player)["n"]) as usize;
        for _ in 0..6 {
            let what = ["mark", "who"][random.below(2)];
            press_spot(&mut player, &format!("{what}{}", random.below(count)));
        }
        let mut hints = 0;
        loop {
            press_spot(&mut player, "hint");
            hints += 1;
            assert!(hints < 40, "case {n}: hints go on and on");
            let game = now(&player);
            if game["marks"] == game["k"] && game["did"] == game["c"] {
                break;
            }
        }
        press_spot(&mut player, "hush");
        press_spot(&mut player, "check");
        assert!(now(&player)["over"] == true, "case {n}");
        assert!(player.status().unwrap().status.ends_with(if hints > 4 { "1 star" } else { "stars" }), "case {n}");
        press_spot(&mut player, "done");
        press_spot(&mut player, "close");
    }
}

#[test]
fn guessing_costs_stars_and_says_what_does_not_fit() {
    let mut random = Random::new(9);
    let (mut stars, mut cases) = (0, 0);
    for n in [2, 9, 15, 24, 28, 33, 38] {
        let mut player = game(CASES, n as u64);
        open_case(&mut player, n);
        let game = now(&player);
        let (count, kinds) = (number(&game["n"]) as usize, if game["mix"] == true { vec![1, 2, 4] } else { vec![1, 2] });
        let mut tries = 0;
        while now(&player)["over"] != true {
            tries += 1;
            // (Whoever goes on guessing for ever can still ask)
            if tries > 60 {
                close(&mut player, &serde_json::from_value::<Vec<i64>>(game["k"].clone()).unwrap(), number(&game["c"]));
                break;
            }
            let guess: Vec<i64> = (0..count).map(|_| kinds[random.below(kinds.len())]).collect();
            close(&mut player, &guess, random.below(count) as i64);
            if now(&player)["over"] != true {
                let says = player.state()["says"].as_str().unwrap().to_string();
                assert!(says.starts_with("That can't be."), "case {n}: \"{says}\"");
                press_spot(&mut player, "hush");
            }
        }
        cases += 1;
        stars += number(&player.state()["best"][n.to_string()]).max(1);
    }
    assert!(stars < cases * 2, "guessing won {stars} stars in {cases} cases");
}

#[test]
fn made_cases_have_one_answer_and_the_day_has_the_same_for_all() {
    let mut player = game(0, 5);
    for (size, goos) in [("small", 3..=4), ("medium", 4..=5), ("large", 5..=6)] {
        press_spot(&mut player, size);
        let mut seen = HashSet::new();
        for round in 0..8 {
            let at = format!("{size} case {round}");
            let case = made(&mut player, &at);
            assert!(goos.contains(&number(&case["n"])), "{at}");
            assert!(seen.insert(format!("{}{}", case["cast"], case["says"])), "{at} came before");
            let (kinds, culprit) = answer(&case, &at);
            close(&mut player, &kinds, culprit);
            follow(&mut player, &case, &at);
            press_spot(&mut player, "next");
        }
        made(&mut player, size);
        press_spot(&mut player, "leave");
        assert_eq!(player.state()["solved"][size], 8);
    }
    for day in 9854..9862 {
        let at = format!("day {day}");
        let mut both = [3, 77].map(|seed| {
            let mut player = game(0, seed);
            player.set_today(day);
            press_spot(&mut player, "today");
            (made(&mut player, &at), player)
        });
        assert_eq!(both[0].0, both[1].0, "{at}");
        let (kinds, culprit) = answer(&both[0].0, &at);
        close(&mut both[0].1, &kinds, culprit);
        assert_eq!(now(&both[0].1)["over"], true, "{at}");
    }
}

#[test]
fn the_streak_grows_and_notes_are_kept() {
    let mut player = game(0, 5);
    for day in 0..3 {
        player.set_today(9900 + day);
        press_spot(&mut player, "today");
        let case = made(&mut player, "the day");
        let (kinds, culprit) = answer(&case, "the day");
        // Closed and opened again with half the notes made
        press_spot(&mut player, "mark0");
        press_spot(&mut player, "who1");
        let before = player.state();
        let saved = player.save();
        player = game(0, 5);
        player.set_today(9900 + day);
        if !player.restore(&saved).unwrap() {
            player.act(&json!(["set", before])).unwrap();
            panic!("not opened again. {:?}", player.items(false).err());
        }
        assert_eq!(player.state()["games"], before["games"]);
        close(&mut player, &kinds, culprit);
        let shared = player.status().unwrap().share;
        assert!(shared.contains("★★★") && !shared.contains(" did it"), "{shared}");
        press_spot(&mut player, "done");
        assert_eq!(player.state()["screen"], "home");
    }
    assert!(player.status().unwrap().status.contains("3 days"));
    // Today's stays solved, and opens again to look at
    press_spot(&mut player, "today");
    assert_eq!(now(&player)["over"], true);
}

#[test]
fn keys_alone_solve_the_first_case() {
    let mut player = game(0, 5);
    open_case(&mut player, 1);
    let (kinds, culprit) = answer(&now(&player), "case 1");
    for (i, kind) in kinds.iter().enumerate() {
        for _ in 0..*kind {
            player.key(&(i + 1).to_string()).unwrap();
        }
    }
    press_spot(&mut player, &format!("who{culprit}"));
    player.key("c").unwrap();
    assert_eq!(player.state()["best"]["1"], 3);
    player.key("Backspace").unwrap();
    assert!(has(&player, "stop2") && !has(&player, "stop3"));
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-detective", || {
        let mut player = game(0, 1);
        let (kinds, culprit) = answer(&cases()[0]["g"], "case 1");
        open_case(&mut player, 1);
        close(&mut player, &kinds, culprit);
    });
}

/// Whatever room there is beside the view, everything can be pressed, lies over nothing else, and is on the screen.
#[test]
fn at_any_width_nothing_lies_over_anything_else_or_past_the_screen() {
    for beside in [0.0_f32, 0.4, 0.8, 1.07, 1.6] {
        for n in [1, 19, 40] {
            let mut player = game(39, 5);
            player.set_spare([beside, 0.0]).unwrap();
            open_case(&mut player, n);
            let look = |player: &Player, when: &str| {
                let a = if beside < 0.75 { 0.0 } else { beside };
                let spots: Vec<_> = player.spots().iter().map(|s| (s.id.clone(), s.x, s.y, s.w, s.h)).collect();
                for (i, s) in spots.iter().enumerate() {
                    assert!(s.1 >= -a && s.1 + s.3 <= 1.0 + a && s.2 >= 0.0 && s.2 + s.4 <= 1.6, "case {n} {when} at {beside}: {s:?}");
                    for o in &spots[i + 1..] {
                        let apart = s.1 + s.3 <= o.1 + 0.001 || o.1 + o.3 <= s.1 + 0.001 || s.2 + s.4 <= o.2 + 0.001 || o.2 + o.4 <= s.2 + 0.001;
                        assert!(apart, "case {n} {when} at {beside}: {s:?} over {o:?}");
                    }
                }
            };
            if has(&player, "hush") {
                look(&player, "at first");
                press_spot(&mut player, "hush");
            }
            assert!(["hint", "clear", "check", "who2", "mark2"].iter().all(|id| has(&player, id)));
            look(&player, "in play");
            press_spot(&mut player, "hint");
            assert!(has(&player, "hush"));
            look(&player, "with a hint");
        }
    }
}
