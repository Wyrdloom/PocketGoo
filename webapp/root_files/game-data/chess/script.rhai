// Chess: every rule, six goos to play against, two friends at one screen, and puzzles that win in two moves.
// `screen` is "home", "meet" (about to play somebody), "play", or "look" (back over a finished game), and `mode` who plays:
// "foe", "two", "today", or "more" (the last two are puzzles). A game is where it began (`first`, or "" for the usual
// place) and its moves as text, such as "e2e4 e7e5"; the engine's chess() works out all the rest from those, kept in `now`.
// Side 1 is gold, which goes first, and side 2 plum. `mine` is the player's side.

fn theme() { #{ button: "go", star: "sun", shade: "deep" } }

fn start(puzzle) {
    #{ screen: "home", mode: "foe", foe: 1, mine: 1, first: "", moves: "", now: (), games: #{}, record: #{}, turning: true, plum_up: false, flat: false, flats: (),
       from: "", asks: "", slide: 0.0, wait: 0.0, thought: 0.0, slice: 3000, hinting: false, hinted: (), says: "", over: false, held: (),
       puzzle: 0, tries: 0, helped: 0, solved: false, back_in: 0.0, today_done: [-1, 0], solved_list: [], next_puzzle: 0,
       judged: (), judging: false, view: 0, point: -1, places: [], placed: "", men: [], stirred: 0.0, dropped: false, diary: new_diary(), told: [], talk: [], time: 0.0 }
}

/* ---- Who plays ---- */

fn foe_now() { content("foes")[this.foe - 1] }
fn is_puzzle() { this.mode == "today" || this.mode == "more" }
// Whether the engine plays the side whose turn it is
fn foes_turn() { this.now.end == "" && this.mode != "two" && this.now.turn != this.mine }
// Which side sits at the bottom
fn low_side() { if this.mode == "two" { if this.plum_up { 2 } else { 1 } } else { this.mine } }
fn key_of_game() { if this.mode == "two" { "two" } else { "g" + this.foe } }

fn begin(mine) {
    this.first = ""; this.moves = ""; this.mine = mine; this.plum_up = false;
    this.open_table();
    if this.mode == "foe" { this.says = this.foe_now().hello; }
}
// Shows the game as its moves stand, with nothing chosen
fn open_table() {
    this.screen = "play";
    this.from = ""; this.asks = ""; this.slide = 0.0; this.wait = 0.7; this.thought = 0.0; this.hinting = false; this.hinted = ();
    this.says = ""; this.back_in = 0.0; this.judged = (); this.judging = false; this.point = -1;
    // (A puzzle that was solved would otherwise end the next game before it began)
    this.solved = false;
    this.refresh();
    this.over = this.now.end != "";
}
fn refresh() { this.now = chess(this.first, this.moves); this.squares = (); this.set_men(); }
// What drawing asks of each piece, worked out once a move: its name, shape, square, place, side, and whether it's the king
// whose turn it is
fn set_men() {
    this.men = [];
    for m in this.now.men {
        let side = side_of(m[1]);
        let kind = m[1].to_upper();
        this.men.push(["m" + m[0], kind + side, square_at(m[2], m[3]), m[2] - 3.5, 3.5 - m[3], side, kind == "K" && side == this.now.turn, m[2], m[3]]);
    }
    this.stirred = this.time;
}
fn go_home() {
    this.keep_game();
    this.screen = "home"; this.squares = ();
}
// A game that isn't over can be gone back to from the first screen
fn keep_game() {
    if this.is_puzzle() || this.now == () { return; }
    let key = this.key_of_game();
    if this.over || this.moves == "" { this.games.remove(key); } else { this.games[key] = #{ moves: this.moves, mine: this.mine }; }
}
fn go_on_with(key) {
    let g = this.games[key];
    this.first = ""; this.moves = g.moves; this.mine = g.mine;
    this.open_table();
    if this.mode == "two" { this.plum_up = this.turning && this.now.turn == 2; }
}

/* ---- Moves ---- */

fn all_moves() { if this.moves == "" { [] } else { this.moves.split(" ") } }
fn joined(list) { let all = ""; for m in list { all += if all == "" { m } else { " " + m }; } all }
fn col_of(square) { "abcdefgh".index_of(square.sub_string(0, 1)) }
fn row_of(square) { parse_int(square.sub_string(1, 1)) - 1 }
fn square_at(col, row) { "abcdefgh".sub_string(col, 1) + (row + 1) }
fn man_at(now, square) { let col = col_of(square); let row = row_of(square); for m in now.men { if m[2] == col && m[3] == row { return m; } } () }
fn side_of(letter) { if letter == letter.to_upper() { 1 } else { 2 } }
fn man_name(letter) { switch letter.to_upper() { "P" => "pawn", "N" => "knight", "B" => "bishop", "R" => "rook", "Q" => "queen", _ => "king" } }
fn side_word(side) { if side == 1 { "Gold" } else { "Plum" } }
// A move in words, such as "knight to f3", from the position before it
fn step_words(now, step) {
    let from = step.sub_string(0, 2);
    let to = step.sub_string(2, 2);
    let m = man_at(now, from);
    let name = man_name(m[1]);
    if name == "king" && abs(col_of(from) - col_of(to)) == 2 { return "castles"; }
    let takes = man_at(now, to) != () || (name == "pawn" && col_of(from) != col_of(to));
    name + (if takes { " takes on " } else { " to " }) + to + (if step.len() > 4 { ", now a " + man_name(step.sub_string(4, 1)) } else { "" })
}

fn play(step) {
    let who = this.now.turn;
    this.moves += (if this.moves == "" { "" } else { " " }) + step;
    this.refresh();
    this.from = ""; this.asks = ""; this.hinted = (); this.hinting = false; this.says = "";
    this.slide = 1.0; this.wait = 0.45; this.thought = 0.0;
    sound(if this.now.takes { "take" } else { "place" });
}

// Once the piece that moved has landed
fn landed() {
    let end = this.now.end;
    if this.is_puzzle() { this.puzzle_landed(); return; }
    if end != "" { this.finish(); return; }
    if this.now.check { sound("check"); }
    if this.mode == "two" { if this.turning { this.plum_up = this.now.turn == 2; this.squares = (); } return; }
    let f = this.foe_now();
    let mine = this.now.turn != this.mine;
    // (They say something now and then, and always when it matters)
    if this.now.takes && !mine { this.says = pick(f.takes); } else if this.now.check && !mine { this.says = pick(f.checks); } else if this.now.takes && random(2) == 0 { this.says = pick(f.lost); }
}

fn finish() {
    this.over = true;
    let end = this.now.end;
    let won = if end == "mate" { 3 - this.now.turn } else { 0 };
    if this.mode == "foe" {
        let key = "g" + this.foe;
        let r = this.record[key] ?? [0, 0, 0];
        r[if won == 0 { 2 } else if won == this.mine { 0 } else { 1 }] += 1;
        this.record[key] = r;
        let f = this.foe_now();
        this.says = if won == 0 { f.drew } else if won == this.mine { f.beaten } else { f.won };
        if won == this.mine && this.foe == 6 { this.tell("champion"); }
    }
    if won == 0 { sound("drew"); } else if won == this.mine || this.mode == "two" { sound("won"); fireworks(["gold", "plumtrim", "sun"], 0.5); } else { sound("lost"); }
}
fn end_title() {
    if this.now.end != "mate" { return "A draw"; }
    let won = 3 - this.now.turn;
    if this.mode == "two" || demo() && won == this.mine { side_word(won) + " wins!" } else if won == this.mine { "You win!" } else { this.foe_now().who + " wins" }
}
fn end_why() {
    let side = side_word(this.now.turn);
    switch this.now.end {
        "mate" => side + "'s king is caught. That's checkmate.",
        "stalemate" => side + " can't move and isn't in check. That's a stalemate.",
        "three" => "The same position came up three times.",
        "fifty" => "Nobody took a piece or moved a pawn for 50 moves.",
        _ => "Nobody has enough pieces left to win."
    }
}

fn can_undo() {
    if this.is_puzzle() || this.moves == "" || this.slide > 0.0 { return false; }
    // (The first move of a game may be the other side's)
    this.mode == "two" || this.all_moves().len() > if this.mine == 2 { 1 } else { 0 }
}
// Takes back a move, and against the computer its answer too, so it's the player's turn again
fn undo_move() {
    if !this.can_undo() { return false; }
    let list = this.all_moves();
    list.pop();
    if this.mode == "foe" && list.len() % 2 != this.mine - 1 { list.pop(); }
    this.moves = joined(list);
    this.refresh();
    this.over = false; this.from = ""; this.asks = ""; this.hinted = (); this.hinting = false; this.wait = 0.5; this.thought = 0.0;
    this.says = if this.mode == "foe" { this.foe_now().again } else { "" };
    if this.mode == "two" { this.plum_up = this.turning && this.now.turn == 2; }
    sound("undo");
    true
}

fn ask_hint() {
    if this.over || this.solved || this.slide > 0.0 || this.back_in > 0.0 || this.foes_turn() { return false; }
    if this.is_puzzle() {
        // First who moves, then where
        this.helped = min(this.helped + 1, 2);
        let step = this.puzzle_step();
        this.hinted = if this.helped == 1 { step.sub_string(0, 2) } else { step };
        this.says = if this.helped == 1 { "Start with the " + man_name(man_at(this.now, this.hinted)[1]) + "." } else { "Try " + step_words(this.now, step) + "." };
        this.from = ""; this.squares = ();
        sound("hint");
        return true;
    }
    if this.mode != "foe" || this.hinting { return false; }
    this.hinting = true; this.thought = 0.0;
    sound("tap");
    true
}

/* ---- Choosing ---- */

fn can_choose() { this.screen == "play" && !this.over && !this.solved && this.asks == "" && this.slide <= 0.0 && this.back_in <= 0.0 && (demo() || !this.foes_turn()) }
fn goes_from(square) { this.now.moves.filter(|m| m.sub_string(0, 2) == square) }

fn pick_square(square) {
    if !this.can_choose() { return false; }
    let m = man_at(this.now, square);
    if this.from != "" {
        let step = this.from + square;
        let ways = this.now.moves.filter(|m| m.sub_string(0, 4) == step);
        if ways.len() == 1 { this.play(ways[0]); return true; }
        if ways.len() > 1 { this.asks = this.from + square; this.squares = (); sound("tap"); return true; }
    }
    let was = this.from;
    this.from = "";
    this.squares = ();
    if m == () || side_of(m[1]) != this.now.turn || square == was { return true; }
    if this.goes_from(square).len() == 0 {
        this.says = if this.now.check { "Your king is in check. Get it safe first." } else { "The " + man_name(m[1]) + " has nowhere to go now." };
        sound("no");
        return true;
    }
    this.from = square;
    sound("lift");
    true
}

/* ---- Puzzles ---- */
// Each is a board and its first move, always gold's. Every one was checked: gold can't win in one move, and only that first
// move wins in two whatever plum does.

fn puzzle_text(kind, n) { for list in content(kind) { if n < list.len() { return list[n]; } n -= list.len(); } "" }
fn puzzles_in(kind) { let n = 0; for list in content(kind) { n += list.len(); } n }
fn puzzle_key() { puzzle_text(if this.mode == "today" { "days" } else { "more" }, this.puzzle).split(" ")[1] }
fn puzzle_step() { if this.all_moves().len() == 0 { this.puzzle_key() } else { chess_wins(this.first, this.moves, 1)[0] } }

fn open_puzzle(mode, n) {
    this.mode = mode; this.puzzle = n; this.mine = 1; this.tries = 0; this.helped = 0;
    this.first = puzzle_text(if mode == "today" { "days" } else { "more" }, n).split(" ")[0] + " w - - 0 1";
    this.moves = "";
    this.open_table();
    this.solved = false;
    this.says = "Gold moves, and wins in two. Can you see how?";
}
fn open_today() {
    this.open_puzzle("today", today() % puzzles_in("days"));
    if this.today_done[0] == today() { this.says = "You found this one today. Play it again if you like."; }
}
fn open_more() { this.open_puzzle("more", this.next_puzzle % puzzles_in("more")); }

fn puzzle_landed() {
    let n = this.all_moves().len();
    if this.now.end == "mate" { this.puzzle_solved(); return; }
    // (Plum is about to answer)
    if n % 2 == 0 { if this.back_in <= 0.0 { sound("near"); this.says = "Yes! Now finish it."; } return; }
    if this.now.end != "" { this.miss("That leaves plum nowhere to go, so it's a draw."); return; }
    if n == 1 && this.moves != this.puzzle_key() { this.puzzle_escape(); return; }
    if n == 3 { this.miss("So close! Plum still has a way out."); }
}
// Plum's answer that lasts: the one that leaves gold the fewest ways to win, so the finish has to be found
fn puzzle_answer() {
    let best = "";
    let least = 999;
    for m in this.now.moves { let ways = chess_wins(this.first, this.moves + " " + m, 1).len(); if ways < least { best = m; least = ways; } }
    best
}
fn puzzle_escape() {
    this.play(this.puzzle_answer());
    this.miss("Plum slips away like this. Try something else.");
}
fn miss(words) { this.tries += 1; this.says = words; this.back_in = 2.2; sound("no"); }
fn step_back() {
    let list = this.all_moves();
    // (The right first move stays)
    let stay = list.len() > 2 && list[0] == this.puzzle_key();
    this.moves = if stay { list[0] + " " + list[1] } else { "" };
    this.refresh();
    this.hinted = ();
    sound("undo");
}
fn puzzle_solved() {
    this.solved = true;
    let clean = this.tries == 0 && this.helped == 0;
    this.says = if clean { "Found it, first try!" } else { "That's it. Well done!" };
    sound("won"); fireworks(["gold", "plumtrim", "sun"], 0.5);
    if this.mode == "today" {
        if this.today_done[0] != today() { this.today_done = [today(), if clean { 2 } else { 1 }]; this.keep_day(today(), if clean { 2 } else { 1 }); }
    } else {
        if !this.solved_list.contains(this.puzzle) { this.solved_list.push(this.puzzle); }
        this.next_puzzle = this.puzzle + 1;
    }
}
fn today_over() { this.mode == "today" && this.solved && this.today_done[0] == today() }
// The way to it from anywhere, for the page
fn to_today() { this.go_home(); "today" }
fn share() {
    if this.mode != "today" || this.today_done[0] != today() { return ""; }
    "Pocket Goo Chess, " + date_of(today()).name + "\n" + (if this.today_done[1] == 2 { "Won in two moves on the first try ⭐" } else { "Won in two moves ✔️" }) + "\nStreak: " + this.streak_words()
}

/* ---- Looking back ---- */

fn look_back() { this.screen = "look"; this.judging = this.judged == (); this.thought = 0.0; this.view = this.all_moves().len(); this.hinted = (); this.from = ""; this.show_view(); }
fn show_view() { let list = this.all_moves(); this.now = chess(this.first, joined(list.extract(0, this.view))); this.squares = (); this.slide = 0.0; this.set_men(); }

// The move that changed the game the most: one that gave a lot away while the game was still open
fn find_point() {
    let best = 90;
    let won = if this.end_side == () { 0 } else { this.end_side };
    let at = -1;
    for i in 0..this.judged.len() {
        let j = this.judged[i];
        let side = i % 2 + 1;
        if j[0] <= best || j[2] < -250 || side == won { continue; }
        best = j[0]; at = i;
    }
    at
}
fn judge(seconds) {
    let found = chess_judge(this.first, this.moves, this.slice);
    this.pace(seconds);
    if found == () { return; }
    this.judged = found; this.judging = false;
    let last = chess(this.first, this.moves);
    this.end_side = if last.end == "mate" { 3 - last.turn } else { 0 };
    this.point = this.find_point();
    if this.point >= 0 { this.view = this.point; }
    this.show_view();
    sound("hint");
}
// What to say about the move being looked at, which is the next one from the board that's shown
fn view_words() {
    let list = this.all_moves();
    if this.judging { return ["Looking back over the game...", ""]; }
    if this.view >= list.len() { return if this.point < 0 { ["The end of the game", "It was close all the way, with no single turning point."] } else { ["The end of the game", ""] }; }
    let side = this.view % 2 + 1;
    let step = list[this.view];
    let who = if this.mode == "two" || demo() && side == this.mine { side_word(side) } else if side == this.mine { "You" } else { this.foe_now().who };
    let words = step_words(this.now, step);
    let did = "Move " + (this.view / 2 + 1) + ". " + who + ": " + words;
    let j = this.judged[this.view];
    let better = if j[1] != () && j[1] != step { step_words(this.now, j[1]) } else { "" };
    if this.view == this.point {
        let kind = if this.mode != "two" && side == this.mine { if demo() { side_word(side) + " was doing well until here. Better was " + better + "." } else { "You were doing well until here. Next time: " + better + "." } } else if this.mode != "two" { "A slip, and " + (if demo() { side_word(this.mine) } else { "you" }) + " made the most of it. Better was " + better + "." } else { "The game turned here. Better was " + better + "." };
        return ["Turning point! " + did, if better == "" { "The game turned here." } else { kind }];
    }
    [did, if better == "" { "The best move there." } else if j[0] < 40 { "A good move." } else { "Better was " + better + "." }]
}

/* ---- Time ---- */

// How many positions to look at each frame: as many as leave the picture smooth
fn pace(seconds) { this.slice = if seconds < 0.021 { min(this.slice * 11 / 10 + 1, 24000) } else if seconds > 0.028 { max(this.slice * 7 / 10, 1200) } else { this.slice }; }

fn mind_now() {
    let m = content("foes")[this.foe - 1].mind;
    // (The first moves of a game differ, so no two games go the same way)
    if this.all_moves().len() < 8 { m.loose = max(m.loose, 28); m.most = min(m.most, 60000); }
    m
}

fn on_frame(seconds) {
    if demo() { this.demo_frame(seconds); return true; }
    this.play_frame(seconds)
}

fn play_frame(seconds) {
    if this.talk_frame(seconds) { return true; }
    this.time += seconds;
    if this.screen == "home" { if !this.told.contains("start") && this.time > 0.3 { this.tell("start"); } return true; }
    if this.screen == "look" { if this.judging { this.judge(seconds); } return true; }
    if this.screen != "play" { return true; }
    if this.slide > 0.0 {
        this.slide -= seconds * 3.2;
        if this.slide <= 0.0 { this.slide = 0.0; this.dropped = false; this.squares = (); this.landed(); }
        return true;
    }
    if this.back_in > 0.0 { this.back_in -= seconds; if this.back_in <= 0.0 { this.step_back(); } return true; }
    if this.over || this.solved { return true; }
    if this.foes_turn() {
        this.wait -= seconds;
        if this.wait > 0.0 { return true; }
        if this.is_puzzle() { this.play(this.puzzle_answer()); return true; }
        this.thought += seconds;
        // (A slow phone answers after 2.5 seconds with the best it found)
        let found = chess_think("foe", this.first, this.moves, this.mind_now(), if this.thought > 2.5 { 0 } else { this.slice });
        this.pace(seconds);
        if found != () { this.play(found["move"]); }
    } else if this.hinting {
        this.thought += seconds;
        let found = chess_think("hint", this.first, this.moves, #{ most: 160000 }, if this.thought > 2.0 { 0 } else { this.slice });
        this.pace(seconds);
        if found != () { this.hinting = false; this.hinted = found["move"]; this.from = ""; this.squares = (); this.says = "Try " + step_words(this.now, this.hinted) + "."; sound("hint"); }
    }
    true
}
/* ---- The pieces ---- */
// Each is one soft shape with a face, made once. The two sides differ by color, eyes, and what they stand on: gold has a
// round, smooth foot, and plum a stepped one with a dark band.

fn piece_parts(letter, side) {
    let c = if side == 1 { "gold" } else { "plum" };
    let deep = if side == 1 { "gold2" } else { "plum2" };
    let dark = if side == 1 { "goldline" } else { "plumline" };
    let trim = if side == 1 { "goldtrim" } else { "plumtrim" };
    let wide = switch letter { "P" => 0.56, "B" => 0.64, "R" | "K" => 0.82, _ => 0.76 };
    let all = if side == 1 {
        [#{ form: "ball", y: 0.12, w: wide, h: 0.25, color: c }]
    } else {
        [#{ form: "can", y: 0.075, w: wide, h: 0.15, top: 0.94, round: 0.05, color: deep }, #{ form: "can", y: 0.2, w: wide * 0.8, h: 0.14, round: 0.06, color: c, soft: 0.02 }]
    };
    switch letter {
        // Small and plain
        "P" => { all += [
            #{ form: "line", y: 0.14, to: [0.0, 0.3, 0.0], w: 0.36, top: 0.7, color: c, soft: 0.1 },
            #{ form: "ball", y: 0.44, w: 0.42, h: 0.4, color: c, soft: 0.05 }]; }
        // A square tower with a notch in each side
        "R" => { all += [
            #{ form: "block", y: 0.42, w: 0.56, h: 0.56, d: 0.56, round: 0.07, color: c, soft: 0.08 },
            #{ form: "block", y: 0.76, w: 0.76, h: 0.26, d: 0.76, round: 0.05, color: c, soft: 0.04 },
            #{ form: "block", y: 0.86, w: 0.44, h: 0.22, d: 0.44, round: 0.03, cut: true, soft: 0.02 },
            #{ form: "block", y: 0.86, z: 0.36, w: 0.2, h: 0.2, d: 0.4, round: 0.02, cut: true, soft: 0.02, around: 4 },
            #{ form: "block", y: 0.72, w: 0.42, h: 0.07, d: 0.42, round: 0.02, color: dark }]; }
        // Slim, with a tall hat that has a slit
        "B" => { all += [
            #{ form: "line", y: 0.14, to: [0.0, 0.42, 0.0], w: 0.44, top: 0.62, color: c, soft: 0.1 },
            #{ form: "ball", y: 0.5, w: 0.4, h: 0.36, color: c, soft: 0.05 },
            #{ form: "ring", y: 0.68, w: 0.52, h: 0.12, color: trim, soft: 0.02 },
            #{ form: "ball", y: 0.9, w: 0.5, h: 0.52, color: c, soft: 0.03 },
            #{ form: "line", y: 1.0, to: [0.0, 1.34, 0.0], w: 0.4, top: 0.2, color: c, soft: 0.06 },
            #{ form: "ball", y: 1.42, w: 0.17, color: trim, soft: 0.01 },
            #{ form: "line", x: -0.02, y: 0.98, z: 0.235, to: [0.13, 1.24, 0.1], w: 0.12, top: 0.8, color: dark }]; }
        // A horse's head from the side: a long nose, two ears, and a mane
        "N" => { all += [
            #{ form: "line", x: 0.12, y: 0.16, to: [0.1, 0.7, 0.0], w: 0.48, top: 0.78, color: c, soft: 0.08 },
            #{ form: "ball", x: 0.02, y: 0.78, w: 0.42, h: 0.4, d: 0.36, color: c, soft: 0.06 },
            #{ form: "line", x: -0.04, y: 0.76, to: [-0.4, 0.56, 0.0], w: 0.31, top: 0.72, color: c, soft: 0.05 },
            #{ form: "ball", x: -0.44, y: 0.53, w: 0.23, h: 0.22, d: 0.26, color: trim, soft: 0.03 },
            #{ form: "line", x: 0.03, y: 0.92, z: 0.1, to: [0.05, 1.2, 0.13], w: 0.17, top: 0.3, color: c, soft: 0.03 },
            #{ form: "line", x: 0.03, y: 0.92, z: -0.1, to: [0.05, 1.2, -0.13], w: 0.17, top: 0.3, color: c, soft: 0.03 },
            #{ form: "line", x: 0.2, y: 0.98, to: [0.34, 0.72, 0.0], w: 0.2, top: 1.1, color: dark, soft: 0.03 },
            #{ form: "line", x: 0.34, y: 0.72, to: [0.37, 0.32, 0.0], w: 0.22, top: 0.7, color: dark, soft: 0.03 }]; }
        // Tall and slender under a wide open crown
        "Q" => { all += [
            #{ form: "can", y: 0.5, w: 0.6, h: 0.76, top: 0.6, round: 0.08, color: c, soft: 0.1 },
            #{ form: "ball", y: 0.84, w: 0.42, h: 0.36, color: c, soft: 0.04 },
            #{ form: "can", y: 1.05, w: 0.4, h: 0.2, top: 1.5, round: 0.03, color: dark, soft: 0.02 },
            #{ form: "line", y: 1.1, z: 0.27, to: [0.0, 1.3, 0.35], w: 0.17, top: 0.5, color: c, around: 6, soft: 0.02 },
            #{ form: "ball", y: 1.33, z: 0.36, w: 0.15, color: trim, around: 6 },
            #{ form: "ball", y: 1.14, w: 0.3, h: 0.22, color: c, soft: 0.02 }]; }
        // Broad and tallest, with a closed crown and a big cross
        _ => { all += [
            #{ form: "can", y: 0.52, w: 0.7, h: 0.78, top: 0.8, round: 0.12, color: c, soft: 0.1 },
            #{ form: "can", y: 1.0, w: 0.54, h: 0.24, top: 1.2, round: 0.06, color: dark, soft: 0.02 },
            #{ form: "ball", y: 1.1, w: 0.56, h: 0.26, color: c, soft: 0.02 },
            #{ form: "block", y: 1.42, w: 0.17, h: 0.54, d: 0.17, round: 0.04, color: trim, soft: 0.02 },
            #{ form: "block", y: 1.47, w: 0.48, h: 0.17, d: 0.17, round: 0.04, color: trim, soft: 0.01 }]; }
    }
    all
}
fn piece_face(letter) {
    switch letter {
        "P" => #{ y: 0.46, z: 0.19, size: 0.38, tilt: 30 },
        "R" => #{ y: 0.42, z: 0.28, size: 0.46, tilt: 12 },
        "B" => #{ y: 0.51, z: 0.19, size: 0.36, tilt: 18 },
        "N" => #{ x: 0.02, y: 0.76, z: 0.19, size: 0.32, tilt: 20 },
        "Q" => #{ y: 0.72, z: 0.21, size: 0.42, tilt: 14 },
        _ => #{ y: 0.62, z: 0.31, size: 0.5, tilt: 12 }
    }
}
// How far each leans back, so its hat, crown, or head is seen from above as well as from the side
fn piece_lean(letter) { switch letter { "P" => 0, "R" => 4, "N" => 12, "B" => 9, "Q" => 5, _ => 9 } }
// Makes a piece that isn't there yet, one a frame, so the board shows at once on a slow phone. True while there are more
fn make_pieces() {
    for letter in ["P", "N", "B", "R", "Q", "K"] {
        for side in 1..3 {
            let name = letter + side;
            if new_shape(name, 2) { shape(name, 2, #{ parts: piece_parts(letter, side), face: piece_face(letter), fine: 34 }); return true; }
        }
    }
    false
}

/* ---- The table ---- */

// From high up, so the rows hide little of each other, and from straight above for flat pieces
fn look(flat) { if flat { camera(0.0, 29.9, 2.5, 0.0, 0.0, -0.1, 18.4); } else { camera(0.0, 26.8, 13.4, 0.0, 0.0, -0.1, 19.4); } }
// Where a square is, with the low side's first row toward the player
fn board_x(col, low) { if low == 1 { col - 3.5 } else { 3.5 - col } }
fn board_z(row, low) { if low == 1 { 3.5 - row } else { row - 3.5 } }

fn is_flat() { this.flat == true }
// Where each square is seen, worked out once for each way the board can lie
fn place_squares() {
    let low = this.low_side();
    let way = "" + low + this.is_flat();
    if this.placed == way { return; }
    this.placed = way;
    look(this.is_flat());
    this.places = [];
    for row in 0..8 { for col in 0..8 {
        let x = board_x(col, low);
        let z = board_z(row, low);
        let a = on_screen(x - 0.5, 0.0, z - 0.5);
        let b = on_screen(x + 0.5, 0.0, z + 0.5);
        let c = on_screen(x, 0.0, z);
        // (A little higher than the square itself, since a piece is taller than its square)
        this.places.push(#{ id: square_at(col, row), x: c.x - (b.x - a.x) * 0.46, y: a.y - 0.012, w: (b.x - a.x) * 0.92, h: b.y - a.y, label: square_at(col, row).to_upper() });
    } }
    this.edges = [];
    for i in 0..8 {
        let at = on_screen(board_x(i, low), 0.0, 4.21);
        this.edges.push(["abcdefgh".sub_string(i, 1), at.x, at.y]);
        let at = on_screen(-4.21, 0.0, board_z(i, low));
        this.edges.push(["" + (i + 1), at.x, at.y]);
    }
}
fn square_spots() {
    this.place_squares();
    if this.squares == () {
        let list = [];
        for p in this.places { list.push(p); }
        let choose = this.can_choose();
        for m in this.now.men { let s = list[m[3] * 8 + m[2]]; s.label = s.label + ", " + side_word(side_of(m[1])).to_lower() + " " + man_name(m[1]); if choose && side_of(m[1]) == this.now.turn { s.drag = true; } list[m[3] * 8 + m[2]] = s; }
        // (With a piece picked, a finger takes the nearest square, and can slide to another before it lets go)
        if choose && this.from != "" { for i in 0..64 { if list[i].drag != true { list[i].aim = true; } } }
        if this.from != "" { for m in this.goes_from(this.from) { let at = row_of(m) * 0 + (parse_int(m.sub_string(3, 1)) - 1) * 8 + col_of(m.sub_string(2, 2)); let s = list[at]; if !s.label.ends_with("can go here") { s.label += ". The " + man_name(man_at(this.now, this.from)[1]) + " can go here"; list[at] = s; } } }
        this.squares = list;
    }
    this.squares
}

/* ---- Buttons ---- */

fn back_spot() { #{ id: "home", x: 0.02, y: 0.02, w: 0.13, h: 0.09, label: "Back to the first screen" } }
// Buttons side by side at a height: [id, words, color, on]
fn row_spots(list, y, h) {
    let all = [];
    let w = (0.94 - (list.len() - 1) * 0.02) / list.len();
    for i in 0..list.len() { all.push(#{ id: list[i][0], x: 0.03 + i * (w + 0.02), y: y, w: w, h: h, label: list[i][1] }); }
    all
}
fn draw_row(list, y, h) { let spots = row_spots(list, y, h); for i in 0..list.len() { draw_button(spots[i], list[i][1], list[i][2], list[i][3]); } }

fn ended() { this.slide <= 0.0 && (this.over || this.solved) }
fn play_buttons() {
    if this.solved { return [["next", if this.mode == "today" { "More puzzles" } else { "Next puzzle" }, "go", true], ["home", "Done", "calm", true]]; }
    if this.over {
        let all = [["again", "Play again", "go", true], ["back_over", "Look back", "calm", true]];
        if this.mode == "foe" && this.now.end == "mate" && this.now.turn == this.mine { all.push(["undo", "Take back", "calm", true]); }
        return all;
    }
    if this.mode == "two" { return [["undo", "Take back", "calm", this.can_undo()], ["turn", if this.turning { "Board turns" } else { "Board stays" }, "calm", true]]; }
    let hint = ["hint", if this.is_puzzle() && this.helped == 1 { "Another hint" } else { "Hint" }, "calm", !this.foes_turn()];
    if this.mode == "today" { [hint] } else if this.mode == "more" { [hint, ["skip_on", "Another one", "calm", true]] } else { [["undo", "Take back", "calm", this.can_undo()], hint] }
}
fn button_y() { if this.ended() { 1.375 } else { 1.36 } }
fn look_buttons() { let last = this.all_moves().len(); [["prev", "Back", "calm", this.view > 0], ["point", "Turning point", "go", this.point >= 0 && this.view != this.point], ["next_move", "Next", "calm", this.view < last]] }

fn foe_spots() {
    let all = [];
    let foes = content("foes");
    for i in 0..6 {
        let key = "g" + (i + 1);
        all.push(#{ id: "foe" + (i + 1), x: 0.04 + (i % 3) * 0.3133, y: 0.545 + (i / 3) * 0.345, w: 0.2933, h: 0.325, label: "Play " + foes[i].who + ", level " + (i + 1) + (if this.games.contains(key) { ". Your game goes on" } else { "" }) });
    }
    all
}
fn meet_buttons() {
    let on = this.games.contains(this.key_of_game());
    let all = if on { [["go_on", "Go on with your game", "go", true]] } else { [] };
    let new_color = if on { "calm" } else { "go" };
    if this.mode == "two" { all.push(["turns", "New game, the board turns", new_color, true]); all.push(["stays", "New game, the board stays", "calm", true]); } else { all.push(["gold", "New game as Gold", new_color, true]); all.push(["plum", "New game as Plum", "calm", true]); }
    all
}
fn meet_spots() {
    let list = this.meet_buttons();
    let all = [];
    for i in 0..list.len() { all.push(#{ id: list[i][0], x: 0.1, y: 1.34 - (list.len() - i) * 0.145, w: 0.8, h: 0.125, label: list[i][1] }); }
    all
}
fn ask_spots() {
    let all = [];
    let list = ["q", "r", "b", "n"];
    for i in 0..4 { all.push(#{ id: "become_" + list[i], x: 0.07 + i * 0.22, y: 0.62, w: 0.2, h: 0.24, label: "Become a " + man_name(list[i]) }); }
    all.push(#{ id: "never", x: 0.3, y: 0.89, w: 0.4, h: 0.1, label: "Not this move" });
    all
}

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.screen == "home" {
        let all = [#{ id: "today", x: 0.04, y: 0.365, w: 0.92, h: 0.16, label: "Today's puzzle" }];
        all += this.foe_spots();
        all += row_spots([["two", "Two friends"], ["more", "Puzzles"]], 1.24, 0.13);
        all.push(#{ id: "flat", x: 0.22, y: 1.39, w: 0.56, h: 0.09, label: "Flat pieces, " + if this.is_flat() { "on" } else { "off" } });
        return all;
    }
    if this.screen == "meet" { let all = this.meet_spots(); all.push(back_spot()); return all; }
    if this.screen == "look" { let all = row_spots(this.look_buttons(), 1.375, 0.105); all.push(back_spot()); return all; }
    if this.asks != "" { return ask_spots(); }
    let all = this.square_spots();
    all += row_spots(this.play_buttons(), this.button_y(), 0.105);
    all.push(back_spot());
    all
}

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id.len() == 2 { return if this.pick_square(id) { "keep" } else { false }; }
    if id.starts_with("foe") { this.mode = "foe"; this.foe = parse_int(id.sub_string(3, 1)); this.screen = "meet"; sound("tap"); return "keep"; }
    if id.starts_with("become_") { this.play(this.asks + id.sub_string(7, 1)); return "keep"; }
    switch id {
        "home" => { if this.screen == "meet" { this.screen = "home"; } else if this.screen == "look" { this.open_table(); } else { this.go_home(); } }
        "flat" => { this.flat = !this.is_flat(); this.placed = ""; this.squares = (); }
        "today" => { this.open_today(); }
        "more" => { this.open_more(); }
        "two" => { this.mode = "two"; this.screen = "meet"; }
        "go_on" => { this.go_on_with(this.key_of_game()); }
        "gold" => { this.begin(1); }
        "plum" => { this.begin(2); }
        "turns" => { this.turning = true; this.begin(1); }
        "stays" => { this.turning = false; this.begin(1); }
        "turn" => { this.turning = !this.turning; this.plum_up = this.turning && this.now.turn == 2; this.squares = (); }
        "never" => { this.asks = ""; this.from = ""; this.squares = (); }
        "undo" => { return if this.undo_move() { "keep" } else { false }; }
        "hint" => { return if this.ask_hint() { "keep" } else { false }; }
        "again" => { let side = if this.mode == "foe" { 3 - this.mine } else { 1 }; this.begin(side); }
        "back_over" => { this.look_back(); }
        "next" => { this.open_more(); }
        "skip_on" => { this.next_puzzle = this.puzzle + 1; this.open_more(); }
        "prev" => { if this.view == 0 { return false; } this.view -= 1; this.show_view(); }
        "next_move" => { if this.view >= this.all_moves().len() { return false; } this.view += 1; this.show_view(); }
        "point" => { if this.point < 0 { return false; } this.view = this.point; this.show_view(); }
        _ => { return false; }
    }
    sound("tap");
    "keep"
}
// A piece dragged to where it goes
fn on_drop(id, over) {
    if id.len() != 2 || !this.can_choose() { return false; }
    if over == id || over == "" || over.len() != 2 { return "keep"; }
    this.from = "";
    if this.goes_from(id).some(|m| m.sub_string(2, 2) == over) { this.from = id; this.pick_square(over); this.dropped = this.slide > 0.0; } else { sound("no"); this.says = "The " + man_name(man_at(this.now, id)[1]) + " can't go there."; this.squares = (); }
    "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if key == "Escape" {
        if this.screen == "home" { return false; }
        if this.asks != "" { this.on_spot("never"); } else if this.from != "" { this.from = ""; this.squares = (); } else { this.on_spot("home"); }
        return true;
    }
    if this.screen == "play" { if key == "u" { return this.undo_move(); } if key == "h" { return this.ask_hint(); } }
    if this.screen == "look" && !this.judging { if key == "u" { return this.on_spot("prev") == "keep"; } if key == "h" { return this.on_spot("next_move") == "keep"; } }
    false
}
fn finished() { false }
fn status() {
    if this.screen != "play" { return ""; }
    if this.ended() { return if this.solved { "Solved!" } else { this.end_title() + ". " + this.end_why() }; }
    let words = if this.foes_turn() { if this.is_puzzle() { "Plum's turn" } else { this.foe_now().who + " is thinking" } } else if this.mode == "foe" && !demo() { "Your turn" } else { side_word(this.now.turn) + "'s turn" };
    words + if this.now.check { ". Check!" } else { "" }
}

/* ---- Drawing ---- */

fn scenery() {
    if model("board", 1) {
        solid_block(#{ y: -0.24, w: 8.92, h: 0.44, d: 8.92, round: 0.2, color: "frame", look: "jelly" });
        solid_block(#{ y: -0.52, w: 9.2, h: 0.34, d: 9.2, round: 0.16, color: "frame2" });
        for row in 0..8 { for col in 0..8 { solid_block(#{ x: col - 3.5, y: -0.09, z: 3.5 - row, w: 0.97, h: 0.18, d: 0.97, round: 0.045, color: if (row + col) % 2 == 1 { "square1" } else { "square2" } }); } }
        end_model();
    }
    if model("garden", 1) {
        solid_can(#{ y: -1.2, w: 15.4, h: 1.0, top: 0.95, round: 0.3, color: "table", look: "stone" });
        solid_block(#{ y: -2.2, w: 90, h: 1.0, d: 90, color: "grass", look: "grass" });
        for i in 0..46 {
            let far = 9.2 + luck(i * 3 + 1) * 17.0;
            let way = luck(i * 7 + 2) * 6.283;
            let x = far * way.cos(); let z = far * way.sin();
            let size = 0.32 + luck(i + 40) * 0.3;
            solid_stalk(#{ x: x, y: -1.7, z: z, w: 0.09, h: size * 1.4, color: "stem" });
            for k in 0..5 { let a = k * 1.2566; solid_ball(#{ x: x + a.cos() * size * 0.34, y: -1.7 + size * 1.4, z: z + a.sin() * size * 0.34, w: size * 0.5, h: size * 0.26, d: size * 0.5, color: ["petal1", "petal2", "petal3"][i % 3] }); }
            solid_ball(#{ x: x, y: -1.63 + size * 1.4, z: z, size: size * 0.34, color: "sun" });
        }
        for i in 0..18 {
            let way = 3.3 + i * 0.36 + luck(i) * 0.2;
            let far = 13.0 + luck(i + 9) * 9.0;
            solid_tree(#{ x: far * way.cos(), y: -1.7, z: far * way.sin(), w: 3.4 + luck(i + 3) * 1.4, h: 4.2 + luck(i + 5) * 2.0, color: ["leaves1", "leaves2"][i % 2], trunk: "bark", seed: i + 1 });
        }
        end_model();
    }
}

fn draw_men(angle) {
    let low = this.low_side();
    let c = (angle / 57.29578).cos();
    let s = (angle / 57.29578).sin();
    let end = this.ended() && this.screen == "play" && this.now.end == "mate";
    let list = this.all_moves();
    let step = if this.slide > 0.0 && list.len() > 0 { list[list.len() - 1] } else { "" };
    let held = drag();
    let calm = this.screen == "look";
    let targets = [];
    let flat = this.is_flat();
    let above = [];
    if this.from != "" { for m in this.goes_from(this.from) { targets.push(m.sub_string(2, 2)); } }
    let to = if step == "" { "" } else { step.sub_string(2, 2) };
    // (Once everybody stands where they should, there's nothing to glide)
    if this.from != "" || held != () || step != "" { this.stirred = this.time; }
    let still = this.time - this.stirred > 1.2;
    let turn = this.now.turn;
    let check = this.now.check;
    for m in this.men {
        let name = m[0];
        let square = m[2];
        let x = m[3];
        let z = m[4];
        let y = 0.0;
        let up = 0.0;
        // (The tall ones are a little smaller, and stand at the near edge of their squares, so they don't hide the row behind)
        let tall = !m[1].starts_with("P");
        let size = if tall { 0.98 } else { 1.12 };
        if !still {
            size *= grow(name);
            up = glide(name + "up", if this.from == square { 0.22 } else { 0.0 });
            if square == to {
                let t = 1.0 - this.slide;
                let t = t * t * (3.0 - 2.0 * t);
                let from = step.sub_string(0, 2);
                if this.dropped == true { t = 1.0; }
                let from_x = col_of(from) - 3.5;
                let from_z = 3.5 - row_of(from);
                x = glide_from(name + "x", from_x + (x - from_x) * t);
                z = glide_from(name + "z", from_z + (z - from_z) * t);
                y = (3.14159 * t).sin() * if m[1].starts_with("N") { 0.95 } else { 0.3 };
            } else if held != () && held.id == square {
                let p = this.places[m[8] * 8 + m[7]];
                let g = on_ground(p.x + p.w / 2.0 + held.dx, p.y + p.h / 2.0 + held.dy, 0.0);
                if g != () { let around = if low == 1 { 1.0 } else { -1.0 }; x = glide_from(name + "x", limit(g.x, -4.6, 4.6) * around); z = glide_from(name + "z", limit(g.z, -4.6, 4.6) * around); up = 0.4; }
            } else {
                x = glide(name + "x", x);
                z = glide(name + "z", z);
            }
        }
        if flat {
            let at = on_screen(x * c + z * s, 0.0, z * c - x * s);
            let w = this.places[0].w * 1.06 * if up > 0.1 { 1.18 } else { 1.0 };
            let man = [m[1], at.x - w / 2.0, at.y - w / 2.0 - y * 0.05 - up * 0.05, w];
            // (One on the move goes over the others)
            if up > 0.1 || square == to { above.push(man); } else { this.draw_flat(man); }
            continue;
        }
        let mood = if end { if m[5] == turn { if m[6] { "dizzy" } else { "sad" } } else { "joy" } } else if up > 0.1 { "joy" } else if check && m[6] { "worried" } else if targets.contains(square) { "surprised" } else { "happy" };
        solid_shape(m[1], #{ name: name, x: x * c + z * s, y: y + up, z: z * c - x * s + if tall { 0.24 } else { -0.04 }, size: size, tilt: -piece_lean(m[1].sub_string(0, 1)), mood: mood, eyes: if m[5] == 1 { "round" } else { "slits" }, clear: 0.3 });
    }
    // Those who were taken watch from the edge, beside whoever took them
    let count = [0, 0, 0];
    for l in this.now.lost {
        let side = side_of(l[1]);
        let n = count[side];
        count[side] += 1;
        let name = "m" + l[0];
        let near = side != low;
        let around = if low == 1 { 1.0 } else { -1.0 };
        let x = (n * 0.55 - 4.1) * around;
        let z = (if near { 4.95 } else { -5.3 }) * around;
        if !still { x = glide(name + "x", x); z = glide(name + "z", z); }
        if flat { let at = on_screen(x * c + z * s, 0.0, z * c - x * s); let w = this.places[0].w * 0.62; this.draw_flat([l[1].to_upper() + side, at.x - w / 2.0, at.y - w / 2.0, w]); continue; }
        solid_shape(l[1].to_upper() + side, #{ name: name, x: x * c + z * s, y: -0.7, z: z * c - x * s, size: 0.62, tilt: -piece_lean(l[1].to_upper()), mood: if end && side == turn { "sad" } else { "happy" }, eyes: if side == 1 { "round" } else { "slits" }, clear: 0.3 });
    }
    for man in above { this.draw_flat(man); }
}

// A piece as a flat picture: [kind and side, x, y, size]
fn draw_flat(man) {
    if this.flats == () { this.flats = content("flat"); }
    drawing(this.flats[man[0].sub_string(0, 1)], man[1], man[2], man[3], if man[0].ends_with("1") { ["gold", "goldline", "goldtrim"] } else { ["plum", "plumline", "plumtrim"] }, "light");
}

// A flat mark on a square
fn mark_square(square, color, high, angle_c, angle_s, wide) {
    let x = col_of(square) - 3.5;
    let z = 3.5 - row_of(square);
    solid_block(#{ x: x * angle_c + z * angle_s, y: 0.005 + high, z: z * angle_c - x * angle_s, w: wide, h: 0.03, d: wide, round: 0.012, color: color });
}

fn draw_table() {
    let flat = this.is_flat();
    if !flat { while make_pieces() { } }
    this.place_squares();
    let low = this.low_side();
    let angle = glide("angle", if low == 1 { 0.0 } else { 180.0 });
    sky("skytop", "skylow");
    haze("skylow", 44, 80);
    sunlight(-0.45, 0.9, 0.35, 0.86);
    look(this.is_flat());
    scenery();
    solid_model("garden", #{});
    solid_model("board", #{ turn: angle });
    let c = (angle / 57.29578).cos();
    let s = (angle / 57.29578).sin();
    let list = this.all_moves();
    let shown = if this.screen == "look" { this.view } else { list.len() };
    if this.screen == "look" {
        if this.view < list.len() && !this.judging {
            let m = list[this.view];
            let j = this.judged[this.view];
            mark_square(m.sub_string(0, 2), "last", 0.0, c, s, 0.97);
            mark_square(m.sub_string(2, 2), "last", 0.0, c, s, 0.97);
            if j[1] != () && j[1] != m { mark_square(j[1].sub_string(0, 2), "better", 0.004, c, s, 0.74); mark_square(j[1].sub_string(2, 2), "better", 0.004, c, s, 0.74); }
        }
    } else if shown > 0 {
        let m = list[shown - 1];
        mark_square(m.sub_string(0, 2), "last", 0.0, c, s, 0.97);
        mark_square(m.sub_string(2, 2), "last", 0.0, c, s, 0.97);
    }
    if this.now.check && this.slide <= 0.0 { for m in this.now.men { if m[1] == (if this.now.turn == 1 { "K" } else { "k" }) { mark_square(square_at(m[2], m[3]), "danger", 0.008, c, s, 0.97); } } }
    if this.hinted != () { mark_square(this.hinted.sub_string(0, 2), "better", 0.01, c, s, 0.97); if this.hinted.len() > 2 { mark_square(this.hinted.sub_string(2, 2), "better", 0.01, c, s, 0.97); } }
    let held = drag(); if held != () && held.id.len() != 2 { held = (); }
    let from = if held != () { held.id } else { this.from };
    // Where letting go would put it
    let onto = if held != () { held.over ?? "" } else { (aimed() ?? #{ id: "" }).id ?? "" };
    if from != "" {
        mark_square(from, "chosen", 0.012, c, s, 0.97);
        let beat = 1.0 + 0.1 * wave(3.0, 0.0);
        for m in this.goes_from(from) {
            let to = m.sub_string(2, 2);
            if to == onto { mark_square(to, "way", 0.02, c, s, 1.02); continue; }
            if man_at(this.now, to) != () { mark_square(to, "taking", 0.012, c, s, 0.97); continue; }
            let x = col_of(to) - 3.5; let z = 3.5 - row_of(to);
            solid_ball(#{ x: x * c + z * s, y: 0.1, z: z * c - x * s, w: 0.42 * beat, h: 0.26 * beat, d: 0.42 * beat, color: "way", look: "glow" });
        }
    }
    {
        let f = this.host();
        let mood = if this.screen == "look" { "happy" } else if this.solved { "joy" } else if this.over { if this.now.end != "mate" || this.mode == "two" { "happy" } else if this.now.turn == this.mine { "joy" } else { "surprised" } } else if this.now.check && this.now.turn != this.mine { "worried" } else { f.mood };
        solid_goo(#{ name: "foe", x: -1.7, y: -0.95, z: -7.4, size: 2.7, color: f.color, mood: mood, eyes: f.eyes ?? "round", wears: f.wears, look_y: 0.5, look_x: if this.foes_turn() { wave(1.2, 0.0) * 0.7 } else { 0.2 } });
    }
    this.draw_men(angle);
    if abs(angle - (if low == 1 { 0.0 } else { 180.0 })) < 2.0 { for e in this.edges { text(e[0], e[1], e[2], 0.026, "edge"); } }
    for sq in [this.hinted] { if sq != () { let p = this.places[row_of(sq.sub_string(0, 2)) * 8 + col_of(sq)]; let hop = wave(4.0, 0.0) * 0.008; sign("star", p.x + p.w * 0.25, p.y - 0.07 + hop, p.w * 0.5, p.w * 0.5, "sun"); if sq.len() > 2 { let q = this.places[row_of(sq.sub_string(2, 2)) * 8 + col_of(sq.sub_string(2, 2))]; let there = man_at(this.now, sq.sub_string(2, 2)) != (); let wide = q.w * if there { 0.42 } else { 0.6 }; sign("star", q.x + if there { q.w * 0.62 } else { q.w * 0.2 }, q.y + (if there { 0.045 } else { 0.012 }) + hop, wide, wide, "sun"); } } }
}
// Who sits across: the one who plays, Old Moss with a puzzle, or Pip, who watches two friends
fn host() { if this.is_puzzle() { content("foes")[3] } else if this.mode == "two" { content("foes")[0] } else { this.foe_now() } }

fn draw_back_button() { rect(0.02, 0.02, 0.13, 0.09, 0.045, "deep"); sign("arrow", 0.055, 0.035, 0.06, 0.06, "light", 180); }
// What somebody says, in a bubble that points to them
fn draw_says(words, x, w) {
    if words == "" { return; }
    let g = grow("says" + words);
    let h = if words.len() > 26 { 0.14 } else { 0.095 };
    rect(x - 0.016, 0.062, 0.036, 0.036, 0.006, "light", 45);
    rect(x, 0.03, w, h, 0.04, "light");
    text_box(words, x + 0.02, 0.038, w - 0.04, h - 0.016, 0.046 * min(g, 1.0), "ink");
}

fn draw_play() {
    this.draw_table();
    draw_back_button();
    if this.mode == "two" { badge(side_word(this.now.turn) + "'s turn", 0.52, 0.03, 0.44); if this.says != "" { hint(this.says, 1.295); } }
    else {
        let says = if this.hinting { "Let me think for " + (if demo() { side_word(this.now.turn) } else { "you" }) + "..." } else if this.says == "" && this.foes_turn() && this.slide <= 0.0 { "Hmm..." } else { this.says };
        this.draw_says(says, 0.44, 0.54);
    }
    if this.ended() {
        rect(0.02, 1.175, 0.96, 0.315, 0.05, "panel");
        let title = if this.solved { "Solved!" } else { this.end_title() };
        let good = this.solved || this.mode == "two" || this.now.end != "mate" || this.now.turn != this.mine;
        text(title, 0.5, 1.232, 0.068, if good { "good" } else { "ink" });
        let why = if !this.solved { this.end_why() } else if this.mode == "today" { "Your streak is " + this.streak_words() + "." } else { (if demo() { side_word(this.mine) + " has" } else { "You've" }) + " solved " + this.solved_list.len() + " of " + puzzles_in("more") + "." };
        text(why, 0.5, 1.31, fits(why, 0.88, 0.042), "ink");
    } else {
        let words = this.status();
        if words != "" && this.mode != "two" { hint(if this.mode == "today" { date_of(today()).name + ". " + words } else if this.mode == "more" { "Puzzle " + (this.puzzle + 1) + ". " + words } else { words }, 1.295); }
    }
    draw_row(this.play_buttons(), this.button_y(), 0.105);
    if this.asks != "" {
        rect(-1.6, -0.5, 4.2, 2.6, 0.0, "veil");
        rect(0.04, 0.48, 0.92, 0.54, 0.06, "panel");
        text("What should " + (if demo() { side_word(this.now.turn) + "'s" } else { "your" }) + " pawn become?", 0.5, 0.55, 0.048, "ink");
        let spots = ask_spots();
        for i in 0..4 { let b = spots[i]; rect(b.x, b.y, b.w, b.h, 0.04, "calm"); this.draw_flat([["Q", "R", "B", "N"][i] + this.now.turn, b.x + 0.015, b.y + 0.01, b.w - 0.03]); text(man_name(["q", "r", "b", "n"][i]).sub_string(0, 1).to_upper() + man_name(["q", "r", "b", "n"][i]).sub_string(1), b.x + b.w / 2.0, b.y + b.h * 0.87, 0.036, "light"); }
        draw_button(spots[4], "Not this move", "off", true);
    }
}

fn draw_look() {
    this.draw_table();
    draw_back_button();
    let words = this.view_words();
    rect(0.02, 1.17, 0.96, 0.32, 0.05, "panel");
    text(words[0], 0.5, 1.222, fits(words[0], 0.9, 0.052), if this.view == this.point && !this.judging { "good" } else { "ink" });
    if words[1] != "" { text_box(words[1], 0.06, 1.255, 0.88, 0.105, 0.04, "ink"); }
    if this.judging { for i in 0..3 { let hop = wave(5.0, i * 0.8) * 0.012; plain_oval(0.44 + i * 0.05, 1.3 + hop, 0.025, 0.025, "calm"); } }
    else { draw_row(this.look_buttons(), 1.375, 0.105); badge("Move " + min(this.view / 2 + 1, (this.all_moves().len() + 1) / 2) + " of " + (this.all_moves().len() + 1) / 2, 0.5, 0.025, 0.47); }
}

fn draw_home() {
    this.draw_streak(0.02, "gold");
    let b = #{ x: 0.04, y: 0.365, w: 0.92, h: 0.16 };
    let done = this.today_done[0] == today();
    draw_today(b, if done { "Today's puzzle, solved" } else { "Win in two moves" }, done);
    let foes = content("foes");
    let spots = this.foe_spots();
    for i in 0..6 {
        let s = spots[i];
        let f = foes[i];
        let r = this.record["g" + (i + 1)];
        rect(s.x, s.y, s.w, s.h, 0.045, "card" );
        goo_wearing(#{ name: "foe" + i, x: s.x + s.w / 2.0 - 0.085, y: s.y + 0.045, size: 0.17, color: f.color, mood: f.mood, eyes: f.eyes ?? "round" }, f.wears);
        text(f.who, s.x + s.w / 2.0, s.y + 0.245, fits(f.who, s.w - 0.02, 0.045), "light");
        for k in 0..6 { plain_oval(s.x + s.w / 2.0 - 0.0825 + k * 0.0285, s.y + 0.278, 0.021, 0.021, if k <= i { "sun" } else { "dim" }); }
        if r != () && r[0] > 0 { sign("crown", s.x + 0.012, s.y + 0.012, 0.07, 0.06, "sun"); }
        if this.games.contains("g" + (i + 1)) { rect(s.x + s.w - 0.105, s.y + 0.012, 0.095, 0.045, 0.022, "go"); text("Go on", s.x + s.w - 0.0575, s.y + 0.0355, 0.027, "light"); }
    }
    let list = [["two", "Two friends", "calm", true], ["more", "Puzzles", "calm", true]];
    draw_row(list, 1.24, 0.13);
    // The switch for flat pieces
    let on = this.is_flat();
    let k = glide("flat", if on { 1.0 } else { 0.0 });
    rect(0.22, 1.39, 0.56, 0.09, 0.045, "deep");
    text("Flat pieces", 0.42, 1.437, 0.046, "light");
    rect(0.625, 1.405, 0.125, 0.06, 0.03, if on { "way" } else { "off" });
    if on { sign("check", 0.637, 1.418, 0.034, 0.034, "light"); }
    oval(0.63 + k * 0.063, 1.409, 0.052, 0.052, "light");
}

fn draw_meet() {
    draw_back_button();
    let n = this.meet_buttons().len();
    let y = 0.15;
    rect(0.04, y, 0.92, 1.24, 0.07, "deep");
    if this.mode == "two" {
        goo(#{ name: "one", x: 0.2, y: 0.27, size: 0.27, color: "gold", mood: "joy" });
        goo(#{ name: "two", x: 0.53, y: 0.27, size: 0.27, color: "plum", eyes: "slits", mood: "happy" });
        text("Two friends, one board", 0.5, 0.63, 0.062, "light");
        text_box("The board can turn to face whoever's turn it is, or stay still when you sit side by side.", 0.1, 0.68, 0.8, 0.15, 0.044, "light");
    } else {
        let f = this.foe_now();
        let r = this.record["g" + this.foe] ?? [0, 0, 0];
        goo_wearing(#{ name: "meets" + this.foe, x: 0.35, y: 0.225, size: 0.3, color: f.color, mood: f.mood, eyes: f.eyes ?? "round" }, f.wears);
        text(f.who, 0.5, 0.6, 0.07, "light");
        text("Level " + this.foe + " of 6", 0.5, 0.66, 0.042, "sun");
        text_box(f.about, 0.1, 0.69, 0.8, 0.11, 0.044, "light");
        if r[0] + r[1] + r[2] > 0 { text("Won " + r[0] + "   Lost " + r[1] + "   Drew " + r[2], 0.5, 0.845, 0.042, "soft"); }
    }
    let spots = this.meet_spots();
    let list = this.meet_buttons();
    for i in 0..n { draw_button(spots[i], list[i][1], list[i][2], true); }
}

fn draw() {
    if this.screen == "home" { this.draw_home(); } else if this.screen == "meet" { this.draw_meet(); } else if this.screen == "look" { this.draw_look(); } else { this.draw_play(); }
    this.draw_talk();
}

/* ---- A demo ---- */
// A puzzle, a game with Boing on both sides and a look back over it, another puzzle with hints, and two
// friends with flat pieces, round and round for ever. It plays like somebody who's still learning: now and then a weaker move, and a puzzle's first move tried wrong. Never today's puzzle, nor the one the player would open next. Every piece is picked up, with where it can go lit, before it moves

fn demo_frame(seconds) {
    if this.demo_run != true {
        this.demo_run = true; this.demo_act = 0; this.demo_games = 0;
        // (Nobody is there to read the story)
        for part in ["start", "champion"] { if !this.told.contains(part) { this.told.push(part); } }
        this.flat = false; this.placed = "";
        // (From half way round the list, so the player's own next puzzle isn't given away)
        this.demo_skip = this.next_puzzle % puzzles_in("more");
        this.next_puzzle = this.demo_skip + puzzles_in("more") / 2;
        this.demo_home();
    }
    this.talk = [];
    // A piece on its way, a puzzle's board going back, a look back, and a hint go on as ever
    if this.screen == "play" && (this.slide > 0.0 || this.back_in > 0.0 || this.hinting) { this.play_frame(seconds); return; }
    if this.screen == "look" && this.judging { this.play_frame(seconds); this.demo_wait = 2.0; return; }
    this.time += seconds;
    this.demo_wait -= seconds;
    if this.screen == "play" {
        if this.ended() { this.demo_over(); } else { this.demo_moves(seconds); }
        return;
    }
    if this.demo_wait > 0.0 { return; }
    switch this.screen {
        "home" => this.demo_choose(),
        "meet" => { this.on_spot(if this.mode == "two" { "turns" } else if this.demo_games % 2 == 0 { "gold" } else { "plum" }); this.demo_table(); }
        "look" => this.demo_look(),
        _ => {}
    }
}
fn demo_home() {
    this.screen = "home"; this.squares = (); this.asks = ""; this.from = ""; this.hinting = false;
    this.demo_wait = 2.0; this.demo_move = ""; this.demo_ready = false;
}
// The next thing to show: this one is over
fn demo_next() {
    this.go_home();
    if this.demo_act % 4 == 3 { this.flat = false; this.placed = ""; }
    this.demo_act += 1;
    this.demo_home();
}
fn demo_table() { this.demo_move = ""; this.demo_t = 0.0; this.demo_wait = 1.2; this.demo_ended = false; this.demo_hinted = false; this.demo_took = false; this.demo_turned = 0; }
// The goo a demo plays, on both sides: one in the middle of them
fn demo_foe() { 3 }
// How it chooses a move: a little worse than that goo does, on its own side
fn demo_mind() {
    let m = this.mind_now();
    if this.mode == "foe" && this.now.turn == this.mine { m.loose += 30; m.slips += 6; }
    m
}
// A first move for a puzzle that looks likely, and isn't the right one: one that takes something or gives check, if there's one
fn demo_wrong_move() {
    let key = this.puzzle_key();
    let likely = []; let others = [];
    for m in this.now.moves {
        if m == key || m.len() > 4 { continue; }
        if man_at(this.now, m.sub_string(2, 2)) != () { likely.push(m); } else { others.push(m); }
    }
    let some = if likely.len() > 0 { likely } else { others };
    if some.len() == 0 { key } else { some[random(some.len())] }
}
fn demo_choose() {
    this.foe = this.demo_foe();
    if this.next_puzzle % puzzles_in("more") == this.demo_skip { this.next_puzzle += 1; }
    switch this.demo_act % 4 {
        0 => { this.on_spot("more"); this.demo_table(); this.demo_wait = 2.0; }
        1 => { this.on_spot("foe" + this.demo_foe()); this.demo_wait = 2.2; }
        2 => { this.on_spot("more"); this.demo_table(); this.demo_wait = 2.0; }
        _ => {
            // Flat pieces first, so the switch is seen
            if !this.is_flat() { this.on_spot("flat"); this.demo_wait = 1.2; } else { this.on_spot("two"); this.demo_wait = 1.8; }
        }
    }
}
fn demo_over() {
    if this.demo_ended != true { this.demo_ended = true; this.demo_wait = 3.5; return; }
    if this.demo_wait > 0.0 { return; }
    if this.mode == "foe" { this.demo_games += 1; this.on_spot("back_over"); this.demo_wait = 2.0; this.demo_views = 0; }
    else { this.demo_next(); }
}
// Back over the game: to the turning point, on a move or two, and back one
fn demo_look() {
    let views = this.demo_views ?? 0;
    this.demo_views = views + 1;
    this.demo_wait = 1.8;
    switch views {
        0 => { if this.point >= 0 { this.on_spot("point"); this.demo_wait = 3.0; } }
        1 => { this.on_spot("next_move"); }
        2 => { this.on_spot("next_move"); }
        3 => { this.on_spot("prev"); this.demo_wait = 2.5; }
        _ => this.demo_next()
    }
}
fn demo_moves(seconds) {
    if this.asks != "" {
        if this.demo_wait <= 0.0 { this.on_spot("become_" + this.demo_move.sub_string(4, 1)); this.demo_move = ""; }
        return;
    }
    // The other side of a puzzle answers by itself
    if this.is_puzzle() && this.foes_turn() { this.wait -= seconds; if this.wait <= 0.0 { this.play(this.puzzle_answer()); } return; }
    if this.demo_move == "" { this.demo_think(seconds); return; }
    if this.demo_wait > 0.0 { return; }
    this.demo_t += seconds;
    let from = this.demo_move.sub_string(0, 2);
    if this.from != from { if this.demo_t >= 0.2 { this.from = ""; this.demo_looks = this.demo_ponder(1.3); this.pick_square(from); } return; }
    if this.demo_t < this.demo_looks { return; }
    this.pick_square(this.demo_move.sub_string(2, 2));
    if this.asks != "" { this.demo_wait = 1.5; } else { this.demo_move = ""; }
}
fn demo_think(seconds) {
    if this.demo_wait > 0.0 { return; }
    let made = this.all_moves().len();
    // (A game that goes on and on is left for the next thing)
    if (this.mode == "foe" && made >= 140) || (this.mode == "two" && made >= 20) { if this.mode == "foe" { this.demo_games += 1; } this.demo_next(); return; }
    if this.mode == "two" && (made == 6 && this.demo_turned == 0 || made == 12 && this.demo_turned == 1) { this.demo_turned += 1; this.on_spot("turn"); this.demo_wait = 1.5; return; }
    if this.is_puzzle() {
        // The second puzzle asks for both hints first
        if this.demo_act % 4 == 2 && this.helped < 2 && made == 0 { this.ask_hint(); this.demo_wait = 1.8; return; }
        // Now and then a first move is tried that doesn't work, which shows what the puzzle says then
        let wrong = made == 0 && this.helped == 0 && this.tries == 0 && this.demo_slips(0.6);
        this.demo_move = if wrong { this.demo_wrong_move() } else { this.puzzle_step() };
        this.demo_t = 0.0; this.demo_wait = this.demo_ponder(1.2);
        return;
    }
    let own = this.mode == "foe" && this.now.turn == this.mine;
    if own && !this.demo_took && made >= 12 { this.demo_took = true; if this.undo_move() { this.demo_wait = 2.0; return; } }
    if own && made >= 6 && !this.demo_hinted { this.demo_hinted = true; this.ask_hint(); return; }
    if this.hinted != () { this.demo_move = this.hinted; this.demo_t = 0.0; this.demo_wait = 1.5; return; }
    this.thought += seconds;
    let found = chess_think("foe", this.first, this.moves, this.demo_mind(), if this.thought > 2.5 { 0 } else { this.slice });
    this.pace(seconds);
    if found != () { this.demo_move = found["move"]; this.demo_t = 0.0; this.demo_wait = this.demo_ponder(0.5); }
}
