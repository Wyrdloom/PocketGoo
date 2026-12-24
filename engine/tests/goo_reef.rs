//! Goo Reef: a bot that only presses what a player can brings every reef to life, a careless one is slower but always gets there,
//! and whatever goes wrong on a reef mends once it's put right.

mod common;
use common::*;
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};
use std::collections::BTreeMap;

const NOON: i64 = 1_800_000_000;
type Square = (usize, usize);

struct Reef {
    game: Player,
    data: Value,
    now: i64,
    seconds: f64,
}

fn apart(a: Square, b: Square) -> f64 {
    (a.0 as f64 - b.0 as f64).hypot(a.1 as f64 - b.1 as f64)
}

impl Reef {
    fn new(number: u64) -> Self {
        let mut game = open("goo-reef", 0, 3).unwrap();
        game.set_clock(NOON);
        let data: Value = serde_json::from_str(&read("goo-reef", "game.json")).unwrap();
        let mut reef = Self { game, data: data["content"].clone(), now: NOON, seconds: 0.0 };
        reef.wait(0.1);
        if number > 1 {
            // (From the chart, or from "Next reef" for the endless ones)
            reef.game.act(&json!(["set", { "reached": number }])).unwrap();
            reef.game.items(false).unwrap();
            reef.press("map");
            reef.press(&if number > 6 { String::from("beyond") } else { format!("reef{number}") });
            reef.wait(0.1);
        }
        reef
    }

    fn state(&self) -> Value {
        self.game.state()
    }

    fn press(&mut self, id: &str) {
        press_spot(&mut self.game, id);
        self.game.items(false).unwrap();
    }

    fn has(&self, id: &str) -> bool {
        self.game.spots().iter().any(|s| s.id == id)
    }

    /// Lets time pass, and closes whatever comes up.
    fn wait(&mut self, seconds: f64) {
        for _ in 0..(seconds / 0.05).ceil() as usize {
            self.game.frame(0.05).unwrap(); common::moment(&self.game);
            self.seconds += 0.05;
        }
        self.now += seconds as i64;
        self.game.items(false).unwrap();
        while self.has("skip") {
            self.press("skip");
        }
    }

    fn done(&self) -> bool {
        self.state()["done"] == json!(true)
    }

    fn at_home(&self) -> usize {
        self.state()["folk"].as_array().unwrap().iter().filter(|f| f["state"] == "home").count()
    }

    fn light(&self) -> f64 {
        self.state()["light"].as_f64().unwrap()
    }

    /// Drags the reef until a square is well in view, and taps it.
    fn tap(&mut self, at: Square) {
        for _ in 0..12 {
            let place = self.place(at);
            if (0.12..0.88).contains(&place.0) && (0.35..1.2).contains(&place.1) {
                return press(&mut self.game, place.0, place.1);
            }
            use fabric_engine_web::PointerPhase::{Down, Move, Up};
            let to = (0.5 + (0.5 - place.0).clamp(-0.4, 0.4), 0.7 + (0.7 - place.1).clamp(-0.25, 0.25));
            self.game.pointer(Down, 0.5, 0.7).unwrap();
            self.game.pointer(Move, to.0, to.1).unwrap();
            // (Held still before letting go, so it doesn't slide on)
            self.game.pointer(Move, to.0, to.1).unwrap();
            self.game.pointer(Up, to.0, to.1).unwrap();
            self.game.items(false).unwrap();
        }
        panic!("{at:?} can't be brought into view: it's at {:?} with the view at {} {}", self.place(at), self.state()["cx"], self.state()["cz"]);
    }

    /// Where a square is seen: straight down from 9 up and 7.5 toward the front, `wide` across.
    fn place(&self, at: Square) -> (f32, f32) {
        let state = self.state();
        let n = |name: &str| state[name].as_f64().unwrap();
        let floor = match self.letter(at) { b',' => -1.4, b'%' => -1.22, b'#' | b'=' | b'k' => 0.2, b'w' => 0.3, b'o' => -0.12, _ => 0.0 };
        let long = 9f64.hypot(7.5);
        let (x, z) = (at.1 as f64 - 6.5 - n("cx"), at.0 as f64 - 7.5 - n("cz"));
        ((0.5 + x / n("wide")) as f32, (0.8 + (z * 9.0 / long - floor * 7.5 / long) / n("wide")) as f32)
    }

    fn letter(&self, at: Square) -> u8 {
        self.state()["l"]["rows"][at.0].as_str().unwrap().as_bytes()[at.1]
    }

    /// Plants something, waiting for the light it takes.
    fn plant(&mut self, kind: &str, at: Square) {
        let cost = self.data["plants"][kind]["cost"].as_f64().unwrap();
        for _ in 0..400 {
            if self.light() >= cost {
                break;
            }
            self.wait(1.0);
        }
        if self.done() {
            return;
        }
        let before = self.state()["plants"].as_array().unwrap().len();
        if self.state()["chosen"] != json!(kind) {
            self.press(&format!("card {kind}"));
        }
        self.tap(at);
        self.game.items(false).unwrap();
        let state = self.state();
        assert_eq!(state["plants"].as_array().unwrap().len(), before + 1, "{kind} at {at:?} on {} with {} light: {}", self.letter(at) as char, state["light"], state["note"]);
        self.wait(0.5);
    }

    fn lift(&mut self, at: Square) {
        if self.state()["chosen"] != json!("") {
            let chosen = self.state()["chosen"].as_str().unwrap().to_string();
            self.press(&format!("card {chosen}"));
        }
        self.tap(at);
        self.game.items(false).unwrap();
        self.press("lift");
    }

    /// Waits until everybody's home, for so many seconds at most.
    fn settle(&mut self, most: f64) -> bool {
        let end = self.seconds + most;
        while !self.done() && self.seconds < end {
            self.wait(1.0);
        }
        self.done()
    }
}

/// What a garden needs in all, each kind of plant with how many: the rules as the pictures tell them.
fn plan(level: &Value, data: &Value) -> Vec<String> {
    let mut all: BTreeMap<String, u64> = BTreeMap::new();
    for guest in level["guests"].as_array().unwrap() {
        for need in data["folk"][guest[0].as_str().unwrap()]["needs"].as_array().unwrap() {
            let kind = need[0].as_str().unwrap();
            if data["plants"].get(kind).is_some() {
                let n = all.entry(kind.to_string()).or_default();
                *n = (*n).max(need[1].as_u64().unwrap());
            }
        }
        // Each of a creature's kind has its own home, and a Grump makes the little fish want another coral
        let home = all.entry(data["folk"][guest[0].as_str().unwrap()]["home"].as_str().unwrap().to_string()).or_default();
        *home = (*home).max(guest[1].as_u64().unwrap());
        if guest[0] == "grump" {
            all.insert(String::from("twig"), 3);
        }
        if guest[0] == "crab" {
            let buttons = all.entry(String::from("button")).or_default();
            *buttons = (*buttons).max(guest[1].as_u64().unwrap());
        }
    }
    // (What helps the others goes first)
    let order = ["raft", "tube", "lamp", "kelp", "button", "fan", "bloom", "twig", "cup", "weed"];
    order.iter().flat_map(|k| std::iter::repeat_n(k.to_string(), all.get(*k).copied().unwrap_or(0) as usize)).collect()
}

struct Rules {
    rows: Vec<Vec<u8>>,
    vents: Vec<Square>,
}

impl Rules {
    fn new(level: &Value) -> Self {
        let rows: Vec<Vec<u8>> = level["rows"].as_array().unwrap().iter().map(|r| r.as_str().unwrap().bytes().collect()).collect();
        let vents = (0..16).flat_map(|r| (0..14).map(move |c| (r, c))).filter(|&(r, c)| rows[r][c] == b'O').collect();
        Self { rows, vents }
    }

    /// Whether a plant does well at a square beside those already there.
    fn well(&self, kind: &str, at: Square, all: &[(String, Square)], in_the_end: bool) -> bool {
        let s = self.rows[at.0][at.1];
        let next_to = |k: &str| all.iter().any(|p| p.0 == k && p.1 != at && apart(p.1, at) <= 1.6);
        let (sand, rock) = (b".,~c".contains(&s), b"#%=k".contains(&s));
        let (deep, cold, flow, open) = (b",%".contains(&s), b"ck".contains(&s), b"~=".contains(&s), s == b'o');
        let warm = self.vents.iter().any(|&v| apart(v, at) <= 3.2);
        let floats = open && next_to("raft");
        let stands = match kind {
            "weed" => sand && !flow,
            "twig" => rock || floats,
            "cup" => sand || rock || floats,
            "bloom" => sand || rock || floats,
            "fan" => rock && flow,
            "lamp" => deep,
            "kelp" => cold,
            "button" => s == b'w',
            "tube" => (sand || rock) && warm,
            _ => open,
        };
        let lit = !deep || !["weed", "twig", "bloom"].contains(&kind) || next_to("lamp");
        let cool = !warm || kind == "tube" || next_to("tube");
        let snug = !cold || !in_the_end || all.iter().filter(|p| p.1 != at && apart(p.1, at) <= 1.6).count() >= 2;
        let calm = !(["twig", "cup", "fan"].contains(&kind) && next_to("bloom")) && (kind != "bloom" || !["twig", "cup", "fan"].iter().any(|k| next_to(k)));
        stands && lit && cool && snug && calm
    }
}

/// Whether every guest would find a home in a garden, once they're all there.
fn all_stay(level: &Value, data: &Value, plants: &[(String, Square)]) -> bool {
    let mut left: Vec<&str> = Vec::new();
    for guest in level["guests"].as_array().unwrap() {
        left.extend(std::iter::repeat_n(guest[0].as_str().unwrap(), guest[1].as_u64().unwrap() as usize));
    }
    let grump = left.contains(&"grump");
    let mut home: Vec<(&str, Square)> = Vec::new();
    loop {
        let before = left.len();
        left.retain(|&kind| {
            let to = plants.iter().find(|p| {
                let near = |k: &str| plants.iter().filter(|q| q.0 == k && apart(q.1, p.1) <= 3.6).count() + home.iter().filter(|q| q.0 == k && apart(q.1, p.1) <= 3.6).count();
                p.0 == data["folk"][kind]["home"].as_str().unwrap()
                    && !home.contains(&(kind, p.1))
                    && data["folk"][kind]["needs"].as_array().unwrap().iter().all(|n| near(n[0].as_str().unwrap()) >= n[1].as_u64().unwrap() as usize + usize::from(kind == "dart" && grump))
            });
            if let Some(p) = to {
                home.push((kind, p.1));
            }
            to.is_none()
        });
        if left.is_empty() || left.len() == before {
            return left.is_empty();
        }
    }
}

/// Looks for a garden where everybody stays.
fn garden(level: &Value, data: &Value, wanted: &[String], random: &mut Random) -> Option<Vec<(String, Square)>> {
    let rules = Rules::new(level);
    for _ in 0..60_000 {
        let mid = (random.below(16), random.below(14));
        let mut squares: Vec<Square> = (0..16).flat_map(|r| (0..14).map(move |c| (r, c))).filter(|&s| apart(s, mid) <= 2.3).collect();
        for i in (1..squares.len()).rev() {
            squares.swap(i, random.below(i + 1));
        }
        let mut all: Vec<(String, Square)> = Vec::new();
        for kind in wanted {
            let Some(&at) = squares.iter().find(|&&s| all.iter().all(|p| p.1 != s) && rules.well(kind, s, &all, false)) else { break };
            all.push((kind.clone(), at));
        }
        if all.len() == wanted.len() && all.iter().all(|p| rules.well(&p.0, p.1, &all, true)) && (wanted.len() < 4 || all_stay(level, data, &all)) {
            return Some(all);
        }
    }
    None
}

/// Brings a reef to life with a good plan, and gives how long that took.
fn bring_to_life(number: u64) -> (Reef, f64) {
    let mut reef = Reef::new(number);
    let level = reef.state()["l"].clone();
    let wanted = plan(&level, &reef.data);
    let room = level["room"].as_u64().unwrap() as usize;
    assert!(wanted.len() <= room, "reef {number} needs {} plants, and has room for {room}", wanted.len());
    let plan = garden(&level, &reef.data, &wanted, &mut Random::new(number)).unwrap_or_else(|| panic!("no garden on reef {number}: {level}"));
    let from = reef.seconds;
    for (kind, at) in plan {
        reef.plant(&kind, at);
    }
    let done = reef.settle(150.0);
    let state = reef.state();
    assert!(done, "reef {number}: {} home, {}", reef.at_home(), state["folk"]);
    let took = reef.seconds - from;
    (reef, took)
}

#[test]
fn every_reef_made_by_hand_comes_to_life() {
    for number in 1..=6 {
        let (mut reef, took) = bring_to_life(number);
        println!("reef {number}: {took:.0} s, {} light left", reef.light());
        assert!(took < 260.0, "reef {number} took {took:.0} s");
        reef.wait(12.0);
        assert!(reef.has("on"), "the way on is there");
        reef.press("on");
        reef.wait(0.2);
        assert_eq!(reef.state()["reef"], json!(number + 1));
    }
}

#[test]
fn made_reefs_come_to_life_and_differ() {
    let mut seen = Vec::new();
    for number in 7..=18 {
        let (reef, took) = bring_to_life(number);
        println!("reef {number}: {took:.0} s");
        let l = &reef.state()["l"];
        seen.push(format!("{} {}", l["look"], l["guests"]));
    }
    seen.sort();
    seen.dedup();
    assert!(seen.len() >= 8, "{seen:?}");
}

/// As few plants as there can be give three stars, and a reef that came to life with more can still win them.
#[test]
fn a_reef_with_not_a_plant_too_many_gets_three_stars() {
    let (mut reef, _) = bring_to_life(1);
    assert_eq!(reef.state()["pearls"], 3);
    reef.wait(12.0);
    // (As it is when it was brought to life with plants to spare)
    let spare: Vec<Value> = {
        let state = reef.state();
        let free = |r: usize, c: usize| state["l"]["rows"][r].as_str().unwrap().as_bytes()[c] == b'.' && !state["plants"].as_array().unwrap().iter().any(|p| p["r"] == r && p["c"] == c);
        (0..16).flat_map(|r| (0..14).map(move |c| (r, c))).filter(|&(r, c)| free(r, c)).take(3).map(|(r, c)| json!(["weed", r, c, 0.0])).collect()
    };
    let kept = reef.state()["plants"].as_array().unwrap().clone();
    let more = spare.iter().enumerate().map(|(i, s)| { let mut p = kept[0].clone(); p["id"] = json!(900 + i); p["kind"] = s[0].clone(); p["r"] = s[1].clone(); p["c"] = s[2].clone(); p });
    reef.game.act(&json!(["set", { "card": "", "pearls": 1, "plants": kept.iter().cloned().chain(more).collect::<Vec<_>>() }])).unwrap();
    reef.wait(25.0);
    assert_eq!(reef.state()["pearls"], 1);
    // Lifting what nobody needs wins the others, once everybody has stayed for a while
    reef.game.act(&json!(["set", { "plants": kept }])).unwrap();
    reef.wait(5.0);
    assert_eq!(reef.state()["pearls"], 1);
    reef.wait(25.0);
    assert_eq!(reef.state()["pearls"], 3);
}

/// Plants whatever there's light for wherever it can stand, and mends only what shows a bubble, one plant at a time.
#[test]
fn a_careless_order_is_slower_but_recovers() {
    for number in [1, 4, 5] {
        let (_, best) = bring_to_life(number);
        let mut reef = Reef::new(number);
        let level = reef.state()["l"].clone();
        let mut random = Random::new(number + 40);
        let kinds: Vec<String> = level["plants"].as_array().unwrap().iter().map(|k| k.as_str().unwrap().to_string()).collect();
        let room = level["room"].as_u64().unwrap() as usize;
        for _ in 0..room {
            let kind = kinds[random.below(kinds.len())].clone();
            let cost = reef.data["plants"][&kind]["cost"].as_f64().unwrap();
            while reef.light() < cost {
                reef.wait(1.0);
            }
            // Any of the circles that are shown
            if reef.state()["chosen"] != json!(kind) {
                reef.press(&format!("card {kind}"));
            }
            let goods = reef.state()["goods"].as_array().unwrap().clone();
            let one = &goods[random.below(goods.len())];
            reef.plant(&kind, cell(one));
        }
        reef.wait(20.0);
        assert!(!reef.done(), "reef {number} came to life by luck");
        // The reef is full of the wrong things: all of it can be lifted for its whole price, and planted well
        let wanted = plan(&level, &reef.data);
        let good = garden(&level, &reef.data, &wanted, &mut random).unwrap_or_else(|| panic!("no garden on reef {number}"));
        while let Some(p) = reef.state()["plants"].as_array().unwrap().first().cloned() {
            let (light, cost) = (reef.light(), reef.data["plants"][p["kind"].as_str().unwrap()]["cost"].as_f64().unwrap());
            reef.lift(cell(&json!([p["r"], p["c"]])));
            assert!(reef.light() >= light + cost);
        }
        for (kind, at) in good {
            reef.plant(&kind, at);
        }
        assert!(reef.settle(150.0), "reef {number} never recovered: {}", reef.state()["folk"]);
        println!("reef {number}: {best:.0} s with a plan, {:.0} s without", reef.seconds);
        assert!(reef.seconds > best * 1.25, "reef {number}: careless took {:.0} s, and a plan {best:.0} s", reef.seconds);
    }
}

#[test]
fn whoever_drifts_off_comes_back() {
    let mut reef = Reef::new(1);
    let level = reef.state()["l"].clone();
    let good = garden(&level, &reef.data, &[String::from("twig"), String::from("twig"), String::from("weed")], &mut Random::new(2)).unwrap();
    reef.plant("twig", good[0].1);
    reef.plant("twig", good[1].1);
    reef.wait(12.0);
    let home = |reef: &Reef| reef.state()["folk"].as_array().unwrap().iter().filter(|f| f["kind"] == "dart" && f["state"] == "home").count();
    assert_eq!(home(&reef), 2, "two corals are a home for both schools");
    let light = reef.light();
    reef.lift(good[1].1);
    reef.wait(5.0);
    assert!(home(&reef) >= 1, "they give it some time");
    reef.wait(25.0);
    assert_eq!(home(&reef), 0);
    reef.plant("twig", good[1].1);
    reef.wait(20.0);
    assert_eq!(home(&reef), 2);
    // (Coming back isn't a way to get their gift again)
    assert!(reef.light() < light + 45.0 * 0.5, "{light} and then {}", reef.light());
}

#[test]
fn there_is_always_light_for_another_plant() {
    let mut reef = Reef::new(3);
    reef.game.act(&json!(["set", { "light": 0.0 }])).unwrap();
    reef.wait(25.0);
    let most = reef.data["plants"].as_object().unwrap().values().map(|p| p["cost"].as_f64().unwrap()).fold(0.0, f64::max);
    assert!(reef.light() >= most, "{} light", reef.light());
}

#[test]
fn a_reef_is_kept_and_lives_on_while_away() {
    let (mut reef, _) = bring_to_life(1);
    reef.wait(12.0);
    reef.press("stay");
    let saved = reef.game.save();
    let (home, light) = (reef.at_home(), reef.light());
    let ages = |state: &Value| state["plants"].as_array().unwrap().iter().map(|p| p["age"].as_f64().unwrap()).sum::<f64>();
    let old = ages(&reef.state());
    let mut later = open("goo-reef", 0, 3).unwrap();
    assert!(later.restore(&saved).unwrap());
    later.set_clock(reef.now + 7200);
    later.frame(0.05).unwrap();
    later.items(false).unwrap();
    press_spot(&mut later, "take");
    let state = later.state();
    assert!(state["light"].as_f64().unwrap() > light + 20.0, "{} light, and before {light}", state["light"]);
    assert!(ages(&state) > old + 7000.0);
    assert_eq!(state["folk"].as_array().unwrap().iter().filter(|f| f["state"] == "home").count(), home);
    // Sailing on and back finds it as it was
    reef.game = later;
    reef.game.items(false).unwrap();
    reef.press("on");
    reef.wait(0.3);
    assert_eq!(reef.state()["reef"], json!(2));
    reef.press("map");
    reef.press("reef1");
    reef.wait(0.3);
    assert!(reef.done());
    assert_eq!(reef.at_home(), home, "everybody is still there");
}

#[test]
fn it_can_be_played_with_keys_alone() {
    let mut reef = Reef::new(1);
    let level = reef.state()["l"].clone();
    let good = garden(&level, &reef.data, &[String::from("twig"), String::from("twig")], &mut Random::new(5)).unwrap();
    let mut key = |k: &str| {
        reef.game.key(k).unwrap();
        reef.game.items(false).unwrap();
    };
    key("ArrowUp");
    for (_, at) in &good {
        let from = cell(&reef.game.state()["at"]);
        let mut key = |k: &str| {
            reef.game.key(k).unwrap();
            reef.game.items(false).unwrap();
        };
        for _ in 0..from.0.abs_diff(at.0) { key(if at.0 < from.0 { "ArrowUp" } else { "ArrowDown" }); }
        for _ in 0..from.1.abs_diff(at.1) { key(if at.1 < from.1 { "ArrowLeft" } else { "ArrowRight" }); }
        for _ in 0..4 {
            if reef.game.state()["chosen"] == json!("twig") { break; }
            reef.game.key("e").unwrap();
        }
        reef.game.key("Enter").unwrap();
        reef.wait(1.0);
    }
    assert_eq!(reef.state()["plants"].as_array().unwrap().len(), 2, "{}", reef.state()["note"]);
    reef.game.key("Escape").unwrap();
    reef.game.key("x").unwrap();
    assert_eq!(reef.state()["plants"].as_array().unwrap().len(), 1);
    reef.game.key("w").unwrap();
    assert_eq!(reef.state()["mode"], json!("web"));
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins_from("goo-reef", |state| state["done"] == true, || {
        bring_to_life(1);
    });
}
