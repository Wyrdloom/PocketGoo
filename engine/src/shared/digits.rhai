/* ---- Digits in rows, columns, and boxes, as the `sudoku` maker gives them ---- */
// `digits` is what's in each cell, 0 for nothing, and `notes` the digits penciled in. The game's settings are box_rows,
// box_cols, and show_mistakes, its buttons the digits, notes, clear, and hint, and it has a grid.

fn digits_start(puzzle) {
    #{
        size: puzzle.rows, givens: puzzle.givens, digits: puzzle.givens, solution: puzzle.solution,
        notes: table(puzzle.rows, puzzle.rows, []), row: 0, col: 0, noting: false, hints: 0,
    }
}

fn digits_tap(row, col) {
    this.row = row;
    this.col = col;
    "keep"
}

fn digits_button(id) {
    if id == "notes" { this.noting = !this.noting; return "keep"; }
    let row = this.row;
    let col = this.col;
    if this.givens[row][col] != 0 { return false; }
    if id == "clear" {
        if this.digits[row][col] == 0 && this.notes[row][col].is_empty() { return false; }
        this.digits[row][col] = 0;
        this.notes[row][col] = [];
        return true;
    }
    if id == "hint" {
        if this.digits[row][col] == this.solution[row][col] { return false; }
        this.hints += 1;
        this.digits_place(row, col, this.solution[row][col]);
        return true;
    }
    let digit = parse_int(id);
    if this.noting {
        if this.digits[row][col] != 0 { return false; }
        sound("note");
        let at = this.notes[row][col].index_of(digit);
        if at < 0 { this.notes[row][col].push(digit); } else { this.notes[row][col].remove(at); }
        return true;
    }
    if this.digits[row][col] == digit { this.digits[row][col] = 0; } else { this.digits_place(row, col, digit); }
    true
}

// A digit put down, which can't be anywhere it sees any more
fn digits_place(row, col, digit) {
    if setting("show_mistakes") && digit != 0 && digit != this.solution[row][col] { shake(0.3); }
    sound("place");
    this.digits[row][col] = digit;
    this.notes[row][col] = [];
    for r in 0..this.size {
        for c in 0..this.size {
            if digits_see(row, col, r, c) {
                let at = this.notes[r][c].index_of(digit);
                if at >= 0 { this.notes[r][c].remove(at); }
            }
        }
    }
}

fn digits_see(row, col, r, c) {
    let high = setting("box_rows");
    let wide = setting("box_cols");
    row == r || col == c || (row / high == r / high && col / wide == c / wide)
}

fn digit_is_wrong(row, col) {
    let digit = this.digits[row][col];
    if digit == 0 { return false; }
    let high = setting("box_rows");
    let wide = setting("box_cols");
    for i in 0..this.size {
        if i != col && this.digits[row][i] == digit { return true; }
        if i != row && this.digits[i][col] == digit { return true; }
        let r = row / high * high + i / wide;
        let c = col / wide * wide + i % wide;
        if (r != row || c != col) && this.digits[r][c] == digit { return true; }
    }
    false
}

// The same for every cell at once, which is much quicker than asking for each
fn digits_wrong() {
    let n = this.size;
    let high = setting("box_rows");
    let wide = setting("box_cols");
    let rows = table(n, n + 1, 0);
    let cols = table(n, n + 1, 0);
    let boxes = table(n, n + 1, 0);
    let all = this.digits;
    for r in 0..n { let row = all[r]; for c in 0..n { let d = row[c]; if d != 0 { rows[r][d] += 1; cols[c][d] += 1; boxes[r / high * high + c / wide][d] += 1; } } }
    let wrong = table(n, n, false);
    for r in 0..n { let row = all[r]; for c in 0..n { let d = row[c]; if d != 0 && (rows[r][d] > 1 || cols[c][d] > 1 || boxes[r / high * high + c / wide][d] > 1) { wrong[r][c] = true; } } }
    wrong
}

// Side by side on a phone held sideways: the board, then the digits in two rows, and the tools
fn digits_sideways() {
    let half = if this.size > 6 { 0.559 } else { 0.503 };
    [[0.0, 0.0, 1.0, 1.0], [0.015, 1.015, half - 0.015, 0.16], [half, 1.015, 0.985 - half, 0.16], [0.015, 1.18, 0.97, 0.12]]
}

fn digits_status() {
    if this.hints == 0 { "" } else if this.hints == 1 { "1 hint used" } else { counted(this.hints, "hint") + " used" }
}

fn digits_describe(row, col) {
    let digit = this.digits[row][col];
    if digit == 0 {
        let notes = this.notes[row][col];
        return if notes.is_empty() { "Empty" } else { "Notes " + notes };
    }
    digit + (if this.givens[row][col] != 0 { ", given" } else { "" }) + (if this.digit_is_wrong(row, col) { ", repeated in its row, column, or box" } else { "" })
}

fn digits_draw() {
    let high = setting("box_rows");
    let chosen = this.digits[this.row][this.col];
    let across = setting("box_cols");
    let won = this.digits == this.solution;
    let wrong = if setting("show_mistakes") { this.digits_wrong() } else { table(this.size, this.size, false) };
    for row in 0..this.size {
        for col in 0..this.size {
            let c = cell(row, col);
            let digit = this.digits[row][col];
            let fill = if row == this.row && col == this.col { "chosen" }
                else if digit != 0 && digit == chosen { "same" }
                else if row == this.row || col == this.col || (row / high == this.row / high && col / across == this.col / across) { "near" }
                else { "cell" };
            plain_rect(c.x, c.y, c.w, c.h, fill);
            if won {
                // Every digit wakes up as a goo, one after another
                let box = row / high * high + col / across;
                let g = grow("won" + row + "-" + col);
                goo(#{ x: c.x + c.w * (0.5 - 0.5 * g), y: c.y + c.h * (1.0 - g) - c.h * 0.06 * max(wave(4.0, 0.0 - (row + col) * 0.5), 0.0), w: c.w * g, h: c.h * 0.98 * g, color: ["goo1", "goo2", "goo3", "goo4", "goo5"][box * 2 % 5], mood: "joy", face: 0.58 });
                text(digit, c.x + c.w / 2, c.y + c.h * 0.68, c.h * 0.46, "ink");
                continue;
            }
            // A goo sits on the square you're at, and wears its digit
            let here = row == this.row && col == this.col;
            if here && (digit != 0 || this.notes[row][col].len() == 0) {
                goo(#{ name: "here", x: c.x, y: c.y, w: c.w, h: c.h * 0.98, color: "here", mood: if wrong[row][col] { "worried" } else { "happy" }, face: 0.58, clear: 0.2 });
            }
            if digit != 0 {
                let color = if wrong[row][col] { "wrong" } else if this.givens[row][col] != 0 { "ink" } else { "own" };
                text(digit, c.x + c.w / 2, c.y + c.h * (if here { 0.68 } else { 0.53 }), c.h * (if here { 0.5 } else { 0.66 }) * grow("" + row + "-" + col + "-" + digit), color);
            } else {
                for note in this.notes[row][col] {
                    let i = note - 1;
                    text(note, c.x + c.w * (i % across + 0.5) / across, c.y + c.h * (i / across + 0.55) / high, c.h * 0.27, "note");
                }
            }
        }
    }
    // (Again, over the cells' colors)
    grid_lines();
}

// What a demo does next, for the game's next_press(): the closest square that only one digit fits in, or that's the only place
// for its digit in a row, a column, or a box
fn digits_demo() {
    let at = this.digits_sure();
    if this.row == at[0] && this.col == at[1] { return #{ act: ["spot", "" + this.solution[at[0]][at[1]]], aim: 0.45, rest: 0.25 }; }
    #{ act: ["cell"] + at, aim: 0.3, rest: 0.15 }
}
fn digits_sure() {
    // (The one that's chosen stays, until it's filled)
    if this.sure != () && this.digits[this.sure[0]][this.sure[1]] == 0 { return this.sure; }
    let n = this.size; let high = setting("box_rows"); let wide = setting("box_cols");
    let used = []; used.pad(n * 3, 0);
    for r in 0..n { for c in 0..n { let bit = 1 << this.digits[r][c]; for i in [r, n + c, n * 2 + r / high * high + c / wide] { used[i] = used[i] | bit; } } }
    let empty = []; let once = []; once.pad(n * 3, 0); let more = once;
    for r in 0..n { for c in 0..n {
        if this.digits[r][c] != 0 { continue; }
        let sets = [r, n + c, n * 2 + r / high * high + c / wide]; let gone = used[sets[0]] | used[sets[1]] | used[sets[2]];
        for i in sets { more[i] = more[i] | (once[i] & (gone ^ -1)); once[i] = once[i] | (gone ^ -1); }
        empty.push([r, c, gone, sets]);
    } }
    let best = (); let near = 999;
    for e in empty {
        let bit = 1 << this.solution[e[0]][e[1]]; let all = (1 << (n + 1)) - 2;
        let sure = (e[2] & all) == all - bit; for i in e[3] { if (more[i] & bit) == 0 { sure = true; } }
        let far = abs(e[0] - this.row) + abs(e[1] - this.col) + if sure { 0 } else { 100 };
        if far < near { near = far; best = [e[0], e[1]]; }
    }
    this.sure = best;
    best
}
