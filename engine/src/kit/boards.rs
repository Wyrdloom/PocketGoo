//! Rules for board games, by name, and a computer player for them. A board is rows of numbers: 0 for empty, 1 and 2 for
//! the players' pieces, and 3 and 4 for their kings.

use crate::Random;
use rhai::{Array, Dynamic, EvalAltResult, INT, Map};

type Failure = Box<EvalAltResult>;
pub type Board = Vec<Vec<i8>>;
type At = (usize, usize);

/// One turn. `path` is every cell a piece lands on, for rules where pieces move.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Move {
    pub to: At,
    pub from: Option<At>,
    pub path: Vec<At>,
}

pub fn at_map(row: usize, col: usize) -> Dynamic {
    let mut map = Map::new();
    map.insert("row".into(), (row as INT).into());
    map.insert("col".into(), (col as INT).into());
    map.into()
}

fn read_at(value: &Dynamic) -> Result<At, Failure> {
    let map = value.read_lock::<Map>().ok_or("A place needs a row and a col")?;
    let side = |name: &str| map.get(name).and_then(|v| v.as_int().ok()).and_then(|v| usize::try_from(v).ok()).ok_or_else(|| Failure::from(format!("A place needs a {name}")));
    Ok((side("row")?, side("col")?))
}

impl Move {
    pub fn to_map(&self) -> Dynamic {
        let mut map = at_map(self.to.0, self.to.1).cast::<Map>();
        map.insert("from".into(), self.from.map_or(Dynamic::UNIT, |(r, c)| at_map(r, c)));
        map.insert("path".into(), self.path.iter().map(|&(r, c)| at_map(r, c)).collect::<Array>().into());
        map.into()
    }

    pub fn read(map: &Map) -> Result<Self, Failure> {
        let from = match map.get("from") {
            Some(from) if !from.is_unit() => Some(read_at(from)?),
            _ => None,
        };
        let path = match map.get("path").and_then(|p| p.read_lock::<Array>()) {
            Some(path) => path.iter().map(read_at).collect::<Result<_, _>>()?,
            None => Vec::new(),
        };
        Ok(Self { to: read_at(&map.clone().into())?, from, path })
    }
}

pub fn read(board: &Array) -> Result<Board, Failure> {
    let rows: Board = board
        .iter()
        .map(|row| {
            let row = row.read_lock::<Array>().ok_or("A board is a table of numbers")?;
            row.iter().map(|v| v.as_int().map(|v| v as i8).map_err(|_| Failure::from("A board is a table of numbers"))).collect()
        })
        .collect::<Result<_, Failure>>()?;
    let cols = rows.first().map_or(0, Vec::len);
    if cols == 0 || cols > 20 || rows.len() > 20 || rows.iter().any(|row| row.len() != cols) {
        return Err("A board has from 1 to 20 rows and columns, all the same".into());
    }
    Ok(rows)
}

pub fn write(board: &Board) -> Array {
    board.iter().map(|row| Dynamic::from(row.iter().map(|&v| Dynamic::from_int(v.into())).collect::<Array>())).collect()
}

const SIDES: [(i32, i32); 8] = [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)];

fn owner(piece: i8) -> i8 {
    if piece == 0 { 0 } else { 2 - piece % 2 }
}

fn step(board: &Board, at: At, side: (i32, i32), count: i32) -> Option<At> {
    let (r, c) = (at.0 as i32 + side.0 * count, at.1 as i32 + side.1 * count);
    (r >= 0 && c >= 0 && (r as usize) < board.len() && (c as usize) < board[0].len()).then_some((r as usize, c as usize))
}

/// How many pieces are trapped on one side of a place.
fn trapped(board: &Board, at: At, side: (i32, i32), player: i8) -> i32 {
    let mut far = 1;
    while let Some(next) = step(board, at, side, far) {
        match board[next.0][next.1] {
            0 => return 0,
            piece if piece == player => return far - 1,
            _ => far += 1,
        }
    }
    0
}

/// The places a piece can go that traps some of the other side's.
fn flips(board: &Board, player: i8) -> impl Iterator<Item = At> + '_ {
    let cells = (0..board.len()).flat_map(|r| (0..board[0].len()).map(move |c| (r, c)));
    cells.filter(move |&at| board[at.0][at.1] == 0 && SIDES.iter().any(|side| trapped(board, at, *side, player) > 0))
}

/// Every jump a piece can make, each carried on as far as it goes.
fn jumps(board: &Board, start: At, player: i8) -> Vec<Vec<At>> {
    fn go(board: &mut Board, at: At, piece: i8, player: i8, path: &mut Vec<At>, out: &mut Vec<Vec<At>>) {
        let mut more = false;
        for &side in ways(piece) {
            let (Some(over), Some(to)) = (step(board, at, side, 1), step(board, at, side, 2)) else { continue };
            if owner(board[over.0][over.1]) == 3 - player && board[to.0][to.1] == 0 {
                more = true;
                // (Off the board for the jumps after this one)
                let taken = std::mem::take(&mut board[over.0][over.1]);
                path.push(to);
                // A piece that becomes a king stops there.
                if piece < 3 && crowns(board, to, player) { out.push(path.clone()) } else { go(board, to, piece, player, path, out) }
                path.pop();
                board[over.0][over.1] = taken;
            }
        }
        if !more && !path.is_empty() {
            out.push(path.clone());
        }
    }
    // (Most pieces have nothing to jump)
    let piece = board[start.0][start.1];
    if !ways(piece).iter().any(|side| step(board, start, *side, 1).is_some_and(|(r, c)| owner(board[r][c]) == 3 - player) && step(board, start, *side, 2).is_some_and(|(r, c)| board[r][c] == 0)) {
        return Vec::new();
    }
    let mut board = board.clone();
    board[start.0][start.1] = 0;
    let mut out = Vec::new();
    go(&mut board, start, piece, player, &mut Vec::new(), &mut out);
    out
}

fn ways(piece: i8) -> &'static [(i32, i32)] {
    match piece {
        1 => &[(-1, -1), (-1, 1)],
        2 => &[(1, -1), (1, 1)],
        _ => &[(-1, -1), (-1, 1), (1, -1), (1, 1)],
    }
}

fn crowns(board: &Board, at: At, player: i8) -> bool {
    at.0 == if player == 1 { 0 } else { board.len() - 1 }
}

/// The cells a piece can spread to: beside it, or two away.
fn reach(board: &Board, from: At, far: usize) -> impl Iterator<Item = At> + '_ {
    let side = move |at: usize, most: usize| at.saturating_sub(far)..=(at + far).min(most - 1);
    side(from.0, board.len())
        .flat_map(move |r| side(from.1, board[0].len()).map(move |c| (r, c)))
        .filter(move |&(r, c)| r.abs_diff(from.0).max(c.abs_diff(from.1)) == far && board[r][c] == 0)
}

/// `line` drops pieces into columns, `flip` traps the other side's, `checkers` jumps them, and `spread` takes the ones
/// it lands beside. Player 1 moves up.
pub fn moves(rules: &str, board: &Board, player: i8) -> Result<Vec<Move>, Failure> {
    let cells = || (0..board.len()).flat_map(|r| (0..board[0].len()).map(move |c| (r, c)));
    Ok(match rules {
        "line" => {
            if winning_line(board, 4).is_some() {
                return Ok(Vec::new());
            }
            (0..board[0].len()).filter_map(|c| Some(Move { to: ((0..board.len()).rev().find(|&r| board[r][c] == 0)?, c), ..Move::default() })).collect()
        }
        "flip" => flips(board, player).map(|to| Move { to, ..Move::default() }).collect(),
        "checkers" => {
            let mine: Vec<At> = cells().filter(|&(r, c)| owner(board[r][c]) == player).collect();
            let mut out = Vec::new();
            for &from in &mine {
                out.extend(jumps(board, from, player).into_iter().map(|path| Move { to: path[path.len() - 1], from: Some(from), path }));
            }
            if out.is_empty() {
                for &from in &mine {
                    for &side in ways(board[from.0][from.1]) {
                        if let Some(to) = step(board, from, side, 1)
                            && board[to.0][to.1] == 0
                        {
                            out.push(Move { to, from: Some(from), path: vec![to] });
                        }
                    }
                }
            }
            out
        }
        "spread" => {
            let mine: Vec<At> = cells().filter(|&(r, c)| board[r][c] == player).collect();
            let turn = |from: At, to: At| Move { to, from: Some(from), path: vec![to] };
            mine.iter().flat_map(|&from| reach(board, from, 1).chain(reach(board, from, 2)).map(move |to| turn(from, to))).collect()
        }
        _ => return Err(format!("There are no board rules named {rules}").into()),
    })
}

pub fn play(rules: &str, board: &mut Board, turn: &Move, player: i8) -> Result<(), Failure> {
    let inside = |(r, c): At| r < board.len() && c < board[0].len();
    if !inside(turn.to) || !turn.from.is_none_or(inside) || !turn.path.iter().copied().all(inside) {
        return Err("That move is off the board".into());
    }
    match rules {
        "line" => board[turn.to.0][turn.to.1] = player,
        "flip" => {
            for side in SIDES {
                for far in 1..=trapped(board, turn.to, side, player) {
                    if let Some((r, c)) = step(board, turn.to, side, far) { board[r][c] = player; }
                }
            }
            board[turn.to.0][turn.to.1] = player;
        }
        "checkers" => {
            let mut at = turn.from.ok_or("A checkers move needs from")?;
            let mut piece = std::mem::take(&mut board[at.0][at.1]);
            for &to in &turn.path {
                if at.0.abs_diff(to.0) == 2 {
                    board[usize::midpoint(at.0, to.0)][usize::midpoint(at.1, to.1)] = 0;
                }
                at = to;
            }
            if piece < 3 && crowns(board, at, player) {
                piece += 2;
            }
            board[at.0][at.1] = piece;
        }
        "spread" => {
            let from = turn.from.ok_or("A spread move needs from")?;
            if from.0.abs_diff(turn.to.0).max(from.1.abs_diff(turn.to.1)) > 1 {
                board[from.0][from.1] = 0;
            }
            board[turn.to.0][turn.to.1] = player;
            for side in SIDES {
                if let Some((r, c)) = step(board, turn.to, side, 1)
                    && board[r][c] == 3 - player
                {
                    board[r][c] = player;
                }
            }
        }
        _ => return Err(format!("There are no board rules named {rules}").into()),
    }
    Ok(())
}

/// The first `count` in a line of one player's pieces.
pub fn winning_line(board: &Board, count: usize) -> Option<Vec<At>> {
    for r in 0..board.len() {
        for c in 0..board[0].len() {
            if board[r][c] == 0 {
                continue;
            }
            for side in [(0, 1), (1, 0), (1, 1), (1, -1)] {
                let along = |i| step(board, (r, c), side, i).filter(|&(y, x)| board[y][x] == board[r][c]);
                if (0..count as i32).all(|i| along(i).is_some()) {
                    return Some((0..count as i32).filter_map(along).collect());
                }
            }
        }
    }
    None
}

/// How good a board is for the player who just moved, counting how full of one side's pieces each line of `count` cells is.
/// Lines the other side can still play in, of which one is finished next, weigh more.
pub fn line_worth(board: &Board, count: usize, player: i8) -> i32 {
    let weigh = |have: usize| if have == 0 { 0 } else { 8_i32.pow(have as u32 - 1).min(4096) };
    let (mut sum, mut mine_next, mut theirs_next) = (0, Vec::new(), false);
    for r in 0..board.len() {
        for c in 0..board[0].len() {
            for side in [(0, 1), (1, 0), (1, 1), (1, -1)] {
                if step(board, (r, c), side, count as i32 - 1).is_none() {
                    continue;
                }
                let (mut mine, mut theirs, mut open) = (0, 0, (r, c));
                for i in 0..count as i32 {
                    let at = ((r as i32 + side.0 * i) as usize, (c as i32 + side.1 * i) as usize);
                    let piece = board[at.0][at.1];
                    if piece == player { mine += 1 } else if piece != 0 { theirs += 1 } else { open = at }
                }
                if theirs == 0 {
                    if mine == count {
                        return WIN;
                    }
                    sum += weigh(mine) * 2;
                    if mine == count - 1 && !mine_next.contains(&open) {
                        mine_next.push(open);
                    }
                } else if mine == 0 {
                    sum -= weigh(theirs) * 3;
                    theirs_next |= theirs + 1 >= count;
                }
            }
        }
    }
    // (They finish theirs before two ways to finish count for anything)
    if theirs_next { sum - WIN / 4 } else if mine_next.len() > 1 { sum + WIN / 8 } else { sum }
}

/// The empty cells near any piece, the best to play for a player first, with what playing there makes and what it stops the
/// other side from making: 1000 finishes a line, 500 leaves two ways to finish one, 100 leaves one way, 60 leads to two
/// ways next, and less than that is only a start.
pub fn line_places(board: &Board, count: usize, player: i8) -> Vec<(At, i32, i32)> {
    let far = count as i32 - 1;
    let grade = |at: At, player: i8| -> i32 {
        let (mut fours, mut threes, mut rest) = (0, 0, 0);
        for side in [(0, 1), (1, 0), (1, 1), (1, -1)] {
            // The cells on this way through the place, 1 for the player's own, 0 for open, and -1 for closed
            let mut line = [-1_i32; 19];
            for i in -far..=far {
                if let Some((r, c)) = step(board, at, side, i) {
                    line[(i + far) as usize] = if i == 0 || board[r][c] == player { 1 } else if board[r][c] == 0 { 0 } else { -1 };
                }
            }
            // (Alone on this way, there's nothing to finish or lead to)
            if count > 3 && line.iter().filter(|cell| **cell == 1).count() == 1 {
                rest += line[..2 * count - 1].windows(count).filter(|part| !part.contains(&-1)).count() as i32;
                continue;
            }
            // Which cells would finish a line now, and after one more piece in each cell
            let (mut ends, mut then) = (0_u32, [0_u32; 19]);
            for from in 0..count {
                let part = &line[from..from + count];
                if part.contains(&-1) {
                    continue;
                }
                let have = part.iter().sum::<i32>();
                rest += have * have;
                let mut open = (0..count).filter(|i| part[*i] == 0).map(|i| from + i);
                if have > far {
                    return 1000;
                } else if have == far {
                    ends |= open.next().map_or(0, |i| 1 << i);
                } else if have == far - 1 && count > 3 && let (Some(a), Some(b)) = (open.next(), open.next()) {
                    then[a] |= 1 << b;
                    then[b] |= 1 << a;
                }
            }
            match ends.count_ones() {
                // (One more piece here would leave two ways to finish)
                0 => threes += i32::from(then.iter().any(|ends| ends.count_ones() > 1)),
                1 => fours += 1,
                _ => return 500,
            }
        }
        let rest = (rest / 5).min(39);
        match (fours, threes) {
            (2.., _) => 490,
            (1, 1..) => 480,
            (1, 0) => 100 + rest,
            (0, 2..) => 300,
            (0, 1) => 60 + rest,
            _ => rest,
        }
    };
    let mut all = Vec::new();
    for r in 0..board.len() {
        for c in 0..board[0].len() {
            let near = |(y, x): At| board[y][x] != 0;
            if board[r][c] == 0 && SIDES.iter().any(|side| (1..=2).any(|i| step(board, (r, c), *side, i).is_some_and(near))) {
                all.push(((r, c), grade((r, c), player), grade((r, c), 3 - player)));
            }
        }
    }
    // (Finishing comes first, then stopping them, and one's own go before theirs when both are as good)
    all.sort_by_key(|(_, makes, stops)| -(makes.max(stops) * 20 + makes.min(stops) + i32::from(makes >= stops) * 10));
    all
}

/// How good a board is for a player.
fn worth(rules: &str, board: &Board, player: i8) -> i32 {
    let (rows, cols) = (board.len(), board[0].len());
    let mut sum = 0;
    match rules {
        "line" => {
            for r in 0..rows {
                for c in 0..cols {
                    for side in [(0, 1), (1, 0), (1, 1), (1, -1)] {
                        let mut count = [0; 3];
                        for i in 0..4 {
                            match step(board, (r, c), side, i) {
                                Some((y, x)) => count[board[y][x] as usize] += 1,
                                None => count = [9; 3],
                            }
                        }
                        let [_, one, two] = count;
                        let value = |n: i32| [0, 1, 6, 30, 100_000].get(n as usize).copied().unwrap_or(0);
                        if two == 0 {
                            sum += value(one);
                        } else if one == 0 {
                            sum -= value(two);
                        }
                    }
                    if c == cols / 2 {
                        sum += [0, 3, -3][board[r][c] as usize];
                    }
                }
            }
        }
        "flip" => {
            for (r, row) in board.iter().enumerate() {
                for (c, &piece) in row.iter().enumerate() {
                    let edge = |v: usize, n: usize| v.min(n - 1 - v);
                    let value = match (edge(r, rows), edge(c, cols)) {
                        (0, 0) => 100,
                        (0, 1) | (1, 0) => -20,
                        (1, 1) => -40,
                        (0, _) | (_, 0) => 8,
                        _ => 1,
                    };
                    sum += [0, value, -value][piece as usize];
                }
            }
            let can = |p| flips(board, p).count() as i32;
            sum += (can(1) - can(2)) * 6;
        }
        // (Any other piece only fills its square)
        "spread" => sum = board.iter().flatten().map(|&piece| match piece { 1 => 10, 2 => -10, _ => 0 }).sum(),
        _ => {
            for (r, row) in board.iter().enumerate() {
                for (c, &piece) in row.iter().enumerate() {
                    let middle = i32::from((2..cols - 2).contains(&c)) * 2;
                    sum += match piece {
                        1 => 100 + (rows - 1 - r) as i32 * 2 + middle,
                        2 => -100 - r as i32 * 2 - middle,
                        3 => 180 + middle,
                        4 => -180 - middle,
                        _ => 0,
                    };
                }
            }
        }
    }
    if player == 1 { sum } else { -sum }
}

/// Which neighbor a piece spreads from makes no difference, so only one of those turns is worth looking at.
fn thin(rules: &str, turns: &mut Vec<Move>) {
    if rules == "spread" {
        let mut seen = std::collections::HashSet::new();
        turns.retain(|turn| turn.from.is_some_and(|from| from.0.abs_diff(turn.to.0).max(from.1.abs_diff(turn.to.1)) > 1) || seen.insert(turn.to));
    }
}

const WIN: i32 = 1_000_000;

/// Flip on a board of 8 by 8, with a bit for each cell, which looks ahead many times faster than cell by cell. It gives just
/// what `look` would.
mod bits {
    use super::Board;

    /// Cells that aren't in the first column, and aren't in the last.
    const NOT_FIRST: u64 = 0xfefe_fefe_fefe_fefe;
    const NOT_LAST: u64 = 0x7f7f_7f7f_7f7f_7f7f;

    pub fn sides(board: &Board, player: i8) -> Option<(u64, u64)> {
        if board.len() != 8 || board[0].len() != 8 {
            return None;
        }
        let of = |who: i8| board.iter().flatten().enumerate().filter(|(_, piece)| **piece == who).fold(0, |all, (i, _)| all | 1 << i);
        Some((of(player), of(3 - player)))
    }

    /// Every cell moved one step in one of the eight ways, without coming in again at the other side.
    fn moved(cells: u64, way: usize) -> u64 {
        match way {
            0 => (cells & NOT_LAST) << 1,
            1 => (cells & NOT_FIRST) >> 1,
            2 => cells << 8,
            3 => cells >> 8,
            4 => (cells & NOT_LAST) << 9,
            5 => (cells & NOT_FIRST) >> 9,
            6 => (cells & NOT_FIRST) << 7,
            _ => (cells & NOT_LAST) >> 7,
        }
    }

    /// The places where a piece traps some of the other side's.
    fn places(mine: u64, theirs: u64) -> u64 {
        (0..8).fold(0, |all, way| {
            let run = (0..5).fold(moved(mine, way) & theirs, |run, _| run | moved(run, way) & theirs);
            all | moved(run, way)
        }) & !(mine | theirs)
    }

    /// The pieces a new one traps.
    fn trapped(mine: u64, theirs: u64, at: u64) -> u64 {
        (0..8).fold(0, |all, way| {
            let run = (0..5).fold(moved(at, way) & theirs, |run, _| run | moved(run, way) & theirs);
            if moved(run, way) & mine == 0 { all } else { all | run }
        })
    }

    /// The same as `worth` has for flip.
    fn worth(mine: u64, theirs: u64) -> i32 {
        const CORNERS: u64 = 0x8100_0000_0000_0081;
        const BESIDE: u64 = 0x4281_0000_0000_8142;
        const INSIDE: u64 = 0x0042_0000_0000_4200;
        const EDGES: u64 = 0xff81_8181_8181_81ff & !CORNERS & !BESIDE;
        const REST: u64 = !(CORNERS | BESIDE | INSIDE | EDGES);
        let count = |cells: u64| (mine & cells).count_ones() as i32 - (theirs & cells).count_ones() as i32;
        let can = places(mine, theirs).count_ones() as i32 - places(theirs, mine).count_ones() as i32;
        count(CORNERS) * 100 - count(BESIDE) * 20 - count(INSIDE) * 40 + count(EDGES) * 8 + count(REST) + can * 6
    }

    pub fn look(mine: u64, theirs: u64, ahead: u32, mut low: i32, high: i32, passed: bool) -> i32 {
        if ahead == 0 {
            return worth(mine, theirs);
        }
        let mut left = places(mine, theirs);
        if left == 0 {
            return if passed { (mine.count_ones() as i32 - theirs.count_ones() as i32) * 10_000 } else { -look(theirs, mine, ahead, -high, -low, true) };
        }
        while left != 0 {
            let at = left & left.wrapping_neg();
            left ^= at;
            let taken = trapped(mine, theirs, at);
            low = low.max(-look(theirs & !taken, mine | taken | at, ahead - 1, -high, -low, false));
            if low >= high {
                break;
            }
        }
        low
    }
}

fn look(rules: &str, board: &Board, player: i8, ahead: u32, low: i32, high: i32, passed: bool) -> i32 {
    match bits::sides(board, player) {
        Some((mine, theirs)) if rules == "flip" => bits::look(mine, theirs, ahead, low, high, passed),
        _ => look_by_cells(rules, board, player, ahead, low, high, passed),
    }
}

fn look_by_cells(rules: &str, board: &Board, player: i8, ahead: u32, mut low: i32, high: i32, passed: bool) -> i32 {
    if rules == "line" && winning_line(board, 4).is_some() {
        return -WIN - ahead as i32;
    }
    if ahead == 0 {
        return worth(rules, board, player);
    }
    let mut turns = moves(rules, board, player).unwrap_or_default();
    thin(rules, &mut turns);
    if turns.is_empty() {
        return match rules {
            "checkers" => -WIN - ahead as i32,
            "flip" | "spread" if !passed => -look_by_cells(rules, board, 3 - player, ahead, -high, -low, true),
            "flip" | "spread" => {
                let count = |p| board.iter().flatten().filter(|&&v| v == p).count() as i32;
                (count(player) - count(3 - player)) * 10_000
            }
            _ => 0,
        };
    }
    if rules == "line" {
        turns.sort_by_key(|turn| turn.to.1.abs_diff(board[0].len() / 2));
    }
    let mut next = board.clone();
    for turn in turns {
        next.clone_from(board);
        if play(rules, &mut next, &turn, player).is_err() {
            continue;
        }
        low = low.max(-look_by_cells(rules, &next, 3 - player, ahead - 1, -high, -low, false));
        if low >= high {
            break;
        }
    }
    low
}

/// The best move looking so many turns ahead, any of them when several are as good, or `None` when there's no move.
pub fn best(rules: &str, board: &Board, player: i8, ahead: u32, random: &mut Random) -> Result<Option<Move>, Failure> {
    let mut turns = choices(rules, board, player)?;
    random.shuffle(&mut turns);
    let mut best: Option<(i32, Move)> = None;
    for turn in turns {
        let low = best.as_ref().map(|(value, _)| *value);
        if let Some(value) = better(rules, board, player, ahead, &turn, low)? {
            best = Some((value, turn));
        }
    }
    Ok(best.map(|(_, turn)| turn))
}

/// The moves worth looking at.
pub fn choices(rules: &str, board: &Board, player: i8) -> Result<Vec<Move>, Failure> {
    let mut turns = moves(rules, board, player)?;
    thin(rules, &mut turns);
    Ok(turns)
}

/// What one move is worth looking so many turns ahead, when that's more than `low`, the most of those before it.
pub fn better(rules: &str, board: &Board, player: i8, ahead: u32, turn: &Move, low: Option<i32>) -> Result<Option<i32>, Failure> {
    let mut next = board.clone();
    play(rules, &mut next, turn, player)?;
    let value = -look(rules, &next, 3 - player, ahead - 1, -WIN * 10, -low.unwrap_or(-WIN * 10), false);
    Ok((low.is_none_or(|low| value > low)).then_some(value))
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Matches of flip played at random, passes and full boards among them.
    #[test]
    fn flip_is_worth_the_same_with_bits_as_cell_by_cell() {
        let mut random = Random::new(3);
        let mut looks = 0;
        for _ in 0..12 {
            let mut board = vec![vec![0; 8]; 8];
            (board[3][3], board[3][4], board[4][3], board[4][4]) = (2, 1, 1, 2);
            let (mut player, mut passed) = (1, false);
            loop {
                let (mine, theirs) = bits::sides(&board, player).unwrap();
                for (ahead, low, high) in [(0, -WIN, WIN), (1, -WIN, WIN), (2, -40, 60), (3, -WIN, WIN)] {
                    looks += 1;
                    assert_eq!(bits::look(mine, theirs, ahead, low, high, passed), look_by_cells("flip", &board, player, ahead, low, high, passed), "{ahead} ahead for {player}: {board:?}");
                }
                let turns = moves("flip", &board, player).unwrap();
                if turns.is_empty() && passed { break; }
                passed = turns.is_empty();
                if !passed { play("flip", &mut board, &turns[random.below(turns.len())], player).unwrap(); }
                player = 3 - player;
            }
        }
        assert!(looks > 2_000, "{looks}");
    }
}
