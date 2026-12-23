use super::beside;
use crate::Random;
use serde_json::{Value, json};

/// How many boards are made, to keep the one that's hardest to clear by luck.
const TRIES: usize = 60;
const PLAYS: usize = 120;

/// Stones of different heights, cell by cell from the top left. 0 is water.
#[derive(Clone)]
struct Board {
    rows: usize,
    cols: usize,
    heights: Vec<usize>,
}

impl Board {
    fn beside(&self, at: usize) -> impl Iterator<Item = usize> + use<> {
        let cols = self.cols;
        beside(self.rows, cols, at / cols, at % cols).map(move |(r, c)| r * cols + c)
    }

    /// Every stone that can be hopped to: at most one step up, or any way down.
    fn hops(&self, at: usize) -> Vec<usize> {
        self.beside(at).filter(|&to| (1..=self.heights[at] + 1).contains(&self.heights[to])).collect()
    }

    /// Hops about until it's stuck. True when only the last stone is left, one step high.
    fn clears_by_luck(&self, start: usize, random: &mut Random) -> bool {
        let (mut board, mut at) = (self.clone(), start);
        while let Some(&to) = random.pick(&board.hops(at)) {
            board.heights[at] -= 1;
            at = to;
        }
        board.heights.iter().sum::<usize>() == 1
    }
}

/// A way across stones that each sink a step when they're left, ending on the last one. It's made backwards: each hop
/// back lifts the stone it lands on.
pub fn make(rows: usize, cols: usize, hops: usize, high: usize, random: &mut Random) -> Result<Value, String> {
    let mut best: Option<(usize, Board, Vec<usize>)> = None;
    for _ in 0..TRIES {
        let Some((board, path)) = walk(rows, cols, hops, high, random) else { continue };
        let luck = (0..PLAYS).filter(|_| board.clears_by_luck(path[0], random)).count();
        if best.as_ref().is_none_or(|(least, ..)| luck < *least) {
            best = Some((luck, board, path));
        }
    }
    let (_, board, path) = best.ok_or("These hops don't fit on a board this size")?;
    let at = |i: usize| json!([i / cols, i % cols]);
    let heights: Vec<_> = board.heights.chunks(cols).collect();
    Ok(json!({ "rows": rows, "cols": cols, "heights": heights, "start": at(path[0]), "solution": path.iter().map(|&i| at(i)).collect::<Vec<_>>() }))
}

fn walk(rows: usize, cols: usize, hops: usize, high: usize, random: &mut Random) -> Option<(Board, Vec<usize>)> {
    let mut board = Board { rows, cols, heights: vec![0; rows * cols] };
    let mut at = random.below(rows * cols);
    board.heights[at] = 1;
    let mut path = vec![at];
    for _ in 0..hops {
        let back = path.len().checked_sub(2).map(|i| path[i]);
        let ways: Vec<usize> = board.beside(at).filter(|&from| board.heights[from] < high && board.heights[at] <= board.heights[from] + 2).collect();
        // Straight back and forth is dull, so it's only for when there's no other way.
        let fresh: Vec<usize> = ways.iter().copied().filter(|&from| Some(from) != back).collect();
        at = *random.pick(if fresh.is_empty() { &ways } else { &fresh })?;
        board.heights[at] += 1;
        path.push(at);
    }
    path.reverse();
    Some((board, path))
}
