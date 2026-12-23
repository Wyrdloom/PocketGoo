use crate::Random;
use serde::Serialize;

/// A square board split into as many areas as it has rows. Exactly one placement puts one piece in every row, column,
/// and area with no two touching, even at a corner.
#[derive(Clone, Debug, PartialEq, Eq, Serialize)]
pub struct Areas {
    pub size: usize,
    /// The area of each cell, by row and then column.
    pub areas: Vec<Vec<usize>>,
    /// The column of the piece in each row.
    pub solution: Vec<usize>,
}

impl Areas {
    pub fn make(size: usize, seed: u64) -> Result<Self, String> {
        if !(5..=10).contains(&size) {
            return Err(String::from("An areas puzzle has from 5 to 10 cells a side"));
        }
        let mut random = Random::new(seed);
        for _ in 0..2000 {
            let solution = place(size, &mut random);
            let areas = grow(&solution, &mut random);
            if let Some(areas) = settle(areas, &solution, &mut random) {
                return Ok(Self { size, areas, solution });
            }
        }
        Err(String::from("No puzzle was found for this seed"))
    }
}

/// One piece in each row and column, with none touching.
fn place(size: usize, random: &mut Random) -> Vec<usize> {
    let mut cols: Vec<usize> = (0..size).collect();
    loop {
        random.shuffle(&mut cols);
        if cols.windows(2).all(|pair| pair[0].abs_diff(pair[1]) > 1) {
            return cols;
        }
    }
}

fn neighbors(size: usize, row: usize, col: usize) -> impl Iterator<Item = (usize, usize)> {
    [(row.wrapping_sub(1), col), (row + 1, col), (row, col.wrapping_sub(1)), (row, col + 1)]
        .into_iter()
        .filter(move |&(r, c)| r < size && c < size)
}

/// Grows an area around each piece until the board is full.
fn grow(solution: &[usize], random: &mut Random) -> Vec<Vec<usize>> {
    let size = solution.len();
    let mut areas = vec![vec![usize::MAX; size]; size];
    let mut edge = Vec::new();
    for (row, &col) in solution.iter().enumerate() {
        areas[row][col] = row;
        edge.push((row, col));
    }
    while !edge.is_empty() {
        let pick = random.below(edge.len());
        let (row, col) = edge[pick];
        let open: Vec<_> = neighbors(size, row, col).filter(|&(r, c)| areas[r][c] == usize::MAX).collect();
        if open.is_empty() {
            edge.swap_remove(pick);
            continue;
        }
        let (r, c) = open[random.below(open.len())];
        areas[r][c] = areas[row][col];
        edge.push((r, c));
    }
    areas
}

/// Moves cells between areas until only `solution` is left, or gives up.
fn settle(mut areas: Vec<Vec<usize>>, solution: &[usize], random: &mut Random) -> Option<Vec<Vec<usize>>> {
    let size = solution.len();
    for _ in 0..200 {
        let found = solutions(&areas, 2);
        let Some(other) = found.iter().find(|s| s.as_slice() != solution) else {
            return Some(areas);
        };
        // Giving a cell of the other solution to a neighboring area leaves that solution with two in one area.
        let mut moves = Vec::new();
        for (row, &col) in other.iter().enumerate() {
            if solution[row] == col {
                continue;
            }
            for (r, c) in neighbors(size, row, col) {
                if areas[r][c] != areas[row][col] && stays_whole(&areas, row, col) {
                    moves.push((row, col, areas[r][c]));
                }
            }
        }
        if moves.is_empty() {
            return None;
        }
        let (row, col, area) = moves[random.below(moves.len())];
        areas[row][col] = area;
    }
    None
}

/// Whether a cell's area is still in one part without the cell.
fn stays_whole(areas: &[Vec<usize>], row: usize, col: usize) -> bool {
    let size = areas.len();
    let area = areas[row][col];
    let mut seen = vec![vec![false; size]; size];
    seen[row][col] = true;
    let total = areas.iter().flatten().filter(|&&a| a == area).count() - 1;
    let Some(first) = neighbors(size, row, col).find(|&(r, c)| areas[r][c] == area) else {
        return false;
    };
    seen[first.0][first.1] = true;
    let mut next = vec![first];
    let mut count = 0;
    while let Some((r, c)) = next.pop() {
        count += 1;
        for (r, c) in neighbors(size, r, c) {
            if areas[r][c] == area && !seen[r][c] {
                seen[r][c] = true;
                next.push((r, c));
            }
        }
    }
    count == total
}

/// Up to `most` solutions, each the column of the piece in every row.
pub fn solutions(areas: &[Vec<usize>], most: usize) -> Vec<Vec<usize>> {
    fn search(areas: &[Vec<usize>], cols: &mut Vec<usize>, used: (u32, u32), most: usize, found: &mut Vec<Vec<usize>>) {
        let row = cols.len();
        if row == areas.len() {
            found.push(cols.clone());
            return;
        }
        for col in 0..areas.len() {
            let (c, a) = (1 << col, 1 << areas[row][col]);
            if used.0 & c != 0 || used.1 & a != 0 || cols.last().is_some_and(|&last| last.abs_diff(col) < 2) {
                continue;
            }
            cols.push(col);
            search(areas, cols, (used.0 | c, used.1 | a), most, found);
            cols.pop();
            if found.len() >= most {
                return;
            }
        }
    }
    let mut found = Vec::new();
    search(areas, &mut Vec::new(), (0, 0), most, &mut found);
    found
}
