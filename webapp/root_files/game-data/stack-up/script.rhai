// Stack Up: drop each sliding block on the one below. What hangs over is cut off.
// `blocks` is the tower from the bottom, each with its left and back edges (x and z) and its width and depth (w and d).
// `block` is the one sliding in, and `falling` is the piece cut off last. `kind` is how the sliding one moves: "" plainly,
// "back" from the other side, "dozy" slowly, "quick", or "wavy", fast and slow by turns. `helps` is how many misses are caught.

fn start(puzzle) {
    let first = #{ x: 0.25, z: 0.25, w: 0.5, d: 0.5 };
    #{ blocks: [first], block: #{ x: -0.6, z: 0.25, w: 0.5, d: 0.5 }, way: 1.0, view: 0.0, falling: (), perfect: 0, over: false, helps: 1, kind: "", slid: 0.0, told: [], friends: 0, best_run: 0 }
}

fn tall() { 0.1 }

// How many blocks there are between one friend in a balloon and the next
fn apart() { 10 }

fn speed() {
    let plain = min(0.62 + this.blocks.len() * 0.016, 1.3);
    plain * switch this.kind { "dozy" => 0.6, "quick" => 1.3, "wavy" => 1.0 + 0.55 * sin(this.slid * 5.0), _ => 1.0 }
}

// Blocks slide along x and z in turn: the names of the edge and size on the one it's sliding along.
fn along() { if this.blocks.len() % 2 == 1 { ["x", "w"] } else { ["z", "d"] } }

// How the next one comes: always plainly at first, then with something new every few floors
fn pick_kind() {
    let n = this.blocks.len();
    let all = ["", ""];
    if n > 5 { all.push("back"); }
    if n > 12 { all.push("dozy"); }
    if n > 17 { all.push("quick"); }
    if n > 24 { all.push("wavy"); all.push("back"); }
    let kind = pick(all);
    if n == 6 { "back" } else if n == 13 { "dozy" } else if n == 18 { "quick" } else if n == 25 { "wavy" } else { kind }
}

// Sends one in from far off, along the way whose turn it is
fn send(size_of) {
    this.kind = this.pick_kind();
    this.slid = 0.0;
    let next = size_of;
    let from_back = this.kind == "back";
    next[this.along()[0]] += if from_back { 0.95 } else { -0.95 };
    this.block = next;
    this.way = if from_back { -1.0 } else { 1.0 };
    if this.kind != "" && !this.told.contains(this.kind) {
        this.told.push(this.kind);
        rise(switch this.kind { "back" => "The other way!", "dozy" => "A sleepy one", "quick" => "A quick one!", _ => "Fast and slow!" }, 0.5, 0.34, 0.085, "light");
    }
}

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
        this.perfect = 0;
        shake(0.6);
        sound("miss");
        if this.helps == 0 { this.over = true; return true; }
        // One that misses is lost, but a helper sends another
        this.helps -= 1;
        rise("Try that one again!", 0.5, 0.34, 0.075, "light");
        this.send(on);
        return true;
    }
    // Close enough is a perfect drop, which loses nothing, and from the third in a row each one grows the block back a little.
    if abs(block[edge] - on[edge]) < setting("close") {
        this.perfect += 1;
        this.best_run = max(this.best_run, this.perfect);
        block = on;
        if this.perfect > 2 {
            block[size] = min(on[size] + 0.03, 0.5);
            block[edge] -= (block[size] - on[size]) / 2.0;
        }
        sound("perfect" + min(this.perfect, 6));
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
        rise(if this.perfect > 2 { "Perfect x" + this.perfect + ", wider!" } else if this.perfect > 1 { "Perfect x2" } else { "Perfect" }, at.x, at.y - 0.12, 0.08, "ink");
    }
    if y % apart() == 0 {
        // As high as a friend's balloon: they stay to catch a miss
        this.friends += 1;
        if this.helps < 3 { this.helps += 1; }
        fireworks(["goo1", "goo3", "goo4", "goo5"], 0.45);
        rise("" + y + " high!", 0.5, 0.3, 0.12, "light");
        sound("friend");
    }
    this.send(block);
    true
}

// (A block that's only just come in can't have reached the tower yet, so that's the second tap of two by mistake)
fn early() { this.slid < 0.25 }
fn on_press(x, y) { if this.early() { false } else { this.drop() } }

fn on_key(key) { if key == " " || key == "Enter" || key == "ArrowDown" { !this.early() && this.drop() } else { false } }

fn on_frame(seconds) {
    if demo() { this.demo_frame(seconds); }
    if this.falling != () {
        this.falling.speed += seconds * 5.0;
        this.falling.down += this.falling.speed * seconds;
        if this.falling.down > 2.0 { this.falling = (); }
    }
    let want = max((this.blocks.len() - 4) * tall(), 0.0);
    this.view += (want - this.view) * min(seconds * 6.0, 1.0);
    if this.over { return this.falling != (); }
    this.slid += seconds;
    let edge = this.along()[0];
    let middle = this.blocks[this.blocks.len() - 1][edge];
    this.block[edge] += this.speed() * this.way * seconds;
    if this.block[edge] > middle + 0.95 { this.way = -1.0; }
    if this.block[edge] < middle - 0.95 { this.way = 1.0; }
    true
}

fn score() { this.blocks.len() - 1 }

fn finished() { if this.over && !demo() { "Down it comes. You stacked " + this.score() + (if this.best_run > 2 { ", with " + this.best_run + " perfect in a row." } else { "." }) } else { false } }

fn status() {
    let left = apart() - this.score() % apart();
    if this.perfect == 2 { "One more perfect drop makes it wider" } else if this.perfect > 2 { "Wider with each perfect drop!" } else { "" + left + " more to the next balloon" }
}

// From above one corner, so both ways to slide show, moving up with the tower.
fn look() { camera_flat(2.0, 2.0 + this.view, 2.0, 0.0, 0.1 + this.view, 0.0, 1.75); }

// A slab of goo, with a face on the side towards you. `awake` is how far its eyes open
fn block(b, y, n, awake) {
    let wide = min(b.w * 0.3, 0.075);
    let blink = max(0.12, min(awake, (1.0 - abs(wave(0.8, n * 1.7))) * 22.0));
    for s in [-1, 1] {
        let x = b.x + b.w / 2 - 0.5 + s * wide;
        let z = b.z + b.d - 0.5;
        solid_ball(#{ x: x, y: y + tall() * 0.22, z: z, w: 0.055, h: 0.06 * blink, d: 0.03, color: "#ffffff" });
        if blink > 0.4 { solid_ball(#{ x: x + 0.004, y: y + tall() * 0.3, z: z + 0.013, w: 0.03, h: 0.034 * blink, d: 0.02, color: "ink" }); }
    }
    solid_block(#{ x: b.x + b.w / 2 - 0.5, y: y, z: b.z + b.d / 2 - 0.5, w: b.w, h: tall() * 0.98, d: b.d, round: 0.035, color: fade("goo" + (n % 6 + 1), 0.86), look: "jelly" });
}

// Clouds beside the tower, then stars and a moon higher up, and a friend in a balloon every ten blocks
fn draw_heights() {
    let low = (this.view / tall()).to_int() - 6;
    for k in max(low / 6, 1)..max(low / 6, 1) + 6 {
        let y = k * 6 * tall() - 0.3;
        let side = if k % 2 == 0 { 1 } else { -1 };
        let far = side * (0.34 + luck(k) * 0.24) + wave(0.25, k * 1.7) * 0.05;
        let x = far - 1.2;
        let z = -far - 1.2;
        if k < 7 { for b in 0..3 { solid_ball(#{ x: x + (b - 1) * 0.1, y: y + (b % 2) * 0.04, z: z - (b - 1) * 0.1, w: 0.24, h: 0.15 + (b % 2) * 0.05, d: 0.2, color: "#ffffff" }); } }
        else if k % 5 == 0 { solid_ball(#{ x: x, y: y, z: z, size: 0.34, color: "#ffe9a8", look: "glow" }); }
        else { solid_star(#{ x: x, y: y, z: z, size: 0.12 + luck(k + 9) * 0.08, d: 0.04, turn: 45, roll: wave(0.6, k) * 14.0, color: "#ffe27a", look: "glow" }); }
    }
    let next = (this.blocks.len() - 1) / apart() + 1;
    for k in max(next - 1, 1)..next + 1 {
        let y = k * apart() * tall() + wave(0.9, k) * 0.02;
        if y > this.view + 1.7 || y < this.view - 0.9 { continue; }
        // (Well behind the tower, so what slides in goes by in front, and as much lower as that makes it look higher)
        let x = (if k % 2 == 0 { 0.44 } else { -0.44 }) - 0.6;
        let z = -x - 1.2;
        y -= 0.6;
        let color = "goo" + (k * 2 % 6 + 1);
        solid_ball(#{ x: x, y: y + 0.33, z: z, w: 0.24, h: 0.28, d: 0.24, color: fade(color, 0.85), look: "jelly" });
        solid_can(#{ x: x, y: y + 0.17, z: z, w: 0.008, h: 0.12, color: "#ffffff" });
        solid_goo(#{ name: "friend" + k, x: x, y: y - 0.05, z: z, w: 0.17, h: 0.16, turn: 45, color: "goo" + ((k * 2 + 2) % 6 + 1), mood: if k < next { "joy" } else { "happy" } });
    }
}

fn draw() {
    this.look();
    // The day goes by as it grows
    let up = limit((this.view - 0.4) / 3.6, 0.0, 1.0);
    sky(mix("sky_top", "night_top", up), mix("sky_low", "night_low", up));
    this.draw_heights();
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
    for n in from..last + 1 { block(this.blocks[n], n * tall() - (if n == last { land } else { 0.0 }), n, 1.0); }
    if this.falling != () { block(this.falling, this.falling.y * tall() - this.falling.down, this.falling.y, 1.0); }
    if !this.over {
        let y = (last + 1) * tall() + 0.03;
        block(this.block, y, last + 1, if this.kind == "dozy" { 0.35 } else { 1.0 });
        // A quick one leaves drops behind it
        if this.kind == "quick" { let edge = this.along(); for i in 1..4 { let at = #{ x: this.block.x + this.block.w / 2 - 0.5, z: this.block.z + this.block.d / 2 - 0.5 }; at[edge[0]] -= this.way * (this.block[edge[1]] / 2.0 + i * 0.07); solid_ball(#{ x: at.x, y: y + 0.05, z: at.z, size: 0.06 - i * 0.012, color: "goo" + ((last + 1) % 6 + 1) }); } }
    }
    // The helpers, who each catch one miss, and how high the tower is
    for i in 0..this.helps { let s = 0.095 * grow("help" + i); goo(#{ name: "helper" + i, x: 0.035 + i * 0.1, y: 1.235 + 0.004 * wave(1.0, i), size: s, color: "goo5", mood: if this.perfect > 1 { "joy" } else { "happy" } }); }
    let pop = changed("high", last) * 0.02;
    text("" + last, 0.9, 0.08, 0.11 + pop, "light");
    this.demo_banner(0.62);
}

/* ---- A demo: it drops each one as its middle goes over the tower's ---- */
fn demo_frame(seconds) {
    if this.demo_waits(seconds) { return; }
    if this.score() >= 40 { this.block.x = 9.0; this.demo_ends("40 high, and still standing!"); return; }
    let edge = this.along()[0];
    let far = this.blocks[this.blocks.len() - 1][edge] - this.block[edge];
    if abs(far) <= this.speed() * seconds * 0.55 { this.drop(); this.auto.wait = 0.2; }
}
