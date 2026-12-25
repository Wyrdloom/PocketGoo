//! Many things finding their way at once on a map of squares, seen from above: X goes right and Z down, and the square in
//! row 3 and column 5 is from 5 to 6 across and from 3 to 4 down. Everything that goes to the same place shares one map of
//! how far each square is from it, so a crowd costs hardly more than one.

use crate::{
    script::{Made, World, along, blocks, num, nums},
    shape::{Item, Kind, Shape},
};
use rhai::{Array, Dynamic, Engine, INT, Map};
use std::{cmp::Reverse, collections::BinaryHeap, rc::Rc};

type At = [f64; 2];

/// The most things that can walk at once.
pub const MOST: usize = 250;
/// The most maps to a place that are kept.
const MOST_FLOWS: usize = 64;
/// How long something may be held up before it slips through the others, and how long it does.
const PATIENCE: f64 = 0.7;
const SLIP: f64 = 0.9;

fn far(a: At, b: At) -> f64 {
    (a[0] - b[0]).hypot(a[1] - b[1])
}

/// How far each square is from a place, or infinity where there's no way.
struct Flow {
    goal: At,
    near: f64,
    dist: Vec<f32>,
    used: u64,
}

/// A map to walk on.
#[derive(Default)]
pub struct Ground {
    rows: usize,
    cols: usize,
    blocked: Vec<bool>,
    /// Squares with the same number can be walked between.
    group: Vec<u32>,
    flows: Vec<Rc<Flow>>,
    clock: u64,
}

#[derive(Clone, Debug)]
pub struct Walker {
    pub at: At,
    /// Where it's going, if it is.
    pub to: Option<At>,
    /// How close is close enough.
    pub near: f64,
    /// Squares a second.
    pub pace: f64,
    /// Half as wide as it is.
    pub half: f64,
    /// Others walk through it, and it through them.
    pub thin: bool,
    /// It doesn't give way.
    pub firm: bool,
    /// Which way it faces, in degrees, as a goo's `turn`.
    pub turn: f64,
    /// How long it's been held up, or below 0, how much longer it slips through the others.
    pub held_up: f64,
}

impl Ground {
    /// The same map as before keeps what's been worked out.
    pub fn update(&mut self, rows: &[Vec<bool>]) {
        let cols = rows.iter().map(Vec::len).max().unwrap_or(0);
        let same = self.rows == rows.len() && self.cols == cols && rows.iter().enumerate().all(|(r, row)| (0..cols).all(|c| self.blocked[r * cols + c] == row.get(c).copied().unwrap_or(true)));
        if same {
            return;
        }
        (self.rows, self.cols) = (rows.len(), cols);
        self.blocked = rows.iter().flat_map(|row| (0..cols).map(|c| row.get(c).copied().unwrap_or(true))).collect();
        self.flows.clear();
        self.group = vec![0; self.blocked.len()];
        let mut next = 0;
        for i in 0..self.blocked.len() {
            if self.blocked[i] || self.group[i] > 0 {
                continue;
            }
            next += 1;
            self.group[i] = next;
            let mut todo = vec![i];
            while let Some(at) = todo.pop() {
                for (to, _) in self.beside(at).collect::<Vec<_>>() {
                    if self.group[to] == 0 {
                        self.group[to] = next;
                        todo.push(to);
                    }
                }
            }
        }
    }

    fn square(&self, at: At) -> Option<usize> {
        let (c, r) = (at[0].floor(), at[1].floor());
        (r >= 0.0 && c >= 0.0 && (r as usize) < self.rows && (c as usize) < self.cols).then(|| r as usize * self.cols + c as usize)
    }

    fn middle(&self, i: usize) -> At {
        [(i % self.cols) as f64 + 0.5, (i / self.cols) as f64 + 0.5]
    }

    pub fn is_open(&self, at: At) -> bool {
        self.square(at).is_some_and(|i| !self.blocked[i])
    }

    /// The open squares beside one, and how far they are. Never across the corner of a blocked one.
    fn beside(&self, i: usize) -> impl Iterator<Item = (usize, f32)> + '_ {
        let (r, c) = ((i / self.cols) as i32, (i % self.cols) as i32);
        let open = move |r: i32, c: i32| r >= 0 && c >= 0 && r < self.rows as i32 && c < self.cols as i32 && !self.blocked[r as usize * self.cols + c as usize];
        const WAYS: [(i32, i32); 8] = [(-1, 0), (0, -1), (0, 1), (1, 0), (-1, -1), (-1, 1), (1, -1), (1, 1)];
        WAYS.into_iter().filter_map(move |(dr, dc)| {
            let there = open(r + dr, c + dc) && (dr == 0 || dc == 0 || (open(r + dr, c) && open(r, c + dc)));
            there.then(|| ((r + dr) as usize * self.cols + (c + dc) as usize, if dr == 0 || dc == 0 { 1.0 } else { std::f32::consts::SQRT_2 }))
        })
    }

    /// Whether something so wide can go straight from one place to another.
    pub fn clear(&self, from: At, to: At, half: f64) -> bool {
        let long = far(from, to);
        if long < 1e-6 {
            return true;
        }
        let way = [(to[0] - from[0]) / long, (to[1] - from[1]) / long];
        let steps = (long / 0.3).ceil();
        (0..=steps as usize).all(|n| {
            let t = n as f64 / steps * long;
            [half * 0.8, -half * 0.8].into_iter().all(|side| self.is_open([from[0] + way[0] * t - way[1] * side, from[1] + way[1] * t + way[0] * side]))
        })
    }

    fn work_out(&self, goal: At, near: f64) -> Vec<f32> {
        let mut dist = vec![f32::INFINITY; self.blocked.len()];
        let mut todo = BinaryHeap::new();
        // (Sorted by thousandths, as numbers with a point can't be)
        let key = |d: f32| (d * 1000.0) as u32;
        // Everywhere that's close enough is where it can end. When nothing there is open, a little further out
        let mut reach = near.max(0.72);
        while todo.is_empty() && reach < (self.rows + self.cols) as f64 {
            let from = |v: f64| (v - reach).floor().max(0.0) as usize;
            for r in from(goal[1])..self.rows.min((goal[1] + reach).ceil().max(0.0) as usize) {
                for c in from(goal[0])..self.cols.min((goal[0] + reach).ceil().max(0.0) as usize) {
                    let i = r * self.cols + c;
                    let away = far(self.middle(i), goal);
                    if !self.blocked[i] && away <= reach {
                        dist[i] = away as f32 * 0.5;
                        todo.push(Reverse((key(dist[i]), i)));
                    }
                }
            }
            reach += 0.8;
        }
        while let Some(Reverse((d, at))) = todo.pop() {
            if d > key(dist[at]) {
                continue;
            }
            for (to, step) in self.beside(at) {
                let there = dist[at] + step;
                if there < dist[to] - 0.0005 {
                    dist[to] = there;
                    todo.push(Reverse((key(there), to)));
                }
            }
        }
        dist
    }

    /// The map to a place. One to somewhere close by, in plain sight of it, does as well until it's nearly there.
    fn flow(&mut self, goal: At, near: f64, exact: bool) -> Rc<Flow> {
        self.clock += 1;
        let clock = self.clock;
        let fits = |f: &Rc<Flow>| if exact || near > 0.6 { far(f.goal, goal) < 0.3 && (f.near - near).abs() < 0.3 } else { f.near <= 0.6 && far(f.goal, goal) < 3.0 && self.clear(f.goal, goal, 0.3) };
        if let Some(i) = self.flows.iter().position(fits) {
            // (Taken out while its time is written down, as nothing else holds it)
            if let Some(flow) = Rc::get_mut(&mut self.flows[i]) {
                flow.used = clock;
            }
            return self.flows[i].clone();
        }
        let flow = Rc::new(Flow { goal, near, dist: self.work_out(goal, near), used: clock });
        if self.flows.len() >= MOST_FLOWS
            && let Some(oldest) = (0..self.flows.len()).min_by_key(|i| self.flows[*i].used)
        {
            drop(self.flows.swap_remove(oldest));
        }
        self.flows.push(flow.clone());
        flow
    }

    /// The closest place to `goal` that can be walked to from `at`.
    fn closest(&self, at: At, goal: At) -> Option<At> {
        let group = self.group[self.square(at)?];
        (0..self.group.len()).filter(|i| self.group[*i] == group && group > 0).map(|i| self.middle(i)).min_by(|a, b| far(*a, goal).total_cmp(&far(*b, goal)))
    }

    /// Whether there's a way between two places.
    pub fn joined(&self, a: At, b: At) -> bool {
        matches!((self.square(a), self.square(b)), (Some(a), Some(b)) if self.group[a] > 0 && self.group[a] == self.group[b])
    }

    /// Open places around one, `gap` apart and closest first, that can all be walked between.
    pub fn places(&self, around: At, count: usize, gap: f64) -> Vec<At> {
        let gap = gap.max(0.2);
        let mut all: Vec<At> = Vec::new();
        let middle = if self.is_open(around) {
            around
        } else {
            let Some(open) = (0..self.blocked.len()).filter(|i| !self.blocked[*i]).map(|i| self.middle(i)).min_by(|a, b| far(*a, around).total_cmp(&far(*b, around))) else { return all };
            open
        };
        // (Rows shifted by half, as goos stand closest that way)
        for ring in 0..40_i32 {
            let reach = f64::from(ring) * gap;
            let mut found: Vec<At> = Vec::new();
            for r in -ring..=ring {
                for c in -ring..=ring {
                    if r.abs().max(c.abs()) != ring {
                        continue;
                    }
                    let at = [middle[0] + (f64::from(c) + if r % 2 == 0 { 0.0 } else { 0.5 }) * gap, middle[1] + f64::from(r) * gap * 0.9];
                    if self.joined(middle, at) && self.clear(at, [at[0] + 0.01, at[1]], 0.35) {
                        found.push(at);
                    }
                }
            }
            found.sort_by(|a, b| far(*a, middle).total_cmp(&far(*b, middle)));
            all.extend(found);
            if all.len() >= count || reach > (self.rows + self.cols) as f64 {
                break;
            }
        }
        all.truncate(count);
        all
    }

    /// The closest square of `rows` with one of some letters in it, among those at the edge of their patch, so it can be got at.
    pub fn closest_of(rows: &[Vec<char>], letters: &str, at: At) -> Option<(usize, usize)> {
        let get = |r: usize, c: usize| rows.get(r).and_then(|row| row.get(c));
        let all = rows.iter().enumerate().flat_map(|(r, row)| (0..row.len()).map(move |c| (r, c)));
        let wanted = all.filter(|&(r, c)| {
            let own = rows[r][c];
            letters.contains(own) && [(r.wrapping_sub(1), c), (r + 1, c), (r, c.wrapping_sub(1)), (r, c + 1)].into_iter().any(|(r, c)| get(r, c).is_some_and(|other| *other != own))
        });
        let away = |&(r, c): &(usize, usize)| far([c as f64 + 0.5, r as f64 + 0.5], at);
        wanted.min_by(|a, b| away(a).total_cmp(&away(b)))
    }

    /// Keeps something round out of the blocked squares around it.
    fn keep_out(&self, at: &mut At, half: f64) {
        for _ in 0..2 {
            let (r0, c0) = (at[1].floor() as i32, at[0].floor() as i32);
            for r in r0 - 1..=r0 + 1 {
                for c in c0 - 1..=c0 + 1 {
                    let open = r >= 0 && c >= 0 && r < self.rows as i32 && c < self.cols as i32 && !self.blocked[r as usize * self.cols + c as usize];
                    if open {
                        continue;
                    }
                    let near = [at[0].clamp(f64::from(c), f64::from(c) + 1.0), at[1].clamp(f64::from(r), f64::from(r) + 1.0)];
                    let away = far(*at, near);
                    if away < half && away > 1e-9 {
                        let by = (half - away) / away;
                        *at = [at[0] + (at[0] - near[0]) * by, at[1] + (at[1] - near[1]) * by];
                    }
                }
            }
        }
    }
}

/// Moves everything on by a moment. What has arrived has no `to` any more.
pub fn walk(ground: &mut Ground, all: &mut [Walker], seconds: f64) {
    if ground.blocked.is_empty() || seconds <= 0.0 {
        return;
    }
    let mut ways: Vec<At> = vec![[0.0; 2]; all.len()];
    let was: Vec<At> = all.iter().map(|w| w.at).collect();
    for (w, way) in all.iter_mut().zip(&mut ways) {
        let here = ground.square(w.at).filter(|i| !ground.blocked[*i]);
        let (Some(here), Some(to)) = (here, w.to) else {
            // Something was built on it, so it gets out from under that first
            if here.is_none() && !w.firm {
                let inside = [w.at[0].clamp(0.5, ground.cols as f64 - 0.5), w.at[1].clamp(0.5, ground.rows as f64 - 0.5)];
                if let Some(out) = ground.places(inside, 1, 0.5).first() {
                    let long = far(w.at, *out).max(1e-6);
                    let by = (w.pace.max(1.0) * seconds).min(long);
                    w.at = [w.at[0] + (out[0] - w.at[0]) / long * by, w.at[1] + (out[1] - w.at[1]) / long * by];
                }
            }
            continue;
        };
        let mut goal = to;
        let mut near = w.near.max(0.12);
        let away = far(w.at, goal);
        if away <= near || (w.held_up > PATIENCE && away < near + 1.0) {
            w.to = None;
            w.held_up = 0.0;
            continue;
        }
        let mut aim = None;
        if away < 9.0 && ground.is_open(goal) && ground.clear(w.at, goal, w.half) {
            aim = Some(goal);
        } else {
            let mut flow = ground.flow(goal, near, away < 3.0);
            if flow.dist[here].is_infinite() {
                // There's no way, so it goes as close as it can
                let Some(best) = ground.closest(w.at, goal) else { continue };
                (goal, near) = (best, 0.4);
                if far(w.at, goal) <= near {
                    w.to = None;
                    w.held_up = 0.0;
                    continue;
                }
                flow = ground.flow(goal, near, true);
            }
            // Down the map as far as it can go straight, so it doesn't walk from square to square
            let mut at = here;
            for step in 0..7 {
                let Some((next, _)) = ground.beside(at).filter(|(to, _)| flow.dist[*to] < flow.dist[at]).min_by(|a, b| (flow.dist[a.0] + a.1).total_cmp(&(flow.dist[b.0] + b.1))) else { break };
                let middle = ground.middle(next);
                if step > 0 && !ground.clear(w.at, middle, w.half) {
                    break;
                }
                (aim, at) = (Some(middle), next);
            }
        }
        let Some(aim) = aim else {
            // (Already in the closest square there is)
            if far(w.at, goal) > near + 1.0 {
                w.held_up += seconds;
            }
            if w.held_up > PATIENCE || far(w.at, goal) <= near + 1.0 {
                w.to = None;
                w.held_up = 0.0;
            }
            continue;
        };
        let long = far(w.at, aim).max(1e-6);
        *way = [(aim[0] - w.at[0]) / long, (aim[1] - w.at[1]) / long];
        let by = (w.pace * seconds).min(long);
        w.at = [w.at[0] + way[0] * by, w.at[1] + way[1] * by];
    }
    // They push each other apart, a little at a time so nobody shakes. Found by their place from left to right
    let mut order: Vec<usize> = (0..all.len()).filter(|i| !all[*i].thin && all[*i].half > 0.0).collect();
    for _ in 0..2 {
        order.sort_by(|a, b| all[*a].at[0].total_cmp(&all[*b].at[0]));
        let widest = order.iter().map(|i| all[*i].half).fold(0.0, f64::max);
        for n in 0..order.len() {
            for m in n + 1..order.len() {
                let (i, j) = (order[n], order[m]);
                let (a, b) = (&all[i], &all[j]);
                if b.at[0] - a.at[0] > a.half + widest {
                    break;
                }
                let room = a.half + b.half;
                let away = far(a.at, b.at);
                if away >= room || (a.firm && b.firm) || a.held_up < 0.0 || b.held_up < 0.0 {
                    continue;
                }
                // (Two in the very same place go apart by their places in the list)
                let mut out = if away > 1e-6 { [(b.at[0] - a.at[0]) / away, (b.at[1] - a.at[1]) / away] } else { [(i as f64).cos(), (i as f64).sin()] };
                if ways[i][0] * ways[j][0] + ways[i][1] * ways[j][1] < -0.2 {
                    // Head on, each keeps to its right
                    let long = 2f64.sqrt();
                    out = [(out[0] - out[1]) / long, (out[1] + out[0]) / long];
                }
                let ease = |w: &Walker| if w.firm { 0.0 } else if w.to.is_some() { 1.0 } else { 0.55 };
                let (ea, eb) = (ease(a), ease(b));
                let push = (room - away).min(2.6 * seconds) / (ea + eb);
                for (which, by) in [(i, -push * ea), (j, push * eb)] {
                    let to = [all[which].at[0] + out[0] * by, all[which].at[1] + out[1] * by];
                    // (Never into a wall, where it would be pushed out on the other side)
                    if ground.is_open(to) {
                        all[which].at = to;
                    }
                }
            }
        }
    }
    for ((w, way), was) in all.iter_mut().zip(&ways).zip(&was) {
        if ground.is_open(w.at) {
            ground.keep_out(&mut w.at, w.half.min(0.48));
        }
        if w.to.is_none() || *way == [0.0; 2] {
            continue;
        }
        let made = (w.at[0] - was[0]) * way[0] + (w.at[1] - was[1]) * way[1];
        if w.held_up < 0.0 {
            w.held_up = (w.held_up + seconds).min(0.0);
        } else if made < w.pace * seconds * 0.35 {
            w.held_up += seconds;
            if w.held_up > PATIENCE {
                w.held_up = -SLIP;
            }
        } else {
            w.held_up = (w.held_up - seconds * 2.0).max(0.0);
        }
        // It turns the way it goes, not all at once
        let want = way[0].atan2(way[1]).to_degrees();
        let turn = (want - w.turn + 540.0).rem_euclid(360.0) - 180.0;
        w.turn += turn * (seconds * 9.0).min(1.0);
    }
}

/// Something that can see others, and be seen.
pub struct Seer {
    pub at: At,
    pub half: f64,
    pub side: String,
    /// How far it notices others, from its edge to theirs. 0 for not at all.
    pub reach: f64,
    /// How much further off it seems, so that others are chosen first.
    pub shy: f64,
    pub there: bool,
}

/// For each, the closest one of another side that it notices, by its place in the list.
pub fn closest_foes(all: &[Seer]) -> Vec<Option<usize>> {
    all.iter()
        .map(|a| {
            if a.reach <= 0.0 || !a.there || a.side.is_empty() {
                return None;
            }
            let seen = |b: &Seer| (far(a.at, b.at) - a.half - b.half).max(0.0);
            let others = all.iter().enumerate().filter(|(_, b)| b.there && !b.side.is_empty() && b.side != a.side && seen(b) <= a.reach);
            others.min_by(|(_, b), (_, c)| (seen(b) + b.shy).total_cmp(&(seen(c) + c.shy))).map(|(i, _)| i)
        })
        .collect()
}

/// A map of what's been seen: 0 for never, 1 for before, and 2 for now, once those who look see `far` squares around them.
pub fn uncover(seen: &mut [Vec<u8>], eyes: &[(At, f64)]) {
    for square in seen.iter_mut().flatten() {
        *square = (*square).min(1);
    }
    for (at, reach) in eyes {
        let rows = seen.len();
        for r in (at[1] - reach).floor().max(0.0) as usize..rows.min((at[1] + reach).ceil().max(0.0) as usize) {
            for (c, square) in seen[r].iter_mut().enumerate().skip((at[0] - reach).floor().max(0.0) as usize).take(*reach as usize * 2 + 3) {
                if far([c as f64 + 0.5, r as f64 + 0.5], *at) <= *reach {
                    *square = 2;
                }
            }
        }
    }
}

/// Whether a place is inside a loop drawn through some points.
pub fn in_loop(points: &[[f32; 2]], [x, y]: [f32; 2]) -> bool {
    let mut inside = false;
    for i in 0..points.len() {
        let ([ax, ay], [bx, by]) = (points[i], points[(i + 1) % points.len()]);
        if (ay > y) != (by > y) && x < (bx - ax) * (y - ay) / (by - ay) + ax {
            inside = !inside;
        }
    }
    inside
}

fn read<T>(all: &Array, what: impl Fn(&Map) -> Made<T>) -> Made<Vec<T>> {
    all.iter()
        .map(|thing| match thing.read_lock::<Map>() {
            Some(map) => what(&map),
            None => Err("Each thing is a map with x and z".into()),
        })
        .collect()
}

fn one(map: &Map, name: &str, or: f64) -> Made<f64> {
    map.get(name).filter(|v| !v.is_unit()).map_or(Ok(or), |v| v.as_float().or_else(|_| num(v).map(f64::from)))
}
fn is(map: &Map, name: &str) -> bool {
    map.get(name).is_some_and(|v| v.as_bool() == Ok(true))
}
fn place(map: &Map) -> Made<At> {
    Ok([one(map, "x", 0.0)?, one(map, "z", 0.0)?])
}
fn pair(at: At) -> Dynamic {
    at.map(Dynamic::from_float).to_vec().into()
}
/// The map of a name in place, so nothing new is made for one that's already there.
fn put(map: &mut Map, name: &str, value: Dynamic) {
    match map.get_mut(name) {
        Some(old) => *old = value,
        None => drop(map.insert(name.into(), value)),
    }
}

fn walk_all(things: &mut Array, ground: &mut Ground, rows: Array, seconds: &Dynamic) -> Made<()> {
    if things.len() > MOST {
        return Err(format!("{MOST} things can walk at most").into());
    }
    ground.update(&blocks(rows));
    let mut all = read(things, |map| {
        let to = match map.get("to").and_then(|to| to.read_lock::<Array>().map(|to| to.to_vec())) {
            Some(to) => match &to[..] {
                [x, z] => Some(nums([x.clone(), z.clone()])?.map(f64::from)),
                _ => return Err("A place to walk to is [x, z]".into()),
            },
            None => None,
        };
        Ok(Walker { at: place(map)?, to, near: one(map, "near", 0.15)?, pace: one(map, "pace", 2.0)?.max(0.0), half: one(map, "size", 0.7)?.clamp(0.0, 3.0) / 2.0, thin: is(map, "thin"), firm: is(map, "firm"), turn: one(map, "turn", 0.0)?, held_up: one(map, "held_up", 0.0)? })
    })?;
    walk(ground, &mut all, f64::from(num(seconds)?.clamp(0.0, 0.1)));
    for (thing, w) in things.iter_mut().zip(&all) {
        let Some(mut map) = thing.write_lock::<Map>() else { continue };
        for (name, value) in [("x", w.at[0]), ("z", w.at[1]), ("turn", w.turn), ("held_up", w.held_up)] {
            put(&mut map, name, Dynamic::from_float(value));
        }
        if w.to.is_none() {
            put(&mut map, "to", Dynamic::UNIT);
        }
    }
    Ok(())
}

fn find_foes(things: &mut Array) -> Made<()> {
    let all = read(things, |map| {
        let side = map.get("side").filter(|s| !s.is_unit()).map(Dynamic::to_string).unwrap_or_default();
        Ok(Seer { at: place(map)?, half: one(map, "size", 0.7)? / 2.0, side, reach: one(map, "reach", 0.0)?, shy: one(map, "shy", 0.0)?, there: one(map, "hp", 1.0)? > 0.0 })
    })?;
    let ids: Vec<Dynamic> = read(things, |map| Ok(map.get("id").cloned().unwrap_or(Dynamic::UNIT)))?;
    for (thing, foe) in things.iter_mut().zip(closest_foes(&all)) {
        if let Some(mut map) = thing.write_lock::<Map>() {
            put(&mut map, "foe", foe.map_or(Dynamic::UNIT, |i| ids[i].clone()));
        }
    }
    Ok(())
}

/// Those of one side (or all, for "") that aren't `out`, each with its place in the list and where it is.
fn taking_part(things: &Array, side: &Dynamic) -> Made<Vec<(INT, At)>> {
    let side = side.to_string();
    let all = read(things, |map| {
        let there = !is(map, "out") && (side.is_empty() || map.get("side").is_some_and(|s| s.to_string() == side));
        Ok(if there { Some(place(map)?) } else { None })
    })?;
    Ok(all.into_iter().enumerate().filter_map(|(i, at)| Some((i as INT, at?))).collect())
}

/// Who is around a place, the closest first, as [place in the list, how far].
fn around_a_place(things: &mut Array, x: Dynamic, z: Dynamic, side: Dynamic) -> Made<Array> {
    let at = nums([x, z])?.map(f64::from);
    let mut all: Vec<(INT, f64)> = taking_part(things, &side)?.into_iter().map(|(i, there)| (i, far(at, there))).collect();
    all.sort_by(|a, b| a.1.total_cmp(&b.1));
    Ok(all.into_iter().map(|(i, away)| vec![Dynamic::from_int(i), Dynamic::from_float(away)].into()).collect())
}

/// Who stands within `wide` of the straight way from one place to another, as [place in the list, how far along from 0 to
/// 1, how far off], in the order they're passed.
fn in_the_way(things: &mut Array, from: At, to: At, wide: f64, side: &Dynamic) -> Made<Array> {
    let way = [to[0] - from[0], to[1] - from[1]];
    let long = (way[0] * way[0] + way[1] * way[1]).max(1e-9);
    let mut all = Vec::new();
    for (i, at) in taking_part(things, side)? {
        let part = (((at[0] - from[0]) * way[0] + (at[1] - from[1]) * way[1]) / long).clamp(0.0, 1.0);
        let off = far(at, [from[0] + way[0] * part, from[1] + way[1] * part]);
        if off <= wide {
            all.push((i, part, off));
        }
    }
    all.sort_by(|a, b| a.1.total_cmp(&b.1));
    Ok(all.into_iter().map(|(i, part, off)| vec![Dynamic::from_int(i), Dynamic::from_float(part), Dynamic::from_float(off)].into()).collect())
}

/// Rows of text with 0, 1, and 2 in them, as numbers.
fn marks(rows: &Array) -> Vec<Vec<u8>> {
    rows.iter().map(|row| row.to_string().bytes().map(|b| b.saturating_sub(b'0').min(2)).collect()).collect()
}

/// How dark each corner between squares is, eased from one drawing to the next.
#[derive(Default)]
pub struct Veil {
    dark: Vec<f32>,
    time: f32,
}

/// Draws the dark over what hasn't been seen, where the camera sees the ground.
fn veil(world: &World, rows: &Array, size: f32, fill: &str) -> Made<()> {
    let seen = marks(rows);
    let (high, wide) = (seen.len(), seen.iter().map(Vec::len).max().unwrap_or(0));
    let camera = world.camera.get().ok_or_else(|| "Set the camera first".to_string())?;
    if high == 0 || wide == 0 || size <= 0.0 {
        return Ok(());
    }
    let color = world.color(fill)?;
    // (Around the map there's a square that goes dark, and then nothing but dark. So row 2 here is the map's first)
    let dark = |r: usize, c: usize| match r.checked_sub(2).and_then(|r| seen.get(r)).and_then(|row| row.get(c.checked_sub(2)?)) {
        Some(2) => 0.0,
        Some(1) => 0.52,
        _ => 1.0_f32,
    };
    let line = |n: usize, most: usize| if n == 0 { -40.0 } else if n == most + 4 { most as f32 + 40.0 } else { n as f32 - 2.0 };
    let (map_high, map_wide) = (high, wide);
    let (high, wide) = (high + 4, wide + 4);
    let (time, calm) = (world.effects.borrow().time, world.effects.borrow().calm);
    let mut kept = world.veil.borrow_mut();
    let across = wide + 1;
    let ease = if calm || kept.dark.len() != across * (high + 1) { 1.0 } else { ((time - kept.time).clamp(0.0, 0.5) * 7.0).min(1.0) };
    kept.dark.resize(across * (high + 1), 0.0);
    kept.time = time;
    for r in 0..=high {
        for c in 0..=wide {
            let around = [(1, 1), (1, 0), (0, 1), (0, 0)].map(|(up, left)| if r < up || c < left { 1.0 } else { dark(r - up, c - left) });
            let want = around.iter().sum::<f32>() / 4.0;
            let at = &mut kept.dark[r * across + c];
            *at += (want - *at) * ease;
            if (want - *at).abs() < 0.004 {
                *at = want;
            }
        }
    }
    let seen_at = |r: usize, c: usize| camera.place([line(c, map_wide) * size, 0.0, line(r, map_high) * size], world.height);
    let at = |r: usize, c: usize| kept.dark[r * across + c];
    // (A little past the view, for full screen)
    let shows = |x: f32, y: f32, w: f32, h: f32| x < 2.2 && x + w > -1.2 && y < world.height + 0.6 && y + h > -0.6;
    for r in 0..high {
        let mut c = 0;
        while c < wide {
            let corners = |c: usize| [at(r, c), at(r, c + 1), at(r + 1, c), at(r + 1, c + 1)];
            let own = corners(c);
            let mut end = c + 1;
            // Many squares that are as dark all over are drawn as one
            while end < wide && own.iter().all(|v| *v == own[0]) && corners(end) == own {
                end += 1;
            }
            let from = c;
            c = end;
            if own.iter().all(|v| *v < 0.004) {
                continue;
            }
            let (Some([x, y, _]), Some([x2, y2, _])) = (seen_at(r, from), seen_at(r + 1, end)) else { continue };
            if shows(x, y, x2 - x, y2 - y) {
                let pack = |a: f32, b: f32| (a * 255.0).round() + (b * 255.0).round() * 256.0;
                world.add(Item::Shape(Shape { kind: Kind::Veil, x, y, w: x2 - x, h: y2 - y, round: pack(own[0], own[1]), line: pack(own[2], own[3]), plain: true, color, ..Shape::default() }))?;
            }
        }
    }
    Ok(())
}

/// What scripts can use of all this.
pub fn register(engine: &mut Engine, world: &Rc<World>) {
    type D = Dynamic;
    let w1 = world.clone();
    engine.register_fn("walk", move |things: &mut Array, rows: Array, seconds: D| walk_all(things, &mut w1.ground.borrow_mut(), rows, &seconds));
    engine.register_fn("find_foes", find_foes);
    engine.register_fn("uncover", |rows: Array, things: Array, side: &str| -> Made<Array> {
        let mut seen = marks(&rows);
        let mut eyes = Vec::new();
        for (map, sees) in read(&things, |map| Ok((place(map)?, if map.get("side").is_some_and(|s| s.to_string() == side) { one(map, "sees", 0.0)? } else { 0.0 })))? {
            if sees > 0.0 {
                eyes.push((map, sees.min(100.0)));
            }
        }
        uncover(&mut seen, &eyes);
        Ok(seen.into_iter().map(|row| row.into_iter().map(|v| char::from(b'0' + v)).collect::<String>().into()).collect())
    });
    let w1 = world.clone();
    engine.register_fn("veil", move |rows: Array, size: D, fill: &str| veil(&w1, &rows, num(&size)?, fill));
    let w1 = world.clone();
    engine.register_fn("places_near", move |rows: Array, x: D, z: D, count: INT, gap: D| {
        let [x, z, gap] = nums([x, z, gap])?.map(f64::from);
        let mut ground = w1.ground.borrow_mut();
        ground.update(&blocks(rows));
        Made::Ok(ground.places([x, z], count.clamp(0, MOST as INT) as usize, gap).into_iter().map(pair).collect::<Array>())
    });
    engine.register_fn("closest_square", |rows: Array, letters: &str, x: D, z: D| {
        let rows: Vec<Vec<char>> = rows.iter().map(|row| row.to_string().chars().collect()).collect();
        let found = Ground::closest_of(&rows, letters, nums([x, z])?.map(f64::from));
        Made::Ok(found.map_or(D::UNIT, |(r, c)| vec![D::from_int(r as INT), D::from_int(c as INT)].into()))
    });
    engine.register_fn("in_loop", |points: Array, x: D, y: D| Made::Ok(in_loop(&along(points)?, nums([x, y])?)));
    engine.register_fn("near", around_a_place);
    // The number in a table that's under all four corners of a turned box, from its middle and how far its side and its front
    // are from there, or -1 when they aren't all over the same number
    engine.register_fn("level_under", |table: &mut Array, x: D, z: D, side: Array, front: Array| -> Made<INT> {
        let real = |v: Option<&D>| -> Made<f64> { v.and_then(|v| v.as_float().or_else(|_| v.as_int().map(|n| n as f64)).ok()).ok_or_else(|| "level_under needs numbers".into()) };
        let (x, z) = (real(Some(&x))?, real(Some(&z))?);
        let (side, front) = ([real(side.first())?, real(side.get(1))?], [real(front.first())?, real(front.get(1))?]);
        let mut level = None;
        for (m, n) in [(1.0, 1.0), (1.0, -1.0), (-1.0, 1.0), (-1.0, -1.0)] {
            let (col, row) = ((x + side[0] * m + front[0] * n).floor(), (z + side[1] * m + front[1] * n).floor());
            if col < 0.0 || row < 0.0 { return Ok(-1); }
            let Some(here) = table.get(row as usize).and_then(|r| r.read_lock::<Array>()?.get(col as usize)?.as_int().ok()) else { return Ok(-1) };
            if level.is_some_and(|l| l != here) { return Ok(-1); }
            level = Some(here);
        }
        Ok(level.unwrap_or(-1))
    });
    engine.register_fn("in_way", |things: &mut Array, x: D, z: D, to_x: D, to_z: D, wide: D, side: D| {
        let [x, z, to_x, to_z, wide] = nums([x, z, to_x, to_z, wide])?.map(f64::from);
        in_the_way(things, [x, z], [to_x, to_z], wide, &side)
    });
    // Where the first thing with such a value is in a list, or -1
    engine.register_fn("place_of", |things: &mut Array, name: &str, value: D| -> INT {
        let same = |v: &D| match (v.as_int(), value.as_int()) {
            (Ok(a), Ok(b)) => a == b,
            (Err(_), Err(_)) => v.type_id() == value.type_id() && v.to_string() == value.to_string(),
            _ => false,
        };
        things.iter().position(|thing| thing.read_lock::<Map>().is_some_and(|map| map.get(name).is_some_and(same))).map_or(-1, |i| i as INT)
    });
}
