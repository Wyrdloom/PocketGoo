// Goo Pinball. A table is a list of parts in `content.tables`, which `lay_out` turns into walls and things to hit (for the
// engine's rolling balls) and what's drawn. The table is flat: X goes right, Z toward the flippers, and everything rolls
// that way by itself. Play moves in steps of one size, so it feels the same on every device. A part is a list, its kind first:
//   wall [[x, z], ...] thick      post x z size                 bumper x z size name
//   lane id x z                   a gap to roll through         spinner id x z turn
//   target id x z turn            drop id x z turn              (one that sinks when it's hit)
//   ice id x z size               three hits free a friend      hole id x z out_x out_z speed_x speed_z
//   ramp id [[x, y, z], ...]      a way over the table          pal name x z to_x every size
// A mission is #{ do: what kind, n: how many, says }. One tale has six of them, and a goo that's lost only starts again.

fn step() { 0.008333333 }
fn middle() { -0.425 }
fn slope() { 8.0 }

fn start(puzzle) {
    let me = #{ screen: "map", paused: false, table: 0, mode: "tale", mission: 0, got: 0, lost: 0, left: 3, score: 0, best: [0, 0, 0, 0], stars: [], reached: 1, talk: [], told: [], said: 0, time: 0.0, over: 0.0,
        balls: [], left_part: 0.0, right_part: 0.0, left_on: false, right_on: false, lane: 1.0, turned: 0.0, mill: 0.0, ready: false, power: 0.0, safe: 0.0, next: 0, springs: [true, true], down: #{}, lit: #{}, bumped: #{}, ice: #{}, spun: #{}, aims: [], trying: 0.0, saved: false, fresh_best: false, ramp_rest: 0.0, quip: (), wait: 0.0, won: 0, level: 0, wish: (), now: () };
    me.lay_out();
    me
}

/* ---- Laying a table out ---- */

fn table_data() { content("tables")[this.table] }
fn flip_x(x) { 2.0 * middle() - x }

fn put(what, solid) { this.now.solids.push(solid); this.now.what.push(what); }
fn stick(a, b, thick, kind, what) {
    let dx = b[0] - a[0]; let dz = b[1] - a[1];
    this.put(what, #{ x: (a[0] + b[0]) / 2.0, y: 0.35, z: (a[1] + b[1]) / 2.0, w: thick, h: 0.9, d: distance(0, 0, dx, dz), turn: atan(dx, dz) * 57.29578, kind: kind });
}
fn wall(points, thick, kind, what) {
    for i in 0..points.len() {
        if i > 0 { this.stick(points[i - 1], points[i], thick, kind, what); }
        this.put(what, #{ form: "can", x: points[i][0], y: 0.35, z: points[i][1], w: thick, h: 0.9, kind: kind });
    }
}

fn lay_out() {
    this.now = #{ solids: [], what: [], holes: [], ramps: [], lanes: [], spinners: [], lights: [], bumpers: [], targets: [], pals: [], posts: [], table: this.table };
    // The frame: round at the far end, with the way in on the right
    let edge = [[-5.15, 9.6]];
    for i in 0..=18 { let a = i * 10.0 * 0.0174533; edge.push([-cos(a) * 5.15, -4.0 - sin(a) * 5.15]); }
    edge.push([5.15, 9.6]);
    this.wall(edge, 0.3, "wall", #{ show: "edge" });
    this.wall([[4.15, -3.9], [4.15, 9.6]], 0.2, "wall", #{ show: "rail" });
    this.stick([5.05, -5.3], [4.2, -4.0], 0.16, "wall", #{ show: "gate" });
    let last = this.now.solids.len() - 1;
    this.now.solids[last].by = "lane"; this.now.solids[last].slide = [0, -3, 0];
    this.wall([[4.25, 8.7], [5.0, 8.7]], 0.2, "wall", #{ show: "rail" });
    // It turns a goo that comes round the far end back into the middle
    this.wall([[-4.62, -6.35], [-3.85, -5.55]], 0.2, "rubber", #{ show: "sling" });
    for side in [-1.0, 1.0] {
        let at = |x| middle() + side * x;
        this.wall([[at.call(3.74), 3.5], [at.call(3.74), 5.35], [at.call(2.5), 6.42]], 0.18, "wall", #{ show: "rail" });
        let sling = [[at.call(2.82), 3.3], [at.call(2.82), 4.75], [at.call(1.72), 5.65]];
        this.wall(sling, 0.2, "rubber", #{ show: "sling" });
        this.stick(sling[0], sling[2], 0.2, "sling", #{ show: "sling", hit: "sling", id: if side < 0.0 { "sl" } else { "sr" }, x: at.call(2.4), z: 4.6 });
        // A flipper turns about its outer end
        let long = 1.85; let down = 0.49; let pivot = [at.call(2.3), 0, 6.62];
        let name = if side < 0.0 { "left" } else { "right" };
        let twist = -58.0 * side;
        let reach = [pivot[0] - side * cos(down) * long, pivot[2] + sin(down) * long];
        this.put(#{ show: "flipper" }, #{ x: (pivot[0] + reach[0]) / 2.0, y: 0.35, z: (pivot[2] + reach[1]) / 2.0, w: long, h: 0.8, d: 0.36, turn: down * 57.29578 * side, kind: "flip", by: name, twist: twist, pivot: pivot });
        this.put(#{ show: "none" }, #{ form: "can", x: pivot[0], y: 0.35, z: pivot[2], w: 0.5, h: 0.8, kind: "flip" });
        this.put(#{ show: "none" }, #{ form: "can", x: reach[0], y: 0.35, z: reach[1], w: 0.36, h: 0.8, kind: "flip", by: name, twist: twist, pivot: pivot });
    }
    // A post between the flippers, which sends some goos back up
    this.put(#{ show: "peg", hit: "peg", id: "peg" }, #{ form: "can", x: middle(), y: 0.35, z: 8.05, w: 0.42, h: 0.9, kind: "spring" });
    let count = #{ bumper: 0 };
    for p in this.table_data().parts { this.place(p, count); }
}

fn place(p, count) {
    let now = this.now;
    switch p[0] {
        "wall" => this.wall(p[1], p[2], "wall", #{ show: "rail" }),
        "post" => { this.now.posts.push([p[1], p[2], p[3]]); this.put(#{ show: "none" }, #{ form: "can", x: p[1], y: 0.35, z: p[2], w: p[3], h: 0.9, kind: "rubber" }); }
        "bumper" => {
            let id = "b" + this.now.bumpers.len();
            this.now.bumpers.push(#{ id: id, x: p[1], z: p[2], size: p[3], name: p[4] });
            this.put(#{ show: "none", hit: "bumper", id: id, x: p[1], z: p[2] }, #{ form: "can", x: p[1], y: 0.35, z: p[2], w: p[3], h: 0.9, kind: "bumper" });
        }
        "lane" => this.now.lanes.push(#{ id: p[1], x: p[2], z: p[3] }),
        "spinner" => this.now.spinners.push(#{ id: p[1], x: p[2], z: p[3], turn: p[4], wide: p[5] ?? 0.5 }),
        "target" | "drop" | "ice" => {
            let t = #{ id: p[1], x: p[2], z: p[3], turn: if p[0] == "ice" { 0.0 } else { p[4] }, kind: p[0], size: if p[0] == "ice" { p[4] } else { 0.8 } };
            this.now.targets.push(t);
            let what = #{ show: p[0], hit: p[0], id: p[1], x: p[2], z: p[3] };
            let s = #{ x: p[2], y: 0.35, z: p[3], w: t.size, h: 0.9, d: if p[0] == "ice" { t.size } else { 0.22 }, turn: t.turn, kind: p[0] };
            if p[0] != "target" { s.by = p[1]; s.slide = [0, -3, 0]; }
            this.put(what, s);
        }
        "hole" => this.now.holes.push(#{ id: p[1], x: p[2], z: p[3], out: [p[4], p[5]], speed: [p[6], p[7]] }),
        "ramp" => {
            let a = p[2][0]; let b = p[2][1];
            let far = distance(a[0], a[2], b[0], b[2]);
            this.now.ramps.push(#{ id: p[1], points: p[2], x: a[0], z: a[2], way: [(b[0] - a[0]) / far, (b[2] - a[2]) / far] });
        }
        "pal" => {
            this.now.pals.push(#{ name: p[1], x: p[2], z: p[3], to: p[4], size: p[6], every: p[5], from: if p.len() > 7 { p[7] } else { 0 }, thing: this.now.solids.len() });
            this.put(#{ show: "none", hit: "pal", id: p[1], x: p[2], z: p[3] }, #{ form: "can", x: p[2], y: 0.35, z: p[3], w: p[6], h: 0.9, kind: "pal", slide: [p[4] - p[2], 0, 0], by: p[1] });
        }
        "mill" => {
            // Sails that turn over the table, and bat a goo along
            for i in 0..2 { this.put(#{ show: "sail", hit: "mill", id: "mill", x: p[1], z: p[2] }, #{ x: p[1], y: 0.35, z: p[2], w: p[3], h: 0.6, d: 0.2, turn: i * 90.0, kind: "rubber", by: "mill", twist: 360, pivot: [p[1], 0, p[2]] }); }
        }
        _ => {}
    }
}
fn track_name(i) { "way" + this.table + "-" + i }
fn lay_course() {
    if this.now == () || this.now.table != this.table { this.lay_out(); }
    let v = this.table + 1;
    if new_course("table", v) {
        course("table", v, #{ pull: 0, solids: this.now.solids, winds: [#{ x: 0, y: 0, z: 0, w: 40, h: 20, d: 60, push: [0, 0, slope()] }],
            kinds: #{ wall: #{ bounce: 0.42 }, rubber: #{ bounce: 0.7 }, flip: #{ bounce: 0.3 }, bumper: #{ bounce: 0.8, kick: 8.5 }, sling: #{ bounce: 0.6, kick: 7.5 }, spring: #{ bounce: 0.9, kick: 9 }, target: #{ bounce: 0.5 }, drop: #{ bounce: 0.35 }, ice: #{ bounce: 0.6, kick: 3 }, pal: #{ bounce: 0.8, kick: 7 } } });
    }
    for i in 0..this.now.ramps.len() { if track(this.track_name(i)) { for p in this.now.ramps[i].points { track_point(p[0], p[1], p[2]); } end_track(); } }
}

/* ---- A game ---- */

fn begin(table, mode) {
    this.table = table; this.mode = mode; this.screen = "play"; this.paused = false;
    this.mission = 0; this.got = 0; this.lost = 0; this.left = 3; this.score = 0; this.level = 0; this.won = 0; this.over = 0.0;
    this.balls = []; this.down = #{}; this.lit = #{}; this.bumped = #{}; this.ice = #{}; this.spun = #{}; this.quip = (); this.wait = 0.0; this.turned = 0.0;
    this.trying = 0.0; this.saved = false; this.lay_out();
    if mode == "party" { this.next_wish(); }
    this.to_lane();
    this.tell(if mode == "party" { "party" } else { "table" + table });
}
fn to_lane() {
    this.next += 1;
    this.balls.push(#{ x: 4.6, y: 0.3, z: 8.2, vx: 0.0, vy: 0.0, vz: 0.0, size: 0.6, mode: "lane", n: this.next, hurt: 0.0, still: 0.0 });
    this.power = 0.0; this.ready = false; this.lane = 1.0; this.springs = [true, true];
}
// What to do now
fn task() { if this.mode == "party" { this.wish } else { let all = this.table_data().missions; all[min(this.mission, all.len() - 1)] } }
fn next_wish() {
    let kinds = this.table_data().party;
    let one = ();
    // (Never the same twice in a row)
    for i in 0..8 { one = pick(kinds); if this.wish == () || one[0] != this.wish["do"] { break; } }
    this.wish = #{ "do": one[0], n: one[1] + (one[1] * this.level / 6), says: one[2], shut: one.len() > 3 };
    this.got = 0;
}
fn playing() { let n = 0; for b in this.balls { if b.mode != "lane" { n += 1; } } n }

/* ---- Time ---- */

fn on_frame(seconds) {
    if demo() { this.demo_frame(seconds); }
    if this.talk_frame(seconds) { return true; }
    if this.screen != "play" { return demo(); }
    this.lay_course();
    this.look_hands();
    this.aims = this.wanted().map(|w| [w[1], w[2]]);
    this.over = min(this.over + seconds, 0.05);
    while this.over >= step() && this.screen == "play" { this.over -= step(); this.one_step(); }
    if this.quip != () { this.quip[2] -= seconds; if this.quip[2] <= 0.0 { this.quip = (); } }
    true
}

// How far along a pal is. One who isn't on the table yet waits far off it
fn pal_part(p, time) { if this.mode == "tale" && this.mission < p.from { -9.0 } else { 0.5 - 0.5 * cos(time / p.every * 6.283185) } }
// Everything the task wants, as [kind, x, z, how far its arrow is], in the parts' order
fn wanted() {
    let want = this.task()["do"]; let list = [];
    switch want {
        "lane" => for l in this.now.lanes { if !this.lit.contains(l.id) { list.push([want, l.x, l.z, 0.95]); } },
        "bumper" => for b in this.now.bumpers { list.push([want, b.x, b.z, b.size * 0.5 + 0.55]); },
        "hole" => for h in this.now.holes { if this.hole_open(h) { list.push([want, h.x, h.z, 1.15]); } },
        "ramp" => for r in this.now.ramps { list.push([want, r.x, r.z, 1.0]); },
        "spinner" => for s in this.now.spinners { list.push([want, s.x, s.z, 0.9]); },
        "mill" => { let m = this.mill_at(); list.push([want, m[0], m[1], 1.6]); }
        "pal" => {}
        _ => for p in this.now.targets { if p.kind == want && !this.lit.contains(p.id) && !this.down.contains(p.id) { list.push([want, p.x, p.z, if want == "ice" { 1.2 } else { 0.75 }]); } }
    }
    list
}
// A goo on its way up leans a little toward what's wanted, when it's nearly going there already
fn lean(b, dt) {
    // (The longer a task takes, the more it helps)
    let help = min(this.trying / 30.0, 4.0);
    let best = 0.55 + help * 0.12; let turn = 0.0;
    for a in this.aims {
        if a[1] > b.z - 0.8 { continue; }
        let off = atan(a[0] - b.x, b.z - a[1]) - atan(b.vx, -b.vz);
        if abs(off) < best { best = abs(off); turn = off; }
    }
    if turn == 0.0 { return b; }
    turn = limit(turn, -dt * (1.2 + help), dt * (1.2 + help));
    let vx = b.vx * cos(turn) - b.vz * sin(turn); b.vz = b.vz * cos(turn) + b.vx * sin(turn); b.vx = vx;
    b
}

// Both sides of the screen are flippers, and so are the keys
fn look_hands() {
    let l = held("ArrowLeft") || held("a") || held("z"); let r = held("ArrowRight") || held("d") || held("m");
    for f in fingers() { if f.x < 0.5 { l = true; } else { r = true; } }
    if held(" ") || held("ArrowDown") { if this.waiting() { r = true; } }
    if demo() { l = this.auto.hands[0]; r = this.auto.hands[1]; }
    if (l && !this.left_on) || (r && !this.right_on) {
        sound("flip");
        // The lights in the lanes move along with every flip
let n = this.now.lanes.len();
        if n > 1 {
            let was = []; for l in this.now.lanes { was.push(this.lit.contains(l.id)); }
            let by = if r && !this.right_on { n - 1 } else { 1 };
            for i in 0..n { let id = this.now.lanes[i].id; if was[(i + by) % n] { this.lit[id] = true; } else { this.lit.remove(id); } }
        }
    }
    this.left_on = l; this.right_on = r;
}
fn waiting() { for b in this.balls { if b.mode == "lane" { return true; } } false }

fn one_step() {
    let dt = step();
    this.time += dt; this.trying += dt;
    this.safe = max(this.safe - dt, 0.0); this.ramp_rest = max(this.ramp_rest - dt, 0.0);
    let left = [this.left_part, limit(this.left_part + if this.left_on { dt / 0.055 } else { -dt / 0.1 }, 0.0, 1.0)];
    let right = [this.right_part, limit(this.right_part + if this.right_on { dt / 0.055 } else { -dt / 0.1 }, 0.0, 1.0)];
    this.left_part = left[1]; this.right_part = right[1];
    let mill = [this.mill, this.mill];
    if this.mill_turns() { mill[1] += dt * 0.42; this.mill = mill[1]; }
    this.launch(dt);
    let moved = #{ left: left, right: right, lane: this.lane, mill: mill };
    for p in this.now.pals { let now = this.pal_part(p, this.time); moved[p.name] = if now < 0.0 { now } else { [this.pal_part(p, this.time - dt), now] }; }
    for id in this.down.keys() { this.down[id] = max(this.down[id] - dt * 5.0, if this.down[id] > 0.0 { 0.0001 } else { 0.0 }); moved[id] = 1.0 - this.down[id]; }
    for id in this.bumped.keys() { this.bumped[id] = max(this.bumped[id] - dt * 4.0, 0.0); }
    for id in this.spun.keys() { let s = this.spun[id]; this.spun[id] = [s[0] + s[1] * dt, s[1] * (1.0 - dt * 1.3)]; }
    if this.wait > 0.0 { this.wait -= dt; if this.wait <= 0.0 { this.raise(); } }
    // Those on the table roll. The rest are on a ramp, in a hole, or waiting
    let rolling = []; let rest = [];
    for b in this.balls { if b.mode == "play" { rolling.push(b); } else { rest.push(b); } }
    if rolling.len() > 0 { rolling = roll(rolling, "table", this.time, dt, true, moved); }
    this.balls = rest;
    for b in rolling { this.after_roll(b, dt); }
    for i in 0..this.balls.len() { if this.balls[i].mode == "ride" { this.ride(i, dt); } else if this.balls[i].mode == "hole" { this.in_hole(i, dt); } }
    let gone = this.balls.filter(|b| b.mode == "gone").len();
    if gone > 0 { this.balls = this.balls.filter(|b| b.mode != "gone"); this.lose(); }
}
fn mill_turns() { this.table == 0 && (this.mode == "party" || this.mission >= 3) }

fn launch(dt) {
    for i in 0..this.balls.len() {
        if this.balls[i].mode != "lane" { continue; }
        let on = this.left_on || this.right_on;
        // (A finger that was still down from before doesn't count)
        if !on { if this.ready && this.power > 0.0 { this.balls[i].mode = "play"; this.balls[i].vz = -(16.2 + this.power * 6.0); this.balls[i].vx = 0.0; this.balls[i].z = 8.2; this.power = 0.0; this.lane = 1.0; if !this.saved { this.safe = 12.0; } sound("launch"); } this.ready = true; }
        else if this.ready { this.power = min(max(this.power, 0.05) + dt * 1.1, 1.0); }
        return;
    }
}

fn after_roll(b, dt) {
    let fast = distance(0, 0, b.vx, b.vz);
    if fast > 25.0 { b.vx *= 25.0 / fast; b.vz *= 25.0 / fast; }
    let slow = 1.0 - dt * 0.12; b.vx *= slow; b.vz *= slow;
    b.y = 0.3; b.vy = 0.0;
    b.hurt = max((b.hurt ?? 0.0) - dt * 4.0, 0.0);
    if b.vz < -4.0 && b.x < 3.8 { b = this.lean(b, dt); }
    if b.x < 3.7 && this.lane > 0.0 && b.z < 0.0 { this.lane = 0.0; sound("gate"); }
    if b.x > 4.25 && b.z > 7.9 && b.vz > 0.0 {
        // It came back down the way in, so it's sent again
        b.mode = "lane"; b.x = 4.6; b.z = 8.2; b.vx = 0.0; b.vz = 0.0; this.power = 0.0; this.ready = false; this.lane = 1.0; this.balls.push(b); return;
    }
    if b.thing >= 0 && b.hit > 0.8 {
        let what = this.now.what[b.thing];
        b.hurt = min(b.hit / 12.0, 1.0);
        if what.hit == "peg" { b.vx += (random() - 0.5) * 9.0; b.vz *= 0.6 + random() * 0.4; sound("spring"); } else if what.hit != () { this.struck(what, b); } else if b.hit > 3.0 { sound("knock"); }
    }
    // Lanes, spinners, holes, and ramps have nothing to bump
    for l in this.now.lanes { if abs(b.x - l.x) < 0.55 && (b.z - l.z) * (b.z - b.vz * dt - l.z) <= 0.0 { this.through(l, b); } }
    for s in this.now.spinners {
        let c = cos(s.turn * 0.0174533); let d = sin(s.turn * 0.0174533);
        let now = (b.x - s.x) * d + (b.z - s.z) * c; let was = now - (b.vx * d + b.vz * c) * dt;
        if now * was <= 0.0 && abs((b.x - s.x) * c - (b.z - s.z) * d) < s.wide { this.spun[s.id] = [if this.spun[s.id] == () { 0.0 } else { this.spun[s.id][0] }, (b.vx * d + b.vz * c) * 90.0]; let n = 1 + (abs(b.vz) / 7.0).to_int(); this.earn(40 * n); sound("spin"); for i in 0..n { this.count("spinner", s.x, s.z); } }
    }
    for h in this.now.holes {
        if distance(b.x, b.z, h.x, h.z) < 0.42 && this.hole_open(h) { b.mode = "hole"; b.hole = h.id; b.count = 0.9; b.x = h.x; b.z = h.z; b.vx = 0.0; b.vz = 0.0; sound("hole"); this.earn(300); this.balls.push(b); this.count("hole", h.x, h.z); return; }
    }
    if this.ramp_open() { for i in 0..this.now.ramps.len() {
        let r = this.now.ramps[i];
        let ahead = (b.x - r.x) * r.way[0] + (b.z - r.z) * r.way[1];
        if abs(ahead) < 0.32 && abs((b.x - r.x) * r.way[1] - (b.z - r.z) * r.way[0]) < 0.5 {
            let v = b.vx * r.way[0] + b.vz * r.way[1];
            if v > 3.0 { b.mode = "ride"; b.way = i; b.far = 0.05; b.v = v; b.top = false; sound("ramp"); this.balls.push(b); return; }
        }
    } }
    // A spring at each side sends a goo back up, once until the next task
    if b.z > 7.6 && b.vz > 0.0 && abs(b.x - middle()) > 3.3 {
        let side = if b.x < middle() { 0 } else { 1 };
        if this.springs[side] { this.springs[side] = false; b.vz = -16.5; b.vx = 0.0; b.hurt = 1.0; sound("spring"); this.bumped["spring" + side] = 1.0; this.balls.push(b); return; }
    }
    if b.z > 9.2 { this.gone(b); return; }
    // Nothing ever lies still but on a flipper that's held up, and there not for long
    let kept = (this.left_on || this.right_on) && b.z > 5.0;
    b.still = if distance(0, 0, b.vx, b.vz) < 0.5 { (b.still ?? 0.0) + dt } else { max((b.still ?? 0.0) - dt * 0.5, 0.0) };
    if b.still > if kept { 8.0 } else { 0.8 } { b.vx += (random() - 0.5) * 7.0; b.vz -= 3.0 + random() * 4.0; b.still = 0.0; sound("knock"); }
    this.balls.push(b);
}
// A ramp rests a while after each ride, so there's more to do than go round and round
fn ramp_open() { this.task().shut != true && this.ramp_rest <= 0.0 || this.task()["do"] == "ramp" }
// The King's throne is behind his door
fn hole_open(h) { if h.id != "throne" { return true; } for t in this.now.targets { if t.kind == "drop" && !this.down.contains(t.id) { return false; } } true }

fn ride(i, dt) {
    let b = this.balls[i];
    let r = this.now.ramps[b.way]; let name = this.track_name(b.way);
    let long = track_long(name);
    let at = track_at(name, limit(b.far, 0.0, long));
    b.v += (at.ahead[2] * 3.0 - at.ahead[1] * 15.0) * dt;
    if b.far > long * 0.35 { b.top = true; }
    if b.top { b.v = limit(b.v, 6.5, 13.0); }
    b.far += b.v * dt;
    b.x = at.x; b.y = at.y + 0.3; b.z = at.z;
    if b.far < 0.0 { b.mode = "play"; b.vx = -r.way[0] * 4.0; b.vz = -r.way[1] * 4.0; b.x = r.x - r.way[0] * 0.4; b.z = r.z - r.way[1] * 0.4; b.y = 0.3; }
    else if b.far >= long {
        b.mode = "play"; b.vx = at.ahead[0] * 3.0; b.vz = max(at.ahead[2] * 3.0, 0.5); b.y = 0.3;
        sound("ramp done"); this.earn(500); this.ramp_rest = 14.0; this.count("ramp", r.x, r.z);
    }
    this.balls[i] = b;
}
fn in_hole(i, dt) {
    let b = this.balls[i];
    b.count -= dt;
    if b.count <= 0.0 { for h in this.now.holes { if h.id == b.hole { b.mode = "play"; b.x = h.out[0]; b.z = h.out[1]; b.vx = h.speed[0] + random() - 0.5; b.vz = h.speed[1]; sound("pop"); } } }
    this.balls[i] = b;
}

/* ---- What happens when something is hit ---- */

fn earn(n) { this.score += n; }
fn show_at(words, x, z) { look_here(); rise_at(words, x, 1.0, z, 0.05, "light"); }
fn sparks(x, z, color, n) { look_here(); let at = on_screen(x, 0.6, z); if at != () { burst(at.x, at.y, color, n); } }

fn struck(what, b) {
    let id = what.id;
    if id != () && (this.bumped[id] ?? 0.0) > 0.75 { return; }
    this.bumped[id] = 1.0;
    switch what.hit {
        "bumper" => { this.earn(20); sound("bumper"); this.sparks(what.x, what.z, "light", 6); this.count("bumper", what.x, what.z); }
        "sling" => { this.earn(5); sound("sling"); }
        "mill" => { this.earn(30); this.count("mill", what.x, what.z); sound("knock"); }
        "pal" => { this.earn(100); sound("pal"); this.sparks(b.x, b.z, "star", 10); this.count("pal", b.x, b.z); }
        "target" => {
            this.earn(50); sound("target"); this.sparks(what.x, what.z, "star", 6);
            if !this.lit.contains(id) { this.lit[id] = true; this.count("target", what.x, what.z); this.all_lit("target"); }
        }
        "drop" => {
            if this.down.contains(id) { return; }
            this.down[id] = 1.0; this.earn(100); sound("drop"); this.sparks(what.x, what.z, "light", 12); this.count("drop", what.x, what.z);
            let up = 0; for t in this.now.targets { if t.kind == "drop" && !this.down.contains(t.id) { up += 1; } }
            if up == 0 { this.earn(500); sound("all"); if this.table != 3 { this.wait = 1.2; } }
        }
        "ice" => {
            if this.down.contains(id) { return; }
            this.ice[id] = (this.ice[id] ?? 0) + 1; this.earn(50); sound("ice"); this.sparks(what.x, what.z, "light", 10);
            if this.ice[id] >= 3 { this.free(what); }
        }
        _ => {}
    }
}
// A friend comes out of the ice, and plays along
fn free(what) {
    this.down[what.id] = 1.0; this.earn(500); sound("all"); this.sparks(what.x, what.z, "light", 26);
    if this.balls.len() < 4 { this.next += 1; this.balls.push(#{ x: what.x, y: 0.3, z: what.z + 0.2, vx: random() * 4.0 - 2.0, vy: 0.0, vz: 3.0, size: 0.6, mode: "play", n: this.next, friend: true, hurt: 0.0, still: 0.0 }); }
    this.safe = max(this.safe, 6.0);
    this.count("ice", what.x, what.z);
}
fn through(l, b) {
    this.earn(50); sound("lane"); this.bumped[l.id] = 1.0;
    if !this.lit.contains(l.id) { this.lit[l.id] = true; this.count("lane", l.x, l.z); this.all_lit("lane"); }
}
// Once all of a kind are lit, they go out again, for next time
fn all_lit(kind) {
    let all = if kind == "lane" { this.now.lanes } else { this.now.targets.filter(|t| t.kind == "target") };
    for l in all { if !this.lit.contains(l.id) { return; } }
    this.earn(500); sound("all");
    // (The lamps in the castle stay lit once they're all found)
    if this.table == 3 && kind == "target" && this.mode == "tale" { return; }
    for l in all { this.lit.remove(l.id); }
}
fn raise() { for t in this.now.targets { if t.kind == "drop" { this.down.remove(t.id); } } sound("gate"); }

fn count(kind, x, z) {
    let m = this.task();
    if m["do"] != kind || this.screen != "play" { return; }
    this.got += 1; this.trying = max(this.trying - 30.0, 0.0);
    this.show_at(if this.got >= m.n { "Yes!" } else { this.got + " of " + m.n }, x, z);
    if this.got >= m.n { this.mission_done(); }
}
fn mission_done() {
    this.earn(1000 * (1 + this.level)); sound("mission"); this.got = 0; this.trying = 0.0; this.springs = [true, true];
    fireworks(["star", "hero", "good", "light"], 0.7);
    if this.mode == "party" {
        this.level += 1;
        if this.level % 3 == 0 && this.left < 5 { this.left += 1; this.quip = [this.table_data().host, "One more goo for you!", 3.0]; } else { this.quip = [this.table_data().host, pick(content("cheers")), 2.5]; }
        this.set_table_again();
        this.next_wish();
        return;
    }
    this.mission += 1;
    let all = this.table_data().missions;
    if this.mission >= all.len() { this.tale_done(); return; }
    this.quip = [this.table_data().host, all[this.mission].quip, 4.5];
    this.set_table_again();
}
// What the next task needs is there again
fn set_table_again() {
    let m = this.task();
    for l in this.now.lanes { this.lit.remove(l.id); }
    if this.table != 3 || this.mode == "party" { for t in this.now.targets { if t.kind == "target" { this.lit.remove(t.id); } } }
    for t in this.now.targets { if t.kind == "ice" { this.down.remove(t.id); this.ice.remove(t.id); } }
    // (The castle's door stays down once it was knocked on)
    if this.table != 3 || this.mode == "party" || m["do"] == "drop" { this.wait = 0.8; }
}
fn stars_for(lost) { let s = this.table_data().stars; if lost <= s[0] { 3 } else if lost <= s[1] { 2 } else { 1 } }
fn tale_done() {
    this.won = this.stars_for(this.lost);
    while this.stars.len() <= this.table { this.stars.push(0); }
    this.stars[this.table] = max(this.stars[this.table], this.won);
    this.reached = max(this.reached, min(this.table + 2, 5));
    this.best[this.table] = max(this.best[this.table], this.score);
    this.screen = "end"; sound("win");
    this.tell("done" + this.table);
}

// A goo went between the flippers
fn gone(b) {
    if this.safe > 0.0 && b.friend != true {
        // So soon after it was sent, it floats back in a bubble, once
        this.saved = true;
        b.mode = "lane"; b.x = 4.6; b.z = 8.2; b.vx = 0.0; b.vz = 0.0; this.power = 0.0; this.ready = false; this.lane = 1.0;
        this.quip = [this.table_data().host, "Too soon! That one didn't count.", 2.5]; sound("saved"); this.balls.push(b); return;
    }
    b.mode = "gone"; this.balls.push(b);
}
fn lose() {
    if this.balls.len() > 0 { return; }
    this.saved = false;
    sound("lost");
    if this.mode == "party" {
        this.left -= 1;
        if this.left <= 0 { this.screen = "end"; this.fresh_best = this.score > this.best[this.table]; this.best[this.table] = max(this.best[this.table], this.score); return; }
        this.quip = [this.table_data().host, if this.left == 1 { "Last goo. Take your time." } else { counted(this.left, "goo") + " left." }, 3.0];
    } else {
        this.lost += 1;
        this.quip = [this.table_data().host, content("oops")[this.lost % content("oops").len()], 3.0];
    }
    this.to_lane();
}

/* ---- Pressing things ---- */

fn map_data() {
    let names = []; for t in content("tables") { names.push(t.name); }
    #{ title: "Goo Pinball", places: [[0.27, 1.12], [0.7, 0.92], [0.3, 0.68], [0.68, 0.45]], names: names, stars: this.stars, reached: min(this.reached, 4), now: this.reached, each: "Table", size: 0.19 }
}
fn end_buttons() {
    if this.mode == "party" { [["again", "Again"], ["map", "Tables"]] }
    else if this.table < 3 { [["on", "Next Table"], ["again", "Again"], ["map", "Map"]] }
    else { [["party", "Three Goos"], ["again", "Again"], ["map", "Map"]] }
}
fn parties() { min(this.stars.len(), 4) }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.screen == "end" { return card_spots(this.end_buttons()); }
    if this.screen == "map" {
        let all = map_spots(this.map_data()).filter(|s| s.id != "close");
        let h = view_height();
        // Three goos for the best score, on a table whose tale is told
        for i in 0..this.parties() { let p = this.map_data().places[i]; all.push(#{ id: "party" + i, x: if p[0] < 0.5 { p[0] + 0.12 } else { p[0] - 0.42 }, y: p[1] + 0.015, w: 0.3, h: 0.085, label: "Three goos on " + content("tables")[i].name + ", for the best score" }); }
        // (A game that the map only covers waits for you)
        if this.paused { all.push(#{ id: "close", x: 0.05, y: h - 0.17, w: 0.43, h: 0.13, label: "Back to your game" }); }
        all.push(#{ id: "play", x: if this.paused { 0.52 } else { 0.2 }, y: h - 0.17, w: if this.paused { 0.43 } else { 0.6 }, h: 0.13, label: "Play " + content("tables")[min(this.reached, 4) - 1].name });
        return all;
    }
    [#{ id: "map", x: 0.03, y: 0.03, w: 0.11, h: 0.11, label: "The tables" }]
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    sound("tap");
    if id == "map" { this.paused = this.screen == "play"; this.screen = "map"; return "keep"; }
    if id == "close" { if this.paused { this.paused = false; this.screen = "play"; } return "keep"; }
    if id == "play" { this.begin(min(this.reached, 4) - 1, "tale"); return "fresh"; }
    if id == "again" { this.begin(this.table, this.mode); return "fresh"; }
    if id == "on" { this.begin(min(this.table + 1, 3), "tale"); return "fresh"; }
    if id == "party" { this.begin(this.table, "party"); return "fresh"; }
    if id.starts_with("party") { let i = parse_int(id.sub_string(5)); if i >= this.parties() { return false; } this.begin(i, "party"); return "fresh"; }
    let n = map_choice(this.map_data(), id);
    if n > 0 { this.begin(n - 1, "tale"); return "fresh"; }
    false
}
fn on_press(x, y) { this.screen == "play" }
fn on_key(key) {
    if this.talk_key(key) { return true; }
    let act = key == " " || key == "Enter";
    if this.screen == "map" { if this.paused && (act || key == "Escape") { return this.on_spot("close"); } return if act { this.on_spot("play") } else { false }; }
    if this.screen == "end" { if act { return this.on_spot(this.end_buttons()[0][0]); } if key == "r" { return this.on_spot("again"); } if key == "Escape" { return this.on_spot("map"); } return false; }
    if key == "Escape" { return this.on_spot("map"); }
    ["ArrowLeft", "ArrowRight", "a", "d", "z", "m", " ", "ArrowDown"].contains(key)
}

fn status() { if this.screen != "play" { return ""; } let m = this.task(); m.says + ": " + this.got + " of " + m.n }
fn score() { if this.screen == "map" { 0 } else { this.score } }
fn finished() { false }
fn share() {
    if this.mode == "party" && this.score > 0 { return "I scored " + short(this.score) + " with three goos on " + this.table_data().name + " in Goo Pinball!"; }
    let sum = 0; for s in this.stars { sum += s; }
    if sum == 0 { "" } else { sum + " of 12 stars in Goo Pinball!" }
}

/* ---- Drawing ---- */

fn look_here() { camera(-0.05, 26.5, 13.7, -0.05, 0, 0.35, 27.6); }

fn draw() {
    if this.screen == "map" { this.draw_map(); this.draw_talk(); return; }
    this.lay_course();
    let t = this.table_data();
    look_here();
    sky(t.sky[0], t.sky[1]); haze(t.sky[1], 40, 90);
    sunlight(t.sun[0], t.sun[1], t.sun[2], t.sun[3]);
    if model("table" + this.table) { this.draw_still(t); end_model(); }
    solid_model("table" + this.table, #{ x: 0, y: 0, z: 0 });
    this.draw_lights(t);
    this.draw_parts(t);
    this.draw_balls(t);
    this.draw_words(t);
    this.draw_demo();
    this.draw_talk();
}

fn draw_still(t) {
    // The land around it, then the table on top
    solid_block(#{ x: 0, y: -1.6, z: 0, w: 70, h: 2.2, d: 70, color: t.ground, look: t.ground_look });
    solid_block(#{ x: 0, y: -0.28, z: 0.3, w: 11.2, h: 0.5, d: 20.2, round: 0.24, color: t.frame });
    solid_block(#{ x: 0, y: -0.06, z: 0.3, w: 10.6, h: 0.12, d: 19.6, round: 0.05, color: t.floor });
    // A paler field inside a deep border
    solid_block(#{ x: middle(), y: 0.0, z: 2.9, w: 8.0, h: 0.008, d: 13.4, round: 0.0, color: mix(t.floor, t.inlay, 0.45) });
    solid_can(#{ x: middle(), y: 0.0, z: -3.6, w: 8.0, h: 0.008, color: mix(t.floor, t.inlay, 0.45) });
    // Inlays: rings around the middle, and rays from the flippers
    for i in 0..4 { solid_can(#{ x: middle(), y: 0.004 + i * 0.004, z: -3.4, w: 7.6 - i * 1.7, h: 0.012, color: if i % 2 == 0 { t.inlay } else { t.floor } }); }
    for i in 0..7 { let a = (i - 3) * 0.3; solid_block(#{ x: middle() + sin(a) * 4.6, y: 0.003, z: 7.2 - cos(a) * 4.6, w: 0.16, h: 0.012, d: 4.2, turn: -a * 57.29578, color: t.inlay }); }
    // Stars down the middle, which light up nothing and fill the bare part
    for i in 0..4 { solid_star(#{ x: middle() + [-1.7, 1.7, -0.85, 0.85][i], y: 0.012, z: [2.6, 2.6, 4.2, 4.2][i], w: 1.0 - (i / 2) * 0.25, h: 1.0 - (i / 2) * 0.25, d: 0.012, tilt: -90, color: mix(t.inlay, t.trim, 0.3) }); }
    solid_star(#{ x: middle(), y: 0.012, z: 1.2, w: 1.5, h: 1.5, d: 0.012, tilt: -90, color: mix(t.inlay, t.sling, 0.45) });
    solid_block(#{ x: 4.6, y: 0.006, z: 2.6, w: 0.75, h: 0.016, d: 12.2, color: t.inlay });
    for i in 0..5 { for s in [-1, 1] { solid_block(#{ x: 4.6 + s * 0.13, y: 0.018, z: 6.4 - i * 2.2, w: 0.42, h: 0.016, d: 0.13, turn: s * -40.0, color: t.trim }); } }
    let k = 0;
    for i in 0..this.now.solids.len() {
        let s = this.now.solids[i]; let what = this.now.what[i];
        if s.by != () || s.slide != () { continue; }
        k += 1;
        let map = #{ x: s.x, y: 0.32, z: s.z, w: s.w, h: 0.64, turn: s.turn ?? 0, color: t.rail };
        switch what.show {
            "edge" => { map.w += 0.16; map.h = 0.9; map.y = 0.4; if s.form == "can" { map.round = 0.08; solid_can(map); } else { map.d = s.d; solid_block(map); } }
            "rail" => { if s.form == "can" { map.round = 0.05; solid_can(map); map.y = 0.67; map.h = 0.07; map.w *= 0.8; map.color = t.trim; solid_can(map); } else { map.d = s.d; solid_block(map); map.y = 0.67; map.h = 0.07; map.w *= 0.8; map.color = t.trim; solid_block(map); } }
            "peg" => { map.color = t.trim; map.round = 0.08; solid_can(map); map.w += 0.12; map.h = 0.2; map.y = 0.4; map.color = t.sling; solid_can(map); }
            "sling" => { map.color = t.sling; map.y = 0.4; map.h = 0.3; if s.form == "can" { map.w += 0.1; map.round = 0.1; solid_can(map); } else { map.d = s.d; solid_block(map); } }
            _ => {}
        }
    }
    // A trim of light along the frame
    for i in 0..18 { let a = (i * 10.0 + 5.0) * 0.0174533; solid_ball(#{ x: -cos(a) * 5.15, y: 0.92, z: -4.0 - sin(a) * 5.15, size: 0.2, color: if i % 2 == 0 { t.lamp } else { t.trim }, look: "glow" }); }
    for i in 0..9 { for s in [-1, 1] { solid_ball(#{ x: s * 5.15, y: 0.92, z: -3.0 + i * 1.5, size: 0.2, color: if i % 2 == 0 { t.lamp } else { t.trim }, look: "glow" }); } }
    for s in [-1, 1] {
        // What fills the slings, and where the flippers turn
        let at = |x| middle() + s * x;
        solid_block(#{ x: at.call(2.52), y: 0.2, z: 4.45, w: 0.44, h: 0.4, d: 1.1, turn: s * -8.0, round: 0.12, color: fade(t.sling, 0.6), look: "jelly" });
    }
    for p in this.now.posts { solid_can(#{ x: p[0], y: 0.35, z: p[1], w: p[2], h: 0.7, round: 0.08, color: t.trim }); solid_can(#{ x: p[0], y: 0.4, z: p[1], w: p[2] + 0.12, h: 0.18, round: 0.08, color: t.sling }); }
    for h in this.now.holes {
        solid_can(#{ x: h.x, y: 0.02, z: h.z, w: 1.24, h: 0.08, round: 0.03, color: t.trim }); solid_can(#{ x: h.x, y: 0.03, z: h.z, w: 0.96, h: 0.08, color: "#160f2c" });
        if distance(h.x, h.z, h.out[0], h.out[1]) > 1.0 { solid_can(#{ x: h.out[0], y: 0.02, z: h.out[1], w: 1.0, h: 0.06, round: 0.03, color: t.trim }); solid_can(#{ x: h.out[0], y: 0.03, z: h.out[1], w: 0.76, h: 0.06, color: "#160f2c" }); }
    }
    for i in 0..this.now.ramps.len() {
        solid_track(this.track_name(i), #{ wide: 0.8, rail: 0.13, color: t.ramp, floor: fade(t.ramp, 0.4), walls: 0.2, ties: 1.4, tie: t.trim, legs: 4.5, leg: t.rail, ground: 0 });
    }
    this.scenery(t);
}

fn scenery(t) {
    let k = 0;
    for s in t.scenery {
        k += 1; let x = s[1]; let z = s[2]; let w = s[3];
        switch s[0] {
            "tree" => solid_tree(#{ x: x, y: -0.5, z: z, w: 2.4 * w, h: 3.4 * w, color: s[4], trunk: "#8a5a3c", seed: k }),
            "pine" => { solid_tree(#{ x: x, y: -0.5, z: z, w: 2.2 * w, h: 4.0 * w, color: s[4], trunk: "#6a4a3c", seed: k, kind: "pine" }); solid_ball(#{ x: x, y: -0.5, z: z + 0.5, w: 2.4 * w, h: 0.6, d: 1.6, color: "#ffffff" }); }
            "rock" => { solid_can(#{ x: x, y: -0.5 + w * 0.5, z: z, w: 2.2 * w, h: w, round: 0.2, color: s[4], look: "stone" }); solid_can(#{ x: x + 0.1, y: -0.4 + w * 1.3, z: z, w: 1.5 * w, h: w * 0.8, round: 0.2, color: s[4], look: "stone" }); }
            "cactus" => { solid_can(#{ x: x, y: 0.9 * w, z: z, w: 0.8 * w, h: 2.8 * w, round: 0.38 * w, color: s[4] }); for i in [-1, 1] { solid_ball(#{ x: x + i * 0.6 * w, y: (0.9 + i * 0.25) * w, z: z, w: 0.9 * w, h: 0.44 * w, d: 0.44 * w, color: s[4] }); solid_can(#{ x: x + i * 0.85 * w, y: (1.35 + i * 0.25) * w, z: z, w: 0.46 * w, h: 1.0 * w, round: 0.22 * w, color: s[4] }); } solid_ball(#{ x: x, y: 2.4 * w, z: z, size: 0.4 * w, color: "#ff7fa8" }); }
            "crystal" => for i in 0..3 { solid_can(#{ x: x + (i - 1) * 0.5 * w, y: 0.3 + (i % 2) * 0.5 * w, z: z + (i % 2) * 0.2, w: 0.6 * w, h: (1.8 + (i % 2) * 1.2) * w, top: 0.05, sides: 6, roll: (i - 1) * 16.0, color: s[4], look: "glow" }); },
            "mill" => {
                // The windmill beside the table
                solid_can(#{ x: x, y: 0.9, z: z, w: 2.0, h: 3.0, top: 0.72, round: 0.1, color: "#fff4e2" });
                solid_can(#{ x: x, y: 2.8, z: z, w: 1.75, h: 1.0, top: 0.1, round: 0.05, color: s[4] });
                solid_block(#{ x: x, y: 0.0, z: z + 1.0, w: 0.6, h: 1.1, d: 0.1, round: 0.05, color: s[4] });
            }
            "tower" => {
                solid_can(#{ x: x, y: 1.0, z: z, w: 1.7 * w, h: 3.6 * w, round: 0.05, color: s[4], look: "stone" });
                solid_can(#{ x: x, y: 1.0 + 1.95 * w, z: z, w: 2.0 * w, h: 0.4 * w, round: 0.05, color: s[4], look: "stone" });
                solid_can(#{ x: x, y: 1.0 + 2.7 * w, z: z, w: 1.8 * w, h: 1.3 * w, top: 0.0, color: "#6d3f9c" });
                solid_block(#{ x: x, y: 1.6, z: z + 0.84 * w, w: 0.36 * w, h: 0.6 * w, d: 0.1, round: 0.04, color: "#ffd86a", look: "glow" });
            }
            "bush" => solid_ball(#{ x: x, y: -0.3, z: z, w: 1.6 * w, h: 1.1 * w, d: 1.3 * w, color: s[4], look: "grass" }),
            "drift" => solid_ball(#{ x: x, y: -0.6, z: z, w: 3.4 * w, h: 1.2 * w, d: 2.4 * w, color: s[4] }),
            _ => {}
        }
    }
}

// What the task wants has a light in front of it, which beats
fn draw_lights(t) {
    let beat = 0.5 + 0.5 * sin(this.time * 6.0);
    for l in this.now.lanes {
        let on = this.lit.contains(l.id);
        solid_can(#{ x: l.x, y: 0.02, z: l.z, w: 0.62, h: 0.05, round: 0.02, color: if on { t.lamp } else { mix(t.floor, "#000000", 0.35) }, look: if on { "glow" } else { "plain" } });
        solid_star(#{ x: l.x, y: 0.055, z: l.z, w: 0.44, h: 0.44, d: 0.03, tilt: -90, color: if on { "#ffffff" } else { t.trim } });
    }
    if this.screen != "play" { return; }
    let list = this.wanted();
    if this.task()["do"] == "pal" { for p in this.now.pals { list.push(["pal", p.x + (p.to - p.x) * this.pal_part(p, this.time), p.z, p.size * 0.5 + 0.6]); } }
    for l in list {
        let dx = middle() - l[1]; let dz = 7.0 - l[2]; let far = max(distance(0, 0, dx, dz), 0.1);
        let away = l[3] + 0.12 * beat;
        let x = l[1] + dx / far * away; let z = l[2] + dz / far * away;
        let turn = atan(dx, dz) * 57.29578;
        for s in [-1, 1] { solid_block(#{ x: x + cos(turn * 0.0174533) * s * 0.13, y: 0.05, z: z - sin(turn * 0.0174533) * s * 0.13, w: 0.42, h: 0.05, d: 0.15, turn: turn + s * 40.0, round: 0.02, color: mix(t.lamp, "#ffffff", beat * 0.7), look: "glow" }); }
    }
}

fn draw_parts(t) {
    let moved = #{ left: this.left_part, right: this.right_part, lane: this.lane, mill: this.mill };
    for p in this.now.pals { moved[p.name] = this.pal_part(p, this.time); }
    for id in this.down.keys() { moved[id] = 1.0 - this.down[id]; }
    let pals = #{};
    for m in course_now("table", this.time, moved) {
        let s = this.now.solids[m.thing]; let what = this.now.what[m.thing];
        switch what.show {
            "flipper" => {
                let end = if s.by == "left" { -1.0 } else { 1.0 };
                solid_block(#{ x: m.x, y: 0.34, z: m.z, w: s.w, h: 0.42, d: 0.36, turn: m.turn, round: 0.17, color: t.flipper });
                solid_block(#{ x: m.x, y: 0.53, z: m.z, w: s.w - 0.3, h: 0.08, d: 0.16, turn: m.turn, round: 0.03, color: "#ffffff" });
                solid_can(#{ x: s.pivot[0], y: 0.36, z: s.pivot[2], w: 0.56, h: 0.5, round: 0.1, color: t.flipper });
                solid_can(#{ x: s.pivot[0], y: 0.63, z: s.pivot[2], w: 0.28, h: 0.08, round: 0.03, color: "#ffffff" });
            }
            "gate" => if this.lane < 0.5 { solid_block(#{ x: m.x, y: 0.4, z: m.z, w: 0.14, h: 0.4, d: s.d, turn: m.turn, round: 0.05, color: t.lamp }); },
            "sail" => { solid_block(#{ x: m.x, y: 0.4, z: m.z, w: s.w, h: 0.12, d: 0.12, turn: m.turn, color: t.rail }); for e in [-1, 1] { let a = m.turn * 0.0174533; solid_block(#{ x: m.x + cos(a) * e * s.w * 0.32, y: 0.42, z: m.z - sin(a) * e * s.w * 0.32, w: s.w * 0.36, h: 0.07, d: 0.44, turn: m.turn, round: 0.03, color: "#fff6e6" }); } }
            "none" => if what.hit == "pal" { pals[what.id] = [m.x, m.z]; },
            _ => {}
        }
    }
    if this.table == 0 { solid_goo(#{ name: "mill cap", x: this.mill_at()[0], y: 0.48, z: this.mill_at()[1], size: 0.62, color: t.sling, turn: 0, tilt: -35, mood: if this.mill_turns() { "joy" } else { "asleep" } }); }
    for p in this.now.targets {
        let hit = this.bumped[p.id] ?? 0.0;
        let up = if this.down.contains(p.id) { 1.0 - this.down[p.id] } else { 0.0 };
        if up > 0.95 { continue; }
        let a = p.turn * 0.0174533;
        let x = p.x - sin(a) * hit * 0.12; let z = p.z - cos(a) * hit * 0.12; let y = 0.4 - up * 1.0;
        let on = this.lit.contains(p.id);
        switch t.targets {
            "sack" => { solid_ball(#{ x: x, y: y - 0.02, z: z, w: 0.8, h: 0.82, d: 0.5, turn: p.turn, color: "#f3e3bf" }); solid_can(#{ x: x, y: y + 0.42, z: z, w: 0.26, h: 0.16, round: 0.04, color: "#e2574c" }); solid_ball(#{ x: x, y: y + 0.56, z: z, w: 0.42, h: 0.22, d: 0.3, color: "#fff3d9" }); }
            "stone" => { solid_block(#{ x: x, y: y, z: z, w: 0.8, h: 0.95, d: 0.3, turn: p.turn, round: 0.06, color: "#e0a062", look: "stone", seed: 3 }); solid_goo(#{ name: "face " + p.id, x: x + sin(a) * 0.17, y: y - 0.26, z: z + cos(a) * 0.17, size: 0.6, turn: p.turn, body: false, loose: 0, color: "#e0a062", mood: "asleep" }); }
            "bell" => if p.kind == "ice" { this.draw_ice(p, x, y, z, hit); } else {
                solid_can(#{ x: x, y: y + 0.02, z: z, w: 0.72, h: 0.62, top: 0.5, round: 0.08, roll: sin(this.time * 22.0) * hit * 22.0, color: if on { "#fff0a0" } else { "#ffc83d" }, look: if on { "glow" } else { "plain" } });
                solid_can(#{ x: x, y: y - 0.28, z: z, w: 0.82, h: 0.12, round: 0.05, color: "#ffdd7a" }); solid_ball(#{ x: x, y: y + 0.42, z: z, size: 0.22, color: "#ff6f8f" });
            },
            _ => if p.kind == "drop" {
                // The castle's door, in three parts
                solid_block(#{ x: x, y: y + 0.1, z: z, w: 0.84, h: 1.2, d: 0.28, turn: p.turn, round: 0.05, color: "#7a4fb0" }); for i in 0..2 { solid_block(#{ x: x, y: y - 0.12 + i * 0.5, z: z + 0.02, w: 0.88, h: 0.12, d: 0.32, turn: p.turn, round: 0.03, color: "#ffc83d" }); }
            } else {
                solid_can(#{ x: x, y: y - 0.2, z: z, w: 0.3, h: 0.5, round: 0.05, color: "#4b3a78" }); solid_ball(#{ x: x, y: y + 0.26, z: z, size: 0.56, color: if on { "#ffd86a" } else { "#5d5390" }, look: if on { "glow" } else { "plain" } }); solid_can(#{ x: x, y: y + 0.55, z: z, w: 0.5, h: 0.14, top: 0.3, round: 0.03, color: "#4b3a78" });
            }
        }
    }
    for b in this.now.bumpers {
        let hit = this.bumped[b.id] ?? 0.0; let k = sin(hit * 3.1416);
        solid_can(#{ x: b.x, y: 0.05, z: b.z, w: b.size + 0.3, h: 0.1, round: 0.04, color: if hit > 0.3 { "#ffffff" } else { t.lamp }, look: "glow" });
        let look = t.bumpers[b.name];
        solid_goo(#{ name: "bumper " + b.id, x: b.x, y: 0.1, z: b.z, w: b.size * (1.0 + k * 0.24), h: b.size * (1.0 - k * 0.22), color: look.color, wears: look.wears ?? [], marks: look.marks ?? "", mark: look.mark ?? "light", eyes: look.eyes ?? "round", tilt: -18, mood: if hit > 0.05 { "surprised" } else { look.mood ?? "happy" } });
    }
    for s in this.now.spinners {
        let turn = if this.spun[s.id] == () { 0.0 } else { this.spun[s.id][0] };
        let a = s.turn * 0.0174533;
        for e in [-1, 1] { solid_can(#{ x: s.x + cos(a) * e * s.wide, y: 0.45, z: s.z - sin(a) * e * s.wide, w: 0.14, h: 0.9, round: 0.04, color: t.rail }); }
        solid_block(#{ x: s.x, y: 0.6, z: s.z, w: s.wide * 1.8, h: 0.56, d: 0.07, turn: s.turn, tilt: turn, round: 0.03, color: t.lamp });
    }
    for p in this.now.pals {
        let at = pals[p.name]; if at == () { continue; }
        let hit = this.bumped[p.name] ?? 0.0; let k = sin(hit * 3.1416);
        let look = t.pals[p.name];
        solid_goo(#{ name: "pal " + p.name, x: at[0], y: 0.0, z: at[1], w: p.size * (1.0 + k * 0.2), h: p.size * 1.02 * (1.0 - k * 0.2), color: look.color, wears: look.wears, eyes: look.eyes ?? "round", tilt: -14, mood: if hit > 0.05 { "surprised" } else { this.pal_mood(look) } });
    }
}
fn pal_mood(look) { if this.screen == "end" || this.mission >= 5 { "joy" } else { look.mood } }
fn mill_at() { for p in this.table_data().parts { if p[0] == "mill" { return [p[1], p[2]]; } } [0, 0] }
fn draw_ice(p, x, y, z, hit) {
    let cracked = this.ice[p.id] ?? 0;
    solid_goo(#{ name: "frozen " + p.id, x: x, y: y - 0.36, z: z, size: p.size * 0.66, color: "friend", foot: 0.2, tilt: -20, mood: if hit > 0.05 { "surprised" } else { ["asleep", "sleepy", "joy", "joy"][cracked] } });
    let s = p.size * (1.0 - cracked * 0.05);
    solid_block(#{ x: x, y: y + 0.08, z: z, w: s, h: s, d: s, turn: hit * 6.0, round: 0.1, color: fade("#bfeaff", 0.42 - cracked * 0.08), look: "jelly", cracked: cracked > 0 });
}

fn draw_balls(t) {
    let line = 0;
    for b in this.balls {
        if b.mode == "lane" { b.z -= line * 0.75; line += 1; }
        let size = b.size * 1.34; let y = b.y - 0.3;
        if b.mode == "hole" { y = -0.5 + abs(b.count - 0.45) * 0.9; }
        let v = distance(0, 0, b.vx, b.vz);
        let k = b.hurt ?? 0.0;
        let map = #{ name: "ball" + b.n, x: b.x, y: y, z: b.z, w: size * (1.0 + k * 0.28), h: size * (1.0 - k * 0.24), color: if b.friend == true { "friend" } else { "hero" }, eyes: if b.friend == true { "one" } else { "round" }, foot: 0.0, tilt: -42, loose: 0.8, clear: 0.35, mood: if b.mode == "lane" { "happy" } else if k > 0.4 { "dizzy" } else if v > 13.0 { "surprised" } else if b.z > 5.5 && b.vz > 2.0 { "worried" } else { "joy" } };
        if b.mode == "lane" { map.h = size * (1.0 - this.power * 0.35); map.w = size * (1.0 + this.power * 0.22); map.mood = if this.power > 0.6 { "worried" } else { "happy" }; map.z = b.z + this.power * 0.3; }
        // A pale light under it, and a tail behind a fast one, so it's never lost on a dark table
        if b.mode == "play" {
            solid_can(#{ x: b.x, y: 0.05, z: b.z + 0.05, w: size * 1.6, h: 0.06, round: 0.03, color: "#eaf6ff", look: "glow" });
            if v > 4.0 { for i in 1..4 { solid_ball(#{ x: b.x - b.vx * i * 0.022, y: y + size * 0.34, z: b.z - b.vz * i * 0.022, size: size * (0.86 - i * 0.18), color: fade("#ffffff", 0.42 - i * 0.1) }); } }
        }
        solid_goo(map);
        if this.safe > 0.0 && b.mode == "play" && b.friend != true { solid_ball(#{ x: b.x, y: y + size * 0.5, z: b.z, size: size * 1.35, color: fade("#e8fbff", 0.16 + 0.1 * min(this.safe, 1.0)) }); }
    }
    // Lamps at the foot of a ramp go out while it rests
    let open = this.ramp_open();
    for r in this.now.ramps { for s in [-1, 1] { solid_ball(#{ x: r.x - r.way[1] * s * 0.56, y: 0.3, z: r.z + r.way[0] * s * 0.56, size: 0.36, color: if open { t.lamp } else { mix(t.lamp, t.floor, 0.75) }, look: if open { "glow" } else { "plain" } }); } if !open { solid_block(#{ x: r.x + r.way[0] * 0.1, y: 0.32, z: r.z + r.way[1] * 0.1, w: 0.95, h: 0.12, d: 0.12, turn: atan(r.way[0], -r.way[1]) * -57.29578, round: 0.04, color: t.sling }); } }
    for i in 0..2 {
        let x = middle() + (i * 2 - 1) * 4.14; let on = this.springs[i]; let up = this.bumped["spring" + i] ?? 0.0;
        for k in 0..3 { solid_can(#{ x: x, y: 0.3, z: 8.5 + k * 0.17 - (if on { 0.0 } else { -0.2 + k * 0.05 }), w: 0.42, h: 0.07, tilt: 90, round: 0.03, color: "#e6e9f5" }); }
        solid_can(#{ x: x, y: 0.3, z: (if on { 8.28 } else { 8.6 }) - up * 0.7, w: 0.6, h: 0.2, tilt: 90, round: 0.08, color: if on { t.lamp } else { mix(t.lamp, t.floor, 0.7) }, look: if on { "glow" } else { "plain" } });
    }
    // What sends it off
    solid_can(#{ x: 4.6, y: 0.3, z: 8.68 + this.power * 0.34, w: 0.5, h: 0.24, tilt: 90, round: 0.08, color: t.flipper });
    for i in 0..3 { solid_can(#{ x: 4.6, y: 0.3, z: 8.86 + this.power * 0.3 + i * (0.17 - this.power * 0.09), w: 0.36, h: 0.07, tilt: 90, round: 0.03, color: "#e6e9f5" }); }
}

fn draw_words(t) {
    if this.screen == "end" { this.draw_end(t); return; }
    let m = this.task();
    for s in this.spots() { if s.id == "map" { draw_map_button(s); } }
    // What to do now, and how far it is
    rect(0.16, 0.03, 0.55, 0.11, 0.05, paint("shade"));
    text(m.says, 0.435, 0.066, fits(m.says, 0.5, 0.043), "light");
    if m.n <= 12 { let w = min(0.46 / m.n, 0.05); for i in 0..m.n { plain_oval(0.435 + (i - m.n / 2.0 + 0.5) * w - w * 0.36, 0.1, w * 0.72, 0.026, if i < this.got { paint("star") } else { fade("light", 0.25) }); } }
    else { bar(this.got * 1.0 / m.n, 0.2, 0.1, 0.47, 0.026, paint("star")); }
    rect(0.73, 0.03, 0.24, 0.11, 0.05, paint("shade"));
    text(short(this.score), 0.85, 0.066, fits(short(this.score), 0.2, 0.05), "light");
    if this.mode == "party" { for i in 0..this.left { goo(#{ name: "left" + i, x: 0.85 - this.left * 0.02 + i * 0.04, y: 0.092, size: 0.038, color: "hero", loose: 0 }); } }
    else { let stars = this.stars_for(this.lost); for i in 0..3 { sign("star", 0.785 + i * 0.044, 0.09, 0.042, 0.042, if i < stars { paint("star") } else { fade("light", 0.22) }); } }
    if this.talking() { return; }
    if this.quip != () {
        let who = content("people")[this.quip[0]];
        let w = min(this.quip[1].len() * 0.0205 + 0.16, 0.92);
        rect(0.5 - w / 2.0, 0.155, w, 0.09, 0.04, paint("panel"));
        goo(#{ name: "quip " + this.quip[0], x: 0.5 - w / 2.0 + 0.012, y: 0.148, size: 0.09, color: who.color, mood: "joy" });
        text(this.quip[1], 0.5 + 0.045, 0.202, fits(this.quip[1], w - 0.13, 0.038), "ink");
    }
    if this.waiting() && this.playing() == 0 {
        let h = view_height();
        if this.power > 0.0 { bar(this.power, 0.25, h - 0.66, 0.5, 0.045, mix("#ffb52e", "bad", this.power)); hint("Let go!", h - 0.56); }
        else { hint("Hold anywhere, then let go", h - 0.6); }
    } else if this.table == 0 && this.mission == 0 && this.lost == 0 && this.got == 0 && this.time < 14.0 { hint("Tap left and right for the flippers", view_height() - 0.09); }
}

fn draw_end(t) {
    if this.mode == "party" {
        draw_card(#{ title: if this.fresh_best == true { "A new best!" } else { "What a game!" }, good: true, goo: "hero", mood: "joy", says: "You scored " + short(this.score) + ". Your best is " + short(this.best[this.table]) + "." }, this.end_buttons());
        return;
    }
    let s = t.stars;
    let says = if demo() { if this.lost == 0 { "And not one goo got away!" } else { "Goos that rolled away: " + this.lost } } else if this.lost == 0 { "And you never lost a goo!" } else if this.won < 3 { "You lost " + this.lost + ". " + (if this.won == 2 { "Three" } else { "Two" }) + " stars allow " + (if this.won == 2 { s[0] } else { s[1] }) + "." } else { "You lost only " + this.lost + "." };
    draw_card(#{ title: t.cheer, good: true, stars: this.won, goo: "hero", says: says }, this.end_buttons());
}

// The four tables, each a little island in the sky
fn draw_map() {
    let map = this.map_data(); let h = view_height();
    camera_flat(0, 12, 14, 0, 0, 0, 10);
    sky("#4a3fa8", "#f7a8c4"); sunlight(-0.4, 0.8, 0.5, 1);
    let at = [[-2.3, 5.4], [2.0, 2.9], [-2.0, -0.1], [1.8, -3.0]];
    for i in 0..4 {
        let t = content("tables")[i];
        let p = map.places[i];
        let g = on_ground(p[0], p[1] - 0.03, 0);
        if g == () { continue; }
        let y = wave(0.7, i * 1.7) * 0.1;
        if model("isle" + i) { this.draw_isle(t, i); end_model(); }
        solid_model("isle" + i, #{ x: g.x, y: y, z: g.z, turn: 8 - i * 5 });
    }
    rect(0.16, 0.035, 0.68, 0.12, 0.05, paint("shade"));
    text(map.title, 0.5, 0.096, 0.066, "light");
    draw_map_stars(map, 0.34, 0.175);
    for i in 0..4 {
        let p = map.places[i]; let open = i < this.reached;
        let w = 0.44; let x = limit(p[0] - w / 2.0, 0.02, 0.98 - w); let y = p[1] + 0.1;
        rect(x, y, w, 0.062, 0.03, paint("shade")); text(map.names[i], x + w / 2.0, y + 0.033, fits(map.names[i], w - 0.04, 0.038), if open { "light" } else { fade("light", 0.6) });
    }
    level_map(#{ places: map.places, first: 1, stars: map_page_stars(map), open: map_open(map), now: if this.reached > 4 { -1 } else { this.reached - 1 }, size: 0.15, path: fade("#ffffff", 0.35), paint: paint("button"), closed: paint("closed"), star: paint("star"), ink: "light" });
    for s in this.spots() {
        if s.id == "close" { draw_button(s, "Back", paint("good"), true); }
        else if s.id == "play" { draw_button(s, if this.reached > 4 { "Play Again" } else { "Play" }); }
        else if s.id.starts_with("party") { draw_button(s, if this.best[parse_int(s.id.sub_string(5))] > 0 { "3 Goos  " + short(this.best[parse_int(s.id.sub_string(5))]) } else { "Three Goos" }, paint("good"), true); }
    }
}
fn draw_isle(t, i) {
    solid_can(#{ x: 0, y: -0.7, z: 0, w: 4.0, h: 1.2, top: 1.25, round: 0.3, color: mix(t.ground, "#6a4a3c", 0.55) });
    solid_can(#{ x: 0, y: -0.1, z: 0, w: 4.7, h: 0.5, round: 0.2, color: t.ground, look: if t.ground_look == "grass" { "plain" } else { t.ground_look } });
    solid_block(#{ x: 0, y: 0.32, z: 0.1, w: 1.7, h: 0.3, d: 2.7, tilt: 10, round: 0.1, color: t.frame }); solid_block(#{ x: 0, y: 0.45, z: 0.1, w: 1.45, h: 0.12, d: 2.4, tilt: 10, round: 0.05, color: t.floor });
    for s in [-1, 1] { solid_block(#{ x: s * 0.3, y: 0.42, z: 0.95, w: 0.5, h: 0.12, d: 0.13, turn: s * -26.0, round: 0.05, color: t.flipper }); solid_ball(#{ x: s * 0.4, y: 0.75, z: -0.4, size: 0.36, color: t.lamp, look: "glow" }); }
    solid_ball(#{ x: 0, y: 0.7, z: 0.1, size: 0.36, color: t.sling });
    let k = 0;
    for s in t.isle { k += 1; let one = #{ scenery: [[s[0], s[1], s[2], s[3], s[4]]] }; this.scenery(one); }
}

/* ---- A demo: it joins a table's tale halfway, and hits a goo that comes down over a flipper ---- */

fn demo_table(n) { this.demo_open(n); this.begin(n % 4, "tale"); this.mission = 3; this.hush(); this.auto.hands = [false, false]; this.auto.spot = 1.2; }
fn demo_frame(seconds) {
    if this.auto == () { this.demo_table(0); }
    if this.talk.len() > 0 { this.hush(); }
    if this.screen == "end" {
        if this.demo_waits(seconds) { return; }
        if this.auto.aim == "on" { this.demo_table(this.auto.n + 1); }
        else if this.auto.aim == "end" { this.auto.ring = card_spots(this.end_buttons())[0]; this.demo_aims("on", 0.8); }
        else { this.demo_aims("end", 3.2); }
        return;
    }
    let hands = [false, false]; let far = true; let waits = true;
    for b in this.balls { if b.z > 4.0 { far = false; } if b.mode != "lane" { waits = false; } }
    // (Never quite the same moment twice, so the goos go everywhere)
    if far { this.auto.spot = 0.8 + random() * 0.75; }
    if waits { hands[1] = this.ready && this.power < 0.35 + (this.next % 4) * 0.15; }
    else { for b in this.balls {
        if b.mode != "play" { continue; }
        let x = b.x - middle(); let lies = 6.12 + max(2.3 - abs(x), 0.0) * 0.53;
        if b.z + b.vz * 0.04 > lies - 0.2 && b.z < lies + 0.5 && b.vz > -1.0 && abs(x) < if b.vz > 6.0 { 1.9 } else { this.auto.spot } { hands[if x > 0.0 { 1 } else { 0 }] = true; }
    } }
    this.auto.hands = hands;
}
// The thumbs, at both sides
fn draw_demo() {
    if !demo() || this.auto == () { return; }
    if this.screen == "play" { let y = view_height() - 0.16; draw_finger(0.1, y, this.left_part); draw_finger(0.9, y, max(this.right_part, this.power)); }
    this.draw_demo_plan("light");
}
