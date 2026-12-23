//! Plays a game from a list of moves, for the pictures that show how it's played (`guide.json` beside each game).
//!
//! A move is a list, with its name first:
//! - `["cell", row, col]` taps a cell, and `["hold", row, col]` holds it.
//! - `["drag", row, col, row, col, ...]` drags from cell to cell.
//! - `["spot", "id"]` taps a button or a spot, and `["carry", "id", "other"]` drags one onto another.
//! - `["press", x, y]` taps a place, `["pull", x, y, x, y, ...]` drags over places, and `["aim", x, y, ...]` does too and
//!   doesn't let go. `["keep", x, y]` or `["keep", "id"]` puts a finger down and
//!   leaves it there, such as to steer.
//! - `["type", "word"]` presses a key for each letter, and `["key", "Enter"]` one key by its name.
//! - `["area", row, col, rows, cols]` plays nothing, and is drawn around those cells to point them out.
//! - `["wait", seconds]` lets time pass.
//! - `["set", { "name": value }]` puts parts of the game's state as they are after more moves than are worth listing.

use crate::{Player, PointerPhase};
use serde_json::{Value, json};

type Points = Vec<(f32, f32)>;

impl Player {
    /// Plays one move. A move that does nothing is a mistake, so a guide can't fall behind the game it shows.
    pub fn act(&mut self, action: &Value) -> Result<(), String> {
        let name = action[0].as_str().unwrap_or_default();
        let before = self.state();
        match name {
            "wait" => {
                let mut left = action[1].as_f64().unwrap_or(0.0) as f32;
                while left > 0.0 {
                    self.frame(left.min(0.02))?;
                    left -= 0.02;
                }
                return Ok(());
            }
            "area" => return self.points(action).map(|_| ()),
            "set" => return self.put(&action[1]),
            "key" => {
                let key = action[1].as_str().unwrap_or_default();
                self.key(key)?;
                self.key_up(key);
                return Ok(());
            }
            "type" => {
                for letter in action[1].as_str().unwrap_or_default().chars() {
                    self.key(&letter.to_string())?;
                    self.key_up(&letter.to_string());
                }
            }
            _ => {
                let points = self.points(action)?;
                let (first, last) = (points[0], points[points.len() - 1]);
                self.pointer(PointerPhase::Down, first.0, first.1)?;
                if name == "hold" {
                    self.pointer(PointerPhase::Long, first.0, first.1)?;
                }
                for pair in points.windows(2) {
                    for step in 1..=12 {
                        let part = step as f32 / 12.0;
                        self.pointer(PointerPhase::Move, pair[0].0 + (pair[1].0 - pair[0].0) * part, pair[0].1 + (pair[1].1 - pair[0].1) * part)?;
                    }
                }
                if name == "aim" || name == "keep" {
                    return Ok(());
                }
                // (Drawn before it lets go, as on a screen, for games that follow a drag while they draw)
                self.items(false)?;
                self.pointer(PointerPhase::Up, last.0, last.1)?;
            }
        }
        if self.state() == before { Err(format!("{action} does nothing")) } else { Ok(()) }
    }

    /// Where a move is made on the board, to point it out in a picture, as `{ "kind": "tap", "at": [[x, y]] }`, with the
    /// `box` of the cell or spot it's on.
    pub fn mark(&self, action: &Value) -> Result<Value, String> {
        let kind = match action[0].as_str().unwrap_or_default() {
            "cell" | "spot" | "press" => "tap",
            "hold" | "keep" => "hold",
            "drag" | "carry" | "pull" | "aim" => "drag",
            "area" => "area",
            _ => return Ok(Value::Null),
        };
        let around = match (action[0].as_str(), self.board()) {
            (Some("cell" | "hold"), Some(board)) => {
                let (x, y) = self.points(action)?[0];
                let (w, h) = (board.w / board.cols as f32, board.h / board.rows as f32);
                Some([x - w / 2.0, y - h / 2.0, w, h])
            }
            (Some("area"), Some(board)) => {
                let number = |i: usize| action[i].as_f64().unwrap_or(1.0) as f32;
                let (w, h) = (board.w / board.cols as f32, board.h / board.rows as f32);
                Some([board.x + number(2) * w, board.y + number(1) * h, number(4) * w, number(3) * h])
            }
            (Some("spot" | "keep"), _) => self.spots().iter().find(|spot| Some(spot.id.as_str()) == action[1].as_str()).map(|s| [s.x, s.y, s.w, s.h]),
            _ => None,
        };
        Ok(json!({ "kind": kind, "at": self.points(action)?, "box": around }))
    }

    fn points(&self, action: &Value) -> Result<Points, String> {
        let wrong = || format!("{action} isn't a move there is");
        let rest = action.as_array().and_then(|all| all.get(1..)).ok_or_else(wrong)?;
        let numbers: Vec<f32> = rest.iter().filter_map(|v| Some(v.as_f64()? as f32)).collect();
        let points: Points = match action[0].as_str().unwrap_or_default() {
            "cell" | "hold" | "drag" => {
                let board = self.board().ok_or("This game has no cells")?;
                numbers.chunks_exact(2).map(|at| board.middle(at[0] as usize, at[1] as usize)).collect()
            }
            "area" => {
                let board = self.board().ok_or("This game has no cells")?;
                let [row, col, rows, cols] = numbers[..] else { return Err(wrong()) };
                if row + rows > board.rows as f32 || col + cols > board.cols as f32 {
                    return Err(format!("{action} is past the board's edge"));
                }
                vec![board.middle(row as usize, col as usize)]
            }
            "press" | "pull" | "aim" => numbers.chunks_exact(2).map(|at| (at[0], at[1])).collect(),
            "keep" if !numbers.is_empty() => vec![(numbers[0], numbers.get(1).copied().unwrap_or(0.0))],
            "spot" | "carry" | "keep" => {
                let find = |id: &Value| {
                    let spot = self.spots().iter().find(|spot| Some(spot.id.as_str()) == id.as_str());
                    spot.map(|spot| spot.middle()).ok_or_else(|| format!("There's no spot {id}. There are {:?}", self.spots().iter().map(|s| &s.id).collect::<Vec<_>>()))
                };
                rest.iter().map(find).collect::<Result<_, _>>()?
            }
            _ => return Err(wrong()),
        };
        if points.is_empty() { Err(wrong()) } else { Ok(points) }
    }
}
