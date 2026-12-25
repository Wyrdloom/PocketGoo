// Flip: trap the other side's pieces between yours to turn them over. Player 1 is you, and 2 a rival, who
// talks (shared/rivals), or a friend.

fn side_name(player) { side_look(player).who }

fn start(puzzle) {
    let board = table(8, 8, 0);
    board[3][3] = 2; board[4][4] = 2; board[3][4] = 1; board[4][3] = 1;
    #{ board: board, turn: 1, wait: 0.0, last: (), turned: [], spin: 0.0, says: "", over: false, met: false, quip: "", quip_left: 0.0, won: 0 }
}

fn play(step) {
    let was = this.board;
    this.board = play_move("flip", this.board, step, this.turn);
    this.last = #{ row: step.row, col: step.col };
    this.turned = [];
    for row in 0..8 { for col in 0..8 { if was[row][col] != 0 && was[row][col] != this.board[row][col] { this.turned.push([row, col]); } } }
    this.spin = 1.0;
    sound("take");
    if this.turned.len() > 3 { let c = cell(step.row, step.col); rise("+" + (this.turned.len() + 1), c.x + c.w / 2.0, c.y, 0.07, "light"); sound("careful"); }
    let corner = (step.row == 0 || step.row == 7) && (step.col == 0 || step.col == 7);
    if corner { let c = cell(step.row, step.col); burst(c.x + c.w / 2.0, c.y + c.h / 2.0, "gold", 18); }
    if this.turn == 2 { if corner { this.rival_says("corner"); } else if this.turned.len() > 3 { this.rival_says("good"); } } else if corner || this.turned.len() > 4 { this.rival_says("ouch"); }
    this.says = "";
    this.wait = 0.6;
    this.turn = 3 - this.turn;
    if moves("flip", this.board, this.turn).len() == 0 {
        // A side that can't move is passed over, and the game ends when neither can.
        if moves("flip", this.board, 3 - this.turn).len() == 0 {
            this.over = true;
            this.won = this.side_ahead();
            this.rival_says(if this.won == 2 { "win" } else { "lose" });
            sound(if this.won == 2 && rival() != () { "lose" } else { "win" });
            return;
        }
        this.says = side_name(this.turn) + " had no move. ";
        this.turn = 3 - this.turn;
    }
}

fn on_tap(row, col) {
    if this.computers() || this.over { return false; }
    for step in moves("flip", this.board, this.turn) { if step.row == row && step.col == col { this.play(step); return true; } }
    false
}

fn on_frame(seconds) {
    if demo() && this.demo_games == () { this.demo_new(); }
    let talks = this.rival_frame(seconds);
    if this.spin > 0.0 { this.spin = max(this.spin - seconds * 3.5, 0.0); if this.spin > 0.0 || !this.computers() { return true; } }
    if demo() { this.demo_moves(seconds); return true; }
    this.computer_plays("flip", seconds) || talks
}

fn finished() { if demo() { return false; } if !this.over { false } else { this.sides_end() } }

fn told() { if this.over { if this.won == 0 { "A draw" } else { side_does(this.won, "win!", "wins!") } } else { this.says + this.whose_turn() } }
fn status() { this.sides_told() }

fn describe(row, col) { switch this.board[row][col] { 0 => "Empty", 1 => side_name(1), _ => side_name(2) } }

fn draw() {
    let won = this.side_ahead();
    this.draw_rivals(0.02, this.told(), [this.side_count(1), this.side_count(2)]);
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
            side_piece(shown, #{ name: "p" + row + "-" + col, x: c.x + c.w * (1.0 - wide) / 2, y: c.y + c.h * (1.0 - high) / 2, w: c.w * wide, h: c.h * high, mood: mood, loose: 0.6 });
        }
    }
    if this.last != () { let c = cell(this.last.row, this.last.col); frame(c.x, c.y, c.w, c.h, 0.01, 0.007, "glow"); }
    if !this.over && !this.computers() {
        for step in moves("flip", this.board, this.turn) { let c = cell(step.row, step.col); let g = 1.0 + 0.06 * wave(2.4, (step.row + step.col) * 0.5); goo(#{ x: c.x + c.w * (0.5 - 0.28 * g), y: c.y + c.h * (0.8 - 0.58 * g), w: c.w * 0.56 * g, h: c.h * 0.58 * g, color: "ghost" + this.turn, eyes: if this.turn == 1 { "round" } else { "slits" }, loose: 0 }); }
    }
    // What the place under a finger would turn over
    let at = if this.over || demo() || this.computers() { () } else { aimed() };
    if at != () && moves("flip", this.board, this.turn).some(|step| step.row == at.row && step.col == at.col) {
        let then = play_move("flip", this.board, #{ row: at.row, col: at.col }, this.turn);
        for row in 0..8 { for col in 0..8 { if this.board[row][col] != 0 && this.board[row][col] != then[row][col] { let c = cell(row, col); ring(c.x + c.w * 0.03, c.y + c.h * 0.03, c.w * 0.94, c.h * 0.94, 0.011, side_look(this.turn).color); } } }
        let c = cell(at.row, at.col); frame(c.x, c.y, c.w, c.h, 0.01, 0.01, "glow");
    }
    if demo() && this.aim != () {
        let c = cell(this.aim.row, this.aim.col);
        ring(c.x, c.y, c.w, c.h, 0.014, "#ffd97a");
        side_piece(this.turn, #{ name: "aim", x: c.x + c.w * 0.12, y: c.y + c.h * (0.04 - 0.04 * wave(2.4, 0)), w: c.w * 0.76, h: c.h * 0.76, mood: "happy", loose: 0 });
    }
    this.demo_banner();
}

/* ---- A demo: the computer plays both sides, match after match, you against the King of Gloom ---- */

fn rival() { let n = if demo() { 2 } else { level().rival }; if n == () { () } else { content("rivals")[n] } }
fn computers() { !demo() && level().ahead > 0 && this.turn == 2 }
fn whose_turn() {
    if demo() { return if this.turn == 1 { side_name(1) + "'s turn" } else { side_name(2) + " is thinking" }; }
    if this.computers() { side_name(2) + " is thinking" } else if level().ahead > 0 { "Your turn" } else { side_name(this.turn) + "'s turn" }
}

// A match from the start, whatever was on the board before
fn demo_new() {
    let games = this.demo_games ?? -1;
    let fresh = start(());
    for key in fresh.keys() { this[key] = fresh[key]; }
    this.demo_games = games + 1;
    this.aim = (); this.thought = (); this.demo_t = 0.0; this.cheered = false; this.quiet = 0;
}

// Thinks a moment, shows the move for a second, and makes it. A finished match stays in sight before the next one
fn demo_moves(seconds) {
    this.demo_t += seconds;
    if this.over {
        if !this.cheered { this.cheered = true; fireworks(["#ffc928", side_look(if this.won == 2 { 2 } else { 1 }).color, "#ffffff"], 0.45); }
        if this.demo_t > 4.5 { this.demo_new(); }
    } else if this.aim == () {
        // (One move a frame, so none of them waits)
        if this.thought == () || !this.thought.done { this.thought = weigh_moves("flip", this.board, this.turn, 5, this.thought); }
        if this.demo_t > 0.35 && this.thought.done {
            this.aim = this.thought.best;
            this.thought = ();
            this.demo_t = 0.0;
            sound("place");
        }
    } else if this.demo_t > 1.05 {
        let step = this.aim;
        this.aim = ();
        this.demo_t = 0.0;
        this.play(step);
    }
}

fn demo_banner() {
    if !demo() || !this.over || (this.demo_t ?? 0.0) < 0.8 { return; }
    let words = if this.won == 0 { "A draw!" } else { side_does(this.won, "win!", "wins!") };
    rect(0.08, 0.66, 0.84, 0.15, 0.06, "#181d4ae8");
    text(words, 0.5, 0.737, fits(words, 0.76, 0.08), "#ffffff");
}
