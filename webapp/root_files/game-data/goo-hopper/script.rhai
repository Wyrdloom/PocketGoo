// Goo Hopper: hop from ledge to ledge. Everything is in the view's units, and `far` is how far the blob has come.

fn start(puzzle) {
    let game = #{ far: 0.0, y: 0.7, up: 0.0, hops: 0, ledges: [#{ x: -1.9, w: 3.1, y: 0.8 }], over: false };
    game.build();
    game
}

fn speed() { min(setting("speed") + this.far * 0.012, setting("fastest")) }

// Adds ledges ahead, each within reach of the one before.
fn build() {
    loop {
        let last = this.ledges[this.ledges.len() - 1];
        if last.x + last.w > this.far + 2.2 { break; }
        let hard = min(this.far / 40.0, 1.0);
        let gap = this.speed() * (0.3 + random() * (0.25 + hard * 0.3));
        let y = limit(last.y + (random() - 0.5) * 0.3, 0.5, 0.95);
        this.ledges.push(#{ x: last.x + last.w + gap, w: 0.75 - hard * 0.35 + random() * 0.3, y: y });
    }
    while this.ledges[0].x + this.ledges[0].w < this.far - 1.5 { this.ledges.remove(0); }
}

fn hop() {
    if this.over || this.hops > 1 { return false; }
    this.up = -setting("hop");
    this.hops += 1;
    burst(0.25, this.y + 0.05, if this.hops == 1 { "grass" } else { "#ffffff" }, 6);
    sound(if this.hops == 1 { "hop" } else { "again" });
    true
}

fn on_press(x, y) { this.hop() }

fn on_key(key) { if key == " " || key == "ArrowUp" || key == "Enter" { this.hop() } else { false } }

fn on_frame(seconds) {
    if this.over { return false; }
    this.far += this.speed() * seconds;
    let was = this.y;
    this.up += setting("gravity") * seconds;
    this.y += this.up * seconds;
    // The blob is always this far across, and its middle has to be over a ledge to land.
    let at = this.far + 0.25;
    for ledge in this.ledges {
        if at > ledge.x - 0.03 && at < ledge.x + ledge.w + 0.03 && was <= ledge.y + 0.015 && this.y >= ledge.y && this.up > 0.0 {
            this.y = ledge.y;
            this.up = 0.0;
            this.hops = 0;
        }
    }
    // Walking off a ledge uses up the first hop.
    if this.hops == 0 && this.up > 0.12 { this.hops = 1; }
    if this.y > 1.35 { this.over = true; shake(0.8); sound("splat"); }
    this.build();
    true
}

fn score() { (this.far * 5.0).to_int() }

fn finished() { if this.over { "Splat! You hopped " + this.score() + " meters." } else { false } }

fn status() { if this.far < 0.6 { "Tap to hop. Tap again in the air to hop higher." } else { "" } }

// Everything is five times as large in the scene as in the rules, so wood, rock, and grass look right.
fn draw() {
    camera_flat(2.5, -3.25 + 3.4, 12.0, 2.5, -3.25, 0.0, 5.0);
    let time = this.far * 0.8;
    solid_block(#{ x: 2.5, y: -11.25, z: -3.0, w: 40, h: 10.0, d: 12, color: "sea", look: "water", flow: time });
    // Islands far off across the water, which go by more slowly
    let first = (this.far * 0.3).to_int();
    for i in -2..4 {
        let n = first + i;
        let x = (n - this.far * 0.3) * 5.5 + 2.5;
        let tall = 1.5 + abs(n * 7919) % 5 * 0.3;
        solid_ball(#{ x: x, y: -6.0, z: -8.2, w: 4.6, h: tall * 2.0, d: 1.6, color: mix("leaves", "backdrop", 0.35), look: "grass" });
        solid_ball(#{ x: x + 1.7, y: -6.0, z: -8.0, w: 3.0, h: tall * 1.2, d: 1.4, color: mix("grass", "backdrop", 0.35), look: "grass" });
    }
    for n in 0..this.ledges.len() {
        let ledge = this.ledges[n];
        let x = ledge.x - this.far;
        if x > 2.4 { continue; }
        let w = ledge.w * 5.0;
        let middle = x * 5.0 + w / 2;
        let top = -(ledge.y + 0.052) * 5.0;
        solid_block(#{ x: middle, y: top - 5.25, z: -0.5, w: w, h: 10.0, d: 2.4, round: 0.1, color: "dirt", look: "stone" });
        solid_block(#{ x: middle, y: top - 0.17, z: -0.5, w: w + 0.12, h: 0.34, d: 2.6, round: 0.14, color: "grass", look: "grass" });
        // What grows on it is always the same, however far it has come
        let kind = abs((ledge.w * 9973.0).to_int()) % 4;
        let at = x * 5.0 + w * (0.3 + kind * 0.12);
        if kind != 0 {
            solid_can(#{ x: at, y: top + 0.35, z: -1.25, w: 0.2, h: 0.8, color: "trunk", look: "wood" });
            solid_ball(#{ x: at, y: top + 1.0, z: -1.25, w: 1.1, h: 0.95, d: 1.0, color: "leaves", look: "grass" });
            solid_ball(#{ x: at + 0.32, y: top + 0.76, z: -1.1, size: 0.62, color: "leaves", look: "grass" });
        }
        // Flowers and tufts of grass, bending in the wind
        for f in 0..(w / 0.9).to_int() {
            let seed = abs((ledge.w * 7919.0).to_int() + f * 37);
            let fx = x * 5.0 + 0.3 + f * 0.9 + (seed % 7) * 0.05;
            let bend = wave(1.3, f * 0.8 + x) * 8.0;
            let front = 0.35 + (seed % 3) * 0.12;
            if seed % 3 == 0 {
                solid_can(#{ x: fx, y: top + 0.12, z: front, w: 0.03, h: 0.26, roll: bend, color: "leaves" });
                solid_ball(#{ x: fx - bend * 0.004, y: top + 0.28, z: front, w: 0.17, h: 0.12, d: 0.17, color: ["#ffffff", "#ffd34d", "#ff9ec4"][seed / 3 % 3] });
            } else { for b in -1..2 { solid_can(#{ x: fx + b * 0.05, y: top + 0.08, z: front, w: 0.045, h: 0.2, top: 0.1, roll: bend - b * 16.0, color: "grass" }); } }
        }
        solid_ball(#{ x: x * 5.0 + w * 0.85, y: top + 0.05, z: -1.2, w: 0.5, h: 0.4, d: 0.5, color: "dirt", look: "stone" });
    }
    // Fished out of the water: it floats on a plank, seeing stars
    if this.over {
        let bob = wave(1.3, 0.0) * 0.07;
        solid_block(#{ x: 1.45, y: -5.72 + bob, z: 2.6, w: 1.7, h: 0.16, d: 0.8, round: 0.05, roll: wave(1.0, 1.0) * 5.0, color: "trunk", look: "wood" });
        solid_goo(#{ name: "afloat", x: 1.45, y: -5.64 + bob, z: 2.6, w: 0.95, h: 0.72, turn: 12, roll: wave(1.0, 1.0) * 5.0, color: "goo", mood: "dizzy" });
        for i in 0..3 { let a = i * 2.1 + wave(0.35, 0.0) * 3.1; solid_star(#{ x: 1.45 + sin(a) * 0.62, y: -4.72 + bob + cos(a) * 0.1, z: 2.6 + cos(a) * 0.3, size: 0.24, d: 0.09, roll: a * 40.0, color: "#ffd34d" }); }
        return;
    }
    // (It leans and stretches by itself as it goes, and runs with its eyes on the way ahead)
    let mood = if this.up > 0.9 { "worried" } else if this.up < -0.2 { "joy" } else { "happy" };
    solid_goo(#{ name: "goo", x: 0.25 * 5.0, y: -(this.y + 0.055) * 5.0, z: 0.0, w: 0.74, h: 0.68, turn: 20, color: "goo", mood: mood });
}
