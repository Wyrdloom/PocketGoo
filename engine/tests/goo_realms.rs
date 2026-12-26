//! Goo Realms: foes who are a real threat, whose every attack is shown first, and who somebody careful can beat.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

fn run_for(game: &mut Player, seconds: f32) { for _ in 0..(seconds * 20.0).round() as usize { game.frame(0.05).unwrap(); } }
fn set_up(game: &mut Player, change: impl Fn(&mut Value)) {
    let mut saved: Value = serde_json::from_str(&game.save()).unwrap();
    change(&mut saved["state"]);
    assert!(game.restore(&saved.to_string()).unwrap());
}
fn n(value: &Value) -> f64 { value.as_f64().unwrap_or(0.0) }

/// The game played by its own demo, with a new player's hearts and sword, from the start of a realm.
fn newcomer(area: i64, seed: u64, gear: Value) -> Player {
    // (A demo is in any of the realms)
    let mut game = (0..).find_map(|k| {
        let mut game = open("goo-realms", 0, seed * 1000 + k).unwrap();
        game.set_demo(true);
        game.frame(0.05).unwrap();
        (game.state()["area"] == json!(area)).then_some(game)
    }).unwrap();
    game.act(&json!(["set", gear])).unwrap();
    game
}

const GEAR: [(i64, i64, i64, i64); 4] = [(1, 5, 1, 1), (2, 6, 1, 2), (4, 7, 2, 2), (5, 7, 3, 3)];

/// What somebody has at the start of each realm who came straight there: level, hearts, sword, and potions.
fn gear(area: usize) -> Value {
    let (level, hearts, blade, potions) = GEAR[area];
    json!({ "level": level, "most": hearts, "hearts": hearts, "blade": blade, "potions": potions, "points": 0 })
}

/// Fights a realm's guard until one of them is beaten: true for you, and how long it took. `slow` is how often they decide.
fn duel(area: usize, seed: u64, slow: Option<f64>) -> (bool, f64, f64) {
    let mut game = if slow.is_some() { newcomer(area as i64, seed, gear(area)) } else {
        let mut game = open("goo-realms", 0, seed).unwrap();
        game.act(&json!(["set", { "talk": [], "reached": 3 }])).unwrap();
        for spot in ["map", &format!("stop{}", area + 1)] { press_spot(&mut game, spot); }
        game.act(&json!(["set", gear(area)])).unwrap();
        game
    };
    let guard: Vec<Value> = game.state()["foes"].as_array().unwrap().iter().filter(|f| f["kind"] == "M" || f["kind"] == "B").cloned().collect();
    game.act(&json!(["set", { "foes": guard, "talk": [], "met": true, "calm": 0.0, "x": n(&guard[0]["x"]), "z": 7.9 }])).unwrap();
    if slow.is_some() { game.act(&json!(["set", { "slow": slow }])).unwrap(); }
    let mut time = 0.0;
    while time < 240.0 {
        let s = game.state();
        let boss = s["foes"].as_array().unwrap().iter().filter(|f| f["kind"] == "M" || f["kind"] == "B").cloned().collect::<Vec<_>>();
        if s["down"] == true { return (false, time, 0.0); }
        if boss.is_empty() || s["ending"] == true { return (true, time, n(&s["hearts"])); }
        if !s["talk"].as_array().unwrap().is_empty() { game.act(&json!(["set", { "talk": [] }])).unwrap(); }
        if slow.is_none() {
            // Walks at him, stands there, and swings
            let (dx, dz) = (n(&boss[0]["x"]) - n(&s["x"]), n(&boss[0]["z"]) - n(&s["z"]));
            for (key, on) in [("a", dx < -0.9), ("d", dx > 0.9), ("w", dz < -0.9), ("s", dz > 0.9)] { if on { game.key(key).unwrap(); } else { game.key_up(key); } }
            game.key(" ").unwrap(); game.key_up(" ");
            if n(&s["hearts"]) < 3.0 { game.key("r").unwrap(); game.key_up("r"); }
        }
        game.frame(0.05).unwrap(); time += 0.05;
    }
    (false, time, -1.0)
}

#[test]
#[ignore = "It prints how the fights go, for tuning them"]
fn prints_how_each_fight_goes() {
    for (who, slow) in [("careful", Some(0.06)), ("ordinary", Some(0.22)), ("slow", Some(0.4)), ("swings", None)] {
        for area in 0..4 {
            let all = many(10, |i| duel(area, i as u64 + 1, slow));
            let won = all.iter().filter(|d| d.0).count(); let time = all.iter().map(|d| d.1).sum::<f64>() / 10.0;
            println!("{who} realm {area}: won {won} of 10, {time:.0}s, hearts left {:?}", all.iter().map(|d| d.2 as i64).collect::<Vec<_>>());
        }
    }
}

/// How each realm goes for a careful player who starts with nothing: seconds, falls, and what they have at its end.
#[test]
#[ignore = "It prints how every realm goes, for tuning them"]
fn prints_how_each_realm_goes() {
    let gear = [json!({ "level": 1, "most": 5, "hearts": 5, "blade": 1, "potions": 1, "points": 0 }), json!({ "level": 3, "most": 7, "hearts": 7, "blade": 1, "potions": 2, "points": 0 }), json!({ "level": 5, "most": 7, "hearts": 7, "blade": 3, "potions": 3, "points": 0 }), json!({ "level": 6, "most": 8, "hearts": 8, "blade": 4, "potions": 4, "points": 0 })];
    let all = many(16, |i| {
        let area = i as i64 / 4; let mut game = newcomer(area, i as u64 + 1, gear[i / 4].clone());
        let (mut time, mut falls, mut lost, mut had, mut at_guard) = (0.0, 0, 0.0, n(&game.state()["hearts"]), 0.0);
        while time < 400.0 {
            game.frame(0.05).unwrap(); time += 0.05;
            let s = game.state();
            let hearts = n(&s["hearts"]); if hearts < had { lost += had - hearts; } had = hearts;
            if s["met"] == true && at_guard == 0.0 { at_guard = time; }
            if s["down"] == true { falls += 1; while game.state()["down"] == true { game.frame(0.05).unwrap(); } had = n(&game.state()["hearts"]); }
            if s["card"] == true || s["won"] == true { break; }
        }
        let s = game.state();
        format!("{area}: {time:.0}s (guard after {at_guard:.0}) falls {falls} lost {lost} | level {} blade {} most {} potions {} | at {:.0} {:.0} foes {}", s["level"], s["blade"], s["most"], s["potions"], n(&s["x"]), n(&s["z"]), s["foes"].as_array().unwrap().iter().map(|f| format!("{}{}{}", f["kind"].as_str().unwrap(), f["hp"], f["act"])).collect::<Vec<_>>().join(" "))
    });
    for line in all { println!("{line}"); }
}

/// Every realm can be won by somebody ordinary who came straight there, and its song is told of all that happens.
#[test]
fn every_realm_can_be_won() {
    let told = many(4, |area| {
        let mut game = newcomer(area as i64, 11, gear(area));
        game.act(&json!(["set", { "slow": 0.15 }])).unwrap();
        let mut moments = Vec::new();
        for _ in 0..20 * 400 {
            game.frame(0.05).unwrap();
            moments.extend(game.status().unwrap().moment.map(|m| ["intensity", "boss", "quiet"].map(|name| m.get(name).copied().unwrap_or(0.0))));
            let s = game.state();
            if s["card"] == true || s["won"] == true { return moments; }
        }
        let s = game.state();
        panic!("realm {area} has no end: at {} {}, {}", s["x"], s["z"], s["foes"]);
    }).concat();
    for (what, there) in [("a goo", told.iter().any(|m| m[0] > 0.0 && m[0] < 1.0)), ("a guard", told.contains(&[1.0, 1.0, 0.0])), ("talking", told.contains(&[0.0, 0.0, 1.0])), ("calm", told.contains(&[0.0; 3]))] {
        assert!(there, "the song isn't told of {what}: {told:?}");
    }
}

/// Standing beside a guard and swinging, as a boss that never moved once let you, loses every fight.
#[test]
fn nobody_beats_a_guard_by_standing_there() {
    let won = many(4, |area| duel(area, 5, None).0);
    assert_eq!(won, [false; 4]);
}

/// Every foe comes for somebody who only stands there, and each blow can be seen coming for a moment first.
#[test]
fn every_foe_strikes_and_shows_it_first() {
    for (kind, area) in [("G", 0), ("s", 0), ("H", 1), ("z", 0), ("i", 2), ("M", 0), ("M", 1), ("M", 2), ("B", 3)] {
        let mut game = open("goo-realms", 0, 3).unwrap();
        game.act(&json!(["set", { "talk": [], "reached": 3 }])).unwrap();
        for spot in ["map", &format!("stop{}", area + 1)] { press_spot(&mut game, spot); }
        game.act(&json!(["set", { "talk": [], "told": ["shield", "fizz", "wisp"], "met": true, "calm": 0.0, "x": 7.5, "z": 7.4, "foes": [{ "id": 1, "kind": kind, "x": 7.5, "z": 4.4, "hp": 50, "most": 50, "seen": true }] }])).unwrap();
        let (mut shown, mut hurt) = (0.0, false);
        for _ in 0..20 * 12 {
            let before = n(&game.state()["hearts"]);
            game.frame(0.05).unwrap();
            let s = game.state();
            if n(&s["hearts"]) < before { hurt = true; break; }
            let ready = s["foes"].as_array().unwrap().iter().any(|f| ["wind", "stomp", "see"].contains(&f["act"].as_str().unwrap_or("")));
            if ready || !s["marks"].as_array().unwrap().is_empty() || !s["balls"].as_array().unwrap().is_empty() { shown += 0.05; }
        }
        assert!(hurt && shown > 0.35, "{kind} in realm {area}: hurt {hurt}, shown for {shown} s");
    }
}

/// A shield turns a sword away from the front, and not from behind. A goo about to burst is batted into the others.
#[test]
fn some_foes_need_more_than_a_swing() {
    let hit = |kind: &str, face: f64, others: Value| {
        let mut game = open("goo-realms", 0, 3).unwrap();
        let mut foes = vec![json!({ "id": 1, "kind": kind, "x": 5.7, "z": 5.5, "hp": 9, "most": 9, "seen": true, "act": "", "t": 0.0, "long": 1.0, "think": 5.0, "hurt": 0.0, "dx": 0.0, "dz": 0.0, "hop": 0.0, "plan": 0, "size": 3, "aim": [0.0, 1.0], "home": [5.7, 5.5], "close": 0.0, "lost": 0.0, "look": 1.0, "step": null, "face": face, "stun": 0.0, "bounce": 0 })];
        foes.extend(others.as_array().unwrap().clone());
        game.act(&json!(["set", { "talk": [], "told": ["shield", "fizz", "wisp"], "x": 4.5, "z": 5.5, "way": [1.0, 0.0], "calm": 0.0, "foes": foes }])).unwrap();
        game.key(" ").unwrap();
        run_for(&mut game, 0.8);
        game.state()["foes"].as_array().unwrap().iter().map(|f| (f["kind"].as_str().unwrap().to_string(), n(&f["hp"]))).collect::<Vec<_>>()
    };
    let (toward, away) = (-std::f64::consts::FRAC_PI_2, std::f64::consts::FRAC_PI_2);
    assert_eq!(hit("H", toward, json!([])), [("H".to_string(), 9.0)]);
    assert_eq!(hit("H", away, json!([])), [("H".to_string(), 8.0)]);
    assert_eq!(hit("z", 0.0, json!([{ "id": 2, "kind": "s", "x": 8.0, "z": 5.5, "hp": 9, "most": 9, "seen": false }])), [("s".to_string(), 3.0)]);
}

/// The shield wears out after five hits, and is whole again after a rest.
#[test]
fn a_shield_needs_a_rest() {
    let mut game = open("goo-realms", 0, 3).unwrap();
    game.act(&json!(["set", { "talk": [], "foes": [], "x": 4.5, "z": 5.5 }])).unwrap();
    game.key("f").unwrap();
    let ball = json!([{ "mine": false, "x": 4.9, "z": 5.5, "dx": -4.0, "dz": 0.0, "left": 2.0, "hit": [] }]);
    run_for(&mut game, 0.5);
    for i in 0..5 {
        assert_eq!(game.state()["block"], true, "after {i}");
        game.act(&json!(["set", { "balls": ball }])).unwrap();
        run_for(&mut game, 0.5);
    }
    assert_eq!((&game.state()["block"], &game.state()["hearts"]), (&json!(false), &json!(5)));
    game.act(&json!(["set", { "balls": ball }])).unwrap();
    run_for(&mut game, 0.2);
    assert_eq!(game.state()["hearts"], 4, "a worn-out shield stops nothing");
    run_for(&mut game, 3.0);
    assert_eq!(game.state()["block"], true);
}

/// Stars and moons are kept, and a realm seen again by night has more goos, while its chests don't give the same twice.
#[test]
fn a_realm_by_night_gives_nothing_twice() {
    let mut game = open("goo-realms", 0, 4).unwrap();
    set_up(&mut game, |state| { state["talk"] = json!([]); state["reached"] = json!(3); state["stars"] = json!([1, 1, 1, 1]); state["loot"] = json!([2, 2, 2, 2]); state["blade"] = json!(3); });
    let s = game.state();
    let (loot, blade, most) = (s["loot"].clone(), s["blade"].clone(), s["most"].clone());
    for spot in ["map", "night", "stop1"] { press_spot(&mut game, spot); }
    let s = game.state();
    let goos = game.data().content["areas"][0]["rows"].as_array().unwrap().iter().flat_map(|r| r.as_str().unwrap().chars()).filter(|c| "GsHzi".contains(*c)).count();
    assert_eq!((&s["area"], &s["night"], s["foes"].as_array().unwrap().len()), (&json!(0), &json!(true), goos * 2 + 1));
    let chest = s["map"].as_array().unwrap().iter().enumerate().find_map(|(z, row)| row.as_array().unwrap().iter().position(|c| c == "C").map(|x| (x, z))).unwrap();
    set_up(&mut game, |state| {
        state["foes"] = json!([]);
        state["talk"] = json!([]);
        state["x"] = json!(chest.0 as f64 + 0.5);
        state["z"] = json!(chest.1 as f64 + 1.45);
        state["note_time"] = json!(0.0);
    });
    run_for(&mut game, 0.2);
    let s = game.state();
    assert_eq!((&s["loot"], &s["blade"], &s["most"], &s["note"]), (&loot, &blade, &most, &json!("A potion!")));
}

/// The shield stops goo balls and bumps for as long as it's held, whichever finger went down first and while walking at them.
#[test]
fn the_shield_stops_everything_while_its_held() {
    let start = |ball: bool| {
        let mut game = open("goo-realms", 0, 3).unwrap();
        set_up(&mut game, |state| {
            state["x"] = json!(4.5);
            state["z"] = json!(5.5);
            state["calm"] = json!(0.0);
            state["talk"] = json!([]);
            let foe = |kind: &str| json!([{ "id": 1, "kind": kind, "x": 8.5, "z": 5.5, "hp": 50, "most": 50, "think": 0.3, "hurt": 0.0, "dx": 0.0, "dz": 0.0, "hop": 0.0, "plan": 0, "seen": true }]);
            state["foes"] = if ball { foe("s") } else { foe("G") };
        });
        game
    };
    let shield = (0.64, 1.485);
    for ball in [true, false] {
        let mut open_to_it = start(ball);
        run_for(&mut open_to_it, 5.0);
        assert!(open_to_it.state()["hearts"].as_i64().unwrap() < 5, "without the shield it hurts");
        for shield_first in [true, false] {
            let mut game = start(ball);
            let stick = |game: &mut Player, finger: u32| {
                game.touch(finger, PointerPhase::Down, 0.24, 1.3).unwrap();
                game.touch(finger, PointerPhase::Move, 0.34, 1.3).unwrap();
            };
            if !shield_first { stick(&mut game, 0); }
            game.touch(u32::from(!shield_first), PointerPhase::Down, shield.0, shield.1).unwrap();
            if shield_first { stick(&mut game, 1); }
            for _ in 0..100 {
                run_for(&mut game, 0.05);
                assert_eq!((&game.state()["block"], &game.state()["hearts"]), (&json!(true), &json!(5)), "ball {ball}, shield first {shield_first}: {:?}", game.state()["balls"]);
            }
        }
    }
}

/// Players get time to look around in a new realm: no foe is close, and none comes until they set off.
#[test]
fn it_lets_players_settle_in_before_any_foe_comes() {
    let mut game = open("goo-realms", 0, 3).unwrap();
    for area in 0..4 {
        set_up(&mut game, |state| {
            state["talk"] = json!([]);
            state["reached"] = json!(3);
        });
        press_spot(&mut game, "map");
        press_spot(&mut game, &format!("stop{}", area + 1));
        game.key("Escape").unwrap();
        let state = game.state();
        assert_eq!((&state["area"], &state["down"]), (&json!(area), &json!(false)));
        let far = |foe: &Value| (foe["x"].as_f64().unwrap() - state["x"].as_f64().unwrap()).hypot(foe["z"].as_f64().unwrap() - state["z"].as_f64().unwrap());
        let nearest = state["foes"].as_array().unwrap().iter().map(far).fold(99.0, f64::min);
        assert!(nearest > 5.5, "a foe starts {nearest} squares away in realm {area}");
        run_for(&mut game, 20.0);
        assert!(game.state()["foes"].as_array().unwrap().iter().all(|f| f["seen"] == false), "realm {area}'s foes come before the player moves");
        assert_eq!(game.state()["hearts"], game.state()["most"]);
    }
}

/// Nothing moves while somebody talks, a line can't be tapped away at once, and the rest can be skipped by touch or by key.
#[test]
fn it_waits_for_its_story() {
    let mut game = open("goo-realms", 0, 3).unwrap();
    let first = game.state().clone();
    assert!(first["talk"].as_array().unwrap().len() > 1);
    game.key(" ").unwrap();
    assert_eq!(game.state()["said"], 0, "too soon after it showed");
    game.key_up(" ");
    game.key("w").unwrap();
    run_for(&mut game, 1.0);
    assert_eq!((&game.state()["x"], &game.state()["z"]), (&first["x"], &first["z"]));
    game.key_up("w");
    game.key(" ").unwrap();
    assert_eq!(game.state()["said"], 1);
    game.key("r").unwrap();
    assert_eq!((&game.state()["talk"], &game.state()["potions"]), (&json!([]), &json!(1)), "skipping drinks nothing");
    let mut touched = open("goo-realms", 0, 3).unwrap();
    touched.pointer(PointerPhase::Down, 0.85, 1.49).unwrap();
    touched.pointer(PointerPhase::Up, 0.85, 1.49).unwrap();
    assert_eq!(touched.state()["talk"], json!([]));
}

/// An adventure saved before the story goes on in the same realm, with everything earned.
#[test]
fn it_opens_a_save_from_before_its_story() {
    let mut game = open("goo-realms", 0, 3).unwrap();
    set_up(&mut game, |state| {
        for new in ["talk", "told", "said", "quiet", "color", "ending", "pools", "beds", "freed", "met", "half", "lever", "king", "stars", "moons", "loot", "reached", "night"] { state.as_object_mut().unwrap().remove(new); }
        state["area"] = json!(2);
        state["level"] = json!(4);
    });
    game.items(false).unwrap();
    run_for(&mut game, 0.2);
    assert_eq!((&game.state()["area"], &game.state()["level"], &game.state()["freed"]), (&json!(2), &json!(4), &json!(false)));
    // The realms behind it are on the map, with a star each, and their chests don't give the same again
    let state = game.state();
    let chests = |area: usize| game.data().content["areas"][area]["gifts"].as_array().unwrap().len();
    assert_eq!((&state["reached"], &state["stars"], &state["loot"]), (&json!(2), &json!([1, 1, 0, 0]), &json!([chests(0), chests(1), 0, 0])));
    assert!(!game.state()["talk"].as_array().unwrap().is_empty());
}

/// A shield raised just before a ball comes sends it back at whoever spat it.
#[test]
fn a_shield_raised_in_time_sends_a_ball_back() {
    for early in [false, true] {
        let mut game = open("goo-realms", 0, 3).unwrap();
        set_up(&mut game, |state| {
            state["x"] = json!(4.5);
            state["z"] = json!(5.5);
            state["talk"] = json!([]);
            state["foes"] = json!([]);
            state["magic"] = json!(0.0);
            state["balls"] = json!([{ "mine": false, "x": 7.5, "z": 5.5, "dx": -4.0, "dz": 0.0, "left": 2.0, "hit": [] }]);
        });
        run_for(&mut game, if early { 0.05 } else { 0.45 });
        game.key("f").unwrap();
        run_for(&mut game, 0.45);
        let s = game.state();
        let back = s["balls"].as_array().unwrap().iter().any(|b| b["mine"] == true && b["dx"].as_f64() > Some(5.0));
        assert_eq!((back, &s["hearts"]), (!early, &json!(5)), "raised early {early}: {}", s["balls"]);
    }
}
