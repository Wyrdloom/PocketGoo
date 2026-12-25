//! What's known of a few things that each have one place, all of them different, such as who sleeps in which room. The places a
//! thing may still have are a set: a whole number with a part for each, so places 0 and 2 are 5.

use crate::script::Made;
use rhai::{Array, Dynamic, Engine, EvalAltResult, INT};

/// Something said of two things: for each place of one, the places that go with it for the other, and the other way round.
struct Link {
    to: Vec<INT>,
    from: Vec<INT>,
    who: usize,
    whom: usize,
}

/// Every place that goes with one of a set.
fn all_with(table: &[INT], mut places: INT) -> INT {
    let mut all = 0;
    while places != 0 {
        all |= table.get(places.trailing_zeros() as usize).copied().unwrap_or(0);
        places &= places.wrapping_sub(1);
    }
    all
}

/// Takes away every place that can't be, until nothing more follows.
fn narrow(known: &mut [INT], links: &[Link]) {
    let mut going = true;
    while going {
        going = false;
        for i in 0..known.len() {
            let own = known[i];
            if own.count_ones() == 1 {
                for (j, other) in known.iter_mut().enumerate() {
                    if j != i && *other & own != 0 {
                        *other &= !own;
                        going = true;
                    }
                }
            }
        }
        for link in links {
            let (one, other) = (known[link.who], known[link.whom]);
            let to = one & all_with(&link.from, other);
            let back = other & all_with(&link.to, to);
            going |= to != one || back != other;
            known[link.who] = to;
            known[link.whom] = back;
        }
        // (A place that only one of them can have)
        let (once, more) = known.iter().fold((0, 0), |(once, more), own| (once | own, more | once & own));
        for own in known.iter_mut() {
            let only = *own & once & !more;
            if only != 0 && only != *own {
                *own = only;
                going = true;
            }
        }
    }
}

/// `narrowed(known, links)`: `known` has a set for each thing. Each link is [[to, from], who, whom], with `to[place]` the places
/// for `whom` that go with that place of `who`'s, and `from[place]` the other way round. Gives `known` without what can't be.
pub fn register(engine: &mut Engine) {
    engine.register_fn("narrowed", |known: Array, links: Array| -> Made<Array> {
        let wrong = || Box::<EvalAltResult>::from("narrowed needs a list of sets, and links that are each [[to, from], who, whom]");
        let numbers = |list: &Dynamic| -> Made<Vec<INT>> { list.read_lock::<Array>().ok_or_else(wrong)?.iter().map(|n| n.as_int().map_err(|_| wrong())).collect() };
        let mut known: Vec<INT> = known.iter().map(|n| n.as_int().map_err(|_| wrong())).collect::<Made<_>>()?;
        let mut all = Vec::with_capacity(links.len());
        for link in &links {
            let link = link.read_lock::<Array>().filter(|link| link.len() == 3).ok_or_else(wrong)?;
            let tables = link[0].read_lock::<Array>().filter(|tables| tables.len() == 2).ok_or_else(wrong)?;
            let thing = |k: usize| link[k].as_int().ok().and_then(|n| usize::try_from(n).ok()).filter(|n| *n < known.len()).ok_or_else(wrong);
            all.push(Link { to: numbers(&tables[0])?, from: numbers(&tables[1])?, who: thing(1)?, whom: thing(2)? });
        }
        narrow(&mut known, &all);
        Ok(known.into_iter().map(Dynamic::from_int).collect())
    });
}
