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

/// Doing just what the hints say wakes every friendly goo, whatever flags stand in the wrong place.
#[test]
fn goo_mines_hints_are_right() {
    for (level, seed) in [(0, 1), (0, 2), (1, 3), (2, 4)] {
        let mut game = open("goo-mines", level, seed).unwrap();
        let mines = game.puzzle()["mines"].clone();
        let friendly = |game: &Player| {
            let seen = game.state()["seen"].clone();
            (0..mines.as_array().unwrap().len()).flat_map(|r| (0..mines.as_array().unwrap().len()).map(move |c| (r, c))).find(|&(r, c)| seen[r][c] == 0 && mines[r][c] == false)
        };
        let (row, col) = friendly(&game).unwrap();
        game.act(&json!(["hold", row, col])).unwrap();
        let mut turns = 0;
        while !game.is_finished() {
            turns += 1;
            assert!(turns < 200);
            press_spot(&mut game, "hint");
            if game.state()["tip"]["more"] == false {
                press_spot(&mut game, "hint");
            }
            let to: Vec<(usize, usize)> = serde_json::from_value(game.state()["tip"]["to"].clone()).unwrap();
            assert!(!to.is_empty());
            for (r, c) in to {
                // A flag comes off, a grumpy one gets a flag, and a friendly one is woken unless another's waking did it
                match game.state()["seen"][r][c].as_i64() {
                    Some(2) => game.act(&json!(["hold", r, c])).unwrap(),
                    Some(0) if mines[r][c] == true => game.act(&json!(["hold", r, c])).unwrap(),
                    Some(0) => press_cell(&mut game, r, c),
                    _ => (),
                }
            }
        }
        assert!(game.has_won(), "level {level}");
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

/// The clue's circle always has the city in it, and it takes half the points.
#[test]
fn a_clue_shows_about_where_a_city_is_for_half_the_points() {
    for seed in 1..12 {
        let mut game = open("where-is-it", 0, seed).unwrap();
        press_spot(&mut game, "clue");
        let place = game.state()["places"][0].clone();
        let (x, y) = ((place["lon"].as_f64().unwrap() + 180.0) / 360.0, 0.2 + (84.0 - place["lat"].as_f64().unwrap()) / 360.0);
        let clue = game.state()["clue"].clone();
        assert!((clue["x"].as_f64().unwrap() - x).hypot(clue["y"].as_f64().unwrap() - y) < 0.074, "{place}: {clue}");
        press(&mut game, x as f32, y as f32 + 0.13);
        press_spot(&mut game, "check");
        assert_eq!(game.state()["points"], 500, "{place}");
    }
}

#[test]
fn hints_alone_fill_a_tiny_crossword() {
    let mut game = open("tiny-crossword", 0, 3).unwrap();
    for _ in 0..25 {
        if !game.is_finished() {
            press_spot(&mut game, "hint");
        }
    }
    assert!(game.has_won());
    // What it says about itself still works once it's done
    assert_eq!(game.status().unwrap().status, "");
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
fn timeline_scores_events_put_in_order_and_a_nudge_leaves_the_right_place() {
    for seed in 1..12 {
        let mut game = open("timeline", 0, seed).unwrap();
        while !game.is_finished() {
            let state = game.state();
            let year = state["next"].as_array().unwrap().last().unwrap()["year"].as_i64();
            let place = state["placed"].as_array().unwrap().iter().filter(|card| card["year"].as_i64() < year).count();
            if game.spots().iter().any(|s| s.id == "help") {
                let before = game.spots().len();
                press_spot(&mut game, "help");
                assert!(game.spots().len() < before - 1);
            }
            press_spot(&mut game, &place.to_string());
        }
        assert_eq!((&game.state()["right"], &game.state()["wrong"], &game.state()["helps"]), (&json!(7), &json!(0), &json!(0)));
    }
}

#[test]
fn quizzes_score_right_answers_and_show_wrong_ones() {
    for seed in 1..6 {
        let mut game = open("higher-or-lower", 0, seed).unwrap();
        let mut names = std::collections::HashSet::new();
        for round in 0..10 {
            let pair = game.state()["pair"].clone();
            let higher = usize::from(pair[1]["value"].as_f64() > pair[0]["value"].as_f64());
            names.extend([0, 1].map(|i| pair[i]["name"].to_string()));
            if round > 7 {
                press_spot(&mut game, "double");
            }
            // One wrong answer, on purpose.
            press_spot(&mut game, &(if round == 4 { 1 - higher } else { higher }).to_string());
            if round == 5 {
                // The next question comes by itself after a right answer.
                wait_for(&mut game, |g| g.state()["round"] == 7);
            } else if round < 9 {
                assert!(!game.is_finished());
                press_spot(&mut game, "next");
            }
        }
        assert!(game.is_finished());
        assert_eq!((&game.state()["right"], &game.state()["stars"]), (&json!(9), &json!(1)));
        // Four at 1, two at 2 with one missed, one at 3, and two at 3 doubled
        assert_eq!(game.status().unwrap().score, Some(4 + 4 + 3 + 12));
        assert!(names.len() > 18, "hardly anything is asked about twice");
    }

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
        press(&mut game, (lon + 180.0) / 360.0, 0.33 + (84.0 - lat) / 360.0);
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
    press(&mut game, far, 0.53);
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
    // A hint first shows the card, and then where it goes
    press_spot(&mut game, "hint");
    assert_eq!((&game.state()["tip"]["from"], &game.state()["tip"]["to"], &game.state()["tip"]["more"]), (&json!("c0-0"), &json!("h1"), &json!(false)));
    press_spot(&mut game, "hint");
    assert_eq!((&game.state()["tip"]["more"], &game.state()["hints"]), (&json!(true), &json!(1)));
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

/// Every hint is a move that can be made, and each brings the end closer, so following them never goes around in circles.
#[test]
fn solitaire_hints_can_be_followed() {
    for (name, id, deals, least) in [("klondike", "from", 8, 100), ("freecell", "look", 3, 50)] {
        let mut home = 0;
        for seed in 1..=deals {
            let mut game = open(name, 0, seed).unwrap();
            for step in 0..=300 {
                assert!(step < 300, "{name} {seed} goes around in circles");
                if game.is_finished() || game.spots().iter().all(|s| s.id != "hint") { break; }
                press_spot(&mut game, "hint");
                while game.state()["think"].is_object() { game.frame(0.02).unwrap(); }
                let tip = game.state()["tip"].clone();
                assert!(!tip["says"].as_str().unwrap().is_empty());
                let (from, to) = (tip["from"].as_str().unwrap().to_owned(), tip["to"].as_str().unwrap().to_owned());
                if from.is_empty() { break; }
                assert!(game.spots().iter().any(|s| tip[id] == s.id.as_str()), "{name} {seed}: {tip}");
                let before = [&game.state()["home"], &game.state()["up"], &game.state()["columns"], &game.state()["waste"]].map(Value::clone);
                if from == "s" { press_spot(&mut game, "s"); } else {
                    let on = game.spots().iter().rev().find(|s| s.id == to || s.id.starts_with(&format!("{to}-"))).unwrap().id.clone();
                    drop_on(&mut game, &from, &on);
                }
                assert_ne!(before, [&game.state()["home"], &game.state()["up"], &game.state()["columns"], &game.state()["waste"]].map(Value::clone), "{name} {seed}: {tip}");
            }
            home += game.state()["home"].as_array().unwrap().iter().map(|n| n.as_i64().unwrap()).sum::<i64>();
        }
        assert!(home > least, "{name} hints get {home} cards home in {deals} deals");
    }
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
fn every_pyramid_can_be_cleared_before_the_pile_runs_out() {
    for seed in 0..60 {
        let mut game = open("pyramid", 0, seed).unwrap();
        let state = game.state();
        let mut cards: Vec<i64> = ["pyramid", "stock"].iter().flat_map(|part| serde_json::from_value::<Vec<i64>>(state[part].clone()).unwrap()).collect();
        cards.sort_unstable();
        assert_eq!(cards, (0..52).collect::<Vec<_>>(), "seed {seed}");
        for step in state["way"].as_array().unwrap() {
            assert!(!game.is_finished());
            let now = game.state();
            press_spot(&mut game, "hint");
            for id in game.state()["hint"].as_array().unwrap() {
                assert!(game.spots().iter().any(|s| id == s.id.as_str()));
            }
            assert_eq!(game.state()["pyramid"], now["pyramid"], "a hint only points");
            for id in step.as_array().unwrap() {
                press_spot(&mut game, id.as_str().unwrap());
            }
        }
        assert!(game.has_won(), "seed {seed}");
        assert!(game.status().unwrap().status.contains("3 stars") || game.state()["passes"] == 3);
    }
}

/// Asks for a hint, and again for the rest of it.
fn ask_twice(game: &mut Player) -> Value {
    press_spot(game, "hint");
    wait_for(game, |g| g.state()["looking"] != true);
    press_spot(game, "hint");
    game.state()["tip"].clone()
}

#[test]
fn hints_alone_lead_through_a_puzzle() {
    for level in 0..3 {
        let mut game = open("gloop", level, 11).unwrap();
        while !game.is_finished() {
            let tip = ask_twice(&mut game);
            let [from, to] = ["from", "to"].map(|end| serde_json::from_value::<Vec<usize>>(tip[end].clone()).unwrap());
            drag(&mut game, &[(from[0], from[1]), (to[0], to[1])]);
        }
        assert!(game.has_won());

        let mut game = open("sinking-stones", level, 6).unwrap();
        while !game.is_finished() {
            let to = ask_twice(&mut game)["to"].clone();
            press_spot(&mut game, &format!("{},{}", to[0], to[1]));
        }
        assert!(game.has_won());

        let mut game = open("slime-trail", level, 4).unwrap();
        // A wrong turn, which the second hint takes back
        let way: Vec<_> = game.puzzle()["solution"].as_array().unwrap().iter().map(cell).collect();
        let ((row, col), size) = (way[0], [6, 5, 7][level]);
        for (r, c) in [(row.wrapping_sub(1), col), (row + 1, col), (row, col.wrapping_sub(1)), (row, col + 1)] {
            if r < size && c < size && (r, c) != way[1] {
                press_cell(&mut game, r, c);
            }
        }
        ask_twice(&mut game);
        assert_eq!(game.state()["trail"], json!([[row, col]]));
        while !game.is_finished() {
            let (mut at, to) = (game.state()["trail"].as_array().unwrap().len(), cell(&ask_twice(&mut game)["cells"][0]));
            while way[at - 1] != to {
                press_cell(&mut game, way[at].0, way[at].1);
                at += 1;
            }
        }
        assert!(game.has_won());

        let mut game = open("puddles", level, 4).unwrap();
        let answer = game.puzzle()["solution"].clone();
        while !game.is_finished() {
            let (row, col) = cell(&ask_twice(&mut game)["at"]);
            let size = |block: &Value| (block["h"].as_u64().unwrap() as usize, block["w"].as_u64().unwrap() as usize);
            let block = answer.as_array().unwrap().iter().find(|b| (cell(b).0..cell(b).0 + size(b).0).contains(&row) && (cell(b).1..cell(b).1 + size(b).1).contains(&col)).unwrap();
            let (first, last) = (cell(block), (cell(block).0 + size(block).0 - 1, cell(block).1 + size(block).1 - 1));
            press_cell(&mut game, first.0, first.1);
            if last != first {
                press_cell(&mut game, last.0, last.1);
            }
        }
        assert!(game.has_won());

        let mut game = open("picture-grid", level, 8).unwrap();
        let answer = game.puzzle()["solution"].clone();
        let wrong = (0..5).find(|c| answer[0][*c] == false).unwrap();
        press_cell(&mut game, 0, wrong);
        let tip = ask_twice(&mut game);
        assert_eq!((&tip["bad"], &tip["cells"]), (&json!(true), &json!([[0, wrong]])));
        press_cell(&mut game, 0, wrong);
        while !game.is_finished() {
            for at in ask_twice(&mut game)["cells"].as_array().unwrap() {
                let (row, col) = cell(at);
                assert_eq!(answer[row][col], true);
                press_cell(&mut game, row, col);
            }
        }
        assert!(game.has_won());

        for id in ["pipe-goo", "codebreaker"] {
            let mut game = open(id, level, 8).unwrap();
            for _ in 0..400 {
                if !game.is_finished() {
                    press_spot(&mut game, "hint");
                }
            }
            assert!(game.has_won(), "{id}");
        }

        let mut game = open("word-ladder", level, 5).unwrap();
        let from = game.state()["steps"][0].as_str().unwrap().to_lowercase();
        while !game.is_finished() {
            let next = ask_twice(&mut game)["next"].as_str().unwrap().to_string();
            type_keys(&mut game, &next);
        }
        assert_eq!(game.state()["steps"].as_array().unwrap().len() as u64 - 1, game.puzzle()["steps"].as_u64().unwrap(), "from {from}");

        let mut game = open("unscramble", level, 5).unwrap();
        while !game.is_finished() {
            press_spot(&mut game, "hint");
            let word = game.state()["tip"]["word"].as_str().unwrap().to_string();
            type_keys(&mut game, &word);
            press_spot(&mut game, "enter");
        }
        assert!(game.has_won());
    }
    // From a dead end, a hint says so.
    let mut game = open("gloop", 1, 11).unwrap();
    set_up(&mut game, |state| (state["blobs"], state["moves"]) = (json!([[2, 2, 4], [0, 0, 0], [0, 0, 2]]), json!([[1, 1, 0, 1]])));
    press_spot(&mut game, "hint");
    wait_for(&mut game, |g| g.state()["looking"] != true);
    assert_eq!(game.state()["tip"]["from"], Value::Null);
}

#[test]
fn every_stack_of_tile_pairs_can_be_cleared() {
    for seed in 1..6 {
        let mut game = open("tile-pairs", seed as usize % 4, seed).unwrap();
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
    assert!(game.has_won() && game.status().unwrap().result.contains("Blue"));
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
    assert_eq!(game.state()["saves"], 0, "the bubble was used up first");
    let mut game = open("goo-hopper", 0, 5).unwrap();
    set_up(&mut game, |state| state["ledges"] = json!([{ "x": -0.3, "w": 1.0, "y": 0.8 }, { "x": 0.95, "w": 9.0, "y": 0.8 }]));
    run_for(&mut game, 0.7);
    tap_at(&mut game, 0.5, 0.5);
    run_for(&mut game, 3.0);
    assert!(!game.is_finished() && game.state()["saves"] == 1, "a hop clears the gap");
}

/// How far a bot gets that hops where a ledge ends, and again when it's falling short.
fn hop_along(seed: u64, meters: i64) -> Player {
    let mut game = open("goo-hopper", 0, seed).unwrap();
    while !game.is_finished() && game.status().unwrap().score.unwrap() < meters {
        let state = game.state();
        let number = |v: &Value| v.as_f64().unwrap_or(0.0);
        let (at, y, up, hops) = (number(&state["far"]) + 0.25, number(&state["y"]), number(&state["up"]), number(&state["hops"]));
        let ledges = state["ledges"].as_array().unwrap();
        let here = ledges.iter().find(|l| at >= number(&l["x"]) - 0.03 && at <= number(&l["x"]) + number(&l["w"]) + 0.03);
        let hop = match here {
            Some(l) if hops == 0.0 && l["kind"] != "spring" => number(&l["x"]) + number(&l["w"]) - at < 0.05,
            _ if hops == 1.0 && up > 0.0 && here.is_none() => {
                // (Only when this one won't reach the next ledge, and as late as it can)
                let speed = (0.5 + (at - 0.25) * 0.012).min(1.0);
                ledges.iter().find(|l| number(&l["x"]) > at).is_some_and(|l| {
                    let down = number(&l["y"]) - y;
                    let lands = if down < 0.0 { 0.0 } else { (-up + (up * up + 7.2 * down).sqrt()) / 3.6 };
                    at + lands * speed < number(&l["x"]) && down < 0.12
                })
            }
            _ => false,
        };
        if hop { tap_at(&mut game, 0.5, 0.5); }
        game.frame(0.025).unwrap();
    }
    game
}

/// All five lands can be hopped across, each with what's new in it.
#[test]
fn goo_hoppers_lands_can_all_be_crossed() {
    let far: Vec<i64> = (1..9).map(|seed| hop_along(seed, 420).status().unwrap().score.unwrap()).collect();
    assert!(far.iter().filter(|m| **m >= 400).count() > 4, "{far:?}");
}

#[test]
fn stack_up_cuts_what_hangs_over() {
    let mut game = open("stack-up", 0, 5).unwrap();
    let place = |game: &mut Player, x: f32| {
        let side = if game.state()["blocks"].as_array().unwrap().len() % 2 == 1 { "x" } else { "z" };
        set_up(game, |state| { state["block"][side] = json!(x); state["slid"] = json!(1.0); });
        tap_at(game, 0.5, 0.5);
    };
    place(&mut game, 0.35);
    // A second tap by mistake, before the next one can have come near, does nothing
    tap_at(&mut game, 0.5, 0.5);
    assert!(!game.key("Enter").unwrap());
    assert_eq!((game.state()["blocks"].as_array().unwrap().len(), &game.state()["helps"]), (2, &json!(1)));
    let top = game.state()["blocks"][1].clone();
    let near = |v: &Value, want: f64| (v.as_f64().unwrap() - want).abs() < 0.001;
    assert!(near(&top["w"], 0.4) && near(&top["x"], 0.35) && near(&top["d"], 0.5), "{top}");
    place(&mut game, 0.252);
    assert_eq!(game.state()["blocks"][2], top, "close enough loses nothing");
    // From the third perfect one in a row, the tower gets wider
    place(&mut game, 0.35);
    place(&mut game, 0.252);
    assert!(near(&game.state()["blocks"][4]["d"], 0.5) && near(&game.state()["blocks"][4]["w"], 0.4));
    place(&mut game, 0.35);
    assert!(game.state()["blocks"][5]["w"].as_f64().unwrap() > 0.42, "{}", game.state()["blocks"]);
    // A helper catches the first miss, and the next one ends it
    place(&mut game, 0.99);
    assert_eq!((game.is_finished(), &game.state()["helps"]), (false, &json!(0)));
    place(&mut game, 0.99);
    assert!(game.is_finished() && !game.has_won());
    assert_eq!(game.status().unwrap().score, Some(5));
}

#[test]
fn slime_snake_eats_bumps_and_finds_the_burrow() {
    let mut game = open("slime-snake", 0, 5).unwrap();
    set_up(&mut game, |state| state["food"] = json!([8, 7]));
    wait_for(&mut game, |g| g.state()["grown"] == 1);
    assert_eq!(game.state()["body"].as_array().unwrap().len(), 4);
    game.key("ArrowLeft").unwrap();
    game.key("ArrowUp").unwrap();
    run_for(&mut game, 0.5);
    assert_eq!(game.state()["hearts"], 3, "turning straight back does nothing");
    // The fence costs a heart, and then it waits for a turn
    set_up(&mut game, |state| state["food"] = json!([15, 0]));
    wait_for(&mut game, |g| g.state()["stuck"] == true);
    run_for(&mut game, 2.0);
    assert_eq!((&game.state()["hearts"], &game.state()["body"][0][0]), (&json!(2), &json!(0)));
    game.key("ArrowRight").unwrap();
    wait_for(&mut game, |g| g.state()["body"][0][1].as_i64() > g.state()["body"][2][1].as_i64());
    // Biting its tail leaves it shorter, and going
    set_up(&mut game, |state| {
        state["body"] = json!([[5, 5], [5, 6], [6, 6], [6, 5], [6, 4], [6, 3], [6, 2]]);
        state["way"] = json!([0, -1]);
        state["turns"] = json!([[1, 0]]);
    });
    wait_for(&mut game, |g| g.state()["hearts"] == 1);
    assert_eq!(game.state()["body"], json!([[6, 5], [5, 5], [5, 6], [6, 6]]));
    // Down the burrow: a new field, short again, and a heart back
    set_up(&mut game, |state| state["hole"] = json!([7, 5]));
    wait_for(&mut game, |g| g.state()["field"] == 2);
    assert_eq!((&game.state()["hearts"], game.state()["body"].as_array().unwrap().len()), (&json!(2), 3));
    set_up(&mut game, |state| state["hearts"] = json!(1));
    wait_for(&mut game, Player::is_finished);
}

/// Every field of Slime Snake, and those that come after them: room to start, all of it in reach, and no dead ends.
#[test]
fn slime_snakes_fields_can_all_be_crossed() {
    let mut game = open("slime-snake", 0, 5).unwrap();
    for field in 2..36 {
        set_up(&mut game, |state| {
            state["hole"] = json!([8, 6]);
            state["wait"] = json!(0.0);
            state["way"] = json!([0, 1]);
            state["body"] = json!([[8, 5], [8, 4], [8, 3]]);
        });
        wait_for(&mut game, |g| g.state()["field"] == field);
        let state = game.state();
        let hedges: Vec<[i32; 4]> = serde_json::from_value(state["hedges"].clone()).unwrap();
        let free = |r: i32, c: i32| !hedges.iter().any(|h| r >= h[0] && r < h[0] + h[2] && c >= h[1] && c < h[1] + h[3]);
        let next = |r: i32, c: i32| {
            let round = state["round"] == true;
            [(r - 1, c), (r + 1, c), (r, c - 1), (r, c + 1)].into_iter().filter_map(move |(r, c)| if round { Some(((r + 16) % 16, (c + 16) % 16)) } else { ((0..16).contains(&r) && (0..16).contains(&c)).then_some((r, c)) })
        };
        assert!((0..11).all(|c| free(8, c)), "field {field} begins against a hedge");
        let (mut seen, mut todo) = (std::collections::HashSet::from([(8, 5)]), vec![(8, 5)]);
        while let Some((r, c)) = todo.pop() {
            let ways: Vec<_> = next(r, c).filter(|at| free(at.0, at.1)).collect();
            assert!(ways.len() > 1, "field {field} has a dead end at {r}, {c}");
            for at in ways { if seen.insert(at) { todo.push(at); } }
        }
        assert_eq!(seen.len(), (0..256).filter(|n| free(n / 16, n % 16)).count(), "field {field} has a part shut off");
    }
}

#[test]
fn goo_popper_pops_three_and_what_hangs_from_them() {
    let mut game = open("goo-popper", 0, 5).unwrap();
    set_up(&mut game, |state| {
        let mut top = vec![-1; 11];
        (top[4], top[5], top[6], top[10]) = (0, 0, 1, 6);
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
    assert_eq!(state["rows"], json!([[-1, -1, -1, -1, -1, -1, 1, -1, -1, -1, 6]]));
    // The rings where they popped go away, and what fell is gone, and then nothing moves.
    assert_eq!((state["pops"].as_array().unwrap().len(), state["falls"].as_array().unwrap().len()), (3, 1));
    run_for(&mut game, 3.0);
    assert_eq!((&game.state()["pops"], &game.state()["falls"]), (&json!([]), &json!([])));
    assert!(!game.status().unwrap().moving);
    // A sunny one pops all it touches, and the friend that hung there is free, which wins
    set_up(&mut game, |state| {
        state["rows"] = json!([[-1, -1, -1, -1, 0, 1, -1, -1, -1, -1, -1], [-1, -1, -1, -1, -1, 6, -1, -1, -1, -1, -1]]);
        state["now"] = json!(8);
        state["angle"] = json!(0);
    });
    tap_at(&mut game, 0.47, 0.5);
    wait_for(&mut game, |g| g.state()["phase"] == "won");
    // Five misses bring another row down.
    let mut game = open("goo-popper", 0, 5).unwrap();
    set_up(&mut game, |state| {
        state["misses"] = json!(4);
        state["rows"] = json!([[6, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]]);
        state["now"] = json!(0);
    });
    tap_at(&mut game, 0.5, 0.5);
    wait_for(&mut game, |g| g.state()["shot"].is_null());
    assert_eq!(game.state()["rows"].as_array().unwrap().len(), 3);
    // Too low, it can still be gone on with, and every friend stays or gets free
    set_up(&mut game, |state| {
        let mut rows = vec![vec![2; 11]; 14];
        rows[3][3] = json!(6).as_i64().unwrap() as i32;
        state["rows"] = json!(rows);
        state["now"] = json!(0);
    });
    tap_at(&mut game, 0.5, 0.5);
    wait_for(&mut game, |g| g.state()["trek"]["screen"] == "out");
    press_spot(&mut game, "more");
    assert_eq!((&game.state()["phase"], game.state()["rows"].as_array().unwrap().len(), &game.state()["rows"][3][3]), (&json!("play"), 7, &json!(6)));
}

/// Plays a board of Goo Popper by trying each shot first and keeping the one that brings most down, and gives the shots it
/// took, or `most` when that wasn't enough.
fn pop_board(board: i64, most: i64) -> (Player, i64) { pop_board_by(board, most, board as u64, 1.0) }

/// `care` is how well it plays: at 1 it tries both blobs every way first, and with less it takes the best of fewer ways with
/// the one it has, and aims a little off.
fn pop_board_by(board: i64, most: i64, seed: u64, care: f32) -> (Player, i64) {
    let mut game = open("goo-popper", 0, seed).unwrap();
    game.act(&json!(["set", { "trek": { "screen": "map", "page": 0, "level": 1, "reached": board, "stars": [], "day": 0 } }])).unwrap();
    press_spot(&mut game, "play");
    let shoot = |game: &mut Player, (swap, angle): (bool, f32)| {
        if swap { game.key("s").unwrap(); }
        tap_at(game, 0.5 + angle.sin() * 0.4, 1.385 - angle.cos() * 0.4);
        moment(game);
        for _ in 0..80 {
            if game.state()["shot"].is_null() { break; }
            game.frame(0.05).unwrap();
            moment(game);
        }
    };
    let friends = |state: &Value| state["rows"].as_array().unwrap().iter().flat_map(|row| row.as_array().unwrap()).filter(|cell| **cell == 6).count() as i64;
    let mut shots = 0;
    while shots < most && game.state()["phase"] == "play" && game.state()["trek"]["screen"] == "play" {
        let saved = game.save();
        let mut best = (i64::MIN, (false, 0.0));
        let mut trial = open("goo-popper", 0, seed).unwrap();
        for swap in [false, true] {
            if swap && care < 1.0 { continue; }
            for n in -6..7 {
                if n % 2 != 0 && (care < 1.0 || swap) { continue; }
                let shot = (swap, n as f32 * 0.19);
                trial.restore(&saved).unwrap();
                shoot(&mut trial, shot);
                let state = trial.state();
                let left: i64 = state["rows"].as_array().unwrap().iter().flat_map(|row| row.as_array().unwrap()).filter(|cell| **cell != -1).count() as i64;
                let worth = if state["phase"] == "won" { 10_000 } else { -friends(&state) * 25 - left - state["misses"].as_i64().unwrap() * 2 };
                if worth > best.0 { best = (worth, shot); }
            }
        }
        let off = (1.0 - care) * if shots % 2 == 0 { 0.1 } else { -0.1 };
        shoot(&mut game, (best.1.0, best.1.1 + off));
        shots += 1;
    }
    (game, shots)
}

/// Every board can be won, with all three stars, and so can the made ones after them.
#[test]
fn goo_poppers_boards_can_all_be_won() {
    let next = std::sync::atomic::AtomicI64::new(1);
    std::thread::scope(|all| {
        for _ in 0..8 {
            all.spawn(|| loop {
                let board = next.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                if board > 30 { break; }
                let (game, _) = pop_board(board, 60);
                assert_eq!(game.state()["phase"], "won", "board {board}: {}", game.state());
            });
        }
    });
}

#[test]
fn a_good_player_gets_three_stars_on_goo_poppers_first_boards() {
    std::thread::scope(|all| {
        for board in 1..7 {
            all.spawn(move || {
                let shots: Vec<_> = (1..4).map(|seed| pop_board_by(board, 24, seed, 0.5)).collect();
                let three = shots.iter().filter(|(game, shots)| *shots <= game.state()["par"].as_i64().unwrap()).count();
                assert!(three >= 2, "board {board}: three stars {three} times of 3, with {:?} shots", shots.iter().map(|s| s.1).collect::<Vec<_>>());
            });
        }
    });
}

#[test]
fn goo_popper_keeps_its_wins() {
    common::keeps_its_wins_from("goo-popper", |state| state["phase"] == "won", || { let (mut game, _) = pop_board(1, 60); run_for(&mut game, 3.0); });
}

/// Plays a wall of Brick Splat with the paddle always under the lowest ball, for so many seconds.
fn splat(wall: i64, seconds: f32) -> Player {
    let mut game = open("brick-splat", 0, wall as u64).unwrap();
    game.act(&json!(["set", { "trek": { "screen": "map", "page": 0, "level": 1, "reached": wall, "stars": [], "day": 0 } }])).unwrap();
    press_spot(&mut game, "play");
    let number = |v: &Value| v.as_f64().unwrap_or(0.0) as f32;
    let mut time = 0.0;
    while time < seconds && game.state()["trek"]["screen"] == "play" {
        let state = game.state();
        moment(&game);
        let low = state["balls"].as_array().unwrap().iter().max_by(|a, b| number(&a["y"]).total_cmp(&number(&b["y"]))).map_or(0.5, |ball| number(&ball["x"]));
        // (Off its middle by a changing amount, so the ball doesn't go round the same way for ever)
        let lean = ((time * 0.7) as i32 % 5 - 2) as f32 * 0.035;
        tap_at(&mut game, low + lean, 1.1);
        game.frame(0.04).unwrap();
        time += 0.04;
    }
    game
}

/// Every wall can be cleared, and so can the made ones after them.
#[test]
fn brick_splats_walls_can_all_be_cleared() {
    let next = std::sync::atomic::AtomicI64::new(1);
    std::thread::scope(|all| {
        for _ in 0..8 {
            all.spawn(|| loop {
                let wall = next.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                if wall > 44 { break; }
                let game = splat(wall, 400.0);
                assert_eq!(game.state()["trek"]["screen"], "end", "wall {wall}: {}", game.state());
            });
        }
    });
}

#[test]
fn brick_splat_keeps_its_wins_and_its_walls() {
    common::keeps_its_wins_from("brick-splat", |state| state["phase"] == "won", || { splat(1, 200.0); });
    // Out of balls, the wall can be gone on with as it is, for one star
    let mut game = open("brick-splat", 0, 5).unwrap();
    for _ in 0..3 {
        set_up(&mut game, |state| {
            state["held"] = json!(false);
            state["cells"] = json!([[0, 1, 0, 0, 0, 0, 0, 0]]);
            state["balls"] = json!([{ "x": 0.1, "y": 1.5, "dx": 0.0, "dy": 0.9, "who": 0, "n": 1 }]);
        });
        run_for(&mut game, 0.2);
    }
    assert_eq!(game.state()["trek"]["screen"], "out");
    press_spot(&mut game, "more");
    assert_eq!((&game.state()["cells"], &game.state()["lives"]), (&json!([[0, 1, 0, 0, 0, 0, 0, 0]]), &json!(3)));
    set_up(&mut game, |state| state["cells"] = json!([[0, 0, 0, 0, 0, 0, 0, 0]]));
    tap_at(&mut game, 0.5, 1.0);
    run_for(&mut game, 0.2);
    assert_eq!(game.state()["trek"]["stars"], json!([1]));
}

/// A stone takes two hits, a sun takes its neighbors along, and a friend asleep joins in.
#[test]
fn brick_splats_bricks_do_what_they_say() {
    let hit = |cells: Value| {
        let mut game = open("brick-splat", 0, 5).unwrap();
        set_up(&mut game, |state| {
            state["held"] = json!(false);
            state["cells"] = cells.clone();
            state["balls"] = json!([{ "x": 0.44, "y": 0.4, "dx": 0.0, "dy": -0.8, "who": 0, "n": 1 }]);
        });
        run_for(&mut game, 0.35);
        game.state()
    };
    let none = json!([0, 0, 0, 0, 0, 0, 0, 0]);
    assert_eq!(hit(json!([none, [0, 0, 0, 2, 2, 0, 0, 0]]))["cells"][1], json!([0, 0, 0, 1, 2, 0, 0, 0]));
    assert_eq!(hit(json!([[1, 1, 1, 2, 3, 1, 1, 1], [1, 1, 1, 5, 5, 1, 1, 1]]))["cells"], json!([[1, 1, 0, 0, 3, 0, 1, 1], [1, 1, 0, 0, 0, 0, 1, 1]]));
    let state = hit(json!([[1, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 6, 0, 0, 0, 0]]));
    assert_eq!(state["balls"].as_array().unwrap().len(), 2, "{state}");
}

#[test]
fn pairs_match_or_turn_back() {
    for level in 0..6 {
        let mut game = open("pairs", level, 5).unwrap();
        let cols = [4, 3, 4, 5, 4, 4][level];
        let alike = if level == 5 { 3 } else { 2 };
        let cards = |game: &Player| -> Vec<String> { serde_json::from_value(game.state()["cards"].clone()).unwrap() };
        let before = cards(&game);
        let other = (1..before.len()).find(|i| before[*i] != before[0]).unwrap();
        press_cell(&mut game, 0, 0);
        press_cell(&mut game, other / cols, other % cols);
        wait_for(&mut game, |g| g.state()["open"] == json!([]));
        assert_eq!((&game.state()["matched"], &game.state()["turns"]), (&json!([]), &json!(1)));
        assert_eq!(cards(&game) != before || game.state()["ids"][0] != 0 || game.state()["ids"][other] != other, level == 4, "only restless cards move");
        let now = cards(&game);
        for face in now.iter().collect::<std::collections::BTreeSet<_>>() {
            for i in (0..now.len()).filter(|i| now[*i] == *face) {
                press_cell(&mut game, i / cols, i % cols);
            }
        }
        assert!(game.has_won());
        assert_eq!(game.state()["turns"], 1 + now.len() / alike);
    }
}

#[test]
fn echo_grows_and_a_wrong_one_costs_a_heart() {
    let mut game = open("echo", 0, 5).unwrap();
    let mut twists = std::collections::HashSet::new();
    let ready = |game: &mut Player| wait_for(game, |g| g.state()["showing"] == false && g.state()["moving"].as_f64() <= Some(0.0));
    let song = |game: &Player| -> Vec<i64> {
        let mut song: Vec<i64> = serde_json::from_value(game.state()["pattern"].clone()).unwrap();
        if game.state()["twist"] == "back" {
            song.reverse();
        }
        song
    };
    let slip = |game: &mut Player| press_spot(game, &((song(game)[0] + 1) % 4).to_string());
    for round in 1..12 {
        // Nobody can sing along while the song shows.
        let hearts = game.state()["hearts"].clone();
        press_spot(&mut game, "0");
        assert_eq!((&game.state()["hearts"], &game.state()["showing"]), (&hearts, &json!(true)));
        ready(&mut game);
        assert_eq!(song(&game).len(), round);
        twists.insert(game.state()["twist"].to_string());
        if round == 2 {
            // The song is sung again, no shorter.
            slip(&mut game);
            assert_eq!((&game.state()["hearts"], &game.state()["showing"]), (&json!(2), &json!(true)));
            ready(&mut game);
            assert_eq!(song(&game).len(), round);
        }
        for pad in song(&game) {
            press_spot(&mut game, &pad.to_string());
        }
    }
    assert_eq!(twists.len(), 4, "{twists:?}");
    assert_eq!(game.state()["hearts"], 3, "five clean rounds bring a heart back");
    for _ in 0..3 {
        assert!(!game.is_finished());
        ready(&mut game);
        slip(&mut game);
    }
    assert!(game.is_finished());
    assert_eq!(game.status().unwrap().score, Some(11));
}

#[test]
fn odd_one_out_counts_twice_on_a_run_and_runs_out_of_time() {
    let mut game = open("odd-one-out", 0, 5).unwrap();
    let mut parties = 0;
    for _ in 0..30 {
        let state = game.state();
        parties += usize::from(state["odds"].as_array().unwrap().len() == 3);
        press_spot(&mut game, &state["odd"].to_string());
        // One that was found already is no mistake.
        if game.state()["round"] == state["round"] {
            press_spot(&mut game, &state["odd"].to_string());
        }
    }
    assert!(parties > 1);
    assert_eq!(game.status().unwrap().score, Some(5 + 25 * 2));
    let state = game.state();
    let wrong = (0..4).find(|i| !state["odds"].as_array().unwrap().contains(&json!(i))).unwrap();
    press_spot(&mut game, &wrong.to_string());
    assert!(game.state()["left"].as_f64() < state["left"].as_f64());
    let odd = game.state()["odd"].to_string();
    press_spot(&mut game, &odd);
    assert_eq!(game.status().unwrap().score, Some(56), "the run begins again");
    wait_for(&mut game, Player::is_finished);
}

#[test]
fn quick_tap_wants_the_numbers_in_order() {
    for level in 0..6 {
        let mut game = open("quick-tap", level, 5).unwrap();
        let find = |game: &Player, n: usize| {
            let numbers: Vec<usize> = serde_json::from_value(game.state()["numbers"].clone()).unwrap();
            let cols = (numbers.len() as f64).sqrt() as usize;
            let at = numbers.iter().position(|m| *m == n).unwrap();
            (at / cols, at % cols, numbers.len())
        };
        let (row, col, many) = find(&game, 9);
        press_cell(&mut game, row, col);
        assert_eq!((game.state()["next"].clone(), game.state()["wrong"].clone()), (json!(1), json!(1)));
        for n in 1..=many {
            assert!(!game.is_finished());
            let (row, col, _) = find(&game, n);
            press_cell(&mut game, row, col);
        }
        assert!(game.has_won(), "level {level}");
        assert_eq!(game.state()["best"], many, "every tap was quick");
    }
}

#[test]
fn color_sort_can_always_be_sorted() {
    for level in 0..6 {
        for seed in 1..6 {
            let mut game = open("color-sort", level, seed).unwrap();
            let steps: Vec<[usize; 2]> = serde_json::from_value(game.puzzle()["solution"].clone()).unwrap();
            for [from, to] in steps {
                assert!(!game.is_finished());
                let jars: Vec<Vec<i64>> = serde_json::from_value(game.state()["jars"].clone()).unwrap();
                let color = jars[from].last().unwrap();
                let run = jars[from].iter().rev().take_while(|goo| *goo == color).count().min(4 - jars[to].len());
                // (Goo that's asleep only comes along once it's awake)
                while game.state()["jars"][to].as_array().unwrap().len() < jars[to].len() + run {
                    press_spot(&mut game, &from.to_string());
                    press_spot(&mut game, &to.to_string());
                    assert!(level > 3 || game.state()["jars"][to].as_array().unwrap().len() == jars[to].len() + run);
                }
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
    // Hints alone finish one too, a piece at a time, whatever was chosen
    let mut game = open("jigsaw", 0, 6).unwrap();
    press_spot(&mut game, "p5");
    for done in 0..16 {
        assert_eq!(game.state()["placed"].as_array().unwrap().len(), done);
        press_spot(&mut game, "hint");
        press_spot(&mut game, "hint");
        if done == 0 { assert_eq!(game.state()["placed"], json!([5])); }
    }
    assert!(game.has_won());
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
                // (A star's splash fills others too, all of this color)
                if game.state()["filled"][i / 16][i % 16] == false {
                    press_cell(&mut game, i / 16, i % 16);
                }
            }
            let filled = |i: usize| game.state()["filled"][i / 16][i % 16] == true;
            assert!((0..256).all(|i| filled(i) == (numbers[i / 16][i % 16] <= color)), "level {level}, color {color}");
        }
        assert!(game.has_won());
    }
}

#[test]
fn goo_garden_grows_every_plant_by_day_and_by_moonlight() {
    let mut game = open("goo-garden", 0, 5).unwrap();
    // A garden from before visitors and the moon keeps its plants, and goes on
    set_up(&mut game, |state| {
        for new in ["moon", "hearts", "guest", "wish", "tries", "thanks", "given"] { state.as_object_mut().unwrap().remove(new); }
    });
    let mut open_colors = 3;
    for moon in [false, true] {
        if moon { press_spot(&mut game, "moon"); }
        for round in 0..6 {
            for a in 0..=round {
                press_spot(&mut game, &format!("c{round}"));
                press_spot(&mut game, &format!("c{a}"));
                wait_for(&mut game, |g| g.state()["grown"].as_f64() == Some(1.0));
            }
            let now = game.spots().iter().filter(|s| s.id.starts_with('c')).count();
            assert!(now >= open_colors);
            open_colors = now;
        }
    }
    // With every plant found it isn't over, or the page would open a new garden the next time
    assert_eq!(game.state()["found"].as_array().unwrap().len(), 42);
    assert!(!game.is_finished());
    let hearts = game.state()["hearts"].as_i64().unwrap();
    for _ in 0..200 { game.frame(0.05).unwrap(); }
    let wish = game.state()["wish"]["all"][0].as_i64().unwrap();
    if (wish >= 21) != (game.state()["moon"] == true) { press_spot(&mut game, "moon"); }
    press_spot(&mut game, &format!("p{wish}"));
    wait_for(&mut game, |g| g.state()["hearts"].as_i64().unwrap() > hearts);
}

#[test]
fn an_empty_place_on_goo_gardens_shelf_tells_half_of_its_mix() {
    let mut game = open("goo-garden", 0, 5).unwrap();
    // A garden from before there were clues
    set_up(&mut game, |state| { state.as_object_mut().unwrap().remove("clue"); });
    // (Red and yellow, and then a white one, with white still to come)
    for (plant, clue, says) in [(1, 1, "yellow"), (15, -1, "haven't found")] {
        press_spot(&mut game, &format!("q{plant}"));
        assert_eq!(game.state()["clue"], clue);
        assert!(game.status().unwrap().status.contains(says), "{}", game.status().unwrap().status);
        game.items(false).unwrap();
    }
    press_spot(&mut game, "q1");
    press_spot(&mut game, "c0");
    press_spot(&mut game, "c1");
    assert_eq!((&game.state()["found"], &game.state()["clue"]), (&json!([1]), &json!(-1)));
}

#[test]
fn goo_gardens_wishes_can_all_be_granted_and_bring_every_present() {
    let mut game = open("goo-garden", 0, 9).unwrap();
    let grow = |game: &mut Player, plant: i64| {
        let mut high = 0;
        while (high + 1) * (high + 2) / 2 <= plant % 21 { high += 1; }
        if (plant >= 21) != (game.state()["moon"] == true) { press_spot(game, "moon"); }
        press_spot(game, &format!("c{}", plant % 21 - high * (high + 1) / 2));
        press_spot(game, &format!("c{high}"));
        wait_for(game, |g| g.state()["grown"].as_f64() == Some(1.0));
    };
    for plant in [0, 1, 2] { grow(&mut game, plant); }
    let mut hearts = 0;
    for turn in 0..60 {
        wait_for(&mut game, |g| !g.state()["wish"].is_null());
        let mut all: Vec<i64> = serde_json::from_value(game.state()["wish"]["all"].clone()).unwrap();
        if game.state()["found"].as_array().unwrap().len() < 8 { all.retain(|&plant| plant < 21); }
        // (Each can be grown with what's open so far, or the spots wouldn't be there)
        grow(&mut game, all[turn % all.len()]);
        let now = game.state()["hearts"].as_i64().unwrap();
        assert!(now > hearts, "a wish wasn't granted: {}", game.state());
        hearts = now;
        game.items(false).unwrap();
        // (Once the garden has every present, the gardener gets hats)
        assert!(hearts < 55 || game.state()["says"].as_str().is_some_and(|says| !says.contains("left you") || says.contains("for the gardener")), "{}", game.state()["says"]);
    }
    assert!(hearts >= 55, "only {hearts} hearts in an hour of visitors");
}

#[test]
fn only_what_is_dragged_takes_a_touch_from_the_page() {
    let grabs = |id: &str| open(id, 0, 5).unwrap().status().unwrap().grabs;
    assert!(grabs("sudoku").is_empty());
    assert!(grabs("checkers").is_empty());
    assert_eq!(grabs("loners").len(), 1);
    assert_eq!(grabs("brick-splat"), [[0.0, 0.0, 1.0, 1.5]]);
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
            while game.state()["far"].as_f64().unwrap() < 2300.0 {
                let state = game.state().clone();
                let number = |v: &Value| v.as_f64().unwrap();
                let (far, speed) = (number(&state["far"]), number(&state["speed"]));
                assert_eq!(state["size"], 3, "level {level}, seed {seed} was hit at {far}");
                let blocks: Vec<(f64, &str, i64)> = state["things"].as_array().unwrap().iter()
                    .map(|t| (number(&t["at"]), t["kind"].as_str().unwrap(), t["lane"].as_i64().unwrap()))
                    .filter(|(at, kind, _)| *at > far - 0.3 && ["crate", "rock", "roller", "beam", "boulder"].contains(kind)).collect();
                let gap = state["gaps"].as_array().unwrap().iter().map(|g| number(&g["from"])).find(|from| *from > far);
                let row = blocks.first().map_or(f64::MAX, |b| b.0);
                let soon = |at: f64| (at - far) / speed < 0.2;
                if gap.is_some_and(soon) {
                    game.key("ArrowUp").unwrap();
                } else if soon(row) && blocks[0].1 == "beam" {
                    game.key("ArrowDown").unwrap();
                } else if row < f64::MAX && blocks[0].1 != "beam" {
                    let mut taken: Vec<i64> = blocks.iter().filter(|b| b.0 == row).map(|b| b.2).collect();
                    // (A barrel rolls over two lanes)
                    taken.extend(state["things"].as_array().unwrap().iter().filter(|t| t["at"].as_f64() == Some(row)).filter_map(|t| t["other"].as_i64()));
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
fn goo_riders_jumps_when_pressed_just_before_landing_and_notices_a_close_one() {
    let mut game = ride(json!([]));
    game.key("ArrowUp").unwrap();
    run_for(&mut game, 0.68);
    assert!(game.state()["y"].as_f64().unwrap() > 0.05, "still in the air");
    game.key_up("ArrowUp");
    game.key("ArrowUp").unwrap();
    run_for(&mut game, 0.3);
    assert!(game.state()["y"].as_f64().unwrap() > 0.5, "it jumps again once it's down: {}", game.state());
    for (at, stars) in [(2.3, 2), (9.0, 0)] {
        let mut game = ride(json!([{ "kind": "rock", "at": at, "lane": 0 }]));
        game.key("ArrowLeft").unwrap();
        run_for(&mut game, 1.5);
        assert_eq!((&game.state()["stars"], &game.state()["size"]), (&json!(stars), &json!(3)), "a rock {at} away");
    }
}

/// A stage lost in Goo Multiplier is tried again on the same road, with more goos to start with.
#[test]
fn goo_multiplier_tries_the_same_road_again_with_more() {
    let mut game = open("goo-multiplier", 0, 3).unwrap();
    let road = game.state()["things"].clone();
    set_up(&mut game, |state| { state["phase"] = json!("lost"); state["things"] = json!([]); state["far"] = json!(90.0); });
    game.act(&json!(["spot", "again"])).unwrap();
    assert_eq!((&game.state()["things"], &game.state()["army"], &game.state()["stage"]), (&road, &json!(15), &json!(1)));
}

/// A lost stage also goes on from where it was lost, past whoever was in the way, and is worth one star then.
#[test]
fn goo_multiplier_goes_on_from_where_it_was_lost() {
    let mut game = open("goo-multiplier", 0, 3).unwrap();
    set_up(&mut game, |state| {
        state["things"] = json!([{ "kind": "foes", "at": 42.0, "count": 30, "was": 30 }, { "kind": "king", "at": 50.0, "count": 5, "was": 5 }]);
        state["far"] = json!(39.0); state["army"] = json!(12); state["par"] = json!(1);
    });
    wait_for(&mut game, |g| g.state()["phase"] == "lost");
    run_for(&mut game, 1.2);
    game.act(&json!(["spot", "up"])).unwrap();
    assert!(game.state()["far"].as_f64().unwrap() > 39.0);
    wait_for(&mut game, |g| g.state()["phase"] != "run");
    assert_eq!((&game.state()["phase"], &game.state()["stars"]), (&json!("won"), &json!(1)));
}

/// Guards take goos only from an army on their side, and a gate that changes places gives what it showed at the end.
#[test]
fn goo_multiplier_has_guards_and_gates_that_change_places() {
    let run = |x: f64| {
        let mut game = open("goo-multiplier", 0, 3).unwrap();
        set_up(&mut game, |state| {
            state["things"] = json!([{ "kind": "gate", "at": 30.0, "swap": true, "left": { "op": "+", "by": 5 }, "right": { "op": "+", "by": 1 } },
                { "kind": "guards", "at": 34.0, "x": -1.2, "count": 4, "was": 4 }, { "kind": "friends", "at": 36.0, "x": -1.2, "count": 9 }, { "kind": "king", "at": 90.0, "count": 5, "was": 5 }]);
            state["far"] = json!(20.0); state["army"] = json!(20); state["x"] = json!(x); state["to"] = json!(x);
        });
        wait_for(&mut game, |g| g.state()["things"].as_array().unwrap().len() == 1);
        game.state()["army"].as_i64().unwrap()
    };
    assert_eq!((run(-1.2), run(1.2)), (20 + 5 - 4 + 9, 20 + 1));
}

#[test]
fn goo_riders_shrinks_with_each_hit_until_the_ride_ends() {
    let row = |at: f64| (-1..=1).map(move |lane| json!({ "kind": "rock", "at": at, "lane": lane }));
    let mut game = ride((0..4).flat_map(|i| row(5.0 + i as f64 * 20.0)).collect());
    set_up(&mut game, |state| state["bubble"] = json!(true));
    wait_for(&mut game, |g| g.state()["bubble"] == false);
    assert_eq!(game.state()["size"], 3, "the bubble took it");
    wait_for(&mut game, |g| g.state()["size"] == 2);
    wait_for(&mut game, |g| g.state()["size"] == 0);
    run_for(&mut game, 1.2);
    assert!(!game.is_finished(), "it can ride on");
    game.act(&json!(["spot", "done"])).unwrap();
    assert!(game.is_finished() && !game.has_won());
}

/// After a splat, the ride goes on from the start of the land it was in, and the best of the ride still counts.
#[test]
fn goo_riders_rides_on_from_the_last_land() {
    let mut game = ride(json!([]));
    set_up(&mut game, |state| { state["far"] = json!(700.0); state["next"] = json!(900.0); state["stars"] = json!(30); state["had"] = json!(12); state["over"] = json!(true); state["size"] = json!(0); });
    run_for(&mut game, 1.2);
    let score = game.status().unwrap().score;
    game.act(&json!(["spot", "on"])).unwrap();
    let state = game.state();
    assert_eq!((&state["far"], &state["stars"], &state["size"], &state["over"]), (&json!(480.0), &json!(12), &json!(3), &json!(false)));
    assert_eq!(game.status().unwrap().score, score);
    run_for(&mut game, 0.5);
    assert!(game.state()["far"].as_f64().unwrap() > 480.0, "it rides again");
}

/// A land's goal gives ten stars once.
#[test]
fn goo_riders_gives_stars_for_a_goal() {
    let mut game = ride(json!([4.0, 5.3, 6.6].map(|at| json!({ "kind": "star", "at": at, "lane": 0 }))));
    set_up(&mut game, |state| state["goal"]["many"] = json!(2));
    run_for(&mut game, 1.5);
    assert_eq!((&game.state()["stars"], &game.state()["goals"]), (&json!(13), &json!(1)));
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
    let twists: std::collections::HashSet<i64> = (1..13).map(|seed| open("goo-racing", 0, seed).unwrap().state()["twist"].as_i64().unwrap()).collect();
    assert_eq!(twists.len(), 4);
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
fn goo_racing_has_ramps_to_fly_from_and_snails_to_go_around() {
    // Drives over the only thing at `segment`, and gives the race after it
    let over = |twist: i64, segment: f64, x: f64, boost: f64| {
        let mut game = open("goo-racing", 0, 5).unwrap();
        set_up(&mut game, |state| {
            state["twist"] = json!(twist);
            state["wait"] = json!(0.0);
            state["stars"] = json!(0);
            state["speed"] = json!(20.0);
            state["boost"] = json!(boost);
            state["rivals"] = json!([]);
            state["d"] = json!(segment * 2.4 - 0.5);
            state["x"] = json!(x);
            // (Straight, so nothing pushes it)
            for bend in state["bends"].as_array_mut().unwrap() { *bend = json!(0.0); }
            // (Where a snail is in the middle)
            state["time"] = json!((8.0 * std::f64::consts::PI - segment) / 0.7);
        });
        run_for(&mut game, 0.2);
        game
    };
    let mut flying = over(1, 21.0, -1.9, 0.0);
    assert!(flying.state()["air"].as_f64().unwrap() > 0.3);
    wait_for(&mut flying, |g| g.state()["air"].as_f64() == Some(0.0));
    assert!(flying.state()["boost"].as_f64().unwrap() > 0.5, "no boost for landing");
    assert!(over(2, 13.0, 0.0, 0.0).state()["slow"].as_f64().unwrap() > 0.0, "the snail wasn't in the way");
    let bowled = over(2, 13.0, 0.0, 1.0);
    assert_eq!((bowled.state()["slow"].as_f64(), bowled.state()["stars"].as_i64()), (Some(0.0), Some(1)));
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

#[test]
fn goo_racing_rewards_a_good_start_and_a_slipstream() {
    for (press, flying) in [(0.9, true), (2.0, false), (0.0, false)] {
        let mut game = open("goo-racing", 0, 5).unwrap();
        wait_for(&mut game, |g| g.state()["wait"].as_f64().unwrap() <= press);
        if press > 0.0 { game.key(" ").unwrap(); }
        wait_for(&mut game, |g| g.state()["wait"] == 0.0);
        run_for(&mut game, 0.3);
        assert_eq!(game.state()["boost"].as_f64().unwrap() > 0.5, flying, "boost pressed with {press} to go");
    }
    for (beside, pulled) in [(0.0, true), (2.4, false)] {
        let mut game = open("goo-racing", 0, 5).unwrap();
        set_up(&mut game, |state| {
            let mut rival = state["rivals"][0].clone();
            for (name, value) in [("d", 8.0), ("x", beside), ("to", beside), ("speed", 25.0), ("think", 9.0)] { rival[name] = json!(value); }
            for (name, value) in [("wait", 0.0), ("speed", 25.0), ("d", 2.0), ("x", 0.0)] { state[name] = json!(value); }
            state["rivals"] = json!([rival]);
        });
        let mut most = 0.0_f64;
        for _ in 0..40 { game.frame(1.0 / 30.0).unwrap(); most = most.max(game.state()["boost"].as_f64().unwrap()); }
        assert_eq!(most > 0.3, pulled, "a kart {beside} to the side");
    }
}

/// Plays levels of Goo Match by the swap that clears the most of what's wanted. Gives how many of `tries` boards it wins.
fn match_won(stage: i64, seed: u64) -> bool {
    let mut game = open("goo-match", 0, seed + 1).unwrap();
    // (Winning the level before sets this one up)
    set_up(&mut game, |state| {
        state["stage"] = json!(stage - 1);
        state["phase"] = json!("won");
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
}

#[test]
fn goo_match_levels_can_be_won_and_lost() {
    for stage in [1, 2, 3, 5, 6, 9, 12, 14, 20] {
        assert!(enough(3, 12, |seed| match_won(stage, seed as u64)), "level {stage} is won less than 3 times of 12");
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
    defend_from(defense_at(stage), towers, upgrades)
}
fn defend_from(mut game: Player, towers: &[usize], upgrades: bool) -> Player {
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
            // (Only on the last two does it matter)
            let plain = if stage < 7 { Value::Null } else { defend(stage, mix, false).state() };
            (stage, best.state()["phase"] == "won", best.state()["hearts"].clone(), best.state()["wave"].clone(), plain["phase"] == "won", plain["wave"].clone(), defend(stage, &[], false).state()["phase"] == "won")
        })).collect();
        told.extend(maps.into_iter().map(|map| map.join().unwrap()));
    });
    for map in &told { println!("{map:?}"); }
    for (stage, best, _, _, plain, _, none) in told {
        assert!(best, "map {stage} can't be won by building");
        assert!(!none, "map {stage} is won with nothing built");
        assert!(!plain, "map {stage} is won without making a tower better");
    }
}

/// Prints how much stronger the goos of each made map can be with hearts to spare, for `stronger` in game.json, which has the
/// maps a bot holds without losing a heart. Print it again after changing towers, goos, or how maps are made.
#[test]
#[ignore = "prints numbers to put in game.json"]
fn prints_how_much_stronger_defense_maps_can_be() {
    let next = std::sync::atomic::AtomicUsize::new(9);
    let found = std::sync::Mutex::new(std::collections::BTreeMap::new());
    std::thread::scope(|scope| {
        for _ in 0..6 {
            scope.spawn(|| loop {
                let stage = next.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                if stage > 68 { break; }
                let hearts = |more: f64| {
                    let mut game = defense_at(stage);
                    set_up(&mut game, |state| state["more"] = json!(more));
                    let state = defend_from(game, &[0, 1, 0, 2], true).state();
                    if state["phase"] == "won" { state["hearts"].as_i64().unwrap() } else { 0 }
                };
                if hearts(1.0) < 20 { continue; }
                // (Up to the first that costs a third of the hearts, and one step back from there)
                let mut best = 1.0;
                for more in [1.08, 1.16, 1.24, 1.32, 1.4] {
                    if hearts(more) < 14 { break; }
                    best = more;
                }
                // (The first few grow harder a little at a time)
                best = best.min(1.0 + 0.05 * (stage as f64 - 8.0));
                if best > 1.0 { found.lock().unwrap().insert(stage, best); }
            });
        }
    });
    println!("STRONGER {}", serde_json::to_string(&*found.lock().unwrap()).unwrap());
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

/// On maps without end, goos who get through make the next waves weaker.
#[test]
fn goo_defense_waves_go_by_how_the_last_went() {
    let hp = |stage: usize, less: i64| {
        let mut game = defense_at(stage);
        press_spot(&mut game, "next");
        set_up(&mut game, |state| { state["foes"] = json!([]); state["coming"] = json!([]); state["wave"] = json!(1); state["hearts"] = json!(20 - less); });
        press_spot(&mut game, "next");
        wait_for(&mut game, |g| !g.state()["foes"].as_array().unwrap().is_empty());
        game.state()["foes"][0]["most"].as_f64().unwrap()
    };
    let (hurt, held) = (hp(12, 5), hp(12, 0));
    assert!(hurt < held * 0.92, "{hurt} after losing hearts, and {held} after losing none");
    assert_eq!(hp(4, 5), hp(4, 0), "the maps of the story stay as they are");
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

/// The third level of a tower goes one of two ways, and the goo rain comes once, when it's full.
#[test]
fn goo_defense_has_two_ways_for_a_tower_and_rain_when_its_cloud_is_full() {
    let tower = |kind: &str, level: i64, other: bool| json!([{ "kind": kind, "x": 2, "z": 3, "level": level, "wait": 0.0, "turn": 0.0, "kick": 0.0, "other": other }]);
    let foe = |id: i64, far: f64, hp: f64| json!({ "id": id, "kind": "gloom", "hp": hp, "most": hp, "far": far, "slow": 0.0, "way": 0 });
    let hurt = |kind: &str, other: bool| {
        let mut game = defense_at(5);
        set_up(&mut game, |state| {
            state["towers"] = tower(kind, 3, other);
            state["foes"] = json!([foe(90, 12.0, 9000.0), foe(91, 11.4, 9000.0), foe(92, 11.0, 9000.0)]);
        });
        for _ in 0..24 { game.frame(0.05).unwrap(); }
        game.state()["foes"].as_array().unwrap().iter().filter(|f| f["hp"].as_f64() < Some(9000.0)).count()
    };
    assert_eq!([hurt("cannon", false), hurt("cannon", true), hurt("wizard", false), hurt("wizard", true)], [1, 2, 1, 3]);

    let mut game = defense_at(5);
    set_up(&mut game, |state| {
        state["towers"] = tower("cannon", 2, false);
        state["crystals"] = json!(900);
    });
    press_spot(&mut game, "at 2 3");
    press_spot(&mut game, "other");
    assert_eq!((&game.state()["towers"][0]["level"], &game.state()["towers"][0]["other"]), (&json!(3), &json!(true)));

    // A save from before the rain starts with an empty cloud
    set_up(&mut game, |state| {
        for key in ["rain", "drops"] { state.as_object_mut().unwrap().remove(key); }
        state["chosen"] = json!(-1);
        state["towers"] = json!([]);
        state["foes"] = json!([foe(90, 12.0, 100.0), foe(91, 2.0, 100.0)]);
    });
    game.frame(0.05).unwrap();
    game.items(false).unwrap();
    press_spot(&mut game, "rain");
    assert_eq!(game.state()["foes"][0]["hp"].as_f64(), Some(100.0));
    set_up(&mut game, |state| state["rain"] = json!(1.0));
    press_spot(&mut game, "rain");
    for _ in 0..20 { game.frame(0.05).unwrap(); }
    let left = |game: &Player, i: usize| game.state()["foes"][i]["hp"].as_f64().unwrap();
    assert!(left(&game, 0) < 90.0 && left(&game, 1) == 100.0);
    assert!(game.state()["rain"].as_f64() < Some(1.0));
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

/// Past the eighth map, two things to take along are offered, and what's chosen helps on the next map only.
#[test]
fn goo_defense_takes_something_along_past_the_eighth_map() {
    let win = |stage: i64, gift: &str| {
        let mut game = open("goo-defense", 0, 3).unwrap();
        game.act(&json!(["set", { "stage": stage, "reached": stage, "gift": gift, "wave": 99, "coming": [], "foes": [], "talk": [] }])).unwrap();
        game.frame(0.05).unwrap();
        assert_eq!(game.state()["phase"], "won");
        if game.spots().iter().any(|s| s.id == "skip") { press_spot(&mut game, "skip"); }
        game
    };
    // (On the story's maps there's only the next one)
    let mut early = win(4, "");
    assert!(!early.spots().iter().any(|s| s.id == "other"));
    press_spot(&mut early, "go");
    assert_eq!(early.state()["gift"], "");
    for (n, button) in ["go", "other"].iter().enumerate() {
        let mut game = win(9, "rain");
        let offer = game.state()["offer"].clone();
        assert!(offer[0] != offer[1] && offer[0] != "rain" && offer[1] != "rain", "{offer}");
        press_spot(&mut game, button);
        assert_eq!((&game.state()["gift"], &game.state()["stage"]), (&offer[n], &json!(10)));
    }
    let crystals = |gift: &str| {
        let mut game = win(9, "");
        game.act(&json!(["set", { "offer": [gift, "rain"] }])).unwrap();
        press_spot(&mut game, "go");
        game.state()["crystals"].as_i64().unwrap()
    };
    assert_eq!(crystals("rich"), crystals("gold") + 150);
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

/// Builds a level of Goo Tower by dropping each block where it lies lowest and best held up, without glue. Says whether it's done with a
/// heart left.
fn build_tower(stage: i64, seed: u64) -> bool {
    let mut game = open("goo-tower", 0, seed).unwrap();
    set_up(&mut game, |state| {
        state["stage"] = json!(stage - 1);
        state["phase"] = json!("won");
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
            return state["phase"] == "won" && state["hearts"] != 0;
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
        // (Aimed against the wind, which turns round every third block, and let go as the crane swings through the middle)
        let dropped = state["things"].as_array().unwrap().len() as i64 - state["stands"].as_i64().unwrap();
        if stage > 5 && stage % 5 == 1 { best.1 -= if dropped / 3 % 2 == 0 { 0.45 } else { -0.45 }; }
        if stage > 5 && stage % 5 == 3 { wait_for(&mut game, |g| (g.state()["clock"].as_f64().unwrap() * 1.9).sin().abs() < 0.07); }
        tap_at(&mut game, (0.5 + best.1 / 7.2) as f32, 0.8);
        game.frame(1.0 / 60.0).unwrap();
    }
    false
}

#[test]
fn goo_tower_levels_can_be_built() {
    for stage in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 16, 20] {
        assert!(enough(4, 6, |seed| build_tower(stage, seed as u64 + 1)), "level {stage} was built less than 4 times of 6");
    }
}

#[test]
fn a_goo_tower_block_that_falls_costs_a_heart_and_comes_back() {
    let mut game = open("goo-tower", 0, 1).unwrap();
    let left = |g: &Player| g.state()["queue"].as_array().unwrap().len();
    let before = left(&game);
    // (With no hearts left, building goes on, and there's glue to help)
    for hearts in [2, 1, 0, 0] {
        wait_for(&mut game, |g| g.state()["held"].as_i64().unwrap() >= 0);
        tap_at(&mut game, 0.02, 0.8);
        wait_for(&mut game, |g| g.state()["held"] == -1);
        wait_for(&mut game, |g| g.state()["things"].as_array().unwrap().len() == 1 && g.state()["held"].as_i64().unwrap() >= 0);
        assert_eq!((left(&game), &game.state()["hearts"]), (before, &json!(hearts)), "one was taken and one came back");
    }
    assert_eq!((&game.state()["phase"], &game.state()["glue"]), (&json!("play"), &json!(1)));
}

/// A game kept from when a level could be lost goes on with what was built, and with glue to help.
#[test]
fn a_goo_tower_lost_before_goes_on_as_it_was_built() {
    let mut game = open("goo-tower", 0, 1).unwrap();
    tap_at(&mut game, 0.5, 0.8);
    wait_for(&mut game, |g| g.state()["held"].as_i64().unwrap() >= 0 && g.state()["still"].as_f64().unwrap() >= 1.0);
    set_up(&mut game, |state| {
        for new in ["glue", "neat", "got", "slips"] { state.as_object_mut().unwrap().remove(new); }
        state["phase"] = json!("lost"); state["hearts"] = json!(0);
    });
    let count = |g: &Player, of: &str| g.state()[of].as_array().unwrap().len();
    let before = (count(&game, "things"), count(&game, "queue"));
    tap_at(&mut game, 0.5, 0.8);
    let state = game.state();
    assert_eq!(((count(&game, "things"), count(&game, "queue")), &state["phase"], &state["glue"]), (before, &json!("play"), &json!(1)));
}

/// Half over the edge, a block falls. Glued, it stays there and carries another.
#[test]
fn goo_tower_glue_holds_a_block_over_the_edge() {
    for glue in [false, true] {
        let mut game = open("goo-tower", 0, 1).unwrap();
        let stand = game.state()["things"][0].clone();
        let edge = stand["x"].as_f64().unwrap() + stand["w"].as_f64().unwrap() / 2.0 + 0.1;
        set_up(&mut game, |state| { state["glue"] = json!(1); state["held"] = json!(0); });
        if glue { assert!(game.key("g").unwrap()); }
        tap_at(&mut game, (0.5 + edge / 7.2) as f32, 0.8);
        wait_for(&mut game, |g| g.state()["held"].as_i64().unwrap() >= 0 && g.state()["still"].as_f64().unwrap() >= 1.0);
        let state = game.state();
        let now = json!([state["things"].as_array().unwrap().len(), state["hearts"], state["glue"]]);
        assert_eq!(now, if glue { json!([2, 3, 0]) } else { json!([1, 2, 1]) }, "blocks and stands, hearts, and glue");
    }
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
fn every_wish_in_goo_studio_can_be_granted_by_its_clues() {
    let mut game = open("goo-studio", 0, 1).unwrap();
    let content = game.data().content.clone();
    let wishes = content["wishes"].as_array().unwrap().len();
    for turn in 0..wishes {
        press_spot(&mut game, "dice");
        let asked = content["wishes"][turn].to_string();
        let color = content["colors"].as_array().unwrap().iter().find(|c| !asked.contains(&format!("color {}", c.as_str().unwrap()))).unwrap();
        game.act(&json!(["set", { "look": { "color": color, "mood": "worried", "eyes": "slits", "room": 0, "size": 1, "wears": {} } }])).unwrap();
        for part in content["wishes"][turn]["parts"].as_array().unwrap() {
            press_spot(&mut game, "show");
            assert_eq!(content["wishes"][turn]["parts"][game.state()["clue"].as_u64().unwrap() as usize], *part, "the clue is for what's missing");
            let what = part["any"][0].as_str().unwrap();
            let (group, spot) = match what.split_once(' ') {
                Some(("room", _)) => ("room", what.to_string()),
                Some(_) => ("body", what.to_string()),
                None => (content["groups"].as_array().unwrap().iter().find(|g| g["things"].as_array().is_some_and(|all| all.contains(&part["any"][0]))).unwrap()["id"].as_str().unwrap(), format!("wear {what}")),
            };
            press_spot(&mut game, &format!("group {group}"));
            press_spot(&mut game, &spot);
        }
        press_spot(&mut game, "show");
        assert!(game.state()["glad"].as_f64() > Some(0.0), "wish {turn}");
        run_for(&mut game, 3.0);
        assert_eq!(game.state()["wish"], json!(turn + 1));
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
            state["reached"] = json!(3);
        });
        press_spot(&mut game, "map");
        press_spot(&mut game, &format!("stop{}", area + 1));
        game.key("Escape").unwrap();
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
        for new in ["talk", "told", "said", "quiet", "color", "ending", "pools", "beds", "freed", "met", "half", "lever", "king", "stars", "moons", "loot", "reached", "night"] { state.as_object_mut().unwrap().remove(new); }
        state["area"] = json!(2);
        state["level"] = json!(4);
    });
    game.items(false).unwrap();
    run_for(&mut game, 0.2);
    assert_eq!((&game.state()["area"], &game.state()["level"], &game.state()["freed"]), (&json!(2), &json!(4), &json!(false)));
    // The realms behind it are on the map, with a star each, and their chests don't give the same again
    let state = game.state();
    let chests = |area: usize| game.data().content["areas"][area]["gifts"].as_array().unwrap().len();
    assert_eq!((&state["reached"], &state["stars"], &state["loot"]), (&json!(2), &json!([1, 1, 0, 0]), &json!([chests(0), chests(1), 0, 0])));
    assert!(!game.state()["talk"].as_array().unwrap().is_empty());
}

#[test]
fn goo_realms_can_be_finished() {
    let mut game = open("goo-realms", 0, 4).unwrap();
    let (mut deaths, mut reached, mut fell) = (0, 0, 0);
    // What its song is told, whenever that changes
    let mut moments = Vec::new();
    for _ in 0..30 * 60 * 25 {
        moments.extend(game.status().unwrap().moment.map(|m| ["intensity", "boss", "quiet"].map(|name| m.get(name).copied().unwrap_or(0.0))));
        let s = game.state().clone();
        if s["won"] == true { break; }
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
            if deaths == 1 { fell = s["foes"].as_array().unwrap().len(); }
            game.key(" ").unwrap();
            game.key_up(" ");
            continue;
        }
        if s["card"] == true {
            game.key(" ").unwrap();
            game.key_up(" ");
            continue;
        }
        if deaths == 1 && fell > 0 {
            assert_eq!((s["foes"].as_array().unwrap().len(), &s["hearts"]), (fell, &s["most"]), "whoever was beaten stays so after a fall");
            fell = 0;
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
    println!("realms: reached {reached}, {deaths} deaths, map row {}, level {}, {} seconds, {}, stars {}", s["z"], s["level"], s["time"], s["hearts"], s["stars"]);
    assert!(s["won"] == true, "reached realm {reached}: at {} {}", s["x"], s["z"]);
    assert!(s["stars"].as_array().unwrap().iter().all(|n| n.as_i64() > Some(0)), "{}", s["stars"]);
    // Its song has a fight, a guard, talking, and calm between them, and it's calm at the end
    for (what, there) in [("a goo", moments.iter().any(|m| m[0] > 0.0 && m[0] < 1.0)), ("a guard", moments.contains(&[1.0, 1.0, 0.0])), ("talking", moments.contains(&[0.0, 0.0, 1.0])), ("the end", moments.last() == Some(&[0.0; 3]))] {
        assert!(there, "the song isn't told of {what}: {moments:?}");
    }
    // The first realm again, by night: more goos there, and what its chests held isn't found twice
    let (loot, blade, most) = (s["loot"].clone(), s["blade"].clone(), s["most"].clone());
    for spot in ["map", "night", "stop1"] { press_spot(&mut game, spot); }
    let s = game.state();
    let goos = game.data().content["areas"][0]["rows"].as_array().unwrap().iter().flat_map(|r| r.as_str().unwrap().chars()).filter(|c| "Gs".contains(*c)).count();
    assert_eq!((&s["area"], &s["night"], s["foes"].as_array().unwrap().len()), (&json!(0), &json!(true), goos * 2 + 1));
    let chest = s["map"].as_array().unwrap().iter().enumerate().find_map(|(z, row)| row.as_array().unwrap().iter().position(|c| c == "C").map(|x| (x, z))).unwrap();
    set_up(&mut game, |state| {
        state["foes"] = json!([]);
        state["talk"] = json!([]);
        state["x"] = json!(chest.0 as f64 + 0.5);
        state["z"] = json!(chest.1 as f64 + 1.45);
        state["note_time"] = json!(0.0);
    });
    run_for(&mut game, 0.2);
    let s = game.state();
    assert_eq!((&s["loot"], &s["blade"], &s["most"], &s["note"]), (&loot, &blade, &most, &json!("A potion!")));
}

/// A shield raised just before a ball comes sends it back at whoever spat it.
#[test]
fn a_goo_realms_shield_raised_in_time_sends_a_ball_back() {
    for early in [false, true] {
        let mut game = open("goo-realms", 0, 3).unwrap();
        set_up(&mut game, |state| {
            state["x"] = json!(4.5);
            state["z"] = json!(5.5);
            state["talk"] = json!([]);
            state["foes"] = json!([]);
            state["magic"] = json!(0.0);
            state["balls"] = json!([{ "mine": false, "x": 7.5, "z": 5.5, "dx": -4.0, "dz": 0.0, "left": 2.0, "hit": [] }]);
        });
        run_for(&mut game, if early { 0.05 } else { 0.45 });
        game.key("f").unwrap();
        run_for(&mut game, 0.45);
        let s = game.state();
        let back = s["balls"].as_array().unwrap().iter().any(|b| b["mine"] == true && b["dx"].as_f64() > Some(5.0));
        assert_eq!((back, &s["hearts"]), (!early, &json!(5)), "raised early {early}: {}", s["balls"]);
    }
}

fn hear_out(game: &mut Player) {
    if game.state()["talk"].as_array().is_some_and(|talk| !talk.is_empty()) { press_spot(game, "skip"); }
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
        // (Neighbors have something to say now and then, and at a fair there's a wish to make)
        hear_out(&mut game);
        if game.state()["wishing"] == true { press_spot(&mut game, "wish grow"); }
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
                hear_out(&mut game);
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
    assert!(s["goal"].as_i64().unwrap() >= 12, "the goals lead the way: {}", s["goal"]);
    println!("valley: goal {}, level {} with {} coins, {} orders filled, minutes to each level {levels:?}", s["goal"], s["level"], s["coins"], s["filled"]);
    assert!(s["level"].as_i64().unwrap() >= 7, "level {}", s["level"]);
}

#[test]
fn goo_valley_goes_on_while_its_closed() {
    let mut game = open("goo-valley", 0, 6).unwrap();
    game.set_clock(1_700_000_000);
    game.frame(0.05).unwrap();
    hear_out(&mut game);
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

#[test]
fn goo_valleys_water_helps_once_and_an_older_valley_gets_its_goals_and_callers() {
    let mut game = open("goo-valley", 0, 6).unwrap();
    let new = ["goal", "did", "caller", "next_call"];
    set_up(&mut game, |state| { for key in new { state.as_object_mut().unwrap().remove(key); } state["level"] = json!(6); });
    game.set_clock(1_700_000_000);
    game.frame(0.05).unwrap();
    hear_out(&mut game);
    game.frame(0.05).unwrap();
    assert!(game.state()["goal"].as_i64() > Some(5), "it skips what it's long past");
    press_spot(&mut game, "at 2 4");
    let planted = |game: &Player| game.state()["things"].as_array().unwrap().iter().find(|t| t["c"] == 2 && t["r"] == 4).unwrap()["at"].as_i64().unwrap();
    assert_eq!(planted(&game), 1_700_000_000);
    for _ in 0..2 { press_spot(&mut game, "at 2 4"); assert_eq!(planted(&game), 1_700_000_000 - 6); }
    // Picking a crop often earns its stars, and with all three it's ripe in half the time, in a valley from before there were any too
    set_up(&mut game, |state| { state.as_object_mut().unwrap().remove("skill"); });
    let mut now = 1_700_000_100;
    for _ in 0..30 {
        game.set_clock(now);
        game.frame(0.05).unwrap();
        for _ in 0..2 { press_spot(&mut game, "at 2 4"); }
        now += 21;
    }
    game.set_clock(now);
    press_spot(&mut game, "at 2 4");
    press_spot(&mut game, "at 2 4");
    game.set_clock(now + 9);
    assert!(!game.status().unwrap().status.contains("3 ripe"));
    game.set_clock(now + 10);
    assert!(game.status().unwrap().status.contains("3 ripe"), "{} {}", game.state()["skill"], game.status().unwrap().status);
    // Whoever passes by brings something, once
    set_up(&mut game, |state| { state["caller"] = json!({ "who": 1, "x": 0.0, "gave": 0.0 }); state["coins"] = json!(0); state["goal"] = json!(99); });
    for _ in 0..2 { press_spot(&mut game, "caller"); assert_eq!(game.state()["coins"], 30); run_for(&mut game, 0.2); }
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
                let left = (next["at"].as_f64().unwrap() - state["far"].as_f64().unwrap()) / (6.4 * (1.0 + stage.min(12) as f64 * 0.02));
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
    let lost = many(40, |i| {
        let (stage, seed) = (i as i64 / 4 + 1, i as u64 % 4 + 1);
        let end = run_multiplier(stage, seed, true);
        assert_eq!(end["phase"], "won", "stage {stage}, seed {seed}: {end}");
        run_multiplier(stage, seed, false)["phase"] == "lost"
    }).into_iter().filter(|lost| *lost).count();
    assert!(lost >= 36, "the gates hardly matter: {lost} of 40 were lost by always taking the worse one");
}

/// Brings an army of 60 to a king of 50, somewhere, and gets out of his way or doesn't. Gives how many are left.
fn meet_king(stage: i64, seed: u64, dodge: bool) -> i64 {
    let mut game = open("goo-multiplier", 0, seed).unwrap();
    set_up(&mut game, |state| {
        state["stage"] = json!(stage);
        state["army"] = json!(60);
        state["things"] = json!([{ "kind": "king", "at": 6.0, "count": 50, "was": 50 }]);
    });
    for _ in 0..600 {
        let state = game.state();
        if state["phase"] != "run" { return state["army"].as_i64().unwrap(); }
        let (x, blow) = (state["x"].as_f64().unwrap(), &state["blow"]);
        let to = if !dodge || blow.is_null() { x } else { blow["side"].as_f64().unwrap() * -1.3 };
        game.key_up("ArrowLeft");
        game.key_up("ArrowRight");
        if to - x > 0.1 { game.key("ArrowRight").unwrap(); } else if x - to > 0.1 { game.key("ArrowLeft").unwrap(); }
        run_for(&mut game, 0.05);
    }
    panic!("the king never ends");
}

#[test]
fn a_king_who_misses_costs_fewer_goos_in_goo_multiplier() {
    for stage in [1, 3, 5, 7] {
        let left = |dodge: bool| (1..6).map(|seed| meet_king(stage, seed, dodge)).sum::<i64>();
        let (well, badly) = (left(true), left(false));
        assert!(well > badly + 12 && badly > 0, "stage {stage}: {well} left against {badly}");
    }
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

/// Out of hearts, you get up where you are with every upgrade, for a star less, and nobody is close. And a bomb beats who is.
#[test]
fn goo_survivor_gets_up_again_with_everything() {
    let mut game = open("goo-survivor", 0, 1).unwrap();
    let foe = |id: i64, x: f64| json!({ "id": id, "kind": "walker", "x": x, "z": 0.0, "hp": 5, "most": 5, "hurt": 0.0, "star": 0.0, "think": 4.0, "dx": 0.0, "dz": 0.0 });
    game.act(&json!(["set", { "x": 0.0, "z": 0.0, "time": 90.0, "hearts": 1, "level": 6, "next_gift": 500.0, "gap": 50.0, "calm": 0.0, "safe": 0.0, "fire": 9.0, "foes": [foe(1, 0.3), foe(2, 3.0)] }])).unwrap();
    run_for(&mut game, 1.5);
    assert_eq!(game.state()["phase"], "lost");
    game.act(&json!(["spot", "up"])).unwrap();
    let state = game.state();
    assert_eq!((&state["phase"], &state["hearts"], &state["level"]), (&json!("play"), &state["most"], &json!(6)));
    assert!(state["time"].as_f64().unwrap() > 90.0 && state["foes"].as_array().unwrap().iter().all(|f| f["x"].as_f64().unwrap().hypot(f["z"].as_f64().unwrap()) > 7.0), "{state}");
    game.act(&json!(["set", { "gifts": [{ "kind": "bomb", "x": 0.0, "z": 0.0, "left": 9.0 }], "foes": [foe(3, 4.0), foe(4, 8.5)] }])).unwrap();
    run_for(&mut game, 0.1);
    assert_eq!(game.state()["foes"].as_array().unwrap().len(), 1, "only those close by");
    let king = json!([{ "id": 9, "kind": "K", "x": 6.0, "z": 0.0, "hp": 0, "most": 9, "hurt": 0.0, "star": 0.0, "think": 4.0, "dx": 0.0, "dz": 0.0 }]);
    game.act(&json!(["set", { "foes": king }])).unwrap();
    run_for(&mut game, 0.1);
    assert_eq!((&game.state()["phase"], &game.state()["stars"]), (&json!("won"), &json!(2)));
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

#[test]
fn goo_popper_demo_plays_by_itself() {
    let mut game = open("goo-popper", 0, 4).unwrap();
    // The player would open board 8 next
    game.act(&json!(["set", { "trek": common::map_of(8, 1) }])).unwrap();
    game.set_demo(true);
    let (mut boards, mut won, mut frames) = (Vec::new(), Vec::new(), 0);
    let (mut swapped, mut banked, mut mapped, mut shortest, mut aimed) = (false, false, false, f64::MAX, 0.0_f64);
    let mut was = game.state();
    while won.len() < 8 {
        game.frame(0.05).unwrap();
        moment(&game);
        frames += 1;
        assert!(frames < 40_000, "the demo is stuck after {won:?}: {}", game.state());
        let state = game.state();
        let screen = state["trek"]["screen"].clone();
        if screen == "play" && state["phase"] == "play" && state["shot"].is_null() { aimed += 0.05; }
        if was["shot"].is_null() && !state["shot"].is_null() {
            shortest = shortest.min(aimed);
            aimed = 0.0;
            banked |= state["angle"].as_f64().unwrap().abs() > 0.5;
        }
        swapped |= was["demo_plan"]["swapped"] != true && state["demo_plan"]["swapped"] == true;
        mapped |= screen == "map";
        if screen != "map" {
            let level = state["trek"]["level"].as_i64().unwrap();
            assert!(level != 0 && level != 8, "it showed today's board, or the player's next: {level}");
        }
        assert_ne!(screen, "out", "it let the goo come too low");
        if screen == "play" && !boards.contains(&state["trek"]["level"].as_i64().unwrap()) { boards.push(state["trek"]["level"].as_i64().unwrap()); }
        if screen == "end" && was["trek"]["screen"] == "play" {
            won.push((state["trek"]["level"].as_i64().unwrap(), state["won"].as_i64().unwrap(), state["shots"].as_i64().unwrap()));
        }
        // (Nothing pressed reaches it)
        assert!(!game.pointer(PointerPhase::Down, 0.5, 0.7).unwrap() && !game.key(" ").unwrap());
        was = state;
    }
    println!("(board, stars, shots) {won:?}, aimed at least {shortest:.2}s");
    assert_eq!(&boards[..8], [3, 9, 13, 16, 18, 23, 25, 26]);
    assert!(mapped && swapped && banked, "map {mapped}, swap {swapped}, off the sides {banked}");
    assert!(shortest > 1.0, "it shot after only {shortest}s");
}

#[test]
fn pyramid_demo_plays_by_itself() {
    // (Today's puzzle, as the page numbers it, with the demo pressed in the middle of it)
    let mut game = open("pyramid", 0, 20261224).unwrap();
    let today = game.state()["way"].clone();
    press_spot(&mut game, "s");
    game.set_demo(true);
    let (mut frames, mut cleared, mut was, mut hinted) = (0, 0, false, false);
    while cleared < 2 {
        frames += 1;
        assert!(frames < 10_000, "it stopped going on: {}", game.state());
        game.frame(0.05).unwrap();
        if frames % 10 == 0 {
            game.items(false).unwrap();
        }
        let state = game.state();
        hinted |= state["hints"].as_i64().unwrap() > 0;
        if !state["auto"].is_null() {
            assert_ne!(state["way"], today, "a demo never shows how today's goes");
        }
        let done = state["taken"] == 28;
        if done && !was {
            cleared += 1;
            assert_eq!(state["passes"], 3, "three stars");
        }
        was = done;
        assert!(!game.is_finished());
        assert!(!game.key("h").unwrap());
    }
    assert!(hinted);
}

#[test]
fn tile_pairs_demo_plays_by_itself() {
    // Today's puzzle of each stack, as faces, which the demo must never lay
    let faces = |state: &Value| state["tiles"].as_array().unwrap().iter().map(|t| t["face"].clone()).collect::<Vec<_>>();
    let today: Vec<_> = (0..4).map(|level| faces(&open("tile-pairs", level, 20261224).unwrap().state())).collect();
    let mut game = open("tile-pairs", 0, 20261224).unwrap();
    game.set_demo(true);
    let (mut frames, mut cleared, mut was, mut chain) = (0, 0, false, 0);
    let (mut hinted, mut mixed) = (false, false);
    while cleared < 2 {
        frames += 1;
        assert!(frames < 10_000, "it stopped going on: {}", game.state());
        game.frame(0.05).unwrap();
        if frames % 10 == 0 {
            game.items(false).unwrap();
        }
        let state = game.state();
        chain = chain.max(state["longest"].as_i64().unwrap());
        if !state["auto"].is_null() && state["auto"]["at"] == 0 {
            assert!(!today.contains(&faces(&state)), "a demo never shows how today's goes");
        }
        hinted |= state["hints"].as_i64().unwrap() > 0;
        mixed |= state["mixes"].as_i64().unwrap() > 0;
        let done = state["tiles"].as_array().unwrap().iter().all(|t| t["face"] == -1);
        if done && !was {
            cleared += 1;
        }
        was = done;
        assert!(!game.is_finished());
    }
    println!("longest chain {chain}, {frames} frames");
    assert!(hinted && mixed && chain > 2, "hint {hinted}, mix {mixed}, chain {chain}");
}
