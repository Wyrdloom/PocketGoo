//! Where Is It?: it plays itself for somebody to watch.

mod common;
use serde_json::Value;
use common::{open, press_spot};
use fabric_engine_web::PointerPhase;

#[test]
fn a_demo_plays_by_itself() {
    let mut game = open("where-is-it", 0, 5).unwrap();
    // Started in the middle of a game, with a pin down
    common::press(&mut game, 0.1, 0.3);
    press_spot(&mut game, "check");
    // The demo's list has nothing of the players', so it can't show today's puzzle or their next one
    let names = |list: &str| -> std::collections::HashSet<String> { game.data().content[list].as_array().unwrap().iter().map(|one| one["name"].to_string()).collect() };
    assert!(names("places").is_disjoint(&names("demo")), "the demo's list has some of the players'");
    game.set_demo(true);
    let (mut ends, mut ended, mut frames) = (0, false, 0);
    let (mut dragged, mut clue) = (std::collections::BTreeSet::new(), false);
    while ends < 2 || ended {
        frames += 1;
        assert!(frames < 6_000, "it stopped going on: {}", game.state());
        game.frame(0.05).unwrap();
        if frames % 10 == 0 {
            game.items(false).unwrap();
            // (Nothing pressed reaches it)
            assert!(!game.pointer(PointerPhase::Down, 0.5, 0.4).unwrap());
            assert!(!game.key("Enter").unwrap());
        }
        assert!(!game.is_finished(), "a demo never ends for the page");
        let state = game.state();
        let own: Vec<&Value> = game.data().content["demo"].as_array().unwrap().iter().map(|one| &one["name"]).collect();
        for shown in state["places"].as_array().unwrap().iter().map(|one| &one["name"]) {
            assert!(own.contains(&shown), "it showed what can be in a daily round: {shown}");
        }
        if state["demo_aim"] == "drag" && state["pin"].is_object() { dragged.insert(state["pin"]["x"].to_string()); }
        clue |= state["clue"].is_object();
        let at_end = state["demo_aim"] == "end";
        if at_end && !ended {
            game.items(false).unwrap();
            ends += 1;
            // All five places found, one of them with a clue, which halves its points
            assert_eq!(state["tried"].as_array().unwrap().len(), 5);
            assert_eq!(state["points"], 4500, "it doesn't play very well");
        }
        // (It goes on from a new game, not the one that was being played)
        if ended && !at_end {
            assert_eq!((&state["round"], &state["points"]), (&0.into(), &0.into()));
        }
        ended = at_end;
    }
    assert!(clue && dragged.len() > 20, "the pin is dragged, and a clue asked for");
}
