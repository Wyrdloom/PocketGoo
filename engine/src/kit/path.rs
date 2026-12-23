use super::beside;
use crate::Random;
use serde_json::{Value, json};
use std::collections::HashSet;

type At = (usize, usize);

/// A path through every cell, found by turning around the ends of a plain one many times over.
pub fn through_all(rows: usize, cols: usize, random: &mut Random) -> Vec<At> {
    let mut path: Vec<At> = (0..rows * cols).map(|i| (i / cols, if i / cols % 2 == 0 { i % cols } else { cols - 1 - i % cols })).collect();
    for _ in 0..rows * cols * 30 {
        if random.below(2) == 0 {
            path.reverse();
        }
        let end = path[path.len() - 1];
        let near: Vec<At> = beside(rows, cols, end.0, end.1).collect();
        let to = near[random.below(near.len())];
        if let Some(at) = path.iter().position(|&p| p == to)
            && at + 2 < path.len()
        {
            path[at + 1..].reverse();
        }
    }
    path
}

/// A path, its stops in order, and walls enough that there's no other way through.
pub fn make(rows: usize, cols: usize, stops: usize, random: &mut Random) -> Result<Value, String> {
    for _ in 0..20 {
        let path = through_all(rows, cols, random);
        let last = path.len() - 1;
        let marks: Vec<At> = (0..stops).map(|i| path[(i * last + (stops - 1) / 2) / (stops - 1)]).collect();
        let used: HashSet<(At, At)> = path.windows(2).map(|p| edge(p[0], p[1])).collect();
        let mut walls: HashSet<(At, At)> = HashSet::new();
        for _ in 0..rows * cols {
            let Some(found) = solutions(rows, cols, &marks, &walls.iter().copied().collect::<Vec<_>>(), 2) else { break };
            let Some(other) = found.iter().find(|p| **p != path) else {
                let list: Vec<_> = {
                    let mut walls: Vec<_> = walls.iter().collect();
                    walls.sort();
                    walls.iter().map(|(a, b)| json!([a.0, a.1, b.0, b.1])).collect()
                };
                return Ok(json!({ "rows": rows, "cols": cols, "stops": marks, "walls": list, "solution": path }));
            };
            // A wall on a step only the other path takes rules it out.
            let steps: Vec<_> = other.windows(2).map(|p| edge(p[0], p[1])).filter(|e| !used.contains(e)).collect();
            if let Some(&wall) = random.pick(&steps) {
                walls.insert(wall);
            }
        }
    }
    Err(String::from("No path was found for this seed"))
}

fn edge(a: At, b: At) -> (At, At) {
    if a < b { (a, b) } else { (b, a) }
}

/// Up to `most` paths from the first stop to the last through every cell, or `None` when it takes too long to tell.
pub fn solutions(rows: usize, cols: usize, stops: &[At], walls: &[(At, At)], most: usize) -> Option<Vec<Vec<At>>> {
    let cells = rows * cols;
    let near: Vec<Vec<usize>> = (0..cells)
        .map(|i| {
            let at = (i / cols, i % cols);
            beside(rows, cols, at.0, at.1).filter(|&to| !walls.contains(&edge(at, to))).map(|(r, c)| r * cols + c).collect()
        })
        .collect();
    let mut stop = vec![0; cells];
    for (i, &(r, c)) in stops.iter().enumerate() {
        stop[r * cols + c] = i + 1;
    }
    let start = stops[0].0 * cols + stops[0].1;
    let mut search = Search { near, stop, stops: stops.len(), seen: vec![false; cells], path: vec![start], found: Vec::new(), most, steps: 0 };
    search.seen[start] = true;
    search.go(1);
    (search.steps < MOST_STEPS).then(|| search.found.into_iter().map(|p| p.into_iter().map(|i| (i / cols, i % cols)).collect()).collect())
}

const MOST_STEPS: usize = 400_000;

struct Search {
    near: Vec<Vec<usize>>,
    stop: Vec<usize>,
    stops: usize,
    seen: Vec<bool>,
    path: Vec<usize>,
    found: Vec<Vec<usize>>,
    most: usize,
    steps: usize,
}

impl Search {
    fn go(&mut self, reached: usize) {
        self.steps += 1;
        if self.found.len() >= self.most || self.steps >= MOST_STEPS {
            return;
        }
        let here = self.path[self.path.len() - 1];
        if self.path.len() == self.seen.len() {
            self.found.push(self.path.clone());
            return;
        }
        if self.stop[here] == self.stops || !self.can_finish(here) {
            return;
        }
        for i in 0..self.near[here].len() {
            let to = self.near[here][i];
            let stop = self.stop[to];
            if self.seen[to] || (stop > 0 && stop != reached + 1) {
                continue;
            }
            self.seen[to] = true;
            self.path.push(to);
            self.go(if stop > 0 { stop } else { reached });
            self.path.pop();
            self.seen[to] = false;
        }
    }

    /// Whether every cell left can still be reached, with no more than one dead end besides the last stop.
    fn can_finish(&self, here: usize) -> bool {
        let mut seen = self.seen.clone();
        let mut next = vec![here];
        let mut count = 0;
        while let Some(at) = next.pop() {
            for &to in &self.near[at] {
                if !seen[to] {
                    seen[to] = true;
                    count += 1;
                    next.push(to);
                }
            }
        }
        if count + self.path.len() != self.seen.len() {
            return false;
        }
        (0..self.seen.len()).all(|cell| {
            self.seen[cell] || self.stop[cell] == self.stops || self.near[cell].iter().filter(|&&n| !self.seen[n] || n == here).count() > 1
        })
    }
}
