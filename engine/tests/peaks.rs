//! Peaks: its rules, that every scene can be won, and that thinking ahead pays.

mod common;
use common::{map_of, open, press_spot};
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};
use std::collections::HashSet;

const SCENES: i64 = 32;

/// A game at a scene, with its story told.
fn scene(level: i64) -> Player {
    let mut game = open("peaks", 0, 5).unwrap();
    let told: Vec<&str> = vec!["land0", "land1", "land2", "land3", "end", "far"];
    game.act(&json!(["set", { "told": told, "trek": map_of(level, (level - 1).clamp(0, 31) / 8) }])).unwrap();
    press_spot(&mut game, "play");
    assert_eq!(game.state()["trek"]["level"], level);
    game
}
fn list(value: &Value) -> Vec<i64> {
    value.as_array().unwrap().iter().map(|n| n.as_i64().unwrap()).collect()
}

/* ---- The rules once more, apart from the script's, and a player who looks ahead ---- */

struct Card {
    kind: char,
    rank: i64,
    under: u64,
}
struct Scene {
    cards: Vec<Card>,
    /// The next one last.
    pile: Vec<i64>,
    key: u64,
}
#[derive(Clone, Copy, PartialEq, Eq, Hash)]
struct At {
    gone: u64,
    hand: i64,
    pile: usize,
    run: u8,
}

fn read(state: &Value) -> (Scene, At) {
    let mut cards = Vec::new();
    let mut key = 0;
    for (i, card) in state["cards"].as_array().unwrap().iter().enumerate() {
        let kind = card[2].as_str().unwrap().chars().next().unwrap();
        if kind == 'k' {
            key |= 1 << i;
        }
        cards.push(Card { kind, rank: card[3].as_i64().unwrap() % 13, under: list(&card[4]).iter().fold(0, |sum, on| sum | 1 << on) });
    }
    let gone = list(&state["gone"]).iter().enumerate().fold(0, |sum, (i, gone)| sum | (*gone as u64) << i);
    let pile: Vec<i64> = list(&state["pile"]).iter().map(|card| card % 13).collect();
    let at = At { gone, hand: list(&state["hand"]).last().unwrap() % 13, pile: pile.len(), run: state["streak"].as_i64().unwrap().min(3) as u8 };
    (Scene { cards, pile, key }, at)
}

impl Scene {
    fn steps(&self, at: At) -> Vec<(String, At)> {
        let mut all = Vec::new();
        let open = |i: usize, card: &Card| at.gone >> i & 1 == 0 && at.gone & card.under == card.under && (card.kind != 'l' || at.gone & self.key == self.key);
        let only_ice = !self.cards.iter().enumerate().any(|(i, card)| card.kind != 'i' && open(i, card));
        for (i, card) in self.cards.iter().enumerate() {
            let by = (card.rank - at.hand).abs();
            if open(i, card) && (by == 1 || by == 12) && (card.kind != 'i' || at.run == 3 || only_ice) {
                all.push((format!("p{i}"), At { gone: at.gone | 1 << i, hand: card.rank, run: (at.run + 1).min(3), ..at }));
            }
        }
        if at.pile > 0 {
            all.push((String::from("pile"), At { hand: self.pile[at.pile - 1], pile: at.pile - 1, run: 0, ..at }));
        }
        all
    }

    /// A way to clear it, without any wild goos, looking at so many places at most.
    fn way(&self, at: At, most: usize) -> Option<Vec<String>> {
        let all = (1_u64 << self.cards.len()) - 1;
        let mut seen = HashSet::new();
        let mut line = vec![(at, 0, String::new())];
        let mut way: Vec<String> = Vec::new();
        while let Some((at, deep, step)) = line.pop() {
            way.truncate(deep);
            way.push(step);
            if at.gone == all {
                return Some(way.split_off(1));
            }
            if !seen.insert(at) {
                continue;
            }
            if seen.len() > most {
                return None;
            }
            for (step, to) in self.steps(at).into_iter().rev() {
                line.push((to, deep + 1, step));
            }
        }
        None
    }
}

#[test]
fn every_scene_can_be_won() {
    std::thread::scope(|scope| {
        for part in 0..4 {
            scope.spawn(move || {
                for level in (1..=SCENES + 48).filter(|level| level % 4 == part) {
                    let mut game = scene(level);
                    let state = game.state();
                    let (table, at) = read(&state);
                    // One deck, with no card twice
                    let mut cards: Vec<i64> = state["cards"].as_array().unwrap().iter().map(|card| card[3].as_i64().unwrap()).collect();
                    cards.extend(list(&state["pile"]));
                    cards.extend(list(&state["hand"]));
                    let count = cards.len();
                    cards.sort_unstable();
                    cards.dedup();
                    assert_eq!((cards.len(), cards.iter().all(|card| (0..52).contains(card))), (count, true), "scene {level}");
                    let way = table.way(at, 3_000_000).unwrap_or_else(|| panic!("scene {level} has no way"));
                    for step in way {
                        press_spot(&mut game, &step);
                    }
                    assert_eq!(game.state()["phase"], "won", "scene {level}");
                    assert_eq!(game.state()["trek"]["reached"], level + 1);
                }
            });
        }
    });
}

fn wait(game: &mut Player, until: impl Fn(&Value) -> bool) {
    for _ in 0..2000 {
        if until(&game.state()) {
            return;
        }
        game.frame(0.02).unwrap(); common::moment(&game);
    }
    panic!("it never came: {}", game.state());
}

/// Whoever follows the hints from the start always gets there, and the hints say so when there's no way.
#[test]
fn the_hints_lead_to_the_top() {
    std::thread::scope(|scope| {
        for part in 0..4 {
            scope.spawn(move || {
                for level in (1..=SCENES + 8).filter(|level| level % 4 == part && level % 3 != 0) {
                    let mut game = scene(level);
                    for turn in 0.. {
                        press_spot(&mut game, "hint");
                        wait(&mut game, |state| state["think"] == 0);
                        let note = game.state()["note"].as_str().unwrap().to_string();
                        if note.starts_with("No way") {
                            let (table, at) = read(&game.state());
                            panic!("scene {level} turn {turn}: {note}, and there is {:?} {}", table.way(at, 1_000_000), game.state());
                        }
                        let hint = game.state()["hint"].as_i64().unwrap();
                        press_spot(&mut game, &match hint { 100 => String::from("pile"), 101 => String::from("wild"), i => format!("p{i}") });
                        if game.state()["phase"] == "won" {
                            break;
                        }
                        assert!(turn < 90, "scene {level}");
                    }
                }
            });
        }
    });
}

/// Stars won with a way of choosing cards, taking five more whenever it runs out.
fn stars(level: i64, seed: u64, choose: impl Fn(&Player, &mut Random) -> String) -> i64 {
    let mut game = scene(level);
    let mut random = Random::new(seed);
    for _ in 0..600 {
        if game.state()["phase"] == "won" {
            return game.state()["won"].as_i64().unwrap();
        }
        let step = if game.spots().iter().any(|spot| spot.id == "more") { String::from("more") } else { choose(&game, &mut random) };
        press_spot(&mut game, &step);
    }
    panic!("scene {level} never ends: {}", game.state());
}

#[test]
fn looking_ahead_wins_more_stars_than_playing_anything_and_nobody_gets_stuck() {
    // Turns a card over whenever it feels like it, and plays the first that fits
    let careless = |game: &Player, random: &mut Random| {
        let state = game.state();
        let (table, at) = read(&state);
        let wild = list(&state["hand"]).last() == Some(&-1);
        let steps: Vec<String> = if wild { game.spots().iter().map(|spot| spot.id.clone()).filter(|id| id.starts_with('p') && id != "pile").collect() } else { table.steps(at).into_iter().map(|step| step.0).collect() };
        if steps.is_empty() { String::from(if at.pile > 0 { "pile" } else { "wild" }) } else { steps[random.below(steps.len())].clone() }
    };
    // Looks at the longest run from here, among the cards it can see
    fn longest(table: &Scene, at: At, deep: usize) -> usize {
        if deep == 0 { return 0; }
        table.steps(at).into_iter().filter(|step| step.0 != "pile").map(|step| 1 + longest(table, step.1, deep - 1)).max().unwrap_or(0)
    }
    let careful = |game: &Player, _: &mut Random| {
        let state = game.state();
        let (table, at) = read(&state);
        if list(&state["hand"]).last() == Some(&-1) {
            return game.spots().iter().map(|spot| spot.id.clone()).rfind(|id| id.starts_with('p') && id != "pile").unwrap();
        }
        let steps: Vec<_> = table.steps(at).into_iter().filter(|step| step.0 != "pile").collect();
        match steps.into_iter().max_by_key(|step| longest(&table, step.1, 7)) {
            Some(step) => step.0,
            None if state["wilds"].as_i64().unwrap() > 0 && (at.pile == 0 || state["streak"].as_i64().unwrap() > 3) => String::from("wild"),
            None => String::from("pile"),
        }
    };
    let (mut good, mut bad) = (0, 0);
    for level in (1..=SCENES + 8).step_by(2) {
        good += stars(level, 1, careful);
        bad += (1..=2).map(|seed| stars(level, seed, careless)).sum::<i64>();
    }
    println!("looking ahead {good} of 60, playing anything {} of 60", bad as f64 / 2.0);
    assert!(good * 2 > bad * 5 / 4, "{good} {bad}");
}

#[test]
fn cards_go_one_up_or_down_and_ice_and_locks_hold() {
    let mut game = scene(1);
    // An ace on top of nothing: a king and a 2 go on it. Then a card in ice, a locked one, and the key
    let cards = json!([[0, 0, "o", 12, []], [0, 2, "o", 14, []], [0, 4, "i", 28, []], [0, 6, "l", 2, []], [1, 8, "k", 16, []], [0, 8, "o", 5, [4]], [0, 10, "o", 1, []]]);
    game.act(&json!(["set", { "cards": cards, "gone": [0, 0, 0, 0, 0, 0, 0], "hand": [0], "pile": [40, 3], "streak": 0, "wilds": 0 }])).unwrap();
    let there = |game: &Player, id: &str| game.spots().iter().any(|spot| spot.id == id);
    assert!(!there(&game, "p3") && !there(&game, "p5"), "one is locked, and one is covered");
    press_spot(&mut game, "p0");
    press_spot(&mut game, "p1");
    assert_eq!(game.state()["hand"], json!([0, 12]), "a 2 doesn't go on a king");
    game.undo().unwrap();
    press_spot(&mut game, "p1");
    press_spot(&mut game, "p2");
    assert_eq!(game.state()["hand"], json!([0, 14]), "ice needs three in a row");
    game.act(&json!(["set", { "streak": 3 }])).unwrap();
    press_spot(&mut game, "p2");
    assert_eq!((game.state()["hand"].clone(), game.state()["streak"].clone()), (json!([0, 14, 28]), json!(4)));
    press_spot(&mut game, "p4");
    assert!(there(&game, "p3") && there(&game, "p5"), "the key opens the lock");
    // The sixth in a row brings a wild goo, which goes on anything
    press_spot(&mut game, "p3");
    assert_eq!(game.state()["wilds"], 1);
    press_spot(&mut game, "wild");
    press_spot(&mut game, "p5");
    assert_eq!(game.state()["hand"].as_array().unwrap().last(), Some(&json!(5)));
}

#[test]
fn running_out_gives_five_more_cards_that_fit_and_a_star_stays() {
    let mut game = scene(3);
    game.act(&json!(["set", { "cards": [[0, 0, "o", 6, []], [0, 2, "o", 7, []]], "gone": [0, 0], "hand": [0], "pile": [], "streak": 0, "wilds": 0 }])).unwrap();
    assert!(game.status().unwrap().status.starts_with("No card fits"));
    press_spot(&mut game, "more");
    press_spot(&mut game, "pile");
    let next = game.spots().iter().map(|spot| spot.id.clone()).find(|id| {
        let hand = list(&game.state()["hand"]).last().unwrap() % 13;
        id.len() == 2 && id.starts_with('p') && [1, 12].contains(&(game.state()["cards"][id[1..].parse::<usize>().unwrap()][3].as_i64().unwrap() % 13 - hand).abs())
    });
    press_spot(&mut game, &next.expect("the first of them fits"));
    let last = if game.state()["gone"][0] == 1 { "p1" } else { "p0" };
    press_spot(&mut game, last);
    assert_eq!((game.state()["phase"].clone(), game.state()["won"].clone()), (json!("won"), json!(1)));
    // Closed and opened again, the next scene is open
    let saved = game.save();
    let mut again = open("peaks", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    wait(&mut again, |state| state["wait"].as_f64().unwrap() <= 0.0);
    press_spot(&mut again, "on");
    assert_eq!((again.state()["trek"]["level"].clone(), again.state()["phase"].clone()), (json!(4), json!("play")));
}

#[test]
fn todays_scene_is_the_same_for_everybody() {
    let today = |seed: u64| {
        let mut game = open("peaks", 0, seed).unwrap();
        press_spot(&mut game, "today");
        (game.state()["cards"].clone(), game.state()["pile"].clone())
    };
    assert_eq!(today(1), today(2));
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("peaks", || {
        let mut game = scene(1);
        while game.state()["phase"] != "won" {
            press_spot(&mut game, "hint");
            wait(&mut game, |state| state["think"] == 0);
            let id = match game.state()["hint"].as_i64().unwrap() { 100 => String::from("pile"), 101 => String::from("wild"), i => format!("p{i}") };
            press_spot(&mut game, &id);
        }
        for _ in 0..40 { game.frame(0.05).unwrap(); common::moment(&game); }
    });
}

#[test]
fn a_demo_plays_by_itself() {
    let mut game = open("peaks", 0, 5).unwrap();
    // The player would open scene 9 next, which the demo would show second
    game.act(&json!(["set", { "trek": common::map_of(9, 1) }])).unwrap();
    game.set_demo(true);
    let (mut won, mut was, mut frames) = (vec![], false, 0);
    let (mut story, mut mapped, mut hinted, mut wild, mut first) = (false, false, false, false, 0);
    while won.len() < 3 {
        frames += 1;
        assert!(frames < 20_000, "it stopped going on after {won:?}: {}", game.state());
        game.frame(0.05).unwrap();
        if frames % 10 == 0 {
            common::calls_nobody_you(&mut game);
            game.scene().unwrap();
        }
        let state = game.state();
        if state["trek"]["screen"] == "play" {
            let level = state["trek"]["level"].as_i64().unwrap();
            assert!(level != 0 && level != 9, "it showed today's scene, or the player's next: {level}");
        }
        story |= state["talk"].as_array().is_some_and(|t| !t.is_empty());
        mapped |= state["trek"]["screen"] == "map";
        hinted |= state["think"].as_i64().unwrap() > 0;
        wild |= state["hand"].as_array().unwrap().iter().any(|c| c == -1);
        if first == 0 && state["gone"].as_array().unwrap().iter().any(|g| g == 1) { first = frames; }
        let done = state["phase"] == "won" && state["trek"]["screen"] == "play";
        if done && !was {
            won.push((state["trek"]["level"].as_i64().unwrap(), state["won"].as_i64().unwrap()));
        }
        was = done;
        assert!(!game.is_finished());
        assert!(!game.pointer(fabric_engine_web::PointerPhase::Down, 0.5, 0.5).unwrap());
    }
    println!("{won:?} {frames} frames, first card at {first}, wild {wild}");
    assert!(story && mapped && hinted, "story {story}, map {mapped}, hint {hinted}");
    assert!(first < 1000, "the first card came late");
    assert_eq!(won.iter().map(|w| w.0).collect::<Vec<_>>(), [1, 10, 13]);
    assert!(won.iter().all(|w| w.1 == 3), "it plays for three stars: {won:?}");
}
