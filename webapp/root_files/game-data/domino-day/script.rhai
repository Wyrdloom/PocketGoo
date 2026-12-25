// Domino Day. Lines of dominoes are drawn over a floor of squares with a finger, stand up behind it one by one, and fall for
// real once the first is pushed (`tumble`). Rooms have something to reach; in free rooms anything can be built and sent as a link.
//
// The floor is rows of letters: 0 to 6 is how high a square is, in steps of a quarter, # is a wall, and ~ a pool, where nothing stands.
// `things` stand on squares: [kind, column, row, way], with the ways 0 up, 1 right, 2 down, 3 left.
// A line is #{ p, x, z, h, s }: its paint, the place of its first domino in hundredths, which way that looks in degrees, and a
// letter for each domino: how far it turns from the one before it, in steps of 2 degrees, and whether it's a big one. Where each
// one stands follows from these and the floor (`walk`), which keeps a line short to save and to send.
// `at` has every domino: [x, z, degrees, how high, big, line].

fn theme() { #{ button: "#7a3ff0", good: "#1f9a5a", star: "#ffc83d", path: "#e9e2ff", shade: "#241a4acc", closed: "#8a82b8" } }
fn journey() { let pages = []; for l in content("lands") { pages.push(l.name); } #{ pages: pages, each: 8, called: "Room", wild: "Extra room", more: "More rooms", back: "Back" } }
fn trek_names(page) { content("rooms").extract(page * 8, 8).map(|r| r.name) }

fn is_goal(k) { k == 1 || (k > 4 && k < 8) }
fn rise_of() { 0.25 }
fn size_of(big) { if big == 1 { 1.6 } else { 1.0 } }
// The most dominoes in a room of one's own
fn most_free() { 240 }
fn slots() { 6 }
fn wide_free() { 10 }
fn deep_free() { 13 }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), mode: "home", rooms: ["", "", "", "", "", ""], at_slot: 0, told: [], talk: [], said: 0, quiet: 0.0, note: "", note_time: 0.0,
        rows: [], hs: [], things: [], lines: [], at: [], mark: 1, ground: 1, wide: 9, deep: 9, land: 0, name: "", says: "", most: 0, bigs: 0, way: [], hints: 0,
        tool: 0, shelf: 0, paint: 0, turn: 0, stroke: (), press: (), pen: [4.5, 4.5], pen_down: false, keys: false, touched: [], trail: [], trail_from: (), stuck: (), pinch: (), zoom: 1.0, eye: (), ride: true,
        run: (), time: 0.0, won: 0, tries: 0, stopped: (), code: "", record: 0, luck: 1
    };
    game.show_home();
    game
}
fn show_home() {
    this.run = (); this.trek.screen = "home"; this.mode = "home"; this.name = ""; this.stopped = ();
    this.set_plan(unfold(content("show")) ?? blank_plan(0));
    this.zoom = 1.0; this.eye = ();
}

/* ---- The floor ---- */

// Works out the numbers of the floor from its rows
fn new_ground() {
    let all = [];
    for row in this.rows { let line = []; for i in 0..row.len() { line.push("0123456#~".index_of(row.sub_string(i, 1))); } all.push(line); }
    this.hs = all; this.deep = all.len(); this.wide = all[0].len();
    this.ground = this.count_mark(this.ground);
}
fn count_mark(n) { (n + 1) % 1000000 }
fn high_at(c, r) { if c < 0 || r < 0 || r >= this.hs.len() || c >= this.hs[0].len() { 9 } else { this.hs[r][c] } }
// How high the floor is there, in the scene
fn top_at(c, r) { let h = this.high_at(c, r); if h > 6 { 0.0 } else { h * rise_of() } }

// The height a domino would stand at, or -1 where it can't: past the edge, over a pool or a step's edge, or by a thing
fn stand(x, z, turn, big) {
    let a = turn * 0.0174533; let s = size_of(big); let sn = sin(a); let cs = cos(a);
    let ax = cs * 0.25 * s; let az = -sn * 0.25 * s; let bx = sn * 0.08 * s; let bz = cs * 0.08 * s;
    let y = this.hs.level_under(x, z, [ax, az], [bx, bz]);
    if y > 6 || y < 0 { return -1; }
    for t in this.things { if t[0] != 2 && distance(x, z, t[1] + 0.5, t[2] + 0.5) < 0.34 + 0.25 * s { return -1; } }
    y
}
// Where the domino after `q` stands when the line turns by so much: a step on, or a little further when that's on an edge. ()
// when there's nowhere it could be reached from there
fn next_of(q, turn, big) {
    let a = (q[2] + turn / 2.0) * 0.0174533; let dx = sin(a); let dz = cos(a);
    let first = if q[4] == 1 { if big == 1 { 0.7 } else { 0.62 } } else if big == 1 { 0.56 } else { 0.42 };
    // (A big one goes as close to a pool as it can, so it reaches over)
    let edge = big == 1 && this.high_at((q[0] + dx * 1.4).floor().to_int(), (q[1] + dz * 1.4).floor().to_int()) == 8;
    let most = if q[4] == 1 { 1.5 } else if big == 1 { if edge { 0.75 } else { 0.9 } } else { 0.92 };
    let found = ();
    let far = first;
    while far <= most {
        let x = q[0] + dx * far; let z = q[1] + dz * far;
        let y = this.stand(x, z, q[2] + turn, big);
        if y >= 0 && abs(y - q[3]) < 2 { found = [x, z, (q[2] + turn + 360) % 360, y, big, q[5]]; if !edge { return found; } }
        far += 0.06;
    }
    found
}
// Whether no other domino is in its way
fn is_free(p) {
    let a = p[2] * 0.0174533;
    for q in this.at {
        let dx = p[0] - q[0]; let dz = p[1] - q[1];
        if abs(dx) > 1.0 || abs(dz) > 1.0 { continue; }
        let m = (size_of(p[4]) + size_of(q[4])) / 2.0;
        let b = q[2] * 0.0174533;
        if abs(dx * sin(b) + dz * cos(b)) < 0.21 * m && abs(dx * cos(b) - dz * sin(b)) < 0.5 * m { return false; }
        if abs(dx * sin(a) + dz * cos(a)) < 0.21 * m && abs(dx * cos(a) - dz * sin(a)) < 0.5 * m { return false; }
    }
    true
}

/* ---- Lines ---- */

// (A room's own way is laid without a word)
fn tell_no(words) { if this.mode != "try" { this.say_no(words); } }
fn letters() { "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_" }
fn letter_of(turn, big) { letters().sub_string(turn / 2 + 15 + big * 31, 1) }
// Puts up all of a line, or as much of it as can stand
fn walk(n) {
    let l = this.lines[n];
    let all = letters();
    let q = [l.x / 100.0, l.z / 100.0, l.h, 0, all.index_of(l.s.sub_string(0, 1)) / 31, n];
    let y = this.stand(q[0], q[1], q[2], q[4]);
    if y < 0 { this.lines[n].s = ""; return; }
    q[3] = y;
    this.at.push(q);
    for i in 1..l.s.len() {
        let v = all.index_of(l.s.sub_string(i, 1));
        q = this.next_of(q, (v % 31 - 15) * 2, v / 31);
        if q == () { this.lines[n].s = l.s.sub_string(0, i); return; }
        this.at.push(q);
    }
}
fn walk_all() {
    this.at = [];
    let i = 0;
    while i < this.lines.len() { this.walk(i); if this.lines[i].s == "" { this.lines.remove(i); } else { i += 1; } }
    this.changed();
}
fn changed() {
    this.mark = this.count_mark(this.mark); this.stopped = ();
    if this.mode == "free" || this.mode == "show" { this.code = this.fold(); }
    if this.mode == "free" { this.rooms[this.at_slot] = this.code; }
}
fn new_line(x, z, turn, big) {
    let t = ((turn / 2.0).round().to_int() * 2 + 720) % 360;
    let l = #{ p: this.paint, x: (x * 100.0).round().to_int(), z: (z * 100.0).round().to_int(), h: t, s: letter_of(0, big) };
    let y = this.stand(l.x / 100.0, l.z / 100.0, t, big);
    if y < 0 { return false; }
    let q = [l.x / 100.0, l.z / 100.0, t, y, big, this.lines.len()];
    if !this.is_free(q) { return false; }
    this.lines.push(l); this.at.push(q);
    true
}
// A line that starts at a place and goes toward another. By the middle of a line it splits off from that: its first domino then
// stands just beside the next one there, where the falling ones reach it
fn start_line(x, z, tx, tz, big) {
    let best = 0.62; let on = -1;
    for i in 0..this.at.len() { let far = distance(x, z, this.at[i][0], this.at[i][1]); if far < best { best = far; on = i; } }
    if on >= 0 {
        let q = this.at[on]; let a = q[2] * 0.0174533; let s = size_of(q[4]); let sn = sin(a); let cs = cos(a);
        let first = if (tx - q[0]) * cs - (tz - q[1]) * sn > 0.0 { 1 } else { -1 };
        for side in [first, -first] { for ahead in [0.42, 0.55, 0.3] {
            let wide = (0.27 * s + 0.27 * size_of(big)) * side;
            if this.new_line(q[0] + sn * ahead * s + cs * wide, q[1] + cs * ahead * s - sn * wide, q[2] + 40 * side, big) { return true; }
        } }
    }
    this.new_line(x, z, atan(tx - x, tz - z) * 57.29578, big)
}
// The place in `at` of a line's last domino
fn last_of(n) { let i = this.at.len() - 1; while i >= 0 { if this.at[i][5] == n { return i; } i -= 1; } -1 }
fn bigs_used() { let n = 0; for q in this.at { n += q[4]; } n }
fn room_left() { (if this.mode == "room" { this.most } else { most_free() }) - this.at.len() }

// A line goes on along where the finger went, one domino at a time. It looks a little ahead on that trail, so it comes round
// corners in one smooth turn, and does the last bit once the finger is `done`. Gives how many were put up
fn lay_on(n, x, z, done) {
    let from = if this.trail.len() > 0 { this.trail[this.trail.len() - 1] } else { this.trail_from }; let many = 1;
    if from != () { many = limit((distance(from[0], from[1], x, z) / 0.2).ceiling().to_int(), 1, 60); }
    if many == 1 { this.trail.push([x, z]); } else { for i in 1..=many { this.trail.push([from[0] + (x - from[0]) * i / many, from[1] + (z - from[1]) * i / many]); } }
    let added = 0; let big = if this.tool == 1 { 1 } else { 0 };
    let i = this.last_of(n);
    while added < 30 && i >= 0 {
        let q = this.at[i]; let ahead = if q[4] + big > 0 { 1.1 } else { 0.8 };
        while this.trail.len() > 1 && distance(this.trail[0][0], this.trail[0][1], q[0], q[1]) < ahead { this.trail.remove(0); }
        let to = this.trail[0]; let far = distance(to[0], to[1], q[0], q[1]);
        if far < (if !done { ahead } else if q[4] + big > 0 { 0.58 } else { 0.4 }) { break; }
        if this.room_left() < 1 { this.tell_no("That's every domino in the box."); this.trail = [[x, z]]; break; }
        if !this.step_on(n, i, to, far, big) {
            this.trail = [[x, z]];
            let on = this.back_up(n, [x, z], big);
            if on == 0 { break; }
            added += on;
        } else { added += 1; }
        i = this.last_of(n);
    }
    this.trail_from = [x, z];
    if added > 0 { this.changed(); if this.mode != "try" { sound("set" + this.lines[n].s.len() % 5); } }
    added
}
// A corner that was too tight: the last few are taken up again, and it turns there sooner, when that gets it closer. Gives how many
// it put up
fn back_up(n, to, big) {
    let i = this.last_of(n); let q = this.at[i]; let far = distance(to[0], to[1], q[0], q[1]); let s = this.lines[n].s;
    if far < 0.6 || q[4] == 1 || (this.stuck != () && distance(this.stuck[0], this.stuck[1], to[0], to[1]) < 0.3) { return 0; }
    this.stuck = to;
    for back in 1..5 {
        if s.len() <= back + 1 || this.at[i - back][4] == 1 { break; }
        let gone = this.at.extract(i - back + 1, back);
        for k in 0..back { this.at.remove(i - back + 1); }
        this.lines[n].s = s.sub_string(0, s.len() - back);
        let on = i - back; let added = 0;
        while added < back + 3 && this.room_left() > 0 {
            let p = this.at[on]; let left = distance(to[0], to[1], p[0], p[1]);
            if left < 0.45 || !this.step_on(n, on, to, left, big) { break; }
            on = this.last_of(n); added += 1;
        }
        let p = this.at[on];
        if distance(to[0], to[1], p[0], p[1]) < far - 0.35 { return max(added, 1); }
        while on > i - back { this.at.remove(on); on -= 1; }
        for k in 0..back { this.at.insert(i - back + 1 + k, gone[k]); }
        this.lines[n].s = s;
    }
    0
}
// One more toward a place. Gives false when nothing could stand
fn step_on(n, i, to, far, big) {
    let q = this.at[i];
    let off = atan(to[0] - q[0], to[1] - q[1]) * 57.29578 - q[2];
    while off > 180.0 { off -= 360.0; } while off < -180.0 { off += 360.0; }
    // (It never curls back to where the finger was lifted)
    if abs(off) > (if far < 0.8 { 70.0 } else { 115.0 }) { return false; }
    // (The turn of an arc that leads there)
    let turn = limit((off * min(0.84 / far, 1.0) / 2.0).round().to_int(), -15, 15) * 2;
    // (Or a little more to one side, where that one can't stand)
    for by in [0, -turn, -turn / 4 * 2, 8, -8, 16, -16, 24, -24] {
        let t = limit(turn + by, -30, 30);
        let p = this.next_of(q, t, big);
        if p == () { if big == 0 && abs(by) < 8 && this.leap(n, i, t) { return true; } continue; }
        if distance(to[0], to[1], p[0], p[1]) > far + 0.02 || !this.is_free(p) { continue; }
        this.at.insert(i + 1, p); this.lines[n].s += letter_of(t, big);
        return true;
    }
    false
}
// Over a pool, a big one stands at the edge and reaches the other side, while there are any.
fn leap(n, i, turn) {
    let q = this.at[i];
    if q[4] == 1 { return false; }
    let ahead = false; let a = (q[2] + turn) * 0.0174533;
    for k in 1..4 { if this.high_at((q[0] + sin(a) * k * 0.45).floor().to_int(), (q[1] + cos(a) * k * 0.45).floor().to_int()) == 8 { ahead = true; } }
    if !ahead { return false; }
    if this.mode == "room" && this.bigs_used() >= this.bigs { if this.bigs > 0 { this.tell_no("No big ones left to reach over."); } else { this.tell_no("That's too far for a domino."); } return false; }
    let s = this.lines[n].s;
    // (Where it fits: in the last one's place, or in that of the last two. It may turn a little further than that did, to look straight over)
    for back in [1, 2] {
        if s.len() <= back { break; }
        let was = this.at[i - back]; let gone = this.at.extract(i - back + 1, back); let old = 0;
        for k in 0..back { old += (letters().index_of(s.sub_string(s.len() - 1 - k, 1)) % 31 - 15) * 2; }
        for k in 0..back { this.at.remove(i - back + 1); }
        for more in [turn, turn / 4 * 2, 0] {
            let t = limit(old + more, -30, 30);
            let b = this.next_of(was, t, 1);
            if b == () { continue; }
            for on in [0, 6, -6, 12, -12] {
                let p = this.next_of(b, on, 0);
                if p == () || distance(p[0], p[1], b[0], b[1]) < 1.0 { continue; }
                if this.is_free(b) && this.is_free(p) {
                    this.at.insert(i - back + 1, b); this.at.insert(i - back + 2, p);
                    this.lines[n].s = s.sub_string(0, s.len() - back) + letter_of(t, 1) + letter_of(on, 0);
                    if this.mode != "try" { sound("big"); }
                    return true;
                }
            }
        }
        for k in 0..back { this.at.insert(i - back + 1 + k, gone[k]); }
    }
    false
}
fn is_fixed(i) { this.mode == "room" && i == 0 }
// Takes one away. What came after it is a line of its own then
fn take(i) {
    if this.is_fixed(i) { return false; }
    let q = this.at[i]; let n = q[5]; let k = i;
    while k > 0 && this.at[k - 1][5] == n { k -= 1; }
    k = i - k;
    let s = this.lines[n].s;
    if k + 1 < s.len() {
        let p = this.at[i + 1];
        let l = #{ p: this.lines[n].p, x: (p[0] * 100.0).round().to_int(), z: (p[1] * 100.0).round().to_int(), h: p[2], s: letter_of(0, p[4]) + s.sub_string(k + 2) };
        this.lines.insert(n + 1, l);
    }
    if k == 0 { this.lines.remove(n); } else { this.lines[n].s = s.sub_string(0, k); }
    this.walk_all();
    true
}
fn rub_out(x, z) {
    let did = false;
    for turn in 0..6 {
        let best = 0.42; let on = -1;
        for i in 0..this.at.len() { let far = distance(x, z, this.at[i][0], this.at[i][1]); if far < best && !this.is_fixed(i) { best = far; on = i; } }
        if on < 0 || !this.take(on) { break; }
        did = true;
    }
    if !did && this.mode == "free" {
        let t = this.thing_at(x.floor().to_int(), z.floor().to_int());
        if t >= 0 { this.things.remove(t); this.walk_all(); this.ground = this.count_mark(this.ground); did = true; }
    }
    if did { sound("off"); }
    did
}
fn thing_at(c, r) { for i in 0..this.things.len() { if this.things[i][1] == c && this.things[i][2] == r { return i; } } -1 }
fn say_no(words) { if this.note != words || this.note_time <= 0.0 { sound("no"); this.say_so(words); } }

/* ---- Rooms, their codes, and links ---- */
// A code has only letters, digits, - and _: a D, the land, the floor (each letter up to seven squares alike), the things, and the
// lines. Nobody's name or words are in it.

fn fold() {
    let all = letters();
    let code = "D" + all.sub_string(this.land, 1);
    let kind = -1; let many = 0;
    for row in this.hs { for h in row {
        if h == kind && many < 7 { many += 1; } else { if many > 0 { code += all.sub_string(kind * 7 + many - 1, 1); } kind = h; many = 1; }
    } }
    code += all.sub_string(kind * 7 + many - 1, 1) + all.sub_string(this.things.len(), 1);
    for t in this.things { let n = (t[2] * this.wide + t[1]) * 4 + t[3]; code += all.sub_string(t[0], 1) + all.sub_string(n / 64, 1) + all.sub_string(n % 64, 1); }
    for l in this.lines { for n in [l.s.len() * 8 + l.p, l.x, l.z, l.h] { code += all.sub_string(n / 64, 1) + all.sub_string(n % 64, 1); } code += l.s; }
    code
}
// What a code stands for, or () when it makes no sense
fn unfold(code) {
    let all = letters();
    if code.len() < 8 || code.sub_string(0, 1) != "D" { return (); }
    let v = []; for i in 0..code.len() { v.push(all.index_of(code.sub_string(i, 1))); }
    let names = "0123456#~"; let flat = ""; let i = 2;
    let size = wide_free() * deep_free();
    while flat.len() < size { if i >= v.len() || v[i] > 62 { return (); } for k in 0..v[i] % 7 + 1 { flat += names.sub_string(v[i] / 7, 1); } i += 1; }
    if flat.len() != size || i >= v.len() { return (); }
    let plan = #{ land: v[1] % 4, rows: [], things: [], lines: [] };
    for r in 0..deep_free() { plan.rows.push(flat.sub_string(r * wide_free(), wide_free())); }
    let many = v[i]; i += 1;
    if many > 40 || i + many * 3 > v.len() { return (); }
    let used = [];
    for k in 0..many {
        let n = v[i + 1] * 64 + v[i + 2]; let c = n / 4;
        if v[i] > 8 || v[i] == 2 || c >= size || used.contains(c) || "#~".contains(flat.sub_string(c, 1)) { return (); }
        used.push(c); plan.things.push([v[i], c % wide_free(), c / wide_free(), n % 4]); i += 3;
    }
    let total = 0;
    while i < v.len() {
        if i + 8 > v.len() { return (); }
        let n = v[i] * 64 + v[i + 1]; let long = n / 8; total += long;
        let l = #{ p: n % 8, x: v[i + 2] * 64 + v[i + 3], z: v[i + 4] * 64 + v[i + 5], h: v[i + 6] * 64 + v[i + 7], s: "" };
        i += 8;
        if long < 1 || i + long > v.len() || total > most_free() || l.p >= paints() || l.h > 359 { return (); }
        for k in 0..long { if v[i + k] > 61 { return (); } }
        l.s = code.sub_string(i, long); i += long;
        plan.lines.push(l);
    }
    plan
}
fn set_plan(plan) {
    this.land = plan.land; this.rows = plan.rows; this.things = plan.things; this.lines = plan.lines; this.run = (); this.stroke = (); this.press = (); this.pen_down = false; this.touched = [];
    this.new_ground(); this.walk_all(); this.zoom = 1.0; this.eye = (); this.hints = 0; this.tool = 0; this.pen = [this.wide / 2.0, this.deep / 2.0];
}
fn blank_plan(land) {
    let rows = []; for r in 0..deep_free() { rows.push("0000000000"); }
    #{ land: land, rows: rows, things: [[0, 4, 11, 0]], lines: [] }
}
fn link() { if this.trek.screen == "play" && (this.mode == "free" || this.mode == "show") && this.at.len() > 1 { this.code } else { "" } }
fn open_link(code) {
    let plan = unfold(code);
    if plan == () { this.say_so("That room couldn't be read."); return "keep"; }
    this.talk = []; this.mode = "show"; this.trek.screen = "play"; this.name = "A room for you"; this.says = "";
    this.set_plan(plan); this.push_off();
    "fresh"
}
fn open_slot(n) {
    this.at_slot = n; this.mode = "free"; this.trek.screen = "play"; this.name = "Room " + (n + 1); this.says = "";
    this.set_plan(unfold(this.rooms[n]) ?? blank_plan(n % 4));
    this.shelf = 0;
    this.tell("build");
}
fn free_slot() { for i in 0..slots() { if this.rooms[i] == "" { return i; } } -1 }

fn room_plan(n) {
    if n == 0 { return make_level(12, today()); }
    if n > trek_last() { return make_level(n - trek_last()); }
    let r = content("rooms")[n - 1];
    r.land = (n - 1) / 8;
    r
}
fn begin(n) {
    let r = this.room_plan(n);
    this.mode = "room"; this.name = r.name; this.says = r.says; this.paint = 0; this.won = 0; this.tries = 0;
    this.set_room(r);
    if n > 0 && n <= trek_last() && n % 8 == 1 { this.tell("land" + (n - 1) / 8); }
    if n == 28 { this.tell("machines"); }
}
fn set_room(r) {
    this.paint = 0; this.most = 999; this.bigs = 99;
    this.set_plan(#{ land: r.land, rows: r.rows, things: r.things, lines: [] });
    let g = r.things[0]; let way = [2, 1, 0, 3][g[3]] * 90;
    let a = way * 0.0174533;
    this.new_line(g[1] + 0.5 + sin(a) * 0.64, g[2] + 0.5 + cos(a) * 0.64, way, 0);
    this.way = r.way;
    // The box has as many as the way through takes, and a few more
    let first = this.lines;
    let mode = this.mode; this.mode = "try";
    this.lay_way(9999);
    this.mode = mode; this.need = this.at.len();
    let bigs = this.bigs_used();
    this.lines = first; this.most = this.need + (r.spare ?? (this.need / 7 + 3)); this.bigs = bigs;
    this.walk_all();
    this.pen = [this.at[0][0], this.at[0][1]];
}
// Draws a room's own way with a finger that never slips: each list is one line, through the middles of squares
fn lay_way(most) {
    let left = most;
    for i in 0..this.way.len() {
        let w = this.way[i]; let n = 0;
        if i > 0 {
            let to = w[1]; let from = w[0];
            n = this.lines.len();
            if !this.start_line(from[0], from[1], to[0], to[1], 0) { return; }
        }
        let p = w[0]; this.stuck = (); this.trail = []; this.trail_from = p;
        for to in w {
            this.lay_on(n, to[0], to[1], false);
            p = to; left -= 1;
            if left < 1 { return; }
        }
        this.lay_on(n, p[0], p[1], true);
    }
}

/* ---- Made rooms ---- */

// Tries random floors, and keeps one with a way through both stars to the end that never comes close to itself
fn make(plan) {
    let wide = 8 + (plan.hard * 2.4).to_int(); let deep = if plan.river { 12 } else { 10 + (plan.hard * 2.4).to_int() };
    let hs = table(deep, wide, 0); let left = random(2) == 0;
    // Terraces, each ring a step higher than the last
    for n in 0..plan.hills.to_int() {
        let w = 3 + random(3); let d = 3 + random(3); let c = random(wide - w + 1); let r = 1 + random(deep - d - 3);
        for ring in 0..2 { if w - ring * 2 > 0 && d - ring * 2 > 0 && (ring == 0 || (w > 4 && d > 4)) { for y in r + ring..r + d - ring { for x in c + ring..c + w - ring { hs[y][x] = ring + 1; } } } }
    }
    for n in 0..plan.walls.to_int() {
        let long = 2 + random(3); let c = random(wide); let r = 1 + random(deep - 4); let flat = random(3) > 0;
        for i in 0..long { let x = if flat { c + i } else { c }; let y = if flat { r } else { r + i }; if x < wide && y < deep - 2 { hs[y][x] = 7; } }
    }
    let river = -1; let ford = 0;
    if plan.river {
        river = 5 + random(2); ford = if left { wide - 2 - random(2) } else { 1 + random(2) };
        for x in 0..wide { hs[river][x] = 8; for y in [river - 1, river + 1, river - 2, river + 2] { if abs(x - ford) < 2 || hs[y][x] == 7 { hs[y][x] = 0; } } }
        for y in [river - 2, river - 1, river + 1, river + 2] { for x in 0..wide { if hs[y][x] < 7 { hs[y][x] = 0; } } }
    }
    let used = table(deep, wide, 0);
    for y in 0..deep { for x in 0..wide { if hs[y][x] > 6 { used[y][x] = 1; } } }
    if river >= 0 { used[river][ford] = 0; for y in [river - 2, river - 1, river + 1, river + 2] { for x in [ford - 1, ford + 1] { used[y][x] = 1; } } }
    let gx = if river < 0 { 1 + random(wide - 2) } else if left { random(2) } else { wide - 1 - random(2) }; let gy = deep - 1;
    for y in gy - 2..gy + 1 { hs[y][gx] = 0; used[y][gx] = 0; }
    used[gy][gx] = 1;
    let things = [[0, gx, gy, 0]];
    let here = [gy - 1, gx]; let way = [[gx + 0.5, gy - 0.5]];
    let marks = [];
    for i in 0..3 {
        // (Both stars and the end lie further and further on)
        let part = [0.66, 0.36, 0.08][i]; let to = (); let steps = [];
        for t in 0..16 {
            let y = limit((deep * part).to_int() + random(3) - 1, 0, deep - 4); let x = if i == 2 { random(wide) } else if (here[1] < wide / 2) == (random(4) > 0) { wide - 1 - random(2) } else { random(2) };
            // (With a river, a star on the way to the ford, then one on the other bank)
            if river >= 0 { if i == 0 { y = river + 2 + random(deep - river - 4); x = 2 + random(wide - 4); } else if i == 1 { y = river - 2 - random(2); x = if left { random(3) } else { wide - 1 - random(3) }; } else { y = random(2); } }
            if used[y][x] != 0 { continue; }
            steps = route(used, here, [y, x]);
            if steps.len() > 2 { to = [y, x]; break; }
        }
        if to == () { return; }
        // (Nothing climbs more than a step at a time)
        for k in 1..steps.len() { if abs(hs[steps[k][0]][steps[k][1]] - hs[steps[k - 1][0]][steps[k - 1][1]]) > 1 && hs[steps[k][0]][steps[k][1]] != 8 && hs[steps[k - 1][0]][steps[k - 1][1]] != 8 { return; } }
        let from = here;
        for k in 0..steps.len() {
            let s = steps[k];
            let next = if k + 1 < steps.len() { steps[k + 1] } else { () };
            if next == () || k == 0 || next[0] - s[0] != s[0] - from[0] || next[1] - s[1] != s[1] - from[1] { if k > 0 || i > 0 { way.push([s[1] + 0.5, s[0] + 0.5]); } }
            from = s;
        }
        // What it passed is taken, with the squares beside it, but for where it goes on
        for s in steps { for y in s[0] - 1..s[0] + 2 { for x in s[1] - 1..s[1] + 2 { if y >= 0 && x >= 0 && y < deep && x < wide && abs(y - to[0]) + abs(x - to[1]) > 1 { used[y][x] = 1; } } } }
        let last = steps[steps.len() - 2];
        used[last[0]][last[1]] = 1; used[to[0]][to[1]] = 1;
        for y in 0..deep { for x in 0..wide { if abs(y - last[0]) + abs(x - last[1]) == 1 && [y, x] != to && abs(y - to[0]) + abs(x - to[1]) > 1 { used[y][x] = 1; } } }
        if i < 2 { marks.push([2, to[1], to[0], 0]); } else { things.push([[1, 5, 6, 7][random(4)], to[1], to[0], 0]); way.pop(); way.push([last[1] + 0.5, last[0] + 0.5]); }
        here = to;
    }
    things.append(marks);
    let rows = []; for y in 0..deep { let row = ""; for x in 0..wide { row += "0123456#~".sub_string(hs[y][x], 1); } rows.push(row); }
    let made = #{ name: pick(["Tippy", "Clickety", "Tumbledown", "Wibbly", "Topsy", "Teetering", "Rumbling", "Rattling", "Wavy", "Curly"]) + " " + pick(["Room", "Corner", "Hall", "Parlor", "Landing", "Attic", "Gallery", "Nook", "Balcony", "Studio"]), says: "Both stars, then the end!", land: ["play", "glass", "garden", "night"].index_of(plan.land), rows: rows, things: things, way: [way] };
    // Laid twice, a little differently, to be sure that a line gets there past both stars without a steady hand
    let goal = things[1];
    for off in [0.0, 0.09] {
        let r = #{ hs: hs, rows: rows, things: things, lines: [], at: [], mark: 1, ground: 1, mode: "try", tool: 0, paint: 0, most: 999, bigs: 99, stopped: (), note: "", note_time: 0.0, trail: [], trail_from: (), stuck: () };
        r.new_ground();
        r.new_line(gx + 0.5, gy - 0.14, 180, 0);
        r.way = [way.map(|p| [p[0] + off, p[1] - off])]; r.lay_way(9999);
        if r.bigs_used() != (if river < 0 { 0 } else { 1 }) || r.at.len() > 118 { return; }
        for m in marks { let near = false; for q in r.at { if distance(q[0], q[1], m[1] + 0.5, m[2] + 0.5) < 0.62 { near = true; } } if !near { return; } }
        let q = r.at[r.at.len() - 1]; let a = q[2] * 0.0174533;
        if distance(q[0] + sin(a) * 0.4, q[1] + cos(a) * 0.4, goal[1] + 0.5, goal[2] + 0.5) > 1.05 { return; }
    }
    made
}

/* ---- A run ---- */
// It goes on in even steps, so a room falls the same way on every device. Only what moves, and what's near that, is in `live`,
// the list for `tumble`. `st` says of each domino whether it stands (0), is in that list (1), or has come to rest (2), when
// `lie` has how. What happens is noted in `heard`, to show and sound.

fn push_off() {
    if this.pen_down || this.press != () { this.lift(); }
    if this.at.len() == 0 { this.say_no("Draw a line of dominoes first."); return; }
    let near = #{};
    for i in 0..this.at.len() { let key = "" + this.at[i][0].floor().to_int() + "," + this.at[i][1].floor().to_int(); if near[key] == () { near[key] = []; } near[key].push(i); }
    let zero = []; let none = []; for q in this.at { zero.push(0); none.push(()); }
    let hits = []; for t in this.things { hits.push(-1.0); }
    let ver = []; for i in 0..=this.at.len() / 12 { ver.push(0); }
    let run = #{ at: this.at, things: this.things, near: near, st: zero, lie: none, ver: ver, live: [], hits: hits, wait: [], time: 0.0, debt: 0.0, turn: 0, fell: 0, heard: [], front: [this.at[0][0], this.at[0][1], 0.0, this.at[0][2]], calm: 0.0, won: false, stars: 0, solids: this.solid_list(), tops: this.things.map(|t| 0.0), balls: 0 };
    for i in 0..this.things.len() { run.tops[i] = this.top_at(this.things[i][1], this.things[i][2]); }
    let any = false;
    for i in 0..this.things.len() { if this.things[i][0] == 0 { run.wait.push([0.42, "goo", i]); any = true; } }
    if !any { run.wait.push([0.2, "first", 0]); }
    this.run = run; this.stroke = (); this.press = (); this.pen_down = false; this.stopped = (); this.zoom = 1.0;
    if this.trek.screen != "home" { sound("start"); }
}
// What dominoes fall against: walls, steps, and things, in as few boxes as it takes
fn solid_list() {
    let all = []; let w = this.wide * 1.0; let d = this.deep * 1.0;
    for s in [[w / 2.0, -0.25, w + 1.0, 0.5], [w / 2.0, d + 0.25, w + 1.0, 0.5], [-0.25, d / 2.0, 0.5, d], [w + 0.25, d / 2.0, 0.5, d]] { all.push(#{ x: s[0], y: 0.2, z: s[1], w: s[2], h: 0.6, d: s[3] }); }
    for t in this.things { if t[0] != 2 { all.push(#{ form: "can", x: t[1] + 0.5, y: this.top_at(t[1], t[2]) + 0.4, z: t[2] + 0.5, w: 0.6, h: 0.8, thing: true }); } }
    for h in ["#", "1", "2", "3", "4", "5", "6"] {
        let high = if h == "#" { wall_high() } else { parse_int(h) * rise_of() };
        for b in big_boxes(this.rows, h) { if all.len() < 80 { all.push(#{ x: b[0] + b[2] / 2.0, y: high / 2.0, z: b[1] + b[3] / 2.0, w: b[2], h: high, d: b[3] }); } }
    }
    all
}
fn wall_high() { 0.8 }

fn run_on(seconds) { this.debt += seconds; while this.debt >= 0.0166 { this.debt -= 0.016667; this.tick(0.016667); } }

fn body_of(i) {
    let q = this.at[i]; let s = size_of(q[4]);
    let b = #{ form: "block", i: i, x: q[0], y: q[3] * 0.25 + s / 2.0, z: q[1], w: 0.5 * s, h: s, d: 0.16 * s, turn: q[2], up: 1.0, asleep: true, f: false, laid: false };
    let l = this.lie[i];
    if l != () { b.x = l[0]; b.y = l[1]; b.z = l[2]; b.turn = l[3]; b.tilt = l[4]; b.roll = l[5]; b.up = l[6]; b.f = true; b.laid = true; }
    b
}
// Has a standing domino fall that way, in degrees
fn tip(i, way) {
    if this.st[i] == 2 { return; }
    let j = -1;
    if this.st[i] == 1 { j = this.live.place_of("i", i); if this.live[j].f { return; } } else { this.st[i] = 1; this.live.push(this.body_of(i)); j = this.live.len() - 1; }
    let a = way * 0.0174533; let dx = sin(a); let dz = cos(a); let half = this.live[j].h / 2.0; let w = 2.7;
    this.live[j].asleep = false; this.live[j].sx = dz * w; this.live[j].sz = -dx * w; this.live[j].vx = dx * w * half; this.live[j].vz = dz * w * half;
}
// The closest standing domino around a place, on the side something pushes to, and which way it falls when it's pushed from there
fn tip_near(x, z, way, reach) {
    let a = way * 0.0174533; let best = reach; let on = -1;
    for i in 0..this.at.len() {
        if this.st[i] == 2 { continue; }
        let dx = this.at[i][0] - x; let dz = this.at[i][1] - z;
        let ahead = dx * sin(a) + dz * cos(a); let off = abs(dx * cos(a) - dz * sin(a));
        if ahead > 0.0 && off < 0.6 && ahead + off * 0.5 < best { best = ahead + off * 0.5; on = i; }
    }
    if on < 0 { return; }
    // (Along the line, whichever of its two ways is closer to the push)
    let off = ((this.at[on][2] - way) % 360 + 540) % 360 - 180;
    this.tip(on, this.at[on][2] + if abs(off) > 90 { 180 } else { 0 });
}
fn way_degrees(d) { [180, 90, 0, 270][d] }

fn tick(dt) {
    this.time += dt; this.turn += 1;
    let i = 0;
    while i < this.wait.len() {
        if this.time < this.wait[i][0] { i += 1; continue; }
        let w = this.wait.remove(i);
        if w[1] == "first" { this.tip(0, this.at[0][2]); continue; }
        let t = this.things[w[2]]; let way = way_degrees(t[3]); let a = way * 0.0174533;
        switch w[1] {
            "goo" => this.tip_near(t[1] + 0.5, t[2] + 0.5, way, 1.3),
            "punch" => {
                this.tip_near(t[1] + 0.5, t[2] + 0.5, way, 1.6); this.heard.push(["punch", w[2]]);
                let c = t[1] + sin(a).round().to_int(); let r = t[2] + cos(a).round().to_int();
                for k in 0..this.things.len() { let o = this.things[k]; if o[1] == c && o[2] == r && this.hits[k] < 0.0 { this.strike(k); } }
            }
            "roll" => {
                let gone = -1; for k in 0..this.solids.len() { if this.solids[k].thing == true && abs(this.solids[k].x - t[1] - 0.5) < 0.1 && abs(this.solids[k].z - t[2] - 0.5) < 0.1 { gone = k; } }
                if gone >= 0 { this.solids.remove(gone); }
                this.live.push(#{ form: "ball", i: -1, b: w[2], x: t[1] + 0.5, y: this.tops[w[2]] + 0.32, z: t[2] + 0.5, size: 0.62, weight: 0.5, bounce: 0.1, vx: sin(a) * 4.4, vy: 0.0, vz: cos(a) * 4.4, wx: sin(a), wz: cos(a), life: 0.0, spent: false, up: 1.0, f: true, asleep: false });
                this.balls += 1; this.heard.push(["roll", w[2]]);
            }
            _ => {}
        }
    }
    if this.live.len() > 0 {
        this.live = tumble(this.live, #{ floor: 0, pull: 14, solids: this.solids }, dt);
        if this.balls > 0 { this.roll_balls(dt); }
    }
    if this.turn % 3 == 0 { this.look_around(); }
}
// A goo that rolls keeps on until it bumps into something. Then it soon stops, and leaves the falling to the dominoes
fn roll_balls(dt) {
    let j = this.live.len() - 1;
    while j >= 0 {
        if this.live[j].i < 0 {
            this.live[j].life += dt;
            // (Low as it is, it would slide a domino along, so the one it bumps falls the way of its line)
            if !this.live[j].spent {
                let x = this.live[j].x; let z = this.live[j].z; let on = -1;
                for k in 0..this.live.len() { if this.live[k].i >= 0 && !this.live[k].f && distance(x, z, this.live[k].x, this.live[k].z) < 0.62 { on = this.live[k].i; break; } }
                if on >= 0 { this.live[j].spent = true; let way = atan(this.live[j].wx, this.live[j].wz) * 57.29578; let off = ((this.at[on][2] - way) % 360.0 + 540.0) % 360.0 - 180.0; this.tip(on, this.at[on][2] + if abs(off) > 95.0 { 180 } else { 0 }); }
            }
            let v = this.live[j].vx * this.live[j].wx + this.live[j].vz * this.live[j].wz;
            if v > 3.5 && this.live[j].life < 3.2 && !this.live[j].spent { this.live[j].vx = this.live[j].wx * 4.4; this.live[j].vz = this.live[j].wz * 4.4; }
            else { this.live[j].spent = true; this.live[j].vx *= 0.93; this.live[j].vz *= 0.93; if this.live[j].life > 5.0 { this.live[j].vx = 0.0; this.live[j].vz = 0.0; } }
        }
        j -= 1;
    }
}
fn strike(k) {
    if this.hits[k] >= 0.0 { return; }
    let kind = this.things[k][0];
    if kind == 0 || kind == 8 { return; }
    this.hits[k] = this.time;
    switch kind { 2 => { this.stars += 1; this.heard.push(["star", k]); }, 3 => { this.wait.push([this.time + 0.4, "punch", k]); this.heard.push(["wind", k]); }, 4 => this.wait.push([this.time + 0.25, "roll", k]), _ => this.heard.push(["goal", k]) }
}
// Who's near what moves, who has come to rest, and what was reached
fn look_around() {
    let awake = [];
    for j in 0..this.live.len() {
        if this.live[j].asleep || (this.live[j].i < 0 && this.live[j].life > 4.0) { continue; }
        let x = this.live[j].x; let z = this.live[j].z; let up = this.live[j].up; let n = this.live[j].i;
        awake.push([x, z, if n < 0 { 1.2 } else { 0.55 + this.live[j].h }]);
        if n >= 0 && up < 0.94 && !this.live[j].f { this.live[j].f = true; this.fell += 1; this.front = [x, z, this.at[n][3] * 0.25, this.at[n][2]]; this.heard.push(["fell", n]); }
        if n < 0 { this.front = [x, z, 0.0, this.front[3]]; }
        // (One that falls across the foot of another has it fall too, even when it only brushed by, or lies on a step's edge)
        if n >= 0 && up < 0.82 && !this.live[j].laid {
            if up < 0.4 { this.live[j].laid = true; }
            let q = this.at[n]; let s = size_of(q[4]); let dx = (x - q[0]); let dz = (z - q[1]); let long = distance(x, z, q[0], q[1]);
            if long > 0.15 { dx /= long; dz /= long; for k in 0..this.live.len() {
                if this.live[k].i < 0 || this.live[k].f { continue; }
                let i = this.live[k].i; let px = this.at[i][0] - q[0]; let pz = this.at[i][1] - q[1]; let ahead = px * dx + pz * dz; let off = abs(px * dz - pz * dx);
                if ahead > 0.1 && ahead < min(sqrt(1.0 - up * up) * s + 0.3, 1.02 * s) && off < 0.33 * s + 0.33 * size_of(this.at[i][4]) { let way = atan(dx, dz) * 57.29578; let turn = ((this.at[i][2] - way) % 360.0 + 540.0) % 360.0 - 180.0; this.tip(i, this.at[i][2] + if abs(turn) > 95.0 { 180 } else { 0 }); }
            } }
        }
        if n < 0 || up < 0.82 {
            let big = n >= 0 && this.at[n][4] == 1;
            for k in 0..this.things.len() {
                if this.hits[k] >= 0.0 { continue; }
                let far = distance(x, z, this.things[k][1] + 0.5, this.things[k][2] + 0.5);
                if far < (if this.things[k][0] == 2 { if big { 1.0 } else { 0.68 } } else if n < 0 { 0.85 } else if big { 1.45 } else { 1.15 }) { this.strike(k); }
            }
        }
    }
    for a in awake {
        let c = a[0].floor().to_int(); let r = a[1].floor().to_int();
        for y in r - 1..r + 2 { for x in c - 1..c + 2 {
            let all = this.near["" + x + "," + y];
            if all == () { continue; }
            for i in all { if this.st[i] != 1 && this.live.len() < 112 && distance(a[0], a[1], this.at[i][0], this.at[i][1]) < a[2] + 0.3 {
                if this.st[i] == 2 { this.ver[i / 12] += 1; }
                this.st[i] = 1; this.live.push(this.body_of(i));
            } }
        } }
    }
    let j = this.live.len() - 1;
    while j >= 0 {
        if this.live[j].asleep && this.live[j].i >= 0 {
            let far = true; let x = this.live[j].x; let z = this.live[j].z;
            for a in awake { if abs(a[0] - x) < 1.9 && abs(a[1] - z) < 1.9 { far = false; break; } }
            if far {
                let b = this.live.remove(j); let i = b.i;
                if b.f || b.up < 0.999 { this.st[i] = 2; let k = |v| (v * 1000.0).round() / 1000.0; this.lie[i] = [k.call(b.x), k.call(b.y), k.call(b.z), k.call(b.turn), k.call(b.tilt), k.call(b.roll), k.call(b.up)]; this.ver[i / 12] += 1; } else { this.st[i] = 0; }
            }
        }
        j -= 1;
    }
    let goals = 0; let left = 0;
    for k in 0..this.things.len() { if is_goal(this.things[k][0]) { goals += 1; if this.hits[k] < 0.0 { left += 1; } } }
    if goals > 0 && left == 0 { this.won = true; }
    if awake.len() == 0 && this.wait.len() == 0 { this.calm += 0.05; } else { this.calm = 0.0; }
}

/* ---- What goes on ---- */

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.press != () && fingers().len() == 0 { this.press = (); this.stroke = (); }
    if this.talk_frame(seconds) { this.move_eye(seconds); return true; }
    let moving = this.note_time > 0.0;
    if this.trek_ahead() { moving = true; }
    this.note_frame(seconds); this.time += seconds;
    if this.pinch_frame() { moving = true; }
    if this.pen_frame(seconds) { moving = true; }
    if this.trek.screen == "home" && this.run == () { this.push_off(); }
    if this.run != () {
        moving = true;
        this.run.run_on(min(seconds, 0.05));
        this.hear();
        this.judge();
    }
    if this.move_eye(seconds) { moving = true; }
    moving || this.press != ()
}
fn judge() {
    // (Never taken out as a whole, which would copy it all each time)
    if this.trek.screen == "home" { if this.run.calm > 2.0 || this.run.time > 40.0 { this.run = (); } return; }
    if this.mode != "room" {
        // (A free room stays as it fell until its button is pressed)
        if this.run.calm > 0.3 && !(this.run.told ?? false) {
            this.run.told = true;
            if this.mode == "free" { this.record = max(this.record, this.run.fell); }
            if this.run.fell == this.at.len() && this.run.fell > 9 { this.say_so("All " + this.run.fell + " fell!"); sound("win"); fireworks(["star", "hero", "good", "second"], 0.4); } else { this.say_so(this.run.fell + " of " + this.at.len() + " fell."); }
        }
        return;
    }
    if this.run.won {
        // (Kept at once, and again for each star after that, so nothing can lose it)
        let stars = 1 + min(this.run.stars, 2);
        if this.won < stars { this.won = stars; this.trek_won(stars); this.run.end = this.run.time; }
        if (this.run.calm > 0.6 && this.run.time > this.run.end + 1.8) || this.run.time > 60.0 {
            this.run.wait = []; this.trek.screen = "end"; fireworks(["star", "hero", "good", "second"], 0.4); sound("win");
            if this.trek.level == trek_last() { this.tell("end"); }
        }
        return;
    }
    if this.run.calm > 0.8 || this.run.time > 60.0 {
        let f = this.run.front;
        this.tries += 1; this.run = (); this.stopped = [f[0], f[2], f[1]];
        sound("aw"); this.say_so(if this.at.len() < 4 { "Draw a line from the first domino." } else { pick(["It stopped here. Draw on from there!", "Nearly! Mend the line where it stopped.", "They're all back up. Try another way!"]) });
    }
}
fn hear() {
    let all = this.run.heard;
    if all.len() == 0 { return; }
    this.run.heard = [];
    if this.trek.screen == "home" { return; }
    this.look_at_it();
    let clack = false;
    for h in all {
        switch h[0] {
            "fell" => if !clack { clack = true; sound("clack" + this.run.fell % 10); },
            "star" => { let t = this.things[h[1]]; sound("star" + min(this.run.stars, 2)); this.pop_at(t[1] + 0.5, this.run.tops[h[1]] + 0.8, t[2] + 0.5, "star", 18); },
            "wind" => sound("wind"),
            "punch" => sound("punch"),
            "roll" => { let t = this.things[h[1]]; sound("whee"); this.pop_at(t[1] + 0.5, this.run.tops[h[1]] + 0.4, t[2] + 0.5, "light", 8); },
            "goal" => {
                let t = this.things[h[1]];
                sound(switch t[0] { 1 => "bell", 5 => "fountain", 6 => "rocket", _ => "ride" });
                if t[0] == 7 { let tune = []; let notes = [0, 4, 7, 12, 11, 7, 9, 5, 4, 7, 12]; for i in 0..notes.len() { tune.push(#{ sound: "chime", at: this.time + 0.05 + i * 0.16, up: notes[i] }); } play_notes(this.time, tune); }
                this.pop_at(t[1] + 0.5, this.run.tops[h[1]] + 1.0, t[2] + 0.5, "star", 24); shake(0.12);
            }
            _ => {}
        }
    }
}
fn pop_at(x, y, z, color, n) { let at = on_screen(x, y, z); if at != () && at.x > 0.0 && at.x < 1.0 && at.y > 0.0 && at.y < view_height() { burst(at.x, at.y, color, n); } }

/* ---- The view ---- */

fn following() { this.run != () && this.ride && this.trek.screen == "play" && !(this.run.told ?? false) }
// `eye` is where it looks (x, y, z), how far from there, and how far round, all on their way to where they should be
fn eye_wanted() {
    let w = this.wide; let d = this.deep;
    if this.trek.screen == "home" { return [w / 2.0, 0.0, d / 2.0 + 0.2, 15.5, 0.35 + this.time * 0.05]; }
    if this.following() && this.run.time > 0.35 { let f = this.run.front; return [f[0] * 0.8 + w * 0.1, f[2], f[1] * 0.85 + d * 0.075 + 0.2, 8.6 * this.zoom, (f[0] - w / 2.0) * 0.07]; }
    let far = max(w * 1.56 + 1.5, d * 1.28 + 1.4);
    if this.zoom < 0.98 { let p = this.pen; let m = limit((1.0 - this.zoom) * 1.7, 0.0, 1.0); return [w / 2.0 * (1.0 - m) + p[0] * m, 0.0, d / 2.0 * (1.0 - m) + p[1] * m, far * this.zoom, 0.0]; }
    [w / 2.0, 0.0, d / 2.0, far, 0.0]
}
fn move_eye(seconds) {
    let to = this.eye_wanted();
    if this.eye == () { this.eye = to; return true; }
    let part = min(seconds * if this.following() { 3.2 } else { 5.0 }, 1.0); let far = 0.0;
    for i in 0..5 { let d = to[i] - this.eye[i]; far += abs(d); this.eye[i] += d * part; }
    far > 0.004
}
fn look_at_it() {
    if this.eye == () { this.eye = this.eye_wanted(); }
    let e = this.eye; let tip = if this.trek.screen == "home" { 0.75 } else { 1.0 }; let far = e[3];
    // (The buttons cover the lower part of the view, so the floor goes a little above its middle)
    let low = far * if this.trek.screen == "home" { 0.0 } else if this.mode == "free" && this.run == () { 0.05 } else { 0.015 };
    let y = e[1] - low * cos(tip); let z = e[2] + low * sin(tip) * cos(e[4]); let x = e[0] + low * sin(tip) * sin(e[4]);
    camera(x + sin(e[4]) * cos(tip) * far, y + sin(tip) * far, z + cos(e[4]) * cos(tip) * far, x, y, z, 40);
}
fn pinch_frame() {
    let f = fingers();
    if f.len() < 2 { let had = this.pinch != (); this.pinch = (); return had; }
    let far = distance(f[0].x, f[0].y, f[1].x, f[1].y); let mx = (f[0].x + f[1].x) / 2.0; let my = (f[0].y + f[1].y) / 2.0;
    if this.pinch == () { this.pinch = [far, this.zoom, mx, my]; } else {
        this.zoom = limit(this.pinch[1] * this.pinch[0] / max(far, 0.05), 0.4, 1.0);
        this.pen[0] = limit(this.pen[0] - (mx - this.pinch[2]) * 10.0 * this.zoom, 0.0, this.wide * 1.0); this.pen[1] = limit(this.pen[1] - (my - this.pinch[3]) * 12.0 * this.zoom, 0.0, this.deep * 1.0);
        this.pinch[2] = mx; this.pinch[3] = my;
    }
    // (What the first finger drew before the second came down is taken back)
    if this.stroke != () && this.stroke.at < 3 && this.stroke.n < this.lines.len() { let s = this.lines[this.stroke.n].s; this.lines[this.stroke.n].s = s.sub_string(0, s.len() - this.stroke.at); this.walk_all(); }
    this.press = (); this.stroke = ();
    true
}

/* ---- Drawing with a finger or the pen ---- */

fn can_build() { this.trek.screen == "play" && this.run == () && this.mode != "show" && !this.talking() }
// The place on the floor under a press, whatever its height there
fn floor_at(x, y) {
    this.look_at_it();
    for h in [6, 5, 4, 3, 2, 1, 0] { let g = on_ground(x, y, h * rise_of()); if g != () && (h == 0 || this.high_at(g.x.floor().to_int(), g.z.floor().to_int()) == h) { return g; } }
    ()
}
// The tools on the shelf, by number: 0 dominoes, 1 big ones, 2 rubs out, 3 and 4 raise and lower the floor, 5 walls, 6 pools, and 7 on for things
fn tool_names() { ["Dominoes", "Big dominoes", "Rub out", "Raise the floor", "Lower the floor", "Wall", "Pool", "Bell", "Popper", "Sleeper", "Fountain", "Rocket", "Merry-go-round", "Pushing goo", "Plant"] }
fn tool_short() { ["Line", "Big", "Rub out", "Raise", "Lower", "Wall", "Pool", "Bell", "Popper", "Sleeper", "Fountain", "Rocket", "Ride", "Goo", "Plant"] }
fn thing_of(tool) { [1, 3, 4, 5, 6, 7, 0, 8][tool - 7] }

// A finger or the pen comes down. Gives true when that already changed something
fn put_down(x, z) {
    this.touched = [];
    if this.tool == 2 { return this.rub_out(x, z); }
    if this.tool > 6 { return this.put_thing(x, z); }
    if this.tool > 2 { return this.shape_floor(x, z); }
    // On from the end of a line that's near, or a line of its own
    let best = 1.15; let on = -1;
    for n in 0..this.lines.len() { let q = this.at[this.last_of(n)]; let far = distance(x, z, q[0], q[1]); if far < best { best = far; on = n; } }
    if on >= 0 { this.stroke = #{ n: on, at: 0 }; this.stuck = (); this.trail = []; this.trail_from = (); return this.draw_on(x, z); }
    this.stroke = #{ n: -1, at: 0, x: x, z: z }; this.stuck = (); this.trail = []; this.trail_from = [x, z];
    false
}
fn draw_on(x, z) {
    if this.tool > 2 && this.tool < 7 { return this.shape_floor(x, z); }
    if this.tool == 2 { return this.rub_out(x, z); }
    if this.stroke == () { return false; }
    if this.stroke.n < 0 {
        // (The first one looks along the way the finger goes)
        if distance(x, z, this.stroke.x, this.stroke.z) < 0.3 { return false; }
        if this.room_left() < 1 { this.say_no("That's every domino in the box."); return false; }
        if !this.start_line(this.stroke.x, this.stroke.z, x, z, this.tool) { this.stroke.x = x; this.stroke.z = z; return false; }
        this.stroke.n = this.lines.len() - 1; this.stroke.at = 1; this.changed(); sound("set0");
        return true;
    }
    if this.stroke.n >= this.lines.len() { this.stroke = (); return false; }
    let added = this.lay_on(this.stroke.n, x, z, false);
    this.stroke.at += added;
    added > 0
}
// The finger or the pen is lifted: the line goes the last bit, to where it was, and a tap that drew nothing puts up one domino by
// itself. Gives true when that's the first thing this stroke changed
fn lift() {
    let s = this.stroke;
    if s == () || this.tool > 1 { return false; }
    if s.n >= 0 {
        if s.n >= this.lines.len() || this.trail.len() == 0 { return false; }
        let to = this.trail[this.trail.len() - 1];
        return this.lay_on(s.n, to[0], to[1], true) > 0 && s.at == 0;
    }
    if this.room_left() < 1 || !this.new_line(s.x, s.z, this.turn, this.tool) { return false; }
    this.changed(); sound("set0");
    true
}
fn shape_floor(x, z) {
    let c = x.floor().to_int(); let r = z.floor().to_int(); let h = this.high_at(c, r);
    let key = r * 40 + c;
    if h > 8 || this.touched.contains(key) || this.thing_at(c, r) >= 0 && this.tool > 4 { return false; }
    this.touched.push(key);
    let to = switch this.tool { 3 => if h > 6 { 0 } else { min(h + 1, 6) }, 4 => if h > 6 { 0 } else { max(h - 1, 0) }, 5 => 7, _ => 8 };
    // (A second tap on a wall or a pool takes it away)
    if to == h && to > 6 && this.touched.len() == 1 { to = 0; }
    if to == h { return false; }
    let row = this.rows[r]; this.rows[r] = row.sub_string(0, c) + "0123456#~".sub_string(to, 1) + row.sub_string(c + 1);
    this.new_ground(); this.walk_all(); sound(if to > h { "up" } else { "down" });
    true
}
fn put_thing(x, z) {
    let c = x.floor().to_int(); let r = z.floor().to_int(); let k = thing_of(this.tool);
    if this.high_at(c, r) > 6 { this.say_no("Nothing can stand there."); return false; }
    let i = this.thing_at(c, r);
    if i >= 0 && this.things[i][0] == k { this.things[i][3] = (this.things[i][3] + 1) % 4; sound("turn"); }
    else {
        if i < 0 && this.things.len() >= 16 { this.say_no("Sixteen things are as many as fit."); return false; }
        if i >= 0 { this.things.remove(i); }
        this.things.push([k, c, r, 0]); sound("up");
    }
    this.ground = this.count_mark(this.ground); this.walk_all();
    true
}

fn on_press(x, y) {
    if this.trek.screen != "play" || this.talking() { return false; }
    this.keys = false;
    if this.run != () {
        // In a free room, a tap on a domino gives that one a push
        if this.mode == "room" { return "keep"; }
        let at = this.floor_at(x, y); if at == () { return "keep"; }
        let best = 0.8; let on = -1;
        for i in 0..this.at.len() { if this.run.st[i] != 2 { let far = distance(at.x, at.z - 0.25, this.at[i][0], this.at[i][1]); if far < best { best = far; on = i; } } }
        if on >= 0 { this.run.tip(on, this.at[on][2]); this.run.calm = 0.0; this.run.told = false; }
        return "keep";
    }
    if !this.can_build() || fingers().len() > 1 { return "keep"; }
    let at = this.floor_at(x, y);
    this.press = [x, y];
    if at == () { return "keep"; }
    this.pen = [limit(at.x, 0.0, this.wide * 1.0), limit(at.z, 0.0, this.deep * 1.0)];
    if this.put_down(at.x, at.z) { true } else { "keep" }
}
fn on_move(x, y) {
    if this.press == () || !this.can_build() || this.tool > 6 { return false; }
    let at = this.floor_at(x, y);
    if at == () { return false; }
    let before = this.stroke != () && this.stroke.at == 0 || this.tool > 1 && this.touched.len() == 0;
    this.pen = [limit(at.x, 0.0, this.wide * 1.0), limit(at.z, 0.0, this.deep * 1.0)];
    // (One whole line is one step to undo)
    if this.draw_on(at.x, at.z) { if before { true } else { "keep" } } else { "keep" }
}
fn on_release(x, y) {
    if this.press == () { return false; }
    this.press = ();
    let did = this.can_build() && this.lift();
    this.stroke = ();
    if did { true } else { "keep" }
}

// The arrow keys and a controller's stick move a pen over the floor
fn pen_frame(seconds) {
    if !this.can_build() { return false; }
    let dx = 0.0; let dz = 0.0;
    if held("ArrowLeft") { dx -= 1.0; } if held("ArrowRight") { dx += 1.0; } if held("ArrowUp") { dz -= 1.0; } if held("ArrowDown") { dz += 1.0; }
    if (dx == 0.0 && dz == 0.0) || !this.keys { return false; }
    let v = seconds * 3.4 / if dx != 0.0 && dz != 0.0 { 1.4142 } else { 1.0 };
    this.pen = [limit(this.pen[0] + dx * v, 0.05, this.wide - 0.05), limit(this.pen[1] + dz * v, 0.05, this.deep - 0.05)];
    if this.pen_down { this.draw_on(this.pen[0], this.pen[1]); }
    true
}

/* ---- Buttons ---- */

fn spots() {
    let h = view_height();
    if this.talking() { return talk_spots(); }
    if this.trek.screen == "home" { return [#{ id: "map", x: 0.08, y: h - 0.43, w: 0.84, h: 0.16, label: "Play the rooms" }, #{ id: "build", x: 0.08, y: h - 0.24, w: 0.84, h: 0.14, label: "Build your own" }]; }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    if this.trek.screen == "slots" {
        let all = [];
        for i in 0..slots() { all.push(#{ id: "slot" + i, x: 0.05 + (i % 3) * 0.305, y: 0.2 + (i / 3) * 0.41, w: 0.29, h: 0.39, label: "Room " + (i + 1) + if this.rooms[i] == "" { ", empty" } else { "" } }); }
        let ideas = content("ideas");
        for i in 0..ideas.len() { all.push(#{ id: "idea" + i, x: 0.05 + (i % 2) * 0.455, y: 1.12 + (i / 2) * 0.125, w: 0.445, h: 0.112, label: "Start from " + ideas[i].name }); }
        all.push(#{ id: "home", x: 0.05, y: h - 0.17, w: 0.9, h: 0.13, label: "Back" });
        return all;
    }
    // (Once it's won, nothing gets in the way of the end)
    if this.run != () && this.run.won && this.mode == "room" { return []; }
    let all = [#{ id: if this.mode == "room" { "map" } else if this.mode == "free" { "slots" } else { "home" }, x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: if this.mode == "room" { "The map" } else if this.mode == "free" { "All rooms" } else { "Leave this room" } }];
    let low = h - 0.18;
    if this.run != () {
        all.push(#{ id: "ride", x: 0.85, y: 0.03, w: 0.12, h: 0.12, label: if this.ride { "See the whole room" } else { "Follow the dominoes" } });
        all.push(#{ id: "push", x: 0.25, y: low, w: 0.5, h: 0.14, label: "Stand them up" });
        if this.mode == "show" { all[2].x = 0.03; all[2].w = 0.44; all.push(#{ id: "copy", x: 0.5, y: low, w: 0.47, h: 0.14, label: "Make a copy to change" }); }
        return all;
    }
    if this.mode == "show" { all.push(#{ id: "push", x: 0.03, y: low, w: 0.44, h: 0.14, label: "Push" }); all.push(#{ id: "copy", x: 0.5, y: low, w: 0.47, h: 0.14, label: "Make a copy to change" }); return all; }
    if this.mode == "room" {
        all.push(#{ id: "hint", x: 0.85, y: 0.03, w: 0.12, h: 0.12, label: "A hint: show some of the way" });
        all.push(#{ id: "rub", x: 0.03, y: low, w: 0.2, h: 0.14, label: if this.tool == 2 { "Draw dominoes" } else { "Rub out" } });
        all.push(#{ id: "clear", x: 0.25, y: low, w: 0.2, h: 0.14, label: "Take all of them away" });
        all.push(#{ id: "push", x: 0.47, y: low, w: 0.5, h: 0.14, label: "Push" });
        return all;
    }
    all.push(#{ id: "paint", x: 0.85, y: 0.03, w: 0.12, h: 0.12, label: "Other colors: " + paint_names()[this.paint] });
    all.push(#{ id: "land", x: 0.85, y: 0.165, w: 0.12, h: 0.12, label: "Another place" });
    all.push(#{ id: "clear", x: 0.03, y: 0.165, w: 0.12, h: 0.12, label: "Take all the dominoes away" });
    all.push(#{ id: "push", x: 0.62, y: h - 0.375, w: 0.35, h: 0.12, label: "Push" });
    let names = tool_names();
    for i in 0..5 { let n = this.shelf + i; if n < names.len() { all.push(#{ id: "tool" + n, x: 0.105 + i * 0.158, y: h - 0.235, w: 0.15, h: 0.205, label: names[n] }); } }
    all.push(#{ id: "less", x: 0.01, y: h - 0.235, w: 0.085, h: 0.205, label: "Tools before these" });
    all.push(#{ id: "more", x: 0.905, y: h - 0.235, w: 0.085, h: 0.205, label: "More tools" });
    all
}

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id == "shut" { id = "home"; } else if this.on_map() || this.trek.screen == "end" { this.run = (); return this.trek_spot(id); }
    if id.starts_with("tool") { this.tool = parse_int(id.sub_string(4)); sound("tap"); return "keep"; }
    if id.starts_with("slot") && id != "slots" { sound("tap"); this.open_slot(parse_int(id.sub_string(4))); return "fresh"; }
    if id.starts_with("idea") || id == "copy" {
        let free = this.free_slot();
        if free < 0 { this.say_no("All six rooms are in use. Clear one first."); return "keep"; }
        this.rooms[free] = if id == "copy" { this.code } else { content("ideas")[parse_int(id.sub_string(4))].code };
        sound("win"); this.open_slot(free); if id == "copy" { this.say_so("It's yours now, as room " + (free + 1) + "."); }
        return "fresh";
    }
    switch id {
        "build" | "slots" => { sound("tap"); this.run = (); this.trek.screen = "slots"; return "fresh"; }
        "home" => { sound("tap"); this.show_home(); return "fresh"; }
        "map" => {
            let front = this.trek.screen == "home";
            this.run = (); this.trek_spot(id);
            if front { this.trek.page = trek_page(this.trek.reached); if this.told.len() == 0 { this.tell("start"); } }
            return "fresh";
        }
        "push" => { if this.run == () { this.push_off(); } else { this.run = (); sound("up"); } }
        "ride" => { this.ride = !this.ride; sound("tap"); }
        "rub" => { this.tool = if this.tool == 2 { 0 } else { 2 }; sound("tap"); }
        "clear" => {
            if this.mode == "room" { if this.at.len() < 2 { return false; } this.lines = [this.lines[0]]; this.lines[0].s = this.lines[0].s.sub_string(0, 1); }
            else if this.at.len() == 0 { if this.things.len() == 0 && this.is_flat() { return false; } let p = blank_plan(this.land); this.rows = p.rows; this.things = []; this.new_ground(); }
            else { this.lines = []; }
            this.walk_all(); sound("off"); return true;
        }
        "hint" => { this.hints = min(this.hints + 1, 3); sound("idea"); this.say_so(if this.hints < 3 { "Follow the lights. Press again for more." } else { "That's one way through." }); }
        "paint" => { this.paint = (this.paint + 1) % paints(); sound("tap"); this.say_so(paint_names()[this.paint]); }
        "land" => { this.land = (this.land + 1) % 4; this.ground = this.count_mark(this.ground); this.changed(); sound("tap"); return true; }
        "less" => { this.shelf = if this.shelf == 0 { 10 } else { this.shelf - 5 }; sound("tap"); }
        "more" => { this.shelf = if this.shelf >= 10 { 0 } else { this.shelf + 5 }; sound("tap"); }
        _ => return false
    }
    "keep"
}
fn is_flat() { for row in this.hs { for h in row { if h != 0 { return false; } } } true }

fn on_key(key) {
    if this.talk_key(key) { return "keep"; }
    let act = key == " " || key == "Enter";
    if this.trek.screen == "home" { if act || key == "m" { return this.on_spot("map"); } if key == "b" { return this.on_spot("build"); } return false; }
    if this.trek.screen == "slots" { if key == "m" || key == "Escape" { return this.on_spot("home"); } return false; }
    if this.trek.screen != "play" { if key == "Escape" && this.on_map() { return this.on_spot("shut"); } if this.trek.screen == "end" { this.run = (); } return this.trek_key(key); }
    if this.run != () {
        if this.run.won && this.mode == "room" { return "keep"; }
        if act { return this.on_spot("push"); }
        if key == "c" { return this.on_spot("ride"); }
        if key == "m" { return this.on_spot(this.spots()[0].id); }
        return key.starts_with("Arrow");
    }
    if key == "m" { return this.on_spot(this.spots()[0].id); }
    if key == " " { return this.on_spot("push"); }
    if this.mode == "show" { return if act { this.on_spot("push") } else { false }; }
    this.keys = true;
    if key.starts_with("Arrow") { return "keep"; }
    if key == "Enter" {
        // Down, and up again, or down only for a moment for what takes one press
        if this.pen_down { this.pen_down = false; let did = this.lift(); this.stroke = (); sound("tap"); return if did { true } else { "keep" }; }
        let did = this.put_down(this.pen[0], this.pen[1]);
        if this.tool < 7 { this.pen_down = true; sound("tap"); }
        return true;
    }
    if key == "Backspace" || key == "x" { return if this.rub_out(this.pen[0], this.pen[1]) { true } else { "keep" }; }
    if key == "h" && this.mode == "room" { return this.on_spot("hint"); }
    if this.mode == "free" {
        let n = tool_names().len();
        if key == "q" || key == "e" { this.tool = (this.tool + if key == "e" { 1 } else { n - 1 }) % n; this.shelf = this.tool / 5 * 5; this.pen_down = false; this.stroke = (); sound("tap"); return "keep"; }
        if key == "p" { return this.on_spot("paint"); }
        if key == "l" { return this.on_spot("land"); }
    } else if key == "q" || key == "e" { this.pen_down = false; return this.on_spot("rub"); }
    if key == "r" { this.turn = (this.turn + 30) % 360; sound("turn"); return "keep"; }
    if key == "+" || key == "=" { this.zoom = max(this.zoom - 0.15, 0.4); return "keep"; }
    if key == "-" { this.zoom = min(this.zoom + 0.15, 1.0); return "keep"; }
    false
}
fn finished() { false }
fn status() { "" }
fn share() {
    if this.trek.screen == "end" && this.won > 0 { return "I knocked down " + this.trek_name() + " in Domino Day with " + this.won + " of 3 stars!"; }
    if this.mode == "free" && this.at.len() > 1 && this.trek.screen == "play" { return "I set up " + this.at.len() + " dominoes. Give the first one a push!"; }
    ""
}

/* ---- Pictures ---- */

fn paints() { 6 }
fn paint_names() { ["Rainbow", "Blueberry", "Sunset", "Mint", "Candy", "Night sky"] }
fn paint_steps() { 12 }
fn paint_colors() { [["#ff5a5f", "#ff8a3d", "#ffc531", "#b6d936", "#4fc46a", "#2fc4b2", "#38aef0", "#4f7df5", "#7a5cf0", "#a855ea", "#e052c8", "#fb5796"], ["#1f5fe0", "#7ec4ff"], ["#ff4f6e", "#ffc24a"], ["#119a86", "#a8f0c0"], ["#ff6fb0", "#fff0f8"], ["#2a2468", "#7a6cf0"]] }
// The color of a domino, by its paint and its place in the line, which goes to the other color and back
fn paint_of(p, i) { let c = paint_colors()[p]; if p == 0 { c[i % 12] } else { let k = i % 12; mix(c[0], c[1], (if k < 6 { k } else { 12 - k }) / 6.0) } }

// One domino, around its middle: a glossy slab with a band around it, whose kind differs for each paint. (Never pips)
fn make_tiles() {
    for p in 0..paints() { for i in 0..12 { if model("tile " + p + " " + i) {
        let c = paint_of(p, i); let l = mix(c, "#ffffff", if p == 4 { 0.0 } else { 0.72 }); if p == 4 { l = "#ff4f9a"; }
        solid_block(#{ w: 0.5, h: 1.0, d: 0.15, round: 0.045, color: c });
        switch p {
            0 => solid_block(#{ y: 0.2, w: 0.508, h: 0.1, d: 0.166, round: 0.02, color: l }),
            1 => for y in [0.28, 0.12] { solid_block(#{ y: y, w: 0.508, h: 0.06, d: 0.166, round: 0.02, color: l }); },
            2 => solid_can(#{ y: 0.18, w: 0.27, h: 0.17, round: 0.02, tilt: 90, color: l }),
            3 => solid_block(#{ w: 0.09, h: 1.008, d: 0.166, round: 0.02, color: l }),
            4 => for y in [0.36, 0.0, -0.36] { solid_block(#{ y: y, w: 0.508, h: 0.09, d: 0.166, round: 0.02, color: l }); },
            _ => solid_star(#{ y: 0.17, w: 0.33, h: 0.33, d: 0.18, color: "#ffe27a" })
        }
        end_model();
    } } }
}
fn draw_tile(q, i, p, size) { let s = size_of(q[4]) * size; solid_model("tile " + p + " " + i % 12, #{ x: q[0], y: q[3] * 0.25 + size_of(q[4]) / 2.0 * size, z: q[1], turn: q[2], size: s }); }

// Every domino: those that all stand, or all lie, as one model for each twelve of them
fn draw_tiles() {
    make_tiles();
    // (Only the parts of the run that are needed: all of it would be copied)
    let n = this.at.len(); let runs = this.run != (); let st = if runs { this.run.st } else { [] }; let ver = if runs { this.run.ver } else { [] }; let tail = -1; let home = this.trek.screen == "home";
    if this.stroke != () && this.stroke.n >= 0 { tail = this.last_of(this.stroke.n); }
    for part in 0..(n + 11) / 12 {
        let from = part * 12; let to = min(from + 12, n); let whole = true;
        if runs { for i in from..to { if st[i] == 1 { whole = false; break; } } }
        else if tail >= from - 1 && tail < to { whole = false; }
        if whole {
            let name = if home { "show " } else { "row " } + part;
            if model(name, this.mark * 100 + if !runs { 0 } else { ver[part] % 90 + 1 }) { for i in from..to { this.draw_one(i); } end_model(); }
            solid_model(name, #{});
        } else { for i in from..to { if !runs || st[i] != 1 { this.draw_one(i); } } }
    }
    if runs { for b in this.run.live { if b.i >= 0 { solid_model("tile " + this.lines[this.at[b.i][5]].p + " " + b.i % 12, #{ x: b.x, y: b.y, z: b.z, turn: b.turn, tilt: b.tilt ?? 0.0, roll: b.roll ?? 0.0, size: size_of(this.at[b.i][4]) }); } } }
}
fn draw_one(i) {
    let q = this.at[i]; let p = this.lines[q[5]].p;
    if this.run != () && this.run.st[i] == 2 { let l = this.run.lie[i]; solid_model("tile " + p + " " + i % 12, #{ x: l[0], y: l[1], z: l[2], turn: l[3], tilt: l[4], roll: l[5], size: size_of(q[4]) }); return; }
    draw_tile(q, i, p, 1.0);
}

fn land_look() { content("lands")[this.land] }
// The floor and all that stays still on it and around it, made again when the floor changes
fn draw_floor() {
    let l = this.land_look(); let w = this.wide * 1.0; let d = this.deep * 1.0;
    if model(if this.trek.screen == "home" { "home floor" } else { "floor" }, this.ground * 4 + this.land) {
        for r in 0..this.deep { for c in 0..this.wide {
            let h = this.hs[r][c];
            if h == 8 { put_box(c + 0.5, -0.62, r + 0.5, 1.0, 0.3, 1.0, l.deep); continue; }
            let up = if h == 7 { 0.0 } else { h * 0.25 };
            let color = if (r + c) % 2 == 0 { l.tile } else { l.tile2 };
            if h > 0 && h < 7 { color = mix(color, l.high, 0.16 + h * 0.2); }
            solid_block(#{ x: c + 0.5, y: (up - 0.7) / 2.0, z: r + 0.5, w: 0.985, h: up + 0.7, d: 0.985, round: 0.035, color: color });
        } }
        for b in big_boxes(this.rows, "#") {
            let x = b[0] + b[2] / 2.0; let z = b[1] + b[3] / 2.0;
            solid_block(#{ x: x, y: 0.36, z: z, w: b[2] - 0.14, h: 0.76, d: b[3] - 0.14, round: 0.16, color: l.wall });
            solid_block(#{ x: x, y: 0.72, z: z, w: b[2] - 0.44, h: 0.13, d: b[3] - 0.44, round: 0.06, color: mix(l.wall, "#ffffff", 0.24) });
            for k in [-1, 1] {
                solid_block(#{ x: x, y: 0.735, z: z + k * (b[3] / 2.0 - 0.19), w: b[2] - 0.34, h: 0.04, d: 0.05, round: 0.02, color: l.lamp, look: "glow" });
                solid_block(#{ x: x + k * (b[2] / 2.0 - 0.19), y: 0.735, z: z, w: 0.05, h: 0.04, d: b[3] - 0.34, round: 0.02, color: l.lamp, look: "glow" });
            }
        }
        // The frame, with a strip of light in it
        for s in [[w / 2.0, -0.28, w + 1.12, 0.5], [w / 2.0, d + 0.28, w + 1.12, 0.5], [-0.28, d / 2.0, 0.5, d + 0.2], [w + 0.28, d / 2.0, 0.5, d + 0.2]] {
            solid_block(#{ x: s[0], y: -0.22, z: s[1], w: s[2], h: 0.86, d: s[3], round: 0.15, color: l.frame });
            solid_block(#{ x: s[0], y: 0.2, z: s[1], w: s[2] - 0.42, h: 0.05, d: s[3] - 0.4, round: 0.02, color: l.lamp, look: "glow" });
        }
        put_box(w / 2.0, -0.95, d / 2.0, w + 1.0, 0.6, d + 1.0, mix(l.frame, "#000000", 0.25), 0.2);
        end_model();
    }
    solid_model(if this.trek.screen == "home" { "home floor" } else { "floor" }, #{});
    // (Goo in its hollow, a little below the floor)
    for b in big_boxes(this.rows, "~") { solid_block(#{ x: b[0] + b[2] / 2.0, y: -0.3, z: b[1] + b[3] / 2.0, w: b[2] - 0.01, h: 0.36, d: b[3] - 0.01, color: fade(l.goo, 0.72), look: "water", flow: this.time * 0.35 }); }
}
fn draw_around() {
    let l = this.land_look(); let w = this.wide * 1.0; let d = this.deep * 1.0;
    sky(l.sky, l.low); haze(l.low, 26, 70);
    if this.land == 3 { sunlight(-0.5, 0.7, 0.5, 0.62); }
    if model("around " + this.land, this.wide * 100 + this.deep) {
        solid_block(#{ x: w / 2.0, y: -4.2, z: d / 2.0 - 6.0, w: 90, h: 2.0, d: 70, color: l.ground, look: if this.land == 2 { "grass" } else { "plain" } });
        for i in 0..22 {
            let side = i % 3; let k = luck(i * 7 + this.land * 31); let m = luck(i * 13 + 5); let s = 0.7 + luck(i + 40) * 1.1;
            let x = if side == 0 { -2.2 - k * 3.4 } else if side == 1 { w + 2.2 + k * 3.4 } else { k * (w + 8.0) - 4.0 };
            let z = if side == 2 { -2.6 - m * 5.0 } else { m * (d + 5.0) - 4.0 };
            let c = l.bits[i % 4]; let y = -3.2;
            switch this.land {
                0 => switch i % 4 {
                    0 => solid_block(#{ x: x, y: y + s, z: z, w: s * 1.7, h: s * 1.7, d: s * 1.7, turn: k * 90, round: 0.2, color: c }),
                    1 => { put_ball(x, y + s * 1.1, z, s * 2.2, c); solid_can(#{ x: x, y: y + s * 1.1, z: z, w: s * 2.23, h: s * 0.5, round: 0.05, roll: 24, color: "#ffffff" }); }
                    2 => { for t in 0..4 { solid_can(#{ x: x, y: y + 0.35 + t * 0.62, z: z, w: (2.6 - t * 0.55) * s, h: 0.6, round: 0.28, color: l.bits[t] }); } }
                    _ => { solid_can(#{ x: x, y: y + 1.7 * s, z: z, w: 0.62 * s, h: 3.4 * s, sides: 6, color: c }); solid_can(#{ x: x, y: y + 3.75 * s, z: z, w: 0.62 * s, h: 0.8 * s, top: 0.0, sides: 6, color: "#ffe3c4" }); }
                },
                1 => if i % 3 == 0 { solid_can(#{ x: x, y: y + 2.0 * s, z: z, w: 0.9 * s, h: 4.0 * s, round: 0.1, color: "#ffffff" }); put_box(x, y + 4.1 * s, z, 1.4 * s, 0.35, 1.4 * s, c, 0.1); put_ball(x, y + 4.8 * s, z, 0.9 * s, l.lamp); } else { grow_crystals(x, y, z, 3.0 * s, c, "plain"); },
                2 => if i % 3 == 0 { solid_tree(#{ x: x, y: y, z: z, w: 2.6 * s, h: 4.0 * s, color: c, trunk: "#8a5a4a", seed: i }); } else if i % 3 == 1 { grow_toadstool(x, y, z, 2.2 * s, c); } else { put_bush(x, y + 0.6, z, 2.4 * s, 1.8 * s, c); },
                _ => switch i % 3 {
                    0 => { solid_can(#{ x: x, y: y + 1.6 * s, z: z, w: 2.6 * s, h: 0.5, tilt: 90, turn: k * 70 - 35, color: c }); for t in 0..8 { let a = t * 0.7854; let at = place_on(#{ x: x, y: y + 1.6 * s, z: z, turn: k * 70 - 35, tilt: 0, roll: t * 45.0, size: 1 }, 0, 1.4 * s, 0); solid_block(#{ x: at[0], y: at[1], z: at[2], w: 0.55 * s, h: 0.5 * s, d: 0.5, turn: k * 70 - 35, roll: t * 45.0, round: 0.05, color: c }); } }
                    1 => { put_can(x, y + 1.9 * s, z, 0.16, 3.8 * s, l.frame); put_lamp(x, y + 4.0 * s, z, 0.85 * s, l.lamp); }
                    _ => { stand_box(x, y, z, 1.8 * s, 1.6 * s, 1.6 * s, c); solid_can(#{ x: x, y: y + 2.4 * s, z: z, w: 0.6 * s, h: 1.8 * s, round: 0.1, color: l.frame }); }
                }
            }
        }
        end_model();
    }
    solid_model("around " + this.land, #{});
}

fn make_things() {
    if model("arch") { for s in [-1, 1] { solid_can(#{ x: s * 0.36, y: 0.6, w: 0.09, h: 1.2, round: 0.03, color: "#8a5cf0" }); put_ball(s * 0.36, 1.24, 0, 0.17, "#ffd76a"); } solid_can(#{ y: 1.18, w: 0.08, h: 0.72, roll: 90, round: 0.03, color: "#8a5cf0" }); solid_can(#{ y: 0.04, w: 0.92, h: 0.08, round: 0.03, color: "#5a3cc0" }); end_model(); }
    if model("bell") { solid_can(#{ y: -0.36, w: 0.54, h: 0.36, top: 0.62, round: 0.06, color: "#ffc62e" }); solid_can(#{ y: -0.55, w: 0.62, h: 0.08, round: 0.035, color: "#ffdd6e" }); put_ball(0, -0.17, 0, 0.3, "#ffc62e"); put_ball(0, -0.62, 0, 0.15, "#d9781c"); end_model(); }
    if model("popper") { solid_block(#{ y: 0.36, w: 0.7, h: 0.72, d: 0.62, round: 0.12, color: "#2fb6a8" }); solid_block(#{ y: 0.36, w: 0.72, h: 0.14, d: 0.64, round: 0.04, color: "#d8fff4" }); solid_can(#{ y: 0.78, w: 0.3, h: 0.12, round: 0.05, color: "#ff5a7a" }); solid_can(#{ y: 0.42, z: 0.3, w: 0.42, h: 0.1, tilt: 90, round: 0.04, color: "#136a62" }); end_model(); }
    if model("glove") { put_egg(0, 0, 0.1, 0.42, 0.4, 0.42, "#ff4766"); put_egg(-0.2, 0.05, 0.06, 0.16, 0.24, 0.24, "#ff6b84"); solid_can(#{ z: -0.16, w: 0.3, h: 0.14, tilt: 90, round: 0.04, color: "#ffffff" }); end_model(); }
    if model("basin") { solid_can(#{ y: 0.14, w: 0.94, h: 0.28, top: 1.08, round: 0.08, color: "#59a8f5" }); solid_can(#{ y: 0.27, w: 0.84, h: 0.06, color: "#ff7ac0" }); solid_can(#{ y: 0.45, w: 0.16, h: 0.5, round: 0.04, color: "#e4f3ff" }); solid_can(#{ y: 0.72, w: 0.3, h: 0.14, top: 1.7, round: 0.05, color: "#59a8f5" }); solid_can(#{ y: 0.79, w: 0.42, h: 0.05, color: "#ff7ac0" }); end_model(); }
    if model("rocket") { solid_can(#{ y: 0.62, w: 0.42, h: 0.7, top: 0.92, round: 0.08, color: "#f6f4ff" }); solid_can(#{ y: 1.16, w: 0.385, h: 0.42, top: 0.05, color: "#ff5068" }); put_ball(0, 0.76, 0.17, 0.2, "#48b8ff"); solid_can(#{ y: 0.36, w: 0.44, h: 0.1, round: 0.03, color: "#ff5068" }); for i in 0..3 { let a = i * 2.0944; solid_block(#{ x: sin(a) * 0.28, y: 0.3, z: cos(a) * 0.28, w: 0.07, h: 0.4, d: 0.26, turn: i * 120, round: 0.03, color: "#ffb52e" }); } end_model(); }
    if model("pad") { solid_can(#{ y: 0.05, w: 0.9, h: 0.1, round: 0.03, color: "#6a5cc8" }); solid_can(#{ y: 0.1, w: 0.62, h: 0.05, color: "#ffd76a", look: "glow" }); end_model(); }
    if model("ride") {
        solid_can(#{ y: 0.1, w: 0.94, h: 0.14, round: 0.05, color: "#ff8ac4" }); solid_can(#{ y: 0.6, w: 0.09, h: 1.0, color: "#fff2c2" });
        for i in 0..8 { let a = i * 0.7854; solid_ball(#{ x: sin(a) * 0.3, y: 1.08, z: cos(a) * 0.3, w: 0.34, h: 0.2, d: 0.46, turn: i * 45, color: if i % 2 == 0 { "#ff5f9e" } else { "#ffffff" } }); }
        solid_can(#{ y: 1.24, w: 0.72, h: 0.34, top: 0.05, color: "#ff5f9e" }); put_lamp(0, 1.46, 0, 0.15, "#ffe27a");
        for i in 0..4 { let a = i * 1.5708; solid_can(#{ x: sin(a) * 0.34, y: 0.6, z: cos(a) * 0.34, w: 0.035, h: 0.9, color: "#ffffff" }); solid_ball(#{ x: sin(a) * 0.34, y: 0.42 + i % 2 * 0.18, z: cos(a) * 0.34, w: 0.18, h: 0.2, d: 0.28, turn: i * 90 + 90, color: ["#48b8ff", "#ffd24a", "#7ad85a", "#a06bf0"][i] }); }
        end_model();
    }
    if model("plant") { solid_can(#{ y: 0.18, w: 0.46, h: 0.36, top: 1.25, round: 0.06, color: "#ff8a5c" }); solid_can(#{ y: 0.36, w: 0.62, h: 0.08, round: 0.03, color: "#ffb08a" }); for i in 0..5 { let a = i * 1.2566; solid_ball(#{ x: sin(a) * 0.17, y: 0.66, z: cos(a) * 0.17, w: 0.17, h: 0.62, d: 0.1, turn: i * 72, tilt: 28, color: ["#3fc46a", "#6fdc7a"][i % 2] }); } put_ball(0, 0.92, 0, 0.2, "#ffe27a"); end_model(); }
}
// Pale marks on the floor for which way a thing pushes
fn draw_ways(x, y, z, way, color) { let a = way * 0.0174533; for i in 0..3 { let f = 0.56 + i * 0.17; let s = 0.13 - i * 0.025; solid_ball(#{ x: x + sin(a) * f, y: y + 0.02, z: z + cos(a) * f, w: s, h: 0.03, d: s, color: color, look: "glow" }); } }

fn draw_things() {
    make_things();
    let r = if this.run == () { () } else { #{ time: this.run.time, hits: this.run.hits, won: this.run.won, front: this.run.front } };
    for i in 0..this.things.len() {
        let t = this.things[i]; let x = t[1] + 0.5; let z = t[2] + 0.5; let y = this.top_at(t[1], t[2]); let way = way_degrees(t[3]);
        let since = if r == () || r.hits[i] < 0.0 { -1.0 } else { r.time - r.hits[i] };
        switch t[0] {
            0 => {
                let push = if r == () { 0.0 } else { let k = r.time; if k < 0.25 { -0.12 * k / 0.25 } else if k < 0.42 { -0.12 + 0.36 * (k - 0.25) / 0.17 } else { 0.24 * max(1.0 - (k - 0.42) * 1.6, 0.0) } };
                let a = way * 0.0174533; let won = r != () && r.won; let hop = if won { abs(sin(this.time * 7.0)) * 0.25 } else { 0.0 };
                solid_goo(#{ name: "pusher " + i, x: x + sin(a) * push, y: y + hop, z: z + cos(a) * push, size: 0.78, color: "hero", turn: if won || r == () && this.mode != "home" { wave(0.6, i) * 14.0 } else { way }, mood: if won { "joy" } else if this.stopped != () { "surprised" } else if r != () { "happy" } else { "" }, wears: ["party_hat"] });
                if r == () { draw_ways(x, y, z, way, "#ffffff"); }
            }
            1 => { let swing = if since < 0.0 { 0.0 } else { sin(since * 11.0) * 34.0 * exp(-since * 0.7) }; solid_model("arch", #{ x: x, y: y, z: z }); solid_model("bell", #{ x: x, y: y + 1.14, z: z, roll: swing }); }
            2 => if since < 0.0 { solid_star(#{ x: x, y: y + 0.72 + wave(1.2, i) * 0.05, z: z, w: 0.56, h: 0.56, d: 0.2, turn: this.time * 60.0, color: "star", look: "glow" }); put_can(x, y + 0.015, z, 0.62, 0.03, fade("star", 0.4)); },
            3 => {
                let out = if since < 0.4 { 0.0 } else { max(0.62 - abs(since - 0.5) * 2.2, 0.0) }; let a = way * 0.0174533; let sink = if since > 0.0 && since < 0.4 { 0.04 } else { 0.0 };
                solid_model("popper", #{ x: x, y: y - sink, z: z, turn: way }); solid_model("glove", #{ x: x + sin(a) * (0.42 + out), y: y + 0.44, z: z + cos(a) * (0.42 + out), turn: way });
                if out > 0.05 { solid_can(#{ x: x + sin(a) * (0.25 + out / 2.0), y: y + 0.44, z: z + cos(a) * (0.25 + out / 2.0), w: 0.12, h: 0.2 + out, tilt: 90, turn: way, color: "#e8e6f5" }); }
                if r == () { draw_ways(x + sin(a) * 0.25, y, z + cos(a) * 0.25, way, "#ff6b84"); }
            }
            4 => {
                let away = false; if r != () { for b in this.run.live { if b.i < 0 && b.b == i { away = true; solid_goo(#{ name: "roller " + i, x: b.x, y: b.y - 0.3, z: b.z, size: 0.66, color: "roller", foot: 0, turn: way, mood: "joy", loose: 1.4, wears: ["beanie"] }); } } }
                if !away { solid_goo(#{ name: "roller " + i, x: x, y: y, z: z, size: 0.66, color: "roller", foot: 0, turn: if since >= 0.0 { way } else { 0 }, mood: if since >= 0.0 { "surprised" } else { "asleep" }, wears: ["beanie"] }); if r == () { draw_ways(x, y, z, way, "#ffb15c"); } }
            }
            5 => {
                solid_model("basin", #{ x: x, y: y, z: z });
                if since < 0.0 { for k in 0..9 { let a = (k % 3) * 2.0944 + 0.5; let u = k / 3 * 0.24 + 0.2; put_ball(x + sin(a) * u * 0.44, y + 0.84 + 0.95 * u * (1.0 - u) - u * 0.3, z + cos(a) * u * 0.44, 0.15 - u * 0.05, "#ffb0dc"); } }
                if since >= 0.0 { for k in 0..14 { let u = (since * 1.1 + k / 14.0) % 1.0; if since * 1.1 < k / 14.0 { continue; } let a = k * 2.39996; solid_ball(#{ x: x + sin(a) * u * 0.62, y: y + 0.8 + 3.6 * u * (1.0 - u) * min(since, 1.0) - u * 0.4, z: z + cos(a) * u * 0.62, size: 0.17 - u * 0.05, color: ["#ff7ac0", "#ffb0dc"][k % 2] }); } }
            }
            6 => {
                solid_model("pad", #{ x: x, y: y, z: z }); let up = if since < 0.5 { 0.0 } else { (since - 0.5) * (since - 0.5) * 3.4 }; let jig = if since > 0.0 && since < 0.6 { sin(since * 70.0) * 0.02 } else { 0.0 };
                if up < 16.0 { solid_model("rocket", #{ x: x + jig, y: y + 0.08 + up, z: z }); if since >= 0.0 { solid_can(#{ x: x, y: y + up - 0.08, z: z, w: 0.26, h: 0.44 + sin(since * 50.0) * 0.08, top: 0.0, tilt: 180, color: "#ffd24a", look: "glow" }); } }
                if since >= 0.0 && since < 2.2 { for k in 0..8 { let a = k * 0.7854; let u = min(since * 0.8, 1.0); put_ball(x + sin(a) * (0.2 + u * 0.6), y + 0.16 + u * 0.12, z + cos(a) * (0.2 + u * 0.6), 0.34 * (1.3 - since * 0.5), fade("#ffffff", 0.75 - since * 0.3)); } }
            }
            7 => { solid_model("ride", #{ x: x, y: y, z: z, turn: if since < 0.0 { 20.0 } else { 20.0 + min(since, 0.8) * 60.0 + max(since - 0.8, 0.0) * 150.0 } }); if since >= 0.0 { for k in 0..3 { let u = (since * 0.6 + k / 3.0) % 1.0; put_lamp(x + sin(u * 5.0 + k) * 0.4, y + 1.4 + u * 1.2, z, 0.16 * (1.0 - u), "#ffe27a"); } } }
            _ => solid_model("plant", #{ x: x, y: y, z: z, sway: 0.03 })
        }
    }
    // Friends who watch from beyond the frame
    let f = if r == () { () } else { r.front }; let w = this.wide * 1.0;
    let who = [["fan", ["bow"]], ["fan2", ["glasses"]], ["fan3", ["sprout"]], ["second", ["top_hat"]]];
    for i in 0..4 {
        let x = if i < 2 { w * (0.28 + i * 0.44) } else if i == 2 { -0.3 } else { w + 0.3 }; let z = if i < 2 { -0.3 } else { this.deep * 0.35 };
        let turn = if f == () { [8, -8, 50, -50][i] } else { atan(f[0] - x, f[1] - z) * 57.29578 };
        solid_goo(#{ name: "fan " + i, x: x, y: 0.2 + if r != () && r.won { abs(sin(this.time * 6.0 + i)) * 0.3 } else { 0.0 }, z: z, size: 0.62, color: who[i][0], turn: turn, mood: if r == () { if this.stopped != () { "surprised" } else { "" } } else if r.won { "joy" } else { "surprised" }, eyes: ["round", "one", "round", "slits"][i], wears: who[i][1] });
    }
}
// Where the line goes on, lights along the way for a hint, the pen, and where it stopped
fn draw_marks() {
    if this.run != () { return; }
    if this.hints > 0 && this.mode == "room" {
        let total = 0.0; for w in this.way { for i in 1..w.len() { total += distance(w[i][0], w[i][1], w[i - 1][0], w[i - 1][1]); } }
        let left = total * this.hints / 3.0; let glow = 0.0;
        for w in this.way { for i in 1..w.len() {
            let a = w[i - 1]; let b = w[i]; let long = distance(a[0], a[1], b[0], b[1]); let n = max((long / 0.5).round(), 1.0).to_int();
            for k in 0..n { if left <= 0.0 { break; } let u = (k + 0.5) / n; let x = a[0] + (b[0] - a[0]) * u; let z = a[1] + (b[1] - a[1]) * u; left -= long / n; glow += 0.5; let s = 0.17 + 0.07 * sin(this.time * 5.0 - glow); solid_ball(#{ x: x, y: this.top_at(x.floor().to_int(), z.floor().to_int()) + 0.03, z: z, w: s, h: 0.05, d: s, color: "#fff27a", look: "glow" }); }
        } }
    }
    if !this.can_build() { return; }
    if this.tool < 2 {
        for n in 0..this.lines.len() { if this.mode == "room" && n > 0 && this.lines.len() > 1 && this.stroke == () || n == this.lines.len() - 1 || n == 0 {
            let q = this.at[this.last_of(n)]; let a = q[2] * 0.0174533; let f = 0.42 + wave(2.4, 0) * 0.05; draw_ways(q[0] + sin(a) * (f - 0.42), q[3] * 0.25, q[1] + cos(a) * (f - 0.42), q[2], "#fff27a");
        } }
    }
    if this.stopped != () { let s = this.stopped; let k = 0.7 + wave(2.0, 0) * 0.08; put_can(s[0], s[1] + 0.02, s[2], k, 0.03, fade("#ff5a7a", 0.6)); put_can(s[0], s[1] + 0.03, s[2], k * 0.6, 0.03, fade("#ffffff", 0.7)); }
    if this.keys || this.pen_down {
        let p = this.pen; let y = this.top_at(p[0].floor().to_int(), p[1].floor().to_int()); let up = if this.pen_down { 0.1 } else { 0.55 };
        put_can(p[0], y + 0.02, p[1], 0.4, 0.03, fade("#ffffff", 0.8));
        solid_can(#{ x: p[0] + 0.14, y: y + up + 0.55, z: p[1] + 0.1, w: 0.17, h: 0.8, roll: 16, round: 0.03, color: if this.tool == 2 { "#ff8ab0" } else { "#ffc83d" } }); solid_can(#{ x: p[0] + 0.02, y: y + up + 0.1, z: p[1] + 0.02, w: 0.16, h: 0.18, top: 1.0, roll: 16, color: "#4a3a8a" });
    }
}

fn draw() {
    if this.on_map() { this.draw_map_scene(); this.draw_trek(); this.draw_note(0.25); this.draw_talk(); return; }
    if this.trek.screen == "slots" { this.draw_slots(); this.draw_note(0.1); this.draw_talk(); return; }
    this.look_at_it();
    this.draw_around(); this.draw_floor(); this.draw_tiles(); this.draw_things(); this.draw_marks();
    let h = view_height();
    if this.trek.screen == "home" {
        rect(0.09, 0.05, 0.82, 0.2, 0.07, paint("shade"));
        text("Domino Day", 0.5, 0.125, 0.125, "star"); text("Line them up. Knock them down.", 0.5, 0.208, 0.044, "light");
        for s in this.spots() { if s.id == "map" { draw_button(s, "Play the rooms", paint("button"), true); } else if s.id == "build" { draw_button(s, "Build your own", "teal", true); } }
        this.draw_note(0.32); this.draw_talk();
        return;
    }
    if this.trek.screen == "end" { this.draw_trek_end(#{ title: pick_word(this.trek.level + this.won, ["What a clatter!", "All fall down!", "Beautifully tipped!", "Clickety-clack!"]), good: true, stars: this.won, goo: "hero", wears: ["party_hat"], says: this.at.len() + " dominoes" + if this.won < 3 { ". Tip both stars for three!" } else { ", and both stars!" } }); this.draw_talk(); return; }
    let title = if this.mode == "room" { this.trek_title(this.name) } else { this.name };
    rect(0.17, 0.03, 0.66, 0.085, 0.042, paint("shade")); text(title, 0.5, 0.074, fits(title, 0.6, 0.05), "light");
    if this.mode == "room" && this.run == () {
        let left = this.room_left();
        rect(0.3, 0.123, 0.4, 0.062, 0.031, paint("shade")); this.little_tile(0.332, 0.13, 0.024, 0.046, "#ff8a3d"); text_left(left + " left", 0.372, 0.155, 0.04, "light");
        if this.bigs > 0 { this.little_tile(0.555, 0.127, 0.03, 0.054, "#7a5cf0"); text_left("" + max(this.bigs - this.bigs_used(), 0) + " big", 0.594, 0.155, 0.036, "light"); } else { for i in 0..2 { sign("star", 0.565 + i * 0.055, 0.131, 0.046, 0.046, "star"); } }
        if this.at.len() < 3 && this.says != () && this.says != "" { hint(this.says, h - 0.245); }
    } else if this.run != () { rect(0.3, 0.123, 0.4, 0.062, 0.031, paint("shade")); text(this.run.fell + " of " + this.at.len() + " down", 0.5, 0.155, 0.04, "light"); }
    else { rect(0.3, 0.123, 0.4, 0.062, 0.031, paint("shade")); text(this.at.len() + " dominoes", 0.5, 0.155, 0.04, "light"); if this.mode == "free" && this.at.len() < 2 { hint(["Draw a line on the floor", "Draw a line of big ones", "Rub over what you don't want", "Tap squares to raise them", "Tap squares to lower them", "Draw a wall", "Draw a pool", "Tap a square. Tap again to turn it"][min(this.tool, 7)], h - 0.45); } }
    for s in this.spots() { this.draw_spot(s); }
    this.draw_note(0.25);
    this.draw_talk();
}
fn pick_word(n, list) { list[n % list.len()] }
fn little_tile(x, y, w, h, color) { rect(x, y, w, h, w * 0.25, color); plain_rect(x, y + h * 0.24, w, h * 0.13, "#ffffffb0"); }

fn draw_spot(s) {
    let mx = s.x + s.w / 2.0; let my = s.y + s.h / 2.0;
    switch s.id {
        "map" => draw_map_button(s),
        "slots" | "home" => { rect(s.x, s.y, s.w, s.h, 0.04, paint("button")); if s.id == "home" { sign("arrow", mx - 0.032, my - 0.032, 0.064, 0.064, "light", 180); } else { for i in 0..4 { rect(s.x + 0.025 + (i % 2) * 0.038, s.y + 0.025 + (i / 2) * 0.038, 0.032, 0.032, 0.008, if i == 0 { "star" } else { "light" }); } } }
        "hint" => { rect(s.x, s.y, s.w, s.h, 0.04, if this.hints > 0 { "teal" } else { paint("button") }); oval(mx - 0.027, my - 0.04, 0.054, 0.054, "#ffe27a"); rect(mx - 0.014, my + 0.012, 0.028, 0.024, 0.006, "light"); }
        "ride" => { rect(s.x, s.y, s.w, s.h, 0.04, if this.ride { "teal" } else { paint("off") }); oval(mx - 0.042, my - 0.026, 0.084, 0.052, "light"); oval(mx - 0.02, my - 0.02, 0.04, 0.04, "ink"); }
        "push" => {
            let on = this.run != (); let ready = this.at.len() > 1;
            let words = if on { "Stand up" } else { "Push!" };
            rect(s.x, s.y, s.w, s.h, 0.055, if on { paint("off") } else if ready { "go" } else { paint("off") });
            let size = min(fits(words, s.w - 0.15, 0.068), s.h * 0.5);
            if !on { for i in 0..3 { rect(s.x + 0.032 + i * 0.026, my - 0.034 + i * 0.004, 0.015, 0.064, 0.004, ["light", "star", "light"][i], 8 + i * 12); } text(words, s.x + 0.1 + (s.w - 0.1) / 2.0, my + 0.003, size, "light"); } else { text(words, mx, my + 0.003, fits(words, s.w - 0.05, 0.06), "light"); }
        }
        "copy" => draw_button(s, "Make a copy", "teal", true),
        "rub" => { rect(s.x, s.y, s.w, s.h, 0.05, if this.tool == 2 { "teal" } else { paint("shade") }); rect(mx - 0.045, my - 0.045, 0.09, 0.05, 0.014, "#ff8ab0", -18); text(if this.tool == 2 { "Draw" } else { "Rub out" }, mx, my + 0.042, 0.034, "light"); }
        "clear" => {
            rect(s.x, s.y, s.w, s.h, if this.mode == "room" { 0.05 } else { 0.04 }, paint("shade")); let up = if this.mode == "room" { 0.02 } else { 0.0 };
            for i in 0..3 { let k = [[-0.034, 0.012, 80], [0.004, 0.006, 62], [0.036, -0.004, 40]][i]; rect(mx + k[0] - 0.011, my + k[1] - 0.03 - up, 0.022, 0.056, 0.005, ["#ff5a5f", "#ffc531", "#38aef0"][i], k[2]); }
            if this.mode == "room" { text("Clear", mx, my + 0.042, 0.034, "light"); }
        }
        "paint" => { rect(s.x, s.y, s.w, s.h, 0.04, paint("shade")); for i in 0..3 { this.little_tile(s.x + 0.018 + i * 0.03, my - 0.033, 0.025, 0.066, paint_of(this.paint, i * 3)); } }
        "land" => { let l = this.land_look(); rect(s.x, s.y, s.w, s.h, 0.04, paint("shade")); for i in 0..4 { rect(s.x + 0.024 + (i % 2) * 0.037, s.y + 0.024 + (i / 2) * 0.037, 0.035, 0.035, 0.006, if i % 3 == 0 { l.tile } else { l.wall }); } }
        "less" | "more" => { rect(s.x, s.y, s.w, s.h, 0.03, paint("shade")); sign("arrow", mx - 0.028, my - 0.028, 0.056, 0.056, "light", if s.id == "less" { 180 } else { 0 }); }
        _ => if s.id.starts_with("tool") {
            let n = parse_int(s.id.sub_string(4)); let on = this.tool == n;
            rect(s.x, s.y, s.w, s.h, 0.035, if on { paint("button") } else { paint("shade") }); if on { frame(s.x, s.y, s.w, s.h, 0.035, 0.007, "star"); }
            this.draw_tool(n, mx, s.y + 0.082, 0.1); let name = tool_short()[n]; text(name, mx, s.y + 0.172, fits(name, s.w - 0.015, 0.036), "light");
        }
    }
}
// A small picture of a tool, in a square around a place
fn draw_tool(n, x, y, s) {
    let l = this.land_look();
    switch n {
        0 => for i in 0..3 { this.little_tile(x - s * 0.42 + i * s * 0.31, y - s * 0.32, s * 0.2, s * 0.64, paint_of(this.paint, i * 3)); },
        1 => { this.little_tile(x - s * 0.4, y - s * 0.12, s * 0.2, s * 0.56, paint_of(this.paint, 0)); this.little_tile(x - s * 0.08, y - s * 0.46, s * 0.38, s * 0.9, paint_of(this.paint, 4)); },
        2 => { rect(x - s * 0.42, y - s * 0.22, s * 0.84, s * 0.44, 0.014, "#ff8ab0", -18); rect(x - s * 0.42, y - s * 0.12, s * 0.34, s * 0.44, 0.012, "light", -18); }
        3 | 4 => { for i in 0..3 { rect(x - s * 0.45 + i * s * 0.3, y + s * (0.22 - i * 0.18), s * 0.29, s * (0.22 + i * 0.18), 0.005, mix(l.tile, l.high, i * 0.4)); } sign("arrow", x - s * 0.45, y - s * 0.5, s * 0.42, s * 0.42, if n == 3 { "good" } else { "bad" }, if n == 3 { 270 } else { 90 }); }
        5 => { rect(x - s * 0.44, y - s * 0.24, s * 0.88, s * 0.5, 0.018, l.wall); rect(x - s * 0.34, y - s * 0.2, s * 0.68, s * 0.12, 0.007, l.lamp); }
        6 => pool(x - s * 0.45, y - s * 0.3, s * 0.9, s * 0.62, 0.03, l.goo),
        7 => { sign("drop", x - s * 0.36, y - s * 0.44, s * 0.72, s * 0.72, "#ffc62e"); rect(x - s * 0.42, y + s * 0.14, s * 0.84, s * 0.13, s * 0.06, "#ffdd6e"); oval(x - s * 0.1, y + s * 0.26, s * 0.2, s * 0.2, "#d9781c"); }
        8 => { rect(x - s * 0.46, y - s * 0.26, s * 0.46, s * 0.56, 0.012, "#2fb6a8"); rect(x - s * 0.04, y - s * 0.03, s * 0.2, s * 0.1, 0.002, "#e8e6f5"); oval(x + s * 0.1, y - s * 0.2, s * 0.4, s * 0.42, "#ff4766"); }
        9 => goo(#{ name: "tool sleeper", x: x - s * 0.45, y: y - s * 0.45, size: s * 0.9, color: "roller", mood: "asleep", foot: 0 }),
        10 => { rect(x - s * 0.42, y + s * 0.16, s * 0.84, s * 0.26, 0.012, "#59a8f5"); for i in 0..5 { oval(x - s * 0.4 + i * s * 0.17, y - s * [0.06, 0.3, 0.42, 0.3, 0.06][i], s * 0.14, s * 0.14, "#ff7ac0"); } rect(x - s * 0.04, y - s * 0.2, s * 0.08, s * 0.38, 0.003, "#ffb0dc"); }
        11 => { sign("drop", x - s * 0.24, y - s * 0.5, s * 0.48, s * 0.5, "#ff5068"); rect(x - s * 0.2, y - s * 0.16, s * 0.4, s * 0.44, 0.012, "#f6f4ff"); oval(x - s * 0.09, y - s * 0.08, s * 0.18, s * 0.18, "#48b8ff"); triangle(x - s * 0.14, y + s * 0.28, s * 0.28, s * 0.2, "#ffb52e"); }
        12 => { triangle(x - s * 0.46, y - s * 0.48, s * 0.92, s * 0.36, "#ff5f9e"); for i in 0..3 { rect(x - s * 0.34 + i * s * 0.3, y - s * 0.12, s * 0.06, s * 0.42, 0.002, "light"); oval(x - s * 0.4 + i * s * 0.3, y - s * 0.02 + (i % 2) * s * 0.1, s * 0.18, s * 0.18, ["#48b8ff", "#ffd24a", "#7ad85a"][i]); } rect(x - s * 0.44, y + s * 0.28, s * 0.88, s * 0.14, 0.008, "#ff8ac4"); }
        13 => goo_wearing(#{ name: "tool goo", x: x - s * 0.4, y: y - s * 0.32, size: s * 0.8, color: "hero" }, ["party_hat"]),
        _ => { sign("leaf", x - s * 0.44, y - s * 0.46, s * 0.5, s * 0.5, "#3fc46a"); sign("leaf", x - s * 0.04, y - s * 0.46, s * 0.5, s * 0.5, "#6fdc7a", 60); rect(x - s * 0.26, y + s * 0.06, s * 0.52, s * 0.36, 0.012, "#ff8a5c"); }
    }
}

// Behind the map: the land of that page, with a row of dominoes along the bottom
fn draw_map_scene() {
    let l = content("lands")[this.trek.page]; let was = this.land;
    camera(0, 6.2, 11.0, 0, 1.2, -2.0, 40);
    sky(l.sky, l.low); haze(l.low, 20, 60);
    make_tiles();
    if model("map land " + this.trek.page) {
        for r in 0..16 { for c in 0..14 { solid_block(#{ x: c - 6.5, y: -0.3, z: 6.0 - r, w: 0.985, h: 0.6, d: 0.985, round: 0.035, color: if (r + c) % 2 == 0 { l.tile } else { l.tile2 } }); } }
        for i in 0..52 { let u = i / 51.0; let z = 5.4 - u * 13.0; let x = sin(u * 8.0) * 3.6; let a = atan(cos(u * 8.0) * 3.6 * 8.0, -13.0) * 57.29578; solid_model("tile 0 " + i % 12, #{ x: x, y: 0.5, z: z, turn: a }); }
        end_model();
    }
    solid_model("map land " + this.trek.page, #{});
}

// The six rooms of one's own, each a small plan seen from above
fn draw_slots() {
    camera(0, 6.2, 11.0, 0, 1.2, -2.0, 40);
    let l = content("lands")[0]; sky(l.sky, l.low); haze(l.low, 20, 60);
    make_tiles();
    if model("map land 0") { for r in 0..16 { for c in 0..14 { solid_block(#{ x: c - 6.5, y: -0.3, z: 6.0 - r, w: 0.985, h: 0.6, d: 0.985, round: 0.035, color: if (r + c) % 2 == 0 { l.tile } else { l.tile2 } }); } } end_model(); }
    solid_model("map land 0", #{});
    rect(0.1, 0.035, 0.8, 0.12, 0.05, paint("shade")); text("Build your own", 0.5, 0.096, 0.066, "light");
    for s in this.spots() {
        if s.id.starts_with("slot") {
            let n = parse_int(s.id.sub_string(4)); rect(s.x, s.y, s.w, s.h, 0.035, paint("shade"));
            draw_plan(this.rooms[n], s.x + 0.025, s.y + 0.02, s.w - 0.05);
            text(if this.rooms[n] == "" { "Empty" } else { "Room " + (n + 1) }, s.x + s.w / 2.0, s.y + s.h - 0.03, 0.04, "light");
        } else if s.id.starts_with("idea") { draw_button(s, content("ideas")[parse_int(s.id.sub_string(4))].name, "teal", true); }
        else { draw_button(s, "Back", paint("off"), true); }
    }
    text("Or start from one of these:", 0.5, 1.075, 0.046, "light");
}
// A room from above, from its code: its floor, and a dot for some of the places its lines go through
fn draw_plan(code, x, y, w) {
    let k = w / wide_free(); let h = k * deep_free();
    let plan = unfold(code);
    if plan == () { rect(x, y, w, h, 0.02, "#ffffff22"); sign("cross", x + w / 2.0 - 0.03, y + h / 2.0 - 0.03, 0.06, 0.06, "#ffffff70", 45); return; }
    let l = content("lands")[plan.land];
    rect(x, y, w, h, 0.012, l.tile);
    for kind in ["#", "~", "1", "2", "3", "4", "5", "6"] { for b in big_boxes(plan.rows, kind) { plain_rect(x + b[0] * k, y + b[1] * k, b[2] * k, b[3] * k, switch kind { "#" => l.wall, "~" => l.goo, _ => mix(l.tile, l.high, min(0.16 + parse_int(kind) * 0.2, 1.0)) }); } }
    let all = letters();
    for n in plan.lines { let px = n.x / 100.0; let pz = n.z / 100.0; let a = n.h; for i in 0..n.s.len() { let v = all.index_of(n.s.sub_string(i, 1)); if i > 0 { let t = (v % 31 - 15) * 2; let m = (a + t / 2.0) * 0.0174533; a += t; px += sin(m) * 0.44; pz += cos(m) * 0.44; } if i % 2 == 0 { plain_oval(x + px * k - 0.005, y + pz * k - 0.005, 0.01, 0.01, paint_of(n.p, i)); } } }
    for t in plan.things { plain_oval(x + (t[1] + 0.1) * k, y + (t[2] + 0.1) * k, k * 0.8, k * 0.8, switch t[0] { 0 => "hero", 1 => "star", 3 => "#2fb6a8", 4 => "roller", _ => "#ff7ac0" }); }
}

/* ---- A demo: it draws the room's own way, and gives the first one a push ---- */

fn watch_start() { this.trek_away(); }
fn next_press() {
    let next = this.trek_demo(); if next != () { return next; }
    if this.run != () { return (); }
    if this.tries > 0 { return "next"; }
    let n = if this.at.len() < 2 { 0 } else { this.lines.len() };
    if n >= this.way.len() { return #{ act: ["spot", "push"], aim: 0.9 }; }
    if this.time < 1.5 { return ["wait", 1.0]; }
    this.look_at_it();
    let act = ["pull"];
    for p in this.way[n] { let at = on_screen(p[0], this.top_at(p[0].floor().to_int(), p[1].floor().to_int()), p[1]); act.push(at.x); act.push(at.y); }
    #{ act: act, aim: 1.4 }
}
