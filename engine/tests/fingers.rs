//! What a finger presses when it isn't right on it.

mod common;
use common::open;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::json;

const SMALL: &str = r##"{ "name": "Small", "height": 1.0, "background": "#ffffff", "undo": false, "pieces": [{ "type": "grid", "aim": true, "x": 0.1, "y": 0.5, "w": 0.4, "h": 0.4, "rows": 10, "cols": 10 }] }"##;
const TAPS: &str = r#"
fn start(puzzle) { #{ did: [] } }
fn spots() { [#{ id: "small", x: 0.3, y: 0.2, w: 0.04, h: 0.04, label: "Small" }, #{ id: "other", x: 0.36, y: 0.2, w: 0.04, h: 0.04, label: "Other" }, #{ id: "large", x: 0.7, y: 0.1, w: 0.2, h: 0.2, label: "Large" }] }
fn on_spot(id) { this.did.push(id); true }
fn on_tap(row, col) { this.did.push("tap " + row + " " + col); true }
fn on_long(row, col) { this.did.push("long " + row + " " + col); true }
fn finished() { false }
fn draw() { }
"#;

fn press(game: &mut Player, path: &[(f32, f32)]) {
    game.pointer(PointerPhase::Down, path[0].0, path[0].1).unwrap();
    for at in path { game.pointer(PointerPhase::Move, at.0, at.1).unwrap(); }
    let last = path[path.len() - 1];
    game.pointer(PointerPhase::Up, last.0, last.1).unwrap();
}

#[test]
fn a_press_beside_a_small_spot_counts_for_the_nearest() {
    let mut game = Player::new(SMALL, TAPS, 0, 1, "").unwrap();
    for at in [(0.32, 0.22), (0.28, 0.22), (0.345, 0.22), (0.357, 0.22), (0.32, 0.262), (0.68, 0.2), (0.32, 0.32)] { press(&mut game, &[at]); }
    // (Large ones have room enough, and nothing is reached from far off)
    assert_eq!(game.state()["did"], json!(["small", "small", "small", "other", "small"]));
    // One that's left again isn't pressed
    press(&mut game, &[(0.28, 0.22), (0.1, 0.1)]);
    assert_eq!(game.state()["did"].as_array().unwrap().len(), 5);
}

/// Where presses count anywhere, a small spot gets only those that nothing else was done with.
#[test]
fn a_press_that_does_nothing_goes_to_the_small_spot_beside_it() {
    let presses = TAPS.to_string() + "fn on_press(x, y) { if y < 0.2 { this.did.push(\"press\"); return true; } false }";
    let mut game = Player::new(SMALL, &presses, 0, 1, "").unwrap();
    for at in [(0.31, 0.19), (0.31, 0.25), (0.31, 0.22), (0.1, 0.4)] { press(&mut game, &[at]); }
    assert_eq!(game.state()["did"], json!(["press", "small", "small"]));
}

#[test]
fn a_cell_thats_aimed_at_can_be_slid_to_and_held() {
    let mut game = Player::new(SMALL, TAPS, 0, 1, "").unwrap();
    press(&mut game, &[(0.12, 0.52), (0.16, 0.52)]);
    game.pointer(PointerPhase::Down, 0.2, 0.62).unwrap();
    game.pointer(PointerPhase::Long, 0.2, 0.62).unwrap();
    game.pointer(PointerPhase::Up, 0.2, 0.62).unwrap();
    assert_eq!(game.state()["did"], json!(["tap 0 1", "long 3 2"]));
}

#[test]
fn a_finger_can_slide_to_another_goo_in_goo_mines() {
    let mut game = open("goo-mines", 2, 4).unwrap();
    let state = game.state();
    let asleep = |row: usize, col: usize| state["seen"][row][col] == 0;
    let (row, col) = (0..200).map(|i| (i / 13, i % 13)).find(|&(r, c)| asleep(r, c) && asleep(r, c + 1) && state["goo"][r][c + 1] == false).unwrap();
    let board = game.board().unwrap();
    press(&mut game, &[board.middle(row, col), board.middle(row, col + 1)]);
    let now = game.state();
    assert_eq!((now["seen"][row][col + 1].clone(), now["stepped"].clone()), (json!(1), json!(null)));
}

/// What's dragged says what it would be dropped on, before it's let go.
#[test]
fn a_drag_knows_what_its_over() {
    let script = r#"
fn start(puzzle) { #{ over: "none", went: "" } }
fn spots() { [#{ id: "one", x: 0.1, y: 0.1, w: 0.1, h: 0.1, drag: true, label: "One" }, #{ id: "two", x: 0.3, y: 0.1, w: 0.1, h: 0.1, label: "Two" }, #{ id: "near", x: 0.6, y: 0.1, w: 0.1, h: 0.1, aim: true, label: "Near" }] }
fn on_drop(id, over) { this.went = over; true }
fn on_frame(seconds) { let held = drag(); this.over = if held == () { "none" } else { held.over }; true }
fn finished() { false }
fn draw() { }
"#;
    let mut game = Player::new(SMALL, script, 0, 1, "").unwrap();
    game.pointer(PointerPhase::Down, 0.15, 0.15).unwrap();
    // (On nothing, on one of them, and beside another, which it covers a part of)
    for (x, over) in [(0.24, ""), (0.35, "two"), (0.45, "two"), (0.57, "near")] {
        game.pointer(PointerPhase::Move, x, 0.15).unwrap();
        game.frame(0.02).unwrap();
        assert_eq!(game.state()["over"], over, "{x}");
    }
    game.pointer(PointerPhase::Up, 0.57, 0.15).unwrap();
    game.frame(0.02).unwrap();
    assert_eq!((&game.state()["went"], &game.state()["over"]), (&json!("near"), &json!("none")));
}

/// A press that's on something to aim at is never taken by a small spot beside it.
#[test]
fn a_small_spot_leaves_presses_on_what_is_aimed_at() {
    let script = TAPS.replace(r#"id: "other", x: 0.36"#, r#"id: "other", aim: true, x: 0.34"#);
    let mut game = Player::new(SMALL, &script, 0, 1, "").unwrap();
    for x in [0.345, 0.32] { press(&mut game, &[(x, 0.22)]); }
    assert_eq!(game.state()["did"], json!(["other", "small"]));
}
