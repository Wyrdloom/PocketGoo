// Picture Grid: the counts beside each row and column say how long each run of filled cells is.
// `secret` and `sums` are the rows and the columns whose clue says nothing, or only how many cells are filled.
// Each cell of `cells` is 0 (empty), 1 (filled), or 2 (crossed out). `tip` is the line a hint points at, and what it found.

fn start(puzzle) {
    #{ rows: puzzle.rows, cols: puzzle.cols, name: puzzle.name, tint: puzzle.color, row_counts: puzzle.row_counts, col_counts: puzzle.col_counts, cells: table(puzzle.rows, puzzle.cols, 0), secret: puzzle.secret, sums: puzzle.sums, crossing: false, paint: 0, drag: (), answer: puzzle.solution, tip: (), hints: 0 }
}

fn set_cell(row, col, value) {
    let was = [this.line_done(true, row), this.line_done(false, col)];
    this.cells[row][col] = value;
    this.tip = ();
    // (A line that's just come out right sparkles)
    let done = 0;
    if value == 1 && !was[0] && this.line_done(true, row) { done += 1; for c in 0..this.cols { if c % 2 == 0 { let a = cell(row, c); burst(a.x + a.w / 2, a.y + a.h / 2, "done", 5); } } }
    if value == 1 && !was[1] && this.line_done(false, col) { done += 1; for r in 0..this.rows { if r % 2 == 0 { let a = cell(r, col); burst(a.x + a.w / 2, a.y + a.h / 2, "done", 5); } } }
    sound(if done > 0 { "line" + done } else if value == 1 { "fill" } else { "cross" });
}

fn line_of(is_row, i) { if is_row { this.cells[i] } else { this.column(i) } }
fn counts_of(is_row, i) { if is_row { this.row_counts[i] } else { this.col_counts[i] } }
// What a line's clue tells: 0 for its runs, 1 for how many are filled, 2 for nothing
fn tells(is_row, i) { let way = if is_row { 0 } else { 1 }; if this.secret == () { 0 } else if this.secret[way].contains(i) { 2 } else if this.sums[way].contains(i) { 1 } else { 0 } }
fn filled(line) { let n = 0; for v in line { if v == 1 { n += 1; } } n }
fn sum(counts) { let n = 0; for v in counts { n += v; } n }
// Whether a line does what its clue says. (One that says nothing doesn't tell that either.)
fn line_done(is_row, i) {
    switch this.tells(is_row, i) {
        0 => runs(this.line_of(is_row, i)) == this.counts_of(is_row, i),
        1 => filled(this.line_of(is_row, i)) == sum(this.counts_of(is_row, i)),
        _ => false,
    }
}

// Every way the runs fit in what's left of a line, from cell `at` on, joined up in `all`: 1 for cells that can be filled, and
// 2 for cells that can be empty
fn fit(line, counts, k, at, now, all) {
    let n = line.len();
    if k == counts.len() {
        for i in at..n { if line[i] == 1 { return all; } }
        for i in 0..n { all[i] = all[i] | if i < at && now[i] == 1 { 1 } else { 2 }; }
        return all;
    }
    let rest = 0; for j in k..counts.len() { rest += counts[j] + 1; }
    for i in at..n - rest + 2 {
        if i > at && line[i - 1] == 1 { break; }
        let ok = i + counts[k] == n || line[i + counts[k]] != 1;
        for j in i..i + counts[k] { if line[j] == 2 { ok = false; break; } }
        if !ok { continue; }
        let next = now;
        for j in i..i + counts[k] { next[j] = 1; }
        all = fit(line, counts, k + 1, min(i + counts[k] + 1, n), next, all);
    }
    all
}

// Cells of a line that can only be one thing, given what's there
fn sure(is_row, i) { this.sure_of(is_row, i, 1) }
// The same for what they are: 1 for filled, 2 for empty
fn sure_of(is_row, i, what) {
    let line = this.line_of(is_row, i); let none = []; none.pad(line.len(), 0);
    let tells = this.tells(is_row, i);
    if tells > 0 {
        // (With all of them found the rest are empty, and with only as many left as are missing, they're all filled)
        let left = sum(this.counts_of(is_row, i)) - filled(line); let open = 0; for v in line { if v == 0 { open += 1; } }
        let all = if tells == 2 { 0 } else if left == 0 { 2 } else if left == open { 1 } else { 0 };
        let cells = [];
        if all == what { for k in 0..line.len() { if line[k] == 0 { cells.push(if is_row { [i, k] } else { [k, i] }); } } }
        return cells;
    }
    let all = fit(line, this.counts_of(is_row, i), 0, 0, none, none);
    let cells = [];
    for k in 0..line.len() { if line[k] == 0 && all[k] == what { cells.push(if is_row { [i, k] } else { [k, i] }); } }
    cells
}

// A hint points at a line: one with a mistake in it, or the one that gives away the most cells. Pressed again, it rings them
fn hint() {
    // (A puzzle begun before there were hints has to look its answer up)
    if this.answer == () { this.answer = puzzle().solution; }
    if this.tip != () { if this.tip.more { return false; } this.tip.more = true; sound("idea"); return "keep"; }
    this.hints = (this.hints ?? 0) + 1;
    sound("idea");
    for row in 0..this.rows {
        let bad = [];
        for col in 0..this.cols { let v = this.cells[row][col]; if (v == 1 && !this.answer[row][col]) || (v == 2 && this.answer[row][col]) { bad.push([row, col]); } }
        if bad.len() > 0 { this.tip = #{ is_row: true, i: row, cells: bad, bad: true, more: false }; return "keep"; }
    }
    let best = (); let most = 0;
    for is_row in [true, false] { for i in 0..if is_row { this.rows } else { this.cols } {
        if this.line_done(is_row, i) { continue; }
        let cells = this.sure(is_row, i);
        if cells.len() > most { most = cells.len(); best = #{ is_row: is_row, i: i, cells: cells, bad: false, more: false }; }
    } }
    // (When no line gives a cell away as it is, it's one that has to be there)
    if best == () { for row in 0..this.rows { for col in 0..this.cols { if best == () && this.answer[row][col] && this.cells[row][col] == 0 { best = #{ is_row: true, i: row, cells: [[row, col]], bad: false, more: false }; } } } }
    this.tip = best;
    "keep"
}

// What a demo does: the line that gives away the most, as a hint finds it, and then its cells, a run at a time. What has to be
// empty is crossed out on the way
fn next_press() {
    if this.tip == () {
        for is_row in [true, false] { for i in 0..if is_row { this.rows } else { this.cols } { for at in this.sure_of(is_row, i, 2) { this.cells[at[0]][at[1]] = 2; } } }
        this.hint(); this.hints = 0;
        return ["wait", 1.0];
    }
    if !this.tip.more { this.hint(); return ["wait", 0.5]; }
    let now = this.cells; let cells = this.tip.cells.filter(|at| now[at[0]][at[1]] == 0); let n = 1;
    while n < cells.len() && abs(cells[n][0] - cells[n - 1][0]) + abs(cells[n][1] - cells[n - 1][1]) == 1 { n += 1; }
    if n > 1 { ["drag"] + cells[0] + cells[n - 1] } else { ["cell"] + cells[0] }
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

// A drag stays in the row or column it sets off along, however a finger wanders
fn on_drag(row, col, first) {
    if first { this.drag = #{ from: [row, col], at: [row, col], way: 0 }; } else if this.drag != () {
        let from = this.drag.from;
        if this.drag.way == 0 && from != [row, col] { this.drag.way = if abs(col - from[1]) >= abs(row - from[0]) { 1 } else { 2 }; }
        if this.drag.way == 1 { row = from[0]; } else if this.drag.way == 2 { col = from[1]; }
        this.drag.at = [row, col];
    }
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

fn on_drag_end() { this.drag = (); "keep" }

fn on_button(id) { if id == "hint" { return this.hint(); } this.crossing = id == "cross"; "keep" }

fn lit(id) { id != "hint" && (id == "cross") == this.crossing }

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
    #{ won: true, text: "Solved! It's " + (if ["a", "e", "i", "o", "u"].contains(this.name.sub_string(0, 1).to_lower()) { "an " } else { "a " }) + this.name.to_lower() + "." + with_hints(this.hints) }
}

fn told(is_row, i) { switch this.tells(is_row, i) { 0 => say(this.counts_of(is_row, i)), 1 => "" + sum(this.counts_of(is_row, i)) + " filled in all", _ => "a secret" } }
fn say(counts) {
    if counts.len() == 0 { return "none"; }
    let says = "";
    for count in counts { says += (if says == "" { "" } else { ", " }) + count; }
    says
}

fn status() {
    if this.tip == () { return if this.secret != () && (this.secret[0].len() + this.secret[1].len()) > 0 && filled(this.cells.reduce(|a, b| a + b, [])) == 0 { "A ? tells nothing. The lines that cross it do" } else { "" }; }
    let line = (if this.tip.is_row { "Row " } else { "Column " }) + (this.tip.i + 1);
    if this.tip.bad { if this.tip.more { "The ringed cells aren't right" } else { line + " has a mistake in it" } } else if this.tip.more { "The ringed cells have to be filled" } else { line + " has " + (if this.tip.cells.len() == 1 { "a cell" } else { "" + this.tip.cells.len() + " cells" }) + " you can be sure of" }
}

fn describe(row, col) {
    ["Empty", "Filled", "Crossed out"][this.cells[row][col]] + ". Row counts: " + this.told(true, row) + ". Column counts: " + this.told(false, col)
}

// A clue that tells less: a question mark, or how many are filled, on a goo's bead
fn riddle(x, y, size, tells, sum) {
    let r = size * 0.78;
    oval(x - r, y - r, r * 2.0, r * 2.0, if tells == 2 { "secret" } else { "sum" });
    text(if tells == 2 { "?" } else { "" + sum }, x, y + size * 0.04, size * 0.96, "#ffffff");
}

fn draw() {
    let size = min(cell(0, 0).h * 0.6, 0.055);
    let happy = this.finished() != false;
    for row in 0..this.rows {
        let c = cell(row, 0);
        let counts = this.row_counts[row];
        let tells = this.tells(true, row);
        let done = if tells == 2 { happy } else { this.line_done(true, row) };
        rect(0.012, c.y + c.h * 0.06, c.x - 0.03, c.h * 0.88, c.h * 0.2, if done { "done" } else { "clue" });
        if tells > 0 && !happy { this.riddle(c.x - 0.052, c.y + c.h * 0.5, size, tells, sum(counts)); continue; }
        for i in 0..counts.len() {
            text(counts[counts.len() - 1 - i], c.x - 0.045 - i * 0.05, c.y + c.h * 0.52, size, "ink");
        }
        if counts.len() == 0 { text(0, c.x - 0.045, c.y + c.h * 0.52, size, "ink"); }
    }
    for col in 0..this.cols {
        let c = cell(0, col);
        let counts = this.col_counts[col];
        let tells = this.tells(false, col);
        let done = if tells == 2 { happy } else { this.line_done(false, col) };
        rect(c.x + c.w * 0.06, 0.012, c.w * 0.88, c.y - 0.03, c.w * 0.2, if done { "done" } else { "clue" });
        if tells > 0 && !happy { this.riddle(c.x + c.w / 2, c.y - 0.052, size, tells, sum(counts)); continue; }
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
    // How long a drag is by now, beside its start, where a finger isn't
    if this.drag != () && this.drag.way > 0 && !happy {
        let a = this.drag.from; let b = this.drag.at; let c = cell(a[0], a[1]);
        let n = abs(a[0] - b[0]) + abs(a[1] - b[1]) + 1;
        let x = c.x + c.w / 2; let y = c.y + c.h / 2;
        if this.drag.way == 1 { y += if a[0] == 0 { c.h * 1.1 } else { -c.h * 1.1 }; } else { x += if a[1] == 0 { c.w * 1.1 } else { -c.w * 1.1 }; }
        oval(x - 0.045, y - 0.045, 0.09, 0.09, "tool"); text(n, x, y + 0.002, 0.052, "#ffffff");
    }
    if this.tip != () {
        let c = if this.tip.is_row { cell(this.tip.i, 0) } else { cell(0, this.tip.i) }; let by = 0.004 + 0.003 * wave(1.6, 0);
        if this.tip.is_row { frame(0.012 - by, c.y - by, c.x - 0.022 + by * 2.0, c.h + by * 2.0, c.h * 0.24, 0.012, "hint"); } else { frame(c.x - by, 0.012 - by, c.w + by * 2.0, c.y - 0.022 + by * 2.0, c.w * 0.24, 0.012, "hint"); }
        if this.tip.more { ring_cells(this.tip.cells, "hint"); }
    }
}
