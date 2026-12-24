//! Each game's own rules, played as a person would play them.

mod common;
use common::*;
use fabric_engine_web::{Form, Player, PointerPhase, Solid};
use serde_json::{Value, json};

#[test]
fn sudoku_takes_digits_notes_and_hints() {
    let mut game = open("sudoku", 0, 1).unwrap();
    let puzzle = game.puzzle().clone();
    let empty = |row: usize, col: usize| puzzle["givens"][row][col] == 0;
    let (row, col) = (0..81).map(|i| (i / 9, i % 9)).find(|&(r, c)| empty(r, c)).unwrap();
    press_cell(&mut game, row, col);
    assert_eq!((&game.state()["row"], &game.state()["col"]), (&json!(row), &json!(col)));
    game.key("n").unwrap();
    game.key("4").unwrap();
    assert_eq!(game.state()["notes"][row][col], json!([4]));
    game.key("n").unwrap();
    game.key("h").unwrap();
    assert_eq!(game.state()["digits"][row][col], puzzle["solution"][row][col]);
    assert_eq!(game.status().unwrap().status, "1 hint used");
    assert!(game.undo().unwrap());
    assert_eq!(game.state()["digits"][row][col], 0);
}

#[test]
fn sudokus_are_won_by_filling_in_the_solution() {
    for (id, size) in [("sudoku", 9), ("pocket-sudoku", 6)] {
        let mut game = open(id, 1, 3).unwrap();
        let puzzle = game.puzzle().clone();
        for row in 0..size {
            for col in 0..size {
                if puzzle["givens"][row][col] == 0 {
                    assert!(!game.is_finished());
                    press_cell(&mut game, row, col);
                    press_spot(&mut game, &puzzle["solution"][row][col].to_string());
                }
            }
        }
        assert!(game.has_won(), "{id}");
    }
}

#[test]
fn loners_is_won_by_its_solution_and_not_with_two_touching() {
    for level in 0..4 {
        let mut game = open("loners", level, 20261222).unwrap();
        let solution: Vec<usize> = serde_json::from_value(game.puzzle()["solution"].clone()).unwrap();
        for (row, &col) in solution.iter().enumerate() {
            assert!(!game.is_finished());
            press_cell(&mut game, row, col);
            press_cell(&mut game, row, col);
        }
        assert!(game.has_won());
        assert!(game.undo().unwrap());
        assert!(!game.is_finished());
    }
    let mut game = open("loners", 0, 1).unwrap();
    for (row, col) in [(0, 0), (1, 1)] {
        press_cell(&mut game, row, col);
        press_cell(&mut game, row, col);
    }
    assert!(game.describe().unwrap().contains("too close"), "{}", game.describe().unwrap());
}

#[test]
fn a_loners_drag_crosses_out_and_is_one_step() {
    let mut game = open("loners", 0, 1).unwrap();
    drag(&mut game, &[(0, 0), (0, 4)]);
    assert_eq!(game.state()["marks"][0], json!([1, 1, 1, 1, 1, 0, 0]));
    assert!(game.undo().unwrap());
    assert!(!game.can_undo());
    assert_eq!(game.state()["marks"][0], json!([0, 0, 0, 0, 0, 0, 0]));
    let _: Value = game.state();
}

#[test]
fn gloop_is_won_by_merging_and_only_merges_equal_neighbors() {
    for level in 0..4 {
        let mut game = open("gloop", level, 11).unwrap();
        let steps = game.puzzle()["solution"].clone();
        for step in steps.as_array().unwrap() {
            assert!(!game.is_finished());
            let at: Vec<usize> = serde_json::from_value(step.clone()).unwrap();
            drag(&mut game, &[(at[0], at[1]), (at[2], at[3])]);
        }
        assert!(game.has_won(), "level {level}");
    }
}

#[test]
fn puddles_is_won_by_its_rectangles() {
    for level in 0..4 {
        let mut game = open("puddles", level, 4).unwrap();
        let solution = game.puzzle()["solution"].clone();
        for (i, block) in solution.as_array().unwrap().iter().enumerate() {
            assert!(!game.is_finished());
            let (row, col) = cell(block);
            let to = (row + block["h"].as_u64().unwrap() as usize - 1, col + block["w"].as_u64().unwrap() as usize - 1);
            // Dragged, or tapped at both corners. A drop of 1 only needs one tap.
            if to == (row, col) {
                press_cell(&mut game, row, col);
            } else if i % 2 == 0 {
                drag(&mut game, &[(row, col), to]);
            } else {
                press_cell(&mut game, row, col);
                press_cell(&mut game, to.0, to.1);
            }
        }
        assert!(game.has_won(), "level {level}");
    }
}

#[test]
fn slime_trail_is_won_by_its_path_and_cannot_skip_a_stop() {
    for level in 0..3 {
        let mut game = open("slime-trail", level, 4).unwrap();
        let path: Vec<_> = game.puzzle()["solution"].as_array().unwrap().iter().map(cell).collect();
        for &(row, col) in &path[1..] {
            assert!(!game.is_finished());
            press_cell(&mut game, row, col);
        }
        assert!(game.has_won(), "level {level}");
        // Tapping an earlier cell goes back to it.
        press_cell(&mut game, path[3].0, path[3].1);
        assert_eq!(game.state()["trail"].as_array().unwrap().len(), if game.is_finished() { path.len() } else { 4 });
    }
}

#[test]
fn goo_mines_is_won_by_uncovering_and_lost_by_stepping_in_goo() {
    for level in 0..3 {
        let mut game = open("goo-mines", level, 4).unwrap();
        let mines = game.puzzle()["mines"].clone();
        let size = mines.as_array().unwrap().len();
        let mut goo = (0, 0);
        for (row, col) in (0..size * size).map(|i| (i / size, i % size)) {
            if mines[row][col] == true {
                goo = (row, col);
            } else if game.state()["seen"][row][col] == 0 {
                press_cell(&mut game, row, col);
            }
        }
        assert!(game.has_won(), "level {level}");
        let mut game = open("goo-mines", level, 4).unwrap();
        press_spot(&mut game, "flag");
        press_cell(&mut game, goo.0, goo.1);
        assert_eq!(game.state()["seen"][goo.0][goo.1], 2);
        press_cell(&mut game, goo.0, goo.1);
        press_spot(&mut game, "flag");
        press_cell(&mut game, goo.0, goo.1);
        assert!(game.is_finished() && !game.has_won());
    }
}

#[test]
fn every_picture_grid_drawing_can_be_solved() {
    let data = open("picture-grid", 0, 1).unwrap().data().content.clone();
    for drawing in data["drawings"].as_array().unwrap() {
        let runs = |cells: Vec<bool>| cells.split(|on| !on).map(<[bool]>::len).filter(|&n| n > 0).collect::<Vec<_>>();
        let rows: Vec<Vec<bool>> = drawing["rows"].as_array().unwrap().iter().map(|r| r.as_str().unwrap().chars().map(|c| c == '#').collect()).collect();
        let cols: Vec<_> = (0..rows[0].len()).map(|c| runs(rows.iter().map(|r| r[c]).collect())).collect();
        assert!(fabric_engine_web::kit::counts_are_unique(&rows.iter().cloned().map(runs).collect::<Vec<_>>(), &cols), "{}", drawing["name"]);
        assert_eq!(drawing["group"].as_str().unwrap(), rows.len().to_string(), "{}", drawing["name"]);
    }
    for level in 0..3 {
        let mut game = open("picture-grid", level, 8).unwrap();
        let solution = game.puzzle()["solution"].clone();
        for (row, cells) in solution.as_array().unwrap().iter().enumerate() {
            for (col, on) in cells.as_array().unwrap().iter().enumerate() {
                if *on == true {
                    press_cell(&mut game, row, col);
                }
            }
        }
        assert!(game.has_won());
    }
}

#[test]
fn pipe_goo_is_won_by_turning_every_pipe_back() {
    for level in 0..4 {
        let mut game = open("pipe-goo", level, 8).unwrap();
        let solution = game.puzzle()["solution"].clone();
        for (row, pipes) in solution.as_array().unwrap().iter().enumerate() {
            for (col, pipe) in pipes.as_array().unwrap().iter().enumerate() {
                for _ in 0..3 {
                    if game.state()["pipes"][row][col] != *pipe {
                        press_cell(&mut game, row, col);
                    }
                }
            }
        }
        assert!(game.has_won(), "level {level}");
    }
}

#[test]
fn letter_trail_is_won_by_finding_every_word() {
    for level in 0..3 {
        let mut game = open("letter-trail", level, 5).unwrap();
        let solution = game.puzzle()["solution"].clone();
        for (i, word) in solution.as_array().unwrap().iter().enumerate() {
            assert!(!game.is_finished());
            let cells: Vec<_> = word["cells"].as_array().unwrap().iter().map(cell).collect();
            if i % 2 == 0 {
                drag(&mut game, &cells);
            } else {
                for (row, col) in cells {
                    press_cell(&mut game, row, col);
                }
            }
        }
        assert!(game.has_won(), "level {level}");
    }
    // Every theme has words enough to fill every board.
    let themes = open("letter-trail", 0, 1).unwrap().data().content["themes"].clone();
    for theme in themes.as_array().unwrap() {
        for size in [5, 6, 7] {
            let made = fabric_engine_web::kit::make("trail", &json!({ "rows": size, "cols": size }), &json!({ "themes": [theme] }), "", 3);
            assert!(made.is_ok(), "{} at {size}", theme["name"]);
        }
    }
}

fn type_keys(game: &mut Player, text: &str) {
    for letter in text.to_lowercase().chars() {
        game.key(&letter.to_string()).unwrap();
    }
}

#[test]
fn word_ladder_takes_only_words_one_letter_apart() {
    for level in 0..3 {
        let mut game = open("word-ladder", level, 5).unwrap();
        let solution: Vec<String> = serde_json::from_value(game.puzzle()["solution"].clone()).unwrap();
        type_keys(&mut game, "zzzz");
        assert_eq!(game.state()["steps"].as_array().unwrap().len(), 1);
        for word in &solution[1..] {
            assert!(!game.is_finished());
            type_keys(&mut game, word);
        }
        assert!(game.has_won(), "level {level}: {solution:?}");
    }
}

#[test]
fn every_tiny_crossword_reads_as_words_and_is_won_by_typing_them() {
    let words = std::fs::read_to_string(concat!(env!("CARGO_MANIFEST_DIR"), "/../webapp/root_files/game-data/words.txt")).unwrap();
    let words: std::collections::HashSet<_> = words.lines().collect();
    let list = open("tiny-crossword", 0, 1).unwrap().data().content["crosswords"].clone();
    for crossword in list.as_array().unwrap() {
        let rows: Vec<Vec<char>> = crossword["rows"].as_array().unwrap().iter().map(|r| r.as_str().unwrap().to_lowercase().chars().collect()).collect();
        let lines = rows.iter().cloned().chain((0..5).map(|c| rows.iter().map(|r| r[c]).collect()));
        for line in lines {
            let word: String = line.into_iter().filter(|&c| c != '#').collect();
            assert!(words.contains(word.as_str()), "{word} in {}", crossword["name"]);
        }
        for clues in ["across", "down"] {
            assert!(crossword[clues].as_array().unwrap().iter().all(|c| c.as_str().is_some_and(|c| !c.is_empty())));
        }
    }
    let mut game = open("tiny-crossword", 0, 2).unwrap();
    let answer = game.state()["answer"].clone();
    for (row, letters) in answer.as_array().unwrap().iter().enumerate() {
        for (col, letter) in letters.as_str().unwrap().chars().enumerate() {
            if letter != '#' {
                assert!(!game.is_finished());
                press_cell(&mut game, row, col);
                type_keys(&mut game, &letter.to_string());
            }
        }
    }
    assert!(game.has_won());
}

#[test]
fn unscramble_counts_only_new_words_from_its_letters() {
    let mut game = open("unscramble", 0, 5).unwrap();
    let words: Vec<String> = serde_json::from_value(game.puzzle()["solution"].clone()).unwrap();
    for word in [&words[0], &words[0], &words[1]] {
        type_keys(&mut game, word);
        press_spot(&mut game, "enter");
    }
    assert_eq!(game.state()["found"], json!([words[0].to_uppercase(), words[1].to_uppercase()]));
    for word in &words[2..] {
        if !game.is_finished() {
            type_keys(&mut game, word);
            press_spot(&mut game, "enter");
        }
    }
    assert!(game.has_won());
}

#[test]
fn codebreaker_is_won_by_the_right_letters() {
    let mut game = open("codebreaker", 2, 5).unwrap();
    let solution = game.puzzle()["solution"].clone();
    for _ in 0..26 {
        if !game.is_finished() {
            let at = game.state()["at"].as_str().unwrap().to_string();
            type_keys(&mut game, solution[&at].as_str().unwrap());
        }
    }
    assert!(game.has_won());
}

#[test]
fn timeline_scores_events_put_in_order() {
    let mut game = open("timeline", 0, 5).unwrap();
    while !game.is_finished() {
        let state = game.state();
        let year = state["next"].as_array().unwrap().last().unwrap()["year"].as_i64();
        let place = state["placed"].as_array().unwrap().iter().filter(|card| card["year"].as_i64() < year).count();
        press_spot(&mut game, &place.to_string());
    }
    assert_eq!((&game.state()["right"], &game.state()["wrong"]), (&json!(7), &json!(0)));
}

#[test]
fn quizzes_score_right_answers_and_show_wrong_ones() {
    let mut game = open("higher-or-lower", 0, 5).unwrap();
    for round in 0..10 {
        let pair = game.state()["pair"].clone();
        let higher = usize::from(pair[1]["value"].as_f64() > pair[0]["value"].as_f64());
        // One wrong answer, on purpose.
        press_spot(&mut game, &(if round == 4 { 1 - higher } else { higher }).to_string());
        if round < 9 {
            assert!(!game.is_finished());
            press_spot(&mut game, "next");
        }
    }
    assert!(game.is_finished());
    assert_eq!(game.state()["right"], 9);

    let mut game = open("five-a-day", 0, 5).unwrap();
    for round in 0..5 {
        let right = game.state()["asked"][round]["right"].as_str().unwrap().to_string();
        press_spot(&mut game, &right);
        if round < 4 {
            press_spot(&mut game, "next");
        }
    }
    assert!(game.is_finished());
    assert_eq!(game.state()["right"], 5);
    for question in game.data().content["questions"].as_array().unwrap() {
        let answers: std::collections::HashSet<_> = question["answers"].as_array().unwrap().iter().map(|a| a.as_str().unwrap()).collect();
        assert_eq!(answers.len(), 4, "{}", question["name"]);
    }
}

#[test]
fn where_is_it_gives_full_marks_for_the_right_place_and_none_across_the_world() {
    let mut game = open("where-is-it", 0, 5).unwrap();
    for round in 0..5 {
        let place = game.state()["places"][round].clone();
        let (lat, lon) = (place["lat"].as_f64().unwrap() as f32, place["lon"].as_f64().unwrap() as f32);
        press(&mut game, (lon + 180.0) / 360.0, 0.2 + (84.0 - lat) / 360.0);
        press_spot(&mut game, "check");
        assert_eq!(game.state()["points"], (round + 1) * 1000, "{place}");
        if round < 4 {
            press_spot(&mut game, "next");
        }
    }
    assert!(game.is_finished());
    // New York to London is about 5,570 km.
    let mut game = open("where-is-it", 0, 5).unwrap();
    let place = game.state()["places"][0].clone();
    let far = if place["lon"].as_f64().unwrap() > 0.0 { 0.1 } else { 0.9 };
    press(&mut game, far, 0.4);
    press_spot(&mut game, "check");
    assert_eq!(game.state()["points"], 0);
}

/// Runs a game's clock until something is true.
fn wait_for(game: &mut Player, done: impl Fn(&Player) -> bool) {
    for _ in 0..2000 {
        if done(game) {
            return;
        }
        game.frame(0.05).unwrap();
    }
    panic!("It never happened: {}", game.state());
}

fn drop_on(game: &mut Player, id: &str, over: &str) {
    let middle = |game: &Player, id: &str| {
        let spot = game.spots().iter().find(|s| s.id == id).unwrap_or_else(|| panic!("no spot named {id}")).clone();
        (spot.x + spot.w / 2.0, spot.y + 0.01)
    };
    let (from, to) = (middle(game, id), middle(game, over));
    game.pointer(PointerPhase::Down, from.0, from.1).unwrap();
    game.pointer(PointerPhase::Move, to.0, to.1).unwrap();
    game.items(false).unwrap();
    game.pointer(PointerPhase::Up, to.0, to.1).unwrap();
}

/// Puts a game in a state of the test's choosing.
fn set_up(game: &mut Player, change: impl Fn(&mut Value)) {
    let mut saved: Value = serde_json::from_str(&game.save()).unwrap();
    change(&mut saved["state"]);
    assert!(game.restore(&saved.to_string()).unwrap());
}

// Spades 0 to 12, hearts 13 to 25, clubs 26 to 38, diamonds 39 to 51.
#[test]
fn klondike_deals_moves_and_finishes() {
    for level in 0..2 {
        let mut game = open("klondike", level, 5).unwrap();
        press_spot(&mut game, "s");
        assert_eq!(game.state()["waste"].as_array().unwrap().len(), [1, 3][level]);
        // Through the pile and back round.
        while game.state()["stock"] != json!([]) {
            press_spot(&mut game, "s");
        }
        press_spot(&mut game, "s");
        assert_eq!(game.state()["stock"].as_array().unwrap().len(), 24);
    }
    let mut game = open("klondike", 0, 5).unwrap();
    set_up(&mut game, |state| {
        state["stock"] = json!([]);
        state["waste"] = json!([]);
        state["home"] = json!([11, 12, 13, 13]);
        state["down"] = json!([[], [12], [], [], [], [], []]);
        state["up"] = json!([[25], [11], [], [], [], [], []]);
    });
    // A black queen goes on a red king and not on an empty column, and the card under it turns over.
    drop_on(&mut game, "c1-0", "c3");
    assert_eq!(game.state()["up"][1], json!([11]));
    drop_on(&mut game, "c1-0", "c0-0");
    assert_eq!(game.state()["up"], json!([[25, 11], [12], [], [], [], [], []]));
    press_spot(&mut game, "finish");
    wait_for(&mut game, Player::is_finished);
    assert!(game.has_won());
}

#[test]
fn freecell_moves_only_as_many_cards_as_the_free_cells_allow() {
    let mut game = open("freecell", 0, 5).unwrap();
    let columns = |game: &Player| game.state()["columns"].clone();
    set_up(&mut game, |state| {
        state["cells"] = json!([0, 1, 2, -1]);
        // A run of three (6 of hearts, 5 of clubs, 4 of diamonds) and a 7 of spades to put it on.
        state["columns"] = json!([[18, 30, 42], [6], [50], [49], [48], [47], [46], [45]]);
    });
    drop_on(&mut game, "c0-0", "c1-0");
    assert_eq!(columns(&game)[1], json!([6]), "three cards need two free cells");
    drop_on(&mut game, "c0-1", "c1-0");
    assert_eq!(columns(&game)[1], json!([6]), "a 5 doesn't go on a 7");
    press_spot(&mut game, "f0");
    assert_eq!(game.state()["home"][0], 1);
    drop_on(&mut game, "c0-0", "c1-0");
    assert_eq!(columns(&game)[1], json!([6, 18, 30, 42]));
    assert_eq!(columns(&game)[0], json!([]));
    drop_on(&mut game, "c1-3", "f0");
    assert_eq!(game.state()["cells"][0], 42);
}

#[test]
fn pyramid_takes_pairs_that_make_thirteen() {
    let mut game = open("pyramid", 0, 5).unwrap();
    set_up(&mut game, |state| {
        let mut left = vec![-1; 28];
        // A king above a 5 and an 8.
        (left[15], left[21], left[22]) = (12, 4, 20);
        state["pyramid"] = json!(left);
        state["taken"] = json!(25);
    });
    assert!(!game.spots().iter().any(|s| s.id == "p15"), "the king is covered");
    press_spot(&mut game, "p21");
    press_spot(&mut game, "p22");
    assert!(!game.is_finished());
    press_spot(&mut game, "p15");
    assert!(game.has_won());
}

#[test]
fn every_stack_of_tile_pairs_can_be_cleared() {
    for seed in 1..6 {
        let mut game = open("tile-pairs", 0, seed).unwrap();
        let mut mixes = 0;
        while !game.is_finished() {
            press_spot(&mut game, "hint");
            let pair = game.state()["hint"].clone();
            if pair == json!([]) {
                press_spot(&mut game, "mix");
                mixes += 1;
                assert!(mixes < 20);
                continue;
            }
            press_spot(&mut game, &pair[0].to_string());
            press_spot(&mut game, &pair[1].to_string());
        }
        assert!(game.has_won());
    }
}

#[test]
fn four_in_a_line_is_won_by_four_and_the_computer_answers() {
    let mut game = open("four-in-a-line", 3, 5).unwrap();
    for col in [0, 1, 0, 1, 0, 1, 0] {
        press_cell(&mut game, 0, col);
        wait_for(&mut game, |g| g.state()["fall"].is_null());
    }
    assert!(game.has_won() && game.status().unwrap().result.contains("Red"));
    // The computer blocks three in a line at the hardest level.
    let mut game = open("four-in-a-line", 2, 5).unwrap();
    set_up(&mut game, |state| state["board"][5] = json!([1, 1, 0, 0, 0, 2, 2]));
    press_cell(&mut game, 0, 2);
    wait_for(&mut game, |g| g.state()["turn"] == 1);
    assert_eq!(game.state()["board"][5][3], 2);
}

/// Plays a side at random against the computer, at every level, to the end.
#[test]
fn games_against_the_computer_always_end() {
    std::thread::scope(|scope| {
        for (id, rules) in [("four-in-a-line", "line"), ("flip", "flip"), ("checkers", "checkers"), ("goo-spread", "spread")] {
            for level in [0, 1] {
                scope.spawn(move || {
                    let mut game = open(id, level, 3).unwrap();
                    let mut turns = 0;
                    while !game.is_finished() {
                        turns += 1;
                        assert!(turns < 400, "{id} went on and on");
                        wait_for(&mut game, |g| g.is_finished() || (g.state()["turn"] == 1 && g.state()["over"] == false && g.state()["fall"].is_null()));
                        if game.is_finished() {
                            break;
                        }
                        let board: Vec<Vec<i8>> = serde_json::from_value(game.state()["board"].clone()).unwrap();
                        let options = fabric_engine_web::kit::boards::moves(rules, &board, 1).unwrap();
                        let turn = &options[turns * 7 % options.len()];
                        if let Some(from) = turn.from {
                            press_cell(&mut game, from.0, from.1);
                        }
                        press_cell(&mut game, turn.to.0, turn.to.1);
                    }
                    assert!(!game.status().unwrap().result.is_empty(), "{id} ended without saying how");
                });
            }
        }
    });
}

#[test]
fn spreading_turns_neighbors_and_leaping_leaves_a_gap() {
    use fabric_engine_web::kit::boards::{moves, play};
    let mut board = vec![vec![1, 0, 0, 2], vec![0, 0, 0, 2], vec![0; 4], vec![0; 4]];
    let options = moves("spread", &board, 1).unwrap();
    let to = |r, c| options.iter().find(|m| m.to == (r, c)).unwrap().clone();
    play("spread", &mut board, &to(0, 1), 1).unwrap();
    assert_eq!(board[0], [1, 1, 0, 2]);
    play("spread", &mut board, &to(0, 2), 1).unwrap();
    assert_eq!(board, [[0, 1, 1, 1], [0, 0, 0, 1], [0, 0, 0, 0], [0, 0, 0, 0]]);
}

fn run_for(game: &mut Player, seconds: f32) {
    for _ in 0..(seconds / 0.05) as usize {
        game.frame(0.05).unwrap();
    }
}

fn tap_at(game: &mut Player, x: f32, y: f32) {
    game.pointer(PointerPhase::Down, x, y).unwrap();
    game.pointer(PointerPhase::Up, x, y).unwrap();
}

#[test]
fn goo_hopper_falls_unless_it_hops() {
    let mut game = open("goo-hopper", 0, 5).unwrap();
    wait_for(&mut game, Player::is_finished);
    let fell = game.status().unwrap().score.unwrap();
    let mut game = open("goo-hopper", 0, 5).unwrap();
    set_up(&mut game, |state| state["ledges"] = json!([{ "x": -0.3, "w": 1.0, "y": 0.8 }, { "x": 0.95, "w": 9.0, "y": 0.8 }]));
    run_for(&mut game, 0.7);
    tap_at(&mut game, 0.5, 0.5);
    run_for(&mut game, 3.0);
    assert!(!game.is_finished() && game.status().unwrap().score.unwrap() > fell, "a hop clears the gap");
}

#[test]
fn stack_up_cuts_what_hangs_over() {
    let mut game = open("stack-up", 0, 5).unwrap();
    let place = |game: &mut Player, x: f32| {
        let side = if game.state()["blocks"].as_array().unwrap().len() % 2 == 1 { "x" } else { "z" };
        set_up(game, |state| state["block"][side] = json!(x));
        tap_at(game, 0.5, 0.5);
    };
    place(&mut game, 0.35);
    let top = game.state()["blocks"][1].clone();
    let near = |v: &Value, want: f64| (v.as_f64().unwrap() - want).abs() < 0.001;
    assert!(near(&top["w"], 0.4) && near(&top["x"], 0.35) && near(&top["d"], 0.5), "{top}");
    place(&mut game, 0.252);
    assert_eq!(game.state()["blocks"][2], top, "close enough loses nothing");
    place(&mut game, 0.9);
    assert!(game.is_finished() && !game.has_won());
    assert_eq!(game.status().unwrap().score, Some(2));
}

#[test]
fn slime_snake_eats_grows_and_hits_walls() {
    let mut game = open("slime-snake", 0, 5).unwrap();
    set_up(&mut game, |state| state["food"] = json!([8, 7]));
    wait_for(&mut game, |g| g.state()["grown"] == 1);
    assert_eq!(game.state()["body"].as_array().unwrap().len(), 4);
    game.key("ArrowLeft").unwrap();
    game.key("ArrowUp").unwrap();
    run_for(&mut game, 0.5);
    assert!(!game.is_finished(), "turning straight back does nothing");
    wait_for(&mut game, Player::is_finished);
    assert_eq!(game.state()["body"][0][0], 0);
}

#[test]
fn goo_popper_pops_three_and_what_hangs_from_them() {
    let mut game = open("goo-popper", 0, 5).unwrap();
    set_up(&mut game, |state| {
        let mut top = vec![-1; 11];
        (top[4], top[5], top[6]) = (0, 0, 1);
        let mut below = vec![-1; 11];
        // Hangs from the pair, and from nothing else.
        below[3] = 1;
        state["rows"] = json!([top, below]);
        state["shift"] = json!(0);
        state["now"] = json!(0);
    });
    // Straight up, to the gap below the pair.
    tap_at(&mut game, 0.5, 0.5);
    wait_for(&mut game, |g| g.state()["shot"].is_null());
    let state = game.state();
    assert_eq!(state["popped"], 4, "{state}");
    assert_eq!(state["rows"].as_array().unwrap().len(), 1);
    assert_eq!(state["rows"][0][6], 1);
    // The rings where they popped go away, and then nothing moves.
    assert_eq!(state["pops"].as_array().unwrap().len(), 4);
    run_for(&mut game, 0.5);
    assert_eq!(game.state()["pops"], json!([]));
    assert!(!game.status().unwrap().moving);
    // Five misses bring another row down.
    let mut game = open("goo-popper", 2, 5).unwrap();
    set_up(&mut game, |state| {
        state["misses"] = json!(4);
        state["rows"] = json!([[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]]);
        state["now"] = json!(0);
    });
    tap_at(&mut game, 0.5, 0.5);
    wait_for(&mut game, |g| g.state()["shot"].is_null());
    assert_eq!(game.state()["rows"].as_array().unwrap().len(), 3);
}

#[test]
fn brick_splat_breaks_bricks_and_loses_balls() {
    let mut game = open("brick-splat", 0, 5).unwrap();
    tap_at(&mut game, 0.5, 0.9);
    // The paddle follows the ball, so it's never lost.
    for step in 0..12_000 {
        if game.is_finished() {
            break;
        }
        let x = game.state()["ball"]["x"].as_f64().unwrap() as f32;
        // (Off its middle by a changing amount, so the ball doesn't go round the same way for ever)
        let lean = (step / 40 % 5 - 2) as f32 * 0.045;
        tap_at(&mut game, x + lean, 1.1);
        game.frame(0.03).unwrap();
    }
    assert!(game.has_won(), "{}", game.state());
    let mut game = open("brick-splat", 0, 5).unwrap();
    for _ in 0..3 {
        set_up(&mut game, |state| {
            state["held"] = json!(false);
            state["ball"] = json!({ "x": 0.1, "y": 1.3, "dx": 0.0, "dy": 0.9 });
        });
        run_for(&mut game, 0.2);
    }
    assert!(game.is_finished() && !game.has_won());
}

#[test]
fn pairs_match_or_turn_back() {
    for level in 0..4 {
        let mut game = open("pairs", level, 5).unwrap();
        let cards: Vec<String> = serde_json::from_value(game.state()["cards"].clone()).unwrap();
        let cols = [4, 3, 4, 5][level];
        let other = (1..cards.len()).find(|i| cards[*i] != cards[0]).unwrap();
        press_cell(&mut game, 0, 0);
        press_cell(&mut game, other / cols, other % cols);
        wait_for(&mut game, |g| g.state()["open"] == json!([]));
        assert_eq!(game.state()["matched"], json!([]));
        for i in 0..cards.len() {
            for j in i + 1..cards.len() {
                if cards[i] == cards[j] {
                    press_cell(&mut game, i / cols, i % cols);
                    press_cell(&mut game, j / cols, j % cols);
                }
            }
        }
        assert!(game.has_won());
    }
}

#[test]
fn echo_grows_until_a_wrong_pad() {
    let mut game = open("echo", 0, 5).unwrap();
    for round in 1..5 {
        press_spot(&mut game, "0");
        assert!(!game.is_finished(), "pads do nothing while the pattern shows");
        wait_for(&mut game, |g| g.state()["showing"] == false);
        let pattern: Vec<i64> = serde_json::from_value(game.state()["pattern"].clone()).unwrap();
        assert_eq!(pattern.len(), round);
        for pad in pattern {
            press_spot(&mut game, &pad.to_string());
        }
    }
    wait_for(&mut game, |g| g.state()["showing"] == false);
    let wrong = (game.state()["pattern"][0].as_i64().unwrap() + 1) % 4;
    press_spot(&mut game, &wrong.to_string());
    assert!(game.is_finished());
    assert_eq!(game.status().unwrap().score, Some(4));
}

#[test]
fn odd_one_out_scores_the_odd_ones_and_runs_out_of_time() {
    let mut game = open("odd-one-out", 0, 5).unwrap();
    for _ in 0..20 {
        let odd = game.state()["odd"].to_string();
        press_spot(&mut game, &odd);
    }
    assert_eq!(game.status().unwrap().score, Some(20));
    let left = game.state()["left"].as_f64().unwrap();
    let wrong = (game.state()["odd"].as_i64().unwrap() + 1) % 4;
    press_spot(&mut game, &wrong.to_string());
    assert!(game.state()["left"].as_f64().unwrap() < left);
    wait_for(&mut game, Player::is_finished);
}

#[test]
fn quick_tap_wants_the_numbers_in_order() {
    let mut game = open("quick-tap", 0, 5).unwrap();
    let numbers: Vec<usize> = serde_json::from_value(game.state()["numbers"].clone()).unwrap();
    let find = |n: usize| numbers.iter().position(|m| *m == n).unwrap();
    press_cell(&mut game, find(9) / 5, find(9) % 5);
    assert_eq!((game.state()["next"].clone(), game.state()["wrong"].clone()), (json!(1), json!(1)));
    for n in 1..26 {
        press_cell(&mut game, find(n) / 5, find(n) % 5);
    }
    assert!(game.has_won());
}

#[test]
fn color_sort_can_always_be_sorted() {
    for level in 0..4 {
        for seed in 1..6 {
            let mut game = open("color-sort", level, seed).unwrap();
            let steps: Vec<[usize; 2]> = serde_json::from_value(game.puzzle()["solution"].clone()).unwrap();
            for [from, to] in steps {
                assert!(!game.is_finished());
                press_spot(&mut game, &from.to_string());
                press_spot(&mut game, &to.to_string());
            }
            assert!(game.has_won());
        }
    }
}

#[test]
fn jigsaw_pieces_only_stay_where_they_belong() {
    for level in 0..3 {
        let mut game = open("jigsaw", level, 5).unwrap();
        let pieces = game.state()["pieces"].as_array().unwrap().clone();
        let wrong = (1..pieces.len()).find(|i| pieces[*i] != pieces[0]).unwrap();
        drop_on(&mut game, "p0", &format!("b{wrong}"));
        assert_eq!(game.state()["placed"], json!([]));
        while !game.is_finished() {
            let piece = game.spots().iter().find(|s| s.id.starts_with('p')).unwrap().id.clone();
            press_spot(&mut game, &piece);
            press_spot(&mut game, &piece.replace('p', "b"));
        }
        assert!(game.has_won());
    }
}

#[test]
fn color_by_number_takes_only_the_chosen_color() {
    for level in 0..6 {
        let mut game = open("color-by-number", level, 5).unwrap();
        let numbers: Vec<Vec<usize>> = serde_json::from_value(game.state()["numbers"].clone()).unwrap();
        let color = game.state()["color"].as_u64().unwrap() as usize;
        let other = (0..256).find(|i| numbers[i / 16][i % 16] != color).unwrap();
        press_cell(&mut game, other / 16, other % 16);
        assert_eq!(game.state()["left"], 256);
        for color in 0..10 {
            if !numbers.iter().flatten().any(|n| *n == color) {
                continue;
            }
            press_spot(&mut game, &color.to_string());
            for i in (0..256).filter(|i| numbers[i / 16][i % 16] == color) {
                press_cell(&mut game, i / 16, i % 16);
            }
        }
        assert!(game.has_won());
    }
}

#[test]
fn goo_garden_grows_every_plant_and_opens_colors() {
    let mut game = open("goo-garden", 0, 5).unwrap();
    let mut open_colors = 3;
    for round in 0..6 {
        for a in 0..=round {
            press_spot(&mut game, &format!("c{round}"));
            press_spot(&mut game, &format!("c{a}"));
            wait_for(&mut game, |g| g.state()["grown"].as_f64() == Some(1.0) || g.is_finished());
        }
        let now = game.spots().iter().filter(|s| s.id.starts_with('c')).count();
        assert!(now >= open_colors);
        open_colors = now;
    }
    assert!(game.has_won());
}

#[test]
fn only_what_is_dragged_takes_a_touch_from_the_page() {
    let grabs = |id: &str| open(id, 0, 5).unwrap().status().unwrap().grabs;
    assert!(grabs("sudoku").is_empty());
    assert!(grabs("checkers").is_empty());
    assert_eq!(grabs("loners").len(), 1);
    assert_eq!(grabs("brick-splat"), [[0.0, 0.0, 1.0, 1.3]]);
    // Klondike's seven columns, with a card to pick up in each.
    assert_eq!(grabs("klondike").len(), 7);
}

#[test]
fn sinking_stones_is_won_by_its_way_and_a_stone_too_high_stops_it() {
    for level in 0..3 {
        let mut game = open("sinking-stones", level, 6).unwrap();
        let way: Vec<_> = game.puzzle()["solution"].as_array().unwrap().iter().map(cell).collect();
        for &(row, col) in &way[1..] {
            assert!(!game.is_finished());
            press_spot(&mut game, &format!("{row},{col}"));
            assert_eq!((&game.state()["row"], &game.state()["col"]), (&json!(row), &json!(col)), "level {level}");
        }
        assert!(game.has_won(), "level {level}");
        assert!(game.undo().unwrap());
        assert!(!game.is_finished());
    }
    let mut game = open("sinking-stones", 0, 6).unwrap();
    set_up(&mut game, |state| {
        state["heights"] = json!([[1, 3, 0, 0], [2, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]);
        (state["row"], state["col"]) = (json!(0), json!(0));
    });
    // Two steps up is too far, and one is not.
    game.key("ArrowRight").unwrap();
    assert_eq!(game.state()["col"], 0);
    game.key("ArrowDown").unwrap();
    assert_eq!((&game.state()["row"], &game.state()["heights"][0][0]), (&json!(1), &json!(0)));
    assert!(game.status().unwrap().status.contains("Stuck"));
    assert!(!game.is_finished());
}

/// Opens Goo Riders with only these things ahead.
fn ride(things: Value) -> Player {
    let mut game = open("goo-riders", 0, 5).unwrap();
    set_up(&mut game, |state| {
        state["things"] = things.clone();
        state["gaps"] = json!([]);
        state["next"] = json!(900.0);
    });
    game
}

#[test]
fn goo_riders_always_leaves_a_way_past() {
    for level in 0..3 {
        for seed in 1..6 {
            let mut game = open("goo-riders", level, seed).unwrap();
            while game.state()["far"].as_f64().unwrap() < 900.0 {
                let state = game.state().clone();
                let number = |v: &Value| v.as_f64().unwrap();
                let (far, speed) = (number(&state["far"]), number(&state["speed"]));
                assert_eq!(state["size"], 3, "level {level}, seed {seed} was hit at {far}");
                let blocks: Vec<(f64, &str, i64)> = state["things"].as_array().unwrap().iter()
                    .map(|t| (number(&t["at"]), t["kind"].as_str().unwrap(), t["lane"].as_i64().unwrap()))
                    .filter(|(at, kind, _)| *at > far - 0.3 && ["crate", "rock", "beam"].contains(kind)).collect();
                let gap = state["gaps"].as_array().unwrap().iter().map(|g| number(&g["from"])).find(|from| *from > far);
                let row = blocks.first().map_or(f64::MAX, |b| b.0);
                let soon = |at: f64| (at - far) / speed < 0.2;
                if gap.is_some_and(soon) {
                    game.key("ArrowUp").unwrap();
                } else if soon(row) && blocks[0].1 == "beam" {
                    game.key("ArrowDown").unwrap();
                } else if row < f64::MAX && blocks[0].1 != "beam" {
                    let taken: Vec<i64> = blocks.iter().filter(|b| b.0 == row).map(|b| b.2).collect();
                    let lane = state["lane"].as_i64().unwrap();
                    match (-1..=1).filter(|l| !taken.contains(l)).min_by_key(|l| (l - lane).abs()) {
                        Some(free) if free < lane => drop(game.key("ArrowLeft").unwrap()),
                        Some(free) if free > lane => drop(game.key("ArrowRight").unwrap()),
                        None if soon(row) => drop(game.key("ArrowUp").unwrap()),
                        _ => {}
                    }
                }
                game.frame(1.0 / 60.0).unwrap();
            }
        }
    }
}

#[test]
fn goo_riders_shrinks_with_each_hit_until_the_ride_ends() {
    let row = |at: f64| (-1..=1).map(move |lane| json!({ "kind": "rock", "at": at, "lane": lane }));
    let mut game = ride((0..4).flat_map(|i| row(5.0 + i as f64 * 20.0)).collect());
    set_up(&mut game, |state| state["bubble"] = json!(true));
    wait_for(&mut game, |g| g.state()["bubble"] == false);
    assert_eq!(game.state()["size"], 3, "the bubble took it");
    wait_for(&mut game, |g| g.state()["size"] == 2);
    assert!(!game.is_finished());
    wait_for(&mut game, Player::is_finished);
    assert!(!game.has_won() && game.state()["size"] == 0);
}

#[test]
fn goo_riders_jumps_ducks_and_changes_lanes_by_swiping() {
    let swipe = |game: &mut Player, x: f32, y: f32| {
        game.pointer(PointerPhase::Down, 0.5, 0.8).unwrap();
        game.pointer(PointerPhase::Move, 0.5 + x, 0.8 + y).unwrap();
        game.pointer(PointerPhase::Up, 0.5 + x, 0.8 + y).unwrap();
    };
    let mut game = ride(json!([]));
    swipe(&mut game, 0.2, 0.02);
    assert_eq!(game.state()["lane"], 1);
    swipe(&mut game, 0.2, 0.0);
    assert_eq!(game.state()["lane"], 1, "there is no fourth lane");
    swipe(&mut game, -0.2, 0.0);
    assert_eq!(game.state()["lane"], 0);
    swipe(&mut game, 0.0, -0.2);
    run_for(&mut game, 0.2);
    assert!(game.state()["y"].as_f64().unwrap() > 0.5);
    swipe(&mut game, 0.0, 0.2);
    run_for(&mut game, 0.2);
    assert!(game.state()["y"].as_f64().unwrap() < 0.1 && game.state()["duck"].as_f64().unwrap() > 0.0, "it comes down flat");

    let beam = json!([{ "kind": "beam", "at": 3.0, "lane": 0 }]);
    let mut game = ride(beam.clone());
    game.key("ArrowUp").unwrap();
    run_for(&mut game, 1.0);
    assert_eq!(game.state()["size"], 2, "a beam is too high to jump");
    let mut game = ride(beam);
    game.key("ArrowDown").unwrap();
    run_for(&mut game, 1.0);
    assert_eq!(game.state()["size"], 3);
}

#[test]
fn goo_riders_picks_up_stars_and_springs_out_of_gaps() {
    let stars = json!([{ "kind": "star", "at": 3.0, "lane": 0 }, { "kind": "star", "at": 4.0, "lane": 1 }]);
    let mut game = ride(stars.clone());
    run_for(&mut game, 1.0);
    assert_eq!(game.state()["stars"], 1);
    let mut game = ride(stars);
    set_up(&mut game, |state| state["magnet"] = json!(5.0));
    run_for(&mut game, 1.0);
    assert_eq!(game.state()["stars"], 2, "a magnet pulls them from every lane");
    let mut game = ride(json!([{ "kind": "drop", "at": 12.0, "lane": 0 }]));
    set_up(&mut game, |state| state["gaps"] = json!([{ "from": 2.0, "to": 5.0 }]));
    wait_for(&mut game, |g| g.state()["size"] == 2);
    wait_for(&mut game, |g| g.state()["size"] == 3);
    assert!(game.state()["y"].as_f64().unwrap() >= 0.0);
}

/// Races with someone steering for the middle of the road, and into bends, who boosts when they can.
fn race(level: usize, seed: u64, steers: bool) -> Player {
    let mut game = open("goo-racing", level, seed).unwrap();
    let mut frames = 0;
    while !game.is_finished() {
        let state = game.state().clone();
        let number = |v: &Value| v.as_f64().unwrap();
        if steers {
            let segment = (number(&state["d"]) / 2.4) as usize;
            let bends = state["bends"].as_array().unwrap();
            let bend = number(&bends[(segment + 2) % bends.len()]);
            let to = -number(&state["x"]) + bend * 45.0;
            for (key, on) in [("ArrowLeft", to < -0.3), ("ArrowRight", to > 0.3)] {
                if on { let _ = game.key(key).unwrap(); } else { game.key_up(key) }
            }
            if state["boosts"].as_i64().unwrap() > 0 && bend.abs() < 0.005 {
                game.key(" ").unwrap();
                game.key_up(" ");
            }
        }
        game.frame(1.0 / 30.0).unwrap();
        frames += 1;
        assert!(frames < 30 * 150, "the race never ends: {}", state["d"]);
    }
    game
}

#[test]
fn goo_racing_is_won_by_driving_well_and_not_by_leaving_it_alone() {
    // (Every race has a track of its own)
    let tracks: std::collections::HashSet<String> = (1..9).map(|seed| open("goo-racing", 0, seed).unwrap().state()["bends"].to_string()).collect();
    assert_eq!(tracks.len(), 8);
    std::thread::scope(|all| {
        for (level, seed) in (0..3).flat_map(|level| (1..7).map(move |seed| (level, seed))) {
            all.spawn(move || {
                let good = race(level, seed, true);
                let state = good.state();
                assert!(good.has_won(), "level {level}, track {seed}: came {} in {}", state["place"], state["time"]);
                assert!(!race(level, seed, false).has_won(), "level {level}, track {seed} is won with no steering");
            });
        }
    });
}

/// The camera follows the track evenly: it once looked at the next segment's start, and jumped at each one.
#[test]
fn goo_racing_looks_along_the_track_without_jumping() {
    for level in 0..3 {
        let mut game = open("goo-racing", level, 5).unwrap();
        set_up(&mut game, |state| {
            state["wait"] = json!(0.0);
            state["speed"] = json!(25.0);
            state["rivals"] = json!([]);
        });
        let mut looks: Vec<[f32; 3]> = vec![];
        for _ in 0..1200 {
            game.frame(1.0 / 60.0).unwrap();
            game.items(false).unwrap();
            let camera = game.scene().unwrap().camera;
            looks.push(std::array::from_fn(|i| camera.to[i] - camera.from[i]));
        }
        // How differently it moves from one moment to the next, beside how far away it looks (about 11). Bumping into the side is up to 0.1.
        let jump = looks.windows(3).map(|w| (0..3).map(|i| (w[2][i] - 2.0 * w[1][i] + w[0][i]).abs()).fold(0.0, f32::max)).fold(0.0, f32::max);
        assert!(jump < 0.15, "level {level} jumps by {jump}");
    }
}

/// Every kart's wheels are on the track, uphill and down.
#[test]
fn goo_racing_karts_stand_on_the_track() {
    let mut game = open("goo-racing", 1, 5).unwrap();
    set_up(&mut game, |state| {
        state["wait"] = json!(0.0);
        state["speed"] = json!(25.0);
        state["rivals"] = json!([]);
    });
    for moment in 0..900 {
        game.frame(1.0 / 60.0).unwrap();
        if moment % 10 != 0 { continue; }
        game.items(false).unwrap();
        let solids = game.scene().unwrap().solids;
        // The tires are the only cans of this size, and the track the only blocks 8 wide.
        let tires: Vec<_> = solids.iter().filter(|s| s.form == Form::Can && s.size[..2] == [0.56, 0.3]).collect();
        let road: Vec<_> = solids.iter().filter(|s| s.form == Form::Block && (s.size[0] - 8.0).abs() < 0.001).collect();
        assert_eq!(tires.len(), 4);
        for tire in tires {
            let part = road.iter().min_by(|a, b| { let d = |s: &&&Solid| (s.at[0] - tire.at[0]).hypot(s.at[2] - tire.at[2]); d(a).total_cmp(&d(b)) }).unwrap();
            // How far the tire's middle is ahead of the piece's, along the way it points
            let ahead = -(tire.at[0] - part.at[0]) * part.turn.sin() - (tire.at[2] - part.at[2]) * part.turn.cos();
            let gap = tire.at[1] - 0.28 - (part.at[1] + 0.1 + ahead * part.lean[1] / part.size[2]);
            assert!(gap.abs() < 0.05, "a tire is {gap} above the track at {}", game.state()["d"]);
        }
    }
}

#[test]
fn goo_racing_gives_a_boost_for_three_stars() {
    let mut game = open("goo-racing", 0, 5).unwrap();
    set_up(&mut game, |state| {
        state["wait"] = json!(0.0);
        state["stars"] = json!(2);
        state["boosts"] = json!(0);
        state["speed"] = json!(20.0);
        state["rivals"] = json!([]);
        // Just before the first star, in its lane
        state["d"] = json!(9.0 * 2.4);
        state["x"] = json!(0.0);
    });
    wait_for(&mut game, |g| g.state()["boosts"] == 1);
    assert_eq!(game.state()["stars"], 0);
    run_for(&mut game, 0.4);
    let before = game.state()["speed"].as_f64().unwrap();
    press_spot(&mut game, "boost");
    assert_eq!(game.state()["boosts"], 1, "a boost starts with the next moment");
    game.key(" ").unwrap();
    run_for(&mut game, 0.6);
    assert!(game.state()["boosts"] == 0 && game.state()["speed"].as_f64().unwrap() > before + 3.0);
}

/// Plays levels of Goo Match by the swap that clears the most of what's wanted. Gives how many of `tries` boards it wins.
fn match_wins(stage: i64, tries: u64) -> usize {
    (0..tries).filter(|seed| {
        let mut game = open("goo-match", 0, seed + 1).unwrap();
        // (Losing sets the same level up again)
        set_up(&mut game, |state| {
            state["stage"] = json!(stage);
            state["phase"] = json!("lost");
        });
        press_cell(&mut game, 0, 0);
        assert_eq!((&game.state()["phase"], &game.state()["stage"]), (&json!("rest"), &json!(stage)));
        loop {
            wait_for(&mut game, |g| ["rest", "won", "lost"].contains(&g.state()["phase"].as_str().unwrap()));
            let state = game.state();
            if state["phase"] != "rest" {
                return state["phase"] == "won";
            }
            assert!(state["cells"].as_array().unwrap().iter().flat_map(|r| r.as_array().unwrap()).all(|c| c.is_object()), "a hole was left");
            let kind = |r: i64, c: i64| -> i64 {
                if !(0..8).contains(&r) || !(0..7).contains(&c) { return -9; }
                let p = &state["cells"][r as usize][c as usize];
                if p["s"] == "rain" { -9 } else { p["k"].as_i64().unwrap() }
            };
            let goals = state["goals"].as_array().unwrap();
            let wants = |k: i64| goals.iter().any(|g| g["k"] == k && g["left"].as_i64().unwrap() > 0);
            let mut best = (-1.0, (0, 0), (0, 0));
            for (r, c) in (0..8).flat_map(|r| (0..7).map(move |c| (r, c))) {
                for (dr, dc) in [(0, 1), (1, 0)] {
                    let (r2, c2) = (r + dr, c + dc);
                    if r2 > 7 || c2 > 6 { continue; }
                    let at = |y: i64, x: i64| if (y, x) == (r, c) { kind(r2, c2) } else if (y, x) == (r2, c2) { kind(r, c) } else { kind(y, x) };
                    let mut worth = 0.0;
                    for (y, x) in [(r, c), (r2, c2)] {
                        let k = at(y, x);
                        if k == -9 { worth += 6.0; continue; }
                        let run = |dy: i64, dx: i64| (1..7).take_while(|i| at(y + dy * i, x + dx * i) == k).count();
                        for long in [run(0, 1) + run(0, -1) + 1, run(1, 0) + run(-1, 0) + 1] {
                            if long > 2 {
                                let wet = state["slime"][y as usize][x as usize].as_i64().unwrap() as f64;
                                worth += long as f64 * if wants(k) { 2.0 } else { 0.6 } + wet * 2.0 + r as f64 * 0.05;
                            }
                        }
                    }
                    if worth > best.0 { best = (worth, (r as usize, c as usize), (r2 as usize, c2 as usize)); }
                }
            }
            let moves = state["moves"].as_i64().unwrap();
            drag(&mut game, &[best.1, best.2]);
            assert_eq!(game.state()["moves"], moves - 1, "{best:?} is a move");
        }
    }).count()
}

#[test]
fn goo_match_levels_can_be_won_and_lost() {
    for stage in [1, 2, 3, 5, 6, 9, 12, 14, 20] {
        let won = match_wins(stage, 12);
        println!("level {stage}: {won} of 12");
        assert!(won >= 3, "level {stage} is won {won} times of 12");
    }
}

/// Goes past whatever is being said in Goo Defense.
fn defense_listens(game: &mut Player) {
    if !game.state()["talk"].as_array().unwrap().is_empty() {
        press_spot(game, "skip");
    }
}

/// Opens a map of Goo Defense as if the one before was just won.
fn defense_at(stage: usize) -> Player {
    let mut game = open("goo-defense", 0, 3).unwrap();
    defense_listens(&mut game);
    if stage > 1 {
        set_up(&mut game, |state| {
            state["stage"] = json!(stage - 1);
            state["phase"] = json!("won");
        });
        press_spot(&mut game, "go");
        defense_listens(&mut game);
    }
    game.frame(0.05).unwrap();
    assert_eq!((&game.state()["stage"], &game.state()["phase"]), (&json!(stage), &json!("play")));
    game
}

/// Plays a map of Goo Defense by buying these towers, by turns, for the squares that see the most of the path. With `upgrades`,
/// it makes them better once there are eight.
fn defend(stage: usize, towers: &[usize], upgrades: bool) -> Player {
    let mut game = defense_at(stage);
    let state = game.state().clone();
    let square = |p: &Value| (p[0].as_f64().unwrap(), p[1].as_f64().unwrap());
    let path: Vec<(f64, f64)> = state["paths"].as_array().unwrap().iter().flat_map(|path| path.as_array().unwrap().iter().map(square)).collect();
    let mut squares: Vec<(usize, i64, i64)> = game.spots().iter().filter_map(|spot| spot.id.strip_prefix("at ").map(|at| at.split_once(' ').unwrap()))
        .map(|(x, z)| (x.parse::<i64>().unwrap(), z.parse::<i64>().unwrap()))
        .map(|(x, z)| (path.iter().filter(|p| (p.0 - x as f64).hypot(p.1 - z as f64) < 2.3).count(), x, z)).collect();
    squares.sort_by(|a, b| b.cmp(a));
    game.key("f").unwrap();
    let mut built = 0;
    for _ in 0..60 * 60 * 20 {
        game.frame(0.05).unwrap();
        if game.state()["phase"] != "play" { return game; }
        if towers.is_empty() { continue; }
        let crystals = game.state()["crystals"].as_i64().unwrap();
        let kind = towers[built % towers.len()];
        if built < 8 && crystals >= [100, 150, 200, 120][kind] {
            game.key(["1", "2", "3", "4"][kind]).unwrap();
            press_spot(&mut game, &format!("at {} {}", squares[built].1, squares[built].2));
            built += 1;
        } else if upgrades && built == 8 && crystals > 330 {
            let towers = game.state()["towers"].as_array().unwrap().clone();
            if let Some(t) = towers.iter().filter(|t| t["level"].as_i64().unwrap() < 3).min_by_key(|t| t["level"].as_i64().unwrap()) {
                let at = format!("at {} {}", t["x"], t["z"]);
                press_spot(&mut game, &at);
                press_spot(&mut game, "upgrade");
                press_spot(&mut game, &at);
            }
        }
    }
    panic!("never ends");
}

/// Every map can be won with the towers that have joined by then, and is lost without any. On the last two, eight towers that
/// are never made better don't win.
#[test]
fn goo_defense_is_won_by_building_and_lost_without() {
    let mut told = Vec::new();
    std::thread::scope(|scope| {
        let maps: Vec<_> = (1..=8).map(|stage| scope.spawn(move || {
            let mix: &[usize] = match stage { 1 => &[0], 2 => &[0, 1], _ => &[0, 1, 0, 2] };
            let best = defend(stage, mix, true);
            let plain = defend(stage, mix, false);
            (stage, best.state()["phase"] == "won", best.state()["hearts"].clone(), best.state()["wave"].clone(), plain.state()["phase"] == "won", plain.state()["wave"].clone(), defend(stage, &[], false).state()["phase"] == "won")
        })).collect();
        told.extend(maps.into_iter().map(|map| map.join().unwrap()));
    });
    for map in &told { println!("{map:?}"); }
    for (stage, best, _, _, plain, _, none) in told {
        assert!(best, "map {stage} can't be won by building");
        assert!(!none, "map {stage} is won with nothing built");
        assert!(!plain || stage < 7, "map {stage} is won without making a tower better");
    }
}

/// The maps after the eight go on without end. Each can be won, and none by building nothing.
#[test]
fn goo_defense_goes_on_with_maps_that_can_be_won() {
    std::thread::scope(|scope| {
        for stage in [9, 13, 22, 24, 29, 32, 60] {
            scope.spawn(move || {
                let best = defend(stage, &[0, 1, 0, 2], true);
                println!("map {stage}: wave {} with {} hearts", best.state()["wave"], best.state()["hearts"]);
                assert_eq!(best.state()["phase"], "won", "map {stage} can't be won by building");
                assert_eq!(defend(stage, &[], false).state()["phase"], "lost", "map {stage} is won with nothing built");
            });
        }
    });
    let mut game = defense_at(12);
    set_up(&mut game, |state| {
        state["stars"] = json!([3, 3, 3, 3, 3, 3, 3, 2]);
        state["reached"] = json!(12);
        state["wave"] = json!(99);
    });
    game.frame(0.05).unwrap();
    assert_eq!((&game.state()["phase"], &game.state()["reached"], game.state()["stars"].as_array().unwrap().len()), (&json!("won"), &json!(13), 8));
    press_spot(&mut game, "map");
    press_spot(&mut game, "far");
    assert_eq!((&game.state()["phase"], &game.state()["stage"]), (&json!("play"), &json!(13)));

    // A game that was finished when there were only eight goes on to the ninth
    set_up(&mut game, |state| state["reached"] = json!(8));
    press_spot(&mut game, "map");
    press_spot(&mut game, "far");
    assert_eq!(game.state()["stage"], 9);
}

/// Every path of every map goes from the top to the same crystal one square at a time, with room beside it to build.
#[test]
fn goo_defense_maps_fit_together() {
    let mut seen = std::collections::HashSet::new();
    for stage in 1..=40 {
        let game = defense_at(stage);
        let state = game.state();
        let paths = state["paths"].as_array().unwrap();
        assert!(seen.insert(state["paths"].to_string()), "map {stage} has the paths of one before");
        for path in paths {
            let squares: std::collections::HashSet<_> = path.as_array().unwrap().iter().map(|p| p.to_string()).collect();
            assert_eq!(squares.len(), path.as_array().unwrap().len(), "map {stage} crosses itself");
            let path: Vec<(i64, i64)> = path.as_array().unwrap().iter().map(|p| (p[0].as_i64().unwrap(), p[1].as_i64().unwrap())).collect();
            assert!(path.windows(2).all(|p| (p[0].0 - p[1].0).abs() + (p[0].1 - p[1].1).abs() == 1), "map {stage}");
            assert!(path.iter().all(|p| (0..9).contains(&p.0)) && (1..8).contains(&path[path.len() - 1].0), "map {stage} leaves the screen");
            assert_eq!((path[0].1, path[path.len() - 1].1), (-1, 10), "map {stage}");
            assert_eq!(state["paths"][0].as_array().unwrap().last().unwrap(), &json!([path[path.len() - 1].0, 10]), "map {stage}");
            for block in state["blocks"].as_array().unwrap() {
                assert!(!path.contains(&(block[0].as_i64().unwrap(), block[1].as_i64().unwrap())), "map {stage}: {block} is on the path");
            }
        }
        let room = game.spots().iter().filter(|spot| spot.id.starts_with("at ")).count();
        assert!(room >= 15, "map {stage} has room for only {room} towers");
    }
}

#[test]
fn goo_defense_towers_cost_crystals_and_give_some_back() {
    let mut game = defense_at(3);
    set_up(&mut game, |state| state["crystals"] = json!(320));
    for taken in ["at 2 1", "at 2 2"] {
        assert!(!game.spots().iter().any(|spot| spot.id == taken), "{taken} is the path or a broken wall");
    }
    press_spot(&mut game, "at 5 2");
    assert_eq!((&game.state()["crystals"], game.state()["towers"].as_array().unwrap().len()), (&json!(220), 1));
    press_spot(&mut game, "at 5 2");
    press_spot(&mut game, "upgrade");
    assert_eq!((&game.state()["crystals"], &game.state()["towers"][0]["level"]), (&json!(130), &json!(2)));
    press_spot(&mut game, "sell");
    assert_eq!((&game.state()["crystals"], game.state()["towers"].as_array().unwrap().len()), (&json!(260), 0));
    // Not enough for a second wizard
    press_spot(&mut game, "wizard");
    press_spot(&mut game, "at 5 0");
    press_spot(&mut game, "at 6 0");
    assert_eq!(game.state()["towers"].as_array().unwrap().len(), 1);
}

/// A lamp makes the tower beside it shoot faster, a shield takes something from every hit, and a goo with a bow falls into two.
#[test]
fn goo_defense_has_lamps_shields_and_goos_that_split() {
    let foe = |kind: &str, hp: f64| json!([{ "id": 90, "kind": kind, "hp": hp, "most": hp, "far": 12.0, "slow": 0.0, "way": 0 }]);
    let tower = |kind: &str, x: i64, z: i64| json!({ "kind": kind, "x": x, "z": z, "level": 1, "wait": 0.0, "turn": 0.0, "kick": 0.0 });
    // How much is left of a goo after a few seconds beside some towers
    let left = |kind: &str, towers: Value| {
        let mut game = defense_at(5);
        set_up(&mut game, |state| {
            state["towers"] = towers.clone();
            state["foes"] = foe(kind, 1000.0);
        });
        for _ in 0..60 { game.frame(0.05).unwrap(); }
        game.state()["foes"][0]["hp"].as_f64().unwrap()
    };
    let alone = left("gloom", json!([tower("cannon", 2, 3)]));
    assert!(alone < 1000.0);
    assert!(left("gloom", json!([tower("cannon", 2, 3), tower("lamp", 3, 4)])) < alone);
    assert_eq!(left("gloom", json!([tower("cannon", 2, 3), tower("lamp", 5, 4)])), alone, "it's too far away");
    assert!(left("shell", json!([tower("cannon", 2, 3)])) > alone);

    let mut game = defense_at(6);
    set_up(&mut game, |state| {
        state["towers"] = json!([tower("cannon", 3, 3)]);
        state["foes"] = foe("split", 10.0);
    });
    wait_for(&mut game, |g| g.state()["foes"][0]["kind"] != "split");
    let foes = game.state()["foes"].as_array().unwrap().clone();
    assert_eq!(foes.iter().filter(|f| f["kind"] == "drip").count(), 2, "{foes:?}");
    assert_ne!(foes[0]["id"], foes[1]["id"]);
}

/// Nothing moves while somebody talks, each new tower joins on its map, and a win opens the next one and keeps its stars.
#[test]
fn goo_defense_tells_its_story_and_keeps_its_stars() {
    let mut game = open("goo-defense", 0, 3).unwrap();
    for _ in 0..40 { game.frame(0.05).unwrap(); }
    assert_eq!(game.state()["rest"].as_f64(), Some(20.0));
    press_spot(&mut game, "next");
    for _ in 0..10 { game.frame(0.05).unwrap(); }
    press_spot(&mut game, "next");
    assert_eq!(game.state()["talk"], json!([]));
    let joined = |game: &Player| ["cannon", "slimer", "wizard", "lamp"].iter().filter(|kind| game.spots().iter().any(|spot| spot.id == **kind)).count();
    assert_eq!([1, 2, 3, 4, 5, 8].map(|stage| joined(&defense_at(stage))), [1, 2, 3, 3, 4, 4]);

    set_up(&mut game, |state| {
        state["wave"] = json!(6);
        state["hearts"] = json!(12);
    });
    game.frame(0.05).unwrap();
    assert_eq!((&game.state()["phase"], &game.state()["stars"], &game.state()["reached"]), (&json!("won"), &json!([2]), &json!(2)));
    press_spot(&mut game, "map");
    assert!(game.spots().iter().any(|spot| spot.id == "stop2") && !game.spots().iter().any(|spot| spot.id == "stop3"));
    press_spot(&mut game, "stop1");
    set_up(&mut game, |state| {
        state["wave"] = json!(6);
        state["hearts"] = json!(3);
    });
    game.frame(0.05).unwrap();
    assert_eq!((&game.state()["won"], &game.state()["stars"]), (&json!(1), &json!([2])), "the best is kept");
}

/// A game kept from before the story goes on where it was, on the same map with the same towers.
#[test]
fn goo_defense_opens_a_save_from_before_its_story() {
    for stage in [2, 3, 5] {
        let path = defense_at(stage).state()["paths"][0].clone();
        let mut game = open("goo-defense", 0, 3).unwrap();
        let old = json!({
            "path": path, "towers": [{ "kind": "wizard", "x": 5, "z": 1, "level": 2, "wait": 0.2, "turn": 180.0, "kick": 0.0 }], "foes": [{ "id": 4, "kind": "boss", "hp": 50.0, "most": 90.0, "far": 5.0, "slow": 0.0 }],
            "shots": [], "hearts": 11, "crystals": 77, "wave": 5, "coming": ["gloom"], "gap": 0.0, "rest": 20.0, "picked": "wizard", "chosen": -1, "fast": false, "next_id": 5, "squares": [], "time": 9.0, "lost": false
        });
        let mut saved: Value = serde_json::from_str(&game.save()).unwrap();
        saved["state"] = old;
        assert!(game.restore(&saved.to_string()).unwrap());
        game.frame(0.05).unwrap();
        game.items(false).unwrap();
        let state = game.state();
        assert_eq!((&state["stage"], &state["reached"], &state["hearts"], &state["crystals"], &state["wave"], &state["towers"][0]["level"]), (&json!(stage), &json!(stage), &json!(11), &json!(77), &json!(5), &json!(2)));
        assert_eq!(state["foes"].as_array().unwrap().len(), 2);
    }
}

/// Builds a level of Goo Tower by dropping each block where it lies lowest and best held up. Says whether it's done in one go.
fn build_tower(stage: i64, seed: u64) -> bool {
    let mut game = open("goo-tower", 0, seed).unwrap();
    set_up(&mut game, |state| {
        state["stage"] = json!(stage);
        state["phase"] = json!("lost");
    });
    game.key("Enter").unwrap();
    assert_eq!((&game.state()["phase"], &game.state()["stage"]), (&json!("play"), &json!(stage)));
    for _ in 0..40 {
        wait_for(&mut game, |g| {
            let s = g.state();
            s["phase"] != "play" || (s["held"].as_i64().unwrap() >= 0 && s["still"].as_f64().unwrap() >= 1.0)
        });
        let state = game.state().clone();
        if state["phase"] != "play" {
            return state["phase"] == "won";
        }
        let number = |v: &Value| v.as_f64().unwrap();
        // Tall ones are laid flat.
        if state["held"] == 2 { game.key("ArrowUp").unwrap(); }
        let wide = [1.15, 2.0, 1.7, 1.1, 1.55, 2.7][state["held"].as_i64().unwrap() as usize];
        let boxes: Vec<[f64; 3]> = state["things"].as_array().unwrap().iter().map(|t| {
            let (sin, cos) = number(t.get("angle").unwrap_or(&json!(0.0))).to_radians().sin_cos();
            let (w, h) = (number(&t["w"]), number(&t["h"]));
            let (w, h) = (w * cos.abs() + h * sin.abs(), w * sin.abs() + h * cos.abs());
            [number(&t["x"]) - w / 2.0, number(&t["x"]) + w / 2.0, number(&t["y"]) - h / 2.0]
        }).collect();
        let mut best = (f64::MAX, 0.0);
        for i in -30..=30 {
            let x = i as f64 * 0.08;
            let floor = |at: f64| boxes.iter().filter(|b| b[0] <= at && at <= b[1]).map(|b| b[2]).fold(3.0, f64::min);
            let tops: Vec<f64> = (0..=10).map(|p| floor(x + wide * (p as f64 / 10.0 - 0.5) * 1.06)).collect();
            let top = tops.iter().copied().fold(3.0, f64::min);
            let held: Vec<usize> = (0..=10).filter(|&p| tops[p] < top + 0.12).collect();
            let gap = tops.iter().map(|t| t - top).sum::<f64>();
            let tips = held[0] >= 4 || held[held.len() - 1] <= 6;
            // (Nothing lies well on a ball)
            let on_ball = state["things"].as_array().unwrap().iter().zip(&boxes).any(|(t, b)| t["ball"] == true && b[0] < x + wide / 2.0 && b[1] > x - wide / 2.0);
            let worth = -top + gap * 0.25 + if on_ball { 15.0 } else { 0.0 } + if tips { 20.0 } else { 0.0 } + x.abs() * 0.05;
            if worth < best.0 { best = (worth, x); }
        }
        tap_at(&mut game, (0.5 + best.1 / 7.2) as f32, 0.8);
        game.frame(1.0 / 60.0).unwrap();
    }
    false
}

#[test]
fn goo_tower_levels_can_be_built() {
    for stage in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 16, 20] {
        let done = (1..7).filter(|&seed| build_tower(stage, seed)).count();
        println!("level {stage}: {done} of 6");
        assert!(done >= 2, "level {stage} was built {done} times of 6");
    }
}

#[test]
fn a_goo_tower_block_that_falls_costs_a_heart_and_comes_back() {
    let mut game = open("goo-tower", 0, 1).unwrap();
    let left = |g: &Player| g.state()["queue"].as_array().unwrap().len();
    let before = left(&game);
    tap_at(&mut game, 0.02, 0.8);
    wait_for(&mut game, |g| g.state()["hearts"] == 2);
    assert_eq!(left(&game), before, "one was taken and one came back");
    for _ in 0..2 {
        wait_for(&mut game, |g| g.state()["held"].as_i64().unwrap() >= 0);
        tap_at(&mut game, 0.02, 0.8);
    }
    wait_for(&mut game, |g| g.state()["phase"] == "lost");
}

#[test]
fn goo_studio_dresses_saves_and_wears_again() {
    let mut game = open("goo-studio", 0, 1).unwrap();
    press_spot(&mut game, "wear crown");
    assert_eq!(game.state()["look"]["wears"]["head"], json!(["crown", ""]));
    press_spot(&mut game, "color blue");
    press_spot(&mut game, "group back");
    press_spot(&mut game, "wear wings");
    assert_eq!(game.state()["look"]["wears"], json!({ "head": ["crown", "blue"], "back": ["wings", ""] }));
    press_spot(&mut game, "look 2");
    // The same thing again takes it off.
    press_spot(&mut game, "wear wings");
    assert_eq!(game.state()["look"]["wears"], json!({ "head": ["crown", "blue"] }));
    press_spot(&mut game, "group body");
    press_spot(&mut game, "color green");
    press_spot(&mut game, "mood sad");
    assert_eq!((&game.state()["look"]["color"], &game.state()["look"]["mood"]), (&json!("green"), &json!("sad")));
    press_spot(&mut game, "look 2");
    assert_eq!((&game.state()["look"]["color"], &game.state()["look"]["wears"]["back"]), (&json!("pink"), &json!(["wings", ""])));
    press_spot(&mut game, "clear 2");
    assert_eq!(game.state()["saved"][2], Value::Null);
    assert!(game.undo().unwrap());
    assert_eq!(game.state()["saved"][2]["wears"]["head"][0], "crown");
}

#[test]
fn everything_in_goo_studio_can_be_worn() {
    let mut game = open("goo-studio", 0, 1).unwrap();
    let groups = game.data().content["groups"].clone();
    let mut seen = 0;
    for group in groups.as_array().unwrap() {
        press_spot(&mut game, &format!("group {}", group["id"].as_str().unwrap()));
        for thing in group["things"].as_array().into_iter().flatten() {
            press_spot(&mut game, &format!("wear {}", thing.as_str().unwrap()));
            assert_eq!(game.state()["look"]["wears"][group["id"].as_str().unwrap()][0], *thing);
            game.items(false).unwrap();
            seen += 1;
        }
    }
    assert_eq!(seen, fabric_engine_web::WEARS.len(), "each thing a goo can wear is in the studio");
    for _ in 0..60 {
        press_spot(&mut game, "dice");
        game.items(false).unwrap();
    }
}

#[test]
fn a_drag_turns_the_goo_in_goo_studio() {
    let mut game = open("goo-studio", 0, 1).unwrap();
    game.pointer(PointerPhase::Down, 0.4, 0.7).unwrap();
    for i in 1..=5 { game.pointer(PointerPhase::Move, 0.4 + i as f32 * 0.05, 0.7).unwrap(); game.items(false).unwrap(); }
    game.pointer(PointerPhase::Up, 0.65, 0.7).unwrap();
    let turned = game.state()["turn"].as_f64().unwrap();
    assert!((turned - 65.0).abs() < 5.0, "{turned}");
}

/// Plays the whole of Goo Realms: chests and the key first, then the door and the way on, fighting what comes near.
/// The shield stops goo balls and bumps for as long as it's held, whichever finger went down first and while walking at them.
#[test]
fn goo_realms_shield_stops_everything_while_its_held() {
    let start = |ball: bool| {
        let mut game = open("goo-realms", 0, 3).unwrap();
        set_up(&mut game, |state| {
            state["x"] = json!(4.5);
            state["z"] = json!(5.5);
            state["calm"] = json!(0.0);
            state["talk"] = json!([]);
            let foe = |kind: &str| json!([{ "id": 1, "kind": kind, "x": 8.5, "z": 5.5, "hp": 50, "most": 50, "think": 0.3, "hurt": 0.0, "dx": 0.0, "dz": 0.0, "hop": 0.0, "plan": 0, "seen": true }]);
            state["foes"] = if ball { foe("s") } else { foe("G") };
        });
        game
    };
    let shield = (0.64, 1.485);
    for ball in [true, false] {
        let mut open_to_it = start(ball);
        run_for(&mut open_to_it, 5.0);
        assert!(open_to_it.state()["hearts"].as_i64().unwrap() < 5, "without the shield it hurts");
        for shield_first in [true, false] {
            let mut game = start(ball);
            let stick = |game: &mut Player, finger: u32| {
                game.touch(finger, PointerPhase::Down, 0.24, 1.3).unwrap();
                game.touch(finger, PointerPhase::Move, 0.34, 1.3).unwrap();
            };
            if !shield_first { stick(&mut game, 0); }
            game.touch(u32::from(!shield_first), PointerPhase::Down, shield.0, shield.1).unwrap();
            if shield_first { stick(&mut game, 1); }
            for _ in 0..100 {
                run_for(&mut game, 0.05);
                assert_eq!((&game.state()["block"], &game.state()["hearts"]), (&json!(true), &json!(5)), "ball {ball}, shield first {shield_first}: {:?}", game.state()["balls"]);
            }
        }
    }
}

/// Players get time to look around in a new realm: no foe is close, and none comes until they set off.
#[test]
fn goo_realms_lets_players_settle_in_before_any_foe_comes() {
    let mut game = open("goo-realms", 0, 3).unwrap();
    for area in 0..4 {
        set_up(&mut game, |state| {
            state["talk"] = json!([]);
            state["area"] = json!(area);
            state["down"] = json!(true);
        });
        game.key(" ").unwrap();
        let state = game.state();
        assert_eq!((&state["area"], &state["down"]), (&json!(area), &json!(false)));
        let far = |foe: &Value| (foe["x"].as_f64().unwrap() - state["x"].as_f64().unwrap()).hypot(foe["z"].as_f64().unwrap() - state["z"].as_f64().unwrap());
        let nearest = state["foes"].as_array().unwrap().iter().map(far).fold(99.0, f64::min);
        assert!(nearest > 5.5, "a foe starts {nearest} squares away in realm {area}");
        run_for(&mut game, 20.0);
        assert!(game.state()["foes"].as_array().unwrap().iter().all(|f| f["seen"] == false), "realm {area}'s foes come before the player moves");
        assert_eq!(game.state()["hearts"], game.state()["most"]);
    }
}

/// Nothing moves while somebody talks, a line can't be tapped away at once, and the rest can be skipped by touch or by key.
#[test]
fn goo_realms_waits_for_its_story() {
    let mut game = open("goo-realms", 0, 3).unwrap();
    let first = game.state().clone();
    assert!(first["talk"].as_array().unwrap().len() > 1);
    game.key(" ").unwrap();
    assert_eq!(game.state()["said"], 0, "too soon after it showed");
    game.key_up(" ");
    game.key("w").unwrap();
    run_for(&mut game, 1.0);
    assert_eq!((&game.state()["x"], &game.state()["z"]), (&first["x"], &first["z"]));
    game.key_up("w");
    game.key(" ").unwrap();
    assert_eq!(game.state()["said"], 1);
    game.key("r").unwrap();
    assert_eq!((&game.state()["talk"], &game.state()["potions"]), (&json!([]), &json!(1)), "skipping drinks nothing");
    let mut touched = open("goo-realms", 0, 3).unwrap();
    touched.pointer(PointerPhase::Down, 0.85, 1.49).unwrap();
    touched.pointer(PointerPhase::Up, 0.85, 1.49).unwrap();
    assert_eq!(touched.state()["talk"], json!([]));
}

/// An adventure saved before the story goes on in the same realm, with everything earned.
#[test]
fn goo_realms_opens_a_save_from_before_its_story() {
    let mut game = open("goo-realms", 0, 3).unwrap();
    set_up(&mut game, |state| {
        for new in ["talk", "told", "said", "quiet", "color", "ending", "pools", "beds", "freed", "met", "half", "lever", "king"] { state.as_object_mut().unwrap().remove(new); }
        state["area"] = json!(2);
        state["level"] = json!(4);
    });
    game.items(false).unwrap();
    run_for(&mut game, 0.2);
    assert_eq!((&game.state()["area"], &game.state()["level"], &game.state()["freed"]), (&json!(2), &json!(4), &json!(false)));
    assert!(!game.state()["talk"].as_array().unwrap().is_empty());
}

#[test]
fn goo_realms_can_be_finished() {
    let mut game = open("goo-realms", 0, 4).unwrap();
    let (mut deaths, mut reached) = (0, 0);
    for _ in 0..30 * 60 * 25 {
        let s = game.state().clone();
        if game.is_finished() { break; }
        let number = |v: &Value| v.as_f64().unwrap();
        if !s["talk"].as_array().unwrap().is_empty() {
            for key in ["a", "d", "w", "s", "f"] { game.key_up(key); }
            game.key(" ").unwrap();
            game.key_up(" ");
            game.frame(1.0 / 30.0).unwrap();
            continue;
        }
        if s["down"] == true {
            deaths += 1;
            assert!(deaths < 12, "stuck in realm {}", s["area"]);
            game.key(" ").unwrap();
            game.key_up(" ");
            continue;
        }
        reached = reached.max(s["area"].as_i64().unwrap());
        let (x, z) = (number(&s["x"]), number(&s["z"]));
        let near = s["foes"].as_array().unwrap().iter().map(|f| ((number(&f["x"]) - x).hypot(number(&f["z"]) - z), f)).min_by(|a, b| a.0.total_cmp(&b.0));
        if number(&s["hearts"]) < 3.0 && number(&s["potions"]) > 0.0 { game.key("r").unwrap(); }
        let ring = s["rings"].as_array().unwrap().iter().any(|r| ((number(&r["x"]) - x).hypot(number(&r["z"]) - z) - number(&r["far"])).abs() < 0.8);
        let ball = s["balls"].as_array().unwrap().iter().any(|b| b["mine"] == false && (number(&b["x"]) - x).hypot(number(&b["z"]) - z) < 1.2);
        if ring || ball { let _ = game.key("f").unwrap(); } else { game.key_up("f") }
        // Where to go: by steps from square to square
        let map: Vec<Vec<char>> = s["map"].as_array().unwrap().iter().map(|r| r.as_array().unwrap().iter().map(|c| c.as_str().unwrap().chars().next().unwrap()).collect()).collect();
        let start = (x as usize, z as usize);
        let mut from = std::collections::HashMap::from([(start, start)]);
        let mut next = std::collections::VecDeque::from([start]);
        let king = s["foes"].as_array().unwrap().iter().find(|f| f["kind"] == "B" || f["kind"] == "M").map(|f| (number(&f["x"]) as usize, number(&f["z"]) as usize));
        let mut found: Vec<(i32, (usize, usize))> = Vec::new();
        while let Some(at) = next.pop_front() {
            let c = map[at.1][at.0];
            let guarded = s["foes"].as_array().unwrap().iter().any(|f| f["kind"] == "M");
            let rank = match c { 'C' => 0, 'K' => 1, 'D' if s["has_key"] == true => 2, 'T' => 3, 'F' if !guarded => 4, 'P' if s["freed"] == true => 5, _ if Some(at) == king => 6, 'L' => 7, _ => 9 };
            if rank < 9 { found.push((rank, at)); }
            if "CTtLFfX".contains(c) || (c == 'D' && s["has_key"] != true) { continue; }
            for to in [(at.0 + 1, at.1), (at.0 - 1, at.1), (at.0, at.1 + 1), (at.0, at.1 - 1)] {
                if !"#~r".contains(map[to.1][to.0]) && !from.contains_key(&to) {
                    from.insert(to, at);
                    next.push_back(to);
                }
            }
        }
        let (_, mut to) = *found.iter().min_by_key(|f| f.0).unwrap_or_else(|| panic!("nowhere to go in realm {}", s["area"]));
        while from[&to] != start && to != start { to = from[&to]; }
        let (mut dx, mut dz) = (to.0 as f64 + 0.5 - x, to.1 as f64 + 0.5 - z);
        let bush = "oL".contains(map[to.1][to.0]);
        if map[to.1][to.0] == 'T' && number(&s["magic"]) >= 1.0 { game.key("e").unwrap(); game.key_up("e"); }
        if let Some((far, foe)) = near {
            let guard = foe["kind"] == "B" || foe["kind"] == "M";
            let reach = if guard { 2.3 } else { 1.4 };
            if far < reach || bush { game.key(" ").unwrap(); game.key_up(" "); }
            if far < 0.95 { (dx, dz) = (x - number(&foe["x"]), z - number(&foe["z"])); }
            if far < 5.0 && far > 2.0 && number(&s["magic"]) >= 1.0 && guard { game.key("e").unwrap(); game.key_up("e"); }
        } else if bush { game.key(" ").unwrap(); game.key_up(" "); }
        for (key, on) in [("a", dx < -0.12), ("d", dx > 0.12), ("w", dz < -0.12), ("s", dz > 0.12)] {
            if on { let _ = game.key(key).unwrap(); } else { game.key_up(key) }
        }
        game.frame(1.0 / 30.0).unwrap();
    }
    let s = game.state();
    println!("realms: reached {reached}, {deaths} deaths, map row {}, level {}, {} seconds, {}", s["z"], s["level"], s["time"], s["hearts"]);
    assert!(game.has_won(), "reached realm {reached}: at {} {}", s["x"], s["z"]);
}

/// Tends Goo Valley for some hours of play: picks, plants, cooks, fills orders, and builds what it can.
#[test]
fn goo_valley_grows_from_a_few_fields_to_a_village() {
    let mut game = open("goo-valley", 0, 6).unwrap();
    let mut now = 1_700_000_000;
    let count = |s: &Value, id: &str| s["stock"][id].as_i64().unwrap_or(0);
    let content = game.data().content.clone();
    let find = |list: &str, id: &str| content[list].as_array().unwrap().iter().find(|x| x["id"] == id).unwrap().clone();
    let mut levels = Vec::new();
    for turn in 0..2000 {
        now += 15;
        game.set_clock(now);
        game.frame(0.05).unwrap();
        let s = game.state().clone();
        let level = s["level"].as_i64().unwrap();
        if levels.len() < level as usize { levels.push(turn / 4); }
        if level >= 7 && ["mill", "pot", "oven"].iter().all(|b| s["things"].as_array().unwrap().iter().any(|t| t["kind"] == *b)) { break; }
        // Orders first
        press_spot(&mut game, "tab orders");
        for i in 0..3 {
            let s = game.state().clone();
            let needs = s["orders"][i]["needs"].as_object().unwrap().clone();
            if needs.iter().all(|(id, n)| count(&s, id) >= n.as_i64().unwrap()) {
                press_spot(&mut game, &format!("card {i}"));
                let after = game.state();
                assert_eq!(after["coins"].as_i64().unwrap(), s["coins"].as_i64().unwrap() + s["orders"][i]["pays"].as_i64().unwrap());
            }
        }
        // Then what the orders still need: made if it's made, grown if not
        let s = game.state().clone();
        let mut wanted: std::collections::BTreeMap<String, i64> = Default::default();
        for o in s["orders"].as_array().unwrap() { for (id, n) in o["needs"].as_object().unwrap() { *wanted.entry(id.clone()).or_default() += n.as_i64().unwrap(); } }
        for recipe in ["pie", "bread", "soup", "jam", "flour"] {
            let short = wanted.get(recipe).copied().unwrap_or(0) - count(&s, recipe);
            if short > 0 {
                let r = find("recipes", recipe);
                for (id, n) in r["needs"].as_object().unwrap() { *wanted.entry(id.clone()).or_default() += n.as_i64().unwrap() * short; }
                let there = s["things"].as_array().unwrap().iter().any(|t| t["kind"] == r["at"]);
                if there && r["needs"].as_object().unwrap().iter().all(|(id, n)| count(game.state().as_object().map(|_| &s).unwrap(), id) >= n.as_i64().unwrap()) {
                    press_spot(&mut game, "tab craft");
                    press_spot(&mut game, &format!("card {recipe}"));
                }
            }
        }
        let crop = ["star", "pumpkin", "berry", "carrot", "wheat"].into_iter()
            .filter(|c| find("crops", c)["level"].as_i64().unwrap() <= level)
            .max_by_key(|c| wanted.get(*c).copied().unwrap_or(0) - count(&s, c)).unwrap();
        press_spot(&mut game, "tab farm");
        press_spot(&mut game, &format!("card {crop}"));
        for t in s["things"].as_array().unwrap() {
            let at = format!("at {} {}", t["c"], t["r"]);
            if t["kind"] == "field" { press_spot(&mut game, &at); press_spot(&mut game, &at); }
            else if t["job"].as_str().is_some_and(|j| !j.is_empty()) { press_spot(&mut game, &at); }
        }
        // And something new, when there are coins for it
        let s = game.state().clone();
        let coins = s["coins"].as_i64().unwrap();
        let built = |kind: &str| s["things"].as_array().unwrap().iter().filter(|t| t["kind"] == kind).count();
        let next = ["mill", "pot", "oven"].into_iter().find(|b| built(b) == 0 && find("builds", b)["level"].as_i64().unwrap() <= level);
        let build = next.filter(|b| coins >= find("builds", b)["cost"].as_i64().unwrap() + 20).or((next.is_none() && built("field") < 12 && coins > 80).then_some("field"));
        if let Some(build) = build {
            let free = (0..49).map(|i| (i % 7, i / 7)).find(|(c, r)| !s["things"].as_array().unwrap().iter().any(|t| t["c"] == *c && t["r"] == *r)).unwrap();
            press_spot(&mut game, "tab build");
            press_spot(&mut game, &format!("card {build}"));
            press_spot(&mut game, &format!("at {} {}", free.0, free.1));
            assert_eq!(game.state()["things"].as_array().unwrap().len(), s["things"].as_array().unwrap().len() + 1, "{build} was built");
        }
    }
    let s = game.state();
    println!("valley: level {} with {} coins, {} orders filled, minutes to each level {levels:?}", s["level"], s["coins"], s["filled"]);
    assert!(s["level"].as_i64().unwrap() >= 7, "level {}", s["level"]);
}

#[test]
fn goo_valley_goes_on_while_its_closed() {
    let mut game = open("goo-valley", 0, 6).unwrap();
    game.set_clock(1_700_000_000);
    game.frame(0.05).unwrap();
    press_spot(&mut game, "at 2 4");
    assert_eq!(game.state()["things"].as_array().unwrap().iter().filter(|t| t["crop"] == "wheat").count(), 3);
    let saved = game.save();
    let ripe = |seconds: i64| {
        let mut later = open("goo-valley", 0, 6).unwrap();
        assert!(later.restore(&saved).unwrap());
        later.set_clock(1_700_000_000 + seconds);
        later.frame(0.05).unwrap();
        later.status().unwrap().status
    };
    assert!(ripe(5).contains("2 ripe"), "{}", ripe(5));
    assert!(ripe(3600).contains("3 ripe"), "{}", ripe(3600));
    // Even when the clock was set back, such as by going to another time zone, nothing is stuck for hours.
    let mut game = open("goo-valley", 0, 6).unwrap();
    assert!(game.restore(&saved).unwrap());
    for later in [-7200, -7170] {
        game.set_clock(1_700_000_000 + later);
        game.frame(0.05).unwrap();
    }
    assert!(game.status().unwrap().status.contains("3 ripe"));
}

/// With a controller, the chosen cell stays chosen while its digit is picked from the buttons.
#[test]
fn sudoku_can_be_filled_in_with_a_controller() {
    let mut game = open("sudoku", 0, 7).unwrap();
    let digits = |game: &Player| game.state()["digits"].clone();
    game.key("ArrowRight").unwrap();
    assert_eq!((&game.state()["row"], &game.state()["col"], &digits(&game)[0][1]), (&json!(0), &json!(1), &json!(0)));
    game.key("Jump").unwrap();
    while game.focused_spot().as_deref() != Some("7") { game.key("ArrowRight").unwrap(); }
    game.key("Enter").unwrap();
    assert_eq!(digits(&game)[0][1], json!(7));
    game.key("Jump").unwrap();
    game.key("ArrowDown").unwrap();
    assert_eq!((&game.state()["row"], &game.state()["col"]), (&json!(1), &json!(1)));
}

/// Steers Goo Multiplier's army for a stage: to the better gates, or always the worse ones, and away from blades.
fn run_multiplier(stage: i64, seed: u64, well: bool) -> Value {
    let mut game = open("goo-multiplier", 0, seed).unwrap();
    for _ in 1..stage {
        set_up(&mut game, |state| state["phase"] = json!("won"));
        game.key(" ").unwrap();
    }
    assert_eq!(game.state()["stage"], json!(stage));
    for _ in 0..4000 {
        let state = game.state();
        if state["phase"] != "run" { return state; }
        let army = state["army"].as_i64().unwrap();
        let after = |side: &Value| {
            let by = side["by"].as_i64().unwrap();
            match side["op"].as_str().unwrap() { "+" => army + by, "-" => (army - by).max(1), "×" => army * by, _ => (army + by - 1) / by }
        };
        let next = &state["things"][0];
        let x = state["x"].as_f64().unwrap();
        let to = match next["kind"].as_str().unwrap() {
            "gate" => if (after(&next["right"]) > after(&next["left"])) == well { 1.0 } else { -1.0 },
            "blade" => {
                // Where it will be by then
                let left = (next["at"].as_f64().unwrap() - state["far"].as_f64().unwrap()) / 6.5;
                let blade = ((state["time"].as_f64().unwrap() + left) * 1.5 + next["swing"].as_f64().unwrap()).sin();
                if blade > 0.0 { -1.6 } else { 1.6 }
            }
            _ => 0.0,
        };
        game.key_up("ArrowLeft");
        game.key_up("ArrowRight");
        if to - x > 0.1 { game.key("ArrowRight").unwrap(); } else if x - to > 0.1 { game.key("ArrowLeft").unwrap(); }
        run_for(&mut game, 0.05);
    }
    panic!("the stage never ends");
}

#[test]
fn goo_multiplier_is_won_by_the_better_gates_and_lost_by_the_worse() {
    let mut lost = 0;
    for stage in 1..=10 {
        for seed in 1..=4 {
            let end = run_multiplier(stage, seed, true);
            assert_eq!(end["phase"], "won", "stage {stage}, seed {seed}: {end}");
            lost += i32::from(run_multiplier(stage, seed, false)["phase"] == "lost");
        }
    }
    assert!(lost >= 36, "the gates hardly matter: {lost} of 40 were lost by always taking the worse one");
}

/// Pulls pins in an order, letting everything settle after each, and gives what came of it with the gems saved.
fn pull_pins(room: usize, order: &[usize]) -> (String, i64, i64) {
    let mut game = open("pull-the-goo", 0, 1).unwrap();
    game.act(&json!(["set", { "room": room, "phase": "lost" }])).unwrap();
    game.act(&json!(["spot", "again"])).unwrap();
    for pin in order {
        run_for(&mut game, 5.0);
        if game.state()["phase"] != "play" {
            break;
        }
        game.act(&json!(["spot", format!("pin{pin}")])).unwrap();
    }
    run_for(&mut game, 8.0);
    let state = game.state();
    (format!("{} {}", state["phase"].as_str().unwrap(), state["by"].as_str().unwrap()), state["saved"].as_i64().unwrap(), state["gems"].as_i64().unwrap())
}

#[test]
fn pull_the_goo_is_won_by_the_right_order_and_not_by_the_wrong_one() {
    let game: Value = serde_json::from_str(&std::fs::read_to_string("../webapp/root_files/game-data/pull-the-goo/game.json").unwrap()).unwrap();
    let rooms = &game["content"]["rooms"];
    std::thread::scope(|all| {
        for (room, plan) in rooms.as_array().unwrap().iter().enumerate() {
            all.spawn(move || {
                let order: Vec<usize> = serde_json::from_value(plan["order"].clone()).unwrap();
                let (ending, saved, gems) = pull_pins(room, &order);
                assert!(ending == "won " && saved * 6 >= gems * 5, "room {}: {ending}, {saved} of {gems}", room + 1);
                let wrong: Vec<usize> = (0..plan["pins"].as_array().unwrap().len()).rev().filter(|p| room != 1 || *p == 0).collect();
                let (ending, saved, gems) = pull_pins(room, &wrong);
                assert!(room == 0 || ending != "won " || saved * 6 < gems * 5, "room {} is as good in the wrong order", room + 1);
            });
        }
    });
}

/// Plays a night of Goo Survivor: stays away from the closest goos, goes for crystals, and takes the first upgrade that helps.
fn survive(seed: u64, night: i64, careful: bool) -> (bool, f64, i64, i64, usize) {
    let mut game = open("goo-survivor", 0, seed).unwrap();
    if night > 1 {
        game.act(&json!(["set", { "phase": "won", "wait": 0.0, "night": night - 1 }])).unwrap();
        game.act(&json!(["spot", "go"])).unwrap();
    }
    let mut down: Vec<&str> = Vec::new();
    let mut most = 0;
    for _ in 0..(400 * 15) {
        let state = game.state();
        most = most.max(state["foes"].as_array().unwrap().len());
        if state["phase"] != "play" {
            break;
        }
        let choice = state["choice"].as_array().unwrap();
        if !choice.is_empty() {
            let good = ["many", "rate", "power", "orbit", "pierce", "heart", "swift", "reach"];
            let best = (0..choice.len()).min_by_key(|&i| good.iter().position(|g| choice[i] == *g)).unwrap();
            game.act(&json!(["spot", format!("pick{best}")])).unwrap();
            continue;
        }
        let at = |v: &Value, name: &str| v[name].as_f64().unwrap();
        let (x, z) = (at(&state, "x"), at(&state, "z"));
        let (mut dx, mut dz) = (-x * 0.012, -z * 0.012);
        for f in state["foes"].as_array().unwrap() {
            let (fx, fz) = (x - at(f, "x"), z - at(f, "z"));
            let far = fx.hypot(fz).max(0.1);
            let near = if f["kind"] == "K" { 5.0 } else { 3.2 };
            if far < near {
                let push = (near - far) / far;
                // (Partly to the side, so it circles)
                dx += (fx * 1.0 - fz * 0.5) * push / far;
                dz += (fz * 1.0 + fx * 0.5) * push / far;
            }
        }
        if let Some((far, d)) = state["drops"].as_array().unwrap().iter().map(|d| ((at(d, "x") - x).hypot(at(d, "z") - z), d)).min_by(|a, b| a.0.total_cmp(&b.0)) {
            dx += (at(d, "x") - x) / far.max(0.1) * 0.5;
            dz += (at(d, "z") - z) / far.max(0.1) * 0.5;
        }
        let much = dx.hypot(dz).max(0.0001);
        let mut keys = Vec::new();
        if careful && much > 0.02 {
            if dx / much > 0.38 { keys.push("ArrowRight") } else if dx / much < -0.38 { keys.push("ArrowLeft") }
            if dz / much > 0.38 { keys.push("ArrowDown") } else if dz / much < -0.38 { keys.push("ArrowUp") }
        }
        for key in down.iter().filter(|k| !keys.contains(k)) {
            game.key_up(key);
        }
        for key in keys.iter().filter(|k| !down.contains(k)) {
            game.key(key).unwrap();
        }
        down = keys;
        game.frame(0.034).unwrap();
        game.frame(0.033).unwrap();
    }
    let state = game.state();
    (state["phase"] == "won", state["time"].as_f64().unwrap(), state["hearts"].as_i64().unwrap(), state["level"].as_i64().unwrap(), most)
}

#[test]
fn goo_survivor_can_be_won_by_moving_and_not_by_standing_still() {
    std::thread::scope(|all| {
        for seed in 1..4 {
            all.spawn(move || {
                let (won, time, hearts, level, most) = survive(seed, 1, true);
                assert!(won, "seed {seed} was lost after {time} seconds at level {level}");
                assert!(hearts > 0 && level > 5 && most > 8, "seed {seed}: {hearts} hearts, level {level}, {most} at once");
                assert!(!survive(seed, 1, false).0, "seed {seed} was won standing still");
            });
        }
    });
}

#[test]
fn goo_survivor_gives_time_at_the_start_and_waits_while_choosing() {
    let mut game = open("goo-survivor", 0, 1).unwrap();
    while game.state()["foes"].as_array().unwrap().is_empty() {
        game.frame(0.05).unwrap();
    }
    let state = game.state();
    assert!(state["time"].as_f64().unwrap() > 1.4);
    let foe = &state["foes"][0];
    assert!(foe["x"].as_f64().unwrap().hypot(foe["z"].as_f64().unwrap()) > 6.0);
    game.act(&json!(["set", { "choice": ["many", "heart", "swift"], "hearts": 1 }])).unwrap();
    let before = game.state();
    run_for(&mut game, 1.0);
    assert_eq!(game.state(), before);
    game.key("2").unwrap();
    let state = game.state();
    assert_eq!((&state["hearts"], &state["most"], &state["powers"]["heart"], &state["choice"]), (&json!(4), &json!(6), &json!(1), &json!([])));
}

/// What a room makes of a number once `cleared` others are done, or none when it can't be won.
fn after_room(count: i64, room: &Value, cleared: usize) -> Option<i64> {
    let n = room["n"].as_i64().unwrap();
    match room["kind"].as_str().unwrap() {
        "double" => Some(count * n.max(2)),
        "poison" => Some((count + 1) / 2),
        "sword" => Some(count + n),
        "key" => Some(count),
        _ => {
            let n = n + room["grow"].as_i64().unwrap_or(0) * cleared as i64;
            (count > n).then_some(count + n)
        }
    }
}

/// Whether a room can be gone into, which a barred one can't before its key is taken.
fn unbarred(rooms: &[Value], i: usize, done: &[usize]) -> bool {
    rooms[i]["locked"] != true || done.iter().any(|&d| rooms[d]["kind"] == "key")
}

/// The order that leaves a tower with the most, and what that is.
fn best_order(count: i64, rooms: &[Value], done: &[usize]) -> Option<(i64, Vec<usize>)> {
    if done.len() == rooms.len() {
        return Some((count, done.to_vec()));
    }
    (0..rooms.len()).filter(|i| !done.contains(i) && unbarred(rooms, *i, done)).filter_map(|i| best_order(after_room(count, &rooms[i], done.len())?, rooms, &[done, &[i]].concat())).max()
}

/// Goes past whatever is being said.
fn knight_listens(game: &mut Player) {
    if !game.state()["talk"].as_array().unwrap().is_empty() {
        game.act(&json!(["spot", "skip"])).unwrap();
    }
}

/// Opens a stage as if the one before was just won.
fn knight_at(game: &mut Player, stage: i64) {
    game.act(&json!(["set", { "stage": stage - 1, "phase": "won", "talk": [] }])).unwrap();
    game.act(&json!(["spot", "go"])).unwrap();
    knight_listens(game);
}

/// Plays the stage that's open, in the best order or from the ground up. True when it's won.
fn knight_wins(game: &mut Player, clever: bool) -> bool {
    loop {
        let state = game.state();
        match state["phase"].as_str().unwrap() {
            "lost" => return false,
            "won" => return true,
            _ => {}
        }
        let rooms = state["towers"][state["now"].as_u64().unwrap() as usize].as_array().unwrap().clone();
        let hero = state["hero"].as_i64().unwrap();
        let done: Vec<usize> = (0..rooms.len()).filter(|&i| rooms[i]["done"] == true).collect();
        let order = if clever {
            best_order(hero, &rooms, &[]).unwrap_or_else(|| panic!("stage {} can't be won", state["stage"])).1
        } else {
            // (Whichever room can be cleared first, from the ground up)
            let left: Vec<usize> = (0..rooms.len()).filter(|i| !done.contains(i) && unbarred(&rooms, *i, &done)).collect();
            vec![*left.iter().find(|&&i| after_room(hero, &rooms[i], done.len()).is_some()).unwrap_or(&left[0])]
        };
        for i in order {
            game.act(&json!(["spot", format!("room{i}")])).unwrap();
        }
    }
}

/// Every stage made by hand, and some of the endless ones after them, can be won with three stars. Only the first ones are won
/// without thinking, and each new thing has to be used well where it's taught.
#[test]
fn goo_knight_always_has_an_order_that_wins_and_later_stages_need_it() {
    for seed in 1..6 {
        let mut game = open("goo-knight", 0, seed).unwrap();
        knight_listens(&mut game);
        let last = if seed == 1 { 45 } else { 0 };
        for stage in 1..=last {
            assert_eq!(game.state()["stage"], stage);
            assert!(knight_wins(&mut game, true), "stage {stage}");
            assert_eq!(game.state()["won"], 3, "stage {stage}");
            knight_listens(&mut game);
            game.act(&json!(["spot", "go"])).unwrap();
            knight_listens(&mut game);
        }
        let mut careless = |stages: std::ops::RangeInclusive<i64>| {
            stages.filter(|&stage| { knight_at(&mut game, stage); knight_wins(&mut game, false) }).collect::<Vec<_>>()
        };
        let made = careless(1..=30);
        assert!(made.len() < 12, "seed {seed}: going from the ground up wins {made:?}");
        assert!(!made.iter().any(|stage| [5, 7, 10, 20, 21, 30].contains(stage)), "{made:?}");
        assert!(careless(31..=50).len() < 8, "seed {seed}");
    }
}

/// A key opens the barred rooms, a sword adds, and an angry goo grows with every room cleared before it.
#[test]
fn goo_knight_has_keys_swords_and_goos_that_grow() {
    let mut game = open("goo-knight", 0, 1).unwrap();
    let rooms = json!([[{ "kind": "sword", "n": 5, "done": false, "locked": true, "look": 1 }, { "kind": "key", "n": 0, "done": false, "look": 1 }, { "kind": "foe", "n": 8, "grow": 4, "done": false, "look": 1 }], [{ "kind": "king", "n": 90, "done": false }]]);
    game.act(&json!(["set", { "talk": [], "hero": 10, "now": 0, "at": -1, "towers": rooms }])).unwrap();
    assert!(!game.spots().iter().any(|spot| spot.id == "room0"), "it's barred");
    game.act(&json!(["spot", "room1"])).unwrap();
    assert_eq!(game.state()["hero"], 10);
    game.act(&json!(["spot", "room2"])).unwrap();
    assert_eq!(game.state()["phase"], "lost", "8 has grown to 12");
    assert!(game.undo().unwrap());
    game.act(&json!(["spot", "room0"])).unwrap();
    assert_eq!(game.state()["hero"], 15);
    game.act(&json!(["spot", "room2"])).unwrap();
    assert_eq!((&game.state()["phase"], &game.state()["hero"]), (&json!("lost"), &json!(15)), "8 has grown to 16");
}

/// The map opens any stage that's been reached, keeps the best stars, and Undo never goes back out of a stage.
#[test]
fn goo_knight_keeps_its_stars_on_the_map() {
    let mut game = open("goo-knight", 0, 1).unwrap();
    knight_listens(&mut game);
    for _ in 1..=3 {
        assert!(knight_wins(&mut game, true));
        game.act(&json!(["spot", "go"])).unwrap();
        knight_listens(&mut game);
    }
    assert!(!game.undo().unwrap(), "a new stage has nothing to take back");
    game.act(&json!(["spot", "map"])).unwrap();
    let open_now: Vec<_> = game.spots().iter().filter(|spot| spot.id.starts_with("stop")).map(|spot| spot.id.clone()).collect();
    assert_eq!(open_now, ["stop1", "stop2", "stop3", "stop4"]);
    game.act(&json!(["spot", "on"])).unwrap();
    assert!(!game.spots().iter().any(|spot| spot.id.starts_with("stop")));
    game.act(&json!(["spot", "back"])).unwrap();
    game.act(&json!(["spot", "stop1"])).unwrap();
    assert_eq!((&game.state()["stage"], &game.state()["phase"]), (&json!(1), &json!("play")));
    game.act(&json!(["set", { "best": 1000 }])).unwrap();
    assert!(knight_wins(&mut game, true));
    assert_eq!((&game.state()["won"], &game.state()["stars"], &game.state()["reached"]), (&json!(1), &json!([3, 3, 3]), &json!(4)));
}

/// The end of each land frees a friend, and nobody says anything twice.
#[test]
fn goo_knight_frees_a_friend_in_each_land() {
    let mut game = open("goo-knight", 0, 1).unwrap();
    for (stage, friend) in [(10, "fern"), (20, "cobble"), (30, "wisp")] {
        knight_at(&mut game, stage);
        assert!(knight_wins(&mut game, true));
        let talk = game.state()["talk"].clone();
        assert!(talk.as_array().unwrap().iter().any(|line| line[0] == friend), "{talk}");
        for _ in 0..talk.as_array().unwrap().len() {
            game.act(&json!(["spot", "next"])).unwrap();
        }
        assert_eq!(game.state()["talk"], json!([]));
        assert!(game.undo().unwrap());
        knight_wins(&mut game, true);
        knight_at(&mut game, stage);
        assert_eq!(game.state()["phase"], "play");
    }
}

/// A game kept from before the lands goes on at its stage, with every stage before it open.
#[test]
fn goo_knight_opens_a_save_from_before_its_lands() {
    for stage in [7, 40] {
        let mut game = open("goo-knight", 0, 3).unwrap();
        set_up(&mut game, |state| {
            for new in ["stars", "reached", "best", "won", "page", "before", "talk", "said", "told"] { state.as_object_mut().unwrap().remove(new); }
            state["stage"] = json!(stage);
        });
        game.items(false).unwrap();
        knight_listens(&mut game);
        assert_eq!((&game.state()["stage"], &game.state()["reached"], game.state()["stars"].as_array().unwrap().len()), (&json!(stage), &json!(stage), (stage as usize - 1).min(30)));
        assert!(knight_wins(&mut game, true));
    }
}

#[test]
fn goo_knight_adds_doubles_halves_and_takes_back_a_loss() {
    let mut game = open("goo-knight", 0, 1).unwrap();
    let room = |kind: &str, n: i64| json!({ "kind": kind, "n": n, "done": false, "look": 1 });
    game.act(&json!(["set", { "talk": [], "hero": 15, "now": 0, "at": -1, "towers": [[room("foe", 15), room("double", 0), room("foe", 7), room("poison", 0)], [room("king", 40)]] }])).unwrap();
    let hero = |game: &Player| game.state()["hero"].as_i64().unwrap();
    game.act(&json!(["spot", "room0"])).unwrap();
    assert_eq!(game.state()["phase"], "lost");
    assert!(game.undo().unwrap());
    for (at, wanted) in [(2, 22), (3, 11), (1, 22), (0, 37)] {
        game.act(&json!(["spot", format!("room{at}")])).unwrap();
        assert_eq!(hero(&game), wanted);
    }
    assert_eq!((&game.state()["now"], &game.state()["phase"]), (&json!(1), &json!("play")));
    game.act(&json!(["spot", "room0"])).unwrap();
    assert_eq!(game.state()["phase"], "lost");
}
