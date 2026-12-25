// Goo Match. `cells` holds a piece in each cell, or () for none: #{ k, s, id }, where k is its kind and s what it has become:
// "" for nothing, "row", "col", "bomb", or "rain". `slime` is the goo under the pieces.

fn rows() { 8 }
fn cols() { 7 }

fn start(puzzle) {
    let game = #{
        stage: 1, cells: [], slime: [], goals: [], moves: 0, next_id: 0, phase: "rest", time: 0.0, chosen: (), using: "", chain: 0,
        swapped: [], tools: #{ hammer: 2, swirl: 2, brush: 1 }, gift: "", n_hammer: "", n_swirl: "", n_brush: "", idle: 0.0, hint: []
    };
    game.set_stage();
    game
}

fn kinds() { if this.stage < 3 { 5 } else { 6 } }

fn piece(k) { this.next_id += 1; #{ k: k, s: "", id: this.next_id } }

/* ---- A new board ---- */

// Which colors are wanted, and where goo lies when there's some to wash off. (See Levels in Fabric Creator Web)
fn make(plan) {
    let kinds = if plan.number < 3 { 5 } else { 6 };
    let wet = [];
    // The same shape can lie at either side, or upside down
    let side = random(2) == 0;
    let over = random(2) == 0;
    for r in 0..rows() {
        let row = [];
        for c in 0..cols() {
            let x = if side { c } else { cols() - 1 - c };
            let y = if over { r } else { rows() - 1 - r };
            row.push(switch plan.shape {
                "floor" => r > 4,
                "checks" => (r + c) % 2 == 0 && r > 1,
                "sides" => r > 1 && (c < 2 || c > 4),
                "diamond" => abs(r - 4) + abs(c - 3) < 4,
                "ring" => r > 0 && r < 7 && c > 0 && c < 6 && (r < 3 || r > 4 || c < 2 || c > 4) && (r == 1 || r == 6 || c == 1 || c == 5),
                "cross" => (r > 2 && r < 5) || c == 3,
                "stripes" => r % 3 == 1,
                "columns" => c % 2 == 1 && r > 0,
                "stairs" => y >= x + 1 && y < x + 4,
                "hill" => y > 2 && x <= y - 2,
                "heart" => [[1, 2, 4, 5], [0, 1, 2, 3, 4, 5, 6], [1, 2, 3, 4, 5], [2, 3, 4], [3], [], [], []][max(r - 1, 0)].contains(c) && r > 0,
                "eyes" => (r > 0 && r < 4 && (c < 3 || c > 3) && c > 0 && c < 6) || (r == 6 && c > 0 && c < 6),
                _ => (y / 2 + x / 2) % 2 == 0
            });
        }
        wet.push(row);
    }
    #{ first: random(kinds), step: 1 + random(2), wet: wet }
}

fn set_stage() {
    this.more = 0;
    let n = this.stage;
    let kinds = this.kinds();
    this.goals = [];
    let level = make_level(n);
    let first = level.first;
    let count = if n == 1 { 2 } else { 3 };
    let each = 14 + min(n / 2, 8);
    for i in 0..count { this.goals.push(#{ k: (first + i * level.step) % kinds, left: if i == 2 { each - 3 } else { each } }); }
    this.slime = table(rows(), cols(), 0);
    if n % 3 == 0 {
        // A level with goo to wash off, in place of its last goal
        let much = 0;
        for r in 0..rows() { for c in 0..cols() {
            if level.wet[r][c] { this.slime[r][c] = 1; much += 1; }
        } }
        this.goals[2] = #{ k: -1, left: much };
    }
    this.moves = 20 + min(n, 14) / 2 + (if n % 3 == 0 { 15 } else { 0 });
    this.fill_board();
    this.phase = "rest";
    this.chosen = ();
    this.using = "";
    this.idle = 0.0;
    this.hint = [];
}

// A board with no lines on it yet, and at least one move
fn fill_board() {
    loop {
        this.cells = table(rows(), cols(), ());
        for r in 0..rows() { for c in 0..cols() {
            let k = random(this.kinds());
            while (c > 1 && this.cells[r][c - 1].k == k && this.cells[r][c - 2].k == k) || (r > 1 && this.cells[r - 1][c].k == k && this.cells[r - 2][c].k == k) { k = (k + 1) % this.kinds(); }
            this.cells[r][c] = this.piece(k);
        } }
        if this.find_move() != () { return; }
    }
}

/* ---- Finding lines ---- */

fn kind_at(r, c) {
    if r < 0 || c < 0 || r >= rows() || c >= cols() { return -9; }
    let p = this.cells[r][c];
    if p == () || p.s == "rain" { -9 } else { p.k }
}

// How many alike there are from a cell, going one way
fn run(r, c, dr, dc) {
    let k = this.kind_at(r, c);
    let n = 0;
    if k == -9 { return 0; }
    while this.kind_at(r + dr * (n + 1), c + dc * (n + 1)) == k { n += 1; }
    n
}

fn makes_line(r, c) {
    this.run(r, c, 0, 1) + this.run(r, c, 0, -1) > 1 || this.run(r, c, 1, 0) + this.run(r, c, -1, 0) > 1
}

fn trade(a, b) {
    let p = this.cells[a[0]][a[1]];
    this.cells[a[0]][a[1]] = this.cells[b[0]][b[1]];
    this.cells[b[0]][b[1]] = p;
}

fn would_match(a, b) {
    let p = this.cells[a[0]][a[1]];
    let q = this.cells[b[0]][b[1]];
    if p == () || q == () { return false; }
    if p.s == "rain" || q.s == "rain" || (p.s != "" && q.s != "") { return true; }
    this.trade(a, b);
    let line = this.makes_line(a[0], a[1]) || this.makes_line(b[0], b[1]);
    this.trade(a, b);
    line
}

fn find_move() {
    for r in 0..rows() { for c in 0..cols() {
        if c + 1 < cols() && this.would_match([r, c], [r, c + 1]) { return [[r, c], [r, c + 1]]; }
        if r + 1 < rows() && this.would_match([r, c], [r + 1, c]) { return [[r, c], [r + 1, c]]; }
    } }
    ()
}

/* ---- Playing ---- */

fn beside(a, b) { abs(a[0] - b[0]) + abs(a[1] - b[1]) == 1 }

fn try_swap(a, b) {
    this.chosen = ();
    this.hint = [];
    this.idle = 0.0;
    if !beside(a, b) { return; }
    if !this.would_match(a, b) {
        this.trade(a, b);
        this.swapped = [a, b];
        this.phase = "back";
        this.time = 0.16;
        sound("no");
        return;
    }
    this.trade(a, b);
    this.moves -= 1;
    this.chain = 0;
    this.swapped = [b, a];
    this.phase = "swap";
    this.time = 0.17;
    sound("swap");
}

fn on_drag(row, col, first) {
    if this.phase != "rest" || this.using != "" { return false; }
    if first { this.chosen = [row, col]; return true; }
    if this.chosen == () { return false; }
    this.try_swap(this.chosen, [row, col]);
    true
}

fn on_drag_end() { this.chosen = (); true }

fn on_tap(row, col) {
    if this.phase == "won" || this.phase == "lost" { this.go_on(); return true; }
    if this.phase != "rest" { return false; }
    this.idle = 0.0;
    if this.using != "" { this.use_tool(row, col); return true; }
    if this.chosen == () { this.chosen = [row, col]; }
    else if this.chosen == [row, col] { this.chosen = (); }
    else if beside(this.chosen, [row, col]) { this.try_swap(this.chosen, [row, col]); }
    else { this.chosen = [row, col]; }
    true
}

fn on_button(id) {
    if this.phase == "won" || this.phase == "lost" { this.go_on(); return true; }
    if this.phase != "rest" || this.tools[id] < 1 { return false; }
    this.chosen = ();
    if id == "swirl" {
        this.tools.swirl -= 1;
        this.mix_up();
    } else { this.using = if this.using == id { "" } else { id }; }
    sound("swap");
    true
}

fn lit(id) { this.using == id }

fn use_tool(row, col) {
    let tool = this.using;
    let p = this.cells[row][col];
    this.using = "";
    if tool == "brush" && p.s == "rain" { return; }
    this.tools[tool] -= 1;
    if tool == "brush" {
        this.cells[row][col].s = "rain";
        sound("make");
        return;
    }
    this.chain = 0;
    this.clear([[row, col]], []);
}

// The same pieces in other places, with no lines and at least one move
fn mix_up() {
    loop {
        let all = [];
        for r in 0..rows() { for c in 0..cols() { all.push(this.cells[r][c]); } }
        all = shuffled(all);
        for r in 0..rows() { for c in 0..cols() { this.cells[r][c] = all[r * cols() + c]; } }
        let fine = this.find_move() != ();
        for r in 0..rows() { if fine { for c in 0..cols() { if this.makes_line(r, c) {
            // (A line is broken by changing one of its pieces)
            this.cells[r][c].k = (this.cells[r][c].k + 1) % this.kinds();
            if this.makes_line(r, c) { fine = false; }
        } } } }
        if fine && this.find_move() != () { return; }
    }
}

/* ---- Clearing ---- */

fn on_frame(seconds) {
    if this.phase == "rest" {
        this.idle += seconds;
        if this.idle > 7.0 && this.hint == [] { let m = this.find_move(); if m != () { this.hint = m; } }
        // (Nothing moves once the hint has nodded for a while)
        return this.idle < 10.0;
    }
    if this.phase == "won" || this.phase == "lost" { return false; }
    this.time -= seconds;
    if this.time > 0.0 { return true; }
    switch this.phase {
        "back" => { this.trade(this.swapped[0], this.swapped[1]); this.phase = "rest"; }
        "swap" => { if !this.special_swap() { this.find_lines(); } }
        "clear" => this.fall(),
        "fall" => this.find_lines(),
        _ => {}
    }
    true
}

// Two that have become something, swapped with each other, or a rainbow with anything
fn special_swap() {
    let a = this.swapped[0];
    let b = this.swapped[1];
    let p = this.cells[a[0]][a[1]];
    let q = this.cells[b[0]][b[1]];
    let gone = [a, b];
    if p.s == "rain" || q.s == "rain" {
        let other = if p.s == "rain" { q } else { p };
        for r in 0..rows() { for c in 0..cols() {
            if other.s == "rain" || this.kind_at(r, c) == other.k {
                // A rocket or a bomb gives every piece of its color the same
                if other.s != "rain" && other.s != "" && this.cells[r][c].s == "" { this.cells[r][c].s = if other.s == "bomb" { "bomb" } else if (r + c) % 2 == 0 { "row" } else { "col" }; }
                gone.push([r, c]);
            }
        } }
        // (The rainbows themselves are spent)
        for at in [a, b] { if this.cells[at[0]][at[1]].s == "rain" { this.cells[at[0]][at[1]].s = "used"; } }
    } else if p.s != "" && q.s != "" {
        let wide = if p.s == "bomb" && q.s == "bomb" { 2 } else if p.s == "bomb" || q.s == "bomb" { 1 } else { 0 };
        for r in 0..rows() { for c in 0..cols() {
            let near_r = abs(r - a[0]) <= wide;
            let near_c = abs(c - a[1]) <= wide;
            let near = if wide == 2 { near_r && near_c } else { near_r || near_c };
            if near { gone.push([r, c]); }
        } }
    } else { return false; }
    this.clear(gone, []);
    true
}

fn find_lines() {
    let gone = [];
    let made = [];
    for r in 0..rows() { for c in 0..cols() {
        if this.kind_at(r, c) == -9 { continue; }
        let across = this.run(r, c, 0, 1) + this.run(r, c, 0, -1) + 1;
        let down = this.run(r, c, 1, 0) + this.run(r, c, -1, 0) + 1;
        if across < 3 && down < 3 { continue; }
        gone.push([r, c]);
        // The longest lines and corners become something, once each: where the swap was, or their first piece
        let here = this.chain == 0 && this.swapped.contains([r, c]);
        if across > 4 || down > 4 { made.push(#{ at: [r, c], s: "rain", much: if here { 9 } else { 6 } }); }
        else if across > 2 && down > 2 { made.push(#{ at: [r, c], s: "bomb", much: if here { 5 } else { 4 } }); }
        else if across == 4 { made.push(#{ at: [r, c], s: "col", much: if here { 3 } else { 1 } }); }
        else if down == 4 { made.push(#{ at: [r, c], s: "row", much: if here { 3 } else { 1 } }); }
    } }
    if gone.len() == 0 { this.settle(); return; }
    // One for each group of pieces that touch
    let best = [];
    made.sort(|x, y| y.much - x.much);
    for m in made {
        let k = this.kind_at(m.at[0], m.at[1]);
        let taken = false;
        for b in best { if b.k == k && abs(b.at[0] - m.at[0]) + abs(b.at[1] - m.at[1]) < 5 { taken = true; } }
        if !taken { best.push(#{ at: m.at, s: m.s, k: k }); }
    }
    this.clear(gone, best);
}

// Takes pieces away, with whatever they set off. `made` are those that become something in place of going.
fn clear(gone, made) {
    let going = table(rows(), cols(), false);
    let next = gone;
    let blast = false;
    while next.len() > 0 {
        let more = [];
        for at in next {
            let r = at[0];
            let c = at[1];
            if going[r][c] || this.cells[r][c] == () { continue; }
            going[r][c] = true;
            switch this.cells[r][c].s {
                "row" => { blast = true; for i in 0..cols() { more.push([r, i]); } }
                "col" => { blast = true; for i in 0..rows() { more.push([i, c]); } }
                "bomb" => { blast = true; for i in -1..2 { for j in -1..2 { if r + i >= 0 && c + j >= 0 && r + i < rows() && c + j < cols() { more.push([r + i, c + j]); } } } }
                "rain" => {
                    // Set off by something else, it takes the kind there's most of near it
                    blast = true;
                    let k = random(this.kinds());
                    for i in 0..rows() { for j in 0..cols() { if this.kind_at(i, j) == k { more.push([i, j]); } } }
                }
                _ => {}
            }
        }
        next = more;
    }
    for r in 0..rows() { for c in 0..cols() {
        if !going[r][c] { continue; }
        let p = this.cells[r][c];
        let box = cell(r, c);
        if p.s != "used" && p.s != "rain" { this.count(p.k); burst(box.x + box.w / 2.0, box.y + box.h / 2.0, "k" + p.k, 5); }
        if this.slime[r][c] > 0 { this.slime[r][c] -= 1; this.count(-1); burst(box.x + box.w / 2.0, box.y + box.h / 2.0, "slime", 6); }
        this.cells[r][c] = ();
    } }
    for m in made {
        let p = this.piece(m.k);
        p.s = m.s;
        this.cells[m.at[0]][m.at[1]] = p;
        sound("make");
    }
    if blast { shake(0.3); sound("blast"); } else { sound("pop"); }
    this.chain += 1;
    if this.chain == 3 { rise("Sweet!", 0.5, 0.85, 0.13, "light"); }
    if this.chain == 5 { rise("Gootastic!", 0.5, 0.85, 0.14, "k2"); }
    this.phase = "clear";
    this.time = 0.16;
}

fn count(k) {
    for i in 0..this.goals.len() { if this.goals[i].k == k && this.goals[i].left > 0 { this.goals[i].left -= 1; } }
}

fn fall() {
    for c in 0..cols() {
        let to = rows() - 1;
        for i in 0..rows() {
            let r = rows() - 1 - i;
            if this.cells[r][c] == () { continue; }
            if r != to { this.cells[to][c] = this.cells[r][c]; this.cells[r][c] = (); }
            to -= 1;
        }
        // New ones come in from above
        let short = to + 1;
        while to >= 0 {
            let p = this.piece(random(this.kinds()));
            let from = cell(to - short, c);
            glide_from("y" + p.id, max(from.y, 0.05));
            glide_from("x" + p.id, from.x);
            this.cells[to][c] = p;
            to -= 1;
        }
    }
    this.phase = "fall";
    this.time = 0.26;
}

fn settle() {
    this.phase = "rest";
    this.idle = 0.0;
    if this.is_met() {
        this.phase = "won";
        this.gift = if (this.more ?? 0) > 0 { "" } else { ["hammer", "swirl", "brush"][this.stage % 3] };
        if this.gift != "" { this.tools[this.gift] += 1; }
        sound("win");
        for i in 0..6 { burst(0.15 + i * 0.14, 0.5 + (i % 2) * 0.2, "k" + i, 16); }
        return;
    }
    if this.moves < 1 { this.phase = "lost"; sound("lose"); return; }
    if this.find_move() == () { rise("Mixing!", 0.5, 0.85, 0.13, "light"); this.mix_up(); }
}

fn is_met() {
    for g in this.goals { if g.left > 0 { return false; } }
    true
}

fn go_on() {
    // Out of moves, it goes on with a few more, and only the gift is lost
    if this.phase == "lost" { this.phase = "rest"; this.idle = 0.0; this.moves += 5; this.more = (this.more ?? 0) + 1; sound("make"); if this.find_move() == () { this.mix_up(); } return; }
    this.stage += 1;
    this.set_stage();
    sound("make");
}

/* ---- The demo ---- */

fn watch_start() { this.stage = 30 + random(60); this.set_stage(); this.tools = #{ hammer: 1, swirl: 1, brush: 1 }; }
// How much good a swap does, by the lines it makes, what they set off, and what's still wanted
fn worth(a, b) {
    let p = this.cells[a[0]][a[1]]; let q = this.cells[b[0]][b[1]];
    if p.s == "rain" || q.s == "rain" { let k = if p.s == "rain" { q } else { p }; return 34.0 + this.wants(k.k) * 3.0 + if k.s != "" { 30.0 } else { 0.0 }; }
    let sum = 0.0;
    if p.s != "" && q.s != "" { sum = 40.0; }
    this.trade(a, b);
    for at in [a, b] {
        let r = at[0]; let c = at[1];
        let left = this.run(r, c, 0, -1); let up = this.run(r, c, -1, 0); let across = left + this.run(r, c, 0, 1) + 1; let down = up + this.run(r, c, 1, 0) + 1;
        let line = []; if across > 2 { for i in 0..across { line.push([r, c - left + i]); } } if down > 2 { for i in 0..down { line.push([r - up + i, c]); } }
        if line.len() == 0 { continue; }
        sum += if across > 4 || down > 4 { 40.0 } else if across > 2 && down > 2 { 24.0 } else if across > 3 || down > 3 { 16.0 } else { 0.0 };
        for l in line { let o = this.cells[l[0]][l[1]]; sum += 1.0 + this.wants(o.k) + (if this.slime[l[0]][l[1]] > 0 { 5.0 } else { 0.0 }) + if o.s == "" { 0.0 } else { 12.0 }; }
    }
    this.trade(a, b);
    // (What falls from higher up makes lines by itself)
    sum + a[0] * 0.15
}
fn wants(k) { for g in this.goals { if g.k == k && g.left > 0 { return 2.0; } } 0.0 }
fn best_swap() {
    let best = (); let most = -1.0;
    for r in 0..rows() { for c in 0..cols() { for to in [[r, c + 1], [r + 1, c]] {
        if to[0] >= rows() || to[1] >= cols() || !this.would_match([r, c], to) { continue; }
        let n = this.worth([r, c], to); if n > most { most = n; best = [r, c, to[0], to[1], n]; }
    } } }
    best
}
fn next_press() {
    if this.phase == "won" || this.phase == "lost" { if this.end_seen != true { this.end_seen = true; return ["wait", 3.0]; } return "next"; }
    if this.phase != "rest" { return (); }
    if this.end_seen != false { this.end_seen = false; return ["wait", 1.2]; }
    if this.using == "brush" {
        // A rainbow beside a piece that's wanted, for the next swap
        for r in 1..rows() { for c in 1..cols() { let p = this.cells[r][c]; if p.s == "" && this.wants(p.k) == 0.0 && this.cells[r][c - 1].s != "rain" && this.wants(this.cells[r][c - 1].k) > 0.0 { return #{ act: ["cell", r, c], aim: 1.0, rest: 0.8 }; } } }
        return ["cell", 4, 3];
    }
    if this.using == "hammer" {
        let at = [rows() - 1, 3]; let most = -1;
        for r in 0..rows() { for c in 0..cols() { let p = this.cells[r][c]; let n = switch p.s { "bomb" => 5, "row" | "col" => 4, "" => 0, _ => -1 } + if this.slime[r][c] > 0 { 2 } else { this.wants(p.k).to_int() }; if n > most { most = n; at = [r, c]; } } }
        return #{ act: ["cell", at[0], at[1]], aim: 1.0, rest: 0.6 };
    }
    let move = this.best_swap();
    if move == () { return "next"; }
    // Tools come out when no swap does much
    if move[4] < 13.0 && this.moves < 24 { for id in ["brush", "hammer", "swirl"] { if this.tools[id] > 0 { return #{ act: ["spot", id], aim: 0.9, rest: 0.6 }; } } }
    #{ act: ["drag", move[0], move[1], move[2], move[3]], aim: 0.65, rest: 0.25 }
}

fn finished() { false }

fn status() { "Level " + this.stage + ". " + counted(this.moves, "move") + " left" }

fn describe(row, col) {
    let p = this.cells[row][col];
    if p == () { return "Empty"; }
    let names = ["Pink goo", "Blue one-eyed goo", "Star", "Green goo", "Flower", "Orange drop"];
    let has = switch p.s { "row" => ", a rocket across", "col" => ", a rocket up and down", "bomb" => ", a bomb", _ => "" };
    if p.s == "rain" { "Rainbow" } else { names[p.k] + has }
}

/* ---- Drawing. The scene's camera is flat on, so its places are the same as the view's: x - 0.5, and 0.81 - y. ---- */

fn at_back(kind, x, y, z, w, h, d, round, color, look) {
    let map = #{ x: x + w / 2.0 - 0.5, y: 0.81 - y - h / 2.0, z: z, w: w, h: h, d: d, round: round, color: color, look: look };
    if kind == "ball" { solid_ball(map); } else { solid_block(map); }
}

fn draw_kind(k, x, y, size, name, mood) {
    let color = "k" + k;
    switch k {
        2 => { picture("star", x, y, size, size, color, 0); face_on(x, y + size * 0.06, size, color, mood); }
        4 => { picture("flower", x, y, size, size, color, 0); }
        1 => goo(#{ name: name, x: x, y: y, size: size, color: color, eyes: "one", mood: mood, foot: 0.2 }),
        3 => goo(#{ name: name, x: x, y: y, size: size, color: color, eyes: "slits", mood: mood, foot: 0.6 }),
        5 => { triangle(x + size * 0.27, y - size * 0.02, size * 0.46, size * 0.5, color); goo(#{ name: name, x: x + size * 0.06, y: y + size * 0.14, size: size * 0.88, color: color, foot: 0, mood: mood }); }
        _ => goo(#{ name: name, x: x, y: y, size: size, color: color, mood: mood, foot: 1 }),
    }
}

// Two dots and a smile, for what isn't goo
fn face_on(x, y, size, color, mood) {
    for side in [0.36, 0.57] { plain_oval(x + size * side, y + size * 0.38, size * 0.08, size * 0.12, "ink"); }
    plain_oval(x + size * 0.45, y + size * 0.54, size * 0.11, size * 0.06, "ink");
}

fn draw_piece(p, x, y, size, name) {
    if p.s == "rain" {
        for i in 0..5 { plain_oval(x + size * i * 0.09, y + size * i * 0.09, size * (1.0 - i * 0.18), size * (1.0 - i * 0.18), ["k0", "k5", "k2", "k3", "k1"][i]); }
        plain_oval(x + size * 0.42, y + size * 0.42, size * 0.16, size * 0.16, "light");
        plain_oval(x + size * 0.2, y + size * 0.12, size * 0.2, size * 0.12, "#ffffffaa");
        return;
    }
    if p.s == "bomb" { glow(x - size * 0.08, y - size * 0.08, size * 1.16, size * 1.16, 0.03, "light"); }
    draw_kind(p.k, x, y, size, name, if p.s == "" { "happy" } else { "joy" });
    if p.s == "row" || p.s == "col" {
        for i in 0..2 {
            let far = [0.04, 0.84][i];
            if p.s == "row" { picture_arrow(x + size * far, y + size * 0.4, size * 0.16, if i == 0 { 270 } else { 90 }); } else { picture_arrow(x + size * 0.42, y + size * far, size * 0.16, if i == 0 { 0 } else { 180 }); }
        }
        if p.s == "row" { plain_rect(x, y + size * 0.72, size, size * 0.07, "light"); } else { plain_rect(x + size * 0.04, y, size * 0.07, size, "light"); }
    }
    if p.s == "bomb" { ring(x - size * 0.02, y - size * 0.02, size * 1.04, size * 1.04, size * 0.07, "light"); }
}

fn picture_arrow(x, y, size, turn) { picture("arrow", x, y, size, size, "light", turn); }

fn draw() {
    // (For the words on the buttons)
    this.n_hammer = "" + this.tools.hammer;
    this.n_swirl = "" + this.tools.swirl;
    this.n_brush = "" + this.tools.brush;
    camera_flat(0, 0, 10, 0, 0, 0, 1);
    sky("sky", "haze");
    // Hills and trees behind
    at_back("ball", -0.35, 1.02, -4, 1.0, 1.9, 0.5, 0, "grass", "grass");
    at_back("ball", 0.5, 0.94, -4.5, 1.1, 1.9, 0.5, 0, "leaves", "grass");
    // (Past the view's sides and bottom too, for full screen: rows of hills, each nearer and lower, with trees and flowers)
    for row in 0..3 {
        for i in -3..4 {
            let n = row * 11 + i + 20;
            let x = i * 0.95 + row * 0.4 - 0.2;
            let y = 1.0 + row * 0.25 + luck(n) * 0.12;
            if row == 0 && abs(i) < 2 { continue; }
            at_back("ball", x, y, -3.6 + row * 0.8, 1.35, 1.7, 0.6, 0, if (i + row) % 2 == 0 { "grass" } else { "leaves" }, "grass");
            if x > -0.6 && x < 0.95 { continue; }
            let at = x + 0.45 + luck(n + 9) * 0.3;
            if luck(n + 30) < 0.65 {
                solid_tree(#{ x: at - 0.42, y: 0.65 - y, z: -2.9 + row * 0.8, w: 0.19, h: 0.3, color: "leaves", trunk: "dark_wood", seed: n });
            } else {
                for f in 0..4 { at_back("ball", at + f * 0.06 - 0.05, y + 0.07 + (f % 2) * 0.04, -2.9 + row * 0.8, 0.026, 0.026, 0.026, 0, ["#ffffff", "#ffd34d", "drip"][f % 3], "plain"); }
            }
        }
    }
    // The board and the shelf under it, of colored glass, and the sign hanging over them
    tray(0.045, 0.345, 0.91, 1.0386, "floor", "frame");
    rect(0.03, 1.418, 0.94, 0.184, 0.05, "glass");
    for x in [0.12, 0.88] { tube([[x, 0.24], [x, 0.33]], 0.03, "drip"); }
    rect(0.03, 0.03, 0.94, 0.225, 0.05, "glass");
    // Goo running over the board's top
    tube([[0.035, 0.325], [0.965, 0.325]], 0.04, "drip");
    for i in 0..9 {
        let x = 0.06 + i * 0.11;
        let long = 0.01 + luck(i * 5 + 3) * 0.06 + wave(0.7, i * 1.3) * 0.006;
        tube([[x, 0.328], [x, 0.332 + long]], 0.026 + luck(i + 8) * 0.012, "drip");
    }

    oval(0.055, 0.05, 0.2, 0.19, "panel");
    text("" + this.moves, 0.155, 0.135, 0.105, if this.moves < 6 { "k0" } else { "ink" });
    text("moves", 0.155, 0.2, 0.036, "ink");
    rect(0.29, 0.085, 0.655, 0.15, 0.04, "panel");
    text("Level " + this.stage, 0.62, 0.062, 0.046, "light");
    let wide = 0.655 / this.goals.len();
    for i in 0..this.goals.len() {
        let g = this.goals[i];
        let x = 0.29 + wide * i + wide / 2.0;
        if g.k == -1 { oval(x - 0.045, 0.1, 0.09, 0.07, "slime"); } else { draw_kind(g.k, x - 0.04, 0.094, 0.08, "goal" + i, "happy"); }
        if g.left > 0 { text("" + g.left, x, 0.205, 0.052, "ink"); } else { picture("tick", x - 0.027, 0.18, 0.054, 0.05, "done", 0); }
    }

    for r in 0..rows() { for c in 0..cols() {
        let box = cell(r, c);
        dent(box.x + 0.003, box.y + 0.003, box.w - 0.006, box.h - 0.006, 0.022, if (r + c) % 2 == 0 { "slot" } else { "slot2" });
        if this.slime[r][c] > 0 { rect(box.x + 0.006, box.y + 0.006, box.w - 0.012, box.h - 0.012, 0.03, "slime"); }
    } }
    if this.chosen != () { let box = cell(this.chosen[0], this.chosen[1]); frame(box.x, box.y, box.w, box.h, 0.024, 0.009, "light"); }
    for r in 0..rows() { for c in 0..cols() {
        let p = this.cells[r][c];
        if p == () { continue; }
        let box = cell(r, c);
        let pad = box.w * 0.1;
        let nod = if this.hint.contains([r, c]) { sin(this.idle * 7.0) * 0.006 } else { 0.0 };
        draw_piece(p, glide("x" + p.id, box.x) + pad, glide("y" + p.id, box.y) + pad + nod, box.w - pad * 2.0, "p" + p.id);
    } }

    // (In place of the goals while you choose, so it hides none of the board)
    if this.using != "" {
        rect(0.29, 0.085, 0.655, 0.15, 0.04, "done");
        text("Tap a piece", 0.6175, 0.133, 0.058, "light");
        text(if this.using == "hammer" { "to clear it" } else { "to make a rainbow" }, 0.6175, 0.193, 0.046, "light");
    }
    if this.phase == "won" || this.phase == "lost" {
        rect(0.09, 0.5, 0.82, 0.6, 0.06, "shade");
        rect(0.11, 0.52, 0.78, 0.56, 0.05, "panel");
        if this.phase == "won" {
            text("Level " + this.stage + " done!", 0.5, 0.61, 0.09, "done");
            goo(#{ name: "cheer", x: if this.gift == "" { 0.4 } else { 0.2 }, y: 0.68, size: 0.18, color: "k0", mood: "joy" });
            if this.gift == "" { text("No extra moves next time wins a gift", 0.5, 0.9, 0.038, "ink"); } else {
                picture(this.gift, 0.55, 0.69, 0.13, 0.13, "k1", 0);
                text("+1", 0.74, 0.76, 0.08, "ink");
            }
        } else {
            text("Out of moves", 0.5, 0.61, 0.09, "k0");
            goo(#{ name: "cheer", x: 0.4, y: 0.66, size: 0.2, color: "k1", mood: "worried" });
            let left = 0; for g in this.goals { left += max(g.left, 0); }
            text((if left < 10 { "Only " } else { "" }) + left + " to go!", 0.5, 0.895, 0.045, "ink");
        }
        rect(0.24, 0.93, 0.52, 0.12, 0.05, "button");
        text(if this.phase == "won" { "Next level" } else { "5 more moves" }, 0.5, 0.992, 0.062, "ink");
    }
}
