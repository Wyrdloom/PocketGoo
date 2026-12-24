//! Rule Breaker: the game keeps to its rules as they're worked out here on their own, every level can be done in the turns it
//! says and in no fewer, never without moving a rule, and hints lead home from anywhere.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Player, PointerPhase, Random};
use rules::{Board, Item};
use serde_json::{Value, json};

mod rules {
    use std::{collections::{HashMap, VecDeque}, hash::{BuildHasherDefault, Hasher}};

    #[derive(Default)]
    pub struct Quick(u64);
    impl Hasher for Quick {
        fn write(&mut self, bytes: &[u8]) { for &b in bytes { self.write_u8(b); } }
        fn write_u8(&mut self, b: u8) { self.0 = (self.0.rotate_left(5) ^ u64::from(b)).wrapping_mul(0x517c_c1b7_2722_0a95); }
        fn finish(&self) -> u64 { self.0 ^ (self.0 >> 32) }
    }
    type Seen = HashMap<Vec<Item>, (usize, u8), BuildHasherDefault<Quick>>;

    pub const YOU: u16 = 1;
    pub const GOAL: u16 = 2;
    pub const WALL: u16 = 4;
    pub const DANGER: u16 = 8;
    pub const HOLE: u16 = 16;
    pub const WALKS: u16 = 32;
    pub const PUSH: u16 = 64;
    const GONE: u8 = 255;

    /// A thing or a loose block: what it is, where, and the way it walks.
    #[derive(Clone, Copy, PartialEq, Eq, Hash, PartialOrd, Ord, Debug)]
    pub struct Item { pub kind: u8, pub at: u8, pub way: u8 }

    #[derive(Clone)]
    pub struct Board { pub wide: usize, pub deep: usize, pub rock: Vec<bool>, pub fixed: Vec<(u8, u8)>, pub start: Vec<Item>, pub stiff: bool }

    #[derive(Default, Clone)]
    pub struct Rules { pub does: HashMap<u8, u16>, pub becomes: HashMap<u8, u8> }
    impl Rules { fn of(&self, kind: u8) -> u16 { if is_block(kind) { PUSH } else { self.does.get(&kind).copied().unwrap_or(0) } } }

    pub fn is_block(kind: u8) -> bool { !kind.is_ascii_lowercase() }

    impl Board {
        pub fn rules(&self, items: &[Item]) -> Rules {
            let mut grid = vec![0u8; self.wide * self.deep];
            for &(kind, at) in &self.fixed { grid[at as usize] = kind; }
            for i in items { if i.at != GONE && is_block(i.kind) { grid[i.at as usize] = i.kind; } }
            let (mut on, mut off, mut becomes) = (HashMap::<u8, u16>::new(), HashMap::<u8, u16>::new(), HashMap::new());
            let mut read = |line: Vec<u8>| {
                let (mut who, mut last, mut not) = (0u8, 0u8, false);
                for kind in line.into_iter().chain([0]) {
                    match kind {
                        0 => { who = 0; not = false; }
                        b'0' => not = !not,
                        b'1'..=b'9' => { if who != 0 { *(if not { &mut off } else { &mut on }).entry(who).or_default() |= 1 << (kind - b'1'); } not = false; }
                        _ => {
                            let next = kind.to_ascii_lowercase();
                            if last.is_ascii_uppercase() && who != next { becomes.entry(who).or_insert(next); }
                            who = next; not = false;
                        }
                    }
                    last = kind;
                }
            };
            for r in 0..self.deep { read(grid[r * self.wide..(r + 1) * self.wide].to_vec()); }
            for c in 0..self.wide { read((0..self.deep).map(|r| grid[r * self.wide + c]).collect()); }
            for (who, no) in off { if let Some(does) = on.get_mut(&who) { *does &= !no; } }
            Rules { does: on, becomes }
        }

        fn next(&self, at: u8, way: u8) -> Option<u8> {
            let (r, c) = (at as usize / self.wide, at as usize % self.wide);
            let to = match way { 0 if r > 0 => at - self.wide as u8, 1 if c + 1 < self.wide => at + 1, 2 if r + 1 < self.deep => at + self.wide as u8, 3 if c > 0 => at - 1, _ => return None };
            (!self.rock[to as usize] && !self.fixed.iter().any(|f| f.1 == to)).then_some(to)
        }

        /// Moves something one square, with all it pushes, or nothing at all.
        fn shift(&self, items: &mut [Item], rules: &Rules, i: usize, way: u8) -> bool {
            let mut going = vec![i];
            let mut n = 0;
            while n < going.len() {
                let Some(to) = self.next(items[going[n]].at, way) else { return false };
                for j in 0..items.len() {
                    if items[j].at != to || going.contains(&j) { continue; }
                    let does = rules.of(items[j].kind);
                    if self.stiff && is_block(items[j].kind) { return false; }
                    if does & PUSH != 0 { going.push(j); } else if does & WALL != 0 { return false; }
                }
                n += 1;
            }
            for j in going { items[j].at = self.next(items[j].at, way).unwrap(); }
            true
        }

        /// One turn: 0 to 3 for a way, 4 to wait. Gives how things stand after it, and whether it's won.
        pub fn step(&self, items: &[Item], act: u8) -> (Vec<Item>, bool) {
            let mut all = items.to_vec();
            let rules = self.rules(&all);
            let front = |all: &[Item], what: u16| -> Vec<usize> { (0..all.len()).filter(|&i| all[i].at != GONE && rules.of(all[i].kind) & what != 0).collect() };
            if act < 4 {
                let mut who = front(&all, YOU);
                who.sort_by_key(|&i| if act == 1 || act == 2 { -(all[i].at as i32) } else { all[i].at as i32 });
                for i in who { if self.shift(&mut all, &rules, i, act) { all[i].way = act; } }
            }
            let mut who = front(&all, WALKS);
            who.sort_by_key(|&i| (all[i].at, all[i].kind));
            for i in who {
                let way = all[i].way;
                if !self.shift(&mut all, &rules, i, way) { let back = (way + 2) % 4; if self.shift(&mut all, &rules, i, back) { all[i].way = back; } }
            }
            let rules = self.rules(&all);
            for i in 0..all.len() { if all[i].at != GONE && !is_block(all[i].kind) { if let Some(&to) = rules.becomes.get(&all[i].kind) { all[i].kind = to; } } }
            for i in 0..all.len() {
                if all[i].at == GONE || is_block(all[i].kind) || rules.of(all[i].kind) & HOLE == 0 { continue; }
                if let Some(j) = (0..all.len()).find(|&j| j != i && all[j].at == all[i].at) { all[i].at = GONE; all[j].at = GONE; }
            }
            let rules = self.rules(&all);
            let meets = |all: &[Item], i: usize, what: u16| all[i].at != GONE && !is_block(all[i].kind) && rules.of(all[i].kind) & YOU != 0 && (0..all.len()).any(|j| j != i && all[j].at == all[i].at && !is_block(all[j].kind) && rules.of(all[j].kind) & what != 0);
            for i in 0..all.len() { if meets(&all, i, DANGER) { all[i].at = GONE; } }
            let won = (0..all.len()).any(|i| meets(&all, i, GOAL));
            (all, won)
        }

        /// The fewest turns to the end, as letters, and how many ways things can stand were looked at. None when there's no way.
        pub fn solve(&self, most: usize) -> (Option<String>, usize) {
            let tidy = |items: &[Item], walks: bool| { let mut all: Vec<Item> = items.iter().filter(|i| i.at != GONE).map(|i| if walks { *i } else { Item { way: 0, ..*i } }).collect(); all.sort(); all };
            let walks = self.start.iter().any(|i| i.kind == b'6') || self.fixed.iter().any(|f| f.0 == b'6');
            // (Which way someone walked last only matters when things can walk by themselves)
            let first = self.start.clone();
            let mut seen = Seen::default();
            let mut list = vec![first.clone()];
            seen.insert(tidy(&first, walks), (0, 9));
            let mut from = vec![(0usize, 9u8)];
            let mut queue = VecDeque::from([0usize]);
            while let Some(i) = queue.pop_front() {
                for act in 0..if walks { 5 } else { 4 } {
                    let (next, won) = self.step(&list[i], act);
                    if won {
                        let mut way = vec![act]; let mut at = i;
                        while from[at].1 != 9 { way.push(from[at].1); at = from[at].0; }
                        way.reverse();
                        return (Some(way.iter().map(|&a| b"urdlw"[a as usize] as char).collect()), list.len());
                    }
                    let key = tidy(&next, walks);
                    if key == tidy(&list[i], walks) || seen.contains_key(&key) { continue; }
                    if self.nobody(&next) { continue; }
                    seen.insert(key, (i, act));
                    list.push(next); from.push((i, act)); queue.push_back(list.len() - 1);
                    if list.len() > most { return (None, usize::MAX); }
                }
            }
            (None, list.len())
        }
        pub fn nobody(&self, items: &[Item]) -> bool { let rules = self.rules(items); !items.iter().any(|i| i.at != GONE && !is_block(i.kind) && rules.of(i.kind) & YOU != 0) }
    }
}

const KEYS: [&str; 5] = ["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft", "w"];

fn data() -> Value {
    serde_json::from_str(&common::read("rule-breaker", "game.json")).unwrap()
}

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}

/// A level at its start, with all the story told.
fn at_level(level: i64) -> Player {
    let told: Vec<String> = data()["content"]["tale"].as_object().unwrap().keys().cloned().collect();
    let mut game = open("rule-breaker", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told, "trek": common::map_of(level, 0) }));
    press_spot(&mut game, "play");
    assert_eq!(game.state()["trek"]["level"], level);
    game
}

/// The level that's open, as the rules here see it.
fn board(game: &Player) -> (Board, Vec<Item>) {
    let s = game.state();
    let number = |v: &Value| v.as_i64().unwrap();
    let kind = |v: &Value| v.as_str().unwrap().as_bytes()[0];
    let all: Vec<Item> = s["all"].as_array().unwrap().iter().map(|k| Item { kind: kind(&k[0]), at: number(&k[1]) as u8, way: number(&k[2]) as u8 }).collect();
    let board = Board {
        wide: number(&s["wide"]) as usize,
        deep: number(&s["deep"]) as usize,
        rock: s["rock"].as_array().unwrap().iter().map(|r| r == true).collect(),
        fixed: s["fixed"].as_array().unwrap().iter().map(|f| (kind(&f[0]), number(&f[1]) as u8)).collect(),
        start: all.clone(),
        stiff: false,
    };
    (board, all)
}

fn key(game: &mut Player, act: usize) {
    game.key(KEYS[act]).unwrap();
    game.key_up(KEYS[act]);
}

fn follow(game: &mut Player, way: &str) {
    for step in way.bytes() {
        key(game, b"urdlw".iter().position(|&l| l == step).unwrap());
    }
}

fn to_the_end(game: &mut Player) {
    for _ in 0..200 {
        if game.state()["trek"]["screen"] == "end" {
            return;
        }
        game.frame(0.05).unwrap(); common::moment(&game);
    }
    panic!("the level never ends: {}", game.state()["won"]);
}

fn each(levels: std::ops::RangeInclusive<i64>, run: impl Fn(i64) + Sync) {
    let levels: Vec<i64> = levels.collect();
    std::thread::scope(|scope| {
        for n in 0..3 {
            let (levels, run) = (&levels, &run);
            scope.spawn(move || levels.iter().skip(n).step_by(3).for_each(|&level| run(level)));
        }
    });
}

#[test]
fn every_level_by_hand_takes_the_turns_it_says_and_no_fewer() {
    assert!(data()["content"]["levels"].as_array().unwrap().len() >= 40);
    each(1..=46, |level| {
        let mut game = at_level(level);
        let way = game.state()["way"].as_str().unwrap().to_string();
        let (board, _) = board(&game);
        let (best, _) = board.solve(400_000);
        assert_eq!(best.expect("a way").len(), way.len(), "level {level} has a shorter way");
        // The idea of each level is to move a rule: with every block held still there's no way at all
        let stiff = Board { stiff: true, ..board };
        assert!(stiff.solve(400_000).0.is_none(), "level {level} can be done without moving a rule");
        follow(&mut game, &way);
        to_the_end(&mut game);
        assert_eq!(game.state()["won"], 3, "level {level}");
        assert_eq!(game.state()["trek"]["stars"][level as usize - 1], 3);
    });
}

#[test]
fn each_land_brings_its_own_block() {
    // (The first is about rules themselves, and the sixth about two pictures side by side)
    let lands = data()["content"]["lands"].clone();
    let mut level = 1;
    for (land, news) in ["", "4", "7", "5", "1", "", "6", "0"].iter().enumerate() {
        for _ in 0..lands[land]["many"].as_i64().unwrap() {
            let (board, all) = board(&at_level(level));
            let has = |kind: u8| all.iter().any(|i| i.kind == kind) || board.fixed.iter().any(|f| f.0 == kind);
            assert!(news.bytes().all(has), "level {level} has no {news}");
            assert!(land > 1 || !has(b'7'), "level {level} has a block from a later land");
            level += 1;
        }
    }
    assert_eq!(level, 47);
}

#[test]
fn the_game_keeps_to_the_rules() {
    each(1..=110, |level| {
        let mut game = at_level(level);
        let (board, mut all) = board(&game);
        let mut random = Random::new(level as u64 * 7 + 3);
        for turn in 0..70 {
            let act = random.below(5);
            let (next, won) = board.step(&all, act as u8);
            key(&mut game, act);
            let (_, now) = self::board(&game);
            let same = |a: &Item, b: &Item| a.kind == b.kind && a.at == b.at && (a.way == b.way || a.at == 255);
            assert!(now.len() == next.len() && now.iter().zip(&next).all(|(a, b)| same(a, b)), "level {level}, turn {turn}, {}:\n{:?}\n{now:?}\n{next:?}", KEYS[act], all);
            assert_eq!(game.state()["won"] != 0, won, "level {level}, turn {turn}");
            if won || board.nobody(&next) {
                break;
            }
            all = next;
        }
    });
}

#[test]
fn remixes_can_be_done_and_need_a_rule_moved() {
    each(47..=170, |level| {
        let mut game = at_level(level);
        let way = game.state()["way"].as_str().unwrap().to_string();
        let (board, _) = board(&game);
        assert!(Board { stiff: true, ..board }.solve(400_000).0.is_none(), "remix {level} can be done without moving a rule");
        follow(&mut game, &way);
        to_the_end(&mut game);
        assert_eq!(game.state()["won"], 3, "remix {level}");
    });
}

#[test]
fn hints_lead_home_after_any_turns() {
    each(1..=60, |level| {
        let mut game = at_level(level);
        let mut random = Random::new(level as u64 * 31);
        for _ in 0..12 {
            if game.state()["won"] == 0 {
                key(&mut game, random.below(4));
            }
        }
        let mut presses = 0;
        while game.state()["won"] == 0 {
            press_spot(&mut game, "hint");
            presses += 1;
            assert!(presses < 130, "level {level}'s hints go on forever");
        }
        to_the_end(&mut game);
        press_spot(&mut game, "on");
        assert_eq!(game.state()["trek"]["level"], level + 1);
    });
}

#[test]
fn walking_anywhere_wins_little() {
    let won = std::sync::atomic::AtomicUsize::new(0);
    each(1..=46, |level| {
        let mut game = at_level(level);
        let mut random = Random::new(level as u64 * 5 + 1);
        for _ in 0..60 {
            if game.state()["won"] != 0 {
                won.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                return;
            }
            if game.spots().iter().any(|s| s.id == "undo") && random.below(6) == 0 && game.state()["past"].as_array().unwrap().len() > 1 {
                press_spot(&mut game, "undo");
            }
            key(&mut game, random.below(4));
        }
    });
    let won = won.into_inner();
    assert!(won <= 6, "careless play won {won} of 46");
}

#[test]
fn a_saved_level_goes_on_and_undo_goes_all_the_way_back() {
    let mut game = at_level(10);
    let first = game.state();
    let mut random = Random::new(8);
    for _ in 0..90 {
        let was = game.state()["past"].as_array().unwrap().len();
        key(&mut game, random.below(4));
        if game.state()["won"] != 0 || game.spots().len() < 3 { panic!("won by chance") }
        // (Nobody's left to move: back one, as the game says)
        let (board, all) = board(&game);
        if board.nobody(&all) && game.state()["past"].as_array().unwrap().len() > was {
            press_spot(&mut game, "undo");
        }
    }
    let saved = game.save();
    let mut again = open("rule-breaker", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    again.frame(0.1).unwrap();
    assert_eq!(again.state()["all"], game.state()["all"]);
    while !again.state()["past"].as_array().unwrap().is_empty() {
        press_spot(&mut again, "undo");
    }
    assert_eq!((&again.state()["all"], &again.state()["does"]), (&first["all"], &first["does"]));
}

#[test]
fn todays_is_the_same_for_everybody_and_counts_once() {
    let play = || {
        let mut game = at_level(1);
        press_spot(&mut game, "map");
        press_spot(&mut game, "today");
        game
    };
    let (mut a, b) = (play(), play());
    assert_eq!((&a.state()["trek"]["level"], &a.state()["all"]), (&json!(0), &b.state()["all"]));
    let way = a.state()["way"].as_str().unwrap().to_string();
    follow(&mut a, &way);
    to_the_end(&mut a);
    assert_eq!(a.state()["diary"]["streak"], 1);
}

#[test]
fn a_finger_walks_and_goes_on_while_it_stays_out() {
    let mut game = at_level(1);
    game.pointer(PointerPhase::Down, 0.5, 0.9).unwrap();
    game.pointer(PointerPhase::Move, 0.6, 0.9).unwrap();
    let after_one = game.state()["past"].as_array().unwrap().len();
    for _ in 0..20 {
        game.frame(0.05).unwrap(); common::moment(&game);
    }
    game.pointer(PointerPhase::Up, 0.6, 0.9).unwrap();
    let after = game.state()["past"].as_array().unwrap().len();
    assert!(after_one == 1 && after > 2, "{after_one}, then {after}");
    for _ in 0..20 {
        game.frame(0.05).unwrap(); common::moment(&game);
    }
    assert_eq!(game.state()["past"].as_array().unwrap().len(), after, "it stops with the finger");
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("rule-breaker", || {
        let mut game = at_level(2);
        let way = game.state()["way"].as_str().unwrap().to_string();
        follow(&mut game, &way);
        to_the_end(&mut game);
    });
}
