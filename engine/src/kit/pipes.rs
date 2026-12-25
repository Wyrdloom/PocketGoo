use crate::Random;
use serde_json::{Value, json};

/// What sets a board apart from a plain one.
#[derive(Clone, Copy, Default)]
pub struct Twist {
    /// A pipe that leaves one side of the board comes in at the other.
    pub around: bool,
    /// Two tanks, whose goo must not meet.
    pub two: bool,
    /// How many pipes are right from the start, and can't be turned.
    pub stuck: usize,
}

/// The cells beside a cell, and the side it's on.
fn near(rows: usize, cols: usize, r: usize, c: usize, around: bool) -> Vec<(usize, usize, u8)> {
    let mut all = Vec::with_capacity(4);
    if r > 0 || around { all.push(((r + rows - 1) % rows, c, 1)); }
    if c + 1 < cols || around { all.push((r, (c + 1) % cols, 2)); }
    if r + 1 < rows || around { all.push(((r + 1) % rows, c, 4)); }
    if c > 0 || around { all.push((r, (c + cols - 1) % cols, 8)); }
    all
}
fn across(side: u8) -> u8 { if side < 4 { side << 2 } else { side >> 2 } }

/// A tree of pipes over the whole board, or one from each of two tanks, then every piece turned. Each cell's openings are bits:
/// up 1, right 2, down 4, left 8.
pub fn make(rows: usize, cols: usize, twist: Twist, random: &mut Random) -> Value {
    let tanks = if twist.two { vec![(rows / 4, cols / 4), (rows - 1 - rows / 4, cols - 1 - cols / 4)] } else { vec![(rows / 2, cols / 2)] };
    let mut grown = grow(rows, cols, &tanks, twist.around, random);
    // (Neither tank has only a corner of the board)
    for _ in 0..200 {
        let second = grown.1.iter().flatten().filter(|o| **o == 1).count();
        if !twist.two || (second * 3 > rows * cols && second * 3 < rows * cols * 2) { break; }
        grown = grow(rows, cols, &tanks, twist.around, random);
    }
    let (solution, owners) = grown;
    let mut pipes = solution.clone();
    for pipe in pipes.iter_mut().flatten() {
        for _ in 0..random.below(4) {
            *pipe = (*pipe << 1 | *pipe >> 3) & 15;
        }
    }
    let mut stuck: Vec<(usize, usize)> = Vec::new();
    for _ in 0..twist.stuck * 20 {
        if stuck.len() == twist.stuck { break; }
        let at = (random.below(rows), random.below(cols));
        if stuck.contains(&at) || tanks.contains(&at) || solution[at.0][at.1] == 15 { continue; }
        pipes[at.0][at.1] = solution[at.0][at.1];
        stuck.push(at);
    }
    let source = tanks[0];
    let mut made = json!({ "rows": rows, "cols": cols, "pipes": pipes, "solution": solution, "source": { "row": source.0, "col": source.1 } });
    if twist.two { made["other"] = json!({ "row": tanks[1].0, "col": tanks[1].1 }); made["owners"] = json!(owners); }
    if twist.stuck > 0 { made["stuck"] = json!(stuck); }
    made
}

fn grow(rows: usize, cols: usize, tanks: &[(usize, usize)], around: bool, random: &mut Random) -> (Vec<Vec<u8>>, Vec<Vec<u8>>) {
    let mut pipes = vec![vec![0u8; cols]; rows];
    let mut owners = vec![vec![0u8; cols]; rows];
    let mut trees: Vec<Vec<(usize, usize)>> = tanks.iter().map(|at| vec![*at]).collect();
    for (i, at) in tanks.iter().enumerate() { owners[at.0][at.1] = i as u8; }
    let mut turn = 0;
    while trees.iter().any(|ends| !ends.is_empty()) {
        // (They take turns)
        turn = (turn + 1) % trees.len();
        let ends = &mut trees[turn];
        if ends.is_empty() { continue; }
        // (Mostly carrying on from the newest cell gives long, winding pipes)
        let pick = if random.below(4) == 0 { random.below(ends.len()) } else { ends.len() - 1 };
        let (r, c) = ends[pick];
        let open: Vec<_> = near(rows, cols, r, c, around).into_iter().filter(|&(y, x, _)| pipes[y][x] == 0 && !tanks.contains(&(y, x))).collect();
        if open.is_empty() || pipes[r][c].count_ones() == 3 {
            ends.remove(pick);
            continue;
        }
        let (y, x, side) = open[random.below(open.len())];
        pipes[r][c] |= side;
        pipes[y][x] |= across(side);
        owners[y][x] = turn as u8;
        ends.push((y, x));
    }
    // (A pipe with three openings turns down a fourth, which can leave a cell with no way in. Join it to any neighbor.)
    for r in 0..rows {
        for c in 0..cols {
            if pipes[r][c] == 0 {
                let beside: Vec<_> = near(rows, cols, r, c, around).into_iter().filter(|&(y, x, _)| pipes[y][x] != 0).collect();
                if let Some(&(y, x, side)) = random.pick(&beside) {
                    pipes[r][c] |= side;
                    pipes[y][x] |= across(side);
                    // (A tank keeps its own)
                    if !tanks.contains(&(r, c)) { owners[r][c] = owners[y][x]; }
                }
            }
        }
    }
    (pipes, owners)
}
