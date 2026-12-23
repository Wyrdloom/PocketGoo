/// What a shape's outline is.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    Rect = 0,
    /// An ellipse filling the shape's box.
    Oval = 1,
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

/// One thing to draw, in game units: the view is 1 wide and 1 high, from the top left.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Shape {
    pub kind: Kind,
    pub x: f32,
    pub y: f32,
    pub w: f32,
    pub h: f32,
    /// How round a rectangle's corners are, in game units.
    pub round: f32,
    /// Red, green, blue, and opacity, each 0 to 1.
    pub color: [f32; 4],
    /// Fine detail, such as eyes and lines, which art styles leave plain.
    pub plain: bool,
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
