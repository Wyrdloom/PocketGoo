use crate::random::Random;
use serde_json::{Value, json};

fn runs(cells: impl Iterator<Item = bool>) -> Vec<usize> {
    let mut out = Vec::new();
    let mut run = 0;
    for cell in cells.chain([false]) {
        if cell {
            run += 1;
        } else if run > 0 {
            out.push(std::mem::take(&mut run));
        }
    }
    out
}

/// What a line's clue tells: its runs, only how many cells are filled, or nothing.
#[derive(Clone, Copy, PartialEq)]
enum Tells {
    Runs,
    Sum,
    Nothing,
}

/// Reads a drawing's `rows`, where `#` is a filled cell, and counts it. `secret` of the lines tell nothing, and `sums` only how
/// many of their cells are filled, or fewer when the drawing couldn't be worked out from what's left.
pub fn make(drawing: &Value, secret: usize, sums: usize, random: &mut Random) -> Result<Value, String> {
    let name = drawing["name"].as_str().unwrap_or("this drawing");
    let picture: Vec<Vec<bool>> = drawing["rows"].as_array().ok_or("A drawing needs rows")?.iter().filter_map(Value::as_str).map(|row| row.chars().map(|c| c == '#').collect()).collect();
    let cols = picture.first().map_or(0, Vec::len);
    if cols == 0 || picture.iter().any(|row| row.len() != cols) {
        return Err(format!("The rows of {name} aren't all the same length"));
    }
    let row_counts: Vec<_> = picture.iter().map(|row| runs(row.iter().copied())).collect();
    let col_counts: Vec<_> = (0..cols).map(|c| runs(picture.iter().map(|row| row[c]))).collect();
    if !is_unique(&row_counts, &col_counts) {
        return Err(format!("{name} can't be worked out from its counts alone"));
    }
    let mut tells = [vec![Tells::Runs; picture.len()], vec![Tells::Runs; cols]];
    let mut lines: Vec<_> = (0..2).flat_map(|way| (0..tells[way].len()).map(move |i| (way, i))).collect();
    if secret + sums > 0 {
        random.shuffle(&mut lines);
    }
    for (what, mut wanted) in [(Tells::Nothing, secret), (Tells::Sum, sums)] {
        for &(way, i) in &lines {
            // (An empty line is no riddle)
            let counts = if way == 0 { &row_counts[i] } else { &col_counts[i] };
            if wanted == 0 || tells[way][i] != Tells::Runs || counts.is_empty() {
                continue;
            }
            tells[way][i] = what;
            if can_be_solved(&row_counts, &col_counts, &tells) { wanted -= 1 } else { tells[way][i] = Tells::Runs }
        }
    }
    let of = |what: Tells| tells.each_ref().map(|all| (0..all.len()).filter(|&i| all[i] == what).collect::<Vec<_>>());
    Ok(json!({ "secret": of(Tells::Nothing), "sums": of(Tells::Sum), "rows": picture.len(), "cols": cols, "name": name, "color": drawing["color"], "row_counts": row_counts, "col_counts": col_counts, "solution": picture }))
}

/// Whether taking one row or column at a time is enough to fill in every cell.
pub fn is_unique(row_counts: &[Vec<usize>], col_counts: &[Vec<usize>]) -> bool {
    can_be_solved(row_counts, col_counts, &[vec![Tells::Runs; row_counts.len()], vec![Tells::Runs; col_counts.len()]])
}

/// The same when some of the lines tell less.
fn can_be_solved(row_counts: &[Vec<usize>], col_counts: &[Vec<usize>], tells: &[Vec<Tells>; 2]) -> bool {
    let mut board = vec![vec![None; col_counts.len()]; row_counts.len()];
    loop {
        let before = board.clone();
        for (r, (row, counts)) in board.iter_mut().zip(row_counts).enumerate() {
            *row = settle(row, counts, tells[0][r]);
        }
        for (c, counts) in col_counts.iter().enumerate() {
            let col: Vec<_> = board.iter().map(|row| row[c]).collect();
            for (row, cell) in board.iter_mut().zip(settle(&col, counts, tells[1][c])) {
                row[c] = cell;
            }
        }
        if board.iter().flatten().all(Option::is_some) {
            return true;
        }
        if board == before {
            return false;
        }
    }
}

/// What every way of placing the runs in one line agrees on.
fn settle(line: &[Option<bool>], counts: &[usize], tells: Tells) -> Vec<Option<bool>> {
    if tells != Tells::Runs {
        let (filled, open) = (line.iter().filter(|c| **c == Some(true)).count(), line.iter().filter(|c| c.is_none()).count());
        let all: usize = counts.iter().sum();
        let rest = if tells == Tells::Nothing { None } else if filled == all { Some(false) } else if filled + open == all { Some(true) } else { None };
        return line.iter().map(|c| c.or(rest)).collect();
    }
    fn place(line: &[Option<bool>], counts: &[usize], at: usize, cells: &mut Vec<bool>, can: &mut [[bool; 2]]) {
        let Some((&run, rest)) = counts.split_first() else {
            if line[at..].iter().all(|c| *c != Some(true)) {
                for (i, can) in can.iter_mut().enumerate() {
                    can[usize::from(cells.get(i) == Some(&true))] = true;
                }
            }
            return;
        };
        let need = rest.iter().map(|r| r + 1).sum::<usize>() + run;
        for start in at..=line.len().saturating_sub(need) {
            if start + run > line.len() || line[at..start].contains(&Some(true)) {
                break;
            }
            let end = start + run;
            if line[start..end].contains(&Some(false)) || line.get(end) == Some(&Some(true)) {
                continue;
            }
            let kept = cells.len();
            cells.resize(start, false);
            cells.resize(end, true);
            if end < line.len() {
                cells.push(false);
            }
            place(line, rest, (end + 1).min(line.len()), cells, can);
            cells.truncate(kept);
        }
    }
    let mut can = vec![[false; 2]; line.len()];
    place(line, counts, 0, &mut Vec::new(), &mut can);
    can.iter().zip(line).map(|(can, was)| match can {
        [true, false] => Some(false),
        [false, true] => Some(true),
        _ => *was,
    }).collect()
}
