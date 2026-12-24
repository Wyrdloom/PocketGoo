//! Goo Lab: everybody can be found, by reasons the lamp and the visitors give, and nothing found is ever lost.

mod common;

use common::*;
use fabric_engine_web::Player;
use serde_json::Value;
use std::collections::{HashMap, HashSet};

const GAME: &str = "goo-lab";

fn pass(player: &mut Player, seconds: f32) {
    for _ in 0..(seconds / 0.05).ceil() as usize {
        player.frame(0.05).unwrap();
    }
}

/// Lets somebody say what they have to.
fn hush(player: &mut Player) {
    while player.spots().iter().any(|s| s.id == "skip") {
        press_spot(player, "skip");
    }
}

fn begin() -> Player {
    let mut player = open(GAME, 0, 5).unwrap();
    hush(&mut player);
    player
}

fn found(player: &Player) -> Vec<String> {
    player.state()["found"].as_array().unwrap().iter().map(|id| id.as_str().unwrap().to_string()).collect()
}

fn goos() -> Vec<Value> {
    let data: Value = serde_json::from_str(&read(GAME, "game.json")).unwrap();
    data["content"]["goos"].as_array().unwrap().clone()
}

/// Taps a goo on the page of the shelves that's open.
fn tap(player: &mut Player, id: &str) {
    let at = player.state()["view"].as_array().unwrap().iter().position(|g| g["id"] == id).unwrap_or_else(|| panic!("{id} isn't on the page"));
    press_spot(player, &format!("goo{at}"));
}

/// Turns the pages until somebody is on one.
fn look_for(player: &mut Player, id: &str) {
    player.key("1").unwrap();
    for _ in 0..20 {
        if player.state()["view"].as_array().unwrap().iter().any(|g| g["id"] == id) {
            return;
        }
        player.key("e").unwrap();
    }
    panic!("{id} isn't on any page");
}

fn mix(player: &mut Player, a: &str, b: &str) {
    for id in [a, b] {
        look_for(player, id);
        tap(player, id);
    }
    pass(player, 1.6);
}

#[test]
fn every_goo_is_somebody_of_its_own() {
    let goos = goos();
    assert!(goos.len() >= 120);
    let ids: HashSet<&str> = goos.iter().map(|g| g["id"].as_str().unwrap()).collect();
    assert_eq!(ids.len(), goos.len());
    let (mut looks, mut pairs, mut lines) = (HashSet::new(), HashMap::new(), HashSet::new());
    for g in &goos {
        let look = ["color", "marks", "mark", "wears", "mood", "eyes", "glow", "w", "h", "top", "tint"].map(|part| g[part].to_string()).join(" ");
        assert!(looks.insert(look), "{} looks like another", g["name"]);
        assert!(lines.insert(g["says"].as_str().unwrap()), "{} says what another does", g["name"]);
        let from = g["from"].as_array().unwrap();
        assert!(from.is_empty() || !g["wish"].as_str().unwrap().is_empty());
        for pair in from {
            let pair = pair.as_str().unwrap();
            let (a, b) = pair.split_once('+').unwrap();
            assert!(a <= b && ids.contains(a) && ids.contains(b), "{pair}");
            assert!(pairs.insert(pair, &g["id"]).is_none(), "{pair} makes two");
            // (A wish never says straight out who it's for)
            let words = g["wish"].as_str().unwrap().to_lowercase();
            assert!(!words.split(|c: char| !c.is_alphabetic()).any(|w| w == g["name"].as_str().unwrap().to_lowercase()), "the wish for {} names it", g["name"]);
        }
    }
}

#[test]
fn the_lamp_leads_to_everybody_and_all_is_kept() {
    let mut player = begin();
    let all = goos().len();
    for n in 5..=all {
        let before = found(&player);
        // (The lamp points out one, and then the other, and opens the page they're on)
        let mut wished = String::new();
        for i in 0..2 {
            press_spot(&mut player, "lamp");
            let state = player.state();
            wished = state["want"]["id"].as_str().unwrap().to_string();
            let lit = state["lit"][i].as_str().unwrap().to_string();
            tap(&mut player, &lit);
        }
        pass(&mut player, 1.3);
        let now = found(&player);
        assert_eq!(now.len(), n, "after {before:?}");
        assert_eq!(now.last(), Some(&wished));
        player.items(false).unwrap();
        hush(&mut player);
        if n == 100 {
            let mut again = open(GAME, 0, 5).unwrap();
            assert!(again.restore(&player.save()).unwrap());
            assert_eq!(again.state(), player.state());
            player = again;
        }
    }
    let state = player.state();
    assert!(state["want"].is_null());
    assert_eq!(state["stars"].as_array().unwrap().len(), all);
    assert!(state["told"].as_array().unwrap().iter().any(|part| part == "all"));
    assert!(player.save().len() < 60_000);
    // (Mixing goes on, and changes nothing)
    pass(&mut player, 3.0);
    mix(&mut player, "fire", "water");
    assert_eq!((found(&player).len(), &player.state()["came"]["id"]), (all, &Value::from("steam")));
}

#[test]
fn whoever_doesnt_belong_together_costs_nothing() {
    let mut player = begin();
    mix(&mut player, "fire", "wind");
    let state = player.state();
    assert_eq!(found(&player).len(), 4);
    // The first one waits for somebody else, the two are remembered, and it says something
    assert_eq!((&state["on"][0]["id"], state["on"][1].is_null()), (&Value::from("fire"), true));
    assert_eq!(state["tried"], serde_json::json!(["fire+wind"]));
    assert!(!state["note"].as_str().unwrap().is_empty());
    let wind = state["view"].as_array().unwrap().iter().position(|g| g["id"] == "wind").unwrap();
    assert_eq!(state["dull"][wind], true);
    // Two of the same
    tap(&mut player, "fire");
    pass(&mut player, 1.3);
    assert!(found(&player).contains(&"sun".to_string()));
    // A press meanwhile can't mix it up
    hush(&mut player);
    tap(&mut player, "water");
    tap(&mut player, "water");
    tap(&mut player, "fire");
    pass(&mut player, 1.3);
    assert!(found(&player).contains(&"pond".to_string()));
}

/// Somebody who thinks of nothing and tries any two finds some, but far fewer than somebody who listens.
#[test]
fn thinking_beats_guessing() {
    let mut player = begin();
    let goos = goos();
    let mut luck = 7usize;
    for _ in 0..100 {
        let ids = found(&player);
        let mut one = || { luck = (luck * 48271) % 2147483647; ids[luck / 128 % ids.len()].clone() };
        let (a, b) = (one(), one());
        mix(&mut player, &a, &b);
        hush(&mut player);
    }
    let guessed = found(&player).len();
    assert!((8..50).contains(&guessed), "{guessed} of {}", goos.len());
}

#[test]
fn a_visitor_can_be_asked_for_another_wish() {
    let mut player = begin();
    let mut wishes = HashSet::new();
    for _ in 0..12 {
        let before = player.state()["want"]["id"].clone();
        press_spot(&mut player, "wish");
        assert_ne!(player.state()["want"]["id"], before);
        wishes.insert(player.state()["want"]["id"].to_string());
    }
    assert!(wishes.len() > 2);
}
