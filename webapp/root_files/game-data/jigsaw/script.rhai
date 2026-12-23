// Jigsaw: put the pieces of a picture where they go. `places` is where each piece is: -1 in the tray, or its place
// on the board. `tray` is the order they wait in, and `picked` the one chosen.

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
    let drawings = content("drawings");
    let drawing = drawings[random(drawings.len())];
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
    #{ name: drawing.name, colors: drawing.colors, size: size, pieces: pieces, placed: [], tray: shuffled(tray), picked: -1, says: "" }
}

fn board_box(i) { let n = level().across; let w = 0.9 / n; #{ x: 0.05 + (i % n) * w, y: 0.02 + (i / n) * w, w: w, h: w } }

fn tray_box(slot) { let n = level().across; let across = n * 3 / 2; let rows = (n * n + across - 1) / across; let w = 0.98 / across; #{ x: 0.01 + (slot % across) * w, y: 0.965 + (slot / across + 0.5) * 0.64 / rows - w / 2, w: w, h: w } }

fn spots() {
    let list = [];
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
    this.picked = -1;
    this.says = "";
    let b = board_box(place);
    burst(b.x + b.w / 2, b.y + b.h / 2, "chosen", 12);
    sound("place");
    true
}

fn on_spot(id) {
    let i = parse_int(id.sub_string(1));
    this.says = "";
    if id.starts_with("p") { this.picked = if this.picked == i { -1 } else { i }; sound("pick"); return "keep"; }
    if this.picked < 0 { return false; }
    this.put(this.picked, i)
}

fn on_drop(id, over) { if over.starts_with("b") { this.put(parse_int(id.sub_string(1)), parse_int(over.sub_string(1))) } else { false } }

fn finished() { if this.placed.len() < this.pieces.len() { false } else { #{ won: true, text: "There it is: " + this.name + "!" } } }

fn status() { if this.says != "" { this.says } else { "Pieces placed: " + this.placed.len() + " of " + this.pieces.len() } }

// A picture's sky, or anything else that goes from one color to another.
fn blended(top, bottom, from, to) { for i in 0..48 { plain_rect(-0.02, top + (bottom - top) * i / 48, 1.04, (bottom - top) / 48 + 0.002, mix(from, to, i / 47.0)); } }

// The picture itself, smooth however large its pieces are. One without a scene of its own is painted square by square.
fn art() {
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
    if this.finished() != false { art_piece(0.05, 0.02, 0.9, 0.9, [0, 0, 1, 1], [0, 0, 0, 0]); } else { for i in this.placed { let b = board_box(i); this.piece(i, b.x, b.y, b.w); } }
    let held = drag();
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
    }
    if moving != "" {
        let i = parse_int(moving.sub_string(1));
        let b = tray_box(this.tray.index_of(i));
        // (Its full size, held by its middle)
        lift(0.03);
        this.piece(i, b.x + b.w / 2 + held.dx - w / 2, b.y + b.h / 2 + held.dy - w / 2, w);
        lift(0);
    }
}
