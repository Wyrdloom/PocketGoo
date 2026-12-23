// Jigsaw: put the square pieces of a picture where they go. `places` is where each piece is: -1 in the tray, or its place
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

fn tray_box(slot) { let n = level().across; let across = n * 3 / 2; let w = 0.98 / across; #{ x: 0.01 + (slot % across) * w, y: 0.95 + (slot / across) * w, w: w, h: w } }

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

fn piece(i, x, y, w) {
    let px = w / this.size;
    for run in this.pieces[i] { plain_rect(x + run[1] * px, y + run[0] * px, run[2] * px + 0.0006, px + 0.0006, this.colors[run[3]]); }
}

fn draw() {
    rect(0.035, 0.005, 0.93, 0.93, 0.015, "wood");
    plain_rect(0.05, 0.02, 0.9, 0.9, "board");
    let n = level().across;
    let w = 0.9 / n;
    for i in 1..n { plain_rect(0.05 + i * w - 0.001, 0.02, 0.002, 0.9, "line"); plain_rect(0.05, 0.02 + i * w - 0.001, 0.9, 0.002, "line"); }
    for i in this.placed { let b = board_box(i); this.piece(i, b.x, b.y, b.w); }
    let held = drag();
    let moving = if held == () { "" } else { held.id };
    for slot in 0..this.tray.len() {
        let i = this.tray[slot];
        if i < 0 || moving == "p" + i { continue; }
        let b = tray_box(slot);
        this.piece(i, b.x + b.w * 0.06, b.y + b.h * 0.06, b.w * 0.88);
        frame(b.x + b.w * 0.04, b.y + b.h * 0.04, b.w * 0.92, b.h * 0.92, 0.006, if this.picked == i { 0.012 } else { 0.004 }, if this.picked == i { "chosen" } else { "ink" });
    }
    if moving != "" {
        let i = parse_int(moving.sub_string(1));
        let b = tray_box(this.tray.index_of(i));
        // (Its full size, held by its middle)
        let x = b.x + b.w / 2 + held.dx - w / 2;
        let y = b.y + b.h / 2 + held.dy - w / 2;
        glow(x, y + 0.02, w, w, 0.03, "#00000066");
        this.piece(i, x, y, w);
        frame(x, y, w, w, 0.006, 0.006, "ink");
    }
}
