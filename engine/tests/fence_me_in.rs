//! Fence Me In: every garden has one loop that's found by reasoning alone, hints say why and finish any garden, and a win
//! is kept with the last piece of fence.

mod common;
use common::{map_of, open, press_spot, read};
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};

/* ---- The rules, and a solver that only takes steps a person would ---- */

/// A board as game.json writes it: how wide it is, then a letter for each square, its number or `.`, and then `i` or `o`
/// for each square, whether it's inside the loop. Sides are numbered as in the script: first those that lie across, row by
/// row, and then those that go down.
#[derive(Clone)]
struct Board {
    w: usize,
    h: usize,
    numbers: Vec<Option<u8>>,
    inside: Vec<bool>,
}

const OPEN: u8 = 0;
const FENCE: u8 = 1;
const NONE: u8 = 2;

impl Board {
    fn read(text: &str) -> Self {
        let w = usize::from(text.as_bytes()[0] - b'0');
        let n = (text.len() - 1) / 2;
        let letters = &text.as_bytes()[1..];
        Self { w, h: n / w, numbers: letters[..n].iter().map(|c| c.is_ascii_digit().then(|| c - b'0')).collect(), inside: letters[n..].iter().map(|c| *c == b'i').collect() }
    }
    fn text(&self) -> String {
        let mut all = self.w.to_string();
        for n in &self.numbers { all.push(n.map_or('.', |n| char::from(b'0' + n))); }
        for i in &self.inside { all.push(if *i { 'i' } else { 'o' }); }
        all
    }
    fn sides(&self) -> usize {
        self.w * (self.h + 1) + (self.w + 1) * self.h
    }
    /// The four sides of a square: above, below, left, and right.
    fn around(&self, square: usize) -> [usize; 4] {
        let (x, y) = (square % self.w, square / self.w);
        let down = self.w * (self.h + 1) + y * (self.w + 1) + x;
        [square, square + self.w, down, down + 1]
    }
    /// The sides that meet at a post, which are numbered row by row, one more to a row than the squares.
    fn at_post(&self, post: usize) -> Vec<usize> {
        let (x, y) = (post % (self.w + 1), post / (self.w + 1));
        let mut all = Vec::new();
        if x > 0 { all.push(y * self.w + x - 1); }
        if x < self.w { all.push(y * self.w + x); }
        let lying = self.w * (self.h + 1);
        if y > 0 { all.push(lying + (y - 1) * (self.w + 1) + x); }
        if y < self.h { all.push(lying + y * (self.w + 1) + x); }
        all
    }
    fn ends(&self, side: usize) -> [usize; 2] {
        let lying = self.w * (self.h + 1);
        if side < lying {
            let post = side / self.w * (self.w + 1) + side % self.w;
            [post, post + 1]
        } else {
            [side - lying, side - lying + self.w + 1]
        }
    }
    fn posts(&self) -> usize {
        (self.w + 1) * (self.h + 1)
    }
    /// The fence of the answer.
    fn right(&self) -> Vec<u8> {
        let mut all = vec![0; self.sides()];
        for (i, inside) in self.inside.iter().enumerate() {
            if *inside { for s in self.around(i) { all[s] ^= 1; } }
        }
        all
    }
    fn count(set: &[u8], sides: &[usize], what: u8) -> usize {
        sides.iter().filter(|&&s| set[s] == what).count()
    }
    /// One closed loop that suits every number.
    fn done(&self, set: &[u8]) -> bool {
        let fences: Vec<usize> = (0..self.sides()).filter(|&s| set[s] == FENCE).collect();
        !fences.is_empty()
            && (0..self.posts()).all(|p| [0, 2].contains(&Self::count(set, &self.at_post(p), FENCE)))
            && self.numbers.iter().enumerate().all(|(i, n)| n.is_none_or(|n| Self::count(set, &self.around(i), FENCE) == usize::from(n)))
            && self.piece(set, self.ends(fences[0])[0]).1 == fences.len()
    }
    /// The posts of a piece of fence, from one of them, and how many sides it has.
    fn piece(&self, set: &[u8], from: usize) -> (Vec<usize>, usize) {
        let (mut seen, mut line, mut sides) = (vec![from], vec![from], 0);
        while let Some(post) = line.pop() {
            for s in self.at_post(post) {
                if set[s] == FENCE {
                    sides += 1;
                    for end in self.ends(s) {
                        if !seen.contains(&end) { seen.push(end); line.push(end); }
                    }
                }
            }
        }
        (seen, sides / 2)
    }
    /// What must be so of some sides, whichever way the numbers and posts around them are done: every way that suits them is
    /// tried, and what all of them share is what's sure.
    fn sure(&self, set: &[u8], squares: &[usize]) -> Vec<(usize, u8)> {
        let mut free: Vec<usize> = squares.iter().flat_map(|&i| self.around(i)).filter(|&s| set[s] == OPEN).collect();
        free.sort_unstable();
        free.dedup();
        let mut posts: Vec<usize> = free.iter().flat_map(|&s| self.ends(s)).collect();
        posts.sort_unstable();
        posts.dedup();
        let (mut always, mut never, mut ways) = (u32::MAX, u32::MAX, 0);
        for bits in 0..1_u32 << free.len() {
            let mut tried = set.to_vec();
            for (k, &s) in free.iter().enumerate() { tried[s] = if bits >> k & 1 == 1 { FENCE } else { NONE }; }
            let numbers = squares.iter().all(|&i| Self::count(&tried, &self.around(i), FENCE) == usize::from(self.numbers[i].unwrap()));
            let fits = |p: &usize| {
                let sides = self.at_post(*p);
                let n = Self::count(&tried, &sides, FENCE);
                n < 3 && (n != 1 || Self::count(&tried, &sides, OPEN) > 0)
            };
            if numbers && posts.iter().all(fits) {
                (always, never, ways) = (always & bits, never & !bits, ways + 1);
            }
        }
        if ways == 0 { return Vec::new(); }
        free.iter().enumerate().filter_map(|(k, &s)| if always >> k & 1 == 1 { Some((s, FENCE)) } else if never >> k & 1 == 1 { Some((s, NONE)) } else { None }).collect()
    }
    /// The next step, no harder than `most`, as how hard it is and what it says about some sides.
    fn step(&self, set: &[u8], most: usize) -> Option<(usize, Vec<(usize, u8)>)> {
        let open = |sides: &[usize], what: u8| sides.iter().filter(|&&s| set[s] == OPEN).map(|&s| (s, what)).collect::<Vec<_>>();
        // 0: a number has all its fences, or needs all the sides that are left
        for (i, n) in self.numbers.iter().enumerate() {
            let Some(n) = n else { continue };
            let sides = self.around(i);
            let left = open(&sides, NONE);
            let need = usize::from(*n) as i32 - Self::count(set, &sides, FENCE) as i32;
            if !left.is_empty() && need == 0 { return Some((0, left)); }
            if !left.is_empty() && need == left.len() as i32 { return Some((0, open(&sides, FENCE))); }
        }
        // 1: at a post the fence goes on one way, or there's none
        for p in 0..self.posts() {
            let sides = self.at_post(p);
            let left = open(&sides, NONE);
            let fences = Self::count(set, &sides, FENCE);
            if left.is_empty() { continue; }
            if fences == 2 || (fences == 0 && left.len() == 1) { return Some((1, left)); }
            if fences == 1 && left.len() == 1 { return Some((1, open(&sides, FENCE))); }
        }
        // 2: this would shut a small loop
        if most >= 2 {
            for s in (0..self.sides()).filter(|&s| set[s] == OPEN) {
                let [a, b] = self.ends(s);
                if Self::count(set, &self.at_post(a), FENCE) == 1 && Self::count(set, &self.at_post(b), FENCE) == 1 && self.piece(set, a).0.contains(&b) {
                    let mut tried = set.to_vec();
                    tried[s] = FENCE;
                    if !self.done(&tried) { return Some((2, vec![(s, NONE)])); }
                }
            }
        }
        // 3: every way around one number has this in common
        if most >= 3 {
            for i in (0..self.numbers.len()).filter(|&i| self.numbers[i].is_some()) {
                let sure = self.sure(set, &[i]);
                if !sure.is_empty() { return Some((3, sure)); }
            }
        }
        // 4: every way around two numbers that touch does
        if most >= 4 {
            for i in (0..self.numbers.len()).filter(|&i| self.numbers[i].is_some()) {
                let (x, y) = (i % self.w, i / self.w);
                for (dx, dy) in [(1, 0), (0, 1), (1, 1), (-1, 1)] {
                    let (a, b) = (x as i32 + dx, y + dy);
                    if a < 0 || a >= self.w as i32 || b >= self.h { continue; }
                    let j = b * self.w + a as usize;
                    if self.numbers[j].is_none() { continue; }
                    let sure = self.sure(set, &[i, j]);
                    if !sure.is_empty() { return Some((4, sure)); }
                }
            }
        }
        None
    }
    fn solve(&self, most: usize) -> Option<[usize; 5]> {
        let mut set = vec![OPEN; self.sides()];
        let mut used = [0; 5];
        while let Some((kind, what)) = self.step(&set, most) {
            used[kind] += 1;
            for (s, value) in what { set[s] = value; }
        }
        self.done(&set).then_some(used)
    }
    /// How many answers there are, up to 2, by trying a side both ways wherever the simplest steps end.
    fn answers(&self, set: &[u8]) -> usize {
        let mut set = set.to_vec();
        loop {
            let broken = (0..self.posts()).any(|p| {
                let sides = self.at_post(p);
                let n = Self::count(&set, &sides, FENCE);
                n > 2 || (n == 1 && Self::count(&set, &sides, OPEN) == 0)
            }) || self.numbers.iter().enumerate().any(|(i, n)| n.is_some_and(|n| {
                let have = Self::count(&set, &self.around(i), FENCE);
                have > usize::from(n) || have + Self::count(&set, &self.around(i), OPEN) < usize::from(n)
            }));
            if broken { return 0; }
            // (A loop that's shut is the whole answer, or none at all)
            if let Some(s) = (0..self.sides()).find(|&s| set[s] == FENCE && { let (posts, sides) = self.piece(&set, self.ends(s)[0]); posts.len() == sides }) {
                let _ = s;
                for side in &mut set { if *side == OPEN { *side = NONE; } }
                return usize::from(self.done(&set));
            }
            let Some((_, what)) = self.step(&set, 1) else { break };
            for (s, value) in what { set[s] = value; }
        }
        // (Best at an end of the fence, where there are only a few ways on)
        let at_end = (0..self.posts()).find(|&p| Self::count(&set, &self.at_post(p), FENCE) == 1).and_then(|p| self.at_post(p).into_iter().find(|&s| set[s] == OPEN));
        let Some(s) = at_end.or_else(|| (0..self.sides()).find(|&s| set[s] == OPEN)) else { return 0 };
        let mut found = 0;
        for value in [FENCE, NONE] {
            set[s] = value;
            found += self.answers(&set);
            if found > 1 { break; }
        }
        found
    }
}

/// A shape with no holes, whose squares hang together by their sides, inside and outside both.
fn shape(random: &mut Random, w: usize, h: usize) -> Vec<bool> {
    let n = w * h;
    let mut inside = vec![false; n];
    inside[(h / 2) * w + w / 2] = true;
    let is = |inside: &[bool], x: i32, y: i32| x >= 0 && y >= 0 && x < w as i32 && y < h as i32 && inside[y as usize * w + x as usize];
    let want = n * (48 + random.below(14)) / 100;
    for _ in 0..4000 {
        if inside.iter().filter(|i| **i).count() >= want { break; }
        let i = random.below(n);
        if inside[i] { continue; }
        let (x, y) = ((i % w) as i32, (i / w) as i32);
        // (Going once around the square, what's inside must come in one stretch, or it would shut something in)
        let ring: Vec<bool> = [(0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1)].iter().map(|(dx, dy)| is(&inside, x + dx, y + dy)).collect();
        let stretches = (0..8).filter(|&k| ring[k] && !ring[(k + 7) % 8]).count();
        let beside = ring.iter().step_by(2).filter(|r| **r).count();
        // (With few neighbors, so it winds)
        if stretches == 1 && (beside == 1 || (beside == 2 && random.below(12) == 0)) { inside[i] = true; }
    }
    inside
}

/// Makes a board whose hardest step is `hard`, with at least `least` steps of that kind.
fn make(random: &mut Random, w: usize, h: usize, hard: usize, least: usize, keep: usize) -> Board {
    loop {
        let mut board = Board { w, h, numbers: vec![None; w * h], inside: shape(random, w, h) };
        let right = board.right();
        if right.iter().filter(|s| **s == FENCE).count() < (w + h) * 2 { continue; }
        for i in 0..w * h { board.numbers[i] = Some(Board::count(&right, &board.around(i), FENCE) as u8); }
        if board.solve(hard).is_none() { continue; }
        let mut order: Vec<usize> = (0..w * h).collect();
        random.shuffle(&mut order);
        for i in order {
            if board.numbers.iter().flatten().count() <= keep { break; }
            let was = board.numbers[i].take();
            if board.solve(hard).is_none() { board.numbers[i] = was; }
        }
        if board.solve(hard).unwrap()[hard] >= least { return board; }
    }
}

/// Prints the boards for game.json.
#[test]
#[ignore = "It only makes the boards"]
fn make_boards() {
    let mut random = Random::new(20261224);
    let mut levels = Vec::new();
    for (w, h, hard, least, keep, many) in [
        (4, 4, 1, 1, 11, 2), (4, 4, 1, 2, 9, 2), (5, 5, 2, 1, 16, 3), (5, 5, 2, 1, 13, 3),
        (5, 6, 3, 1, 17, 5), (6, 6, 3, 2, 20, 5),
        (6, 7, 3, 3, 0, 5), (7, 7, 3, 4, 0, 5),
        (6, 7, 4, 1, 0, 4), (7, 7, 4, 1, 0, 3), (7, 8, 4, 2, 0, 3),
    ] {
        for _ in 0..many { levels.push(make(&mut random, w, h, hard, least, keep).text()); }
    }
    let mut more = Vec::new();
    for i in 0..240 {
        let (w, h, hard, least) = [(6, 6, 3, 2), (6, 7, 3, 3), (7, 7, 3, 4), (6, 6, 4, 1), (7, 7, 4, 1), (7, 8, 3, 4), (6, 7, 4, 2), (7, 8, 4, 2)][i % 8];
        more.push(make(&mut random, w, h, hard, least, 0).text());
    }
    std::fs::write(std::env::var("OUT").unwrap(), json!({ "levels": levels, "more": more }).to_string()).unwrap();
}

/* ---- The game ---- */

const LEVELS: i64 = 40;

fn boards(list: &str) -> Vec<Board> {
    let data: Value = serde_json::from_str(&read("fence-me-in", "game.json")).unwrap();
    data["content"][list].as_array().unwrap().iter().map(|text| Board::read(text.as_str().unwrap())).collect()
}

/// A level at its start, with all the story told. Today's is 0.
fn at_level(level: i64) -> Player {
    let mut game = open("fence-me-in", 0, 5).unwrap();
    game.set_today(20_811);
    game.act(&json!(["set", { "talk": [], "told": ["start", "end", "wild"], "trek": map_of(level.max(1), 0) }])).unwrap();
    press_spot(&mut game, if level == 0 { "today" } else { "play" });
    assert_eq!(game.state()["trek"]["level"], level);
    game
}

fn numbers(value: &Value) -> Vec<i64> {
    value.as_array().unwrap().iter().map(|v| v.as_i64().unwrap()).collect()
}

/// The board that's being played, as it stands in the game.
fn board_of(game: &Player) -> Board {
    let state = game.state();
    let size = |name: &str| state[name].as_u64().unwrap() as usize;
    Board { w: size("w"), h: size("h"), numbers: numbers(&state["nums"]).into_iter().map(|n| u8::try_from(n).ok()).collect(), inside: numbers(&state["inside"]).into_iter().map(|i| i == 1).collect() }
}

fn set_of(game: &Player) -> Vec<u8> {
    numbers(&game.state()["set"]).into_iter().map(|v| v as u8).collect()
}

fn key(game: &mut Player, key: &str) {
    game.key(key).unwrap();
    game.key_up(key);
    game.items(true).unwrap();
    common::moment(game);
}

/// Goes to a side with the arrow keys: up or down to its row, and then along it.
fn walk_to(game: &mut Player, board: &Board, side: usize) {
    if game.state()["pick"] == -1 { key(game, " "); }
    let lying = board.w * (board.h + 1);
    // (Rows from the top, those that lie and those that stand in turn, and how far along)
    let row = |s: usize| if s < lying { (s / board.w * 2, s % board.w) } else { ((s - lying) / (board.w + 1) * 2 + 1, (s - lying) % (board.w + 1)) };
    for _ in 0..60 {
        let at = game.state()["pick"].as_u64().unwrap() as usize;
        if at == side { return; }
        let (from, to) = (row(at), row(side));
        key(game, if from.0 < to.0 { "ArrowDown" } else if from.0 > to.0 { "ArrowUp" } else if from.1 < to.1 { "ArrowRight" } else { "ArrowLeft" });
    }
    panic!("the keys never get to side {side}");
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
        assert!(board.done(&board.right()), "board {i} says the wrong answer");
        let used = board.solve(4).unwrap_or_else(|| panic!("board {i} needs a guess: {}", board.text()));
        hardest.push(used.iter().rposition(|n| *n > 0).unwrap());
        // (Every step of the solver holds in any answer there is, so what it finishes has only one. Trying everything says so
        // too, which takes long on the larger boards)
        if board.w * board.h <= 25 { assert_eq!(board.answers(&vec![OPEN; board.sides()]), 1, "board {i}: {}", board.text()); }
    }
    // Easy ones first
    assert!(hardest[..10].iter().all(|k| *k < 3) && hardest[30..40].iter().all(|k| *k == 4), "{hardest:?}");
    let different: std::collections::HashSet<_> = levels.iter().chain(&more).map(Board::text).collect();
    assert_eq!(different.len(), 280);
}

const WHY: [&[&str]; 5] = [&["full", "room"], &["two", "stuck", "on"], &["loop"], &["one"], &["pair"]];

#[test]
fn hints_give_a_true_reason_and_finish_every_board() {
    let mut seen = std::collections::BTreeSet::new();
    // (Past 280, the boards come round again from their other sides)
    for level in [0, 1, 2, 3].into_iter().chain((5..=LEVELS).step_by(5)).chain([39, 172, 696, 1300, 1744]) {
        let mut game = at_level(level);
        let board = board_of(&game);
        let right = board.right();
        for _ in 0..300 {
            if game.state()["won"] != 0 { break; }
            let set = set_of(&game);
            press_spot(&mut game, "hint");
            let tip = game.state()["tip"].clone();
            assert_eq!(set_of(&game), set, "the first press only shows it");
            let why = tip["why"].as_str().unwrap();
            let kind = WHY.iter().position(|all| all.contains(&why)).unwrap();
            // It's a step the solver here takes too, and never a harder one than there is
            let (easiest, what) = board.step(&set, 4).unwrap();
            assert_eq!(kind, easiest, "level {level}: {tip}");
            if kind != 2 { assert_eq!(tip["set"], json!(what), "level {level}: {tip}"); }
            for one in tip["set"].as_array().unwrap() {
                let (side, value) = (one[0].as_u64().unwrap() as usize, one[1].as_u64().unwrap() as u8);
                assert_eq!((set[side], value == FENCE), (OPEN, right[side] == FENCE), "level {level}: {tip}");
            }
            assert!(tip["says"].as_str().unwrap().len() < 120);
            seen.insert(why.to_string());
            press_spot(&mut game, "hint");
        }
        assert!([1, 2].contains(&game.state()["won"].as_i64().unwrap()), "hints don't finish level {level}, or cost nothing");
        end(&mut game);
    }
    assert_eq!(seen.len(), WHY.iter().map(|all| all.len()).sum::<usize>(), "{seen:?}");
}

/// Where posts are in the view, by the same sizes as the game's: `place` in its script.
fn post_at(board: &Board, post: usize) -> (f32, f32) {
    let size = (0.88 / board.w as f32).min(0.92 / board.h as f32);
    let (x, y) = ((post % (board.w + 1)) as f32, (post / (board.w + 1)) as f32);
    (0.5 + (x - board.w as f32 / 2.0) * size, 0.795 + (y - board.h as f32 / 2.0) * size)
}
fn side_at(board: &Board, side: usize) -> (f32, f32) {
    let [a, b] = board.ends(side).map(|p| post_at(board, p));
    ((a.0 + b.0) / 2.0, (a.1 + b.1) / 2.0)
}
/// The posts of the answer, all the way round to the first one again.
fn way_round(board: &Board) -> Vec<usize> {
    let right = board.right();
    let mut way = vec![board.ends(right.iter().position(|s| *s == FENCE).unwrap())[0]];
    let mut last = usize::MAX;
    loop {
        let at = way[way.len() - 1];
        let side = board.at_post(at).into_iter().find(|&s| right[s] == FENCE && s != last).unwrap();
        last = side;
        way.push(board.ends(side).into_iter().find(|p| *p != at).unwrap());
        if way[way.len() - 1] == way[0] { return way; }
    }
}

#[test]
fn a_loop_is_closed_by_taps_by_keys_or_by_drawing_it() {
    for level in (0..=LEVELS).step_by(2).chain([50, 321, 600, 1300, 1700, 2000]) {
        let mut game = at_level(level);
        let board = board_of(&game);
        let right = board.right();
        if level % 3 == 2 {
            let way = way_round(&board);
            let (x, y) = post_at(&board, way[0]);
            game.pointer(PointerPhase::Down, x, y).unwrap();
            // (A quick finger skips some posts on a straight stretch)
            for (i, post) in way.iter().enumerate().skip(1) {
                if i % 2 == 1 && i + 1 < way.len() && way[i + 1].abs_diff(way[i - 1]) == 2 * way[i].abs_diff(way[i - 1]) { continue; }
                assert_eq!(game.state()["won"], 0);
                let (x, y) = post_at(&board, *post);
                game.pointer(PointerPhase::Move, x, y).unwrap();
            }
            game.pointer(PointerPhase::Up, x, y).unwrap();
            assert_eq!(game.state()["past"].as_array().unwrap().len(), 1, "it's one step");
        } else {
            for side in (0..right.len()).filter(|s| right[*s] == FENCE) {
                assert_eq!(game.state()["won"], 0);
                if level % 3 == 0 {
                    walk_to(&mut game, &board, side);
                    key(&mut game, " ");
                } else {
                    let (x, y) = side_at(&board, side);
                    common::press(&mut game, x, y);
                }
                assert_eq!(set_of(&game)[side], FENCE, "level {level}, side {side}");
            }
        }
        assert_eq!(game.state()["won"], 3, "level {level}");
        end(&mut game);
        if level > 0 {
            assert_eq!(game.state()["trek"]["reached"], level + 1);
            press_spot(&mut game, "on");
            assert_eq!(game.state()["trek"]["level"], level + 1);
        } else {
            assert_eq!(game.state()["diary"]["streak"], 1);
        }
    }
}

#[test]
fn a_side_goes_from_fence_to_cross_to_nothing_and_undo_takes_each_back() {
    let mut game = at_level(8);
    let board = board_of(&game);
    let first = game.state()["set"].clone();
    walk_to(&mut game, &board, 7);
    for want in [FENCE, NONE, OPEN, FENCE] {
        key(&mut game, " ");
        assert_eq!(set_of(&game)[7], want);
    }
    key(&mut game, "x");
    assert_eq!(set_of(&game)[7], NONE);
    key(&mut game, "z");
    assert_eq!(set_of(&game)[7], FENCE);
    // Drawn along the top and back again, which is one step each way
    let steps = game.state()["past"].as_array().unwrap().len();
    let places: Vec<_> = (0..4).map(|p| post_at(&board, p)).collect();
    for way in [[0, 1, 2, 3], [3, 2, 1, 0]] {
        game.pointer(PointerPhase::Down, places[way[0]].0, places[way[0]].1).unwrap();
        for p in &way[1..] { game.pointer(PointerPhase::Move, places[*p].0, places[*p].1).unwrap(); }
        game.pointer(PointerPhase::Up, places[way[3]].0, places[way[3]].1).unwrap();
        assert_eq!(set_of(&game)[..3], [if way[0] == 0 { FENCE } else { OPEN }; 3]);
    }
    assert_eq!(game.state()["past"].as_array().unwrap().len(), steps + 2);
    let mut again = open("fence-me-in", 0, 5).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    assert_eq!(again.state(), game.state());
    key(&mut again, "z");
    assert_eq!(set_of(&again)[..3], [FENCE; 3]);
    press_spot(&mut again, "again");
    assert_eq!((&again.state()["set"], again.state()["past"].as_array().unwrap().len(), again.state()["ropes"].as_array().unwrap().len()), (&first, 0, 0));
}

#[test]
fn a_hint_finds_what_cant_be_right_first() {
    let mut game = at_level(12);
    let board = board_of(&game);
    for (kind, name) in [(OPEN, " "), (FENCE, "x")] {
        let side = board.right().iter().position(|s| *s == kind).unwrap();
        walk_to(&mut game, &board, side);
        key(&mut game, name);
        press_spot(&mut game, "hint");
        assert_eq!((&game.state()["tip"]["why"], &game.state()["tip"]["set"]), (&json!("mistake"), &json!([[side, 0]])));
        press_spot(&mut game, "hint");
        assert_eq!(set_of(&game)[side], OPEN);
    }
}

/// Two loops, or one that leaves numbers out, are no win.
#[test]
fn only_one_loop_that_suits_every_number_wins() {
    let mut game = at_level(20);
    let board = board_of(&game);
    for square in [0, board.w * board.h - 1] {
        for side in board.around(square) {
            if set_of(&game)[side] == OPEN { walk_to(&mut game, &board, side); key(&mut game, " "); }
        }
        assert_eq!(game.state()["won"], 0);
    }
    for _ in 0..400 {
        if game.state()["won"] != 0 { break; }
        press_spot(&mut game, "hint");
    }
    assert_eq!(set_of(&game).iter().map(|s| u8::from(*s == FENCE)).collect::<Vec<_>>(), board.right(), "hints go on from there");
}

#[test]
fn todays_field_is_the_same_for_everybody_and_new_each_day() {
    let day = |seed: u64, day: i64| {
        let mut game = open("fence-me-in", 0, seed).unwrap();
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
fn the_win_is_kept_with_the_last_piece_of_fence() {
    let moments = common::keeps_its_wins("fence-me-in", || {
        let mut game = at_level(4);
        let board = board_of(&game);
        for (side, _) in board.right().iter().enumerate().filter(|(_, s)| **s == FENCE) {
            walk_to(&mut game, &board, side);
            key(&mut game, " ");
        }
        end(&mut game);
    });
    assert_eq!(moments, 0);
}

/// The sides of a level's answer and where they are, for guide.json.
#[test]
#[ignore = "It only prints places"]
fn show_places() {
    for level in [2, 6, 13, 38] {
        let board = board_of(&at_level(level));
        println!("level {level} {} {:?}", board.text(), board.solve(4));
        println!("{}", way_round(&board).iter().map(|p| { let (x, y) = post_at(&board, *p); format!("[{x:.3},{y:.3}]") }).collect::<Vec<_>>().join(","));
        println!("sides {}", board.right().iter().enumerate().map(|(s, v)| { let (x, y) = side_at(&board, s); format!("{s}{} {x:.3},{y:.3}", if *v == 1 { "*" } else { "" }) }).collect::<Vec<_>>().join("  "));
    }
}
