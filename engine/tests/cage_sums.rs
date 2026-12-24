//! Cage Sums: every board has one answer that's found by reasoning alone, hints say why and finish any board, and a win is
//! kept with the last number.

mod common;
use common::{map_of, open, press_spot, read};
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};

/* ---- The rules, and a solver that only takes steps a person would ---- */

/// A board as game.json writes it: how many squares are in a row, the answer, then `-`, and a letter for each square's cage.
/// Squares count from the top left, row by row, and the regions are the rows, then the columns, and then the boxes.
#[derive(Clone, Debug)]
struct Board {
    n: usize,
    right: Vec<u8>,
    cage: Vec<usize>,
    cages: Vec<Vec<usize>>,
    regions: Vec<Vec<usize>>,
}

/// How high and how wide a box is.
fn box_of(n: usize) -> (usize, usize) {
    match n { 4 => (2, 2), 6 => (2, 3), _ => (3, 3) }
}

/// A step: how hard it is, where, and which digit.
type Step = (usize, usize, u8);

/// What's left for a cage: what each of its empty squares may be, and the digits it can't do without.
struct Fit { may: Vec<u16>, must: u16 }

impl Board {
    fn new(n: usize, right: Vec<u8>, cage: Vec<usize>) -> Self {
        let mut cages = vec![Vec::new(); cage.iter().max().unwrap() + 1];
        for (at, c) in cage.iter().enumerate() { cages[*c].push(at); }
        let (high, wide) = box_of(n);
        let mut regions = vec![Vec::new(); n * 3];
        for at in 0..n * n {
            let (r, c) = (at / n, at % n);
            for k in [r, n + c, n * 2 + r / high * high + c / wide] { regions[k].push(at); }
        }
        Self { n, right, cage, cages, regions }
    }
    fn read(text: &str) -> Self {
        let n = usize::from(text.as_bytes()[0] - b'0');
        let (right, cage) = text[1..].split_once('-').unwrap();
        Self::new(n, right.bytes().map(|b| b - b'0').collect(), cage.bytes().map(|b| usize::from(if b >= b'a' { b - b'a' + 26 } else { b - b'A' })).collect())
    }
    fn text(&self) -> String {
        format!("{}{}-{}", self.n, self.right.iter().map(u8::to_string).collect::<String>(), self.cage.iter().map(|c| char::from(if *c >= 26 { b'a' + *c as u8 - 26 } else { b'A' + *c as u8 })).collect::<String>())
    }
    fn sum(&self, cage: usize) -> i32 {
        self.cages[cage].iter().map(|&at| i32::from(self.right[at])).sum()
    }
    fn total(&self) -> i32 {
        (self.n * (self.n + 1) / 2) as i32
    }
    /// What squares may be by their row, column, box, and cage, as bits: 0 for those with a digit.
    fn free(&self, set: &[u8]) -> Vec<u16> {
        let seen = |cells: &[usize]| cells.iter().fold(0, |m, &at| m | 1u16 << set[at]);
        let regions: Vec<u16> = self.regions.iter().map(|r| seen(r)).collect();
        let cages: Vec<u16> = self.cages.iter().map(|c| seen(c)).collect();
        let all = (1u16 << (self.n + 1)) - 2;
        (0..set.len()).map(|at| if set[at] > 0 { 0 } else { self.around(at).iter().fold(all & !cages[self.cage[at]], |m, &r| m & !regions[r]) }).collect()
    }
    fn around(&self, at: usize) -> [usize; 3] {
        let (high, wide) = box_of(self.n);
        let (r, c) = (at / self.n, at % self.n);
        [r, self.n + c, self.n * 2 + r / high * high + c / wide]
    }
    /// Which of those can still make up the cage's sum.
    fn fit(&self, set: &[u8], free: &[u16], cage: usize) -> Fit {
        fn go(free: &[u16], i: usize, rest: i32, used: u16, out: &mut Fit) -> bool {
            if i == free.len() {
                if rest == 0 { out.must &= used; }
                return rest == 0;
            }
            let mut any = false;
            for d in 1..10 {
                if d <= rest && free[i] & !used & 1 << d != 0 && go(free, i + 1, rest - d, used | 1 << d, out) { out.may[i] |= 1 << d; any = true; }
            }
            any
        }
        let empty: Vec<u16> = self.cages[cage].iter().filter(|&&at| set[at] == 0).map(|&at| free[at]).collect();
        let rest = self.sum(cage) - self.cages[cage].iter().map(|&at| i32::from(set[at])).sum::<i32>();
        let mut out = Fit { may: vec![0; empty.len()], must: u16::MAX };
        go(&empty, 0, rest, 0, &mut out);
        out
    }
    fn step(&self, set: &[u8], most: usize) -> Option<Step> {
        let digit = |bits: u16| bits.trailing_zeros() as u8;
        let empty = |cells: &[usize]| cells.iter().copied().filter(|&at| set[at] == 0).collect::<Vec<_>>();
        let held = |cells: &[usize]| cells.iter().map(|&at| i32::from(set[at])).sum::<i32>();
        // 0: the last square of a cage
        for (k, cage) in self.cages.iter().enumerate() {
            if let [at] = empty(cage)[..] { return Some((0, at, (self.sum(k) - held(cage)) as u8)); }
        }
        // 1: the last square of a row, a column, or a box
        for region in &self.regions {
            if let [at] = empty(region)[..] { return Some((1, at, (self.total() - held(region)) as u8)); }
        }
        // 2: only one digit fits, by what's around it and by its cage's sum
        let free = self.free(set);
        let mut may = free.clone();
        let mut must = Vec::new();
        for (k, cage) in self.cages.iter().enumerate() {
            let fit = self.fit(set, &free, k);
            for (at, bits) in empty(cage).into_iter().zip(&fit.may) { may[at] = *bits; }
            must.push(fit.must);
        }
        if most >= 2 && let Some(at) = (0..set.len()).find(|&at| may[at].count_ones() == 1) { return Some((2, at, digit(may[at]))); }
        // 3: a region can only have a digit in one place
        let places = |may: &[u16], region: usize, d: u8| self.regions[region].iter().copied().filter(|&at| may[at] & 1 << d != 0).collect::<Vec<_>>();
        if most >= 3 {
            for region in 0..self.regions.len() {
                for d in 1..=self.n as u8 { if let [at] = places(&may, region, d)[..] { return Some((3, at, d)); } }
            }
        }
        // 4: all of a region but one square is in whole cages, or its cages reach out of it by one square
        if most >= 4 {
            for region in &self.regions {
                let mut cages: Vec<usize> = Vec::new();
                for &at in region { if !cages.contains(&self.cage[at]) { cages.push(self.cage[at]); } }
                let whole = |k: usize| self.cages[k].iter().all(|at| region.contains(at));
                let left: Vec<usize> = region.iter().copied().filter(|&at| !whole(self.cage[at])).collect();
                if let [at] = empty(&left)[..] {
                    let sums: i32 = cages.iter().filter(|&&k| whole(k)).map(|&k| self.sum(k)).sum();
                    return Some((4, at, (self.total() - sums - held(&left)) as u8));
                }
                let out: Vec<usize> = cages.iter().flat_map(|&k| &self.cages[k]).copied().filter(|at| !region.contains(at)).collect();
                if let [at] = empty(&out)[..] { return Some((4, at, (cages.iter().map(|&k| self.sum(k)).sum::<i32>() - self.total() - held(&out)) as u8)); }
            }
        }
        // 5: some squares must have a digit or two, so others in their region don't, and that settles one
        if most >= 5 {
            for (r, region) in self.regions.iter().enumerate() {
                for (i, &a) in region.iter().enumerate() {
                    if may[a].count_ones() != 2 { continue; }
                    for &b in &region[i + 1..] { if may[b] == may[a] && let Some((at, d)) = self.without(set, &may, &[a, b], may[a], r) { return Some((5, at, d)); } }
                }
            }
            for (k, cage) in self.cages.iter().enumerate() {
                for d in 1..=self.n as u8 {
                    if must[k] == u16::MAX || must[k] & 1 << d == 0 { continue; }
                    let has: Vec<usize> = cage.iter().copied().filter(|&at| may[at] & 1 << d != 0).collect();
                    for r in self.around(has[0]) { if has.iter().all(|at| self.regions[r].contains(at)) && let Some((at, d)) = self.without(set, &may, &has, 1 << d, r) { return Some((5, at, d)); } }
                }
            }
            for region in 0..self.regions.len() {
                for d in 1..=self.n as u8 {
                    let has = places(&may, region, d);
                    if has.is_empty() || has.len() > 3 { continue; }
                    for r in self.around(has[0]) { if r != region && has.iter().all(|at| self.regions[r].contains(at)) && let Some((at, d)) = self.without(set, &may, &has, 1 << d, r) { return Some((5, at, d)); } }
                }
            }
        }
        None
    }
    /// What's settled once some digits are nowhere in a region but in the squares that must have them.
    fn without(&self, set: &[u8], may: &[u16], has: &[usize], bits: u16, region: usize) -> Option<(usize, u8)> {
        let mut less = may.to_vec();
        let mut cages: Vec<usize> = Vec::new();
        for &at in &self.regions[region] {
            if has.contains(&at) || less[at] & bits == 0 { continue; }
            less[at] &= !bits;
            if !cages.contains(&self.cage[at]) { cages.push(self.cage[at]); }
        }
        let mut touched = Vec::new();
        for k in cages {
            let empty: Vec<usize> = self.cages[k].iter().copied().filter(|&at| set[at] == 0).collect();
            let fit = self.fit(set, &less, k);
            for (at, m) in empty.into_iter().zip(fit.may) { less[at] = m; touched.push(at); }
        }
        if let Some(&at) = touched.iter().find(|&&at| less[at].count_ones() == 1) { return Some((at, less[at].trailing_zeros() as u8)); }
        for at in touched {
            for d in 1..=self.n as u8 {
                if may[at] & !less[at] & 1 << d == 0 { continue; }
                for r in self.around(at) {
                    let mut places = self.regions[r].iter().filter(|&&at| less[at] & 1 << d != 0);
                    if let (Some(&one), None) = (places.next(), places.next()) { return Some((one, d)); }
                }
            }
        }
        None
    }
    /// Takes every step no harder than `most`: the digits then, and how many of each kind it took.
    fn solve(&self, most: usize) -> (Vec<u8>, [usize; 6]) {
        let mut set = vec![0; self.n * self.n];
        let mut used = [0; 6];
        while let Some((kind, at, d)) = self.step(&set, most) { used[kind] += 1; set[at] = d; }
        (set, used)
    }
    /// How many answers there are, up to 2, by trying what fits in the square with the fewest choices.
    fn answers(&self, set: &mut Vec<u8>) -> usize {
        let mut may = self.free(set);
        for k in 0..self.cages.len() {
            let fit = self.fit(set, &may.clone(), k);
            for (at, m) in self.cages[k].iter().filter(|&&at| set[at] == 0).zip(fit.may) { may[*at] = m; }
        }
        let Some(at) = (0..set.len()).filter(|&at| set[at] == 0).min_by_key(|&at| may[at].count_ones()) else { return 1 };
        let mut found = 0;
        for d in 1..=self.n as u8 {
            if may[at] & 1 << d == 0 { continue; }
            set[at] = d;
            found += self.answers(set);
            set[at] = 0;
            if found > 1 { break; }
        }
        found
    }
}

/// Fills a grid at random.
fn fill(random: &mut Random, n: usize) -> Vec<u8> {
    let plain = Board::new(n, vec![0; n * n], (0..n * n).collect());
    fn go(board: &Board, random: &mut Random, set: &mut Vec<u8>) -> bool {
        let may = board.free(set);
        let Some(at) = (0..set.len()).filter(|&at| set[at] == 0).min_by_key(|&at| may[at].count_ones()) else { return true };
        let mut digits: Vec<u8> = (1..=board.n as u8).filter(|d| may[at] & 1 << d != 0).collect();
        while !digits.is_empty() {
            set[at] = digits.swap_remove(random.below(digits.len()));
            if go(board, random, set) { return true; }
        }
        set[at] = 0;
        false
    }
    let mut set = vec![0; n * n];
    assert!(go(&plain, random, &mut set));
    set
}

fn beside(n: usize, at: usize) -> impl Iterator<Item = usize> {
    [(at % n > 0).then(|| at - 1), (at % n + 1 < n).then(|| at + 1), at.checked_sub(n), (at + n < n * n).then(|| at + n)].into_iter().flatten()
}

/// Makes a board whose hardest step is `hard`, with at least `least` steps of that kind, and at most `ones` cages of one square.
fn make(random: &mut Random, n: usize, large: usize, hard: usize, least: usize, ones: usize) -> Board {
    loop {
        let right = fill(random, n);
        let mut cage = vec![usize::MAX; n * n];
        let mut many = 0;
        while let Some(first) = random.pick(&(0..n * n).filter(|&at| cage[at] == usize::MAX).collect::<Vec<_>>()).copied() {
            let mut cells = vec![first];
            let size = 2 + random.below(large - 1);
            while cells.len() < size {
                let next: Vec<usize> = cells.iter().flat_map(|&at| beside(n, at)).filter(|&at| cage[at] == usize::MAX && !cells.contains(&at) && cells.iter().all(|&c| right[c] != right[at])).collect();
                let Some(at) = random.pick(&next) else { break };
                cells.push(*at);
            }
            for at in cells { cage[at] = many; }
            many += 1;
        }
        // Where it needs a guess, a square gets a cage to itself, until it doesn't
        let done = loop {
            let mut next = std::collections::BTreeMap::new();
            // (Cages count from the top left)
            for c in &mut cage { let k = next.len(); *c = *next.entry(*c).or_insert(k); }
            let board = Board::new(n, right.clone(), cage.clone());
            if board.cages.iter().filter(|c| c.len() == 1).count() > ones || board.cages.len() > 52 { break None; }
            let (set, used) = board.solve(hard);
            if set == right { break (used[hard] >= least).then_some(board); }
            let stuck: Vec<usize> = (0..n * n).filter(|&at| {
                let rest: Vec<usize> = board.cages[cage[at]].iter().copied().filter(|&c| c != at).collect();
                let mut seen: Vec<usize> = rest.first().copied().into_iter().collect();
                let mut i = 0;
                while i < seen.len() { for c in beside(n, seen[i]) { if rest.contains(&c) && !seen.contains(&c) { seen.push(c); } } i += 1; }
                set[at] == 0 && !rest.is_empty() && seen.len() == rest.len()
            }).collect();
            let Some(at) = random.pick(&stuck) else { break None };
            cage[*at] = n * n + 1;
        };
        if let Some(board) = done { return board; }
    }
}

/// Prints the boards for game.json.
#[test]
#[ignore = "It only makes the boards"]
fn make_boards() {
    let mut random = Random::new(20261224);
    let mut levels = Vec::new();
    for (n, large, hard, least, ones, many) in [
        (4, 2, 2, 2, 4, 2), (4, 3, 2, 3, 2, 3), (4, 3, 3, 1, 1, 3), (6, 2, 2, 4, 6, 2),
        (6, 3, 3, 2, 4, 6), (6, 3, 4, 1, 2, 4),
        (6, 4, 4, 1, 1, 4), (6, 4, 5, 1, 0, 6),
        (9, 3, 3, 5, 9, 3), (9, 3, 4, 1, 5, 3), (9, 4, 5, 1, 5, 2), (9, 4, 5, 3, 3, 2),
    ] {
        for _ in 0..many {
            let now = std::time::Instant::now();
            levels.push(make(&mut random, n, large, hard, least, ones).text());
            println!("{n} {hard} {:?}", now.elapsed());
        }
    }
    let mut more = Vec::new();
    for i in 0..240 {
        let (n, large, hard, least, ones) = [(6, 4, 4, 1, 1), (9, 3, 4, 1, 6), (6, 4, 5, 1, 0), (9, 4, 5, 1, 5), (6, 3, 4, 1, 1), (9, 4, 5, 2, 4)][i % 6];
        more.push(make(&mut random, n, large, hard, least, ones).text());
    }
    std::fs::write(std::env::var("OUT").unwrap(), json!({ "levels": levels, "more": more }).to_string()).unwrap();
}

/* ---- The game ---- */

const LEVELS: i64 = 40;

fn boards(list: &str) -> Vec<Board> {
    let data: Value = serde_json::from_str(&read("cage-sums", "game.json")).unwrap();
    data["content"][list].as_array().unwrap().iter().map(|text| Board::read(text.as_str().unwrap())).collect()
}

/// A level at its start, with all the story told. Today's is 0.
fn at_level(level: i64) -> Player {
    let mut game = open("cage-sums", 0, 5).unwrap();
    game.set_today(20_811);
    game.act(&json!(["set", { "talk": [], "told": ["start", "end", "wild"], "trek": map_of(level.max(1), 0) }])).unwrap();
    press_spot(&mut game, if level == 0 { "today" } else { "play" });
    assert_eq!(game.state()["trek"]["level"], level);
    game
}

fn numbers(value: &Value) -> Vec<i64> {
    value.as_array().unwrap().iter().map(|v| v.as_i64().unwrap()).collect()
}

fn squares(value: &Value) -> Vec<u8> {
    value.as_array().unwrap().iter().flat_map(numbers).map(|d| d as u8).collect()
}

/// The board that's being played, as it stands in the game.
fn board_of(game: &Player) -> Board {
    let state = game.state();
    // (Seen from another side, cages count in another order, which the game keeps)
    let board = Board::new(state["size"].as_u64().unwrap() as usize, squares(&state["solution"]), numbers(&state["cage"]).into_iter().map(|c| c as usize).collect());
    assert_eq!(numbers(&state["sums"]), (0..board.cages.len()).map(|k| i64::from(board.sum(k))).collect::<Vec<_>>());
    board
}

fn set_of(game: &Player) -> Vec<u8> {
    squares(&game.state()["digits"])
}

fn key(game: &mut Player, key: &str) {
    game.key(key).unwrap();
    game.key_up(key);
    game.items(true).unwrap();
    common::moment(game);
}

/// Puts a digit in a square: by taps, by typing, or as a controller does.
fn put(game: &mut Player, at: usize, digit: u8, how: usize) {
    let n = game.state()["size"].as_u64().unwrap() as usize;
    if how == 0 {
        let size = 0.94 / n as f32;
        common::press(game, 0.03 + (at % n) as f32 * size + size / 2.0, 0.302 + (at / n) as f32 * size + size / 2.0);
        press_spot(game, &digit.to_string());
        return;
    }
    let place = |game: &Player, name: &str| game.state()[name].as_i64().unwrap() as usize;
    while place(game, "row") != at / n { let down = place(game, "row") < at / n; key(game, if down { "ArrowDown" } else { "ArrowUp" }); }
    while place(game, "col") != at % n { let right = place(game, "col") < at % n; key(game, if right { "ArrowRight" } else { "ArrowLeft" }); }
    if how == 1 { return key(game, &digit.to_string()); }
    key(game, " ");
    while place(game, "dial") + 1 != digit as usize { key(game, "ArrowRight"); }
    key(game, " ");
}

fn end(game: &mut Player) {
    for _ in 0..100 {
        if game.state()["trek"]["screen"] == "end" { return; }
        game.frame(0.05).unwrap();
        common::moment(game);
    }
    panic!("the level never ends");
}

#[test]
fn every_board_has_one_answer_that_reasoning_finds() {
    let (levels, more) = (boards("levels"), boards("more"));
    assert_eq!((levels.len(), more.len()), (LEVELS as usize, 240));
    let mut hardest = Vec::new();
    for (i, board) in levels.iter().chain(&more).enumerate() {
        for region in &board.regions { assert_eq!(region.iter().fold(0, |m, &at| m | 1 << board.right[at]), (1 << (board.n + 1)) - 2, "board {i}"); }
        for cage in &board.cages { assert!(cage.iter().all(|a| cage.iter().all(|b| a == b || board.right[*a] != board.right[*b])), "a cage of board {i} has a number twice"); }
        let (set, used) = board.solve(5);
        assert_eq!(set, board.right, "board {i} needs a guess: {}", board.text());
        hardest.push(used.iter().rposition(|n| *n > 0).unwrap());
        assert_eq!(board.answers(&mut vec![0; board.right.len()]), 1, "board {i}: {}", board.text());
    }
    // Easy ones first, and small ones
    assert!(hardest[..10].iter().all(|k| *k < 4) && hardest[38..40].iter().all(|k| *k == 5), "{hardest:?}");
    assert!(levels.windows(2).all(|two| two[0].n <= two[1].n));
    let different: std::collections::HashSet<_> = levels.iter().chain(&more).map(Board::text).collect();
    assert_eq!(different.len(), 280);
}

const WHY: [&str; 6] = ["cage", "line", "only", "place", "total", "pair"];

#[test]
fn hints_give_a_true_reason_and_finish_every_board() {
    let mut seen = std::collections::BTreeSet::new();
    let mut slowest = std::time::Duration::ZERO;
    // (Past 280, the boards come round again from their other sides)
    for level in [0, 1, 2, 4, 7, 9, 12, 17, 20, 24, 27, 30, 34, 38, 39, 126, 681, 1235, 1789, 2066] {
        let mut game = at_level(level);
        let board = board_of(&game);
        for _ in 0..100 {
            if game.state()["won"] != 0 { break; }
            let set = set_of(&game);
            let now = std::time::Instant::now();
            press_spot(&mut game, "hint");
            slowest = slowest.max(now.elapsed());
            let tip = game.state()["tip"].clone();
            assert_eq!(set_of(&game), set, "the first press only shows it");
            // The same step, for the same reason, as the solver here finds by itself
            let (kind, at, digit) = board.step(&set, 5).unwrap();
            assert_eq!((&tip["why"], &tip["set"]), (&json!(WHY[kind]), &json!([[at, digit]])), "level {level}: {tip}");
            assert_eq!(digit, board.right[at], "level {level}: {tip}");
            assert!(tip["says"].as_str().unwrap().len() < 125, "{tip}");
            seen.insert(kind);
            press_spot(&mut game, "hint");
        }
        assert!([1, 2].contains(&game.state()["won"].as_i64().unwrap()), "hints don't finish level {level}, or cost nothing");
        end(&mut game);
    }
    println!("the slowest hint took {slowest:?}");
    assert_eq!(seen.len(), 6, "{seen:?}");
}

#[test]
fn a_board_is_filled_by_taps_by_typing_or_with_a_controller() {
    for level in [0, 1, 3, 9, 14, 20, 28, 37, 40, 321, 1301] {
        let mut game = at_level(level);
        let board = board_of(&game);
        for (at, digit) in board.right.iter().enumerate() {
            assert_eq!(game.state()["won"], 0);
            put(&mut game, at, *digit, level as usize % 3);
            assert_eq!(set_of(&game)[at], *digit, "level {level}, square {at}");
        }
        assert_eq!(game.state()["won"], 3, "level {level}");
        end(&mut game);
        if level > 0 {
            assert_eq!(game.state()["trek"]["reached"], level + 1);
            if level < LEVELS {
                press_spot(&mut game, "on");
                assert_eq!(game.state()["trek"]["level"], level + 1);
            }
        } else {
            assert_eq!(game.state()["diary"]["streak"], 1);
        }
    }
}

#[test]
fn notes_go_where_a_number_rules_them_out_and_undo_brings_them_back() {
    let mut game = at_level(12);
    let board = board_of(&game);
    let notes = |game: &Player| game.state()["notes"].clone();
    let first = (set_of(&game), notes(&game));
    key(&mut game, "n");
    for at in [1, 6, 35] { put(&mut game, at, 4, 1); }
    // (Two notes in one square, and one of them taken out again)
    put(&mut game, 1, 2, 0);
    put(&mut game, 1, 2, 0);
    let noted = notes(&game);
    assert_eq!((&noted[0][1], &noted[1][0], &noted[5][5]), (&json!([4]), &json!([4]), &json!([4])));
    key(&mut game, "n");
    put(&mut game, 0, 4, 1);
    // The square beside it and the one below it see it, and the far corner doesn't
    assert_eq!((&notes(&game)[0][1], &notes(&game)[1][0], &notes(&game)[5][5]), (&json!([]), &json!([]), &json!([4])));
    assert_ne!(board.cage[0], board.cage[35]);
    let mut again = open("cage-sums", 0, 5).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    assert_eq!(again.state(), game.state());
    key(&mut again, "z");
    assert_eq!((set_of(&again)[0], notes(&again)), (0, noted));
    // The same number twice takes it out, and so does Backspace
    put(&mut again, 7, 3, 0);
    put(&mut again, 7, 3, 0);
    assert_eq!(set_of(&again)[7], 0);
    put(&mut again, 7, 3, 1);
    key(&mut again, "Backspace");
    assert_eq!(set_of(&again)[7], 0);
    press_spot(&mut again, "again");
    assert_eq!((set_of(&again), notes(&again)), first);
}

#[test]
fn a_hint_finds_what_cant_be_right_first() {
    let mut game = at_level(12);
    let right = board_of(&game).right;
    put(&mut game, 8, right[8] % 6 + 1, 1);
    press_spot(&mut game, "hint");
    assert_eq!((&game.state()["tip"]["why"], &game.state()["tip"]["set"]), (&json!("mistake"), &json!([[8, 0]])));
    press_spot(&mut game, "hint");
    assert_eq!(set_of(&game)[8], 0);
}

/// Numbers that fit their row, column, box, and cage for now seldom fill a board.
#[test]
fn careless_numbers_fill_few_boards() {
    let mut filled = 0;
    for board in boards("levels").iter().skip(10) {
        let mut random = Random::new(7);
        let mut set = vec![0; board.right.len()];
        for at in 0..set.len() {
            let may = board.free(&set)[at];
            let digits: Vec<u8> = (1..=board.n as u8).filter(|d| may & 1 << d != 0).collect();
            set[at] = random.pick(&digits).copied().unwrap_or(0);
        }
        filled += i32::from(set == board.right);
    }
    assert_eq!(filled, 0);
}

#[test]
fn todays_board_is_the_same_for_everybody_and_new_each_day() {
    let day = |seed: u64, day: i64| {
        let mut game = open("cage-sums", 0, seed).unwrap();
        game.set_today(day);
        game.act(&json!(["set", { "talk": [], "told": ["start"] }])).unwrap();
        press_spot(&mut game, "today");
        board_of(&game).text()
    };
    assert_eq!(day(5, 20_811), day(99, 20_811));
    let days: std::collections::HashSet<_> = (20_800..20_900).map(|d| day(5, d)).collect();
    assert_eq!(days.len(), 100);
}

#[test]
fn the_win_is_kept_with_the_last_number() {
    let moments = common::keeps_its_wins("cage-sums", || {
        let mut game = at_level(4);
        for (at, digit) in board_of(&game).right.iter().enumerate() { put(&mut game, at, *digit, 1); }
        end(&mut game);
    });
    assert_eq!(moments, 0);
}

/// The answers of some levels, for guide.json.
#[test]
#[ignore = "It only prints them"]
fn show_answers() {
    for level in [2, 4, 12, 24, 38] {
        let board = board_of(&at_level(level));
        println!("level {level} {} {:?}", board.text(), board.solve(5).1);
    }
}
