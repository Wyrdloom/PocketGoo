//! Goo Spread: its demo. The game's rules are tested in rules.rs.

mod common;
use common::*;

#[test]
fn a_demo_plays_by_itself() {
    // (Pressed in the middle of a match between two people)
    let mut game = open("goo-spread", 3, 5).unwrap();
    press_cell(&mut game, 6, 0);
    press_cell(&mut game, 5, 1);
    for _ in 0..40 { game.frame(0.05).unwrap(); }
    assert_ne!(game.state()["board"], open("goo-spread", 3, 5).unwrap().state()["board"]);
    game.set_demo(true);
    game.frame(0.05).unwrap();
    assert_eq!(game.state()["board"], open("goo-spread", 3, 5).unwrap().state()["board"], "no match of its own began");
    let (mut frames, mut moves, mut shown, mut shortest, mut seconds) = (0, [0; 2], 0.0_f64, f64::MAX, vec![]);
    while game.state()["demo_games"].as_i64().unwrap() < 2 {
        let was = game.state();
        game.frame(0.05).unwrap();
        frames += 1;
        if frames % 10 == 0 { calls_nobody_you(&mut game); }
        assert!(frames < 40_000 && !game.is_finished(), "the demo is stuck: {}", game.state());
        let state = game.state();
        if !state["aim"].is_null() { shown += 0.05; }
        if !was["aim"].is_null() && state["aim"].is_null() && state["demo_games"] == was["demo_games"] {
            moves[was["turn"].as_u64().unwrap() as usize - 1] += 1;
            shortest = shortest.min(shown);
            shown = 0.0;
        }
        if was["over"] == false && state["over"] == true { seconds.push(frames / 20); }
        // (Nothing pressed reaches it)
        assert!(!game.key("Enter").unwrap());
    }
    println!("moves {moves:?}, matches ended after {seconds:?} seconds, a move shown at least {shortest:.2}s");
    assert!(moves[0] > 4 && moves[1] > 4 && shortest > 0.9 && seconds.len() == 2);
}

/// Every board is fair to both sides and never cut in two, and it's chosen only before the first move.
#[test]
fn boards_with_stones_are_fair_and_chosen_at_the_start() {
    let board = |game: &fabric_engine_web::Player| -> Vec<Vec<i64>> { serde_json::from_value(game.state()["board"].clone()).unwrap() };
    let mut game = open("goo-spread", 3, 5).unwrap();
    let first = board(&game);
    let mut seen = std::collections::HashSet::new();
    while seen.insert(board(&game)) {
        let now = board(&game);
        let stone = |r: usize, c: usize| now[r][c] == 3;
        for r in 0..7 {
            for c in 0..7 {
                assert_eq!((stone(r, c), stone(r, c)), (stone(r, 6 - c), stone(6 - r, c)), "it isn't the same for both");
                if first[r][c] != 0 { assert_eq!(now[r][c], first[r][c]); }
            }
        }
        // Everywhere can be reached by growing and leaping
        let (mut reached, mut next) = (std::collections::HashSet::from([(6_i64, 0_i64)]), vec![(6_i64, 0_i64)]);
        while let Some((r, c)) = next.pop() {
            for (a, b) in (-2..=2).flat_map(|a| (-2..=2).map(move |b| (r + a, c + b))) {
                if (0..7).contains(&a) && (0..7).contains(&b) && !stone(a as usize, b as usize) && reached.insert((a, b)) { next.push((a, b)); }
            }
        }
        assert_eq!(reached.len(), now.iter().flatten().filter(|&&p| p != 3).count());
        press_spot(&mut game, "place");
    }
    assert!(seen.len() >= 5 && board(&game) == first);
    press_spot(&mut game, "place");
    press_cell(&mut game, 6, 0);
    press_cell(&mut game, 5, 0);
    for _ in 0..40 { game.frame(0.05).unwrap(); }
    assert!(game.spots().is_empty() && board(&game).iter().flatten().any(|&p| p == 3));
    // One saved before there were boards goes on
    let mut saved: serde_json::Value = serde_json::from_str(&game.save()).unwrap();
    saved["state"].as_object_mut().unwrap().remove("place");
    assert!(game.restore(&saved.to_string()).unwrap());
}

/// The computer plays to an end on every board.
#[test]
fn a_rival_plays_among_stones() {
    for place in 1..6 {
        let mut game = open("goo-spread", 0, 5).unwrap();
        for _ in 0..place { press_spot(&mut game, "place"); }
        let mut turns = 0;
        loop {
            for _ in 0..2000 { if game.is_finished() || (game.state()["turn"] == 1 && game.state()["over"] == false && game.state()["slide"] == 0.0) { break; } game.frame(0.05).unwrap(); }
            if game.is_finished() { break; }
            turns += 1;
            assert!(turns < 300, "board {place} went on and on");
            let board: Vec<Vec<i8>> = serde_json::from_value(game.state()["board"].clone()).unwrap();
            let options = fabric_engine_web::kit::boards::moves("spread", &board, 1).unwrap();
            let turn = &options[turns * 7 % options.len()];
            let from = turn.from.unwrap();
            press_cell(&mut game, from.0, from.1);
            press_cell(&mut game, turn.to.0, turn.to.1);
        }
    }
}
