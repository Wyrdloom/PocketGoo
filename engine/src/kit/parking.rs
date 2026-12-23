use crate::Random;
use serde_json::{Value, json};
use std::{collections::HashMap, hash::{BuildHasherDefault, Hasher}};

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
}

impl Lot {
    fn cells(&self, car: usize, at: usize) -> u64 {
        let Car { line, len, down } = self.cars[car];
        (at..at + len).fold(0, |mask, i| mask | 1 << if down { i * self.size + line } else { line * self.size + i })
    }

    /// Everywhere the cars can get to with one slide of one car, however far it goes.
    fn slides(&self, at: u64, mut found: impl FnMut(u64)) {
        let full = (0..self.cars.len()).fold(0, |mask, car| mask | self.cells(car, place(at, car)));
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

    /// Every way the cars can stand from here, with how many slides each is from the first car's way out being open.
    fn all(&self, start: u64) -> Option<Vec<(u64, usize)>> {
        let mut known: HashMap<u64, usize, BuildHasherDefault<Mixed>> = HashMap::default();
        known.insert(start, 0);
        let mut all = vec![start];
        let mut i = 0;
        while i < all.len() {
            self.slides(all[i], |next| {
                known.entry(next).or_insert_with(|| {
                    all.push(next);
                    all.len() - 1
                });
            });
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
            self.slides(all[at], |next| {
                let to = known[&next];
                if far[to] == usize::MAX {
                    far[to] = far[at] + 1;
                    line.push(to);
                }
            });
            i += 1;
        }
        Some(all.into_iter().zip(far).filter(|(_, far)| *far < usize::MAX).collect())
    }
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
    let mut best: Option<(usize, Value)> = None;
    for _ in 0..TRIES {
        let mut lot = Lot { size, cars: vec![Car { line: exit, len: 2, down: false }] };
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
            lot.cars.push(car);
            let cells = lot.cells(lot.cars.len() - 1, along);
            if full & cells == 0 {
                full |= cells;
                at |= (along as u64) << ((lot.cars.len() - 1) * 3);
            } else {
                lot.cars.pop();
            }
        }
        let Some(all) = lot.all(at) else { continue };
        let most = all.iter().map(|(_, far)| *far).max().unwrap_or(0);
        let wanted = most.min(moves + 3);
        if best.as_ref().is_some_and(|(far, _)| *far >= wanted) || wanted == 0 {
            continue;
        }
        let Some(&(places, _)) = random.pick(&all.iter().filter(|(_, far)| *far == wanted).collect::<Vec<_>>()).copied() else { continue };
        // The way out, as #[car, how far along its line it goes to], by always going a slide closer
        let far: HashMap<u64, usize, BuildHasherDefault<Mixed>> = all.iter().copied().collect();
        let (mut now, mut way) = (places, Vec::new());
        while far[&now] > 0 {
            let mut next = now;
            lot.slides(now, |to| if far[&to] < far[&next] { next = to });
            if let Some(car) = (0..lot.cars.len()).find(|&car| place(now, car) != place(next, car)) {
                way.push([car, place(next, car)]);
            }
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
