//! Movement that's only for show: pieces that glide, pop up, and burst. None of it is part of a game's state, so it's
//! never saved or undone, and a game plays the same without it.

use crate::{
    Random,
    goo::{Face, Goo, Pose},
    shape::{Align, Item, Kind, Shape, Text},
};
use std::collections::HashMap;

/// The most bits in the air at once.
const MOST_BITS: usize = 400;
/// How long the board takes to come in, in seconds.
const ENTER: f32 = 0.7;
/// How long `changed` and `grow` take, in seconds.
const CHANGE: f32 = 0.4;
/// Numbers closer than this to where they're going have arrived.
const NEAR: f32 = 0.0004;

struct Glide {
    at: f32,
    to: f32,
    speed: f32,
    used: bool,
}

struct Since {
    value: String,
    age: f32,
    used: bool,
}

struct Bit {
    x: f32,
    y: f32,
    dx: f32,
    dy: f32,
    size: f32,
    angle: f32,
    spin: f32,
    age: f32,
    life: f32,
    fall: f32,
    color: [f32; 4],
    paper: bool,
}

struct Words {
    text: Text,
    age: f32,
}

pub struct Effects {
    /// The player asked their device for less motion: everything is where it's going at once.
    pub calm: bool,
    /// Seconds that what never stops, such as wind and breath, has gone on for.
    pub time: f32,
    /// Something drawn went by `time`, through `wave` or a goo's breath.
    pub alive: bool,
    glides: HashMap<String, Glide>,
    since: HashMap<String, Since>,
    grown: HashMap<String, Since>,
    bits: Vec<Bit>,
    words: Vec<Words>,
    goos: HashMap<String, Goo>,
    /// How long until a goo does something by itself.
    rest: f32,
    /// The game was won, so goo with no other mood is full of joy.
    pub won: bool,
    shake: f32,
    enter: f32,
    /// Something has been drawn, so what's new from now on really is new.
    drawn: bool,
    random: Random,
}

impl Default for Effects {
    fn default() -> Self {
        Self {
            calm: false,
            time: 0.0,
            alive: false,
            glides: HashMap::new(),
            since: HashMap::new(),
            grown: HashMap::new(),
            bits: Vec::new(),
            words: Vec::new(),
            goos: HashMap::new(),
            rest: 1.5,
            won: false,
            shake: 0.0,
            enter: ENTER,
            drawn: false,
            random: Random::new(7),
        }
    }
}

impl Effects {
    fn part(&mut self) -> f32 {
        self.random.part() as f32
    }

    /// Where a number named `key` is now, on its way to `to`. One not seen before is there already.
    pub fn glide(&mut self, key: &str, to: f32) -> f32 {
        let calm = self.calm;
        let glide = self.glides.entry(key.to_string()).or_insert(Glide { at: to, to, speed: 0.0, used: true });
        glide.to = to;
        glide.used = true;
        if calm {
            glide.at = to;
        }
        glide.at
    }

    /// As `glide`, but one not seen before comes from `from`.
    pub fn glide_new(&mut self, key: &str, from: f32, to: f32) -> f32 {
        if self.drawn && !self.calm && !self.glides.contains_key(key) {
            self.place(key, from);
        }
        self.glide(key, to)
    }

    /// Puts a number at `at` at once, such as while it's dragged, so it glides on from there.
    pub fn place(&mut self, key: &str, at: f32) -> f32 {
        self.glides.insert(key.to_string(), Glide { at, to: at, speed: 0.0, used: true });
        at
    }

    /// 1 when `value` has just changed, falling to 0.
    pub fn changed(&mut self, key: &str, value: String) -> f32 {
        let since = self.since.entry(key.to_string()).or_insert_with(|| Since { value: value.clone(), age: CHANGE, used: true });
        since.used = true;
        if since.value != value {
            since.value = value;
            since.age = 0.0;
        }
        if self.calm { 0.0 } else { 1.0 - since.age / CHANGE }
    }

    /// From 0 to 1, a little past it, and back, from when `key` was first drawn.
    pub fn grow(&mut self, key: &str) -> f32 {
        let age = if self.drawn { 0.0 } else { CHANGE };
        let since = self.grown.entry(key.to_string()).or_insert(Since { value: String::new(), age, used: true });
        since.used = true;
        if self.calm { 1.0 } else { spring_out(since.age / CHANGE) }
    }

    pub fn burst(&mut self, x: f32, y: f32, color: [f32; 4], count: usize) {
        if self.calm {
            return;
        }
        for _ in 0..count {
            let (way, fast) = (self.part() * std::f32::consts::TAU, 0.12 + self.part() * 0.42);
            let size = 0.01 + self.part() * 0.018;
            let life = 0.35 + self.part() * 0.4;
            self.add(Bit { x, y, dx: way.cos() * fast, dy: way.sin() * fast - 0.18, size, angle: 0.0, spin: 0.0, age: 0.0, life, fall: 1.3, color, paper: false });
        }
    }

    /// Paper falling over the whole view, for a win.
    pub fn confetti(&mut self, colors: &[[f32; 4]]) {
        if self.calm || colors.is_empty() {
            return;
        }
        for i in 0..90 {
            let (x, up, side, turn) = (self.part(), self.part(), self.part() - 0.5, self.part() - 0.5);
            let size = 0.018 + self.part() * 0.016;
            let color = colors[i % colors.len()];
            self.add(Bit { x, y: -0.05 - up * 0.7, dx: side * 0.25, dy: 0.25 + up * 0.2, size, angle: turn * 6.0, spin: turn * 9.0, age: 0.0, life: 3.2, fall: 0.22, color, paper: true });
        }
    }

    fn add(&mut self, bit: Bit) {
        if self.bits.len() < MOST_BITS {
            self.bits.push(bit);
        }
    }

    pub fn rise(&mut self, text: Text) {
        if self.words.len() < 20 {
            self.words.push(Words { text, age: 0.0 });
        }
    }

    pub fn shake(&mut self, much: f32) {
        if !self.calm {
            self.shake = self.shake.max(much.clamp(0.0, 1.0));
        }
    }

    /// How a goo named `key` is now. `at` is where it stands.
    pub fn goo(&mut self, key: &str, at: [f32; 3], size: f32, mood: Option<Face>, look: Option<[f32; 2]>) -> Pose {
        let (calm, time) = (self.calm, self.time);
        self.alive = true;
        let phase = || key.bytes().fold(0u32, |sum, b| (sum * 31 + u32::from(b)) % 6283) as f32 / 1000.0;
        self.goos.entry(key.to_string()).or_insert_with(|| Goo::new(at, size, mood, phase())).set(at, size, mood, look, calm, time)
    }

    /// From -1 to 1 and back, `speed` times in about 6 seconds, for things that sway or bob by themselves. 0 when calm.
    pub fn wave(&mut self, speed: f32, start: f32) -> f32 {
        self.alive |= !self.calm;
        if self.calm { 0.0 } else { (self.time * speed + start).sin() }
    }

    /// The time for things that go on moving by themselves, or nothing when calm.
    pub fn moving(&mut self) -> Option<f32> {
        self.alive |= !self.calm;
        (!self.calm).then_some(self.time)
    }

    /// The seconds until a goo next does something by itself, so nothing has to be drawn until then.
    pub fn rest(&self) -> Option<f32> {
        (!self.calm && !self.goos.is_empty()).then_some(self.rest.max(0.05))
    }

    /// A few of the goos blink, glance about, or wobble.
    pub fn stir(&mut self) {
        self.rest = 1.6 + self.part() * 2.4;
        let mut names: Vec<&String> = self.goos.keys().collect();
        names.sort();
        self.random.shuffle(&mut names);
        let some: Vec<String> = names.iter().take(1 + names.len() / 7).map(|n| (*n).clone()).collect();
        for name in some {
            if let Some(goo) = self.goos.get_mut(&name) {
                goo.stir(&mut self.random);
            }
        }
    }

    /// The board comes in, a piece at a time.
    pub fn enter(&mut self) {
        self.enter = if self.calm { ENTER } else { 0.0 };
    }

    /// How far in the board is, from 0 to 1.
    pub fn entered(&self) -> f32 {
        (self.enter / ENTER).min(1.0)
    }

    /// How far to move the whole view now.
    pub fn shift(&self) -> [f32; 2] {
        let much = self.shake * self.shake * 0.02;
        [(self.shake * 47.0).sin() * much, (self.shake * 61.0).cos() * much]
    }

    pub fn is_moving(&self) -> bool {
        self.enter < ENTER
            || self.shake > 0.0
            || !self.bits.is_empty()
            || !self.words.is_empty()
            || self.goos.values().any(Goo::is_moving)
            || self.glides.values().any(|g| g.at != g.to)
            || self.since.values().chain(self.grown.values()).any(|s| s.age < CHANGE)
    }

    pub fn step(&mut self, seconds: f32) {
        // (A slow frame moves things further, in steps small enough for the springs to hold)
        let seconds = seconds.clamp(0.0, 0.1);
        if !self.calm {
            // (Starts over in an hour, before it's too large to be exact)
            self.time = (self.time + seconds) % 3600.0;
        }
        let steps = (seconds / 0.01).ceil().max(1.0);
        let small = seconds / steps;
        for glide in self.glides.values_mut() {
            for _ in 0..steps as usize {
                // A spring that all but stops as it arrives.
                glide.speed += ((glide.to - glide.at) * 420.0 - glide.speed * 34.0) * small;
                glide.at += glide.speed * small;
            }
            if (glide.to - glide.at).abs() < NEAR && glide.speed.abs() < 0.02 {
                glide.at = glide.to;
                glide.speed = 0.0;
            }
        }
        for goo in self.goos.values_mut() {
            goo.step(seconds);
        }
        self.rest -= seconds;
        if self.rest <= 0.0 && !self.calm {
            self.stir();
        }
        for since in self.since.values_mut().chain(self.grown.values_mut()) {
            since.age = (since.age + seconds).min(CHANGE);
        }
        for bit in &mut self.bits {
            bit.age += seconds;
            bit.dy += bit.fall * seconds;
            bit.x += bit.dx * seconds;
            bit.y += bit.dy * seconds;
            bit.angle += bit.spin * seconds;
        }
        self.bits.retain(|b| b.age < b.life);
        for words in &mut self.words {
            words.age += seconds;
        }
        self.words.retain(|w| w.age < 1.0);
        self.shake = (self.shake - seconds * 2.5).max(0.0);
        self.enter = (self.enter + seconds).min(ENTER);
    }

    /// After a drawing: forgets what it no longer has.
    pub fn settle(&mut self) {
        self.glides.retain(|_, g| std::mem::take(&mut g.used));
        self.since.retain(|_, s| std::mem::take(&mut s.used));
        self.grown.retain(|_, s| std::mem::take(&mut s.used));
        self.goos.retain(|_, g| std::mem::take(&mut g.used));
        self.drawn = true;
    }

    /// What's drawn over the game.
    pub fn items(&self, out: &mut Vec<Item>) {
        for bit in &self.bits {
            let left = 1.0 - bit.age / bit.life;
            let mut color = bit.color;
            let mut shape = Shape { angle: bit.angle, plain: true, ..Shape::default() };
            if bit.paper {
                // Turning over as it falls
                shape.w = bit.size;
                shape.h = bit.size * (0.25 + 0.75 * (bit.age * 6.0 + bit.spin).sin().abs());
                shape.round = 0.003;
                color[3] *= (left * 4.0).min(1.0);
            } else {
                shape.kind = Kind::Oval;
                shape.w = bit.size * left.sqrt();
                shape.h = shape.w;
            }
            shape.x = bit.x - shape.w / 2.0;
            shape.y = bit.y - shape.h / 2.0;
            shape.color = color;
            out.push(Item::Shape(shape));
        }
        for words in &self.words {
            let mut text = words.text.clone();
            text.y -= 0.09 * (1.0 - (1.0 - words.age).powi(3));
            text.size *= spring_out(words.age * 4.0);
            text.color[3] *= ((1.0 - words.age) * 3.0).min(1.0);
            text.align = Align::Center;
            // (All of it stays in view, however long it is and however high it began)
            let wide = text.text.chars().count() as f32 * text.size * 0.56;
            if wide > 0.94 { text.size *= 0.94 / wide; }
            // (On a wide screen, what rises beside the board stays there)
            if (0.0..=1.0).contains(&text.x) {
                let half = wide.min(0.94) / 2.0 + 0.03;
                text.x = text.x.clamp(half, 1.0 - half);
            }
            text.y = text.y.max(text.size * 0.6 + 0.01);
            // Pale words have a dark edge, so they can be read on snow, sand, and clouds too
            let [red, green, blue, seen] = text.color;
            if red * 0.3 + green * 0.59 + blue * 0.11 > 0.45 {
                let far = text.size * 0.045;
                for (x, y) in [(-far, -far), (far, -far), (-far, far), (far, far * 1.6)] {
                    out.push(Item::Text(Text { x: text.x + x, y: text.y + y, color: [0.1, 0.07, 0.2, seen * 0.6], ..text.clone() }));
                }
            }
            out.push(Item::Text(text));
        }
    }
}

/// From 0 to 1, going a little past it on the way.
pub fn spring_out(part: f32) -> f32 {
    let t = part.clamp(0.0, 1.0) - 1.0;
    1.0 + 2.7 * t * t * t + 1.7 * t * t
}
