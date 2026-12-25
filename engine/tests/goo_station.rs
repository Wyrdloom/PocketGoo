//! Goo Station: a bot builds with the same presses a player has, reading only what's on the screen: the goal, the button
//! that says what a piece lacks, and the marks on the docks while a piece is moved. It reaches the orbits without end.
//! Careless building does clearly worse and can be put right for free, and nothing that goes wrong leaves a player stuck.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

const NOON: i64 = 1_800_000_000;

struct Station {
    game: Player,
    seconds: f64,
    turn: usize,
}

impl Station {
    fn new(seed: u64) -> Self {
        let mut game = open("goo-station", 0, seed).unwrap();
        game.set_clock(NOON);
        let mut station = Self { game, seconds: 0.0, turn: 0 };
        station.hush();
        station.press("fast");
        station
    }

    fn state(&self) -> Value {
        self.game.state()
    }
    fn n(&self, name: &str) -> f64 {
        self.game.state()[name].as_f64().unwrap_or_else(|| panic!("no number {name}"))
    }

    fn frames(&mut self, many: usize) {
        for _ in 0..many {
            self.game.frame(0.05).unwrap();
            self.seconds += 0.05;
        }
    }

    fn hush(&mut self) {
        while self.has("skip") {
            press_spot(&mut self.game, "skip");
        }
    }
    fn has(&self, id: &str) -> bool {
        self.game.spots().iter().any(|s| s.id == id)
    }
    fn press(&mut self, id: &str) -> bool {
        let there = self.has(id);
        if there { press_spot(&mut self.game, id); }
        there
    }
    fn clear(&mut self) {
        self.hush();
        self.press("close");
        self.press("back");
        self.press("crew");
    }

    /// Turns the station by dragging, a part of the way around, and sometimes over.
    fn turn(&mut self) {
        self.turn += 1;
        let up = [0.0, 0.0, 0.0, 0.28, 0.0, 0.0, 0.0, -0.32][self.turn % 8];
        self.game.pointer(PointerPhase::Down, 0.7, 0.75).unwrap();
        for step in 1..=4 {
            self.game.pointer(PointerPhase::Move, 0.7 - 0.09 * step as f32, 0.75 + up * step as f32 / 4.0).unwrap();
        }
        self.game.pointer(PointerPhase::Up, 0.34, 0.75 + up).unwrap();
        self.frames(10);
    }

    fn marks(&self) -> Vec<(i64, f32, f32, f64)> {
        self.state()["marks"].as_array().unwrap().iter().map(|m| (m[0].as_f64().unwrap() as i64, m[1].as_f64().unwrap() as f32, m[2].as_f64().unwrap() as f32, m[7].as_f64().unwrap())).collect()
    }

    /// Adds a piece to whichever dock is easiest to reach, and then moves it to where a check mark says it does well.
    fn add(&mut self, kind: &str, careful: bool) -> bool {
        self.clear();
        let before = self.state()["pieces"].as_array().unwrap().len();
        for _ in 0..12 {
            self.frames(6);
            let marks: Vec<_> = self.marks().into_iter().filter(|m| m.2 < 1.35).collect();
            if let Some(m) = marks.get((self.seconds * 20.0) as usize % marks.len().max(1)) {
                press(&mut self.game, m.1, m.2);
                if self.state()["sheet"] == "build" && self.press(&format!("make {kind}")) { break; }
                self.clear();
            }
            self.turn();
        }
        let state = self.state();
        let pieces = state["pieces"].as_array().unwrap();
        if pieces.len() == before { self.clear(); return false; }
        let id = pieces.last().unwrap()["id"].as_i64().unwrap();
        self.frames(20);
        if careful { self.settle(id); }
        true
    }

    fn piece(&self, id: i64) -> Option<Value> {
        self.state()["pieces"].as_array().unwrap().iter().find(|p| p["id"] == id).cloned()
    }

    /// Presses a piece itself, turning the station until it's not hidden.
    fn open_piece(&mut self, id: i64) -> bool {
        for _ in 0..16 {
            self.clear();
            self.frames(8);
            let cell = self.piece(id).unwrap()["c"].as_i64().unwrap();
            let s = self.state();
            let (x, y) = seen(&s, cell);
            if (0.25..1.38).contains(&y) {
                press(&mut self.game, x as f32, y as f32);
                if self.state()["sheet"] == "piece" && self.state()["sel"] == id { return true; }
            }
            self.turn();
        }
        false
    }

    /// Moves a piece to the best place there is a mark for, from several sides, if that's better than where it is.
    fn settle(&mut self, id: i64) -> bool {
        let Some(was) = self.piece(id) else { return false };
        if was["n"].as_f64().unwrap() >= 68.0 { return true; }
        if !self.open_piece(id) { return false; }
        self.press("move");
        let mut best = (was["n"].as_f64().unwrap() + 8.0, -1);
        for _ in 0..8 {
            for m in self.marks() { if m.3 > best.0 { best = (m.3, m.0); } }
            if best.0 >= 84.0 { break; }
            self.turn();
        }
        for _ in 0..9 {
            if best.1 < 0 { break; }
            if let Some(m) = self.marks().into_iter().find(|m| m.0 == best.1 && m.2 < 1.4) {
                press(&mut self.game, m.1, m.2);
                self.frames(20);
                break;
            }
            self.turn();
        }
        self.clear();
        self.piece(id).unwrap()["n"].as_f64().unwrap() > was["n"].as_f64().unwrap()
    }

    fn count(&self, kind: &str) -> usize {
        self.state()["pieces"].as_array().unwrap().iter().filter(|p| p["k"] == kind).count()
    }
    fn cost(&self, kind: &str) -> f64 {
        let orbit = self.n("orbit");
        let far = [1.0, 1.4, 2.4, 3.6][(orbit as usize).min(3)] + (orbit - 3.0).max(0.0) * 1.2;
        (content(kind)["cost"].as_f64().unwrap() * (1.0 + self.count(kind) as f64 * 0.35) * far / 5.0).round() * 5.0
    }
    fn buy(&mut self, kind: &str, careful: bool) -> bool {
        self.cost(kind) <= self.n("coins") && self.add(kind, careful)
    }
}

/// Where the middle of a cell is seen, worked out from the camera as the screen shows it.
fn seen(s: &Value, cell: i64) -> (f64, f64) {
    let n = |v: &Value| v.as_f64().unwrap();
    let (yaw, pitch, far, up) = (n(&s["yaw"]).to_radians(), n(&s["pitch"]).to_radians(), n(&s["far"]), n(&s["up"]));
    let at = [(cell % 9 - 4) as f64 * 2.0 - n(&s["mid"][0]), ((cell / 9) % 7 - 3) as f64 * 2.0 - n(&s["mid"][1]), (cell / 63 - 4) as f64 * 2.0 - n(&s["mid"][2])];
    let back = [yaw.sin() * pitch.cos(), pitch.sin(), yaw.cos() * pitch.cos()];
    let top = [-yaw.sin() * pitch.sin(), pitch.cos(), -yaw.cos() * pitch.sin()];
    let right = [yaw.cos(), 0.0, -yaw.sin()];
    let dot = |a: [f64; 3], b: [f64; 3]| a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
    let scale = 2.0 * 20.0_f64.to_radians().tan() * (far - dot(at, back));
    (0.5 + dot(at, right) / scale, 0.8 - (dot(at, top) + up) / scale)
}

fn content(name: &str) -> Value {
    serde_json::from_str::<Value>(&read("goo-station", "game.json")).unwrap()["content"][name].clone()
}

/// How many pieces there's room for.
fn room(orbit: usize) -> usize { content("most")[orbit.min(4)].as_u64().unwrap() as usize + orbit.saturating_sub(4).min(5) * 2 }
/// On a full station, takes off what there's plenty of, or else whatever does worst.
fn make_room(t: &mut Station) {
    let s = t.state();
    let pieces = s["pieces"].as_array().unwrap();
    if pieces.len() < room(s["orbit"].as_u64().unwrap() as usize) { return; }
    let n = |name: &str| s[name].as_f64().unwrap();
    let spare = if n("have") - n("need") > 9.0 { "wing" } else if n("cool") - n("heat") > 8.0 { "radiator" } else { "" };
    let worst = pieces.iter().filter(|p| if spare.is_empty() { p["k"] != "heart" && p["k"] != "battery" } else { p["k"] == spare }).min_by(|a, b| a["n"].as_f64().unwrap().total_cmp(&b["n"].as_f64().unwrap()));
    if t.open_piece(worst.unwrap()["id"].as_i64().unwrap()) { t.press("off"); }
    t.clear();
}

/// One look at the station, and whatever is worth doing.
fn play(t: &mut Station, careful: bool) {
    t.hush();
    if t.press("fly") { t.frames(80); t.hush(); return; }
    let s = t.state();
    let (goal, orbit) = (s["goal"].as_u64().unwrap() as usize, s["orbit"].as_u64().unwrap() as usize);
    let pieces = s["pieces"].as_array().unwrap();
    let kinds: Vec<String> = content("kinds").as_array().unwrap().iter().map(|k| k.as_str().unwrap().to_string()).filter(|k| content(k)["orbit"].as_u64().unwrap() as usize <= orbit).collect();
    let goals = &s["sky_now"]["goals"];
    let what = goals[goal]["what"].as_str().unwrap_or("");
    if !careful {
        // Whatever the goal names, or anything at all, wherever there's a dock, and never a second look
        let kind = if what == "have" { goals[goal]["k"].as_str().unwrap().to_string() } else { kinds[(t.seconds * 7.0) as usize % kinds.len()].clone() };
        t.buy(&kind, false);
        return;
    }
    // The one the button is about, or any that's marked while a goal is about that
    let marked: Vec<&Value> = pieces.iter().filter(|p| p["why"] != "").collect();
    let lacks = if (what == "cheer" || what == "well") && !marked.is_empty() { Some(marked[t.turn % marked.len()].clone()) } else { pieces.iter().find(|p| p["id"] == s["worst"]).cloned() };
    if let Some(piece) = &lacks {
        let why = piece["why"].as_str().unwrap();
        let cure = if why.contains("wing") { "wing" } else if why.contains("radiator") { "radiator" } else if why.contains("battery") { "battery" } else { "" };
        if !cure.is_empty() { make_room(t); t.buy(cure, true); return; }
        let id = piece["id"].as_i64().unwrap();
        if t.settle(id) { return; }
        // Nowhere suits it: it comes off again, for all it cost
        let full = room(orbit);
        if (pieces.len() + 2 > full || what == "cheer" || what == "well") && t.open_piece(id) {
            t.press("off");
            t.clear();
            if t.piece(id).is_none() { return; }
        }
    }
    if what == "night" || what == "power" || what == "cool" {
        make_room(t);
        t.buy(match what { "night" => "battery", "power" => "wing", _ => "radiator" }, true);
        return;
    }
    if what == "have" { t.buy(goals[goal]["k"].as_str().unwrap(), true); return; }
    // Room for more visitors, with power and ports enough for them
    let n = |name: &str| s[name].as_f64().unwrap();
    let rooms = ["pod", "cold", "float", "hall"].iter().map(|k| t.count(k)).sum::<usize>();
    let kind = if n("have") - n("need") < 3.0 { "wing" }
        else if orbit > 0 && n("cool") - n("heat") < 2.0 { "radiator" }
        else if orbit > 2 && n("night") - n("need") < 3.0 { "battery" }
        else if t.count("port") * 3 < rooms { "port" }
        else if what == "folk" { match goals[goal]["k"].as_str().unwrap() { "frost" => "cold", "topsy" => "float", "hummer" => "hall", _ => "pod" } }
        else if t.count("garden") * 3 < rooms { "garden" }
        else if t.count("workshop") <= orbit.min(2) { "workshop" }
        else if orbit > 1 && t.count("float") * 2 < rooms { "float" }
        else if t.count("kitchen") <= orbit.min(1) { "kitchen" }
        else { "pod" };
    if what == "cheer" && pieces.len() > 30 { return; }
    t.buy(kind, true);
}

fn run(seed: u64, careful: bool, minutes: f64, orbit: f64, mut each: impl FnMut(&Station)) -> Station {
    let mut t = Station::new(seed);
    while t.seconds < minutes * 60.0 && t.n("orbit") < orbit {
        play(&mut t, careful);
        t.frames(60);
        each(&t);
    }
    t
}

#[test]
#[ignore = "It only prints how a game goes, to tune costs by"]
fn how_a_station_goes() {
    for seed in std::env::var("SEEDS").unwrap_or("3".into()).split(',').map(|s| s.parse::<u64>().unwrap()) {
        let mut last = (-1.0, -1.0, 0.0);
        let began = std::time::Instant::now();
        let t = run(seed, true, 60.0, std::env::var("ORBITS").map_or(6.0, |o| o.parse().unwrap()), |t| {
            let now = (t.n("orbit"), t.n("goal"), t.seconds);
            if now.0 != last.0 || now.1 != last.1 || now.2 > last.2 + 240.0 {
                last = now;
                let s = t.state();
                let bad: Vec<String> = s["pieces"].as_array().unwrap().iter().filter(|p| p["why"] != "").map(|p| format!("{} {}", p["k"].as_str().unwrap(), p["why"].as_str().unwrap())).collect();
                println!("{:5.1} min  orbit {} goal {}  pieces {:2}  coins {:5}  earned {:4} avg {:.0}  cheer {:.0}  guests {}  all {}  power {}/{} heat {}/{}  lacks {} {}", t.seconds / 60.0, s["orbit"], s["goal"], s["pieces"].as_array().unwrap().len(), s["coins"], s["earned"], t.n("avg"), t.n("cheer"), s["pieces"].as_array().unwrap().iter().map(|p| p["g"].as_array().unwrap().len()).sum::<usize>(), s["all"], s["need"], s["have"], s["heat"], s["cool"], bad.len(), bad.first().cloned().unwrap_or_default());
            }
        });
        println!("seed {seed}: {:.1} min, orbit {}, took {:.1?}", t.seconds / 60.0, t.n("orbit"), began.elapsed());
    }
}

/// Past the last world with a name of its own, each is odd in its own way, says so, and is loved by one sort of visitor.
#[test]
fn every_far_world_is_odd_in_its_own_way() {
    let (mut odd, mut fans) = (std::collections::BTreeSet::new(), std::collections::BTreeSet::new());
    for orbit in 4..8 {
        let mut t = Station::new(3);
        t.game.act(&json!(["set", { "orbit": orbit - 1, "goal": 99 }])).unwrap();
        assert!(t.press("fly"));
        t.frames(80);
        t.hush();
        let s = t.state();
        assert_eq!(s["orbit"], orbit);
        let name = s["sky_now"]["odd"].as_str().unwrap().to_string();
        // (The heart's 5, and one sun wing)
        assert_eq!(s["have"], if name == "dim" { 9 } else { 11 }, "{name}");
        assert!(s["told"].as_array().unwrap().contains(&json!(format!("odd {name}"))), "{name} is never explained");
        odd.insert(name);
        fans.insert(s["sky_now"]["fans"].as_str().unwrap().to_string());
    }
    assert!(odd.len() == 4 && fans.len() == 4, "{odd:?} {fans:?}");
}

fn happy(s: &Value) -> usize {
    s["pieces"].as_array().unwrap().iter().filter(|p| p["why"] == "").count()
}

#[test]
fn care_flies_past_the_last_orbit_and_carelessness_doesnt() {
    // (Both at once, as each is a long game)
    let careless = std::thread::spawn(|| {
        let t = run(3, false, 11.0, 5.0, |_| {});
        (t.n("orbit"), t.n("avg"))
    });
    let good = run(3, true, 40.0, 4.0, |_| {});
    let s = good.state();
    assert!(good.n("orbit") == 4.0 && good.seconds < 25.0 * 60.0, "it was at orbit {} after {:.0} minutes", s["orbit"], good.seconds / 60.0);
    assert!(!s["sky_now"]["name"].as_str().unwrap().is_empty() && !s["sky_now"]["goals"].as_array().unwrap().is_empty());
    let (orbit, avg) = careless.join().unwrap();
    assert!(orbit <= 2.0 && avg * 2.0 < good.n("avg"), "careless got to orbit {orbit} with {avg} a day, and care {}", good.n("avg"));
}

#[test]
fn a_careless_station_is_put_right_for_free() {
    let mut t = run(5, false, 6.0, 5.0, |_| {});
    t.clear();
    let (was, count) = (happy(&t.state()), t.state()["pieces"].as_array().unwrap().len());
    let cheer = t.n("cheer");
    let paid = |t: &Station| t.state()["pieces"].as_array().unwrap().iter().map(|p| p["paid"].as_f64().unwrap()).sum::<f64>();
    let before = paid(&t);
    for _ in 0..3 {
        let ids: Vec<i64> = t.state()["pieces"].as_array().unwrap().iter().filter(|p| p["why"] != "").map(|p| p["id"].as_i64().unwrap()).collect();
        for id in ids {
            let coins = t.n("coins");
            t.settle(id);
            t.clear();
            assert!(t.n("coins") >= coins, "moving cost something");
        }
    }
    assert_eq!((paid(&t), t.state()["pieces"].as_array().unwrap().len()), (before, count));
    let now = happy(&t.state());
    assert!(now > was && t.n("cheer") > cheer, "{was} of {count} pieces did well, and after moving {now}");
}

#[test]
fn everything_comes_off_again_and_the_heart_alone_can_start_over() {
    let mut t = run(7, false, 4.0, 5.0, |_| {});
    let paid: f64 = t.state()["pieces"].as_array().unwrap().iter().map(|p| p["paid"].as_f64().unwrap()).sum();
    let had = t.n("coins");
    // Whatever the shape, some piece at its edge can always go
    for _ in 0..400 {
        let ids: Vec<i64> = t.state()["pieces"].as_array().unwrap().iter().filter(|p| p["k"] != "heart").map(|p| p["id"].as_i64().unwrap()).collect();
        let Some(&id) = ids.iter().rev().nth(t.turn % ids.len().max(1)) else { break };
        t.game.act(&json!(["set", { "sel": id, "sheet": "piece" }])).unwrap();
        t.press("off");
        t.clear();
        t.turn += 1;
    }
    assert_eq!(t.state()["pieces"].as_array().unwrap().len(), 1);
    assert!(t.n("coins") >= had + paid, "{} coins back of {paid}", t.n("coins") - had);
    // With nothing at all, the heart still earns, and pieces go on it
    t.game.act(&json!(["set", { "coins": 0 }])).unwrap();
    while t.n("coins") < t.cost("wing") {
        t.frames(20);
        assert!(t.seconds < 1200.0, "nothing was earned");
    }
    assert!(t.buy("wing", false));
}

/// A station with its port stopped, as `tick` stops one.
fn stopped() -> (Station, i64) {
    let mut t = Station::new(4);
    t.press("fast");
    assert!(t.add("pod", false));
    let mut pieces = t.state()["pieces"].clone();
    let id = pieces.as_array_mut().unwrap().iter_mut().find(|p| p["k"] == "port").map(|p| { p["shut"] = json!(30.0); p["id"].as_i64().unwrap() }).unwrap();
    t.game.act(&json!(["set", { "pieces": pieces, "redo": true }])).unwrap();
    t.frames(2);
    (t, id)
}

#[test]
fn a_piece_that_stops_is_mended_by_the_crew_or_by_hand() {
    let (mut t, id) = stopped();
    assert!(t.has("fix"));
    t.frames(20 * 31);
    assert!(t.piece(id).unwrap()["shut"].as_f64().unwrap() <= 0.0, "the crew never came");

    let (mut t, id) = stopped();
    let coins = t.n("coins");
    t.press("fix");
    t.frames(4);
    let s = t.state();
    let (x, y) = seen(&s, t.piece(id).unwrap()["c"].as_i64().unwrap());
    t.game.pointer(PointerPhase::Down, x as f32, y as f32).unwrap();
    let mut left = 20 * 20;
    while !t.state()["walk"].is_null() && left > 0 {
        t.frames(1);
        left -= 1;
    }
    t.game.pointer(PointerPhase::Up, x as f32, y as f32).unwrap();
    assert!(left > 0 && t.piece(id).unwrap()["shut"].as_f64().unwrap() <= 0.0, "holding on the piece never got there");
    assert!(t.n("coins") > coins);
}

#[test]
fn a_new_player_adds_a_piece_within_twenty_seconds() {
    let mut game = open("goo-station", 0, 1).unwrap();
    press_spot(&mut game, "skip");
    let mark = game.state()["marks"][0].clone();
    press(&mut game, mark[1].as_f64().unwrap() as f32, mark[2].as_f64().unwrap() as f32);
    press_spot(&mut game, "make pod");
    for _ in 0..20 { game.frame(0.05).unwrap(); }
    assert_eq!(game.state()["pieces"].as_array().unwrap().len(), 4);
    assert_eq!(game.state()["goal"], 1);
}

fn back_at(saved: &str, now: i64) -> (Player, f64) {
    let mut game = open("goo-station", 0, 9).unwrap();
    game.set_clock(now);
    assert!(game.restore(saved).unwrap());
    game.frame(0.05).unwrap();
    let coins = game.state()["away"]["coins"].as_f64().unwrap_or(0.0);
    (game, coins)
}

#[test]
fn a_saved_station_goes_on_and_earns_for_a_day_at_most() {
    let t = run(9, true, 4.5, 5.0, |_| {});
    let saved = t.game.save();
    let mut again = open("goo-station", 0, 9).unwrap();
    again.set_clock(NOON);
    assert!(again.restore(&saved).unwrap());
    let (was, now) = (t.state(), again.state());
    for name in ["pieces", "coins", "orbit", "goal", "sky_now", "day"] { assert_eq!(was[name], now[name], "{name}"); }
    again.frame(0.05).unwrap();

    let hour = 3600;
    let (_, some) = back_at(&saved, NOON + 8 * hour);
    let (mut game, day) = back_at(&saved, NOON + 24 * hour);
    let (_, month) = back_at(&saved, NOON + 30 * 24 * hour);
    let (_, early) = back_at(&saved, NOON - 40 * hour);
    assert!(some > 0.0 && day > some * 2.0, "8 hours brought {some} and 24 brought {day}");
    assert_eq!((day, early), (month, 0.0));
    let had = game.state()["coins"].as_f64().unwrap();
    press_spot(&mut game, "take");
    assert_eq!(game.state()["coins"].as_f64().unwrap(), had + day);
}

#[test]
fn keys_alone_can_build_turn_and_mend() {
    let mut t = Station::new(2);
    let mut keys = ["ArrowUp", "ArrowRight", "ArrowUp", "ArrowLeft", "ArrowLeft", "ArrowDown"].iter().cycle();
    for _ in 0..40 {
        t.game.key("Enter").unwrap();
        if t.state()["sheet"] == "build" { break; }
        t.game.key("Backspace").unwrap();
        t.game.key(keys.next().unwrap()).unwrap();
        t.frames(10);
    }
    assert_eq!(t.state()["sheet"], "build");
    t.game.key("Backspace").unwrap();
    assert_eq!(t.state()["sheet"], "");
    let yaw = t.n("yaw");
    t.game.key("q").unwrap();
    t.frames(10);
    assert!(t.n("yaw") < yaw - 5.0);

    let (mut t, id) = stopped();
    t.press("fix");
    for _ in 0..600 {
        t.frames(1);
        let s = t.state();
        if s["walk"].is_null() { break; }
        let (x, y) = seen(&s, t.piece(id).unwrap()["c"].as_i64().unwrap());
        for (key, on) in [("ArrowLeft", x < s["walk"]["x"].as_f64().unwrap() - 0.02), ("ArrowRight", x > s["walk"]["x"].as_f64().unwrap() + 0.02), ("ArrowUp", y < s["walk"]["y"].as_f64().unwrap() - 0.02), ("ArrowDown", y > s["walk"]["y"].as_f64().unwrap() + 0.02)] {
            if on { t.game.key(key).unwrap(); } else { t.game.key_up(key); }
        }
    }
    assert!(t.piece(id).unwrap()["shut"].as_f64().unwrap() <= 0.0, "the arrow keys never got there");
}

#[test]
#[ignore = "It only prints times"]
fn how_long_a_moment_takes() {
    let mut t = run(3, true, 12.0, 4.0, |_| {});
    t.clear();
    t.frames(100);
    let began = std::time::Instant::now();
    t.frames(2000);
    println!("a moment: {:.3} ms with {} pieces", began.elapsed().as_secs_f64() / 2.0, t.state()["pieces"].as_array().unwrap().len());
    let mut small = Station::new(1);
    let began = std::time::Instant::now();
    small.frames(2000);
    println!("a moment: {:.3} ms with 3 pieces", began.elapsed().as_secs_f64() / 2.0);
    let began = std::time::Instant::now();
    for _ in 0..200 { t.state(); }
    println!("state: {:.3} ms", began.elapsed().as_secs_f64() * 5.0);
    let began = std::time::Instant::now();
    for _ in 0..200 { t.game.items(false).unwrap(); }
    println!("a drawing: {:.3} ms", began.elapsed().as_secs_f64() * 5.0);
    let began = std::time::Instant::now();
    for _ in 0..30 { t.turn(); }
    println!("a turn: {:.3} ms", began.elapsed().as_secs_f64() * 1000.0 / 30.0);
}
