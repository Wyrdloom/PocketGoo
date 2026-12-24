//! Maps of squares that things are delivered across: who can get what they need along the roads, how busy each square of road
//! gets, and how much of something reaches each square from what's around it. For towns, power lines, pipes, and deliveries.

use crate::script::{Made, blocks, num, nums};
use rhai::{Array, Dynamic, Engine, FLOAT, INT, Map};
use std::{cmp::Reverse, collections::BinaryHeap};

/// The most squares a map can have, and the most places on it.
const MOST_SQUARES: usize = 10_000;
const MOST_PLACES: usize = 2_000;

/// Somewhere that needs or gives something: its square, how much, and how far from a road it may stand.
#[derive(Clone, Copy, Debug)]
pub struct Place {
    pub row: i32,
    pub col: i32,
    pub many: f32,
    pub reach: i32,
}

/// How things are taken from place to place.
#[derive(Clone, Debug)]
pub struct Rules {
    /// The longest way anyone goes.
    pub far: f32,
    /// Each takes all it needs from one place, or nothing.
    pub whole: bool,
    /// How much longer each square takes than an empty one, by its place in the map, or nothing.
    pub slow: Vec<f32>,
}

/// How it went for each start, end, and square.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Trips {
    pub got: Vec<f32>,
    /// The first end each start took from.
    pub to: Vec<Option<usize>>,
    /// The longest way each start had to go, or -1.
    pub far: Vec<f32>,
    pub used: Vec<f32>,
    pub busy: Vec<f32>,
}

struct Squares {
    rows: usize,
    cols: usize,
    open: Vec<bool>,
}

/// Distances are sorted by thousandths, as numbers with a point can't be.
fn key(d: f32) -> u32 {
    (d * 1000.0) as u32
}

impl Squares {
    /// The open squares a place can be reached from, and how far each is.
    fn doors(&self, p: &Place) -> Vec<(usize, f32)> {
        let mut all = Vec::new();
        for dr in -p.reach..=p.reach {
            let left = p.reach - dr.abs();
            for dc in -left..=left {
                let (r, c) = (p.row + dr, p.col + dc);
                if r >= 0 && c >= 0 && (r as usize) < self.rows && (c as usize) < self.cols && self.open[r as usize * self.cols + c as usize] {
                    all.push((r as usize * self.cols + c as usize, (dr.abs() + dc.abs()) as f32));
                }
            }
        }
        all
    }

    fn beside(&self, i: usize) -> impl Iterator<Item = usize> + '_ {
        let (r, c) = (i / self.cols, i % self.cols);
        let all = [(r > 0).then(|| i - self.cols), (c > 0).then(|| i - 1), (c + 1 < self.cols).then_some(i + 1), (r + 1 < self.rows).then_some(i + self.cols)];
        all.into_iter().flatten().filter(|to| self.open[*to])
    }

    /// Goes out along the open squares, closest first, until `at` says to stop. `from` ends up with the way back.
    fn spread(&self, doors: impl Iterator<Item = (usize, f32)>, slow: &[f32], far: f32, from: &mut [(f32, usize)], mut at: impl FnMut(usize, f32, &[(f32, usize)]) -> bool) {
        from.fill((f32::INFINITY, usize::MAX));
        let mut todo = BinaryHeap::new();
        for (i, d) in doors {
            if d < from[i].0 {
                from[i] = (d, usize::MAX);
                todo.push(Reverse((key(d), i)));
            }
        }
        while let Some(Reverse((d, i))) = todo.pop() {
            let here = from[i].0;
            if d > key(here) {
                continue;
            }
            if here > far || !at(i, here, from) {
                return;
            }
            for to in self.beside(i) {
                let there = here + 1.0 + slow.get(to).copied().unwrap_or(0.0).max(0.0);
                if there < from[to].0 - 0.0005 {
                    from[to] = (there, i);
                    todo.push(Reverse((key(there), to)));
                }
            }
        }
    }
}

/// Everyone at `starts` goes along the open squares to the closest of `ends` with room, those with the shortest way first.
pub fn trips(open: &[Vec<bool>], starts: &[Place], ends: &[Place], rules: &Rules) -> Trips {
    let cols = open.iter().map(Vec::len).max().unwrap_or(0);
    let map = Squares { rows: open.len(), cols, open: open.iter().flat_map(|row| (0..cols).map(|c| row.get(c).copied().unwrap_or(false))).collect() };
    let mut out = Trips { got: vec![0.0; starts.len()], to: vec![None; starts.len()], far: vec![-1.0; starts.len()], used: vec![0.0; ends.len()], busy: vec![0.0; map.open.len()] };
    let mut left: f32 = ends.iter().map(|e| e.many.max(0.0)).sum();
    let mut at_square: Vec<Vec<usize>> = vec![Vec::new(); map.open.len()];
    let mut end_doors = Vec::new();
    for (n, end) in ends.iter().enumerate() {
        for (i, d) in map.doors(end) {
            at_square[i].push(n);
            end_doors.push((i, d));
        }
    }
    let mut from = vec![(f32::INFINITY, usize::MAX); map.open.len()];
    map.spread(end_doors.into_iter(), &rules.slow, f32::INFINITY, &mut from, |_, _, _| true);
    let doors: Vec<Vec<(usize, f32)>> = starts.iter().map(|s| map.doors(s)).collect();
    let away: Vec<f32> = doors.iter().map(|all| all.iter().map(|(i, d)| from[*i].0 + d).fold(f32::INFINITY, f32::min)).collect();
    let mut order: Vec<usize> = (0..starts.len()).filter(|n| away[*n].is_finite() && starts[*n].many > 0.0).collect();
    order.sort_by(|a, b| away[*a].total_cmp(&away[*b]));
    for n in order {
        if left <= 0.0001 {
            break;
        }
        let mut need = starts[n].many;
        let (used, busy) = (&mut out.used, &mut out.busy);
        let (got, to, far) = (&mut out.got[n], &mut out.to[n], &mut out.far[n]);
        map.spread(doors[n].iter().copied(), &rules.slow, rules.far, &mut from, |i, d, back| {
            for &end in &at_square[i] {
                let room = ends[end].many - used[end];
                if room <= 0.0001 || (rules.whole && room + 0.0001 < need) {
                    continue;
                }
                let take = room.min(need);
                used[end] += take;
                left -= take;
                need -= take;
                *got += take;
                to.get_or_insert(end);
                *far = far.max(d);
                let mut step = i;
                while step != usize::MAX {
                    busy[step] += take;
                    step = back[step].1;
                }
                if need <= 0.0001 {
                    return false;
                }
            }
            true
        });
    }
    out
}

/// How much reaches each square from what's around it: each of `sources` gives its all where it is, and less further off.
pub fn around(rows: usize, cols: usize, sources: &[[f32; 4]]) -> Vec<Vec<f32>> {
    let mut all = vec![vec![0.0; cols]; rows];
    for &[row, col, far, much] in sources {
        let far = far.clamp(0.0, 200.0);
        let from = |v: f32| (v - far).ceil().max(0.0) as usize;
        for (r, line) in all.iter_mut().enumerate().skip(from(row)).take(far as usize * 2 + 2) {
            for (c, square) in line.iter_mut().enumerate().skip(from(col)).take(far as usize * 2 + 2) {
                let away = (r as f32 - row).hypot(c as f32 - col);
                if away <= far {
                    *square += much * (1.0 - away / (far + 1.0));
                }
            }
        }
    }
    all
}

fn places(list: &Array, reach: i32) -> Made<Vec<Place>> {
    if list.len() > MOST_PLACES {
        return Err(format!("There can be {MOST_PLACES} places at most").into());
    }
    list.iter()
        .map(|place| {
            let place = place.read_lock::<Array>().ok_or("Each place is [row, column, how many]")?;
            let get = |i: usize, or: f32| place.get(i).map_or(Ok(or), num);
            Ok(Place { row: get(0, 0.0)?.clamp(-1e4, 1e4) as i32, col: get(1, 0.0)?.clamp(-1e4, 1e4) as i32, many: get(2, 1.0)?, reach: get(3, reach as f32)?.clamp(0.0, 20.0) as i32 })
        })
        .collect()
}

fn numbers(all: impl IntoIterator<Item = f32>) -> Array {
    all.into_iter().map(|v| Dynamic::from_float(FLOAT::from(v))).collect()
}

fn trips_of(rows: Array, starts: &Array, ends: &Array, how: &Map) -> Made<Map> {
    let one = |name: &str, or: f32| how.get(name).filter(|v| !v.is_unit()).map_or(Ok(or), num);
    let open: Vec<Vec<bool>> = blocks(rows).into_iter().map(|row| row.into_iter().map(|blocked| !blocked).collect()).collect();
    let cols = open.iter().map(Vec::len).max().unwrap_or(0);
    if open.len() * cols > MOST_SQUARES {
        return Err(format!("A map can have {MOST_SQUARES} squares at most").into());
    }
    let mut slow = Vec::new();
    if let Some(lines) = how.get("slow").and_then(|v| v.read_lock::<Array>()) {
        slow = vec![0.0; open.len() * cols];
        for (r, line) in lines.iter().enumerate().take(open.len()) {
            for (c, v) in line.read_lock::<Array>().ok_or("slow is rows of numbers")?.iter().enumerate().take(cols) {
                slow[r * cols + c] = num(v)?;
            }
        }
    }
    let reach = one("reach", 1.0)?.clamp(0.0, 20.0) as i32;
    let done = trips(&open, &places(starts, reach)?, &places(ends, reach)?, &Rules { far: one("far", 1000.0)?, whole: how.get("whole").is_some_and(|v| v.as_bool() == Ok(true)), slow });
    let mut map = Map::new();
    map.insert("got".into(), numbers(done.got).into());
    map.insert("to".into(), done.to.iter().map(|to| Dynamic::from_int(to.map_or(-1, |i| i as INT))).collect::<Array>().into());
    map.insert("far".into(), numbers(done.far).into());
    map.insert("used".into(), numbers(done.used).into());
    map.insert("busy".into(), done.busy.chunks(cols.max(1)).map(|row| numbers(row.iter().copied()).into()).collect::<Array>().into());
    Ok(map)
}

/// What scripts can use of this.
pub fn register(engine: &mut Engine) {
    engine.register_fn("trips", |rows: Array, starts: Array, ends: Array, how: Map| trips_of(rows, &starts, &ends, &how));
    engine.register_fn("around", |rows: INT, cols: INT, sources: Array| -> Made<Array> {
        if rows < 0 || cols < 0 || rows.saturating_mul(cols) > MOST_SQUARES as INT || sources.len() > MOST_PLACES {
            return Err(format!("A map can have {MOST_SQUARES} squares and {MOST_PLACES} places at most").into());
        }
        let list = sources
            .iter()
            .map(|source| match source.read_lock::<Array>().as_deref().map(|s| &s[..]) {
                Some([row, col, far, much]) => nums([row.clone(), col.clone(), far.clone(), much.clone()]),
                _ => Err("Each is [row, column, how far it reaches, how much]".into()),
            })
            .collect::<Made<Vec<_>>>()?;
        Ok(around(rows as usize, cols as usize, &list).into_iter().map(|row| numbers(row).into()).collect())
    });
}
