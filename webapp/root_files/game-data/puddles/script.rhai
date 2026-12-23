// Puddles: every drop spreads into a rectangle that covers as many cells as its number.
// `puddles` is a list of #{ row, col, h, w }. `from` is where a new one starts, and `to` where it reaches so far.

fn start(puzzle) {
    #{ rows: puzzle.rows, cols: puzzle.cols, clues: puzzle.clues, puddles: [], from: (), to: () }
}

fn box(a, b) {
    #{ row: min(a.row, b.row), col: min(a.col, b.col), h: abs(a.row - b.row) + 1, w: abs(a.col - b.col) + 1 }
}

fn inside(p, row, col) { row >= p.row && row < p.row + p.h && col >= p.col && col < p.col + p.w }

fn meets(a, b) { a.row < b.row + b.h && b.row < a.row + a.h && a.col < b.col + b.w && b.col < a.col + a.w }

// The drops in a puddle.
fn drops(p) { this.clues.filter(|c| inside(p, c.row, c.col)) }

fn is_right(p) {
    let drops = this.drops(p);
    drops.len() == 1 && drops[0].size == p.h * p.w
}

fn add(p) {
    this.puddles.retain(|other| !meets(p, other));
    this.puddles.push(p);
    this.from = ();
    this.to = ();
    if this.is_right(p) { let a = cell(p.row, p.col); burst(a.x + a.w * p.w / 2, a.y + a.h * p.h / 2, "goo" + ((p.row * 2 + p.col * 3) % 6 + 1), 14); }
    sound(if this.is_right(p) { "right" } else { "spread" });
}

fn on_tap(row, col) {
    let here = #{ row: row, col: col };
    if this.from != () {
        this.add(box(this.from, here));
        return true;
    }
    let count = this.puddles.len();
    this.puddles.retain(|p| !inside(p, row, col));
    if this.puddles.len() < count { return true; }
    // A drop of 1 is a puddle by itself.
    for clue in this.clues {
        if clue.row == row && clue.col == col && clue.size == 1 {
            this.add(box(here, here));
            return true;
        }
    }
    this.from = here;
    this.to = here;
    "keep"
}

fn on_drag(row, col, first) {
    if first { this.from = #{ row: row, col: col }; }
    this.to = #{ row: row, col: col };
    "keep"
}

fn on_drag_end() {
    if this.from == () { return false; }
    this.add(box(this.from, this.to));
    true
}

fn finished() {
    let covered = 0;
    for p in this.puddles {
        if !this.is_right(p) { return false; }
        covered += p.h * p.w;
    }
    covered == this.rows * this.cols
}

fn describe(row, col) {
    let says = "";
    for clue in this.clues { if clue.row == row && clue.col == col { says += "Drop of " + clue.size + ". "; } }
    for p in this.puddles { if inside(p, row, col) { says += "In a puddle " + p.h + " by " + p.w + (if this.is_right(p) { "" } else { ", not right yet" }); } }
    if says == "" { "Empty" } else { says }
}

fn puddle(p, fill, line) {
    let a = cell(p.row, p.col);
    // It springs in from its middle when it's let go.
    let gap = a.w * (0.07 + (if fill == "draft" { 0.0 } else { (1.0 - grow("p" + p.row + "-" + p.col + "-" + p.h + "-" + p.w)) * 0.3 }));
    rect(a.x + gap, a.y + gap, a.w * p.w - gap * 2, a.h * p.h - gap * 2, a.w * 0.28, fill);
    frame(a.x + gap, a.y + gap, a.w * p.w - gap * 2, a.h * p.h - gap * 2, a.w * 0.28, 0.008, line);
}

fn draw() {
    let colors = ["goo1", "goo2", "goo3", "goo4", "goo5", "goo6"];
    for p in this.puddles {
        if this.is_right(p) { puddle(p, colors[(p.row * 2 + p.col * 3) % 6], "ink"); } else { puddle(p, "unsure", "wrong"); }
    }
    if this.from != () {
        let p = box(this.from, this.to);
        puddle(p, "draft", "ink");
    }
    for clue in this.clues {
        let c = cell(clue.row, clue.col);
        picture("drop", c.x + c.w * 0.2, c.y + c.h * 0.14, c.w * 0.6, c.h * 0.68, "drop");
        text(clue.size, c.x + c.w / 2, c.y + c.h * 0.55, c.h * (if clue.size > 9 { 0.3 } else { 0.36 }), "#ffffff");
    }
    if this.from != () {
        let p = box(this.from, this.to);
        let c = cell(this.to.row, this.to.col);
        let y = if c.y > 0.12 { c.y - 0.02 } else { c.y + c.h + 0.05 };
        let x = limit(c.x + c.w / 2, 0.06, 0.94);
        rect(x - 0.05, y - 0.045, 0.1, 0.07, 0.02, "ink");
        text(p.h * p.w, x, y - 0.008, 0.05, "#ffffff");
    }
}
