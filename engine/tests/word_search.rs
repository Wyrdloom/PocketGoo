//! Word Search: the letters left over spell the note exactly, no word is there twice, nothing rude can be read, and guessing
//! does clearly worse than looking.

mod common;
use common::*;
use fabric_engine_web::Player;
use serde_json::{Value, json};
use std::collections::BTreeSet;

const LEVELS: i64 = 32;
const WAYS: [(i64, i64); 8] = [(0, 1), (1, 0), (1, 1), (-1, 1), (0, -1), (-1, 0), (1, -1), (-1, -1)];
const TOLD: [&str; 5] = ["start", "land1", "land2", "land3", "end"];

fn enter(level: i64, tries: i64) -> Player {
    let mut game = open("word-search", 0, 1).unwrap();
    game.act(&json!(["set", { "talk": [], "told": TOLD, "tries": tries, "trek": map_of(level, (level.min(LEVELS) - 1) / 8) }])).unwrap();
    game.act(&json!(["spot", if level > LEVELS { "play".into() } else { format!("stop{level}") }])).unwrap();
    game
}

fn letter(state: &Value, r: i64, c: i64) -> &str {
    if r < 0 || c < 0 { "" } else { state["rows"][r as usize][c as usize].as_str().unwrap_or("") }
}

/// Every place a word can be read, with both its ends, worked out without the game's help.
fn places(state: &Value, word: &str) -> Vec<((i64, i64), (i64, i64))> {
    let mut all = Vec::new();
    for r in 0..9 { for c in 0..8 { for (down, right) in WAYS {
        if word.chars().enumerate().all(|(i, l)| letter(state, r + down * i as i64, c + right * i as i64) == l.to_string()) {
            let n = word.len() as i64 - 1;
            all.push(((r, c), (r + down * n, c + right * n)));
        }
    } } }
    all
}

fn slide(game: &mut Player, (from, to): ((i64, i64), (i64, i64))) {
    drag(game, &[(from.0 as usize, from.1 as usize), (to.0 as usize, to.1 as usize)]);
    moment(game);
}

/// Checks a board, and gives how many tries it took to make.
fn check(state: &Value, name: &str) -> i64 {
    assert!(state["made_in"].as_i64().unwrap() < 24, "{name} couldn't be made");
    let words: Vec<&str> = state["words"].as_array().unwrap().iter().map(|w| w["w"].as_str().unwrap()).collect();
    assert!(words.len() >= 5 && words.len() <= 12, "{name} has {} words", words.len());
    let mut covered = BTreeSet::new();
    for word in &words {
        let found = places(state, word);
        assert_eq!(found.len(), 1, "{name}: {word} is there {} times", found.len());
        let (from, to) = found[0];
        let n = word.len() as i64 - 1;
        for i in 0..=n { covered.insert((from.0 + (to.0 - from.0) / n * i, from.1 + (to.1 - from.1) / n * i)); }
    }
    let mut left = String::new();
    for r in 0..9 { for c in 0..8 { if !covered.contains(&(r, c)) { left += letter(state, r, c); } } }
    assert_eq!(left, state["note"].as_str().unwrap().replace(' ', ""), "{name}: what's left isn't the note");
    let data: Value = serde_json::from_str(&read("word-search", "game.json")).unwrap();
    for hidden in data["content"]["hushed"].as_array().unwrap() {
        let plain: String = hidden.as_str().unwrap().bytes().map(|b| if b == b'A' { 'Z' } else { (b - 1) as char }).collect();
        assert!(places(state, &plain).is_empty(), "{name} has something rude in it");
    }
    state["made_in"].as_i64().unwrap()
}

/// Finds every word, after some wrong tries, and gives the stars.
fn play(game: &mut Player, wrong: usize) -> i64 {
    let state = game.state();
    let mut turn = 5_u32;
    let mut missed = 0;
    while missed < wrong {
        turn = turn.wrapping_mul(1_103_515_245).wrapping_add(12345);
        let (r, c, way) = ((turn >> 16) as i64 % 9, (turn >> 20) as i64 % 8, WAYS[(turn >> 24) as usize % 4]);
        let to = (r + way.0 * 3, c + way.1 * 3);
        if (0..4).any(|i| letter(&state, r + way.0 * i, c + way.1 * i).is_empty()) { continue; }
        slide(game, ((r, c), to));
        missed = game.state()["misses"].as_u64().unwrap() as usize;
    }
    for (i, word) in state["words"].as_array().unwrap().iter().enumerate() {
        // (A guess may have found one)
        if game.state()["words"][i]["got"] != 0 { continue; }
        let place = places(&state, word["w"].as_str().unwrap())[0];
        // (From either end)
        slide(game, if i % 2 == 0 { place } else { (place.1, place.0) });
        game.frame(0.05).unwrap();
        moment(game);
    }
    assert_eq!(game.state()["phase"], "read");
    for _ in 0..140 { game.frame(0.05).unwrap(); moment(game); }
    assert_eq!(game.state()["phase"], "won");
    game.state()["trek"]["stars"].as_array().unwrap().last().unwrap().as_i64().unwrap()
}

#[test]
fn every_board_spells_its_note_and_has_each_word_once() {
    let slowest = std::sync::Mutex::new(Vec::new());
    std::thread::scope(|scope| {
        for part in 0..3 {
            let slowest = &slowest;
            scope.spawn(move || {
                for level in (1..=LEVELS + 60).filter(|n| n % 3 == part) {
                    for tries in 0..2 {
                        let state = enter(level, tries * 7).state();
                        let took = check(&state, &format!("level {level}, try {tries}, {}", state["plan"]));
                        slowest.lock().unwrap().push(took);
                    }
                }
            });
        }
    });
    let mut all = slowest.into_inner().unwrap();
    all.sort_unstable();
    println!("made in {} tries mostly, and {} at most", all[all.len() / 2], all[all.len() - 1]);
}

#[test]
fn everybody_gets_the_same_good_board_each_day() {
    let mut game = open("word-search", 0, 1).unwrap();
    let mut other = open("word-search", 0, 99).unwrap();
    for day in 20_811..20_901 {
        let today = |game: &mut Player| {
            game.set_today(day);
            game.act(&json!(["set", { "talk": [], "told": TOLD, "trek": map_of(3, 0) }])).unwrap();
            game.act(&json!(["spot", "today"])).unwrap();
            game.state()
        };
        let state = today(&mut game);
        check(&state, &format!("day {day}"));
        if day % 30 == 0 { assert_eq!(state["rows"], today(&mut other)["rows"]); }
    }
}

#[test]
fn looking_wins_three_stars_and_guessing_one() {
    for level in [1, 6, 12, 20, 32, 40] {
        assert_eq!(play(&mut enter(level, 1), 0), 3);
        assert_eq!(play(&mut enter(level, 1), 8), 2);
        assert_eq!(play(&mut enter(level, 1), 30), 1);
    }
}

#[test]
fn hints_show_a_word_and_lead_to_the_end() {
    let mut game = enter(22, 1);
    let state = game.state();
    for n in 1..=state["words"].as_array().unwrap().len() {
        press_spot(&mut game, "hint");
        press_spot(&mut game, "hint");
        let tip = game.state()["tip"][0].as_u64().unwrap() as usize;
        slide(&mut game, places(&state, state["words"][tip]["w"].as_str().unwrap())[0]);
        assert_eq!(game.state()["found"], n);
    }
    assert_eq!(game.state()["trek"]["stars"].as_array().unwrap().last().unwrap(), 1);
}

#[test]
fn taps_and_keys_find_words_too() {
    let mut game = enter(9, 1);
    let state = game.state();
    let place = |i: usize| places(&state, state["words"][i]["w"].as_str().unwrap())[0];
    let (from, to) = place(0);
    press_cell(&mut game, from.0 as usize, from.1 as usize);
    press_cell(&mut game, to.0 as usize, to.1 as usize);
    assert_eq!(game.state()["found"], 1);
    // With the arrow keys and Enter alone
    let go = |game: &mut Player, at: (i64, i64), to: (i64, i64)| {
        for (key, n) in [("ArrowDown", to.0 - at.0), ("ArrowUp", at.0 - to.0), ("ArrowRight", to.1 - at.1), ("ArrowLeft", at.1 - to.1)] {
            for _ in 0..n { game.key(key).unwrap(); game.key_up(key); }
        }
        game.key("Enter").unwrap();
    };
    let last = to;
    let (from, to) = place(1);
    go(&mut game, last, from);
    assert_eq!(game.state()["from"], json!([from.0, from.1]));
    go(&mut game, from, to);
    assert_eq!(game.state()["found"], 2);
    // One that was found is no wrong try, and neither is letting go
    slide(&mut game, (from, to));
    press_cell(&mut game, from.0 as usize, from.1 as usize);
    game.key("Backspace").unwrap();
    assert_eq!((game.state()["misses"].clone(), game.state()["from"].clone()), (json!(0), Value::Null));
    let saved = game.save();
    let mut again = open("word-search", 0, 1).unwrap();
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state(), game.state());
}

/// Whatever is pressed between the last word and the end card, the win stays.
#[test]
fn no_press_after_the_last_word_loses_the_win() {
    keeps_its_wins("word-search", || { play(&mut enter(3, 1), 0); });
}
