// Sinking Stones: hop over every stone. Each sinks a step when the goo leaves it, and it can climb one step at a time.
// `heights` holds how many steps each stone stands above the water, and 0 is water.

fn start(puzzle) {
    #{ heights: puzzle.heights, row: puzzle.start[0], col: puzzle.start[1], hops: 0, face: 0 }
}

fn high() { 0.3 }

fn left() { let sum = 0; for row in this.heights { for h in row { sum += h; } } sum }

fn at(r, c) { if r < 0 || c < 0 || r >= level().rows || c >= level().cols { 0 } else { this.heights[r][c] } }

fn beside() { [[this.row - 1, this.col], [this.row, this.col + 1], [this.row + 1, this.col], [this.row, this.col - 1]] }

fn can_hop(r, c) { let h = this.at(r, c); h > 0 && h <= this.heights[this.row][this.col] + 1 }

fn is_stuck() { for to in this.beside() { if this.can_hop(to[0], to[1]) { return false; } } this.left() > 1 }

fn hop(r, c) {
    if this.at(r, c) == 0 { return false; }
    if !this.can_hop(r, c) { sound("no"); shake(0.3); return false; }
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
    true
}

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

fn finished() { this.left() == 1 }

fn status() {
    if this.is_stuck() { return "Stuck! Undo to try another way."; }
    let sunk = this.left() - 1;
    if sunk == 1 { "1 step left to sink" } else { "" + sunk + " steps left to sink" }
}

// The middle of the pond is at 0, 0. X goes right, Y up, and Z towards the player.
fn x_of(col) { col - (level().cols - 1) / 2.0 }

fn z_of(row) { row - (level().rows - 1) / 2.0 }

fn across() { max(level().rows, level().cols) * 1.18 + 1.5 }

fn look() { camera_flat(2.4, 11.0, 9.0, 0.0, 0.25, 0.0, across()); }

fn draw() {
    look();
    let rows = level().rows;
    let cols = level().cols;
    solid_block(#{ y: -0.42, w: cols + 0.7, h: 0.8, d: rows + 0.7, round: 0.25, color: "rim" });
    solid_block(#{ y: -0.4, w: cols + 0.4, h: 0.8, d: rows + 0.4, round: 0.2, color: "water" });
    let playing = this.left() > 1;
    for r in 0..rows {
        for c in 0..cols {
            let top = glide("stone" + r + "-" + c, this.heights[r][c]);
            // One slab for each step, from the top one down to the water. A slab's color is how high it is now.
            let slab = top;
            while slab > 0.02 {
                let step = limit(slab, 1.0, 4.0);
                let under = limit(step.floor().to_int(), 1, 3);
                solid_block(#{ x: x_of(c), y: (slab - 0.5) * high(), z: z_of(r), w: 0.86, h: high() * 0.96, d: 0.86, round: 0.07, color: mix("step" + under, "step" + (under + 1), step - under) });
                slab -= 1.0;
            }
        }
    }
    if playing {
        for to in this.beside() {
            if this.can_hop(to[0], to[1]) { solid_can(#{ x: x_of(to[1]), y: this.at(to[0], to[1]) * high() + 0.015, z: z_of(to[0]), w: 0.3, h: 0.03, round: 0.01, color: "mark" }); }
        }
    }
    this.draw_goo();
}

fn draw_goo() {
    // It leaps up as it goes, and lands with a squash.
    let hop = changed("hop", this.hops);
    let up = hop * (1.0 - hop) * 1.8;
    let squash = if hop > 0.0 && hop < 0.35 { hop * (0.35 - hop) * 5.0 } else { 0.0 };
    let x = glide("x", x_of(this.col));
    let z = glide("z", z_of(this.row));
    let tall = 0.6 * (1.0 - squash);
    let y = glide("y", this.heights[this.row][this.col] * high()) + up + tall / 2.0;
    solid_ball(#{ x: x, y: y, z: z, w: 0.64 * (1.0 + squash * 0.5), h: tall, d: 0.64 * (1.0 + squash * 0.5), color: "goo" });
    let face = glide("face", this.face) + 15.0;
    for side in [-22.0, 22.0] {
        let turn = (face + side) / 57.2958;
        solid_ball(#{ x: x + sin(turn) * 0.25, y: y + tall * 0.2, z: z + cos(turn) * 0.25, size: 0.17, color: "white" });
        solid_ball(#{ x: x + sin(turn) * 0.32, y: y + tall * 0.23, z: z + cos(turn) * 0.32, size: 0.085, color: "ink" });
    }
}
