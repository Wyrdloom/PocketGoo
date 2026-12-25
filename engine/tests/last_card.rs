//! Last Card: its rules, that a match always ends, that the goos only know what they can see, and that thinking pays.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};

// A card is its family times 20 and its kind: 0 to 8 for 1 to 9, 9 nap, 10 turnabout, 11 splash, 12 gift. 80 is Any Goo, 81 the Rainbow.
const NAP: i64 = 9;
const TURN: i64 = 10;
const SPLASH: i64 = 11;
const GIFT: i64 = 12;
const ANY: i64 = 80;
const RAINBOW: i64 = 81;
const LEAF: i64 = 20;

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}
fn has(game: &Player, id: &str) -> bool {
    game.spots().iter().any(|spot| spot.id == id)
}
fn hands(game: &Player) -> Vec<Vec<i64>> {
    serde_json::from_value(game.state()["hands"].clone()).unwrap()
}
/// A table with your turn, a leaf 5 on the heap, and quiet goos.
fn table(level: usize, hands: Value) -> Player {
    let mut game = open("last-card", level, 5).unwrap();
    set(&mut game, json!({ "hands": hands, "heap": [LEAF + 4], "family": 1, "turn": 0, "wait": 0.0, "phase": "play", "round": 2, "quip_left": 0.0 }));
    game
}
fn play(game: &mut Player, card: i64) {
    let at = hands(game)[0].iter().position(|c| *c == card).unwrap();
    press_spot(game, &format!("c{at}"));
}

#[test]
fn a_card_matches_its_family_its_number_or_goes_on_everything() {
    let start = json!([[4, 5, 25, NAP, ANY, 100], [1, 2, 3], [1, 2, 3], [1, 2, 3]]);
    for (card, fits) in [(5, false), (4, true), (25, true), (NAP, false)] {
        let mut game = table(2, start.clone());
        play(&mut game, card);
        assert_eq!(game.state()["heap"] == json!([LEAF + 4, card]), fits, "{card}");
        assert_eq!(game.state()["turn"], if fits { 1 } else { 0 });
    }
    // Any Goo asks which family is next, and can be taken back until it's told
    let mut game = table(2, start);
    play(&mut game, ANY);
    press_spot(&mut game, "back");
    assert_eq!(hands(&game)[0].len(), 6);
    play(&mut game, ANY);
    press_spot(&mut game, "f3");
    assert_eq!((game.state()["family"].clone(), game.state()["turn"].clone()), (json!(3), json!(1)));
}

#[test]
fn pictures_do_what_they_say() {
    let start = |card: i64| json!([[card, 5, 6], [1, 2, 3], [1, 2, 3], [1, 2, 3]]);
    let after = |level: usize, card: i64| {
        let mut game = table(level, if level == 2 { start(card) } else { json!([[card, 5, 6], [1, 2, 3]]) });
        play(&mut game, card);
        if card >= ANY { press_spot(&mut game, "f0"); }
        if card % 20 == GIFT { press_spot(&mut game, "c1"); }
        (game.state()["turn"].as_i64().unwrap(), hands(&game).iter().map(Vec::len).collect::<Vec<_>>(), hands(&game))
    };
    assert_eq!(after(2, LEAF + NAP).0, 2, "the next one naps");
    assert_eq!(after(2, LEAF + TURN).0, 3, "around the other way");
    assert_eq!(after(0, LEAF + TURN).0, 0, "with two at the table it comes straight back");
    assert_eq!((after(2, LEAF + SPLASH).0, after(2, LEAF + SPLASH).1), (2, vec![2, 5, 3, 3]));
    assert_eq!((after(2, RAINBOW).0, after(2, RAINBOW).1), (1, vec![2, 4, 4, 4]));
    let gift = after(2, LEAF + GIFT);
    assert_eq!((gift.0, gift.1), (1, vec![1, 4, 3, 3]));
    assert!(gift.2[1].contains(&6), "the card that was picked goes to the next player");
}

#[test]
fn forgetting_to_say_it_costs_a_card_and_goos_can_be_caught() {
    let two = || {
        let mut game = table(2, json!([[25, 5], [1, 2, 3], [1, 2, 3], [1, 2, 3]]));
        play(&mut game, 25);
        assert!(has(&game, "call"));
        game
    };
    let mut game = two();
    press_spot(&mut game, "call");
    assert_eq!(hands(&game)[0], [5]);
    let mut game = two();
    while game.state()["phase"] == "call" { game.frame(0.05).unwrap(); }
    assert_eq!(hands(&game)[0].len(), 2);
    // A goo that forgot, caught and not caught
    for caught in [true, false] {
        let mut game = table(2, json!([[25, 5, 6], [1, 2, 3], [1], [1, 2, 3]]));
        set(&mut game, json!({ "phase": "call", "card": 2, "called": false, "to_say": 2.0, "turn": 3 }));
        if caught { press_spot(&mut game, "catch"); } else { while game.state()["phase"] == "call" { game.frame(0.05).unwrap(); } }
        assert_eq!(hands(&game)[2].len(), if caught { 2 } else { 1 });
    }
}

/// Changing what's hidden changes nothing about what a goo does.
#[test]
fn goos_never_look_at_hidden_cards() {
    for seed in 1..30 {
        let choice = |others: Value, pile: Value| {
            let mut game = open("last-card", 2, seed).unwrap();
            let hand = [3, 9, 24, 31, 45, 62, 80, 51];
            let mut hands = others;
            hands[2] = json!(hand);
            set(&mut game, json!({ "hands": hands, "pile": pile, "heap": [LEAF + 4], "family": 1, "turn": 2, "wait": 0.0, "phase": "play", "round": 2 }));
            game.frame(0.02).unwrap();
            (game.state()["heap"].clone(), game.state()["family"].clone())
        };
        let a = choice(json!([[1, 2], [3, 4, 5], [], [6]]), json!([70, 71, 72, 1, 2, 3, 4]));
        let b = choice(json!([[25, 80], [61, 29, 31], [], [81]]), json!([25, 26, 27, 80, 180, 81, 31]));
        assert_eq!(a, b, "seed {seed}");
        assert!(a.0.as_array().unwrap().len() == 2, "it had cards that fit");
    }
}

/// Plays a whole match, and says who won it.
fn play_match(level: usize, seed: u64, careful: bool) -> i64 {
    let mut game = open("last-card", level, seed).unwrap();
    let mut random = Random::new(seed);
    for turn in 0..60_000 {
        if game.is_finished() {
            return game.state()["winner"].as_i64().unwrap();
        }
        let ids: Vec<String> = game.spots().iter().map(|spot| spot.id.clone()).collect();
        if ids.is_empty() {
            game.frame(0.1).unwrap();
            continue;
        }
        if turn == 500 {
            let saved = game.save();
            game = open("last-card", level, seed).unwrap();
            assert!(game.restore(&saved).unwrap());
            continue;
        }
        if !careful {
            // Anything at all, now and then too slowly
            if random.below(3) == 0 { game.frame(0.1).unwrap(); } else { press_spot(&mut game, &ids[random.below(ids.len())]); }
            continue;
        }
        let state = game.state();
        let hand = &hands(&game)[0];
        let many = |family: i64| hand.iter().filter(|card| **card % 100 / 20 == family).count();
        let labels: Vec<(String, String)> = game.spots().iter().map(|spot| (spot.id.clone(), spot.label.clone())).collect();
        let step = if let Some(id) = ["on", "call", "catch"].iter().find(|id| ids.contains(&id.to_string())) {
            id.to_string()
        } else if state["phase"] == "family" {
            format!("f{}", (0..4).max_by_key(|f| many(*f)).unwrap())
        } else if state["phase"] == "gift" {
            // The card of its smallest family
            format!("c{}", (0..hand.len()).min_by_key(|i| if hand[*i] % 100 >= ANY { 99 } else { many(hand[*i] % 100 / 20) }).unwrap())
        } else {
            let soon = state["hands"].as_array().unwrap()[1..].iter().any(|h| h.as_array().unwrap().len() < 3);
            labels
                .iter()
                .filter(|(_, label)| label.ends_with(", fits"))
                .max_by_key(|(id, _)| {
                    let card = hand[id[1..].parse::<usize>().unwrap()] % 100;
                    let kind = card % 20;
                    if card >= ANY { if soon && card == RAINBOW { 60 } else if hand.len() < 3 { 40 } else { 0 } } else { many(card / 20) as i64 * 3 + if kind > 8 { if soon { 50 } else { 5 } } else { 1 } }
                })
                .map_or_else(|| String::from(if ids.contains(&String::from("pile")) { "pile" } else { "keep" }), |(id, _)| id.clone())
        };
        press_spot(&mut game, &step);
    }
    panic!("level {level}, seed {seed} never ends: {}", game.state());
}

#[test]
fn every_match_ends_and_careful_play_wins_more() {
    let wins = |level: usize, careful: bool| -> usize {
        std::thread::scope(|scope| {
            let runs: Vec<_> = (0..4).map(|part| scope.spawn(move || (0..8).filter(|seed| play_match(level, part * 8 + seed + 1, careful) == 0).count())).collect();
            runs.into_iter().map(|run| run.join().unwrap()).sum()
        })
    };
    for level in 0..3 {
        let (good, bad) = (wins(level, true), wins(level, false));
        println!("level {level}: careful wins {good} of 32, careless {bad}");
        assert!(good >= bad + 6, "level {level}: {good} {bad}");
    }
}

#[test]
fn a_demo_plays_whole_matches_by_itself() {
    use fabric_engine_web::PointerPhase;
    // (Picked with one goo, and a demo still fills the table)
    let mut game = open("last-card", 0, 3).unwrap();
    game.set_demo(true);
    game.items(false).unwrap();
    let mut seen = std::collections::BTreeSet::new();
    let (mut frames, mut matches, mut was_over) = (0, 0, false);
    let all = ["yours", "goos", "pile", "family", "gift", "drawn", "kept", "called", "caught", "next round", "second match"];
    while !all.iter().all(|what| seen.contains(what)) {
        game.frame(0.05).unwrap();
        frames += 1;
        assert!(frames < 200_000, "not everything was shown: {seen:?} {}", game.state());
        if frames % 25 == 0 { game.items(false).unwrap(); }
        assert!(!game.pointer(PointerPhase::Down, 0.5, 0.95).unwrap() && !game.key("d").unwrap());
        assert!(!game.is_finished());
        let state = game.state();
        assert_eq!(state["hands"].as_array().unwrap().len(), 4);
        let pick = state["auto"]["pick"].as_str().unwrap_or("");
        if pick == "pile" { seen.insert("pile"); }
        if pick == "keep" { seen.insert("kept"); }
        if pick.starts_with('f') { seen.insert("family"); }
        match state["phase"].as_str().unwrap() {
            "play" => { seen.insert(if state["turn"] == 0 { "yours" } else { "goos" }); }
            "gift" => { seen.insert("gift"); }
            "drawn" if state["turn"] == 0 => { seen.insert("drawn"); }
            "call" if state["card"] == 0 && state["called"] == false => { seen.insert("called"); }
            "call" if state["card"] != 0 && state["called"] == false => { seen.insert("caught"); }
            "round" => { if state["over"] != true { seen.insert("next round"); } }
            _ => {}
        }
        let over = state["over"] == true;
        if over && !was_over { matches += 1; }
        if matches > 0 && !over { seen.insert("second match"); }
        was_over = over;
    }
    println!("{matches} matches in {frames} frames");
}
