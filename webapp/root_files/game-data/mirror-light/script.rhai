// Mirror Light. A cave is `w` by `h` squares with `things` in it, each written in five letters: what it is, its column and
// row, and two numbers. l is a lamp (the way it shines, its color), c a crystal (its color), m a mirror (how it's turned), s
// a half mirror, f colored glass (its color), p a prism, o one of a pair of rings (which pair), r a rock, and z someone
// asleep. `to` is how the mirrors are turned when all the crystals are lit, and `par` how many mirrors that takes.
//
// Ways go clockwise from up, 0 to 7. A mirror turned to m sends light that goes the way d on in the way m - d. A color is
// the sum of its lights: 1 red, 2 green, 4 blue, so 3 is yellow, 5 pink, 6 cyan, and 7 white. Each has a sign too.

fn theme() { #{ button: "#ff8a3d", good: "#2f9e55", star: "#ffd23f", path: "#ffe9a8", panel: "#fffffff4" } }
fn journey() { let pages = []; for l in content("lands") { pages.push(l.name); } #{ pages: pages, each: 10, names: "levels", called: "Cave", wild: "Deep cave", more: "Deeper caves", daily: false } }
fn shine(c) { ["#ffffff", "#ff3b4e", "#35e06a", "#ffe03a", "#3f8dff", "#ff5fe0", "#3ff0ff", "#ffffff"][c] }
fn mark_of(c) { ["star", "heart", "leaf", "sun", "drop", "flower", "gem", "star"][c] }
fn color_name(c) { ["dark", "red", "green", "yellow", "blue", "pink", "cyan", "white"][c] }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), told: [], talk: [], said: 0, quiet: 0.0, time: 0.0, setup: 0,
        plan: #{}, land: 0, things: [], at: [], mirrors: [], set: [], shown: [], past: [], hints: 0, won: 0, end: 0.0,
        rays: [], got: [], tip: -1, pick: -1, says: "", says_time: 0.0, press: ()
    };
    game.trek.screen = "map";
    game.load(first_level());
    game.tell("start");
    game
}

/* ---- Caves ---- */

// A made cave: one that was worked out beforehand, seen from its other side every second time round
fn make(plan) {
    let all = content("caves"); let n = plan.number - trek_last() - 1;
    if n < 0 { n = plan.number; }
    let round = n / all.len(); let cave = all[n % all.len()];
    cave.land = (n + round) % 4;
    if round % 2 == 1 {
        let words = [];
        for t in cave.things.split(" ") {
            let a = parse_int(t.sub_string(3, 1)); if t.sub_string(0, 1) == "l" { a = (a + 4) % 8; }
            words.push(t.sub_string(0, 1) + (cave.w - 1 - parse_int(t.sub_string(1, 1))) + (cave.h - 1 - parse_int(t.sub_string(2, 1))) + a + t.sub_string(4, 1));
        }
        cave.things = ""; for w in words { cave.things += if cave.things == "" { w } else { " " + w }; }
    }
    let words = content("words");
    cave.name = words[0][(n * 5 + round) % words[0].len()] + " " + words[1][(n * 3 + n / 12 + round) % words[1].len()];
    cave
}

fn load(n) {
    let plan = if n <= trek_last() { content("levels")[n - 1] } else { make_level(n) };
    this.plan = plan; this.land = plan.land ?? trek_page(n);
    this.things = []; this.mirrors = []; this.set = []; this.at = [];
    for i in 0..plan.w * plan.h { this.at.push(-1); }
    for t in plan.things.split(" ") {
        let one = #{ k: t.sub_string(0, 1), x: parse_int(t.sub_string(1, 1)), y: parse_int(t.sub_string(2, 1)), a: parse_int(t.sub_string(3, 1)), b: parse_int(t.sub_string(4, 1)), m: -1 };
        this.at[one.y * plan.w + one.x] = this.things.len();
        if one.k == "m" || one.k == "s" { one.m = this.set.len(); this.mirrors.push(this.things.len()); this.set.push(one.a); }
        this.things.push(one);
    }
    this.shown = []; for m in this.set { this.shown.push(m.to_float()); }
    this.setup += 1; this.past = []; this.hints = 0; this.won = 0; this.end = 0.0; this.tip = -1; this.pick = -1; this.press = ();
    this.shine_all();
}

// Follows the light of every lamp: `got` is what each thing gets, and `rays` each stretch, [x, y, way, squares, color]
fn shine_all() {
    let w = this.plan.w; let h = this.plan.h; let seen = #{}; let rays = [];
    let got = []; got.pad(this.things.len(), 0);
    let line = []; for t in this.things { if t.k == "l" { line.push([t.x, t.y, t.a, t.b]); } }
    let dx = [0, 1, 1, 1, 0, -1, -1, -1]; let dy = [-1, -1, 0, 1, 1, 1, 0, -1];
    while line.len() > 0 {
        let ray = line.pop(); let x = ray[0]; let y = ray[1]; let d = ray[2]; let c = ray[3];
        let many = 0;
        loop {
            let key = "" + ((y * w + x) * 8 + d); let was = seen[key] ?? 0;
            // (Where some of its colors have been this way already, only the others go on)
            let fresh = c & (7 - was);
            if fresh != c { if many > 0 { rays.push([ray[0], ray[1], d, many, c]); } ray = [x, y, d, fresh]; many = 0; c = fresh; }
            if c == 0 { break; }
            seen[key] = was | c;
            x += dx[d]; y += dy[d]; many += 1;
            if x < 0 || y < 0 || x >= w || y >= h { rays.push([ray[0], ray[1], d, many, c]); break; }
            let i = this.at[y * w + x]; if i < 0 { continue; }
            got[i] |= c; rays.push([ray[0], ray[1], d, many, c]);
            let t = this.things[i];
            switch t.k {
                "m" => line.push([x, y, (this.set[t.m] - d + 8) % 8, c]),
                "s" => { line.push([x, y, d, c]); let e = (this.set[t.m] - d + 8) % 8; if e != d { line.push([x, y, e, c]); } }
                "f" => if (c & t.b) != 0 { line.push([x, y, d, c & t.b]); },
                "p" => { if (c & 1) != 0 { line.push([x, y, (d + 7) % 8, 1]); } if (c & 2) != 0 { line.push([x, y, d, 2]); } if (c & 4) != 0 { line.push([x, y, (d + 1) % 8, 4]); } }
                "o" => for other in this.things { if other.k == "o" && other.a == t.a && (other.x != x || other.y != y) { line.push([other.x, other.y, d, c]); } },
                _ => ()
            }
            break;
        }
    }
    this.got = got; this.rays = rays;
}
fn all_lit() { for i in 0..this.things.len() { let t = this.things[i]; if t.k == "c" && this.got[i] != t.b || t.k == "z" && this.got[i] != 0 { return false; } } true }

/* ---- Turning ---- */

// Turns a mirror to a setting. Turning the same one again is still the same move
fn turn_to(m, to) {
    if this.won > 0 || this.set[m] == to { return false; }
    let last = this.past.len() - 1;
    if last < 0 || this.past[last][0] != m { this.past.push([m, this.set[m]]); }
    let was = this.got;
    this.set[m] = to; this.shine_all();
    // (Turned back to how it was, it's no move at all)
    last = this.past.len() - 1; if this.past[last][1] == to { this.past.pop(); }
    if this.tip == m && to == this.right(m) { this.tip = -1; }
    this.look_at_it();
    let better = false; let woke = false;
    for i in 0..this.things.len() {
        let t = this.things[i];
        if t.k == "c" && this.got[i] == t.b && was[i] != t.b { better = true; let p = on_screen(t.x + 0.5, 0.7, t.y + 0.5); if p != () { burst(p.x, p.y, shine(t.b), 14); } }
        if t.k == "z" && this.got[i] != 0 && was[i] == 0 { woke = true; }
    }
    sound(if better { "lit" } else if woke { "woke" } else { "turn" });
    if woke { this.say("Oh! That one was asleep."); }
    if this.all_lit() { this.won = riddle_stars(this.past.len() + this.hints, this.plan.par); this.end = 1.1; this.tip = -1; this.pick = -1; sound("all"); }
    true
}
fn right(m) { parse_int(this.plan.to.sub_string(m, 1)) }
fn turn_on(m, by) { this.turn_to(m, (this.set[m] + by + 8) % 8) }
fn undo_one() {
    if this.won > 0 || this.past.len() == 0 { return false; }
    let last = this.past.pop(); this.set[last[0]] = last[1]; this.tip = -1; this.shine_all(); sound("back");
    true
}
fn again() {
    if this.won > 0 || this.past.len() == 0 { return false; }
    while this.past.len() > 0 { let last = this.past.pop(); this.set[last[0]] = last[1]; }
    this.tip = -1; this.shine_all(); sound("back");
    true
}
// The first press shows a mirror that isn't right yet, how it goes and all, and the second turns it. Light that already
// falls on a mirror makes it a better one to begin with
fn hint() {
    if this.won > 0 { return false; }
    if this.tip >= 0 { return this.turn_to(this.tip, this.right(this.tip)); }
    let best = -1;
    for m in 0..this.set.len() { if this.set[m] != this.right(m) && (best < 0 || this.got[this.mirrors[best]] == 0 && this.got[this.mirrors[m]] != 0) { best = m; } }
    if best < 0 { return false; }
    this.tip = best; this.hints += 1; sound("idea");
    true
}
fn say(words) { this.says = words; this.says_time = 2.4; }

fn on_frame(seconds) {
    this.time += seconds;
    if this.on_map() { return true; }
    // Mirrors swing round to how they're set, the short way
    for m in 0..this.set.len() {
        let gap = (this.set[m] - this.shown[m]) % 8.0; if gap > 4.0 { gap -= 8.0; } if gap < -4.0 { gap += 8.0; }
        this.shown[m] = if abs(gap) < 0.02 { this.set[m].to_float() } else { this.shown[m] + gap * min(seconds * 16.0, 1.0) };
    }
    if this.talk_frame(seconds) { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    if this.won > 0 && this.trek.screen == "play" {
        this.end -= seconds;
        if this.end <= 0.0 { this.trek_won(this.won); this.trek.screen = "end"; sound("win"); if this.trek.level == trek_last() { this.tell("end"); } }
    }
    true
}

/* ---- What the player does ---- */

fn begin(n) { this.load(n); if n > trek_last() { this.tell("wild"); } else { this.tell("cave" + n); } }

// On a phone held sideways: the cave (where only the scene shows), and beside it the name over the buttons
fn sideways() {
    if this.talking() || this.trek.screen != "play" { return (); }
    [[0.0, 9.0, 1.0, 0.98], [0.02, 0.02, 0.96, 0.14], [0.02, 1.12, 0.96, 0.36]]
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }];
    // (Nothing to press until the end is told, or leaving now would lose it)
    if this.won > 0 { return []; }
    let none = this.past.len() == 0;
    for s in riddle_row([["undo", 1, "Undo", "Turn the last mirror back", none], ["again", 1, "Again", "Turn all mirrors back", none], ["hint", 1.2, if this.tip >= 0 { "Do it" } else { "Hint" }, if this.tip >= 0 { "Turn the mirror that's shown" } else { "Show a mirror to turn" }]]) { all.push(s); }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.trek.screen != "play" { return this.trek_spot(id); }
    let done = switch id { "map" => { return this.trek_spot(id); } "undo" => this.undo_one(), "again" => this.again(), "hint" => this.hint(), _ => false };
    if done { "keep" } else { false }
}

// The mirror nearest a press, or -1
fn mirror_at(x, y) {
    this.look_at_it();
    let at = on_ground(x, y, 0.3); if at == () { return -1; }
    let best = -1; let near = 0.85;
    for m in 0..this.mirrors.len() { let t = this.things[this.mirrors[m]]; let far = distance(at.x, at.z, t.x + 0.5, t.y + 0.5); if far < near { near = far; best = m; } }
    best
}
fn on_press(x, y) {
    if this.trek.screen != "play" || this.talking() || this.won > 0 { return false; }
    let m = this.mirror_at(x, y); if m < 0 { return false; }
    this.press = [m, x, y, false]; this.pick = -1;
    true
}
// A mirror that's dragged round points at the finger
fn on_move(x, y) {
    if this.press == () || this.won > 0 { return false; }
    if !this.press[3] && distance(x, y, this.press[1], this.press[2]) < 0.045 { return true; }
    this.press[3] = true;
    this.look_at_it();
    let at = on_ground(x, y, 0.3); if at == () { return true; }
    let t = this.things[this.mirrors[this.press[0]]]; let dx = at.x - t.x - 0.5; let dz = at.z - t.y - 0.5;
    if distance(0, 0, dx, dz) < 0.35 { return true; }
    let to = (atan(dx, -dz) * 57.29578 / 22.5 + 16.5).floor().to_int() % 8;
    this.turn_to(this.press[0], to);
    true
}
fn on_release(x, y) {
    if this.press == () { return false; }
    let press = this.press; this.press = ();
    if !press[3] { this.turn_on(press[0], 1); }
    true
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    let act = key == " " || key == "Enter";
    if this.trek.screen != "play" { return this.trek_key(key); }
    if this.talking() { return false; }
    if this.won > 0 { return true; }
    let way = key_way(key);
    if way >= 0 { return this.pick_next(way); }
    if act || key == "x" {
        if this.pick < 0 { this.pick = if this.tip >= 0 { this.tip } else { 0 }; return true; }
        return this.turn_on(this.pick, if act { 1 } else { -1 });
    }
    switch key { "z" | "Backspace" => this.on_spot("undo"), "r" => this.on_spot("again"), "h" => this.on_spot("hint"), "m" => this.on_spot("map"), _ => false }
}
// The next mirror that way, the straighter and the nearer the better, or else the farthest one the other way
fn pick_next(way) {
    if this.pick < 0 { this.pick = 0; return true; }
    let d = [[0, -1], [1, 0], [0, 1], [-1, 0]][way]; let me = this.things[this.mirrors[this.pick]];
    let best = -1; let least = 0.0;
    for m in 0..this.mirrors.len() {
        if m == this.pick { continue; }
        let t = this.things[this.mirrors[m]]; let on = (t.x - me.x) * d[0] + (t.y - me.y) * d[1]; let off = abs((t.x - me.x) * d[1]) + abs((t.y - me.y) * d[0]);
        let cost = if on > 0 { on + off * 2.0 } else { 100.0 + on * 3.0 + off * 2.0 };
        if best < 0 || cost < least { best = m; least = cost; }
    }
    if best < 0 { return false; }
    this.pick = best; sound("tap");
    true
}

fn status() {
    if this.on_map() { return ""; }
    let lit = 0; let all = 0;
    for i in 0..this.things.len() { if this.things[i].k == "c" { all += 1; if this.got[i] == this.things[i].b { lit += 1; } } }
    let words = this.trek_name() + ", " + this.plan.name + ". " + lit + " of " + all + " crystals lit";
    if this.pick >= 0 { let t = this.things[this.mirrors[this.pick]]; words += ". Mirror " + (this.pick + 1) + " of " + this.mirrors.len() + ", column " + (t.x + 1) + ", row " + (t.y + 1); }
    words
}
fn finished() { false }
fn share() { let n = this.trek.reached - 1; if n < 1 { "" } else { "Mirror Light: woke the crystals of " + n + " caves, " + counted(this.trek_total(), "star") } }

/* ---- The demo ---- */

// How far round a finger has to be from a mirror for it to turn to m, and where that is on the screen
fn round_mirror(t, a) { let p = on_screen(t.x + 0.5 + sin(a) * 0.95, 0.3, t.y + 0.5 - cos(a) * 0.95); [limit(p.x, 0.02, 0.98), p.y] }
fn watch_start() { this.trek_away(); }
fn next_press() {
    let next = this.trek_demo();
    if next != () { return next; }
    if this.won > 0 { return (); }
    if this.tip < 0 {
        // The mirror that light falls on already, and how it should go
        for lit in [true, false] { for m in 0..this.set.len() { if this.tip < 0 && this.set[m] != this.right(m) && (this.got[this.mirrors[m]] != 0) == lit { this.tip = m; } } }
        return if this.tip < 0 { () } else { ["wait", 1.3] };
    }
    this.look_at_it();
    let t = this.things[this.mirrors[this.tip]]; let mid = on_screen(t.x + 0.5, 0.3, t.y + 0.5);
    // Out from the mirror to where it points now, and round the short way
    let from = this.set[this.tip]; let by = (this.right(this.tip) - from + 12) % 8 - 4;
    let act = ["pull", mid.x, mid.y]; let n = abs(by) * 2;
    for i in 0..=n { act += this.round_mirror(t, (from + by * i / (n * 1.0)) * 0.392699); }
    #{ act: act, aim: 0.7, rest: 0.6 }
}

/* ---- Drawing ---- */

fn look_at_it() {
    let w = this.plan.w; let h = this.plan.h; let far = max(w * 1.95, h * 1.6) + 1.3;
    // (With the parts side by side, the cave is larger, in its own)
    let part = shown_part(0); let size = 1.0; let x = w / 2.0; let up = 0.0;
    if part != () {
        size = part[2]; let wide = far * 0.5895 / size;
        x -= (part[0] + part[2] / 2.0 - 0.5) * wide; up = (part[1] + part[3] / 2.0 - 0.75) * wide - far * 0.018;
    }
    camera(x, far * 0.86 + up * 0.5, h / 2.0 + 0.45 + far * 0.5 - up * 0.86, x, up * 0.5, h / 2.0 + 0.45 - up * 0.86, 2.0 * atan(0.2962 / size) * 57.29578);
}

fn draw() {
    let page = if this.on_map() { this.trek.page } else { this.land };
    let land = content("lands")[page];
    sky(land.sky, land.sky); sunlight(-0.4, 0.9, 0.3, 0.8);
    if this.on_map() {
        camera(3, 11.5, 14.0, 3, 0, 3.6, 33);
        this.draw_cave(land, page, 6, 7, "map" + page);
        let lamps = []; for i in 0..7 { lamps.push([i % 2 * 5.0 + 0.5, i * 1.1, 2.6, shine(i + 1)]); }
        dark(#{ color: land.dim, much: 0.55, wet: 0.7, x: 3, z: 3.5, wide: 30, deep: 30, lamps: lamps });
        this.draw_trek(); this.draw_talk(); return;
    }
    this.look_at_it();
    let w = this.plan.w; let h = this.plan.h;
    this.draw_cave(land, page, w, h, "cave" + this.setup);
    let lamps = [];
    for i in 0..this.things.len() { lamps += this.draw_thing(this.things[i], i); }
    lamps += this.draw_rays();
    dark(#{ color: land.dim, much: 0.5, wet: 0.8, x: w / 2.0, z: h / 2.0, wide: 16, deep: 16, lamps: lamps });
    this.draw_signs();
    this.draw_words();
    this.draw_talk();
}

// The floor, a round stone for each square, and the cave around it
fn draw_cave(land, page, w, h, name) {
    if model(name) {
        solid_block(#{ x: w / 2.0, y: -0.75, z: h / 2.0, w: 46, h: 1, d: 46, color: land.floor, look: land.look });
        solid_block(#{ x: w / 2.0, y: -0.3, z: h / 2.0, w: w + 0.5, h: 0.32, d: h + 0.5, round: 0.14, color: land.slab, look: "stone" });
        for i in 0..w * h {
            let x = i % w; let y = i / w;
            solid_block(#{ x: x + 0.5, y: -0.1, z: y + 0.5, w: 0.93, h: 0.16, d: 0.93, round: 0.08, color: land.tile[(x + y) % 2] });
        }
        // Rocks and crystals crowd in from all sides
        for i in 0..44 {
            let a = i * 0.142800; let rx = w / 2.0 + 1.1 + luck(i) * 2.6; let rz = h / 2.0 + 1.1 + luck(i + 9) * 2.6;
            let x = w / 2.0 + limit(sin(a) * 1.35, -1.0, 1.0) * rx; let z = h / 2.0 - limit(cos(a) * 1.35, -1.0, 1.0) * rz;
            if z > h + 0.4 && i % 3 != 0 { continue; }
            let size = 0.8 + luck(i * 3) * 1.1;
            if i % 4 == 1 { grow_crystals(x, -0.3, z, size * 0.75, land.gems[i % land.gems.len()], "jelly"); }
            else if i % 4 == 3 && page < 2 { grow_glowcap(x, -0.3, z, size * 0.5, size * 0.6, 0.1, "#cdbfe8", land.gems[i % land.gems.len()], "glow"); }
            else { solid_can(#{ x: x, y: size * 0.55 - 0.4, z: z, w: size * 1.1, h: size * (1.0 + luck(i + 2) * 1.3), top: size * 0.25, color: land.rock[i % 2], look: "rock" }); }
        }
        if page == 3 { for i in 0..60 { put_ball(w / 2.0 + (luck(i) - 0.5) * 22.0, -0.2, h / 2.0 + (luck(i + 31) - 0.5) * 22.0, 0.05 + luck(i + 7) * 0.09, "#fff6c8"); } }
        // What stands still in this cave
        if name.starts_with("cave") { for t in this.things {
            let x = t.x + 0.5; let z = t.y + 0.5;
            switch t.k {
                "r" => { put_rock(x, 0.24, z, 0.74, 0.62, 0.7, land.rock[0], t.x * 37 + t.y * 71); put_rock(x + 0.12, 0.6, z - 0.05, 0.42, 0.36, 0.4, land.rock[1], t.x * 50 + 20); }
                "m" | "s" => {
                    solid_can(#{ x: x, y: 0.03, z: z, w: 0.86, h: 0.12, color: if t.k == "m" { "#ffb84a" } else { "#b8a4ff" } });
                    solid_can(#{ x: x, y: 0.1, z: z, w: 0.7, h: 0.04, color: "#3a3458" });
                    for k in 0..16 { let a = k * 0.392699; put_ball(x + sin(a) * 0.385, 0.1, z - cos(a) * 0.385, 0.045, "#ffffff"); }
                }
                "o" => {
                    let color = ["#ffb03a", "#7affc0"][t.a % 2];
                    solid_can(#{ x: x, y: 0.02, z: z, w: 0.8, h: 0.1, color: "#2c2850" });
                    for k in 0..18 { let a = k * 0.349066; solid_ball(#{ x: x + sin(a) * 0.36, y: 0.32, z: z - cos(a) * 0.36, size: 0.13, color: color, look: "glow" }); }
                    for k in 0..4 { let a = k * 1.5708 + 0.785; solid_can(#{ x: x + sin(a) * 0.36, y: 0.16, z: z - cos(a) * 0.36, w: 0.05, h: 0.3, color: "#6b63a8" }); }
                }
                "l" => solid_can(#{ x: x, y: 0.04, z: z, w: 0.84, h: 0.14, top: 0.7, color: "#4a4378" }),
                "z" => solid_ball(#{ x: x, y: 0.02, z: z, w: 0.92, h: 0.24, d: 0.92, color: "#9a7fe0" }),
                "f" | "p" | "c" => solid_can(#{ x: x, y: 0.03, z: z, w: 0.76, h: 0.12, top: 0.66, color: land.rock[1] }),
                _ => ()
            }
        } }
        end_model();
    }
    solid_model(name, #{ x: 0, y: 0, z: 0 });
}

fn draw_thing(t, i) {
    let lamps = [];
    let x = t.x + 0.5; let z = t.y + 0.5;
    switch t.k {
        "l" => {
            // A little lamp goo that shines the way its nose points
            let a = t.a * 0.785398;
            solid_goo(#{ name: "lamp" + this.setup + "-" + i, x: x, y: 0.1, z: z, size: 0.62, color: shine(t.b), glow: 0.7, mood: if this.won > 0 { "joy" } else { "happy" }, wears: ["antennae"] });
            solid_ball(#{ x: x + sin(a) * 0.4, y: 0.32, z: z - cos(a) * 0.4, size: 0.2, color: shine(t.b), look: "glow" });
            lamps.push([x, z, 1.7, mix(shine(t.b), "#000000", 0.62)]);
        }
        "m" | "s" => {
            let m = t.m; let turn = -this.shown[m] * 22.5; let half = t.k == "s"; let on = this.got[i] != 0;
            let lift = if this.pick == m || this.tip == m { 0.03 + wave(2.0, 0) * 0.03 } else { 0.0 };
            solid_block(#{ x: x, y: 0.4 + lift, z: z, w: 0.075, h: 0.56, d: 0.78, turn: turn, round: 0.03, color: if half { "#8f78ff" } else { "#ff9f2e" } });
            solid_block(#{ x: x, y: 0.41 + lift, z: z, w: 0.1, h: 0.42, d: 0.64, turn: turn, round: 0.02, color: if half { fade("#d8ccff", 0.5) } else { "#eafcff" }, look: if on && !half { "glow" } else { "plain" } });
            // Its ends show how it stands from above
            let a = -turn / 57.29578;
            for s in [-1, 1] { solid_ball(#{ x: x + sin(a) * 0.4 * s, y: 0.42 + lift, z: z - cos(a) * 0.4 * s, size: 0.15, color: if half { "#c9bbff" } else { "#ffd36a" } }); }
            if half { for s in -1..=1 { solid_ball(#{ x: x + sin(a) * 0.2 * s, y: 0.7 + lift, z: z - cos(a) * 0.2 * s, size: 0.1, color: "#ffffff", look: "glow" }); } }
            if this.tip == m {
                // How it ought to stand
                let b = this.right(m) * 0.392699;
                for k in -5..=5 { if k % 2 != 0 { solid_ball(#{ x: x + sin(b) * 0.12 * k, y: 0.78, z: z - cos(b) * 0.12 * k, size: 0.1, color: "gold", look: "glow" }); } }
            }
            if this.pick == m || this.tip == m { for k in 0..14 { let c = k * 0.4488 + this.time * 0.6; solid_ball(#{ x: x + sin(c) * 0.52, y: 0.08, z: z - cos(c) * 0.52, size: 0.09, color: "gold", look: "glow" }); } lamps.push([x, z, 0.9, "#ffd76a"]); }
        }
        "c" => {
            let lit = this.got[i] == t.b; let up = if lit { 1.0 + wave(1.5, i) * 0.04 } else { 0.86 };
            let name = "crystal" + t.b + lit;
            if model(name) { grow_crystals(0, 0, 0, 1.0, if lit { shine(t.b) } else { mix(shine(t.b), "#8a84b0", 0.35) }, if lit { "glow" } else { "jelly" }); end_model(); }
            solid_model(name, #{ x: x, y: 0.08, z: z, size: up });
            if lit { lamps.push([x, z, 2.2, mix(shine(t.b), "#000000", 0.5)]); }
        }
        "f" => {
            solid_block(#{ x: x, y: 0.36, z: z, w: 0.52, h: 0.56, d: 0.52, turn: 45, round: 0.06, color: fade(shine(t.b), 0.55) });
            for k in 0..4 { let a = k * 1.5708; solid_can(#{ x: x + sin(a) * 0.37, y: 0.36, z: z - cos(a) * 0.37, w: 0.07, h: 0.62, color: "#e8e2ff" }); }
        }
        "p" => {
            solid_block(#{ x: x, y: 0.4, z: z, w: 0.6, h: 0.6, d: 0.6, turn: 45 + this.time * 14.0, tilt: 35, round: 0.03, color: fade("#f4fbff", 0.5) });
            for k in 0..3 { let a = k * 2.0944 + this.time * 0.8; solid_ball(#{ x: x + sin(a) * 0.17, y: 0.42, z: z - cos(a) * 0.17, size: 0.2, color: [shine(1), shine(2), shine(4)][k], look: "glow" }); }
        }
        "o" => {
            solid_can(#{ x: x, y: 0.3, z: z, w: 0.56, h: 0.02, color: fade(["#ffb03a", "#7affc0"][t.a % 2], 0.3 + wave(1.0, t.a) * 0.08), look: "glow" });
            lamps.push([x, z, 1.6, ["#ffb03a", "#7affc0"][t.a % 2]]);
        }
        "z" => {
            let woken = this.got[i] != 0;
            solid_goo(#{ name: "sleeper" + this.setup + "-" + i, x: x, y: 0.12, z: z, w: 0.7, h: if woken { 0.66 } else { 0.5 + wave(0.35, i) * 0.03 }, color: "sleeper", mood: if woken { "angry" } else { "asleep" }, wears: ["beanie"] });
        }
        _ => ()
    }
    lamps
}

// Light is a bright thread in a soft glow, with specks that run along it. Gives the lamps that light up the floor below
fn draw_rays() {
    let lamps = [];
    let w = this.plan.w; let h = this.plan.h;
    for r in this.rays {
        let a = r[2] * 0.785398; let step = if r[2] % 2 == 1 { 1.41421 } else { 1.0 };
        let sx = sin(a); let sz = -cos(a);
        let long = r[3] * step; let from = r[0] + 0.5; let to = r[1] + 0.5;
        let last_x = r[0] + sign_of(sx) * r[3]; let last_y = r[1] + sign_of(sz) * r[3];
        // Light that leaves the floor goes only a little further
        if last_x < 0 || last_y < 0 || last_x >= w || last_y >= h { long -= step * 0.35; }
        let color = shine(r[4]); let mx = from + sx * long / 2.0; let mz = to + sz * long / 2.0; let turn = -r[2] * 45.0;
        solid_block(#{ x: mx, y: 0.36, z: mz, w: 0.055, h: 0.055, d: long, turn: turn, round: 0.02, color: mix(color, "#ffffff", 0.45), look: "glow" });
        solid_block(#{ x: mx, y: 0.36, z: mz, w: 0.15, h: 0.13, d: long, turn: turn, round: 0.06, color: fade(color, 0.42), look: "glow" });
        let on = (this.time * 1.4) % 1.0;
        while on < long { solid_ball(#{ x: from + sx * on, y: 0.37, z: to + sz * on, size: 0.13, color: color, look: "glow" }); on += 1.0; }
        for k in 1..=r[3] { if lamps.len() < 80 && (k % 2 == 1 || r[4] != 7) { lamps.push([from + sx * step * (k - 0.5), to + sz * step * (k - 0.5), 1.35, mix(color, "#000000", if r[4] == 7 { 0.8 } else { 0.66 })]); } }
    }
    lamps
}
fn sign_of(n) { if n > 0.1 { 1 } else if n < -0.1 { -1 } else { 0 } }

// A sign for each color: on its lamp, over its crystal, on colored glass, and along its light
fn draw_signs() {
    let size = 0.36 / this.plan.w;
    for r in this.rays {
        if r[3] < 2 { continue; }
        let a = r[2] * 0.785398; let step = if r[2] % 2 == 1 { 1.41421 } else { 1.0 };
        let p = on_screen(r[0] + 0.5 + sin(a) * step * (r[3] / 2.0), 0.4, r[1] + 0.5 - cos(a) * step * (r[3] / 2.0)); if p == () { continue; }
        plain_oval(p.x - size * 0.36, p.y - size * 0.36, size * 0.72, size * 0.72, "#1d1838d8"); plain_sign(mark_of(r[4]), p.x - size * 0.25, p.y - size * 0.25, size * 0.5, size * 0.5, shine(r[4]));
    }
    for i in 0..this.things.len() {
        let t = this.things[i]; if !"lcf".contains(t.k) { continue; }
        let p = on_screen(t.x + 0.5, 0.1, t.y + 0.96); if p == () { continue; }
        let lit = t.k == "c" && this.got[i] == t.b; let s = size * 0.95;
        if lit { plain_oval(p.x - s * 0.62, p.y - s * 0.62, s * 1.24, s * 1.24, "#ffffff"); }
        plain_oval(p.x - s * 0.54, p.y - s * 0.54, s * 1.08, s * 1.08, if lit { mix(shine(t.b), "#1d1838", 0.62) } else { "#1d1838" });
        plain_sign(mark_of(t.b), p.x - s * 0.36, p.y - s * 0.36, s * 0.72, s * 0.72, shine(t.b));
        // What a crystal gets so far, when it isn't yet what it wants
        if t.k == "c" && !lit && this.got[i] != 0 {
            let q = p.x + s * 0.75; plain_oval(q - s * 0.36, p.y - s * 0.36, s * 0.72, s * 0.72, "#6a5f94"); plain_sign(mark_of(this.got[i]), q - s * 0.24, p.y - s * 0.24, s * 0.48, s * 0.48, shine(this.got[i]));
        }
    }
}

fn draw_words() {
    let h = view_height();
    if this.trek.screen == "end" {
        if !this.talking() { this.draw_trek_end(#{ title: ["All aglow!", "Brightly done!", "Brilliant!"][this.won - 1], good: true, stars: this.won, goo: "hero", says: riddle_tells(this.past.len(), "mirror", this.hints, this.plan.par) }); }
        return;
    }
    if this.talking() { return; }
    let used = this.past.len() + this.hints;
    draw_riddle_top(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 }, this.trek_title(this.plan.name), "Mirrors " + used, riddle_stars(used, this.plan.par));
    if this.won > 0 { return; }
    draw_riddle_row(this.spots(), #{ hint: "#2f9e55" }, if this.tip >= 0 { "hint" } else { "" });
    // Which lights make which, from the first cave where they meet
    let mixed = false; for t in this.things { if t.k == "c" && (t.b & (t.b - 1)) != 0 { mixed = true; } }
    if mixed {
        let y = h - 0.245;
        for i in 0..3 {
            let two = [[1, 2], [2, 4], [1, 4]][i]; let x = 0.03 + i * 0.32;
            rect(x, y, 0.3, 0.075, 0.03, "#1d1838d8");
            for k in 0..3 { let c = [two[0], two[1], two[0] + two[1]][k]; plain_sign(mark_of(c), x + 0.025 + k * 0.098, y + 0.014, 0.048, 0.048, shine(c)); if k < 2 { text(["+", "="][k], x + 0.098 + k * 0.098, y + 0.038, 0.04, "#ffffff"); } }
        }
    }
    if this.says_time > 0.0 { hint(this.says, h - if mixed { 0.31 } else { 0.235 }); }
    else if this.plan.says != () && this.trek.level <= trek_last() { lines_in_pill(this.plan.says, h - if mixed { 0.315 } else { 0.235 }); }
}
