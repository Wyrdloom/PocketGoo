//! Notes of a game's sounds, each at a moment of the game's own time, so music stays exactly on the beat however uneven
//! its frames are. The script hands them over a little early, and the page (`webapp/wc/game.js`) plays each on its moment.

use crate::script::{Made, num};
use rhai::{Array, Dynamic, Map};
use serde::Serialize;

/// The most notes that can wait to be handed to the page.
const MOST_NOTES: usize = 96;
/// The longest a note can last, in seconds.
const LONGEST: f32 = 6.0;

#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Note {
    pub sound: String,
    /// When it begins, in the game's own time.
    pub at: f64,
    /// Half-steps above the sound as it is, or below it.
    pub up: f32,
    /// How long it lasts and how loud it is beside the sound's own time and volume, or nothing for those.
    pub time: Option<f32>,
    pub loud: f32,
}

/// The game's time now, and the notes since the page was last told.
#[derive(Clone, Debug, Default, PartialEq, Serialize)]
pub struct Music {
    pub now: f64,
    pub notes: Vec<Note>,
}

impl Music {
    pub(crate) fn add(&mut self, now: &Dynamic, list: &Array) -> Made<()> {
        self.now = f64::from(num(now)?);
        if let Ok(exact) = now.as_float() {
            self.now = exact;
        }
        for note in list {
            let map = note.read_lock::<Map>().ok_or_else(|| "A note is #{ sound, at }")?;
            let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
            let at = map.get("at").ok_or_else(|| "A note needs `at`, the moment it's played")?;
            if self.notes.len() < MOST_NOTES {
                self.notes.push(Note {
                    sound: map.get("sound").map_or_else(String::new, Dynamic::to_string),
                    at: at.as_float().map_or_else(|_| num(at).map(f64::from), Ok)?,
                    up: one("up", 0.0)?.clamp(-60.0, 60.0),
                    time: map.get("time").map(num).transpose()?.map(|time| time.clamp(0.02, LONGEST)),
                    loud: one("loud", 1.0)?.clamp(0.0, 2.0),
                });
            }
        }
        Ok(())
    }
}
