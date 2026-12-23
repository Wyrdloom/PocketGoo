// Loners: one in every row, column, and color, and none touching.
// `this` is the game's state. Each cell of `marks` is 0 (empty), 1 (crossed out), or 2 (a loner).

const EMPTY = 0;
const CROSS = 1;
const LONER = 2;

fn start(puzzle) {
    let marks = [];
    for row in 0..puzzle.size {
        let line = [];
        line.pad(puzzle.size, 0);
        marks.push(line);
    }
    #{ size: puzzle.size, areas: puzzle.areas, marks: marks, erasing: false }
}

fn on_tap(row, col) {
    this.marks[row][col] = (this.marks[row][col] + 1) % 3;
    true
}

// Dragging crosses cells out, or clears crosses when it starts on one. Loners stay where they are.
fn on_drag(row, col, first) {
    let mark = this.marks[row][col];
    let was = this.erasing;
    if first { this.erasing = mark == 1; }
    let wanted = if this.erasing { 0 } else { 1 };
    // (Only a true answer keeps the change to erasing, so say the first cell changed when it did)
    if mark == 2 || mark == wanted { return first && was != this.erasing; }
    this.marks[row][col] = wanted;
    true
}

fn loners() {
    let found = [];
    for row in 0..this.size {
        for col in 0..this.size {
            if this.marks[row][col] == 2 { found.push(#{ row: row, col: col, area: this.areas[row][col] }); }
        }
    }
    found
}

fn clash(a, b) {
    a.row == b.row || a.col == b.col || a.area == b.area || (abs(a.row - b.row) < 2 && abs(a.col - b.col) < 2)
}

// Whether the loner at a cell breaks a rule with another.
fn is_wrong(found, row, col) {
    let me = found.find(|l| l.row == row && l.col == col);
    if me == () { return false; }
    for other in found {
        if (other.row != row || other.col != col) && clash(me, other) { return true; }
    }
    false
}

fn finished() {
    let found = this.loners();
    if found.len() != this.size { return false; }
    for loner in found {
        if is_wrong(found, loner.row, loner.col) { return false; }
    }
    true
}

fn describe(row, col) {
    let mark = this.marks[row][col];
    let says = "Area " + (this.areas[row][col] + 1) + ", " + ["empty", "crossed out", "loner"][mark];
    if is_wrong(this.loners(), row, col) { says += ", too close to another or sharing its row, column, or area"; }
    says
}

fn draw(focus) {
    let colors = ["#ffb3a7", "#ffd97a", "#a8dba0", "#9fd3f0", "#c9b2ee", "#f5b0d6", "#d8c3a0", "#9fe0d3", "#c5ccd6", "#dfe58a"];
    let size = this.size;
    let cell = 1.0 / size;
    for row in 0..size {
        for col in 0..size {
            rect(col * cell, row * cell, cell, cell, 0.0, colors[this.areas[row][col]]);
        }
    }
    // Thin lines between cells and thick ones between areas, so areas never depend on color alone.
    for row in 0..size {
        for col in 0..size {
            if col > 0 {
                let line = if this.areas[row][col] == this.areas[row][col - 1] { 0.002 } else { 0.009 };
                plain_rect(col * cell - line / 2.0, row * cell - line / 2.0, line, cell + line, if line > 0.005 { "#3a2d3f" } else { "#3a2d3f66" });
            }
            if row > 0 {
                let line = if this.areas[row][col] == this.areas[row - 1][col] { 0.002 } else { 0.009 };
                plain_rect(col * cell - line / 2.0, row * cell - line / 2.0, cell + line, line, if line > 0.005 { "#3a2d3f" } else { "#3a2d3f66" });
            }
        }
    }
    let found = this.loners();
    for row in 0..size {
        for col in 0..size {
            let x = (col + 0.5) * cell;
            let y = (row + 0.5) * cell;
            let mark = this.marks[row][col];
            if mark == 1 {
                let dot = cell * 0.16;
                plain_oval(x - dot / 2.0, y - dot / 2.0, dot, dot, "#3a2d3faa");
            } else if mark == 2 {
                let wrong = is_wrong(found, row, col);
                let w = cell * 0.66;
                oval(x - w / 2.0, y - w * 0.42, w, w * 0.9, if wrong { "#e0353f" } else { "#4d8f3c" });
                for side in [-1.0, 1.0] {
                    let eye = w * 0.24;
                    plain_oval(x + side * w * 0.18 - eye / 2.0, y - w * 0.16, eye, eye, "#ffffff");
                    plain_oval(x + side * w * 0.18 - eye * 0.25, y - w * 0.1, eye * 0.5, eye * 0.5, "#201825");
                }
                // The mouth: a small smile, or open wide when something is wrong.
                let mouth = if wrong { 0.2 } else { 0.07 };
                plain_oval(x - w * 0.12, y + w * 0.16, w * 0.24, w * mouth, "#201825");
            }
        }
    }
    if focus != () {
        let x = focus.col * cell;
        let y = focus.row * cell;
        let line = 0.012;
        for edge in [[0.0, 0.0, cell, line], [0.0, cell - line, cell, line], [0.0, 0.0, line, cell], [cell - line, 0.0, line, cell]] {
            plain_rect(x + edge[0], y + edge[1], edge[2], edge[3], "#1546c0");
        }
    }
}
