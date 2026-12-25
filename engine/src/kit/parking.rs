use crate::{Random, script::{Made, from_json, to_json}};
use rhai::{Dynamic, Engine};
use serde_json::{Value, json};
use std::{collections::{HashMap, HashSet}, hash::{BuildHasherDefault, Hasher}};

/// How many boards are tried, and how many ways of parking are followed on each.
const TRIES: usize = 80;
const MOST: usize = 9_000;

#[derive(Clone, Copy)]
struct Car {
    line: usize,
    len: usize,
    down: bool,
}

/// Cars on a board, each kept to its own row or column. The first drives out to the right.
struct Lot {
    size: usize,
    cars: Vec<Car>,
    /// The squares each car stands on, for every place along its line.
    stands: Vec<[u64; 8]>,
}

impl Lot {
    fn new(size: usize) -> Self {
        Self { size, cars: Vec::new(), stands: Vec::new() }
    }

    fn add(&mut self, car: Car) {
        let Car { line, len, down } = car;
        let mut stands = [0; 8];
        for (at, squares) in stands.iter_mut().enumerate().take((self.size + 1).saturating_sub(len)) {
            *squares = (at..at + len).fold(0, |mask, i| mask | 1 << if down { i * self.size + line } else { line * self.size + i });
        }
        self.cars.push(car);
        self.stands.push(stands);
    }

    fn cells(&self, car: usize, at: usize) -> u64 {
        self.stands[car][at]
    }

    /// Every square there's a car on.
    fn full(&self, at: u64) -> u64 {
        self.stands.iter().enumerate().fold(0, |mask, (car, stands)| mask | stands[place(at, car)])
    }

    /// Everywhere the cars can get to with one slide of one car, however far it goes.
    fn slides(&self, at: u64, found: impl FnMut(u64)) {
        self.slides_in(at, self.full(at), found);
    }

    fn slides_in(&self, at: u64, full: u64, mut found: impl FnMut(u64)) {
        for car in 0..self.cars.len() {
            let from = place(at, car);
            let others = full & !self.cells(car, from);
            let mut go = |to: usize| {
                let free = self.cells(car, to) & others == 0;
                if free {
                    found(at & !(7 << (car * 3)) | (to as u64) << (car * 3));
                }
                free
            };
            let _ = (0..from).rev().try_for_each(|to| go(to).then_some(()));
            let _ = (from + 1..=self.size - self.cars[car].len).try_for_each(|to| go(to).then_some(()));
        }
    }

    /// The car to slide to be one slide closer to the way out, and how they all stand then.
    fn nearer(&self, now: u64, far: &Far) -> Option<(usize, u64)> {
        let mut next = now;
        self.slides(now, |to| if far.get(&to) < far.get(&next) { next = to });
        (0..self.cars.len()).find(|&car| place(now, car) != place(next, car)).map(|car| (car, next))
    }

    /// The most slides any way of standing is from the way out being open, of all that can be reached from here, or nothing when
    /// there are too many: what `all` finds, a few times sooner, for the many lots that aren't worth more.
    fn farthest(&self, start: u64, known: &mut Places) -> Option<usize> {
        known.clear();
        for way in self.solved(start)? {
            known.add(way);
        }
        // Slides go both ways, so counting out from every solved board gives each one's fewest slides
        let (mut far, mut i) = (0, 0);
        loop {
            let end = known.all.len();
            while i < end {
                self.slides(known.all[i], |to| known.add(to));
                i += 1;
            }
            if known.all.len() == end {
                return Some(far);
            }
            far += 1;
        }
    }

    /// Every way with the way out open that can be reached from here, or nothing when more than MOST ways of any kind can be.
    /// While the cars that go up and down stand still, each row's go to and fro without a thought for the other rows. So it
    /// follows only those that go up and down, with the ways each row can stand meanwhile, and multiplies to count them.
    fn solved(&self, start: u64) -> Option<Vec<u64>> {
        let rows: Vec<Row> = (0..self.size).map(|row| Row::new(self, row)).collect();
        let blocks = |standing: u64, row: usize| standing >> (row * self.size) & ((1 << self.size) - 1);
        let downs: Vec<usize> = (0..self.cars.len()).filter(|&car| self.cars[car].down).collect();
        let standing = downs.iter().fold(0, |mask, &car| mask | self.cells(car, place(start, car)));
        let own = downs.iter().fold(0, |ways, &car| ways | start & 7 << (car * 3));
        let sets: Vec<u32> = rows.iter().enumerate().map(|(r, row)| row.spread(blocks(standing, r), 1 << row.find(start))).collect();
        // (Two sets of a row's ways are the same or have none in common, so the first of each tells them apart)
        let name = |own: u64, sets: &[u32]| rows.iter().zip(sets).fold(own, |ways, (row, set)| ways | row.ways[set.trailing_zeros() as usize].0);
        let mut seen: HashSet<u64, BuildHasherDefault<Mixed>> = HashSet::default();
        seen.insert(name(own, &sets));
        let mut all = vec![(own, standing, sets)];
        let (mut many, mut i) = (0, 0);
        while i < all.len() {
            let (own, standing, sets) = all[i].clone();
            many += sets.iter().map(|set| set.count_ones() as usize).product::<usize>();
            if many > MOST {
                return None;
            }
            for &car in &downs {
                let (at, Car { line, len, .. }) = (place(own, car), self.cars[car]);
                let back = at.checked_sub(1).map(|to| (to, to, at + len - 1));
                let on = (at + len < self.size).then_some((at + 1, at + len, at));
                for (to, into, from) in [back, on].into_iter().flatten() {
                    if standing >> (into * self.size + line) & 1 == 1 {
                        continue;
                    }
                    let next = standing ^ self.cells(car, at) ^ self.cells(car, to);
                    let mut sets = sets.clone();
                    sets[from] = rows[from].spread(blocks(next, from), sets[from]);
                    // (What stands to its left and to its right can't pass it any more)
                    let mut left = sets[into] & rows[into].free(blocks(next, into));
                    while left != 0 {
                        sets[into] = rows[into].spread(blocks(next, into), left & left.wrapping_neg());
                        left &= !sets[into];
                        let own = own & !(7 << (car * 3)) | (to as u64) << (car * 3);
                        if seen.insert(name(own, &sets)) {
                            all.push((own, next, sets.clone()));
                        }
                    }
                }
            }
            i += 1;
        }
        let mut solved = Vec::new();
        for (own, _, sets) in all {
            let mut ways = vec![own];
            for (row, set) in rows.iter().zip(sets) {
                let each: Vec<u64> = (0..row.ways.len()).filter(|k| set >> k & 1 == 1).map(|k| row.ways[k].0).collect();
                ways = ways.iter().flat_map(|way| each.iter().map(move |more| way | more)).collect();
            }
            solved.extend(ways.into_iter().filter(|way| place(*way, 0) == self.size - self.cars[0].len));
        }
        Some(solved)
    }

    /// Every way the cars can stand from here, with how many slides each is from the first car's way out being open.
    fn all(&self, start: u64) -> Option<Vec<(u64, usize)>> {
        let mut known: HashMap<u64, usize, BuildHasherDefault<Mixed>> = HashMap::default();
        known.insert(start, 0);
        let mut all = vec![start];
        // Where each can get to, as places in `all`, one after another: `ends` says where each one's stop
        let (mut next_to, mut ends) = (Vec::new(), Vec::new());
        let mut i = 0;
        while i < all.len() {
            self.slides(all[i], |next| {
                next_to.push(*known.entry(next).or_insert_with(|| {
                    all.push(next);
                    all.len() - 1
                }));
            });
            ends.push(next_to.len());
            if all.len() > MOST {
                return None;
            }
            i += 1;
        }
        // Slides go both ways, so counting out from every solved board gives each one's fewest slides
        let out = self.size - self.cars[0].len;
        let mut far = vec![usize::MAX; all.len()];
        let mut line: Vec<usize> = (0..all.len()).filter(|&i| place(all[i], 0) == out).collect();
        for &i in &line {
            far[i] = 0;
        }
        let mut i = 0;
        while i < line.len() {
            let at = line[i];
            for &to in &next_to[if at == 0 { 0 } else { ends[at - 1] }..ends[at]] {
                if far[to] == usize::MAX {
                    far[to] = far[at] + 1;
                    line.push(to);
                }
            }
            i += 1;
        }
        Some(all.into_iter().zip(far).filter(|(_, far)| *far < usize::MAX).collect())
    }
}

/// The ways the cars of one row can stand, each with the squares of the row they cover, and which others are a step away.
struct Row {
    cars: u64,
    ways: Vec<(u64, u64)>,
    near: Vec<u32>,
}

impl Row {
    fn new(lot: &Lot, row: usize) -> Self {
        let (mut cars, mut ways) = (0, vec![(0, 0)]);
        for car in (0..lot.cars.len()).filter(|&car| !lot.cars[car].down && lot.cars[car].line == row) {
            cars |= 7 << (car * 3);
            let places = (0..=lot.size - lot.cars[car].len).map(|at| ((at as u64) << (car * 3), lot.cells(car, at) >> (row * lot.size)));
            ways = ways.iter().flat_map(|(way, full)| places.clone().filter(move |place| place.1 & full == 0).map(move |place| (way | place.0, full | place.1))).collect();
        }
        let step = |a: u64, b: u64| {
            let more = a.max(b) - a.min(b);
            more.is_power_of_two() && more.trailing_zeros() % 3 == 0
        };
        let near = ways.iter().map(|a| ways.iter().enumerate().filter(|(_, b)| step(a.0, b.0)).fold(0, |all, (k, _)| all | 1 << k)).collect();
        Self { cars, ways, near }
    }

    /// Which way they stand in a whole lot.
    fn find(&self, at: u64) -> usize {
        self.ways.iter().position(|way| way.0 == at & self.cars).unwrap_or(0)
    }

    /// The ways that leave some squares free.
    fn free(&self, blocks: u64) -> u32 {
        self.ways.iter().enumerate().fold(0, |all, (k, way)| all | u32::from(way.1 & blocks == 0) << k)
    }

    /// Every way they can get to from some of them, with squares they can't stand on.
    fn spread(&self, blocks: u64, from: u32) -> u32 {
        let free = self.free(blocks);
        let (mut all, mut new) = (from, from);
        while new != 0 {
            let k = new.trailing_zeros() as usize;
            new &= new - 1;
            let more = self.near[k] & free & !all;
            all |= more;
            new |= more;
        }
        all
    }
}

/// Ways the cars can stand, each once, in the order they were found. It's used again for lot after lot.
struct Places {
    all: Vec<u64>,
    /// There are more slots than ways, so they're seldom taken.
    slots: Vec<u64>,
}

impl Places {
    const SLOTS: usize = 1 << 14;
    const FREE: u64 = u64::MAX;

    fn new() -> Self {
        Self { all: Vec::with_capacity(MOST + 1), slots: vec![Self::FREE; Self::SLOTS] }
    }

    fn clear(&mut self) {
        self.all.clear();
        self.slots.fill(Self::FREE);
    }

    fn add(&mut self, way: u64) {
        let mut slot = (way.wrapping_mul(0x9e37_79b9_7f4a_7c15) >> 50) as usize;
        while self.slots[slot] != Self::FREE {
            if self.slots[slot] == way {
                return;
            }
            slot = (slot + 1) % Self::SLOTS;
        }
        self.slots[slot] = way;
        self.all.push(way);
    }
}

/// Ways the cars can stand, with how many slides each is from the way out being open.
type Far = HashMap<u64, usize, BuildHasherDefault<Mixed>>;

/// `car_to_slide(cars, size)`: the car whose slide brings the first one closer to the way out, and how far along its line it
/// goes, as #[car, to]. Nothing when the way out is open already.
pub fn register(engine: &mut Engine) {
    engine.register_fn("car_to_slide", |cars: Dynamic, size: i64| -> Made<Dynamic> {
        let wrong = || String::from("car_to_slide needs cars with row, col, len, and down, each on the board");
        let size = usize::try_from(size).ok().filter(|s| (3..=8).contains(s)).ok_or_else(wrong)?;
        let (mut lot, mut now) = (Lot::new(size), 0);
        for (i, car) in to_json(&cars).as_array().ok_or_else(wrong)?.iter().enumerate() {
            let part = |name: &str| car[name].as_u64().map(|n| n as usize).filter(|n| *n < size).ok_or_else(wrong);
            let down = car["down"].as_bool().ok_or_else(wrong)?;
            let (line, at, len) = if down { (part("col")?, part("row")?, part("len")?) } else { (part("row")?, part("col")?, part("len")?) };
            if i > 20 || len == 0 || at + len > size {
                return Err(wrong().into());
            }
            lot.add(Car { line, len, down });
            now |= (at as u64) << (i * 3);
        }
        let far: Far = if lot.cars.is_empty() { Far::default() } else { lot.all(now).unwrap_or_default().into_iter().collect() };
        Ok(lot.nearer(now, &far).map_or(Dynamic::UNIT, |(car, next)| from_json(&json!([car, place(next, car)]))))
    });
}

/// How far along its line a car is. A whole lot is one number, three bits a car.
fn place(at: u64, car: usize) -> usize {
    (at >> (car * 3) & 7) as usize
}

/// Mixes a lot's number, which is much quicker than the standard way for this many of them.
#[derive(Default)]
struct Mixed(u64);

impl Hasher for Mixed {
    fn finish(&self) -> u64 {
        self.0
    }
    fn write(&mut self, bytes: &[u8]) {
        for &byte in bytes {
            self.write_u64(u64::from(byte));
        }
    }
    fn write_u64(&mut self, n: u64) {
        let n = (self.0 ^ n).wrapping_mul(0x9e37_79b9_7f4a_7c15);
        self.0 = n ^ n >> 29;
    }
}

/// A full parking lot whose first car gets out in no fewer than some slides.
pub fn make(size: usize, cars: usize, moves: usize, random: &mut Random) -> Result<Value, String> {
    let exit = (size - 1) / 2;
    let mut known = Places::new();
    let mut best: Option<(usize, Value)> = None;
    for _ in 0..TRIES {
        let mut lot = Lot::new(size);
        lot.add(Car { line: exit, len: 2, down: false });
        let mut at = random.below(size / 2) as u64;
        let mut full = lot.cells(0, place(at, 0));
        for _ in 0..cars * 12 {
            if lot.cars.len() == cars {
                break;
            }
            let car = Car { line: random.below(size), len: if random.below(10) < 7 { 2 } else { 3 }, down: random.below(2) == 0 };
            // (One in the first car's own row would never let it past)
            if !car.down && car.line == exit {
                continue;
            }
            let along = random.below(size - car.len + 1);
            lot.add(car);
            let cells = lot.cells(lot.cars.len() - 1, along);
            if full & cells == 0 {
                full |= cells;
                at |= (along as u64) << ((lot.cars.len() - 1) * 3);
            } else {
                lot.cars.pop();
                lot.stands.pop();
            }
        }
        let Some(most) = lot.farthest(at, &mut known) else { continue };
        let wanted = most.min(moves + 3);
        if best.as_ref().is_some_and(|(far, _)| *far >= wanted) || wanted == 0 {
            continue;
        }
        let Some(all) = lot.all(at) else { continue };
        let Some(&(places, _)) = random.pick(&all.iter().filter(|(_, far)| *far == wanted).collect::<Vec<_>>()).copied() else { continue };
        // The way out, as #[car, how far along its line it goes to], by always going a slide closer
        let far: Far = all.iter().copied().collect();
        let (mut now, mut way) = (places, Vec::new());
        while let Some((car, next)) = lot.nearer(now, &far) {
            way.push([car, place(next, car)]);
            now = next;
        }
        let cars: Vec<Value> = lot.cars.iter().enumerate().map(|(i, car)| (car, place(places, i))).map(|(car, at)| json!({ "row": if car.down { at } else { car.line }, "col": if car.down { car.line } else { at }, "len": car.len, "down": car.down })).collect();
        best = Some((wanted, json!({ "rows": size, "cols": size, "cars": cars, "exit": exit, "moves": wanted, "solution": way })));
        if wanted >= moves {
            break;
        }
    }
    best.map(|(_, puzzle)| puzzle).ok_or_else(|| String::from("These cars don't fit on a board this size"))
}
