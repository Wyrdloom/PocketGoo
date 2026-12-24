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

// Everything is five times as large in the scene as in the rules, so wood, rock, and grass look right. The world stays where
// it is and the camera goes along it, because what grass and stone look like comes from their place in the scene: ledges that
// slid past a still camera looked like holes in a picture.
fn draw() {
    let by = this.far * 5.0;
    camera_flat(by + 2.5, -3.25 + 3.4, 12.0, by + 2.5, -3.25, 0.0, 5.0);
    solid_block(#{ x: by + 2.5, y: -11.25, z: -4.0, w: 40, h: 10.0, d: 16, color: "sea", look: "water" });
    // Two rows of islands across the water. The farther one goes by more slowly, and is paler
    this.draw_islands(by, 0.2, -11.6, 3.1, 0.5, 0.55);
    this.draw_islands(by, 0.42, -8.0, 5.2, 0.74, 0.22);
    for n in 0..this.ledges.len() {
        let ledge = this.ledges[n];
        if ledge.x - this.far > 2.4 { continue; }
        let x = ledge.x;
        let w = ledge.w * 5.0;
        let middle = x * 5.0 + w / 2;
        let top = -(ledge.y + 0.052) * 5.0;
        solid_block(#{ x: middle, y: top - 5.25, z: -0.5, w: w, h: 10.0, d: 2.4, round: 0.16, color: "dirt", look: "rock" });
        solid_block(#{ x: middle, y: top - 0.17, z: -0.5, w: w + 0.12, h: 0.34, d: 2.6, round: 0.14, color: "grass", look: "grass" });
        // What grows on it is always the same, however far it has come
        let kind = abs((ledge.w * 9973.0).to_int()) % 4;
        let at = x * 5.0 + w * (0.3 + kind * 0.12);
        if kind != 0 {
            solid_tree(#{ x: at, y: top - 0.04, z: -1.25, w: 1.35, h: 1.6, color: "leaves", trunk: "trunk", seed: kind + (ledge.w * 997.0).to_int() % 9 });
        }
        // Flowers, bending in the wind, and pebbles
        for f in 0..(w / 0.9).to_int() {
            let seed = abs((ledge.w * 7919.0).to_int() + f * 37);
            let fx = x * 5.0 + 0.3 + f * 0.9 + (seed % 7) * 0.05;
            let bend = wave(1.3, f * 0.8 + n) * 8.0;
            let front = 0.35 + (seed % 3) * 0.12;
            if seed % 3 == 0 {
                solid_can(#{ x: fx, y: top + 0.12, z: front, w: 0.03, h: 0.26, roll: bend, color: "leaves" });
                solid_ball(#{ x: fx - bend * 0.004, y: top + 0.28, z: front, w: 0.17, h: 0.12, d: 0.17, color: ["#ffffff", "#ffd34d", "#ff9ec4"][seed / 3 % 3] });
            } else { solid_ball(#{ x: fx, y: top + 0.02, z: front, w: 0.17, h: 0.12, d: 0.14, turn: fx * 50.0, color: "#a39bb5", look: "stone" }); }
        }
        solid_ball(#{ x: x * 5.0 + w * 0.85, y: top + 0.05, z: -1.2, w: 0.5, h: 0.4, d: 0.5, color: "dirt", look: "stone" });
    }
    // Fished out of the water: it floats on a plank, seeing stars
    if this.over {
        let bob = wave(1.3, 0.0) * 0.07;
        solid_block(#{ x: by + 1.45, y: -5.72 + bob, z: 2.6, w: 1.7, h: 0.16, d: 0.8, round: 0.05, roll: wave(1.0, 1.0) * 5.0, color: "trunk", look: "wood", seed: 1 });
        solid_goo(#{ name: "afloat", x: by + 1.45, y: -5.64 + bob, z: 2.6, w: 0.95, h: 0.72, turn: 12, roll: wave(1.0, 1.0) * 5.0, color: "goo", mood: "dizzy" });
        for i in 0..3 { let a = i * 2.1 + wave(0.35, 0.0) * 3.1; solid_star(#{ x: by + 1.45 + sin(a) * 0.62, y: -4.72 + bob + cos(a) * 0.1, z: 2.6 + cos(a) * 0.3, size: 0.24, d: 0.09, roll: a * 40.0, color: "#ffd34d" }); }
        return;
    }
    // (It leans and stretches by itself as it goes, and runs with its eyes on the way ahead)
    let mood = if this.up > 0.9 { "worried" } else if this.up < -0.2 { "joy" } else { "happy" };
    solid_goo(#{ name: "goo", x: by + 0.25 * 5.0, y: -(this.y + 0.055) * 5.0, z: 0.0, w: 0.74, h: 0.68, turn: 20, color: "goo", mood: mood });
}

// A row of islands: `slow` is how fast it goes by beside the ledges, which are 1
fn draw_islands(by, slow, z, apart, size, pale) {
    let gone = by * slow;
    let first = (gone / apart).to_int();
    for n in first - 2..first + 4 {
        let luck = abs(n * 7919 + (z * 10.0).to_int()) % 97;
        let x = by - gone + n * apart + (luck % 7) * 0.22;
        let wide = (3.4 + luck % 5 * 0.45) * size;
        let tall = (1.5 + luck % 4 * 0.35) * size;
        solid_ball(#{ x: x, y: -6.0, z: z, w: wide, h: tall * 2.0, d: 1.7, color: mix("leaves", "backdrop", pale), look: "grass" });
        solid_ball(#{ x: x + wide * 0.4, y: -6.0, z: z + 0.2, w: wide * 0.65, h: tall * 1.2, d: 1.4, color: mix("grass", "backdrop", pale), look: "grass" });
        if luck % 3 != 0 { solid_tree(#{ x: x - wide * 0.12, y: -6.0 + tall * 0.9, z: z + 0.3, w: 0.8 * size, h: 1.05 * size, color: mix("leaves", "backdrop", pale), trunk: mix("trunk", "backdrop", pale), seed: luck }); }
    }
}
