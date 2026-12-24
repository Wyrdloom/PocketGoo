//! Goo Doodle: drawing somebody by hand, waking them up, and living together.

mod common;

use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};
use std::collections::HashSet;

type Flat = (f32, f32);

fn begin() -> Player {
    let mut player = open("goo-doodle", 0, 5).unwrap();
    pass(&mut player, 0.6);
    press_spot(&mut player, "skip");
    player
}

fn pass(player: &mut Player, seconds: f32) {
    for _ in 0..(seconds / 0.02) as usize {
        player.frame(0.02).unwrap();
        player.animate(0.02);
    }
}

/// A finger goes over places on the paper, each from 0 to 1.
fn line(player: &mut Player, points: &[Flat]) {
    let at = |p: &Flat| (0.045 + p.0 * 0.91, 0.135 + p.1 * 0.91);
    let (x, y) = at(&points[0]);
    player.pointer(PointerPhase::Down, x, y).unwrap();
    for two in points.windows(2) {
        for step in 1..=8 {
            let part = step as f32 / 8.0;
            let (x, y) = at(&(two[0].0 + (two[1].0 - two[0].0) * part, two[0].1 + (two[1].1 - two[0].1) * part));
            player.pointer(PointerPhase::Move, x, y).unwrap();
        }
    }
    let (x, y) = at(points.last().unwrap());
    player.pointer(PointerPhase::Up, x, y).unwrap();
}

fn ring(x: f32, y: f32, w: f32, h: f32) -> Vec<Flat> {
    (0..=20).map(|i| { let (sin, cos) = (i as f32 * std::f32::consts::TAU / 20.0).sin_cos(); (x + cos * w, y + sin * h) }).collect()
}

fn count(player: &Player, name: &str) -> usize {
    player.state()[name].as_array().unwrap().len()
}

/// Wakes up what's on the paper, and goes home with them. Gives who it is.
fn wake(player: &mut Player, face: &str) -> Value {
    press_spot(player, "wake");
    if !face.is_empty() {
        assert_eq!(player.state()["ask_face"], true);
        press_spot(player, face);
    }
    assert_eq!(player.state()["screen"], "wake");
    pass(player, 2.2);
    player.items(false).unwrap();
    press_spot(player, "on");
    let state = player.state();
    assert_eq!(state["screen"], "home");
    state["goos"].as_array().unwrap().last().unwrap().clone()
}

/// Draws somebody with a body and maybe legs and wings.
fn draw(player: &mut Player, size: f32, legs: Option<f32>, wings: bool) -> Value {
    press_spot(player, "draw");
    press_spot(player, "fill");
    line(player, &ring(0.5, 0.4, size, size * 0.9));
    press_spot(player, "line");
    if let Some(long) = legs {
        for x in [0.5 - size * 0.5, 0.5 + size * 0.5] {
            line(player, &[(x, 0.4 + size * 0.6), (x, 0.4 + size * 0.75 + long)]);
        }
    }
    if wings {
        press_spot(player, "fill");
        for side in [-1.0, 1.0] {
            line(player, &[(0.5 + side * size * 0.8, 0.36), (0.5 + side * (size + 0.25), 0.22), (0.5 + side * (size + 0.27), 0.38), (0.5 + side * size * 0.8, 0.44)]);
        }
        press_spot(player, "line");
    }
    wake(player, "face_yes")
}

#[test]
fn a_drawing_wakes_up_as_it_was_drawn() {
    let mut player = begin();
    assert_eq!(player.state()["goos"], json!([]));
    let walker = draw(&mut player, 0.16, Some(0.08), false);
    let runner = draw(&mut player, 0.13, Some(0.38), false);
    let flyer = draw(&mut player, 0.15, None, true);
    let hopper = draw(&mut player, 0.12, None, false);
    let giant = draw(&mut player, 0.39, None, false);
    let number = |g: &Value, name: &str| g["look"][name].as_f64().unwrap();
    assert_eq!([&walker, &runner, &flyer, &hopper].map(|g| (g["look"]["legs"].as_i64().unwrap(), g["look"]["wings"].as_i64().unwrap())), [(2, 0), (2, 0), (0, 2), (0, 0)]);
    assert!(number(&runner, "leg") > number(&runner, "h") * 0.36, "long legs run");
    assert!(number(&giant, "w") * number(&giant, "h") > 0.42, "big ones stomp");
    // Each says what it's like when tapped
    player.items(false).unwrap();
    press_spot(&mut player, "goo5");
    assert_eq!(player.state()["picked"], 5);
    // What's shown is each one's own drawing
    for _ in 0..8 {
        player.items(false).unwrap();
    }
    let shapes = player.scene().unwrap().shapes;
    assert_eq!(shapes.len(), 5);
    assert_eq!(shapes.iter().map(|s| s.id).collect::<HashSet<_>>().len(), 5);
    assert!(shapes.iter().all(|s| s.picture.is_some() && s.face.is_some()));
}

#[test]
fn nothing_much_or_nothing_at_all_never_wakes() {
    let mut player = begin();
    press_spot(&mut player, "draw");
    press_spot(&mut player, "wake");
    assert_eq!((&player.state()["screen"], &player.state()["ask_face"]), (&json!("draw"), &json!(false)));
    press_spot(&mut player, "size0");
    line(&mut player, &[(0.5, 0.5), (0.51, 0.51)]);
    press_spot(&mut player, "wake");
    assert_eq!(player.state()["ask_face"], false);
    // Erased again, it's nothing too
    press_spot(&mut player, "size2");
    line(&mut player, &[(0.3, 0.5), (0.7, 0.5)]);
    press_spot(&mut player, "erase");
    for y in [0.44, 0.5, 0.56] {
        line(&mut player, &[(0.1, y), (0.9, y)]);
    }
    press_spot(&mut player, "wake");
    assert_eq!(player.state()["ask_face"], false);
}

#[test]
fn undo_clean_mirror_and_stamps() {
    let mut player = begin();
    press_spot(&mut player, "draw");
    press_spot(&mut player, "color0");
    line(&mut player, &ring(0.3, 0.5, 0.1, 0.1));
    press_spot(&mut player, "mirror");
    line(&mut player, &ring(0.2, 0.3, 0.1, 0.1));
    let lines = player.state()["lines"].clone();
    assert_eq!([&lines[0], &lines[1]].map(|l| l.as_str().unwrap()[..2].to_string()), ["la", "La"]);
    press_spot(&mut player, "clear");
    assert_eq!(count(&player, "lines"), 0);
    press_spot(&mut player, "undo");
    assert_eq!(player.state()["lines"], lines);
    press_spot(&mut player, "undo");
    assert_eq!(count(&player, "lines"), 1);
    press_spot(&mut player, "stamps");
    press_spot(&mut player, "stamp_smile");
    line(&mut player, &[(0.3, 0.5)]);
    assert_eq!(count(&player, "lines"), 2);
    // A living face goes on by itself, and is moved by a finger
    press_spot(&mut player, "stamp_face1");
    assert_eq!(player.state()["face"]["eyes"], "one");
    line(&mut player, &[(0.3, 0.5), (0.4, 0.6)]);
    let face = player.state()["face"].clone();
    assert!((face["x"].as_f64().unwrap() - 0.4).abs() < 0.01 && (face["y"].as_f64().unwrap() - 0.6).abs() < 0.01);
    // With a face on, nobody asks about it
    let goo = wake(&mut player, "");
    assert_eq!(goo["face"]["eyes"], "one");
}

#[test]
fn everything_can_be_drawn_with_keys() {
    let mut player = begin();
    press_spot(&mut player, "draw");
    let hold = |player: &mut Player, key: &str, seconds: f32| {
        player.key(key).unwrap();
        pass(player, seconds);
        player.key_up(key);
    };
    player.key("d").unwrap();
    player.key("Enter").unwrap();
    for (key, long) in [("ArrowRight", 0.5), ("ArrowDown", 0.5), ("ArrowLeft", 0.5), ("ArrowUp", 0.5)] {
        hold(&mut player, key, long);
    }
    player.key("Enter").unwrap();
    assert_eq!(count(&player, "lines"), 1);
    hold(&mut player, "ArrowUp", 0.4);
    assert_eq!(count(&player, "lines"), 1, "a lifted pen draws nothing");
    player.key("u").unwrap();
    assert_eq!(count(&player, "lines"), 0);
    player.key("Escape").unwrap();
    assert_eq!((&player.state()["pen"], &player.state()["screen"]), (&json!(false), &json!("draw")));
    player.key("Escape").unwrap();
    assert_eq!(player.state()["screen"], "home");
}

#[test]
fn homes_open_fill_and_keep_everybody() {
    let mut player = begin();
    let mut opened = vec![1];
    let mut taken = Vec::new();
    while player.state()["opened"] != 4 || count(&player, "goos") < 14 {
        let n = count(&player, "goos");
        draw(&mut player, 0.1 + 0.01 * (n % 9) as f32, (n % 2 == 0).then_some(0.1), n % 3 == 0);
        if player.state()["talk"].as_array().is_some_and(|t| !t.is_empty()) {
            pass(&mut player, 0.5);
            press_spot(&mut player, "skip");
        }
        let open = player.state()["opened"].as_i64().unwrap();
        if opened.last() != Some(&open) {
            opened.push(open);
            taken.push(n + 1);
        }
    }
    assert_eq!((opened, taken), (vec![1, 2, 3, 4], vec![3, 7, 12]));
    // Past ten, they move in next door
    let homes = |player: &Player| (0..4).map(|h| player.state()["goos"].as_array().unwrap().iter().filter(|g| g["home"] == h).count()).collect::<Vec<_>>();
    assert_eq!(homes(&player), [10, 4, 0, 0]);
    let saved = player.save();
    assert!(saved.len() < 20_000, "{}", saved.len());
    let mut again = open("goo-doodle", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state()["goos"], player.state()["goos"]);
    // A minute of living: everybody stays in sight, and some make friends
    press_spot(&mut again, "homes");
    press_spot(&mut again, "go0");
    let first = again.state()["live"].clone();
    for _ in 0..60 {
        pass(&mut again, 1.0);
        again.items(false).unwrap();
        for (id, a) in again.state()["live"].as_object().unwrap() {
            let (x, z) = (a["x"].as_f64().unwrap(), a["z"].as_f64().unwrap());
            assert!((12.0..=32.0).contains(&x) && (9.0..=29.0).contains(&z), "goo {id} went off to {x}, {z}");
        }
    }
    assert_ne!(first, again.state()["live"]);
    assert!(again.state()["goos"].as_array().unwrap().iter().any(|g| g["friend"] != -1), "nobody made a friend");
    // Changing, moving, letting go, and calling back
    press_spot(&mut again, "goo2");
    press_spot(&mut again, "change");
    line(&mut again, &[(0.5, 0.2), (0.5, 0.05)]);
    press_spot(&mut again, "wake");
    pass(&mut again, 2.2);
    press_spot(&mut again, "on");
    let two = again.state()["goos"][1].clone();
    assert_eq!((&two["id"], &two["version"], count(&again, "goos")), (&json!(2), &json!(2), 14));
    pass(&mut again, 0.1);
    press_spot(&mut again, "goo2");
    press_spot(&mut again, "move");
    press_spot(&mut again, "go2");
    assert_eq!(homes(&again), [9, 4, 1, 0]);
    press_spot(&mut again, "goo2");
    press_spot(&mut again, "bye");
    assert_eq!(count(&again, "goos"), 13);
    press_spot(&mut again, "call");
    assert_eq!((count(&again, "goos"), homes(&again)[2]), (14, 1));
}

#[test]
fn a_full_paper_says_so_and_a_full_house_still_saves() {
    let mut player = begin();
    press_spot(&mut player, "draw");
    for i in 0..60 {
        let at = 0.1 + 0.013 * i as f32;
        line(&mut player, &ring(at, 0.5, 0.08, 0.3));
    }
    let letters: usize = player.state()["lines"].as_array().unwrap().iter().map(|l| l.as_str().unwrap().len() + 1).sum();
    assert!((1_000..=1_200).contains(&letters), "{letters}");
    let goo = wake(&mut player, "face_no");
    let goos: Vec<Value> = (0..40).map(|i| { let mut g = goo.clone(); g["id"] = json!(i + 1); g["home"] = json!(i / 10); g }).collect();
    let lines = player.state()["art0"]["1"].clone();
    let art = |home: i32| (0..10).map(|i| ((home * 10 + i + 1).to_string(), lines.clone())).collect::<serde_json::Map<_, _>>();
    player.act(&json!(["set", { "goos": goos, "art0": art(0), "art1": art(1), "art2": art(2), "art3": art(3), "opened": 4, "drawn": 40, "next_id": 41 }])).unwrap();
    pass(&mut player, 0.2);
    let saved = player.save();
    assert!(saved.len() < 64_000, "{} letters with the fullest drawings there can be", saved.len());
    press_spot(&mut player, "draw");
    assert_eq!(player.state()["screen"], "home", "there's no room for one more");
    let mut again = open("goo-doodle", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
}

#[test]
#[ignore = "It only prints times"]
fn how_long_a_frame_takes() {
    let mut player = begin();
    for n in 0..9 {
        draw(&mut player, 0.1 + 0.01 * n as f32, Some(0.1), n % 3 == 0);
        if player.state()["talk"].as_array().is_some_and(|t| !t.is_empty()) {
            pass(&mut player, 0.5);
            press_spot(&mut player, "skip");
        }
    }
    pass(&mut player, 1.0);
    for _ in 0..12 {
        player.items(false).unwrap();
    }
    let time = |what: &str, f: &mut dyn FnMut()| {
        let all: Vec<_> = (0..200).map(|_| { let t = std::time::Instant::now(); f(); t.elapsed() }).collect();
        println!("{what} {:?}", all.iter().min().unwrap());
    };
    time("draw", &mut || { player.items(false).unwrap(); player.scene(); });
    time("frame", &mut || { player.frame(0.016).unwrap(); });
}
