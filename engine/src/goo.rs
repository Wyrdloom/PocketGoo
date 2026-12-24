//! Goo characters: a soft body that stretches, leans, and wobbles with however it's moved, and a face with moods. All of
//! it is for show, so it's kept with the effects, never in a game's state.

use crate::Random;

/// The moods there are, and what each is for, in the order scripts are told of them.
pub const MOODS: [&str; 10] = ["happy", "joy", "sad", "worried", "surprised", "angry", "sleepy", "asleep", "dizzy", "none"];

/// What can be on a goo's skin, in another color. None of it covers the face.
pub const MARKS: [&str; 8] = ["none", "spots", "stripes", "belly", "freckles", "dipped", "swirl", "patches"];

/// A goo's marks, how much it glows (0 to 1), and the marks' color as one whole number, which the drawing takes apart
/// again: 3 bits, 2 bits, and 6 for each color. It's small enough for an f32 to hold exactly.
pub fn marked(marks: usize, glow: f32, [r, g, b, _]: [f32; 4]) -> f32 {
    let part = |v: f32, most: f32| (v.clamp(0.0, 1.0) * most).round() as u32;
    let ink = if marks == 0 { 0 } else { part(r, 63.0) | part(g, 63.0) << 6 | part(b, 63.0) << 12 };
    (marks as u32 | part(glow, 3.0) << 3 | ink << 5) as f32
}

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
            "asleep" => (Eyes::Round, 0.1, 0.5, 0.0, 0.0),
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

/// Something a goo does with its whole body when nothing else happens.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Act {
    Hop,
    /// Two quick ones.
    Hops,
    Wiggle,
    /// Up on its toes with a yawn.
    Yawn,
    /// Side to side on a beat.
    Dance,
    /// Leans over to see what's there, first one way and then the other.
    Peek,
    /// Melts into a puddle and pops back up.
    Melt,
    Shiver,
}

impl Act {
    fn long(self) -> f32 {
        match self {
            Self::Hop | Self::Shiver => 0.9,
            Self::Hops | Self::Wiggle => 1.3,
            Self::Yawn => 2.2,
            Self::Dance => 2.8,
            Self::Peek => 2.6,
            Self::Melt => 1.9,
        }
    }
    /// How stretched it is `age` seconds in, how far it leans, and how high off the ground it is.
    fn at(self, age: f32) -> (f32, f32, f32) {
        use std::f32::consts::{PI, TAU};
        // From 0 up to 1 and back between two moments
        let bump = |from: f32, to: f32| if age > from && age < to { ((age - from) / (to - from) * PI).sin() } else { 0.0 };
        // Eased in and out at both ends of the whole act
        let whole = (bump(0.0, self.long()) * 2.0).min(1.0);
        let hop = |from: f32| (-0.24 * bump(from, from + 0.2) + 0.16 * bump(from + 0.16, from + 0.36) - 0.2 * bump(from + 0.52, from + 0.7) + 0.05 * bump(from + 0.7, from + 0.88), 0.3 * bump(from + 0.17, from + 0.55));
        match self {
            Self::Hop => (hop(0.0).0, 0.0, hop(0.0).1),
            Self::Hops => (hop(0.0).0 + hop(0.42).0, 0.0, hop(0.0).1 + hop(0.42).1 * 0.8),
            Self::Wiggle => (0.05 * whole * (age * TAU * 5.0).sin(), 0.26 * whole * (age * TAU * 2.5).sin(), 0.0),
            Self::Yawn => (0.24 * bump(0.1, 1.7) - 0.14 * bump(1.6, 2.1), 0.05 * bump(0.1, 1.7), 0.0),
            Self::Dance => (-0.13 * whole * (age * TAU * 1.43).sin().abs(), 0.22 * whole * (age * TAU * 0.715).sin(), 0.05 * whole * (age * TAU * 1.43).cos().abs()),
            Self::Peek => (0.08 * whole, 0.34 * (bump(0.0, 1.2) - bump(1.25, 2.5)), 0.0),
            Self::Melt => (-0.36 * bump(0.0, 1.35) + 0.2 * bump(1.2, 1.6) - 0.08 * bump(1.55, 1.85), 0.0, 0.0),
            Self::Shiver => (0.02 * whole * (age * 71.0).sin(), 0.05 * whole * (age * 83.0).sin(), 0.0),
        }
    }
}

/// How a goo's body and face are now.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Pose {
    /// How far off the ground it is, beside its size.
    pub hop: f32,
    /// How much taller it is than at rest. Below 0 it's squashed.
    pub stretch: f32,
    /// How far its top leans to the right, and towards the player, beside its size.
    pub lean: [f32; 2],
    pub face: Option<Face>,
    /// How far it has gone, in steps, and how much they show.
    pub stride: f32,
    pub gait: f32,
}

/// How a goo with some mood breathes and sways while it stays where it is: how stretched it is, and how far it leans.
pub fn breath(mood: Option<&Face>, time: f32, phase: f32) -> (f32, f32) {
    let (fast, deep, sway) = match mood {
        Some(m) if m.eyes == Eyes::Crosses => (2.2, 0.03, 0.12),
        Some(m) if m.eyes == Eyes::Arcs => (6.4, 0.05, 0.05), // it can't keep still
        Some(m) if m.lids < 0.5 => (1.1, 0.055, 0.015),
        Some(m) if m.brow < -0.5 => (3.6, 0.035, 0.02),
        Some(m) if m.brow > 0.5 => (3.0, 0.02, 0.03),
        _ => (1.9, 0.032, 0.04),
    };
    ((time * fast + phase).sin() * deep, (time * fast * 0.47 + phase * 1.7).sin() * sway)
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
    /// What it's doing with its body, and for how long it has been.
    act: Option<(Act, f32)>,
    /// How far it has gone, which its steps keep time with, and how much they show.
    stride: f32,
    gait: f32,
    /// Where in its breath it started, so a crowd doesn't breathe as one.
    phase: f32,
    pub used: bool,
}

const BLINK: f32 = 0.18;

impl Goo {
    pub fn new(at: [f32; 3], size: f32, mood: Option<Face>, phase: f32) -> Self {
        Self { at, size, last: at, stretch: Wobble::default(), lean: Default::default(), face: mood, mood, look: None, glance: ([0.0; 2], 0.0), blink: 0.0, sass: 0.0, act: None, stride: 0.0, gait: 0.0, phase, used: true }
    }

    /// Tells it where it is and how it feels now.
    pub fn set(&mut self, at: [f32; 3], size: f32, mood: Option<Face>, look: Option<[f32; 2]>, calm: bool, time: f32) -> Pose {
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
            return Pose { hop: 0.0, stretch: 0.0, lean: [0.0; 2], face: self.face, stride: 0.0, gait: 0.0 };
        }
        let mut face = self.face;
        if let Some(face) = &mut face
            && self.blink > 0.0
        {
            face.lids *= (self.blink / BLINK * 2.0 - 1.0).abs();
        }
        let mut pose = Pose { hop: 0.0, stretch: self.stretch.at, lean: self.lean.map(|l| l.at), face, stride: self.stride, gait: self.gait };
        let (stretch, lean) = breath(mood.as_ref(), time, self.phase);
        pose.stretch += stretch;
        pose.lean[0] += lean;
        if let Some((act, age)) = self.act {
            let (stretch, lean, hop) = act.at(age);
            pose.stretch += stretch;
            pose.lean[0] += lean;
            pose.hop += hop;
            if let (Act::Yawn, Some(face)) = (act, &mut pose.face)
                && matches!(face.eyes, Eyes::Round | Eyes::One)
                && age > 0.25
                && age < 1.7
            {
                (face.mouth, face.lids) = (0.95, face.lids * 0.25);
            }
            if let (Act::Peek, Some(face), None) = (act, &mut pose.face, self.look) {
                face.look[0] = (lean * 3.2).clamp(-1.0, 1.0);
            }
        }
        // It goes in little bounds, drawn out as it leaves the ground and squashed as it comes down.
        let step = self.stride * std::f32::consts::PI;
        pose.stretch += self.gait * 0.12 * (step * 2.0).sin();
        pose.lean[0] += self.gait * 0.07 * step.sin();
        pose.hop += self.gait * 0.1 * step.sin().abs();
        pose.stretch = pose.stretch.clamp(-0.42, 0.5);
        pose.lean = pose.lean.map(|l| l.clamp(-0.6, 0.6));
        pose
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
        // (Anything faster than a run, such as a ride in a kart, isn't on foot)
        let steps = if along > 0.3 && along < 9.0 && way[1].abs() < along * 0.4 { (along * 0.5).min(1.0) } else { 0.0 };
        self.gait += (steps - self.gait) * (1.0 - (-seconds * 9.0).exp());
        self.stride += along.min(4.5) * seconds * 0.8;
        if self.gait < 0.01 {
            (self.gait, self.stride) = (0.0, 0.0);
        }
        if let Some((act, age)) = &mut self.act {
            *age += seconds;
            if *age > act.long() || along > 0.5 || way[1].abs() > 0.5 {
                self.act = None;
            }
        }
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
        swings || self.act.is_some() || self.gait > 0.0 || self.at != self.last || self.blink > 0.0 || self.glance.1 > 0.0 || self.sass > 0.0 || self.face != self.aim()
    }

    /// Something small to do while nothing happens.
    pub fn stir(&mut self, random: &mut Random) {
        let feels = self.mood.map(|m| (m.eyes, m.curve, m.brow, m.lids));
        let some: &[Act] = match feels {
            // (Upset, tired, and dizzy goo doesn't dance)
            Some((_, _, brow, _)) if brow > 0.5 => &[Act::Shiver, Act::Peek],
            Some((_, _, brow, _)) if brow < -0.5 => &[Act::Hop, Act::Peek, Act::Shiver],
            Some((_, _, _, lids)) if lids < 0.5 => &[Act::Yawn, Act::Melt],
            Some((Eyes::Crosses, ..)) => &[Act::Wiggle, Act::Melt],
            Some(_) => &[Act::Hop, Act::Hops, Act::Wiggle, Act::Yawn, Act::Dance, Act::Peek, Act::Melt],
            None => &[Act::Wiggle, Act::Melt],
        };
        if self.act.is_none() && random.below(5) < 3 {
            self.act = Some((some[random.below(some.len())], 0.0));
        }
        match random.below(6) {
            1 | 2 => self.glance = ([random.part() as f32 * 2.0 - 1.0, random.part() as f32 - 0.5], 0.9),
            3 => self.sass = 1.6,
            _ => {}
        }
        self.blink = BLINK;
    }
}
