// Checkers: move on the diagonals and jump the other side's pieces. Player 1 is you, moving up.
// `from` is the piece chosen, and `last` the turn just played.

fn start(puzzle) {
    let board = table(8, 8, 0);
    for row in 0..8 { for col in 0..8 { if (row + col) % 2 == 1 { if row < 3 { board[row][col] = 2; } if row > 4 { board[row][col] = 1; } } } }
    #{ board: board, turn: 1, wait: 0.0, from: (), last: (), slide: 0.0, over: false }
}

// Whether the computer plays the side whose turn it is.
fn computers() { level().ahead > 0 && this.turn == 2 }

fn name_of(player) { if level().ahead > 0 { if player == 1 { "You" } else { "The computer" } } else if player == 1 { "Red" } else { "Blue" } }

fn whose() { if this.computers() { "The computer is thinking" } else if level().ahead > 0 { "Your turn" } else { name_of(this.turn) + "'s turn" } }

fn on_tap(row, col) {
    if this.computers() || this.over { return false; }
    let options = moves("checkers", this.board, this.turn);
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
    if this.wait <= 0.0 { this.play(best_move("checkers", this.board, 2, level().ahead)); }
    true
}

fn play(step) {
    this.board = play_move("checkers", this.board, step, this.turn);
    sound(if abs(step.from.row - step.path[0].row) > 1 { "take" } else { "place" });
    // What was jumped over bursts.
    let at = step.from;
    for to in step.path {
        if abs(to.row - at.row) > 1 { let c = cell((at.row + to.row) / 2, (at.col + to.col) / 2); burst(c.x + c.w / 2, c.y + c.h / 2, if this.turn == 1 { "you" } else { "me" }, 14); }
        at = to;
    }
    this.last = step;
    this.slide = 1.0;
    this.from = ();
    this.wait = 0.5;
    this.turn = 3 - this.turn;
    this.over = moves("checkers", this.board, this.turn).len() == 0;
}

fn finished() {
    if !this.over || this.slide > 0.0 { return false; }
    let won = 3 - this.turn;
    #{ won: won == 1 || level().ahead == 0, text: name_of(won) + (if won == 1 && level().ahead > 0 { " win!" } else { " wins!" }) }
}

fn status() {
    if this.over { return ""; }
    let options = moves("checkers", this.board, this.turn);
    this.whose() + (if !this.computers() && options.len() > 0 && abs(options[0].from.row - options[0].path[0].row) > 1 { ". You have to jump" } else { "" })
}

fn describe(row, col) { switch this.board[row][col] { 0 => "Empty", 1 => name_of(1), 2 => name_of(2), 3 => name_of(1) + ", king", _ => name_of(2) + ", king" } }

// How a side feels: glad when it won, sad when it lost.
fn mood_of(side) { if !this.over { "" } else { let won = 3 - this.turn; if won == 0 { "" } else if won == side { "joy" } else { "sad" } } }

fn draw() {
    let options = if this.computers() || this.over { [] } else { moves("checkers", this.board, this.turn) };
    for step in options { let c = cell(step.from.row, step.from.col); frame(c.x, c.y, c.w, c.h, 0.01, 0.007, "can"); }
    if this.from != () { let c = cell(this.from.row, this.from.col); plain_rect(c.x, c.y, c.w, c.h, "glow"); }
    for row in 0..8 {
        for col in 0..8 {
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
            let mine = piece % 2 == 1;
            let up = glide("up" + row + "-" + col, if this.from != () && this.from.row == row && this.from.col == col { 1.0 } else { 0.0 });
            y -= c.h * 0.1 * up;
            lift(0.006 + 0.018 * max(up, if this.last != () && this.last.row == row && this.last.col == col { this.slide } else { 0.0 }));
            let mood = if up > 0.5 { "surprised" } else { this.mood_of(if mine { 1 } else { 2 }) };
            goo(#{ name: "p" + row + "-" + col, x: x + c.w * 0.07, y: y + c.h * 0.08, w: c.w * 0.86, h: c.h * 0.82, color: if mine { "me" } else { "you" }, eyes: if mine { "round" } else { "slits" }, mood: mood });
            if piece > 2 { let g = grow("crown" + row + "-" + col); picture("crown", x + c.w * (0.5 - 0.25 * g), y - c.h * 0.04, c.w * 0.5 * g, c.h * 0.34 * g); }
        }
    }
    if this.from != () {
        for step in options { if step.from == this.from { let c = cell(step.row, step.col); let g = 1.0 + 0.06 * wave(2.4, (step.row + step.col) * 0.5); ring(c.x + c.w * 0.08, c.y + c.h * 0.08, c.w * 0.84, c.h * 0.84, 0.008, "glow"); goo(#{ x: c.x + c.w * (0.5 - 0.29 * g), y: c.y + c.h * (0.8 - 0.6 * g), w: c.w * 0.58 * g, h: c.h * 0.6 * g, color: "ghost" + this.turn, eyes: if this.turn == 1 { "round" } else { "slits" }, loose: 0 }); } }
    }
}
