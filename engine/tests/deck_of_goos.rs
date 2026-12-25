//! Deck of Goos: its rules, that every climb can be finished whatever happens on the way, and that thinking pays.

mod common;
use common::{open, press_spot, read};
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};
use std::sync::OnceLock;

fn content() -> &'static Value {
    static DATA: OnceLock<Value> = OnceLock::new();
    DATA.get_or_init(|| serde_json::from_str::<Value>(&read("deck-of-goos", "game.json")).unwrap()["content"].take())
}
fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}
fn ids(game: &Player) -> Vec<String> {
    game.spots().iter().map(|spot| spot.id.clone()).collect()
}
/// Lets everything that moves by itself happen.
fn settle(game: &mut Player) {
    for _ in 0..2_000 {
        let state = game.state();
        if state["mode"] != "battle" || state["b"]["phase"] == "you" {
            return;
        }
        game.frame(0.1).unwrap();
    }
    panic!("the foes' turn never ends: {}", game.state());
}
/// A battle with these foes, this hand, and nothing else in the deck.
fn battle(foes: Value, hand: &[&str]) -> Player {
    let mut game = open("deck-of-goos", 0, 3).unwrap();
    set(&mut game, json!({ "told": ["start", "battle", "fall", "king", "landing1", "landing2", "end"] }));
    press_spot(&mut game, "climb");
    set(&mut game, json!({ "doors": [{ "kind": "fight", "foes": foes, "gift": "none" }] }));
    press_spot(&mut game, "in0");
    let mut b = game.state()["b"].clone();
    b["hand"] = hand.iter().enumerate().map(|(n, card)| json!([card, 1, 100 + n])).collect();
    b["pile"] = json!([]);
    b["heap"] = json!([]);
    set(&mut game, json!({ "b": b }));
    game
}
fn change(game: &mut Player, edit: impl Fn(&mut Value)) {
    let mut b = game.state()["b"].clone();
    edit(&mut b);
    set(game, json!({ "b": b }));
}
fn play(game: &mut Player, at: usize) {
    press_spot(game, &format!("h{at}"));
    press_spot(game, "field");
}

#[test]
fn cards_do_what_they_say() {
    let mut game = battle(json!(["barrel"]), &["poke", "tickle", "bubble", "poke", "bump", "splat"]);
    let hp = |game: &Player| game.state()["b"]["foes"][0]["hp"].as_i64().unwrap();
    let full = hp(&game);
    play(&mut game, 0);
    assert_eq!(hp(&game), full - 6);
    play(&mut game, 0);
    assert_eq!(hp(&game), full - 12);
    // Tickled, it takes half as much again
    play(&mut game, 1);
    assert_eq!(hp(&game), full - 21);
    // Three drops are gone, so nothing more can be played
    play(&mut game, 0);
    assert_eq!(game.state()["b"]["hand"].as_array().unwrap().len(), 3);
    change(&mut game, |b| b["drops"] = json!(9));
    press_spot(&mut game, "field");
    assert_eq!(game.state()["b"]["you"]["bubble"], 5);
    play(&mut game, 0);
    assert_eq!(hp(&game), full - 28);
}

#[test]
fn two_alike_squish_once_a_turn_and_stay_big() {
    let mut game = battle(json!(["barrel"]), &["poke", "bubble", "poke", "poke", "poke"]);
    press_spot(&mut game, "h0");
    press_spot(&mut game, "h1");
    assert_eq!(game.state()["b"]["hand"].as_array().unwrap().len(), 5, "a poke and a bubble don't squish");
    press_spot(&mut game, "h0");
    press_spot(&mut game, "h2");
    assert_eq!(game.state()["b"]["hand"][1], json!(["poke", 2, 102]));
    // Only one squish a turn
    press_spot(&mut game, "h2");
    press_spot(&mut game, "h3");
    assert_eq!(game.state()["b"]["hand"].as_array().unwrap().len(), 4);
    let full = game.state()["b"]["foes"][0]["hp"].as_i64().unwrap();
    play(&mut game, 1);
    assert_eq!(game.state()["b"]["foes"][0]["hp"], full - 12);
    assert_eq!(game.state()["b"]["heap"][0], json!(["poke", 2, 102]), "it comes back as big as it was");
    assert_eq!(game.state()["run"]["deck"].as_array().unwrap().len(), 10, "and the deck itself is as it was");
}

#[test]
fn foes_do_what_their_signs_say() {
    for foe in ["drip", "crumb", "sock", "mop", "jar", "barrel", "rat", "clank", "candle", "curtain", "owl", "bat", "cook", "clock", "king"] {
        for turn in 0..6 {
            let mut game = battle(json!([foe]), &["bubble"]);
            let cycle = content()[format!("foe {foe}")]["cycle"].as_array().unwrap().clone();
            let plan = cycle[turn % cycle.len()].clone();
            change(&mut game, |b| { b["foes"][0]["plan"] = plan.clone(); b["you"]["tickle"] = json!(2); b["foes"][0]["sleepy"] = json!(turn % 2); });
            play(&mut game, 0);
            let before = game.state()["run"]["hp"].as_i64().unwrap();
            let shown: i64 = {
                // (What the sign over you says you'll lose)
                let hits: i64 = plan.as_array().unwrap().iter().filter(|p| p[0] == "hit").map(|p| {
                    let mut n = p[1].as_i64().unwrap();
                    if turn % 2 == 1 { n = n * 2 / 3; }
                    n * 3 / 2 * p.get(2).and_then(Value::as_i64).unwrap_or(1)
                }).sum();
                (hits - game.state()["b"]["you"]["bubble"].as_i64().unwrap()).max(0)
            };
            press_spot(&mut game, "end");
            let mut least = before;
            for _ in 0..12 { game.frame(0.05).unwrap(); least = least.min(game.state()["run"]["hp"].as_i64().unwrap()); }
            assert_eq!(before - least, shown, "{foe} {plan}");
        }
    }
}

#[test]
fn falling_keeps_the_deck_and_goes_back_to_the_landing() {
    let mut game = battle(json!(["king"]), &["poke"]);
    let mut run = game.state()["run"].clone();
    (run["hp"], run["floor"], run["coins"]) = (json!(1), json!(9), json!(50));
    set(&mut game, json!({ "run": run }));
    let (deck, charms) = (game.state()["run"]["deck"].clone(), game.state()["run"]["charms"].clone());
    change(&mut game, |b| b["foes"][0]["plan"] = json!([["hit", 20]]));
    change(&mut game, |b| b["you"]["bubble"] = json!(0));
    press_spot(&mut game, "end");
    settle(&mut game);
    let run = &game.state()["run"];
    assert_eq!((game.state()["mode"].clone(), run["floor"].clone(), run["coins"].clone(), run["hp"].clone(), run["most"].clone()), (json!("fallen"), json!(6), json!(25), json!(66), json!(66)));
    assert_eq!((run["deck"].clone(), run["charms"].clone()), (deck, charms));
    press_spot(&mut game, "up");
    assert_eq!(game.state()["mode"], "doors");
}

struct Climb {
    falls: i64,
    turns: i64,
    presses: usize,
    battles: usize,
    fell_at: Vec<i64>,
}

fn worth(card: &str, size: i64, state: &Value, foe: &Value, need: i64) -> f64 {
    let (name, better) = (card.trim_end_matches('+'), card.ends_with('+'));
    let d = &content()[format!("card {name}")];
    let times = 1 << (size - 1);
    let b = &state["b"];
    let many = b["foes"].as_array().unwrap().iter().filter(|f| f["hp"].as_i64().unwrap() > 0).count() as i64;
    let hp = foe["hp"].as_i64().unwrap() + foe["bubble"].as_i64().unwrap();
    let pep = b["you"]["pep"].as_i64().unwrap();
    let early = (hp as f64 / 25.0).min(3.0);
    let hit = |n: i64| { let n = if foe["tickle"].as_i64().unwrap() > 0 { n * 3 / 2 } else { n }; n.min(hp) as f64 + if n >= hp { 8.0 } else { 0.0 } };
    d[if better { "up" } else { "fx" }].as_array().unwrap().iter().map(|f| {
        let n = f[1].as_i64().unwrap_or(1) * times;
        match f[0].as_str().unwrap() {
            "hit" => hit((n + pep) * f.get(2).and_then(Value::as_i64).unwrap_or(1)),
            "all" => hit(n + pep) * many as f64,
            "bump" => hit(b["you"]["bubble"].as_i64().unwrap() * n + pep),
            "rush" => hit((b["played"].as_i64().unwrap() + 1) * n + pep),
            "party" => hit(b["squishes"].as_i64().unwrap() * n + pep),
            "bubble" => n.min(need.max(0)) as f64 * 1.15,
            "goop" => (n * 2).min(hp) as f64,
            "goopall" => ((n * 2).min(hp) * many) as f64,
            "tickle" | "tickleall" => 3.0,
            "sleepy" | "sleepyall" => if need > 0 { 4.0 } else { 1.0 },
            "pep" => n as f64 * 4.0 * early,
            "thorns" => n as f64 * 2.0 * early,
            "nest" => n as f64 * 1.8 * early,
            "mist" => n as f64 * 3.5 * early * many as f64,
            "spring" => 5.0 * early,
            "draw" => 3.0 * n as f64,
            "drops" => 12.0,
            "mend" => n as f64,
            "extra" | "twin" => 3.0,
            "sweep" => 0.5,
            _ => 0.0,
        }
    }).sum()
}
/// How good a card is to have.
fn rank(card: &str) -> i64 {
    let name = card.trim_end_matches('+');
    let base = ["grumble", "poke", "bubble", "breath", "tea", "coat", "bump", "quick", "hop", "shoo", "jump", "bop", "glue", "tickle", "dew", "slide", "scarf", "sprout", "roll", "spit", "splat", "bigbubble", "sneeze", "wrap", "laugh", "stew", "twin", "elbow", "party", "rush", "snowball", "pep", "flop", "mist", "spring", "mirror", "nest", "swamp", "fountain", "brave", "rain"].iter().position(|one| *one == name).unwrap_or(9) as i64;
    base * 2 + i64::from(card.ends_with('+')) * 6
}

/// Climbs until the King is beaten. `care` is 2 for thinking, 1 for playing any card there are drops for, and 0 for pressing anything.
fn climb(seed: u64, bag: i64, crown: i64, care: usize, most_falls: i64) -> (bool, Climb) {
    let mut game = open("deck-of-goos", 0, seed).unwrap();
    let mut random = Random::new(seed * 7 + 1);
    set(&mut game, json!({ "told": ["start", "battle", "fall", "king", "landing1", "landing2", "end"], "known": { "sparks": if bag > 0 { 90 } else { 0 }, "best": 0, "wins": 0, "crown": crown, "crown_at": crown, "bag": bag, "falls": 0 } }));
    press_spot(&mut game, "climb");
    let mut log = Climb { falls: 0, turns: 0, presses: 0, battles: 0, fell_at: vec![] };
    let mut floor = 1;
    loop {
        settle(&mut game);
        let state = game.state();
        log.presses += 1;
        assert!(log.presses < 40_000, "seed {seed} goes on forever: {state}");
        if log.presses == 60 {
            let saved = game.save();
            game = open("deck-of-goos", 0, seed).unwrap();
            assert!(game.restore(&saved).unwrap());
            assert_eq!(game.state(), state);
        }
        let mode = state["mode"].as_str().unwrap().to_string();
        let run = &state["run"];
        if mode == "won" { return (true, log); }
        if mode == "fallen" {
            log.falls += 1;
            log.fell_at.push(floor);
            if log.falls >= most_falls { return (false, log); }
            press_spot(&mut game, "up");
            continue;
        }
        floor = run["floor"].as_i64().unwrap();
        let all: Vec<String> = ids(&game).into_iter().filter(|id| !["deck", "shut", "leave"].contains(&id.as_str())).collect();
        if care == 0 || (care == 1 && mode != "battle") {
            press_spot(&mut game, &all[random.below(all.len())]);
            continue;
        }
        let share = run["hp"].as_f64().unwrap() / run["most"].as_f64().unwrap();
        let deck: Vec<String> = serde_json::from_value(run["deck"].clone()).unwrap();
        let kinds = || { let mut names: Vec<String> = vec![]; for card in &deck { if !names.contains(card) { names.push(card.clone()); } } names };
        let step = match mode.as_str() {
            "battle" => {
                let b = &state["b"];
                let hand: Vec<(String, i64)> = b["hand"].as_array().unwrap().iter().map(|c| (c[0].as_str().unwrap().into(), c[1].as_i64().unwrap())).collect();
                let cost = |card: &str| { let d = &content()[format!("card {}", card.trim_end_matches('+'))]; let up = card.ends_with('+') && !d["upcost"].is_null(); d[if up { "upcost" } else { "cost" }].as_i64().unwrap() };
                let drops = b["drops"].as_i64().unwrap();
                if care == 1 {
                    let can: Vec<usize> = (0..hand.len()).filter(|i| cost(&hand[*i].0) <= drops).collect();
                    if can.is_empty() { log.turns += 1; press_spot(&mut game, "end"); } else { play(&mut game, can[random.below(can.len())]); }
                    continue;
                }
                // Squish the pair that's worth most
                let pair = (0..hand.len()).flat_map(|i| (0..i).map(move |j| (i, j))).filter(|(i, j)| hand[*i] == hand[*j] && hand[*i].0 != "grumble" && hand[*i].1 < 5).max_by_key(|(i, _)| rank(&hand[*i].0) + hand[*i].1 * 20);
                if let (Some((i, j)), true) = (pair, b["squish_left"].as_i64().unwrap() > 0) {
                    if b["pick"].as_i64().unwrap() != i as i64 { press_spot(&mut game, &format!("h{i}")); }
                    press_spot(&mut game, &format!("h{j}"));
                    continue;
                }
                let foes = b["foes"].as_array().unwrap();
                let up: Vec<usize> = (0..foes.len()).filter(|i| foes[*i]["hp"].as_i64().unwrap() > 0).collect();
                let coming: i64 = up.iter().map(|i| {
                    let f = &foes[*i];
                    f["plan"].as_array().unwrap().iter().filter(|p| p[0] == "hit").map(|p| {
                        let mut n = p[1].as_i64().unwrap() + f["pep"].as_i64().unwrap();
                        if f["sleepy"].as_i64().unwrap() > 0 { n = n * 2 / 3; }
                        if b["you"]["tickle"].as_i64().unwrap() > 1 { n = n * 3 / 2; }
                        n * p.get(2).and_then(Value::as_i64).unwrap_or(1)
                    }).sum::<i64>()
                }).sum();
                let need = coming - b["you"]["bubble"].as_i64().unwrap();
                let at = *up.iter().min_by_key(|i| foes[**i]["hp"].as_i64().unwrap()).unwrap();
                let best = (0..hand.len()).filter(|i| cost(&hand[*i].0) <= drops).map(|i| (i, worth(&hand[i].0, hand[i].1, &state, &foes[at], need) / (cost(&hand[i].0) as f64).max(0.3))).filter(|(_, n)| *n > 0.2).max_by(|a, b| a.1.total_cmp(&b.1));
                match best {
                    Some((i, _)) => { if b["pick"].as_i64().unwrap() != i as i64 { press_spot(&mut game, &format!("h{i}")); } format!("e{at}") }
                    None => { log.turns += 1; String::from("end") }
                }
            }
            "doors" => {
                let doors = state["doors"].as_array().unwrap();
                let want = |kind: &str| match kind { "rest" => if share < 0.8 { 9 } else { 6 }, "hard" => if share > 0.75 { 8 } else { 0 }, "shop" => if run["coins"].as_i64().unwrap() > 75 { 7 } else { 1 }, "odd" => 5, _ => if share < 0.4 { 2 } else { 6 } };
                let at = (0..doors.len()).max_by_key(|i| want(doors[*i]["kind"].as_str().unwrap())).unwrap();
                if !doors[at]["foes"].is_null() { log.battles += 1; }
                format!("in{at}")
            }
            "prize" => {
                if all.contains(&String::from("charm0")) { String::from("charm0") } else {
                    let cards: Vec<String> = serde_json::from_value(state["prize"]["cards"].clone()).unwrap();
                    // (One it already has meets its like)
                    let at = (0..3).max_by_key(|i| rank(&cards[*i]) + i64::from(deck.contains(&cards[*i])) * 12).unwrap();
                    if rank(&cards[at]) > 20 && deck.len() < 22 { format!("take{at}") } else { String::from("pass") }
                }
            }
            "shop" => {
                let stall = state["stall"].as_array().unwrap();
                let can = |i: &usize| stall[*i]["sold"] == false && stall[*i]["price"].as_i64().unwrap() <= run["coins"].as_i64().unwrap();
                match (0..stall.len()).filter(can).find(|i| match stall[*i]["kind"].as_str().unwrap() { "charm" | "tidy" => true, "card" => rank(stall[*i]["id"].as_str().unwrap()) > 50, _ => share < 0.6 }) { Some(i) => format!("buy{i}"), None => String::from("on") }
            }
            "rest" => String::from(if share < 0.6 { "mend" } else { "better" }),
            "odd" => String::from("odd0"),
            "pick" => {
                let names = kinds();
                let what = state["pick"]["what"].as_str().unwrap();
                let at = (0..names.len()).filter(|i| what != "better" || !names[*i].ends_with('+')).max_by_key(|i| if what == "tidy" { -rank(&names[*i]) } else { rank(&names[*i]) });
                match at { Some(at) => { press_spot(&mut game, &format!("d{at}")); String::from("do") } None => String::from("back") }
            }
            _ => String::from("up"),
        };
        let step = if all.contains(&step) || step == "do" { step } else { all.last().unwrap().clone() };
        press_spot(&mut game, &step);
    }
}
fn climbs(count: u64, bag: i64, crown: i64, care: usize, most_falls: i64) -> Vec<(bool, Climb)> {
    std::thread::scope(|scope| {
        let runs: Vec<_> = (0..4).map(|part| scope.spawn(move || (0..count).filter(|n| n % 4 == part).map(|n| climb(n + 1, bag, crown, care, most_falls)).collect::<Vec<_>>())).collect();
        runs.into_iter().flat_map(|run| run.join().unwrap()).collect()
    })
}
fn tell(name: &str, all: &[(bool, Climb)]) -> f64 {
    let n = all.len() as f64;
    let mean = |f: &dyn Fn(&Climb) -> f64| all.iter().map(|(_, c)| f(c)).sum::<f64>() / n;
    let mut at = [0; 16];
    for (_, c) in all { for f in &c.fell_at { at[*f as usize] += 1; } }
    let falls = mean(&|c| c.falls as f64);
    println!("{name}: {} of {} home, {} without a fall, {falls:.1} falls, {:.1} battles, {:.0} turns, {:.0} presses, fell at {at:?}", all.iter().filter(|a| a.0).count(), all.len(), all.iter().filter(|a| a.1.falls == 0).count(), mean(&|c| c.battles as f64), mean(&|c| c.turns as f64), mean(&|c| c.presses as f64));
    falls
}

#[test]
fn every_climb_gets_to_the_king_and_thinking_falls_less() {
    let mut good = 0.0;
    for bag in 0..3 {
        let all = climbs(8, bag, 0, 2, 40);
        assert!(all.iter().all(|a| a.0));
        good += tell(&format!("careful, bag {bag}"), &all) / 3.0;
    }
    let any = climbs(4, 0, 0, 1, 60);
    let careless = tell("any card", &any);
    assert!(any.iter().all(|a| a.0), "even somebody who plays anything gets there");
    assert!(careless > good + 2.5, "careful {good} careless {careless}");
}

#[test]
#[ignore = "It only prints how hard it is"]
fn how_hard_it_is() {
    for bag in 0..3 { tell(&format!("bag {bag}"), &climbs(32, bag, 0, 2, 40)); }
    for crown in 0..=5 { tell(&format!("crown {crown}"), &climbs(32, 1, crown, 2, 40)); }
    tell("any card", &climbs(16, 0, 0, 1, 60));
    tell("any press", &climbs(8, 0, 0, 0, 60));
}

#[test]
fn a_climb_waits_while_you_are_home() {
    let mut game = open("deck-of-goos", 0, 5).unwrap();
    set(&mut game, json!({ "told": ["start"] }));
    press_spot(&mut game, "climb");
    let run = game.state()["run"].clone();
    for id in ["deck", "home", "book", "shut", "back"] {
        press_spot(&mut game, id);
    }
    assert_eq!((game.state()["mode"].clone(), game.state()["run"].clone()), (json!("doors"), run));
}

#[test]
fn cards_can_be_dragged_too() {
    let mut game = battle(json!(["crumb", "crumb"]), &["poke", "poke", "bubble"]);
    let hp = |game: &Player, at: usize| game.state()["b"]["foes"][at]["hp"].as_i64().unwrap();
    game.act(&json!(["carry", "h0", "h1"])).unwrap();
    assert_eq!(game.state()["b"]["hand"][0][1], 2, "onto its like, it squishes");
    let was = (hp(&game, 0), hp(&game, 1));
    game.act(&json!(["carry", "h0", "e1"])).unwrap();
    assert_eq!((hp(&game, 0), hp(&game, 1)), (was.0, was.1 - 12));
}

#[test]
fn a_demo_plays_by_itself() {
    let mut game = open("deck-of-goos", 0, 5).unwrap();
    game.set_demo(true);
    let (mut frames, mut battles, mut fighting) = (0, 0, false);
    let mut seen = std::collections::BTreeSet::new();
    while battles < 3 {
        frames += 1;
        assert!(frames < 20_000, "it stopped going on: {}", game.state());
        game.frame(0.05).unwrap();
        if frames % 10 == 0 {
            common::calls_nobody_you(&mut game);
            game.scene().unwrap();
        }
        let state = game.state();
        let mode = state["mode"].as_str().unwrap().to_string();
        if state["over_it"] != "" {
            seen.insert(state["over_it"].as_str().unwrap().to_string());
        }
        if state["b"]["squishes"].as_i64().is_some_and(|n| n > 0) {
            seen.insert("squish".into());
        }
        if fighting && mode != "battle" && mode != "home" {
            battles += 1;
        }
        fighting = mode == "battle";
        seen.insert(mode);
        assert!(!game.is_finished());
        assert!(!game.pointer(fabric_engine_web::PointerPhase::Down, 0.5, 0.5).unwrap());
    }
    println!("{frames} frames, {seen:?}");
    assert_eq!(game.state()["run"]["crown"], 5);
    for what in ["home", "book", "deck", "doors", "battle", "prize", "squish"] {
        assert!(seen.contains(what), "{what} was never shown: {seen:?}");
    }
}
