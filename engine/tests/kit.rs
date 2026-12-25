//! The puzzle makers: every puzzle has exactly one answer, and the same seed always makes the same one.

use fabric_engine_web::{Player, kit};
use serde_json::{Value, json};
use std::time::Instant;

const NONE: Value = Value::Null;

fn numbers(value: &Value) -> Vec<Vec<u8>> {
    serde_json::from_value(value.clone()).unwrap()
}

fn made(maker: &str, level: &Value, seed: u64) -> Value {
    let began = Instant::now();
    let puzzle = kit::make(maker, level, &NONE, "", seed).unwrap_or_else(|e| panic!("{maker} {level} seed {seed}: {e}"));
    assert_eq!(puzzle, kit::make(maker, level, &NONE, "", seed).unwrap(), "{maker} isn't the same twice");
    if std::env::var("TIMES").is_ok() {
        println!("{maker} {level} {seed}: {:?}", began.elapsed() / 2);
    }
    puzzle
}

#[test]
fn areas_have_one_solution() {
    for rows in 5..=9 {
        for seed in 0..8 {
            let puzzle = made("areas", &json!({ "rows": rows }), seed);
            let areas: Vec<Vec<usize>> = serde_json::from_value(puzzle["areas"].clone()).unwrap();
            let found = kit::area_solutions(&areas, 2);
            assert_eq!(found.len(), 1);
            assert_eq!(json!(found[0]), puzzle["solution"]);
        }
    }
}

#[test]
fn sudokus_have_one_solution() {
    for level in [json!({ "rows": 9, "clues": 38 }), json!({ "rows": 9, "clues": 25, "hard": true }), json!({ "rows": 6, "clues": 12 })] {
        for seed in 0..6 {
            let puzzle = made("sudoku", &level, seed);
            let found = kit::sudoku_solutions(&numbers(&puzzle["givens"]), 2);
            assert_eq!(found.len(), 1);
            assert_eq!(json!(found[0]), puzzle["solution"]);
        }
    }
}

#[test]
fn mine_fields_never_need_a_guess() {
    for level in [json!({ "rows": 9, "cols": 9, "mines": 10 }), json!({ "rows": 14, "cols": 10, "mines": 24 }), json!({ "rows": 18, "cols": 12, "mines": 40 })] {
        for seed in 0..5 {
            let puzzle = made("mines", &level, seed);
            let field: Vec<Vec<bool>> = serde_json::from_value(puzzle["mines"].clone()).unwrap();
            assert_eq!(field.iter().flatten().filter(|&&m| m).count() as u64, level["mines"].as_u64().unwrap());
            assert!(kit::can_clear(&field, ((puzzle["start"]["row"].as_u64().unwrap()) as usize, puzzle["start"]["col"].as_u64().unwrap() as usize)));
        }
    }
}

#[test]
fn rectangles_have_one_solution() {
    for size in 5..=8 {
        for seed in 0..5 {
            let puzzle = made("rectangles", &json!({ "rows": size, "cols": size }), seed);
            let at = |v: &Value| v.as_u64().unwrap() as usize;
            let clues: Vec<_> = puzzle["clues"].as_array().unwrap().iter().map(|c| (at(&c["row"]), at(&c["col"]), at(&c["size"]))).collect();
            assert_eq!(kit::rectangle_solutions(&vec![vec![false; size]; size], &clues, 2).len(), 1);
        }
    }
}

#[test]
fn paths_have_one_way_through() {
    for size in 5..=7 {
        for seed in 0..5 {
            let puzzle = made("path", &json!({ "rows": size, "cols": size, "stops": size + 2 }), seed);
            let stops: Vec<(usize, usize)> = serde_json::from_value(puzzle["stops"].clone()).unwrap();
            let walls: Vec<[usize; 4]> = serde_json::from_value(puzzle["walls"].clone()).unwrap();
            let walls: Vec<_> = walls.iter().map(|w| ((w[0], w[1]), (w[2], w[3]))).collect();
            let found = kit::path_solutions(size, size, &stops, &walls, 2).unwrap();
            assert_eq!(found.len(), 1);
            assert_eq!(json!(found[0]), puzzle["solution"]);
        }
    }
}

#[test]
fn every_pipe_joins_its_neighbors() {
    for seed in 0..10 {
        let puzzle = made("pipes", &json!({ "rows": 8, "cols": 6 }), seed);
        let pipes = numbers(&puzzle["solution"]);
        for r in 0..8 {
            for c in 0..6 {
                assert!(pipes[r][c] > 0);
                assert_eq!(pipes[r][c] & 2 != 0, c < 5 && pipes[r][c + 1] & 8 != 0);
                assert_eq!(pipes[r][c] & 4 != 0, r < 7 && pipes[r + 1][c] & 1 != 0);
            }
        }
    }
}

#[test]
fn merging_as_the_solution_says_leaves_one_number() {
    for blobs in [6, 10, 14] {
        for seed in 0..10 {
            let puzzle = made("merge", &json!({ "rows": 4, "cols": 4, "blobs": blobs }), seed);
            let mut board: Vec<Vec<u64>> = serde_json::from_value(puzzle["blobs"].clone()).unwrap();
            assert_eq!(board.iter().flatten().filter(|&&v| v > 0).count(), blobs, "seed {seed}");
            for step in serde_json::from_value::<Vec<[usize; 4]>>(puzzle["solution"].clone()).unwrap() {
                let [r, c, y, x] = step;
                assert_eq!(board[r][c], board[y][x]);
                assert_eq!(r.abs_diff(y) + c.abs_diff(x), 1);
                board[y][x] *= 2;
                board[r][c] = 0;
            }
            assert_eq!(board.iter().flatten().filter(|&&v| v > 0).count(), 1);
        }
    }
}

#[test]
fn a_ladders_steps_change_one_letter() {
    let content = json!({ "words": ["cat", "cot", "cog", "dog", "dot", "bat", "bag", "bog"] });
    let puzzle = kit::make("ladder", &json!({ "steps": 2 }), &content, "", 3).unwrap();
    let steps: Vec<String> = serde_json::from_value(puzzle["solution"].clone()).unwrap();
    assert_eq!(steps.len(), 3);
    assert!(steps.windows(2).all(|p| p[0].bytes().zip(p[1].bytes()).filter(|(a, b)| a != b).count() == 1));
}

#[test]
fn a_cipher_reads_back_as_the_quote() {
    let content = json!({ "quotes": [{ "text": "To be, or not to be", "by": "Hamlet" }] });
    let puzzle = kit::make("cipher", &json!({ "given": 2 }), &content, "", 3).unwrap();
    let hidden = puzzle["text"].as_str().unwrap();
    let read: String = hidden.chars().map(|c| puzzle["solution"].get(c.to_string()).and_then(Value::as_str).map_or(c.to_string(), String::from)).collect();
    assert_eq!(read, "TO BE, OR NOT TO BE");
    assert!(hidden.chars().zip(read.chars()).all(|(a, b)| !a.is_alphabetic() || a != b));
}

#[test]
fn stones_can_all_be_sunk_by_the_way_given() {
    for level in [json!({ "rows": 4, "cols": 4, "hops": 14, "high": 2 }), json!({ "rows": 5, "cols": 5, "hops": 24, "high": 3 }), json!({ "rows": 6, "cols": 6, "hops": 44, "high": 4 })] {
        for seed in 0..12 {
            let puzzle = made("stones", &level, seed);
            let mut heights = numbers(&puzzle["heights"]);
            let way: Vec<(usize, usize)> = serde_json::from_value(puzzle["solution"].clone()).unwrap();
            assert_eq!(json!(way[0]), puzzle["start"]);
            assert_eq!(way.len() as u64, level["hops"].as_u64().unwrap() + 1);
            for hop in way.windows(2) {
                let ((r, c), (to_r, to_c)) = (hop[0], hop[1]);
                assert_eq!(r.abs_diff(to_r) + c.abs_diff(to_c), 1);
                assert!((1..=heights[r][c] + 1).contains(&heights[to_r][to_c]), "{level} {seed}: a hop from {} to {}", heights[r][c], heights[to_r][to_c]);
                heights[r][c] -= 1;
            }
            assert_eq!(heights.iter().flatten().map(|&h| u32::from(h)).sum::<u32>(), 1);
        }
    }
}

#[test]
fn a_parking_lot_takes_as_many_slides_as_it_says() {
    #[derive(serde::Deserialize, Clone, Copy)]
    struct Car {
        row: usize,
        col: usize,
        len: usize,
        down: bool,
    }
    let fits = |cars: &[(usize, usize)], shape: &[Car], size: usize| {
        let mut full = vec![false; size * size];
        shape.iter().zip(cars).all(|(car, &(r, c))| (0..car.len).all(|i| {
            let (r, c) = if car.down { (r + i, c) } else { (r, c + i) };
            r < size && c < size && !std::mem::replace(&mut full[r * size + c], true)
        }))
    };
    for (level, seeds) in [(json!({ "rows": 6, "cars": 6, "moves": 3 }), 8), (json!({ "rows": 6, "cars": 10, "moves": 9 }), 3)] {
        for seed in 0..seeds {
            let puzzle = made("parking", &level, seed);
            let shape: Vec<Car> = serde_json::from_value(puzzle["cars"].clone()).unwrap();
            let least = puzzle["moves"].as_u64().unwrap();
            assert!(least >= level["moves"].as_u64().unwrap(), "{level} {seed}: only {least} slides");
            let start: Vec<(usize, usize)> = shape.iter().map(|car| (car.row, car.col)).collect();
            assert!(fits(&start, &shape, 6), "{level} {seed}: cars overlap");
            // (Solved again here, the plain way)
            let mut known = std::collections::HashSet::from([start.clone()]);
            let mut now = vec![start];
            let mut slides = 0;
            while !now.iter().any(|cars| cars[0].1 == 4) {
                let mut next = Vec::new();
                for cars in &now {
                    for i in 0..cars.len() {
                        for way in [-1_i32, 1] {
                            let mut moved = cars.clone();
                            loop {
                                let at = if shape[i].down { &mut moved[i].0 } else { &mut moved[i].1 };
                                let to = *at as i32 + way;
                                if to < 0 { break; }
                                *at = to as usize;
                                if !fits(&moved, &shape, 6) { break; }
                                if known.insert(moved.clone()) { next.push(moved.clone()); }
                            }
                        }
                    }
                }
                assert!(!next.is_empty(), "{level} {seed}: there's no way out");
                now = next;
                slides += 1;
            }
            assert_eq!(slides, least, "{level} {seed}");
        }
    }
}

/// A save has only its puzzle's seed, and a day's puzzle is everybody's, so however quickly lots are looked through, each seed
/// has to give the lot it always gave.
#[test]
fn a_parking_lots_seed_always_gives_the_same_lot() {
    let sizes = [(8, 4), (10, 9), (11, 14)];
    for (level, seed, moves, wanted) in [
        (0, 1, 7, "202 153d 442 122d 303d 142d 422 533"),
        (0, 2, 4, "202 102 122 143d 222d 303d 032 152d"),
        (0, 3, 7, "202 133d 042 142d 343d 522 253d 222d"),
        (1, 1, 9, "202 242d 152d 423 042 033d 012 303d 322 352d"),
        (1, 2, 12, "222 143d 302 402d 322 542 522 112d 442 422"),
        (1, 3, 10, "212 142d 032d 232d 343d 512 153d 022d 042 422"),
        (2, 1, 17, "222 032d 442d 333d 503 142d 103d 252d 012d 042 022d"),
        (2, 2, 15, "202 003 053d 043d 222d 442 422 302d 512 542 342"),
        (2, 3, 17, "212 143d 303 042 252d 422 412d 533 022d 442 032d"),
    ] {
        let (cars, least) = sizes[level];
        let puzzle = made("parking", &json!({ "rows": 6, "cols": 6, "cars": cars, "moves": least }), seed);
        let cars: Vec<_> = puzzle["cars"].as_array().unwrap().iter().map(|car| format!("{}{}{}{}", car["row"], car["col"], car["len"], if car["down"] == true { "d" } else { "" })).collect();
        assert_eq!((puzzle["moves"].as_i64(), cars.join(" ").as_str()), (Some(moves), wanted), "{level} {seed}");
    }
}

/// `narrowed` leaves the places that nothing said rules out, for things that are all in different ones.
#[test]
fn whats_said_of_things_narrows_down_where_they_are() {
    let script = r#"
        fn start(puzzle) {
            // Four rooms in a row: 0 is right of 1, 2 is beside 0, and 3 isn't in the first
            let right = [[0, 1, 2, 4], [2, 4, 8, 0]]; let beside = [[2, 5, 10, 4], [2, 5, 10, 4]];
            #{ sure: narrowed([15, 1, 15, 14], [[right, 0, 1], [beside, 2, 0]]), open: narrowed([15, 15], []), alone: narrowed([3, 3, 7], []) }
        }
        fn draw() { }
        fn finished() { false }
    "#;
    let game = Player::new(&json!({ "name": "Test", "background": "#ffffff" }).to_string(), script, 0, 1, "").unwrap();
    assert_eq!(game.state(), json!({ "sure": [2, 1, 4, 8], "open": [15, 15], "alone": [3, 3, 4] }));
}
