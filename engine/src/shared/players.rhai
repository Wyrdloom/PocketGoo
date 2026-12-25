/* ---- Two sides: you and the computer, or two people at one screen ---- */
// Player 1 is you. The level's `ahead` is how many moves the computer looks ahead, and 0 for two people. The state has
// `board`, `turn`, `over`, and `wait`, the seconds the computer still thinks. The game's own play(step) makes a move.
// A game whose levels have a `rival` (rivals.rhai) gives side_name a function of its own: side_look(player).who

// Whether the computer plays the side whose turn it is
fn computers() { level().ahead > 0 && this.turn == 2 }
fn side_name(player) { if level().ahead > 0 { if player == 1 { "You" } else { "The computer" } } else if player == 1 { "Red" } else { "Blue" } }
fn whose_turn() { if this.computers() { side_name(2) + " is thinking" } else if level().ahead > 0 { "Your turn" } else { side_name(this.turn) + "'s turn" } }

// For on_tap where a piece is chosen first and then where it goes: `from` is the chosen one, and `rules` as in moves()
fn choose_move(rules, row, col) {
    if this.computers() || this.over { return false; }
    let options = moves(rules, this.board, this.turn);
    if this.from != () { for step in options { if step.from == this.from && step.row == row && step.col == col { this.play(step); return true; } } }
    let here = #{ row: row, col: col };
    this.from = if this.from != here && options.some(|step| step.from == here) { here } else { () };
    if this.from != () { sound("place"); }
    "keep"
}

// For on_frame, once nothing moves: the computer takes its turn when it has thought
fn computer_plays(rules, seconds) {
    if this.over || !this.computers() { return false; }
    this.wait -= seconds;
    this.computer_thinks(rules);
    if this.wait <= 0.0 && this.thought.done { let step = this.thought.best; this.thought = (); this.play(step); }
    true
}

// One move a frame, or a few when there are many, so no frame waits for all of them. `thought.done` once it has looked at each, and `thought.best` is its move
fn computer_thinks(rules) {
    let some = if this.thought == () { 1 } else { 1 + this.thought.left.len() / 10 };
    for i in 0..some { if this.thought == () || !this.thought.done { this.thought = weigh_moves(rules, this.board, this.turn, level().ahead, this.thought); } }
}

// For games won by the most pieces: how many a side has, which side is ahead at the end (0 before it, and for a draw),
// how it ended, and what to say meanwhile, where `says` may have words of the game's own to go first
fn side_count(player) { let sum = 0; for row in this.board { for piece in row { if piece == player { sum += 1; } } } sum }
fn side_ahead() { if !this.over { return 0; } let by = this.side_count(1) - this.side_count(2); if by > 0 { 1 } else if by < 0 { 2 } else { 0 } }
fn sides_end() {
    let a = this.side_count(1);
    let b = this.side_count(2);
    if a == b { return "A draw, " + a + " all."; }
    #{ won: a > b || level().ahead == 0, text: side_name(if a > b { 1 } else { 2 }) + (if a > b && level().ahead > 0 { " win, " } else { " wins, " }) + max(a, b) + " to " + min(a, b) + "." }
}
fn sides_told() { let turn = this.says + (if this.over { "" } else { this.whose_turn() }); (if turn == "" { "" } else { turn + ". " }) + side_name(1) + " " + this.side_count(1) + ", " + (if level().ahead > 0 && side_name(2) == "The computer" { "the computer" } else { side_name(2) }) + " " + this.side_count(2) }
