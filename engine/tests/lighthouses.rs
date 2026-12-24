//! Lighthouses: every board has one answer that's found by reasoning alone, hints say why and finish any board, and a win
//! is kept with the last lighthouse.

mod common;
use common::{map_of, open, press_spot, read};
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};

/* ---- The rules, and a solver that only takes steps a person would ---- */

/// A board as game.json writes it: how wide it is, and then a letter for each square. `.` is water, `*` water where a
/// lighthouse goes, `#` a rock, and 0 to 4 a rock with a number.
#[derive(Clone)]
struct Board {
    w: usize,
    cells: Vec<u8>,
    sees: Vec<Vec<usize>>,
    beside: Vec<Vec<usize>>,
}

const OPEN: u8 = 0;
const LAMP: u8 = 1;
const NONE: u8 = 2;

impl Board {
    fn new(w: usize, cells: Vec<u8>) -> Self {
        let h = cells.len() / w;
        let water = |x: i32, y: i32| (0..w as i32).contains(&x) && (0..h as i32).contains(&y) && matches!(cells[y as usize * w + x as usize], b'.' | b'*');
        let (mut sees, mut beside) = (Vec::new(), Vec::new());
        for i in 0..cells.len() {
            let (x, y) = ((i % w) as i32, (i / w) as i32);
            let (mut far, mut near) = (Vec::new(), Vec::new());
            for (dx, dy) in [(0, -1), (1, 0), (0, 1), (-1, 0)] {
                let (mut a, mut b) = (x + dx, y + dy);
                if water(a, b) {
                    near.push(b as usize * w + a as usize);
                }
                while water(a, b) {
                    far.push(b as usize * w + a as usize);
                    (a, b) = (a + dx, b + dy);
                }
            }
            sees.push(if water(x, y) { far } else { Vec::new() });
            beside.push(near);
        }
        Self { w, cells, sees, beside }
    }
    fn read(text: &str) -> Self {
        Self::new(usize::from(text.as_bytes()[0] - b'0'), text.as_bytes()[1..].to_vec())
    }
    fn text(&self) -> String {
        format!("{}{}", self.w, String::from_utf8(self.cells.clone()).unwrap())
    }
    fn water(&self, i: usize) -> bool {
        matches!(self.cells[i], b'.' | b'*')
    }
    fn number(&self, i: usize) -> Option<usize> {
        self.cells[i].is_ascii_digit().then(|| usize::from(self.cells[i] - b'0'))
    }
    fn is_lit(&self, set: &[u8], i: usize) -> bool {
        set[i] == LAMP || self.sees[i].iter().any(|&j| set[j] == LAMP)
    }
    /// Whether a lighthouse could still go here, as far as can be seen.
    fn can(&self, set: &[u8], i: usize) -> bool {
        self.water(i) && set[i] == OPEN && !self.is_lit(set, i)
    }
    fn done(&self, set: &[u8]) -> bool {
        (0..self.cells.len()).all(|i| match self.number(i) {
            Some(n) => self.beside[i].iter().filter(|&&j| set[j] == LAMP).count() == n,
            None => !self.water(i) || self.is_lit(set, i),
        })
    }
    /// The next step, no harder than `most`, as how hard it is and what it says about some squares.
    fn step(&self, set: &[u8], most: usize) -> Option<(usize, Vec<(usize, u8)>)> {
        let all = 0..self.cells.len();
        let can: Vec<bool> = all.clone().map(|i| self.can(set, i)).collect();
        let open = |list: &[usize]| list.iter().copied().filter(|&j| can[j]).collect::<Vec<_>>();
        let needs = |i: usize| self.number(i).map(|n| n as i32 - self.beside[i].iter().filter(|&&j| set[j] == LAMP).count() as i32);
        // 0: a rock has all it wants, or wants all there's room for
        for i in all.clone() {
            let Some(need) = needs(i) else { continue };
            let room = open(&self.beside[i]);
            if !room.is_empty() && (need == 0 || need == room.len() as i32) {
                return Some((0, room.into_iter().map(|j| (j, if need == 0 { NONE } else { LAMP })).collect()));
            }
        }
        // 1: one square is all that can still light a dark one
        let dark: Vec<(usize, Vec<usize>)> = all.clone().filter(|&i| self.water(i) && !self.is_lit(set, i)).map(|i| (i, [i].into_iter().chain(self.sees[i].iter().copied()).filter(|&j| can[j]).collect())).collect();
        if most >= 1 && let Some((_, from)) = dark.iter().find(|(_, from)| from.len() == 1) {
            return Some((1, vec![(from[0], LAMP)]));
        }
        // 2: a lighthouse here would light squares that a rock needs for its own
        if most >= 2 {
            for i in all.clone().filter(|&i| needs(i).is_some_and(|n| n > 0)) {
                let room = open(&self.beside[i]);
                for x in all.clone().filter(|&x| can[x]) {
                    let left = room.iter().filter(|&&j| j != x && !self.sees[x].contains(&j)).count() as i32;
                    if left + i32::from(room.contains(&x)) < needs(i).unwrap() {
                        return Some((2, vec![(x, NONE)]));
                    }
                }
            }
        }
        // 3: with a lighthouse here, a dark square could never be lit
        if most >= 3 {
            for (i, from) in &dark {
                for x in all.clone().filter(|&x| can[x] && x != *i && !self.sees[x].contains(i)) {
                    if from.iter().all(|j| *j == x || self.sees[x].contains(j)) {
                        return Some((3, vec![(x, NONE)]));
                    }
                }
            }
        }
        None
    }
    /// How many steps of each kind finish the board, or nothing when they don't.
    fn solve(&self, most: usize) -> Option<[usize; 4]> {
        let mut set = vec![OPEN; self.cells.len()];
        let mut used = [0; 4];
        while let Some((kind, what)) = self.step(&set, most) {
            used[kind] += 1;
            for (i, value) in what {
                set[i] = value;
            }
        }
        self.done(&set).then_some(used)
    }
    /// How many answers there are, up to 2, by trying everything.
    fn answers(&self, set: &mut Vec<u8>) -> usize {
        let over = |set: &[u8]| (0..self.cells.len()).any(|i| self.number(i).is_some_and(|n| {
            let have = self.beside[i].iter().filter(|&&j| set[j] == LAMP).count();
            have > n || have + self.beside[i].iter().filter(|&&j| self.can(set, j)).count() < n
        }));
        if over(set) {
            return 0;
        }
        let dark = (0..self.cells.len()).filter(|&i| self.water(i) && !self.is_lit(set, i));
        let Some(from) = dark.map(|i| [i].into_iter().chain(self.sees[i].iter().copied()).filter(|&j| self.can(set, j)).collect::<Vec<_>>()).min_by_key(Vec::len) else { return usize::from(self.done(set)) };
        let before = set.clone();
        let mut found = 0;
        for j in from {
            set[j] = LAMP;
            found += self.answers(set);
            if found > 1 {
                break;
            }
            // (The other answers have none here)
            set[j] = NONE;
        }
        set.clone_from(&before);
        found
    }
}

/// Makes a board whose hardest step is `hard`, with at least `least` steps of that kind.
fn make(random: &mut Random, w: usize, h: usize, hard: usize, least: usize) -> Board {
    loop {
        let n = w * h;
        let mut cells = vec![b'.'; n];
        // (Rocks lie the same way round from both ends)
        let rocks = n * (18 + random.below(8)) / 100;
        while cells.iter().filter(|c| **c == b'#').count() < rocks {
            let i = random.below(n);
            cells[i] = b'#';
            cells[n - 1 - i] = b'#';
        }
        let board = Board::new(w, cells.clone());
        let water: Vec<usize> = (0..n).filter(|&i| cells[i] == b'.').collect();
        // (Water that's shut in all round would be a gift)
        if water.iter().filter(|&&i| board.sees[i].is_empty()).count() > 0 {
            continue;
        }
        let mut set = vec![OPEN; n];
        let mut order = water;
        random.shuffle(&mut order);
        for i in order {
            if !board.is_lit(&set, i) {
                set[i] = LAMP;
                cells[i] = b'*';
            }
        }
        let mut order: Vec<usize> = (0..n).filter(|&i| cells[i] == b'#').collect();
        random.shuffle(&mut order);
        for &i in &order {
            cells[i] = b'0' + board.beside[i].iter().filter(|&&j| set[j] == LAMP).count() as u8;
        }
        if Board::new(w, cells.clone()).solve(hard).is_none() {
            continue;
        }
        // Takes away what isn't needed, though an easy board keeps a few more
        let keep = if hard < 2 { 2 } else { 0 };
        for &i in order.iter().skip(keep) {
            let was = std::mem::replace(&mut cells[i], b'#');
            if Board::new(w, cells.clone()).solve(hard).is_none() {
                cells[i] = was;
            }
        }
        let board = Board::new(w, cells);
        let used = board.solve(hard).unwrap();
        if used[hard] >= least && board.cells.iter().filter(|c| c.is_ascii_digit()).count() >= 3 {
            return board;
        }
    }
}

/// Prints the boards for game.json.
#[test]
#[ignore = "It only makes the boards"]
fn make_boards() {
    let mut random = Random::new(20261224);
    let mut levels = Vec::new();
    for (w, h, hard, least, many) in [
        (4, 4, 0, 2, 2), (5, 5, 1, 1, 4), (5, 6, 1, 2, 4),
        (6, 6, 1, 3, 5), (6, 7, 2, 1, 5),
        (7, 7, 2, 2, 5), (7, 8, 2, 3, 5),
        (7, 7, 3, 1, 4), (7, 8, 3, 2, 6),
    ] {
        for _ in 0..many { levels.push(make(&mut random, w, h, hard, least).text()); }
    }
    let mut more = Vec::new();
    for i in 0..240 {
        let (w, h, hard, least) = [(6, 7, 2, 1), (7, 7, 2, 2), (7, 8, 3, 1), (6, 7, 3, 1), (7, 7, 3, 1), (7, 8, 2, 3), (7, 8, 3, 2), (7, 8, 3, 3)][i % 8];
        more.push(make(&mut random, w, h, hard, least).text());
    }
    std::fs::write(std::env::var("OUT").unwrap(), json!({ "levels": levels, "more": more }).to_string()).unwrap();
}

/* ---- The game ---- */

const LEVELS: i64 = 40;

fn boards(list: &str) -> Vec<Board> {
    let data: Value = serde_json::from_str(&read("lighthouses", "game.json")).unwrap();
    data["content"][list].as_array().unwrap().iter().map(|text| Board::read(text.as_str().unwrap())).collect()
}

/// A level at its start, with all the story told. Today's is 0.
fn at_level(level: i64) -> Player {
    let mut game = open("lighthouses", 0, 5).unwrap();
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
    let cells = numbers(&state["rock"]).into_iter().zip(numbers(&state["right"])).map(|(rock, right)| match rock { -2 => if right == 1 { b'*' } else { b'.' }, -1 => b'#', n => b'0' + n as u8 }).collect();
    Board::new(state["w"].as_u64().unwrap() as usize, cells)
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

/// Goes to a square with the arrow keys.
fn walk_to(game: &mut Player, square: usize) {
    if game.state()["pick"] == -1 { key(game, " "); }
    let w = game.state()["w"].as_u64().unwrap() as usize;
    for _ in 0..40 {
        let at = game.state()["pick"].as_u64().unwrap() as usize;
        if at == square { return; }
        key(game, if at % w < square % w { "ArrowRight" } else if at % w > square % w { "ArrowLeft" } else if at < square { "ArrowDown" } else { "ArrowUp" });
    }
    panic!("the keys never get to square {square}");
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
        let used = board.solve(3).unwrap_or_else(|| panic!("board {i} needs a guess: {}", board.text()));
        hardest.push(used.iter().rposition(|n| *n > 0).unwrap());
        assert_eq!(board.answers(&mut vec![OPEN; board.cells.len()]), 1, "board {i}: {}", board.text());
        let right: Vec<u8> = board.cells.iter().map(|c| if *c == b'*' { LAMP } else { OPEN }).collect();
        assert!(board.done(&right), "board {i} says the wrong answer");
    }
    // Easy ones first
    assert!(hardest[..10].iter().all(|k| *k < 2) && hardest[30..40].iter().all(|k| *k == 3), "{hardest:?}");
    let different: std::collections::HashSet<_> = levels.iter().chain(&more).map(Board::text).collect();
    assert_eq!(different.len(), 280);
}

#[test]
fn hints_give_a_true_reason_and_finish_every_board() {
    let mut seen = std::collections::BTreeSet::new();
    // (Past 280, the boards come round again from their other sides)
    for level in (0..=LEVELS).chain((41..2200).step_by(77)) {
        let mut game = at_level(level);
        let board = board_of(&game);
        for _ in 0..200 {
            if game.state()["won"] != 0 { break; }
            let set = set_of(&game);
            press_spot(&mut game, "hint");
            let tip = game.state()["tip"].clone();
            assert_eq!(set_of(&game), set, "the first press only shows it");
            // The same step, for the same reason, as the solver here finds by itself
            let (kind, what) = board.step(&set, 3).unwrap();
            let why = tip["why"].as_str().unwrap();
            assert_eq!(kind, ["full room", "only", "short", "never"].iter().position(|k| k.contains(why)).unwrap());
            assert_eq!(tip["set"], json!(what), "level {level}: {tip}");
            for (i, value) in what { assert_eq!(value == LAMP, board.cells[i] == b'*', "level {level}: {tip}"); }
            assert!(tip["says"].as_str().unwrap().len() < 120);
            seen.insert(why.to_string());
            press_spot(&mut game, "hint");
        }
        // (Up to three hints still give two stars)
        assert!([1, 2].contains(&game.state()["won"].as_i64().unwrap()), "hints don't finish level {level}, or cost nothing");
        end(&mut game);
    }
    assert_eq!(seen.len(), 5, "{seen:?}");
}

#[test]
fn a_bay_is_won_by_taps_or_by_keys_with_three_stars() {
    for level in (0..=LEVELS).chain([50, 321, 600, 1300, 1700, 2000]) {
        let mut game = at_level(level);
        let board = board_of(&game);
        for i in (0..board.cells.len()).filter(|i| board.cells[*i] == b'*') {
            assert_eq!(game.state()["won"], 0);
            if level % 2 == 0 {
                walk_to(&mut game, i);
                key(&mut game, " ");
            } else {
                let (x, y) = place_of(&board, i);
                common::press(&mut game, x, y);
            }
            assert_eq!(set_of(&game)[i], LAMP, "level {level}, square {i}");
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

/// Where a square is in the view, by the same camera as the game's: `look_at_it` in its script.
fn place_of(board: &Board, square: usize) -> (f32, f32) {
    let (w, h) = (board.w as f64, (board.cells.len() / board.w) as f64);
    let far = ((w + 0.7) * 1.8).max((h + 0.4) * 1.55) + 0.4;
    let from = [far * 0.93, h / 2.0 + far * 0.4];
    let to = [0.0, h / 2.0 - 0.2];
    let long = (to[0] - from[0]).hypot(to[1] - from[1]);
    let ahead = [(to[0] - from[0]) / long, (to[1] - from[1]) / long];
    let (dx, dy, dz) = ((square % board.w) as f64 + 0.5 - w / 2.0, 0.05 - from[0], (square / board.w) as f64 + 0.5 - from[1]);
    let depth = dy * ahead[0] + dz * ahead[1];
    let up = dy * -ahead[1] + dz * ahead[0];
    let scale = 0.5 / (33.0_f64.to_radians() / 2.0).tan() / depth;
    ((0.5 + dx * scale) as f32, (0.75 - up * scale) as f32)
}

#[test]
fn a_tap_goes_from_lighthouse_to_buoy_to_nothing_and_undo_takes_each_back() {
    let mut game = at_level(3);
    let board = board_of(&game);
    let first = game.state()["set"].clone();
    let i = board.cells.iter().position(|c| *c == b'.').unwrap();
    walk_to(&mut game, i);
    for want in [LAMP, NONE, OPEN, LAMP] {
        key(&mut game, " ");
        assert_eq!(set_of(&game)[i], want);
    }
    // Where it's lit already there's only the buoy, so two never shine on each other
    let lit = board.sees[i][0];
    walk_to(&mut game, lit);
    key(&mut game, " ");
    assert_eq!(set_of(&game)[lit], NONE);
    key(&mut game, "x");
    assert_eq!(set_of(&game)[lit], OPEN);
    let mut again = open("lighthouses", 0, 5).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    assert_eq!(again.state(), game.state());
    key(&mut again, "z");
    assert_eq!(set_of(&again)[lit], NONE);
    press_spot(&mut again, "again");
    assert_eq!((&again.state()["set"], again.state()["past"].as_array().unwrap().len()), (&first, 0));
}

#[test]
fn a_hint_finds_what_cant_be_right_first() {
    let mut game = at_level(12);
    let board = board_of(&game);
    let wrong = board.cells.iter().position(|c| *c == b'.').unwrap();
    walk_to(&mut game, wrong);
    key(&mut game, " ");
    press_spot(&mut game, "hint");
    assert_eq!(game.state()["tip"]["why"], "mistake");
    press_spot(&mut game, "hint");
    assert_eq!(set_of(&game)[wrong], OPEN);
    let right = board.cells.iter().position(|c| *c == b'*').unwrap();
    walk_to(&mut game, right);
    key(&mut game, "x");
    press_spot(&mut game, "hint");
    assert_eq!(game.state()["tip"]["set"], json!([[right, 0]]));
}

/// Lighthouses anywhere it's dark, without a look at the numbers, seldom do. Nothing is lost by it either: hints go on from
/// there.
#[test]
fn careless_lighthouses_light_few_bays() {
    let mut lit = 0;
    for level in 5..=LEVELS {
        let mut game = at_level(level);
        let board = board_of(&game);
        let mut order: Vec<usize> = (0..board.cells.len()).filter(|i| board.water(*i)).collect();
        Random::new(level as u64).shuffle(&mut order);
        for i in order {
            if game.state()["won"] == 0 && !board.is_lit(&set_of(&game), i) {
                game.act(&json!(["set", { "pick": i }])).unwrap();
                key(&mut game, " ");
            }
        }
        lit += i32::from(game.state()["won"] != 0);
        for _ in 0..300 {
            if game.state()["won"] != 0 { break; }
            press_spot(&mut game, "hint");
        }
        assert_ne!(game.state()["won"], 0, "hints don't finish level {level} from there");
    }
    assert!(lit <= 4, "careless lighthouses lit {lit} of 36 bays");
}

#[test]
fn todays_bay_is_the_same_for_everybody_and_new_each_day() {
    let day = |seed: u64, day: i64| {
        let mut game = open("lighthouses", 0, seed).unwrap();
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
fn the_win_is_kept_at_the_last_lighthouse() {
    let moments = common::keeps_its_wins("lighthouses", || {
        let mut game = at_level(4);
        let board = board_of(&game);
        for i in (0..board.cells.len()).filter(|i| board.cells[*i] == b'*') {
            walk_to(&mut game, i);
            key(&mut game, " ");
        }
        end(&mut game);
    });
    assert_eq!(moments, 0);
}

/// Where the squares of a level are, for guide.json.
#[test]
#[ignore = "It only prints places"]
fn show_places() {
    for level in [2, 6, 13, 38] {
        let game = at_level(level);
        let board = board_of(&game);
        for i in 0..board.cells.len() {
            let (x, y) = place_of(&board, i);
            print!("{}{} {:.3},{:.3}  ", if i % board.w == 0 { "\n" } else { "" }, board.cells[i] as char, x, y);
        }
        println!("\nlevel {level} {:?}", board.solve(3));
    }
}
