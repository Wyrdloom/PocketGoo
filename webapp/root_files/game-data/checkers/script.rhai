// Checkers: move on the diagonals and jump the other side's pieces. Player 1 is you, moving up.
// `quiet` counts the turns in a row where a king only moved. `from` is the piece chosen, and `last` the turn just played. Side 2 is a rival, who talks (shared/rivals), or a friend.

fn side_name(player) { side_look(player).who }

fn start(puzzle) {
    let board = table(8, 8, 0);
    for row in 0..8 { for col in 0..8 { if (row + col) % 2 == 1 { if row < 3 { board[row][col] = 2; } if row > 4 { board[row][col] = 1; } } } }
    #{ board: board, turn: 1, wait: 0.0, from: (), last: (), slide: 0.0, over: false, won: 0, met: false, quip: "", quip_left: 0.0, quiet: 0 }
}

fn on_tap(row, col) { this.choose_move("checkers", row, col) }

fn on_frame(seconds) {
    if demo() && this.demo_games == () { this.demo_new(); }
    let talks = this.rival_frame(seconds);
    if this.slide > 0.0 { this.slide = max(this.slide - seconds * 5.0, 0.0); return true; }
    if demo() { this.demo_moves(seconds); return true; }
    this.computer_plays("checkers", seconds) || talks
}

fn play(step) {
    let was = this.board[step.from.row][step.from.col];
    this.board = play_move("checkers", this.board, step, this.turn);
    let took = if abs(step.from.row - step.path[0].row) > 1 { step.path.len() } else { 0 };
    if took > 1 { let c = cell(step.row, step.col); rise(if took == 2 { "Double!" } else { "" + took + " at once!" }, c.x + c.w / 2.0, c.y, 0.07, "light"); sound("careful"); }
    let crowned = this.board[step.row][step.col] > 2 && was < 3;
    if crowned { let c = cell(step.row, step.col); burst(c.x + c.w / 2.0, c.y + c.h / 2.0, "gold", 24); }
    if this.turn == 2 { if crowned { this.rival_says("king"); } else if took > 0 && (took > 1 || random(3) == 0) { this.rival_says("good"); } } else if took > 1 || (took > 0 && random(3) == 0) { this.rival_says("ouch"); }
    sound(if abs(step.from.row - step.path[0].row) > 1 { "take" } else { "place" });
    // What was jumped over bursts.
    let at = step.from;
    for to in step.path {
        if abs(to.row - at.row) > 1 { let c = cell((at.row + to.row) / 2, (at.col + to.col) / 2); burst(c.x + c.w / 2, c.y + c.h / 2, side_look(3 - this.turn).color, 14); }
        at = to;
    }
    this.quiet = if was > 2 && took == 0 { (this.quiet ?? 0) + 1 } else { 0 };
    this.last = step;
    this.slide = 1.0;
    this.from = ();
    this.wait = 0.5;
    this.turn = 3 - this.turn;
    this.over = moves("checkers", this.board, this.turn).len() == 0;
    if this.over { this.won = 3 - this.turn; this.rival_says(if this.won == 2 { "win" } else { "lose" }); sound(if this.won == 2 && rival() != () { "lose" } else { "win" }); }
}

fn finished() {
    if demo() { return false; }
    if !this.over || this.slide > 0.0 { return false; }
    if this.won == 0 { return "A draw. Good game!"; }
    let won = 3 - this.turn;
    #{ won: won == 1 || level().ahead == 0, text: side_name(won) + (if won == 1 && level().ahead > 0 { " win!" } else { " wins!" }) }
}

// Kings that only chase each other could go on for ever, so either side may call it a draw after ten moves each
fn can_draw() { !demo() && !this.over && !this.computers() && this.slide <= 0.0 && (this.quiet ?? 0) >= 20 }
fn draw_spot() { #{ id: "draw", x: 0.02, y: 0.01, w: 0.96, h: 0.096, label: "Call it a draw", key: "d" } }
fn spots() { if this.can_draw() { [draw_spot()] } else { [] } }
fn on_spot(id) {
    if !this.can_draw() { return false; }
    this.over = true; this.won = 0; this.from = ();
    sound("careful");
    true
}

fn left(side) { let sum = 0; for row in this.board { for piece in row { if piece > 0 && 2 - piece % 2 == side { sum += 1; } } } sum }
fn status() { if this.over { "" } else { this.told() } }
fn told() {
    if this.over { return if this.won == 0 { "A draw" } else { side_does(this.won, "win!", "wins!") }; }
    let options = moves("checkers", this.board, this.turn);
    this.whose_turn() + (if !demo() && !this.computers() && options.len() > 0 && abs(options[0].from.row - options[0].path[0].row) > 1 { ". You have to jump" } else { "" })
}

fn describe(row, col) { switch this.board[row][col] { 0 => "Empty", 1 => side_name(1), 2 => side_name(2), 3 => side_name(1) + ", king", _ => side_name(2) + ", king" } }

// How a side feels: glad when it won, sad when it lost.
fn mood_of(side) { if !this.over || this.won == 0 { "" } else if this.won == side { "joy" } else { "sad" } }

fn draw() {
    this.draw_rivals(0.02, this.told(), [this.left(1), this.left(2)]);
    if this.can_draw() { draw_button(draw_spot(), "Call it a draw", paint("tool"), true); }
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
            let look = #{ name: "p" + row + "-" + col, x: x + c.w * 0.07, y: y + c.h * 0.08, w: c.w * 0.86, h: c.h * 0.82, mood: mood };
            if piece > 2 { let who = side_look(if mine { 1 } else { 2 }); look.color = who.color; look.eyes = who.eyes; goo(look); } else { side_piece(if mine { 1 } else { 2 }, look); }
            if piece > 2 { let g = grow("crown" + row + "-" + col); picture("crown", x + c.w * (0.5 - 0.25 * g), y - c.h * 0.04, c.w * 0.5 * g, c.h * 0.34 * g); }
        }
    }
    if this.from != () {
        for step in options { if step.from == this.from { let c = cell(step.row, step.col); let g = 1.0 + 0.06 * wave(2.4, (step.row + step.col) * 0.5); ring(c.x + c.w * 0.08, c.y + c.h * 0.08, c.w * 0.84, c.h * 0.84, 0.008, "glow"); goo(#{ x: c.x + c.w * (0.5 - 0.29 * g), y: c.y + c.h * (0.8 - 0.6 * g), w: c.w * 0.58 * g, h: c.h * 0.6 * g, color: "ghost" + this.turn, eyes: if this.turn == 1 { "round" } else { "slits" }, loose: 0 }); } }
    }
    if demo() && this.aim != () { let c = cell(this.aim.row, this.aim.col); ring(c.x, c.y, c.w, c.h, 0.014, "light"); }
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
        if this.thought == () || !this.thought.done { this.thought = weigh_moves("checkers", this.board, this.turn, 7, this.thought); }
        if this.demo_t > 0.35 && this.thought.done {
            this.aim = this.thought.best;
            this.thought = ();
            this.from = this.aim.from;
            this.demo_t = 0.0;
            sound("place");
        }
    } else if this.demo_t > 1.05 {
        let step = this.aim;
        this.aim = ();
        this.demo_t = 0.0;
        // (Two kings could chase each other for ever, so a match with nothing happening goes to whoever has more)
        let quiet = if this.board[step.from.row][step.from.col] > 2 && abs(step.from.row - step.path[0].row) < 2 { this.quiet + 1 } else { 0 };
        this.play(step);
        this.quiet = quiet;
        if !this.over && quiet >= 24 {
            let by = this.left(1) - this.left(2);
            this.over = true;
            this.won = if by > 0 { 1 } else if by < 0 { 2 } else { 0 };
            this.rival_says(if this.won == 2 { "win" } else { "lose" });
            sound("win");
        }
    }
}

fn demo_banner() {
    if !demo() || !this.over || (this.demo_t ?? 0.0) < 0.8 { return; }
    let words = if this.won == 0 { "A draw!" } else { side_does(this.won, "win!", "wins!") };
    rect(0.08, 0.66, 0.84, 0.15, 0.06, "#181d4ae8");
    text(words, 0.5, 0.737, fits(words, 0.76, 0.08), "#ffffff");
}
