//! Goo Railways: a bot plays every line with the same presses a player has. A careful one, who picks cheap ways, gives trains
//! room to pass, and buys seats before engines, wins each with three stars, and a careless one does clearly worse. Any jam
//! can be put right for free, nothing that's taken away costs anything, and earning while away can't be fooled by the clock.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};
use std::collections::BinaryHeap;

const NOON: i64 = 1_800_000_000;
const WIDE: f64 = 12.6;

struct Line {
    game: Player,
    careful: bool,
    /// Pairs of stations with a train for them, so the bot buys each once.
    plans: Vec<Vec<usize>>,
    last_buy: f64,
}

fn int(v: &Value) -> i64 {
    v.as_f64().unwrap_or_else(|| panic!("not a number: {v}")) as i64
}

impl Line {
    fn new(number: u64, careful: bool) -> Self {
        let mut game = open("goo-railways", 0, 1).unwrap();
        game.set_clock(NOON);
        if number > 1 {
            // (As if the ones before were won)
            game.act(&json!(["set", { "phase": "won", "wait": 0.0, "talk": [], "reached": number, "stars": vec![1; number as usize - 1] }])).unwrap();
            game.act(&json!(["set", { "b": { "n": number - 1 } }])).ok();
            let mut b = game.state()["b"].clone();
            b["n"] = json!(number - 1);
            game.act(&json!(["set", { "b": b }])).unwrap();
            press_spot(&mut game, "on");
        }
        let mut line = Self { game, careful, plans: Vec::new(), last_buy: -99.0 };
        line.hush();
        assert_eq!(int(&line.b()["n"]), number as i64);
        line
    }

    fn b(&self) -> Value {
        self.game.state()["b"].clone()
    }
    /// Coins, for a test that isn't about earning them.
    fn give(&mut self, coins: i64) {
        let mut b = self.b();
        b["coins"] = json!(coins);
        self.game.act(&json!(["set", { "b": b }])).unwrap();
    }
    fn has(&self, id: &str) -> bool {
        self.game.spots().iter().any(|s| s.id == id)
    }
    fn press(&mut self, id: &str) {
        press_spot(&mut self.game, id);
    }
    fn hush(&mut self) {
        while self.has("skip") {
            self.press("skip");
        }
    }
    fn close(&mut self) {
        for id in ["shut", "cancel"] {
            if self.has(id) {
                self.press(id);
            }
        }
    }
    fn wait(&mut self, seconds: f64) {
        for _ in 0..(seconds / 0.05).ceil() as usize {
            self.game.frame(0.05).unwrap(); common::moment(&self.game);
        }
    }
    fn phase(&self) -> String {
        self.game.state()["phase"].as_str().unwrap().to_string()
    }

    fn seen(&self, x: f64, z: f64) -> (f32, f32) {
        let s = self.game.state();
        ((0.5 + (x - s["cx"].as_f64().unwrap()) / WIDE) as f32, (0.735 + (z - s["cz"].as_f64().unwrap()) * 0.79 / WIDE) as f32)
    }
    /// Moves the view until a row can be pressed, with the keys for it.
    fn show(&mut self, z: f64) {
        self.close();
        self.scroll(z, 0.16, 1.24);
    }
    fn scroll(&mut self, z: f64, top: f32, low: f32) {
        for _ in 0..200 {
            let (_, y) = self.seen(6.0, z);
            if (top..low).contains(&y) {
                break;
            }
            let key = if y < top { "w" } else { "s" };
            let before = self.game.state()["cz"].clone();
            self.game.key(key).unwrap();
            self.game.frame(0.05).unwrap(); common::moment(&self.game);
            self.game.key_up(key);
            if self.game.state()["cz"] == before {
                break;
            }
        }
    }

    /// Drags over squares, from the middle of one to the next.
    fn drag(&mut self, way: &[(f64, f64)]) {
        self.close();
        self.scroll((way[0].1 + way[way.len() - 1].1) / 2.0, 0.55, 0.9);
        let (x, y) = self.seen(way[0].0, way[0].1);
        self.game.pointer(PointerPhase::Down, x, y).unwrap();
        for pair in way.windows(2) {
            for step in 1..=3 {
                let part = f64::from(step) / 3.0;
                let (x, y) = self.seen(pair[0].0 + (pair[1].0 - pair[0].0) * part, pair[0].1 + (pair[1].1 - pair[0].1) * part);
                self.game.pointer(PointerPhase::Move, x, y).unwrap();
            }
        }
        let (x, y) = self.seen(way[way.len() - 1].0, way[way.len() - 1].1);
        self.game.pointer(PointerPhase::Up, x, y).unwrap();
    }

    fn tap(&mut self, x: f64, z: f64) {
        self.show(z);
        let (x, y) = self.seen(x, z);
        press(&mut self.game, x, y);
    }

    /// Squares a train can go on from here, by the track that's there.
    fn linked(&self, b: &Value, a: usize, to: usize) -> bool {
        let mut seen = vec![a];
        let mut next = vec![a];
        while let Some(y) = next.pop() {
            for end in 0..2 {
                for l in b["links"][y][end].as_array().unwrap() {
                    let other = int(&l["to"]) as usize;
                    if !seen.contains(&other) {
                        seen.push(other);
                        next.push(other);
                    }
                }
            }
        }
        seen.contains(&to)
    }

    /// The best way for new track between two stations: the cheapest for a careful player, and the straightest for one who
    /// never looks at the prices.
    fn plan(&self, b: &Value, from: usize, to: usize) -> Option<(i64, Vec<usize>)> {
        let (w, h) = (int(&b["w"]) as usize, int(&b["h"]) as usize);
        let ends = |s: usize| {
            let (r, c) = (int(&b["st"][s]["r"]), int(&b["st"][s]["c"]));
            [c - 2, c + 2].into_iter().filter(|c| (0..w as i64).contains(c)).map(|c| r as usize * w + c as usize).filter(|q| int(&b["open"][q / w][q % w]) == 0).collect::<Vec<_>>()
        };
        let price = |q: usize| {
            if int(&b["rail"][q]) != 0 {
                return 0;
            }
            match b["rows"][q / w].as_str().unwrap().as_bytes()[q % w] {
                b'~' => 22,
                b'^' => 26,
                b't' => 8,
                _ => 4,
            }
        };
        let step = |q: usize| if self.careful { price(q) * 10 + 11 } else { 10 };
        let goals = ends(to);
        let mut best = vec![i64::MAX; w * h];
        let mut came = vec![usize::MAX; w * h];
        let mut heap = BinaryHeap::new();
        for q in ends(from) {
            best[q] = step(q);
            heap.push((-best[q], q));
        }
        while let Some((d, q)) = heap.pop() {
            if -d > best[q] {
                continue;
            }
            if goals.contains(&q) {
                let mut way = vec![q];
                while came[way[way.len() - 1]] != usize::MAX {
                    way.push(came[way[way.len() - 1]]);
                }
                way.reverse();
                return Some((way.iter().map(|q| price(*q)).sum(), way));
            }
            let (r, c) = (q / w, q % w);
            for (dr, dc) in [(0i64, 1i64), (1, 0), (0, -1), (-1, 0)] {
                let (nr, nc) = (r as i64 + dr, c as i64 + dc);
                if nr < 0 || nc < 0 || nr >= h as i64 || nc >= w as i64 {
                    continue;
                }
                let n = nr as usize * w + nc as usize;
                if int(&b["open"][n / w][n % w]) != 0 {
                    continue;
                }
                let far = best[q] + step(n);
                if far < best[n] {
                    best[n] = far;
                    came[n] = q;
                    heap.push((-far, n));
                }
            }
        }
        None
    }

    /// Lays track from one station to another, a part at a time, as a thumb on a phone would.
    fn lay(&mut self, from: usize, to: usize) -> bool {
        let b = self.b();
        let Some((cost, way)) = self.plan(&b, from, to) else { return false };
        if cost > int(&b["coins"]) {
            return false;
        }
        let w = int(&b["w"]) as usize;
        let middle = |q: usize| ((q % w) as f64 + 0.5, (q / w) as f64 + 0.5);
        let station = |s: usize| (b["st"][s]["c"].as_f64().unwrap() + 0.5, b["st"][s]["r"].as_f64().unwrap() + 0.5);
        let mut points = vec![station(from)];
        points.extend(way.iter().map(|q| middle(*q)));
        points.push(station(to));
        let mut at = 0;
        while at + 1 < points.len() {
            let mut end = (at + 9).min(points.len() - 1);
            // (Never a last part that's too short to drag)
            if points.len() - 1 - end < 3 {
                end = points.len() - 1;
            }
            self.drag(&points[at..=end]);
            at = end;
        }
        let b = self.b();
        assert!(self.linked(&b, from, to), "the track from {from} to {to} of line {} didn't join: {way:?}", b["n"]);
        true
    }

    fn station(&mut self, s: usize) {
        let b = self.b();
        self.tap(b["st"][s]["c"].as_f64().unwrap() + 0.5, b["st"][s]["r"].as_f64().unwrap() - 1.0);
    }

    fn buy_train(&mut self, stops: &[usize]) -> bool {
        self.close();
        let had = self.b()["trains"].as_array().unwrap().len();
        self.press("trains");
        if !self.has("add") {
            return false;
        }
        self.press("add");
        for s in stops {
            self.station_stop(*s);
        }
        self.press("done");
        self.close();
        self.b()["trains"].as_array().unwrap().len() > had
    }
    fn station_stop(&mut self, s: usize) {
        let b = self.b();
        let (x, z) = (b["st"][s]["c"].as_f64().unwrap() + 0.5, b["st"][s]["r"].as_f64().unwrap() - 0.6);
        self.scroll(z, 0.16, 1.24);
        let (x, y) = self.seen(x, z);
        press(&mut self.game, x, y);
    }

    fn second(&mut self, s: usize) -> bool {
        self.station(s);
        let ok = self.has("second");
        if ok {
            self.press("second");
        }
        self.close();
        ok
    }

    /// What trains there should be for the stations that are open: each made good goes from its source to a town.
    fn wanted(b: &Value) -> Vec<Vec<usize>> {
        let kinds: Vec<&str> = b["st"].as_array().unwrap().iter().map(|s| s["k"].as_str().unwrap()).collect();
        let near = |a: usize, i: usize| (int(&b["st"][a]["r"]) - int(&b["st"][i]["r"])).abs() + (int(&b["st"][a]["c"]) - int(&b["st"][i]["c"])).abs();
        let towns: Vec<usize> = (0..kinds.len()).filter(|&i| kinds[i] == "town" || kinds[i] == "castle").collect();
        let mut all = vec![vec![towns[0], towns[1]]];
        let goal_town = b["goals"][int(&b["goal"]) as usize]["to"].as_u64().map(|t| t as usize);
        for (source, maker) in [("farm", "bakery"), ("mine", "works"), ("camp", "maker"), ("field", "parlour")] {
            if let (Some(a), Some(m)) = (kinds.iter().position(|k| *k == source), kinds.iter().position(|k| *k == maker)) {
                let town = goal_town.filter(|t| towns.contains(t)).unwrap_or_else(|| *towns.iter().min_by_key(|&&t| near(m, t)).unwrap());
                all.push(vec![a, m, town]);
            }
        }
        for &t in &towns[2..] {
            all.push(vec![t, *towns.iter().filter(|&&o| o != t).min_by_key(|&&o| near(t, o)).unwrap()]);
        }
        all
    }

    fn play(&mut self) {
        self.hush();
        if self.phase() != "play" {
            return;
        }
        let b = self.b();
        // A jam comes before anything else, for somebody who minds
        if self.careful && self.has("jam") {
            self.press("jam");
            if self.has("second") && int(&b["coins"]) >= 60 { self.press("second"); } else if self.has("lift") { self.press("lift"); }
            self.close();
            return;
        }
        // Of two wishes, one or the other by the line's number
        if self.has("goal") && b["goals"][int(&b["goal"]) as usize]["k"] == "choose" {
            self.press("goal");
            self.press(&format!("wish{}", int(&b["n"]) % 2));
            return;
        }
        let count = b["st"].as_array().unwrap().len();
        // Every station joined to the one that's cheapest to reach
        for s in 1..count {
            if (0..s).any(|o| self.linked(&b, s, o)) {
                continue;
            }
            let to = if self.careful { (0..s).filter_map(|o| self.plan(&b, s, o).map(|p| (p.0, o))).min().map(|p| p.1) } else { Some(s - 1) };
            if let Some(o) = to {
                self.lay(s, o);
            }
            return;
        }
        let trains = b["trains"].as_array().unwrap().clone();
        let coins = int(&b["coins"]);
        if self.careful {
            // Room to pass at every stop, before a second train
            if !trains.is_empty() {
                for s in 0..count {
                    if b["yards"][s]["two"] != true {
                        if coins >= 60 { self.second(s); }
                        return;
                    }
                }
            }
            for want in Self::wanted(&b) {
                if !self.plans.contains(&want) {
                    if coins >= 170 && self.buy_train(&want) { self.plans.push(want); }
                    return;
                }
            }
            // Longer trains, and then faster ones
            for (i, t) in trains.iter().enumerate() {
                let (wagons, fast) = (t["wag"].as_array().unwrap(), int(&t["fast"]) as usize);
                let id = if wagons.len() < 3 && coins >= 90 { format!("w{}", wagons.len()) } else if fast < 2 && coins >= [130, 220][fast] { "speed".to_string() } else { continue };
                let goods = wagons.iter().any(|w| w == "truck");
                self.press("trains");
                self.press(&format!("t{i}"));
                self.press(&id);
                // (A new wagon has seats, unless it's all trucks: goods need trucks more)
                if id.starts_with('w') && goods && wagons.iter().filter(|w| *w == "truck").count() < 2 && self.b()["trains"][i]["wag"][wagons.len()] == "seat" { self.press(&id); }
                self.close();
                return;
            }
        } else if self.has("jam") && self.last_buy + 20.0 < b["time"].as_f64().unwrap() {
            // Whatever's in the way goes, and nothing changes
            self.last_buy = b["time"].as_f64().unwrap();
            self.press("jam");
            self.press("lift");
            self.close();
        } else if coins >= 170 && trains.len() < 8 && self.last_buy + 4.0 < b["time"].as_f64().unwrap() {
            // One more train is surely the answer
            self.last_buy = b["time"].as_f64().unwrap();
            let all = Self::wanted(&b);
            let want = all.iter().find(|w| !self.plans.contains(w)).cloned().unwrap_or_else(|| all[trains.len() % all.len()].clone());
            if self.buy_train(&want) { self.plans.push(want); }
        }
    }

    /// Plays until it's won or so many days have gone by.
    fn run(&mut self, days: f64) {
        for _ in 0..3 { self.play(); }
        let dump = std::env::var("DUMP").ok().map(|v| (v, std::env::var("AT").unwrap_or_default().parse::<f64>().unwrap_or(4.4)));
        while self.phase() == "play" && self.b()["time"].as_f64().unwrap() < days * 80.0 {
            if let Some((folder, at)) = &dump && (self.b()["time"].as_f64().unwrap() / 80.0 - at).abs() < 0.026 {
                let mut state = self.game.state();
                state["told"] = json!([]);
                std::fs::write(format!("{folder}/{}{}.json", if self.careful { "a" } else { "b" }, self.b()["n"]), state.to_string()).unwrap();
            }
            self.play();
            self.wait(2.0);
        }
        self.wait(2.0);
        self.hush();
    }
    fn says(&self) -> String {
        let (s, b) = (self.game.state(), self.b());
        let cheer = (b["happy"].as_f64().unwrap() + 4.0) / (b["happy"].as_f64().unwrap() + b["grumpy"].as_f64().unwrap() + 4.0);
        format!("{} {} goal {} of {}, day {:.1} (of {}), cheer {:.0}%, jammed {:.0}s, earned {}, trains {}, stars {}", b["n"], b["name"], b["goal"], b["goals"].as_array().unwrap().len(), b["time"].as_f64().unwrap() / 80.0 + 1.0, b["days"], cheer * 100.0, b["jammed"].as_f64().unwrap(), b["earned"], b["trains"].as_array().unwrap().len(), s["won_stars"])
    }
}

/// Some lines at once, on a few processors.
fn on_all(numbers: std::ops::RangeInclusive<u64>, check: impl Fn(u64) + Sync) {
    let next = std::sync::atomic::AtomicU64::new(*numbers.start());
    std::thread::scope(|all| {
        for _ in 0..8 {
            all.spawn(|| loop {
                let n = next.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                if n > *numbers.end() { break; }
                check(n);
            });
        }
    });
}

fn won(line: &Line) -> i64 {
    if line.phase() == "won" { int(&line.game.state()["won_stars"]) } else { 0 }
}

/// Every line made by hand, and some of those the game makes, with time to spare for somebody slower than a bot.
#[test]
fn every_line_can_be_won_with_three_stars_and_careless_play_does_worse() {
    on_all(1..=12, |n| {
        let mut good = Line::new(n, true);
        let days = good.b()["days"].as_f64().unwrap();
        good.run(days);
        assert_eq!(won(&good), 3, "{}", good.says());
        let took = good.b()["time"].as_f64().unwrap() / 80.0;
        assert!(took < days * 0.85, "line {n} leaves too little time: {}", good.says());
        let mut bad = Line::new(n, false);
        bad.run(days);
        assert!(won(&bad) < 2, "careless play does too well: {}", bad.says());
    });
}

/// Lines the game makes ask for a choice between two different wishes, and both can be won in time.
#[test]
fn either_wish_on_a_made_line_can_be_won() {
    let kinds = std::sync::Mutex::new(std::collections::BTreeSet::new());
    on_all(9..=20, |n| {
        let line = Line::new(n, true);
        let goals = line.b()["goals"].as_array().unwrap().clone();
        let two = goals.iter().find(|g| g["k"] == "choose").unwrap_or_else(|| panic!("line {n} has no wish"))["two"].clone();
        assert_ne!((&two[0]["k"], &two[0]["what"]), (&two[1]["k"], &two[1]["what"]), "line {n}");
        for wish in two.as_array().unwrap() {
            assert!(int(&wish["n"]) > 1 && !line.game.state()["b"].is_null(), "{wish}");
            kinds.lock().unwrap().insert(wish["k"].as_str().unwrap().to_string());
        }
    });
    assert_eq!(kinds.into_inner().unwrap().len(), 3, "Goos ask for rides or goods, coins, and bigger towns");
    on_all(13..=16, |n| {
        let mut line = Line::new(n, true);
        // (The one the other test doesn't choose)
        let mut b = line.b();
        for goal in b["goals"].as_array_mut().unwrap() {
            if goal["k"] == "choose" { goal["two"].as_array_mut().unwrap().reverse(); }
        }
        line.game.act(&json!(["set", { "b": b }])).unwrap();
        let days = line.b()["days"].as_f64().unwrap();
        line.run(days);
        assert!(won(&line) >= 2, "{}", line.says());
    });
}

/// Two trains, and room for one at each end.
fn jammed() -> Line {
    let mut line = Line::new(1, true);
    assert!(line.lay(1, 0));
    assert!(line.buy_train(&[0, 1]));
    line.give(300);
    assert!(line.buy_train(&[1, 0]));
    line.wait(8.0);
    assert!(line.has("jam"), "two trains with one platform at each end should jam: {}", line.b()["trains"]);
    line
}

#[test]
fn a_jam_can_be_put_right_for_free() {
    let mut line = jammed();
    let earned = int(&line.b()["earned"]);
    let coins = int(&line.b()["coins"]);
    line.wait(10.0);
    assert_eq!(int(&line.b()["earned"]), earned, "nothing moves in a jam");
    // Lifting one off lets the other go on
    line.press("jam");
    line.press("lift");
    assert_eq!(int(&line.b()["coins"]), coins);
    line.wait(1.0);
    assert!(!line.has("jam"));
    assert!(line.b()["trains"].as_array().unwrap().iter().any(|t| t["st"] == "run"), "{}", line.b()["trains"]);
    // Giving one back for all it cost puts it right for good
    let paid = int(&line.b()["trains"][1]["paid"]);
    let coins = int(&line.b()["coins"]);
    line.press("trains");
    line.press("t1");
    line.press("sell");
    assert_eq!(int(&line.b()["coins"]), coins + paid);
    line.wait(60.0);
    assert!(!line.has("jam") && int(&line.b()["earned"]) > earned, "{}", line.says());
    // And so does a second platform, with both trains
    let mut line = jammed();
    line.press("jam");
    line.press("second");
    let earned = int(&line.b()["earned"]);
    line.wait(60.0);
    assert!(!line.has("jam") && int(&line.b()["earned"]) > earned + 20, "{}", line.says());
}

/// Two trains meet halfway, each on its own side, and pass.
#[test]
fn trains_pass_at_a_passing_place() {
    let mut line = jammed();
    line.press("jam");
    line.press("second");
    let b = line.b();
    let w = int(&b["w"]);
    // Three straight squares, away from any station
    let straight: Vec<i64> = (0..b["rail"].as_array().unwrap().len() as i64).filter(|&q| [-w, 0, w].iter().all(|d| b["rail"].get((q + d).max(0) as usize).is_some_and(|m| int(m) == 5))).collect();
    let mid = straight[straight.len() / 2];
    line.wait(3.0);
    line.give(200);
    for _ in 0..200 {
        // (Never while a train is on that very track)
        if int(&line.b()["busy"][mid as usize]) == 0 { break; }
        line.wait(0.1);
    }
    line.tap((mid % w) as f64 + 0.5, (mid / w) as f64 + 0.5);
    let coins = int(&line.b()["coins"]);
    line.press("pass");
    assert_eq!(int(&line.b()["coins"]), coins - 40);
    let place = line.b()["yards"].as_array().unwrap().len() - 1;
    let mut both = false;
    for _ in 0..1600 {
        line.wait(0.05);
        let b = line.b();
        let held = &b["yards"][place]["held"];
        both |= int(&held[0]) != 0 && int(&held[1]) != 0 && held[0] != held[1];
        // One train at a time on any track between
        for t in b["trains"].as_array().unwrap() {
            if t["st"] == "run" { for q in t["leg"]["tiles"].as_array().unwrap() { assert_eq!(b["busy"][int(q) as usize], t["id"]); } }
        }
    }
    assert!(both && !line.has("jam"), "{}", line.says());
    // Taking it away again costs nothing, and the trains go on
    line.tap((mid % w) as f64 + 0.5, (mid / w) as f64 + 0.5);
    if !line.has("drop") { line.close(); line.wait(4.0); line.tap((mid % w) as f64 + 0.5, (mid / w) as f64 + 0.5); }
    let coins = int(&line.b()["coins"]);
    line.press("drop");
    assert_eq!(int(&line.b()["coins"]), coins + 40);
    let earned = int(&line.b()["earned"]);
    line.wait(60.0);
    assert!(int(&line.b()["earned"]) > earned, "{}", line.says());
}

#[test]
fn what_is_taken_away_gives_back_all_it_cost() {
    let mut line = Line::new(3, true);
    let coins = int(&line.b()["coins"]);
    line.careful = false;
    assert!(line.lay(1, 0));
    let spent = coins - int(&line.b()["coins"]);
    assert!(spent > 50, "over the river: {spent}");
    let b = line.b();
    let q = b["rail"].as_array().unwrap().iter().position(|m| int(m) != 0).unwrap();
    let w = int(&b["w"]) as usize;
    line.tap((q % w) as f64 + 0.5, (q / w) as f64 + 0.5);
    line.press("up");
    let b = line.b();
    assert_eq!(int(&b["coins"]), coins);
    assert!(b["rail"].as_array().unwrap().iter().all(|m| int(m) == 0));
}

/// Track and a train with only keys, as a controller presses them too.
#[test]
fn a_line_can_be_built_with_the_keys() {
    let mut line = Line::new(1, true);
    let key = |line: &mut Line, k: &str| { line.game.key(k).unwrap(); line.game.key_up(k); };
    let b = line.b();
    let at = |s: usize| (int(&b["st"][s]["c"]), int(&b["st"][s]["r"]));
    let (from, to) = (at(0), at(1));
    let mut now = from;
    let mut walk = |line: &mut Line, goal: (i64, i64)| while now != goal {
        let (k, next) = if now.0 < goal.0 { ("ArrowRight", (now.0 + 1, now.1)) } else if now.0 > goal.0 { ("ArrowLeft", (now.0 - 1, now.1)) } else if now.1 < goal.1 { ("ArrowDown", (now.0, now.1 + 1)) } else { ("ArrowUp", (now.0, now.1 - 1)) };
        key(line, k);
        now = next;
    };
    // (The first press only shows the frame, at the first station)
    key(&mut line, "ArrowRight");
    key(&mut line, "l");
    walk(&mut line, (from.0 + 2, from.1));
    walk(&mut line, (from.0 + 2, to.1));
    walk(&mut line, to);
    key(&mut line, "l");
    assert!(line.linked(&line.b(), 0, 1), "{}", line.b()["rail"]);
    key(&mut line, "Enter");
    line.press("new");
    walk(&mut line, from);
    key(&mut line, "Enter");
    line.press("done");
    assert_eq!(line.b()["trains"].as_array().unwrap().len(), 1);
    line.wait(60.0);
    assert!(int(&line.b()["earned"]) > 0);
}

/// Your own railway: it goes on beside the lines, asks for more and more, and earns while nobody plays.
#[test]
fn your_own_railway_goes_on_and_earns_while_away() {
    let mut line = Line::new(1, true);
    assert!(line.lay(1, 0));
    line.press("map");
    line.press("own");
    line.hush();
    let mut now = NOON;
    assert_eq!(line.b()["free"], true);
    for _ in 0..200 {
        line.play();
        line.wait(2.0);
    }
    let b = line.b();
    assert!(int(&b["asks"]) >= 3, "{} asks, {} coins, {}", b["asks"], b["coins"], b["trains"]);
    let mut gone = |line: &mut Line, seconds: i64| {
        now += seconds;
        line.game.set_clock(now);
        line.wait(0.05);
        let coins = line.game.state()["away"]["coins"].as_f64().unwrap_or(0.0) as i64;
        if line.has("take") {
            let had = int(&line.b()["coins"]);
            line.press("take");
            assert_eq!(int(&line.b()["coins"]), had + coins);
        }
        coins
    };
    let hour = gone(&mut line, 3600);
    let day = gone(&mut line, 86_400);
    let month = gone(&mut line, 30 * 86_400);
    assert!(hour > 20 && day > hour * 20, "{hour} in an hour, {day} in a day");
    assert!((month - day).abs() <= day / 20, "{month} in a month, and {day} in a day");
    assert_eq!(gone(&mut line, -86_400), 0);
    assert_eq!(gone(&mut line, 5), 0);
    // The line that was left goes on where it was, and so does the railway, even after it's saved and opened again
    let trains = line.b()["trains"].as_array().unwrap().len();
    line.press("map");
    line.press("stop1");
    let b = line.b();
    assert!(b["free"] != true && line.linked(&b, 0, 1));
    let saved = line.game.save();
    let mut again = open("goo-railways", 0, 1).unwrap();
    again.set_clock(now);
    assert!(again.restore(&saved).unwrap());
    line.game = again;
    line.wait(1.0);
    line.press("map");
    line.press("own");
    line.wait(1.0);
    assert_eq!(line.b()["trains"].as_array().unwrap().len(), trains);
    line.wait(5.0);
}

/// Once every station is open, two goos have a wish each time. The one that's chosen is the goal, and its gift is given.
#[test]
fn a_railway_of_ones_own_has_wishes_to_choose_from() {
    let mut line = Line::new(1, true);
    assert!(line.lay(1, 0));
    line.press("map");
    line.press("own");
    line.hush();
    let towns = |b: &Value| b["st"].as_array().unwrap().iter().map(|s| s["k"] == "town" || s["k"] == "castle").collect::<Vec<_>>();
    let mut gifts = 0;
    for round in 0..12 {
        // (A goal that the next goo to arrive fills)
        let mut b = line.b();
        b["asks"] = json!(9 + round);
        b["goals"] = json!([{ "k": "bring", "what": "goo", "n": 1, "pay": 5, "gift": "fast" }]);
        (b["goal"], b["base"], b["count"], b["boost"]) = (json!(0), json!(0), json!({}), json!(null));
        line.game.act(&json!(["set", { "b": b }])).unwrap();
        for _ in 0..60 {
            if int(&line.b()["goal"]) > 0 { break; }
            line.play();
            line.wait(2.0);
        }
        let b = line.b();
        assert_eq!((&b["goals"][1]["k"], &b["boost"]["k"]), (&json!("choose"), &json!("fast")));
        let two = b["goals"][1]["two"].as_array().unwrap().clone();
        assert_ne!(two[0]["who"], two[1]["who"]);
        for wish in &two {
            assert!(int(&wish["n"]) > 1 && int(&wish["pay"]) > 0, "{wish}");
            assert!(wish["to"].is_null() || towns(&b)[int(&wish["to"]) as usize], "{wish}");
            gifts += i32::from(wish["gift"].is_string());
        }
        line.press("goal");
        line.press(&format!("wish{}", round % 2));
        assert_eq!(line.b()["goals"][1], two[round % 2]);
        line.wait(0.5);
    }
    assert!(gifts > 0);
}

/// Every sheet, button, and drag there is, by chance, on railways that are well under way.
#[test]
fn nothing_a_player_does_stops_a_busy_railway() {
    let guide: Value = serde_json::from_str(&read("goo-railways", "guide.json")).unwrap();
    let mut random = fabric_engine_web::Random::new(5);
    let mut one = |n: usize| (random.next() % n as u64) as usize;
    let states: Vec<Value> = guide["steps"].as_array().unwrap().iter().flat_map(|s| s["do"].as_array().unwrap()).chain(guide["preview"].as_array().unwrap()).filter(|a| a[0] == "set").cloned().collect();
    assert!(states.len() > 3);
    for state in states {
        for seed in 1..2 {
            let mut game = open("goo-railways", 0, seed).unwrap();
            game.act(&state).unwrap();
            let mut last = Vec::new();
            for turn in 0..260 {
                let place = |one: &mut dyn FnMut(usize) -> usize| (one(100) as f32 / 100.0, 0.12 + one(125) as f32 / 100.0);
                let did = match one(10) {
                    0..=4 if !game.spots().is_empty() => {
                        let i = one(game.spots().len());
                        // (Not to another line, so it stays a busy one)
                        let spot = game.spots()[i].clone();
                        if ["map", "restart", "again", "on"].contains(&spot.id.as_str()) { continue; }
                        let (x, y) = spot.middle();
                        last.push(spot.id.clone());
                        game.pointer(PointerPhase::Down, x, y).and_then(|_| game.pointer(PointerPhase::Up, x, y))
                    }
                    5 | 6 => {
                        let (a, b, c) = (place(&mut one), place(&mut one), place(&mut one));
                        last.push(format!("drag {a:?} {b:?} {c:?}"));
                        game.pointer(PointerPhase::Down, a.0, a.1).and_then(|_| game.pointer(PointerPhase::Move, b.0, b.1)).and_then(|_| game.pointer(PointerPhase::Move, c.0, c.1)).and_then(|_| game.pointer(PointerPhase::Up, c.0, c.1))
                    }
                    7 => {
                        let a = place(&mut one);
                        last.push(format!("tap {a:?}"));
                        game.pointer(PointerPhase::Down, a.0, a.1).and_then(|_| game.pointer(PointerPhase::Up, a.0, a.1))
                    }
                    _ => {
                        last.push("wait".to_string());
                        (0..one(60)).try_fold(false, |_, _| game.frame(0.05))
                    }
                };
                let problem = did.err().or_else(|| game.items(false).err());
                assert!(problem.is_none(), "turn {turn}: {problem:?} after {:?}", &last[last.len().saturating_sub(6)..]);
                // Nobody has to run out of coins: all that was spent on what's there comes back
                let b = game.state()["b"].clone();
                assert!(int(&b["coins"]) >= 0);
                // A track in a yard is held by a train that's there, and by no more than one
                for (y, yard) in b["yards"].as_array().unwrap().iter().enumerate() {
                    for id in yard["held"].as_array().unwrap() {
                        assert!(int(id) == 0 || b["trains"].as_array().unwrap().iter().any(|t| t["id"] == *id), "turn {turn}: yard {y} is held by train {id}, which is gone, after {:?}", &last[last.len().saturating_sub(6)..]);
                    }
                }
            }
        }
    }
}

/// A land with track on every square there is, which is more than a scene has room for in full.
#[test]
fn a_land_covered_in_track_still_draws() {
    for own in [false, true] {
        let mut line = Line::new(if own { 1 } else { 8 }, true);
        if own {
            line.press("map");
            line.press("own");
            line.hush();
        }
        let mut b = line.b();
        let (w, h) = (int(&b["w"]) as usize, int(&b["h"]) as usize);
        b["box"] = json!([0, 0, h - 1, w - 1]);
        b["fog"] = json!(vec!["2".repeat(w); h]);
        b["open"] = json!((0..h).map(|r| (0..w).map(|c| i64::from(int(&b["yard_at"][r * w + c]) != 0)).collect::<Vec<_>>()).collect::<Vec<_>>());
        b["goal"] = json!(20);
        b["coins"] = json!(9000);
        for q in 0..w * h {
            let (r, c) = (q / w, q % w);
            let free = !b["all"].as_array().unwrap().iter().any(|s| (int(&s["r"]) - 2..=int(&s["r"])).contains(&(r as i64)) && (int(&s["c"]) - 1..=int(&s["c"]) + 1).contains(&(c as i64)));
            // (All but the last row, where new track makes the game work it all out again)
            if free && r + 2 < h { b["rail"][q] = json!(if r > 0 { 1 } else { 0 } | if c + 1 < w { 2 } else { 0 } | 4 | if c > 0 { 8 } else { 0 }); }
        }
        let goals = b["goals"][0].clone();
        b["goals"] = json!(vec![goals; 21]);
        line.game.act(&json!(["set", { "b": b, "cz": 12.0 }])).unwrap();
        line.scroll(h as f64 - 2.5, 0.2, 1.0);
        // (Down where there's no station, and no hill or river, so nothing is asked for that costs too much)
        let b = line.b();
        let column = (0..w).filter(|&c| (0.1..0.9).contains(&line.seen(c as f64 + 0.5, h as f64).0)).find(|&c| int(&b["rail"][(h - 3) * w + c]) != 0 && int(&b["open"][h - 2][c]) == 0 && int(&b["open"][h - 1][c]) == 0).unwrap() as f64 + 0.5;
        let (a, b) = (line.seen(column, h as f64 - 2.5), line.seen(column, h as f64 - 0.5));
        let began = std::time::Instant::now();
        line.game.act(&json!(["pull", a.0, a.1, b.0, b.1])).unwrap();
        let took = began.elapsed().as_secs_f64() * 1000.0;
        assert_eq!(line.b()["crowded"], 3, "own: {own}, {a:?} to {b:?}, {}", line.b()["rail"]);
        let began = std::time::Instant::now();
        line.game.items(false).unwrap();
        println!("track everywhere: worked out in {took:.0} ms, drawn in {:.0} ms, {} solids", began.elapsed().as_secs_f64() * 1000.0, line.game.scene().unwrap().solids.len());
        line.scroll(h as f64 / 2.0, 0.6, 0.8);
        line.game.items(false).unwrap();
    }
}

#[test]
#[ignore = "It only prints how lines go, to tune them by"]
fn how_lines_go() {
    let to = std::env::var("LINES").ok().and_then(|v| v.parse().ok()).unwrap_or(8);
    on_all(1..=to, |n| {
        for careful in [true, false] {
            let mut line = Line::new(n, careful);
            line.run(40.0);
            println!("{} {}", if careful { "careful " } else { "careless" }, line.says());
        }
    });
}

#[test]
#[ignore = "It only prints what lines are made of"]
fn what_lines_look_like() {
    let game = open("goo-railways", 0, 1).unwrap();
    for n in 9..15 {
        let level = game.made_level(n).unwrap();
        println!("{n} {:?}\n{}", level["stations"].as_array().unwrap().iter().map(|s| format!("{} {} {}", s["k"], s["r"], s["c"])).collect::<Vec<_>>(), level["rows"].as_array().unwrap().iter().map(|r| r.as_str().unwrap()).collect::<Vec<_>>().join("\n"));
    }
}

#[test]
#[ignore = "It only prints times"]
fn how_long_it_takes() {
    let folder = std::env::var("DUMP").unwrap();
    for n in ["a2", "a8"] {
        let mut game = open("goo-railways", 0, 1).unwrap();
        game.act(&json!(["set", serde_json::from_str::<Value>(&std::fs::read_to_string(format!("{folder}/{n}.json")).unwrap()).unwrap()])).unwrap();
        let mut best = [f64::MAX; 2];
        for _ in 0..200 {
            let began = std::time::Instant::now();
            game.frame(0.016).unwrap(); common::moment(&game);
            best[0] = best[0].min(began.elapsed().as_secs_f64() * 1000.0);
            let began = std::time::Instant::now();
            game.items(false).unwrap();
            best[1] = best[1].min(began.elapsed().as_secs_f64() * 1000.0);
        }
        for part in ["draw_land(l, view)", "draw_rails(l, view)", "draw_station(i, s, l)", "draw_train(i, view)", "draw_labels(view)", "draw_hud()", "house(x, z, w, h, wall, roof)"] {
            let script = read("goo-railways", "script.rhai").replace(&format!("fn {part} {{"), &format!("fn {part} {{ return;"));
            let mut other = Player::new(&read("goo-railways", "game.json"), &script, 0, 1, "").unwrap();
            other.act(&json!(["set", game.state()])).unwrap();
            let mut least = f64::MAX;
            for _ in 0..200 {
                let began = std::time::Instant::now();
                other.items(false).unwrap();
                least = least.min(began.elapsed().as_secs_f64() * 1000.0);
            }
            println!("  without {part}: {least:.2}");
        }
        println!("{n}: a frame {:.2} ms, a drawing {:.2} ms, {} solids", best[0], best[1], game.scene().map_or(0, |s| s.solids.len()));
    }
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-railways", || {
        Line::new(1, true).run(12.0);
    });
}
