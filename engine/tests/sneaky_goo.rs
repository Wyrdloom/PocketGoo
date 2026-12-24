//! Sneaky Goo: a player with unsteady hands who watches the guards gets through every hall, every level, and the nights after
//! them, with every pillow and mostly unseen. One who just walks is spotted all the time. Nobody starts beside a guard, and
//! whoever is spotted goes on from the last flowerpot.

mod common;
use common::{map_of, moment, open, press_spot};
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};
use std::collections::{BinaryHeap, HashMap};

const TICK: f64 = 0.33;
const FRAME: f32 = 1.0 / 30.0;

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}
fn number(state: &Value, name: &str) -> f64 {
    state[name].as_f64().unwrap_or_else(|| panic!("{name} is {}", state[name]))
}
fn data() -> Value {
    serde_json::from_str(&common::read("sneaky-goo", "game.json")).unwrap()
}
fn told(data: &Value) -> Value {
    data["content"]["tale"].as_object().unwrap().keys().cloned().collect::<Vec<_>>().into()
}
fn at_level(level: i64) -> Player {
    let mut game = open("sneaky-goo", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told(&data()), "trek": map_of(level.max(1), 0) }));
    press_spot(&mut game, if level == 0 { "today" } else { "play" });
    game
}
/// A level of one hall.
fn at_hall(name: &str) -> Player {
    let mut data = data();
    data["content"]["levels"][0]["halls"] = json!([name]);
    let mut game = Player::new(&data.to_string(), &common::read("sneaky-goo", "script.rhai"), 0, 5, "").unwrap();
    set(&mut game, json!({ "talk": [], "told": told(&data) }));
    press_spot(&mut game, "play");
    game
}

/// Small numbers by chance, from -1 to 1, the same each time.
struct Luck(u64);
impl Luck {
    fn next(&mut self) -> f64 {
        self.0 = self.0.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        ((self.0 >> 33) as f64 / (1u64 << 31) as f64) * 2.0 - 1.0
    }
}

/// How far each kind of goo sees, how far to each side, and how large it is, as `eyes_of` in the script has it.
fn eyes(kind: &str) -> (f64, f64, f64) {
    match kind { "stand" => (4.6, 24.0, 0.95), "owl" => (5.6, 15.0, 1.0), "mop" => (2.9, 36.0, 0.9), "king" => (6.0, 26.0, 1.3), _ => (4.5, 25.0, 0.95) }
}

struct Goo { kind: String, x: f64, z: f64, a: f64 }
/// What's where in a level, and who is where at every tick from now on.
struct Watched { cells: Vec<i64>, deep: usize, goos: Vec<Vec<Goo>>, carts: Vec<Vec<(f64, f64)>> }

impl Watched {
    /// Watches from a pot for some ticks, as a patient player does, without the game itself going on.
    fn new(game: &Player, ticks: usize) -> Self {
        let saved = game.save();
        let seed: Value = serde_json::from_str(&saved).unwrap();
        let mut scout = open("sneaky-goo", 0, seed["seed"].as_str().unwrap().parse().unwrap()).unwrap();
        assert!(scout.restore(&saved).unwrap());
        set(&mut scout, json!({ "pot": 0, "stick": null, "pull": [0.0, 0.0] }));
        let state = scout.state();
        let cells: Vec<i64> = state["cells"].as_array().unwrap().iter().map(|c| c.as_f64().unwrap() as i64).collect();
        let (mut goos, mut carts) = (Vec::new(), Vec::new());
        for _ in 0..ticks {
            let state = scout.state();
            goos.push(state["goos"].as_array().unwrap().iter().map(|g| Goo { kind: g["k"].as_str().unwrap().into(), x: number(g, "x"), z: number(g, "z"), a: number(g, "a") }).collect());
            carts.push(state["carts"].as_array().unwrap().iter().map(|g| (number(g, "x"), number(g, "z"))).collect());
            for _ in 0..10 { scout.frame(TICK as f32 / 10.0).unwrap(); }
        }
        Watched { deep: state["deep"].as_f64().unwrap() as usize, cells, goos, carts }
    }
    fn cell(&self, x: f64, z: f64) -> i64 {
        if x < 0.0 || z < 0.0 || x >= 11.0 || z >= self.deep as f64 { 7 } else { self.cells[z as usize * 11 + x as usize] }
    }
    /// Whether somebody would see a place at a tick, with `more` room around it to be safe. 2 is a mop, who knows a puddle.
    fn seen(&self, tick: usize, x: f64, z: f64, more: f64) -> u8 {
        let mut worst = 0;
        for g in &self.goos[tick] {
            let far = (x - g.x).hypot(z - g.z);
            let (reach, half, size) = eyes(&g.kind);
            if far < size * 0.55 + 0.25 + more * 0.3 { return 2; }
            if far > reach + more * 0.4 { continue; }
            let off = (((x - g.x).atan2(z - g.z).to_degrees() - g.a + 540.0).rem_euclid(360.0) - 180.0).abs();
            if off > half + more * 14.0 { continue; }
            let n = (far / 0.22) as i32;
            let open = (1..n).all(|i| {
                let t = i as f64 / n as f64;
                let (px, pz) = (g.x + (x - g.x) * t, g.z + (z - g.z) * t);
                (self.cell(px, pz) <= 5 || (px.floor() == g.x.floor() && pz.floor() == g.z.floor())) && !self.carts[tick].iter().any(|c| (px - c.0).abs() < 0.62 && (pz - c.1).abs() < 0.5)
            });
            if open { worst = worst.max(if g.kind == "mop" { 2 } else { 1 }); }
        }
        worst
    }

    /// The best way to one of some squares, as the square to be on at each tick, and what it costs: a tick costs 1, and being
    /// seen costs far more.
    fn way(&self, from: usize, goals: &[usize], key: bool, boards: bool) -> Option<(Vec<usize>, f64)> {
        let size = self.cells.len();
        let last = self.goos.len() - 1;
        let mut risk: HashMap<(usize, usize), u8> = HashMap::new();
        let mut best: HashMap<(usize, usize), f64> = HashMap::from([((from, 0), 0.0)]);
        let mut before: HashMap<(usize, usize), (usize, usize)> = HashMap::new();
        let mut open = BinaryHeap::from([(std::cmp::Reverse(0_i64), from, 0_usize)]);
        while let Some((std::cmp::Reverse(cost), at, tick)) = open.pop() {
            let cost = cost as f64 / 100.0;
            if best[&(at, tick)] < cost - 0.02 { continue; }
            if goals.contains(&at) && tick > 0 {
                let mut way = vec![at];
                let mut now = (at, tick);
                while let Some(&was) = before.get(&now) { now = was; way.push(now.0); }
                way.reverse();
                return Some((way, cost));
            }
            if tick >= last { continue; }
            for step in [0_i64, 1, -1, 11, -11] {
                let to = at as i64 + step;
                if to < 0 || to as usize >= size { continue; }
                let to = to as usize;
                let what = self.cells[to];
                if what > 8 || what == 7 || (what == 8 && !key) || (what == 4 && !boards && to != at && !goals.contains(&to)) { continue; }
                let (x, z) = ((to % 11) as f64 + 0.5, (to / 11) as f64 + 0.5);
                if step != 0 && self.carts[tick + 1].iter().any(|c| (x - c.0).abs() < 1.0 && (z - c.1).abs() < 0.9) { continue; }
                let mut price = 1.0;
                if what == 4 && step != 0 { price += 5.0; }
                if what == 1 { price += if step != 0 { 1.0 } else { 0.0 }; }
                else {
                    let seen = *risk.entry((to, tick + 1)).or_insert_with(|| (tick..=(tick + 2).min(last)).map(|t| self.seen(t, x, z, 1.0)).max().unwrap());
                    price += match (seen, step == 0 || what == 3) { (0, _) => 0.0, (1, true) => 5.0, _ => 40.0 };
                }
                // (Bars are slow)
                let took = if what == 3 && step != 0 { 2 } else { 1 };
                let next = (to, (tick + took).min(last));
                let total = cost + price;
                if best.get(&next).is_none_or(|&b| total < b - 0.02) {
                    best.insert(next, total);
                    before.insert(next, (at, tick));
                    open.push((std::cmp::Reverse((total * 100.0) as i64), to, next.1));
                }
            }
        }
        None
    }
}

struct Went { spotted: i64, stars: i64, seconds: f64 }

/// One finger on the glass, which steers by sliding.
struct Finger(bool);
impl Finger {
    fn steer(&mut self, game: &mut Player, way: Option<(f64, f64)>) {
        const AT: (f32, f32) = (0.5, 1.15);
        match way {
            Some((x, z)) => {
                if !self.0 { game.pointer(PointerPhase::Down, AT.0, AT.1).unwrap(); self.0 = true; }
                let far = x.hypot(z).max(0.001);
                game.pointer(PointerPhase::Move, AT.0 + (x / far * 0.12) as f32, AT.1 + (z / far * 0.12) as f32).unwrap();
            }
            None if self.0 => { game.pointer(PointerPhase::Up, AT.0, AT.1).unwrap(); self.0 = false; }
            None => {}
        }
    }
}

/// Goes through a level with every pillow. Its hands are off by up to 15 degrees and a tenth of a second or so.
fn sneak(game: &mut Player, seed: u64, most: f64) -> Option<Went> {
    let mut luck = Luck(seed * 7717 + 3);
    let mut finger = Finger(false);
    let mut seconds = 0.0;
    let mut noise = -9.0;
    let level = game.state()["trek"]["level"].clone();
    while seconds < most {
        let state = game.state();
        if state["phase"] == "won" || state["trek"]["screen"] != "play" || state["trek"]["level"] != level {
            finger.steer(game, None);
            return Some(Went { spotted: state["spotted"].as_i64().unwrap(), stars: state["won"].as_i64().unwrap(), seconds });
        }
        if state["phase"] == "caught" { finger.steer(game, None); game.frame(FRAME).unwrap(); moment(game); seconds += FRAME as f64; continue; }
        let seen = Watched::new(game, 150);
        let here = |state: &Value| number(state, "z") as usize * 11 + number(state, "x") as usize;
        let all = |kind: i64| seen.cells.iter().enumerate().filter(|(_, c)| **c == kind).map(|(i, _)| i).collect::<Vec<_>>();
        let has_key = number(&state, "keys") > 0.0;
        // Pillows and keys that can be got to, then the way out
        let mut goals = all(2);
        if !has_key { goals.extend(all(5)); }
        let reach = |goals: &[usize], boards: bool| if goals.is_empty() { None } else { seen.way(here(&state), goals, has_key, boards) };
        let fine = |found: &Option<(Vec<usize>, f64)>| found.as_ref().is_some_and(|(way, cost)| *cost < way.len() as f64 * 2.0 + 25.0);
        let mut found = reach(&goals, true);
        if !fine(&found) { let out = reach(&[5], true); if goals.is_empty() || fine(&out) && found.is_none() { found = out; } }
        // Nothing for it but to make some noise
        if !fine(&found) && !all(4).is_empty() && seconds - noise > 4.0 {
            let near = all(4);
            if let Some(way) = reach(&near, true) { if way.1 < 60.0 { found = Some(way); noise = seconds; } }
        }
        let Some((way, _)) = found else {
            // Back into the pot, to look again a little later
            for _ in 0..15 { finger.steer(game, None); game.frame(FRAME).unwrap(); moment(game); seconds += FRAME as f64; }
            continue;
        };
        if std::env::var("SHOW").is_ok() { println!("{seconds:.1} at {:?} -> {:?}", (here(&state) % 11, here(&state) / 11), way.iter().map(|c| (c % 11, c / 11)).collect::<Vec<_>>()); }
        let late = (luck.next() + 1.0) * 0.1;
        let mut time = -late;
        let mut off = luck.next() * 20.0;
        let creaked = state["creaked"].clone();
        let spotted = state["spotted"].clone();
        loop {
            let state = game.state();
            if state["phase"] != "play" || state["spotted"] != spotted { break; }
            if state["creaked"] != creaked && number(&state, "creaked") >= 0.0 { break; }
            let (x, z) = (number(&state, "x"), number(&state, "z"));
            let tick = ((time / TICK).max(0.0) + 1.0) as usize;
            if tick >= way.len() + 1 { break; }
            let to = way[tick.min(way.len() - 1)];
            let (dx, dz) = ((to % 11) as f64 + 0.5 - x, (to / 11) as f64 + 0.5 - z);
            let far = dx.hypot(dz);
            // (Well behind or off the way, it looks again)
            if far > 1.9 { break; }
            if to / 11 == 0 && to == 5 && tick >= way.len() - 1 { finger.steer(game, Some((dx, -1.0))); }
            else if far > 0.16 { let turn = off.to_radians() * far.min(0.6); finger.steer(game, Some((dx * turn.cos() - dz * turn.sin(), dx * turn.sin() + dz * turn.cos()))); }
            else { finger.steer(game, None); }
            if luck.next() > 0.8 { off = luck.next() * 20.0; }
            game.frame(FRAME).unwrap(); moment(game);
            seconds += FRAME as f64; time += FRAME as f64;
        }
    }
    finger.steer(game, None);
    None
}

/// Walks the shortest way without a look at anybody.
fn blunder(game: &mut Player, most: f64) -> Option<Went> {
    let mut finger = Finger(false);
    let mut seconds = 0.0;
    let mut watched = Watched::new(game, 1);
    let mut plan: (usize, Vec<usize>) = (0, Vec::new());
    while seconds < most {
        let state = game.state();
        if state["phase"] == "won" { finger.steer(game, None); return Some(Went { spotted: state["spotted"].as_i64().unwrap(), stars: state["won"].as_i64().unwrap(), seconds }); }
        if state["phase"] == "play" {
            let at = number(&state, "z") as usize * 11 + number(&state, "x") as usize;
            if plan.0 != at || plan.1.is_empty() {
                watched.cells = state["cells"].as_array().unwrap().iter().map(|c| c.as_f64().unwrap() as i64).collect();
                let key = number(&state, "keys") > 0.0;
                let mut goals: Vec<usize> = watched.cells.iter().enumerate().filter(|(_, c)| **c == 2 || (**c == 5 && !key)).map(|(i, _)| i).collect();
                if goals.is_empty() { goals = vec![5]; }
                plan = (at, flat_way(&watched, at, &goals, key).or_else(|| flat_way(&watched, at, &[5], key)).unwrap_or_default());
            }
            let to = plan.1.get(1).copied().unwrap_or(at.saturating_sub(11));
            let (dx, dz) = ((to % 11) as f64 + 0.5 - number(&state, "x"), (to / 11) as f64 + 0.5 - number(&state, "z"));
            finger.steer(game, Some(if at == 5 { (0.0, -1.0) } else { (dx, dz) }));
        } else {
            // (Spotted, it lets go, and starts again)
            finger.steer(game, None);
        }
        game.frame(FRAME).unwrap();
        seconds += FRAME as f64;
    }
    finger.steer(game, None);
    None
}
fn flat_way(w: &Watched, from: usize, goals: &[usize], key: bool) -> Option<Vec<usize>> {
    let mut before: HashMap<usize, usize> = HashMap::from([(from, from)]);
    let mut line = std::collections::VecDeque::from([from]);
    while let Some(at) = line.pop_front() {
        if goals.contains(&at) { let mut way = vec![at]; let mut now = at; while before[&now] != now { now = before[&now]; way.push(now); } way.reverse(); return Some(way); }
        for step in [1_i64, -1, 11, -11] {
            let to = (at as i64 + step) as usize;
            if at as i64 + step < 0 || to >= w.cells.len() || before.contains_key(&to) || w.cells[to] > 8 || w.cells[to] == 7 || w.cells[to] == 1 || (w.cells[to] == 8 && !key) { continue; }
            before.insert(to, at);
            line.push_back(to);
        }
    }
    None
}

/// Plays many at once, four at a time, and gives what each came to, in order.
fn all<T: Sync>(list: &[T], each: impl Fn(&T) -> String + Sync) -> Vec<String> {
    let each = &each;
    std::thread::scope(|scope| {
        let runs: Vec<_> = (0..4).map(|n| scope.spawn(move || (n..list.len()).step_by(4).map(|i| (i, each(&list[i]))).collect::<Vec<_>>())).collect();
        let mut out: Vec<_> = runs.into_iter().flat_map(|run| run.join().unwrap()).collect();
        out.sort();
        out.into_iter().map(|(_, s)| s).collect()
    })
}
fn halls() -> Vec<String> {
    data()["content"]["halls"].as_object().unwrap().keys().cloned().collect()
}

#[test]
#[ignore = "It only prints how each hall goes"]
fn how_each_hall_goes() {
    let only = std::env::var("HALL").unwrap_or_default();
    let names: Vec<_> = halls().into_iter().filter(|h| only.is_empty() || only.split(',').any(|o| o == h)).collect();
    for line in all(&names, |name| {
        let mut line = format!("{name}:");
        for seed in 1..=3 { line += &sneak(&mut at_hall(name), seed, 150.0).map_or(" never".into(), |w| format!(" {}x {}* {:.0}s", w.spotted, w.stars, w.seconds)); }
        let careless: String = (0..5).map(|n| { let mut game = at_hall(name); for _ in 0..n * 40 { game.frame(FRAME).unwrap(); } blunder(&mut game, 60.0).map_or_else(|| format!(" never({})", game.state()["spotted"]), |w| format!(" {}x{}*", w.spotted, w.stars)) }).collect();
        format!("{line} | careless {careless}")
    }) { println!("{line}"); }
}

#[test]
fn whoever_watches_the_guards_gets_through_unseen_and_whoever_just_walks_does_not() {
    let went = all(&halls(), |name| {
        let careful = sneak(&mut at_hall(name), 1, 150.0).unwrap_or_else(|| panic!("{name} can't be done"));
        assert!(careful.stars >= 2 && careful.spotted < 4, "{name} is too hard: spotted {} times", careful.spotted);
        // (They come in a little later each time, as people do)
        let careless: i64 = (0..3).map(|n| {
            let mut game = at_hall(name);
            for _ in 0..n * 55 { game.frame(FRAME).unwrap(); }
            blunder(&mut game, 40.0).map_or_else(|| game.state()["spotted"].as_i64().unwrap(), |went| went.spotted)
        }).sum();
        format!("{} {careless}", careful.spotted)
    });
    let sum = |n: usize| went.iter().map(|w| w.split(' ').nth(n).unwrap().parse::<i64>().unwrap()).sum::<i64>();
    let (careful, careless) = (sum(0), sum(1));
    assert!(careful * 4 <= went.len() as i64, "watching, it was spotted {careful} times");
    assert!(careless > (careful + 1) * 3 * 5, "just walking, it was only spotted {careless} times in three goes, and {careful} in one while watching");
}

#[test]
fn levels_todays_and_the_nights_after_them_go_to_the_end() {
    let (last, today) = (20, 0);
    all(&[4, 18, last, last + 1, last + 9, today], |&level| {
        let mut game = at_level(level);
        let halls = game.state()["halls"].as_array().unwrap().len();
        let went = sneak(&mut game, level as u64 + 2, 260.0).unwrap_or_else(|| panic!("level {level}, with {halls} halls, can't be done"));
        for _ in 0..90 { game.frame(FRAME).unwrap(); }
        let state = game.state();
        assert_eq!(state["trek"]["screen"], "end");
        if level > 0 {
            assert_eq!((&state["trek"]["reached"], &state["trek"]["stars"][level as usize - 1]), (&json!(level + 1), &json!(went.stars)));
        } else {
            assert_eq!(state["diary"]["streak"], 1);
        }
        String::new()
    });
}

#[test]
fn nobody_is_near_where_a_level_starts_and_every_hall_can_be_walked_through() {
    let levels: Vec<i64> = (0..=50).collect();
    all(&levels, |&level| {
        let mut game = at_level(level);
        let first = game.state();
        let pot = |state: &Value| (number(state, "x"), number(state, "z"));
        assert!(number(&first, "of") > 0.0, "level {level} has no pillows");
        let near = |state: &Value| state["goos"].as_array().unwrap().iter().map(|g| (number(g, "x") - pot(state).0).hypot(number(g, "z") - pot(state).1)).fold(99.0, f64::min);
        assert!(near(&first) >= 5.0, "level {level} starts with a guard {} away", near(&first));
        let mut close = 99.0_f64;
        for _ in 0..300 { for _ in 0..4 { game.frame(0.05).unwrap(); } close = close.min(near(&game.state())); }
        assert!(close >= 2.9, "in level {level} a guard comes {close} close to the start");
        assert_eq!(number(&game.state(), "spotted"), 0.0, "a plant was spotted");
        // To every pillow, key, and way out, with the doors open
        let seen = Watched::new(&game, 1);
        let from = pot(&first).1 as usize * 11 + pot(&first).0 as usize;
        for (i, what) in seen.cells.iter().enumerate() {
            if [2, 5, 8].contains(what) || i == 5 { assert!(flat_way(&seen, from, &[i], true).is_some(), "level {level}: no way to {} {}", i % 11, i / 11); }
        }
        // (And to every key without going through a door)
        for (i, _) in seen.cells.iter().enumerate().filter(|(_, w)| **w == 5) {
            let halls = seen.cells.iter().filter(|w| **w == 5).count();
            assert!(halls > 1 || flat_way(&seen, from, &[i], false).is_some(), "level {level}: the key is behind its door");
        }
        String::new()
    });
}

/// Out in the open, before anybody has seen it.
fn in_the_light(melted: bool) -> Player {
    let mut game = at_level(1);
    // (The guard in the first hall begins by looking to the right along its row)
    set(&mut game, json!({ "pot": -1, "x": 4.0, "z": 2.5, "moved": true, "still": if melted { 1.0 } else { 0.0 }, "melt": if melted { 1.0 } else { 0.0 } }));
    game
}

#[test]
fn a_puddle_fools_a_guard_for_longer_and_a_plant_for_good() {
    let until_caught = |mut game: Player, walks: bool| {
        // It stands where it is: the guard doesn't come closer
        let mut goos = game.state()["goos"].clone();
        goos[0]["pace"] = json!(0.0);
        set(&mut game, json!({ "goos": goos }));
        let mut finger = Finger(false);
        (0..200).find(|n| {
            if walks { finger.steer(&mut game, Some((if n % 10 < 5 { 1.0 } else { -1.0 }, 0.0))); }
            game.frame(FRAME).unwrap();
            game.state()["phase"] == "caught"
        })
    };
    let (walking, puddle) = (until_caught(in_the_light(false), true), until_caught(in_the_light(true), false));
    assert!(walking.is_some_and(|n| (8..30).contains(&n)), "it takes a moment to be spotted: {walking:?}");
    assert!(puddle.is_some_and(|n| n > walking.unwrap() * 3), "a puddle lasts longer: {puddle:?}");
    let mut plant = in_the_light(false);
    set(&mut plant, json!({ "pot": 0, "pots": [[4.0, 2.5]], "home": 0 }));
    assert_eq!(until_caught(plant, false), None);
}

#[test]
fn being_spotted_goes_back_to_the_last_pot_with_every_pillow() {
    let mut game = at_level(2);
    let (pots, pillows) = (game.state()["pots"].clone(), number(&game.state(), "of"));
    assert!(pots.as_array().unwrap().len() > 1);
    let place = |i: usize| (pots[i][0].as_f64().unwrap(), pots[i][1].as_f64().unwrap());
    // Beside the pot further on, a finger slides toward it
    let (x, z) = place(0);
    set(&mut game, json!({ "pot": -1, "x": x + 0.9, "z": z, "moved": true, "out": false }));
    let mut finger = Finger(false);
    for _ in 0..12 { finger.steer(&mut game, Some((-1.0, 0.0))); game.frame(FRAME).unwrap(); }
    finger.steer(&mut game, None);
    assert_eq!((number(&game.state(), "pot"), number(&game.state(), "home")), (0.0, 0.0));
    let cells = game.state()["cells"].as_array().unwrap().clone();
    let pillow = cells.iter().position(|c| c.as_f64() == Some(2.0)).unwrap();
    set(&mut game, json!({ "pot": -1, "x": (pillow % 11) as f64 + 0.5, "z": (pillow / 11) as f64 + 0.5, "alarm": 0.0 }));
    game.frame(FRAME).unwrap();
    assert_eq!(number(&game.state(), "pillows"), 1.0);
    set(&mut game, json!({ "alarm": 0.999, "goos": [{ "k": "walk", "x": (pillow % 11) as f64 + 0.5, "z": (pillow / 11) as f64 + 1.2, "a": 180.0, "to": 0, "t": 0.0, "ear": 0.0, "hear": [0.0, 0.0], "stops": [[(pillow % 11) as f64 + 0.5, (pillow / 11) as f64 + 1.2, null, 9.0]], "pace": 0.0, "spin": 0.0, "sees": 0.0 }] }));
    game.frame(FRAME).unwrap();
    assert_eq!(game.state()["phase"], "caught");
    for _ in 0..60 { game.frame(FRAME).unwrap(); }
    let state = game.state();
    assert_eq!((&state["phase"], number(&state, "pot"), number(&state, "x"), number(&state, "z")), (&json!("play"), 0.0, x, z));
    assert_eq!((number(&state, "pillows"), number(&state, "of"), number(&state, "spotted")), (1.0, pillows, 1.0));

    let saved = game.save();
    let mut again = open("sneaky-goo", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    again.frame(FRAME).unwrap();
    assert_eq!((number(&again.state(), "pillows"), number(&again.state(), "home"), &again.state()["trek"]["level"]), (1.0, 0.0, &json!(2)));
}

#[test]
fn a_game_saved_with_a_finger_down_waits_for_the_next_one() {
    let mut game = at_level(1);
    let mut finger = Finger(false);
    for _ in 0..20 { finger.steer(&mut game, Some((0.2, -1.0))); game.frame(FRAME).unwrap(); }
    let was = game.state();
    assert_eq!(number(&was, "pot"), -1.0, "it left its pot");
    let mut again = open("sneaky-goo", 0, 5).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    for _ in 0..20 { again.frame(FRAME).unwrap(); }
    let state = again.state();
    assert_eq!((number(&state, "x"), number(&state, "z")), (number(&was, "x"), number(&was, "z")));
    assert!(number(&state, "melt") > 0.9, "it's a puddle by now");
}

#[test]
fn arrow_keys_sneak_and_bars_only_let_a_puddle_by() {
    let mut game = at_level(6);
    let state = game.state();
    let bars = state["cells"].as_array().unwrap().iter().position(|c| c.as_f64() == Some(3.0)).unwrap();
    set(&mut game, json!({ "pot": -1, "x": (bars % 11) as f64 + 0.5, "z": (bars / 11) as f64 + 1.8, "goos": [], "talk": [] }));
    game.key("ArrowUp").unwrap();
    let (mut flat, from) = (false, number(&game.state(), "z"));
    for _ in 0..60 {
        game.frame(FRAME).unwrap();
        let state = game.state();
        let at = number(&state, "z") - (bars / 11) as f64;
        if (0.2..0.8).contains(&at) { flat |= number(&state, "melt") > 0.9; }
    }
    game.key_up("ArrowUp");
    assert!(flat, "it flows under them as a puddle");
    assert!(number(&game.state(), "z") < from - 2.0, "it came out on the other side");
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("sneaky-goo", || {
        let mut game = at_level(1);
        sneak(&mut game, 1, 100.0).unwrap();
        for _ in 0..60 { game.frame(FRAME).unwrap(); moment(&game); }
    });
}
