//! Five in a Row: its rules, that each rival beats the one below, that a careful player beats Sprig, and that saves reload.

mod common;
use common::{open, press_cell};
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};

const GAME: &str = "five-in-a-row";
const FRIEND: usize = 3;
const SIZE: usize = 11;

fn board(player: &Player) -> Vec<Vec<i64>> {
    serde_json::from_value(player.state()["board"].clone()).unwrap()
}

/// Lets the rival think and move. Its place, or nothing when the game is over.
fn answer(player: &mut Player) -> Option<(usize, usize)> {
    let before = player.state()["count"].clone();
    for _ in 0..2000 {
        let state = player.state();
        if state["count"] != before {
            let at = common::cell(&state["last"]);
            return Some(at);
        }
        if state["over"] == true || state["turn"] == 1 {
            return None;
        }
        player.frame(0.05).unwrap();
    }
    panic!("it never moved");
}

/// Two rivals against each other, in two games at once: each one's move is made in the other's game by hand. The winner's level.
fn duel(first: usize, second: usize, seed: u64) -> Option<usize> {
    let mut random = Random::new(seed);
    let (mut a, mut b) = (open(GAME, first, seed).unwrap(), open(GAME, second, seed).unwrap());
    // (The second one's first goo is put down for it, somewhere near the middle)
    let mut at = (4 + random.below(3), 4 + random.below(3));
    let mut empty = vec![vec![0; SIZE]; SIZE];
    empty[at.0][at.1] = 2;
    b.act(&json!(["set", { "board": empty, "count": 1 }])).unwrap();
    loop {
        press_cell(&mut a, at.0, at.1);
        let Some(next) = answer(&mut a) else { return (a.state()["won"] == 1).then_some(second) };
        press_cell(&mut b, next.0, next.1);
        let Some(next) = answer(&mut b) else { return (b.state()["won"] == 1).then_some(first) };
        at = next;
    }
}

#[test]
fn each_rival_beats_the_one_below() {
    let games = std::env::var("GAMES").map_or(8, |n| n.parse().unwrap());
    for (low, high) in [(0, 1), (1, 2)] {
        let (mut won, mut lost) = (0, 0);
        for seed in 0..games {
            let winner = if seed % 2 == 0 { duel(low, high, seed) } else { duel(high, low, seed) };
            if winner == Some(high) { won += 1 } else if winner == Some(low) { lost += 1 }
        }
        println!("level {high} against {low}: {won} won, {lost} lost");
        assert!(won * 4 >= games * 3 && lost * 8 <= games, "level {high} won {won} and lost {lost} of {games} against {low}");
    }
}

/// How many of a side's goos lie in the best line through a cell, had it played there.
fn line(board: &[Vec<i64>], side: i64, row: usize, col: usize) -> usize {
    let mut best = 0;
    for (dr, dc) in [(0, 1), (1, 0), (1, 1), (1, -1)] {
        for from in -4..=0 {
            let cells: Vec<Option<i64>> = (0..5)
                .map(|i| {
                    let (r, c) = (row as i64 + dr * (from + i), col as i64 + dc * (from + i));
                    let inside = (0..SIZE as i64).contains(&r) && (0..SIZE as i64).contains(&c);
                    inside.then(|| if (r, c) == (row as i64, col as i64) { side } else { board[r as usize][c as usize] })
                })
                .collect();
            if cells.iter().all(|c| c.is_some_and(|c| c != 3 - side)) {
                best = best.max(cells.iter().filter(|c| **c == Some(side)).count());
            }
        }
    }
    best
}

/// A child's way to play: finish a line, stop a four, or else make the longest line there is. Or, without care, anywhere.
fn play(level: usize, seed: u64, care: bool) -> Player {
    let mut player = open(GAME, level, seed).unwrap();
    let mut random = Random::new(seed + 50);
    while player.state()["over"] != true {
        let now = board(&player);
        let mut open: Vec<(usize, usize)> = (0..SIZE * SIZE).map(|i| (i / SIZE, i % SIZE)).filter(|(r, c)| now[*r][*c] == 0).collect();
        random.shuffle(&mut open);
        let worth = |&(r, c): &(usize, usize)| {
            let (mine, theirs) = (line(&now, 1, r, c), line(&now, 2, r, c));
            if mine == 5 { 100 } else if theirs == 5 { 90 } else { mine * 2 + usize::from(theirs == 4) * 3 }
        };
        let at = if care { *open.iter().max_by_key(|at| worth(at)).unwrap() } else { open[0] };
        press_cell(&mut player, at.0, at.1);
        answer(&mut player);
    }
    player
}

#[test]
fn a_child_can_beat_sprig_and_careless_play_loses() {
    let wins = |level, care| (0..8).filter(|seed| play(level, *seed, care).state()["won"] == 1).count();
    let (child, careless) = (wins(0, true), wins(0, false));
    println!("of 8 against Sprig: {child} with a little care, {careless} without");
    assert!(child >= 5 && careless <= 1, "{child} and {careless}");
    assert!(wins(2, true) <= 1, "the King is no pushover");
}

/// Plays these cells one after another at one screen, and gives how it stands.
fn between_friends(cells: &[(usize, usize)]) -> Player {
    let mut player = open(GAME, FRIEND, 3).unwrap();
    for &(row, col) in cells {
        press_cell(&mut player, row, col);
    }
    player
}

#[test]
fn five_win_in_every_direction_and_four_dont() {
    for (dr, dc) in [(0_i32, 1_i32), (1, 0), (1, 1), (1, -1)] {
        let at = |i: usize| ((3 + dr * i as i32) as usize, (5 + dc * i as i32) as usize);
        // The other side fills the edge, with gaps
        let mut cells = Vec::new();
        for i in 0..5 {
            cells.push(at(i));
            cells.push((10, i * 2));
        }
        let four = between_friends(&cells[..8]);
        assert_eq!(four.state()["over"], false);
        assert_eq!(four.state()["hot"].as_array().unwrap().len() % 4, 0);
        let mut five = between_friends(&cells[..9]);
        assert_eq!(five.state()["won"], 1, "{dr} {dc}");
        let status = five.status().unwrap();
        assert!(status.finished && status.won && status.status.is_empty() && status.result == "Blue wins!", "{}", status.result);
        // Nothing more can be put down
        let before = board(&five);
        press_cell(&mut five, 0, 0);
        assert_eq!(board(&five), before);
    }
}

#[test]
fn a_taken_square_stays_as_it_was() {
    let player = between_friends(&[(5, 5), (5, 5), (5, 6)]);
    let state = player.state();
    assert_eq!((state["count"].as_i64(), &state["board"][5][5], &state["board"][5][6]), (Some(2), &json!(1), &json!(2)));
}

#[test]
fn a_full_board_is_a_draw() {
    // Pairs in a pattern with no five anywhere, but for the last cell
    let mut rows: Vec<Vec<i64>> = (0..SIZE).map(|r| (0..SIZE).map(|c| if (c + 2 * (r % 2) + r / 2 % 2) % 4 < 2 { 1 } else { 2 }).collect()).collect();
    rows[0][0] = 0;
    let mut player = open(GAME, FRIEND, 3).unwrap();
    player.act(&json!(["set", { "board": rows, "count": SIZE * SIZE - 1 }])).unwrap();
    press_cell(&mut player, 0, 0);
    let status = player.status().unwrap();
    assert!(status.finished && !status.won && status.result.contains("draw"), "{}", status.result);
}

#[test]
fn every_rival_finishes_five_and_stops_yours() {
    for level in 0..FRIEND {
        for (row, side) in [(3, 2), (7, 1)] {
            let mut rows = vec![vec![0; SIZE]; SIZE];
            // Four with one end open, and as many of the other side's here and there
            rows[row][0] = 3 - side;
            for col in 1..5 {
                rows[row][col] = side;
            }
            let mut player = open(GAME, level, 5).unwrap();
            player.act(&json!(["set", { "board": rows, "count": 5 }])).unwrap();
            press_cell(&mut player, 10, 10);
            assert_eq!(answer(&mut player), Some((row, 5)), "level {level} and {side}'s four");
            assert_eq!(player.state()["won"] == 2, side == 2);
        }
    }
}

#[test]
fn undo_takes_back_your_goo_and_the_rivals_answer() {
    for level in 0..=FRIEND {
        let mut player = open(GAME, level, 5).unwrap();
        press_cell(&mut player, 5, 5);
        if level < FRIEND { answer(&mut player); } else { press_cell(&mut player, 5, 6); }
        let before = board(&player);
        press_cell(&mut player, 1, 1);
        if level < FRIEND { answer(&mut player); }
        assert!(player.undo().unwrap());
        assert_eq!(board(&player), before);
    }
}

#[test]
fn a_game_closed_while_the_king_thinks_goes_on() {
    let mut player = open(GAME, 2, 5).unwrap();
    press_cell(&mut player, 5, 5);
    answer(&mut player);
    press_cell(&mut player, 4, 5);
    player.frame(0.05).unwrap();
    let mut again = open(GAME, 2, 5).unwrap();
    assert!(again.restore(&player.save()).unwrap());
    let state: Value = again.state();
    assert_eq!(state, player.state());
    again.act(&json!(["wait", 0.02])).unwrap();
    assert!(answer(&mut again).is_some());
    assert_eq!(again.state()["turn"], 1);
}

/// `cargo test --release --test five_in_a_row -- --ignored --nocapture how_long` prints how long the King's frames take.
#[test]
#[ignore = "It only prints times"]
fn how_long_the_king_thinks() {
    let mut player = open(GAME, 2, 5).unwrap();
    for (row, col) in [(5, 5), (4, 5), (6, 4), (3, 6), (7, 2)] {
        press_cell(&mut player, row, col);
        let (mut frames, mut longest, began) = (0, std::time::Duration::ZERO, std::time::Instant::now());
        while player.state()["turn"] == 2 && player.state()["over"] != true {
            let one = std::time::Instant::now();
            player.frame(0.016).unwrap();
            longest = longest.max(one.elapsed());
            frames += 1;
        }
        println!("{frames} frames, {:.1?} each, {longest:.1?} at most", began.elapsed() / frames.max(1));
    }
}

#[test]
fn a_finger_can_slide_to_the_right_square() {
    let mut player = open(GAME, FRIEND, 1).unwrap();
    let (from, to) = (player.board().unwrap().middle(4, 4), player.board().unwrap().middle(5, 6));
    player.pointer(PointerPhase::Down, from.0, from.1).unwrap();
    assert!(player.state()["count"] == 0, "nothing is put down before letting go");
    player.items(false).unwrap();
    player.pointer(PointerPhase::Move, to.0, to.1).unwrap();
    player.items(false).unwrap();
    player.pointer(PointerPhase::Up, to.0, to.1).unwrap();
    let board = board(&player);
    assert_eq!((board[4][4], board[5][6]), (0, 1));
}

#[test]
fn a_demo_plays_game_after_game_by_itself() {
    // (From the Easy level: a demo plays the King against himself)
    let mut player = open(GAME, 0, 4).unwrap();
    player.set_demo(true);
    let (mut frames, mut games, mut shortest, mut shown) = (0, 0, f64::MAX, 0.0_f64);
    let (mut warned, mut moved, mut was_over) = (false, [false; 2], false);
    while games < 2 {
        player.frame(0.05).unwrap();
        frames += 1;
        // (What it shows is drawn without a fault)
        if frames % 10 == 0 { player.items(false).unwrap(); }
        assert!(frames < 60_000, "the demo is stuck: {}", player.state());
        let state = player.state();
        if !state["demo_pick"].is_null() {
            shown += 0.05;
        } else if shown > 0.0 {
            shortest = shortest.min(shown);
            shown = 0.0;
        }
        if let Some(row) = state["last"]["row"].as_u64() {
            let col = state["last"]["col"].as_u64().unwrap() as usize;
            moved[state["board"][row as usize][col].as_u64().unwrap() as usize - 1] = true;
        }
        warned |= state["hot"].as_array().is_some_and(|h| !h.is_empty());
        let over = state["over"] == true;
        if over && !was_over {
            games += 1;
            println!("game {games}: {} goos, won by {}", state["count"], state["won"]);
        }
        was_over = over;
        // (Nothing pressed reaches it, and it never ends for the page)
        assert!(!player.pointer(PointerPhase::Down, 0.5, 0.7).unwrap() && !player.key("Enter").unwrap());
        assert!(!player.is_finished());
    }
    assert_eq!(moved, [true; 2], "a side never moved");
    assert!(warned, "nobody was ever one short of five");
    assert!(shortest > 0.9, "it moved after only {shortest}s");
}
