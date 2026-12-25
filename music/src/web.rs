//! The band for a web page's worker (webapp/src-js/music-worker.js).

use crate::Band;
use wasm_bindgen::prelude::*;

#[wasm_bindgen]
pub struct Music {
    band: Band,
    /// The samples of new notes, until the page has them.
    fresh: Vec<(u32, Vec<f32>)>,
}

#[wasm_bindgen]
impl Music {
    /// Plays a song from its JSON.
    #[wasm_bindgen(constructor)]
    pub fn new(song: &str) -> Result<Music, JsValue> {
        Ok(Music { band: Band::read(song)?, fresh: Vec::new() })
    }

    /// What the moment is like, such as `intensity` from 0 to 1.
    pub fn set(&mut self, name: &str, value: f32) {
        self.band.set(name, value);
    }

    /// The notes from where it was up to `until` (seconds since the song began), three numbers for each: which samples it's
    /// played from, when it starts, and how loud it is.
    pub fn play(&mut self, until: f64) -> Vec<f64> {
        self.band.play(until).iter().flat_map(|cue| [f64::from(cue.sample), cue.at, f64::from(cue.gain)]).collect()
    }

    /// Makes the notes up to `until` ahead of their turn, as the moment is now.
    pub fn ready(&mut self, until: f64) {
        self.band.ready(until);
    }

    /// The numbers of notes made since the last time. `samples` gives each one's sound, once.
    pub fn fresh(&mut self) -> Vec<u32> {
        self.fresh.extend(self.band.fresh());
        self.fresh.iter().map(|(number, _)| *number).collect()
    }

    pub fn samples(&mut self, number: u32) -> Vec<f32> {
        self.fresh.iter().position(|(made, _)| *made == number).map(|at| self.fresh.swap_remove(at).1).unwrap_or_default()
    }

    /// The numbers of notes that won't be played again.
    pub fn dropped(&mut self) -> Vec<u32> {
        self.band.dropped()
    }

    /// The song's echo: seconds after, how much goes round again, and how much is heard.
    pub fn echo(&self) -> Vec<f32> {
        let room = self.band.room();
        vec![room.echo, room.feedback, room.mix]
    }
}
