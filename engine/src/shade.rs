//! Shadows that a game can measure, such as on a wall behind a lamp, and turning things by hand. A shade is the shadow of some
//! models, kept by a name as how far each dot of it is from the shadow's edge, so it's drawn soft or sharp, compared with
//! another, and shown as an outline, and what's drawn is always what's measured.

use crate::{
    scene::{Form, Point, Solid, sub},
    script::{Made, World, num},
    wear::{self, Turn, angles_of, matrix, times, turned},
};
use rhai::{Array, Dynamic, Engine, Map};
use std::rc::Rc;

/// How many dots across a shade is.
pub const DOTS: usize = 128;
/// How far from its edge a shade still tells the distance, as a part of how wide it is.
pub const REACH: f32 = 0.1;
/// The most walls with lamplight on them in a scene.
pub const BEAMS: usize = 2;
const MOST: usize = 24;
/// How many dots wide the squares are that are looked at together.
const SQUARE: usize = 6;

/// A shadow on a square of wall: for each dot, 128 at its edge, more inside, and less outside.
#[derive(Clone, Debug, PartialEq)]
pub struct Shade {
    pub cells: Vec<u8>,
    pub wide: f32,
}

/// The light of a lamp on a wall, with the shadow in it.
#[derive(Clone, Debug, PartialEq)]
pub struct Beam {
    /// The middle of the square, and which way the wall faces, in radians.
    pub at: Point,
    pub turn: f32,
    /// How wide the shade is there.
    pub wide: f32,
    pub shade: Rc<Shade>,
    /// Another shade, whose outline is drawn on the wall.
    pub outline: Option<Rc<Shade>>,
    pub light: [f32; 4],
    /// What the shadow is filled with, and the outline's color.
    pub ink: [f32; 4],
    pub line: [f32; 4],
    /// How far the light reaches from the middle, how soft the shadow's edge is, and how thick the outline.
    pub reach: f32,
    pub soft: f32,
    pub thick: f32,
}

type Flat = [f32; 2];

/// The shape a thing's shadow has: an egg, by its two half widths and the ways they lie, or some corners all around.
enum Outline {
    Egg { middle: Flat, way: Flat, half: Flat },
    /// Its corners, and how far it swells past them.
    Corners(Vec<Flat>, f32),
}

/// The corners around some points.
fn around(mut points: Vec<Flat>) -> Vec<Flat> {
    points.sort_by(|a, b| a[0].total_cmp(&b[0]).then(a[1].total_cmp(&b[1])));
    let side = |a: Flat, b: Flat, c: Flat| (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);
    let half = |points: &mut dyn Iterator<Item = Flat>| {
        let mut out: Vec<Flat> = Vec::new();
        for p in points {
            while out.len() > 1 && side(out[out.len() - 2], out[out.len() - 1], p) <= 1e-9 {
                out.pop();
            }
            out.push(p);
        }
        out.pop();
        out
    };
    let mut all = half(&mut points.iter().copied());
    all.extend(half(&mut points.iter().rev().copied()));
    all
}

/// How far a point is from the edge of a shape with corners, below 0 inside it.
fn from_corners(corners: &[Flat], [x, y]: Flat) -> f32 {
    let (mut far, mut inside) = (f32::MAX, false);
    let mut b = corners[corners.len() - 1];
    for &a in corners {
        let (e, w) = ([b[0] - a[0], b[1] - a[1]], [x - a[0], y - a[1]]);
        let t = ((w[0] * e[0] + w[1] * e[1]) / (e[0] * e[0] + e[1] * e[1]).max(1e-12)).clamp(0.0, 1.0);
        far = far.min((w[0] - e[0] * t).powi(2) + (w[1] - e[1] * t).powi(2));
        if (a[1] > y) != (b[1] > y) && x < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0] {
            inside = !inside;
        }
        b = a;
    }
    if inside { -far.sqrt() } else { far.sqrt() }
}

impl Outline {
    /// The box it fits in, as its left, low, right, and high edges.
    fn bounds(&self) -> [f32; 4] {
        match self {
            Self::Egg { middle: [x, y], way: [c, s], half: [a, b] } => {
                let (w, h) = ((a * c).hypot(b * s), (a * s).hypot(b * c));
                [x - w, y - h, x + w, y + h]
            }
            Self::Corners(all, swell) => all.iter().fold([f32::MAX, f32::MAX, f32::MIN, f32::MIN], |[l, b, r, t], &[x, y]| [l.min(x - swell), b.min(y - swell), r.max(x + swell), t.max(y + swell)]),
        }
    }

    fn far(&self, at: Flat) -> f32 {
        match self {
            Self::Egg { middle, way: [c, s], half: [a, b] } => {
                let [x, y] = [at[0] - middle[0], at[1] - middle[1]];
                let [x, y] = [(x * c + y * s) / a, (y * c - x * s) / b];
                let (near, steep) = (x.hypot(y), (x / a).hypot(y / b));
                if near < 1e-4 { -a.min(*b) } else { near * (near - 1.0) / steep }
            }
            Self::Corners(all, swell) => from_corners(all, at) - swell,
        }
    }
}

/// A lamp far off, and the wall it shines on.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Lamp {
    /// Which way the wall faces, in radians.
    pub turn: f32,
    /// How far to the right and up the lamp is, for each unit in front of the wall.
    pub aside: Flat,
    /// How much softer a shadow is for each unit in front of the wall.
    pub blur: f32,
}

impl Lamp {
    /// Where the shadow of a point is, and how far that point is in front of the wall.
    fn throw(&self, p: Point) -> (Flat, f32) {
        let (sin, cos) = self.turn.sin_cos();
        let (right, front) = (p[0] * cos - p[2] * sin, p[0] * sin + p[2] * cos);
        ([right - self.aside[0] * front, p[1] - self.aside[1] * front], front)
    }
}

/// The outlines of a solid thing's shadow. One with a hollow, as a star has, is several.
fn outlines(s: &Solid, lamp: &Lamp) -> Vec<Outline> {
    let turn: Turn = matrix([s.turn, s.tilt, s.roll]);
    let half = s.size.map(|v| (v / 2.0).max(0.0005));
    let throw = |p: Point| {
        let p = turned(&turn, p);
        lamp.throw(std::array::from_fn(|i| s.at[i] + p[i])).0
    };
    let ring = |y: f32, w: f32, d: f32| (0..20).map(move |i| { let (sin, cos) = (std::f32::consts::TAU * i as f32 / 20.0).sin_cos(); [cos * w, y, sin * d] });
    match s.form {
        Form::Block => {
            let edge = s.round.min(half[0]).min(half[1]).min(half[2]);
            let [x, y, z] = half.map(|v| v - edge);
            vec![Outline::Corners(around((0..8).map(|i| throw([if i & 1 > 0 { x } else { -x }, if i & 2 > 0 { y } else { -y }, if i & 4 > 0 { z } else { -z }])).collect()), edge)]
        }
        Form::Can => {
            let edge = s.round.min(half[0]).min(half[1]).min(half[2]);
            let ([w, h, d], tall) = (half.map(|v| v - edge), half[1]);
            let part = |y: f32| 1.0 + (s.top - 1.0) * (y / tall * 0.5 + 0.5);
            // (A pointed top is no rounder than it's wide)
            let swell = edge * s.top.min(1.0);
            let flare = |y: f32| [(w + edge) * part(y) - swell, (d + edge) * part(y) - swell].map(|v| v.max(0.0));
            let ends = [-(h + edge - swell), h + edge - swell].map(|y| (y, flare(y)));
            vec![Outline::Corners(around(ends.into_iter().flat_map(|(y, [w, d])| ring(y, w, d)).map(throw).collect()), swell)]
        }
        Form::Star => {
            let corner = |i: usize, z: f32| {
                let (sin, cos) = (std::f32::consts::PI * i as f32 / 5.0).sin_cos();
                let far = if i.is_multiple_of(2) { 1.0 } else { 0.52 };
                throw([sin * far * half[0], cos * far * half[1], z * half[2]])
            };
            let mut all: Vec<_> = [-0.3, 0.3].iter().map(|z| Outline::Corners((0..10).map(|i| corner(i, *z)).collect(), 0.0)).collect();
            all.extend((0..10).map(|i| Outline::Corners(around(vec![corner(i, -0.3), corner(i, 0.3), corner(i + 1, -0.3), corner(i + 1, 0.3)]), 0.0)));
            // (Its middle stands out in front and behind)
            all.extend([-1.0, 1.0].into_iter().flat_map(|side| (0..10).map(move |i| (i, side))).map(|(i, side)| Outline::Corners(around(vec![corner(i, side * 0.3), corner(i + 1, side * 0.3), throw([0.0, 0.0, side * half[2]])]), 0.0)));
            all.retain(|o| matches!(o, Outline::Corners(c, _) if c.len() > 2));
            all
        }
        Form::Goo => {
            // As the drawing shapes it: a dome that runs down into a wide foot
            let mut all = Vec::with_capacity(180);
            for i in 0..9 {
                let (up, out) = (std::f32::consts::PI * (i as f32 / 8.0 - 0.5)).sin_cos();
                let foot = { let t = ((0.25 - up) / 1.0).clamp(0.0, 1.0); t * t * (3.0 - 2.0 * t) };
                let wide = out * (0.84 + (1.24 - 0.84) * foot);
                let y = (if up < 0.0 { -0.9 * (-up * 2.0).tanh() } else { up } + 0.868) / 1.868 * 2.0 - 1.0;
                let high = y * 0.5 + 0.5;
                all.extend(ring(y, wide, wide).map(|[x, y, z]| throw([(x + s.lean[0] * high * high * 1.6) * half[0], y * half[1], (z + s.lean[1] * high * high * 1.6) * half[2]])));
            }
            vec![Outline::Corners(around(all), 0.0)]
        }
        Form::Stalk => {
            let ([w, _, d], tall) = (half, s.size[1]);
            let ring = |y: f32, by: f32| ring(y * tall, w * by, d * by).map(move |[x, up, z]| [x + s.lean[0] * y * y * tall, up, z + s.lean[1] * y * y * tall]);
            (0..5).map(|i| { let (a, b) = (i as f32 / 5.0, (i + 1) as f32 / 5.0); Outline::Corners(around(ring(a, 1.0 + (s.top - 1.0) * a).chain(ring(b, 1.0 + (s.top - 1.0) * b)).map(throw).collect()), 0.0) }).collect()
        }
        // (A tree's leaves, a fish, and a soft shape, which stands on its place, are near enough to eggs)
        Form::Ball | Form::Crown | Form::Fish | Form::Shape => {
            let (up, half) = if s.form == Form::Shape { (s.sway[1] / 2.0, [half[0], s.sway[1] / 2.0, half[2]]) } else { (0.0, half) };
            let throw = |p: Point| throw([p[0], p[1] + up, p[2]]);
            let zero = throw([0.0; 3]);
            let to = |p: Point| { let at = throw(p); [at[0] - zero[0], at[1] - zero[1]] };
            let all = [to([half[0], 0.0, 0.0]), to([0.0, half[1], 0.0]), to([0.0, 0.0, half[2]])];
            let sum = |i: usize, j: usize| all.iter().map(|v| v[i] * v[j]).sum::<f32>();
            let (a, b, c) = (sum(0, 0), sum(0, 1), sum(1, 1));
            let (mean, apart) = ((a + c) / 2.0, ((a - c) / 2.0).hypot(b));
            let angle = (2.0 * b).atan2(a - c) / 2.0;
            vec![Outline::Egg { middle: zero, way: [angle.cos(), angle.sin()], half: [(mean + apart).max(1e-8).sqrt(), (mean - apart).max(1e-8).sqrt()] }]
        }
    }
}

impl Shade {
    /// The shadow of some solid things on a square of wall around 0, 0, 0.
    pub fn new(solids: &[Solid], lamp: &Lamp, wide: f32) -> Self {
        let mut far = vec![f32::MAX; DOTS * DOTS];
        let (step, reach) = (wide / DOTS as f32, wide * REACH);
        for s in solids {
            // (The further from the wall, the softer its edge)
            let soft = 1.0 + lamp.blur * lamp.throw(s.at).1.max(0.0);
            for outline in outlines(s, lamp) {
                let [left, low, right, high] = outline.bounds();
                if !(left + low + right + high).is_finite() {
                    continue;
                }
                let past = reach * soft;
                let dot = |v: f32| (v / step + DOTS as f32 / 2.0).clamp(0.0, DOTS as f32) as usize;
                let place = |dot: f32| (dot + 0.5 - DOTS as f32 / 2.0) * step;
                let (rows, cols) = (dot(low - past)..dot(high + past + step), dot(left - past)..dot(right + past + step));
                for top in rows.clone().step_by(SQUARE) {
                    for side in cols.clone().step_by(SQUARE) {
                        // (Most squares of dots are well outside or well inside, which their middle tells)
                        let half = (SQUARE - 1) as f32 / 2.0;
                        let about = outline.far([place(side as f32 + half), place(top as f32 + half)]);
                        let spare = SQUARE as f32 * step;
                        if about > past + spare {
                            continue;
                        }
                        let deep = matches!(outline, Outline::Corners(..)) && about < -past - spare;
                        for row in top..(top + SQUARE).min(rows.end) {
                            for col in side..(side + SQUARE).min(cols.end) {
                                let here = &mut far[row * DOTS + col];
                                *here = here.min(if deep { -reach } else { outline.far([place(col as f32), place(row as f32)]) / soft });
                            }
                        }
                    }
                }
            }
        }
        Self { cells: far.iter().map(|d| (128.0 - d / reach * 127.0).round().clamp(0.0, 255.0) as u8).collect(), wide }
    }

    /// How much of a dot is in shadow. (Between dots, as the drawing smooths them)
    fn dark(&self, x: f32, y: f32) -> f32 {
        let last = DOTS as f32 - 1.0;
        if x < 0.0 || y < 0.0 || x > last || y > last {
            return 0.0;
        }
        let (col, row) = (x.min(last - 0.001) as usize, y.min(last - 0.001) as usize);
        // (A dot well inside or outside has no edge beside it)
        match self.cells[row * DOTS + col] {
            0..=90 => return 0.0,
            166.. => return 1.0,
            _ => {}
        }
        let (u, v) = (x - col as f32, y - row as f32);
        let at = |r: usize, c: usize| f32::from(self.cells[r * DOTS + c]);
        let value = (at(row, col) * (1.0 - u) + at(row, col + 1) * u) * (1.0 - v) + (at(row + 1, col) * (1.0 - u) + at(row + 1, col + 1) * u) * v;
        ((value - 128.0) / 127.0 * REACH * DOTS as f32 + 0.5).clamp(0.0, 1.0)
    }

    /// Its middle, in dots, and how many of them are in shadow.
    fn middle(&self) -> (Flat, f32) {
        let (mut sum, mut x, mut y) = (0.0, 0.0, 0.0);
        for row in 0..DOTS {
            for col in 0..DOTS {
                if self.cells[row * DOTS + col] > 118 {
                    let much = self.dark(col as f32, row as f32);
                    (sum, x, y) = (sum + much, x + much * col as f32, y + much * row as f32);
                }
            }
        }
        ([x / sum.max(1.0), y / sum.max(1.0)], sum)
    }

    /// How alike two shadows are, from 0 to 1: how much of all that either covers is in both, once `other` is moved over this
    /// one, by no more than `slack` (a part of how wide it is).
    pub fn alike(&self, other: &Self, slack: f32) -> f32 {
        let (([ax, ay], a), ([bx, by], b)) = (self.middle(), other.middle());
        if a < 1.0 || b < 1.0 {
            return 0.0;
        }
        let most = slack * DOTS as f32;
        let (dx, dy) = ((bx - ax).clamp(-most, most), (by - ay).clamp(-most, most));
        let (mut both, mut either) = (0.0, 0.0);
        for row in 0..DOTS {
            for col in 0..DOTS {
                let (one, two) = (self.dark(col as f32, row as f32), other.dark(col as f32 + dx, row as f32 + dy));
                both += one.min(two);
                either += one.max(two);
            }
        }
        both / f32::max(either, 1.0)
    }
}

/// The turn about one line, by a list of radians about each side of the scene.
fn about(by: Point) -> Turn {
    let far = by.iter().map(|v| v * v).sum::<f32>().sqrt();
    if far < 1e-7 {
        return matrix([0.0; 3]);
    }
    let ([x, y, z], (s, c)) = (by.map(|v| v / far), far.sin_cos());
    let t = 1.0 - c;
    [[t * x * x + c, t * x * y - s * z, t * x * z + s * y], [t * x * y + s * z, t * y * y + c, t * y * z - s * x], [t * x * z - s * y, t * y * z + s * x, t * z * z + c]]
}

/// The turn that takes one way of standing to another, as radians about each side of the scene.
fn between(from: &Turn, to: &Turn) -> Point {
    let back: Turn = std::array::from_fn(|i| std::array::from_fn(|j| from[j][i]));
    let m = times(to, &back);
    let cos = ((m[0][0] + m[1][1] + m[2][2] - 1.0) / 2.0).clamp(-1.0, 1.0);
    let way = [m[2][1] - m[1][2], m[0][2] - m[2][0], m[1][0] - m[0][1]];
    let long = way.iter().map(|v| v * v).sum::<f32>().sqrt();
    let angle = (long / 2.0).atan2(cos);
    if long > 1e-4 {
        return way.map(|v| v / long * angle);
    }
    if cos > 0.0 {
        return [0.0; 3];
    }
    // Right around: any of the lines it leaves in place
    let i = (0..3).max_by(|a, b| m[*a][*a].total_cmp(&m[*b][*b])).unwrap_or(0);
    let line: Point = std::array::from_fn(|j| m[i][j] + f32::from(u8::from(i == j)));
    let long = line.iter().map(|v| v * v).sum::<f32>().sqrt().max(1e-6);
    line.map(|v| v / long * std::f32::consts::PI)
}

fn angles(list: Array) -> Made<Turn> {
    let list = <[Dynamic; 3]>::try_from(list).map_err(|_| Box::<rhai::EvalAltResult>::from("A way of standing is [turn, tilt, roll], in degrees"))?;
    Ok(matrix(crate::script::nums(list)?.map(f32::to_radians)))
}
fn list(turn: &Turn) -> Array {
    angles_of(turn).map(|v| Dynamic::from_float(v.to_degrees().into())).to_vec()
}

impl World {
    /// Works out the shadow of some models, and keeps it by a name.
    fn shade(&self, name: &str, things: Array, map: &Map) -> Made<()> {
        let one = |map: &Map, name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let mut solids = Vec::new();
        for thing in things {
            let thing = thing.try_cast::<Map>().ok_or("Each thing a shade is of is #{ model, x, y, z, turn, tilt, roll, size }")?;
            let known = thing.get("model").map(Dynamic::to_string).unwrap_or_default();
            let models = self.models();
            let (_, model) = models.get(&known).ok_or_else(|| format!("There is no model named {known}. Make it with model(\"{known}\") first"))?;
            let at = [one(&thing, "x", 0.0)?, one(&thing, "y", 0.0)?, one(&thing, "z", 0.0)?];
            let angles = [one(&thing, "turn", 0.0)?, one(&thing, "tilt", 0.0)?, one(&thing, "roll", 0.0)?].map(f32::to_radians);
            let size = one(&thing, "size", 1.0)?.max(0.0);
            solids.extend(model.iter().map(|piece| wear::set_down(piece, at, angles, size)));
        }
        if solids.len() > 600 {
            return Err("A shade is of 600 solid things at most".into());
        }
        let middle = [one(map, "x", 0.0)?, one(map, "y", 0.0)?, one(map, "z", 0.0)?];
        for s in &mut solids {
            s.at = sub(s.at, middle);
        }
        let lamp = Lamp { turn: one(map, "turn", 0.0)?.to_radians(), aside: [one(map, "right", 0.0)?, one(map, "up", 0.0)?], blur: one(map, "blur", 0.0)?.clamp(0.0, 4.0) };
        let made = Rc::new(Shade::new(&solids, &lamp, one(map, "wide", 4.0)?.max(0.1)));
        let mut shades = self.shades.borrow_mut();
        if shades.len() >= MOST && !shades.contains_key(name) {
            shades.clear();
        }
        shades.insert(name.to_string(), made);
        Ok(())
    }

    fn shade_named(&self, name: &str) -> Made<Rc<Shade>> {
        self.shades.borrow().get(name).cloned().ok_or_else(|| format!("There is no shade named {name}. Make it with shade(\"{name}\", things, how) first").into())
    }

    /// Shines a lamp on a wall, with a shade in its light.
    fn beam(&self, map: &Map) -> Made<()> {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let color = |name: &str, or: &str| self.color(&map.get(name).map_or_else(|| or.to_string(), Dynamic::to_string));
        let shade = self.shade_named(&map.get("shade").map(Dynamic::to_string).unwrap_or_default())?;
        let outline = map.get("outline").map(|name| self.shade_named(&name.to_string())).transpose()?;
        let bright = one("bright", 1.0)?.max(0.0);
        let mut beams = self.beams.borrow_mut();
        if beams.len() >= BEAMS {
            return Err(format!("A scene has {BEAMS} beams at most").into());
        }
        beams.push(Beam {
            at: [one("x", 0.0)?, one("y", 0.0)?, one("z", 0.0)?],
            turn: one("turn", 0.0)?.to_radians(),
            wide: one("wide", shade.wide)?.max(0.01),
            reach: one("reach", one("wide", shade.wide)? * 0.5)?.max(0.01),
            shade,
            outline,
            light: color("color", "#ffe2b0")?.map(|v| v * bright),
            ink: color("ink", "#00000000")?,
            line: color("line", "#ffffff")?,
            soft: one("soft", 0.05)?.max(0.0),
            thick: one("thick", 0.03)?.max(0.0),
        });
        Ok(())
    }
}

pub(crate) fn register(engine: &mut Engine, world: &Rc<World>) {
    let w1 = world.clone();
    engine.register_fn("shade", move |name: &str, things: Array, map: Map| w1.shade(name, things, &map));
    let w1 = world.clone();
    engine.register_fn("beam", move |map: Map| w1.beam(&map));
    let w1 = world.clone();
    engine.register_fn("alike", move |one: &str, other: &str| Made::Ok(f64::from(w1.shade_named(one)?.alike(&*w1.shade_named(other)?, 0.0))));
    let w1 = world.clone();
    engine.register_fn("alike", move |one: &str, other: &str, slack: Dynamic| Made::Ok(f64::from(w1.shade_named(one)?.alike(&*w1.shade_named(other)?, num(&slack)?))));
    engine.register_fn("turn_by", |from: Array, turn: Dynamic, tilt: Dynamic, roll: Dynamic| {
        let [turn, tilt, roll] = crate::script::nums([turn, tilt, roll])?.map(f32::to_radians);
        Made::Ok(list(&times(&about([tilt, turn, -roll]), &angles(from)?)))
    });
    engine.register_fn("turn_toward", |from: Array, to: Array, most: Dynamic| {
        let (from, to, most) = (angles(from)?, angles(to)?, num(&most)?.to_radians());
        let by = between(&from, &to);
        let far = by.iter().map(|v| v * v).sum::<f32>().sqrt();
        Made::Ok(list(&if far <= most { to } else { times(&about(by.map(|v| v * most / far)), &from) }))
    });
    engine.register_fn("turn_apart", |from: Array, to: Array| Made::Ok(f64::from(between(&angles(from)?, &angles(to)?).iter().map(|v| v * v).sum::<f32>().sqrt().to_degrees())));
}
