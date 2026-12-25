// Sinking Stones: hop over every stone. Each sinks a step when the goo leaves it, and it can climb one step at a time.
// `heights` holds how many steps each stone stands above the water, and 0 is water. `trod` is the stones
// it stood on, `way` a way that works, and `tip` what a hint says.

fn start(puzzle) {
    #{ heights: puzzle.heights, first: puzzle.heights, row: puzzle.start[0], col: puzzle.start[1], hops: 0, face: 0, way: puzzle.solution, trod: [puzzle.start], tip: (), hints: 0, looking: false, says: "" }
}

fn high() { 0.3 }

// How far down the bottom of the pond is
fn bed() { -0.85 }

fn left() { let sum = 0; for row in this.heights { for h in row { sum += h; } } sum }

fn at(r, c) { if r < 0 || c < 0 || r >= level().rows || c >= level().cols { 0 } else { this.heights[r][c] } }

fn beside() { [[this.row - 1, this.col], [this.row, this.col + 1], [this.row + 1, this.col], [this.row, this.col - 1]] }

fn can_hop(r, c) { let h = this.at(r, c); h > 0 && h <= this.heights[this.row][this.col] + 1 }

fn is_stuck() { for to in this.beside() { if this.can_hop(to[0], to[1]) { return false; } } this.left() > 1 }

fn hop(r, c) {
    if this.at(r, c) == 0 { return false; }
    if !this.can_hop(r, c) {
        let up = this.at(r, c) - this.heights[this.row][this.col];
        sound("no"); shake(0.3); this.tip = (); this.looking = false;
        this.says = "That stone is " + counted(up, "step") + " higher. The goo climbs only one.";
        return "keep";
    }
    this.heights[this.row][this.col] -= 1;
    if this.heights[this.row][this.col] == 0 {
        look();
        let at = on_screen(x_of(this.col), 0.0, z_of(this.row));
        burst(at.x, at.y, "water", 10);
        sound("sink");
    } else { sound("hop"); }
    // It looks where it's going, but never away from you.
    if c != this.col { this.face = (c - this.col) * 50; } else if r > this.row { this.face = 0; }
    this.row = r;
    this.col = c;
    this.hops += 1;
    this.tip = (); this.looking = false; this.says = "";
    if this.trod != () { this.trod.push([r, c]); }
    true
}

// A hint says whether it can still be done, and where not to go. Pressed again, it shows the next stone
fn on_button(id) {
    // (A puzzle begun before there were hints has to look its answer up)
    if this.way == () { this.way = puzzle().solution; }
    if this.tip != () { if this.tip.more || this.tip.to == () { return false; } this.tip.more = true; this.tip.says = "Hop to the bright stone."; sound("idea"); return "keep"; }
    this.hints = (this.hints ?? 0) + 1;
    let n = if this.trod == () { 0 } else { this.trod.len() };
    if n > 0 && this.way.len() > n && this.way.extract(0, n) == this.trod { this.point(this.way[n]); } else { this.looking = true; }
    "keep"
}
fn point(to) { this.tip = #{ to: to, more: false, says: "You can still make it! Press Hint again for the next stone." }; sound("idea"); }

// Every hop from a position, which is how high the stones are and then the one it's on. Low stones with few ways off come first
fn steps_from(at) {
    let cols = level().cols; let many = level().rows * cols; let here = at[many]; let sum = 0;
    for i in 0..many { sum += at[i]; }
    if sum == 1 { return true; }
    let all = []; let next = at; next[here] -= 1;
    for to in near(here, many, cols) {
        let h = at[to];
        if h == 0 || h > at[here] + 1 { continue; }
        let board = next; board[many] = to;
        let ways = 0; for by in near(to, many, cols) { if board[by] > 0 { ways += 1; } }
        all.push([to, board, ways]);
    }
    all.sort(|a, b| a[2] - b[2]);
    all.map(|s| [s[0], s[1]])
}
fn near(i, many, cols) { let all = []; if i % cols > 0 { all.push(i - 1); } if i % cols + 1 < cols { all.push(i + 1); } if i >= cols { all.push(i - cols); } if i + cols < many { all.push(i + cols); } all }

fn on_frame(seconds) {
    if this.looking != true { return false; }
    let cols = level().cols; let flat = []; for row in this.heights { flat += row; }
    flat.push(this.row * cols + this.col);
    let found = this.search_deep("pond", "steps_from", flat, 30);
    if !found.done && found.known < 15000 { return true; }
    this.looking = false;
    if found.steps.len() > 0 && found.left > 0 { let to = found.steps[0][0]; this.point([to / cols, to % cols]); } else {
        this.tip = #{ to: (), more: true, says: "There's no way over all of them from here. Undo a few hops, and ask again." };
        sound("no");
    }
    true
}
fn words() { if this.looking == true { "Let me think..." } else if this.tip != () { this.tip.says } else if (this.says ?? "") != "" { this.says } else if this.left() == 1 { "Every stone has sunk but yours!" } else { this.status() } }

// On a phone held sideways: the pond (where only the scene shows), and beside it what's left to do over the hint
fn sideways() { [[0.0, 9.0, 1.0, 0.86], [0.24, 1.0, 0.75, 0.125], [0.01, 1.0, 0.225, 0.125]] }
fn spots() {
    look();
    let wide = 1.0 / across();
    let list = [];
    for to in this.beside() {
        let h = this.at(to[0], to[1]);
        if h == 0 { continue; }
        let at = on_screen(x_of(to[1]), h * high(), z_of(to[0]));
        list.push(#{ id: "" + to[0] + "," + to[1], x: at.x - wide * 0.5, y: at.y - wide * 0.38, w: wide, h: wide * 0.76, label: "Stone " + h + " high" + if this.can_hop(to[0], to[1]) { "" } else { ", too high to climb" } });
    }
    list
}

fn on_spot(id) { let to = id.split(","); this.hop(parse_int(to[0]), parse_int(to[1])) }

fn on_key(key) {
    switch key {
        "ArrowUp" => this.hop(this.row - 1, this.col),
        "ArrowDown" => this.hop(this.row + 1, this.col),
        "ArrowLeft" => this.hop(this.row, this.col - 1),
        "ArrowRight" => this.hop(this.row, this.col + 1),
        _ => false
    }
}

// What a demo does: hop after hop, along a way that works
fn next_press() {
    let to = this.way[this.trod.len()];
    if this.hops == 0 && this.tip == () { this.point(to); return ["wait", 1.4]; }
    #{ act: ["spot", "" + to[0] + "," + to[1]], aim: 0.5, rest: 0.4 }
}
fn finished() { if this.left() > 1 { false } else { #{ won: true, text: "Every stone has sunk but yours!" + with_hints(this.hints) } } }

fn status() {
    if this.is_stuck() { return "Stuck! Undo to try another way."; }
    let sunk = this.left() - 1;
    if sunk == 1 { "1 step left to sink" } else { counted(sunk, "step") + " left to sink" }
}

// The middle of the pond is at 0, 0. X goes right, Y up, and Z towards the player.
fn x_of(col) { col - (level().cols - 1) / 2.0 }

fn z_of(row) { row - (level().rows - 1) / 2.0 }

fn across() { max(level().rows, level().cols) * 1.18 + 1.5 }

// (The pond is larger, and in its own part, when they're side by side)
fn look() {
    let part = shown_part(0);
    if part == () { camera_flat(2.4, 11.0, 9.0, 0.0, 0.25, 0.0, across()); return; }
    let wide = across() / part[2]; let to = (0.5 - part[0] - part[2] / 2.0) * wide; let up = (part[1] + part[3] / 2.0 - 0.565 - 0.025 * part[2]) * wide;
    let x = to * 0.966 - up * 0.195; let y = up * 0.655; let z = to * -0.258 - up * 0.73;
    camera_flat(2.4 + x, 11.0 + y, 9.0 + z, x, 0.25 + y, z, wide);
}

fn draw() {
    look();
    let rows = level().rows;
    let cols = level().cols;
    // The pond: four walls around a bed of stone, filled nearly to the brim
    let w = cols + 0.36;
    let d = rows + 0.36;
    for side in [-1, 1] {
        solid_block(#{ x: side * (w / 2.0 + 0.15), y: -0.44, w: 0.3, h: 1.1, d: d + 0.6, round: 0.07, color: "rim", look: "stone" });
        solid_block(#{ z: side * (d / 2.0 + 0.15), y: -0.44, w: w + 0.02, h: 1.1, d: 0.3, round: 0.07, color: "rim", look: "stone" });
    }
    solid_block(#{ y: bed() - 0.1, w: w + 0.1, h: 0.2, d: d + 0.1, color: "sand", look: "stone" });
    for i in 0..cols * 3 {
        let size = 0.13 + (i * 7 % 5) * 0.035;
        solid_ball(#{ x: ((i * 61) % 100 / 100.0 - 0.5) * (w - 0.4), y: bed() + size * 0.2, z: ((i * 37 + 13) % 100 / 100.0 - 0.5) * (d - 0.4), w: size * 1.3, h: size * 0.8, d: size, turn: i * 40.0, color: if i % 3 == 0 { "sand" } else { "rim" }, look: "stone" });
    }
    solid_block(#{ y: -0.45, w: w, h: 0.8, d: d, color: fade("water", 0.4), look: "water" });
    // The bank it's set in, with grass and flowers that sway
    let far = 20.0;
    for side in [-1, 1] {
        solid_block(#{ x: side * (w / 2.0 + 0.2 + far / 2.0), y: -0.62, w: far, h: 0.8, d: d + far * 2.0, color: "bank", look: "grass" });
        solid_block(#{ z: side * (d / 2.0 + 0.2 + far / 2.0), y: -0.62, w: w + 0.4, h: 0.8, d: far, color: "bank", look: "grass" });
    }
    let wide = cols / 2.0 + 0.62;
    let deep = rows / 2.0 + 0.62;
    for i in 0..14 {
        let side = i % 4;
        let along = ((i * 37) % 100) / 50.0 - 1.0;
        let x = if side < 2 { along * wide } else if side == 2 { -wide } else { wide };
        let z = if side == 0 { -deep } else if side == 1 { deep } else { along * deep };
        let bend = wave(1.2, i * 0.9) * 8.0;
        if i % 3 == 0 {
            solid_can(#{ x: x, y: -0.1, z: z, w: 0.05, h: 0.3, roll: bend, color: "pad" });
            solid_ball(#{ x: x - bend * 0.003, y: 0.08, z: z, w: 0.24, h: 0.16, color: if i % 2 == 0 { "petal" } else { "step1" }, look: "jelly" });
        } else {
            // Pebbles, half sunk in the grass
            solid_ball(#{ x: x, y: -0.2, z: z, w: 0.2 + (i % 4) * 0.04, h: 0.16, d: 0.17, turn: i * 50.0, color: "rim", look: "stone" });
            solid_ball(#{ x: x + 0.15, y: -0.21, z: z + 0.06, w: 0.12, h: 0.1, d: 0.11, turn: i * 80.0, color: "rim", look: "stone" });
        }
    }
    let playing = this.left() > 1;
    for r in 0..rows {
        for c in 0..cols {
            let top = glide("stone" + r + "-" + c, this.heights[r][c]);
            // One slab for each step, from the top one down to the water. A slab's color is how high it is now.
            // Its last one goes down to the bottom of the pond and stays there
            let rest = glide("rest" + r + "-" + c, if this.heights[r][c] > 0 { high() / 2.0 } else { bed() + high() / 2.0 });
            let sunk = this.heights[r][c] == 0 && this.contains("first") && this.first[r][c] > 0;
            if sunk { solid_block(#{ x: x_of(c), y: rest, z: z_of(r), w: 0.86, h: high() * 0.96, d: 0.86, round: 0.07, turn: (r * 5 + c * 3) % 7 - 3, color: "step1", look: "rock" }); }
            let slab = if sunk { 0.0 } else { top };
            while slab > 0.02 {
                let step = limit(slab, 1.0, 4.0);
                let under = limit(step.floor().to_int(), 1, 3);
                solid_block(#{ x: x_of(c), y: (slab - 0.5) * high(), z: z_of(r), w: 0.86, h: high() * 0.96, d: 0.86, round: 0.07, color: mix("step" + under, "step" + (under + 1), step - under), look: "rock" });
                slab -= 1.0;
            }
            // What it stands on goes down to the bottom too
            let foot = rest - high() / 2.0 - bed();
            if (sunk || this.heights[r][c] > 0) && foot > 0.03 {
                solid_block(#{ x: x_of(c), y: bed() + foot / 2.0, z: z_of(r), w: 0.8, h: foot, d: 0.8, round: 0.04, color: "rim", look: "stone" });
            }
            if !sunk && top > 0.02 {
                // A pip on its near edge for each step it stands
                let many = this.heights[r][c];
                for i in 0..many { solid_can(#{ x: x_of(c) + (i - (many - 1) / 2.0) * 0.15, y: top * high() - 0.005, z: z_of(r) + 0.32, w: 0.095, h: 0.02, color: "ink" }); }
            }
        }
    }
    // Lily pads where stones have sunk away or never were, with a flower on some
    for r in 0..rows {
        for c in 0..cols {
            if this.heights[r][c] > 0 || (r * 5 + c * 3) % 4 != 1 { continue; }
            let bob = wave(1.0, r + c * 0.7) * 0.012;
            solid_can(#{ x: x_of(c) + 0.1, y: 0.03 + bob, z: z_of(r) - 0.08, w: 0.44, h: 0.03, color: "pad", look: "jelly" });
            for k in 0..3 { solid_block(#{ x: x_of(c) + 0.1, y: 0.048 + bob, z: z_of(r) - 0.08, w: 0.38, h: 0.006, d: 0.014, turn: k * 60.0 + 20.0, color: "vein" }); }
            solid_ball(#{ x: x_of(c) + 0.14, y: 0.08 + bob, z: z_of(r) - 0.1, w: 0.17, h: 0.12, color: "petal", look: "jelly" });
        }
    }
    if playing {
        for to in this.beside() {
            if this.can_hop(to[0], to[1]) { solid_can(#{ x: x_of(to[1]), y: this.at(to[0], to[1]) * high() + 0.015, z: z_of(to[0]), w: 0.34 + wave(2.4, 0.0) * 0.05, h: 0.03, round: 0.01, color: fade("mark", 0.85), look: "jelly" }); }
        }
    }
    if this.tip != () && this.tip.to != () && this.tip.more { let to = this.tip.to; solid_can(#{ x: x_of(to[1]), y: this.at(to[0], to[1]) * high() + 0.03, z: z_of(to[0]), w: 0.6 + wave(1.6, 0.0) * 0.06, h: 0.04, round: 0.015, color: "hint", look: "glow" }); }
    this.draw_goo();
    draw_nudge(this.words());
}

fn draw_goo() {
    // It leaps up as it goes. Its body does the rest: it stretches, lands with a squash, and wobbles.
    let hop = changed("hop", this.hops);
    solid_goo(#{
        name: "goo", x: glide("x", x_of(this.col)), y: glide("y", this.heights[this.row][this.col] * high()) + hop * (1.0 - hop) * 1.8, z: glide("z", z_of(this.row)),
        w: 0.68, h: 0.68, color: "goo", turn: glide("face", this.face) + 15.0, mood: if this.is_stuck() { "worried" } else { "" }
    });
}
