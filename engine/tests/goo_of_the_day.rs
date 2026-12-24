//! Goo of the Day: bots do every day's challenge for well over a year ahead, by playing it, and check the days, the streak,
//! and that help always gets there.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{
    Player, PointerPhase,
    crates::{KINDS, Yard, fewest},
};
use serde_json::{Value, json};
use std::collections::HashSet;

const GAME: &str = "goo-of-the-day";
/// Thursday, December 24, 2026
const FIRST: i64 = 20_811;
const KIND_COUNT: i64 = 14;

fn set(game: &mut Player, parts: Value) { game.act(&json!(["set", parts])).unwrap(); }
fn int(v: &Value) -> i64 { v.as_i64().unwrap_or_else(|| v.as_f64().unwrap_or_else(|| panic!("{v} is no number")) as i64) }
fn num(v: &Value) -> f64 { v.as_f64().unwrap_or_else(|| panic!("{v} is no number")) }
fn list(v: &Value) -> &Vec<Value> { v.as_array().unwrap_or_else(|| panic!("{v} is no list")) }
fn key(game: &mut Player, name: &str) { game.key(name).unwrap(); game.key_up(name); }
fn wait(game: &mut Player, seconds: f64) { for _ in 0..(seconds / 0.02).ceil() as i32 { game.frame(0.02).unwrap(); common::moment(&game); } }

/// The home screen on a day, with the story told.
fn home(day: i64) -> Player {
    let mut game = open(GAME, 0, 5).unwrap();
    game.set_today(day);
    set(&mut game, json!({ "talk": [], "told": ["start", "king", "week"] }));
    game
}
fn on_day(day: i64) -> Player {
    let mut game = home(day);
    press_spot(&mut game, "today");
    assert_eq!(game.state()["screen"], "play");
    game
}
fn practice(kind: i64, hard: bool, before: i64) -> Player {
    let mut game = home(FIRST);
    let number = |n: i64| (0..KIND_COUNT).map(|i| if i == kind { n } else { 0 }).collect::<Vec<_>>();
    set(&mut game, json!({ "screen": "list", "done": number(if hard { 2 } else { 0 }), "tries": number(before) }));
    press_spot(&mut game, &format!("more{kind}"));
    game
}
fn is_over(game: &Player) -> bool { let s = game.state(); num(&s["won"]) > 0.0 || s["screen"] == "end" }

/// The ways to catch every goo, as places in the list at each catch.
fn catch_all(goos: &[(i64, i64, String)], at: (i64, i64), hat: &str) -> Option<Vec<usize>> {
    if goos.is_empty() { return Some(Vec::new()); }
    (0..goos.len()).find_map(|i| {
        let (r, c, ref next) = goos[i];
        let (dr, dc) = (r - at.0, c - at.1);
        let open = || {
            let steps = dr.abs().max(dc.abs());
            (1..steps).all(|n| !goos.iter().any(|g| (g.0, g.1) == (at.0 + dr.signum() * n, at.1 + dc.signum() * n)))
        };
        let can = match hat { "R" => (dr == 0 || dc == 0) && open(), "B" => dr.abs() == dc.abs() && open(), "N" => dr.abs() * dc.abs() == 2, _ => dr.abs().max(dc.abs()) == 1 };
        if !can { return None; }
        let mut rest = goos.to_vec();
        rest.remove(i);
        let mut way = catch_all(&rest, (r, c), next)?;
        way.insert(0, i);
        Some(way)
    })
}

fn sort_jars(jars: Vec<Vec<i64>>, cap: usize) -> Option<Vec<(usize, usize)>> {
    let mut seen = HashSet::new();
    let mut line = std::collections::VecDeque::from([(jars, Vec::new())]);
    while let Some((now, way)) = line.pop_front() {
        if now.iter().all(|j| j.is_empty() || (j.len() == cap && j.iter().all(|g| *g == j[0]))) { return Some(way); }
        let mut name = now.clone();
        name.sort();
        if !seen.insert(name) { continue; }
        for from in 0..now.len() {
            for to in 0..now.len() {
                if from == to || now[from].is_empty() || now[to].len() == cap || now[to].last().is_some_and(|g| Some(g) != now[from].last()) { continue; }
                let mut next = now.clone();
                let color = *now[from].last().unwrap();
                while next[from].last() == Some(&color) && next[to].len() < cap { let g = next[from].pop().unwrap(); next[to].push(g); }
                line.push_back((next, [way.clone(), vec![(from, to)]].concat()));
            }
        }
    }
    None
}

/// Does the challenge that's open, only by what a player can press.
fn solve(game: &mut Player) -> Result<(), String> {
    let state = game.state();
    let c = &state["c"];
    match int(&state["kind"]) {
        0 => {
            let turn = num(&c["turn"]);
            let tilt = num(&c["tilt"]);
            for _ in 0..(tilt.abs() / 3.0).round() as i32 { key(game, if tilt > 0.0 { "ArrowUp" } else { "ArrowDown" }); }
            let left = if turn > 180.0 { 360.0 - turn } else { turn };
            for _ in 0..(left / 3.0).round() as i32 { key(game, if turn > 180.0 { "ArrowRight" } else { "ArrowLeft" }); }
            wait(game, 0.5);
        }
        1 => {
            let rows: Vec<String> = list(&c["rows"]).iter().map(|r| r.as_str().unwrap().into()).collect();
            let yard = Yard::new(&rows).unwrap();
            let at = |v: &Value| yard.square(int(&v[0]) as i32, int(&v[1]) as i32).unwrap();
            let crates: Vec<_> = list(&c["crates"]).iter().map(|k| (at(k), KINDS[0].1)).collect();
            let way = fewest(&yard, yard.stand(&crates, at(&c["you"])).unwrap()).ok_or("the crates can't get home")?;
            for (square, side) in way {
                let (r, k) = yard.squares[usize::from(square)];
                let (dr, dc) = [(-1, 0), (0, 1), (1, 0), (0, -1)][usize::from(side)];
                walk(game, (r as i64 - dr, k as i64 - dc));
                key(game, ["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft"][usize::from(side)]);
            }
        }
        2 => {
            for letter in c["word"].as_str().unwrap().chars() { key(game, &letter.to_lowercase().to_string()); }
            press_spot(game, "try");
        }
        3 => {
            let size = int(&c["size"]);
            for r in 0..size {
                for k in 0..size {
                    let mask = int(&c["mask"][r as usize][k as usize]);
                    let turned = |times: i64| (0..times % 4).fold(mask, |m, _| (m * 2) % 16 + m / 8);
                    let mut turns = int(&c["turns"][r as usize][k as usize]);
                    while turned(turns) != mask && !is_over(game) { press_spot(game, &format!("k{}", r * size + k)); turns += 1; }
                }
            }
        }
        4 => {
            for _ in 0..40_000 {
                if is_over(game) { break; }
                let s = game.state();
                let slabs = list(&s["c"]["slabs"]);
                let last = &slabs[slabs.len() - 1];
                if (num(&s["c"]["at"]) - num(&last[slabs.len() % 2])).abs() < 0.12 { key(game, " "); }
                game.frame(0.02).unwrap(); common::moment(&game);
            }
        }
        5 => for round in list(&c["rounds"]) { press_spot(game, &format!("k{}", int(&round["odd"]))); wait(game, 0.9); },
        6 => {
            let way = list(&c["answer"]);
            for pair in way.windows(2) {
                let (dr, dc) = (int(&pair[1][0]) - int(&pair[0][0]), int(&pair[1][1]) - int(&pair[0][1]));
                key(game, match (dr, dc) { (-1, _) => "ArrowUp", (1, _) => "ArrowDown", (_, 1) => "ArrowRight", _ => "ArrowLeft" });
            }
        }
        7 => {
            let goos: Vec<_> = list(&c["goos"]).iter().map(|g| (int(&g[0]), int(&g[1]), g[2].as_str().unwrap().to_string())).collect();
            for i in catch_all(&goos, (int(&c["you"][0]), int(&c["you"][1])), c["hat"].as_str().unwrap()).ok_or("nobody can catch them all")? { press_spot(game, &format!("k{i}")); }
        }
        8 => {
            let jars = list(&c["jars"]).iter().map(|j| list(j).iter().map(int).collect()).collect();
            for (from, to) in sort_jars(jars, int(&c["cap"]) as usize).ok_or("the jars can't be sorted")? { press_spot(game, &format!("k{from}")); press_spot(game, &format!("k{to}")); }
        }
        9 => {
            let tune = list(&c["seq"]);
            for long in int(&c["long"]) as usize..=tune.len() {
                for _ in 0..2000 { if int(&game.state()["c"]["show"]) < 0 { break; } game.frame(0.02).unwrap(); common::moment(&game); }
                for one in &tune[..long] { press_spot(game, &format!("k{}", int(one))); }
            }
        }
        10 => {
            for (i, gap) in list(&c["gaps"]).iter().enumerate() {
                let want = num(&gap[0]) + num(&gap[1]) / 2.0;
                game.pointer(PointerPhase::Down, 0.5, 0.8).unwrap();
                while num(&game.state()["c"]["long"]) < want { game.frame(0.02).unwrap(); common::moment(&game); }
                game.pointer(PointerPhase::Up, 0.5, 0.8).unwrap();
                wait(game, 1.3);
                if int(&game.state()["c"]["at"]) != i as i64 + 1 { return Err(format!("gap {i} wasn't crossed")); }
            }
        }
        11 => {
            let size = int(&c["size"]) as usize;
            for r in 0..size { for k in 0..size { if c["answer"][r][k] == true && !is_over(game) { press_spot(game, &format!("k{}", r * size + k)); } } }
        }
        12 => for round in list(&c["rounds"]) {
            let total: i64 = list(&round["rows"]).iter().flat_map(list).map(int).sum();
            let at = list(&round["options"]).iter().position(|o| int(o) == total).ok_or("the right number isn't there")?;
            press_spot(game, &format!("k{at}"));
            wait(game, 1.0);
        },
        _ => {
            let want = num(&c["answer"]);
            for _ in 0..want.abs().round() as i32 { key(game, if want > 0.0 { "ArrowRight" } else { "ArrowLeft" }); }
            key(game, "Enter");
            wait(game, 3.0);
        }
    }
    if is_over(game) { Ok(()) } else { Err("it isn't done".into()) }
}
/// Walks to a square with the arrow keys, around the walls and crates.
fn walk(game: &mut Player, to: (i64, i64)) {
    let state = game.state();
    let c = &state["c"];
    let open = |(r, k): (i64, i64)| c["rows"][r as usize].as_str().unwrap().as_bytes()[k as usize] != b'#' && !list(&c["crates"]).iter().any(|b| (int(&b[0]), int(&b[1])) == (r, k));
    let mut line = vec![((int(&c["you"][0]), int(&c["you"][1])), Vec::new())];
    let mut i = 0;
    while line[i].0 != to {
        let (at, keys) = line[i].clone();
        for (name, dr, dc) in [("ArrowUp", -1, 0), ("ArrowRight", 0, 1), ("ArrowDown", 1, 0), ("ArrowLeft", 0, -1)] {
            let next = (at.0 + dr, at.1 + dc);
            if open(next) && !line.iter().any(|l| l.0 == next) { line.push((next, [keys.clone(), vec![name]].concat())); }
        }
        i += 1;
    }
    for name in line[i].1.clone() { key(game, name); }
}

/// Many at once, on a few threads.
fn each(all: impl Iterator<Item = i64>, check: impl Fn(i64) -> Result<(), String> + Sync) {
    let all: Vec<i64> = all.collect();
    let next = std::sync::atomic::AtomicUsize::new(0);
    let wrong = std::sync::Mutex::new(Vec::new());
    std::thread::scope(|scope| for _ in 0..4 {
        scope.spawn(|| while let Some(&one) = all.get(next.fetch_add(1, std::sync::atomic::Ordering::Relaxed)) {
            if let Err(what) = check(one) { wrong.lock().unwrap().push(format!("{one}: {what}")); }
        });
    });
    let wrong = wrong.into_inner().unwrap();
    assert!(wrong.is_empty(), "{}", wrong.join("\n"));
}

#[test]
fn every_day_of_the_next_400_can_be_done_with_three_stars() {
    each(FIRST..FIRST + 400, |day| {
        let mut game = on_day(day);
        let kind = int(&game.state()["kind"]);
        solve(&mut game).map_err(|e| format!("kind {kind}, {e}"))?;
        wait(&mut game, 1.5);
        let state = game.state();
        let kept = &state["album"][0];
        if (int(&kept[0]), int(&kept[1])) == (day, 3) && state["screen"] == "end" { Ok(()) } else { Err(format!("kind {kind} was kept as {kept}")) }
    });
}

#[test]
fn no_kind_comes_back_within_a_week_and_weekends_are_harder() {
    let days: Vec<(i64, bool)> = (FIRST..FIRST + 400).map(|day| { let s = on_day(day).state(); (int(&s["kind"]), s["hard"] == true) }).collect();
    for (i, (kind, hard)) in days.iter().enumerate() {
        assert!(!days[i.saturating_sub(7)..i].iter().any(|d| d.0 == *kind), "day {i} has {kind} again");
        // (The first is a Thursday)
        assert_eq!(*hard, [2, 3].contains(&(i % 7)), "day {i}");
    }
    for kind in 0..KIND_COUNT { assert!(days.iter().filter(|d| d.0 == kind).count() >= 25, "kind {kind} is rare"); }
    // The orders of the weeks aren't all alike
    let orders: HashSet<Vec<i64>> = days[4..].chunks_exact(7).map(|w| w.iter().map(|d| d.0).collect()).collect();
    assert!(orders.len() > 40, "only {} orders", orders.len());
}

#[test]
fn a_day_is_the_same_for_everybody_and_never_the_same_twice() {
    let mut seen = HashSet::new();
    for day in FIRST..FIRST + 400 {
        let state = on_day(day).state();
        assert!(seen.insert(format!("{} {}", state["kind"], state["c"])) || int(&state["kind"]) == 0, "day {day} was there before: {state}");
    }
    for day in FIRST..FIRST + 14 {
        let mut other = open(GAME, 0, 99).unwrap();
        other.set_today(day);
        set(&mut other, json!({ "talk": [], "told": ["start", "king", "week"], "tries": [3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3] }));
        press_spot(&mut other, "today");
        assert_eq!(on_day(day).state()["c"], other.state()["c"]);
    }
}

#[test]
fn practice_can_always_be_done_too() {
    each(0..KIND_COUNT * 12, |n| {
        let mut game = practice(n % KIND_COUNT, n / KIND_COUNT >= 6, n / KIND_COUNT);
        solve(&mut game).map_err(|e| format!("practice of kind {}, {e}", n % KIND_COUNT))?;
        wait(&mut game, 1.5);
        let state = game.state();
        if list(&state["album"]).is_empty() && state["screen"] == "end" { Ok(()) } else { Err("practice was kept as a day".into()) }
    });
}

#[test]
fn help_is_there_for_every_kind_and_costs_stars_but_never_the_day() {
    each(0..KIND_COUNT * 2, |n| {
        let (kind, hard) = (n % KIND_COUNT, n >= KIND_COUNT);
        let mut game = practice(kind, hard, 40);
        // Asked for over and over, it does most kinds by itself, and what's left is easier
        for _ in 0..70 {
            if is_over(&game) { break; }
            press_spot(&mut game, "help");
            wait(&mut game, 0.45);
            if kind == 2 && list(&game.state()["c"]["typed"]).len() == 5 { press_spot(&mut game, "try"); }
        }
        let alone = [0, 1, 2, 3, 6, 7, 8, 11];
        if alone.contains(&kind) && kind != 1 && kind != 7 && !is_over(&game) { return Err(format!("help never finishes kind {kind}")); }
        // (Crates and hats are only shown, and the rest needs a hand)
        for _ in 0..80 {
            if is_over(&game) { break; }
            let state = game.state();
            let c = &state["c"];
            match kind {
                1 => { press_spot(&mut game, "help"); let face = num(&game.state()["c"]["face"]) as i64; key(&mut game, match face { 180 => "ArrowUp", 90 => "ArrowRight", 0 => "ArrowDown", _ => "ArrowLeft" }); }
                7 => {
                    press_spot(&mut game, "help");
                    let c = game.state()["c"].clone();
                    let i = list(&c["goos"]).iter().position(|g| g[0] == c["show"][0] && g[1] == c["show"][1]).ok_or("help shows nobody")?;
                    press_spot(&mut game, &format!("k{i}"));
                }
                12 => { let round = &c["rounds"][int(&c["at"]) as usize]; for i in 0..4 { if !list(&c["out"]).contains(&json!(i)) && round["options"][i] == round["total"] { press_spot(&mut game, &format!("k{i}")); break; } } wait(&mut game, 1.0); }
                5 => { press_spot(&mut game, &format!("k{}", int(&c["rounds"][int(&c["at"]) as usize]["odd"]))); wait(&mut game, 1.0); }
                13 => { key(&mut game, "Enter"); wait(&mut game, 3.0); let now = game.state(); if !is_over(&game) { let by = num(&now["c"]["answer"]) - num(&now["c"]["angle"]); for _ in 0..by.abs().round() as i32 { key(&mut game, if by > 0.0 { "ArrowRight" } else { "ArrowLeft" }); } } }
                _ => { solve(&mut game)?; }
            }
        }
        if !is_over(&game) { return Err(format!("kind {kind} never ends")); }
        wait(&mut game, 1.5);
        if int(&game.state()["stars"]) >= 1 && int(&game.state()["stars"]) < 3 { Ok(()) } else { Err(format!("kind {kind} gave {} stars", game.state()["stars"])) }
    });
}

#[test]
fn careless_play_earns_fewer_stars() {
    // Tapping whatever, and asking for help when nothing comes of it
    let stars = std::sync::Mutex::new(Vec::new());
    each(0..56, |n| {
        let mut game = on_day(FIRST + n);
        let mut luck = n as u64 * 7919 + 3;
        let mut next = |most: usize| { luck = luck.wrapping_mul(6_364_136_223_846_793_005).wrapping_add(1_442_695_040_888_963_407); (luck >> 40) as usize % most };
        for turn in 0..60 {
            if is_over(&game) { break; }
            // (The arrow keys and Space can also find the way home)
            if game.state()["screen"] == "home" { press_spot(&mut game, "today"); }
            let spots: Vec<String> = game.spots().iter().filter(|s| s.id.starts_with('k')).map(|s| s.id.clone()).collect();
            if turn % 15 == 14 { press_spot(&mut game, "help"); }
            else if spots.is_empty() { key(&mut game, ["ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight", " "][next(5)]); }
            else { let i = next(spots.len()); press_spot(&mut game, &spots[i]); }
            wait(&mut game, 0.3);
        }
        stars.lock().unwrap().push(if is_over(&game) { wait(&mut game, 1.5); int(&game.state()["stars"]) } else { 0 });
        Ok(())
    });
    let stars = stars.into_inner().unwrap();
    let best = stars.iter().filter(|s| **s == 3).count();
    assert!(best * 5 < stars.len(), "careless play got three stars {best} times in {}", stars.len());
}

#[test]
fn missed_days_wait_a_week_and_a_streak_forgives() {
    let mut game = home(FIRST);
    let streak = |game: &mut Player| {
        // (Said on the home screen's badge)
        let drawn = format!("{:?}", game.items(true).unwrap());
        drawn.split("Streak: ").nth(1).map_or(0, |s| s.split(' ').next().unwrap().parse::<i64>().unwrap())
    };
    let play = |game: &mut Player, spot: &str| { press_spot(game, spot); solve(game).unwrap(); wait(game, 1.5); set(game, json!({ "talk": [] })); press_spot(game, "home"); };
    play(&mut game, "today");
    assert_eq!(streak(&mut game), 1);
    // The next day is still open, so nothing's lost
    game.set_today(FIRST + 1);
    wait(&mut game, 0.1);
    assert_eq!(streak(&mut game), 1);
    // One missed day is forgiven
    game.set_today(FIRST + 2);
    wait(&mut game, 0.1);
    play(&mut game, "today");
    assert_eq!(streak(&mut game), 2);
    // Three missed ones aren't, until some are caught up on
    game.set_today(FIRST + 6);
    wait(&mut game, 0.1);
    play(&mut game, "today");
    assert_eq!(streak(&mut game), 1);
    let before = game.state()["album"].clone();
    play(&mut game, "day4");
    assert_eq!(streak(&mut game), 4);
    let album = game.state()["album"].clone();
    assert!(list(&before).iter().all(|day| list(&album).contains(day)));
    assert!(list(&album).windows(2).all(|pair| int(&pair[0][0]) < int(&pair[1][0])), "{album}");
    // Yesterday's too, which makes the whole of it, and it's all there when it's opened again
    play(&mut game, "day5");
    assert_eq!(streak(&mut game), 5);
    let mut again = open(GAME, 0, 5).unwrap();
    again.set_today(FIRST + 6);
    assert!(again.restore(&game.save()).unwrap());
    assert_eq!(again.state()["album"], game.state()["album"]);
    assert_eq!(streak(&mut again), 5);
}

#[test]
fn a_challenge_goes_on_after_it_is_closed() {
    for kind in 0..KIND_COUNT {
        let mut game = practice(kind, false, 3);
        wait(&mut game, 0.3);
        let mut again = open(GAME, 0, 5).unwrap();
        again.set_today(FIRST);
        assert!(again.restore(&game.save()).unwrap());
        assert_eq!(again.state()["c"], game.state()["c"]);
        solve(&mut again).unwrap_or_else(|e| panic!("kind {kind}: {e}"));
    }
    // One left for the home screen goes on from there
    let mut game = on_day(FIRST);
    let before = game.state()["c"].clone();
    press_spot(&mut game, "home");
    press_spot(&mut game, "today");
    assert_eq!(game.state()["c"], before);
}

#[test]
fn sharing_tells_how_it_went_and_nothing_of_the_challenge() {
    let mut game = on_day(FIRST);
    assert_eq!(game.status().unwrap().share, "");
    solve(&mut game).unwrap();
    wait(&mut game, 1.5);
    let words = game.status().unwrap().share;
    assert!(words.starts_with("Goo of the Day, December 24\n⭐⭐⭐"), "{words}");
    let data: Value = serde_json::from_str(&common::read(GAME, "game.json")).unwrap();
    for kind in list(&data["content"]["kinds"]) { for part in ["name", "game"] { assert!(!words.contains(kind[part].as_str().unwrap()), "{words}"); } }
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-of-the-day", || {
        let mut game = practice(1, false, 0);
        solve(&mut game).unwrap();
        wait(&mut game, 1.5);
    });
}

/// A plank that was growing under a finger when the game was saved waits for the next one.
#[test]
fn a_plank_stops_growing_when_its_finger_is_gone() {
    let mut game = practice(10, false, 1);
    let before = game.state()["c"]["phase"].clone();
    game.pointer(PointerPhase::Down, 0.5, 1.0).unwrap();
    wait(&mut game, 0.3);
    assert_eq!(game.state()["c"]["phase"], "grow");
    let mut again = open(GAME, 0, 5).unwrap();
    again.set_today(FIRST);
    assert!(again.restore(&game.save()).unwrap());
    wait(&mut again, 4.0);
    assert_eq!(again.state()["c"]["phase"], before);
    assert_eq!(again.state()["slips"], 0);
    // The finger that's still down goes on, and lets it go
    wait(&mut game, 0.2);
    game.pointer(PointerPhase::Up, 0.5, 1.0).unwrap();
    assert_eq!(game.state()["c"]["phase"], "tip");
}
