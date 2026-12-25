//! Goo Quest: a bot walks the whole story with the keys a player has, talks, finds, and fights every battle by looking at what
//! the foes are about to do. One that thinks wins, one that only hits falls, and one that's only ever kind wins too. No friend
//! and no skill is useless or always the best, and nobody can be shut in anywhere.

mod common;
use common::*;
use fabric_engine_web::{Item, Kind, Player, Random};
use serde_json::{Value, json};
use std::cmp::Reverse;
use std::collections::{BTreeMap, BinaryHeap, HashMap, VecDeque};

/// The way through each place with a trick, as [column, row] to go to, and what to do from there.
const WAYS: &str = r#"[
        [[10,18],[10,17],[10,16],[11,16],[12,16],[13,16],[14,16],[15,16],[14,16],[15,16],[16,16],[16,15],[16,14],
        [17,14],[16,14],[15,14],[14,14],[13,14],[12,14],[12,13],[12,12],[11,12],[10,12],[10,11],[10,10],[9,10],[8,10],
        [7,10],[6,10],[5,10],[4,10],[4,11],[4,10],[4,9],[4,8],[5,8],[6,8],[7,8],[8,8],[9,8],[10,8],[10,7]],
        [[9,17,"push",1,0],[10,17,"push",1,0],[12,18,"push",0,-1],[13,16,"push",-1,0],[11,17,"push",0,-1],
        [11,16,"push",0,-1],[10,12,"push",0,1],[8,13,"push",1,0],[10,14,"push",0,-1],[11,12,"push",-1,0],
        [9,13,"push",0,-1],[9,12,"push",0,-1],[10,7]],
        [[10,19,"step",0,-1],[10,18,"step",1,0],[12,18,"step",0,-1],[12,17,"step",-1,0],[11,17,"step",0,-1],
        [11,12,"step",-1,0],[5,12,"step",0,-1],[5,8,"step",-1,0],[3,8,"step",0,1],[3,11,"step",1,0],
        [6,11,"step",0,-1],[6,9,"step",1,0],[9,9,"step",0,-1],[9,8,"step",1,0],[10,8,"step",0,-1]],
        [[8,10,"use",8,9],[9,16,"use",8,16],[12,18,"use",12,17],[16,18,"use",16,17],[10,7]],
        [[10,15,"step",0,-1],[4,15,"step",0,-1],[16,15,"step",0,-1],[14,9,"step",0,-1],[10,7]],
        [[12,14,"use",12,13],[6,16,"use",6,15],[10,18,"use",10,17],[3,12,"use",3,11],[6,16,"use",6,15],
        [7,10,"use",7,9],[10,7]]
    ]"#;
const FRIENDS: [&str; 7] = ["you", "crumb", "paprika", "eddy", "dilly", "fandango", "um"];

type Square = (i64, i64);

fn n(value: &Value) -> i64 {
    f(value) as i64
}
fn f(value: &Value) -> f64 {
    value.as_f64().unwrap_or(0.0)
}
fn text(value: &Value) -> &str {
    value.as_str().unwrap_or("")
}
fn content(part: &str) -> Value {
    let data: Value = serde_json::from_str(&read("goo-quest", "game.json")).unwrap();
    data["content"][part].clone()
}

#[derive(Clone, Copy, PartialEq, Debug)]
enum Mind {
    /// Tries what each goo can do, and does what looks the best with the foes' next deeds counted in.
    Thinks,
    /// The same, but it only ever cheers foes up, and never hits one but to paint it.
    Kind,
    /// Uses whatever comes to hand on whomever comes to hand.
    Careless,
    /// Looks at what one goo after another can do, and often sees something in it that isn't there.
    Ordinary,
}

struct Quest {
    game: Player,
    mind: Mind,
    random: Random,
    /// How often each skill was the best thing to do.
    used: BTreeMap<String, usize>,
    /// Each battle's name, how many turns it took, and whether it was won.
    fights: Vec<(String, i64, bool)>,
    seconds: f64,
    /// The part of everybody's hearts that the last battle left.
    left: f64,
    /// How many foes it won over.
    friends_made: usize,
    /// Its goos go in the order they stand in, which is quicker to think about.
    in_order: bool,
}

impl Quest {
    fn new(seed: u64, mind: Mind) -> Self {
        let mut quest = Self { game: open("goo-quest", 0, seed).unwrap(), mind, random: Random::new(seed), used: BTreeMap::new(), fights: Vec::new(), seconds: 0.0, left: 0.0, friends_made: 0, in_order: false };
        quest.set(json!({ "instant": true }));
        quest.hush();
        quest
    }
    fn state(&self) -> Value {
        self.game.state()
    }
    fn set(&mut self, parts: Value) {
        self.game.act(&json!(["set", parts])).unwrap();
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
    /// A bit of time, with whatever's said skipped, and any battle that begins fought.
    fn frame(&mut self) {
        self.game.frame(0.05).unwrap();
        self.seconds += 0.05;
        self.hush();
    }

    /* ---- Walking ---- */

    fn at(state: &Value) -> Square {
        (f(&state["x"]).floor() as i64, f(&state["z"]).floor() as i64)
    }
    fn letter(state: &Value, (x, z): Square) -> &str {
        if x < 0 || z < 0 { "#" } else { state["rows"][z as usize][x as usize].as_str().unwrap_or("#") }
    }
    fn is_open(state: &Value, at: Square) -> bool {
        let flip = state["flip"] == true;
        match Self::letter(state, at) {
            "." | "," | "=" | "f" | "*" | "i" | "p" | "'" | ";" | "D" => true,
            "A" => flip,
            "V" => !flip,
            _ => false,
        }
    }
    /// The easiest way over open squares, which keeps well away from foes. Slippery squares, stones that swap hedges, and doors
    /// are only stepped on when that's where it goes.
    fn way(state: &Value, to: Square) -> Option<Vec<Square>> {
        let from = Self::at(state);
        let posts: Vec<_> = state["posts"].as_array().unwrap().iter().map(|p| (f(&p["hx"]), f(&p["hz"]))).collect();
        let cost = |(x, z): Square| -> i64 {
            1 + posts.iter().map(|p| (p.0 - x as f64 - 0.5).hypot(p.1 - z as f64 - 0.5)).map(|far| if far < 2.0 { 60 } else if far < 3.4 { 12 } else { 0 }).sum::<i64>()
        };
        let mut best = HashMap::from([(from, (0, from))]);
        let mut line = BinaryHeap::from([(Reverse(0), from)]);
        while let Some((Reverse(so_far), at)) = line.pop() {
            if at == to {
                let mut way = vec![to];
                while way[way.len() - 1] != from {
                    way.push(best[&way[way.len() - 1]].1);
                }
                way.reverse();
                return Some(way);
            }
            for d in [(0, 1), (1, 0), (0, -1), (-1, 0)] {
                let next = (at.0 + d.0, at.1 + d.1);
                if !Self::is_open(state, next) || (next != to && ["p", "'", "D"].contains(&Self::letter(state, next))) {
                    continue;
                }
                let far = so_far + cost(next);
                if best.get(&next).is_none_or(|b| far < b.0) {
                    best.insert(next, (far, at));
                    line.push((Reverse(far), next));
                }
            }
        }
        None
    }
    fn steer(&mut self, dx: f64, dz: f64) {
        for (key, down) in [("ArrowLeft", dx < -0.06), ("ArrowRight", dx > 0.06), ("ArrowUp", dz < -0.06), ("ArrowDown", dz > 0.06)] {
            if down {
                self.game.key(key).unwrap();
            } else {
                self.game.key_up(key);
            }
        }
    }
    fn stop(&mut self) {
        self.steer(0.0, 0.0);
    }
    /// Walks to a square, and fights whoever catches it on the way. False when there's no way there.
    fn walk(&mut self, to: Square) -> bool {
        for _ in 0..4000 {
            let state = self.state();
            if state["mode"] == "battle" {
                self.stop();
                self.fight_until_won();
                continue;
            }
            assert_eq!(state["mode"], "walk");
            if !state["slide"].is_null() {
                self.stop();
                self.frame();
                continue;
            }
            let (x, z) = (f(&state["x"]), f(&state["z"]));
            if Self::at(&state) == to && (x - to.0 as f64 - 0.5).abs() < 0.16 && (z - to.1 as f64 - 0.5).abs() < 0.16 {
                self.stop();
                return true;
            }
            let Some(way) = Self::way(&state, to) else {
                self.stop();
                return false;
            };
            let next = way.get(1).copied().unwrap_or(to);
            // (Onto the line between the two squares first, so no corner is caught on)
            let (dx, dz) = (next.0 as f64 + 0.5 - x, next.1 as f64 + 0.5 - z);
            let across = next.0 != Self::at(&state).0;
            if across && dz.abs() > 0.2 { self.steer(0.0, dz) } else if !across && dx.abs() > 0.2 { self.steer(dx, 0.0) } else { self.steer(dx, dz) }
            self.frame();
            if dx.hypot(dz) > 0.6 && dx.abs().min(dz.abs()) < 0.2 && way.len() > 2 {
                self.frame();
            }
        }
        let state = self.state();
        panic!("still walking to {to:?} in land {} after 200 seconds, from {}, {} on {:?}", state["land"], state["x"], state["z"], Self::letter(&state, Self::at(&state)));
    }
    /// Stands beside a square with something on it.
    fn go_beside(&mut self, (x, z): Square) -> bool {
        let state = self.state();
        let sides = [(0, 1), (1, 0), (-1, 0), (0, -1)].map(|d| (x + d.0, z + d.1));
        let nearest = sides.iter().filter_map(|&side| Self::way(&state, side).map(|w| (w.len(), side))).min();
        nearest.is_some_and(|side| self.walk(side.1))
    }
    fn find(&self, letter: &str) -> Vec<Square> {
        let state = self.state();
        (0..55).flat_map(|z| (0..21).map(move |x| (x, z))).filter(|&at| Self::letter(&state, at) == letter).collect()
    }
    fn folk(&self, letter: &str) -> Option<Square> {
        self.state()["folk"].as_array().unwrap().iter().find(|p| p["l"] == letter).map(Self::at)
    }
    /// Goes up to something and presses its button.
    fn use_at(&mut self, place: Square) {
        assert!(self.go_beside(place), "no way to {place:?} from {:?} in land {}", Self::at(&self.state()), self.state()["land"]);
        let (x, z) = Self::at(&self.state());
        self.steer((place.0 - x) as f64, (place.1 - z) as f64);
        self.frame();
        self.stop();
        self.frame();
        if self.state()["mode"] == "battle" {
            // (Caught on the last step)
            self.fight_until_won();
            return self.use_at(place);
        }
        assert!(self.has("use"), "nothing to use at {place:?}, from {:?} in land {}", (x, z), self.state()["land"]);
        self.press("use");
        self.hush();
    }
    fn leave(&mut self) {
        for id in ["leave", "shut"] {
            if self.has(id) {
                self.press(id);
            }
        }
    }

    /// Does the rest of a place with a trick.
    fn trick(&mut self, land: usize) {
        let ways: Value = serde_json::from_str(WAYS).unwrap();
        // The gate opens for whoever comes with a friend
        assert!(self.walk((10, 21)), "land {land}: no way to the gate");
        for _ in 0..40 {
            self.steer(0.0, -1.0);
            self.frame();
        }
        self.stop();
        for step in ways[land].as_array().unwrap() {
            let to = (n(&step[0]), n(&step[1]));
            let (a, b) = (n(&step[3]), n(&step[4]));
            // (Not to its middle when it stands there already, as a slippery square would send it off again)
            assert!((step.as_array().unwrap().len() > 2 && step[2] != "use" && Self::at(&self.state()) == to) || self.walk(to), "land {land}, {step}: no way there from {:?}", Self::at(&self.state()));
            match text(&step[2]) {
                "use" => {
                    self.steer((a - to.0) as f64, (b - to.1) as f64);
                    self.frame();
                    self.stop();
                    self.frame();
                    self.press("use");
                }
                "push" | "step" => {
                    let before = self.state();
                    let moved = (0..80).any(|_| {
                        self.steer(a as f64, b as f64);
                        self.frame();
                        let now = self.state();
                        if step[2] == "push" { now["rows"] != before["rows"] } else { Self::at(&now) != to && now["slide"].is_null() }
                    });
                    self.stop();
                    assert!(moved, "land {land}, {step}: nothing moved");
                }
                _ => {}
            }
        }
    }

    /// A whole land, from its town to its color coming home. `all` finds everything there is on the way.
    fn land(&mut self, land: usize, all: bool) {
        self.use_at(self.folk("a").unwrap());
        self.rest();
        self.use_at(self.folk("b").unwrap());
        self.fight_until_won();
        assert_eq!(self.state()["step"][land], 2, "the friend of land {land} joined");
        if all {
            for letter in ["C", "*", "i"] {
                // (Those past the gate wait)
                for at in self.find(letter).into_iter().filter(|at| at.1 > 20) {
                    let came = if letter == "C" { self.go_beside(at) } else { self.walk(at) };
                    assert!(came, "land {land}: no way to the {letter} at {at:?}");
                    self.frame();
                }
            }
            self.use_at(self.folk("u").unwrap());
            self.use_at(self.folk("d").unwrap());
            assert!(self.state()["took"].as_array().unwrap().contains(&json!(format!("{land} d"))), "what was lost came back in land {land}");
        }
        self.trick(land);
        self.rest();
        self.choose();
        let boss = self.folk("B").unwrap();
        self.use_at(boss);
        self.fight_until_won();
        for _ in 0..400 {
            self.frame();
            if self.state()["mode"] == "card" {
                break;
            }
        }
        assert_eq!(self.state()["healed"][land], true, "the color of land {land} is home");
    }
    /// Rests at the campfire closest by.
    fn rest(&mut self) {
        let state = self.state();
        let fire = self.find("F").into_iter().filter_map(|at| [(0, 1), (1, 0), (-1, 0), (0, -1)].iter().filter_map(|d| Self::way(&state, (at.0 + d.0, at.1 + d.1))).map(|w| w.len()).min().map(|far| (far, at))).min().unwrap().1;
        self.use_at(fire);
        self.leave();
    }
    /// Takes four friends along, with two skills each, and something to wear.
    fn choose(&mut self) {
        let state = self.state();
        let charms = state["charms"].as_array().unwrap();
        let wear: serde_json::Map<_, _> = FRIENDS.iter().filter(|k| !state["wear"][**k].is_null()).enumerate().map(|(i, k)| (k.to_string(), charms.get(i).cloned().unwrap_or(json!("")))).collect();
        self.set(json!({ "wear": wear }));
    }

    /* ---- Battles ---- */

    /// How good things are for the goos.
    fn worth(b: &Value, turn: i64, mind: Mind) -> f64 {
        let phase = text(&b["phase"]);
        if phase == "lost" {
            return -1000.0;
        }
        let mut worth = if phase == "won" { 500.0 } else { 0.0 };
        let same_turn = n(&b["turn"]) == turn && phase == "you";
        for (i, c) in b["crew"].as_array().unwrap().iter().enumerate() {
            let hp = f(&c["hp"]);
            let left = hp - f(&b["losses"][i]).min(hp) * if phase == "won" { 0.0 } else if same_turn { 1.0 } else { 0.4 };
            worth += left + if left <= 0.0 { -14.0 } else { f(&c["charge"]) * 0.7 + if c["done"] == false { f(&c["warm"]) } else { 0.0 } + 6.0 * (left / f(&c["most"])).min(0.5) };
        }
        worth += f(&b["drops"]) * 0.7;
        for foe in b["foes"].as_array().unwrap().iter().filter(|x| x["gone"] == "") {
            let hp = f(&foe["hp"]) + f(&foe["shell"]) * 0.4;
            let glum = f(&foe["glum"]);
            // (The King has a second go in him)
            worth -= if foe["k"] == "king" { 120.0 } else { 0.0 };
            // (Whichever way it's closer to leaving by counts the most)
            worth -= 9.0 + if mind == Mind::Kind { glum * 2.0 } else { hp.min(glum) * 1.25 + hp.max(glum) * 0.25 };
            worth += f(&foe["late"]) * 0.9 + if foe["paint"] == "" { 0.0 } else { 0.8 };
        }
        worth
    }

    /// Plays the battle that's on to its end, and says whether it was won.
    fn fight(&mut self) -> bool {
        let start = self.state();
        assert_eq!(start["mode"], "battle", "land {}", start["land"]);
        let name = format!("{} {}", start["land"], if start["b"]["tower"] == true { "tower" } else { text(&start["last_fight"]) });
        // (The land isn't needed for it, and without it each look at how things are is far quicker)
        self.set(json!({ "rows": [], "told": [] }));
        let ids: BTreeMap<String, Vec<String>> = start["set"].as_object().unwrap().iter().map(|(k, v)| (k.clone(), ["hit".to_string(), "cheer".to_string()].into_iter().chain(v.as_array().unwrap().iter().map(|s| text(s).to_string())).collect())).collect();
        loop {
            let state = self.state();
            let b = &state["b"];
            if b["phase"] != "you" {
                break;
            }
            let turn = n(&b["turn"]);
            assert!(turn < 30, "{name}: a battle that never ends");
            if self.mind == Mind::Careless { self.careless(b) } else { self.think(&state, turn, &ids) }
        }
        let state = self.state();
        let won = state["b"]["phase"] == "won";
        let sum = |part: &str| state["b"]["crew"].as_array().unwrap().iter().map(|c| f(&c[part])).sum::<f64>();
        self.friends_made = state["b"]["foes"].as_array().unwrap().iter().filter(|x| x["gone"] == "friend").count();
        self.left = sum("hp") / sum("most");
        self.fights.push((name, n(&state["b"]["turn"]), won));
        self.set(json!({ "rows": start["rows"], "told": start["told"] }));
        for _ in 0..40 {
            self.game.frame(0.05).unwrap();
            if self.has("on") {
                break;
            }
        }
        self.press("on");
        self.hush();
        won
    }
    fn careless(&mut self, b: &Value) {
        let up: Vec<_> = b["foes"].as_array().unwrap().iter().enumerate().filter(|(_, x)| x["gone"] == "").map(|(j, _)| j).collect();
        let at = format!("f{}", up[self.random.below(up.len())]);
        let skill = [0, 0, 1, 2, 3][self.random.below(5)];
        for s in [skill, 0] {
            self.press(&format!("s{s}"));
            let before = self.state()["b"].clone();
            if self.has(&at) {
                self.press(&at);
            }
            let after = &self.state()["b"];
            if after["turn"] != before["turn"] || after["phase"] != "you" || after["crew"] != before["crew"] {
                return;
            }
        }
        panic!("a plain hit on {at} did nothing: {b}");
    }
    fn think(&mut self, state: &Value, turn: i64, ids: &BTreeMap<String, Vec<String>>) {
        let b = &state["b"];
        let crew = b["crew"].as_array().unwrap();
        let up: Vec<_> = b["foes"].as_array().unwrap().iter().enumerate().filter(|(_, x)| x["gone"] == "").map(|(j, _)| j).collect();
        // (Where each of them is pressed doesn't change until the next one's done)
        let places: HashMap<String, (f32, f32)> = self.game.spots().iter().map(|s| (s.id.clone(), (s.x + s.w / 2.0, s.y + s.h / 2.0))).collect();
        let mut best: Option<(f64, Value, String)> = None;
        let mut wrong = (0..200).map(|_| self.random.below(900) as f64 / 100.0).collect::<Vec<_>>().into_iter();
        let mut look = |quest: &Self, now: &Value, what: &str| {
            let worth = Self::worth(&now["b"], turn, quest.mind) + if quest.mind == Mind::Ordinary { wrong.next().unwrap_or(0.0) } else { 0.0 };
            if best.as_ref().is_none_or(|x| worth > x.0) {
                best = Some((worth, json!({ "b": now["b"], "book": now["book"], "mode": now["mode"] }), what.to_string()));
            }
        };
        for (i, c) in crew.iter().enumerate().filter(|(_, c)| c["done"] == false).take(if self.in_order || self.mind == Mind::Ordinary { 1 } else { 4 }) {
            for (s, id) in ids[text(&c["k"])].iter().enumerate() {
                let mut picked = b.clone();
                picked["pick"] = json!(i);
                picked["skill"] = json!(s);
                let mut last = Value::Null;
                let goos = if s > 1 { crew.len() } else { 0 };
                for at in up.iter().map(|j| format!("f{j}")).chain((0..goos).map(|g| format!("g{g}"))) {
                    self.set(json!({ "b": picked, "mode": "battle", "book": state["book"] }));
                    let Some(&(x, y)) = places.get(&at) else { continue };
                    press(&mut self.game, x, y);
                    let state = self.state();
                    let now = &state["b"];
                    // (Nothing happened, or the same as with the one before)
                    if (now["crew"][i]["done"] == false && now["turn"] == b["turn"] && now["phase"] == "you") || *now == last {
                        continue;
                    }
                    last = now.clone();
                    look(self, &state, id);
                }
            }
        }
        for how in ["splat", "hug"].into_iter().filter(|_| n(&b["drops"]) >= 6) {
            self.set(json!({ "b": b, "mode": "battle", "book": state["book"] }));
            if self.has("together") {
                self.press("together");
                self.press(how);
                look(self, &self.state(), how);
            }
        }
        let (_, state, what) = best.expect("there's always something to do");
        *self.used.entry(what).or_default() += 1;
        self.set(state);
    }
    /// Tries again when it's lost, easier each time after the second.
    fn fight_until_won(&mut self) {
        for go in 0.. {
            if self.fight() {
                return;
            }
            assert!(go < 6, "a battle nobody can win: {:?}", self.fights.last());
            self.press(if go < 2 { "again" } else { "easy" });
            self.hush();
        }
    }

    /// Off to a land by the backpack.
    fn go(&mut self, land: usize) {
        self.set(json!({ "mode": "menu", "tab": "places", "reached": 5, "b": null }));
        self.press(&format!("go {land}"));
        self.hush();
    }
    /// Straight to one of a land's battles.
    fn meet(&mut self, land: usize, id: &str) {
        self.go(land);
        let state = self.state();
        self.set(json!({ "still": 0, "posts": [{ "id": id, "x": state["x"], "z": state["z"], "hx": state["x"], "hz": state["z"], "seen": true, "tired": 0, "turn": 0 }] }));
        self.frame();
        assert_eq!(self.state()["mode"], "battle", "land {land}, {id}");
    }
    /// Fights one of a land's battles, and says whether it was won, and in how many turns.
    fn try_battle(&mut self, land: usize, id: &str) -> (bool, i64) {
        self.meet(land, id);
        let won = self.fight();
        (won, self.fights[self.fights.len() - 1].1)
    }
}

/// The rules of a place with a trick, by themselves, so that every way things can be there is looked at. It's checked against
/// the game itself, step by step.
struct Trick {
    rows: Vec<Vec<char>>,
    /// Mirrors, or lamps.
    things: Vec<Square>,
    doors: Vec<[i64; 4]>,
}
/// Where somebody is, what's turned (hedges, mirrors, or lit lamps, one bit each), whether they carry a light, and whether the
/// crystal's gate is open.
type Stand = (Square, u32, bool, bool);
#[derive(Clone, Copy, PartialEq, Debug)]
enum Do {
    Go(Square),
    Use(usize),
}
const START: Square = (10, 20);
const END: Square = (10, 7);

impl Trick {
    fn new(land: usize) -> Self {
        let map = content(&format!("map{land}"));
        let rows: Vec<Vec<char>> = map["rows"].as_array().unwrap().iter().map(|r| text(r).chars().collect()).collect();
        let things = (7..20).flat_map(|z| (0..21).map(move |x| (x, z))).filter(|&(x, z): &Square| "/\\lL".contains(rows[z as usize][x as usize])).collect();
        let doors = map["doors"].as_array().into_iter().flatten().map(|d| [0, 1, 2, 3].map(|i| n(&d[i]))).collect();
        Self { rows, things, doors }
    }
    fn first(&self) -> Stand {
        let lit = self.things.iter().enumerate().filter(|(_, t)| self.rows[t.1 as usize][t.0 as usize] == 'L').map(|(i, _)| 1 << i).sum();
        (START, lit, false, false)
    }
    fn letter(&self, (x, z): Square, how: &Stand) -> char {
        match self.rows[z as usize][x as usize] {
            ':' | ';' => {
                let near = self.things.iter().enumerate().any(|(i, t)| how.1 >> i & 1 == 1 && (t.0 - x).pow(2) + (t.1 - z).pow(2) <= 13);
                if near { ';' } else { ':' }
            }
            'g' if how.3 => '.',
            'G' => '.',
            c => c,
        }
    }
    fn open(&self, at: Square, how: &Stand) -> bool {
        (END.1..=START.1).contains(&at.1) && match self.letter(at, how) {
            '.' | 'p' | '\'' | ';' | 'D' | '*' | ',' | 'f' => true,
            'A' => how.1 & 1 == 1,
            'V' => how.1 & 1 == 0,
            _ => false,
        }
    }
    /// Whether the light comes to the crystal.
    fn shines(&self, turned: u32) -> bool {
        let Some(mut at) = (7..20).flat_map(|z| (0..21).map(move |x| (x, z))).find(|&(x, z): &Square| self.rows[z as usize][x as usize] == 's') else { return false };
        let mut d = (1, 0);
        for _ in 0..90 {
            at = (at.0 + d.0, at.1 + d.1);
            let c = self.rows[at.1 as usize][at.0 as usize];
            if let Some(i) = self.things.iter().position(|&t| t == at) {
                let slash = (c == '/') != (turned >> i & 1 == 1);
                d = if slash { (-d.1, -d.0) } else { (d.1, d.0) };
            } else if !matches!(c, '.' | '*') {
                return c == 'x';
            }
        }
        false
    }
    fn ways(&self, how: &Stand) -> Vec<(Do, Stand)> {
        let mut all = Vec::new();
        let (at, turned, hand, gate) = *how;
        for d in [(0, -1), (1, 0), (-1, 0), (0, 1)] {
            let next = (at.0 + d.0, at.1 + d.1);
            if self.open(next, how) {
                let mut to = next;
                while self.letter(to, how) == '\'' && self.open((to.0 + d.0, to.1 + d.1), how) {
                    to = (to.0 + d.0, to.1 + d.1);
                }
                if let Some(door) = self.doors.iter().find(|door| (door[0], door[1]) == to) {
                    to = (door[2], door[3] + 1);
                } else if let Some(door) = self.doors.iter().find(|door| (door[2], door[3]) == to) {
                    to = (door[0], door[1] + 1);
                }
                let turned = if self.letter(to, how) == 'p' { turned ^ 1 } else { turned };
                all.push((Do::Go(next), (to, turned, hand, gate)));
            }
            if let Some(i) = self.things.iter().position(|&t| t == next) {
                if "/\\".contains(self.rows[next.1 as usize][next.0 as usize]) {
                    let turned = turned ^ 1 << i;
                    all.push((Do::Use(i), (at, turned, hand, gate || self.shines(turned))));
                } else if (turned >> i & 1 == 1) != hand {
                    all.push((Do::Use(i), (at, turned ^ 1 << i, !hand, gate)));
                }
            }
        }
        all
    }
    /// The shortest way out from how things are.
    fn solve(&self, from: Stand) -> Option<Vec<Do>> {
        let mut came: HashMap<Stand, (Stand, Do)> = HashMap::new();
        let mut line = VecDeque::from([from]);
        while let Some(how) = line.pop_front() {
            if how.0 == END {
                let mut way = Vec::new();
                let mut at = how;
                while at != from {
                    let (before, what) = came[&at];
                    way.push(what);
                    at = before;
                }
                way.reverse();
                return Some(way);
            }
            for (what, next) in self.ways(&how) {
                if next != from && !came.contains_key(&next) {
                    came.insert(next, (how, what));
                    line.push_back(next);
                }
            }
        }
        None
    }
}

impl Quest {
    /// How things are in the game's own place with a trick, as the model says it.
    fn stand(&self, trick: &Trick) -> Stand {
        let state = self.state();
        let mut turned = u32::from(state["flip"] == true);
        for (i, &at) in trick.things.iter().enumerate() {
            let first = trick.rows[at.1 as usize][at.0 as usize].to_string();
            let now = Self::letter(&state, at);
            if now == "L" || ("/\\".contains(&first) && now != first) {
                turned |= 1 << i;
            }
        }
        let gate = trick.rows[7].contains(&'g') && (0..21).all(|x| Self::letter(&state, (x, 7)) != "g");
        (Self::at(&state), turned, state["hand"] == true, gate)
    }
    /// Does one thing in the game, and says when what comes of it isn't what the model says.
    fn act(&mut self, trick: &Trick, what: Do, land: usize) {
        let before = self.stand(trick);
        let at = before.0;
        let expected = trick.ways(&before).into_iter().find(|w| w.0 == what).unwrap().1;
        match what {
            Do::Go(to) => {
                let (dx, dz) = ((to.0 - at.0) as f64, (to.1 - at.1) as f64);
                for _ in 0..120 {
                    let state = self.state();
                    let now = Self::at(&state);
                    if state["slide"].is_null() && now != at {
                        break;
                    }
                    // (To the middle of its square first, so it goes straight)
                    let off = if dx == 0.0 { (at.0 as f64 + 0.5 - f(&state["x"]), 0.0) } else { (0.0, at.1 as f64 + 0.5 - f(&state["z"])) };
                    if now == at && f64::hypot(off.0, off.1) > 0.15 { self.steer(off.0, off.1) } else { self.steer(dx, dz) }
                    self.frame();
                }
                self.stop();
                self.frame();
            }
            Do::Use(i) => {
                let to = trick.things[i];
                self.steer((to.0 - at.0) as f64, (to.1 - at.1) as f64);
                self.frame();
                self.stop();
                self.frame();
                self.press("use");
                self.frame();
            }
        }
        assert_eq!(self.stand(trick), expected, "land {land}: {what:?} from {before:?}");
    }
    /// Stands at the foot of a land's place with a trick, with its gate open and its foes away.
    fn at_trick(land: usize, seed: u64) -> Self {
        let mut quest = Self::new(seed, Mind::Careless);
        quest.set(ready(land, true));
        quest.go(land);
        let mut rows = quest.state()["rows"].clone();
        rows[20][10] = json!(".");
        let step = (0..6).map(|i| if i < land { 4 } else if i == land { 2 } else { 0 }).collect::<Vec<_>>();
        quest.set(json!({ "rows": rows, "step": step, "posts": [], "x": 10.5, "z": 20.5, "still": 0 }));
        quest.frame();
        quest.hush();
        quest
    }
}

/// Wanders about in the game, then finishes the trick from wherever that left things. Every step is checked against the model.
fn wander_and_finish(land: usize, seed: u64, steps: usize) {
    let trick = Trick::new(land);
    let mut quest = Quest::at_trick(land, seed);
    assert_eq!(quest.stand(&trick), trick.first(), "land {land}");
    for _ in 0..steps {
        let ways: Vec<_> = trick.ways(&quest.stand(&trick)).into_iter().filter(|w| w.1.0 != END).collect();
        // (Things to turn or carry are few, so they're picked more often than their share)
        let uses: Vec<_> = ways.iter().filter(|w| matches!(w.0, Do::Use(_))).collect();
        let what = if !uses.is_empty() && quest.random.below(2) == 0 { uses[quest.random.below(uses.len())].0 } else { ways[quest.random.below(ways.len())].0 };
        quest.act(&trick, what, land);
    }
    let from = quest.stand(&trick);
    for what in trick.solve(from).unwrap_or_else(|| panic!("land {land}: shut in at {from:?}")) {
        quest.act(&trick, what, land);
    }
    assert_eq!(quest.stand(&trick).0, END, "land {land}");
}

/// From every way things can come to be in the hedges, the bay, the mirrors, the doors, and the lamps, there's a way out. (The
/// boulders have a button that puts them back.)
#[test]
fn no_place_can_be_spoiled() {
    for land in [0, 2, 3, 4, 5] {
        let trick = Trick::new(land);
        let mut all = vec![trick.first()];
        let mut known = HashMap::from([(trick.first(), 0)]);
        let mut back: Vec<Vec<usize>> = vec![Vec::new()];
        let mut i = 0;
        while i < all.len() {
            for (_, next) in trick.ways(&all[i]) {
                let j = *known.entry(next).or_insert_with(|| {
                    all.push(next);
                    back.push(Vec::new());
                    all.len() - 1
                });
                back[j].push(i);
            }
            i += 1;
        }
        // Back from every way out, to all that lead there
        let mut good = vec![false; all.len()];
        let mut line: Vec<usize> = (0..all.len()).filter(|&i| all[i].0 == END).collect();
        assert!(!line.is_empty(), "land {land} has no way out");
        while let Some(i) = line.pop() {
            if !std::mem::replace(&mut good[i], true) {
                line.extend(&back[i]);
            }
        }
        let bad: Vec<_> = (0..all.len()).filter(|&i| !good[i]).map(|i| all[i]).collect();
        println!("land {land}: {} ways things can be, {} with no way out", all.len(), bad.len());
        assert!(bad.is_empty(), "land {land}: {} of {} have no way out, such as {:?}", bad.len(), all.len(), &bad[..bad.len().min(4)]);
    }
}

#[test]
fn a_trick_can_be_finished_after_wandering() {
    for land in [0, 2, 3, 4, 5] {
        wander_and_finish(land, 1, 30);
    }
}

#[test]
#[ignore = "It takes minutes"]
fn a_trick_can_be_finished_after_any_wandering() {
    for land in [0, 2, 3, 4, 5] {
        for seed in 0..150 {
            wander_and_finish(land, seed, 20 + seed as usize);
        }
        println!("land {land}: 150 wanders finished");
    }
}

/// Does the same for each land, side by side.
fn each_land<T: Send>(what: impl Fn(usize) -> T + Sync) -> Vec<T> {
    std::thread::scope(|scope| {
        let all: Vec<_> = (0..6).map(|land| scope.spawn({ let what = &what; move || what(land) })).collect();
        all.into_iter().map(|one| one.join().unwrap()).collect()
    })
}

/// How things are in a land with nothing but what the story gives, before its friend joins or after.
fn ready(land: usize, joined: bool) -> Value {
    let friends = &FRIENDS[..=land + usize::from(joined)];
    let mut state = json!({
        "reached": land, "mode": "walk", "talk": [], "jelly": 0, "charms": [], "ease": {}, "b": null,
        "healed": (0..6).map(|i| i < land).collect::<Vec<_>>(), "step": (0..6).map(|i| if i < land { 4 } else { 0 }).collect::<Vec<_>>(),
        "friends": friends, "crew": friends[friends.len().saturating_sub(4).min(1)..].iter().take(4).collect::<Vec<_>>(), "knows": {}, "set": {}, "wear": {}
    });
    for k in friends {
        let skills = content(&format!("goo {k}"))["skills"].as_array().unwrap().clone();
        state["knows"][*k] = json!(skills);
        state["set"][*k] = json!([skills[0], skills[1]]);
        state["wear"][*k] = json!("");
    }
    state
}

/// Each chapter from its town to its color coming home, begun with what the one before leaves at the least.
#[test]
fn every_chapter_can_be_finished_with_the_keys() {
    each_land(|land| {
        let mut quest = Quest::new(3, Mind::Thinks);
        quest.in_order = true;
        quest.set(ready(land, false));
        quest.go(land);
        quest.land(land, true);
        let state = quest.state();
        assert_eq!(state["healed"][land], true, "land {land}");
        if land < 5 {
            quest.press("next");
            quest.hush();
            assert_eq!(quest.state()["land"], land + 1);
        }
    });
}

/// All six in a row, by one bot, saved and opened again after each.
#[test]
#[ignore = "It takes half a minute"]
fn the_whole_story_can_be_finished_with_the_keys() {
    let mut quest = Quest::new(3, Mind::Thinks);
    quest.in_order = true;
    for land in 0..6 {
        let from = quest.seconds;
        quest.land(land, true);
        let chests = quest.find("O").len();
        println!("land {land}: {:.0} s walked, {} battles so far, {chests} chests", quest.seconds - from, quest.fights.len());
        // Saved and opened again, it goes on from there
        let saved = quest.game.save();
        quest.game.restore(&saved).unwrap();
        quest.hush();
        if land < 5 {
            quest.press("next");
            quest.hush();
            assert_eq!(quest.state()["land"], land + 1);
        }
    }
    println!("{:?}\n{:?}", quest.fights, quest.used);
    let state = quest.state();
    assert_eq!(state["friends"].as_array().unwrap().len(), 7);
}

/// Whoever wanders about in a place with a trick, pressing whatever there is, can always still get through, if only by putting
/// it all back.
#[test]
fn nobody_can_be_shut_in() {
    each_land(|land| {
        let mut quest = Quest::new(5, Mind::Careless);
        quest.set(ready(land, true));
        quest.go(land);
        let step = (0..6).map(|i| if i < land { 4 } else if i == land { 2 } else { 0 }).collect::<Vec<_>>();
        quest.set(json!({ "step": step, "posts": [], "x": 10.5, "z": 21.5, "still": 0 }));
        for turn in 0..60 {
            let way = [(0.0, -1.0), (-1.0, 0.0), (1.0, 0.0), (0.0, 1.0)][quest.random.below(4)];
            for _ in 0..4 + quest.random.below(14) {
                quest.steer(way.0, way.1);
                quest.frame();
            }
            if quest.has("use") && quest.random.below(2) == 0 {
                quest.press("use");
                quest.hush();
                quest.leave();
            }
            // Wherever it is, at least one way can be gone
            let state = quest.state();
            if turn % 10 == 0 && state["slide"].is_null() {
                let at = (f(&state["x"]), f(&state["z"]));
                let free = [(0.0, -1.0), (-1.0, 0.0), (1.0, 0.0), (0.0, 1.0)].iter().any(|way| {
                    for _ in 0..6 {
                        quest.steer(way.0, way.1);
                        quest.frame();
                    }
                    let now = quest.state();
                    (f(&now["x"]) - at.0).hypot(f(&now["z"]) - at.1) > 0.3
                });
                assert!(free, "land {land}: stuck at {at:?}");
            }
        }
        quest.stop();
        for _ in 0..40 {
            quest.frame();
        }
        // The boulders are the one trick that can be spoiled, so a button puts them all back
        if land == 1 {
            quest.set(json!({ "x": 10.5, "z": 19.5, "slide": null }));
            quest.frame();
            quest.press("back");
            let state = quest.state();
            for (z, row) in Trick::new(land).rows.iter().enumerate().take(20).skip(7) {
                assert_eq!(state["rows"][z].as_array().unwrap().iter().map(text).collect::<String>(), row.iter().collect::<String>(), "row {z} of the boulders");
            }
        }
        assert_eq!(quest.state()["mode"], "walk");
    });
}

/// The numbers by a goo's hearts are what it really loses when the turn ends there.
#[test]
fn what_foes_will_do_is_told_truly() {
    let mut quest = Quest::new(11, Mind::Careless);
    let mut turns = 0;
    for land in 1..6 {
        for id in ["3", "4", "5", "B"] {
            quest.set(ready(land, true));
            quest.meet(land, id);
            for _ in 0..6 {
                let b = quest.state()["b"].clone();
                if b["phase"] != "you" {
                    break;
                }
                quest.careless(&b);
                let before = quest.state()["b"].clone();
                if before["phase"] != "you" {
                    break;
                }
                quest.press("end");
                let after = quest.state()["b"].clone();
                // (When the last goo standing is held, its next turn goes by too)
                if n(&after["turn"]) > n(&before["turn"]) + 1 || (after["phase"] == "lost" && after["turn"] != before["turn"]) {
                    break;
                }
                for (i, c) in before["crew"].as_array().unwrap().iter().enumerate() {
                    assert_eq!(n(&c["hp"]) - n(&after["crew"][i]["hp"]), n(&before["losses"][i]), "land {land}, {id}: {before}");
                }
                turns += 1;
            }
        }
    }
    assert!(turns > 50, "only {turns} turns were looked at");
}

/// A lost battle ends beside the last campfire with everything still there, and an easier try really is easier.
#[test]
fn a_fall_costs_nothing() {
    let mut quest = Quest::new(2, Mind::Careless);
    let mut state = ready(3, true);
    state["coins"] = json!(37);
    state["charms"] = json!(["scarf"]);
    quest.set(state);
    quest.go(3);
    let fire = *quest.find("F").iter().max_by_key(|at| at.1).unwrap();
    quest.use_at(fire);
    quest.leave();
    let whole = quest.state();
    quest.meet(3, "5");
    let hard = quest.state()["b"]["foes"].clone();
    let mut b = quest.state()["b"].clone();
    for c in b["crew"].as_array_mut().unwrap() {
        c["hp"] = json!(1);
    }
    quest.set(json!({ "b": b }));
    for _ in 0..12 {
        if quest.has("end") {
            quest.press("end");
        }
    }
    assert_eq!(quest.state()["b"]["phase"], "lost");
    for _ in 0..30 {
        quest.game.frame(0.05).unwrap();
    }
    quest.press("on");
    quest.hush();
    let after = quest.state();
    for part in ["coins", "charms", "friends", "knows", "set", "took", "step", "healed"] {
        assert_eq!(after[part], whole[part], "{part} after a fall");
    }
    let at = Quest::at(&after);
    assert!((at.0 - fire.0).abs() + (at.1 - fire.1).abs() == 1, "it wakes at {at:?}, and the fire is at {fire:?}");
    quest.press("easy");
    quest.hush();
    let easy = quest.state()["b"].clone();
    for (hard, easy) in hard.as_array().unwrap().iter().zip(easy["foes"].as_array().unwrap()) {
        assert!(n(&easy["hp"]) < n(&hard["hp"]) && n(&easy["hit"]) < n(&hard["hit"]));
    }
    assert!(easy["crew"].as_array().unwrap().iter().all(|c| c["hp"] == c["most"]), "everybody's well again");
}

/// Its song is calm on a walk, has its drums in a battle, more of them when somebody is low on hearts, and everything for a boss.
#[test]
fn the_song_follows_the_battles() {
    let heard = |quest: &mut Quest| {
        quest.game.frame(0.05).unwrap();
        let moment = quest.game.status().unwrap().moment.expect("the song is told of the change");
        ["intensity", "boss"].map(|name| moment.get(name).copied().unwrap_or(0.0))
    };
    let mut quest = Quest::new(1, Mind::Careless);
    quest.set(ready(3, true));
    quest.go(3);
    assert_eq!(heard(&mut quest), [0.0, 0.0]);
    quest.meet(3, "5");
    assert_eq!(heard(&mut quest), [0.65, 0.0]);
    let mut b = quest.state()["b"].clone();
    b["crew"][0]["hp"] = json!(1);
    quest.set(json!({ "b": b }));
    assert_eq!(heard(&mut quest), [0.85, 0.0]);
    b["phase"] = json!("lost");
    quest.set(json!({ "b": b }));
    assert_eq!(heard(&mut quest), [0.0, 0.0]);
    quest.meet(3, "B");
    assert_eq!(heard(&mut quest), [1.0, 1.0]);
}

/// Every wild foe can be walked around on the way from the town to the gate, and outrun when it follows.
#[test]
fn foes_can_be_walked_around() {
    for land in 0..6 {
        let mut quest = Quest::new(4, Mind::Careless);
        quest.set(ready(land, true));
        quest.go(land);
        let start = quest.find(",").into_iter().max_by_key(|at| at.1).unwrap();
        quest.set(json!({ "x": start.0 as f64 + 0.5, "z": start.1 as f64 + 0.5 }));
        quest.walk((10, 21));
        assert!(quest.fights.is_empty(), "land {land}: caught by {:?}", quest.fights);
    }
}

/// Thinking wins every battle there is a choice about, and using whatever comes to hand loses many of the bigger ones.
#[test]
fn thinking_beats_not_thinking() {
    let lands = each_land(|land| {
        let (mut lost, mut all) = (0, 0);
        for id in ["5", "B"] {
            let mut quest = Quest::new(1 + land as u64, Mind::Thinks);
            quest.set(ready(land, true));
            let (won, turns) = quest.try_battle(land, id);
            assert!(won, "land {land}, {id}: lost with thought");
            assert!(turns <= 16, "land {land}, {id}: {turns} turns");
            for seed in 0..2 {
                let mut quest = Quest::new(20 + seed, Mind::Careless);
                quest.set(ready(land, true));
                lost += usize::from(!quest.try_battle(land, id).0);
                all += 1;
            }
        }
        (lost, all)
    });
    let (lost, all) = lands.into_iter().fold((0, 0), |sum, one| (sum.0 + one.0, sum.1 + one.1));
    println!("without thought, {lost} of {all} are lost");
    assert!(lost * 5 > all * 2, "without thought, only {lost} of {all} are lost");
}

/// Every keeper of a color can be won over with kind words, and never needs to be beaten.
#[test]
fn kindness_wins_too() {
    each_land(|land| {
        let mut quest = Quest::new(3, Mind::Kind);
        quest.set(ready(land, true));
        quest.meet(land, "B");
        assert!(quest.fight(), "land {land}");
        assert!(quest.friends_made > 0, "land {land}: nobody was won over");
    });
}

/// The tower goes on and on: each floor can be won by somebody who thinks, and it gets harder.
#[test]
fn the_tower_can_be_climbed() {
    let mut quest = Quest::new(6, Mind::Thinks);
    let mut state = ready(5, true);
    state["healed"] = json!([true, true, true, true, true, true]);
    state["jelly"] = json!(4);
    quest.set(state);
    quest.set(json!({ "mode": "menu", "tab": "places" }));
    quest.press("tower");
    quest.hush();
    for floor in 1..=3 {
        assert_eq!(quest.state()["floor"], floor);
        quest.press("climb");
        assert!(quest.fight(), "floor {floor}: {:?}", quest.fights);
    }
    let of = |floor: i64| {
        let mut quest = Quest::new(6, Mind::Careless);
        quest.set(json!({ "mode": "tower", "floor": floor }));
        quest.press("climb");
        quest.state()["b"]["foes"].as_array().unwrap().iter().map(|x| n(&x["hp"]) + n(&x["hit"]) * 4).sum::<i64>()
    };
    let (low, high): (i64, i64) = ((1..=8).map(of).sum(), (41..=48).map(of).sum());
    assert!(high * 4 > low * 5, "the first floors hold {low} and later ones {high}");
}

/// Nobody's useless and nothing's always best, whoever comes along.
#[test]
fn every_friend_and_skill_has_its_use() {
    let (skills, friends, lost) = mixed_parties(16, 9);
    assert!(lost <= 3, "{lost} of 16 parties lost");
    let used: usize = skills.values().map(|s| s.1).sum();
    for (skill, (_, times)) in &skills {
        assert!(times * 4 < used, "{skill} is {times} of all {used} skills used");
    }
    // (Each skill is used by at least one party, or it costs a place for nothing)
    let idle: Vec<_> = skills.iter().filter(|(_, s)| s.0 > 2 && s.1 == 0).map(|(k, _)| k).collect();
    assert!(idle.len() <= 3, "nobody has a use for {idle:?}");
    let mean = |left: &Vec<f64>| left.iter().sum::<f64>() / left.len() as f64;
    let (low, high) = friends.values().map(mean).fold((1.0, 0.0), |(a, b), x| (f64::min(a, x), f64::max(b, x)));
    assert!(high - low < 0.3, "friends differ too much: {low:.2} to {high:.2}");
}

/// One floor of the tower with a party of four at random, as somebody who finished the story and found most things.
fn a_floor(floor: i64, mind: Mind, seed: u64) -> Quest {
    let mut quest = Quest::new(seed * 100 + floor as u64, mind);
    let mut state = ready(5, true);
    state["healed"] = json!([true, true, true, true, true, true]);
    state["jelly"] = json!(5);
    let mut crew = FRIENDS.to_vec();
    quest.random.shuffle(&mut crew);
    crew.truncate(4);
    let mut charms = vec!["scarf", "spoon", "sword", "shieldc", "socks", "whistle", "bunny", "wand", "glasses", "straw", "balloon", "wings"];
    quest.random.shuffle(&mut charms);
    for (k, charm) in crew.iter().zip(charms) {
        let mut own = state["knows"][*k].as_array().unwrap().clone();
        quest.random.shuffle(&mut own);
        own.truncate(2);
        state["set"][*k] = json!(own);
        state["wear"][*k] = json!(charm);
    }
    state["crew"] = json!(crew);
    quest.set(state);
    quest.set(json!({ "mode": "tower", "floor": floor }));
    quest.press("climb");
    quest.fight();
    quest
}

#[test]
#[ignore = "It takes minutes"]
fn the_tower_goes_on_and_on() {
    let number = |name: &str, or: i64| std::env::var(name).map_or(or, |s| s.parse().unwrap());
    let tries = number("TRIES", 4) as u64;
    let mut never = Vec::new();
    for floor in number("FROM", 1)..=number("TO", 40) {
        let mut line = format!("floor {floor}:");
        for mind in [Mind::Thinks, Mind::Ordinary] {
            let all: Vec<_> = (1..=tries).map(|seed| a_floor(floor, mind, seed)).collect();
            let won = all.iter().filter(|q| q.fights[0].2).count();
            let turns = all.iter().map(|q| q.fights[0].1).sum::<i64>() as f64 / tries as f64;
            let most = all.iter().map(|q| q.fights[0].1).max().unwrap();
            let left = all.iter().map(|q| q.left).sum::<f64>() / tries as f64;
            line += &format!("  {mind:?} {won}/{tries}, {turns:.1} turns ({most}), {left:.2} left");
            if mind == Mind::Thinks && won == 0 {
                never.push(floor);
            }
        }
        println!("{line}");
    }
    assert!(never.is_empty(), "nobody won floors {never:?}");
}

/// Every label in a battle has its own place, and every number is written once, with the largest numbers there are.
#[test]
fn no_two_labels_in_a_battle_cover_each_other() {
    for (land, id) in [(1, "2"), (1, "B"), (5, "B")] {
        for many in 2..=4 {
            let mut quest = Quest::new(1, Mind::Careless);
            quest.set(ready(5, true));
            quest.meet(land, id);
            let mut b = quest.state()["b"].clone();
            let mut foes = b["foes"].as_array().unwrap().clone();
            foes.truncate(many);
            while foes.len() < many {
                foes.push(foes[foes.len() - 1].clone());
            }
            for (j, foe) in foes.iter_mut().enumerate() {
                let plan = [json!({ "kind": "hit", "n": 24, "to": 0, "big": true }), json!({ "kind": "cover", "n": 18, "to": j }), json!({ "kind": "fluster", "n": 26, "to": 1 }), json!({ "kind": "gather", "n": 0, "to": 2 })][j].clone();
                for (part, value) in [("hp", json!(98)), ("most", json!(99)), ("glum", json!(88)), ("top", json!(99)), ("shell", json!(12)), ("paint", json!(["blue", "yellow", "red", "blue"][j])), ("plan", plan)] {
                    foe[part] = value;
                }
            }
            b["foes"] = json!(foes);
            b["drops"] = json!(6);
            for c in b["crew"].as_array_mut().unwrap() {
                c["hp"] = json!(38);
                c["most"] = json!(40);
            }
            b["losses"] = json!([26, 26, 26, 26]);
            for pick in 0..4 {
                for skill in 0..4 {
                    b["pick"] = json!(pick);
                    b["skill"] = json!(skill);
                    quest.set(json!({ "b": b }));
                    let items = quest.game.items(false).unwrap();
                    let here = format!("land {land}, {many} foes, goo {pick}, skill {skill}");
                    // (Above the box at the bottom)
                    let boxes: Vec<[f32; 4]> = items.iter().filter_map(|i| match i {
                        Item::Shape(s) if s.kind == Kind::Rect && s.line == 0.0 && s.y > 0.12 && s.y + s.h < 1.06 && s.h > 0.03 && s.h < 0.12 && s.w < 0.5 && s.color[3] > 0.5 => Some([s.x, s.y, s.x + s.w, s.y + s.h]),
                        _ => None,
                    }).collect();
                    // (The number on a shell or a bubble is meant to be on its shield, which is bigger)
                    let signs: Vec<[f32; 4]> = items.iter().filter_map(|i| match i {
                        Item::Shape(s) if s.kind == Kind::Sign && s.y > 0.12 && s.y < 1.06 && s.w < 0.05 => Some([s.x, s.y, s.x + s.w, s.y + s.h]),
                        _ => None,
                    }).collect();
                    assert!(signs.len() >= many * 3, "{here}: {} signs", signs.len());
                    let texts: Vec<_> = items.iter().filter_map(|i| match i {
                        Item::Text(t) if t.y > 0.12 && t.y < 1.06 => Some((t.text.clone(), t.x, t.y, t.text.chars().count() as f32 * t.size * 0.5, t.size)),
                        _ => None,
                    }).collect();
                    assert!(boxes.len() >= many * 2 && texts.len() >= many * 3, "{here}: {} labels, {} words", boxes.len(), texts.len());
                    let inside = |a: &[f32; 4], b: &[f32; 4]| a[0] >= b[0] - 0.001 && a[1] >= b[1] - 0.001 && a[2] <= b[2] + 0.001 && a[3] <= b[3] + 0.001;
                    for (i, a) in boxes.iter().enumerate() {
                        assert!(a[0] >= 0.0 && a[2] <= 1.0, "{here}: a label off the side at {a:?}");
                        for b in &boxes[i + 1..] {
                            let apart = a[2] <= b[0] || b[2] <= a[0] || a[3] <= b[1] || b[3] <= a[1];
                            // (What a goo loses is on its own label)
                            assert!(apart || inside(a, b) || inside(b, a), "{here}: labels at {a:?} and {b:?}");
                        }
                    }
                    for (i, a) in texts.iter().enumerate() {
                        // (The widest words here are 0.57 of their size a letter)
                        let half = a.3 * 0.57;
                        for sign in &signs {
                            let apart = a.1 + half <= sign[0] || sign[2] <= a.1 - half || a.2 + a.4 * 0.3 <= sign[1] || sign[3] <= a.2 - a.4 * 0.3;
                            assert!(apart, "{here}: {} at {}, {} covers the sign at {sign:?}", a.0, a.1, a.2);
                        }
                        assert!(a.4 > 0.02, "{here}: {} is too small to read at {}", a.0, a.4);
                        for b in &texts[i + 1..] {
                            let apart = (a.1 - b.1).abs() >= (a.3 + b.3) / 2.0 || (a.2 - b.2).abs() >= (a.4 + b.4) * 0.35;
                            assert!(apart, "{here}: {} at {}, {} and {} at {}, {}", a.0, a.1, a.2, b.0, b.1, b.2);
                        }
                    }
                }
            }
        }
    }
}

#[test]
#[ignore = "It only prints numbers, for choosing them"]
fn how_battles_go() {
    let groups = content("groups");
    let seeds: u64 = std::env::var("SEEDS").map_or(3, |s| s.parse().unwrap());
    for mind in [Mind::Thinks, Mind::Kind, Mind::Careless] {
        let mut quests: Vec<_> = (0..seeds).map(|s| Quest::new(s + 1, mind)).collect();
        for land in 0..6 {
            let mut line = format!("{mind:?} {land}:");
            for id in groups[land].as_object().unwrap().keys().filter(|id| std::env::var("ONLY").map_or(true, |only| only.contains(id.as_str()))) {
                let (mut won, mut turns) = (0, 0);
                for quest in &mut quests {
                    quest.set(ready(land, id != "b"));
                    let (w, t) = quest.try_battle(land, id);
                    won += i64::from(w);
                    turns += t;
                }
                line += &format!("  {id} {won}/{seeds} {:.1}", turns as f64 / seeds as f64);
            }
            println!("{line}");
        }
        let mut used = BTreeMap::new();
        for quest in &quests {
            for (what, times) in &quest.used {
                *used.entry(what.clone()).or_insert(0) += times;
            }
        }
        println!("{used:?}");
    }
}

/// Every part of every land can be drawn, gray, healed, and while its color comes home, with the whole party there.
#[test]
fn every_part_of_every_land_can_be_drawn() {
    let mut most = 0;
    for land in 0..6 {
        let mut quest = Quest::new(1, Mind::Thinks);
        for healed in [false, true] {
            let mut state = ready(land, true);
            state["healed"][land] = json!(healed);
            quest.set(state);
            quest.go(land);
            for z in (4..52).step_by(4) {
                quest.set(json!({ "x": 10.5, "z": z, "trail": (0..20).map(|i| json!([10.5, f64::from(z) + f64::from(i) * 0.24])).collect::<Vec<_>>() }));
                quest.game.items(false).unwrap_or_else(|error| panic!("land {land} at {z}: {error}"));
                most = most.max(quest.game.scene().map_or(0, |scene| scene.solids.len()));
            }
        }
        for tenth in (0..80).step_by(4) {
            quest.set(json!({ "mode": "heal", "heal": f64::from(tenth) / 10.0, "x": 10.5, "z": 5.5, "healed": (0..6).map(|i| i < land).collect::<Vec<_>>() }));
            quest.game.items(false).unwrap_or_else(|error| panic!("land {land}, {tenth} tenths into its color coming home: {error}"));
            most = most.max(quest.game.scene().map_or(0, |scene| scene.solids.len()));
        }
    }
    println!("{most} solid things at most");
    // (Some to spare, as splashes and foes come on top)
    assert!(most < 2700, "{most} solid things in one picture");
}

/// Battles with four friends at random, each with two skills at random. Gives for each skill how often it was taken along and
/// used, and for each friend the part of everybody's hearts left at the end of their battles.
#[allow(clippy::type_complexity)]
type Tally = (BTreeMap<String, (usize, usize)>, BTreeMap<String, Vec<f64>>, usize);
fn mixed_parties(battles: usize, seed: u64) -> Tally {
    let parts: Vec<Tally> = std::thread::scope(|scope| {
        let all: Vec<_> = (0..4).map(|part| scope.spawn(move || some_parties(part * battles / 4..(part + 1) * battles / 4, seed + part as u64))).collect();
        all.into_iter().map(|one| one.join().unwrap()).collect()
    });
    let mut sum = Tally::default();
    for (skills, friends, lost) in parts {
        for (skill, (along, used)) in skills {
            let one = sum.0.entry(skill).or_default();
            *one = (one.0 + along, one.1 + used);
        }
        for (k, left) in friends {
            sum.1.entry(k).or_default().extend(left);
        }
        sum.2 += lost;
    }
    sum
}
fn some_parties(battles: std::ops::Range<usize>, seed: u64) -> Tally {
    let mut quest = Quest::new(seed, Mind::Thinks);
    let mut skills: BTreeMap<String, (usize, usize)> = BTreeMap::new();
    let mut friends: BTreeMap<String, Vec<f64>> = BTreeMap::new();
    let mut lost = 0;
    // (Each skill and each friend comes along about as often as any other)
    let mut line: Vec<&str> = Vec::new();
    for battle in battles {
        let mut crew: Vec<&str> = Vec::new();
        while crew.len() < 4 {
            if line.is_empty() {
                line = FRIENDS.to_vec();
                quest.random.shuffle(&mut line);
            }
            let next = line.pop().unwrap();
            if !crew.contains(&next) {
                crew.push(next);
            }
        }
        let land = 3 + battle % 3;
        let mut state = ready(5, true);
        state["healed"] = json!((0..6).map(|i| i < land).collect::<Vec<_>>());
        state["crew"] = json!(crew);
        let mut along = Vec::new();
        for k in &crew {
            let mut own = state["knows"][*k].as_array().unwrap().clone();
            quest.random.shuffle(&mut own);
            own.truncate(2);
            along.extend(own.iter().map(|s| text(s).to_string()));
            state["set"][*k] = json!(own);
        }
        quest.set(state);
        quest.used.clear();
        quest.meet(land, ["3", "4", "5", "B"][battle % 4]);
        let won = quest.fight();
        lost += usize::from(!won);
        let left = quest.left;
        for skill in along {
            let one = skills.entry(skill.clone()).or_default();
            one.0 += 1;
            one.1 += quest.used.get(&skill).copied().unwrap_or(0);
        }
        for k in crew {
            friends.entry(k.to_string()).or_default().push(left);
        }
    }
    (skills, friends, lost)
}

#[test]
#[ignore = "It only prints numbers, for choosing them"]
fn how_friends_and_skills_do() {
    let (skills, friends, lost) = mixed_parties(std::env::var("BATTLES").map_or(48, |s| s.parse().unwrap()), 9);
    println!("lost {lost}");
    for (skill, (along, used)) in skills {
        println!("{skill}: {along} along, used {used}, {:.1} a battle", used as f64 / along as f64);
    }
    for (k, left) in friends {
        println!("{k}: {:.2} left over {}", left.iter().sum::<f64>() / left.len() as f64, left.len());
    }
}
