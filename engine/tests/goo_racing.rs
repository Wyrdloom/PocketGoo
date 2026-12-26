//! Goo Racing: its demo. The game's rules are tested in rules.rs.

mod common;
use common::*;

#[test]
fn a_demo_plays_by_itself() {
    // (Pressed in the middle of a race)
    let mut game = open("goo-racing", 0, 5).unwrap();
    for _ in 0..200 { game.frame(0.05).unwrap(); }
    game.set_demo(true);
    game.frame(0.05).unwrap();
    assert!(game.state()["wait"].as_f64().unwrap() > 3.0, "no race of its own began");
    let (mut frames, mut places, mut boosted, mut stars, mut tracks) = (0, vec![], 0, 0, vec![game.state()["bends"].clone()]);
    while game.state()["demo_race"].as_i64().unwrap() < 2 {
        let was = game.state();
        game.frame(0.05).unwrap();
        frames += 1;
        if frames % 10 == 0 { calls_nobody_you(&mut game); game.scene(); }
        assert!(frames < 8_000 && !game.is_finished(), "the demo is stuck: {}", game.state());
        let state = game.state();
        if was["over"] == 0.0 && state["over"] != 0.0 { places.push(state["place"].as_i64().unwrap()); }
        if state["demo_race"] != was["demo_race"] { tracks.push(state["bends"].clone()); }
        boosted += u32::from(was["boost"] == 0.0 && state["boost"] != 0.0);
        stars += state["got"].as_array().unwrap().len().saturating_sub(was["got"].as_array().unwrap().len());
        // (Nothing pressed reaches it)
        assert!(!game.key("ArrowLeft").unwrap());
    }
    println!("places {places:?}, {boosted} boosts, {stars} things picked up, {} seconds", frames / 20);
    // (It drives as an ordinary player does, so it wins some races and not others)
    assert!(places.len() == 2 && places.iter().all(|place| *place <= 6) && boosted > 3 && stars > 6);
    assert!(tracks[1] != tracks[2]);
}
