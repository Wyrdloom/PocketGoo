//! Goo Split: every room can be done in as many moves as it says, dead ends are always said and undone, and going about at
//! random doesn't get anyone out.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::json;

const BY_HAND: usize = 40;
const MADE: usize = 160;

fn enter(game: &mut Player, room: usize) {
    let page = (room.min(BY_HAND) - 1) / 10;
    game.act(&json!(["set", { "talk": [], "told": ["l1", "l11", "l21", "l31", "end"], "trek": { "screen": "map", "page": page, "level": 1, "reached": room, "stars": vec![1; room - 1], "day": 0 } }])).unwrap();
    let spot = if room > BY_HAND { "play".into() } else { format!("stop{room}") };
    game.act(&json!(["spot", spot])).unwrap();
}

fn room(number: usize) -> Player {
    let mut game = open("goo-split", 0, 1).unwrap();
    enter(&mut game, number);
    game
}

/// Waits until the game knows whether there's a way out from here, and gives how many steps that is and how long it took.
fn left(game: &mut Player, place: &str) -> (i64, usize) {
    for i in 0..4000 {
        let state = game.state();
        let left = state["left"].as_i64().unwrap();
        if left != -2 || state["phase"] == "won" { return (left, i); }
        game.frame(0.016).unwrap(); common::moment(&game);
    }
    panic!("nobody knows whether there's a way out {place}");
}

/// Does what the hints say until it's out, and gives the moves that took.
fn follow_hints(game: &mut Player, place: &str) -> i64 {
    for _ in 0..80 {
        if left(game, place).0 == -2 || game.state()["phase"] == "won" { break; }
        game.act(&json!(["spot", "hint"])).unwrap_or_else(|e| panic!("{place}: {e}"));
        assert!(!game.state()["tip"].is_null(), "there's no hint {place}, from {}", game.state()["at"]);
        game.act(&json!(["spot", "hint"])).unwrap_or_else(|e| panic!("{place}: {e}"));
        for _ in 0..400 {
            if game.state()["film"].as_array().unwrap().is_empty() { break; }
            game.frame(0.05).unwrap(); common::moment(&game);
        }
        game.frame(0.016).unwrap(); common::moment(&game);
    }
    assert_eq!(game.state()["phase"], "won", "the hints don't lead out {place}");
    game.state()["moves"].as_i64().unwrap()
}

/// One thing somebody who doesn't think would do.
fn anything(game: &mut Player, random: &mut Random) {
    let state = game.state();
    let goos = state["now"]["goos"].as_array().unwrap();
    let size = goos.iter().find(|g| g["id"] == state["pick"]).map_or(1, |g| g["size"].as_i64().unwrap());
    let key = match random.below(10) {
        0..=2 => "ArrowRight",
        3..=5 => "ArrowLeft",
        6 => "ArrowUp",
        7 | 8 => "n",
        _ if size > 1 && goos.len() < 3 => "c",
        _ => "n",
    };
    game.key(key).unwrap();
    if game.state()["phase"] == "cut" { game.key(&(1 + random.below(size as usize - 1)).to_string()).unwrap(); }
}

#[test]
fn every_room_can_be_done_in_as_many_moves_as_it_says() {
    let took = many(BY_HAND + MADE, |i| {
        let mut game = room(i + 1);
        let plan = game.state()["plan"].clone();
        let par = plan["par"].as_i64().unwrap();
        // (The made ones are all looked at, and some of them played)
        if i >= BY_HAND && i as u64 % one_in(4) != 0 { return (par, par); }
        let moves = follow_hints(&mut game, &format!("of room {}, {}", i + 1, plan["name"]));
        let state = game.state();
        assert_eq!(state["trek"]["stars"][i], 3, "room {} in {moves} moves, for a par of {par}", i + 1);
        (moves, par)
    });
    for (i, (moves, par)) in took.iter().enumerate() {
        assert!(moves <= &(par + 1), "the hints take {moves} moves in room {}, and its par is {par}", i + 1);
        // Only the first rooms of an idea may be done at once
        assert!(*par >= 3 || [0, 30].contains(&i), "room {} is too easy, with {par} moves", i + 1);
    }
    let mean = |from: usize, to: usize| took[from..to].iter().map(|t| t.1).sum::<i64>() as f64 / (to - from) as f64;
    println!("moves a room: {:.1} in the first five, {:.1} by hand, {:.1} later", mean(0, 5), mean(0, 40), mean(40, 200));
    assert!(mean(40, 200) > mean(0, 40) && mean(0, 40) > mean(0, 5));
}

#[test]
fn a_dead_end_is_always_said_and_undo_leads_out_of_it() {
    let waits = many(40, |i| {
        let number = 1 + i * 5;
        let place = format!("in room {number}");
        let mut game = room(number);
        let mut random = Random::new(number as u64);
        let (mut longest, mut dead) = (0, 0);
        for _ in 0..25 {
            anything(&mut game, &mut random);
            let (steps, wait) = left(&mut game, &place);
            longest = longest.max(wait);
            if game.state()["phase"] == "won" { return (longest, dead); }
            if steps == -1 {
                dead += 1;
                assert!(serde_json::to_string(&game.status().unwrap()).unwrap().contains("No way out"), "a dead end isn't said {place}");
                while left(&mut game, &place).0 == -1 { game.act(&json!(["spot", "undo"])).unwrap(); }
            }
        }
        // (And from wherever that led, there's a way)
        left(&mut game, &place);
        follow_hints(&mut game, &place);
        (longest, dead)
    });
    let dead: i32 = waits.iter().map(|w| w.1).sum();
    let longest = waits.iter().map(|w| w.0).max().unwrap();
    println!("{dead} dead ends, and {longest} frames at most until one was known");
    assert!(dead > 15, "only {dead} dead ends came up");
    assert!(longest < 900, "it took {longest} frames to know");
}

#[test]
fn going_about_at_random_seldom_gets_out() {
    let out = many(80, |i| {
        let mut game = room(2 + i);
        let mut random = Random::new(i as u64 * 7 + 1);
        for _ in 0..40 {
            anything(&mut game, &mut random);
            game.act(&json!(["set", { "left": 0 }])).ok();
            for _ in 0..3 { game.frame(0.05).unwrap(); common::moment(&game); }
            if game.state()["phase"] == "won" { return true; }
        }
        false
    });
    let out = out.iter().filter(|out| **out).count();
    println!("{out} of 80 rooms done at random");
    assert!(out <= 8, "{out} of 80 rooms were done without thinking");
}

#[test]
fn a_swipe_cuts_where_it_goes_and_a_drag_sends() {
    let mut game = room(3);
    let place = |game: &Player, x: f64, y: f64| {
        let (state, high) = (game.state(), f64::from(game.height()));
        let rows = state["plan"]["rows"].as_array().unwrap();
        let (wide, tall) = (state["cam_wide"].as_f64().unwrap(), rows.len() as f64);
        let middle = 0.13 + (high - 0.31) / 2.0;
        [0.5 + (x - state["cam_x"].as_f64().unwrap()) / wide, middle + (y - tall + state["cam_y"].as_f64().unwrap()) * 0.9701425 / wide].map(|n| n as f32)
    };
    let sizes = |game: &Player| game.state()["now"]["goos"].as_array().unwrap().iter().map(|g| (g["x"].as_i64().unwrap(), g["size"].as_i64().unwrap())).collect::<Vec<_>>();
    let swipe = |game: &mut Player, from: [f32; 2], to: [f32; 2]| {
        game.pointer(PointerPhase::Down, from[0], from[1]).unwrap();
        for i in 1..=6 { let part = i as f32 / 6.0; game.pointer(PointerPhase::Move, from[0] + (to[0] - from[0]) * part, from[1] + (to[1] - from[1]) * part).unwrap(); }
        game.pointer(PointerPhase::Up, to[0], to[1]).unwrap();
        for _ in 0..40 { game.frame(0.05).unwrap(); common::moment(&game); }
    };
    assert_eq!(sizes(&game), [(3, 3)]);
    for (x, parts) in [(3.27, [(3, 1), (4, 2)]), (3.73, [(3, 2), (4, 1)])] {
        let (from, to) = (place(&game, x, 1.9), place(&game, x, 4.4));
        swipe(&mut game, from, to);
        assert_eq!(sizes(&game), parts, "a swipe at {x}");
        game.act(&json!(["spot", "undo"])).unwrap();
        assert_eq!(sizes(&game), [(3, 3)]);
    }
    // Dragging the goo itself sends it, and a press sends the chosen one
    let (from, to) = (place(&game, 3.5, 3.5), place(&game, 6.5, 3.5));
    swipe(&mut game, from, to);
    assert_eq!(sizes(&game), [(6, 3)]);
    let at = place(&game, 1.5, 3.5);
    swipe(&mut game, at, at);
    assert_eq!(sizes(&game), [(1, 3)]);
    assert_eq!(game.state()["moves"], 1, "one goo that walks on makes one move");
}

#[test]
fn undo_has_no_limit_and_a_saved_room_goes_on() {
    let mut game = room(10);
    let first = game.state()["at"].clone();
    for i in 0..700 { game.key(if i % 2 == 0 { "ArrowRight" } else { "ArrowLeft" }).unwrap(); }
    assert_eq!(game.state()["past"].as_array().unwrap().len(), 700);
    let saved = game.save();
    let mut again = open("goo-split", 0, 1).unwrap();
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state()["at"], game.state()["at"]);
    for _ in 0..700 { again.key("u").unwrap(); }
    assert_eq!((again.state()["at"].clone(), again.state()["moves"].clone()), (first, json!(0)));
    let par = again.state()["plan"]["par"].as_i64().unwrap();
    assert!(follow_hints(&mut again, "of a saved room") <= par + 1);
    // What was done stays done, and the map goes on with the next one
    again.act(&json!(["spot", "map"])).unwrap();
    assert_eq!(again.state()["trek"]["stars"].as_array().unwrap().len(), 10);
    again.act(&json!(["spot", "play"])).unwrap();
    assert_eq!(again.state()["trek"]["level"], 11);
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-split", || {
        follow_hints(&mut room(2), "of room 2");
    });
}

#[test]
fn the_view_comes_closer_and_keeps_the_goo_in_sight() {
    let look = |game: &mut Player| {
        for _ in 0..160 { game.frame(0.03).unwrap(); common::moment(game); }
        let state = game.state();
        let number = |key: &str| state[key].as_f64().unwrap();
        let (wide, down) = (number("cam_wide"), number("cam_wide") * (f64::from(game.height()) - 0.31));
        let tall = state["plan"]["rows"].as_array().unwrap().len() as f64;
        let goo = state["now"]["goos"].as_array().unwrap().iter().find(|goo| goo["id"] == state["pick"]).unwrap().clone();
        let (x, y) = (goo["x"].as_f64().unwrap() + 0.5, tall - goo["y"].as_f64().unwrap() - 0.5);
        assert!((x - number("cam_x")).abs() < wide / 2.0 - 0.4 && (y - number("cam_y")).abs() < down / 2.0 - 0.4, "the goo is out of sight: {x} {y} in {wide} by {down} around {} {}", number("cam_x"), number("cam_y"));
        wide
    };
    for number in [10, 20, 30, 38, 40] {
        let mut game = room(number);
        let whole = game.state()["cam_wide"].as_f64().unwrap();
        let near = look(&mut game);
        assert!(near < whole - 1.0 && near < 13.0, "room {number} is still seen from {near} of {whole}");
        for key in ["ArrowRight", "ArrowRight", "ArrowRight", "ArrowLeft", "n", "ArrowRight"] { game.key(key).unwrap(); look(&mut game); }
        game.act(&json!(["spot", "view"])).unwrap();
        assert!(look(&mut game) > whole - 0.1, "room {number} doesn't show whole");
    }
}
