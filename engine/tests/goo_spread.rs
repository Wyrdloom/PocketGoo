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
