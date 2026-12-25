//! Goo Kingdom: bots play whole stories with the same presses a player has. Every ending can be reached, any choices at all
//! reach one, nothing ever leaves a player stuck, careful play is quicker than careless, and no words run out of their box.

mod common;
use common::*;
use fabric_engine_web::{Item, Kind, Player};
use serde_json::{Value, json};
use std::collections::{BTreeMap, HashSet};

const ID: &str = "goo-kingdom";

struct Random(u64);
impl Random {
    fn below(&mut self, n: usize) -> usize {
        self.0 = self.0.wrapping_mul(6_364_136_223_846_793_005).wrapping_add(1_442_695_040_888_963_407);
        (self.0 >> 33) as usize % n
    }
}

fn content(name: &str) -> Value {
    serde_json::from_str::<Value>(&read(ID, "game.json")).unwrap()["content"][name].clone()
}

fn requests() -> Vec<Value> {
    ["ask_king", "ask_woods", "ask_ruins", "ask_swamp", "ask_castle", "ask_laws", "ask_after"].iter().flat_map(|name| content(name).as_array().unwrap().clone()).collect()
}

struct Kingdom {
    game: Player,
    random: Random,
    asked: Vec<String>,
    /// How often each store ran out, and a land asked for help
    sad: usize,
}

impl Kingdom {
    fn new(seed: u64) -> Self {
        Self { game: open(ID, 0, seed).unwrap(), random: Random(seed), asked: Vec::new(), sad: 0 }
    }

    fn at(&self, name: &str) -> Value {
        self.game.state()[name].clone()
    }

    fn wait(&mut self, seconds: f32) {
        for _ in 0..(seconds / 0.05).ceil() as usize {
            self.game.frame(0.05).unwrap();
        }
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

    /// Answers with one of a kind when there is one, or else by chance.
    fn answer(&mut self, lean: &str) {
        let ask = self.at("ask");
        self.asked.push(ask["id"].as_str().unwrap().to_string());
        let answers = ask["answers"].as_array().unwrap();
        let k = answers.iter().position(|a| a["lean"] == lean).unwrap_or_else(|| self.random.below(answers.len()));
        self.press(&format!("a{k}"));
        assert_eq!(self.at("phase"), "reply");
        self.wait(0.5);
        self.press("on");
    }

    /// Sends everybody where they're most use: to a land that needs help, for what's about to run out, or to mend.
    fn send_well(&mut self) {
        for who in self.at("team").as_array().unwrap().clone() {
            let state = self.game.state();
            let n = state["open"].as_u64().unwrap() as usize;
            let lands = state["lands"].as_array().unwrap();
            let jobs = state["jobs"].as_object().unwrap().clone();
            let have: Vec<f64> = state["have"].as_array().unwrap().iter().map(|v| v.as_f64().unwrap()).collect();
            let helped = |i: usize| jobs.values().any(|j| j[0] == i && j[1] == "help");
            let getting = |i: usize| jobs.values().any(|j| j[0] == i && j[1] == "gather");
            let best = content("helpers")[who.as_str().unwrap()]["best"].as_str().unwrap().to_string();
            let (mut to, mut what) = (0, "gather");
            if let Some(i) = (0..n).find(|&i| lands[i]["sad"].as_i64().unwrap() >= 0 && !helped(i)) {
                (to, what) = (i, "help");
            } else if have[0] < 25.0 && !getting(0) && best != "mend" {
            } else if have[2] < 22.0 && n > 1 && !getting(1) && best != "mend" {
                to = 1;
            } else if have[3] < 22.0 && n > 2 && !getting(2) && best != "mend" {
                to = 2;
            } else if let Some(i) = (0..n).find(|&i| lands[i]["p"].as_u64().unwrap() < 100) {
                (to, what) = (i, "mend");
            }
            self.send(to, what);
        }
    }

    fn send(&mut self, land: usize, what: &str) {
        self.press(&format!("land{land}"));
        self.press(if self.has(what) { what } else { "gather" });
    }

    fn send_anyhow(&mut self) {
        for _ in 0..self.at("team").as_array().unwrap().len() {
            let land = self.random.below(self.at("open").as_u64().unwrap() as usize);
            let what = ["mend", "gather", "help"][self.random.below(3)];
            self.send(land, what);
        }
    }

    /// Goes on by one step, whatever is going on now. The answer is false at the end of the story.
    fn step(&mut self, lean: &str, well: bool) -> bool {
        self.hush();
        for have in self.at("have").as_array().unwrap() {
            assert!((0.0..=100.0).contains(&have.as_f64().unwrap()), "{have}");
        }
        match self.at("phase").as_str().unwrap() {
            "court" => self.answer(lean),
            "send" => {
                if well { self.send_well() } else { self.send_anyhow() }
                self.press("end");
                self.sad += self.at("lands").as_array().unwrap().iter().filter(|l| l["sad"].as_i64().unwrap() >= 0).count();
            }
            "turn" => self.wait(2.8),
            "fin" => return false,
            other => panic!("stuck in {other}"),
        }
        true
    }

    /// Plays the story to its end, and gives how many seasons it took.
    fn story(&mut self, lean: &str, well: bool) -> u64 {
        for _ in 0..3000 {
            if !self.step(lean, well) {
                return self.at("season").as_u64().unwrap();
            }
        }
        panic!("no end after {} seasons: {}", self.at("season"), self.game.state());
    }
}

#[test]
fn every_ending_can_be_reached() {
    for lean in ["king", "all", "you", "merry"] {
        for seed in 1..4 {
            let mut game = Kingdom::new(seed);
            let seasons = game.story(lean, true);
            println!("{lean} {seed}: {seasons} seasons, {} asked, {} sad, have {}, lean {}", game.asked.len(), game.sad, game.at("have"), game.at("lean"));
            assert_eq!(game.at("ended"), lean);
            assert_eq!(game.at("ends"), json!([lean]));
            assert!((14..=30).contains(&seasons), "{lean}: {seasons} seasons");
        }
    }
}

#[test]
fn any_choices_at_all_reach_an_ending() {
    let mut endings = HashSet::new();
    let mut asked = HashSet::new();
    let (mut careful, mut careless) = (0, 0);
    for seed in 10..22 {
        let mut game = Kingdom::new(seed);
        careless += game.story("", false);
        endings.insert(game.at("ended").as_str().unwrap().to_string());
        asked.extend(game.asked);
        careful += Kingdom::new(seed).story("", true);
    }
    println!("careless {careless}, careful {careful}, endings {endings:?}, {} requests", asked.len());
    assert!(careless as f64 > careful as f64 * 1.35, "looking after the stores should be quicker: {careful} and {careless} seasons");
    assert!(endings.len() >= 3, "{endings:?}");
    assert!(asked.len() > 60, "{}", asked.len());
}

/// With every store empty and every land in need of help, there's still a way on, even for somebody who only rests a while.
#[test]
fn nothing_leaves_a_player_stuck() {
    let mut game = Kingdom::new(5);
    game.hush();
    game.game.act(&json!(["set", { "have": [0, 0, 0, 0], "season": 5 }])).unwrap();
    for _ in 0..8 {
        while game.at("phase") != "send" {
            game.step("you", true);
        }
        game.press("end");
        game.wait(2.8);
        game.hush();
    }
    assert!(game.at("lands")[0]["sad"].as_i64().unwrap() >= 0, "nobody asked for help with nothing in store: {}", game.at("have"));
    game.story("you", true);
}

/// What an answer says it does is what it does, whatever is asked, and each one leads on.
#[test]
fn every_answer_does_what_it_says() {
    let all = requests();
    assert!(all.len() >= 60);
    let news = content("news");
    let ids: HashSet<&str> = all.iter().map(|r| r["id"].as_str().unwrap()).collect();
    let known: HashSet<String> = all.iter().flat_map(|r| r["answers"].as_array().unwrap()).flat_map(|a| a["sets"].as_array().cloned().unwrap_or_default()).map(|f| f.as_str().unwrap().to_string()).chain((0..4).flat_map(|i| content("laws")[i]["laws"].as_array().unwrap().iter().map(|l| format!("law_{}", l["id"].as_str().unwrap())).collect::<Vec<_>>())).collect();
    let after: Vec<Value> = content("after").as_array().unwrap().iter().map(|a| a[0].clone()).collect();
    for needs in all.iter().map(|r| r["needs"].clone()).chain(after) {
        for flag in needs.as_array().into_iter().flatten() {
            assert!(known.contains(flag.as_str().unwrap()), "nothing sets {flag}");
        }
    }
    for ask in &all {
        for (k, answer) in ask["answers"].as_array().unwrap().iter().enumerate() {
            if let Some(next) = answer["later"][1].as_str() {
                assert!(ids.contains(next) || news[next].is_object(), "{next}");
            }
            let mut game = Kingdom::new(3);
            game.hush();
            game.game.act(&json!(["set", { "ask": ask, "have": [50, 50, 50, 50], "phase": "court" }])).unwrap();
            game.press(&format!("a{k}"));
            let have: Vec<i64> = game.at("have").as_array().unwrap().iter().map(|v| v.as_i64().unwrap() - 50).collect();
            assert_eq!(json!(have), answer["does"], "{}", ask["id"]);
            if let Some(friend) = answer["joins"].as_str() {
                assert!(game.at("team").as_array().unwrap().contains(&json!(friend)));
            }
            game.wait(0.5);
            game.press("on");
            assert_ne!(game.at("phase"), "reply", "{}", ask["id"]);
        }
    }
}

/// The numbers at the top as friends are sent out are what the season then does.
#[test]
fn what_a_season_will_do_is_shown_before_it_ends() {
    let mut game = Kingdom::new(8);
    let mut checked = 0;
    while checked < 12 {
        if game.at("phase") == "send" && !game.has("skip") {
            game.send_well();
            let shown: Vec<i64> = game.game.items(false).unwrap().iter().filter_map(|item| match item {
                Item::Text(t) if t.y < 0.07 && t.size < 0.04 => t.text.parse().ok(),
                _ => None,
            }).collect();
            let before: Vec<i64> = game.at("have").as_array().unwrap().iter().map(|v| v.as_i64().unwrap()).collect();
            assert_eq!(shown.len(), 4);
            game.press("end");
            for g in 0..4 {
                assert_eq!(game.at("have")[g].as_i64().unwrap(), (before[g] + shown[g]).clamp(0, 100));
            }
            checked += 1;
        }
        assert!(game.step("all", true));
    }
}

#[test]
fn seasons_go_on_without_end() {
    let mut game = Kingdom::new(2);
    let first = game.story("merry", true);
    game.press("on");
    let mut last: BTreeMap<String, u64> = BTreeMap::new();
    let from = game.asked.len();
    while game.at("season").as_u64().unwrap() < first + 60 {
        assert!(game.step("", true), "it ended again");
        let season = game.at("season").as_u64().unwrap();
        for id in game.asked.drain(..).skip(if last.is_empty() { from } else { 0 }).collect::<Vec<_>>() {
            if let Some(was) = last.insert(id.clone(), season) {
                assert!(season - was > 5, "{id} came back after {} seasons", season - was);
            }
        }
    }
    let wishes = game.at("wishes");
    println!("{} different requests, wishes {wishes}, have {}", last.len(), game.at("have"));
    assert!(wishes.as_array().unwrap().len() >= 14);
    assert!(wishes.as_array().unwrap().iter().any(|w| *w == true));
    // (And the story again, with its ending kept)
    game.game.act(&json!(["set", { "phase": "fin" }])).unwrap();
    game.press("again");
    assert_eq!(game.at("ends"), json!(["merry"]));
    assert_eq!(game.at("ended"), "");
    game.story("you", true);
    assert_eq!(game.at("ends"), json!(["merry", "you"]));
}

#[test]
fn it_goes_on_where_it_was_left() {
    let mut game = Kingdom::new(6);
    for turn in 0..160 {
        game.step("king", true);
        if turn % 9 == 0 {
            let saved = game.game.save();
            let mut again = Kingdom::new(6);
            assert!(again.game.restore(&saved).unwrap());
            assert_eq!(again.game.state(), game.game.state());
            game.game = again.game;
            game.game.items(false).unwrap();
        }
    }
}

#[test]
fn a_law_changes_once_a_year() {
    let mut game = Kingdom::new(4);
    while game.at("lands")[0]["law"] == -1 || game.at("phase") != "send" || game.has("skip") {
        game.step("all", true);
    }
    assert!(game.at("flags").as_array().unwrap().contains(&json!("law_table")));
    let season = game.at("season");
    game.game.key("b").unwrap();
    game.press("t1");
    game.press("change0");
    game.press("a2");
    game.wait(0.5);
    game.press("on");
    let flags = game.at("flags");
    assert!(flags.as_array().unwrap().contains(&json!("law_nap")) && !flags.as_array().unwrap().contains(&json!("law_table")), "{flags}");
    assert_eq!((game.at("phase"), game.at("season")), (json!("send"), season));
    game.game.key("b").unwrap();
    game.press("t1");
    assert!(!game.has("change0"));
}

/* ---- Words in their boxes ---- */

/// How wide each letter from a space to ~ is in the site's font, in hundredths of its size.
const WIDE: [u8; 95] = [28, 26, 48, 60, 60, 95, 74, 26, 38, 38, 45, 60, 26, 44, 26, 33, 60, 60, 60, 60, 60, 60, 60, 60, 60, 60, 26, 26, 60, 60, 60, 47, 95, 75, 69, 68, 77, 60, 57, 74, 78, 30, 37, 69, 57, 88, 75, 80, 66, 80, 70, 64, 63, 74, 73, 112, 68, 63, 61, 38, 33, 38, 60, 50, 39, 56, 61, 48, 61, 55, 38, 61, 59, 27, 27, 56, 33, 89, 59, 59, 61, 61, 41, 49, 40, 59, 53, 86, 56, 53, 48, 41, 30, 41, 60];

fn wide(words: &str) -> f32 {
    words.chars().map(|c| WIDE.get((c as usize).wrapping_sub(32)).map_or(0.6, |w| f32::from(*w) / 100.0)).sum()
}

/// How small words that wrap have to be to fit, beside how large they're meant to be.
fn shrinks(words: &str, size: f32, w: f32, h: f32) -> f32 {
    let mut now = size;
    while now > 0.012 {
        let (mut lines, mut line) = (1, 0.0);
        for word in words.split(' ') {
            let long = wide(word) * now;
            if line > 0.0 && line + (0.28 * now) + long > w {
                lines += 1;
                line = long;
            } else {
                line += if line > 0.0 { 0.28 * now } else { 0.0 } + long;
            }
        }
        if lines as f32 * now * 1.2 <= h && words.split(' ').all(|word| wide(word) * now <= w) {
            break;
        }
        now *= 0.92;
    }
    now / size
}

fn words_fit(game: &mut Player, place: &str) {
    // (What floats up over the lands has no box, so it has time to go)
    game.items(false).unwrap();
    for _ in 0..40 {
        game.animate(0.1);
    }
    let items = game.items(false).unwrap();
    for (i, item) in items.iter().enumerate() {
        let Item::Text(t) = item else { continue };
        if t.max_w > 0.0 {
            assert!(shrinks(&t.text, t.size, t.max_w, t.max_h) > if t.size > 0.045 { 0.8 } else { 0.9 }, "{place}: too much in its box: {}", t.text);
            continue;
        }
        let long = wide(&t.text) * t.size;
        let from = match format!("{:?}", t.align).as_str() { "Left" => t.x, "Right" => t.x - long, _ => t.x - long / 2.0 };
        // (The last box drawn under it, or else the view)
        let box_of = items[..i].iter().rev().find_map(|b| match b {
            Item::Shape(s) if s.kind == Kind::Rect && s.w > 0.05 && s.h > t.size * 0.9 && t.x >= s.x && t.x <= s.x + s.w && t.y >= s.y && t.y <= s.y + s.h => Some((s.x, s.x + s.w)),
            _ => None,
        });
        let (left, right) = box_of.map_or((0.0, 1.0), |(a, b)| (a.max(0.0), b.min(1.0)));
        assert!(from >= left - 0.002 && from + long <= right + 0.002, "{place}: \"{}\" goes from {from:.3} to {:.3}, and its box from {left:.3} to {right:.3}", t.text, from + long);
        assert!(t.size > 0.026, "{place}: too small to read: {}", t.text);
    }
}

#[test]
fn no_words_run_out_of_their_box() {
    let mut game = Kingdom::new(1);
    let talk = |game: &mut Kingdom, lines: &Value, place: &str| {
        for k in 0..lines.as_array().unwrap().len() {
            game.game.act(&json!(["set", { "talk": lines, "said": k }])).unwrap();
            words_fit(&mut game.game, place);
        }
    };
    for (name, lines) in content("tale").as_object().unwrap().iter().chain(content("ends").as_object().unwrap().iter().map(|(name, end)| (name, &end["scene"])).collect::<Vec<_>>()) {
        talk(&mut game, lines, name);
    }
    for (name, one) in content("news").as_object().unwrap() {
        talk(&mut game, &json!([[one["who"], one["says"]]]), name);
    }
    for one in content("after").as_array().unwrap() {
        talk(&mut game, &json!([[one[1], one[2]]]), "after");
    }
    let laws: Vec<Value> = content("laws").as_array().unwrap().iter().enumerate().map(|(i, l)| json!({ "id": "law", "law": i, "who": l["who"], "says": l["says"], "answers": l["laws"] })).collect();
    for ask in requests().iter().chain(&laws) {
        for (k, _) in ask["answers"].as_array().unwrap().iter().enumerate() {
            let place = format!("{} {k}", ask["id"]);
            let mut game = Kingdom::new(1);
            game.hush();
            game.game.act(&json!(["set", { "ask": ask, "phase": "court", "season": 107 }])).unwrap();
            if k == 0 { words_fit(&mut game.game, &place); }
            game.press(&format!("a{k}"));
            words_fit(&mut game.game, &place);
        }
    }
    // Whole stories and what comes after, with the book and what each friend can do
    let mut game = Kingdom::new(12);
    let mut done = false;
    for _ in 0..500 {
        let place = game.at("phase").to_string();
        words_fit(&mut game.game, &place);
        if game.at("phase") == "send" && !game.has("skip") {
            game.press("land0");
            words_fit(&mut game.game, "job");
            game.press("back");
            game.game.key("b").unwrap();
            for tab in ["t1", "t2", "t0"] {
                game.press(tab);
                words_fit(&mut game.game, "book");
            }
            while game.has("page") && game.at("page") != 1 {
                game.press("page");
                words_fit(&mut game.game, "book");
            }
            game.press("close");
        }
        if !game.step("king", true) {
            done = true;
            game.press("on");
        }
    }
    assert!(done);
}

/// Two seasons at each width, with every screen they go through, and a phone turned halfway.
#[test]
fn at_any_width_nothing_lies_over_anything_else_or_past_the_screen() {
    for beside in [0.0_f32, 0.4, 0.8, 1.07, 1.6] {
        let mut k = Kingdom::new(3);
        k.hush();
        // (All four lands are open, with a friend for each card)
        let mut lands = k.at("lands");
        for land in lands.as_array_mut().unwrap() { land["p"] = json!(60); }
        lands[1]["sad"] = json!(0);
        k.game.act(&json!(["set", { "open": 4, "lands": lands, "team": ["sprig", "pebble", "glim", "tumble", "king"], "told": ["start", "send", "open1", "open2", "open3"], "mem": [] }])).unwrap();
        let mut seen = HashSet::new();
        for turned in [false, true, false] {
            let now = if turned { 0.0 } else { beside };
            k.game.set_spare([now, 0.0]).unwrap();
            let a = if now < 0.75 { 0.0 } else { now };
            let check = |k: &Kingdom| {
                let phase = k.at("phase").to_string();
                let spots: Vec<_> = k.game.spots().iter().map(|s| (s.id.clone(), s.x, s.y, s.w, s.h)).collect();
                for (i, s) in spots.iter().enumerate() {
                    assert!(s.1 >= -a - 0.001 && s.1 + s.3 <= 1.001 + a && s.2 >= 0.0 && s.2 + s.4 <= 1.601, "{phase} at {now}: {s:?}");
                    for o in &spots[i + 1..] {
                        let over = (s.1 + s.3).min(o.1 + o.3) - s.1.max(o.1) > 0.001 && (s.2 + s.4).min(o.2 + o.4) - s.2.max(o.2) > 0.001;
                        // (Upright, the lands go on under what's chosen from, and each other's edges)
                        let both = s.0.starts_with("land") && o.0.starts_with("land");
                        assert!(!over || both || (a == 0.0 && (s.0.starts_with("land") || o.0.starts_with("land"))), "{phase} at {now}: {s:?} over {o:?}");
                    }
                }
            };
            for _ in 0..60 {
                k.hush();
                check(&k);
                let phase = k.at("phase").as_str().unwrap().to_string();
                seen.insert(phase.clone());
                match phase.as_str() {
                    "court" => {
                        k.press("a0");
                        check(&k);
                        k.wait(0.5);
                        k.press("on");
                    }
                    "send" => {
                        for land in 0..4 {
                            k.press(&format!("land{land}"));
                            assert_eq!(k.at("at"), land, "at {now}");
                            check(&k);
                            k.press("gather");
                        }
                        k.press("end");
                        break;
                    }
                    _ => k.wait(1.0),
                }
            }
        }
        assert!(seen.contains("send") && seen.contains("court"), "{seen:?} at {beside}");
    }
}
