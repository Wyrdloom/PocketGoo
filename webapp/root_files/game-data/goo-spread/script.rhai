// Goo Spread: grow beside your goo, or leap two cells. Goo beside where you land joins your side. Player 1
// is you, and 2 a rival, who talks (shared/rivals), or a friend. `place` is which of the content's `places` it's played in, and 3 on the board is a stone.

fn side_name(player) { side_look(player).who }

fn start(puzzle) {
    let board = table(7, 7, 0);
    board[6][0] = 1; board[0][6] = 1; board[0][0] = 2; board[6][6] = 2;
    #{ board: board, turn: 1, wait: 0.0, from: (), last: (), slide: 0.0, says: "", over: false, won: 0, met: false, quip: "", quip_left: 0.0, place: 0 }
}

/* ---- Places to play in, chosen before the first move ---- */

fn can_choose() { !demo() && this.last == () && this.from == () && !this.over }
// Stones where the place has them, and nothing else is there
fn lay_stones(n) {
    this.place = n;
    let rows = content("places")[n].rows;
    for row in 0..7 { for col in 0..7 { let at = this.board[row][col]; if at == 0 || at == 3 { this.board[row][col] = if rows[row].sub_string(col, 1) == "#" { 3 } else { 0 }; } } }
}
fn place_box() { let c = cell(3, 1); let d = cell(3, 5); #{ id: "place", x: c.x, y: c.y + 0.015, w: d.x + d.w - c.x, h: c.h - 0.03, label: "Board: " + content("places")[this.place ?? 0].name + ". Press for another" } }
fn spots() { if this.can_choose() { [this.place_box()] } else { [] } }
fn on_spot(id) {
    if id != "place" || !this.can_choose() { return false; }
    this.lay_stones(((this.place ?? 0) + 1) % content("places").len());
    sound("place");
    true
}
fn on_key(key) { if key == "b" { this.on_spot("place") } else { false } }

fn on_tap(row, col) { this.choose_move("spread", row, col) }

fn on_frame(seconds) {
    if demo() && this.demo_games == () { this.demo_new(); }
    let talks = this.rival_frame(seconds);
    if this.slide > 0.0 { this.slide = max(this.slide - seconds * 5.0, 0.0); return true; }
    if demo() { this.demo_moves(seconds); return true; }
    this.computer_plays("spread", seconds) || talks
}

fn play(step) {
    let theirs = this.side_count(3 - this.turn);
    this.board = play_move("spread", this.board, step, this.turn);
    let took = theirs - this.side_count(3 - this.turn);
    sound("take");
    if took > 0 { let c = cell(step.row, step.col); let color = side_look(this.turn).color; burst(c.x + c.w / 2.0, c.y + c.h / 2.0, color, 6 + took * 4); rise("+" + took, c.x + c.w / 2.0, c.y, 0.05 + took * 0.006, "light"); }
    if took > 2 { sound("careful"); this.rival_says(if this.turn == 2 { "good" } else { "ouch" }); }
    this.last = step;
    this.slide = 1.0;
    this.from = ();
    this.wait = 0.5;
    this.says = "";
    this.turn = 3 - this.turn;
    if moves("spread", this.board, this.turn).len() == 0 {
        if moves("spread", this.board, 3 - this.turn).len() == 0 { this.ends(); return; }
        this.says = side_name(this.turn) + " had no move. ";
        this.turn = 3 - this.turn;
        // With one side gone, nothing can change who has won.
        if this.side_count(3 - this.turn) == 0 { this.ends(); }
    }
}

fn ends() {
    this.over = true;
    this.won = this.side_ahead();
    this.rival_says(if this.won == 2 { "win" } else { "lose" });
    sound(if this.won == 2 && rival() != () { "lose" } else { "win" });
}

fn finished() { if demo() { return false; } if !this.over || this.slide > 0.0 { false } else { this.sides_end() } }

fn told() { if this.over { if this.won == 0 { "A draw" } else { side_does(this.won, "win!", "wins!") } } else { this.says + this.whose_turn() } }
fn status() { this.sides_told() }

fn describe(row, col) { switch this.board[row][col] { 0 => "Empty", 3 => "A stone", 1 => side_name(1), _ => side_name(2) } }

fn draw() {
    let won = this.side_ahead();
    this.draw_rivals(0.02, this.told(), [this.side_count(1), this.side_count(2)]);
    if this.from != () { let c = cell(this.from.row, this.from.col); plain_rect(c.x, c.y, c.w, c.h, "glow"); }
    for row in 0..7 {
        for col in 0..7 {
            let piece = this.board[row][col];
            if piece == 0 { continue; }
            let c = cell(row, col);
            if piece == 3 { let g = 0.86 * grow("stone" + row + "-" + col); let w = c.w * g; let x = c.x + (c.w - w) / 2.0; let y = c.y + (c.h - w) / 2.0; rect(x, y, w, w, w * 0.34, "stone"); rect(x + w * 0.16, y + w * 0.12, w * 0.6, w * 0.48, w * 0.22, "stone2"); continue; }
            let x = c.x;
            let y = c.y;
            if this.slide > 0.0 && this.last.row == row && this.last.col == col {
                let a = cell(this.last.from.row, this.last.from.col);
                x += (a.x - x) * this.slide;
                y += (a.y - y) * this.slide;
            }
            let g = 0.84 * grow("" + row + "-" + col + "-" + piece);
            let mood = if won > 0 { if won == piece { "joy" } else { "sad" } } else if this.from != () && this.from.row == row && this.from.col == col { "surprised" } else { "" };
            side_piece(piece, #{ name: "p" + row + "-" + col, x: x + c.w * (1.0 - g) / 2, y: y + c.h * (1.0 - g) / 2, w: c.w * g, h: c.h * g, mood: mood });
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
    if this.can_choose() {
        let b = this.place_box(); let name = content("places")[this.place ?? 0].name;
        draw_button(b, name, "tool", true);
        plain_sign("arrow", b.x + b.w - 0.09, b.y + b.h / 2.0 - 0.02, 0.05, 0.04, "light");
    }
    if demo() && this.aim != () { let c = cell(this.aim.row, this.aim.col); ring(c.x, c.y, c.w, c.h, 0.014, "#ffd97a"); }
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
    this.lay_stones(this.demo_games % content("places").len());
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
        if this.thought == () || !this.thought.done { this.thought = weigh_moves("spread", this.board, this.turn, 3, this.thought); }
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
        // (Blobs could leap to and fro for ever, so a match where nothing changes is counted up)
        let was = this.side_count(1) * 100 + this.side_count(2);
        this.play(step);
        this.quiet = if was == this.side_count(1) * 100 + this.side_count(2) { this.quiet + 1 } else { 0 };
        if !this.over && this.quiet >= 12 { this.ends(); }
    }
}

fn demo_banner() {
    if !demo() || !this.over || (this.demo_t ?? 0.0) < 0.8 { return; }
    let words = if this.won == 0 { "A draw!" } else { side_does(this.won, "win!", "wins!") };
    rect(0.08, 0.66, 0.84, 0.15, 0.06, "#181d4ae8");
    text(words, 0.5, 0.737, fits(words, 0.76, 0.08), "#ffffff");
}
