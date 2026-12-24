//! Things made of small cubes, such as a statue in a block of stone: which cube is under a finger, however the whole is turned.

use crate::{
    script::{Made, World, num, nums},
    wear::{matrix, turned},
};
use rhai::{Array, Dynamic, Engine, INT, Map};
use std::rc::Rc;

/// The first full cube a line goes through, and which side it comes in by: 0 for X, 1 for Y, and 2 for Z, with 1 or -1 for the
/// way that side faces. The cubes are 1 wide, from 0, 0, 0 to `size`, and the line is in the same places.
pub fn first(full: impl Fn([usize; 3]) -> bool, size: [usize; 3], from: [f32; 3], way: [f32; 3]) -> Option<([usize; 3], usize, i32)> {
    // Where the line goes into and out of the whole
    let (mut enter, mut leave, mut side) = (f32::MIN, f32::MAX, 0);
    for i in 0..3 {
        if way[i].abs() < 1e-9 {
            if from[i] < 0.0 || from[i] > size[i] as f32 {
                return None;
            }
            continue;
        }
        let (a, b) = (-from[i] / way[i], (size[i] as f32 - from[i]) / way[i]);
        if a.min(b) > enter {
            (enter, side) = (a.min(b), i);
        }
        leave = leave.min(a.max(b));
    }
    if enter >= leave || leave < 0.0 {
        return None;
    }
    let mut at: [i32; 3] = std::array::from_fn(|i| ((from[i] + way[i] * enter + way[i].signum() * 1e-4).floor() as i32).clamp(0, size[i] as i32 - 1));
    let step = way.map(|v| if v < 0.0 { -1 } else { 1 });
    loop {
        let here = at.map(|v| v as usize);
        if full(here) {
            return Some((here, side, -step[side]));
        }
        // On to whichever side of this cube the line meets first
        let next = |i: usize| if way[i].abs() < 1e-9 { f32::MAX } else { (at[i] as f32 + f32::from(u8::from(step[i] > 0)) - from[i]) / way[i] };
        side = (0..3).min_by(|a, b| next(*a).total_cmp(&next(*b))).unwrap_or(0);
        at[side] += step[side];
        if at[side] < 0 || at[side] >= size[side] as i32 {
            return None;
        }
    }
}

fn cube_at(world: &World, cubes: &Array, map: &Map, x: f32, y: f32) -> Made<Dynamic> {
    let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
    let size = [one("wide", 1.0)?, one("high", 1.0)?, one("deep", 1.0)?].map(|v| v.max(1.0) as usize);
    if size.iter().product::<usize>() != cubes.len() {
        return Err(format!("There are {} cubes, which isn't {} wide, {} high, and {} deep", cubes.len(), size[0], size[1], size[2]).into());
    }
    let camera = world.camera.get().ok_or("Set the camera first")?;
    let (from, way) = camera.line(x, y, world.height);
    let turn = matrix([one("turn", 0.0)?, one("tilt", 0.0)?, one("roll", 0.0)?].map(f32::to_radians));
    // (The way back from the scene to the cubes' own places)
    let back = [0, 1, 2].map(|i| [0, 1, 2].map(|j| turn[j][i]));
    let (at, each) = ([one("x", 0.0)?, one("y", 0.0)?, one("z", 0.0)?], one("size", 1.0)?.max(1e-4));
    let from = turned(&back, [0, 1, 2].map(|i| from[i] - at[i]));
    let from = [0, 1, 2].map(|i| from[i] / each + size[i] as f32 / 2.0);
    let way = turned(&back, way).map(|v| v / each);
    // (A 2.5D camera sees what's behind it too)
    let from = if camera.angle > 0.0 { from } else { [0, 1, 2].map(|i| from[i] - way[i] * 100.0) };
    let place = |[x, y, z]: [usize; 3]| x + size[0] * (y + size[1] * z);
    let full = |at: [usize; 3]| cubes[place(at)].as_int().unwrap_or(0) != 0;
    Ok(first(full, size, from, way).map_or(Dynamic::UNIT, |(at, side, out)| {
        let mut found = Map::new();
        for (name, v) in [("at", place(at)), ("x", at[0]), ("y", at[1]), ("z", at[2]), ("side", side)] {
            found.insert(name.into(), Dynamic::from_int(v as INT));
        }
        found.insert("out".into(), Dynamic::from_int(out.into()));
        found.into()
    }))
}

/// The most groups a number's mark tells apart: one, two, and three or more.
const GROUPS: INT = 3;

/// The numbers on a block's sides, packed into the one number a block has to spare: for its sides that face X, Y, and Z, a number
/// from 0 to 9 or none, how many groups it's in, and whether it's faint. `cracked` goes along.
pub fn numbered(map: &Map) -> Made<Option<f32>> {
    let list = |name: &str| map.get(name).map(|v| v.clone().into_array().map_err(|_| Box::<rhai::EvalAltResult>::from(format!("{name} is a list of 3, for the sides that face X, Y, and Z")))).transpose();
    let (numbers, groups, faint) = (list("numbers")?, list("groups")?, list("faint")?);
    let cracked = map.get("cracked").is_some_and(|v| v.as_bool().unwrap_or(false));
    if numbers.is_none() && !cracked {
        return Ok(None);
    }
    let of = |list: &Option<Array>, i: usize| list.as_ref().and_then(|l| l.get(i)).cloned();
    let mut all = 0;
    for i in 0..3 {
        // (0 is no number at all)
        let number = of(&numbers, i).and_then(|v| v.as_int().ok()).map_or(0, |v| v.clamp(0, 9) as u32 + 1);
        let group = of(&groups, i).and_then(|v| v.as_int().ok()).map_or(1, |v| v.clamp(1, GROUPS) as u32) - 1;
        let faint = u32::from(of(&faint, i).and_then(|v| v.as_bool().ok()).unwrap_or(false));
        all = all * 66 + number * 6 + group * 2 + faint;
    }
    Ok(Some((all * 2 + u32::from(cracked) + 8) as f32))
}

/// The most cubes along a side whose rows can be reasoned about.
const LONGEST: usize = 10;

/// What a row's number says: how many of its cubes are kept, and in how many groups, with 3 for three or more.
pub type Clue = Option<(u8, u8)>;

/// Reasons about which cubes of a block are kept, from the numbers of its rows. A cube is 0 once it's gone, 1 while nobody
/// knows, and 2 when it's surely kept. Rows go along X first (by Y, then Z), then along Y (by X, then Z), then along Z (by X,
/// then Y).
pub struct Rows {
    size: [usize; 3],
    /// For each way a row goes, all the ways to fill one, by how many are kept and in how many groups.
    ways: [Vec<Vec<u32>>; 3],
}

/// Something that can be told from one row.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Told {
    pub row: usize,
    pub keep: Vec<usize>,
    pub gone: Vec<usize>,
    pub why: &'static str,
}

fn groups(way: u32) -> u8 {
    (way & !(way << 1)).count_ones().min(3) as u8
}

impl Rows {
    /// None when a side is too long.
    pub fn new(size: [usize; 3]) -> Option<Self> {
        if size.iter().any(|v| *v == 0 || *v > LONGEST) {
            return None;
        }
        let ways = size.map(|long| {
            let mut ways = vec![Vec::new(); (LONGEST + 1) * 4];
            for way in 0..1u32 << long {
                ways[way.count_ones() as usize * 4 + usize::from(groups(way))].push(way);
            }
            ways
        });
        Some(Self { size, ways })
    }

    pub fn len(&self) -> usize {
        let [x, y, z] = self.size;
        y * z + x * z + x * y
    }

    pub fn is_empty(&self) -> bool {
        self.len() == 0
    }

    /// The cubes of a row, and which way it goes.
    fn cubes(&self, row: usize) -> (usize, impl Iterator<Item = usize> + use<>) {
        let [x, y, z] = self.size;
        let (side, first, step) = if row < y * z {
            (0, row * x, 1)
        } else if row < y * z + x * z {
            let row = row - y * z;
            (1, row % x + row / x * x * y, x)
        } else {
            (2, row - y * z - x * z, x * y)
        };
        (side, (0..self.size[side]).map(move |i| first + i * step))
    }

    /// The three rows through a cube.
    pub fn through(&self, cube: usize) -> [usize; 3] {
        let [wide, high, deep] = self.size;
        let (x, y, z) = (cube % wide, cube / wide % high, cube / wide / high);
        [y + high * z, high * deep + x + wide * z, high * deep + wide * deep + x + wide * y]
    }

    pub fn clues(&self, kept: &[u8]) -> Vec<Clue> {
        (0..self.len()).map(|row| {
            let way = self.cubes(row).1.enumerate().fold(0, |way, (i, cube)| way | u32::from(kept[cube] != 0) << i);
            Some((way.count_ones() as u8, groups(way)))
        }).collect()
    }

    /// What a row tells that isn't known yet: as bits, the cubes surely kept and those surely gone.
    fn tell(&self, row: usize, clue: (u8, u8), cubes: &[u8]) -> (u32, u32) {
        let (side, line) = self.cubes(row);
        let (mut kept, mut left) = (0, 0);
        for (i, cube) in line.enumerate() {
            kept |= u32::from(cubes[cube] == 2) << i;
            left |= u32::from(cubes[cube] != 0) << i;
        }
        let (mut always, mut ever) = (u32::MAX, 0);
        for way in self.ways[side].get(usize::from(clue.0) * 4 + usize::from(clue.1.min(3))).into_iter().flatten() {
            if way & kept == kept && way & !left == 0 {
                (always, ever) = (always & way, ever | way);
            }
        }
        // (With no way at all, something was chipped that shouldn't have been, and the row tells nothing)
        if ever == 0 && always == u32::MAX { (0, 0) } else { (always & !kept, left & !ever) }
    }

    /// Goes on for as long as some row tells something. No guess is ever made, so what's still 1 can't be told.
    pub fn reason(&self, clues: &[Clue], cubes: &mut [u8]) {
        let mut waits: Vec<usize> = (0..self.len()).collect();
        let mut waiting = vec![true; self.len()];
        while let Some(row) = waits.pop() {
            waiting[row] = false;
            let Some(clue) = clues[row] else { continue };
            let (keep, gone) = self.tell(row, clue, cubes);
            if keep | gone == 0 {
                continue;
            }
            for (i, cube) in self.cubes(row).1.enumerate() {
                if (keep | gone) >> i & 1 == 0 {
                    continue;
                }
                cubes[cube] = if keep >> i & 1 == 1 { 2 } else { 0 };
                for other in self.through(cube) {
                    if other != row && !waiting[other] {
                        waiting[other] = true;
                        waits.push(other);
                    }
                }
            }
        }
    }

    /// Whether the numbers alone lead to the whole answer.
    pub fn solves(&self, clues: &[Clue]) -> bool {
        let mut cubes = vec![1; self.size.iter().product()];
        self.reason(clues, &mut cubes);
        !cubes.contains(&1)
    }

    /// Takes away numbers that aren't needed, all but a part of them.
    pub fn fewer(&self, clues: &[Clue], spare: f64, seed: u64) -> Vec<Clue> {
        let mut random = crate::random::Random::new(seed);
        let mut clues = clues.to_vec();
        let mut order: Vec<usize> = (0..self.len()).collect();
        random.shuffle(&mut order);
        for row in order {
            // (Drawn for every row, so the choice doesn't hang on which could go)
            let keep = random.part() < spare;
            if keep {
                continue;
            }
            let was = clues[row].take();
            if !self.solves(&clues) {
                clues[row] = was;
            }
        }
        clues
    }

    /// The easiest thing that can be told now, and why.
    pub fn next(&self, clues: &[Clue], cubes: &[u8]) -> Option<Told> {
        let hard = |why: &str| ["none", "done", "all", "middle", "far", "groups"].iter().position(|w| *w == why);
        (0..self.len()).filter_map(|row| {
            let clue = clues[row]?;
            let (keep, gone) = self.tell(row, clue, cubes);
            if keep | gone == 0 {
                return None;
            }
            let line: Vec<usize> = self.cubes(row).1.collect();
            let some = |bits: u32| line.iter().enumerate().filter(|(i, _)| bits >> i & 1 == 1).map(|(_, cube)| *cube).collect::<Vec<_>>();
            let count = |least: u8| line.iter().filter(|c| cubes[**c] >= least).count();
            let why = if clue.0 == 0 {
                "none"
            } else if count(2) == usize::from(clue.0) {
                "done"
            } else if count(1) == usize::from(clue.0) {
                "all"
            } else if clue.1 > 1 {
                "groups"
            } else if keep != 0 {
                "middle"
            } else {
                "far"
            };
            Some(Told { row, keep: some(keep), gone: some(gone), why })
        }).min_by_key(|told| (hard(told.why), usize::MAX - told.keep.len() - told.gone.len()))
    }
}

fn whole(list: &Array) -> Vec<INT> {
    list.iter().map(|v| v.as_int().unwrap_or(0)).collect()
}
fn rows_of(map: &Map, cubes: usize) -> Made<Rows> {
    let one = |name: &str| map.get(name).map_or(Ok(1.0), num).map(|v| v.max(0.0) as usize);
    let size = [one("wide")?, one("high")?, one("deep")?];
    if size.iter().product::<usize>() != cubes {
        return Err(format!("There are {cubes} cubes, which isn't {} wide, {} high, and {} deep", size[0], size[1], size[2]).into());
    }
    Rows::new(size).ok_or_else(|| format!("Rows can be {LONGEST} cubes long at most").into())
}
/// A clue as the script has it: how many are kept, times 4, and the groups they're in, or -1 for a row without a number.
fn clues_of(list: &Array, rows: &Rows) -> Made<Vec<Clue>> {
    if list.len() != rows.len() {
        return Err(format!("There are {} rows, but {} numbers for them", rows.len(), list.len()).into());
    }
    Ok(whole(list).into_iter().map(|v| (v >= 0).then_some(((v / 4).min(200) as u8, (v % 4) as u8))).collect())
}
fn list_of(clues: &[Clue]) -> Array {
    clues.iter().map(|c| Dynamic::from_int(c.map_or(-1, |(n, g)| INT::from(n) * 4 + INT::from(g)))).collect()
}
fn known(cubes: &Array) -> Vec<u8> {
    whole(cubes).into_iter().map(|v| v.clamp(0, 2) as u8).collect()
}

fn register_rows(engine: &mut Engine) {
    engine.register_fn("cube_clues", |cubes: Array, map: Map| {
        let rows = rows_of(&map, cubes.len())?;
        Made::Ok(list_of(&rows.clues(&known(&cubes))))
    });
    engine.register_fn("cube_fewer", |clues: Array, map: Map, spare: Dynamic, seed: INT| {
        let rows = rows_of(&map, ["wide", "high", "deep"].iter().map(|n| map.get(*n).map_or(Ok(1.0), num).map(|v| v as usize)).product::<Made<usize>>()?)?;
        let fewer = rows.fewer(&clues_of(&clues, &rows)?, f64::from(num(&spare)?), seed as u64);
        Made::Ok(list_of(&fewer))
    });
    engine.register_fn("cube_reason", |cubes: Array, clues: Array, map: Map| {
        let rows = rows_of(&map, cubes.len())?;
        let mut cubes = known(&cubes);
        rows.reason(&clues_of(&clues, &rows)?, &mut cubes);
        Made::Ok(cubes.into_iter().map(|v| Dynamic::from_int(v.into())).collect::<Array>())
    });
    engine.register_fn("cube_next", |cubes: Array, clues: Array, map: Map| {
        let rows = rows_of(&map, cubes.len())?;
        Made::Ok(rows.next(&clues_of(&clues, &rows)?, &known(&cubes)).map_or(Dynamic::UNIT, |told| {
            let list = |v: Vec<usize>| Dynamic::from_array(v.into_iter().map(|v| Dynamic::from_int(v as INT)).collect());
            let (side, line) = rows.cubes(told.row);
            let line: Vec<usize> = line.collect();
            Map::from([("row".into(), Dynamic::from_int(told.row as INT)), ("side".into(), Dynamic::from_int(side as INT)), ("cubes".into(), list(line)), ("keep".into(), list(told.keep)), ("gone".into(), list(told.gone)), ("why".into(), told.why.into())]).into()
        }))
    });
}

pub(crate) fn register(engine: &mut Engine, world: &Rc<World>) {
    register_rows(engine);
    let w1 = world.clone();
    engine.register_fn("cube_at", move |cubes: Array, map: Map, x: Dynamic, y: Dynamic| cube_at(&w1, &cubes, &map, num(&x)?, num(&y)?));
    engine.register_fn("place_on", |map: Map, x: Dynamic, y: Dynamic, z: Dynamic| {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let (at, size) = ([one("x", 0.0)?, one("y", 0.0)?, one("z", 0.0)?], one("size", 1.0)?);
        let moved = turned(&matrix([one("turn", 0.0)?, one("tilt", 0.0)?, one("roll", 0.0)?].map(f32::to_radians)), nums([x, y, z])?.map(|v| v * size));
        Made::Ok([0, 1, 2].map(|i| Dynamic::from_float((at[i] + moved[i]).into())).to_vec())
    });
}
