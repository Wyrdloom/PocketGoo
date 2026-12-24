//! Words linked on a board of letters, numbers that add up, and grids that come and go.

use fabric_engine_web::{Player, PointerPhase, Random, kit};
use serde_json::{Value, json};

const WORDS: &str = "cat\ncats\nact\ntaco\nquit\nquits\nsit\nzebra";

fn player(script: &str, pieces: Value) -> Player {
    let data = json!({ "name": "Test", "background": "#ffffff", "height": 1.0, "pieces": pieces, "words": true }).to_string();
    Player::new(&data, &format!("fn start(puzzle) {{ #{{ found: [], way: [], map: false }} }} fn draw() {{ }} fn finished() {{ false }} {script}"), 0, 1, WORDS).unwrap()
}

#[test]
fn words_are_found_where_letters_touch() {
    let mut game = player(
        r#"fn on_key(key) {
            let rows = [["C", "A", "O"], ["T", "", "C"], ["S", "QU", "IT"]];
            this.found = [];
            for w in find_words(rows, if key == "8" { 8 } else { 4 }, 3, 7) { this.found.push(w.word); }
            this.way = spell_word(rows, 8, "quit");
            true
        }"#,
        json!([]),
    );
    game.key("4").unwrap();
    assert_eq!(game.state()["found"], json!(["quit", "act"]), "A and T only touch at a corner");
    game.key("8").unwrap();
    // (CAT and CATS go through the corner between A and T, and QU and IT count as two letters each)
    assert_eq!(game.state()["found"], json!(["cats", "quit", "taco", "act", "cat"]));
    assert_eq!(game.state()["way"], json!([[2, 1], [2, 2]]));
}

#[test]
fn a_drag_goes_between_corners_when_only_middles_count() {
    let script = "fn on_drag(row, col, first) { if first { this.way = []; } this.way.push([row, col]); true }";
    let across = |near: f32| {
        let mut game = player(script, json!([{ "type": "grid", "x": 0.0, "y": 0.0, "w": 1.0, "h": 1.0, "rows": 4, "cols": 4, "near": near }]));
        game.pointer(PointerPhase::Down, 0.125, 0.125).unwrap();
        // (A finger that goes a little to one side of the corner)
        for i in 1..=40 {
            let part = i as f32 / 40.0;
            game.pointer(PointerPhase::Move, 0.125 + 0.25 * part, 0.125 + 0.25 * part * part).unwrap();
        }
        game.state()["way"].clone()
    };
    assert_eq!(across(0.0), json!([[0, 0], [0, 1], [1, 1]]));
    assert_eq!(across(0.7), json!([[0, 0], [1, 1]]));
}

#[test]
fn a_grid_can_be_away_for_a_while() {
    let script = r#"fn has_grid() { !this.map } fn spots() { if this.map { [#{ id: "a", x: 0.0, y: 0.0, w: 0.4, h: 0.4 }] } else { [] } }
        fn on_tap(row, col) { this.map = true; true } fn on_spot(id) { this.map = false; true }"#;
    let mut game = player(script, json!([{ "type": "grid", "x": 0.0, "y": 0.0, "w": 1.0, "h": 1.0, "rows": 2, "cols": 2 }]));
    assert!(game.board().is_some());
    game.key("Enter").unwrap();
    assert!(game.board().is_none() && game.state()["map"] == true);
    game.key("Enter").unwrap();
    assert!(game.board().is_some() && game.state()["map"] == false);
}

/// How many ways a board of sums can be filled, up to two, found by trying every number.
fn answers(board: &mut Vec<Vec<i64>>, puzzle: &Value, tray: &mut [i64], at: usize) -> usize {
    let (rows, cols) = (board.len(), board[0].len());
    if at == rows * cols { return 1; }
    let (r, c) = (at / cols, at % cols);
    let fixed = puzzle["givens"][r][c].as_i64().unwrap();
    let mut found = 0;
    for v in 1..=9 {
        if (fixed != 0 && v != fixed) || tray[v as usize] == 0 || board[r][..c].contains(&v) || (0..r).any(|r| board[r][c] == v) { continue; }
        let (across, down) = (board[r][..c].iter().sum::<i64>() + v, (0..r).map(|r| board[r][c]).sum::<i64>() + v);
        let (goal_across, goal_down) = (puzzle["across"][r].as_i64().unwrap(), puzzle["down"][c].as_i64().unwrap());
        if across > goal_across || down > goal_down || (c + 1 == cols && across != goal_across) || (r + 1 == rows && down != goal_down) { continue; }
        board[r][c] = v;
        tray[v as usize] -= 1;
        found += answers(board, puzzle, tray, at + 1);
        tray[v as usize] += 1;
        if found > 1 { break; }
    }
    board[r][c] = 0;
    found
}

#[test]
fn sums_have_one_answer() {
    for (size, seeds) in [(3, 60), (4, 40), (5, 6)] {
        let mut given = 0;
        for seed in 0..seeds {
            let puzzle = kit::make("sums", &json!({ "rows": size, "cols": size, "hard": seed % 2 == 0 }), &json!({}), "", Random::new(seed).next()).unwrap();
            let mut tray: Vec<i64> = serde_json::from_value(puzzle["tray"].clone()).unwrap();
            assert_eq!(answers(&mut vec![vec![0; size]; size], &puzzle, &mut tray, 0), 1, "size {size}, seed {seed}: {puzzle}");
            given += puzzle["givens"].as_array().unwrap().iter().flat_map(|row| row.as_array().unwrap()).filter(|v| **v != json!(0)).count();
        }
        println!("{size}: {:.1} given", given as f64 / seeds as f64);
    }
}
