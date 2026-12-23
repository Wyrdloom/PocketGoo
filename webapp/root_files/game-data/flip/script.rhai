// Flip: trap the other side's pieces between yours to turn them over. Player 1 is you.

fn start(puzzle) {
    let board = table(8, 8, 0);
    board[3][3] = 2; board[4][4] = 2; board[3][4] = 1; board[4][3] = 1;
    #{ board: board, turn: 1, wait: 0.0, last: (), turned: [], spin: 0.0, says: "", over: false }
}

// Whether the computer plays the side whose turn it is.
fn computers() { level().ahead > 0 && this.turn == 2 }

fn name_of(player) { if level().ahead > 0 { if player == 1 { "You" } else { "The computer" } } else if player == 1 { "Red" } else { "Blue" } }

fn whose() { if this.computers() { "The computer is thinking" } else if level().ahead > 0 { "Your turn" } else { name_of(this.turn) + "'s turn" } }

fn play(step) {
    let was = this.board;
    this.board = play_move("flip", this.board, step, this.turn);
    this.last = #{ row: step.row, col: step.col };
    this.turned = [];
    for row in 0..8 { for col in 0..8 { if was[row][col] != 0 && was[row][col] != this.board[row][col] { this.turned.push([row, col]); } } }
    this.spin = 1.0;
    sound("take");
    this.says = "";
    this.wait = 0.6;
    this.turn = 3 - this.turn;
    if moves("flip", this.board, this.turn).len() == 0 {
        // A side that can't move is passed over, and the game ends when neither can.
        if moves("flip", this.board, 3 - this.turn).len() == 0 { this.over = true; return; }
        this.says = name_of(this.turn) + " had no move. ";
        this.turn = 3 - this.turn;
    }
}

fn on_tap(row, col) {
    if this.computers() || this.over { return false; }
    for step in moves("flip", this.board, this.turn) { if step.row == row && step.col == col { this.play(step); return true; } }
    false
}

fn on_frame(seconds) {
    if this.spin > 0.0 { this.spin = max(this.spin - seconds * 3.5, 0.0); if this.spin > 0.0 || !this.computers() { return true; } }
    if this.over || !this.computers() { return false; }
    this.wait -= seconds;
    if this.wait <= 0.0 { this.play(best_move("flip", this.board, 2, level().ahead)); }
    true
}

fn count(player) { let sum = 0; for row in this.board { for piece in row { if piece == player { sum += 1; } } } sum }

fn finished() {
    if !this.over { return false; }
    let a = this.count(1);
    let b = this.count(2);
    if a == b { return "A draw, " + a + " all."; }
    let says = name_of(if a > b { 1 } else { 2 }) + (if a > b && level().ahead > 0 { " win, " } else { " wins, " }) + max(a, b) + " to " + min(a, b) + ".";
    #{ won: a > b || level().ahead == 0, text: says }
}

fn status() { this.says + (if this.over { "" } else { this.whose() }) + ". " + name_of(1) + " " + this.count(1) + ", " + name_of(2).to_lower() + " " + this.count(2) }

fn describe(row, col) { switch this.board[row][col] { 0 => "Empty", 1 => name_of(1), _ => name_of(2) } }

fn draw() {
    let won = if this.over { this.count(1) - this.count(2) } else { 0 };
    if won != 0 { won = if won > 0 { 1 } else { 2 }; }
    // A lily pad for each cell, over water with rings that spread and fade
    let first = cell(0, 0);
    let last = cell(7, 7);
    plain_rect(first.x, first.y, last.x + last.w - first.x, last.y + last.h - first.y, 0.01, "board");
    for i in 0..9 { let w = 0.16 + 0.03 * (i % 3); plain_oval(first.x + 0.02 + (i * 0.37) % 0.74 + 0.02 * wave(0.4, i), first.y + 0.02 + i * 0.1, w, 0.05, "board2"); }
    for row in 0..8 {
        for col in 0..8 {
            let c = cell(row, col);
            let sway = wave(0.8, row * 0.9 + col * 0.5);
            let x = c.x + c.w * (0.5 + 0.012 * sway);
            let y = c.y + c.h * (0.5 + 0.012 * wave(0.7, col * 0.8 - row * 0.4));
            if (row * 5 + col * 3) % 7 == 0 { let far = (sway + 1.0) / 2.0; let w = c.w * (0.94 + 0.12 * far); ring(x - w / 2, y - w / 2, w, w, 0.004, fade("ripple", 0.7 * (1.0 - far))); }
            let s = c.w * 0.92;
            plain_oval(x - s / 2, y - s * 0.46, s, s, "padedge");
            picture("pad", x - s / 2, y - s / 2, s, s, if (row + col) % 2 == 0 { "pad" } else { "pad2" }, ((row * 3 + col) % 5) * 73.0);
        }
    }
    for row in 0..8 {
        for col in 0..8 {
            let piece = this.board[row][col];
            if piece == 0 { continue; }
            let c = cell(row, col);
            let wide = 0.86;
            let shown = piece;
            let high = 0.84;
            if this.last != () && this.last.row == row && this.last.col == col { wide *= grow("p" + (row * 8 + col)); high = wide; }
            if this.turned.contains([row, col]) {
                // Halfway round, it shows its other side.
                if this.spin > 0.5 { shown = 3 - piece; }
                wide *= abs(1.0 - 2.0 * this.spin);
                wide = max(wide, 0.05);
            }
            let mood = if this.spin > 0.0 && this.turned.contains([row, col]) { "surprised" } else if won == 0 { "" } else if won == shown { "joy" } else { "sad" };
            goo(#{ name: "p" + row + "-" + col, x: c.x + c.w * (1.0 - wide) / 2, y: c.y + c.h * (1.0 - high) / 2, w: c.w * wide, h: c.h * high, color: if shown == 1 { "me" } else { "you" }, eyes: if shown == 1 { "round" } else { "slits" }, mood: mood, loose: 0.6 });
        }
    }
    if this.last != () { let c = cell(this.last.row, this.last.col); frame(c.x, c.y, c.w, c.h, 0.01, 0.007, "glow"); }
    if !this.over && !this.computers() {
        for step in moves("flip", this.board, this.turn) { let c = cell(step.row, step.col); let g = 1.0 + 0.06 * wave(2.4, (step.row + step.col) * 0.5); goo(#{ x: c.x + c.w * (0.5 - 0.28 * g), y: c.y + c.h * (0.8 - 0.58 * g), w: c.w * 0.56 * g, h: c.h * 0.58 * g, color: "ghost" + this.turn, eyes: if this.turn == 1 { "round" } else { "slits" }, loose: 0 }); }
    }
}
