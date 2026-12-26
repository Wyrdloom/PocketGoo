//! Goo Speller: every goo can be cheered up with ordinary words, short ones only do clearly worse, and nothing ends a game.

mod common;
use common::*;
use fabric_engine_web::Player;
use serde_json::{Value, json};
use std::collections::BTreeMap;

const LEVELS: i64 = 32;

type Way = Vec<(usize, usize)>;

/// Every word on the board, worked out without the game's help, from words that begin like it.
struct Words(Vec<String>);

impl Words {
    fn new() -> Self {
        let mut all: Vec<String> = read(".", "words.txt").lines().map(|w| w.trim().to_uppercase()).filter(|w| w.len() > 2).collect();
        all.sort();
        Self(all)
    }

    fn on(&self, state: &Value) -> BTreeMap<String, Way> {
        let mut found = BTreeMap::new();
        for r in 0..5 { for c in 0..5 { self.follow(state, &mut vec![(r, c)], &mut String::new(), &mut found); } }
        found
    }

    fn follow(&self, state: &Value, way: &mut Way, word: &mut String, found: &mut BTreeMap<String, Way>) {
        let (r, c) = way[way.len() - 1];
        if state["kinds"][r][c] == "ice" { return; }
        let was = word.len();
        word.push_str(state["letters"][r][c].as_str().unwrap());
        let at = self.0.partition_point(|w| w.as_str() < word.as_str());
        if word.len() <= 7 && self.0.get(at).is_some_and(|w| w.starts_with(word.as_str())) {
            if self.0[at] == *word { found.insert(word.clone(), way.clone()); }
            for nr in r.saturating_sub(1)..=(r + 1).min(4) {
                for nc in c.saturating_sub(1)..=(c + 1).min(4) {
                    if !way.contains(&(nr, nc)) { way.push((nr, nc)); self.follow(state, way, word, found); way.pop(); }
                }
            }
        }
        word.truncate(was);
    }
}

fn enter(level: i64) -> Player {
    let mut game = open("goo-speller", 0, 1).unwrap();
    game.act(&json!(["set", { "talk": [], "told": ["start", "land1", "land2", "land3", "end"], "tries": level, "trek": map_of(level, (level.min(LEVELS) - 1) / 8) }])).unwrap();
    game.act(&json!(["spot", if level > LEVELS { "play".into() } else { format!("stop{level}") }])).unwrap();
    game
}

/// Plays a goo with a way of choosing words, and gives the words it took, the naps, and the stars.
fn cheer(words: &Words, level: i64, choose: impl Fn(&Value, &BTreeMap<String, Way>) -> String) -> (usize, i64, i64) {
    let mut game = enter(level);
    for turn in 1..200 {
        let state = game.state();
        let all = words.on(&state);
        assert!(all.len() > 3, "goo {level} has only {} words after {turn}", all.len());
        let word = choose(&state, &all);
        drag(&mut game, &all[&word]);
        let after = game.state();
        assert!(after["grump"].as_i64() < state["grump"].as_i64(), "{word} did nothing to goo {level}: {}", after["says"]);
        assert!(after["letters"].as_array().unwrap().iter().flat_map(|row| row.as_array().unwrap()).all(|l| l != ""), "a letter is missing");
        game.frame(0.05).unwrap(); common::moment(&game);
        if after["phase"] == "cheer" {
            for _ in 0..60 { game.frame(0.05).unwrap(); common::moment(&game); }
            let end = game.state();
            assert_eq!(end["phase"], "won");
            let stars = end["trek"]["stars"].as_array().unwrap().last().unwrap().as_i64().unwrap();
            return (turn, end["naps"].as_i64().unwrap(), stars);
        }
    }
    panic!("goo {level} never cheers up");
}

/// Somebody who sees some of the words there are, four and five letters mostly, and takes care of gloom.
fn fair(state: &Value, all: &BTreeMap<String, Way>) -> String {
    let hates = state["plan"]["hates"].as_str().unwrap();
    let kind = |at: &(usize, usize)| state["kinds"][at.0][at.1].as_str().unwrap().to_string();
    let seen = all.iter().enumerate().filter(|(i, (word, _))| match word.len() { 3 => true, 4 => i % 6 == 0, 5 => i % 12 == 0, _ => i % 50 == 0 });
    let worth = |word: &str, way: &Way| {
        let mut hit = [0, 0, 0, 3, 5, 8, 12, 18][word.len()] as f64;
        for at in way { if kind(at) == "gold" { hit *= 2.0; } }
        if !hates.is_empty() && word.contains(hates) { hit *= 2.0; }
        for at in way { if kind(at) == "gloom" && state["counts"][at.0][at.1].as_i64().unwrap() < 3 { hit += 12.0; } }
        hit
    };
    seen.max_by(|(_, a), (_, b)| worth(a.0, a.1).total_cmp(&worth(b.0, b.1))).map(|(_, (word, _))| word.clone()).unwrap()
}

/// Somebody who takes the first three letters that make a word.
fn careless(_: &Value, all: &BTreeMap<String, Way>) -> String {
    all.keys().min_by_key(|w| w.len()).unwrap().clone()
}

#[test]
fn every_goo_can_be_cheered_up_and_long_words_do_it_better() {
    let words = Words::new();
    let levels: Vec<i64> = (1..=LEVELS).chain([33, 40, 60]).collect();
    let (mut good, mut poor) = (Vec::new(), Vec::new());
    std::thread::scope(|scope| {
        let a = scope.spawn(|| levels.iter().map(|n| cheer(&words, *n, fair)).collect::<Vec<_>>());
        let b = scope.spawn(|| levels.iter().skip(1).step_by(2).map(|n| cheer(&words, *n, careless)).collect::<Vec<_>>());
        (good, poor) = (a.join().unwrap(), b.join().unwrap());
    });
    for (i, n) in levels.iter().enumerate() { println!("{n}: {:?} and {:?}", good[i], (i % 2 == 1).then(|| poor[i / 2])); }
    let stars = |all: &[(usize, i64, i64)]| all.iter().map(|r| r.2).sum::<i64>() as f64 / all.len() as f64;
    println!("{:.2} stars, and {:.2} with short words", stars(&good), stars(&poor));
    assert!(good.iter().filter(|r| r.1 == 0).count() * 10 >= good.len() * 9, "somebody fair naps too often");
    assert!(good.iter().all(|r| r.0 <= 22), "a goo takes too many words");
    assert!(stars(&good) > stars(&poor) + 0.8);
    assert!(poor[12..].iter().filter(|r| r.1 > 0).count() > 2, "short words do too well at the castle");
}

#[test]
fn a_hint_is_always_a_word_and_a_mix_leaves_some() {
    let words = Words::new();
    for level in [1, 12, 20, 30, 41] {
        let mut game = enter(level);
        for _ in 0..12 {
            game.act(&json!(["spot", "hint"])).unwrap();
            game.act(&json!(["spot", "hint"])).unwrap();
            let state = game.state();
            let tip: Way = state["tip"].as_array().unwrap().iter().map(cell).collect();
            let word: String = tip.iter().map(|at| state["letters"][at.0][at.1].as_str().unwrap()).collect();
            assert!(words.on(&state).contains_key(&word), "the hint {word} isn't there");
            game.act(&json!(["spot", "mix"])).unwrap();
            assert!(words.on(&game.state()).len() > 3);
        }
    }
}

#[test]
fn typing_tapping_and_a_word_that_is_none() {
    let mut game = enter(2);
    let board = json!([["C", "A", "T", "X", "X"], ["X", "R", "S", "X", "X"], ["QU", "I", "T", "X", "X"], ["X", "X", "X", "X", "X"], ["X", "X", "X", "X", "X"]]);
    game.act(&json!(["set", { "letters": board }])).unwrap();
    let grump = game.state()["grump"].as_i64().unwrap();
    // Typed, with one letter taken back. It hits twice as hard with the T that this goo can't stand
    game.act(&json!(["type", "quix"])).unwrap_or_default();
    game.act(&json!(["type", "t"])).unwrap_or_default();
    while game.state()["way"].as_array().unwrap().len() > 3 { game.key("Backspace").unwrap(); }
    game.act(&json!(["set", { "way": [[2, 0], [2, 1], [2, 2]], "typed": true }])).unwrap();
    game.key("Enter").unwrap();
    assert_eq!(game.state()["grump"], grump - 10);
    // A word that's none changes nothing but what's said
    game.act(&json!(["set", { "letters": board }])).unwrap();
    drag(&mut game, &[(3, 0), (3, 1), (3, 2)]);
    assert_eq!((game.state()["grump"].clone(), game.state()["words"].clone()), (json!(grump - 10), json!(1)));
    assert!(game.state()["says"].as_str().unwrap().contains("XXX"));
    // Tapped one by one, with the last letter twice
    for at in [(0, 0), (0, 1), (0, 2), (0, 2)] { press_cell(&mut game, at.0, at.1); }
    assert_eq!(game.state()["words"], 2);
}

#[test]
fn a_nap_goes_on_where_it_was_and_a_save_too() {
    let mut game = enter(27);
    game.act(&json!(["set", { "hearts": 1, "left": 1, "turn": 2, "grump": 40 }])).unwrap();
    game.act(&json!(["spot", "mix"])).unwrap();
    let state = game.state();
    assert_eq!((state["naps"].clone(), state["hearts"].clone(), state["grump"].clone(), state["phase"].clone()), (json!(1), json!(5), json!(40), json!("play")));
    let saved = game.save();
    let mut again = open("goo-speller", 0, 1).unwrap();
    assert!(again.restore(&saved).unwrap());
    assert_eq!((again.state()["letters"].clone(), again.state()["trek"]["level"].clone()), (state["letters"].clone(), json!(27)));
}

#[test]
fn everybody_gets_the_same_goo_today() {
    let today = |seed: u64| {
        let mut game = open("goo-speller", 0, seed).unwrap();
        game.set_today(20_811);
        game.act(&json!(["set", { "talk": [], "trek": map_of(3, 0) }])).unwrap();
        game.act(&json!(["spot", "today"])).unwrap();
        (game.state()["letters"].clone(), game.state()["plan"].clone())
    };
    assert_eq!(today(1), today(99));
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    let words = Words::new();
    common::keeps_its_wins("goo-speller", || {
        cheer(&words, 3, fair);
    });
}

/// From the eighth goo on, every second splat costs two hearts, unless a word that hits for 8 or more comes first.
#[test]
fn a_big_splat_costs_two_hearts_and_a_hard_word_stops_it() {
    let words = Words::new();
    let round = |gold: bool| {
        let mut game = enter(8);
        let state = game.state();
        let (pace, turn) = (state["plan"]["pace"].as_i64().unwrap(), state["plan"]["does"].as_array().unwrap().len());
        let all = words.on(&state);
        let (word, way) = all.iter().find(|(w, _)| w.len() == 3 && !w.contains(state["plan"]["hates"].as_str().unwrap())).unwrap();
        let mut kinds = state["kinds"].clone();
        // (Two golden letters make 12 of the 3 that a short word hits for)
        if gold { for at in &way[..2] { kinds[at.0][at.1] = json!("gold"); } }
        game.act(&json!(["set", { "turn": turn, "left": 1, "hearts": 5, "kinds": kinds }])).unwrap();
        drag(&mut game, way);
        assert!(game.state()["grump"].as_i64() < state["grump"].as_i64(), "{word}");
        (game.state()["hearts"].as_i64().unwrap(), game.state()["left"].as_i64().unwrap() == pace)
    };
    assert_eq!((round(false), round(true)), ((3, true), (5, true)));
}
