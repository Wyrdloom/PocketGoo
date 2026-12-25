//! Goo City: a bot builds towns with the same presses a player has. Sensible building reaches the top rank on every map and
//! on made ones, careless building does clearly worse, and whatever goes wrong can be put right with no coins at all.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};
use std::collections::{HashMap, HashSet, VecDeque};

const NOON: i64 = 1_800_000_000;

/// What a bot can see of a town.
struct Look {
    rows: usize,
    cols: usize,
    land: Vec<char>,
    k: Vec<String>,
    lv: Vec<i64>,
    joy: Vec<f64>,
    why: Vec<String>,
    out: Vec<i64>,
    state: std::rc::Rc<Value>,
}

impl Look {
    fn new(game: &Seen) -> Self {
        let state = game.state();
        let words = |name: &str| state[name].as_array().unwrap().iter().map(|v| v.as_str().unwrap().to_string()).collect::<Vec<_>>();
        let whole = |name: &str| state[name].as_array().unwrap().iter().map(|v| v.as_i64().unwrap()).collect::<Vec<_>>();
        Self {
            rows: state["rows"].as_u64().unwrap() as usize,
            cols: state["cols"].as_u64().unwrap() as usize,
            land: words("land").iter().map(|s| s.chars().next().unwrap()).collect(),
            k: words("k"),
            lv: whole("lv"),
            joy: state["joy"].as_array().unwrap().iter().map(|v| v.as_f64().unwrap()).collect(),
            why: words("why"),
            out: whole("out"),
            state,
        }
    }
    fn n(&self, name: &str) -> f64 {
        self.state[name].as_f64().unwrap_or_else(|| panic!("no number {name}"))
    }
    fn is_road(&self, i: usize) -> bool {
        self.k[i] == "road" || self.k[i] == "wide"
    }
    fn free(&self, i: usize) -> bool {
        self.k[i].is_empty() && self.land[i] != '~'
    }
    fn beside(&self, i: usize) -> Vec<usize> {
        let (r, c) = (i / self.cols, i % self.cols);
        [(r > 0).then(|| i - self.cols), (c > 0).then(|| i - 1), (c + 1 < self.cols).then_some(i + 1), (r + 1 < self.rows).then_some(i + self.cols)].into_iter().flatten().collect()
    }
    fn away(&self, a: usize, b: usize) -> f64 {
        ((a / self.cols) as f64 - (b / self.cols) as f64).hypot((a % self.cols) as f64 - (b % self.cols) as f64)
    }
    fn count(&self, kind: &str) -> usize {
        self.k.iter().filter(|k| *k == kind).count()
    }
    fn four(&self, i: usize) -> Option<[usize; 4]> {
        (i % self.cols + 1 < self.cols && i + self.cols < self.k.len()).then(|| [i, i + 1, i + self.cols, i + self.cols + 1])
    }
    /// The shortest way over free land from any road to one of some squares, without the road it begins at.
    fn way(&self, goals: &HashSet<usize>, kept: &HashSet<usize>) -> Option<Vec<usize>> {
        let mut from: HashMap<usize, usize> = (0..self.k.len()).filter(|i| self.is_road(*i)).map(|i| (i, i)).collect();
        let mut todo: VecDeque<usize> = from.keys().copied().collect::<std::collections::BTreeSet<_>>().into_iter().collect();
        while let Some(at) = todo.pop_front() {
            if goals.contains(&at) {
                let mut path = vec![];
                let mut step = at;
                while from[&step] != step {
                    path.push(step);
                    step = from[&step];
                }
                path.reverse();
                return Some(path);
            }
            for to in self.beside(at) {
                // (Over the river, but only straight on)
                let bridge = self.land[to] == '~' || self.land[at] == '~';
                let straight = from[&at] == at || from[&at].abs_diff(at) == at.abs_diff(to);
                if self.k[to].is_empty() && (!kept.contains(&to) || goals.contains(&to)) && (!bridge || straight) && !from.contains_key(&to) {
                    from.insert(to, at);
                    todo.push_back(to);
                }
            }
        }
        None
    }
}

fn content(name: &str) -> &'static Value {
    &content_of("goo-city")[name]
}

struct Town {
    game: Seen,
    seconds: f64,
    /// The town's first square of road, which streets are measured from.
    base: usize,
    things: &'static Value,
    goals: &'static Value,
}

impl Town {
    fn new(seed: u64) -> Self {
        let mut game = open("goo-city", 0, seed).unwrap();
        game.set_clock(NOON);
        let mut town = Self { game: Seen::new(game), seconds: 0.0, base: 0, things: content("things"), goals: content("goals") };
        town.hush();
        town.press("fast");
        town.settle_in();
        town
    }
    fn settle_in(&mut self) {
        let look = self.look();
        self.base = (0..look.k.len()).filter(|i| look.is_road(*i)).min_by_key(|i| (*i as i64 % look.cols as i64 - 11).abs()).unwrap();
    }
    fn look(&self) -> Look {
        Look::new(&self.game)
    }
    fn n(&self, name: &str) -> f64 {
        self.game.state()[name].as_f64().unwrap_or_else(|| panic!("no number {name}"))
    }
    /// Lets time pass, as the player sees it: at three times the speed once that's on.
    fn wait(&mut self, seconds: f64) {
        for _ in 0..(seconds / 0.05).ceil() as usize {
            self.game.frame(0.05).unwrap();
        }
        self.seconds += seconds;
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
        for _ in 0..3 {
            if self.has("close") { self.press("close"); }
        }
        if self.has("drop") { self.press("drop"); }
    }
    fn view(&self) -> (f64, f64, f64, usize) {
        let s = self.game.state();
        (s["cx"].as_f64().unwrap(), s["cz"].as_f64().unwrap(), s["wide"].as_f64().unwrap(), s["cols"].as_u64().unwrap() as usize)
    }
    /// Where a square is on the screen.
    fn place(&self, i: usize, high: bool) -> (f64, f64) {
        let (cx, cz, wide, cols) = self.view();
        let (x, z) = ((i % cols) as f64 + 0.5 - cx, (i / cols) as f64 + 0.5 - cz);
        (0.5 + (x * 0.866 - z * 0.5) / wide, 0.8 + (x * 0.3716 + z * 0.6436 - if high { 0.3345 } else { 0.0 }) / wide)
    }
    /// Drags the map, with nothing in hand, until a square is in the middle.
    fn see(&mut self, i: usize) {
        for _ in 0..40 {
            let (x, y) = self.place(i, false);
            if (0.3..0.6).contains(&x) && (0.55..1.0).contains(&y) { return; }
            let (dx, dy) = ((0.45 - x).clamp(-0.35, 0.35), (0.75 - y).clamp(-0.45, 0.45));
            let was = self.view();
            // (Begun on land with nothing on it to shoo)
            self.game.pointer(PointerPhase::Down, 0.45, 0.76).unwrap();
            for part in 1..=4 {
                self.game.pointer(PointerPhase::Move, (0.45 + dx * f64::from(part) / 4.0) as f32, (0.76 + dy * f64::from(part) / 4.0) as f32).unwrap();
            }
            self.game.pointer(PointerPhase::Up, (0.45 + dx) as f32, (0.76 + dy) as f32).unwrap();
            if self.view() == was { return; }
        }
    }
    /// Picks a tool, drags it from one square to another, and pays. Answers whether it was built.
    fn mark(&mut self, tool: &str, parts: &[(usize, usize)]) -> bool {
        self.close();
        let look = self.look();
        self.see(parts[0].0);
        if self.has("close") { self.close(); }
        if ["road", "home", "shop", "work", "clear"].contains(&tool) { self.press(&format!("tool {tool}")); }
        else {
            self.press("tool build");
            let id = format!("make {tool}");
            if !self.has(&id) { self.close(); return false; }
            self.press(&id);
        }
        for &(a, b) in parts {
            let (from, to) = (self.place(a, look.land[a] == '^'), self.place(b, look.land[b] == '^'));
            self.game.pointer(PointerPhase::Down, from.0 as f32, from.1 as f32).unwrap();
            self.game.pointer(PointerPhase::Move, to.0 as f32, to.1 as f32).unwrap();
            self.game.pointer(PointerPhase::Up, to.0 as f32, to.1 as f32).unwrap();
        }
        let ready = self.has("pay");
        if ready { self.press("pay"); }
        self.close();
        ready
    }
    fn road(&mut self, path: &[usize]) {
        // (In straight parts, as a finger would)
        let mut parts = vec![];
        let mut start = 0;
        for n in 1..=path.len() {
            let on = n < path.len() && (n == start + 1 || path[n].abs_diff(path[n - 1]) == path[n - 1].abs_diff(path[n - 2])) && n - start < 8;
            if !on { parts.push((path[start], path[n - 1])); start = n; }
        }
        for part in parts { self.mark("road", &[part]); }
    }
    fn cost(&self, kind: &str) -> f64 {
        self.things[kind]["cost"].as_f64().unwrap()
    }
}

/// Streets are every third row, with a way between them every seventh column. What isn't a street is for building.
fn is_street(look: &Look, base: usize, i: usize) -> bool {
    let (r, c) = (i / look.cols, i % look.cols);
    (r + 30 - base / look.cols) % 3 == 0 || (c + 35 - base % look.cols) % 7 == 0
}

/// One look at the town, and the thing most worth doing.
fn play(t: &mut Town) {
    t.hush();
    let look = t.look();
    let coins = look.n("coins");
    let star = look.n("star") as usize;
    let cols = look.cols;
    // Slime first
    for s in look.state["slimes"].as_array().unwrap().iter().take(4) {
        t.close();
        let i = s["i"].as_u64().unwrap() as usize;
        t.see(i);
        let (x, y) = t.place(i, false);
        if y > 0.25 && y < 1.28 { press(&mut t.game, x as f32, y as f32); }
        t.close();
    }
    let streets: HashSet<usize> = (0..look.k.len()).filter(|i| is_street(&look, t.base, *i)).collect();
    let by_road = |i: usize| look.beside(i).into_iter().any(|j| look.is_road(j));
    let lots = |want: &str| -> Vec<usize> {
        // Workshops go down one end of town, and everything else at the other
        let (row, base_row) = (|i: usize| (i / cols) as i64, (t.base / cols) as i64);
        let down = look.rows as i64 - base_row > base_row;
        let works = |i: usize| if down || look.rows as i64 - base_row > 9 { row(i) > base_row + 6 } else { row(i) < base_row - 6 };
        let mut all: Vec<usize> = (0..look.k.len()).filter(|&i| look.free(i) && !streets.contains(&i) && by_road(i) && works(i) == (want == "work")).collect();
        all.sort_by(|a, b| look.away(*a, t.base).total_cmp(&look.away(*b, t.base)));
        all
    };
    let empty = |kind: &str| (0..look.k.len()).filter(|&i| look.k[i] == kind && look.lv[i] == 0).count();
    // More street, towards where there's room for a kind of lot
    let grow_street = |t: &mut Town, kind: &str| {
        let base_row = (t.base / cols) as i64;
        let row = |i: usize| (i / cols) as i64;
        let works = |i: usize| if look.rows as i64 - base_row > 9 { row(i) > base_row + 6 } else { row(i) < base_row - 6 };
        let goals: HashSet<usize> = (0..look.k.len())
            .filter(|&i| look.free(i) && streets.contains(&i) && look.beside(i).into_iter().filter(|&j| look.free(j) && !streets.contains(&j) && !by_road(j) && (kind == "any" || works(j) == (kind == "work"))).count() > 0)
            .collect();
        let kept: HashSet<usize> = (0..look.k.len()).filter(|i| !streets.contains(i)).collect();
        if let Some(mut path) = look.way(&goals, &kept) {
            // On along the same street for a few squares, since they'll all be used
            while path.len() < 6 && path.len() > 1 {
                let (a, b) = (path[path.len() - 2] as i64, path[path.len() - 1] as i64);
                let next = b + b - a;
                if next < 0 || next >= look.k.len() as i64 || !look.beside(b as usize).contains(&(next as usize)) || !look.free(next as usize) { break; }
                path.push(next as usize);
            }
            let cost: f64 = path.iter().map(|&i| if look.land[i] == '~' { 24.0 } else { 5.0 }).sum();
            if cost <= coins { t.road(&path); }
        }
    };
    let goal = t.goals[look.n("goal") as usize].clone();
    let wants = goal["what"].as_str().unwrap_or("");
    if wants == "road" { return grow_street(t, "any"); }
    // Buildings a town needs, each where it does the most good
    let place_thing = |t: &mut Town, kind: &str| -> bool {
        let big = ["fizz", "sun", "stage", "spire"].contains(&kind);
        let smoky = kind == "fizz";
        let river = kind == "wheel" || kind == "pump";
        if t.cost(kind) > coins { return true; }
        let fits = |i: usize| {
            let squares: Vec<usize> = if big { let Some(four) = look.four(i) else { return false }; four.to_vec() } else { vec![i] };
            squares.iter().all(|&j| look.free(j) && !look.is_road(j)) && squares.iter().all(|&j| look.land[j] == look.land[i] || (look.land[j] != '^' && look.land[i] != '^')) && (!river || look.beside(i).into_iter().any(|j| look.land[j] == '~'))
        };
        let homes: Vec<usize> = (0..look.k.len()).filter(|&i| look.k[i] == "home").collect();
        let good = |i: usize| -> f64 {
            let near = |far: f64| homes.iter().filter(|&&h| look.away(h, i) <= far).count() as f64;
            match kind { "fizz" => -near(5.5) * 10.0, "park" => homes.iter().filter(|&&h| look.away(h, i) <= 3.0).map(|&h| 75.0 - look.joy[h]).sum(), "school" => near(6.0), "stage" => near(9.0), "spire" => near(10.0), "sponge" => { let wet = (0..look.k.len()).filter(|&j| look.land[j] == '~' && look.away(i, j) < 6.0).count() as f64; near(6.0) + wet - if (0..look.k.len()).any(|j| look.k[j] == "sponge" && look.away(i, j) < 7.0) { 60.0 } else { 0.0 } } _ => -look.away(i, t.base) }
        };
        let near_road = |i: usize| (0..look.k.len()).any(|j| look.is_road(j) && (j / cols).abs_diff(i / cols) + (j % cols).abs_diff(i % cols) <= 2);
        let mut all: Vec<usize> = (0..look.k.len()).filter(|&i| fits(i) && (river || near_road(i))).collect();
        all.sort_by(|a, b| good(*b).total_cmp(&good(*a)).then(streets.contains(a).cmp(&streets.contains(b))));
        if river {
            // The road goes there first, and stops beside it
            let shore: HashSet<usize> = all.iter().copied().collect();
            if let Some(&i) = all.iter().find(|&&i| near_road(i)) { return t.mark(kind, &[(i, i)]); }
            if let Some(mut path) = look.way(&shore, &HashSet::new()) { path.pop(); if !path.is_empty() { t.road(&path); } }
            return true;
        }
        let _ = smoky;
        match all.first() { Some(&i) => { t.mark(kind, &[(i, i)]); true } None => { grow_street(t, "any"); false } }
    };
    let (power, water) = (|n: usize| look.state["power"][n].as_f64().unwrap(), |n: usize| look.state["water"][n].as_f64().unwrap());
    if star >= 1 && power(1) - power(0) < 4.0 + power(0) * 0.08 {
        let kind = if star >= 3 && power(0) > 150.0 { "sun" } else if look.count("wheel") < 3 { "wheel" } else { "fizz" };
        place_thing(t, kind);
        return;
    }
    if star >= 2 && water(1) - water(0) < 4.0 + water(0) * 0.08 {
        place_thing(t, if star >= 3 && water(0) > 100.0 { "tank" } else { "pump" });
        return;
    }
    if wants == "have" { let kind = goal["k"].as_str().unwrap().split(' ').next().unwrap(); place_thing(t, kind); return; }
    if star >= 2 && look.count("sponge") < star && coins > 400.0 { place_thing(t, "sponge"); return; }
    if star >= 3 && (look.count("school") + 1) * 60 < look.count("home") && coins > 900.0 { place_thing(t, "school"); return; }
    // Something cheerful by the home the King is looking at
    if let Some(i) = look.state["king"]["i"].as_u64().map(|i| i as usize) && look.joy[i] < 56.0 && coins > 70.0 {
        let near = (0..look.k.len()).filter(|&j| look.free(j) && look.away(i, j) <= 2.5).min_by(|a, b| look.away(i, *a).total_cmp(&look.away(i, *b)));
        let lot = near.or_else(|| (0..look.k.len()).filter(|&j| j != i && ["home", "shop", "work"].contains(&look.k[j].as_str()) && look.away(i, j) <= 2.0).min_by_key(|&j| look.lv[j]));
        if let Some(j) = lot {
            if !look.free(j) { t.mark("clear", &[(j, j)]); }
            t.mark("park", &[(j, j)]);
            return;
        }
    }
    // A jam gets a wide road
    if star >= 3 && coins > 500.0 {
        let mut jam: Vec<(usize, f64)> = (0..look.k.len()).filter(|&i| look.k[i] == "road").map(|i| (i, look.state["busy"][i / cols][i % cols].as_f64().unwrap())).filter(|(_, n)| *n > 100.0).collect();
        jam.sort_by(|a, b| b.1.total_cmp(&a.1));
        if let Some(&(i, _)) = jam.first() { t.mark("wide", &[(i, i)]); return; }
    }
    let homes = look.count("home");
    let sad = (0..look.k.len()).filter(|&i| look.k[i] == "home" && look.lv[i] > 0 && look.joy[i] < 60.0).count();
    if star >= 1 && coins > 160.0 && sad > 5 && look.count("park") * 7 < homes { place_thing(t, "park"); return; }
    // Whatever's wanted most
    let wanted: Vec<f64> = (0..3).map(|n| look.state["wants"][n].as_f64().unwrap()).collect();
    let kinds = ["home", "shop", "work"];
    let mut order: Vec<usize> = (0..3).collect();
    order.sort_by(|a, b| wanted[*b].total_cmp(&wanted[*a]));
    if wants == "lots" { let n = kinds.iter().position(|k| goal["k"] == *k).unwrap(); order.retain(|k| *k != n); order.insert(0, n); }
    for n in order {
        let kind = kinds[n];
        let goal_lots = wants == "lots" && goal["k"] == kind;
        if !goal_lots && (wanted[n] < 0.1 || empty(kind) >= 5) { continue; }
        let free = lots(kind);
        if free.len() < 2 { grow_street(t, if kind == "work" { "work" } else { "home" }); return; }
        let some: Vec<(usize, usize)> = free.into_iter().take(((coins / 6.0) as usize).min(6)).map(|i| (i, i)).collect();
        if !some.is_empty() { t.mark(kind, &some[..1]); for one in &some[1..] { t.mark(kind, &[*one]); } }
        return;
    }
}

/// Puts anything anywhere near a road, as somebody would who minds nothing the town tells them.
fn play_carelessly(t: &mut Town, turn: usize) {
    t.hush();
    let look = t.look();
    let coins = look.n("coins");
    let streets: HashSet<usize> = (0..look.k.len()).filter(|i| is_street(&look, t.base, *i)).collect();
    let lots: Vec<usize> = (0..look.k.len()).filter(|&i| look.free(i) && !streets.contains(&i) && look.beside(i).into_iter().any(|j| look.is_road(j))).collect();
    if lots.len() < 6 || turn % 9 == 0 {
        let goals = (0..look.k.len()).filter(|&i| look.free(i) && streets.contains(&i)).collect();
        let kept = (0..look.k.len()).filter(|i| !streets.contains(i)).collect();
        if coins > 40.0 && let Some(path) = look.way(&goals, &kept) { t.road(&path); }
        return;
    }
    let i = lots[turn * 7 % lots.len()];
    let kind = ["home", "work", "shop", "home", "work", "wheel", "home", "fizz", "pump", "shop"][turn % 10];
    if coins > 30.0 && t.things.get(kind).is_none_or(|thing| thing["cost"].as_f64().unwrap() < coins) { t.mark(kind, &[(i, i)]); }
}

/// A town on one of the lands, played sensibly for some minutes or until a goal is reached.
fn run(seed: u64, land: usize, minutes: f64, goal: f64) -> Town {
    let mut t = Town::new(seed);
    if land > 1 {
        t.game.act(&json!(["set", { "far_city": land.max(4) }])).unwrap();
        t.press("town");
        t.press("lands");
        t.press(&format!("land {}", (land - 1).min(3)));
        t.settle_in();
    }
    while t.seconds < minutes * 60.0 && t.n("goal") < goal {
        play(&mut t);
        t.wait(2.5);
    }
    t.hush();
    t.close();
    t
}

/// How many goals come before a rank.
fn goals_to(star: i64) -> f64 {
    content("goals").as_array().unwrap().iter().filter(|g| g["star"].as_i64().unwrap() < star).count() as f64
}

fn reaches(land: usize, star: i64, minutes: f64) {
    let t = run(3, land, minutes, goals_to(star));
    assert!(t.n("star") >= star as f64, "land {land}: rank {} with goal {} after {:.1} minutes", t.n("star"), t.n("goal"), t.seconds / 60.0);
}

#[test]
fn care_makes_the_first_land_a_great_city() {
    reaches(1, 5, 25.0);
}

#[test]
fn care_makes_the_second_land_a_city() {
    reaches(2, 4, 20.0);
}

#[test]
fn care_makes_the_third_land_a_city() {
    reaches(3, 4, 20.0);
}

#[test]
fn care_makes_a_made_land_a_city() {
    reaches(9, 4, 20.0);
}

#[test]
fn carelessness_does_clearly_worse() {
    let minutes = 4.0;
    let careful = run(3, 1, minutes, 99.0);
    let mut careless = Town::new(3);
    let mut turn = 0;
    while careless.seconds < minutes * 60.0 {
        play_carelessly(&mut careless, turn);
        careless.wait(2.5);
        turn += 1;
    }
    // (Not by its joy: a camp wants neither water nor schools, so it can be as glad as a town many times its size)
    let of = |t: &Town| (t.n("people"), t.n("star"));
    let (a, b) = (of(&careful), of(&careless));
    assert!(a.0 > b.0 * 2.5 && a.1 > b.1, "careful {a:?}, careless {b:?}");
}

/// Everything wrong at once and no coins at all: no power, no water, slime about, and everyone moved out. Clearing is free
/// and pays, neighbors chip in, and each family comes back to its own home.
#[test]
fn every_bad_state_can_be_mended_with_no_coins() {
    let mut t = run(5, 1, 6.0, goals_to(3) + 2.0);
    let before = t.look();
    let kinds: Vec<Value> = before.k.iter().map(|k| if ["wheel", "pump", "fizz", "sun", "tank"].contains(&k.as_str()) { json!("") } else { json!(k) }).collect();
    // (What was two squares wide leaves nothing behind, and a new round begins, which looks at what's left)
    let kinds: Vec<Value> = kinds.iter().map(|k| if k == "+" { json!("") } else { k.clone() }).collect();
    let slimes: Vec<Value> = (0..before.k.len()).filter(|&i| before.k[i] == "home").take(6).enumerate().map(|(n, i)| json!({ "i": i, "id": 9000 + n, "left": 60.0 })).collect();
    t.game.act(&json!(["set", { "k": kinds, "coins": 0, "purse": 0.0, "dirty": true, "slimes": slimes, "step": 0 }])).unwrap();
    let mut most_out = 0;
    for _ in 0..24 {
        t.wait(2.0);
        t.hush();
        most_out = most_out.max(t.look().out.iter().sum::<i64>());
        t.game.act(&json!(["set", { "coins": 0 }])).unwrap();
    }
    let bad = t.look();
    assert!(most_out > 5, "only {most_out} moved out with no power and no water");
    let sizes = |look: &Look| look.lv.iter().sum::<i64>();
    assert!(sizes(&bad) >= sizes(&before), "a building was lost");
    // From nothing at all, with what comes in by itself
    let from = t.seconds;
    while t.seconds < from + 480.0 {
        play(&mut t);
        t.wait(2.5);
        let now = t.look();
        if now.out.iter().sum::<i64>() == 0 && now.n("people") >= before.n("people") * 0.95 { return; }
    }
    let now = t.look();
    for r in 0..now.rows { println!("{}", (0..now.cols).map(|c| { let i = r * now.cols + c; match now.k[i].as_str() { "" => now.land[i], "+" => '+', "home" => 'h', "shop" => 's', "work" => 'o', "road" => '=', "wide" => '#', k => k.chars().next().unwrap().to_ascii_uppercase() } }).collect::<String>()); }
    println!("power {} water {} star {} goal {} income {} {}", now.state["power"], now.state["water"], now.n("star"), now.n("goal"), now.n("income"), now.n("upkeep"));
    panic!("still {} out, {} goos of {}, {} coins", now.out.iter().sum::<i64>(), now.n("people"), before.n("people"), now.n("coins"));
}

/// With nothing built at all and no coins, the neighbors chip in until there's a town again.
#[test]
fn an_empty_town_with_no_coins_goes_on() {
    let mut t = Town::new(4);
    t.game.act(&json!(["set", { "coins": 0 }])).unwrap();
    while t.seconds < 240.0 && t.n("star") < 1.0 {
        play(&mut t);
        t.wait(2.5);
    }
    assert!(t.n("star") >= 1.0, "goal {} with {} coins", t.n("goal"), t.n("coins"));
}

#[test]
fn a_saved_town_goes_on_as_it_was() {
    let mut t = run(7, 1, 2.0, 99.0);
    // (Another land keeps this one as it is)
    let people = t.n("people");
    let (kinds, sizes) = (t.look().k, t.look().lv);
    t.press("town");
    t.press("lands");
    t.press("land 1");
    t.hush();
    assert_eq!(t.n("people"), 0.0);
    t.press("town");
    t.press("lands");
    t.press("land 0");
    assert_eq!(t.n("people"), people);
    assert_eq!((t.look().k, t.look().lv), (kinds, sizes));
    let saved = t.game.save();
    let mut again = open("goo-city", 0, 7).unwrap();
    again.set_clock(NOON);
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state(), *t.game.state());
    for _ in 0..600 {
        t.game.frame(0.05).unwrap();
        again.frame(0.05).unwrap();
    }
    assert_eq!(again.state(), *t.game.state());
}

/// Comes back at a time, and says what's waiting to be collected.
fn back_at(saved: &str, now: i64) -> (Player, f64, f64) {
    let mut game = open("goo-city", 0, 9).unwrap();
    game.set_clock(now);
    assert!(game.restore(saved).unwrap());
    let before = game.state()["coins"].as_f64().unwrap();
    game.frame(0.05).unwrap();
    let state = game.state();
    (game, state["away"]["coins"].as_f64().unwrap_or(0.0), state["coins"].as_f64().unwrap() - before)
}

#[test]
fn a_town_earns_while_away_for_a_day_at_most_and_no_clock_fools_it() {
    let saved = run(9, 1, 2.0, 99.0).game.save();
    let hour = 3600;
    let (_, some, _) = back_at(&saved, NOON + 8 * hour);
    let (mut game, day, _) = back_at(&saved, NOON + 24 * hour);
    let (_, month, _) = back_at(&saved, NOON + 30 * 24 * hour);
    assert!(some > 0.0 && day > some * 2.0, "8 hours brought {some} and 24 brought {day}");
    assert_eq!(day, month);
    let had = game.state()["coins"].as_f64().unwrap();
    press_spot(&mut game, "take");
    assert_eq!(game.state()["coins"].as_f64().unwrap(), had + day);
    // A clock set back brings nothing and takes nothing
    let (_, none, change) = back_at(&saved, NOON - 50 * hour);
    assert_eq!((none, change), (0.0, 0.0));
}

#[test]
fn keys_alone_can_build() {
    let mut t = Town::new(2);
    let coins = t.n("coins");
    let start = t.n("cur") as usize;
    // On from the end of the road, eight squares down, begun and ended with Enter
    for key in ["1", "ArrowDown", "Enter", "ArrowDown", "ArrowDown", "ArrowDown", "Enter", "p"] {
        t.game.key(key).unwrap();
    }
    let look = t.look();
    assert!((1..=4).all(|n| look.is_road(start + n * look.cols)), "no road was laid");
    assert_eq!(t.n("coins"), coins - 20.0);
    // Undone before it's paid for
    for key in ["ArrowRight", "2", "Enter", "ArrowUp", "Enter"] { t.game.key(key).unwrap(); }
    assert!(t.has("pay"));
    t.game.key("Backspace").unwrap();
    assert!(!t.has("pay"));
    assert_eq!(t.n("coins"), coins - 20.0);
}

/// Every made land has room, a road to begin with, and a river beside open ground.
#[test]
fn made_lands_can_all_be_played() {
    let mut game = Seen::new(open("goo-city", 0, 1).unwrap());
    while game.spots().iter().any(|s| s.id == "skip") { press_spot(&mut game, "skip"); }
    press_spot(&mut game, "town");
    press_spot(&mut game, "lands");
    for land in 4..24 {
        press_spot(&mut game, "land 3");
        let look = Look::new(&game);
        assert_eq!(look.state["city"], land);
        assert!((0..look.k.len()).filter(|&i| look.is_road(i)).count() >= 5, "land {land} has no road");
        assert!(look.land.iter().filter(|l| **l != '~').count() > 430, "land {land} is too wet");
        let shore: HashSet<usize> = (0..look.k.len()).filter(|&i| look.free(i) && look.beside(i).into_iter().any(|j| look.land[j] == '~')).collect();
        assert!(look.way(&shore, &HashSet::new()).is_some(), "land {land}'s river can't be reached");
        press_spot(&mut game, "town");
        press_spot(&mut game, "lands");
        press_spot(&mut game, "more");
    }
}

#[test]
#[ignore = "It only prints how a town goes, to tune costs by"]
fn how_a_town_goes() {
    let land: i64 = std::env::var("LAND").ok().and_then(|n| n.parse().ok()).unwrap_or(1);
    let careful = std::env::var("CARELESS").is_err();
    let mut t = Town::new(3);
    if land > 1 { t.game.act(&json!(["set", { "far_city": land.max(4) }])).unwrap(); t.press("town"); t.press("lands"); t.press(&format!("land {}", (land - 1).min(3))); t.settle_in(); }
    let mut last = (-1.0, 0.0);
    let began = std::time::Instant::now();
    let mut turn = 0;
    let mut spent = [0.0; 2];
    while t.seconds < std::env::var("MINUTES").ok().and_then(|n| n.parse().ok()).unwrap_or(90.0) * 60.0 {
        let from = std::time::Instant::now();
        if careful { play(&mut t); } else { play_carelessly(&mut t, turn); }
        turn += 1;
        spent[0] += from.elapsed().as_secs_f64();
        let from = std::time::Instant::now();
        t.wait(2.5);
        spent[1] += from.elapsed().as_secs_f64();
        let l = t.look();
        let now = (l.n("goal"), t.seconds);
        if now.0 > last.0 || now.1 > last.1 + 300.0 {
            last = now;
            let mut why: HashMap<&str, usize> = HashMap::new();
            for i in 0..l.k.len() { if l.lv[i] > 0 && !l.why[i].is_empty() { *why.entry(&l.why[i]).or_default() += 1; } }
            let sizes: Vec<usize> = (0..6).map(|lv| (0..l.k.len()).filter(|&i| ["home", "shop", "work"].contains(&l.k[i].as_str()) && l.lv[i] == lv).count()).collect();
            println!("{:5.1} min day {:3} star {} goal {:2} goos {:4} jobs {:4} coins {:6} +{:.0} -{} joy {} out {} sizes {sizes:?} h{} s{} w{} power {} water {} wants {} why {why:?}", t.seconds / 60.0, l.n("day"), l.n("star"), now.0, l.n("people"), l.n("jobs"), l.n("coins"), l.n("income"), l.n("upkeep"), l.n("cheer"), l.out.iter().sum::<i64>(), l.count("home"), l.count("shop"), l.count("work"), l.state["power"], l.state["water"], l.state["wants"].as_array().unwrap().iter().map(|w| format!("{:.1} ", w.as_f64().unwrap())).collect::<String>());
        }
        if let Ok(at) = std::env::var("KEEP_AT") && l.n("goal") >= at.parse().unwrap() {
            std::fs::write(std::env::var("KEEP").unwrap(), serde_json::to_string(&*t.game.state()).unwrap()).unwrap();
            break;
        }
        if l.n("star") == 5.0 { break; }
    }
    println!("{:.1} min, star {}, took {:.1?}, playing and waiting {spent:.1?}", t.seconds / 60.0, t.n("star"), began.elapsed());
}

#[test]
#[ignore = "It only prints what takes a large town its time"]
fn where_time_goes() {
    let mut state: Value = serde_json::from_str(&std::fs::read_to_string(std::env::var("KEEP").unwrap()).unwrap()).unwrap();
    state["talk"] = json!([]);
    let script = read("goo-city", "script.rhai");
    for (name, from, to) in [
        ("all", "", ""),
        ("no rounds", "fn go_round() {", "fn go_round() { if 1 == 1 { return; }"),
        ("no spots", "fn spots() {", "fn spots() { if 1 == 1 { return []; }"),
        ("no lots", "fn mind_lot(n) {", "fn mind_lot(n) { if 1 == 1 { return; }"),
        ("no settling", "fn settle() {", "fn settle() { if 1 == 1 { return; }"),
        ("no cars", "this.cars.walk(this.roads, seconds);", ""),
        ("no time", "fn go_on_by(seconds) {", "fn go_on_by(seconds) { if 1 == 1 { return; }"),
    ] {
        let mut game = Player::new(&read("goo-city", "game.json"), &script.replacen(from, to, 1), 0, 3, "").unwrap();
        game.act(&json!(["set", state])).unwrap();
        let began = std::time::Instant::now();
        for _ in 0..600 { game.frame(0.05).unwrap(); }
        let frames = began.elapsed().as_secs_f64() / 0.6;
        let began = std::time::Instant::now();
        for _ in 0..60 { game.items(false).unwrap(); }
        println!("{name:12} {frames:.2} ms a frame, {:.2} ms to draw", began.elapsed().as_secs_f64() / 0.06);
    }
}

/// A new town shows where its first road and homes could go, and stops showing it once it's under way.
#[test]
fn a_new_town_shows_where_its_first_road_and_homes_go() {
    let mut game = open("goo-city", 0, 3).unwrap();
    game.frame(0.05).unwrap();
    press_spot(&mut game, "skip");
    let places = |game: &Player| game.state()["places"].as_array().unwrap().clone();
    press_spot(&mut game, "tool road");
    let road = places(&game);
    assert!((3..=6).contains(&road.len()), "{road:?}");
    game.act(&json!(["set", { "goal": 1 }])).unwrap();
    press_spot(&mut game, "tool home");
    assert!(places(&game).len() >= 6);
    game.act(&json!(["set", { "goal": 4, "star": 1 }])).unwrap();
    press_spot(&mut game, "tool shop");
    assert!(places(&game).is_empty());
}
