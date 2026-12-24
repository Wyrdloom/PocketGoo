//! Soft shapes: one smooth skin around some balls, cans, blocks, and lines that melt into each other, or around a drawing
//! that's puffed up. Each is made once, kept by a name, and drawn with a goo's face, wobble, and shine.

use crate::{
    doodle::Doodle,
    goo::{self, MARKS},
    scene::{Form, Point, Solid, sub, unit},
    script::{Made, World, num},
    wear::{Turn, matrix, turned},
};
use rhai::{Array, Dynamic, Engine, INT, Map};
use std::{
    cell::Cell,
    collections::BTreeMap,
    rc::Rc,
};

/// The most shapes a game keeps. The rest are made again when they're needed.
const MOST: usize = 80;
/// How many squares of skin go across a shape, unless it says.
const FINE: f32 = 30.0;
/// The numbers for each corner of the skin: its place, the way it faces, where it is on the drawing, how much it's part of
/// a leg and of a wing, and its color.
pub const EACH: usize = 14;

/// Where a face is on a shape, and which way it looks, in radians.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Spot {
    pub at: Point,
    pub size: f32,
    pub turn: f32,
    pub tilt: f32,
}

/// A shape's skin. It stands on 0, and is as large as its parts say.
#[derive(Debug, PartialEq)]
pub struct Soft {
    /// Its own number, never used again, so what draws it knows when it has a new one.
    pub id: usize,
    pub version: INT,
    pub corners: Vec<f32>,
    pub triangles: Vec<u32>,
    pub low: Point,
    pub high: Point,
    pub face: Option<Spot>,
    /// The drawing on it.
    pub picture: Option<Rc<Doodle>>,
}

thread_local! {
    static MADE: Cell<usize> = const { Cell::new(0) };
}

#[derive(Clone, Copy, Debug)]
enum Kind {
    Ball,
    Can { top: f32 },
    Block,
    Ring,
    /// A line from its middle to there, with how wide its end is beside its start.
    Line { to: Point, top: f32 },
}

#[derive(Clone, Copy, Debug)]
struct Part {
    kind: Kind,
    at: Point,
    half: Point,
    round: f32,
    /// The way back from the shape's turn to its own.
    back: Option<Turn>,
    soft: f32,
    cut: bool,
    color: [f32; 3],
    /// How far it reaches from `at`.
    reach: f32,
}

fn long(v: Point) -> f32 {
    (v[0] * v[0] + v[1] * v[1] + v[2] * v[2]).sqrt()
}

impl Part {
    /// How far a place is from it, or less than 0 inside. For an egg that's about right, and exact near its skin.
    fn far(&self, place: Point) -> f32 {
        let mut p = sub(place, self.at);
        if let Some(back) = &self.back {
            p = turned(back, p);
        }
        let [w, h, d] = self.half;
        match self.kind {
            Kind::Ball => {
                let one = long([p[0] / w, p[1] / h, p[2] / d]);
                let two = long([p[0] / (w * w), p[1] / (h * h), p[2] / (d * d)]);
                if two < 1e-6 { -w.min(h).min(d) } else { one * (one - 1.0) / two }
            }
            Kind::Block => {
                let r = self.round;
                let q = [p[0].abs() - w + r, p[1].abs() - h + r, p[2].abs() - d + r];
                long(q.map(|v| v.max(0.0))) + q[0].max(q[1]).max(q[2]).min(0.0) - r
            }
            Kind::Can { top } => {
                // (Made as if round, for one that's wider than deep)
                let r = self.round;
                let out = p[0].hypot(p[2] * w / d);
                let (low, high, tall) = ((w - r).max(0.001), (w * top - r).max(0.0), (h - r).max(0.001));
                let q = [out, p[1]];
                let (k1, k2) = ([high, tall], [high - low, 2.0 * tall]);
                let ca = [q[0] - q[0].min(if q[1] < 0.0 { low } else { high }), q[1].abs() - tall];
                let part = (((k1[0] - q[0]) * k2[0] + (k1[1] - q[1]) * k2[1]) / (k2[0] * k2[0] + k2[1] * k2[1])).clamp(0.0, 1.0);
                let cb = [q[0] - k1[0] + k2[0] * part, q[1] - k1[1] + k2[1] * part];
                let inside = if cb[0] < 0.0 && ca[1] < 0.0 { -1.0 } else { 1.0 };
                inside * (ca[0] * ca[0] + ca[1] * ca[1]).min(cb[0] * cb[0] + cb[1] * cb[1]).sqrt() - r
            }
            Kind::Ring => {
                let out = p[0].hypot(p[2]) - w + h;
                out.hypot(p[1]) - h
            }
            Kind::Line { to, top } => {
                let (all, along) = (to[0] * to[0] + to[1] * to[1] + to[2] * to[2], to[0] * p[0] + to[1] * p[1] + to[2] * p[2]);
                let part = (along / all.max(1e-9)).clamp(0.0, 1.0);
                long([p[0] - to[0] * part, p[1] - to[1] * part, p[2] - to[2] * part]) - w * (1.0 + (top - 1.0) * part)
            }
        }
    }
}

/// How far a place is from the skin of all the parts, melted into each other.
fn melted(parts: &[Part], place: Point) -> f32 {
    let mut far = f32::MAX;
    for part in parts {
        let own = part.far(place);
        let k = part.soft.max(0.0001);
        if part.cut {
            let h = (0.5 - 0.5 * (far + own) / k).clamp(0.0, 1.0);
            far = far + (-own - far) * h + k * h * (1.0 - h);
        } else if far == f32::MAX {
            far = own;
        } else {
            let h = (0.5 + 0.5 * (far - own) / k).clamp(0.0, 1.0);
            far = far + (own - far) * h - k * h * (1.0 - h);
        }
    }
    far
}

fn tint(parts: &[Part], place: Point) -> [f32; 3] {
    let mut sum = [0.0; 3];
    let mut all = 0.0;
    let near = parts.iter().filter(|p| !p.cut).map(|p| p.far(place)).fold(f32::MAX, f32::min);
    for part in parts.iter().filter(|p| !p.cut) {
        // (Colors meet in a soft edge, a tenth as wide as the parts melt)
        let much = (-(part.far(place) - near) / (part.soft * 0.12 + 0.004)).exp();
        all += much;
        for (sum, own) in sum.iter_mut().zip(part.color) {
            *sum += own * much;
        }
    }
    sum.map(|v| v / all.max(1e-6))
}

/// The skin where `far` is 0, in a box cut into cubes `step` wide: corners with their ways, and triangles. `far` may be
/// asked anywhere, and is never more than `steep` times as large as the way to the skin.
pub fn skin(low: Point, high: Point, step: f32, steep: f32, far: &impl Fn(Point) -> f32) -> (Vec<(Point, Point)>, Vec<u32>) {
    let many: [usize; 3] = std::array::from_fn(|i| ((high[i] - low[i]) / step).ceil().max(1.0) as usize + 1);
    let place = |x: usize, y: usize, z: usize| [low[0] + x as f32 * step, low[1] + y as f32 * step, low[2] + z as f32 * step];
    let at = |x: usize, y: usize, z: usize| (z * many[1] + y) * many[0] + x;
    let mut fars = vec![0.0f32; many[0] * many[1] * many[2]];
    // In blocks of cubes, since most of the box is nowhere near the skin
    const TOGETHER: usize = 5;
    let half = (TOGETHER as f32 - 1.0) * step / 2.0;
    for z0 in (0..many[2]).step_by(TOGETHER) {
        for y0 in (0..many[1]).step_by(TOGETHER) {
            for x0 in (0..many[0]).step_by(TOGETHER) {
                let middle = place(x0, y0, z0).map(|v| v + half);
                let all = far(middle);
                let none = all.abs() > (half * 1.74 + step * 1.8) * steep;
                for z in z0..(z0 + TOGETHER).min(many[2]) {
                    for y in y0..(y0 + TOGETHER).min(many[1]) {
                        for x in x0..(x0 + TOGETHER).min(many[0]) {
                            fars[at(x, y, z)] = if none { all } else { far(place(x, y, z)) };
                        }
                    }
                }
            }
        }
    }
    let slope = |p: Point| {
        let e = step * 0.35;
        let d: Point = std::array::from_fn(|i| {
            let (mut a, mut b) = (p, p);
            a[i] += e;
            b[i] -= e;
            (far(a) - far(b)) / (2.0 * e)
        });
        d
    };
    let mut corners = Vec::new();
    let mut found = vec![u32::MAX; fars.len()];
    const EDGES: [(usize, usize); 12] = [(0, 1), (2, 3), (4, 5), (6, 7), (0, 2), (1, 3), (4, 6), (5, 7), (0, 4), (1, 5), (2, 6), (3, 7)];
    for z in 0..many[2] - 1 {
        for y in 0..many[1] - 1 {
            for x in 0..many[0] - 1 {
                let ends: [f32; 8] = std::array::from_fn(|i| fars[at(x + (i & 1), y + (i >> 1 & 1), z + (i >> 2))]);
                let inside = ends.iter().filter(|v| **v < 0.0).count();
                if inside == 0 || inside == 8 {
                    continue;
                }
                // The middle of where the skin crosses the cube's edges
                let (mut sum, mut crossed) = ([0.0; 3], 0.0);
                for (a, b) in EDGES {
                    if (ends[a] < 0.0) != (ends[b] < 0.0) {
                        let part = ends[a] / (ends[a] - ends[b]);
                        for (i, sum) in sum.iter_mut().enumerate() {
                            let (from, to) = ((a >> i & 1) as f32, (b >> i & 1) as f32);
                            *sum += from + (to - from) * part;
                        }
                        crossed += 1.0;
                    }
                }
                let base = place(x, y, z);
                let mut p: Point = std::array::from_fn(|i| base[i] + sum[i] / crossed * step);
                // (Nudged onto the skin itself, which rounds off what the cubes leave)
                let way = slope(p);
                let steepness = (way[0] * way[0] + way[1] * way[1] + way[2] * way[2]).max(1e-6);
                let off = (far(p) / steepness.sqrt()).clamp(-0.4 * step, 0.4 * step) / steepness.sqrt();
                p = std::array::from_fn(|i| p[i] - way[i] * off);
                found[at(x, y, z)] = corners.len() as u32;
                corners.push((p, unit(slope(p))));
            }
        }
    }
    let mut triangles = Vec::with_capacity(corners.len() * 6);
    for z in 0..many[2] - 1 {
        for y in 0..many[1] - 1 {
            for x in 0..many[0] - 1 {
                let here = fars[at(x, y, z)] < 0.0;
                for (axis, next) in [(0, at(x + 1, y, z)), (1, at(x, y + 1, z)), (2, at(x, y, z + 1))] {
                    // (An edge the skin crosses has four cubes around it, each with a corner)
                    if (fars[next] < 0.0) == here {
                        continue;
                    }
                    let (b, c) = match axis { 0 => ([0, 1, 0], [0, 0, 1]), 1 => ([0, 0, 1], [1, 0, 0]), _ => ([1, 0, 0], [0, 1, 0]) };
                    if [x, y, z].iter().zip(b.iter().zip(c)).any(|(v, (b, c))| *v < b + c) {
                        continue;
                    }
                    let four = [(0, 0), (1, 0), (1, 1), (0, 1)].map(|(i, j)| found[at(x - b[0] * i - c[0] * j, y - b[1] * i - c[1] * j, z - b[2] * i - c[2] * j)]);
                    if four.contains(&u32::MAX) {
                        continue;
                    }
                    let four = if here { four } else { [four[3], four[2], four[1], four[0]] };
                    triangles.extend([four[0], four[1], four[2], four[0], four[2], four[3]]);
                }
            }
        }
    }
    (corners, triangles)
}

impl Soft {
    pub(crate) fn new(version: INT, corners: Vec<f32>, triangles: Vec<u32>, face: Option<Spot>, picture: Option<Rc<Doodle>>) -> Self {
        let side = |pick: fn(f32, f32) -> f32, from: f32| std::array::from_fn(|i| corners.chunks_exact(EACH).map(|c| c[i]).fold(from, pick));
        let id = MADE.with(|made| { made.set(made.get() + 1); made.get() });
        Self { id, version, low: side(f32::min, f32::MAX), high: side(f32::max, f32::MIN), corners, triangles, face, picture }
    }

    fn of_parts(version: INT, parts: &[Part], fine: f32, face: Option<Spot>) -> Made<Self> {
        let (mut low, mut high) = ([f32::MAX; 3], [f32::MIN; 3]);
        for part in parts.iter().filter(|p| !p.cut) {
            for i in 0..3 {
                low[i] = low[i].min(part.at[i] - part.reach);
                high[i] = high[i].max(part.at[i] + part.reach);
            }
        }
        // (The parts say how far they could reach however they're turned, so look for where the skin really ends)
        let step = {
            let rough = (0..3).map(|i| high[i] - low[i]).fold(0.0, f32::max) / 14.0;
            let (found, _) = skin(low.map(|v| v - rough), high.map(|v| v + rough), rough, 1.6, &|p| melted(parts, p));
            if found.is_empty() {
                return Err("There's nothing in that shape".into());
            }
            for i in 0..3 {
                low[i] = found.iter().map(|c| c.0[i]).fold(f32::MAX, f32::min) - rough * 0.7;
                high[i] = found.iter().map(|c| c.0[i]).fold(f32::MIN, f32::max) + rough * 0.7;
            }
            (0..3).map(|i| high[i] - low[i] - rough * 1.4).fold(0.0, f32::max) / fine
        };
        let (skin, triangles) = skin(low.map(|v| v - step), high.map(|v| v + step), step, 1.6, &|p| melted(parts, p));
        let mut corners = Vec::with_capacity(skin.len() * EACH);
        for (place, way) in skin {
            let [r, g, b] = tint(parts, place);
            corners.extend([place[0], place[1], place[2], way[0], way[1], way[2], 0.0, 0.0, 0.0, 0.0, r, g, b, 1.0]);
        }
        Ok(Self::new(version, corners, triangles, face, None))
    }
}

pub(crate) fn point(value: &Dynamic) -> Made<Point> {
    let list = value.read_lock::<Array>().ok_or("A place in a shape is [x, y, z]")?;
    let [x, y, z] = list.as_slice() else { return Err("A place in a shape is [x, y, z]".into()) };
    Ok([num(x)?, num(y)?, num(z)?])
}

/// The parts a script listed. One with `around` stands that many times in a circle.
fn read_parts(world: &World, list: &Array) -> Made<Vec<Part>> {
    let mut parts = Vec::new();
    for item in list {
        let map = item.read_lock::<Map>().ok_or("Each part of a shape is a map, such as #{ form: \"ball\", y: 1, w: 1 }")?;
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let w = one("w", 1.0)?.max(0.001);
        let half = [w / 2.0, one("h", w)?.max(0.001) / 2.0, one("d", w)?.max(0.001) / 2.0];
        let least = half[0].min(half[1]).min(half[2]);
        let at = [one("x", 0.0)?, one("y", 0.0)?, one("z", 0.0)?];
        let form = map.get("form").map_or_else(|| "ball".to_string(), Dynamic::to_string);
        let top = one("top", 1.0)?.clamp(0.0, 4.0);
        let round = one("round", least * 0.3)?.clamp(0.0, least);
        let kind = match form.as_str() {
            "ball" => Kind::Ball,
            "can" => Kind::Can { top },
            "block" => Kind::Block,
            "ring" => Kind::Ring,
            "line" => Kind::Line { to: sub(point(map.get("to").ok_or("A line in a shape needs to: [x, y, z]")?)?, at), top },
            other => return Err(format!("A shape has no part named {other}. There's ball, can, block, ring, and line").into()),
        };
        let reach = match kind {
            Kind::Line { to, .. } => long(to) + half[0] * top.max(1.0),
            Kind::Ball => half[0].max(half[1]).max(half[2]),
            Kind::Ring => half[0],
            _ => (half[0] * top.max(1.0)).hypot(half[1]).hypot(half[2] * top.max(1.0)),
        };
        let [turn, tilt, roll] = [one("turn", 0.0)?, one("tilt", 0.0)?, one("roll", 0.0)?].map(f32::to_radians);
        let [r, g, b, _] = match map.get("color") {
            Some(color) => world.color(&color.to_string())?,
            None => [1.0; 4],
        };
        let around = one("around", 1.0)?.clamp(1.0, 24.0) as usize;
        for i in 0..around {
            let angle = std::f32::consts::TAU * i as f32 / around as f32;
            let (sin, cos) = angle.sin_cos();
            let turn_whole = turn + angle;
            let still = [turn_whole, tilt, roll] == [0.0; 3];
            // (Back again is the same turns the other way, which is the other way up for a table of turns)
            let m = matrix([turn_whole, tilt, roll]);
            parts.push(Part {
                kind: match kind {
                    Kind::Line { to, top } => Kind::Line { to: [to[0] * cos + to[2] * sin, to[1], to[2] * cos - to[0] * sin], top },
                    other => other,
                },
                at: [at[0] * cos + at[2] * sin, at[1], at[2] * cos - at[0] * sin],
                half,
                // (A ring is as thick as it's high)
                round,
                back: (!still && !matches!(kind, Kind::Line { .. })).then(|| std::array::from_fn(|i| std::array::from_fn(|j| m[j][i]))),
                soft: one("soft", 0.1)?.max(0.0),
                cut: map.get("cut").is_some_and(|v| v.as_bool().unwrap_or(false)),
                color: [r, g, b],
                reach,
            });
        }
    }
    if parts.is_empty() || parts.len() > 80 || parts[0].cut {
        return Err("A shape has from 1 to 80 parts, and the first one can't be cut away".into());
    }
    Ok(parts)
}

pub(crate) fn read_spot(map: &Map) -> Made<Spot> {
    let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
    Ok(Spot { at: [one("x", 0.0)?, one("y", 0.5)?, one("z", 0.0)?], size: one("size", 0.5)?.max(0.001), turn: one("turn", 0.0)?.to_radians(), tilt: one("tilt", 0.0)?.to_radians() })
}

fn keep(shapes: &mut BTreeMap<String, Rc<Soft>>, name: &str, shape: Soft) {
    if shapes.len() >= MOST && !shapes.contains_key(name) {
        shapes.clear();
    }
    shapes.insert(name.to_string(), Rc::new(shape));
}

impl World {
    fn solid_shape(&self, name: &str, map: &Map) -> Made<()> {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let shape = self.shapes.borrow().get(name).cloned().ok_or_else(|| format!("There is no shape named {name}. Make it with shape(\"{name}\", 1, #{{ }}) first"))?;
        let size = one("size", 1.0)?.max(0.0);
        let at = [one("x", 0.0)?, one("y", 0.0)?, one("z", 0.0)?];
        let high = (shape.high[1] * size).max(0.0001);
        let turn = one("turn", 0.0)?.to_radians();
        let pose = self.pose(map, at, high)?;
        let (sin, cos) = turn.sin_cos();
        let lean = [pose.lean[0] * cos - pose.lean[1] * sin, pose.lean[0] * sin + pose.lean[1] * cos];
        let marks = map.get("marks").map_or_else(String::new, Dynamic::to_string);
        let marks = if marks.is_empty() { 0 } else { MARKS.iter().position(|known| *known == marks).ok_or_else(|| format!("There are no marks named {marks}. There's {}", MARKS.join(", ")))? };
        let ink = self.color(&map.get("mark").map_or_else(|| "#ffffff".to_string(), Dynamic::to_string))?;
        let mut color = self.color(&map.get("color").map_or_else(|| "#ffffff".to_string(), Dynamic::to_string))?;
        if color[3] > 0.99 {
            color[3] = 1.0 - 0.36 * map.get("clear").map_or(Ok(0.0), num)?.clamp(0.0, 1.0);
        }
        let wide = size * (1.0 - pose.stretch * 0.5);
        // (How much its legs swing and its wings beat, from 0 to 15 each)
        let part = |v: f32| (v.clamp(0.0, 1.0) * 15.0).round();
        let gait = part((pose.gait * one("steps", 1.0)?).max(one("wave", 0.0)?)) * 16.0 + part(one("flap", 0.0)?);
        let mut used = self.used_shapes.borrow_mut();
        let which = used.iter().position(|s| s.id == shape.id).unwrap_or_else(|| {
            used.push(shape.clone());
            used.len() - 1
        });
        drop(used);
        self.add_solids(vec![Solid {
            form: Form::Shape,
            at: [at[0], at[1] + pose.hop * high, at[2]],
            size: [wide, size * (1.0 + pose.stretch), wide],
            round: goo::marked(marks, one("glow", 0.0)?, ink),
            top: pose.stride,
            turn,
            tilt: one("tilt", 0.0)?.to_radians(),
            roll: one("roll", 0.0)?.to_radians(),
            color,
            lean,
            face: pose.face.filter(|_| shape.face.is_some()),
            look: self.look_named(map)?,
            flow: which as f32,
            sway: [gait, high],
        }])
    }
}

pub(crate) fn register(engine: &mut Engine, world: &Rc<World>) {
    let w1 = world.clone();
    engine.register_fn("new_shape", move |name: &str, version: INT| w1.shapes.borrow().get(name).is_none_or(|shape| shape.version != version) || w1.is_outdated("shape", name));
    let w1 = world.clone();
    engine.register_fn("shape", move |name: &str, version: INT, map: Map| -> Made<()> {
        let face = map.get("face").map(|face| face.read_lock::<Map>().ok_or_else(|| "A shape's face is a map, such as #{ y: 1, size: 0.5 }".into()).and_then(|face| read_spot(&face))).transpose()?;
        let made = if let Some(drawing) = map.get("drawing") {
            crate::doodle::puffed(&w1, version, &drawing.to_string(), &map, face)?
        } else {
            let list = map.get("parts").and_then(|v| v.read_lock::<Array>()).ok_or("A shape needs its parts, or a drawing")?;
            let fine = map.get("fine").map_or(Ok(FINE), num)?.clamp(6.0, 90.0);
            Soft::of_parts(version, &read_parts(&w1, &list)?, fine, face)?
        };
        w1.is_made("shape", name);
        keep(&mut w1.shapes.borrow_mut(), name, made);
        Ok(())
    });
    let w1 = world.clone();
    engine.register_fn("solid_shape", move |name: &str, map: Map| w1.solid_shape(name, &map));
    let w1 = world.clone();
    engine.register_fn("shape_size", move |name: &str| -> Made<Map> {
        let shape = w1.shapes.borrow().get(name).cloned().ok_or_else(|| format!("There is no shape named {name}"))?;
        let mut map = Map::new();
        for (name, i) in [("w", 0), ("h", 1), ("d", 2)] {
            map.insert(name.into(), Dynamic::from_float((shape.high[i] - if i == 1 { 0.0 } else { shape.low[i] }).into()));
        }
        Ok(map)
    });
}
