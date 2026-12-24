//! Looking ahead for games between two sides, whatever their rules are. The script says what can be done from a position,
//! where each step leads, and how good that is for whoever took it. The search follows both sides' best play a little at a
//! time, so a slow device keeps its frames, and remembers every position it asked about.

use crate::script::{Made, World};
use rhai::{Array, Dynamic, Engine, EvalAltResult, FLOAT, INT, Map, NativeCallContext};
use std::{cell::RefCell, collections::HashMap, rc::Rc};

type Failure = Box<EvalAltResult>;

/// How many searches are remembered, how many positions each can know, and how many steps in a row it follows.
const MOST_SEARCHES: usize = 3;
const MOST_PLACES: usize = 60_000;
const MOST_STEPS: u32 = 60;

/// A position as numbers: a whole number, a text, or lists of those in lists.
fn key(position: &Dynamic, out: &mut Vec<INT>) -> Made<()> {
    if let Some(list) = position.read_lock::<Array>() {
        out.push(INT::MIN + list.len() as INT);
        return list.iter().try_for_each(|part| key(part, out));
    }
    if let Ok(number) = position.as_int() {
        out.push(number);
        return Ok(());
    }
    let words = position.clone().into_string().map_err(|_| Failure::from("A position to look ahead from is a whole number, a text, or a list of those"))?;
    out.push(INT::MAX - words.len() as INT);
    out.extend(words.chars().map(|c| INT::from(u32::from(c))));
    Ok(())
}

/// Who goes on after a step.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Next {
    Other,
    Again,
    Over,
}

struct Step {
    step: Dynamic,
    to: usize,
    /// How good the position after it is for whoever took it.
    worth: f64,
    next: Next,
}

struct Place {
    position: Dynamic,
    steps: Option<Rc<Vec<Step>>>,
    /// The best step the last time it was looked at.
    best: usize,
    /// What looking so far ahead said: how far, the worth, and whether it's exact (0), at least that (1), or at most (-1).
    told: Option<(u32, f64, i8)>,
}

/// Why a look ahead stopped before it was done.
enum Stop {
    Later,
    Enough,
    Failed(Failure),
}

#[derive(Default)]
struct Ahead {
    places: Vec<Place>,
    known: HashMap<Vec<INT>, usize>,
    from: Option<usize>,
    /// How far it's looking, how far it has looked, and the positions asked about since it looks from here.
    depth: u32,
    done: u32,
    asked: usize,
    /// Whether anything was left open at the end of the last look.
    open: bool,
    best: Vec<(usize, f64)>,
}

/// What a script function says can be done from a position.
type Asked = Vec<(Dynamic, Dynamic, f64, Next)>;

struct Look<'a> {
    ask: &'a mut dyn FnMut(Dynamic) -> Made<Asked>,
    /// Positions to ask about now, and in all.
    now: usize,
    most: usize,
}

impl Ahead {
    fn place(&mut self, position: Dynamic) -> Made<usize> {
        let mut numbers = Vec::new();
        key(&position, &mut numbers)?;
        let next = self.places.len();
        let at = *self.known.entry(numbers).or_insert(next);
        if at == next {
            self.places.push(Place { position, steps: None, best: 0, told: None });
        }
        Ok(at)
    }

    fn steps(&mut self, at: usize, look: &mut Look) -> Result<Rc<Vec<Step>>, Stop> {
        if let Some(steps) = &self.places[at].steps {
            return Ok(steps.clone());
        }
        // (The first look always gets to its end, so there's a step to take)
        if self.depth > 1 && self.asked >= look.most || self.places.len() > MOST_PLACES {
            return Err(Stop::Enough);
        }
        if look.now == 0 {
            return Err(Stop::Later);
        }
        look.now -= 1;
        self.asked += 1;
        let mut steps = Vec::new();
        for (step, position, worth, next) in (look.ask)(self.places[at].position.clone()).map_err(Stop::Failed)? {
            steps.push(Step { step, to: self.place(position).map_err(Stop::Failed)?, worth, next });
        }
        steps.sort_by(|a, b| b.worth.total_cmp(&a.worth));
        let steps = Rc::new(steps);
        self.places[at].steps = Some(steps.clone());
        Ok(steps)
    }

    /// What one step is worth to whoever takes it, with so many turns still to look at.
    fn after(&mut self, step: &Step, left: u32, count: u32, low: f64, high: f64, look: &mut Look) -> Result<f64, Stop> {
        match step.next {
            // (The sooner something is won the better, and the later it's lost)
            Next::Over => Ok(step.worth * (1.0 + 0.001 * f64::from(left))),
            Next::Other if left > 1 && count < MOST_STEPS => Ok(-self.worth(step.to, left - 1, count + 1, -high, -low, -step.worth, look)?),
            Next::Again if count < MOST_STEPS => self.worth(step.to, left, count + 1, low, high, step.worth, look),
            _ => {
                self.open = true;
                Ok(step.worth)
            }
        }
    }

    /// How good a position is for the side to move, as long as that's between two numbers. `still` is what it's worth when
    /// nothing can be done.
    #[allow(clippy::too_many_arguments)]
    fn worth(&mut self, at: usize, left: u32, count: u32, low: f64, high: f64, still: f64, look: &mut Look) -> Result<f64, Stop> {
        if let Some((far, worth, sure)) = self.places[at].told
            && far == left
            && (sure == 0 || sure > 0 && worth >= high || sure < 0 && worth <= low)
        {
            self.open = true;
            return Ok(worth);
        }
        let steps = self.steps(at, look)?;
        let first = self.places[at].best;
        let (mut most, mut best) = (f64::NEG_INFINITY, first);
        for i in (0..steps.len()).map(|i| if i == 0 { first } else if i <= first { i - 1 } else { i }) {
            let worth = self.after(&steps[i], left, count, low.max(most), high, look)?;
            if worth > most {
                (most, best) = (worth, i);
            }
            if most >= high {
                break;
            }
        }
        if steps.is_empty() {
            most = still;
        }
        let sure = if most >= high { 1 } else if most <= low { -1 } else { 0 };
        self.places[at].best = best;
        self.places[at].told = Some((left, most, sure));
        Ok(most)
    }

    /// Looks one turn further ahead each time, until it's far enough or has asked about enough positions. True once done.
    fn think(&mut self, position: Dynamic, far: u32, near: f64, look: &mut Look) -> Made<bool> {
        let mut from = self.place(position.clone())?;
        if self.from != Some(from) {
            // (Room for what's new)
            if self.places.len() > MOST_PLACES / 2 {
                *self = Self::default();
                from = self.place(position)?;
            }
            (self.from, self.depth, self.done, self.asked) = (Some(from), 1, 0, 0);
            self.best.clear();
        }
        while self.depth <= far {
            let steps = match self.steps(from, look) {
                Ok(steps) => steps,
                Err(Stop::Failed(error)) => return Err(error),
                Err(_) => return Ok(false),
            };
            let mut order: Vec<usize> = self.best.iter().map(|(i, _)| *i).collect();
            order.extend((0..steps.len()).filter(|i| !self.best.iter().any(|(b, _)| b == i)));
            self.open = false;
            let mut found: Vec<(usize, f64)> = Vec::new();
            let mut most = f64::NEG_INFINITY;
            let mut enough = false;
            for i in order {
                // (Those nearly as good as the best get their true worth, and the rest only less than that)
                let low = most - near - 0.000_001;
                match self.after(&steps[i], self.depth, 0, low, f64::INFINITY, look) {
                    Ok(worth) => {
                        most = most.max(worth);
                        if worth > low {
                            found.push((i, worth));
                        }
                    }
                    Err(Stop::Later) => return Ok(false),
                    Err(Stop::Enough) => {
                        enough = true;
                        break;
                    }
                    Err(Stop::Failed(error)) => return Err(error),
                }
            }
            found.retain(|(_, worth)| *worth >= most - near);
            found.sort_by(|a, b| b.1.total_cmp(&a.1));
            if !found.is_empty() {
                self.best = found;
            }
            if enough {
                break;
            }
            self.done = self.depth;
            self.depth += 1;
            if !self.open || steps.len() < 2 {
                break;
            }
        }
        self.depth = far + 1;
        Ok(true)
    }
}

/// What a script function answers for a position: a list of [step, position, worth], and "again" or "over" after those.
fn asked(context: &NativeCallContext, this: &mut Dynamic, function: &str, mut position: Dynamic) -> Made<Asked> {
    let wrong = || Failure::from(format!("{function} answers a list of [step, position, worth], with \"again\" when the same side goes on, or \"over\" when the game ends there"));
    let answer = context.call_fn_raw(function, true, true, &mut [this, &mut position])?;
    let mut all = Vec::new();
    for entry in answer.into_array().map_err(|_| wrong())? {
        let entry = entry.into_array().map_err(|_| wrong())?;
        let mut parts = entry.into_iter();
        let (Some(step), Some(to), Some(worth)) = (parts.next(), parts.next(), parts.next()) else { return Err(wrong()) };
        let worth = worth.as_float().or_else(|_| worth.as_int().map(|n| n as FLOAT)).ok().filter(|n| n.is_finite()).ok_or_else(wrong)?;
        let next = match parts.next().and_then(|word| word.into_string().ok()).as_deref() {
            None => Next::Other,
            Some("again") => Next::Again,
            Some("over") => Next::Over,
            Some(_) => return Err(wrong()),
        };
        all.push((step, to, worth, next));
    }
    Ok(all)
}

pub fn register(engine: &mut Engine, world: &Rc<World>) {
    let all: Rc<RefCell<Vec<(String, Ahead)>>> = Rc::default();
    let world = world.clone();
    engine.register_fn("look_ahead", move |context: NativeCallContext, this: &mut Map, name: &str, function: &str, position: Dynamic, how: Map| -> Made<Dynamic> {
        let number = |name: &str, or: f64| how.get(name).map_or(Ok(or), |v| crate::script::num(v).map(f64::from));
        let (far, now, most, near) = (number("ahead", 3.0)?, number("now", 10.0)?, number("most", 500.0)?, number("near", 0.0)?);
        let name = &format!("{} {name}", world.round.get());
        // (Taken out while the script is asked, so a script that looks ahead in a look ahead gets a new one)
        let place = all.borrow().iter().position(|(of, _)| of == name);
        let mut ahead = place.map_or_else(Ahead::default, |i| all.borrow_mut().remove(i).1);
        let mut own = Dynamic::from_map(std::mem::take(this));
        let mut ask = |position| asked(&context, &mut own, function, position);
        let mut look = Look { ask: &mut ask, now: now.clamp(1.0, 5000.0) as usize, most: most.clamp(1.0, 20_000.0) as usize };
        let done = ahead.think(position, far.clamp(1.0, 40.0) as u32, near.max(0.0), &mut look);
        *this = own.cast();
        let done = done?;
        let steps = ahead.from.and_then(|from| ahead.places[from].steps.clone()).unwrap_or_default();
        let mut answer = Map::new();
        answer.insert("done".into(), done.into());
        answer.insert("ahead".into(), INT::from(ahead.done).into());
        answer.insert("asked".into(), (ahead.asked as INT).into());
        answer.insert("steps".into(), ahead.best.iter().map(|&(i, worth)| Dynamic::from(vec![steps[i].step.clone(), Dynamic::from_float(worth)])).collect::<Array>().into());
        let mut all = all.borrow_mut();
        all.push((name.clone(), ahead));
        if all.len() > MOST_SEARCHES {
            all.remove(0);
        }
        Ok(answer.into())
    });
}
