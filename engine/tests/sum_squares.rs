//! Sum Squares: the hints alone finish every board, each with a reason that holds, and mistakes are found and taken back.
//! That every board has one answer is checked in letters.rs, by trying every number.

mod common;
use common::*;
use fabric_engine_web::Player;
use serde_json::{Value, json};

fn list(value: &Value) -> Vec<i64> {
    value.as_array().unwrap().iter().map(|v| v.as_i64().unwrap()).collect()
}

/// Whether what a hint says about its line is so: what it still needs, from how many squares, and with which numbers.
fn check(game: &Player) {
    let state = game.state();
    let tip = &state["tip"];
    let (row, col) = (tip["row"].as_u64().unwrap() as usize, tip["col"].as_u64().unwrap() as usize);
    let number = tip["number"].as_i64().unwrap();
    assert_eq!(state["solution"][row][col], number, "a hint is wrong: {tip}");
    let size = state["size"].as_u64().unwrap() as usize;
    match tip["why"].as_str().unwrap() {
        "last" | "line" | "fit" => {
            let down = tip["down"] == true;
            let line: Vec<i64> = (0..size).map(|i| if down { &state["digits"][i][col] } else { &state["digits"][row][i] }.as_i64().unwrap()).collect();
            let goal = if down { &state["down"][col] } else { &state["across"][row] }.as_i64().unwrap();
            assert_eq!(tip["rest"], goal - line.iter().sum::<i64>());
            assert_eq!(tip["empty"], line.iter().filter(|d| **d == 0).count());
            assert!(list(&tip["numbers"]).contains(&number));
        }
        "both" => {
            let down = list(&tip["down_leaves"]);
            assert_eq!(list(&tip["across_leaves"]).into_iter().filter(|v| down.contains(v)).collect::<Vec<_>>(), [number]);
        }
        why => assert_eq!(why, "only"),
    }
}

#[test]
fn hints_alone_finish_every_board() {
    let mut seen = std::collections::BTreeMap::new();
    for (level, seeds) in [(0, 12), (1, 12), (2, 6), (3, 10), (4, 3)] {
        for seed in 0..seeds {
            let mut game = open("sum-squares", level, seed).unwrap();
            for _ in 0..40 {
                if game.is_finished() { break; }
                game.act(&json!(["spot", "hint"])).unwrap();
                check(&game);
                *seen.entry(game.state()["tip"]["why"].as_str().unwrap().to_string()).or_insert(0) += 1;
                game.act(&json!(["spot", "hint"])).unwrap();
            }
            assert!(game.is_finished(), "level {level}, seed {seed} isn't done by its hints");
        }
    }
    println!("{seen:?}");
    assert_eq!(seen.len(), 5, "a kind of hint never came up");
}

#[test]
fn a_mistake_is_found_and_taken_out() {
    let mut game = open("sum-squares", 1, 4).unwrap();
    let state = game.state();
    let (row, col) = (0..9).map(|i| (i / 3, i % 3)).find(|&(r, c)| state["givens"][r][c] == 0).unwrap();
    let given = state["givens"].as_array().unwrap().iter().flat_map(list).collect::<Vec<_>>();
    let wrong = (1..=9).find(|v| !given.contains(v) && state["solution"][row][col] != *v).unwrap();
    press_cell(&mut game, row, col);
    game.key(&wrong.to_string()).unwrap();
    assert_eq!(game.state()["digits"][row][col], wrong);
    // There was only one of it, so it can't be put anywhere else
    let (r2, c2) = (0..9).map(|i| (i / 3, i % 3)).find(|&(r, c)| state["givens"][r][c] == 0 && (r, c) != (row, col)).unwrap();
    press_cell(&mut game, r2, c2);
    game.key(&wrong.to_string()).unwrap();
    assert_eq!(game.state()["digits"][r2][c2], 0);
    game.act(&json!(["spot", "hint"])).unwrap();
    assert_eq!(game.state()["tip"]["why"], "mistake");
    game.act(&json!(["spot", "hint"])).unwrap();
    assert_eq!(game.state()["digits"][row][col], 0);
    // A note is a note, and the same number again takes it back out
    game.act(&json!(["spot", "notes"])).unwrap();
    game.key("5").unwrap();
    assert_eq!(game.state()["notes"][row][col], json!([5]));
    game.key("5").unwrap();
    assert_eq!(game.state()["notes"][row][col], json!([]));
}
