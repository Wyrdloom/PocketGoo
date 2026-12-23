use crate::Random;
use serde_json::{Value, json};

/// Top row, left column, height, and width.
type Block = (usize, usize, usize, usize);
/// A cell, and how many cells its rectangle covers.
type Clue = (usize, usize, usize);

/// Splits a board into rectangles with one way to do it from their clues.
pub fn make(rows: usize, cols: usize, most: usize, random: &mut Random) -> Result<Value, String> {
    for _ in 0..3000 {
        let Some(blocks) = split(rows, cols, most, random) else { continue };
        let clues: Vec<Clue> = blocks.iter().map(|&(r, c, h, w)| (r + random.below(h), c + random.below(w), h * w)).collect();
        if solutions(rows, cols, &clues, 2).len() == 1 {
            let clues: Vec<_> = clues.iter().map(|&(row, col, size)| json!({ "row": row, "col": col, "size": size })).collect();
            let solution: Vec<_> = blocks.iter().map(|&(row, col, h, w)| json!({ "row": row, "col": col, "h": h, "w": w })).collect();
            return Ok(json!({ "rows": rows, "cols": cols, "clues": clues, "solution": solution }));
        }
    }
    Err(String::from("No puzzle was found for this seed. Try a smaller board"))
}

fn first_open(full: &[Vec<bool>]) -> Option<(usize, usize)> {
    full.iter().enumerate().find_map(|(r, line)| Some((r, line.iter().position(|&f| !f)?)))
}

fn split(rows: usize, cols: usize, most: usize, random: &mut Random) -> Option<Vec<Block>> {
    let mut full = vec![vec![false; cols]; rows];
    let mut blocks = Vec::new();
    let mut ones = 0;
    while let Some((r, c)) = first_open(&full) {
        let wide = (c..cols).take_while(|&x| !full[r][x]).count();
        let mut fits: Vec<(usize, usize)> = (1..=rows - r).flat_map(|h| (1..=wide).map(move |w| (h, w))).filter(|&(h, w)| (2..=most).contains(&(h * w))).collect();
        // (Mostly larger ones, or the board fills up with pairs)
        fits.retain(|&(h, w)| h * w > 2 || random.below(3) == 0);
        let (h, w) = random.pick(&fits).copied().unwrap_or((1, 1));
        if h * w == 1 {
            ones += 1;
            if ones > 1 {
                return None;
            }
        }
        for line in &mut full[r..r + h] {
            line[c..c + w].fill(true);
        }
        blocks.push((r, c, h, w));
    }
    Some(blocks)
}

pub fn solutions(rows: usize, cols: usize, clues: &[Clue], most: usize) -> Vec<Vec<Block>> {
    let mut found = Vec::new();
    search(&mut vec![vec![false; cols]; rows], clues, &mut Vec::new(), most, &mut found);
    found
}

fn search(full: &mut Vec<Vec<bool>>, clues: &[Clue], blocks: &mut Vec<Block>, most: usize, found: &mut Vec<Vec<Block>>) {
    let (rows, cols) = (full.len(), full[0].len());
    // The first open cell has to be some rectangle's top left corner.
    let Some((r, c)) = first_open(full) else {
        found.push(blocks.clone());
        return;
    };
    for h in 1..=rows - r {
        for w in 1..=cols - c {
            if full[r][c + w - 1] {
                break;
            }
            let mut inside = clues.iter().filter(|&&(y, x, _)| (r..r + h).contains(&y) && (c..c + w).contains(&x));
            let (Some(clue), None) = (inside.next(), inside.next()) else { continue };
            if clue.2 != h * w {
                continue;
            }
            for line in &mut full[r..r + h] {
                line[c..c + w].fill(true);
            }
            blocks.push((r, c, h, w));
            search(full, clues, blocks, most, found);
            blocks.pop();
            for line in &mut full[r..r + h] {
                line[c..c + w].fill(false);
            }
            if found.len() >= most {
                return;
            }
        }
    }
}
