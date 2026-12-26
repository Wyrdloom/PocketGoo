// Goo Factory. A level has `nodes` (each a chute "in", a machine "make", or a crate "out"), and `links`, the pairs of them that
// need a belt. `belts` has a list of squares for each link, from its first node to its last, or [] while there's none.
// `draft` is the belt being laid: #{ from, cells }, with the node it starts at.

fn start(puzzle) {
    let game = #{ stage: first_level(), stars: [], trek: new_trek() };
    game.build();
    game
}

// Its map, with ten factories to a page. Past the last page they just count on
fn journey() { let pages = []; for i in 0..4 { pages.push("Factories " + (i * 10 + 1) + " to " + (i * 10 + 10)); } #{ pages: pages, each: 10, called: "Factory", daily: false, back: "Back" } }
fn begin(n) { this.stage = n; this.build(); }
// A game kept from before there was a map has every star it won on it
fn catch_up() {
    if this.trek != () { return; }
    this.trek = new_trek();
    this.trek.stars = this.stars; this.trek.reached = max(this.stars.len() + 1, this.stage);
}

// A made level: one machine at a time, with its belts laid at once around all that's there already, and then boxes in the way
// of other belts. What `lines` and `mixes` say is how many machines there are, and how many of them mix two colors.
fn make(plan) {
    let rows = plan.rows;
    let cols = plan.cols;
    let level = #{ rows: rows, cols: cols, walls: [], nodes: [], links: [], best: 0, solution: [], full: table(rows, cols, 0) };
    // (A small floor has room for fewer)
    let lines = min(plan.lines, rows * cols / 15);
    let many = if lines > 3 { 1 } else { plan.mixes };
    let singles = shuffled(["blue", "yellow", "pink"]);
    let mixes = shuffled([["blue", "yellow", "green"], ["blue", "pink", "purple"], ["yellow", "pink", "orange"]]);
    for i in 0..lines {
        let kinds = if i < many { mixes[i] } else { [singles[(i - many) % 3], singles[(i - many) % 3]] };
        let more = ();
        for tries in 0..20 { more = line_of(level, kinds); if more != () { break; } }
        if more == () { return (); }
        level = more;
    }
    if level.best < lines * 5 + many * 2 { return (); }
    for i in 0..plan.walls { let at = free(level.full, 0, rows, cols); if at != () { level.full[at[0]][at[1]] = 1; level.walls.push(at); } }
    level.remove("full");
    level
}

// The level with one more machine, its chutes near the top and its crate near the bottom, or () when they don't fit
fn line_of(level, kinds) {
    let rows = level.rows;
    let machine = level.nodes.len() + kinds.len() - 1;
    let takes = kinds.extract(0, kinds.len() - 1);
    for color in takes { level = put(level, "in", color, [], 0, rows / 3); if level == () { return (); } }
    level = put(level, "make", kinds[kinds.len() - 1], takes, rows / 3, rows - 2);
    if level == () { return (); }
    level = put(level, "out", kinds[kinds.len() - 1], [], rows - 3, rows);
    if level == () { return (); }
    let pairs = [];
    for i in 0..takes.len() { pairs.push([machine - takes.len() + i, machine]); }
    pairs.push([machine, machine + 1]);
    for pair in pairs {
        let a = level.nodes[pair[0]];
        let b = level.nodes[pair[1]];
        let way = route(level.full, [a.r, a.c], [b.r, b.c]);
        if way.len() < 3 { return (); }
        for k in 1..way.len() - 1 { level.full[way[k][0]][way[k][1]] = 1; }
        level.best += way.len() - 2;
        level.links.push(pair);
        level.solution.push(way);
    }
    level
}

fn put(level, kind, color, takes, from, to) {
    let at = free(level.full, from, to, level.cols);
    if at == () { return (); }
    level.full[at[0]][at[1]] = 1;
    level.nodes.push(#{ r: at[0], c: at[1], kind: kind, color: color, takes: takes });
    level
}

// An empty square in some rows, with nothing next to it if there is one
fn free(full, from, to, cols) {
    let open = [];
    let clear = [];
    for r in from..to {
        for c in 0..cols {
            if full[r][c] != 0 { continue; }
            open.push([r, c]);
            if (r == 0 || full[r - 1][c] == 0) && (r + 1 >= full.len() || full[r + 1][c] == 0) && (c == 0 || full[r][c - 1] == 0) && (c + 1 >= cols || full[r][c + 1] == 0) { clear.push([r, c]); }
        }
    }
    if clear.len() > 0 { open = clear; }
    if open.len() == 0 { () } else { open[random(open.len())] }
}

fn build() {
    let l = make_level(this.stage);
    this.rows = l.rows; this.cols = l.cols; this.links = l.links; this.best = l.best; this.nodes = l.nodes; this.walls = l.walls; this.answer = l.solution;
    this.belts = [];
    for k in this.links { this.belts.push([]); }
    this.draft = (); this.at = [l.rows - 1, 0]; this.keys = false; this.laying = false; this.phase = "play"; this.time = 0.0; this.wait = 0.0; this.packed = 0; this.moved = false; this.tip = -1; this.hints = 0;
}

/* ---- The board ---- */

fn node_at(r, c) { for i in 0..this.nodes.len() { if this.nodes[i].r == r && this.nodes[i].c == c { return i; } } -1 }
fn wall_at(r, c) { for w in this.walls { if w[0] == r && w[1] == c { return true; } } false }
// The belt that crosses a square, its ends left out
fn belt_at(r, c) { for i in 0..this.belts.len() { let b = this.belts[i]; for k in 1..b.len() - 1 { if b[k][0] == r && b[k][1] == c { return i; } } } -1 }
fn link_of(a, b) { for i in 0..this.links.len() { let l = this.links[i]; if (l[0] == a && l[1] == b) || (l[0] == b && l[1] == a) { return i; } } -1 }

fn used() { let n = 0; for b in this.belts { n += max(b.len() - 2, 0); } n }
fn joined() { for b in this.belts { if b.len() == 0 { return false; } } true }

// Starts a belt at a node, or goes on with the end of a draft
fn begin(r, c) {
    if this.draft != () { let last = this.draft.cells[this.draft.cells.len() - 1]; if last[0] == r && last[1] == c { return true; } }
    let n = this.node_at(r, c);
    if n >= 0 { this.draft = #{ from: n, cells: [[r, c]] }; this.moved = false; return true; }
    false
}

// Lays the belt on toward a square, one step at a time
fn trace(r, c) {
    let changed = false;
    for tries in 0..20 {
        if this.draft == () { break; }
        let cells = this.draft.cells;
        let last = cells[cells.len() - 1];
        if last[0] == r && last[1] == c { break; }
        let dr = r - last[0];
        let dc = c - last[1];
        let step = if abs(dr) > abs(dc) { [[sign_of(dr), 0], [0, sign_of(dc)]] } else { [[0, sign_of(dc)], [sign_of(dr), 0]] };
        let went = false;
        for s in step { if s[0] == 0 && s[1] == 0 { continue; } if this.lay(last[0] + s[0], last[1] + s[1]) { went = true; changed = true; break; } }
        if !went { break; }
    }
    changed
}

fn sign_of(n) { if n > 0 { 1 } else if n < 0 { -1 } else { 0 } }

fn lay(r, c) {
    if r < 0 || c < 0 || r >= this.rows || c >= this.cols || this.wall_at(r, c) { return false; }
    let cells = this.draft.cells;
    // Back over itself, it gets shorter
    for k in 0..cells.len() { if cells[k][0] == r && cells[k][1] == c { while this.draft.cells.len() > k + 1 { this.draft.cells.pop(); } return true; } }
    let n = this.node_at(r, c);
    if n >= 0 {
        let link = this.link_of(this.draft.from, n);
        if link < 0 { return false; }
        this.draft.cells.push([r, c]);
        let path = this.draft.cells;
        if this.links[link][0] != this.draft.from { path.reverse(); }
        this.belts[link] = path;
        this.draft = (); this.moved = true; this.tip = -1;
        sound("join");
        let p = this.seen(r, c);
        burst(p[0], p[1], this.nodes[n].color, 16);
        if this.joined() { this.run(); }
        return true;
    }
    let other = this.belt_at(r, c);
    if other >= 0 { this.belts[other] = []; sound("cut"); }
    this.draft.cells.push([r, c]);
    this.moved = true;
    sound("lay");
    true
}

// The first press shows where a belt can go, and the next one lays it. What lies in its way goes, and has a better place
fn hint_pressed() {
    let link = this.tip ?? -1;
    this.draft = ();
    if link >= 0 {
        this.tip = -1;
        let way = this.answer[link];
        for k in 1..way.len() - 1 { let other = this.belt_at(way[k][0], way[k][1]); if other >= 0 { this.belts[other] = []; sound("cut"); } }
        this.belts[link] = way; this.moved = true;
        sound("join");
        let to = way[way.len() - 1]; let p = this.seen(to[0], to[1]); burst(p[0], p[1], this.nodes[this.links[link][1]].color, 16);
        if this.joined() { this.run(); }
        return true;
    }
    // One that's missing, and better one that has nothing in its way
    let best = -1; let least = 99;
    for i in 0..this.links.len() {
        if this.belts[i].len() > 0 || this.answer == () || i >= this.answer.len() { continue; }
        let way = this.answer[i]; let bad = 0;
        for k in 1..way.len() - 1 { if this.belt_at(way[k][0], way[k][1]) >= 0 { bad += 1; } }
        if bad < least { least = bad; best = i; }
    }
    if best < 0 { return false; }
    this.tip = best; this.hints = (this.hints ?? 0) + 1; sound("lay");
    "keep"
}
fn map_button() { #{ id: "map", x: 0.02, y: 0.018, w: 0.105, h: 0.105, label: "Map of the factories" } }
fn hint_button() { #{ id: "hint", x: 0.03, y: 1.375, w: 0.2, h: 0.095, label: "Show where a belt can go" } }

fn run() {
    this.tip = -1;
    this.phase = "run"; this.wait = 4.2; this.packed = 0; sound("run");
}

// (Three stars are for a factory without help)
fn earned() { let more = this.used() - this.best; if more <= 0 && (this.hints ?? 0) == 0 { 3 } else if more <= 3 { 2 } else { 1 } }

/* ---- Touch ---- */

fn cell_at(x, y) {
    look_at(this.rows, this.cols);
    let g = on_ground(x, y, 0.1);
    if g == () { return (); }
    let r = (g.z + this.rows / 2.0).floor().to_int();
    let c = (g.x + this.cols / 2.0).floor().to_int();
    if r < 0 || c < 0 || r >= this.rows || c >= this.cols { () } else { [r, c] }
}

fn on_press(x, y) {
    if this.phase != "play" || this.on_map() { return false; }
    let p = this.cell_at(x, y);
    this.keys = false; this.moved = false; this.laying = false;
    if p == () { return false; }
    this.at = p;
    if this.begin(p[0], p[1]) { this.laying = true; return "keep"; }
    let b = this.belt_at(p[0], p[1]);
    if b >= 0 { this.belts[b] = []; sound("cut"); return true; }
    if this.draft != () { for q in this.draft.cells { if q[0] == p[0] && q[1] == p[1] { this.draft = (); sound("cut"); return true; } } }
    false
}

fn on_move(x, y) {
    if !this.laying || this.draft == () || this.phase != "play" { return false; }
    let p = this.cell_at(x, y);
    if p == () { return "keep"; }
    let first = !this.moved;
    if this.trace(p[0], p[1]) { this.at = p; if first { true } else { "keep" } } else { "keep" }
}

fn on_release(x, y) {
    this.laying = false;
    if this.draft != () && this.draft.cells.len() < 2 { this.draft = (); }
    "keep"
}

fn on_key(key) {
    if this.on_map() { return this.trek_key(key); }
    if key == "m" && (this.phase == "play" || (this.phase == "won" && this.wait <= 0.0)) { return this.on_spot("map"); }
    if this.phase != "play" { return false; }
    if key == "h" { return this.hint_pressed(); }
    if key == " " {
        this.keys = true;
        if this.begin(this.at[0], this.at[1]) { this.moved = false; return "keep"; }
        let b = this.belt_at(this.at[0], this.at[1]);
        if b >= 0 { this.belts[b] = []; sound("cut"); return true; }
        return false;
    }
    let way = switch key { "ArrowUp" => [-1, 0], "ArrowDown" => [1, 0], "ArrowLeft" => [0, -1], "ArrowRight" => [0, 1], _ => () };
    if way == () { return false; }
    this.keys = true;
    let r = limit(this.at[0] + way[0], 0, this.rows - 1);
    let c = limit(this.at[1] + way[1], 0, this.cols - 1);
    if r == this.at[0] && c == this.at[1] { return false; }
    if held(" ") && this.draft != () {
        let first = !this.moved;
        if this.trace(r, c) { this.at = [r, c]; return if first { true } else { "keep" }; }
        return false;
    }
    this.at = [r, c];
    "keep"
}

fn buttons() { [["next", "Next", "Next factory"], ["again", "Again", "Do this one again"], ["map", "Map"]] }
fn spots() { this.catch_up(); if this.on_map() { this.trek_spots() } else if this.phase == "play" { [hint_button(), map_button()] } else if this.phase != "won" || this.wait > 0.0 { [] } else { card_spots(this.buttons()) } }

fn on_spot(id) {
    this.catch_up();
    if this.on_map() { return this.trek_spot(id); }
    if id == "hint" { return this.hint_pressed(); }
    sound("tap");
    this.trek.level = this.stage;
    // (The belts stay as they are, for whoever only has a look)
    if id == "map" { this.draft = (); this.laying = false; this.open_trek(); return "keep"; }
    this.trek_play(if id == "next" { this.stage + 1 } else { this.stage })
}

fn on_frame(seconds) {
    this.catch_up();
    if this.on_map() { return false; }
    this.wait = max(this.wait - seconds, 0.0);
    this.time += seconds;
    if this.phase == "run" {
        let n = min(((4.2 - this.wait) * 1.6).floor().to_int(), 6);
        if n > this.packed { this.packed = n; sound("box"); }
        if this.wait <= 0.0 {
            this.phase = "won"; this.wait = 0.6; sound("win");
            while this.stars.len() < this.stage { this.stars.push(0); }
            this.stars[this.stage - 1] = max(this.stars[this.stage - 1], this.earned());
            this.trek.level = this.stage; this.trek_won(this.earned());
            fireworks(["blue", "yellow", "pink", "green"], 0.45);
        }
    }
    true
}

fn finished() { false }
fn status() { this.catch_up(); if this.on_map() { return "The map. " + counted(this.trek_total(), "star") + " so far"; } let n = 0; for b in this.belts { if b.len() > 0 { n += 1; } } "Factory " + this.stage + ". " + n + " of " + this.links.len() + " belts laid, " + counted(this.used(), "piece") + " used" + (if this.keys { ". Row " + (this.at[0] + 1) + ", column " + (this.at[1] + 1) + this.what_at() } else { "" }) }
fn what_at() { let n = this.node_at(this.at[0], this.at[1]); if n < 0 { return if this.wall_at(this.at[0], this.at[1]) { ", junk" } else if this.belt_at(this.at[0], this.at[1]) >= 0 { ", a belt" } else { "" }; } let n = this.nodes[n]; ", " + n.color + (switch n.kind { "in" => " chute", "make" => " machine", _ => " crate" }) }

/* ---- The demo ---- */

fn watch_start() { this.catch_up(); this.trek.screen = "play"; this.stage = 60 + random(90); this.trek.level = this.stage; this.build(); }
fn next_press() {
    if this.phase == "run" || this.wait > 0.0 { return (); }
    if this.phase == "won" { if this.end_seen != true { this.end_seen = true; return ["wait", 3.0]; } return ["spot", "next"]; }
    if this.end_seen != false { this.end_seen = false; return ["wait", 1.6]; }
    // Each machine gets what it takes first, and then its own belt out
    for i in 0..this.belts.len() {
        if this.belts[i].len() > 0 { continue; }
        let act = ["pull"];
        for at in this.answer[i] { act += this.seen(at[0], at[1]); }
        return #{ act: act, aim: 1.1, rest: 0.7 };
    }
    "next"
}

/* ---- Drawing ---- */

fn look_at(rows, cols) { camera_flat(0.0, 12.0, 7.0, 0.0, 0.0, -0.1, max(cols + 0.9, rows * 0.86 + 0.6)); }
fn seen(r, c) { look_at(this.rows, this.cols); let at = on_screen(c - (this.cols - 1) / 2.0, 0.4, r - (this.rows - 1) / 2.0); [at.x, at.y] }

fn draw() {
    look_at(this.rows, this.cols);
    sky("sky", "low");
    solid_block(#{ x: 0, y: -1.1, z: 0, w: 44, h: 1, d: 44, color: "ground", look: "stone" });
    if this.on_map() { this.draw_trek(); return; }
    solid_block(#{ x: 0, y: -0.36, z: 0, w: this.cols + 0.5, h: 0.6, d: this.rows + 0.5, round: 0.12, color: "edge" });
    let ox = (this.cols - 1) / 2.0;
    let oz = (this.rows - 1) / 2.0;
    for r in 0..this.rows { for c in 0..this.cols { solid_block(#{ x: c - ox, y: -0.06, z: r - oz, w: 0.95, h: 0.12, d: 0.95, round: 0.05, color: if (r + c) % 2 == 0 { "floor" } else { "floor2" } }); } }
    for w in this.walls { draw_junk(w[1] - ox, w[0] - oz, w[0] * 31 + w[1] * 17); }
    for i in 0..this.belts.len() { if this.belts[i].len() > 1 { this.draw_belt(this.belts[i], i); } }
    if this.draft != () { this.draw_belt(this.draft.cells, -1); }
    // Where a hint would lay a belt: footprints that go along it
    if (this.tip ?? -1) >= 0 && this.phase == "play" {
        let way = this.answer[this.tip]; let color = this.nodes[this.links[this.tip][0]].color;
        for k in 0..(way.len() - 1) * 2 {
            let a = way[k / 2]; let b = way[k / 2 + 1]; let half = if k % 2 == 0 { 0.25 } else { 0.75 };
            let on = 0.5 + 0.5 * sin(this.time * 6.0 - k * 0.7);
            solid_ball(#{ x: a[1] + (b[1] - a[1]) * half - ox, y: 0.3 + on * 0.1, z: a[0] + (b[0] - a[0]) * half - oz, size: 0.22 + on * 0.1, color: color, look: "glow" });
        }
    }
    for i in 0..this.nodes.len() { this.draw_node(i, this.nodes[i].c - ox, this.nodes[i].r - oz); }
    if this.keys && this.phase == "play" { let x = this.at[1] - ox; let z = this.at[0] - oz; for s in [[-1, 0], [1, 0], [0, -1], [0, 1]] { solid_block(#{ x: x + s[0] * 0.48, y: 0.1, z: z + s[1] * 0.48, w: if s[0] == 0 { 1.04 } else { 0.08 }, h: 0.1, d: if s[0] == 0 { 0.08 } else { 1.04 }, color: "cursor", look: "glow" }); } }
    this.over();
}

// Whether a belt's things move: crystals always do, and goo once its machine gets everything it needs
fn runs(link) {
    if link < 0 { return false; }
    let from = this.links[link][0];
    if this.nodes[from].kind == "in" { return true; }
    for i in 0..this.links.len() { if this.links[i][1] == from && this.belts[i].len() == 0 { return false; } }
    true
}

fn draw_belt(cells, link) {
    let ox = (this.cols - 1) / 2.0;
    let oz = (this.rows - 1) / 2.0;
    let runs = this.runs(link);
    let color = this.nodes[if link < 0 { this.draft.from } else { this.links[link][0] }].color;
    let turn = if runs { (this.time * 0.9) % 1.0 } else { 0.5 };
    for k in 0..cells.len() - 1 {
        let a = cells[k];
        let b = cells[k + 1];
        let flat = a[0] == b[0];
        let x = (a[1] + b[1]) / 2.0 - ox;
        let z = (a[0] + b[0]) / 2.0 - oz;
        solid_block(#{ x: x, y: 0.09, z: z, w: if flat { 1.62 } else { 0.62 }, h: 0.16, d: if flat { 0.62 } else { 1.62 }, round: 0.04, color: "belt" });
        // Its rails, in the color of what it carries
        for s in [-1, 1] { solid_block(#{ x: x + (if flat { 0.0 } else { s * 0.33 }), y: 0.17, z: z + (if flat { s * 0.33 } else { 0.0 }), w: if flat { 0.62 } else { 0.07 }, h: 0.12, d: if flat { 0.07 } else { 0.62 }, color: mix(color, "steel2", 0.25) }); }
        // (They go on through a square that's crossed straight)
        if k > 0 && (cells[k - 1][0] == b[0] || cells[k - 1][1] == b[1]) { for s in [-1, 1] { solid_block(#{ x: a[1] - ox + (if flat { 0.0 } else { s * 0.33 }), y: 0.17, z: a[0] - oz + (if flat { s * 0.33 } else { 0.0 }), w: if flat { 0.4 } else { 0.07 }, h: 0.12, d: if flat { 0.07 } else { 0.4 }, color: mix(color, "steel2", 0.25) }); } }
        // An arrow that goes along with it
        let at = turn;
        let way = if flat { if b[1] > a[1] { 90 } else { -90 } } else if b[0] > a[0] { 180 } else { 0 };
        let px = a[1] - ox + (b[1] - a[1]) * at;
        let pz = a[0] - oz + (b[0] - a[0]) * at;
        for s in [-1, 1] {
            let q = way * 0.0174533;
            solid_block(#{ x: px + s * cos(q) * 0.075, y: 0.18, z: pz + s * sin(q) * 0.075, w: 0.25, h: 0.03, d: 0.07, turn: -way + s * -42, color: "mark" });
        }
    }
    if link < 0 { let last = cells[cells.len() - 1]; solid_ball(#{ x: last[1] - ox, y: 0.3, z: last[0] - oz, size: 0.36 + wave(3.0, 0.0) * 0.03, color: color, look: "glow" }); return; }
    if !runs { return; }
    // What it carries, one every one and a half squares
    let long = cells.len() - 1;
    let crystal = this.nodes[this.links[link][0]].kind == "in";
    let at = (this.time * 0.9) % 1.5 + 0.3;
    while at < long - 0.3 {
        let k = at.floor().to_int();
        let part = at - k;
        let a = cells[k];
        let b = cells[k + 1];
        let x = a[1] + (b[1] - a[1]) * part - ox;
        let z = a[0] + (b[0] - a[0]) * part - oz;
        if crystal { crystal_at(x, 0.36, z, 0.32, color); }
        else { solid_goo(#{ x: x, y: 0.17, z: z, w: 0.42, h: 0.38, color: color, eyes: "round" }); }
        at += 1.5;
    }
}

// Every color has its own sign too, so nobody has to tell them apart by color alone
fn mark(color, x, y, z) {
    let at = on_screen(x, y, z);
    let s = on_screen(x + 0.36, y, z).x - at.x;
    plain_oval(at.x - s / 2, at.y - s / 2, s, s, mix(color, "ink", 0.35));
    s *= 0.72;
    sign(switch color { "blue" => "drop", "yellow" => "star", "pink" => "heart", "green" => "leaf", "purple" => "moon", _ => "sun" }, at.x - s / 2, at.y - s / 2, s, s, "light");
}

// A cut gem: a flat top, a wide middle, and a point below
fn crystal_at(x, y, z, s, color) {
    if model("gem " + color) {
        solid_can(#{ y: 0.17, w: 0.9, h: 0.26, top: 0.52, sides: 6, turn: 20, color: mix(color, "light", 0.2) });
        solid_can(#{ y: 0.01, w: 0.9, h: 0.06, sides: 6, turn: 20, color: color });
        solid_can(#{ y: -0.2, w: 0.9, h: 0.38, top: 0.1, sides: 6, tilt: 180, turn: 20, color: mix(color, "ink", 0.12) });
        end_model();
    }
    solid_model("gem " + color, #{ x: x, y: y, z: z, size: s * 1.12, tilt: 14, turn: x * 90.0 + z * 90.0 });
}

// What stands in the way: a crate, one with a smaller one on it, or barrels, by the number of its square
fn draw_junk(x, z, n) {
    if model("junk crate") { draw_crate(0, 0, 0, 0.7, "junk"); end_model(); }
    if model("junk barrel") { draw_barrel(0, 0, 0, 0.5, 0.62, "#b5603f", "edge"); end_model(); }
    switch n % 3 {
        0 => { solid_model("junk crate", #{ x: x, y: 0, z: z, turn: n % 24 - 12 }); solid_model("junk crate", #{ x: x + 0.05, y: 0.7, z: z, turn: 32, size: 0.56 }); }
        1 => { solid_model("junk barrel", #{ x: x - 0.17, y: 0, z: z - 0.12, turn: n * 7 }); solid_model("junk barrel", #{ x: x + 0.2, y: 0, z: z + 0.16, turn: n * 5, size: 0.86 }); }
        _ => solid_model("junk crate", #{ x: x, y: 0, z: z, turn: n % 24 - 12 }),
    }
}

// A hopper on legs, whose funnel holds the crystals
fn build_hopper(color) {
    put_box(0, 0.05, 0, 0.88, 0.1, 0.88, "edge", 0.03);
    solid_can(#{ y: 0.2, w: 0.42, h: 0.24, top: 1.0, color: "steel" });
    for a in [-1, 1] { solid_block(#{ y: 0.33, z: a * 0.32, w: 0.8, h: 0.36, d: 0.05, tilt: a * 35, color: "steel" }); solid_block(#{ x: a * 0.32, y: 0.33, w: 0.05, h: 0.36, d: 0.8, roll: a * 35, color: "steel" }); }
    for a in [-1, 1] { for b in [-1, 1] { put_can(a * 0.36, 0.25, b * 0.36, 0.09, 0.42, "steel2"); put_can(a * 0.36, 0.11, b * 0.36, 0.15, 0.05, "steel2"); } }
    for a in [-1, 1] {
        put_box(0, 0.5, a * 0.42, 0.94, 0.13, 0.1, color, 0.04); put_box(a * 0.42, 0.5, 0, 0.1, 0.13, 0.94, color, 0.04);
        for k in 0..4 { put_ball((k - 1.5) * 0.25, 0.57, a * 0.42, 0.055, "light"); put_ball(a * 0.42, 0.57, (k - 1.5) * 0.25, 0.055, "light"); }
    }
    put_box(0, 0.48, 0, 0.76, 0.04, 0.76, mix(color, "ink", 0.55));
}

// A mixer: a round tub with a ring of bolts, a pipe up each side, and a dial on its front
fn build_mixer(color) {
    put_box(0, 0.06, 0, 0.94, 0.12, 0.94, "edge", 0.05);
    solid_can(#{ y: 0.27, w: 0.86, h: 0.34, top: 0.94, round: 0.04, color: "steel" });
    solid_can(#{ y: 0.2, w: 0.885, h: 0.07, round: 0.02, color: color });
    solid_can(#{ y: 0.47, w: 0.9, h: 0.1, round: 0.03, color: "steel2" });
    for k in 0..10 { let a = k * 0.6283; put_can(sin(a) * 0.4, 0.53, cos(a) * 0.4, 0.07, 0.04, "edge"); }
    solid_can(#{ y: 0.53, w: 0.7, h: 0.03, color: mix(color, "ink", 0.5) });
    for s in [-1, 1] {
        put_can(s * 0.42, 0.34, -0.36, 0.13, 0.56, "#d98a4a"); put_ball(s * 0.42, 0.62, -0.36, 0.15, "#d98a4a");
        put_rod(s * 0.28, 0.62, -0.36, 0.12, 0.28, "#d98a4a", 0, 90); put_can(s * 0.42, 0.42, -0.36, 0.17, 0.06, "steel2");
    }
    solid_can(#{ y: 0.62, z: -0.38, w: 0.2, h: 0.16, round: 0.03, color: "steel2" });
}

// A box for goo: boards all around, a rim of its color with rounded corners, and a metal foot at each corner
fn build_box(color) {
    put_box(0, 0.05, 0, 0.86, 0.1, 0.86, mix("junk", "ink", 0.4), 0.02);
    for s in [-1, 1] {
        for k in 0..2 { let y = 0.16 + k * 0.19; let c = if k == 0 { "junk" } else { mix("junk", "light", 0.14) };
            solid_block(#{ y: y, z: s * 0.41, w: 0.86, h: 0.18, d: 0.08, round: 0.02, color: c, look: "wood" }); solid_block(#{ x: s * 0.41, y: y, w: 0.08, h: 0.18, d: 0.86, round: 0.02, color: c, look: "wood" }); }
        put_box(0, 0.5, s * 0.41, 0.8, 0.1, 0.15, color, 0.04); put_box(s * 0.41, 0.5, 0, 0.15, 0.1, 0.8, color, 0.04);
        for t in [-1, 1] { let x = s * 0.41; let z = t * 0.41; put_can(x, 0.28, z, 0.15, 0.54, "steel2"); solid_can(#{ x: x, y: 0.5, z: z, w: 0.22, h: 0.13, round: 0.04, color: mix(color, "light", 0.25) }); put_ball(x, 0.57, z, 0.09, "light"); }
    }
}

fn draw_node(i, x, z) {
    let n = this.nodes[i];
    switch n.kind {
        "in" => {
            mark(n.color, x, 0.17, z + 0.45);
            // A hopper with a heap of crystals in it
            if model("hopper " + n.color) { build_hopper(n.color); end_model(); }
            solid_model("hopper " + n.color, #{ x: x, y: 0, z: z });
            for k in 0..5 { let a = k * 1.2566; let far = if k == 4 { 0.0 } else { 0.2 }; crystal_at(x + sin(a) * far, 0.58 + (if k == 4 { 0.15 } else { 0.0 }), z + cos(a) * far, 0.31, n.color); }
        }
        "make" => {
            let ready = true;
            for k in 0..this.links.len() { if this.links[k][1] == i && this.belts[k].len() == 0 { ready = false; } }
            if model("mixer " + n.color) { build_mixer(n.color); end_model(); }
            solid_model("mixer " + n.color, #{ x: x, y: 0, z: z });
            // Its goo bulges under the glass and is stirred once everything it takes comes in
            let full = if ready { 0.56 + wave(4.0, x) * 0.03 } else { 0.14 }; let spin = if ready { this.time * 150.0 } else { 0.0 };
            solid_ball(#{ x: x, y: 0.54, z: z, w: 0.64, h: full, color: mix(n.color, "ink", 0.08) });
            for k in 0..2 { solid_block(#{ x: x, y: 0.55 + full * 0.5, z: z, w: 0.46, h: 0.05, d: 0.08, round: 0.02, turn: spin + k * 90, color: "light" }); }
            solid_ball(#{ x: x, y: 0.55, z: z, w: 0.74, h: 0.84, color: fade("glass", 0.12), look: "jelly" });
            solid_can(#{ x: x, y: 0.99, z: z, w: 0.17, h: 0.08, round: 0.02, color: "steel2" });
            solid_ball(#{ x: x, y: 1.06, z: z, size: 0.15, color: if ready { "green" } else { "mark" }, look: "glow" });
            // The colors it takes, on its front
            let t = n.takes;
            for k in 0..t.len() { mark(t[k], x + (k - (t.len() - 1) / 2.0) * 0.38, 0.23, z + 0.47); }
        }
        _ => {
            mark(n.color, x, 0.27, z + 0.48);
            // An open box that fills with goo
            if model("box " + n.color) { build_box(n.color); end_model(); }
            solid_model("box " + n.color, #{ x: x, y: 0, z: z });
            let some = if this.phase == "play" { 0 } else { this.packed };
            if some > 0 { solid_goo(#{ name: "crate" + i, x: x, y: 0.1 + min(some, 6) * 0.045, z: z, w: 0.74, h: 0.72, color: n.color, mood: "joy" }); }
            else { solid_ball(#{ x: x, y: 0.12, z: z, w: 0.62, h: 0.22, color: mix(n.color, "junk", 0.25), look: "jelly" }); }
        }
    }
}

fn over() {
    if this.phase == "play" { draw_map_button(map_button()); }
    badge("Factory " + this.stage, 0.14, 0.03, 0.28);
    badge("Belts " + this.used() + " / " + this.best, 0.435, 0.03, 0.29);
    let now = this.earned();
    star_badge(now, 0.74, 0.03, 0.24);
    if this.stage == 1 && this.phase == "play" && this.used() == 0 && this.draft == () { if (this.tip ?? -1) < 0 { hint("Slide from the crystals to the machine", 1.28); } }
    if this.phase == "play" {
        draw_button(hint_button(), "Hint");
        if (this.tip ?? -1) >= 0 { let says = "Lay it there, or press Hint again"; rect(0.26, 1.375, 0.71, 0.095, 0.045, "shade"); text(says, 0.615, 1.424, 0.042, "light"); }
    }
    if this.phase == "won" && this.wait <= 0.0 {
        draw_card(#{ title: "The factory runs!", good: true, stars: now, goo: "blue", says: if now == 3 { "Not one belt too many" } else if this.used() <= this.best { "Now try it without hints" } else { "Try it with " + counted(this.best, "piece") + " of belt" } }, this.buttons());
    }
}
