// Goo Riders: a goo races along a bridge in 3D. `far` is how far it has come, which is towards -Z in the scene.
// Lanes are -1, 0, and 1. `things` are what's on the bridge ahead: #{ kind, at, lane }, nearest first.

fn start(puzzle) {
    let game = #{
        far: 0.0, speed: level().speed, lane: 0, x: 0.0, y: 0.0, up: 0.0, duck: 0.0,
        size: 3, safe: 0.0, bubble: false, magnet: 0.0, stars: 0,
        things: [], gaps: [], next: 16.0, rows: 0, from: (), over: false, ended: 0.0
    };
    game.build();
    game
}

fn wide() { 1.35 }

// A number from 0 to 1 that's always the same for the same place, for scenery.
fn luck(n) { ((n * 7919 + 1301) * (n % 13 + 5) % 997).abs() / 997.0 }

/* ---- What's ahead ---- */

fn put(kind, at, lane) { this.things.push(#{ kind: kind, at: at, lane: lane }); }

fn star_line(at, lane) { for i in 0..4 { this.put("star", at + i * 1.3, lane); } }

// Adds rows of things ahead. Every row leaves a way past: a free lane, or something to jump or duck.
fn build() {
    while this.next < this.far + 62.0 {
        let at = this.next;
        let hard = min(this.rows / 40.0, 1.0);
        let pace = min(level().speed + at * 0.018, level().fastest);
        let free = random(3) - 1;
        let pick = random();
        if this.rows % 9 == 6 {
            let gifts = ["drop", "magnet", "bubble"];
            this.put(gifts[random(3)], at, free);
            for lane in -1..2 { if lane != free { this.put("crate", at, lane); } }
        } else if pick < 0.16 {
            // A gap, with stars over it
            let long = pace * (0.2 + 0.1 * hard);
            this.gaps.push(#{ from: at, to: at + long });
            for i in 0..3 { this.put("high_star", at + long * i / 2.0, free); }
        } else if pick < 0.32 {
            this.put("beam", at, 0);
            this.star_line(at + 1.5, free);
        } else if pick < 0.45 {
            for lane in -1..2 { this.put("crate", at, lane); }
            this.put("high_star", at, free);
        } else if pick < 0.55 + 0.35 * hard {
            for lane in -1..2 { if lane != free { this.put(if random(2) == 0 { "rock" } else { "crate" }, at, lane); } }
            this.star_line(at + 0.5, free);
        } else {
            let lane = (free + 2) % 3 - 1;
            this.put(if random(2) == 0 { "rock" } else { "crate" }, at, lane);
            this.star_line(at + 0.5, free);
        }
        this.rows += 1;
        this.next += max(pace * (1.15 - 0.25 * hard), 8.0) + random() * 3.0;
    }
    while this.things.len() > 0 && this.things[0].at < this.far - 6.0 { this.things.remove(0); }
    while this.gaps.len() > 0 && this.gaps[0].to < this.far - 6.0 { this.gaps.remove(0); }
}

fn over_gap(at) {
    for gap in this.gaps { if at > gap.from && at < gap.to { return true; } }
    false
}

/* ---- Moving ---- */

fn steer(way) {
    if this.over { return false; }
    switch way {
        "left" | "right" => {
            let to = limit(this.lane + (if way == "left" { -1 } else { 1 }), -1, 1);
            if to == this.lane { return false; }
            this.lane = to;
            sound("lane");
        }
        "up" => {
            if this.y > 0.05 || this.up != 0.0 { return false; }
            this.up = setting("jump");
            this.duck = 0.0;
            sound("jump");
        }
        _ => {
            this.duck = setting("duck");
            if this.y > 0.05 { this.up = min(this.up, -10.0); }
            sound("duck");
        }
    }
    true
}

fn on_press(x, y) { if this.over { return false; } this.from = [x, y]; true }

// A swipe counts as soon as it's long enough, without waiting for the finger to leave.
fn on_move(x, y) {
    if this.from == () { return false; }
    let dx = x - this.from[0];
    let dy = y - this.from[1];
    if max(abs(dx), abs(dy)) < 0.07 { return false; }
    this.from = ();
    this.steer(if abs(dx) > abs(dy) { if dx < 0.0 { "left" } else { "right" } } else if dy < 0.0 { "up" } else { "down" });
    true
}

fn on_release(x, y) {
    if this.from == () { return false; }
    this.from = ();
    this.steer(if x < 0.33 { "left" } else if x > 0.67 { "right" } else { "up" });
    true
}

fn on_key(key) {
    let way = switch key {
        "ArrowLeft" | "a" => "left", "ArrowRight" | "d" => "right",
        "ArrowUp" | "w" | " " => "up", "ArrowDown" | "s" => "down", _ => return false
    };
    this.steer(way);
    true
}

/* ---- Riding ---- */

fn show_at(x, y, at, color, many) {
    this.look();
    let spot = on_screen(x, y, -at);
    if spot != () { burst(spot.x, spot.y, color, many); }
}

fn hurt() {
    if this.safe > 0.0 { return; }
    this.show_at(this.x, this.y + 0.5, this.far, if this.bubble { "bubble" } else { "goo" }, 22);
    shake(0.6);
    this.safe = 1.3;
    if this.bubble { this.bubble = false; sound("hit"); return; }
    this.size -= 1;
    if this.size > 0 { sound("hit"); return; }
    this.over = true;
    sound("splat");
}

fn meet(thing) {
    let here = abs(thing.lane * wide() - this.x) < 0.75;
    switch thing.kind {
        "star" | "high_star" => {
            let high = if thing.kind == "star" { 0.0 } else { 1.1 };
            if this.magnet <= 0.0 && (!here || abs(this.y - high) > 0.85) { return false; }
            this.stars += 1;
            this.show_at(if this.magnet > 0.0 { this.x } else { thing.lane * wide() }, high + 0.6, thing.at, "star", 5);
            sound("star");
            true
        }
        "drop" | "magnet" | "bubble" => {
            if !here || this.y > 1.0 { return false; }
            switch thing.kind {
                "drop" => { if this.size < 3 { this.size += 1; } else { this.stars += 5; } }
                "magnet" => { this.magnet = setting("magnet"); }
                _ => { this.bubble = true; }
            }
            this.show_at(this.x, 0.8, thing.at, thing.kind, 18);
            sound("gift");
            true
        }
        "beam" => { if this.duck <= 0.0 && this.y < 1.9 { this.hurt(); } false }
        _ => {
            if !here || (thing.kind == "crate" && this.y > 0.55) { return false; }
            let broken = this.safe <= 0.0;
            this.hurt();
            broken
        }
    }
}

fn on_frame(seconds) {
    if this.over {
        this.ended += seconds;
        this.y = max(this.y - seconds * 3.0, 0.0);
        return this.ended < 1.0;
    }
    seconds = min(seconds, 0.05);
    this.speed = min(level().speed + this.far * 0.018, level().fastest);
    let was = this.far;
    this.far += this.speed * seconds;
    this.duck = max(this.duck - seconds, 0.0);
    this.safe = max(this.safe - seconds, 0.0);
    this.magnet = max(this.magnet - seconds, 0.0);
    let to = this.lane * wide();
    this.x += limit(to - this.x, -9.0 * seconds, 9.0 * seconds);

    this.up -= setting("gravity") * seconds;
    this.y += this.up * seconds;
    let floor = this.safe > 0.0 || !this.over_gap(this.far);
    if this.y <= 0.0 && this.y > -0.45 && floor { this.y = 0.0; this.up = 0.0; }
    if this.y < -1.2 {
        // It springs back out of a gap, a little smaller.
        this.hurt();
        this.y = 0.0;
        this.up = if this.over { 0.0 } else { setting("jump") };
    }
    let i = 0;
    while i < this.things.len() && this.things[i].at <= this.far + 0.45 {
        if this.things[i].at > was + 0.45 && !this.over && this.meet(this.things[i]) { this.things.remove(i); } else { i += 1; }
    }
    this.build();
    true
}

fn score() { this.far.to_int() + this.stars * 10 }

fn finished() { if this.over && this.ended >= 1.0 { "Splat! You rode " + this.far.to_int() + " meters and grabbed " + this.stars + (if this.stars == 1 { " star." } else { " stars." }) } else { false } }

fn status() {
    let has = "Stars: " + this.stars + ". Goo: " + this.size + " of 3";
    if this.bubble { has += ". Bubble"; }
    if this.magnet > 0.0 { has += ". Magnet"; }
    has
}

/* ---- Drawing ---- */

fn look() {
    camera(this.x * 0.55, 3.5 + max(this.y, 0.0) * 0.25, -this.far + 4.6, this.x * 0.7, 0.7, -this.far - 4.0, 58);
    bend(sin(this.far * 0.012) * 0.0035, -0.0016);
}

fn tree(x, y, z, size, n) {
    solid_can(#{ x: x, y: y + size * 0.5, z: z, w: size * 0.22, h: size, top: 0.7, color: "dark_wood", look: "wood" });
    let color = if n % 4 == 0 { "blossom" } else { "leaves" };
    solid_ball(#{ x: x, y: y + size * 1.25, z: z, w: size * 1.15, h: size * 0.95, color: color, look: "grass" });
    solid_ball(#{ x: x + size * 0.4, y: y + size * 1.0, z: z + size * 0.2, size: size * 0.7, color: color, look: "grass" });
    solid_ball(#{ x: x - size * 0.42, y: y + size * 1.05, z: z + size * 0.1, size: size * 0.65, color: color, look: "grass" });
}

// Rocky islands, trees, and falls of goo on both sides.
fn scenery() {
    let first = (this.far / 7.0).to_int() - 1;
    for n in first..first + 11 {
        for side in [-1, 1] {
            let k = n * 2 + (side + 1) / 2;
            let x = side * (5.6 + luck(k) * 3.5);
            let z = -(n * 7.0 + luck(k + 50) * 3.0);
            let top = -2.2 + luck(k + 90) * 3.0;
            let size = 3.4 + luck(k + 20) * 2.4;
            solid_can(#{ x: x, y: top - 5.0, z: z, w: size, h: 10.0, top: 1.25, color: "rock", look: "stone" });
            solid_can(#{ x: x, y: top + 0.1, z: z, w: size * 1.32, h: 0.55, round: 0.25, color: "grass", look: "grass" });
            tree(x + side * 0.3, top + 0.3, z, 1.1 + luck(k + 33) * 0.9, k);
            if k % 2 == 0 { solid_ball(#{ x: x - side * size * 0.42, y: top + 0.5, z: z + 0.8, w: 0.9, h: 0.6, color: "rock", look: "stone" }); }
            if k % 3 == 0 {
                // A cliff behind, with goo pouring over it
                let high = 7.0 + luck(k + 70) * 4.0;
                solid_block(#{ x: side * 15.0, y: high / 2 - 6.0, z: z - 2.0, w: 7.0, h: high + 6.0, d: 9.0, round: 1.2, color: "rock", look: "stone" });
                solid_block(#{ x: side * 15.0, y: high - 2.8, z: z - 2.0, w: 7.6, h: 0.9, d: 9.6, round: 0.4, color: "grass", look: "grass" });
                solid_block(#{ x: side * 14.2, y: high / 2 - 5.9, z: z + 2.45, w: 3.2, h: high + 6.4, d: 0.5, round: 0.2, color: "falls", look: "water", flow: this.far * 0.12 });
                solid_block(#{ x: side * 11.35, y: high / 2 - 5.9, z: z - 2.0, w: 0.5, h: high + 6.4, d: 3.6, round: 0.2, color: "falls", look: "water", flow: this.far * 0.12 });
            }
        }
    }
    solid_block(#{ x: 0, y: -8.0, z: -this.far - 30.0, w: 90, h: 0.5, d: 110, color: "falls", look: "water", flow: this.far * 0.04 });
}

fn bridge() {
    let first = (this.far / 0.8).to_int() - 5;
    let side = wide() * 1.5 + 0.12;
    for n in first..first + 76 {
        let at = n * 0.8;
        if this.over_gap(at) { continue; }
        solid_block(#{ x: (luck(n) - 0.5) * 0.08, y: -0.09 - luck(n + 9) * 0.03, z: -at, w: side * 2.0 + 0.1, h: 0.16, d: 0.74, turn: (luck(n + 4) - 0.5) * 1.6, color: if luck(n + 2) > 0.72 { "dark_wood" } else { "wood" }, look: "wood" });
        if n % 4 != 0 { continue; }
        for s in [-1, 1] {
            solid_can(#{ x: s * side, y: 0.28, z: -at, w: 0.17, h: 0.95, color: "dark_wood", look: "wood" });
            solid_block(#{ x: s * side, y: 0.62, z: -at - 1.6, w: 0.1, h: 0.14, d: 3.25, color: "wood", look: "wood" });
            if n % 12 == 0 { solid_can(#{ x: s * side * 0.8, y: -4.2, z: -at, w: 0.36, h: 8.0, color: "dark_wood", look: "wood" }); }
        }
        // Goo has run over the rail here and there.
        if luck(n + 13) > 0.8 { solid_ball(#{ x: side, y: 0.66, z: -at - 1.0, w: 0.42, h: 0.34, d: 1.1, color: "falls", look: "jelly" }); }
    }
    // A stone arch over the way, now and then
    let arch = ((this.far / 60.0).to_int() + 1) * 60.0;
    for s in [-1, 1] {
        solid_block(#{ x: s * 3.3, y: 0.6, z: -arch, w: 1.3, h: 8.0, d: 1.5, round: 0.2, color: "rock", look: "stone" });
        solid_ball(#{ x: s * 3.3, y: 4.75, z: -arch, w: 2.0, h: 0.9, d: 2.0, color: "leaves", look: "grass" });
    }
    solid_block(#{ x: 0, y: 4.9, z: -arch, w: 8.4, h: 1.2, d: 1.7, round: 0.25, color: "rock", look: "stone" });
}

fn thing(t) {
    let x = t.lane * wide();
    let z = -t.at;
    let spin = this.far * 24.0 + t.at * 20.0;
    switch t.kind {
        "star" | "high_star" => {
            let y = if t.kind == "star" { 0.6 } else { 1.8 };
            if this.magnet > 0.0 {
                // Pulled over once it's near
                let near = limit(1.0 - (t.at - this.far - 0.4) / 6.0, 0.0, 1.0);
                x += (this.x - x) * near * near;
                y += (this.y + 0.6 - y) * near * near;
            }
            solid_star(#{ x: x, y: y, z: z, w: 0.62, h: 0.62, d: 0.24, turn: spin, color: "star" });
        }
        "crate" => {
            solid_block(#{ x: x, y: 0.41, z: z, w: 0.96, h: 0.82, d: 0.82, round: 0.04, color: "crate", look: "wood" });
            for y in [0.08, 0.74] { solid_block(#{ x: x, y: y, z: z, w: 1.04, h: 0.14, d: 0.9, color: "dark_wood", look: "wood" }); }
        }
        "rock" => {
            solid_can(#{ x: x, y: 0.95, z: z, w: 1.02, h: 1.9, top: 0.72, round: 0.2, color: "rock", look: "stone" });
            solid_ball(#{ x: x, y: 1.9, z: z, w: 0.86, h: 0.36, color: "leaves", look: "grass" });
        }
        "beam" => {
            solid_can(#{ x: 0, y: 1.42, z: z, w: 0.6, h: wide() * 3.0 + 1.0, roll: 90, color: "wood", look: "wood" });
            for s in [-1, 1] { solid_block(#{ x: s * (wide() * 1.5 + 0.35), y: 0.7, z: z, w: 0.36, h: 1.9, d: 0.5, round: 0.05, color: "dark_wood", look: "wood" }); }
            for i in -1..2 { solid_ball(#{ x: i * 1.3 + 0.3, y: 1.14, z: z + 0.12, w: 0.5, h: 0.4, color: "falls", look: "jelly" }); }
        }
        "drop" => {
            solid_goo(#{ x: x, y: 0.4 + sin(spin * 0.03) * 0.08, z: z, size: 0.55, color: "drop", mood: "joy" });
        }
        "magnet" => {
            for s in [-1, 1] {
                solid_block(#{ x: x + s * 0.2, y: 0.72, z: z, w: 0.17, h: 0.36, d: 0.2, color: "magnet" });
                solid_block(#{ x: x + s * 0.2, y: 0.98, z: z, w: 0.17, h: 0.17, d: 0.2, color: "steel" });
            }
            solid_block(#{ x: x, y: 0.52, z: z, w: 0.57, h: 0.2, d: 0.2, round: 0.08, color: "magnet" });
        }
        "bubble" => { solid_ball(#{ x: x, y: 0.75, z: z, size: 0.75, color: fade("bubble", 0.45), look: "jelly" }); }
    }
}

fn rider() {
    let part = [0.5, 0.66, 0.84, 1.0][this.size];
    let flat = if this.over { limit(this.ended * 5.0, 0.0, 1.0) } else { limit(this.duck * 8.0, 0.0, 1.0) };
    // (It flickers while nothing can hurt it)
    if this.safe > 0.0 && !this.over && (this.safe * 12.0).to_int() % 2 == 1 { return; }
    let w = 1.12 * part * (1.0 + flat * 0.45);
    // (It rises and sinks as it slides along)
    let glad = if this.over { 0.0 } else { sin(this.far * 2.6) * 0.045 };
    let h = 1.0 * part * (1.0 - flat * 0.6) * (1.0 + glad);
    let z = -this.far;
    let mood = if this.over { "dizzy" } else if this.up < -4.0 { "worried" } else { "joy" };
    // It faces the way it's going, and looks back at you at the start and the end.
    let turn = if this.over { 0.0 } else { 180.0 * limit(this.far / 5.0 - 0.3, 0.0, 1.0) };
    let lean = (this.lane * wide() - this.x) * 14.0;
    solid_goo(#{ name: "rider", x: this.x, y: this.y, z: z, w: w, h: h, turn: turn, roll: lean, color: fade("goo", 0.86), mood: mood, wears: if this.over { #{ scarf: "scarf" } } else { #{ backpack: "pack", scarf: "scarf" } }, loose: 0.35 });
    // Splats it leaves on the planks, which stay where they fell, dry up behind it, and swing over after it
    let down = glide("down", if this.y < 0.1 && this.y >= 0.0 { 1.0 } else { 0.0 });
    let late = glide("late", this.x) - this.x;
    let first = (this.far / 0.62).to_int();
    for n in 0..6 {
        let at = (first - n) * 0.62;
        let age = (this.far - at) / 3.7;
        if at < 0.4 || age < 0.08 || this.gaps.some(|g| at > g.from - 0.3 && at < g.to + 0.3) { continue; }
        let s = part * (0.86 - age * 0.7) * down * (0.85 + luck(first - n) * 0.3);
        if s > 0.05 { solid_ball(#{ x: this.x + late * age + (luck(first - n + 40) - 0.5) * 0.2, y: 0.02, z: -at, w: s, h: 0.07, d: s * 0.8, color: fade("goo", 0.75), look: "jelly" }); }
    }
    // (Its pack comes off when it splats)
    if this.over { solid_block(#{ x: this.x + 0.95 * flat, y: 0.2, z: z + 0.25, w: 0.42, h: 0.4, d: 0.26, turn: 28, roll: -78.0 * flat, round: 0.06, color: "pack" }); }
    if this.bubble { solid_ball(#{ x: this.x, y: this.y + h * 0.5, z: z, size: 1.65 * part, color: fade("bubble", 0.25), look: "jelly" }); }
}

fn draw() {
    this.look();
    sky("sky", "haze");
    haze("haze", 24.0, 58.0);
    this.scenery();
    this.bridge();
    for t in this.things { if t.at < this.far + 56.0 { this.thing(t); } }
    this.rider();

    rect(0.03, 0.03, 0.3, 0.11, 0.055, "panel");
    picture("star", 0.05, 0.043, 0.084, 0.084, "star", 0);
    text_left("" + this.stars, 0.15, 0.087, 0.066, "ink");
    rect(0.67, 0.03, 0.3, 0.11, 0.055, "panel");
    for i in 0..3 { goo(#{ x: 0.695 + i * 0.086, y: 0.048, size: 0.074, color: if i < this.size { "goo" } else { "gone" }, mood: if i < this.size { "happy" } else { "none" } }); }
    if this.magnet > 0.0 {
        rect(0.35, 0.05, 0.3, 0.05, 0.025, "panel");
        plain_rect(0.36, 0.06, 0.28 * this.magnet / setting("magnet"), 0.03, "magnet");
    }
}
