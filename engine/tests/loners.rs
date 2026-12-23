//! Loners, the site's own game files, played through the engine as a person would.

use fabric_engine_web::{Player, PointerPhase, kit};
use serde_json::Value;

const DATA: &str = include_str!("../../webapp/root_files/game-data/loners/game.json");
const SCRIPT: &str = include_str!("../../webapp/root_files/game-data/loners/script.rhai");

fn game(seed: u64) -> (Player, Vec<usize>) {
    let puzzle = kit::make("areas", 7, seed).unwrap();
    let value: Value = serde_json::from_str(&puzzle).unwrap();
    let solution = value["solution"].as_array().unwrap().iter().map(|v| v.as_u64().unwrap() as usize).collect();
    (Player::new(DATA, SCRIPT, &puzzle).unwrap(), solution)
}

fn middle(cell: usize) -> f32 {
    (cell as f32 + 0.5) / 7.0
}

fn tap(player: &mut Player, row: usize, col: usize) {
    player.pointer(PointerPhase::Down, middle(col), middle(row)).unwrap();
    assert!(player.pointer(PointerPhase::Up, middle(col), middle(row)).unwrap());
}

#[test]
fn placing_every_loner_by_touch_finishes_the_game() {
    let (mut player, solution) = game(1);
    for (row, &col) in solution.iter().enumerate() {
        assert!(!player.is_finished());
        tap(&mut player, row, col);
        tap(&mut player, row, col);
    }
    assert!(player.is_finished());
}

#[test]
fn the_keyboard_alone_finishes_the_game() {
    let (mut player, solution) = game(2);
    let mut at = 0;
    for &col in &solution {
        while at != col {
            let key = if at < col { "ArrowRight" } else { "ArrowLeft" };
            player.key(key).unwrap();
            at = if at < col { at + 1 } else { at - 1 };
        }
        player.key("Enter").unwrap();
        player.key(" ").unwrap();
        player.key("ArrowDown").unwrap();
    }
    assert!(player.is_finished());
    assert_eq!(player.key("q").unwrap(), None);
}

#[test]
fn a_loner_that_breaks_a_rule_is_said_and_does_not_finish() {
    let (mut player, _) = game(3);
    for col in [0, 0, 1, 1] {
        tap(&mut player, 0, col);
    }
    assert!(player.describe().unwrap().contains("loner, too close"));
    assert!(!player.is_finished());
}

#[test]
fn a_drag_crosses_out_every_cell_it_passes_and_is_one_undo() {
    let (mut player, _) = game(4);
    player.pointer(PointerPhase::Down, middle(0), middle(0)).unwrap();
    // One quick move across the row, as a fast swipe gives.
    assert!(player.pointer(PointerPhase::Move, middle(6), middle(0)).unwrap());
    player.pointer(PointerPhase::Up, middle(6), middle(0)).unwrap();
    for _ in 0..7 {
        assert!(player.describe().unwrap().ends_with("crossed out"));
        player.key("ArrowLeft").unwrap();
    }
    assert!(player.undo());
    assert!(player.describe().unwrap().ends_with("empty"));
    assert!(!player.can_undo());
}

#[test]
fn a_drag_that_starts_on_a_cross_clears_crosses() {
    let (mut player, _) = game(5);
    tap(&mut player, 0, 0);
    tap(&mut player, 0, 1);
    player.pointer(PointerPhase::Down, middle(0), middle(0)).unwrap();
    player.pointer(PointerPhase::Move, middle(1), middle(0)).unwrap();
    player.pointer(PointerPhase::Up, middle(1), middle(0)).unwrap();
    assert!(player.describe().unwrap().ends_with("empty"));
}

#[test]
fn a_drag_after_erasing_that_starts_on_a_loner_crosses_out() {
    let (mut player, _) = game(5);
    let drag = |player: &mut Player, row: usize| {
        player.pointer(PointerPhase::Down, middle(0), middle(row)).unwrap();
        player.pointer(PointerPhase::Move, middle(1), middle(row)).unwrap();
        player.pointer(PointerPhase::Up, middle(1), middle(row)).unwrap();
    };
    tap(&mut player, 0, 0);
    drag(&mut player, 0);
    tap(&mut player, 2, 0);
    tap(&mut player, 2, 0);
    drag(&mut player, 2);
    assert!(player.describe().unwrap().ends_with("crossed out"));
}

#[test]
fn reset_clears_the_board() {
    let (mut player, _) = game(6);
    let empty = player.shapes(false).unwrap();
    tap(&mut player, 3, 3);
    assert_ne!(player.shapes(false).unwrap(), empty);
    player.reset();
    assert_eq!(player.shapes(false).unwrap(), empty);
}
