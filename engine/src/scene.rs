//! Solid things and the camera that looks at them, for 2.5D and 3D games. X goes right, Y up, and Z towards the player.

use crate::goo::Face;

pub type Point = [f32; 3];

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Form {
    /// A box, with rounded edges.
    Block = 0,
    /// A ball, or an egg when its sides differ.
    Ball = 1,
    /// Round from above, such as a coin, a post, or (with a narrow top) a cone.
    Can = 2,
    /// A goo's body, from its foot to its top.
    Goo = 3,
}

/// One solid thing, around its middle.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Solid {
    pub form: Form,
    pub at: Point,
    pub size: Point,
    /// How round its edges are.
    pub round: f32,
    /// How wide a can's top is beside its bottom.
    pub top: f32,
    /// In radians: `turn` about the upright axis, then `tilt` towards the player, and `roll` clockwise.
    pub turn: f32,
    pub tilt: f32,
    pub roll: f32,
    pub color: [f32; 4],
    /// How far a goo's top leans to its right and front, and its face.
    pub lean: [f32; 2],
    pub face: Option<Face>,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Camera {
    pub from: Point,
    pub to: Point,
    /// How much it sees across, in degrees. 0 for 2.5D, where far things look as big as near ones.
    pub angle: f32,
    /// How much of the scene fits across the view in 2.5D.
    pub wide: f32,
}

pub fn sub(a: Point, b: Point) -> Point {
    std::array::from_fn(|i| a[i] - b[i])
}
pub(crate) fn dot(a: Point, b: Point) -> f32 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}
pub fn cross(a: Point, b: Point) -> Point {
    [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
}
pub fn unit(a: Point) -> Point {
    let long = dot(a, a).sqrt().max(1e-6);
    a.map(|v| v / long)
}

impl Camera {
    /// Right, up, and forward.
    pub fn axes(&self) -> [Point; 3] {
        let ahead = unit(sub(self.to, self.from));
        // (Straight down has no level side to it, so keep X going right)
        let right = if ahead[0].hypot(ahead[2]) < 0.001 { [1.0, 0.0, 0.0] } else { unit(cross(ahead, [0.0, 1.0, 0.0])) };
        [right, cross(right, ahead), ahead]
    }

    /// How much of the scene is seen across, one away from the camera.
    fn spread(&self) -> f32 {
        if self.angle > 0.0 { 2.0 * (self.angle.to_radians() / 2.0).tan() } else { self.wide }
    }

    /// Where a point is in the view, whose width is 1, and how far ahead it is.
    pub fn place(&self, point: Point, height: f32) -> Option<[f32; 3]> {
        let [right, up, ahead] = self.axes();
        let away = sub(point, self.from);
        let far = dot(away, ahead);
        let scale = if self.angle > 0.0 { self.spread() * far } else { self.spread() };
        if scale <= 0.0001 {
            return None;
        }
        Some([0.5 + dot(away, right) / scale, height / 2.0 - dot(away, up) / scale, far])
    }

    /// The point `level` high that's seen at a place in the view, unless that's the sky.
    pub fn ground(&self, x: f32, y: f32, height: f32, level: f32) -> Option<Point> {
        let [right, up, ahead] = self.axes();
        let (dx, dy) = ((x - 0.5) * self.spread(), (height / 2.0 - y) * self.spread());
        let side = |i: usize| right[i] * dx + up[i] * dy;
        let (from, way): (Point, Point) = if self.angle > 0.0 {
            (self.from, std::array::from_fn(|i| ahead[i] + side(i)))
        } else {
            (std::array::from_fn(|i| self.from[i] + side(i)), ahead)
        };
        let far = (level - from[1]) / way[1];
        (far.is_finite() && far > 0.0).then(|| std::array::from_fn(|i| from[i] + way[i] * far))
    }

    /// Turns the scene into what's in view, for the graphics card, column by column.
    pub fn matrix(&self, height: f32) -> [f32; 16] {
        let [r, u, f] = self.axes();
        let ahead = dot(sub(self.to, self.from), f);
        let far = ahead * 6.0;
        let near = ahead * 0.02;
        let (sx, sy) = (2.0 / self.spread(), 2.0 / (self.spread() * height));
        let e = self.from;
        let (rx, uy, fz) = (-dot(r, e), -dot(u, e), -dot(f, e));
        if self.angle > 0.0 {
            let (a, b) = ((far + near) / (far - near), -2.0 * far * near / (far - near));
            [r[0] * sx, u[0] * sy, f[0] * a, f[0], r[1] * sx, u[1] * sy, f[1] * a, f[1], r[2] * sx, u[2] * sy, f[2] * a, f[2], rx * sx, uy * sy, fz * a + b, fz]
        } else {
            // (Nothing can be behind this camera, so it starts seeing well behind itself)
            let a = 1.0 / far;
            [r[0] * sx, u[0] * sy, f[0] * a, 0.0, r[1] * sx, u[1] * sy, f[1] * a, 0.0, r[2] * sx, u[2] * sy, f[2] * a, 0.0, rx * sx, uy * sy, fz * a, 1.0]
        }
    }
}

/// Everything solid in one drawing, and the camera on it.
#[derive(Clone, Debug, PartialEq)]
pub struct Scene {
    pub camera: Camera,
    pub solids: Vec<Solid>,
}
