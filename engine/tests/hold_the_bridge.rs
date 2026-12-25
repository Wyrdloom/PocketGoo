//! Hold the Bridge: somebody who chooses well holds every bridge, and nobody does who stays in one place.

mod common;
use common::*;
use fabric_engine_web::Player;
use serde_json::{Value, json};

const STANDS: i64 = 24;

/// A level, with its story told, begun from the map.
fn at_stand(mut game: Player, n: i64) -> Player {
    let told: Vec<String> = (1..=STANDS).flat_map(|i| [format!("s{i}"), format!("w{i}")]).chain(["end".into()]).collect();
    game.act(&json!(["set", { "told": told, "talk": [], "trek": map_of(n, (n - 1).min(STANDS - 1) / 6) }])).unwrap();
    press_spot(&mut game, "play");
    assert_eq!(game.state()["trek"]["level"], json!(n));
    game
}

fn f(value: &Value) -> f64 { value.as_f64().unwrap_or(0.0) }

/// Where somebody stands who watches the crowd, takes signs while it's quiet, and breaks a gate when there's time for it.
fn wise(state: &Value, was: f64) -> f64 {
    let lane = |x: f64| if x < -1.62 { 0 } else if x > 1.62 { 2 } else { 1 };
    if let Some(lanes) = state["blow"]["lanes"].as_array() {
        if lanes.iter().any(|l| l == lane(was)) { return ([1, 2, 0].into_iter().find(|l| !lanes.contains(&json!(l))).unwrap() - 1) as f64 * 2.35; }
        return was;
    }
    let ranks = state["ranks"].as_array().unwrap();
    let Some(first) = ranks.first() else { return was };
    if first["kind"] == "K" || first["kind"] == "C" { return 0.0; }
    let does = f(&state["goos"]) * f(&state["power"]) * 4.0;
    let at = f(&first["at"]);
    let time = (at.min(9.0) - 5.5 + (at - 9.0).max(0.0) * 0.45) / if first["kind"] == "q" { 1.6 } else { 0.95 } / f(&state["pace"]) / if f(&state["surge"]) > 0.0 { 1.5 } else { 1.0 };
    // Signs or a gate, whichever brings more goos a second, while there's time for it
    let (goos, gate, left) = (f(&state["goos"]), &state["gates"][state["gate"].as_u64().unwrap() as usize], lane(was) == 0);
    let takes = (f(&gate["hp"]) / does).max(0.1);
    let bring = gate["gift"].as_str().unwrap().parse().unwrap_or(goos * 0.4);
    let signs = f(&state["sign"]).max((goos / 30.0).floor()) * 2.3;
    let row = state["row"].as_i64().unwrap();
    if takes < time - 1.0 && (bring / (takes + 0.6) > signs || (f(&state["latch"]) > 0.0 && time < 4.0)) && !(left && (1..6).contains(&row) && time > 2.0) { return 2.35; }
    if time > if left { 1.5 } else { 2.6 } { return -2.35; }
    let x = f(&state["x"]);
    (0..7).filter_map(|c| {
        let near = ranks.iter().take(6).find(|r| f(&r["cells"][c]) > 0.0)?;
        let at = (c as f64 - 3.0) * 0.42;
        Some((f(&near["at"]) * 1.4 + (at - x).abs(), at))
    }).min_by(|a, b| a.0.total_cmp(&b.0)).map_or(0.0, |(_, at)| at.clamp(-0.84, 0.84))
}

/// Plays a level until it's over. `at` says where to stand, every so many seconds, and a hand goes there no quicker than it can.
fn play(n: i64, harder: f64, every: f32, at: impl Fn(&Value, f64) -> f64) -> (Value, f32) {
    let mut game = open("hold-the-bridge", 0, n as u64).unwrap();
    game.act(&json!(["set", { "harder": harder }])).unwrap();
    let mut game = at_stand(game, n);
    let (mut x, mut to, mut time, mut next) = (0.0, 0.0, 0.0, 0.0);
    while time < 240.0 {
        let state = game.state();
        if state["phase"] != "run" { return (state, time); }
        if time >= next { to = at(&state, x); next += every; }
        x += (to - x).clamp(-1.2, 1.2);
        game.act(&json!(["set", { "to": x }])).unwrap();
        for _ in 0..4 { game.frame(0.05).unwrap(); }
        time += 0.2;
    }
    panic!("stand {n} never ends: {}", game.state());
}
/// Somebody who looks up only now and then, and never quite stands where they mean to.
fn casual(state: &Value, was: f64) -> f64 { wise(state, was) + (f(&state["time"]) * 7.0).sin() * 0.35 }

#[test]
fn every_stand_can_be_held_with_all_its_walls() {
    for (i, (end, time)) in many(STANDS as usize, |i| play(i as i64 + 1, 1.0, 0.2, wise)).iter().enumerate() {
        assert_eq!((&end["phase"], &end["walls"], &end["stars"]), (&json!("won"), &json!(3), &json!(3)), "stand {}", i + 1);
        assert!((30.0..110.0).contains(time), "stand {} takes {time} seconds", i + 1);
    }
}

#[test]
fn long_nights_can_be_held_too() {
    let nights: Vec<i64> = (STANDS + 1..=STANDS + 40).step_by(one_in(8) as usize).collect();
    for (end, n) in many(nights.len(), |i| (play(nights[i], 1.0, 0.2, wise).0, nights[i])) { assert_eq!(end["phase"], "won", "stand {n}"); }
}

/// It takes all three lanes: nobody wins by staying in one, from the first bridge to the last.
#[test]
fn nobody_wins_by_standing_still() {
    let all: Vec<(i64, f64)> = [1, 8, 16, 24].into_iter().flat_map(|n| [0.0, -2.35, 2.35].map(|x| (n, x))).collect();
    for (end, (n, x)) in many(all.len(), |i| { let (n, x) = all[i]; (play(n, 1.0, 9.0, move |_, _| x).0, all[i]) }) { assert_eq!(end["phase"], "lost", "stand {n} is won at {x}"); }
}

fn stand(n: i64, state: Value) -> Player {
    let mut game = at_stand(open("hold-the-bridge", 0, 3).unwrap(), n);
    game.act(&json!(["set", state])).unwrap();
    game
}
fn run(game: &mut Player, seconds: f32) { for _ in 0..(seconds / 0.05).round() as usize { game.frame(0.05).unwrap(); } }
fn row(at: f64, takes: f64) -> Value { json!({ "kind": "r", "at": at, "cells": vec![takes; 7], "left": 7, "size": 1.0, "tough": takes }) }

/// A wall takes those in front down with it. After the last one it goes on from there, for one star.
#[test]
fn a_wall_that_falls_gives_room_and_the_last_one_isnt_the_end() {
    let crowd = || json!([row(1.75, 5e6), row(2.5, 5e6), row(9.0, 1.0)]);
    let mut game = stand(5, json!({ "ranks": crowd(), "queue": [], "goos": 7 }));
    run(&mut game, 0.2);
    let state = game.state();
    assert_eq!((&state["walls"], state["ranks"].as_array().unwrap().len(), &state["phase"]), (&json!(2), 1, &json!("run")));
    assert!(f(&state["ranks"][0]["at"]) > 10.0, "there's room again");
    game.act(&json!(["set", { "ranks": crowd(), "walls": 1 }])).unwrap();
    run(&mut game, 1.5);
    assert_eq!(game.state()["phase"], "lost");
    press_spot(&mut game, "up");
    let state = game.state();
    assert_eq!((&state["phase"], &state["walls"], &state["goos"]), (&json!("run"), &json!(3), &json!(17)));
    game.act(&json!(["set", { "ranks": [row(14.0, 1.0)], "goos": 90 }])).unwrap();
    let mut x = -0.9;
    while game.state()["phase"] == "run" { game.act(&json!(["set", { "to": x }])).unwrap(); run(&mut game, 0.5); x = -x; }
    assert_eq!((&game.state()["phase"], &game.state()["stars"], &game.state()["trek"]["stars"][4]), (&json!("won"), &json!(1), &json!(1)));
}

/// A stand that was lost is a little easier each time, until it's won or another is played.
#[test]
fn a_lost_stand_gets_easier() {
    let lose = |game: &mut Player| { game.act(&json!(["set", { "ranks": [row(1.7, 5e6)], "walls": 1 }])).unwrap(); run(game, 1.3); };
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

#[test]
fn signs_and_gates_bring_help() {
    // Six signs in a row: the last one brings three times as much
    let mut game = stand(1, json!({ "ranks": [row(34.0, 5e6)], "queue": [], "x": -2.35, "to": -2.35, "goos": 1, "latch": 0, "boards": [], "next_sign": 0.0 }));
    while game.state()["row"].as_i64().unwrap() < 6 { run(&mut game, 0.05); }
    assert_eq!(game.state()["goos"], 1 + 5 + 3);
    let open_gate = |gift: &str, walls: i64| {
        let mut game = stand(1, json!({ "ranks": (0..12).map(|i| row(16.0 + i as f64, 5e6)).collect::<Vec<_>>(), "queue": [], "x": 2.35, "to": 2.35, "goos": 9, "walls": walls, "gate": 0, "gates": [{ "hp": 20.0, "most": 20.0, "gift": gift }] }));
        while game.state()["gate"] == 0 { run(&mut game, 0.05); }
        game.state()
    };
    assert_eq!(open_gate("12", 3)["goos"], 21);
    assert_eq!(open_gate("big", 3)["power"], 2);
    assert_eq!(open_gate("double", 3)["goos"], 18);
    assert_eq!(open_gate("wall", 1)["walls"], 2);
    assert_eq!(open_gate("boom", 3)["ranks"].as_array().unwrap().len(), 3);
    assert!(f(&open_gate("sticky", 3)["sticky"]) > 7.0);
}

/// The little gate holds the signs until throws open it. A red sign takes goos, unless enough throws hit it on its way.
#[test]
fn a_red_sign_turns_good_when_its_hit() {
    let begin = |latch: i64, goos: i64, board: Value| stand(1, json!({ "ranks": [row(34.0, 5e6)], "queue": [], "x": -2.35, "to": -2.35, "goos": goos, "latch": latch, "boards": [board], "next_sign": 9.0 }));
    let red = |at: f64| json!({ "at": at, "n": -8, "most": 8 });
    let mut late = begin(0, 20, red(0.9));
    run(&mut late, 0.4);
    assert_eq!(late.state()["goos"], 12);
    let mut alone = begin(0, 3, red(0.9));
    run(&mut alone, 0.4);
    assert_eq!(alone.state()["goos"], 1, "one always stays");
    let mut early = begin(0, 20, red(18.0));
    run(&mut early, 5.4);
    assert_eq!(early.state()["goos"], 28);
    let mut shut = begin(6, 20, json!({ "at": 5.5, "n": 1, "most": 0 }));
    run(&mut shut, 0.3);
    assert_eq!(shut.state()["boards"][0]["at"], 5.5);
    run(&mut shut, 2.5);
    assert_eq!((&shut.state()["latch"], &shut.state()["goos"]), (&json!(0), &json!(21)));
}

/// There's always another gate, and a crowd that's far away runs, so nobody ever waits for either.
#[test]
fn it_never_goes_quiet() {
    let mut game = stand(3, json!({ "gate": 4, "x": 2.35, "to": 2.35, "goos": 5000, "ranks": [row(34.0, 5e6)], "queue": [] }));
    run(&mut game, 4.0);
    let state = game.state();
    assert!(state["gate"].as_i64().unwrap() >= 6 && state["gates"].as_array().unwrap().len() as i64 >= state["gate"].as_i64().unwrap() + 6);
    let at = f(&state["ranks"][0]["at"]);
    assert!(at < 18.0, "still {at} away");
}

/// Whoever stands within two columns of a goo hits it, however empty the column straight ahead is.
#[test]
fn throws_find_who_is_left() {
    for (column, x) in [(0, -0.5), (6, 1.55), (3, 0.0), (6, 0.5), (1, 0.4)] {
        for at in [4.0, 12.0] {
            let mut cells = vec![0.0; 7];
            cells[column] = 1.0;
            let one = json!({ "kind": "r", "at": at, "cells": cells, "left": 1, "size": 1.0, "tough": 1.0 });
            let mut game = stand(1, json!({ "ranks": [one, row(20.0, 5e6)], "queue": [], "goos": 40, "x": x, "to": x }));
            run(&mut game, 0.9);
            assert!(f(&game.state()["ranks"][0]["at"]) > 12.5, "column {column} from {x}, {at} away");
        }
    }
}

/// The demo shows all three lanes: it opens the little gate, takes signs, breaks gates, and holds the middle.
#[test]
fn a_demo_uses_every_lane() {
    let mut game = open("hold-the-bridge", 0, 5).unwrap();
    game.set_demo(true);
    let (mut seconds, mut signs) = ([0; 3], 0);
    for _ in 0..110 {
        for _ in 0..20 { game.frame(0.05).unwrap(); }
        let state = game.state();
        if state["phase"] != "run" || state["trek"]["screen"] == "map" { continue; }
        let x = f(&state["x"]);
        seconds[if x < -1.62 { 0 } else if x > 1.62 { 2 } else { 1 }] += 1;
        signs = signs.max(state["row"].as_i64().unwrap());
    }
    println!("{seconds:?} seconds in each lane, {signs} signs in a row");
    assert!(seconds.iter().all(|s| *s >= 5) && signs >= 3, "{seconds:?} {signs}");
}

/// Every throw does something: it pops one goo or knocks at one hat, and none goes past somebody who stands in its way.
#[test]
fn no_throw_goes_through_a_goo() {
    for (n, goos) in [(1, 4), (7, 40), (13, 150), (24, 600)] {
        let mut game = stand(n, json!({ "goos": goos, "sticky": 99.0 }));
        let mut met = 0;
        for i in 0..160 {
            let x = [-1.0, 0.3, 1.2, -0.4][i / 40];
            game.act(&json!(["set", { "to": x }])).unwrap();
            game.frame(0.05).unwrap();
            let state = game.state();
            for shot in state["shots"].as_array().unwrap() {
                let (x, at) = (f(&shot["x"]), f(&shot["at"]));
                let column = (x / 0.42 + 3.0).round().clamp(0.0, 6.0) as usize;
                for rank in state["ranks"].as_array().unwrap() {
                    let Some(cells) = rank["cells"].as_array() else { continue };
                    met += 1;
                    assert!(f(&cells[column]) <= 0.0 || f(&rank["at"]) > at, "stand {n}: a throw at {at} went past one at {}", rank["at"]);
                }
            }
        }
        assert!(met > 100);
    }
    // One throw at a time: a plain goo is gone with one, and a hat takes one of its own
    for (takes, throws) in [(1, 1), (2, 2), (3, 3), (5, 5)] {
        let one = json!({ "kind": "a", "at": 9.0, "cells": [0, 0, 0, takes, 0, 0, 0], "left": 1, "size": 1.0 });
        let shot = json!({ "x": 0.0, "at": 7.0, "power": 1.0, "lane": 1, "from": 0.0, "aim": -1 });
        let mut game = stand(1, json!({ "ranks": [one, row(30.0, 5e6)], "queue": [], "cold": 99.0 }));
        for k in 1..=throws {
            assert_eq!(game.state()["ranks"].as_array().unwrap().len(), 2, "{takes} after {}", k - 1);
            game.act(&json!(["set", { "shots": [shot] }])).unwrap();
            run(&mut game, 0.15);
        }
        assert_eq!(game.state()["ranks"].as_array().unwrap().len(), 1, "{takes}");
    }
}

/// However many shapes the rows take, more than the engine keeps, all of it is still drawn.
#[test]
fn every_shape_of_row_is_drawn() {
    let mut game = stand(1, json!({ "sticky": 999.0, "goos": 200, "power": 3 }));
    let flung = |what: &str| json!({ "x": 0.0, "at": 8.0, "what": what, "t": 0.0, "way": 1.0 });
    let flying: Vec<Value> = ["goo", "b", "a", "t", "shield"].map(flung).to_vec();
    for i in 0..64 {
        let ranks: Vec<Value> = (0..40).map(|r| {
            let cells: Vec<i64> = (0..7).map(|c| ((i * 7919 + r * 104_729 + c * 1_299_709 + i * r * c) / 11 % 4) as i64).collect();
            let kind = ["r", "q", "b", "a", "t", "s"][(i + r) % 6];
            json!({ "kind": kind, "at": 6.0 + r as f64 * 0.6, "cells": cells, "left": 7, "size": 1.0 })
        }).collect();
        game.act(&json!(["set", { "ranks": ranks, "queue": [], "shots": [], "flung": flying }])).unwrap();
        game.frame(0.02).unwrap();
        game.items(false).unwrap();
        assert!(game.scene().unwrap().solids.len() > 300);
    }
}

/// A captain takes throws from anywhere in the middle, and breaks a wall like anybody else.
#[test]
fn a_captain_walks_with_the_crowd() {
    let captain = |at: f64, hp: f64| json!({ "ranks": [{ "kind": "C", "at": at, "hp": hp, "most": hp, "left": 1 }, row(at + 2.0, 1e6)], "queue": [], "goos": 30, "x": 0.8, "to": 0.8 });
    let mut game = stand(5, captain(10.0, 60.0));
    run(&mut game, 1.5);
    assert_eq!(game.state()["ranks"].as_array().unwrap().len(), 1, "he's beaten");
    let mut game = stand(5, captain(2.5, 1e6));
    run(&mut game, 0.3);
    assert_eq!(game.state()["walls"], 2);
}

/// A game kept from before there were red signs goes on, with its stars.
#[test]
fn an_older_game_goes_on() {
    let mut game = stand(5, json!({}));
    let stars = game.state()["trek"]["stars"].clone();
    let mut saved: Value = serde_json::from_str(&game.save()).unwrap();
    // (And one from before the crowd ran)
    let mut newer = saved.clone();
    for name in ["pace", "load", "thrown"] { newer["state"].as_object_mut().unwrap().remove(name); }
    assert!(stand(5, json!({})).restore(&newer.to_string()).unwrap());
    for name in ["rush", "surge", "waves", "pace", "load", "thrown", "boards", "latch", "most_latch", "reds", "made", "boost", "flung", "dealt", "deal", "title"] { saved["state"].as_object_mut().unwrap().remove(name); }
    saved["state"]["signs"] = json!([5.0, 9.0]);
    assert!(game.restore(&saved.to_string()).unwrap());
    run(&mut game, 1.0);
    assert_eq!((&game.state()["trek"]["level"], &game.state()["trek"]["stars"]), (&json!(5), &stars));
}

/// Whoever stays in the shadow loses goos, and whoever leaves it can hit the king twice as hard for a while.
#[test]
fn a_king_who_misses_is_dizzy() {
    for bridge in 0..4 {
        let begin = |x: f64| {
            let king = json!({ "kind": "K", "at": 15.0, "hp": 1e6, "most": 1e6, "left": 1 });
            let mut game = stand(6 * (bridge + 1), json!({ "ranks": [king], "queue": [], "goos": 70, "x": x, "to": x, "blow": { "left": 0.2, "lanes": [1] } }));
            run(&mut game, 0.3);
            game.state()
        };
        let (stayed, left) = (begin(0.0), begin(-2.35));
        assert_eq!((&stayed["goos"], f(&stayed["dizzy"])), (&json!(60), 0.0));
        assert!(f(&left["goos"]) >= 70.0 && f(&left["dizzy"]) > 2.0);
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
    let from: usize = std::env::var("FROM").ok().and_then(|n| n.parse().ok()).unwrap_or(1);
    let to: usize = std::env::var("TO").ok().and_then(|n| n.parse().ok()).unwrap_or(STANDS as usize);
    for line in many(to + 1 - from, |i| {
        let n = (i + from) as i64;
        // How much harder it could be for each of them: with all three walls, and with one
        let most = |every: f32, walls: i64, who: fn(&Value, f64) -> f64| {
            let (mut low, mut high) = (0.0, 6.0);
            for _ in 0..7 { let mid = (low + high) / 2.0; let end = play(n, mid, every, who).0; if end["phase"] == "won" && end["walls"].as_i64().unwrap() >= walls { low = mid } else { high = mid } }
            low
        };
        let (end, time) = play(n, 1.0, 0.2, wise);
        let still = [0.0, -2.35, 2.35].map(|x| play(n, 1.0, 9.0, move |_, _| x).0["phase"] == "won");
        format!("{n:>2} {} walls {} goos {:>3} gate {} {time:>3.0}s | wise 3: {:.2} 1: {:.2} | casual 3: {:.2} 1: {:.2} | still {still:?}", end["phase"], end["walls"], end["goos"], end["gate"], most(0.2, 3, wise), most(0.2, 1, wise), most(0.8, 3, casual), most(0.8, 1, casual)) + format!(" king {} by {}", end["king_hp"], end["bridge"]).as_str()
    }) { println!("{line}"); }
}
