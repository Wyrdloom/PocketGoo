// Tiny Crossword: every row and every column is one word.
// `mine` has the letters typed so far, and `down` which way the cursor goes. `given` is the
// letters a hint filled in.

fn start(puzzle) {
    let list = content("crosswords");
    let chosen = list[random(list.len())];
    let game = #{ rows: 5, cols: 5, answer: chosen.rows, across_clues: chosen.across, down_clues: chosen.down, mine: table(5, 5, ""), row: 0, col: 0, down: false, checked: false, checks: 0, given: [] };
    while !game.open(0, game.col) { game.col += 1; }
    game
}

fn open(row, col) { row >= 0 && col >= 0 && row < 5 && col < 5 && this.answer[row].sub_string(col, 1) != "#" }

fn on_tap(row, col) {
    if !this.open(row, col) { return false; }
    if row == this.row && col == this.col { this.down = !this.down; }
    this.row = row;
    this.col = col;
    true
}

fn move_by(by) {
    let row = this.row + (if this.down { by } else { 0 });
    let col = this.col + (if this.down { 0 } else { by });
    if this.open(row, col) { this.row = row; this.col = col; return true; }
    false
}

// To the first letter of the next word with a gap.
fn next_word() {
    for turn in 1..11 {
        let at = (if this.down { 5 + this.col } else { this.row }) + turn;
        at %= 10;
        for i in 0..5 {
            let row = if at < 5 { at } else { i };
            let col = if at < 5 { i } else { at - 5 };
            if this.open(row, col) && this.mine[row][col] == "" {
                this.down = at >= 5;
                this.row = row;
                this.col = col;
                return;
            }
        }
    }
}

fn on_button(id) {
    switch id {
        "back" => {
            if this.mine[this.row][this.col] == "" { this.move_by(-1); }
            this.mine[this.row][this.col] = "";
        }
        "check" => { this.checked = true; this.checks += 1; return true; }
        "hint" => {
            // The letter you're at, or the next one that isn't right
            let right = this.answer[this.row].sub_string(this.col, 1);
            if this.mine[this.row][this.col] == right {
                let at = (); for r in 0..5 { for c in 0..5 { if at == () && this.open(r, c) && this.mine[r][c] != this.answer[r].sub_string(c, 1) { at = [r, c]; } } }
                if at == () { return false; }
                this.row = at[0]; this.col = at[1]; right = this.answer[this.row].sub_string(this.col, 1);
            }
            this.mine[this.row][this.col] = right;
            if this.given == () { this.given = []; }
            this.given.push([this.row, this.col]);
            let c = cell(this.row, this.col); burst(c.x + c.w / 2, c.y + c.h / 2, "chosen", 12);
            sound("idea");
        }
        "next" => this.next_word(),
        _ => {
            this.mine[this.row][this.col] = id.to_upper();
            sound("type");
            if !this.move_by(1) { this.next_word(); }
        }
    }
    this.checked = false;
    true
}

fn on_key(key) {
    let way = switch key { "ArrowUp" => [-1, 0, true], "ArrowDown" => [1, 0, true], "ArrowLeft" => [0, -1, false], "ArrowRight" => [0, 1, false], _ => () };
    if key == "Enter" { this.down = !this.down; return true; }
    if way == () { return false; }
    this.down = way[2];
    if this.open(this.row + way[0], this.col + way[1]) { this.row += way[0]; this.col += way[1]; }
    true
}

// What a demo does: it reads a clue, and types the word
fn watch_key() { this.answer[0] + this.answer[1] }
fn next_press() {
    let word = if this.down { 5 + this.col } else { this.row }; let letter = this.answer[this.row].sub_string(this.col, 1);
    if this.reads != word { this.reads = word; return ["wait", 1.6]; }
    if this.mine[this.row][this.col] == letter { this.next_word(); return ["wait", 0.2]; }
    #{ act: ["spot", letter.to_lower()], aim: 0.3, rest: 0.12 }
}

fn finished() {
    for row in 0..5 {
        for col in 0..5 { if this.open(row, col) && this.mine[row][col] != this.answer[row].sub_string(col, 1) { return false; } }
    }
    #{ won: true, text: "Every word fits!" + with_hints((this.given ?? []).len()) }
}

fn full() {
    for row in 0..5 { for col in 0..5 { if this.open(row, col) && this.mine[row][col] == "" { return false; } } }
    true
}

fn status() { if this.full() && this.finished() == false { "Something isn't right yet. Check shows what." } else { "" } }

fn describe(row, col) {
    if !this.open(row, col) { return "Blocked"; }
    let letter = this.mine[row][col];
    (if letter == "" { "Empty" } else { letter }) + ". Across: " + this.across_clues[row] + ". Down: " + this.down_clues[col]
}

fn draw() {
    for row in 0..5 {
        for col in 0..5 {
            let c = cell(row, col);
            if !this.open(row, col) { rect(c.x, c.y, c.w, c.h, "ink"); continue; }
            let here = row == this.row && col == this.col;
            let along = if this.down { col == this.col } else { row == this.row };
            plain_rect(c.x, c.y, c.w, c.h, if here { "chosen" } else if along { "near" } else { "cell" });
            let letter = this.mine[row][col];
            // A goo sits on the square you're at, and wears its letter
            if here { goo(#{ name: "here", x: c.x, y: c.y, w: c.w, h: c.h * 0.98, color: "here", mood: if this.finished() == true { "joy" } else { "happy" }, face: 0.56, clear: 0.2 }); }
            if letter != "" {
                let wrong = this.checked && letter != this.answer[row].sub_string(col, 1);
                text(letter, c.x + c.w / 2, c.y + c.h * (if here { 0.68 } else { 0.54 }), c.h * (if here { 0.48 } else { 0.6 }) * grow("" + row + "-" + col + letter), if wrong { "wrong" } else { "ink" });
                if this.given != () && this.given.contains([row, col]) { plain_oval(c.x + c.w * 0.44, c.y + c.h * 0.86, c.w * 0.12, c.h * 0.08, "tool"); }
                if wrong { line(c.x + c.w * 0.15, c.y + c.h * 0.85, c.x + c.w * 0.85, c.y + c.h * 0.15, 0.008, "wrong"); }
            }
        }
    }
    grid_lines();
    // Every goo comes out once it's done
    if this.finished() != false { for i in 0..5 { let s = 0.11; goo(#{ name: "cheer" + i, x: 0.2 + i * 0.12, y: 0.74 - s * 0.2 - 0.05 * abs(wave(2.2, i * 0.7)), size: s, color: ["here", "tool", "frame", "wrong", "chosen"][i], mood: "joy", clear: 0.3 }); } return; }
    rect(0.01, 0.73, 0.98, 0.13, 0.02, "near");
    let clue = if this.down { "Down: " + this.down_clues[this.col] } else { "Across: " + this.across_clues[this.row] };
    text_box(clue, 0.03, 0.735, 0.94, 0.12, 0.05, "ink");
}

// On a phone held sideways: the board, then the rest beside it
fn sideways() { [[0.14, 0.0, 0.72, 0.72], [0.0, 0.725, 1.0, 0.14], [0.0, 0.875, 1.0, 0.4], [0.02, 1.285, 0.96, 0.125]] }
