// Goo Mines: uncover every cell without goo. A number says how many cells around it hide some.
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
    if this.stepped != () { let c = cell(this.stepped[0], this.stepped[1]); burst(c.x + c.w / 2, c.y + c.h / 2, "goo", 40); shake(1.0); }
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
    if this.stepped != () { return "Splat! That cell had goo in it."; }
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
    "Goo left to flag: " + left
}

fn describe(row, col) {
    switch this.seen[row][col] {
        0 => "Covered",
        2 => "Flagged",
        _ => if this.goo[row][col] { "Goo" } else if this.near[row][col] == 0 { "Clear" } else { "" + this.near[row][col] + " near" }
    }
}

fn draw() {
    let inks = ["ink", "near1", "near2", "near3", "near4", "near5", "near6", "near7", "near8"];
    for row in 0..this.rows {
        for col in 0..this.cols {
            let c = cell(row, col);
            let seen = this.seen[row][col];
            if seen == 1 {
                plain_rect(c.x, c.y, c.w, c.h, if this.goo[row][col] { "hit" } else { "open" });
                let near = this.near[row][col];
                if near > 0 && !this.goo[row][col] { text(near, c.x + c.w / 2, c.y + c.h * 0.52, c.h * 0.66 * grow("n" + (row * 40 + col)), inks[near]); }
            } else {
                rect(c.x + c.w * 0.03, c.y + c.h * 0.03, c.w * 0.94, c.h * 0.94, c.w * 0.16, mix("cover", "#ffffff", max(0.0, wave(0.9, 0.0 - (row + col) * 0.3) - 0.72) * 1.5));
                if seen == 2 { let g = grow("f" + (row * 40 + col)); picture("flag", c.x + c.w * 0.18, c.y + c.h * (0.84 - 0.7 * g), c.w * 0.68, c.h * 0.7 * g, "near3", wave(1.5, row + col * 0.7) * 4.0); }
            }
            if this.stepped != () && this.goo[row][col] && seen != 2 { goo(#{ name: "g" + row + "-" + col, x: c.x + c.w * 0.08, y: c.y + c.h * 0.08, size: c.w * 0.84 * grow("g" + row + "-" + col), color: "goo", mood: if this.stepped == [row, col] { "surprised" } else { "joy" } }); }
            if this.stepped != () && !this.goo[row][col] && seen == 2 { line(c.x + c.w * 0.15, c.y + c.h * 0.15, c.x + c.w * 0.85, c.y + c.h * 0.85, c.w * 0.1, "near3"); }
        }
    }
    grid_lines();
}
