// Four in a Line: drop pieces into columns. Player 1 is you, and 2 is the computer or a friend.

fn start(puzzle) { #{ board: table(6, 7, 0), turn: 1, wait: 0.0, line: [], fall: (), over: false } }

// Whether the computer plays the side whose turn it is.
fn computers() { level().ahead > 0 && this.turn == 2 }

fn name_of(player) { if level().ahead > 0 { if player == 1 { "You" } else { "The computer" } } else if player == 1 { "Red" } else { "Blue" } }

fn whose() { if this.computers() { "The computer is thinking" } else if level().ahead > 0 { "Your turn" } else { name_of(this.turn) + "'s turn" } }

fn drop(col) {
    let options = moves("line", this.board, this.turn).filter(|m| m.col == col);
    if options.len() == 0 { return false; }
    this.board = play_move("line", this.board, options[0], this.turn);
    this.fall = #{ row: options[0].row, col: col, y: -1.0, speed: 0.0 };
    sound("place");
    this.line = winning_line(this.board, 4);
    this.over = this.line.len() > 0 || moves("line", this.board, 1).len() == 0;
    if !this.over { this.turn = 3 - this.turn; this.wait = 0.5; }
    true
}

fn on_tap(row, col) { if this.computers() || this.over { false } else { this.drop(col) } }

fn on_key(key) {
    if this.computers() || !["1", "2", "3", "4", "5", "6", "7"].contains(key) { return false; }
    this.drop(parse_int(key) - 1)
}

fn on_frame(seconds) {
    if this.fall != () {
        this.fall.speed += seconds * 60.0;
        this.fall.y += this.fall.speed * seconds;
        if this.fall.y >= this.fall.row {
            // It bounces once or twice before it settles.
            this.fall.y = this.fall.row;
            if this.fall.speed > 5.0 { this.fall.speed *= -0.28; } else { this.fall = (); }
        }
        return true;
    }
    if this.over || !this.computers() { return false; }
    this.wait -= seconds;
    if this.wait <= 0.0 {
        let best = best_move("line", this.board, 2, level().ahead);
        this.drop(best.col);
    }
    true
}

fn finished() {
    if !this.over || this.fall != () { return false; }
    if this.line.len() == 0 { return "A draw. The board is full."; }
    if level().ahead > 0 && this.turn == 2 { "The computer made four in a line." } else { #{ won: true, text: name_of(this.turn) + (if level().ahead > 0 { " win!" } else { " wins!" }) } }
}

fn status() { if this.over { "" } else { this.whose() } }

fn describe(row, col) { switch this.board[row][col] { 0 => "Empty", 1 => name_of(1), _ => name_of(2) } }

fn draw() {
    let size = cell(0, 0).w;
    for row in 0..6 {
        for col in 0..7 {
            let c = cell(row, col);
            dent_oval(c.x + size * 0.08, c.y + size * 0.08, size * 0.84, size * 0.84, 0, "hole");
        }
    }
    // Clouds that pass behind the board, seen through its holes
    for row in 0..6 {
        for col in 0..7 {
            if this.board[row][col] != 0 { continue; }
            let c = cell(row, col);
            let lit = wave(0.35, col * 0.55 - row * 0.9);
            if lit > 0.0 { sign("cloud", c.x + size * (0.24 + 0.08 * wave(0.35, col * 0.55 - row * 0.9 + 1.5)), c.y + size * 0.34, size * 0.52, size * 0.32, fade("#ffffff", lit * 0.55)); }
        }
    }
    // Where your goo would land in each column
    if !this.over && this.fall == () && !this.computers() {
        for step in moves("line", this.board, this.turn) {
            let c = cell(step.row, step.col);
            let g = 0.56 + 0.04 * wave(2.4, step.col * 0.6);
            goo(#{ x: c.x + size * (1.0 - g) / 2, y: c.y + size * (1.0 - g) / 2, size: size * g, color: "ghost" + this.turn, eyes: if this.turn == 1 { "round" } else { "slits" }, foot: 0 });
        }
    }
    for row in 0..6 {
        for col in 0..7 {
            let piece = this.board[row][col];
            if piece == 0 { continue; }
            let c = cell(row, col);
            let y = c.y;
            if this.fall != () && this.fall.row == row && this.fall.col == col { y = cell(0, 0).y + this.fall.y * size; }
            let falls = this.fall != () && this.fall.row == row && this.fall.col == col;
            let mood = if falls { "surprised" } else if this.fall == () && this.line.len() > 0 { if piece == this.turn { "joy" } else { "sad" } } else { "" };
            goo(#{ name: "p" + row + "-" + col, x: c.x + size * 0.1, y: y + size * 0.1, size: size * 0.8, color: if piece == 1 { "me" } else { "you" }, eyes: if piece == 1 { "round" } else { "slits" }, mood: mood, foot: 0 });
        }
    }
    if this.fall == () { for at in this.line { let c = cell(at.row, at.col); let g = grow("line"); ring(c.x + size * (0.5 - 0.46 * g), c.y + size * (0.5 - 0.46 * g), size * 0.92 * g, size * 0.92 * g, 0.014, "glow"); } }
}
