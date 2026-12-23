// Goo Spread: grow beside your goo, or leap two cells. Goo beside where you land joins your side. Player 1 is you.

fn start(puzzle) {
    let board = table(7, 7, 0);
    board[6][0] = 1; board[0][6] = 1; board[0][0] = 2; board[6][6] = 2;
    #{ board: board, turn: 1, wait: 0.0, from: (), last: (), slide: 0.0, says: "", over: false }
}

// Whether the computer plays the side whose turn it is.
fn computers() { level().ahead > 0 && this.turn == 2 }

fn name_of(player) { if level().ahead > 0 { if player == 1 { "You" } else { "The computer" } } else if player == 1 { "Red" } else { "Blue" } }

fn whose() { if this.computers() { "The computer is thinking" } else if level().ahead > 0 { "Your turn" } else { name_of(this.turn) + "'s turn" } }

fn on_tap(row, col) {
    if this.computers() || this.over { return false; }
    let options = moves("spread", this.board, this.turn);
    for step in options {
        if this.from != () && step.from == this.from && step.row == row && step.col == col { this.play(step); return true; }
    }
    let here = #{ row: row, col: col };
    this.from = if this.from != here && options.some(|step| step.from == here) { here } else { () };
    if this.from != () { sound("place"); }
    "keep"
}

fn on_frame(seconds) {
    if this.slide > 0.0 { this.slide = max(this.slide - seconds * 5.0, 0.0); return true; }
    if this.over || !this.computers() { return false; }
    this.wait -= seconds;
    if this.wait <= 0.0 { this.play(best_move("spread", this.board, 2, level().ahead)); }
    true
}

fn play(step) {
    this.board = play_move("spread", this.board, step, this.turn);
    sound("take");
    this.last = step;
    this.slide = 1.0;
    this.from = ();
    this.wait = 0.5;
    this.says = "";
    this.turn = 3 - this.turn;
    if moves("spread", this.board, this.turn).len() == 0 {
        if moves("spread", this.board, 3 - this.turn).len() == 0 { this.over = true; return; }
        this.says = name_of(this.turn) + " had no move. ";
        this.turn = 3 - this.turn;
        // With one side gone, nothing can change who has won.
        if this.count(3 - this.turn) == 0 { this.over = true; }
    }
}

fn count(player) { let sum = 0; for row in this.board { for piece in row { if piece == player { sum += 1; } } } sum }

fn finished() {
    if !this.over || this.slide > 0.0 { return false; }
    let a = this.count(1);
    let b = this.count(2);
    if a == b { return "A draw, " + a + " all."; }
    #{ won: a > b || level().ahead == 0, text: name_of(if a > b { 1 } else { 2 }) + (if a > b && level().ahead > 0 { " win, " } else { " wins, " }) + max(a, b) + " to " + min(a, b) + "." }
}

fn status() { this.says + (if this.over { "" } else { this.whose() }) + ". " + name_of(1) + " " + this.count(1) + ", " + name_of(2).to_lower() + " " + this.count(2) }

fn describe(row, col) { switch this.board[row][col] { 0 => "Empty", 1 => name_of(1), _ => name_of(2) } }

fn draw() {
    let won = if this.over { this.count(1) - this.count(2) } else { 0 };
    if won != 0 { won = if won > 0 { 1 } else { 2 }; }
    if this.from != () { let c = cell(this.from.row, this.from.col); plain_rect(c.x, c.y, c.w, c.h, "glow"); }
    for row in 0..7 {
        for col in 0..7 {
            let piece = this.board[row][col];
            if piece == 0 { continue; }
            let c = cell(row, col);
            let x = c.x;
            let y = c.y;
            if this.slide > 0.0 && this.last.row == row && this.last.col == col {
                let a = cell(this.last.from.row, this.last.from.col);
                x += (a.x - x) * this.slide;
                y += (a.y - y) * this.slide;
            }
            let g = 0.84 * grow("" + row + "-" + col + "-" + piece);
            let mood = if won > 0 { if won == piece { "joy" } else { "sad" } } else if this.from != () && this.from.row == row && this.from.col == col { "surprised" } else { "" };
            goo(#{ name: "p" + row + "-" + col, x: x + c.w * (1.0 - g) / 2, y: y + c.h * (1.0 - g) / 2, w: c.w * g, h: c.h * g, color: if piece == 1 { "me" } else { "you" }, eyes: if piece == 1 { "round" } else { "slits" }, mood: mood });
        }
    }
    if this.from != () {
        for row in max(this.from.row - 2, 0)..min(this.from.row + 3, 7) {
            for col in max(this.from.col - 2, 0)..min(this.from.col + 3, 7) {
                if this.board[row][col] != 0 { continue; }
                let c = cell(row, col);
                let near = abs(row - this.from.row) < 2 && abs(col - this.from.col) < 2;
                let own = this.board[this.from.row][this.from.col];
                let g = 1.0 + 0.05 * wave(2.4, (row + col) * 0.5);
                // Next to it a new goo grows. Two away, it hops there itself, so an arrow points the way.
                if near {
                    goo(#{ x: c.x + c.w * (0.5 - 0.34 * g), y: c.y + c.h * (0.84 - 0.68 * g), w: c.w * 0.68 * g, h: c.h * 0.68 * g, color: "ghost" + own, eyes: if own == 1 { "round" } else { "slits" }, loose: 0 });
                } else {
                    let turn = to_degrees(atan((row - this.from.row) * 1.0, (col - this.from.col) * 1.0));
                    plain_sign("arrow", c.x + c.w * (0.5 - 0.3 * g), c.y + c.h * (0.5 - 0.16 * g), c.w * 0.6 * g, c.h * 0.32 * g, "ghost" + own, turn);
                }
            }
        }
    }
}
