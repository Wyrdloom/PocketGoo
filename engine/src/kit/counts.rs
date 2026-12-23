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

/// Reads a drawing's `rows`, where `#` is a filled cell, and counts it.
pub fn make(drawing: &Value) -> Result<Value, String> {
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
    Ok(json!({ "rows": picture.len(), "cols": cols, "name": name, "color": drawing["color"], "row_counts": row_counts, "col_counts": col_counts, "solution": picture }))
}

/// Whether taking one row or column at a time is enough to fill in every cell.
pub fn is_unique(row_counts: &[Vec<usize>], col_counts: &[Vec<usize>]) -> bool {
    let mut board = vec![vec![None; col_counts.len()]; row_counts.len()];
    loop {
        let before = board.clone();
        for (row, counts) in board.iter_mut().zip(row_counts) {
            *row = settle(row, counts);
        }
        for (c, counts) in col_counts.iter().enumerate() {
            let col: Vec<_> = board.iter().map(|row| row[c]).collect();
            for (row, cell) in board.iter_mut().zip(settle(&col, counts)) {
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
fn settle(line: &[Option<bool>], counts: &[usize]) -> Vec<Option<bool>> {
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
