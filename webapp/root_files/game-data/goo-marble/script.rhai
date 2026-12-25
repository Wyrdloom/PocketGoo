// Goo Marble. A maze hangs in the sky, and tipping it rolls a goo through. A maze is one or two floors of letters, the top one first:
//   . floor   (space) nothing   = an opening, with no rail before it   # wall   S start   F flag   G the way out   * a spark
//   i ice   m mud   o bumper   B a button   D a door, which every button opens   > < ^ v a push that way
// A lower floor catches what falls through the one above. Beside its floors a maze has `rails`: 1 with a low rail at every edge,
// 2 with none where a goo can run straight at the edge, 0 with none at all, and `moves`, parts that go to and fro: [floor, row, column, how many wide, how many deep, to row, to column, every],
// and `arms`, bars that turn: [floor, row, column, how long, degrees a second].

fn theme() { #{ button: "hero", button_ink: "light", star: "star", ink: "ink", shade: "shade", panel: "light", closed: "off", path: "light" } }
fn journey() { let names = []; for m in content("mazes") { names.push(m.name); } #{ pages: ["Meadow Skies", "Canyon Skies", "Frost Skies", "Gloomy Skies"], each: 4, names: names, called: "Maze", wild: "Lost Maze", more: "The Lost Mazes" } }

fn wide() { 1.5 }
fn drop() { 3.2 }
fn step() { 0.008333333 }

fn start(puzzle) {
    let me = #{ trek: new_trek(), diary: new_diary(), talk: [], told: [], said: 0, time: 0.0, over: 0.0, tip: [0.0, 0.0], hold: (), ball: (), flag: [0, 0, 0], maze: (), version: 0, sparks: [], falls: 0, open: 0.0, pressed: false, phase: "roll", since: 0.0, won: 0, went: 0.0, note: "", note_time: 0.0, view: [0.0, 0.0, 0.0], hush: 0.0, bumps: [], wide_c: 0.0, solids: [], winds: [], marks: [] };
    me.begin(1);
    me.trek.screen = "map"; me.talk = []; me.told = [];
    me
}

/* ---- The maze ---- */

fn floors() { this.maze.floors }
fn letter(f, r, c) { let rows = this.maze.floors[f]; if r < 0 || r >= rows.len() || c < 0 || c >= rows[r].len() { " " } else { rows[r].sub_string(c, 1) } }
fn is_floor(s) { s != " " && s != "" && s != "=" }
fn mid_c() { let w = 0; for rows in this.maze.floors { for row in rows { w = max(w, row.len()); } } (w - 1) / 2.0 }
fn at_x(c) { (c - this.wide_c) * wide() }
fn at_z(r) { r * wide() }
fn at_y(f) { -f * drop() }
fn find(s) { for f in 0..this.maze.floors.len() { let rows = this.maze.floors[f]; for r in 0..rows.len() { let c = rows[r].index_of(s); if c >= 0 { return [f, r, c]; } } } () }
fn all_of(s) { let all = []; for f in 0..this.maze.floors.len() { let rows = this.maze.floors[f]; for r in 0..rows.len() { for c in 0..rows[r].len() { if rows[r].sub_string(c, 1) == s { all.push([f, r, c]); } } } } all }

fn begin(n) {
    this.maze = if n == 0 { make_level(content("mazes").len() + 8 + today() % 12, today()) } else { make_level(n) };
    this.wide_c = this.mid_c();
    this.version += 1;
    this.sparks = []; for s in this.all_of("*") { this.sparks.push([s[0], s[1], s[2], false]); }
    this.lay(); this.open = 0.0; this.pressed = false; this.falls = 0; this.won = 0; this.went = 0.0; this.bumps = [];
    this.flag = this.find("S"); this.tip = [0.0, 0.0]; this.hold = ();
    this.put_back();
    this.view = [this.ball.x, this.ball.y, this.ball.z];
    if n > 0 && n <= content("mazes").len() { this.tell("maze" + n); }
}
fn put_back() {
    let f = this.flag;
    this.ball = #{ x: this.at_x(f[2]), y: at_y(f[0]) + 0.41, z: at_z(f[1]), vx: 0.0, vy: 0.0, vz: 0.0, size: 0.8, name: "goo" };
    this.phase = "ready"; this.since = 0.0; this.hush = 0.5;
}

// The solids of a maze: floors in as few pieces as it takes, walls, rails at open edges, and what moves
fn lay() {
    let all = [];
    for f in 0..this.maze.floors.len() {
        let rows = this.maze.floors[f]; let y = at_y(f);
        let plain = []; let ice = []; let mud = []; let walls = [];
        for row in rows {
            let a = ""; let b = ""; let m = ""; let w = "";
            for s in row { let s = "" + s; let floor = is_floor(s); a += if floor && s != "i" && s != "m" { "." } else { " " }; b += if s == "i" { "." } else { " " }; m += if s == "m" { "." } else { " " }; w += if s == "#" { "." } else { " " }; }
            plain.push(a); ice.push(b); mud.push(m); walls.push(w);
        }
        for kind in [["floor", plain], ["ice", ice], ["mud", mud]] { for b in big_boxes(kind[1], ".") { all.push(#{ show: kind[0], kind: kind[0], x: this.at_x(b[0] + (b[2] - 1) / 2.0), y: y - 0.2, z: at_z(b[1] + (b[3] - 1) / 2.0), w: b[2] * wide(), h: 0.4, d: b[3] * wide() }); } }
        for b in big_boxes(walls, ".") { all.push(#{ show: "wall", kind: "wall", x: this.at_x(b[0] + (b[2] - 1) / 2.0), y: y + 0.4, z: at_z(b[1] + (b[3] - 1) / 2.0), w: b[2] * wide(), h: 0.8, d: b[3] * wide() }); }
        if this.maze.rails != 0 { all += this.edges(f); }
        for r in 0..rows.len() { for c in 0..rows[r].len() {
            let s = rows[r].sub_string(c, 1); let x = this.at_x(c); let z = at_z(r);
            if s == "o" { all.push(#{ show: "bumper", kind: "bumper", form: "can", x: x, y: y + 0.35, z: z, w: 0.62, h: 0.7 }); }
            if s == "D" { all.push(#{ show: "door", kind: "wall", x: x, y: y + 0.4, z: z, w: wide(), h: 0.8, d: wide(), by: "door", slide: [0, -1.25, 0] }); }
        } }
    }
    for m in this.maze.moves ?? [] { all.push(#{ show: "mover", kind: "ferry", x: this.at_x(m[2] + (m[3] - 1) / 2.0), y: at_y(m[0]) - 0.2, z: at_z(m[1] + (m[4] - 1) / 2.0), w: m[3] * wide() - 0.04, h: 0.4, d: m[4] * wide() - 0.04, slide: [(m[6] - m[2]) * wide(), 0, (m[5] - m[1]) * wide()], every: m[7] }); }
    for a in this.maze.arms ?? [] { let x = this.at_x(a[2]); let y = at_y(a[0]); let z = at_z(a[1]); all.push(#{ show: "arm", kind: "arm", x: x, y: y + 0.36, z: z, w: a[3] * wide(), h: 0.34, d: 0.26, spin: a[4] }); all.push(#{ show: "hub", kind: "wall", form: "can", x: x, y: y + 0.35, z: z, w: 0.6, h: 0.7 }); }
    let winds = [];
    for way in [[">", 1, 0], ["<", -1, 0], ["^", 0, -1], ["v", 0, 1]] { for p in this.all_of(way[0]) { winds.push(#{ x: this.at_x(p[2]), y: at_y(p[0]) + 0.5, z: at_z(p[1]), w: wide(), h: 1.2, d: wide(), push: [way[1] * 13.0, 0, way[2] * 13.0] }); } }
    this.solids = all; this.winds = winds;
    this.marks = []; for s in ["F", "B", "G"] { for p in this.all_of(s) { this.marks.push([s, p[0], p[1], p[2]]); } }
}
// A rail along each open edge, in runs as long as they go
fn edges(f) {
    let y = at_y(f); let rows = this.maze.floors[f]; let out = []; let half = wide() / 2.0;
    for r in 0..rows.len() { for side in [-1, 1] { let from = -1; for c in 0..=rows[r].len() { let need = c < rows[r].len() && is_floor(this.letter(f, r, c)) && this.letter(f, r, c) != "#" && !is_floor(this.letter(f, r + side, c)) && this.letter(f, r + side, c) != "=" && !this.mover_at(f, r + side, c) && !this.runs_at(f, r - side, c); if need && from < 0 { from = c; } if !need && from >= 0 { out.push(#{ show: "rail", kind: "wall", x: this.at_x((from + c - 1) / 2.0), y: y + 0.13, z: at_z(r) + side * (half - 0.07), w: (c - from) * wide(), h: 0.34, d: 0.14 }); from = -1; } } } }
    let most = 0; for row in rows { most = max(most, row.len()); }
    for c in 0..most { for side in [-1, 1] { let from = -1; for r in 0..=rows.len() { let need = r < rows.len() && is_floor(this.letter(f, r, c)) && this.letter(f, r, c) != "#" && !is_floor(this.letter(f, r, c + side)) && this.letter(f, r, c + side) != "=" && !this.mover_at(f, r, c + side) && !this.runs_at(f, r, c - side); if need && from < 0 { from = r; } if !need && from >= 0 { out.push(#{ show: "rail", kind: "wall", x: this.at_x(c) + side * (half - 0.07), y: y + 0.13, z: at_z((from + r - 1) / 2.0), w: 0.14, h: 0.34, d: (r - from) * wide() }); from = -1; } } } }
    out
}
// With rails of kind 2, there's none where a goo can run straight at the edge, so it has to be slowed down before a corner
fn runs_at(f, r, c) { let s = this.letter(f, r, c); this.maze.rails == 2 && is_floor(s) && s != "#" }
fn mover_at(f, r, c) {
    for m in this.maze.moves ?? [] { if m[0] != f { continue; } let r0 = min(m[1], m[5]); let r1 = max(m[1], m[5]) + m[4]; let c0 = min(m[2], m[6]); let c1 = max(m[2], m[6]) + m[3]; if r >= r0 && r < r1 && c >= c0 && c < c1 { return true; } }
    false
}
fn lay_course() {
    if new_course("maze", this.version) { course("maze", this.version, #{ pull: 22, solids: this.solids, winds: this.winds, kinds: #{ floor: #{ slow: 0.75, bounce: 0.2 }, ferry: #{ slow: 5.0, bounce: 0.0 }, ice: #{ slow: 0.12, bounce: 0.2 }, mud: #{ slow: 4.0, bounce: 0.0 }, wall: #{ slow: 0.5, bounce: 0.35 }, bumper: #{ bounce: 1.1, kick: 6.0 }, arm: #{ bounce: 0.4, slow: 0.5 } } }); }
}

/* ---- Rolling ---- */

fn on_frame(seconds) {
    if demo() { this.demo_frame(seconds); }
    if this.talk_frame(seconds) { return true; }
    this.note_time = max(this.note_time - seconds, 0.0);
    if this.on_map() { return false; }
    if this.phase == "done" { return true; }
    this.time += seconds; this.since += seconds;
    // How far it's tipped: by a finger from where it came down, or by keys. It follows quickly, and never at once
    let want = [0.0, 0.0];
    let some = fingers();
    if demo() { want = this.demo_tip(); }
    else if some.len() > 0 { let f = some[0]; want = [(f.x - f.from_x) / 0.2, (f.y - f.from_y) / 0.2]; }
    else { if held("ArrowLeft") { want[0] -= 1.0; } if held("ArrowRight") { want[0] += 1.0; } if held("ArrowUp") { want[1] -= 1.0; } if held("ArrowDown") { want[1] += 1.0; } }
    let far = distance(0, 0, want[0], want[1]); if far > 1.0 { want[0] /= far; want[1] /= far; }
    let part = min(seconds * 9.0, 1.0);
    for i in 0..2 { this.tip[i] += (want[i] - this.tip[i]) * part; }
    if this.phase == "fall" { this.ball.vy -= 22.0 * seconds; this.ball.y += this.ball.vy * seconds; this.ball.x += this.ball.vx * seconds; this.ball.z += this.ball.vz * seconds; if this.since > 0.55 { this.put_back(); sound("back"); } this.follow(seconds); return true; }
    if this.phase == "out" { this.follow(seconds); if this.since > 1.1 { this.finish(); } return true; }
    if this.pressed { this.open = min(this.open + seconds * 2.2, 1.0); }
    if this.phase == "ready" { if this.since > 0.35 { this.phase = "roll"; } this.follow(seconds); return true; }
    this.went += seconds;
    this.lay_course();
    this.over = min(this.over + seconds, 0.06);
    while this.over >= step() && this.phase == "roll" { this.over -= step(); this.one_step(step()); }
    let left = []; for b in this.bumps { b[2] -= seconds; if b[2] > 0.0 { left.push(b); } } this.bumps = left;
    this.follow(seconds);
    true
}
fn follow(seconds) { let part = min(seconds * 5.0, 1.0); this.view[0] += (this.ball.x - this.view[0]) * part; this.view[2] += (this.ball.z - this.view[2]) * part; if this.phase != "fall" { this.view[1] += (this.ball.y - this.view[1]) * part; } }
fn one_step(dt) {
    let b = this.ball; let was = b.on ?? true; let fell = b.vy;
    b.vx += this.tip[0] * 8.5 * dt; b.vz += this.tip[1] * 8.5 * dt;
    b = roll([b], "maze", this.time - this.over, dt, false, #{ door: this.open })[0];
    let fast = distance(0, 0, b.vx, b.vz); if fast > 9.0 { b.vx *= 9.0 / fast; b.vz *= 9.0 / fast; }
    b.name = "goo"; this.ball = b;
    if b.hit > 1.2 { if b.touch == "bumper" { sound("bumper"); this.bumps.push([b.x, b.z, 0.35]); } else { sound("knock"); } }
    // Which square it's on, and what's there
    let f = this.maze.floors.len() - 1; for i in 0..this.maze.floors.len() { if b.y > at_y(i) - 0.3 { f = i; break; } }
    let r = (b.z / wide()).round().to_int(); let c = (b.x / wide() + this.wide_c).round().to_int();
    let near = distance(b.x, b.z, this.at_x(c), at_z(r)) < 0.72; let low = b.y < at_y(f) + 0.75;
    for i in 0..this.sparks.len() { let s = this.sparks[i]; if !s[3] && s[0] == f && distance(b.x, b.z, this.at_x(s[2]), at_z(s[1])) < 0.75 && low { this.sparks[i][3] = true; sound("spark"); } }
    if near && low {
        switch this.letter(f, r, c) {
            "F" => if this.flag != [f, r, c] { this.flag = [f, r, c]; sound("flag"); this.note = "Flag!"; this.note_time = 1.2; },
            "B" => if !this.pressed { this.pressed = true; sound("door"); this.note = "A door opened"; this.note_time = 1.5; },
            "G" => { this.phase = "out"; this.since = 0.0; this.keep_win(); sound("out"); }
            _ => {}
        }
    }
    if b.y < at_y(this.maze.floors.len() - 1) - 1.6 { this.phase = "fall"; this.since = 0.0; this.falls += 1; sound("fall"); }
}
fn got() { let n = 0; for s in this.sparks { if s[3] { n += 1; } } n }
// Kept as soon as it's there, so nothing pressed on the way out can lose it
fn keep_win() {
    // One star for getting there, one for all its sparks, and one for hardly falling
    this.won = 1 + (if this.got() == this.sparks.len() { 1 } else { 0 }) + if this.falls <= 1 { 1 } else { 0 };
    this.trek_won(this.won);
}
fn finish() {
    this.phase = "done"; sound("win"); fireworks(["star", "hero", "light"], 0.5);
    if this.trek.level == content("mazes").len() { this.tell("end"); }
}

/* ---- Pressing things ---- */

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.phase == "done" { return this.trek_end_spots(); }
    [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map of mazes" }]
}
fn on_spot(id) { if this.talk_spot(id) { return "keep"; } this.trek_spot(id) }
fn on_press(x, y) { !this.talking() && !this.on_map() && this.phase != "done" }
fn on_key(key) {
    if this.talk_key(key) { return true; }
    let act = key == " " || key == "Enter";
    if this.on_map() { if act { return this.trek_spot("play"); } return false; }
    if this.phase == "done" { if act { return this.trek_spot(this.trek_buttons()[0][0]); } if key == "r" { return this.trek_spot("again"); } if key == "Escape" { return this.trek_spot("map"); } return false; }
    if key == "Escape" { return this.trek_spot("map"); }
    if key == "r" { return this.trek_spot("again"); }
    is_steering(key)
}
fn status() { if this.on_map() { "" } else { this.trek_name() + ", " + this.maze.name + ". Sparks: " + this.got() + " of " + this.sparks.len() + ". Falls: " + this.falls } }
fn finished() { false }
fn share() { let n = this.trek_total(); if n > 0 { counted(n, "star") + " in the hanging mazes of Goo Marble!" } else { "" } }

/* ---- Mazes without end ---- */

// Rooms two squares apart, joined into a maze with one way between any two, then a door, sparks, flags, and trouble
fn make(plan) {
    let high = plan.high.round().to_int(); let across = plan.across.round().to_int(); let hard = plan.hard;
    let rows = []; for r in 0..high * 2 - 1 { let row = []; for c in 0..across * 2 - 1 { row.push(" "); } rows.push(row); }
    let from = []; let seen = []; for i in 0..high * across { from.push(-1); seen.push(false); }
    let first = (high - 1) * across + random(across); let stack = [first]; seen[first] = true; let far = []; for i in 0..high * across { far.push(0); }
    while stack.len() > 0 {
        let at = stack[stack.len() - 1]; let r = at / across; let c = at % across; let ways = [];
        for w in [[-1, 0], [1, 0], [0, -1], [0, 1]] { let r2 = r + w[0]; let c2 = c + w[1]; if r2 >= 0 && r2 < high && c2 >= 0 && c2 < across && !seen[r2 * across + c2] { ways.push(r2 * across + c2); } }
        rows[r * 2][c * 2] = ".";
        if ways.len() == 0 { stack.pop(); continue; }
        let next = ways[random(ways.len())]; seen[next] = true; from[next] = at; far[next] = far[at] + 1; stack.push(next);
        rows[r + next / across][c + next % across] = ".";
    }
    // The way out is the furthest room, and the way there
    let last = first; for i in 0..far.len() { if far[i] > far[last] { last = i; } }
    let way = [last]; while way[0] != first { way.insert(0, from[way[0]]); }
    if way.len() < 6 { return (); }
    let room = |i| [i / across * 2, i % across * 2];
    let put = |rows, i, s| { let p = room.call(i); rows[p[0]][p[1]] = s; rows };
    let between = |a, b| [a / across + b / across, a % across + b % across];
    let ends = []; for i in 0..far.len() { let n = 0; for k in 0..from.len() { if from[k] == i { n += 1; } } if n == 0 && i != last && i != first { ends.push(i); } }
    if ends.len() < 2 { return (); }
    ends = shuffled(ends);
    // A door on the way, and its button in a dead end that's reached before it
    let used = [first, last];
    if plan.door {
        let gate = way.len() * 2 / 3; let button = -1;
        for e in ends { let i = e; let ok = true; while i != first { if i == way[gate] { ok = false; break; } i = from[i]; } if ok { button = e; break; } }
        if button >= 0 { let g = between.call(way[gate - 1], way[gate]); rows[g[0]][g[1]] = "D"; rows = put.call(rows, button, "B"); used.push(button); }
    }
    let sparks = 0;
    for e in ends { if sparks < 3 && !used.contains(e) { rows = put.call(rows, e, "*"); used.push(e); sparks += 1; } }
    for i in 0..40 { if sparks >= 3 { break; } let e = random(far.len()); if !used.contains(e) { rows = put.call(rows, e, "*"); used.push(e); sparks += 1; } }
    for k in 1..3 { let i = way[way.len() * k / 3]; if !used.contains(i) { rows = put.call(rows, i, "F"); used.push(i); } }
    // Trouble, more of it later: ice, mud, and bumpers beside the way, never in it
    for r in 0..rows.len() { for c in 0..rows[r].len() { if rows[r][c] == "." && (r + c) % 2 == 1 && random() < 0.1 + hard * 0.25 { rows[r][c] = plan.trouble; } } }
    // Squares with floor on two sides that meet are filled in now and then, so there are corners to cut and walls to lean on
    for r in 0..rows.len() { for c in 0..rows[r].len() { if r % 2 == 1 && c % 2 == 1 { let x = random(); if x < 0.3 - hard * 0.2 { rows[r][c] = "."; } else if x < 0.6 { rows[r][c] = "#"; } else if x < 0.68 { rows[r][c] = "o"; } } } }
    rows = put.call(rows, first, "S"); rows = put.call(rows, last, "G");
    #{ name: pick(content("lost")), land: plan.land, floors: [as_text(rows)], rails: if hard < 0.6 && random() < 0.6 { 2 } else { 0 }, moves: [], arms: [] }
}

/* ---- Drawing ---- */

// The maze keeps still for the rolling, and it's the view that tips around the goo, so the world seems to
fn look_here() {
    let v = this.view; let a = -this.tip[0] * 0.2; let b = 0.93 + this.tip[1] * 0.17;
    let far = 13.6; let up = sin(b) * far; let back = cos(b) * far;
    camera(v[0] - sin(this.tip[0] * 0.2) * up * 0.75, v[1] + up, v[2] + back, v[0], v[1], v[2] - 0.7, 36);
    camera_up(sin(a) * -1.0, 1, 0);
}

fn draw() {
    if this.on_map() { this.draw_sky_map(); this.draw_talk(); return; }
    this.lay_course();
    let l = content("lands")[this.maze.land];
    this.look_here();
    sky(l.sky[0], l.sky[1]); haze(l.sky[1], 20, 42); sunlight(l.sun[0], l.sun[1], l.sun[2], l.sun[3]);
    let name = "maze" + this.version % 2;
    if model(name, this.version) { this.draw_maze(l); end_model(); }
    this.draw_far(l);
    solid_model(name, #{ x: 0, y: 0, z: 0 });
    this.draw_moving(l);
    this.draw_goo();
    this.draw_words();
    if this.phase == "done" { this.draw_trek_end(#{ title: if this.won == 3 { "Splendid!" } else { "You're out!" }, good: true, stars: this.won, goo: "hero", says: if this.got() < this.sparks.len() { "You found " + this.got() + " of 3 sparks" } else if this.falls > 1 { "You fell " + counted(this.falls, "time") + ". Once is fine" } else { "Every spark, and hardly a fall" } }); }
    if demo() && this.phase == "done" { this.draw_demo_plan("light"); }
    this.draw_talk();
}

// What drifts by far below
fn draw_far(l) {
    let low = -this.maze.floors.len() * drop() - 7.0;
    // Islands that hang down there, each with a hill or a tree
    if model("isles " + this.maze.land) {
        for i in 0..11 {
            let x = (luck(i + 60) - 0.5) * 30.0; let z = i * 3.6 - 20.0; let y = -luck(i + 70) * 3.0; let w = 3.2 + luck(i + 80) * 3.0;
            solid_can(#{ x: x, y: y - 1.1, z: z, w: w * 0.62, h: 2.6, top: 1.55, round: 0.2, color: l.side, look: "stone" }); solid_can(#{ x: x + w * 0.05, y: y - 2.7, z: z, w: w * 0.3, h: 2.2, top: 1.9, round: 0.15, color: mix(l.side, "#1a1040", 0.15), look: "stone" });
            solid_can(#{ x: x, y: y + 0.3, z: z, w: w, h: 0.5, round: 0.2, color: mix(l.floor, l.wall, 0.5), look: if this.maze.land == 0 { "grass" } else { "stone" } });
            solid_can(#{ x: x + w * 0.16, y: y + 0.56, z: z - w * 0.12, w: w * 0.5, h: 0.4, round: 0.18, color: mix(l.floor, l.wall, 0.25), look: if this.maze.land == 0 { "grass" } else { "stone" } });
            if i % 2 == 0 { solid_tree(#{ x: x - w * 0.2, y: y + 0.5, z: z + w * 0.12, w: 1.3, h: 1.9, color: mix(l.wall, "#5fbf6a", 0.6), trunk: "#7a5a4a", seed: i + 3 }); }
        }
        end_model();
    }
    solid_model("isles " + this.maze.land, #{ x: 0, y: low - 3.5, z: 0 });
    for i in 0..9 { let x = (luck(i) - 0.5) * 34.0 + wave(0.12, i) * 1.5; let z = (luck(i + 20) - 0.6) * 34.0 + this.view[2]; let big = 2.4 + luck(i + 40) * 3.0; for k in 0..3 { solid_ball(#{ x: x + (k - 1) * big * 0.55, y: low - luck(i + 9) * 5.0 + (k % 2) * 0.3, z: z, w: big, h: big * 0.42, d: big * 0.7, color: fade(mix("#ffffff", l.sky[1], 0.35), 0.8) }); } }
}

fn draw_maze(l) {
    for s in this.solids {
        if s.slide != () || s.spin != () { continue; }
        let map = #{ x: s.x, y: s.y, z: s.z, w: s.w, h: s.h, d: s.d ?? s.w };
        switch s.show {
            "floor" => { map.w -= 0.02; map.d -= 0.02; map.round = 0.1; map.color = l.floor; solid_block(map); map.y -= 0.36; map.h = 0.42; map.w -= 0.24; map.d -= 0.24; map.round = 0.18; map.color = l.side; map.look = "stone"; solid_block(map); }
            "ice" => { map.round = 0.08; map.color = "#8fe4ff"; map.look = "jelly"; solid_block(map); }
            "mud" => { map.round = 0.12; map.color = "#8a5a3c"; solid_block(map); }
            "wall" => { map.w -= 0.06; map.d -= 0.06; map.round = 0.16; map.color = l.wall; solid_block(map); map.y += 0.4; map.h = 0.1; map.w -= 0.3; map.d -= 0.3; map.round = 0.05; map.color = mix(l.wall, "#ffffff", 0.35); solid_block(map); }
            "rail" => { map.round = 0.06; map.color = l.rail; solid_block(map); map.y += map.h / 2.0; map.h = 0.07; map.w += 0.06; map.d += 0.06; map.round = 0.03; map.color = l.trim; solid_block(map); }
            "bumper" => { map.round = 0.1; map.color = "#ff5f9a"; map.remove("d"); solid_can(map); map.y += 0.05; map.h = 0.2; map.w += 0.12; map.color = "#ffffff"; solid_can(map); }
            "hub" => { map.round = 0.1; map.color = l.trim; map.remove("d"); solid_can(map); }
            _ => {}
        }
    }
    // Squares of a slightly different color, so it's plain how far things are, and what's painted on the floor
    for f in 0..this.maze.floors.len() { let rows = this.maze.floors[f]; let y = at_y(f) + 0.004; for r in 0..rows.len() { for c in 0..rows[r].len() {
        let s = rows[r].sub_string(c, 1); let x = this.at_x(c); let z = at_z(r);
        if is_floor(s) && s != "i" && s != "m" && s != "#" { let light = (r + c) % 2 == 0; solid_block(#{ x: x, y: y - 0.02, z: z, w: 1.38, h: 0.05, d: 1.38, round: 0.02, color: if light { mix(l.floor, "#ffffff", 0.3) } else { mix(l.floor, l.wall, 0.16) }, look: "stone" }); }
        if s == "m" { for k in 0..3 { solid_ball(#{ x: x + (luck(r * 9 + c + k) - 0.5) * 0.9, y: y, z: z + (luck(r * 5 + c + k * 7) - 0.5) * 0.9, w: 0.4, h: 0.1, d: 0.34, color: "#a87450" }); } }
        if s == "S" { solid_can(#{ x: x, y: y + 0.01, z: z, w: 1.1, h: 0.03, color: l.trim }); solid_can(#{ x: x, y: y + 0.02, z: z, w: 0.8, h: 0.03, color: "#ffffff" }); }
        let turn = switch s { "^" => 0, ">" => -90, "v" => 180, "<" => 90, _ => () };
        if turn != () { solid_block(#{ x: x, y: y, z: z, w: 1.36, h: 0.02, d: 1.36, round: 0.01, color: mix(l.floor, "#1a1040", 0.35) }); for k in [-0.3, 0.3] { let a = turn * 0.01745; for e in [-1, 1] { let u = e * 0.2; let v = k; solid_block(#{ x: x + cos(a) * u + sin(a) * v, y: y + 0.02, z: z - sin(a) * u + cos(a) * v, w: 0.55, h: 0.03, d: 0.14, turn: turn - e * 40, color: l.trim, look: "glow" }); } } }
    } } }
    // Gardens hang under the floors
    for i in 0..10 { let list = this.maze.floors[0]; let r = (luck(i + 3) * list.len()).to_int(); let c = (luck(i + 31) * 5.0).to_int(); if this.letter(0, r, c) != "." { continue; } let x = this.at_x(c); let z = at_z(r); solid_can(#{ x: x, y: -1.1 - luck(i) * 0.4, z: z, w: 1.1, h: 1.3 + luck(i) * 0.8, top: 6.0 / 5.0, round: 0.1, color: l.side, look: "stone" }); }
}

fn draw_moving(l) {
    for m in course_now("maze", this.time, #{ door: this.open }) {
        let s = this.solids[m.thing]; let map = #{ x: m.x, y: m.y, z: m.z, w: s.w, h: s.h, d: s.d, turn: m.turn };
        switch s.show {
            "mover" => { map.round = 0.12; map.color = l.trim; solid_block(map); for k in [-1, 1] { solid_can(#{ x: m.x + k * s.w * 0.3, y: m.y - 0.35, z: m.z, w: 0.5, h: 0.3, top: 0.4, color: "#ffffff" }); } solid_star(#{ x: m.x, y: m.y + 0.215, z: m.z, w: 0.8, h: 0.8, d: 0.03, tilt: -90, color: "#ffffff" }); }
            "arm" => { map.round = 0.12; map.color = "#ff6f61"; solid_block(map); let a = m.turn * 0.01745; for e in [-1, 1] { solid_ball(#{ x: m.x + cos(a) * e * s.w * 0.5, y: m.y, z: m.z - sin(a) * e * s.w * 0.5, size: 0.42, color: "#ffffff" }); } }
            "door" => if this.open < 0.98 { map.w -= 0.1; map.d -= 0.1; map.round = 0.14; map.color = "#35b5a0"; solid_block(map); solid_goo(#{ name: "door" + m.thing, x: m.x, y: m.y - 0.45, z: m.z + s.d * 0.44, size: 0.9, body: false, loose: 0, color: "#35b5a0", mood: "asleep" }); },
            _ => {}
        }
    }
    for mark in this.marks {
        let s = mark[0]; let f = mark[1]; let r = mark[2]; let c = mark[3]; let x = this.at_x(c); let z = at_z(r); let y = at_y(f);
        switch s {
            "F" => { let on = this.flag == [f, r, c]; solid_can(#{ x: x + 0.52, y: y + 0.75, z: z - 0.52, w: 0.09, h: 1.5, color: "#ffffff" }); solid_block(#{ x: x + 0.25 - if on { 0.0 } else { 0.0 }, y: y + if on { 1.24 } else { 0.5 }, z: z - 0.52, w: 0.5, h: 0.36, d: 0.05, round: 0.02, turn: wave(3.0, r) * 14.0, color: if on { "#2f8bff" } else { "#b8b4cc" } }); solid_can(#{ x: x, y: y + 0.01, z: z, w: 1.05, h: 0.02, color: if on { "#2f8bff" } else { "#d8d4e6" }, look: if on { "glow" } else { "plain" } }); }
            "B" => { solid_can(#{ x: x, y: y + 0.03, z: z, w: 1.0, h: 0.06, round: 0.02, color: "#ffffff" }); solid_can(#{ x: x, y: y + if this.pressed { 0.05 } else { 0.1 }, z: z, w: 0.74, h: 0.12, round: 0.04, color: if this.pressed { "#35b5a0" } else { "#ff5f4f" } }); }
            _ => { for k in 0..3 { let part = (this.time * 0.5 + k / 3.0) % 1.0; solid_can(#{ x: x, y: y + 0.05 + part * 1.7, z: z, w: 1.25 - part * 0.35, h: 0.05, color: fade("#fff08a", (1.0 - part) * 0.8), look: "glow" }); } solid_can(#{ x: x, y: y + 0.02, z: z, w: 1.3, h: 0.04, color: "#ffd84a", look: "glow" }); solid_star(#{ x: x, y: y + 1.5 + wave(1.5, 0) * 0.1, z: z, w: 0.7, h: 0.7, d: 0.2, turn: this.time * 60.0, color: "#ffc83d", look: "glow" }); }
        }
    }
    for s in this.sparks { if !s[3] { let y = at_y(s[0]) + 0.55 + wave(2.0, s[1] + s[2]) * 0.08; solid_star(#{ x: this.at_x(s[2]), y: y, z: at_z(s[1]), w: 0.6, h: 0.6, d: 0.22, turn: this.time * 90.0, color: "#ff8ae0", look: "glow" }); } }
}
fn draw_goo() {
    let b = this.ball; let fast = distance(0, 0, b.vx, b.vz);
    let size = b.size * 1.08; let lift = 0.0;
    if this.phase == "out" { lift = this.since * this.since * 5.0; size *= max(1.0 - this.since * 0.4, 0.4); }
    if this.phase == "ready" { let g = min(this.since / 0.3, 1.0); size *= g; lift = (1.0 - g) * 1.2; }
    let bump = 0.0; for p in this.bumps { bump = sin(p[2] * 20.0) * p[2] * 0.7; }
    if size > 0.05 { solid_goo(#{ name: "hero", x: b.x, y: b.y - 0.42 + lift, z: b.z, w: size * (1.0 + bump), h: size * (1.0 - bump), foot: 0, color: "hero", turn: if fast > 0.5 { atan(b.vx, b.vz) * 57.3 } else { 0 }, tilt: -18, mood: if this.phase == "fall" { "surprised" } else if this.phase == "out" { "joy" } else if fast > 5.5 { "worried" } else { "happy" } }); }
    if this.phase == "out" { for i in 0..6 { let a = i * 1.047 + this.since * 5.0; solid_star(#{ x: b.x + sin(a) * 0.9, y: b.y + this.since * 2.6, z: b.z + cos(a) * 0.9, w: 0.3, h: 0.3, d: 0.1, color: "#ffe27a", look: "glow" }); } }
}
fn draw_words() {
    let h = view_height();
    rect(0.18, 0.03, 0.79, 0.12, 0.05, "shade");
    let title = this.trek_name(); text_left(this.maze.name, 0.22, 0.072, fits(this.maze.name, 0.46, 0.05), "light"); text_left(title, 0.22, 0.119, 0.034, "#d8e4ff");
    for i in 0..this.sparks.len() { sign("star", 0.74 + i * 0.07, 0.04, 0.06, 0.06, if i < this.got() { "#ff8ae0" } else { "#6a6488" }); }
    text(if this.falls == 1 { "1 fall" } else { this.falls + " falls" }, 0.845, 0.125, 0.032, if this.falls > 1 { "#ffb0a0" } else { "light" });
    if this.phase != "done" { draw_map_button(this.spots_map()); }
    if this.note_time > 0.0 { hint(this.note, 0.3); }
    if this.trek.level == 1 && this.went < 3.0 && !this.talking() && this.phase != "done" { hint("Press and slide to tip it", h - 0.3); }
    // Where the finger is, on a small dish that tips the same way
    if this.phase != "done" { let x = 0.5; let y = h - 0.12; ring(x - 0.07, y - 0.07, 0.14, 0.14, 0.01, fade("#ffffff", 0.7)); oval(x - 0.025 + this.tip[0] * 0.045, y - 0.025 + this.tip[1] * 0.045, 0.05, 0.05, "hero"); }
}
fn spots_map() { #{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map of mazes" } }
fn draw_sky_map() {
    let h = view_height(); let l = content("lands")[["meadow", "canyon", "frost", "gloom"][this.trek.page]];
    // The sky you roll in, and an island under each maze
    camera_flat(0, 13, 13, 0, 0, 0, 12);
    sky(l.sky[0], l.sky[1]); sunlight(l.sun[0], l.sun[1], l.sun[2], l.sun[3]);
    let grass = if this.trek.page == 0 { "grass" } else { "stone" }; let name = "stop isle " + this.trek.page;
    if model(name) {
        solid_can(#{ x: 0, y: -0.85, z: 0, w: 1.7, h: 1.3, top: 1.6, round: 0.15, color: l.side, look: "stone" }); solid_can(#{ x: 0.1, y: -1.9, z: 0, w: 0.8, h: 1.2, top: 2.0, round: 0.12, color: mix(l.side, "#1a1040", 0.18), look: "stone" });
        solid_can(#{ x: 0, y: -0.1, z: 0, w: 3.1, h: 0.36, round: 0.16, color: mix(l.floor, l.wall, 0.45), look: grass });
        solid_tree(#{ x: -1.05, y: 0.05, z: -0.75, w: 0.8, h: 1.25, color: mix(l.wall, "#5fbf6a", 0.6), trunk: "#7a5a4a", seed: this.trek.page + 2 });
        solid_ball(#{ x: 1.1, y: 0.12, z: -0.6, size: 0.5, color: l.side, look: "stone" }); solid_ball(#{ x: 0.72, y: 0.1, z: -0.95, size: 0.32, color: l.side, look: "stone" });
        end_model();
    }
    let i = 0;
    for p in this.trek_map().places { let g = on_ground(p[0], p[1] + 0.045, 0); if g != () { solid_model(name, #{ x: g.x, y: wave(0.6, i * 1.7) * 0.05, z: g.z, turn: i * 70 }); } i += 1; }
    if model("map clouds " + this.trek.page) {
        for i in 0..16 {
            let across = if i < 6 { (luck(i + 11) - 0.5) * 12.0 } else { (if i % 2 == 0 { 1 } else { -1 }) * (7.0 + luck(i + 11) * 9.0) };
            let z = (i % 8 - 3.5) * 3.0; let big = 1.8 + luck(i + 40) * 2.0;
            for k in 0..3 { solid_ball(#{ x: across + (k - 1) * big * 0.5, y: (k % 2) * 0.3, z: z, w: big, h: big * 0.45, d: big * 0.7, color: mix("#ffffff", l.sky[1], 0.25) }); }
        }
        end_model();
    }
    solid_model("map clouds " + this.trek.page, #{ x: wave(0.12, 0) * 0.8, y: -5.5, z: 0 });
    this.draw_trek();
}

/* ---- A demo: it goes to the nearest spark, then the button, then the way out ---- */
fn demo_tour() { [3, 5, 14, 10, 8, 13, 9] }
fn demo_frame(seconds) { this.demo_trek(seconds, this.phase == "done"); }
// Where the goo is: [floor, row, column]
fn square_of(b) { let f = this.maze.floors.len() - 1; for i in 0..this.maze.floors.len() { if b.y > at_y(i) - 0.3 { f = i; break; } } [f, (b.z / wide()).round().to_int(), (b.x / wide() + this.wide_c).round().to_int()] }
// The shortest way over one floor to the first of these that it can get to: squares as [row, column]
fn demo_way(at) {
    let f = at[0]; let from = #{}; let line = [[at[1], at[2]]]; from[at[1] + " " + at[2]] = (); let i = 0; let found = #{};
    let left = this.sparks.filter(|s| !s[3] && s[0] == f).map(|s| s[1] + " " + s[2]);
    while i < line.len() {
        let p = line[i]; i += 1; let s = this.letter(f, p[0], p[1]);
        let kind = if left.contains(p[0] + " " + p[1]) { "*" } else if s == "*" || (s == "B" && this.pressed) { "" } else { s };
        if !(kind in found) { found[kind] = p; }
        if s == "=" { continue; }
        for w in [[0, 1], [1, 0], [0, -1], [-1, 0]] {
            let r = p[0] + w[0]; let c = p[1] + w[1]; let to = this.letter(f, r, c);
            if to == " " || to == "#" || to == "o" || (to == "D" && this.open < 1.0) || (r + " " + c) in from { continue; }
            from[r + " " + c] = p; line.push([r, c]);
        }
    }
    let to = found["*"] ?? found["B"] ?? found["G"] ?? found["="];
    let way = []; while to != () { way.insert(0, to); to = from[to[0] + " " + to[1]]; }
    way
}
// How it tips the maze: along the way as far as it's straight, slower before a corner, and against what carries it off
fn demo_tip() {
    if this.phase != "roll" { return [0.0, 0.0]; }
    let b = this.ball; let at = this.square_of(b); let key = "" + at + this.got() + this.pressed + (this.open < 1.0);
    if this.auto.key != key { let way = this.demo_way(at); if way.len() > 0 { this.auto.way = way; this.auto.key = key; } }
    let way = this.auto.way;
    if way == () { return [0.0, 0.0]; }
    let k = min(1, way.len() - 1);
    let off = if way.len() > 1 && way[1][0] == way[0][0] { abs(b.z - at_z(way[0][0])) } else { abs(b.x - this.at_x(way[0][1])) };
    // (Into the lane first)
    if off > 0.3 && way.len() > 1 { k = 0; } else { while k > 0 && k + 1 < way.len() && way[k + 1][0] - way[k][0] == way[k][0] - way[k - 1][0] && way[k + 1][1] - way[k][1] == way[k][1] - way[k - 1][1] { k += 1; } }
    let x = this.at_x(way[k][1]) - b.x; let z = at_z(way[k][0]) - b.z; let far = max(distance(0, 0, x, z), 0.001);
    let slick = this.letter(at[0], at[1], at[2]) == "i";
    let fast = min(sqrt(far) * if slick { 1.5 } else { 2.2 }, if slick { 2.6 } else { 4.2 });
    [(x / far * fast - b.vx) * 0.55, (z / far * fast - b.vz) * 0.55]
}
