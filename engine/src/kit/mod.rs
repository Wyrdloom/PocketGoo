//! Puzzle makers and board rules every game can use, since these take more work than a script is allowed.

mod areas;
pub mod boards;
pub mod chess;
mod counts;
mod jars;
mod merge;
mod mines;
pub mod parking;
mod path;
mod pipes;
mod rectangles;
mod stones;
mod sudoku;
pub mod sums;
mod words;

use crate::Random;
use serde_json::{Value, json};
use std::collections::HashSet;

pub use areas::solutions as area_solutions;
pub use counts::is_unique as counts_are_unique;
pub use mines::can_clear;
pub use path::solutions as path_solutions;
pub use rectangles::solutions as rectangle_solutions;
pub use sudoku::solutions as sudoku_solutions;

/// Every puzzle maker, and what it makes, for Fabric Creator Web to list.
pub const MAKERS: [(&str, &str); 16] = [
    ("areas", "A square board in colored areas, with one place in each row, column, and area. Level: rows (5 to 10)."),
    ("sudoku", "A Sudoku with one solution. Level: rows (9 or 6), clues (how many digits are given), hard (true to need more than singles)."),
    ("sums", "Numbers from 1 to 9 whose rows and columns each add up to a sum that's given, with none twice in a line and one answer without guessing. Level: rows and cols (3 to 6), hard (true for steps that take two lines at once), tries (more leave fewer numbers given)."),
    ("mines", "A field that can be cleared without guessing. Level: rows, cols, mines."),
    ("rectangles", "A board to split into rectangles, each with its size given. Level: rows, cols, most (the largest rectangle), shy (how many sizes to hide, up to 6), stones (how many cells stay empty, up to 10)."),
    ("path", "One path through every cell, with stops and walls. Level: rows, cols, stops."),
    ("stones", "Stones of different heights that sink a step when they're left, with a way over all of them. Level: rows, cols, hops, high (the most steps a stone has)."),
    ("parking", "A full parking lot, where cars slide back and forth until the first can drive out to the right. Level: rows (5 to 7), cars (4 to 14), moves (the fewest slides it takes)."),
    ("counts", "Row and column counts for a picture from content's `drawings`. Level: group (to pick from drawings with that group), secret (how many lines say nothing, up to 10), sums (how many say only how many of their cells are filled, up to 16)."),
    ("pipes", "Pipes that all connect, each turned at random. Level: rows, cols, around (true for pipes that leave one side and come in at the other), two (true for two tanks that mustn't meet), stuck (how many are right already and can't turn, up to 12)."),
    ("merge", "Numbers that merge down to one. Level: rows, cols, blobs, base."),
    ("jars", "Jars of mixed colors that can be sorted by pouring. Level: colors (3 to 12), empty (spare jars)."),
    ("trail", "A board filled by a theme's words from content's `themes`. Level: rows, cols, asleep (how many letters aren't told, up to 12)."),
    ("ladder", "Two words from content's `words`, and the fewest steps between them. Level: steps."),
    ("letters", "Letters from one of content's `words`, and every word they make. Level: least, most (how many words)."),
    ("cipher", "One of content's `quotes`, with every letter swapped for another. Level: given (letters shown at the start)."),
];

/// A puzzle by its maker's name. The same maker, level, content, and seed always give the same puzzle.
pub fn make(maker: &str, level: &Value, content: &Value, words: &str, seed: u64) -> Result<Value, String> {
    let number = |name: &str, or: usize, low: usize, high: usize| {
        level.get(name).and_then(Value::as_u64).map_or(or, |v| v as usize).clamp(low, high)
    };
    let on = |name: &str| level.get(name).and_then(Value::as_bool) == Some(true);
    let mut random = Random::new(seed);
    let list = |name: &str| {
        content.get(name).and_then(Value::as_array).filter(|l| !l.is_empty()).ok_or_else(|| format!("This puzzle maker needs {name} in the game's content"))
    };
    let texts = |name: &str| -> Result<Vec<String>, String> {
        Ok(list(name)?.iter().filter_map(Value::as_str).map(str::to_lowercase).collect())
    };
    match maker {
        "areas" => {
            let areas = areas::Areas::make(number("rows", 7, 5, 10), &mut random)?;
            Ok(json!({ "rows": areas.size, "cols": areas.size, "areas": areas.areas, "solution": areas.solution }))
        }
        "sudoku" => {
            let size = if number("rows", 9, 1, 9) == 6 { 6 } else { 9 };
            let hard = level.get("hard").and_then(Value::as_bool) == Some(true);
            let (givens, solution) = sudoku::make(size, number("clues", 32, 8, 80), hard, &mut random);
            Ok(json!({ "rows": size, "cols": size, "givens": givens, "solution": solution }))
        }
        "sums" => {
            let hard = level.get("hard").and_then(Value::as_bool) == Some(true);
            sums::make(number("rows", 4, 3, 6), number("cols", 4, 3, 6), number("tries", 4, 1, 12), if hard { sums::Why::Fit } else { sums::Why::Only }, &mut random)
        }
        "mines" => {
            let (rows, cols) = (number("rows", 9, 4, 30), number("cols", 9, 4, 30));
            let (mines, start) = mines::make(rows, cols, number("mines", 10, 1, rows * cols / 4), &mut random)?;
            Ok(json!({ "rows": rows, "cols": cols, "mines": mines, "start": { "row": start.0, "col": start.1 } }))
        }
        "rectangles" => {
            let (rows, cols) = (number("rows", 6, 3, 12), number("cols", 6, 3, 12));
            rectangles::make(rows, cols, number("most", 8, 3, 12), number("shy", 0, 0, 6), number("stones", 0, 0, 10), &mut random)
        }
        "path" => {
            let (rows, cols) = (number("rows", 6, 3, 8), number("cols", 6, 3, 8));
            path::make(rows, cols, number("stops", 8, 2, 20), &mut random)
        }
        "stones" => {
            let (rows, cols) = (number("rows", 5, 2, 8), number("cols", 5, 2, 8));
            let high = number("high", 3, 1, 5);
            stones::make(rows, cols, number("hops", 20, 3, rows * cols * high / 2), high, &mut random)
        }
        "parking" => parking::make(number("rows", 6, 5, 7), number("cars", 9, 2, 14), number("moves", 8, 1, 30), &mut random),
        "counts" => {
            let group = level.get("group").and_then(Value::as_str).unwrap_or_default();
            let all: Vec<_> = list("drawings")?.iter().filter(|d| group.is_empty() || d["group"].as_str() == Some(group)).collect();
            let drawing = random.pick(&all).ok_or("There is no drawing in this level's group")?;
            counts::make(drawing, number("secret", 0, 0, 10), number("sums", 0, 0, 16), &mut random)
        }
        "pipes" => {
            let (rows, cols) = (number("rows", 6, 2, 14), number("cols", 6, 2, 14));
            Ok(pipes::make(rows, cols, pipes::Twist { around: on("around"), two: on("two"), stuck: number("stuck", 0, 0, 12) }, &mut random))
        }
        "merge" => {
            let (rows, cols) = (number("rows", 4, 2, 8), number("cols", 4, 2, 8));
            merge::make(rows, cols, number("blobs", 10, 3, rows * cols), number("base", 1, 1, 9), &mut random)
        }
        "jars" => jars::make(number("colors", 6, 3, 12), number("empty", 2, 1, 4), &mut random),
        "trail" => {
            let theme = random.pick(list("themes")?).cloned().unwrap_or_default();
            words::trail(number("rows", 6, 3, 9), number("cols", 6, 3, 9), &theme, number("asleep", 0, 0, 12), &mut random)
        }
        "ladder" => words::ladder(&texts("words")?, number("steps", 4, 2, 8), &mut random),
        "letters" => {
            let known: HashSet<&str> = words.lines().map(str::trim).filter(|w| w.len() > 2).collect();
            words::letters(&texts("words")?, &known, number("least", 15, 3, 200), number("most", 60, 5, 400), &mut random)
        }
        "cipher" => words::cipher(list("quotes")?, number("given", 2, 0, 12), &mut random),
        _ => Err(format!("There is no puzzle maker named {maker}")),
    }
}

/// The cells beside a cell, not counting corners.
fn beside(rows: usize, cols: usize, row: usize, col: usize) -> impl Iterator<Item = (usize, usize)> {
    [(row.wrapping_sub(1), col), (row, col + 1), (row + 1, col), (row, col.wrapping_sub(1))]
        .into_iter()
        .filter(move |&(r, c)| r < rows && c < cols)
}

/// The cells around a cell, corners too.
fn around(rows: usize, cols: usize, row: usize, col: usize) -> impl Iterator<Item = (usize, usize)> {
    (row.saturating_sub(1)..=(row + 1).min(rows - 1))
        .flat_map(move |r| (col.saturating_sub(1)..=(col + 1).min(cols - 1)).map(move |c| (r, c)))
        .filter(move |&at| at != (row, col))
}
