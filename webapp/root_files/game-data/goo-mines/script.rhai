// Goo Mines: a goo sleeps on every square. Wake all the friendly ones, and leave the grumpy ones (`goo`) asleep. A number
// says how many of the goos around it are grumpy.
// Each cell of `seen` is 0 (covered), 1 (uncovered), or 2 (flagged).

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
    let game = #{ rows: puzzle.rows, cols: puzzle.cols, goo: puzzle.mines, near: near, seen: table(puzzle.rows, puzzle.cols, 0), flagging: false, stepped: () };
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
    this.seen[row][col] = 2 - seen;
    sound("flag");
    true
}

fn on_button(id) { this.flagging = !this.flagging; true }

fn lit(id) { this.flagging }

fn finished() {
    if this.stepped != () { return "Oh no! That goo was a grumpy one."; }
    for row in 0..this.rows {
        for col in 0..this.cols { if !this.goo[row][col] && this.seen[row][col] != 1 { return false; } }
    }
    true
}

fn status() {
    let left = 0;
    for row in 0..this.rows {
        for col in 0..this.cols {
            if this.goo[row][col] { left += 1; }
            if this.seen[row][col] == 2 { left -= 1; }
        }
    }
    "Grumpy goos to flag: " + left
}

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
    // Friendly goos hop up, happy to be awake, and are off
    for one in going {
        let c = one[0];
        let far = one[2];
        let s = 1.0 - far * 0.5;
        goo(#{ x: c.x + c.w * (0.5 - 0.47 * s), y: c.y + c.h * (0.5 - 0.47 * s) - c.h * 0.9 * sin(far * 3.0), size: c.w * 0.94 * s, color: fade("cover", 1.0 - far * far), mood: "joy" });
    }
}
