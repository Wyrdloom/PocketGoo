//! Goo Airport: somebody who looks where the others are going lands everybody with few close calls, straight lines at once
//! have many more, no plane is ever lost, and a shift that's done is kept.

mod common;
use common::{keeps_its_wins, moment, open, press_spot};
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

type Place = (f64, f64);
const PACES: [f64; 4] = [1.05, 0.95, 0.75, 1.6];

fn at_shift(n: i64) -> Player {
    let mut game = open("goo-airport", 0, 5).unwrap();
    game.act(&json!(["set", { "talk": [], "told": ["start", "page1", "page2", "page3", "page4", "end"], "trek": common::map_of(n, 0) }])).unwrap();
    press_spot(&mut game, "play");
    game
}
fn num(v: &Value) -> f64 { v.as_f64().unwrap() }
fn far(a: Place, b: Place) -> f64 { (a.0 - b.0).hypot(a.1 - b.1) }
/// Where a plane at a place is on the screen, with the camera the script has.
fn on_screen((x, z): Place) -> (f32, f32) {
    let (up, down) = (8.45 / 19.885, 18.0 / 19.885);
    ((0.5 + x / 10.9) as f32, (0.8 - (up * 1.3 - down * (z - 0.05)) / 10.9) as f32)
}
/// A place that far along a way.
fn along(way: &[Place], mut left: f64) -> Option<Place> {
    for pair in way.windows(2) {
        let d = far(pair[0], pair[1]);
        if d >= left && d > 0.0 { return Some((pair[0].0 + (pair[1].0 - pair[0].0) * left / d, pair[0].1 + (pair[1].1 - pair[0].1) * left / d)); }
        left -= d;
    }
    None
}
fn at(plane: &Value) -> Place { (num(&plane["x"]), num(&plane["z"])) }
/// Where a plane is going, as far as anybody can see.
fn way(plane: &Value) -> Vec<Place> {
    let mut all = vec![at(plane)];
    all.extend(plane["path"].as_array().unwrap().iter().map(|p| (num(&p[0]), num(&p[1]))));
    if all.len() < 2 || num(&plane["goal"]) < 0.0 {
        let (end, a) = (all[all.len() - 1], num(&plane["a"]).to_radians());
        all.push((end.0 + a.sin() * 5.0, end.1 + a.cos() * 5.0));
    }
    all
}
fn pace(plane: &Value) -> f64 { PACES[num(&plane["kind"]) as usize] }
fn length(way: &[Place]) -> f64 { way.windows(2).map(|p| far(p[0], p[1])).sum() }
/// The closest that somebody on a way comes to anybody else.
fn closest(state: &Value, who: usize, mine: &[Place]) -> f64 {
    let planes = state["planes"].as_array().unwrap();
    let mut least: f64 = 9.0;
    for (i, other) in planes.iter().enumerate() {
        if i == who || other["phase"] == "land" { continue; }
        let theirs = way(other);
        for k in 0..60 {
            let t = k as f64 * 0.2;
            let (Some(a), Some(b)) = (along(mine, pace(&planes[who]) * t), along(&theirs, pace(other) * t)) else { break };
            least = least.min(far(a, b));
        }
    }
    if num(&state["port"]["geese"].as_f64().map_or(json!(0), |g| json!(g))) > 0.0 && state["flock"].is_object() {
        let f = &state["flock"];
        for k in 0..60 { let t = k as f64 * 0.2; if let Some(a) = along(mine, pace(&planes[who]) * t) { least = least.min(far(a, (num(&f["x"]) + num(&f["way"]) * 1.1 * t, num(&f["z"]))) - 0.3); } }
    }
    least
}
/// The ways a plane could take down: straight, or out to a side on the way.
fn choices(state: &Value, who: usize) -> Vec<Vec<Place>> {
    let plane = &state["planes"][who];
    let (from, kind) = (at(plane), num(&plane["kind"]) as i64);
    let mut all = vec![];
    for strip in state["port"]["strips"].as_array().unwrap() {
        if num(&strip[4]) as i64 != if kind == 3 { 0 } else { kind } { continue; }
        let (mid, turn, half) = ((num(&strip[0]), num(&strip[1])), num(&strip[2]).to_radians(), num(&strip[3]) / 2.0);
        let (a, b) = ((mid.0 - turn.sin() * half, mid.1 - turn.cos() * half), (mid.0 + turn.sin() * half, mid.1 + turn.cos() * half));
        let ends = if kind == 2 { vec![mid] } else if strip[5] == true { vec![a, b] } else if state["flipped"] == true { vec![b] } else { vec![a] };
        for end in ends {
            let d = far(from, end).max(0.1);
            let side = ((end.1 - from.1) / d, -(end.0 - from.0) / d);
            for off in [0.0, 1.4, -1.4, 2.8, -2.8, 4.4, -4.4] {
                let via = (((from.0 + end.0) / 2.0 + side.0 * off).clamp(-4.8, 4.8), ((from.1 + end.1) / 2.0 + side.1 * off).clamp(-6.6, 7.0));
                if off == 0.0 { all.push(vec![from, end]); } else { all.push(vec![from, via, end]); }
            }
        }
    }
    let hills: Vec<_> = state["port"]["hills"].as_array().unwrap().iter().map(|h| ((num(&h[0]), num(&h[1])), num(&h[2]))).collect();
    let clear: Vec<_> = all.iter().filter(|way| (0..60).all(|k| along(way, k as f64 * 0.25).is_none_or(|p| hills.iter().all(|h| far(h.0, p) > h.1 + 0.3)))).cloned().collect();
    if clear.is_empty() { all } else { clear }
}
/// Slides a finger along a way, which takes a moment.
fn draw(game: &mut Player, way: &[Place]) {
    let (x, y) = on_screen(way[0]);
    game.pointer(PointerPhase::Down, x, y).unwrap();
    for k in 1..=8 {
        let p = along(way, length(way) * k as f64 / 8.0 - 0.01).unwrap_or(way[way.len() - 1]);
        let (x, y) = on_screen(p);
        game.pointer(PointerPhase::Move, x, y).unwrap();
        game.frame(0.05).unwrap();
        moment(game);
    }
    let (x, y) = on_screen(way[way.len() - 1]);
    game.pointer(PointerPhase::Move, x, y).unwrap();
    game.pointer(PointerPhase::Up, x, y).unwrap();
}
/// Works a whole shift, looking up three times a second, and gives the close calls and the time it took.
fn work(game: &mut Player, careful: bool) -> (i64, f64) {
    for _ in 0..1500 {
        let state = game.state();
        if num(&state["won"]) > 0.0 { return (num(&state["misses"]) as i64, num(&state["time"])); }
        let planes = state["planes"].as_array().unwrap();
        let free = |p: &Value| p["phase"] == "fly" && num(&p["x"]).abs() < 5.2 && num(&p["z"]).abs() < 7.4;
        let mut job = planes.iter().position(|p| free(p) && num(&p["goal"]) < 0.0);
        if careful && job.is_none() { job = (0..planes.len()).find(|&i| free(&planes[i]) && closest(&state, i, &way(&planes[i])) < 1.1); }
        if let Some(i) = job {
            let ways = choices(&state, i);
            let worth = |way: &Vec<Place>| if careful { closest(&state, i, way).min(1.9) * 3.0 - length(way) * 0.12 } else { -length(way) };
            let best = ways.iter().max_by(|a, b| worth(a).total_cmp(&worth(b))).unwrap();
            if num(&planes[i]["goal"]) < 0.0 || closest(&state, i, best) > closest(&state, i, &way(&planes[i])) + 0.3 { draw(game, best); }
        }
        for _ in 0..6 { game.frame(0.05).unwrap(); moment(game); }
    }
    panic!("shift {} never ends: {}", game.state()["trek"]["level"], game.state()["planes"]);
}

#[test]
fn looking_ahead_lands_everybody_with_few_close_calls() {
    let all: Vec<(i64, i64, i64)> = std::thread::scope(|scope| {
        let parts: Vec<_> = (0..3).map(|part| scope.spawn(move || (1..=25).filter(|n| n % 3 == part).map(|n| {
            let (misses, took) = work(&mut at_shift(n), true);
            let straight = if n % 2 == 0 { work(&mut at_shift(n), false).0 } else { -1 };
            println!("shift {n}: {misses} close calls in {took:.0} s, straight lines {straight}");
            (n, misses, straight)
        }).collect::<Vec<_>>())).collect();
        parts.into_iter().flat_map(|t| t.join().unwrap()).collect()
    });
    let poor: Vec<_> = all.iter().filter(|a| a.1 > 1).collect();
    let both: Vec<_> = all.iter().filter(|a| a.2 >= 0).collect();
    let (careful, careless) = (both.iter().map(|a| a.1).sum::<i64>(), both.iter().map(|a| a.2).sum::<i64>());
    println!("careful {careful}, straight lines {careless}");
    assert!(poor.is_empty(), "too hard for a careful player: {poor:?}");
    assert!(careless > careful * 2 + 12, "drawing without looking costs stars: {careless} against {careful}");
}

#[test]
fn nobody_is_lost_without_a_line() {
    let mut game = at_shift(9);
    for _ in 0..2400 { game.frame(0.05).unwrap(); }
    let state = game.state();
    assert_eq!(state["sent"], state["plan"][1]);
    for plane in state["planes"].as_array().unwrap() { let p = at(plane); assert!(p.0.abs() < 6.2 && p.1.abs() < 8.8, "{plane}"); }
    // And it can still all be landed
    work(&mut game, true);
}

#[test]
fn keys_can_land_a_plane_and_the_wind_turns() {
    let mut game = at_shift(1);
    game.act(&json!(["set", { "planes": [{ "id": 1, "kind": 0, "x": -1.1, "z": -5.0, "a": 0.0, "path": [], "goal": -1, "end": 0, "phase": "fly", "t": 0.0, "safe": 0.0, "lean": 0.0 }], "spot": [-1.1, -4.9], "after": 60.0 }])).unwrap();
    game.key(" ").unwrap(); game.key_up(" ");
    assert_eq!(game.state()["held"], 0);
    // Down to the strip's upper end
    game.key("ArrowDown").unwrap();
    for _ in 0..12 { game.frame(0.05).unwrap(); }
    game.key_up("ArrowDown");
    assert_eq!(game.state()["planes"][0]["goal"], 0, "{}", game.state()["planes"][0]);
    let saved = game.save();
    let mut again = open("goo-airport", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state(), game.state());
    for _ in 0..400 { again.frame(0.02).unwrap(); }
    assert_eq!(again.state()["landed"], 1);
    let mut cape = at_shift(13);
    for _ in 0..500 { cape.frame(0.05).unwrap(); }
    assert_eq!(cape.state()["flipped"], true);
}

#[test]
fn a_shift_thats_done_is_kept() {
    keeps_its_wins("goo-airport", || {
        let mut game = at_shift(1);
        work(&mut game, true);
        for _ in 0..40 { game.frame(0.05).unwrap(); moment(&game); }
    });
}

#[test]
fn there_is_always_another() {
    let game = open("goo-airport", 0, 5).unwrap();
    for n in 21..66 { game.made_level(n).unwrap_or_else(|why| panic!("{n}: {why}")); }
}
