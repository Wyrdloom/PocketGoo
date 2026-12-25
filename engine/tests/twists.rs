//! The boards with a twist: they can be won, hints alone finish them, and what the twist forbids doesn't count.

mod common;
use common::{open, press_cell, press_spot};
use fabric_engine_web::PointerPhase;
use serde_json::{Value, json};

fn number(value: &Value) -> usize { value.as_u64().unwrap() as usize }

/// How many ways a Puddles board can be filled, counted from its first open cell on, up to two.
fn ways(full: &mut Vec<Vec<bool>>, clues: &[(usize, usize, usize)]) -> usize {
    let (rows, cols) = (full.len(), full[0].len());
    let Some(at) = (0..rows * cols).find(|i| !full[i / cols][i % cols]) else { return 1 };
    let (r, c) = (at / cols, at % cols);
    let mut found = 0;
    for h in 1..=rows - r {
        for w in 1..=cols - c {
            let cells: Vec<_> = (r..r + h).flat_map(|y| (c..c + w).map(move |x| (y, x))).collect();
            if cells.iter().any(|&(y, x)| full[y][x]) { break; }
            let goos: Vec<_> = clues.iter().filter(|g| cells.contains(&(g.0, g.1))).collect();
            if goos.len() > 1 { break; }
            if goos.len() != 1 || (goos[0].2 != 0 && goos[0].2 != h * w) { continue; }
            for &(y, x) in &cells { full[y][x] = true; }
            found += ways(full, clues);
            for &(y, x) in &cells { full[y][x] = false; }
            if found > 1 { return found; }
        }
    }
    found
}

#[test]
fn puddles_with_shy_goos_and_stones_have_one_answer() {
    std::thread::scope(|all| {
        for level in 4..7 {
            all.spawn(move || for seed in 1..9 {
                let game = open("puddles", level, seed).unwrap();
                let made = game.puzzle().clone();
                let mut full = vec![vec![false; number(&made["cols"])]; number(&made["rows"])];
                for stone in made["stones"].as_array().into_iter().flatten() { full[number(&stone[0])][number(&stone[1])] = true; }
                let clues: Vec<_> = made["clues"].as_array().unwrap().iter().map(|c| (number(&c["row"]), number(&c["col"]), number(&c["size"]))).collect();
                assert_eq!(clues.iter().filter(|c| c.2 == 0).count(), [3, 0, 4][level - 4]);
                assert_eq!(full.iter().flatten().filter(|f| **f).count(), [0, 6, 5][level - 4]);
                assert_eq!(ways(&mut full, &clues), 1, "level {level}, seed {seed}");
            });
        }
    });
}

#[test]
fn hints_finish_every_twist_in_puddles() {
    for level in 4..7 {
        let mut game = open("puddles", level, 3).unwrap();
        if let Some(stone) = game.puzzle()["stones"].get(0).cloned() {
            press_cell(&mut game, number(&stone[0]), number(&stone[1]));
            assert_eq!(game.state()["puddles"], json!([]), "a stone stays dry");
        }
        let answer = game.puzzle()["solution"].as_array().unwrap().clone();
        for _ in 0..answer.len() {
            press_spot(&mut game, "hint");
            press_spot(&mut game, "hint");
            game.items(false).unwrap();
            let at = game.state()["tip"]["at"].clone();
            let (row, col) = (number(&at[0]), number(&at[1]));
            let block = answer.iter().map(|b| (number(&b["row"]), number(&b["col"]), number(&b["h"]), number(&b["w"]))).find(|b| (b.0..b.0 + b.2).contains(&row) && (b.1..b.1 + b.3).contains(&col)).unwrap();
            press_cell(&mut game, block.0, block.1);
            if block.2 * block.3 > 1 { press_cell(&mut game, block.0 + block.2 - 1, block.1 + block.3 - 1); }
        }
        assert!(game.has_won(), "level {level}");
    }
}

#[test]
fn hints_finish_every_twist_in_pipe_goo_and_bolted_pipes_stay() {
    for level in 4..8 {
        for seed in 1..6 {
            let mut game = open("pipe-goo", level, seed).unwrap();
            let bolted = game.puzzle()["stuck"].as_array().unwrap().clone();
            assert_eq!(bolted.len(), [9, 4, 4, 8][level - 4]);
            let before = game.state()["pipes"].clone();
            for at in &bolted { press_cell(&mut game, number(&at[0]), number(&at[1])); }
            assert_eq!(game.state()["pipes"], before);
            for _ in 0..400 {
                if game.is_finished() { break; }
                press_spot(&mut game, "hint");
            }
            assert!(game.has_won(), "level {level}, seed {seed}");
            game.items(false).unwrap();
        }
    }
}

/// With two tanks, a board full of goo isn't done while the goos meet, or while a sleeper has the other one.
#[test]
fn two_goos_that_meet_in_pipe_goo_are_no_win() {
    let mut game = open("pipe-goo", 5, 2).unwrap();
    let cross = |many: usize| json!(vec![vec![15; many]; many]);
    // (Every pipe open to every side)
    game.act(&json!(["set", { "pipes": cross(7), "stuck": [] }])).unwrap();
    press_cell(&mut game, 0, 0);
    let state = game.state();
    assert!(state["wet"].as_array().unwrap().iter().flat_map(|r| r.as_array().unwrap()).all(|w| *w == true));
    assert!(!game.is_finished());
    // The answer with the sleepers' wishes the other way round
    let mut game = open("pipe-goo", 5, 2).unwrap();
    let mut owners = game.state()["owners"].clone();
    for one in owners.as_array_mut().unwrap().iter_mut().flat_map(|r| r.as_array_mut().unwrap()) { *one = json!(1 - one.as_i64().unwrap()); }
    game.act(&json!(["set", { "owners": owners }])).unwrap();
    for _ in 0..400 {
        if game.state()["pipes"] == game.puzzle()["solution"] { break; }
        press_spot(&mut game, "hint");
    }
    assert_eq!(game.state()["pipes"], game.puzzle()["solution"]);
    assert!(!game.is_finished());
}

/// Gloop's ice and fences are never in the way the board was made with, and hints find the end from there.
#[test]
fn hints_finish_every_twist_in_gloop() {
    for level in 4..7 {
        for seed in 1..6 {
            let mut game = open("gloop", level, seed).unwrap();
            let state = game.state();
            let (ice, fences) = (state["ice"].as_array().unwrap().clone(), state["fences"].as_array().unwrap().clone());
            assert!((ice.is_empty(), fences.is_empty()) == [(false, true), (true, false), (false, false)][level - 4], "level {level}, seed {seed}");
            if let Some(cold) = ice.first() {
                press_cell(&mut game, number(&cold[0]), number(&cold[1]));
                assert!(game.state()["picked"].is_null(), "a frozen one can't be moved");
            }
            // Two that are alike, with a fence between them
            if let Some(f) = fences.first() {
                let mut other = open("gloop", level, seed).unwrap();
                let mut blobs = state["blobs"].clone();
                blobs[number(&f[2])][number(&f[3])] = blobs[number(&f[0])][number(&f[1])].clone();
                other.act(&json!(["set", { "blobs": blobs, "ice": [] }])).unwrap();
                press_cell(&mut other, number(&f[0]), number(&f[1]));
                press_cell(&mut other, number(&f[2]), number(&f[3]));
                assert_eq!(other.state()["blobs"], blobs, "nothing merges through a fence");
            }
            for _ in 0..40 {
                if game.is_finished() { break; }
                press_spot(&mut game, "hint");
                let tip = game.state()["tip"].clone();
                press_cell(&mut game, number(&tip["from"][0]), number(&tip["from"][1]));
                press_cell(&mut game, number(&tip["to"][0]), number(&tip["to"][1]));
                game.items(false).unwrap();
            }
            assert!(game.has_won(), "level {level}, seed {seed}");
        }
    }
}

/// Off the way it was made with, a hint thinks for itself, and the merges it shows are ones that can be made.
#[test]
fn gloops_hints_mind_ice_and_fences_when_they_think() {
    let mut shown = 0;
    for seed in 1..8 {
        let mut game = open("gloop", 4, seed).unwrap();
        game.act(&json!(["set", { "way": [] }])).unwrap();
        for _ in 0..12 {
            if game.is_finished() { break; }
            press_spot(&mut game, "hint");
            for _ in 0..3000 { if game.state()["looking"] == false { break; } game.frame(0.05).unwrap(); }
            let (before, tip) = (game.state()["blobs"].clone(), game.state()["tip"].clone());
            if tip["from"].is_null() { panic!("seed {seed} can be won: {tip}"); }
            press_cell(&mut game, number(&tip["from"][0]), number(&tip["from"][1]));
            press_cell(&mut game, number(&tip["to"][0]), number(&tip["to"][1]));
            assert_ne!(game.state()["blobs"], before, "seed {seed}: {tip}");
            shown += 1;
        }
        assert!(game.has_won(), "seed {seed}");
    }
    assert!(shown > 50);
}

/// Picture Grid's lines that tell less leave one way to fill the board, which is found a line at a time, as its hints do.
#[test]
fn hints_finish_every_twist_in_picture_grid() {
    for level in 3..6 {
        for seed in 1..7 {
            let mut game = open("picture-grid", level, seed).unwrap();
            let state = game.state();
            let many = |what: &str| state[what].as_array().unwrap().iter().map(|way| way.as_array().unwrap().len()).sum::<usize>();
            assert!((many("secret") > 0, many("sums") > 0) == [(true, false), (false, true), (true, true)][level - 3], "level {level}, seed {seed}");
            for _ in 0..300 {
                if game.is_finished() { break; }
                press_spot(&mut game, "hint");
                let tip = game.state()["tip"].clone();
                // (A line that says nothing gives nothing away)
                let ways = &state["secret"][if tip["is_row"] == true { 0 } else { 1 }];
                assert!(tip["cells"].as_array().unwrap().len() == 1 || !ways.as_array().unwrap().contains(&tip["i"]), "level {level}, seed {seed}: {tip}");
                for at in tip["cells"].as_array().unwrap() { press_cell(&mut game, number(&at[0]), number(&at[1])); }
            }
            assert!(game.has_won(), "level {level}, seed {seed}");
        }
    }
}

#[test]
fn a_drag_in_picture_grid_keeps_to_its_line() {
    let mut game = open("picture-grid", 2, 3).unwrap();
    common::drag(&mut game, &[(4, 1), (4, 2), (5, 3), (5, 4), (3, 6)]);
    let cells = game.state()["cells"].clone();
    for row in 0..10 { for col in 0..10 { assert_eq!(cells[row][col] == 1, row == 4 && (1..7).contains(&col), "{row}, {col}"); } }
    game.undo().unwrap();
    assert_eq!(game.state()["drag"], json!(null));
    assert_eq!(game.state()["cells"][4][3], 0, "the whole drag is one step");
}

#[test]
fn letter_trails_twists_tell_nothing_too_early() {
    for level in 3..6 {
        for seed in 1..5 {
            let mut game = open("letter-trail", level, seed).unwrap();
            let state = game.state();
            let (words, hush) = (state["words"].as_array().unwrap().clone(), game.data().levels[level].get("hush").and_then(serde_json::Value::as_u64).unwrap_or(0) as usize);
            assert_eq!(level != 4, !state["asleep"].as_array().unwrap().is_empty());
            for (found, word) in words.iter().enumerate() {
                let says = game.status().unwrap().status;
                assert_eq!(says.contains(state["theme"].as_str().unwrap()), found >= hush, "{found}: {says}");
                let cells: Vec<_> = word["cells"].as_array().unwrap().iter().map(common::cell).collect();
                common::drag(&mut game, &cells);
            }
            assert!(game.has_won(), "level {level}, seed {seed}");
        }
    }
}

/// One tap on a letter and one on what it becomes make a step, a wrong one leaves the letter chosen, and a whole word still works.
#[test]
fn a_word_ladders_letter_can_be_tapped_and_changed() {
    let mut game = open("word-ladder", 0, 3).unwrap();
    let way: Vec<String> = game.puzzle()["solution"].as_array().unwrap().iter().map(|w| w.as_str().unwrap().to_uppercase()).collect();
    let changed = |n: usize| way[n].chars().zip(way[n + 1].chars()).position(|(a, b)| a != b).unwrap();
    let at = changed(0);
    press_spot(&mut game, &format!("slot{at}"));
    // (The letter that's there already isn't a step)
    game.key(&way[0][at..=at].to_lowercase()).unwrap();
    assert_eq!((game.state()["steps"].as_array().unwrap().len(), &game.state()["slot"]), (1, &json!(at)));
    game.key(&way[1][at..=at].to_lowercase()).unwrap();
    assert_eq!((&game.state()["steps"][1], &game.state()["slot"]), (&json!(way[1]), &json!(-1)));
    for letter in way[2].to_lowercase().chars() { game.key(&letter.to_string()).unwrap(); }
    assert_eq!(game.state()["steps"][2], way[2]);
}

/// A word that's all right turns green on the first levels, and stops when a letter of it is taken back. The hardest tells nothing.
#[test]
fn codebreaker_shows_a_whole_word_thats_right() {
    for level in [0, 2] {
        let mut game = open("codebreaker", level, 5).unwrap();
        let answer = game.puzzle()["solution"].clone();
        let mut guess = answer.clone();
        let places = game.state()["places"].as_array().unwrap().clone();
        // (Everything but the letter it's on, which comes last)
        let last = game.state()["at"].as_str().unwrap().to_string();
        guess.as_object_mut().unwrap().remove(&last);
        game.act(&json!(["set", { "guess": guess }])).unwrap();
        let word = places.iter().find(|p| p["code"] == last).unwrap()["word"].clone();
        let of_word: Vec<usize> = (0..places.len()).filter(|i| places[*i]["word"] == word && answer[places[*i]["code"].as_str().unwrap()].is_string()).collect();
        let shown = |game: &fabric_engine_web::Player| of_word.iter().all(|i| game.state()["right"].as_array().unwrap().contains(&json!(i)));
        // A wrong letter first, and it says nothing about words with it
        let wrong = if answer[&last] == "Q" { "z" } else { "q" };
        game.key(wrong).unwrap();
        assert!(!shown(&game));
        game.act(&json!(["set", { "guess": guess, "at": last }])).unwrap();
        game.key(&answer[&last].as_str().unwrap().to_lowercase()).unwrap();
        assert_eq!(shown(&game), level == 0, "level {level}");
        assert!(game.is_finished());
    }
}

/// Where a trail or a hop can't go yet, the game says why, and nothing changes.
#[test]
fn a_move_that_cant_be_made_says_why() {
    let mut game = open("slime-trail", 1, 2).unwrap();
    let last = game.puzzle()["stops"].as_array().unwrap().last().unwrap().clone();
    let way = game.puzzle()["solution"].as_array().unwrap().clone();
    // Beside the last stop, with only the first part of the way behind it
    let n = way.len();
    game.act(&json!(["set", { "trail": [way[n - 2]] }])).unwrap();
    press_cell(&mut game, number(&last[0]), number(&last[1]));
    assert_eq!(game.state()["trail"].as_array().unwrap().len(), 1);
    assert!(!game.state()["says"].as_str().unwrap().is_empty());

    let mut game = open("sinking-stones", 0, 2).unwrap();
    let mut heights = game.state()["heights"].clone();
    let (row, col) = (number(&game.state()["row"]), number(&game.state()["col"]));
    let (r, c) = if row > 0 { (row - 1, col) } else { (row + 1, col) };
    heights[row][col] = json!(1);
    heights[r][c] = json!(3);
    game.act(&json!(["set", { "heights": heights }])).unwrap();
    press_spot(&mut game, &format!("{r},{c}"));
    assert_eq!((game.state()["hops"].clone(), number(&game.state()["row"])), (json!(0), row));
    assert!(game.state()["says"].as_str().unwrap().contains("2 steps"));
}

/// Where a dragged card is shown to land is where it goes, and nothing is shown where it can't.
#[test]
fn a_dragged_card_shows_where_it_would_land() {
    for (id, level) in [("klondike", 0), ("freecell", 0), ("spider", 0)] {
        let (mut fits, mut not) = (0, 0);
        for seed in 1..3 {
            let mut game = open(id, level, seed).unwrap();
            let saved = game.save();
            let spots: Vec<(String, (f32, f32), bool)> = game.spots().iter().map(|s| (s.id.to_string(), s.middle(), s.drag)).collect();
            for (from, start, _) in spots.iter().filter(|s| s.2) {
                for (over, end, _) in spots.iter().filter(|s| s.0 != *from) {
                    game.pointer(PointerPhase::Down, start.0, start.1).unwrap();
                    // (Held over its own place first, where nothing's shown)
                    game.pointer(PointerPhase::Move, start.0, start.1 + 0.03).unwrap();
                    let drawn = game.items(false).unwrap().len();
                    game.pointer(PointerPhase::Move, end.0, end.1).unwrap();
                    let shown = game.items(false).unwrap().len() > drawn;
                    let before = game.state().clone();
                    game.pointer(PointerPhase::Up, end.0, end.1).unwrap();
                    let went = game.state() != before;
                    assert_eq!(shown, went, "{id} {seed}: {from} over {over}");
                    if went { fits += 1; game.restore(&saved).unwrap(); } else { not += 1; }
                }
            }
        }
        assert!(fits > 0 && not > 0, "{id}: {fits} fit, {not} don't");
    }
}
