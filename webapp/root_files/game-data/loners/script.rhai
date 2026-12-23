// Loners: one in every row, column, and color, and none touching.
// Each cell of `marks` is 0 (empty), 1 (crossed out), or 2 (a loner).

fn start(puzzle) {
    #{ size: puzzle.rows, areas: puzzle.areas, marks: table(puzzle.rows, puzzle.rows, 0), erasing: false }
}

fn on_tap(row, col) {
    this.marks[row][col] = (this.marks[row][col] + 1) % 3;
    if this.marks[row][col] == 2 { sound("place"); } else { sound("cross"); }
    true
}

// Dragging crosses cells out, or clears crosses when it starts on one. Loners stay where they are.
fn on_drag(row, col, first) {
    let mark = this.marks[row][col];
    if first { this.erasing = mark == 1; }
    let wanted = if this.erasing { 0 } else { 1 };
    // ("keep" remembers what the drag is doing, though this cell didn't change)
    if mark == 2 || mark == wanted { return "keep"; }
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

fn draw() {
    let size = this.size;
    for row in 0..size {
        for col in 0..size {
            let c = cell(row, col);
            let color = "area" + (this.areas[row][col] + 1);
            plain_rect(c.x, c.y, c.w, c.h, color);
            rect(c.x + c.w * 0.03, c.y + c.h * 0.03, c.w * 0.94, c.h * 0.94, c.w * 0.16, color);
        }
    }
    // Each area grows its own thing, stirring in the wind
    let grows = ["heart", "sun", "leaf", "drop", "moon", "flower", "shield", "gem", "cloud"];
    for row in 0..size {
        for col in 0..size {
            if this.marks[row][col] == 2 { continue; }
            let c = cell(row, col);
            let area = this.areas[row][col];
            let s = c.w * (0.5 + 0.03 * wave(1.1, row * 0.8 + col * 0.5));
            sign(grows[area % 9], c.x + (c.w - s) / 2, c.y + (c.h - s) / 2, s, s, "motif", wave(0.9, col * 0.7 + row * 0.4) * 7.0);
        }
    }
    // Thick lines between areas, so areas never depend on color alone.
    for row in 0..size {
        for col in 0..size {
            let c = cell(row, col);
            if col > 0 {
                let same = this.areas[row][col] == this.areas[row][col - 1];
                if !same { rect(c.x - 0.0055, c.y - 0.0055, 0.011, c.h + 0.011, 0.0055, "ink"); }
            }
            if row > 0 {
                let same = this.areas[row][col] == this.areas[row - 1][col];
                if !same { rect(c.x - 0.0055, c.y - 0.0055, c.w + 0.011, 0.011, 0.0055, "ink"); }
            }
        }
    }
    let found = this.loners();
    for row in 0..size {
        for col in 0..size {
            let c = cell(row, col);
            let mark = this.marks[row][col];
            if mark == 1 {
                let g = 0.16 * grow("x" + (row * 20 + col));
                plain_oval(c.x + c.w * (1.0 - g) / 2, c.y + c.h * (1.0 - g) / 2, c.w * g, c.h * g, "cross");
            } else if mark == 2 {
                let wrong = is_wrong(found, row, col);
                let g = 0.74 * grow("l" + (row * 20 + col));
                goo(#{ name: "l" + row + "-" + col, x: c.x + c.w * (1.0 - g) / 2, y: c.y + c.h * (1.0 - g) / 2, size: c.w * g, color: if wrong { "wrong" } else { "loner" }, mood: if wrong { "angry" } else { "" } });
            }
        }
    }
}
