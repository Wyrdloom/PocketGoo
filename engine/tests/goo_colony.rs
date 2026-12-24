//! Goo Colony: a bot digs, builds, and feeds with the same taps a player has, until the heart below wakes up. Careless
//! play does clearly worse but gets back on its feet, and nothing that goes wrong leaves a colony stuck or smaller.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};

const NOON: i64 = 1_800_000_000;

struct Colony {
    game: Player,
    now: i64,
    seconds: f64,
    random: Random,
}

impl Colony {
    fn new(seed: u64) -> Self {
        let mut game = open("goo-colony", 0, seed).unwrap();
        game.set_clock(NOON);
        let mut colony = Self { game, now: NOON, seconds: 0.0, random: Random::new(seed) };
        colony.wait(0.05);
        colony.hush();
        colony.press("fast");
        colony
    }

    fn state(&self) -> Value {
        self.game.state()
    }

    fn n(&self, name: &str) -> f64 {
        self.state()[name].as_f64().unwrap_or_else(|| panic!("no number {name}"))
    }

    /// Seconds of the colony's own time, which goes three times as fast once that button is pressed.
    fn wait(&mut self, seconds: f64) {
        let each = if self.state()["fast"] == true { 0.24 } else { 0.08 };
        for _ in 0..(seconds / each).ceil() as usize {
            self.game.frame(0.08).unwrap();
        }
        self.seconds += seconds;
    }

    fn sleep(&mut self, seconds: i64) {
        self.now += seconds;
        self.game.set_clock(self.now);
        self.wait(0.05);
    }

    fn has(&self, id: &str) -> bool {
        self.game.spots().iter().any(|s| s.id == id)
    }

    fn press(&mut self, id: &str) {
        press_spot(&mut self.game, id);
    }

    /// Reads whatever story is being told, and puts away whatever is open.
    fn hush(&mut self) {
        while self.has("skip") {
            self.press("skip");
        }
        for id in ["home", "close", "never mind"] {
            if self.has(id) {
                self.press(id);
            }
        }
    }

    /// Drags the hill until a space is in view, then gives where it is.
    fn bring(&mut self, i: usize) -> (f32, f32) {
        for _ in 0..30 {
            let y = (12.0 + (i / 4) as f64 * 8.0 + 1.0) / 42.0 - self.n("look");
            if y > 0.26 && y < 1.4 {
                return (((1.0 + (i % 4) as f64 * 10.0 + 8.6) / 42.0) as f32, y as f32);
            }
            let to = if y < 0.26 { 1.2 } else { 0.4 };
            // (By the side of the hill's top corner, where no goo is picked up)
            self.game.pointer(PointerPhase::Down, 0.995, 0.8).unwrap();
            self.game.pointer(PointerPhase::Move, 0.995, to).unwrap();
            self.game.pointer(PointerPhase::Up, 0.995, to).unwrap();
            self.hush();
            self.wait(0.25);
        }
        panic!("space {i} never came into view");
    }

    fn tap(&mut self, i: usize) {
        self.hush();
        let (x, y) = self.bring(i);
        press(&mut self.game, x, y);
    }

    fn spaces(&self) -> Vec<Value> {
        self.state()["t"].as_array().unwrap().clone()
    }

    fn make(&mut self, i: usize, kind: &str) -> bool {
        self.tap(i);
        let id = format!("make {kind}");
        if self.has(&id) {
            self.press(&id);
        }
        self.hush();
        self.spaces()[i]["k"] == kind
    }
}

fn dug(space: &Value) -> bool {
    space["d"] == true
}
fn is_friend(space: &Value) -> bool {
    ["snail", "glow", "mole", "newt"].contains(&space["f"].as_str().unwrap()) && space["met"] == false
}
fn beside(i: usize) -> Vec<usize> {
    let mut all = Vec::new();
    if i % 4 > 0 { all.push(i - 1); }
    if i % 4 < 3 { all.push(i + 1); }
    if i > 3 { all.push(i - 4); }
    if i < 40 { all.push(i + 4); }
    all
}

/// One look at the colony by somebody who reads the goals and the numbers.
fn play_well(c: &mut Colony) {
    c.hush();
    let state = c.state();
    let t = c.spaces();
    let int = |name: &str| state[name].as_f64().unwrap() as i64;
    let (food, pebbles, gems, goos) = (int("food"), int("pebbles"), int("gems"), state["goos"].as_array().unwrap().len() as i64);
    let at = |name: &str, i: usize| state[name][i].as_f64().unwrap() as i64;
    let count = |k: &str| t.iter().filter(|s| s["k"] == k).count() as i64;
    let beds: i64 = t.iter().filter(|s| s["k"] == "beds").map(|s| 2 + 2 * s["lv"].as_i64().unwrap()).sum();
    let stage = int("stage") as usize;
    // Somebody new to feed, for what they give
    if let Some(i) = (0..44).find(|&i| dug(&t[i]) && is_friend(&t[i])) {
        if food >= 22 {
            c.tap(i);
            if c.has("feed") { c.press("feed"); }
            return;
        }
    }
    if c.has("trader") && food > 30 {
        c.press("trader");
        if c.has("swap") { c.press("swap"); }
        c.hush();
        return;
    }
    let empty: Vec<usize> = (0..44).filter(|&i| dug(&t[i]) && t[i]["k"] == "" && !is_friend(&t[i]) && t[i]["f"] != "heart").collect();
    let cold = (0..44).filter(|&i| dug(&t[i]) && t[i]["k"] != "" && at("warm", i) < 2).max_by_key(|&i| (2 - at("warm", i), i));
    let airless = (0..44).find(|&i| dug(&t[i]) && at("air", i) < 1);
    let goals = content("goals");
    let goal = goals.get(int("goal") as usize).cloned().unwrap_or(json!({}));
    let mut wants: Vec<(String, Option<usize>)> = Vec::new();
    if count("garden") == 0 || count("garden") * 7 < goos * 2 + 1 { wants.push(("garden".into(), None)); }
    if goal["what"] == "have" && count(goal["k"].as_str().unwrap()) == 0 { wants.push((goal["k"].as_str().unwrap().into(), None)); }
    if airless.is_some() || int("breath") <= goos { wants.push(("moss".into(), airless)); }
    if cold.is_some() { wants.push(("spring".into(), cold)); }
    if beds <= goos && goos < 12 && food >= goos { wants.push(("beds".into(), None)); }
    if stage > 0 && count("workshop") == 0 { wants.push(("workshop".into(), None)); }
    if stage > 1 && count("playroom") == 0 { wants.push(("playroom".into(), None)); }
    if stage > 0 && count("pantry") == 0 { wants.push(("pantry".into(), None)); }
    if int("ruins") >= 3 && count("song") < 2 + (stage as i64 - 2) { wants.push(("song".into(), None)); }
    if let Some(&i) = empty.iter().find(|&&i| t[i]["f"] == "crystal") {
        if stage > 0 && count("crystal") < 2 { wants.push(("crystal".into(), Some(i))); }
    }
    let far = |a: usize, b: usize| (a / 4).abs_diff(b / 4) + (a % 4).abs_diff(b % 4);
    for (kind, near) in &wants {
        let place = empty.iter().copied().min_by_key(|&i| match (kind.as_str(), near) {
            (_, Some(near)) => far(i, *near) as i64 * 10,
            ("garden", _) => -at("warm", i) * 10 - i64::from(t[i]["wet"] == true) * 15 - at("air", i),
            _ => -at("warm", i) - at("air", i) * 2 + i64::from(t[i]["wet"] == true) * 20,
        });
        if let Some(i) = place {
            if c.make(i, kind) {
                return;
            }
        }
    }
    // Better rooms with what's left over
    if stage > 1 && gems >= 4 && pebbles > 45 && !(int("ruins") >= 3 && count("song") == 0 && gems < 12) {
        let order = ["beds", "garden", "moss", "song", "spring", "workshop", "crystal", "pantry", "playroom"];
        if let Some(i) = order.iter().find_map(|k| (0..44).find(|&i| t[i]["k"] == *k && t[i]["lv"].as_i64().unwrap() < if gems > 14 && pebbles > 70 { 3 } else { 2 })) {
            c.tap(i);
            if c.has("better") { c.press("better"); }
            c.hush();
            return;
        }
    }
    // Always another space on its way, further down when that's the goal
    if t.iter().filter(|s| s["mark"] == true).count() < 1 && (empty.len() < 2 || ["deep", "gems", "friends", "ruins", "heart", "more"].contains(&goal["what"].as_str().unwrap_or("more"))) {
        let open = (0..44).filter(|&i| !dug(&t[i]) && (i / 12).min(3) <= stage && beside(i).iter().any(|&j| dug(&t[j])));
        let deep = goal["what"] == "deep" || goal["what"] == "heart";
        let next = open.min_by_key(|&i| if deep { if goal["what"] == "heart" { far(i, 41) as i64 } else { -(i as i64) } } else { (if t[i]["f"] == "" { 5 } else { 0 }) + i as i64 / 4 });
        if let Some(i) = next { c.tap(i); }
    }
}

/// Taps whatever, and never reads a number.
fn play_badly(c: &mut Colony) {
    c.hush();
    let t = c.spaces();
    let i = c.random.below(44);
    if dug(&t[i]) {
        c.tap(i);
        let made: Vec<String> = c.game.spots().iter().filter(|s| s.id.starts_with("make ")).map(|s| s.id.clone()).collect();
        if !made.is_empty() {
            let id = made[c.random.below(made.len())].clone();
            c.press(&id);
        }
        c.hush();
    } else if t[i]["mark"] == false && beside(i).iter().any(|&j| dug(&t[j])) {
        c.tap(i);
    }
}

fn content(name: &str) -> Value {
    serde_json::from_str::<Value>(&read("goo-colony", "game.json")).unwrap()["content"][name].clone()
}

/// Plays until the heart is awake or time runs out, and says when each depth opened.
fn run(seed: u64, minutes: f64, play: fn(&mut Colony), name: &str) -> (Colony, Vec<f64>) {
    let mut c = Colony::new(seed);
    let mut opened = vec![0.0];
    let mut most = 0;
    while c.seconds < minutes * 60.0 && c.state()["awake"] == false {
        play(&mut c);
        c.game.items(false).unwrap();
        c.wait(3.0);
        let goos = c.state()["goos"].as_array().unwrap().len();
        assert!(goos >= most, "somebody was lost");
        most = goos;
        if c.n("stage") as usize >= opened.len() {
            opened.push((c.seconds / 6.0).round() / 10.0);
            dump(&c, &format!("{name}{seed}-{}", opened.len() - 1));
        }
    }
    if c.state()["awake"] == true { opened.push((c.seconds / 6.0).round() / 10.0); }
    dump(&c, &format!("{name}{seed}-end"));
    (c, opened)
}

/// `DUMP=folder` keeps what the bots built, for pictures.
fn dump(c: &Colony, name: &str) {
    if let Ok(folder) = std::env::var("DUMP") {
        std::fs::write(format!("{folder}/{name}.json"), c.state().to_string()).unwrap();
    }
}

fn says(c: &Colony) -> String {
    let s = c.state();
    let rooms: Vec<String> = c.spaces().iter().enumerate().filter(|(_, s)| dug(s)).map(|(i, s)| format!("{i}{}{}{}", s["k"].as_str().unwrap(), s["lv"], if s["wet"] == true { "~" } else { "" })).collect();
    format!("goal {} goos {} food {} pebbles {} gems {} naps {} tired {:.0} songs {} day {} friends {} cheer {:?} {}", s["goal"], s["goos"].as_array().unwrap().len(), s["food"], s["pebbles"], s["gems"], s["naps"], s["tired"].as_f64().unwrap(), s["songs"], s["day"], s["friends"], s["goos"].as_array().unwrap().iter().map(|g| g["m"].as_f64().unwrap() as i32).collect::<Vec<_>>(), rooms.join(" "))
}

fn tired(c: &Colony) -> f64 {
    c.n("tired") / c.seconds
}

fn set(c: &mut Colony, value: Value) {
    c.game.act(&json!(["set", value])).unwrap();
}

#[test]
fn careful_play_wakes_the_heart_and_careless_play_doesnt() {
    std::thread::scope(|scope| {
        for seed in [1, 2] {
            scope.spawn(move || {
                let (good, opened) = run(seed, 60.0, play_well, "w");
                println!("well {seed}: {opened:?} {}", says(&good));
                assert_eq!(good.state()["awake"], true, "{seed}: {}", says(&good));
                assert_eq!(opened.len(), 5);
                // (It goes on with another wish after the story)
                assert!(good.n("goal") as usize >= content("goals").as_array().unwrap().len());
            });
            scope.spawn(move || {
                let (bad, opened) = run(seed, 40.0, play_badly, "b");
                println!("badly {seed}: {opened:?} {}", says(&bad));
                assert!(bad.n("stage") <= 2.0 && bad.state()["awake"] == false, "{}", says(&bad));
                assert!(bad.n("naps") >= 8.0 && tired(&bad) > 0.1, "careless play had it too easy: {}", says(&bad));
            });
        }
    });
}

#[test]
fn a_new_player_digs_and_builds_within_half_a_minute() {
    let mut c = Colony::new(3);
    c.press("fast");
    let began = c.seconds;
    c.tap(2);
    while !dug(&c.spaces()[2]) {
        c.wait(0.5);
        assert!(c.seconds - began < 20.0, "nobody dug it");
    }
    assert!(c.make(2, "garden"));
    assert!(c.seconds - began < 25.0);
    c.wait(1.0);
    assert_eq!(c.n("goal"), 2.0, "{}", says(&c));
}

/// Nothing left at all, in the middle of winter, and everyone worn out: they get by without any help, and one garden and a
/// spring later they're well again.
#[test]
fn nothing_that_goes_wrong_lasts() {
    let mut c = Colony::new(4);
    for i in [2, 0] {
        c.tap(i);
        c.wait(30.0);
    }
    let goos: Vec<Value> = c.state()["goos"].as_array().unwrap().iter().map(|g| {
        let mut g = g.clone();
        for (key, value) in [("e", 0.0), ("h", 0.0), ("m", 5.0)] { g[key] = json!(value); }
        g
    }).collect();
    let many = goos.len();
    set(&mut c, json!({ "food": 0.0, "pebbles": 0.0, "gems": 0, "day": 13, "goos": goos }));
    c.wait(400.0);
    c.hush();
    let s = c.state();
    assert!(s["goos"].as_array().unwrap().len() >= many, "somebody was lost");
    assert!(c.n("pebbles") >= 12.0, "no way to build again: {}", says(&c));
    let garden = c.make(2, "garden");
    assert!(garden, "{}", says(&c));
    c.wait(500.0);
    assert!(c.make(0, "spring"), "{}", says(&c));
    c.wait(240.0);
    let cheer: f64 = c.state()["goos"].as_array().unwrap().iter().map(|g| g["m"].as_f64().unwrap()).sum::<f64>() / many as f64;
    assert!(cheer > 50.0 && c.n("food") > 3.0, "{}", says(&c));
}

#[test]
fn a_goo_can_be_dragged_to_a_job_and_let_go_again() {
    let mut c = Colony::new(5);
    c.tap(2);
    c.wait(20.0);
    assert!(c.make(2, "garden"));
    // (Sent with the button first, for those who don't drag)
    c.game.key("g").unwrap();
    let n = c.n("pick") as usize;
    c.press("send");
    let (x, y) = c.bring(2);
    press(&mut c.game, x, y);
    assert_eq!(c.state()["goos"][n]["post"], 2);
    c.game.key("g").unwrap();
    while c.n("pick") as usize != n { c.game.key("g").unwrap(); }
    c.press("free");
    assert_eq!(c.state()["goos"][n]["post"], -1);
    // Then by hand, from wherever it is now
    c.hush();
    let (x, y) = c.bring(2);
    let look = c.n("look");
    let state = c.state();
    let g = &state["goos"][n];
    let at = (((1.0 + g["x"].as_f64().unwrap() * 10.0) / 42.0) as f32, ((12.0 + g["y"].as_f64().unwrap() * 8.0) / 42.0 - look - 0.04) as f32);
    c.game.pointer(PointerPhase::Down, at.0, at.1).unwrap();
    c.game.pointer(PointerPhase::Move, (at.0 + x) / 2.0, (at.1 + y) / 2.0 + 0.05).unwrap();
    c.game.items(false).unwrap();
    c.game.pointer(PointerPhase::Move, x, y).unwrap();
    c.game.pointer(PointerPhase::Up, x, y).unwrap();
    assert!(c.state()["goos"].as_array().unwrap().iter().any(|g| g["post"] == 2), "{:?}", c.state()["goos"]);
}

/// Each new hill hides everything there is to find, away from where a player starts.
#[test]
fn every_hill_has_everything_to_find() {
    let mut hills = std::collections::HashSet::new();
    for seed in 0..40 {
        let t = open("goo-colony", 0, seed).unwrap().state()["t"].as_array().unwrap().clone();
        let places = |f: &str| (0..44).filter(|&i| t[i]["f"] == f).collect::<Vec<_>>();
        for (f, many) in [("snail", 1), ("glow", 1), ("mole", 1), ("newt", 1), ("ruin", 3), ("sleeper", 2), ("heart", 1), ("seep", 3), ("crystal", 4)] {
            assert_eq!(places(f).len(), many, "{seed}: {f}");
        }
        assert!(places("ruin").iter().all(|i| i / 12 == 2) && places("snail")[0] / 12 == 0 && places("heart")[0] == 41);
        assert!([0, 1, 2, 5].iter().all(|&i| t[i]["f"] == ""));
        hills.insert(format!("{:?} {:?}", places("ruin"), places("crystal")));
    }
    assert!(hills.len() > 25);
}

/// A colony in the middle of things, by playing it well for a while.
fn halfway() -> Colony {
    let mut c = Colony::new(6);
    while c.seconds < 420.0 {
        play_well(&mut c);
        c.wait(3.0);
    }
    c.hush();
    c
}

#[test]
fn a_colony_goes_on_while_away_and_is_never_worse_for_it() {
    let half = halfway();
    let saved = half.game.save();
    let back = |seconds: i64| {
        let mut c = Colony::new(6);
        assert!(c.game.restore(&saved).unwrap());
        assert_eq!(c.state(), half.state());
        // (Everything drawn and pressed from a save, as from a game that was never put away)
        c.game.items(false).unwrap();
        c.sleep(seconds);
        c
    };
    let (still, night, day, month) = (back(0), back(8 * 3600), back(24 * 3600), back(30 * 24 * 3600));
    let total = |c: &Colony| c.n("pebbles") + c.n("food") + c.n("gems") * 5.0;
    assert!(night.has("home") && !still.has("home"));
    assert!(total(&night) > total(&still) + 20.0 && total(&day) >= total(&night), "{} {} {}", total(&still), total(&night), total(&day));
    assert!((total(&month) - total(&day)).abs() < 1.0, "more than a day counted");
    assert_eq!(day.n("day"), half.n("day"), "a season went by unseen");
    for goo in day.state()["goos"].as_array().unwrap() {
        assert!(goo["e"].as_f64().unwrap() > 80.0 && goo["m"].as_f64().unwrap() > 60.0 && goo["h"].as_f64().unwrap() > 70.0, "{goo}");
    }
    // A clock that's put back and on again gives nothing twice
    let mut c = back(8 * 3600);
    c.hush();
    let had = total(&c);
    c.sleep(-20 * 3600);
    c.wait(0.1);
    c.hush();
    assert!((total(&c) - had).abs() < 2.0, "{had} {}", total(&c));
    c.wait(60.0);
    assert!(c.n("clock") >= 0.0);
}

/// Every room, find, season, and sheet can be drawn, and every space can be asked about.
#[test]
fn everything_there_can_be_is_drawn() {
    let mut c = halfway();
    let kinds: Vec<String> = content("kinds").as_array().unwrap().iter().map(|k| k.as_str().unwrap().into()).collect();
    let mut t = c.spaces();
    for (i, s) in t.iter_mut().enumerate() {
        s["d"] = json!(true);
        s["p"] = json!(1.0);
        if s["f"] != "heart" && i % 5 != 4 {
            s["k"] = json!(kinds[i % kinds.len()]);
            s["lv"] = json!(1 + i % 3);
        }
    }
    for (season, event) in [(1, "rain"), (5, "stars"), (9, "trader"), (13, "draft")] {
        for awake in [false, true] {
            set(&mut c, json!({ "t": t, "stale": true, "day": season, "event": event, "event_time": 1000.0, "awake": awake, "stage": 3, "talk": [], "aim": null }));
            for show in ["", "air", "warm"] {
                for look in [-0.2_f64, 0.5, 0.92] {
                    set(&mut c, json!({ "show": show, "look": look, "sheet": "", "clock": look.abs() }));
                    c.wait(0.3);
                    c.game.items(false).unwrap();
                }
            }
        }
    }
    for i in 0..44 {
        c.tap(i);
        c.game.items(false).unwrap();
    }
    for _ in 0..12 {
        c.game.key("g").unwrap();
        c.game.items(false).unwrap();
    }
}
