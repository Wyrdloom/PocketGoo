// Four in a Line: drop pieces into columns. Player 1 is you, and 2 is a rival, who talks
// (shared/rivals), or a friend. `near` has the cells of a three that could be finished next.

fn side_name(player) { side_look(player).who }

fn start(puzzle) { #{ board: table(6, 7, 0), turn: 1, wait: 0.0, line: [], near: [], fall: (), over: false, won: 0, met: false, quip: "", quip_left: 0.0 } }

fn drop(col) {
    let options = moves("line", this.board, this.turn).filter(|m| m.col == col);
    if options.len() == 0 { return false; }
    let stops = (this.near ?? []).len() > 0;
    this.board = play_move("line", this.board, options[0], this.turn);
    this.fall = #{ row: options[0].row, col: col, y: -1.0, speed: 0.0 };
    sound("place");
    this.line = winning_line(this.board, 4);
    this.over = this.line.len() > 0 || moves("line", this.board, 1).len() == 0;
    if this.over {
        this.near = [];
        this.won = if this.line.len() > 0 { this.turn } else { 0 };
        this.rival_says(if this.won == 2 { "win" } else { "lose" });
        return true;
    }
    this.near = threes(this.board, this.turn);
    if this.near.len() > 0 { sound("careful"); if this.turn == 2 { this.rival_says("good"); } }
    else if stops && this.turn == 1 { this.rival_says("ouch"); }
    this.turn = 3 - this.turn;
    this.wait = 0.5;
    true
}

// The cells of a side's threes that its next goo would finish
fn threes(board, side) {
    for step in moves("line", board, side) {
        let then = play_move("line", board, step, side);
        let line = winning_line(then, 4);
        if line.len() > 0 { return line.filter(|at| board[at.row][at.col] == side); }
    }
    []
}

fn on_tap(row, col) { if this.computers() || this.over { false } else { this.drop(col) } }

fn on_key(key) {
    if this.computers() || !["1", "2", "3", "4", "5", "6", "7"].contains(key) { return false; }
    this.drop(parse_int(key) - 1)
}

fn on_frame(seconds) {
    if demo() && this.demo_games == () { this.demo_new(); }
    let talks = this.rival_frame(seconds);
    if this.fall != () {
        this.fall.speed += seconds * 60.0;
        this.fall.y += this.fall.speed * seconds;
        if this.fall.y >= this.fall.row {
            // It bounces once or twice before it settles.
            this.fall.y = this.fall.row;
            if this.fall.speed > 5.0 { this.fall.speed *= -0.28; } else {
                this.fall = ();
                if this.over { sound(if this.won == 2 && rival() != () { "lose" } else { "win" }); for at in this.line { let c = cell(at.row, at.col); burst(c.x + c.w / 2.0, c.y + c.h / 2.0, side_look(this.won).color, 9); } }
            }
        }
        return true;
    }
    if demo() { this.demo_moves(seconds); return true; }
    if this.over || !this.computers() { return talks; }
    this.wait -= seconds;
    this.computer_thinks("line");
    if this.wait <= 0.0 && this.thought.done {
        let best = this.thought.best; this.thought = ();
        this.drop(best.col);
    }
    true
}

fn finished() {
    if demo() { return false; }
    if !this.over || this.fall != () { return false; }
    if this.line.len() == 0 { return "A draw. The board is full."; }
    if level().ahead > 0 && this.turn == 2 { side_name(2) + " made four in a line." } else { #{ won: true, text: side_name(this.turn) + (if level().ahead > 0 { " win!" } else { " wins!" }) } }
}

fn told() {
    if this.over { return if this.fall != () { "" } else if this.won == 0 { "A draw" } else { "Four in a line!" }; }
    this.whose_turn() + (if (this.near ?? []).len() > 0 && !demo() && !this.computers() { ". Stop the three!" } else { "" })
}
fn status() { if this.over { "" } else { this.told() } }

fn describe(row, col) { switch this.board[row][col] { 0 => "Empty", 1 => side_name(1), _ => side_name(2) } }

fn draw() {
    this.draw_rivals(0.02, this.told(), ["", ""]);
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
            let hot = !this.over && (this.near ?? []).contains(#{ row: row, col: col });
            let mood = if falls { "surprised" } else if hot { "joy" } else if this.fall == () && this.line.len() > 0 { if piece == this.turn { "joy" } else { "sad" } } else { "" };
            side_piece(piece, #{ name: "p" + row + "-" + col, x: c.x + size * 0.1, y: y + size * 0.1, w: size * 0.8, h: size * 0.8, mood: mood, foot: 0 });
        }
    }
    if this.fall == () { for at in this.line { let c = cell(at.row, at.col); let g = grow("line"); ring(c.x + size * (0.5 - 0.46 * g), c.y + size * (0.5 - 0.46 * g), size * 0.92 * g, size * 0.92 * g, 0.014, "glow"); } }
    // In a demo, the goo held over the column it's about to drop into
    if demo() && this.aim != () {
        let c = cell(this.aim.row, this.aim.col);
        ring(c.x + size * 0.06, c.y + size * 0.06, size * 0.88, size * 0.88, 0.014, "#ffd97a");
        side_piece(this.turn, #{ name: "aim", x: glide("aim", c.x) + size * 0.1, y: cell(0, 0).y - size * 0.45, w: size * 0.8, h: size * 0.8, mood: "happy", foot: 0 });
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
        if this.thought == () || !this.thought.done { this.thought = weigh_moves("line", this.board, this.turn, 6, this.thought); }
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
        this.drop(step.col);
    }
}

fn demo_banner() {
    if !demo() || !this.over || (this.demo_t ?? 0.0) < 0.8 { return; }
    let words = if this.won == 0 { "A draw!" } else { side_does(this.won, "win!", "wins!") };
    rect(0.08, 0.66, 0.84, 0.15, 0.06, "#181d4ae8");
    text(words, 0.5, 0.737, fits(words, 0.76, 0.08), "#ffffff");
}
