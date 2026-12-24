//! Goo Mold: every mold can be filled to its lines, by finger and by key, and stars go by how close somebody came.

mod common;

use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

const MOLDS: usize = 32;

fn at(level: usize) -> Player {
    let mut player = open("goo-mold", 0, 5).unwrap();
    player.set_today(20_100);
    let page = level.saturating_sub(1).min(MOLDS - 1) / 8;
    player.act(&json!(["set", { "talk": [], "told": ["start", "kindz", "kindm", "kindp", "kindv", "page1", "page2", "page3", "end"],
        "trek": { "screen": "map", "page": page, "level": level.max(1), "reached": level.max(1), "stars": vec![1; level.saturating_sub(1)], "day": 0 } }])).unwrap();
    player.items(false).unwrap();
    press_spot(&mut player, if level == 0 { "today" } else { "play" });
    player
}

fn phase(player: &Player) -> String {
    player.state()["phase"].as_str().unwrap().to_string()
}

fn number(value: &Value) -> f64 {
    value.as_f64().unwrap()
}

/// Pours every color, stopping `off` past where it would end up right on its line.
fn play(player: &mut Player, off: impl Fn(usize) -> f64, keys: bool) {
    let kinds = serde_json::from_str::<Value>(&read("goo-mold", "game.json")).unwrap()["content"]["kinds"].clone();
    for _ in 0..12_000 {
        moment(player);
        let state = player.state();
        match phase(player).as_str() {
            "won" => return,
            "ready" | "pour" => {
                let job = state["job"].as_u64().unwrap() as usize;
                let (kind, to) = (&kinds[state["mold"]["jobs"][job][0].as_str().unwrap()], number(&state["mold"]["jobs"][job][1]));
                let from = state["bands"].as_array().unwrap().last().map_or(0.0, number);
                let falling: f64 = state["air"].as_array().unwrap().iter().map(|d| number(&d[1])).sum();
                let ends = from + (number(&state["level"]) + falling + number(&state["flow"]) * number(&kind[3]) / 14.0 - from) * number(&kind[5]);
                let go = ends < to + off(job) || state["pours"] == 0;
                match (go, phase(player) == "pour", keys) {
                    (true, false, false) => { player.pointer(PointerPhase::Down, 0.5, 0.9).unwrap(); }
                    (true, false, true) => { player.key(" ").unwrap(); }
                    (false, true, false) => { player.pointer(PointerPhase::Up, 0.5, 0.9).unwrap(); }
                    (false, true, true) => { player.key_up(" "); }
                    _ => {}
                }
            }
            // (Nothing to do but wait)
            _ => for _ in 0..7 {
                player.frame(1.0 / 60.0).unwrap();
                moment(player);
            },
        }
        player.frame(1.0 / 60.0).unwrap();
    }
    panic!("never done: {}", player.state());
}

fn stars(player: &Player) -> i64 {
    player.state()["stars"].as_i64().unwrap()
}

#[test]
fn every_mold_can_be_filled_perfectly() {
    for level in 1..=MOLDS {
        let mut player = at(level);
        let state = player.state();
        // (Nothing that's asked for is somewhere goo can't get to)
        let jobs = state["mold"]["jobs"].as_array().unwrap();
        assert!(jobs.windows(2).all(|two| number(&two[1][1]) - number(&two[0][1]) > 0.1) && number(&jobs[jobs.len() - 1][1]) < 0.96, "{level}");
        assert!(number(&state["total"]) > 0.16, "{level}: {}", state["total"]);
        play(&mut player, |_| 0.0, level % 2 == 0);
        assert_eq!(stars(&player), 3, "{level}: {}", player.state()["misses"]);
        assert_eq!(player.state()["trek"]["stars"][level - 1], 3);
        assert!(player.items(false).unwrap().len() < 8000);
        press_spot(&mut player, "on");
        assert_eq!(player.state()["trek"]["level"], level + 1);
    }
}

#[test]
fn surprises_and_every_day_can_be_filled() {
    for level in MOLDS + 1..MOLDS + 27 {
        let mut player = at(level);
        play(&mut player, |_| 0.0, false);
        assert_eq!(stars(&player), 3, "{level}: {}", player.state()["mold"]);
    }
    for day in 20_000..20_012 {
        let mut player = at(1);
        player.set_today(day);
        player.key("m").unwrap();
        player.items(false).unwrap();
        press_spot(&mut player, "today");
        play(&mut player, |_| 0.0, false);
        assert_eq!((stars(&player), &player.state()["diary"]["days"]), (3, &json!([[day, 2]])));
    }
}

#[test]
fn close_is_good_and_careless_is_worse() {
    let won = |off: fn(usize) -> f64| (1..=MOLDS).step_by(3).map(|level| { let mut player = at(level); play(&mut player, off, false); stars(&player) }).collect::<Vec<_>>();
    assert!(won(|job| if job % 2 == 0 { 0.035 } else { -0.035 }).iter().all(|s| *s == 2));
    assert!(won(|job| if job % 2 == 0 { 0.08 } else { -0.08 }).iter().all(|s| *s == 1));
}

#[test]
fn far_too_much_is_tipped_out_and_a_bit_can_be_added() {
    let mut player = at(2);
    player.pointer(PointerPhase::Down, 0.5, 0.9).unwrap();
    for _ in 0..1200 { player.frame(1.0 / 60.0).unwrap(); if phase(&player) == "tip" { break; } }
    assert_eq!(phase(&player), "tip", "even when nobody ever lets go");
    player.pointer(PointerPhase::Up, 0.5, 0.9).unwrap();
    play(&mut player, |_| 0.0, false);
    assert_eq!(stars(&player), 2, "poured again, with a star less");
    // Three small pours, one after the other
    let mut player = at(1);
    for _ in 0..3 {
        player.pointer(PointerPhase::Down, 0.5, 0.9).unwrap();
        for _ in 0..90 { player.frame(1.0 / 60.0).unwrap(); }
        player.pointer(PointerPhase::Up, 0.5, 0.9).unwrap();
        for _ in 0..40 { player.frame(1.0 / 60.0).unwrap(); }
    }
    let state = player.state();
    assert_eq!((&state["pours"], &state["slips"]), (&json!(3), &json!(0)));
    assert!(number(&state["level"]) > 0.45, "{}", state["level"]);
    // It reopens as it was, in the middle of a pour
    let saved = player.save();
    assert!(saved.len() < 20_000, "{}", saved.len());
    let mut again = open("goo-mold", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state(), player.state());
    again.frame(0.05).unwrap();
}

#[test]
fn no_press_after_the_last_color_loses_the_win() {
    keeps_its_wins("goo-mold", || play(&mut at(4), |_| 0.0, false));
}
