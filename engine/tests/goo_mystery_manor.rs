//! Goo Mystery Manor: every mystery is fair. Hundreds are made, and for each, every answer there could be is tried against
//! what the clues say, worked out here without the game's help: only one is left, and it's the right one. Every room opens,
//! every puzzle has a way, and a bot plays whole cases as a person would. Tapping at random leaves nobody stuck.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};
use std::collections::{HashSet, VecDeque};

const ID: &str = "goo-mystery-manor";

fn n(v: &Value) -> i64 { v.as_i64().unwrap_or_else(|| v.as_f64().unwrap_or_else(|| panic!("{v} isn't a number")) as i64) }
fn list(v: &Value) -> Vec<i64> { v.as_array().unwrap_or_else(|| panic!("{v} isn't a list")).iter().map(n).collect() }
/// Every wait draws too, so nothing a test comes to is a page that can't be drawn.
fn wait(game: &mut Player, seconds: f32) { game.act(&json!(["wait", seconds])).unwrap(); game.items(false).unwrap(); }
fn set(game: &mut Player, what: Value) { game.act(&json!(["set", what])).unwrap(); }
fn has(game: &Player, id: &str) -> bool { game.spots().iter().any(|s| s.id == id) }
fn content() -> Value { serde_json::from_str::<Value>(&read(ID, "game.json")).unwrap()["content"].take() }

/// Opens a case made by hand (1 to 6), or a made one by its length and number.
fn case(number: usize) -> Player {
    let mut game = open(ID, 0, 3).unwrap();
    begin(&mut game, number);
    game
}
fn begin(game: &mut Player, number: usize) {
    if number < 7 {
        set(game, json!({ "mode": "menu", "talk": [], "best": { "1": 1, "2": 1, "3": 1, "4": 1, "5": 1 } }));
        press_spot(game, &format!("case {number}"));
    } else {
        let (size, count) = ((number - 7) % 3, (number - 7) / 3 + 1);
        let mut next = [1, 1, 1];
        next[size] = count;
        set(game, json!({ "mode": "menu", "talk": [], "best": { "1": 1 }, "size": size, "next": next }));
        press_spot(game, "new");
    }
    assert_eq!(n(&game.state()["n"]), number as i64);
}

/// Who was in a room at an hour, as clues and stories tell it: (goo, room, hour).
type Seen = (i64, i64, i64);

/// Whether a clue shows that a story isn't true: that goo was somewhere else, or nobody was there.
fn shows_a_fib(c: &Value, (g, r, t): Seen) -> bool {
    match c["k"].as_str().unwrap() {
        "shut" => n(&c["r"]) == r && (c["at"].is_null() || n(&c["at"]) == t),
        "seat" => n(&c["g"]) == g && n(&c["at"]) == t && n(&c["r"]) != r,
        _ => false,
    }
}

/// Every answer (who, where, when, why) that all the clues and every story they don't show to be untrue allow.
fn answers(m: &Value, content: &Value) -> Vec<[i64; 4]> {
    let goos = m["goos"].as_array().unwrap();
    let clues = m["clues"].as_array().unwrap();
    let mut seen: Vec<Seen> = Vec::new();
    for (g, goo) in goos.iter().enumerate() {
        for (t, r) in list(&goo["at"]).into_iter().enumerate() {
            let said = (g as i64, r, t as i64);
            if r >= 0 && !clues.iter().any(|c| shows_a_fib(c, said)) { seen.push(said); }
        }
    }
    let allowed = |c: &Value, [who, place, when, why]: [i64; 4]| {
        let goo = &goos[who as usize];
        match c["k"].as_str().unwrap() {
            "stuff" => list(&content["stuff"][n(&c["n"]) as usize][2]).contains(&place),
            "storey" => place / 3 == n(&c["n"]),
            "side" => place % 3 == n(&c["n"]),
            "shut" => place != n(&c["r"]) || !c["at"].is_null() && n(&c["at"]) != when,
            "mark" => n(&goo["mark"]) == n(&c["n"]),
            "unmark" => n(&goo["mark"]) != n(&c["n"]),
            "trace" => n(&goo["trace"]) == n(&c["n"]),
            "untrace" => n(&goo["trace"]) != n(&c["n"]),
            "whole" => when > n(&c["at"]),
            "gone" => when < n(&c["at"]),
            "note" => list(&c["of"]).contains(&why),
            "never" => who != n(&c["g"]) || why != n(&c["a"]),
            "seat" => true,
            other => panic!("no such clue: {other}"),
        }
    };
    seen.extend(clues.iter().filter(|c| c["k"] == "seat").map(|c| (n(&c["g"]), n(&c["r"]), n(&c["at"]))));
    let mut left = Vec::new();
    for who in 0..goos.len() as i64 {
        for &place in &list(&m["rooms"]) {
            for when in 0..3 {
                for why in 0..m["reasons"].as_array().unwrap().len() as i64 {
                    let one = [who, place, when, why];
                    // (Whoever did it was alone in the room, and nobody is in two places at once)
                    let alone = seen.iter().all(|&(g, r, t)| t != when || (g == who) == (r == place));
                    if alone && clues.iter().all(|c| allowed(c, one)) { left.push(one); }
                }
            }
        }
    }
    left
}

fn beside(a: i64, b: i64) -> bool { (a / 3 - b / 3).abs() + (a % 3 - b % 3).abs() == 1 }

fn check(m: &Value, content: &Value, number: usize) {
    let truth = ["who", "where", "when", "why"].map(|k| n(&m[k]));
    let goos = m["goos"].as_array().unwrap();
    let clues = m["clues"].as_array().unwrap();
    assert_eq!(answers(m, content), [truth], "mystery {number} has another answer: {m}");
    // Nobody fibs but once, and whoever did it was alone. Every clue is true, and every fib is shown by one that can be found
    let really = |g: usize, t: i64| if n(&goos[g]["lie"]) == t { n(&goos[g]["real"]) } else { n(&goos[g]["at"][t as usize]) };
    for c in clues {
        match c["k"].as_str().unwrap() {
            "seat" => assert_eq!(really(n(&c["g"]) as usize, n(&c["at"])), n(&c["r"]), "mystery {number}: {c}"),
            "shut" => for g in 0..goos.len() { for t in 0..3 { if c["at"].is_null() || n(&c["at"]) == t { assert_ne!(really(g, t), n(&c["r"]), "mystery {number}, goo {g}: {c}"); } } },
            _ => {}
        }
        // It can be found: in a room of the mystery with a place of its own, or told by a goo
        if c["by"].is_null() { assert!(list(&m["rooms"]).contains(&n(&c["room"])) && (0..3).contains(&n(&c["slot"])), "mystery {number}: {c}"); } else { assert!(n(&c["by"]) < goos.len() as i64); }
    }
    let places: HashSet<_> = clues.iter().filter(|c| c["by"].is_null()).map(|c| (n(&c["room"]), n(&c["slot"]))).collect();
    assert_eq!(places.len(), clues.iter().filter(|c| c["by"].is_null()).count(), "mystery {number}: two clues in one place");
    for (g, goo) in goos.iter().enumerate() {
        assert!(list(&m["rooms"]).contains(&n(&goo["stand"])));
        for (t, r) in list(&goo["at"]).into_iter().enumerate() {
            let shown = r >= 0 && clues.iter().any(|c| shows_a_fib(c, (g as i64, r, t as i64)));
            assert_eq!(shown, n(&goo["lie"]) == t as i64, "mystery {number}, goo {g} at hour {t}");
        }
    }
    assert!(n(&goos[truth[0] as usize]["at"][truth[2] as usize]) != truth[1], "mystery {number}: the culprit says so");
    // Opening one room never shuts another, so it's enough that there's always a way on
    let mut open: Vec<i64> = list(&m["rooms"])[..n(&m["free"]) as usize].to_vec();
    let mut locks: Vec<&Value> = m["locks"].as_array().unwrap().iter().collect();
    while !locks.is_empty() {
        let i = locks.iter().position(|l| open.iter().any(|&r| beside(r, n(&l["to"][0])))).unwrap_or_else(|| panic!("mystery {number}: no way to {locks:?} from {open:?}"));
        open.extend(list(&locks.remove(i)["to"]));
    }
    let (mut a, mut b) = (open, list(&m["rooms"]));
    a.sort_unstable();
    b.sort_unstable();
    assert_eq!(a, b, "mystery {number}: rooms that never open, or open twice");
    for lock in m["locks"].as_array().unwrap() { way(lock["kind"].as_str().unwrap(), &lock["p"]); }
}

/// What to press to solve a puzzle, worked out from what a player can see.
fn way(kind: &str, p: &Value) -> Vec<String> {
    let grid = |v: &Value| -> Vec<Vec<i64>> { v.as_array().unwrap().iter().map(list).collect() };
    match kind {
        "gears" => {
            // Each wheel has to reach the one before it, so the first decides them all
            let at: Vec<Vec<f64>> = p["at"].as_array().unwrap().iter().map(|a| a.as_array().unwrap().iter().map(|v| v.as_f64().unwrap()).collect()).collect();
            let (one, now) = (p["one"].as_f64().unwrap(), list(&p["now"]));
            let mut before = now[0];
            let mut all = Vec::new();
            for i in 1..now.len() {
                let far = ((at[i][0] - at[i - 1][0]).hypot(at[i][1] - at[i - 1][1]) / one).round() as i64;
                let wheel = far - before;
                assert!((1..=3).contains(&wheel), "no wheel fits: {p}");
                if i == now.len() - 1 { assert_eq!(wheel, now[i], "the last wheel isn't reached: {p}"); } else { for _ in 0..(wheel - now[i]).rem_euclid(4) { all.push(format!("peg {i}")); } }
                before = wheel;
            }
            for a in &at { assert!(a[0] > 0.05 && a[0] < 0.95 && a[1] > 0.42 && a[1] < 1.24, "a peg is off the board: {p}"); }
            all
        }
        "picture" => {
            let mut now = list(&p["now"]);
            let mut all = Vec::new();
            for i in 0..9 { let j = now.iter().position(|&v| v == i as i64).unwrap(); if j != i { now.swap(i, j); all.extend([format!("bit {i}"), format!("bit {j}")]); } }
            all
        }
        "tune" => list(&p["notes"])[n(&p["done"]) as usize..].iter().map(|i| format!("key {i}")).collect(),
        "scales" => {
            let (w, on) = (list(&p["w"]), p["on"].as_array().unwrap());
            let pick = (0..1u32 << w.len()).find(|set| w.iter().enumerate().filter(|(i, _)| set >> i & 1 == 1).map(|(_, v)| v).sum::<i64>() == n(&p["box"])).expect("no weights add up");
            (0..w.len()).filter(|&i| (pick >> i & 1 == 1) != on[i].as_bool().unwrap()).map(|i| format!("weight {i}")).collect()
        }
        "light" => {
            let (size, row, at) = (n(&p["n"]), n(&p["row"]), grid(&p["grid"]));
            // Goes along the beam, trying each mirror both ways the first time it's met
            fn go(at: &mut Vec<Vec<i64>>, size: i64, (mut r, mut c): (i64, i64), mut way: usize, met: &mut Vec<(i64, i64)>, steps: usize) -> bool {
                if steps > 60 { return false; }
                loop {
                    (r, c) = (r + [0, 1, 0, -1][way], c + [1, 0, -1, 0][way]);
                    if r < 0 || c < 0 || r >= size || c >= size { return false; }
                    match at[r as usize][c as usize] {
                        0 => {}
                        3 => return true,
                        now => {
                            let bounced = |m: i64| if m == 1 { [3, 2, 1, 0][way] } else { [1, 0, 3, 2][way] };
                            if met.contains(&(r, c)) { way = bounced(now); if steps > 60 { return false; } return go(at, size, (r, c), way, met, steps + 1); }
                            met.push((r, c));
                            for kind in [now, 3 - now] { at[r as usize][c as usize] = kind; if go(at, size, (r, c), bounced(kind), met, steps + 1) { return true; } }
                            at[r as usize][c as usize] = now;
                            met.pop();
                            return false;
                        }
                    }
                }
            }
            let mut set = at.clone();
            assert!(go(&mut set, size, (row, -1), 0, &mut Vec::new(), 0), "the light can't get there: {p}");
            let all: Vec<_> = (0..size * size).filter(|i| at[(i / size) as usize][(i % size) as usize] != set[(i / size) as usize][(i % size) as usize]).map(|i| format!("mirror {i}")).collect();
            assert!(!all.is_empty(), "solved already: {p}");
            all
        }
        "lift" => {
            let (up, down, to) = (n(&p["up"]), n(&p["down"]), n(&p["to"]));
            let mut open = VecDeque::from([(n(&p["now"]), Vec::new())]);
            let mut seen = HashSet::from([n(&p["now"])]);
            while let Some((f, path)) = open.pop_front() {
                if f == to { return path; }
                for (by, id) in [(up, "cord up"), (-down, "cord down")] { if (0..10).contains(&(f + by)) && seen.insert(f + by) { let mut next = path.clone(); next.push(id.to_string()); open.push_back((f + by, next)); } }
            }
            panic!("the lift can't get there: {p}")
        }
        "eyes" => {
            let up: Vec<bool> = p["up"].as_array().unwrap().iter().map(|v| v.as_bool().unwrap()).collect();
            let set = (0..512u32).find(|set| (0..9).all(|j| { let taps = (0..9).filter(|&i: &i32| set >> i & 1 == 1 && (i / 3 - j / 3).abs() + (i % 3 - j % 3).abs() < 2).count(); (taps % 2 == 1) == up[j as usize] })).expect("they never sleep");
            assert_ne!(set, 0);
            (0..9).filter(|i| set >> i & 1 == 1).map(|i| format!("face {i}")).collect()
        }
        other => panic!("no such puzzle: {other}"),
    }
}

#[test]
fn hundreds_of_mysteries_have_one_answer_that_can_be_worked_out() {
    let content = &content();
    let (kinds, clues, crimes) = std::thread::scope(|scope| {
        let all: Vec<_> = (0..4).map(|part| scope.spawn(move || {
            let mut game = open(ID, 0, 3).unwrap();
            let (mut kinds, mut clues, mut crimes) = (HashSet::new(), HashSet::new(), HashSet::new());
            for number in (1..=606).filter(|i| i % 4 == part) {
                begin(&mut game, number);
                let m = &game.state()["m"];
                check(m, content, number);
                if number % 7 == 0 { every_clue_can_be_drawn(&mut game); }
                kinds.extend(m["locks"].as_array().unwrap().iter().map(|l| l["kind"].as_str().unwrap().to_string()));
                clues.extend(m["clues"].as_array().unwrap().iter().map(|c| c["k"].as_str().unwrap().to_string()));
                crimes.insert(n(&m["crime"]));
            }
            (kinds, clues, crimes)
        })).collect();
        all.into_iter().map(|t| t.join().unwrap()).reduce(|a, b| (&a.0 | &b.0, &a.1 | &b.1, &a.2 | &b.2)).unwrap()
    });
    assert_eq!((kinds.len(), crimes.len()), (7, 14), "{kinds:?} {crimes:?}");
    assert!(clues.len() >= 12, "{clues:?}");
}

fn every_clue_can_be_drawn(game: &mut Player) {
    let m = game.state()["m"].clone();
    let count = m["clues"].as_array().unwrap().len();
    let cards: Vec<_> = (0..count).map(|i| format!("c{i}")).chain((0..m["goos"].as_array().unwrap().len()).map(|i| format!("g{i}"))).collect();
    for at in 0..cards.len() {
        set(game, json!({ "mode": "board", "talk": [], "help": true, "cards": cards, "at": at }));
        game.items(false).unwrap();
        if at < count { set(game, json!({ "mode": "card", "look": { "c": at, "dust": [], "rubs": 0, "yaw": 0.0, "tilt": 0.0, "seen": 0.0 } })); game.items(false).unwrap(); }
    }
}

#[test]
fn the_same_number_is_the_same_mystery_for_everybody() {
    for number in [7, 8, 9, 2008] {
        let mystery = |seed| { let mut game = open(ID, 0, seed).unwrap(); begin(&mut game, number); game.state()["m"].clone() };
        assert_eq!(mystery(1), mystery(99));
    }
    assert_ne!(case(7).state()["m"], case(10).state()["m"]);
}

/// Lets everybody finish talking, and everything get where it's going.
fn settle(game: &mut Player) {
    wait(game, 0.6);
    for _ in 0..12 { if has(game, "skip") { press_spot(game, "skip"); } wait(game, 0.5); if !has(game, "skip") { break; } }
}
fn mode(game: &Player) -> String { game.state()["mode"].as_str().unwrap().to_string() }
/// Goes to a room by the picture of the whole manor.
fn go_to(game: &mut Player, room: i64) {
    if !has(game, &format!("room {room}")) { press_spot(game, "map"); wait(game, 1.6); }
    press_spot(game, &format!("room {room}"));
    wait(game, 1.6);
}
fn found(game: &Player) -> HashSet<String> { game.state()["cards"].as_array().unwrap().iter().map(|c| c.as_str().unwrap().to_string()).collect() }

/// Finds everything in a mystery by going from room to room, and opens them all.
fn explore(game: &mut Player) {
    settle(game);
    let m = game.state()["m"].clone();
    for _ in 0..40 {
        let open = list(&game.state()["open"]);
        for &room in &open {
            let here: Vec<_> = m["clues"].as_array().unwrap().iter().enumerate().filter(|(i, c)| c["by"].is_null() && n(&c["room"]) == room && !found(game).contains(&format!("c{i}"))).map(|(i, c)| (i, c.clone())).collect();
            let folk: Vec<_> = (0..m["goos"].as_array().unwrap().len()).filter(|g| n(&m["goos"][*g]["stand"]) == room && !found(game).contains(&format!("g{g}"))).collect();
            if here.is_empty() && folk.is_empty() { continue; }
            go_to(game, room);
            for (i, c) in here {
                press_spot(game, &format!("thing {room} {}", c["slot"]));
                wait(game, 1.0);
                match mode(game).as_str() {
                    "turn" => for _ in 0..4 { press_spot(game, "spin right"); }, // (All the way round is a half turn of the mark)
                    "dust" => for step in 0..60 { if mode(game) != "dust" { break; } let (x, y) = (0.17 + (step % 6) as f32 * 0.12, 0.47 + (step / 6) as f32 * 0.12); for phase in [PointerPhase::Down, PointerPhase::Move, PointerPhase::Up] { game.pointer(phase, x, y).unwrap(); } },
                    _ => {}
                }
                wait(game, 0.8);
                assert_eq!(mode(game), "card", "{c} wasn't found");
                assert!(found(game).contains(&format!("c{i}")));
                press_spot(game, "close");
                wait(game, 0.2);
            }
            for g in folk {
                press_spot(game, &format!("goo {g}"));
                wait(game, 1.0);
                settle(game);
                press_spot(game, "whys");
                settle(game);
                press_spot(game, "close");
                wait(game, 1.2);
            }
        }
        let Some((i, lock)) = m["locks"].as_array().unwrap().iter().enumerate().find(|(_, l)| { let to = n(&l["to"][0]); !open.contains(&to) && open.iter().any(|&r| beside(r, to)) }) else { return; };
        go_to(game, n(&lock["to"][0]));
        press_spot(game, &format!("lock {i}"));
        solve(game);
        assert!(list(&game.state()["open"]).contains(&n(&lock["to"][0])), "{lock} didn't open");
    }
    panic!("rooms never end");
}
fn solve(game: &mut Player) {
    let s = game.state();
    let lock = &s["m"]["locks"][n(&s["lock"]) as usize];
    for id in way(lock["kind"].as_str().unwrap(), &s["p"]) { press_spot(game, &id); }
    assert_eq!(mode(game), "house", "{lock} isn't solved");
    wait(game, 1.6);
}
fn accuse(game: &mut Player, [who, place, _, why]: [i64; 4]) {
    if mode(game) == "house" { press_spot(game, "board"); }
    press_spot(game, "name");
    for (part, i) in [("who", who), ("where", place), ("why", why)] { if n(&game.state()["pick"][part]) != i { press_spot(game, &format!("{part} {i}")); } }
    press_spot(game, "accuse");
    settle(game);
}

#[test]
fn whole_cases_can_be_played_as_a_person_would() {
    let content = &content();
    std::thread::scope(|scope| {
        for number in [1, 2, 3, 4, 5, 6, 7, 8, 9] {
            scope.spawn(move || {
                let mut game = case(number);
                explore(&mut game);
                let m = game.state()["m"].clone();
                assert_eq!(found(&game).len(), m["clues"].as_array().unwrap().len() + m["goos"].as_array().unwrap().len(), "case {number}: something can't be found");
                // Everybody who fibbed can be caught, by showing them what doesn't fit
                for (g, goo) in m["goos"].as_array().unwrap().iter().enumerate() {
                    let lie = n(&goo["lie"]);
                    if lie < 0 { continue; }
                    go_to(&mut game, n(&goo["stand"]));
                    press_spot(&mut game, &format!("goo {g}"));
                    wait(&mut game, 1.0);
                    press_spot(&mut game, "give");
                    let i = m["clues"].as_array().unwrap().iter().position(|c| shows_a_fib(c, (g as i64, n(&goo["at"][lie as usize]), lie))).unwrap();
                    while !has(&game, &format!("give c{i}")) { press_spot(&mut game, "later"); }
                    press_spot(&mut game, &format!("give c{i}"));
                    settle(&mut game);
                    assert!(list(&game.state()["shown"]).contains(&(g as i64)));
                    press_spot(&mut game, "close");
                    wait(&mut game, 1.2);
                }
                // A save opens where it was left
                let mut again = open(ID, 0, 3).unwrap();
                assert!(again.restore(&game.save()).unwrap());
                assert_eq!(again.state(), game.state());
                let mut game = again;
                accuse(&mut game, answers(&m, content)[0]);
                assert_eq!((mode(&game).as_str(), n(&game.state()["stars"]), n(&game.state()["best"][number.to_string()])), ("end", 3, 3));
                press_spot(&mut game, "how");
                press_spot(&mut game, "close");
                press_spot(&mut game, "on");
                assert_ne!(n(&game.state()["n"]), number as i64, "there's always another one");
            });
        }
    });
}

/// Only ever asks for hints.
fn by_hints(game: &mut Player) {
    for _ in 0..3000 {
        settle(game);
        match mode(game).as_str() {
            "end" => return,
            "house" | "puzzle" | "board" => press_spot(game, "hint"),
            "turn" => press_spot(game, "spin right"),
            "dust" => press_spot(game, "puff"),
            "name" => { let sure = ["who", "where", "why"].iter().all(|k| n(&game.state()["pick"][k]) >= 0); press_spot(game, if sure { "accuse" } else { "close" }); }
            "show" => press_spot(game, "keep it"),
            "type" => press_spot(game, "digit done"),
            _ => press_spot(game, "close"),
        }
        wait(game, 0.3);
    }
    let s = game.state();
    panic!("the hints never end: {} {} at {}, {}, {}, tip {}, spots {:?}", s["n"], s["mode"], s["at"], s["hinted"], s["cards"], s["tip"], game.spots().iter().map(|s| s.id.clone()).collect::<Vec<_>>());
}

#[test]
fn hints_alone_lead_to_the_end_and_cost_nothing() {
    std::thread::scope(|scope| {
        for number in [1, 3, 6, 10, 11, 12] {
            scope.spawn(move || {
                let mut game = case(number);
                by_hints(&mut game);
                assert_eq!(n(&game.state()["stars"]), 3, "case {number}");
            });
        }
    });
}

#[test]
fn a_wrong_answer_costs_a_star_and_never_the_case() {
    let mut game = case(2);
    settle(&mut game);
    let m = game.state()["m"].clone();
    let right = ["who", "where", "when", "why"].map(|k| n(&m[k]));
    // Somebody who only guesses is nearly always wrong
    let mut random = Random::new(5);
    let rooms = list(&m["rooms"]);
    let mut guesses = 0;
    for _ in 0..6 {
        let guess = [random.below(4) as i64, rooms[random.below(rooms.len())], 0, random.below(4) as i64];
        if [0, 1, 3].iter().all(|&i| guess[i] == right[i]) { continue; }
        let before = n(&game.state()["stars"]);
        accuse(&mut game, guess);
        guesses += 1;
        assert_eq!(n(&game.state()["stars"]), (before - 1).max(1));
        assert_eq!(mode(&game), "board", "the case goes on");
        press_spot(&mut game, "close");
    }
    assert!(guesses > 3);
    accuse(&mut game, right);
    assert_eq!((mode(&game).as_str(), n(&game.state()["best"]["2"])), ("end", 1));
}

#[test]
fn tapping_at_random_leaves_nobody_stuck() {
    std::thread::scope(|scope| {
        for seed in 0..8usize {
            scope.spawn(move || {
                let number = [1, 4, 6, 7, 8, 9, 11, 15][seed];
                let mut game = case(number);
                let mut random = Random::new(seed as u64);
                for _ in 0..700 {
                    let spots: Vec<_> = game.spots().iter().map(|s| s.id.clone()).filter(|id| !["menu", "on"].contains(&id.as_str())).collect();
                    if random.below(5) > 0 && !spots.is_empty() { press_spot(&mut game, &spots[random.below(spots.len())]); } else { press(&mut game, random.part() as f32, random.part() as f32 * 1.4); }
                    wait(&mut game, [0.05, 0.3, 0.6][random.below(3)]);
                    // (On to another mystery is a way out, not a way to get stuck)
                    if n(&game.state()["n"]) != number as i64 { return; }
                }
                by_hints(&mut game);
                assert!(n(&game.state()["best"][number.to_string()]) >= 1);
            });
        }
    });
}

/// Whatever sparkles in a room can be tapped there: nothing stands in front of it.
#[test]
fn nothing_hides_behind_anything_else() {
    for number in [6, 9, 12] {
        let mut game = case(number);
        settle(&mut game);
        let rooms = game.state()["m"]["rooms"].clone();
        set(&mut game, json!({ "open": rooms }));
        for room in list(&rooms) {
            go_to(&mut game, room);
            for slot in 0..3 {
                let id = format!("thing {room} {slot}");
                let spots = game.spots();
                let (x, y) = spots.iter().find(|s| s.id == id).unwrap_or_else(|| panic!("{id} can't be seen from its room")).middle();
                let top = spots.iter().rev().find(|s| x >= s.x && x <= s.x + s.w && y >= s.y && y <= s.y + s.h).unwrap();
                assert_eq!(top.id, id, "case {number}: something is in front of it");
            }
        }
    }
}

/// A controller's buttons press the same keys.
#[test]
fn the_keys_do_what_the_page_says() {
    let mut game = case(1);
    settle(&mut game);
    let key = |game: &mut Player, key: &str| { game.act(&json!(["key", key])).unwrap(); };
    let part = |game: &Player, name: &str| game.state()[name].as_f64().unwrap();
    let was = part(&game, "tx");
    key(&mut game, "d");
    assert!(part(&game, "tx") > was);
    let was = part(&game, "tv");
    key(&mut game, "w");
    assert!(part(&game, "tv") > was);
    key(&mut game, "m");
    assert_eq!(part(&game, "tfar"), 1.0);
    key(&mut game, "Backspace");
    assert_eq!(part(&game, "tfar"), 0.0);
    key(&mut game, "c");
    assert_eq!(mode(&game), "board");
    key(&mut game, "Backspace");
    assert_eq!(mode(&game), "house");
    // The hint's third step goes to somebody and says hello, and from there every page closes with a key
    for _ in 0..3 { key(&mut game, "h"); }
    settle(&mut game);
    assert_eq!(mode(&game), "ask");
    key(&mut game, "Backspace");
    settle(&mut game);
    assert_eq!(mode(&game), "house");
    // Arrow keys turn a thing until its mark shows
    let (i, c) = game.state()["m"]["clues"].as_array().unwrap().iter().cloned().enumerate().find(|(_, c)| c["k"] == "stuff").unwrap();
    go_to(&mut game, n(&c["room"]));
    if !list(&game.state()["open"]).contains(&n(&c["room"])) { press_spot(&mut game, "lock 0"); solve(&mut game); }
    press_spot(&mut game, &format!("thing {} {}", c["room"], c["slot"]));
    wait(&mut game, 1.0);
    for _ in 0..12 { if mode(&game) == "turn" { key(&mut game, "ArrowRight"); wait(&mut game, 0.6); } }
    assert!(found(&game).contains(&format!("c{i}")));
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-mystery-manor", || {
        by_hints(&mut case(1));
    });
}
