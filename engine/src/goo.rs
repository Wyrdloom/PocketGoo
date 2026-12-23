//! Goo characters: a soft body that stretches, leans, and wobbles with however it's moved, and a face with moods. All of
//! it is for show, so it's kept with the effects, never in a game's state.

use crate::Random;

/// The moods there are, and what each is for, in the order scripts are told of them.
pub const MOODS: [&str; 9] = ["happy", "joy", "sad", "worried", "surprised", "angry", "sleepy", "dizzy", "none"];

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Eyes {
    Round = 0,
    /// Shut tight with joy.
    Arcs = 1,
    Crosses = 2,
    /// One big eye in the middle.
    One = 3,
    /// Two dark bars, to tell one side's goo from the other's without color.
    Slits = 4,
}

/// How a face looks at one moment.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Face {
    pub eyes: Eyes,
    /// 0 for shut, 1 for open, and more for wide.
    pub lids: f32,
    /// Which way it looks, from -1 to 1 each way. Right and down are above 0.
    pub look: [f32; 2],
    /// From a frown at -1 to a smile at 1.
    pub curve: f32,
    /// How far open its mouth is.
    pub mouth: f32,
    /// From angry at -1 to worried at 1.
    pub brow: f32,
}

impl Face {
    /// `None` for a mood there isn't, and for the mood "none", which is no face.
    pub fn of(mood: &str) -> Option<Self> {
        let (eyes, lids, curve, mouth, brow) = match mood {
            "happy" => (Eyes::Round, 1.0, 0.8, 0.0, 0.0),
            "joy" => (Eyes::Arcs, 1.0, 1.0, 0.9, 0.0),
            "sad" => (Eyes::Round, 0.8, -0.9, 0.0, 0.8),
            "worried" => (Eyes::Round, 1.05, -0.4, 0.0, 1.0),
            "surprised" => (Eyes::Round, 1.25, 0.0, 0.8, 0.0),
            "angry" => (Eyes::Round, 0.85, -0.7, 0.0, -1.0),
            "sleepy" => (Eyes::Round, 0.45, 0.2, 0.0, 0.0),
            "dizzy" => (Eyes::Crosses, 1.0, -0.3, 0.6, 0.0),
            _ => return None,
        };
        Some(Self { eyes, lids, look: [0.0; 2], curve, mouth, brow })
    }

    /// Goes part of the way to another face.
    fn ease(&mut self, to: &Self, part: f32) {
        self.eyes = to.eyes;
        let [look_x, look_y] = &mut self.look;
        let pairs = [
            (&mut self.lids, to.lids),
            (look_x, to.look[0]),
            (look_y, to.look[1]),
            (&mut self.curve, to.curve),
            (&mut self.mouth, to.mouth),
            (&mut self.brow, to.brow),
        ];
        for (at, to) in pairs {
            *at += (to - *at) * part;
            if (to - *at).abs() < 0.01 {
                *at = to;
            }
        }
    }
}

/// A number on a spring loose enough to swing past where it's going, as goo does.
#[derive(Clone, Copy, Default)]
struct Wobble {
    at: f32,
    speed: f32,
}

impl Wobble {
    fn step(&mut self, to: f32, seconds: f32) {
        self.speed += ((to - self.at) * 260.0 - self.speed * 11.0) * seconds;
        self.at += self.speed * seconds;
    }
    /// Stops once it's all but still.
    fn rest(&mut self) {
        if self.at.abs() < 0.004 && self.speed.abs() < 0.06 {
            *self = Self::default();
        }
    }
}

/// How a goo's body and face are now.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Pose {
    /// How much taller it is than at rest. Below 0 it's squashed.
    pub stretch: f32,
    /// How far its top leans to the right, and towards the player, beside its size.
    pub lean: [f32; 2],
    pub face: Option<Face>,
}

/// Where a goo was last drawn, and what it was told to be.
pub struct Goo {
    /// Right, up, and towards the player.
    at: [f32; 3],
    size: f32,
    last: [f32; 3],
    stretch: Wobble,
    lean: [Wobble; 2],
    face: Option<Face>,
    mood: Option<Face>,
    look: Option<[f32; 2]>,
    /// Where it glances by itself, and for how much longer.
    glance: ([f32; 2], f32),
    blink: f32,
    /// How much longer it gives a look with its eyes half closed.
    sass: f32,
    pub used: bool,
}

const BLINK: f32 = 0.18;

impl Goo {
    pub fn new(at: [f32; 3], size: f32, mood: Option<Face>) -> Self {
        Self { at, size, last: at, stretch: Wobble::default(), lean: Default::default(), face: mood, mood, look: None, glance: ([0.0; 2], 0.0), blink: 0.0, sass: 0.0, used: true }
    }

    /// Tells it where it is and how it feels now.
    pub fn set(&mut self, at: [f32; 3], size: f32, mood: Option<Face>, look: Option<[f32; 2]>, calm: bool) -> Pose {
        self.used = true;
        (self.at, self.size) = (at, size);
        self.look = look;
        let feels = |f: Option<Face>| f.map(|f| (f.eyes, f.curve, f.brow));
        if feels(self.mood) != feels(mood) && !calm {
            // A new feeling goes through its whole body.
            self.stretch.speed += if mood.is_some_and(|m| m.curve >= 0.0) { 3.2 } else { -3.2 };
        }
        self.mood = mood;
        if calm || self.face.is_none() || mood.is_none() {
            self.face = self.aim();
        }
        if calm {
            self.last = at;
            return Pose { stretch: 0.0, lean: [0.0; 2], face: self.face };
        }
        let mut face = self.face;
        if let Some(face) = &mut face
            && self.blink > 0.0
        {
            face.lids *= (self.blink / BLINK * 2.0 - 1.0).abs();
        }
        Pose { stretch: self.stretch.at.clamp(-0.42, 0.5), lean: self.lean.map(|l| l.at.clamp(-0.6, 0.6)), face }
    }

    /// The face it's on its way to.
    fn aim(&self) -> Option<Face> {
        self.mood.map(|mood| Face { look: self.look.unwrap_or(if self.glance.1 > 0.0 { self.glance.0 } else { [0.0; 2] }), lids: if self.sass > 0.0 { mood.lids.min(0.5) } else { mood.lids }, ..mood })
    }

    pub fn step(&mut self, seconds: f32) {
        if seconds <= 0.0 {
            return;
        }
        let way: [f32; 3] = std::array::from_fn(|i| (self.at[i] - self.last[i]) / seconds / self.size);
        self.last = self.at;
        // It's drawn out along the way it's going, and its top trails behind. When it stops, both swing past.
        let along = way[0].hypot(way[2]);
        let tall = (way[1].abs() * 0.06).min(0.24) - (along * 0.025).min(0.14);
        let trail = [-way[0], -way[2]].map(|v| (v * 0.05).clamp(-0.34, 0.34));
        let steps = (seconds / 0.01).ceil();
        for _ in 0..steps as usize {
            self.stretch.step(tall, seconds / steps);
            self.lean[0].step(trail[0], seconds / steps);
            self.lean[1].step(trail[1], seconds / steps);
        }
        if way == [0.0; 3] {
            self.stretch.rest();
            self.lean[0].rest();
            self.lean[1].rest();
        }
        self.blink = (self.blink - seconds).max(0.0);
        self.glance.1 = (self.glance.1 - seconds).max(0.0);
        self.sass = (self.sass - seconds).max(0.0);
        if let Some(mut to) = self.aim() {
            // It looks where it's going, and a fast trip is a thrill.
            let fast = along.max(way[1].abs());
            if fast > 0.4 && self.look.is_none() {
                to.look = [way[0], if way[1].abs() > 0.4 { -way[1] } else { way[2] }].map(|v| (v * 0.4).clamp(-1.0, 1.0));
            }
            if fast > 2.0 && matches!(to.eyes, Eyes::Round | Eyes::One) && to.curve > 0.5 {
                to.mouth = to.mouth.max(0.75);
            }
            if let Some(face) = &mut self.face {
                face.ease(&to, 1.0 - (-seconds * 16.0).exp());
            }
        }
    }

    pub fn is_moving(&self) -> bool {
        let swings = [self.stretch, self.lean[0], self.lean[1]].iter().any(|w| w.at != 0.0 || w.speed != 0.0);
        swings || self.at != self.last || self.blink > 0.0 || self.glance.1 > 0.0 || self.sass > 0.0 || self.face != self.aim()
    }

    /// Something small to do while nothing happens.
    pub fn stir(&mut self, random: &mut Random) {
        match random.below(6) {
            0 => self.stretch.speed -= 2.0,
            1 | 2 => self.glance = ([random.part() as f32 * 2.0 - 1.0, random.part() as f32 - 0.5], 0.9),
            3 => self.sass = 1.6,
            _ => {}
        }
        self.blink = BLINK;
    }
}
