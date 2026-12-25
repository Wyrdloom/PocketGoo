// Goo Hopper: hop from ledge to ledge. Everything is in the view's units, and `far` is how far the blob has come.
// A ledge may have a `kind`: "spring" has a toadstool at its end that throws you far, "crumb" gives way soon after you land
// (`on` is for how long you've stood there), and "lift" goes up and down around `mid`. `saves` is how many bubbles there are
// left to bring you back up, and `float` how long you've been in one.

fn start(puzzle) {
    let game = #{ far: 0.0, y: 0.7, up: 0.0, hops: 0, ledges: [#{ x: -1.9, w: 3.1, y: 0.8, kind: "", land: 0 }], over: false, berries: [], eaten: 0, saves: 1, float: 0.0, want: 0.0, time: 0.0, land: 0, sprung: false };
    game.build();
    game
}

fn speed() { min(setting("speed") + this.far * 0.012, setting("fastest")) }

// A land is this long, and the next one has something new
fn long() { 20.0 }

fn land_at(x) { let n = (max(x, 0.0) / long()).to_int(); let all = content("lands"); if n < all.len() { n } else { 1 + (n - 1) % (all.len() - 1) } }

// Adds ledges ahead, each within reach of the one before.
fn build() {
    loop {
        let last = this.ledges[this.ledges.len() - 1];
        if last.x + last.w > this.far + 2.2 { break; }
        let hard = min(this.far / 40.0, 1.0);
        let spring = last.kind == "spring";
        let gap = this.speed() * if spring { 0.72 + random() * 0.1 } else { 0.3 + random() * (0.25 + hard * 0.3) };
        let y = limit(last.y + (random() - 0.5) * 0.3, 0.5, 0.95);
        let x = last.x + last.w + gap;
        let land = land_at(x);
        // What a land has besides plain ledges, never two in a row
        let kinds = content("lands")[land].kinds;
        let kind = if kinds.len() > 0 && last.kind == "" && random() < 0.6 { pick(kinds) } else { "" };
        if kind == "lift" { y = limit(y, 0.62, 0.86); }
        this.ledges.push(#{ x: x, w: 0.75 - hard * 0.35 + random() * 0.3 + if kind == "spring" { 0.25 } else { 0.0 }, y: y, mid: y, kind: kind, land: land, on: 0.0 });
        // Berries: an arc over the gap, or a golden one so high that it takes both hops
        let luck_now = random();
        if spring || luck_now < 0.45 {
            let high = if spring { 0.42 } else { 0.24 };
            for i in 0..3 { this.berries.push(#{ x: last.x + last.w + gap * (0.2 + i * 0.3), y: min(last.y, y) - high - (if i == 1 { 0.06 } else { 0.0 }), gold: false }); }
        } else if luck_now < 0.62 { this.berries.push(#{ x: x - gap * 0.4, y: min(last.y, y) - 0.45, gold: true }); }
    }
    while this.ledges[0].x + this.ledges[0].w < this.far - 1.5 { this.ledges.remove(0); }
    while this.berries.len() > 0 && this.berries[0].x < this.far - 0.3 { this.berries.remove(0); }
}

fn hop() {
    if this.over { return false; }
    // Out of a bubble early
    if this.float > 0.0 { if this.float > 0.5 { this.pop_bubble(); this.up = -setting("hop") * 0.6; } return true; }
    // A press just before landing counts as soon as it lands
    if this.hops > 1 { this.want = 0.13; return true; }
    this.up = -setting("hop");
    this.hops += 1;
    burst(0.25, this.y + 0.05, if this.hops == 1 { "grass" } else { "#ffffff" }, 6);
    sound(if this.hops == 1 { "hop" } else { "again" });
    true
}

fn pop_bubble() { this.float = 0.0; this.up = 0.0; this.hops = 1; burst(0.25, this.y, "#d8f1ff", 16); sound("pop"); }

fn eat(gold) {
    let was = this.eaten / 10;
    this.eaten += if gold { 3 } else { 1 };
    burst(0.27, this.y - 0.03, if gold { "gold" } else { "berry" }, if gold { 14 } else { 7 });
    sound(if gold { "gold" } else { "eat" });
    if gold { rise("+3", 0.3, this.y - 0.1, 0.07, "gold"); }
    if this.eaten / 10 > was {
        if this.saves < 3 { this.saves += 1; }
        rise("A bubble!", 0.42, this.y - 0.16, 0.075, "#ffffff");
        sound("bubble");
    }
}

fn on_press(x, y) { this.hop() }

fn on_key(key) { if key == " " || key == "ArrowUp" || key == "Enter" { this.hop() } else { false } }

fn on_frame(seconds) {
    if demo() { if this.auto == () || this.demo_wait(seconds, this.over, 3.0) { this.demo_begin(); } this.auto.step = limit(seconds, 0.015, 0.05); this.demo_hop(); }
    if this.over { return false; }
    seconds = min(seconds, 0.05);
    this.time += seconds;
    this.want = max(this.want - seconds, 0.0);
    this.far += this.speed() * seconds;
    let at = this.far + 0.25;
    for i in 0..this.ledges.len() {
        if this.ledges[i].kind == "lift" { this.ledges[i].y = this.ledges[i].mid + 0.08 * sin(this.time * 1.3 + this.ledges[i].w * 90.0); }
        if this.ledges[i].kind == "crumb" && this.ledges[i].on > 0.0 { this.ledges[i].on += seconds; }
    }
    if this.float > 0.0 {
        // Up and along in a bubble, until there's a ledge below with room to stand
        this.float += seconds;
        this.y += (0.42 - this.y) * min(seconds * 4.0, 1.0);
        // (Where it would come down from here)
        if this.float > 1.0 { for ledge in this.ledges { let to = at + this.speed() * sqrt(max(ledge.y - this.y, 0.0) * 2.0 / setting("gravity")); if to > ledge.x + 0.03 && to < ledge.x + ledge.w * 0.6 && this.float > 0.0 { this.pop_bubble(); } } }
        this.build();
        return true;
    }
    let was = this.y;
    this.up += setting("gravity") * seconds;
    this.y += this.up * seconds;
    // The blob is always this far across, and its middle has to be over a ledge to land.
    for i in 0..this.ledges.len() {
        let ledge = this.ledges[i];
        if at < ledge.x - 0.05 || at > ledge.x + ledge.w + 0.04 || this.up <= 0.0 || (ledge.on ?? 0.0) > 0.75 { continue; }
        // A little too low at the front edge, and it still pulls itself up
        let caught = at < ledge.x + 0.07 && this.y > ledge.y + 0.015 && this.y < ledge.y + 0.1;
        if (was <= ledge.y + 0.015 && this.y >= ledge.y) || caught {
            if caught { rise("Phew!", 0.34, ledge.y - 0.18, 0.07, "#ffffff"); burst(0.25, ledge.y + 0.05, "grass", 8); }
            this.y = ledge.y;
            this.up = 0.0;
            this.hops = 0;
            this.sprung = false;
            if ledge.kind == "crumb" && ledge.on == 0.0 { this.ledges[i].on = 0.01; sound("crack"); }
            if ledge.kind == "spring" && at > ledge.x + ledge.w - 0.22 {
                this.up = -1.62;
                this.hops = 1;
                this.sprung = true;
                burst(0.25, this.y + 0.03, "berry", 14);
                sound("spring");
            } else if this.want > 0.0 { this.want = 0.0; this.hop(); }
        }
    }
    // Walking off a ledge uses up the first hop.
    if this.hops == 0 && this.up > 0.12 { this.hops = 1; }
    for i in 0..this.berries.len() {
        let berry = this.berries[i];
        if abs(berry.x - at) < 0.075 && abs(berry.y - this.y) < 0.09 { this.berries.remove(i); this.eat(berry.gold); break; }
    }
    if land_at(at) != this.land {
        this.land = land_at(at);
        rise(content("lands")[this.land].name, 0.5, 0.3, 0.095, "#ffffff");
        sound("bubble");
    }
    if this.y > 1.3 {
        shake(0.6);
        sound("splat");
        burst(0.25, 1.22, "sea", 20);
        if this.saves > 0 { this.saves -= 1; this.float = 0.01; this.y = 1.25; this.want = 0.0; } else { this.over = true; }
    }
    this.build();
    true
}

fn score() { (this.far * 5.0).to_int() }

fn finished() { if this.over && !demo() { "Splat! You hopped " + counted(this.score(), "meter") + "." } else { false } }

fn status() {
    if this.far < 0.6 { return "Tap to hop. Tap again in the air to hop higher."; }
    if this.float > 0.0 { return if demo() { "A bubble brings it back up" } else { "A bubble brings you back up. Tap to pop it" }; }
    let left = 10 - this.eaten % 10;
    "" + left + (if left == 1 { " berry" } else { " berries" }) + " to the next bubble"
}

/* ---- A demo ---- */

// It begins shortly before the second land
fn demo_begin() {
    this.demo_fresh();
    this.far = 14.0; this.ledges = [#{ x: 12.1, w: 3.1, y: 0.8, kind: "", land: 0 }]; this.berries = [];
    this.build();
}
// It hops when that comes down on a ledge, at the end of one at the latest, and again in the air when it wouldn't get there otherwise
fn demo_hop() {
    if this.over || this.float > 0.0 || this.hops > 1 { return; }
    let at = this.far + 0.25; let hop = -setting("hop");
    if this.hops == 0 {
        let on = (); for l in this.ledges { if at > l.x - 0.05 && at < l.x + l.w + 0.04 { on = l; } }
        if on == () { return; }
        let left = on.x + on.w - at;
        if on.kind == "spring" { return; }
        let gold = this.berries.some(|b| b.gold && b.x > at && b.x - at < 0.5);
        if left < 0.03 + this.speed() * this.auto.step || (on.on ?? 0.0) > 0.5 || left < 0.3 && !gold && this.demo_lands(this.y, hop) { this.hop(); }
    } else if this.up > 0.15 && !this.demo_lands(this.y, this.up) {
        // (As late as it can, when that's in time)
        if this.demo_lands(this.y, hop) || this.up > 0.9 { this.hop(); }
    }
}
// Whether it comes down on a ledge from here, going up this fast
fn demo_lands(y, up) {
    let x = this.far + 0.25; let pace = this.speed(); let pull = setting("gravity"); let step = this.auto.step;
    for i in 0..(1.4 / step).to_int() {
        let was = y; up += pull * step; y += up * step; x += pace * step;
        if y > 1.2 { return false; }
        if up > 0.0 { for l in this.ledges { if (l.on ?? 0.0) > 0.0 { continue; } if l.kind == "lift" { l.y = l.mid + 0.08 * sin((this.time + i * step) * 1.3 + l.w * 90.0); } if was <= l.y + 0.015 && y >= l.y && x > l.x + 0.03 && x < l.x + l.w - 0.02 && (this.hops > 0 || x > this.far + 0.4) { return true; } } }
    }
    false
}

// Everything is five times as large in the scene as in the rules, so wood, rock, and grass look right. The world stays where
// it is and the camera goes along it, because what grass and stone look like comes from their place in the scene: ledges that
// slid past a still camera looked like holes in a picture.
fn draw() {
    let by = this.far * 5.0;
    camera_flat(by + 2.5, -3.25 + 3.4, 12.0, by + 2.5, -3.25, 0.0, 5.0);
    solid_block(#{ x: by + 2.5, y: -11.25, z: -0.5, w: 40, h: 10.0, d: 23, color: "sea", look: "water" });
    // Two rows of islands across the water. The farther one goes by more slowly, and is paler
    this.draw_islands(by, 0.2, -11.6, 3.1, 0.5, 0.55);
    this.draw_islands(by, 0.42, -8.0, 5.2, 0.74, 0.22);
    let lands = content("lands");
    for n in 0..this.ledges.len() {
        let ledge = this.ledges[n];
        if ledge.x - this.far > 2.4 { continue; }
        let look = lands[ledge.land ?? 0];
        // One that gives way trembles, and then drops
        let gone = ledge.on ?? 0.0;
        if gone > 0.75 { ledge.y += (gone - 0.75) * (gone - 0.75) * 4.0; } else if gone > 0.0 { ledge.y += 0.006 * sin(this.time * 60.0); }
        if ledge.y > 1.6 { continue; }
        let x = ledge.x;
        let w = ledge.w * 5.0;
        let middle = x * 5.0 + w / 2;
        let top = -(ledge.y + 0.052) * 5.0;
        solid_block(#{ x: middle, y: top - 5.25, z: -0.5, w: w, h: 10.0, d: 2.4, round: 0.16, color: look.dirt, look: "rock" });
        solid_block(#{ x: middle, y: top - 0.17, z: -0.5, w: w + 0.12, h: 0.34, d: 2.6, round: 0.14, color: look.grass, look: "grass" });
        // Grass that hangs over the edge, ledges of rock that stand out from the cliff, and boulders with foam where it meets the sea
        let same = abs((ledge.w * 9973.0).to_int()); let count = max((w / 0.42).to_int(), 1);
        for k in 0..count { let long = 0.22 + luck(same + k * 7) * 0.34; solid_ball(#{ x: middle - w / 2.0 + (k + 0.5) * w / count, y: top - 0.3, z: 0.72, w: w / count * 1.15, h: long * 1.6, d: 0.24, color: look.grass, look: if look.kinds == ["lift"] { "plain" } else { "grass" } }); }
        for k in 0..max((w / 0.8).to_int(), 1) { let big = 0.5 + luck(same + k * 3) * 0.6; let rx = middle + (luck(same + k * 11) - 0.5) * max(w - big, 0.0); let ry = top - 0.95 - luck(same + k * 5) * 3.6; solid_block(#{ x: rx, y: ry, z: 0.66, w: big, h: big * 0.5, d: 0.34, round: 0.12, turn: luck(k + same) * 24 - 12, roll: luck(k * 5 + same) * 12 - 6, color: mix(look.dirt, "#ffffff", 0.1), look: "rock" }); if k % 2 == 0 { solid_ball(#{ x: rx, y: ry + big * 0.26, z: 0.68, w: big * 0.8, h: 0.12, d: 0.3, color: look.grass, look: "grass" }); } }
        for k in 0..(w / 0.55).to_int() + 3 { let q = 0.55 + luck(same + k * 9) * 0.35 + wave(1.1, k * 1.3 + n) * 0.06; solid_ball(#{ x: middle - w / 2.0 - 0.35 + k * 0.55, y: -6.25, z: 0.95 + (k % 2) * 0.12, w: q * 1.5, h: 0.1, d: q * 0.7, color: fade("#ffffff", 0.75) }); }
        for e in [-1, 1] { for k in 0..3 { let q = 0.5 + wave(1.0, k * 2.0 + e) * 0.05; solid_ball(#{ x: middle + e * (w / 2.0 + 0.1), y: -6.25, z: 0.3 - k * 0.75, w: q, h: 0.1, d: 0.95, color: fade("#ffffff", 0.7) }); } }
        for k in 0..3 { let big = 0.45 + luck(same + k * 13) * 0.45; solid_ball(#{ x: middle + (k - 1) * w * 0.42 + luck(same + k) * 0.3, y: -6.22, z: 0.8, w: big * 1.3, h: big, d: big, turn: k * 50, color: mix(look.dirt, "#1a1040", 0.15), look: "rock" }); }
        // What grows on it is always the same, however far it has come
        let kind = abs((ledge.w * 9973.0).to_int()) % 4;
        let at = x * 5.0 + w * (0.3 + kind * 0.12);
        if kind != 0 {
            solid_tree(#{ x: at, y: top - 0.04, z: -1.25, w: 1.35, h: 1.6, color: look.leaves, trunk: "trunk", seed: kind + (ledge.w * 997.0).to_int() % 9 });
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
        switch ledge.kind ?? "" {
            "spring" => {
                // A toadstool, squashed for a moment by whoever it throws
                let sx = (x + ledge.w - 0.11) * 5.0;
                let low = if this.sprung && abs(ledge.x + ledge.w - this.far - 0.25) < 0.4 { max(0.4, min(1.0, abs(this.up + 1.62) * 1.5)) } else { 1.0 + 0.04 * wave(2.0, n) };
                solid_can(#{ x: sx, y: top + 0.12 * low, z: 0.0, w: 0.4, h: 0.3 * low, color: "#fff3e0" });
                solid_ball(#{ x: sx, y: top + 0.3 * low, z: 0.0, w: 1.15, h: 0.55 * low, d: 1.0, color: "berry" });
                for d in [[-0.26, 0.2], [0.12, 0.3], [0.34, 0.12]] { solid_ball(#{ x: sx + d[0], y: top + 0.44 * low, z: d[1], w: 0.17, h: 0.13, d: 0.14, color: "#ffffff" }); }
            }
            "crumb" => { for c in 0..3 { solid_ball(#{ x: middle + (c - 1) * w * 0.3, y: top - 0.55 - (c % 2) * 0.5, z: 0.69, w: 0.09, h: 0.75, d: 0.12, roll: 35 - c * 40, color: "#3a2620" }); } }
            "lift" => { for c in [-1, 1] { solid_ball(#{ x: middle + c * w * 0.36, y: top + 0.03, z: 0.55, w: 0.28, h: 0.2, d: 0.28, color: "gold", look: "glow" }); } }
            _ => solid_ball(#{ x: x * 5.0 + w * 0.85, y: top + 0.05, z: -1.2, w: 0.5, h: 0.4, d: 0.5, color: look.dirt, look: "stone" })
        }
    }
    for berry in this.berries {
        if berry.x - this.far > 1.3 { break; }
        let y = -(berry.y + 0.02) * 5.0 + 0.06 * wave(1.6, berry.x * 3.0);
        solid_ball(#{ x: berry.x * 5.0, y: y, z: 0.0, size: if berry.gold { 0.42 } else { 0.32 }, color: if berry.gold { "gold" } else { "berry" }, look: if berry.gold { "glow" } else { "plain" } });
        solid_ball(#{ x: berry.x * 5.0 + 0.05, y: y + 0.2, z: 0.0, w: 0.2, h: 0.06, d: 0.1, roll: 30, color: "leaves" });
    }
    // A flag every 50 meters, on a tall pole out of the water
    let first = max((this.far / 10.0).to_int(), 1);
    for n in first..first + 2 {
        let fx = n * 10.0 + 0.25;
        if fx < this.far - 0.2 || fx > this.far + 1.3 { continue; }
        solid_can(#{ x: fx * 5.0, y: -4.6, z: -2.2, w: 0.1, h: 5.8, color: "#ffffff" });
        solid_block(#{ x: fx * 5.0 + 0.62, y: -2.1, z: -2.2, w: 1.2, h: 0.7, d: 0.05, turn: 8.0 * wave(1.4, n), color: "berry" });
        let spot = on_screen(fx * 5.0 + 0.62, -2.1, -2.1);
        if spot != () { text("" + n * 50, spot.x, spot.y, 0.07, "#ffffff"); }
    }
    this.draw_top();
    // Fished out of the water: it floats on a plank, seeing stars
    if this.over {
        let bob = wave(1.3, 0.0) * 0.07;
        solid_block(#{ x: by + 1.45, y: -5.72 + bob, z: 2.6, w: 1.7, h: 0.16, d: 0.8, round: 0.05, roll: wave(1.0, 1.0) * 5.0, color: "trunk", look: "wood", seed: 1 });
        solid_goo(#{ name: "afloat", x: by + 1.45, y: -5.64 + bob, z: 2.6, w: 0.95, h: 0.72, turn: 12, roll: wave(1.0, 1.0) * 5.0, color: "goo", mood: "dizzy" });
        for i in 0..3 { let a = i * 2.1 + wave(0.35, 0.0) * 3.1; solid_star(#{ x: by + 1.45 + sin(a) * 0.62, y: -4.72 + bob + cos(a) * 0.1, z: 2.6 + cos(a) * 0.3, size: 0.24, d: 0.09, roll: a * 40.0, color: "#ffd34d" }); }
        return;
    }
    // (It leans and stretches by itself as it goes, and runs with its eyes on the way ahead)
    if this.float > 0.0 {
        let y = -(this.y - 0.01) * 5.0;
        solid_goo(#{ name: "goo", x: by + 1.25, y: y - 0.32, z: 0.0, w: 0.66, h: 0.6, turn: 20, color: "goo", mood: "surprised" });
        solid_ball(#{ x: by + 1.25, y: y, z: 0.0, size: 1.15 + 0.04 * wave(2.0, 0.0), color: fade("#d8f1ff", 0.35) });
        return;
    }
    let mood = if this.up > 0.9 { "worried" } else if this.up < -0.2 { "joy" } else { "happy" };
    solid_goo(#{ name: "goo", x: by + 0.25 * 5.0, y: -(this.y + 0.055) * 5.0, z: 0.0, w: 0.74, h: 0.68, turn: 20, color: "goo", mood: mood });
}

// How far, how many bubbles are left, and the berries to the next one
fn draw_top() {
    for i in 0..this.saves { let s = 0.085 * grow("bubble" + i); let y = 0.085 + 0.004 * wave(1.1, i); oval(0.075 + i * 0.1 - s / 2.0, y - s / 2.0, s, s, fade("#ffffff", 0.55)); goo(#{ name: "spare" + i, x: 0.075 + i * 0.1 - s * 0.32, y: y - s * 0.32, size: s * 0.64, color: "goo", foot: 0 }); }
    rect(0.018, 0.143, 0.378, 0.044, 0.022, "#1d153890");
    for i in 0..10 { let on = i < this.eaten % 10; let s = if on { 0.03 } else { 0.02 }; plain_oval(0.045 + i * 0.036 - s / 2.0, 0.165 - s / 2.0, s, s, if on { "berry" } else { "#ffffff90" }); }
    text_right("" + this.score() + " m", 0.96, 0.085, 0.085, "ink");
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
