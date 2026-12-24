//! Lost in the Goo Lands: every order the puzzles can be done in ends well, not only a few that were tried. The steps are
//! searched as the script follows them, and in every state there can be, the hinted step is played for real. Tapping at random
//! for a long time leaves nobody stuck, everything answers, and all the words fit.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};
use std::collections::{BTreeSet, HashMap, HashSet, VecDeque};
use std::sync::{Mutex, atomic::{AtomicUsize, Ordering}};

const ID: &str = "lost-in-the-goo-lands";

fn text(v: &Value) -> &str { v.as_str().unwrap_or("") }
fn list(v: &Value) -> Vec<String> { v.as_array().into_iter().flatten().map(|x| text(x).to_string()).collect() }
fn content() -> Value { serde_json::from_str::<Value>(&read(ID, "game.json")).unwrap()["content"].take() }
fn chapters(c: &Value) -> usize { c["chapters"].as_array().unwrap().len() }

/// What's done in a chapter, and what's in the bag.
#[derive(Clone, PartialEq, Eq, Hash, Debug)]
struct Now { done: BTreeSet<String>, bag: BTreeSet<String> }

impl Now {
    fn can(&self, step: &Value) -> bool {
        let used = [step["item"].as_str()].into_iter().flatten().map(String::from).chain(list(&step["mix"]));
        !self.done.contains(text(&step["id"])) && list(&step["needs"]).iter().all(|n| self.done.contains(n)) && used.into_iter().all(|i| self.bag.contains(&i))
    }
    fn after(&self, step: &Value) -> Self {
        let mut next = self.clone();
        for id in list(&step["takes"]) { assert!(next.bag.remove(&id), "{step} takes {id}, which isn't there"); }
        next.bag.extend(list(&step["gives"]));
        next.done.insert(text(&step["id"]).into());
        next.done.extend(list(&step["also"]));
        next
    }
}

/// Every state a chapter can be in, however it's played, and the bag it starts the next one with.
fn states(c: &Value, ch: usize, bag: &BTreeSet<String>) -> (Vec<Now>, BTreeSet<String>) {
    let steps = c[format!("steps {ch}")].as_array().unwrap();
    let mut found = HashSet::from([Now { done: BTreeSet::new(), bag: bag.clone() }]);
    let mut open: VecDeque<Now> = found.iter().cloned().collect();
    let mut ends: Vec<BTreeSet<String>> = Vec::new();
    while let Some(now) = open.pop_front() {
        let ways: Vec<_> = steps.iter().filter(|s| now.can(s)).collect();
        assert!(!ways.is_empty(), "chapter {ch}: stuck after {:?} with {:?}", now.done, now.bag);
        for step in ways {
            let next = now.after(step);
            if step["end"] == true { ends.push(next.bag); } else if found.insert(next.clone()) { open.push_back(next); }
        }
    }
    let wanted: HashSet<String> = c[format!("steps {}", ch + 1)].as_array().into_iter().flatten().flat_map(|s| list(&s["takes"])).collect();
    let kept: Vec<BTreeSet<String>> = ends.iter().map(|b| b.iter().filter(|i| wanted.contains(*i)).cloned().collect()).collect();
    assert!(kept.windows(2).all(|p| p[0] == p[1]), "chapter {ch} can end with different things to take along");
    let mut all: Vec<_> = found.into_iter().collect();
    all.sort_by_key(|n| (n.done.len(), format!("{:?}", n.done)));
    (all, kept[0].clone())
}

fn every_state(c: &Value) -> Vec<(usize, Vec<Now>)> {
    let mut bag = BTreeSet::new();
    (1..=chapters(c)).map(|ch| { let (all, next) = states(c, ch, &bag); bag = next; (ch, all) }).collect()
}

/// The answers that lead from a part of a talk to a step.
fn way(c: &Value, talk: &str, from: &str, step: &str, done: &HashSet<String>) -> Option<Vec<usize>> {
    let nodes = &c[format!("talk {talk}")]["nodes"];
    let mut open = VecDeque::from([(from.to_string(), Vec::new())]);
    let mut seen = HashSet::from([from.to_string()]);
    while let Some((node, path)) = open.pop_front() {
        let n = &nodes[&node];
        let mut go = |to: &str, path: Vec<usize>| if !to.is_empty() && seen.insert(to.into()) { open.push_back((to.into(), path)); };
        if n["asks"].is_null() { go(text(&n["next"]), path); continue; }
        for (i, a) in n["asks"].as_array().unwrap().iter().enumerate() {
            if !list(&a["needs"]).iter().all(|x| done.contains(x)) || a["unless"].as_str().is_some_and(|x| done.contains(x)) { continue; }
            let mut next = path.clone();
            next.push(i);
            if a["step"] == step { return Some(next); }
            if a["step"].is_null() { go(text(&a["next"]), next); }
        }
    }
    None
}

fn wait(game: &mut Player, seconds: f32) { game.act(&json!(["wait", seconds])).unwrap(); }

/// Closes whatever is open, so the scene can be tapped.
fn settle(game: &mut Player) {
    for _ in 0..200 {
        let s = game.state();
        let has = |game: &Player, id: &str| game.spots().iter().any(|spot| spot.id == id);
        if s["card"] != "" { if s["card"] == "end" { return; } press_spot(game, "card"); }
        else if s["sheet"] != "" { press_spot(game, "close"); }
        else if !s["talk"].as_array().unwrap().is_empty() {
            if has(game, "skip") { press_spot(game, "skip"); } else { wait(game, 0.3); game.key("Backspace").unwrap(); }
        }
        else if s["node"] != "" { let last = game.spots().last().unwrap().id.clone(); press_spot(game, &last); }
        else if s["held"] != "" { game.key("Backspace").unwrap(); }
        else { return; }
    }
    panic!("something never closes: {}", game.state());
}

/// Does a step by pressing what a player would.
fn perform(game: &mut Player, c: &Value, step: &Value) {
    settle(game);
    let id = text(&step["id"]);
    let at = text(&step["at"]);
    if let Some(scene) = step["scene"].as_str() && game.state()["scene"] != scene {
        press_spot(game, "map");
        press_spot(game, &format!("go {scene}"));
    }
    let kind = text(&step["kind"]);
    if kind == "mix" { for item in list(&step["mix"]) { press_spot(game, &format!("bag {item}")); } }
    if let Some(item) = step["item"].as_str() { press_spot(game, &format!("bag {item}")); }
    if kind != "mix" { press_spot(game, &format!("at {at}")); }
    match text(&step["panel"]) {
        "arms" | "dials" => {
            let (key, right) = if step["panel"] == "arms" { ("arms", [0, 1, 2]) } else { ("dials", [1, 2, 0]) };
            for (i, want) in right.iter().enumerate() { while game.state()[key][i] != *want && game.state()["sheet"] != "" { press_spot(game, &format!("turn {i}")); } }
        }
        "tune" => for n in [2, 4, 5, 3, 2, 1] { press_spot(game, &format!("note {n}")); },
        _ => {}
    }
    if kind == "ask" {
        for _ in 0..30 {
            let s = game.state();
            let done: HashSet<String> = list(&s["done"]).into_iter().collect();
            if done.contains(id) { break; }
            if !s["talk"].as_array().unwrap().is_empty() { wait(game, 0.3); let next = if game.spots().iter().any(|x| x.id == "skip") { "skip" } else { "next" }; press_spot(game, next); continue; }
            let (talk, node) = text(&s["node"]).split_once('/').unwrap_or_else(|| panic!("the talk ended before {id}"));
            let path = way(c, talk, node, id, &done).unwrap_or_else(|| panic!("no answers lead from {talk}/{node} to {id}"));
            press_spot(game, &format!("say {}", path[0]));
        }
    }
    let s = game.state();
    assert!(list(&s["done"]).iter().any(|d| d == id), "{id} wasn't done: {} {} {} {}", s["done"], s["scene"], s["talk"], s["bag"]);
}

/// The step the game's own hint is about.
fn hinted<'a>(c: &'a Value, game: &Player) -> &'a Value {
    let s = game.state();
    let done: HashSet<String> = list(&s["done"]).into_iter().collect();
    c[format!("steps {}", s["ch"])].as_array().unwrap().iter().find(|x| !done.contains(text(&x["id"])) && list(&x["needs"]).iter().all(|n| done.contains(n))).unwrap()
}

/// Every step of the chapters before.
fn before(c: &Value, ch: usize) -> Vec<String> { (1..ch).flat_map(|n| c[format!("steps {n}")].as_array().unwrap().iter().map(|s| text(&s["id"]).to_string())).collect() }

fn finish(game: &mut Player, c: &Value, reload: bool) {
    for turn in 0..150 {
        settle(game);
        if game.state()["card"] == "end" { return; }
        let step = hinted(c, game);
        // (Its three hints are there to be read, for nothing)
        if turn % 7 == 0 {
            press_spot(game, "hint");
            for n in 0..2 { if game.spots().iter().any(|s| s.id == "more") { press_spot(game, "more"); game.items(false).unwrap(); } else { assert!(n > 0 || game.state()["deep"][text(&step["id"])] == 2); } }
        }
        // (An item the step uses may come from a later one in the list, and never does)
        perform(game, c, step);
        if reload {
            let saved = game.save();
            let mut again = open(ID, 0, 1).unwrap();
            assert!(again.restore(&saved).unwrap());
            assert_eq!(again.state(), game.state());
            *game = again;
        }
    }
    panic!("it never ends: {}", game.state());
}

#[test]
fn the_whole_story_can_be_played_from_start_to_end_and_reopened_after_every_step() {
    let c = content();
    let mut game = open(ID, 0, 1).unwrap();
    finish(&mut game, &c, true);
    press_spot(&mut game, "card");
    assert_eq!(game.state()["card"], "");
    press_spot(&mut game, "at tag");
    press_spot(&mut game, "at king6");
    game.items(true).unwrap();
}

/// However the steps are done, there's always a next one, its hint is about something that can be done right then, and doing it
/// for real works. Since a step is never undone, that's a way to the end from anywhere.
#[test]
fn no_state_there_can_be_is_stuck_and_every_hint_works() {
    let c = content();
    let all: Vec<(usize, Now)> = every_state(&c).into_iter().flat_map(|(ch, list)| list.into_iter().map(move |n| (ch, n))).collect();
    println!("{} states", all.len());
    let next = AtomicUsize::new(0);
    let wrong = Mutex::new(Vec::new());
    std::thread::scope(|scope| for _ in 0..4 { scope.spawn(|| {
        let mut game = open(ID, 0, 1).unwrap();
        loop {
            let i = next.fetch_add(1, Ordering::Relaxed);
            let Some((ch, now)) = all.get(i) else { break };
            let start = &c["chapters"][ch - 1]["start"];
            let mut done = before(&c, *ch);
            done.extend(now.done.iter().cloned());
            game.act(&json!(["set", { "ch": ch, "scene": start, "done": done, "bag": now.bag, "talk": [], "node": "", "then": "", "card": "", "sheet": "", "held": "", "who": "", "soft": false, "arms": [2, 0, 1], "dials": [0, 0, 0], "notes": [] }])).unwrap();
            let step = hinted(&c, &game);
            if !now.can(step) { wrong.lock().unwrap().push(format!("chapter {ch}: the hint is for {} after {:?} with {:?}", step["id"], now.done, now.bag)); continue; }
            perform(&mut game, &c, step);
        }
    }); });
    let wrong = wrong.into_inner().unwrap();
    assert!(wrong.is_empty(), "{} of {}:\n{}", wrong.len(), all.len(), wrong[..wrong.len().min(5)].join("\n"));
}

/// Tapping about at random, for far longer than anybody would, always leaves a state the search knows, and a way to the end.
#[test]
fn random_tapping_never_spoils_it() {
    let c = content();
    let known: HashMap<usize, HashSet<Now>> = every_state(&c).into_iter().map(|(ch, all)| (ch, all.into_iter().collect())).collect();
    std::thread::scope(|scope| for seed in 1..=5 { let (c, known) = (&c, &known); scope.spawn(move || {
        let mut game = open(ID, 0, 1).unwrap();
        let mut random = Random::new(seed);
        // (Each begins in a chapter of its own)
        let at = seed as usize;
        let bag = known[&at].iter().find(|n| n.done.is_empty()).unwrap().bag.clone();
        game.act(&json!(["set", { "ch": at, "scene": c["chapters"][at - 1]["start"], "done": before(c, at), "bag": bag }])).unwrap();
        for turn in 0..2400 {
            if game.state()["card"] == "end" { break; }
            let spots = game.spots();
            let spot = &spots[random.below(spots.len())];
            let (id, (x, y)) = (spot.id.clone(), spot.middle());
            // (Skipping most talk, or it would only ever read)
            if id == "next" && random.below(3) > 0 { game.key("Backspace").unwrap(); } else { for phase in [PointerPhase::Down, PointerPhase::Up] { game.pointer(phase, x, y).unwrap_or_else(|e| panic!("{e} at {id} after {}", game.state())); } }
            if random.below(3) == 0 { wait(&mut game, 0.3); }
            // (Now and then it drags something from the bag onto anything)
            if random.below(4) == 0 {
                let bag: Vec<String> = game.spots().iter().filter(|s| s.drag).map(|s| s.id.clone()).collect();
                if !bag.is_empty() { let to = game.spots()[random.below(game.spots().len())].id.clone(); let from = &bag[random.below(bag.len())]; if *from != to { let _ = game.act(&json!(["carry", from, to])); } }
            }
            if turn % 50 == 0 {
                game.items(true).unwrap();
                let s = game.state();
                let ch = s["ch"].as_u64().unwrap() as usize;
                let old: HashSet<String> = before(c, ch).into_iter().collect();
                let now = Now { done: list(&s["done"]).into_iter().filter(|d| !old.contains(d)).collect(), bag: list(&s["bag"]).into_iter().collect() };
                assert!(known[&ch].contains(&now), "seed {seed}: {now:?} isn't a state it should have");
            }
        }
        println!("seed {seed} got to chapter {} with {} steps", game.state()["ch"], list(&game.state()["done"]).len());
        finish(&mut game, c, false);
    }); });
}

/// How wide words are at size 1, a little more than they are in Nunito.
fn wide(words: &str) -> f32 {
    words.chars().map(|ch| match ch { 'i' | 'l' | 'j' | '.' | ',' | '\'' | '!' | ':' | ';' | '|' => 0.27, ' ' | 'f' | 'r' | 't' | '(' | ')' | '-' => 0.37, 'm' | 'w' | 'M' | 'W' => 0.88, 'A'..='Z' => 0.69, _ => 0.57 }).sum()
}
/// How many lines words take in a width.
fn rows(words: &str, size: f32, w: f32) -> usize {
    let (mut n, mut at) = (1, 0.0);
    for word in words.split(' ') { let long = wide(word) * size; if at > 0.0 && at + 0.27 * size + long > w { n += 1; at = long; } else { at += long + if at > 0.0 { 0.27 * size } else { 0.0 }; } }
    n
}

#[test]
fn all_the_words_fit_and_every_step_has_its_hints() {
    let c = content();
    let mut wrong = Vec::new();
    let mut lines = Vec::new();
    let mut line = |of: String, words: &str| {
        let words = words.split_once(": ").filter(|(who, _)| !c["people"][*who].is_null()).map_or(words, |(_, w)| w).trim_start_matches("* ");
        // (Never smaller than 85% of its size)
        if words.is_empty() || rows(words, 0.052 * 0.85, 0.85) as f32 * 0.052 * 0.85 * 1.2 > 0.295 { lines.push(format!("{of}: {words}")); }
        if words.contains('{') || words.contains('—') { lines.push(format!("{of} has something left over: {words}")); }
    };
    let all = |v: &Value| -> Vec<String> { match v { Value::String(s) => vec![s.clone()], _ => v.as_array().into_iter().flatten().flat_map(|x| if x.is_string() { vec![text(x).to_string()] } else { list(x) }).collect() } };
    for (key, part) in c.as_object().unwrap() {
        if key.starts_with("words ") {
            let things: Vec<(&String, &Value)> = if key == "words you" { vec![(key, part)] } else { part.as_object().unwrap().iter().collect() };
            for (id, w) in things {
                let looks: Vec<String> = if key == "words you" { w["look"].as_array().unwrap().iter().flat_map(&all).collect() } else { all(&w["look"]) };
                for l in looks { line(format!("{key} {id}"), &l); }
                for (item, l) in w["no"].as_object().into_iter().flatten() { assert!(!c["items"][item].is_null(), "{key} {id} answers {item}, which isn't a thing"); line(format!("{key} {id} {item}"), text(l)); }
            }
        } else if key.starts_with("tell ") {
            for (id, t) in part.as_object().unwrap() { for k in ["says", "before", "not_yet"] { for l in all(&t[k]) { line(format!("{key} {id}"), &l); } } }
        } else if key.starts_with("talk ") {
            for (id, n) in part["nodes"].as_object().unwrap() { for l in all(&n["says"]) { line(format!("{key} {id}"), &l); } }
        } else if key == "pairs" { for (id, l) in part.as_object().unwrap() { line(id.clone(), text(l)); } }
        else if key == "chapters" { for ch in part.as_array().unwrap() { for l in all(&ch["intro"]) { line(key.clone(), &l); } } }
    }
    let longest = c["items"].as_object().unwrap().values().map(|i| text(&i["name"])).max_by_key(|n| n.len()).unwrap();
    for (id, i) in c["items"].as_object().unwrap() {
        for l in all(&i["no"]) { line(id.clone(), &l.replace("{thing}", "the heap of pebbles").replace("{Thing}", "The heap of pebbles")); }
        if rows(text(&i["look"]), 0.038 * 0.9, 0.88) > 2 { wrong.push(format!("{id} is described at length")); }
    }
    for (id, p) in c["people"].as_object().unwrap() { for l in all(&p["no"]) { line(id.clone(), &l.replace("{item}", longest).replace("{Item}", longest).replace("{ITEM}", &longest.to_uppercase())); } }
    wrong.append(&mut lines);
    for ch in 1..=chapters(&c) {
        for s in c[format!("steps {ch}")].as_array().unwrap() {
            let id = text(&s["id"]);
            let hints = list(&c[format!("tell {ch}")][id]["hint"]);
            if hints.len() != 3 { wrong.push(format!("{id} has {} hints", hints.len())); }
            for h in hints { if rows(&h, 0.041 * 0.85, 0.76) as f32 * 0.041 * 0.85 * 1.2 > 0.15 { wrong.push(format!("{id}'s hint is long: {h}")); } }
        }
    }
    for (key, talk) in c.as_object().unwrap().iter().filter(|(k, _)| k.starts_with("talk ")) {
        for (id, n) in talk["nodes"].as_object().unwrap() {
            let asks = n["asks"].as_array().map_or(0, Vec::len);
            if asks > 5 { wrong.push(format!("{key} {id} has {asks} answers")); }
            for a in n["asks"].as_array().into_iter().flatten() {
                if wide(text(&a["t"])) * 0.04 > 0.8 { wrong.push(format!("{key} {id}: a long answer, {}", a["t"])); }
                if a["next"].is_string() && talk["nodes"][text(&a["next"])].is_null() { wrong.push(format!("{key} {id} goes to {}, which isn't there", a["next"])); }
            }
        }
    }
    assert!(wrong.is_empty(), "\n{}", wrong.join("\n"));
}

/// Two things that can be in the bag at once always have an answer of their own when they're put together.
#[test]
fn every_two_things_have_something_to_say_to_each_other() {
    let c = content();
    let mut lacks = BTreeSet::new();
    let mut most = 0;
    for (ch, all) in every_state(&c) {
        let mixes: Vec<BTreeSet<String>> = c[format!("steps {ch}")].as_array().unwrap().iter().filter(|s| s["kind"] == "mix").map(|s| list(&s["mix"]).into_iter().collect()).collect();
        for now in all {
            most = most.max(now.bag.len());
            for a in &now.bag { for b in now.bag.iter().filter(|b| *b > a) {
                if !mixes.contains(&BTreeSet::from([a.clone(), b.clone()])) && c["pairs"][format!("{a}+{b}")].is_null() { lacks.insert(format!("{a}+{b}")); }
            } }
        }
    }
    println!("{most} things in the bag at most");
    assert!(lacks.is_empty(), "{lacks:?}");
}

/// Everything in every scene is in sight, apart from the rest, answers a tap, and answers anything from the bag.
#[test]
fn everything_answers() {
    let c = content();
    let mut wrong = Vec::new();
    for (ch, all) in every_state(&c) {
        let items: BTreeSet<String> = all.iter().flat_map(|n| n.bag.iter().cloned()).collect();
        for scene in list(&c["chapters"][ch - 1]["scenes"]) {
            let set = |game: &mut Player, bag: Vec<String>, done: Vec<String>| game.act(&json!(["set", { "ch": ch, "scene": scene, "done": done, "bag": bag, "talk": [], "node": "", "card": "", "sheet": "", "held": "", "who": "", "soft": false }])).unwrap();
            let done: Vec<String> = before(&c, ch + 1).into_iter().filter(|d| d != "the end").collect();
            let mut game = open(ID, 0, 1).unwrap();
            set(&mut game, vec![], done.clone());
            let spots: Vec<_> = game.spots().iter().filter(|s| s.id.starts_with("at ") && s.id != "at you").cloned().collect();
            for (i, a) in spots.iter().enumerate() {
                let (x, y) = a.middle();
                if !(0.02..0.98).contains(&x) || !(0.15..1.4).contains(&y) { wrong.push(format!("{scene}: {} is at {x:.2}, {y:.2}", a.id)); }
                for b in &spots[i + 1..] {
                    let over = ((a.x + a.w).min(b.x + b.w) - a.x.max(b.x)).max(0.0) * ((a.y + a.h).min(b.y + b.h) - a.y.max(b.y)).max(0.0);
                    if over > 0.3 * (a.w * a.h).min(b.w * b.h) { wrong.push(format!("{scene}: {} is over {} by {:.0}%", b.id, a.id, over / (a.w * a.h).min(b.w * b.h) * 100.0)); }
                }
            }
            for spot in spots.iter().map(|s| s.id.clone()).chain(["at you".to_string()]) {
                set(&mut game, vec![], done.clone());
                let was = game.state();
                press_spot(&mut game, &spot);
                let s = game.state();
                if s["talk"] == was["talk"] && s["scene"] == was["scene"] && s["sheet"] == was["sheet"] && s["card"] == was["card"] { wrong.push(format!("{scene}: {spot} says nothing")); }
                for item in &items {
                    set(&mut game, vec![item.clone()], done.clone());
                    press_spot(&mut game, &format!("bag {item}"));
                    press_spot(&mut game, &spot);
                    if game.state()["talk"].as_array().unwrap().is_empty() { wrong.push(format!("{scene}: {spot} has no answer to {item}")); }
                }
            }
        }
    }
    assert!(wrong.is_empty(), "\n{}", wrong.join("\n"));
}

/// With only keys: the first chapter's opening, a look around, and a hint.
#[test]
fn keys_alone_are_enough() {
    let mut game = open(ID, 0, 1).unwrap();
    game.key("Enter").unwrap();
    for _ in 0..4 { wait(&mut game, 0.3); game.key("Enter").unwrap(); }
    assert!(game.state()["talk"].as_array().unwrap().is_empty(), "{}", game.state()["talk"]);
    // Something funny is a tap away: any arrow, then Enter, and it's said something
    game.key("ArrowUp").unwrap();
    game.key("Enter").unwrap();
    let s = game.state();
    assert!(!s["talk"].as_array().unwrap().is_empty() || s["scene"] != "office" || s["sheet"] != "");
    settle(&mut game);
    game.key("h").unwrap();
    assert_eq!(game.state()["sheet"], "hint");
}
