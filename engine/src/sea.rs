//! Under water: light that ripples down through the waves, a scene that's gray until color comes back to it, and schools of
//! fish. Schools are only for show: they're never part of a game's state, and swim on from wherever they are.

use crate::{
    scene::{Form, Look, Point, Solid},
    script::{Made, World, num},
};
use rhai::{Array, Dynamic, Engine, Map};
use std::rc::Rc;

/// How many squares across the map of color is.
pub const TINTS: usize = 64;
/// The most fish in one school, and in all of them together.
const MOST_FISH: usize = 60;
const MOST_IN_ALL: usize = 260;
/// The patterns a fish can have, which tell two kinds apart by more than their color.
const PATTERNS: [&str; 5] = ["plain", "stripes", "spots", "half", "line"];

/// The water a scene is under.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Sea {
    pub color: [f32; 4],
    /// How high its top is, and how much of the light is lost for each unit below that.
    pub top: f32,
    pub deep: f32,
    /// How strong the net of light and the beams are, and how much drifts in it.
    pub light: f32,
    pub specks: f32,
    /// The only water there is, when it's a tank or a pool in a dry place: its middle, X and Z, and how wide and deep it is.
    pub tank: Option<[f32; 4]>,
}

/// Where a scene has its colors. The rest of it is gray.
#[derive(Clone, Debug, PartialEq)]
pub struct Tints {
    pub gray: [f32; 4],
    /// The left and far edges of the square it covers, and how wide that is.
    pub place: [f32; 3],
    /// Rows of how much color there is, with half as the edge of it.
    pub cells: Vec<u8>,
}

struct Fish {
    at: Point,
    speed: Point,
    /// Its own place in the school, from -1 to 1 each way, and how far its tail has swung.
    own: Point,
    swing: f32,
    turn: f32,
}

pub struct School {
    fish: Vec<Fish>,
    middle: Point,
    time: f32,
    /// When it was last drawn, so one that was away a long time starts where it's wanted.
    drawn: f32,
}

/// A color as one number, for where there's room for no more.
pub fn one_number(color: [f32; 4]) -> f32 {
    let part = |v: f32| (v.clamp(0.0, 1.0) * 255.0).round();
    part(color[0]) * 65536.0 + part(color[1]) * 256.0 + part(color[2])
}

/// Which pattern a map asks for.
pub fn pattern(map: &Map) -> Made<f32> {
    let Some(name) = map.get("pattern").map(Dynamic::to_string) else { return Ok(0.0) };
    PATTERNS.iter().position(|p| *p == name).map(|i| i as f32).ok_or_else(|| format!("Fish have no pattern named {name}. There's {}", PATTERNS.join(", ")).into())
}

fn list(value: Dynamic, wrong: &'static str) -> Made<Vec<[f32; 3]>> {
    let wrong = || Box::<rhai::EvalAltResult>::from(wrong);
    value.into_array().map_err(|_| wrong())?.into_iter().map(|spot| {
        let spot = spot.into_array().ok().and_then(|s| <[Dynamic; 3]>::try_from(s).ok()).ok_or_else(wrong)?;
        Ok([num(&spot[0])?, num(&spot[1])?, num(&spot[2])?])
    }).collect()
}

/// Lays circles of color on the map, and gives how much of it has color, from 0 to 1.
pub fn tinted(spots: &[[f32; 3]], [left, far, wide]: [f32; 3]) -> (Vec<u8>, f32) {
    let mut cells = vec![0u8; TINTS * TINTS];
    let step = wide / TINTS as f32;
    for &[x, z, reach] in spots.iter().filter(|s| s[2] > 0.0) {
        let range = |middle: f32, from: f32| {
            let at = |v: f32| ((v - from) / step).clamp(0.0, TINTS as f32) as usize;
            at(middle - reach * 2.0)..at(middle + reach * 2.0 + step)
        };
        for row in range(z, far) {
            for col in range(x, left) {
                let away = (left + (col as f32 + 0.5) * step - x).hypot(far + (row as f32 + 0.5) * step - z);
                let much = ((1.0 - away / (reach * 2.0)) * 255.0) as u8;
                let cell = &mut cells[row * TINTS + col];
                *cell = (*cell).max(much);
            }
        }
    }
    let part = cells.iter().filter(|c| **c >= 128).count() as f32 / cells.len() as f32;
    (cells, part)
}

struct Swim {
    middle: Point,
    wide: f32,
    high: f32,
    pace: f32,
    /// Who they keep away from: x, z, and how far.
    shy: Vec<[f32; 3]>,
}

impl School {
    fn new(count: usize, seed: f32, how: &Swim) -> Self {
        let luck = |i: usize, n: f32| ((i as f32 * 12.99 + n * 78.23 + seed * 3.7).sin() * 43758.547).rem_euclid(1.0) * 2.0 - 1.0;
        let fish = (0..count)
            .map(|i| {
                let own = [luck(i, 1.0), luck(i, 2.0), luck(i, 3.0)];
                let at = [how.middle[0] + own[0] * how.wide * 0.6, how.middle[1] + own[1] * how.high * 0.5, how.middle[2] + own[2] * how.wide * 0.6];
                Fish { at, speed: [0.0; 3], own, swing: luck(i, 4.0) * 3.0, turn: luck(i, 5.0) * 3.0 }
            })
            .collect();
        Self { fish, middle: how.middle, time: seed * 1.7, drawn: 0.0 }
    }

    /// Swims on. They follow one another around a loop that never comes out the same twice, each keeping its own place in the
    /// school and a little room around it.
    fn swim(&mut self, seconds: f32, how: &Swim) {
        // (In short steps, so a slow device sees the same smooth turns)
        let steps = (seconds / 0.034).ceil().clamp(1.0, 5.0);
        let dt = (seconds / steps).min(0.05);
        for _ in 0..steps as usize {
            self.time += dt;
            for k in 0..3 {
                self.middle[k] += (how.middle[k] - self.middle[k]) * (dt * 0.7).min(1.0);
            }
            let round = self.time * how.pace / how.wide.max(0.2);
            let places: Vec<Point> = self.fish.iter().map(|f| f.at).collect();
            for (i, f) in self.fish.iter_mut().enumerate() {
                let angle = round + f.own[0] * 0.75;
                let far = how.wide * (0.72 + 0.22 * (self.time * 0.23).sin() + f.own[2] * 0.2);
                let goal = [
                    self.middle[0] + angle.cos() * far,
                    self.middle[1] + (f.own[1] * 0.5 + 0.35 * (round * 0.7 + f.own[0]).sin()) * how.high,
                    self.middle[2] + (angle * 1.0 + 0.5 * (self.time * 0.17).sin()).sin() * far * 0.8,
                ];
                let mut push: Point = std::array::from_fn(|k| (goal[k] - f.at[k]) * 2.2);
                for (j, other) in places.iter().enumerate() {
                    let away: Point = std::array::from_fn(|k| f.at[k] - other[k]);
                    let far = (away[0] * away[0] + away[1] * away[1] + away[2] * away[2]).sqrt();
                    if j != i && far < 0.34 {
                        for k in 0..3 {
                            push[k] += away[k] / far.max(0.02) * (0.34 - far) * 9.0;
                        }
                    }
                }
                let mut hurry = 1.0;
                for &[x, z, reach] in &how.shy {
                    let away = [f.at[0] - x, f.at[2] - z];
                    let far = away[0].hypot(away[1]).max(0.05);
                    if far < reach {
                        push[0] += away[0] / far * (reach - far) * 9.0;
                        push[2] += away[1] / far * (reach - far) * 9.0;
                        hurry = 2.2;
                    }
                }
                let most = how.pace * 1.5 * hurry;
                for k in 0..3 {
                    f.speed[k] += (push[k] - f.speed[k] * 1.6) * dt;
                }
                let fast = f.speed.iter().map(|v| v * v).sum::<f32>().sqrt();
                if fast > most {
                    f.speed = f.speed.map(|v| v * most / fast);
                }
                for k in 0..3 {
                    f.at[k] += f.speed[k] * dt;
                }
                // (It turns as fast as it can, not at once, and beats its tail harder the faster it goes)
                if fast > 0.03 {
                    let off = (f.speed[0].atan2(f.speed[2]) - f.turn + std::f32::consts::PI).rem_euclid(std::f32::consts::TAU) - std::f32::consts::PI;
                    f.turn += off * (dt * 6.0).min(1.0);
                }
                f.swing = (f.swing + dt * (4.0 + fast.min(3.0) * 7.0)).rem_euclid(std::f32::consts::TAU);
            }
        }
    }
}

fn school(world: &World, name: &str, map: &Map) -> Made<()> {
    let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
    let wanted = one("count", 9.0)?.clamp(0.0, MOST_FISH as f32) as usize;
    let size = one("size", 0.3)?;
    let how = Swim {
        middle: [one("x", 0.0)?, one("y", 0.0)?, one("z", 0.0)?],
        wide: one("wide", 1.0)?.max(0.1),
        high: one("high", 0.5)?.max(0.0),
        pace: one("pace", 0.8)?.clamp(0.0, 20.0),
        shy: map.get("shy").map_or(Ok(Vec::new()), |v| list(v.clone(), "shy is a list of [x, z, how far they keep away]"))?,
    };
    let color = world.color(&map.get("color").map_or_else(|| "#ff9a3d".to_string(), Dynamic::to_string))?;
    let mark = one_number(world.color(&map.get("mark").map_or_else(|| "#ffffff".to_string(), Dynamic::to_string))?);
    let (time, calm) = {
        let mut effects = world.effects.borrow_mut();
        effects.alive = true;
        (effects.time, effects.calm)
    };
    let mut schools = world.schools.borrow_mut();
    // (One not drawn for a while has left, and makes room)
    if schools.len() > 40 {
        schools.retain(|_, s| time - s.drawn < 3.0);
    }
    let others: usize = schools.iter().filter(|(other, s)| *other != name && time - s.drawn < 0.5).map(|(_, s)| s.fish.len()).sum();
    let count = wanted.min(MOST_IN_ALL.saturating_sub(others));
    let seed = one("seed", name.bytes().fold(0u32, |sum, b| (sum * 31 + u32::from(b)) % 97) as f32)?;
    let mine = schools.entry(name.to_string()).or_insert_with(|| School { drawn: time, ..School::new(count, seed, &how) });
    if time < mine.drawn || time - mine.drawn > 3.0 {
        *mine = School { drawn: time, ..School::new(count, seed, &how) };
    }
    if mine.fish.len() < count {
        mine.fish.extend(School::new(count, seed, &how).fish.split_off(mine.fish.len()));
    }
    mine.fish.truncate(count);
    if !calm {
        mine.swim(time - mine.drawn, &how);
    }
    mine.drawn = time;
    let camera = world.camera.get();
    let kind = pattern(map)?;
    let shape = [one("w", 0.3)?, one("h", 0.46)?];
    let look = if map.contains_key("look") { world.look_named(map)? } else { Look::Jelly };
    let seen = mine.fish.iter().filter(|f| camera.and_then(|c| c.place(f.at, world.height)).is_none_or(|[x, y, _]| (-0.7..1.7).contains(&x) && y > -0.7 && y < world.height + 0.7));
    world.add_solids(seen.map(|f| {
        let long = size * (1.0 + f.own[1] * 0.14);
        let flat = f.speed[0].hypot(f.speed[2]).max(0.2);
        Solid { form: Form::Fish, at: f.at, size: [long * shape[0], long * shape[1], long], round: 0.0, top: kind, turn: f.turn, tilt: -(f.speed[1] / flat).atan() * 0.7, roll: 0.0, color, lean: [mark, f.swing], face: None, look, flow: 0.0, sway: [0.0; 2] }
    }).collect())
}

pub(crate) fn register(engine: &mut Engine, world: &Rc<World>) {
    let w1 = world.clone();
    engine.register_fn("school", move |name: &str, map: Map| school(&w1, name, &map));
    let w1 = world.clone();
    engine.register_fn("sea", move |map: Map| {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let color = w1.color(&map.get("color").map_or_else(|| "#1f7fb8".to_string(), Dynamic::to_string))?;
        let tank = match map.get("tank") {
            Some(list) => {
                let list = list.read_lock::<Array>().ok_or("A sea's tank is [x, z, wide, deep]")?;
                let [x, z, wide, deep] = list.as_slice() else { return Err("A sea's tank is [x, z, wide, deep]".into()) };
                Some([num(x)?, num(z)?, num(wide)?.max(0.1), num(deep)?.max(0.1)])
            }
            None => None,
        };
        let sea = Sea { tank, color, top: one("top", 4.0)?, deep: one("deep", 0.1)?.max(0.0), light: one("light", 1.0)?.clamp(0.0, 2.0), specks: one("specks", 1.0)?.clamp(0.0, 2.0) };
        w1.air.set(crate::scene::Air { sea: Some(sea), ..w1.air.get() });
        w1.effects.borrow_mut().alive = true;
        Made::Ok(())
    });
    let w1 = world.clone();
    engine.register_fn("color_in", move |spots: Array, map: Map| {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let wide = one("wide", 20.0)?.max(0.1);
        let place = [one("x", 0.0)? - wide / 2.0, one("z", 0.0)? - wide / 2.0, wide];
        let spots = list(spots.into(), "color_in takes a list of [x, z, how far color reaches]")?;
        let (cells, part) = tinted(&spots, place);
        let gray = w1.color(&map.get("gray").map_or_else(|| "#8f9aa6".to_string(), Dynamic::to_string))?;
        *w1.tints.borrow_mut() = Some(Rc::new(Tints { gray, place, cells }));
        Made::Ok(rhai::FLOAT::from(part))
    });
}
