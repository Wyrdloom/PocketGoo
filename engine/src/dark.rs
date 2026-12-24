//! Scenes in the dark, lit by lamps: torches in a cave, lanterns on a path, or windows at night. The light of every lamp goes in
//! one small picture of the ground, made again only when a lamp or a wall changes, so forty lamps cost no more to draw than one.

use crate::script::{Made, World, blocks, num};
use rhai::{Array, Dynamic, Engine, Map};
use std::rc::Rc;

/// How many dots across the picture of the light is.
pub const LIGHTS: usize = 128;
/// How bright the brightest dot of it is, so lamps close together can add up.
pub const BRIGHTEST: f32 = 2.0;
const MOST: usize = 120;

/// The dark of a scene, and the light in it.
#[derive(Clone, Debug, PartialEq)]
pub struct Dark {
    /// What's left of every color where no lamp reaches.
    pub color: [f32; 4],
    /// The left and far edges of what the picture covers, and how wide and deep that is.
    pub place: [f32; 4],
    /// How much stone and rock shine where a lamp lights them, as if they were wet.
    pub wet: f32,
    /// Red, green, and blue for each dot, and one that's always full.
    pub cells: Vec<u8>,
}

/// A lamp: where it is, how far it reaches, and its color.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Lamp {
    pub at: [f32; 2],
    pub reach: f32,
    pub color: [f32; 3],
}

/// What a picture was made from, to tell when it has to be made again.
#[derive(PartialEq)]
pub(crate) struct Asked {
    lamps: Vec<Lamp>,
    walls: Vec<Vec<bool>>,
    rest: [f32; 9],
}

/// Whether light gets from one place to another past walls, which are squares of 1. It goes a little way into a wall, so its
/// side and its edge are lit.
fn reaches(walls: &[Vec<bool>], from: [f32; 2], to: [f32; 2]) -> f32 {
    let far = (to[0] - from[0]).hypot(to[1] - from[1]);
    let solid = |x: f32, z: f32| x >= 0.0 && z >= 0.0 && walls.get(z as usize).and_then(|row| row.get(x as usize)).copied().unwrap_or(false);
    let steps = (far / 0.22).ceil().max(1.0);
    let mut inside = 0.0;
    // (A lamp hangs on a wall, so the first bit of the way doesn't count)
    for n in 1..steps as usize {
        let t = n as f32 / steps;
        if t * far > 0.3 && solid(from[0] + (to[0] - from[0]) * t, from[1] + (to[1] - from[1]) * t) {
            inside += far / steps;
        }
    }
    (1.0 - (inside - 0.35).max(0.0) / 0.7).clamp(0.0, 1.0)
}

/// Paints the light of some lamps over a part of the ground.
pub fn lit(lamps: &[Lamp], walls: &[Vec<bool>], [left, far, wide, deep]: [f32; 4]) -> Vec<u8> {
    let mut light = vec![[0.0f32; 3]; LIGHTS * LIGHTS];
    let step = [wide / LIGHTS as f32, deep / LIGHTS as f32];
    for lamp in lamps.iter().filter(|l| l.reach > 0.0) {
        let range = |middle: f32, from: f32, step: f32| {
            let at = |v: f32| ((v - from) / step).clamp(0.0, LIGHTS as f32) as usize;
            at(middle - lamp.reach)..at(middle + lamp.reach + step)
        };
        for row in range(lamp.at[1], far, step[1]) {
            for col in range(lamp.at[0], left, step[0]) {
                let to = [left + (col as f32 + 0.5) * step[0], far + (row as f32 + 0.5) * step[1]];
                let away = (to[0] - lamp.at[0]).hypot(to[1] - lamp.at[1]) / lamp.reach;
                if away >= 1.0 {
                    continue;
                }
                let much = (1.0 - away) * (1.0 - away) * (1.0 + away) * if walls.is_empty() { 1.0 } else { reaches(walls, lamp.at, to) };
                for (sum, c) in light[row * LIGHTS + col].iter_mut().zip(lamp.color) {
                    *sum += c * much;
                }
            }
        }
    }
    light.iter().flat_map(|c| { let [r, g, b] = c.map(|v| (v / BRIGHTEST * 255.0).clamp(0.0, 255.0) as u8); [r, g, b, 255] }).collect()
}

fn dark(world: &World, map: &Map) -> Made<()> {
    let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
    let wrong = || Box::<rhai::EvalAltResult>::from("Each lamp is [x, z, how far it reaches, \"color\"]");
    let array = |name: &str| map.get(name).map_or(Ok(Array::new()), |v| v.clone().into_array()).map_err(|_| wrong());
    let walls = blocks(array("rows")?);
    let color = world.color(&map.get("color").map_or_else(|| "#2a2850".to_string(), Dynamic::to_string))?;
    let much = one("much", 1.0)?.clamp(0.0, 1.0);
    let color = [0, 1, 2].map(|i| 1.0 + (color[i] - 1.0) * much);
    let (cols, rows) = (walls.iter().map(Vec::len).max().unwrap_or(20) as f32, if walls.is_empty() { 20.0 } else { walls.len() as f32 });
    let (wide, deep) = (one("wide", cols)?.max(1.0), one("deep", rows)?.max(1.0));
    let place = [one("x", cols / 2.0)? - wide / 2.0, one("z", rows / 2.0)? - deep / 2.0, wide, deep];
    let wet = one("wet", 0.0)?.clamp(0.0, 2.0);
    let mut lamps = Vec::new();
    for lamp in array("lamps")?.into_iter().take(MOST) {
        let [x, z, reach, color] = lamp.into_array().ok().and_then(|l| <[Dynamic; 4]>::try_from(l).ok()).ok_or_else(wrong)?;
        let [r, g, b, a] = world.color(&color.to_string())?;
        lamps.push(Lamp { at: [num(&x)?, num(&z)?], reach: num(&reach)?.min(30.0), color: [r * a, g * a, b * a] });
    }
    let asked = Asked { lamps, walls, rest: [color[0], color[1], color[2], place[0], place[1], place[2], place[3], wet, 0.0] };
    let mut kept = world.dark_made.borrow_mut();
    let made = match &*kept {
        Some((before, made)) if *before == asked => made.clone(),
        _ => {
            let made = Rc::new(Dark { color: [color[0], color[1], color[2], 1.0], place, wet, cells: lit(&asked.lamps, &asked.walls, place) });
            *kept = Some((asked, made.clone()));
            made
        }
    };
    *world.dark.borrow_mut() = Some(made);
    Ok(())
}

pub(crate) fn register(engine: &mut Engine, world: &Rc<World>) {
    let w1 = world.clone();
    engine.register_fn("dark", move |map: Map| dark(&w1, &map));
}
