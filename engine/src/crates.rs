//! Crates to push onto marks, for any game with a map of squares: where each push takes them, whether everything can still
//! come right, and the way there. Some slide until they hit something, some stick together, and some split in two on the
//! corner of a wall. The same search makes levels, by looking for the places that take the most pushes to get to.

use crate::{
    Random,
    script::{Made, World},
};
use rhai::{Array, Dynamic, Engine, INT, Map};
use std::{
    cmp::Reverse,
    collections::{BinaryHeap, HashMap, HashSet},
    hash::{BuildHasherDefault, Hasher},
    rc::Rc,
};

/// The most squares inside the walls, and the most crates, counting each half of those that split.
const MOST_SQUARES: usize = 250;
pub const MOST_CRATES: usize = 14;
/// How many ways things can stand are looked at before giving up.
const MOST_KNOWN: usize = 200_000;
const NONE: u8 = 255;

#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
#[repr(u8)]
pub enum Kind {
    Plain = 1,
    /// Slides until something stops it.
    Slick = 2,
    /// Moves together with every other sticky one it touches.
    Sticky = 3,
    /// Pushed onto the corner of a wall, it splits into two halves, one to each side.
    Twin = 4,
    Half = 5,
}
pub const KINDS: [(&str, Kind); 5] = [("plain", Kind::Plain), ("slick", Kind::Slick), ("sticky", Kind::Sticky), ("twin", Kind::Twin), ("half", Kind::Half)];

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Ground {
    Wall,
    /// A wall with its corner out, which splits what can split.
    Corner,
    Floor,
    /// Everything slides on it, but whoever pushes doesn't.
    Ice,
    /// Nobody can cross it until a crate falls in and fills it.
    Hole,
}

/// How everything stands: each crate's square and kind, in order, the square of whoever pushes, and which holes are filled.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct Stand {
    crates: [(u8, u8); MOST_CRATES],
    count: u8,
    you: u8,
    filled: u16,
}

impl Stand {
    fn list(&self) -> &[(u8, u8)] {
        &self.crates[..usize::from(self.count)]
    }
    fn at(&self, square: u8) -> Option<usize> {
        self.list().iter().position(|c| c.0 == square)
    }
    fn sort(&mut self) {
        let count = usize::from(self.count);
        self.crates[..count].sort_unstable();
    }
}

/// One push: the square of the crate that's pushed, and the way: 0 up, 1 right, 2 down, 3 left.
pub type Push = (u8, u8);

/// Where every crate went in one push, for showing it: which one, and each square it came to, the last one where it stays.
/// One that fell in a hole or split ends with that.
#[derive(Clone, Debug, Default)]
pub struct Trace {
    moves: Vec<(u8, Vec<u8>)>,
    /// Which hole was filled from which crate, and where one split into which two squares.
    fell: Vec<(u8, u8)>,
    split: Vec<(u8, u8, u8)>,
}

#[derive(Clone, Debug, PartialEq)]
pub struct Yard {
    /// Row and column of each square inside the walls.
    pub squares: Vec<(usize, usize)>,
    ground: Vec<Ground>,
    /// The square next to each one, each way. Walls have none, and a corner is told apart by `corner`.
    next: Vec<[u8; 4]>,
    corner: Vec<[bool; 4]>,
    /// Which hole each is, from 0.
    hole: Vec<u8>,
    pub marks: Vec<u8>,
}

impl Yard {
    /// From rows of letters: `#` a wall, `^` a corner, `x` a mark, `~` ice, `o` a hole, `.` or `,` floor. A space is outside.
    pub fn new(rows: &[String]) -> Result<Self, String> {
        let ground = |r: i32, c: i32| {
            let letter = usize::try_from(r).ok().and_then(|r| rows.get(r)).and_then(|row| row.as_bytes().get(usize::try_from(c).ok()?)).copied().unwrap_or(b'#');
            match letter {
                b'.' | b',' | b'x' => Ground::Floor,
                b'~' => Ground::Ice,
                b'o' => Ground::Hole,
                b'^' => Ground::Corner,
                _ => Ground::Wall,
            }
        };
        let mut yard = Yard { squares: Vec::new(), ground: Vec::new(), next: Vec::new(), corner: Vec::new(), hole: Vec::new(), marks: Vec::new() };
        for (r, row) in rows.iter().enumerate() {
            for (c, letter) in row.bytes().enumerate() {
                let here = ground(r as i32, c as i32);
                if matches!(here, Ground::Wall | Ground::Corner) {
                    continue;
                }
                if letter == b'x' {
                    yard.marks.push(yard.squares.len() as u8);
                }
                yard.hole.push(if here == Ground::Hole { yard.ground.iter().filter(|g| **g == Ground::Hole).count() as u8 } else { NONE });
                yard.squares.push((r, c));
                yard.ground.push(here);
            }
        }
        if yard.squares.is_empty() || yard.squares.len() > MOST_SQUARES || yard.hole.iter().filter(|h| **h != NONE).count() > 16 {
            return Err(format!("A yard for crates has up to {MOST_SQUARES} squares inside its walls, and 16 holes"));
        }
        for &(r, c) in &yard.squares {
            let ways = [(-1, 0), (0, 1), (1, 0), (0, -1)].map(|(dr, dc)| (r as i32 + dr, c as i32 + dc));
            yard.next.push(ways.map(|(r, c)| yard.square(r, c).unwrap_or(NONE)));
            yard.corner.push(ways.map(|(r, c)| ground(r, c) == Ground::Corner));
        }
        Ok(yard)
    }

    pub fn square(&self, r: i32, c: i32) -> Option<u8> {
        self.squares.iter().position(|s| s.0 as i32 == r && s.1 as i32 == c).map(|i| i as u8)
    }

    pub fn stand(&self, crates: &[(u8, Kind)], you: u8) -> Result<Stand, String> {
        if crates.len() > MOST_CRATES {
            return Err(format!("There can be {MOST_CRATES} crates at most"));
        }
        let mut stand = Stand { crates: [(0, 0); MOST_CRATES], count: crates.len() as u8, you, filled: 0 };
        for (to, from) in stand.crates.iter_mut().zip(crates) {
            *to = (from.0, from.1 as u8);
        }
        stand.sort();
        Ok(stand)
    }

    fn open_hole(&self, square: u8, filled: u16) -> bool {
        let hole = self.hole[usize::from(square)];
        hole != NONE && filled & 1 << hole == 0
    }
    fn is_ice(&self, square: u8) -> bool {
        self.ground[usize::from(square)] == Ground::Ice
    }

    /// Every square whoever pushes can walk to.
    pub fn walk(&self, stand: &Stand) -> [bool; MOST_SQUARES] {
        let mut seen = [false; MOST_SQUARES];
        let mut list = [0u8; MOST_SQUARES];
        let (mut at, mut end) = (0, 1);
        for c in stand.list() {
            seen[usize::from(c.0)] = true;
        }
        list[0] = stand.you;
        seen[usize::from(stand.you)] = true;
        while at < end {
            for next in self.next[usize::from(list[at])] {
                if next != NONE && !seen[usize::from(next)] && !self.open_hole(next, stand.filled) {
                    seen[usize::from(next)] = true;
                    list[end] = next;
                    end += 1;
                }
            }
            at += 1;
        }
        for c in stand.list() {
            seen[usize::from(c.0)] = false;
        }
        seen
    }

    /// The same, but for where in its part of the yard whoever pushes stands: the first square they can walk to.
    fn settle(&self, mut stand: Stand) -> Stand {
        let seen = self.walk(&stand);
        stand.you = seen.iter().position(|s| *s).unwrap_or(0) as u8;
        stand
    }

    pub fn done(&self, stand: &Stand) -> bool {
        self.marks.iter().all(|m| stand.at(*m).is_some())
    }

    /// What one push does, or nothing when it can't be done. Whoever pushes must be on the other side of the crate.
    pub fn push(&self, stand: &Stand, (square, way): Push, mut trace: Option<&mut Trace>) -> Option<Stand> {
        let first = stand.at(square)?;
        let mut now = *stand;
        let ahead = |square: u8| self.next[usize::from(square)][usize::from(way)];
        // Which crates move together: one, or every sticky one that touches
        let mut group = [false; MOST_CRATES];
        let grow = |now: &Stand, group: &mut [bool; MOST_CRATES]| {
            loop {
                let mut more = false;
                for i in 0..usize::from(now.count) {
                    if group[i] || now.crates[i].1 != Kind::Sticky as u8 {
                        continue;
                    }
                    let near = self.next[usize::from(now.crates[i].0)];
                    if (0..usize::from(now.count)).any(|j| group[j] && now.crates[j].1 == Kind::Sticky as u8 && near.contains(&now.crates[j].0)) {
                        (group[i], more) = (true, true);
                    }
                }
                if !more {
                    break;
                }
            }
        };
        group[first] = true;
        if let Some(trace) = trace.as_deref_mut() {
            trace.moves = (0..now.count).map(|i| (i, Vec::new())).collect();
        }
        let mut gone = [false; MOST_CRATES];
        let mut moved = false;
        loop {
            grow(&now, &mut group);
            let members = |i: usize| group[i] && !gone[i];
            let free = |to: u8, now: &Stand| to != NONE && !(0..usize::from(now.count)).any(|j| !gone[j] && !group[j] && now.crates[j].0 == to);
            let blocked = (0..usize::from(now.count)).any(|i| members(i) && !free(ahead(now.crates[i].0), &now));
            if blocked {
                // One that splits, on a corner, with room on both sides
                let (at, kind) = now.crates[first];
                if kind != Kind::Twin as u8 || !self.corner[usize::from(at)][usize::from(way)] {
                    break;
                }
                let sides = [1, 3].map(|turn| self.next[usize::from(at)][usize::from((way + turn) % 4)]);
                let empty = |to: u8| to != NONE && !(0..usize::from(now.count)).any(|j| !gone[j] && j != first && now.crates[j].0 == to) && (moved || to != now.you);
                if !sides.iter().all(|to| empty(*to)) || usize::from(now.count) >= MOST_CRATES {
                    break;
                }
                if let Some(trace) = trace.as_deref_mut() {
                    trace.split.push((first as u8, sides[0], sides[1]));
                }
                now.crates[first] = (sides[0], Kind::Half as u8);
                now.crates[usize::from(now.count)] = (sides[1], Kind::Half as u8);
                now.count += 1;
                for i in [first, usize::from(now.count) - 1] {
                    let to = now.crates[i].0;
                    if self.open_hole(to, now.filled) {
                        now.filled |= 1 << self.hole[usize::from(to)];
                        gone[i] = true;
                        if let Some(trace) = trace.as_deref_mut() {
                            trace.fell.push((i as u8, to));
                        }
                    }
                }
                moved = true;
                break;
            }
            for i in 0..usize::from(now.count) {
                if !group[i] || gone[i] {
                    continue;
                }
                let to = ahead(now.crates[i].0);
                now.crates[i].0 = to;
                if let Some(trace) = trace.as_deref_mut() {
                    trace.moves[i].1.push(to);
                }
            }
            moved = true;
            for i in 0..usize::from(now.count) {
                let to = now.crates[i].0;
                if group[i] && !gone[i] && self.open_hole(to, now.filled) {
                    now.filled |= 1 << self.hole[usize::from(to)];
                    gone[i] = true;
                    if let Some(trace) = trace.as_deref_mut() {
                        trace.fell.push((i as u8, to));
                    }
                }
            }
            // It goes on by itself when all that moves would slide
            let mut any = false;
            let slides = (0..usize::from(now.count)).all(|i| {
                if !group[i] || gone[i] {
                    return true;
                }
                any = true;
                now.crates[i].1 == Kind::Slick as u8 || self.is_ice(now.crates[i].0)
            });
            if !any || !slides {
                break;
            }
        }
        if !moved {
            return None;
        }
        let mut kept = 0;
        for i in 0..usize::from(now.count) {
            if !gone[i] {
                now.crates[kept] = now.crates[i];
                kept += 1;
            }
        }
        now.crates[kept..].fill((0, 0));
        now.count = kept as u8;
        now.you = square;
        now.sort();
        Some(now)
    }

    /// Every push there is from here, once whoever pushes has walked wherever they need to.
    pub fn pushes(&self, stand: &Stand, mut found: impl FnMut(Push, Stand)) {
        let seen = self.walk(stand);
        for &(square, _) in stand.list() {
            for way in 0..4u8 {
                let behind = self.next[usize::from(square)][usize::from((way + 2) % 4)];
                if behind == NONE || !seen[usize::from(behind)] {
                    continue;
                }
                // (They stand right behind it, which counts for what a splitting crate has room for)
                let from = Stand { you: behind, ..*stand };
                if let Some(next) = self.push(&from, (square, way), None) {
                    found((square, way), next);
                }
            }
        }
    }

    /// For each kind, the squares one could still get from to a mark, if nothing else were in the way and it could stop anywhere.
    fn hopeful(&self) -> [[bool; MOST_SQUARES]; 6] {
        let mut all = [[true; MOST_SQUARES]; 6];
        for kind in [Kind::Plain, Kind::Slick, Kind::Twin, Kind::Half] {
            let good = &mut all[kind as usize];
            for (square, good) in good.iter_mut().enumerate().take(self.squares.len()) {
                *good = self.marks.contains(&(square as u8));
            }
            loop {
                let mut more = false;
                for square in 0..self.squares.len() {
                    if good[square] {
                        continue;
                    }
                    let near = self.next[square];
                    let can = (0..4).any(|way| {
                        let (to, behind) = (near[way], near[(way + 2) % 4]);
                        behind != NONE && (to != NONE && good[usize::from(to)] || kind == Kind::Twin && self.corner[square][way])
                    });
                    // (On ice it may be on its way past)
                    let past = self.is_ice(square as u8) && (0..4).any(|way| near[way] != NONE && good[usize::from(near[way])]);
                    if can || past {
                        (good[square], more) = (true, true);
                    }
                }
                if !more {
                    break;
                }
            }
        }
        all
    }
}

/// (The ways things stand are already well mixed by this)
#[derive(Default)]
struct Mixed(u64);
impl Hasher for Mixed {
    fn finish(&self) -> u64 {
        self.0 ^ self.0 >> 29
    }
    fn write(&mut self, bytes: &[u8]) {
        for part in bytes.chunks(8) {
            let mut all = [0; 8];
            all[..part.len()].copy_from_slice(part);
            self.0 = (self.0.rotate_left(23) ^ u64::from_le_bytes(all)).wrapping_mul(0x9E37_79B9_7F4A_7C15);
        }
    }
    fn write_u8(&mut self, v: u8) {
        self.0 = (self.0.rotate_left(9) ^ u64::from(v)).wrapping_mul(0x9E37_79B9_7F4A_7C15);
    }
}
type Known = HashMap<Stand, u32, BuildHasherDefault<Mixed>>;

/// What's known about whether everything can come right from somewhere.
#[derive(Clone, Debug, PartialEq)]
pub enum Answer {
    /// Not yet.
    Looking,
    /// The pushes that do it.
    Way(Vec<Push>),
    /// Nothing does.
    Never,
    /// It would take too long to say.
    Unsure,
}

/// A search for the way home, which can go on a little at a time.
pub struct Search {
    yard: Yard,
    hopeful: [[bool; MOST_SQUARES]; 6],
    /// How far each square is from the closest mark.
    far: Vec<u32>,
    nodes: Vec<(Stand, u32, Push, u32)>,
    known: Known,
    next: BinaryHeap<Reverse<(u32, u32)>>,
    /// How much it leans toward what looks closer. 0 finds the fewest pushes.
    lean: u32,
    pub answer: Answer,
}

impl Search {
    pub fn new(yard: Yard, from: Stand, lean: u32) -> Self {
        let far = yard.squares.iter().map(|a| yard.marks.iter().map(|m| { let b = yard.squares[usize::from(*m)]; (a.0.abs_diff(b.0) + a.1.abs_diff(b.1)) as u32 }).min().unwrap_or(0)).collect();
        let mut search = Self { hopeful: yard.hopeful(), yard, far, nodes: Vec::new(), known: Known::default(), next: BinaryHeap::new(), lean, answer: Answer::Looking };
        search.add(from, u32::MAX, (0, 0), 0);
        search
    }

    fn add(&mut self, stand: Stand, from: u32, push: Push, pushes: u32) {
        // What's left could never cover every mark
        let hope: usize = stand.list().iter().map(|&(square, kind)| if self.hopeful[usize::from(kind)][usize::from(square)] { if kind == Kind::Twin as u8 { 2 } else { 1 } } else { 0 }).sum();
        if hope < self.yard.marks.len() {
            return;
        }
        let settled = self.yard.settle(stand);
        if let Some(&old) = self.known.get(&settled) {
            if self.lean == 0 || self.nodes[old as usize].3 <= pushes {
                return;
            }
        }
        let i = self.nodes.len() as u32;
        self.known.insert(settled, i);
        self.nodes.push((stand, from, push, pushes));
        let guess = if self.lean == 0 { 0 } else {
            let left = self.yard.marks.iter().filter(|m| stand.at(**m).is_none()).count() as u32;
            let mut far: Vec<u32> = stand.list().iter().map(|c| self.far[usize::from(c.0)]).collect();
            far.sort_unstable();
            left * 3 + far.iter().take(self.yard.marks.len()).sum::<u32>()
        };
        if self.yard.done(&stand) && self.answer == Answer::Looking && self.lean > 0 {
            self.answer = Answer::Way(self.way(i));
            return;
        }
        self.next.push(Reverse((pushes + guess * self.lean, i)));
    }

    fn way(&self, mut i: u32) -> Vec<Push> {
        let mut all = Vec::new();
        while self.nodes[i as usize].1 != u32::MAX {
            all.push(self.nodes[i as usize].2);
            i = self.nodes[i as usize].1;
        }
        all.reverse();
        all
    }

    /// Looks at so many more ways things can stand.
    pub fn go_on(&mut self, many: usize) -> &Answer {
        for _ in 0..many {
            if self.answer != Answer::Looking {
                break;
            }
            let Some(Reverse((_, i))) = self.next.pop() else {
                self.answer = Answer::Never;
                break;
            };
            let (stand, _, _, pushes) = self.nodes[i as usize];
            if self.yard.done(&stand) {
                self.answer = Answer::Way(self.way(i));
                break;
            }
            if self.nodes.len() > MOST_KNOWN {
                self.answer = Answer::Unsure;
                break;
            }
            let mut found = Vec::new();
            self.yard.pushes(&stand, |push, next| found.push((push, next)));
            for (push, next) in found {
                self.add(next, i, push, pushes + 1);
            }
        }
        &self.answer
    }

    pub fn looked(&self) -> usize {
        self.nodes.len()
    }
}

/// The fewest pushes that bring everything home, or nothing when none do (or it takes too long to say).
pub fn fewest(yard: &Yard, from: Stand) -> Option<Vec<Push>> {
    let mut search = Search::new(yard.clone(), from, 0);
    match search.go_on(usize::MAX) {
        Answer::Way(way) => Some(way.clone()),
        _ => None,
    }
}

/// Where to put the marks so that they take the most pushes, up to `most`: the squares, and how many pushes. It looks at so
/// many ways things can stand. Every crate has to have moved, and none of the marks is where a crate stood.
pub fn hardest(yard: &Yard, from: Stand, marks: usize, most: usize, looks: usize, random: &mut Random) -> Option<(Vec<u8>, usize)> {
    let began: Vec<u8> = from.list().iter().map(|c| c.0).collect();
    let mut known = Known::default();
    let mut list = vec![(from, 0usize)];
    known.insert(yard.settle(from), 0);
    let mut seen: HashSet<Vec<u8>> = HashSet::new();
    let mut best: Vec<(Vec<u8>, usize)> = Vec::new();
    let mut i = 0;
    while i < list.len() && list.len() < looks {
        let (stand, pushes) = list[i];
        i += 1;
        if pushes >= most {
            break;
        }
        yard.pushes(&stand, |_, next| {
            let settled = yard.settle(next);
            if known.contains_key(&settled) {
                return;
            }
            known.insert(settled, 0);
            list.push((next, pushes + 1));
            let squares: Vec<u8> = next.list().iter().map(|c| c.0).collect();
            if squares.len() != marks || !seen.insert(squares.clone()) || squares.iter().any(|s| began.contains(s) || yard.ground[usize::from(*s)] != Ground::Floor) {
                return;
            }
            let much = best.first().map_or(0, |b| b.1);
            if pushes + 1 > much {
                best.clear();
            }
            if pushes + 1 >= much {
                best.push((squares, pushes + 1));
            }
        });
    }
    if best.is_empty() { None } else { Some(best.swap_remove(random.below(best.len()))) }
}

/* ---- For scripts ---- */

fn read_rows(rows: &Array) -> Vec<String> {
    rows.iter().map(Dynamic::to_string).collect()
}
fn whole(v: &Dynamic) -> Made<i32> {
    Ok(crate::script::num(v)?.round() as i32)
}
fn place(yard: &Yard, at: &Dynamic) -> Made<u8> {
    let at = at.clone().into_array().map_err(|_| "A square is [row, column]")?;
    if at.len() < 2 {
        return Err("A square is [row, column]".into());
    }
    yard.square(whole(&at[0])?, whole(&at[1])?).ok_or_else(|| format!("Row {}, column {} is not inside the walls", at[0], at[1]).into())
}
fn read_stand(yard: &Yard, crates: &Array, you: &Array) -> Made<(Stand, Vec<usize>)> {
    let mut all = Vec::new();
    for one in crates {
        let about = one.clone().into_array().map_err(|_| "Each crate is [row, column, kind]")?;
        let name = about.get(2).map_or_else(|| "plain".to_string(), Dynamic::to_string);
        let kind = KINDS.iter().find(|k| k.0 == name).ok_or_else(|| format!("There are no crates that are {name}, only {}", KINDS.map(|k| k.0).join(", ")))?.1;
        all.push((place(yard, one)?, kind));
    }
    let stand = yard.stand(&all, place(yard, &Dynamic::from(you.clone()))?)?;
    // Which of the script's crates each one is, once they're in order
    let mut order: Vec<usize> = (0..all.len()).collect();
    order.sort_by_key(|&i| (all[i].0, all[i].1 as u8));
    Ok((stand, order))
}
fn square_of(yard: &Yard, square: u8) -> Dynamic {
    let (r, c) = yard.squares[usize::from(square)];
    vec![Dynamic::from_int(r as INT), Dynamic::from_int(c as INT)].into()
}
fn show_way(yard: &Yard, way: &[Push]) -> Array {
    way.iter()
        .map(|&(square, way)| {
            let (r, c) = yard.squares[usize::from(square)];
            Dynamic::from(vec![Dynamic::from_int(r as INT), Dynamic::from_int(c as INT), Dynamic::from_int(way.into())])
        })
        .collect()
}

pub fn register(engine: &mut Engine, world: &Rc<World>) {
    // One push, as what each crate does and how everything stands after it, or () when it can't be done
    engine.register_fn("push_crate", |rows: Array, crates: Array, at: Array, way: INT| -> Made<Dynamic> {
        let yard = Yard::new(&read_rows(&rows))?;
        let square = place(&yard, &Dynamic::from(at))?;
        let way = (way.rem_euclid(4)) as u8;
        let behind = yard.next[usize::from(square)][usize::from((way + 2) % 4)];
        if behind == NONE {
            return Ok(Dynamic::UNIT);
        }
        let you = square_of(&yard, behind).into_array().unwrap_or_default();
        let (stand, order) = read_stand(&yard, &crates, &you)?;
        let mut trace = Trace::default();
        if yard.push(&stand, (square, way), Some(&mut trace)).is_none() {
            return Ok(Dynamic::UNIT);
        }
        let mut after = crates.clone();
        let mut rows = rows;
        let mut moves = Array::new();
        for (i, went) in &trace.moves {
            let Some(last) = went.last() else { continue };
            let own = order[usize::from(*i)];
            let mut one = after[own].clone().into_array().unwrap_or_default();
            let to = square_of(&yard, *last).into_array().unwrap_or_default();
            (one[0], one[1]) = (to[0].clone(), to[1].clone());
            after[own] = one.into();
            moves.push(vec![Dynamic::from_int(own as INT), went.iter().map(|s| square_of(&yard, *s)).collect::<Array>().into()].into());
        }
        let mut split = Dynamic::UNIT;
        for (i, one, two) in &trace.split {
            let own = order[usize::from(*i)];
            split = vec![Dynamic::from_int(own as INT), square_of(&yard, *one), square_of(&yard, *two)].into();
            let half = |square: u8| {
                let mut at = square_of(&yard, square).into_array().unwrap_or_default();
                at.push("half".into());
                Dynamic::from(at)
            };
            after[own] = half(*one);
            after.push(half(*two));
        }
        let mut fell = Array::new();
        let mut gone: Vec<usize> = Vec::new();
        for (i, square) in &trace.fell {
            let own = order.get(usize::from(*i)).copied().unwrap_or(after.len() - 1);
            fell.push(vec![Dynamic::from_int(own as INT), square_of(&yard, *square)].into());
            gone.push(own);
            let (r, c) = yard.squares[usize::from(*square)];
            let row: String = rows[r].to_string().chars().enumerate().map(|(i, letter)| if i == c { ',' } else { letter }).collect();
            rows[r] = row.into();
        }
        gone.sort_unstable();
        for own in gone.iter().rev() {
            let _ = after.remove(*own);
        }
        let map: Map = [("crates", after.into()), ("rows", rows.into()), ("moves", moves.into()), ("fell", fell.into()), ("split", split)].into_iter().map(|(name, v): (&str, Dynamic)| (name.into(), v)).collect();
        Ok(map.into())
    });
    // Whether every mark has a crate on it
    engine.register_fn("crates_home", |rows: Array, crates: Array| -> Made<bool> {
        let yard = Yard::new(&read_rows(&rows))?;
        let on = crates.iter().map(|c| place(&yard, c)).collect::<Made<Vec<u8>>>()?;
        Ok(yard.marks.iter().all(|m| on.contains(m)))
    });
    // The way home, looked for a little at a time: "looking", "never", "unsure", or a list of pushes
    let w1 = world.clone();
    engine.register_fn("crates_way", move |rows: Array, crates: Array, you: Array, many: INT| -> Made<Dynamic> {
        let yard = Yard::new(&read_rows(&rows))?;
        let (stand, _) = read_stand(&yard, &crates, &you)?;
        let from = yard.settle(stand);
        let mut kept = w1.search.borrow_mut();
        if kept.as_ref().is_none_or(|(at, search)| *at != from || search.yard != yard) {
            *kept = Some((from, Search::new(yard.clone(), stand, 1)));
        }
        let search = &mut kept.as_mut().ok_or("No search")?.1;
        Ok(match search.go_on(many.max(0) as usize) {
            Answer::Looking => "looking".into(),
            Answer::Never => "never".into(),
            Answer::Unsure => "unsure".into(),
            Answer::Way(way) => show_way(&yard, way).into(),
        })
    });
    // Marks for a yard that take the most pushes, and the fewest pushes that do it
    let w1 = world.clone();
    engine.register_fn("hard_marks", move |rows: Array, crates: Array, you: Array, most: INT, looks: INT| -> Made<Dynamic> {
        let yard = Yard::new(&read_rows(&rows))?;
        let (stand, _) = read_stand(&yard, &crates, &you)?;
        let marks = crates.iter().map(|c| if c.clone().into_array().ok().and_then(|c| c.get(2).map(Dynamic::to_string)).as_deref() == Some("twin") { 2 } else { 1 }).sum::<usize>();
        let holes = yard.hole.iter().filter(|h| **h != NONE).count();
        let mut random = w1.random.borrow_mut();
        let random = random.get_or_insert_with(|| Random::new(1));
        let found = hardest(&yard, stand, marks.saturating_sub(holes).max(1), most.clamp(1, 200) as usize, looks.clamp(100, 60_000) as usize, random);
        Ok(found.map_or(Dynamic::UNIT, |(marks, pushes)| {
            let map: Map = [("marks", Dynamic::from(marks.into_iter().map(|m| square_of(&yard, m)).collect::<Array>())), ("pushes", Dynamic::from_int(pushes as INT))].into_iter().map(|(name, v)| (name.into(), v)).collect();
            map.into()
        }))
    });
}
