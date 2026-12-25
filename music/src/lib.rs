//! Fabric Engine's music: songs written as text and played by synthesis, changing with the game's moment. Nothing here
//! makes a sound: [`Band`] says which notes start when, with the samples of those not heard yet, and the page plays them.
//!
//! - A **song** (JSON) is its **sections** played in order (then again from its `loop_from` section), each so many bars
//!   long; its **instruments**, each a sound recipe ([`crate::synth`]) played at a note's pitch (its `freq` input, Hz)
//!   for a note's length (`length`, seconds); its **patterns**: notes as text (see [`parse_pattern`]); and its
//!   **tracks**: an instrument and, for each section, the pattern it plays there (repeated to fill the section).
//! - **Dynamic:** a track's gain, a section's gain, and the song's tempo are numbers that are fixed, or follow the game's
//!   **context** (such as `intensity`). Changes ease in and out over [`FADE`] seconds.
//! - A **texture** gives whichever song is playing a place's feel (see [`Texture`]).

pub mod synth;
#[cfg(target_arch = "wasm32")]
mod web;

use synth::{Context, Num, Recipe};
use serde::{Deserialize, Serialize};
use std::collections::{BTreeMap, HashMap, HashSet};

/// Seconds a change in the context takes to come through (eased in and out).
pub const FADE: f32 = 2.0;
/// Different takes of a note, so one played over and over doesn't sound like a machine.
const TAKES: usize = 2;
/// The most samples of notes the page is asked to keep (about 16 MB).
const KEPT: usize = 4_000_000;
/// While a tempo that follows the moment moves, notes are made as long as they'd be at the nearest of these (beats a minute).
const TEMPOS: f64 = 4.0;

/// An instrument: a sound recipe played at each note's pitch, length and loudness; its gain, and
/// semitones it's moved up (down when negative) from the notes written.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Instrument {
    pub sound: String,
    pub gain: f32,
    pub transpose: i32,
}

impl Default for Instrument {
    fn default() -> Self {
        Instrument { sound: String::new(), gain: 1.0, transpose: 0 }
    }
}

/// A part of the song, so many bars long, at its gain (fixed or following the context).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Section {
    pub name: String,
    pub bars: u32,
    pub gain: Num,
}

impl Default for Section {
    fn default() -> Self {
        Section { name: "Section".into(), bars: 4, gain: Num::Fixed(1.0) }
    }
}

/// A track: an instrument, its gain (fixed or following the context), and the pattern it plays
/// in each section (by name; empty: silent there; past the end of the list: silent).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Track {
    pub name: String,
    pub instrument: String,
    pub gain: Num,
    pub parts: Vec<String>,
}

impl Default for Track {
    fn default() -> Self {
        Track { name: "Track".into(), instrument: String::new(), gain: Num::Fixed(1.0), parts: Vec::new() }
    }
}

/// A song (see the module docs).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Song {
    /// Beats a minute (fixed or following the context), and beats a bar.
    pub tempo: Num,
    pub beats_per_bar: u32,
    pub gain: f32,
    pub instruments: BTreeMap<String, Instrument>,
    pub patterns: BTreeMap<String, String>,
    pub tracks: Vec<Track>,
    pub sections: Vec<Section>,
    /// The section it goes back to after the last.
    pub loop_from: usize,
    /// The echo it's heard with, where no texture gives another.
    pub echo: Echo,
}

impl Default for Song {
    fn default() -> Self {
        Song { tempo: Num::Fixed(96.0), beats_per_bar: 4, gain: 0.8, instruments: BTreeMap::new(), patterns: BTreeMap::new(), tracks: Vec::new(), sections: vec![Section::default()], loop_from: 0, echo: Echo::default() }
    }
}

impl Song {
    pub fn parse(text: &str) -> Result<Song, String> {
        serde_json::from_str(text).map_err(|e| e.to_string())
    }
}

/// A note (or chord, or rest) of a pattern: when it starts and how long it lasts (beats), its
/// pitches (MIDI note numbers; empty: a rest; an unpitched hit is middle C), its loudness.
#[derive(Clone, Debug, PartialEq)]
pub struct Note {
    pub at: f64,
    pub beats: f64,
    pub pitches: Vec<i32>,
    pub velocity: f32,
}

/// A pattern's notes from its text, and its length (beats). Tokens, one after another:
/// `PITCHES:BEATS@VELOCITY`, with `:BEATS` (a number or a fraction, `3/2`; else 1) and
/// `@VELOCITY` (0..1; else 0.8) optional. PITCHES is a note (`C4`, `F#5`, `Bb3`; octave 4 holds
/// middle C), notes joined by `+` (a chord), `x` (a hit with no pitch: drums) or `r` (a rest).
/// Bar lines `|` are skipped. Unreadable tokens are an error naming them.
pub fn parse_pattern(text: &str) -> Result<(Vec<Note>, f64), String> {
    let mut notes = Vec::new();
    let mut at = 0.0f64;
    for token in text.split_whitespace().filter(|t| *t != "|") {
        let (rest, velocity) = match token.split_once('@') {
            Some((r, v)) => (r, v.parse::<f32>().map_err(|_| format!("loudness in {token}"))?.clamp(0.0, 1.0)),
            None => (token, 0.8),
        };
        let (pitches, beats) = match rest.split_once(':') {
            Some((p, b)) => (p, parse_beats(b).ok_or_else(|| format!("length in {token}"))?),
            None => (rest, 1.0),
        };
        let pitches: Vec<i32> = match pitches {
            "r" | "R" => Vec::new(),
            "x" | "X" => vec![60],
            p => p.split('+').map(|n| note_number(n).ok_or_else(|| format!("note {n} in {token}"))).collect::<Result<_, _>>()?,
        };
        notes.push(Note { at, beats, pitches, velocity });
        at += beats;
    }
    Ok((notes.into_iter().filter(|n| !n.pitches.is_empty()).collect(), at))
}

fn parse_beats(s: &str) -> Option<f64> {
    let v = match s.split_once('/') {
        Some((a, b)) => a.parse::<f64>().ok()? / b.parse::<f64>().ok().filter(|b| *b != 0.0)?,
        None => s.parse::<f64>().ok()?,
    };
    (v > 0.0).then_some(v)
}

/// A note's MIDI number: `C4` 60, `A4` 69, `Bb3` 58, `F#5` 78.
pub fn note_number(name: &str) -> Option<i32> {
    let mut chars = name.chars();
    let base = match chars.next()?.to_ascii_uppercase() {
        'C' => 0,
        'D' => 2,
        'E' => 4,
        'F' => 5,
        'G' => 7,
        'A' => 9,
        'B' => 11,
        _ => return None,
    };
    let rest: String = chars.collect();
    let (shift, octave) = if let Some(o) = rest.strip_prefix('#') {
        (1, o)
    } else if let Some(o) = rest.strip_prefix('b') {
        (-1, o)
    } else {
        (0, rest.as_str())
    };
    let octave: i32 = octave.parse().ok()?;
    Some(12 * (octave + 1) + base + shift)
}

/// A MIDI note's frequency (Hz; A4 = 440).
pub fn frequency(note: i32) -> f32 {
    440.0 * 2f32.powf((note - 69) as f32 / 12.0)
}

/// Eased 0..1 (smootherstep).
fn eased(s: f32) -> f32 {
    let s = s.clamp(0.0, 1.0);
    s * s * s * (s * (s * 6.0 - 15.0) + 10.0)
}

/// A move smaller than this fraction of the value (or 1 when it's smaller) is followed directly
/// rather than eased (see `Eased::step`).
const FOLLOW: f32 = 0.02;

/// A value easing from one target to the next over `FADE` seconds (never jumping).
#[derive(Clone, Copy, Debug)]
struct Eased {
    from: f32,
    to: f32,
    /// Seconds into the change.
    t: f32,
}

impl Eased {
    fn new(v: f32) -> Eased {
        Eased { from: v, to: v, t: FADE }
    }
    fn value(&self) -> f32 {
        self.from + (self.to - self.from) * eased(self.t / FADE)
    }
    /// Towards `target`, `dt` seconds on.
    fn step(&mut self, target: f32, dt: f32) {
        let moved = (target - self.to).abs();
        if moved > 1e-4 {
            if moved <= FOLLOW * self.to.abs().max(1.0) {
                // A small move (a context that changes smoothly, tick by tick) is followed as it
                // happens: restarting the ease each tick would lag it for good
                self.from = target;
                self.to = target;
                self.t = FADE;
            } else {
                // A real change eases in from where the value is now
                self.from = self.value();
                self.to = target;
                self.t = 0.0;
            }
        }
        self.t = (self.t + dt).min(FADE);
    }
}

// --- Textures ------------------------------------------------------------------------------

/// A texture's file type (in the Music folder, beside the songs).
pub const TEXTURE_EXTENSION: &str = "fabric-texture";

/// An instrument's notes doubled by another (a texture's): the instruments doubled (by their
/// names in the song; "*" every one), the instrument doubling them, semitones it's moved, its
/// gain.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Double {
    pub of: Vec<String>,
    pub instrument: String,
    pub transpose: i32,
    pub gain: f32,
}

impl Default for Double {
    fn default() -> Self {
        Double { of: vec!["*".into()], instrument: String::new(), transpose: 12, gain: 0.5 }
    }
}

/// A texture's own track: an instrument playing a pattern over and over through the whole song
/// (whatever its sections), at its gain (fixed or following the moment).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct TextureTrack {
    pub name: String,
    pub instrument: String,
    pub pattern: String,
    pub gain: Num,
}

impl Default for TextureTrack {
    fn default() -> Self {
        TextureTrack { name: "Track".into(), instrument: String::new(), pattern: String::new(), gain: Num::Fixed(1.0) }
    }
}

/// An echo: how long after (beats), how much comes back each time (0..1), how much of it is heard.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Echo {
    pub beats: f32,
    pub feedback: f32,
    pub mix: f32,
}

impl Default for Echo {
    fn default() -> Self {
        Echo { beats: 0.75, feedback: 0.0, mix: 0.0 }
    }
}

/// A texture: what it does to whichever song is playing, giving it a place's feel (a cave's
/// crystal, a town's bustle). Its instruments (sound recipes, as a song's); instruments of the
/// song it **swaps** for its own (by name) or **mutes**; instruments it **doubles** with its own;
/// its own **tracks** (patterns looping through the song); the song **transposed** (semitones)
/// and its **tempo** scaled; an **echo**; the whole heard through a **low pass** and a **high
/// pass** (Hz). It comes in and goes out eased over `FADE` seconds.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Texture {
    pub instruments: BTreeMap<String, Instrument>,
    pub swaps: BTreeMap<String, String>,
    pub mutes: Vec<String>,
    pub doubles: Vec<Double>,
    pub patterns: BTreeMap<String, String>,
    pub tracks: Vec<TextureTrack>,
    pub transpose: i32,
    pub tempo: f32,
    pub echo: Echo,
    pub low_pass: f32,
    pub high_pass: f32,
    pub gain: f32,
}

impl Default for Texture {
    fn default() -> Self {
        Texture { instruments: BTreeMap::new(), swaps: BTreeMap::new(), mutes: Vec::new(), doubles: Vec::new(), patterns: BTreeMap::new(), tracks: Vec::new(), transpose: 0, tempo: 1.0, echo: Echo::default(), low_pass: 20_000.0, high_pass: 20.0, gain: 1.0 }
    }
}

impl Texture {
    pub fn parse(text: &str) -> Result<Texture, String> {
        serde_json::from_str(text).map_err(|e| e.to_string())
    }
}

/// A song with its notes read.
struct Prepared {
    song: Song,
    /// By track, then section.
    parts: Vec<Vec<Option<Pattern>>>,
}

struct PreparedTexture {
    texture: Texture,
    tracks: Vec<Option<Pattern>>,
}

type Pattern = (Vec<Note>, f64);
/// Every instrument's recipe, by name.
pub type Recipes = HashMap<String, Recipe>;

/// The instruments that come with this crate.
pub fn instruments() -> Recipes { serde_json::from_str(include_str!("instruments.json")).expect("instruments.json") }

fn read_patterns(patterns: &BTreeMap<String, String>) -> Result<HashMap<String, Pattern>, String> {
    patterns.iter().map(|(name, text)| {
        let read = parse_pattern(text).map_err(|e| format!("Pattern {name}: {e}"))?;
        if read.1 > 0.0 { Ok((name.clone(), read)) } else { Err(format!("Pattern {name} is empty")) }
    }).collect()
}

fn check_instruments(all: &BTreeMap<String, Instrument>, recipes: &Recipes) -> Result<(), String> {
    all.iter().find(|(_, ins)| !recipes.contains_key(&ins.sound)).map_or(Ok(()), |(name, ins)| Err(format!("Instrument {name}: no sound named {}", ins.sound)))
}

fn prepare(song: Song, recipes: &Recipes) -> Result<Prepared, String> {
    check_instruments(&song.instruments, recipes)?;
    if song.sections.is_empty() { return Err("It has no sections".into()); }
    let patterns = read_patterns(&song.patterns)?;
    let mut parts = Vec::new();
    for track in &song.tracks {
        if !song.instruments.contains_key(&track.instrument) { return Err(format!("Track {}: no instrument named {}", track.name, track.instrument)); }
        parts.push((0..song.sections.len()).map(|k| match track.parts.get(k).filter(|p| !p.is_empty()) {
            None => Ok(None),
            Some(p) => patterns.get(p).cloned().map(Some).ok_or_else(|| format!("Track {}: no pattern named {p}", track.name)),
        }).collect::<Result<_, _>>()?);
    }
    Ok(Prepared { song, parts })
}

fn prepare_texture(texture: Texture, recipes: &Recipes) -> Result<PreparedTexture, String> {
    check_instruments(&texture.instruments, recipes)?;
    let patterns = read_patterns(&texture.patterns)?;
    let tracks = texture.tracks.iter().map(|t| patterns.get(&t.pattern).cloned()).collect();
    Ok(PreparedTexture { texture, tracks })
}

/// What a texture does to a note of instrument `name` at `amount` (0..1: how far it's come in): the note's own gain, then
/// any others to play with it (sound, semitones up from the note, gain).
fn textured<'a>(t: Option<&'a PreparedTexture>, amount: f32, name: &str) -> (f32, Vec<(&'a str, i32, f32)>) {
    let Some(t) = t.filter(|_| amount > 0.0).map(|t| &t.texture) else { return (1.0, Vec::new()) };
    let mut own = if t.mutes.iter().any(|m| m == name) { 1.0 - amount } else { 1.0 };
    let mut more = Vec::new();
    if let Some(ins) = t.swaps.get(name).and_then(|swap| t.instruments.get(swap)) {
        own = 1.0 - amount;
        more.push((ins.sound.as_str(), ins.transpose, amount * ins.gain));
    }
    for d in &t.doubles {
        if let Some(ins) = t.instruments.get(&d.instrument).filter(|_| d.of.iter().any(|o| o == "*" || o == name)) {
            more.push((ins.sound.as_str(), d.transpose + ins.transpose, amount * d.gain * ins.gain));
        }
    }
    (own, more)
}

/// A note to play: the samples it's played from (by number), when it starts (seconds since the song began), and how loud.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Cue {
    pub sample: u32,
    pub at: f64,
    pub gain: f32,
}

/// What the whole song goes through: an echo (seconds after, how much goes round again, how much is heard), and the
/// highest and lowest it lets through (Hz).
#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
pub struct Room {
    pub echo: f32,
    pub feedback: f32,
    pub mix: f32,
    pub low_pass: f32,
    pub high_pass: f32,
}

impl Default for Room {
    fn default() -> Self {
        Room { echo: 0.3, feedback: 0.0, mix: 0.0, low_pass: 20_000.0, high_pass: 20.0 }
    }
}

/// Notes made so far, by number. The page has their samples, and is told which it can let go of.
#[derive(Default)]
struct Shelf {
    /// The sounds that last as long as their note (others ring as they do), and those that come out a little different each time.
    held_out: HashSet<String>,
    varied: HashSet<String>,
    takes: HashMap<(String, i32, u32, usize), u32>,
    /// By number: what it is, how many samples, and the turn it was last played in.
    made: BTreeMap<u32, ((String, i32, u32, usize), usize, u64)>,
    held: usize,
    next: u32,
    turn: u64,
    fresh: Vec<(u32, Vec<f32>)>,
    dropped: Vec<u32>,
}

impl Shelf {
    fn new(recipes: &Recipes) -> Shelf {
        let named = |which: fn(&Recipe) -> bool| recipes.iter().filter(|(_, r)| which(r)).map(|(name, _)| name.clone()).collect();
        Shelf {
            held_out: named(|r| matches!(&r.length, Num::Input { input, .. } if input == "length")),
            varied: named(|r| serde_json::to_string(r).is_ok_and(|text| ["\"noise\"", "\"bursts\"", "\"min\"", "\"jitter\""].iter().any(|by_chance| text.contains(by_chance)))),
            ..Shelf::default()
        }
    }

    /// A note of `sound` at MIDI pitch `pitch`, `secs` long, played `beat` beats into the song: one made before, or a new one.
    fn note(&mut self, recipes: &Recipes, sound: &str, pitch: i32, secs: f32, beat: f64) -> Option<u32> {
        // (To a fiftieth of a second, so a tempo that eases doesn't make every note anew)
        let hundredths = if self.held_out.contains(sound) { ((secs * 50.0).round() as u32).max(1) * 2 } else { 0 };
        // (Which take goes by the beat alone, so the same one is asked for when it's made ahead)
        let take = if self.varied.contains(sound) { (((beat * 12.0).round() as u64).wrapping_mul(0x9E37_79B9_7F4A_7C15) >> 40) as usize % TAKES } else { 0 };
        let key = (sound.to_string(), pitch, hundredths, take);
        self.turn += 1;
        if let Some(&number) = self.takes.get(&key) {
            self.made.get_mut(&number)?.2 = self.turn;
            return Some(number);
        }
        let ctx = Context::default().with_value("freq", frequency(pitch)).with_value("length", hundredths as f32 / 100.0).with_value("pitch", pitch as f32);
        let samples = synth::render(recipes.get(sound)?, take as u64 + 1, &ctx);
        let number = self.next;
        self.next += 1;
        self.takes.insert(key.clone(), number);
        self.held += samples.len();
        self.made.insert(number, (key, samples.len(), self.turn));
        self.fresh.push((number, samples));
        Some(number)
    }

    /// Lets go of the notes not played for the longest, while there are too many.
    fn tidy(&mut self) {
        while self.held > KEPT {
            let Some((&number, _)) = self.made.iter().min_by_key(|(_, (_, _, turn))| *turn) else { return };
            let (key, len, _) = self.made.remove(&number).unwrap();
            self.held -= len;
            self.takes.remove(&key);
            self.dropped.push(number);
        }
    }
}

/// Plays one song, a little ahead of what's heard.
pub struct Band {
    recipes: Recipes,
    song: Prepared,
    context: Context,
    texture: Option<PreparedTexture>,
    /// The texture that comes in once the last one is out.
    wanted: Option<Option<PreparedTexture>>,
    amount: Eased,
    track_gains: Vec<Eased>,
    section_gain: Eased,
    tempo: Eased,
    section: usize,
    /// Beats into the section, and since the song began.
    beat: f64,
    song_beat: f64,
    /// Seconds since the song began, up to where its notes are worked out.
    at: f64,
    shelf: Shelf,
}

/// Beats worked out at a time.
const STEP: f64 = 0.25;

impl Band {
    pub fn new(song: Song, recipes: Recipes) -> Result<Band, String> {
        let song = prepare(song, &recipes)?;
        let shelf = Shelf::new(&recipes);
        let mut band = Band {
            recipes, song, context: Context::default(), texture: None, wanted: None, amount: Eased::new(0.0), track_gains: Vec::new(), section_gain: Eased::new(1.0),
            tempo: Eased::new(96.0), section: 0, beat: 0.0, song_beat: 0.0, at: 0.0, shelf,
        };
        band.settle();
        Ok(band)
    }

    /// Plays a song from its JSON on the instruments that come with this crate.
    pub fn read(song: &str) -> Result<Band, String> { Band::new(Song::parse(song)?, instruments()) }

    /// Has everything at once where the moment wants it, as a song that begins has nothing to ease from.
    fn settle(&mut self) {
        let mut rng = synth::Rng::new(7);
        self.track_gains = self.song.song.tracks.iter().map(|t| Eased::new(t.gain.pick(&mut rng, &self.context).max(0.0))).collect();
        self.section_gain = Eased::new(self.song.song.sections[self.section].gain.pick(&mut rng, &self.context).max(0.0));
        self.tempo = Eased::new(self.song.song.tempo.pick(&mut rng, &self.context));
    }

    /// What the moment is like, such as `intensity` from 0 to 1.
    pub fn set(&mut self, name: &str, value: f32) {
        self.context.values.insert(name.to_string(), value);
        if self.at == 0.0 { self.settle(); }
    }

    /// The place's feel, or none. The last one goes out before this one comes in.
    pub fn set_texture(&mut self, texture: Option<Texture>) -> Result<(), String> {
        let texture = texture.map(|t| prepare_texture(t, &self.recipes)).transpose()?;
        if self.at == 0.0 || self.texture.is_none() {
            self.amount = Eased::new(if self.at == 0.0 && texture.is_some() { 1.0 } else { 0.0 });
            (self.texture, self.wanted) = (texture, None);
        } else {
            self.wanted = Some(texture);
        }
        Ok(())
    }

    /// Seconds since the song began, up to where its notes are worked out.
    pub fn at(&self) -> f64 { self.at }

    /// Which section comes next, by its name.
    pub fn section(&self) -> &str { &self.song.song.sections[self.section].name }

    /// The samples of notes made since the last time, at [`synth::SYNTH_RATE`], by number.
    pub fn fresh(&mut self) -> Vec<(u32, Vec<f32>)> { std::mem::take(&mut self.shelf.fresh) }

    /// The numbers that won't be played again.
    pub fn dropped(&mut self) -> Vec<u32> { std::mem::take(&mut self.shelf.dropped) }

    fn ease(&mut self, dt: f32) {
        if self.wanted.is_some() {
            self.amount.step(0.0, dt);
            if self.amount.value() <= 0.01 { self.texture = self.wanted.take().unwrap(); }
        }
        if self.wanted.is_none() { self.amount.step(if self.texture.is_some() { 1.0 } else { 0.0 }, dt); }
        // (Always the same picks, so a gain that's a range doesn't jitter)
        let mut rng = synth::Rng::new(7);
        for (eased, track) in self.track_gains.iter_mut().zip(&self.song.song.tracks) { eased.step(track.gain.pick(&mut rng, &self.context).max(0.0), dt); }
        self.section_gain.step(self.song.song.sections[self.section].gain.pick(&mut rng, &self.context).max(0.0), dt);
        self.tempo.step(self.song.song.tempo.pick(&mut rng, &self.context), dt);
    }

    fn seconds_a_beat(&self) -> f64 {
        let texture = self.texture.as_ref().map_or(1.0, |t| 1.0 + (t.texture.tempo.clamp(0.25, 4.0) - 1.0) * self.amount.value());
        60.0 / (self.tempo.value() * texture).clamp(10.0, 400.0) as f64
    }

    /// What the song goes through: its own echo, or what the texture puts it through, as far as it's come in.
    pub fn room(&self) -> Room {
        let Some(PreparedTexture { texture: t, .. }) = &self.texture else {
            let own = &self.song.song.echo;
            return Room { echo: (own.beats.max(0.05) * self.seconds_a_beat() as f32).clamp(0.02, 2.9), feedback: own.feedback.clamp(0.0, 0.8), mix: own.mix, ..Room::default() };
        };
        let amount = self.amount.value();
        // (By the logarithm of the pitch, as an ear hears it)
        let to = |from: f32, to: f32| (from.ln() + (to.ln() - from.ln()) * amount).exp();
        Room {
            echo: (t.echo.beats.max(0.05) * self.seconds_a_beat() as f32).clamp(0.02, 2.9),
            feedback: (t.echo.feedback * amount).clamp(0.0, 0.92),
            mix: t.echo.mix * amount,
            low_pass: to(20_000.0, t.low_pass.clamp(40.0, 20_000.0)),
            high_pass: to(20.0, t.high_pass.clamp(20.0, 8_000.0)),
        }
    }

    /// The notes from where it was up to `until` (seconds since the song began).
    pub fn play(&mut self, until: f64) -> Vec<Cue> {
        let mut cues = Vec::new();
        while self.at < until {
            let length = self.step(&mut cues);
            if self.beat >= length - 1e-6 {
                self.beat = 0.0;
                self.section += 1;
                if self.section >= self.song.song.sections.len() { self.section = self.song.song.loop_from.min(self.song.song.sections.len() - 1); }
            }
        }
        self.shelf.tidy();
        cues
    }

    /// Makes the notes it would play up to `until` if the moment stays as it is, without playing them, so they're there when
    /// it's their turn.
    pub fn ready(&mut self, until: f64) {
        let here = (self.amount, self.track_gains.clone(), self.section_gain, self.tempo, self.section, self.beat, self.song_beat, self.at);
        // (Not while a texture is about to change, which only happens once)
        if self.wanted.is_none() { self.play(until); }
        (self.amount, self.track_gains, self.section_gain, self.tempo, self.section, self.beat, self.song_beat, self.at) = here;
    }

    /// Works out the next [`STEP`], and says how many beats its section has.
    fn step(&mut self, cues: &mut Vec<Cue>) -> f64 {
        let spb = self.seconds_a_beat();
        self.ease((STEP * spb) as f32);
        let Band { recipes, song: Prepared { song, parts }, texture, amount, shelf, .. } = self;
        let (texture, amount) = (texture.as_ref(), amount.value());
        let up = texture.map_or(0, |t| (t.texture.transpose as f32 * amount).round() as i32);
        let loud = song.gain * texture.map_or(1.0, |t| 1.0 + (t.texture.gain - 1.0) * amount);
        let (beat, song_beat, at) = (self.beat, self.song_beat, self.at);
        let now = at;
        let length = (song.sections[self.section].bars.max(1) * song.beats_per_bar.max(1)) as f64;
        // (A tempo on the move would otherwise have every note made again for each speed it goes through)
        let held = if matches!(song.tempo, Num::Fixed(_)) && texture.is_none() { spb } else { 60.0 / ((60.0 / spb / TEMPOS).round().max(1.0) * TEMPOS) };
        let mut push = |sound: &str, pitch: i32, secs: f64, at: f64, gain: f32| {
            if gain <= 0.001 { return; }
            if let Some(sample) = shelf.note(recipes, sound, pitch, secs as f32, song_beat + (at - now) / spb) { cues.push(Cue { sample, at, gain }); }
        };
        for (k, track) in song.tracks.iter().enumerate() {
            let Some((notes, plen)) = &parts[k][self.section] else { continue };
            let ins = &song.instruments[&track.instrument];
            let gain = self.track_gains[k].value() * self.section_gain.value() * loud;
            if gain <= 0.001 { continue; }
            let (own, more) = textured(texture, amount, &track.instrument);
            for (note, from) in due(notes, *plen, beat, length) {
                let secs = note.beats.min(length - from) * held;
                for &pitch in &note.pitches {
                    let start = at + (from - beat) * spb;
                    push(&ins.sound, pitch + ins.transpose + up, secs, start, gain * ins.gain * note.velocity * own);
                    for &(sound, higher, g) in &more { push(sound, pitch + ins.transpose + higher + up, secs, start, gain * note.velocity * g); }
                }
            }
        }
        // The texture's own tracks go round through the whole song
        if let Some(t) = texture.filter(|_| amount > 0.001) {
            for (k, track) in t.texture.tracks.iter().enumerate() {
                let (Some((notes, plen)), Some(ins)) = (&t.tracks[k], t.texture.instruments.get(&track.instrument)) else { continue };
                let gain = track.gain.pick(&mut synth::Rng::new(7), &self.context).max(0.0) * ins.gain * amount * loud;
                for (note, from) in due(notes, *plen, song_beat, f64::INFINITY) {
                    for &pitch in &note.pitches { push(&ins.sound, pitch + ins.transpose + up, note.beats * held, at + (from - song_beat) * spb, gain * note.velocity); }
                }
            }
        }
        self.at += STEP * spb;
        self.beat += STEP;
        self.song_beat += STEP;
        length
    }
}

/// The notes of a pattern going round, `plen` beats long, that start in the step at `beat`, with the beat each starts at.
fn due(notes: &[Note], plen: f64, beat: f64, length: f64) -> impl Iterator<Item = (&Note, f64)> {
    let base = (beat / plen).floor() * plen;
    [base, base + plen].into_iter().flat_map(move |round| notes.iter().map(move |n| (n, round + n.at))).filter(move |&(_, at)| at >= beat - 1e-9 && at < beat + STEP - 1e-9 && at < length)
}
