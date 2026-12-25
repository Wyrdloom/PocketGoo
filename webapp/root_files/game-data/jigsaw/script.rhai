// Jigsaw: put the pieces of a picture where they go. `places` is where each piece is: -1 in the tray, or its place
// on the board. `tray` is the order they wait in, and `picked` the one chosen. `peek` shows the picture faintly, `edges` dims
// every piece but those of its sides, and `tip` is the piece a hint is about.

// A drawing's rows as stretches of one color, [row, col, length, letter], which are quicker to draw than squares.
fn runs(rows) {
    let list = [];
    for r in 0..rows.len() {
        let letters = rows[r].to_chars();
        let from = 0;
        for c in 1..letters.len() + 1 {
            if c == letters.len() || letters[c] != letters[from] { list.push([r, from, c - from, "" + letters[from]]); from = c; }
        }
    }
    list
}

fn start(puzzle) {
    // Mostly a new picture, and now and then one drawn by hand
    let drawings = content("drawings");
    let drawing = if random(5) == 0 { drawings[random(drawings.len())] } else { make_level(1, puzzle.seed) };
    let n = level().across;
    let size = drawing.rows.len() / n;
    let pieces = [];
    let tray = [];
    for i in 0..n * n {
        let part = [];
        for r in 0..size { part.push(drawing.rows[(i / n) * size + r].sub_string((i % n) * size, size)); }
        pieces.push(runs(part));
        tray.push(i);
    }
    #{ name: drawing.name, scene: if "scene" in drawing { drawing.scene } else { () }, colors: drawing.colors, size: size, pieces: pieces, placed: [], tray: shuffled(tray), picked: -1, says: "", peek: false, edges: false, tip: -1 }
}

// A new picture: a time of day, a kind of land, and what's there. `rows` is about the same thing in squares of one color, for
// saying what's on a piece.
fn make(plan) {
    let goos = [];
    let paints = shuffled([["#56b943", "g", "Green"], ["#ff77ae", "i", "Pink"], ["#4f9ff0", "n", "Blue"], ["#f6903c", "o", "Orange"], ["#a873f0", "p", "Purple"], ["#f2c93c", "y", "Yellow"], ["#e2473c", "r", "Red"]]);
    let moods = shuffled(["joy", "happy", "surprised", "joy", "happy"]);
    let many = plan.goos;
    for i in 0..many {
        let size = if many == 1 { 0.5 + random() * 0.12 } else if many == 2 { 0.36 + random() * 0.08 } else { 0.25 + random() * 0.07 };
        goos.push(#{ x: (i + 0.5) / many - size / 2 + (random() - 0.5) * 0.06, y: 0.93 - size * 0.86 - random() * 0.05, size: size, color: paints[i][0], letter: paints[i][1], mood: moods[i], hat: ["", "crown", "flower", ""][random(4)] });
    }
    let things = [];
    for i in 0..3 + random(3) { things.push([i * 0.24 - 0.08 + random() * 0.12, 0.03 + random() * 0.26, 0.17 + random() * 0.15]); }
    let trees = [];
    for i in 0..3 + random(4) { trees.push([random() * 0.94 - 0.02, 0.6 + random() * 0.06, 0.1 + random() * 0.08]); }
    let scene = #{ time: plan.time, land: plan.land, goos: goos, clouds: things, trees: trees, sun: 0.08 + random() * 0.6, high: 0.04 + random() * 0.12, rise: random() * 0.12, balloon: if plan.balloon { [0.1 + random() * 0.6, 0.06 + random() * 0.1, random(3)] } else { () }, turn: random(100) };
    let rows = [];
    let sky = #{ morning: "b", noon: "b", evening: "o", night: "n" }[plan.time];
    let floor = #{ meadow: "g", snow: "w", desert: "y", beach: "y" }[plan.land];
    for r in 0..24 {
        let line = "";
        for c in 0..24 {
            let x = (c + 0.5) / 24.0;
            let y = (r + 0.5) / 24.0;
            let one = if y > 0.68 { floor } else if plan.land == "beach" && y > 0.5 { "n" } else { sky };
            if distance(x, y, scene.sun + 0.11, scene.high + 0.11) < 0.11 { one = if plan.time == "night" { "w" } else { "y" }; }
            for g in goos { if abs(x - g.x - g.size / 2) < g.size * 0.42 && y > g.y + g.size * 0.08 && y < g.y + g.size * 0.94 { one = g.letter; } }
            line += one;
        }
        rows.push(line);
    }
    #{ name: (if many == 1 { paints[0][2] + " goo" } else { ["", "Two", "Three"][many - 1] + " goos" }) + #{ meadow: " in the meadow", snow: " in the snow", desert: " in the desert", beach: " at the beach" }[plan.land], scene: scene, colors: #{}, rows: rows }
}

fn draw_hat(hat, x, y, size) {
    if hat == "crown" { sign("crown", x + size * 0.33, y - size * 0.1, size * 0.34, size * 0.26, "#ffcf3f"); }
    if hat == "flower" { let w = size * 0.26; sign("flower", x + size * 0.6, y - size * 0.02, w, w, "#ff8fb8"); oval(x + size * 0.6 + w * 0.36, y - size * 0.02 + w * 0.36, w * 0.28, w * 0.28, "#fff0a0"); }
}

/* ---- A picture that's finished wakes up. It's painted only once, so what moves is drawn over it ---- */

fn on_x(x) { 0.05 + x * 0.9 }
fn on_y(y) { 0.02 + y * 0.9 }
// A goo that stretches up now and then. It never gets smaller, or the painted one behind it would show
fn draw_awake(i, x, y, w, h, color, hat) {
    let up = h * (0.05 + 0.08 * max(wave(2.1, i * 2.1), 0.0));
    // (Not see-through, and no lower than the picture)
    goo(#{ name: "awake" + i, x: on_x(x), y: on_y(y - up), w: w * 0.9, h: (min(h, 0.985 - y) + up) * 0.9, color: color, mood: "joy", clear: 0, loose: 0.3 });
    draw_hat(hat, on_x(x), on_y(y - up), w * 0.9);
}
fn draw_awake() {
    // (Not for somebody who asked for less movement, when waves stand still)
    if wave(0.0, 1.57) < 0.5 { return; }
    let s = this.scene; let t = this.awake ?? 0.0;
    if s != () {
        if s.time == "night" { for i in 0..9 { let k = (i * 7 + 3) % 26; let w = 0.02 + 0.022 * max(wave(1.3 + i * 0.2, i * 1.3), 0.0); plain_sign("star", on_x((k * 37 + s.turn) % 100 / 100.0), on_y((k * 53 % 50) / 100.0), w, w, "#fff3b8"); } }
        for i in 0..s.goos.len() { let g = s.goos[i]; draw_awake(i, g.x, g.y, g.size, g.size, g.color, g.hat); }
        if s.land == "snow" { for i in 0..14 { let y = ((i * 37 % 97) / 100.0 + t * (0.05 + i % 3 * 0.02)) % 1.0; plain_oval(on_x(limit((i * 61 % 100) / 100.0 + 0.02 * wave(1.1, i), 0.01, 0.97)), on_y(y * 0.97), 0.013, 0.013, "#ffffff"); } }
        else if s.time != "night" {
            // A butterfly goes from here to there
            let x = 0.5 + 0.38 * wave(0.43, 1.5); let y = 0.5 + 0.16 * wave(0.97, 1.0); let flap = 0.6 + 0.4 * abs(wave(7.0, 0)); let c = if s.land == "beach" { "#ffffff" } else { "#ff8fb8" };
            for side in [-1, 1] { let w = 0.05 * flap; plain_sign("heart", on_x(x) + if side < 0 { -w } else { 0.0 }, on_y(y), w, 0.055, c, side * 20); }
            plain_rect(on_x(x) - 0.003, on_y(y) + 0.008, 0.006, 0.042, 0.003, "#4a3550");
        }
        return;
    }
    switch this.name {
        "Goo" => draw_awake(0, 0.12, 0.13, 0.76, 0.8, "#56b943", ""),
        "Balloon" => draw_awake(0, 0.44, 0.655, 0.125, 0.125, "#ff77ae", ""),
        "Fish" => for i in 0..7 { let y = 1.0 - ((i * 0.151 + t * 0.09) % 1.0); let w = 0.018 + i % 3 * 0.008; ring(on_x(0.84 + 0.02 * wave(1.7, i) + i % 4 * 0.025), on_y(y * 0.94), w, w, 0.004, "#ffffffd0"); },
        _ => for i in 0..7 { let w = 0.055 * max(wave(1.5, i * 1.7), 0.0); if w > 0.004 { plain_sign("star", on_x(0.1 + (i * 37 % 80) / 100.0) - w / 2, on_y(0.12 + (i * 23 % 75) / 100.0) - w / 2, w, w, "#fff8d0"); } }
    }
}

// A made picture, from what `make` chose
fn made_art(s) {
    let sky = #{ morning: ["#6f8fe8", "#ffd9b0"], noon: ["#4aa3ea", "#d8f2ff"], evening: ["#6d4fb0", "#ffa545"], night: ["#17204f", "#4b5fae"] }[s.time];
    let night = s.time == "night";
    blended(0.0, 0.72, sky[0], sky[1]);
    if night { for i in 0..26 { let w = 0.012 + (i * 7 % 4) * 0.006; plain_sign("star", (i * 37 + s.turn) % 100 / 100.0, (i * 53 % 58) / 100.0, w, w, "#fff3b8"); } }
    glow(s.sun, s.high, 0.22, 0.22, 0.14, if night { "#cfd8ff" } else { "#fff0a0" });
    if night { sign("moon", s.sun, s.high, 0.2, 0.2, "#fff0b0"); } else { sign("sun", s.sun - 0.02, s.high - 0.02, 0.26, 0.26, if s.time == "evening" { "#ffdf5c" } else { "#ffcf3f" }); }
    let cloud = #{ morning: "#fff1ec", noon: "#ffffff", evening: "#f7b0a8", night: "#7f8fd0" }[s.time];
    for c in s.clouds { sign("cloud", c[0], c[1], c[2], c[2] * 0.55, cloud); }
    let dim = if night { 0.45 } else if s.time == "evening" { 0.16 } else { 0.0 };
    let tint = if night { "#1b2560" } else { "#a04a50" };
    switch s.land {
        "beach" => {
            blended(0.5, 0.74, mix("#2f86d0", tint, dim), mix("#7fd4f5", tint, dim * 0.7));
            for i in 0..16 { plain_rect((i * 41 + s.turn) % 100 / 100.0 - 0.05, 0.52 + i * 0.012, 0.12, 0.006, 0.003, "#ffffff50"); }
            let x = 0.1 + s.rise * 5.0;
            plain_triangle(x + 0.01, 0.34, 0.1, 0.15, "#fffdf7"); plain_triangle(x + 0.075, 0.37, 0.06, 0.12, "#ffd2c4"); sign("petal", x + 0.055, 0.445, 0.05, 0.16, "#c0563c", 90);
            blended(0.7, 1.02, mix("#fbe3a0", tint, dim * 0.8), mix("#e0b060", tint, dim * 0.8));
            for i in 0..9 { oval((i * 31 + s.turn) % 100 / 100.0, 0.78 + (i * 13 % 20) / 100.0, 0.035, 0.022, ["#f2b7c4", "#ffffff", "#e8a07a"][i % 3]); }
        }
        "desert" => {
            for i in 0..3 { let x = -0.1 + i * 0.4 + s.rise; let w = 0.28 + (i * 5 % 3) * 0.05; rect(x, 0.5 - s.rise, w, 0.4, 0.04, mix(["#c9683c", "#b85a3a", "#d67a48"][i], tint, dim)); plain_rect(x, 0.55 - s.rise, w, 0.03, mix("#e89a62", tint, dim)); }
            oval(-0.3, 0.64, 1.0, 0.6, mix("#f2c878", tint, dim)); oval(0.3, 0.68, 1.1, 0.6, mix("#e8b45c", tint, dim));
            for t in s.trees { let c = mix("#4f9a4a", tint, dim); let w = t[2] * 0.3; rect(t[0], t[1] - t[2] * 0.5, w, t[2] * 1.5, w / 2, c); rect(t[0] - w * 1.2, t[1], w * 1.4, w * 0.8, w * 0.4, c); rect(t[0] - w * 1.2, t[1] - w, w * 0.8, w * 1.6, w * 0.4, c); }
        }
        _ => {
            let snow = s.land == "snow";
            plain_triangle(0.42 - s.rise, 0.26 + s.rise, 0.9, 0.6, mix("#6b8fd0", tint, dim)); plain_triangle(-0.3 + s.rise, 0.2 + s.rise, 0.9, 0.66, mix("#7d72bc", tint, dim));
            picture("shade", -0.3 + s.rise, 0.2 + s.rise, 0.9, 0.66, mix("#6458a0", tint, dim)); picture("snow", -0.3 + s.rise, 0.2 + s.rise, 0.9, 0.66, mix("#ffffff", tint, dim * 0.6));
            for t in s.trees { for i in 0..3 { triangle(t[0], t[1] - t[2] * 0.6 + i * t[2] * 0.36, t[2], t[2] * 0.8, mix(mix("#2f7a3a", "#49a04a", i / 2.0), if snow && i == 0 { "#ffffff" } else { tint }, if snow && i == 0 { 0.8 - dim } else { dim })); } }
            oval(-0.35, 0.66, 1.05, 0.7, mix(if snow { "#eaf4ff" } else { "#8fcf5a" }, tint, dim)); oval(0.3, 0.7, 1.1, 0.7, mix(if snow { "#d6e8fa" } else { "#74bb46" }, tint, dim));
            if !snow { for i in 0..14 { let y = 0.8 + (i * 3 % 5) * 0.036; let x = (i * 29 + s.turn) % 98 / 100.0; sign("flower", x, y, 0.045, 0.045, ["#ff8fb8", "#ffd84e", "#ffffff", "#c79aff"][i % 4]); } }
        }
    }
    if s.balloon != () {
        let b = s.balloon;
        let stripes = [["#e2473c", "#ffd84e", "#4f8fe0"], ["#a873f0", "#ffffff", "#ff77ae"], ["#f6903c", "#fff0a0", "#56b943"]][b[2]];
        for i in 0..3 { let w = 0.22 - i * 0.075; sign("drop", b[0] + 0.11 - w / 2, b[1], w, 0.25, stripes[i], 180); }
        for x in [0.085, 0.135] { line(b[0] + x, b[1] + 0.23, b[0] + x, b[1] + 0.28, 0.003, "#5b3f2a"); }
        rect(b[0] + 0.08, b[1] + 0.275, 0.06, 0.045, 0.01, "#a8703c");
    }
    for g in s.goos {
        plain_oval(g.x + g.size * 0.06, g.y + g.size * 0.84, g.size * 0.88, g.size * 0.17, "#0000002c");
        goo(#{ x: g.x, y: g.y, size: g.size, color: g.color, mood: g.mood, clear: 0.3 });
        draw_hat(g.hat, g.x, g.y, g.size);
    }
    if s.land == "snow" { for i in 0..40 { let w = 0.008 + (i * 7 % 4) * 0.004; plain_oval((i * 61 + s.turn) % 100 / 100.0, (i * 37 % 97) / 100.0, w, w, "#ffffffd8"); } }
}

fn board_box(i) { let n = level().across; let w = 0.9 / n; #{ x: 0.05 + (i % n) * w, y: 0.02 + (i / n) * w, w: w, h: w } }

fn tray_box(slot) { let n = level().across; let across = n * 3 / 2; let rows = (n * n + across - 1) / across; let w = 0.98 / across; #{ x: 0.01 + (slot % across) * w, y: 0.965 + (slot / across + 0.5) * 0.55 / rows - w / 2, w: w, h: w } }

/* ---- Help: a faint picture to go by, which pieces are its sides, and where one goes ---- */

fn help_spots() {
    if this.placed.len() == this.pieces.len() { return []; }
    let on = |yes| if yes == true { ", on" } else { ", off" };
    [#{ id: "see", x: 0.03, y: 1.535, w: 0.3, h: 0.075, label: "Show the picture faintly" + on.call(this.peek) }, #{ id: "edges", x: 0.35, y: 1.535, w: 0.3, h: 0.075, label: "Light up the pieces of the sides" + on.call(this.edges) }, #{ id: "hint", x: 0.67, y: 1.535, w: 0.3, h: 0.075, label: "Show where a piece goes" }]
}
fn is_side(i) { let n = level().across; i % n == 0 || i % n == n - 1 || i / n == 0 || i / n == n - 1 }
// The piece to do next: the sides first, each near the last one, so the picture grows
fn next_piece() {
    let n = level().across; let best = ();
    let last = if this.placed.is_empty() { 0 } else { this.placed[this.placed.len() - 1] };
    for i in this.tray {
        if i < 0 { continue; }
        let far = abs(i % n - last % n) + abs(i / n - last / n) - (if is_side(i) { 100 } else { 0 });
        if best == () || far < best[0] { best = [far, i]; }
    }
    if best == () { -1 } else { best[1] }
}
// The first press shows where a piece goes, and the next one puts it there
fn hint_pressed() {
    let tip = this.tip ?? -1;
    if tip >= 0 && tip == this.picked && this.tray.contains(tip) { return this.put(tip, tip); }
    if this.picked < 0 { this.picked = this.next_piece(); }
    this.tip = this.picked;
    sound("pick");
    "keep"
}

fn spots() {
    let list = if demo() { [] } else { this.help_spots() };
    let n = level().across;
    for i in 0..n * n {
        if !this.placed.contains(i) { let b = board_box(i); list.push(#{ id: "b" + i, x: b.x, y: b.y, w: b.w, h: b.h, label: "Row " + (i / n + 1) + ", column " + (i % n + 1) }); }
    }
    for slot in 0..this.tray.len() {
        let i = this.tray[slot];
        if i >= 0 { let b = tray_box(slot); list.push(#{ id: "p" + i, x: b.x, y: b.y, w: b.w, h: b.h, label: "Piece " + (slot + 1) + ": " + this.looks(i) + (if this.picked == i { ", chosen" } else { "" }), drag: true }); }
    }
    list
}

// The colors on a piece, for people who can't see it.
fn looks(i) {
    let seen = [];
    let says = "";
    let names = content("color_names");
    for run in this.pieces[i] { if !seen.contains(run[3]) { seen.push(run[3]); says += (if says == "" { "" } else { ", " }) + (if run[3] in names { names[run[3]].to_lower() } else { run[3] }); } }
    says
}

// Two pieces can look just the same, and either will do.
fn put(i, place) {
    if i != place {
        if this.pieces[i] != this.pieces[place] { this.says = "It doesn't go there."; shake(0.3); sound("no"); this.picked = -1; return "keep"; }
        this.tray[this.tray.index_of(place)] = i;
        this.tray[this.tray.index_of(i)] = -1;
    } else { this.tray[this.tray.index_of(i)] = -1; }
    this.placed.push(place);
    this.picked = -1; this.tip = -1;
    this.says = "";
    let b = board_box(place);
    burst(b.x + b.w / 2, b.y + b.h / 2, "chosen", 12);
    sound("place");
    if this.placed.len() == this.pieces.len() && !demo() { fireworks(["#ffd84e", "#ff77ae", "#56b943", "#4f9ff0"], 0.4); sound("done"); }
    true
}

fn on_key(key) {
    if demo() || this.placed.len() == this.pieces.len() { return false; }
    switch key { "h" => this.on_spot("hint"), "p" => this.on_spot("see"), "e" => this.on_spot("edges"), _ => false }
}
fn on_spot(id) {
    switch id {
        "hint" => return this.hint_pressed(),
        "see" => { this.peek = this.peek != true; sound("pick"); return "keep"; }
        "edges" => { this.edges = this.edges != true; sound("pick"); return "keep"; }
        _ => ()
    }
    let i = parse_int(id.sub_string(1));
    this.says = "";
    if id.starts_with("p") { this.picked = if this.picked == i { -1 } else { i }; sound("pick"); return "keep"; }
    if this.picked < 0 { return false; }
    this.put(this.picked, i)
}

fn on_drop(id, over) { if over.starts_with("b") { this.put(parse_int(id.sub_string(1)), parse_int(over.sub_string(1))) } else { false } }

fn on_frame(seconds) {
    if this.placed.len() == this.pieces.len() { this.awake = (this.awake ?? 0.0) + seconds; }
    // (It comes to rest after a minute, for the battery)
    if !demo() { return (this.awake ?? 0.0) > 0.0 && this.awake < 60.0; }
    if this.placed.len() < this.pieces.len() { this.awake = 0.0; }
    this.demo_frame(seconds);
    true
}

fn finished() { if this.placed.len() < this.pieces.len() || demo() { false } else { #{ won: true, text: "There it is: " + this.name + "!" } } }

fn status() { if this.says != "" { this.says } else { "Pieces placed: " + this.placed.len() + " of " + this.pieces.len() } }

// A picture's sky, or anything else that goes from one color to another.
fn blended(top, bottom, from, to) { for i in 0..48 { plain_rect(-0.02, top + (bottom - top) * i / 48, 1.04, (bottom - top) / 48 + 0.002, mix(from, to, i / 47.0)); } }

// The picture itself, smooth however large its pieces are. One without a scene of its own is painted square by square.
fn art() {
    if this.scene != () { made_art(this.scene); return; }
    switch this.name {
        "Sunset" => {
            blended(0.0, 0.62, "#6d4fb0", "#ffa545");
            glow(0.2, 0.22, 0.6, 0.6, 0.2, "#ffe27a");
            oval(0.33, 0.36, 0.34, 0.34, "#ffdf5c");
            for c in [[0.05, 0.12, 0.3, "#b77fd0"], [0.62, 0.07, 0.34, "#c98bd0"], [0.7, 0.3, 0.26, "#f7a08a"], [0.02, 0.34, 0.24, "#f59a86"]] { plain_sign("cloud", c[0], c[1], c[2], c[2] * 0.5, fade(c[3], 0.8)); }
            for h in [[-0.2, 0.44, 0.62, 0.4, "#3f8a4a"], [0.62, 0.45, 0.62, 0.4, "#3f8a4a"], [-0.3, 0.5, 0.55, 0.3, "#2f7340"], [0.74, 0.51, 0.6, 0.3, "#2f7340"]] { oval(h[0], h[1], h[2], h[3], h[4]); }
            blended(0.6, 1.0, "#6fb7ea", "#274f94");
            for i in 0..11 { let w = 0.34 - i * 0.02 + 0.03 * (i % 2); plain_rect(0.5 - w / 2, 0.62 + i * 0.034, w, 0.013, 0.006, fade("#ffe27a", 0.85 - i * 0.05)); }
            for i in 0..9 { plain_rect((i * 37 % 100) / 100.0, 0.66 + i * 0.036, 0.12, 0.006, 0.003, "#ffffff40"); }
            for b in [[0.2, 0.22], [0.27, 0.18], [0.78, 0.24]] { line(b[0], b[1], b[0] + 0.02, b[1] + 0.012, 0.006, "#3b2a55"); line(b[0] + 0.02, b[1] + 0.012, b[0] + 0.04, b[1], 0.006, "#3b2a55"); }
        }
        "Goo" => {
            blended(0.0, 0.88, "#58b4f0", "#d4f0ff");
            for c in [[0.02, 0.06, 0.26], [0.7, 0.1, 0.28], [0.8, 0.45, 0.24], [-0.06, 0.4, 0.2]] { sign("cloud", c[0], c[1], c[2], c[2] * 0.55, "#ffffff"); }
            oval(-0.3, 0.72, 0.9, 0.5, "#8fcf5a"); oval(0.4, 0.74, 0.9, 0.5, "#7cc24a");
            blended(0.88, 1.02, "#f5ad4e", "#dd8230");
            for i in 0..9 { sign("flower", 0.02 + i * 0.112, 0.8 + (i * 7 % 5) * 0.012, 0.06, 0.06, ["#ff7fb0", "#ffd45c", "#a873f0"][i % 3]); oval(0.043 + i * 0.112, 0.823 + (i * 7 % 5) * 0.012, 0.014, 0.014, "#fff6d0"); }
            goo(#{ x: 0.12, y: 0.13, w: 0.76, h: 0.8, color: "#56b943", mood: "joy", clear: 0.3 });
        }
        "Balloon" => {
            blended(0.0, 1.0, "#4aa3ea", "#d2efff");
            for c in [[0.74, 0.12, 0.34], [-0.04, 0.68, 0.34], [0.68, 0.74, 0.36], [0.02, 0.2, 0.2], [0.34, 0.9, 0.26]] { sign("cloud", c[0], c[1], c[2], c[2] * 0.55, "#ffffff"); }
            for x in [0.4, 0.47, 0.54, 0.61] { line(x + (x - 0.505) * 0.9, 0.62, x, 0.78, 0.006, "#5b3f2a"); }
            let stripes = ["#e2473c", "#f6a03c", "#ffd84e", "#4f8fe0", "#ffd84e", "#f6a03c", "#e2473c"];
            for i in 0..4 { let w = 0.6 - i * 0.17; sign("drop", 0.5 - w / 2, 0.02, w, 0.68, stripes[i], 180); }
            rect(0.41, 0.77, 0.19, 0.13, 0.03, "#a8703c"); rect(0.395, 0.755, 0.22, 0.035, 0.015, "#c98a4c");
            for i in 0..3 { plain_rect(0.42, 0.81 + i * 0.028, 0.17, 0.005, "#7a4a2099"); }
            goo(#{ x: 0.44, y: 0.655, size: 0.125, color: "#ff77ae", mood: "joy", clear: 0.3 });
        }
        "Mountain" => {
            blended(0.0, 0.86, "#58aaf0", "#e6f4ff");
            glow(0.62, -0.02, 0.4, 0.4, 0.12, "#fff0a0"); sign("sun", 0.68, 0.04, 0.26, 0.26, "#ffcf3f");
            for c in [[0.02, 0.1, 0.22], [0.42, 0.06, 0.2]] { sign("cloud", c[0], c[1], c[2], c[2] * 0.55, "#ffffff"); }
            plain_triangle(0.42, 0.38, 0.9, 0.6, "#5a7fc0"); plain_triangle(-0.3, 0.46, 0.8, 0.5, "#6b8fd0");
            plain_triangle(-0.1, 0.18, 0.96, 0.76, "#7d62b4");
            // (Its far side is in the shade, and its top in snow)
            picture("shade", -0.1, 0.18, 0.96, 0.76, "#5f4796"); picture("snow", -0.1, 0.18, 0.96, 0.76, "#ffffff");
            for t in [[0.02, 0.62, 0.15], [0.12, 0.68, 0.12], [0.84, 0.64, 0.15], [0.76, 0.7, 0.11], [0.62, 0.72, 0.1]] { for i in 0..3 { triangle(t[0] + i * 0.0, t[1] + i * t[2] * 0.4, t[2], t[2] * 0.8, mix("#2f7a3a", "#49a04a", i / 2.0)); } }
            oval(-0.3, 0.8, 0.95, 0.5, "#8fcf5a"); oval(0.35, 0.82, 1.0, 0.5, "#74bb46");
            for i in 0..10 { let y = 0.89 + (i * 3 % 4) * 0.025; plain_sign("flower", (i * 29 % 96) / 100.0, y, 0.034, 0.034, ["#ff8fb8", "#ffd84e", "#ffffff"][i % 3]); }
        }
        "Fish" => {
            blended(0.0, 0.88, "#7fd4f5", "#22579c");
            for i in 0..5 { plain_rect(0.02 + i * 0.22, -0.2, 0.07, 1.1, 0.03, "#ffffff16", 18); }
            blended(0.87, 1.02, "#f7dc8a", "#dcae55");
            for w in [[0.86, 0.66, 3], [0.93, 0.7, 5], [0.13, 0.72, 2]] { tube([[w[0], 0.93], [w[0] + 0.02, w[1] + 0.12], [w[0] - 0.015, w[1] + 0.05], [w[0] + 0.01, w[1]]], 0.03, "#3fa24a", "#7fd45c"); }
            sign("heart", -0.06, 0.28, 0.4, 0.44, "#e2473c", -90);
            sign("petal", 0.42, 0.18, 0.26, 0.3, "#f6863c", -50); sign("petal", 0.46, 0.6, 0.16, 0.2, "#f6863c", -130);
            oval(0.22, 0.29, 0.62, 0.42, "#ffcf3f");
            for x in [0.38, 0.55] { rect(x, 0.31, 0.075, 0.38, 0.037, "#f6863c"); }
            oval(0.66, 0.37, 0.12, 0.12, "#ffffff"); oval(0.695, 0.4, 0.06, 0.065, "#2b2433"); plain_oval(0.705, 0.407, 0.02, 0.02, "#ffffff");
            line(0.75, 0.57, 0.81, 0.545, 0.012, "#a8481f");
            for b in [[0.88, 0.36, 0.05], [0.91, 0.24, 0.035], [0.87, 0.14, 0.055], [0.94, 0.07, 0.03]] { ring(b[0], b[1], b[2], b[2], 0.006, "#ffffffc0"); plain_oval(b[0] + b[2] * 0.2, b[1] + b[2] * 0.2, b[2] * 0.22, b[2] * 0.22, "#ffffffc0"); }
            for i in 0..7 { oval(0.05 + i * 0.14, 0.93 + (i * 5 % 3) * 0.015, 0.05, 0.03, ["#e8a07a", "#c9b7a0", "#f2b7c4"][i % 3]); }
        }
        _ => {
            let n = level().across;
            let px = 1.0 / (n * this.size);
            for i in 0..n * n { for run in this.pieces[i] { plain_rect(((i % n) * this.size + run[1]) * px, ((i / n) * this.size + run[0]) * px, run[2] * px + 0.001, px + 0.001, this.colors[run[3]]); } }
        }
    }
}

// Which way each side of a piece goes, the same for the two pieces that share it.
fn sides(i) {
    let n = level().across;
    let row = i / n;
    let col = i % n;
    let tab = |r, c, way| if (r * 5 + c * 3 + r * c + way) % 2 == 0 { 1 } else { -1 };
    [
        if row == 0 { 0 } else { -tab.call(row - 1, col, 0) },
        if col == n - 1 { 0 } else { tab.call(row, col, 1) },
        if row == n - 1 { 0 } else { tab.call(row, col, 0) },
        if col == 0 { 0 } else { -tab.call(row, col - 1, 1) },
    ]
}

fn piece(i, x, y, w) {
    let n = level().across;
    let part = 1.0 / n;
    art_piece(x, y, w, w, [(i % n) * part, (i / n) * part, part, part], sides(i));
}

fn draw() {
    tray(0.05, 0.02, 0.9, 0.9, "board", "wood");
    let n = level().across;
    let w = 0.9 / n;
    for i in 1..n { plain_rect(0.05 + i * w - 0.001, 0.02, 0.002, 0.9, "line"); plain_rect(0.05, 0.02 + i * w - 0.001, 0.9, 0.002, "line"); }
    let whole = this.placed.len() == this.pieces.len();
    if this.peek == true && !whole { art_piece(0.05, 0.02, 0.9, 0.9, [0, 0, 1, 1], [0, 0, 0, 0]); plain_rect(0.05, 0.02, 0.9, 0.9, "faint"); }
    if whole { art_piece(0.05, 0.02, 0.9, 0.9, [0, 0, 1, 1], [0, 0, 0, 0]); this.draw_awake(); } else { for i in this.placed { let b = board_box(i); this.piece(i, b.x, b.y, b.w); } }
    if (this.tip ?? -1) >= 0 && this.tip == this.picked && !whole {
        // Where a hint says the chosen one goes
        let b = board_box(this.tip); let by = 0.004 * wave(1.5, 0);
        frame(b.x - by, b.y - by, b.w + by * 2.0, b.h + by * 2.0, 0.02, 0.014, "chosen"); frame(b.x - by + 0.004, b.y - by + 0.004, b.w + by * 2.0 - 0.008, b.h + by * 2.0 - 0.008, 0.017, 0.006, "hint");
    }
    // A shallower tray for the pieces still to place
    if !whole { dent(0.006, 0.962, 0.988, 0.556, 0.04, "loose"); }
    let held = this.carried();
    let moving = if held == () { "" } else { held.id };
    for slot in 0..this.tray.len() {
        let i = this.tray[slot];
        if i < 0 || moving == "p" + i { continue; }
        let b = tray_box(slot);
        // (Room for its tabs. The chosen one stands up out of the tray)
        let up = glide("up" + i, if this.picked == i { 1.0 } else { 0.0 });
        let size = b.w * (0.7 + 0.1 * up);
        if up > 0.1 { glow(b.x, b.y - b.w * 0.04, b.w, b.w, b.w * 0.16, fade("chosen", 0.75 * min(up, 1.0))); }
        lift(0.004 + 0.012 * max(up, 0.0));
        this.piece(i, b.x + (b.w - size) / 2, b.y + (b.h - size) / 2 - b.w * 0.05 * up, size);
        lift(0);
        // (Which are its sides: the others are dimmed)
        if this.edges == true { if !is_side(i) { plain_rect(b.x + b.w * 0.02, b.y + b.w * 0.02, b.w * 0.96, b.w * 0.96, b.w * 0.2, "dim"); } }
    }
    if moving != "" {
        let i = parse_int(moving.sub_string(1));
        let b = tray_box(this.tray.index_of(i));
        // (Its full size, held by its middle)
        carried(true); lift(0.03);
        this.piece(i, b.x + b.w / 2 + held.dx - w / 2, b.y + b.h / 2 + held.dy - w / 2, w);
        lift(0); carried(false);
    }
    if !demo() { for b in this.help_spots() {
        let on = b.id == "see" && this.peek == true || b.id == "edges" && this.edges == true;
        rect(b.x, b.y, b.w, b.h, 0.036, if on { "hint" } else { "button" });
        text(#{ see: "Peek", edges: "Sides", hint: if (this.tip ?? -1) >= 0 && this.tip == this.picked { "Put it in" } else { "Hint" } }[b.id], b.x + b.w / 2.0, b.y + b.h / 2.0 + 0.002, 0.044, if on { "ink" } else { "#ffffff" });
    } }
    this.demo_banner(1.2);
}

/* ---- A demo: from a corner around the sides, then the middle, as most people do it ---- */
fn demo_tour() { [0, 1, 2] }
fn demo_frame(seconds) {
    if this.demo_waits(seconds) { return; }
    let i = this.auto.aim;
    if this.auto.held != () { this.auto.held = (); this.put(i, i); this.demo_aims((), 0.2); return; }
    if i != () {
        let from = tray_box(this.tray.index_of(i)); let to = board_box(i);
        this.picked = -1;
        this.demo_carries("p" + i, to.x + to.w / 2 - from.x - from.w / 2, to.y + to.h / 2 - from.y - from.h / 2, if level().across > 5 { 0.6 } else { 0.8 });
        return;
    }
    let n = level().across; let best = this.next_piece();
    if best < 0 { this.demo_ends(this.name + "!"); return; }
    this.on_spot("p" + best);
    this.demo_aims(best, if n > 5 { 0.35 } else { 0.55 });
}

// On a phone held sideways: the puzzle, then the tray beside it
fn sideways() { [[0.02, 0.0, 0.96, 0.945], [0.0, 0.955, 1.0, 0.665]] }
