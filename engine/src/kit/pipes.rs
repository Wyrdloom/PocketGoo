use super::beside;
use crate::Random;
use serde_json::{Value, json};

/// A tree of pipes over the whole board, then every piece turned. Each cell's openings are bits: up 1, right 2, down 4,
/// left 8.
pub fn make(rows: usize, cols: usize, random: &mut Random) -> Value {
    let source = (rows / 2, cols / 2);
    let mut pipes = vec![vec![0u8; cols]; rows];
    let mut ends = vec![source];
    while !ends.is_empty() {
        // (Mostly carrying on from the newest cell gives long, winding pipes)
        let pick = if random.below(4) == 0 { random.below(ends.len()) } else { ends.len() - 1 };
        let (r, c) = ends[pick];
        let open: Vec<_> = beside(rows, cols, r, c).filter(|&(y, x)| pipes[y][x] == 0 && (y, x) != source).collect();
        if open.is_empty() || pipes[r][c].count_ones() == 3 {
            ends.remove(pick);
            continue;
        }
        let (y, x) = open[random.below(open.len())];
        let side = if y < r { 1 } else if x > c { 2 } else if y > r { 4 } else { 8 };
        pipes[r][c] |= side;
        pipes[y][x] |= if side < 4 { side << 2 } else { side >> 2 };
        ends.push((y, x));
    }
    // (A pipe with three openings turns down a fourth, which can leave a cell with no way in. Join it to any neighbor.)
    for r in 0..rows {
        for c in 0..cols {
            if pipes[r][c] == 0 {
                let near: Vec<_> = beside(rows, cols, r, c).filter(|&(y, x)| pipes[y][x] != 0).collect();
                if let Some(&(y, x)) = random.pick(&near) {
                    let side = if y < r { 1 } else if x > c { 2 } else if y > r { 4 } else { 8 };
                    pipes[r][c] |= side;
                    pipes[y][x] |= if side < 4 { side << 2 } else { side >> 2 };
                }
            }
        }
    }
    let solution = pipes.clone();
    for pipe in pipes.iter_mut().flatten() {
        for _ in 0..random.below(4) {
            *pipe = (*pipe << 1 | *pipe >> 3) & 15;
        }
    }
    json!({ "rows": rows, "cols": cols, "pipes": pipes, "solution": solution, "source": { "row": source.0, "col": source.1 } })
}
