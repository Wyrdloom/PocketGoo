//! Pictures the solid things' looks are made from, painted when a game first shows them: turf, blade by blade, and the light on
//! water. They meet themselves at their edges, so they can be laid side by side.

use fabric_engine_web::Random;
use std::f32::consts::TAU;

/// How wide each picture is, in dots.
pub const TURF: usize = 512;
pub const WATER: usize = 256;

fn within(luck: &mut Random, from: f32, to: f32) -> f32 {
    from + (to - from) * luck.part() as f32
}

/// How long the way across and along is. (`hypot` never runs out of room for huge numbers, but took a third of a picture's time)
fn length(x: f32, y: f32) -> f32 {
    (x * x + y * y).sqrt()
}

fn byte(part: f32) -> u8 {
    (part.clamp(0.0, 1.0) * 255.0) as u8
}

/// Light on water. A dot holds the bright net that waves throw on the bottom, the water's slope across and along, and its height.
pub fn water() -> Vec<u8> {
    const CELLS: i32 = 6;
    let mut luck = Random::new(5);
    let homes: Vec<[f32; 2]> = (0..CELLS * CELLS).map(|_| [within(&mut luck, 0.08, 0.92), within(&mut luck, 0.08, 0.92)]).collect();
    // Waves that fit the picture a whole number of times: [across, along, start, high]
    let waves: Vec<[f32; 4]> = (0..22).map(|i| {
        let (angle, often) = (within(&mut luck, 0.0, TAU), 2.0 + i as f32 * 0.45);
        let (a, b) = ((angle.cos() * often).round(), (angle.sin() * often).round());
        [a, b, within(&mut luck, 0.0, TAU), 1.0 / (a.hypot(b) + 1.0)]
    }).collect();
    // (Each wave fits a whole number of times, so it only ever needs these, from wherever it starts)
    let round: Vec<(f32, f32)> = (0..WATER).map(|i| (i as f32 / WATER as f32 * TAU).sin_cos()).collect();
    let waves: Vec<(i32, i32, (f32, f32), [f32; 3])> = waves.iter().map(|[a, b, start, tall]| (*a as i32, *b as i32, start.sin_cos(), [*tall, tall * a, tall * b])).collect();
    let mut dots = Vec::with_capacity(WATER * WATER * 4);
    for y in 0..WATER {
        for x in 0..WATER {
            let (u, v) = (x as f32 / WATER as f32, y as f32 / WATER as f32);
            let (mut high, mut across, mut along) = (0.0, 0.0, 0.0);
            for (a, b, (start_sin, start_cos), tall) in &waves {
                let (s, c) = round[(x as i32 * a + y as i32 * b) as usize & (WATER - 1)];
                let (sin, cos) = (s * start_cos + c * start_sin, c * start_cos - s * start_sin);
                high += sin * tall[0];
                across += cos * tall[1];
                along += cos * tall[2];
            }
            // The net: how near a dot is to being as far from one cell's home as from the next's. (Its lines are bent by the waves)
            let (px, py) = (u * CELLS as f32 + across * 0.035, v * CELLS as f32 + along * 0.035);
            let (mut first, mut second) = (9.0f32, 9.0f32);
            for cy in -1..=1 {
                for cx in -1..=1 {
                    let (ix, iy) = (px.floor() as i32 + cx, py.floor() as i32 + cy);
                    let home = homes[(iy.rem_euclid(CELLS) * CELLS + ix.rem_euclid(CELLS)) as usize];
                    let far = length(ix as f32 + home[0] - px, iy as f32 + home[1] - py);
                    if far < first {
                        second = first;
                        first = far;
                    } else {
                        second = second.min(far);
                    }
                }
            }
            let net = 1.0 / (1.0 + ((second - first) * 5.5).powi(2)) * 0.75 + first.min(1.0) * 0.25;
            dots.extend([byte(net), byte(0.5 + across * 0.07), byte(0.5 + along * 0.07), byte(0.5 + high * 0.16)]);
        }
    }
    dots
}

/// How high each blade of grass reaches, seen from above, with a number of the blade's own, and then the same for leaves. The
/// layers that stand on grass and round a tree's crown keep only the dots that reach as high as they are.
pub fn tufts() -> Vec<u8> {
    let size = TURF as i32;
    let mut luck = Random::new(23);
    let mut dots = vec![0u8; TURF * TURF * 4];
    // A blade is a thin cone. A leaf is longer than it's wide, and highest along its middle.
    for (first, many, wide, long) in [(0, 13000, [2.9, 4.6], [1.0, 1.7]), (2, 900, [11.0, 17.0], [1.5, 2.1])] {
        for _ in 0..many {
            let (x, y) = (within(&mut luck, 0.0, TURF as f32), within(&mut luck, 0.0, TURF as f32));
            let half = within(&mut luck, wide[0], wide[1]);
            let reach = half * within(&mut luck, long[0], long[1]);
            let (sin, cos) = within(&mut luck, 0.0, TAU).sin_cos();
            let (tall, own) = (within(&mut luck, 0.45, 1.0), byte(luck.part() as f32));
            let far = reach.ceil() as i32;
            for dy in -far..=far {
                for dx in -far..=far {
                    let (dx, dy) = (dx as f32, dy as f32);
                    let (along, across) = ((dx * cos + dy * sin) / reach, (dy * cos - dx * sin) / half);
                    let out: f32 = length(along, across);
                    if out >= 1.0 {
                        continue;
                    }
                    let high = byte(tall * if first == 0 { 1.0 - out * out.sqrt() } else { (1.0 - out * out).sqrt() * (1.0 - 0.25 * along) * 0.95 });
                    let at = (((y + dy) as i32).rem_euclid(size) * size + ((x + dx) as i32).rem_euclid(size)) as usize * 4 + first;
                    if high > dots[at] {
                        dots[at] = high;
                        dots[at + 1] = own;
                    }
                }
            }
        }
    }
    dots
}

/// Soft random hills that repeat every `spots`, with smaller ones on them, `fine` times over.
struct Hills {
    /// How many spots across each layer has, and how high each spot is.
    layers: Vec<(usize, Vec<f32>)>,
    most: f32,
}

impl Hills {
    fn new(luck: &mut Random, spots: usize, fine: usize) -> Self {
        let mut part = 1.0;
        let mut most = 0.0;
        let layers = (0..fine).map(|turn| {
            let often = spots << turn;
            let layer = (0..often * often).map(|_| luck.part() as f32 * part).collect();
            most += part;
            part *= 0.5;
            (often, layer)
        }).collect();
        Self { layers, most }
    }

    /// From 0 to 1, at a place that goes from 0 to 1 each way over the whole picture.
    fn at(&self, u: f32, v: f32) -> f32 {
        // (Kept free of remainders, which cost more than all the rest of this, since a page waits for these pictures)
        let (u, v) = (u - u.floor(), v - v.floor());
        let soft = |t: f32| t * t * (3.0 - 2.0 * t);
        let mut sum = 0.0;
        for (often, high) in &self.layers {
            let often = *often;
            let (x, y) = (u * often as f32, v * often as f32);
            let (ix, iy) = ((x as usize).min(often - 1), (y as usize).min(often - 1));
            let (nx, ny) = (if ix + 1 == often { 0 } else { ix + 1 }, if iy + 1 == often { 0 } else { iy + 1 });
            let (fx, fy) = (soft(x - ix as f32), soft(y - iy as f32));
            let (row, next) = (iy * often, ny * often);
            let top = high[row + ix] + (high[row + nx] - high[row + ix]) * fx;
            let low = high[next + ix] + (high[next + nx] - high[next + ix]) * fx;
            sum += top + (low - top) * fy;
        }
        sum / self.most
    }
}

/// A normal map: which way a surface slopes at each dot, across and along, then its tone, and how open to the light it is.
/// `surface` gives a dot's height and tone, and `steep` is how far one unit of height tips it.
fn relief(steep: f32, surface: impl Fn(f32, f32) -> [f32; 2]) -> Vec<u8> {
    let part = |i: usize| i as f32 / TURF as f32;
    let dots: Vec<[f32; 2]> = (0..TURF * TURF).map(|i| surface(part(i % TURF), part(i / TURF))).collect();
    let high = |x: usize, y: usize| dots[(y % TURF) * TURF + x % TURF][0];
    let mut out = Vec::with_capacity(TURF * TURF * 4);
    for y in 0..TURF {
        for x in 0..TURF {
            let [here, tone] = dots[y * TURF + x];
            let (left, right) = (high(x + TURF - 1, y), high(x + 1, y));
            let (over, under) = (high(x, y + TURF - 1), high(x, y + 1));
            // (Lower than what's a little way around it is where the light gets less)
            let around = (high(x + TURF - 5, y) + high(x + 5, y) + high(x, y + TURF - 5) + high(x, y + 5)) * 0.25;
            out.extend([byte(0.5 + (right - left) * steep), byte(0.5 + (under - over) * steep), byte(tone), byte(0.82 - (around - here).clamp(-0.12, 0.5) * 2.2)]);
        }
    }
    out
}

/// Cut stones in four rows of two, each row set half a stone along. Every stone is its own size, with worn corners and chips.
pub fn stones() -> Vec<u8> {
    let mut luck = Random::new(31);
    let (rough, worn) = (Hills::new(&mut luck, 14, 4), Hills::new(&mut luck, 5, 3));
    let own: Vec<[f32; 4]> = (0..8).map(|_| std::array::from_fn(|_| luck.part() as f32)).collect();
    relief(3.2, |u, v| {
        let (u, v) = (u + (worn.at(u, v) - 0.5) * 0.02, v + (worn.at(v, u) - 0.5) * 0.02);
        let row = (v * 4.0).rem_euclid(4.0);
        let along = (u * 2.0 + if row as usize % 2 == 1 { 0.5 } else { 0.0 }).rem_euclid(2.0);
        let [tone, slope, lean, tall] = own[row as usize * 2 + along as usize];
        // (A stone is twice as long as it's tall, so distances to its sides are in the same measure)
        let (x, y) = ((along.fract() - 0.5) * 2.0, row.fract() - 0.5);
        let (dx, dy) = ((x.abs() - 0.80).max(0.0), (y.abs() - 0.30).max(0.0));
        let edge = 0.19 - length(dx, dy) - (rough.at(u, v) - 0.5) * 0.09;
        let body = (edge / 0.13).clamp(0.0, 1.0);
        let body = 1.0 - (1.0 - body).powi(2);
        let skin = rough.at(u, v);
        let chip = (0.36 - worn.at(u + 0.31, v + 0.17)).max(0.0) * 1.5;
        let high = body * (0.62 + 0.14 * tall + (slope - 0.5) * 0.10 * x + (lean - 0.5) * 0.2 * y - chip + (skin - 0.5) * 0.34);
        [high, if body > 0.05 { (0.30 + 0.42 * tone + 0.42 * (skin - 0.5) + 0.12 * body).max(0.1) } else { 0.12 }]
    })
}

/// Bare rock, with ledges, cracks, and grit.
pub fn rock() -> Vec<u8> {
    let mut luck = Random::new(47);
    let (big, grit, bend) = (Hills::new(&mut luck, 4, 5), Hills::new(&mut luck, 32, 2), Hills::new(&mut luck, 3, 3));
    relief(3.0, |u, v| {
        let (u, v) = (u + (bend.at(u, v) - 0.5) * 0.12, v + (bend.at(v + 0.4, u) - 0.5) * 0.12);
        let base = big.at(u, v);
        // Ledges: a slope that goes up in worn steps
        let steps = base * 7.0;
        let ledge = (steps.floor() + (steps.fract() * 1.6).min(1.0).powi(2)) / 7.0;
        let crack = 1.0 - ((big.at(u + 0.5, v + 0.23) - 0.5).abs() * 26.0).min(1.0);
        [base * 0.5 + ledge * 0.9 + grit.at(u, v) * 0.07 - crack * 0.10, 0.22 + base * 0.62 + (grit.at(u, v) - 0.5) * 0.16 - crack * 0.16]
    })
}

/// Wood, with its grain running across the picture and around a few knots.
pub fn boards() -> Vec<u8> {
    let mut luck = Random::new(59);
    let (bend, fleck) = (Hills::new(&mut luck, 3, 3), Hills::new(&mut luck, 8, 2));
    let knots: Vec<[f32; 3]> = (0..5).map(|i| [luck.part() as f32, (i as f32 + luck.part() as f32 * 0.7) / 5.0, within(&mut luck, 0.016, 0.03)]).collect();
    relief(1.7, |u, v| {
        let mut across = v * 24.0 + (bend.at(u * 1.0, v) - 0.5) * 7.0;
        let mut knot = 0.0f32;
        for [x, y, size] in &knots {
            let near = |a: f32, b: f32| (a - b + 1.5).rem_euclid(1.0) - 0.5;
            let (dx, dy) = (near(u, *x) * 0.42, near(v, *y));
            let far = length(dx, dy) / size;
            // Grain is pushed aside by a knot, and runs in rings inside it
            across += dy.signum() * 3.4 * (-far * 0.55).exp() * (dy.abs() / size).min(1.0);
            if far < 1.0 {
                across = far * 4.0;
                knot = 1.0 - far * 0.5;
            }
        }
        let ring = across.rem_euclid(1.0);
        let line = (ring * 3.2).min(1.0) * (1.0 - ((ring - 0.72) / 0.28).max(0.0) * 0.7);
        let fiber = fleck.at(u, (v * 9.0).fract());
        [line * 0.24 + fiber * 0.2 - knot * 0.10, (0.36 + 0.34 * line + 0.42 * (fiber - 0.5) + 0.12 * bend.at(v, u) - knot * 0.28).max(0.0)]
    })
}

/// How many dots wide and high each digit's picture is.
pub const DIGIT: (usize, usize) = (48, 64);

/// The digits 0 to 9 side by side, each dot telling how far it is from the digit's edge, so they're sharp at any size.
pub fn digits() -> Vec<u8> {
    type Line = Vec<[f32; 2]>;
    // (Part of an egg, by its middle, its half widths, and from which angle to which, in degrees, clockwise from the right)
    let egg = |x: f32, y: f32, w: f32, h: f32, from: f32, to: f32| -> Line {
        (0..=24).map(|i| { let (sin, cos) = (from + (to - from) * i as f32 / 24.0).to_radians().sin_cos(); [x + cos * w, y + sin * h] }).collect()
    };
    let shapes: [Vec<Line>; 10] = [
        vec![egg(0.5, 0.5, 0.27, 0.36, 0.0, 360.0)],
        vec![vec![[0.33, 0.28], [0.54, 0.14], [0.54, 0.86]]],
        vec![[egg(0.5, 0.35, 0.24, 0.21, 190.0, 395.0), vec![[0.25, 0.86], [0.77, 0.86]]].concat()],
        vec![egg(0.47, 0.32, 0.23, 0.18, 205.0, 450.0), egg(0.47, 0.675, 0.27, 0.185, 270.0, 510.0)],
        vec![vec![[0.58, 0.14], [0.2, 0.65], [0.82, 0.65]], vec![[0.62, 0.42], [0.62, 0.86]]],
        vec![[vec![[0.73, 0.14], [0.32, 0.14], [0.28, 0.47]], egg(0.48, 0.63, 0.27, 0.23, 225.0, 505.0)].concat()],
        vec![vec![[0.62, 0.13], [0.42, 0.28], [0.29, 0.46], [0.235, 0.62]], egg(0.5, 0.65, 0.265, 0.21, 0.0, 360.0)],
        vec![vec![[0.24, 0.14], [0.76, 0.14], [0.43, 0.86]]],
        vec![egg(0.5, 0.31, 0.215, 0.17, 0.0, 360.0), egg(0.5, 0.67, 0.265, 0.19, 0.0, 360.0)],
        vec![egg(0.5, 0.35, 0.265, 0.21, 0.0, 360.0), vec![[0.765, 0.38], [0.71, 0.54], [0.58, 0.72], [0.38, 0.87]]],
    ];
    let (wide, high) = DIGIT;
    let mut dots = vec![0; wide * 10 * high];
    // (Taller than it's wide, so distances across count for less)
    let across = wide as f32 / high as f32;
    for (n, lines) in shapes.iter().enumerate() {
        for row in 0..high {
            for col in 0..wide {
                let (x, y) = ((col as f32 + 0.5) / wide as f32 * across, (row as f32 + 0.5) / high as f32);
                let far = lines.iter().flat_map(|line| line.windows(2)).map(|pair| {
                    let ([ax, ay], [bx, by]) = ([pair[0][0] * across, pair[0][1]], [pair[1][0] * across, pair[1][1]]);
                    let (dx, dy) = (bx - ax, by - ay);
                    let t = (((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy).max(1e-9)).clamp(0.0, 1.0);
                    length(x - ax - dx * t, y - ay - dy * t)
                }).fold(f32::MAX, f32::min);
                dots[row * wide * 10 + n * wide + col] = ((0.5 + (0.068 - far) * 4.0).clamp(0.0, 1.0) * 255.0) as u8;
            }
        }
    }
    dots
}
