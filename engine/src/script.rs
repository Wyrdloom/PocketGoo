use crate::{
    cards,
    crowd,
    Random,
    data::GameData,
    earth::{self, Earth, Part},
    effects::Effects,
    fans::{self, Fan, Fans},
    goo::{self, Eyes, Face, MARKS, MOODS, Pose},
    kit::boards,
    physics,
    recipe::{self, Recipe},
    sea,
    scene::{Air, Camera, Form, LOOKS, Look, Point, Scene, Solid, UPRIGHT, unit},
    shape::{Align, Item, Kind, SIGNS, Shape, Text, color, cut_to, hex, outer_sides, triangles},
    wear::{self, WEARS},
};
use rhai::{AST, Array, CallFnOptions, Dynamic, Engine, EvalAltResult, FLOAT, INT, ImmutableString, Map, NativeCallContext, Scope};
use serde_json::{Value, json};
use std::{
    cell::{Cell, RefCell},
    collections::{BTreeMap, HashSet, VecDeque},
    rc::Rc,
};

type Failure = Box<EvalAltResult>;
pub type Made<T> = Result<T, Failure>;

/// The most things one drawing may hold.
const MOST_ITEMS: usize = 8000;
/// The most solid things one drawing may hold.
const MOST_SOLIDS: usize = 3000;
/// The most models a game keeps. The rest are made again when they're needed.
const MOST_MODELS: usize = 160;
const MOST_CROWDS: usize = 40;
/// The most things about the moment a game's song is told.
const MOST_MOMENTS: usize = 8;

/// What scripts can read and add to while they run.
#[derive(Default)]
pub struct World {
    pub items: RefCell<Vec<Item>>,
    pub sounds: RefCell<Vec<String>>,
    pub music: RefCell<Option<crate::notes::Music>>,
    /// What the moment is like, for the game's song to follow, and whether the page has been told.
    pub moment: RefCell<BTreeMap<String, f32>>,
    pub moment_told: Cell<bool>,
    /// Somebody is talking, so the song is quieter.
    talking: Cell<bool>,
    pub held: RefCell<HashSet<String>>,
    /// The game is showing how it's played, so its script plays every side.
    pub demo: Cell<bool>,
    /// What a demo never shows, since the player has it open (`demo_hold`).
    pub held_back: RefCell<rhai::Array>,
    /// The buttons and spots under a finger.
    pub pressing: RefCell<Vec<String>>,
    /// The cell or spot a finger aims at.
    pub aimed: RefCell<Option<crate::input::Focus>>,
    /// The fingers on nothing in particular: each one's number, place, and where it came down.
    pub fingers: RefCell<Vec<(u32, (f32, f32), (f32, f32))>>,
    /// Seconds since the start of 1970 where the player is.
    pub clock: Cell<INT>,
    /// The seconds of play that have passed, and when the line somebody is saying began. Neither is part of what's saved.
    pub passed: Cell<f64>,
    /// How much shows past each side of the view, and above and below it.
    pub spare: Cell<[f32; 2]>,
    /// The parts of its view are side by side. See `fold.rs`.
    pub fold: RefCell<Option<crate::fold::Fold>>,
    /// Which of them the finger that carries something is over.
    pub carrier: Cell<usize>,
    /// Runs of what's drawn that go with one part, or with none. See `Fold::items`.
    pub runs: RefCell<Vec<(usize, usize, Option<usize>)>>,
    pub line: Cell<Option<f64>>,
    /// The day it is where the player is, counted from the start of 1970, or 0 to go by `clock`.
    pub today: Cell<INT>,
    pub drag: RefCell<Dynamic>,
    /// The grid's box, then its rows and columns.
    pub grid: Cell<([f32; 4], usize, usize)>,
    pub random: RefCell<Option<Random>>,
    /// What start() was given, for a script whose save is from before it kept a part of it.
    pub puzzle: RefCell<Dynamic>,
    /// The level that was chosen, which only a demo changes.
    pub level: RefCell<Dynamic>,
    pub effects: RefCell<Effects>,
    pub solids: RefCell<Vec<Solid>>,
    /// Things made of several solids, by name, to set down as one.
    models: RefCell<BTreeMap<String, (INT, Vec<Solid>)>>,
    fans: RefCell<BTreeMap<String, Fans>>,
    /// What was made by name before the game was started over, which is made again when it's asked for: its version may be the
    /// same number as before, but for something else.
    outdated: RefCell<HashSet<(&'static str, String)>>,
    /// How many times the game was started over, so that a search begun before then isn't mistaken for a new one.
    pub(crate) round: Cell<INT>,
    /// The model being made, and what was drawn before it.
    making: RefCell<Option<(String, INT, Vec<Solid>)>>,
    /// Ways through the scene, by name, and the one being made.
    pub(crate) tracks: RefCell<BTreeMap<String, crate::track::Track>>,
    pub(crate) laying: RefCell<Option<(String, Vec<(Point, Point)>)>>,
    pub camera: Cell<Option<Camera>>,
    pub air: Cell<Air>,
    /// Where there's color, when the rest of the scene is gray.
    pub(crate) tints: RefCell<Option<Rc<sea::Tints>>>,
    /// The dark the scene is in, and what that was made from.
    pub(crate) dark: RefCell<Option<Rc<crate::dark::Dark>>>,
    pub(crate) dark_made: RefCell<Option<(crate::dark::Asked, Rc<crate::dark::Dark>)>>,
    /// Shadows to measure, by name, and the walls that show one.
    pub(crate) shades: RefCell<BTreeMap<String, Rc<crate::shade::Shade>>>,
    pub(crate) beams: RefCell<Vec<crate::shade::Beam>>,
    /// Hills and beaches to walk on, by name, and the one that's drawn.
    pub(crate) lands: RefCell<BTreeMap<String, Rc<crate::land::Land>>>,
    pub(crate) land: RefCell<Option<Rc<crate::land::Land>>>,
    /// Soft shapes, by name, and those in the scene being drawn.
    pub(crate) shapes: RefCell<BTreeMap<String, Rc<crate::soft::Soft>>>,
    pub(crate) used_shapes: RefCell<Vec<Rc<crate::soft::Soft>>>,
    /// Chess players that are thinking.
    pub(crate) minds: RefCell<crate::kit::chess::Minds>,
    pub(crate) courses: RefCell<BTreeMap<String, Rc<crate::roll::Course>>>,
    /// The way home that `crates_way` is looking for.
    pub(crate) search: RefCell<Option<(crate::crates::Stand, crate::crates::Search)>>,
    /// Schools of fish, by name.
    pub(crate) schools: RefCell<BTreeMap<String, sea::School>>,
    /// The map things walked on last, with the ways it has worked out.
    pub ground: RefCell<crowd::Ground>,
    pub veil: RefCell<crowd::Veil>,
    /// How tall the view is.
    pub height: f32,
    /// How far above the board what's drawn next is.
    pub lift: Cell<f32>,
    /// Cards on their way somewhere, drawn over the rest.
    pub flying: RefCell<Vec<(INT, [f32; 4])>>,
    recipe: Option<Recipe>,
    /// The levels made by hand, which come first.
    by_hand: Array,
    /// The level made last, by its number and seed, since a script can ask for it again and again.
    made: RefCell<Option<((u64, Option<u64>), Dynamic)>>,
    /// The seed of that level, and at which try it was made.
    tried: Cell<Option<(Option<u64>, u64)>>,
    /// A level that's being made ahead: how many turns it had so far, and the level once one was good.
    ahead: RefCell<Option<((u64, Option<u64>), u64, Option<Dynamic>)>>,
    colors: BTreeMap<String, [f32; 4]>,
    pictures: BTreeMap<String, Vec<Drawn>>,
    pub(crate) words: Rc<HashSet<String>>,
    /// The grid's line color, and after how many rows and columns there's a thick one.
    lines: (String, usize, usize),
}

/// A picture's shape, ready to draw.
struct Drawn {
    shape: Shape,
    /// Taken from the script when it draws the picture.
    tint: bool,
}

/// A game's script. It can only draw and change its own state: it has no files, network, or page access, and limits on
/// its steps and memory stop one that never ends.
pub struct Script {
    engine: Engine,
    ast: AST,
    /// What its functions are named, since each frame asks for a dozen that a game may have.
    functions: HashSet<String>,
    pub world: Rc<World>,
    /// Whether it begins one stage after another, with `"fresh"`.
    pub stages: bool,
}

/// The word list of the game opened last, for a puzzle maker that needs it again.
pub(crate) fn last_words() -> String {
    LAST_WORDS.with_borrow(|(text, _)| text.clone())
}

/// Whole numbers and ones with a point are the same to every function here.
pub(crate) fn num(value: &Dynamic) -> Made<f32> {
    if let Ok(v) = value.as_float() {
        return if v.is_finite() { Ok(v as f32) } else { Err("A place or size isn't a number".into()) };
    }
    value.as_int().map(|v| v as f32).map_err(|kind| format!("A number was expected, not {kind}").into())
}

pub(crate) fn nums<const N: usize>(values: [Dynamic; N]) -> Made<[f32; N]> {
    let mut out = [0.0; N];
    for (to, from) in out.iter_mut().zip(&values) {
        *to = num(from)?;
    }
    Ok(out)
}

pub(crate) fn along(points: Array) -> Made<Vec<[f32; 2]>> {
    points
        .into_iter()
        .map(|point| match point.into_array().ok().and_then(|p| <[Dynamic; 2]>::try_from(p).ok()) {
            Some(at) => nums(at),
            None => Err("Each point is [x, y]".into()),
        })
        .collect()
}

/// Places for `count` stops along a path that winds up through a box from its bottom left, three to a row.
fn winding(count: usize, [x, y, w, h]: [f32; 4]) -> Vec<[f32; 2]> {
    let rows = count.div_ceil(3).max(2);
    (0..count)
        .map(|i| {
            let (row, n) = (i / 3, i % 3);
            let across = if row % 2 == 0 { n } else { 2 - n } as f32 / 2.0;
            // (Each row climbs a little on its way, so the path never looks like a grid)
            let climb = n as f32 * 0.13;
            [x + w * across, y + h * (1.0 - (row as f32 + climb) / (rows - 1) as f32).clamp(0.0, 1.0)]
        })
        .collect()
}

impl World {
    fn new(data: &GameData, words: &str) -> Self {
        let colors: BTreeMap<_, _> = data.colors.iter().filter_map(|(name, value)| Some((name.clone(), color(value)?))).collect();
        let named = |name: &str| colors.get(name).copied().or_else(|| color(name)).unwrap_or([0.0, 0.0, 0.0, 1.0]);
        let pictures = data
            .pictures
            .iter()
            .map(|(name, parts)| {
                let mut drawn = Vec::new();
                for part in parts {
                    let sign = SIGNS.iter().position(|name| *name == part.kind);
                    let shape = Shape {
                        outer: sign.unwrap_or(7) as u8,
                        kind: match part.kind.as_str() {
                            _ if sign.is_some() => Kind::Sign,
                            "oval" => Kind::Oval,
                            "triangle" => Kind::Triangle,
                            _ => Kind::Rect,
                        },
                        x: part.x,
                        y: part.y,
                        w: part.w,
                        h: part.h,
                        round: part.round,
                        angle: part.angle.to_radians(),
                        line: part.line,
                        color: named(&part.color),
                        plain: part.plain,
                        ..Shape::default()
                    };
                    let tint = part.color == "tint";
                    if part.kind == "polygon" {
                        for [a, b, c] in triangles(&part.points) {
                            drawn.push(Drawn { tint, shape: Shape { kind: Kind::Corners, x: a[0], y: a[1], w: b[0], h: b[1], third: c, outer: outer_sides(&part.points, [a, b, c]), plain: true, ..shape } });
                        }
                    } else {
                        drawn.push(Drawn { tint, shape });
                    }
                }
                (name.clone(), drawn)
            })
            .collect();
        let words = LAST_WORDS.with_borrow_mut(|(text, set)| {
            if text != words {
                *set = Rc::new(words.lines().map(|w| w.trim().to_lowercase()).filter(|w| !w.is_empty()).collect());
                *text = words.to_string();
            }
            set.clone()
        });
        let lines = data.grid().map(|g| (g.line.clone(), g.thick_rows, g.thick_cols)).unwrap_or_default();
        let by_hand = data.recipe.as_ref().and_then(|r| data.content.get(&r.first)?.as_array()).map(|l| l.iter().map(from_json).collect()).unwrap_or_default();
        Self { colors, pictures, words, lines, by_hand, recipe: data.recipe.clone(), height: data.height, ..Self::default() }
    }

    /// Level `number`, counting from 1: one made by hand while there are any, and then what the script's `make` gives for its
    /// plan. With a seed, it's one of the many levels there could be of that number, and never one made by hand.
    fn level(&self, number: INT, seed: Option<INT>, call: impl FnMut(Map) -> Made<Dynamic>) -> Made<Dynamic> {
        let index = usize::try_from(number - 1).map_err(|_| Failure::from("Levels count from 1"))?;
        if let (Some(level), None) = (self.by_hand.get(index), seed) {
            return Ok(level.clone());
        }
        let made = self.make(number as u64, seed.map(|s| s as u64), call);
        // (Better an old level again than none, for a player. `Player::made_level` says what went wrong)
        if made.is_err() && !self.by_hand.is_empty() { Ok(self.by_hand[index % self.by_hand.len()].clone()) } else { made }
    }

    /// Today as the page gives it for the seed of today's puzzles, such as 20261224.
    pub(crate) fn day(&self) -> u64 {
        let days = if self.today.get() == 0 { self.clock.get().div_euclid(86400) } else { self.today.get() };
        let date = date_of(days);
        let part = |name: &str| date.get(name).and_then(|v| v.as_int().ok()).unwrap_or(0) as u64;
        part("year") * 10_000 + part("month") * 100 + part("day")
    }

    /// Goes to another level for a demo, and gives the puzzle to start it with. Its seed is far above any day's or player's, so
    /// a demo never gives away a puzzle somebody is about to play.
    fn demo_level(&self, data: &GameData, words: &str, level: INT) -> Made<Dynamic> {
        if !self.demo.get() {
            return Err("demo_level is only for a demo".into());
        }
        let level = data.levels.get(level.max(0) as usize % data.levels.len().max(1)).cloned().map_or_else(|| json!({}), Value::Object);
        let seed = self.random.borrow_mut().as_mut().map_or(0, |r| r.below(1 << 30) as u64) | 1 << 46;
        let puzzle = crate::Player::make_puzzle(data, &level, words, seed)?;
        if let Some(b) = crate::Player::board_of(data, &puzzle, &level) {
            self.grid.set(([b.x, b.y, b.w, b.h], b.rows, b.cols));
        }
        self.start_over();
        *self.level.borrow_mut() = from_json(&level);
        *self.puzzle.borrow_mut() = from_json(&puzzle);
        Ok(self.puzzle.borrow().clone())
    }

    /// What the level maker asks of level `number`, unless it's made by hand.
    pub fn level_plan(&self, number: u64) -> Option<serde_json::Map<String, Value>> {
        let by_hand = self.by_hand.len() as u64;
        self.recipe.as_ref().filter(|_| number > by_hand).map(|r| r.plan(number, by_hand, 0))
    }

    /// How many of its levels are made by hand.
    pub fn by_hand(&self) -> u64 {
        self.by_hand.len() as u64
    }

    /// The seed of the level made last, if it had one, and at which try it was made, counted from 0.
    pub fn tried(&self) -> Option<(Option<u64>, u64)> {
        self.tried.get()
    }

    /// Which try a turn at making a level is, and whether it's known to give one, or nothing when every try had its turn. The
    /// one that a recipe knows of comes first, and then all of them, should it not give the level any more.
    fn turn(&self, recipe: &Recipe, (number, seed): (u64, Option<u64>), turn: u64) -> Option<(u64, bool)> {
        let known = recipe.known.first(number.saturating_sub(self.by_hand.len() as u64), seed);
        match (known, turn) {
            (Some(known), 0) => Some((known, true)),
            (known, turn) => Some(turn - u64::from(known.is_some())).filter(|again| *again < u64::from(recipe.tries)).map(|again| (again, false)),
        }
    }

    /// One try at a level, with random numbers that are the same each time. `call` runs the script's `make`, whose plan has
    /// `known` when the try is known to give one: it can leave out checking whether the level can be played.
    fn one_try(&self, recipe: &Recipe, (number, seed): (u64, Option<u64>), (again, known): (u64, bool), call: &mut impl FnMut(Map) -> Made<Dynamic>) -> Made<Option<Dynamic>> {
        let mut plan = recipe.plan(number, if seed.is_none() { self.by_hand.len() as u64 } else { 0 }, seed.unwrap_or(0));
        plan.insert("known".into(), known.into());
        let own = recipe::stream(&[seed.unwrap_or(0), number, u64::from(recipe.seed), again]);
        let game = self.random.replace(Some(own));
        let answer = call(from_json(&Value::Object(plan)).cast::<Map>());
        self.random.replace(game);
        Ok(Some(answer?).filter(|level| !level.is_unit()))
    }

    /// A made level, which goes on from what was tried ahead.
    pub fn make(&self, number: u64, seed: Option<u64>, mut call: impl FnMut(Map) -> Made<Dynamic>) -> Made<Dynamic> {
        let recipe = self.recipe.as_ref().ok_or_else(|| Failure::from("This game's level maker isn't set up"))?;
        let key = (number, seed);
        if let Some((of, level)) = &*self.made.borrow() && *of == key {
            return Ok(level.clone());
        }
        let (mut turns, mut level) = self.ahead.borrow().as_ref().filter(|(of, ..)| *of == key).map_or((0, None), |(_, turns, level)| (*turns, level.clone()));
        while level.is_none() {
            let Some(one) = self.turn(recipe, key, turns) else {
                // (Nobody waits for them all again)
                *self.ahead.borrow_mut() = Some((key, turns, None));
                return Err(format!("make gave no level {number} in {} tries", recipe.tries).into());
            };
            level = self.one_try(recipe, key, one, &mut call)?;
            turns += 1;
        }
        let level = level.unwrap_or_default();
        self.tried.set(self.turn(recipe, key, turns - 1).map(|(again, _)| (seed, again)));
        *self.made.borrow_mut() = Some((key, level.clone()));
        Ok(level)
    }

    /// One more try at a level that's needed soon, so no single frame has to do them all. True once there's nothing left to do.
    fn try_level(&self, number: INT, mut call: impl FnMut(Map) -> Made<Dynamic>) -> Made<bool> {
        let Some(recipe) = self.recipe.as_ref().filter(|_| number > self.by_hand.len() as INT) else { return Ok(true) };
        let key = (number as u64, None);
        if self.made.borrow().as_ref().is_some_and(|(of, _)| *of == key) {
            return Ok(true);
        }
        let turns = match &*self.ahead.borrow() {
            Some((of, _, Some(_))) if *of == key => return Ok(true),
            Some((of, turns, None)) if *of == key => *turns,
            _ => 0,
        };
        let Some(one) = self.turn(recipe, key, turns) else { return Ok(true) };
        let level = self.one_try(recipe, key, one, &mut call)?;
        let done = level.is_some();
        *self.ahead.borrow_mut() = Some((key, turns + 1, level));
        Ok(done)
    }

    pub fn color(&self, name: &str) -> Made<[f32; 4]> {
        self.colors.get(name).copied().or_else(|| color(name)).ok_or_else(|| format!("{name} isn't one of the game's colors, or a color such as #ff8800").into())
    }

    pub fn add(&self, mut item: Item) -> Made<()> {
        if let Item::Shape(shape) = &mut item {
            if !shape.plain && !shape.sunk {
                shape.lift = shape.lift.max(self.lift.get());
            }
        }
        // (One with no size yet, as when it begins to grow, would be drawn as a black square)
        if matches!(&item, Item::Shape(shape) if shape.kind != Kind::Corners && (shape.w.abs() < 0.0001 || shape.h.abs() < 0.0001)) {
            return Ok(());
        }
        let mut items = self.items.borrow_mut();
        if items.len() >= MOST_ITEMS {
            return Err(format!("A game can draw {MOST_ITEMS} things at most").into());
        }
        items.push(item);
        Ok(())
    }

    pub fn shape(&self, kind: Kind, plain: bool, place: [f32; 5], line: f32, fill: &str) -> Made<()> {
        let [x, y, w, h, round] = place;
        self.add(Item::Shape(Shape { kind, x, y, w, h, round, line, plain, color: self.color(fill)?, ..Shape::default() }))
    }

    /// A line with round ends.
    pub(crate) fn flat_line(&self, [x1, y1]: [f32; 2], [x2, y2]: [f32; 2], wide: f32, fill: &str) -> Made<()> {
        let (dx, dy) = (x2 - x1, y2 - y1);
        let w = dx.hypot(dy) + wide;
        self.add(Item::Shape(Shape {
            x: f32::midpoint(x1, x2) - w / 2.0,
            y: f32::midpoint(y1, y2) - wide / 2.0,
            w,
            h: wide,
            round: wide / 2.0,
            angle: dy.atan2(dx),
            color: self.color(fill)?,
            plain: true,
            ..Shape::default()
        }))
    }

    /// One of `SIGNS`, filling a box.
    pub fn sign(&self, name: &str, plain: bool, [x, y, w, h, degrees]: [f32; 5], fill: &str) -> Made<()> {
        let which = SIGNS.iter().position(|sign| *sign == name).ok_or_else(|| Failure::from(format!("There is no sign named {name}. There's {}", SIGNS.join(", "))))?;
        self.add(Item::Shape(Shape { kind: Kind::Sign, x, y, w, h, outer: which as u8, angle: degrees.to_radians(), plain, color: self.color(fill)?, ..Shape::default() }))
    }

    /// A round, wet tube through some points, which turns smoothly at square corners, `bend` before and after each where there's
    /// room. Its color can change along the way.
    fn tube(&self, points: &[[f32; 2]], wide: f32, [from, to]: [[f32; 4]; 2], bend: f32) -> Made<()> {
        let mut at: Vec<[f32; 2]> = Vec::new();
        for p in points {
            if at.last().is_none_or(|q| (q[0] - p[0]).hypot(q[1] - p[1]) > 0.0001) {
                at.push(*p);
            }
        }
        if at.len() < 2 || wide <= 0.0 {
            return Ok(());
        }
        let far = |a: [f32; 2], b: [f32; 2]| (b[0] - a[0]).hypot(b[1] - a[1]);
        let way = |a: [f32; 2], b: [f32; 2]| [(b[0] - a[0]) / far(a, b), (b[1] - a[1]) / far(a, b)];
        let last = at.len() - 1;
        let color = |i: usize| std::array::from_fn(|n| from[n] + (to[n] - from[n]) * i as f32 / last as f32);
        // How far before and after each corner its turn begins and ends, or none for one that isn't square.
        let turns: Vec<Option<f32>> = (0..=last)
            .map(|i| {
                if i == 0 || i == last {
                    return None;
                }
                let (a, b) = (way(at[i - 1], at[i]), way(at[i], at[i + 1]));
                let across = a[0] * b[0] + a[1] * b[1];
                if across > 0.9999 {
                    return Some(0.0);
                }
                // (Two corners share what's between them)
                let room = (far(at[i - 1], at[i]) / if i == 1 { 1.0 } else { 2.0 }).min(far(at[i], at[i + 1]) / if i + 1 == last { 1.0 } else { 2.0 });
                (across.abs() < 0.001 && room >= wide * 0.5).then(|| room.min(bend.max(wide * 0.5)))
            })
            .collect();
        let mut pieces = Vec::new();
        for i in 0..last {
            let d = way(at[i], at[i + 1]);
            // (Each piece ends exactly where the next begins, since a see-through one would show twice where they overlap)
            let end = |turn: Option<f32>| turn.map_or((-wide / 2.0, true), |far| (far - 0.00002, false));
            let ((start, round), (stop, round2)) = (end(turns[i]), end(turns[i + 1]));
            let long = far(at[i], at[i + 1]) - start - stop;
            // (Two turns that meet have nothing between them)
            if long > 0.0005 {
                let middle = [0, 1].map(|n| at[i][n] + d[n] * (start + long / 2.0));
                pieces.push(Shape { kind: Kind::Tube, x: middle[0] - long / 2.0, y: middle[1] - wide / 2.0, w: long, h: wide, angle: d[1].atan2(d[0]), outer: u8::from(round) | u8::from(round2) << 1, color: color(i), ..Shape::default() });
            }
            if let Some(turn) = turns[i + 1].filter(|t| *t > 0.0) {
                let next = way(at[i + 1], at[i + 2]);
                let side = turn + wide / 2.0;
                let (a, b) = ([-next[0], -next[1]], d);
                // (Whichever is a quarter turn before the other is the box's own way across)
                let first = if a[0] * b[1] - a[1] * b[0] > 0.0 { a } else { b };
                let middle = [0, 1].map(|n| at[i + 1][n] + (next[n] - d[n]) * turn + (a[n] + b[n]) * side / 2.0);
                pieces.push(Shape { kind: Kind::Bend, x: middle[0] - side / 2.0, y: middle[1] - side / 2.0, w: side, h: side, round: wide, angle: first[1].atan2(first[0]), color: color(i + 1), ..Shape::default() });
            }
        }
        let lift = self.lift.get().max((wide * 0.085).min(0.01));
        if from[3] > 0.95 {
            for piece in &pieces {
                self.add(Item::Shape(Shape { y: piece.y + lift * 1.15, soft: lift * 1.9 + 0.003, plain: true, color: [0.09, 0.05, 0.16, 0.38], ..*piece }))?;
            }
        }
        pieces.into_iter().try_for_each(|piece| self.add(Item::Shape(piece)))
    }

    pub fn text(&self, text: &str, at: [f32; 3], align: Align, limit: [f32; 2], fill: &str) -> Made<()> {
        self.turned_text(text, at, align, limit, fill, 0.0)
    }

    /// The same, turned around its place.
    fn turned_text(&self, text: &str, at: [f32; 3], align: Align, limit: [f32; 2], fill: &str, degrees: f32) -> Made<()> {
        let [x, y, size] = at;
        let color = self.color(fill)?;
        self.add(Item::Text(Text { text: text.to_string(), x, y, size, align, color, max_w: limit[0], max_h: limit[1], angle: degrees.to_radians() }))
    }

    /// The part of a picture inside a box, for one that's bigger than its place, such as a map somebody zooms. Only what is made of
    /// corners is cut: other shapes show while their middle is inside.
    fn picture_within(&self, name: &str, place: [f32; 4], tint: &str, [x, y, w, h]: [f32; 4]) -> Made<()> {
        let from = self.items.borrow().len();
        self.picture(name, place, tint, 0.0)?;
        let box_of = [x, y, x + w, y + h];
        let all = self.items.borrow_mut().split_off(from);
        for item in all {
            let Item::Shape(shape) = item else { continue };
            if shape.kind == Kind::Corners {
                for part in cut_to(&shape, box_of) { self.add(Item::Shape(part))?; }
            } else {
                let middle = [shape.x + shape.w / 2.0, shape.y + shape.h / 2.0];
                if middle[0] >= x && middle[0] <= box_of[2] && middle[1] >= y && middle[1] <= box_of[3] { self.add(Item::Shape(shape))?; }
            }
        }
        Ok(())
    }

    pub fn picture(&self, name: &str, place: [f32; 4], tint: &str, degrees: f32) -> Made<()> {
        let parts = self.pictures.get(name).ok_or_else(|| Failure::from(format!("There is no picture named {name}")))?;
        let tint = self.color(tint)?;
        let [x, y, w, h] = place;
        let turn = degrees.to_radians();
        let (sin, cos) = turn.sin_cos();
        // A point of the picture's box, turned about its middle.
        let spin = |px: f32, py: f32| {
            let (dx, dy) = ((px - 0.5) * w, (py - 0.5) * h);
            [x + w / 2.0 + dx * cos - dy * sin, y + h / 2.0 + dx * sin + dy * cos]
        };
        for part in parts {
            let mut shape = part.shape;
            if part.tint {
                shape.color = [tint[0], tint[1], tint[2], tint[3]];
            }
            if shape.kind == Kind::Corners {
                [shape.x, shape.y] = spin(part.shape.x, part.shape.y);
                [shape.w, shape.h] = spin(part.shape.w, part.shape.h);
                shape.third = spin(part.shape.third[0], part.shape.third[1]);
            } else {
                let middle = spin(shape.x + shape.w / 2.0, shape.y + shape.h / 2.0);
                shape.w *= w;
                shape.h *= h;
                shape.x = middle[0] - shape.w / 2.0;
                shape.y = middle[1] - shape.h / 2.0;
                shape.round *= w.min(h);
                shape.line *= w.min(h);
                shape.angle += turn;
            }
            self.add(Item::Shape(shape))?;
        }
        Ok(())
    }

    /// The grid piece's lines, thin ones first.
    /// What a framed board's pieces lie on.
    pub fn floor(&self, [x, y, w, h]: [f32; 4], fill: &str) -> Made<()> {
        let color = self.color(fill)?;
        if color[3] < 0.95 {
            // A see-through one is a sheet of glass, with a little light across two of its corners
            self.add(Item::Shape(Shape { x: x - 0.01, y: y - 0.01, w: w + 0.02, h: h + 0.02, round: 0.012, plain: true, color, ..Shape::default() }))?;
            let size = w.min(h);
            for (at, across, long) in [([0.17, 0.17], 0.05, 0.42), ([0.25, 0.25], 0.018, 0.56), ([0.8, 0.8], 0.06, 0.46)] {
                let (across, long) = (across * size, long * size);
                self.add(Item::Shape(Shape {
                    x: x + at[0] * w - long / 2.0, y: y + at[1] * h - across / 2.0, w: long, h: across, round: across / 2.0, angle: -std::f32::consts::FRAC_PI_4, plain: true, color: [1.0, 1.0, 1.0, 0.2], ..Shape::default()
                }))?;
            }
            return Ok(());
        }
        // (It reaches under the frame, and casts the shadow of both)
        self.add(Item::Shape(Shape { x: x - 0.028, y: y - 0.028, w: w + 0.056, h: h + 0.056, round: 0.032, plain: true, lift: 0.014, color, ..Shape::default() }))
    }

    /// A raised frame around a board, which shades the board's edges.
    pub fn rim(&self, [x, y, w, h]: [f32; 4], fill: &str) -> Made<()> {
        const OUT: f32 = 0.03;
        self.add(Item::Shape(Shape { kind: Kind::Frame, x: x - OUT, y: y - OUT, w: w + OUT * 2.0, h: h + OUT * 2.0, round: 0.034, third: [OUT - 0.004, 0.0], color: self.color(fill)?, ..Shape::default() }))
    }

    pub fn grid_lines(&self) -> Made<()> {
        let ([x, y, w, h], rows, cols) = self.grid.get();
        let (cw, ch) = (w / cols.max(1) as f32, h / rows.max(1) as f32);
        let (color, thick_rows, thick_cols) = &self.lines;
        if color.is_empty() {
            return Ok(());
        }
        for thick in [false, true] {
            let wide = if thick { 0.009 } else { 0.003 };
            for row in 0..=rows {
                if (row == 0 || row == rows || (*thick_rows > 0 && row % thick_rows == 0)) == thick {
                    self.shape(Kind::Rect, true, [x - wide / 2.0, y + row as f32 * ch - wide / 2.0, w + wide, wide, 0.0], 0.0, color)?;
                }
            }
            for col in 0..=cols {
                if (col == 0 || col == cols || (*thick_cols > 0 && col % thick_cols == 0)) == thick {
                    self.shape(Kind::Rect, true, [x + col as f32 * cw - wide / 2.0, y - wide / 2.0, wide, h + wide, 0.0], 0.0, color)?;
                }
            }
        }
        Ok(())
    }

    /// The game's own colors that aren't near white, black, or gray, for a win.
    pub fn bright(&self) -> Vec<[f32; 4]> {
        let strong = |c: &[f32; 4]| c[0].max(c[1]).max(c[2]) - c[0].min(c[1]).min(c[2]) > 0.35 && c[3] > 0.9;
        self.colors.values().copied().filter(strong).collect()
    }

    /// What a map says something is made of.
    pub(crate) fn look_named(&self, map: &Map) -> Made<Look> {
        match map.get("look") {
            None => Ok(Look::default()),
            Some(name) => name.read_lock::<ImmutableString>().and_then(|name| LOOKS.iter().find(|(known, _)| *known == name.as_str())).map(|(_, look)| *look).ok_or_else(|| format!("There is no look named {name}. The looks are {}", LOOKS.map(|(known, _)| known).join(", ")).into()),
        }
    }

    /// Puts some solid things in the scene, or in the model being made.
    pub(crate) fn add_solids(&self, made: Vec<Solid>) -> Made<()> {
        let mut solids = self.solids.borrow_mut();
        if solids.len() + made.len() > MOST_SOLIDS {
            return Err(format!("A game can draw {MOST_SOLIDS} solid things at most").into());
        }
        solids.extend(made);
        Ok(())
    }

    /// The color a map says, by name or by number.
    fn color_in(&self, map: &Map, name: &str, or: &str) -> Made<[f32; 4]> {
        match map.get(name) {
            None => self.color(or),
            Some(value) => match value.read_lock::<ImmutableString>() {
                Some(text) => self.color(&text),
                None => self.color(&value.to_string()),
            },
        }
    }

    /// Reads a solid thing from its map. Games draw hundreds of these a frame, so it goes through the map once for what most
    /// of them have, rather than looking for each name in it.
    fn solid(&self, form: Form, map: &Map) -> Made<()> {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let (mut size, mut at, mut sides) = (1.0, [0.0; 3], [None; 3]);
        let (mut round, mut top, mut turns, mut sway) = (0.0, None, [0.0_f32; 3], 0.0);
        let (mut looks, mut marked, mut flows, mut seed) = (false, false, None, None);
        for (name, value) in map {
            match name.as_str() {
                "x" => at[0] = num(value)?,
                "y" => at[1] = num(value)?,
                "z" => at[2] = num(value)?,
                "w" => sides[0] = Some(num(value)?),
                "h" => sides[1] = Some(num(value)?),
                "d" => sides[2] = Some(num(value)?),
                "size" => size = num(value)?,
                "round" => round = num(value)?,
                "turn" => turns[0] = num(value)?,
                "tilt" => turns[1] = num(value)?,
                "roll" => turns[2] = num(value)?,
                "sway" => sway = num(value)?,
                "top" => top = Some(value),
                "flow" => flows = Some(value),
                "seed" => seed = Some(value),
                "look" => looks = true,
                "numbers" | "groups" | "faint" | "cracked" => marked = true,
                _ => {}
            }
        }
        let look = match form {
            Form::Fish if !looks => Look::Jelly,
            _ if looks => self.look_named(map)?,
            _ => Look::default(),
        };
        let color = self.color_in(map, "color", "#cccccc")?;
        // (Ground as white as snow has no green blades in it: it lies in soft drifts)
        let look = if look == Look::Grass && matches!(form, Form::Block | Form::Can | Form::Ball) && color[0].min(color[1]).min(color[2]) > 0.75 { Look::Sand } else { look };
        // (A fish is long, thin, and not quite so high)
        let [w, h, d] = if form == Form::Fish { [size * 0.3, size * 0.46, size] } else { [size, size, sides[0].unwrap_or(size)] };
        let middle = if matches!(form, Form::Stalk | Form::Fish) { 0.0 } else { sides[1].unwrap_or(size) / 2.0 };
        let numbers = if marked && form == Form::Block { crate::cubes::numbered(map)? } else { None };
        let made = Solid {
            form,
            at,
            size: [sides[0].unwrap_or(w), sides[1].unwrap_or(h), sides[2].unwrap_or(d)].map(|v| v.max(0.0)),
            round: round.max(0.0),
            // (A block has no top of its own, so the numbers on its sides go there)
            top: if form == Form::Fish { sea::pattern(map)? } else if let Some(numbers) = numbers { numbers } else { top.map_or(Ok(if form == Form::Stalk { 0.4 } else { 1.0 }), num)?.clamp(0.0, 4.0) },
            turn: turns[0].to_radians(),
            tilt: turns[1].to_radians(),
            roll: turns[2].to_radians(),
            color,
            // (A road piece: how far it turns along the way, and how much it climbs)
            lean: match form {
                Form::Block => [(one("fan", 0.0)?.to_radians() / 2.0).tan(), one("rise", 0.0)?],
                // (How far its tip is to the right and to the front, by how tall it is)
                Form::Stalk => [one("lean_x", 0.0)?, one("lean_z", 0.0)?],
                // (How many flat sides it has, or 0 for a round one)
                Form::Can => match one("sides", 0.0)? {
                    0.0 => [0.0; 2],
                    6.0 => [6.0, 0.0],
                    _ => return Err("A can is round, or has 6 sides".into()),
                },
                Form::Fish => [sea::one_number(self.color_in(map, "mark", "#ffffff")?), one("swim", 0.0)?],
                _ => [0.0; 2],
            },
            face: None,
            look,
            flow: match seed {
                Some(seed) if matches!(look, Look::Wood | Look::Stone | Look::Rock) => own_pattern(num(seed)?),
                _ => flows.map_or(Ok(0.0), num)?,
            },
            sway: [sway, at[1] - middle],
        };
        self.add_solid(made)
    }

    fn add_solid(&self, made: Solid) -> Made<()> {
        let mut solids = self.solids.borrow_mut();
        if solids.len() >= MOST_SOLIDS {
            return Err(format!("A game can draw {MOST_SOLIDS} solid things at most").into());
        }
        solids.push(made);
        Ok(())
    }

    /// A waterfall: a sheet `w` wide that runs `d` toward an edge, falls `h` to its place, and lands `out` in front of the edge.
    fn fall(&self, map: &Map) -> Made<()> {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let (tall, color) = (one("h", 2.0)?.max(0.01), self.color(&map.get("color").map_or_else(|| "#a4e6ff".to_string(), Dynamic::to_string))?);
        let mut solids = self.solids.borrow_mut();
        if solids.len() >= MOST_SOLIDS {
            return Err(format!("A game can draw {MOST_SOLIDS} solid things at most").into());
        }
        // (It's always a little see-through, so it's drawn after what's behind it)
        solids.push(Solid {
            form: Form::Stalk, at: [one("x", 0.0)?, one("y", 0.0)?, one("z", 0.0)?], size: [one("w", 2.0)?.max(0.01), tall, one("d", 1.0)?.max(0.01)], round: 0.0, top: 1.0,
            turn: one("turn", 0.0)?.to_radians(), tilt: 0.0, roll: 0.0, color: [color[0], color[1], color[2], color[3].min(0.98)], lean: [one("out", tall * 0.25)?.max(0.0), 0.0], face: None, look: Look::Fall,
            flow: one("flow", 0.0)?, sway: [0.0; 2],
        });
        Ok(())
    }

    /// A world seen from space: a ball of `sea` and `land`, with `clouds` from 0 to 1, `lights` on its night side, `bands` for one
    /// made of gas, `fine` for how many times smaller its land and clouds are, and `air`, the color of the glow around it.
    fn planet(&self, map: &Map) -> Made<()> {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let color = |name: &str, or: &str| map.get(name).map_or_else(|| self.color(or), |v| self.color(&v.to_string()));
        let is = |name: &str| map.get(name).is_some_and(|v| v.as_bool().unwrap_or(false));
        let ([sea, land], size) = ([color("sea", "#2f7fd0")?, color("land", "#5fae4e")?], one("size", 1.0)?.max(0.0));
        // (Its land's color goes along as one number)
        let [r, g, b, _] = land.map(|v| (v.clamp(0.0, 1.0) * 255.0).round());
        let kind = one("clouds", 0.5)?.clamp(0.0, 0.99) + f32::from(u8::from(is("bands"))) + 2.0 * f32::from(u8::from(is("lights"))) + 4.0 * one("fine", 1.0)?.round().clamp(1.0, 16.0);
        let ball = Solid {
            form: Form::Ball, at: [one("x", 0.0)?, one("y", 0.0)?, one("z", 0.0)?], size: [size; 3], round: 0.0, top: 1.0,
            turn: one("turn", 0.0)?.to_radians(), tilt: one("tilt", 0.0)?.to_radians(), roll: one("roll", 0.0)?.to_radians(),
            color: [sea[0], sea[1], sea[2], 1.0], lean: [r * 65536.0 + g * 256.0 + b, kind], face: None, look: Look::Planet, flow: own_pattern(one("seed", 1.0)?), sway: [0.0; 2],
        };
        let mut made = vec![ball];
        if map.contains_key("air") {
            let air = color("air", "#8fd0ff")?;
            made.push(Solid { size: [size * 1.045; 3], color: [air[0], air[1], air[2], 0.4], ..ball });
        }
        self.add_solids(made)
    }

    /// Ground made of small squares, from rows of numbers: 1 is soil, 2 stone, 3 goo, -1 what was dug out, and the rest air.
    fn earth(&self, rows: &Array, map: &Map) -> Made<()> {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let color = |name: &str, or: &str| map.get(name).map_or_else(|| self.color(or), |v| self.color(&v.to_string()));
        let cols = rows.first().and_then(|row| row.read_lock::<Array>().map(|row| row.len())).unwrap_or(0);
        if cols == 0 || cols > earth::MOST || rows.len() > earth::MOST {
            return Err(format!("Ground is from 1 to {} rows of as many numbers at most", earth::MOST).into());
        }
        let mut cells = Vec::with_capacity(rows.len() * cols);
        for row in rows {
            let row = row.read_lock::<Array>().filter(|row| row.len() == cols).ok_or_else(|| Failure::from("Each row of the ground is a list, all as long"))?;
            cells.extend(row.iter().map(|cell| cell.as_int().unwrap_or(0).clamp(-128, 127) as i8));
        }
        let word = |name: &str, or: &str| map.get(name).map_or_else(|| or.to_string(), Dynamic::to_string);
        let grows = word("grows", "grass");
        let grows = earth::TOPS.iter().position(|top| *top == grows).ok_or_else(|| Failure::from(format!("Nothing named {grows} grows on ground. There's {}", earth::TOPS.join(", "))))?;
        let part = match word("part", "both").as_str() {
            "both" => Part::Both,
            "back" => Part::Back,
            "front" => Part::Front,
            other => return Err(format!("Ground has no part named {other}. There's back, front, and both").into()),
        };
        let lamps = match map.get("lamps") {
            None => Vec::new(),
            Some(lamps) => lamps.clone().into_array().map_err(|_| Failure::from("Lamps are a list of [x, y, reach]"))?.into_iter().take(earth::LAMPS).map(|lamp| {
                nums(lamp.into_array().ok().and_then(|lamp| <[Dynamic; 3]>::try_from(lamp).ok()).ok_or_else(|| Failure::from("Each lamp is [x, y, reach]"))?)
            }).collect::<Made<_>>()?,
        };
        let layers = match map.get("layers") {
            None => Vec::new(),
            Some(layers) => {
                let wrong = || Failure::from("Layers are a list of [row, soil, wall, top], the last three colors");
                layers.clone().into_array().map_err(|_| wrong())?.into_iter().take(earth::LAYERS).map(|layer| {
                    let [from, soil, wall, top] = layer.into_array().ok().and_then(|layer| <[Dynamic; 4]>::try_from(layer).ok()).ok_or_else(wrong)?;
                    Ok(earth::Layer { from: num(&from)?, soil: self.color(&soil.to_string())?, wall: self.color(&wall.to_string())?, top: self.color(&top.to_string())? })
                }).collect::<Made<_>>()?
            }
        };
        self.add(Item::Earth(Box::new(Earth {
            at: [one("x", 0.0)?, one("y", 0.0)?],
            size: one("size", 0.02)?.max(0.001),
            cols,
            cells,
            part,
            soil: color("soil", "#a8703f")?,
            top: color("top", "#6fbf3f")?,
            stone: color("stone", "#8b8fa8")?,
            goo: color("goo", "#4fc3ff")?,
            wall: color("wall", "#5a3d3a")?,
            light: color("light", "#ffd98a")?,
            grows,
            dark: one("dark", 0.0)?.clamp(0.0, 1.5),
            lamps,
            layers,
        })))
    }

    /// A tree standing at `y`: a trunk with roots and branches, and leaves in clumps. Trees with the same `seed` are alike.
    fn solid_tree(&self, map: &Map) -> Made<()> {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let word = |name: &str, or: &str| map.get(name).map_or_else(|| or.to_string(), Dynamic::to_string);
        let size = one("size", 1.0)?;
        let (x, y, z, w, h) = (one("x", 0.0)?, one("y", 0.0)?, one("z", 0.0)?, one("w", size)?, one("h", one("w", size)? * 1.6)?);
        let (leaves, trunk, seed, sway) = (self.color_in(map, "color", "#5aa844")?, self.color_in(map, "trunk", "#85583a")?, one("seed", 0.0)?, one("roll", 0.0)?);
        let luck = |n: f32| ((seed * 12.99 + n * 78.23).sin() * 43758.547).rem_euclid(1.0);
        // Each piece is put where it is on the tree, whose foot everything leans from
        let (sin, cos) = sway.to_radians().sin_cos();
        let piece = |form: Form, at: [f32; 3], size: [f32; 3], more: &[(&str, f32)]| {
            let of = |name: &str, or: f32| more.iter().find(|(known, _)| *known == name).map_or(or, |(_, v)| *v);
            let (color, look) = if form == Form::Crown { (leaves, Look::Grass) } else { (trunk, Look::Wood) };
            let high = y + at[1] * cos - at[0] * sin;
            self.add_solid(Solid {
                form, at: [x + at[0] * cos + at[1] * sin, high, z + at[2]], size: size.map(|v| v.max(0.0)), round: 0.0, top: of("top", 1.0).clamp(0.0, 4.0),
                turn: of("turn", 0.0).to_radians(), tilt: 0.0, roll: (sway + of("roll", 0.0)).to_radians(), color, lean: [0.0; 2], face: None, look, flow: 0.0, sway: [0.0, high - size[1] / 2.0],
            })
        };
        let wood = |at: [f32; 3], wide: f32, tall: f32, more: &[(&str, f32)]| piece(Form::Can, at, [wide, tall, wide], more);
        let thick = w.min(h) * 0.17;
        wood([0.0, h * 0.045, 0.0], thick * 1.75, h * 0.09, &[("top", 0.58)])?;
        match word("kind", "leafy").as_str() {
            "leafy" => {
                wood([0.0, h * 0.27, 0.0], thick, h * 0.54, &[("top", 0.62)])?;
                // A branch to each side, one higher than the other, with leaves of its own at the end of one
                let side = if luck(1.0) < 0.5 { -1.0 } else { 1.0 };
                let (low, high) = (0.33 + 0.05 * luck(2.0), 0.40 + 0.05 * luck(3.0));
                wood([side * w * 0.15, h * low, w * 0.03], thick * 0.5, h * 0.25, &[("top", 0.6), ("roll", side * 52.0)])?;
                wood([-side * w * 0.13, h * high, w * 0.05], thick * 0.42, h * 0.22, &[("top", 0.6), ("roll", -side * 44.0)])?;
                let tall = 0.60 + 0.05 * luck(4.0);
                piece(Form::Crown, [-side * w * 0.05, h * (1.0 - tall / 2.0), 0.0], [w * 0.92, h * tall, w * 0.88], &[("turn", luck(5.0) * 360.0)])?;
                piece(Form::Crown, [side * w * 0.31, h * (low + 0.13), w * 0.08], [w * 0.46, h * 0.27, w * 0.46], &[("turn", luck(6.0) * 360.0)])
            }
            "pine" => {
                wood([0.0, h * 0.2, 0.0], thick * 0.9, h * 0.4, &[("top", 0.7)])?;
                for (i, (wide, tall)) in [(0.96, 0.38), (0.76, 0.36), (0.52, 0.34)].into_iter().enumerate() {
                    let n = i as f32;
                    piece(Form::Crown, [(luck(n) - 0.5) * w * 0.05, h * (0.36 + n * 0.235), 0.0], [w * wide, h * tall, w * wide], &[("turn", luck(n + 7.0) * 360.0), ("top", 0.12)])?;
                }
                Ok(())
            }
            other => Err(format!("There is no tree named {other}. A tree's kind can be leafy or pine").into()),
        }
    }

    /// How a goo is now, from its map: its name, mood, and where it looks. `at` is where it stands and `size` how big it is.
    pub(crate) fn pose(&self, map: &Map, at: [f32; 3], size: f32) -> Made<Pose> {
        let mut effects = self.effects.borrow_mut();
        let said = map.get("mood").map_or_else(String::new, Dynamic::to_string);
        let mood = if !said.is_empty() { said.as_str() } else if effects.won { "joy" } else { "happy" };
        if !MOODS.contains(&mood) {
            return Err(format!("There is no mood named {mood}. The moods are {}", MOODS.join(", ")).into());
        }
        let mut face = Face::of(mood);
        if let Some(face) = &mut face
            && face.eyes == Eyes::Round
        {
            match map.get("eyes").map_or_else(String::new, Dynamic::to_string).as_str() {
                "" | "round" => {}
                "one" => face.eyes = Eyes::One,
                "slits" => face.eyes = Eyes::Slits,
                other => return Err(format!("There are no eyes named {other}. They can be round, one, or slits").into()),
            }
        }
        let look = match (map.get("look_x"), map.get("look_y")) {
            (None, None) => None,
            (x, y) => Some([x.map_or(Ok(0.0), num)?, y.map_or(Ok(0.0), num)?].map(|v| v.clamp(-1.0, 1.0))),
        };
        let size = size.max(0.0001);
        let loose = map.get("loose").map_or(Ok(1.0), num)?.clamp(0.0, 2.0);
        Ok(match map.get("name") {
            Some(name) => {
                let pose = effects.goo(&name.to_string(), at, size, face, look);
                Pose { stretch: (pose.stretch * loose).clamp(-0.6, 0.8), lean: pose.lean.map(|v| v * loose), hop: pose.hop * loose, ..pose }
            }
            None => {
                // (Ones with no name breathe as one, so none of them stands out)
                effects.alive = true;
                let (stretch, lean) = if effects.calm { (0.0, 0.0) } else { goo::breath(face.as_ref(), effects.time, 0.0) };
                Pose { hop: 0.0, stretch: stretch * loose, lean: [lean * loose, 0.0], face: face.map(|f| Face { look: look.unwrap_or_default(), ..f }), stride: 0.0, gait: 0.0 }
            }
        })
    }

    /// How see-through a goo is, from 0 to 1.
    fn clear(&self, map: &Map) -> Made<f32> {
        Ok(map.get("clear").map_or(Ok(0.7), num)?.clamp(0.0, 1.0))
    }

    /// A flat goo in a box, as a picture is.
    pub fn goo(&self, map: &Map) -> Made<()> {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let size = one("size", 0.1)?;
        let (x, y, w, h) = (one("x", 0.0)?, one("y", 0.0)?, one("w", size)?, one("h", size)?);
        let turn = one("turn", 0.0)?.to_radians();
        let pose = self.pose(map, [x + w / 2.0, -(y + h), 0.0], h)?;
        // It gives way sideways as much as it stretches, and its foot stays where it is.
        let (wide, tall) = (w * (1.0 - pose.stretch * 0.7), h * (1.0 + pose.stretch));
        let color = self.color(&map.get("color").map_or_else(|| "#e2574c".to_string(), Dynamic::to_string))?;
        // (Turned, a stretched goo keeps its middle instead, as it has no foot to stand on)
        let up = pose.hop * h;
        let top = if turn == 0.0 { y + h - tall } else { y + (h - tall) / 2.0 } - up;
        let body = Shape { kind: Kind::Goo, x: x + (w - wide) / 2.0, y: top, w: wide, h: tall, angle: turn, round: pose.lean[0], third: [one("foot", 1.0)?.clamp(0.0, 1.0), seed(map)], color, outer: (self.clear(map)? * 100.0) as u8, lift: if up > 0.001 { up + (wide.min(tall) * 0.085).min(0.014) } else { 0.0 }, ..Shape::default() };
        // (Without its body, its face goes on something else, such as a block)
        if map.get("body").is_none_or(|body| body.as_bool() != Ok(false)) {
            self.add(Item::Shape(body))?;
        }
        if let Some(face) = pose.face {
            // A smaller face goes at the top, and leaves the belly for a number or a mark.
            let part = one("face", 1.0)?.clamp(0.3, 1.0);
            let (w, h) = (body.w * part, body.h * part);
            let up = if part < 1.0 { body.h * 0.48 - h / 2.0 } else { 0.0 };
            let (x, y) = (body.x + body.w / 2.0 + turn.sin() * up, body.y + body.h / 2.0 - turn.cos() * up);
            self.add(Item::Face(Shape { x: x - w / 2.0, y: y - h / 2.0, w, h, round: body.round / part, ..body }, face))?;
        }
        Ok(())
    }

    /// Someone talking, for a story: a goo looking over a box with its name and what it says, wrapped to fit. The map has
    /// the goo's own options, and `who`, `says`, `hat` (a sign's name) and `hat_color`, `y` (the top of the box), `h`, `size`, `right`, `more` (whether a mark
    /// asks for a tap), `box` and `ink` (colors).
    fn speech(&self, map: &Map) -> Made<()> {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let words = |name: &str, or: &str| map.get(name).map_or_else(|| or.to_string(), Dynamic::to_string);
        let is = |name: &str, or: bool| map.get(name).map_or(or, |v| v.as_bool().unwrap_or(or));
        let (y, h, size) = (one("y", 1.0)?, one("h", 0.3)?, one("size", 0.052)?);
        let (paper, ink) = (words("box", "#fffdf6"), words("ink", "#33304d"));
        let own = words("color", "#e2574c");
        let right = is("right", false);
        let goo = 0.27;
        let mut look = map.clone();
        for (name, value) in [("x", if right { 0.95 - goo } else { 0.05 }), ("y", y - goo * 0.8), ("w", goo), ("h", goo)] {
            look.insert(name.into(), Dynamic::from_float(value.into()));
        }
        look.entry("name".into()).or_insert_with(|| Dynamic::from(words("who", "")));
        if is("goo", true) {
            self.goo(&look)?;
        }
        // (Something on its head tells it from the others, as a flat goo wears nothing)
        let hat = words("hat", "");
        if !hat.is_empty() {
            let x = if right { 0.95 - goo } else { 0.05 };
            self.sign(&hat, false, [x + goo * 0.32, y - goo * 1.02, goo * 0.36, goo * 0.32, 0.0], &words("hat_color", "#ffc928"))?;
        }
        let round = |[x, y, w, h]: [f32; 4], round: f32, color: &str| -> Made<()> { self.add(Item::Shape(Shape { kind: Kind::Rect, x, y, w, h, round, color: self.color(color)?, ..Shape::default() })) };
        round([0.03, y, 0.94, h], 0.05, &own)?;
        round([0.042, y + 0.012, 0.916, h - 0.024], 0.04, &paper)?;
        let who = words("who", "");
        if !who.is_empty() {
            // (Its name is on a tab at the box's edge, on the side away from the goo)
            let w = (who.chars().count() as f32 * 0.029 + 0.08).min(0.55);
            let x = if right { 0.07 } else { 0.93 - w };
            round([x, y - 0.042, w, 0.076], 0.036, &own)?;
            self.text(&who, [x + w / 2.0, y - 0.002, 0.044], Align::Center, [0.0; 2], "#ffffff")?;
        }
        self.text(&words("says", ""), [0.5, y + h / 2.0 + 0.006, size], Align::Center, [0.82, h - 0.1], &ink)?;
        if is("more", true) {
            let bob = self.effects.borrow_mut().wave(4.0, 0.0) * 0.006;
            self.add(Item::Shape(Shape { kind: Kind::Oval, x: 0.885, y: y + h - 0.062 + bob, w: 0.036, h: 0.036, color: self.color(&own)?, ..Shape::default() }))?;
        }
        Ok(())
    }

    /// Levels as stops along a path. The map has their `places` (see `map_places`), `first` (the number of the first), `stars`
    /// (0 to 3 for each), `open` (how many can be played), `now` (which one the player is at, from 0), `size`, and colors:
    /// `path`, `paint`, `closed`, `star`, and `ink`.
    fn level_map(&self, map: &Map) -> Made<()> {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let words = |name: &str, or: &str| map.get(name).map_or_else(|| or.to_string(), Dynamic::to_string);
        let places = along(map.get("places").cloned().unwrap_or_default().into_array().map_err(|_| Failure::from("level_map needs `places`, which map_places gives".to_string()))?)?;
        let stars: Array = map.get("stars").cloned().and_then(|v| v.into_array().ok()).unwrap_or_default();
        let (first, open, now, size) = (one("first", 1.0)? as usize, one("open", 1.0)? as usize, one("now", -1.0)?, one("size", 0.13)?);
        let (path, paint, closed, ink) = (words("path", "#e8d3a4"), words("paint", "#3d8fe0"), words("closed", "#8b8799"), words("ink", "#ffffff"));
        let star = words("star", "#ffc928");
        let mixed = |a: [f32; 4], b: [f32; 4], part: f32| -> [f32; 4] { std::array::from_fn(|i| a[i] + (b[i] - a[i]) * part) };
        let (path, paint, closed, white, dark) = (self.color(&path)?, self.color(&paint)?, self.color(&closed)?, [1.0; 4], [0.1, 0.06, 0.2, 1.0]);
        let (ink_color, empty) = (self.color(&ink)?, words("closed", "#8b8799"));
        let round = |[x, y]: [f32; 2], size: f32, color: [f32; 4], plain: bool| self.add(Item::Shape(Shape { kind: Kind::Oval, x: x - size / 2.0, y: y - size / 2.0, w: size, h: size, color, plain, ..Shape::default() }));
        // As far as the way is open it's a trail of goo with a light along it, and from there on only dots of it
        for (i, pair) in places.windows(2).enumerate().rev() {
            let ([x, y], [x2, y2]) = (pair[0], pair[1]);
            if i + 1 < open {
                self.tube(&[[x, y + size * 0.05], [x2, y2 + size * 0.05]], size * 0.34, [mixed(path, dark, 0.45); 2], 0.0)?;
                self.tube(pair, size * 0.28, [path; 2], 0.0)?;
                continue;
            }
            let long = (x2 - x).hypot(y2 - y);
            let many = (long / (size * 0.3)).round().max(1.0);
            for k in 1..many as usize {
                let part = k as f32 / many;
                let at = [x + (x2 - x) * part, y + (y2 - y) * part];
                if part * long > size * 0.55 && (1.0 - part) * long > size * 0.55 {
                    round([at[0], at[1] + size * 0.02], size * 0.17, [dark[0], dark[1], dark[2], 0.35], true)?;
                    round(at, size * 0.14, [path[0], path[1], path[2], path[3] * 0.85], true)?;
                }
            }
        }
        for (i, [x, y]) in places.iter().copied().enumerate() {
            let is_open = i < open;
            let here = now >= 0.0 && now as usize == i;
            let color = if is_open { paint } else { mixed(closed, paint, 0.3) };
            if here {
                let star = self.color(&star)?;
                let beat = self.effects.borrow_mut().wave(3.0, 0.0);
                round([x, y], size * (1.52 + beat * 0.08), [star[0], star[1], star[2], 0.3], true)?;
                round([x, y + size * 0.02], size * (1.26 + beat * 0.03), star, false)?;
            }
            // A thick button: its side, its face, and a rim that catches the light
            round([x, y + size * 0.07], size, mixed(color, dark, 0.5), false)?;
            round([x, y], size, mixed(color, white, 0.42), true)?;
            round([x, y + size * 0.012], size * 0.9, color, !is_open)?;
            if is_open {
                self.text(&(first + i).to_string(), [x, y + size * 0.01, size * 0.5], Align::Center, [0.0; 2], &ink)?;
                let won = stars.get(i).map_or(Ok(0.0), num)?;
                if won > 0.0 {
                    for n in 0..3u8 {
                        let big = size * if n == 1 { 0.4 } else { 0.33 };
                        let at = [x + (f32::from(n) - 1.0) * size * 0.35 - big / 2.0, y + size * if n == 1 { 0.36 } else { 0.3 }, big, big, 0.0];
                        self.sign("star", false, at, if f32::from(n) < won { &star } else { &empty })?;
                    }
                }
            } else {
                // A padlock, so it isn't told by its color alone
                let bit = |[dx, dy, w, h]: [f32; 4], round: f32, line: f32, color: [f32; 4]| self.add(Item::Shape(Shape { x: x + dx * size, y: y + dy * size, w: w * size, h: h * size, round: round * size, line: line * size, plain: true, color, ..Shape::default() }));
                let ink = [ink_color[0], ink_color[1], ink_color[2], 0.92];
                bit([-0.13, -0.25, 0.26, 0.36], 0.13, 0.065, ink)?;
                bit([-0.19, -0.05, 0.38, 0.28], 0.07, 0.0, ink)?;
                bit([-0.03, 0.03, 0.06, 0.12], 0.03, 0.0, mixed(color, dark, 0.35))?;
            }
        }
        Ok(())
    }

    /// A solid goo, whose `y` is where its foot is.
    fn solid_goo(&self, map: &Map) -> Made<()> {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let size = one("size", 1.0)?;
        let (x, y, z, w, h) = (one("x", 0.0)?, one("y", 0.0)?, one("z", 0.0)?, one("w", size)?, one("h", size)?);
        let turn = one("turn", 0.0)?;
        let pose = self.pose(map, [x, y, z], h)?;
        let (wide, tall) = (w * (1.0 - pose.stretch * 0.5), h * (1.0 + pose.stretch));
        // (It leans the way the scene goes, however it's turned)
        let (sin, cos) = turn.to_radians().sin_cos();
        let lean = [pose.lean[0] * cos - pose.lean[1] * sin, pose.lean[0] * sin + pose.lean[1] * cos];
        let mut map = map.clone();
        for (name, value) in [("w", wide), ("d", wide), ("h", tall), ("y", y + pose.hop * h + tall / 2.0)] {
            map.insert(name.into(), Dynamic::from_float(value.into()));
        }
        self.solid(Form::Goo, &map)?;
        let marks = map.get("marks").map_or_else(String::new, Dynamic::to_string);
        let marks = if marks.is_empty() { 0 } else { MARKS.iter().position(|known| *known == marks).ok_or_else(|| Failure::from(format!("There are no marks named {marks}. There's {}", MARKS.join(", "))))? };
        let ink = self.color(&map.get("mark").map_or_else(|| "#ffffff".to_string(), Dynamic::to_string))?;
        let skin = goo::marked(marks, one("glow", 0.0)?, ink);
        if let Some(solid) = self.solids.borrow_mut().last_mut() {
            (solid.lean, solid.face, solid.top, solid.round) = (lean, pose.face, seed(&map), skin);
            // (One whose color is see-through already stays as it is)
            if solid.color[3] > 0.99 {
                solid.color[3] = 1.0 - 0.36 * self.clear(&map)?;
            }
        }
        let Some(wears) = map.get("wears") else { return Ok(()) };
        let list: Vec<(String, String)> = if let Some(list) = wears.read_lock::<Array>() {
            list.iter().map(|name| (name.to_string(), String::new())).collect()
        } else if let Some(map) = wears.read_lock::<Map>() {
            map.iter().map(|(name, color)| (name.to_string(), color.to_string())).collect()
        } else {
            return Err("wears is a list of names, or a map of names with a color for each".into());
        };
        let angles = [turn, one("tilt", 0.0)?, one("roll", 0.0)?].map(f32::to_radians);
        for (name, color) in list {
            let (bits, own) = wear::bits(&name, pose.stretch * 90.0).ok_or_else(|| format!("There is nothing to wear named {name}. There's {}", WEARS.map(|(known, _)| known).join(", ")))?;
            let own = if color.is_empty() { own } else { self.color(&color)? };
            let mut solids = self.solids.borrow_mut();
            for bit in bits {
                let (at, size, [turn, tilt, roll]) = wear::place(&bit, wear::held_at(&name), [x, y + pose.hop * h + tall / 2.0, z], [wide, tall], angles, lean);
                solids.push(Solid { form: bit.form, at, size, round: bit.round * wide, top: bit.top, turn, tilt, roll, color: bit.color.unwrap_or(own), lean: [0.0; 2], face: None, look: bit.look, flow: if bit.look == Look::Wood { 1.0 } else { 0.0 }, sway: [0.0; 2] });
            }
            if solids.len() >= MOST_SOLIDS {
                return Err(format!("A game can draw {MOST_SOLIDS} solid things at most").into());
            }
        }
        Ok(())
    }

    /// The game begins again, or goes on from what was saved: what it made by name so far may not fit anymore.
    pub(crate) fn start_over(&self) {
        self.line.set(None);
        self.moment_told.set(self.moment_told.get() && self.moment.take().is_empty());
        self.round.set(self.round.get() + 1);
        let mut old = self.outdated.borrow_mut();
        old.extend(self.models.borrow().keys().map(|name| ("model", name.clone())));
        old.extend(self.fans.borrow().keys().map(|name| ("fans", name.clone())));
        old.extend(self.lands.borrow().keys().map(|name| ("land", name.clone())));
        old.extend(self.courses.borrow().keys().map(|name| ("course", name.clone())));
        old.extend(self.shapes.borrow().keys().map(|name| ("shape", name.clone())));
    }

    /// Tells the game's song about the moment. (In twentieths, so one that changes a little every frame isn't news every frame)
    fn set_moment(&self, name: &str, value: f32) -> Made<()> {
        let value = (value.clamp(0.0, 1.0) * 20.0).round() / 20.0;
        let mut all = self.moment.borrow_mut();
        if all.get(name).copied().unwrap_or(0.0) == value {
            return Ok(());
        }
        if all.len() >= MOST_MOMENTS && !all.contains_key(name) {
            return Err(format!("A song can follow {MOST_MOMENTS} things at most").into());
        }
        all.insert(name.to_string(), value);
        self.moment_told.set(false);
        Ok(())
    }

    /// What the moment is like, when that's news to the page.
    pub(crate) fn moment_news(&self, talking: bool) -> Option<BTreeMap<String, f32>> {
        let same = self.talking.replace(talking) == talking;
        if self.moment_told.replace(true) && same {
            return None;
        }
        let mut all = self.moment.borrow().clone();
        if talking {
            all.insert("quiet".into(), 1.0);
        }
        Some(all)
    }

    pub(crate) fn is_outdated(&self, kind: &'static str, name: &str) -> bool {
        let old = self.outdated.borrow();
        !old.is_empty() && old.contains(&(kind, name.to_string()))
    }

    pub(crate) fn is_made(&self, kind: &'static str, name: &str) {
        let mut old = self.outdated.borrow_mut();
        if !old.is_empty() {
            old.remove(&(kind, name.to_string()));
        }
    }

    /// The models there are, each with its version.
    pub(crate) fn models(&self) -> std::cell::Ref<'_, BTreeMap<String, (INT, Vec<Solid>)>> {
        self.models.borrow()
    }

    /// Begins a model, and answers true, unless it has been made already. One with another version is made again.
    fn model(&self, name: &str, version: INT) -> Made<bool> {
        if let Some((other, ..)) = &*self.making.borrow() {
            return Err(format!("End the model {other} with end_model() before the next").into());
        }
        if self.models.borrow().get(name).is_some_and(|(made, _)| *made == version) && !self.is_outdated("model", name) {
            return Ok(false);
        }
        *self.making.borrow_mut() = Some((name.to_string(), version, self.solids.take()));
        Ok(true)
    }

    /// Keeps the solid things drawn since `model` as one, and draws none of them.
    fn end_model(&self) -> Made<()> {
        let (name, version, before) = self.making.take().ok_or_else(|| Failure::from("There's no model to end. Begin one with model(\"name\")"))?;
        let mut models = self.models.borrow_mut();
        if models.len() >= MOST_MODELS && !models.contains_key(&name) {
            models.clear();
        }
        let mut made = self.solids.replace(before);
        // (Models move, so the grain in their wood and rock goes with them)
        for (i, piece) in made.iter_mut().enumerate().filter(|(_, piece)| piece.flow == 0.0 && matches!(piece.look, Look::Wood | Look::Rock)) {
            piece.flow = own_pattern(i as f32);
        }
        self.is_made("model", &name);
        models.insert(name, (version, made));
        Ok(())
    }

    /// Sets a model down, as a map says: `x`, `y`, `z`, `turn`, `tilt`, `roll`, and `size`.
    fn solid_model(&self, name: &str, map: &Map) -> Made<()> {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let (at, angles, size) = ([one("x", 0.0)?, one("y", 0.0)?, one("z", 0.0)?], [one("turn", 0.0)?, one("tilt", 0.0)?, one("roll", 0.0)?].map(f32::to_radians), one("size", 1.0)?.max(0.0));
        let models = self.models.borrow();
        let (_, model) = models.get(name).ok_or_else(|| format!("There is no model named {name}. Make it with model(\"{name}\") first"))?;
        let mut solids = self.solids.borrow_mut();
        if solids.len() + model.len() > MOST_SOLIDS {
            return Err(format!("A game can draw {MOST_SOLIDS} solid things at most").into());
        }
        // (All of it can swing as one, from where it stands)
        let sway = map.get("sway").map(num).transpose()?;
        solids.extend(model.iter().map(|piece| {
            // (Stone is laid in rows that run on from one block to the next, so each has its place in the model for its pattern)
            let laid = piece.flow == 0.0 && piece.look == Look::Stone && matches!(piece.form, Form::Block | Form::Can);
            let flow = if laid { wear::laid_at(piece, size) } else { piece.flow };
            let piece = Solid { flow, ..wear::set_down(piece, at, angles, size) };
            sway.map_or(piece, |sway| Solid { sway: [sway, at[1]], ..piece })
        }));
        Ok(())
    }

    /// Begins a crowd (see `fans.rs`) again, with nobody in it.
    fn make_fans(&self, name: &str) {
        let mut fans = self.fans.borrow_mut();
        if fans.len() >= MOST_CROWDS && !fans.contains_key(name) {
            fans.clear();
        }
        self.is_made("fans", name);
        fans.insert(name.to_string(), Fans::default());
    }

    /// Adds one to a crowd, as a map says: `x`, `y`, `z`, `turn`, `size`, `own` and `keen` from 0 to 1, and the names of the
    /// models it looks like when `quiet`, `glad`, and `sad`, which it keeps as they are now.
    fn add_fan(&self, name: &str, map: &Map) -> Made<()> {
        let mut fans = self.fans.borrow_mut();
        let crowd = fans.get_mut(name).ok_or_else(|| format!("There is no crowd named {name}. Begin it with make_fans first"))?;
        let models = self.models.borrow();
        let of = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let pose = |name: &str| {
            let model = map.get(name).map(Dynamic::to_string).unwrap_or_default();
            models.get(&model).map(|(_, pieces)| pieces.clone()).ok_or_else(|| Failure::from(format!("There is no model named {model}")))
        };
        let fan = Fan { poses: [pose("quiet")?, pose("glad")?, pose("sad")?], at: [of("x", 0.0)?, of("y", 0.0)?, of("z", 0.0)?], turn: of("turn", 0.0)?.to_radians(), size: of("size", 1.0)?.max(0.0), own: of("own", 0.5)?, keen: of("keen", 0.5)? };
        if !crowd.add(fan) {
            return Err(format!("A crowd has {} at most", fans::MOST).into());
        }
        Ok(())
    }

    /// Draws a crowd at `x`, `y`, and `z`, turned by `turn`, and as `glad` as it is, from 0 to 1, or `sad`.
    fn solid_fans(&self, name: &str, map: &Map) -> Made<()> {
        let one = |name: &str| map.get(name).map_or(Ok(0.0), num);
        let mut fans = self.fans.borrow_mut();
        let crowd = fans.get_mut(name).ok_or_else(|| format!("There is no crowd named {name}. Begin it with make_fans first"))?;
        let mut solids = self.solids.borrow_mut();
        if solids.len() + crowd.pieces() > MOST_SOLIDS {
            return Err(format!("A game can draw {MOST_SOLIDS} solid things at most").into());
        }
        let time = self.effects.borrow_mut().moving();
        crowd.draw(time, [one("x")?, one("y")?, one("z")?], one("turn")?.to_radians(), one("glad")?.clamp(0.0, 1.0), map.get("sad").is_some_and(|v| v.as_bool() == Ok(true)), &mut solids);
        Ok(())
    }

    fn seen_by(&self) -> Made<Camera> {
        self.camera.get().ok_or_else(|| "Set the camera first".into())
    }

    /// The solid things drawn, if there are any.
    pub fn scene(&self) -> Option<Scene> {
        // (A script that stopped halfway through a model starts it again)
        self.making.take();
        self.laying.take();
        let solids = self.solids.take();
        let shapes = self.used_shapes.take();
        self.camera.get().filter(|_| !solids.is_empty()).map(|camera| Scene { camera, solids, air: self.air.get(), tints: self.tints.borrow().clone(), dark: self.dark.borrow().clone(), land: self.land.borrow().clone(), beams: self.beams.borrow().clone(), shapes })
    }

    fn cell(&self, row: f32, col: f32) -> [f32; 4] {
        let ([x, y, w, h], rows, cols) = self.grid.get();
        let (cw, ch) = (w / cols.max(1) as f32, h / rows.max(1) as f32);
        [x + col * cw, y + row * ch, cw, ch]
    }
}

/// What makes one goo's edges a little unlike another's.
fn seed(map: &Map) -> f32 {
    map.get("name").map_or(0, |name| name.to_string().bytes().fold(0u32, |sum, b| (sum * 31 + u32::from(b)) % 97)) as f32
}

pub fn place_map(place: [f32; 4]) -> Map {
    ["x", "y", "w", "h"].into_iter().zip(place).map(|(name, v)| (name.into(), Dynamic::from_float(FLOAT::from(v)))).collect()
}

/// JSON as a script's value.
pub fn from_json(value: &Value) -> Dynamic {
    match value {
        Value::Null => Dynamic::UNIT,
        Value::Bool(v) => (*v).into(),
        Value::Number(v) => v.as_i64().map_or_else(|| Dynamic::from_float(v.as_f64().unwrap_or(0.0)), Dynamic::from_int),
        Value::String(v) => v.clone().into(),
        Value::Array(v) => v.iter().map(from_json).collect::<Array>().into(),
        Value::Object(v) => v.iter().map(|(k, v)| (k.as_str().into(), from_json(v))).collect::<Map>().into(),
    }
}

/// A script's value as JSON. Things JSON has no way to say, such as functions, are left as null.
pub fn to_json(value: &Dynamic) -> Value {
    if let Ok(v) = value.as_bool() {
        v.into()
    } else if let Ok(v) = value.as_int() {
        v.into()
    } else if let Ok(v) = value.as_float() {
        serde_json::Number::from_f64(v).map_or(Value::Null, Value::Number)
    } else if let Ok(v) = value.as_char() {
        v.to_string().into()
    } else if let Some(v) = value.read_lock::<ImmutableString>() {
        v.as_str().into()
    } else if let Some(v) = value.read_lock::<Array>() {
        v.iter().map(to_json).collect()
    } else if let Some(v) = value.read_lock::<Map>() {
        Value::Object(v.iter().map(|(k, v)| (k.to_string(), to_json(v))).collect())
    } else {
        Value::Null
    }
}

/// One part of what a game's content has under a name.
fn part_of(content: &Map, name: &str, find: impl Fn(&Dynamic) -> Option<Dynamic>) -> Made<Dynamic> {
    let whole = content.get(name).ok_or_else(|| Failure::from(format!("There is no content named {name}")))?;
    find(whole).ok_or_else(|| Failure::from(format!("The content named {name} has no such part")))
}

/// A day counted from the start of 1970 as a date, with its name, such as "December 24", and its day of the week.
fn date_of(day: INT) -> Map {
    const MONTHS: [&str; 12] = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
    const DAYS: [&str; 7] = ["Thursday", "Friday", "Saturday", "Sunday", "Monday", "Tuesday", "Wednesday"];
    // (Counted in years that begin in March, so a leap day comes last. Kept within what a date can be)
    let from = day.clamp(-719_468, 100_000_000) + 719_468;
    let (era, of_era) = (from / 146_097, from % 146_097);
    let year = (of_era - of_era / 1460 + of_era / 36_524 - of_era / 146_096) / 365;
    let of_year = of_era - (365 * year + year / 4 - year / 100);
    let part = (5 * of_year + 2) / 153;
    let date = of_year - (153 * part + 2) / 5 + 1;
    let month = if part < 10 { part + 3 } else { part - 9 };
    let mut map = Map::new();
    map.insert("year".into(), (year + era * 400 + INT::from(month <= 2)).into());
    map.insert("month".into(), month.into());
    map.insert("day".into(), date.into());
    map.insert("name".into(), format!("{} {date}", MONTHS[month as usize - 1]).into());
    map.insert("weekday".into(), DAYS[day.rem_euclid(7) as usize].into());
    map
}

/// What every script can use without writing it again.
const SHARED: &str = concat!(
    include_str!("shared/parts.rhai"),
    include_str!("shared/story.rhai"),
    include_str!("shared/steer.rhai"),
    include_str!("shared/map.rhai"),
    include_str!("shared/quiz.rhai"),
    include_str!("shared/players.rhai"),
    include_str!("shared/rivals.rhai"),
    include_str!("shared/versus.rhai"),
    include_str!("shared/digits.rhai"),
    include_str!("shared/cards.rhai"),
    include_str!("shared/money.rhai"),
    include_str!("shared/callers.rhai"),
    include_str!("shared/days.rhai"),
    include_str!("shared/trek.rhai"),
    include_str!("shared/topics.rhai"),
    include_str!("shared/shapes.rhai"),
    include_str!("shared/goals.rhai"),
    include_str!("shared/wear.rhai"),
    include_str!("shared/fans.rhai"),
    include_str!("shared/things.rhai"),
    include_str!("shared/riddle.rhai"),
    include_str!("shared/logic.rhai"),
    include_str!("shared/sketch.rhai"),
    include_str!("shared/demo.rhai"),
);
thread_local! {
    /// Read once, since it's the same for every game.
    static SHARED_AST: std::cell::OnceCell<AST> = const { std::cell::OnceCell::new() };
    /// The game read last, since it's opened again for each new level and puzzle: its script, and that with the shared ones.
    static LAST_AST: RefCell<Option<(String, AST)>> = const { RefCell::new(None) };
    /// The list of words read last, which is the same for every game.
    static LAST_WORDS: RefCell<(String, Rc<HashSet<String>>)> = RefCell::default();
}

impl Script {
    /// `level` is what `level()` gives scripts, and `words` has a word on each line for `is_word`.
    pub fn new(source: &str, data: &GameData, level: &Value, words: &str) -> Result<Self, String> {
        let mut engine = Engine::new();
        engine
            .set_max_operations(5_000_000)
            .set_max_call_levels(48)
            .set_max_expr_depths(64, 64)
            .set_max_string_size(100_000)
            .set_max_array_size(20_000)
            .set_max_map_size(10_000);
        engine.disable_symbol("eval");
        engine.on_print(|_| {});
        engine.on_debug(|_, _, _| {});
        let world = Rc::new(World::new(data, words));
        Self::drawing(&mut engine, &world);
        Self::helpers(&mut engine, &world);
        Self::effects(&mut engine, &world);
        Self::solids(&mut engine, &world);
        crowd::register(&mut engine, &world);
        crate::track::register(&mut engine, &world);
        crate::squares::register(&mut engine);
        crate::vessel::register(&mut engine);
        crate::search::register(&mut engine, &world);
        crate::sets::register(&mut engine);
        crate::ahead::register(&mut engine, &world);
        crate::hexes::register(&mut engine);
        crate::ways::register(&mut engine);
        crate::belts::register(&mut engine, &world);
        sea::register(&mut engine, &world);
        crate::dark::register(&mut engine, &world);
        crate::land::register(&mut engine, &world);
        crate::shade::register(&mut engine, &world);
        crate::cubes::register(&mut engine, &world);
        crate::roll::register(&mut engine, &world);
        crate::tumble::register(&mut engine, &world);
        crate::soft::register(&mut engine, &world);
        crate::doodle::register(&mut engine, &world);
        crate::kit::chess::register(&mut engine, &world);
        crate::crates::register(&mut engine, &world);
        crate::letters::register(&mut engine, &world);
        crate::kit::sums::register(&mut engine);
        crate::kit::parking::register(&mut engine);
        // (Rhai's own takes text for a function's name, and calls it on each item when the script has a function of that name)
        let find = |list: &Array, text: &str| list.iter().position(|item| item.read_lock::<ImmutableString>().is_some_and(|item| item.as_str() == text)).map_or(-1, |at| at as INT);
        engine.register_fn("index_of", move |list: &mut Array, text: &str| find(list, text));
        *world.level.borrow_mut() = from_json(level);
        let known = Rc::clone(&world);
        engine.register_fn("level", move || known.level.borrow().clone());
        // (The word list is only for a puzzle maker)
        let (known, of, list) = (Rc::clone(&world), data.clone(), if data.maker.is_empty() { String::new() } else { words.to_string() });
        engine.register_fn("demo_level", move |level: INT| known.demo_level(&of, &list, level));
        let known = Rc::clone(&world);
        engine.register_fn("puzzle", move || known.puzzle.borrow().clone());
        let settings = from_json(&Value::Object(data.settings.clone())).cast::<Map>();
        engine.register_fn("setting", move |name: &str| {
            settings.get(name).cloned().ok_or_else(|| Failure::from(format!("There is no setting named {name}")))
        });
        let content = Rc::new(from_json(&Value::Object(data.content.clone())).cast::<Map>());
        let all = Rc::clone(&content);
        engine.register_fn("content", move |name: &str| {
            all.get(name).cloned().ok_or_else(|| Failure::from(format!("There is no content named {name}")))
        });
        // One part of it. `content("goods")["milk"]` copies all the goods first, which adds up when it's asked for all the time
        let parts = Rc::clone(&content);
        engine.register_fn("content", move |name: &str, part: &str| part_of(&parts, name, |whole| Some(whole.read_lock::<Map>()?.get(part).cloned().unwrap_or(Dynamic::UNIT))));
        let parts = Rc::clone(&content);
        engine.register_fn("content", move |name: &str, part: INT| part_of(&parts, name, |whole| whole.read_lock::<Array>()?.get(usize::try_from(part).ok()?).cloned()));
        let high = FLOAT::from(data.height);
        engine.register_fn("view_height", move || high);
        let known = Rc::clone(&world);
        engine.register_fn("spare", move || -> Array { known.spare.get().iter().map(|&v| Dynamic::from_float(v.into())).collect() });
        let known = Rc::clone(&world);
        engine.register_fn("is_sideways", move || known.fold.borrow().is_some());
        let known = Rc::clone(&world);
        engine.register_fn("shown_part", move |part: INT| -> Dynamic {
            let shown = usize::try_from(part).ok().and_then(|part| known.fold.borrow().as_ref()?.shown(part));
            shown.map_or(Dynamic::UNIT, |sides| sides.iter().map(|&v| Dynamic::from_float(v.into())).collect::<Array>().into())
        });
        let w1 = Rc::clone(&world);
        engine.register_fn("carried", move |on: bool| {
            let (at, mut runs) = (w1.items.borrow().len(), w1.runs.borrow_mut());
            // (What a demo's script carries by itself is wherever that says)
            if on && !w1.drag.borrow().is_unit() {
                runs.push((at, usize::MAX, Some(w1.carrier.get())));
            } else if let Some(run) = runs.last_mut().filter(|run| run.1 == usize::MAX) {
                run.1 = at;
            }
        });
        let ast = Self::read(&engine, source)?;
        // (Rhai keeps each short text a script makes, and once it has 1,024 it goes through them all for every new one. It
        // only saves memory, so it's just for reading scripts)
        engine.set_max_strings_interned(0);
        let stages = source.contains("\"fresh\"");
        let functions = ast.iter_functions().map(|f| f.name.to_string()).collect();
        Ok(Self { engine, ast, functions, world, stages })
    }

    /// A game's script with the shared ones, ready to run. Every engine here has the same functions, so what one read suits
    /// the next.
    fn read(engine: &Engine, source: &str) -> Result<AST, String> {
        if let Some(ast) = LAST_AST.with_borrow(|last| last.as_ref().filter(|(text, _)| text == source).map(|(_, ast)| ast.clone())) {
            return Ok(ast);
        }
        // (The game's own functions take the place of shared ones of the same name)
        let own = engine.compile(source).map_err(|e| format!("The script has a mistake: {e}"))?;
        let ast = SHARED_AST.with(|kept| -> Result<AST, String> {
            if kept.get().is_none() {
                let _ = kept.set(engine.compile(SHARED).map_err(|e| format!("The shared script has a mistake: {e}"))?);
            }
            Ok(kept.get().map_or_else(|| own.clone(), |shared| shared.merge(&own)))
        })?;
        LAST_AST.set(Some((source.to_string(), ast.clone())));
        Ok(ast)
    }

    fn drawing(engine: &mut Engine, world: &Rc<World>) {
        type D = Dynamic;
        for (name, kind, plain) in
            [("rect", Kind::Rect, false), ("plain_rect", Kind::Rect, true)]
        {
            let w1 = world.clone();
            engine.register_fn(name, move |x: D, y: D, w: D, h: D, round: D, fill: &str| w1.shape(kind, plain, nums([x, y, w, h, round])?, 0.0, fill));
            let w1 = world.clone();
            engine.register_fn(name, move |x: D, y: D, w: D, h: D, fill: &str| w1.shape(kind, plain, nums([x, y, w, h, D::from_int(0)])?, 0.0, fill));
            let w1 = world.clone();
            engine.register_fn(name, move |x: D, y: D, w: D, h: D, round: D, fill: &str, degrees: D| {
                let [x, y, w, h, round, degrees] = nums([x, y, w, h, round, degrees])?;
                w1.add(Item::Shape(Shape { kind, x, y, w, h, round, plain, angle: degrees.to_radians(), color: w1.color(fill)?, ..Shape::default() }))
            });
        }
        for (name, kind, plain) in [
            ("oval", Kind::Oval, false),
            ("plain_oval", Kind::Oval, true),
            ("triangle", Kind::Triangle, false),
            ("plain_triangle", Kind::Triangle, true),
        ] {
            let w1 = world.clone();
            engine.register_fn(name, move |x: D, y: D, w: D, h: D, fill: &str| w1.shape(kind, plain, nums([x, y, w, h, D::from_int(0)])?, 0.0, fill));
        }
        let w1 = world.clone();
        engine.register_fn("frame", move |x: D, y: D, w: D, h: D, round: D, line: D, fill: &str| w1.shape(Kind::Rect, true, nums([x, y, w, h, round])?, num(&line)?, fill));
        let w1 = world.clone();
        engine.register_fn("tray", move |x: D, y: D, w: D, h: D, floor: &str, rim: &str| {
            let place = nums([x, y, w, h])?;
            w1.floor(place, floor)?;
            w1.rim(place, rim)
        });
        for (name, plain) in [("sign", false), ("plain_sign", true)] {
            let w1 = world.clone();
            engine.register_fn(name, move |sign: &str, x: D, y: D, w: D, h: D, fill: &str| w1.sign(sign, plain, nums([x, y, w, h, D::from_int(0)])?, fill));
            let w1 = world.clone();
            engine.register_fn(name, move |sign: &str, x: D, y: D, w: D, h: D, fill: &str, degrees: D| w1.sign(sign, plain, nums([x, y, w, h, degrees])?, fill));
        }
        let w1 = world.clone();
        engine.register_fn("pool", move |x: D, y: D, w: D, h: D, round: D, fill: &str| w1.shape(Kind::Pool, false, nums([x, y, w, h, round])?, 0.0, fill));
        let w1 = world.clone();
        engine.register_fn("earth", move |rows: &mut Array, map: Map| w1.earth(rows, &map));
        let w1 = world.clone();
        engine.register_fn("art_piece", move |x: D, y: D, w: D, h: D, part: Array, sides: Array| {
            let [x, y, w, h] = nums([x, y, w, h])?;
            let part: [D; 4] = part.try_into().map_err(|_| Failure::from("The part of the art is [left, top, width, height]"))?;
            let sides: [D; 4] = sides.try_into().map_err(|_| Failure::from("The sides are [top, right, bottom, left]"))?;
            let sides = nums(sides)?.iter().rev().fold(0.0, |sum, side| sum * 3.0 + if *side > 0.5 { 1.0 } else if *side < -0.5 { 2.0 } else { 0.0 });
            // (With room around it for its tabs)
            w1.add(Item::Shape(Shape { kind: Kind::Piece, x: x - w / 4.0, y: y - h / 4.0, w: w * 1.5, h: h * 1.5, round: sides, color: nums(part)?, ..Shape::default() }))
        });
        let w1 = world.clone();
        engine.register_fn("tube", move |points: Array, wide: D, fill: &str| {
            let (wide, fill) = (num(&wide)?, w1.color(fill)?);
            w1.tube(&along(points)?, wide, [fill; 2], wide * 0.8)
        });
        let w1 = world.clone();
        engine.register_fn("tube", move |points: Array, wide: D, fill: &str, to: &str| {
            let wide = num(&wide)?;
            w1.tube(&along(points)?, wide, [w1.color(fill)?, w1.color(to)?], wide * 0.8)
        });
        let w1 = world.clone();
        engine.register_fn("tube", move |points: Array, wide: D, fill: &str, to: &str, bend: D| w1.tube(&along(points)?, num(&wide)?, [w1.color(fill)?, w1.color(to)?], num(&bend)?));
        let w1 = world.clone();
        engine.register_fn("ring", move |x: D, y: D, w: D, h: D, line: D, fill: &str| w1.shape(Kind::Oval, true, nums([x, y, w, h, D::from_int(0)])?, num(&line)?, fill));
        let w1 = world.clone();
        engine.register_fn("line", move |x1: D, y1: D, x2: D, y2: D, wide: D, fill: &str| {
            let [x1, y1, x2, y2, wide] = nums([x1, y1, x2, y2, wide])?;
            w1.flat_line([x1, y1], [x2, y2], wide, fill)
        });
        for (name, align) in [("text", Align::Center), ("text_left", Align::Left), ("text_right", Align::Right)] {
            let w1 = world.clone();
            engine.register_fn(name, move |text: D, x: D, y: D, size: D, fill: &str| w1.text(&text.to_string(), nums([x, y, size])?, align, [0.0; 2], fill));
            let w1 = world.clone();
            engine.register_fn(name, move |text: D, x: D, y: D, size: D, fill: &str, degrees: D| w1.turned_text(&text.to_string(), nums([x, y, size])?, align, [0.0; 2], fill, num(&degrees)?));
        }
        let w1 = world.clone();
        engine.register_fn("text_box", move |text: D, x: D, y: D, w: D, h: D, size: D, fill: &str| {
            let [x, y, w, h, size] = nums([x, y, w, h, size])?;
            w1.text(&text.to_string(), [x + w / 2.0, y + h / 2.0, size], Align::Center, [w, h], fill)
        });
        let w1 = world.clone();
        engine.register_fn("picture", move |name: &str, x: D, y: D, w: D, h: D| w1.picture(name, nums([x, y, w, h])?, "#000000", 0.0));
        let w1 = world.clone();
        engine.register_fn("picture", move |name: &str, x: D, y: D, w: D, h: D, tint: &str| w1.picture(name, nums([x, y, w, h])?, tint, 0.0));
        let w1 = world.clone();
        engine.register_fn("picture", move |name: &str, x: D, y: D, w: D, h: D, tint: &str, angle: D| w1.picture(name, nums([x, y, w, h])?, tint, num(&angle)?));
        let w1 = world.clone();
        engine.register_fn("picture_within", move |name: &str, place: Array, tint: &str, inside: Array| {
            let four = |list: &Array| match &list[..] { [a, b, c, d] => nums([a.clone(), b.clone(), c.clone(), d.clone()]), _ => Err("A place is [x, y, w, h]".into()) };
            w1.picture_within(name, four(&place)?, tint, four(&inside)?)
        });
        let w1 = world.clone();
        engine.register_fn("goo", move |map: Map| w1.goo(&map));
        let w1 = world.clone();
        engine.register_fn("speech", move |map: Map| w1.speech(&map));
        let w1 = world.clone();
        engine.register_fn("level_map", move |map: Map| w1.level_map(&map));
        engine.register_fn("map_places", |count: INT, x: D, y: D, w: D, h: D| {
            let [x, y, w, h] = nums([x, y, w, h])?;
            Made::Ok(winding(count.clamp(0, 200) as usize, [x, y, w, h]).into_iter().map(|p| Dynamic::from_array(p.map(|v| Dynamic::from_float(v.into())).to_vec())).collect::<Array>())
        });
        let w1 = world.clone();
        engine.register_fn("playing_card", move |card: INT, x: D, y: D, w: D, h: D| cards::face(&w1, card, nums([x, y, w, h])?));
        let w1 = world.clone();
        engine.register_fn("card_back", move |x: D, y: D, w: D, h: D| cards::back(&w1, nums([x, y, w, h])?));
        let w1 = world.clone();
        engine.register_fn("move_card", move |card: INT, x: D, y: D, w: D, h: D| {
            let [x, y, w, h] = nums([x, y, w, h])?;
            cards::go(&w1, card, [x, y, w, h], [x, y])
        });
        let w1 = world.clone();
        engine.register_fn("move_card", move |card: INT, x: D, y: D, w: D, h: D, from_x: D, from_y: D| cards::go(&w1, card, nums([x, y, w, h])?, nums([from_x, from_y])?));
        let w1 = world.clone();
        engine.register_fn("hold_card", move |card: INT, x: D, y: D, w: D, h: D| cards::hold(&w1, card, nums([x, y, w, h])?));
        for (name, kind) in [("dent", Kind::Rect), ("dent_oval", Kind::Oval)] {
            let w1 = world.clone();
            engine.register_fn(name, move |x: D, y: D, w: D, h: D, round: D, fill: &str| {
                let [x, y, w, h, round] = nums([x, y, w, h, round])?;
                w1.add(Item::Shape(Shape { kind, x, y, w, h, round, sunk: true, color: w1.color(fill)?, ..Shape::default() }))
            });
        }
        engine.register_fn("card_name", cards::name);
        let w1 = world.clone();
        engine.register_fn("mix", move |a: &str, b: &str, part: D| {
            let (a, b, t) = (w1.color(a)?, w1.color(b)?, num(&part)?.clamp(0.0, 1.0));
            Made::Ok(hex(std::array::from_fn(|i| a[i] + (b[i] - a[i]) * t)))
        });
        let w1 = world.clone();
        engine.register_fn("has_color", move |name: &str| w1.colors.contains_key(name));
        let w1 = world.clone();
        engine.register_fn("fade", move |name: &str, part: D| {
            let [r, g, b, a] = w1.color(name)?;
            Made::Ok(hex([r, g, b, a * num(&part)?]))
        });
    }

    fn effects(engine: &mut Engine, world: &Rc<World>) {
        type D = Dynamic;
        let w1 = world.clone();
        engine.register_fn("glide", move |key: D, to: D| Made::Ok(FLOAT::from(w1.effects.borrow_mut().glide(&key.to_string(), num(&to)?))));
        let w1 = world.clone();
        engine.register_fn("glide_from", move |key: D, at: D| Made::Ok(FLOAT::from(w1.effects.borrow_mut().place(&key.to_string(), num(&at)?))));
        let w1 = world.clone();
        engine.register_fn("changed", move |key: D, value: D| FLOAT::from(w1.effects.borrow_mut().changed(&key.to_string(), value.to_string())));
        let w1 = world.clone();
        engine.register_fn("grow", move |key: D| FLOAT::from(w1.effects.borrow_mut().grow(&key.to_string())));
        let w1 = world.clone();
        let (wl, wm) = (world.clone(), world.clone());
        engine.register_fn("line_begins", move || wl.line.set(Some(wl.passed.get())));
        engine.register_fn("line_lasted", move || wm.line.get().map_or(60.0, |began| wm.passed.get() - began));
        engine.register_fn("wave", move |speed: D, start: D| Made::Ok(FLOAT::from(w1.effects.borrow_mut().wave(num(&speed)?, num(&start)?))));
        let w1 = world.clone();
        engine.register_fn("burst", move |x: D, y: D, fill: &str, count: INT| {
            let ([x, y], color) = (nums([x, y])?, w1.color(fill)?);
            w1.effects.borrow_mut().burst(x, y, color, count.clamp(0, 60) as usize);
            Made::Ok(())
        });
        let w1 = world.clone();
        engine.register_fn("rise", move |text: D, x: D, y: D, size: D, fill: &str| {
            let ([x, y, size], color) = (nums([x, y, size])?, w1.color(fill)?);
            w1.effects.borrow_mut().rise(Text { text: text.to_string(), x, y, size, align: Align::Center, color, max_w: 0.0, max_h: 0.0, angle: 0.0 });
            Made::Ok(())
        });
        let w1 = world.clone();
        engine.register_fn("shake", move |much: D| {
            w1.effects.borrow_mut().shake(num(&much)?);
            Made::Ok(())
        });
        let w1 = world.clone();
        engine.register_fn("lift", move |far: D| {
            w1.lift.set(num(&far)?.clamp(0.0, 0.1));
            Made::Ok(())
        });
        let w1 = world.clone();
        engine.register_fn("glow", move |x: D, y: D, w: D, h: D, soft: D, fill: &str| {
            let [x, y, w, h, soft] = nums([x, y, w, h, soft])?;
            w1.add(Item::Shape(Shape { x, y, w, h, round: w.min(h) / 2.0, soft: soft.clamp(0.0, 0.3), plain: true, color: w1.color(fill)?, ..Shape::default() }))
        });
    }

    fn solids(engine: &mut Engine, world: &Rc<World>) {
        type D = Dynamic;
        for (name, form) in [("block", Form::Block), ("ball", Form::Ball), ("can", Form::Can), ("star", Form::Star), ("fish", Form::Fish), ("stalk", Form::Stalk)] {
            let w1 = world.clone();
            // (Long names, since games have functions named block and ball)
            engine.register_fn(format!("solid_{name}"), move |map: Map| w1.solid(form, &map));
        }
        let w1 = world.clone();
        engine.register_fn("solid_fall", move |map: Map| w1.fall(&map));
        let w1 = world.clone();
        engine.register_fn("solid_goo", move |map: Map| w1.solid_goo(&map));
        let w1 = world.clone();
        engine.register_fn("model", move |name: &str| w1.model(name, 0));
        let w1 = world.clone();
        engine.register_fn("model", move |name: &str, version: INT| w1.model(name, version));
        let w1 = world.clone();
        engine.register_fn("end_model", move || w1.end_model());
        let w1 = world.clone();
        engine.register_fn("solid_model", move |name: &str, map: Map| w1.solid_model(name, &map));
        let w1 = world.clone();
        engine.register_fn("has_fans", move |name: &str| w1.fans.borrow().contains_key(name) && !w1.is_outdated("fans", name));
        let w1 = world.clone();
        engine.register_fn("make_fans", move |name: &str| w1.make_fans(name));
        let w1 = world.clone();
        engine.register_fn("add_fan", move |name: &str, map: Map| w1.add_fan(name, &map));
        let w1 = world.clone();
        engine.register_fn("solid_fans", move |name: &str, map: Map| w1.solid_fans(name, &map));
        let w1 = world.clone();
        engine.register_fn("solid_tree", move |map: Map| w1.solid_tree(&map));
        for (name, flat) in [("camera", false), ("camera_flat", true)] {
            let w1 = world.clone();
            engine.register_fn(name, move |x: D, y: D, z: D, to_x: D, to_y: D, to_z: D, much: D| {
                let [x, y, z, a, b, c, much] = nums([x, y, z, to_x, to_y, to_z, much])?;
                if much <= 0.0 || (x, y, z) == (a, b, c) || (!flat && much > 150.0) {
                    return Err(Failure::from("The camera needs a place, another to look at, and how much it sees"));
                }
                let (angle, wide) = if flat { (0.0, much) } else { (much, 0.0) };
                w1.camera.set(Some(Camera { from: [x, y, z], to: [a, b, c], angle, wide, up: UPRIGHT }));
                Ok(())
            });
        }
        let w1 = world.clone();
        engine.register_fn("camera_up", move |x: D, y: D, z: D| {
            w1.camera.set(Some(Camera { up: nums([x, y, z])?, ..w1.seen_by()? }));
            Made::Ok(())
        });
        let w1 = world.clone();
        engine.register_fn("haze", move |color: &str, near: D, far: D| {
            let [near, far] = nums([near, far])?;
            if near < 0.0 || far <= near {
                return Err(Failure::from("Haze needs how far away it starts, and a larger number for where it hides everything"));
            }
            w1.air.set(Air { haze: Some((w1.color(color)?, near, far)), ..w1.air.get() });
            Ok(())
        });
        let w1 = world.clone();
        engine.register_fn("sky", move |top: &str, low: &str| {
            w1.air.set(Air { sky: Some((w1.color(top)?, w1.color(low)?)), space: false, ..w1.air.get() });
            Made::Ok(())
        });
        let w1 = world.clone();
        engine.register_fn("no_shadows", move || w1.air.set(Air { held_up: Some(w1.solids.borrow().len()), ..w1.air.get() }));
        let w1 = world.clone();
        engine.register_fn("space", move |dark: &str, dust: &str| {
            w1.air.set(Air { sky: Some((w1.color(dark)?, w1.color(dust)?)), space: true, ..w1.air.get() });
            Made::Ok(())
        });
        let w1 = world.clone();
        engine.register_fn("sunlight", move |x: D, y: D, z: D, bright: D| {
            let [x, y, z, bright] = nums([x, y, z, bright])?;
            w1.air.set(Air { sun: Some((unit([x, y, z]), bright.clamp(0.0, 1.0))), ..w1.air.get() });
            Made::Ok(())
        });
        let w1 = world.clone();
        engine.register_fn("solid_planet", move |map: Map| w1.planet(&map));
        let w1 = world.clone();
        engine.register_fn("bend", move |right: D, up: D| {
            w1.air.set(Air { bend: nums([right, up])?, ..w1.air.get() });
            Made::Ok(())
        });
        let w1 = world.clone();
        engine.register_fn("on_screen", move |x: D, y: D, z: D| {
            let camera = w1.seen_by()?;
            let Some([x, y, far]) = camera.place(w1.air.get().bent(&camera, nums([x, y, z])?), w1.height) else { return Made::Ok(D::UNIT) };
            // (With the parts side by side, where that is in the view the script draws in)
            let [x, y] = w1.fold.borrow().as_ref().map_or([x, y], |fold| fold.past(fold.part_under([x, y]), [x, y]));
            Ok([("x", x), ("y", y), ("far", far)].into_iter().map(|(name, v)| (name.into(), D::from_float(v.into()))).collect::<Map>().into())
        });
        let w1 = world.clone();
        engine.register_fn("on_ground", move |x: D, y: D, level: D| {
            let [x, y, level] = nums([x, y, level])?;
            let [x, y] = w1.fold.borrow().as_ref().map_or([x, y], |fold| fold.out_of(fold.part_at([x, y]), [x, y]));
            let Some([x, _, z]) = w1.seen_by()?.ground(x, y, w1.height, level) else { return Made::Ok(D::UNIT) };
            Ok([("x", x), ("z", z)].into_iter().map(|(name, v)| (name.into(), D::from_float(v.into()))).collect::<Map>().into())
        });
    }

    fn helpers(engine: &mut Engine, world: &Rc<World>) {
        type D = Dynamic;
        let w1 = world.clone();
        engine.register_fn("sound", move |name: &str| {
            let mut sounds = w1.sounds.borrow_mut();
            if sounds.len() < 8 {
                sounds.push(name.to_string());
            }
        });
        let w1 = world.clone();
        engine.register_fn("play_notes", move |now: D, list: Array| w1.music.borrow_mut().get_or_insert_default().add(&now, &list));
        let w1 = world.clone();
        engine.register_fn("music", move |name: &str, value: D| w1.set_moment(name, num(&value)?));
        let w1 = world.clone();
        let w = world.clone();
        engine.register_fn("demo", move || w.demo.get());
        // (What the player has open, noted from their own state before a demo opens games of its own)
        let w = world.clone();
        engine.register_fn("demo_hold", move |what: Array| *w.held_back.borrow_mut() = what);
        let w = world.clone();
        engine.register_fn("demo_held", move || w.held_back.borrow().clone());
        engine.register_fn("held", move |key: &str| w1.held.borrow().contains(key));
        let w1 = world.clone();
        engine.register_fn("pressing", move |id: &str| w1.pressing.borrow().iter().any(|p| p == id));
        let w1 = world.clone();
        engine.register_fn("aimed", move || -> D {
            let map: Map = match &*w1.aimed.borrow() {
                Some(crate::input::Focus::Cell(row, col)) => [("row", *row), ("col", *col)].into_iter().map(|(name, v)| (name.into(), D::from_int(v as INT))).collect(),
                Some(crate::input::Focus::Spot(id)) => [("id".into(), D::from(id.clone()))].into_iter().collect(),
                None => return D::UNIT,
            };
            map.into()
        });
        let w1 = world.clone();
        engine.register_fn("fingers", move || -> Array {
            let one = |&(finger, at, from): &(u32, (f32, f32), (f32, f32))| {
                let mut map: Map = [("x", at.0), ("y", at.1), ("from_x", from.0), ("from_y", from.1)].into_iter().map(|(name, v)| (name.into(), D::from_float(v.into()))).collect();
                map.insert("id".into(), D::from_int(finger.into()));
                map.into()
            };
            w1.fingers.borrow().iter().map(one).collect()
        });
        let w1 = world.clone();
        engine.register_fn("clock", move || w1.clock.get());
        let w1 = world.clone();
        engine.register_fn("today", move || if w1.today.get() == 0 { w1.clock.get().div_euclid(86400) } else { w1.today.get() });
        engine.register_fn("date_of", date_of);
        // Whole numbers work wherever others do, since a saved 3.0 can come back as 3.
        for (name, does) in [("sin", f64::sin as fn(f64) -> f64), ("cos", f64::cos), ("sqrt", f64::sqrt), ("floor", f64::floor), ("ceiling", f64::ceil), ("round", f64::round)] {
            engine.register_fn(name, move |v: INT| does(v as f64));
        }
        engine.register_fn("atan", |x: INT, y: INT| (x as f64).atan2(y as f64));
        engine.register_fn("atan", |x: INT, y: f64| (x as f64).atan2(y));
        engine.register_fn("atan", |x: f64, y: INT| x.atan2(y as f64));
        engine.register_fn("physics", |things: Array, pull: D, seconds: D| physics_on(things, pull, seconds, Vec::new()));
        // The same on a map, as rows of numbers or letters. A 0, a dot, or a space is open, and the rest is solid.
        engine.register_fn("physics", |things: Array, pull: D, seconds: D, rows: Array, size: D| -> Made<Array> {
            physics_on(things, pull, seconds, physics::ground(&blocks(rows), f64::from(num(&size)?)))
        });
        let w1 = world.clone();
        engine.register_fn("drag", move || w1.drag.borrow().clone());
        let w1 = world.clone();
        engine.register_fn("cell", move |row: D, col: D| Made::Ok(place_map(w1.cell(num(&row)?, num(&col)?))));
        let w1 = world.clone();
        engine.register_fn("try_level", move |context: NativeCallContext, number: INT| w1.try_level(number, |plan| context.call_fn("make", (plan,))));
        let w1 = world.clone();
        engine.register_fn("make_level", move |context: NativeCallContext, number: INT| w1.level(number, None, |plan| context.call_fn("make", (plan,))));
        let w1 = world.clone();
        engine.register_fn("make_level", move |context: NativeCallContext, number: INT, seed: INT| w1.level(number, Some(seed), |plan| context.call_fn("make", (plan,))));
        let w1 = world.clone();
        engine.register_fn("first_level", move || w1.recipe.as_ref().map_or(1, |r| INT::from(r.start.max(1))));
        // The squares of a map from one number to another, as the fewest long strips across and down
        engine.register_fn("stretches", |rows: Array, least: D, most: D| -> Made<Array> {
            let [least, most] = nums([least, most])?;
            let mut on = Vec::with_capacity(rows.len());
            for row in rows {
                let row = row.into_array().map_err(|_| Failure::from("stretches needs rows of numbers"))?;
                on.push(row.iter().map(|v| num(v).map(|n| (least..=most).contains(&n))).collect::<Made<Vec<bool>>>()?);
            }
            Ok(stretches(&on).into_iter().map(|strip| D::from(strip.map(|n| D::from_int(n as INT)).to_vec())).collect())
        });
        let w1 = world.clone();
        engine.register_fn("draw_stretches", move |list: Array, x: D, y: D, size: D, grow: D, round: D, fill: &str| {
            let ([x, y, size, grow, round], color) = (nums([x, y, size, grow, round])?, w1.color(fill)?);
            for strip in list {
                let strip = strip.into_array().ok().and_then(|s| <[D; 4]>::try_from(s).ok()).ok_or_else(|| Failure::from("draw_stretches needs what stretches gave"))?;
                let [col, row, wide, high] = nums(strip)?;
                w1.add(Item::Shape(Shape { kind: Kind::Rect, plain: true, earthy: Some(y), x: x + (col - grow) * size, y: y + (row - grow) * size, w: (wide + grow * 2.0) * size, h: (high + grow * 2.0) * size, round: round * size, color, ..Shape::default() }))?;
            }
            Made::Ok(())
        });
        // The shortest way between two squares, by steps up, down, and to the sides, or [] when there's none.
        engine.register_fn("route", |rows: Array, from: Array, to: Array| -> Made<Array> {
            let blocked = blocks(rows);
            let square = |at: Array| -> Made<(usize, usize)> {
                let at = <[D; 2]>::try_from(at).map_err(|_| Failure::from("A square is [row, col]"))?;
                let [row, col] = nums(at)?;
                Ok((row.max(0.0) as usize, col.max(0.0) as usize))
            };
            let way = route(&blocked, square(from)?, square(to)?);
            Ok(way.into_iter().map(|(r, c)| D::from(vec![D::from_int(r as INT), D::from_int(c as INT)])).collect())
        });
        let w1 = world.clone();
        engine.register_fn("random", move |below: INT| {
            if below < 1 {
                return Err(Failure::from("random needs a number above 0"));
            }
            Ok(w1.random.borrow_mut().as_mut().map_or(0, |r| r.below(below as usize) as INT))
        });
        let w1 = world.clone();
        engine.register_fn("random", move || w1.random.borrow_mut().as_mut().map_or(0.0, Random::part));
        let w1 = world.clone();
        engine.register_fn("shuffled", move |mut items: Array| {
            if let Some(random) = w1.random.borrow_mut().as_mut() {
                random.shuffle(&mut items);
            }
            items
        });
        // (The same order every time for the same number, such as for a deal that's known to be winnable)
        engine.register_fn("shuffled", |mut items: Array, number: INT| {
            Random::new(number as u64).shuffle(&mut items);
            items
        });
        let w1 = world.clone();
        engine.register_fn("deck", move || {
            let mut cards: Array = (0..52).map(D::from_int).collect();
            if let Some(random) = w1.random.borrow_mut().as_mut() {
                random.shuffle(&mut cards);
            }
            cards
        });
        let w1 = world.clone();
        engine.register_fn("is_word", move |word: &str| w1.words.contains(&word.to_lowercase()));
        engine.register_fn("table", |rows: INT, cols: INT, value: D| {
            if !(0..=100).contains(&rows) || !(0..=100).contains(&cols) {
                return Err(Failure::from("A table has 100 rows and columns at most"));
            }
            Ok((0..rows).map(|_| D::from(vec![value.clone(); cols as usize])).collect::<Array>())
        });
        let w1 = world.clone();
        engine.register_fn("grid_lines", move || w1.grid_lines());
        engine.register_fn("distance", |x1: D, y1: D, x2: D, y2: D| {
            let [x1, y1, x2, y2] = nums([x1, y1, x2, y2])?;
            Made::Ok(FLOAT::from((x2 - x1).hypot(y2 - y1)))
        });
        // Whether two boxes touch. Each is anything with x, y, w, and h.
        engine.register_fn("overlap", |a: Map, b: Map| {
            let side = |m: &Map, name: &str| m.get(name).map_or_else(|| Err(Failure::from(format!("A box needs {name}"))), num);
            let (ax, ay, aw, ah) = (side(&a, "x")?, side(&a, "y")?, side(&a, "w")?, side(&a, "h")?);
            let (bx, by, bw, bh) = (side(&b, "x")?, side(&b, "y")?, side(&b, "w")?, side(&b, "h")?);
            Made::Ok(ax < bx + bw && bx < ax + aw && ay < by + bh && by < ay + ah)
        });
        engine.register_fn("limit", |v: D, low: D, high: D| -> Made<D> {
            if let (Ok(v), Ok(low), Ok(high)) = (v.as_int(), low.as_int(), high.as_int()) {
                return Ok(v.max(low).min(high).into());
            }
            let float = |v: &D| v.as_float().or_else(|_| v.as_int().map(|v| v as FLOAT)).map_err(|k| Failure::from(format!("A number was expected, not {k}")));
            Ok(float(&v)?.max(float(&low)?).min(float(&high)?).into())
        });
        // Rules for board games, and a computer player that looks ahead.
        engine.register_fn("moves", |rules: &str, board: Array, player: INT| {
            Made::Ok(boards::moves(rules, &boards::read(&board)?, player as i8)?.iter().map(boards::Move::to_map).collect::<Array>())
        });
        engine.register_fn("play_move", |rules: &str, board: Array, step: Map, player: INT| {
            let mut board = boards::read(&board)?;
            boards::play(rules, &mut board, &boards::Move::read(&step)?, player as i8)?;
            Made::Ok(boards::write(&board))
        });
        let w1 = world.clone();
        engine.register_fn("best_move", move |rules: &str, board: Array, player: INT, ahead: INT| {
            let mut random = w1.random.borrow_mut();
            let random = random.get_or_insert_with(|| Random::new(1));
            let best = boards::best(rules, &boards::read(&board)?, player as i8, ahead.clamp(1, 8) as u32, random)?;
            Made::Ok(best.map_or(D::UNIT, |step| step.to_map()))
        });
        // The same, one move at a time, so that no frame waits for all of them: `so_far` is () at first and then what this gave
        // last. Once `done` is true, `best` has the move, or () when there is none.
        let w1 = world.clone();
        engine.register_fn("weigh_moves", move |rules: &str, board: Array, player: INT, ahead: INT, so_far: D| {
            let board = boards::read(&board)?;
            let turns = boards::choices(rules, &board, player as i8)?;
            let mut so_far = so_far.try_cast::<Map>().unwrap_or_else(|| {
                let mut order: Vec<INT> = (0..turns.len() as INT).collect();
                w1.random.borrow_mut().get_or_insert_with(|| Random::new(1)).shuffle(&mut order);
                Map::from([("left".into(), order.into_iter().map(D::from_int).collect::<Array>().into())])
            });
            let mut left = so_far.remove("left").and_then(|left| left.try_cast::<Array>()).unwrap_or_default();
            if let Some(turn) = left.pop().and_then(|at| at.as_int().ok()).and_then(|at| turns.get(at as usize)) {
                let low = so_far.get("worth").and_then(|worth| worth.as_int().ok()).map(|worth| worth as i32);
                if let Some(value) = boards::better(rules, &board, player as i8, ahead.clamp(1, 8) as u32, turn, low)? {
                    so_far.insert("worth".into(), INT::from(value).into());
                    so_far.insert("best".into(), turn.to_map());
                }
            }
            so_far.insert("done".into(), left.is_empty().into());
            so_far.insert("left".into(), left.into());
            Made::Ok(D::from(so_far))
        });
        // For any game of making lines, however long.
        engine.register_fn("line_worth", |board: Array, count: INT, player: INT| {
            Made::Ok(INT::from(boards::line_worth(&boards::read(&board)?, count.clamp(2, 10) as usize, player as i8)))
        });
        engine.register_fn("line_places", |board: Array, count: INT, player: INT, most: INT| {
            let places = boards::line_places(&boards::read(&board)?, count.clamp(2, 10) as usize, player as i8);
            let list = places.into_iter().take(most.clamp(1, 400) as usize);
            Made::Ok(list.map(|((r, c), makes, stops)| D::from([r as INT, c as INT, makes.into(), stops.into()].map(D::from_int).to_vec())).collect::<Array>())
        });
        engine.register_fn("winning_line", |board: Array, count: INT| {
            let line = boards::winning_line(&boards::read(&board)?, count.clamp(2, 10) as usize);
            Made::Ok(line.map_or_else(Array::new, |cells| cells.into_iter().map(|(r, c)| boards::at_map(r, c)).collect()))
        });
    }

    pub fn has(&self, function: &str) -> bool {
        self.functions.contains(function)
    }

    /// Calls one of the script's functions, whose `this` is the game's state.
    pub fn call(&self, function: &str, state: &mut Dynamic, args: Vec<Dynamic>) -> Result<Dynamic, String> {
        let options = CallFnOptions::new().eval_ast(false).bind_this_ptr(state);
        self.engine
            .call_fn_with_options(options, &mut Scope::new(), &self.ast, function, args)
            .map_err(|e| format!("The script stopped in {function}: {e}"))
    }
}

/// Which squares of some rows are solid. Each row is a list, with 0, false, or () for open, or text, with a dot, space, or 0.
pub(crate) fn blocks(rows: Array) -> Vec<Vec<bool>> {
    rows.into_iter().map(|row| match row.try_cast_result::<Array>() {
        Ok(row) => row.iter().map(|c| !(c.as_int() == Ok(0) || c.as_bool() == Ok(false) || c.is_unit())).collect(),
        Err(row) => row.to_string().chars().map(|c| c != '.' && c != ' ' && c != '0').collect(),
    }).collect()
}

/// Every run of true squares across, and every one down that's longer than a square, as [col, row, wide, high]. Drawn as
/// boxes with round ends, they make one smooth shape.
fn stretches(on: &[Vec<bool>]) -> Vec<[usize; 4]> {
    let mut list = Vec::new();
    let wide = on.iter().map(Vec::len).max().unwrap_or(0);
    let is = |x: usize, y: usize| on.get(y).and_then(|row| row.get(x)).copied().unwrap_or(false);
    let mut open = vec![None; wide];
    for y in 0..=on.len() {
        let mut from = None;
        for (x, top) in open.iter_mut().enumerate() {
            if is(x, y) {
                from.get_or_insert(x);
                top.get_or_insert(y);
                continue;
            }
            if let Some(from) = from.take() {
                list.push([from, y, x - from, 1]);
            }
            if let Some(top) = top.take().filter(|top| y - top > 1) {
                list.push([x, top, 1, y - top]);
            }
        }
        if let Some(from) = from {
            list.push([from, y, wide - from, 1]);
        }
    }
    list
}

/// The shortest way over open squares. Where it starts and ends can be solid themselves.
fn route(blocked: &[Vec<bool>], from: (usize, usize), to: (usize, usize)) -> Vec<(usize, usize)> {
    let there = |(r, c): (usize, usize)| blocked.get(r).is_some_and(|row| c < row.len());
    if !there(from) || !there(to) {
        return Vec::new();
    }
    let mut came: BTreeMap<(usize, usize), (usize, usize)> = BTreeMap::from([(to, to)]);
    let mut next = VecDeque::from([to]);
    while let Some(at) = next.pop_front() {
        if at == from {
            let mut way = vec![at];
            while way[way.len() - 1] != to {
                way.push(came[&way[way.len() - 1]]);
            }
            return way;
        }
        for step in [(at.0.wrapping_sub(1), at.1), (at.0, at.1.wrapping_sub(1)), (at.0, at.1 + 1), (at.0 + 1, at.1)] {
            if there(step) && (step == from || !blocked[step.0][step.1]) && !came.contains_key(&step) {
                came.insert(step, at);
                next.push_back(step);
            }
        }
    }
    Vec::new()
}

/// Moves a script's things on by a moment, with the ground they're on.
fn physics_on(things: Array, pull: Dynamic, seconds: Dynamic, ground: Vec<physics::Body>) -> Made<Array> {
    let [pull, seconds] = nums([pull, seconds])?;
    if things.len() > physics::MOST {
        return Err(format!("Physics can move {} things at most", physics::MOST).into());
    }
    let mut maps: Vec<Map> = things.into_iter().map(|t| t.try_cast::<Map>().ok_or_else(|| Failure::from("Each thing in physics is a map with x, y, w, and h"))).collect::<Made<_>>()?;
    let mut bodies = maps.iter().map(|map| {
        let one = |name: &str, or: f64| map.get(name).map_or(Ok(or), |v| num(v).map(f64::from));
        let exact = |name: &str| map.get(name).map_or(Ok(0.0), |v| v.as_float().or_else(|_| num(v).map(f64::from)));
        let size = one("size", 0.1)?;
        let ball = map.get("ball").is_some_and(|v| v.as_bool() == Ok(true));
        let (w, h) = (one("w", size)?.max(0.0001), one("h", size)?.max(0.0001));
        Ok(physics::Body {
            at: [exact("x")?, exact("y")?],
            ball,
            half: [w / 2.0, if ball { w } else { h } / 2.0],
            angle: exact("angle")?.to_radians(),
            speed: [exact("vx")?, exact("vy")?],
            spin: exact("spin")?.to_radians(),
            fixed: map.get("fixed").is_some_and(|v| v.as_bool() == Ok(true)),
            bounce: one("bounce", 0.1)?.clamp(0.0, 1.0),
            grip: one("grip", 0.7)?.max(0.0),
            weight: one("weight", 1.0)?.max(0.001),
            touches: Vec::new(),
            hit: 0.0,
        })
    }).collect::<Made<Vec<_>>>()?;
    let movers = bodies.len();
    bodies.extend(ground);
    physics::step_on(&mut bodies, movers, [0.0, f64::from(pull)], f64::from(seconds.clamp(0.0, 0.1)));
    for (map, body) in maps.iter_mut().zip(&bodies) {
        if !body.fixed {
            for (name, value) in [("x", body.at[0]), ("y", body.at[1]), ("angle", body.angle.to_degrees()), ("vx", body.speed[0]), ("vy", body.speed[1]), ("spin", body.spin.to_degrees())] {
                map.insert(name.into(), Dynamic::from_float(value));
            }
        }
        map.insert("hit".into(), Dynamic::from_float(body.hit as FLOAT));
        map.insert("touches".into(), body.touches.iter().filter(|&&i| i < movers).map(|&i| Dynamic::from_int(i as INT)).collect::<Array>().into());
    }
    Ok(maps.into_iter().map(Dynamic::from).collect())
}

/// The number that gives a thing a pattern of its own, from its `seed`. 0 is for a pattern that comes from where it is.
fn own_pattern(seed: f32) -> f32 {
    1.0 + seed.abs() % 997.0
}
