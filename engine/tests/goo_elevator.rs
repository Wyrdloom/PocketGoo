//! Goo Elevator: somebody who minds the wishes and who has waited longest does every day well, sending the lift anywhere has
//! far more goos on the stairs, a day always ends, and what was won is kept.

mod common;
use common::{keeps_its_wins, moment, open, press_spot};
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

fn at_day(n: i64) -> Player {
    let mut game = open("goo-elevator", 0, 5).unwrap();
    let told: Vec<String> = std::iter::once("start".into()).chain(["end".into()]).chain((2..=15).map(|n| format!("day{n}"))).collect();
    game.act(&json!(["set", { "talk": [], "told": told, "trek": common::map_of(n, 0) }])).unwrap();
    press_spot(&mut game, "play");
    game
}
fn num(v: &Value) -> f64 { v.as_f64().unwrap() }
fn int(v: &Value) -> i64 { v.as_i64().unwrap() }
fn floors(state: &Value) -> i64 { state["house"]["floors"].as_array().unwrap().len() as i64 }
/// Taps a floor, on the side of a lift.
fn tap(game: &mut Player, lift: usize, floor: i64) {
    let y = 0.8 - ((floor as f64 + 0.5) * 13.4 / floors(&game.state()) as f64 - 7.35) * 0.982 / 10.9;
    let x = if lift == 0 { 0.39 } else { 0.61 };
    game.pointer(PointerPhase::Down, x, y as f32).unwrap();
    game.pointer(PointerPhase::Up, x, y as f32).unwrap();
}
/// Where a lift should go next, for somebody who looks at who's aboard and who's waiting.
fn next(state: &Value, lift: usize) -> Option<i64> {
    let goos = state["goos"].as_array().unwrap();
    let at = int(&state["lifts"][lift]["at"]);
    let aboard: Vec<_> = goos.iter().filter(|g| g["at"] == "ride" && int(&g["lift"]) == lift as i64).collect();
    let taken: Vec<i64> = state["lifts"].as_array().unwrap().iter().enumerate().filter(|(i, _)| *i != lift).flat_map(|(_, l)| l["to"].as_array().unwrap().iter().map(int).collect::<Vec<_>>()).collect();
    let wants = |g: &Value, wish: &str| g["wish"] == wish && g["had"] == false;
    if let Some(sleepy) = aboard.iter().find(|g| wants(g, "quiet") && int(&g["stops"]) == 0) { return Some(int(&sleepy["to"])); }
    let garden = int(&state["house"]["garden"]);
    let mut best = (f64::MIN, None);
    let mut think = |floor: i64, worth: f64| { let worth = worth - (floor - at).abs() as f64 * 0.32; if floor != at && worth > best.0 { best = (worth, Some(floor)); } };
    for g in &aboard {
        let friend = goos.iter().find(|f| int(&f["id"]) == int(&g["pal"]) && f["at"] == "wait");
        if wants(g, "garden") { think(garden, 1.6); }
        else if let (true, Some(friend)) = (wants(g, "pal") && aboard.len() < 4, friend) { think(int(&friend["from"]), 3.0); }
        else { think(int(&g["to"]), 1.5 + aboard.iter().filter(|o| o["to"] == g["to"]).count() as f64 * 0.3); }
    }
    if aboard.len() < 4 {
        for g in goos.iter().filter(|g| g["at"] == "wait" && !taken.contains(&int(&g["from"]))) {
            let tired = 1.0 - num(&g["left"]) / num(&state["plan"][3]);
            // (A heart whose friend is in the other lift can wait for that one)
            if g["had"] == false && goos.iter().any(|f| int(&f["id"]) == int(&g["pal"]) && f["at"] == "ride" && int(&f["lift"]) != lift as i64) && tired < 0.7 { continue; }
            // (Somebody sleepy is best fetched when nobody else is aboard)
            think(int(&g["from"]), 1.0 + tired * 3.0 - if g["wish"] == "quiet" && !aboard.is_empty() { 1.0 } else { 0.0 });
        }
    }
    best.1
}
/// Plays a day, looking about three times a second. Gives its stars and how many took the stairs.
fn work(game: &mut Player, careful: bool) -> (i64, i64) {
    let mut luck = 77_u64;
    for _ in 0..1600 {
        let state = game.state();
        if int(&state["won"]) > 0 { return (int(&state["won"]), int(&state["stairs"])); }
        for lift in 0..state["lifts"].as_array().unwrap().len() {
            let l = &state["lifts"][lift];
            if !l["to"].as_array().unwrap().is_empty() || num(&l["open"]) > 0.001 { continue; }
            luck = luck.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
            let to = if careful { next(&state, lift) } else { Some((luck >> 33) as i64 % floors(&state)) };
            if let Some(to) = to { tap(game, lift, to); }
        }
        for _ in 0..6 { game.frame(0.05).unwrap(); moment(game); }
    }
    let state = game.state();
    panic!("day {} never ends, careful {careful}: {} {} {} {} {}", state["trek"]["level"], state["lifts"], state["time"], state["talk"], state["after"], state["goos"]);
}

#[test]
fn minding_everybody_does_far_better() {
    let all: Vec<_> = std::thread::scope(|scope| {
        let parts: Vec<_> = (0..3).map(|part| scope.spawn(move || (1..=24).filter(|n| n % 3 == part).map(|n| {
            let mut game = at_day(n);
            let (careful, anywhere) = (work(&mut game, true), work(&mut at_day(n), false));
            let state = game.state();
            println!("day {n}: careful {careful:?} (stars, stairs) in {:.0} s, {} of {} wishes, anywhere {anywhere:?}", num(&state["time"]), state["granted"], state["wished"]);
            (n, careful, anywhere)
        }).collect::<Vec<_>>())).collect();
        parts.into_iter().flat_map(|t| t.join().unwrap()).collect()
    });
    let poor: Vec<_> = all.iter().filter(|a| a.1.0 < 2 || a.1.1 > 1).collect();
    let (careful, anywhere) = (all.iter().map(|a| a.1.0).sum::<i64>(), all.iter().map(|a| a.2.0).sum::<i64>());
    println!("careful {careful}, anywhere {anywhere} stars");
    assert!(poor.is_empty(), "too hard for somebody careful: {poor:?}");
    assert!(careful >= 60 && anywhere <= 36, "careful {careful}, anywhere {anywhere}");
}

#[test]
fn a_day_ends_even_when_nobody_runs_the_lift() {
    let mut game = at_day(8);
    for _ in 0..4000 { game.frame(0.05).unwrap(); }
    // Those who stepped in are still there, and all the others took the stairs
    let state = game.state();
    assert_eq!(state["sent"], state["plan"][1]);
    assert_eq!(state["party"], true, "three came at once, and count toward the day's");
    assert!(state["goos"].as_array().unwrap().iter().all(|g| g["at"] == "ride"));
    let (stars, stairs) = work(&mut game, true);
    assert_eq!(stars, 1);
    assert_eq!(int(&game.state()["home"]) + stairs, int(&state["plan"][1]));
}

#[test]
fn taps_make_a_list_and_keys_go_a_floor() {
    let mut game = at_day(1);
    for floor in [3, 1, 4] { tap(&mut game, 0, floor); }
    assert_eq!(game.state()["lifts"][0]["to"], json!([3, 1, 4]));
    for _ in 0..10 { game.frame(0.05).unwrap(); }
    tap(&mut game, 0, 1);
    assert_eq!(game.state()["lifts"][0]["to"], json!([3, 4]));
    let saved = game.save();
    let mut again = open("goo-elevator", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state(), game.state());
    let mut game = at_day(11);
    game.key("ArrowUp").unwrap(); game.key_up("ArrowUp"); game.key("ArrowUp").unwrap(); game.key_up("ArrowUp");
    game.key("ArrowRight").unwrap(); game.key("ArrowUp").unwrap();
    let state = game.state();
    assert_eq!((state["lifts"][0]["to"].clone(), state["lifts"][1]["to"].clone()), (json!([2]), json!([1])));
}

#[test]
fn on_a_screen_of_any_width_a_tap_sends_the_lift_on_its_side_to_that_floor() {
    for beside in [0.0_f32, 0.6, 0.9, 1.3] {
        let mut game = at_day(11);
        game.set_spare([beside, 0.0]).unwrap();
        for (lift, x) in [(0, 0.3 - beside * 0.6), (1, 0.7 + beside * 0.6)] {
            // Down the whole screen, every floor in turn, each with room for a finger
            let mut sent: Vec<(i64, usize)> = vec![];
            for step in 9..78 {
                game.act(&json!(["set", { "lifts": [{ "y": 0.0, "to": [], "open": 1.0, "at": 0 }, { "y": 0.0, "to": [], "open": 1.0, "at": 0 }], "tapped": [-1, -1, 0.0] }])).unwrap();
                let y = step as f32 * 0.02;
                game.pointer(PointerPhase::Down, x, y).unwrap();
                game.pointer(PointerPhase::Up, x, y).unwrap();
                if let Some(floor) = game.state()["lifts"][lift]["to"][0].as_i64() {
                    match sent.last_mut() { Some(last) if last.0 == floor => last.1 += 1, _ => sent.push((floor, 1)) }
                }
            }
            assert_eq!(sent.iter().map(|s| s.0).collect::<Vec<_>>(), (1..8).rev().collect::<Vec<_>>(), "{beside} beside, lift {lift}");
            assert!(sent.iter().all(|s| s.1 >= 5), "{beside} beside: {sent:?}");
        }
    }
}

#[test]
fn wishes_come_true() {
    let goo = |id: i64, from: i64, to: i64, wish: &str, pal: i64| json!({ "id": id, "from": from, "to": to, "wish": wish, "had": false, "pal": pal, "at": "wait", "x": -1.75, "y": from, "lift": 0, "seat": 0, "left": 60.0, "stops": 0, "t": 0.0, "kind": id });
    let run = |goos: Value, stops: &[i64]| {
        let mut game = at_day(6);
        game.act(&json!(["set", { "goos": goos, "sent": 2, "wished": 2, "after": 90.0 }])).unwrap();
        for stop in stops { tap(&mut game, 0, *stop); for _ in 0..100 { game.frame(0.05).unwrap(); } }
        int(&game.state()["granted"])
    };
    // Both hearts at once, only when they ride together
    assert_eq!(run(json!([goo(1, 1, 4, "pal", 2), goo(2, 2, 4, "pal", 1)]), &[1, 2, 4]), 2);
    assert_eq!(run(json!([goo(1, 1, 4, "pal", 2), goo(2, 2, 4, "pal", 1)]), &[1, 4, 2, 4]), 0);
    // No stops for a moon, and one at the garden for a flower
    assert_eq!(run(json!([goo(1, 1, 4, "quiet", -1), goo(2, 2, 6, "garden", -1)]), &[1, 4, 2, 5, 6]), 2);
    assert_eq!(run(json!([goo(1, 1, 4, "quiet", -1), goo(2, 2, 6, "garden", -1)]), &[1, 2, 4, 6]), 0);
}

#[test]
fn there_is_always_another() {
    let game = open("goo-elevator", 0, 5).unwrap();
    for n in 16..60 { game.made_level(n).unwrap_or_else(|why| panic!("{n}: {why}")); }
}

#[test]
fn a_day_thats_done_is_kept() {
    keeps_its_wins("goo-elevator", || {
        let mut game = at_day(2);
        work(&mut game, true);
        for _ in 0..40 { game.frame(0.05).unwrap(); moment(&game); }
    });
}

#[test]
fn a_new_wish_is_there_on_the_day_that_tells_of_it() {
    for (day, wish) in [(2, "pal"), (4, "garden"), (6, "quiet")] {
        let mut game = at_day(day);
        for _ in 0..2000 { if int(&game.state()["sent"]) > 2 { break; } game.frame(0.05).unwrap(); }
        assert!(game.state()["goos"].as_array().unwrap().iter().any(|g| g["wish"] == wish), "day {day}");
    }
}
