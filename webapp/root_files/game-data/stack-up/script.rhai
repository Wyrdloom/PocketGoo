// Stack Up: drop each sliding block on the one below. What hangs over is cut off.
// `blocks` is the tower from the bottom, each with its left and back edges (x and z) and its width and depth (w and d).
// `block` is the one sliding in, and `falling` is the piece cut off last.

fn start(puzzle) {
    let first = #{ x: 0.25, z: 0.25, w: 0.5, d: 0.5 };
    #{ blocks: [first], block: #{ x: -0.6, z: 0.25, w: 0.5, d: 0.5 }, way: 1.0, view: 0.0, falling: (), perfect: 0, over: false }
}

fn tall() { 0.1 }

fn speed() { min(0.65 + this.blocks.len() * 0.02, 1.4) }

// Blocks slide along x and z in turn: the names of the edge and size on the one it's sliding along.
fn along() { if this.blocks.len() % 2 == 1 { ["x", "w"] } else { ["z", "d"] } }

fn drop() {
    if this.over { return false; }
    let edge = this.along()[0];
    let size = this.along()[1];
    let on = this.blocks[this.blocks.len() - 1];
    let block = this.block;
    let left = max(block[edge], on[edge]);
    let right = min(block[edge] + block[size], on[edge] + on[size]);
    let y = this.blocks.len();
    if right - left <= 0.005 {
        this.falling = block;
        this.falling += #{ y: y, down: 0.0, speed: 0.0 };
        this.over = true;
        shake(0.6);
        sound("miss");
        return true;
    }
    // Close enough is a perfect drop, which loses nothing, and three in a row grow the block back a little.
    if abs(block[edge] - on[edge]) < setting("close") {
        this.perfect += 1;
        block = on;
        if this.perfect % 3 == 0 {
            block[size] = min(on[size] + 0.05, 0.5);
            block[edge] -= (block[size] - on[size]) / 2.0;
        }
        sound("perfect");
    } else {
        this.perfect = 0;
        let cut = block;
        if block[edge] < on[edge] { cut[size] = on[edge] - block[edge]; } else { cut[size] = block[edge] + block[size] - right; cut[edge] = right; }
        this.falling = cut;
        this.falling += #{ y: y, down: 0.0, speed: 0.0 };
        block[edge] = left;
        block[size] = right - left;
        sound("drop");
    }
    this.blocks.push(block);
    if this.perfect > 0 {
        this.look();
        let at = on_screen(block.x + block.w / 2 - 0.5, y * tall(), block.z + block.d / 2 - 0.5);
        for i in 0..3 { burst(at.x + (i - 1) * block.w * 0.35, at.y, "goo" + (y % 6 + 1), 8); }
        rise(if this.perfect > 1 { "Perfect x" + this.perfect } else { "Perfect" }, at.x, at.y - 0.12, 0.09, "ink");
    }
    // The next one slides in from far off, along the other way.
    let next = block;
    next[this.along()[0]] -= 0.95;
    this.block = next;
    this.way = 1.0;
    true
}

fn on_press(x, y) { this.drop() }

fn on_key(key) { if key == " " || key == "Enter" || key == "ArrowDown" { this.drop() } else { false } }

fn on_frame(seconds) {
    if this.falling != () {
        this.falling.speed += seconds * 5.0;
        this.falling.down += this.falling.speed * seconds;
        if this.falling.down > 2.0 { this.falling = (); }
    }
    let want = max((this.blocks.len() - 4) * tall(), 0.0);
    this.view += (want - this.view) * min(seconds * 6.0, 1.0);
    if this.over { return this.falling != (); }
    let edge = this.along()[0];
    let middle = this.blocks[this.blocks.len() - 1][edge];
    this.block[edge] += this.speed() * this.way * seconds;
    if this.block[edge] > middle + 0.95 { this.way = -1.0; }
    if this.block[edge] < middle - 0.95 { this.way = 1.0; }
    true
}

fn score() { this.blocks.len() - 1 }

fn finished() { if this.over { "Down it comes. You stacked " + this.score() + "." } else { false } }

fn status() { if this.perfect > 1 { "Perfect, " + this.perfect + " in a row!" } else if this.perfect == 1 { "Perfect!" } else { "" } }

// From above one corner, so both ways to slide show, moving up with the tower.
fn look() { camera_flat(2.0, 2.0 + this.view, 2.0, 0.0, 0.1 + this.view, 0.0, 1.75); }

// A slab of goo, with a face on the side towards you
fn block(b, y, n) {
    let wide = min(b.w * 0.3, 0.075);
    let blink = max(0.12, min(1.0, (1.0 - abs(wave(0.8, n * 1.7))) * 22.0));
    for s in [-1, 1] {
        let x = b.x + b.w / 2 - 0.5 + s * wide;
        let z = b.z + b.d - 0.5;
        solid_ball(#{ x: x, y: y + tall() * 0.22, z: z, w: 0.055, h: 0.06 * blink, d: 0.03, color: "#ffffff" });
        if blink > 0.4 { solid_ball(#{ x: x + 0.004, y: y + tall() * 0.3, z: z + 0.013, w: 0.03, h: 0.034 * blink, d: 0.02, color: "ink" }); }
    }
    solid_block(#{ x: b.x + b.w / 2 - 0.5, y: y, z: b.z + b.d / 2 - 0.5, w: b.w, h: tall() * 0.98, d: b.d, round: 0.035, color: fade("goo" + (n % 6 + 1), 0.86), look: "jelly" });
}

fn draw() {
    this.look();
    // A grassy hilltop with a stone plate on it, flowers, and a goo watching from the edge
    solid_can(#{ y: -1.16, w: 1.62, h: 2.0, round: 0.04, color: "rock", look: "stone" });
    solid_can(#{ y: -0.14, w: 1.7, h: 0.12, round: 0.06, color: "ground", look: "grass" });
    solid_can(#{ y: -0.075, w: 0.98, h: 0.05, round: 0.02, color: "plate" });
    if this.view < 1.6 {
        for i in 0..9 {
            let a = i * 0.7 + 0.35;
            let far = 0.62 + (i * 5 % 3) * 0.05;
            let bend = wave(1.2, i * 0.9) * 8.0;
            let x = sin(a) * far;
            let z = cos(a) * far;
            if i % 3 == 2 { solid_ball(#{ x: x, y: -0.075, z: z, w: 0.06, h: 0.04, d: 0.05, turn: i * 50.0, color: "#a39bb5", look: "stone" }); }
            else { solid_can(#{ x: x, y: -0.045, z: z, w: 0.012, h: 0.08, roll: bend, color: "leaf" }); solid_ball(#{ x: x - bend * 0.0007, y: 0.005, z: z, w: 0.06, h: 0.045, d: 0.06, color: "goo" + (i % 6 + 1) }); }
        }
        let watch = if this.over { "sad" } else if this.perfect > 1 { "joy" } else { "happy" };
        solid_goo(#{ name: "fan", x: 0.66, y: -0.08, z: -0.24, w: 0.2, h: 0.19, turn: 45, color: "goo5", mood: watch });
    }
    let from = max((this.view / tall()).to_int() - 9, 0);
    let last = this.blocks.len() - 1;
    // The newest one lands with a little squash.
    let land = changed("land", last) * 0.02;
    for n in from..last + 1 { block(this.blocks[n], n * tall() - (if n == last { land } else { 0.0 }), n); }
    if this.falling != () { block(this.falling, this.falling.y * tall() - this.falling.down, this.falling.y); }
    if !this.over { block(this.block, (last + 1) * tall() + 0.03, last + 1); }
}
