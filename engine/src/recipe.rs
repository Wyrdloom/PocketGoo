//! Levels without end. A game's data says what its levels are made of and how they grow harder, and its script's `make(plan)`
//! turns each plan into a level. The same number always gives the same level, on every device and every time it's tried.

use crate::Random;
use serde::{Deserialize, Serialize};
use serde_json::{Map, Value, json};
use std::collections::BTreeSet;

fn one() -> u32 {
    1
}
fn twenty() -> u32 {
    20
}
fn half() -> f64 {
    0.5
}

/// What a plan always has, so nothing in a recipe can be called that.
const OWN: [&str; 3] = ["number", "hard", "seed"];

/// How a game's levels are made, as set in Fabric Creator Web.
#[derive(Clone, Debug, Default, Serialize, Deserialize)]
pub struct Recipe {
    /// The list in `content` with levels made by hand, which come before the made ones.
    #[serde(default)]
    pub first: String,
    /// How many made levels it takes for numbers to go all the way.
    #[serde(default = "twenty")]
    pub hardest: u32,
    /// How many times `make` can try again when it answers with nothing.
    #[serde(default = "twenty")]
    pub tries: u32,
    /// Another number here gives other levels from the same recipe.
    #[serde(default)]
    pub seed: u32,
    /// The level a new game starts at, for trying one out.
    #[serde(default = "one")]
    pub start: u32,
    #[serde(default)]
    pub numbers: Vec<Number>,
    #[serde(default)]
    pub choices: Vec<Choice>,
    #[serde(default)]
    pub extras: Vec<Extra>,
}

/// A number that goes from one value to another as levels get harder.
#[derive(Clone, Debug, Default, Serialize, Deserialize)]
pub struct Number {
    pub name: String,
    pub from: f64,
    pub to: f64,
    /// How far it can be from that by chance, either way.
    #[serde(default)]
    pub vary: f64,
}

/// One of a few things, never the same one twice running.
#[derive(Clone, Debug, Default, Serialize, Deserialize)]
pub struct Choice {
    pub name: String,
    pub of: Vec<String>,
}

/// Something a level can have. The made level it's new in always has it.
#[derive(Clone, Debug, Default, Serialize, Deserialize)]
pub struct Extra {
    pub name: String,
    #[serde(default = "one")]
    pub after: u32,
    /// From 0 for never to 1 for always.
    #[serde(default = "half")]
    pub chance: f64,
}

/// Random numbers of their own for each thing that's asked, so changing one part of a recipe leaves the others as they were.
pub fn stream(parts: &[u64]) -> Random {
    let mut random = Random::new(0x600D_1E7E_1500_0001);
    for part in parts {
        random = Random::new(random.next() ^ part.wrapping_mul(0x9E37_79B9_7F4A_7C15));
    }
    random
}

fn letters(name: &str) -> u64 {
    name.bytes().fold(0xCBF2_9CE4_8422_2325, |hash, b| (hash ^ u64::from(b)).wrapping_mul(0x0100_0000_01B3))
}

impl Recipe {
    /// Says what's wrong with it in words its maker can act on.
    pub fn check(&self, content: &Map<String, Value>) -> Result<(), String> {
        if !self.first.is_empty() && !content.get(&self.first).is_some_and(|list| list.as_array().is_some_and(|l| !l.is_empty())) {
            return Err(format!("The level maker starts with the levels in {}, but there's no such list in the game's content", self.first));
        }
        if !(1..=1000).contains(&self.hardest) {
            return Err(String::from("The level maker's hardest level is from 1 to 1000"));
        }
        if !(1..=100).contains(&self.tries) {
            return Err(String::from("The level maker can try from 1 to 100 times"));
        }
        let mut names = BTreeSet::from(OWN);
        for name in self.numbers.iter().map(|n| &n.name).chain(self.choices.iter().map(|c| &c.name)).chain(self.extras.iter().map(|e| &e.name)) {
            if name.is_empty() {
                return Err(String::from("Everything in the level maker needs a name"));
            }
            if !names.insert(name) {
                return Err(format!("The level maker has two things named {name}, or it's a name every plan has already"));
            }
        }
        for number in &self.numbers {
            if ![number.from, number.to, number.vary].iter().all(|n| n.is_finite()) || number.vary < 0.0 {
                return Err(format!("The level maker's {} needs numbers, and can't vary by less than 0", number.name));
            }
        }
        match self.choices.iter().find(|c| c.of.is_empty()) {
            Some(choice) => Err(format!("The level maker's {} has nothing to choose from", choice.name)),
            None => Ok(()),
        }
    }

    /// What level `number` is to be made of, when `by_hand` levels come before the made ones.
    pub fn plan(&self, number: u64, by_hand: u64, seed: u64) -> Map<String, Value> {
        let made = number.saturating_sub(by_hand).max(1);
        let hard = if self.hardest < 2 { 1.0 } else { ((made - 1) as f64 / f64::from(self.hardest - 1)).min(1.0) };
        let one_of_many = seed != 0;
        let seed = seed ^ (u64::from(self.seed) << 32);
        let mut plan = Map::new();
        plan.insert("number".into(), json!(number));
        plan.insert("hard".into(), json!(hard));
        plan.insert("seed".into(), json!(stream(&[seed, number]).next() >> 16));
        for part in &self.numbers {
            let by = (stream(&[seed, number, letters(&part.name)]).part() * 2.0 - 1.0) * part.vary;
            let value = (part.from + (part.to - part.from) * hard + by).clamp(part.from.min(part.to), part.from.max(part.to));
            let whole = [part.from, part.to, part.vary].iter().all(|n| n.fract() == 0.0);
            plan.insert(part.name.clone(), if whole { json!(value.round() as i64) } else { json!((value * 1000.0).round() / 1000.0) });
        }
        for part in &self.choices {
            plan.insert(part.name.clone(), json!(part.pick(made - 1, seed)));
        }
        for part in &self.extras {
            let from = u64::from(part.after.max(1));
            // (Always there in the level it's new in, but one of many levels only has it by chance)
            let has = made >= from && (!one_of_many && made == from && part.chance > 0.0 || stream(&[seed, number, letters(&part.name)]).part() < part.chance);
            plan.insert(part.name.clone(), json!(has));
        }
        plan
    }
}

impl Choice {
    /// Every one comes up once before any comes again, in a new order each time round.
    fn pick(&self, made: u64, seed: u64) -> &str {
        let many = self.of.len() as u64;
        let mut order: Vec<usize> = Vec::new();
        for turn in 0..=made / many {
            let last = order.last().copied();
            order = (0..self.of.len()).collect();
            stream(&[seed, turn, letters(&self.name)]).shuffle(&mut order);
            if many > 1 && last == Some(order[0]) {
                order.swap(0, 1);
            }
        }
        &self.of[order[(made % many) as usize]]
    }
}
