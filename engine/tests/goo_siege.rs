//! Goo Siege: its castles stand until they're hit, good aim brings them all down, and careless launching doesn't.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};
use std::sync::Mutex;

const G: f64 = 14.0;
const SLING: f64 = 4.0;

fn list<'a>(value: &'a Value, name: &str) -> &'a Vec<Value> { value[name].as_array().unwrap() }
fn num(value: &Value, name: &str) -> f64 { value[name].as_f64().unwrap() }

/// Everything loose or fixed, awake or not.
fn all_things(state: &Value) -> Vec<Value> {
    list(state, "things").iter().chain(list(state, "still").iter().flat_map(|g| list(g, "things"))).cloned().collect()
}
fn foes(state: &Value) -> Vec<Value> { all_things(state).into_iter().filter(|t| t["kind"] == "foe").collect() }

/// A stage, with nobody talking.
fn stage(n: i64) -> Player {
    let mut game = open("goo-siege", 0, 1).unwrap();
    game.act(&json!(["set", { "stage": n - 1, "phase": "won", "wait": 0.0, "talk": [], "losses": 0 }])).unwrap();
    game.act(&json!(["spot", "on"])).unwrap();
    if !list(&game.state(), "talk").is_empty() { game.act(&json!(["spot", "skip"])).unwrap(); }
    game
}

/// Launches, and waits until everything lies still.
fn shoot(game: &mut Player, ammo: usize, angle: f64, power: f64) {
    game.act(&json!(["set", { "angle": angle, "power": power, "chosen": ammo }])).unwrap();
    game.act(&json!(["spot", "sling"])).ok();
    for _ in 0..40 { if game.state()["phase"] == "aim" { game.frame(0.05).unwrap(); common::moment(&game); } }
    game.key(" ").unwrap();
    game.key_up(" ");
    for _ in 0..240 {
        if game.state()["phase"] != "fly" { return; }
        game.frame(0.05).unwrap(); common::moment(&game);
    }
    panic!("it never lies still");
}

/// The angles, low and high, that send a shot of a strength through a place.
fn aims(x: f64, y: f64, power: f64) -> Vec<f64> {
    let v = 8.0 + 16.0 * power;
    let up = y - SLING;
    let inside = v.powi(4) - G * (G * x * x + 2.0 * up * v * v);
    if inside < 0.0 { return Vec::new(); }
    [-1.0, 1.0].map(|way| ((v * v + way * inside.sqrt()) / (G * x)).atan().to_degrees()).into_iter().filter(|a| (-35.0..80.0).contains(a)).collect()
}

fn ammo(state: &Value) -> Vec<i64> { serde_json::from_value(state["ammo"].clone()).unwrap() }

/// Tries shots at goos and what holds them up from the same place, and takes the best each time.
fn careful(n: i64, tries: usize) -> (bool, i64) {
    let mut game = stage(n);
    let mut random = Random::new(n as u64);
    while game.state()["phase"] == "aim" {
        let state = game.state();
        let have = ammo(&state);
        let saved = game.save();
        let targets: Vec<(f64, f64)> = all_things(&state).iter().filter(|t| !["floor", "rock", "slope", "mill", "hull", "pad"].contains(&t["kind"].as_str().unwrap())).map(|t| (num(t, "x"), -num(t, "y"), t["kind"] == "foe")).flat_map(|(x, y, foe)| vec![(x, y); if foe { 3 } else { 1 }]).collect();
        let mut best = (f64::MAX, 0, 0.0, 0.0);
        for _ in 0..tries {
            let kinds: Vec<usize> = (0..5).filter(|k| have[*k] > 0).collect();
            let kind = kinds[random.below(kinds.len())];
            let (x, y) = targets[random.below(targets.len())];
            let power = [0.6, 0.75, 0.9, 1.0][random.below(4)];
            let ways = aims(x, y, power);
            if ways.is_empty() { continue; }
            let angle = ways[random.below(ways.len())];
            shoot(&mut game, kind, angle, power);
            let left: f64 = foes(&game.state()).iter().map(|f| num(f, "hp")).sum();
            game.restore(&saved).unwrap();
            if left < best.0 { best = (left, kind, angle, power); }
            if left == 0.0 { break; }
        }
        shoot(&mut game, best.1, best.2, best.3);
    }
    let state = game.state();
    (state["phase"] == "won", ammo(&state).iter().sum())
}

/// Aims at a goo as a person does, and is a little off each time.
fn ordinary(n: i64, seed: u64) -> (bool, i64) {
    let mut game = stage(n);
    let mut random = Random::new(seed * 77 + n as u64);
    while game.state()["phase"] == "aim" {
        let state = game.state();
        let have = ammo(&state);
        let kinds: Vec<usize> = (0..5).filter(|k| have[*k] > 0).collect();
        let there = foes(&state);
        let foe = &there[random.below(there.len())];
        let power = 0.7 + random.part() * 0.3;
        let ways = aims(num(foe, "x"), -num(foe, "y"), power);
        let angle = if ways.is_empty() { 42.0 } else { ways[usize::from(ways.len() > 1 && random.below(3) == 0)] };
        shoot(&mut game, kinds[random.below(kinds.len())], angle + random.part() * 3.0 - 1.5, (power + random.part() * 0.04 - 0.02).min(1.0));
    }
    let state = game.state();
    (state["phase"] == "won", ammo(&state).iter().sum())
}

/// Pulls any way at all.
fn careless(n: i64, seed: u64) -> bool {
    let mut game = stage(n);
    let mut random = Random::new(seed * 31 + n as u64);
    while game.state()["phase"] == "aim" {
        let have = ammo(&game.state());
        shoot(&mut game, have.iter().position(|n| *n > 0).unwrap(), random.part() * 80.0, 0.3 + random.part() * 0.7);
    }
    game.state()["phase"] == "won"
}

fn for_stages<T: Send>(stages: impl Iterator<Item = i64>, play: impl Fn(i64) -> T + Sync) -> Vec<(i64, T)> {
    let left = Mutex::new(stages.collect::<Vec<_>>());
    let done = Mutex::new(Vec::new());
    std::thread::scope(|all| for _ in 0..6 { all.spawn(|| loop {
        let Some(n) = left.lock().unwrap().pop() else { break };
        let result = play(n);
        done.lock().unwrap().push((n, result));
    }); });
    let mut done = done.into_inner().unwrap();
    done.sort_by_key(|d| d.0);
    done
}

/// Wakes everything, as if a shot had come near without touching.
fn stands(n: i64) -> (usize, usize, f64, usize) {
    let mut game = stage(n);
    let before = game.state();
    let things = all_things(&before);
    let loose = things.iter().filter(|t| t["fixed"] != true).count();
    let at = |state: &Value| all_things(state).iter().filter(|t| t["fixed"] != true).map(|t| (t["id"].as_i64().unwrap(), num(t, "x"), num(t, "y"))).collect::<Vec<_>>();
    let first = at(&before);
    game.act(&json!(["set", { "things": things, "still": [], "phase": "fly", "since": 0.0, "rest": 0.0 }])).unwrap();
    let clock = std::time::Instant::now();
    for _ in 0..50 { game.frame(0.02).unwrap(); common::moment(&game); game.act(&json!(["set", { "rest": 0.0 }])).unwrap(); }
    let took = clock.elapsed().as_secs_f64() * 20.0;
    let after = at(&game.state());
    let moved = first.iter().filter(|(id, x, y)| !after.iter().any(|(i, a, b)| i == id && (a - x).hypot(b - y) < 0.4)).count();
    (foes(&before).len() - foes(&game.state()).len(), moved, took, loose)
}

/// Where the sling is seen, and how much is seen across.
fn sling_seen(state: &Value) -> (f64, f64, f64) {
    let cam: Vec<f64> = serde_json::from_value(state["cam"].clone()).unwrap();
    (0.5 - cam[0] / cam[2], 0.75 + (cam[1] - SLING) / cam[2], cam[2])
}
fn wait(game: &mut Player, seconds: f64) { for _ in 0..(seconds / 0.05) as usize { game.frame(0.05).unwrap(); common::moment(&game); } }

#[test]
fn castles_stand_until_theyre_hit() {
    for (n, (lost, moved, ..)) in for_stages(1..=60, stands) {
        assert_eq!((lost, moved), (0, 0), "stage {n}: goos lost and things moved before anything was launched");
    }
}

/// (The ordinary player below plays the odd ones, and `every_made_stage_is_fair` checks all of them.)
#[test]
fn good_aim_wins() {
    for (n, (won, _)) in for_stages((2..=24).step_by(2).chain([28, 36]), |n| careful(n, 24)) { assert!(won, "stage {n} can't be won"); }
}

#[test]
fn an_ordinary_player_wins_most_and_a_careless_one_doesnt() {
    // (The first three are won by nearly anybody, so there careless launching tells nothing)
    let tries = 4;
    let went = for_stages((1..=24).step_by(2).chain([26, 31, 36]), |n| ((0..tries).filter(|s| ordinary(n, *s).0).count() as u64, if n > 3 { (0..tries).filter(|s| careless(n, *s)).count() as u64 } else { 0 }));
    let (played, ordinary, careless) = went.iter().fold((0, 0, 0), |all, (_, won)| (all.0 + tries, all.1 + won.0, all.2 + won.1));
    assert!(ordinary * 10 > played * 6, "ordinary aim won {ordinary} of {played}: {went:?}");
    assert!(careless * 10 < played * 4, "careless launching won {careless} of {played}: {went:?}");
}

/// The maker swaps out what no shot gets at, so there's always a stage, with enough to pop and to launch.
#[test]
fn every_number_makes_a_stage() {
    let game = open("goo-siege", 0, 1).unwrap();
    for n in 1..=600 {
        let level = game.made_level(n).unwrap_or_else(|why| panic!("stage {}: {why}", n + 24));
        let parts = level["parts"].as_array().unwrap();
        let foes: usize = parts.iter().map(|p| match p[0].as_str().unwrap() { "goo" | "helm" | "balloon" => 1, "tower" => p[4].as_str().unwrap().matches(['o', 'h']).count(), _ => 0 }).sum();
        let far = parts.iter().map(|p| p[if p[0] == "hang" { 2 } else { 1 }].as_f64().unwrap()).fold(0.0, f64::max);
        let launches: i64 = level["ammo"].as_array().unwrap().iter().map(|n| n.as_i64().unwrap()).sum();
        assert!(foes >= 3 && far > 14.0 && (4..=9).contains(&launches), "stage {}: {foes} goos as far as {far}, and {launches} to launch: {level}", n + 24);
    }
}

/// Takes minutes, so it's run by hand after changing the maker, what a building is made of, or how things fall:
/// `cargo test --release --test goo_siege -- --ignored --nocapture every_made_stage`
#[test]
#[ignore = "takes minutes"]
fn every_made_stage_is_fair() {
    for (n, (won, _)) in for_stages(1..=24, |n| careful(n, 40)) { assert!(won, "stage {n} can't be won"); }
    let went = for_stages(25..=100, |n| (careful(n, 24).0, (0..12).filter(|s| ordinary(n, *s).0).count(), (0..12).filter(|s| careless(n, *s)).count()));
    for (n, won) in &went { println!("{n}: {won:?}"); }
    let of = |part: fn(&(bool, usize, usize)) -> usize| went.iter().map(|(_, won)| part(won)).sum::<usize>() as f64 / (went.len() * 12) as f64;
    println!("ordinary {:.2}, careless {:.2}", of(|w| w.1), of(|w| w.2));
    for (n, (won, ordinary, _)) in &went {
        assert!(*won, "stage {n} can't be won");
        assert!(*ordinary >= 4, "stage {n}: ordinary aim won {ordinary} of 12");
    }
    assert!(of(|w| w.1) > 0.65 && of(|w| w.2) < 0.45);
}

/// Erik, 2026-12-23: "Stuff falls on them and they don't pop." One that stood on something hardly moved when it was hit from above.
#[test]
fn goos_pop_when_something_lands_on_them() {
    let ground = json!({ "kind": "floor", "x": 7.0, "y": 1.5, "w": 60.0, "h": 3.0, "angle": 0.0, "fixed": true, "grip": 0.8 });
    let foe = |who: &str| json!({ "kind": "foe", "id": 1, "who": who, "ball": true, "x": 9.0, "y": -0.6, "w": 1.2, "h": 1.2, "angle": 0.0, "vx": 0.0, "vy": 0.0, "spin": 0.0, "grip": 0.9, "weight": 0.8, "under": 0.0, "safe": 0.0, "hp": match who { "king" => 3, "helm" => 2, _ => 1 } });
    let block = |kind: &str, x: f64, y: f64, w: f64, h: f64| json!({ "kind": kind, "id": 2, "x": x, "y": y, "w": w, "h": h, "angle": 0.0, "vx": 0.0, "vy": 0.0, "spin": 0.0, "grip": 0.8, "bounce": 0.02, "weight": 0.8, "look": 0 });
    let hits_left = |who: &str, block: Value| {
        let mut game = stage(1);
        game.act(&json!(["set", { "things": [ground, foe(who), block], "still": [], "phase": "fly", "since": 0.0, "rest": 0.0 }])).unwrap();
        for _ in 0..12 { game.frame(0.05).unwrap(); common::moment(&game); }
        foes(&game.state()).iter().map(|f| f["hp"].as_i64().unwrap()).sum::<i64>()
    };
    assert_eq!(hits_left("goo", block("wood", 9.0, -3.0, 4.0, 0.45)), 0, "a plank falls on one");
    assert_eq!(hits_left("goo", block("stone", 9.2, -3.0, 0.7, 0.7)), 0, "a stone falls on one");
    assert_eq!(hits_left("goo", block("wood", 9.0, -1.43, 4.0, 0.45)), 0, "a plank laid on one squashes it");
    assert_eq!(hits_left("goo", block("stone", 11.5, -0.45, 0.9, 0.9)), 1, "nothing touches it");
    assert_eq!(hits_left("helm", block("wood", 9.0, -3.0, 4.0, 0.45)), 1, "a helmet takes the first hit");
}

/// Erik, 2026-12-23: "The player should be able to move the camera to align the shot and have room to pull back the slingshot."
#[test]
fn a_full_pull_fits_in_the_view_however_its_seen() {
    let mut pulled = 0;
    for n in [1, 6, 9, 16, 22, 24, 30] {
        let mut random = Random::new(n as u64);
        for turn in 0..18 {
            let mut game = stage(n);
            wait(&mut game, 0.3);
            // Any way of looking around first
            for _ in 0..random.below(4) { game.act(&json!(["spot", "in"])).ok(); }
            wait(&mut game, 3.0);
            for _ in 0..random.below(4) {
                let mut at = || (0.1 + random.part() * 0.8, 0.25 + random.part() * 0.9);
                let ((x, y), (to_x, to_y)) = (at(), at());
                let seen = sling_seen(&game.state());
                if (x - seen.0).hypot(y - seen.1) < 0.13 { continue; }
                game.act(&json!(["pull", x, y, to_x, to_y])).ok();
                let state = game.state();
                assert_eq!((state["phase"].as_str(), state["shots"].as_i64()), (Some("aim"), Some(0)), "stage {n}: looking around launched");
                wait(&mut game, 3.0);
            }
            let state = game.state();
            let (x, y, wide) = sling_seen(&state);
            // (Out of sight, one tap brings it back)
            if x < 0.27 {
                assert!(x < 0.0, "stage {n}: the sling is by the edge, at {x}");
                game.act(&json!(["spot", "sling"])).unwrap();
                wait(&mut game, 3.0);
            }
            let (x, y) = if x < 0.27 { let s = sling_seen(&game.state()); (s.0, s.1) } else { (x, y) };
            let view = game.state()["cam"].clone();
            for degrees in [-30.0_f64, 0.0, 20.0, 45.0, 70.0, 85.0] {
                // (A thumb comes down near the sling, not right on it)
                let (off_x, off_y) = (random.part() * 0.1 - 0.05, random.part() * 0.1 - 0.05);
                game.pointer(PointerPhase::Down, (x + off_x) as f32, (y + off_y) as f32).unwrap();
                let by = 0.03 / off_x.hypot(off_y).max(0.03);
                let (from_x, from_y) = (x + off_x * by, y + off_y * by);
                let to = (from_x - degrees.to_radians().cos() * 0.221, from_y + degrees.to_radians().sin() * 0.221);
                for part in 1..=8 {
                    let part = f64::from(part) / 8.0;
                    game.pointer(PointerPhase::Move, (x + off_x + (to.0 - x - off_x) * part) as f32, (y + off_y + (to.1 - y - off_y) * part) as f32).unwrap();
                    game.frame(0.05).unwrap(); common::moment(&game);
                    assert_eq!(game.state()["cam"], view, "stage {n}: pulling moved the view");
                }
                let state = game.state();
                assert!(num(&state, "power") > 0.99 && (num(&state, "angle") - degrees).abs() < 1.0, "stage {n}: pulled to {} at {}", state["power"], state["angle"]);
                assert!((0.015..0.985).contains(&to.0) && (0.02..1.32).contains(&to.1), "stage {n}, turn {turn}, seen {wide} across: a full pull at {degrees} ends at {to:?}");
                // Put back in the sling, it isn't launched
                game.pointer(PointerPhase::Move, from_x as f32, from_y as f32).unwrap();
                game.pointer(PointerPhase::Up, from_x as f32, from_y as f32).unwrap();
                assert_eq!(game.state()["phase"], "aim");
                pulled += 1;
            }
            if turn % 6 > 0 { continue; }
            game.act(&json!(["pull", x, y, x - 0.15, y + 0.08])).unwrap();
            assert_eq!(game.state()["phase"], "fly", "stage {n}");
            for _ in 0..400 { if game.state()["phase"] != "fly" { break; } game.frame(0.05).unwrap(); common::moment(&game); }
            if game.state()["phase"] == "aim" {
                wait(&mut game, 4.0);
                let back = |v: &Value| -> Vec<i64> { v.as_array().unwrap().iter().map(|n| (n.as_f64().unwrap() * 20.0).round() as i64).collect() };
                assert_eq!(back(&game.state()["cam"]), back(&view), "stage {n}: the view comes back to where the player had it");
            }
        }
    }
    assert!(pulled > 700);
}

/// The same with keys, which is what a controller presses too.
#[test]
fn keys_aim_look_around_and_launch() {
    let mut game = stage(4);
    let hold = |game: &mut Player, keys: &[&str]| { for key in keys { game.key(key).unwrap(); } wait(game, 0.5); for key in keys { game.key_up(key); } game.state() };
    let first = game.state();
    let aimed = hold(&mut game, &["ArrowUp"]);
    assert!(num(&aimed, "angle") > num(&first, "angle") + 5.0 && aimed["cam"] == first["cam"]);
    game.key("z").unwrap();
    wait(&mut game, 2.0);
    let near = game.state();
    assert!(sling_seen(&near).2 < sling_seen(&first).2 - 1.0);
    let looked = hold(&mut game, &["v", "ArrowRight"]);
    assert!(num(&looked, "power") == num(&near, "power") && looked["cam"][0].as_f64() > near["cam"][0].as_f64());
    hold(&mut game, &["d"]);
    hold(&mut game, &["d"]);
    wait(&mut game, 2.0);
    game.key("c").unwrap();
    wait(&mut game, 2.0);
    assert!(sling_seen(&game.state()).0 > 0.27);
    game.key(" ").unwrap();
    assert_eq!(game.state()["phase"], "fly");
}

#[test]
fn help_comes_after_two_losses_and_nothing_is_lost() {
    let mut game = stage(5);
    let lose = |game: &mut Player| { while game.state()["phase"] == "aim" { shoot(game, ammo(&game.state()).iter().position(|n| *n > 0).unwrap(), 88.0, 0.1); } wait(game, 1.0); };
    let before = game.state();
    lose(&mut game);
    assert!(game.act(&json!(["spot", "help"])).is_err());
    game.act(&json!(["spot", "again"])).unwrap();
    assert_eq!((&game.state()["ammo"], &game.state()["reached"]), (&before["ammo"], &before["reached"]));
    lose(&mut game);
    game.act(&json!(["spot", "help"])).unwrap();
    assert_eq!(ammo(&game.state()).iter().sum::<i64>(), ammo(&before).iter().sum::<i64>() + 2);
    assert_eq!(game.state()["phase"], "aim");
}

#[test]
fn the_map_opens_what_was_reached_and_a_saved_game_goes_on() {
    let mut game = stage(9);
    let saved = game.save();
    game.act(&json!(["spot", "map"])).unwrap();
    assert!(game.act(&json!(["spot", "stop10"])).is_err(), "stage 10 isn't open yet");
    game.act(&json!(["spot", "back"])).unwrap();
    game.act(&json!(["spot", "stop3"])).unwrap();
    assert_eq!((game.state()["stage"].as_i64(), game.state()["reached"].as_i64()), (Some(3), Some(9)));
    let mut later = open("goo-siege", 0, 1).unwrap();
    assert!(later.restore(&saved).unwrap());
    assert_eq!(later.save(), saved);
}

#[test]
fn a_sling_held_when_the_game_was_saved_is_let_go() {
    let mut game = stage(9);
    wait(&mut game, 3.0);
    let (x, y, _) = sling_seen(&game.state());
    game.pointer(PointerPhase::Down, x as f32, y as f32).unwrap();
    game.pointer(PointerPhase::Move, x as f32 - 0.15, y as f32 + 0.08).unwrap();
    game.frame(0.05).unwrap();
    assert!(!game.state()["tug"].is_null() && num(&game.state(), "held") > 0.1);
    let mut later = open("goo-siege", 0, 1).unwrap();
    assert!(later.restore(&game.save()).unwrap());
    wait(&mut later, 0.2);
    let state = later.state();
    assert!(state["tug"].is_null() && state["phase"] == "aim", "{} {}", state["tug"], state["phase"]);
    let was = num(&state, "angle");
    later.key("ArrowUp").unwrap();
    wait(&mut later, 0.5);
    assert!(num(&later.state(), "angle") > was, "the keys don't aim");
}

/// Out of goos, two more go on with what's still standing, for one star.
#[test]
fn two_goos_more_go_on_with_the_stage_as_it_is() {
    let mut game = stage(3);
    shoot(&mut game, 0, 5.0, 0.6);
    let before = foes(&game.state()).len();
    assert!(before > 0);
    game.act(&json!(["set", { "ammo": [0, 0, 0, 0, 0], "phase": "lost", "wait": 0.0, "losses": 1 }])).unwrap();
    let things = all_things(&game.state()).len();
    game.act(&json!(["spot", "more"])).unwrap();
    let state = game.state();
    assert_eq!((&state["phase"], ammo(&state)[0], &state["helped"]), (&json!("aim"), 2, &json!(true)));
    assert_eq!((foes(&state).len(), all_things(&state).len()), (before, things));
    shoot(&mut game, 0, 60.0, 0.1);
    assert_eq!(ammo(&game.state())[0], 1);
}

#[test]
fn a_game_saved_before_the_lands_keeps_its_stars() {
    let mut game = open("goo-siege", 0, 1).unwrap();
    let old = json!({ "stage": 6, "stars": [3, 1, 2, 3, 2, 3], "phase": "won", "time": 9.0, "left": 0.0, "wait": 0.0, "since": 2.0, "quiet": 0.1, "chosen": 0, "angle": 30.0, "power": 0.7, "pull": null, "shots": 1, "keys": false, "next_id": 9, "ammo": [1, 1, 0], "foes": 0, "all": 3,
        "things": [{ "kind": "ground", "x": 7.0, "y": 1.0, "w": 40.0, "h": 2.0, "angle": 0.0, "fixed": true, "grip": 0.8 }, { "kind": "wood", "id": 3, "x": 9.0, "y": -0.8, "w": 0.52, "h": 1.5, "angle": 0.0, "vx": 0.0, "vy": 0.0, "spin": 0.0, "grip": 0.8, "bounce": 0.02, "weight": 0.8, "room": false, "look": 1 }] });
    assert!(game.restore(&json!({ "state": old, "random": "5", "seed": "1" }).to_string()).unwrap());
    wait(&mut game, 1.0);
    game.act(&json!(["spot", "skip"])).unwrap();
    let state = game.state();
    assert_eq!((state["stage"].as_i64(), state["phase"].as_str(), &state["stars"]), (Some(7), Some("aim"), &json!([3, 1, 2, 3, 2, 3])));
    game.items(true).unwrap();
}

#[test]
#[ignore = "prints how the bots do"]
fn table() {
    let range = std::env::var("STAGES").unwrap_or("1-24".into());
    let (a, b) = range.split_once('-').unwrap();
    let tries: usize = std::env::var("TRIES").map_or(16, |t| t.parse().unwrap());
    let seeds: u64 = std::env::var("SEEDS").map_or(12, |s| s.parse().unwrap());
    for_stages(a.parse().unwrap()..=b.parse().unwrap(), |n| {
        let made = if n > 24 { let level = open("goo-siege", 0, 1).unwrap().made_level(n as u64 - 24).unwrap(); format!("{} {}", level["ammo"], level["parts"].as_array().unwrap().iter().map(|p| p[0].as_str().unwrap()).collect::<Vec<_>>().join(" ")) } else { String::new() };
        let won = careful(n, tries);
        let ordinary = (0..seeds).filter(|s| ordinary(n, *s).0).count();
        println!("{n}: careful {won:?} | ordinary {ordinary} of {seeds} | careless {} | {made}", (0..seeds).filter(|s| careless(n, *s)).count());
    });
}

#[test]
#[ignore = "times a moment of a falling castle, and how much of it is physics"]
fn time() {
    use fabric_engine_web::physics::{Body, step};
    let mut game = stage(21);
    let things = all_things(&game.state());
    let mut bodies: Vec<Body> = things.iter().map(|t| {
        let ball = t["ball"] == true;
        Body { at: [num(t, "x"), num(t, "y")], ball, half: [num(t, "w") / 2.0, num(t, "h") / 2.0], angle: 0.0, speed: [0.0; 2], spin: 0.0, fixed: t["fixed"] == true, bounce: 0.02, grip: 0.8, weight: 0.8, touches: Vec::new(), hit: 0.0 }
    }).collect();
    let clock = std::time::Instant::now();
    for _ in 0..1000 { step(&mut bodies, [0.0, G], 0.02); }
    println!("physics {:?} {:?}", clock.elapsed() / 1000, bodies.iter().map(|b| b.at[0] * 3.0 + b.at[1] + b.angle).sum::<f64>().to_bits());
    game.act(&json!(["set", { "things": things, "still": [], "phase": "fly", "since": 0.0, "rest": -30.0 }])).unwrap();
    let clock = std::time::Instant::now();
    for _ in 0..500 { game.frame(0.02).unwrap(); common::moment(&game); }
    println!("all {:?}", clock.elapsed() / 500);
    shoot(&mut stage(24), 2, 14.0, 0.95);
    let mut g = stage(24);
    shoot(&mut g, 2, 14.0, 0.95);
    println!("print {}", all_things(&g.state()).iter().map(|t| num(t, "x") + num(t, "y")).sum::<f64>().to_bits());
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-siege", || {
        assert!(careful(1, 60).0);
    });
}
