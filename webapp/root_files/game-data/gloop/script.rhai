// Gloop: equal neighbors merge into one worth double, and the cell left behind dries up.
// `blobs` has each cell's number, 0 for a dry one. `picked` is the blob chosen, or ().

fn start(puzzle) {
    #{ rows: puzzle.rows, cols: puzzle.cols, blobs: puzzle.blobs, picked: (), pop: (), size: 0.0 }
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
    this.pop = #{ row: row, col: col };
    this.size = 1.0;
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

// A merged blob swells for a moment.
fn on_frame(seconds) {
    if this.size <= 0.0 { return false; }
    this.size = max(this.size - seconds * 5.0, 0.0);
    true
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
    for row in 0..this.rows {
        for col in 0..this.cols {
            let c = cell(row, col);
            let worth = this.blobs[row][col];
            dent(c.x + c.w * 0.05, c.y + c.h * 0.05, c.w * 0.9, c.h * 0.9, c.w * 0.2, if worth == 0 { "dry" } else { "cell" });
            if worth == 0 { continue; }
            let step = 0;
            let v = worth;
            while v > 1 { v /= 2; step += 1; }
            let big = 0.76;
            if this.pop != () && this.pop.row == row && this.pop.col == col { big += this.size * 0.16; }
            let chosen = this.picked != () && this.picked.row == row && this.picked.col == col;
            if chosen { big = 0.86; }
            let side = c.w * glide("b" + row + "-" + col, big);
            picture("blob", c.x + (c.w - side) / 2, c.y + (c.h - side) / 2, side, side, colors[step % 8]);
            if chosen { ring(c.x + (c.w - side) / 2, c.y + (c.h - side) / 2, side, side, 0.01, "ink"); }
            text(worth, c.x + c.w / 2, c.y + c.h * 0.52, c.h * (if worth > 99 { 0.3 } else { 0.42 }), "ink");
        }
    }
}
