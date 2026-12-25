// Goo Rescue. A level is rows of letters: # stone, . open, ^ spikes, ~ lava, c a floor that crumbles. Its `things` are
// [kind, x, y], with how fast it rolls to the right after that: "goo", "R" and "r" for large and small rocks, "lava" for a drip, and "bug". Places are in squares, y down.
// `ink` is how long a line can be, a line no longer than `best` earns three stars, and `line` is one that works, for the tests.

fn start(puzzle) {
    let game = #{ level: first_level() - 1, stars: [], trek: new_trek() };
    game.build();
    game
}

// Its map, with ten levels to a page. Past the last page they just count on
fn journey() { let pages = []; for i in 0..4 { pages.push("Levels " + (i * 10 + 1) + " to " + (i * 10 + 10)); } #{ pages: pages, each: 10, called: "Level", daily: false, back: "Back" } }
fn begin(n) { if n != this.level + 1 { this.show = false; } this.level = n - 1; this.build(); }
// A game kept from before there was a map has every star it won on it
fn catch_up() {
    if this.trek != () { return; }
    this.trek = new_trek();
    this.trek.stars = this.stars; this.trek.reached = max(this.stars.len(), this.level) + 1;
}

// A made level, one of four kinds of place, with what falls there and a line that keeps every goo safe.
fn make(plan) {
    let rows = table(26, 20, ".");
    for y in 0..26 { rows[y][0] = "#"; rows[y][19] = "#"; }
    let many = if plan.place == "slope" { 2 } else { plan.goos };
    let gap = if plan.place == "slope" { 2.6 } else { 2.6 + random() * 0.6 };
    let wide = (many - 1) * gap;
    let things = [];
    let line = [];
    let from = 0.0;
    let to = 0.0;
    switch plan.place {
        // Down in a pit: a roof from wall to wall
        "pit" => {
            let w = (wide + 6.0).to_int() + random(3);
            let x = 2 + random(17 - w);
            let rim = 10 + random(4);
            let deep = 5 + random(3);
            rows = fill(rows, 1, rim, 18, 26 - rim, "#");
            rows = fill(rows, x, rim, w, deep, ".");
            let first = x + (w - wide) / 2.0;
            for i in 0..many { things.push(["goo", first + i * gap, rim + deep - 1.0]); }
            line = [[x + 0.3, rim + 0.9], [x + w / 2.0, rim - 0.4 - w * 0.1], [x + w - 0.3, rim + 0.9]];
            from = x + 1.0;
            to = x + w - 1.0;
        },
        // Out in the open: a dome with both feet on the ground
        "field" => {
            let floor = 15 + random(5);
            rows = fill(rows, 1, floor, 18, 26 - floor, "#");
            if random(2) == 0 { let w = 1 + random(2); rows = fill(rows, 1, floor - 7, w, 7, "#"); }
            if random(2) == 0 { let w = 1 + random(2); rows = fill(rows, 19 - w, floor - 7, w, 7, "#"); }
            let first = 6.4 + random() * (7.2 - wide);
            for i in 0..many { things.push(["goo", first + i * gap, floor - 1.0]); }
            let mid = first + wide / 2.0;
            line = [[first - 2.9, floor - 0.35], [first - 2.5, floor - 3.6], [mid, floor - 5.0 - wide * 0.1], [first + wide + 2.5, floor - 3.6], [first + wide + 2.9, floor - 0.35]];
            from = first - 1.0;
            to = first + wide + 1.0;
        },
        // On a floor that crumbles, over spikes: a net under it
        "crumble" => {
            let w = (wide + 5.0).to_int() + random(3);
            let x = 2 + random(17 - w);
            let floor = 11 + random(4);
            rows = fill(rows, 1, floor, 18, 26 - floor, "#");
            rows = fill(rows, x, floor, w, 1, "c");
            rows = fill(rows, x, floor + 1, w, 24 - floor, ".");
            rows = fill(rows, x, 24, w, 1, "^");
            let first = x + (w - wide) / 2.0;
            for i in 0..many { things.push(["goo", first + i * gap, floor - 1.0]); }
            let y = floor + 2.2 + random() * 1.4;
            line = [[x + 0.4, y], [x + w / 2.0, y + 0.6], [x + w - 0.4, y]];
        },
        // Beside a ledge rocks roll off: a dome close around them
        _ => {
            let floor = 16 + random(4);
            let high = 4;
            let shelf = 3 + random(2);
            let speeds = shuffled([5, 6, 7]);
            rows = fill(rows, 1, floor, 18, 26 - floor, "#");
            rows = fill(rows, 1, floor - high, shelf, high, "#");
            if wide > 4.0 { return (); }
            let first = shelf + 4.8 + random() * 0.6;
            for i in 0..many { things.push(["goo", first + i * gap, floor - 1.0]); }
            for i in 0..3 { things.push([if i % 3 == 2 { "r" } else { "R" }, 2.6 + random() * 0.8, floor - high - 1.4 - i * 3.4, speeds[i]]); }
            let over = random(2);
            things.push(["r", things[over][1] + 0.2, 3.0]);
            let mid = first + wide / 2.0;
            line = [[first - 2.4, floor - 0.35], [first - 2.1, floor - 3.6], [mid, floor - 5.2], [first + wide + 2.1, floor - 3.6], [first + wide + 2.4, floor - 0.35]];
        }
    }
    if to > 0.0 {
        // What falls, from high up over the goos
        for i in 0..min(plan.falling, many * 2) {
            // (Each over one of the goos, and none touching another)
            let x = things[i % many][1] + (random() - 0.5) * 0.5;
            things.push([if random() < 0.5 { "R" } else { "r" }, limit(x, 1.6, 18.4), 2.0 + (i / many) * 3.0 + (i % 2) * 1.5]);
        }
        if plan.lava { for i in 0..1 + random(2) { things.push(["lava", (from + (to - from) * random()).round(), 1 + random(2)]); } }
        if plan.bugs { for i in 0..1 + random(3) { things.push(["bug", 3 + i * 5 + random(4), 5 + random(3)]); } }
    }
    // Half of them the other way round
    if random(2) == 0 {
        for y in 0..26 { rows[y].reverse(); }
        for i in 0..things.len() { things[i][1] = 20 - things[i][1]; if things[i].len() > 3 { things[i][3] = -things[i][3]; } }
        for i in 0..line.len() { line[i][0] = 20.0 - line[i][0]; }
        line.reverse();
    }
    let long = 0.0;
    for i in 1..line.len() { long += distance(line[i - 1][0], line[i - 1][1], line[i][0], line[i][1]); }
    #{ rows: as_text(rows), things: things, ink: (long * (1.6 - plan.hard * 0.3)).ceiling().to_int(), best: long + 0.8, line: line }
}

fn build() {
    let plan = make_level(this.level + 1);
    this.phase = "draw"; this.time = 0.0; this.left = 0.0; this.wait = 0.0; this.line = []; this.used = 0.0; this.drawing = false; this.ink = plan.ink; this.best = plan.best; this.way = plan.line;
    this.pen = [10.0, 9.0]; this.keys = false; this.went = 0.0; this.by = ""; this.firm = true; this.hurt = -1;
    this.ground = []; this.look = plan.rows; this.things = []; this.drips = [];
    for row in plan.rows {
        let cells = [];
        for c in row { cells.push(if c == '#' || c == 'c' { 1 } else { 0 }); }
        this.ground.push(cells);
    }
    for t in plan.things {
        let x = t[1] * 1.0;
        let y = t[2] * 1.0;
        switch t[0] {
            "goo" => this.things.push(ball("goo", x, y, 1.9, 0.6, 1.0)),
            "R" => this.things.push(ball("rock", x, y, 2.5, 0.4, 3.0)),
            "r" => this.things.push(ball("rock", x, y, 1.6, 0.4, 2.0)),
            "bug" => this.things.push(ball("bug", x, y, 1.1, 0.0, 0.3)),
            _ => this.drips.push([x, y])
        }
        if t.len() > 3 { this.things[this.things.len() - 1].vx = t[3] * 1.0; }
    }
}

fn ball(kind, x, y, size, grip, weight) { #{ kind: kind, ball: true, x: x, y: y, size: size, angle: 0.0, vx: 0.0, vy: 0.0, spin: 0.0, grip: grip, bounce: 0.15, weight: weight } }

/* ---- Drawing the line ---- */

fn one() { 0.05 }
fn top() { 0.2 }
fn is_stone(x, y) {
    let c = x.floor().to_int();
    let r = y.floor().to_int();
    c < 0 || c > 19 || r > 25 || (r >= 0 && this.ground[r][c] == 1)
}

fn can_be(x, y) {
    if y < 0.3 || this.is_stone(x, y) { return false; }
    for t in this.things { if distance(t.x, t.y, x, y) < t.size / 2 + 0.2 { return false; } }
    true
}

// Goes on with the line toward a place, up to whatever is in the way.
fn go_on(x, y) {
    this.pen = [x, y];
    if this.line.len() == 0 { if this.can_be(x, y) { this.line.push([x, y]); } return; }
    for i in 0..80 {
        let last = this.line[this.line.len() - 1];
        let far = distance(last[0], last[1], x, y);
        if far < 0.6 || this.used >= this.ink { return; }
        let nx = last[0] + (x - last[0]) / far * 0.6;
        let ny = last[1] + (y - last[1]) / far * 0.6;
        if !this.can_be(nx, ny) { return; }
        this.line.push([nx, ny]);
        this.used += 0.6;
    }
}

fn on_press(x, y) {
    if this.phase != "draw" || this.on_map() { return false; }
    this.keys = false;
    this.line = []; this.used = 0.0; this.drawing = true;
    this.go_on(x / one(), (y - top()) / one());
    true
}

fn on_move(x, y) { if this.drawing && this.phase == "draw" { this.go_on(x / one(), (y - top()) / one()); } true }
fn on_release(x, y) { if this.drawing && this.phase == "draw" { this.let_go(); } true }

fn let_go() {
    this.drawing = false;
    // (A tap or a slip isn't a line)
    if this.line.len() < 4 { this.line = []; this.used = 0.0; return; }
    this.phase = "watch"; this.went = 0.0;
    this.firm = false;
    for p in this.line { for a in 0..8 { if this.is_stone(p[0] + sin(a * 0.7854) * 0.62, p[1] + cos(a * 0.7854) * 0.62) { this.firm = true; break; } } if this.firm { break; } }
    // Each piece is as long as two steps, so they overlap
    let i = 0;
    let many = this.line.len();
    while i < many - 1 {
        let a = this.line[i];
        let b = this.line[min(i + 2, many - 1)];
        let long = distance(a[0], a[1], b[0], b[1]);
        this.things.push(#{ kind: "line", x: (a[0] + b[0]) / 2, y: (a[1] + b[1]) / 2, w: long + 0.3, h: 0.36, angle: atan(b[1] - a[1], b[0] - a[0]).to_degrees(), vx: 0.0, vy: 0.0, spin: 0.0, fixed: this.firm, grip: 0.2, bounce: 0.1, weight: 0.6 });
        i += 2;
    }
    sound("set");
    if !this.firm { rise("Not touching stone!", 0.5, 0.6, 0.055, "light"); }
    // Floors that crumble
    let fell = false;
    for y in 0..this.look.len() { let x = 0; for c in this.look[y] { if c == 'c' { this.ground[y][x] = 0; fell = true; burst((x + 0.5) * one(), top() + (y + 0.5) * one(), "crumble", 4); } x += 1; } }
    if fell { sound("crumble"); shake(0.25); }
}

// (Space and Enter would press the only button there is while it plays out, and start a level over that's about to be won)
fn on_key(key) {
    if this.on_map() { return this.trek_key(key); }
    if key == "m" { for s in this.spots() { if s.id == "map" { return this.on_spot("map"); } } return false; }
    if key == "r" { this.build(); return true; } if key == "h" && this.phase == "draw" { return this.on_spot("hint"); }
    this.phase == "watch" && (key == " " || key == "Enter")
}

fn buttons() { if this.phase == "won" { [["next", "Next", "Next level"], ["again", "Again", "Play this level again"], ["map", "Map"]] } else { [["again", "Try again"], ["show", "Show me", "Try again, with a hint"]] } }
fn hint_button() { #{ id: "hint", x: 0.32, y: 0.035, w: 0.17, h: 0.08, label: if this.show == true { "Hide where to draw" } else { "Show where to draw" } } }
fn map_button() { #{ id: "map", x: 0.505, y: 0.035, w: 0.19, h: 0.08, label: "Map of the levels" } }
fn spots() {
    this.catch_up();
    if this.on_map() { return this.trek_spots(); }
    if this.phase == "draw" { return [this.hint_button(), map_button()]; }
    if this.phase == "watch" { return [again_button("Start this level again")]; }
    if this.wait > 0.0 { [] } else { card_spots(this.buttons()) }
}

fn on_spot(id) {
    this.catch_up();
    if this.on_map() { return this.trek_spot(id); }
    if id == "hint" { this.show = this.show != true; if this.way == () { this.way = make_level(this.level + 1).line; } sound("idea"); return "keep"; }
    sound("tap");
    // (What a hint shows stays there while this level is tried again)
    this.trek.level = this.level + 1;
    if id == "map" { this.line = []; this.used = 0.0; this.drawing = false; this.open_trek(); return "keep"; }
    this.trek_play(this.level + if id == "next" { 2 } else { 1 });
    if id == "show" { this.show = true; }
    "fresh"
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    this.catch_up();
    if this.on_map() { return false; }
    this.wait = max(this.wait - seconds, 0.0);
    this.time += seconds;
    if demo() && this.demo_level(seconds) { return true; }
    if demo() && this.phase == "draw" { this.demo_draw(seconds); return true; }
    if this.phase == "draw" {
        let dx = 0.0;
        let dy = 0.0;
        if held("ArrowLeft") || held("a") { dx -= 1.0; }
        if held("ArrowRight") || held("d") { dx += 1.0; }
        if held("ArrowUp") || held("w") { dy -= 1.0; }
        if held("ArrowDown") || held("s") { dy += 1.0; }
        if dx != 0.0 || dy != 0.0 || held(" ") {
            this.keys = true;
            let to = [limit(this.pen[0] + dx * 8.0 * min(seconds, 0.05), 1.0, 19.0), limit(this.pen[1] + dy * 8.0 * min(seconds, 0.05), 0.5, 25.0)];
            if held(" ") { if !this.drawing { this.line = []; this.used = 0.0; this.drawing = true; } this.go_on(to[0], to[1]); }
            this.pen = to;
        }
        if this.keys && this.drawing && !held(" ") { this.let_go(); }
        return true;
    }
    if this.phase != "watch" { return true; }
    // Always in the same small steps, so a line works the same way on every device
    this.left = min(this.left + seconds, 0.1);
    while this.left >= 0.02 && this.phase == "watch" { this.left -= 0.02; this.step(); }
    true
}

fn step() {
    let was = this.went;
    this.went += 0.02;
    // Lava rains for the first four seconds
    if this.went < 4.0 && (this.went / 0.3).to_int() != (was / 0.3).to_int() && this.things.len() < 95 {
        for d in this.drips { this.things.push(ball("lava", d[0] + sin(this.went * 9.0) * 0.5, d[1], 0.75, 0.0, 0.5)); }
    }
    let goos = [];
    for t in this.things { if t.kind == "goo" { goos.push(t); } }
    for i in 0..this.things.len() {
        let t = this.things[i];
        if t.kind != "bug" { continue; }
        // Bugs fly to the goo that's closest, a little to one side and then the other, to find a way around
        let to = goos[0];
        for g in goos { if distance(g.x, g.y, t.x, t.y) < distance(to.x, to.y, t.x, t.y) { to = g; } }
        let far = max(distance(to.x, to.y, t.x, t.y), 0.1);
        let sway = sin(this.went * 1.7 + i * 2.1) * 1.1;
        let dx = (to.x - t.x) / far;
        let dy = (to.y - t.y) / far;
        this.things[i].vx = t.vx + ((dx - dy * sway) * 6.5 - t.vx) * 0.12;
        this.things[i].vy = t.vy + ((dy + dx * sway) * 6.5 - t.vy) * 0.12 - 16.0 * 0.02;
    }
    this.things = physics(this.things, 16.0, 0.02, this.ground, 1);
    let i = 0;
    while i < this.things.len() {
        let t = this.things[i];
        if t.kind == "lava" && t.y > 24.0 { this.things.remove(i); continue; }
        if t.kind != "goo" { i += 1; continue; }
        // What a goo's foot is in
        let c = limit(t.x.floor().to_int(), 0, 19);
        let r = limit((t.y + 0.7).floor().to_int(), 0, 25);
        let under = this.look[r].sub_string(c, 1);
        if under == "~" { this.lose(t, "lava"); return; }
        if under == "^" { this.lose(t, "spikes"); return; }
        for n in 0..this.things.len() {
            let o = this.things[n];
            // (A fast rock may have bounced off again by now, so what it touched on the way counts too)
            if (o.kind == "rock" || o.kind == "lava" || o.kind == "bug") && (distance(o.x, o.y, t.x, t.y) < (o.size + t.size) / 2 + 0.05 || (t.touches != () && t.touches.contains(n))) { this.lose(t, o.kind); return; }
        }
        i += 1;
    }
    if this.went >= setting("seconds") {
        this.phase = "won"; this.wait = 0.7;
        while this.stars.len() <= this.level { this.stars.push(0); }
        this.stars[this.level] = max(this.stars[this.level], this.earned());
        this.trek.level = this.level + 1; this.trek_won(this.earned());
        sound("win");
        fireworks(["hero", "star", "grass", "bug"], 0.5);
    }
}

fn lose(t, by) {
    this.phase = "lost"; this.wait = 0.8; this.by = by; this.hurt = t.x;
    sound("ouch"); shake(0.5);
    burst(t.x * one(), top() + t.y * one(), "hero", 26);
}

fn earned() { if this.used <= this.best { 3 } else if this.used <= this.best * 1.35 { 2 } else { 1 } }
fn finished() { false }
fn status() { this.catch_up(); if this.on_map() { return "The map. " + counted(this.trek_total(), "star") + " so far"; } "Level " + (this.level + 1) + ". " + switch this.phase { "draw" => "Draw a line", "watch" => "Hold on for " + counted(max(setting("seconds") - this.went, 0.0).ceiling().to_int(), "second"), "won" => "Everyone is safe", _ => "A goo was caught" } }

/* ---- A demo ---- */

// Levels far on, that nobody is about to play: true while there's nothing to do but look at a card or a new level
fn demo_level(seconds) {
    if this.auto == () { this.auto = #{ t: 0.0, on: "" }; this.level = 40 + random(400); this.build(); }
    if this.auto.on != this.phase + this.level { this.auto.on = this.phase + this.level; this.auto.t = 0.0; this.auto.at = 0; this.auto.way = (); }
    this.auto.t += seconds;
    if this.phase == "won" || this.phase == "lost" { if this.auto.t > 3.5 { this.level += 1; this.build(); sound("tap"); } return true; }
    false
}
// Draws the line that helps, as fast as a hand would
fn demo_draw(seconds) {
    if this.auto.way == () { this.auto.way = make_level(this.level + 1).line; this.pen = this.auto.way[0]; }
    this.keys = true;
    if this.auto.t < 1.6 { return; }
    if !this.drawing { this.line = []; this.used = 0.0; this.drawing = true; this.auto.at = 1; this.go_on(this.pen[0], this.pen[1]); sound("tap"); }
    let left = 7.0 * min(seconds, 0.05);
    while left > 0.0 && this.auto.at < this.auto.way.len() {
        let to = this.auto.way[this.auto.at]; let far = distance(this.pen[0], this.pen[1], to[0], to[1]);
        if far <= left { this.go_on(to[0], to[1]); left -= max(far, 0.01); this.auto.at += 1; }
        else { this.go_on(this.pen[0] + (to[0] - this.pen[0]) / far * left, this.pen[1] + (to[1] - this.pen[1]) / far * left); left = 0.0; }
    }
    // (And looks at it for a moment before letting go)
    if this.auto.at < this.auto.way.len() { this.auto.rest = 0.0; } else { this.auto.rest += seconds; if this.auto.rest > 0.4 { this.let_go(); } }
}

/* ---- Pictures ---- */

// Draws stretches `more` squares larger all round than they are, with round ends
fn lay(list, more, down, color) { let u = one(); draw_stretches(list, 0.0, top() + down * u, u, more, 0.5 + more, color); }

fn draw() {
    let u = one();
    let t = top();
    let high = this.look.len();
    // The cave behind everything, with lighter patches
    plain_rect(-0.05, t, 1.1, 1.4, "cave");
// (Farther rock in layers, darker the deeper it is, with light that falls in from the opening)
    for k in 0..5 {
        let y = t + 0.2 + k * 0.24; let ink = fade("ink", 0.13);
        plain_rect(-0.05, y + 0.05, 1.1, 1.4, ink);
        for i in 0..7 { let s = 0.2 + luck(k * 11 + i) * 0.1; plain_oval(-0.08 + i * 0.165 + luck(k * 7 + i) * 0.05 - s * 0.1, y + 0.05 - s * 0.16, s, s * 0.32, ink); }
    }
    for i in 0..14 { let s = 0.03 + luck(i) * 0.05; let x = luck(i + 40); let y = t + 0.12 + luck(i + 80) * 1.0; plain_oval(x - s / 2, y, s * 1.3, s * 0.8, fade("cave2", 0.7)); }
    // The ground goes on to each side and below, for a screen of another shape
    let soil = mix("stone", "edge", 0.45);
    for s in [0, 1] { let x = if s == 0 { -1.62 } else { 1.0 }; plain_rect(x, t - 0.01, 1.62, 3.0, soil); plain_rect(x, t - 0.03, 1.62, 0.04, "grass"); for i in 0..17 { plain_oval(x + i * 0.1 - 0.02, t - 0.015, 0.12, 0.05, "grass"); } for i in 0..22 { let r = 0.03 + luck(i + s * 50) * 0.05; plain_oval(x + luck(i * 3 + s * 9) * 1.5 + 0.03, t + 0.1 + luck(i + 31 + s * 40) * 1.3, r * 1.3, r * 0.9, mix("stone", "edge", 0.25 + (i % 2) * 0.4)); } }
    plain_rect(-0.02, t + high * u, 1.04, 2.0, soil);
    // Crystals that grow in the dark back there, and roots from above
    for i in 0..5 { let x = 0.12 + i * 0.19; let y = t + 0.3 + luck(i * 7 + 3) * 0.7; let c = ["#8f7fd8", "#5fa8c8", "#b87fc0"][i % 3]; glow(x - 0.05, y - 0.05, 0.1, 0.1, 0.06, fade(c, 0.22)); for k in 0..3 { let h = 0.07 - abs(k - 1) * 0.022; sign("drop", x - 0.034 + k * 0.021, y - h, 0.024, h * 1.25, fade(c, 0.4), (k - 1) * 22.0); } }
    for i in 0..3 { let x = 0.3 + i * 0.2 + 0.012 * wave(0.25, i * 2.0); line(x, t - 0.1, x + 0.2, t + 0.95, 0.07 + i * 0.03, fade("#ffe9b8", 0.055)); }
    if this.on_map() { this.draw_trek(); return; }
    for y in 0..high {
        let x = 0;
        for c in this.look[y] {
            if c == '~' { let up = if y == 0 || this.look[y - 1].sub_string(x, 1) != "~" { 0.25 + 0.12 * sin(this.time * 2.5 + x * 0.9) } else { -0.1 }; plain_rect(x * u - 0.001, t + (y + up) * u, u + 0.002, u * (1.12 - up), mix("lava", "lava2", limit(0.75 - (y - 20) * 0.16 + 0.12 * sin(this.time * 2.0 + x), 0.0, 1.0))); }
            else if c == '^' { triangle(x * u + 0.002, t + (y - 0.35) * u, u - 0.004, u * 1.4, if x % 2 == 0 { "spike" } else { "spike2" }); }
            x += 1;
        }
    }
    // Stone: a dark edge, a body, pebbles, and grass where it's open above. 1 is stone, and 2 is floor that crumbles.
    let kinds = [];
    for y in 0..high {
        let row = this.ground[y];
        let x = 0;
        for c in this.look[y] { if row[x] != 0 { row[x] = if c == 'c' { 2 } else { 1 }; } x += 1; }
        kinds.push(row);
    }
    let stone = stretches(kinds, 1, 1);
    let soft = stretches(kinds, 2, 2);
    lay(stone, 0.31, 0.0, "edge");
    lay(soft, 0.2, 0.0, "edge");
    lay(stone, 0.19, 0.0, mix("stone", "light", 0.16));
    lay(stone, 0.02, 0.2, "stone");
    lay(soft, 0.1, 0.0, "crumble");
    for y in 0..high {
        let row = kinds[y];
        for x in 0..20 {
            if row[x] == 0 { continue; }
            let n = (x * 5 + y * 3 + (x * y) % 4) % 9;
            if row[x] == 2 { line((x + 0.3) * u, t + (y + 0.15) * u, (x + 0.55 + n * 0.03) * u, t + (y + 0.8) * u, 0.006, "crumble2"); }
            else if y > 0 && this.ground[y - 1][x] == 0 && y > 1 && this.look[y - 1].sub_string(x, 1) != "~" { plain_rect((x - 0.2) * u, t + (y - 0.24) * u, u * 1.4, u * 0.36, "grass"); plain_oval((x + 0.1) * u, t + (y - 0.14) * u, u * 0.8, u * 0.62, "grass"); let bend = sin(this.time * 1.6 + x * 0.9) * 0.16; for b in 0..2 { line((x + 0.25 + b * 0.5) * u, t + (y - 0.1) * u, (x + 0.2 + b * 0.55 + bend) * u, t + (y - 0.55) * u, 0.007, "grass"); } line((x - 0.1) * u, t + (y - 0.16) * u, (x + 1.1) * u, t + (y - 0.16) * u, 0.006, "grass2"); }
            else if n == 0 { let s = u * (0.8 + (x + y) % 3 * 0.22); oval((x + 0.5) * u - s / 2, t + (y + 0.5) * u - s / 2, s, s * 0.8, "stone2"); }
            else if n == 4 { plain_oval((x + 0.1) * u, t + (y + 0.35) * u, u * 1.1, u * 0.34, mix("stone", "edge", 0.2)); }
        }
    }
    for d in this.drips { let x = d[0] * u; let y = t + d[1] * u; let s = 0.05 + 0.008 * sin(this.time * 5.0 + x * 9.0); plain_oval(x - 0.045, y - 0.06, 0.09, 0.06, "edge"); plain_oval(x - s / 2, y - 0.04, s, s * 1.3, "lava"); plain_oval(x - s * 0.25, y - 0.02, s * 0.5, s * 0.6, "lava2"); }
    this.draw_line(u, t);
    for i in 0..this.things.len() {
        let a = this.things[i];
        let s = if a.size == () { 0.0 } else { a.size * u };
        let x = a.x * u;
        let y = t + a.y * u;
        switch a.kind {
            "rock" => {
                plain_oval(x - s * 0.53, y - s * 0.51, s * 1.06, s * 1.06, mix("rock", "ink", 0.55)); oval(x - s / 2, y - s / 2, s, s, "rock"); plain_oval(x - s * 0.32, y - s * 0.4, s * 0.4, s * 0.24, fade("light", 0.4));
                let turn = a.angle.to_radians();
                for k in 0..3 { let w = s * (0.2 + k * 0.05); plain_oval(x + cos(turn + k * 2.1) * s * 0.26 - w / 2, y + sin(turn + k * 2.1) * s * 0.26 - w / 2, w, w, fade("ink", 0.18)); }
            }
            "lava" => { plain_oval(x - s * 0.62, y - s * 0.62, s * 1.24, s * 1.24, "lava"); plain_oval(x - s * 0.32, y - s * 0.36, s * 0.64, s * 0.64, "lava2"); }
            "bug" => {
                let flap = sin(this.time * 34.0 + i) * 0.35;
                for side in [-1, 1] { plain_oval(x + side * s * 0.42 - s * 0.3, y - s * (0.72 + flap * side * 0.3), s * 0.6, s * 0.5, "wing"); }
                goo(#{ name: "bug" + i, x: x - s / 2, y: y - s / 2, size: s, color: "bug", mood: "angry", eyes: "slits", foot: 0 });
            }
            "goo" => if !(this.phase == "lost" && a.x == this.hurt) { goo(#{ name: "goo" + i, x: x - s * 0.54, y: y - s * 0.56, size: s * 1.08, color: "hero", mood: if this.phase == "won" { "joy" } else if this.phase == "lost" { "sad" } else if this.phase == "watch" { "worried" } else { "surprised" } }); },
            _ => ()
        }
    }
    if this.keys && this.phase == "draw" { ring(this.pen[0] * u - 0.03, t + this.pen[1] * u - 0.03, 0.06, 0.06, 0.009, "light"); }
    this.over();
}

fn draw_line(u, t) {
    if this.phase == "draw" {
        // Where a hint says to draw, in dashes
        if this.show == true { for i in 1..this.way.len() {
            let a = this.way[i - 1]; let b = this.way[i]; let far = distance(a[0], a[1], b[0], b[1]);
            let n = max((far / 0.9).to_int(), 1);
            for k in 0..n { let p = (k + 0.2) / n; let q = (k + 0.75) / n; line((a[0] + (b[0] - a[0]) * p) * u, t + (a[1] + (b[1] - a[1]) * p) * u, (a[0] + (b[0] - a[0]) * q) * u, t + (a[1] + (b[1] - a[1]) * q) * u, 0.016, "hint"); }
        } }
        let many = this.line.len();
        for i in 1..many { let a = this.line[i - 1]; let b = this.line[i]; line(a[0] * u, t + a[1] * u, b[0] * u, t + b[1] * u, 0.03, "light"); }
        for i in 1..many { if i % 2 == 0 { continue; } let a = this.line[i - 1]; let b = this.line[i]; line(a[0] * u, t + a[1] * u, b[0] * u, t + b[1] * u, 0.018, "line"); }
        return;
    }
    if this.firm {
        let way = [];
        for p in this.line { way.push([p[0] * u, t + p[1] * u]); }
        if way.len() > 1 { tube(way, 0.03, "line"); }
        return;
    }
    for a in this.things { if a.kind == "line" { rect((a.x - a.w / 2) * u, t + (a.y - 0.25) * u, a.w * u, 0.5 * u, 0.25 * u, "line", a.angle); } }
}

fn over() {
    badge("Level " + (this.level + 1), 0.03, 0.03, 0.27);
    let now = this.earned();
    star_badge(now, 0.71, 0.03, 0.26);
    // How much goo is left for the line, or how long until it's over
    if this.phase == "draw" {
        let part = max(1.0 - this.used / this.ink, 0.0);
        rect(0.2, 0.128, 0.6, 0.042, 0.021, "shade");
        if part > 0.04 { rect(0.206, 0.134, 0.588 * part, 0.03, 0.015, "line"); }
        for m in [this.best, this.best * 1.35] { if m < this.ink { let x = 0.206 + 0.588 * (1.0 - m / this.ink); plain_rect(x - 0.003, 0.13, 0.006, 0.038, "star"); } }
        draw_button(this.hint_button(), "Hint");
        draw_button(map_button(), "Map");
        if this.show == true && this.line.len() == 0 { hint("Draw along the dashes, then let go", 1.42); }
        else if this.level == 0 && this.line.len() == 0 { hint("Draw a line over the goos", 0.517); }
    } else {
        draw_button(again_button(""), "Try again");
        if this.phase == "watch" {
            let part = limit(1.0 - this.went / setting("seconds"), 0.0, 1.0);
            rect(0.2, 0.128, 0.6, 0.042, 0.021, "shade");
            if part > 0.04 { rect(0.206, 0.134, 0.588 * part, 0.03, 0.015, "star"); }
        }
    }
    if (this.phase == "won" || this.phase == "lost") && this.wait <= 0.0 {
        let won = this.phase == "won";
        let title = if won { "Everyone is safe!" } else { switch this.by { "rock" => "Hit by a rock", "lava" => "Burned by lava", "bug" => "The bugs got in", _ => "Onto the spikes" } };
        draw_card(#{ title: title, good: won, stars: if won { now }, goo: "hero" }, this.buttons());
    }
}
