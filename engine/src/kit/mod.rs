//! Puzzle makers every game can use, since making a puzzle with one solution takes more work than a script is allowed.

mod areas;

pub use areas::{Areas, solutions};

/// A puzzle as JSON, by its maker's name. The same maker, size, and seed always give the same puzzle.
pub fn make(maker: &str, size: usize, seed: u64) -> Result<String, String> {
    match maker {
        "areas" => serde_json::to_string(&Areas::make(size, seed)?).map_err(|e| e.to_string()),
        _ => Err(format!("There is no puzzle maker named {maker}")),
    }
}
