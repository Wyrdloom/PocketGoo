//! Maps of hexagons, for games that take turns: who can get where, the best places, and where borders run. A map is one list
//! with a value for each hexagon, row after row, `wide` to a row, and every other row stands half a hexagon to the right.
//! In the scene each is 1 across from side to side, with a corner toward the player, and hexagon 0 is at 0, 0.

use crate::script::{Made, num};
use rhai::{Array, Dynamic, Engine, FLOAT, INT};
use std::{cmp::Reverse, collections::BinaryHeap};

/// The most hexagons a map can have.
const MOST: usize = 10_000;
/// How far each row is from the next.
const DOWN: f32 = 0.866_025_4;

#[derive(Clone, Copy, Debug)]
pub struct Hexes {
    pub wide: i32,
    pub high: i32,
}

impl Hexes {
    pub fn count(self) -> usize {
        (self.wide * self.high) as usize
    }

    /// Its place in the scene.
    pub fn place(self, c: usize) -> [f32; 2] {
        let (row, col) = (c as i32 / self.wide, c as i32 % self.wide);
        [col as f32 + if row % 2 == 1 { 0.5 } else { 0.0 }, row as f32 * DOWN]
    }

    /// The hexagon at a place in the scene.
    pub fn at(self, x: f32, z: f32) -> Option<usize> {
        let row = (z / DOWN).round() as i32;
        let near = (row - 1..=row + 1).filter(|r| (0..self.high).contains(r)).filter_map(|r| {
            let col = (x - if r % 2 == 1 { 0.5 } else { 0.0 }).round() as i32;
            (0..self.wide).contains(&col).then(|| {
                let c = (r * self.wide + col) as usize;
                let [px, pz] = self.place(c);
                (c, (px - x).hypot(pz - z))
            })
        });
        near.min_by(|a, b| a.1.total_cmp(&b.1)).filter(|n| n.1 < 0.6).map(|n| n.0)
    }

    /// The hexagons beside one, from its right, clockwise as seen from above, or nothing past the edge.
    pub fn sides(self, c: usize) -> [Option<usize>; 6] {
        let (row, col) = (c as i32 / self.wide, c as i32 % self.wide);
        let odd = row % 2;
        [(0, 1), (1, odd), (1, odd - 1), (0, -1), (-1, odd - 1), (-1, odd)].map(|(dr, dc)| {
            let (r, k) = (row + dr, col + dc);
            ((0..self.high).contains(&r) && (0..self.wide).contains(&k)).then_some((r * self.wide + k) as usize)
        })
    }

    pub fn beside(self, c: usize) -> impl Iterator<Item = usize> {
        self.sides(c).into_iter().flatten()
    }

    /// How many steps there are between two of them.
    pub fn apart(self, a: usize, b: usize) -> i32 {
        let axial = |c: usize| {
            let (row, col) = (c as i32 / self.wide, c as i32 % self.wide);
            (col - (row - row % 2) / 2, row)
        };
        let ((aq, ar), (bq, br)) = (axial(a), axial(b));
        let (dq, dr) = (aq - bq, ar - br);
        dq.abs().max(dr.abs()).max((dq + dr).abs())
    }

    /// Those within so many steps, the closest first, with itself at the start.
    pub fn around(self, c: usize, far: i32) -> Vec<usize> {
        let (row, col) = (c as i32 / self.wide, c as i32 % self.wide);
        let mut all = Vec::new();
        for r in (row - far).max(0)..=(row + far).min(self.high - 1) {
            for k in (col - far - 1).max(0)..=(col + far + 1).min(self.wide - 1) {
                let to = (r * self.wide + k) as usize;
                let d = self.apart(c, to);
                if d <= far {
                    all.push((d, to));
                }
            }
        }
        all.sort_unstable();
        all.into_iter().map(|(_, c)| c).collect()
    }

    /// What it takes to get from some to every other, or none where nobody can. `costs` has what it takes to go onto each, and 0
    /// where it's closed. Somebody goes on as long as less than `most` has been used, so the last step may take more.
    /// `stop` is asked about each as it's reached, and ends the search with true.
    fn spread(self, costs: &[f32], from: &[usize], most: f32, mut stop: impl FnMut(usize) -> bool) -> Vec<Option<(f32, usize)>> {
        let mut best: Vec<Option<(f32, usize)>> = vec![None; self.count()];
        let mut line = BinaryHeap::new();
        let key = |d: f32| (d * 1000.0) as u64;
        for &c in from {
            best[c] = Some((0.0, c));
            line.push(Reverse((0, c)));
        }
        while let Some(Reverse((k, c))) = line.pop() {
            let Some((used, _)) = best[c].filter(|b| key(b.0) == k) else { continue };
            if stop(c) {
                break;
            }
            if used >= most {
                continue;
            }
            for to in self.beside(c).filter(|to| costs[*to] > 0.0) {
                let now = used + costs[to];
                if best[to].is_none_or(|b| now < b.0 - 0.0005) {
                    best[to] = Some((now, c));
                    line.push(Reverse((key(now), to)));
                }
            }
        }
        best
    }

    pub fn reach(self, costs: &[f32], from: &[usize], most: f32) -> Vec<f32> {
        self.spread(costs, from, most, |_| false).into_iter().map(|b| b.map_or(-1.0, |b| b.0)).collect()
    }

    /// The easiest way from one to the closest of some others, without the first. Those can be closed, such as a town.
    pub fn route(self, costs: &[f32], from: usize, to: &[usize]) -> Vec<usize> {
        let mut costs = costs.to_vec();
        for &c in to {
            // (A closed one is only somewhere to end, never on the way to another, since the search stops there)
            costs[c] = if costs[c] > 0.0 { costs[c] } else { 1.0 };
        }
        let mut end = None;
        let best = self.spread(&costs, &[from], f32::INFINITY, |c| {
            let there = to.contains(&c);
            if there { end = Some(c); }
            there
        });
        let mut way = Vec::new();
        let mut at = end;
        while let Some(c) = at.filter(|c| *c != from) {
            way.push(c);
            at = best[c].map(|b| b.1);
        }
        way.reverse();
        way
    }

    /// For each, the most that `count` of those around it add up to.
    pub fn best(self, values: &[f32], far: i32, count: usize) -> Vec<f32> {
        (0..self.count())
            .map(|c| {
                let mut near: Vec<f32> = self.around(c, far).into_iter().skip(1).map(|n| values[n]).collect();
                near.sort_by(|a, b| b.total_cmp(a));
                near.iter().take(count).sum()
            })
            .collect()
    }

    /// Every side between one that somebody owns and one that's not theirs: whose it is, its middle, and which way it runs.
    pub fn borders(self, owners: &[i64]) -> Vec<(usize, i64, [f32; 3])> {
        let mut all = Vec::new();
        for (c, &own) in owners.iter().enumerate().filter(|o| *o.1 >= 0) {
            let [x, z] = self.place(c);
            for (n, side) in self.sides(c).into_iter().enumerate() {
                if side.is_none_or(|s| owners[s] != own) {
                    let angle = n as f32 * std::f32::consts::FRAC_PI_3;
                    all.push((c, own, [x + angle.cos() * 0.5, z + angle.sin() * 0.5, -(n as f32) * 60.0]));
                }
            }
        }
        all
    }
}

fn map_of(count: usize, wide: INT) -> Made<Hexes> {
    if wide < 1 || wide > MOST as INT || count == 0 || count > MOST || count % wide as usize != 0 {
        return Err(format!("A map of hexagons is one list, `wide` for each row, with {MOST} at most").into());
    }
    Ok(Hexes { wide: wide as i32, high: (count / wide as usize) as i32 })
}
fn one_of(map: Hexes, c: INT) -> Made<usize> {
    usize::try_from(c).ok().filter(|c| *c < map.count()).ok_or_else(|| format!("There's no hexagon {c}").into())
}
fn numbers(list: &Array) -> Made<Vec<f32>> {
    list.iter().map(num).collect()
}
fn whole(list: impl IntoIterator<Item = usize>) -> Array {
    list.into_iter().map(|c| Dynamic::from_int(c as INT)).collect()
}
/// One hexagon, or a list of them.
fn some_of(map: Hexes, value: Dynamic) -> Made<Vec<usize>> {
    match value.as_int() {
        Ok(c) => Ok(vec![one_of(map, c)?]),
        Err(_) => value.into_array().map_err(|_| "Give one hexagon or a list of them")?.iter().map(|c| one_of(map, c.as_int().unwrap_or(-1))).collect(),
    }
}
fn sized(wide: INT, high: INT) -> Made<Hexes> {
    map_of(wide.max(0).saturating_mul(high.max(0)) as usize, wide)
}

/// What scripts can use of this.
pub fn register(engine: &mut Engine) {
    let point = |v: f32| Dynamic::from_float(FLOAT::from(v));
    engine.register_fn("hex_place", move |c: INT, wide: INT| -> Made<Array> {
        let map = sized(wide, c.max(0) / wide.max(1) + 1)?;
        Ok(map.place(one_of(map, c)?).map(point).to_vec())
    });
    engine.register_fn("hex_at", |x: Dynamic, z: Dynamic, wide: INT, high: INT| -> Made<INT> { Ok(sized(wide, high)?.at(num(&x)?, num(&z)?).map_or(-1, |c| c as INT)) });
    engine.register_fn("hex_apart", |a: INT, b: INT, wide: INT| -> Made<INT> {
        let map = sized(wide, a.max(b).max(0) / wide.max(1) + 1)?;
        Ok(INT::from(map.apart(one_of(map, a)?, one_of(map, b)?)))
    });
    engine.register_fn("hex_around", |c: INT, far: INT, wide: INT, high: INT| -> Made<Array> {
        let map = sized(wide, high)?;
        Ok(whole(map.around(one_of(map, c)?, far.clamp(0, 100) as i32)))
    });
    engine.register_fn("hex_reach", move |costs: Array, wide: INT, from: Dynamic, most: Dynamic| -> Made<Array> {
        let map = map_of(costs.len(), wide)?;
        Ok(map.reach(&numbers(&costs)?, &some_of(map, from)?, num(&most)?).into_iter().map(point).collect())
    });
    engine.register_fn("hex_route", |costs: Array, wide: INT, from: INT, to: Dynamic| -> Made<Array> {
        let map = map_of(costs.len(), wide)?;
        Ok(whole(map.route(&numbers(&costs)?, one_of(map, from)?, &some_of(map, to)?)))
    });
    engine.register_fn("hex_best", move |values: Array, wide: INT, far: INT, count: INT| -> Made<Array> {
        Ok(map_of(values.len(), wide)?.best(&numbers(&values)?, far.clamp(0, 6) as i32, count.max(0) as usize).into_iter().map(point).collect())
    });
    engine.register_fn("hex_borders", move |owners: Array, wide: INT| -> Made<Array> {
        let list: Vec<i64> = owners.iter().map(|o| o.as_int().unwrap_or(-1)).collect();
        let all = map_of(owners.len(), wide)?.borders(&list);
        Ok(all.into_iter().map(|(c, own, at)| [Dynamic::from_int(c as INT), Dynamic::from_int(own)].into_iter().chain(at.map(point)).collect::<Array>().into()).collect())
    });
}
