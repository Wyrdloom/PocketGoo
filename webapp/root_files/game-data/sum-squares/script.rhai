// Sum Squares: numbers whose rows and columns add up. The `sums` maker gives the board (givens, solution, across, down, and
// tray, how many there are of each number), and next_sum() the step a hint explains. What a digit does when it's put down,
// taken out, or noted is shared with Sudoku (`digits_...`).
// `tip` is the hint that shows: what next_sum gave, or #{ row, col, why: "mistake" }.

fn start(puzzle) {
    let game = digits_start(puzzle);
    game.across = puzzle.across; game.down = puzzle.down; game.tray = puzzle.tray; game.tip = (); game.says = "";
    // (The first square to be filled is the one that's chosen)
    for r in 0..game.size { for c in 0..game.size { if game.givens[r][c] == 0 && game.givens[game.row][game.col] != 0 { game.row = r; game.col = c; } } }
    game
}
// Two squares see each other in a row and in a column, and there are no boxes
fn digits_see(row, col, r, c) { row == r || col == c }

/* ---- What's there ---- */

fn left_of(number) { let n = this.tray[number]; for row in this.digits { for d in row { if d == number { n -= 1; } } } n }
fn line_digits(down, i) { let all = []; for k in 0..this.size { all.push(if down { this.digits[k][i] } else { this.digits[i][k] }); } all }
fn sum_of(down, i) { if down { this.down[i] } else { this.across[i] } }
// How a line is: none (nothing of the player's yet), open, right, or wrong
fn line_state(down, i) {
    let sum = 0; let empty = 0; let twice = false; let all = this.line_digits(down, i);
    for k in 0..all.len() { let d = all[k]; sum += d; if d == 0 { empty += 1; } else if all.index_of(d) != k { twice = true; } }
    let goal = this.sum_of(down, i);
    if empty == 0 { if sum == goal && !twice { "right" } else { "wrong" } } else if sum >= goal || twice { "wrong" } else if empty == this.size { "none" } else { "open" }
}
fn is_twice(row, col) {
    let d = this.digits[row][col];
    if d == 0 { return false; }
    for k in 0..this.size { if (k != col && this.digits[row][k] == d) || (k != row && this.digits[k][col] == d) { return true; } }
    false
}
// What a line still needs, in words
fn needs(down, i) {
    let sum = 0; let empty = 0;
    for d in this.line_digits(down, i) { sum += d; if d == 0 { empty += 1; } }
    let rest = this.sum_of(down, i) - sum;
    if empty == 0 { if rest == 0 { "adds up" } else if rest > 0 { rest + " too low" } else { (0 - rest) + " too high" } } else { rest + " more in " + empty + if empty == 1 { " square" } else { " squares" } }
}

/* ---- Pressing ---- */

fn on_tap(row, col) { this.tip = (); this.says = ""; this.digits_tap(row, col) }
fn on_focus(row, col) { this.on_tap(row, col) }
fn spots() {
    let all = [];
    for n in 1..=9 { let left = this.left_of(n); all.push(#{ id: "" + n, x: 0.035 + (n - 1) * 0.1034, y: 1.205, w: 0.1034, h: 0.15, label: "" + n + ", " + left + " left" }); }
    all
}
fn on_spot(id) { this.enter(id) }
fn on_key(key) { if "123456789".contains(key) && key.len() == 1 { this.enter(key) } else { false } }
fn lit(id) { id == "notes" && this.noting }

fn enter(id) {
    let n = parse_int(id);
    this.says = "";
    if this.givens[this.row][this.col] != 0 { this.says = "That one was there from the start"; sound("no"); return "keep"; }
    let had = this.digits[this.row][this.col];
    if !this.noting && had != n && this.left_of(n) == 0 { this.says = "There's no " + n + " left"; sound("no"); return "keep"; }
    this.tip = ();
    let did = this.digits_button(id);
    if did == true && !this.noting { this.cheer(); }
    did
}
// A line that comes right is told
fn cheer() {
    let row = this.line_state(false, this.row) == "right"; let col = this.line_state(true, this.col) == "right";
    if !row && !col { return; }
    sound("line");
    let s = this.size; let b = cell(0, 0);
    if row { burst(0.89, 0.215 + (this.row + 0.5) * b.h, "done", 12); }
    if col { burst(0.035 + (this.col + 0.5) * b.w, 1.07, "done", 12); }
}

fn on_button(id) {
    if id != "hint" { this.tip = (); this.says = ""; return this.digits_button(id); }
    let tip = this.tip;
    if tip != () {
        // The second time it does what it said
        this.row = tip.row; this.col = tip.col; this.tip = ();
        if tip.why == "mistake" { this.digits[tip.row][tip.col] = 0; this.says = "Out it comes. Let's go on from here"; return true; }
        this.digits_place(tip.row, tip.col, tip.number);
        this.says = after_words(tip);
        this.cheer();
        return true;
    }
    this.hints += 1;
    sound("hint");
    for r in 0..this.size { for c in 0..this.size { let d = this.digits[r][c]; if d != 0 && d != this.solution[r][c] { this.tip = #{ row: r, col: c, why: "mistake", number: d, down: false }; this.row = r; this.col = c; return true; } } }
    this.tip = next_sum(#{ digits: this.digits, across: this.across, down: this.down, tray: this.tray });
    if this.tip == () { return false; }
    this.row = this.tip.row; this.col = this.tip.col;
    true
}

/* ---- Hints in words ---- */

fn listed(numbers, last) { let out = ""; for i in 0..numbers.len() { out += if i == 0 { "" } else if i == numbers.len() - 1 { if numbers.len() > 2 { ", " + last + " " } else { " " + last + " " } } else { ", " }; out += numbers[i]; } out }
fn line_name(tip) { if tip.down { "column" } else { "row" } }
// Where to look, and why, before it says the number
fn tip_words(tip) {
    let line = line_name(tip);
    switch tip.why {
        "mistake" => "This " + tip.number + " can't be right. Take it out?",
        "last" => "This " + line + " has one empty square, and needs " + tip.rest + " more.",
        "line" => if tip.numbers.len() == tip.empty { "This " + line + " needs " + tip.rest + " from " + counted(tip.empty, "square") + ". Only " + listed(tip.numbers, "and") + " can still do that." } else { "This " + line + " needs " + tip.rest + " from " + counted(tip.empty, "square") + ". Which numbers can still go in this one?" },
        "both" => "The row leaves " + listed(tip.across_leaves, "or") + " for this square, and the column " + listed(tip.down_leaves, "or") + ".",
        "only" => if tip.empty == 1 { "There's one " + tip.number + " left, and only one square that can take it." } else { "There are " + tip.empty + " of the " + tip.number + " left, and just as many squares that can take one." },
        _ => "This " + line + " needs " + tip.rest + " from " + counted(tip.empty, "square") + ". Check what the lines across it leave for each one."
    }
}
fn after_words(tip) {
    switch tip.why {
        "last" => "So it's " + tip.number + ". Easy to spot!",
        "line" => "Here, that only leaves " + tip.number + ".",
        "both" => "Only " + tip.number + " is in both.",
        "only" => "So the " + tip.number + " goes here.",
        _ => "Then it only adds up with " + tip.number + " here."
    }
}

// What a demo does: the step a hint explains, and then its number
fn next_press() {
    if this.tip == () { this.on_button("hint"); this.hints = 0; return if this.tip == () { "next" } else { ["wait", 1.5] }; }
    #{ act: ["spot", "" + this.tip.number], aim: 0.5, rest: 0.5 }
}
fn finished() { this.digits == this.solution }
fn status() { this.digits_status() }
fn describe(row, col) {
    this.digits_describe_sum(row, col) + ". Row: " + this.needs(false, row) + ". Column: " + this.needs(true, col)
}
fn digits_describe_sum(row, col) {
    let d = this.digits[row][col];
    if d == 0 { let n = this.notes[row][col]; return if n.is_empty() { "Empty" } else { "Notes " + n }; }
    d + if this.givens[row][col] != 0 { ", given" } else { "" }
}

/* ---- Drawing ---- */

fn draw() {
    let won = this.finished();
    let n = this.size;
    let size = cell(0, 0).w;
    this.draw_host(won);
    rect(0.022, 0.202, 0.786, 0.786, 0.045, "#1b205890");
    for r in 0..n { for c in 0..n { this.draw_square(r, c, size, won); } }
    // The line a hint is about
    let tip = this.tip;
    if tip != () && tip.why != "mistake" && tip.why != "only" {
        let wide = 0.01 + 0.002 * wave(4.0, 0);
        if tip.why == "both" || !tip.down { frame(0.028, 0.215 + tip.row * size - 0.005, 0.944, size + 0.01, 0.035, wide, "line"); }
        if tip.why == "both" || tip.down { frame(0.035 + tip.col * size - 0.005, 0.208, size + 0.01, 0.975, 0.035, wide, "line"); }
    }
    for i in 0..n { this.draw_sum(false, i, size, won); this.draw_sum(true, i, size, won); }
    for i in 1..=9 { this.draw_number(i, won); }
}

fn draw_square(r, c, size, won) {
    let b = cell(r, c); let gap = size * 0.035;
    let d = this.digits[r][c];
    let here = r == this.row && c == this.col && !won;
    let given = this.givens[r][c] != 0;
    let near = r == this.row || c == this.col;
    let x = b.x + gap; let y = b.y + gap; let w = size - gap * 2.0;
    rect(x, y, w, w, size * 0.2, if given { "given" } else if near && !won { "near" } else { "tile" });
    if here { frame(x - 0.002, y - 0.002, w + 0.004, w + 0.004, size * 0.2, 0.011, "chosen"); }
    let wrong = this.is_twice(r, c);
    if given && !won { text("" + d, b.x + size / 2.0, b.y + size * 0.525, size * 0.58, if wrong { "#c4202c" } else { "ink" }); return; }
    if d == 0 {
        // (Notes sit where they'd be on a pad of three by three)
        for k in this.notes[r][c] { text("" + k, b.x + size * (0.22 + ((k - 1) % 3) * 0.28), b.y + size * (0.23 + ((k - 1) / 3) * 0.28), size * 0.25, "note"); }
        return;
    }
    let g = w * 0.98 * grow("" + r + "-" + c + "-" + d);
    let hop = if won { max(wave(4.0, 0.0 - (r + c) * 0.5), 0.0) * size * 0.07 } else { 0.0 };
    goo(#{ name: "s" + r + "-" + c, x: b.x + (size - g) / 2.0, y: b.y + gap + w - g - hop, size: g, color: "n" + d, mood: if won { "joy" } else if wrong { "worried" } else { "happy" }, face: 0.56, clear: 0.15 });
    text("" + d, b.x + size / 2.0, b.y + size * 0.67 - hop, size * 0.44, if wrong { "#c4202c" } else { "ink" });
}

// The goo at the end of a line, with its sum. It's asleep until somebody begins on its line
fn draw_sum(down, i, size, won) {
    let state = this.line_state(down, i);
    let g = min(size * 0.94, 0.172);
    let x = if down { 0.035 + (i + 0.5) * size } else { 0.888 }; let y = if down { 1.085 } else { 0.215 + (i + 0.5) * size };
    let mine = !won && (if down { i == this.col } else { i == this.row });
    if mine { rect(x - g * 0.52, y - g * 0.54, g * 1.04, g * 1.08, g * 0.28, fade("chosen", 0.32)); }
    let hop = if won { max(wave(4.0, 0.0 - i * 0.6), 0.0) * 0.012 } else { 0.0 };
    goo(#{ name: "sum" + down + i, x: x - g / 2.0, y: y - g / 2.0 - hop, size: g, color: switch state { "right" => "done", "wrong" => "wrong", _ => "sum" }, mood: switch state { "right" => "joy", "wrong" => "worried", "none" => "asleep", _ => "happy" }, face: 0.54, clear: 0.12, look_x: if down { 0.0 } else { -0.8 }, look_y: if down { -0.8 } else { 0.0 } });
    let sum = this.sum_of(down, i);
    text("" + sum, x, y + g * 0.17 - hop, g * 0.46, "ink");
    if state == "right" || state == "wrong" { let k = g * 0.34 * grow("mark" + down + i + state); plain_oval(x + g * 0.36 - k / 2.0, y - g * 0.34 - k / 2.0, k, k, if state == "right" { "good" } else { "#a81e34" }); sign(if state == "right" { "check" } else { "cross" }, x + g * 0.36 - k * 0.32, y - g * 0.34 - k * 0.32, k * 0.64, k * 0.64, "light"); }
}

// A number to choose, with a dot for each one that's left
fn draw_number(i, won) {
    let left = this.left_of(i);
    let x = 0.035 + (i - 0.5) * 0.1034;
    let on = left > 0 || this.digits[this.row][this.col] == i;
    rect(x - 0.0485, 1.205, 0.097, 0.15, 0.03, if on { "#ffffff26" } else { "#00000026" });
    goo(#{ name: "n" + i, x: x - 0.045, y: 1.21, size: 0.09, color: if on { "n" + i } else { "#8a90b8" }, mood: if on { "happy" } else { "asleep" }, face: 0.52, clear: 0.15 });
    text("" + i, x, 1.27, 0.05, if on { "ink" } else { fade("ink", 0.5) });
    // (More than five as a number, since they'd be too small to count)
    if left > 5 { text("" + left, x, 1.329, 0.036, "light"); }
    else { for k in 0..max(left, 0) { plain_oval(x - (left - 1) * 0.0085 + k * 0.017 - 0.006, 1.322, 0.012, 0.012, "light"); } }
}

// The host at the top, who says what the chosen lines still need, or explains
fn draw_host(won) {
    let tip = this.tip;
    goo(#{ name: "host", x: 0.025, y: 0.022, size: 0.16, color: "host", mood: if won { "joy" } else if tip != () && tip.why == "mistake" { "worried" } else { "happy" }, look_x: 0.5, look_y: if tip != () { 1.0 } else { 0.4 } });
    plain_rect(0.193, 0.08, 0.036, 0.036, 0.005, "panel", 45);
    rect(0.205, 0.022, 0.767, 0.156, 0.04, "panel");
    if won { text("Every line adds up!", 0.588, 0.102, 0.062, "good"); return; }
    if tip != () { text_box(tip_words(tip), 0.228, 0.027, 0.722, 0.146, 0.043, "ink"); return; }
    if this.says != "" { text_box(this.says, 0.228, 0.027, 0.722, 0.146, 0.05, "ink"); return; }
    for down in [false, true] {
        let y = if down { 0.131 } else { 0.071 }; let state = this.line_state(down, if down { this.col } else { this.row });
        text_left(if down { "Column" } else { "Row" }, 0.235, y, 0.045, "#6a6288");
        let words = this.needs(down, if down { this.col } else { this.row }); text_left(words, 0.42, y, fits(words, 0.56, 0.05), switch state { "right" => "good", "wrong" => "#c4202c", _ => "ink" });
    }
}

// On a phone held sideways: the board, then the host, the numbers in two rows, and the tools beside it
fn sideways() { [[0.015, 0.2, 0.97, 0.99], [0.02, 0.0, 0.96, 0.19], [0.03, 1.2, 0.522, 0.16], [0.552, 1.2, 0.418, 0.16], [0.02, 1.37, 0.96, 0.115]] }
