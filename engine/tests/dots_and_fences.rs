//! Dots and Fences: closing gardens and building again, against rules worked out here, the King's plans for long rows, and
//! that each rival beats the one below.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};

const GAME: &str = "dots-and-fences";
const FRIEND: usize = 3;
const HARD: usize = 2;

/// The four fences around a garden, in this test's own words.
fn around(n: usize, g: usize) -> [usize; 4] {
    let (row, col, lying) = (g / n, g % n, n * (n + 1));
    [row * n + col, (row + 1) * n + col, lying + row * (n + 1) + col, lying + row * (n + 1) + col + 1]
}

#[derive(Clone)]
struct Board {
    n: usize,
    fences: Vec<i64>,
    gardens: Vec<i64>,
    turn: i64,
}

impl Board {
    fn new(n: usize) -> Self {
        Self { n, fences: vec![0; 2 * n * (n + 1)], gardens: vec![0; n * n], turn: 1 }
    }
    fn sides(&self, g: usize) -> usize {
        around(self.n, g).iter().filter(|f| self.fences[**f] != 0).count()
    }
    /// Builds a fence, and gives how many gardens it closed.
    fn build(&mut self, f: usize) -> usize {
        assert_eq!(self.fences[f], 0);
        self.fences[f] = self.turn;
        let mut closed = 0;
        for g in 0..self.n * self.n {
            if self.gardens[g] == 0 && self.sides(g) == 4 {
                self.gardens[g] = self.turn;
                closed += 1;
            }
        }
        if closed == 0 {
            self.turn = 3 - self.turn;
        }
        closed
    }
    fn open(&self) -> Vec<usize> {
        (0..self.fences.len()).filter(|f| self.fences[*f] == 0).collect()
    }
    fn over(&self) -> bool {
        !self.gardens.contains(&0)
    }
    fn count(&self, side: i64) -> usize {
        self.gardens.iter().filter(|g| **g == side).count()
    }
    /// What closing gardens gives a fence: 1 when it closes one, -1 when it's a garden's third, and 0 otherwise.
    fn care(&self, f: usize) -> i64 {
        let most = (0..self.n * self.n).filter(|g| around(self.n, *g).contains(&f)).map(|g| self.sides(g)).max().unwrap();
        match most { 3 => 1, 2 => -1, _ => 0 }
    }
    fn put(&self, player: &mut Player) {
        let sides: Vec<usize> = (0..self.n * self.n).map(|g| self.sides(g)).collect();
        player.act(&json!(["set", { "fences": self.fences, "gardens": self.gardens, "sides": sides, "turn": self.turn, "met": true, "wait": 0.0, "row": 0 }])).unwrap();
    }
}

/// The fence a rival builds on a board where it's side 2's turn.
fn choose(player: &mut Player, board: &Board) -> usize {
    assert_eq!(board.turn, 2);
    board.put(player);
    for _ in 0..3000 {
        player.frame(0.05).unwrap();
        let now: Vec<i64> = serde_json::from_value(player.state()["fences"].clone()).unwrap();
        if let Some(f) = (0..now.len()).find(|f| now[*f] != board.fences[*f]) {
            return f;
        }
    }
    panic!("it never builds");
}

fn settle(player: &mut Player, computer: bool) {
    for _ in 0..3000 {
        if player.is_finished() || player.state()["over"] != true && !(computer && player.state()["turn"] == 2) {
            return;
        }
        player.frame(0.05).unwrap();
    }
    panic!("it never settles");
}

#[test]
fn every_fence_follows_the_rules_and_every_game_ends() {
    let mut random = Random::new(4);
    for seed in 0..12 {
        let mut player = open(GAME, FRIEND, seed).unwrap();
        let mut board = Board::new(5);
        while !board.over() {
            let open = board.open();
            assert_eq!(player.spots().len(), open.len());
            let f = open[random.below(open.len())];
            press_spot(&mut player, &format!("f{f}"));
            board.build(f);
            let state = player.state();
            assert_eq!((state["gardens"].clone(), state["turn"].clone()), (json!(board.gardens), json!(board.turn)));
        }
        settle(&mut player, false);
        let (a, b) = (board.count(1), board.count(2));
        assert_eq!(a + b, 25);
        assert_eq!(player.state()["won"], if a > b { 1 } else { 2 });
        let status = player.status().unwrap();
        assert!(status.finished && status.won && status.result.contains(&format!("{} to {}", a.max(b), a.min(b))), "{}", status.result);
    }
}

#[test]
fn one_fence_can_close_two_gardens() {
    let mut board = Board::new(5);
    for g in [0, 1] {
        for f in around(5, g) {
            if f != 31 && board.fences[f] == 0 { board.fences[f] = 2; }
        }
    }
    let mut player = open(GAME, FRIEND, 1).unwrap();
    board.put(&mut player);
    press_spot(&mut player, "f31");
    let state = player.state();
    assert_eq!((&state["gardens"][0], &state["gardens"][1], &state["turn"]), (&json!(1), &json!(1), &json!(1)));
}

/// A game between two rivals, in one board of this test's. The gardens of each.
fn duel(first: usize, second: usize, seed: u64) -> (usize, usize) {
    // (Both on the larger board)
    let new = |level: usize, seed| {
        let mut data: Value = serde_json::from_str(&common::read(GAME, "game.json")).unwrap();
        data["levels"][level]["size"] = json!(5);
        Player::new(&data.to_string(), &common::read(GAME, "script.rhai"), level, seed, "").unwrap()
    };
    let mut players = [new(first, seed), new(second, seed + 100)];
    let mut board = Board::new(5);
    let mut random = Random::new(seed);
    while !board.over() {
        // Begun by chance, so games differ
        let f = if board.open().len() > 52 {
            loop { let all = board.open(); let f = all[random.below(all.len())]; if board.care(f) == 0 { break f; } }
        } else if board.turn == 2 {
            choose(&mut players[1], &board)
        } else {
            let mut turned = board.clone();
            turned.turn = 2;
            for v in turned.fences.iter_mut().chain(turned.gardens.iter_mut()).filter(|v| **v != 0) { *v = 3 - *v; }
            choose(&mut players[0], &turned)
        };
        board.build(f);
    }
    (board.count(1), board.count(2))
}

#[test]
fn each_rival_beats_the_one_below() {
    let games = std::env::var("GAMES").map_or(16, |n| n.parse().unwrap());
    for (low, high) in [(0, 1), (1, 2)] {
        let mut won = 0;
        for seed in 0..games {
            let (a, b) = if seed % 2 == 0 { duel(high, low, seed) } else { let (a, b) = duel(low, high, seed); (b, a) };
            won += usize::from(a > b);
        }
        println!("level {high} against {low}: {won} of {games}");
        assert!(won as u64 * 3 >= games * 2, "level {high} won {won} of {games} against {low}");
    }
}

/// Wins of 10 against a rival. `care` closes what it can and gives nothing away while it can help it.
fn wins(level: usize, care: bool) -> usize {
    let mut random = Random::new(8);
    (0..10)
        .filter(|seed| {
            let mut player = open(GAME, level, *seed).unwrap();
            let n = player.state()["size"].as_u64().unwrap() as usize;
            let mut board = Board::new(n);
            loop {
                settle(&mut player, true);
                if player.is_finished() { break; }
                let state = player.state();
                board.fences = serde_json::from_value(state["fences"].clone()).unwrap();
                board.gardens = serde_json::from_value(state["gardens"].clone()).unwrap();
                let mut open = board.open();
                random.shuffle(&mut open);
                let f = if care { *open.iter().max_by_key(|f| board.care(**f)).unwrap() } else { open[0] };
                press_spot(&mut player, &format!("f{f}"));
            }
            player.state()["won"] == 1
        })
        .count()
}

#[test]
fn a_child_can_beat_sprig_and_careless_play_does_worse() {
    let (child, careless, king) = (wins(0, true), wins(0, false), wins(HARD, true));
    println!("of 10: {child} against Sprig with a little care, {careless} without, {king} against the King");
    assert!(child >= 7 && careless <= 3 && king <= 2, "{child}, {careless}, {king}");
}

/// Board 5 by 5 with every fence built but the ones inside some rows, which are lists of gardens side by side.
fn rows(rows: &[&[usize]]) -> Board {
    let mut board = Board::new(5);
    board.fences.fill(1);
    for row in rows {
        for pair in row.windows(2) {
            let shared = around(5, pair[0]).into_iter().find(|f| around(5, pair[1]).contains(f)).unwrap();
            board.fences[shared] = 0;
        }
    }
    board
}

/// With these fences at the board's edge open too, and every garden that's closed taken by side 1. Side 2 goes on.
fn ready(mut board: Board, ways_in: &[(usize, usize)]) -> Board {
    for &(g, side) in ways_in { board.fences[around(5, g)[side]] = 0; }
    for g in 0..25 { board.gardens[g] = i64::from(board.sides(g) == 4); }
    board.turn = 2;
    board
}
const TOP: usize = 0;
const BOTTOM: usize = 1;
const LEFT: usize = 2;
const RIGHT: usize = 3;

#[test]
fn the_king_leaves_two_to_make_you_open_the_next_long_row() {
    // Garden 3 has three fences, and 4 is open to its right. Below, a row of five is open at both ends
    let waiting = ready(rows(&[&[3, 4], &[20, 21, 22, 23, 24]]), &[(4, RIGHT), (20, LEFT), (24, RIGHT)]);
    let f = choose(&mut open(GAME, HARD, 3).unwrap(), &waiting);
    assert_eq!(f, around(5, 4)[RIGHT], "the King gives two away for five");
    // Granny Marl takes what she sees
    assert_eq!(choose(&mut open(GAME, 1, 3).unwrap(), &waiting), around(5, 3)[RIGHT]);
    // With nothing left after them, the King takes both
    let last = ready(rows(&[&[3, 4]]), &[(4, RIGHT)]);
    assert_eq!(choose(&mut open(GAME, HARD, 3).unwrap(), &last), around(5, 3)[RIGHT]);
}

#[test]
fn the_king_opens_the_shortest_row_between_its_two_gardens() {
    let board = ready(rows(&[&[0, 1, 2, 3], &[20, 21], &[14, 19, 24]]), &[(0, LEFT), (3, TOP), (20, LEFT), (21, BOTTOM), (14, RIGHT), (24, RIGHT)]);
    assert!((0..25).all(|g| board.sides(g) != 3));
    assert_eq!(choose(&mut open(GAME, HARD, 3).unwrap(), &board), around(5, 20)[RIGHT]);
}

#[test]
fn undo_and_a_saved_game_go_back_to_where_they_were() {
    let mut player = open(GAME, HARD, 5).unwrap();
    settle(&mut player, true);
    press_spot(&mut player, "f3");
    settle(&mut player, true);
    let before = player.state()["fences"].clone();
    let free = player.spots()[7].id.clone();
    press_spot(&mut player, &free);
    let mut again = open(GAME, HARD, 5).unwrap();
    assert!(again.restore(&player.save()).unwrap());
    settle(&mut again, true);
    assert_eq!(again.state()["fences"].as_array().unwrap().iter().filter(|f| **f != 0).count(), 4);
    settle(&mut player, true);
    assert!(player.undo().unwrap());
    assert_eq!(player.state()["fences"], before);
}

/// `cargo test --release --test dots_and_fences -- --ignored --nocapture how_long` prints how long the King's turns take.
#[test]
#[ignore = "It only prints times"]
fn how_long_the_king_thinks() {
    let mut random = Random::new(4);
    for left in [30, 14, 12, 11, 10, 9, 8, 6, 3] {
        let mut board = Board::new(5);
        while board.open().iter().filter(|f| board.care(**f) == 0).count() > left {
            let all = board.open();
            let f = all[random.below(all.len())];
            if board.care(f) == 0 { board.build(f); }
        }
        if board.turn == 1 { board.turn = 2; }
        let mut player = open(GAME, HARD, 3).unwrap();
        board.put(&mut player);
        let (mut frames, mut longest) = (0, std::time::Duration::ZERO);
        while player.state()["fences"] == json!(board.fences) {
            let one = std::time::Instant::now();
            player.frame(0.016).unwrap();
            longest = longest.max(one.elapsed());
            frames += 1;
        }
        println!("{left} left: {frames} frames, {longest:.1?} at most");
    }
}

#[test]
fn a_finger_takes_the_nearest_fence_and_can_slide_to_another() {
    let mut player = open(GAME, FRIEND, 1).unwrap();
    let spots = player.spots().to_vec();
    let at = |id: &str| spots.iter().find(|spot| spot.id == id).unwrap().middle();
    let step = at("f1").0 - at("f0").0;
    // Beside the first fence, well inside the garden, and then on to the next one along
    let (x, y) = at("f0");
    player.pointer(PointerPhase::Down, x, y + step * 0.35).unwrap();
    player.items(false).unwrap();
    assert_eq!(player.state()["fences"][0], 0, "nothing is built before letting go");
    player.pointer(PointerPhase::Move, x + step, y + step * 0.35).unwrap();
    player.pointer(PointerPhase::Up, x + step, y + step * 0.35).unwrap();
    assert_eq!((player.state()["fences"][0].clone(), player.state()["fences"][1].clone()), (json!(0), json!(1)));
}

/// A second tap on a fence that's there, such as a double tap, never builds the one beside it.
#[test]
fn a_tap_on_a_fence_that_is_there_builds_nothing() {
    let mut player = open(GAME, FRIEND, 1).unwrap();
    let built = |player: &Player| player.state()["fences"].as_array().unwrap().iter().filter(|f| **f != 0).count();
    let spots = player.spots().to_vec();
    for spot in [&spots[5], &spots[25]] {
        let (x, y) = (spot.x + spot.w / 2.0, spot.y + spot.h / 2.0);
        let before = built(&player);
        for _ in 0..2 {
            player.pointer(PointerPhase::Down, x, y).unwrap();
            player.pointer(PointerPhase::Up, x, y).unwrap();
            for _ in 0..40 { player.frame(0.05).unwrap(); }
        }
        assert_eq!(built(&player), before + 1, "{}", spot.id);
    }
}

#[test]
fn a_demo_plays_game_after_game_by_itself() {
    // (From the Easy level, with its small board: a demo plays the hardest)
    let mut player = open(GAME, 0, 4).unwrap();
    player.set_demo(true);
    let (mut frames, mut games, mut shortest, mut shown) = (0, 0, f64::MAX, 0.0_f64);
    let (mut built, mut again) = ([false; 2], false);
    let mut was_over = false;
    while games < 2 {
        player.frame(0.05).unwrap();
        frames += 1;
        // (What it shows is drawn without a fault)
        player.items(false).unwrap();
        assert!(frames < 60_000, "the demo is stuck: {}", player.state());
        let state = player.state();
        assert_eq!(state["size"], 5);
        if state["demo_pick"].as_i64().unwrap() >= 0 {
            shown += 0.05;
        } else if shown > 0.0 {
            shortest = shortest.min(shown);
            shown = 0.0;
        }
        if let Some(last) = state["last"].as_i64().filter(|f| *f >= 0) {
            built[state["fences"][last as usize].as_u64().unwrap() as usize - 1] = true;
        }
        again |= state["row"].as_i64().unwrap() > 1;
        let over = state["over"] == true;
        if over && !was_over {
            games += 1;
        }
        was_over = over;
        // (Nothing pressed reaches it, and it never ends for the page)
        assert!(!player.pointer(PointerPhase::Down, 0.5, 0.5).unwrap() && !player.key("Enter").unwrap());
        assert!(!player.is_finished() && player.spots().is_empty());
    }
    assert_eq!(built, [true; 2], "a side never built");
    assert!(again, "nobody closed gardens one after another");
    assert!(shortest > 0.6, "it built after only {shortest}s");
}
