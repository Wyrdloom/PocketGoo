//! Rhyme Time: every board falls into chains that can be linked, no two of its rhymes are near each other but the ones that are
//! meant to fool, guessing does worse than listening, and nothing gets stuck.

mod common;
use common::*;
use fabric_engine_web::Player;
use serde_json::{Value, json};
use std::collections::BTreeMap;

const LEVELS: i64 = 32;

fn enter(level: i64, tries: i64) -> Player {
    let mut game = open("rhyme-time", 0, 1).unwrap();
    game.act(&json!(["set", { "talk": [], "told": ["start", "land1", "land2", "land3", "end"], "tries": tries, "trek": map_of(level, (level.min(LEVELS) - 1) / 8) }])).unwrap();
    game.act(&json!(["spot", if level > LEVELS { "play".into() } else { format!("stop{level}") }])).unwrap();
    game
}
fn data() -> Value { serde_json::from_str::<Value>(&read("rhyme-time", "game.json")).unwrap()["content"].clone() }
fn ways(state: &Value) -> Vec<Vec<(usize, usize)>> { state["sets"].as_array().unwrap().iter().map(|s| s["at"].as_array().unwrap().iter().map(cell).collect()).collect() }
fn word(state: &Value, at: (usize, usize)) -> String { state["rows"][at.0][at.1].as_str().unwrap().to_string() }
fn touching(a: (usize, usize), b: (usize, usize)) -> bool { a != b && a.0.abs_diff(b.0) < 2 && a.1.abs_diff(b.1) < 2 }
fn tap(game: &mut Player, at: (usize, usize)) { press_cell(game, at.0, at.1); moment(game); }
fn stars(game: &Player) -> i64 { game.state()["trek"]["stars"].as_array().unwrap().last().unwrap().as_i64().unwrap() }

fn check(state: &Value, content: &Value, name: &str) {
    let mut seen = BTreeMap::new();
    for (set, way) in state["sets"].as_array().unwrap().iter().zip(ways(state)) {
        let key = set["key"].as_str().unwrap();
        assert!(way.len() >= 3, "{name}: only {} words for {key}", way.len());
        assert!(way.windows(2).all(|p| touching(p[0], p[1])), "{name}: {key} can't be linked");
        for at in way {
            let word = word(state, at);
            assert!(content["rhymes"][key]["words"].as_array().unwrap().iter().any(|w| *w == word.as_str()), "{name}: {word} isn't in {key}");
            assert!(seen.insert(word.clone(), key.to_string()).is_none(), "{name}: {word} is there twice");
        }
    }
    let all = state["rows"].as_array().unwrap().iter().flat_map(|r| r.as_array().unwrap()).filter(|w| *w != "").count();
    assert_eq!(all, seen.len() + usize::from(state["plan"]["loner"] == true), "{name}: words that belong to nothing");
    let keys: Vec<&str> = state["sets"].as_array().unwrap().iter().map(|s| s["key"].as_str().unwrap()).collect();
    let twins = content["twins"].as_array().unwrap();
    for a in &keys { for b in &keys {
        let near = content["rhymes"][a]["clash"].as_str().unwrap().contains(&format!(" {b} "));
        let meant = twins.iter().any(|t| (t[0] == *a && t[1] == *b) || (t[0] == *b && t[1] == *a));
        assert!(!near || meant, "{name}: {a} and {b} are too near");
    } }
}

#[test]
fn every_board_can_be_linked_and_wins() {
    let content = data();
    for level in (1..=LEVELS).chain((33..=100).step_by(3)) {
        for tries in [0, 7] {
            let mut game = enter(level, tries);
            let state = game.state();
            check(&state, &content, &format!("Level {level}"));
            for way in ways(&state) {
                // Half by sliding, half word by word
                if tries == 0 { drag(&mut game, &way); moment(&game); } else { for at in way { tap(&mut game, at); } }
            }
            assert_eq!((game.state()["phase"].clone(), stars(&game), game.state()["wrong"].clone()), (json!("read"), 3, json!(0)), "level {level}");
            for _ in 0..140 { game.frame(0.05).unwrap(); moment(&game); }
            assert_eq!(game.state()["phase"], "won");
        }
    }
}

#[test]
fn words_that_look_alike_share_the_boards_that_are_for_them() {
    let content = data();
    for level in 17..=LEVELS {
        let ending = content["levels"][level as usize - 1][3].as_str().unwrap().to_string();
        let state = enter(level, 3).state();
        let fooled = ways(&state).iter().filter(|w| w.iter().any(|at| word(&state, *at).ends_with(&ending))).count();
        assert!(fooled >= 2, "level {level} has nothing that looks alike");
    }
}

#[test]
fn guessing_does_worse_and_never_gets_stuck() {
    let mut turn = 5_u32;
    let mut roll = |n: usize| { turn = turn.wrapping_mul(1_103_515_245).wrapping_add(12345); (turn >> 16) as usize % n };
    let mut total = 0;
    for level in [2, 6, 11, 15, 20, 28] {
        let mut game = enter(level, 0);
        for _ in 0..2500 {
            if game.state()["phase"] != "play" { break; }
            tap(&mut game, (roll(6), roll(4)));
        }
        // Whatever was tried, the rest can still be linked
        for (i, way) in ways(&game.state()).into_iter().enumerate() {
            if game.state()["sets"][i]["done"] == 0 { game.key("Escape").unwrap(); if game.state()["trek"]["screen"] == "map" { game.key("Escape").unwrap(); } drag(&mut game, &way); moment(&game); }
        }
        assert_ne!(game.state()["phase"], "play", "level {level} is stuck");
        total += stars(&game);
    }
    assert!(total <= 8, "guessing gets {total} stars");
}

#[test]
fn a_part_of_a_chain_stays_and_a_wrong_link_costs_only_itself() {
    let mut game = enter(18, 0);
    let state = game.state();
    let all = ways(&state);
    let way = all.iter().find(|w| all.iter().any(|o| o != *w && o.iter().any(|at| touching(w[1], *at)))).unwrap().clone();
    let other = *all.iter().filter(|o| **o != way).flatten().find(|at| touching(way[1], **at)).unwrap();
    drag(&mut game, &way[..2]);
    assert_eq!(game.state()["chain"].as_array().unwrap().len(), 2);
    drag(&mut game, &[way[1], other]);
    assert_eq!((game.state()["chain"].as_array().unwrap().len(), game.state()["wrong"].clone()), (2, json!(1)));
    // Sliding back takes words off again, at no cost
    drag(&mut game, &[way[1], other, way[1], way[2]]);
    assert_eq!((game.state()["chain"].as_array().unwrap().len(), game.state()["wrong"].clone()), (3, json!(1)));
    game.key("Backspace").unwrap();
    assert_eq!(game.state()["chain"].as_array().unwrap().len(), 2);
    drag(&mut game, &way[1..]);
    assert_eq!(game.state()["done"], 1);
}

#[test]
fn hints_alone_finish_a_board() {
    let mut game = enter(24, 0);
    for _ in 0..5 {
        press_spot(&mut game, "hint");
        press_spot(&mut game, "hint");
        let state = game.state();
        let way = ways(&state)[state["tip"][0].as_u64().unwrap() as usize].clone();
        drag(&mut game, &way);
    }
    assert_eq!((game.state()["phase"].clone(), stars(&game)), (json!("read"), 1));
}

#[test]
fn a_controller_links_a_chain() {
    let mut game = enter(9, 0);
    let mut here = (0, 0);
    for way in ways(&game.state()) { for at in way {
        for (key, n) in [("ArrowDown", at.0 as i64 - here.0), ("ArrowUp", here.0 - at.0 as i64), ("ArrowRight", at.1 as i64 - here.1), ("ArrowLeft", here.1 - at.1 as i64)] {
            for _ in 0..n { game.key(key).unwrap(); game.key_up(key); }
        }
        here = (at.0 as i64, at.1 as i64);
        game.key("Enter").unwrap();
    } }
    assert_eq!(game.state()["phase"], "read");
}

#[test]
fn a_save_goes_on_and_each_day_is_the_same_for_all() {
    let mut game = enter(18, 1);
    let all = ways(&game.state());
    drag(&mut game, &all[0]);
    let mut again = open("rhyme-time", 0, 1).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    assert_eq!(again.state(), game.state());
    for way in &all[1..] { drag(&mut again, way); }
    assert_eq!(again.state()["phase"], "read");
    let today = |seed: u64, day: i64, book: Value| {
        let mut game = open("rhyme-time", 0, seed).unwrap();
        game.set_today(day);
        game.act(&json!(["set", { "talk": [], "book": book, "trek": map_of(3, 0) }])).unwrap();
        game.act(&json!(["spot", "today"])).unwrap();
        game.state()
    };
    let content = data();
    for day in 20_811..20_900 {
        let state = today(1, day, json!([]));
        check(&state, &content, &format!("Day {day}"));
        assert_eq!(state["rows"], today(99, day, json!(["at", "ore", "ish"]))["rows"]);
    }
    assert_ne!(today(1, 20_811, json!([]))["rows"], today(1, 20_812, json!([]))["rows"]);
}

#[test]
fn verses_gather_in_the_book() {
    let mut game = enter(5, 0);
    for way in ways(&game.state()) { drag(&mut game, &way); }
    assert_eq!(game.state()["book"].as_array().unwrap().len(), 3);
    game.act(&json!(["set", { "phase": "won" }])).unwrap();
    press_spot(&mut game, "map");
    press_spot(&mut game, "book");
    press_spot(&mut game, "on");
    assert_eq!(game.state()["book_at"], 1);
    assert!(game.spots().iter().all(|s| s.id != "on"));
    press_spot(&mut game, "shut");
    assert_eq!(game.state()["book_at"], -1);
}

/// Next on the end card opens the next level. (The book's "next page" has the same name, and once took the press)
#[test]
fn next_goes_to_the_next_level() {
    let mut game = enter(5, 0);
    for way in ways(&game.state()) { drag(&mut game, &way); }
    press_spot(&mut game, "read");
    press_spot(&mut game, "on");
    let state = game.state();
    assert_eq!((&state["trek"]["level"], &state["phase"], &state["done"]), (&json!(6), &json!("play"), &json!(0)));
}

/// Whatever is pressed while the last verse is read, the win stays.
#[test]
fn no_press_after_the_last_chain_loses_the_win() {
    keeps_its_wins("rhyme-time", || {
        let mut game = enter(2, 0);
        for way in ways(&game.state()) { drag(&mut game, &way); moment(&game); }
        for _ in 0..140 { game.frame(0.05).unwrap(); moment(&game); }
    });
}
