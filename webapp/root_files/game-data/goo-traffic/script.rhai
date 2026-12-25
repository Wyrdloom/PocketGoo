// Goo Traffic. Each of `cars` is #{ row, col, len, down }, from its top left square, and the first is the goo's. `held` is the
// car being slid, and `grip` is how far along it the finger is. The puzzle's `moves` is the fewest slides it takes, and its `solution` has them.
// `tip` is the slide a hint shows: #{ car, to, more }.

fn start(puzzle) {
    #{ cars: puzzle.cars, exit: puzzle.exit, least: puzzle.moves, slides: 0, held: -1, grip: 0, from: 0, by_key: false, out: 0, tip: (), hints: 0 }
}

fn car_at(r, c) {
    for i in 0..this.cars.len() {
        let car = this.cars[i];
        if if car.down { c == car.col && r >= car.row && r < car.row + car.len } else { r == car.row && c >= car.col && c < car.col + car.len } { return i; }
    }
    -1
}

/* ---- A hint first shows the car to slide, and then where to ---- */
fn on_button(id) {
    if this.tip != () { if this.tip.more { return false; } this.tip.more = true; sound("idea"); return "keep"; }
    this.held = -1; this.by_key = false;
    let next = car_to_slide(this.cars, 6);
    // (With the way open, the goo only has to drive)
    if next == () { next = [0, 4]; }
    this.tip = #{ car: next[0], to: next[1], more: false };
    this.hints = (this.hints ?? 0) + 1;
    sound("idea");
    "keep"
}
fn shows(id) { this.out == 0 }

fn along(i) { if this.cars[i].down { this.cars[i].row } else { this.cars[i].col } }

// Slides a car toward a place, as far as it can go. True when it moved.
fn slide(i, to) {
    let car = this.cars[i];
    let at = this.along(i);
    let moved = false;
    while at != to {
        let step = if to > at { 1 } else { -1 };
        let edge = if step > 0 { at + car.len } else { at - 1 };
        if edge < 0 || edge >= 6 || this.car_at(if car.down { edge } else { car.row }, if car.down { car.col } else { edge }) >= 0 { break; }
        at += step;
        if car.down { this.cars[i].row = at; } else { this.cars[i].col = at; }
        moved = true;
    }
    if moved { sound("slide"); this.tip = (); }
    if i == 0 && at == 4 && this.out == 0 { this.out = 1; this.held = -1; sound("out"); }
    moved
}

// Counts a slide once a car stands somewhere else than it did, and takes it back when it returns.
fn count(i, was) {
    if was == this.from && this.along(i) != this.from { this.slides += 1; }
    else if was != this.from && this.along(i) == this.from { this.slides -= 1; }
}

fn on_drag(row, col, first) {
    if this.out > 0 { return false; }
    if first {
        this.by_key = false;
        this.held = this.car_at(row, col);
        if this.held >= 0 { this.from = this.along(this.held); this.grip = (if this.cars[this.held].down { row } else { col }) - this.from; }
        return "keep";
    }
    let i = this.held;
    if i < 0 || this.by_key { return "keep"; }
    let was = this.along(i);
    if !this.slide(i, (if this.cars[i].down { row } else { col }) - this.grip) { return "keep"; }
    this.count(i, was);
    true
}

fn on_drag_end() { this.held = -1; this.by_key = false; "keep" }

fn on_tap(row, col) {
    if this.out > 0 { return false; }
    let i = this.car_at(row, col);
    if this.held >= 0 || i < 0 { this.held = -1; this.by_key = false; return "keep"; }
    this.held = i; this.by_key = true; this.from = this.along(i);
    sound("tap");
    "keep"
}

fn on_key(key) {
    if this.held < 0 || !this.by_key { return false; }
    let down = this.cars[this.held].down;
    let step = switch key { "ArrowUp" if down => -1, "ArrowDown" if down => 1, "ArrowLeft" if !down => -1, "ArrowRight" if !down => 1, "ArrowUp" | "ArrowDown" | "ArrowLeft" | "ArrowRight" => 0, _ => 9 };
    if step == 9 { return false; }
    let i = this.held;
    let was = this.along(i);
    if step == 0 || !this.slide(i, was + step) { sound("no"); return "keep"; }
    this.count(i, was);
    true
}

fn stars() { let used = this.slides + (this.hints ?? 0); if used <= this.least { 3 } else if used <= this.least * 3 / 2 + 1 { 2 } else { 1 } }

fn finished() { if this.out > 0 { #{ won: true, text: if this.slides <= this.least { "Out in " + counted(this.slides, "slide") + ", the fewest there are!" + with_hints(this.hints) } else { "Out in " + counted(this.slides, "slide") + ". It can be done in " + this.least + "." + with_hints(this.hints) } } } else { false } }

fn status() { this.slides + (if this.slides == 1 { " slide" } else { " slides" }) + ". It can be done in " + this.least }

fn describe(row, col) {
    let i = this.car_at(row, col);
    if i < 0 { return "Empty"; }
    let car = this.cars[i];
    (if i == 0 { "The goo's car" } else if car.len == 3 { "Truck " + i } else { "Car " + i }) + (if car.down { ", slides up and down" } else { ", slides left and right" }) + (if this.held == i && this.by_key { ", held" } else { "" })
}

/* ---- What a demo does next: the slide, shown as a hint shows it ---- */
fn next_press() {
    if this.out > 0 { return (); }
    let next = car_to_slide(this.cars, 6);
    if next == () { next = [0, 4]; }
    let car = this.cars[next[0]]; let by = next[1] - this.along(next[0]);
    this.tip = #{ car: next[0], to: next[1], more: true };
    #{ act: ["drag", car.row, car.col, car.row + if car.down { by } else { 0 }, car.col + if car.down { 0 } else { by }], aim: 1.0 }
}

/* ---- Drawing ---- */

// The middle of the board is at 0, 0. X goes right, Y up, and Z towards the player.
fn look() { camera_flat(0.25, 12.0, 5.0, 0.25, 0.0, 0.0, 7.6); }

fn draw() {
    look();
    sky("sky", "low");
    solid_block(#{ x: 0, y: -0.75, z: 0, w: 30, h: 1, d: 30, color: "grass", look: "grass" });
    solid_block(#{ x: 0, y: -0.2, z: 0, w: 6.1, h: 0.2, d: 6.1, color: "lot", look: "road" });
    // The road out, and the kerb around the rest
    let ez = this.exit - 2.5;
    solid_block(#{ x: 9.4, y: -0.22, z: ez, w: 13.0, h: 0.2, d: 1.15, color: "road", look: "road" });
    for k in 0..15 { solid_block(#{ x: 3.7 + k * 0.8, y: -0.115, z: ez, w: 0.4, h: 0.02, d: 0.07, color: "yellow" }); }
    solid_block(#{ x: 0, y: -0.05, z: -3.2, w: 6.7, h: 0.4, d: 0.28, round: 0.06, color: "kerb", look: "stone" });
    solid_block(#{ x: 0, y: -0.05, z: 3.2, w: 6.7, h: 0.4, d: 0.28, round: 0.06, color: "kerb", look: "stone" });
    solid_block(#{ x: -3.2, y: -0.05, z: 0, w: 0.28, h: 0.4, d: 6.7, round: 0.06, color: "kerb", look: "stone" });
    let up = this.exit;
    let below = 5 - this.exit;
    solid_block(#{ x: 3.2, y: -0.05, z: -3.0 + up / 2.0 - 0.1, w: 0.28, h: 0.4, d: up + 0.1, round: 0.06, color: "kerb", look: "stone" });
    solid_block(#{ x: 3.2, y: -0.05, z: 3.0 - below / 2.0 + 0.1, w: 0.28, h: 0.4, d: below + 0.1, round: 0.06, color: "kerb", look: "stone" });
    for i in 0..7 { for k in 0..7 { solid_block(#{ x: i - 3.0, y: -0.095, z: k - 3.0, w: 0.22, h: 0.012, d: 0.045, color: "paint" }); solid_block(#{ x: i - 3.0, y: -0.095, z: k - 3.0, w: 0.045, h: 0.012, d: 0.22, color: "paint" }); } }
    // Trees and bushes around it
    for i in 0..9 {
        for side in [-1, 1] {
            let x = -4.6 + i * 1.15 + (i % 2) * 0.25;
            let z = side * (4.25 + (i * 7 % 3) * 0.3);
            if i % 3 == 1 { solid_ball(#{ x: x, y: 0.0, z: z, w: 0.9, h: 0.8, color: "leaves", look: "grass" }); }
            else { solid_tree(#{ x: x, y: -0.27, z: z, w: 1.15, h: 1.75, color: "leaves", trunk: "trunk", seed: i * 2 + side }); }
        }
    }
    for i in 0..this.cars.len() { this.draw_car(i); }
    this.draw_tip();
    rect(0.03, 0.035, 0.44, 0.09, 0.045, "shade");
    text(this.slides + (if this.slides == 1 { " slide" } else { " slides" }), 0.25, 0.083, 0.052, "light");
    rect(0.72, 0.035, 0.25, 0.09, 0.045, "shade");
    for k in 0..3 { picture("star", 0.735 + k * 0.074, 0.044, 0.07, 0.07, if k < this.stars() { "yellow" } else { "faint" }); }
}

// The car a hint means, and then where it goes
fn draw_tip() {
    if this.tip == () { return; }
    let car = this.cars[this.tip.car];
    let at = if this.tip.more { this.tip.to } else { this.along(this.tip.car) };
    let lift = 0.05 + 0.03 * wave(1.6, 0);
    let mid = at + (car.len - 1) / 2.0 - 2.5; let line = (if car.down { car.col } else { car.row }) - 2.5;
    solid_block(#{ x: if car.down { line } else { mid }, y: -0.06, z: if car.down { mid } else { line }, w: if car.down { 0.98 } else { car.len - 0.02 }, h: 0.05 + lift * 0.4, d: if car.down { car.len - 0.02 } else { 0.98 }, round: 0.02, color: "yellow", look: "glow" });
    if this.tip.more { draw_way(if car.down { line } else { this.along(this.tip.car) + (car.len - 1) / 2.0 - 2.5 }, 1.0, if car.down { this.along(this.tip.car) + (car.len - 1) / 2.0 - 2.5 } else { line }, if car.down { if at > car.row { 2 } else { 0 } } else if at > car.col { 1 } else { 3 }, "yellow"); }
}

fn draw_car(i) {
    let car = this.cars[i];
    let long = car.len - 0.14;
    let away = if i == 0 { glide("away", if this.out > 0 { 4 } else { 0 }) } else { 0.0 };
    // (From the middle of its first square)
    let r = glide("r" + i, car.row) + (if car.down { (car.len - 1) / 2.0 } else { 0.0 });
    let c = glide("c" + i, car.col) + (if car.down { 0.0 } else { (car.len - 1) / 2.0 }) + away;
    let x = c - 2.5;
    let z = r - 2.5;
    let held = if this.held == i { 1.0 } else { 0.0 };
    let y = 0.06 + glide("up" + i, held) * 0.1;
    let color = if i == 0 { "hero" } else { "c" + ((i - 1) % 11 + 1) };
    // Everything is placed along the car and across it, then turned the way it faces. Cars drive to the right, or up.
    let turn = if car.down { 90 } else { 0 };
    let ax = if car.down { 0.0 } else { 1.0 };
    let az = if car.down { -1.0 } else { 0.0 };
    let flip = if car.down && i % 2 == 0 || !car.down && i % 3 == 1 { -1.0 } else { 1.0 };
    ax *= flip; az *= flip;
    let part = |along, across, high, w, h, d, round, color| #{ x: x + ax * along - az * across, y: y + high, z: z + az * along + ax * across, w: w, h: h, d: d, round: round, turn: turn, color: color };
    if held > 0.0 && this.by_key { solid_block(#{ x: x, y: -0.07, z: z, w: long + 0.12, h: 0.05, d: 0.95, round: 0.02, turn: turn, color: "hold", look: "glow" }); }
    for e in [-1, 1] { for s in [-1, 1] {
        solid_can(#{ x: x + ax * e * (long / 2 - 0.36) - az * s * 0.38, y: y + 0.02, z: z + az * e * (long / 2 - 0.36) + ax * s * 0.38, w: 0.36, h: 0.12, tilt: 90, turn: turn, round: 0.03, color: "wheel" });
    } }
    if car.len == 3 && i % 2 == 0 {
        // A bus, with windows all along it
        solid_block(part.call(0.0, 0.0, 0.34, long, 0.62, 0.8, 0.12, color));
        solid_block(part.call(0.02, 0.0, 0.44, long - 0.2, 0.2, 0.83, 0.02, "glass"));
        solid_block(part.call(long / 2 - 0.03, 0.0, 0.44, 0.08, 0.26, 0.64, 0.02, "glass"));
        // (Its riders stand up through the hatches to see what the holdup is)
        for k in 0..3 {
            solid_block(part.call(-0.8 + k * 0.7, 0.0, 0.67, 0.46, 0.05, 0.46, 0.02, mix(color, "light", 0.55)));
            let up = part.call(-0.8 + k * 0.7, 0.0, 0.66, 0.0, 0.0, 0.0, 0, color);
            solid_goo(#{ name: "rider" + i + "-" + k, x: up.x, y: up.y, z: up.z, w: 0.36, h: 0.3 + 0.05 * wave(0.8, i + k * 2.1), turn: 40, color: ["riderA", "riderB", "riderC"][(i + k) % 3], mood: if held > 0.0 { "surprised" } else { ["happy", "joy", "sleepy"][(i / 2 + k) % 3] } });
        }
    } else if car.len == 3 {
        // A truck: a cab, and a box behind it
        solid_block(part.call(0.0, 0.0, 0.06, long - 0.06, 0.12, 0.66, 0.03, "wheel"));
        solid_block(part.call(-0.38, 0.0, 0.46, long - 0.84, 0.78, 0.8, 0.06, mix(color, "light", 0.7)));
        solid_block(part.call(-0.38, 0.0, 0.46, long - 1.25, 0.8, 0.82, 0.04, color));
        solid_block(part.call(long / 2 - 0.36, 0.0, 0.32, 0.68, 0.52, 0.76, 0.12, color));
        solid_block(part.call(long / 2 - 0.22, 0.0, 0.46, 0.42, 0.2, 0.79, 0.04, "glass"));
        solid_block(part.call(long / 2 - 0.02, 0.0, 0.45, 0.06, 0.2, 0.62, 0.02, "glass"));
    } else {
        solid_block(part.call(0.0, 0.0, 0.17, long, 0.3, 0.8, 0.13, color));
        if i == 0 {
            // The goo's car has no roof
            solid_block(part.call(-0.12, 0.0, 0.31, 0.95, 0.06, 0.62, 0.03, "wheel"));
            solid_block(part.call(0.42, 0.0, 0.42, 0.06, 0.26, 0.64, 0.02, fade("light", 0.55)));
            solid_goo(#{ name: "hero", x: x - 0.12, y: y + 0.24, z: z, w: 0.66, h: 0.66, turn: 40, color: mix("hero", "light", 0.25), mood: if this.out > 0 { "joy" } else { "happy" }, wears: ["sunglasses"] });
            solid_block(part.call(0.0, 0.0, 0.165, long + 0.01, 0.05, 0.81, 0.02, "light"));
        } else {
            // Somebody at every wheel, who minds being pushed about
            solid_block(part.call(-0.12, 0.0, 0.31, 0.95, 0.06, 0.62, 0.03, "wheel"));
            solid_block(part.call(0.42, 0.0, 0.4, 0.06, 0.2, 0.64, 0.02, fade("light", 0.55)));
            let body = 0.5 + (i * 7 % 3) * 0.05;
            solid_goo(#{ name: "driver" + i, x: x - ax * 0.12, y: y + 0.24, z: z - az * 0.12, w: body, h: body, turn: 40, color: mix(color, "light", 0.35), mood: if held > 0.0 { "surprised" } else { ["happy", "sleepy", "worried", "happy"][i % 4] } });
            if i % 3 == 0 { solid_block(part.call(0.0, 0.0, 0.33, long - 0.1, 0.02, 0.16, 0.005, "light")); }
        }
    }
    for s in [-1, 1] {
        solid_ball(part.call(long / 2 - 0.02, s * 0.25, 0.2, 0.09, 0.13, 0.15, 0, "lamp"));
        solid_block(part.call(-long / 2 + 0.01, s * 0.25, 0.22, 0.05, 0.08, 0.16, 0.01, "tail"));
    }
}
