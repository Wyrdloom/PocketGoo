use crate::Random;

type Board = Vec<Vec<u8>>;

fn boxes(size: usize) -> (usize, usize) {
    if size == 6 { (2, 3) } else { (3, 3) }
}

/// The digits a cell could be, as bits.
fn open(board: &Board, row: usize, col: usize) -> u16 {
    let size = board.len();
    let (bh, bw) = boxes(size);
    let mut used = 0u16;
    for i in 0..size {
        used |= 1 << board[row][i];
        used |= 1 << board[i][col];
        used |= 1 << board[row / bh * bh + i / bw][col / bw * bw + i % bw];
    }
    !used & (((1u16 << size) - 1) << 1)
}

/// Fills in the rest, trying digits in a random order when there is one. Stops after `most` solutions.
fn search(board: &mut Board, random: &mut Option<&mut Random>, most: usize, found: &mut Vec<Board>) {
    let size = board.len();
    let mut best: Option<(usize, usize, u16)> = None;
    for row in 0..size {
        for col in 0..size {
            if board[row][col] == 0 {
                let can = open(board, row, col);
                if best.is_none_or(|(_, _, b)| can.count_ones() < b.count_ones()) {
                    best = Some((row, col, can));
                }
            }
        }
    }
    let Some((row, col, can)) = best else {
        found.push(board.clone());
        return;
    };
    let mut digits: Vec<u8> = (1..=size as u8).filter(|d| can & (1 << d) != 0).collect();
    if let Some(random) = random {
        random.shuffle(&mut digits);
    }
    for digit in digits {
        board[row][col] = digit;
        search(board, random, most, found);
        if found.len() >= most {
            break;
        }
    }
    board[row][col] = 0;
}

pub fn solutions(board: &[Vec<u8>], most: usize) -> Vec<Vec<Vec<u8>>> {
    let mut found = Vec::new();
    search(&mut board.to_vec(), &mut None, most, &mut found);
    found
}

/// Whether finding the only digit for a cell, or the only cell for a digit, is enough all the way.
fn by_singles(board: &Board) -> bool {
    let size = board.len();
    let (bh, bw) = boxes(size);
    let mut board = board.clone();
    let mut groups: Vec<Vec<(usize, usize)>> = Vec::new();
    for i in 0..size {
        groups.push((0..size).map(|c| (i, c)).collect());
        groups.push((0..size).map(|r| (r, i)).collect());
        let (top, left) = (i / (size / bw) * bh, i % (size / bw) * bw);
        groups.push((0..size).map(|n| (top + n / bw, left + n % bw)).collect());
    }
    loop {
        let mut placed = false;
        for row in 0..size {
            for col in 0..size {
                if board[row][col] == 0 {
                    let can = open(&board, row, col);
                    if can.count_ones() == 1 {
                        board[row][col] = can.trailing_zeros() as u8;
                        placed = true;
                    }
                }
            }
        }
        for group in &groups {
            for digit in 1..=size as u8 {
                let mut places = group.iter().filter(|&&(r, c)| board[r][c] == 0 && open(&board, r, c) & (1 << digit) != 0);
                if let (Some(&(r, c)), None) = (places.next(), places.next()) {
                    board[r][c] = digit;
                    placed = true;
                }
            }
        }
        if board.iter().flatten().all(|&d| d > 0) {
            return true;
        }
        if !placed {
            return false;
        }
    }
}

/// A puzzle with one solution. `hard` ones need more than singles, and the rest never do.
pub fn make(size: usize, clues: usize, hard: bool, random: &mut Random) -> (Board, Board) {
    let mut nearest: Option<(usize, Board, Board)> = None;
    for _ in 0..12 {
        let mut full = vec![vec![0; size]; size];
        let mut found = Vec::new();
        search(&mut full, &mut Some(&mut *random), 1, &mut found);
        let solution = found.remove(0);
        let mut puzzle = solution.clone();
        let mut cells: Vec<usize> = (0..size * size).collect();
        random.shuffle(&mut cells);
        let mut left = size * size;
        for cell in cells {
            if left <= clues {
                break;
            }
            let (row, col) = (cell / size, cell % size);
            let digit = std::mem::take(&mut puzzle[row][col]);
            let fine = if hard { solutions(&puzzle, 2).len() == 1 } else { by_singles(&puzzle) };
            if fine {
                left -= 1;
            } else {
                puzzle[row][col] = digit;
            }
        }
        // (How far it is from what was asked, with being too easy worst of all)
        let off = left - clues.min(left) + if hard && by_singles(&puzzle) { 100 } else { 0 };
        if nearest.as_ref().is_none_or(|(least, _, _)| off < *least) {
            nearest = Some((off, puzzle, solution));
        }
        if off <= 2 {
            break;
        }
    }
    let (_, puzzle, solution) = nearest.unwrap_or_default();
    (puzzle, solution)
}
