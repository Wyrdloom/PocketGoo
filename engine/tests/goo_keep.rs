//! Goo Keep, played by a careful keeper who builds and lays traps, and a careless one who does only what the goals ask.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};
use std::collections::VecDeque;

type At = (usize, usize);

fn num(v: &Value) -> f64 {
    v.as_f64().unwrap_or(0.0)
}
fn grid(v: &Value) -> Vec<Vec<char>> {
    v.as_array().unwrap().iter().map(|row| row.as_str().unwrap().chars().collect()).collect()
}

fn content() -> Value {
    serde_json::from_str::<Value>(&read("goo-keep", "game.json")).unwrap()["content"].clone()
}

/// Opens a lair as if the ones before were done, past its first lines.
fn begin(lair: usize, seed: u64) -> Player {
    let mut game = open("goo-keep", 0, seed).unwrap();
    game.act(&json!(["set", { "reached": lair.max(9), "talk": [], "phase": "map" }])).unwrap();
    if lair > 8 {
        game.act(&json!(["set", { "reached": lair }])).unwrap();
        press_spot(&mut game, "far");
    } else {
        press_spot(&mut game, &format!("stop{lair}"));
    }
    hush(&mut game);
    game
}
fn hush(game: &mut Player) {
    if !game.state()["talk"].as_array().unwrap().is_empty() {
        press_spot(game, "skip");
    }
}
fn run(game: &mut Player, seconds: f64) {
    for _ in 0..(seconds * 20.0).round() as usize {
        game.frame(0.05).unwrap(); common::moment(&game);
    }
}

/// Where a place of the lair is on the canvas, once the view is right over it. (The camera is as in `look_there`)
fn seen(high: f64) -> (f32, f32) {
    let (down, back) = (12.6, 6.45_f64);
    let long = (down * down + back * back).sqrt();
    // How far below the middle it is, and how far ahead
    let (y, z) = (high, -0.55);
    let up = (y * back - z * down) / long;
    let ahead = long - (y * down + z * back) / long;
    (0.5, (0.8 - up / (ahead * 2.0 * (38f64.to_radians() / 2.0).tan())) as f32)
}
/// Taps a square with the view moved over it first.
fn tap(game: &mut Player, (r, c): At) {
    let state = game.state();
    let rock = state["b"]["open"][r].as_str().unwrap().as_bytes()[c] != b'.';
    game.act(&json!(["set", { "cx": c as f64 + 0.5, "cz": r as f64 + 0.5 }])).unwrap();
    let (x, y) = seen(if rock { 0.75 } else { 0.0 });
    press(game, x, y);
}

/// Steps from some squares over the ones a test says yes to.
fn steps(from: &[At], size: At, on: impl Fn(At) -> bool) -> Vec<Vec<usize>> {
    let mut far = vec![vec![usize::MAX; size.1]; size.0];
    let mut todo: VecDeque<At> = from.iter().copied().collect();
    for &(r, c) in from {
        far[r][c] = 0;
    }
    while let Some((r, c)) = todo.pop_front() {
        for (a, b) in [(r + 1, c), (r.wrapping_sub(1), c), (r, c + 1), (r, c.wrapping_sub(1))] {
            if a < size.0 && b < size.1 && far[a][b] == usize::MAX && on((a, b)) {
                far[a][b] = far[r][c] + 1;
                todo.push_back((a, b));
            }
        }
    }
    far
}
/// The way back down to where the steps were counted from.
fn way(far: &[Vec<usize>], from: At) -> Vec<At> {
    let mut all = vec![from];
    let (mut r, mut c) = from;
    while far[r][c] > 0 && far[r][c] < usize::MAX {
        let next = [(r + 1, c), (r.wrapping_sub(1), c), (r, c + 1), (r, c.wrapping_sub(1))].into_iter().find(|&(a, b)| a < far.len() && b < far[0].len() && far[a][b] < far[r][c]);
        let Some(next) = next else { break };
        (r, c) = next;
        all.push(next);
    }
    all
}

struct Outcome {
    won: bool,
    seconds: f64,
    stars: i64,
    robbed: i64,
    home: i64,
    mood: f64,
}

fn lay(game: &mut Player, tray: &str, what: &str, at: At) {
    if game.state()["tray"] != tray {
        press_spot(game, tray);
    }
    if game.state()["tool"] != what {
        press_spot(game, what);
    }
    tap(game, at);
}
fn put_away(game: &mut Player) {
    let tray = game.state()["tray"].as_str().unwrap().to_string();
    if !tray.is_empty() {
        press_spot(game, &tray);
    }
}

/// One moment of a keeper's: at most one thing to build, and some rock to dig.
fn turn(game: &mut Player, careful: bool) {
    let state = game.state();
    let b = &state["b"];
    let m = &b["m"];
    let (land, open, room) = (grid(&b["land"]), grid(&b["open"]), grid(&b["room"]));
    let size = (land.len(), land[0].len());
    let coins = num(&b["coins"]);
    let traps: Vec<At> = b["traps"].as_array().unwrap().iter().map(|t| (num(&t["r"]) as usize, num(&t["c"]) as usize)).collect();
    let goal = m["goals"].get(num(&b["goal"]) as usize).cloned().unwrap_or(Value::Null);
    let squares = |ch: char| -> Vec<At> { (0..size.0).flat_map(|r| (0..size.1).map(move |c| (r, c))).filter(|&(r, c)| room[r][c] == ch).collect() };
    let chair = (num(&b["chair"][0]) as usize + 1, num(&b["chair"][1]) as usize);
    let near = steps(&[chair], size, |(r, c)| open[r][c] == '.');
    // Rock with something in it, by the shortest way through what's soft
    if b["marks"].as_array().unwrap().len() < 3 {
        let through = steps(&[chair], size, |(r, c)| open[r][c] == '.' || "egx".contains(land[r][c]));
        let dug = |far: usize| if careful { far < 40 } else { far < 9 };
        let mut best = (usize::MAX, (0, 0));
        for r in 0..size.0 {
            for c in 0..size.1 {
                let wanted = land[r][c] == 'g' || (land[r][c] == 'x' && careful) || (goal["kind"] == "dig" && land[r][c] == 'e');
                if wanted && through[r][c] < best.0 && dug(through[r][c]) {
                    best = (through[r][c], (r, c));
                }
            }
        }
        if best.0 < usize::MAX {
            put_away(game);
            for (r, c) in way(&through, best.1).into_iter().filter(|&(r, c)| open[r][c] != '.') {
                if !b["marks"].as_array().unwrap().iter().any(|m| num(&m[0]) as usize == r && num(&m[1]) as usize == c) {
                    tap(game, (r, c));
                }
            }
        }
    }
    let allowed = |list: &str, k: &str| m[list].as_array().unwrap().iter().any(|v| v == k);
    let has = |k: &str| num(&b["count"][k]);
    let most = num(&m["most"]);
    // What to build next, as rooms with how many squares each should have
    let mut wants: Vec<(&str, f64)> = Vec::new();
    if goal["kind"] == "room" {
        wants.push((goal["what"].as_str().unwrap(), num(&goal["n"])));
    }
    if goal["kind"] == "goos" || goal["kind"] == "kinds" || goal["kind"] == "smart" || careful {
        wants.push(("n", 3.0));
        let kind = goal["what"].as_str().unwrap_or("");
        wants.extend(match kind { "fidget" => vec![("w", 3.0)], "mope" => vec![("g", 3.0)], "tut" => vec![("l", 3.0)], "lump" => vec![("s", 4.0)], _ => vec![] });
        if goal["kind"] == "smart" {
            wants.push(("l", 3.0));
        }
        if goal["kind"] == "kinds" {
            wants.extend([("w", 3.0), ("g", 3.0), ("l", 3.0)]);
        }
        wants.push(("n", if careful { most.min(9.0) } else { 5.0 }.min(if traps.len() < 3 && careful { 4.0 } else { 9.0 })));
    }
    // Somebody the goal asks for needs a bed too
    let goos = b["all"].as_array().unwrap().iter().filter(|t| t["who"] == "goo").count() as f64;
    if (goal["kind"] == "goos" || goal["kind"] == "kinds" || goal["kind"] == "smart") && has("n") <= goos && has("n") >= 3.0 {
        wants.insert(0, ("n", goos + 1.0));
    }
    if careful {
        wants.splice(1.min(wants.len())..1.min(wants.len()), [("s", 2.0)]);
        wants.extend([("g", 3.0), ("w", 4.0), ("s", 4.0), ("l", 4.0)]);
        if coins > num(&json!(120.0 + has("h") * 60.0)) * 0.85 {
            wants.push(("h", has("h") + 2.0));
        }
    }
    let next_room = wants.iter().find(|(k, n)| allowed("rooms", k) && has(k) < *n).copied();
    // The way heroes come, from the heap back up to each door
    let heap = squares('h');
    let from_heap = steps(&heap, size, |(r, c)| open[r][c] == '.');
    let mut hall: Vec<At> = Vec::new();
    for door in b["doors"].as_array().unwrap() {
        let mut path = way(&from_heap, (num(&door[0]) as usize, num(&door[1]) as usize));
        path.reverse();
        hall.extend(path);
    }
    let narrow = |(r, c): At| [(0, 1), (0, 2), (1, 0), (2, 0), (1, 2), (2, 1), (0, 0), (2, 2)].iter().filter(|(a, d)| open.get((r + a).wrapping_sub(1)).and_then(|row| row.get((c + d).wrapping_sub(1))) == Some(&'.')).count() <= 3;
    let free = |at: At| land[at.0][at.1] == '.' && room[at.0][at.1] == '.' && traps.iter().all(|t| t.0.abs_diff(at.0) + t.1.abs_diff(at.1) >= 3) && b["doors"].as_array().unwrap().iter().all(|d| (num(&d[0]) - at.0 as f64).hypot(num(&d[1]) - at.1 as f64) >= 3.0);
    let kinds: Vec<&str> = m["traps"].as_array().unwrap().iter().filter_map(|k| k.as_str()).collect();
    let wanted_traps = if careful { 10 } else { 0 };
    let asked = goal["kind"] == "traps";
    let next_trap = if asked && !goal["what"].is_null() { goal["what"].as_str() } else if asked || traps.len() < wanted_traps { Some(kinds[(traps.len() * 2 + traps.len() / 3) % kinds.len()]) } else { None };
    let price = |k: &str| (match k { "slime" => 15.0, "spring" => 25.0, "tickle" => 30.0, "gust" => 45.0, _ => 50.0 } * (1.0 + traps.len() as f64 * 0.12) as f64).round();
    // (A Lump wants to see treasure)
    let keep = if goal["kind"] == "coins" { 999.0 } else if goal["what"] == "lump" && has("s") >= 4.0 && has("n") > b["all"].as_array().unwrap().iter().filter(|t| t["who"] == "goo").count() as f64 { 152.0 } else { 0.0 };
    let trap_first = asked || next_room.is_none() || (careful && (traps.len() as f64) < num(&b["time"]) / 28.0 - 0.5 && num(&b["goal"]) >= num(&m["after"]));
    // Old Snorer wakes from springs that go off close to him
    if goal["kind"] == "woke" {
        let (r, c) = (num(&b["snorer"][0]) + 1.0, num(&b["snorer"][1]) + 1.0);
        let away = |at: At| (at.0 as f64 + 0.5 - r).hypot(at.1 as f64 + 0.5 - c);
        let springs = b["traps"].as_array().unwrap().iter().filter(|t| t["kind"] == "spring" && away((num(&t["r"]) as usize, num(&t["c"]) as usize)) < 5.0).count();
        if springs < 4 {
            if coins >= price("spring") && let Some(&at) = hall.iter().filter(|&&at| free(at) && away(at) < 5.0).min_by(|&&x, &&y| away(x).total_cmp(&away(y))) {
                lay(game, "traps", "trap spring", at);
            }
            return;
        }
    }
    if trap_first && let Some(k) = next_trap {
        if coins - price(k) >= keep && let Some(&at) = hall.iter().find(|&&at| narrow(at) && free(at)) {
            lay(game, "traps", &format!("trap {k}"), at);
        }
        return;
    }
    if let Some((k, _)) = next_room {
        let cost = match k { "n" | "h" => 8.0, "w" => 14.0, "l" => 16.0, _ => 10.0 };
        if coins - cost < keep {
            return;
        }
        // In the cave, with the library at one end and the workshop at the other
        let spots = (0..size.0).flat_map(|r| (0..size.1).map(move |c| (r, c))).filter(|&(r, c)| land[r][c] == '.' && room[r][c] == '.' && near[r][c] < 12 && !narrow((r, c)) && !traps.contains(&(r, c)));
        let own = squares(k.chars().next().unwrap());
        let at = spots.min_by_key(|&(r, c)| {
            let side = match k { "l" => c * 3, "w" => (size.1 - c) * 3, "h" => 40, "g" => 20 + near[r][c], _ => 10 + near[r][c] };
            side + own.iter().map(|o| o.0.abs_diff(r) + o.1.abs_diff(c)).min().unwrap_or(0) * if k == "h" || k == "w" || k == "l" { 9 } else { 2 }
        });
        if let Some(at) = at {
            lay(game, "rooms", &format!("room {k}"), at);
        }
    }
}

fn play(lair: usize, seed: u64, careful: bool, minutes: f64) -> Outcome {
    let mut game = begin(lair, seed);
    let loud = std::env::var("LOUD").is_ok();
    let (mut seconds, mut won) = (0.0, false);
    while seconds < minutes * 60.0 {
        run(&mut game, 1.0);
        seconds += 1.0;
        hush(&mut game);
        if game.state()["phase"] == "won" {
            won = true;
            break;
        }
        turn(&mut game, careful);
        if loud && seconds % 20.0 == 0.0 {
            let s = game.state();
            let b = &s["b"];
            println!("{seconds:>4} goal {} coins {} dug {} rooms {} traps {} home {} robbed {} mood {:.0} goos {:?}", b["goal"], b["coins"], b["dug"], b["count"], b["traps"].as_array().unwrap().len(), b["home"], b["robbed"], num(&b["mood"]), b["all"].as_array().unwrap().iter().filter(|t| t["who"] == "goo").map(|t| format!("{}:{}", t["kind"].as_str().unwrap(), t["does"].as_str().unwrap())).collect::<Vec<_>>());
        }
        // A moment when a hero is in trouble close to home, for a picture
        if std::env::var("KEEP_FUN").is_ok() && seconds > 100.0 {
            let s = game.state();
            let all = s["b"]["all"].as_array().unwrap();
            let near = |t: &Value, reach: f64| (num(&t["x"]) - num(&s["b"]["chair"][1])).abs() < 4.0 && (num(&t["z"]) - num(&s["b"]["chair"][0])).abs() < reach;
            if all.iter().any(|t| t["who"] == "hero" && near(t, 7.0) && ["slime", "tickle", "chest"].iter().any(|k| t["trick"] == *k)) && all.iter().filter(|t| t["who"] == "goo" && near(t, 7.0)).count() >= 3 {
                println!("STATE {s}");
                break;
            }
        }
        if let Ok(path) = std::env::var("KEEP_AT") && seconds == path.parse::<f64>().unwrap() {
            println!("STATE {}", game.state());
            break;
        }
    }
    let s = game.state();
    let count = |k: &str| num(&s["b"][k]) as i64;
    Outcome { won, seconds, stars: num(&s["won_stars"]) as i64, robbed: count("robbed"), home: count("home"), mood: num(&s["b"]["mood"]) }
}

#[test]
#[ignore = "It only prints how lairs go"]
fn how_lairs_go() {
    let only: usize = std::env::var("LAIR").ok().and_then(|m| m.parse().ok()).unwrap_or(0);
    let seed: u64 = std::env::var("SEED").ok().and_then(|m| m.parse().ok()).unwrap_or(1);
    let last: usize = std::env::var("LAST").ok().and_then(|m| m.parse().ok()).unwrap_or(8);
    let from: usize = std::env::var("FROM").ok().and_then(|m| m.parse().ok()).unwrap_or(1);
    let all = if only > 0 { only..=only } else { from..=last };
    let careful: &[bool] = match std::env::var("CARE").as_deref() { Ok("yes") => &[true], Ok("no") => &[false], _ => &[true, false] };
    let list: Vec<(usize, bool)> = all.flat_map(|l| careful.iter().map(move |c| (l, *c))).collect();
    for part in list.chunks(6) {
        std::thread::scope(|s| {
            for &(lair, careful) in part {
                s.spawn(move || {
                    let o = play(lair, seed, careful, 20.0);
                    println!("lair {lair} careful {careful}: won {} after {} s, {} stars, robbed {}, home {}, mood {:.0}", o.won, o.seconds, o.stars, o.robbed, o.home, o.mood);
                });
            }
        });
    }
}

/// Plays several lairs at once.
fn play_all(lairs: &[(usize, u64, bool)], minutes: f64) -> Vec<Outcome> {
    lairs.chunks(6).flat_map(|part| std::thread::scope(|s| part.iter().map(|&(lair, seed, careful)| s.spawn(move || play(lair, seed, careful, minutes))).collect::<Vec<_>>().into_iter().map(|one| one.join().unwrap()).collect::<Vec<_>>())).collect()
}

/// How a careful keeper does in these lairs, played once for every test that asks.
const CAREFUL: [usize; 10] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 20];
fn careful() -> &'static [Outcome] {
    static WENT: std::sync::OnceLock<Vec<Outcome>> = std::sync::OnceLock::new();
    WENT.get_or_init(|| play_all(&CAREFUL.map(|lair| (lair, 1, true)), 20.0))
}

#[test]
fn a_careful_keeper_wins_every_lair() {
    for (lair, one) in CAREFUL.iter().zip(careful()) {
        assert!(one.won, "Lair {lair} wasn't won: {} sent home", one.home);
        assert!(one.stars >= 2, "Lair {lair} gave {} stars", one.stars);
        assert!((60.0..900.0).contains(&one.seconds), "Lair {lair} took {} seconds", one.seconds);
    }
}

#[test]
fn a_careless_keeper_does_worse_but_still_gets_there() {
    let lairs = [4, 8];
    let well: Vec<_> = CAREFUL.iter().zip(careful()).filter(|(lair, _)| lairs.contains(lair)).map(|(_, one)| one).collect();
    let badly = play_all(&lairs.map(|lair| (lair, 1, false)), 60.0);
    let badly: Vec<_> = badly.iter().collect();
    assert_eq!(well.len(), badly.len());
    let sum = |all: &[&Outcome], f: fn(&Outcome) -> f64| all.iter().map(|one| f(one)).sum::<f64>();
    assert!(badly.iter().all(|one| one.won), "A lair can't be finished once it goes badly");
    assert!(sum(&badly, |one| one.stars as f64) <= sum(&well, |one| one.stars as f64) - 2.0);
    assert!(sum(&badly, |one| one.robbed as f64) >= sum(&well, |one| one.robbed as f64) + 3.0);
    assert!(sum(&badly, |one| one.seconds) > sum(&well, |one| one.seconds) * 1.4);
    assert!(sum(&badly, |one| one.mood) < sum(&well, |one| one.mood));
}

#[test]
fn something_is_dug_and_a_goo_moves_in_within_half_a_minute() {
    let mut game = open("goo-keep", 0, 4).unwrap();
    hush(&mut game);
    let (mut dug, mut home) = (0.0, 0.0);
    for second in 1..=30 {
        run(&mut game, 1.0);
        hush(&mut game);
        turn(&mut game, true);
        let b = &game.state()["b"];
        if dug == 0.0 && num(&b["dug"]) > 0.0 {
            dug = second as f64;
        }
        if home == 0.0 && b["all"].as_array().unwrap().iter().any(|t| t["who"] == "goo") {
            home = second as f64;
        }
    }
    assert!(dug > 0.0 && home > 0.0, "Dug after {dug} seconds, and a goo after {home}");
}

/// The lair with some of what's in it changed.
fn change(game: &mut Player, f: impl FnOnce(&mut Value)) {
    let mut b = game.state()["b"].clone();
    f(&mut b);
    game.act(&json!(["set", { "b": b }])).unwrap();
}

#[test]
fn everything_marked_gets_dug() {
    let mut game = begin(1, 3);
    let land = grid(&game.state()["b"]["land"]);
    let wanted: Vec<At> = (10..24).flat_map(|r| (1..14).map(move |c| (r, c))).filter(|&(r, c)| "eg".contains(land[r][c])).take(60).collect();
    let marks: Vec<Value> = wanted.iter().map(|(r, c)| json!([r, c, 0])).collect();
    change(&mut game, |b| b["marks"] = json!(marks));
    let mut seconds = 0;
    while seconds < 240 && !game.state()["b"]["marks"].as_array().unwrap().is_empty() {
        run(&mut game, 1.0);
        hush(&mut game);
        seconds += 1;
    }
    let land = grid(&game.state()["b"]["land"]);
    let left: Vec<_> = wanted.iter().filter(|(r, c)| land[*r][*c] != '.').collect();
    assert!(left.is_empty(), "Still there after {seconds} seconds: {left:?}");
}

#[test]
fn a_keeper_with_nothing_left_can_go_on() {
    let mut game = begin(8, 2);
    change(&mut game, |b| b["coins"] = json!(0));
    run(&mut game, 90.0);
    let coins = num(&game.state()["b"]["coins"]);
    // Enough for two beds and a trap, before any hero has come
    assert!(coins >= 50.0, "Only {coins} shinies after a minute and a half");
}

#[test]
fn whoever_the_goal_asks_for_moves_into_a_full_lair() {
    let mut game = begin(5, 2);
    change(&mut game, |b| {
        b["goal"] = json!(2);
        b["m"]["most"] = json!(2);
        b["coins"] = json!(200);
        let row: Vec<char> = b["room"][24].as_str().unwrap().chars().collect();
        let open = b["open"][24].as_str().unwrap().to_string();
        let laid: String = row.iter().zip(open.chars()).enumerate().map(|(c, (k, o))| if o == '.' && *k == '.' { if c < 11 { 'n' } else { 's' } } else { *k }).collect();
        b["room"][24] = json!(laid);
        b["count"]["n"] = json!(9);
        b["count"]["s"] = json!(4);
    });
    let mut came = false;
    for _ in 0..60 {
        run(&mut game, 1.0);
        hush(&mut game);
        came |= game.state()["b"]["all"].as_array().unwrap().iter().any(|t| t["kind"] == "lump");
    }
    assert!(came, "No Lump came: {}", game.state()["b"]["count"]);
}

/// A lair with a goo in it, and the goo's place in the list.
fn with_a_goo() -> (Player, usize) {
    let mut game = begin(2, 5);
    for _ in 0..40 {
        run(&mut game, 1.0);
        hush(&mut game);
        turn(&mut game, true);
        put_away(&mut game);
        if let Some(i) = game.state()["b"]["all"].as_array().unwrap().iter().position(|t| t["who"] == "goo" && t["does"] != "arrive") {
            return (game, i);
        }
    }
    panic!("Nobody moved in");
}

#[test]
fn a_goo_can_be_picked_up_put_down_and_poked_until_it_sulks() {
    let (mut game, i) = with_a_goo();
    assert!(game.key("g").unwrap());
    let state = game.state();
    let id = num(&state["b"]["all"][i]["id"]);
    assert_eq!(num(&state["held"]), id);
    // Down on the floor in front of the chair
    let at = (num(&state["b"]["chair"][0]) as usize + 2, num(&state["b"]["chair"][1]) as usize);
    tap(&mut game, at);
    let state = game.state();
    let goo = &state["b"]["all"][i];
    assert_eq!(num(&state["held"]), 0.0);
    assert!((num(&goo["x"]) - at.1 as f64 - 0.5).abs() < 0.7 && (num(&goo["z"]) - at.0 as f64 - 0.5).abs() < 0.7, "It's at {}, {}", goo["x"], goo["z"]);
    // One poke hurries it, and many are too much
    game.key("g").unwrap();
    press_spot(&mut game, "poke");
    let state = game.state();
    assert!(num(&state["b"]["all"][i]["quick"]) > num(&state["b"]["time"]));
    for _ in 0..5 {
        game.key("g").unwrap();
        if num(&game.state()["held"]) > 0.0 {
            press_spot(&mut game, "poke");
        }
    }
    assert_eq!(game.state()["b"]["all"][i]["does"], "sulk");
}

#[test]
fn a_lair_can_be_played_with_keys_only() {
    let mut game = begin(1, 6);
    let hold = |game: &mut Player, key: &str, seconds: f64| {
        game.key(key).unwrap();
        run(game, seconds);
        game.key_up(key);
    };
    let chair = game.state()["b"]["chair"].clone();
    game.act(&json!(["set", { "cur": [num(&chair[1]) + 0.5, num(&chair[0]) + 1.5] }])).unwrap();
    let before = num(&game.state()["b"]["count"]["n"]);
    game.key("2").unwrap();
    game.key("z").unwrap();
    hold(&mut game, "Enter", 0.1);
    assert_eq!(num(&game.state()["b"]["count"]["n"]), before + 1.0);
    // Off to the right until there's rock
    game.key("Backspace").unwrap();
    hold(&mut game, "ArrowRight", 0.55);
    hold(&mut game, "Enter", 0.1);
    run(&mut game, 8.0);
    assert!(num(&game.state()["b"]["dug"]) >= 1.0, "The keys are at {}", game.state()["cur"]);
}

#[test]
fn sliding_looks_around_and_paints() {
    let mut game = begin(1, 7);
    let slide = |game: &mut Player, from: (f32, f32), to: (f32, f32)| {
        game.pointer(PointerPhase::Down, from.0, from.1).unwrap();
        for k in 1..=12 {
            let part = k as f32 / 12.0;
            game.pointer(PointerPhase::Move, from.0 + (to.0 - from.0) * part, from.1 + (to.1 - from.1) * part).unwrap();
            game.frame(0.02).unwrap(); common::moment(&game);
        }
        game.pointer(PointerPhase::Up, to.0, to.1).unwrap();
    };
    let before = game.state();
    slide(&mut game, (0.3, 0.9), (0.3, 0.6));
    let after = game.state();
    assert!(num(&after["cz"]) > num(&before["cz"]) + 1.0);
    assert!(after["b"]["marks"].as_array().unwrap().is_empty());
    // With Dig chosen, over the rock right of the cave
    press_spot(&mut game, "dig");
    game.act(&json!(["set", { "cx": 15.5, "cz": 14.5 }])).unwrap();
    let (_, y) = seen(0.75);
    slide(&mut game, (0.35, y), (0.7, y));
    assert!(game.state()["b"]["marks"].as_array().unwrap().len() >= 3, "{}", game.state()["b"]["marks"]);
}

#[test]
fn a_saved_lair_goes_on_as_it_was() {
    let mut game = begin(4, 8);
    for _ in 0..90 {
        run(&mut game, 1.0);
        hush(&mut game);
        turn(&mut game, true);
    }
    let saved = game.save();
    let mut again = open("goo-keep", 0, 8).unwrap();
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state()["b"]["land"], game.state()["b"]["land"]);
    assert_eq!(again.state()["b"]["count"], game.state()["b"]["count"]);
    assert_eq!(again.state()["b"]["traps"].as_array().unwrap().len(), game.state()["b"]["traps"].as_array().unwrap().len());
    for _ in 0..30 {
        run(&mut again, 1.0);
        hush(&mut again);
        turn(&mut again, true);
    }
    assert!(num(&again.state()["b"]["time"]) > num(&game.state()["b"]["time"]) + 25.0);
}

#[test]
fn every_hand_made_lair_is_sound() {
    let content = content();
    let lairs = content["lairs"].as_array().unwrap();
    assert_eq!(lairs.len(), 8);
    for lair in lairs {
        let (name, rows) = (lair["name"].as_str().unwrap(), grid(&lair["rows"]));
        let size = (rows.len(), rows[0].len());
        assert!(rows.iter().all(|row| row.len() == size.1), "{name}");
        let all = |ch: char| -> Vec<At> { (0..size.0).flat_map(|r| (0..size.1).map(move |c| (r, c))).filter(|&(r, c)| rows[r][c] == ch).collect() };
        assert_eq!((all('T').len(), all('h').len(), all('x').len(), all('b').len()), (1, 4, 1, 1), "{name}");
        let walk = steps(&all('h'), size, |(r, c)| ".Dhb".contains(rows[r][c]));
        assert!(all('D').iter().chain(&all('b')).all(|&(r, c)| walk[r][c] < usize::MAX), "{name}");
        // Everything worth digging for can be dug to
        let dig = steps(&all('h'), size, |(r, c)| ".Dhbegx".contains(rows[r][c]));
        assert!(all('g').iter().chain(&all('x')).all(|&(r, c)| dig[r][c] < usize::MAX), "{name}");
        for row in 0..size.0 {
            assert!("#D".contains(rows[row][0]) && "#D".contains(rows[row][size.1 - 1]), "{name} is open at row {row}");
        }
    }
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-keep", || {
        assert!(play(1, 1, true, 20.0).won);
    });
}
