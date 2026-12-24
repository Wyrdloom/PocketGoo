//! Chess: every rule of it, a player that thinks a little at a time so the screen never stops, and a way to prove that a
//! puzzle has one answer. A square is a number from 0 (a1) to 63 (h8), and a move is text, such as `e2e4` or `e7e8q`.

use crate::{Random, script::{World, num}};
use rhai::{Array, Dynamic, Engine, INT, Map};
use std::{collections::BTreeMap, fmt::Write, rc::Rc};

/// The kinds of piece, in the order of their numbers from 1.
pub const KINDS: [char; 6] = ['p', 'n', 'b', 'r', 'q', 'k'];
const PAWN: usize = 0;
const KNIGHT: usize = 1;
const BISHOP: usize = 2;
const ROOK: usize = 3;
const QUEEN: usize = 4;
const KING: usize = 5;
/// No square, for a pawn that can't be taken as it passes.
const NONE: u8 = 64;

/* ---- The board ---- */

const fn steps(ways: [(i32, i32); 8]) -> [u64; 64] {
    let mut all = [0; 64];
    let mut at = 0;
    while at < 64 {
        let mut i = 0;
        while i < 8 {
            let (x, y) = (at % 8 + ways[i].0, at / 8 + ways[i].1);
            if x >= 0 && x < 8 && y >= 0 && y < 8 {
                all[at as usize] |= 1 << (y * 8 + x);
            }
            i += 1;
        }
        at += 1;
    }
    all
}
const KNIGHTS: [u64; 64] = steps([(1, 2), (2, 1), (2, -1), (1, -2), (-1, -2), (-2, -1), (-2, 1), (-1, 2)]);
const KINGS: [u64; 64] = steps([(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]);

/// Every square in a line from each, eight ways. The first four go to higher numbers, and the rest to lower ones.
const RAYS: [[u64; 64]; 8] = {
    let ways = [(1, 0), (0, 1), (1, 1), (-1, 1), (-1, 0), (0, -1), (-1, -1), (1, -1)];
    let mut all = [[0; 64]; 8];
    let mut way = 0;
    while way < 8 {
        let mut at = 0;
        while at < 64 {
            let (mut x, mut y) = (at % 8 + ways[way].0, at / 8 + ways[way].1);
            while x >= 0 && x < 8 && y >= 0 && y < 8 {
                all[way][at as usize] |= 1 << (y * 8 + x);
                x += ways[way].0;
                y += ways[way].1;
            }
            at += 1;
        }
        way += 1;
    }
    all
};

fn ray(way: usize, at: usize, full: u64) -> u64 {
    let line = RAYS[way][at];
    let stop = line & full;
    if stop == 0 {
        return line;
    }
    let first = if way < 4 { stop.trailing_zeros() } else { 63 - stop.leading_zeros() };
    line ^ RAYS[way][first as usize]
}
fn straight(at: usize, full: u64) -> u64 {
    ray(0, at, full) | ray(1, at, full) | ray(4, at, full) | ray(5, at, full)
}
fn slanted(at: usize, full: u64) -> u64 {
    ray(2, at, full) | ray(3, at, full) | ray(6, at, full) | ray(7, at, full)
}

const COLUMN_A: u64 = 0x0101_0101_0101_0101;
const COLUMN_H: u64 = COLUMN_A << 7;

/// The squares that pawns attack.
fn pawns_hit(pawns: u64, side: usize) -> u64 {
    if side == 0 { (pawns & !COLUMN_A) << 7 | (pawns & !COLUMN_H) << 9 } else { (pawns & !COLUMN_A) >> 9 | (pawns & !COLUMN_H) >> 7 }
}

/// Goes through the squares of a set.
fn each(mut set: u64, mut does: impl FnMut(usize)) {
    while set != 0 {
        does(set.trailing_zeros() as usize);
        set &= set - 1;
    }
}

/// Numbers that look random, one for every piece on every square and for the rest that makes two positions differ.
const KEYS: [u64; 12 * 64 + 16 + 8 + 1] = {
    let mut all = [0; 12 * 64 + 16 + 8 + 1];
    let mut seed: u64 = 0x9E37_79B9_7F4A_7C15;
    let mut i = 0;
    while i < all.len() {
        seed = seed.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut v = seed;
        v = (v ^ (v >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        v = (v ^ (v >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        all[i] = v ^ (v >> 31);
        i += 1;
    }
    all
};
const KEY_CASTLE: usize = 12 * 64;
const KEY_PASSED: usize = KEY_CASTLE + 16;
const KEY_TURN: usize = KEY_PASSED + 8;

/// A move: from the first 6 bits to the next 6, and what a pawn becomes, as a kind.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash)]
pub struct Move(u16);

impl Move {
    fn new(from: usize, to: usize, becomes: usize) -> Self {
        Self((from | to << 6 | becomes << 12) as u16)
    }
    pub fn from(self) -> usize {
        usize::from(self.0 & 63)
    }
    pub fn to(self) -> usize {
        usize::from(self.0 >> 6 & 63)
    }
    /// The kind a pawn becomes, or 0.
    fn becomes(self) -> usize {
        usize::from(self.0 >> 12)
    }
    /// What a pawn becomes, as its letter.
    pub fn letter(self) -> Option<char> {
        (self.becomes() > 0).then(|| KINDS[self.becomes()])
    }
}

pub fn square_name(at: usize) -> String {
    format!("{}{}", char::from(b'a' + (at % 8) as u8), at / 8 + 1)
}
fn read_square(name: &str) -> Option<usize> {
    let [x, y] = name.as_bytes() else { return None };
    ((b'a'..=b'h').contains(x) && (b'1'..=b'8').contains(y)).then(|| usize::from(y - b'1') * 8 + usize::from(x - b'a'))
}

impl std::fmt::Display for Move {
    fn fmt(&self, f: &mut std::fmt::Formatter) -> std::fmt::Result {
        write!(f, "{}{}", square_name(self.from()), square_name(self.to()))?;
        self.letter().map_or(Ok(()), |c| f.write_char(c))
    }
}

/// Where every piece is, and all else that says what can be played.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Position {
    kinds: [u64; 6],
    sides: [u64; 2],
    /// The kind on each square, and 6 for none.
    on: [u8; 64],
    /// 0 for the side that begins, which plays up the board, and 1 for the other.
    turn: usize,
    /// Who may still castle: 1 and 2 for the first side's near and far rook, and 4 and 8 for the other's.
    castle: u8,
    /// The square a pawn just passed over, when it can be taken there.
    passed: u8,
    /// Moves since a pawn moved or something was taken.
    quiet: u16,
    number: u16,
    key: u64,
}

/// How a game stands.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum End {
    Mate,
    Stalemate,
    /// The same position for the third time.
    Three,
    /// Fifty moves by each side with nothing taken and no pawn moved.
    Fifty,
    /// Too few pieces left for either side to win.
    Few,
}

pub const START: &str = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";

impl Position {
    fn empty() -> Self {
        Self { kinds: [0; 6], sides: [0; 2], on: [6; 64], turn: 0, castle: 0, passed: NONE, quiet: 0, number: 1, key: 0 }
    }

    /// Reads a position as chess programs write them (FEN).
    pub fn read(text: &str) -> Result<Self, String> {
        let mut parts = text.split_whitespace();
        let mut new = Self::empty();
        let rows: Vec<&str> = parts.next().unwrap_or_default().split('/').collect();
        if rows.len() != 8 {
            return Err("A chess position has 8 rows".into());
        }
        for (i, row) in rows.iter().enumerate() {
            let mut x = 0;
            for c in row.chars() {
                if let Some(gap) = c.to_digit(10) {
                    x += gap as usize;
                    continue;
                }
                let kind = KINDS.iter().position(|k| *k == c.to_ascii_lowercase()).ok_or_else(|| format!("There is no chess piece {c}"))?;
                if x > 7 {
                    return Err("A row of a chess position has 8 squares".into());
                }
                new.put((7 - i) * 8 + x, kind, usize::from(c.is_ascii_lowercase()));
                x += 1;
            }
            if x != 8 {
                return Err("A row of a chess position has 8 squares".into());
            }
        }
        if (0..2).any(|side| (new.sides[side] & new.kinds[KING]).count_ones() != 1) {
            return Err("Each side has one king".into());
        }
        if parts.next() == Some("b") {
            new.turn = 1;
            new.key ^= KEYS[KEY_TURN];
        }
        let may = parts.next().unwrap_or("-");
        for (i, (letter, king, rook)) in [('K', 4, 7), ('Q', 4, 0), ('k', 60, 63), ('q', 60, 56)].into_iter().enumerate() {
            let there = |at: usize, kind: usize| usize::from(new.on[at]) == kind && new.sides[i / 2] >> at & 1 == 1;
            if may.contains(letter) && there(king, KING) && there(rook, ROOK) {
                new.castle |= 1 << i;
            }
        }
        new.key ^= KEYS[KEY_CASTLE + usize::from(new.castle)];
        if let Some(at) = parts.next().and_then(read_square) {
            new.set_passed(at);
        }
        new.quiet = parts.next().and_then(|v| v.parse().ok()).unwrap_or(0);
        new.number = parts.next().and_then(|v| v.parse().ok()).unwrap_or(1);
        if new.hits(new.king(1 - new.turn), new.turn) {
            return Err("The side that just moved can't be in check".into());
        }
        Ok(new)
    }

    pub fn write(&self) -> String {
        let mut text = String::new();
        for y in (0..8).rev() {
            let mut gap = 0;
            for x in 0..8 {
                match self.letter(y * 8 + x) {
                    Some(c) => {
                        if gap > 0 {
                            let _ = write!(text, "{gap}");
                        }
                        gap = 0;
                        text.push(c);
                    }
                    None => gap += 1,
                }
            }
            if gap > 0 {
                let _ = write!(text, "{gap}");
            }
            if y > 0 {
                text.push('/');
            }
        }
        let castle: String = "KQkq".chars().enumerate().filter(|(i, _)| self.castle >> i & 1 == 1).map(|(_, c)| c).collect();
        let passed = if self.passed == NONE { "-".into() } else { square_name(self.passed.into()) };
        let _ = write!(text, " {} {} {passed} {} {}", if self.turn == 0 { "w" } else { "b" }, if castle.is_empty() { "-" } else { &castle }, self.quiet, self.number);
        text
    }

    /// 0 for the side that begins, and 1 for the other.
    pub fn turn(&self) -> usize {
        self.turn
    }

    /// The piece on a square, with a capital letter for the side that begins.
    pub fn letter(&self, at: usize) -> Option<char> {
        KINDS.get(usize::from(self.on[at])).map(|c| if self.sides[0] >> at & 1 == 1 { c.to_ascii_uppercase() } else { *c })
    }

    fn put(&mut self, at: usize, kind: usize, side: usize) {
        self.kinds[kind] |= 1 << at;
        self.sides[side] |= 1 << at;
        self.on[at] = kind as u8;
        self.key ^= KEYS[(side * 6 + kind) * 64 + at];
    }
    fn lift(&mut self, at: usize, kind: usize, side: usize) {
        self.kinds[kind] ^= 1 << at;
        self.sides[side] ^= 1 << at;
        self.on[at] = 6;
        self.key ^= KEYS[(side * 6 + kind) * 64 + at];
    }

    /// Remembers that a pawn passed over a square, when a pawn stands beside it to take it there.
    fn set_passed(&mut self, at: usize) {
        let ours = self.kinds[PAWN] & self.sides[self.turn];
        if pawns_hit(ours, self.turn) >> at & 1 == 1 && self.on[at] == 6 {
            self.passed = at as u8;
            self.key ^= KEYS[KEY_PASSED + at % 8];
        }
    }

    fn king(&self, side: usize) -> usize {
        (self.kinds[KING] & self.sides[side]).trailing_zeros() as usize
    }

    /// Whether a side attacks a square.
    fn hits(&self, at: usize, side: usize) -> bool {
        let full = self.sides[0] | self.sides[1];
        let own = self.sides[side];
        pawns_hit(1 << at, 1 - side) & own & self.kinds[PAWN] != 0
            || KNIGHTS[at] & own & self.kinds[KNIGHT] != 0
            || KINGS[at] & own & self.kinds[KING] != 0
            || slanted(at, full) & own & (self.kinds[BISHOP] | self.kinds[QUEEN]) != 0
            || straight(at, full) & own & (self.kinds[ROOK] | self.kinds[QUEEN]) != 0
    }

    pub fn is_check(&self) -> bool {
        self.hits(self.king(self.turn), 1 - self.turn)
    }

    /// The position after a move, which may leave the king attacked.
    fn after(&self, step: Move) -> Self {
        let mut new = *self;
        let (from, to, side) = (step.from(), step.to(), self.turn);
        let kind = usize::from(self.on[from]);
        if new.passed != NONE {
            new.key ^= KEYS[KEY_PASSED + usize::from(new.passed) % 8];
        }
        new.passed = NONE;
        new.quiet += 1;
        new.number += side as u16;
        if self.on[to] < 6 {
            new.lift(to, self.on[to].into(), 1 - side);
            new.quiet = 0;
        }
        new.lift(from, kind, side);
        new.put(to, if step.becomes() > 0 { step.becomes() } else { kind }, side);
        new.turn = 1 - side;
        new.key ^= KEYS[KEY_TURN];
        if kind == PAWN {
            new.quiet = 0;
            if to == usize::from(self.passed) {
                new.lift(to ^ 8, PAWN, 1 - side);
            } else if from.abs_diff(to) == 16 {
                new.set_passed(usize::midpoint(from, to));
            }
        } else if kind == KING && from.abs_diff(to) == 2 {
            let (rook, beside) = if to > from { (to + 1, to - 1) } else { (to - 2, to + 1) };
            new.lift(rook, ROOK, side);
            new.put(beside, ROOK, side);
        }
        let mut lost = 0;
        for at in [from, to] {
            lost |= match at { 4 => 3, 60 => 12, 7 => 1, 0 => 2, 63 => 4, 56 => 8, _ => 0 };
        }
        if new.castle & lost != 0 {
            new.key ^= KEYS[KEY_CASTLE + usize::from(new.castle)];
            new.castle &= !lost;
            new.key ^= KEYS[KEY_CASTLE + usize::from(new.castle)];
        }
        new
    }

    /// The same, or `None` when it would leave the king attacked.
    fn try_move(&self, step: Move) -> Option<Self> {
        let new = self.after(step);
        (!new.hits(new.king(self.turn), new.turn)).then_some(new)
    }

    /// Every way the pieces go, whether or not it leaves the king attacked. Only what takes something or becomes a queen,
    /// when `loud`.
    fn ways(&self, loud: bool, out: &mut Vec<Move>) {
        let (own, other) = (self.sides[self.turn], self.sides[1 - self.turn]);
        let full = own | other;
        let to = if loud { other } else { !own };
        let mut go = |from: usize, set: u64| each(set & to, |to| out.push(Move::new(from, to, 0)));
        each(own & self.kinds[KNIGHT], |at| go(at, KNIGHTS[at]));
        each(own & (self.kinds[BISHOP] | self.kinds[QUEEN]), |at| go(at, slanted(at, full)));
        each(own & (self.kinds[ROOK] | self.kinds[QUEEN]), |at| go(at, straight(at, full)));
        each(own & self.kinds[KING], |at| go(at, KINGS[at]));
        let mut pawn = |from: usize, to: usize| {
            if to < 8 || to > 55 {
                for kind in [QUEEN, KNIGHT, ROOK, BISHOP] {
                    if !loud || kind == QUEEN {
                        out.push(Move::new(from, to, kind));
                    }
                }
            } else {
                out.push(Move::new(from, to, 0));
            }
        };
        let passed = if self.passed == NONE { 0 } else { 1 << self.passed };
        each(own & self.kinds[PAWN], |at| {
            each(pawns_hit(1 << at, self.turn) & (other | passed), |to| pawn(at, to));
            let (next, last, home) = if self.turn == 0 { (at + 8, 6, 1) } else { (at - 8, 1, 6) };
            if full >> next & 1 == 0 && (!loud || at / 8 == last) {
                pawn(at, next);
                let far = if self.turn == 0 { at + 16 } else { at.wrapping_sub(16) };
                if at / 8 == home && full >> far & 1 == 0 {
                    pawn(at, far);
                }
            }
        });
        if !loud {
            let home = self.turn * 56;
            let may = self.castle >> (self.turn * 2);
            let open = |set: u64| full & (set << home) == 0;
            let safe = |squares: [usize; 3]| squares.iter().all(|at| !self.hits(home + at, 1 - self.turn));
            if may & 1 == 1 && open(0x60) && safe([4, 5, 6]) {
                out.push(Move::new(home + 4, home + 6, 0));
            }
            if may & 2 == 2 && open(0x0E) && safe([4, 3, 2]) {
                out.push(Move::new(home + 4, home + 2, 0));
            }
        }
    }

    /// Every move the rules allow.
    pub fn moves(&self) -> Vec<Move> {
        let mut all = Vec::with_capacity(48);
        self.ways(false, &mut all);
        all.retain(|step| self.try_move(*step).is_some());
        all
    }

    /// Plays a move the rules allow.
    pub fn play(&self, step: Move) -> Option<Self> {
        let mut new = self.moves().contains(&step).then(|| self.after(step))?;
        // (A pawn can only be taken in passing when that doesn't leave the king attacked, which matters to whether a
        // position came before)
        if new.passed != NONE && !new.moves().iter().any(|m| m.to() == usize::from(new.passed) && usize::from(new.on[m.from()]) == PAWN) {
            new.key ^= KEYS[KEY_PASSED + usize::from(new.passed) % 8];
            new.passed = NONE;
        }
        Some(new)
    }

    /// Reads a move, such as `e2e4`.
    pub fn read_move(&self, text: &str) -> Option<Move> {
        let from = read_square(text.get(0..2)?)?;
        let to = read_square(text.get(2..4)?)?;
        let becomes = match text.get(4..5) {
            Some(letter) => KINDS[1..5].iter().position(|k| letter.starts_with(*k))? + 1,
            None => 0,
        };
        let step = Move::new(from, to, becomes);
        self.moves().contains(&step).then_some(step)
    }

    /// Whether too few pieces are left for either side to ever win.
    fn is_too_few(&self) -> bool {
        if self.kinds[PAWN] | self.kinds[ROOK] | self.kinds[QUEEN] != 0 {
            return false;
        }
        let small = self.kinds[KNIGHT] | self.kinds[BISHOP];
        const LIGHT: u64 = 0x55AA_55AA_55AA_55AA;
        small.count_ones() < 2 || (self.kinds[KNIGHT] == 0 && (small & LIGHT == 0 || small & !LIGHT == 0))
    }

    /// The square of what a move takes.
    fn taken_at(&self, step: Move) -> Option<usize> {
        if self.on[step.to()] < 6 {
            Some(step.to())
        } else if usize::from(self.on[step.from()]) == PAWN && step.to() == usize::from(self.passed) {
            Some(step.to() ^ 8)
        } else {
            None
        }
    }

    /// A move as players write it, such as `Nxe5+`.
    pub fn name(&self, step: Move) -> String {
        let kind = usize::from(self.on[step.from()]);
        let after = self.after(step);
        let mut text = String::new();
        if kind == KING && step.from().abs_diff(step.to()) == 2 {
            text = if step.to() > step.from() { "O-O" } else { "O-O-O" }.into();
        } else {
            let takes = self.taken_at(step).is_some();
            if kind == PAWN {
                if takes {
                    text.push(char::from(b'a' + (step.from() % 8) as u8));
                }
            } else {
                text.push(KINDS[kind].to_ascii_uppercase());
                let others: Vec<usize> = self.moves().iter().filter(|m| m.to() == step.to() && m.from() != step.from() && usize::from(self.on[m.from()]) == kind).map(|m| m.from()).collect();
                if !others.is_empty() {
                    let (x, y) = (step.from() % 8, step.from() / 8);
                    let name = square_name(step.from());
                    let (same_x, same_y) = (others.iter().any(|o| o % 8 == x), others.iter().any(|o| o / 8 == y));
                    text.push_str(if !same_x { &name[..1] } else if !same_y { &name[1..] } else { &name });
                }
            }
            if takes {
                text.push('x');
            }
            text.push_str(&square_name(step.to()));
            if let Some(letter) = step.letter() {
                text.push('=');
                text.push(letter.to_ascii_uppercase());
            }
        }
        if after.is_check() {
            text.push(if after.moves().is_empty() { '#' } else { '+' });
        }
        text
    }

    /// How many positions there are so many moves on, which proves the rules against known numbers.
    pub fn count(&self, deep: u32) -> u64 {
        if deep == 0 {
            return 1;
        }
        let mut all = Vec::with_capacity(48);
        self.ways(false, &mut all);
        all.into_iter().filter_map(|step| self.try_move(step)).map(|next| next.count(deep - 1)).sum()
    }
}

/// A game from its first position, for what depends on what was played before.
#[derive(Clone, Debug)]
pub struct Game {
    pub now: Position,
    pub moves: Vec<Move>,
    /// Each position, by its number, from the first to the one now.
    keys: Vec<u64>,
}

impl Game {
    pub fn new(from: Position) -> Self {
        Self { now: from, moves: Vec::new(), keys: vec![from.key] }
    }

    /// A game from its first position (empty for the usual one) and its moves, one after another in one text.
    pub fn read(from: &str, moves: &str) -> Result<Self, String> {
        let mut game = Self::new(Position::read(if from.is_empty() { START } else { from })?);
        for text in moves.split_whitespace() {
            let step = game.now.read_move(text).ok_or_else(|| format!("{text} can't be played there"))?;
            game.play(step);
        }
        Ok(game)
    }

    pub fn play(&mut self, step: Move) -> bool {
        let Some(next) = self.now.play(step) else { return false };
        self.now = next;
        self.moves.push(step);
        self.keys.push(next.key);
        true
    }

    /// How it ended, if it did.
    pub fn end(&self) -> Option<End> {
        if self.now.moves().is_empty() {
            return Some(if self.now.is_check() { End::Mate } else { End::Stalemate });
        }
        if self.now.is_too_few() {
            Some(End::Few)
        } else if self.keys.iter().filter(|k| **k == self.now.key).count() > 2 {
            Some(End::Three)
        } else if self.now.quiet >= 100 {
            Some(End::Fifty)
        } else {
            None
        }
    }
}

/* ---- What a position is worth ---- */

/// What a player likes, each 100 for as much as it's worth.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Taste {
    /// Being near the other king, and open lines to it.
    pub attack: i32,
    /// Pawns that march on.
    pub pawns: i32,
    /// Its own king kept safe behind pawns.
    pub safety: i32,
}

impl Default for Taste {
    fn default() -> Self {
        Self { attack: 100, pawns: 100, safety: 100 }
    }
}

/// What each kind is worth, in hundredths of a pawn, with all the pieces there and near the end.
const WORTH: [[i32; 2]; 6] = [[88, 112], [325, 300], [338, 318], [480, 535], [980, 975], [0, 0]];
/// How much of a full board each kind stands for.
const PHASE: [i32; 6] = [0, 1, 1, 2, 4, 0];

/// What a kind is worth on a square, seen from its own side, with all the pieces there and near the end.
const PLACES: [[[i16; 2]; 64]; 6] = {
    let mut all = [[[0; 2]; 64]; 6];
    let mut at = 0;
    while at < 64 {
        let (x, y) = (at % 8, at / 8);
        // How near the middle: 0 at the edge, 3 in the middle
        let (cx, cy) = (if x < 4 { x } else { 7 - x }, if y < 4 { y } else { 7 - y });
        let mid = cx + cy;
        let small = if cx < cy { cx } else { cy };
        // Pawns: hold the middle, and go on when the board is empty
        let step = y as i16 - 1;
        let middle = cx as i16 - 1;
        all[PAWN][at] = [if step < 0 { 0 } else { middle * (if y == 3 { 11 } else if y == 2 || y == 4 { 6 } else { 2 }) + step * 3 - (if y == 1 && cx == 3 { 14 } else { 0 }) - (if cx == 2 && y == 2 && x < 4 { 0 } else if x == 5 && y == 2 { 12 } else { 0 }) }, if step < 0 { 0 } else { step * step * 3 + step * 2 }];
        all[KNIGHT][at] = [mid as i16 * 11 - 40 + (if y > 2 && y < 6 { 8 } else { 0 }) - (if y == 0 { 8 } else { 0 }), mid as i16 * 9 - 32];
        all[BISHOP][at] = [small as i16 * 9 - 8 + (if (x == 1 || x == 6) && y == 1 { 14 } else { 0 }) - (if y == 0 { 10 } else { 0 }), mid as i16 * 4 - 14];
        all[ROOK][at] = [cx as i16 * 4 - 6 + (if y == 6 { 18 } else { 0 }), if y == 6 { 14 } else { 0 }];
        all[QUEEN][at] = [mid as i16 * 2 - 6 - (if y > 2 && y < 5 { 4 } else { 0 }), mid as i16 * 7 - 22];
        all[KING][at] = [if y == 0 { if x == 6 || x == 1 || x == 2 { 28 } else if x == 7 || x == 0 { 18 } else { -6 } } else if y == 1 { -14 } else { -30 - y as i16 * 6 }, mid as i16 * 11 - 36];
        at += 1;
    }
    all
};

/// Whether so few pieces are left that only pawns could win.
fn is_drawish(p: &Position, side: usize) -> bool {
    let own = p.sides[side];
    let small = (own & (p.kinds[KNIGHT] | p.kinds[BISHOP])).count_ones();
    own & (p.kinds[PAWN] | p.kinds[ROOK] | p.kinds[QUEEN]) == 0 && (small < 2 || own & p.kinds[BISHOP] == 0)
}

/// What a position is worth to the side whose turn it is.
pub fn worth(p: &Position, taste: Taste) -> i32 {
    let full = p.sides[0] | p.sides[1];
    let kings = [p.king(0), p.king(1)];
    let pawns = [p.kinds[PAWN] & p.sides[0], p.kinds[PAWN] & p.sides[1]];
    let hit = [pawns_hit(pawns[0], 0), pawns_hit(pawns[1], 1)];
    let mut sums = [[0i32; 2]; 2];
    let mut phase = 0;
    for side in 0..2 {
        let own = p.sides[side];
        let [mut early, mut late] = [0i32; 2];
        let ring = KINGS[kings[1 - side]] | 1 << kings[1 - side];
        let (mut attackers, mut heat) = (0, 0);
        // (Squares worth going to: not taken by its own pawns, nor watched by the other's)
        let free = !(hit[1 - side] | pawns[side]);
        for kind in 0..6 {
            each(own & p.kinds[kind], |at| {
                let seen = if side == 0 { at } else { at ^ 56 };
                let place = PLACES[kind][seen];
                early += WORTH[kind][0] + i32::from(place[0]);
                late += WORTH[kind][1] + i32::from(place[1]);
                phase += PHASE[kind];
                let goes = match kind {
                    KNIGHT => KNIGHTS[at],
                    BISHOP => slanted(at, full),
                    ROOK => straight(at, full),
                    QUEEN => slanted(at, full) | straight(at, full),
                    _ => 0,
                };
                let many = (goes & free).count_ones() as i32;
                match kind {
                    PAWN => {
                        let x = at % 8;
                        let column = COLUMN_A << x;
                        let beside = (if x > 0 { column >> 1 } else { 0 }) | (if x < 7 { column << 1 } else { 0 });
                        // What lies ahead of it
                        let ahead = if side == 0 { u64::MAX.checked_shl(at as u32 / 8 * 8 + 8).unwrap_or(0) } else { !(u64::MAX << (at / 8 * 8)) };
                        if pawns[side] & beside == 0 {
                            early -= 10;
                            late -= 14;
                        }
                        if pawns[side] & column & ahead != 0 {
                            early -= 8;
                            late -= 18;
                        }
                        if pawns[1 - side] & (column | beside) & ahead == 0 && pawns[side] & column & ahead == 0 {
                            let y = (seen / 8) as i32;
                            let next = if side == 0 { at + 8 } else { at - 8 };
                            let near = |k: usize| (k % 8).abs_diff(next % 8).max((k / 8).abs_diff(next / 8)) as i32;
                            early += y * y * 2 * taste.pawns / 100;
                            late += (y * y * 5 + if y > 3 { near(kings[1 - side]) * 6 * (y - 2) / 2 - near(kings[side]) * 3 * (y - 2) / 2 } else { 0 } - if full >> next & 1 == 1 { y * y * 2 } else { 0 }) * taste.pawns / 100;
                            if hit[side] >> at & 1 == 1 {
                                late += y * 6;
                            }
                        }
                    }
                    KNIGHT => {
                        early += many * 4 - 16;
                        late += many * 4 - 16;
                        // (Settled where no pawn can chase it)
                        if hit[side] >> at & 1 == 1 && (3..6).contains(&(seen / 8)) {
                            early += 16;
                            late += 8;
                        }
                    }
                    BISHOP => {
                        early += many * 5 - 30;
                        late += many * 5 - 30;
                    }
                    ROOK => {
                        early += many * 2 - 14;
                        late += many * 4 - 28;
                        let column = COLUMN_A << (at % 8);
                        if pawns[side] & column == 0 {
                            early += if pawns[1 - side] & column == 0 { 26 } else { 12 };
                            late += 8;
                        }
                    }
                    QUEEN => {
                        early += many - 12;
                        late += many * 3 - 36;
                    }
                    _ => {}
                }
                let near = (goes & ring).count_ones() as i32;
                if near > 0 {
                    attackers += 1;
                    heat += near * [0, 9, 8, 14, 22, 0][kind];
                }
            });
        }
        if (own & p.kinds[BISHOP]).count_ones() > 1 {
            early += 28;
            late += 46;
        }
        if attackers > 1 {
            early += heat * attackers.min(5) / 3 * taste.attack / 100;
        }
        // Its own king: pawns in front of it, and no open columns beside it
        let king = kings[side];
        let (x, y) = (king % 8, if side == 0 { king / 8 } else { 7 - king / 8 });
        if y < 2 && !(3..5).contains(&x) {
            let mut safe = 0;
            for column in x.saturating_sub(1)..=(x + 1).min(7) {
                let there = pawns[side] & (COLUMN_A << column);
                let near = if side == 0 { there & 0x00FF_FF00 } else { there & 0x00FF_FF00_0000_0000 };
                safe += if near != 0 { 9 } else if there == 0 { -22 } else { -8 };
            }
            early += safe * taste.safety / 100;
        } else {
            early -= 14 * taste.safety / 100;
        }
        sums[side] = [early, late];
    }
    let phase = phase.min(24);
    let part = |side: usize| sums[side][0] * phase + sums[side][1] * (24 - phase);
    let mut sum = (part(p.turn) - part(1 - p.turn)) / 24;
    let ahead = if sum > 0 { p.turn } else { 1 - p.turn };
    if is_drawish(p, ahead) {
        sum /= 16;
    } else if phase < 10 {
        // With only a king left, drive it to the edge
        let other = 1 - ahead;
        if (p.sides[other] & !p.kinds[KING]).count_ones() == 0 {
            let (a, b) = (kings[ahead], kings[other]);
            let edge = |v: usize| v.min(7 - v) as i32;
            let mut push = (6 - edge(b % 8) - edge(b / 8)) * 24 + (14 - ((a % 8).abs_diff(b % 8) + (a / 8).abs_diff(b / 8)) as i32) * 9;
            // (With a knight and a bishop, to a corner of the bishop's color)
            if p.kinds[PAWN] | p.kinds[ROOK] | p.kinds[QUEEN] == 0 && p.kinds[KNIGHT] != 0 {
                let light = p.kinds[BISHOP] & 0x55AA_55AA_55AA_55AA != 0;
                let (x, y) = ((b % 8) as i32, (b / 8) as i32);
                let far = if light { (x + 7 - y).min(7 - x + y) } else { (x + y).min(14 - x - y) };
                push += (7 - far) * 40;
            }
            sum += if ahead == p.turn { push } else { -push };
        }
    }
    sum + 10
}

/* ---- Thinking ---- */

/// More than any position is worth, and what a win is, less the moves until it.
const MOST: i32 = 32_000;
pub const WIN: i32 = 30_000;
const DEEPEST: usize = 64;

#[derive(Clone, Copy, Default)]
struct Known {
    key: u32,
    step: Move,
    worth: i16,
    deep: i8,
    /// 1 for exactly this, 2 for at least, and 3 for at most.
    how: u8,
}

/// How a child is being looked at.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Glance {
    /// Whether it's worth something even with a move given away.
    Pass,
    /// Quickly, less deep, to see whether it's worth a proper look.
    Quick,
    /// Only whether it beats the best so far.
    Beats,
    Whole,
}

/// One position on the way to the one being looked at.
struct Place {
    at: Position,
    steps: Vec<(i32, Move)>,
    next: usize,
    /// How many of its moves were allowed.
    tried: i32,
    low: i32,
    high: i32,
    began: i32,
    best: i32,
    found: Move,
    deep: i32,
    check: bool,
    glance: Glance,
    /// The move being looked at, and where it leads.
    step: Move,
    child: Position,
    child_deep: i32,
    likes: i32,
}

enum Task {
    Look { at: Position, deep: i32, low: i32, high: i32, may_pass: bool },
    Back(i32),
}

/// How a player thinks.
#[derive(Clone, Copy, Debug)]
pub struct Mind {
    /// The most positions it looks at.
    pub most: u64,
    /// The most moves it looks ahead.
    pub deep: i32,
    /// How far from the best a move may be and still be played, in hundredths of a pawn.
    pub loose: i32,
    /// How often, in a hundred, it plays the first thing it sees.
    pub slips: u32,
    pub taste: Taste,
}

/// A move at the first position, with what it's known to be worth.
#[derive(Clone, Copy, Debug)]
struct First {
    step: Move,
    worth: i32,
    /// What it was worth the last time all of them were looked at.
    before: i32,
}

/// A player's thinking, which can stop at any moment and go on later.
pub struct Thought {
    mind: Mind,
    at: Position,
    /// The positions played so far, since a repeated one is a draw.
    keys: Vec<u64>,
    path: Vec<u64>,
    known: Vec<Known>,
    calm: [[Move; 2]; DEEPEST + 2],
    liked: Box<[[i32; 64]; 384]>,
    places: Vec<Place>,
    task: Option<Task>,
    firsts: Vec<First>,
    /// Which first move is being looked at, how, and how deep all of them are.
    first: usize,
    glance: Glance,
    deep: i32,
    best: i32,
    /// How many positions it has looked at.
    pub count: u64,
    done: bool,
    /// How deep it got through all moves.
    pub reached: i32,
}

fn slot(key: u64, many: usize) -> usize {
    (key >> 32) as usize & (many - 1)
}

impl Thought {
    pub fn new(game: &Game, mind: Mind) -> Self {
        let mut firsts: Vec<First> = game.now.moves().into_iter().map(|step| First { step, worth: -MOST, before: -MOST }).collect();
        let done = firsts.is_empty();
        firsts.sort_by_key(|f| -loud(&game.now, f.step));
        let size = (mind.most as usize / 2).next_power_of_two().clamp(1 << 10, 1 << 17);
        Self {
            mind,
            at: game.now,
            keys: game.keys[game.keys.len().saturating_sub(usize::from(game.now.quiet) + 1)..].to_vec(),
            path: Vec::new(),
            known: vec![Known::default(); size],
            calm: [[Move::default(); 2]; DEEPEST + 2],
            liked: vec![[0; 64]; 384].into_boxed_slice().try_into().unwrap_or_else(|_| unreachable!("it's as long as it says")),
            places: Vec::new(),
            task: None,
            firsts,
            first: 0,
            glance: Glance::Whole,
            deep: 1,
            best: -MOST,
            count: 0,
            done,
            reached: 0,
        }
    }

    pub fn is_done(&self) -> bool {
        self.done
    }

    /// How far along it is, from 0 to 1.
    pub fn part(&self) -> f32 {
        if self.done { 1.0 } else { (self.count as f32 / self.mind.most as f32).min(1.0) }
    }

    /// Looks at so many more positions. True once it's done.
    pub fn go(&mut self, more: u64) -> bool {
        let stop = self.count + more;
        while !self.done && self.count < stop {
            if self.count >= self.mind.most && self.reached > 0 {
                self.done = true;
                break;
            }
            self.advance();
        }
        self.done
    }

    fn advance(&mut self) {
        match self.task.take() {
            None => self.begin_first(),
            Some(Task::Look { at, deep, low, high, may_pass }) => self.look(at, deep, low, high, may_pass),
            Some(Task::Back(worth)) => {
                if self.places.is_empty() { self.end_first(-worth) } else { self.back(-worth) }
            }
        }
    }

    /// The worst a first move can be and still be of interest.
    fn floor(&self) -> i32 {
        if self.best <= -MOST { -MOST } else { self.best - self.mind.loose }
    }

    fn begin_first(&mut self) {
        let Some(first) = self.firsts.get(self.first) else {
            // All were looked at, so look deeper, the best first
            self.reached = self.deep;
            for f in &mut self.firsts {
                f.before = f.worth;
            }
            self.firsts.sort_by_key(|f| -f.worth);
            self.deep += 1;
            // (There's nothing more to find with one move, or once a win is sure)
            if self.deep > self.mind.deep || self.firsts.len() == 1 || self.best.abs() > WIN - self.deep || self.deep as usize >= DEEPEST {
                self.done = true;
            }
            (self.first, self.best) = (0, -MOST);
            return;
        };
        let next = self.at.after(first.step);
        self.glance = if self.first == 0 || self.mind.loose > 0 { Glance::Whole } else { Glance::Beats };
        self.first_task(next);
    }

    fn first_task(&mut self, at: Position) {
        let low = self.floor();
        let high = if self.glance == Glance::Beats { low + 1 } else { MOST };
        self.path.clear();
        self.path.push(self.at.key);
        self.task = Some(Task::Look { at, deep: self.deep - 1, low: -high, high: -low, may_pass: true });
    }

    fn end_first(&mut self, worth: i32) {
        if self.glance == Glance::Beats && worth > self.floor() {
            self.glance = Glance::Whole;
            let next = self.at.after(self.firsts[self.first].step);
            self.first_task(next);
            return;
        }
        // (One that isn't of interest is only known to be worse than that)
        self.firsts[self.first].worth = if worth <= self.floor() { worth.min(self.floor()) - 1 } else { worth };
        self.best = self.best.max(worth);
        self.first += 1;
    }

    /// The moves it could play, the best first, each with what it's worth.
    pub fn found(&self) -> Vec<(Move, i32)> {
        // (When it ran out of time halfway through them, only those it got to count, and the best of last time is the first)
        let mut all: Vec<(Move, i32)> = if self.first > 0 && self.first < self.firsts.len() {
            let seen = &self.firsts[..self.first];
            seen.iter().map(|f| (f.step, f.worth)).chain(self.firsts[self.first..].iter().map(|f| (f.step, -MOST))).collect()
        } else {
            self.firsts.iter().map(|f| (f.step, f.before)).collect()
        };
        all.sort_by_key(|f| -f.1);
        all
    }

    /// The move it plays. `luck` gives a number below the one it's given.
    pub fn choose(&self, mut luck: impl FnMut(usize) -> usize) -> Option<(Move, i32)> {
        let all = self.found();
        let best = *all.first()?;
        // (Nobody misses a win in one)
        if self.mind.loose == 0 || best.1 >= WIN - 1 {
            return Some(best);
        }
        if luck(100) < self.mind.slips as usize {
            return Some(all[luck(all.len())]);
        }
        // The better a move is, the likelier it's played
        let near: Vec<(Move, i32, usize)> = all.iter().filter(|f| best.1 - f.1 < self.mind.loose).map(|f| (f.0, f.1, (self.mind.loose - (best.1 - f.1)) as usize)).collect();
        let mut left = luck(near.iter().map(|n| n.2).sum::<usize>().max(1));
        for (step, worth, share) in near {
            if left < share {
                return Some((step, worth));
            }
            left -= share;
        }
        Some(best)
    }

    fn is_repeated(&self, at: &Position) -> bool {
        at.quiet >= 100 || self.path.iter().rev().take(at.quiet.into()).chain(self.keys.iter()).any(|k| *k == at.key)
    }

    fn look(&mut self, at: Position, deep: i32, low: i32, high: i32, may_pass: bool) {
        self.count += 1;
        let far = self.path.len() as i32;
        if self.is_repeated(&at) || at.is_too_few() {
            self.task = Some(Task::Back(0));
            return;
        }
        let check = at.is_check();
        let deep = if check { deep + 1 } else { deep };
        if deep <= 0 || far as usize >= DEEPEST {
            let worth = self.settle(&at, low, high, 0);
            self.task = Some(Task::Back(worth));
            return;
        }
        // (A win sooner than this is already known)
        let (low, high) = (low.max(-WIN + far), high.min(WIN - far - 1));
        if low >= high {
            self.task = Some(Task::Back(low));
            return;
        }
        let known = self.known[slot(at.key, self.known.len())];
        let mut hint = Move::default();
        if known.how > 0 && known.key == at.key as u32 {
            hint = known.step;
            let worth = i32::from(known.worth);
            let worth = if worth > WIN - 200 { worth - far } else if worth < -WIN + 200 { worth + far } else { worth };
            if i32::from(known.deep) >= deep && high - low == 1 && (known.how == 1 || (known.how == 2 && worth >= high) || (known.how == 3 && worth <= low)) {
                self.task = Some(Task::Back(worth));
                return;
            }
        }
        let likes = if check { -MOST } else { worth(&at, self.mind.taste) };
        let narrow = high - low == 1;
        if narrow && !check && high.abs() < WIN - 200 {
            // So far ahead that nothing nearby changes it
            if deep <= 3 && likes - 90 * deep >= high {
                self.task = Some(Task::Back(likes));
                return;
            }
            let pieces = at.sides[at.turn] & !(at.kinds[PAWN] | at.kinds[KING]);
            if may_pass && deep >= 3 && likes >= high && pieces != 0 {
                let mut next = at;
                next.turn = 1 - at.turn;
                next.key ^= KEYS[KEY_TURN];
                if next.passed != NONE {
                    next.key ^= KEYS[KEY_PASSED + usize::from(next.passed) % 8];
                    next.passed = NONE;
                }
                // (So nothing before it counts as repeated)
                next.quiet = 0;
                self.places.push(Place { at, steps: Vec::new(), next: 0, tried: 0, low, high, began: low, best: -MOST, found: hint, deep, check, glance: Glance::Pass, step: Move::default(), child: next, child_deep: deep - 3 - deep / 4, likes });
                self.path.push(at.key);
                self.task = Some(Task::Look { at: next, deep: deep - 3 - deep / 4, low: -high, high: -high + 1, may_pass: false });
                return;
            }
        }
        self.places.push(Place { at, steps: Vec::new(), next: 0, tried: 0, low, high, began: low, best: -MOST, found: hint, deep, check, glance: Glance::Whole, step: Move::default(), child: at, child_deep: 0, likes });
        self.path.push(at.key);
        self.list_steps();
        self.next_step();
    }

    /// Lists the moves of the last place, the likeliest first.
    fn list_steps(&mut self) {
        let far = self.places.len().min(DEEPEST + 1);
        let Some(place) = self.places.last_mut() else { return };
        let hint = std::mem::take(&mut place.found);
        let mut steps = Vec::with_capacity(48);
        place.at.ways(false, &mut steps);
        let calm = self.calm[far];
        place.steps = steps
            .into_iter()
            .map(|step| {
                let rank = if step == hint {
                    2_000_000
                } else {
                    match loud(&place.at, step) {
                        0 if step == calm[0] => 900_000,
                        0 if step == calm[1] => 899_999,
                        0 => self.liked[likes_of(&place.at, step)][step.to()],
                        much => 1_000_000 + much,
                    }
                };
                (rank, step)
            })
            .collect();
    }

    fn next_step(&mut self) {
        let Some(place) = self.places.last_mut() else { return };
        while place.next < place.steps.len() {
            let from = place.next;
            let best = (from..place.steps.len()).max_by_key(|&i| place.steps[i].0).unwrap_or(from);
            place.steps.swap(from, best);
            let (rank, step) = place.steps[from];
            place.next += 1;
            let calm = rank < 1_000_000;
            let narrow = place.high - place.low == 1;
            if calm && place.best > -WIN + 200 && !place.check && narrow {
                // The rest are unlikely to matter this near the end of its thinking
                if place.deep <= 4 && place.tried > 4 + place.deep * place.deep * 2 {
                    continue;
                }
                if place.deep <= 3 && place.likes + 110 * place.deep + 60 <= place.low {
                    continue;
                }
            }
            let Some(next) = place.at.try_move(step) else { continue };
            place.tried += 1;
            (place.step, place.child) = (step, next);
            let mut less = 0;
            if calm && place.deep >= 3 && place.tried > 3 && !place.check {
                less = 1 + i32::from(place.tried > 10) + i32::from(place.deep > 6 && place.tried > 18) - i32::from(!narrow) - i32::from(rank > 800_000);
                if next.is_check() {
                    less = 0;
                }
            }
            place.child_deep = place.deep - 1;
            place.glance = if place.tried == 1 { Glance::Whole } else if less > 0 { Glance::Quick } else { Glance::Beats };
            let (low, high) = if place.tried == 1 { (place.low, place.high) } else { (place.low, place.low + 1) };
            self.task = Some(Task::Look { at: next, deep: place.child_deep - less.max(0), low: -high, high: -low, may_pass: true });
            return;
        }
        let far = self.path.len() as i32 - 1;
        let worth = if place.tried == 0 { if place.check { -WIN + far } else { 0 } } else { place.best };
        self.leave(worth);
    }

    /// Something was found out about the child being looked at.
    fn back(&mut self, worth: i32) {
        let far = self.places.len().min(DEEPEST + 1);
        let Some(place) = self.places.last_mut() else { return };
        match place.glance {
            Glance::Pass => {
                if worth >= place.high && worth < WIN - 200 {
                    let high = place.high;
                    self.places.pop();
                    self.path.pop();
                    self.task = Some(Task::Back(high));
                } else {
                    self.list_steps();
                    self.next_step();
                }
                return;
            }
            Glance::Quick if worth > place.low => {
                place.glance = Glance::Beats;
                self.task = Some(Task::Look { at: place.child, deep: place.child_deep, low: -place.low - 1, high: -place.low, may_pass: true });
                return;
            }
            Glance::Beats if worth > place.low && worth < place.high => {
                place.glance = Glance::Whole;
                self.task = Some(Task::Look { at: place.child, deep: place.child_deep, low: -place.high, high: -place.low, may_pass: true });
                return;
            }
            _ => {}
        }
        if worth > place.best {
            place.best = worth;
            if worth > place.low {
                (place.low, place.found) = (worth, place.step);
            }
        }
        if worth >= place.high {
            let step = place.step;
            if loud(&place.at, step) == 0 {
                let much = place.deep * place.deep;
                // What was tried before it was liked too much
                for &(rank, other) in &place.steps[..place.next - 1] {
                    if rank < 1_000_000 {
                        let likes = &mut self.liked[likes_of(&place.at, other)][other.to()];
                        *likes = (*likes - much).max(-400_000);
                    }
                }
                let likes = &mut self.liked[likes_of(&place.at, step)][step.to()];
                *likes = (*likes + much * 2).min(400_000);
                let calm = &mut self.calm[far];
                if calm[0] != step {
                    *calm = [step, calm[0]];
                }
            }
            self.leave(worth);
            return;
        }
        self.next_step();
    }

    /// Done with the last place: remembers what it's worth, and goes back to the one before.
    fn leave(&mut self, worth: i32) {
        self.path.pop();
        let far = self.path.len() as i32;
        if let Some(place) = self.places.pop() {
            let how = if worth >= place.high { 2 } else if worth <= place.began { 3 } else { 1 };
            let kept = if worth > WIN - 200 { worth + far } else if worth < -WIN + 200 { worth - far } else { worth };
            let many = self.known.len();
            self.known[slot(place.at.key, many)] = Known { key: place.at.key as u32, step: place.found, worth: kept as i16, deep: place.deep as i8, how };
        }
        self.task = Some(Task::Back(worth));
    }

    /// What a position is worth once everything that can be taken well has been.
    fn settle(&mut self, at: &Position, mut low: i32, high: i32, far: i32) -> i32 {
        self.count += 1;
        let check = far < 3 && at.is_check();
        let mut best = -WIN + self.path.len() as i32 + far;
        if !check {
            best = worth(at, self.mind.taste);
            if best >= high || far > 12 {
                return best;
            }
            low = low.max(best);
        }
        let still = best;
        let mut list = Vec::with_capacity(if check { 48 } else { 16 });
        at.ways(!check, &mut list);
        let mut steps: Vec<(i32, Move)> = list.into_iter().map(|step| (loud(at, step), step)).collect();
        for i in 0..steps.len() {
            let top = (i..steps.len()).max_by_key(|&k| steps[k].0).unwrap_or(i);
            steps.swap(i, top);
            let step = steps[i].1;
            if !check {
                let taken = at.taken_at(step).map_or(0, |at_| WORTH[usize::from(at.on[at_])][1]);
                // (Not worth it even so, or it loses more than it takes)
                if still + taken + 180 + if step.becomes() > 0 { 850 } else { 0 } <= low {
                    continue;
                }
                let own = WORTH[usize::from(at.on[step.from()])][0];
                if own > taken + 60 && step.becomes() == 0 && !at.gains(step, taken, own) {
                    continue;
                }
            }
            let Some(next) = at.try_move(step) else { continue };
            let worth = -self.settle(&next, -high, -low, far + 1);
            if worth > best {
                best = worth;
                low = low.max(worth);
                if worth >= high {
                    break;
                }
            }
        }
        best
    }
}

impl Position {
    /// Whether taking something with a piece worth more comes out even or better, once all who can have taken back.
    fn gains(&self, step: Move, taken: i32, own: i32) -> bool {
        let to = step.to();
        let mut full = (self.sides[0] | self.sides[1]) & !(1 << step.from());
        let slants = self.kinds[BISHOP] | self.kinds[QUEEN];
        let lines = self.kinds[ROOK] | self.kinds[QUEEN];
        let mut gone = 1u64 << step.from();
        let mut side = 1 - self.turn;
        let mut gain = [0; 34];
        gain[0] = taken;
        let mut on_it = own;
        let mut n = 0;
        loop {
            let around = pawns_hit(1 << to, 0) & self.kinds[PAWN] & self.sides[1]
                | pawns_hit(1 << to, 1) & self.kinds[PAWN] & self.sides[0]
                | KNIGHTS[to] & self.kinds[KNIGHT]
                | KINGS[to] & self.kinds[KING]
                | slanted(to, full) & slants
                | straight(to, full) & lines;
            let who = around & self.sides[side] & !gone;
            if who == 0 || n > 31 {
                break;
            }
            let kind = (0..6).find(|k| who & self.kinds[*k] != 0).unwrap_or(KING);
            let from = who & self.kinds[kind];
            let from = from & from.wrapping_neg();
            n += 1;
            gain[n] = on_it - gain[n - 1];
            on_it = if kind == KING { 20_000 } else { WORTH[kind][0] };
            gone |= from;
            full &= !from;
            side = 1 - side;
        }
        while n > 0 {
            gain[n - 1] = -gain[n].max(-gain[n - 1]);
            n -= 1;
        }
        gain[0] >= -20
    }
}

fn likes_of(at: &Position, step: Move) -> usize {
    (at.turn * 6 + usize::from(at.on[step.from()])) * 32 + step.from() / 2
}

/// How much a move takes or becomes, with little pieces taking big ones first. 0 when it does neither.
fn loud(at: &Position, step: Move) -> i32 {
    let taken = at.taken_at(step).map_or(0, |to| WORTH[usize::from(at.on[to])][1] * 16 - WORTH[usize::from(at.on[step.from()])][1] / 8 + 200);
    taken + if step.becomes() == QUEEN { 9_000 } else { i32::from(step.becomes() > 0) }
}

/* ---- Puzzles ---- */

impl Position {
    /// Whether the side whose turn it is can win with its next move, and how.
    pub fn mate_in_one(&self) -> Option<Move> {
        self.moves().into_iter().find(|step| {
            let next = self.after(*step);
            next.is_check() && next.moves().is_empty()
        })
    }

    /// Every first move that wins in two at the latest, whatever the other side does.
    pub fn mates_in_two(&self) -> Vec<Move> {
        self.moves()
            .into_iter()
            .filter(|step| {
                let next = self.after(*step);
                let replies = next.moves();
                if replies.is_empty() { next.is_check() } else { replies.iter().all(|reply| next.after(*reply).mate_in_one().is_some()) }
            })
            .collect()
    }
}

/* ---- For scripts ---- */

type Failure = Box<rhai::EvalAltResult>;

/// What the player who judges a finished game knows, and how much of it was looked at.
pub struct Judge {
    game: Game,
    at: usize,
    now: Option<Thought>,
    /// The best move at each position, and what it was worth to who had to move.
    found: Vec<(Option<Move>, i32)>,
}

const JUDGE: Mind = Mind { most: 7_000, deep: 8, loose: 0, slips: 0, taste: Taste { attack: 100, pawns: 100, safety: 100 } };

impl Judge {
    pub fn new(game: Game) -> Self {
        Self { game, at: 0, now: None, found: Vec::new() }
    }

    /// Looks at so many more positions. True once it has looked at the whole game.
    pub fn go(&mut self, more: u64, from: &Position) -> bool {
        let mut left = more;
        while self.at <= self.game.moves.len() {
            let thought = self.now.get_or_insert_with(|| {
                let mut game = Game::new(*from);
                for step in &self.game.moves[..self.at] {
                    game.play(*step);
                }
                Thought::new(&game, JUDGE)
            });
            let before = thought.count;
            if !thought.go(left) {
                return false;
            }
            left = left.saturating_sub(thought.count - before);
            let lost = if thought.at.is_check() { -WIN } else { 0 };
            self.found.push(thought.choose(|_| 0).map_or((None, lost), |(step, worth)| (Some(step), worth)));
            self.now = None;
            self.at += 1;
            if left == 0 && self.at <= self.game.moves.len() {
                return false;
            }
        }
        true
    }

    /// For each move played: how much it gave away, in hundredths of a pawn, the best move there, and what the position was
    /// worth to who played it.
    pub fn moves(&self) -> Vec<(i32, Option<Move>, i32)> {
        // (One side winning by more than a queen is as good as it gets)
        let part = |v: i32| v.clamp(-1200, 1200);
        self.found.windows(2).map(|two| ((part(two[0].1) + part(two[1].1)).max(0), two[0].0, two[0].1)).collect()
    }
}

/// The players that are thinking, each by the name a script gave it, with what it was asked.
#[derive(Default)]
pub struct Minds {
    thoughts: BTreeMap<String, (String, Thought)>,
    judge: Option<(String, Position, Judge)>,
}

fn read_mind(map: &Map) -> Result<Mind, Failure> {
    let one = |name: &str, or: i32| map.get(name).map_or(Ok(or as f32), num).map(|v| v as i32);
    Ok(Mind {
        most: one("most", 50_000)?.clamp(50, 2_000_000) as u64,
        deep: one("deep", 40)?.clamp(1, 60),
        loose: one("loose", 0)?.clamp(0, 2_000),
        slips: one("slips", 0)?.clamp(0, 100) as u32,
        taste: Taste { attack: one("attack", 100)?.clamp(0, 400), pawns: one("pawns", 100)?.clamp(0, 400), safety: one("safety", 100)?.clamp(0, 400) },
    })
}

fn text(value: impl std::fmt::Display) -> Dynamic {
    value.to_string().into()
}

/// A game as a script sees it.
fn told(from: &str, moves: &str) -> Result<Map, Failure> {
    let mut game = Game::read(from, "")?;
    // Each piece keeps its number, so a script can slide it from square to square
    let mut who = [0usize; 64];
    let mut many = 0;
    for (at, who) in who.iter_mut().enumerate() {
        if game.now.letter(at).is_some() {
            many += 1;
            *who = many;
        }
    }
    let mut lost = Array::new();
    let mut last = Dynamic::UNIT;
    let mut name = String::new();
    let mut takes = false;
    let all: Vec<&str> = moves.split_whitespace().collect();
    for (i, step) in all.iter().enumerate() {
        let before = game.now;
        let step = before.read_move(step).ok_or_else(|| format!("{step} can't be played there"))?;
        let taken = before.taken_at(step);
        takes = taken.is_some();
        if let Some(at) = taken {
            lost.push(vec![Dynamic::from_int(who[at] as INT), text(before.letter(at).unwrap_or('p'))].into());
            who[at] = 0;
        }
        who[step.to()] = std::mem::take(&mut who[step.from()]);
        if usize::from(before.on[step.from()]) == KING && step.from().abs_diff(step.to()) == 2 {
            let (rook, beside) = if step.to() > step.from() { (step.to() + 1, step.to() - 1) } else { (step.to() - 2, step.to() + 1) };
            who[beside] = std::mem::take(&mut who[rook]);
        }
        if i + 1 == all.len() {
            (name, last) = (before.name(step), text(step));
        }
        game.play(step);
    }
    let mut map = Map::new();
    let men: Array = (0..64)
        .filter_map(|at| Some(vec![Dynamic::from_int(who[at] as INT), text(game.now.letter(at)?), Dynamic::from_int((at % 8) as INT), Dynamic::from_int((at / 8) as INT)].into()))
        .collect();
    let end = game.end().map_or("", |end| match end {
        End::Mate => "mate",
        End::Stalemate => "stalemate",
        End::Three => "three",
        End::Fifty => "fifty",
        End::Few => "few",
    });
    let steps: Array = if end.is_empty() { game.now.moves().iter().map(text).collect() } else { Array::new() };
    let entries: [(&str, Dynamic); 11] = [
        ("men", men.into()),
        ("lost", lost.into()),
        ("moves", steps.into()),
        ("turn", Dynamic::from_int(game.now.turn as INT + 1)),
        ("check", game.now.is_check().into()),
        ("end", end.into()),
        ("last", last),
        ("name", name.into()),
        ("takes", takes.into()),
        ("played", Dynamic::from_int(all.len() as INT)),
        ("at", game.now.write().into()),
    ];
    map.extend(entries.into_iter().map(|(name, value)| (name.into(), value)));
    Ok(map)
}

pub(crate) fn register(engine: &mut Engine, world: &Rc<World>) {
    engine.register_fn("chess", |from: &str, moves: &str| told(from, moves));
    engine.register_fn("chess_name", |from: &str, moves: &str, step: &str| -> Result<String, Failure> {
        let game = Game::read(from, moves)?;
        let step = game.now.read_move(step).ok_or_else(|| format!("{step} can't be played there"))?;
        Ok(game.now.name(step))
    });
    engine.register_fn("chess_wins", |from: &str, moves: &str, ahead: INT| -> Result<Array, Failure> {
        let now = Game::read(from, moves)?.now;
        let steps = match ahead {
            1 => now.moves().into_iter().filter(|step| { let next = now.after(*step); next.is_check() && next.moves().is_empty() }).collect(),
            2 => now.mates_in_two(),
            _ => return Err("chess_wins looks 1 or 2 moves ahead".into()),
        };
        Ok(steps.iter().map(text).collect())
    });
    let w1 = world.clone();
    engine.register_fn("chess_think", move |name: &str, from: &str, moves: &str, how: Map, more: INT| -> Result<Dynamic, Failure> {
        let asked = format!("{from} {moves} {how:?}");
        let mut minds = w1.minds.borrow_mut();
        if minds.thoughts.get(name).is_none_or(|(before, _)| *before != asked) {
            if minds.thoughts.len() > 3 {
                minds.thoughts.clear();
            }
            let thought = Thought::new(&Game::read(from, moves)?, read_mind(&how)?);
            minds.thoughts.insert(name.to_string(), (asked, thought));
        }
        let Some((_, thought)) = minds.thoughts.get_mut(name) else { return Ok(Dynamic::UNIT) };
        if more <= 0 {
            // (Enough: whatever it found so far will do)
            thought.mind.most = thought.mind.most.min(thought.count);
        }
        if !thought.go(more.clamp(1, 1_000_000) as u64) {
            return Ok(Dynamic::UNIT);
        }
        let mut random = w1.random.borrow_mut();
        let random = random.get_or_insert_with(|| Random::new(1));
        let Some((step, worth)) = thought.choose(|below| random.below(below)) else { return Err("That game is over, so there's nothing to think about".into()) };
        minds.thoughts.remove(name);
        let mut map = Map::new();
        map.insert("move".into(), text(step));
        map.insert("worth".into(), Dynamic::from_int(worth.into()));
        Ok(map.into())
    });
    let w1 = world.clone();
    engine.register_fn("chess_judge", move |from: &str, moves: &str, more: INT| -> Result<Dynamic, Failure> {
        let asked = format!("{from} {moves}");
        let mut minds = w1.minds.borrow_mut();
        if minds.judge.as_ref().is_none_or(|(before, ..)| *before != asked) {
            minds.judge = Some((asked, Game::read(from, "")?.now, Judge::new(Game::read(from, moves)?)));
        }
        let Some((_, first, judge)) = &mut minds.judge else { return Ok(Dynamic::UNIT) };
        if !judge.go(more.clamp(1, 1_000_000) as u64, first) {
            return Ok(Dynamic::UNIT);
        }
        let list: Array = judge.moves().into_iter().map(|(gave, best, worth)| vec![Dynamic::from_int(gave.into()), best.map_or(Dynamic::UNIT, text), Dynamic::from_int(worth.into())].into()).collect();
        minds.judge = None;
        Ok(list.into())
    });
}
