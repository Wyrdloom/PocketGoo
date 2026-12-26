// Goo Racing: karts on a winding track. `d` is how far along the track something is, in all its laps together, and `x` how
// far right of its middle. `twist` is what this race has that others don't: 1 ramps, 2 snails that cross the road, 3 goo rain, which
// leaves more puddles in every lap. `air` is how high a kart that took a ramp is. The track is made of segments, each with its own bend and height.

fn long() { 2.4 }   // one segment
fn half() { 4.0 }   // half the road

// A made track: straights, bends one way and then the other, and hills that end as high as they began.
fn make(plan) {
    let track = [[16 + random(9), 0, 0]];
    let side = [-1, 1][random(2)];
    let high = 0.0;
    let land = if demo() { #{ sharp: 0.041, hills: 0.6 } } else { level() };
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
        wait: 3.6, time: 0.0, lap: 1, stars: 0, boosts: 1, boost: 0.0, slow: 0.0, bump: 0.0, got: [], place: 6, path: [], pressed: false, over: 0.0, won: false,
        early: 0.0, draft: 0.0, twist: random(4), air: 0.0, up: 0.0
    }
}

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
    let twist = this.twist ?? 0;
    if twist == 1 && n % 40 == 21 { return #{ kind: "ramp", x: [-1.9, 1.9][n / 40 % 2] }; }
    if twist == 2 && n % 26 == 13 { return #{ kind: "snail", x: sin(this.time * 0.7 + n) * 2.7 }; }
    // (One more kind of place for a puddle each lap)
    if twist == 3 && i / this.bends.len() > 0 && n % 27 == 12 || twist == 3 && i / this.bends.len() > 1 && n % 27 == 22 { return #{ kind: "puddle", x: [-1.9, 1.7, 0.0][n / 27 % 3] }; }
    if n % 9 < 3 { return #{ kind: "star", x: lane }; }
    if n % 31 == 5 { return #{ kind: "pad", x: [-1.8, 1.8][n / 31 % 2] }; }
    if n % 41 == 24 { return #{ kind: "gift", x: [0.0, -2.0, 2.0][n / 41 % 3] }; }
    if n % 23 == 16 { return #{ kind: "puddle", x: [1.6, -1.6, 0.4][n / 23 % 3] }; }
    ()
}

// Where goos sit and watch: on both sides of the start, and by the road now and then. What they'd stand on is left out
fn stand_on(m, side) {
    if m == 5 { return #{ rows: 3, seats: 7, key: side + 1 }; }
    if m % 21 == 15 && m < this.bends.len() - 6 && (m / 21 % 2 == 0) == (side > 0) { return #{ rows: 2, seats: 6, key: 3 + m / 21 }; }
    ()
}
fn stand_near(m, side) { for k in m - 3..m + 4 { if this.stand_on(k, side) != () { return true; } } false }
fn cheer(long) { this.cheers = max(this.cheers ?? 0.0, long); }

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
    if demo() {
        if this.demo_race == () { this.demo_new(0); }
        else if this.over > 5.5 { this.demo_new(this.demo_race + 1); }
    }
    if this.wait > 0.0 {
        let was = this.wait.ceiling();
        this.wait -= seconds;
        // Boost pressed just before the start, and not sooner, gives a flying one
        let now = pressing("boost") || held(" ") || held("ArrowUp") || held("w") || (demo() && this.wait < 1.0);
        if now && !this.pressed { this.early = this.wait; }
        this.pressed = now;
        if this.wait <= 0.6 {
            this.wait = 0.0; sound("go");
            if (this.early ?? 0.0) > 0.6 && this.early < 1.15 { this.boost = 1.3; this.speed = 9.0; sound("boost"); rise("Flying start!", 0.5, 0.8, 0.09, "star"); }
        } else if this.wait.ceiling() != was || this.wait > 3.58 { sound("tick"); }
        return true;
    }
    let steps = 1;
    this.time += seconds;
    this.cheers = max((this.cheers ?? 0.0) - seconds, 0.0);
    let top = setting("top_speed");
    let press = pressing("boost") && !demo();
    if press && !this.pressed { this.use_boost(); }
    this.pressed = press;

    // Steering
    let to = 0.0;
    if held("ArrowLeft") || held("a") || pressing("left") { to -= 1.0; }
    if held("ArrowRight") || held("d") || pressing("right") { to += 1.0; }
    let bend = this.bend_at(this.d);
    if demo() { to = this.demo_steer(bend); this.demo_boost(); }
    if this.over > 0.0 { to = limit(-this.x * 0.4 + bend * 25.0, -1.0, 1.0); }
    this.steer += limit(to - this.steer, -7.0 * seconds, 7.0 * seconds);
    this.x += (this.steer * setting("steer") * min(this.speed / 12.0, 1.0) - bend * this.speed * this.speed * 0.21) * seconds;

    // Close behind another kart the air pulls it along, and soon throws it past
    let behind = false;
    for o in this.rivals { let gap = o.d - this.d; if gap > 1.9 && gap < 8.5 && abs(o.x - this.x) < 0.95 { behind = true; } }
    this.draft = if behind && this.bump <= 0.0 && abs(this.x) < half() - 0.9 && this.boost <= 0.0 && this.over <= 0.0 { (this.draft ?? 0.0) + seconds } else { max((this.draft ?? 0.0) - seconds * 2.0, 0.0) };
    if this.draft > 0.9 { this.draft = 0.0; this.boost = 0.75; sound("boost"); rise("Slipstream!", 0.5, 0.72, 0.08, "light"); }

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
    if (this.air ?? 0.0) > 0.0 {
        this.up -= 13.0 * seconds; this.air += this.up * seconds;
        if this.air <= 0.0 { this.air = 0.0; this.boost = max(this.boost, 0.7); shake(0.25); sound("boost"); rise("What a landing!", 0.5, 0.72, 0.08, "star"); burst(0.5, 1.12, "light", 12); }
    }

    for i in (was / long()).to_int()..=(this.d / long()).to_int() {
        let thing = this.thing_on(i);
        let at = (i + 0.5) * long();
        if thing == () || at < was || at >= this.d { continue; }
        if abs(thing.x - this.x) > 1.25 || ((this.air ?? 0.0) > 0.3 && thing.kind != "star") { continue; }
        switch thing.kind {
            "star" => {
                this.got.push(i);
                this.stars += 1;
                sound("star");
                rise("+1", 0.5 + (thing.x - this.x) * 0.08, 0.86, 0.06, "star");
                if this.stars >= 3 { this.stars -= 3; if this.boosts < 3 { this.boosts += 1; sound("ready"); } }
            }
            "gift" => {
                this.got.push(i);
                burst(0.5 + (thing.x - this.x) * 0.08, 0.95, "star", 22);
                this.open_gift();
            }
            "ramp" => { this.up = 6.5; this.air = 0.02; sound("ready"); this.cheer(1.2); sound("cheer"); }
            "snail" => {
                this.got.push(i);
                if this.boost > 0.0 { this.stars = min(this.stars + 1, 2); sound("pass"); burst(0.5, 0.95, "mint", 24); rise("Whee! +1 star", 0.5, 0.72, 0.075, "star"); }
                else { this.slow = 0.7; sound("bump"); shake(0.3); rise("Excuse me!", 0.5, 0.72, 0.075, "light"); }
            }
            "pad" => { this.boost = max(this.boost, 0.8); sound("boost"); }
            _ => { if this.boost <= 0.0 { this.slow = 0.9; sound("splash"); burst(0.5, 1.1, "puddle", 16); } }
        }
    }
    while this.got.len() > 40 { this.got.remove(0); }

    let was = this.place;
    this.drive(seconds);
    if this.place < was && this.time > 1.0 { this.cheer(1.3); if this.place == 1 { sound("cheer"); } }

    let lap = (this.d / this.lap_long()).to_int() + 1;
    if lap != this.lap && this.over <= 0.0 {
        this.lap = lap;
        if lap > setting("laps") {
            this.over = 0.001;
            this.won = this.place == 1;
            this.cheer(9.0); sound("cheer");
            if demo() && this.won { fireworks(["#ffc928", "#ff7a1a", "#ffffff"], 0.45); sound("ready"); }
        } else { sound("lap"); this.cheer(2.2); sound("cheer"); rise(if lap == setting("laps") { "Last lap!" } else { "Lap " + lap }, 0.5, 0.5, 0.13, "light"); }
    }
    if this.over > 0.0 { this.over += seconds; }
    demo() || this.over < 1.6
}

// What a gift does depends on who needs it: those at the back catch up, and those in front get stars
fn open_gift() {
    if this.place > 2 {
        for i in 0..this.rivals.len() { let gap = this.rivals[i].d - this.d; if gap > 0.0 && gap < 30.0 { this.rivals[i].slow = 0.9; } }
        sound("splash"); rise("Goo on the road ahead!", 0.5, 0.62, 0.065, "puddle");
    } else if this.boosts < 3 { this.boosts += 1; sound("ready"); rise("+1 boost", 0.5, 0.62, 0.08, "boost"); }
    else { this.boost = max(this.boost, 1.2); sound("boost"); }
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
        let want = top * (r.skill + near * 0.09) * (1.0 - abs(this.bend_at(r.d)) * 1.6) * (if (r.slow ?? 0.0) > 0.0 { 0.7 } else { 1.0 });
        r.slow = max((r.slow ?? 0.0) - seconds, 0.0);
        r.speed += limit(want - r.speed, -14.0 * seconds, 8.4 * seconds);
        r.d += r.speed * seconds;
        r.x += limit(r.to - r.x, -2.6 * seconds, 2.6 * seconds);
        let gap = r.d - this.d;
        // Passed, and close by
        if this.over <= 0.0 && r.was != () && r.was > 0.0 && gap <= 0.0 && abs(r.x - this.x) < 2.6 { rise(nth(ahead_of(this.rivals, this.d)), 0.5, 0.5, 0.1, "star"); sound("pass"); }
        r.was = gap;
        if this.over <= 0.0 && (this.air ?? 0.0) < 0.5 && abs(gap) < 1.9 && abs(r.x - this.x) < 1.35 {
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

fn ahead_of(rivals, d) { let n = 1; for o in rivals { if o.d > d { n += 1; } } n }

fn nth(n) { n.to_string() + (switch n { 1 => "st", 2 => "nd", 3 => "rd", _ => "th" }) }

fn finished() {
    if demo() || this.over < 1.6 { return false; }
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
    if p.len() < 6 { solid_block(#{ x: m[0], y: m[1], z: m[2], w: 1.3, h: 0.005, d: 2.1, turn: t, tilt: slope, color: fade("ink", 0.35) }); }
    if p.len() < 6 { for side in [-1, 1] { for b in [-0.66, 0.68] {
        m = put.call(side * 0.72, 0.04, b);
        solid_ball(#{ x: m[0], y: m[1], z: m[2], w: 0.6, h: 0.01, d: 0.85, turn: t, tilt: slope, color: fade("ink", 0.45) });
    } } }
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
            // (Fire that comes to a point, with a hot middle)
            m = put.call(side * 0.3, 0.36, 1.06 + long * 0.7);
            solid_can(#{ x: m[0], y: m[1], z: m[2], w: 0.36, h: long * 1.4, top: 0, turn: t, tilt: 90 + slope, color: fade("boost", 0.8), look: "glow" });
            m = put.call(side * 0.3, 0.36, 1.08 + long * 0.42);
            solid_can(#{ x: m[0], y: m[1], z: m[2], w: 0.22, h: long * 0.84, top: 0, turn: t, tilt: 90 + slope, color: "pad", look: "glow" });
        }
        // Its pipes, the posts of its wing, a side pod, and its rear lights
        m = put.call(side * 0.3, 0.36, 1.0); solid_can(#{ x: m[0], y: m[1], z: m[2], w: 0.24, h: 0.26, turn: t, tilt: 90 + slope, color: "hub" });
        m = put.call(side * 0.4, 0.66, 0.92); solid_block(#{ x: m[0], y: m[1], z: m[2], w: 0.07, h: 0.24, d: 0.16, turn: t, tilt: slope, color: "wheel" });
        m = put.call(side * 0.65, 0.8, 0.92); solid_block(#{ x: m[0], y: m[1], z: m[2], w: 0.07, h: 0.26, d: 0.44, round: 0.03, turn: t, tilt: slope, color: "light" });
        m = put.call(side * 0.5, 0.42, 0.94); solid_ball(#{ x: m[0], y: m[1], z: m[2], w: 0.15, h: 0.13, d: 0.1, turn: t, tilt: slope, color: "rail", look: "glow" });
    }
    // A bumper, and a stripe from its nose to its seat
    m = put.call(0.0, 0.2, 1.0); solid_block(#{ x: m[0], y: m[1], z: m[2], w: 1.0, h: 0.1, d: 0.12, round: 0.04, turn: t, tilt: slope, color: "hub" });
    m = put.call(0.0, 0.55, -0.72); solid_block(#{ x: m[0], y: m[1], z: m[2], w: 0.22, h: 0.04, d: 0.9, round: 0.015, turn: t, tilt: slope, color: "light" });
    m = put.call(0.0, 0.5, 0.16);
    solid_goo(#{ name: name, x: m[0], y: m[1], z: m[2], w: 0.95, h: 0.92, turn: t + 180, tilt: -slope, color: fade(color, 0.92), wears: wears, mood: mood, loose: 0.5 });
}

fn random_part(time, side) { sin(time * 60.0 + side) }

fn tree(x, y, z, size, color) {
    solid_tree(#{ x: x, y: y, z: z, w: size * 1.5, h: size * 1.8, color: color, trunk: "wood", seed: size * 37.0 });
}

fn draw() {
    let l = if demo() && this.demo_race != () { demo_track(this.demo_race) } else { level() };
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
    // (Those who watch are up at the start, for a pass, and at the line, and a few wave whenever)
    let glad = if this.wait > 0.0 || (this.cheers ?? 0.0) > 0.0 || this.over > 0.0 { 1.0 } else { 0.25 };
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
        // A line along each edge, and two darker tracks where the karts run
        if k < 24 { for side in [-1, 1] { let out = side * (half() - 0.42); solid_block(#{ x: x + c * out, y: y + 0.008, z: z + s * out, w: 0.13, h: 0.012, d: long() + 0.05, turn: turn, tilt: tilt, color: mix(l.road, "light", 0.62) }); if k < 14 { let out = side * half() * 0.42; solid_block(#{ x: x + c * out, y: y + 0.006, z: z + s * out, w: 0.5, h: 0.01, d: long() + 0.05, turn: turn, tilt: tilt, color: mix(l.road, "ink", 0.2) }); } } }

        let thing = this.thing_on(i);
        if thing != () && !this.got.contains(i) {
            let tx = x + c * thing.x;
            let tz = z + s * thing.x;
            switch thing.kind {
                "star" => solid_star(#{ x: tx, y: y + 0.75, z: tz, w: 0.85, h: 0.85, d: 0.32, turn: turn + this.time * 160.0 + i * 25.0, color: "star" }),
                "ramp" => {
                    let lean = atan(0.9, long()) * 57.29578;
                    solid_block(#{ x: tx, y: y + 0.3, z: tz, w: 2.5, h: 0.14, d: 2.6, round: 0.04, turn: turn, tilt: tilt + lean, color: "boost" });
                    for a in [-1, 1] { solid_block(#{ x: tx + c * a * 1.0 + s * 0.7, y: y + 0.22, z: tz + s * a * 1.0 - c * 0.7, w: 0.2, h: 0.6, d: 0.7, turn: turn, color: "wood" }); solid_block(#{ x: tx + c * a * 0.4, y: y + 0.39, z: tz + s * a * 0.4, w: 0.95, h: 0.04, d: 0.3, turn: turn + a * -35, tilt: tilt + lean, color: "light" }); }
                }
                "snail" => {
                    let way = if cos(this.time * 0.7 + (i % n)) > 0.0 { 1.0 } else { -1.0 };
                    solid_goo(#{ name: "snail" + i, x: tx + c * way * 0.65, y: y, z: tz + s * way * 0.65, w: 0.8, h: 0.95, turn: turn + way * 75, color: "mint", mood: "sleepy" });
                    solid_ball(#{ x: tx - c * way * 0.1, y: y + 0.08, z: tz - s * way * 0.1, w: 1.9, h: 0.36, d: 0.8, turn: turn, color: "mint", look: "jelly" });
                    solid_can(#{ x: tx - c * way * 0.25, y: y + 0.75, z: tz - s * way * 0.25, w: 1.25, h: 0.6, round: 0.2, turn: turn, tilt: 90, color: "rail" });
                    solid_can(#{ x: tx - c * way * 0.25, y: y + 0.75, z: tz - s * way * 0.25, w: 0.7, h: 0.74, round: 0.15, turn: turn, tilt: 90, color: "rail2" });
                }
                "gift" => {
                    let up = y + 0.75 + sin(this.time * 3.0) * 0.1;
                    solid_block(#{ x: tx, y: up, z: tz, w: 0.95, h: 0.95, d: 0.95, round: 0.12, turn: this.time * 80.0, color: "boost", look: "glow" });
                    for a in [0, 90] { solid_block(#{ x: tx, y: up, z: tz, w: 0.24, h: 1.0, d: 1.0, turn: this.time * 80.0 + a, color: "light" }); }
                }
                "pad" => {
                    for j in 0..3 { for a in [-1, 1] {
                        let b = 0.7 - j * 0.7;
                        solid_block(#{ x: tx + c * a * 0.36 - s * b, y: y + 0.03, z: tz + s * a * 0.36 + c * b, w: 1.0, h: 0.06, d: 0.26, turn: turn + a * -35, tilt: tilt, color: "pad", look: "glow" });
                    } }
                }
                _ => {
                    solid_ball(#{ x: tx, y: y, z: tz, w: 2.3, h: 0.14, d: 1.7, turn: turn, color: "puddle", look: "jelly" });
                    solid_ball(#{ x: tx + c * 0.9, y: y, z: tz + s * 0.9, w: 1.0, h: 0.18, d: 1.0, color: "puddle", look: "jelly" });
                    // (Bubbles in it, and light on them)
                    for b in [[-0.6, 0.3, 0.34], [0.1, -0.3, 0.26], [0.7, 0.35, 0.3], [-0.2, 0.45, 0.18]] { let big = b[2] * (1.0 + wave(1.3, i + b[0] * 5.0) * 0.12); solid_ball(#{ x: tx + c * b[0] - s * b[1], y: y + 0.07, z: tz + s * b[0] + c * b[1], w: big, h: big * 0.7, d: big, color: mix("puddle", "light", 0.35), look: "jelly" }); }
                }
            }
        }

        // Beside the road
        let m = (i + n) % n;
        for side in [-1, 1] {
            let k2 = m * 2 + (side + 1) / 2;
            let v = luck(k2);
            let out = half() + 3.5 + luck(k2 + 40) * 11.0;
            let stand = this.stand_on(m, side);
            // (Only the stands that are near enough to see who's there)
            if stand != () && k < 25 {
                let far = half() + 3.9;
                draw_stand(#{ x: x + c * side * far, y: y - 0.05, z: z + s * side * far, turn: turn - side * 58, seats: stand.seats, rows: stand.rows, key: stand.key, size: 1.1, color: if side > 0 { "#ff8a5c" } else { "#5b8def" }, glad: glad, sad: this.slow > 0.0 && glad < 1.0 });
            }
            if out < half() + 10.0 && this.stand_near(m, side) { v = 1.0; }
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
    // (A sixth part leaves out the dark under it, as it's off the road)
    if (this.air ?? 0.0) > 0.15 { me.push(true); }
    me[1] += this.air ?? 0.0; me[4] += limit((this.up ?? 0.0) * 3.0, -12.0, 18.0) * (if (this.air ?? 0.0) > 0.0 { 1.0 } else { 0.0 });
    this.kart("me", me, this.steer * -13.0, "kart", "goo", ["straw_hat"], mood, this.boost > 0.0);
    // The air rushing by behind another kart
    if (this.draft ?? 0.0) > 0.15 { for k in 0..6 { let y = 0.5 + (k * 0.37 + this.time * 2.0) % 1.0 * 0.6; let x = if k % 2 == 0 { 0.1 + k * 0.03 } else { 0.9 - k * 0.03 }; line(x, y, x + (x - 0.5) * 0.12, y + 0.1, 0.007, fade("light", min(this.draft, 0.7))); } }

    /* Over the scene */
    rect(0.03, 0.03, 0.27, 0.15, 0.05, "panel");
    text(nth(this.place), 0.165, 0.09, 0.1, if this.place == 1 { "boost" } else { "ink" });
    text("of " + (this.rivals.len() + 1), 0.165, 0.152, 0.042, "ink");
    rect(0.36, 0.03, 0.28, 0.085, 0.042, "panel");
    text("Lap " + min(this.lap, setting("laps")) + "/" + setting("laps"), 0.5, 0.074, 0.056, "ink");
    rect(0.7, 0.03, 0.27, 0.085, 0.042, "panel");
    let time = this.time.to_int();
    text(minutes(time), 0.835, 0.074, 0.056, "ink");
    // How far along everyone is
    let whole = this.lap_long() * setting("laps");
    plain_rect(0.948, 0.2, 0.012, 0.6, "hint");
    for r in this.rivals { plain_oval(0.938, 0.79 - 0.58 * limit(r.d / whole, 0.0, 1.0), 0.032, 0.032, r.color); }
    plain_oval(0.93, 0.782 - 0.58 * limit(this.d / whole, 0.0, 1.0), 0.048, 0.048, "light");
    plain_oval(0.935, 0.787 - 0.58 * limit(this.d / whole, 0.0, 1.0), 0.038, 0.038, "goo");
    // Stars towards a boost, and boosts ready
    for i in 0..3 { picture("star", 0.71 + i * 0.075, 1.385, 0.07, 0.07, if i < this.stars { "star" } else { "hint" }, 0); }
    for i in 0..3 { picture("bolt", 0.72 + i * 0.075, 1.3, 0.05, 0.06, if i < this.boosts { "boost" } else { "hint" }, 0); }
    // (In a demo the side being steered to lights up, as no finger shows)
    if this.time < 6.0 || demo() {
        picture("left", 0.05, 0.98, 0.13, 0.13, if demo() && this.steer < -0.15 { "light" } else { "hint" }, 0);
        picture("right", 0.82, 0.98, 0.13, 0.13, if demo() && this.steer > 0.15 { "light" } else { "hint" }, 0);
    }
    if this.wait > 0.0 {
        let left = this.wait.ceiling().to_int() - 1;
        text_on_scene(if left > 0 { "" + left } else { "Go!" }, 0.5, 0.55, 0.3, "light");
        hint(["Boost just before Go for a flying start", "Ramps today! Fly over puddles and karts", "Snails today! Go around, or boost through", "Goo rain! More puddles every lap"][this.twist ?? 0], 0.8);
    } else if this.time < 0.8 { text_on_scene("Go!", 0.5, 0.55, 0.3, "light"); }
    if this.over > 0.0 { text_on_scene(if this.won { if demo() { "Blue wins!" } else { "You won!" } } else { nth(this.place) + " place" }, 0.5, 0.5, 0.17, "light"); }
}

/* ---- A demo: it races by itself, on one track after another, and drives as an ordinary player would: slow to see what's
   coming, not quite straight, and now and then missing a star or running through a puddle ---- */

// The three levels' looks, the hardest first
fn demo_track(race) {
    [#{ sky: "night_sky", low: "night_haze", ground: "night_ground", road: "slate", road2: "slate2", leaves: "night_leaves" },
     #{ sky: "sky", low: "haze", ground: "grass", road: "track", road2: "track2", leaves: "leaves" },
     #{ sky: "berry_sky", low: "berry_haze", ground: "berry_ground", road: "cream", road2: "cream2", leaves: "blossom" }][race % 3]
}

// A race from the start, whatever was on before
fn demo_new(race) {
    let fresh = start(#{ seed: random(1000000) });
    for i in 0..fresh.rivals.len() { fresh.rivals[i].skill = 1.045 + i * 0.015; }
    for key in fresh.keys() { this[key] = fresh[key]; }
    this.demo_race = race;
    this.demo_luck = random(10); this.demo_eyes = 0.0; this.demo_want = 0.0; this.demo_thought = ();
}

// Takes the inside of bends, goes for stars, gifts, and arrows, and around puddles and karts
fn demo_steer(bend) {
    // It only looks up now and then, so what it's steering for is a moment old
    if this.time >= this.demo_eyes {
        this.demo_want = this.demo_line(bend);
        this.demo_eyes = this.time + this.demo_ponder(0.25);
    }
    let want = this.demo_want;
    let grip = setting("steer") * limit(this.speed / 12.0, 0.2, 1.0);
    limit(((want - this.x) * 2.2 + bend * this.speed * this.speed * 0.21) / grip, -1.0, 1.0)
}
// Whether it happens not to see the thing at a place: the same for as long as the race lasts
fn demo_misses(i) { (i * 7 + this.demo_luck) % 10 < 3 }
// Where across the road to be
fn demo_line(bend) {
    let want = limit(bend * 25.0, -1.2, 1.2) + this.demo_off(0.7);
    let here = (this.d / long()).to_int();
    for i in here..here + 8 {
        let thing = this.thing_on(i);
        if thing != () && thing.kind != "puddle" && thing.kind != "snail" && !this.got.contains(i) && !this.demo_misses(i) && (i + 0.5) * long() > this.d { want = thing.x; break; }
    }
    for i in here..here + 7 {
        let thing = this.thing_on(i);
        if thing != () && (thing.kind == "puddle" || thing.kind == "snail") && !this.demo_misses(i) && this.boost <= 0.0 && (i + 0.5) * long() > this.d && abs(want - thing.x) < 1.6 { want = thing.x + if thing.x > 0.0 { -2.2 } else { 2.2 }; }
    }
    for o in this.rivals { let gap = o.d - this.d; if gap > -0.5 && gap < 3.0 && abs(o.x - want) < 1.5 { want = o.x + if o.x > 0.0 { -1.9 } else { 1.9 }; } }
    limit(want, -2.9, 2.9)
}

// A boost is for a straight
fn demo_boost() {
    if this.boosts < 1 || this.boost > 0.0 || this.time < 2.0 || this.over > 0.0 { return; }
    for k in 0..9 { if abs(this.bend_at(this.d + k * long())) > 0.012 { this.demo_thought = (); return; } }
    // (It's a moment before it thinks of it)
    if this.demo_thought == () { this.demo_thought = this.time + this.demo_ponder(0.6); }
    if this.time >= this.demo_thought { this.demo_thought = (); this.use_boost(); }
}
