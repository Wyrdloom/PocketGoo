//! Goo Submarine: every dive, made ones too, can be done with all its stars by somebody who's a little late and a little
//! off, steering about without looking brings nobody home, and what was won is kept.

mod common;
use common::{keeps_its_wins, moment, open, press_spot};
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};
use std::collections::VecDeque;

thread_local! { static BY_KEYS: std::cell::Cell<bool> = const { std::cell::Cell::new(false) }; }

struct Luck(u64);
impl Luck {
    fn next(&mut self) -> f64 {
        self.0 = self.0.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        ((self.0 >> 33) as f64 / (1u64 << 31) as f64) * 2.0 - 1.0
    }
}
fn told() -> Value {
    json!(["start", "dive3", "dive4", "page1", "page2", "end"])
}
fn at_dive(n: i64) -> Player {
    let mut game = open("goo-submarine", 0, 5).unwrap();
    game.act(&json!(["set", { "talk": [], "told": told(), "trek": common::map_of(n, 0) }])).unwrap();
    press_spot(&mut game, "play");
    game
}
fn num(v: &Value) -> f64 { v.as_f64().unwrap() }
fn place(v: &Value) -> (f64, f64) { if v.is_array() { (num(&v[0]), num(&v[1])) } else { (num(&v["x"]), num(&v["y"])) } }
fn far(a: (f64, f64), b: (f64, f64)) -> f64 { (a.0 - b.0).hypot(a.1 - b.1) }

/// Whether rock is in the way of the submarine there, felt all around as the game does. Doors count as open.
fn shut(rock: &[Vec<bool>], x: f64, y: f64, wide: f64) -> bool {
    (0..12).any(|k| {
        let turn = k as f64 * std::f64::consts::PI / 6.0;
        let (x, y) = (x + turn.cos() * wide, y + turn.sin() * wide);
        x < 0.0 || (y >= 0.0 && rock.get(y as usize).and_then(|row| row.get(x as usize)).is_none_or(|v| *v))
    })
}
/// The middle of a half square, which is what ways are made of.
fn mid(r: usize, c: usize) -> (f64, f64) { (c as f64 / 2.0 + 0.25, r as f64 / 2.0 + 0.25) }
/// The half squares the submarine fits in.
fn room(rock: &[Vec<bool>]) -> Vec<Vec<bool>> {
    (0..rock.len() * 2).map(|r| (0..rock[0].len() * 2).map(|c| { let (x, y) = mid(r, c); y >= 2.0 && !shut(rock, x, y, 1.0) }).collect()).collect()
}
/// How many steps each square is from a place.
fn steps_to(room: &[Vec<bool>], to: (f64, f64)) -> Vec<Vec<u32>> {
    let mut steps = vec![vec![u32::MAX; room[0].len()]; room.len()];
    let mut next = VecDeque::new();
    for r in 0..room.len() { for c in 0..room[0].len() { if room[r][c] && far(mid(r, c), to) < 0.9 { steps[r][c] = 0; next.push_back((r, c)); } } }
    while let Some((r, c)) = next.pop_front() {
        for (a, b) in [(0i32, 1i32), (1, 0), (0, -1), (-1, 0)] {
            let (y, x) = ((r as i32 + a) as usize, (c as i32 + b) as usize);
            if y < room.len() && x < room[0].len() && room[y][x] && steps[y][x] == u32::MAX { steps[y][x] = steps[r][c] + 1; next.push_back((y, x)); }
        }
    }
    steps
}
fn steer(game: &mut Player, x: f64, y: f64) {
    // (Keys aren't part of a save, as a thumb that's down is)
    if BY_KEYS.get() {
        for (key, on) in [("ArrowLeft", x < -0.38), ("ArrowRight", x > 0.38), ("ArrowUp", y < -0.38), ("ArrowDown", y > 0.38)] {
            if on { game.key(key).unwrap(); } else { game.key_up(key); }
        }
        return;
    }
    game.pointer(PointerPhase::Down, 0.4, 1.1).unwrap();
    game.pointer(PointerPhase::Move, 0.4 + x as f32 * 0.12, 1.1 + y as f32 * 0.12).unwrap();
}
fn is_over(game: &Player) -> bool { game.state()["won"].as_i64().unwrap() > 0 }
/// Swims to a place, choosing a way about seven times a second and a bit off. False when it takes too long.
fn swim(game: &mut Player, to: (f64, f64), near: f64, luck: &mut Luck) -> bool {
        let rows: Vec<Vec<i64>> = serde_json::from_value(game.state()["rows"].clone()).unwrap();
    let rock: Vec<Vec<bool>> = rows.iter().map(|row| row.iter().map(|v| *v == 1).collect()).collect();
    let steps = steps_to(&room(&rock), to);
    for turn in 0..600 {
        let state = game.state();
        let at = place(&state);
        if far(at, to) < near || is_over(game) { return true; }
        // The furthest square along the way that can be seen from here
        let (mut r, mut c) = (0, 0); let mut best = f64::MAX;
        for y in 0..steps.len() { for x in 0..steps[0].len() { if steps[y][x] < u32::MAX { let d = far(at, mid(y, x)); if d < best { best = d; (r, c) = (y, x); } } } }
        let (mut y, mut x) = (r, c);
        for ahead in 0..20 {
            let Some(next) = [(0i32, 1i32), (1, 0), (0, -1), (-1, 0)].iter().map(|(a, b)| ((y as i32 + a) as usize, (x as i32 + b) as usize)).find(|&(b, a)| b < steps.len() && a < steps[0].len() && steps[b][a] < steps[y][x]) else { break };
            (y, x) = next;
            let to = mid(y, x);
            if ahead == 0 || (1..=12).all(|k| { let k = k as f64 / 12.0; !shut(&rock, at.0 + (to.0 - at.0) * k, at.1 + (to.1 - at.1) * k, 0.98) }) { (r, c) = (y, x); }
        }
        let goal = if steps[r][c] == 0 { to } else { mid(r, c) };
        let d = far(at, goal).max(0.1);
        let (mut x, mut y) = ((goal.0 - at.0) / d, (goal.1 - at.1) / d);
        // Away from a jelly or an eel that's near, or waiting until it's gone by
        // (Now and then somebody who has waited long enough makes a dash for it)
        let fear = if num(&state["safe"]) > 0.3 { 0.0 } else if turn % 70 < 40 { 3.8 } else { 2.3 };
        let time = num(&state["time"]) + 0.35;
        let jellies = state["dive"]["jellies"].as_array().unwrap().iter().map(|j| { let k = 0.5 - 0.5 * (time / num(&j[4]) * std::f64::consts::TAU).cos(); (num(&j[0]) + num(&j[2]) * k, num(&j[1]) + num(&j[3]) * k) });
        for foe in jellies.chain(state["eels"].as_array().unwrap().iter().map(place)) {
            let near = far(at, foe);
            if near < fear { let push = (fear - near) * 0.9; x += (at.0 - foe.0) / near.max(0.1) * push; y += (at.1 - foe.1) / near.max(0.1) * push; }
        }
        steer(game, x + luck.next() * 0.2, y + luck.next() * 0.2);
        // A door close by wants a ping
        let door = state["dive"]["doors"].as_array().unwrap().iter().zip(state["open"].as_array().unwrap()).any(|(door, open)| num(open) < 2.5 && far(at, (num(&door[0]) + num(&door[2]) / 2.0, num(&door[1]) + num(&door[3]) / 2.0)) < 6.0);
        if door || turn % 40 == 39 { game.key(" ").unwrap(); game.key_up(" "); }
        for _ in 0..3 { game.frame(0.05).unwrap(); moment(game); }
    }
    false
}
/// Finds all there is, then takes everybody home. How long it took, or nothing.
fn explore(game: &mut Player, luck: &mut Luck) -> Option<f64> {
    let dive = game.state()["dive"].clone();
    for thing in dive["pearls"].as_array().unwrap().iter().chain([&dive["treasure"]]) { if !swim(game, place(thing), 1.3, luck) { return None; } }
    for _ in 0..16 {
        let state = game.state();
        if is_over(game) { break; }
        let at = place(&state);
        let mut lost: Vec<_> = state["friends"].as_array().unwrap().iter().filter(|f| f["at"] == "lost").map(place).collect();
        lost.sort_by(|a, b| far(at, *a).total_cmp(&far(at, *b)));
        let (to, near) = lost.first().map_or(((22.0, 5.0), 1.0), |f| (*f, 1.5));
        if !swim(game, to, near, luck) { return None; }
        for _ in 0..10 { game.frame(0.05).unwrap(); moment(game); }
    }
    is_over(game).then(|| num(&game.state()["time"]))
}

#[test]
fn every_dive_can_be_done() {
    let fails: Vec<String> = std::thread::scope(|scope| {
        let all: Vec<_> = (0..4).map(|part| scope.spawn(move || {
            let mut fails = vec![];
            for n in (1..=19).filter(|n| n % 4 == part) {
                let mut game = at_dive(n);
                let took = explore(&mut game, &mut Luck(n as u64 * 7 + 3));
                let state = game.state();
                println!("dive {n}: {took:.0?} s, {} stars, {} bumps", state["won"], state["bumps"]);
                if took.is_none() || state["won"] != 3 { fails.push(format!("{n}: {} at {:?}, {} friends, {} pearls", state["won"], place(&state), state["friends"], state["pearls"])); }
            }
            fails
        })).collect();
        all.into_iter().flat_map(|t| t.join().unwrap()).collect()
    });
    assert!(fails.is_empty(), "{fails:#?}");
}

#[test]
fn swimming_about_without_looking_does_far_worse() {
    let mut home = 0;
    for n in 1..=5 {
        let (mut game, mut luck) = (at_dive(n), Luck(n as u64 + 90));
        for _ in 0..90 {
            let (x, y) = (luck.next(), luck.next() * 0.7 + 0.3);
            steer(&mut game, x, y);
            for _ in 0..16 { game.frame(0.05).unwrap(); }
        }
        if is_over(&game) { home += 1; }
    }
    assert!(home <= 1, "{home} of 5 dives were done by chance");
}

#[test]
fn a_sting_only_lets_one_friend_go() {
    let mut game = at_dive(3);
    game.act(&json!(["set", { "x": 25.0, "y": 14.6, "chain": [0, 2], "friends": [{ "x": 0, "y": 0, "at": "tow", "mark": 0 }, { "x": 12, "y": 34, "at": "lost", "mark": 0 }, { "x": 0, "y": 0, "at": "tow", "mark": 0 }] }])).unwrap();
    let jelly = game.state()["dive"]["jellies"][0].clone();
    game.act(&json!(["set", { "x": num(&jelly[0]) + 0.5, "y": num(&jelly[1]) }])).unwrap();
    for _ in 0..4 { game.frame(0.02).unwrap(); }
    let state = game.state();
    assert_eq!((state["bumps"].clone(), state["chain"].clone()), (json!(1), json!([0])));
    assert_eq!(state["friends"][2]["at"], "lost");
    // It can be picked up again right there
    let mut luck = Luck(4);
    for _ in 0..40 { game.frame(0.05).unwrap(); }
    let friend = place(&game.state()["friends"][2]);
    assert!(swim(&mut game, friend, 1.5, &mut luck));
}

#[test]
fn a_ping_shows_lights_and_opens() {
    let mut game = at_dive(4);
    game.act(&json!(["set", { "x": 21.0, "y": 18.5 }])).unwrap();
    press_spot(&mut game, "ping");
    for _ in 0..16 { game.frame(0.05).unwrap(); }
    let state = game.state();
    assert!(state["lit"].as_array().unwrap().contains(&json!(0)), "the coral is lit");
    assert!(num(&state["open"][0]) > 0.0, "the shell is open");
    // It shuts again, and never with the submarine in it
    for _ in 0..200 { game.frame(0.05).unwrap(); }
    assert!(num(&game.state()["open"][0]) <= 0.0);
    // A save goes on where it was
    let saved = game.save();
    let mut again = open("goo-submarine", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state(), game.state());
}

#[test]
fn a_dive_thats_done_is_kept() {
    BY_KEYS.set(true);
    keeps_its_wins("goo-submarine", || {
        let mut game = at_dive(1);
        explore(&mut game, &mut Luck(11)).expect("the first dive is easy");
        for _ in 0..40 { game.frame(0.05).unwrap(); moment(&game); }
    });
}

#[test]
fn there_is_always_another() {
    let game = open("goo-submarine", 0, 5).unwrap();
    for n in 16..61 { game.made_level(n).unwrap_or_else(|why| panic!("{n}: {why}")); }
}

/// Once every friend is found, it says what's still hidden, so nobody goes home without it unaware.
#[test]
fn the_last_friend_found_says_what_is_still_hidden() {
    let mut game = open("goo-submarine", 0, 5).unwrap();
    game.act(&json!(["set", { "talk": [], "told": ["start"] }])).unwrap();
    game.act(&json!(["spot", "play"])).unwrap();
    let many = game.state()["friends"].as_array().unwrap().len();
    game.act(&json!(["set", { "talk": [], "x": 22.0, "y": 17.5, "saved": many - 1, "friends": (0..many).map(|i| json!({ "at": if i == 0 { "lost" } else { "home" }, "x": 22.0, "y": 17.5 })).collect::<Vec<_>>() }])).unwrap();
    for _ in 0..4 { game.frame(0.05).unwrap(); }
    let line = game.state()["line"].as_str().unwrap().to_string();
    assert!(line.contains("pearls") && line.contains("chest"), "{line}");
}
