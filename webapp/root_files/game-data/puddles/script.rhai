// Puddles: every goo spreads into a rectangle that covers as many cells as its number.
// `puddles` is a list of #{ row, col, h, w }. `from` is where a new one starts, and `to` where it reaches so far.

fn start(puzzle) {
    #{ rows: puzzle.rows, cols: puzzle.cols, clues: puzzle.clues, puddles: [], from: (), to: () }
}

fn box(a, b) {
    #{ row: min(a.row, b.row), col: min(a.col, b.col), h: abs(a.row - b.row) + 1, w: abs(a.col - b.col) + 1 }
}

fn inside(p, row, col) { row >= p.row && row < p.row + p.h && col >= p.col && col < p.col + p.w }

fn meets(a, b) { a.row < b.row + b.h && b.row < a.row + a.h && a.col < b.col + b.w && b.col < a.col + a.w }

// The goos in a puddle.
fn goos(p) { this.clues.filter(|c| inside(p, c.row, c.col)) }

fn is_right(p) {
    let goos = this.goos(p);
    goos.len() == 1 && goos[0].size == p.h * p.w
}

// The place of a puddle's first goo among them all.
fn which(p) { for i in 0..this.clues.len() { if inside(p, this.clues[i].row, this.clues[i].col) { return i; } } 0 }

// Each goo's color, by its place among them all: the one whose nearest goo so far is farthest away.
fn hues() {
    let hues = [];
    for a in this.clues {
        let best = 0;
        let far = -1;
        for hue in 0..6 {
            let near = 99;
            for i in 0..hues.len() { if hues[i] == hue { let b = this.clues[i]; near = min(near, abs(a.row - b.row) + abs(a.col - b.col)); } }
            if near > far { far = near; best = hue; }
        }
        hues.push(best);
    }
    hues
}

fn add(p) {
    this.puddles.retain(|other| !meets(p, other));
    this.puddles.push(p);
    this.from = ();
    this.to = ();
    if this.is_right(p) { let a = cell(p.row, p.col); burst(a.x + a.w * p.w / 2, a.y + a.h * p.h / 2, "goo" + (this.hues()[this.which(p)] + 1), 14); }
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
    // A goo of 1 is a puddle by itself.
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
    for clue in this.clues { if clue.row == row && clue.col == col { says += "Goo of " + clue.size + ". "; } }
    for p in this.puddles { if inside(p, row, col) { says += "In a puddle " + p.h + " by " + p.w + (if this.is_right(p) { "" } else { ", not right yet" }); } }
    if says == "" { "Empty" } else { says }
}

fn puddle(p, fill, wrong) {
    let a = cell(p.row, p.col);
    // It springs in from its middle when it's let go.
    let gap = a.w * (0.035 + (if fill == "draft" { 0.0 } else { (1.0 - grow("p" + p.row + "-" + p.col + "-" + p.h + "-" + p.w)) * 0.3 }));
    pool(a.x + gap, a.y + gap, a.w * p.w - gap * 2, a.h * p.h - gap * 2, a.w * 0.3, fill);
    if wrong { frame(a.x + gap, a.y + gap, a.w * p.w - gap * 2, a.h * p.h - gap * 2, a.w * 0.3, 0.009, "wrong"); }
}

fn draw() {
    let colors = this.hues().map(|hue| "goo" + (hue + 1));
    for p in this.puddles {
        // (Its goo's color, so that neighbors rarely match)
        if this.is_right(p) { puddle(p, colors[this.which(p)], false); } else { puddle(p, "unsure", true); }
    }
    if this.from != () { puddle(box(this.from, this.to), "draft", false); }
    for i in 0..this.clues.len() {
        let clue = this.clues[i];
        let c = cell(clue.row, clue.col);
        let mood = "";
        for p in this.puddles { if inside(p, clue.row, clue.col) { mood = if this.is_right(p) { "happy" } else { "worried" }; } }
        // Its puddle is its own color, so a rim keeps it apart from that.
        goo(#{ name: "goo" + i, x: c.x + c.w * 0.07, y: c.y + c.h * 0.07, w: c.w * 0.86, h: c.h * 0.86, color: colors[i], mood: mood, face: 0.56, clear: 0.35, loose: 0.6 });
        text(clue.size, c.x + c.w / 2, c.y + c.h * 0.68, c.h * (if clue.size > 9 { 0.36 } else { 0.42 }), "ink");
    }
    if this.from != () {
        let p = box(this.from, this.to);
        let c = cell(this.to.row, this.to.col);
        let y = if c.y > 0.12 { c.y - 0.02 } else { c.y + c.h + 0.05 };
        let x = limit(c.x + c.w / 2, 0.06, 0.94);
        lift(0.012);
        rect(x - 0.055, y - 0.05, 0.11, 0.08, 0.024, "ink");
        text(p.h * p.w, x, y - 0.012, 0.055, "#ffffff");
        lift(0);
    }
}
