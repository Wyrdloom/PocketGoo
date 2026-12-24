//! Finding a way through any game's positions. The script says which moves there are from a position and where each leads, and
//! the search remembers them, goes on a little at a time, and says what to do next, how many moves are left, or that there's
//! no way any more. For hints and dead ends in puzzles, whatever their rules are.

use crate::script::{Made, World};
use rhai::{Array, Dynamic, Engine, EvalAltResult, INT, Map, NativeCallContext};
use std::{cell::RefCell, collections::{HashMap, VecDeque}, rc::Rc};

type Failure = Box<EvalAltResult>;

/// How many searches are remembered, and how many positions each can know.
const MOST_SEARCHES: usize = 3;
const MOST_PLACES: usize = 60_000;

/// A position is a text, or a list of whole numbers.
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
enum Key {
    Words(String),
    Numbers(Box<[INT]>),
}

fn key(position: &Dynamic) -> Made<Key> {
    let wrong = || Failure::from("A position to search from is a text or a list of whole numbers");
    if let Some(list) = position.read_lock::<Array>() {
        return list.iter().map(|n| n.as_int()).collect::<Result<_, _>>().map(Key::Numbers).map_err(|_| wrong());
    }
    position.clone().into_string().map(Key::Words).map_err(|_| wrong())
}

struct Place {
    position: Dynamic,
    /// Each move from here and where it leads, once they were asked for.
    moves: Option<Vec<(Dynamic, usize)>>,
    /// Who leads here.
    from: Vec<usize>,
    /// How many moves are left to the end, as far as is known.
    left: Option<usize>,
    /// Nothing leads to the end from here.
    dead: bool,
    /// The last look that came by.
    seen: usize,
}

#[derive(Default)]
struct Search {
    places: Vec<Place>,
    known: HashMap<Key, usize>,
    /// Where it looks from, what's still to be looked at, and all it came by.
    from: Option<usize>,
    line: VecDeque<usize>,
    found: Vec<usize>,
    look: usize,
}

impl Search {
    fn place(&mut self, position: Dynamic) -> Made<usize> {
        let key = key(&position)?;
        if let Some(&at) = self.known.get(&key) {
            return Ok(at);
        }
        let at = self.places.len();
        self.places.push(Place { position, moves: None, from: Vec::new(), left: None, dead: false, seen: 0 });
        self.known.insert(key, at);
        Ok(at)
    }

    /// Asks the script what can be done from a place, unless it's known. `ask` gives nothing for the end of the game.
    fn open(&mut self, at: usize, ask: &mut impl FnMut(Dynamic) -> Made<Option<Vec<(Dynamic, Dynamic)>>>) -> Made<()> {
        if self.places[at].moves.is_some() {
            return Ok(());
        }
        let Some(steps) = ask(self.places[at].position.clone())? else {
            self.places[at].moves = Some(Vec::new());
            self.shorter(at, 0);
            return Ok(());
        };
        let mut moves = Vec::with_capacity(steps.len());
        for (step, position) in steps {
            let to = self.place(position)?;
            self.places[to].from.push(at);
            moves.push((step, to));
        }
        let left = moves.iter().filter_map(|(_, to)| self.places[*to].left).min();
        self.places[at].moves = Some(moves);
        if let Some(left) = left {
            self.shorter(at, left + 1);
        }
        Ok(())
    }

    /// Passes a shorter way on to every place that leads there.
    fn shorter(&mut self, at: usize, left: usize) {
        let mut line = VecDeque::from([(at, left)]);
        while let Some((at, left)) = line.pop_front() {
            if self.places[at].left.is_none_or(|known| left < known) {
                self.places[at].left = Some(left);
                line.extend(self.places[at].from.iter().map(|from| (*from, left + 1)));
            }
        }
    }

    /// Looks for a way from a position, asking about `many` places at most. True once it's known whether there's one. With `deep`
    /// it follows the script's first move from each place as far as that goes, which finds any way quickly, and not the shortest.
    fn find(&mut self, position: Dynamic, many: usize, deep: bool, ask: &mut impl FnMut(Dynamic) -> Made<Option<Vec<(Dynamic, Dynamic)>>>) -> Made<(usize, bool)> {
        let from = self.place(position)?;
        if self.from != Some(from) {
            self.look += 1;
            self.from = Some(from);
            self.line = VecDeque::from([from]);
            self.found = vec![from];
            self.places[from].seen = self.look;
        }
        let mut asked = 0;
        while self.places[from].left.is_none() && !self.places[from].dead {
            let Some(&at) = (if deep { self.line.back() } else { self.line.front() }) else {
                for &at in &self.found {
                    self.places[at].dead = true;
                }
                break;
            };
            if self.places[at].moves.is_none() {
                if asked == many || self.places.len() > MOST_PLACES {
                    return Ok((from, false));
                }
                asked += 1;
                self.open(at, ask)?;
            }
            if deep { self.line.pop_back() } else { self.line.pop_front() };
            let mut ahead: Vec<usize> = self.places[at].moves.iter().flatten().map(|(_, to)| *to).collect();
            if deep {
                ahead.reverse();
            }
            for to in ahead {
                if self.places[to].seen != self.look && !self.places[to].dead {
                    self.places[to].seen = self.look;
                    self.line.push_back(to);
                    self.found.push(to);
                }
            }
        }
        Ok((from, true))
    }

    /// The moves from a place with a way that are on the shortest one known, and where each leads.
    fn next(&self, at: usize) -> Vec<(Dynamic, Dynamic)> {
        let ahead = || self.places[at].moves.iter().flatten().filter_map(|(step, to)| Some((self.places[*to].left?, step, *to)));
        let least = ahead().map(|(left, ..)| left).min();
        ahead().filter(|(left, ..)| Some(*left) == least).map(|(_, step, to)| (step.clone(), self.places[to].position.clone())).collect()
    }
}

/// What a script function answers for a position: `true` for the end, or a list of [move, position].
fn asked(context: &NativeCallContext, puzzle: &mut Dynamic, function: &str, mut position: Dynamic) -> Made<Option<Vec<(Dynamic, Dynamic)>>> {
    let answer = context.call_fn_raw(function, true, true, &mut [puzzle, &mut position])?;
    if answer.as_bool().is_ok_and(|end| end) {
        return Ok(None);
    }
    let wrong = || Failure::from(format!("{function} answers true at the end of the game, or else a list of [move, position]"));
    let steps = answer.into_array().map_err(|_| wrong())?;
    steps.into_iter().map(|step| step.into_array().ok().and_then(|step| <[Dynamic; 2]>::try_from(step).ok()).map(Into::into).ok_or_else(wrong)).collect::<Made<_>>().map(Some)
}

pub fn register(engine: &mut Engine, world: &Rc<World>) {
    let searches: Rc<RefCell<Vec<(String, Search)>>> = Rc::default();
    // (Taken out while the script is asked, so a script that searches in a search gets a new one rather than a stop)
    let take = |searches: &RefCell<Vec<(String, Search)>>, name: &str| {
        let mut all = searches.borrow_mut();
        all.iter().position(|(of, _)| of == name).map_or_else(Search::default, |i| all.remove(i).1)
    };
    let keep = |searches: &RefCell<Vec<(String, Search)>>, name: &str, search: Search| {
        let mut all = searches.borrow_mut();
        all.push((name.into(), search));
        if all.len() > MOST_SEARCHES {
            all.remove(0);
        }
    };
    for (search, deep) in [("search", false), ("search_deep", true)] {
        let (mind, world) = (searches.clone(), world.clone());
        engine.register_fn(search, move |context: NativeCallContext, puzzle: &mut Map, name: &str, function: &str, position: Dynamic, many: INT| -> Made<Dynamic> {
            let name = &format!("{} {name}", world.round.get());
            let mut search = take(&mind, name);
            let mut this = Dynamic::from_map(std::mem::take(puzzle));
            let found = search.find(position, many.clamp(1, 20_000) as usize, deep, &mut |position| asked(&context, &mut this, function, position));
            *puzzle = this.cast();
            let (at, done) = found?;
            let mut answer = Map::new();
            let place = &search.places[at];
            answer.insert("done".into(), done.into());
            answer.insert("left".into(), place.left.map_or(-1, |left| left as INT).into());
            answer.insert("known".into(), (search.places.len() as INT).into());
            let ways = if place.left == Some(0) { Vec::new() } else { search.next(at) };
            answer.insert("steps".into(), ways.into_iter().map(|(step, to)| Dynamic::from(vec![step, to])).collect::<Array>().into());
            keep(&mind, name, search);
            Ok(answer.into())
        });
    }
    let (mind, world) = (searches, world.clone());
    engine.register_fn("search_learn", move |context: NativeCallContext, puzzle: &mut Map, name: &str, function: &str, position: Dynamic, steps: Array| -> Made<bool> {
        let name = &format!("{} {name}", world.round.get());
        let mut search = take(&mind, name);
        let mut this = Dynamic::from_map(std::mem::take(puzzle));
        let follow = || -> Made<bool> {
            let mut at = search.place(position)?;
            for i in 0..=steps.len() {
                search.open(at, &mut |position| asked(&context, &mut this, function, position))?;
                let Some(step) = steps.get(i) else { break };
                let words = step.to_string();
                let Some(to) = search.places[at].moves.iter().flatten().find(|(step, _)| step.to_string() == words).map(|(_, to)| *to) else { return Ok(false) };
                at = to;
            }
            Ok(search.places[at].left == Some(0))
        };
        let good = follow();
        *puzzle = this.cast();
        keep(&mind, name, search);
        good
    });
}
