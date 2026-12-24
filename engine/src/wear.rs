//! Things a solid goo can wear. Each is made of solid pieces placed on a goo 1 wide and 1 high that stands at 0 and looks
//! towards the player, and they stretch, lean, and turn with it.

use crate::scene::{Form, Look, Point, Solid};

/// Everything there is to wear, and where it goes. Two things in one place would cover each other.
pub const WEARS: [(&str, &str); 46] = [
    ("party_hat", "head"), ("top_hat", "head"), ("crown", "head"), ("straw_hat", "head"), ("wizard_hat", "head"), ("beanie", "head"), ("chef_hat", "head"),
    ("bow", "head"), ("flowers", "head"), ("halo", "head"), ("horns", "head"), ("headphones", "head"), ("sprout", "head"), ("helmet", "head"),
    ("glasses", "face"), ("sunglasses", "face"), ("monocle", "face"), ("moustache", "face"),
    ("bunny_ears", "ears"), ("cat_ears", "ears"), ("bear_ears", "ears"), ("floppy_ears", "ears"), ("fox_ears", "ears"), ("antennae", "ears"), ("antlers", "ears"), ("unicorn_horn", "ears"),
    ("scarf", "neck"), ("bow_tie", "neck"),
    ("wings", "back"), ("bat_wings", "back"), ("butterfly_wings", "back"), ("spikes", "back"), ("shell", "back"), ("cape", "back"), ("backpack", "back"),
    ("puff_tail", "tail"), ("lizard_tail", "tail"), ("fox_tail", "tail"), ("curly_tail", "tail"), ("fish_tail", "tail"),
    ("sword", "hand"), ("wand", "hand"), ("shield", "hand"), ("balloon", "hand"), ("flower", "hand"), ("pickaxe", "hand"),
];

/// One piece of something worn.
#[derive(Clone, Copy, Debug)]
pub struct Bit {
    pub form: Form,
    pub at: Point,
    pub size: Point,
    /// Turn, tilt, and roll in degrees, as a solid's.
    pub turn: Point,
    pub round: f32,
    pub top: f32,
    /// None for the color the script chose, or the thing's own.
    pub color: Option<[f32; 4]>,
    pub look: Look,
}

const fn rgb(hex: u32) -> Option<[f32; 4]> {
    Some([(hex >> 16 & 255) as f32 / 255.0, (hex >> 8 & 255) as f32 / 255.0, (hex & 255) as f32 / 255.0, 1.0])
}

fn bit(form: Form, at: Point, size: Point) -> Bit {
    Bit { form, at, size, turn: [0.0; 3], round: 0.0, top: 1.0, color: None, look: Look::Plain }
}

impl Bit {
    fn turned(self, turn: f32, tilt: f32, roll: f32) -> Self {
        Self { turn: [turn, tilt, roll], ..self }
    }
    fn round(self, round: f32) -> Self {
        Self { round, ..self }
    }
    fn top(self, top: f32) -> Self {
        Self { top, ..self }
    }
    fn is(self, hex: u32) -> Self {
        Self { color: rgb(hex), ..self }
    }
    fn looks(self, look: Look) -> Self {
        Self { look, ..self }
    }
}

/// The pieces of something worn, and the color it has when the script doesn't choose one. `flap` is how far wings are
/// raised, in degrees.
pub fn bits(name: &str, flap: f32) -> Option<(Vec<Bit>, [f32; 4])> {
    use Form::{Ball, Block, Can, Star};
    let both = |make: &dyn Fn(f32) -> Vec<Bit>| [make(-1.0), make(1.0)].concat();
    // Pieces in a ring around the head: how many, how far out, how high, and each one's own.
    let around = |count: usize, far: f32, make: &dyn Fn(usize, Point, f32) -> Bit| -> Vec<Bit> {
        (0..count).map(|i| {
            let angle = std::f32::consts::TAU * i as f32 / count as f32;
            make(i, [angle.sin() * far, 0.0, angle.cos() * far], angle.to_degrees())
        }).collect()
    };
    let (bits, own) = match name {
        "party_hat" => (
            vec![
                bit(Can, [0.0, 1.13, 0.0], [0.4, 0.5, 0.4]).top(0.06),
                bit(Can, [0.0, 1.05, 0.0], [0.345, 0.07, 0.345]).top(0.88).is(0xffffff),
                bit(Can, [0.0, 1.21, 0.0], [0.215, 0.06, 0.215]).top(0.82).is(0xffffff),
                bit(Ball, [0.0, 1.38, 0.0], [0.13; 3]).is(0xffd83d),
            ],
            0xff5c8a,
        ),
        "top_hat" => (
            vec![
                bit(Can, [0.0, 0.91, 0.0], [0.72, 0.05, 0.72]).round(0.02),
                bit(Can, [0.0, 1.12, 0.0], [0.43, 0.42, 0.43]).top(1.12).round(0.02),
                bit(Can, [0.0, 0.98, 0.0], [0.45, 0.09, 0.45]).is(0xd8344a),
            ],
            0x3b3550,
        ),
        "crown" => {
            let mut all = vec![bit(Can, [0.0, 0.93, 0.0], [0.52, 0.14, 0.52]).top(1.08).round(0.02)];
            all.extend(around(8, 0.26, &|_, [x, _, z], turn| bit(Can, [x, 1.07, z], [0.13, 0.2, 0.08]).top(0.05).turned(turn, 0.0, 0.0)));
            all.extend(around(8, 0.265, &|i, [x, _, z], _| bit(Ball, [x, 0.94, z], [0.07; 3]).is([0xe2344f, 0x3d8bff][i % 2]).looks(Look::Jelly)));
            (all, 0xffc928)
        }
        "straw_hat" => (
            vec![
                bit(Can, [0.0, 0.88, 0.0], [1.06, 0.05, 1.06]).top(0.9).round(0.02).looks(Look::Wood),
                bit(Ball, [0.0, 0.92, 0.0], [0.6, 0.52, 0.6]).looks(Look::Wood),
                bit(Can, [0.0, 0.94, 0.0], [0.61, 0.07, 0.61]).is(0xcf4b3a),
            ],
            0xf0cd74,
        ),
        "wizard_hat" => (
            vec![
                bit(Can, [0.0, 0.88, 0.0], [0.94, 0.05, 0.94]).round(0.02),
                bit(Can, [0.0, 1.1, 0.0], [0.5, 0.42, 0.5]).top(0.55),
                bit(Can, [0.05, 1.41, 0.0], [0.28, 0.3, 0.28]).top(0.12).turned(0.0, 0.0, 18.0),
                bit(Can, [0.0, 0.95, 0.0], [0.5, 0.08, 0.5]).is(0xffc928),
                bit(Star, [0.0, 1.13, 0.21], [0.16, 0.16, 0.06]).turned(0.0, -14.0, 0.0).is(0xffe27a).looks(Look::Glow),
            ],
            0x5a48c8,
        ),
        "beanie" => (
            vec![
                bit(Ball, [0.0, 0.9, 0.0], [0.62, 0.5, 0.62]),
                bit(Can, [0.0, 0.86, 0.0], [0.67, 0.13, 0.67]).round(0.05).is(0xffffff),
                bit(Ball, [0.0, 1.17, 0.0], [0.18; 3]).is(0xffffff),
            ],
            0x35a7e0,
        ),
        "chef_hat" => {
            let mut all = vec![bit(Can, [0.0, 0.98, 0.0], [0.5, 0.24, 0.5]).round(0.02), bit(Ball, [0.0, 1.2, 0.0], [0.48, 0.34, 0.48])];
            all.extend(around(6, 0.2, &|_, [x, _, z], _| bit(Ball, [x, 1.16, z], [0.3, 0.28, 0.3])));
            (all, 0xffffff)
        }
        "bow" => {
            let mut all = both(&|side| vec![bit(Can, [side * 0.17, 1.02, 0.1], [0.13, 0.24, 0.12]).top(2.2).round(0.03).turned(0.0, 0.0, side * 90.0)]);
            all.push(bit(Ball, [0.0, 1.02, 0.12], [0.14; 3]));
            (all, 0xff4f8b)
        }
        "flowers" => {
            let mut all = vec![bit(Can, [0.0, 0.88, 0.0], [0.58, 0.05, 0.58]).round(0.02).is(0x4f9a3f)];
            for (i, flower) in around(8, 0.29, &|i, [x, _, z], _| bit(Ball, [x, 0.89, z], [0.17, 0.15, 0.17]).is([0xff7eb0, 0xffffff, 0xffb13d, 0xb58cff][i % 4])).into_iter().enumerate() {
                let [x, y, z] = flower.at;
                all.push(if i == 0 { Bit { color: None, ..flower } } else { flower });
                all.push(bit(Ball, [x * 1.24, y + 0.01, z * 1.24], [0.075; 3]).is(0xffdf4d));
            }
            (all, 0xff7eb0)
        }
        "halo" => (around(14, 0.26, &|_, [x, _, z], turn| bit(Can, [x, 1.24, z], [0.055, 0.135, 0.055]).turned(turn, 0.0, 90.0).looks(Look::Glow)), 0xffe27a),
        "horns" => (
            both(&|side| {
                vec![
                    bit(Can, [side * 0.22, 0.98, 0.05], [0.16, 0.18, 0.16]).top(0.75).turned(0.0, 0.0, side * 28.0),
                    bit(Can, [side * 0.29, 1.12, 0.05], [0.12, 0.17, 0.12]).top(0.1).turned(0.0, 0.0, side * 8.0),
                ]
            }),
            0xd8344a,
        ),
        "headphones" => {
            let mut all: Vec<Bit> = (0..9).map(|i| {
                let angle = (i as f32 / 8.0 - 0.5) * std::f32::consts::PI;
                bit(Can, [angle.sin() * 0.45, 0.6 + angle.cos() * 0.46, 0.0], [0.07, 0.2, 0.07]).turned(0.0, 0.0, angle.to_degrees() + 90.0).is(0x3b3550)
            }).collect();
            all.extend(both(&|side| vec![bit(Can, [side * 0.46, 0.55, 0.0], [0.27, 0.12, 0.27]).round(0.04).turned(0.0, 0.0, 90.0)]));
            (all, 0x35c9a5)
        }
        "sprout" => {
            let mut all = vec![bit(Can, [0.0, 1.06, 0.0], [0.05, 0.2, 0.05]).is(0x4f9a3f)];
            all.extend(both(&|side| vec![bit(Ball, [side * 0.12, 1.18, 0.0], [0.25, 0.07, 0.15]).turned(0.0, 0.0, side * -24.0)]));
            (all, 0x7ccf4a)
        }
        // (A miner's, with a lamp)
        "helmet" => (
            vec![
                bit(Ball, [0.0, 0.86, 0.0], [0.74, 0.6, 0.74]),
                bit(Can, [0.0, 0.87, 0.05], [0.86, 0.05, 0.9]).round(0.02),
                bit(Block, [0.0, 1.0, 0.0], [0.1, 0.36, 0.7]).round(0.04),
                bit(Can, [0.0, 1.0, 0.36], [0.2, 0.09, 0.2]).round(0.02).turned(0.0, 80.0, 0.0).is(0x6b7288),
                bit(Can, [0.0, 1.0, 0.4], [0.14, 0.06, 0.14]).turned(0.0, 80.0, 0.0).is(0xffefb0).looks(Look::Glow),
            ],
            0xffc21f,
        ),
        "glasses" | "sunglasses" => {
            let dark = name == "sunglasses";
            let mut all = both(&|side| {
                let mut eye = vec![bit(Can, [side * 0.115, 0.72, 0.375], [0.215, 0.03, 0.215]).round(0.01).turned(side * 14.0, 80.0, 0.0)];
                if dark {
                    eye.push(bit(Can, [side * 0.116, 0.722, 0.385], [0.175, 0.03, 0.175]).turned(side * 14.0, 80.0, 0.0).is(0x272338));
                } else {
                    // (A ring of rods, so its eyes show through)
                    eye = (0..12).map(|i| {
                        let angle = std::f32::consts::TAU * i as f32 / 12.0;
                        bit(Can, [side * 0.115 + angle.sin() * 0.105, 0.72 + angle.cos() * 0.105, 0.385 - angle.sin() * side * 0.03], [0.03, 0.075, 0.03]).turned(0.0, 0.0, angle.to_degrees() + 90.0)
                    }).collect();
                }
                eye.push(bit(Can, [side * 0.31, 0.73, 0.2], [0.03, 0.34, 0.03]).turned(side * -30.0, 90.0, 0.0));
                eye
            });
            all.push(bit(Can, [0.0, 0.74, 0.4], [0.03, 0.05, 0.03]).turned(0.0, 0.0, 90.0));
            (all, if dark { 0x272338 } else { 0x3a4a78 })
        }
        "monocle" => {
            let mut all: Vec<Bit> = (0..12).map(|i| {
                let angle = std::f32::consts::TAU * i as f32 / 12.0;
                bit(Can, [0.115 + angle.sin() * 0.11, 0.72 + angle.cos() * 0.11, 0.385 - angle.sin() * 0.03], [0.034, 0.078, 0.034]).turned(0.0, 0.0, angle.to_degrees() + 90.0)
            }).collect();
            all.extend((0..5).map(|i| bit(Ball, [0.225 + i as f32 * 0.012, 0.66 - i as f32 * 0.06, 0.37], [0.03; 3])));
            (all, 0xffc928)
        }
        "moustache" => (both(&|side| vec![bit(Ball, [side * 0.075, 0.585, 0.42], [0.19, 0.09, 0.09]).turned(side * 12.0, 0.0, side * 14.0), bit(Ball, [side * 0.17, 0.595, 0.405], [0.12, 0.06, 0.06]).turned(0.0, 0.0, side * -28.0)]), 0x5b3a26),
        "scarf" => (
            vec![
                bit(Can, [0.0, 0.36, 0.0], [1.04, 0.15, 1.04]).round(0.07),
                bit(Block, [0.24, 0.2, 0.5], [0.16, 0.3, 0.07]).round(0.03).turned(18.0, -8.0, 0.0),
                bit(Block, [0.24, 0.07, 0.525], [0.17, 0.05, 0.075]).round(0.02).turned(18.0, -8.0, 0.0).is(0xffffff),
            ],
            0xe2404f,
        ),
        "bow_tie" => {
            let mut all = both(&|side| vec![bit(Can, [side * 0.11, 0.42, 0.455], [0.08, 0.17, 0.07]).top(2.0).round(0.02).turned(0.0, 0.0, side * 90.0)]);
            all.push(bit(Ball, [0.0, 0.42, 0.465], [0.09; 3]));
            (all, 0x3d6bff)
        }
        "wings" => (
            both(&|side| {
                (0..4).map(|i| {
                    let i = i as f32;
                    bit(Ball, [side * (0.5 + i * 0.05), 0.72 - i * 0.13 + flap * 0.003 * (4.0 - i), -0.32], [0.62 - i * 0.1, 0.18, 0.09]).turned(side * -16.0, 0.0, side * (-38.0 + i * 20.0 - flap))
                }).collect()
            }),
            0xffffff,
        ),
        "bat_wings" => (
            both(&|side| {
                (0..3).map(|i| {
                    let i = i as f32;
                    bit(Can, [side * (0.52 + i * 0.03), 0.78 - i * 0.16, -0.32], [0.3, 0.6 - i * 0.1, 0.05]).top(0.05).turned(side * -14.0, 0.0, side * (52.0 + i * 24.0 - flap))
                }).collect()
            }),
            0x6b4bb0,
        ),
        // Ears stand behind where horns do, so a creature can have both
        "bunny_ears" => (
            both(&|side| vec![bit(Ball, [side * 0.21, 1.2, -0.1], [0.2, 0.66, 0.14]).turned(0.0, 0.0, side * 13.0), bit(Ball, [side * 0.212, 1.2, -0.055], [0.105, 0.48, 0.09]).turned(0.0, 0.0, side * 13.0).is(0xffb7c9)]),
            0xf7f1ff,
        ),
        "cat_ears" => (
            both(&|side| vec![bit(Can, [side * 0.28, 0.99, -0.06], [0.3, 0.34, 0.17]).top(0.05).turned(0.0, 0.0, side * 26.0), bit(Can, [side * 0.277, 0.975, -0.01], [0.17, 0.22, 0.13]).top(0.05).turned(0.0, 0.0, side * 26.0).is(0xffb7c9)]),
            0xffa94d,
        ),
        "bear_ears" => (both(&|side| vec![bit(Ball, [side * 0.32, 0.95, -0.05], [0.29, 0.29, 0.18]), bit(Ball, [side * 0.315, 0.945, 0.01], [0.17, 0.17, 0.13]).is(0xffd9b0)]), 0xb87a45),
        "floppy_ears" => (both(&|side| vec![bit(Ball, [side * 0.36, 0.89, -0.02], [0.28, 0.2, 0.2]).turned(0.0, 0.0, side * 30.0), bit(Ball, [side * 0.5, 0.67, 0.0], [0.17, 0.54, 0.26]).turned(0.0, 0.0, side * -14.0)]), 0xc98a5a),
        "fox_ears" => (
            both(&|side| vec![
                bit(Can, [side * 0.29, 1.06, -0.06], [0.33, 0.52, 0.17]).top(0.04).turned(0.0, 0.0, side * 17.0),
                bit(Can, [side * 0.282, 1.03, -0.005], [0.19, 0.33, 0.12]).top(0.04).turned(0.0, 0.0, side * 17.0).is(0xfff3e4),
            ]),
            0xff8a3d,
        ),
        "antennae" => (both(&|side| vec![bit(Can, [side * 0.14, 1.12, 0.08], [0.04, 0.36, 0.04]).turned(0.0, 0.0, side * 18.0).is(0x5a4a78), bit(Ball, [side * 0.2, 1.31, 0.08], [0.14; 3]).looks(Look::Glow)]), 0xffe27a),
        "antlers" => (
            both(&|side| vec![
                bit(Can, [side * 0.23, 1.1, 0.02], [0.085, 0.4, 0.085]).top(0.7).turned(0.0, 0.0, side * 24.0),
                bit(Can, [side * 0.385, 1.2, 0.02], [0.06, 0.24, 0.06]).top(0.6).turned(0.0, 0.0, side * 68.0),
                bit(Can, [side * 0.3, 1.36, 0.02], [0.055, 0.24, 0.055]).top(0.6).turned(0.0, 0.0, side * -6.0),
                bit(Can, [side * 0.41, 1.33, 0.02], [0.055, 0.2, 0.055]).top(0.6).turned(0.0, 0.0, side * 38.0),
            ]),
            0xc79a68,
        ),
        "unicorn_horn" => (
            (0..4).map(|i| {
                let i = i as f32;
                bit(Can, [0.0, 0.99 + i * 0.115, 0.13 + i * 0.037], [0.17 - i * 0.037, 0.125, 0.17 - i * 0.037]).top(if i > 2.0 { 0.1 } else { 0.7 }).turned(0.0, 18.0, 0.0)
            }).collect(),
            0xfff0a8,
        ),
        // Tails sweep out to one side, so they're seen from the front too
        "puff_tail" => (vec![bit(Ball, [0.46, 0.34, -0.46], [0.4; 3]), bit(Ball, [0.62, 0.42, -0.44], [0.24; 3]), bit(Ball, [0.46, 0.53, -0.5], [0.25; 3])], 0xffffff),
        "lizard_tail" => {
            let mut all: Vec<Bit> = (0..7).map(|i| {
                let i = i as f32;
                bit(Ball, [0.36 + i * 0.105, 0.17 + 0.0075 * i * i, -0.46 - 0.05 * i + 0.012 * i * i], [0.37 - i * 0.042; 3])
            }).collect();
            all.extend((1..6).map(|i| {
                let i = i as f32;
                bit(Can, [0.36 + i * 0.105, 0.36 + 0.0075 * i * i - i * 0.021, -0.46 - 0.05 * i + 0.012 * i * i], [0.12, 0.17 - i * 0.012, 0.07]).top(0.05).turned(0.0, 0.0, 14.0).is(0xffd84a)
            }));
            (all, 0x62c264)
        }
        "fox_tail" => (
            vec![
                bit(Ball, [0.42, 0.2, -0.46], [0.3, 0.24, 0.24]),
                bit(Ball, [0.62, 0.3, -0.48], [0.36, 0.34, 0.32]),
                bit(Ball, [0.76, 0.5, -0.48], [0.38, 0.44, 0.36]),
                bit(Ball, [0.78, 0.74, -0.46], [0.3, 0.38, 0.3]),
                bit(Ball, [0.72, 0.92, -0.44], [0.2, 0.3, 0.2]).turned(0.0, 0.0, -24.0).is(0xffffff),
            ],
            0xff8a3d,
        ),
        "curly_tail" => (
            (0..15).map(|i| {
                let i = i as f32;
                let (angle, far) = (i * 0.62, 0.2 - i * 0.0095);
                bit(Ball, [0.66 + angle.sin() * far, 0.42 - angle.cos() * far, -0.5], [0.125 - i * 0.0025; 3])
            }).collect(),
            0xff9ec4,
        ),
        "fish_tail" => (
            vec![
                bit(Ball, [0.5, 0.26, -0.44], [0.42, 0.22, 0.18]).turned(0.0, 0.0, -14.0),
                bit(Ball, [0.84, 0.5, -0.44], [0.2, 0.46, 0.09]).turned(0.0, 0.0, 24.0),
                bit(Ball, [0.9, 0.24, -0.44], [0.2, 0.42, 0.09]).turned(0.0, 0.0, 104.0),
            ],
            0x3fc3e8,
        ),
        "butterfly_wings" => (
            both(&|side| {
                let lift = flap * 0.4;
                vec![
                    bit(Ball, [side * 0.56, 0.9, -0.3], [0.56, 0.68, 0.07]).turned(side * -18.0, 0.0, side * (34.0 - lift)),
                    bit(Ball, [side * 0.52, 0.44, -0.3], [0.42, 0.46, 0.07]).turned(side * -18.0, 0.0, side * (116.0 - lift)),
                    bit(Ball, [side * 0.62, 0.98, -0.275], [0.24, 0.3, 0.07]).turned(side * -18.0, 0.0, side * 34.0).is(0xfff3c4),
                    bit(Ball, [side * 0.56, 0.42, -0.275], [0.17, 0.19, 0.07]).turned(side * -18.0, 0.0, 0.0).is(0xfff3c4),
                ]
            }),
            0xb06bf0,
        ),
        "spikes" => (
            (0..5).map(|i| {
                let i = i as f32;
                bit(Can, [0.0, 1.12 - i * i * 0.05, -0.1 - i * 0.13], [0.22, 0.32 - i * 0.02, 0.13]).top(0.05).turned(0.0, -8.0 - i * 19.0, 0.0)
            }).collect(),
            0xffc83d,
        ),
        "shell" => {
            let mut all = vec![bit(Ball, [0.0, 0.52, -0.3], [1.14, 1.0, 0.74]), bit(Can, [0.0, 0.5, -0.22], [1.2, 0.12, 1.02]).round(0.05).turned(0.0, 90.0, 0.0).is(0xf3dfae)];
            all.extend([[0.0, 0.56], [-0.3, 0.72], [0.3, 0.72], [-0.3, 0.36], [0.3, 0.36], [0.0, 0.9]].map(|[x, y]| bit(Ball, [x, y, -0.6 + (x * x + (y - 0.52) * (y - 0.52)) * 0.62], [0.27, 0.27, 0.12]).is(0xf3dfae)));
            (all, 0x5bb28a)
        }
        "cape" => (
            vec![
                bit(Can, [0.0, 0.32, -0.16], [1.22, 0.62, 1.04]).top(0.6).round(0.03),
                bit(Ball, [0.0, 0.42, 0.44], [0.1; 3]).is(0xffc928),
            ],
            0xd8344a,
        ),
        "backpack" => (
            vec![
                bit(Block, [0.0, 0.45, -0.52], [0.5, 0.52, 0.28]).round(0.09),
                bit(Block, [0.0, 0.35, -0.68], [0.34, 0.24, 0.12]).round(0.05).is(0x8a5a34),
                bit(Can, [0.0, 0.74, -0.52], [0.16, 0.5, 0.16]).round(0.05).turned(0.0, 0.0, 90.0).is(0xf0cd74),
            ],
            0xb87a45,
        ),
        "sword" => (
            vec![
                bit(Block, [0.66, 0.78, 0.2], [0.11, 0.66, 0.04]).is(0xe8f1fa),
                bit(Can, [0.66, 1.17, 0.2], [0.11, 0.14, 0.04]).top(0.02).is(0xe8f1fa),
                bit(Block, [0.66, 0.43, 0.2], [0.34, 0.07, 0.1]).round(0.03),
                bit(Can, [0.66, 0.31, 0.2], [0.07, 0.2, 0.07]).is(0x8a5a34),
                bit(Ball, [0.66, 0.2, 0.2], [0.1; 3]),
            ],
            0xffc928,
        ),
        "wand" => (
            vec![
                bit(Can, [0.64, 0.55, 0.2], [0.055, 0.66, 0.055]).is(0x7a4fd0),
                bit(Star, [0.64, 0.98, 0.2], [0.3, 0.3, 0.12]).looks(Look::Glow),
            ],
            0xffe27a,
        ),
        "shield" => (
            vec![
                bit(Can, [-0.6, 0.4, 0.26], [0.54, 0.07, 0.54]).round(0.03).turned(-28.0, 90.0, 0.0).is(0xe8ecf2),
                bit(Can, [-0.615, 0.4, 0.29], [0.42, 0.07, 0.42]).round(0.02).turned(-28.0, 90.0, 0.0),
                bit(Star, [-0.64, 0.4, 0.34], [0.24, 0.24, 0.08]).turned(-28.0, 0.0, 0.0).is(0xffc928),
            ],
            0x3d8bff,
        ),
        "pickaxe" => (
            vec![
                bit(Can, [0.66, 0.6, 0.2], [0.075, 0.86, 0.075]).is(0x8a5a34).looks(Look::Wood),
                bit(Block, [0.66, 0.99, 0.2], [0.18, 0.13, 0.12]).round(0.02),
                bit(Can, [0.86, 0.95, 0.2], [0.12, 0.32, 0.1]).top(0.1).turned(0.0, 0.0, 112.0),
                bit(Can, [0.46, 0.95, 0.2], [0.12, 0.32, 0.1]).top(0.1).turned(0.0, 0.0, -112.0),
            ],
            0xa9b4cc,
        ),
        "balloon" => (
            vec![
                bit(Can, [0.66, 0.85, 0.1], [0.018, 1.0, 0.018]).is(0xffffff),
                bit(Ball, [0.66, 1.56, 0.1], [0.46, 0.54, 0.46]).looks(Look::Jelly),
                bit(Can, [0.66, 1.29, 0.1], [0.09, 0.06, 0.09]).top(0.4),
            ],
            0xff5c5c,
        ),
        "flower" => {
            let mut all = vec![bit(Can, [0.62, 0.4, 0.24], [0.045, 0.56, 0.045]).is(0x4f9a3f), bit(Ball, [0.7, 0.36, 0.24], [0.2, 0.06, 0.12]).turned(0.0, 0.0, -28.0).is(0x7ccf4a)];
            all.extend((0..6).map(|i| {
                let angle = std::f32::consts::TAU * i as f32 / 6.0;
                bit(Ball, [0.62 + angle.sin() * 0.115, 0.76 + angle.cos() * 0.115, 0.26], [0.15, 0.15, 0.07])
            }));
            all.push(bit(Ball, [0.62, 0.76, 0.3], [0.14, 0.14, 0.09]).is(0xffdf4d));
            (all, 0xff7eb0)
        }
        _ => return None,
    };
    Some((bits, rgb(own).unwrap_or_default()))
}

pub(crate) type Turn = [Point; 3];

/// The turn a solid's three angles make, row by row, as the drawing makes it.
pub(crate) fn matrix([turn, tilt, roll]: Point) -> Turn {
    let ((sy, cy), (sx, cx), (sz, cz)) = (turn.sin_cos(), tilt.sin_cos(), (-roll).sin_cos());
    [[cy * cz + sy * sx * sz, -cy * sz + sy * sx * cz, sy * cx], [cx * sz, cx * cz, -sx], [-sy * cz + cy * sx * sz, sy * sz + cy * sx * cz, cy * cx]]
}

pub(crate) fn turned(m: &Turn, v: Point) -> Point {
    std::array::from_fn(|i| m[i][0] * v[0] + m[i][1] * v[1] + m[i][2] * v[2])
}

pub(crate) fn times(a: &Turn, b: &Turn) -> Turn {
    std::array::from_fn(|i| std::array::from_fn(|j| (0..3).map(|k| a[i][k] * b[k][j]).sum()))
}

/// The three angles that make a turn.
pub(crate) fn angles_of(turn: &Turn) -> Point {
    // Tipped straight over, turning and rolling are the same thing, so it's all said as turning
    if turn[1][2].abs() > 0.9999 {
        return [(-turn[2][0]).atan2(turn[0][0]), (-turn[1][2]).clamp(-1.0, 1.0).asin(), 0.0];
    }
    [turn[0][2].atan2(turn[2][2]), (-turn[1][2]).clamp(-1.0, 1.0).asin(), -turn[1][0].atan2(turn[1][1])]
}

/// A piece of something larger, once that stands at `at`, turned by `angles` and `size` times as large.
pub fn set_down(piece: &Solid, at: Point, angles: Point, size: f32) -> Solid {
    let whole = matrix(angles);
    let moved = turned(&whole, piece.at.map(|v| v * size));
    let [turn, tilt, roll] = if angles == [0.0; 3] { [piece.turn, piece.tilt, piece.roll] } else { angles_of(&times(&whole, &matrix([piece.turn, piece.tilt, piece.roll]))) };
    // (A goo's `round` holds its marks, which don't grow.) (How much higher a road piece's far end is grows with it, and a goo's lean is by its own size already)
    let lean = if piece.form == Form::Block { [piece.lean[0], piece.lean[1] * size] } else { piece.lean };
    Solid { at: std::array::from_fn(|i| at[i] + moved[i]), size: piece.size.map(|v| v * size), round: if piece.form == Form::Goo { piece.round } else { piece.round * size }, turn, tilt, roll, lean, sway: [piece.sway[0], at[1] + piece.sway[1] * size], ..*piece }
}

/// Where a piece lies in its model, along its own sides and in eighths, as one number over 2048, for a pattern that runs on
/// from piece to piece and still goes wherever the model does.
pub fn laid_at(piece: &Solid, size: f32) -> f32 {
    let own = matrix([piece.turn, piece.tilt, piece.roll]);
    let along = |i: usize, most: f32| ((0..3).map(|j| own[j][i] * piece.at[j]).sum::<f32>() * size * 8.0).round().rem_euclid(most);
    2048.0 + along(0, 256.0) + along(1, 256.0) * 256.0 + along(2, 64.0) * 65536.0
}

/// How high on a goo a thing is held on. Its pieces keep their places around there however tall or wide the goo is.
pub fn held_at(name: &str) -> f32 {
    match WEARS.iter().find(|(known, _)| *known == name).map(|(_, place)| *place) {
        Some("head" | "ears") => 0.9,
        Some("face") => 0.72,
        Some("neck") => 0.4,
        _ => 0.42,
    }
}

/// Where a piece goes in the scene, how large it is, and its three angles, on a goo `size` wide and high whose middle is at
/// `at`, turned by `angles` and leaning by `lean`. `held` is what `held_at` gives for the thing it's a piece of.
pub fn place(bit: &Bit, held: f32, at: Point, [wide, tall]: [f32; 2], angles: Point, lean: [f32; 2]) -> (Point, Point, Point) {
    let up = bit.at[1].max(0.0);
    // (As the drawing leans a goo, but no further once above its top)
    let far = if up < 1.0 { up * up } else { up * 2.0 - 1.0 } * 0.8 * wide;
    let own = [bit.at[0] * wide + lean[0] * far, (held - 0.5) * tall + (bit.at[1] - held) * wide, bit.at[2] * wide + lean[1] * far];
    let slope = 1.6 * up.min(1.0) * wide / tall.max(0.0001);
    let (body, bow, piece) = (matrix(angles), matrix([0.0, (lean[1] * slope).atan(), (lean[0] * slope).atan()]), matrix(bit.turn.map(f32::to_radians)));
    let angles = angles_of(&times(&times(&body, &bow), &piece));
    let moved = turned(&body, own);
    ([at[0] + moved[0], at[1] + moved[1], at[2] + moved[2]], [bit.size[0] * wide, bit.size[1] * wide, bit.size[2] * wide], angles)
}
