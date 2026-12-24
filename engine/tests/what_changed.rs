//! What Changed?: whoever remembers the room as it was drawn finds every change with no slip, one with a small memory does
//! worse as the rooms go on, and every change is large enough to see on a phone.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Form, Player, Solid};
use serde_json::{Value, json};
use std::collections::BTreeMap;

const TOLD: [&str; 4] = ["start", "land1", "land2", "end"];

fn at(level: i64, today: i64) -> Player {
    let mut game = open("what-changed", 0, 5).unwrap();
    game.set_calm(true);
    game.set_today(today);
    game.act(&json!(["set", { "talk": [], "told": TOLD, "tries": today,
        "trek": { "screen": "map", "page": 0, "level": 1, "reached": level.max(1), "stars": [], "day": 0 } }])).unwrap();
    press_spot(&mut game, if level == 0 { "today" } else { "play" });
    until(&mut game, &["look"]);
    game
}
fn phase(game: &Player) -> String {
    game.state()["phase"].as_str().unwrap().to_string()
}
fn until(game: &mut Player, phases: &[&str]) {
    for _ in 0..1000 {
        // (The eyes are open again once the wait is over)
        if phases.contains(&phase(game).as_str()) && game.state()["wait"].as_f64().unwrap() >= 0.0 { return; }
        game.frame(0.05).unwrap(); common::moment(&game);
    }
    panic!("it never came to {phases:?}");
}

fn solids(game: &mut Player) -> Vec<Solid> {
    game.items(false).unwrap();
    game.scene().unwrap().solids
}
/// Which of the fifteen places a piece of a thing is at.
fn place(solid: &Solid) -> usize {
    let [x, y, z] = solid.at;
    let row = if z > 6.2 { 4 } else if z > 2.0 { 3 } else if y < 2.95 { 2 } else if y > 4.95 || (z < -2.8 && y > 4.3) { 0 } else { 1 };
    row * 3 + if x < -1.25 { 0 } else if x > 1.25 { 2 } else { 1 }
}
fn like(solid: &Solid) -> String {
    format!("{:?} {:.1?} {:.1?} {:.1} {:.1}", solid.form, solid.at, solid.size, solid.roll, solid.tilt)
}
/// What's seen at each place, but for the room itself.
fn seen(game: &mut Player, bare: &[String]) -> BTreeMap<usize, Vec<String>> {
    let mut all: BTreeMap<usize, Vec<Solid>> = BTreeMap::new();
    for solid in solids(game) {
        if !bare.contains(&like(&solid)) { all.entry(place(&solid)).or_default().push(solid); }
    }
    // (A goo moves as it breathes, so what counts is how much it wears)
    all.into_iter().map(|(i, all)| (i, if all.iter().any(|s| s.form == Form::Goo) { vec![format!("a goo and {}", all.len() - 1)] } else { all.iter().map(like).collect() })).collect()
}
fn set(game: &mut Player, value: Value) {
    game.act(&json!(["set", value])).unwrap();
}
fn bare_room(level: i64, today: i64) -> Vec<String> {
    let mut game = at(level, today);
    set(&mut game, json!({ "things": vec![Value::Null; 15] }));
    solids(&mut game).iter().map(like).collect()
}

/// Plays a room, keeping `memory` of its things in mind at each look, and gives how many slips it took.
fn play(level: i64, today: i64, memory: usize) -> i64 {
    let bare = bare_room(level, today);
    let mut game = at(level, today);
    let mut luck = (level * 7919 + today * 31 + 17) as usize;
    let mut dice = |below: usize| { luck = luck * 48271 % 2147483647; luck / 128 % below };
    loop {
        until(&mut game, &["look", "won"]);
        if phase(&game) == "won" { return game.state()["misses"].as_i64().unwrap(); }
        let room = seen(&mut game, &bare);
        let mut kept: Vec<usize> = room.keys().copied().collect();
        let all = memory >= kept.len();
        while kept.len() > memory { let out = dice(kept.len()); kept.remove(out); }
        press_spot(&mut game, "blink");
        let mut tapped = vec![];
        loop {
            until(&mut game, &["find", "look", "won"]);
            if phase(&game) != "find" { break; }
            let now = seen(&mut game, &bare);
            let sure = (0..15).find(|i| !tapped.contains(i) && (all || kept.contains(i)) && now.get(i) != room.get(i));
            let pick = sure.unwrap_or_else(|| {
                assert!(!all, "room {level}: nothing looks different");
                let mut open: Vec<usize> = (0..15).filter(|i| !tapped.contains(i) && !kept.contains(i)).collect();
                // (After two slips, the row it's in glows)
                if game.state()["hinted"] == true {
                    let state = game.state();
                    let left = state["found"].as_array().unwrap().iter().position(|f| f == false).unwrap();
                    let row = state["changes"][left]["at"][0].as_u64().unwrap() as usize / 3;
                    if open.iter().any(|i| i / 3 == row) { open.retain(|i| i / 3 == row); }
                }
                open[dice(open.len())]
            });
            tapped.push(pick);
            press_spot(&mut game, &format!("place{pick}"));
            // (A thing that moved is one change at two places)
            for change in game.state()["changes"].as_array().unwrap().iter().zip(game.state()["found"].as_array().unwrap()).filter(|(_, found)| **found == true).map(|(change, _)| change) {
                tapped.extend(change["at"].as_array().unwrap().iter().map(|i| i.as_i64().unwrap() as usize));
            }
        }
    }
}

#[test]
fn every_change_can_be_found_from_what_is_seen() {
    for level in (1..=30).chain([31, 34, 39, 47, 60]) {
        assert_eq!(play(level, 3, 15), 0, "room {level}");
    }
    for today in 100..104 { assert_eq!(play(0, today, 15), 0, "day {today}"); }
}

#[test]
fn a_small_memory_slips_more_as_the_rooms_go_on() {
    let slips: Vec<f64> = (0..3).map(|land| (0..60).map(|i| play(land * 10 + i % 10 + 1, i, 6) as f64).sum::<f64>() / 60.0).collect();
    println!("slips {slips:?}");
    assert!(slips[0] + 0.5 < slips[1] && slips[1] + 0.5 < slips[2], "{slips:?}");
}

#[test]
fn every_change_is_large_enough_to_see_on_a_phone() {
    let bare = bare_room(1, 3);
    let mut game = at(1, 3);
    let known: Value = serde_json::from_str(&common::read("what-changed", "game.json")).unwrap();
    // How wide or high the pieces are together, beside the width of the view
    let extent = |pieces: &[&Solid]| (0..2).map(|k| {
        let low = pieces.iter().map(|s| s.at[k] - s.size[k] / 2.0).fold(f32::MAX, f32::min);
        pieces.iter().map(|s| s.at[k] + s.size[k] / 2.0).fold(f32::MIN, f32::max) - low
    }).fold(0.0, f32::max) / 8.4;
    for (name, thing) in known["content"]["things"].as_object().unwrap() {
        let spot = match thing[0].as_str().unwrap() { "wall" => 1, "small" => 4, _ => 7 };
        let mut looks = vec![];
        for state in 0..if thing.as_array().unwrap().len() > 2 { 2 } else { 1 } {
            let mut things = vec![Value::Null; 15];
            things[spot] = json!([name, state]);
            set(&mut game, json!({ "things": things }));
            let pieces: Vec<Solid> = solids(&mut game).into_iter().filter(|s| !bare.contains(&like(s))).collect();
            assert!(!pieces.is_empty(), "{name} isn't drawn");
            assert!(pieces.iter().all(|s| place(s) == spot), "{name} reaches into another place");
            assert!(extent(&pieces.iter().collect::<Vec<_>>()) > 0.09, "{name} is too small");
            looks.push(pieces);
        }
        if let [a, b] = &looks[..] {
            let only = |a: &[Solid], b: &[Solid]| { let b: Vec<String> = b.iter().map(like).collect(); let new: Vec<Solid> = a.iter().filter(|s| !b.contains(&like(s))).cloned().collect(); if new.is_empty() { 0.0 } else { extent(&new.iter().collect::<Vec<_>>()) } };
            let far = only(a, b).max(only(b, a));
            assert!(far > 0.07, "{name} changes by only {far}");
        }
    }
}

#[test]
fn a_tap_on_one_place_never_lands_on_another() {
    let mut game = at(5, 3);
    press_spot(&mut game, "blink");
    until(&mut game, &["find"]);
    let places: Vec<[f32; 4]> = game.state()["places"].as_array().unwrap().iter().map(|b| [0, 1, 2, 3].map(|k| b[k].as_f64().unwrap() as f32)).collect();
    for (i, a) in places.iter().enumerate() {
        assert!(a[2] > 0.12 && a[3] > 0.12 && a[0] >= 0.0 && a[0] + a[2] <= 1.0, "place {i}: {a:?}");
        for (k, b) in places.iter().enumerate().skip(i + 1) {
            let (over, down) = ((a[0] + a[2]).min(b[0] + b[2]) - a[0].max(b[0]), (a[1] + a[3]).min(b[1] + b[3]) - a[1].max(b[1]));
            assert!(over < 0.002 || down < 0.002, "places {i} and {k} overlap by {over} and {down}");
        }
    }
}

#[test]
fn a_slip_costs_a_star_and_nothing_else() {
    let mut game = at(10, 3);
    press_spot(&mut game, "blink");
    until(&mut game, &["find"]);
    let before = game.state()["before"].clone();
    let wrong = (0..15).find(|i| !game.state()["changes"][0]["at"].as_array().unwrap().contains(&json!(i))).unwrap();
    for _ in 0..4 { press_spot(&mut game, &format!("place{wrong}")); }
    press_spot(&mut game, "back");
    until(&mut game, &["find"]);
    assert_eq!((&game.state()["misses"], &game.state()["before"], phase(&game).as_str()), (&json!(5), &before, "find"));
    let right = game.state()["changes"][0]["at"][0].clone();
    press_spot(&mut game, &format!("place{right}"));
    until(&mut game, &["look"]);
    assert_eq!(game.state()["round"], 1);
}

#[test]
fn todays_room_is_the_same_for_everybody() {
    let room = |tries: i64, today: i64| {
        let mut game = open("what-changed", 0, tries as u64).unwrap();
        game.set_today(today);
        set(&mut game, json!({ "talk": [], "told": TOLD, "tries": tries, "trek": common::map_of(9, 0) }));
        press_spot(&mut game, "today");
        until(&mut game, &["look"]);
        press_spot(&mut game, "blink");
        until(&mut game, &["find"]);
        (game.state()["before"].clone(), game.state()["changes"].clone())
    };
    assert_eq!(room(1, 200), room(8, 200));
    assert_ne!(room(1, 200), room(1, 201));
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("what-changed", || {
        play(2, 3, 15);
    });
}
