//! Balls that roll over a land and among solid things: golf, marbles, bowling, or a boulder down a hill. They speed up on a
//! slope as a rolling ball does, slow down on grass and hardly at all on ice, bounce, fly off a ramp, drop into holes, ride on
//! what moves, and stick where it's sticky. What's in the way is a course, made once, whose moving parts go by the time, so
//! where a ball will go can be worked out before it's sent.

use crate::{
    land::Land,
    script::{Made, World, num},
};
use rhai::{Array, Dynamic, Engine, INT, Map};
use std::{collections::BTreeMap, f64::consts::TAU, rc::Rc};

type P = [f64; 3];

/// The most solid things a course can have, the most balls that roll at once, and the most courses a game keeps.
const MOST_SOLIDS: usize = 600;
const MOST_BALLS: usize = 60;
const MOST_COURSES: usize = 6;
/// The longest a ball moves before what it touches is looked at again, in seconds.
const PART: f64 = 1.0 / 200.0;
/// Slower than this, a bump doesn't send a ball back, or it would never lie still.
const SOFT: f64 = 0.9;

fn plus(a: P, b: P, by: f64) -> P {
    [a[0] + b[0] * by, a[1] + b[1] * by, a[2] + b[2] * by]
}
fn dot(a: P, b: P) -> f64 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}
fn long(a: P) -> f64 {
    dot(a, a).sqrt()
}

/// How a kind of ground or a solid thing treats a ball.
#[derive(Clone, Copy, Debug, PartialEq)]
struct Kind {
    /// How much speed it takes each second.
    slow: f64,
    /// How much of a bump it gives back. Above 1, it kicks.
    bounce: f64,
    /// The least speed a bump sends a ball off with, however softly it came.
    kick: f64,
    /// Whether a ball that bumps it stays there.
    sticky: bool,
}
const PLAIN: Kind = Kind { slow: 2.5, bounce: 0.5, kick: 0.0, sticky: false };

#[derive(Clone, Copy, Debug, PartialEq)]
enum Form {
    Block,
    Can,
    Ball,
}

/// Something solid, and how it moves.
#[derive(Clone, Debug)]
struct Thing {
    form: Form,
    at: P,
    half: P,
    /// Turn, tilt, and roll, in radians.
    angles: P,
    kind: Kind,
    name: String,
    /// There and back, in so many seconds, from a part of the way through.
    slide: P,
    every: f64,
    start: f64,
    /// Radians a second about its upright axis, and clockwise.
    spin: f64,
    whirl: f64,
    /// How far it swings to each side, about a point so far above its middle.
    swing: f64,
    hang: f64,
    /// Which of the course's movers the script moves it by, from 0 to 1, in place of the time. It then slides that far of its
    /// way, and turns that far of its twist about a point.
    by: Option<usize>,
    twist: f64,
    pivot: P,
    moves: bool,
    /// How far from where it's put any of it can be.
    reach: f64,
}

type Turn = [P; 3];

/// As the columns of a solid's own right, top, and front.
fn turned([turn, tilt, roll]: P) -> Turn {
    let ((sy, cy), (sx, cx), (sz, cz)) = (turn.sin_cos(), tilt.sin_cos(), roll.sin_cos());
    // Turned about the upright axis, after tilting towards the player, after rolling clockwise
    let after = |v: P| {
        let v = [v[0], v[1] * cx - v[2] * sx, v[1] * sx + v[2] * cx];
        [v[0] * cy + v[2] * sy, v[1], v[2] * cy - v[0] * sy]
    };
    [after([cz, -sz, 0.0]), after([sz, cz, 0.0]), after([0.0, 0.0, 1.0])]
}
fn out_of(turn: &Turn, v: P) -> P {
    std::array::from_fn(|i| turn[0][i] * v[0] + turn[1][i] * v[1] + turn[2][i] * v[2])
}
fn into(turn: &Turn, v: P) -> P {
    [dot(turn[0], v), dot(turn[1], v), dot(turn[2], v)]
}

impl Thing {
    /// Where its middle is at a time, and its angles. `part` is how far the script has moved it, when that's what moves it.
    fn place(&self, time: f64, part: f64) -> (P, P) {
        if !self.moves {
            return (self.at, self.angles);
        }
        if self.by.is_some() {
            let turn = self.twist * part;
            let ((s, c), off) = (turn.sin_cos(), plus(self.at, self.pivot, -1.0));
            let at = plus(self.pivot, [off[0] * c + off[2] * s, off[1], off[2] * c - off[0] * s], 1.0);
            return (plus(at, self.slide, part), [self.angles[0] + turn, self.angles[1], self.angles[2]]);
        }
        let round = (time / self.every + self.start) * TAU;
        let at = plus(self.at, self.slide, 0.5 - 0.5 * round.cos());
        let swing = self.swing * round.sin();
        let angles = [self.angles[0] + self.spin * time, self.angles[1], self.angles[2] + self.whirl * time + swing];
        if self.hang == 0.0 {
            return (at, angles);
        }
        let from = plus(self.at, [0.0, 1.0, 0.0], self.hang);
        (plus(from, turned(angles)[1], -self.hang), angles)
    }

    /// How deep a ball is in it: the way out, how far apart they are, and where they touch, as the thing itself sees it.
    fn meets(&self, turn: &Turn, middle: P, at: P, size: f64) -> (P, f64, P) {
        let own = into(turn, plus(at, middle, -1.0));
        let [w, h, d] = self.half;
        let near = match self.form {
            Form::Ball => {
                let far = long(own).max(1e-9);
                own.map(|v| v / far * w)
            }
            Form::Block => [own[0].clamp(-w, w), own[1].clamp(-h, h), own[2].clamp(-d, d)],
            Form::Can => {
                let far = own[0].hypot(own[2]).max(1e-9);
                let by = (w / far).min(1.0);
                [own[0] * by, own[1].clamp(-h, h), own[2] * by]
            }
        };
        let away = plus(own, near, -1.0);
        let far = long(away);
        let inside = match self.form {
            Form::Ball => long(own) < w,
            _ => far < 1e-9,
        };
        if !inside {
            return (out_of(turn, away.map(|v| v / far.max(1e-9))), far - size, near);
        }
        // Its middle is inside, so it leaves by the nearest side
        let far = own[0].hypot(own[2]).max(1e-9);
        let (way, deep) = match self.form {
            Form::Ball => (own.map(|v| v / long(own).max(1e-9)), w - long(own)),
            Form::Can if w - far < h - own[1].abs() => ([own[0] / far, 0.0, own[2] / far], w - far),
            Form::Can => ([0.0, own[1].signum(), 0.0], h - own[1].abs()),
            Form::Block => {
                let sides = [w - own[0].abs(), h - own[1].abs(), d - own[2].abs()];
                let i = (0..3).min_by(|&a, &b| sides[a].total_cmp(&sides[b])).unwrap_or(1);
                let mut way = [0.0; 3];
                way[i] = own[i].signum();
                (way, sides[i])
            }
        };
        (out_of(turn, way), -deep - size, own)
    }
}

/// A round hole in the ground: where, how wide from its middle, how high its rim is, and how deep it goes.
#[derive(Clone, Copy, Debug)]
struct Hole {
    x: f64,
    z: f64,
    wide: f64,
    rim: f64,
    deep: f64,
}

/// A part of the scene where something pushes: from one corner to the other, and how hard each way.
#[derive(Clone, Copy, Debug)]
struct Wind {
    low: P,
    high: P,
    push: P,
}

#[derive(Debug)]
pub struct Course {
    version: INT,
    land: Option<Rc<Land>>,
    pull: f64,
    /// How the kinds of the land treat a ball, in the land's order.
    grounds: Vec<(String, Kind)>,
    things: Vec<Thing>,
    /// The names the script moves things by.
    movers: Vec<String>,
    holes: Vec<Hole>,
    winds: Vec<Wind>,
    /// How high the water is, and how fast a ball has to go to skip over it.
    water: Option<(f64, f64)>,
}

/// Which thing a ball stuck to, and where on it. The ground is -2.
type Held = Option<(INT, P)>;

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Ball {
    pub at: P,
    pub speed: P,
    pub size: f64,
    /// How much of its weight it has: less, and it floats down.
    pub light: f64,
    /// How much speed its spin gives it to the right of where it's going, each second, or to the left below 0. A hard bump takes half.
    pub curve: f64,
    /// It sticks to whatever it touches next.
    pub sticky: bool,
    held: Held,
    /// What it touched last this moment, how hard, which way that faces, and which solid thing it was, or -1.
    pub touch: String,
    pub hit: f64,
    pub way: P,
    pub thing: INT,
    pub on: bool,
    pub rest: bool,
    pub wet: bool,
    pub skips: INT,
    /// The hole it's in, or -1.
    pub hole: INT,
}

/// What a ball touches: the way out, how far apart they are, how fast that side moves, and how it treats a ball.
struct Touch<'a> {
    way: P,
    gap: f64,
    moving: P,
    kind: Kind,
    name: &'a str,
    thing: INT,
}

/// How far each of a course's movers goes in a moment, from and to, and how far through that moment it is.
#[derive(Clone, Copy)]
struct Moved<'a> {
    parts: &'a [[f64; 2]],
    at: f64,
    step: f64,
}
impl Moved<'_> {
    const NONE: Moved<'static> = Moved { parts: &[], at: 1.0, step: 0.0 };
    fn of(&self, thing: &Thing) -> f64 {
        thing.by.and_then(|i| self.parts.get(i)).map_or(0.0, |[from, to]| from + (to - from) * self.at)
    }
    fn before(self) -> Self {
        Self { at: self.at - self.step, ..self }
    }
}

impl Course {
    /// The ground's closest point to a ball, as the way out and how far apart they are.
    fn ground(&self, land: &Land, at: P, size: f64) -> (P, f64) {
        let high = |x: f64, z: f64| f64::from(land.at(x as f32, z as f32));
        let slope = |x: f64, z: f64| land.slope(x as f32, z as f32).map(f64::from);
        let steep = |[a, b]: [f64; 2]| {
            let n = 1.0 / (1.0 + a * a + b * b).sqrt();
            [-a * n, n, -b * n]
        };
        let (h, s) = (high(at[0], at[2]), slope(at[0], at[2]));
        let way = steep(s);
        let gap = (at[1] - h) * way[1] - size;
        // (On all but steep ground that's as good as exact)
        if at[1] <= h || gap > size * 2.0 && way[1] > 0.7 || s[0].hypot(s[1]) < 0.35 && gap > -size {
            return (way, gap);
        }
        let (mut best, mut out) = (at[1] - h, [0.0, 1.0, 0.0]);
        let (mut x, mut z, mut h, mut s) = (at[0], at[2], h, s);
        for _ in 0..5 {
            let by = 1.0 / (1.0 + s[0] * s[0] + s[1] * s[1]);
            x += ((at[0] - x) + (at[1] - h) * s[0]) * by;
            z += ((at[2] - z) + (at[1] - h) * s[1]) * by;
            let off = (x - at[0]).hypot(z - at[2]);
            if off > size * 2.0 {
                (x, z) = (at[0] + (x - at[0]) / off * size * 2.0, at[2] + (z - at[2]) / off * size * 2.0);
            }
            (h, s) = (high(x, z), slope(x, z));
            let away = [at[0] - x, at[1] - h, at[2] - z];
            let far = long(away);
            if far < best && far > 1e-6 {
                (best, out) = (far, away.map(|v| v / far));
            }
        }
        // (Close to it, the ground's own slope is steadier than the way from one point)
        (if dot(out, way) > 0.97 { way } else { out }, best - size)
    }

    fn touches<'a>(&'a self, ball: &Ball, time: f64, part: f64, moved: Moved, out: &mut Vec<Touch<'a>>) {
        out.clear();
        let (at, size) = (ball.at, ball.size);
        let near = size * 0.06;
        let mut over = false;
        for (i, hole) in self.holes.iter().enumerate() {
            let (dx, dz) = (at[0] - hole.x, at[2] - hole.z);
            let off = dx.hypot(dz);
            if off >= hole.wide || at[1] > hole.rim + size * 2.0 || at[1] < hole.rim - hole.deep - size {
                continue;
            }
            over = true;
            let mut put = |way: P, gap: f64, slow: f64| {
                if gap < near {
                    out.push(Touch { way, gap, moving: [0.0; 3], kind: Kind { slow, bounce: 0.25, ..PLAIN }, name: "hole", thing: -3 - i as INT });
                }
            };
            put([0.0, 1.0, 0.0], at[1] - (hole.rim - hole.deep) - size, 9.0);
            if off > 1e-6 {
                let way = [-dx / off, 0.0, -dz / off];
                if at[1] < hole.rim {
                    put(way, hole.wide - off - size, 1.0);
                } else {
                    let rim = [hole.x + dx / off * hole.wide, hole.rim, hole.z + dz / off * hole.wide];
                    let away = plus(at, rim, -1.0);
                    let far = long(away).max(1e-9);
                    put(away.map(|v| v / far), far - size, 1.0);
                }
            }
        }
        if let Some(land) = self.land.as_ref().filter(|_| !over) {
            let (way, gap) = self.ground(land, at, size);
            if gap < near {
                let (name, kind) = &self.grounds[land.made_at(at[0] as f32, at[2] as f32)];
                out.push(Touch { way, gap, moving: [0.0; 3], kind: *kind, name, thing: -2 });
            }
        }
        for (i, thing) in self.things.iter().enumerate() {
            let reach = thing.reach + size + near;
            if (at[0] - thing.at[0]).abs() > reach || (at[2] - thing.at[2]).abs() > reach || (at[1] - thing.at[1]).abs() > reach {
                continue;
            }
            let (middle, angles) = thing.place(time, moved.of(thing));
            let turn = turned(angles);
            let (way, gap, own) = thing.meets(&turn, middle, at, size);
            if gap >= near {
                continue;
            }
            let moving = if thing.moves {
                let (then, angles) = thing.place(time - part, moved.before().of(thing));
                let was = plus(then, out_of(&turned(angles), own), 1.0);
                plus(plus(middle, out_of(&turn, own), 1.0), was, -1.0).map(|v| v / part)
            } else {
                [0.0; 3]
            };
            out.push(Touch { way, gap, moving, kind: thing.kind, name: &thing.name, thing: i as INT });
        }
    }

    /// The hole a ball is in, with its middle below the rim, or -1.
    fn hole_at(&self, at: P, size: f64) -> INT {
        let inside = |hole: &Hole| (at[0] - hole.x).hypot(at[2] - hole.z) < hole.wide && at[1] < hole.rim && at[1] > hole.rim - hole.deep - size;
        self.holes.iter().position(inside).map_or(-1, |i| i as INT)
    }

    /// Moves a ball on by a moment.
    fn part<'a>(&'a self, ball: &mut Ball, time: f64, part: f64, moved: Moved, touches: &mut Vec<Touch<'a>>) {
        if ball.wet {
            return;
        }
        if let Some((thing, own)) = ball.held {
            // What it's stuck to takes it along
            if let Some(thing) = usize::try_from(thing).ok().and_then(|i| self.things.get(i)) {
                let (middle, angles) = thing.place(time, moved.of(thing));
                ball.at = plus(middle, out_of(&turned(angles), own), 1.0);
            }
            (ball.speed, ball.rest) = ([0.0; 3], true);
            return;
        }
        let before = ball.speed;
        let mut floor = None;
        let mut pull = [0.0, -self.pull * ball.light, 0.0];
        for wind in &self.winds {
            if (0..3).all(|i| ball.at[i] >= wind.low[i] && ball.at[i] <= wind.high[i]) {
                pull = plus(pull, wind.push, 1.0);
            }
        }
        let across = ball.speed[0].hypot(ball.speed[2]);
        if ball.curve != 0.0 && across > 0.5 {
            pull = plus(pull, [-ball.speed[2] / across, 0.0, ball.speed[0] / across], ball.curve);
        }
        if ball.on {
            // Part of what a slope gives goes into turning it, so it speeds up less than something that slides
            let into = dot(pull, ball.way);
            pull = plus(pull, plus(pull, ball.way, -into), -2.0 / 7.0);
        }
        ball.speed = plus(ball.speed, pull, part);
        ball.at = plus(ball.at, ball.speed, part);
        (ball.on, ball.rest) = (false, false);
        self.touches(ball, time, part, moved, touches);
        // (Known before anything can stop it: one that falls straight down a hole touches nothing on its way)
        ball.hole = self.hole_at(ball.at, ball.size);
        for touch in touches.iter() {
            if touch.gap < 0.0 {
                ball.at = plus(ball.at, touch.way, -touch.gap);
            }
            let past = plus(ball.speed, touch.moving, -1.0);
            let meet = -dot(past, touch.way);
            if meet < 0.0 {
                continue;
            }
            let mut along = plus(past, touch.way, meet);
            if meet > ball.hit {
                ball.hit = meet;
            }
            ball.touch.clear();
            ball.touch.push_str(touch.name);
            (ball.thing, ball.way) = (touch.thing, touch.way);
            if ball.sticky || touch.kind.sticky && meet > 0.4 {
                // (What it's on may have moved a little since)
                let own = usize::try_from(touch.thing).ok().and_then(|i| self.things.get(i)).map_or(ball.at, |thing| {
                    let (middle, angles) = thing.place(time, moved.of(thing));
                    into(&turned(angles), plus(ball.at, middle, -1.0))
                });
                (ball.held, ball.speed, ball.rest, ball.sticky) = (Some((touch.thing, own)), [0.0; 3], true, false);
                return;
            }
            let back = if meet > SOFT { (meet * touch.kind.bounce).max(touch.kind.kick) } else if meet > 0.05 { touch.kind.kick } else { 0.0 };
            if meet > SOFT {
                ball.curve *= 0.5;
            }
            // Rubbing against it takes a little with a hard bump, and rolling takes some all the time
            let up = touch.way[1];
            let mut slow = if meet > SOFT { meet * 0.08 } else { 0.0 };
            if up > 0.35 {
                (ball.on, slow) = (true, slow + (touch.kind.slow * up + long(along) * 0.12) * part);
            }
            let fast = long(along);
            along = if fast <= slow { [0.0; 3] } else { along.map(|v| v * (1.0 - slow / fast)) };
            if up > 0.35 && back == 0.0 {
                floor = Some(touch.moving);
            }
            ball.speed = plus(plus(along, touch.way, back), touch.moving, 1.0);
        }
        // It's at rest once what it lies on has stopped it, also while it leans on a wall. On its way up a slope it stands still
        // for a moment before it rolls back, which isn't rest, so it was still the moment before too.
        ball.rest = floor.is_some_and(|moving| {
            let slow = |speed: [f64; 3]| {
                // (What still goes into the wall is stopped by it)
                let past = touches.iter().fold(plus(speed, moving, -1.0), |past, t| plus(past, t.way, (-dot(past, t.way)).max(0.0)));
                long(past) < 0.004
            };
            slow(ball.speed) && (moving != [0.0; 3] || slow(before))
        });
        // (A hole is dry inside, also one that goes down below the water's level)
        if let Some((level, skip)) = self.water
            && ball.hole < 0
            && ball.at[1] - ball.size < level
        {
            let fast = ball.speed[0].hypot(ball.speed[2]);
            if ball.speed[1] <= 0.0 && fast > skip && -ball.speed[1] < fast * 0.6 && ball.at[1] > level - ball.size {
                // Fast and flat enough, it skips like a stone
                ball.hit = ball.hit.max(1.0);
                ball.speed = [ball.speed[0] * 0.86, (-ball.speed[1] * 0.7).max(1.6), ball.speed[2] * 0.86];
                ball.at[1] = level + ball.size;
                ball.skips += 1;
                ball.touch = "water".into();
            } else if ball.at[1] < level - ball.size * 0.2 {
                (ball.wet, ball.rest, ball.speed) = (true, true, [0.0; 3]);
            }
        }
    }

    /// How far each mover goes, in the course's order, from a script's map of numbers, or of [from, to].
    fn read_movers(&self, map: &Map) -> Made<Vec<[f64; 2]>> {
        let one = |name: &String| match map.get(name.as_str()) {
            None => Ok([0.0; 2]),
            Some(v) if v.is_array() => <[f64; 2]>::try_from(row(v.clone(), "How far a mover goes is a number, or [from, to]")?).map_err(|_| "How far a mover goes is a number, or [from, to]".into()),
            Some(v) => Ok([num(v)?.into(); 2]),
        };
        self.movers.iter().map(one).collect()
    }

    /// Moves balls on by some seconds, to the time given, while what the script moves goes from one place to another.
    pub fn roll(&self, balls: &mut [Ball], time: f64, seconds: f64, bump: bool, movers: &[[f64; 2]]) {
        let parts = (seconds / PART).ceil().clamp(1.0, 400.0);
        let part = seconds / parts;
        if part <= 0.0 {
            return;
        }
        for ball in balls.iter_mut() {
            (ball.hit, ball.touch) = (0.0, String::new());
            ball.thing = -1;
        }
        let mut touches = Vec::new();
        for n in 1..=parts as usize {
            let now = time - seconds + part * n as f64;
            let moved = Moved { parts: movers, at: n as f64 / parts, step: 1.0 / parts };
            for ball in balls.iter_mut() {
                self.part(ball, now, part, moved, &mut touches);
            }
            if bump {
                knock(balls);
            }
        }
    }
}

/// Balls that run into each other share what speed they came together with.
fn knock(balls: &mut [Ball]) {
    for a in 0..balls.len() {
        for b in a + 1..balls.len() {
            let away = plus(balls[b].at, balls[a].at, -1.0);
            let (far, both) = (long(away).max(1e-9), balls[a].size + balls[b].size);
            if far >= both || balls[a].wet || balls[b].wet {
                continue;
            }
            let way = away.map(|v| v / far);
            let weight = |ball: &Ball| if ball.held.is_some() { 0.0 } else { ball.size.powi(-3) };
            let (one, two) = (weight(&balls[a]), weight(&balls[b]));
            if one + two == 0.0 {
                continue;
            }
            let meet = dot(plus(balls[a].speed, balls[b].speed, -1.0), way).max(0.0);
            for (i, share, sign) in [(a, one / (one + two), -1.0), (b, two / (one + two), 1.0)] {
                balls[i].at = plus(balls[i].at, way, sign * (both - far) * share);
                balls[i].speed = plus(balls[i].speed, way, sign * meet * 1.85 * share);
                balls[i].hit = balls[i].hit.max(meet);
                balls[i].rest = false;
            }
        }
    }
}

fn one(map: &Map, name: &str, or: f64) -> Made<f64> {
    map.get(name).map_or(Ok(or), |v| Ok(num(v)?.into()))
}
fn point(map: &Map, names: [&str; 3]) -> Made<P> {
    Ok([one(map, names[0], 0.0)?, one(map, names[1], 0.0)?, one(map, names[2], 0.0)?])
}
fn list(map: &Map, name: &str) -> Made<Array> {
    map.get(name).map_or(Ok(Array::new()), |v| v.clone().into_array().map_err(|_| format!("{name} is a list").into()))
}
fn row(value: Dynamic, about: &str) -> Made<Vec<f64>> {
    value.into_array().map_err(|_| about.to_string())?.iter().map(|v| Ok(num(v)?.into())).collect()
}
fn yes(map: &Map, name: &str) -> bool {
    map.get(name).is_some_and(|v| v.as_bool().unwrap_or(false))
}

fn read_ball(map: &Map) -> Made<Ball> {
    let mut held = None;
    if let Some(all) = map.get("held").filter(|v| v.is_array())
        && let [thing, x, y, z] = row(all.clone(), "held is what roll gave")?[..]
    {
        held = Some((thing as INT, [x, y, z]));
    }
    Ok(Ball {
        at: point(map, ["x", "y", "z"])?,
        speed: point(map, ["vx", "vy", "vz"])?,
        size: (one(map, "size", 1.0)? / 2.0).max(0.01),
        light: one(map, "light", 1.0)?,
        curve: one(map, "curve", 0.0)?,
        sticky: yes(map, "sticky"),
        held,
        way: [one(map, "nx", 0.0)?, one(map, "ny", 1.0)?, one(map, "nz", 0.0)?],
        on: yes(map, "on"),
        wet: yes(map, "wet"),
        skips: one(map, "skips", 0.0)? as INT,
        hole: -1,
        thing: -1,
        ..Ball::default()
    })
}

/// Puts what became of a ball in its map, which keeps whatever else the script has there.
fn write_ball(ball: &Ball, map: &mut Map) {
    let mut put = |name: &str, value: Dynamic| map.insert(name.into(), value);
    for (names, values) in [(["x", "y", "z"], ball.at), (["vx", "vy", "vz"], ball.speed), (["nx", "ny", "nz"], ball.way)] {
        for (name, value) in names.iter().zip(values) {
            put(name, Dynamic::from_float(value));
        }
    }
    if ball.curve != 0.0 || map.contains_key("curve") {
        map.insert("curve".into(), Dynamic::from_float(ball.curve));
    }
    let mut put = |name: &str, value: Dynamic| map.insert(name.into(), value);
    put("hit", Dynamic::from_float(ball.hit));
    put("touch", ball.touch.clone().into());
    for (name, value) in [("thing", ball.thing), ("skips", ball.skips), ("hole", ball.hole)] {
        put(name, Dynamic::from_int(value));
    }
    for (name, value) in [("on", ball.on), ("rest", ball.rest), ("wet", ball.wet), ("sticky", ball.sticky)] {
        put(name, Dynamic::from_bool(value));
    }
    put("held", ball.held.map_or(Dynamic::UNIT, |(thing, own)| {
        let mut all = vec![Dynamic::from_int(thing)];
        all.extend(own.map(Dynamic::from_float));
        all.into()
    }));
}

impl World {
    fn shape_course(&self, version: INT, map: &Map) -> Made<Course> {
        let mut kinds: BTreeMap<String, Kind> = BTreeMap::new();
        if let Some(all) = map.get("kinds") {
            for (name, about) in all.clone().try_cast::<Map>().ok_or("kinds is a map, such as #{ ice: #{ slow: 0.3 } }")? {
                let about = about.try_cast::<Map>().ok_or("Each kind is #{ slow, bounce, kick, sticky }")?;
                kinds.insert(name.to_string(), Kind { slow: one(&about, "slow", PLAIN.slow)?, kick: one(&about, "kick", 0.0)?.clamp(0.0, 60.0), bounce: one(&about, "bounce", PLAIN.bounce)?.clamp(0.0, 3.0), sticky: yes(&about, "sticky") });
            }
        }
        let known = |name: &str| kinds.get(name).copied().unwrap_or(PLAIN);
        let land = match map.get("land") {
            None => None,
            Some(name) => Some(self.lands.borrow().get(&name.to_string()).cloned().ok_or_else(|| format!("There is no land named {name}. Make it before the course"))?),
        };
        let grounds = land.iter().flat_map(|land| &land.kinds).map(|k| (k.name.clone(), known(&k.name))).collect();
        let (mut things, mut movers) = (Vec::new(), Vec::<String>::new());
        for solid in list(map, "solids")? {
            let solid = solid.try_cast::<Map>().ok_or("Each of a course's solids is as for solid_block, with its kind")?;
            let form = match solid.get("form").map(Dynamic::to_string).as_deref() {
                None | Some("block") => Form::Block,
                Some("can") => Form::Can,
                Some("ball") => Form::Ball,
                Some(other) => return Err(format!("A course has no solids like {other}, only block, can, and ball").into()),
            };
            let size = one(&solid, "size", 1.0)?;
            let w = one(&solid, "w", size)?;
            let half = [w / 2.0, one(&solid, "h", if form == Form::Block { size } else { w })? / 2.0, one(&solid, "d", if form == Form::Block { size } else { w })? / 2.0];
            let slide = match solid.get("slide") {
                None => [0.0; 3],
                Some(way) => <P>::try_from(row(way.clone(), "slide is [right, up, front]")?).map_err(|_| "slide is [right, up, front]")?,
            };
            let name = solid.get("kind").map(Dynamic::to_string).unwrap_or_default();
            let [spin, whirl, swing] = point(&solid, ["spin", "whirl", "swing"])?.map(f64::to_radians);
            let hang = one(&solid, "hang", 0.0)?;
            let by = solid.get("by").map(|name| {
                let name = name.to_string();
                movers.iter().position(|m| *m == name).unwrap_or_else(|| {
                    movers.push(name);
                    movers.len() - 1
                })
            });
            let at = point(&solid, ["x", "y", "z"])?;
            let pivot = match solid.get("pivot") {
                None => at,
                Some(v) => <P>::try_from(row(v.clone(), "pivot is [x, y, z]")?).map_err(|_| "pivot is [x, y, z]")?,
            };
            let round = plus(at, pivot, -1.0);
            things.push(Thing {
                form,
                at,
                half,
                angles: point(&solid, ["turn", "tilt", "roll"])?.map(f64::to_radians),
                kind: known(&name),
                name,
                slide,
                every: one(&solid, "every", 4.0)?.max(0.1),
                start: one(&solid, "start", 0.0)?,
                spin,
                whirl,
                swing,
                hang,
                by,
                twist: one(&solid, "twist", 0.0)?.to_radians(),
                pivot,
                moves: by.is_some() || slide != [0.0; 3] || spin != 0.0 || whirl != 0.0 || swing != 0.0,
                reach: long(half) + long(slide) + if swing != 0.0 || whirl != 0.0 { hang.abs() * 2.0 } else { 0.0 } + if by.is_some() { round[0].hypot(round[2]) * 2.0 } else { 0.0 },
            });
        }
        if things.len() > MOST_SOLIDS {
            return Err(format!("A course can have {MOST_SOLIDS} solid things at most").into());
        }
        let mut holes = Vec::new();
        for hole in list(map, "holes")? {
            let [x, z, wide, deep] = row(hole, "Each hole is [x, z, how wide from its middle, how deep]")?[..] else { return Err("Each hole is [x, z, how wide from its middle, how deep]".into()) };
            let rim = land.as_ref().map_or(0.0, |land| f64::from(land.at(x as f32, z as f32)));
            holes.push(Hole { x, z, wide, rim, deep });
        }
        let mut winds = Vec::new();
        for wind in list(map, "winds")? {
            let wind = wind.try_cast::<Map>().ok_or("Each wind is #{ x, y, z, w, h, d, push: [right, up, front] }")?;
            let (at, size) = (point(&wind, ["x", "y", "z"])?, point(&wind, ["w", "h", "d"])?);
            let push = row(wind.get("push").cloned().unwrap_or_default(), "push is [right, up, front]")?;
            winds.push(Wind { low: plus(at, size, -0.5), high: plus(at, size, 0.5), push: <P>::try_from(push).map_err(|_| "push is [right, up, front]")? });
        }
        let water = map.get("water").map(|v| Made::Ok((num(v)?.into(), one(map, "skip", f64::MAX)?))).transpose()?;
        Ok(Course { version, land, pull: one(map, "pull", 20.0)?, grounds, things, movers, holes, winds, water })
    }

    fn course(&self, name: &str) -> Made<Rc<Course>> {
        self.courses.borrow().get(name).cloned().ok_or_else(|| format!("There is no course named {name}. Make it with if new_course(\"{name}\", 1) {{ course(\"{name}\", 1, #{{ ... }}); }}").into())
    }
}

fn roll_all(world: &World, balls: Array, name: &str, time: Dynamic, seconds: Dynamic, bump: bool, moved: &Map) -> Made<Array> {
    let course = world.course(name)?;
    if balls.len() > MOST_BALLS {
        return Err(format!("{MOST_BALLS} balls can roll at most").into());
    }
    let mut maps = balls.into_iter().map(|ball| ball.try_cast::<Map>().ok_or_else(|| "Each ball is #{ x, y, z, vx, vy, vz, size }".into())).collect::<Made<Vec<Map>>>()?;
    let mut all = maps.iter().map(read_ball).collect::<Made<Vec<Ball>>>()?;
    let [time, seconds] = precise([time, seconds])?;
    course.roll(&mut all, time, seconds, bump, &course.read_movers(moved)?);
    for (map, ball) in maps.iter_mut().zip(&all) {
        write_ball(ball, map);
    }
    Ok(maps.into_iter().map(Dynamic::from_map).collect())
}

/// (The time goes on for long, so it isn't rounded as places are)
fn precise<const N: usize>(values: [Dynamic; N]) -> Made<[f64; N]> {
    let mut out = [0.0; N];
    for (to, from) in out.iter_mut().zip(&values) {
        *to = from.as_float().or_else(|_| num(from).map(f64::from))?;
    }
    Ok(out)
}

pub fn register(engine: &mut Engine, world: &Rc<World>) {
    type D = Dynamic;
    let w1 = world.clone();
    engine.register_fn("new_course", move |name: &str, version: INT| w1.courses.borrow().get(name).is_none_or(|course| course.version != version) || w1.is_outdated("course", name));
    let w1 = world.clone();
    engine.register_fn("course", move |name: &str, version: INT, map: Map| -> Made<()> {
        let course = w1.shape_course(version, &map)?;
        let mut courses = w1.courses.borrow_mut();
        if courses.len() >= MOST_COURSES && !courses.contains_key(name) {
            courses.clear();
        }
        w1.is_made("course", name);
        courses.insert(name.to_string(), Rc::new(course));
        Ok(())
    });
    let w1 = world.clone();
    engine.register_fn("roll", move |balls: Array, name: &str, time: D, seconds: D| roll_all(&w1, balls, name, time, seconds, false, &Map::new()));
    let w1 = world.clone();
    engine.register_fn("roll", move |balls: Array, name: &str, time: D, seconds: D, bump: bool| roll_all(&w1, balls, name, time, seconds, bump, &Map::new()));
    let w1 = world.clone();
    engine.register_fn("roll", move |balls: Array, name: &str, time: D, seconds: D, bump: bool, moved: Map| roll_all(&w1, balls, name, time, seconds, bump, &moved));
    let look_ahead = |w1: &World, ball: Map, name: &str, time: D, seconds: D, every: D, moved: &Map| -> Made<Map> {
        let course = w1.course(name)?;
        let movers = course.read_movers(moved)?;
        let [time, seconds, every] = precise([time, seconds, every])?;
        let (every, mut map) = (every.max(0.01), ball);
        let mut all = [read_ball(&map)?];
        let mut points = Array::new();
        let (mut gone, mut hit) = (0.0, 0.0f64);
        let place = |ball: &Ball| D::from(ball.at.map(D::from_float).to_vec());
        while gone < seconds.min(60.0) {
            gone += every;
            course.roll(&mut all, time + gone, every, false, &movers);
            hit = hit.max(all[0].hit);
            points.push(place(&all[0]));
            if all[0].rest || all[0].hole >= 0 {
                break;
            }
        }
        write_ball(&all[0], &mut map);
        map.insert("points".into(), points.into());
        map.insert("took".into(), D::from_float(gone));
        map.insert("hit".into(), D::from_float(hit));
        Ok(map)
    };
    let w1 = world.clone();
    engine.register_fn("roll_ahead", move |ball: Map, name: &str, time: D, seconds: D, every: D| look_ahead(&w1, ball, name, time, seconds, every, &Map::new()));
    let w1 = world.clone();
    engine.register_fn("roll_ahead", move |ball: Map, name: &str, time: D, seconds: D, every: D, moved: Map| look_ahead(&w1, ball, name, time, seconds, every, &moved));
    let whereabouts = |w1: &World, name: &str, time: D, moved: &Map| -> Made<Array> {
        let (course, [time]) = (w1.course(name)?, precise([time])?);
        let movers = course.read_movers(moved)?;
        let moved = Moved { parts: &movers, ..Moved::NONE };
        Ok(course
            .things
            .iter()
            .enumerate()
            .filter(|(_, thing)| thing.moves)
            .map(|(i, thing)| {
                let (at, angles) = thing.place(time, moved.of(thing));
                let mut map: Map = [("x", at[0]), ("y", at[1]), ("z", at[2]), ("turn", angles[0].to_degrees()), ("tilt", angles[1].to_degrees()), ("roll", angles[2].to_degrees())].into_iter().map(|(name, v)| (name.into(), D::from_float(v))).collect();
                map.insert("thing".into(), D::from_int(i as INT));
                D::from_map(map)
            })
            .collect())
    };
    let w1 = world.clone();
    engine.register_fn("course_now", move |name: &str, time: D| whereabouts(&w1, name, time, &Map::new()));
    let w1 = world.clone();
    engine.register_fn("course_now", move |name: &str, time: D, moved: Map| whereabouts(&w1, name, time, &moved));
}
