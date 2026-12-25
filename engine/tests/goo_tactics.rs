//! Goo Tactics: a bot that looks at what the foes are about to do wins every mission with the same presses a player has, and
//! one that only charges loses most of the later ones. What's shown before End Turn is exactly what happens after it.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};
use std::collections::HashMap;

const WIDE: i64 = 8;

struct Squad {
    game: Player,
}

fn n(value: &Value) -> i64 {
    value.as_f64().unwrap_or(0.0) as i64
}
fn at(unit: &Value) -> i64 {
    n(&unit["z"]) * WIDE + n(&unit["x"])
}
fn is_goo(unit: &Value) -> bool {
    unit["side"] == "goo"
}
fn square(c: i64) -> String {
    format!("sq {} {}", c % WIDE, c / WIDE)
}

/// Steps from some squares to every other, over the ground alone.
fn steps(state: &Value, from: &[i64]) -> Vec<f64> {
    let (open, high) = (&state["open"], &state["high"]);
    let mut far = vec![40.0; 80];
    let mut line = std::collections::VecDeque::new();
    for &c in from {
        far[c as usize] = 0.0;
        line.push_back(c);
    }
    while let Some(c) = line.pop_front() {
        let sides = [(c % WIDE > 0, c - 1), (c % WIDE < 7, c + 1), (c >= WIDE, c - WIDE), (c < 72, c + WIDE)];
        for (_, to) in sides.into_iter().filter(|s| s.0) {
            // (Searched from the end, so it's the way back that has to be climbed)
            if far[to as usize] == 40.0 && open[to as usize] == true && n(&high[c as usize]) <= n(&high[to as usize]) + 1 {
                far[to as usize] = far[c as usize] + 1.0;
                line.push_back(to);
            }
        }
    }
    far
}

/// How good things look for the squad, with what the foes are about to do counted in.
fn worth(state: &Value) -> f64 {
    match state["phase"].as_str().unwrap() {
        "won" => return 10_000.0,
        "lost" => return -10_000.0,
        _ => {}
    }
    let units = state["units"].as_array().unwrap();
    let goal = state["goal"].as_str().unwrap();
    let exits: Vec<i64> = state["exits"].as_array().unwrap().iter().map(n).collect();
    let (home, foes) = (steps(state, &exits), units.iter().filter(|u| u["side"] == "foe").collect::<Vec<_>>());
    let bosses: Vec<i64> = foes.iter().filter(|u| goal != "boss" || u["boss"] == true).map(|u| at(u)).collect();
    let hunt = steps(state, &bosses);
    let mut worth = 0.0;
    let mut nearest = 40.0_f64;
    for u in units {
        let (hp, c) = (n(&u["hp"]) as f64, at(u) as usize);
        let less = n(&state["losses"][u["id"].to_string()]) as f64;
        let stays = less < hp;
        if u["side"] == "foe" {
            let heavy = if u["boss"] == true && goal == "boss" { 3.5 } else { 2.0 };
            worth -= hp * heavy + if goal == "reach" || goal == "free" { 4.0 } else { 9.0 };
            worth += less.min(hp) * heavy + if stays { 0.0 } else { 9.0 };
        } else if u["kind"] == "pot" {
            worth += (hp - less) * 5.0 - if stays { 0.0 } else { 300.0 };
        } else if u["kind"] == "cage" {
            for g in units.iter().filter(|g| is_goo(g)) {
                let d = steps(state, &[c as i64]);
                nearest = nearest.min(d[at(g) as usize]);
            }
            worth -= 60.0 + nearest * 3.0;
        } else if u["twin"] != true {
            worth += 14.0 + (hp - less.min(hp)) * 2.2 - if stays { 0.0 } else { 14.0 };
            worth -= match goal {
                "reach" => home[c] * 2.2,
                "free" if u["guest"] == true => home[c] * 3.0 + if stays { 0.0 } else { 300.0 },
                "free" => 0.1 * hunt[c].min(30.0),
                "hold" => 0.2 * hunt[c].min(30.0),
                _ => 0.6 * hunt[c].min(30.0),
            };
        }
    }
    worth
}

impl Squad {
    /// Starts a mission with what's been earned so far.
    fn new(stage: i64, more: Value) -> Self {
        let mut game = open("goo-tactics", 0, 1).unwrap();
        let mut set = json!({ "stage": stage, "reached": stage, "phase": "won", "talk": [] });
        set.as_object_mut().unwrap().extend(more.as_object().unwrap().clone());
        game.act(&json!(["set", set])).unwrap();
        press_spot(&mut game, "again");
        if game.state()["phase"] == "camp" {
            press_spot(&mut game, "start");
        }
        let mut squad = Self { game };
        squad.hush();
        squad
    }

    fn state(&self) -> Value {
        self.game.state()
    }
    /// Goes back to how things were, to try something else.
    fn put(&mut self, state: &Value) {
        self.game.act(&json!(["set", state])).unwrap();
    }
    fn press(&mut self, id: &str) {
        press_spot(&mut self.game, id);
    }
    fn hush(&mut self) {
        while self.game.spots().iter().any(|s| s.id == "skip") {
            self.press("skip");
        }
    }
    fn has(&self, id: &str) -> bool {
        self.game.spots().iter().any(|s| s.id == id)
    }

    /// Lets the foes have their turn.
    fn wait(&mut self) {
        for _ in 0..2000 {
            if self.state()["phase"] != "foes" {
                return;
            }
            self.game.frame(0.05).unwrap(); common::moment(&self.game);
        }
        panic!("the foes' turn never ended");
    }

    /// Chooses the best thing for the goo that's picked: where to go, and what to do there.
    fn think(&mut self) {
        let state = self.state();
        let start = state.clone();
        let me = state["picked"].clone();
        let mut best = (worth(&state), start.clone());
        // Every square is looked at, and what can be done is tried out from the best of them
        let mut places = vec![(best.0, start.clone())];
        for c in state["reach"].as_array().unwrap() {
            self.put(&start);
            self.press(&square(n(c)));
            let state = self.state();
            places.push((worth(&state), state));
        }
        places.sort_by(|a, b| b.0.total_cmp(&a.0));
        if places[0].0 > best.0 {
            best = places[0].clone();
        }
        for (i, (_, here)) in places.iter().enumerate() {
            for skill in [false, true] {
                if i > if skill { 3 } else { 12 } {
                    continue;
                }
                self.put(here);
                if skill {
                    if !self.has("skill") {
                        continue;
                    }
                    self.press("skill");
                }
                let state = self.state();
                if state["phase"] != "you" || skill != (state["mode"] == "skill") {
                    continue;
                }
                let aims = state["aims"].as_array().unwrap().clone();
                if aims.is_empty() {
                    continue;
                }
                let ready = state;
                for aim in aims.iter().filter(|a| !skill || a["note"] != "land" || n(&a["hurt"]) > 0).take(8) {
                    self.put(&ready);
                    self.press(&square(n(&aim["at"])));
                    let value = worth(&self.state()) + 0.02;
                    if value > best.0 {
                        best = (value, self.state());
                    }
                }
            }
        }
        self.put(&best.1);
        self.settle(&me);
    }

    /// Leaves a goo that has nothing better to do where it is.
    fn settle(&mut self, me: &Value) {
        let state = self.state();
        if state["phase"] == "you" {
            let units: Vec<_> = state["units"].as_array().unwrap().iter().map(|u| { let mut u = u.clone(); if u["id"] == *me { u["done"] = json!(true); } u }).collect();
            self.game.act(&json!(["set", { "units": units }])).unwrap();
        }
    }

    /// Walks at whoever is closest and hits whoever it can, whatever is coming.
    fn charge(&mut self) {
        let state = self.state();
        let units = state["units"].as_array().unwrap();
        let mut to: Vec<i64> = units.iter().filter(|u| u["side"] == "foe" || u["kind"] == "cage").map(at).collect();
        if state["goal"] == "reach" || units.iter().any(|u| u["guest"] == true) {
            to = state["exits"].as_array().unwrap().iter().map(n).collect();
        }
        let far = steps(&state, &to);
        let me = state["picked"].clone();
        let own = units.iter().find(|u| u["id"] == me).map(at).unwrap();
        let near = state["reach"].as_array().unwrap().iter().map(n).min_by(|a, b| far[*a as usize].total_cmp(&far[*b as usize]));
        if let Some(c) = near.filter(|c| far[*c as usize] < far[own as usize]) {
            self.press(&square(c));
        }
        let state = self.state();
        if state["phase"] == "you" && let Some(aim) = state["aims"].as_array().unwrap().first() {
            self.press(&square(n(&aim["at"])));
        } else {
            self.settle(&me);
        }
    }

    /// Plays the mission to its end, and checks each turn that what was shown is what happened.
    fn play(&mut self, careful: bool) -> Value {
        for _ in 0..25 {
            loop {
                let state = self.state();
                if state["phase"] != "you" {
                    break;
                }
                let units = state["units"].as_array().unwrap();
                let mine = |u: &&Value| is_goo(u) && u["done"] != true;
                let Some(next) = units.iter().find(mine) else {
                    self.press("end");
                    break;
                };
                if state["picked"] != next["id"] {
                    self.press(&square(at(next)));
                }
                if careful { self.think() } else { self.charge() }
            }
            let shown = self.state();
            if shown["phase"] == "foes" {
                self.foes_turn(&shown);
            }
            if self.state()["phase"] != "you" {
                break;
            }
        }
        self.state()
    }

    fn foes_turn(&mut self, shown: &Value) {
        // (Until they plan again, only what was shown can happen)
        while self.state()["queue"].as_array().is_some_and(|q| q.iter().any(|step| step[0] == "act")) {
            self.game.frame(0.05).unwrap(); common::moment(&self.game);
        }
        let after = self.state();
        let hearts = |state: &Value| -> HashMap<String, i64> { state["units"].as_array().unwrap().iter().map(|u| (u["id"].to_string(), n(&u["hp"]))).collect() };
        let (before, now) = (hearts(shown), hearts(&after));
        if after["phase"] == "foes" {
            for (id, hp) in &before {
                let less = n(&shown["losses"][id]);
                assert_eq!(now.get(id).copied().unwrap_or(0), (hp - less).max(0), "stage {}, turn {}: {id} had {hp} and was to lose {less}\n{}", shown["stage"], shown["turn"], shown["coming"]);
            }
        }
        self.wait();
        self.hush();
    }
}

/// What a squad has learned by a mission, with one lesson for each win, spread over everybody.
fn learned(stage: i64) -> Value {
    let lessons = [("you", "hearts"), ("tack", "hit"), ("pud", "hearts"), ("boing", "hearts"), ("you", "hit"), ("dither", "hit"), ("pud", "hit"), ("tack", "skill"), ("dither", "hearts"), ("squint", "hearts"), ("you", "skill"), ("tack", "hearts"), ("squint", "hit"), ("boing", "hit"), ("pud", "skill"), ("dither", "skill"), ("tack", "pace"), ("you", "pace"), ("pud", "hearts"), ("dither", "pace")];
    let mut known = vec!["you", "tack", "boing"];
    known.extend([("pud", 2), ("dither", 4), ("squint", 7)].iter().filter(|k| stage > k.1).map(|k| k.0));
    let mut grown = json!({});
    for (who, what) in lessons.iter().take(stage as usize - 1) {
        if grown[who].is_null() { grown[who] = json!({ "hearts": 0, "hit": 0, "pace": 0, "skill": 0 }); }
        grown[who][what] = json!(n(&grown[who][what]) + 1);
    }
    let team: &[&str] = if stage > 4 { &["you", "tack", "pud", "dither"] } else if stage > 2 { &["you", "tack", "pud"] } else { &["you", "tack", "boing"] };
    json!({ "known": known, "grown": grown, "team": team })
}

#[test]
fn a_careful_squad_wins_every_mission_and_a_charge_loses_most() {
    let ends = std::sync::Mutex::new(Vec::new());
    std::thread::scope(|all| {
        for stage in 1..=12 {
            // (A charge may win the first three)
            for careful in if stage < 4 { &[true][..] } else { &[true, false] } {
                let ends = &ends;
                all.spawn(move || {
                    let end = Squad::new(stage, learned(stage)).play(*careful);
                    ends.lock().unwrap().push((!*careful, stage, end));
                });
            }
        }
    });
    let mut ends = ends.into_inner().unwrap();
    ends.sort_by_key(|end| (end.0, end.1));
    for (charge, stage, end) in &ends {
        println!("{} {stage:2} {} {} stars, turn {} of {}, splatted {}", if *charge { "charge " } else { "careful" }, end["phase"], end["won"], end["turn"], end["par"], end["splatted"]);
    }
    let won = |charge: bool, from: i64| ends.iter().filter(|e| e.0 == charge && e.1 >= from && e.2["phase"] == "won").count();
    assert_eq!(won(false, 1), 12);
    assert!(won(true, 4) <= 2, "a charge won {} of the last nine", won(true, 4));
}

/// Missions without end can be won too, one after another, by a squad that has learned as much as it would have by then.
#[test]
fn made_missions_can_be_won() {
    let next = std::sync::atomic::AtomicI64::new(13);
    let lost = std::sync::Mutex::new(Vec::new());
    let count: i64 = std::env::var("COUNT").map_or(6, |c| c.parse().unwrap());
    std::thread::scope(|all| {
        for _ in 0..12 {
            all.spawn(|| loop {
                let stage = next.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                if stage >= 13 + count { break; }
                let end = Squad::new(stage, learned(stage)).play(true);
                println!("made {stage} {} ({} {}) {} tough {} foes: {} {} turn {} of {}, splatted {}", end["goal"], end["dare"], end["tally"], end["land_no"], end["tough"], end["phase"], end["won"], end["turn"], end["par"], end["splatted"]);
                if end["phase"] != "won" { lost.lock().unwrap().push(stage); }
            });
        }
    });
    let lost = lost.into_inner().unwrap();
    assert!(lost.is_empty(), "not won: {lost:?}");
}

/// A made mission has something extra to try, which is worth more drops, except to whoever steps back.
#[test]
fn a_dare_is_worth_six_more_drops() {
    let drops = |tally: i64, helped: bool| {
        let mut squad = Squad::new(16, learned(13));
        assert_eq!(squad.state()["dare"], "pair");
        // With nobody left to beat, the mission is won as the turn ends
        let units: Vec<Value> = squad.state()["units"].as_array().unwrap().iter().filter(|u| is_goo(u)).cloned().collect();
        squad.put(&json!({ "goal": "all", "dare": "tricks", "tally": tally, "helped": helped, "units": units, "coming": [], "later": [] }));
        squad.press("end");
        squad.wait();
        let end = squad.state();
        assert_eq!(end["phase"], "won");
        n(&end["got"]) - n(&end["won"])
    };
    assert_eq!((drops(4, false), drops(5, false), drops(5, true)), (10, 16, 10));
}

fn unit<'a>(state: &'a Value, kind: &str) -> Option<&'a Value> {
    state["units"].as_array().unwrap().iter().find(|u| u["kind"] == kind)
}

#[test]
fn a_walk_can_be_taken_back_until_something_is_done() {
    let mut squad = Squad::new(3, learned(3));
    let before = squad.state();
    squad.press("sq 3 8");
    assert_ne!(at(unit(&squad.state(), "you").unwrap()), at(unit(&before, "you").unwrap()));
    assert!(squad.has("back"));
    squad.press("back");
    let after = squad.state();
    assert_eq!((at(unit(&after, "you").unwrap()), &after["reach"], &after["coming"]), (at(unit(&before, "you").unwrap()), &before["reach"], &before["coming"]));
    assert!(!squad.has("back"));

    // A hit can't be taken back
    squad.put(&json!({ "units": before["units"].as_array().unwrap().iter().map(|u| { let mut u = u.clone(); if u["kind"] == "chomp" { u["x"] = json!(2); u["z"] = json!(7); u["hp"] = json!(4); } u }).collect::<Vec<_>>() }));
    squad.press("sq 2 8");
    let aim = squad.state()["aims"][0].clone();
    assert_eq!(n(&aim["hurt"]), 2);
    squad.press("sq 2 7");
    assert_eq!(n(&unit(&squad.state(), "chomp").unwrap()["hp"]), 2);
    assert!(!squad.has("back"));
}

#[test]
fn a_lost_mission_keeps_some_drops_and_never_blocks_the_way() {
    let mut squad = Squad::new(12, learned(12));
    for turn in 0..60 {
        if squad.state()["phase"] == "lost" { break; }
        assert!(turn < 59, "standing still held out against the King");
        squad.press("end");
        squad.wait();
    }
    let lost = squad.state();
    assert!(n(&lost["drops"]) > 0);
    assert_eq!((&lost["tired"], &lost["reached"], &lost["grown"]), (&json!([]), &json!(12), &learned(12)["grown"]));
    squad.press("on");
    squad.press("start");
    // (What was said isn't said again)
    let again = squad.state();
    assert_eq!(again["talk"], json!([]));
    assert_eq!((&again["phase"], n(&again["turn"])), (&json!("you"), 1));
    assert!(again["units"].as_array().unwrap().iter().filter(|u| is_goo(u)).all(|u| u["hp"] == u["most"]));
    // The missions before it are still there to play
    squad.press("map");
    squad.press("stop3");
    assert_eq!((&squad.state()["phase"], n(&squad.state()["stage"])), (&json!("camp"), 3));
}

/// A lost mission goes on from a turn before, and from one still earlier when it's lost again. That's worth one star, and losing over
/// and over pays nothing.
#[test]
fn a_lost_mission_can_step_back_a_turn_or_two() {
    let mut squad = Squad::new(12, learned(12));
    let mut turns = Vec::new();
    for _ in 0..2 {
        for turn in 0..60 {
            if squad.state()["phase"] == "lost" { break; }
            assert!(turn < 59, "standing still held out against the King");
            squad.press("end");
            squad.wait();
        }
        let lost = squad.state();
        squad.press("rewind");
        let state = squad.state();
        assert_eq!((&state["phase"], n(&state["drops"])), (&json!("you"), n(&lost["drops"]) - n(&lost["got"])));
        assert!(state["units"].as_array().unwrap().iter().any(is_goo));
        turns.push((n(&lost["turn"]), n(&state["turn"])));
    }
    let back: Vec<i64> = turns.iter().map(|t| t.0 - t.1).collect();
    assert!(back[0] > 0 && back[1] > back[0], "lost in and went on from: {turns:?}");
    squad.game.act(&json!(["set", { "units": squad.state()["units"].as_array().unwrap().iter().filter(|u| u["side"] != "foe").collect::<Vec<_>>(), "later": [] }])).unwrap();
    squad.press("end");
    squad.wait();
    assert_eq!((&squad.state()["phase"], &squad.state()["won"]), (&json!("won"), &json!(1)));
}

#[test]
fn a_splatted_goo_rests_for_a_mission_or_comes_with_half_its_hearts() {
    let mut more = learned(8);
    more["tired"] = json!(["you"]);
    more["team"] = json!(["you", "tack", "pud", "dither"]);
    let mut squad = Squad::new(8, more);
    assert!(unit(&squad.state(), "you").is_none(), "somebody else came along");
    squad.put(&json!({ "phase": "won", "won": 3 }));
    squad.press("again");
    squad.press("pick you");
    squad.press("start");
    let state = squad.state();
    let you = unit(&state, "you").expect("a tired goo can still come");
    assert_eq!((n(&you["hp"]), n(&you["most"])), (3, 6));
}

#[test]
fn standing_on_a_swirl_keeps_a_foe_away() {
    let play = |stand: bool| {
        let mut squad = Squad::new(1, learned(1));
        squad.press("end");
        squad.wait();
        if stand {
            let state = squad.state();
            squad.put(&json!({ "units": state["units"].as_array().unwrap().iter().map(|u| { let mut u = u.clone(); if u["kind"] == "boing" { u["x"] = json!(7); u["z"] = json!(3); u["hp"] = json!(50); } u }).collect::<Vec<_>>() }));
        }
        squad.press("end");
        squad.wait();
        squad.state()["units"].as_array().unwrap().iter().filter(|u| u["side"] == "foe").count()
    };
    assert_eq!((play(false), play(true)), (3, 2));
}

#[test]
fn a_game_saved_in_the_foes_turn_goes_on_the_same_way() {
    let mut squad = Squad::new(9, learned(9));
    for _ in 0..2 {
        squad.press("end");
        squad.wait();
    }
    squad.press("end");
    for _ in 0..12 { squad.game.frame(0.05).unwrap(); common::moment(&squad.game); }
    let saved = squad.game.save();
    let mut other = Squad { game: open("goo-tactics", 0, 1).unwrap() };
    assert!(other.game.restore(&saved).unwrap());
    other.game.key("m").unwrap();
    assert_eq!(other.state()["phase"], "map");
    other.press("close");
    squad.wait();
    other.wait();
    let (one, two) = (squad.state(), other.state());
    assert_eq!((&one["units"], &one["coming"], &one["turn"]), (&two["units"], &two["coming"], &two["turn"]));
}

#[test]
fn a_mission_can_be_played_with_keys_alone() {
    let mut game = open("goo-tactics", 0, 1).unwrap();
    game.key("Escape").unwrap();
    assert_eq!(game.focused_spot().as_deref(), Some("sq 2 8"));
    for key in ["ArrowRight", "ArrowUp", "ArrowUp", "Enter"] { game.key(key).unwrap(); game.key_up(key); }
    assert_eq!(at(unit(&game.state(), "you").unwrap()), 6 * WIDE + 3);
    game.key("Backspace").unwrap();
    assert_eq!(at(unit(&game.state(), "you").unwrap()), 8 * WIDE + 2);
    game.key("e").unwrap();
    let state = game.state();
    assert_eq!(state["picked"], unit(&state, "tack").unwrap()["id"]);
    game.key("n").unwrap();
    assert_eq!(game.state()["phase"], "foes");
}

/// Whoever knows none of the rules still can't stop the script, on any mission.
#[test]
fn every_mission_takes_any_input() {
    std::thread::scope(|all| {
        for stage in (1..=12).chain([14, 23, 60, 99]) {
            all.spawn(move || {
                let mut squad = Squad::new(stage, learned(stage));
                let mut random = fabric_engine_web::Random::new(stage as u64);
                for turn in 0..160 {
                    let spots = squad.game.spots().len();
                    let id = squad.game.spots()[random.below(spots)].id.clone();
                    let id = if random.below(4) == 0 && squad.has("end") { "end".to_string() } else { id };
                    squad.press(&id);
                    for _ in 0..random.below(20) { squad.game.frame(0.05).unwrap(); common::moment(&squad.game); }
                    squad.game.items(true).unwrap_or_else(|e| panic!("stage {stage}, turn {turn}, {id}: {e}"));
                }
            });
        }
    });
}

#[test]
#[ignore = "It only prints one mission"]
fn show_one() {
    let stage: i64 = std::env::var("STAGE").unwrap().parse().unwrap();
    let mut squad = Squad::new(stage, learned(stage));
    for _ in 0..25 {
        for _ in 0..8 {
            let state = squad.state();
            if state["phase"] != "you" { break; }
            let Some(next) = state["units"].as_array().unwrap().iter().find(|u| is_goo(u) && u["done"] != true).cloned() else { squad.press("end"); break; };
            if state["picked"] != next["id"] { squad.press(&square(at(&next))); }
            if std::env::var("CHARGE").is_ok() { squad.charge() } else { squad.think() }
        }
        let state = squad.state();
        println!("-- turn {} {} losses {}", state["turn"], state["phase"], state["losses"]);
        for u in state["units"].as_array().unwrap() { println!("   {:2} {:8} at {} {} hp {} plan {}", u["id"], u["kind"].as_str().unwrap(), u["x"], u["z"], u["hp"], u["plan"]); }
        if state["phase"] != "foes" { break; }
        squad.foes_turn(&state);
        if squad.state()["phase"] != "you" { println!("{} {}", squad.state()["phase"], squad.state()["won"]); break; }
    }
}

#[test]
#[ignore = "It only prints times"]
fn how_long() {
    let mut squad = Squad::new(12, learned(12));
    squad.press("end");
    squad.wait();
    let start = squad.state();
    let mut time = |name: &str, does: &mut dyn FnMut(&mut Squad)| {
        let began = std::time::Instant::now();
        for _ in 0..100 { does(&mut squad); }
        println!("{name}: {:?}", began.elapsed() / 100);
    };
    time("state", &mut |s| { s.state(); });
    time("put", &mut |s| s.put(&start));
    time("frame", &mut |s| { s.game.frame(0.016).unwrap(); common::moment(&s.game); });
    time("draw", &mut |s| { s.game.items(false).unwrap(); });
    let to = square(n(&start["reach"][3]));
    time("put, walk", &mut |s| { s.put(&start); s.press(&to); });
    time("put, skill", &mut |s| { s.put(&start); s.press("skill"); });
    time("worth", &mut |s| { std::hint::black_box((&s, worth(&start))); });
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-tactics", || {
        let mut squad = Squad::new(1, learned(1));
        squad.play(true);
        common::moment(&squad.game);
    });
}

/// A finger that comes down on the wrong square slides to the right one, and only that one counts.
#[test]
fn a_finger_slides_to_the_square_it_means() {
    let mut game = open("goo-tactics", 0, 3).unwrap();
    while game.spots().iter().any(|s| s.id == "skip") { press_spot(&mut game, "skip"); }
    if game.state()["phase"] == "camp" { press_spot(&mut game, "start"); }
    for _ in 0..200 {
        game.frame(0.05).unwrap();
        while game.spots().iter().any(|s| s.id == "skip") { press_spot(&mut game, "skip"); }
        if game.state()["phase"] == "you" { break; }
    }
    let state = game.state();
    let unit = state["units"].as_array().unwrap().iter().find(|u| u["side"] == "goo").unwrap().clone();
    let at = |id: &str| game.spots().iter().find(|s| s.id == id).unwrap().middle();
    let own = at(&format!("sq {} {}", unit["x"], unit["z"]));
    let (x, z) = (unit["x"].as_i64().unwrap(), unit["z"].as_i64().unwrap());
    let beside = at(&format!("sq {} {}", if x > 0 { x - 1 } else { x + 1 }, z));
    let picked = |game: &Player| game.state()["picked"] == unit["id"];
    if !picked(&game) {
        game.pointer(PointerPhase::Down, beside.0, beside.1).unwrap();
        game.pointer(PointerPhase::Move, own.0, own.1).unwrap();
        assert!(!picked(&game), "nothing counts before the finger lets go");
        game.pointer(PointerPhase::Up, own.0, own.1).unwrap();
    }
    assert!(picked(&game));
    let reach: Vec<i64> = game.state()["reach"].as_array().unwrap().iter().map(|c| c.as_i64().unwrap()).collect();
    let to = game.spots().iter().find(|s| s.id == format!("sq {} {}", reach[0] % 8, reach[0] / 8)).unwrap().middle();
    game.pointer(PointerPhase::Down, own.0, own.1).unwrap();
    game.pointer(PointerPhase::Move, to.0, to.1).unwrap();
    game.pointer(PointerPhase::Up, to.0, to.1).unwrap();
    let now = game.state()["units"].as_array().unwrap().iter().find(|u| u["id"] == unit["id"]).unwrap().clone();
    assert_eq!(now["z"].as_i64().unwrap() * 8 + now["x"].as_i64().unwrap(), reach[0]);
}
