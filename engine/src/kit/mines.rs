use super::around;
use crate::Random;
use std::collections::BTreeSet;

type Field = Vec<Vec<bool>>;

/// A field and the cell to begin on, which can be cleared from there by reasoning alone.
pub fn make(rows: usize, cols: usize, count: usize, random: &mut Random) -> Result<(Field, (usize, usize)), String> {
    let start = (rows / 2, cols / 2);
    let near = |r: usize, c: usize| r.abs_diff(start.0) < 2 && c.abs_diff(start.1) < 2;
    let mut free: Vec<usize> = (0..rows * cols).filter(|i| !near(i / cols, i % cols)).collect();
    for _ in 0..400 {
        random.shuffle(&mut free);
        let mut field = vec![vec![false; cols]; rows];
        for &cell in free.iter().take(count) {
            field[cell / cols][cell % cols] = true;
        }
        // Where reasoning gets stuck, move a mine from beside what's known to somewhere unknown, and try again.
        for _ in 0..60 {
            let known = clear(&field, start);
            let unknown: Vec<_> = (0..rows * cols).map(|i| (i / cols, i % cols)).filter(|&(r, c)| !known.0.contains(&(r, c)) && !known.1.contains(&(r, c))).collect();
            if unknown.is_empty() {
                return Ok((field, start));
            }
            let from: Vec<_> = unknown.iter().copied().filter(|&(r, c)| field[r][c]).collect();
            let edge: Vec<_> = from.iter().copied().filter(|&(r, c)| around(rows, cols, r, c).any(|at| known.0.contains(&at))).collect();
            let Some(&(r, c)) = random.pick(if edge.is_empty() { &from } else { &edge }) else { return Ok((field, start)) };
            let to: Vec<_> = (0..rows * cols).map(|i| (i / cols, i % cols)).filter(|&(r, c)| !field[r][c] && !near(r, c)).collect();
            let Some(&(nr, nc)) = random.pick(&to) else { break };
            field[r][c] = false;
            field[nr][nc] = true;
        }
    }
    Err(String::from("No field was found for this seed. Use fewer mines"))
}

/// Whether every safe cell can be found from the start without a guess.
pub fn can_clear(field: &[Vec<bool>], start: (usize, usize)) -> bool {
    let (safe, _) = clear(field, start);
    safe.len() == field.iter().flatten().filter(|&&mine| !mine).count()
}

/// The cells that can be proven safe, and those proven to hold a mine.
fn clear(field: &[Vec<bool>], start: (usize, usize)) -> (BTreeSet<(usize, usize)>, BTreeSet<(usize, usize)>) {
    let (rows, cols) = (field.len(), field[0].len());
    let number = |r: usize, c: usize| around(rows, cols, r, c).filter(|&(r, c)| field[r][c]).count();
    let total = field.iter().flatten().filter(|&&mine| mine).count();
    let (mut safe, mut mines) = (BTreeSet::new(), BTreeSet::new());
    let mut opened = vec![start];
    loop {
        while let Some(at) = opened.pop() {
            if safe.insert(at) && number(at.0, at.1) == 0 {
                opened.extend(around(rows, cols, at.0, at.1));
            }
        }
        // Each number says how many mines are among the unknown cells around it.
        let mut says: Vec<(BTreeSet<(usize, usize)>, usize)> = Vec::new();
        for &(r, c) in &safe {
            let near: Vec<_> = around(rows, cols, r, c).filter(|at| !safe.contains(at)).collect();
            let unknown: BTreeSet<_> = near.iter().copied().filter(|at| !mines.contains(at)).collect();
            if !unknown.is_empty() {
                let left = number(r, c) - (near.len() - unknown.len());
                if !says.iter().any(|(cells, _)| *cells == unknown) {
                    says.push((unknown, left));
                }
            }
        }
        let mut sure = Vec::new();
        for (cells, count) in &says {
            if *count == 0 {
                opened.extend(cells);
            } else if *count == cells.len() {
                sure.extend(cells.iter().copied());
            }
        }
        if opened.is_empty() && sure.is_empty() {
            for (a, a_count) in &says {
                for (b, b_count) in &says {
                    if a.len() < b.len() && a.is_subset(b) {
                        let rest: Vec<_> = b.difference(a).copied().collect();
                        if b_count == a_count {
                            opened.extend(rest);
                        } else if b_count - a_count.min(b_count) == rest.len() {
                            sure.extend(rest);
                        }
                    }
                }
            }
        }
        if opened.is_empty() && sure.is_empty() && mines.len() == total {
            for r in 0..rows {
                opened.extend((0..cols).map(|c| (r, c)).filter(|at| !safe.contains(at) && !mines.contains(at)));
            }
        }
        if opened.is_empty() && sure.is_empty() {
            return (safe, mines);
        }
        mines.extend(sure);
    }
}
