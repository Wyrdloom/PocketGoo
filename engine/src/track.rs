//! Tracks through a 3D scene, such as a coaster, a road, or the way a bird flies: a smooth line through some points, each
//! with the way that's up there, so a loop or a twist is as good as a bend. A script names one, asks for any place along
//! it, and draws it as rails or a slide.

use crate::{
    scene::{Form, Look, Point, Solid, cross, dot, sub, unit},
    script::{Made, World, num, nums},
    wear::angles_of,
};
use rhai::{Dynamic, Engine, Map};
use std::rc::Rc;

/// The most tracks a game keeps. The rest are made again when they're needed.
const MOST_TRACKS: usize = 60;
const MOST_POINTS: usize = 2000;

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Track {
    at: Vec<Point>,
    ahead: Vec<Point>,
    up: Vec<Point>,
    /// How far along each point is.
    far: Vec<f32>,
}

/// A place on a track.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Place {
    pub at: Point,
    pub ahead: Point,
    pub up: Point,
}

fn plus(a: Point, b: Point, by: f32) -> Point {
    std::array::from_fn(|i| a[i] + b[i] * by)
}
fn long(a: Point) -> f32 {
    dot(a, a).sqrt()
}

impl Place {
    pub fn right(&self) -> Point {
        unit(cross(self.ahead, self.up))
    }
    /// The angles of what stands on the track and looks along it, if it looks towards the player when it isn't turned.
    pub fn angles(&self) -> Point {
        angles([self.right().map(|v| -v), self.up, self.ahead])
    }
}

/// The three angles of a solid whose own right, top, and front point these ways.
fn angles([x, y, z]: [Point; 3]) -> Point {
    angles_of(&std::array::from_fn(|i| [x[i], y[i], z[i]]))
}

impl Track {
    /// Through some points, each with the way that's about up there. Points in the same place as the one before are left out.
    pub fn new(points: &[(Point, Point)]) -> Option<Self> {
        let mut track = Self::default();
        let mut ups = Vec::new();
        for &(at, up) in points {
            let step = track.at.last().map_or(0.0, |last| long(sub(at, *last)));
            if !track.at.is_empty() && step < 1e-4 {
                continue;
            }
            track.far.push(track.far.last().copied().unwrap_or(0.0) + step);
            track.at.push(at);
            ups.push(up);
        }
        let n = track.at.len();
        if n < 2 {
            return None;
        }
        for (i, wanted) in ups.into_iter().enumerate() {
            let (before, after) = (track.at[i.saturating_sub(1)], track.at[(i + 1).min(n - 1)]);
            let mut ahead = sub(after, before);
            if i > 0 && i + 1 < n {
                // (The nearer point counts for more, so points that aren't evenly spread still give a smooth way)
                let (a, b) = (sub(track.at[i], before), sub(after, track.at[i]));
                let (la, lb) = (long(a), long(b));
                ahead = std::array::from_fn(|k| a[k] / la * lb + b[k] / lb * la);
            }
            let ahead = if long(ahead) < 1e-6 { sub(track.at[i], before) } else { ahead };
            let ahead = unit(ahead);
            let mut side = cross(ahead, wanted);
            if long(side) < 1e-3 {
                // (Straight up or down, so it keeps the side it had)
                side = track.up.last().map_or([1.0, 0.0, 0.0], |up| cross(ahead, *up));
            }
            let side = if long(side) < 1e-3 { [1.0, 0.0, 0.0] } else { unit(side) };
            track.ahead.push(ahead);
            track.up.push(cross(side, ahead));
        }
        Some(track)
    }

    pub fn long(&self) -> f32 {
        self.far.last().copied().unwrap_or(0.0)
    }

    /// Smoothly between the points, and its ends past them.
    pub fn place(&self, far: f32) -> Place {
        let far = far.clamp(0.0, self.long());
        let i = self.far.partition_point(|f| *f <= far).clamp(1, self.at.len() - 1) - 1;
        let step = self.far[i + 1] - self.far[i];
        let t = ((far - self.far[i]) / step).clamp(0.0, 1.0);
        let (t2, t3) = (t * t, t * t * t);
        let (a, b) = (2.0 * t3 - 3.0 * t2 + 1.0, t3 - 2.0 * t2 + t);
        let (c, d) = (3.0 * t2 - 2.0 * t3, t3 - t2);
        let at = std::array::from_fn(|k| a * self.at[i][k] + b * step * self.ahead[i][k] + c * self.at[i + 1][k] + d * step * self.ahead[i + 1][k]);
        let blend = |list: &[Point]| -> Point { std::array::from_fn(|k| list[i][k] * (1.0 - t) + list[i + 1][k] * t) };
        let ahead = unit(blend(&self.ahead));
        let side = unit(cross(ahead, blend(&self.up)));
        Place { at, ahead, up: cross(side, ahead) }
    }

    /// How near the track comes to a point, between two places along it.
    pub fn close(&self, point: Point, from: f32, to: f32) -> f32 {
        let mut best = f32::MAX;
        for i in 0..self.at.len() - 1 {
            if self.far[i + 1] < from || self.far[i] > to {
                continue;
            }
            let (a, b) = (self.at[i], self.at[i + 1]);
            let way = sub(b, a);
            let t = (dot(sub(point, a), way) / dot(way, way)).clamp(0.0, 1.0);
            best = best.min(long(sub(point, plus(a, way, t))));
        }
        best
    }

    /// Cut into pieces as long as they can be while they look smooth, as places along it. `straight` is how much two of
    /// them have to point the same way (1 is just the same).
    /// It's cut at its points, and at `fine` places from each to the next.
    fn cuts(&self, from: f32, to: f32, straight: f32, fine: usize) -> Vec<f32> {
        let (from, to) = (from.max(0.0), to.min(self.long()));
        let mut cuts = vec![from];
        let mut last = self.place(from);
        let part = |i: usize| self.far[i / fine] + (self.far[(i / fine + 1).min(self.far.len() - 1)] - self.far[i / fine]) * (i % fine) as f32 / fine as f32;
        for i in 0..self.far.len() * fine {
            let far = part(i);
            if far <= from + 0.01 || far >= to - 0.01 {
                continue;
            }
            let here = self.place(far);
            let next = if i + 1 < self.far.len() * fine { part(i + 1).min(to) } else { to };
            let then = self.place(next);
            let bends = dot(last.ahead, then.ahead) < straight || dot(last.up, then.up) < straight;
            if bends || next - cuts[cuts.len() - 1] > 2.4 {
                cuts.push(far);
                last = here;
            }
        }
        cuts.push(to);
        cuts
    }
}

/// How a track is drawn.
struct Drawn {
    wide: f32,
    rail: f32,
    color: [f32; 4],
    floor: Option<[f32; 4]>,
    look: Look,
    walls: f32,
    ties: f32,
    tie: [f32; 4],
    legs: f32,
    leg: [f32; 4],
    ground: f32,
}

impl Track {
    fn draw(&self, how: &Drawn, from: f32, to: f32) -> Vec<Solid> {
        let mut all = Vec::new();
        let plain = Solid { form: Form::Block, at: [0.0; 3], size: [1.0; 3], round: 0.0, top: 1.0, turn: 0.0, tilt: 0.0, roll: 0.0, color: how.color, lean: [0.0; 2], face: None, look: Look::Plain, flow: 0.0, sway: [0.0; 2] };
        let turned = |solid: Solid, [turn, tilt, roll]: Point| Solid { turn, tilt, roll, ..solid };
        // (One with walls is seen from inside, so it's cut finer, and the ends of its pieces are round so none show as corners)
        let (straight, soft, more, fine) = if how.walls > 0.0 { (0.9988, 0.03, 0.07, 4) } else { (0.985, 0.0, 0.05, 1) };
        let cuts = self.cuts(from, to, straight, fine);
        for pair in cuts.windows(2) {
            let (a, b) = (self.place(pair[0]), self.place(pair[1]));
            let up = unit(plus(a.up, b.up, 1.0));
            // (Each rail goes from its own place at one end to that at the other, so it never breaks on the outside of a bend)
            let bar = |side: f32, high: f32| {
                let ends = [a, b].map(|p| plus(plus(p.at, p.right(), side), p.up, high));
                let way = sub(ends[1], ends[0]);
                let ahead = unit(way);
                let right = unit(cross(ahead, up));
                (std::array::from_fn(|i| (ends[0][i] + ends[1][i]) / 2.0), long(way), ahead, right, cross(right, ahead))
            };
            if let Some(color) = how.floor {
                let (at, far, ahead, right, up) = bar(0.0, -0.05);
                all.push(turned(Solid { at, size: [how.wide * 0.86, 0.09, far + more], round: soft, color, look: how.look, ..plain }, angles([right, up, ahead.map(|v| -v)])));
            }
            for side in [-1.0, 1.0] {
                if how.rail > 0.0 {
                    let (at, far, ahead, right, up) = bar(side * how.wide / 2.0, how.walls);
                    all.push(turned(Solid { form: Form::Can, at, size: [how.rail, far + how.rail * 0.3, how.rail], ..plain }, angles([right, ahead, up])));
                }
                if how.walls > 0.0 && let Some(color) = how.floor {
                    let (at, far, ahead, right, up) = bar(side * how.wide * 0.47, how.walls * 0.45);
                    let (lean, straight) = (0.34 * side, 0.94);
                    let top = std::array::from_fn(|i| up[i] * straight + right[i] * lean);
                    let out = std::array::from_fn(|i| right[i] * straight - up[i] * lean);
                    all.push(turned(Solid { at, size: [0.07, how.walls * 1.15, far + more], round: soft, color, look: how.look, ..plain }, angles([out, top, ahead.map(|v| -v)])));
                }
            }
        }
        let every = |step: f32| (0..if step > 0.0 { ((to - from) / step) as usize } else { 0 }).map(move |i| self.place(from + (i as f32 + 0.5) * step));
        for p in every(how.ties) {
            let at = plus(p.at, p.up, -0.05);
            all.push(turned(Solid { at, size: [how.wide + how.rail, 0.07, 0.13], color: how.tie, ..plain }, angles([p.right(), p.up, p.ahead.map(|v| -v)])));
        }
        for p in every(how.legs) {
            let top = p.at[1] - 0.1;
            // (Only where the track is the right way up, and where a leg wouldn't stand in the way further down)
            let clear = self.at.iter().all(|other| other[1] > top - 0.35 || (other[0] - p.at[0]).hypot(other[2] - p.at[2]) > how.wide * 0.5 + 0.55);
            if p.up[1] > 0.35 && top - how.ground > 0.15 && clear {
                let high = top - how.ground;
                all.push(Solid { form: Form::Can, at: [p.at[0], how.ground + high / 2.0, p.at[2]], size: [0.17, high, 0.17], top: 0.75, color: how.leg, ..plain });
                all.push(Solid { form: Form::Can, at: [p.at[0], how.ground + 0.05, p.at[2]], size: [0.46, 0.1, 0.46], top: 0.7, color: how.leg, ..plain });
            }
        }
        all
    }
}

impl World {
    fn track(&self, name: &str) -> Made<bool> {
        if self.laying.borrow().is_some() {
            return Err("End the track before with end_track() first".into());
        }
        if self.tracks.borrow().contains_key(name) {
            return Ok(false);
        }
        *self.laying.borrow_mut() = Some((name.to_string(), Vec::new()));
        Ok(true)
    }

    fn track_point(&self, at: Point, up: Point) -> Made<()> {
        match &mut *self.laying.borrow_mut() {
            Some((_, points)) if points.len() < MOST_POINTS => points.push((at, up)),
            Some(_) => return Err(format!("A track has {MOST_POINTS} points at most").into()),
            None => return Err("Begin a track with track(\"name\") first".into()),
        }
        Ok(())
    }

    fn end_track(&self) -> Made<()> {
        let (name, points) = self.laying.take().ok_or("There's no track to end. Begin one with track(\"name\")")?;
        let track = Track::new(&points).ok_or_else(|| format!("The track {name} needs two points at least"))?;
        let mut tracks = self.tracks.borrow_mut();
        if tracks.len() >= MOST_TRACKS {
            tracks.clear();
        }
        tracks.insert(name, track);
        Ok(())
    }

    fn on_track<T>(&self, name: &str, with: impl FnOnce(&Track) -> T) -> Made<T> {
        self.tracks.borrow().get(name).map(with).ok_or_else(|| format!("There is no track named {name}. Make it with track(\"{name}\") first").into())
    }

    fn solid_track(&self, name: &str, map: &Map) -> Made<()> {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let color = |name: &str, or: &str| self.color(&map.get(name).map_or_else(|| or.to_string(), Dynamic::to_string));
        let main = map.get("color").map_or_else(|| "#cccccc".to_string(), Dynamic::to_string);
        let how = Drawn {
            wide: one("wide", 0.5)?.max(0.02),
            rail: one("rail", 0.09)?.max(0.0),
            color: color("color", "#cccccc")?,
            floor: map.get("floor").map(|v| self.color(&v.to_string())).transpose()?,
            look: self.look_named(map)?,
            walls: one("walls", 0.0)?.max(0.0),
            ties: if one("ties", 0.0)? > 0.0 { one("ties", 0.0)?.max(0.1) } else { 0.0 },
            tie: color("tie", &main)?,
            legs: if one("legs", 0.0)? > 0.0 { one("legs", 0.0)?.max(0.3) } else { 0.0 },
            leg: color("leg", &main)?,
            ground: one("ground", 0.0)?,
        };
        let (from, to) = (one("from", 0.0)?, one("to", f32::MAX)?);
        let made = self.on_track(name, |track| track.draw(&how, from.max(0.0), to.min(track.long())))?;
        self.add_solids(made)
    }
}

pub fn register(engine: &mut Engine, world: &Rc<World>) {
    type D = Dynamic;
    let w1 = world.clone();
    engine.register_fn("track", move |name: &str| w1.track(name));
    let w1 = world.clone();
    engine.register_fn("track_point", move |x: D, y: D, z: D| w1.track_point(nums([x, y, z])?, [0.0, 1.0, 0.0]));
    let w1 = world.clone();
    engine.register_fn("track_point", move |x: D, y: D, z: D, up_x: D, up_y: D, up_z: D| w1.track_point(nums([x, y, z])?, nums([up_x, up_y, up_z])?));
    let w1 = world.clone();
    engine.register_fn("end_track", move || w1.end_track());
    let w1 = world.clone();
    engine.register_fn("track_long", move |name: &str| w1.on_track(name, |track| D::from_float(track.long().into())));
    let w1 = world.clone();
    engine.register_fn("track_close", move |name: &str, x: D, y: D, z: D, from: D, to: D| {
        let (point, [from, to]) = (nums([x, y, z])?, nums([from, to])?);
        w1.on_track(name, |track| D::from_float(track.close(point, from, to).into()))
    });
    let w1 = world.clone();
    engine.register_fn("track_at", move |name: &str, far: D| {
        let far = num(&far)?;
        w1.on_track(name, |track| {
            let place = track.place(far);
            let [turn, tilt, roll] = place.angles().map(f32::to_degrees);
            let list = |p: Point| D::from(p.iter().map(|v| D::from_float((*v).into())).collect::<rhai::Array>());
            let mut map: Map = [("x", place.at[0]), ("y", place.at[1]), ("z", place.at[2]), ("turn", turn), ("tilt", tilt), ("roll", roll)].into_iter().map(|(name, v)| (name.into(), D::from_float(v.into()))).collect();
            for (name, way) in [("ahead", place.ahead), ("up", place.up), ("right", place.right())] {
                map.insert(name.into(), list(way));
            }
            map
        })
    });
    let w1 = world.clone();
    engine.register_fn("solid_track", move |name: &str, map: Map| w1.solid_track(name, &map));
}
