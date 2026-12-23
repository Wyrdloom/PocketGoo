// Sudoku on a board of any size: every row, column, and box has each digit once.
// `digits` is what's in each cell, 0 for nothing, and `notes` the digits penciled in.

fn start(puzzle) {
    #{
        size: puzzle.rows, givens: puzzle.givens, digits: puzzle.givens, solution: puzzle.solution,
        notes: table(puzzle.rows, puzzle.rows, []), row: 0, col: 0, noting: false, hints: 0,
    }
}

fn on_tap(row, col) {
    this.row = row;
    this.col = col;
    "keep"
}

fn on_button(id) {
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
        this.place(row, col, this.solution[row][col]);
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
    if this.digits[row][col] == digit { this.digits[row][col] = 0; } else { this.place(row, col, digit); }
    true
}

// The keyboard's place is the chosen cell.
fn on_key(key) {
    let to = [this.row, this.col];
    if key == "ArrowUp" { to[0] -= 1; }
    else if key == "ArrowDown" { to[0] += 1; }
    else if key == "ArrowLeft" { to[1] -= 1; }
    else if key == "ArrowRight" { to[1] += 1; }
    else { return false; }
    this.row = limit(to[0], 0, this.size - 1);
    this.col = limit(to[1], 0, this.size - 1);
    // (Not claimed, so the engine moves its own place along too)
    false
}

fn place(row, col, digit) {
    if setting("show_mistakes") && digit != 0 && digit != this.solution[row][col] { shake(0.3); }
    sound("place");
    this.digits[row][col] = digit;
    this.notes[row][col] = [];
    // A digit placed can't be anywhere it can see.
    for r in 0..this.size {
        for c in 0..this.size {
            if sees(row, col, r, c) {
                let at = this.notes[r][c].index_of(digit);
                if at >= 0 { this.notes[r][c].remove(at); }
            }
        }
    }
}

fn sees(row, col, r, c) {
    let high = setting("box_rows");
    let wide = setting("box_cols");
    row == r || col == c || (row / high == r / high && col / wide == c / wide)
}

fn is_wrong(row, col) {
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

fn finished() {
    this.digits == this.solution
}

fn lit(id) {
    id == "notes" && this.noting
}

fn status() {
    if this.hints == 0 { "" } else if this.hints == 1 { "1 hint used" } else { this.hints + " hints used" }
}

fn describe(row, col) {
    let digit = this.digits[row][col];
    if digit == 0 {
        let notes = this.notes[row][col];
        return if notes.is_empty() { "Empty" } else { "Notes " + notes };
    }
    digit + (if this.givens[row][col] != 0 { ", given" } else { "" }) + (if this.is_wrong(row, col) { ", repeated in its row, column, or box" } else { "" })
}

fn draw() {
    let chosen = this.digits[this.row][this.col];
    let across = setting("box_cols");
    for row in 0..this.size {
        for col in 0..this.size {
            let c = cell(row, col);
            let digit = this.digits[row][col];
            let fill = if row == this.row && col == this.col { "chosen" }
                else if digit != 0 && digit == chosen { "same" }
                else if sees(this.row, this.col, row, col) { "near" }
                else { "cell" };
            plain_rect(c.x, c.y, c.w, c.h, fill);
            if digit != 0 {
                let color = if setting("show_mistakes") && this.is_wrong(row, col) { "wrong" } else if this.givens[row][col] != 0 { "ink" } else { "own" };
                text(digit, c.x + c.w / 2, c.y + c.h * 0.53, c.h * 0.66 * grow("" + row + "-" + col + "-" + digit), color);
            } else {
                for note in this.notes[row][col] {
                    let i = note - 1;
                    text(note, c.x + c.w * (i % across + 0.5) / across, c.y + c.h * (i / across + 0.55) / (this.size / across), c.h * 0.27, "note");
                }
            }
        }
    }
    // (Again, over the cells' colors)
    grid_lines();
}
