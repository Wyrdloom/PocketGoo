use crate::Random;
use serde_json::{Value, json};

/// Top row, left column, height, and width.
type Block = (usize, usize, usize, usize);
/// A cell, and how many cells its rectangle covers, or 0 when that isn't told.
type Clue = (usize, usize, usize);

/// Splits a board into rectangles with one way to do it from their clues. `shy` of the clues don't tell their size, and
/// `stones` cells belong to no rectangle.
pub fn make(rows: usize, cols: usize, most: usize, shy: usize, stones: usize, random: &mut Random) -> Result<Value, String> {
    for _ in 0..3000 {
        let mut full = vec![vec![false; cols]; rows];
        let mut dry = Vec::new();
        while dry.len() < stones {
            let (r, c) = (random.below(rows), random.below(cols));
            if !full[r][c] { full[r][c] = true; dry.push((r, c)); }
        }
        let Some(blocks) = split(full.clone(), most, random) else { continue };
        let mut clues: Vec<Clue> = blocks.iter().map(|&(r, c, h, w)| (r + random.below(h), c + random.below(w), h * w)).collect();
        if solutions(&full, &clues, 2).len() == 1 {
            if !hide(&full, &mut clues, shy, random) { continue; }
            let clues: Vec<_> = clues.iter().map(|&(row, col, size)| json!({ "row": row, "col": col, "size": size })).collect();
            let solution: Vec<_> = blocks.iter().map(|&(row, col, h, w)| json!({ "row": row, "col": col, "h": h, "w": w })).collect();
            let mut made = json!({ "rows": rows, "cols": cols, "clues": clues, "solution": solution });
            if stones > 0 { made["stones"] = json!(dry); }
            return Ok(made);
        }
    }
    Err(String::from("No puzzle was found for this seed. Try a smaller board"))
}

/// Hides sizes for as long as there's still one way to do it. False when there aren't enough that can be.
fn hide(full: &[Vec<bool>], clues: &mut [Clue], many: usize, random: &mut Random) -> bool {
    if many == 0 { return true; }
    let mut order: Vec<usize> = (0..clues.len()).filter(|&i| clues[i].2 > 1).collect();
    let mut hidden = 0;
    while hidden < many && !order.is_empty() {
        let i = order.swap_remove(random.below(order.len()));
        let size = std::mem::take(&mut clues[i].2);
        if solutions(full, clues, 2).len() == 1 { hidden += 1; } else { clues[i].2 = size; }
    }
    hidden == many
}

fn first_open(full: &[Vec<bool>]) -> Option<(usize, usize)> {
    full.iter().enumerate().find_map(|(r, line)| Some((r, line.iter().position(|&f| !f)?)))
}

/// Whether a block from an open cell meets nothing.
fn is_free(full: &[Vec<bool>], (r, c, h, w): Block) -> bool { full[r..r + h].iter().all(|line| line[c..c + w].iter().all(|f| !f)) }

fn split(mut full: Vec<Vec<bool>>, most: usize, random: &mut Random) -> Option<Vec<Block>> {
    let (rows, cols) = (full.len(), full[0].len());
    let mut blocks = Vec::new();
    let mut ones = 0;
    while let Some((r, c)) = first_open(&full) {
        let wide = (c..cols).take_while(|&x| !full[r][x]).count();
        let mut fits: Vec<(usize, usize)> = (1..=rows - r).flat_map(|h| (1..=wide).map(move |w| (h, w))).filter(|&(h, w)| (2..=most).contains(&(h * w)) && is_free(&full, (r, c, h, w))).collect();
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

/// The ways to split what isn't full yet, `most` of them at most.
pub fn solutions(full: &[Vec<bool>], clues: &[Clue], most: usize) -> Vec<Vec<Block>> {
    let mut found = Vec::new();
    search(&mut full.to_vec(), clues, &mut Vec::new(), most, &mut found);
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
            if (r..r + h).any(|y| full[y][c + w - 1]) {
                break;
            }
            let mut inside = clues.iter().filter(|&&(y, x, _)| (r..r + h).contains(&y) && (c..c + w).contains(&x));
            let (Some(clue), None) = (inside.next(), inside.next()) else { continue };
            if clue.2 != 0 && clue.2 != h * w {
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
