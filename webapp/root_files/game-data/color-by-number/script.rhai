// Color by Number: fill in every cell with its number's color. `drawing` is which picture, and `filled` the cells done.
// The numbers come from the picture's own list of colors.

fn start(puzzle) {
    let drawing = content("drawings")[level().picture];
    let numbers = [];
    let letters = drawing.colors.keys();
    for row in drawing.rows { let line = []; for ch in row.to_chars() { line.push(letters.index_of("" + ch)); } numbers.push(line); }
    #{ rows: drawing.rows.len(), numbers: numbers, letters: letters, filled: table(16, 16, false), color: 0, left: 256, says: "" }
}

fn paint(n) { content("drawings")[level().picture].colors[this.letters[n]] }

fn color_name(n) { content("color_names")[this.letters[n]] }

fn swatch(n) { swatch_at(n, this.letters.len()) }

fn swatch_at(n, count) {
    let across = max((count + 1) / 2, 4);
    let w = 0.98 / across;
    #{ x: 0.01 + (n % across) * w, y: 1.01 + (n / across) * 0.14, w: w, h: 0.135 }
}

fn waiting(n) { let count = 0; for r in 0..16 { for c in 0..16 { if this.numbers[r][c] == n && !this.filled[r][c] { count += 1; } } } count }

fn spots() {
    let list = [];
    for n in 0..this.letters.len() { let b = this.swatch(n); list.push(#{ id: "" + n, x: b.x, y: b.y, w: b.w, h: b.h, label: "Color " + (n + 1) + ", " + this.color_name(n).to_lower() + ", " + this.waiting(n) + " left" + (if this.color == n { ", chosen" } else { "" }) }); }
    list
}

fn on_spot(id) { this.color = parse_int(id); "keep" }

fn on_key(key) {
    if !["1", "2", "3", "4", "5", "6", "7", "8", "9"].contains(key) || parse_int(key) > this.letters.len() { return false; }
    this.color = parse_int(key) - 1;
    "keep"
}

fn fill(row, col) {
    if this.filled[row][col] || this.numbers[row][col] != this.color { return false; }
    this.filled[row][col] = true;
    this.left -= 1;
    sound("fill");
    // On to the next color when this one is done.
    if this.waiting(this.color) == 0 {
        let b = swatch_at(this.color, this.letters.len());
        burst(b.x + b.w / 2, b.y + b.h / 2, this.paint(this.color), 18);
        sound("done");
        for turn in 1..this.letters.len() {
            let n = (this.color + turn) % this.letters.len();
            if this.waiting(n) > 0 { this.color = n; break; }
        }
    }
    true
}

fn on_tap(row, col) {
    if !this.filled[row][col] && this.numbers[row][col] != this.color {
        // Pressing another number picks up its color.
        this.color = this.numbers[row][col];
        return "keep";
    }
    this.fill(row, col)
}

fn on_drag(row, col, first) { this.fill(row, col) }

fn finished() { this.left == 0 }

fn status() { "Color " + (this.color + 1) + ", " + this.color_name(this.color).to_lower() + ". Cells left: " + this.left }

fn describe(row, col) { "Number " + (this.numbers[row][col] + 1) + (if this.filled[row][col] { ", filled" } else { "" }) }

fn draw() {
    for r in 0..16 {
        for c in 0..16 {
            let b = cell(r, c);
            let n = this.numbers[r][c];
            if this.filled[r][c] { let g = min(grow("f" + (r * 16 + c)), 1.0); plain_rect(b.x + b.w * (1.0 - g) / 2, b.y + b.h * (1.0 - g) / 2, b.w * g + 0.0006, b.h * g + 0.0006, this.paint(n)); } else {
                if n == this.color { plain_rect(b.x, b.y, b.w, b.h, "near"); }
                text(n + 1, b.x + b.w / 2, b.y + b.h * 0.52, 0.034, if n == this.color { "ink" } else { "faint" });
            }
        }
    }
    if this.left > 0 { grid_lines(); }
    for n in 0..this.letters.len() {
        let b = this.swatch(n);
        rect(b.x + 0.008, b.y + 0.01, b.w - 0.016, b.h - 0.02, 0.02, this.paint(n));
        let done = this.waiting(n) == 0;
        plain_oval(b.x + b.w / 2 - 0.035, b.y + b.h / 2 - 0.035, 0.07, 0.07, "#fffdf7dd");
        if done { line(b.x + b.w / 2 - 0.02, b.y + b.h / 2, b.x + b.w / 2 - 0.005, b.y + b.h / 2 + 0.016, 0.009, "good"); line(b.x + b.w / 2 - 0.005, b.y + b.h / 2 + 0.016, b.x + b.w / 2 + 0.022, b.y + b.h / 2 - 0.018, 0.009, "good"); } else { text(n + 1, b.x + b.w / 2, b.y + b.h / 2 + 0.002, 0.05, "ink"); }
        if n == this.color { frame(b.x + 0.002, b.y + 0.004, b.w - 0.004, b.h - 0.008, 0.024, 0.01, "chosen"); }
    }
}
