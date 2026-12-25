//! How far everything is from an end, for a walk that goes a step at a time, where what's open comes and goes with the beat and
//! things are gathered on the way, for any game that wants the best way at every moment.

use crate::script::Made;
use rhai::{Array, Dynamic, Engine, INT};

/// The most moments (states, beats, and what may be gathered, multiplied) that are worked out.
const MOST: usize = 200_000;

/// The steps from every state, at every beat, with everything that may have been gathered, to an end with all of it, by
/// `(gathered * beats + beat) * states + state`, or -1 where there's no way. Way number `i` goes from `from[i]` to `to[beat][i]`,
/// which is -1 where it's not to be taken at that beat, or where it came from for a wait. `gets` has the bits each state gathers.
fn steps_home(from: &[INT], to: &[Vec<INT>], gets: &[INT], ends: &[INT]) -> Option<Vec<INT>> {
    let (states, beats) = (gets.len(), to.len());
    let full = gets.iter().fold(0, |all, bits| all | bits);
    let known = |s: INT| usize::try_from(s).is_ok_and(|s| s < states);
    let sets = usize::try_from(full).ok()?.checked_add(1)?;
    let many = sets.checked_mul(states * beats).filter(|many| (1..=MOST).contains(many))?;
    if !(from.iter().chain(ends).all(|s| known(*s)) && to.iter().all(|to| to.len() == from.len() && to.iter().all(|s| *s == -1 || known(*s)))) {
        return None;
    }
    let mut is_end = vec![false; states];
    for s in ends { is_end[*s as usize] = true; }
    let mut far = vec![-1; many];
    let mut before = vec![Vec::new(); many];
    let mut line = Vec::new();
    for set in 0..sets {
        for (beat, to) in to.iter().enumerate() {
            for (a, b) in from.iter().zip(to).filter(|(_, b)| **b >= 0) {
                let at = (set * beats + beat) * states + *a as usize;
                let has = if a == b { set } else { set | gets[*b as usize] as usize };
                if a != b && is_end[*b as usize] && has == sets - 1 {
                    if far[at] < 0 { far[at] = 1; line.push(at); }
                } else {
                    before[(has * beats + (beat + 1) % beats) * states + *b as usize].push(at);
                }
            }
        }
    }
    let mut i = 0;
    while let Some(&at) = line.get(i) {
        for &p in &before[at] {
            if far[p] < 0 { far[p] = far[at] + 1; line.push(p); }
        }
        i += 1;
    }
    Some(far)
}

fn ints(list: Array) -> Made<Vec<INT>> {
    Ok(list.into_iter().map(|v| v.as_int()).collect::<Result<_, _>>().map_err(|_| "steps_home needs whole numbers")?)
}

/// What scripts can use of this.
pub fn register(engine: &mut Engine) {
    engine.register_fn("steps_home", |from: Array, to: Array, gets: Array, ends: Array| -> Made<Array> {
        let to = to.into_iter().map(|t| ints(t.into_array().map_err(|_| "steps_home needs a list of ways for each beat")?)).collect::<Made<Vec<_>>>()?;
        let far = steps_home(&ints(from)?, &to, &ints(gets)?, &ints(ends)?).ok_or("steps_home needs states that are there, and not too many")?;
        Ok(far.into_iter().map(Dynamic::from_int).collect())
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn it_waits_for_what_is_shut_and_gathers_on_the_way() {
        // 0 - 1 - 2, with something to gather at 0, the end at 2, and the way on from 1 shut at the first of two beats
        let from = [0, 1, 1];
        let far = steps_home(&from, &[vec![1, 0, 1], vec![1, 0, 2]], &[1, 0, 0], &[2]).unwrap();
        let steps = |set: usize, beat: usize, at: usize| far[(set * 2 + beat) * 3 + at];
        assert_eq!((steps(1, 1, 1), steps(1, 0, 1)), (1, 2), "it waits a beat");
        assert_eq!((steps(1, 0, 0), steps(1, 1, 0)), (2, 3));
        assert_eq!((steps(0, 0, 1), steps(0, 1, 1)), (4, 3), "it goes back for what's missing");
        assert_eq!(steps(1, 0, 2), -1, "there's no way on from there");
        assert!(steps_home(&from, &[vec![1, 0, 7]], &[1, 0, 0], &[2]).is_none(), "nowhere");
    }
}
