//! Shows the parts of a game's view side by side, where there's room beside it: in full screen on a phone held sideways, a
//! board with its buttons below it would be small in the middle.
//!
//! A script says what its parts are in `sideways()`, as `[[x, y, w, h], ...]`: the board first, which is made as large as the
//! screen allows, then what goes beside it, from the top down. The script draws and is pressed as ever, all in its own view.
//! What it draws is moved and grown with the part its middle is in, and a touch is taken back the same way. What a finger carries
//! (`hold_card`, and what's drawn after `carried(true)`) goes with the part the finger is over, and cards on their way go
//! straight across the screen, whichever parts they come from and go to.
//!
//! A 3D scene stays where the camera has it. For a scene to show in a part of its own, the script gives a part past the view's
//! end, such as `[0, 9, 1, 0.6]`, where it draws nothing, and moves the camera by `shown_part`, which says where that shows.
//! `on_screen` and `on_ground` go by the parts, so what's found with them is drawn and pressed in its place.

use crate::shape::{Item, Kind, Shape};

/// How much larger the board has to get for the parts to be moved at all.
const WORTH: f32 = 1.1;
/// The most that what's beside the board grows.
const MOST_BESIDE: f32 = 1.7;
/// Room around the board and between the parts.
const GAP: f32 = 0.03;

/// A part of the view, and where it shows: `size` times as large, from `to`.
#[derive(Clone, Copy, Debug, PartialEq)]
struct Part {
    from: [f32; 4],
    to: [f32; 2],
    size: f32,
}

impl Part {
    fn out(&self, [x, y]: [f32; 2]) -> [f32; 2] {
        [self.to[0] + (x - self.from[0]) * self.size, self.to[1] + (y - self.from[1]) * self.size]
    }

    fn back(&self, [x, y]: [f32; 2]) -> [f32; 2] {
        [self.from[0] + (x - self.to[0]) / self.size, self.from[1] + (y - self.to[1]) / self.size]
    }

    fn shown(&self) -> [f32; 4] {
        [self.to[0], self.to[1], self.from[2] * self.size, self.from[3] * self.size]
    }
}

fn away([x, y, w, h]: [f32; 4], [px, py]: [f32; 2]) -> f32 {
    (x - px).max(px - x - w).max(0.0).hypot((y - py).max(py - y - h).max(0.0))
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Fold {
    parts: Vec<Part>,
}

impl Fold {
    /// Sets the parts side by side in a view `high` tall with `beside` more to each side of it. Nothing when that wouldn't make
    /// the board larger.
    pub fn new(parts: &[[f32; 4]], beside: f32, high: f32) -> Option<Self> {
        let (board, rest) = parts.split_first()?;
        if rest.is_empty() || parts.iter().any(|p| p[2] <= 0.0 || p[3] <= 0.0) {
            return None;
        }
        let across = 1.0 + beside * 2.0 - GAP * 3.0;
        let widest = rest.iter().fold(0.0_f32, |w, p| w.max(p[2]));
        let fits = |grown: f32| ((high - GAP) / board[3]).min((across - widest * grown) / board[2]);
        // (What's pressed is never smaller than it was, and grows too when the board can spare the room)
        let size = [(1.25, 1.35), (1.1, 1.25), (1.0, WORTH)].into_iter().find_map(|(grown, least)| Some(fits(grown)).filter(|size| *size >= least))?;
        let column = across - board[2] * size;
        let room = high - GAP * (rest.len() + 1) as f32;
        let sized = |most: f32| -> Vec<f32> { rest.iter().map(|p| (column / p[2]).min(most)).collect() };
        let tall = |sizes: &[f32]| rest.iter().zip(sizes).map(|(p, size)| p[3] * size).sum::<f32>();
        let sizes = (0..=14).map(|i| sized(MOST_BESIDE - i as f32 * 0.05)).find(|sizes| tall(sizes) <= room)?;
        let wide = rest.iter().zip(&sizes).fold(0.0_f32, |w, (p, size)| w.max(p[2] * size));
        let left = 0.5 - (board[2] * size + GAP + wide) / 2.0;
        let mut all = vec![Part { from: *board, to: [left, (high - board[3] * size) / 2.0], size }];
        let between = ((high - tall(&sizes)) / (rest.len() + 1) as f32).min(GAP * 2.0);
        let mut y = (high - tall(&sizes) - between * (rest.len() - 1) as f32) / 2.0;
        for (from, size) in rest.iter().zip(sizes) {
            all.push(Part { from: *from, to: [left + board[2] * all[0].size + GAP + (wide - from[2] * size) / 2.0, y], size });
            y += from[3] * size + between;
        }
        Some(Self { parts: all })
    }

    /// Which part a place in the view belongs to.
    pub fn part_at(&self, at: [f32; 2]) -> usize {
        self.nearest(|part| away(part.from, at))
    }

    fn nearest(&self, far: impl Fn(&Part) -> f32) -> usize {
        (0..self.parts.len()).min_by(|&a, &b| far(&self.parts[a]).total_cmp(&far(&self.parts[b]))).unwrap_or(0)
    }

    /// Where a box of the view shows.
    pub fn out(&self, [x, y, w, h]: [f32; 4]) -> [f32; 4] {
        let part = self.parts[self.part_at([x + w / 2.0, y + h / 2.0])];
        let [left, top] = part.out([x, y]);
        [left, top, w * part.size, h * part.size]
    }

    /// Where a place on one of the parts shows.
    pub fn out_of(&self, part: usize, at: [f32; 2]) -> [f32; 2] {
        self.parts.get(part).map_or(at, |own| own.out(at))
    }

    /// The same for a box, which grows with its part.
    pub fn box_of(&self, part: usize, [x, y, w, h]: [f32; 4]) -> [f32; 4] {
        let size = self.parts.get(part).map_or(1.0, |own| own.size);
        let [left, top] = self.out_of(part, [x, y]);
        [left, top, w * size, h * size]
    }

    /// Where a part shows.
    pub fn shown(&self, part: usize) -> Option<[f32; 4]> {
        self.parts.get(part).map(Part::shown)
    }

    /// Which part a finger comes down on.
    pub fn part_under(&self, at: [f32; 2]) -> usize {
        self.nearest(|part| away(part.shown(), at))
    }

    /// Where a place on the screen is in the view, going by one of the parts, even past its sides.
    pub fn past(&self, part: usize, at: [f32; 2]) -> [f32; 2] {
        self.parts.get(part).map_or(at, |own| own.back(at))
    }

    /// Where a finger that came down on `part` is in the view. Past that part's own sides, it's never on another one.
    pub fn back(&self, part: usize, at: [f32; 2]) -> [f32; 2] {
        let Some(own) = self.parts.get(part) else { return at };
        let there = self.past(part, at);
        if self.parts.iter().enumerate().any(|(i, other)| i != part && away(other.from, there) <= 0.0) && away(own.from, there) > 0.0 { [-9.0, -9.0] } else { there }
    }

    /// Moves what was drawn to where it shows. What's as large as the view, such as a background, stays. `own` are runs of
    /// things, by where they begin and end, that all go with one part, or with none when they're in their places already.
    pub fn items(&self, items: &mut [Item], high: f32, own: &[(usize, usize, Option<usize>)]) {
        let mut own = own.iter().peekable();
        for (i, item) in items.iter_mut().enumerate() {
            while own.next_if(|run| run.1 <= i).is_some() {}
            let run = own.peek().filter(|run| run.0 <= i).map(|run| run.2);
            if run == Some(None) {
                continue;
            }
            let part_at = |at: [f32; 2]| self.parts[run.flatten().unwrap_or_else(|| self.part_at(at)).min(self.parts.len() - 1)];
            match item {
                Item::Shape(shape) => {
                    let middle = middle(shape);
                    if shape.kind != Kind::Corners && (shape.w > 1.2 || shape.h > high * 1.05) {
                        continue;
                    }
                    part_at(middle).shape(shape);
                }
                Item::Face(shape, _) => part_at(middle(shape)).shape(shape),
                Item::Text(text) => {
                    let part = part_at([text.x, text.y]);
                    [text.x, text.y] = part.out([text.x, text.y]);
                    for size in [&mut text.size, &mut text.max_w, &mut text.max_h] {
                        *size *= part.size;
                    }
                }
                Item::Earth(_) => {}
            }
        }
    }
}

fn middle(shape: &Shape) -> [f32; 2] {
    if shape.kind == Kind::Corners {
        return [(shape.x + shape.w + shape.third[0]) / 3.0, (shape.y + shape.h + shape.third[1]) / 3.0];
    }
    [shape.x + shape.w / 2.0, shape.y + shape.h / 2.0]
}

impl Part {
    fn shape(&self, shape: &mut Shape) {
        [shape.x, shape.y] = self.out([shape.x, shape.y]);
        if shape.kind == Kind::Corners {
            [shape.w, shape.h] = self.out([shape.w, shape.h]);
            shape.third = self.out(shape.third);
        } else {
            (shape.w, shape.h) = (shape.w * self.size, shape.h * self.size);
        }
        if shape.kind == Kind::Frame {
            shape.third[0] *= self.size;
        }
        // (For the others, these aren't lengths: how far a goo leans, a jigsaw piece's sides, and how dark a corner is)
        if !matches!(shape.kind, Kind::Goo | Kind::Piece | Kind::Veil) {
            shape.round *= self.size;
        }
        if shape.kind != Kind::Veil {
            shape.line *= self.size;
        }
        shape.soft *= self.size;
        shape.lift *= self.size;
        if let Some(top) = &mut shape.earthy {
            *top = self.out([0.0, *top])[1];
        }
    }
}
