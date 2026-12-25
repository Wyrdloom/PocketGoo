//! Goo Trader, played by bots that press what a player presses and know only what the notebook says.

mod common;
use common::*;
use fabric_engine_web::Player;
use serde_json::{Value, json};
use std::collections::HashMap;

/// How somebody trades.
#[derive(Clone, Copy, PartialEq)]
enum Way {
    /// Reads the notebook, packs with care, haggles by the trader's face, and goes slowly over rough ground.
    Thoughtful,
    /// Buys whatever fits, throws it on the cart, and goes anywhere.
    Careless,
}

struct Trader {
    game: Player,
    /// What's known of every good.
    about: Value,
    way: Way,
    /// Seconds played.
    time: f32,
    dice: u64,
    /// Coins earned from selling on each road, and with each good.
    routes: HashMap<(i64, i64), i64>,
    goods: HashMap<String, i64>,
    trips: u32,
    /// Which town it came from.
    from: i64,
}

fn int(v: &Value) -> i64 {
    v.as_i64().unwrap_or_else(|| v.as_f64().unwrap_or(0.0) as i64)
}
fn words(v: &Value) -> Vec<String> {
    v.as_array().map_or(Vec::new(), |all| all.iter().map(|w| w.as_str().unwrap().to_string()).collect())
}
fn has(v: &Value, good: &str) -> bool {
    v.as_array().is_some_and(|all| all.iter().any(|g| g == good))
}

impl Trader {
    fn new(way: Way, seed: u64) -> Self {
        let mut game = open("goo-trader", 0, seed).unwrap();
        game.frame(0.05).unwrap(); common::moment(&game);
        let about: Value = serde_json::from_str(&read("goo-trader", "game.json")).unwrap();
        Self { game, about: about["content"]["goods"].clone(), way, time: 0.0, dice: seed * 7919 + 13, routes: HashMap::new(), goods: HashMap::new(), trips: 0, from: 0 }
    }
    fn state(&self) -> Value {
        self.game.state().clone()
    }
    fn roll(&mut self, sides: usize) -> usize {
        self.dice = self.dice.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        (self.dice >> 33) as usize % sides.max(1)
    }
    fn sees(&self, id: &str) -> bool {
        self.game.spots().iter().any(|s| s.id == id)
    }
    /// A press takes a person about a second.
    fn press(&mut self, id: &str) {
        self.listen();
        press_spot(&mut self.game, id);
        self.pass(0.8);
    }
    fn carry(&mut self, from: &str, to: &str) {
        self.listen();
        self.game.act(&json!(["carry", from, to])).unwrap_or_else(|e| panic!("{from} to {to}: {e}"));
        self.pass(1.2);
    }
    fn pass(&mut self, seconds: f32) {
        self.time += seconds;
        self.game.frame(0.05).unwrap(); common::moment(&self.game);
    }
    /// Skips whatever is being told.
    fn listen(&mut self) {
        for _ in 0..12 {
            if !self.sees("skip") {
                return;
            }
            press_spot(&mut self.game, "skip");
            self.pass(1.0);
        }
        panic!("the story never ends");
    }
    fn good(&self, name: &str) -> &Value {
        &self.about[name]
    }

    /// Sells what's wanted here, as many as still fetch a fair price.
    fn sell(&mut self) {
        loop {
            self.listen();
            let s = self.state();
            if s["sheet"] == "won" {
                return;
            }
            let here = int(&s["here"]) as usize;
            let load = s["load"].as_array().unwrap();
            let least = if self.way == Way::Careless { 0.0 } else if s["coins"].as_f64().unwrap() < 40.0 { 0.55 } else { 0.8 };
            // (What somebody asked for is kept for them)
            let kept = if self.way == Way::Careless { None } else { self.errand(&s).filter(|(_, _, to)| *to != here).map(|(good, _, _)| good) };
            let one = load.iter().find(|p| {
                let good = p["g"].as_str().unwrap();
                if kept.as_deref() == Some(good) && load.iter().filter(|q| q["g"] == *good).count() <= 4 { return false; }
                let tag = s["tags"].as_array().unwrap().iter().find(|t| t["g"] == *good);
                has(&s["towns"][here]["wants"], good) && tag.is_some_and(|t| t["price"].as_f64().unwrap() >= least * self.good(good)["price"].as_f64().unwrap() || self.asked(&s, here, good) > 0)
            });
            let Some(p) = one else { return };
            let (x, y) = (int(&p["x"]) + int(&p["c"][0][0]), int(&p["y"]) + int(&p["c"][0][1]));
            let good = p["g"].as_str().unwrap().to_string();
            self.carry(&format!("sq{x} {y}"), &format!("want {good}"));
            let got = int(&self.state()["coins"]) - int(&s["coins"]);
            assert!(got > 0, "{good} sold for nothing");
            *self.goods.entry(good).or_default() += got;
            *self.routes.entry((self.from.min(here as i64), self.from.max(here as i64))).or_default() += got;
        }
    }
    /// How many more of a good somebody in this town asked for.
    fn asked(&self, s: &Value, town: usize, good: &str) -> i64 {
        s["l"]["goals"].as_array().unwrap().iter().zip(s["goals"].as_array().unwrap()).filter(|(g, _)| g["k"] == "bring" && int(&g["t"]) == town as i64 && g["g"] == good).map(|(g, at)| int(&g["n"]) - int(at)).sum::<i64>().max(0)
    }
    /// The towns there's an open road to, and how many days away they are.
    fn roads(&self, s: &Value, from: usize) -> Vec<(usize, f64)> {
        let season = (int(&s["l"]["season"]) + (s["day"].as_f64().unwrap() / s["l"]["turn"].as_f64().unwrap()) as i64) % 4;
        let hearts = |i: &Value| int(&s["towns"][int(i) as usize]["hearts"]);
        s["roads"].as_array().unwrap().iter().filter(|r| !(r["pass"] == true && season == 3) && hearts(&r["a"]).max(hearts(&r["b"])) >= int(&r["gate"])).filter_map(|r| {
            let (a, b) = (int(&r["a"]) as usize, int(&r["b"]) as usize);
            let to = if a == from { b } else if b == from { a } else { return None };
            Some((to, s["apart"][a][b].as_f64().unwrap().max(0.6)))
        }).collect()
    }
    /// What a cartload of this town's goods, and what's on the cart, would earn in another, by the notebook.
    fn worth(&self, s: &Value, from: usize, to: usize) -> (f64, Vec<String>) {
        let mut room = 5.0 * 3.0 * 0.8;
        let mut coins = s["coins"].as_f64().unwrap();
        let mut all = 0.0;
        let mut buy = Vec::new();
        let page = &s["seen"][to];
        let kept = self.errand(s);
        let price = |g: &str| page[g][0].as_f64().unwrap_or_else(|| self.good(g)["price"].as_f64().unwrap() * 1.1);
        for p in s["load"].as_array().unwrap() {
            let g = p["g"].as_str().unwrap();
            room -= p["c"].as_array().unwrap().len() as f64;
            if has(&s["towns"][to]["wants"], g) && kept.as_ref().is_none_or(|(good, _, for_town)| good != g || *for_town == to) {
                all += price(g) + if self.asked(s, to, g) > 0 { 30.0 } else { 0.0 };
            }
        }
        // (The best for its size first, each a little less than the one before)
        let mut n: HashMap<&str, f64> = HashMap::new();
        let makes: Vec<&str> = s["towns"][from]["makes"].as_array().unwrap().iter().map(|g| g.as_str().unwrap()).filter(|g| has(&s["towns"][to]["wants"], g)).collect();
        while buy.len() < 9 {
            let best = makes.iter().filter_map(|&g| {
                let have = *n.get(g).unwrap_or(&0.0);
                let tag = s["tags"].as_array().unwrap().iter().find(|t| t["g"] == g);
                let cost = tag.map_or_else(|| s["seen"][from][g][0].as_f64().unwrap_or(99.0), |t| t["price"].as_f64().unwrap()) * (1.0 + 0.06 * have);
                if tag.is_some_and(|t| t["left"].as_f64().unwrap() <= have) { return None; }
                let size = self.good(g)["shape"].as_array().unwrap().len() as f64;
                let asked = self.asked(s, to, g) as f64 > have;
                let gain = price(g) * (1.0 - 0.085 * have) - cost + if asked { 30.0 } else { 0.0 };
                (gain > 2.0 && cost <= coins && size <= room).then_some((g, gain, cost, size))
            }).max_by(|a, b| (a.1 / a.3).total_cmp(&(b.1 / b.3)));
            let Some((g, gain, cost, size)) = best else { break };
            all += gain;
            coins -= cost;
            room -= size;
            *n.entry(g).or_default() += 1.0;
            buy.push(g.to_string());
        }
        (all, buy)
    }
    /// Puts something for sale on the cart, where nothing would go wrong with it.
    fn pack(&mut self, good: &str) -> bool {
        let s = self.state();
        let wide = 5 + int(&s["parts"][0]);
        let before = s["load"].as_array().unwrap().len();
        if self.way == Way::Careless {
            let x = self.roll(wide as usize);
            self.carry(&format!("make {good}"), &format!("sq{x} 0"));
            return self.state()["load"].as_array().unwrap().len() > before;
        }
        for x in 0..wide {
            let coins = int(&self.state()["coins"]);
            self.carry(&format!("make {good}"), &format!("sq{x} 0"));
            let now = self.state();
            if now["load"].as_array().unwrap().len() == before {
                continue;
            }
            if now["marks"].as_array().unwrap().iter().all(|m| m == "") {
                return true;
            }
            // Not there: it goes back for what it cost
            let p = now["load"].as_array().unwrap().last().unwrap().clone();
            self.carry(&format!("sq{} {}", int(&p["x"]) + int(&p["c"][0][0]), int(&p["y"]) + int(&p["c"][0][1])), &format!("make {good}"));
            assert_eq!(int(&self.state()["coins"]), coins, "{good} put back at once costs nothing");
        }
        false
    }
    fn jobs(&mut self) {
        let s = self.state();
        let n = s["towns"][int(&s["here"]) as usize]["jobs"].as_array().unwrap().len();
        if n == 0 {
            return;
        }
        self.press("board");
        for _ in 0..n {
            if self.sees("job0") {
                self.press("job0");
            }
        }
        if self.sees("shut") {
            self.press("shut");
        }
    }
    fn haggle(&mut self, good: &str) {
        self.press(&format!("make {good}"));
        if !self.sees("haggle") {
            return self.press("back");
        }
        self.press("haggle");
        for _ in 0..3 {
            let s = self.state();
            if s["mode"] != "haggle" || s["talks"]["over"] == true {
                break;
            }
            let reply = match s["talks"]["feels"].as_str().unwrap() { "silly" => "joke", "proud" => "praise", "testy" => "firm", _ => "kind" };
            self.press(reply);
            for _ in 0..30 {
                self.game.frame(0.05).unwrap(); common::moment(&self.game);
            }
            self.time += 1.5;
        }
        if self.sees("shake") {
            self.press("shake");
        }
        if self.sees("back") {
            self.press("back");
        }
    }
    /// Goes to another town, whatever comes on the way.
    fn travel(&mut self, to: usize) {
        self.press("book");
        if self.state()["look_at"] != json!(to) {
            self.press(&format!("town{to}"));
        }
        self.from = int(&self.state()["here"]);
        self.press("leave");
        assert_eq!(self.state()["mode"], "road", "no way to town {to}");
        self.trips += 1;
        let mut easy = false;
        for n in 0..4000 {
            if n % 4 == 0 {
                let s = self.state();
                if s["mode"] != "road" {
                    break;
                }
                if !s["meet"].is_null() {
                    let kind = s["meet"]["kind"].as_str().unwrap();
                    let id = match (self.way, kind) {
                        (Way::Thoughtful, "sit") => s["meet"]["right"].as_str().unwrap().to_string(),
                        (Way::Thoughtful, "toll") => format!("word{}", s["meet"]["picks"].as_array().unwrap().iter().position(|w| *w == s["meet"]["right"]).unwrap()),
                        (Way::Thoughtful, _) => "yes".into(),
                        (Way::Careless, _) => { let n = self.game.spots().len(); let k = self.roll(n); self.game.spots()[k].id.clone() }
                    };
                    let id = if self.sees(&id) { id } else { self.game.spots()[0].id.clone() };
                    self.press(&id);
                    self.time += 2.0;
                }
                // (Slowly only where it's rough, since the slow way lets the rain catch up)
                let (far, long) = (s["trip"]["far"].as_f64().unwrap(), s["trip"]["long"].as_f64().unwrap());
                let rough = s["roads"][int(&s["trip"]["r"]) as usize]["rough"].as_array().unwrap().iter().any(|at| {
                    let at = at.as_f64().unwrap();
                    (far - long * if s["trip"]["back"] == true { 1.0 - at } else { at }).abs() < 6.0
                });
                let risky = rough && self.way == Way::Thoughtful && s["marks"].as_array().unwrap().iter().any(|m| m == "fall");
                if risky != easy {
                    if risky { self.game.key(" ").unwrap(); } else { self.game.key_up(" "); }
                    easy = risky;
                }
            }
            self.game.frame(0.05).unwrap(); common::moment(&self.game);
            self.time += 0.05;
        }
        if easy {
            self.game.key_up(" ");
        }
        assert_eq!(int(&self.state()["here"]), to as i64, "the cart never got there");
        self.listen();
    }

    /// The town to go to next on the quickest open way to another, and the days it takes.
    fn way_to(&self, s: &Value, from: usize, to: usize) -> Option<(usize, f64)> {
        let mut far = vec![(f64::MAX, usize::MAX); s["towns"].as_array().unwrap().len()];
        far[from] = (0.0, from);
        for _ in 0..far.len() {
            for a in 0..far.len() {
                if far[a].0 == f64::MAX { continue; }
                for (b, days) in self.roads(s, a) {
                    if far[a].0 + days < far[b].0 {
                        far[b] = (far[a].0 + days, if a == from { b } else { far[a].1 });
                    }
                }
            }
        }
        (far[to].0 < f64::MAX && to != from).then(|| (far[to].1, far[to].0))
    }
    /// What somebody asked for that can be seen to now: the good, where it's from, and where it goes. When a town only makes
    /// it from something else, that comes first.
    fn errand(&self, s: &Value) -> Option<(String, usize, usize)> {
        let towns = s["towns"].as_array().unwrap();
        for goal in s["l"]["goals"].as_array().unwrap() {
            if goal["k"] != "bring" { continue; }
            let to = int(&goal["t"]) as usize;
            let good = goal["g"].as_str().unwrap();
            if self.asked(s, to, good) == 0 { continue; }
            let home = towns.iter().position(|t| has(&t["makes"], good)).unwrap();
            let from = towns[home]["turns"].as_object().and_then(|t| t.iter().find(|(_, made)| *made == good).map(|(from, _)| from.clone()));
            let loaded = s["load"].as_array().unwrap().iter().any(|p| p["g"] == good);
            if let Some(from) = from && !loaded && towns[home]["stock"][good].as_f64().unwrap_or(0.0) < 1.0 {
                return Some((from.clone(), towns.iter().position(|t| has(&t["makes"], &from)).unwrap(), home));
            }
            return Some((good.to_string(), home, to));
        }
        None
    }

    /// One visit: sells, buys, and goes on.
    fn visit(&mut self) {
        self.listen();
        self.sell();
        self.listen();
        if self.state()["sheet"] == "won" {
            return;
        }
        if self.way == Way::Careless {
            let makes = { let s = self.state(); words(&s["towns"][int(&s["here"]) as usize]["makes"]) };
            for _ in 0..8 {
                let k = self.roll(makes.len());
                self.pack(&makes[k]);
            }
            let s = self.state();
            let ways = self.roads(&s, int(&s["here"]) as usize);
            let k = self.roll(ways.len());
            return self.travel(ways[k].0);
        }
        self.jobs();
        let s = self.state();
        let here = int(&s["here"]) as usize;
        let errand = self.errand(&s);
        let toward = errand.as_ref().and_then(|(good, from, to)| {
            let loaded = s["load"].as_array().unwrap().iter().any(|p| p["g"] == *good);
            self.way_to(&s, here, if loaded || here == *from { *to } else { *from })
        });
        let mut best = (f64::MIN, here, Vec::new());
        for (to, days) in self.roads(&s, here) {
            let (gain, buy) = self.worth(&s, here, to);
            let mail = s["bag"].as_array().unwrap().iter().filter(|j| int(&j["to"]) == to as i64).map(|j| j["pay"].as_f64().unwrap() + 15.0).sum::<f64>();
            // (And what could be carried on from there)
            let next = self.roads(&s, to).into_iter().map(|(on, more)| {
                let (then, _) = self.worth(&{ let mut empty = s.clone(); empty["load"] = json!([]); empty["tags"] = json!([]); empty }, to, on);
                then.min(150.0) / more
            }).fold(0.0, f64::max);
            // (Somewhere not seen for long is worth a look)
            let news = (s["day"].as_f64().unwrap() - s["seen"][to].as_object().and_then(|p| p.values().next()).map_or(-9.0, |p| p[1].as_f64().unwrap())).min(12.0) * 0.8;
            let asked = if toward.is_some_and(|(next, _)| next == to) { 70.0 } else { 0.0 };
            let score = (gain + mail + asked) / days + next * 0.5 + news;
            if score > best.0 {
                best = (score, to, buy);
            }
        }
        let (_, to, buy) = best;
        if let Some(first) = buy.first().cloned() {
            self.haggle(&first);
        }
        // (What was asked for goes on first)
        if let Some((good, from, _)) = &errand && *from == here {
            let have = s["load"].as_array().unwrap().iter().filter(|p| p["g"] == *good).count();
            for _ in have..4 {
                self.pack(good);
            }
        }
        for good in buy {
            self.pack(&good);
        }
        self.improve();
        self.travel(to);
    }
    /// Buys a part for the cart when there's plenty left after.
    fn improve(&mut self) {
        let s = self.state();
        if s["coins"].as_f64().unwrap() < 260.0 {
            return;
        }
        for k in [0, 2, 4] {
            if int(&s["parts"][k]) == 0 {
                self.press("parts");
                self.press(&format!("part{k}"));
                self.press("shut");
                return;
            }
        }
    }
    /// Plays one land to its end. Gives the days it took.
    fn finish(&mut self, most: usize) -> Option<f64> {
        for _ in 0..most {
            self.visit();
            if self.state()["sheet"] == "won" {
                self.listen();
                return self.state()["day"].as_f64();
            }
        }
        None
    }
}

/// Opens a land as the one before it was just finished.
fn at_land(land: i64) -> Trader {
    let mut t = Trader::new(Way::Thoughtful, 1);
    t.listen();
    if land > 1 {
        t.game.act(&json!(["set", { "land": land - 1, "reached": land, "sheet": "won" }])).unwrap();
        t.press("on");
        t.listen();
        assert_eq!(int(&t.state()["land"]), land);
    }
    t
}
fn sum(all: &Value, of: &str) -> i64 {
    all.as_array().unwrap().iter().map(|p| int(&p[of])).sum()
}

#[test]
fn the_four_lands_can_be_finished_and_nothing_is_always_best() {
    let mut t = Trader::new(Way::Thoughtful, 1);
    for land in 1..=4 {
        let days = t.finish(40);
        assert!(days.is_some(), "land {land} took more than 40 trips: {}", t.state()["goals"]);
        assert!(int(&t.state()["stars"][land - 1]) >= 2, "good trading earns 2 stars or more in land {land}");
        t.press("on");
    }
    let whole: i64 = t.goods.values().sum();
    assert!(t.goods.len() >= 12, "only {:?} were worth trading", t.goods.keys());
    for (good, earned) in &t.goods {
        assert!(earned * 4 < whole, "{good} earned {earned} of {whole}");
    }
    for (road, earned) in &t.routes {
        assert!(earned * 2 < whole, "road {road:?} earned {earned} of {whole}");
    }
}

#[test]
fn made_lands_can_be_finished() {
    for land in [5, 11, 23] {
        let mut t = at_land(land);
        // (As much as somebody has who came this far)
        t.game.act(&json!(["set", { "coins": 200 }])).unwrap();
        assert!(t.finish(45).is_some(), "land {land}: {} of {}", t.state()["goals"], t.state()["l"]["goals"]);
    }
}

#[test]
fn every_made_land_has_a_way_to_its_goals() {
    let mut names = std::collections::HashSet::new();
    for land in 5..=40 {
        let t = at_land(land);
        let s = t.state();
        let towns = s["towns"].as_array().unwrap().len();
        names.insert(s["l"]["name"].as_str().unwrap().to_string());
        for to in 1..towns {
            assert!(t.way_to(&s, 0, to).is_some(), "land {land}: no open way to town {to}");
        }
        for goal in s["l"]["goals"].as_array().unwrap().iter().filter(|g| g["k"] == "bring") {
            assert!(s["towns"].as_array().unwrap().iter().any(|t| has(&t["makes"], goal["g"].as_str().unwrap())), "land {land}: nobody makes {goal}");
            assert!(has(&s["towns"][int(&goal["t"]) as usize]["wants"], goal["g"].as_str().unwrap()), "land {land}: nobody there buys {goal}");
        }
    }
    assert!(names.len() > 30, "the lands repeat");
}

#[test]
fn thought_pays_far_better_than_luck() {
    let mut good = Trader::new(Way::Thoughtful, 1);
    good.finish(20).expect("the first land is easy");
    let earned = int(&good.state()["gain"]) as f64 / f64::from(good.trips);
    for seed in 1..=2 {
        let mut poor = Trader::new(Way::Careless, seed);
        for _ in 0..14 {
            poor.visit();
        }
        let gain = int(&poor.state()["gain"]) as f64 / 14.0;
        assert!(earned > gain.max(1.0) * 2.5, "thought earns {earned:.0} a trip, luck {gain:.0}");
        assert!(poor.state()["load"].is_array(), "the cart is never lost");
    }
}

#[test]
fn standing_still_never_earns() {
    for land in [1, 4, 7] {
        let mut t = at_land(land);
        t.game.act(&json!(["set", { "coins": 400 }])).unwrap();
        for turn in 0..12 {
            let makes = { let s = t.state(); words(&s["towns"][0]["makes"]) };
            t.pack(&makes[turn % makes.len()]);
            t.press("board");
            t.press("rest");
            t.press("shut");
            let s = t.state();
            if let Some(p) = s["load"].as_array().unwrap().last() {
                t.carry(&format!("sq{} {}", int(&p["x"]) + int(&p["c"][0][0]), int(&p["y"]) + int(&p["c"][0][1])), &format!("make {}", p["g"].as_str().unwrap()));
            }
            let s = t.state();
            assert!(int(&s["coins"]) + sum(&s["load"], "paid") <= 400, "land {land} pays for waiting");
        }
    }
}

#[test]
fn an_empty_purse_fills_again() {
    for land in [1, 3] {
        let mut t = at_land(land);
        t.game.act(&json!(["set", { "coins": 0 }])).unwrap();
        assert!(t.finish(45).is_some(), "land {land} can't be finished from nothing: {}", t.state()["goals"]);
    }
}

#[test]
fn the_first_sale_comes_soon() {
    let mut t = Trader::new(Way::Thoughtful, 1);
    t.listen();
    assert!(t.pack("flour"));
    assert!(t.pack("flour"));
    t.travel(1);
    t.sell();
    assert!(int(&t.state()["sold_ever"]) > 0);
    assert!(t.time < 40.0, "the first sale took {:.0} seconds", t.time);
    let s = t.state();
    assert!(int(&s["coins"]) > 60, "and it paid: {}", s["coins"]);
}

/// Buys goods in Millbrook, each over a square, and goes to Crumbly over its rough road, slowly or not. Gives what's left.
fn over_rough_ground(goods: &[(&str, i64)], easy: bool) -> (Vec<String>, Vec<String>) {
    let mut t = Trader::new(Way::Careless, 1);
    t.listen();
    t.game.act(&json!(["set", { "coins": 400, "flags": { "songs": 4 } }])).unwrap();
    for (good, x) in goods {
        t.carry(&format!("make {good}"), &format!("sq{x} 0"));
    }
    let marks = words(&t.state()["marks"]);
    if easy {
        t.way = Way::Thoughtful;
    }
    t.travel(1);
    let left = t.state()["load"].as_array().unwrap().iter().map(|p| p["g"].as_str().unwrap().to_string()).collect();
    (marks, left)
}

#[test]
fn how_its_packed_decides_what_arrives() {
    let (marks, left) = over_rough_ground(&[("eggs", 1), ("flour", 1)], false);
    assert_eq!(marks, ["crush", ""], "flour on eggs");
    assert_eq!(left, ["flour"]);
    let (marks, left) = over_rough_ground(&[("flour", 1), ("eggs", 1), ("flour", 3)], false);
    assert_eq!(marks, ["", "", ""], "eggs on flour");
    assert_eq!(left.len(), 3);
    // All at the back, it wobbles: the top falls off, unless it goes slowly
    let pile = [("flour", 0), ("flour", 0), ("flour", 0)];
    let (marks, left) = over_rough_ground(&pile, false);
    assert_eq!(marks.iter().filter(|m| *m == "fall").count(), 1);
    assert_eq!(left.len(), 2, "only one thing falls");
    assert_eq!(over_rough_ground(&pile, true).1.len(), 3, "going slowly keeps it all");
}

#[test]
fn haggling_over_a_sale_ends_with_that_sale() {
    let mut t = Trader::new(Way::Thoughtful, 1);
    t.listen();
    assert!(t.pack("flour"));
    t.travel(1);
    t.press("want flour");
    t.press("haggle");
    t.press("shake");
    let before = t.state();
    assert_eq!(before["pick"]["from"], "cart");
    t.press("deal");
    assert!(int(&t.state()["coins"]) > int(&before["coins"]));
}

#[test]
fn every_town_can_be_chosen_in_the_notebook() {
    for land in [1, 2, 4, 9, 16] {
        let mut t = at_land(land);
        t.press("book");
        let towns = t.state()["towns"].as_array().unwrap().len();
        for town in 1..towns {
            // (Pressing the one that's chosen already sets off)
            if t.state()["look_at"] != json!(town) {
                t.press(&format!("town{town}"));
            }
            assert_eq!(t.state()["look_at"], json!(town), "land {land}: another name covers town {town}");
        }
    }
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-trader", || {
        Trader::new(Way::Thoughtful, 1).finish(40).unwrap();
    });
}

/// A drawing holds 3000 solid things at most, and a full cart, a rider, and what lies about need some of them.
#[test]
fn every_made_land_leaves_room_in_the_scene_for_a_full_cart() {
    let mut game = open("goo-trader", 0, 3).unwrap();
    for land in (12..=44).step_by(3) {
        game.act(&json!(["set", { "land": land - 1, "sheet": "won", "talk": [], "parts": [2, 1, 2, 2, 1] }])).unwrap();
        press_spot(&mut game, "on");
        for here in 0..game.state()["towns"].as_array().unwrap().len() {
            game.act(&json!(["set", { "here": here, "sheet": "goals", "talk": [] }])).unwrap();
            game.items(false).unwrap();
            let solids = game.scene().unwrap().solids.len();
            assert!(solids < 2700, "land {land}, town {here}: {solids} solid things");
        }
    }
}
