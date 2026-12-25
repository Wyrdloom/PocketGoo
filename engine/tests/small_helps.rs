//! Small helps in the simple games: a letter taken back, a draw offered, a tap that just missed, and words in either spelling.

mod common;
use common::{open, press_cell, press_spot};
use serde_json::{Value, json};

fn number(value: &Value) -> usize { value.as_u64().unwrap() as usize }

/// A letter of a word in the making can be tapped to go back, without losing the rest.
#[test]
fn a_tap_on_a_words_letter_takes_it_back() {
    let mut game = open("five-letters", 0, 4).unwrap();
    press_spot(&mut game, "more");
    for letter in "gryey".chars() { press_spot(&mut game, &letter.to_uppercase().to_string()); }
    press_spot(&mut game, "typed2");
    assert_eq!(game.state()["typed"], "GREY");
    press_spot(&mut game, "typed3");
    assert_eq!(game.state()["typed"], "GRE");

    let mut game = open("letter-trail", 0, 7).unwrap();
    let cells: Vec<(usize, usize)> = game.state()["words"][0]["cells"].as_array().unwrap().iter().map(|c| (number(&c[0]), number(&c[1]))).collect();
    for &(row, col) in &cells[..cells.len() - 1] { press_cell(&mut game, row, col); }
    press_cell(&mut game, cells[0].0, cells[0].1);
    assert_eq!(game.state()["trail"], json!([[cells[0].0, cells[0].1]]));
    for &(row, col) in &cells[1..] { press_cell(&mut game, row, col); }
    assert_eq!(game.state()["found"], json!([0]));

    let mut game = open("goo-speller", 0, 7).unwrap();
    game.act(&json!(["set", { "talk": [], "told": ["start", "land1", "land2", "land3", "end"], "trek": { "screen": "map", "page": 0, "level": 1, "reached": 2, "stars": [], "day": 0 } }])).unwrap();
    press_spot(&mut game, "play");
    for (row, col) in [(0, 0), (0, 1), (1, 1), (1, 2)] { press_cell(&mut game, row, col); }
    press_cell(&mut game, 0, 1);
    assert_eq!(game.state()["way"], json!([[0, 0], [0, 1]]));
}

/// In Unscramble too, and it takes a word its save didn't know yet.
#[test]
fn unscramble_takes_letters_back_and_every_word_thats_known() {
    let mut game = open("unscramble", 0, 2).unwrap();
    game.act(&json!(["set", { "letters": ["Y", "R", "G", "E", "S"], "words": ["yes"], "full": "greys", "goal": 5 }])).unwrap();
    for i in [2, 1, 4, 3, 0] { press_spot(&mut game, &i.to_string()); }
    press_spot(&mut game, "4");
    assert_eq!(game.state()["picked"], json!([2, 1, 3, 0]));
    press_spot(&mut game, "enter");
    assert_eq!(game.state()["found"], json!(["GREY"]));
    // (What isn't a word is still told apart)
    for i in [2, 1, 0] { press_spot(&mut game, &i.to_string()); }
    press_spot(&mut game, "enter");
    assert_eq!(game.state()["found"], json!(["GREY"]));
}

/// Ordinary words are known, in American and British spelling.
#[test]
fn ordinary_words_are_known_in_either_spelling() {
    let words = common::read(".", "words.txt");
    let known: std::collections::HashSet<&str> = words.lines().collect();
    for word in ["gray", "grey", "color", "colour", "theater", "theatre", "meter", "metre", "ramen", "arsenal", "amongst", "donut", "vlog"] { assert!(known.contains(word), "{word}"); }
    assert!(words.lines().is_sorted());
}

/// Kings that only chase each other are offered a draw, and never before.
#[test]
fn checkers_offers_a_draw_when_only_kings_move() {
    let mut game = open("checkers", 3, 1).unwrap();
    assert!(game.spots().iter().all(|s| s.id != "draw"));
    let mut board = vec![vec![0; 8]; 8];
    board[7][0] = 3;
    board[0][7] = 4;
    game.act(&json!(["set", { "board": board }])).unwrap();
    // (Each goes back and forth in its corner)
    let ways = [[(7, 0), (6, 1)], [(0, 7), (1, 6)]];
    for turn in 0..20 {
        assert!(game.spots().iter().all(|s| s.id != "draw"), "after {turn}");
        let way = ways[turn % 2];
        let (from, to) = if turn / 2 % 2 == 0 { (way[0], way[1]) } else { (way[1], way[0]) };
        press_cell(&mut game, from.0, from.1);
        press_cell(&mut game, to.0, to.1);
        for _ in 0..30 { game.frame(0.05).unwrap(); }
    }
    press_spot(&mut game, "draw");
    assert!(game.is_finished() && !game.has_won());
}

/// A tap that lands on a filled cell beside one that's still to fill counts for that one.
#[test]
fn color_by_number_forgives_a_tap_beside_a_cell() {
    let mut game = open("color-by-number", 0, 1).unwrap();
    let state = game.state();
    let color = &state["color"];
    let same = |r: usize, c: usize| state["numbers"][r][c] == *color;
    let (r, c) = (0..240).map(|i| (i / 16, i % 16)).find(|&(r, c)| c < 15 && same(r, c) && same(r, c + 1)).unwrap();
    let mut filled = vec![vec![false; 16]; 16];
    filled[r][c + 1] = true;
    game.act(&json!(["set", { "filled": filled, "stars": [] }])).unwrap();
    let left = number(&game.state()["left"]);
    press_cell(&mut game, r, c + 1);
    assert_eq!(number(&game.state()["left"]), left - 1);
    assert_eq!(&game.state()["color"], color);
}

/// More numbers to look through give more time to keep a flow going.
#[test]
fn quick_taps_flow_lasts_longer_on_a_larger_board() {
    let flow = |level: usize| {
        let mut game = open("quick-tap", level, 1).unwrap();
        for n in 1..3 {
            let at = game.state()["numbers"].as_array().unwrap().iter().position(|v| *v == n).unwrap();
            let cols = game.board().unwrap().cols;
            press_cell(&mut game, at / cols, at % cols);
            if n == 1 { for _ in 0..34 { game.frame(0.05).unwrap(); } }
        }
        number(&game.state()["flow"])
    };
    // (After 1.7 seconds: 36 numbers, and then 16)
    assert_eq!((flow(2), flow(1)), (2, 1));
}
