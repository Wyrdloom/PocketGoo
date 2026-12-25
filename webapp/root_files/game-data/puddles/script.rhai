// Puddles: every goo spreads into a rectangle that covers as many cells as its number.
// `puddles` is a list of #{ row, col, h, w }. `from` is where a new one starts, and `to` where it reaches so far. `answer`
// is the puddles there have to be, and `tip` what a hint shows. A shy goo has a size of 0 and takes any, and `stones` are the
// cells that stay dry.

fn start(puzzle) {
    #{ rows: puzzle.rows, cols: puzzle.cols, clues: puzzle.clues, stones: puzzle.stones ?? [], puddles: [], from: (), to: (), answer: puzzle.solution, tip: (), hints: 0 }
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
    goos.len() == 1 && (goos[0].size == p.h * p.w || goos[0].size == 0)
}
fn on_stone(p) { for s in this.stones ?? [] { if inside(p, s[0], s[1]) { return true; } } false }
fn has_shy() { for c in this.clues { if c.size == 0 { return true; } } false }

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

// The one puddle that's right for a goo
fn answer_for(clue) { for p in this.answer { if inside(p, clue.row, clue.col) { return p; } } }
fn same(a, b) { a.row == b.row && a.col == b.col && a.h == b.h && a.w == b.w }
// How many ways a goo can still spread, with the puddles that are down
fn ways(clue) {
    let count = 0; let shapes = [];
    if clue.size > 0 { for h in 1..clue.size + 1 { if clue.size % h == 0 { shapes.push([h, clue.size / h]); } } }
    else { for h in 1..this.rows + 1 { for w in 1..this.cols + 1 { if h * w <= 12 { shapes.push([h, w]); } } } }
    for shape in shapes {
        let h = shape[0]; let w = shape[1];
        for row in max(clue.row - h + 1, 0)..clue.row + 1 {
            for col in max(clue.col - w + 1, 0)..clue.col + 1 {
                if row + h > this.rows || col + w > this.cols { continue; }
                let p = #{ row: row, col: col, h: h, w: w };
                if this.on_stone(p) || this.goos(p).len() != 1 { continue; }
                let free = true;
                for other in this.puddles { if meets(p, other) { free = false; break; } }
                if free { count += 1; }
            }
        }
    }
    count
}

// A hint points at a puddle that's wrong, or at the goo with the fewest ways to go. Pressed again, it shows how that one lies
fn on_button(id) {
    // (A puzzle begun before there were hints has to look its answer up)
    if this.answer == () { this.answer = puzzle().solution; }
    this.from = (); this.to = ();
    if this.tip != () { if this.tip.more { return false; } this.tip.more = true; this.tip.says = "Its puddle goes here."; sound("idea"); return "keep"; }
    this.hints = (this.hints ?? 0) + 1;
    sound("idea");
    for p in this.puddles {
        let clue = this.clues[this.which(p)];
        if this.goos(p).len() != 1 || !same(p, this.answer_for(clue)) { this.tip = #{ at: [clue.row, clue.col], more: false, says: "This puddle can't stay as it is. Press Hint again to see how it lies." }; return "keep"; }
    }
    let best = (); let least = 999;
    for clue in this.clues {
        let done = false; for p in this.puddles { if inside(p, clue.row, clue.col) { done = true; } }
        if done { continue; }
        // (A shy one last, when the others have made room for it)
        let n = this.ways(clue) + if clue.size == 0 { 100 } else { 0 };
        if n < least { least = n; best = clue; }
    }
    this.tip = #{ at: [best.row, best.col], more: false, says: if best.size == 0 { "Look at the room around this shy goo. What's left for it?" } else if least == 1 { "This goo can spread only one way now." } else { "Try this goo. It has only " + least + " ways to spread." } };
    "keep"
}
// What a demo does: the goo with the fewest ways to go, as a hint finds it, and then its puddle
fn next_press() {
    if this.tip == () { this.on_button("hint"); this.hints = 0; return ["wait", 1.1]; }
    let at = this.tip.at; let clue = this.clues.find(|c| c.row == at[0] && c.col == at[1]); let p = this.answer_for(clue);
    #{ act: if p.h * p.w == 1 { ["cell", p.row, p.col] } else { ["drag", p.row, p.col, p.row + p.h - 1, p.col + p.w - 1] }, aim: 0.6, rest: 0.3 }
}
fn words() {
    if this.tip != () { return this.tip.says; }
    if this.puddles.is_empty() {
        let shy = this.has_shy(); let dry = (this.stones ?? []).len() > 0;
        if shy && dry { return "Shy goos hide their size, and stones stay dry"; } if shy { return "Work out what the shy goos hide"; } if dry { return "Stones stay dry. Go around them"; }
    }
    let left = this.rows * this.cols - (this.stones ?? []).len(); for p in this.puddles { left -= p.h * p.w; }
    if left == 0 { if this.finished() == false { "It's full, but a red puddle isn't right yet." } else { "Goo from edge to edge!" } } else { "" + left + (if left == 1 { " cell" } else { " cells" }) + " still dry" }
}

fn add(p) {
    this.tip = ();
    if this.on_stone(p) { this.from = (); this.to = (); let a = cell(p.row, p.col); rise("Not over a stone", limit(a.x + a.w * p.w / 2, 0.25, 0.75), max(a.y, 0.06), 0.055, "ink"); shake(0.25); sound("no"); return; }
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
    if this.on_stone(box(here, here)) { return false; }
    let count = this.puddles.len();
    this.puddles.retain(|p| !inside(p, row, col));
    if this.puddles.len() < count { this.tip = (); return true; }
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
    if covered < this.rows * this.cols - (this.stones ?? []).len() { return false; }
    #{ won: true, text: "Solved!" + with_hints(this.hints) }
}

fn describe(row, col) {
    let says = "";
    for clue in this.clues { if clue.row == row && clue.col == col { says += if clue.size == 0 { "Shy goo of some size. " } else { "Goo of " + clue.size + ". " }; } }
    if this.on_stone(#{ row: row, col: col, h: 1, w: 1 }) { return "Stone"; }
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
    for s in this.stones ?? [] {
        let c = cell(s[0], s[1]);
        dent(c.x + c.w * 0.04, c.y + c.h * 0.04, c.w * 0.92, c.h * 0.92, c.w * 0.22, "bed");
        rect(c.x + c.w * 0.12, c.y + c.h * 0.2, c.w * 0.74, c.h * 0.6, c.w * 0.28, "stone"); rect(c.x + c.w * 0.24, c.y + c.h * 0.13, c.w * 0.42, c.h * 0.42, c.w * 0.19, "stone_top");
    }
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
        let size = clue.size;
        // (A shy one says its size once it has a puddle)
        if size == 0 { size = "?"; for p in this.puddles { if inside(p, clue.row, clue.col) { size = p.h * p.w; } } }
        text(size, c.x + c.w / 2, c.y + c.h * 0.68, c.h * (if clue.size > 9 { 0.36 } else { 0.42 }), "ink");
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
    if this.tip != () {
        if this.tip.more { let p = this.answer_for(#{ row: this.tip.at[0], col: this.tip.at[1] }); let a = cell(p.row, p.col); frame(a.x, a.y, a.w * p.w, a.h * p.h, a.w * 0.3, 0.016 + 0.004 * wave(1.6, 0), "hint"); } else { ring_cells([this.tip.at], "hint"); }
    }
    draw_nudge(this.words());
}
