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
}

/// How the whole game is drawn. A game picks one, and never writes shaders.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Default)]
pub enum Style {
    #[default]
    Flat = 0,
    Cartoon = 1,
    Watercolor = 2,
    Pencil = 3,
}

impl Style {
    pub fn named(name: &str) -> Option<Self> {
        Some(match name {
            "flat" => Self::Flat,
            "cartoon" => Self::Cartoon,
            "watercolor" => Self::Watercolor,
            "pencil" => Self::Pencil,
            _ => return None,
        })
    }
}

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
    /// Red, green, blue, and opacity, each 0 to 1.
    pub color: [f32; 4],
    /// Fine detail, such as eyes and lines, which art styles leave plain.
    pub plain: bool,
}

impl Default for Shape {
    fn default() -> Self {
        Self { kind: Kind::Rect, x: 0.0, y: 0.0, w: 0.0, h: 0.0, round: 0.0, angle: 0.0, line: 0.0, third: [0.0; 2], color: [0.0, 0.0, 0.0, 1.0], plain: false }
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
}

#[derive(Clone, Debug, PartialEq)]
pub enum Item {
    Shape(Shape),
    Text(Text),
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
