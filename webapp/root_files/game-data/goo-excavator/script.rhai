// Goo Excavator. `ground` is rows of 10 squares: 0 open, 1 to 4 ground that's harder the higher it is, 5 a boulder. `ore` has
// what's in the same squares: 0 nothing, 1 to 4 gems, 9 the treasure. The machine is at square `x`, `y`, and row -1 is the
// grass at the top. It goes from square to square, `to` being the one it's on its way to, or ().

fn start(puzzle) {
    let game = #{ site: 1, coins: 0, drill: 0, hold: 0, engine: 0, battery: 0, trips: 0 };
    game.build();
    game
}

fn wide() { 10 }
fn worth(n) { [0, 10, 25, 60, 150, 0, 0, 0, 0, 0][n] }
fn room() { 6 + this.hold * 4 }
fn charge() { 24.0 + this.battery * 12.0 }
fn pace() { 3.6 + this.engine * 0.7 }
fn dig_time(kind) { [0.0, 0.2, 0.42, 0.85, 1.6][kind] / (1.0 + this.drill * 0.55) }

fn build() {
    this.phase = "dig"; this.x = 4.0; this.y = -1.0; this.to = (); this.way = [1, 0]; this.cargo = []; this.left = this.charge(); this.chest = false; this.time = 0.0; this.wait = 0.0; this.dug = 0.0; this.digging = false; this.stick = (); this.pull = [0.0, 0.0]; this.low = 0.0; this.shown = -1.0;
    let high = min(20 + this.site * 8, 60);
    this.ground = []; this.ore = [];
    for r in 0..high {
        let row = [];
        let own = [];
        let deep = r * 1.0 / high;
        for c in 0..wide() {
            let n = deep * 3.3 + random() * 1.1 - 0.15 + min(this.site * 0.06, 0.6);
            let kind = limit(n.floor().to_int() + 1, 1, 4);
            if r > 2 && r < high - 2 && random() < 0.06 { kind = 5; }
            row.push(kind);
            own.push(if kind == 5 || r == 0 || random() > 0.17 { 0 } else { limit((r / 9.0 + random() * 1.3).floor().to_int() + 1, 1, 4) });
        }
        this.ground.push(row);
        this.ore.push(own);
    }
    this.goal = random(8) + 1;
    this.ore[high - 1][this.goal] = 9;
    this.ground[high - 1][this.goal] = min(this.ground[high - 1][this.goal], 4);
}

/* ---- Steering ---- */

fn on_press(x, y) { if this.phase != "dig" { return false; } this.stick = [x, y]; this.pull = [0.0, 0.0]; true }

fn on_move(x, y) {
    if this.stick == () { return true; }
    let dx = x - this.stick[0];
    let dy = y - this.stick[1];
    let far = distance(0, 0, dx, dy);
    if far > 0.13 { this.stick = [x - dx / far * 0.13, y - dy / far * 0.13]; dx = dx / far * 0.13; dy = dy / far * 0.13; }
    this.pull = if far < 0.02 { [0.0, 0.0] } else { [dx / 0.13, dy / 0.13] };
    true
}

fn on_release(x, y) { this.stick = (); this.pull = [0.0, 0.0]; true }

fn upgrades() { ["drill", "hold", "engine", "battery"] }
fn price(id) { if this[id] >= 6 { 0 } else { let first = switch id { "drill" => 80, "hold" => 50, "engine" => 60, _ => 50 }; first * (this[id] + 1) * (this[id] + 2) / 2 } }
fn at_top() { this.phase == "dig" && this.y < -0.6 }

fn spots() {
    if this.phase == "won" { return if this.wait > 0.0 { [] } else { [#{ id: "on", x: 0.2, y: 0.9, w: 0.6, h: 0.13, label: "Site " + (this.site + 1) }] }; }
    if !this.at_top() { return []; }
    let all = [];
    for i in 0..4 { let id = upgrades()[i]; all.push(#{ id: id, x: 0.03 + i * 0.238, y: 1.23, w: 0.226, h: 0.29, label: named(id) + ", " + this.price(id) + " coins" }); }
    all
}

fn named(id) { switch id { "drill" => "Drill", "hold" => "Hold", "engine" => "Engine", _ => "Battery" } }

fn on_key(key) { if ["1", "2", "3", "4"].contains(key) && this.at_top() { this.on_spot(upgrades()[parse_int(key) - 1]) } else { false } }

fn on_spot(id) {
    if id == "on" { sound("tap"); this.site += 1; this.build(); return true; }
    let cost = this.price(id);
    let x = 0.143 + upgrades().index_of(id) * 0.238;
    if this[id] >= 6 { sound("no"); return false; }
    if this.coins < cost { sound("no"); rise("Need " + (cost - this.coins) + " more", limit(x, 0.17, 0.83), 1.2, 0.045, "light"); return "keep"; }
    this.coins -= cost;
    this[id] += 1;
    this.left = this.charge();
    sound("buy");
    burst(x, 1.33, "gold", 14);
    true
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    this.wait = max(this.wait - seconds, 0.0);
    this.time += seconds;
    if this.phase != "dig" { return true; }
    seconds = min(seconds, 0.05);
    // It goes one way at a time, the one that's pushed most
    let dx = this.pull[0];
    let dy = this.pull[1];
    if held("ArrowLeft") || held("a") { dx -= 1.0; }
    if held("ArrowRight") || held("d") { dx += 1.0; }
    if held("ArrowUp") || held("w") { dy -= 1.0; }
    if held("ArrowDown") || held("s") { dy += 1.0; }
    this.digging = false;
    if this.to == () && max(abs(dx), abs(dy)) > 0.25 {
        let way = if abs(dx) > abs(dy) { [if dx > 0.0 { 1 } else { -1 }, 0] } else { [0, if dy > 0.0 { 1 } else { -1 }] };
        if way != this.way { this.dug = 0.0; this.way = way; }
        let c = this.x.round().to_int() + way[0];
        let r = this.y.round().to_int() + way[1];
        if c >= 0 && c < wide() && r >= -1 && r < this.ground.len() {
            let kind = if r < 0 { 0 } else { this.ground[r][c] };
            if kind == 0 { this.to = [c, r]; }
            else if kind < 5 {
                this.digging = true;
                this.dug += seconds / this.dig_time(kind);
                if random() < 0.35 { sound("dig"); let p = this.seen(this.x + way[0] * 0.55, this.y + way[1] * 0.55); burst(p[0], p[1], "dirt" + kind, 2); }
                if this.dug >= 1.0 { this.dug = 0.0; this.ground[r][c] = 0; this.to = [c, r]; let p = this.seen(c, r); burst(p[0], p[1], "dirt" + kind, 10); }
            }
        }
    }
    if this.to != () {
        let by = this.pace() * seconds;
        let far = distance(this.x, this.y, this.to[0], this.to[1]);
        if far <= by { this.x = this.to[0] * 1.0; this.y = this.to[1] * 1.0; this.to = (); this.reach(); }
        else { this.x += (this.to[0] - this.x) / far * by; this.y += (this.to[1] - this.y) / far * by; }
    }
    if this.phase != "dig" { return true; }
    if this.y > -0.5 {
        this.left -= seconds;
        if this.left <= 0.0 { this.tow(); }
    } else { this.left = min(this.left + seconds * this.charge(), this.charge()); }
    this.shown += (this.y - this.shown) * min(seconds * 5.0, 1.0);
    true
}

fn reach() {
    let c = this.x.to_int();
    let r = this.y.to_int();
    let p = this.seen(this.x, this.y);
    if r < 0 {
        // Home: everything is sold, and the battery charges
        if this.cargo.len() > 0 {
            let sum = 0;
            for n in this.cargo { sum += worth(n); }
            this.coins += sum; this.cargo = []; this.trips += 1;
            sound("sell"); rise("+" + sum, p[0], p[1] - 0.1, 0.08, "gold"); burst(p[0], p[1], "gold", 24);
        }
        if this.chest { this.phase = "won"; this.wait = 1.0; this.stick = (); this.pull = [0.0, 0.0]; this.chest = false; this.coins += 100 + this.site * 100; sound("win"); for k in 0..4 { burst(0.2 + k * 0.2, 0.5, "g" + (k + 1), 22); } }
        return;
    }
    let n = this.ore[r][c];
    if n == 0 { return; }
    if n == 9 { this.chest = true; this.ore[r][c] = 0; sound("chest"); rise("Treasure!", p[0], p[1] - 0.08, 0.08, "gold"); burst(p[0], p[1], "gold", 30); return; }
    if this.cargo.len() >= this.room() { sound("full"); rise("Hold is full", limit(p[0], 0.2, 0.8), p[1] - 0.08, 0.055, "light"); return; }
    this.cargo.push(n);
    this.ore[r][c] = 0;
    sound("gem"); burst(p[0], p[1], "g" + n, 10); rise("+" + worth(n), p[0], p[1] - 0.08, 0.05, "g" + n);
}

fn tow() {
    sound("out"); shake(0.4);
    rise("Battery empty!", 0.5, 0.55, 0.08, "light");
    if this.chest { this.chest = false; this.ore[this.ground.len() - 1][this.goal] = 9; }
    this.cargo = []; this.x = 4.0; this.y = -1.0; this.to = (); this.dug = 0.0; this.left = 1.0; this.stick = (); this.pull = [0.0, 0.0]; this.trips += 1;
}

fn finished() { false }
fn status() { "Site " + this.site + ". " + this.coins + " coins, " + this.cargo.len() + " of " + this.room() + " gems in the hold, battery " + (this.left / this.charge() * 100.0).round().to_int() + " percent" }

/* ---- Drawing. The view is 10 squares across, and follows the machine down ---- */

fn one() { 0.1 }
fn from() { limit(this.shown, 1.2, max(this.ground.len() - 7.0, 1.2)) }
fn seen(x, y) { [(x + 0.5) * one(), 0.72 + (y - this.from()) * one()] }

// Every stretch of squares that hold `least` or more, along and down, as [x, y, w, h], so ground is drawn in a few smooth pieces
fn stretches(rows, least) {
    let list = [];
    let high = rows.len();
    let across = rows[0].len();
    let open = [];
    open.pad(across, -1);
    for y in 0..high {
        let row = rows[y];
        let from = -1;
        for x in 0..across {
            if row[x] >= least {
                if from < 0 { from = x; }
                if open[x] < 0 { open[x] = y; }
            } else {
                if from >= 0 { list.push([from, y, x - from, 1]); from = -1; }
                if open[x] >= 0 { if y - open[x] > 1 { list.push([x, open[x], 1, y - open[x]]); } open[x] = -1; }
            }
        }
        if from >= 0 { list.push([from, y, across - from, 1]); }
    }
    for x in 0..across { if open[x] >= 0 && high - open[x] > 1 { list.push([x, open[x], 1, high - open[x]]); } }
    list
}

// Draws stretches `more` squares larger all round than they are, with round ends. The first column is off the left side.
fn lay(list, from, more, lower, color) {
    let u = one();
    for s in list { plain_rect((s[0] - 1 - more) * u, from + (s[1] - more + lower) * u, (s[2] + more * 2) * u, (s[3] + more * 2) * u, 0.4 * u, color); }
}

fn draw() {
    let u = one();
    let top = 0.72 - (this.from() + 0.5) * u;
    let high = this.ground.len();
    if top > -0.1 { this.draw_top(top); }
    plain_rect(-0.05, max(top, -0.05), 1.1, 1.8, "cave");
    let first = max(((-top / u).floor()).to_int() - 1, 0);
    let last = min(first + 18, high);
    // The ground, in layers that run into each other: each harder kind lies over the one before, with light on its upper edge
    let kinds = [];
    let holes = [];
    for r in first..last {
        let deep = limit(r * 4 / high + 1, 1, 4);
        let line = [deep];
        let open = [0];
        let kind = 0;
        for k in this.ground[r] {
            if k != 0 && k != 5 { kind = k; } else { kind = deep; }
            line.push(kind);
            open.push(if k == 0 { 1 } else { 0 });
        }
        line.push(deep);
        open.push(0);
        kinds.push(line);
        holes.push(open);
    }
    let down = top + first * u;
    if kinds.len() > 0 {
        plain_rect(-0.05, max(down, top), 1.1, kinds.len() * u, "dirt1");
        for k in 2..5 {
            let list = stretches(kinds, k);
            lay(list, down, 0.05, -0.05, mix("dirt" + k, "light", 0.16));
            lay(list, down, 0.05, 0.03, "dirt" + k);
        }
        for r in 0..kinds.len() {
            let at = r + first;
            let y = down + r * u;
            for c in 0..wide() + 2 {
                let n = (at * 5 + c * 3 + (at * c) % 4) % 9;
                if n > 6 || n == 2 || holes[r][c] == 1 { continue; }
                let fill = "dirt" + kinds[r][c];
                let x = (c - 1) * u;
                if n < 4 { let s = 0.018 + n * 0.006; plain_oval(x + 0.015 + n * 0.013, y + 0.02 + (n * 7 % 5) * 0.012, s * 1.5, s, mix(fill, "edge", 0.22)); }
                else if n == 4 { oval(x + 0.03, y + 0.04, 0.034, 0.026, mix(fill, "light", 0.12)); }
                else { plain_oval(x + 0.045, y + 0.055, 0.03, 0.02, mix(fill, "light", 0.18)); }
            }
        }
        // What's been dug out, with a dark edge and round ends
        let dug = stretches(holes, 1);
        lay(dug, down, 0.1, 0.0, "edge");
        lay(dug, down, 0.0, 0.05, "cave");
    }
    if top > -0.1 { plain_rect(-0.05, top - 0.012, 1.1, 0.03, "grass"); for i in 0..27 { plain_oval(i * 0.042 - 0.04, top - 0.008, 0.05, 0.045 + (i % 3) * 0.008, "grass"); } for i in 0..32 { let x = i * 0.033; line(x, top - 0.008, x + sin(this.time * 1.5 + i * 0.7) * 0.008, top - 0.034 - (i % 4) * 0.005, 0.006, if i % 2 == 0 { "grass" } else { "grass2" }); } line(-0.05, top - 0.012, 1.05, top - 0.012, 0.008, "grass2"); for c in 0..wide() { if this.ground[0][c] == 0 { plain_rect(c * u + 0.004, top - 0.02, u - 0.008, 0.07, "cave"); } } }
    for r in first..last {
        for c in 0..wide() {
            let x = c * u;
            let y = top + r * u;
            if this.ground[r][c] == 5 { oval(x + 0.004, y + 0.006, u - 0.008, u - 0.012, "boulder"); oval(x + 0.022, y + 0.018, u * 0.36, u * 0.3, mix("boulder", "light", 0.3)); continue; }
            let n = this.ore[r][c];
            if n == 9 { this.draw_chest(x + 0.05, y + 0.052, 0.094); }
            else if n > 0 { let s = 0.062 + n * 0.004; glow(x + 0.02, y + 0.02, 0.06, 0.06, 0.03, fade("g" + n, 0.35)); if n == 1 { sign("drop", x + 0.05 - s / 2, y + 0.05 - s / 2, s, s, "g1"); } else if n == 2 { rect(x + 0.05 - s / 2, y + 0.05 - s * 0.33, s, s * 0.66, 0.012, "g2"); } else { sign(if n == 3 { "diamond" } else { "gem" }, x + 0.05 - s / 2, y + 0.05 - s / 2, s, s, "g" + n); } let shine = wave(1.1, r * 1.7 + c * 2.9); if n > 1 && shine > 0.8 { let g = (shine - 0.8) * 0.17; sign("star", x + 0.068 - g / 2, y + 0.034 - g / 2, g, g, "light"); } }
        }
    }
    if high < first + 18 { plain_rect(-0.05, top + high * u, 1.1, 0.9, "edge"); }
    let p = this.seen(this.x, this.y);
    this.machine(p[0], p[1]);
    this.over();
}

fn draw_top(top) {
    glow(0.72, top - 0.62, 0.16, 0.16, 0.1, "sun");
    oval(0.74, top - 0.6, 0.12, 0.12, "sun");
    for i in 0..3 { let x = ((i * 0.43 + this.time * 0.006) % 1.4) - 0.25; let y = top - 0.62 + (i * 0.11) % 0.2; sign("cloud", x, y, 0.24, 0.12, fade("cloud", 0.85)); }
    for i in 0..5 { plain_oval(i * 0.27 - 0.2, top - 0.17 - (i % 2) * 0.05, 0.46, 0.5, if i % 2 == 0 { "hill" } else { mix("hill", "grass", 0.4) }); }
    // The barn where gems are sold
    rect(0.05, top - 0.2, 0.25, 0.2, 0.012, "barn");
    triangle(0.02, top - 0.3, 0.31, 0.12, "roof");
    rect(0.125, top - 0.13, 0.1, 0.13, 0.01, "roof");
    sign("gem", 0.148, top - 0.115, 0.055, 0.05, "g4");
    rect(0.87, top - 0.12, 0.012, 0.12, 0.004, "roof"); rect(0.8, top - 0.19, 0.16, 0.085, 0.015, "panel"); text("Site " + this.site, 0.88, top - 0.146, 0.04, "ink");
}

fn draw_chest(x, y, s) { rect(x - s / 2, y - s * 0.12, s, s * 0.52, s * 0.08, "chest"); rect(x - s / 2, y - s * 0.42, s, s * 0.36, s * 0.16, "chest"); rect(x - s / 2, y - s * 0.13, s, s * 0.1, 0.003, "gold"); rect(x - s * 0.09, y - s * 0.17, s * 0.18, s * 0.22, 0.006, "gold"); }

fn machine(x, y) {
    let shiver = if this.digging { sin(this.time * 70.0) * 0.0025 } else { 0.0 };
    x += shiver;
    let side = if this.way[0] < 0 { -1.0 } else { 1.0 };
    // The drill, out in front of it
    let fx = this.way[0] * 1.0;
    let fy = this.way[1] * 1.0;
    let turn = if fy > 0.0 { 180 } else if fy < 0.0 { 0 } else { 90 * side.to_int() };
    let cx = x + fx * 0.052;
    let cy = y + fy * 0.05 + (if fy == 0.0 { 0.004 } else { 0.0 });
    for k in 0..4 {
        let w = 0.056 - k * 0.013;
        let slide = if this.digging { (this.time * 9.0) % 1.0 * 0.004 } else { 0.0 };
        let ox = cx + fx * (k * 0.011 + slide);
        let oy = cy + fy * (k * 0.011 + slide);
        rect(ox - (if fx == 0.0 { w / 2 } else { 0.008 }), oy - (if fx == 0.0 { 0.008 } else { w / 2 }), if fx == 0.0 { w } else { 0.016 }, if fx == 0.0 { 0.016 } else { w }, 0.005, if k % 2 == 0 { "drill" } else { "drill2" });
    }
    // Treads, body, and the goo under its glass
    rect(x - 0.045, y + 0.022, 0.09, 0.03, 0.015, "tread");
    for k in 0..3 { oval(x - 0.036 + k * 0.027, y + 0.028, 0.018, 0.018, "wheel"); }
    rect(x - 0.043, y - 0.012, 0.086, 0.04, 0.012, "body");
    rect(x - 0.043, y + 0.012, 0.086, 0.01, 0.003, "body2");
    goo(#{ name: "hero", x: x - 0.031, y: y - 0.056, size: 0.06, color: "hero", mood: if this.left < 6.0 { "worried" } else { "happy" } });
    oval(x - 0.038, y - 0.06, 0.076, 0.07, "glass");
    if this.chest { this.draw_chest(x, y - 0.078, 0.045); }
}

fn icon(id, x, y, s) {
    switch id {
        "drill" => { for k in 0..4 { let w = s * (0.8 - k * 0.2); rect(x - w / 2, y - s * 0.36 + k * s * 0.19, w, s * 0.17, s * 0.05, if k % 2 == 0 { "drill" } else { "drill2" }); } }
        "hold" => { rect(x - s * 0.42, y - s * 0.12, s * 0.84, s * 0.48, s * 0.08, "chest"); sign("gem", x - s * 0.3, y - s * 0.42, s * 0.34, s * 0.32, "g4"); sign("diamond", x - s * 0.02, y - s * 0.42, s * 0.32, s * 0.32, "g3"); }
        "engine" => sign("bolt", x - s * 0.32, y - s * 0.42, s * 0.64, s * 0.84, "gold"),
        _ => { rect(x - s * 0.26, y - s * 0.32, s * 0.52, s * 0.72, s * 0.1, "good"); rect(x - s * 0.12, y - s * 0.43, s * 0.24, s * 0.13, s * 0.03, "drill2"); }
    }
}

fn over() {
    rect(0.03, 0.03, 0.27, 0.08, 0.04, "shade");
    oval(0.045, 0.044, 0.052, 0.052, "gold");
    text("" + this.coins, 0.185, 0.071, 0.048, "light");
    // The battery, and the hold
    let part = limit(this.left / this.charge(), 0.0, 1.0);
    rect(0.33, 0.03, 0.34, 0.08, 0.04, "shade");
    this.icon("battery", 0.365, 0.07, 0.05);
    rect(0.4, 0.052, 0.245, 0.036, 0.018, "tread");
    if part > 0.06 { rect(0.404, 0.056, 0.237 * part, 0.028, 0.014, if part < 0.3 && (part > 0.15 || (this.time * 6.0).to_int() % 2 == 0) { "warn" } else { "good" }); }
    rect(0.7, 0.03, 0.27, 0.08, 0.04, if this.cargo.len() >= this.room() { "warn" } else { "shade" });
    this.icon("hold", 0.742, 0.071, 0.055);
    text(this.cargo.len() + "/" + this.room(), 0.865, 0.071, 0.046, "light");
    if this.phase == "dig" {
        if this.y > 0.5 { rect(0.39, 0.125, 0.22, 0.055, 0.027, "shade"); text((this.y.round().to_int() + 1) + " m of " + this.ground.len(), 0.5, 0.154, 0.034, "light"); }
        if this.at_top() {
            for i in 0..4 {
                let id = upgrades()[i];
                let x = 0.03 + i * 0.238;
                let cost = this.price(id);
                rect(x, 1.23, 0.226, 0.29, 0.035, "panel");
                this.icon(id, x + 0.113, 1.292, 0.082);
                text(named(id), x + 0.113, 1.367, 0.042, "ink");
                for k in 0..6 { plain_oval(x + 0.028 + k * 0.029, 1.394, 0.021, 0.021, if k < this[id] { "button" } else { "off" }); }
                rect(x + 0.02, 1.432, 0.186, 0.068, 0.028, if cost > 0 && this.coins >= cost { "good" } else { "off" });
                if cost == 0 { text("Full", x + 0.113, 1.467, 0.04, "light"); } else { oval(x + 0.032, 1.449, 0.034, 0.034, "gold"); text("" + cost, x + 0.125, 1.467, 0.04, "light"); }
            }
        }
        if this.stick != () {
            ring(this.stick[0] - 0.12, this.stick[1] - 0.12, 0.24, 0.24, 0.012, "stick");
            plain_oval(this.stick[0] + this.pull[0] * 0.09 - 0.05, this.stick[1] + this.pull[1] * 0.09 - 0.05, 0.1, 0.1, "stick");
        } else if this.trips == 0 && this.y < 0.0 && this.site == 1 { rect(0.16, 0.98, 0.68, 0.09, 0.045, "shade"); text("Slide down to dig", 0.5, 1.026, 0.052, "light"); }
    } else if this.wait <= 0.0 {
        rect(0.09, 0.45, 0.82, 0.62, 0.06, "shade");
        rect(0.11, 0.47, 0.78, 0.58, 0.05, "panel");
        text("You found the treasure!", 0.5, 0.55, 0.062, "button");
        this.draw_chest(0.36, 0.72, 0.17);
        goo(#{ name: "cheer", x: 0.52, y: 0.62, size: 0.18, color: "hero", mood: "joy" });
        text("+" + (100 + this.site * 100) + " coins", 0.5, 0.85, 0.052, "ink");
        rect(0.2, 0.9, 0.6, 0.12, 0.05, "button");
        text("Site " + (this.site + 1), 0.5, 0.962, 0.056, "light");
    }
}
