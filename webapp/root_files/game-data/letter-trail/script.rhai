// Letter Trail: words on one theme wind through the board, and every letter belongs to one.
// `trail` is the cells picked so far, and `found` the words found, by their place in the solution.

fn start(puzzle) {
    #{ rows: puzzle.rows, cols: puzzle.cols, theme: puzzle.theme, letters: puzzle.letters, words: puzzle.solution, asleep: puzzle.asleep, found: [], trail: [], hinted: [], hints: 0, says: "" }
}

fn sleeps(row, col) { this.asleep != () && this.asleep.contains([row, col]) && this.found_at(row, col) < 0 }
// What a cell shows
fn letter(row, col) { if this.sleeps(row, col) { "?" } else { this.letters[row][col] } }
// How many words are still to find before a secret theme is told
fn hushed() { max((level().hush ?? 0) - this.found.len(), 0) }

fn found_at(row, col) {
    for i in this.found { if this.words[i].cells.contains([row, col]) { return i; } }
    -1
}

fn spelled() {
    let word = "";
    for at in this.trail { word += this.letter(at[0], at[1]); }
    word
}

// Adds a cell to the trail, or goes back a step. True when the trail changed.
fn reach(row, col) {
    let at = [row, col];
    if this.found_at(row, col) >= 0 { return false; }
    let count = this.trail.len();
    if count > 1 && this.trail[count - 2] == at { this.trail.pop(); return true; }
    if this.trail.contains(at) { return false; }
    if count > 0 {
        let last = this.trail[count - 1];
        if abs(last[0] - row) + abs(last[1] - col) != 1 { return false; }
    }
    this.trail.push(at);
    sound("step");
    this.says = "";
    for i in 0..this.words.len() {
        if this.words[i].cells == this.trail {
            this.found.push(i);
            this.says = this.words[i].word + "!";
            if (level().hush ?? 0) == this.found.len() { this.says += " The theme is " + this.theme + "."; sound("theme"); }
            for at in this.trail { let c = cell(at[0], at[1]); burst(c.x + c.w / 2, c.y + c.h / 2, "goo" + (i % 6 + 1), 5); }
            this.trail = [];
            this.hinted = [];
            sound("word");
        }
    }
    true
}

fn on_tap(row, col) {
    if this.trail.len() > 0 && this.trail[this.trail.len() - 1] == [row, col] { this.trail = []; return true; }
    // Tapping a letter that's in the word already goes back to it
    for i in 0..this.trail.len() { if this.trail[i] == [row, col] { this.trail.truncate(i + 1); sound("step"); return true; } }
    if this.reach(row, col) { return true; }
    // Anywhere else begins a new trail.
    this.trail = [];
    this.reach(row, col)
}

fn on_drag(row, col, first) {
    if first { this.trail = []; }
    this.reach(row, col)
}

fn on_drag_end() {
    if this.trail.len() > 2 { this.says = this.spelled() + " isn't one of them, or not that way."; }
    this.trail = [];
    true
}

fn on_button(id) {
    for i in 0..this.words.len() {
        if this.found.contains(i) { continue; }
        // The first hint shows where a word begins, and the next its length.
        let cells = this.words[i].cells;
        if this.hinted.len() == 0 { this.hinted = [cells[0]]; } else if this.hinted.len() == 1 { this.hinted = cells; } else { return false; }
        this.hints += 1;
        return true;
    }
    false
}

// What a demo does: word after word
fn watch_key() { this.theme }
fn next_press() {
    for i in 0..this.words.len() { if !this.found.contains(i) {
        if this.looked != i { this.looked = i; return ["wait", 0.9]; }
        let act = ["drag"]; for at in this.words[i].cells { act += at; }
        return #{ act: act, aim: 0.9, rest: 0.5 };
    } }
}

fn finished() { let all = this.found.len() == this.words.len(); if all && demo() { #{ won: true, text: "All found!" } } else { all } }

fn status() {
    let word = this.spelled();
    let hush = this.hushed();
    let says = (if hush > 0 { "Secret theme, told after " + hush + " more" } else { "Theme: " + this.theme }) + ". Found " + this.found.len() + " of " + this.words.len();
    if word != "" { says + ". " + word } else if this.says != "" { says + ". " + this.says } else { says }
}

fn describe(row, col) { (if this.sleeps(row, col) { "Asleep" } else { this.letters[row][col] }) + (if this.found_at(row, col) >= 0 { ", found" } else if this.trail.contains([row, col]) { ", on the trail" } else { "" }) }

fn path(cells, color) {
    let size = cell(0, 0).w;
    let along = [];
    for at in cells { let c = cell(at[0], at[1]); along.push([c.x + size / 2, c.y + size / 2]); }
    tube(along, size * 0.38, color);
    for at in cells {
        let c = cell(at[0], at[1]);
        let g = grow(color + at[0] + "-" + at[1]) * size * 0.8;
        oval(c.x + (size - g) / 2, c.y + (size - g) / 2, g, g, color);
    }
}

fn draw() {
    let colors = ["goo1", "goo2", "goo3", "goo4", "goo5", "goo6"];
    // A tray that holds the beads, each in its own hollow
    let one = cell(0, 0); let end = cell(this.rows - 1, this.cols - 1);
    tray(one.x, one.y, end.x + end.w - one.x, end.y + end.h - one.y, "tray", "rim");
    for row in 0..this.rows { for col in 0..this.cols { let c = cell(row, col); dent_oval(c.x + c.w * 0.05, c.y + c.h * 0.05, c.w * 0.9, c.h * 0.9, 0.0, "hollow"); } }
    for i in this.found { path(this.words[i].cells, colors[i % 6]); }
    path(this.trail, "trail");
    let size = cell(0, 0).w;
    for at in this.hinted {
        let c = cell(at[0], at[1]);
        ring(c.x + size * 0.08, c.y + size * 0.08, size * 0.84, size * 0.84, 0.01, "hint");
    }
    for row in 0..this.rows {
        for col in 0..this.cols {
            let c = cell(row, col);
            // Each letter sits in a clear bead, which swells a little when it's on the trail.
            let on = this.trail.contains([row, col]);
            let g = 0.8 + 0.1 * glide("on" + row + "-" + col, if on { 1.0 } else { 0.0 }) + 0.012 * wave(1.4, row * 0.7 + col * 0.45);
            // The one you're at is the goo that leads it.
            if on && this.trail[this.trail.len() - 1] == [row, col] {
                goo(#{ name: "lead", x: c.x + size * 0.01, y: c.y - size * 0.03, size: size * 0.98, color: "lead", mood: "happy", face: 0.56, clear: 0.2 });
                text(this.letter(row, col), c.x + size / 2, c.y + size * 0.66, size * 0.46, "ink");
                continue;
            }
            // (A letter that isn't told is a goo asleep)
            if !on && this.sleeps(row, col) {
                goo(#{ name: "zz" + row + "-" + col, x: c.x + size * 0.06, y: c.y + size * 0.02, size: size * 0.88, color: "sleeper", mood: "asleep", face: 0.5 });
                text("?", c.x + size / 2, c.y + size * 0.7, size * 0.4, "ink");
                continue;
            }
            oval(c.x + size * (1.0 - g) / 2, c.y + size * (1.0 - g) / 2, size * g, size * g, if on { "on" } else { "bead" });
            text(this.letter(row, col), c.x + size / 2, c.y + size * 0.52, size * 0.5, "ink");
        }
    }
}
