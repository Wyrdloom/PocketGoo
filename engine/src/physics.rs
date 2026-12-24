//! Simple physics for boxes and balls seen from the side: they fall, bump, slide, tip over, and come to rest in stacks.
//! A script keeps the things themselves, and `physics` moves them all on by a moment.

type V = [f64; 2];

fn add(a: V, b: V) -> V {
    [a[0] + b[0], a[1] + b[1]]
}
fn sub(a: V, b: V) -> V {
    [a[0] - b[0], a[1] - b[1]]
}
fn times(a: V, by: f64) -> V {
    [a[0] * by, a[1] * by]
}
fn dot(a: V, b: V) -> f64 {
    a[0] * b[0] + a[1] * b[1]
}
fn cross(a: V, b: V) -> f64 {
    a[0] * b[1] - a[1] * b[0]
}
fn turn(a: V, (sin, cos): (f64, f64)) -> V {
    [a[0] * cos - a[1] * sin, a[0] * sin + a[1] * cos]
}

/// The most things that can move at once.
pub const MOST: usize = 120;
/// Each moment is worked out in this many parts.
const PARTS: usize = 8;
const ROUNDS: usize = 12;
/// How far things may sink into each other, beside their size, before they're pushed apart.
const SLOP: f64 = 0.002;

#[derive(Clone, Debug)]
pub struct Body {
    pub at: V,
    pub ball: bool,
    /// Half its width and height. A ball has the same for both.
    pub half: V,
    pub angle: f64,
    pub speed: V,
    pub spin: f64,
    pub fixed: bool,
    /// How much of a bump sends it back, from 0 to 1.
    pub bounce: f64,
    /// How little it slides, from 0 for ice.
    pub grip: f64,
    /// How heavy it is for its size.
    pub weight: f64,
    /// What it touches now, by their places in the list.
    pub touches: Vec<usize>,
    /// How fast it and what it bumped into came together this moment, whichever of them was moving.
    pub hit: f64,
}

impl Body {
    /// One over its weight, and over how hard it is to turn.
    fn ease(&self) -> (f64, f64) {
        if self.fixed {
            return (0.0, 0.0);
        }
        let [w, h] = self.half;
        let mass = (if self.ball { std::f64::consts::PI * w * w } else { 4.0 * w * h } * self.weight).max(1e-9);
        let hard = if self.ball { w * w / 2.0 } else { (w * w + h * h) / 3.0 };
        (1.0 / mass, 1.0 / (mass * hard).max(1e-12))
    }
    fn reach(&self) -> f64 {
        if self.ball { self.half[0] } else { self.half[0].hypot(self.half[1]) }
    }
    fn corners(&self) -> [V; 4] {
        let way = self.angle.sin_cos();
        let [w, h] = self.half;
        [[-w, -h], [w, -h], [w, h], [-w, h]].map(|c| add(self.at, turn(c, way)))
    }
    fn speed_at(&self, from: V) -> V {
        [self.speed[0] - self.spin * from[1], self.speed[1] + self.spin * from[0]]
    }
}

/// Where two things touch.
struct Contact {
    a: usize,
    b: usize,
    /// From a to b.
    way: V,
    at: V,
    /// How far apart they are there. Below 0, they overlap.
    gap: f64,
    /// Which corner of which it is, to find it again a moment later.
    key: (usize, usize, usize),
    push: f64,
    drag: f64,
    back: f64,
    /// How fast they came together before anything pushed back.
    met: f64,
}

/// What stays the same about a contact while things keep their places: where it is on each, and how much each way gives.
#[derive(Clone, Copy)]
struct Known {
    from: [V; 2],
    along: V,
    give: f64,
    give_along: f64,
    grip: f64,
}

fn known(bodies: &[Body], ease: &[(f64, f64)], c: &Contact) -> Known {
    let (ra, rb) = (sub(c.at, bodies[c.a].at), sub(c.at, bodies[c.b].at));
    let ((ma, ia), (mb, ib)) = (ease[c.a], ease[c.b]);
    let give = |way: V| 1.0 / (ma + mb + cross(ra, way).powi(2) * ia + cross(rb, way).powi(2) * ib).max(1e-12);
    let along = [-c.way[1], c.way[0]];
    Known { from: [ra, rb], along, give: give(c.way), give_along: give(along), grip: (bodies[c.a].grip * bodies[c.b].grip).max(0.0).sqrt() }
}

/// Things that stay where they are come last from `movers` on, such as the ground of a map, and never meet each other.
fn touching(bodies: &[Body], movers: usize, margin: f64, out: &mut Vec<Contact>) {
    for a in 0..movers {
        for b in a + 1..bodies.len() {
            let (one, two) = (&bodies[a], &bodies[b]);
            if one.fixed && two.fixed {
                continue;
            }
            let between = sub(two.at, one.at);
            if dot(between, between).sqrt() > one.reach() + two.reach() + margin {
                continue;
            }
            let mut put = |way: V, at: V, gap: f64, corner: usize| {
                if gap < margin {
                    out.push(Contact { a, b, way, at, gap, key: (a, b, corner), push: 0.0, drag: 0.0, back: 0.0, met: 0.0 });
                }
            };
            match (one.ball, two.ball) {
                (true, true) => {
                    let far = dot(between, between).sqrt().max(1e-9);
                    let way = times(between, 1.0 / far);
                    put(way, add(one.at, times(way, one.half[0])), far - one.half[0] - two.half[0], 0);
                }
                (true, false) => {
                    let (way, at, gap) = ball_on_box(one, two);
                    put(way, at, gap, 0);
                }
                (false, true) => {
                    let (way, at, gap) = ball_on_box(two, one);
                    put(times(way, -1.0), at, gap, 0);
                }
                (false, false) => boxes(one, two, &mut put),
            }
        }
    }
}

/// The way from a ball to a box, where they touch, and how far apart they are.
fn ball_on_box(ball: &Body, block: &Body) -> (V, V, f64) {
    let way = block.angle.sin_cos();
    let own = turn(sub(ball.at, block.at), (-way.0, way.1));
    let [w, h] = block.half;
    let near = [own[0].clamp(-w, w), own[1].clamp(-h, h)];
    let out = sub(own, near);
    let far = dot(out, out).sqrt();
    if far > 1e-9 {
        return (turn(times(out, -1.0 / far), way), add(block.at, turn(near, way)), far - ball.half[0]);
    }
    // Its middle is inside, so it leaves by the nearest side.
    let (dx, dy) = (w - own[0].abs(), h - own[1].abs());
    let side = if dx < dy { [own[0].signum(), 0.0] } else { [0.0, own[1].signum()] };
    (turn(times(side, -1.0), way), ball.at, -dx.min(dy) - ball.half[0])
}

fn boxes(one: &Body, two: &Body, put: &mut impl FnMut(V, V, f64, usize)) {
    let (c1, c2) = (one.corners(), two.corners());
    // How far apart they are across each side of one box, the best side, and which way it faces.
    let apart = |from: &[V; 4], to: &[V; 4]| {
        (0..4).map(|i| {
            let along = sub(from[(i + 1) % 4], from[i]);
            let long = dot(along, along).sqrt().max(1e-9);
            let out = [along[1] / long, -along[0] / long];
            (to.iter().map(|p| dot(sub(*p, from[i]), out)).fold(f64::MAX, f64::min), i, out)
        }).max_by(|a, b| a.0.total_cmp(&b.0))
    };
    let (Some(first), Some(second)) = (apart(&c1, &c2), apart(&c2, &c1)) else { return };
    // (The first box's side is kept when it's a close thing, so a resting pair doesn't switch back and forth)
    let swap = second.0 > first.0 + 0.0005 * one.reach();
    let ((_, side, out), from, to) = if swap { (second, &c2, &c1) } else { (first, &c1, &c2) };
    let (p, q) = (from[side], from[(side + 1) % 4]);
    // The side of the other box that faces it most.
    let facing = (0..4).min_by(|&i, &j| {
        let face = |i: usize| {
            let along = sub(to[(i + 1) % 4], to[i]);
            dot([along[1], -along[0]], out) / dot(along, along).sqrt().max(1e-9)
        };
        face(i).total_cmp(&face(j))
    }).unwrap_or(0);
    let along = times(sub(q, p), 1.0 / dot(sub(q, p), sub(q, p)).sqrt().max(1e-9));
    let long = dot(sub(q, p), along);
    let (mut u, mut v) = (to[facing], to[(facing + 1) % 4]);
    // Cut the other side down to what's over this one.
    for (end, sign) in [(0.0, 1.0), (long, -1.0)] {
        let far = |x: V| (dot(sub(x, p), along) - end) * sign;
        let (fu, fv) = (far(u), far(v));
        if fu < 0.0 && fv < 0.0 {
            return;
        }
        if fu < 0.0 {
            u = add(u, times(sub(v, u), fu / (fu - fv)));
        } else if fv < 0.0 {
            v = add(v, times(sub(u, v), fv / (fv - fu)));
        }
    }
    let way = if swap { times(out, -1.0) } else { out };
    for (i, point) in [u, v].into_iter().enumerate() {
        put(way, point, dot(sub(point, p), out), 1 + i + side * 2 + facing * 8 + if swap { 64 } else { 0 });
    }
}

/// The solid squares of a map as fixed boxes, with squares side by side in one. A map is rows of whether each square is solid.
pub fn ground(rows: &[Vec<bool>], size: f64) -> Vec<Body> {
    let mut all = Vec::new();
    for (y, row) in rows.iter().enumerate() {
        let mut x = 0;
        while x < row.len() {
            let from = x;
            while x < row.len() && row[x] {
                x += 1;
            }
            // (Squares with nothing open around them can't be touched)
            let bare = |x: usize| (y > 0 && !rows[y - 1].get(x).copied().unwrap_or(true)) || rows.get(y + 1).is_some_and(|r| !r.get(x).copied().unwrap_or(true));
            let ends = from > 0 || x < row.len();
            if x > from && (ends || (from..x).any(bare)) {
                let wide = (x - from) as f64 * size;
                all.push(Body {
                    at: [from as f64 * size + wide / 2.0, (y as f64 + 0.5) * size],
                    ball: false,
                    half: [wide / 2.0, size / 2.0],
                    angle: 0.0,
                    speed: [0.0; 2],
                    spin: 0.0,
                    fixed: true,
                    bounce: 0.0,
                    grip: 0.3,
                    weight: 1.0,
                    touches: Vec::new(),
                    hit: 0.0,
                });
            }
            x += 1;
        }
    }
    all
}

/// Moves everything on by some seconds.
pub fn step(bodies: &mut [Body], pull: V, seconds: f64) {
    let all = bodies.len();
    step_on(bodies, all, pull, seconds);
}

/// The same, with fixed things from `movers` on.
pub fn step_on(bodies: &mut [Body], movers: usize, pull: V, seconds: f64) {
    let part = seconds / PARTS as f64;
    if part <= 0.0 {
        return;
    }
    let size = bodies.iter().filter(|b| !b.fixed).map(Body::reach).fold(0.0, f64::max).max(1e-6);
    let ease: Vec<(f64, f64)> = bodies.iter().map(Body::ease).collect();
    let mut before: Vec<Contact> = Vec::new();
    bodies.iter_mut().for_each(|b| b.hit = 0.0);
    for _ in 0..PARTS {
        for body in bodies.iter_mut().filter(|b| !b.fixed) {
            body.speed = add(body.speed, times(pull, part));
        }
        let mut contacts = Vec::new();
        touching(bodies, movers, size * 0.05, &mut contacts);
        for c in &mut contacts {
            let (ra, rb) = (sub(c.at, bodies[c.a].at), sub(c.at, bodies[c.b].at));
            let meet = dot(sub(bodies[c.b].speed_at(rb), bodies[c.a].speed_at(ra)), c.way);
            c.met = -meet;
            let bounce = bodies[c.a].bounce.max(bodies[c.b].bounce);
            // (Slow bumps don't bounce, or nothing would ever lie still)
            c.back = if meet < -size * 3.0 { -meet * bounce } else { 0.0 };
            if let Some(old) = before.iter().find(|old| old.key == c.key) {
                (c.push, c.drag) = (old.push, old.drag);
                let along = [-c.way[1], c.way[0]];
                push(bodies, &ease, c, [ra, rb], add(times(c.way, c.push), times(along, c.drag)));
            }
        }
        // Pushes them apart, then once more without that, so being pushed apart leaves no speed behind.
        for apart in [true, false] {
            let all_known: Vec<Known> = contacts.iter().map(|c| known(bodies, &ease, c)).collect();
            // (The first part of a moment starts with no pushes from before, so a tall stack needs longer to agree)
            let rounds = if !apart { 4 } else if before.is_empty() { ROUNDS * 4 } else { ROUNDS };
            for round in 0..rounds {
                let mut one = |(c, known): (&mut Contact, &Known)| {
                    let back = std::mem::take(&mut c.back);
                    solve(bodies, &ease, c, known, part, size, apart);
                    c.back = back;
                };
                // (Both ways round, so nothing is pushed more to one side than the other)
                if round % 2 == 0 {
                    contacts.iter_mut().zip(&all_known).for_each(&mut one);
                } else {
                    contacts.iter_mut().zip(&all_known).rev().for_each(&mut one);
                }
            }
            if apart {
                for body in bodies.iter_mut().filter(|b| !b.fixed) {
                    body.at = add(body.at, times(body.speed, part));
                    body.angle += body.spin * part;
                }
            }
        }
        // What hit something goes back the way it came.
        for c in contacts.iter_mut().filter(|c| c.back > 0.0 && c.push > 0.0) {
            c.gap = 0.0;
            let known = known(bodies, &ease, c);
            solve(bodies, &ease, c, &known, part, size, false);
        }
        for c in &mut contacts {
            c.back = 0.0;
            if c.push > 0.0 {
                bodies[c.a].hit = bodies[c.a].hit.max(c.met);
                bodies[c.b].hit = bodies[c.b].hit.max(c.met);
            }
        }
        before = contacts;
    }
    for body in bodies.iter_mut() {
        body.touches.clear();
    }
    for c in &before {
        if c.push > 0.0 && !bodies[c.a].touches.contains(&c.b) {
            bodies[c.a].touches.push(c.b);
            bodies[c.b].touches.push(c.a);
        }
    }
    for body in bodies.iter_mut().filter(|b| !b.fixed && !b.touches.is_empty()) {
        // What's all but still comes to rest.
        if dot(body.speed, body.speed).sqrt() < size * 0.06 && body.spin.abs() < 0.06 {
            body.speed = times(body.speed, 0.8);
            body.spin *= 0.8;
        }
    }
}

fn push(bodies: &mut [Body], ease: &[(f64, f64)], c: &Contact, from: [V; 2], much: V) {
    for (i, sign, from) in [(c.a, -1.0, from[0]), (c.b, 1.0, from[1])] {
        bodies[i].speed = add(bodies[i].speed, times(much, sign * ease[i].0));
        bodies[i].spin += sign * cross(from, much) * ease[i].1;
    }
}

fn solve(bodies: &mut [Body], ease: &[(f64, f64)], c: &mut Contact, known: &Known, part: f64, size: f64, apart: bool) {
    let Known { from, along, .. } = *known;
    let meet = |bodies: &[Body], way: V| dot(sub(bodies[c.b].speed_at(from[1]), bodies[c.a].speed_at(from[0])), way);
    let wanted = if c.gap > 0.0 {
        -c.gap / part
    } else if apart {
        ((-c.gap - SLOP * size) * 0.12 / part).clamp(0.0, size * 4.0)
    } else {
        0.0
    };
    let more = (wanted.max(c.back) - meet(bodies, c.way)) * known.give;
    let push_now = (c.push + more).max(0.0) - c.push;
    c.push += push_now;
    push(bodies, ease, c, from, times(c.way, push_now));
    let most = c.push * known.grip;
    let drag_now = (c.drag - meet(bodies, along) * known.give_along).clamp(-most, most) - c.drag;
    c.drag += drag_now;
    push(bodies, ease, c, from, times(along, drag_now));
}
