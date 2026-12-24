//! Drawings made with a finger, kept as a little text, and puffed up into soft shapes.
//!
//! A drawing is strokes with a space between them. Each begins with a letter for what it does (`l` a line, `f` a loop that's
//! filled in, `x` an eraser, `g` thick wet goo, `n` a line that glows, `b` a row of beads), one for its color (`a` for the first), and one for how wide it is (`0` to `9`), and then has
//! three letters for each point. A stroke that begins with a capital letter has its mirror image beside it.

use crate::{
    script::{Made, World, num},
    shape::{Item, Kind, Shape},
    soft::{EACH, Soft, Spot, skin},
};
use rhai::{Array, Dynamic, Engine, INT, Map};
use std::{collections::VecDeque, rc::Rc};

/// How many dots a drawing on a shape is across.
pub const DOTS: usize = 256;
/// How many squares it's cut into to find its outline and how thick it is.
const CELLS: usize = 96;
/// The most points to a side.
const FINE: f32 = 511.0;
const LETTERS: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";

const LIGHTER: f32 = 0.72;
/// How far a filled row reaches into the next, where 1 is the screen's width: a little over a pixel on a small phone.
const OVERLAP: f32 = 0.0045;

type Flat = [f32; 2];

/// A drawing as it's shown on a shape: red, green, blue, and how solid, from its top left.
#[derive(Debug, PartialEq)]
pub struct Doodle {
    pub dots: Vec<u8>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Does {
    Line,
    Fill,
    Erase,
    /// Lines with a look of their own when they're shown flat. On a shape, they're lines.
    Goo,
    Glow,
    Beads,
}

#[derive(Clone, Debug, PartialEq)]
struct Stroke {
    does: Does,
    color: usize,
    wide: f32,
    points: Vec<Flat>,
}

/// How wide a line is for each size from 0 to 9, beside the drawing.
fn wide_of(size: usize) -> f32 {
    0.012 + 0.0125 * size as f32
}

fn far_from(p: Flat, a: Flat, b: Flat) -> f32 {
    let (dx, dy) = (b[0] - a[0], b[1] - a[1]);
    let part = (((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / (dx * dx + dy * dy).max(1e-12)).clamp(0.0, 1.0);
    (p[0] - a[0] - dx * part).hypot(p[1] - a[1] - dy * part)
}

/// Leaves out the points that a line through the others passes anyway.
fn simpler(points: &[Flat], off: f32) -> Vec<Flat> {
    let mut keep = vec![false; points.len()];
    let Some(last) = points.len().checked_sub(1) else { return Vec::new() };
    (keep[0], keep[last]) = (true, true);
    let mut left = vec![(0, last)];
    while let Some((from, to)) = left.pop() {
        let worst = (from + 1..to).map(|i| (i, far_from(points[i], points[from], points[to]))).max_by(|a, b| a.1.total_cmp(&b.1));
        if let Some((i, far)) = worst && far > off {
            keep[i] = true;
            left.extend([(from, i), (i, to)]);
        }
    }
    points.iter().zip(keep).filter(|(_, keep)| *keep).map(|(p, _)| *p).collect()
}

fn write(does: char, color: usize, size: usize, points: &[Flat]) -> String {
    let mut text = format!("{does}{}{}", (b'a' + color.min(25) as u8) as char, size.min(9));
    for p in points {
        let [x, y] = p.map(|v| (v.clamp(0.0, 1.0) * FINE).round() as usize);
        let whole = x << 9 | y;
        text.extend([whole >> 12, whole >> 6 & 63, whole & 63].map(|i| LETTERS[i] as char));
    }
    text
}

fn read(text: &str) -> Made<Vec<Stroke>> {
    let mut all = Vec::new();
    for one in text.split_whitespace() {
        let read = || -> Made<Stroke> {
            let wrong = || format!("{one} isn't a stroke of a drawing");
            let bytes = one.as_bytes();
            let [does, color @ b'a'..=b'z', size @ b'0'..=b'9', points @ ..] = bytes else { return Err(wrong().into()) };
            let does = match does.to_ascii_lowercase() {
                b'l' => Does::Line,
                b'f' => Does::Fill,
                b'x' => Does::Erase,
                b'g' => Does::Goo,
                b'n' => Does::Glow,
                b'b' => Does::Beads,
                _ => return Err(wrong().into()),
            };
            if points.is_empty() || !points.len().is_multiple_of(3) {
                return Err(wrong().into());
            }
            let points = points
                .chunks_exact(3)
                .map(|three| {
                    let mut whole = 0;
                    for letter in three {
                        whole = whole << 6 | LETTERS.iter().position(|l| l == letter).ok_or_else(wrong)?;
                    }
                    Ok([(whole >> 9) as f32 / FINE, (whole & 511) as f32 / FINE])
                })
                .collect::<Made<_>>()?;
            Ok(Stroke { does, color: usize::from(color - b'a'), wide: wide_of(usize::from(size - b'0')), points })
        };
        let stroke = read()?;
        if one.starts_with(|c: char| c.is_ascii_uppercase()) {
            all.push(Stroke { points: stroke.points.iter().map(|[x, y]| [1.0 - x, *y]).collect(), ..stroke.clone() });
        }
        all.push(stroke);
    }
    Ok(all)
}

/// Where a loop is crossed by a level line, from left to right. Between each two it's inside.
fn crossings(points: &[Flat], y: f32) -> Vec<f32> {
    let mut all: Vec<f32> = (0..points.len())
        .filter_map(|i| {
            let (a, b) = (points[i], points[(i + 1) % points.len()]);
            ((a[1] > y) != (b[1] > y)).then(|| a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]))
        })
        .collect();
    all.sort_by(f32::total_cmp);
    all
}

/// The drawing as `side` by `side` dots: a color each, and how much of the dot is drawn on.
fn painted(strokes: &[Stroke], colors: &[[f32; 3]], side: usize) -> Vec<[f32; 4]> {
    let mut dots = vec![[0.0f32; 4]; side * side];
    let one = 1.0 / side as f32;
    for stroke in strokes {
        let color = colors.get(stroke.color).copied().unwrap_or([0.3; 3]);
        let half = (stroke.wide / 2.0).max(one * 0.6);
        let mut much = vec![0.0f32; side * side];
        let span = |low: f32, high: f32| ((low * side as f32).floor().max(0.0) as usize, ((high * side as f32).ceil().max(0.0) as usize).min(side));
        let ends: Vec<(Flat, Flat)> = if stroke.points.len() == 1 { vec![(stroke.points[0], stroke.points[0])] } else { stroke.points.windows(2).map(|p| (p[0], p[1])).collect() };
        for (a, b) in ends {
            let reach = half + one;
            let (left, right) = span(a[0].min(b[0]) - reach, a[0].max(b[0]) + reach);
            let (top, low) = span(a[1].min(b[1]) - reach, a[1].max(b[1]) + reach);
            for row in top..low {
                for col in left..right {
                    let far = far_from([(col as f32 + 0.5) * one, (row as f32 + 0.5) * one], a, b);
                    let here = &mut much[row * side + col];
                    *here = here.max(((half - far) / one + 0.5).clamp(0.0, 1.0));
                }
            }
        }
        if stroke.does == Does::Fill {
            for row in 0..side {
                for two in crossings(&stroke.points, (row as f32 + 0.5) * one).chunks_exact(2) {
                    let (left, right) = span(two[0], two[1]);
                    much[row * side + left.min(right)..row * side + right].fill(1.0);
                }
            }
        }
        for (dot, much) in dots.iter_mut().zip(much) {
            if stroke.does == Does::Erase {
                dot[3] *= 1.0 - much;
            } else if much > 0.0 {
                let all = much + dot[3] * (1.0 - much);
                for i in 0..3 {
                    dot[i] = (color[i] * much + dot[i] * dot[3] * (1.0 - much)) / all;
                }
                dot[3] = all;
            }
        }
    }
    dots
}

/// How far each square is from the closest one that's `on`, in squares.
fn away(on: &[bool], side: usize) -> Vec<f32> {
    let mut far: Vec<f32> = on.iter().map(|on| if *on { 0.0 } else { 1e6 }).collect();
    let near = |far: &mut [f32], row: usize, col: usize, steps: [(isize, isize); 4]| {
        for (r, c) in steps {
            let (Some(r2), Some(c2)) = (row.checked_add_signed(r), col.checked_add_signed(c)) else { continue };
            if r2 < side && c2 < side {
                let step = if r != 0 && c != 0 { std::f32::consts::SQRT_2 } else { 1.0 };
                far[row * side + col] = far[row * side + col].min(far[r2 * side + c2] + step);
            }
        }
    };
    for i in 0..side * side {
        near(&mut far, i / side, i % side, [(0, -1), (-1, -1), (-1, 0), (-1, 1)]);
    }
    for i in (0..side * side).rev() {
        near(&mut far, i / side, i % side, [(0, 1), (1, 1), (1, 0), (1, -1)]);
    }
    far
}

fn beside(at: usize, side: usize) -> impl Iterator<Item = usize> {
    let (row, col) = (at / side, at % side);
    [(row > 0).then(|| at - side), (row + 1 < side).then_some(at + side), (col > 0).then(|| at - 1), (col + 1 < side).then_some(at + 1)].into_iter().flatten()
}

/// The parts of a map that hang together, each as its squares.
fn patches(on: &[bool], side: usize) -> Vec<Vec<usize>> {
    let mut seen = vec![false; on.len()];
    let mut all = Vec::new();
    for from in 0..on.len() {
        if !on[from] || seen[from] {
            continue;
        }
        seen[from] = true;
        let mut patch = vec![from];
        let mut next = 0;
        while let Some(&at) = patch.get(next) {
            next += 1;
            for to in beside(at, side) {
                if on[to] && !seen[to] {
                    seen[to] = true;
                    patch.push(to);
                }
            }
        }
        all.push(patch);
    }
    all
}

/// A part that sticks out of the body: a leg, or a wing or an arm.
#[derive(Clone, Debug, PartialEq)]
struct Limb {
    leg: bool,
    /// 1 or -1: which legs go together, and which side a wing is on.
    side: f32,
    squares: Vec<usize>,
    /// How far each of those is along it, from 0 where it joins to 1.
    along: Vec<f32>,
    long: f32,
}

/// What a drawing is made of.
struct Seen {
    /// What's part of it, with what its lines go around, in squares from the top left.
    inside: Vec<bool>,
    limbs: Vec<Limb>,
    /// Its left, top, right, and lowest square.
    bounds: [usize; 4],
}

impl Seen {
    fn new(dots: &[[f32; 4]]) -> Option<Self> {
        let side = CELLS;
        let line: Vec<bool> = dots.iter().map(|d| d[3] > 0.4).collect();
        if line.iter().filter(|on| **on).count() < 12 {
            return None;
        }
        // Whatever can't be reached from the edge is inside. A small gap in a line doesn't let anything in.
        let gap = 2.3;
        let far = away(&line, side);
        let mut out = vec![false; side * side];
        let mut next: VecDeque<usize> = (0..side * side).filter(|i| (*i < side || *i >= side * (side - 1) || i % side == 0 || i % side == side - 1) && far[*i] > gap).collect();
        for at in &next {
            out[*at] = true;
        }
        while let Some(at) = next.pop_front() {
            for to in beside(at, side) {
                if !out[to] && far[to] > gap {
                    out[to] = true;
                    next.push_back(to);
                }
            }
        }
        let to_out = away(&out, side);
        let mut inside: Vec<bool> = (0..side * side).map(|i| line[i] || (to_out[i] > gap + 1.0 && !out[i])).collect();
        // (A speck, such as from a slip of the finger, isn't part of it, unless it's all there is)
        let mut all = patches(&inside, side);
        let most = all.iter().map(Vec::len).max()?;
        all.retain(|p| p.len() < 5 && p.len() * 40 < most);
        for at in all.into_iter().flatten() {
            inside[at] = false;
        }
        let at = |pick: fn(usize) -> usize| { let some = (0..side * side).filter(|i| inside[*i]).map(pick); (some.clone().min().unwrap_or(0), some.max().unwrap_or(0)) };
        let ((left, right), (top, low)) = (at(|i| i % CELLS), at(|i| i / CELLS));
        let mut seen = Self { inside, limbs: Vec::new(), bounds: [left, top, right, low] };
        seen.find_limbs();
        Some(seen)
    }

    fn find_limbs(&mut self) {
        let side = CELLS;
        let outside: Vec<bool> = self.inside.iter().map(|on| !on).collect();
        let deep = away(&outside, side);
        let thick = deep.iter().copied().fold(0.0, f32::max);
        let [left, top, right, low] = self.bounds;
        let (wide, high) = ((right - left + 1) as f32, (low - top + 1) as f32);
        // The body is what a large round brush could paint
        let brush = (thick * 0.68).max(1.5);
        let body: Vec<bool> = { let core: Vec<bool> = deep.iter().map(|d| *d >= brush).collect(); away(&core, side).iter().zip(&self.inside).map(|(d, on)| *on && *d < brush + 0.8).collect() };
        let many = body.iter().filter(|on| **on).count().max(1) as f32;
        let middle = [0, 1].map(|i| (0..body.len()).filter(|at| body[*at]).map(|at| if i == 0 { at % side } else { at / side } as f32).sum::<f32>() / many);
        let rest: Vec<bool> = self.inside.iter().zip(&body).map(|(on, body)| *on && !body).collect();
        for squares in patches(&rest, side) {
            // From where it joins the body, square by square to its end
            let mut far = vec![-1.0f32; body.len()];
            let mut next: VecDeque<usize> = squares.iter().copied().filter(|at| beside(*at, side).any(|to| body[to])).collect();
            if next.is_empty() || (squares.len() as f32) < 6.0 {
                continue;
            }
            let joins = [0, 1].map(|i| next.iter().map(|at| if i == 0 { at % side } else { at / side } as f32).sum::<f32>() / next.len() as f32);
            for at in &next {
                far[*at] = 0.0;
            }
            let mut end = next[0];
            while let Some(at) = next.pop_front() {
                end = at;
                for to in beside(at, side) {
                    if rest[to] && far[to] < 0.0 {
                        far[to] = far[at] + 1.0;
                        next.push_back(to);
                    }
                }
            }
            let long = far[end].max(1.0);
            let (dx, dy) = ((end % side) as f32 - joins[0], (end / side) as f32 - joins[1]);
            let lowest = squares.iter().map(|at| at / side).max().unwrap_or(0) as f32;
            let leg = dy > dx.abs() * 0.8 && lowest > low as f32 - high * 0.14 && long > high * 0.08;
            let wing = !leg && dx.abs() > dy.abs() * 0.9 && long > wide.max(high) * 0.12 && (joins[0] - middle[0]).abs() > 1.0 && dx * (joins[0] - middle[0]) > 0.0;
            if leg || wing {
                let along = squares.iter().map(|at| (far[*at] / long).clamp(0.0, 1.0)).collect();
                self.limbs.push(Limb { leg, side: dx.signum(), squares, along, long });
            }
        }
        // (A stick figure has no body to speak of, or only its head: whatever stands apart near the ground is a leg)
        if self.limbs.iter().filter(|l| l.leg).count() < 2 {
            let from = low as f32 - high * 0.28;
            let near: Vec<bool> = (0..body.len()).map(|at| self.inside[at] && (at / side) as f32 > from).collect();
            let feet: Vec<_> = patches(&near, side).into_iter().filter(|p| p.iter().any(|at| at / side + 3 >= low) && p.iter().any(|at| (at / side) as f32 <= from + 1.5)).collect();
            if feet.len() > 1 {
                self.limbs.retain(|l| !l.leg);
                for squares in feet {
                    let along = squares.iter().map(|at| (((at / side) as f32 - from) / (high * 0.28)).clamp(0.0, 1.0)).collect();
                    self.limbs.push(Limb { leg: true, side: 1.0, squares, along, long: high * 0.28 });
                }
            }
        }
        // Legs take turns, from left to right
        let mut order: Vec<usize> = (0..self.limbs.len()).filter(|i| self.limbs[*i].leg).collect();
        order.sort_by_key(|i| self.limbs[*i].squares.iter().map(|at| at % side).sum::<usize>() / self.limbs[*i].squares.len());
        for (turn, i) in order.into_iter().enumerate() {
            self.limbs[i].side = if turn % 2 == 0 { 1.0 } else { -1.0 };
        }
    }

    /// How much each square is part of a leg and of a wing, and the same a little way outside, for the skin's edge.
    fn swings(&self) -> Vec<Flat> {
        let mut all = vec![[0.0; 2]; CELLS * CELLS];
        let mut known = self.inside.clone();
        for limb in &self.limbs {
            for (at, along) in limb.squares.iter().zip(&limb.along) {
                all[*at][usize::from(!limb.leg)] = along * limb.side;
            }
        }
        for _ in 0..3 {
            let before = known.clone();
            for at in 0..all.len() {
                if !before[at] && let Some(to) = beside(at, CELLS).find(|to| before[*to]) {
                    (all[at], known[at]) = (all[to], true);
                }
            }
        }
        all
    }
}

/// How thick a drawing is at each square, squared, as a sheet that's blown up between its edges. Below 0 is outside.
fn blown(inside: &[bool]) -> Vec<f32> {
    let side = CELLS;
    let step = 1.0 / side as f32;
    let mut up = vec![0.0f32; inside.len()];
    // (Each round goes over every second square, and then the others)
    for _ in 0..160 {
        for odd in 0..2 {
            for row in 1..side - 1 {
                for col in (1 + (row + odd) % 2..side - 1).step_by(2) {
                    let at = row * side + col;
                    if inside[at] {
                        let now = (up[at - 1] + up[at + 1] + up[at - side] + up[at + side] + 2.8 * step * step) / 4.0;
                        up[at] += (now - up[at]) * 1.88;
                    }
                }
            }
        }
    }
    let far = away(inside, side);
    let edge = 0.07;
    (0..up.len()).map(|at| if inside[at] { up[at].max(step * step * 0.3) } else { -edge * step * (far[at] - 0.5).max(0.1) }).collect()
}

/// A value between the squares around a place.
fn between(all: &[f32], x: f32, y: f32) -> f32 {
    let (x, y) = ((x * CELLS as f32 - 0.5).clamp(0.0, CELLS as f32 - 1.001), (y * CELLS as f32 - 0.5).clamp(0.0, CELLS as f32 - 1.001));
    let (col, row) = (x as usize, y as usize);
    let (a, b) = (x - col as f32, y - row as f32);
    let at = row * CELLS + col;
    (all[at] * (1.0 - a) + all[at + 1] * a) * (1.0 - b) + (all[at + CELLS] * (1.0 - a) + all[at + CELLS + 1] * a) * b
}

/// Fills in what wasn't painted: a pale color from the lines around it inside, and the lines' own color past their edge.
fn spread(mut dots: Vec<[f32; 4]>, inside: &[bool]) -> Vec<u8> {
    let side = DOTS;
    // Smaller and smaller copies, where a color reaches further, so every dot finds one
    let mut copies: Vec<(usize, Vec<[f32; 4]>)> = vec![(side, dots.iter().map(|d| [d[0] * d[3], d[1] * d[3], d[2] * d[3], d[3]]).collect())];
    while let Some((wide, last)) = copies.last() && *wide > 1 {
        let half = wide / 2;
        let next = (0..half * half).map(|i| { let at = i / half * 2 * wide + i % half * 2; std::array::from_fn(|k| (last[at][k] + last[at + 1][k] + last[at + wide][k] + last[at + wide + 1][k]) / 4.0) }).collect();
        copies.push((half, next));
    }
    let mut around: Vec<[f32; 3]> = vec![[0.8; 3]];
    for (wide, copy) in copies.iter().rev() {
        let before = (wide / 2).max(1);
        around = (0..wide * wide)
            .map(|i| {
                // (Between the dots of the smaller copy, so that no squares show)
                let place = |v: usize| (v as f32 / 2.0 - 0.25).clamp(0.0, before as f32 - 1.0);
                let (x, y) = (place(i % wide), place(i / wide));
                let (col, row) = (x as usize, y as usize);
                let (col2, row2) = ((col + 1).min(before - 1), (row + 1).min(before - 1));
                let (a, b) = (x - col as f32, y - row as f32);
                let own = copy[i];
                std::array::from_fn(|k| {
                    let past = (around[row * before + col][k] * (1.0 - a) + around[row * before + col2][k] * a) * (1.0 - b) + (around[row2 * before + col][k] * (1.0 - a) + around[row2 * before + col2][k] * a) * b;
                    own[k] + past * (1.0 - own[3])
                })
            })
            .collect();
    }
    let line: Vec<bool> = dots.iter().map(|d| d[3] > 0.5).collect();
    let far = away(&line, side);
    for (i, dot) in dots.iter_mut().enumerate() {
        let cell = i / side * CELLS / side * CELLS + i % side * CELLS / side;
        // (Only well inside is it pale, so that no pale rim shows around the lines)
        let edge = beside(cell, CELLS).any(|to| !inside[to]) || !inside[cell];
        let pale = if edge { 0.0 } else { ((far[i] - 0.5) / 2.0).clamp(0.0, 1.0) * 0.62 };
        for k in 0..3 {
            let past = around[i][k] + (1.0 - around[i][k]) * pale;
            dot[k] = dot[k] * dot[3] + past * (1.0 - dot[3]);
        }
    }
    // (A little lighter than drawn, since light and shade on something round make colors deeper than they are on paper)
    dots.iter().flat_map(|d| [d[0].max(0.0).powf(LIGHTER), d[1].max(0.0).powf(LIGHTER), d[2].max(0.0).powf(LIGHTER), d[3]].map(|v| (v.clamp(0.0, 1.0) * 255.0).round() as u8)).collect()
}

fn colors_of(world: &World, map: &Map) -> Made<Vec<[f32; 3]>> {
    let list = map.get("colors").and_then(|v| v.read_lock::<Array>()).ok_or("A drawing needs its colors, a list")?;
    list.iter().map(|c| world.color(&c.to_string()).map(|[r, g, b, _]| [r, g, b])).collect()
}

/// A soft shape from a drawing: thick where the drawing is wide, and with the drawing on it, front and back.
pub(crate) fn puffed(world: &World, version: INT, drawing: &str, map: &Map, face: Option<Spot>) -> Made<Soft> {
    let strokes = read(drawing)?;
    let colors = colors_of(world, map)?;
    let seen = Seen::new(&painted(&strokes, &colors, CELLS)).ok_or("There's too little in that drawing to make a shape of")?;
    let dots = spread(painted(&strokes, &colors, DOTS), &seen.inside);
    let up = blown(&seen.inside);
    let swings = seen.swings();
    let [left, top, right, low] = seen.bounds.map(|v| v as f32 / CELLS as f32);
    let (middle, foot) = ((left + right) / 2.0 + 0.5 / CELLS as f32, low + 1.0 / CELLS as f32);
    // (A drawing's Y goes down, and a shape stands on 0)
    let flat = |p: [f32; 3]| (p[0] + middle, foot - p[1]);
    let thick = map.get("thick").map_or(Ok(1.0), num)?.clamp(0.2, 2.0);
    let far = |p: [f32; 3]| {
        let (x, y) = flat(p);
        let own = between(&up, x, y);
        let z = p[2] / thick;
        (z * z - own) / (2.0 * (own.max(0.0) + z * z).sqrt() + 0.02)
    };
    let most = up.iter().copied().fold(0.0, f32::max).sqrt() * thick;
    let fine = map.get("fine").map_or(Ok(46.0), num)?.clamp(16.0, 80.0);
    let step = (right - left).max(low - top).max(0.05) / fine;
    let edge = step * 1.5;
    let (skin, triangles) = skin([left - middle - edge, -edge, -most - edge], [right - middle + edge * 1.7, foot - top + edge, most + edge], step, 1e6, &far);
    if skin.is_empty() {
        return Err("There's too little in that drawing to make a shape of".into());
    }
    let mut corners = Vec::with_capacity(skin.len() * EACH);
    for (p, way) in skin {
        let (x, y) = flat(p);
        let cell = |v: f32| ((v * CELLS as f32) as usize).min(CELLS - 1);
        let [leg, wing] = swings[cell(y) * CELLS + cell(x)];
        corners.extend([p[0], p[1], p[2], way[0], way[1], way[2], x.clamp(0.004, 0.996), y.clamp(0.004, 0.996), leg, wing, 1.0, 1.0, 1.0, 1.0]);
    }
    // A face goes where it is in the drawing, on the skin
    let face = face.map(|f| {
        let (x, y) = (f.at[0], f.at[1]);
        let near = [(0.0, 0.0), (0.2, 0.0), (-0.2, 0.0), (0.0, 0.2)].iter().map(|(a, b)| between(&up, x + a * f.size, y + b * f.size)).fold(0.0, f32::max);
        Spot { at: [x - middle, foot - y, near.sqrt() * thick], ..f }
    });
    Ok(Soft::new(version, corners, triangles, face, Some(Rc::new(Doodle { dots }))))
}

/// What a drawing seems to be, for a script to decide how somebody behaves.
fn told(world: &World, drawing: &str, map: &Map) -> Made<Dynamic> {
    let strokes = read(drawing)?;
    let colors = colors_of(world, map)?;
    let dots = painted(&strokes, &colors, CELLS);
    let Some(seen) = Seen::new(&dots) else { return Ok(Dynamic::UNIT) };
    let mut much = vec![0.0f32; colors.len()];
    for dot in dots.iter().filter(|d| d[3] > 0.4) {
        let off = |c: &[f32; 3]| (0..3).map(|k| (c[k] - dot[k]).powi(2)).sum::<f32>();
        if let Some(i) = (0..colors.len()).min_by(|a, b| off(&colors[*a]).total_cmp(&off(&colors[*b]))) {
            much[i] += 1.0;
        }
    }
    let part = |v: usize| f64::from(v as f32 / CELLS as f32);
    let [left, top, right, low] = seen.bounds;
    let legs: Vec<&Limb> = seen.limbs.iter().filter(|l| l.leg).collect();
    let wings: Vec<&Limb> = seen.limbs.iter().filter(|l| !l.leg).collect();
    let long = |all: &[&Limb]| f64::from(all.iter().map(|l| l.long).fold(0.0, f32::max) / CELLS as f32);
    // Room for a face: the deepest place inside, or one as deep that's higher up
    let outside: Vec<bool> = seen.inside.iter().map(|on| !on).collect();
    let deep = away(&outside, CELLS);
    let most = deep.iter().copied().fold(0.0, f32::max);
    let best = (0..deep.len()).find(|at| deep[*at] > most * 0.8 && at / CELLS >= top).unwrap_or(0);
    let row = best / CELLS;
    let level: Vec<usize> = (row * CELLS..(row + 1) * CELLS).filter(|at| deep[*at] > most * 0.8).collect();
    let col = level.get(level.len() / 2).map_or(0, |at| at % CELLS);
    let numbers = [
        ("x", part(left)), ("y", part(top)), ("w", part(right - left + 1)), ("h", part(low - top + 1)),
        ("full", f64::from(seen.inside.iter().filter(|on| **on).count() as f32 / (CELLS * CELLS) as f32)),
        ("leg", long(&legs)), ("wing", long(&wings)),
        ("face_x", part(col) + 0.5 / CELLS as f64), ("face_y", part(row) + 0.5 / CELLS as f64), ("room", f64::from(most / CELLS as f32) * 2.0),
    ];
    let mut map: Map = numbers.into_iter().map(|(name, v)| (name.into(), Dynamic::from_float(v as _))).collect();
    let most_used = (0..much.len()).max_by(|a, b| much[*a].total_cmp(&much[*b])).unwrap_or(0);
    for (name, v) in [("legs", legs.len()), ("wings", wings.len()), ("color", most_used)] {
        map.insert(name.into(), Dynamic::from_int(v as INT));
    }
    Ok(map.into())
}

/// How a drawing is shown, beside where: copies of all of it, how much of it is drawn yet, and how bright what glows is.
struct Shown {
    /// Each as X, Y, size, the cosine and sine of its turn, and -1 when it's mirrored.
    copies: Vec<[f32; 6]>,
    part: f32,
    bright: f32,
    /// The most things it may take, for a small picture of it.
    most: usize,
}

impl Shown {
    fn new(how: &Map) -> Made<Self> {
        let one = |name: &str, or: f32| how.get(name).map_or(Ok(or), num);
        let mut copies = Vec::new();
        if let Some(list) = how.get("copies") {
            for copy in list.read_lock::<Array>().ok_or(COPY)?.iter() {
                let copy = copy.read_lock::<Array>().ok_or(COPY)?;
                let [x, y, size, turn, rest @ ..] = copy.as_slice() else { return Err(COPY.into()) };
                let (sin, cos) = num(turn)?.to_radians().sin_cos();
                copies.push([num(x)?, num(y)?, num(size)?, cos, sin, if rest.first().is_some_and(|flip| flip.as_bool().unwrap_or(false)) { -1.0 } else { 1.0 }]);
            }
        }
        if copies.is_empty() {
            copies.push([0.5, 0.5, 1.0, 1.0, 0.0, 1.0]);
        }
        if copies.len() > 64 {
            return Err("A drawing can be shown 64 times at once at most".into());
        }
        Ok(Self { copies, part: one("part", 1.0)?.clamp(0.0, 1.0), bright: one("bright", 1.0)?.clamp(0.0, 1.5), most: one("most", 8000.0)?.max(1.0) as usize })
    }
}

const COPY: &str = "A copy of a drawing is [x, y, size, degrees, mirrored]";

/// The points a stroke's line goes through, evenly spaced, for a row of beads.
fn beads(points: &[Flat], apart: f32) -> Vec<Flat> {
    let mut all = vec![points[0]];
    let mut left = apart;
    for two in points.windows(2) {
        let long = (two[1][0] - two[0][0]).hypot(two[1][1] - two[0][1]);
        let mut at = left;
        while at <= long {
            let part = at / long;
            all.push([0, 1].map(|i| two[0][i] + (two[1][i] - two[0][i]) * part));
            at += apart;
        }
        left = at - long;
    }
    all
}

impl Stroke {
    /// How many rows a filled loop is painted in, when it's shown on a paper so wide: enough that its outline hides their ends.
    fn rows(&self, size: f32) -> usize {
        let (top, low) = self.points.iter().fold((f32::MAX, f32::MIN), |(a, b), p| (a.min(p[1]), b.max(p[1])));
        ((low - top) * size * 120.0).clamp(12.0, 90.0) as usize
    }

    /// How many things it takes to show it once.
    fn many(&self, size: f32) -> usize {
        let lines = self.points.len().saturating_sub(1).max(1);
        match self.does {
            Does::Line | Does::Erase => lines,
            Does::Goo | Does::Glow => lines * 3,
            Does::Beads => beads(&self.points, self.wide * 1.25).len() * 2,
            // (A row can be in two parts, where a loop has a hollow)
            Does::Fill => lines + 1 + self.rows(size) * 3 / 2,
        }
    }
}

fn many(strokes: &[Stroke], size: f32) -> usize {
    strokes.iter().map(|s| s.many(size)).sum()
}

/// Leaves out more and more until a drawing takes no more things than that, for a small picture of it.
fn fewer(mut strokes: Vec<Stroke>, most: usize, size: f32) -> Vec<Stroke> {
    if many(&strokes, size) <= most {
        return strokes;
    }
    for stroke in &mut strokes {
        if matches!(stroke.does, Does::Goo | Does::Glow | Does::Beads) {
            stroke.does = Does::Line;
        }
    }
    let mut off = 0.006;
    while many(&strokes, size) > most && off < 0.06 {
        for stroke in &mut strokes {
            stroke.points = simpler(&stroke.points, off);
        }
        off *= 1.6;
    }
    let mut left = most;
    strokes.retain(|s| { let fits = s.many(size) <= left; if fits { left -= s.many(size); } fits });
    strokes
}

fn between_colors(a: [f32; 4], b: f32, part: f32) -> [f32; 4] {
    [0, 1, 2].map(|i| a[i] + (b - a[i]) * part).into_iter().chain([a[3]]).collect::<Vec<_>>().try_into().unwrap_or(a)
}

impl World {
    /// Shows a drawing flat, in a square, as many times as there are copies of it.
    fn show_drawing(&self, drawing: &str, [x, y, size]: [f32; 3], colors: &Array, paper: &str, how: &Shown) -> Made<()> {
        let mut strokes = fewer(read(drawing)?, how.most / how.copies.len().max(1), size);
        if how.part < 1.0 {
            // (As far as the hand has come, point by point)
            let mut left = strokes.iter().map(|s| s.points.len()).sum::<usize>() as f32 * how.part;
            strokes.retain_mut(|s| {
                let long = s.points.len();
                if left <= 0.0 { return false; }
                if left < long as f32 {
                    let (whole, more) = (left as usize, left.fract());
                    if whole + 1 < long && whole > 0 {
                        let (a, b) = (s.points[whole - 1], s.points[whole]);
                        s.points[whole] = [0, 1].map(|i| a[i] + (b[i] - a[i]) * more);
                    }
                    s.points.truncate((whole + 1).min(long));
                    // (A loop fills in once it's closed)
                    if s.does == Does::Fill { s.does = Does::Line; }
                }
                left -= long as f32;
                true
            });
        }
        for stroke in strokes {
            let color = self.color(&if stroke.does == Does::Erase { paper.to_string() } else { colors.get(stroke.color).map_or_else(|| paper.to_string(), ToString::to_string) })?;
            for &[cx, cy, big, cos, sin, flip] in &how.copies {
                let at = |p: Flat| {
                    let (px, py) = ((p[0] - 0.5) * flip * big, (p[1] - 0.5) * big);
                    [x + (cx + px * cos - py * sin) * size, y + (cy + px * sin + py * cos) * size]
                };
                self.show_stroke(&stroke, &stroke.points.iter().map(|p| at(*p)).collect::<Vec<_>>(), stroke.wide * size * big, size * big, color, how.bright)?;
            }
        }
        Ok(())
    }

    /// One stroke, through points of the view, `wide` there.
    fn show_stroke(&self, stroke: &Stroke, points: &[Flat], wide: f32, size: f32, color: [f32; 4], bright: f32) -> Made<()> {
        let oval = |[cx, cy]: Flat, w: f32, color: [f32; 4], soft: f32| self.add(Item::Shape(Shape { kind: Kind::Oval, x: cx - w / 2.0, y: cy - w / 2.0, w, h: w, color, soft, plain: true, ..Shape::default() }));
        let line = |a: Flat, b: Flat, wide: f32, color: [f32; 4], soft: f32| {
            let (dx, dy) = (b[0] - a[0], b[1] - a[1]);
            let w = dx.hypot(dy) + wide;
            self.add(Item::Shape(Shape { x: f32::midpoint(a[0], b[0]) - w / 2.0, y: f32::midpoint(a[1], b[1]) - wide / 2.0, w, h: wide, round: wide / 2.0, angle: dy.atan2(dx), color, soft, plain: true, ..Shape::default() }))
        };
        let all = |wide: f32, color: [f32; 4], [dx, dy]: Flat, soft: f32| -> Made<()> {
            if points.len() == 1 {
                return oval([points[0][0] + dx, points[0][1] + dy], wide, color, soft);
            }
            points.windows(2).try_for_each(|two| line([two[0][0] + dx, two[0][1] + dy], [two[1][0] + dx, two[1][1] + dy], wide, color, soft))
        };
        let still = [0.0, 0.0];
        match stroke.does {
            Does::Line | Does::Erase => all(wide, color, still, 0.0)?,
            // Thick and wet: a dark edge, its color, and light along its upper left
            Does::Goo => {
                all(wide, between_colors(color, 0.0, 0.3), still, 0.0)?;
                all(wide * 0.8, color, [-wide * 0.02, -wide * 0.03], 0.0)?;
                all(wide * 0.2, between_colors(color, 1.0, 0.62), [-wide * 0.15, -wide * 0.19], 0.0)?;
            }
            // A light of its own: a soft halo and a bright middle
            Does::Glow => {
                let [r, g, b, a] = color;
                all(wide * 2.7, [r, g, b, a * 0.2 * bright], still, wide * 1.1)?;
                all(wide * 0.86, [r, g, b, a * 0.92], still, wide * 0.16)?;
                all(wide * 0.34, between_colors(color, 1.0, 0.72), still, wide * 0.08)?;
            }
            Does::Beads => {
                for at in beads(points, (wide * 1.25).max(0.002)) {
                    oval(at, wide, color, 0.0)?;
                    oval([at[0] - wide * 0.17, at[1] - wide * 0.2], wide * 0.32, between_colors(color, 1.0, 0.65), 0.0)?;
                }
            }
            Does::Fill => {
                // Fewer rows for a small one. Each reaches a little into the next, by more than a pixel, so no seams show between
                let (top, low) = points.iter().fold((f32::MAX, f32::MIN), |(a, b), p| (a.min(p[1]), b.max(p[1])));
                let rows = stroke.rows(size);
                let high = (low - top) / rows as f32;
                let level = |row: usize| crossings(points, top + (row as f32 + 0.5) * high);
                let mut next = level(0);
                for row in 0..rows {
                    let now = std::mem::replace(&mut next, level(row + 1));
                    for two in now.chunks_exact(2) {
                        let middle = f32::midpoint(two[0], two[1]);
                        let over = if next.chunks_exact(2).any(|n| n[0] <= middle && middle <= n[1]) { OVERLAP.max(high * 0.3) } else { 0.0 };
                        self.add(Item::Shape(Shape { x: two[0], y: top + row as f32 * high, w: two[1] - two[0], h: high + over, color, plain: true, ..Shape::default() }))?;
                    }
                }
                // (The outline is thick enough to hide the rows' ends)
                let wide = wide.max(high * 1.8);
                all(wide, color, still, 0.0)?;
                line(points[points.len() - 1], points[0], wide, color, 0.0)?;
            }
        }
        Ok(())
    }
}

pub(crate) fn register(engine: &mut Engine, world: &Rc<World>) {
    engine.register_fn("stroke", |does: &str, color: INT, size: INT, points: Array| -> Made<String> {
        let does = match does {
            "line" => 'l',
            "fill" => 'f',
            "erase" => 'x',
            "goo" => 'g',
            "glow" => 'n',
            "beads" => 'b',
            other => return Err(format!("A stroke can't {other}. There's line, fill, erase, goo, glow, and beads").into()),
        };
        let points = points
            .iter()
            .map(|p| {
                let p = p.read_lock::<Array>().ok_or("A point of a stroke is [x, y]")?;
                let [x, y] = p.as_slice() else { return Err("A point of a stroke is [x, y]".into()) };
                Ok([num(x)?, num(y)?])
            })
            .collect::<Made<Vec<Flat>>>()?;
        if points.is_empty() {
            return Err("A stroke needs a point".into());
        }
        Ok(write(does, color.clamp(0, 25) as usize, size.clamp(0, 9) as usize, &simpler(&points, 0.0028)))
    });
    let w1 = world.clone();
    engine.register_fn("drawing", move |text: &str, x: Dynamic, y: Dynamic, size: Dynamic, colors: Array, paper: &str| w1.show_drawing(text, [num(&x)?, num(&y)?, num(&size)?], &colors, paper, &Shown::new(&Map::new())?));
    let w1 = world.clone();
    engine.register_fn("drawing", move |text: &str, x: Dynamic, y: Dynamic, size: Dynamic, colors: Array, paper: &str, how: Map| w1.show_drawing(text, [num(&x)?, num(&y)?, num(&size)?], &colors, paper, &Shown::new(&how)?));
    engine.register_fn("drawing_many", |text: &str| -> Made<INT> { Ok(many(&read(text)?, 1.0) as INT) });
    engine.register_fn("is_drawing", |text: &str| read(text).is_ok());
    let w1 = world.clone();
    engine.register_fn("drawing_look", move |text: &str, colors: Array| -> Made<Dynamic> {
        let mut map = Map::new();
        map.insert("colors".into(), colors.into());
        told(&w1, text, &map)
    });
}
