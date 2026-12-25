use crate::{earth::Earth, goo::Face};

/// What a shape's outline is.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    Rect = 0,
    /// An ellipse filling the shape's box.
    Oval = 1,
    /// Filling the shape's box, with its point at the top.
    Triangle = 2,
    /// Any three corners: `x` and `y`, `w` and `h`, and `third`.
    Corners = 3,
    /// A raised frame inside the shape's box, `third[0]` wide, that shades what's inside it.
    Frame = 6,
    /// A goo's body, filling the shape's box. `round` is how far its top leans, and `third` how much of a foot it has.
    Goo = 7,
    /// A smooth sign, such as a heart, filling the shape's box: the one of `SIGNS` that `outer` says.
    Sign = 20,
    /// A straight length of tube across the shape's box. `outer` says which ends are round: 1 the left, 2 the right.
    Tube = 50,
    /// A quarter turn of tube, `round` wide, around the box's top left corner.
    Bend = 51,
    /// Something wet lying on the board, with round corners.
    Pool = 52,
    /// A piece of the game's own painting (what its `art` draws) in the middle two thirds of the shape's box. `color` is the
    /// part of the painting it shows, as left, top, width, and height, and `round` its four sides in threes, from the top
    /// clockwise: 0 for straight, 1 for a tab, and 2 for a hollow.
    Piece = 53,
    /// Darkness over a square of a map. `round` has how dark its top left and top right corners are, and `line` its bottom ones,
    /// each pair as two numbers up to 255 in one.
    Veil = 54,
}

/// The signs there are. The renderer shapes them, by their places here.
pub const SIGNS: [&str; 19] =
    ["drop", "heart", "star", "spade", "club", "diamond", "moon", "leaf", "bolt", "crown", "gem", "cloud", "flower", "shield", "check", "cross", "arrow", "petal", "sun"];

/// One thing to draw, in game units: the view is 1 wide, from the top left.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Shape {
    pub kind: Kind,
    pub x: f32,
    pub y: f32,
    pub w: f32,
    pub h: f32,
    /// How round a rectangle's corners are, in game units.
    pub round: f32,
    /// Clockwise around the middle, in radians.
    pub angle: f32,
    /// The width of an outline, or 0 to fill the shape.
    pub line: f32,
    pub third: [f32; 2],
    /// Which of three corners' sides are the outline's: 1 for the side across from the first corner, 2 the second, 4 the third.
    /// For a sign it's which one, for a goo how see-through in hundredths, and for a tube which ends are round.
    pub outer: u8,
    /// Red, green, blue, and opacity, each 0 to 1.
    pub color: [f32; 4],
    /// Fine detail, such as eyes and lines, drawn without light or shade.
    pub plain: bool,
    /// A hollow in the board, rather than something on it.
    pub sunk: bool,
    /// Earth, with a grain that goes with the ground when it scrolls. This is how far down the ground's top is.
    pub earthy: Option<f32>,
    /// How far the edge fades out, for shadows and glows.
    pub soft: f32,
    /// How far above the board it is, which gives it a longer shadow.
    pub lift: f32,
}

impl Shape {
    /// The shadow it casts, if it has one.
    pub fn shadow(&self) -> Option<Self> {
        // (A tube's pieces share one, which `World::tube` draws first)
        if matches!(self.kind, Kind::Corners | Kind::Frame | Kind::Tube | Kind::Bend | Kind::Veil) || self.sunk || self.soft > 0.0 || self.line > 0.0 || (self.color[3] < 0.95 && self.kind != Kind::Piece) {
            return None;
        }
        // (Square corners are a board's cells, which lie flat side by side)
        let stands = !self.plain && (self.round > 0.0 || self.kind != Kind::Rect);
        let lift = if self.lift > 0.0 {
            self.lift
        } else if matches!(self.kind, Kind::Pool | Kind::Piece) {
            0.003
        } else if stands {
            (self.w.min(self.h) * 0.085).min(0.014)
        } else {
            return None;
        };
        let soft = lift * 1.9 + 0.003;
        if self.kind == Kind::Piece {
            return Some(Self { y: self.y + lift * 0.9, soft, lift: 0.0, ..*self });
        }
        if self.kind == Kind::Goo {
            // Light comes through goo, so its shadow has some of its color.
            let [r, g, b, _] = self.color;
            return Some(Self { y: self.y + lift * 0.9, soft: soft * 1.2, lift: 0.0, plain: true, color: [r * 0.42, g * 0.42, b * 0.42, 0.42], ..*self });
        }
        Some(Self { y: self.y + lift * 1.15, soft, lift: 0.0, plain: true, sunk: false, color: [0.09, 0.05, 0.16, 0.42], ..*self })
    }
}

impl Default for Shape {
    fn default() -> Self {
        Self { kind: Kind::Rect, x: 0.0, y: 0.0, w: 0.0, h: 0.0, round: 0.0, angle: 0.0, line: 0.0, third: [0.0; 2], outer: 7, color: [0.0, 0.0, 0.0, 1.0], plain: false, sunk: false, earthy: None, soft: 0.0, lift: 0.0 }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Align {
    Left,
    Center,
    Right,
}

/// Words to draw. Their widths depend on the font, so the renderer lays them out.
#[derive(Clone, Debug, PartialEq)]
pub struct Text {
    pub text: String,
    /// The middle of the line of text up and down, and its left, middle, or right.
    pub x: f32,
    pub y: f32,
    pub size: f32,
    pub align: Align,
    pub color: [f32; 4],
    /// When above 0, the text wraps to this width, and shrinks to fit this height, around `x` and `y`.
    pub max_w: f32,
    pub max_h: f32,
    /// Turned around its place, in radians.
    pub angle: f32,
}

#[derive(Clone, Debug, PartialEq)]
pub enum Item {
    Shape(Shape),
    Text(Text),
    /// A goo's face, over a body in the same box and color.
    Face(Shape, Face),
    /// Ground made of small squares. One drawing can have one map of it, in two parts.
    Earth(Box<Earth>),
}

/// `#rrggbb` or `#rrggbbaa` as a color.
pub fn color(text: &str) -> Option<[f32; 4]> {
    let hex = text.strip_prefix('#')?;
    if !hex.is_ascii() || (hex.len() != 6 && hex.len() != 8) {
        return None;
    }
    let mut out = [0.0, 0.0, 0.0, 1.0];
    for (i, part) in out.iter_mut().enumerate().take(hex.len() / 2) {
        *part = f32::from(u8::from_str_radix(&hex[i * 2..i * 2 + 2], 16).ok()?) / 255.0;
    }
    Some(out)
}

pub fn hex(color: [f32; 4]) -> String {
    let [r, g, b, a] = color.map(|v| (v.clamp(0.0, 1.0) * 255.0).round() as u8);
    format!("#{r:02x}{g:02x}{b:02x}{a:02x}")
}

/// Which sides of a triangle are an outline's, as `Shape::outer`.
pub fn outer_sides(points: &[[f32; 2]], [a, b, c]: [[f32; 2]; 3]) -> u8 {
    let side = |p: [f32; 2], q: [f32; 2]| (0..points.len()).any(|i| {
        let (m, n) = (points[i], points[(i + 1) % points.len()]);
        (m == p && n == q) || (m == q && n == p)
    });
    u8::from(side(b, c)) | u8::from(side(a, c)) << 1 | u8::from(side(a, b)) << 2
}

/// What of a triangle, drawn with three corners, is inside a box (left, top, right, bottom), as triangles. The sides cut by the
/// box are never an outline's.
pub fn cut_to(shape: &Shape, [left, top, right, bottom]: [f32; 4]) -> Vec<Shape> {
    let corners = [[shape.x, shape.y], [shape.w, shape.h], shape.third];
    // Each corner with whether the side after it is an outline's
    let mut all: Vec<([f32; 2], bool)> = (0..3).map(|i| (corners[i], shape.outer & [4, 1, 2][i] > 0)).collect();
    if corners.iter().all(|c| c[0] >= left && c[0] <= right && c[1] >= top && c[1] <= bottom) { return vec![*shape]; }
    for (axis, edge, way) in [(0, left, 1.0), (0, right, -1.0), (1, top, 1.0), (1, bottom, -1.0)] {
        let within = |c: [f32; 2]| (c[axis] - edge) * way;
        let mut kept = Vec::new();
        for i in 0..all.len() {
            let ((a, outline), (b, _)) = (all[i], all[(i + 1) % all.len()]);
            let (from, to) = (within(a), within(b));
            let across = || { let k = from / (from - to); [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k] };
            if from >= 0.0 { kept.push((a, outline)); }
            if from >= 0.0 && to < 0.0 { kept.push((across(), false)); } else if from < 0.0 && to >= 0.0 { kept.push((across(), outline)); }
        }
        all = kept;
    }
    (1..all.len().max(1) - 1).map(|i| {
        let ([a, b, c], last) = ([all[0].0, all[i].0, all[i + 1].0], i + 2 == all.len());
        let outer = u8::from(all[i].1) | u8::from(last && all[i + 1].1) << 1 | u8::from(i == 1 && all[0].1) << 2;
        Shape { x: a[0], y: a[1], w: b[0], h: b[1], third: c, outer, ..*shape }
    }).collect()
}

/// Cuts a polygon, given by its corners in order, into triangles.
pub fn triangles(points: &[[f32; 2]]) -> Vec<[[f32; 2]; 3]> {
    let cross = |a: [f32; 2], b: [f32; 2], c: [f32; 2]| (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);
    let mut left: Vec<[f32; 2]> = points.to_vec();
    left.dedup();
    if left.len() > 1 && left.first() == left.last() {
        left.pop();
    }
    let area: f32 = (0..left.len()).map(|i| (left[i], left[(i + 1) % left.len()])).map(|(a, b)| a[0] * b[1] - b[0] * a[1]).sum();
    if area < 0.0 {
        left.reverse();
    }
    let mut out = Vec::new();
    while left.len() > 3 {
        let n = left.len();
        let ear = (0..n).find(|&i| {
            let (a, b, c) = (left[(i + n - 1) % n], left[i], left[(i + 1) % n]);
            cross(a, b, c) > 0.0
                && left.iter().all(|&p| p == a || p == b || p == c || cross(a, b, p) < 0.0 || cross(b, c, p) < 0.0 || cross(c, a, p) < 0.0)
        });
        // (An outline that crosses itself has none left at some point, so take any corner rather than give up)
        let i = ear.unwrap_or(0);
        if ear.is_some() {
            out.push([left[(i + n - 1) % n], left[i], left[(i + 1) % n]]);
        }
        left.remove(i);
    }
    if let [a, b, c] = left[..] {
        out.push([a, b, c]);
    }
    out
}
