// Goo Mines: a goo sleeps on every square. Wake all the friendly ones, and leave the grumpy ones (`goo`) asleep. A number
// says how many of the goos around it are grumpy.
// Each cell of `seen` is 0 (covered), 1 (uncovered), or 2 (flagged). `tip` is the numbers a hint points at, and what they settle.

fn start(puzzle) {
    let near = table(puzzle.rows, puzzle.cols, 0);
    for row in 0..puzzle.rows {
        for col in 0..puzzle.cols {
            if puzzle.mines[row][col] {
                for r in max(row - 1, 0)..min(row + 2, puzzle.rows) {
                    for c in max(col - 1, 0)..min(col + 2, puzzle.cols) { near[r][c] += 1; }
                }
            }
        }
    }
    let game = #{ rows: puzzle.rows, cols: puzzle.cols, goo: puzzle.mines, near: near, seen: table(puzzle.rows, puzzle.cols, 0), flagging: false, stepped: (), tip: (), hints: 0 };
    game.uncover(puzzle.start.row, puzzle.start.col);
    game
}

// Uncovers a cell, and everything around it when no goo is near.
fn uncover(row, col) {
    let next = [[row, col]];
    while next.len() > 0 {
        let at = next.pop();
        let r = at[0];
        let c = at[1];
        if this.seen[r][c] != 0 { continue; }
        this.seen[r][c] = 1;
        if this.goo[r][c] { this.stepped = [r, c]; return; }
        if this.near[r][c] > 0 { continue; }
        for y in max(r - 1, 0)..min(r + 2, this.rows) {
            for x in max(c - 1, 0)..min(c + 2, this.cols) {
                if this.seen[y][x] == 0 { next.push([y, x]); }
            }
        }
    }
}

fn flags_near(row, col) {
    let count = 0;
    for r in max(row - 1, 0)..min(row + 2, this.rows) {
        for c in max(col - 1, 0)..min(col + 2, this.cols) { if this.seen[r][c] == 2 { count += 1; } }
    }
    count
}

fn on_tap(row, col) {
    this.tip = ();
    let seen = this.seen[row][col];
    if seen == 1 {
        // A number with all its flags placed uncovers the rest around it.
        if this.near[row][col] == 0 || this.flags_near(row, col) != this.near[row][col] { return false; }
        for r in max(row - 1, 0)..min(row + 2, this.rows) {
            for c in max(col - 1, 0)..min(col + 2, this.cols) { if this.seen[r][c] == 0 { this.uncover(r, c); } }
        }
    } else if this.flagging {
        return this.on_long(row, col);
    } else if seen == 2 {
        return false;
    } else {
        this.uncover(row, col);
    }
    if this.stepped != () { let c = cell(this.stepped[0], this.stepped[1]); burst(c.x + c.w / 2, c.y + c.h / 2, "grumpy", 40); shake(1.0); }
    sound(if this.stepped == () { "open" } else { "splat" });
    true
}

fn on_long(row, col) {
    let seen = this.seen[row][col];
    if seen == 1 { return false; }
    this.tip = ();
    this.seen[row][col] = 2 - seen;
    sound("flag");
    true
}

fn on_button(id) { if id == "hint" { return this.hint(); } this.flagging = !this.flagging; true }

fn lit(id) { id == "flag" && this.flagging }

/* ---- Hints: first the numbers to look at, and pressed again, what they settle ---- */

fn hint() {
    if this.tip != () { if this.tip.more { return false; } this.tip.more = true; this.tip.says = this.tip.then; sound("idea"); return "keep"; }
    this.hints = (this.hints ?? 0) + 1;
    this.tip = this.look_closely();
    this.tip.more = this.tip.at.is_empty();
    sound("idea");
    "keep"
}

// What a demo does: it looks at the numbers, and then does all that follows from them
fn next_press() {
    if this.todo == () { this.todo = []; }
    while !this.todo.is_empty() && this.seen[this.todo[0][0]][this.todo[0][1]] != 0 { this.todo.remove(0); }
    if this.todo.is_empty() {
        if this.tip == () { this.hint(); this.hints = 0; return ["wait", if this.tip.more { 0.6 } else { 1.0 }]; }
        if !this.tip.more { this.hint(); return ["wait", 0.7]; }
        this.todo = this.tip.to;
    }
    let at = this.todo[0];
    #{ act: [if this.goo[at[0]][at[1]] { "hold" } else { "cell" }] + at, aim: 0.35, rest: 0.25 }
}
fn look_closely() {
    for row in 0..this.rows { for col in 0..this.cols { if this.seen[row][col] == 2 && !this.goo[row][col] { return #{ at: [], to: [[row, col]], says: "This one isn't grumpy. Take its flag away." }; } } }
    // What each number still has to settle: the goos asleep around it, and how many of them are grumpy
    let open = [];
    for row in 0..this.rows { for col in 0..this.cols {
        if this.seen[row][col] != 1 || this.near[row][col] == 0 { continue; }
        let left = this.near[row][col];
        let to = [];
        for r in max(row - 1, 0)..min(row + 2, this.rows) { for c in max(col - 1, 0)..min(col + 2, this.cols) { if this.seen[r][c] == 2 { left -= 1; } else if this.seen[r][c] == 0 { to.push([r, c]); } } }
        if to.is_empty() { continue; }
        if left == 0 { return #{ at: [[row, col]], to: to, says: "Look at this number, and its flags.", then: "It has all its flags. The rest are friendly." }; }
        if left == to.len() { return #{ at: [[row, col]], to: to, says: "How many goos sleep around this one?", then: "Just as many as it says. All grumpy!" }; }
        open.push([[row, col], to, left]);
    } }
    // Two numbers side by side, where what only one of them sees is settled
    let which = table(this.rows, this.cols, -1);
    for i in 0..open.len() { let at = open[i][0]; which[at[0]][at[1]] = i; }
    for a in open { for r in max(a[0][0] - 2, 0)..min(a[0][0] + 3, this.rows) { for c in max(a[0][1] - 2, 0)..min(a[0][1] + 3, this.cols) {
        if which[r][c] < 0 || a[0] == [r, c] { continue; }
        let b = open[which[r][c]];
        let both = a[1]; let only = b[1].filter(|c| !both.contains(c));
        if b[2] - a[2] != only.len() { continue; }
        let other = b[1]; let free = a[1].filter(|c| !other.contains(c));
        if !only.is_empty() { return #{ at: [a[0], b[0]], to: only, says: "Compare these two numbers.", then: "What only one of them sees is grumpy." }; }
        if !free.is_empty() { return #{ at: [a[0], b[0]], to: free, says: "Compare these two numbers.", then: "What only one of them sees is friendly." }; }
    } } }
    // Anything else takes more numbers at once, so it's given away
    for one in open { for c in one[1] { if !this.goo[c[0]][c[1]] { return #{ at: [], to: [c], says: "This one is friendly. It takes three numbers to see it." }; } } }
    for row in 0..this.rows { for col in 0..this.cols { if this.seen[row][col] == 0 && !this.goo[row][col] { return #{ at: [], to: [[row, col]], says: "Count the grumpy ones left: this one is friendly." }; } } }
    #{ at: [], to: [], says: "Every friendly goo is awake." }
}

// How many grumpy goos have no flag yet
fn left() {
    let left = 0;
    for row in 0..this.rows { for col in 0..this.cols { if this.goo[row][col] { left += 1; } if this.seen[row][col] == 2 { left -= 1; } } }
    left
}

fn finished() {
    if this.stepped != () { return "Oh no! That goo was a grumpy one. Undo, and look again?"; }
    for row in 0..this.rows {
        for col in 0..this.cols { if !this.goo[row][col] && this.seen[row][col] != 1 { return false; } }
    }
    #{ won: true, text: "Every friendly goo is awake!" + with_hints(this.hints) }
}

fn status() { if this.tip != () { this.tip.says } else { "Grumpy goos to flag: " + this.left() } }

fn describe(row, col) {
    switch this.seen[row][col] {
        0 => "Asleep",
        2 => "Flagged",
        _ => if this.goo[row][col] { "Grumpy goo" } else if this.near[row][col] == 0 { "Clear" } else { "" + this.near[row][col] + " near" }
    }
}

// A goo asleep on its square. Every one of them looks the same, so nothing gives the grumpy ones away.
fn sleeper(c, n, mood, color, up, clear) {
    let breath = wave(3.2, n * 0.37) * 0.025;
    let h = c.h * (0.92 + breath);
    goo(#{ x: c.x - breath * 0.3 * c.w, y: c.y + c.h * 0.985 - h - up, w: c.w * (1.0 + breath * 0.6), h: h, color: color, mood: mood, clear: clear });
}

fn draw() {
    let inks = ["ink", "near1", "near2", "near3", "near4", "near5", "near6", "near7", "near8"];
    let over = this.stepped != ();
    let going = [];
    // Woven in stripes both ways, so rows and columns are easy to follow
    let one = cell(0, 0); let end = cell(this.rows - 1, this.cols - 1);
    for i in 0..this.rows { if i % 2 == 1 { let c = cell(i, 0); plain_rect(one.x, c.y, end.x + end.w - one.x, c.h, "weave"); } }
    for i in 0..this.cols { if i % 2 == 1 { let c = cell(0, i); plain_rect(c.x, one.y, c.w, end.y + end.h - one.y, "weave"); } }
    for row in 0..this.rows {
        for col in 0..this.cols {
            let c = cell(row, col);
            let n = row * 40 + col;
            let seen = this.seen[row][col];
            let grumpy = this.goo[row][col];
            // (How far a goo has hopped away)
            let off = if seen == 1 { 1.0 } else { 0.0 };
            let gone = 0.0;
            for part in ["a", "b", "c"] { off = glide(part + n, if off > 0.93 { 1.0 } else { 0.0 }); gone += min(off, 1.0) / 3.0; }
            if seen == 1 && !grumpy {
                let near = this.near[row][col];
                if near > 0 { text(near, c.x + c.w / 2, c.y + c.h * 0.52, c.h * 0.66 * grow("n" + n), inks[near]); }
                if gone < 0.97 { going.push([c, n, gone]); }
                continue;
            }
            plain_rect(c.x, c.y, c.w, c.h, if seen == 1 { "hit" } else { "nest" });
            if over && grumpy && seen != 2 {
                let g = grow("g" + n);
                goo(#{ name: "g" + n, x: c.x + c.w * (0.5 - 0.47 * g), y: c.y + c.h * (0.97 - 0.94 * g), size: c.w * 0.94 * g, color: "grumpy", mood: if seen == 1 { "angry" } else { "joy" } });
                continue;
            }
            if seen == 2 {
                // (A little smaller, to make room for the flag it holds)
                sleeper(#{ x: c.x + c.w * 0.02, y: c.y + c.h * 0.2, w: c.w * 0.8, h: c.h * 0.8 }, n, if over && !grumpy { "happy" } else { "worried" }, "marked", 0.0, 0.3);
                let g = grow("f" + n);
                picture("flag", c.x + c.w * 0.68, c.y + c.h * (0.94 - 0.9 * g), c.w * 0.36, c.h * 0.9 * g, "near3", wave(1.5, row + col * 0.7) * 4.0);
                if over && !grumpy { line(c.x + c.w * 0.15, c.y + c.h * 0.15, c.x + c.w * 0.85, c.y + c.h * 0.85, c.w * 0.1, "near3"); }
            } else { sleeper(c, n, "asleep", "cover", 0.0, 0.3); }
        }
    }
    grid_lines();
    // Where a finger is, along its row and column too, so what it covers can still be told. It can slide before it lets go.
    let at = if demo() { () } else { aimed() };
    if at != () && "row" in at && !over {
        let c = cell(at.row, at.col); let glow = fade("#ffffff", 0.32);
        plain_rect(one.x, c.y, end.x + end.w - one.x, c.h, glow); plain_rect(c.x, one.y, c.w, end.y + end.h - one.y, glow);
        frame(c.x - 0.004, c.y - 0.004, c.w + 0.008, c.h + 0.008, 0.015, 0.012, "hint2");
    }
    if this.tip != () { ring_cells(if this.tip.more { this.tip.to } else { this.tip.at }, if this.tip.more { "hint2" } else { "hint" }); }
    rect(0.475, 1.02, 0.51, 0.11, 0.035, "note");
    if this.tip != () { text_box(this.tip.says, 0.49, 1.024, 0.48, 0.102, 0.037, "ink"); }
    else { picture("flag", 0.51, 1.038, 0.07, 0.075, "near3"); let n = this.left(); text(if n == 0 { "All flagged" } else if n < 0 { "Too many flags" } else { "" + n + " to flag" }, 0.765, 1.077, 0.052, "ink"); }
    // Friendly goos hop up, happy to be awake, and are off
    for one in going {
        let c = one[0];
        let far = one[2];
        let s = 1.0 - far * 0.5;
        goo(#{ x: c.x + c.w * (0.5 - 0.47 * s), y: c.y + c.h * (0.5 - 0.47 * s) - c.h * 0.9 * sin(far * 3.0), size: c.w * 0.94 * s, color: fade("cover", 1.0 - far * far), mood: "joy" });
    }
}
