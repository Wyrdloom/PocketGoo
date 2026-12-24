// Picture Grid: the counts beside each row and column say how long each run of filled cells is.
// Each cell of `cells` is 0 (empty), 1 (filled), or 2 (crossed out).

fn start(puzzle) {
    #{ rows: puzzle.rows, cols: puzzle.cols, name: puzzle.name, tint: puzzle.color, row_counts: puzzle.row_counts, col_counts: puzzle.col_counts, cells: table(puzzle.rows, puzzle.cols, 0), crossing: false, paint: 0 }
}

fn set_cell(row, col, value) {
    this.cells[row][col] = value;
    sound(if value == 1 { "fill" } else { "cross" });
}

fn on_tap(row, col) {
    let want = if this.crossing { 2 } else { 1 };
    this.set_cell(row, col, if this.cells[row][col] == 0 { want } else { 0 });
    true
}

fn on_long(row, col) {
    this.set_cell(row, col, if this.cells[row][col] == 2 { 0 } else { 2 });
    true
}

fn on_drag(row, col, first) {
    let now = this.cells[row][col];
    if first {
        let want = if this.crossing { 2 } else { 1 };
        this.paint = if now == want { 0 } else { want };
    } else if this.paint != 0 && now != 0 {
        // (A drag that fills or crosses leaves what's there alone)
        return "keep";
    }
    if now == this.paint { return "keep"; }
    this.set_cell(row, col, this.paint);
    true
}

fn on_button(id) { this.crossing = id == "cross"; "keep" }

fn lit(id) { (id == "cross") == this.crossing }

fn runs(line) {
    let found = [];
    let run = 0;
    for value in line {
        if value == 1 { run += 1; } else if run > 0 { found.push(run); run = 0; }
    }
    if run > 0 { found.push(run); }
    found
}

fn column(col) {
    let line = [];
    for row in this.cells { line.push(row[col]); }
    line
}

fn finished() {
    for row in 0..this.rows { if runs(this.cells[row]) != this.row_counts[row] { return false; } }
    for col in 0..this.cols { if runs(this.column(col)) != this.col_counts[col] { return false; } }
    #{ won: true, text: "Solved! It's a " + this.name.to_lower() + "." }
}

fn say(counts) {
    if counts.len() == 0 { return "none"; }
    let says = "";
    for count in counts { says += (if says == "" { "" } else { ", " }) + count; }
    says
}

fn describe(row, col) {
    ["Empty", "Filled", "Crossed out"][this.cells[row][col]] + ". Row counts: " + say(this.row_counts[row]) + ". Column counts: " + say(this.col_counts[col])
}

fn draw() {
    let size = min(cell(0, 0).h * 0.6, 0.055);
    let happy = this.finished() == true;
    for row in 0..this.rows {
        let c = cell(row, 0);
        let counts = this.row_counts[row];
        let done = runs(this.cells[row]) == counts;
        rect(0.012, c.y + c.h * 0.06, c.x - 0.03, c.h * 0.88, c.h * 0.2, if done { "done" } else { "clue" });
        for i in 0..counts.len() {
            text(counts[counts.len() - 1 - i], c.x - 0.045 - i * 0.05, c.y + c.h * 0.52, size, "ink");
        }
        if counts.len() == 0 { text(0, c.x - 0.045, c.y + c.h * 0.52, size, "ink"); }
    }
    for col in 0..this.cols {
        let c = cell(0, col);
        let counts = this.col_counts[col];
        let done = runs(this.column(col)) == counts;
        rect(c.x + c.w * 0.06, 0.012, c.w * 0.88, c.y - 0.03, c.w * 0.2, if done { "done" } else { "clue" });
        for i in 0..counts.len() {
            text(counts[counts.len() - 1 - i], c.x + c.w / 2, c.y - 0.047 - i * 0.052, size, "ink");
        }
        if counts.len() == 0 { text(0, c.x + c.w / 2, c.y - 0.047, size, "ink"); }
    }
    for row in 0..this.rows {
        for col in 0..this.cols {
            let c = cell(row, col);
            let value = this.cells[row][col];
            if value == 1 { let g = min(grow("c" + (row * 40 + col)), 1.0); goo(#{ x: c.x + c.w * (0.5 - 0.53 * g), y: c.y + c.h * (1.0 - 1.02 * g), w: c.w * 1.06 * g, h: c.h * 1.02 * g, color: mix(this.tint, "#ffffff", 0.22), mood: if happy { "joy" } else { "asleep" } }); }
            if value == 2 {
                let g = min(grow("x" + (row * 40 + col)), 1.0); plain_sign("cross", c.x + c.w * (0.5 - 0.24 * g), c.y + c.h * (0.5 - 0.24 * g), c.w * 0.48 * g, c.h * 0.48 * g, "cross");
            }
        }
    }
    grid_lines();
}
