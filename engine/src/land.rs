//! Hills, beaches, and valleys: ground with a height for every place, drawn as one smooth piece and walked on. A script says
//! what it's made of (hills, hollows, and ways), and the heights are worked out once. Its left far corner is at 0, 0.

use crate::script::{Made, World, num, nums};
use rhai::{Array, Dynamic, Engine, INT, Map};
use std::{
    cell::Cell,
    cmp::Ordering,
    collections::BinaryHeap,
    rc::Rc,
};

/// The most points it can have across or down, the most things it can be made of, and the most lands a game keeps.
const MOST_POINTS: usize = 260;
const MOST_PARTS: usize = 600;
const MOST_LANDS: usize = 6;
/// How many points are looked at around the end of a way first, in case it's shut in.
const SHUT_IN: usize = 4000;
/// How many kinds of ground there can be.
pub const KINDS: usize = 12;

/// How much farther it is to a square's corner than to its side. It stays rounded: the exact number breaks ties between ways
/// that are as long as each other differently, which changes the maps games already have.
#[allow(clippy::approx_constant)]
const ASLANT: f32 = 1.4142;

/// A kind of ground: its color, the color of its cliffs, and what it looks made of (0 plain, 1 sand, 2 grass, 3 rock, 4 glowing).
#[derive(Clone, Debug, PartialEq)]
pub struct Kind {
    pub name: String,
    pub color: [f32; 4],
    pub cliff: [f32; 4],
    pub look: u8,
}
const LOOKS: [&str; 5] = ["plain", "sand", "grass", "rock", "glow"];

#[derive(Clone, Debug)]
pub struct Land {
    /// A number no other land has, so a drawing of it can be kept.
    pub id: usize,
    version: INT,
    /// How many points it has across and down, and how far apart they are.
    pub cols: usize,
    pub rows: usize,
    pub step: f32,
    pub high: Vec<f32>,
    /// Which of `kinds` each point is.
    pub made: Vec<u8>,
    pub kinds: Vec<Kind>,
    /// Round holes that neither the ground nor water is drawn over, such as the cup of a golf hole: where, and how wide from the middle.
    pub pits: Vec<[f32; 3]>,
    /// Round things nobody can walk through: where, and how wide from the middle.
    solid: Vec<[f32; 3]>,
    /// The places in `solid` near each square of 4 by 4.
    near: Vec<Vec<u16>>,
}

impl PartialEq for Land {
    fn eq(&self, other: &Self) -> bool {
        self.id == other.id
    }
}

/// How somebody gets about.
#[derive(Clone, Copy, Debug)]
pub struct Walker {
    pub size: f32,
    /// The steepest they can go up, as height for each unit along.
    pub climb: f32,
    /// The lowest ground they can stand on, such as how deep they wade.
    pub least: f32,
    /// How high the water is that they go over, for somebody who floats.
    pub floats: f32,
}

/// Soft random heights from -1 to 1, always the same for the same place and seed.
fn noise(x: f32, z: f32, seed: f32) -> f32 {
    let dot = |x: f32, z: f32| {
        let v = (x * 127.1 + z * 311.7 + seed * 74.7).sin() * 43758.547;
        (v - v.floor()) * 2.0 - 1.0
    };
    let (cx, cz) = (x.floor(), z.floor());
    let ease = |t: f32| t * t * (3.0 - 2.0 * t);
    let (tx, tz) = (ease(x - cx), ease(z - cz));
    let far = dot(cx, cz) * (1.0 - tx) + dot(cx + 1.0, cz) * tx;
    let near = dot(cx, cz + 1.0) * (1.0 - tx) + dot(cx + 1.0, cz + 1.0) * tx;
    far * (1.0 - tz) + near * tz
}

/// How far a point is from a line, and how far along it the closest place is, from 0 to 1.
fn aside(p: [f32; 2], a: [f32; 2], b: [f32; 2]) -> (f32, f32) {
    let (dx, dz) = (b[0] - a[0], b[1] - a[1]);
    let t = (((p[0] - a[0]) * dx + (p[1] - a[1]) * dz) / (dx * dx + dz * dz).max(1e-6)).clamp(0.0, 1.0);
    ((p[0] - a[0] - dx * t).hypot(p[1] - a[1] - dz * t), t)
}

/// How far out a point is, made ragged by `times`: 1 with some noise that's never more than `most`. Working the noise out takes
/// most of a land's time, so it's left out where even the most of it would leave the point well inside or well outside.
fn ragged_by(q: f32, most: f32, [inside, outside]: [f32; 2], times: impl FnOnce() -> f32) -> f32 {
    if q * (1.0 + most) < inside - 0.001 || q * (1.0 - most) > outside + 0.001 { q } else { q * times() }
}

fn soft(t: f32) -> f32 {
    let t = t.clamp(0.0, 1.0);
    t * t * (3.0 - 2.0 * t)
}

impl Land {
    pub fn wide(&self) -> f32 {
        (self.cols - 1) as f32 * self.step
    }
    pub fn deep(&self) -> f32 {
        (self.rows - 1) as f32 * self.step
    }

    /// How high the ground is at a place. Past an edge, it's as high as the edge.
    pub fn at(&self, x: f32, z: f32) -> f32 {
        let (x, z) = ((x / self.step).clamp(0.0, (self.cols - 1) as f32), (z / self.step).clamp(0.0, (self.rows - 1) as f32));
        let (c, r) = ((x as usize).min(self.cols - 2), (z as usize).min(self.rows - 2));
        let (tx, tz) = (x - c as f32, z - r as f32);
        let h = |c: usize, r: usize| self.high[r * self.cols + c];
        // (On the same two triangles as it's drawn with, so nobody floats)
        if tx + tz <= 1.0 {
            h(c, r) + (h(c + 1, r) - h(c, r)) * tx + (h(c, r + 1) - h(c, r)) * tz
        } else {
            h(c + 1, r + 1) + (h(c, r + 1) - h(c + 1, r + 1)) * (1.0 - tx) + (h(c + 1, r) - h(c + 1, r + 1)) * (1.0 - tz)
        }
    }

    /// How much it rises to the right and to the front there.
    pub fn slope(&self, x: f32, z: f32) -> [f32; 2] {
        let e = self.step * 0.6;
        [(self.at(x + e, z) - self.at(x - e, z)) / (2.0 * e), (self.at(x, z + e) - self.at(x, z - e)) / (2.0 * e)]
    }

    fn steep(&self, x: f32, z: f32) -> f32 {
        let [dx, dz] = self.slope(x, z);
        dx.hypot(dz)
    }

    pub fn kind(&self, x: f32, z: f32) -> &str {
        &self.kinds[self.made_at(x, z)].name
    }
    /// Which of its kinds it's made of there.
    pub fn made_at(&self, x: f32, z: f32) -> usize {
        let at = |v: f32, most: usize| ((v / self.step).round().max(0.0) as usize).min(most - 1);
        self.made[at(z, self.rows) * self.cols + at(x, self.cols)].into()
    }

    fn inside(&self, x: f32, z: f32) -> bool {
        x > self.step && z > self.step && x < self.wide() - self.step && z < self.deep() - self.step
    }

    fn cell(&self, x: f32, z: f32) -> Option<usize> {
        let across = (self.wide() / 4.0) as usize + 1;
        (x >= 0.0 && z >= 0.0).then(|| (z / 4.0) as usize * across + (x / 4.0) as usize).filter(|&i| i < self.near.len())
    }

    /// Something solid that somebody so large would stand in.
    fn bump(&self, x: f32, z: f32, size: f32, more: &[[f32; 3]]) -> Option<[f32; 3]> {
        let hit = |s: &&[f32; 3]| (s[0] - x).hypot(s[1] - z) < s[2] + size;
        let own = self.cell(x, z).and_then(|i| self.near[i].iter().map(|&n| &self.solid[usize::from(n)]).find(|s| hit(s)));
        own.or_else(|| more.iter().find(|s| hit(s))).copied()
    }

    /// Whether somebody can go from one place to another close by.
    fn can(&self, from: [f32; 2], to: [f32; 2], who: Walker) -> bool {
        if !self.inside(to[0], to[1]) {
            return false;
        }
        let far = (to[0] - from[0]).hypot(to[1] - from[1]).max(1e-6);
        let here = self.at(from[0], from[1]).max(who.floats);
        // (Looked at a little further on too, so a tall step isn't crept up)
        let ahead = 0.35f32.max(far);
        let rise = |d: f32| (self.at(from[0] + (to[0] - from[0]) / far * d, from[1] + (to[1] - from[1]) / far * d).max(who.floats) - here) / d;
        let there = self.at(to[0], to[1]).max(who.floats);
        // (Nor does going along a cliff get anybody up it, though whoever is on one already isn't held there)
        (there >= who.least || there >= here) && rise(far) <= who.climb && rise(ahead) <= who.climb && (there - here < far * 0.05 || self.steep(to[0], to[1]) <= who.climb * 1.4 || self.steep(from[0], from[1]) > who.climb * 1.4)
    }

    /// Moves somebody, who slides along what's in their way. Gives where they end up.
    pub fn walk(&self, from: [f32; 2], by: [f32; 2], who: Walker, more: &[[f32; 3]]) -> [f32; 2] {
        let far = by[0].hypot(by[1]);
        let steps = (far / 0.2).ceil().clamp(1.0, 40.0);
        let step = [by[0] / steps, by[1] / steps];
        let mut at = from;
        for _ in 0..steps as usize {
            for turn in [0.0f32, 0.5, -0.5, 1.0, -1.0, 1.35, -1.35] {
                let (sin, cos) = turn.sin_cos();
                let slow = if turn == 0.0 { 1.0 } else { cos.max(0.25) };
                let mut to = [at[0] + (step[0] * cos - step[1] * sin) * slow, at[1] + (step[0] * sin + step[1] * cos) * slow];
                // (Pushed around round things)
                if let Some(s) = self.bump(to[0], to[1], who.size, more) {
                    let (dx, dz) = (to[0] - s[0], to[1] - s[1]);
                    let off = dx.hypot(dz).max(0.01);
                    let edge = (s[2] + who.size + 0.002) / off;
                    to = [s[0] + dx * edge, s[1] + dz * edge];
                    let was = (at[0] - s[0]).hypot(at[1] - s[1]) < s[2] + who.size;
                    if !was && (to[0] - at[0]).hypot(to[1] - at[1]) > 0.4 {
                        continue;
                    }
                }
                if self.can(at, to, who) {
                    at = to;
                    break;
                }
            }
        }
        at
    }

    /// Whether it falls or rises like a cliff beside a point, where a foot can slip.
    fn edge(&self, i: usize, climb: f32, floats: f32) -> bool {
        let steep = climb.clamp(0.5, 4.0) * self.step * 1.3;
        [i.checked_sub(1), Some(i + 1), i.checked_sub(self.cols), Some(i + self.cols)].into_iter().flatten().filter_map(|j| self.high.get(j)).any(|h| (h.max(floats) - self.high[i].max(floats)).abs() > steep)
    }

    /// Whether somebody can go straight from one place to another.
    fn straight(&self, from: [f32; 2], to: [f32; 2], who: Walker, more: &[[f32; 3]]) -> bool {
        let far = (to[0] - from[0]).hypot(to[1] - from[1]);
        let steps = (far / (self.step * 0.5)).ceil().max(1.0);
        let place = |n: f32| [from[0] + (to[0] - from[0]) * n / steps, from[1] + (to[1] - from[1]) * n / steps];
        (0..steps as usize).all(|n| {
            let (a, b) = (place(n as f32), place(n as f32 + 1.0));
            let at = |v: f32, most: usize| ((v / self.step).round().max(0.0) as usize).min(most - 1);
            !self.edge(at(b[1], self.rows) * self.cols + at(b[0], self.cols), who.climb, who.floats) &&
            self.can(a, b, who) && self.at(b[0], b[1]).max(who.floats) >= who.least && self.bump(b[0], b[1], who.size, more).is_none()
        })
    }

    /// The best way from one place to another, as places to go straight to, one after another. `links` are ways through that
    /// aren't walked, such as a crack or a boat, each from x, z to x, z: going into one gives its number after the place.
    /// Nothing when there's no way.
    pub fn way(&self, from: [f32; 2], to: [f32; 2], who: Walker, more: &[[f32; 3]], links: &[[f32; 4]], close: f32) -> Vec<([f32; 2], Option<usize>)> {
        let (cols, rows) = (self.cols, self.rows);
        let place = |i: usize| [(i % cols) as f32 * self.step, (i / cols) as f32 * self.step];
        let index = |p: [f32; 2]| (p[1] / self.step).round().clamp(0.0, (rows - 1) as f32) as usize * cols + (p[0] / self.step).round().clamp(0.0, (cols - 1) as f32) as usize;
        // What can be stood on is worked out as it's reached, but for what's in the way just now
        let mut open: Vec<Option<bool>> = vec![None; cols * rows];
        for s in more {
            let off = s[2] + who.size;
            let from = |v: f32, most: usize| (((v - off) / self.step).ceil().max(0.0) as usize).min(most);
            let to = |v: f32, most: usize| (((v + off) / self.step).floor() + 1.0).clamp(0.0, most as f32) as usize;
            for r in from(s[1], rows)..to(s[1], rows) {
                for c in from(s[0], cols)..to(s[0], cols) {
                    let (dx, dz) = (c as f32 * self.step - s[0], r as f32 * self.step - s[1]);
                    if dx * dx + dz * dz < off * off {
                        open[r * cols + c] = Some(false);
                    }
                }
            }
        }
        let mut stands = |i: usize| *open[i].get_or_insert_with(|| {
            let [x, z] = place(i);
            self.inside(x, z) && self.high[i].max(who.floats) >= who.least && self.bump(x, z, who.size, &[]).is_none()
        });
        // The point closest to a place that can be stood on
        let mut closest = |p: [f32; 2]| {
            let i = index(p);
            let (c, r) = ((i % cols) as i32, (i / cols) as i32);
            (-3..=3i32).flat_map(|dr| (-3..=3i32).map(move |dc| (c + dc, r + dr))).filter(|&(c, r)| c >= 0 && r >= 0 && c < cols as i32 && r < rows as i32).map(|(c, r)| r as usize * cols + c as usize).filter(|&i| stands(i)).min_by(|&a, &b| {
                let far = |i: usize| (place(i)[0] - p[0]).hypot(place(i)[1] - p[1]) + (self.high[i] - self.at(p[0], p[1])).abs() * 0.5;
                far(a).total_cmp(&far(b))
            })
        };
        let Some(start) = closest(from) else { return Vec::new() };
        let ends: Vec<(usize, usize)> = links.iter().map(|l| (closest([l[0], l[1]]).unwrap_or(usize::MAX), closest([l[2], l[3]]).unwrap_or(usize::MAX))).collect();
        // The least there can still be to go, by foot or through a link
        let apart = |a: [f32; 2], b: [f32; 2]| (a[0] - b[0]).hypot(a[1] - b[1]);
        let known: Vec<(usize, usize)> = ends.iter().copied().filter(|&(a, b)| a != usize::MAX && b != usize::MAX).collect();
        let after = known.iter().map(|&(_, b)| apart(place(b), to)).fold(f32::MAX, f32::min);
        let quickest = |i: usize| known.iter().map(|&(a, _)| apart(place(i), place(a)) + after).fold(apart(place(i), to), f32::min);
        let mut steep = vec![f32::NAN; cols * rows];
        // Whether somebody can go from a point to the one beside it, and how much it rises
        let mut rises = |i: usize, j: usize, stands: &mut dyn FnMut(usize) -> bool| -> Option<f32> {
            let (c, r, nc, nr) = (i % cols, i / cols, j % cols, j / cols);
            let aslant = c != nc && r != nr;
            let far = self.step * if aslant { ASLANT } else { 1.0 };
            let rise = (self.high[j].max(who.floats) - self.high[i].max(who.floats)) / far;
            // (A little to spare, since nobody walks exactly on the points)
            if rise > who.climb * 0.85 || !stands(j) || (aslant && !(stands(r * cols + nc) || stands(nr * cols + c))) {
                return None;
            }
            if rise > 0.05 {
                for k in [i, j] {
                    if steep[k].is_nan() {
                        let [x, z] = place(k);
                        steep[k] = self.steep(x, z);
                    }
                }
                if steep[j] > who.climb * 1.19 && steep[i] <= who.climb * 1.19 {
                    return None;
                }
            }
            Some(rise)
        };
        let beside = |i: usize| {
            let (c, r) = ((i % cols) as i32, (i / cols) as i32);
            [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)].into_iter().map(move |(dc, dr)| (c + dc, r + dr)).filter(|&(c, r)| c >= 0 && r >= 0 && c < cols as i32 && r < rows as i32).map(|(c, r)| r as usize * cols + c as usize)
        };
        let there = |i: usize| apart(place(i), to) <= close.max(self.step * 0.75);
        // Back from the end a little first: when that's shut in, there's no need to look everywhere for a way to it
        let off = close.max(self.step * 0.75);
        let around = |v: f32, most: usize| (((v - off) / self.step).floor().max(0.0) as usize).min(most - 1)..=(((v + off) / self.step).ceil().max(0.0) as usize).min(most - 1);
        let mut seen = vec![false; cols * rows];
        let mut back: Vec<usize> = Vec::new();
        for i in around(to[1], rows).flat_map(|r| around(to[0], cols).map(move |c| r * cols + c)) {
            if there(i) && stands(i) {
                seen[i] = true;
                back.push(i);
            }
        }
        let mut n = 0;
        while n < back.len() && n < SHUT_IN && !seen[start] {
            let j = back[n];
            n += 1;
            for i in beside(j) {
                if !seen[i] && stands(i) && rises(i, j, &mut stands).is_some() {
                    seen[i] = true;
                    back.push(i);
                }
            }
            for &(a, b) in &known {
                if b == j && !seen[a] {
                    seen[a] = true;
                    back.push(a);
                }
            }
        }
        if n == back.len() && !seen[start] {
            return Vec::new();
        }
        // (What each point is like is kept, since many ways lead to it)
        let mut least = vec![f32::NAN; cols * rows];
        let mut edges: Vec<Option<bool>> = vec![None; cols * rows];
        let mut cost = vec![f32::MAX; cols * rows];
        let mut came: Vec<(u32, u16)> = vec![(u32::MAX, u16::MAX); cols * rows];
        let mut next = BinaryHeap::new();
        cost[start] = 0.0;
        least[start] = quickest(start);
        next.push(Near(least[start], start));
        let mut end = None;
        while let Some(Near(so_far, i)) = next.pop() {
            if so_far > cost[i] + least[i] + 1e-3 {
                continue;
            }
            if there(i) {
                end = Some(i);
                break;
            }
            let mut go = |j: usize, more: f32, link: u16| {
                if cost[i] + more < cost[j] {
                    cost[j] = cost[i] + more;
                    came[j] = (i as u32, link);
                    if least[j].is_nan() {
                        least[j] = quickest(j);
                    }
                    next.push(Near(cost[j] + least[j], j));
                }
            };
            for j in beside(i) {
                let Some(rise) = rises(i, j, &mut stands) else { continue };
                let far = self.step * if i % cols != j % cols && i / cols != j / cols { ASLANT } else { 1.0 };
                // (Not along an edge, when there's room to keep off it)
                go(j, far * (1.0 + rise.abs() * 0.5) * if *edges[j].get_or_insert_with(|| self.edge(j, who.climb, who.floats)) { 3.0 } else { 1.0 }, u16::MAX);
            }
            for (n, &(a, b)) in ends.iter().enumerate() {
                if a == i && b != usize::MAX {
                    go(b, 3.0, n as u16);
                }
            }
        }
        let Some(mut i) = end else { return Vec::new() };
        // Back along the way it came, and only the turns that are needed
        let mut all = vec![(place(i), None)];
        while came[i].0 != u32::MAX {
            let (before, link) = came[i];
            i = before as usize;
            all.push((place(i), (link != u16::MAX).then_some(usize::from(link))));
        }
        all.reverse();
        let mut out = Vec::new();
        let mut i = 0;
        while i + 1 < all.len() {
            if all[i].1.is_some() {
                out.push(all[i]);
                i += 1;
                continue;
            }
            let mut j = i + 1;
            while all[j].1.is_none() && j + 1 < all.len() && j - i < 40 && self.straight(all[i].0, all[j + 1].0, Walker { climb: who.climb * 0.9, ..who }, more) {
                j += 1;
            }
            if all[j].1.is_none() {
                out.push(all[j]);
            }
            i = j;
        }
        if out.is_empty() {
            out.push((place(start), None));
        }
        out
    }

    /// Where a line from somewhere first meets the ground, within so far.
    pub fn meets(&self, from: [f32; 3], way: [f32; 3], most: f32) -> Option<[f32; 3]> {
        let at = |t: f32| [from[0] + way[0] * t, from[1] + way[1] * t, from[2] + way[2] * t];
        let mut last = 0.0;
        let mut t = 0.0;
        while t < most {
            let p = at(t);
            if p[1] < self.at(p[0], p[2]) {
                let (mut low, mut high) = (last, t);
                for _ in 0..8 {
                    let mid = (low + high) / 2.0;
                    let p = at(mid);
                    if p[1] < self.at(p[0], p[2]) { high = mid } else { low = mid }
                }
                return Some(at(high));
            }
            last = t;
            t += 0.3;
        }
        None
    }
}

/// A point and what it takes to get there. The least comes first.
struct Near(f32, usize);
impl PartialEq for Near {
    fn eq(&self, other: &Self) -> bool {
        self.cmp(other) == Ordering::Equal
    }
}
impl Eq for Near {}
impl PartialOrd for Near {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        Some(self.cmp(other))
    }
}
impl Ord for Near {
    fn cmp(&self, other: &Self) -> Ordering {
        other.0.total_cmp(&self.0).then(other.1.cmp(&self.1))
    }
}

thread_local!(static NEXT: Cell<usize> = const { Cell::new(1) });

fn list(map: &Map, name: &str) -> Made<Array> {
    match map.get(name) {
        None => Ok(Array::new()),
        Some(v) => v.clone().into_array().map_err(|_| format!("{name} is a list").into()),
    }
}
fn numbers<const N: usize>(value: Dynamic, about: &str) -> Made<[f32; N]> {
    let all = value.into_array().map_err(|_| about.to_string())?;
    if all.len() < N {
        return Err(about.into());
    }
    let mut out = [0.0; N];
    for (to, from) in out.iter_mut().zip(&all) {
        *to = num(from)?;
    }
    Ok(out)
}

impl World {
    /// Works out a land from what a script says it's made of.
    fn shape_land(&self, name: &str, version: INT, map: &Map) -> Made<Land> {
        let one = |map: &Map, name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let step = one(map, "step", 1.0)?.clamp(0.2, 8.0);
        let (wide, deep) = (one(map, "wide", 40.0)?, one(map, "deep", 40.0)?);
        let (cols, rows) = ((wide / step).round() as usize + 1, (deep / step).round() as usize + 1);
        if cols < 3 || rows < 3 || cols > MOST_POINTS || rows > MOST_POINTS {
            return Err(format!("The land {name} would have {cols} by {rows} points. It can have 3 to {MOST_POINTS} each way: change wide, deep, or step").into());
        }
        let mut kinds = Vec::new();
        for one in list(map, "kinds")? {
            let about = one.try_cast::<Map>().ok_or("Each of a land's kinds is #{ name, color, cliff, look }")?;
            let text = |name: &str| about.get(name).map(Dynamic::to_string);
            let color = text("color").unwrap_or_else(|| "#cccccc".into());
            let look = text("look").unwrap_or_else(|| "plain".into());
            kinds.push(Kind {
                name: text("name").unwrap_or_default(),
                cliff: self.color(&text("cliff").unwrap_or_else(|| color.clone()))?,
                color: self.color(&color)?,
                look: LOOKS.iter().position(|l| *l == look).ok_or_else(|| format!("Ground can't look like {look}, only {}", LOOKS.join(", ")))? as u8,
            });
        }
        if kinds.is_empty() || kinds.len() > KINDS {
            return Err(format!("A land has 1 to {KINDS} kinds of ground").into());
        }
        let known = |name: &str| kinds.iter().position(|k| k.name == name).map(|i| i as u8).ok_or_else(|| format!("The land has no kind named {name}"));
        let named = |map: &Map| -> Made<Option<u8>> { Ok(map.get("kind").map(|k| known(&k.to_string())).transpose()?) };
        let seed = one(map, "seed", 0.0)? % 1000.0;
        let mut high = vec![one(map, "base", 0.0)?; cols * rows];
        let mut made = vec![0u8; cols * rows];
        let parts = list(map, "parts")?;
        if parts.len() > MOST_PARTS {
            return Err(format!("A land is made of {MOST_PARTS} parts at most").into());
        }
        let ragged = one(map, "ragged", 0.2)?;
        for part in parts {
            let part = part.try_cast::<Map>().ok_or("Each of a land's parts is a hill, #{ x, z, w, d, h }, or a way, #{ way, w }")?;
            let kind = named(&part)?;
            let ease = one(&part, "soft", 0.5)?.max(0.001);
            let paint = one(&part, "paint", 0.5)?;
            let edge = one(&part, "ragged", ragged)?;
            let level = part.get("h").map(num).transpose()?;
            // The part of it that's near, how much of it is here, and how high it is here
            let mut lay = |range: [f32; 4], here: &dyn Fn(f32, f32) -> (f32, f32)| {
                let to = |v: f32, most: usize| (v / step).clamp(0.0, (most - 1) as f32) as usize;
                for r in to(range[1], rows)..=to(range[3] + step, rows) {
                    for c in to(range[0], cols)..=to(range[2] + step, cols) {
                        let (much, h) = here(c as f32 * step, r as f32 * step);
                        let i = r * cols + c;
                        if much > 0.0 && h.is_finite() {
                            high[i] += (h - high[i]) * much;
                        }
                        if much > paint && let Some(kind) = kind {
                            made[i] = kind;
                        }
                    }
                }
            };
            if part.contains_key("way") {
                // Through points of [x, z, height], as wide as `w`. Without a height, it only changes what it's made of
                let mut points = Vec::new();
                for p in list(&part, "way")? {
                    let p = p.into_array().map_err(|_| "Each point of a way is [x, z] or [x, z, height]")?;
                    if p.len() < 2 {
                        return Err("Each point of a way is [x, z] or [x, z, height]".into());
                    }
                    points.push([num(&p[0])?, num(&p[1])?, p.get(2).map(num).transpose()?.unwrap_or(f32::NAN)]);
                }
                if points.len() < 2 {
                    return Err("A way has two points at least".into());
                }
                let half = one(&part, "w", 2.0)? / 2.0;
                let reach = half * (1.0 + ease) + 1.0;
                let flat = part.get("flat").is_some_and(|v| v.as_bool().unwrap_or(false));
                let around = |i: usize| (points.iter().map(|p| p[i]).fold(f32::MAX, f32::min), points.iter().map(|p| p[i]).fold(f32::MIN, f32::max));
                let ((left, right), (top, bottom)) = (around(0), around(1));
                lay([left - reach, top - reach, right + reach, bottom + reach], &|x, z| {
                    let (mut best, mut h) = (f32::MAX, 0.0);
                    for (i, pair) in points.windows(2).enumerate() {
                        let (a, b) = ([pair[0][0], pair[0][1]], [pair[1][0], pair[1][1]]);
                        let (mut off, t) = aside([x, z], a, b);
                        if flat && (i == 0 && t == 0.0 || i + 2 == points.len() && t == 1.0) {
                            // Past an end that's cut straight across, only how far past it counts
                            let end = if t == 0.0 { a } else { b };
                            let past = (((x - end[0]) * (b[0] - a[0]) + (z - end[1]) * (b[1] - a[1])) / (b[0] - a[0]).hypot(b[1] - a[1]).max(1e-6)).abs();
                            off = (off * off - past * past).max(0.0).sqrt().max(half + past);
                        }
                        if off < best {
                            (best, h) = (off, pair[0][2] + (pair[1][2] - pair[0][2]) * t);
                        }
                    }
                    let q = ragged_by(best / half, edge.abs() * 0.51, [1.0, 1.0 + ease], || 1.0 + noise(x * 0.45, z * 0.45, seed + 3.0) * edge * 0.5);
                    (soft(1.0 - (q - 1.0) / ease), h)
                });
            } else {
                let [x, z] = [one(&part, "x", 0.0)?, one(&part, "z", 0.0)?];
                let w = one(&part, "w", 4.0)?.max(0.01) / 2.0;
                let d = one(&part, "d", w * 2.0)?.max(0.01) / 2.0;
                let (sin, cos) = one(&part, "turn", 0.0)?.to_radians().sin_cos();
                let square = part.get("square").is_some_and(|v| v.as_bool().unwrap_or(false));
                let reach = w.hypot(d) * (1.0 + edge);
                lay([x - reach, z - reach, x + reach, z + reach], &|px, pz| {
                    let (dx, dz) = (px - x, pz - z);
                    let (a, b) = ((dx * cos + dz * sin) / w, (dz * cos - dx * sin) / d);
                    let q = if square { a.abs().max(b.abs()) } else { a.hypot(b) };
                    let q = ragged_by(q, edge.abs() * 1.36, [1.0 - ease.min(1.0), 1.0], || 1.0 + noise(px * 0.22, pz * 0.22, seed) * edge + noise(px * 0.7, pz * 0.7, seed + 9.0) * edge * 0.35);
                    (soft((1.0 - q) / ease.min(1.0)), level.unwrap_or(f32::NAN))
                });
            }
        }
        // A little up and down everywhere
        let rough = one(map, "rough", 0.0)?;
        if rough > 0.0 {
            for (i, h) in high.iter_mut().enumerate() {
                let (x, z) = ((i % cols) as f32 * step, (i / cols) as f32 * step);
                *h += (noise(x * 0.3, z * 0.3, seed + 5.0) * 0.65 + noise(x * 0.8, z * 0.8, seed + 6.0) * 0.35) * rough;
            }
        }
        // Low ground by the water, such as sand under grass
        if let Some(shore) = map.get("shore") {
            let shore = shore.clone().try_cast::<Map>().ok_or("shore is #{ kind, over, to }")?;
            let (kind, to) = (named(&shore)?.ok_or("shore needs a kind")?, one(&shore, "to", 0.5)?);
            let over = shore.get("over").map(|k| known(&k.to_string())).transpose()?;
            for (i, made) in made.iter_mut().enumerate() {
                let (x, z) = ((i % cols) as f32 * step, (i / cols) as f32 * step);
                if high[i] < to + noise(x * 0.3, z * 0.3, seed + 7.0) * 0.18 && over.is_none_or(|o| o == *made) {
                    *made = kind;
                }
            }
        }
        let mut solid = Vec::new();
        for one in list(map, "solid")? {
            solid.push(numbers::<3>(one, "Each solid thing on a land is [x, z, how wide from its middle]")?);
        }
        let id = NEXT.with(|n| n.replace(n.get() + 1));
        let mut land = Land { id, version, cols, rows, step, high, made, kinds, pits: pits(map)?, solid: Vec::new(), near: Vec::new() };
        land.block(solid);
        Ok(land)
    }

    fn on_land<T>(&self, name: &str, with: impl FnOnce(&Land) -> T) -> Made<T> {
        self.lands.borrow().get(name).map(|land| with(land)).ok_or_else(|| format!("There is no land named {name}. Make it with if new_land(\"{name}\", 1) {{ land(\"{name}\", 1, #{{ ... }}); }}").into())
    }
}

impl Land {
    fn block(&mut self, solid: Vec<[f32; 3]>) {
        let across = (self.wide() / 4.0) as usize + 1;
        let mut near = vec![Vec::new(); across * ((self.deep() / 4.0) as usize + 1)];
        for (n, s) in solid.iter().enumerate().take(usize::from(u16::MAX)) {
            // (As far as somebody a unit wide could touch it)
            let reach = s[2] + 1.0;
            let to = |v: f32| (v / 4.0).max(0.0) as usize;
            for r in to(s[1] - reach)..=to(s[1] + reach) {
                for c in to(s[0] - reach)..=to(s[0] + reach) {
                    if c < across && let Some(cell) = near.get_mut(r * across + c) {
                        cell.push(n as u16);
                    }
                }
            }
        }
        (self.solid, self.near) = (solid, near);
    }
}

/// How somebody walks, from a script's map, and what else is in their way.
fn walker(map: &Map) -> Made<(Walker, Vec<[f32; 3]>)> {
    let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
    let mut more = Vec::new();
    for s in list(map, "avoid")? {
        more.push(numbers::<3>(s, "Each thing to avoid is [x, z, how wide from its middle]")?);
    }
    Ok((Walker { size: one("size", 0.4)?.clamp(0.0, 1.0), climb: one("climb", 1.0)?, least: one("least", f32::MIN)?, floats: one("floats", f32::MIN)? }, more))
}

/// The most round holes a land can have.
pub const MOST_PITS: usize = 8;

fn pits(map: &Map) -> Made<Vec<[f32; 3]>> {
    let pits = list(map, "pits")?.into_iter().map(|one| numbers::<3>(one, "Each pit of a land is [x, z, how wide from its middle]")).collect::<Made<Vec<_>>>()?;
    if pits.len() > MOST_PITS { return Err(format!("A land has {MOST_PITS} pits at most").into()); }
    Ok(pits)
}

pub fn register(engine: &mut Engine, world: &Rc<World>) {
    type D = Dynamic;
    fn float(v: f32) -> D {
        D::from_float(v.into())
    }
    let w1 = world.clone();
    engine.register_fn("new_land", move |name: &str, version: INT| w1.lands.borrow().get(name).is_none_or(|land| land.version != version) || w1.is_outdated("land", name));
    let w1 = world.clone();
    engine.register_fn("land", move |name: &str, version: INT, map: Map| -> Made<()> {
        let land = w1.shape_land(name, version, &map)?;
        let mut lands = w1.lands.borrow_mut();
        if lands.len() >= MOST_LANDS && !lands.contains_key(name) {
            lands.clear();
        }
        w1.is_made("land", name);
        lands.insert(name.to_string(), Rc::new(land));
        Ok(())
    });
    // `land_block("isle", solid)`: other round things to walk round, on a land that stays as it is
    let w1 = world.clone();
    engine.register_fn("land_block", move |name: &str, solid: Array| -> Made<()> {
        let solid = solid.into_iter().map(|one| numbers::<3>(one, "Each solid thing on a land is [x, z, how wide from its middle]")).collect::<Made<_>>()?;
        let mut lands = w1.lands.borrow_mut();
        let land = lands.get_mut(name).ok_or_else(|| format!("There is no land named {name}"))?;
        Rc::make_mut(land).block(solid);
        Ok(())
    });
    let w1 = world.clone();
    engine.register_fn("solid_land", move |name: &str| -> Made<()> {
        let land = w1.lands.borrow().get(name).cloned().ok_or_else(|| format!("There is no land named {name}"))?;
        *w1.land.borrow_mut() = Some(land);
        Ok(())
    });
    let w1 = world.clone();
    engine.register_fn("land_high", move |name: &str, x: D, z: D| -> Made<D> {
        let [x, z] = nums([x, z])?;
        w1.on_land(name, |land| float(land.at(x, z)))
    });
    let w1 = world.clone();
    engine.register_fn("land_slope", move |name: &str, x: D, z: D| -> Made<Array> {
        let [x, z] = nums([x, z])?;
        w1.on_land(name, |land| land.slope(x, z).map(float).into())
    });
    let w1 = world.clone();
    engine.register_fn("land_kind", move |name: &str, x: D, z: D| -> Made<String> {
        let [x, z] = nums([x, z])?;
        w1.on_land(name, |land| land.kind(x, z).to_string())
    });
    let w1 = world.clone();
    engine.register_fn("land_walk", move |name: &str, x: D, z: D, dx: D, dz: D, map: Map| -> Made<Array> {
        let [x, z, dx, dz] = nums([x, z, dx, dz])?;
        let (who, more) = walker(&map)?;
        w1.on_land(name, |land| {
            let at = land.walk([x, z], [dx, dz], who, &more);
            [at[0], at[1], land.at(at[0], at[1])].map(float).into()
        })
    });
    let w1 = world.clone();
    engine.register_fn("land_way", move |name: &str, from: Array, to: Array, map: Map| -> Made<Array> {
        let point = |p: Array| numbers::<2>(p.into(), "A place on a land is [x, z]");
        let (from, to, (who, more)) = (point(from)?, point(to)?, walker(&map)?);
        let mut links = Vec::new();
        for link in list(&map, "links")? {
            links.push(numbers::<4>(link, "Each link is [x, z, to x, to z]")?);
        }
        let close = map.get("near").map_or(Ok(0.0), num)?;
        w1.on_land(name, |land| {
            land.way(from, to, who, &more, &links, close)
                .into_iter()
                .map(|(p, link)| {
                    let mut all = vec![float(p[0]), float(p[1])];
                    all.extend(link.map(|n| D::from_int(n as INT)));
                    D::from(all)
                })
                .collect()
        })
    });
    let w1 = world.clone();
    engine.register_fn("land_seen", move |name: &str, x: D, y: D| -> Made<D> {
        let [x, y] = nums([x, y])?;
        let camera = w1.camera.get().ok_or("Set the camera first")?;
        // (The way through a point of the view, from two places on it)
        let (Some(a), Some(b)) = (camera.ground(x, y, w1.height, camera.from[1] - 1.0), camera.ground(x, y, w1.height, camera.from[1] - 2.0)) else { return Ok(D::UNIT) };
        let way: [f32; 3] = crate::scene::unit(crate::scene::sub(b, a));
        let from = std::array::from_fn(|i| a[i] - (b[i] - a[i]));
        w1.on_land(name, |land| {
            land.meets(from, way, 200.0).map_or(D::UNIT, |p| {
                let map: Map = [("x", p[0]), ("y", p[1]), ("z", p[2])].into_iter().map(|(name, v)| (name.into(), float(v))).collect();
                map.into()
            })
        })
    });
}
