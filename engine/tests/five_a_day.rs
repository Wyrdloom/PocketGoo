//! Five a Day: it plays itself for somebody to watch.

mod common;
use serde_json::Value;
use common::{open, press_spot};
use fabric_engine_web::PointerPhase;

#[test]
fn a_demo_plays_by_itself() {
    let mut game = open("five-a-day", 0, 5).unwrap();
    // Started in the middle of a game, with a wrong answer in
    let wrong = game.state()["asked"][0]["answers"].as_array().unwrap().iter().find(|a| **a != game.state()["asked"][0]["right"]).unwrap().as_str().unwrap().to_string();
    press_spot(&mut game, &wrong);
    // The demo's list has nothing of the players', so it can't show today's puzzle or their next one
    let names = |list: &str| -> std::collections::HashSet<String> { game.data().content[list].as_array().unwrap().iter().map(|one| one["name"].to_string()).collect() };
    assert!(names("questions").is_disjoint(&names("demo")), "the demo's list has some of the players'");
    game.set_demo(true);
    let (mut ends, mut ended, mut frames) = (0, false, 0);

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
        for shown in state["asked"].as_array().unwrap().iter().map(|one| &one["question"]) {
            assert!(own.contains(&shown), "it showed what can be in a daily round: {shown}");
        }

        let at_end = state["demo_aim"] == "end";
        if at_end && !ended {
            game.items(false).unwrap();
            ends += 1;
            assert_eq!((&state["round"], &state["right"]), (&4.into(), &5.into()), "it doesn't play very well");
        }
        // (It goes on from a new game, not the one that was being played)
        if ended && !at_end {
            assert_eq!(state["round"], 0);
        }
        ended = at_end;
    }

}
