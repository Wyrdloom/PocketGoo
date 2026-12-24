//! Words on a board of letters, for any game that links them: which words there are, and the way one is spelled. A cell can
//! hold more than one letter, such as QU, and one with none is never part of a word.

use crate::script::{Made, World};
use rhai::{Array, Dynamic, Engine, INT, Map};
use std::{cell::OnceCell, collections::BTreeMap, rc::Rc};

/// The most cells a board may have.
const MOST_CELLS: usize = 144;
/// How many steps are looked at before giving up, which no real board comes near.
const MOST_STEPS: usize = 400_000;

struct Board {
    letters: Vec<String>,
    /// The cells beside each one.
    beside: Vec<Vec<usize>>,
    cols: usize,
}

impl Board {
    fn new(rows: &Array, sides: INT) -> Made<Self> {
        if sides != 4 && sides != 8 {
            return Err("Letters touch on 4 sides, or on 8 with corners".into());
        }
        let rows = rows.iter().map(|row| row.clone().into_array().map_err(|_| "Each row is a list of letters")).collect::<Result<Vec<_>, _>>()?;
        let cols = rows.first().map_or(0, Vec::len);
        if cols == 0 || rows.iter().any(|row| row.len() != cols) || rows.len() * cols > MOST_CELLS {
            return Err(format!("A board of letters has rows as long as each other, and {MOST_CELLS} cells at most").into());
        }
        let beside = (0..rows.len() * cols)
            .map(|at| {
                let (r, c) = ((at / cols) as i32, (at % cols) as i32);
                let ways = (-1..=1).flat_map(|down| (-1..=1).map(move |right| (down, right)));
                ways.filter(|&(down, right)| (down, right) != (0, 0) && (sides == 8 || down == 0 || right == 0))
                    .map(|(down, right)| (r + down, c + right))
                    .filter(|&(r, c)| r >= 0 && c >= 0 && r < rows.len() as i32 && c < cols as i32)
                    .map(|(r, c)| r as usize * cols + c as usize)
                    .collect()
            })
            .collect();
        Ok(Self { letters: rows.iter().flatten().map(|l| l.to_string().trim().to_lowercase()).collect(), beside, cols })
    }

    fn places(&self, way: &[usize]) -> Dynamic {
        way.iter().map(|at| Dynamic::from(vec![Dynamic::from_int((at / self.cols) as INT), Dynamic::from_int((at % self.cols) as INT)])).collect::<Array>().into()
    }

    /// Every word there is, each with one way to spell it. `list` is in order.
    fn words(&self, list: &[String], least: usize, most: usize) -> BTreeMap<String, Vec<usize>> {
        let mut found = BTreeMap::new();
        let mut steps = 0;
        for at in 0..self.letters.len() {
            self.follow(list, (least, most), &mut vec![at], &mut self.letters[at].clone(), &mut found, &mut steps);
        }
        found
    }

    fn follow(&self, list: &[String], long: (usize, usize), way: &mut Vec<usize>, word: &mut String, found: &mut BTreeMap<String, Vec<usize>>, steps: &mut usize) {
        *steps += 1;
        if self.letters[way[way.len() - 1]].is_empty() || word.len() > long.1 || *steps > MOST_STEPS {
            return;
        }
        // (Only the words that begin like this are looked at from here on)
        let from = list.partition_point(|w| w.as_str() < word.as_str());
        let to = from + list[from..].partition_point(|w| w.starts_with(word.as_str()));
        if from == to {
            return;
        }
        if list[from] == *word && word.len() >= long.0 && !found.contains_key(word) {
            found.insert(word.clone(), way.clone());
        }
        for &next in &self.beside[way[way.len() - 1]] {
            if !way.contains(&next) {
                let was = word.len();
                word.push_str(&self.letters[next]);
                way.push(next);
                self.follow(&list[from..to], long, way, word, found, steps);
                way.pop();
                word.truncate(was);
            }
        }
    }

    /// One way to spell the rest of a word.
    fn spell(&self, rest: &str, way: &mut Vec<usize>, steps: &mut usize) -> bool {
        if rest.is_empty() {
            return true;
        }
        *steps += 1;
        if *steps > MOST_STEPS {
            return false;
        }
        let next: Vec<usize> = way.last().map_or_else(|| (0..self.letters.len()).collect(), |at| self.beside[*at].clone());
        for at in next {
            let letters = &self.letters[at];
            // (The end of what's typed can be the start of a cell with two letters)
            if letters.is_empty() || way.contains(&at) || !(rest.starts_with(letters.as_str()) || letters.starts_with(rest)) {
                continue;
            }
            way.push(at);
            if self.spell(rest.get(letters.len()..).unwrap_or_default(), way, steps) {
                return true;
            }
            way.pop();
        }
        false
    }
}

pub fn register(engine: &mut Engine, world: &Rc<World>) {
    let world = world.clone();
    let list: OnceCell<Vec<String>> = OnceCell::new();
    // Every word of the word list that can be linked on a board, the longest first
    engine.register_fn("find_words", move |rows: Array, sides: INT, least: INT, most: INT| -> Made<Array> {
        let list = list.get_or_init(|| {
            let mut all: Vec<String> = world.words.iter().cloned().collect();
            all.sort_unstable();
            all
        });
        let board = Board::new(&rows, sides)?;
        let mut found: Vec<_> = board.words(list, least.clamp(1, 40) as usize, most.clamp(1, 40) as usize).into_iter().collect();
        found.sort_by_key(|(word, _)| std::cmp::Reverse(word.len()));
        Ok(found
            .into_iter()
            .map(|(word, way)| {
                let map: Map = [("word".into(), word.into()), ("cells".into(), board.places(&way))].into_iter().collect();
                map.into()
            })
            .collect())
    });
    engine.register_fn("spell_word", |rows: Array, sides: INT, word: &str| -> Made<Array> {
        let board = Board::new(&rows, sides)?;
        let mut way = Vec::new();
        Ok(if board.spell(&word.to_lowercase(), &mut way, &mut 0) { board.places(&way).into_array().unwrap_or_default() } else { Array::new() })
    });
}
