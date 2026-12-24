//! Goods going along belts on a floor of squares, through things that give, make, share out, keep, and take them. A script
//! has a list of what stands on the floor, and this moves everything on it by a moment, so hundreds of belts cost a game
//! hardly anything. For factories, kitchens, luggage, post offices, or canals.
//!
//! The ways are 0 for up (away from the player), 1 right, 2 down, and 3 left.

use crate::{
    script::{Made, World, num},
    wear,
};
use rhai::{Array, Dynamic, Engine, FLOAT, INT, ImmutableString, Map};
use std::rc::Rc;

/// The most things that can stand on a floor, and how many squares it has each way at most.
pub const MOST: usize = 4000;
const WIDE: i32 = 200;
/// Goods and belts stop being drawn when a scene has this many solids, so there's room for the rest.
const ROOM: usize = 2700;

type Good = ImmutableString;

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum Does {
    /// Carries one good at a time from the way it's laid (`from`) to the next square (`to`).
    Belt,
    /// Two belts across each other: one goes up or down (`to`), and one left or right (`to2`), over the other.
    Cross,
    /// Gives a good to every belt that begins beside it, every so often.
    Gives,
    /// Makes one good out of others.
    Makes,
    /// Shares what comes in between the belts that begin beside it.
    Splits,
    /// Keeps goods, and gives out those it's asked for.
    Keeps,
    /// Takes what it wants, or anything.
    Takes,
    /// Stands in the way.
    #[default]
    Nothing,
}

impl Does {
    fn named(name: &str) -> Self {
        match name {
            "belt" => Self::Belt,
            "cross" => Self::Cross,
            "gives" => Self::Gives,
            "makes" => Self::Makes,
            "splits" => Self::Splits,
            "keeps" => Self::Keeps,
            "takes" => Self::Takes,
            _ => Self::Nothing,
        }
    }
}

/// A good on its way over a square: how far it is, from 0 to 1, and which way it was going when it came.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Lane {
    pub has: Good,
    pub at: f32,
    pub came: u8,
}

#[derive(Clone, Debug, Default)]
pub struct Thing {
    pub row: i32,
    pub col: i32,
    pub does: Does,
    pub from: u8,
    pub to: u8,
    pub to2: u8,
    pub lane: Lane,
    pub lane2: Lane,
    /// What it gives or makes.
    pub good: Good,
    pub needs: Vec<(Good, i32)>,
    pub bag: Vec<(Good, i32)>,
    /// How long giving or making one takes, and how far along it is.
    pub every: f32,
    pub work: f32,
    pub on: bool,
    /// Made, and waiting for room to go on.
    pub out: Good,
    /// The most a store holds.
    pub most: i32,
    /// The only goods a store gives out now.
    pub only: Option<Vec<Good>>,
    pub any: bool,
    pub wants: Vec<(Good, i32)>,
    /// Which way a splitter tries next.
    pub next: u8,
    /// Why it's held up: a good it lacks, "room", "refused" (what's next never takes this), or "end" (nothing's next).
    pub lacks: Good,
    pub held: f32,
}

/// How quickly things go.
#[derive(Clone, Copy, Debug)]
pub struct Pace {
    /// Squares a second.
    pub belts: f32,
    /// How many times faster than usual things are made, and given.
    pub makes: f32,
    pub gives: f32,
}

/// What happened in a moment.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Events {
    /// What was taken, by which thing, and whether it was wanted.
    pub took: Vec<(usize, Good, bool)>,
    pub made: Vec<(usize, Good)>,
}

fn step(way: u8) -> (i32, i32) {
    [(-1, 0), (0, 1), (1, 0), (0, -1)][usize::from(way & 3)]
}
fn back(way: u8) -> u8 {
    (way + 2) & 3
}
fn count(list: &[(Good, i32)], good: &str) -> i32 {
    list.iter().find(|(name, _)| name == good).map_or(0, |(_, n)| *n)
}
fn add(list: &mut Vec<(Good, i32)>, good: &Good, n: i32) {
    match list.iter_mut().find(|(name, _)| name == good) {
        Some((_, had)) => *had += n,
        None => list.push((good.clone(), n)),
    }
    list.retain(|(_, n)| *n > 0);
}

/// Which thing is on each square.
struct Floor {
    rows: i32,
    cols: i32,
    squares: Vec<u32>,
}

impl Floor {
    fn new(things: &[Thing]) -> Self {
        let rows = things.iter().map(|t| t.row + 1).max().unwrap_or(0).clamp(0, WIDE);
        let cols = things.iter().map(|t| t.col + 1).max().unwrap_or(0).clamp(0, WIDE);
        let mut floor = Self { rows, cols, squares: vec![0; (rows * cols) as usize] };
        for (i, t) in things.iter().enumerate() {
            if let Some(at) = floor.square(t.row, t.col) {
                floor.squares[at] = i as u32 + 1;
            }
        }
        floor
    }

    fn square(&self, row: i32, col: i32) -> Option<usize> {
        (row >= 0 && col >= 0 && row < self.rows && col < self.cols).then(|| (row * self.cols + col) as usize)
    }

    fn beside(&self, thing: &Thing, way: u8) -> Option<usize> {
        let (dr, dc) = step(way);
        self.square(thing.row + dr, thing.col + dc).and_then(|at| (self.squares[at] as usize).checked_sub(1))
    }

    /// The things in an order where each comes after what it hands goods on to, so a full line moves as one.
    fn order(&self, things: &[Thing]) -> Vec<usize> {
        let mut order = Vec::with_capacity(things.len());
        let mut seen = vec![false; things.len()];
        let mut line = Vec::new();
        for first in 0..things.len() {
            let mut i = first;
            while !seen[i] {
                seen[i] = true;
                line.push(i);
                if !matches!(things[i].does, Does::Belt | Does::Makes | Does::Keeps) {
                    break;
                }
                let Some(next) = self.beside(&things[i], things[i].to) else { break };
                i = next;
            }
            order.extend(line.drain(..).rev());
        }
        order
    }
}

impl Thing {
    fn lane_for(&mut self, way: u8) -> &mut Lane {
        if self.does == Does::Cross && way % 2 == 1 { &mut self.lane2 } else { &mut self.lane }
    }

    /// Whether goods going some way could ever go in, though it may be full now.
    fn lets_in(&self, good: &str, way: u8, laid: bool) -> bool {
        match self.does {
            // (A spring or a splitter only gives to belts that begin at it, not to those that go by)
            Does::Belt => way != back(self.to) && (laid || self.from == way),
            // (Both of its belts go straight on, so one that goes this way began beside it)
            Does::Cross => way == if way % 2 == 1 { self.to2 } else { self.to },
            Does::Makes => way != back(self.to) && count(&self.needs, good) > 0,
            Does::Keeps => way != back(self.to),
            Does::Splits => laid,
            Does::Takes => self.any || self.wants.iter().any(|(name, _)| name == good),
            Does::Gives | Does::Nothing => false,
        }
    }

    fn has_room(&self, good: &str, way: u8) -> bool {
        match self.does {
            Does::Belt | Does::Splits => self.lane.has.is_empty(),
            Does::Cross => if way % 2 == 1 { &self.lane2 } else { &self.lane }.has.is_empty(),
            Does::Makes => count(&self.bag, good) < count(&self.needs, good) * 2,
            Does::Keeps => self.bag.iter().map(|(_, n)| n).sum::<i32>() < self.most,
            Does::Takes => self.any || count(&self.wants, good) > 0,
            Does::Gives | Does::Nothing => false,
        }
    }

    /// Which way it would hand something on right now, for others who want the same place.
    fn waits(&self, way: u8) -> bool {
        match self.does {
            Does::Belt => self.to == way && !self.lane.has.is_empty() && self.lane.at >= 0.75,
            Does::Cross => if way % 2 == 1 { self.to2 == way && !self.lane2.has.is_empty() && self.lane2.at >= 0.75 } else { self.to == way && !self.lane.has.is_empty() && self.lane.at >= 0.75 },
            Does::Makes => self.to == way && !self.out.is_empty(),
            _ => false,
        }
    }

    fn hold_up(&mut self, why: &str, seconds: f32) {
        if self.lacks != why {
            self.lacks = why.into();
            self.held = 0.0;
        }
        self.held += seconds;
    }

    fn goes_on(&mut self) {
        if self.held > 0.0 || !self.lacks.is_empty() {
            self.lacks = Good::default();
            self.held = 0.0;
        }
    }
}

struct Run<'a> {
    floor: &'a Floor,
    things: &'a mut [Thing],
    events: Events,
}

impl Run<'_> {
    /// Hands a good on, if there's room and it isn't somebody else's turn.
    fn hand_on(&mut self, from: usize, good: &Good, way: u8, laid: bool, over: f32) -> bool {
        let Some(n) = self.floor.beside(&self.things[from], way) else { return false };
        let next = &self.things[n];
        if !next.lets_in(good, way, laid) || !next.has_room(good, way) {
            return false;
        }
        // Where belts meet, they take turns: whoever went last lets the others go first
        let others = |other: u8| other != way && other != back(next.to) && self.floor.beside(next, back(other)).is_some_and(|o| o != from && self.things[o].waits(other));
        if next.does == Does::Belt && next.lane.came == way && (0..4).any(others) {
            return false;
        }
        let next = &mut self.things[n];
        match next.does {
            Does::Belt | Does::Cross | Does::Splits => *next.lane_for(way) = Lane { has: good.clone(), at: over.clamp(0.0, 0.9), came: way },
            Does::Makes | Does::Keeps => add(&mut next.bag, good, 1),
            Does::Takes => {
                let wanted = count(&next.wants, good) > 0;
                if wanted {
                    // (One that has all it wanted of something is still on the list, at 0, so it's only full)
                    if let Some((_, n)) = next.wants.iter_mut().find(|(name, _)| name == good) {
                        *n -= 1;
                    }
                }
                self.events.took.push((n, good.clone(), wanted));
            }
            Does::Gives | Does::Nothing => return false,
        }
        true
    }

    /// Why what's at the end of a belt can't go on, or nothing when it only has to wait.
    fn stuck(&self, from: usize, good: &str, way: u8) -> &'static str {
        match self.floor.beside(&self.things[from], way) {
            None => "end",
            Some(n) if self.things[n].does == Does::Belt && way == back(self.things[n].to) => "end",
            Some(n) if !self.things[n].lets_in(good, way, true) => "refused",
            Some(_) => "",
        }
    }

    fn carry(&mut self, i: usize, second: bool, seconds: f32, pace: &Pace) {
        let t = &self.things[i];
        let (lane, way) = if second { (&t.lane2, t.to2) } else { (&t.lane, t.to) };
        if lane.has.is_empty() {
            if !second {
                self.things[i].goes_on();
            }
            return;
        }
        let good = lane.has.clone();
        let mut at = lane.at + pace.belts * seconds;
        if at >= 1.0 && self.hand_on(i, &good, way, true, at - 1.0) {
            let t = &mut self.things[i];
            if second { &mut t.lane2 } else { &mut t.lane }.has = Good::default();
            t.goes_on();
            return;
        }
        // (Behind something else, it keeps a square away)
        let ahead = self.floor.beside(&self.things[i], way).map(|n| &self.things[n]);
        let most = match ahead {
            Some(next) if next.does == Does::Belt && !next.lane.has.is_empty() => next.lane.at,
            Some(next) if next.does == Does::Cross => {
                let lane = if way % 2 == 1 { &next.lane2 } else { &next.lane };
                if lane.has.is_empty() { 1.0 } else { lane.at }
            }
            _ => 1.0,
        };
        let was = if second { self.things[i].lane2.at } else { self.things[i].lane.at };
        at = at.min(most.max(was)).min(1.0);
        let why = if at >= 0.98 { self.stuck(i, &good, way) } else { "" };
        let t = &mut self.things[i];
        if second { &mut t.lane2 } else { &mut t.lane }.at = at;
        if why.is_empty() {
            if !second || matches!(t.lacks.as_str(), "end" | "refused") && t.lane.has.is_empty() {
                t.goes_on();
            }
        } else {
            t.hold_up(why, seconds);
        }
    }

    fn make(&mut self, i: usize, seconds: f32, pace: &Pace) {
        let out = self.things[i].out.clone();
        if !out.is_empty() && self.hand_on(i, &out, self.things[i].to, true, 0.0) {
            self.things[i].out = Good::default();
        }
        let t = &mut self.things[i];
        if t.good.is_empty() {
            return;
        }
        if !t.on && t.needs.iter().all(|(good, n)| count(&t.bag, good) >= *n) {
            for (good, n) in t.needs.clone() {
                add(&mut t.bag, &good, -n);
            }
            (t.on, t.work) = (true, 0.0);
            t.goes_on();
        }
        if !t.on {
            let lacks = t.needs.iter().find(|(good, n)| count(&t.bag, good) < *n).map(|(good, _)| good.clone()).unwrap_or_default();
            t.hold_up(&lacks, seconds);
            return;
        }
        t.work = (t.work + seconds * pace.makes / t.every.max(0.05)).min(1.0);
        if t.work >= 1.0 {
            if t.out.is_empty() {
                (t.on, t.work, t.out) = (false, 0.0, t.good.clone());
                t.goes_on();
                let good = t.good.clone();
                self.events.made.push((i, good));
            } else {
                t.hold_up("room", seconds);
            }
        }
    }

    fn give(&mut self, i: usize, seconds: f32, pace: &Pace) {
        let t = &mut self.things[i];
        t.work = (t.work + seconds * pace.gives / t.every.max(0.05)).min(1.0);
        if t.work < 1.0 || t.good.is_empty() {
            return;
        }
        let good = t.good.clone();
        let mut gave = false;
        for way in 0..4 {
            gave |= self.hand_on(i, &good, way, false, 0.0);
        }
        if gave {
            self.things[i].work = 0.0;
        }
    }

    fn split(&mut self, i: usize, seconds: f32, pace: &Pace) {
        let t = &mut self.things[i];
        if t.lane.has.is_empty() {
            t.goes_on();
            return;
        }
        t.lane.at = (t.lane.at + pace.belts * seconds).min(1.0);
        if t.lane.at < 1.0 {
            return;
        }
        let (good, first) = (t.lane.has.clone(), t.next);
        for n in 0..4 {
            let way = (first + n) & 3;
            if way != back(self.things[i].lane.came) && self.hand_on(i, &good, way, false, 0.0) {
                let t = &mut self.things[i];
                t.lane.has = Good::default();
                t.next = (way + 1) & 3;
                t.goes_on();
                return;
            }
        }
        let open = (0..4).any(|way| way != back(self.things[i].lane.came) && self.floor.beside(&self.things[i], way).is_some_and(|n| self.things[n].lets_in(&good, way, false)));
        if open { self.things[i].goes_on() } else { self.things[i].hold_up("end", seconds) }
    }

    fn keep(&mut self, i: usize, seconds: f32, pace: &Pace) {
        let t = &mut self.things[i];
        t.work = (t.work + pace.belts * seconds).min(1.0);
        if t.work < 1.0 {
            return;
        }
        let asked = |t: &Thing, good: &Good| t.only.as_ref().is_none_or(|only| only.contains(good));
        let Some(good) = t.bag.iter().map(|(good, _)| good).find(|good| asked(t, good)).cloned() else { return };
        if self.hand_on(i, &good, self.things[i].to, true, 0.0) {
            let t = &mut self.things[i];
            t.work = 0.0;
            // (The next is another kind, when there is one)
            let left = count(&t.bag, &good) - 1;
            t.bag.retain(|(name, _)| *name != good);
            if left > 0 {
                t.bag.push((good, left));
            }
        }
    }
}

/// Moves everything on by some seconds, in steps short enough for the belts.
pub fn run(things: &mut [Thing], seconds: f32, pace: &Pace) -> Events {
    let floor = Floor::new(things);
    let order = floor.order(things);
    let steps = (seconds * pace.belts.max(1.0) / 0.2).ceil().clamp(1.0, 400.0) as usize;
    let each = seconds / steps as f32;
    let mut run = Run { floor: &floor, things, events: Events::default() };
    for _ in 0..steps {
        for &i in &order {
            match run.things[i].does {
                Does::Belt => run.carry(i, false, each, pace),
                Does::Cross => {
                    run.carry(i, false, each, pace);
                    run.carry(i, true, each, pace);
                }
                Does::Gives => run.give(i, each, pace),
                Does::Makes => run.make(i, each, pace),
                Does::Splits => run.split(i, each, pace),
                Does::Keeps => run.keep(i, each, pace),
                Does::Takes | Does::Nothing => {}
            }
        }
    }
    run.events
}

/* ---- For scripts ---- */

fn number(map: &Map, name: &str, or: f32) -> Made<f32> {
    map.get(name).filter(|v| !v.is_unit()).map_or(Ok(or), num)
}
fn way(map: &Map, name: &str) -> Made<u8> {
    Ok((number(map, name, 0.0)?.round() as i32).rem_euclid(4) as u8)
}
fn good(map: &Map, name: &str) -> Good {
    map.get(name).and_then(|v| v.clone().into_immutable_string().ok()).unwrap_or_default()
}
fn counts(map: &Map, name: &str) -> Made<Vec<(Good, i32)>> {
    let Some(value) = map.get(name) else { return Ok(Vec::new()) };
    let Some(list) = value.read_lock::<Map>() else { return Ok(Vec::new()) };
    list.iter().map(|(name, n)| Ok((name.as_str().into(), num(n)? as i32))).collect()
}

fn read(value: &Dynamic) -> Made<Thing> {
    let map = value.read_lock::<Map>().ok_or("Each thing on the floor is a map with r, c, and what it does")?;
    let map = &*map;
    let lane = |has: &str, at: &str, came: &str| -> Made<Lane> { Ok(Lane { has: good(map, has), at: number(map, at, 0.0)?.clamp(0.0, 1.0), came: way(map, came)? }) };
    let mut t = Thing {
        row: number(map, "r", 0.0)?.clamp(-1e4, 1e4) as i32,
        col: number(map, "c", 0.0)?.clamp(-1e4, 1e4) as i32,
        does: Does::named(&good(map, "does")),
        to: way(map, "to")?,
        ..Thing::default()
    };
    t.from = if map.contains_key("from") { way(map, "from")? } else { t.to };
    if matches!(t.does, Does::Belt | Does::Cross | Does::Splits) {
        t.lane = lane("has", "at", "came")?;
        t.next = way(map, "next")?;
    }
    if t.does == Does::Cross {
        t.to2 = way(map, "to2")?;
        t.lane2 = lane("has2", "at2", "came2")?;
    }
    if matches!(t.does, Does::Gives | Does::Makes | Does::Keeps) {
        (t.good, t.out) = (good(map, "good"), good(map, "out"));
        (t.needs, t.bag) = (counts(map, "needs")?, counts(map, "bag")?);
        (t.every, t.work) = (number(map, "every", 1.0)?, number(map, "work", 0.0)?);
        t.on = map.get("on").is_some_and(|v| v.as_bool() == Ok(true));
        t.most = number(map, "most", 20.0)? as i32;
        t.only = map.get("only").and_then(|v| Some(v.read_lock::<Array>()?.iter().filter_map(|v| v.clone().into_immutable_string().ok()).collect()));
    }
    if t.does == Does::Takes {
        t.any = map.get("any").is_some_and(|v| v.as_bool() == Ok(true));
        t.wants = counts(map, "wants")?;
    }
    (t.lacks, t.held) = (good(map, "lacks"), number(map, "held", 0.0)?);
    Ok(t)
}

fn write(value: &mut Dynamic, was: &Thing, t: &Thing) {
    let Some(mut map) = value.write_lock::<Map>() else { return };
    let mut set = |name: &str, v: Dynamic| {
        if let Some(old) = map.get_mut(name) { *old = v } else { drop(map.insert(name.into(), v)) }
    };
    let float = |v: f32| Dynamic::from_float(FLOAT::from(v));
    for (old, new, [has, at, came]) in [(&was.lane, &t.lane, ["has", "at", "came"]), (&was.lane2, &t.lane2, ["has2", "at2", "came2"])] {
        if old.has != new.has {
            set(has, new.has.clone().into());
        }
        if old.at != new.at {
            set(at, float(new.at));
        }
        if old.came != new.came {
            set(came, Dynamic::from_int(new.came.into()));
        }
    }
    let list = |all: &[(Good, i32)]| all.iter().map(|(name, n)| (name.as_str().into(), Dynamic::from_int(INT::from(*n)))).collect::<Map>();
    if was.bag != t.bag {
        set("bag", list(&t.bag).into());
    }
    if was.wants != t.wants {
        set("wants", list(&t.wants).into());
    }
    if was.work != t.work {
        set("work", float(t.work));
    }
    if was.on != t.on {
        set("on", t.on.into());
    }
    if was.out != t.out {
        set("out", t.out.clone().into());
    }
    if was.next != t.next {
        set("next", Dynamic::from_int(t.next.into()));
    }
    if was.lacks != t.lacks {
        set("lacks", t.lacks.clone().into());
    }
    if was.held != t.held {
        set("held", float(t.held));
    }
}

fn run_belts(list: &mut Array, seconds: &Dynamic, how: &Map) -> Made<Map> {
    if list.len() > MOST {
        return Err(format!("A floor can have {MOST} things at most").into());
    }
    let was = list.iter().map(read).collect::<Made<Vec<_>>>()?;
    let mut things = was.clone();
    let pace = |name: &str, or: f32| Made::Ok(number(how, name, or)?.clamp(0.0, 20.0));
    let events = run(&mut things, num(seconds)?.clamp(0.0, 60.0), &Pace { belts: pace("belts", 1.5)?, makes: pace("makes", 1.0)?, gives: pace("gives", 1.0)? });
    for ((value, was), t) in list.iter_mut().zip(&was).zip(&things) {
        write(value, was, t);
    }
    let int = |i: usize| Dynamic::from_int(i as INT);
    let mut out = Map::new();
    out.insert("stuck".into(), things.iter().enumerate().filter(|(_, t)| t.held > 3.0).map(|(i, _)| int(i)).collect::<Array>().into());
    out.insert("took".into(), events.took.into_iter().map(|(i, good, wanted)| vec![int(i), good.into(), wanted.into()].into()).collect::<Array>().into());
    out.insert("made".into(), events.made.into_iter().map(|(i, good)| vec![int(i), good.into()].into()).collect::<Array>().into());
    Ok(out)
}

/// Draws the belts and what's on them with the game's own models: `belt`, `belt right`, and `belt left` (one that goes up,
/// and ones that turn from there), `belt cross`, `belt mark` (what shows which way it goes), and `good` with a good's name.
fn show_belts(world: &World, list: &Array, how: &Map) -> Made<()> {
    let [high, over, moved, time] = [number(how, "y", 0.0)?, number(how, "over", 0.3)?, number(how, "moved", 0.0)?, number(how, "time", 0.0)?];
    let camera = world.camera.get().ok_or("Set the camera before show_belts")?;
    let models = world.models();
    let mut solids = world.solids.borrow_mut();
    let mut put = |name: &str, at: [f32; 3], way: f32, size: f32| {
        if let Some(pieces) = models.get(name).filter(|(_, m)| solids.len() + m.len() < ROOM) {
            solids.extend(pieces.1.iter().map(|piece| wear::set_down(piece, at, [way * -std::f32::consts::FRAC_PI_2, 0.0, 0.0], size)));
        }
    };
    let mut named = String::new();
    for (i, value) in list.iter().enumerate() {
        let Some(map) = value.read_lock::<Map>() else { continue };
        let does = Does::named(&good(&map, "does"));
        if !matches!(does, Does::Belt | Does::Cross | Does::Splits) {
            continue;
        }
        let (x, z) = (number(&map, "c", 0.0)? + 0.5, number(&map, "r", 0.0)? + 0.5);
        if camera.place([x, high, z], world.height).is_none_or(|[sx, sy, _]| !(-0.7..1.7).contains(&sx) || sy < -0.4 || sy > world.height + 0.4) {
            continue;
        }
        let to = way(&map, "to")?;
        let from = if map.contains_key("from") { way(&map, "from")? } else { to };
        // A place on the way over a square, in at one side and out at another
        let along = |came: u8, to: u8, at: f32| {
            let ((ir, ic), (or, oc)) = (step(came), step(to));
            let (a, b) = ((1.0 - at) * (1.0 - at) * -0.5, at * at * 0.5);
            [x + ic as f32 * a + oc as f32 * b, z + ir as f32 * a + or as f32 * b]
        };
        let hump = |at: f32| over * (std::f32::consts::PI * at.clamp(0.0, 1.0)).sin();
        if does == Does::Belt {
            let bend = (4 + to - from) & 3;
            put(["belt", "belt right", "belt", "belt left"][usize::from(bend)], [x, high, z], f32::from(if bend % 2 == 1 { from } else { to }), 1.0);
            let at = moved.rem_euclid(1.0);
            let [px, pz] = along(from, to, at);
            let turned = f32::from(from) + match bend { 1 => at, 3 => -at, _ => 0.0 };
            put("belt mark", [px, high, pz], turned, 1.0);
        } else if does == Does::Cross {
            put("belt cross", [x, high, z], 0.0, 1.0);
        }
        for (has, at, came, to, second) in [("has", "at", "came", to, false), ("has2", "at2", "came2", way(&map, "to2")?, true)] {
            let has = good(&map, has);
            if has.is_empty() || (second && does != Does::Cross) {
                continue;
            }
            let at = number(&map, at, 0.0)?;
            let came = way(&map, came)?;
            let [px, pz] = along(came, if does == Does::Splits { came } else { to }, if does == Does::Splits { at * 0.5 } else { at });
            named.clear();
            named.push_str("good ");
            named.push_str(&has);
            put(&named, [px, high + if second { hump(at) } else { 0.0 }, pz], 0.0, 1.0 + 0.05 * (time * 7.0 + i as f32 * 1.7).sin());
        }
    }
    Ok(())
}

/// What scripts can use of this.
pub fn register(engine: &mut Engine, world: &Rc<World>) {
    engine.register_fn("run_belts", |things: &mut Array, seconds: Dynamic, how: Map| run_belts(things, &seconds, &how));
    let w1 = world.clone();
    engine.register_fn("show_belts", move |things: &mut Array, how: Map| show_belts(&w1, things, &how));
}
