//! Goo Explorers: a bot that looks in a few times a day finishes the story with the same presses a player has, forecasts come
//! true as often as they say, coming home early always helps the next try, and no clock can leave a team stuck.

mod common;
use common::*;
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};
use std::collections::HashMap;

const NOON: i64 = 1_800_000_000;
const HOUR: i64 = 3600;

struct Camp {
    game: Player,
    now: i64,
    about: Value,
    random: Random,
    traits: HashMap<String, Vec<String>>,
}

fn int(v: &Value) -> i64 {
    v.as_f64().unwrap_or(0.0) as i64
}
fn list(v: &Value) -> Vec<Value> {
    v.as_array().cloned().unwrap_or_default()
}
fn texts(v: &Value) -> Vec<String> {
    list(v).iter().map(|t| t.as_str().unwrap().to_string()).collect()
}

/// What a team can do at a place, worked out from what a player can read, without the script's help.
#[derive(Clone, Debug)]
struct Plan {
    place: i64,
    who: Vec<String>,
    gear: Vec<String>,
    meal: String,
    sure: i64,
}

impl Camp {
    fn new(seed: u64) -> Self {
        let mut game = open("goo-explorers", 0, seed).unwrap();
        game.set_clock(NOON);
        let data: Value = serde_json::from_str(&read("goo-explorers", "game.json")).unwrap();
        let about = data["content"].clone();
        let traits = about["goos"].as_object().unwrap().iter().map(|(k, a)| (k.clone(), texts(&a["traits"]))).collect();
        let mut camp = Self { game, now: NOON, about, random: Random::new(seed), traits };
        camp.later(0);
        camp
    }

    fn state(&self) -> Value {
        self.game.state()
    }

    fn has(&self, id: &str) -> bool {
        self.game.spots().iter().any(|s| s.id == id)
    }

    fn press(&mut self, id: &str) {
        press_spot(&mut self.game, id);
    }

    fn put(&mut self, parts: Value) {
        self.game.act(&json!(["set", parts])).unwrap();
    }

    /// Lets some time go by on the clock, with the game open again at the end of it, and reads what's said.
    fn later(&mut self, seconds: i64) {
        self.now += seconds;
        self.game.set_clock(self.now);
        for _ in 0..12 {
            self.game.frame(0.05).unwrap();
            self.hush();
        }
    }

    fn hush(&mut self) {
        while self.has("skip") {
            self.press("skip");
        }
        if self.has("fin") {
            self.press("fin");
            self.press("back");
        }
    }

    fn mode(&self) -> String {
        self.state()["mode"].as_str().unwrap().to_string()
    }

    fn won(&self) -> usize {
        list(&self.state()["wins"]).iter().filter(|w| int(w) > 0).count()
    }

    fn done(&self) -> bool {
        int(&self.state()["wins"][29]) > 0
    }

    /// Unpacks every team that's home, and gives whether each went all the way.
    fn unpack(&mut self) -> Vec<bool> {
        let mut all = Vec::new();
        'again: loop {
            for (i, t) in list(&self.state()["teams"]).iter().enumerate() {
                let well = int(&t["roll"]) < int(&t["sure"]);
                let home = t["long"].as_f64().unwrap() * if well { 1.0 } else { 0.7 };
                if t["gone"].as_f64().unwrap() < home {
                    continue;
                }
                self.press(&format!("team {i}"));
                assert_eq!(self.mode(), "home");
                all.push(self.state()["unpack"][0]["good"] == true);
                while self.mode() == "home" {
                    self.press("next");
                }
                self.hush();
                continue 'again;
            }
            return all;
        }
    }

    fn skills(&self, k: &str, state: &Value) -> [i64; 4] {
        let a = &self.about["goos"][k];
        let xp = state["goos"].as_array().unwrap().iter().find(|g| g["k"] == k).map_or(0, |g| int(&g["xp"]));
        let level = 1 + [3, 7, 13, 21, 32].iter().filter(|n| xp >= **n).count() as i64;
        let mut all = [0; 4];
        for (i, one) in all.iter_mut().enumerate() {
            *one = int(&a["base"][i]);
        }
        all[int(&a["first"]) as usize] += level / 2;
        all[int(&a["second"]) as usize] += (level - 1) / 2;
        all
    }

    fn place(&self, state: &Value, n: i64) -> Value {
        if n < 30 { self.about["places"][n as usize].clone() } else { list(&state["beyond"]).into_iter().find(|p| p["n"] == n).unwrap() }
    }

    fn sure(&self, state: &Value, n: i64, who: &[String], gear: &[String], meal: &str) -> i64 {
        let p = &self.place(state, n);
        let trait_of = |name: &str| who.iter().filter(|k| self.traits[k.as_str()].iter().any(|t| t == name)).count() as i64;
        let mut have = [0; 4];
        for k in who {
            for (i, s) in self.skills(k, state).iter().enumerate() {
                have[i] += s;
            }
        }
        if who.len() == 3 {
            have[2] += trait_of("cosy");
        }
        if int(&p["mins"]) >= 60 {
            have[1] += trait_of("owl");
        }
        if n >= 30 || int(&state["wins"][n as usize]) == 0 {
            have[3] += trait_of("brave");
        }
        for g in gear {
            let a = &self.about["gear"][g.as_str()];
            have[int(&a["skill"]) as usize] += int(&a["adds"]) - i64::from(int(&state["gear"][g.as_str()]["wear"]) >= 3);
        }
        if !meal.is_empty() {
            have[int(&self.about["meals"][meal]["skill"]) as usize] += 2 + trait_of("foodie");
        }
        let mut help = if n < 30 { int(&state["known"][n as usize]) } else { int(&p["knew"]) };
        for (i, a) in who.iter().enumerate() {
            for b in &who[i + 1..] {
                let name = if a < b { format!("{a} {b}") } else { format!("{b} {a}") };
                let many = int(&state["bonds"][name.as_str()]);
                help += i64::from(many >= 4) + i64::from(many >= 10);
            }
        }
        let short: i64 = (0..4).map(|i| if int(&p["asks"][i]) > 0 { (int(&p["asks"][i]) - have[i]).max(0) } else { 0 }).sum();
        let sure = (10 - 2 * (short - help).max(0)).clamp(1, 10);
        if sure < 10 { (sure + trait_of("lucky")).min(10) } else { sure }
    }

    fn free(&self, state: &Value) -> Vec<String> {
        list(&state["goos"]).iter().filter(|g| g["out"] == false).map(|g| g["k"].as_str().unwrap().to_string()).collect()
    }

    /// The best team for a place with everyone and everything at camp.
    fn best(&self, state: &Value, n: i64) -> Option<Plan> {
        let free = self.free(state);
        let p = self.place(state, n);
        let asked: Vec<i64> = (0..4).filter(|i| int(&p["asks"][*i as usize]) > 0).collect();
        let mut spare: Vec<(i64, String)> = Vec::new();
        for (k, g) in state["gear"].as_object().unwrap() {
            let a = &self.about["gear"][k.as_str()];
            if int(&g["n"]) > int(&g["out"]) && asked.contains(&int(&a["skill"])) {
                spare.push((-int(&a["adds"]), k.clone()));
            }
        }
        spare.sort();
        let mut best: Option<Plan> = None;
        let mut consider = |who: Vec<String>| {
            let packer = who.iter().filter(|k| self.traits[k.as_str()].iter().any(|t| t == "packer")).count();
            let (mut gear, mut meal): (Vec<String>, String) = (Vec::new(), String::new());
            let mut sure = self.sure(state, n, &who, &gear, &meal);
            // (What's still short is filled a piece at a time)
            while gear.len() < who.len() + packer && sure < 10 {
                let Some((better, k)) = spare.iter().filter(|(_, k)| !gear.contains(k)).map(|(_, k)| { let mut with = gear.clone(); with.push(k.clone()); (self.sure(state, n, &who, &with, &meal), k.clone()) }).max_by_key(|(s, _)| *s) else { break };
                if better < sure { break; }
                gear.push(k);
                sure = better;
            }
            if sure < 10 {
                for (m, many) in state["meals"].as_object().unwrap() {
                    if int(many) > 0 && asked.contains(&int(&self.about["meals"][m.as_str()]["skill"])) {
                        let with = self.sure(state, n, &who, &gear, m);
                        if with > sure {
                            sure = with;
                            meal = m.clone();
                        }
                    }
                }
            }
            if best.as_ref().is_none_or(|b| sure > b.sure) {
                best = Some(Plan { place: n, who, gear, meal, sure });
            }
        };
        for i in 0..free.len() {
            for j in i + 1..free.len() {
                consider(vec![free[i].clone(), free[j].clone()]);
                for k in j + 1..free.len() {
                    consider(vec![free[i].clone(), free[j].clone(), free[k].clone()]);
                }
            }
        }
        best
    }

    fn open_places(&self, state: &Value) -> Vec<i64> {
        let wins: Vec<i64> = list(&state["wins"]).iter().map(int).collect();
        let won = wins.iter().filter(|w| **w > 0).count() as i64;
        let mut all: Vec<i64> = (0..30).filter(|&n| if n == 29 { won >= 29 } else { n < won + 3 || wins[n as usize] > 0 }).collect();
        all.extend(list(&state["beyond"]).iter().map(|p| int(&p["n"])));
        let busy: Vec<i64> = list(&state["teams"]).iter().map(|t| int(&t["p"]["n"])).collect();
        all.retain(|n| !busy.contains(n));
        all
    }

    fn tents(&self) -> usize {
        match self.won() { 0..3 => 1, 3..11 => 2, _ => 3 }
    }

    /// Sends a team by pressing what a player would, and checks that the game's forecast is the one worked out here.
    fn send(&mut self, plan: &Plan) {
        self.press("trip");
        let land = if plan.place >= 30 { 4 } else { int(&self.about["places"][plan.place as usize]["land"]) };
        self.press(&format!("land {land}"));
        self.press(&format!("place {}", plan.place));
        for k in texts(&self.state()["picked"]) {
            self.press(&format!("goo {k}"));
        }
        for k in &plan.who {
            self.press(&format!("goo {k}"));
        }
        for k in &plan.gear {
            self.press(&format!("pack {k}"));
        }
        if !plan.meal.is_empty() {
            self.press(&format!("eat {}", plan.meal));
        }
        assert_eq!(int(&self.state()["fc"]["sure"]), plan.sure, "The forecast for {plan:?}");
        let before = list(&self.state()["teams"]).len();
        self.press("send");
        assert_eq!(list(&self.state()["teams"]).len(), before + 1, "{plan:?} didn't leave: {}", self.state()["note"]);
    }

    /// Answers whatever postcards ask.
    fn read_post(&mut self) {
        for i in 0..list(&self.state()["teams"]).len() {
            self.press(&format!("team {i}"));
            if self.mode() != "team" {
                while self.mode() == "home" { self.press("next"); }
                self.hush();
                return;
            }
            if self.has("say 1") {
                let which = self.random.below(2);
                self.press(&format!("say {which}"));
            }
            self.press("back");
        }
    }

    /// Makes one kind of meal, stirring when the spoon is over the green.
    fn cook(&mut self, meal: &str) {
        self.press("cook");
        self.press(&format!("make {meal}"));
        for _ in 0..2000 {
            self.game.frame(0.02).unwrap();
            let c = self.state()["cook"].clone();
            if c["done"] == true { break; }
            let (t, tries) = (c["t"].as_f64().unwrap(), c["tries"].as_f64().unwrap());
            let needle = 0.5 - (t * (1.9 + tries * 0.45)).cos() * 0.5;
            if t > 0.4 && (needle - c["zone"].as_f64().unwrap()).abs() < 0.05 {
                self.press("stir");
            }
        }
        self.press("served");
        self.press("back");
    }

    /// Goes for a walk, planning the way when `careful` and stepping anywhere when not. Gives its stars and whether it got there.
    fn walk(&mut self, land: usize, careful: bool) -> (i64, bool) {
        self.press("walk");
        if self.has("stroll 0") {
            self.press(&format!("stroll {land}"));
        }
        for _ in 0..200 {
            let w = self.state()["walk"].clone();
            if w["end"] != "" {
                self.press("done");
                return (int(&w["stars"]), w["end"] == "flag");
            }
            let light = int(&w["light"]);
            if w["asks"] == true {
                let (r, c) = (int(&w["r"]) as usize, int(&w["c"]) as usize);
                let yes = after_deal(&w, r, c, light, 1) > after_deal(&w, r, c, light, 0);
                self.press(if careful && yes { "yes" } else { "nope" });
                continue;
            }
            let steps: Vec<String> = self.game.spots().iter().filter(|s| s.id.starts_with("step")).map(|s| s.id.clone()).collect();
            if steps.is_empty() {
                self.game.frame(0.05).unwrap();
                continue;
            }
            let r = int(&w["r"]);
            let roads = if r < 0 { list(&w["first"]) } else { list(&w["stops"][r as usize][int(&w["c"]) as usize]["roads"]) };
            let any = self.random.below(roads.len());
            let pick = if careful {
                roads.iter().filter(|road| int(&road[1]) <= light).max_by_key(|road| ahead(&w, r + 1, int(&road[0]), light - int(&road[1]))).unwrap()
            } else {
                &roads[any]
            };
            self.press(&format!("step {}", int(&pick[0])));
        }
        panic!("A walk never ended");
    }

    /// Makes the first thing from a wish list that can be paid, and mends what's worn.
    fn make_gear(&mut self) {
        let state = self.state();
        self.press("gear");
        for kind in ["whistle", "scarf", "candle", "boots", "lantern", "quilt", "drum", "hooks", "beam", "stove", "banner"] {
            if state["gear"][kind].is_null() {
                self.press(&format!("kind {kind}"));
                self.press("build");
            }
        }
        for (kind, g) in state["gear"].as_object().unwrap() {
            if int(&g["wear"]) >= 3 {
                self.press(&format!("kind {kind}"));
                self.press("mend");
                for i in 0..6 {
                    self.press(&format!("sew {i}"));
                }
                assert_eq!(int(&self.state()["gear"][kind.as_str()]["wear"]), 0);
            }
        }
        self.press("back");
    }

    /// One look at the camp by somebody who thinks about it.
    fn visit(&mut self) {
        self.unpack();
        self.read_post();
        self.make_gear();
        let state = self.state();
        for (food, meal) in [("honey", "cakes"), ("glowcap", "soup"), ("mint", "cocoa"), ("berry", "buns")] {
            if int(&state["mats"][food]) >= 3 && int(&state["meals"][meal]) < 2 {
                self.cook(meal);
            }
        }
        while list(&self.state()["teams"]).len() < self.tents() {
            let state = self.state();
            let mut plans: Vec<Plan> = self.open_places(&state).iter().filter(|n| **n >= 30 || int(&state["wins"][**n as usize]) == 0).filter_map(|n| self.best(&state, *n)).collect();
            plans.sort_by_key(|p| (-p.sure, p.place));
            let Some(plan) = plans.first() else { break };
            self.send(&plan.clone());
        }
    }
}

/// The most still to be had from a stop on a walk with that much daylight, or far below nothing without a way to the flag.
fn ahead(w: &Value, r: i64, c: i64, light: i64) -> i64 {
    if r > 5 {
        return 0;
    }
    let s = &w["stops"][r as usize][c as usize];
    let here = match s["kind"].as_str().unwrap() { "good" => int(&s["n"]), "gift" => 3, _ => 0 };
    let light = light + if s["kind"] == "rest" { 2 } else { 0 };
    let most = (0..if s["kind"] == "ask" { 2 } else { 1 }).map(|deal| after_deal(w, r as usize, c as usize, light, deal)).max().unwrap();
    here + most
}

/// The same from a stop that has been reached, helping there (`deal` 1, an hour for 4 goods) or not.
fn after_deal(w: &Value, r: usize, c: usize, light: i64, deal: i64) -> i64 {
    let mut best = -99;
    for road in list(&w["stops"][r][c]["roads"]) {
        let left = light - deal - int(&road[1]);
        if left >= 0 {
            best = best.max(deal * 4 + ahead(w, r as i64 + 1, int(&road[0]), left));
        }
    }
    best
}

/// A few looks a day: a quarter of an hour each morning, noon, afternoon, and evening, then a night's sleep.
fn days(camp: &mut Camp, most: usize, mut look: impl FnMut(&mut Camp)) -> usize {
    for day in 0..most {
        for gap in [4 * HOUR, 4 * HOUR, 4 * HOUR, 11 * HOUR] {
            for _ in 0..5 {
                look(camp);
                if camp.done() { return day + 1; }
                camp.later(180);
            }
            camp.later(gap);
        }
    }
    most
}

#[test]
fn a_few_visits_a_day_finish_the_story() {
    for seed in [2] {
        let mut camp = Camp::new(seed);
        let mut walks = 0;
        let mut log = Vec::new();
        let took = days(&mut camp, 40, |camp| {
            let before = camp.won();
            camp.visit();
            walks += 1;
            if walks % 3 == 0 {
                let state = camp.state();
                let land = [0, 8, 16, 23].iter().filter(|n| camp.open_places(&state).contains(n)).count().max(1) - 1;
                camp.walk(land, true);
            }
            if camp.won() > before { log.push(format!("{}@{:.1}h", camp.won(), (camp.now - NOON) as f64 / 3600.0)); }
        });
        println!("seed {seed}: {took} days, {log:?}");
        assert!(camp.done(), "Only {} places after {took} days", camp.won());
        assert!((4..=14).contains(&took), "{took} days");
        assert_eq!(list(&camp.state()["goos"]).len(), 12);
        // Then there are always more places
        for _ in 0..6 {
            camp.visit();
            camp.later(9 * HOUR);
        }
        assert!(!list(&camp.state()["keeps"]).is_empty());
        assert_eq!(list(&camp.state()["beyond"]).len(), 4);
    }
}

/// Teams of anybody, sent anywhere with nothing packed, get much less far in the same days, and still get somewhere.
#[test]
fn careless_teams_get_much_less_far() {
    let mut camp = Camp::new(4);
    days(&mut camp, 5, |camp| {
        camp.unpack();
        while list(&camp.state()["teams"]).len() < camp.tents() {
            let state = camp.state();
            let mut free = camp.free(&state);
            if free.len() < 2 { break; }
            let places = camp.open_places(&state);
            let place = places[camp.random.below(places.len())];
            let who: Vec<String> = (0..2).map(|_| { let i = camp.random.below(free.len()); free.remove(i) }).collect();
            let sure = camp.sure(&state, place, &who, &[], "");
            camp.send(&Plan { place, who, gear: vec![], meal: String::new(), sure });
        }
    });
    let won = camp.won();
    println!("careless: {won} places in 5 days");
    assert!((5..=20).contains(&won), "{won} places");
}

/// Everything after the story, or as much of it as `won` says.
fn later_on(camp: &mut Camp, won: usize, xp: i64) {
    let goos: Vec<Value> = texts(&camp.about["order"]).iter().map(|k| json!({ "k": k, "xp": xp, "trips": 3, "out": false })).collect();
    let gear: Value = camp.about["gear"].as_object().unwrap().keys().map(|k| (k.clone(), json!({ "n": 3, "out": 0, "wear": 0 }))).collect::<serde_json::Map<_, _>>().into();
    let wins: Vec<i64> = (0..30).map(|i| i64::from(i < won)).collect();
    let told: Vec<&String> = camp.about["tale"].as_object().unwrap().keys().collect();
    let parts = json!({ "goos": goos, "gear": gear, "wins": wins, "told": told, "talk": [], "meals": { "buns": 90, "soup": 90, "cakes": 90, "cocoa": 90 } });
    camp.put(parts);
}

#[test]
fn forecasts_come_true_as_often_as_they_say() {
    let mut camp = Camp::new(11);
    // (How often each forecast was given and came true, for the whole way and for something extra)
    let (mut way, mut extra) = ([[0.0_f64; 2]; 11], [[0.0_f64; 2]; 11]);
    for round in 0..500 {
        // (Fresh each time, so that nobody grows and nothing is learned)
        later_on(&mut camp, 12, 6);
        camp.put(json!({ "bonds": {}, "known": vec![0; 30], "curios": [] }));
        let state = camp.state();
        let place = 5 + (round % 9);
        let mut free = camp.free(&state);
        let who: Vec<String> = (0..2 + round as usize % 2).map(|_| { let i = camp.random.below(free.len()); free.remove(i) }).collect();
        let sure = camp.sure(&state, place, &who, &[], "");
        camp.send(&Plan { place, who, gear: vec![], meal: String::new(), sure });
        let promised = int(&camp.state()["teams"][0]["extra"]) as usize;
        assert_eq!(int(&camp.state()["teams"][0]["sure"]), sure);
        camp.later(9 * HOUR);
        camp.press("team 0");
        let bag = list(&camp.state()["unpack"]);
        way[sure as usize][0] += 1.0;
        way[sure as usize][1] += f64::from(u8::from(bag[0]["good"] == true));
        extra[promised][0] += 1.0;
        extra[promised][1] += f64::from(u8::from(bag.iter().any(|u| u["extra"] == true)));
        while camp.mode() == "home" { camp.press("next"); }
        camp.hush();
    }
    println!("{way:?}\n{extra:?}");
    for (name, all) in [("the way", way), ("extra", extra)] {
        for (n, [given, came]) in all.iter().enumerate() {
            let hope = given * n as f64 / 10.0;
            let spread = (hope * (1.0 - n as f64 / 10.0)).sqrt();
            assert!((came - hope).abs() <= spread * 3.5 + 0.001, "{name}, {n} in 10: {came} of {given}");
        }
    }
    assert!(way.iter().filter(|w| w[0] > 5.0).count() >= 5, "Too few kinds of forecast were tried");
}

/// The worst team there is, with nothing, at the hardest place: each time they come home early it asks for less, until it can be done.
#[test]
fn coming_home_early_always_helps() {
    let mut camp = Camp::new(6);
    later_on(&mut camp, 29, 0);
    let who = vec!["nib".to_string(), "button".to_string()];
    let mut tries = 0;
    let mut last = 0;
    while !camp.done() {
        // (Never any wiser, so only the way gets easier)
        let mut goos = list(&camp.state()["goos"]);
        for g in &mut goos { g["xp"] = json!(0); }
        camp.put(json!({ "goos": goos, "bonds": {} }));
        let state = camp.state();
        let sure = camp.sure(&state, 29, &who, &[], "");
        assert!(sure >= last && sure >= 1);
        last = sure;
        camp.send(&Plan { place: 29, who: who.clone(), gear: vec![], meal: String::new(), sure });
        camp.later(9 * HOUR);
        let went = camp.unpack();
        assert_eq!(went.len(), 1);
        assert_eq!(camp.free(&camp.state()).len(), 12, "Everybody is home again");
        tries += 1;
        assert!(tries <= 30, "Still not there after {tries} tries");
    }
}

#[test]
fn no_clock_leaves_a_team_stuck() {
    let mut camp = Camp::new(8);
    let plan = Plan { place: 0, who: vec!["nib".into(), "dumpling".into()], gear: vec![], meal: String::new(), sure: 10 };
    camp.send(&plan);
    camp.later(30);
    let gone = |camp: &Camp| camp.state()["teams"][0]["gone"].as_f64().unwrap();
    let before = gone(&camp);
    assert!(before >= 30.0);
    // The clock is set back a year: no time went by, and the trip goes on from there
    camp.later(-365 * 24 * HOUR);
    assert_eq!(gone(&camp), before);
    camp.later(60);
    assert_eq!(gone(&camp), before + 60.0);
    // Saved, closed for months, and opened again
    let saved = camp.game.save();
    let mut again = open("goo-explorers", 0, 8).unwrap();
    assert!(again.restore(&saved).unwrap());
    camp.game = again;
    camp.later(100 * 24 * HOUR);
    assert_eq!(camp.unpack(), [true]);
    assert_eq!(camp.won(), 1);
    assert_eq!(camp.free(&camp.state()), ["nib", "dumpling", "wick"]);
}

#[test]
fn a_postcards_answer_does_what_it_says() {
    let choices = list(&Camp::new(1).about["choices"]);
    for (i, choice) in choices.iter().enumerate() {
        for which in 0..2 {
            let mut camp = Camp::new(20 + i as u64);
            later_on(&mut camp, 8, 7);
            let state = camp.state();
            let who = vec!["marrow".to_string(), "plum".to_string()];
            let sure = camp.sure(&state, 8, &who, &[], "");
            camp.send(&Plan { place: 8, who, gear: vec![], meal: String::new(), sure });
            let mut teams = camp.state()["teams"].clone();
            let long = teams[0]["long"].as_f64().unwrap();
            for card in teams[0]["cards"].as_array_mut().unwrap() { card["ask"] = json!(-1); }
            teams[0]["cards"][0]["ask"] = json!(i);
            teams[0]["sure"] = json!(5);
            teams[0]["extra"] = json!(5);
            camp.put(json!({ "teams": teams }));
            camp.later((long * 0.25) as i64);
            camp.press("team 0");
            camp.press(&format!("say {which}"));
            assert!(!camp.has("say 0"), "It can only be answered once");
            let t = &camp.state()["teams"][0];
            let by = |name: &str| if which == 1 { int(&choice[name]) } else { 0 };
            assert_eq!(int(&t["sure"]), 5 + by("sure"), "{choice}");
            assert_eq!(int(&t["extra"]), 5 + by("extra"), "{choice}");
            assert_eq!(int(&t["more"]), by("mats"), "{choice}");
            let quick = if which == 1 { choice["quick"].as_f64().unwrap_or(0.0) } else { 0.0 };
            let now = t["long"].as_f64().unwrap();
            assert!(if quick > 0.0 { now < long } else if quick < 0.0 { now > long } else { now == long }, "{choice}");
        }
    }
}

#[test]
fn a_planned_walk_brings_home_more_than_a_careless_one() {
    let mut camp = Camp::new(3);
    let (mut stars, mut lost, mut careless) = (0, 0, 0);
    for _ in 0..25 {
        let before = camp.state()["mats"].clone();
        let (got, there) = camp.walk(0, true);
        assert!(there, "A planned walk always reaches the flag");
        assert_eq!(got, 3, "The best way there is earns every star");
        assert!(int(&camp.state()["mats"]["twine"]) + int(&camp.state()["mats"]["berry"]) > int(&before["twine"]) + int(&before["berry"]));
        stars += got;
        let (got, there) = camp.walk(0, false);
        careless += got;
        lost += i32::from(!there);
    }
    println!("careless walks: {careless} stars to {stars}, {lost} of 25 home in the dark");
    assert!(careless * 2 < stars, "{careless} stars of {stars}");
}

/// Made places can all be won by a camp that has finished the story, though not always for certain.
#[test]
fn places_beyond_the_map_can_be_won() {
    let mut camp = Camp::new(5);
    later_on(&mut camp, 30, 40);
    camp.press("trip");
    camp.press("back");
    let (mut certain, mut hopes) = (0, Vec::new());
    for n in 30..70 {
        let mut p = camp.game.made_level(n + 1).unwrap();
        p["n"] = json!(n);
        p["knew"] = json!(0);
        p["slot"] = json!(0);
        let mut state = camp.state();
        state["beyond"] = json!([p]);
        let plan = camp.best(&state, n as i64).unwrap();
        hopes.push(plan.sure);
        certain += i32::from(plan.sure == 10);
    }
    println!("beyond: {hopes:?}");
    assert!(hopes.iter().all(|h| *h >= 6), "{hopes:?}");
    assert!(certain >= 25, "Only {certain} of 40 can be made certain");
}

/// Every place can be planned for and written home from, on the map and beyond it, with each kind of thing that stands there.
#[test]
fn every_place_can_be_seen() {
    let mut camp = Camp::new(9);
    let props: Vec<String> = list(&camp.about["places"]).iter().map(|p| p["prop"].as_str().unwrap().to_string()).collect();
    for n in 0..30 {
        later_on(&mut camp, if n == 29 { 29 } else { 30 }, 40);
        let who = vec!["nib".to_string(), "dumpling".to_string()];
        let sure = camp.sure(&camp.state(), n, &who, &[], "");
        camp.send(&Plan { place: n, who, gear: vec![], meal: String::new(), sure });
        camp.game.frame(0.05).unwrap();
        camp.press("team 0");
        // (Opened again right here, where nothing drawn at camp has been made yet)
        let saved = camp.game.save();
        camp.game = open("goo-explorers", 0, 9).unwrap();
        assert!(camp.game.restore(&saved).unwrap());
        camp.game.set_clock(camp.now);
        camp.game.frame(0.05).unwrap();
        camp.press("back");
        camp.later(9 * HOUR);
        assert_eq!(camp.unpack().len(), 1, "{}", props[n as usize]);
    }
}
