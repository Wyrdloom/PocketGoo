//! Goo Aquarium: everybody can be raised, every favorite and friend found, and nothing goes wrong while nobody plays.

mod common;

use common::*;
use fabric_engine_web::Player;
use serde_json::{Value, json};

fn pass(player: &mut Player, seconds: f32) {
    for _ in 0..(seconds / 0.05).round() as usize {
        player.frame(0.05).unwrap();
    }
}

fn begin() -> Player {
    let mut player = open("goo-aquarium", 0, 5).unwrap();
    pass(&mut player, 0.7);
    press_spot(&mut player, "skip");
    player
}

fn see(player: &mut Player) {
    player.items(false).unwrap();
}

fn tap(player: &mut Player, id: &str) {
    see(player);
    press_spot(player, id);
}

fn goos(player: &Player) -> Vec<Value> {
    player.state()["goos"].as_array().unwrap().clone()
}

fn kinds() -> Vec<Value> {
    serde_json::from_str::<Value>(&read("goo-aquarium", "game.json")).unwrap()["content"]["kinds"].as_array().unwrap().clone()
}

fn friends(state: &Value) -> usize {
    state["pals"].as_object().unwrap().values().filter(|n| n.as_i64().unwrap() >= 3).count()
}

/// How many of the book's stars somebody has.
fn stars(state: &Value) -> usize {
    let goos = state["goos"].as_array().unwrap();
    let has_friend = |kind: &Value| state["pals"].as_object().unwrap().iter().any(|(key, n)| n.as_i64().unwrap() >= 3 && key.split('-').any(|k| *k == kind.to_string()));
    goos.iter().map(|g| usize::from(g["grow"].as_f64().unwrap() >= 1.0) + usize::from(g["habit"] == true) + usize::from(has_friend(&g["kind"]))).sum()
}

/// Somebody who feeds, taps bubbles, and buys whatever they can, for a while. Gives how many minutes it took to find it all.
fn care(player: &mut Player, minutes: usize) -> Option<usize> {
    let kinds = kinds();
    for minute in 0..minutes {
        for part in 0..12 {
            pass(player, 5.0);
            see(player);
            if player.state()["talk"].as_array().is_some_and(|t| !t.is_empty()) {
                tap(player, "skip");
                see(player);
            }
            let bubbles: Vec<String> = player.spots().iter().filter(|s| s.id.starts_with("bubble")).map(|s| s.id.clone()).collect();
            for id in bubbles {
                see(player);
                if player.spots().iter().any(|s| s.id == id) {
                    // (A goo in front of it, or a button, may take the tap)
                    let at = player.spots().iter().find(|s| s.id == id).unwrap().middle();
                    press(player, at.0, at.1);
                }
            }
            player.key("Escape").unwrap();
            see(player);
            if part % 3 == 0 {
                tap(player, "feed");
            }
        }
        let state = player.state();
        if stars(&state) == 36 {
            return Some(minute + 1);
        }
        let coins = state["coins"].as_i64().unwrap();
        let mine = goos(player);
        // A favorite for whoever is here comes before the next egg
        let missing = mine.iter().map(|g| kinds[g["kind"].as_i64().unwrap() as usize]["likes"].as_str().unwrap()).find(|likes| !state["decor"].as_array().unwrap().iter().any(|d| d[0] == *likes));
        if let Some(likes) = missing {
            tap(player, "decorate");
            tap(player, &format!("buy_{likes}"));
            tap(player, "done");
        } else if let Some(next) = (0..12).find(|k| !mine.iter().any(|g| g["kind"] == *k)) && coins >= kinds[next]["price"].as_i64().unwrap() {
            tap(player, "goos");
            tap(player, &format!("kind{next}"));
        }
    }
    None
}

#[test]
fn everything_can_be_found_and_is_kept() {
    let mut player = begin();
    let took = care(&mut player, 150);
    let state = player.state();
    println!("found it all in {took:?} minutes, with {} coins left and {} friendships", state["coins"], friends(&state));
    assert!(took.is_some(), "only {} of 36 stars, goal {}, {:?}", stars(&state), state["goal"], goos(&player).iter().map(|g| (g["name"].clone(), g["grow"].clone(), g["habit"].clone())).collect::<Vec<_>>());
    pass(&mut player, 3.0);
    assert_eq!(player.state()["goal"], serde_json::from_str::<Value>(&read("goo-aquarium", "game.json")).unwrap()["content"]["goals"].as_array().unwrap().len(), "every goal is met on the way");
    // It reopens as it was, and is small
    let saved = player.save();
    assert!(saved.len() < 30_000, "{}", saved.len());
    let mut again = open("goo-aquarium", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state(), player.state());
    pass(&mut again, 2.0);
    see(&mut again);
    assert_eq!(stars(&again.state()), 36);
}

#[test]
fn nobody_is_worse_off_after_a_long_time_away() {
    const NOW: i64 = 1_800_000_000;
    let mut player = begin();
    player.set_clock(NOW);
    care(&mut player, 6);
    let before = player.state();
    for (hours, most) in [(2.0, 24.0), (24.0 * 30.0, 24.0)] {
        let mut saved: Value = serde_json::from_str(&player.save()).unwrap();
        let seen = saved["state"]["last_seen"].as_f64().unwrap();
        saved["state"]["last_seen"] = json!(seen - hours * 3600.0);
        let mut later = open("goo-aquarium", 0, 5).unwrap();
        later.set_clock(NOW);
        assert!(later.restore(&saved.to_string()).unwrap());
        pass(&mut later, 0.1);
        let state = later.state();
        assert!(!state["away"].is_null());
        let coins = state["away"]["coins"].as_i64().unwrap();
        assert!(coins > 0 && coins as f64 <= (60.0 + 45.0 * 12.0) * most, "{coins}");
        for (was, is) in before["goos"].as_array().unwrap().iter().zip(state["goos"].as_array().unwrap()) {
            assert!(is["grow"].as_f64().unwrap() >= was["grow"].as_f64().unwrap());
            assert_eq!((&was["name"], &was["habit"]), (&is["name"], &is["habit"]));
        }
        assert_eq!((&state["pals"], &state["decor"]), (&before["pals"], &before["decor"]));
        tap(&mut later, "take");
        assert_eq!(later.state()["coins"].as_i64().unwrap(), before["coins"].as_i64().unwrap() + coins);
    }
}

#[test]
fn a_hungry_tank_only_waits() {
    // Half an hour without a bite, a tap, or anything to look at
    let mut player = begin();
    pass(&mut player, 1800.0);
    let goo = &goos(&player)[0];
    assert_eq!((goo["egg"].as_f64().unwrap() <= 0.0, goo["grow"].as_f64().unwrap()), (true, 1.0));
    see(&mut player);
    tap(&mut player, "goo0");
    assert_eq!(player.state()["picked"], 0);
    // Everybody stays inside the glass the whole time
    care(&mut player, 8);
    for _ in 0..200 {
        pass(&mut player, 0.5);
        for g in goos(&player) {
            let at = |name: &str| g[name].as_f64().unwrap();
            assert!(at("x").abs() < 4.0 && (-0.5..7.2).contains(&at("y")) && at("z").abs() < 1.9, "{g}");
        }
    }
}

#[test]
fn decorating_by_finger_and_by_key() {
    let mut player = begin();
    tap(&mut player, "decorate");
    tap(&mut player, "buy_chest");
    let decor = |player: &Player| player.state()["decor"].clone();
    assert_eq!((decor(&player)[0][0].as_str(), player.state()["coins"].as_i64()), (Some("chest"), Some(20)), "the first ones are a gift");
    tap(&mut player, "turn");
    assert_eq!(decor(&player)[0][3], 30);
    // By key: right and nearer
    let before = decor(&player)[0].clone();
    player.key("s").unwrap();
    player.key_up("s");
    assert!(decor(&player)[0][1].as_f64().unwrap() > before[1].as_f64().unwrap() || before[1].as_f64().unwrap() > 3.0);
    // By finger, from wherever it is
    player.act(&json!(["set", { "decor": [["chest", 0.0, 0.0, 0]], "moving": -1 }])).unwrap();
    see(&mut player);
    player.act(&json!(["pull", 0.5, 0.74, 0.8, 0.74])).unwrap();
    assert!(decor(&player)[0][1].as_f64().unwrap() > 1.0, "{}", decor(&player));
    tap(&mut player, "store");
    assert_eq!(decor(&player), json!([]));
    tap(&mut player, "buy_chest");
    assert_eq!(player.state()["coins"], 20, "what was put away is still there");
    // Too dear is only said so
    tap(&mut player, "buy_castle");
    assert_eq!((decor(&player).as_array().unwrap().len(), player.state()["coins"].as_i64()), (1, Some(20)));
}

/// Visitors dive in once somebody has hatched, new ones first, and nothing is lost when one swims by.
#[test]
fn eight_visitors_can_be_met_and_none_are_missed_for_good() {
    let mut player = begin();
    player.act(&json!(["set", { "talk": [], "told": ["start"] }])).unwrap();
    let visitor = |player: &Player| player.state()["visitor"].clone();
    let next = |player: &mut Player| {
        for _ in 0..80 {
            pass(player, 1.0);
            if !visitor(player).is_null() { return; }
        }
        panic!("nobody came");
    };
    next(&mut player);
    // One who isn't tapped swims on, and comes another time
    let coins = player.state()["coins"].as_i64().unwrap();
    pass(&mut player, 18.0);
    assert!(player.state()["met"].as_array().unwrap().is_empty() && player.state()["coins"].as_i64().unwrap() >= coins);
    for n in 1..=8 {
        next(&mut player);
        pass(&mut player, 4.0);
        tap(&mut player, "visitor");
        assert_eq!(player.state()["met"].as_array().unwrap().len(), n);
        assert!(!player.spots().iter().any(|s| s.id == "visitor"), "gives a gift only once a visit");
        pass(&mut player, 14.0);
    }
    // A tank kept from before there were visitors opens, and they come
    let mut saved: Value = serde_json::from_str(&player.save()).unwrap();
    for new in ["visitor", "visit_in", "met"] {
        saved["state"].as_object_mut().unwrap().remove(new);
    }
    let mut older = open("goo-aquarium", 0, 5).unwrap();
    assert!(older.restore(&saved.to_string()).unwrap());
    next(&mut older);
}
