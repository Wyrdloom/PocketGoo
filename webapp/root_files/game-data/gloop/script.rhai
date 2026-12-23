// Gloop: equal neighbors merge into one worth double, and the cell left behind dries up.
// `blobs` has each cell's number, 0 for a dry one. `picked` is the blob chosen, or ().

fn start(puzzle) {
    #{ rows: puzzle.rows, cols: puzzle.cols, blobs: puzzle.blobs, picked: (), pop: () }
}

fn beside(a, row, col) { abs(a.row - row) + abs(a.col - col) == 1 }

fn merge(row, col) {
    let from = this.picked;
    if from == () || !beside(from, row, col) { return false; }
    let worth = this.blobs[from.row][from.col];
    if worth == 0 || this.blobs[row][col] != worth { return false; }
    this.blobs[row][col] = worth * 2;
    this.blobs[from.row][from.col] = 0;
    this.picked = ();
    this.pop = #{ row: row, col: col, from: from };
    let c = cell(row, col);
    let step = 0;
    let v = worth * 2;
    while v > 1 { v /= 2; step += 1; }
    burst(c.x + c.w / 2, c.y + c.h / 2, "goo" + (step % 8 + 1), 12);
    rise("+" + worth * 2, c.x + c.w / 2, c.y, 0.07, "ink");
    sound("merge");
    true
}

fn on_tap(row, col) {
    if this.merge(row, col) { return true; }
    if this.blobs[row][col] == 0 || (this.picked != () && this.picked.row == row && this.picked.col == col) {
        this.picked = ();
    } else {
        this.picked = #{ row: row, col: col };
        sound("pick");
    }
    "keep"
}

fn on_drag(row, col, first) {
    if first {
        this.picked = if this.blobs[row][col] == 0 { () } else { #{ row: row, col: col } };
        return "keep";
    }
    this.merge(row, col)
}

fn left() {
    let count = 0;
    for row in this.blobs { for blob in row { if blob > 0 { count += 1; } } }
    count
}

fn can_merge() {
    for row in 0..this.rows {
        for col in 0..this.cols {
            let worth = this.blobs[row][col];
            if worth == 0 { continue; }
            if row + 1 < this.rows && this.blobs[row + 1][col] == worth { return true; }
            if col + 1 < this.cols && this.blobs[row][col + 1] == worth { return true; }
        }
    }
    false
}

fn finished() { this.left() == 1 }

fn status() {
    let left = this.left();
    if left > 1 && !this.can_merge() { return "Stuck with " + left + " left. Undo, or reset and try another way."; }
    "Blobs left: " + left
}

fn describe(row, col) {
    let worth = this.blobs[row][col];
    if worth == 0 { "Dry" } else { "" + worth + (if this.picked != () && this.picked.row == row && this.picked.col == col { ", chosen" } else { "" }) }
}

fn draw() {
    let colors = ["goo1", "goo2", "goo3", "goo4", "goo5", "goo6", "goo7", "goo8"];
    let stuck = this.left() > 1 && !this.can_merge();
    for row in 0..this.rows {
        for col in 0..this.cols {
            let c = cell(row, col);
            let worth = this.blobs[row][col];
            // A blob that merged comes sliding in from where it was.
            let slide = changed("w" + row + "-" + col, worth);
            dent(c.x + c.w * 0.05, c.y + c.h * 0.05, c.w * 0.9, c.h * 0.9, c.w * 0.2, if worth == 0 { "dry" } else { "cell" });
            if worth == 0 { continue; }
            let step = 0;
            let v = worth;
            while v > 1 { v /= 2; step += 1; }
            let big = min(0.8 + step * 0.012, 0.86);
            let chosen = this.picked != () && this.picked.row == row && this.picked.col == col;
            let x = c.x + c.w / 2;
            let y = c.y + c.h * 0.92;
            let mood = if chosen { "surprised" } else if stuck { "sad" } else { "" };
            if slide > 0.0 && this.pop != () && this.pop.from != () && this.pop.row == row && this.pop.col == col {
                let from = cell(this.pop.from.row, this.pop.from.col);
                let back = slide * slide * slide;
                x += (from.x - c.x) * back;
                y += (from.y - c.y) * back;
                big += slide * (1.0 - slide) * 0.4;
                mood = "joy";
            }
            if chosen { big = 0.9; frame(c.x + c.w * 0.03, c.y + c.h * 0.03, c.w * 0.94, c.h * 0.94, c.w * 0.21, 0.01, "ink"); }
            let side = c.w * glide("b" + row + "-" + col, big);
            goo(#{ name: "g" + row + "-" + col, x: x - side * 0.52, y: y - side, w: side * 1.04, h: side, color: colors[step % 8], mood: mood, face: 0.62, loose: 0.6 });
            text(worth, x, y - side * 0.31, side * (if worth > 99 { 0.32 } else { 0.42 }), "ink");
        }
    }
}
