//! Small cells and spots that are aimed at: a finger takes the nearest, can slide to another, and presses it on letting go.

use fabric_engine_web::{Player, PointerPhase::{Cancel, Down, Long, Move, Up}};
use serde_json::{Value, json};

fn game() -> Player {
    let data = r##"{"name": "T", "background": "back", "colors": {"back": "#ffffff"}, "pieces": [{"type": "grid", "aim": true, "x": 0, "y": 0, "w": 1, "h": 1, "rows": 10, "cols": 10}], "settings": {}, "levels": [{"name": "One"}], "pictures": {}, "height": 1.5}"##;
    let script = r#"
        fn start(puzzle) { #{ did: [] } }
        fn finished() { false }
        fn draw() { }
        fn spots() { [#{ id: "a", x: 0.4, y: 1.2, w: 0.04, h: 0.04, aim: true }, #{ id: "b", x: 0.5, y: 1.2, w: 0.04, h: 0.04, aim: true }, #{ id: "plain", x: 0.8, y: 1.2, w: 0.1, h: 0.1 }] }
        fn on_tap(row, col) { this.did.push([row, col]); true }
        fn on_spot(id) { this.did.push(id); true }
        fn on_key(key) { this.did.push(aimed()); true }
    "#;
    Player::new(data, script, 0, 1, "").unwrap()
}

fn did(player: &Player) -> Value {
    player.state()["did"].clone()
}

#[test]
fn a_finger_slides_to_another_cell_and_presses_it_on_letting_go() {
    let mut player = game();
    player.pointer(Down, 0.55, 0.55).unwrap();
    assert_eq!(did(&player), json!([]), "nothing is pressed yet");
    player.key("x").unwrap();
    assert!(player.pointer(Move, 0.65, 0.55).unwrap(), "it's drawn again for another cell");
    // (Holding still, to look, isn't a press either)
    player.pointer(Long, 0.65, 0.55).unwrap();
    player.key("x").unwrap();
    player.pointer(Up, 0.65, 0.55).unwrap();
    player.key("x").unwrap();
    assert_eq!(did(&player), json!([{ "row": 5, "col": 5 }, { "row": 5, "col": 6 }, [5, 6], null]));
}

#[test]
fn the_nearest_spot_is_taken_and_far_away_is_none() {
    let mut player = game();
    for (x, y) in [(0.43, 1.23), (0.455, 1.215), (0.485, 1.215), (0.55, 1.23), (0.85, 1.25), (0.6, 1.4)] {
        player.pointer(Down, x, y).unwrap();
        player.pointer(Up, x, y).unwrap();
    }
    assert_eq!(did(&player), json!(["a", "a", "b", "b", "plain"]));
}

#[test]
fn sliding_off_or_being_cut_short_presses_nothing() {
    let mut player = game();
    player.pointer(Down, 0.55, 0.95).unwrap();
    player.pointer(Move, 0.55, 1.09).unwrap();
    player.pointer(Up, 0.55, 1.09).unwrap();
    player.pointer(Down, 0.55, 0.55).unwrap();
    player.pointer(Cancel, 0.55, 0.55).unwrap();
    player.pointer(Down, 0.42, 1.22).unwrap();
    player.pointer(Move, 0.42, 1.4).unwrap();
    player.pointer(Up, 0.42, 1.4).unwrap();
    assert_eq!(did(&player), json!([]));
    // Touches there are the game's, and never scroll the page: the grid, and all between the spots
    let grabs = player.status().unwrap().grabs;
    assert!(grabs.iter().any(|g| g[2] == 1.0) && grabs.iter().any(|g| g[0] <= 0.401 && g[0] + g[2] >= 0.539), "{grabs:?}");
}
