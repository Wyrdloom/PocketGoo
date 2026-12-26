//! Hold the Bridge: every goo throws, whoever gets to you takes goos along, and somebody who chooses well holds every bridge.

mod common;
use common::*;
use fabric_engine_web::Player;
use serde_json::{Value, json};

const STANDS: i64 = 32;
/// How many stands a land has, and which of them is the one with the ladle.
const EACH: i64 = 8;
const LADLE: i64 = 4;
/// The one where the squad runs.
const RUN: i64 = 7;
const LINE: f64 = 7.0;

/// A level, with its story told, begun from the map.
fn at_stand(mut game: Player, n: i64) -> Player {
    let told: Vec<String> = (1..=STANDS).flat_map(|i| [format!("s{i}"), format!("w{i}")]).chain(["end".into()]).collect();
    game.act(&json!(["set", { "told": told, "talk": [], "trek": map_of(n, (n - 1).min(STANDS - 1) / EACH) }])).unwrap();
    press_spot(&mut game, "play");
    assert_eq!(game.state()["trek"]["level"], json!(n));
    game
}

/// Where the `n`th of the stands with a squad is, among all of them.
fn squad_stand(n: i64) -> i64 { n + (n - 1) / 6 * 2 + i64::from((n - 1) % 6 >= LADLE - 1) + i64::from((n - 1) % 6 >= 5) }

fn f(value: &Value) -> f64 { value.as_f64().unwrap_or(0.0) }

/// Who plays: the script's own player, looking up every so many seconds and standing so far off, or somebody who never moves.
#[derive(Clone, Copy)]
enum Who { Plays(f64, f64), Like(f64), Stays(f64) }
/// Somebody who looks up about five times a second and lags a little, each in their own way.
const LOOKS: f64 = 0.22;
const CAREFUL: Who = Who::Plays(0.0, 0.0);
/// Somebody who looks up only now and then, and never quite stands where they mean to.
const CASUAL: Who = Who::Plays(0.8, 0.35);

/// Plays a level until it's over, and says how long it took.
fn play(n: i64, harder: f64, who: Who) -> (Value, f32) {
    let seed = (1..=24).find(|k| squad_stand(*k) == n).unwrap_or(n + 72);
    let mut game = open("hold-the-bridge", 0, seed as u64).unwrap();
    game.act(&json!(["set", { "harder": harder }])).unwrap();
    let mut game = at_stand(game, n);
    game.act(&match who { Who::Plays(every, off) => json!(["set", { "brain": [every, off] }]), Who::Like(way) => json!(["set", { "brain": [LOOKS, 0.25, way] }]), Who::Stays(x) => json!(["set", { "x": x, "to": x }]) }).unwrap();
    for i in 1..400 {
        for _ in 0..20 { game.frame(0.05).unwrap(); }
        let state = game.state();
        if state["phase"] != "run" { return (state, i as f32); }
    }
    panic!("stand {n} never ends: {}", game.state());
}

fn stand(n: i64, state: Value) -> Player {
    let mut game = at_stand(open("hold-the-bridge", 0, 3).unwrap(), squad_stand(n));
    game.act(&json!(["set", state])).unwrap();
    game
}
fn run(game: &mut Player, seconds: f32) { for _ in 0..(seconds / 0.05).round() as usize { game.frame(0.05).unwrap(); } }
fn pack(side: i64, kind: &str, at: f64, x: f64, takes: [i64; 4]) -> Value { json!({ "side": side, "kind": kind, "at": at, "x": x, "v": 1.0, "cells": takes, "left": takes.iter().filter(|t| **t > 0).count() }) }
/// A side lane with signs of its own, open or shut.
fn side(open: bool, hp: f64, boards: Value) -> Value { json!({ "none": false, "hp": hp, "most": hp.max(10.0), "hold": 400.0, "holds": 400.0, "open": open, "turn": f64::from(u8::from(open)), "words": ["1"], "next": 0, "boards": boards }) }
fn no_side() -> Value { json!({ "none": true, "hp": 0.0, "most": 1.0, "hold": 0.0, "holds": 1.0, "open": false, "turn": 0.0, "words": [], "next": 0, "boards": [] }) }
fn sign(at: f64, n: i64) -> Value { json!({ "at": at, "what": "goos", "n": n, "fill": 0, "more": 0 }) }
fn far_pack() -> Value { pack(1, "a", 33.0, 0.74, [900; 4]) }
fn packs(state: &Value) -> usize { state["packs"].as_array().unwrap().len() }

/// Every stand can be held with three stars, by the careful player or by one of twelve who are only human. None takes too long.
#[test]
fn every_stand_can_be_held_with_three_stars() {
    let some: Vec<i64> = (1..=STANDS).rev().skip(one_in(2) as usize - 1).step_by(one_in(8) as usize).collect();
    let best = many(some.len(), |i| {
        let mut best = 0;
        for who in [CAREFUL].into_iter().chain((0..12).map(|k| Who::Like(k as f64 * 0.77))) {
            let (end, time) = play(some[i], 1.0, who);
            if end["phase"] == "won" { assert!((30.0..150.0).contains(&time), "stand {} takes {time} seconds", some[i]); best = best.max(end["stars"].as_i64().unwrap()); }
            if best == 3 { break; }
        }
        best
    });
    let fewer: Vec<_> = some.iter().zip(best).filter(|(_, stars)| *stars < 3).collect();
    assert!(fewer.is_empty(), "stands and the most stars anybody got there: {fewer:?}");
}

/// Somebody who's only human wins most of the first stands and many of the last, keeps part of the squad, and gets every number of stars.
#[test]
fn a_stand_is_a_challenge() {
    let every = one_in(13);
    let all: Vec<(i64, f64)> = (1..=STANDS).flat_map(|n| (0..8).map(move |k| (n, k as f64 * 0.8))).enumerate().filter(|(i, _)| *i as u64 % every == 0).map(|(_, one)| one).collect();
    let stars = many(all.len(), |i| { let end = play(all[i].0, 1.0, Who::Like(all[i].1)).0; (all[i].0, if end["phase"] == "won" { end["stars"].as_i64().unwrap() } else { 0 }) });
    let won = |some: &dyn Fn(i64) -> bool| { let some: Vec<_> = stars.iter().filter(|(n, _)| some(*n)).collect(); some.iter().filter(|(_, s)| *s > 0).count() as f64 / some.len() as f64 };
    assert!(won(&|n| n <= 6) >= 0.8, "the first are for everybody: {stars:?}");
    assert!((0.5..0.97).contains(&won(&|n| n > 12)), "the last are hard, and can be held: {stars:?}");
    for s in 0..4 { assert!(stars.iter().any(|(_, n)| *n == s), "{s} stars never happen: {stars:?}"); }
}

#[test]
fn long_nights_can_be_held_too() {
    let nights: Vec<i64> = (STANDS + 1..=STANDS + 40).step_by(one_in(20) as usize).collect();
    let held = many(nights.len(), |i| [CAREFUL, Who::Like(0.0), Who::Like(1.7), Who::Like(3.1)].into_iter().any(|who| play(nights[i], 1.0, who).0["phase"] == "won"));
    for (held, n) in held.iter().zip(nights) { assert!(held, "stand {n}"); }
}

/// It takes all three lanes: nobody wins by staying in one.
#[test]
fn nobody_wins_by_standing_still() {
    // (All of the stands and some of the long nights)
    let all: Vec<(i64, f64)> = (1..=STANDS + 8).flat_map(|n| [0.0, -2.35, 2.35].map(|x| (n, x)))
        .step_by(one_in(7) as usize).collect();
    let won: Vec<_> = many(all.len(), |i| (play(all[i].0, 1.0, Who::Stays(all[i].1)).0["phase"] == "won").then_some(all[i])).into_iter().flatten().collect();
    assert!(won.is_empty(), "won by standing still: {won:?}");
}

/// Every few seconds some run ahead of the rest, and whoever nobody hits takes a goo each. A turned gate stops its own half.
#[test]
fn some_run_ahead() {
    for shut in [false, true] {
        let row = |at: f64| [pack(0, "r", at, -0.74, [1; 4]), pack(1, "r", at, 0.74, [1; 4])];
        let crowd = [row(9.0), row(9.6)].concat();
        let mut gates = [side(false, 1e6, json!([])), side(false, 1e6, json!([]))];
        if shut { for gate in &mut gates { gate["open"] = json!(true); gate["turn"] = json!(1.0); } }
        let mut game = stand(5, json!({ "goos": 30, "had": 30, "cold": 99.0, "dash": 0.1, "pace": 0.01, "sides": gates, "queue": [[], []], "far": [[], []], "packs": crowd }));
        run(&mut game, 3.5);
        let lost = f(&game.state()["lost"]);
        assert!(if shut { lost == 0.0 } else { (4.0..=12.0).contains(&lost) }, "{lost} lost, gates turned: {shut}");
    }
}

/// A king who falls while part of his row is still far away is gone for good, so the stand can end.
#[test]
fn a_king_falls_whole() {
    let far = json!([[], [{ "side": 1, "kind": "k", "at": 30.0, "x": 0.0, "left": 1 }]]);
    let mut game = stand(6, json!({ "goos": 90, "had": 90, "drift": [0.0, 0.0], "trains": [null, null], "queue": [[], []], "far": far, "king_on": 1, "packs": [{ "side": 0, "kind": "K", "at": 12.0, "x": 0.0, "hp": 5.0, "most": 350.0, "left": 1 }] }));
    run(&mut game, 6.0);
    assert_eq!(game.state()["phase"], json!("won"));
}

/// One for one: whoever gets to you takes one goo, whatever it wears, and it's gone too.
#[test]
fn one_enemy_takes_one_goo() {
    for (kind, takes) in [("r", 1), ("a", 3), ("t", 4)] {
        let mut game = stand(5, json!({ "goos": 30, "had": 30, "cold": 99.0, "queue": [[], []], "far": [[], []], "packs": [pack(0, kind, 2.5, -0.5, [takes; 4]), pack(1, kind, 2.5, 0.5, [takes; 4]), far_pack()] }));
        run(&mut game, 4.0);
        let state = game.state();
        assert_eq!((&state["goos"], &state["lost"], packs(&state)), (&json!(22), &json!(8), 1), "{kind}");
    }
}

/// A captain and your goos pop one another, one for one, until he's beaten or nobody is left.
#[test]
fn a_captain_trades_one_for_one() {
    let begin = |goos: i64, hp: f64| {
        let mut game = stand(5, json!({ "goos": goos, "had": goos, "cold": 99.0, "queue": [[], []], "far": [[], []], "packs": [{ "side": 0, "kind": "C", "at": 2.5, "x": 0.0, "hp": hp, "most": hp, "left": 1 }, far_pack()] }));
        run(&mut game, 3.0);
        game.state()
    };
    let won = begin(50, 20.0);
    assert_eq!((&won["goos"], packs(&won), &won["phase"]), (&json!(30), 1, &json!("run")));
    let lost = begin(12, 40.0);
    assert_eq!((&lost["goos"], f(&lost["packs"][0]["hp"]), &lost["phase"]), (&json!(0), 28.0, &json!("lost")));
}

/// Whoever is dodged turns round at the wall behind you and comes back.
#[test]
fn the_wall_turns_them_round() {
    let mut game = stand(5, json!({ "goos": 9, "had": 9, "cold": 99.0, "queue": [[], []], "far": [[], []], "x": 2.6, "to": 2.6, "sides": [no_side(), no_side()], "packs": [pack(0, "q", 0.3, -2.4, [1; 4]), far_pack()] }));
    let mut lowest = 9.0_f64;
    for _ in 0..300 { game.frame(0.05).unwrap(); let state = game.state(); if packs(&state) == 1 { break; } lowest = lowest.min(f(&state["packs"][0]["at"])); assert!(lowest > -2.4, "it went through the wall"); }
    run(&mut game, 0.5);
    let state = game.state();
    assert_eq!((&state["goos"], packs(&state)), (&json!(5), 1));
    assert!(lowest < -1.0, "it never got past: {lowest}");
}

/// Losing them all isn't the end: friends come, and it goes on from there for one star.
#[test]
fn it_goes_on_after_everybody_popped() {
    let mut game = stand(5, json!({ "goos": 3, "had": 40, "cold": 9.0, "queue": [[], []], "far": [[], []], "packs": [pack(0, "r", 1.5, -0.5, [1; 4]), pack(1, "r", 1.5, 0.5, [1; 4]), pack(1, "r", 9.0, 0.74, [1; 4])] }));
    run(&mut game, 3.0);
    assert_eq!((&game.state()["phase"], &game.state()["goos"]), (&json!("lost"), &json!(0)));
    press_spot(&mut game, "up");
    let state = game.state();
    assert_eq!((&state["phase"], &state["goos"]), (&json!("run"), &json!(16)));
    assert!(state["packs"].as_array().unwrap().iter().all(|p| f(&p["at"]) > 12.0), "there's room again");
    game.act(&json!(["set", { "goos": 90, "brain": [0.0, 0.0] }])).unwrap();
    for _ in 0..60 { if game.state()["phase"] == "run" { run(&mut game, 0.5); } }
    assert_eq!((&game.state()["phase"], &game.state()["stars"], &game.state()["trek"]["stars"][5]), (&json!("won"), &json!(1), &json!(1)));
}

/// A stand that was lost is a little easier each time, until it's won or another is played.
#[test]
fn a_lost_stand_gets_easier() {
    let lose = |game: &mut Player| { game.act(&json!(["set", { "goos": 1, "packs": [pack(0, "r", 1.2, 0.0, [1; 4])] }])).unwrap(); run(game, 2.6); };
    let mut game = stand(7, json!({}));
    let first = f(&game.state()["pace"]);
    let mut was = first;
    for _ in 0..3 {
        lose(&mut game);
        press_spot(&mut game, "again");
        let now = f(&game.state()["pace"]);
        assert!(now < was && now > first * 0.4, "{now} after {was}");
        was = now;
    }
    lose(&mut game);
    press_spot(&mut game, "map");
    press_spot(&mut game, "before");
    press_spot(&mut game, "stop1");
    assert_eq!(game.state()["harder"], json!(1.0));
}

/// Every goo throws: as many berries in a second as there are goos, above forty too, where one stands for several.
#[test]
fn every_goo_throws_its_own_berry() {
    let thrown = |goos: i64| {
        let mut game = stand(1, json!({ "goos": goos, "had": goos, "queue": [[], []], "far": [[], []], "packs": [far_pack()], "sides": [no_side(), no_side()], "slow": 99.0 }));
        let (mut sum, mut places) = (0, std::collections::BTreeSet::new());
        for _ in 0..60 {
            game.act(&json!(["set", { "shots": [] }])).unwrap();
            game.frame(0.05).unwrap();
            for shot in game.state()["shots"].as_array().unwrap() { sum += shot["power"].as_i64().unwrap(); places.insert((f(&shot["from"]) * 1000.0) as i64); }
        }
        (sum as f64 / 3.0 / goos as f64, places.len())
    };
    for goos in [1, 5, 17, 40, 117, 140, 600] {
        let (each, places) = thrown(goos);
        assert!((1.0..1.6).contains(&each), "{goos} goos throw {each} a second each");
        assert!(places as i64 >= goos.min(40) - 2, "{goos} goos throw from {places} places");
    }
}

/// Every berry does something: it pops one goo or knocks at one hat, and none goes past somebody who stands in its way.
#[test]
fn no_berry_goes_through_a_goo() {
    for (n, goos) in [(1, 4), (7, 40), (13, 150), (24, 600)] {
        let mut game = stand(n, json!({ "goos": goos, "had": goos, "slow": 99.0 }));
        let mut met = 0;
        for i in 0..160 {
            let to = [-1.0, 0.3, 1.2, -0.4][i / 40];
            game.act(&json!(["set", { "to": to }])).unwrap();
            game.frame(0.05).unwrap();
            let state = game.state();
            for shot in state["shots"].as_array().unwrap() {
                if shot["lane"] == 0 || shot["lane"] == 2 { continue; }
                let bin = |x: f64| ((x + 3.145) / 0.37).round().clamp(0.0, 17.0) as i64;
                for pack in state["packs"].as_array().unwrap() {
                    let Some(cells) = pack["cells"].as_array() else { continue };
                    let c = bin(f(&shot["x"])) - bin(f(&pack["x"]) - 0.555);
                    if !(0..4).contains(&c) || pack["back"] == true { continue; }
                    met += 1;
                    assert!(f(&cells[c as usize]) <= 0.0 || f(&pack["at"]) > f(&shot["at"]), "stand {n}: a berry at {} went past one at {}", shot["at"], pack["at"]);
                }
            }
        }
        assert!(met > 100);
    }
    // One berry at a time: a plain goo is gone with one, and a hat takes one of its own
    for (takes, throws) in [(1, 1), (2, 2), (3, 3), (5, 5)] {
        let shot = json!({ "x": -0.925, "from": -0.925, "at": 5.0, "power": 1, "aim": -1, "lane": -1 });
        let mut game = stand(1, json!({ "packs": [pack(0, "a", 7.5, -0.74, [0, takes, 0, 0]), far_pack()], "queue": [[], []], "far": [[], []], "cold": 99.0, "slow": 99.0 }));
        for k in 1..=throws {
            run(&mut game, 0.05);
            assert_eq!(packs(&game.state()), 2, "{takes} after {}", k - 1);
            game.act(&json!(["set", { "shots": [shot] }])).unwrap();
            run(&mut game, 0.25);
        }
        assert_eq!(packs(&game.state()), 1, "{takes}");
    }
}

/// The closest who can be reached are hit first, however empty the column straight ahead is.
#[test]
fn berries_find_who_is_closest() {
    for (cell, x) in [(0, -0.6), (3, 0.3), (1, -0.4)] {
        let mut takes = [0; 4];
        takes[cell] = 1;
        let mut game = stand(1, json!({ "packs": [pack(0, "r", 5.0, -0.74, takes), pack(1, "a", 9.0, 0.74, [90; 4]), pack(0, "a", 9.0, -0.74, [90; 4])], "queue": [[], []], "far": [[], []], "goos": 9, "had": 9, "x": x, "to": x, "slow": 99.0 }));
        run(&mut game, 1.4);
        assert_eq!(packs(&game.state()), 2, "cell {cell} from {x}");
    }
}

/// A gate swings round when its number is gone, holds back its half of the crowd, and is pushed shut again.
#[test]
fn a_gate_turns_and_is_pushed_back() {
    for s in 0..2_i64 {
        let x = s as f64 * 4.7 - 2.35;
        let row = |at: f64| [pack(0, "a", at, -0.74, [90; 4]), pack(1, "a", at, 0.74, [90; 4])];
        let mut sides = [side(false, 12.0, json!([sign(8.3, 3)])), side(false, 12.0, json!([sign(8.3, 3)]))];
        sides[s as usize]["holds"] = json!(60.0);
        let crowd = [row(10.0), row(10.6)].concat();
        let mut game = stand(5, json!({ "goos": 9, "had": 9, "x": x, "to": x, "sides": sides, "queue": [[], []], "far": [[], []], "packs": crowd, "pace": 0.6, "dash": 99.0 }));
        let nearest = |game: &Player, side: i64| game.state()["packs"].as_array().unwrap().iter().filter(|p| p["side"] == side).map(|p| f(&p["at"])).fold(99.0, f64::min);
        for _ in 0..200 { if nearest(&game, 1 - s) > LINE - 1.5 { run(&mut game, 0.05); } }
        assert!(nearest(&game, s) > LINE && nearest(&game, 1 - s) < LINE - 1.0, "gate {s} holds back its own half: {} {}", nearest(&game, s), nearest(&game, 1 - s));
        assert_eq!(game.state()["sides"][s as usize]["open"], json!(true));
        assert!(f(&game.state()["sides"][s as usize]["boards"][0]["at"]) < 8.2, "and its signs come");
        assert_eq!(game.state()["sides"][1 - s as usize]["boards"][0]["at"], json!(8.3), "the other's wait");
        game.act(&json!(["set", { "goos": 900, "cold": 99.0 }])).unwrap();
        for _ in 0..200 { if game.state()["sides"][s as usize]["open"] == true { run(&mut game, 0.05); } }
        let state = game.state();
        assert_eq!(state["sides"][s as usize]["open"], json!(false));
        // (It's stiff at first. Left alone, it asks for a few seconds of throws)
        let stiff = f(&state["sides"][s as usize]["hp"]);
        for _ in 0..16 { game.act(&json!(["set", { "goos": 900, "x": 0.0, "to": 0.0, "cold": 99.0, "packs": [far_pack()] }])).unwrap(); run(&mut game, 1.0); }
        let asks = f(&game.state()["sides"][s as usize]["hp"]);
        assert!(asks < stiff && (900.0 * 1.3 * 2.0..900.0 * 1.3 * 8.0).contains(&asks), "gate {s} asks for {asks} after {stiff}");
    }
}

/// A sign counts for whoever touches it, at any size of squad, in both lanes, and only then.
#[test]
fn a_sign_counts_when_its_touched() {
    for goos in [5_i64, 17, 40, 150] {
        let many = goos.min(40) as f64;
        let edge = (if many < 8.0 { 0.31 } else { 0.31 - (many - 8.0).min(32.0) * 0.0033 }) * many.sqrt() + 0.25 + 0.5;
        for (s, way) in [(0, -1.0), (1, 1.0)] {
            for (near, gain) in [(0.05, 3), (-0.05, 0)] {
                let x = way * (2.42 - edge + near);
                let mut sides = [no_side(), no_side()];
                sides[s] = side(true, 0.0, json!([sign(0.6, 3)]));
                let mut game = stand(1, json!({ "goos": goos, "had": goos, "x": x, "to": x, "cold": 99.0, "sides": sides, "packs": [far_pack()], "queue": [[], []], "far": [[], []] }));
                run(&mut game, 0.3);
                assert_eq!(game.state()["goos"], json!(goos + gain), "{goos} goos at {x}");
            }
        }
    }
}

/// A bad sign lowers the count, how many are drawn, and what they throw. Enough berries turn it good.
#[test]
fn a_bad_sign_is_felt() {
    let begin = |goos: i64, at: f64| stand(1, json!({ "goos": goos, "had": goos, "count": goos, "x": -2.35, "to": -2.35, "sides": [side(true, 0.0, json!([sign(at, -23)])), no_side()], "packs": [far_pack()], "queue": [[], []], "far": [[], []], "slow": 99.0 }));
    for goos in [30, 60, 140] {
        let mut game = begin(goos, 0.6);
        let drawn = |game: &mut Player| { game.items(false).unwrap(); game.scene().unwrap().solids.len() };
        run(&mut game, 2.5);
        let state = game.state();
        // (Its next signs are ones, and may have come by then)
        let now = state["goos"].as_i64().unwrap();
        assert!((goos - 23..goos - 15).contains(&now) && state["lost"] == 23, "{goos} became {now}");
        assert!((f(&state["count"]) - now as f64).abs() < 3.0, "the number under them says {}", state["count"]);
        // (The same moment as if nobody had gone)
        let after = drawn(&mut game);
        game.act(&json!(["set", { "goos": goos, "count": goos }])).unwrap();
        assert!(after + 15 < drawn(&mut game), "{goos}: {after} drawn, and {} before", drawn(&mut game));
    }
    let mut early = begin(60, 18.0);
    while f(&early.state()["sides"][0]["boards"][0]["at"]) > 0.6 { run(&mut early, 0.05); }
    run(&mut early, 0.1);
    assert!(early.state()["goos"].as_i64().unwrap() > 60 && early.state()["lost"] == 0);
}

#[test]
fn signs_bring_help() {
    let take = |what: &str, n: i64| {
        let crowd: Vec<Value> = (0..12).map(|i| pack(i % 2, "a", 16.0 + (i / 2) as f64, (i % 2) as f64 * 1.48 - 0.74, [90; 4])).collect();
        let mut game = stand(1, json!({ "goos": 9, "had": 9, "x": 2.35, "to": 2.35, "cold": 9.0, "sides": [no_side(), side(true, 0.0, json!([{ "at": 0.55, "what": what, "n": n, "fill": 0, "more": 0 }]))], "packs": crowd, "queue": [[], []], "far": [[], []] }));
        run(&mut game, 0.1);
        game.state()
    };
    assert_eq!(take("goos", 12)["goos"], 21);
    assert_eq!(take("double", 2)["goos"], 18);
    assert_eq!(packs(&take("boom", 8)), 4);
    assert!(f(&take("big", 8)["big"]) > 7.0 && f(&take("slow", 6)["slow"]) > 5.0);
}

/// How many of the crowd are left on the bridge, by what they still take.
fn heads(state: &Value) -> i64 { state["packs"].as_array().unwrap().iter().filter_map(|p| p["cells"].as_array()).flatten().filter(|c| f(c) > 0.0).count() as i64 }
fn thing(kind: &str, at: f64, hp: f64) -> Value { json!({ "side": 0, "kind": kind, "at": at, "x": -0.7, "hp": hp, "most": hp, "n": 5, "left": 1 }) }
/// A stand with only these on it, who stay where they are.
fn quiet(state: Value) -> Player {
    let mut game = stand(5, json!({ "goos": 20, "had": 20, "dash": 99.0, "pace": 0.0001, "sides": [no_side(), no_side()], "queue": [[], []], "far": [[], []], "packs": [] }));
    game.act(&json!(["set", state])).unwrap();
    game
}

#[test]
fn a_barrel_bursts_with_all_around_it() {
    let mut game = quiet(json!({ "x": -0.7, "to": -0.7, "packs": [thing("B", 5.0, 3.0), pack(0, "a", 6.0, -0.74, [3; 4]), pack(1, "a", 5.4, 0.74, [3; 4]), pack(1, "a", 12.0, 0.74, [3; 4])] }));
    run(&mut game, 0.5);
    let state = game.state();
    assert!(state["packs"].as_array().unwrap().iter().all(|p| p["kind"] != "B"), "it burst");
    assert!((4..=8).contains(&heads(&state)), "{} left: whoever is far away stays", heads(&state));
    // One that gets to you bursts among your goos
    let mut game = quiet(json!({ "cold": 99.0, "packs": [thing("B", 1.5, 90.0), far_pack()] }));
    run(&mut game, 0.5);
    assert_eq!(game.state()["lost"], json!(4));
}

#[test]
fn a_cage_brings_friends() {
    let mut game = quiet(json!({ "x": -0.7, "to": -0.7, "packs": [thing("F", 5.0, 8.0), far_pack()] }));
    run(&mut game, 2.0);
    assert_eq!((&game.state()["goos"], &game.state()["lost"]), (&json!(25), &json!(0)));
    let mut game = quiet(json!({ "cold": 99.0, "packs": [thing("F", 1.5, 90.0), far_pack()] }));
    run(&mut game, 0.5);
    assert_eq!((&game.state()["goos"], packs(&game.state())), (&json!(20), 1), "one that comes by is only gone");
}

/// Whoever walks through the arch comes out as two, until berries have popped it.
#[test]
fn an_arch_doubles_who_walks_through() {
    for broken in [false, true] {
        let arch = if broken { Value::Null } else { json!({ "hp": 1e6, "most": 1e6, "t": 0.0, "glow": 0.0 }) };
        let mut game = quiet(json!({ "pace": 1.0, "cold": 99.0, "arch": arch, "packs": [pack(0, "r", 9.2, -0.74, [1; 4]), pack(1, "r", 9.2, 0.74, [1; 4])] }));
        run(&mut game, 1.0);
        assert_eq!(heads(&game.state()), if broken { 8 } else { 16 }, "{}", game.state()["packs"]);
    }
    let mut game = quiet(json!({ "arch": { "hp": 10.0, "most": 10.0, "t": 0.0, "glow": 0.0 }, "packs": [far_pack()] }));
    run(&mut game, 2.0);
    assert_eq!(game.state()["arch"], Value::Null);
}

/// Each helper does something about the crowd by itself, over and over.
#[test]
fn helpers_help() {
    for kind in ["arc", "ice", "roll"] {
        let crowd: Vec<Value> = (0..16).map(|i| pack(i % 2, "r", 5.0 + (i / 2) as f64 * 0.52, (i % 2) as f64 * 1.48 - 0.74, [1; 4])).collect();
        let mut game = quiet(json!({ "cold": 99.0, "packs": crowd, "sides": [no_side(), side(true, 0.0, json!([{ "at": 0.55, "what": kind, "n": 2, "fill": 0, "more": 0 }]))], "x": 2.35, "to": 2.35 }));
        run(&mut game, 0.1);
        assert_eq!(game.state()["helpers"][0]["kind"], json!(kind));
        let (mut slowed, mut counts) = (false, vec![64]);
        for _ in 0..180 { game.frame(0.05).unwrap(); let state = game.state(); slowed |= f(&state["slow"]) > 0.0; if heads(&state) < *counts.last().unwrap() { counts.push(heads(&state)); } }
        assert!(if kind == "ice" { slowed && counts.len() == 1 } else { counts.len() > 2 }, "{kind}: {counts:?}");
    }
}

/// Whoever is on the part that folds down falls, and nobody else.
#[test]
fn the_bridge_folds_down() {
    let crowd = [5.0, 8.5, 9.5, 14.0].map(|at| pack(0, "t", at, -0.74, [4; 4]));
    let mut game = quiet(json!({ "cold": 99.0, "fold": 1.0, "packs": crowd }));
    run(&mut game, 0.5);
    assert_eq!(heads(&game.state()), 8);
}

/// A sign that turns counts as what it shows when it's touched.
#[test]
fn a_sign_that_turns_counts_as_it_shows() {
    let mut seen = std::collections::BTreeSet::new();
    for time in [0.2, 1.7] {
        let mut game = quiet(json!({ "time": time, "cold": 99.0, "x": -2.35, "to": -2.35, "packs": [far_pack()], "sides": [side(true, 0.0, json!([{ "at": 0.55, "what": "flip", "n": 6, "fill": 0, "more": 0 }])), no_side()] }));
        run(&mut game, 0.15);
        seen.insert(game.state()["goos"].as_i64().unwrap());
    }
    assert_eq!(seen.into_iter().collect::<Vec<_>>(), [14, 26]);
}

/// A stand with the ladle, with only these signs and rows on it.
fn ladle(goos: i64, gates: [(i64, i64); 3], reds: Value) -> Player {
    let mut game = at_stand(open("hold-the-bridge", 0, 3).unwrap(), LADLE);
    let mut launch = game.state()["launch"].clone();
    launch["gates"] = (0..3).map(|k| json!({ "x": k as f64 * 2.1 - 2.1, "times": gates[k].0, "need": gates[k].1, "most": gates[k].1.max(1), "push": 0, "glow": 0.0 })).collect();
    launch["reds"] = reds;
    launch["queue"] = json!([]);
    launch["left"] = json!(99.0);
    game.act(&json!(["set", { "goos": goos, "had": goos, "launch": launch }])).unwrap();
    game
}
fn red(lane: i64, at: f64, n: i64) -> Value { json!({ "c": lane, "at": at, "n": n, "foe": 0, "acc": 0.0, "quick": false }) }
/// How many of yours are on their way on the bridge, past the signs.
fn runners(state: &Value) -> i64 { state["launch"]["blues"].as_array().unwrap().iter().filter(|b| f(&b["at"]) > 4.8).map(|b| b["n"].as_i64().unwrap()).sum() }

/// A sign makes as many of each goo as it says, and a red one pops it.
#[test]
fn the_ladle_sends_goos_through_signs() {
    for (k, times) in [(0, 2), (1, 0), (2, 5)] {
        let mut game = ladle(20, [(2, 0), (0, 0), (5, 0)], json!([red(0, 29.0, 9999)]));
        let x = k as f64 * 2.1 - 2.1;
        game.act(&json!(["set", { "x": x, "to": x }])).unwrap();
        run(&mut game, 4.0);
        let launch = game.state()["launch"].clone();
        let past: Vec<i64> = launch["blues"].as_array().unwrap().iter().filter(|b| f(&b["at"]) > 4.8).map(|b| b["n"].as_i64().unwrap()).collect();
        assert!(if times == 0 { past.is_empty() } else { past.len() > 8 && past.iter().all(|n| *n == times) }, "x{times}: {past:?}");
    }
}

/// A rope lets nobody through until as many have pushed as it says, and then all of them at once.
#[test]
fn a_rope_snaps_when_enough_push() {
    let mut game = ladle(20, [(2, 0), (6, 10), (2, 0)], json!([red(0, 29.0, 9999)]));
    let mut most = 0;
    for _ in 0..80 {
        run(&mut game, 0.05);
        let state = game.state();
        if state["launch"]["gates"][1]["need"] == 0 { most = runners(&state); break; }
        assert_eq!(runners(&state), 0);
    }
    assert_eq!(most, 60);
}

/// They meet one for one: whoever is more goes on with those who are left.
#[test]
fn the_ladles_goos_meet_the_crowd_one_for_one() {
    for (reds, blues) in [(12, 20), (20, 12), (120, 90)] {
        let mut game = ladle(20, [(0, 0); 3], json!([{ "c": 2, "at": 15.0, "n": reds, "foe": blues, "acc": 0.0, "quick": false }, red(0, 29.0, 9999)]));
        for _ in 0..200 { run(&mut game, 0.05); let l = &game.state()["launch"]; if l["reds"].as_array().unwrap().iter().all(|r| f(&r["foe"]) == 0.0) { break; } }
        let state = game.state();
        let left: i64 = state["launch"]["reds"].as_array().unwrap().iter().filter(|r| r["c"] == 2).map(|r| r["n"].as_i64().unwrap()).sum();
        assert_eq!((left, runners(&state)), ((reds - blues).max(0), (blues - reds).max(0)));
    }
}

/// Whoever gets to the ladle takes a goo each. Berries stop some of them, and when nobody is left it's lost, and can go on.
#[test]
fn the_crowd_takes_the_ladles_goos() {
    let mut game = ladle(20, [(0, 0); 3], json!([red(0, 1.4, 9), red(4, 29.0, 9999)]));
    run(&mut game, 0.7);
    let state = game.state();
    let (goos, lost) = (state["goos"].as_i64().unwrap(), state["lost"].as_i64().unwrap());
    assert!(goos == 20 - lost && (5..=9).contains(&lost), "{lost} lost of 20, {goos} left");
    let mut game = ladle(20, [(0, 0); 3], json!([red(2, 1.4, 200), red(4, 6.0, 9)]));
    run(&mut game, 1.5);
    assert_eq!((&game.state()["phase"], &game.state()["goos"]), (&json!("lost"), &json!(0)));
    press_spot(&mut game, "up");
    let state = game.state();
    assert!(state["phase"] == "run" && state["goos"].as_i64().unwrap() > 5);
    assert!(state["launch"]["reds"].as_array().unwrap().iter().all(|r| f(&r["at"]) > 12.0), "there's room again");
}

/// The stand where the squad runs, with only these things ahead of it and the last crowd behind them.
fn running(goos: i64, x: f64, way: Value) -> Player {
    let mut game = at_stand(open("hold-the-bridge", 0, 3).unwrap(), RUN);
    let mut charge = game.state()["charge"].clone();
    let mut way: Vec<Value> = way.as_array().unwrap().clone();
    way.push(json!({ "kind": "last", "at": 90.0, "n": 50, "most": 50, "acc": 0.0 }));
    charge["way"] = json!(way);
    charge["last"] = json!(50);
    game.act(&json!(["set", { "goos": goos, "had": goos, "count": goos, "x": x, "to": x, "charge": charge }])).unwrap();
    game
}
fn sign_says(op: &str, n: i64, need: i64) -> Value { json!({ "op": op, "n": n, "need": need, "most": need }) }

/// The squad gets what the sign it runs through says, and nothing of the other.
#[test]
fn a_run_goes_through_one_of_two_signs() {
    for (op, n, after) in [("+", 7, 27), ("-", 5, 15), ("x", 3, 60), ("-", 90, 0)] {
        for side in [-1.4, 1.4] {
            let (this, other) = (sign_says(op, n, 0), sign_says("+", 1000, 0));
            let (left, right) = if side < 0.0 { (this, other) } else { (other, this) };
            let mut game = running(20, side, json!([{ "kind": "pair", "at": 3.0, "left": left, "right": right, "slide": false }]));
            run(&mut game, 1.2);
            let state = game.state();
            assert_eq!((&state["goos"], &state["phase"]), (&json!(after), &json!(if after > 0 { "run" } else { "lost" })), "{op}{n} at {side}");
        }
    }
}

/// A rope holds the squad until it's pushed away. That costs goos, fewer of them for a bigger squad, and then the sign counts.
#[test]
fn a_rope_holds_a_run() {
    let begin = |goos: i64| {
        let rope = sign_says("x", 2, 60);
        let mut game = running(goos, 1.4, json!([{ "kind": "pair", "at": 2.0, "left": sign_says("+", 1, 0), "right": rope, "slide": false }]));
        let mut held = 0;
        for _ in 0..200 { run(&mut game, 0.05); let state = game.state(); if state["charge"]["way"].as_array().unwrap().len() == 1 { break; } held += i32::from(state["charge"]["held"] == true); }
        run(&mut game, 1.0);
        (held, game.state()["lost"].as_i64().unwrap(), game.state()["goos"].as_i64().unwrap())
    };
    let (few, many) = (begin(20), begin(120));
    assert!(few.0 > many.0 * 3 && few.1 > many.1, "{few:?} {many:?}");
    assert!(few.2 < 20 && many.2 > 220, "it's worth it for many, and not for a few: {few:?} {many:?}");
}

/// Rocks pop only who runs into them, and a crowd takes one goo each, but only on its own side.
#[test]
fn what_is_in_the_way_can_be_dodged() {
    for (thing, hit, clear) in [(json!({ "kind": "rocks", "at": 3.0, "xs": [-1.8], "slide": false }), -1.8, 1.6), (json!({ "kind": "reds", "at": 3.0, "side": 1, "n": 9 }), 1.4, -1.4)] {
        let lost = |x: f64| { let mut game = running(20, x, json!([thing])); run(&mut game, 1.2); game.state()["lost"].as_i64().unwrap() };
        assert_eq!(lost(clear), 0, "{thing}");
        assert!(if thing["kind"] == "reds" { lost(hit) == 9 } else { (4..20).contains(&lost(hit)) }, "{} lost to {thing}", lost(hit));
    }
}

/// The last crowd is met one for one, and what's left over decides the stars.
#[test]
fn the_last_crowd_is_met_one_for_one() {
    for (goos, stars) in [(80, 3), (65, 2), (52, 1), (40, 0)] {
        let mut game = running(goos, 0.0, json!([]));
        let mut charge = game.state()["charge"].clone();
        charge["d"] = json!(86.0);
        game.act(&json!(["set", { "charge": charge }])).unwrap();
        run(&mut game, 8.0);
        let state = game.state();
        assert_eq!((&state["goos"], &state["phase"]), (&json!((goos - 50).max(0)), &json!(if stars > 0 { "won" } else { "lost" })));
        if stars > 0 { assert_eq!(state["stars"], json!(stars)); continue; }
        press_spot(&mut game, "up");
        game.act(&json!(["set", { "brain": [0.0, 0.0] }])).unwrap();
        run(&mut game, 8.0);
        assert_eq!((&game.state()["phase"], &game.state()["stars"]), (&json!("won"), &json!(1)), "it goes on from there");
    }
}

/// The demo plays the stand with the ladle and the one where the squad runs like any other, up to their cards.
#[test]
fn a_demo_plays_the_new_stands() {
    for n in [LADLE, RUN] {
        let mut game = open("hold-the-bridge", 0, 5).unwrap();
        game.set_demo(true);
        run(&mut game, 0.1);
        game.act(&json!(["set", { "talk": [], "trek": map_of(n, 0) }])).unwrap();
        let mut won = false;
        for _ in 0..140 { run(&mut game, 1.0); let state = game.state(); won |= state["phase"] == "won" && state["trek"]["level"] == n; if won { break; } }
        assert!(won, "stand {n}");
    }
}

/// A game from when a land had six stands keeps every star, and goes on at the same stand, whose number is another now.
#[test]
fn a_game_with_fewer_stands_goes_on() {
    for (level, now) in [(3, 3), (4, 5), (9, 11), (24, 32), (30, 38)] {
        let mut game = at_stand(open("hold-the-bridge", 0, 3).unwrap(), 5);
        let mut saved: Value = serde_json::from_str(&game.save()).unwrap();
        let stars: Vec<i64> = (0..level).map(|i| i % 3 + 1).collect();
        let state = saved["state"].as_object_mut().unwrap();
        state.remove("per");
        state["trek"] = json!({ "screen": "map", "page": 0, "level": level, "reached": level + 1, "stars": stars, "day": 0 });
        state["told"] = json!(["s1", format!("s{}", level.min(24)), "end"]);
        assert!(game.restore(&saved.to_string()).unwrap());
        run(&mut game, 0.1);
        let state = game.state();
        assert_eq!((&state["trek"]["level"], &state["told"][1]), (&json!(now), &json!(format!("s{}", now.min(STANDS)))));
        let after = state["trek"]["stars"].as_array().unwrap();
        for (i, star) in stars.iter().enumerate() { let n = i as i64 + 1; let place = if n > 24 { n + 8 } else { squad_stand(n) }; assert_eq!(after[place as usize - 1], json!(star), "stand {n}"); }
        assert_eq!(after.iter().map(|s| s.as_i64().unwrap()).sum::<i64>(), stars.iter().sum::<i64>());
        assert!(state["trek"]["reached"].as_i64().unwrap() > now);
    }
}

/// The demo shows all three lanes: it turns gates, takes signs, and holds the middle.
#[test]
fn a_demo_uses_every_lane() {
    let mut game = open("hold-the-bridge", 0, 5).unwrap();
    game.set_demo(true);
    let (mut seconds, mut opened) = ([0; 3], [false; 2]);
    for _ in 0..110 {
        run(&mut game, 1.0);
        let state = game.state();
        if state["phase"] != "run" || state["trek"]["screen"] == "map" { continue; }
        let x = f(&state["x"]);
        seconds[if x < -1.55 { 0 } else if x > 1.55 { 2 } else { 1 }] += 1;
        for s in 0..2 { opened[s] |= state["sides"][s]["open"] == true; }
    }
    println!("{seconds:?} seconds in each lane");
    assert!(seconds.iter().all(|s| *s >= 5) && opened == [true; 2], "{seconds:?} {opened:?}");
}

/// However many shapes the packs take, all of it is still drawn.
#[test]
fn every_shape_of_pack_is_drawn() {
    let mut game = stand(1, json!({ "slow": 999.0, "goos": 200, "had": 200 }));
    let flying: Vec<Value> = ["goo", "b", "a", "t", "shield", "mine"].map(|what| json!({ "x": 0.0, "at": 8.0, "what": what, "t": 0.0, "way": 1.0 })).to_vec();
    for i in 0..64_i64 {
        let crowd: Vec<Value> = (0..80_i64).map(|r| {
            let cells = [0, 1, 2, 3].map(|c| (i * 7919 + r * 104_729 + c * 1_299_709 + i * r * c) / 11 % 4 + i64::from(c == r % 4));
            pack(r % 2, ["r", "q", "b", "a", "t", "s"][((i + r) % 6) as usize], 6.0 + (r / 2) as f64 * 0.6, (r % 2) as f64 * 1.48 - 0.74, cells)
        }).collect();
        game.act(&json!(["set", { "packs": crowd, "queue": [[], []], "far": [[], []], "shots": [], "flung": flying }])).unwrap();
        game.frame(0.02).unwrap();
        game.items(false).unwrap();
        assert!(game.scene().unwrap().solids.len() > 300);
    }
}

/// A game kept from when it had three walls begins its stand again, with its stars.
#[test]
fn an_older_game_goes_on() {
    let mut game = stand(5, json!({}));
    let (stars, told) = (game.state()["trek"]["stars"].clone(), game.state()["told"].clone());
    let mut saved: Value = serde_json::from_str(&game.save()).unwrap();
    let state = saved["state"].as_object_mut().unwrap();
    for name in ["sides", "packs", "queue", "leaps", "count", "news", "had", "lost", "ends", "firsts", "runs", "threw", "ats"] { state.remove(name); }
    state.extend(json!({ "walls": 2, "ranks": [], "queue": [["r", "", 0.6]], "gates": [], "boards": [], "shots": [] }).as_object().unwrap().clone());
    assert!(game.restore(&saved.to_string()).unwrap());
    game.items(false).unwrap();
    run(&mut game, 1.0);
    let state = game.state();
    assert_eq!((&state["trek"]["level"], &state["trek"]["stars"], &state["told"], &state["phase"]), (&json!(6), &stars, &told, &json!("run")));
    assert!(packs(&state) > 10);
}

/// Whoever stays in the shadow loses goos, each taking one off the king, and whoever leaves it can hit him twice as hard for a while.
#[test]
fn a_king_who_misses_is_dizzy() {
    for bridge in 0..4 {
        let begin = |x: f64| {
            let king = json!({ "side": 0, "kind": "K", "at": 15.0, "x": 0.0, "hp": 1000.0, "most": 1000.0, "left": 1 });
            let mut game = stand(6 * (bridge + 1), json!({ "packs": [king], "queue": [[], []], "far": [[], []], "king_on": 1, "sides": [no_side(), no_side()], "goos": 70, "had": 70, "x": x, "to": x, "load": -99.0, "blow": { "left": 0.2, "lanes": [1] } }));
            run(&mut game, 0.3);
            game.state()
        };
        let (stayed, left) = (begin(0.0), begin(-2.35));
        assert_eq!((&stayed["goos"], f(&stayed["packs"][0]["hp"]), f(&stayed["dizzy"])), (&json!(56), 986.0, 0.0));
        assert!(left["goos"] == 70 && f(&left["dizzy"]) > 2.0);
        assert_eq!(f(&stayed["cold"]) > 0.0, bridge == 2, "only the third is cold");
    }
}

/// Everybody who speaks has a look, and every stand's story is one of a stand there is.
#[test]
fn the_story_is_whole() {
    let data: Value = serde_json::from_str(&read("hold-the-bridge", "game.json")).unwrap();
    for (part, lines) in data["content"]["tale"].as_object().unwrap() {
        assert!(part == "end" || part[1..].parse::<i64>().is_ok_and(|n| (1..=STANDS).contains(&n)), "{part}");
        for line in lines.as_array().unwrap() { assert!(data["content"]["people"][line[0].as_str().unwrap()].is_object(), "{line}"); }
    }
    assert_eq!(data["content"]["stands"].as_array().unwrap().len(), STANDS as usize);
}

#[test]
#[ignore = "It prints how every stand goes, for tuning them"]
fn prints_how_each_stand_goes() {
    let set = |name: &str, or: usize| std::env::var(name).ok().and_then(|n| n.parse().ok()).unwrap_or(or);
    let (from, to) = (set("FROM", 1), set("TO", STANDS as usize));
    // At each of these paces, times the stand's own, how it went for each of them: stars, goos lost of those there were, and seconds
    let paces: Vec<f64> = std::env::var("PACES").unwrap_or("0.8,1,1.25".into()).split(',').map(|p| p.parse().unwrap()).collect();
    let whos = [("careful", CAREFUL), ("p1", Who::Like(0.0)), ("p2", Who::Like(1.7)), ("p3", Who::Like(3.1)), ("p4", Who::Like(4.9)), ("p5", Who::Like(0.9)), ("p6", Who::Like(2.4)), ("p7", Who::Like(4.0)), ("p8", Who::Like(5.6)), ("casual", CASUAL), ("middle", Who::Stays(0.0)), ("left", Who::Stays(-2.35)), ("right", Who::Stays(2.35))];
    let whos = &whos[..set("WHO", 2)];
    let all: Vec<(usize, usize, f64)> = (from..=to).flat_map(|n| (0..whos.len()).flat_map(move |w| [n].map(|n| (n, w)))).flat_map(|(n, w)| paces.iter().map(move |p| (n, w, *p))).collect();
    let said = many(all.len(), |i| {
        let (n, w, pace) = all[i];
        let (end, time) = play(n as i64, pace, whos[w].1);
        if end["phase"] == "won" { format!("{}* {:>3}/{:<3} {time:>3}s", end["stars"], end["lost"], end["had"]) } else { format!("x {:>3} left {time:>3}s", end["packs"].as_array().unwrap().len() + end["queue"][0].as_array().unwrap().len() + end["queue"][1].as_array().unwrap().len()) }
    });
    for (row, line) in said.chunks(paces.len()).enumerate() { println!("{:>2} {:<8}{}", from + row / whos.len(), whos[row % whos.len()].0, line.join(" | ")); }
}

#[test]
#[ignore = "It prints how long the script takes with a full bridge"]
fn prints_how_quick_it_is() {
    for rows in [10, 30, 46] {
        let kinds = ["r", "b", "a", "t", "q"];
        let packs: Vec<Value> = (0..rows * 2).map(|i| json!({ "side": i % 2, "kind": kinds[i / 8 % 5], "at": 6.0 + (i / 2) as f64 * 0.55, "x": (i % 2) as f64 * 1.48 - 0.74, "cells": [5e6, 5e6, 5e6, 5e6], "left": 4 })).collect();
        let mut game = at_stand(open("hold-the-bridge", 0, 1).unwrap(), squad_stand(9));
        game.act(&json!(["set", { "goos": 600, "had": 600, "slow": 999.0, "queue": [[], []], "far": [[], []], "waves": 3, "packs": packs }])).unwrap();
        let mut times = |draw: bool| {
            let mut all: Vec<f64> = (0..60).map(|_| { let at = std::time::Instant::now(); if draw { game.items(false).unwrap(); } else { game.frame(0.033).unwrap(); } at.elapsed().as_secs_f64() * 1000.0 }).collect();
            all.sort_by(f64::total_cmp);
            all[15]
        };
        println!("{rows} rows: step {:.2} draw {:.2} ms", times(false), times(true));
    }
}
