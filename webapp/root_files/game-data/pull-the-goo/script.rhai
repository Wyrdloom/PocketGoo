// Pull the Goo. A room is rows of text, one letter for each square: # stone, w water, l lava, g gems, R a rock, E a spiky goo,
// G your goo. Its pins are [x1, y1, x2, y2] along the squares' edges, with the knob past the first end, and `order` is one
// way to win it, for the tests. Places are in squares, with y down, as physics() has them.
// `things` starts with the walls, then the pins still in, then what moves: #{ kind, x, y, size or w and h, ... }.

fn start(puzzle) {
    let game = #{ room: first_level() - 1, stars: [], pins: [], things: [], left: 0.0, calm: 0.0, time: 0.0, gems: 0, saved: 0, hero: #{ x: 0.0, y: 0.0 }, phase: "play", pulled: 0, ending: 0.0, quiet: 0.0, by: "", trek: new_trek() };
    game.build();
    game
}

// Its map, with ten rooms to a page. Past the last page they just count on
fn journey() { let pages = []; for i in 0..4 { pages.push("Rooms " + (i * 10 + 1) + " to " + (i * 10 + 10)); } #{ pages: pages, each: 10, called: "Room", daily: false, back: "Back" } }
fn begin(n) { this.room = n - 1; this.build(); }
// A game kept from before there was a map has every star it won on it
fn catch_up() {
    if this.trek != () { return; }
    this.trek = new_trek();
    this.trek.stars = this.stars; this.trek.reached = max(this.stars.len(), this.room) + 1;
}

// A made room. Things wait behind pins in two or three columns, over a room of one of these kinds:
// "choose": nothing else there, but some columns are best left shut. "basin": lava or a spiky goo waits in a basin until it's
// dealt with, and then the gems go through it. "crush": a rock for the spiky goo, which comes once the last pin is out.
// "pit": lava in the floor, to cool before the gems come down.
fn make(plan) {
    let rows = table(13, 11, "#");
    let pins = [];
    let slopes = [];
    let order = [];
    if plan.kind == "crush" {
        let decoy = plan.decoy;
        rows = fill(rows, 1, 6, 9, 6, ".");
        rows = fill(rows, 7, 1, 3, 5, "."); rows = fill(rows, 7, 1, 3, 2, "g");
        rows = fill(rows, 4, 1, 1, 5, "."); rows[1][4] = "R";
        rows[4][5] = "."; rows[5][5] = "."; rows[4][6] = "#"; rows[5][6] = "#";
        rows[11][1 + random(2)] = "G"; rows[11][7 + random(2)] = "E";
        if decoy { rows = fill(rows, 1, 1, 2, 5, "."); rows = fill(rows, 1, 1, 2, 2, "l"); pins.push([1, 3, 3, 3]); }
        let n = pins.len();
        pins.push([5, 3, 4, 3]); pins.push([10, 3, 7, 3]); pins.push([3.7, 6, 3.7, 12]);
        order = [n, n + 1, n + 2];
    } else {
        let deep = 2 + random(2);
        let basin = plan.kind.starts_with("basin");
        let pit = plan.kind == "pit";
        let columns = if !pit && random(2) == 0 { [[1, 3], [7, 3]] } else { [[1, 2], [4, 3], [8, 2]] };
        let spike = basin && random(2) == 0;
        // What each column holds: what makes it safe, then gems, then something to leave alone
        let holds = [];
        if pit {
            // (All that comes down has to cross the pit on its way to the goo, who's on the left)
            holds = shuffled(["w", "g"]);
            holds.insert(0, if plan.decoy { "l" } else { "." });
        } else {
            if spike { if columns.len() == 3 && random(2) == 0 { holds = ["l", "w"]; } else { holds = ["R"]; } } else if basin { holds = ["w"]; }
            holds.push("g");
            while holds.len() < columns.len() { holds.push(if plan.decoy || holds.len() == 1 { "l" } else { "g" }); }
            holds = shuffled(holds);
            // (As much water as lava at least, so none is left for the gems to fall on: the middle column is wider)
            if spike && holds.contains("w") && holds[1] == "l" { let i = holds.index_of("w"); holds[i] = "l"; holds[1] = "w"; }
        }
        let y = deep + 1;
        for i in 0..columns.len() {
            let c = columns[i];
            rows = fill(rows, c[0], 1, c[1], y, ".");
            if holds[i] == "R" { rows[1][c[0] + c[1] / 2] = "R"; } else { rows = fill(rows, c[0], 1, c[1], deep, holds[i]); }
            pins.push(if c[0] > 6 { [c[0] + c[1], y, c[0], y] } else { [c[0], y, c[0] + c[1], y] });
        }
        // (Lava for the spiky goo, water for the lava, and then the gems)
        if spike && holds.contains("w") { order.push(holds.index_of("l")); }
        for i in 0..holds.len() { if holds[i] == "w" || holds[i] == "R" { order.push(i); } }
        for i in 0..holds.len() { if holds[i] == "g" { order.push(i); } }
        if basin {
            rows = fill(rows, 1, y, 9, 2, "."); rows = fill(rows, 3, y + 2, 5, 2, "."); rows = fill(rows, 4, y + 4, 3, 1, "."); rows = fill(rows, 1, y + 5, 9, 7 - y, ".");
            if spike { rows[y + 3][5] = "E"; } else { rows = fill(rows, 4, y + 3, 3, 1, "l"); }
            slopes = [[1, y + 1, 3.1, y + 2.1], [10, y + 1, 7.9, y + 2.1], [3, y + 3.25, 4.1, y + 3.98], [8, y + 3.25, 6.9, y + 3.98]];
            order.push(pins.len());
            pins.push([3, y + 4, 8, y + 4]);
            rows[11][[1, 9][random(2)]] = "G";
        } else {
            for c in columns { rows = fill(rows, c[0], y, c[1], 2, "."); }
            rows = fill(rows, 1, y + 2, 9, 10 - y, ".");
            if pit { rows = fill(rows, 1, 11, 9, 1, "#"); rows = fill(rows, 4, 11, 2, 1, "l"); rows[10][1] = "G"; } else { rows[11][1 + random(9)] = "G"; }
        }
    }
    // Half of them the other way round
    if random(2) == 0 {
        for y in 0..13 { rows[y].reverse(); }
        for i in 0..pins.len() { pins[i][0] = 11 - pins[i][0]; pins[i][2] = 11 - pins[i][2]; }
        for i in 0..slopes.len() { slopes[i][0] = 11 - slopes[i][0]; slopes[i][2] = 11 - slopes[i][2]; }
    }
    #{ rows: as_text(rows), pins: pins, slopes: slopes, order: order }
}

fn build() {
    let plan = make_level(this.room + 1);
    this.pins = plan.pins;
    this.things = [];
    this.gems = 0; this.saved = 0; this.phase = "play"; this.pulled = 0; this.calm = 0.0; this.left = 0.0; this.ending = 0.0; this.quiet = 0.0; this.by = ""; this.order = plan.order; this.out = []; this.tip = ();
    let wide = plan.rows[0].len();
    let high = plan.rows.len();
    // The stone, in as few boxes as it takes
    for b in big_boxes(plan.rows, "#") { this.things.push(#{ kind: "wall", x: b[0] + b[2] / 2.0, y: b[1] + b[3] / 2.0, w: b[2] * 1.0, h: b[3] * 1.0, fixed: true, grip: 0.1 }); }
    for p in plan.slopes {
        let long = distance(p[0], p[1], p[2], p[3]);
        let angle = atan((p[3] - p[1]) * 1.0 / (p[2] - p[0])).to_degrees();
        this.things.push(#{ kind: "slope", x: (p[0] + p[2]) / 2.0, y: (p[1] + p[3]) / 2.0, w: long, h: 0.3, angle: angle, fixed: true, grip: 0.1 });
    }
    for i in 0..plan.pins.len() {
        let p = plan.pins[i];
        this.things.push(#{ kind: "pin", pin: i, x: (p[0] + p[2]) / 2.0, y: (p[1] + p[3]) / 2.0, w: max(abs(p[2] - p[0]) * 1.0, 0.24), h: max(abs(p[3] - p[1]) * 1.0, 0.24), fixed: true, grip: 0.1 });
    }
    for y in 0..high {
        for x in 0..wide {
            switch plan.rows[y].sub_string(x, 1) {
                "w" | "l" | "g" => {
                    let kind = switch plan.rows[y].sub_string(x, 1) { "w" => "water", "l" => "lava", _ => "gem" };
                    for i in 0..4 {
                        // (Each a little off, so they don't stack up like bricks)
                        this.things.push(#{ kind: kind, ball: true, angle: 0.0, vx: 0.0, vy: 0.0, size: 0.46, x: x + 0.26 + (i % 2) * 0.48 + ((x * 7 + y * 3 + i) % 5 - 2) * 0.006, y: y + 0.26 + (i / 2) * 0.48, grip: if kind == "gem" { 0.1 } else { 0.0 }, bounce: 0.05, weight: if kind == "gem" { 0.35 } else { 0.8 }, look: (x + y * 2 + i) % 3 + 1 });
                        if kind == "gem" { this.gems += 1; }
                    }
                }
                "R" => this.things.push(#{ kind: "rock", ball: true, angle: 0.0, vx: 0.0, vy: 0.0, size: 0.92, x: x + 0.5, y: y + 0.5, grip: 0.5, weight: 6.0 }),
                "E" => this.things.push(#{ kind: "spike", ball: true, angle: 0.0, vx: 0.0, vy: 0.0, size: 0.9, x: x + 0.5, y: y + 0.55, grip: 0.0, weight: 2.0 }),
                "G" => this.hero = #{ x: x + 0.5, y: y + 0.5 },
                _ => ()
            }
        }
    }
}

/* ---- Playing ---- */

fn buttons() { if this.phase == "won" { [["next", "Next", "Next room"], ["again", "Again", "Play this room again"], ["map", "Map"]] } else { [["again", "Try again"], ["show", "Show me", "Try again, with a hint"]] } }
fn hint_button() { #{ id: "hint", x: 0.335, y: 0.03, w: 0.27, h: 0.085, label: "Show which pin to pull" } }
fn spots() {
    this.catch_up();
    if this.on_map() { return this.trek_spots(); }
    if this.phase != "play" { return card_spots(this.buttons()); }
    let all = [hint_button()];
    if this.pulled > 0 { all.push(#{ id: "again", x: 0.33, y: 1.385, w: 0.34, h: 0.095, label: "Start this room again" }); } else { all.push(#{ id: "map", x: 0.33, y: 1.385, w: 0.34, h: 0.095, label: "Map of the rooms" }); }
    for t in this.things {
        if t.kind != "pin" { continue; }
        let p = this.pins[t.pin];
        let k = knob(p);
        let x = min(min(p[0], p[2]) * 1.0, k[0]);
        let y = min(min(p[1], p[3]) * 1.0, k[1]);
        let a = seen(x - 0.4, y - 0.4);
        let b = seen(max(max(p[0], p[2]) * 1.0, k[0]) + 0.4, max(max(p[1], p[3]) * 1.0, k[1]) + 0.4);
        all.push(#{ id: "pin" + t.pin, x: a[0], y: a[1], w: b[0] - a[0], h: b[1] - a[1], label: "Pin " + (t.pin + 1) });
    }
    all
}

// The knob is past the pin's first end, in the stone.
fn knob(p) { if p[1] == p[3] { [p[0] + (if p[0] > p[2] { 0.55 } else { -0.55 }), p[1]] } else { [p[0], p[1] + (if p[1] > p[3] { 0.55 } else { -0.55 })] } }

fn on_spot(id) {
    this.catch_up();
    if this.on_map() { return this.trek_spot(id); }
    if id == "map" { sound("tap"); this.trek.level = this.room + 1; this.tip = (); this.open_trek(); return "keep"; }
    if id == "again" { sound("tap"); return this.trek_play(this.room + 1); }
    if id == "next" { sound("tap"); return this.trek_play(this.room + 2); }
    if id == "show" { this.build(); return this.hint_pressed(); }
    if id == "hint" { return this.hint_pressed(); }
    // (Won already, a moment before the card: one more pin could only spoil it)
    if this.is_sure() { return "keep"; }
    let pin = parse_int(id.sub_string(3));
    for i in 0..this.things.len() {
        if this.things[i].kind == "pin" && this.things[i].pin == pin {
            this.things.remove(i);
            this.pulled += 1;
            if this.out != () { this.out.push(pin); }
            this.tip = ();
            this.calm = 0.0;
            this.quiet = 0.0;
            sound("pull");
            let k = seen_at(knob(this.pins[pin]));
            burst(k[0], k[1], "pin", 12);
            return true;
        }
    }
    false
}

// The first press rings the next pin of an order that works, and the next one pulls it. Once another was pulled before its
// turn, the room starts over
fn hint_pressed() {
    if this.is_sure() { return "keep"; }
    let tip = this.tip;
    if tip != () {
        if tip.pin == () { this.build(); return this.hint_pressed(); }
        if this.calm > 0.7 || this.quiet > 4.0 { return this.on_spot("pin" + tip.pin); }
        this.tip.says = "Let everything settle first";
        return "keep";
    }
    let out = this.out; let order = this.order ?? []; let good = out != () && out.len() <= order.len();
    if good { for i in 0..out.len() { if out[i] != order[i] { good = false; } } }
    // (All of them are out, and what they let go is on its way)
    if good && out.len() == order.len() { if this.quiet < 6.0 { return "keep"; } good = false; }
    sound("idea");
    this.tip = if good { #{ pin: order[out.len()], says: if out.len() == 0 { "This one first. Hint again pulls it" } else { "Now this one. Hint again pulls it" } } } else { #{ says: "Another pin should go first. Hint again starts over" } };
    "keep"
}

fn on_frame(seconds) {
    this.catch_up();
    if this.on_map() { return false; }
    this.time += seconds;
    if demo() { if this.demo_level(seconds) { return true; } this.demo_pull(seconds); }
    if this.phase == "won" || this.phase == "lost" { return true; }
    // Always in the same small steps, so a room goes the same way on every device
    this.left = min(this.left + seconds, 0.1);
    while this.left >= 0.02 {
        this.left -= 0.02;
        this.step();
        if this.phase == "won" || this.phase == "lost" { break; }
    }
    true
}

fn splash(t, color, many) { let at = seen(t.x, t.y); burst(at[0], at[1], color, many); }

fn step() {
    let hero = this.hero;
    for i in 0..this.things.len() {
        let t = this.things[i];
        if t.kind != "gem" && t.kind != "spike" && t.kind != "water" { continue; }
        // Down on the hero's floor, gems and water run to them, and spiky goos walk
        if t.y > hero.y - 0.9 && t.y < hero.y + 0.6 {
            let way = if hero.x > t.x { 1.0 } else { -1.0 };
            let fast = if t.kind == "spike" { 2.2 } else { 3.2 };
            this.things[i].vx = limit(t.vx + way * 0.5, -fast, fast);
        }
    }
    this.things = physics(this.things, 14.0, 0.02);
    let gone = [];
    let fastest = 0.0;
    for i in 0..this.things.len() {
        let t = this.things[i];
        if t.fixed == true { continue; }
        fastest = max(fastest, abs(t.vx) + abs(t.vy));
        let near = distance(t.x, t.y, hero.x, hero.y) < t.size / 2 + 0.47;
        switch t.kind {
            "gem" => if near { gone.push(i); this.saved += 1; sound("gem"); this.splash(t, "gem" + t.look, 4); },
            // (A goo drinks what reaches them, so water never keeps the gems away)
            "water" => if near { gone.push(i); },
            "lava" => {
                if near { this.end_badly("lava"); return; }
                for j in t.touches {
                    if gone.contains(j) || gone.contains(i) { continue; }
                    let other = this.things[j];
                    switch other.kind {
                        "water" => { gone.push(i); gone.push(j); sound("steam"); this.splash(t, "steam", 5); }
                        "gem" => { gone.push(j); this.splash(other, "lavaglow", 5); }
                        "spike" => { gone.push(j); gone.push(i); sound("pop"); this.splash(other, "spike", 24); }
                        _ => ()
                    }
                }
            }
            "spike" => if near { this.end_badly("spike"); return; },
            "rock" => {
                if near && abs(t.vy) > 2.0 { this.end_badly("rock"); return; }
                // (A bump may be over before the moment is, so what's close counts too)
                for j in 0..this.things.len() { if this.things[j].kind == "spike" && distance(t.x, t.y, this.things[j].x, this.things[j].y) < 1.0 && !gone.contains(j) { gone.push(j); gone.push(i); sound("pop"); shake(0.3); this.splash(this.things[j], "spike", 24); this.splash(t, "rock", 14); break; } }
            }
            _ => ()
        }
    }
    gone.sort();
    gone.reverse();
    let before = -1;
    for i in gone { if i != before { this.things.remove(i); before = i; } }
    if gone.len() > 0 { this.calm = 0.0; }

    let gems = 0;
    let pins = 0;
    for t in this.things { if t.kind == "gem" { gems += 1; } else if t.kind == "pin" { pins += 1; } }
    this.calm = if fastest < 0.5 { this.calm + 0.02 } else { max(this.calm - 0.01, 0.0) };
    // (Gems stuck behind something never lie still, since they keep trying)
    this.quiet = if gone.len() > 0 { 0.0 } else { this.quiet + 0.02 };
    if gems == 0 || (pins == 0 && (this.calm > 1.0 || this.quiet > 5.0)) || (this.saved * 4 >= this.gems * 3 && this.quiet > 2.5) { this.ending += 0.02; } else { this.ending = 0.0; }
    if this.ending > 0.6 { if this.saved * 4 >= this.gems { this.end_well(); } else { this.end_badly("gems"); } }
}

/* ---- A demo ---- */

// Levels far on, that nobody is about to play: true while there's nothing to do but look at a card or a new level
fn demo_level(seconds) {
    if this.auto == () { this.auto = #{ t: 0.0, on: "" }; this.room = 40 + random(400); this.build(); }
    if this.auto.on != this.phase + this.room { this.auto.on = this.phase + this.room; this.auto.t = 0.0; this.auto.at = 0; this.auto.way = (); }
    this.auto.t += seconds;
    if this.phase == "won" || this.phase == "lost" { if this.auto.t > 3.5 { this.room += 1; this.build(); sound("tap"); } return true; }
    false
}
// Pulls the pins in the order that helps, each once everything lies still
fn demo_pull(seconds) {
    if this.auto.way == () { this.auto.way = make_level(this.room + 1).order; this.auto.rest = -1.0; }
    if this.auto.way.len() == 0 { return; }
    if this.calm > 0.7 || this.quiet > 4.0 { this.auto.rest += seconds; }
    if this.auto.rest > 1.2 { this.on_spot("pin" + this.auto.way.remove(0)); this.auto.rest = -0.4; }
}
// The pin it's about to pull
fn demo_pin() { if demo() && this.auto != () && this.phase == "play" && this.auto.way != () && this.auto.way.len() > 0 && this.auto.rest > 0.1 { this.auto.way[0] } else { -1 } }

// The pin that a hint or the demo means
fn meant() { if this.tip != () && this.tip.pin != () && this.phase == "play" { this.tip.pin } else { this.demo_pin() } }
fn earned() { if this.saved * 6 >= this.gems * 5 { 3 } else if this.saved * 2 >= this.gems { 2 } else { 1 } }

fn end_well() {
    this.phase = "won";
    while this.stars.len() <= this.room { this.stars.push(0); }
    this.stars[this.room] = max(this.stars[this.room], this.earned());
    this.trek.level = this.room + 1; this.trek_won(this.earned());
    sound("win");
    fireworks(["gem1", "gem2", "gem3", "hero"], 0.5);
}

fn end_badly(by) {
    this.phase = "lost";
    this.by = by;
    sound("lose");
    shake(0.6);
    let at = seen(this.hero.x, this.hero.y);
    if by != "gems" { burst(at[0], at[1], "hero", 26); }
}

fn is_sure() { this.phase == "play" && this.ending > 0.0 && this.saved * 4 >= this.gems }
fn on_key(key) {
    if this.on_map() { return this.trek_key(key); }
    if key == "m" { for s in this.spots() { if s.id == "map" { return this.on_spot("map"); } } return false; }
    if key == "r" { this.build(); return true; }
    if key == "h" && this.phase == "play" { return this.hint_pressed(); }
    // (Space and Enter would press the only button left, and start over a room that's about to be won)
    (key == " " || key == "Enter") && this.is_sure()
}

fn finished() { false }

fn status() { this.catch_up(); if this.on_map() { return "The map. " + counted(this.trek_total(), "star") + " so far"; } "Room " + (this.room + 1) + ". " + this.saved + " of " + this.gems + " gems" }

/* ---- Drawing ---- */

// A square is a twelfth of the view across. The room starts under the bar at the top.
fn unit() { 0.0835 }
fn seen(x, y) { [0.5 + (x - 5.5) * unit(), 0.225 + y * unit()] }
fn seen_at(p) { seen(p[0], p[1]) }

// The same places in the scene, where up is up
fn up(y) { 6.3 - y }

fn draw() {
    // (Straight on, so what's seen is exactly where it's pressed)
    let across = 1.0 / unit();
    let middle = up((0.75 - 0.225) / unit());
    camera_flat(5.5, middle, 20.0, 5.5, middle, 0.0, across);
    solid_block(#{ x: 5.5, y: up(6.5), z: -1.3, w: 10.9, h: 12.9, d: 0.4, color: "back", look: "stone" });
    solid_block(#{ x: 5.5, y: up(17.0), z: -0.4, w: 70, h: 8.0, d: 4, color: "grass", look: "grass" });
    for i in 0..5 { solid_block(#{ x: 0.75 + i * 2.375, y: up(-0.3), z: -0.2, w: 1.3, h: 0.7, d: 1.5, round: 0.08, color: "stone", look: "stone" }); }
    if this.on_map() { this.draw_trek(); return; }
    let drops = 0;
    for t in this.things {
        let y = up(t.y);
        switch t.kind {
            "wall" => solid_block(#{ x: t.x, y: y, z: -0.3, w: t.w, h: t.h, d: 1.9, round: 0.05, color: "stone", look: "stone" }),
            "slope" => solid_block(#{ x: t.x, y: y, z: -0.3, w: t.w, h: t.h, d: 1.9, roll: t.angle, color: "stone", look: "stone" }),
            "pin" => this.pin(t),
            "water" => solid_ball(#{ x: t.x, y: y, z: 0, w: 0.62, h: 0.62, d: 0.9, color: "water", look: "jelly" }),
            "lava" => {
                solid_ball(#{ x: t.x, y: y, z: 0, w: 0.62, h: 0.62, d: 0.9, color: mix("lava", "lavaglow", 0.2 + 0.2 * sin(this.time * 3.0 + t.x * 2.0 + t.y)), look: "glow" });
            }
            "gem" => {
                solid_block(#{ x: t.x, y: y, z: 0.1, w: 0.33, h: 0.33, d: 0.33, round: 0.04, turn: 30, roll: 45 + t.angle, color: "gem" + t.look });
            }
            "rock" => solid_ball(#{ x: t.x, y: y, z: 0, size: t.size, roll: t.angle, color: "rock", look: "stone" }),
            "spike" => solid_goo(#{ name: "spike" + this.room, x: t.x, y: y - t.size / 2, z: 0, w: 0.95, h: 0.9, turn: if this.hero.x < t.x { -20 } else { 20 }, color: "spike", mood: "angry", eyes: "slits", wears: ["horns"] }),
            _ => ()
        }
    }
    let hero = this.hero;
    let lost = this.phase == "lost";
    solid_goo(#{ name: "hero", x: hero.x, y: up(hero.y + 0.5), z: 0.2, w: 1.0, h: 0.95, turn: if hero.x < 4 { 18 } else { -10 }, color: "hero", mood: if lost { "dizzy" } else if this.phase == "won" || changed("saved", this.saved) > 0.0 { "joy" } else { "happy" } });

    badge("Room " + (this.room + 1), 0.03, 0.03, 0.27);
    badge(this.saved + "/" + counted(this.gems, "gem"), 0.64, 0.03, 0.33);
    if this.phase == "play" {
        draw_button(hint_button(), "Hint");
        if this.tip != () {
            if this.tip.pin != () { let k = seen_at(knob(this.pins[this.tip.pin])); let g = 0.1 + 0.012 * wave(1.4, 0); ring(k[0] - g / 2, k[1] - g / 2, g, g, 0.02, "ink"); ring(k[0] - g / 2 + 0.004, k[1] - g / 2 + 0.004, g - 0.008, g - 0.008, 0.012, "hint"); }
            hint(this.tip.says, 0.17);
        }
    }
    if this.phase == "play" { rect(0.33, 1.385, 0.34, 0.095, 0.045, "button"); text(if this.pulled > 0 { "Try again" } else { "Map" }, 0.5, 1.433, 0.044, "light"); }
    if this.phase == "won" || lost {
        let says = if !lost { "Treasure!" } else { switch this.by { "lava" => "The lava got through", "spike" => "It reached your goo", "rock" => "Mind the rock!", _ => "Too few gems left" } };
        draw_card(#{ title: says, good: !lost, stars: if !lost { this.earned() }, goo: "hero" }, this.buttons());
    }
}

fn pin(t) {
    let p = this.pins[t.pin];
    let k = knob(p);
    let flat = p[1] == p[3];
    let end = [p[2] * 1.0, p[3] * 1.0];
    let long = distance(k[0], k[1], end[0], end[1]);
    solid_can(#{ x: (k[0] + end[0]) / 2, y: up((k[1] + end[1]) / 2), z: 0.75, w: 0.24, h: long, round: 0.08, roll: if flat { 90 } else { 0 }, color: "pin" });
    solid_ball(#{ x: k[0], y: up(k[1]), z: 0.95, size: if this.meant() == t.pin { 0.76 + 0.08 * sin(this.time * 9.0) } else { 0.62 }, color: if this.meant() == t.pin { "light" } else { "knob" } });
    solid_ball(#{ x: k[0], y: up(k[1]), z: 1.2, size: 0.3, color: "bad" });
}
