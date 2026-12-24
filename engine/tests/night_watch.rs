//! Night Watch: whoever remembers what the light showed puts every goo to bed with no slip, one with a small memory does worse
//! as the nights go on, and a goo is never found without being seen.

mod common;
use common::{map_of, open, press_spot};
use fabric_engine_web::{Form, Player};
use serde_json::{Value, json};
use std::collections::{HashMap, HashSet};

const TOLD: [&str; 4] = ["start", "land1", "land2", "end"];

fn at(level: i64, today: i64) -> Player {
    let mut game = open("night-watch", 0, 5).unwrap();
    game.set_calm(true);
    game.set_today(today);
    let mut trek = map_of(level.max(1), 0);
    trek["level"] = json!(level.max(1));
    set(&mut game, json!({ "talk": [], "told": TOLD, "tries": today, "trek": trek }));
    if level > 30 { set(&mut game, json!({ "trek": map_of(level, 0) })); }
    press_spot(&mut game, if level == 0 { "today" } else { "play" });
    game
}
fn set(game: &mut Player, value: Value) {
    game.act(&json!(["set", value])).unwrap();
}
fn state(game: &Player, name: &str) -> Value {
    game.state()[name].clone()
}
fn phase(game: &Player) -> String {
    state(game, "phase").as_str().unwrap().to_string()
}
fn count(value: &Value) -> usize {
    value.as_array().unwrap().len()
}
fn color(hex: &str) -> [u8; 3] {
    [1, 3, 5].map(|i| u8::from_str_radix(&hex[i..i + 2], 16).unwrap())
}

/// Each little goo in sight, by its color, with where it is.
fn in_sight(game: &mut Player) -> Vec<([u8; 3], [f32; 3])> {
    game.items(false).unwrap();
    let taper = color("#ffb347");
    game.scene().unwrap().solids.iter().filter(|s| s.form == Form::Goo && s.at[1] > -0.5).map(|s| ([0, 1, 2].map(|i| (s.color[i] * 255.0).round() as u8), s.at)).filter(|(c, _)| *c != taper).collect()
}
/// The place a goo in sight is at: the one it's nearest to.
fn place(game: &Player, at: [f32; 3]) -> usize {
    let far = |p: &Value| (p["x"].as_f64().unwrap() as f32 + 0.2 - at[0]).hypot(p["z"].as_f64().unwrap() as f32 - 0.3 - at[2]);
    let places = state(game, "places");
    let all = places.as_array().unwrap();
    (0..all.len()).min_by(|a, b| far(&all[*a]).total_cmp(&far(&all[*b]))).unwrap()
}
fn who(game: &Player, folk: &Value) -> [u8; 3] {
    let k = state(game, "order")[state(game, "asked").as_u64().unwrap() as usize].as_u64().unwrap() as usize;
    color(folk[state(game, "goos")[k]["who"].as_u64().unwrap() as usize][1].as_str().unwrap())
}

/// Plays a night, keeping `memory` of the goos in mind, and gives how many slips it took.
fn play(level: i64, today: i64, memory: usize, folk: &Value) -> i64 {
    let mut game = at(level, today);
    let mut luck = (level * 7919 + today * 31 + 17) as usize;
    let mut dice = |below: usize| { luck = luck * 48271 % 2147483647; luck / 128 % below };
    let places = count(&state(&game, "places"));
    // Goes from place to place with the light, and looks who's there
    let mut known: HashMap<[u8; 3], usize> = HashMap::new();
    let mut next = 0;
    for frame in 0..6000 {
        if phase(&game) != "seek" && phase(&game) != "late" && phase(&game) != "moves" { break; }
        if phase(&game) == "seek" && frame % 30 == 0 { press_spot(&mut game, &format!("place{}", next % places)); next += 1; }
        game.frame(0.05).unwrap(); common::moment(&game);
        // (Five looks a second are enough)
        if frame % 4 == 0 { for (goo, at) in in_sight(&mut game) { let p = place(&game, at); known.insert(goo, p); } }
    }
    assert_eq!(known.len(), count(&state(&game, "goos")), "night {level}: not all were seen");
    let mut goos: Vec<_> = known.keys().copied().collect();
    goos.sort();
    while goos.len() > memory { let out = dice(goos.len()); known.remove(&goos.remove(out)); }
    let mut open: HashSet<usize> = HashSet::new();
    let mut tried: HashSet<usize> = HashSet::new();
    for _ in 0..4000 {
        match phase(&game).as_str() {
            "won" => return state(&game, "slips").as_i64().unwrap(),
            "ask" => {
                let asked = who(&game, folk);
                let pick = known.get(&asked).copied().unwrap_or_else(|| {
                    let mut some: Vec<usize> = (0..places).filter(|p| !open.contains(p) && !tried.contains(p) && !known.values().any(|k| k == p)).collect();
                    // (After two slips, the row it's in glows)
                    if state(&game, "hinted") == true {
                        let boxes = state(&game, "boxes");
                        let k = state(&game, "order")[state(&game, "asked").as_u64().unwrap() as usize].as_u64().unwrap() as usize;
                        let y = |p: usize| boxes[p][1].as_f64().unwrap();
                        let right = state(&game, "goos")[k]["at"].as_u64().unwrap() as usize;
                        some.retain(|p| (y(*p) - y(right)).abs() < 0.14);
                    }
                    some[dice(some.len())]
                });
                press_spot(&mut game, &format!("place{pick}"));
                if phase(&game) == "right" { open.insert(pick); tried.clear(); known.remove(&asked); } else { assert!(memory < 9, "night {level}: it wasn't where it was seen"); tried.insert(pick); }
            }
            _ => {}
        }
        game.frame(0.05).unwrap(); common::moment(&game);
    }
    panic!("night {level} never ended");
}
fn folk() -> Value {
    serde_json::from_str::<Value>(&common::read("night-watch", "game.json")).unwrap()["content"]["folk"].clone()
}

#[test]
fn every_goo_can_be_found_from_what_the_light_showed() {
    let folk = folk();
    for level in (1..=30).chain([31, 35, 44, 60]) { assert_eq!(play(level, 3, 9, &folk), 0, "night {level}"); }
    for today in 100..103 { assert_eq!(play(0, today, 9, &folk), 0, "day {today}"); }
}

#[test]
fn a_small_memory_slips_more_as_the_nights_go_on() {
    let folk = folk();
    let slips: Vec<f64> = (0..3).map(|land| (0..40).map(|i| play(land * 10 + i % 10 + 1, i, 3, &folk) as f64).sum::<f64>() / 40.0).collect();
    println!("slips {slips:?}");
    assert!(slips[0] + 0.5 < slips[1] && slips[1] + 0.5 < slips[2], "{slips:?}");
}

#[test]
fn a_goo_the_light_only_passes_is_seen_for_a_second() {
    // Sweeps the light over the whole garden without a stop
    let mut game = at(10, 3);
    let mut seen: HashMap<[u8; 3], u32> = HashMap::new();
    for i in 0..1200 {
        if phase(&game) != "seek" && phase(&game) != "late" { break; }
        if phase(&game) == "seek" && i % 12 == 0 { let n = i / 12 % 2; press_spot(&mut game, &format!("place{}", (i / 24 * 5 + n) % 11)); }
        game.frame(0.05).unwrap(); common::moment(&game);
        for (goo, _) in in_sight(&mut game) { *seen.entry(goo).or_default() += 1; }
    }
    assert_eq!(seen.len(), 5);
    assert!(seen.values().all(|frames| *frames >= 20), "{seen:?}");
}

#[test]
fn no_two_places_share_a_tap_and_no_two_goos_look_alike() {
    for (level, today) in [(10, 1), (20, 2), (30, 3), (30, 4)] {
        let game = at(level, today);
        let boxes = state(&game, "boxes");
        let all: Vec<[f64; 4]> = boxes.as_array().unwrap().iter().map(|b| [0, 1, 2, 3].map(|k| b[k].as_f64().unwrap())).collect();
        for (i, a) in all.iter().enumerate() {
            assert!(a[0] > 0.0 && a[0] + a[2] < 1.0 && a[1] > 0.15 && a[1] + a[3] < 1.45, "night {level}, place {i}: {a:?}");
            for b in &all[..i] { assert!((a[0] - b[0]).abs() > 0.25 || (a[1] - b[1]).abs() > 0.19, "night {level}: {a:?} and {b:?}"); }
        }
    }
    let folk = folk();
    let looks: HashSet<_> = folk.as_array().unwrap().iter().flat_map(|f| [f[0].as_str().unwrap().to_string(), f[1].as_str().unwrap().to_string()]).collect();
    assert_eq!(looks.len(), 2 * count(&folk));
}

#[test]
fn a_slip_takes_nothing_away() {
    let mut game = at(5, 3);
    for i in 0..4000 {
        if phase(&game) == "ask" { break; }
        if phase(&game) == "seek" && i % 30 == 0 { press_spot(&mut game, &format!("place{}", i / 30 % 9)); }
        game.frame(0.05).unwrap(); common::moment(&game);
    }
    let right = |game: &Player| state(game, "goos")[state(game, "order")[state(game, "asked").as_u64().unwrap() as usize].as_u64().unwrap() as usize]["at"].as_u64().unwrap();
    let first = right(&game);
    press_spot(&mut game, &format!("place{first}"));
    for _ in 0..30 { game.frame(0.05).unwrap(); common::moment(&game); }
    let wrong = (0..9).find(|p| *p != first && *p != right(&game)).unwrap();
    press_spot(&mut game, &format!("place{wrong}"));
    press_spot(&mut game, "peek");
    // Everybody peeks out for a moment
    for _ in 0..20 { game.frame(0.05).unwrap(); common::moment(&game); }
    assert_eq!(in_sight(&mut game).len(), 4);
    for _ in 0..60 { game.frame(0.05).unwrap(); common::moment(&game); }
    assert_eq!((phase(&game).as_str(), state(&game, "asked"), state(&game, "slips")), ("ask", json!(1), json!(2)));
}

#[test]
fn todays_night_is_the_same_for_everybody() {
    let night = |tries: i64, today: i64| {
        let mut game = open("night-watch", 0, tries as u64).unwrap();
        game.set_today(today);
        set(&mut game, json!({ "talk": [], "told": TOLD, "tries": tries, "trek": map_of(9, 0) }));
        press_spot(&mut game, "today");
        ["places", "goos", "moves", "order"].map(|name| state(&game, name))
    };
    assert_eq!(night(1, 200), night(8, 200));
    assert_ne!(night(1, 200), night(1, 201));
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("night-watch", || {
        play(2, 3, 99, &folk());
    });
}
