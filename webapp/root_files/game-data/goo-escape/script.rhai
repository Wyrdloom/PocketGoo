// Goo Escape. A level is rows of letters: # dirt, R rock, . open, w goo, L lava, H the home. `ground` has the same squares as
// 0 for open, 1 for dirt, and 2 for rock, and digging makes a 1 into a 0. Places are in squares, with y down. `digs` is a way
// to win a level, for the tests.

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

// A made level: a winding way down with a star at each bend, then rock, lava, and hollows wherever that leaves room for them.
fn make(plan) {
    let two = plan.pools == "two";
    let wide = if two { 5 } else { 7 };
    let left = if two { 2 + random(2) } else { 2 + random(10) };
    let way = [[left + wide / 2.0, 6.5]];
    let downs = [10 + random(2), 14 + random(2), 18 + random(2)];
    let side = if two { 1 } else { [-1, 1][random(2)] };
    for i in 0..3 {
        let last = way[i];
        let most = (downs[i] - last[1]) * plan.bend;
        let x = last[0] + side * most * (0.45 + random() * 0.55);
        if x < 3.5 || x > 16.5 { side = -side; x = last[0] + side * most * 0.6; }
        way.push([limit(x, 3.5, 16.5), downs[i] * 1.0]);
        if random() < 0.7 { side = -side; }
    }
    let home = limit((way[3][0] + (random() - 0.5) * 5.0).floor().to_int() - 1, 1, 15);
    way.push([home + 2.0, 22.0]);
    let digs = [way];
    let gems = [way[1], way[2], way[3]];
    if two {
        let right = 13 + random(2);
        gems[1] = [limit(right + random() * 3.0, 11.0, 16.0), 10.0 + random(2)];
        digs.push([[right + 2.5, 6.5], gems[1], way[3]]);
        if gems[1][0] - gems[0][0] < 3.0 || abs(gems[1][0] - way[3][0]) > 7.5 { return (); }
    }
    // A straight way down has to miss a star
    let missed = 0;
    for g in gems { let x = way[0][0] + (way[4][0] - way[0][0]) * (g[1] - 6.5) / 15.5; if abs(x - g[0]) > 3.2 { missed += 1; } }
    if missed == 0 { return (); }
    let rows = table(26, 20, "#");
    for y in 0..26 { rows[y][0] = "R"; rows[y][19] = "R"; }
    for x in 0..20 { rows[25][x] = "R"; }
    let pools = if two { [left, (digs[1][0][0] - 2.5).to_int()] } else { [left] };
    for p in pools { for y in 2..7 { for x in p..p + wide { rows[y][x] = "w"; } } }
    for y in 22..25 { for x in home..home + 4 { rows[y][x] = "H"; } }
    // A shelf of rock right across, open only around the ways
    if plan.shelf {
        let y = [12, 16, 20][random(3)];
        for x in 1..19 { if rows[y][x] == "#" && room(digs, x + 0.5, y + 0.5) > 1.9 { rows[y][x] = "R"; } }
    }
    for i in 0..plan.rocks { rows = block(rows, digs, "R", 2 + random(4), 1 + random(3), 1.9); }
    for i in 0..plan.lava { rows = block(rows, digs, "L", 2 + random(3), 2, 3.0); }
    if plan.hollow { for i in 0..2 { rows = block(rows, digs, ".", 2 + random(3), 2, 2.4); } }
    let text = [];
    for row in rows { let all = ""; for c in row { all += c; } text.push(all); }
    #{ rows: text, gems: gems, digs: digs }
}

// How far a place is from the nearest way
fn room(digs, x, y) {
    let least = 99.0;
    for way in digs {
        for i in 1..way.len() {
            let a = way[i - 1];
            let b = way[i];
            let dx = b[0] - a[0];
            let dy = b[1] - a[1];
            let part = limit(((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy), 0.0, 1.0);
            least = min(least, distance(x, y, a[0] + dx * part, a[1] + dy * part));
        }
    }
    least
}

// The rows with a block of something in the dirt, away from the ways, if there's a place for it
fn block(rows, digs, kind, w, h, away) {
    for tries in 0..12 {
        let x = 1 + random(19 - w);
        let y = 8 + random(14 - h);
        let fits = true;
        for r in y..y + h { for c in x..x + w { if rows[r][c] != "#" || room(digs, c + 0.5, r + 0.5) < away { fits = false; break; } } if !fits { break; } }
        if fits { for r in y..y + h { for c in x..x + w { rows[r][c] = kind; } } return rows; }
    }
    rows
}

fn build() {
    let plan = make_level(this.level + 1);
    this.phase = "play"; this.time = 0.0; this.left = 0.0; this.quiet = 0.0; this.wait = 0.0; this.saved = 0; this.found = [false, false, false]; this.dug = 0;
    this.ground = []; this.lava = []; this.home = []; this.drops = []; this.gems = plan.gems; this.last = (); this.shovel = [10.0, 8.0]; this.keys = false; this.digs = plan.digs;
    for y in 0..plan.rows.len() {
        let row = [];
        for x in 0..20 {
            let c = plan.rows[y].sub_string(x, 1);
            row.push(switch c { "#" => 1, "R" => 2, _ => 0 });
            switch c {
                "w" => this.drops.push(#{ ball: true, size: 0.7, x: x + 0.5 + ((x * 3 + y * 5) % 5 - 2) * 0.01, y: y + 0.52, angle: 0.0, vx: 0.0, vy: 0.0, grip: 0.0, bounce: 0.05 }),
                "L" => this.lava.push([x, y]),
                "H" => this.home.push([x, y]),
                _ => ()
            }
        }
        this.ground.push(row);
    }
    this.all = this.drops.len();
    // (Whoever chose the level with Space still holds it, and isn't digging yet)
    this.pressed = held(" ");
}

fn need() { this.all * 3 / 5 }

/* ---- Digging ---- */

fn one() { 0.05 }
fn top() { 0.2 }

fn on_press(x, y) {
    if this.phase != "play" || this.on_map() { return false; }
    this.keys = false;
    this.last = [x / one(), (y - top()) / one()];
    this.dig(this.last[0], this.last[1]);
    true
}

fn on_move(x, y) {
    if this.last == () || this.phase != "play" { return true; }
    let to = [x / one(), (y - top()) / one()];
    let far = distance(this.last[0], this.last[1], to[0], to[1]);
    let parts = (far / 0.4).ceiling().to_int();
    for i in 1..parts + 1 { let part = i * 1.0 / parts; this.dig(this.last[0] + (to[0] - this.last[0]) * part, this.last[1] + (to[1] - this.last[1]) * part); }
    this.last = to;
    true
}

fn on_release(x, y) { this.last = (); true }

fn dig(x, y) {
    this.shovel = [x, y];
    let dug = 0;
    for r in (y - 1.0).floor().to_int()..(y + 2.0).floor().to_int() {
        for c in (x - 1.0).floor().to_int()..(x + 2.0).floor().to_int() {
            if r < 0 || c < 0 || r >= this.ground.len() || c > 19 || this.ground[r][c] != 1 { continue; }
            if distance(c + 0.5, r + 0.5, x, y) > 1.15 { continue; }
            this.ground[r][c] = 0;
            dug += 1;
        }
    }
    if dug == 0 { return; }
    this.dug += dug;
    this.quiet = 0.0;
    sound("dig");
    burst(x * one(), top() + y * one(), "dirt3", 4);
}

// (Space and Enter would press the only button there is while it plays out, and start a level over that's about to be won)
fn on_key(key) {
    if this.on_map() { return this.trek_key(key); }
    if key == "m" { for s in this.spots() { if s.id == "map" { return this.on_spot("map"); } } return false; }
    if key == "r" { this.build(); return true; } if key == "h" && this.phase == "play" { return this.on_spot("hint"); }
    this.phase == "play" && (key == " " || key == "Enter")
}

fn buttons() { if this.phase == "won" { [["next", "Next", "Next level"], ["again", "Again", "Play this level again"], ["map", "Map"]] } else { [["again", "Try again"], ["show", "Show me", "Try again, with a hint"]] } }
fn hint_button() { #{ id: "hint", x: 0.32, y: 0.035, w: 0.17, h: 0.08, label: if this.show == true { "Hide where to dig" } else { "Show where to dig" } } }
fn again_button(label) { #{ id: "again", x: 0.505, y: 0.035, w: 0.19, h: 0.08, label: label } }
// (Where Again is once something was dug)
fn map_button() { #{ id: "map", x: 0.505, y: 0.035, w: 0.19, h: 0.08, label: "Map of the levels" } }
fn spots() {
    this.catch_up();
    if this.on_map() { return this.trek_spots(); }
    if this.phase == "play" { return if this.dug > 0 { [this.hint_button(), again_button("Start this level again")] } else { [this.hint_button(), map_button()] }; }
    if this.wait > 0.0 { [] } else { card_spots(this.buttons()) }
}

fn on_spot(id) {
    this.catch_up();
    if this.on_map() { return this.trek_spot(id); }
    if id == "hint" { this.show = this.show != true; if this.digs == () { this.digs = make_level(this.level + 1).digs; } sound("idea"); return "keep"; }
    sound("tap");
    // (What a hint shows stays there while this level is tried again)
    this.trek.level = this.level + 1;
    if id == "map" { this.last = (); this.open_trek(); return "keep"; }
    this.trek_play(this.level + if id == "next" { 2 } else { 1 });
    if id == "show" { this.show = true; }
    "fresh"
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    this.catch_up();
    if this.on_map() { return false; }
    this.wait = max(this.wait - seconds, 0.0);
    if demo() && this.demo_level(seconds) { this.time += seconds; return true; }
    if this.phase != "play" { return this.wait > 0.0; }
    this.time += seconds;
    if demo() { this.demo_digs(seconds); }
    let dx = 0.0;
    let dy = 0.0;
    if held("ArrowLeft") || held("a") { dx -= 1.0; }
    if held("ArrowRight") || held("d") { dx += 1.0; }
    if held("ArrowUp") || held("w") { dy -= 1.0; }
    if held("ArrowDown") || held("s") { dy += 1.0; }
    let dig = held(" ");
    if !dig { this.pressed = false; } else if this.pressed == true { dig = false; }
    if dx != 0.0 || dy != 0.0 || dig {
        this.keys = true;
        this.shovel[0] = limit(this.shovel[0] + dx * 7.0 * min(seconds, 0.05), 1.5, 18.5);
        this.shovel[1] = limit(this.shovel[1] + dy * 7.0 * min(seconds, 0.05), 0.5, 24.0);
        if dig { this.dig(this.shovel[0], this.shovel[1]); }
    }
    // Always in the same small steps, so a level goes the same way on every device
    this.left = min(this.left + seconds, 0.1);
    while this.left >= 0.02 && this.phase == "play" { this.left -= 0.02; this.step(); }
    true
}

// Goo creeps along a flat step to where it goes on down, so a tunnel dug at a gentle slope still flows.
fn creep() {
    let high = this.ground.len();
    for i in 0..this.drops.len() {
        let d = this.drops[i];
        // (Goo that's held up squeezes smaller, so it never blocks a tunnel for good)
        this.drops[i].size = if abs(d.vx) + abs(d.vy) < 1.0 { max(d.size - 0.008, 0.42) } else { min(d.size + 0.008, 0.7) };
        if abs(d.vy) > 2.5 { continue; }
        let c = (d.x * 1.0).floor().to_int();
        let r = (d.y * 1.0).floor().to_int();
        if r < 0 || r + 1 >= high || c < 1 || c > 18 { continue; }
        // (Drops wedged in a narrow place wriggle free)
        if this.ground[r + 1][c] == 0 { if abs(d.vy) < 0.8 { this.drops[i].vx = d.vx + sin(this.time * 11.0 + i * 2.0) * 0.9; } continue; }
        let left = 9;
        let right = 9;
        for k in 1..7 { if c - k < 0 || this.ground[r][c - k] != 0 { break; } if this.ground[r + 1][c - k] == 0 { left = k; break; } }
        for k in 1..7 { if c + k > 19 || this.ground[r][c + k] != 0 { break; } if this.ground[r + 1][c + k] == 0 { right = k; break; } }
        if left == right { continue; }
        this.drops[i].vx = limit(d.vx + (if left < right { -0.5 } else { 0.5 }), -5.0, 5.0);
    }
}

fn step() {
    this.creep();
    this.drops = physics(this.drops, 16.0, 0.02, this.ground, 1);
    let i = 0;
    let fastest = 0.0;
    let home = [this.home[0], this.home[this.home.len() - 1]];
    while i < this.drops.len() {
        let d = this.drops[i];
        fastest = max(fastest, abs(d.vx) + abs(d.vy));
        for g in 0..3 { if !this.found[g] && distance(d.x, d.y, this.gems[g][0], this.gems[g][1]) < 1.15 { this.found[g] = true; sound("star"); burst(this.gems[g][0] * one(), top() + this.gems[g][1] * one(), "star", 18); rise("Star!", this.gems[g][0] * one(), top() + this.gems[g][1] * one() - 0.04, 0.05, "light"); } }
        if d.x > home[0][0] && d.x < home[1][0] + 1 && d.y > home[0][1] + 0.4 {
            this.drops.remove(i); this.saved += 1; this.quiet = 0.0; sound("drop"); continue;
        }
        let burned = false;
        for l in this.lava { if abs(d.x - l[0] - 0.5) < 0.9 && abs(d.y - l[1] - 0.5) < 0.9 { burned = true; break; } }
        if burned { this.drops.remove(i); this.quiet = 0.0; sound("steam"); burst(d.x * one(), top() + d.y * one(), "steam", 5); continue; }
        i += 1;
    }
    this.quiet = if fastest < 0.8 { this.quiet + 0.02 } else { max(this.quiet - 0.01, 0.0) };
    let need = this.need();
    if this.saved >= need && (this.drops.len() == 0 || this.quiet > 1.2 || this.saved * 10 >= this.all * 9) {
        this.phase = "won"; this.wait = 0.7; this.last = ();
        while this.stars.len() <= this.level { this.stars.push(0); }
        this.stars[this.level] = max(this.stars[this.level], this.earned());
        this.trek.level = this.level + 1; this.trek_won(this.earned());
        sound("win");
        fireworks(["hero", "star", "home", "flag"], 0.5);
    } else if this.saved + this.drops.len() < need {
        this.phase = "lost"; this.wait = 0.7; this.last = ();
        sound("lose");
    }
}

/* ---- A demo ---- */

// Levels far on, that nobody is about to play: true while there's nothing to do but look at a card or a new level
fn demo_level(seconds) {
    if this.auto == () { this.auto = #{ t: 0.0, on: "" }; this.level = 40 + random(400); this.build(); }
    if this.auto.on != this.phase + this.level { this.auto.on = this.phase + this.level; this.auto.t = 0.0; this.auto.at = 0; this.auto.way = (); }
    this.auto.t += seconds;
    if this.phase == "won" || this.phase == "lost" { if this.auto.t > 3.5 { this.level += 1; this.build(); sound("tap"); } return true; }
    false
}
// Digs each tunnel from the home up, so the pool is opened last
fn demo_digs(seconds) {
    if this.auto.way == () { this.auto.way = []; for d in make_level(this.level + 1).digs { d.reverse(); this.auto.way.push(d); } this.shovel = this.auto.way[0][0]; this.auto.at = 0; }
    this.keys = this.auto.way.len() > 0;
    if this.auto.t < 1.6 || !this.keys { return; }
    let way = this.auto.way[0]; let left = 5.5 * min(seconds, 0.05); let to = way[this.auto.at]; let far = distance(this.shovel[0], this.shovel[1], to[0], to[1]);
    let on = if far <= left { to } else { [this.shovel[0] + (to[0] - this.shovel[0]) / far * left, this.shovel[1] + (to[1] - this.shovel[1]) / far * left] };
    // (On its way to where a tunnel begins, it doesn't dig)
    if this.auto.at > 0 { this.dig(on[0], on[1]); } else { this.shovel = on; }
    if far <= left { this.auto.at += 1; if this.auto.at >= way.len() { this.auto.way.remove(0); this.auto.at = 0; } }
}

fn earned() { let n = 0; for f in this.found { if f { n += 1; } } n }
fn finished() { false }
fn status() { this.catch_up(); if this.on_map() { return "The map. " + counted(this.trek_total(), "star") + " so far"; } "Level " + (this.level + 1) + ". " + min(this.saved, this.need()) + " of " + this.need() + " drops home, " + this.earned() + " of 3 stars" }

/* ---- Drawing ---- */

// Draws stretches `more` squares larger all round than they are, with round ends
fn lay(list, more, down, color) { let u = one(); draw_stretches(list, 0.0, top() + down * u, u, more, 0.5 + more, color); }

fn draw() {
    let u = one();
    let t = top();
    let high = this.ground.len();
    // The ground, with grass on top and small stones in it
    lay([[-32, 0, 84, 62]], 0.0, -0.2, "dirt");
    // Layers, darker the deeper they lie, each with a wavy top
    for k in 0..4 { let y = t + 0.22 + k * 0.3; let c = fade("rim", 0.12); plain_rect(-1.6, y + 0.03, 4.2, 2.0, c); for i in -5..9 { plain_oval(i * 0.24 + k * 0.05, y + 0.003, 0.27, 0.054, c); } }
    for i in 1..70 {
        let x = (i * 37 % 100) / 100.0;
        let y = t + 0.05 + (i * 61 % 127) / 100.0;
        let s = 0.02 + (i % 5) * 0.012;
        if i % 4 == 0 { oval(x, y, s * 1.1, s * 0.8, "dirt3"); } else { plain_oval(x, y, s * 1.5, s, if i % 3 == 0 { "dirt3" } else { "dirt2" }); }
    }
    for i in 0..30 { let x = if i % 2 == 0 { -0.1 - luck(i) * 1.45 } else { 1.05 + luck(i) * 1.45 }; let y = t + 0.08 + luck(i + 70) * 1.3; let s = 0.03 + luck(i + 9) * 0.05; if i % 3 == 0 { oval(x, y, s * 1.1, s * 0.8, "dirt3"); } else { plain_oval(x, y, s * 1.5, s, if i % 3 == 1 { "dirt3" } else { "dirt2" }); } }
    if this.on_map() { this.draw_trek(); return; }
    // Tunnels, with round ends: their edges, then inside, a little lower so the roof is in shadow
    let caves = stretches(this.ground, 0, 0);
    lay(caves, 0.31, 0.0, "rim");
    lay(caves, 0.17, 0.08, mix("cave", "rim", 0.12));
    lay(caves, 0.08, 0.2, mix("cave", "rim", 0.4));
    for l in this.lava {
        let hot = 0.35 + 0.3 * sin(this.time * 3.0 + l[0] * 1.3 + l[1]);
        plain_oval((l[0] - 0.2) * u, t + (l[1] - 0.12) * u, u * 1.4, u * 1.4, mix("lava", "lava2", hot));
    }
    if this.lava.len() > 0 { for l in this.lava { if (l[0] + l[1] * 2) % 3 == 0 { let b = (this.time * 0.7 + l[0] * 0.37) % 1.0; plain_oval((l[0] + 0.5) * u - 0.012 * b, t + (l[1] + 0.6 - b * 0.7) * u - 0.012 * b, 0.024 * b, 0.024 * b, "lava2"); } } }
    this.draw_home(u, t);
    // Rock: a dark edge, a body, a lit top, and boulders in it
    let rocks = stretches(this.ground, 2, 2);
    lay(rocks, 0.35, 0.0, "rockedge");
    lay(rocks, 0.23, 0.0, mix("rock", "light", 0.25));
    lay(rocks, 0.08, 0.17, "rock");
    for y in 0..high {
        let row = this.ground[y];
        for x in 0..20 {
            if row[x] != 2 { continue; }
            let n = (x * 7 + y * 3) % 5;
            if n < 2 { let s = u * (0.9 + n * 0.25); oval((x + 0.5) * u - s / 2, t + (y + 0.45) * u - s / 2, s, s * 0.8, if n == 0 { "rock2" } else { mix("rock", "rockedge", 0.12) }); }
        }
    }
    // Roots that reach down, then turf over it all, hanging down in tufts, with blades that sway
    for i in 0..9 { let x = 0.06 + i * 0.112; let long = 0.05 + luck(i + 5) * 0.07; line(x, t, x + 0.012, t + long * 0.6, 0.008, "rim"); line(x + 0.012, t + long * 0.6, x - 0.004, t + long, 0.005, "rim"); line(x + 0.008, t + long * 0.4, x + 0.03, t + long * 0.75, 0.004, "rim"); }
    for i in -16..27 { let s = 0.06 + ((i + 40) * 7 % 4) * 0.008; plain_oval(i * 0.1 - s * 0.9, t - 0.018, s * 1.8, s, "grass2"); }
    plain_rect(-1.6, t - 0.032, 4.2, 0.046, 0.012, "grass");
    plain_rect(-1.6, t - 0.03, 4.2, 0.008, 0.004, "#ffffff40");
    for i in 0..34 { let x = i * 0.031 - 0.01; let bend = sin(this.time * 1.5 + i * 0.7) * 0.008; line(x, t - 0.025, x + bend + (i % 3 - 1) * 0.006, t - 0.052 - (i % 4) * 0.006, 0.007, if i % 2 == 0 { "grass" } else { "grass2" }); }
    if this.show == true && this.phase == "play" {
        // Where a hint says to dig, in dashes that go along the tunnel
        for way in this.digs { for i in 1..way.len() {
            let a = way[i - 1]; let b = way[i]; let far = distance(a[0], a[1], b[0], b[1]);
            let n = max((far / 0.9).to_int(), 1);
            for k in 0..n { let p = (k + 0.2) / n; let q = (k + 0.75) / n; line((a[0] + (b[0] - a[0]) * p) * u, t + (a[1] + (b[1] - a[1]) * p) * u, (a[0] + (b[0] - a[0]) * q) * u, t + (a[1] + (b[1] - a[1]) * q) * u, 0.016, "hint"); }
        } }
    }
    for g in 0..3 {
        let s = 0.085 * (1.0 + 0.06 * sin(this.time * 4.0 + g * 2.0));
        if !this.found[g] { let x = this.gems[g][0] * u; let y = t + this.gems[g][1] * u; glow(x - 0.05, y - 0.05, 0.1, 0.1, 0.05, fade("star", 0.5)); picture("star", x - s / 2, y - s / 2, s, s, "star"); }
    }
    // Goo runs together: a dark edge around it all, its color, then a shine on some drops
    for pass in 0..3 {
        let size = [1.66, 1.45, 0.34][pass] * u;
        let color = ["goo1", "goo2", "shine"][pass];
        let n = 0;
        for d in this.drops {
            if pass < 2 { plain_oval(d.x * u - size / 2, t + d.y * u - size / 2, size, size, color); }
            else if n % 4 == 1 { plain_oval(d.x * u - u * 0.3, t + d.y * u - u * 0.42, size, size * 0.8, color); }
            n += 1;
        }
    }
    for i in 0..this.drops.len() { if i % 11 == 5 { let d = this.drops[i]; goo(#{ name: "d" + i, x: d.x * u - 0.052, y: t + d.y * u - 0.056, size: 0.104, color: "goo2", mood: if abs(d.vy) > 3.0 { "surprised" } else { "happy" }, foot: 0 }); } }
    if this.keys && this.phase == "play" { ring(this.shovel[0] * u - 0.045, t + this.shovel[1] * u - 0.045, 0.09, 0.09, 0.01, "shovel"); }
    this.over();
}

fn draw_home(u, t) {
    let a = this.home[0];
    let b = this.home[this.home.len() - 1];
    let x = a[0] * u;
    let y = t + a[1] * u;
    let w = (b[0] - a[0] + 1) * u;
    let h = (b[1] - a[1] + 1) * u;
    let full = min(this.saved * 1.0 / this.need(), 1.0);
    if this.saved > 0 { let deep = h * (0.2 + 0.8 * full); rect(x, y + h - deep, w, deep, 0.02, "goo2"); }
    line(x + w * 0.5, y + h, x + w * 0.5, y - 0.11, 0.013, "pole");
    let wave = sin(this.time * 4.0) * 0.006;
    rect(x + w * 0.5, y - 0.115 + wave, 0.105, 0.07, 0.012, if full >= 1.0 { "home" } else { "flag" });
    goo(#{ name: "home", x: x + w * 0.5 + 0.03, y: y - 0.105 + wave, size: 0.048, color: "light", mood: "happy", loose: 0 });
    rect(x + w / 2 - 0.075, y + h - 0.068, 0.15, 0.056, 0.028, "shade");
    text(min(this.saved, this.need()) + "/" + this.need(), x + w / 2, y + h - 0.039, 0.036, "light");
}

fn over() {
    badge("Level " + (this.level + 1), 0.03, 0.03, 0.27);
    star_badge(this.earned(), 0.71, 0.03, 0.26);
    if this.phase == "play" {
        draw_button(this.hint_button(), "Hint");
        if this.dug > 0 { draw_button(again_button(""), "Again"); } else { draw_button(map_button(), "Map"); }
        if this.show == true && this.dug == 0 { hint("Dig along the dashes, and open the pool last", 0.165); }
    }
    if this.phase == "play" && this.dug == 0 && this.level == 0 && this.show != true { hint("Slide to dig a tunnel", 0.665); }
    if this.phase != "play" && this.wait <= 0.0 {
        let won = this.phase == "won";
        draw_card(#{ title: if won { "Home at last!" } else { "Too much goo was lost" }, good: won, stars: if won { this.earned() }, goo: "hero" }, this.buttons());
    }
}
