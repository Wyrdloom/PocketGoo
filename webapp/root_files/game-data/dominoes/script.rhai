// Dominoes. A tile is a number, a place in the `tiles` content, which has its two halves. `line` has what was played, in
// order, as #{ id, end, by }: end 0 grows to the left and up, and end 1 to the right and down. `ends` has the numbers there.
// `lacks` is what the whole table knows: which numbers a side can't have, from when it had to draw or pass.

fn start(puzzle) {
    let state = #{ scores: [], round: 0, starter: 0, over: false, won: 0, quip: "", quip_left: 0.0, quip_by: 2, met: false, plan: () };
    for i in 0..if two() { 2 } else { level().rivals.len() + 1 } { state.scores.push(0); }
    deal(state)
}

/* ---- Who plays ---- */

fn two() { !demo() && level().rivals.is_empty() }
// How many sit at this table, which each has a score
fn seats() { this.scores.len() }
fn is_rival(side) { side > 1 && !two() }
fn look_of(side) {
    // (A demo has a goo of its own on side 1, against the King, or all three)
    if demo() { return if side == 1 { #{ who: "Blue", color: "blue", eyes: "round" } } else { content("rivals")[if this.seats() == 2 { 2 } else { side - 2 }] }; }
    if two() || side == 1 { side_look(side) } else { content("rivals")[level().rivals[side - 2]] }
}
fn goal() { if demo() { if this.seats() == 2 { 50 } else { 60 } } else { level().goal } }
fn after(side) { side % this.seats() + 1 }
fn say(side, part) {
    if !is_rival(side) { return; }
    let all = this.look_of(side).lines[part];
    if all != () { this.quip = pick(all); this.quip_by = side; this.quip_left = 1.4 + this.quip.len() * 0.045; }
}

/* ---- Rounds ---- */

fn deal(state) {
    let seats = state.scores.len();
    let tiles = content("tiles");
    let all = []; for i in 0..28 { all.push(i); }
    all = shuffled(all);
    state.hands = [];
    state.lacks = [];
    for side in 0..seats {
        let hand = [];
        for i in 0..if seats == 2 { 7 } else { 5 } { hand.push(all.pop()); }
        state.hands.push(hand);
        state.lacks.push([]);
    }
    state.pile = all;
    state.line = [];
    state.ends = [-1, -1];
    state.round += 1;
    state.passes = 0;
    state.picked = -1;
    state.gained = 0;
    state.ended = "";
    state.first = -1;
    state.wait = 0.9;
    state.turn = state.starter;
    if state.starter == 0 {
        // The highest double goes down first, or else the heaviest tile
        let best = -1;
        for side in 0..seats { for id in state.hands[side] {
            let t = tiles[id];
            let worth = t[0] + t[1] + if t[0] == t[1] { 100 } else { 0 };
            if worth > best { best = worth; state.first = id; state.turn = side + 1; }
        } }
    }
    state.phase = if two() { "pass" } else { "play" };
    state
}
fn weight(hand) { let tiles = content("tiles"); let n = 0; for id in hand { n += tiles[id][0] + tiles[id][1]; } n }
fn fits_on(tile, ends) { let all = []; for e in 0..2 { if ends[e] < 0 { if e == 1 { all.push(1); } } else if tile[0] == ends[e] || tile[1] == ends[e] { all.push(e); } } all }
fn can_play(side) { let tiles = content("tiles"); for id in this.hands[side - 1] { if !fits_on(tiles[id], this.ends).is_empty() { return true; } } false }

// How long each arm of the line is, to grow the shorter one when it makes no difference
fn arm(end) { let n = 0; for p in this.line { if p.end == end { n += 1; } } n }

fn put(id, end) {
    let side = this.turn;
    let t = content("tiles")[id];
    if this.line.is_empty() { this.ends = t; }
    else if this.ends[0] == this.ends[1] && !(this.picked >= 0) { end = if this.arm(0) < this.arm(1) { 0 } else { 1 }; }
    if !this.line.is_empty() { this.ends[end] = if t[0] == this.ends[end] { t[1] } else { t[0] }; }
    this.line.push(#{ id: id, end: end, by: side });
    let hand = this.hands[side - 1];
    hand.remove(hand.index_of(id));
    this.hands[side - 1] = hand;
    this.passes = 0;
    this.picked = -1;
    this.first = -1;
    sound("click");
    if hand.is_empty() { this.finish(side, "out"); } else { this.next(); }
}
fn next() {
    this.turn = this.after(this.turn);
    this.plan = ();
    this.wait = if is_rival(this.turn) { 0.35 } else { 0.0 };
    if two() { this.phase = "pass"; this.wait = 0.5; }
}
// A tile from the pile. Everybody sees that the side has nothing for either end
fn take() {
    let side = this.turn;
    let id = this.pile.pop();
    this.hands[side - 1].push(id);
    sound("draw");
    let fits = !fits_on(content("tiles")[id], this.ends).is_empty();
    this.learn(side, !fits);
    if this.pile.len() % 3 == 0 { this.say(side, "draw"); }
}
fn learn(side, only) {
    let all = if only { [] } else { this.lacks[side - 1] };
    for n in this.ends { if !all.contains(n) { all.push(n); } }
    this.lacks[side - 1] = all;
}
fn pass_by() {
    this.learn(this.turn, false);
    this.passes += 1;
    this.say(this.turn, "pass");
    sound("no");
    if this.passes >= this.seats() { this.finish(0, "stuck"); } else { this.next(); }
}
fn finish(side, how) {
    let weights = []; let sum = 0;
    for hand in this.hands { let w = weight(hand); weights.push(w); sum += w; }
    if how == "stuck" {
        let least = weights[0]; for w in weights { if w < least { least = w; } }
        let many = 0;
        for i in 0..weights.len() { if weights[i] == least { many += 1; side = i + 1; } }
        if many > 1 { side = 0; }
        sum -= least;
    }
    this.phase = "end";
    this.ended = how;
    this.wait = 0.9;
    this.plan = ();
    this.gained = if side == 0 { 0 } else { sum };
    this.starter = side;
    if side == 0 { sound("no"); return; }
    this.scores[side - 1] += this.gained;
    if this.scores[side - 1] < this.goal() { sound("round"); this.say(side, "round"); return; }
    this.over = true;
    this.won = side;
    if is_rival(side) { this.say(side, "win"); } else if !two() { this.say(2 + random(this.seats() - 1), "lose"); }
    sound(if is_rival(side) { "lose" } else { "win" });
}

/* ---- A demo: it plays by itself, every side as well as the King ---- */
// A tile is raised for a second before it's played, and every other time that both ends would do, it's carried to the one
// chosen. A game against the King, then a table of four, and so on for ever.

fn demo_begin() {
    let games = if this.auto == () { 0 } else { this.auto.games + 1 };
    let next = #{ scores: if games % 2 == 0 { [0, 0] } else { [0, 0, 0, 0] }, round: this.round, starter: 0, over: false, won: 0, quip: "", quip_left: 0.0, quip_by: 2, met: false, plan: () };
    next = deal(next);
    for key in next.keys() { this[key] = next[key]; }
    this.auto = #{ games: games, t: 0.0, on: "", move: (), press: false, part: 0.0, carry: false, carries: 0, dropped: -1 };
}
fn demo_turn(seconds) {
    let side = this.turn;
    if this.auto.move == () {
        let moves = this.moves_of(side);
        if moves.is_empty() {
            // (The Draw button is marked for a moment first, and then it draws or passes)
            if side == 1 { this.auto.press = true; if this.auto.t < 0.8 { return; } }
            this.auto.press = false; this.auto.t = 0.0;
            if this.pile.is_empty() { this.pass_by(); } else { this.take(); this.wait = 0.3; }
            return;
        }
        if this.auto.t < 0.5 { return; }
        this.plan = #{ left: 0.0, moves: moves };
        this.auto.move = this.think();
        this.auto.t = 0.0;
        this.auto.carry = false;
        if side == 1 {
            this.picked = this.auto.move[0];
            if fits_on(content("tiles")[this.picked], this.ends).len() == 2 && this.ends[0] != this.ends[1] { this.auto.carry = this.auto.carries % 2 == 0; this.auto.carries += 1; }
        }
        sound("pick");
        return;
    }
    if this.auto.carry { let p = limit((this.auto.t - 0.5) / 0.7, 0.0, 1.0); this.auto.part = p * p * (3.0 - 2.0 * p); }
    if this.auto.t < if this.auto.carry { 1.4 } else { 1.0 } { return; }
    let move = this.auto.move;
    this.auto.move = (); this.auto.t = 0.0; this.auto.part = 0.0;
    this.auto.dropped = if this.auto.carry { move[0] } else { -1 };
    this.auto.carry = false;
    if side == 1 { this.picked = move[0]; }
    this.put(move[0], move[1]);
}
fn demo_frame(seconds) {
    if this.auto == () { this.demo_begin(); }
    this.auto.t += seconds;
    this.rival_frame(seconds);
    if !this.met { this.met = true; this.say(2, "start"); return true; }
    let now = this.phase + this.turn + "." + this.line.len();
    if this.auto.on != now { this.auto.on = now; this.auto.t = 0.0; }
    if this.wait > 0.0 { this.wait -= seconds; return true; }
    if this.first >= 0 { this.put(this.first, 1); return true; }
    if this.phase == "end" {
        if this.over { if this.auto.t > 6.0 { this.demo_begin(); } }
        else if this.auto.t > 4.0 { this.on_spot("ready"); }
        return true;
    }
    this.demo_turn(seconds);
    true
}

fn on_frame(seconds) {
    if demo() { return this.demo_frame(seconds); }
    let more = this.rival_frame(seconds);
    if !this.met { this.met = true; this.say(2, "start"); return true; }
    if this.wait > 0.0 { this.wait -= seconds; return true; }
    if this.first >= 0 { this.put(this.first, 1); return true; }
    if this.phase != "play" { return more; }
    if !is_rival(this.turn) { return more; }
    if this.plan == () {
        let moves = this.moves_of(this.turn);
        if moves.is_empty() {
            if this.pile.is_empty() { this.pass_by(); } else { this.take(); this.wait = 0.45; }
            return true;
        }
        this.plan = #{ left: 0.75, moves: moves };
    }
    this.plan.left -= seconds;
    let to = this.think();
    if to != () && this.plan.left <= 0.0 { this.put(to[0], to[1]); }
    true
}

/* ---- The rivals ---- */
// Sprig plays anything. Granny Marl likes heavy tiles, doubles, and to keep some of every number. The King counts too: from
// the tiles he has seen, and what the next one is known to lack, how likely it is that they'll have to draw.

fn moves_of(side) {
    let tiles = content("tiles");
    let all = [];
    for id in this.hands[side - 1] { for end in fits_on(tiles[id], this.ends) { if end == 1 || this.ends[0] != this.ends[1] { all.push([id, end]); } } }
    all
}
fn think() {
    let moves = this.plan.moves;
    let skill = if demo() { 3 } else { level().skills[this.turn - 2] };
    if moves.len() == 1 { return moves[0]; }
    if skill == 1 { return if this.plan.left > 0.0 { () } else { pick(moves) }; }
    let tiles = content("tiles");
    let best = moves[0]; let most = -10000.0;
    for m in moves { let w = this.worth(tiles, m, skill == 3); if w > most { most = w; best = m; } }
    best
}
// How good a move is: the dots it's rid of, how likely the next one has nothing for either end, and what still fits after
fn worth(tiles, move, counts) {
    let id = move[0]; let t = tiles[id];
    let ends = this.ends;
    ends[move[1]] = if t[0] == ends[move[1]] { t[1] } else { t[0] };
    let l = ends[0]; let r = ends[1];
    let hand = this.hands[this.turn - 1];
    let worth = t[0] + t[1] + if t[0] == t[1] { 4.0 } else { 0.0 };
    // Which numbers are left to go on with
    let kinds = [];
    let stay = 0;
    for i in hand { if i == id { continue; } let a = tiles[i][0]; let b = tiles[i][1]; if a == l || b == l || a == r || b == r { stay += 1; } if !kinds.contains(a) { kinds.push(a); } if !kinds.contains(b) { kinds.push(b); } }
    worth += min(stay, 3) * 3.0 + kinds.len() * 2.0;
    if !counts { return worth; }
    // What nobody has shown: each tile is as likely as another, but for what the next one lacks
    let next = this.after(this.turn);
    let lacks = this.lacks[next - 1];
    let gone = this.line.map(|p| p.id);
    let could = 0; let fit = 0;
    for i in 0..28 {
        if hand.contains(i) || gone.contains(i) { continue; }
        let a = tiles[i][0]; let b = tiles[i][1];
        if lacks.contains(a) || lacks.contains(b) { continue; }
        could += 1;
        if a == l || b == l || a == r || b == r { fit += 1; }
    }
    let none = 1.0;
    for k in 0..this.hands[next - 1].len() { none *= limit((could - fit - k) * 1.0 / max(could - k, 1), 0.0, 1.0); }
    worth += none * 30.0;
    worth
}
/* ---- The table ---- */
// The camera is flat, 12.8 across the view. The line runs from the middle: its right arm goes along to the edge, turns down,
// and comes back, and its left arm does the same up. A half tile is 1 across.

fn across() { 12.8 }
fn slant() { 0.8 }
// On a phone held sideways: the table and the rivals, and beside them the words, the plates, the pile, and your own tiles
fn sideways() { [[0.0, 0.195, 1.0, 0.98], [0.02, 0.015, 0.96, 0.085], [0.02, 0.1, 0.96, 0.092], [0.03, 1.176, 0.94, 0.096], [0.0, 1.285, 1.0, 0.315]] }
// How large the table shows, and where the scene's middle does
fn table_seen() { let part = shown_part(0); if part == () { [1.0, 0.5, 0.8] } else { [part[2], part[0] + 0.5 * part[2], part[1] + (0.8 - 0.195) * part[2]] } }
fn look() {
    let t = table_seen(); let wide = across() / t[0]; let x = (0.5 - t[1]) * wide; let up = (t[2] - 0.8) * wide;
    camera_flat(x, 16.0 + up * 0.6, 12.0 - up * 0.8, x, up * 0.6, up * -0.8, wide);
}
// Where a place among your own tiles is in the scene, and its size: with the parts side by side, they lie beside the table
fn hand_seen(p) {
    let part = shown_part(4); if part == () { return p; }
    let t = table_seen(); let wide = across() / t[0];
    [(part[0] + to_x(p[0]) * part[2] - t[1]) * wide, (part[1] + (to_y(p[1]) - 1.285) * part[2] - t[2]) * wide / slant(), p[2] * part[2] / t[0]]
}
fn to_x(x) { 0.5 + x / across() }
fn to_y(z) { 0.8 + z * slant() / across() }

// Where everything in a line lies, #{ x, z, turn } each, and how far up and down it reaches
fn lay(line) {
    let tiles = content("tiles");
    let all = []; let low = -1.0; let high = 1.0;
    let ends = [-1, -1];
    // For each arm, as if it were the right one: its end, its row, and which way it runs
    let arms = [];
    for p in line {
        let t = tiles[p.id];
        let double = t[0] == t[1];
        if all.is_empty() {
            all.push(#{ x: 0.0, z: 0.0, turn: if double { 90 } else { 0 } });
            ends = t;
            let e = if double { 0.5 } else { 1.0 };
            arms = [[e, 0.0, 1.0], [e, 0.0, 1.0]];
            continue;
        }
        let arm = arms[p.end];
        let near = ends[p.end];
        // (Its first half is the one on its left as it's made)
        let turn = if t[0] == near { 0 } else { 180 };
        ends[p.end] = if t[0] == near { t[1] } else { t[0] };
        let room = 6.0 - arm[0] * arm[2];
        let x = 0.0; let z = arm[1];
        if double && room >= 3.0 { x = arm[0] + arm[2] * 0.5; turn = 90; arm[0] += arm[2]; }
        else if room >= 2.0 { x = arm[0] + arm[2]; if arm[2] < 0.0 { turn += 180; } arm[0] += arm[2] * 2.0; }
        else { x = arm[0] - arm[2] * 0.5; z += 1.6; turn -= 90; arm[0] -= arm[2]; arm[1] += 2.2; arm[2] = -arm[2]; }
        arms[p.end] = arm;
        if p.end == 0 { x = -x; z = -z; turn += 180; }
        if z - 1.0 < low { low = z - 1.0; }
        if z + 1.0 > high { high = z + 1.0; }
        all.push(#{ x: x, z: z, turn: turn });
    }
    #{ all: all, low: low, high: high }
}
fn table_middle() { -0.35 }
// Where a line's tile goes on the table once it's shrunk and moved to fit: x, z, and size
fn fitted(laid, i) {
    let size = min(1.0, 10.6 / (laid.high - laid.low));
    let p = laid.all[i];
    let off = if laid.high - laid.low < 10.6 { limit(0.0, laid.high - 5.3, laid.low + 5.3) } else { (laid.high + laid.low) / 2.0 };
    [p.x * size, table_middle() + (p.z - off) * size, size]
}

// Your tiles, or the viewer's, at the bottom: x, z, and size for each
fn hand_place(i, many) {
    let cols = if many <= 7 { 7 } else if many <= 20 { max(7, (many + 1) / 2) } else { (many + 2) / 3 };
    let rows = (many + cols - 1) / cols;
    let size = min(11.9 / cols * 0.92, if rows == 1 { 1.65 } else { 4.1 / rows / 2.12 });
    let row = i / cols;
    let here = min(cols, many - row * cols);
    // (z is on the ground, where 1 looks as deep as `slant`)
    [(i % cols - (here - 1) / 2.0) * size * 1.09, 9.7 + (row - (rows - 1) / 2.0) * size * 2.12 / slant(), size]
}
fn viewer() { if two() { this.turn } else { 1 } }
fn button_box() { #{ id: "draw", x: 0.56, y: 1.18, w: 0.4, h: 0.085, label: if this.pile.is_empty() { "Pass" } else { "Draw, " + this.pile.len() + " left" } } }

fn my_turn() { this.phase == "play" && this.first < 0 && this.wait <= 0.0 && !is_rival(this.turn) }
fn spots() {
    if this.over { return []; }
    if this.phase == "pass" { return if this.wait > 0.0 || this.first >= 0 { [] } else { [#{ id: "ready", x: 0.2, y: 1.38, w: 0.6, h: 0.13, label: this.look_of(this.turn).who + " is ready" }] }; }
    if this.phase == "end" { return if this.wait > 0.0 || this.first >= 0 { [] } else { [#{ id: "ready", x: 0.52, y: 1.176, w: 0.44, h: 0.092, label: "Next round" }] }; }
    if !this.my_turn() { return []; }
    let tiles = content("tiles");
    let hand = this.hands[this.turn - 1];
    if !this.can_play(this.turn) { return [this.button_box()]; }
    let all = [];
    for i in 0..hand.len() {
        let t = tiles[hand[i]];
        if fits_on(t, this.ends).is_empty() { continue; }
        let p = hand_place(i, hand.len());
        let w = p[2] / across(); let h = w * 2.0;
        all.push(#{ id: "t" + hand[i], x: to_x(p[0]) - w / 2.0, y: to_y(p[1]) - h / 2.0, w: w, h: h, drag: true, label: "Tile " + t[0] + " and " + t[1] });
    }
    let held = drag();
    let id = if held != () && held.id.starts_with("t") { parse_int(held.id.sub_string(1)) } else { this.picked };
    if id >= 0 { for e in fits_on(tiles[id], this.ends) {
        let p = this.end_place(id, e);
        let w = p[2] * 2.2 / across();
        all.push(#{ id: "end" + e, x: to_x(p[0]) - w / 2.0, y: to_y(p[1]) - w * 0.45, w: w, h: w * 0.9, label: (if e == 0 { "The upper end, " } else { "The lower end, " }) + this.ends[e] });
    } }
    all
}
// Where a tile would lie at an end
fn end_place(id, end) { let line = this.line; line.push(#{ id: id, end: end, by: 1 }); let laid = lay(line); let p = fitted(laid, line.len() - 1); p.push(laid.all[line.len() - 1].turn); p }

fn done() { if two() { "fresh" } else { true } }
fn on_spot(id) {
    if id == "ready" {
        if this.wait > 0.0 || this.over || this.first >= 0 { return false; }
        sound("pick");
        if this.phase == "pass" { this.phase = "play"; return done(); }
        if this.phase == "end" { this.starter = if this.starter == 0 { this.after(this.turn) } else { this.starter }; this.next_deal(); return "fresh"; }
        return false;
    }
    if !this.my_turn() { return false; }
    if id == "draw" {
        if this.can_play(this.turn) { return false; }
        if this.pile.is_empty() { this.pass_by(); } else { this.take(); }
        return done();
    }
    if id.starts_with("end") { if this.picked < 0 { return false; } let end = parse_int(id.sub_string(3)); this.put(this.picked, end); return done(); }
    if !id.starts_with("t") { return false; }
    let tile = parse_int(id.sub_string(1));
    if !this.hands[this.turn - 1].contains(tile) { return false; }
    let ends = fits_on(content("tiles")[tile], this.ends);
    if ends.is_empty() { sound("no"); return false; }
    if ends.len() == 1 || this.ends[0] == this.ends[1] { this.picked = -1; this.put(tile, ends[ends.len() - 1]); return done(); }
    this.picked = if this.picked == tile { -1 } else { tile };
    sound("pick");
    "keep"
}
fn next_deal() { let next = deal(this); for key in next.keys() { this[key] = next[key]; } }
fn on_drop(id, over) {
    if !id.starts_with("t") || !over.starts_with("end") || !this.my_turn() { return false; }
    let tile = parse_int(id.sub_string(1)); let end = parse_int(over.sub_string(3));
    if !this.hands[this.turn - 1].contains(tile) || !fits_on(content("tiles")[tile], this.ends).contains(end) { return false; }
    this.picked = tile;
    this.put(tile, end);
    done()
}
fn on_key(key) { if key == "d" && this.my_turn() && !this.can_play(this.turn) { this.on_spot("draw") } else { false } }

/* ---- Telling ---- */

fn does(side, you, they) { let who = this.look_of(side).who; who + " " + if who == "You" { you } else { they } }
fn finished() { if demo() || !this.over || this.wait > 0.0 { false } else { #{ won: !is_rival(this.won), text: this.does(this.won, "win", "wins") + " with " + counted(this.scores[this.won - 1], "point") + "!" } } }
fn told() {
    let who = this.look_of(this.turn).who;
    if this.over { return if demo() { who_wins(this.look_of(this.won).who) } else { "The game is over" }; }
    if this.phase == "end" {
        if this.starter == 0 { return "Stuck, and nobody is lightest"; }
        return (if this.ended == "stuck" { "Stuck! " } else { "" }) + this.does(this.starter, "get", "gets") + " " + this.gained + (if this.gained == 1 { " point" } else { " points" });
    }
    if this.first >= 0 { return this.does(this.turn, "have the highest double", "has the highest double"); }
    if this.phase == "pass" { return "Pass the phone to " + who; }
    if is_rival(this.turn) { return who + (if this.plan == () { " is looking…" } else { " is thinking…" }); }
    if demo() { return who + " is thinking…"; }
    if this.picked >= 0 { return "Which end?"; }
    if !this.can_play(this.turn) { return if this.pile.is_empty() { "Nothing fits, and the pile is empty" } else { "Nothing fits. Draw a tile" }; }
    if two() { who + "'s turn" } else { "Your turn" }
}
fn who_wins(who) { who + " wins the game!" }
fn status() { if this.over { "" } else { this.told() } }

/* ---- Drawing ---- */

fn dots(n, x) {
    let far = 0.27;
    for p in pip_places(n) { solid_ball(#{ x: x + p[1] * far, y: 0.4, z: p[0] * far, w: 0.24, h: 0.13, d: 0.24, color: "p" + n }); }
}
fn make_tile(id) {
    if !model("tile" + id) { return; }
    let t = content("tiles")[id];
    solid_block(#{ y: 0.21, w: 1.92, h: 0.4, d: 0.94, round: 0.13, color: "tile" });
    solid_block(#{ y: 0.41, w: 0.045, h: 0.03, d: 0.7, round: 0.01, color: "groove" });
    solid_ball(#{ y: 0.41, w: 0.15, h: 0.09, d: 0.15, color: "gold" });
    dots(t[0], -0.48);
    dots(t[1], 0.48);
    end_model();
}
fn draw_place() {
    if model("back") { solid_block(#{ y: 0.55, w: 0.6, h: 1.1, d: 0.26, round: 0.1, color: "backs" }); solid_star(#{ y: 0.58, z: 0.13, w: 0.36, h: 0.36, d: 0.06, color: "gold" }); end_model(); }
    if model("place") {
        solid_block(#{ y: -2.0, w: 40, h: 1, d: 60, color: "ground", look: "grass" });
        for i in 0..40 {
            let x = (luck(i) - 0.5) * 13.5; let z = if i % 3 == 0 { -8.4 - luck(i + 50) * 3.0 } else { 7.6 + luck(i + 50) * 5.5 };
            let c = ["light", "gold", "petal"][i % 3];
            for k in 0..5 { let a = k * 1.2566; solid_ball(#{ x: x + cos(a) * 0.17, y: -1.4, z: z + sin(a) * 0.17, w: 0.22, h: 0.1, d: 0.22, color: c }); }
            solid_ball(#{ x: x, y: -1.36, z: z, w: 0.17, h: 0.13, d: 0.17, color: if c == "gold" { "light" } else { "gold" } });
        }
        // A glass table on a slab of rock, its top set a step lower than its edge
        solid_block(#{ y: -1.2, z: -0.1, w: 13.4, h: 0.8, d: 14.0, round: 0.35, color: "slab", look: "rock" });
        solid_block(#{ y: -0.45, z: -0.35, w: 12.5, h: 0.9, d: 11.5, round: 0.2, color: "table" });
        for k in 0..3 { solid_block(#{ y: 0.003 + k * 0.002, z: -0.35, w: 11.4 - k * 3.4, h: 0.01, d: 10.6 - k * 3.4, turn: 0, round: 0, color: if k % 2 == 0 { "table2" } else { "table" } }); }
        for side in [-1, 1] {
            solid_block(#{ x: side * 6.27, y: -0.2, z: -0.35, w: 0.3, h: 0.95, d: 12.0, round: 0.12, color: "edge", look: "jelly" });
            solid_block(#{ z: -0.35 + side * 5.85, y: -0.2, w: 12.8, h: 0.95, d: 0.3, round: 0.12, color: "edge", look: "jelly" });
            for end in [-1, 1] { solid_ball(#{ x: side * 6.2, y: 0.3, z: -0.35 + end * 5.8, size: 0.5, color: "gold" }); }
        }
        end_model();
    }
    solid_model("place", #{});
}

// A plate with who it is and how many points
fn plate(side, x, y, w) {
    let look = this.look_of(side);
    let on = this.turn == side && !this.over && this.phase != "end" || this.over && this.won == side;
    rect(x, y, w, 0.078, 0.038, if on { look.color } else { "shade" });
    if on { frame(x, y, w, 0.078, 0.038, 0.006, fade("#ffffff", 0.75)); }
    let mark = "" + glide("score" + side, this.scores[side - 1]).round().to_int();
    text_left(look.who, x + 0.03, y + 0.041, fits(look.who, w - 0.11, 0.04), "light");
    text(mark, x + w - 0.042, y + 0.041, 0.048, "light");
}

fn draw_rival(side) {
    let others = this.seats() - 1;
    let look = this.look_of(side);
    let wide = across() / others;
    let x = if two() { 0.0 } else { -across() / 2.0 + wide * (side - 1.5) };
    let on = this.turn == side && this.phase == "play";
    let glad = this.phase == "end" && this.starter == side;
    let sad = this.phase == "end" && !glad;
    let hop = if on { abs(wave(3.0, 0)) * 0.15 } else { 0.0 };
    solid_goo(#{ name: "rival" + side, x: x, y: -1.05 + hop, z: -7.65, size: 2.6, tilt: -14, color: look.color, eyes: look.eyes, mood: if glad || this.quip != "" && this.quip_by == side { "joy" } else if sad { "sad" } else { "" }, look_y: if on { 0.8 } else { 0.3 } });
    let hat = on_screen(x, 2.15 + hop, -7.5);
    if look.hat != () { sign(look.hat, hat.x - 0.045, hat.y - 0.055, 0.09, 0.09, look.hat_color ?? "light"); }
    let hand = this.hands[side - 1];
    let many = hand.len();
    let step = min(0.68, (wide - 0.9) / max(many, 1));
    for i in 0..many {
        let hx = x + (i - (many - 1) / 2.0) * step;
        // (They only turn round when the round is over)
        if this.phase == "end" { make_tile(hand[i]); let s = min(0.78, step * 1.1); solid_model("tile" + hand[i], #{ x: hx, y: 0.75, z: -5.75, turn: 90, roll: -37, size: s }); }
        // (A demo raises the one it's about to play)
        else {
            let picked = on && this.auto != () && this.auto.move != () && this.auto.move[0] == hand[i];
            solid_model("back", #{ x: hx, y: glide("back" + side + "." + hand[i], if picked { 0.55 } else { 0.05 }), z: -5.95 + i * 0.004, turn: (i * 7 % 5) - 2 });
        }
    }
}

fn draw() {
    look();
    draw_place();
    let me = this.viewer();
    for side in 1..=this.seats() { if side != me { this.draw_rival(side); } }
    // The line
    let laid = lay(this.line);
    for i in 0..this.line.len() {
        let p = this.line[i];
        let key = "r" + this.round + "t" + p.id;
        make_tile(p.id);
        let to = fitted(laid, i);
        let g = grow(key);
        let others = this.seats() - 1;
        let from = if this.auto != () && this.auto.dropped == p.id { to } else if p.by == me { hand_seen([0.0, 8.5, 1.0]) } else { [if two() { 0.0 } else { -across() / 2.0 + across() / others * (p.by - 1.5) }, -6.0] };
        let x = glide("x" + key, to[0]); let z = glide("z" + key, to[1]);
        if i == this.line.len() - 1 && this.phase != "end" { solid_block(#{ x: x, y: 0.02, z: z, w: (if laid.all[i].turn % 180 == 0 { 2.1 } else { 1.12 }) * to[2], h: 0.03, d: (if laid.all[i].turn % 180 == 0 { 1.12 } else { 2.1 }) * to[2], round: 0.01, color: fade("gold", g) }); }
        solid_model("tile" + p.id, #{ x: from[0] + (x - from[0]) * g, y: 0.03 + sin(limit(g, 0.0, 1.0) * 3.14159) * 1.5, z: from[1] + (z - from[1]) * g, turn: laid.all[i].turn, size: glide("s" + key, to[2]) });
    }
    // Your own tiles, and where the one you picked could go
    let tiles = content("tiles");
    let hand = this.hands[me - 1];
    let mine = this.my_turn();
    let held = drag();
    let hidden = this.phase == "pass";
    for i in 0..hand.len() {
        let id = hand[i];
        let p = hand_seen(hand_place(i, hand.len()));
        let key = "h" + this.round + "t" + id;
        if hidden { solid_model("back", #{ x: p[0], y: -0.6, z: p[1] - 0.4, size: p[2] * 1.5 }); continue; }
        make_tile(id);
        let can = mine && !fits_on(tiles[id], this.ends).is_empty();
        let up = glide("u" + key, if can { if this.picked == id { 0.34 } else { 0.16 } } else { 0.0 });
        let x = glide("x" + key, p[0]); let z = glide("z" + key, p[1]) - up;
        if held != () && held.id == "t" + id { let at = hand_place(i, hand.len()); at = on_ground(to_x(at[0]) + held.dx, to_y(at[1]) + held.dy, 0.0); x = at.x; z = at.z; up += 1.0; }
        if this.auto != () && this.auto.carry && this.auto.move != () && this.auto.move[0] == id {
            let to = this.end_place(id, this.auto.move[1]);
            x += (to[0] - x) * this.auto.part; z += (to[1] - z) * this.auto.part; up += this.auto.part;
        }
        if can { solid_block(#{ x: x, y: -0.3 + up, z: z + 0.1, w: p[2] * 1.06, h: 0.06, d: p[2] * 2.06, tilt: 37, round: 0.03, color: "gold" }); }
        solid_model("tile" + id, #{ x: x, y: -0.28 + up, z: z, turn: 90, roll: -37, size: glide("s" + key, p[2]) });
    }
    let id = if held != () && held.id.starts_with("t") { parse_int(held.id.sub_string(1)) } else { this.picked };
    if mine && id >= 0 { for e in fits_on(tiles[id], this.ends) {
        let p = this.end_place(id, e);
        let flat = p[3] % 180 == 0;
        solid_block(#{ x: p[0], y: 0.16, z: p[1], w: (if flat { 2.0 } else { 1.0 }) * p[2], h: 0.2 + 0.08 * wave(3.0, 0), d: (if flat { 1.0 } else { 2.0 }) * p[2], round: 0.08, color: mix("gold", "light", 0.25 + 0.25 * wave(3.0, 0)) });
    } }
    // Words
    let words = if this.quip != "" { this.quip } else { this.told() };
    let bubble = this.quip != "";
    let size = fits(words, 0.84, 0.042);
    let w = if bubble { 0.94 } else { min(words.len() * size * 0.55 + 0.09, 0.94) };
    rect(0.5 - w / 2.0, 0.02, w, 0.074, 0.036, if bubble { "panel" } else { "shade" });
    text(words, 0.5, 0.058, size, if bubble { "ink" } else { "light" });
    let others = this.seats() - 1;
    let k = 0;
    for side in 1..=this.seats() { if side != me {
        let wide = 0.94 / others;
        let w = min(wide - 0.015, 0.44);
        let x = 0.03 + wide * (k + 0.5) - w / 2.0;
        if bubble && this.quip_by == side { plain_rect(x + w / 2.0 - 0.015, 0.08, 0.03, 0.03, 0.004, "panel", 45); }
        this.plate(side, x, 0.108, w);
        k += 1;
    } }
    this.plate(me, 0.04, 1.183, 0.4);
    if this.phase == "play" {
        let b = this.button_box();
        if mine && !this.can_play(me) { draw_button(b, if this.pile.is_empty() { "Pass" } else { "Draw (" + this.pile.len() + ")" }, "button", true); }
        if this.auto != () && this.auto.press { frame(b.x - 0.012, b.y - 0.012, b.w + 0.024, b.h + 0.024, 0.05, 0.012, "gold"); }
        if !(mine && !this.can_play(me)) { rect(b.x, b.y + 0.003, b.w, 0.078, 0.038, "shade"); text(if this.pile.is_empty() { "Pile is empty" } else { "Pile: " + this.pile.len() }, b.x + b.w / 2.0, b.y + 0.044, 0.04, "light"); }
    }
    text("First to " + this.goal(), 0.5, 1.153, 0.034, "light");
    for b in this.spots() { if b.id == "ready" { draw_button(b, if this.phase == "pass" { "I'm " + this.look_of(this.turn).who } else { "Next round" }, if this.phase == "pass" { this.look_of(this.turn).color } else { "button" }, true); } }
}
