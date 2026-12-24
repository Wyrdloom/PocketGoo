//! Bridges: every board has one answer that's found by reasoning alone, hints say why and finish any board, and a win is
//! kept with the last bridge.

mod common;
use common::{map_of, open, press_spot, read};
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};

/* ---- The rules, and a solver that only takes steps a person would ---- */

/// A board as game.json writes it: how wide and how high it is, `x`, `y`, and the number of each island, then `-`, and how
/// many bridges there are along each way. Ways go from each island to the next one on its right, and then to the next one
/// below it.
#[derive(Clone, Debug)]
struct Board {
    w: usize,
    h: usize,
    isles: Vec<(usize, usize, u8)>,
    ways: Vec<[usize; 2]>,
    crossed: Vec<Vec<usize>>,
    /// The ways at each island.
    beside: Vec<Vec<usize>>,
    right: Vec<u8>,
}

/// The ways between islands, and which ways cross each.
fn ways_of(isles: &[(usize, usize)]) -> (Vec<[usize; 2]>, Vec<Vec<usize>>) {
    let mut ways = Vec::new();
    for (i, &(x, y)) in isles.iter().enumerate() {
        let next = |down: bool| (0..isles.len()).filter(|&j| if down { isles[j].0 == x && isles[j].1 > y } else { isles[j].1 == y && isles[j].0 > x }).min_by_key(|&j| isles[j].0 + isles[j].1);
        for j in [next(false), next(true)].into_iter().flatten() { ways.push([i, j]); }
    }
    let crosses = |a: [usize; 2], b: [usize; 2]| {
        let ((ax, ay), (ex, ey), (bx, by), (fx, fy)) = (isles[a[0]], isles[a[1]], isles[b[0]], isles[b[1]]);
        (ay == ey && bx == fx && ax < bx && bx < ex && by < ay && ay < fy) || (ax == ex && by == fy && bx < ax && ax < fx && ay < by && by < ey)
    };
    let crossed = ways.iter().map(|&a| (0..ways.len()).filter(|&j| crosses(a, ways[j])).collect()).collect();
    (ways, crossed)
}

impl Board {
    fn new(w: usize, h: usize, isles: Vec<(usize, usize, u8)>, right: Vec<u8>) -> Self {
        let (ways, crossed) = ways_of(&isles.iter().map(|i| (i.0, i.1)).collect::<Vec<_>>());
        let beside = (0..isles.len()).map(|i| (0..ways.len()).filter(|&k| ways[k].contains(&i)).collect()).collect();
        Self { w, h, isles, ways, crossed, beside, right }
    }
    fn read(text: &str) -> Self {
        let digit = |b: u8| usize::from(b - b'0');
        let (isles, right) = text[2..].split_once('-').unwrap();
        Self::new(digit(text.as_bytes()[0]), digit(text.as_bytes()[1]), isles.as_bytes().chunks(3).map(|c| (digit(c[0]), digit(c[1]), c[2] - b'0')).collect(), right.bytes().map(|b| b - b'0').collect())
    }
    fn text(&self) -> String {
        format!("{}{}{}-{}", self.w, self.h, self.isles.iter().map(|(x, y, n)| format!("{x}{y}{n}")).collect::<String>(), self.right.iter().map(u8::to_string).collect::<String>())
    }
    fn need(&self, set: &[u8], isle: usize) -> i32 {
        i32::from(self.isles[isle].2) - self.beside[isle].iter().map(|&k| i32::from(set[k])).sum::<i32>()
    }
    /// Every island that can be walked to from one.
    fn group(&self, set: &[u8], from: usize) -> Vec<usize> {
        let (mut seen, mut line) = (vec![from], vec![from]);
        while let Some(at) = line.pop() {
            for &k in &self.beside[at] {
                let to = self.ways[k][usize::from(self.ways[k][0] == at)];
                if set[k] > 0 && !seen.contains(&to) { seen.push(to); line.push(to); }
            }
        }
        seen
    }
    fn done(&self, set: &[u8]) -> bool {
        (0..self.isles.len()).all(|i| self.need(set, i) == 0) && self.group(set, 0).len() == self.isles.len()
    }
    /// How many more bridges there's room for along a way: none across another bridge, two at most, and no more than either
    /// end still wants.
    fn room(&self, set: &[u8], way: usize) -> i32 {
        if self.crossed[way].iter().any(|&k| set[k] > 0) { return 0; }
        let [a, b] = self.ways[way];
        (2 - i32::from(set[way])).min(self.need(set, a)).min(self.need(set, b)).max(0)
    }
    /// The same, when islands mustn't be cut off either: as many bridges as finish both groups, with others left out there,
    /// are one too many.
    fn room_together(&self, set: &[u8], way: usize) -> i32 {
        let room = self.room(set, way);
        if room == 0 { return 0; }
        let mut tried = set.to_vec();
        tried[way] += room as u8;
        let group = self.group(&tried, self.ways[way][0]);
        if group.len() < self.isles.len() && group.iter().all(|&i| self.need(&tried, i) == 0) { room - 1 } else { room }
    }
    /// What an island must have, given how much room each of its ways has.
    fn must(&self, set: &[u8], isle: usize, room: &dyn Fn(usize) -> i32) -> Option<(usize, u8)> {
        let need = self.need(set, isle);
        let ways = &self.beside[isle];
        let all: i32 = ways.iter().map(|&k| room(k)).sum();
        if need <= 0 { return None; }
        ways.iter().find_map(|&k| { let least = need - (all - room(k)); (least > 0 && room(k) > 0).then(|| (k, set[k] + least.min(room(k)) as u8)) })
    }
    /// The next step, no harder than `most`: how hard it is, along which way, and how many bridges are there then.
    fn step(&self, set: &[u8], most: usize) -> Option<(usize, usize, u8)> {
        let isles = 0..self.isles.len();
        // 0: an island needs all the room there is around it
        for i in isles.clone() {
            let ways = &self.beside[i];
            let room: i32 = ways.iter().map(|&k| self.room(set, k)).sum();
            if self.need(set, i) > 0 && self.need(set, i) == room {
                let k = ways.iter().copied().find(|&k| self.room(set, k) > 0).unwrap();
                return Some((0, k, set[k] + self.room(set, k) as u8));
            }
        }
        // 1: the others haven't enough room, so some of it goes here
        if most >= 1 && let Some((k, n)) = isles.clone().find_map(|i| self.must(set, i, &|k| self.room(set, k))) { return Some((1, k, n)); }
        // 2: the same, when some bridges would cut islands off from the rest
        if most >= 2 {
            let room: Vec<i32> = (0..self.ways.len()).map(|k| self.room_together(set, k)).collect();
            if let Some((k, n)) = isles.clone().find_map(|i| self.must(set, i, &|k| room[k])) { return Some((2, k, n)); }
        }
        // 3: one more bridge there would leave an island short, so it's elsewhere
        if most >= 3 {
            let room: Vec<i32> = (0..self.ways.len()).map(|k| self.room_together(set, k)).collect();
            let less: Vec<i32> = (0..room.len()).map(|k| if room[k] > 0 && self.is_too_many(set, k) { 0 } else { room[k] }).collect();
            if let Some((k, n)) = isles.clone().find_map(|i| self.must(set, i, &|k| less[k])) { return Some((3, k, n)); }
        }
        None
    }
    /// Whether one more bridge along a way leaves some island with too little room.
    fn is_too_many(&self, set: &[u8], way: usize) -> bool {
        let mut tried = set.to_vec();
        tried[way] += 1;
        (0..self.isles.len()).any(|i| self.need(&tried, i) > self.beside[i].iter().map(|&j| self.room_together(&tried, j)).sum())
    }
    fn solve(&self, most: usize) -> Option<[usize; 4]> {
        let mut set = vec![0; self.ways.len()];
        let mut used = [0; 4];
        while let Some((kind, way, n)) = self.step(&set, most) { used[kind] += 1; set[way] = n; }
        self.done(&set).then_some(used)
    }
    /// How many answers there are, up to 2, by trying every number of bridges along each way in turn.
    fn answers(&self, set: &mut Vec<u8>, way: usize) -> usize {
        if way == self.ways.len() { return usize::from(self.done(set)); }
        // (An island whose ways have all been tried has what it wants)
        let mut found = 0;
        for n in 0..=2 {
            set[way] = n;
            if n > 0 && self.crossed[way].iter().any(|&k| k < way && set[k] > 0) { break; }
            let fits = self.ways[way].iter().all(|&i| {
                let need = self.need(set, i);
                let later = self.beside[i].iter().filter(|&&k| k > way).count() as i32 * 2;
                need >= 0 && need <= later
            });
            if fits { found += self.answers(set, way + 1); }
            if found > 1 { break; }
        }
        set[way] = 0;
        found
    }
}

/// Makes a board of so many islands whose hardest step is `hard`, with at least `least` steps of that kind.
fn make(random: &mut Random, w: usize, h: usize, many: usize, hard: usize, least: usize) -> Board {
    loop {
        // Islands grow out of each other, so there's a way that joins them all
        let mut isles = vec![(random.below(w), random.below(h))];
        let mut bridges: Vec<((usize, usize), (usize, usize), u8)> = Vec::new();
        let on = |bridges: &[((usize, usize), (usize, usize), u8)], p: (usize, usize)| bridges.iter().any(|(a, b, _)| a.0.min(b.0) <= p.0 && p.0 <= a.0.max(b.0) && a.1.min(b.1) <= p.1 && p.1 <= a.1.max(b.1));
        for _ in 0..400 {
            if isles.len() == many { break; }
            let from = isles[random.below(isles.len())];
            let (dx, dy) = [(1, 0), (0, 1), (-1, 0), (0, -1)][random.below(4)];
            let far = 2 + random.below(3) as i32;
            let step = |k: i32| (from.0 as i32 + dx * k, from.1 as i32 + dy * k);
            let (x, y) = step(far);
            if x < 0 || y < 0 || x >= w as i32 || y >= h as i32 { continue; }
            let to = (x as usize, y as usize);
            let clear = (1..=far).all(|k| { let p = (step(k).0 as usize, step(k).1 as usize); !isles.contains(&p) && !on(&bridges, p) });
            // (Islands never touch, so there's room for a finger)
            let touches = isles.iter().any(|i| i.0.abs_diff(to.0) + i.1.abs_diff(to.1) == 1);
            if !clear || touches { continue; }
            isles.push(to);
            bridges.push((from, to, 1 + u8::from(random.below(5) < 2)));
        }
        if isles.len() < many { continue; }
        isles.sort_by_key(|i| (i.1, i.0));
        let (ways, crossed) = ways_of(&isles);
        let mut right: Vec<u8> = ways.iter().map(|[a, b]| bridges.iter().find(|(c, d, _)| (*c, *d) == (isles[*a], isles[*b]) || (*d, *c) == (isles[*a], isles[*b])).map_or(0, |b| b.2)).collect();
        // Some more bridges, so there are rings too
        for k in 0..ways.len() { if right[k] == 0 && crossed[k].iter().all(|&j| right[j] == 0) && random.below(3) == 0 { right[k] = 1 + u8::from(random.below(3) == 0); } }
        let number = |i: usize| ways.iter().zip(&right).filter(|(way, _)| way.contains(&i)).map(|(_, n)| *n).sum::<u8>();
        let board = Board::new(w, h, isles.iter().enumerate().map(|(i, p)| (p.0, p.1, number(i))).collect(), right.clone());
        // (It fills its map)
        let full = |f: &dyn Fn(&(usize, usize, u8)) -> usize, most: usize| board.isles.iter().any(|i| f(i) == 0) && board.isles.iter().any(|i| f(i) == most - 1);
        if !full(&|i| i.0, w) || !full(&|i| i.1, h) { continue; }
        if board.solve(hard).is_some_and(|used| used[hard] >= least) { return board; }
    }
}

/// Prints the boards for game.json.
#[test]
#[ignore = "It only makes the boards"]
fn make_boards() {
    let mut random = Random::new(20261224);
    let mut levels = Vec::new();
    for (w, h, isles, hard, least, many) in [
        (5, 5, 5, 0, 3, 2), (5, 6, 7, 1, 1, 4), (6, 6, 9, 1, 2, 4),
        (6, 7, 11, 1, 3, 5), (6, 7, 12, 2, 1, 5),
        (7, 7, 14, 2, 2, 5), (7, 8, 16, 2, 3, 5),
        (7, 7, 14, 3, 1, 4), (7, 8, 16, 3, 1, 3), (7, 9, 19, 3, 1, 3),
    ] {
        for _ in 0..many { levels.push(make(&mut random, w, h, isles, hard, least).text()); }
    }
    let mut more = Vec::new();
    for i in 0..240 {
        let (w, h, isles, hard, least) = [(6, 7, 12, 2, 1), (7, 7, 14, 3, 1), (7, 8, 16, 2, 3), (6, 7, 13, 3, 1), (7, 8, 16, 3, 1), (7, 9, 19, 2, 3), (7, 8, 17, 3, 1), (7, 9, 19, 3, 1)][i % 8];
        more.push(make(&mut random, w, h, isles, hard, least).text());
    }
    std::fs::write(std::env::var("OUT").unwrap(), json!({ "levels": levels, "more": more }).to_string()).unwrap();
}

/* ---- The game ---- */

const LEVELS: i64 = 40;

fn boards(list: &str) -> Vec<Board> {
    let data: Value = serde_json::from_str(&read("bridges", "game.json")).unwrap();
    data["content"][list].as_array().unwrap().iter().map(|text| Board::read(text.as_str().unwrap())).collect()
}

/// A level at its start, with all the story told. Today's is 0.
fn at_level(level: i64) -> Player {
    let mut game = open("bridges", 0, 5).unwrap();
    game.set_today(20_811);
    game.act(&json!(["set", { "talk": [], "told": ["start", "end", "wild"], "trek": map_of(level.max(1), 0) }])).unwrap();
    press_spot(&mut game, if level == 0 { "today" } else { "play" });
    assert_eq!(game.state()["trek"]["level"], level);
    game
}

fn numbers(value: &Value) -> Vec<i64> {
    value.as_array().unwrap().iter().map(|v| v.as_i64().unwrap()).collect()
}

/// The board that's being played, as it stands in the game. One that's seen from its other side keeps its order of ways.
fn board_of(game: &Player) -> Board {
    let state = game.state();
    let size = |name: &str| state[name].as_u64().unwrap() as usize;
    let lists = |name: &str| state[name].as_array().unwrap().iter().map(|l| numbers(l).into_iter().map(|v| v as usize).collect::<Vec<_>>()).collect::<Vec<_>>();
    Board {
        w: size("w"),
        h: size("h"),
        isles: lists("isles").into_iter().map(|i| (i[0], i[1], i[2] as u8)).collect(),
        ways: lists("ways").into_iter().map(|w| [w[0], w[1]]).collect(),
        crossed: lists("crossed"),
        beside: lists("beside"),
        right: numbers(&state["right"]).into_iter().map(|v| v as u8).collect(),
    }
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

/// Goes to an island with the arrow keys, by any way there is.
fn walk_to(game: &mut Player, isle: usize) {
    if game.state()["pick"] == -1 { key(game, " "); }
    let start = game.save();
    let (mut line, mut seen) = (std::collections::VecDeque::from([(start, Vec::new())]), std::collections::HashSet::new());
    let mut tried = open("bridges", 0, 5).unwrap();
    while let Some((saved, way)) = line.pop_front() {
        assert!(tried.restore(&saved).unwrap());
        let at = tried.state()["pick"].as_u64().unwrap() as usize;
        if at == isle {
            for name in way { key(game, name); }
            assert_eq!(game.state()["pick"], isle);
            return;
        }
        if !seen.insert(at) { continue; }
        for name in ["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft"] {
            assert!(tried.restore(&saved).unwrap());
            tried.key(name).unwrap();
            tried.key_up(name);
            line.push_back((tried.save(), way.iter().copied().chain([name]).collect()));
        }
    }
    panic!("the keys never get to island {isle}");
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
        assert!(board.done(&board.right), "board {i} says the wrong answer");
        assert!((0..board.ways.len()).all(|k| board.right[k] == 0 || board.crossed[k].iter().all(|&j| board.right[j] == 0)), "bridges cross on board {i}");
        let used = board.solve(3).unwrap_or_else(|| panic!("board {i} needs a guess: {}", board.text()));
        hardest.push(used.iter().rposition(|n| *n > 0).unwrap());
        assert_eq!(board.answers(&mut vec![0; board.ways.len()], 0), 1, "board {i}: {}", board.text());
    }
    // Easy ones first
    assert!(hardest[..10].iter().all(|k| *k < 2) && hardest[30..40].iter().all(|k| *k == 3), "{hardest:?}");
    let different: std::collections::HashSet<_> = levels.iter().chain(&more).map(Board::text).collect();
    assert_eq!(different.len(), 280);
}

const WHY: [&str; 4] = ["all", "rest", "alone", "short"];

#[test]
fn hints_give_a_true_reason_and_finish_every_board() {
    let mut seen = std::collections::BTreeSet::new();
    // (Past 280, the boards come round again from their other sides)
    for level in (0..=LEVELS).chain((41..2200).step_by(77)) {
        let mut game = at_level(level);
        let board = board_of(&game);
        for _ in 0..100 {
            if game.state()["won"] != 0 { break; }
            let set = set_of(&game);
            press_spot(&mut game, "hint");
            let tip = game.state()["tip"].clone();
            assert_eq!(set_of(&game), set, "the first press only shows it");
            // The same step, for the same reason, as the solver here finds by itself
            let (kind, way, n) = board.step(&set, 3).unwrap();
            assert_eq!((&tip["why"], &tip["set"]), (&json!(WHY[kind]), &json!([[way, n]])), "level {level}: {tip}");
            assert!(n > set[way] && n <= board.right[way], "level {level}: {tip}");
            assert!(tip["says"].as_str().unwrap().len() < 125, "{tip}");
            assert_eq!(kind > 1, !tip["no"].as_array().unwrap().is_empty(), "{tip}");
            seen.insert(kind);
            press_spot(&mut game, "hint");
        }
        assert!([1, 2].contains(&game.state()["won"].as_i64().unwrap()), "hints don't finish level {level}, or cost nothing");
        end(&mut game);
    }
    assert_eq!(seen.len(), 4, "{seen:?}");
}

/// Where an island is in the view, by the same sizes as the game's: `place` in its script.
fn isle_at(board: &Board, isle: usize) -> (f32, f32) {
    let size = (0.94 / board.w as f32).min(0.97 / board.h as f32).min(0.19);
    let (x, y) = (board.isles[isle].0 as f32, board.isles[isle].1 as f32);
    (0.5 + (x - (board.w - 1) as f32 / 2.0) * size, 0.8 + (y - (board.h - 1) as f32 / 2.0) * size)
}

/// Builds one bridge: by pulling, by a tap between two islands, by a tap on each, or with the keys.
fn build(game: &mut Player, board: &Board, way: usize, how: usize) {
    let [a, b] = board.ways[way];
    let (from, to) = (isle_at(board, a), isle_at(board, b));
    match how {
        0 => {
            let part = |t: f32| (from.0 + (to.0 - from.0) * t, from.1 + (to.1 - from.1) * t);
            game.pointer(PointerPhase::Down, from.0, from.1).unwrap();
            for t in [0.3, 0.6] { game.pointer(PointerPhase::Move, part(t).0, part(t).1).unwrap(); game.items(false).unwrap(); }
            game.pointer(PointerPhase::Up, part(0.6).0, part(0.6).1).unwrap();
            common::moment(game);
        }
        1 => common::press(game, (from.0 + to.0) / 2.0, (from.1 + to.1) / 2.0),
        2 => { common::press(game, from.0, from.1); common::press(game, to.0, to.1); }
        _ => {
            walk_to(game, a);
            key(game, " ");
            let ((ax, ay, _), (bx, by, _)) = (board.isles[a], board.isles[b]);
            key(game, if ax == bx { if by > ay { "ArrowDown" } else { "ArrowUp" } } else if bx > ax { "ArrowRight" } else { "ArrowLeft" });
            if game.state()["won"] == 0 { key(game, " "); }
        }
    }
}

#[test]
fn a_lagoon_is_joined_by_pulling_by_taps_or_by_keys() {
    for level in (0..=LEVELS).chain([50, 321, 600, 1300, 1700, 2000]) {
        let mut game = at_level(level);
        let board = board_of(&game);
        for way in 0..board.ways.len() {
            for n in 1..=board.right[way] {
                assert_eq!(game.state()["won"], 0);
                // (The middle of a long way may be where another crosses it)
                let how = level as usize % 4;
                build(&mut game, &board, way, if how == 1 && !board.crossed[way].is_empty() { 0 } else { how });
                assert_eq!(set_of(&game)[way], n, "level {level}, way {way}");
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
fn a_way_has_one_bridge_then_two_then_none_and_undo_takes_each_back() {
    let mut game = at_level(8);
    let board = board_of(&game);
    let first = game.state()["set"].clone();
    for want in [1, 2, 0, 1] {
        build(&mut game, &board, 0, 0);
        assert_eq!(set_of(&game)[0], want);
    }
    let mut again = open("bridges", 0, 5).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    assert_eq!(again.state(), game.state());
    for want in [0, 2] {
        key(&mut again, "z");
        assert_eq!(set_of(&again)[0], want);
    }
    press_spot(&mut again, "again");
    assert_eq!((&again.state()["set"], again.state()["past"].as_array().unwrap().len()), (&first, 0));
}

#[test]
fn bridges_never_cross() {
    let mut tried = 0;
    for level in 5..=LEVELS {
        let mut game = at_level(level);
        let board = board_of(&game);
        let Some(way) = (0..board.ways.len()).find(|&k| !board.crossed[k].is_empty()) else { continue };
        build(&mut game, &board, way, 0);
        let set = set_of(&game);
        build(&mut game, &board, board.crossed[way][0], 0);
        assert_eq!((set_of(&game), game.state()["past"].as_array().unwrap().len()), (set, 1), "level {level}");
        tried += 1;
    }
    assert!(tried > 15);
}

#[test]
fn a_hint_finds_what_cant_be_right_first() {
    let mut game = at_level(12);
    let board = board_of(&game);
    let way = board.right.iter().position(|n| *n == 1).unwrap();
    build(&mut game, &board, way, 0);
    build(&mut game, &board, way, 0);
    press_spot(&mut game, "hint");
    assert_eq!((&game.state()["tip"]["why"], &game.state()["tip"]["set"]), (&json!("mistake"), &json!([[way, 1]])));
    press_spot(&mut game, "hint");
    assert_eq!(set_of(&game)[way], 1);
}

/// Bridges anywhere there's room, without a thought for who's left, seldom join everyone, and hints go on from there.
#[test]
fn careless_bridges_join_few_lagoons() {
    let mut joined = 0;
    for level in 7..=LEVELS {
        let mut game = at_level(level);
        let board = board_of(&game);
        let mut random = Random::new(level as u64);
        loop {
            let free: Vec<usize> = (0..board.ways.len()).filter(|&k| board.room(&set_of(&game), k) > 0).collect();
            let Some(way) = random.pick(&free) else { break };
            build(&mut game, &board, *way, 0);
        }
        joined += i32::from(game.state()["won"] != 0);
        for _ in 0..200 {
            if game.state()["won"] != 0 { break; }
            press_spot(&mut game, "hint");
        }
        assert_ne!(game.state()["won"], 0, "hints don't finish level {level} from there");
    }
    assert!(joined <= 5, "careless bridges joined {joined} of 34 lagoons");
}

#[test]
fn todays_lagoon_is_the_same_for_everybody_and_new_each_day() {
    let day = |seed: u64, day: i64| {
        let mut game = open("bridges", 0, seed).unwrap();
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
fn the_win_is_kept_with_the_last_bridge() {
    let moments = common::keeps_its_wins("bridges", || {
        let mut game = at_level(4);
        let board = board_of(&game);
        for way in 0..board.ways.len() {
            for _ in 0..board.right[way] { build(&mut game, &board, way, 3); }
        }
        end(&mut game);
    });
    assert_eq!(moments, 0);
}

/// Where the islands of a level are, for guide.json.
#[test]
#[ignore = "It only prints places"]
fn show_places() {
    for level in [2, 6, 13, 38] {
        let board = board_of(&at_level(level));
        println!("level {level} {} {:?}", board.text(), board.solve(3));
        println!("{}", (0..board.isles.len()).map(|i| { let (x, y) = isle_at(&board, i); format!("{i}:{} [{x:.3},{y:.3}]", board.isles[i].2) }).collect::<Vec<_>>().join("  "));
        println!("{}", board.ways.iter().zip(&board.right).map(|(w, n)| format!("{}-{}:{n}", w[0], w[1])).collect::<Vec<_>>().join("  "));
    }
}
