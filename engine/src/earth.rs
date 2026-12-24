//! Ground seen from the side, made of small squares a script can dig out and fill in. The renderer draws it as one smooth
//! piece, so a whole hill with its caves costs the same as a button.

/// How many squares a map can have each way.
pub const MOST: usize = 100;
/// How many lamps light it.
pub const LAMPS: usize = 8;
/// How many layers of other colors can lie in it.
pub const LAYERS: usize = 4;
/// What grows along its upper edges, by its place here.
pub const TOPS: [&str; 4] = ["none", "grass", "snow", "moss"];
/// How many squares from an edge the texture can tell apart.
const REACH: f32 = 12.0;

/// What a square is made of. Any other number is open air.
pub const SOIL: i8 = 1;
pub const STONE: i8 = 2;
pub const GOO: i8 = 3;
/// Dug out: open, with the back of the cave behind it. So is anything else below 0.
pub const DUG: i8 = -1;

/// Which part of it to draw, so that things can go between its back and its front.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Part {
    Both = 0,
    Back = 1,
    Front = 2,
}

/// A layer of the ground with colors of its own, from a row of squares down to the next layer.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Layer {
    pub from: f32,
    pub soil: [f32; 4],
    pub wall: [f32; 4],
    pub top: [f32; 4],
}

#[derive(Clone, Debug, PartialEq)]
pub struct Earth {
    /// Its top left corner, and how large a square is.
    pub at: [f32; 2],
    pub size: f32,
    pub cols: usize,
    pub cells: Vec<i8>,
    pub part: Part,
    pub soil: [f32; 4],
    pub top: [f32; 4],
    pub stone: [f32; 4],
    pub goo: [f32; 4],
    pub wall: [f32; 4],
    pub light: [f32; 4],
    /// Its place in `TOPS`.
    pub grows: usize,
    /// How dark it is away from the lamps, from 0 to 1, or up to 1.5 for no light at all.
    pub dark: f32,
    /// Each lamp's place and how far it shines.
    pub lamps: Vec<[f32; 3]>,
    /// Where the ground changes on the way down, from the top.
    pub layers: Vec<Layer>,
}

impl Earth {
    pub fn rows(&self) -> usize {
        self.cells.len() / self.cols.max(1)
    }

    /// What the renderer reads, four numbers to a square: how solid it is, how far it is from the nearest edge (128 at the
    /// edge, more inside), and whether it's stone and goo. Under that, as many rows again, with whether there's a wall behind.
    pub fn texture(&self) -> Vec<u8> {
        let (rows, cols) = (self.rows(), self.cols);
        let solid: Vec<bool> = self.cells.iter().map(|c| matches!(*c, SOIL | STONE | GOO)).collect();
        // How far each square is from the nearest of the other sort, passing over the map forward and then back
        let mut far = vec![REACH; solid.len()];
        const NEAR: [(isize, isize, f32); 4] = [(-1, 0, 1.0), (0, -1, 1.0), (-1, -1, 1.414), (-1, 1, 1.414)];
        for turn in [1_isize, -1] {
            for n in 0..solid.len() {
                let i = if turn > 0 { n } else { solid.len() - 1 - n };
                let (r, c) = ((i / cols) as isize, (i % cols) as isize);
                for (down, right, step) in NEAR {
                    let (r, c) = (r + down * turn, c + right * turn);
                    if (0..rows as isize).contains(&r) && (0..cols as isize).contains(&c) {
                        let j = r as usize * cols + c as usize;
                        far[i] = far[i].min(if solid[j] == solid[i] { far[j] + step } else { step * 0.5 });
                    }
                }
            }
        }
        let mut out = Vec::with_capacity(solid.len() * 8);
        for (i, cell) in self.cells.iter().enumerate() {
            let depth = far[i] / REACH * if solid[i] { 127.0 } else { -127.0 };
            out.extend([if solid[i] { 255 } else { 0 }, (128.0 + depth) as u8, if *cell == STONE { 255 } else { 0 }, if *cell == GOO { 255 } else { 0 }]);
        }
        for cell in &self.cells {
            out.extend([if solid_or_dug(*cell) { 255 } else { 0 }, 0, 0, 0]);
        }
        out
    }
}

fn solid_or_dug(cell: i8) -> bool {
    cell < 0 || matches!(cell, SOIL | STONE | GOO)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_texture_tells_ground_from_air_and_how_deep_it_is() {
        let clear = [0.0; 4];
        let mut cells = vec![0; 25];
        cells[10..25].fill(SOIL);
        cells[12] = DUG;
        cells[24] = STONE;
        let earth = Earth { at: [0.0; 2], size: 0.1, cols: 5, cells, part: Part::Both, soil: clear, top: clear, stone: clear, goo: clear, wall: clear, light: clear, grows: 1, dark: 0.0, lamps: vec![], layers: vec![] };
        let texture = earth.texture();
        assert_eq!(texture.len(), 5 * 5 * 8);
        let at = |row: usize, col: usize| &texture[(row * 5 + col) * 4..][..4];
        assert_eq!((at(0, 0)[0], at(3, 0)[0], at(2, 2)[0]), (0, 255, 0));
        // Deeper ground is further from the edge, and air is on the other side of it
        assert!(at(4, 0)[1] > at(3, 0)[1] && at(3, 0)[1] > at(2, 0)[1] && at(2, 0)[1] > 128 && at(1, 0)[1] < 128 && at(0, 0)[1] < at(1, 0)[1]);
        assert_eq!((at(4, 4)[2], at(4, 3)[2]), (255, 0));
        // Only what was dug out has a wall behind it
        assert_eq!((at(5 + 2, 2)[0], at(5 + 1, 2)[0]), (255, 0));
    }
}
