//! How something hollow fills up when goo is poured in at the top: a jar, a mold, a cave. It lies in the lowest place it can
//! get to, spills over what's in its way, and stands equally high on both sides of a wall it can go under.

use crate::script::{Made, num};
use rhai::{Array, Dynamic, Engine, Map};
use std::collections::VecDeque;

/// One level strip of it: its left, top, width, and height.
pub type Strip = [f32; 4];
type Flat = [f32; 2];

pub struct Vessel {
    /// Its outline, as a loop.
    pub outline: Vec<Flat>,
    /// Walls inside, each from one point to another, and how thick.
    pub walls: Vec<[f32; 5]>,
    /// Where the goo comes in, in X.
    pub mouth: f32,
    /// How many strips high it's cut.
    pub fine: usize,
}

fn from_line(p: Flat, [x1, y1, x2, y2, _]: [f32; 5]) -> f32 {
    let (dx, dy) = (x2 - x1, y2 - y1);
    let part = (((p[0] - x1) * dx + (p[1] - y1) * dy) / (dx * dx + dy * dy).max(1e-9)).clamp(0.0, 1.0);
    (p[0] - x1 - dx * part).hypot(p[1] - y1 - dy * part)
}

impl Vessel {
    fn crossings(&self, y: f32) -> Vec<f32> {
        let mut all: Vec<f32> = (0..self.outline.len())
            .filter_map(|i| {
                let (a, b) = (self.outline[i], self.outline[(i + 1) % self.outline.len()]);
                ((a[1] > y) != (b[1] > y)).then(|| a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]))
            })
            .collect();
        all.sort_by(f32::total_cmp);
        all
    }

    /// Its strips in the order they fill.
    pub fn fills(&self) -> Vec<Strip> {
        let edge = |i: usize, low: bool| self.outline.iter().map(|p| p[i]).fold(if low { f32::MAX } else { f32::MIN }, if low { f32::min } else { f32::max });
        let (left, top, right, foot) = (edge(0, true), edge(1, true), edge(0, false), edge(1, false));
        let (rows, high) = (self.fine, (foot - top) / self.fine as f32);
        let cols = ((right - left) / high).ceil().clamp(1.0, 240.0) as usize;
        let wide = (right - left) / cols as f32;
        let mut open = vec![false; rows * cols];
        let edges: Vec<Vec<f32>> = (0..rows).map(|row| self.crossings(top + (row as f32 + 0.5) * high)).collect();
        for row in 0..rows {
            for col in 0..cols {
                let p = [left + (col as f32 + 0.5) * wide, top + (row as f32 + 0.5) * high];
                open[row * cols + col] = edges[row].chunks_exact(2).any(|two| two[0] < p[0] && p[0] < two[1]) && self.walls.iter().all(|w| from_line(p, *w) > w[4] / 2.0);
            }
        }
        let mouth = (((self.mouth - left) / wide).max(0.0) as usize).min(cols - 1);
        let Some(first) = (0..rows).map(|row| row * cols + mouth).find(|at| open[*at]) else { return Vec::new() };
        let mut full = vec![false; rows * cols];
        let mut all = Vec::new();
        loop {
            // Everywhere the next drop could get to: down, along what holds it up, and through the goo that's there already
            let mut seen = vec![false; rows * cols];
            let mut next = VecDeque::from([first]);
            seen[first] = true;
            let mut lowest: Option<usize> = None;
            while let Some(at) = next.pop_front() {
                let (row, col) = (at / cols, at % cols);
                let below = (row + 1 < rows).then_some(at + cols).filter(|to| open[*to]);
                let held = below.is_none_or(|to| full[to]);
                if !full[at] && held && lowest.is_none_or(|low| row > low / cols) {
                    lowest = Some(at);
                }
                let sides = [(col > 0).then(|| at.wrapping_sub(1)), (col + 1 < cols).then_some(at + 1)];
                let up = (row > 0).then(|| at.wrapping_sub(cols));
                let ways = if full[at] { [below, sides[0], sides[1], up] } else if held { [below, sides[0], sides[1], None] } else { [below, None, None, None] };
                for to in ways.into_iter().flatten() {
                    if open[to] && !seen[to] {
                        seen[to] = true;
                        next.push_back(to);
                    }
                }
            }
            let Some(at) = lowest else { return all };
            let (row, col) = (at / cols, at % cols);
            let free = |col: usize| open[row * cols + col] && !full[row * cols + col];
            let from = (0..=col).rev().take_while(|c| free(*c)).last().unwrap_or(col);
            let to = (col..cols).take_while(|c| free(*c)).last().unwrap_or(col);
            full[row * cols + from..=row * cols + to].fill(true);
            // (Right up to the outline, rather than to the last square inside it)
            let exact = |x: f32| edges[row].iter().copied().find(|e| (e - x).abs() < wide * 1.01).unwrap_or(x);
            let (x1, x2) = (exact(left + from as f32 * wide), exact(left + (to + 1) as f32 * wide));
            all.push([x1, top + row as f32 * high, (x2 - x1).max(wide * 0.5), high]);
        }
    }
}

const POINTS: &str = "A vessel's outline is a list of points, each [x, y], and a wall is [x1, y1, x2, y2, thick]";

fn numbers<const N: usize>(list: &Dynamic) -> Made<[f32; N]> {
    let list = list.read_lock::<Array>().ok_or(POINTS)?;
    if list.len() != N {
        return Err(POINTS.into());
    }
    let mut all = [0.0; N];
    for (to, from) in all.iter_mut().zip(list.iter()) {
        *to = num(from)?;
    }
    Ok(all)
}

pub(crate) fn register(engine: &mut Engine) {
    // (Rounded, so a game can keep them without its state growing long)
    engine.register_fn("vessel_fills", |how: Map| -> Made<Array> {
        let list = |name: &str| how.get(name).and_then(|v| v.read_lock::<Array>()).map(|l| l.clone()).unwrap_or_default();
        let outline = list("outline").iter().map(numbers).collect::<Made<Vec<Flat>>>()?;
        let walls = list("walls").iter().map(numbers).collect::<Made<Vec<[f32; 5]>>>()?;
        if !(3..=400).contains(&outline.len()) || walls.len() > 40 || outline.iter().flatten().any(|v| !v.is_finite()) {
            return Err(POINTS.into());
        }
        let one = |name: &str, or: f32| how.get(name).map_or(Ok(or), num);
        let vessel = Vessel { outline, walls, mouth: one("mouth", 0.5)?, fine: one("fine", 60.0)?.clamp(4.0, 120.0) as usize };
        Ok(vessel.fills().into_iter().map(|strip| Dynamic::from_array(strip.iter().map(|v| Dynamic::from_float(((f64::from(*v) * 10000.0).round() / 10000.0) as rhai::FLOAT)).collect())).collect())
    });
}
