//! Opens the site's own games.
#![allow(dead_code)]

use fabric_engine_web::{Player, PointerPhase};
use serde_json::Value;
use std::{fs, path::PathBuf};

fn folder() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../webapp/root_files/game-data")
}

/// Each game's folder name, and how many levels it has. `GAME=name` picks one.
pub fn games() -> Vec<(String, usize)> {
    let only = std::env::var("GAME").unwrap_or_default();
    let mut all: Vec<_> = fs::read_dir(folder())
        .unwrap()
        .filter_map(|entry| {
            let path = entry.unwrap().path();
            let id = path.file_name()?.to_str()?.to_string();
            let data: Value = serde_json::from_str(&fs::read_to_string(path.join("game.json")).ok()?).unwrap_or_else(|e| panic!("{id}: {e}"));
            (only.is_empty() || only == id).then(|| (id, data["levels"].as_array().map_or(1, |l| l.len().max(1))))
        })
        .collect();
    all.sort();
    all
}

/// A file of a game's, as text.
pub fn read(id: &str, name: &str) -> String {
    fs::read_to_string(folder().join(id).join(name)).unwrap_or_else(|e| panic!("{id} {name}: {e}"))
}

pub fn open(id: &str, level: usize, seed: u64) -> Result<Player, String> {
    let read = |name: &str| fs::read_to_string(folder().join(id).join(name)).map_err(|e| format!("{name}: {e}"));
    let words = fs::read_to_string(folder().join("words.txt")).unwrap_or_default();
    Player::new(&read("game.json")?, &read("script.rhai")?, level, seed, &words)
}

pub fn spot_at(player: &Player, index: usize) -> (f32, f32) {
    player.spots()[index].middle()
}

pub fn press(player: &mut Player, x: f32, y: f32) {
    player.pointer(PointerPhase::Down, x, y).unwrap();
    player.pointer(PointerPhase::Up, x, y).unwrap();
}

pub fn press_spot(player: &mut Player, id: &str) {
    let spot = player.spots().iter().find(|s| s.id == id).unwrap_or_else(|| panic!("no spot named {id}"));
    let (x, y) = spot.middle();
    press(player, x, y);
}

pub fn press_cell(player: &mut Player, row: usize, col: usize) {
    let (x, y) = player.board().unwrap().middle(row, col);
    press(player, x, y);
}

pub fn drag(player: &mut Player, cells: &[(usize, usize)]) {
    let board = player.board().unwrap();
    let (x, y) = board.middle(cells[0].0, cells[0].1);
    player.pointer(PointerPhase::Down, x, y).unwrap();
    for &(row, col) in cells {
        let (x, y) = board.middle(row, col);
        player.pointer(PointerPhase::Move, x, y).unwrap();
    }
    let (x, y) = board.middle(cells[cells.len() - 1].0, cells[cells.len() - 1].1);
    player.pointer(PointerPhase::Up, x, y).unwrap();
}

pub fn cell(value: &Value) -> (usize, usize) {
    let at = |v: &Value| v.as_u64().unwrap() as usize;
    if value.is_array() { (at(&value[0]), at(&value[1])) } else { (at(&value["row"]), at(&value["col"])) }
}
