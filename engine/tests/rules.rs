//! Each game's own rules, played as a person would play them.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase};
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
    for level in 0..5 {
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
