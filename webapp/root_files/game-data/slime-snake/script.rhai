// Slime Snake: eat, grow, and keep off the walls and yourself. `body` is the cells it covers, head first, as [row, col].

fn start(puzzle) {
    let game = #{ body: [[8, 5], [8, 4], [8, 3]], way: [0, 1], turns: [], food: [], wait: 0.4, grown: 0, over: false, from: () };
    game.feed();
    game
}

fn size() { 16 }

fn feed() {
    loop {
        this.food = [random(size()), random(size())];
        if !this.body.contains(this.food) { break; }
    }
}

// Takes a turn at the next step. Two can wait, so quick turns aren't lost.
fn turn(way) {
    let last = if this.turns.len() > 0 { this.turns[this.turns.len() - 1] } else { this.way };
    if this.turns.len() > 1 || way == last || way == [-last[0], -last[1]] { return false; }
    this.turns.push(way);
    true
}

fn on_key(key) {
    switch key {
        "ArrowUp" | "w" => this.turn([-1, 0]),
        "ArrowDown" | "s" => this.turn([1, 0]),
        "ArrowLeft" | "a" => this.turn([0, -1]),
        "ArrowRight" | "d" => this.turn([0, 1]),
        _ => return false,
    }
    true
}

fn on_press(x, y) { this.from = [x, y]; true }

fn swiped(x, y) {
    if this.from == () { return false; }
    let dx = x - this.from[0];
    let dy = y - this.from[1];
    if max(abs(dx), abs(dy)) < 0.06 { return false; }
    this.turn(if abs(dx) > abs(dy) { [0, if dx > 0.0 { 1 } else { -1 }] } else { [if dy > 0.0 { 1 } else { -1 }, 0] });
    this.from = [x, y];
    true
}

fn on_move(x, y) { this.swiped(x, y) }

// A tap with no swipe turns toward the place tapped, across the way it's going.
fn on_release(x, y) {
    if this.from != () && abs(x - this.from[0]) + abs(y - this.from[1]) < 0.02 {
        let cell = 1.0 / size();
        let dx = x - (this.body[0][1] + 0.5) * cell;
        let dy = y - (this.body[0][0] + 0.5) * cell;
        let last = if this.turns.len() > 0 { this.turns[this.turns.len() - 1] } else { this.way };
        this.turn(if last[0] == 0 { [if dy > 0.0 { 1 } else { -1 }, 0] } else { [0, if dx > 0.0 { 1 } else { -1 }] });
    }
    this.from = ();
    true
}

fn on_frame(seconds) {
    if this.over { return false; }
    this.wait -= seconds;
    if this.wait > 0.0 { return true; }
    this.wait += max(level().pace - this.grown * 0.002, 0.07);
    if this.turns.len() > 0 { this.way = this.turns.remove(0); }
    let head = [this.body[0][0] + this.way[0], this.body[0][1] + this.way[1]];
    let ate = head == this.food;
    // (The tail moves out of the way, unless it just grew)
    if !ate { this.body.pop(); }
    if head[0] < 0 || head[1] < 0 || head[0] >= size() || head[1] >= size() || this.body.contains(head) {
        this.over = true;
        shake(0.8);
        sound("splat");
        return true;
    }
    this.body.insert(0, head);
    if ate {
        this.grown += 1;
        burst((head[1] + 0.5) / size(), (head[0] + 0.5) / size(), "berry", 14);
        sound("eat");
        this.feed();
    }
    true
}

fn score() { this.grown }

fn finished() { if this.over { "Ouch! You ate " + this.grown + "." } else { false } }

// Each part slides from square to square.
fn place_of(i, at) { [glide("r" + i, at[0]), glide("c" + i, at[1])] }

fn draw() {
    let cell = 1.0 / size();
    tray(0.0, 0.0, 1.0, 1.0, "grass", "rim");
    for row in 0..size() { for col in 0..size() { if (row + col) % 2 == 0 { plain_rect(col * cell, row * cell, cell, cell, "check"); } } }
    // Tufts of grass that bend in the wind, and a few small white flowers
    for row in 0..size() {
        for col in 0..size() {
            let kind = (row * 37 + col * 61 + row * col * 7) % 23;
            let x = (col + 0.5) * cell;
            let y = (row + 0.5) * cell;
            if kind < 2 {
                let bend = wave(1.3, col * 0.6 + row * 0.3) * 7.0;
                for b in -1..2 { plain_sign("leaf", x + (b * 0.17 - 0.09) * cell + bend * 0.004 * cell, y - (if b == 0 { 0.3 } else { 0.2 }) * cell, cell * 0.18, cell * 0.52, "tuft", b * 24.0 + bend); }
            } else if kind == 5 {
                plain_sign("flower", x - cell * 0.2, y - cell * 0.2, cell * 0.4, cell * 0.4, "daisy", wave(0.7, col + row) * 10.0);
                plain_oval(x - cell * 0.08, y - cell * 0.08, cell * 0.16, cell * 0.16, "sun");
            }
        }
    }
    // The shadows of clouds, drifting over the field
    for c in [[0.24, 0.2, 0.42], [0.62, 0.62, 0.5]] { plain_sign("cloud", c[0] + 0.12 * wave(0.11, c[0] * 9.0) - c[2] / 2, c[1] + 0.04 * wave(0.07, c[1] * 5.0) - c[2] * 0.25, c[2], c[2] * 0.5, "#24501a1c"); }
    let bob = wave(2.2, 0.0) * 0.05;
    picture("berry", (this.food[1] + 0.02 - bob / 2.0) * cell, (this.food[0] - 0.03 - bob) * cell, cell * (0.96 + bob), cell * (1.0 + bob));
    let count = this.body.len();
    // Its head and tail slide while the rest keeps to its squares, so its corners stay square.
    let ends = [place_of(0, this.body[0]), [glide("tail row", this.body[count - 1][0]), glide("tail col", this.body[count - 1][1])]];
    let along = [];
    for i in 0..count { let at = if i == 0 { ends[0] } else if i == count - 1 { ends[1] } else { this.body[i] }; along.push([(at[1] + 0.5) * cell, (at[0] + 0.5) * cell]); }
    tube(along, cell * 0.82, "slime", "slime2");
    let head = place_of(0, this.body[0]);
    let near = distance(this.body[0][1], this.body[0][0], this.food[1], this.food[0]) < 2.5;
    let mood = if this.over { "dizzy" } else if changed("ate", this.grown) > 0.0 { "joy" } else if near { "surprised" } else { "" };
    goo(#{ name: "head", x: head[1] * cell - cell * 0.2, y: head[0] * cell - cell * 0.2, size: cell * 1.4, color: "slime", mood: mood, look_x: this.way[1], look_y: this.way[0], foot: 0, loose: 0.3 });
}
