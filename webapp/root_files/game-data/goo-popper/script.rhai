// Goo Popper: shoot goo to make groups of three or more of a color, which pop with anything left hanging.
// `rows` holds a color for each place, or -1. Every other row is set half a blob to the right, by `shift`.

fn start(puzzle) {
    let game = #{ rows: [], shift: 0, angle: 0.0, shot: (), now: 0, next: 0, misses: 0, popped: 0, pops: [], over: false, won: false, aiming: false };
    for r in 0..6 { game.rows.push(new_row()); }
    game.now = game.pick();
    game.next = game.pick();
    game
}

fn wide() { 0.0869 }

fn count() { 11 }

fn new_row() { let row = []; for c in 0..count() { row.push(random(level().colors)); } row }

// A color that's still on the board, so every shot can be of use.
fn pick() {
    let have = [];
    for row in this.rows { for color in row { if color >= 0 && !have.contains(color) { have.push(color); } } }
    if have.len() == 0 { 0 } else { have[random(have.len())] }
}

fn x_of(r, c) { wide() * (c + 0.5 + (if (r + this.shift) % 2 == 1 { 0.5 } else { 0.0 })) }

fn y_of(r) { 0.045 + r * wide() * 0.866 }

fn around(r, c) {
    let s = if (r + this.shift) % 2 == 1 { 0 } else { -1 };
    [[r, c - 1], [r, c + 1], [r - 1, c + s], [r - 1, c + s + 1], [r + 1, c + s], [r + 1, c + s + 1]].filter(|at| at[0] >= 0 && at[1] >= 0 && at[1] < count())
}

fn at(r, c) { if r < this.rows.len() { this.rows[r][c] } else { -1 } }

fn aim(x, y) {
    let dy = 1.26 - y;
    if dy < 0.03 { return false; }
    this.angle = limit(atan((x - 0.5) / dy), -1.35, 1.35);
    true
}

fn on_press(x, y) { this.aiming = this.aim(x, y); true }

fn on_move(x, y) { if this.aiming { this.aim(x, y); } true }

fn on_release(x, y) { if this.aiming { this.aiming = false; if this.aim(x, y) { this.shoot(); } } true }

fn on_key(key) {
    if key == "ArrowLeft" { this.angle = max(this.angle - 0.05, -1.35); } else if key == "ArrowRight" { this.angle = min(this.angle + 0.05, 1.35); } else if key == " " || key == "Enter" || key == "ArrowUp" { this.shoot(); } else { return false; }
    true
}

fn on_button(id) { let was = this.now; this.now = this.next; this.next = was; true }

fn shoot() {
    if this.shot != () || this.over { return; }
    this.shot = #{ x: 0.5, y: 1.26, dx: sin(this.angle) * 1.9, dy: -cos(this.angle) * 1.9, color: this.now };
    this.now = this.next;
    this.next = this.pick();
    sound("shoot");
}

// Every place joined to one, all of a color when that's given.
fn group(starts, color) {
    let seen = [];
    let next = starts;
    while next.len() > 0 {
        let at = next.pop();
        if seen.contains(at) { continue; }
        let here = this.at(at[0], at[1]);
        if here < 0 || (color >= 0 && here != color) { continue; }
        seen.push(at);
        next += this.around(at[0], at[1]);
    }
    seen
}

fn pop_all(cells) {
    for at in cells {
        this.pops.push(#{ x: this.x_of(at[0], at[1]), y: y_of(at[0]), color: this.rows[at[0]][at[1]], age: 0.0 });
        burst(this.x_of(at[0], at[1]), y_of(at[0]), "goo" + (this.rows[at[0]][at[1]] + 1), 6);
        this.rows[at[0]][at[1]] = -1;
        this.popped += 1;
    }
}

fn land() {
    let shot = this.shot;
    this.shot = ();
    // The nearest empty place.
    let best = ();
    let near = 9.0;
    let r = limit(((shot.y - 0.045) / (wide() * 0.866)).round().to_int(), 0, 20);
    for row in max(r - 1, 0)..r + 2 {
        while this.rows.len() <= row { let empty = []; empty.pad(count(), -1); this.rows.push(empty); }
        for c in 0..count() {
            if this.rows[row][c] >= 0 { continue; }
            let d = distance(shot.x, shot.y, this.x_of(row, c), y_of(row));
            if d < near { near = d; best = [row, c]; }
        }
    }
    this.rows[best[0]][best[1]] = shot.color;
    let same = this.group([best], shot.color);
    if same.len() > 2 {
        this.pop_all(same);
        // What no longer hangs from the top falls.
        let top = [];
        for c in 0..count() { top.push([0, c]); }
        let held = this.group(top, -1);
        let loose = [];
        for row in 0..this.rows.len() { for c in 0..count() { if this.rows[row][c] >= 0 && !held.contains([row, c]) { loose.push([row, c]); } } }
        this.pop_all(loose);
        sound("pop");
    } else {
        this.misses += 1;
        sound("stick");
        if this.misses >= setting("misses") {
            this.misses = 0;
            this.rows.insert(0, new_row());
            this.shift = 1 - this.shift;
        }
    }
    while this.rows.len() > 0 && this.rows[this.rows.len() - 1].all(|color| color < 0) { this.rows.pop(); }
    if this.rows.len() == 0 { this.won = true; this.over = true; shake(0.3); }
    if this.rows.len() > setting("deepest") { this.over = true; shake(0.8); sound("miss"); }
}

fn on_frame(seconds) {
    // (`for pop in this.pops` would change a copy of each)
    for i in 0..this.pops.len() { this.pops[i].age += seconds * 4.0; }
    this.pops.retain(|pop| pop.age < 1.0);
    if this.shot != () {
        for part in 0..4 {
            this.shot.x += this.shot.dx * seconds / 4;
            this.shot.y += this.shot.dy * seconds / 4;
            if this.shot.x < wide() / 2 { this.shot.x = wide() - this.shot.x; this.shot.dx = -this.shot.dx; }
            if this.shot.x > 1.0 - wide() / 2 { this.shot.x = 2.0 - wide() - this.shot.x; this.shot.dx = -this.shot.dx; }
            let hit = this.shot.y < 0.045;
            let r = ((this.shot.y - 0.045) / (wide() * 0.866)).to_int();
            for row in max(r - 1, 0)..min(r + 3, this.rows.len()) {
                for c in 0..count() {
                    if this.rows[row][c] >= 0 && distance(this.shot.x, this.shot.y, this.x_of(row, c), y_of(row)) < wide() * 0.86 { hit = true; }
                }
            }
            if hit { this.land(); break; }
        }
    }
    this.shot != () || this.pops.len() > 0
}

fn score() { this.popped * 10 }

fn finished() { if !this.over { false } else { #{ won: this.won, text: if this.won { "All popped!" } else { "The goo got too low." } } } }

fn status() { "Misses until more goo comes: " + (setting("misses") - this.misses) }

// Each color has a face of its own, so they never differ by color alone.
fn blob(name, color, x, y, size, loose) {
    goo(#{ name: name, x: x - size / 2, y: y - size / 2, size: size, color: "goo" + (color + 1), mood: ["happy", "happy", "happy", "sleepy", "joy"][color], eyes: ["round", "one", "slits", "round", "round"][color], foot: 0, loose: loose });
}

fn draw() {
    // (The sides and top that it bounces off, which a wide screen would hide)
    tube([[-0.016, 4], [-0.016, -0.016], [1.016, -0.016], [1.016, 4]], 0.024, fade("#ffffff", 0.6));
    // Where the goo must not reach: beads of slime, which swell as it comes near.
    let line = y_of(setting("deepest")) - 0.007;
    let close = glide("close", if this.rows.len() + 3 > setting("deepest") { 1.0 } else { 0.0 });
    for i in 0..25 { let s = 0.012 + 0.004 * close + 0.003 * wave(1.6 + 1.6 * close, i * 0.5); oval((i + 0.5) / 25.0 - s, line - s * 0.7, s * 2.0, s * 1.4, "edge"); }
    for r in 0..this.rows.len() { for c in 0..count() { if this.rows[r][c] >= 0 { blob("b" + r + "-" + c, this.rows[r][c], this.x_of(r, c), y_of(r), wide() * 1.02, 1.0); } } }
    for pop in this.pops { ring(pop.x - 0.05 * pop.age - 0.03, pop.y - 0.05 * pop.age - 0.03, 0.06 + 0.1 * pop.age, 0.06 + 0.1 * pop.age, 0.012, ["goo1", "goo2", "goo3", "goo4", "goo5"][pop.color]); }
    if this.shot == () && !this.over {
        let x = 0.5;
        let y = 1.26;
        let dx = sin(this.angle) * 0.055;
        for i in 0..14 {
            x += dx;
            y -= cos(this.angle) * 0.055;
            if x < 0.04 || x > 0.96 { dx = -dx; x += dx * 2; }
            // Drops of the goo about to fly, smaller and fainter the further they are
            if i > 0 { let s = 0.012 - i * 0.0004 + 0.0015 * wave(3.0, i * -0.6); oval(x - s, y - s, s * 2.0, s * 2.0, fade(["goo1", "goo2", "goo3", "goo4", "goo5"][this.now], 1.0 - i * 0.045)); }
        }
    }
    // What it's thrown from: a wooden stump with a dish, and a smaller one for the next goo
    rect(0.44, 1.3, 0.12, 0.09, 0.02, "wood");
    oval(0.415, 1.285, 0.17, 0.045, "dish");
    if !this.over { rect(0.215, 1.31, 0.07, 0.07, 0.015, "wood"); oval(0.2, 1.297, 0.1, 0.028, "dish"); }
    if !this.over { blob("now", this.now, 0.5, 1.26, 0.1, 1.0); blob("next", this.next, 0.25, 1.28, 0.06, 1.0); text("Next", 0.15, 1.28, 0.04, "ink"); }
    if this.shot != () { blob("shot", this.shot.color, this.shot.x, this.shot.y, wide() * 1.02, 0.5); }
}
