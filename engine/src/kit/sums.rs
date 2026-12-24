//! Numbers from 1 to 9 on a board whose rows and columns each add up to something. No number is twice in a row or a column,
//! and there are only so many of each. `next` finds the easiest step that follows from what's there, which is how a board is
//! known to have one answer without guessing, and what a hint says.

use crate::{
    Random,
    script::{Made, from_json},
};
use rhai::{Dynamic, Engine, INT, Map};
use serde_json::{Value, json};

const MOST: usize = 9;
const ALL: u16 = 0b11_1111_1110;

/// How a number is known, the easiest first.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Why {
    /// It's the last empty square of its line.
    Last,
    /// Only one number can go there, for the sum of its line and for what's in the lines already.
    Line,
    /// Its row leaves some numbers and its column leaves some, and one is in both.
    Both,
    /// There's no other square left for a number that has to go somewhere.
    Only,
    /// Its line only adds up one way, once what the lines across it leave is known.
    Fit,
}

#[derive(Clone, Copy, Debug)]
pub struct Step {
    pub row: usize,
    pub col: usize,
    pub number: u8,
    pub why: Why,
    /// Whether the line it's about is a column.
    pub down: bool,
    /// What the empty squares of that line still have to add up to, how many there are, and every number that could be in them.
    pub rest: i32,
    pub empty: usize,
    pub numbers: u16,
    /// What the row and the column each leave for the square.
    pub across_leaves: u16,
    pub down_leaves: u16,
}

#[derive(Clone, Debug)]
pub struct Sums {
    pub digits: Vec<Vec<u8>>,
    pub across: Vec<i32>,
    pub down: Vec<i32>,
    /// How many there are of each number on the whole board.
    pub tray: [i32; MOST + 1],
}

fn sum_of(set: u16) -> i32 {
    (1..=MOST).filter(|v| set & (1 << v) != 0).map(|v| v as i32).sum()
}

/// For the empty squares of a line, each with the numbers it could have: those each has in some way of adding up to `rest`
/// with every number different.
fn ways(open: &[u16], rest: i32) -> Vec<u16> {
    let n = open.len();
    // (A set of numbers says how many squares are filled and what they add up to)
    let mut from: Vec<Vec<u16>> = vec![vec![0]];
    for allowed in open {
        let mut next: Vec<u16> = Vec::new();
        for set in &from[from.len() - 1] {
            for v in 1..=MOST {
                let bit = 1 << v;
                if allowed & bit != 0 && set & bit == 0 && sum_of(set | bit) <= rest {
                    next.push(set | bit);
                }
            }
        }
        next.sort_unstable();
        next.dedup();
        from.push(next);
    }
    let mut good: Vec<u16> = from[n].iter().copied().filter(|set| sum_of(*set) == rest).collect();
    let mut out = vec![0; n];
    for i in (0..n).rev() {
        let mut before: Vec<u16> = Vec::new();
        for set in &good {
            for v in 1..=MOST {
                let bit = 1 << v;
                if set & bit != 0 && open[i] & bit != 0 && from[i].binary_search(&(set & !bit)).is_ok() {
                    out[i] |= bit;
                    before.push(set & !bit);
                }
            }
        }
        before.sort_unstable();
        before.dedup();
        good = before;
    }
    out
}

fn only(set: u16) -> Option<u8> {
    (set.count_ones() == 1).then(|| set.trailing_zeros() as u8)
}

impl Sums {
    fn size(&self) -> (usize, usize) {
        (self.digits.len(), self.digits[0].len())
    }

    fn line(&self, down: bool, i: usize) -> Vec<(usize, usize)> {
        let (rows, cols) = self.size();
        if down { (0..rows).map(|r| (r, i)).collect() } else { (0..cols).map(|c| (i, c)).collect() }
    }

    fn lines(&self) -> impl Iterator<Item = (bool, usize)> + use<> {
        let (rows, cols) = self.size();
        (0..rows).map(|r| (false, r)).chain((0..cols).map(|c| (true, c)))
    }

    /// The easiest step from here, or none when the board is full, wrong, or needs a guess.
    pub fn next(&self) -> Option<Step> {
        let (rows, cols) = self.size();
        let mut left = self.tray;
        for v in self.digits.iter().flatten() {
            left[usize::from(*v)] -= 1;
        }
        let stock = (1..=MOST).filter(|v| left[*v] > 0).fold(0u16, |set, v| set | 1 << v);
        let used = |down: bool, i: usize| self.line(down, i).iter().fold(0u16, |set, &(r, c)| set | 1 << self.digits[r][c]) & ALL;
        let (used_across, used_down): (Vec<u16>, Vec<u16>) = ((0..rows).map(|r| used(false, r)).collect(), (0..cols).map(|c| used(true, c)).collect());
        let mut can: Vec<Vec<u16>> = (0..rows).map(|r| (0..cols).map(|c| if self.digits[r][c] > 0 { 0 } else { stock & !used_across[r] & !used_down[c] }).collect()).collect();
        // What a line leaves for each of its empty squares
        let leaves = |can: &[Vec<u16>], down: bool, i: usize| {
            let line = self.line(down, i);
            let empty: Vec<_> = line.iter().copied().filter(|&(r, c)| self.digits[r][c] == 0).collect();
            let rest = if down { self.down[i] } else { self.across[i] } - line.iter().map(|&(r, c)| i32::from(self.digits[r][c])).sum::<i32>();
            let sets = ways(&empty.iter().map(|&(r, c)| can[r][c]).collect::<Vec<_>>(), rest);
            (empty, rest, sets)
        };
        let step = |why: Why, at: (usize, usize), number: u8, down: bool| Step { row: at.0, col: at.1, number, why, down, rest: 0, empty: 0, numbers: 0, across_leaves: 0, down_leaves: 0 };
        let mut best: Option<Step> = None;
        let mut better = |found: Step| {
            if best.is_none_or(|b| (found.why, found.empty) < (b.why, b.empty)) {
                best = Some(found);
            }
        };
        let (mut across, mut down) = (vec![vec![0u16; cols]; rows], vec![vec![0u16; cols]; rows]);
        for (is_down, i) in self.lines() {
            let (empty, rest, sets) = leaves(&can, is_down, i);
            let numbers = sets.iter().fold(0, |all, set| all | set);
            for (&(r, c), &set) in empty.iter().zip(&sets) {
                if is_down { down[r][c] = set } else { across[r][c] = set }
                if let Some(v) = only(set) {
                    better(Step { rest, empty: empty.len(), numbers, ..step(if empty.len() == 1 { Why::Last } else { Why::Line }, (r, c), v, is_down) });
                }
            }
        }
        for r in 0..rows {
            for c in 0..cols {
                if self.digits[r][c] == 0 {
                    can[r][c] = across[r][c] & down[r][c];
                    if let Some(v) = only(can[r][c]) {
                        better(Step { across_leaves: across[r][c], down_leaves: down[r][c], ..step(Why::Both, (r, c), v, false) });
                    }
                }
            }
        }
        // A number with as many squares left as there are of it, when each of those is in lines of its own
        for v in 1..=MOST {
            let places: Vec<_> = (0..rows).flat_map(|r| (0..cols).map(move |c| (r, c))).filter(|&(r, c)| can[r][c] & (1 << v) != 0).collect();
            if left[v] > 0 && places.len() as i32 == left[v] {
                better(Step { empty: places.len(), ..step(Why::Only, places[0], v as u8, false) });
            }
        }
        if best.is_none() {
            for (is_down, i) in self.lines() {
                let (empty, rest, sets) = leaves(&can, is_down, i);
                let numbers = sets.iter().fold(0, |all, set| all | set);
                for (&at, &set) in empty.iter().zip(&sets) {
                    if let Some(v) = only(set)
                        && best.is_none_or(|b| empty.len() < b.empty)
                    {
                        best = Some(Step { rest, empty: empty.len(), numbers, ..step(Why::Fit, at, v, is_down) });
                    }
                }
            }
        }
        best
    }

    /// Fills everything that follows, and gives the hardest step it took, or none when it needs a guess.
    pub fn solve(&mut self) -> Option<Why> {
        let mut hardest = Why::Last;
        while self.digits.iter().flatten().any(|v| *v == 0) {
            let step = self.next()?;
            hardest = hardest.max(step.why);
            self.digits[step.row][step.col] = step.number;
        }
        Some(hardest)
    }
}

/// A full board with no number twice in a line. A small one has each number once at most on the whole board.
fn full(rows: usize, cols: usize, random: &mut Random) -> Option<Vec<Vec<u8>>> {
    let mut board = vec![vec![0u8; cols]; rows];
    let mut count = [0; MOST + 1];
    let most = (rows * cols).div_ceil(MOST) as i32 + i32::from(rows * cols > MOST);
    for r in 0..rows {
        for c in 0..cols {
            let free: Vec<u8> = (1..=MOST as u8).filter(|v| count[usize::from(*v)] < most && !board[r].contains(v) && !board.iter().any(|row| row[c] == *v)).collect();
            let v = *random.pick(&free)?;
            board[r][c] = v;
            count[usize::from(v)] += 1;
        }
    }
    Some(board)
}

/// The board of several with the fewest numbers given, none of whose steps is harder than `hardest`.
pub fn make(rows: usize, cols: usize, tries: usize, hardest: Why, random: &mut Random) -> Result<Value, String> {
    let mut best: Option<(usize, Vec<Vec<u8>>, Vec<Vec<u8>>, Sums)> = None;
    for _ in 0..tries {
        let Some(solution) = (0..200).find_map(|_| full(rows, cols, random)) else { continue };
        let mut tray = [0; MOST + 1];
        for v in solution.iter().flatten() {
            tray[usize::from(*v)] += 1;
        }
        let sum = |values: &mut dyn Iterator<Item = u8>| values.map(i32::from).sum::<i32>();
        let mut sums = Sums { across: solution.iter().map(|row| sum(&mut row.iter().copied())).collect(), down: (0..cols).map(|c| sum(&mut solution.iter().map(|row| row[c]))).collect(), digits: solution.clone(), tray };
        let mut cells: Vec<_> = (0..rows * cols).collect();
        random.shuffle(&mut cells);
        let mut given = rows * cols;
        for at in cells {
            let (r, c) = (at / cols, at % cols);
            let was = std::mem::take(&mut sums.digits[r][c]);
            if sums.clone().solve().is_some_and(|why| why <= hardest) { given -= 1 } else { sums.digits[r][c] = was }
        }
        if best.as_ref().is_none_or(|b| given < b.0) {
            best = Some((given, sums.digits.clone(), solution, sums));
        }
    }
    let (_, givens, solution, sums) = best.ok_or("No board with these sums came out")?;
    Ok(json!({ "rows": rows, "cols": cols, "givens": givens, "solution": solution, "across": sums.across, "down": sums.down, "tray": sums.tray }))
}

fn read(map: &Map) -> Made<Sums> {
    let list = |value: &Dynamic| -> Made<Vec<i32>> {
        let all = value.clone().into_array().map_err(|_| "digits, across, down, and tray are lists of whole numbers")?;
        all.iter().map(|v| v.as_int().map(|v| v.clamp(0, 999) as i32).map_err(|_| "digits, across, down, and tray are lists of whole numbers".into())).collect()
    };
    let part = |name: &str| map.get(name).ok_or_else(|| format!("next_sum needs {name}"));
    let digits = part("digits")?.clone().into_array().map_err(|_| "digits is a list of rows")?.iter().map(|row| Ok(list(row)?.into_iter().map(|v| v.min(MOST as i32) as u8).collect())).collect::<Made<Vec<Vec<u8>>>>()?;
    let (across, down) = (list(part("across")?)?, list(part("down")?)?);
    if digits.is_empty() || digits.len() > MOST || across.len() != digits.len() || down.is_empty() || down.len() > MOST || digits.iter().any(|row| row.len() != down.len()) {
        return Err("next_sum needs a sum for every row and column, 9 of each at most".into());
    }
    let mut tray = [0; MOST + 1];
    for (to, from) in tray.iter_mut().zip(list(part("tray")?)?) {
        *to = from;
    }
    Ok(Sums { digits, across, down, tray })
}

pub fn register(engine: &mut Engine) {
    engine.register_fn("next_sum", |map: Map| -> Made<Dynamic> {
        let list = |set: u16| (1..=MOST as INT).filter(|v| set & (1 << v) != 0).collect::<Vec<_>>();
        Ok(read(&map)?.next().map_or(Dynamic::UNIT, |s| {
            let why = match s.why {
                Why::Last => "last",
                Why::Line => "line",
                Why::Both => "both",
                Why::Only => "only",
                Why::Fit => "fit",
            };
            from_json(&json!({ "row": s.row, "col": s.col, "number": s.number, "why": why, "down": s.down, "rest": s.rest, "empty": s.empty, "numbers": list(s.numbers), "across_leaves": list(s.across_leaves), "down_leaves": list(s.down_leaves) }))
        }))
    });
}
