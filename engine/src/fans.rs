//! Crowds that watch: many small things, such as goos on benches, each moving by itself. Working out where all of them are for
//! every frame would cost more than the game they watch, so each moves only `RATE` times a second, and they take turns: a part
//! of them moves in each frame, and the others stay as they were drawn.

use crate::scene::{Point, Solid};
use crate::wear::set_down;

/// How many times a second each one moves.
pub const RATE: f32 = 12.0;
/// The most in one crowd.
pub const MOST: usize = 120;

/// One of them: what it looks like when it's quiet, glad, and sad, and where it is in its crowd.
pub struct Fan {
    pub poses: [Vec<Solid>; 3],
    pub at: Point,
    /// In radians.
    pub turn: f32,
    pub size: f32,
    /// From 0 to 1, what sets it apart: how fast it moves, and how soon it's up.
    pub own: f32,
    pub keen: f32,
}

#[derive(Default)]
pub struct Fans {
    fans: Vec<Fan>,
    /// How each was drawn last: at which of its moves, in which pose, and with what.
    kept: Vec<Option<(i64, usize, Vec<Solid>)>>,
    place: Option<(Point, f32)>,
}

impl Fans {
    /// Whether there was room for one more.
    pub fn add(&mut self, fan: Fan) -> bool {
        let room = self.fans.len() < MOST;
        if room {
            self.fans.push(fan);
            self.kept.push(None);
        }
        room
    }

    /// How many solid things they are at most.
    pub fn pieces(&self) -> usize {
        self.fans.iter().map(|f| f.poses.iter().map(Vec::len).max().unwrap_or(0)).sum()
    }

    /// Adds them to a scene, at a place and turned as one, at a time in seconds, or without one for no movement. `glad` from 0
    /// to 1 is how many are up and jumping, and with `sad` some are sad instead of quiet. Answers how many moved.
    pub fn draw(&mut self, time: Option<f32>, at: Point, turn: f32, glad: f32, sad: bool, out: &mut Vec<Solid>) -> usize {
        match self.place.replace((at, turn)) {
            Some((was, turned)) if (turned - turn).abs() < 1e-3 => {
                // (Where the game moves the world past whoever plays, a crowd goes along as it is)
                let by = [0, 1, 2].map(|i| at[i] - was[i]);
                if by != [0.0; 3] {
                    for (.., pieces) in self.kept.iter_mut().flatten() {
                        for piece in pieces { for i in 0..3 { piece.at[i] += by[i]; } }
                    }
                }
            }
            _ => self.kept.fill_with(|| None),
        }
        let mut moved = 0;
        for (i, (fan, kept)) in self.fans.iter().zip(&mut self.kept).enumerate() {
            // (Turns that are spread evenly, however many there are)
            let late = (i as f32 * 0.618_034).fract();
            let tick = time.map_or(0, |time| (time * RATE + late).floor() as i64);
            let up = glad > 0.0 && glad * 1.25 > fan.keen;
            let pose = if up { 1 } else if sad && fan.own < 0.7 { 2 } else { 0 };
            // (Without movement only its face changes, and at once)
            if kept.as_ref().is_none_or(|(was, posed, _)| *was != tick || time.is_none() && *posed != pose) {
                let now = time.map(|_| (tick as f32 - late) / RATE);
                let beat = fan.keen * 41.0;
                let wave = |speed: f32| now.map_or(0.0, |now| (now * speed + beat).sin());
                let hop = if up { wave(5.0 + fan.own * 3.0).abs() * fan.size * (0.2 + 0.25 * glad) } else { 0.0 };
                let roll = if up { wave(4.0 + fan.own * 2.0) * 0.13 } else { wave(1.1 + fan.own * 0.8) * 0.05 };
                let (sin, cos) = turn.sin_cos();
                let place = [at[0] + fan.at[0] * cos + fan.at[2] * sin, at[1] + fan.at[1] + hop, at[2] - fan.at[0] * sin + fan.at[2] * cos];
                let mut pieces = kept.take().map_or_else(Vec::new, |(.., pieces)| pieces);
                pieces.clear();
                pieces.extend(fan.poses[pose].iter().map(|piece| set_down(piece, place, [turn + fan.turn, 0.0, roll], fan.size)));
                *kept = Some((tick, pose, pieces));
                moved += 1;
            }
            if let Some((.., pieces)) = kept { out.extend_from_slice(pieces); }
        }
        moved
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::scene::{Form, Look};

    fn crowd(count: usize) -> Fans {
        let piece = Solid { form: Form::Ball, at: [0.0; 3], size: [1.0; 3], round: 0.0, top: 1.0, turn: 0.0, tilt: 0.0, roll: 0.0, color: [1.0; 4], lean: [0.0; 2], face: None, look: Look::Plain, flow: 0.0, sway: [0.0; 2] };
        let pose = |size: f32| vec![Solid { size: [size; 3], ..piece }];
        let mut fans = Fans::default();
        for i in 0..count { assert!(fans.add(Fan { poses: [pose(1.0), pose(2.0), pose(3.0)], at: [i as f32, 0.0, 0.0], turn: 0.0, size: 1.0, own: i as f32 / count as f32, keen: i as f32 / count as f32 })); }
        fans
    }

    #[test]
    fn each_moves_twelve_times_a_second_and_they_take_turns() {
        let mut fans = crowd(50);
        let mut most = 0;
        let mut all = 0;
        for frame in 0..=120 {
            let mut out = Vec::new();
            let moved = fans.draw(Some(3.0 + frame as f32 / 60.0), [0.0; 3], 0.0, 1.0, false, &mut out);
            assert_eq!(out.len(), 50, "all are drawn in each frame");
            if frame > 0 { most = most.max(moved); all += moved; }
        }
        // Two seconds of 50, and about a fifth of them in each frame
        assert!((1150..1250).contains(&all), "{all} moves");
        assert!(most <= 14, "{most} moved in one frame");
    }

    #[test]
    fn a_crowd_that_is_moved_goes_along_without_moving_by_itself() {
        let mut fans = crowd(20);
        let mut most = 0;
        for frame in 0..=60 {
            let mut out = Vec::new();
            let along = frame as f32 * 0.5;
            let moved = fans.draw(Some(3.0 + frame as f32 / 60.0), [along, 0.0, -along], 0.0, 0.0, false, &mut out);
            assert!(out.iter().enumerate().all(|(i, s)| (s.at[0] - along - i as f32).abs() < 1e-3 && (s.at[2] + along).abs() < 1e-3), "each is in its place at frame {frame}");
            if frame > 0 { most = most.max(moved); }
        }
        assert!(most <= 8, "{most} moved in one frame");
    }

    #[test]
    fn they_jump_when_glad_and_keep_still_without_movement() {
        let mut fans = crowd(20);
        let mut high = |time: Option<f32>, glad: f32, sad: bool| { let mut out = Vec::new(); fans.draw(time, [0.0, 5.0, 0.0], 1.0, glad, sad, &mut out); (out.iter().map(|s| s.at[1]).fold(0.0, f32::max), out.iter().map(|s| s.size[0]).collect::<Vec<_>>()) };
        assert_eq!(high(None, 0.0, false), (5.0, vec![1.0; 20]));
        let (top, sizes) = high(None, 1.0, false);
        assert_eq!((top, sizes), (5.0, vec![2.0; 20]), "without movement only their faces change");
        let (_, sizes) = high(None, 0.0, true);
        assert!(sizes.contains(&3.0) && sizes.contains(&1.0), "some are sad");
        assert!((0..60).map(|i| high(Some(9.0 + i as f32 / 60.0), 1.0, false).0).fold(0.0, f32::max) > 5.3);
    }
}
