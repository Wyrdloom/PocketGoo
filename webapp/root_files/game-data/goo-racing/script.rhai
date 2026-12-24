// Goo Racing: karts on a winding track. `d` is how far along the track something is, in all its laps together, and `x` how
// far right of its middle. The track is made of segments, each with its own bend and height.

fn long() { 2.4 }   // one segment
fn half() { 4.0 }   // half the road

// A made track: straights, bends one way and then the other, and hills that end as high as they began.
fn make(plan) {
    let track = [[16 + random(9), 0, 0]];
    let side = [-1, 1][random(2)];
    let high = 0.0;
    let land = level();
    for i in 0..plan.bends {
        let hill = if random() < land.hills { (0.8 + random() * 2.0) * (if high > 1.5 { -1 } else if high < -0.5 { 1 } else { [-1, 1][random(2)] }) } else { 0.0 };
        high += hill;
        track.push([12 + random(8), side * land.sharp * (0.72 + random() * 0.28), hill]);
        // (Two bends the same way now and then)
        if random() < 0.8 { side = -side; }
        if random() < 0.3 { track.push([10 + random(5), 0, 0]); }
    }
    // Level again before the line
    track.push([14, 0, -high]);
    track.push([10, 0, 0]);
    let long = 0;
    for part in track { long += part[0]; }
    if long < 150 || long > 166 { return (); }
    #{ track: track }
}

// Every race has a track of its own.
fn start(puzzle) {
    let bends = [];
    let highs = [];
    let turns = [0.0];   // which way each segment points
    let high = 0.0;
    for part in make_level(1, puzzle.seed).track {
        for i in 0..part[0] {
            // (Bends and hills come and go gently)
            let ease = sin(3.14159 * (i + 0.5) / part[0]);
            bends.push(part[1] * min(ease * 1.7, 1.0));
            turns.push(turns[-1] + bends[-1] * long());
            high += part[2] * ease * 1.5708 / part[0];
            highs.push(high);
        }
    }
    let looks = [["red", "party_hat"], ["green", "sprout"], ["yellow", "crown"], ["violet", "wizard_hat"], ["mint", "headphones"]];
    let rivals = [];
    for i in 0..setting("rivals") {
        rivals.push(#{ d: 6.0 + i * 3.4, x: if i % 2 == 0 { -1.8 } else { 1.8 }, to: if i % 2 == 0 { -1.8 } else { 1.8 }, speed: 0.0, skill: level().rivals + i * 0.012, color: looks[i][0], wears: looks[i][1], think: 0.0, done: 0.0 });
    }
    #{
        bends: bends, highs: highs, turns: turns, rivals: rivals, d: 2.0, x: 0.0, speed: 0.0, heading: 0.0, steer: 0.0,
        wait: 3.6, time: 0.0, lap: 1, stars: 0, boosts: 1, boost: 0.0, slow: 0.0, bump: 0.0, got: [], place: 6, path: [], pressed: false, over: 0.0, won: false
    }
}

fn luck(n) { ((n * 7919 + 1301) * (n % 13 + 5) % 997).abs() / 997.0 }

fn lap_long() { this.bends.len() * long() }

// Which way the track points at `d`. It turns evenly along each segment, so nothing jumps where two meet.
fn heading_at(d) {
    let i = (d / long()).to_int();
    let n = this.bends.len();
    this.turns[n] * (i / n) + this.turns[i % n] + this.bends[i % n] * (d - i * long())
}

fn bend_at(d) { this.bends[(d / long()).to_int() % this.bends.len()] }

/* ---- What's on the track. Each segment always has the same thing on it, in every lap. ---- */

fn thing_on(i) {
    let n = i % this.bends.len();
    if i < 0 || n < 8 { return (); }
    let lane = [-2.2, 0.0, 2.2][n / 9 % 3];
    if n % 9 < 3 { return #{ kind: "star", x: lane }; }
    if n % 31 == 5 { return #{ kind: "pad", x: [-1.8, 1.8][n / 31 % 2] }; }
    if n % 23 == 16 { return #{ kind: "puddle", x: [1.6, -1.6, 0.4][n / 23 % 3] }; }
    ()
}

/* ---- Racing ---- */

fn spots() { [#{ id: "left", x: 0, y: 0.2, w: 0.5, h: 1.3, label: "Steer left", hold: true }, #{ id: "right", x: 0.5, y: 0.2, w: 0.5, h: 1.3, label: "Steer right", hold: true }] }
fn on_spot(id) { true }
fn on_button(id) { true }

fn use_boost() {
    if this.boosts < 1 || this.boost > 0.3 || this.wait > 0.0 || this.over > 0.0 { return; }
    this.boosts -= 1;
    this.boost = setting("boost_time");
    sound("boost");
}

fn on_key(key) {
    if key == " " || key == "ArrowUp" || key == "w" { this.use_boost(); return true; }
    ["ArrowLeft", "ArrowRight", "ArrowDown", "a", "d", "s"].contains(key)
}

fn on_frame(seconds) {
    seconds = min(seconds, 0.05);
    if this.wait > 0.0 {
        let was = this.wait.ceiling();
        this.wait -= seconds;
        if this.wait <= 0.6 { this.wait = 0.0; sound("go"); } else if this.wait.ceiling() != was || this.wait > 3.58 { sound("tick"); }
        return true;
    }
    let steps = 1;
    this.time += seconds;
    let top = setting("top_speed");
    let press = pressing("boost");
    if press && !this.pressed { this.use_boost(); }
    this.pressed = press;

    // Steering
    let to = 0.0;
    if held("ArrowLeft") || held("a") || pressing("left") { to -= 1.0; }
    if held("ArrowRight") || held("d") || pressing("right") { to += 1.0; }
    let bend = this.bend_at(this.d);
    if this.over > 0.0 { to = limit(-this.x * 0.4 + bend * 25.0, -1.0, 1.0); }
    this.steer += limit(to - this.steer, -7.0 * seconds, 7.0 * seconds);
    this.x += (this.steer * setting("steer") * min(this.speed / 12.0, 1.0) - bend * this.speed * this.speed * 0.21) * seconds;

    // Speed
    this.boost = max(this.boost - seconds, 0.0);
    this.slow = max(this.slow - seconds, 0.0);
    this.bump = max(this.bump - seconds, 0.0);
    let want = top * (if this.boost > 0.0 { 1.42 } else { 1.0 }) * (if this.slow > 0.0 { 0.55 } else { 1.0 });
    let edge = half() - 0.75;
    if abs(this.x) > edge {
        this.x = limit(this.x, -edge, edge);
        want = min(want, top * 0.72);
        if this.bump <= 0.0 { sound("bump"); shake(0.25); this.bump = 0.5; }
    }
    this.speed += limit(want - this.speed, -22.0 * seconds, setting("speed_up") * (if this.boost > 0.0 { 3.0 } else { 1.0 }) * seconds);
    let was = this.d;
    this.d += this.speed * seconds;

    for i in (was / long()).to_int()..=(this.d / long()).to_int() {
        let thing = this.thing_on(i);
        let at = (i + 0.5) * long();
        if thing == () || at < was || at >= this.d { continue; }
        if abs(thing.x - this.x) > 1.25 { continue; }
        switch thing.kind {
            "star" => {
                this.got.push(i);
                this.stars += 1;
                sound("star");
                rise("+1", 0.5 + (thing.x - this.x) * 0.08, 0.86, 0.06, "star");
                if this.stars >= 3 { this.stars -= 3; if this.boosts < 3 { this.boosts += 1; sound("ready"); } }
            }
            "pad" => { this.boost = max(this.boost, 0.8); sound("boost"); }
            _ => { if this.boost <= 0.0 { this.slow = 0.9; sound("splash"); burst(0.5, 1.1, "puddle", 16); } }
        }
    }
    while this.got.len() > 40 { this.got.remove(0); }

    this.drive(seconds);

    let lap = (this.d / this.lap_long()).to_int() + 1;
    if lap != this.lap && this.over <= 0.0 {
        this.lap = lap;
        if lap > setting("laps") {
            this.over = 0.001;
            this.won = this.place == 1;
        } else { sound("lap"); rise(if lap == setting("laps") { "Last lap!" } else { "Lap " + lap }, 0.5, 0.5, 0.13, "light"); }
    }
    if this.over > 0.0 { this.over += seconds; }
    this.over < 1.6
}

// The computer's karts
fn drive(seconds) {
    let top = setting("top_speed");
    let ahead = 1;
    for i in 0..this.rivals.len() {
        let r = this.rivals[i];
        r.think -= seconds;
        if r.think <= 0.0 {
            r.think = 0.8 + random() * 1.4;
            r.to = random() * 4.8 - 2.4;
        }
        // It moves over for whoever is just ahead.
        for j in 0..this.rivals.len() {
            let o = this.rivals[j];
            if j != i && o.d > r.d && o.d - r.d < 4.5 && abs(o.x - r.x) < 1.5 { r.to = if o.x > 0.0 { o.x - 2.2 } else { o.x + 2.2 }; }
        }
        // (Those far ahead ease off, and those far behind hurry)
        let near = limit((this.d - r.d) / 60.0, -1.0, 1.0);
        let want = top * (r.skill + near * 0.09) * (1.0 - abs(this.bend_at(r.d)) * 1.6);
        r.speed += limit(want - r.speed, -14.0 * seconds, 8.4 * seconds);
        r.d += r.speed * seconds;
        r.x += limit(r.to - r.x, -2.6 * seconds, 2.6 * seconds);
        let gap = r.d - this.d;
        if this.over <= 0.0 && abs(gap) < 1.9 && abs(r.x - this.x) < 1.35 {
            let side = if r.x >= this.x { 1.0 } else { -1.0 };
            r.x += side * 3.4 * seconds;
            this.x -= side * 3.4 * seconds;
            if gap > 0.9 && this.speed > r.speed { this.speed = r.speed * 0.94; r.speed *= 1.03; }
            else if gap < -0.9 && r.speed > this.speed { r.speed = this.speed * 0.94; }
            if this.bump <= 0.0 { this.bump = 0.5; sound("bump"); shake(0.2); }
        }
        r.x = limit(r.x, 0.7 - half(), half() - 0.7);
        if r.d > this.d { ahead += 1; }
        this.rivals[i] = r;
    }
    if this.over <= 0.0 { this.place = ahead; }
}

fn nth(n) { n.to_string() + (switch n { 1 => "st", 2 => "nd", 3 => "rd", _ => "th" }) }

fn finished() {
    if this.over < 1.6 { return false; }
    let time = (this.time * 10.0).round() / 10.0;
    #{ won: this.won, text: if this.won { "You won the race!" } else { "You came " + nth(this.place) + "." } + " Your time: " + time + " seconds." }
}

fn status() { "Lap " + min(this.lap, setting("laps")) + " of " + setting("laps") + ". " + nth(this.place) + " of " + (this.rivals.len() + 1) + ". Boosts: " + this.boosts }

/* ---- Drawing. `path` is where each segment ahead starts: [x, y, z, heading], with the player's place at 0, 0. ---- */

fn high_at(i) { let n = this.highs.len(); this.highs[(i % n + n) % n] }

fn lay_out(count) {
    let i0 = (this.d / long()).to_int();
    let part = this.d / long() - i0;
    this.heading = this.heading_at(this.d);
    let base = this.high_at(i0) + (this.high_at(i0 + 1) - this.high_at(i0)) * part;
    let n = this.bends.len();
    // Two segments behind, then all those ahead. The player is part of the way along the third.
    let h = this.heading - this.bends[i0 % n] * part * long();
    let x = -sin(h) * long() * part;
    let z = cos(h) * long() * part;
    for k in 1..3 {
        h -= this.bends[(i0 - k + n) % n] * long();
        x -= sin(h) * long();
        z += cos(h) * long();
    }
    this.path = [];
    for k in -2..count {
        let i = i0 + k;
        this.path.push([x, this.high_at(i) - base, z, h]);
        x += sin(h) * long();
        z -= cos(h) * long();
        h += this.bends[(i % n + n) % n] * long();
    }
}

// Where the middle of the track is, `far` ahead of the player, and which way it points: [x, y, z, heading]
fn track_at(far) {
    let i0 = (this.d / long()).to_int();
    let at = this.d / long() - i0 + 2.0 + far / long();
    let k = limit(at.to_int(), 0, this.path.len() - 2);
    let part = at - k;
    let a = this.path[k];
    let b = this.path[k + 1];
    [a[0] + (b[0] - a[0]) * part, a[1] + (b[1] - a[1]) * part, a[2] + (b[2] - a[2]) * part, a[3] + (b[3] - a[3]) * part]
}

// Where a kart stands, `side` right of the middle, with its front and back wheels both on the track:
// [x, y, z, turn, slope], in degrees
fn spot_at(far, side) {
    let p = this.track_at(far);
    let front = this.track_at(far + 0.7)[1];
    let back = this.track_at(far - 0.7)[1];
    [p[0] + cos(p[3]) * side, (front + back) / 2.0, p[2] + sin(p[3]) * side, -p[3] * 57.29578, atan(front - back, 1.4) * 57.29578]
}

fn kart(name, p, turn, body, color, wears, mood, flame) {
    let t = p[3] + turn;
    let s = sin(t / 57.29578);
    let c = cos(t / 57.29578);
    // (Right of the kart is c, -s, and behind it is s, c)
    let slope = p[4];
    let up = cos(slope / 57.29578);
    let rise = sin(slope / 57.29578);
    let put = |r, u, b| {
        let v = b * up + u * rise;
        [p[0] + c * r + s * v, p[1] + u * up - b * rise, p[2] - s * r + c * v]
    };
    // Dark under the kart, so it's plain that it stands on the track
    let m = put.call(0.0, 0.03, 0.0);
    solid_block(#{ x: m[0], y: m[1], z: m[2], w: 1.3, h: 0.005, d: 2.1, turn: t, tilt: slope, color: fade("ink", 0.35) });
    for side in [-1, 1] { for b in [-0.66, 0.68] {
        m = put.call(side * 0.72, 0.04, b);
        solid_ball(#{ x: m[0], y: m[1], z: m[2], w: 0.6, h: 0.01, d: 0.85, turn: t, tilt: slope, color: fade("ink", 0.45) });
    } }
    m = put.call(0.0, 0.36, 0.0);
    solid_block(#{ x: m[0], y: m[1], z: m[2], w: 1.15, h: 0.34, d: 1.9, round: 0.16, turn: t, tilt: slope, color: body });
    m = put.call(0.0, 0.42, -0.95);
    solid_block(#{ x: m[0], y: m[1], z: m[2], w: 0.8, h: 0.26, d: 0.6, round: 0.12, turn: t, tilt: slope, color: body });
    m = put.call(0.0, 0.78, 0.92);
    solid_block(#{ x: m[0], y: m[1], z: m[2], w: 1.3, h: 0.08, d: 0.34, round: 0.03, turn: t, tilt: slope, color: body });
    for side in [-1, 1] {
        for b in [-0.66, 0.68] {
            m = put.call(side * 0.68, 0.27, b);
            solid_can(#{ x: m[0], y: m[1], z: m[2], w: 0.56, h: 0.3, round: 0.06, turn: t, tilt: slope, roll: 90, color: "wheel" });
            m = put.call(side * 0.8, 0.27, b);
            solid_can(#{ x: m[0], y: m[1], z: m[2], w: 0.26, h: 0.12, turn: t, tilt: slope, roll: 90, color: "hub" });
        }
        if flame {
            m = put.call(side * 0.3, 0.4, 1.25 + random_part(this.time, side) * 0.2);
            let long = 0.75 + random_part(this.time, side + 5) * 0.35;
            solid_ball(#{ x: m[0], y: m[1], z: m[2], w: 0.36, h: 0.36, d: long * 1.5, turn: t, tilt: slope, color: fade("boost", 0.75), look: "glow" });
            solid_ball(#{ x: m[0], y: m[1], z: m[2] - 0.12, w: 0.22, h: 0.22, d: long, turn: t, tilt: slope, color: "pad", look: "glow" });
        }
    }
    m = put.call(0.0, 0.5, 0.16);
    solid_goo(#{ name: name, x: m[0], y: m[1], z: m[2], w: 0.95, h: 0.92, turn: t + 180, tilt: -slope, color: fade(color, 0.92), wears: wears, mood: mood, loose: 0.5 });
}

fn random_part(time, side) { sin(time * 60.0 + side) }

fn tree(x, y, z, size, color) {
    solid_can(#{ x: x, y: y + size * 0.5, z: z, w: size * 0.22, h: size, top: 0.7, color: "wood", look: "wood" });
    solid_ball(#{ x: x, y: y + size * 1.25, z: z, w: size * 1.2, h: size, color: color, look: "grass" });
    solid_ball(#{ x: x + size * 0.45, y: y + size, z: z, size: size * 0.7, color: color, look: "grass" });
}

fn draw() {
    let l = level();
    let count = 36;
    this.lay_out(count);
    let me = this.spot_at(0.0, this.x);
    let ahead = this.track_at(12.0);
    let s = sin(this.heading);
    let c = cos(this.heading);
    let back = 5.0 + this.speed * 0.03;
    camera(me[0] * 0.8 - s * back, 2.9, me[2] * 0.8 + c * back, me[0] * 0.5 + ahead[0] * 0.5, 0.75 + ahead[1] * 0.5, me[2] * 0.5 + ahead[2] * 0.5, 60 + this.boost * 5.0);
    sky(l.sky, l.low);
    haze(l.low, 40.0, 80.0);

    let i0 = (this.d / long()).to_int();
    let n = this.bends.len();
    for k in 0..this.path.len() - 1 {
        let i = i0 + k - 2;
        let p = this.path[k];
        let q = this.path[k + 1];
        let x = (p[0] + q[0]) / 2.0;
        let y = (p[1] + q[1]) / 2.0;
        let z = (p[2] + q[2]) / 2.0;
        let turn = -p[3] * 57.29578;
        let tilt = (q[1] - p[1]) / long() * 57.29578;
        let c = cos(p[3]);
        let s = sin(p[3]);
        // Both ends of a piece are turned halfway to its neighbors, so they meet exactly, uphill and in bends too.
        let before = this.bends[((i - 1) % n + n) % n] * long() * 57.29578;
        let after = this.bends[(i % n + n) % n] * long() * 57.29578;
        let piece = #{ x: x, y: y - 0.35, z: z, w: 90, h: 0.5, d: long(), turn: turn - (after - before) / 4.0, fan: (before + after) / 2.0, rise: q[1] - p[1], color: l.ground, look: "grass" };
        // (Ground this wide twists where a bend climbs, and would come up through the road. So there it lies lower, with a
        // narrow verge, which stays flat, on top)
        let twist = min(abs(piece.rise * piece.fan) * 0.6, 0.3);
        if twist > 0.02 {
            piece.w = 22;
            solid_block(piece);
            piece.w = 90;
            piece.y -= twist;
        }
        solid_block(piece);
        piece.y = y - 0.1;
        piece.w = half() * 2.0;
        piece.h = 0.2;
        piece.color = if (i + 8) % 4 < 2 { l.road } else { l.road2 };
        piece.look = "road";
        solid_block(piece);
        for side in [-1, 1] {
            solid_block(#{ x: x + c * side * (half() + 0.1), y: y + 0.07, z: z + s * side * (half() + 0.1), w: 0.5, h: 0.6, d: long() + 0.1, round: if k < 9 { 0.2 } else { 0 }, turn: turn, tilt: tilt, color: if i % 2 == 0 { "rail" } else { "rail2" } });
        }
        if i % 4 == 0 { solid_block(#{ x: x, y: y + 0.01, z: z, w: 0.16, h: 0.02, d: 1.5, turn: turn, tilt: tilt, color: "hint" }); }

        let thing = this.thing_on(i);
        if thing != () && !this.got.contains(i) {
            let tx = x + c * thing.x;
            let tz = z + s * thing.x;
            switch thing.kind {
                "star" => solid_star(#{ x: tx, y: y + 0.75, z: tz, w: 0.85, h: 0.85, d: 0.32, turn: turn + this.time * 160.0 + i * 25.0, color: "star" }),
                "pad" => {
                    for j in 0..3 { for a in [-1, 1] {
                        let b = 0.7 - j * 0.7;
                        solid_block(#{ x: tx + c * a * 0.36 - s * b, y: y + 0.03, z: tz + s * a * 0.36 + c * b, w: 1.0, h: 0.06, d: 0.26, turn: turn + a * -35, tilt: tilt, color: "pad", look: "glow" });
                    } }
                }
                _ => {
                    solid_ball(#{ x: tx, y: y, z: tz, w: 2.3, h: 0.14, d: 1.7, turn: turn, color: "puddle", look: "jelly" });
                    solid_ball(#{ x: tx + c * 0.9, y: y, z: tz + s * 0.9, w: 1.0, h: 0.18, d: 1.0, color: "puddle", look: "jelly" });
                }
            }
        }

        // Beside the road
        let m = (i + n) % n;
        for side in [-1, 1] {
            let k2 = m * 2 + (side + 1) / 2;
            let v = luck(k2);
            let out = half() + 3.5 + luck(k2 + 40) * 11.0;
            let sx = x + c * side * out;
            let sz = z + s * side * out;
            if v < 0.3 { tree(sx, y - 0.1, sz, 1.6 + luck(k2 + 9) * 1.4, l.leaves); }
            else if v < 0.42 { solid_ball(#{ x: sx, y: y, z: sz, w: 1.8, h: 1.2, color: "rock", look: "stone" }); }
            else if v < 0.5 {
                // A mushroom as tall as a house
                solid_can(#{ x: sx, y: y + 1.35, z: sz, w: 0.9, h: 3.1, top: 0.7, color: "rail2" });
                solid_ball(#{ x: sx, y: y + 3.0, z: sz, w: 3.4, h: 1.9, color: "rail" });
            }
            if m % 17 == 9 {
                // A cliff with goo pouring over it
                let far = half() + 21.0;
                let fx = x + c * side * far;
                let fz = z + s * side * far;
                solid_block(#{ x: fx, y: y + 4.0, z: fz, w: 9, h: 11, d: 12, round: 1.2, turn: turn, color: "rock", look: "stone" });
                solid_block(#{ x: fx, y: y + 9.6, z: fz, w: 9.8, h: 1, d: 12.8, turn: turn, color: l.leaves, look: "grass" });
                solid_block(#{ x: fx - c * side * 4.7, y: y + 4.2, z: fz - s * side * 4.7, w: 0.5, h: 11.4, d: 5, turn: turn, color: l.road, look: "water", flow: this.time * 1.2 });
            }
        }
        if m == 1 {
            // The start and finish
            for side in [-1, 1] { solid_can(#{ x: x + c * side * (half() + 0.7), y: y + 2.6, z: z + s * side * (half() + 0.7), w: 0.5, h: 5.4, color: "rail" }); }
            solid_block(#{ x: x, y: y + 5.0, z: z, w: half() * 2.0 + 2.2, h: 1.3, d: 0.5, round: 0.15, turn: turn, color: "ink" });
            for a in 0..12 { for b in 0..2 { if (a + b) % 2 == 0 { solid_block(#{ x: x + c * (a - 5.5) * 0.7 - s * 0.02, y: y + 4.7 + b * 0.6, z: z + s * (a - 5.5) * 0.7 + c * 0.02, w: 0.7, h: 0.6, d: 0.56, turn: turn, color: "light" }); } } }
            for a in 0..8 { for b in 0..2 { solid_block(#{ x: x + c * (a - 3.5) - s * (b - 0.5), y: y + 0.01, z: z + s * (a - 3.5) + c * (b - 0.5), w: 1.0, h: 0.04, d: 1.0, turn: turn, color: if (a + b) % 2 == 0 { "light" } else { "ink" } }); } }
        }
    }

    for i in 0..this.rivals.len() {
        let r = this.rivals[i];
        let far = r.d - this.d;
        if far < -4.5 || far > 76.0 { continue; }
        this.kart("rival" + i, this.spot_at(far, r.x), limit(r.to - r.x, -1.0, 1.0) * -7.0, r.color, r.color, [r.wears], "happy", false);
    }
    let mood = if this.over > 0.0 { if this.won { "joy" } else { "sad" } } else if this.slow > 0.0 || this.bump > 0.2 { "worried" } else { "joy" };
    this.kart("me", me, this.steer * -13.0, "kart", "goo", ["straw_hat"], mood, this.boost > 0.0);

    /* Over the scene */
    rect(0.03, 0.03, 0.27, 0.15, 0.05, "panel");
    text(nth(this.place), 0.165, 0.09, 0.1, if this.place == 1 { "boost" } else { "ink" });
    text("of " + (this.rivals.len() + 1), 0.165, 0.152, 0.042, "ink");
    rect(0.36, 0.03, 0.28, 0.085, 0.042, "panel");
    text("Lap " + min(this.lap, setting("laps")) + "/" + setting("laps"), 0.5, 0.074, 0.056, "ink");
    rect(0.7, 0.03, 0.27, 0.085, 0.042, "panel");
    let time = this.time.to_int();
    text("" + time / 60 + ":" + (if time % 60 < 10 { "0" } else { "" }) + time % 60, 0.835, 0.074, 0.056, "ink");
    // How far along everyone is
    let whole = this.lap_long() * setting("laps");
    plain_rect(0.948, 0.2, 0.012, 0.6, "hint");
    for r in this.rivals { plain_oval(0.938, 0.79 - 0.58 * limit(r.d / whole, 0.0, 1.0), 0.032, 0.032, r.color); }
    plain_oval(0.93, 0.782 - 0.58 * limit(this.d / whole, 0.0, 1.0), 0.048, 0.048, "light");
    plain_oval(0.935, 0.787 - 0.58 * limit(this.d / whole, 0.0, 1.0), 0.038, 0.038, "goo");
    // Stars towards a boost, and boosts ready
    for i in 0..3 { picture("star", 0.71 + i * 0.075, 1.385, 0.07, 0.07, if i < this.stars { "star" } else { "hint" }, 0); }
    for i in 0..3 { picture("bolt", 0.72 + i * 0.075, 1.3, 0.05, 0.06, if i < this.boosts { "boost" } else { "hint" }, 0); }
    if this.time < 6.0 {
        picture("left", 0.05, 0.98, 0.13, 0.13, "hint", 0);
        picture("right", 0.82, 0.98, 0.13, 0.13, "hint", 0);
    }
    if this.wait > 0.0 {
        let left = this.wait.ceiling().to_int() - 1;
        text(if left > 0 { "" + left } else { "Go!" }, 0.5, 0.55, 0.3, "light");
    } else if this.time < 0.8 { text("Go!", 0.5, 0.55, 0.3, "light"); }
    if this.over > 0.0 { text(if this.won { "You won!" } else { nth(this.place) + " place" }, 0.5, 0.5, 0.17, "light"); }
}
