//! Two sides with faces (`src/shared/rivals.rhai`): who plays a level, what a rival says, and for how long.

use fabric_engine_web::Player;
use serde_json::json;

const SCRIPT: &str = r##"
fn start(puzzle) { #{ turn: 1, over: false, won: 0, quip: "", quip_left: 0.0, does: [] } }
fn on_key(key) {
    if key == "t" { this.turn = 3 - this.turn; } else { this.rival_says(key); }
    this.does = [this.rivals_turn(), side_look(2).who, side_does(1, "win!", "wins!"), side_does(2, "win!", "wins!")];
    true
}
fn on_frame(seconds) { this.rival_frame(seconds) }
fn finished() { false }
fn draw() { this.draw_rivals(0.02, "Whose turn is it?", [12, "3 left"]); }
"##;

fn open(level: usize) -> Player {
    let data = json!({ "name": "Sides", "background": "#ffffff", "height": 1, "levels": [{ "name": "Easy", "rival": 0 }, { "name": "Two" }], "content": { "rivals": [
        { "who": "Moss", "color": "#33aa33", "eyes": "slits", "hat": "leaf", "hat_color": "#118811", "lines": { "good": ["Ha!"] } }
    ] } });
    Player::new(&data.to_string(), SCRIPT, level, 3, "").unwrap()
}

#[test]
fn a_rival_takes_side_two_and_two_people_take_both() {
    for (level, rival, does) in [(0, true, ["Moss", "You win!", "Moss wins!"]), (1, false, ["Red", "Blue wins!", "Red wins!"])] {
        let mut game = open(level);
        game.key("t").unwrap();
        assert_eq!(game.state()["does"], json!([rival, does[0], does[1], does[2]]));
        assert!(!game.items(true).unwrap().is_empty());
        game.key("t").unwrap();
        assert_eq!(game.state()["does"][0], false);
    }
}

#[test]
fn a_rival_speaks_for_a_moment_and_only_when_it_has_words_for_it() {
    let mut game = open(0);
    game.key("nothing like it").unwrap();
    assert_eq!(game.state()["quip"], "");
    game.key("good").unwrap();
    assert_eq!(game.state()["quip"], "Ha!");
    let mut seconds = 0.0;
    while !game.state()["quip"].as_str().unwrap().is_empty() {
        game.items(true).unwrap();
        game.frame(0.05).unwrap();
        seconds += 0.05;
        assert!(seconds < 5.0, "it never stops");
    }
    assert!(seconds > 1.0, "{seconds} is too short to read");
    // Two people have nobody to talk
    let mut friends = open(1);
    friends.key("good").unwrap();
    assert_eq!(friends.state()["quip"], "");
}
