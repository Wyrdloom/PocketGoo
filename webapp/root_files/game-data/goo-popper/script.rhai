// Goo Popper: shoot goo to make groups of three or more of a color, which pop, and anything left hanging falls. A board is done
// when every friend asleep on it is free, and they're free once nothing holds them up.
// `rows` holds a number for each place: 0 to 4 a color, 5 stone, 6 a friend, or -1 for nothing. Every other row is set half a
// blob to the right, by `shift`. In `content.boards` the letters are: a to e the colors, S stone, F a friend, and . nothing.
// A shot is a color, or 8 for a sunny one that pops every group it touches, or 9 for one that goes off with a bang.

fn theme() { #{ button: "tool", shade: "#1d3a5cd0", panel: "#fffffff2", ink: "#2b2340", path: "#ffffff", closed: "#7f8fae" } }
fn journey() { #{ pages: ["The Meadow", "The Hillside", "The Hollow", "The High Tops"], each: 6, names: "boards", called: "Board", wild: "Wild Board", more: "Wild Boards" } }

fn start(puzzle) {
    let game = #{ trek: new_trek(), diary: new_diary(), rows: [], shift: 0, colors: 3, par: 10, angle: 0.0, shot: (), now: 0, next: 0, misses: 0, shots: 0, pops: [], falls: [], aiming: false, phase: "play", wait: 0.0, won: 0, went_on: false, best: 0, bang: false };
    game.begin(1);
    game
}

fn begin(n) {
    let board = if n == 0 { make_level(trek_last() + 5, today()) } else { make_level(n) };
    this.rows = [];
    for line in board.rows { let row = []; for letter in line.to_chars() { row.push(switch letter { 'a' => 0, 'b' => 1, 'c' => 2, 'd' => 3, 'e' => 4, 'S' => 5, 'F' => 6, _ => -1 }); } this.rows.push(row); }
    this.colors = board.colors; this.par = board.par;
    this.shift = 0; this.angle = 0.0; this.shot = (); this.misses = 0; this.shots = 0; this.pops = []; this.falls = []; this.aiming = false; this.phase = "play"; this.wait = 0.0; this.won = 0; this.went_on = false; this.best = 0;
    this.now = this.pick(); this.next = this.pick();
}

// A made board: patches, stripes, or steps of color, with friends in the lower rows and stones among them further on
fn make(plan) {
    let hard = plan.hard;
    let colors = 3 + (hard * 1.9).to_int();
    let count = 6 + random(2) + (hard * 1.5).to_int();
    let names = ["a", "b", "c", "d", "e"];
    let turn = random(colors);
    let rows = [];
    for r in 0..count {
        let row = [];
        for c in 0..count() {
            let n = switch plan.shape {
                "stripes" => r / 2 + turn,
                "columns" => (c + turn) / 2,
                "slopes" => (c + r + turn) / 3,
                "waves" => (c + (sin(r * 1.1) * 1.6).round().to_int() + 2) / 2 + turn,
                "rings" => (abs(c - 5) + abs(r - count / 2)) / 2 + turn,
                _ => if c > 0 && random() < 0.42 { names.index_of(row[c - 1]) } else if r > 0 && random() < 0.6 { names.index_of(rows[r - 1][c]) } else { random(colors) }
            };
            if random() < 0.1 + hard * 0.12 { n = random(colors); }
            row.push(names[max(n, 0) % colors]);
        }
        rows.push(row);
    }
    // Some gaps from below
    for c in 0..count() { for i in 0..random(3) { rows[count - 1 - i][c] = "."; } }
    let friends = 2 + random(2) + (hard * 2.0).to_int();
    for i in 0..friends { for t in 0..20 { let r = 2 + random(count - 3); let c = (i * count() / friends + random(3)) % count(); if rows[r][c] != "." && rows[r][c] != "F" { rows[r][c] = "F"; break; } } }
    for i in 0..(hard * 5.0).to_int() { let r = 1 + random(count - 2); let c = random(count()); if rows[r][c] != "." && rows[r][c] != "F" { rows[r][c] = "S"; } }
    #{ rows: as_text(rows), colors: colors, par: 5 + friends + (hard * 4.0).to_int() }
}

fn wide() { 0.0869 }

fn count() { 11 }

fn new_row() { let row = []; for c in 0..count() { row.push(if c > 0 && random() < 0.4 { row[c - 1] } else { random(this.colors) }); } row }

// A color that's still on the board, so every shot can be of use.
fn pick() {
    let have = [];
    for row in this.rows { for color in row { if color >= 0 && color < 5 && !have.contains(color) { have.push(color); } } }
    if have.len() == 0 { 0 } else { have[random(have.len())] }
}

fn friends() { let n = 0; for row in this.rows { for cell in row { if cell == 6 { n += 1; } } } n }

fn x_of(r, c) { wide() * (c + 0.5 + (if (r + this.shift) % 2 == 1 { 0.5 } else { 0.0 })) }

fn y_of(r) { 0.185 + r * wide() * 0.866 }
fn row_at(y) { (y - 0.185) / (wide() * 0.866) }
fn from_y() { 1.385 }

fn around(r, c) {
    let s = if (r + this.shift) % 2 == 1 { 0 } else { -1 };
    [[r, c - 1], [r, c + 1], [r - 1, c + s], [r - 1, c + s + 1], [r + 1, c + s], [r + 1, c + s + 1]].filter(|at| at[0] >= 0 && at[1] >= 0 && at[1] < count())
}

fn at(r, c) { if r < this.rows.len() { this.rows[r][c] } else { -1 } }

fn aim(x, y) {
    let dy = from_y() - y;
    if dy < 0.03 { return false; }
    this.angle = limit(atan((x - 0.5) / dy), -1.35, 1.35);
    true
}

fn on_press(x, y) { if this.trek.screen != "play" { return false; } this.aiming = this.aim(x, y); true }

fn on_move(x, y) { if this.trek.screen != "play" { return false; } if this.aiming { this.aim(x, y); } true }

// (Slid down below the goo, it isn't thrown)
fn on_release(x, y) { if this.trek.screen != "play" { return false; } if this.aiming { this.aiming = false; if this.aim(x, y) { this.shoot(); } } true }

fn on_key(key) {
    if this.trek.screen == "out" { return if key == " " || key == "Enter" { this.on_spot("more") } else if key == "r" { this.on_spot("again") } else if key == "m" { this.on_spot("map") } else { false }; }
    if this.trek.screen != "play" { return this.trek_key(key); }
    switch key {
        "ArrowLeft" => this.angle = max(this.angle - 0.04, -1.35),
        "ArrowRight" => this.angle = min(this.angle + 0.04, 1.35),
        " " | "Enter" | "ArrowUp" => this.shoot(),
        "m" => { if this.phase != "play" || this.shot != () { return false; } this.open_trek(); return "keep"; }
        _ => return false
    }
    true
}

fn shows(id) { this.trek.screen == "play" && this.phase == "play" }

fn on_button(id) { if this.phase != "play" { return false; } let was = this.now; this.now = this.next; this.next = was; sound("tap"); true }

fn spots() {
    switch this.trek.screen {
        "map" => this.trek_spots(),
        "end" => this.trek_end_spots(),
        "out" => card_spots(out_buttons()),
        _ => if this.phase == "play" && this.shot == () { [#{ id: "map", x: 0.03, y: 0.025, w: 0.1, h: 0.095, label: "Map of boards" }] } else { [] }
    }
}
fn out_buttons() { [["more", "Keep Going"], ["again", "Again", "Begin this board again"], ["map", "Map"]] }

fn on_spot(id) {
    if id == "more" && this.trek.screen == "out" {
        // The lowest rows pop, and it goes on from there for one star
        sound("pop");
        this.trek.screen = "play"; this.phase = "play"; this.went_on = true; this.misses = 0;
        let low = [];
        for r in 7..this.rows.len() { for c in 0..count() { let cell = this.rows[r][c]; if cell >= 0 && cell != 6 { low.push([r, c]); } } }
        this.pop_all(low);
        this.drop_loose();
        this.tidy();
        this.look_over();
        return "keep";
    }
    this.trek_spot(id)
}

fn shoot() {
    if this.shot != () || this.phase != "play" { return; }
    this.shot = #{ x: 0.5, y: from_y(), dx: sin(this.angle) * 2.1, dy: -cos(this.angle) * 2.1, color: this.now };
    this.now = this.next;
    this.next = this.pick();
    this.shots += 1;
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

fn color_name(cell) { ["goo1", "goo2", "goo3", "goo4", "goo5", "stone", "friend", "goo1", "sun", "bang"][cell] }

fn pop_all(cells) {
    for at in cells {
        let cell = this.rows[at[0]][at[1]];
        if cell < 0 { continue; }
        this.pops.push(#{ x: this.x_of(at[0], at[1]), y: y_of(at[0]), color: cell, age: 0.0 });
        burst(this.x_of(at[0], at[1]), y_of(at[0]), color_name(cell), 6);
        this.rows[at[0]][at[1]] = -1;
    }
}

// What no longer hangs from the top falls. Gives back how many did
fn drop_loose() {
    let top = [];
    for c in 0..count() { top.push([0, c]); }
    let held = #{};
    for at in this.group(top, -1) { held["" + (at[0] * 20 + at[1])] = true; }
    let many = 0;
    let woke = 0;
    for r in 0..this.rows.len() { for c in 0..count() {
        let cell = this.rows[r][c];
        if cell < 0 || ("" + (r * 20 + c)) in held { continue; }
        this.rows[r][c] = -1;
        many += 1;
        if cell == 6 { woke += 1; rise("Free!", limit(this.x_of(r, c), 0.13, 0.87), y_of(r), 0.08, "#ffffff"); }
        if this.falls.len() < 40 || cell == 6 { this.falls.push(#{ x: this.x_of(r, c), y: y_of(r), up: -0.25 - luck(r * 11 + c) * 0.35, side: (luck(c * 7 + r) - 0.5) * 0.3, color: cell }); }
    } }
    if woke > 0 { sound("friend"); }
    many
}

fn tidy() { while this.rows.len() > 0 && this.rows[this.rows.len() - 1].all(|color| color < 0) { this.rows.pop(); } }

// Whether it's done, or too low
fn look_over() {
    if this.phase != "play" { return; }
    if this.friends() == 0 {
        // Whatever is left goes too, for show
        this.phase = "won"; this.wait = 1.3;
        this.won = this.stars_now();
        this.trek_won(this.won);
        for r in 0..this.rows.len() { for c in 0..count() { let cell = this.rows[r][c]; if cell >= 0 && this.falls.len() < 46 { this.falls.push(#{ x: this.x_of(r, c), y: y_of(r), up: -0.5 - luck(r * 5 + c) * 0.6, side: (luck(c * 3 + r) - 0.5) * 0.6, color: cell }); } } }
        this.rows = [];
        fireworks(["goo1", "goo3", "goo4", "goo5"], 0.5);
        sound("win");
    } else if this.rows.len() > setting("deepest") {
        this.trek.screen = "out"; shake(0.6); sound("miss");
    }
}
fn stars_now() { if this.went_on { 1 } else if this.shots <= this.par { 3 } else if this.shots <= this.par * 8 / 5 { 2 } else { 1 } }

// The nearest empty place to a point, as [row, col], among rows that are there or the one after them
fn place_near(x, y) {
    let best = ();
    let near = 9.0;
    let r = limit(row_at(y).round().to_int(), 0, this.rows.len());
    for row in max(r - 1, 0)..min(r + 2, this.rows.len() + 1) { for c in 0..count() {
        if this.at(row, c) >= 0 { continue; }
        let d = distance(x, y, this.x_of(row, c), y_of(row));
        if d < near { near = d; best = [row, c]; }
    } }
    best
}

fn land() {
    let shot = this.shot;
    this.shot = ();
    let best = this.place_near(shot.x, shot.y);
    while this.rows.len() <= best[0] { let empty = []; empty.pad(count(), -1); this.rows.push(empty); }
    let popped = [];
    if shot.color == 9 {
        // With a bang: everything within two blobs, stone too
        this.rows[best[0]][best[1]] = -1;
        let x = this.x_of(best[0], best[1]); let y = y_of(best[0]);
        for r in 0..this.rows.len() { for c in 0..count() { if this.rows[r][c] >= 0 && this.rows[r][c] != 6 && distance(x, y, this.x_of(r, c), y_of(r)) < wide() * 2.1 { popped.push([r, c]); } } }
        burst(x, y, "bang", 40); shake(0.7); sound("bang");
    } else if shot.color == 8 {
        // A sunny one is of every color: the whole group of each color it touches pops
        for at in this.around(best[0], best[1]) {
            let color = this.at(at[0], at[1]);
            if color >= 0 && color < 5 && !popped.contains(at) { popped += this.group([at], color); }
        }
        burst(this.x_of(best[0], best[1]), y_of(best[0]), "sun", 30);
    } else {
        this.rows[best[0]][best[1]] = shot.color;
        let same = this.group([best], shot.color);
        if same.len() > 2 { popped = same; }
    }
    if popped.len() > 0 {
        this.pop_all(popped);
        let fell = this.drop_loose();
        let all = popped.len() + fell;
        this.best = max(this.best, all);
        sound("pop" + min(all / 3, 5));
        // A big one is worth something special for the next shot
        if all >= 10 && this.next < 5 && this.friends() > 0 {
            this.bang = !this.bang;
            this.next = if this.bang { 9 } else { 8 };
            rise("" + all + "! Look what's next", 0.5, 0.95, 0.075, "#ffffff");
            sound("gift");
        } else if all >= 6 { rise("" + all + " at once!", 0.5, 0.95, 0.085, "#ffffff"); }
    } else {
        this.misses += 1;
        sound("stick");
        if this.misses >= setting("misses") {
            this.misses = 0;
            this.rows.insert(0, this.new_row());
            this.shift = 1 - this.shift;
            shake(0.25);
        }
    }
    this.tidy();
    this.look_over();
    // (A color that's gone from the board is no use)
    if this.phase == "play" { let have = #{}; for row in this.rows { for cell in row { have["" + cell] = true; } } if this.now < 5 && !(("" + this.now) in have) { this.now = this.pick(); } if this.next < 5 && !(("" + this.next) in have) { this.next = this.pick(); } }
}

// Whether a goo there would touch the others, or the top
fn touches(x, y) {
    if y < 0.185 { return true; }
    let r = row_at(y).to_int();
    let c = (x / wide()).to_int();
    for row in max(r - 1, 0)..min(r + 3, this.rows.len()) { for col in max(c - 2, 0)..min(c + 2, count()) {
        if this.rows[row][col] >= 0 && distance(x, y, this.x_of(row, col), y_of(row)) < wide() * 0.84 { return true; }
    } }
    false
}

fn on_frame(seconds) {
    if demo() { return this.demo_frame(seconds); }
    this.play_frame(seconds)
}

fn play_frame(seconds) {
    seconds = min(seconds, 0.05);
    // (`for pop in this.pops` would change a copy of each)
    for i in 0..this.pops.len() { this.pops[i].age += seconds * 4.0; }
    this.pops.retain(|pop| pop.age < 1.0);
    for i in 0..this.falls.len() { this.falls[i].up += seconds * 2.6; this.falls[i].y += this.falls[i].up * seconds; this.falls[i].x += this.falls[i].side * seconds; }
    this.falls.retain(|fall| fall.y < 1.6);
    if this.phase == "won" && this.trek.screen == "play" {
        this.wait -= seconds;
        if this.wait <= 0.0 { this.trek.screen = "end"; return "fresh"; }
        return true;
    }
    if this.shot != () {
        let parts = 4;
        let step = seconds / 4;
        // (A demo's goo goes by the same small steps as it looked ahead with, so it lands where it was meant to)
        if demo() { step = demo_step() / 2.1; parts = max((seconds / step).round().to_int(), 1); }
        for part in 0..parts {
            this.shot.x += this.shot.dx * step;
            this.shot.y += this.shot.dy * step;
            if this.shot.x < wide() / 2 { this.shot.x = wide() - this.shot.x; this.shot.dx = -this.shot.dx; }
            if this.shot.x > 1.0 - wide() / 2 { this.shot.x = 2.0 - wide() - this.shot.x; this.shot.dx = -this.shot.dx; }
            if this.touches(this.shot.x, this.shot.y) { this.land(); break; }
        }
    }
    this.shot != () || this.pops.len() > 0 || this.falls.len() > 0 || this.phase == "won"
}

fn finished() { false }

fn status() {
    if this.trek.screen != "play" || this.phase != "play" { return ""; }
    let n = this.friends();
    let left = setting("misses") - this.misses;
    "" + n + (if n == 1 { " friend" } else { " friends" }) + " to free. " + left + (if left == 1 { " miss" } else { " misses" }) + " until more goo comes"
}

fn share() {
    if this.trek.screen != "end" { return ""; }
    let line = ""; for i in 0..3 { line += if i < this.won { "⭐" } else { "▫️" }; }
    "Goo Popper, " + (if this.trek.level == 0 { date_of(this.trek.day).name } else { this.trek_name() }) + "\n" + line + " in " + counted(this.shots, "shot")
}

// Each color has a face of its own, so they never differ by color alone.
fn blob(name, color, x, y, size, loose) {
    switch color {
        5 => { rect(x - size * 0.47, y - size * 0.45, size * 0.94, size * 0.9, size * 0.34, "stone"); plain_oval(x - size * 0.24, y - size * 0.2, size * 0.16, size * 0.12, "#00000028"); plain_oval(x + size * 0.08, y + size * 0.1, size * 0.2, size * 0.14, "#00000028"); }
        6 => { oval(x - size * 0.5, y - size * 0.5, size, size, "#ffffff70"); ring(x - size * 0.5, y - size * 0.5, size, size, 0.006, "#ffffffc0"); goo(#{ name: name, x: x - size * 0.36, y: y - size * 0.34, size: size * 0.72, color: "friend", mood: "asleep", loose: 0.4 }); }
        8 => { let s = size * (1.0 + 0.05 * wave(2.0, 0.0)); sign("sun", x - s * 0.62, y - s * 0.62, s * 1.24, s * 1.24, "sun"); goo(#{ name: name, x: x - s * 0.36, y: y - s * 0.36, size: s * 0.72, color: "sun", mood: "joy", foot: 0, loose: loose }); }
        9 => { goo(#{ name: name, x: x - size / 2, y: y - size / 2, size: size, color: "bang", mood: "angry", foot: 0, loose: loose }); sign("bolt", x - size * 0.16, y - size * 0.78, size * 0.32, size * 0.4, "sun", 14.0 * wave(3.0, 0.0)); }
        _ => goo(#{ name: name, x: x - size / 2, y: y - size / 2, size: size, color: "goo" + (color + 1), mood: ["happy", "happy", "happy", "sleepy", "joy"][color], eyes: ["round", "one", "slits", "round", "round"][color], foot: 0, loose: loose })
    }
}

fn draw() {
    if this.on_map() { this.draw_trek(); return; }
    // (The sides and top that it bounces off, which a wide screen would hide)
    tube([[-0.016, 4], [-0.016, 0.122], [1.016, 0.122], [1.016, 4]], 0.024, fade("#ffffff", 0.6));
    // Where the goo must not reach: beads of slime, which swell as it comes near.
    let line = y_of(setting("deepest")) - 0.007;
    let close = glide("close", if this.rows.len() + 3 > setting("deepest") { 1.0 } else { 0.0 });
    for i in 0..25 { let s = 0.012 + 0.004 * close + 0.003 * wave(1.6 + 1.6 * close, i * 0.5); oval((i + 0.5) / 25.0 - s, line - s * 0.7, s * 2.0, s * 1.4, "edge"); }
    for r in 0..this.rows.len() { for c in 0..count() { if this.rows[r][c] >= 0 { blob("b" + r + "-" + c, this.rows[r][c], this.x_of(r, c), y_of(r), wide() * 1.02, 1.0); } } }
    for pop in this.pops { ring(pop.x - 0.05 * pop.age - 0.03, pop.y - 0.05 * pop.age - 0.03, 0.06 + 0.1 * pop.age, 0.06 + 0.1 * pop.age, 0.012, color_name(pop.color)); }
    if this.shot == () && this.phase == "play" && this.trek.screen == "play" {
        let x = 0.5;
        let y = from_y();
        let dx = sin(this.angle) * 0.045;
        let dy = cos(this.angle) * 0.045;
        for i in 0..44 {
            x += dx;
            y -= dy;
            if x < wide() / 2 || x > 1.0 - wide() / 2 { dx = -dx; x += dx * 2; }
            if this.touches(x, y) {
                // Where it will stick
                let at = this.place_near(x, y);
                if at != () { let s = wide() * (0.94 + 0.05 * wave(1.6, 0.0)); let px = this.x_of(at[0], at[1]); let py = y_of(at[0]); oval(px - s / 2.0, py - s / 2.0, s, s, fade(color_name(this.now), 0.4)); ring(px - s / 2.0, py - s / 2.0, s, s, 0.007, "#ffffff"); }
                break;
            }
            // Drops of the goo about to fly, smaller and fainter the further they are
            if i > 0 { let s = max(0.012 - i * 0.0002, 0.006) + 0.0015 * wave(3.0, i * -0.6); oval(x - s, y - s, s * 2.0, s * 2.0, fade(color_name(this.now), max(1.0 - i * 0.02, 0.4))); }
        }
    }
    // What falls: friends awake at last, and the rest
    for i in 0..this.falls.len() {
        let fall = this.falls[i];
        if fall.color == 6 { goo(#{ x: fall.x - 0.045, y: fall.y - 0.045, size: 0.09, color: "friend", mood: "joy" }); } else if fall.color == 5 { blob("", 5, fall.x, fall.y, 0.08, 0.0); } else { goo(#{ x: fall.x - 0.04, y: fall.y - 0.04, size: 0.08, color: color_name(fall.color), mood: "surprised", foot: 0 }); }
    }
    // What it's thrown from: a stump with a dish, and a smaller one for the next goo
    rect(0.44, 1.425, 0.12, 0.09, 0.02, "wood");
    oval(0.415, 1.41, 0.17, 0.045, "dish");
    if this.phase == "play" {
        rect(0.215, 1.435, 0.07, 0.07, 0.015, "wood"); oval(0.2, 1.422, 0.1, 0.028, "dish");
        blob("now", this.now, 0.5, 1.385, 0.1, 1.0); blob("next", this.next, 0.25, 1.405, 0.06, 1.0); text("Next", 0.15, 1.405, 0.04, "ink");
        // The misses left, as drops over the goo
        for i in 0..setting("misses") { let on = i < setting("misses") - this.misses; let s = if on { 0.022 } else { 0.014 }; plain_oval(0.055 + i * 0.03 - s / 2.0, 1.345 - s / 2.0, s, s, if on { "edge" } else { "#00000030" }); }
    }
    if this.shot != () { blob("shot", this.shot.color, this.shot.x, this.shot.y, wide() * 1.02, 0.5); }
    // The top: the map, which board it is, and the shots, with the stars they still give
    rect(0.03, 0.02, 0.1, 0.085, 0.03, paint("shade")); for i in 0..3 { plain_oval(0.05 + i * 0.022, 0.073 - (i % 2) * 0.022, 0.016, 0.016, if i == 2 { "sun" } else { "#ffffff" }); }
    let name = if this.trek.level > 0 && this.trek.level <= trek_last() { this.trek_title(content("boards")[this.trek.level - 1].name) } else { this.trek_name() };
    badge(name, 0.15, 0.02, 0.44);
    let stars = if this.phase == "won" || this.trek.screen == "end" { this.won } else { this.stars_now() };
    let goal = if stars == 3 { this.par } else { this.par * 8 / 5 };
    badge("" + this.shots + (if stars > 1 { " of " + goal } else { "" }), 0.605, 0.02, 0.17);
    star_badge(stars, 0.79, 0.02, 0.18);
    if this.trek.level == 1 && this.shots == 0 && this.trek.screen == "play" { hint("Free the friend asleep in the bubble", 1.2); }
    if this.trek.screen == "end" { this.draw_trek_end(#{ title: ["Everybody's free!", "Well popped!", "Wide awake!"][this.won - 1], good: true, stars: this.won, goo: "friend", says: "" + this.shots + (if this.shots == 1 { " shot" } else { " shots" }) + (if this.best > 5 { ", and " + this.best + " at once" } else { "" }) }); }
    if this.trek.screen == "out" { draw_card(#{ title: "Too low!", good: false, goo: "friend", mood: "worried", says: "Keep going, and the lowest rows pop" }, out_buttons()); }
}

/* ---- A demo ---- */
// Boards of every sort play themselves for ever, with the map between them. Never today's, nor the board the player would
// open next, since that would give it away. Every way to aim is tried
// with both goos before each shot, and the aim is then shown for a moment before it's let go

fn demo_board(k) {
    let list = [3, 8, 13, 16, 18, 23];
    let n = if k < list.len() { list[k] } else { k + 19 };
    if n == this.demo_skip { n + 1 } else { n }
}
fn demo_step() { 0.012 }
fn demo_ways() { 61 }

fn demo_begin() {
    this.demo_plan = (); this.demo_shots = 0; this.demo_wait = 0.0;
    this.trek_play(this.demo_board(this.demo_k));
}
fn demo_frame(seconds) {
    if this.demo_run != true { this.demo_run = true; this.demo_k = 0; this.demo_skip = this.trek.reached; this.demo_begin(); return true; }
    if this.trek.screen != "play" {
        this.play_frame(seconds);
        this.demo_wait -= seconds;
        if this.demo_wait > 0.0 { return true; }
        if this.trek.screen == "end" {
            this.demo_k += 1;
            this.trek.reached = max(this.trek.reached, this.demo_board(this.demo_k));
            this.open_trek(); this.demo_wait = 2.2;
        } else if this.trek.screen == "out" { this.on_spot("more"); }
        else { this.demo_begin(); }
        return true;
    }
    this.play_frame(seconds);
    if this.trek.screen != "play" { this.demo_wait = if this.trek.screen == "end" { 3.5 } else { 2.0 }; return true; }
    if this.phase == "play" && this.shot == () && this.falls.len() == 0 { this.demo_aims(min(seconds, 0.05)); }
    true
}

fn demo_aims(seconds) {
    // (A board that goes on and on is left for the next)
    if this.demo_shots >= 70 { this.demo_k += 1; this.demo_begin(); return; }
    if this.demo_plan == () { this.demo_plan = #{ way: 0, now: -1000000, next: -1000000, now_angle: 0.0, next_angle: 0.0, angle: 0.0, swap: false, swapped: false, t: 0.0, from: this.angle, seen: #{} }; }
    let plan = this.demo_plan;
    if plan.way < demo_ways() {
        // (A place is only judged once, however many ways lead there, and one a frame is enough)
        let judged = false;
        for i in 0..4 {
            if plan.way >= demo_ways() || judged { break; }
            let angle = (plan.way - 30) * 0.045;
            plan.way += 1;
            let found = this.demo_lands(angle);
            if found == () { continue; }
            // (All else being alike, off a side is better to watch)
            let extra = if found[1] { 3 } else { 0 };
            let place = "" + found[0];
            if !(place in plan.seen) { plan.seen[place] = [this.demo_worth(found[0], this.now), this.demo_worth(found[0], this.next)]; judged = true; }
            let worth = plan.seen[place][0] + extra;
            if worth > plan.now { plan.now = worth; plan.now_angle = angle; }
            let worth = plan.seen[place][1] + extra;
            if worth > plan.next { plan.next = worth; plan.next_angle = angle; }
        }
        if plan.way >= demo_ways() {
            plan.swap = this.next != this.now && plan.next > plan.now + 4;
            plan.angle = if plan.swap { plan.next_angle } else { plan.now_angle };
        }
        this.demo_plan = plan;
        return;
    }
    plan.t += seconds;
    if plan.swap && !plan.swapped && plan.t > 0.3 { this.on_button("swap"); plan.swapped = true; }
    // The aim goes there as a finger would, and keeps still to be looked at
    let part = limit((plan.t - 0.5) / 0.7, 0.0, 1.0);
    part = part * part * (3.0 - 2.0 * part);
    this.angle = plan.from + (plan.angle - plan.from) * part;
    this.demo_plan = plan;
    if plan.t >= 1.7 { this.angle = plan.angle; this.demo_plan = (); this.demo_shots += 1; this.shoot(); }
}

// Where a shot at an angle would stick, as [place, whether it came off a side]
fn demo_lands(angle) {
    let x = 0.5; let y = from_y(); let dx = sin(angle) * demo_step(); let dy = -cos(angle) * demo_step();
    let off = false;
    for i in 0..500 {
        x += dx; y += dy;
        if x < wide() / 2 { x = wide() - x; dx = -dx; off = true; }
        if x > 1.0 - wide() / 2 { x = 2.0 - wide() - x; dx = -dx; off = true; }
        if this.touches(x, y) { let at = this.place_near(x, y); return if at == () { () } else { [at, off] }; }
    }
    ()
}

// How good it would be for a goo of a color to stick there. The board is put back as it was
fn demo_worth(at, color) {
    let was = this.rows;
    while this.rows.len() <= at[0] { let empty = []; empty.pad(count(), -1); this.rows.push(empty); }
    let popped = [];
    let same = [];
    if color == 9 {
        let x = this.x_of(at[0], at[1]); let y = y_of(at[0]);
        for r in 0..this.rows.len() { for c in 0..count() { if this.rows[r][c] >= 0 && this.rows[r][c] != 6 && distance(x, y, this.x_of(r, c), y_of(r)) < wide() * 2.1 { popped.push([r, c]); } } }
    } else if color == 8 {
        for near in this.around(at[0], at[1]) { let other = this.at(near[0], near[1]); if other >= 0 && other < 5 && !popped.contains(near) { popped += this.group([near], other); } }
    } else {
        this.rows[at[0]][at[1]] = color;
        same = this.group([at], color);
        if same.len() > 2 { popped = same; }
    }
    let worth = 0;
    if popped.len() > 0 {
        for cell in popped { this.rows[cell[0]][cell[1]] = -1; }
        let top = []; for c in 0..count() { top.push([0, c]); }
        let held = #{};
        for cell in this.group(top, -1) { held["" + (cell[0] * 20 + cell[1])] = true; }
        let fell = 0; let woke = 0; let asleep = 0;
        for r in 0..this.rows.len() { for c in 0..count() {
            let cell = this.rows[r][c];
            if cell < 0 { continue; }
            if ("" + (r * 20 + c)) in held { if cell == 6 { asleep += 1; } continue; }
            fell += 1;
            if cell == 6 { woke += 1; }
        } }
        worth = popped.len() * 10 + fell * 16 + woke * 200 + (if asleep == 0 { 100000 } else { 0 });
        // (Higher up leaves less to hang from)
        for cell in popped { worth += max(8 - cell[0], 0); }
    } else {
        // Nothing pops: better next to its own color, high up, and near a friend
        let near = 99.0;
        for r in 0..this.rows.len() { for c in 0..count() { if this.rows[r][c] == 6 { near = min(near, distance(this.x_of(at[0], at[1]), y_of(at[0]), this.x_of(r, c), y_of(r))); } } }
        worth = (same.len() - 1) * 14 - at[0] * 4 - (near * 10.0).to_int() - 30;
        if at[0] >= setting("deepest") - 1 { worth -= 1000; }
    }
    this.rows = was;
    worth
}
