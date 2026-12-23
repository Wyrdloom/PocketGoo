use super::beside;
use crate::Random;
use serde_json::{Value, json};

/// Numbers where equal neighbors merge into one worth double, on the cell merged onto, down to a single one. It's made
/// backward, by splitting one number into halves until there are enough.
pub fn make(rows: usize, cols: usize, blobs: usize, base: usize, random: &mut Random) -> Result<Value, String> {
    let mut nearest: Option<(usize, Vec<Vec<u64>>, Vec<[usize; 4]>)> = None;
    for _ in 0..500 {
        let mut board = vec![vec![0u64; cols]; rows];
        // Enough doublings for the blobs to have room to differ.
        let top = (usize::BITS - (blobs - 1).leading_zeros()) as u64 + 1;
        board[random.below(rows)][random.below(cols)] = 1 << top;
        let mut steps = Vec::new();
        for _ in 1..blobs {
            let mut splits = Vec::new();
            for r in 0..rows {
                for c in 0..cols {
                    if board[r][c] > 1 {
                        splits.extend(beside(rows, cols, r, c).filter(|&(y, x)| board[y][x] == 0).map(|to| ((r, c), to)));
                    }
                }
            }
            let Some(&((r, c), (y, x))) = random.pick(&splits) else { break };
            board[r][c] /= 2;
            board[y][x] = board[r][c];
            steps.push([y, x, r, c]);
        }
        steps.reverse();
        let short = blobs - 1 - steps.len();
        if nearest.as_ref().is_none_or(|(least, _, _)| short < *least) {
            nearest = Some((short, board, steps));
        }
        if short == 0 {
            break;
        }
    }
    let (_, mut board, steps) = nearest.ok_or("No puzzle was found for this seed")?;
    // The smallest number there is becomes the base.
    let least = board.iter().flatten().copied().filter(|&v| v > 0).min().unwrap_or(1);
    for value in board.iter_mut().flatten() {
        *value = *value / least * base as u64;
    }
    Ok(json!({ "rows": rows, "cols": cols, "blobs": board, "solution": steps }))
}
