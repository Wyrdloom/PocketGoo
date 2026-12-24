//! Solid things that stand, tip over, and knock each other down in 3D: skittles, dominoes, towers of cans, and what's thrown at
//! them. Each is a block, a can, a ball, or a pin, with a weight that can turn any way. What stays still, such as a wall or a
//! step, is given beside them. Only what moves takes any work, so a hall full of dominoes costs nothing until one falls.

use crate::script::{Made, World, num};
use rhai::{Array, Dynamic, Engine, Map};
use std::rc::Rc;

type P = [f64; 3];
/// A turn, as a quaternion: x, y, z, and w.
type Q = [f64; 4];

/// The most things that move, and that stay still.
pub const MOST: usize = 120;
const MOST_STILL: usize = 80;
/// The longest a thing moves before what it touches is looked at again, in seconds.
const PART: f64 = 1.0 / 240.0;
const ROUNDS: usize = 8;
/// How deep things may sink into each other, so they keep touching while they stand.
const SINK: f64 = 0.004;

fn plus(a: P, b: P, by: f64) -> P {
    [a[0] + b[0] * by, a[1] + b[1] * by, a[2] + b[2] * by]
}
fn minus(a: P, b: P) -> P {
    plus(a, b, -1.0)
}
fn dot(a: P, b: P) -> f64 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}
fn cross(a: P, b: P) -> P {
    [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
}
fn long(a: P) -> f64 {
    dot(a, a).sqrt()
}

/// The three ways of something turned: its own right, top, and front.
type Ways = [P; 3];
fn ways([x, y, z, w]: Q) -> Ways {
    [
        [1.0 - 2.0 * (y * y + z * z), 2.0 * (x * y + z * w), 2.0 * (x * z - y * w)],
        [2.0 * (x * y - z * w), 1.0 - 2.0 * (x * x + z * z), 2.0 * (y * z + x * w)],
        [2.0 * (x * z + y * w), 2.0 * (y * z - x * w), 1.0 - 2.0 * (x * x + y * y)],
    ]
}
fn out_of(turn: &Ways, v: P) -> P {
    std::array::from_fn(|i| turn[0][i] * v[0] + turn[1][i] * v[1] + turn[2][i] * v[2])
}
fn into(turn: &Ways, v: P) -> P {
    [dot(turn[0], v), dot(turn[1], v), dot(turn[2], v)]
}
fn times(a: Q, b: Q) -> Q {
    [
        a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1],
        a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0],
        a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3],
        a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2],
    ]
}
/// Turn, tilt, and roll in degrees, as solids are drawn: rolled, then tilted, then turned.
fn from_angles([turn, tilt, roll]: P) -> Q {
    let half = |axis: usize, by: f64| {
        let (s, c) = (by.to_radians() / 2.0).sin_cos();
        let mut q = [0.0, 0.0, 0.0, c];
        q[axis] = s;
        q
    };
    times(half(1, turn), times(half(0, tilt), half(2, -roll)))
}
fn to_angles(turn: &Ways) -> P {
    // (The front is [sin turn cos tilt, -sin tilt, cos turn cos tilt])
    let tilt = (-turn[2][1]).clamp(-1.0, 1.0).asin();
    let (yaw, roll) = if tilt.cos() > 1e-4 { (turn[2][0].atan2(turn[2][2]), -turn[0][1].atan2(turn[1][1])) } else { ((-turn[0][2]).atan2(turn[0][0]), 0.0) };
    [yaw, tilt, roll].map(f64::to_degrees)
}

#[derive(Clone, Copy, Debug, PartialEq)]
enum Form {
    Block,
    Can,
    Ball,
    /// Narrow at the neck and round at the top, standing on a flat foot.
    Pin,
}
/// A pin's rounds from its foot up: how high each is, of its height, and how wide, of its width.
const PIN: [[f64; 2]; 5] = [[0.2, 0.86], [0.38, 1.0], [0.56, 0.74], [0.73, 0.48], [0.885, 0.5]];

#[derive(Clone, Debug)]
struct Body {
    form: Form,
    half: P,
    at: P,
    turn: Q,
    speed: P,
    spin: P,
    /// One over its weight, and over how hard it is to turn about each of its own ways. 0 stays still.
    light: f64,
    ease: P,
    bounce: f64,
    grip: f64,
    sticky: bool,
    /// How far any of it is from its middle.
    reach: f64,
    /// Seconds it has hardly moved, and whether it's left alone until something bumps it.
    calm: f64,
    asleep: bool,
    /// Round places of its own that touch others: where, and how far they reach.
    knobs: Vec<(P, f64)>,
    hit: f64,
    touched: Option<usize>,
}

impl Body {
    fn new(form: Form, half: P) -> Self {
        let [w, h, d] = half;
        let mut knobs = Vec::new();
        match form {
            Form::Ball => knobs.push(([0.0; 3], w)),
            Form::Block => {
                for x in [-w, w] {
                    for y in [-h, h] {
                        for z in [-d, d] {
                            knobs.push(([x, y, z], 0.0));
                        }
                    }
                }
                for y in [-h, h] {
                    knobs.extend([([0.0, y, -d], 0.0), ([0.0, y, d], 0.0), ([-w, y, 0.0], 0.0), ([w, y, 0.0], 0.0)]);
                }
            }
            Form::Can | Form::Pin => {
                for i in 0..8 {
                    let (s, c) = (f64::from(i) * std::f64::consts::FRAC_PI_4).sin_cos();
                    let foot = if form == Form::Pin { 0.62 } else { 1.0 };
                    knobs.push(([s * w * foot, -h, c * w * foot], 0.0));
                    if form == Form::Can {
                        knobs.push(([s * w, h, c * w], 0.0));
                    }
                }
                if form == Form::Pin {
                    knobs.extend(PIN.map(|[up, wide]| ([0.0, (up * 2.0 - 1.0) * h, 0.0], wide * w)));
                } else {
                    let n = (h / w).ceil().clamp(1.0, 5.0) as i32;
                    knobs.extend((0..n).map(|i| ([0.0, (f64::from(i) + 0.5) / f64::from(n) * (h * 2.0 - w * 2.0).max(0.0) - (h - w).max(0.0), 0.0], w.min(h))));
                }
            }
        }
        let reach = if form == Form::Ball { w } else { long(half) };
        Self { form, half, at: [0.0; 3], turn: [0.0, 0.0, 0.0, 1.0], speed: [0.0; 3], spin: [0.0; 3], light: 0.0, ease: [0.0; 3], bounce: 0.3, grip: 0.4, sticky: false, reach, calm: 0.0, asleep: false, knobs, hit: 0.0, touched: None }
    }

    fn weigh(&mut self, weight: f64) {
        self.light = 1.0 / weight;
        let [w, h, d] = self.half.map(|v| v * v);
        let hard = match self.form {
            Form::Ball => [0.4 * w; 3],
            Form::Block => [(h + d) / 3.0, (w + d) / 3.0, (w + h) / 3.0],
            _ => [w / 4.0 + h / 3.0, w / 2.0, w / 4.0 + h / 3.0],
        };
        self.ease = hard.map(|v| self.light / v.max(1e-6));
    }

    /// How far a place, as the body sees it, is from its skin, below 0 inside, and the way out.
    fn skin(&self, at: P) -> (f64, P) {
        let [w, h, d] = self.half;
        let round = |middle: P, size: f64| {
            let away = minus(at, middle);
            let far = long(away);
            (far - size, if far > 1e-9 { away.map(|v| v / far) } else { [0.0, 1.0, 0.0] })
        };
        match self.form {
            Form::Ball => round([0.0; 3], w),
            Form::Pin => self.knobs[8..].iter().map(|&(middle, size)| round(middle, size)).min_by(|a, b| a.0.total_cmp(&b.0)).unwrap_or((9.0, [0.0, 1.0, 0.0])),
            Form::Block => {
                let past = [at[0].abs() - w, at[1].abs() - h, at[2].abs() - d];
                let i = (0..3).max_by(|&a, &b| past[a].total_cmp(&past[b])).unwrap_or(1);
                if past[i] <= 0.0 {
                    let mut way = [0.0; 3];
                    way[i] = at[i].signum();
                    return (past[i], way);
                }
                let away = [past[0].max(0.0) * at[0].signum(), past[1].max(0.0) * at[1].signum(), past[2].max(0.0) * at[2].signum()];
                let far = long(away);
                (far, away.map(|v| v / far))
            }
            Form::Can => {
                let off = at[0].hypot(at[2]);
                let side = if off > 1e-9 { [at[0] / off, 0.0, at[2] / off] } else { [1.0, 0.0, 0.0] };
                let (past, over) = (off - w, at[1].abs() - h);
                if past <= 0.0 || over <= 0.0 {
                    return if past > over { (past, side) } else { (over, [0.0, at[1].signum(), 0.0]) };
                }
                let far = past.hypot(over);
                (far, [side[0] * past / far, at[1].signum() * over / far, side[2] * past / far])
            }
        }
    }
    fn still(&self) -> bool {
        self.light == 0.0 || self.asleep
    }
}

/// Two things that touch, or one and the floor.
struct Touch {
    a: usize,
    b: Option<usize>,
    /// From b to a.
    way: P,
    /// From each one's middle to where they touch.
    arms: [P; 2],
    gap: f64,
    sticky: bool,
    bounce: f64,
    grip: f64,
    /// How fast they should part, and what has pushed them so far, along the way and across it.
    part: f64,
    pushed: f64,
    across: [f64; 2],
}

struct Scene {
    bodies: Vec<Body>,
    ways: Vec<Ways>,
    pull: f64,
    floor: Option<f64>,
    floor_grip: f64,
    push: P,
}

impl Scene {
    fn wake(&mut self, i: usize) {
        self.bodies[i].asleep = false;
        self.bodies[i].calm = 0.0;
    }

    fn touches(&mut self) -> Vec<Touch> {
        let mut out = Vec::new();
        let n = self.bodies.len();
        let new = |a: usize, b: Option<usize>, way: P, arms: [P; 2], gap: f64, sticky: bool, bounce: f64, grip: f64| Touch { a, b, way, arms, gap, sticky, bounce, grip, part: 0.0, pushed: 0.0, across: [0.0; 2] };
        if let Some(floor) = self.floor {
            for (i, body) in self.bodies.iter().enumerate().filter(|(_, b)| !b.still()) {
                if body.at[1] - body.reach > floor + 0.02 {
                    continue;
                }
                for (knob, size) in &body.knobs {
                    let arm = out_of(&self.ways[i], *knob);
                    let gap = body.at[1] + arm[1] - size - floor;
                    if gap < 0.01 {
                        out.push(new(i, None, [0.0, 1.0, 0.0], [plus(arm, [0.0, 1.0, 0.0], -size), [0.0; 3]], gap, false, body.bounce, body.grip * self.floor_grip));
                    }
                }
            }
        }
        let mut woken = Vec::new();
        for a in 0..n {
            for b in a + 1..n {
                let (one, two) = (&self.bodies[a], &self.bodies[b]);
                if one.still() && two.still() || one.light + two.light == 0.0 {
                    continue;
                }
                let apart = minus(one.at, two.at);
                let sticky = one.sticky != two.sticky && one.light > 0.0 && two.light > 0.0;
                let near = if sticky { 0.1 } else { 0.01 };
                let reach = one.reach + two.reach + near;
                if dot(apart, apart) > reach * reach {
                    continue;
                }
                let from = out.len();
                for (i, j) in [(a, b), (b, a)] {
                    let (knobbed, skinned) = (&self.bodies[i], &self.bodies[j]);
                    // (A ball's one knob is all of it, so its skin has nothing to add but against a corner)
                    if knobbed.light == 0.0 && skinned.form == Form::Ball && knobbed.form != Form::Ball {
                        continue;
                    }
                    // (What stands still may be long, and its corners alone would miss what's between them, so the other way does it)
                    let knobs = if knobbed.form == Form::Pin && skinned.form == Form::Pin { if i == b { &[][..] } else { &knobbed.knobs[8..] } } else { &knobbed.knobs[..] };
                    if knobbed.form == Form::Ball && skinned.form == Form::Ball && i == b {
                        continue;
                    }
                    for (knob, size) in knobs {
                        let arm = out_of(&self.ways[i], *knob);
                        let own = into(&self.ways[j], minus(plus(knobbed.at, arm, 1.0), skinned.at));
                        let (far, way) = skinned.skin(own);
                        let gap = far - size;
                        if gap >= near {
                            continue;
                        }
                        let way = out_of(&self.ways[j], way);
                        let arm = plus(arm, way, -size);
                        let other = minus(plus(knobbed.at, arm, 1.0), skinned.at);
                        let (grip, bounce) = (if sticky { 3.0 } else { (knobbed.grip * skinned.grip).sqrt() }, knobbed.bounce.max(skinned.bounce));
                        out.push(new(i, Some(j), way, [arm, other], gap, sticky, if sticky { 0.0 } else { bounce }, grip));
                    }
                }
                if out.len() > from {
                    woken.push((a, b));
                }
            }
        }
        for (a, b) in woken {
            // One that hardly moves, such as a neighbor coming to rest, wakes nobody
            for (i, j) in [(a, b), (b, a)] {
                let other = &self.bodies[j];
                if self.bodies[i].asleep && (long(other.speed) > 0.12 || long(other.spin) > 0.3) {
                    self.wake(i);
                }
            }
        }
        out
    }

    fn speed_at(&self, touch: &Touch) -> P {
        let one = &self.bodies[touch.a];
        let speed = plus(one.speed, cross(one.spin, touch.arms[0]), 1.0);
        touch.b.map_or(speed, |b| {
            let two = &self.bodies[b];
            minus(minus(speed, two.speed), cross(two.spin, touch.arms[1]))
        })
    }

    /// How much a push along a way at a touch changes how fast they part.
    fn give(&self, touch: &Touch, way: P) -> f64 {
        let one = |i: usize, arm: P| {
            let body = &self.bodies[i];
            if body.still() {
                return 0.0;
            }
            let turn = into(&self.ways[i], cross(arm, way));
            body.light + (0..3).map(|k| turn[k] * turn[k] * body.ease[k]).sum::<f64>()
        };
        one(touch.a, touch.arms[0]) + touch.b.map_or(0.0, |b| one(b, touch.arms[1]))
    }

    fn push(&mut self, i: usize, arm: P, way: P, by: f64) {
        if self.bodies[i].still() {
            return;
        }
        let turn = into(&self.ways[i], cross(arm, way));
        let body = &mut self.bodies[i];
        body.speed = plus(body.speed, way, by * body.light);
        let spin: P = std::array::from_fn(|k| turn[k] * body.ease[k] * by);
        body.spin = plus(body.spin, out_of(&self.ways[i], spin), 1.0);
    }
    fn push_both(&mut self, touch: &Touch, way: P, by: f64) {
        self.push(touch.a, touch.arms[0], way, by);
        if let Some(b) = touch.b {
            self.push(b, touch.arms[1], way, -by);
        }
    }

    fn part(&mut self, part: f64) {
        for (body, ways) in self.bodies.iter_mut().zip(&mut self.ways) {
            if !body.still() {
                body.speed = plus(body.speed, plus(self.push, [0.0, -self.pull, 0.0], 1.0), part);
                *ways = self::ways(body.turn);
            }
        }
        let mut touches = self.touches();
        for i in 0..touches.len() {
            let meet = -dot(self.speed_at(&touches[i]), touches[i].way);
            let touch = &mut touches[i];
            // (Resting things meet a little each time, which is no bump)
            touch.part = if meet > 0.7 { meet * touch.bounce } else { 0.0 };
            if meet > 0.3 && let Some(b) = touch.b {
                let a = touch.a;
                for (i, j) in [(a, b), (b, a)] {
                    if meet > self.bodies[i].hit {
                        (self.bodies[i].hit, self.bodies[i].touched) = (meet, Some(j));
                    }
                }
            }
        }
        let sides: Vec<[P; 2]> = touches
            .iter()
            .map(|t| {
                let side = cross(t.way, if t.way[0].abs() < 0.7 { [1.0, 0.0, 0.0] } else { [0.0, 1.0, 0.0] });
                let side = side.map(|v| v / long(side));
                [side, cross(t.way, side)]
            })
            .collect();
        let gives: Vec<[f64; 3]> = touches.iter().zip(&sides).map(|(t, s)| [self.give(t, t.way), self.give(t, s[0]), self.give(t, s[1])].map(|v| if v > 0.0 { 1.0 / v } else { 0.0 })).collect();
        for _ in 0..ROUNDS {
            for i in 0..touches.len() {
                let touch = &mut touches[i];
                // Out of each other a little at a time, and back together when one's sticky
                let mend = if touch.gap < -SINK { ((-touch.gap - SINK) * 0.2 / part).min(1.5) } else if touch.gap > 0.0 { -touch.gap / part * if touch.sticky { 0.1 } else { 1.0 } } else { 0.0 };
                let want = touch.part.max(mend);
                let want = if touch.part > 0.0 { want } else { mend };
                let by = (want - dot(self.speed_at(&touches[i]), touches[i].way)) * gives[i][0];
                let touch = &mut touches[i];
                let was = touch.pushed;
                touch.pushed = if touch.sticky { was + by } else { (was + by).max(0.0) };
                let (by, way, most) = (touch.pushed - was, touch.way, if touch.sticky { f64::MAX } else { touch.pushed * touch.grip });
                self.push_both(&touches[i], way, by);
                for k in 0..2 {
                    let by = -dot(self.speed_at(&touches[i]), sides[i][k]) * gives[i][k + 1];
                    let touch = &mut touches[i];
                    let was = touch.across[k];
                    touch.across[k] = (was + by).clamp(-most, most);
                    let by = touch.across[k] - was;
                    self.push_both(&touches[i], sides[i][k], by);
                }
            }
        }
        let mut leans = vec![false; self.bodies.len()];
        for touch in &touches {
            leans[touch.a] = true;
            touch.b.into_iter().for_each(|b| leans[b] = true);
        }
        for (body, leans) in self.bodies.iter_mut().zip(leans) {
            if body.still() {
                continue;
            }
            body.at = plus(body.at, body.speed, part);
            let [x, y, z] = body.spin.map(|v| v * part * 0.5);
            let more = times([x, y, z, 0.0], body.turn);
            let mut turn: Q = std::array::from_fn(|i| body.turn[i] + more[i]);
            let size = turn.iter().map(|v| v * v).sum::<f64>().sqrt();
            turn.iter_mut().for_each(|v| *v /= size);
            body.turn = turn;
            // The air takes a little of a turn, and what it lies on more, so nothing spins or rolls about for long
            let slow = 1.0 - part * if body.form == Form::Ball { 0.05 } else if leans { 3.0 } else { 0.5 };
            body.spin = body.spin.map(|v| v * slow);
            let calm = long(body.speed) < 0.09 && long(body.spin) < 0.22;
            body.calm = if calm { body.calm + part } else { 0.0 };
            if body.calm > 0.4 {
                (body.asleep, body.speed, body.spin) = (true, [0.0; 3], [0.0; 3]);
            }
        }
    }
}

fn one(map: &Map, name: &str, or: f64) -> Made<f64> {
    map.get(name).map_or(Ok(or), |v| Ok(num(v)?.into()))
}
fn three(map: &Map, names: [&str; 3]) -> Made<P> {
    Ok([one(map, names[0], 0.0)?, one(map, names[1], 0.0)?, one(map, names[2], 0.0)?])
}
fn yes(map: &Map, name: &str) -> bool {
    map.get(name).is_some_and(|v| v.as_bool().unwrap_or(false))
}

fn read(map: &Map, moves: bool) -> Made<Body> {
    let form = match map.get("form").map(Dynamic::to_string).as_deref() {
        None | Some("block") => Form::Block,
        Some("can") => Form::Can,
        Some("ball") => Form::Ball,
        Some("pin") => Form::Pin,
        Some(other) => return Err(format!("Nothing tumbles as a {other}, only as a block, can, ball, or pin").into()),
    };
    let size = one(map, "size", 1.0)?;
    let w = one(map, "w", size)?;
    let h = one(map, "h", if form == Form::Block { size } else { w })?;
    let half = [w, h, one(map, "d", if form == Form::Block { size } else { w })?].map(|v| (v / 2.0).max(0.01));
    let mut body = Body::new(form, half);
    body.at = three(map, ["x", "y", "z"])?;
    body.turn = match map.get("held_at").filter(|v| v.is_array()) {
        // (Kept as it was, since angles alone would lose a little each time)
        Some(all) => {
            let all: Vec<f64> = all.clone().into_array().map_err(|_| "held_at is what tumble gave")?.iter().map(|v| Ok(num(v)?.into())).collect::<Made<_>>()?;
            <Q>::try_from(all).map_err(|_| "held_at is what tumble gave")?
        }
        None => from_angles(three(map, ["turn", "tilt", "roll"])?),
    };
    body.bounce = one(map, "bounce", 0.3)?.clamp(0.0, 1.5);
    body.grip = one(map, "grip", 0.4)?.max(0.0);
    if moves {
        body.speed = three(map, ["vx", "vy", "vz"])?;
        body.spin = three(map, ["sx", "sy", "sz"])?;
        body.sticky = yes(map, "sticky");
        body.calm = one(map, "calm", 0.0)?;
        body.asleep = yes(map, "asleep") && body.speed == [0.0; 3] && body.spin == [0.0; 3];
        let full = 8.0 * half[0] * half[1] * half[2];
        body.weigh(one(map, "weight", full)?.max(1e-4));
    }
    Ok(body)
}

fn write(body: &Body, ways: &Ways, map: &mut Map) {
    let mut put = |name: &str, value: Dynamic| map.insert(name.into(), value);
    let angles = to_angles(ways);
    for (names, values) in [(["x", "y", "z"], body.at), (["vx", "vy", "vz"], body.speed), (["sx", "sy", "sz"], body.spin), (["turn", "tilt", "roll"], angles)] {
        for (name, value) in names.iter().zip(values) {
            put(name, Dynamic::from_float(value));
        }
    }
    put("held_at", body.turn.iter().map(|v| Dynamic::from_float(*v)).collect::<Array>().into());
    // How upright it stands: 1 when it does, 0 when it lies, and -1 on its head
    put("up", Dynamic::from_float(ways[1][1]));
    put("asleep", body.asleep.into());
    put("calm", Dynamic::from_float(body.calm));
    put("hit", Dynamic::from_float(body.hit));
}

pub fn register(engine: &mut Engine, _: &Rc<World>) {
    engine.register_fn("tumble", |things: Array, how: Map, seconds: Dynamic| -> Made<Array> {
        let seconds = f64::from(num(&seconds)?).clamp(0.0, 0.5);
        if things.len() > MOST {
            return Err(format!("{MOST} things can tumble at most").into());
        }
        let mut maps = things.into_iter().map(|v| v.try_cast::<Map>().ok_or_else(|| "Each thing that tumbles is #{ form, x, y, z, w, h, d }".into())).collect::<Made<Vec<Map>>>()?;
        let mut bodies = maps.iter().map(|m| read(m, true)).collect::<Made<Vec<Body>>>()?;
        if let Some(all) = how.get("solids") {
            let all = all.clone().into_array().map_err(|_| "solids is a list")?;
            if all.len() > MOST_STILL {
                return Err(format!("{MOST_STILL} solids can be in the way at most").into());
            }
            for solid in all {
                bodies.push(read(&solid.try_cast::<Map>().ok_or("Each of the solids is #{ form, x, y, z, w, h, d }")?, false)?);
            }
        }
        let n = maps.len();
        let turns = bodies.iter().map(|b| ways(b.turn)).collect();
        let floor = how.get("floor").map(|v| Made::Ok(f64::from(num(v)?))).transpose()?;
        let push = three(&how, ["push_x", "push_y", "push_z"])?;
        let mut scene = Scene { bodies, ways: turns, pull: one(&how, "pull", 20.0)?, floor, floor_grip: one(&how, "grip", 1.0)?, push };
        if scene.bodies[..n].iter().any(|b| !b.asleep) {
            let parts = (seconds / PART).ceil().max(1.0);
            for _ in 0..parts as usize {
                scene.part(seconds / parts);
            }
        }
        for (i, map) in maps.iter_mut().enumerate() {
            write(&scene.bodies[i], &ways(scene.bodies[i].turn), map);
            // What it bumped hardest: its place in the list, or past its end for one of the solids
            map.insert("touch".into(), Dynamic::from_int(scene.bodies[i].touched.map_or(-1, |j| j as i64)));
        }
        Ok(maps.into_iter().map(Dynamic::from_map).collect())
    });
}
