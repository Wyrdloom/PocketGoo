use crate::Random;
use serde_json::{Value, json};
use std::collections::HashSet;

const DEEP: usize = 4;
type Jars = Vec<Vec<u8>>;

/// Jars of mixed colors, four to a jar, that can be sorted by pouring. Only the same color goes on a color.
pub fn make(colors: usize, empty: usize, random: &mut Random) -> Result<Value, String> {
    for _ in 0..60 {
        let mut goo: Vec<u8> = (0..colors as u8).flat_map(|color| [color; DEEP]).collect();
        random.shuffle(&mut goo);
        let mut jars: Jars = goo.chunks(DEEP).map(<[u8]>::to_vec).collect();
        if jars.iter().any(|jar| is_done(jar)) {
            continue;
        }
        jars.extend(vec![Vec::new(); empty]);
        let mut steps = Vec::new();
        if solve(&mut jars.clone(), &mut HashSet::new(), &mut steps) {
            return Ok(json!({ "jars": jars, "solution": steps }));
        }
    }
    Err(String::from("No jars were found that can be sorted. Use more empty ones"))
}

fn is_done(jar: &[u8]) -> bool {
    jar.is_empty() || (jar.len() == DEEP && jar.iter().all(|c| *c == jar[0]))
}

/// How much of one color is on top.
fn on_top(jar: &[u8]) -> usize {
    jar.iter().rev().take_while(|c| Some(*c) == jar.last()).count()
}

/// Pours as much as fits, and says how much that was.
pub fn pour(jars: &mut Jars, from: usize, to: usize) -> usize {
    let Some(&color) = jars[from].last() else { return 0 };
    if from == to || jars[to].last().is_some_and(|c| *c != color) {
        return 0;
    }
    let count = on_top(&jars[from]).min(DEEP - jars[to].len());
    for _ in 0..count {
        jars[from].pop();
        jars[to].push(color);
    }
    count
}

fn solve(jars: &mut Jars, seen: &mut HashSet<Jars>, steps: &mut Vec<[usize; 2]>) -> bool {
    if jars.iter().all(|jar| is_done(jar)) {
        return true;
    }
    // (The order of the jars makes no difference)
    let mut key = jars.clone();
    key.sort();
    if seen.len() > 20_000 || steps.len() > 200 || !seen.insert(key) {
        return false;
    }
    for from in 0..jars.len() {
        if is_done(&jars[from]) {
            continue;
        }
        let whole = on_top(&jars[from]) == jars[from].len();
        let mut tried_empty = false;
        for to in 0..jars.len() {
            if jars[to].is_empty() && (whole || std::mem::replace(&mut tried_empty, true)) {
                continue;
            }
            let was = (jars[from].clone(), jars[to].clone());
            if pour(jars, from, to) > 0 {
                steps.push([from, to]);
                if solve(jars, seen, steps) {
                    return true;
                }
                steps.pop();
                (jars[from], jars[to]) = was;
            }
        }
    }
    false
}
