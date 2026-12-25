// Gloop: equal neighbors merge into one worth double, and the cell left behind dries up.
// `blobs` has each cell's number, 0 for a dry one. `picked` is the blob chosen, or ().
// `way` is the merges the puzzle was made with, `moves` those made so far, and `chain` how many in a row went on with the
// same blob. `tip` is what a hint points at. Some levels have a twist, which the way the puzzle was made with never minds:
// `ice` has the blobs that can't move until another joins them, and `fences` the neighbors that can't merge.

fn start(puzzle) {
    let game = #{ rows: puzzle.rows, cols: puzzle.cols, blobs: puzzle.blobs, picked: (), pop: (), way: puzzle.solution, moves: [], chain: 0, tip: (), hints: 0, looking: false, ice: [], fences: [] };
    let l = level();
    if (l.ice ?? 0) > 0 {
        // Of those that another joins before they move themselves
        let seen = []; let can = [];
        for m in game.way { let a = [m[0], m[1]]; let b = [m[2], m[3]]; if !seen.contains(a) { seen.push(a); } if !seen.contains(b) { seen.push(b); can.push(b); } }
        can = shuffled(can); game.ice = can.extract(0, min(l.ice, can.len()));
    }
    if (l.fences ?? 0) > 0 {
        let can = [];
        for r in 0..game.rows { for c in 0..game.cols { for to in [[r, c + 1], [r + 1, c]] {
            if to[0] >= game.rows || to[1] >= game.cols || game.blobs[r][c] == 0 || game.blobs[to[0]][to[1]] == 0 { continue; }
            if !game.way.contains([r, c] + to) && !game.way.contains(to + [r, c]) { can.push([r, c] + to); }
        } } }
        can = shuffled(can); game.fences = can.extract(0, min(l.fences, can.len()));
    }
    game
}
fn is_iced(row, col) { (this.ice ?? []).contains([row, col]) }
fn is_fenced(r, c, y, x) { this.fences != () && this.fences.len() > 0 && (this.fences.contains([r, c, y, x]) || this.fences.contains([y, x, r, c])) }
fn no(words, row, col) { let c = cell(row, col); rise(words, limit(c.x + c.w / 2, 0.28, 0.72), max(c.y, 0.06), 0.055, "ink"); sound("no"); }

fn beside(a, row, col) { abs(a.row - row) + abs(a.col - col) == 1 }

fn merge(row, col) {
    let from = this.picked;
    if from == () || !beside(from, row, col) { return false; }
    let worth = this.blobs[from.row][from.col];
    if worth == 0 || this.blobs[row][col] != worth { return false; }
    if this.is_fenced(from.row, from.col, row, col) { this.no("There's a fence between them", row, col); return false; }
    let at = (this.ice ?? []).index_of([row, col]);
    if at >= 0 { this.ice.remove(at); let c = cell(row, col); burst(c.x + c.w / 2, c.y + c.h / 2, "ice_edge", 16); sound("crack"); }
    this.blobs[row][col] = worth * 2;
    this.blobs[from.row][from.col] = 0;
    this.picked = ();
    this.tip = (); this.looking = false;
    if this.moves != () { this.moves.push([from.row, from.col, row, col]); }
    // (A blob that goes on merging makes a chain)
    let last = this.pop;
    this.chain = if last != () && ((last.row == from.row && last.col == from.col) || (last.row == row && last.col == col)) { (this.chain ?? 0) + 1 } else { 1 };
    this.pop = #{ row: row, col: col, from: from };
    let c = cell(row, col);
    let step = 0;
    let v = worth * 2;
    while v > 1 { v /= 2; step += 1; }
    burst(c.x + c.w / 2, c.y + c.h / 2, "goo" + (step % 8 + 1), 10 + min(this.chain, 8) * 4);
    rise(if this.chain > 2 { "Chain of " + this.chain + "!" } else { "" + worth * 2 }, limit(c.x + c.w / 2, 0.2, 0.8), max(c.y, 0.06), 0.065 + min(this.chain, 8) * 0.004, "ink");
    sound("merge" + min(this.chain, 6));
    true
}

fn on_tap(row, col) {
    if this.merge(row, col) { return true; }
    if this.blobs[row][col] == 0 || (this.picked != () && this.picked.row == row && this.picked.col == col) {
        this.picked = ();
    } else if this.is_iced(row, col) { this.picked = (); this.no("Frozen until one joins it", row, col); } else {
        this.picked = #{ row: row, col: col };
        sound("pick");
    }
    "keep"
}

fn on_drag(row, col, first) {
    if first {
        if this.is_iced(row, col) { this.no("Frozen until one joins it", row, col); }
        this.picked = if this.blobs[row][col] == 0 || this.is_iced(row, col) { () } else { #{ row: row, col: col } };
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
            for to in [[row + 1, col], [row, col + 1]] {
                if to[0] < this.rows && to[1] < this.cols && this.blobs[to[0]][to[1]] == worth && !(this.is_iced(row, col) && this.is_iced(to[0], to[1])) && !this.is_fenced(row, col, to[0], to[1]) { return true; }
            }
        }
    }
    false
}

// A hint first shows which blob to move, and then where to
fn on_button(id) {
    if this.tip != () { if this.tip.more { return false; } this.tip.more = true; sound("idea"); return "keep"; }
    this.hints = (this.hints ?? 0) + 1;
    this.picked = ();
    // Every merge so far may be one of those the puzzle was made with, and then the rest of them still work
    let on = this.way != () && this.moves != ();
    if on { for m in this.moves { if !this.way.contains(m) { on = false; break; } } }
    if on { for m in this.way { if !this.moves.contains(m) { this.point(m); return "keep"; } } }
    this.looking = true;
    "keep"
}
fn point(m) { this.tip = #{ from: [m[0], m[1]], to: [m[2], m[3]], more: false, says: "" }; sound("idea"); }

// All the merges there are, as [the merge, the board after it], with the board as one list, where a frozen one is below 0
fn steps_from(at) {
    let cols = this.cols; let count = 0; let all = [];
    for i in 0..at.len() {
        let worth = at[i]; if worth == 0 { continue; }
        count += 1;
        if worth < 0 { continue; }
        for to in [if i % cols + 1 < cols { i + 1 } else { -1 }, i + cols, if i % cols > 0 { i - 1 } else { -1 }, i - cols] {
            if to < 0 || to >= at.len() || abs(at[to]) != worth || this.is_fenced(i / cols, i % cols, to / cols, to % cols) { continue; }
            let next = at; next[i] = 0; next[to] = worth * 2;
            // (The smallest first, since they have the fewest left to meet)
            all.push([[i / cols, i % cols, to / cols, to % cols], next, worth]);
        }
    }
    if count == 1 { return true; }
    all.sort(|a, b| a[2] - b[2]);
    all.map(|s| [s[0], s[1]])
}

fn on_frame(seconds) {
    if this.looking != true { return false; }
    let flat = []; for row in this.blobs { flat += row; }
    for i in this.ice ?? [] { flat[i[0] * this.cols + i[1]] *= -1; }
    let found = this.search_deep("gloop", "steps_from", flat, 12);
    if !found.done && found.known < 12000 { return true; }
    this.looking = false;
    if found.steps.len() > 0 && found.left > 0 { this.point(found.steps[0][0]); } else {
        this.tip = #{ from: (), more: true, says: if found.done { "It can't be finished from here any more. Undo, and ask again." } else { "I see no way on from here. Undo a few, and ask again." } };
        sound("back");
    }
    true
}

// What a demo does: the merges the board was made with
fn next_press() {
    for m in this.way { if !this.moves.contains(m) {
        if this.moves.is_empty() && this.tip == () { this.point(m); return ["wait", 1.2]; }
        return #{ act: ["drag"] + m, aim: 0.5, rest: 0.35 };
    } }
}
fn words() {
    let left = this.left();
    if this.looking == true { "Let me think..." }
    else if this.tip != () { if this.tip.says != "" { this.tip.says } else if this.tip.more { "Merge these two next." } else { "This one has somewhere to go. Press Hint again to see where." } }
    else if left > 1 && !this.can_merge() { "Nothing can merge now. Undo, and try another way." }
    else if this.moves == [] && (this.ice ?? []).len() > 0 { "Join a frozen blob to free it" }
    else if this.moves == [] && (this.fences ?? []).len() > 0 { "Blobs can't merge through a fence" }
    else { "" + left + (if left == 1 { " blob left" } else { " blobs left" }) }
}

fn finished() { if this.left() > 1 { false } else { #{ won: true, text: "One big blob. Well done!" + with_hints(this.hints) } } }

fn status() {
    let left = this.left();
    if left > 1 && !this.can_merge() { return "Stuck with " + left + " left. Undo, or reset and try another way."; }
    "Blobs left: " + left
}

fn describe(row, col) {
    let worth = this.blobs[row][col];
    if worth == 0 { "Dry" } else { "" + worth + (if this.picked != () && this.picked.row == row && this.picked.col == col { ", chosen" } else { "" }) + if this.is_iced(row, col) { ", frozen" } else { "" } }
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
            let mood = if this.is_iced(row, col) { "asleep" } else if chosen { "surprised" } else if stuck { "sad" } else { "" };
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
            // A frozen one sleeps in a block of ice
            if this.is_iced(row, col) {
                let g = c.w * 0.05;
                rect(c.x + g, c.y + g, c.w - g * 2, c.h - g * 2, c.w * 0.16, "ice"); frame(c.x + g, c.y + g, c.w - g * 2, c.h - g * 2, c.w * 0.16, c.w * 0.045, "ice_edge");
                line(c.x + c.w * 0.2, c.y + c.h * 0.36, c.x + c.w * 0.38, c.y + c.h * 0.17, c.w * 0.035, "ice_edge"); line(c.x + c.w * 0.2, c.y + c.h * 0.5, c.x + c.w * 0.27, c.y + c.h * 0.42, c.w * 0.035, "ice_edge");
            }
            text(worth, x, y - side * 0.31, side * (if worth > 99 { 0.32 } else { 0.42 }), "ink");
        }
    }
    for f in this.fences ?? [] {
        let a = cell(f[0], f[1]); let b = cell(f[2], f[3]); let w = a.w * 0.12;
        if f[0] == f[2] { rect(b.x - w / 2, a.y + a.h * 0.1, w, a.h * 0.8, w / 2, "fence"); for k in [0.1, 0.9] { oval(b.x - w * 0.85, a.y + a.h * k - w * 0.85, w * 1.7, w * 1.7, "fence"); } }
        else { rect(a.x + a.w * 0.1, b.y - w / 2, a.w * 0.8, w, w / 2, "fence"); for k in [0.1, 0.9] { oval(a.x + a.w * k - w * 0.85, b.y - w * 0.85, w * 1.7, w * 1.7, "fence"); } }
    }
    if this.tip != () && this.tip.from != () { ring_cells(if this.tip.more { [this.tip.from, this.tip.to] } else { [this.tip.from] }, "hint"); }
    draw_nudge(this.words());
}
