// Sneaky Goo. The King of Gloom can't sleep, so he took every pillow in the land. A level is one hall or a few, one behind
// the other, each a map of letters in `content.halls`, 11 across, with its far end first:
//   # a wall     I a pillar    B something large to hide behind     D a door     all of these stop goos and sight
//   | a curtain, which stops only sight    = bars, which stop goos but not a puddle, nor sight    ~ a board that creaks
//   P a flowerpot to hide in               o a pillow    K the key       and . is floor
// Every hall has its way in at the bottom and its way out behind the curtain at the top, so any hall fits on any other.
// `who` has the goos in it: walk, mop, and king go along a `way` of [column, row], cart is something to hide behind that
// goes along one too, stand stays and turns its head to each of `looks`, and owl turns all the time.
//
// Let go, and you're a puddle, which nobody minds for a moment. In a flowerpot you're a plant, for as long as you like.
// X goes from 0 to 11 and Z from 0 at the far end. An angle is in degrees: 0 looks toward the player, and 90 to the right.

fn theme() { #{ button: "button", good: "good", star: "star", path: "path", shade: "#171235d8" } }
fn journey() {
    let pages = []; for z in content("zones") { pages.push(z.name); }
    #{ pages: pages, each: 5, names: "levels", wild: "Night", more: "More Nights" }
}
fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, stick: (), pull: [0.0, 0.0], thumb: false,
        time: 0.0, phase: "play", wait: 0.0, cells: [], rows: [], deep: 0, halls: [], pots: [], goos: [], carts: [],
        x: 5.5, z: 0.0, face: 180.0, still: 0.0, melt: 0.0, pot: 0, home: 0, left: 0.0, out: false, alarm: 0.0, by: -1, creaked: -1,
        pillows: 0, of: 0, keys: 0, spotted: 0, won: 0, took: 0.0, cam: [5.5, 0.0], version: 0, moved: false
    };
    game.trek.screen = "map";
    game.set_level(1);
    game.tell("start");
    game
}

/* ---- Levels ---- */

// What a square is, as a number: past 5 it stops sight, and past 6 it stops goos too
fn code_of(letter) { ".Po=~K|#DBI".index_of(letter) }
fn wide() { 11 }

// A made level: three halls, harder ones as the nights go by, with guards that hurry more
fn make(plan) {
    let all = content("wild"); let had = []; let halls = [];
    let from = (plan.hard * (all.len() - 12)).to_int(); let to = min(from + 14, all.len());
    while halls.len() < 3 {
        let name = all[from + random(to - from)];
        if had.contains(name) { continue; }
        had.push(name);
        halls.push((if random(2) == 0 { "-" } else { "" }) + name);
    }
    #{ name: "", halls: halls, quick: 1.0 + plan.hard * 0.2, zone: random(4) }
}
fn plan_of(n) { if n == 0 { make_level(26, today()) } else { make_level(n) } }

fn set_level(n) {
    let plan = plan_of(n); let quick = plan.quick ?? 1.0;
    let cells = []; let rows = []; let pots = []; let goos = []; let carts = []; let halls = []; let of = 0; let z = 0;
    let many = plan.halls.len();
    for k in 0..many {
        let name = plan.halls[many - 1 - k]; let turned = name.starts_with("-"); if turned { name = name.sub_string(1); }
        let hall = content("halls")[name];
        halls.push([name, turned, z, hall.rows.len()]);
        for row in hall.rows {
            let shade = "";
            for c in 0..11 {
                let what = code_of(row[if turned { 10 - c } else { c }]);
                cells.push(what); shade += if what > 5 && what != 8 { "#" } else { "." };
                if what == 1 { pots.push([c + 0.5, z + 0.5]); }
                if what == 2 { of += 1; }
            }
            rows.push(shade); z += 1;
        }
        for who in hall.who { let g = goo_from(who, turned, halls[k][2], quick); if who.k == "cart" { carts.push(g); } else { goos.push(g); } }
    }
    for c in 0..11 { cells.push(7); } rows.push("###########");
    this.cells = cells; this.rows = rows; this.deep = z; this.halls = halls; this.pots = pots; this.goos = goos; this.carts = carts;
    this.zone = plan.zone ?? if n == 0 { today() % 4 } else { trek_page(n) };
    // You begin in the lowest pot, near the way in
    this.home = pots.len() - 1; this.pot = this.home; this.x = pots[this.home][0]; this.z = pots[this.home][1];
    this.pillows = 0; this.of = of; this.keys = 0; this.spotted = 0; this.took = 0.0; this.alarm = 0.0; this.by = -1; this.phase = "play"; this.wait = 0.0;
    this.melt = 0.0; this.still = 0.0; this.left = 0.0; this.out = false; this.moved = false; this.face = 180.0; this.creaked = -1; this.version += 1;
    this.stick_up(); this.cam = this.cam_goal();
}
fn begin(n) {
    this.set_level(n);
    let page = trek_page(n);
    if n > 1 && n <= trek_last() && n == trek_first(page) { this.tell("zone" + page); }
    if n == 13 { this.tell("noise"); }
}

// Somebody in a hall, with the stops on their way: [x, z, which way to look there or none, how long to stay]
fn goo_from(who, turned, z, quick) {
    let stops = []; let way = who.way; let n = way.len();
    let at = |p| [if turned { 10.5 - p[0] } else { p[0] + 0.5 }, z + p[1] + 0.5];
    if who.k == "stand" {
        let p = at.call(way[0]);
        for a in who.looks { stops.push([p[0], p[1], if turned { (360.0 - a) % 360.0 } else { a * 1.0 }, who.rest]); }
    } else if who.k == "owl" { let p = at.call(way[0]); stops.push([p[0], p[1], (), 0.0]); }
    else {
        let round = n > 2 && way[0] == way[n - 1];
        for i in 0..if round { n - 1 } else { n } { let p = at.call(way[i]); stops.push([p[0], p[1], (), if round { 0.0 } else if i == 0 || i == n - 1 { who.rest } else { 0.0 }]); }
        if !round { for i in 2..n { let p = at.call(way[n - i]); stops.push([p[0], p[1], (), 0.0]); } }
    }
    let a = if stops[0][2] != () { stops[0][2] } else if stops.len() > 1 { way_to(stops[0], stops[1]) } else { 0.0 };
    #{ k: who.k, x: stops[0][0], z: stops[0][1], a: a, to: 0, t: 0.0, ear: 0.0, hear: [0.0, 0.0], stops: stops, pace: (who.pace ?? 0.0) * quick, spin: (who.spin ?? 0.0) * quick * if turned { -1.0 } else { 1.0 }, sees: 0.0 }
}
fn way_to(a, b) { let turn = atan(b[0] - a[0], b[1] - a[1]) * 57.2958; if turn < 0.0 { turn + 360.0 } else { turn } }
// How far somebody sees, how far to each side of straight ahead in degrees, and how large they are
fn eyes_of(kind) { switch kind { "stand" => [4.6, 24.0, 0.95], "owl" => [5.6, 15.0, 1.0], "mop" => [2.9, 36.0, 0.9], "king" => [6.0, 26.0, 1.3], _ => [4.5, 25.0, 0.95] } }

/* ---- Time goes by ---- */

fn on_frame(seconds) {
    if demo() {
        if this.demo_trek(seconds, 8, this.trek.screen == "end") { this.time += seconds; return true; }
        if this.trek.screen == "play" { this.demo_sneak(seconds); let p = this.auto.pull; this.demo_steer(p[0], p[1]); }
    }
    this.time += seconds;
    if this.talk_frame(seconds) || this.trek.screen != "play" { return true; }
    let step = min(seconds, 0.05);
    this.steps(step);
    let goal = this.cam_goal(); let cam = this.cam; let part = min(step * 4.0, 1.0);
    this.cam = [cam[0] + (goal[0] - cam[0]) * part, cam[1] + (goal[1] - cam[1]) * part];
    true
}
fn cam_goal() { [limit(this.x, 4.6, 6.4), limit(this.z - 2.4, 4.6, max(this.deep - 5.2, 4.6))] }

fn steps(step) {
    this.move_all(step);
    switch this.phase {
        "play" => { this.took += step; this.move_me(step); if this.phase == "play" { this.look_out(step); } }
        "caught" => { this.wait -= step; if this.wait <= 0.0 { this.go_home(); } }
        "won" => { this.wait -= step; if this.wait <= 0.0 { sound("win"); this.trek.screen = "end"; if this.trek.level == trek_last() { this.tell("end"); } } }
        _ => {}
    }
}

fn turned_to(a, want, most) { let d = (want - a + 540.0) % 360.0 - 180.0; (a + limit(d, -most, most) + 360.0) % 360.0 }
fn off_by(a, b) { abs((b - a + 540.0) % 360.0 - 180.0) }

fn move_all(step) {
    let all = this.goos;
    for i in 0..all.len() { all[i] = moved_on(all[i], step); }
    this.goos = all;
    if this.carts.len() > 0 {
        let carts = this.carts;
        for i in 0..carts.len() {
            let was = carts[i]; let c = moved_on(was, step); carts[i] = c;
            // A cart takes along whoever stands in its way, but it rolls right over a puddle
            if this.pot < 0 && this.melt < 0.5 && in_cart(c, this.x, this.z, 0.3) {
                let x = this.x + (c.x - was.x) * 1.02; let z = this.z + (c.z - was.z) * 1.02;
                if this.open_at(x, z) { this.x = x; this.z = z; }
            }
        }
        this.carts = carts;
    }
}
fn moved_on(g, step) {
    if g.k == "owl" && g.ear <= 0.0 { g.a = (g.a + g.spin * step + 360.0) % 360.0; return g; }
    // A noise makes them look, and then they go on as before
    if g.ear > 0.0 { g.ear -= step; g.a = turned_to(g.a, way_to([g.x, g.z], g.hear), 260.0 * step); return g; }
    let stop = g.stops[g.to]; let dx = stop[0] - g.x; let dz = stop[1] - g.z; let far = distance(0, 0, dx, dz);
    if far > 0.001 {
        let want = way_to([g.x, g.z], stop);
        if g.k != "cart" { g.a = turned_to(g.a, want, 200.0 * step); if off_by(g.a, want) > 4.0 { return g; } }
        let go_far = min(g.pace * step, far); g.x += dx / far * go_far; g.z += dz / far * go_far;
        return g;
    }
    if stop[2] != () && off_by(g.a, stop[2]) > 1.0 { g.a = turned_to(g.a, stop[2], 130.0 * step); return g; }
    g.t += step;
    if g.t >= stop[3] { g.t = 0.0; g.to = (g.to + 1) % g.stops.len(); }
    g
}
fn in_cart(c, x, z, near) { abs(x - c.x) < 0.62 + near && abs(z - c.z) < 0.5 + near }

/* ---- You ---- */

fn cell_at(x, z) { let c = x.floor().to_int(); let r = z.floor().to_int(); if c < 0 || c > 10 || r < 0 || r >= this.deep { 7 } else { this.cells[r * 11 + c] } }
// Whether there's room for you at a place. A key opens a door by touching it
fn open_at(x, z) {
    for dx in [-0.3, 0.3] { for dz in [-0.3, 0.3] {
        let what = this.cell_at(x + dx, z + dz);
        if what == 8 && this.keys > 0 { this.unlock(((z + dz).floor() * 11.0 + (x + dx).floor()).to_int()); return true; }
        if what > 6 { return false; }
    } }
    for c in this.carts { if in_cart(c, x, z, 0.3) && !in_cart(c, this.x, this.z, 0.3) { return false; } }
    true
}
fn unlock(i) { this.keys -= 1; this.cells[i] = 0; sound("unlock"); this.pop_at(i % 11 + 0.5, i / 11 + 0.5, "star", 14); }

fn move_me(step) {
    let way = this.steer(); let much = distance(0, 0, way[0], way[1]); let goes = much > 0.15;
    if goes { this.moved = true; }
    if this.pot >= 0 {
        // Out of the pot on the side you push to, as soon as you mean it
        if !goes { this.left = 0.0; return; }
        this.left += step;
        if this.left < 0.12 { return; }
        let p = this.pots[this.pot];
        for part in [[way[0], way[1]], [if way[0] < 0.0 { -1.0 } else { 1.0 }, 0.0], [0.0, if way[1] < 0.0 { -1.0 } else { 1.0 }]] {
            let long = distance(0, 0, part[0], part[1]); let x = p[0] + part[0] / long * 0.8; let z = p[1] + part[1] / long * 0.8;
            if (part[0] * way[0] + part[1] * way[1]) / long > 0.35 * much && this.open_at(x, z) { this.x = x; this.z = z; this.pot = -1; this.left = 0.0; this.still = 0.0; this.melt = 0.0; this.out = true; sound("hop"); return; }
        }
        return;
    }
    let here = this.cell_at(this.x, this.z); let bars = here == 3;
    if goes {
        this.still = 0.0;
        let pace = (if bars { 1.9 } else { 3.1 }) * min(much, 1.0) * if this.melt > 0.5 && !bars { 0.5 } else { 1.0 } * step;
        let x = this.x + way[0] / much * pace; let z = this.z + way[1] / much * pace;
        if this.open_at(x, this.z) { this.x = x; } else if abs(way[1]) < 0.35 { this.ease_past(0, step); }
        if this.open_at(this.x, z) { this.z = z; } else if abs(way[0]) < 0.35 { this.ease_past(1, step); }
        this.face = turned_to(this.face, way_to([0.0, 0.0], way), 700.0 * step);
    } else { this.still += step; }
    let flat = bars || this.cell_at(this.x, this.z) == 3 || this.still > 0.16;
    let was = this.melt;
    this.melt = limit(this.melt + if flat { 5.5 } else { -7.0 } * step, 0.0, 1.0);
    if was < 0.5 && this.melt >= 0.5 { sound("melt"); }
    this.touch_things(way, goes);
}
// Against an edge near an opening, you slide along to it
fn ease_past(way, step) {
    let at = if way == 0 { this.z } else { this.x }; let off = at.floor() + 0.5 - at;
    if abs(off) < 0.03 { return; }
    let by = limit(off, -1.6 * step, 1.6 * step);
    if way == 0 { if this.open_at(this.x, this.z + by) { this.z += by; } } else if this.open_at(this.x + by, this.z) { this.x += by; }
}
fn touch_things(way, goes) {
    let i = this.z.floor().to_int() * 11 + this.x.floor().to_int();
    if this.z < 0.75 { this.escaped(); return; }
    let what = this.cells[i];
    if what == 2 { this.cells[i] = 0; this.pillows += 1; sound("pillow"); this.pop_at(this.x, this.z, "light", 16); }
    if what == 5 { this.cells[i] = 0; this.keys += 1; sound("key"); this.pop_at(this.x, this.z, "star", 14); }
    if what == 4 && goes { if this.creaked != i { this.creaked = i; this.creak(); } } else if what != 4 { this.creaked = -1; }
    // Into a pot, if you go toward one
    let near = false;
    for k in 0..this.pots.len() {
        let p = this.pots[k]; let dx = p[0] - this.x; let dz = p[1] - this.z;
        if abs(dx) > 0.85 || abs(dz) > 0.85 { continue; }
        let far = distance(0, 0, dx, dz); if far > 0.85 { continue; }
        near = true;
        if this.out || far > 0.72 || (goes && way[0] * dx + way[1] * dz < 0.2 * far) { continue; }
        this.x = p[0]; this.z = p[1]; this.pot = k; this.melt = 0.0; this.left = -0.15; this.alarm = 0.0; this.face = 0.0; this.creaked = -1;
        if this.home != k { this.home = k; sound("safe"); this.pop_at(p[0], p[1], "leaf", 12); } else { sound("hop"); }
        return;
    }
    if !near { this.out = false; }
}
fn creak() {
    sound("creak");
    this.say_at("Creak!", this.x, 1.2, this.z, "light");
    let all = this.goos;
    for i in 0..all.len() { if distance(all[i].x, all[i].z, this.x, this.z) < 6.5 { all[i].ear = 3.2; all[i].hear = [this.x, this.z]; } }
    this.goos = all;
}
fn escaped() {
    this.phase = "won"; this.wait = 1.3; this.stick_up(); this.alarm = 0.0;
    this.won = 1 + if this.pillows == this.of { 1 } else { 0 } + if this.spotted == 0 { 1 } else { 0 };
    this.trek_won(this.won);
    sound("door"); fireworks(["star", "hero", "light", "good"], 0.5);
}

/* ---- Who sees you ---- */

fn look_out(step) {
    if this.pot >= 0 { this.alarm = 0.0; this.by = -1; for i in 0..this.goos.len() { this.goos[i].sees = 0.0; } return; }
    let most = 0.0; let by = -1; let flat = this.melt > 0.5;
    for i in 0..this.goos.len() {
        let g = this.goos[i]; let rate = 0.0;
        if abs(g.z - this.z) < 6.0 {
            let far = distance(g.x, g.z, this.x, this.z); let eyes = eyes_of(g.k);
            // Whoever is bumped into notices, and a mop isn't fooled by a puddle
            if far < eyes[2] * 0.55 + if flat { 0.1 } else { 0.25 } { rate = 3.4; }
            else if far < eyes[0] && off_by(g.a, way_to([g.x, g.z], [this.x, this.z])) < eyes[1] && this.clear(g.x, g.z, this.x, this.z, far) {
                rate = if flat && g.k != "mop" { 0.36 } else if far < 2.2 { 2.6 } else { 1.9 };
            }
        }
        this.goos[i].sees = rate;
        if rate > most { most = rate; by = i; }
    }
    if most == 0.0 { this.alarm = max(this.alarm - 0.7 * step, 0.0); return; }
    if this.by != by && this.alarm < 0.05 { sound("notice"); }
    this.by = by; this.alarm += most * step;
    if this.alarm >= 1.0 { this.caught(by); }
}
// Whether nothing is in the way of a look
fn clear(x, z, to_x, to_z, far) {
    let n = (far / 0.22).to_int();
    for i in 1..n { let t = i * 1.0 / n; let px = x + (to_x - x) * t; let pz = z + (to_z - z) * t; if this.cell_at(px, pz) > 5 && (px.floor() != x.floor() || pz.floor() != z.floor()) { return false; } for c in this.carts { if in_cart(c, px, pz, 0.0) { return false; } } }
    true
}
// How far a look goes from a place before something stops it, square by square
fn look_far(x, z, a, reach) {
    let dx = sin(a * 0.0174533); let dz = cos(a * 0.0174533); let c = x.floor().to_int(); let r = z.floor().to_int();
    let ax = if abs(dx) < 0.0001 { 9999.0 } else { abs(1.0 / dx) }; let az = if abs(dz) < 0.0001 { 9999.0 } else { abs(1.0 / dz) };
    let sx = if dx > 0.0 { 1 } else { -1 }; let sz = if dz > 0.0 { 1 } else { -1 };
    let tx = (if dx > 0.0 { c + 1.0 - x } else { x - c }) * ax; let tz = (if dz > 0.0 { r + 1.0 - z } else { z - r }) * az;
    for k in 0..14 {
        let t = if tx < tz { tx } else { tz };
        if t >= reach { break; }
        if tx < tz { tx += ax; c += sx; } else { tz += az; r += sz; }
        if c < 0 || c > 10 || r < 0 || r >= this.deep || this.cells[r * 11 + c] > 5 { reach = t + 0.1; break; }
    }
    for q in this.carts { let along = (q.x - x) * dx + (q.z - z) * dz; if along > 0.0 && along - 0.4 < reach && abs((q.x - x) * dz - (q.z - z) * dx) < 0.6 { reach = max(along - 0.4, 0.2); } }
    reach
}

fn caught(by) {
    this.phase = "caught"; this.wait = 1.25; this.spotted += 1; this.alarm = 1.0; this.stick_up();
    sound("caught"); shake(0.2);
    let g = this.goos[by]; this.goos[by].ear = 1.4; this.goos[by].hear = [this.x, this.z];
    this.say_at(content("hey")[(this.spotted + by) % content("hey").len()], g.x, 1.9, g.z, "star");
}
// A gentle setback: back in the last pot you hid in, with all you've found
fn go_home() {
    let p = this.pots[this.home];
    this.x = p[0]; this.z = p[1]; this.pot = this.home; this.phase = "play"; this.alarm = 0.0; this.by = -1; this.melt = 0.0; this.still = 0.0; this.left = 0.0; this.face = 0.0;
    sound("safe"); this.pop_at(p[0], p[1], "leaf", 12);
}

/* ---- A demo ---- */

// It watches from its pot, works out a way to a pillow and into a pot again that nobody will see, and goes. Time goes in
// beats of a third of a second, and `at` has every square it can be on at each beat, as square + 1000 for each thing it took by then (1, 2, 4 …), times 1000,
// and where in the last beat's list it came from. Onto a creaky board the way ends, and it looks again at who heard. First it looks ten seconds ahead for each `mode`, and only then further, so it never waits long when there is a way. `now` has the guards of this beat and the three after it. `mode` 0 wants a pillow, 1 only gets on, and 2 and 3 are the same, but take a little risk.
fn demo_beat() { 0.33 }
fn demo_sneak(seconds) {
    if this.phase != "play" { this.auto.plan = (); this.auto.way = (); this.auto.mode = 0; this.auto.trod = []; this.auto.tries = 0; this.auto.pull = [0.0, 0.0]; return; }
    if this.auto.way != () { this.demo_follow(); return; }
    this.auto.pull = [0.0, 0.0];
    if this.auto.plan == () {
        let from = (this.z.to_int() * 11 + this.x.to_int()); let mode = this.auto.mode ?? 0;
        let bits = #{}; let all = 0; for i in 0..this.cells.len() { if (this.cells[i] == 2 || this.cells[i] == 5) && all < 15 { bits["" + i] = all + 1; all = all * 2 + 1; } }
        let left = all > 0;
        this.auto.plan = #{ from: from, began: this.time, at: [[from * 1000]], now: [this.demo_now()], mode: if !left && mode % 2 == 0 { mode + 1 } else { mode }, bits: bits, all: all, wait: if this.pot >= 0 { 5 } else { 1 } };
    }
    for i in 0..if this.pot >= 0 { 2 } else { 6 } { if i > 0 && this.auto.plan != () && this.auto.plan.at[-1].len() > 90 { break; } if this.auto.plan != () && this.auto.way == () { this.demo_plan(); } }
}
fn demo_now() { #{ goos: this.goos, carts: this.carts } }
fn demo_later(now) { let goos = now.goos; let carts = now.carts; for k in 0..4 { for i in 0..goos.len() { goos[i] = moved_on(goos[i], 0.0825); } for i in 0..carts.len() { carts[i] = moved_on(carts[i], 0.0825); } } #{ goos: goos, carts: carts } }
// Whether somebody would see a square then: 2 for one who isn't fooled by a puddle, or stands there
fn demo_seen(now, x, z) {
    let worst = 0;
    for g in now.goos {
        if abs(g.z - z) > 6.8 { continue; }
        let far = distance(g.x, g.z, x, z); let eyes = eyes_of(g.k);
        if far < eyes[2] * 0.55 + 0.42 { return 2; }
        if far > eyes[0] + 0.35 || off_by(g.a, way_to([g.x, g.z], [x, z])) > eyes[1] + 12.0 { continue; }
        let open = true; let n = (far / 0.3).to_int();
        for i in 1..n { let t = i * 1.0 / n; let px = g.x + (x - g.x) * t; let pz = g.z + (z - g.z) * t; if this.cell_at(px, pz) > 5 && (px.floor() != g.x.floor() || pz.floor() != g.z.floor()) { open = false; break; } for c in now.carts { if in_cart(c, px, pz, 0.0) { open = false; } } }
        if open { if g.k == "mop" { return 2; } worst = 1; }
    }
    worst
}
// One more beat
fn demo_plan() {
    let plan = this.auto.plan; let t = plan.at.len() - 1; let risky = plan.mode > 1; let goal = plan.mode % 2;
    while plan.now.len() < 4 { plan.now.push(this.demo_later(plan.now[plan.now.len() - 1])); }
    let last = plan.at[t];
    if t > (if (this.auto.tries ?? 0) < 4 { 30 } else { 75 }) || last.len() == 0 { this.auto.tries = (this.auto.tries ?? 0) + 1; if this.auto.tries % 8 == 0 { this.auto.trod = []; } this.auto.plan = (); this.auto.mode = (plan.mode + 1) % 4; return; }
    let trod = this.auto.trod ?? []; let heard = false; for g in this.goos { if g.ear > 0.0 { heard = true; } } let next = []; let known = #{}; let had = #{};
    for from in 0..min(last.len(), 400) {
        let s = last[from] / 1000; let cell = s % 1000; let got = s / 1000;
        for step in [0, -11, 1, -1, 11] {
            if step != 0 && t < plan.wait { break; }
            let to = cell + step; if to < 0 || to >= this.cells.len() { continue; }
            let what = this.cells[to];
            if what > 8 || what == 7 || what == 8 && this.keys == 0 || what == 4 && step != 0 && (!risky || heard || trod.contains(to)) { continue; }
            let has = got; if what == 2 || what == 5 { let bit = plan.bits["" + to] ?? 0; if bit > 0 && got / bit % 2 == 0 { has += bit; } } let name = "" + (to + has * 1000);
            if name in had { continue; }
            let x = to % 11 + 0.5; let z = to / 11 + 0.5;
            if what != 1 {
                let seen = known["" + to];
                if seen == () { seen = 0; if what == 4 { for g in plan.now[1].goos { if distance(g.x, g.z, x, z) < eyes_of(g.k)[0] + 1.0 { seen = 3; } } } for k in [1, 3] { if seen < 2 { seen = max(seen, this.demo_seen(plan.now[k], x, z)); } } for c in plan.now[1].carts { if abs(x - c.x) < 1.0 && abs(z - c.z) < 0.9 { seen = 3; } } known["" + to] = seen; }
                if seen > 1 || seen == 1 && !(risky && what != 4 && (step == 0 || what == 3)) { continue; }
            }
            had[name] = true; next.push((to + has * 1000) * 1000 + from);
            let there = if what == 4 { true } else if goal == 0 { has > 0 && what == 1 || has == plan.all && to < 11 } else { to < 11 || what == 1 && to / 11 < plan.from / 11 };
            if there && (step != 0) {
                let way = [to]; let k = t; let i = from;
                while k >= 0 { let now = plan.at[k][i]; way.push(now / 1000 % 1000); i = now % 1000; k -= 1; }
                way.reverse();
                // (While they look at one noise it goes on, rather than to make another, or it could go to and fro between two)
                if what == 4 { trod.push(to); this.auto.trod = trod; }
                this.auto.plan = (); this.auto.mode = 0; this.auto.tries = 0; this.auto.way = way; this.auto.began = plan.began;
                return;
            }
        }
    }
    plan.at.push(next); plan.now.remove(0);
    this.auto.plan = plan;
}
fn demo_follow() {
    let way = this.auto.way; let beat = ((this.time - this.auto.began) / demo_beat()).to_int() + 1; let to = way[min(beat, way.len() - 1)];
    let x = to % 11 + 0.5 - this.x; let z = to / 11 + 0.5 - this.z; let far = distance(0, 0, x, z);
    // (They have heard it: on, before they look back)
    if way.len() > 1 && this.creaked == way[-1] && this.pot < 0 && this.creaked == this.z.floor().to_int() * 11 + this.x.floor().to_int() { this.auto.way = (); return; }
    // (Into the hall behind the curtain it just goes on)
    if to < 11 && far < 0.4 { z = -1.0; far = 1.0; }
    if beat > way.len() + 2 || far > 2.6 { this.auto.way = (); return; }
    this.auto.pull = if far < 0.16 || this.pot >= 0 && beat < way.len() && way[beat] == way[0] { [0.0, 0.0] } else { let k = min(far * 3.0, 1.0) / far; [x * k, z * k] };
}

/* ---- Touch and keys ---- */

fn playing() { this.trek.screen == "play" && !this.talking() && this.phase == "play" }
fn on_press(x, y) { if !this.playing() { return false; } this.stick_down(x, y); "keep" }
// (A finger that was down all the while, as you were spotted, steers on from where it is)
fn on_move(x, y) { if this.stick == () { if !this.playing() { return false; } this.stick_down(x, y); } this.stick_move(x, y); "keep" }
fn on_release(x, y) { if this.stick == () { return false; } this.stick_up(); "keep" }
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.trek.screen != "play" { return this.trek_key(key); }
    if is_steering(key) { return true; }
    if key == "m" { this.open_trek(); return true; }
    if key == "r" && this.phase == "play" { return this.trek_play(this.trek.level); }
    false
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.1, label: "Open the map" }]
}
fn on_spot(id) { if this.talk_spot(id) { return "keep"; } this.trek_spot(id) }
fn status() { "" }
fn finished() { false }
fn share() {
    if this.trek.screen != "end" { return ""; }
    let line = ""; for i in 0..3 { line += if i < this.won { "⭐" } else { "▫️" }; }
    (if this.trek.level == 0 { "Sneaky Goo, " + date_of(this.trek.day).name } else { "Sneaky Goo, " + this.trek_name().to_lower() }) + "\n" + line + if this.spotted == 0 { " and nobody saw me" } else { " and spotted " + this.times(this.spotted) }
}
fn times(n) { if n == 1 { "once" } else if n == 2 { "twice" } else { counted(n, "time") } }

/* ---- Drawing ---- */

fn look_at_scene() {
    let x = this.cam[0]; let z = this.cam[1];
    camera(x, 17.4, z + 11.4, x, 0.0, z + 0.6, 25.5);
}
fn pop_at(x, z, color, many) { this.look_at_scene(); let at = on_screen(x, 0.5, z); if at != () { burst(at.x, at.y, color, many); } }
fn say_at(words, x, y, z, color) { this.look_at_scene(); rise_at(words, x, y, z, 0.062, color); }

fn draw() {
    if this.on_map() { this.draw_castle(); if this.talking() { this.draw_talk(); } else { this.draw_trek(); } return; }
    this.look_at_scene();
    let zone = content("zones")[this.zone];
    sky(zone.night, mix(zone.night, zone.wall, 0.3)); haze(mix(zone.night, zone.wall, 0.2), 30, 44); sunlight(-0.5, 0.8, 0.45, 0.66);
    this.draw_halls(zone);
    this.draw_things(zone);
    this.draw_goos(zone);
    this.draw_me();
    if this.trek.screen == "end" {
        // (What they say comes first, and then the card)
        if this.talking() { this.draw_talk(); return; }
        let n = this.trek.level;
        let says = "" + this.pillows + " of " + this.of + if this.of == 1 { " pillow, " } else { " pillows, " } + if this.spotted == 0 { if demo() { "and never seen" } else { "and nobody saw you" } } else { "spotted " + this.times(this.spotted) };
        this.draw_trek_end(#{ title: if n == 0 { "Back before dawn!" } else { ["You're through!", "Nicely done!", "Not a sound!"][this.won - 1] }, good: true, stars: this.won, goo: "hero", says: says });
        return;
    }
    this.draw_top();
    this.draw_stick();
    this.draw_talk();
}
fn draw_top() {
    let s = this.spots()[0];
    if s.id == "map" { rect(s.x, s.y, s.w, s.h, 0.035, paint("shade")); for i in 0..3 { rect(s.x + 0.03, s.y + 0.026 + i * 0.019, 0.06, 0.01, 0.005, paint("light")); } }
    badge(this.trek_name(), 0.17, 0.037, 0.26);
    // Pillows, and whether anybody has seen you, which is a star each
    let w = 0.21; let x = 0.45;
    rect(x, 0.037, w, 0.085, 0.042, paint("shade")); draw_pillow(x + 0.016, 0.054, 0.062); text("" + this.pillows + "/" + this.of, x + 0.142, 0.081, 0.048, paint("light"));
    rect(0.68, 0.037, 0.29, 0.085, 0.042, paint("shade")); draw_eye(0.692, 0.052, 0.07, this.spotted > 0);
    let words = if this.spotted == 0 { "Unseen" } else { "Seen " + this.spotted }; text(words, 0.862, 0.081, 0.043, paint("light"));
    if this.keys > 0 { rect(0.03, 0.15, 0.12, 0.1, 0.035, paint("shade")); draw_key(0.045, 0.17, 0.09); }
    if this.talking() || this.phase != "play" { return; }
    let n = this.trek.level; let y = view_height() - 0.1;
    if !this.moved { if n < 4 { hint(if n == 1 { "Slide anywhere to sneak" } else { "Wait here as long as you like" }, y); if this.stick == () { draw_stick_hint(0.5, y - 0.22); } } }
    else if n == 1 && this.pot < 0 && this.spotted == 0 && this.took < 14.0 { hint(if this.melt > 0.5 { "A puddle! It fools them for a moment" } else { "Let go to be a puddle" }, y); }
    else if n == 1 && this.pot >= 0 { hint("In a pot, nobody ever sees you", y); }
}
fn draw_pillow(x, y, size) { rect(x, y + size * 0.12, size, size * 0.72, size * 0.24, "pillow"); plain_rect(x + size * 0.2, y + size * 0.42, size * 0.6, size * 0.09, fade("hero", 0.7)); }
fn draw_eye(x, y, size, open) {
    oval(x, y + size * 0.16, size, size * 0.62, "light"); plain_oval(x + size * 0.34, y + size * 0.3, size * 0.34, size * 0.34, "ink");
    if !open { line(x + size * 0.08, y + size * 0.86, x + size * 0.92, y + size * 0.06, size * 0.13, "star"); }
}
fn draw_key(x, y, size) { ring(x, y + size * 0.12, size * 0.44, size * 0.44, size * 0.11, "star"); line(x + size * 0.42, y + size * 0.34, x + size * 0.94, y + size * 0.34, size * 0.11, "star"); line(x + size * 0.76, y + size * 0.36, x + size * 0.76, y + size * 0.54, size * 0.1, "star"); line(x + size * 0.92, y + size * 0.36, x + size * 0.92, y + size * 0.5, size * 0.1, "star"); }

/* ---- The castle ---- */

fn in_view(z, room) { z > this.cam[1] - 11.0 - room && z < this.cam[1] + 8.5 + room }

fn draw_halls(zone) {
    let lamps = [];
    for i in 0..this.halls.len() {
        let h = this.halls[i];
        for r in [3, h[3] - 3] { for x in [1.1, 9.9] { lamps.push([x, h[2] + r + 0.5, 4.2, mix(zone.lamp, zone.dark, 0.45)]); } }
        if !this.in_view(h[2] + h[3] / 2.0, h[3] / 2.0 + 1.0) { continue; }
        let name = "hall " + h[0] + h[1] + this.zone;
        if model(name) { build_hall(h[0], h[1], zone, this.zone); end_model(); }
        solid_model(name, #{ x: 0.0, y: 0.0, z: h[2] });
        // The flames
        for r in [3, h[3] - 3] { for s in [0, 1] { let x = [0.98, 10.02][s]; let z = h[2] + r + 0.5; if this.in_view(z, 0.0) { let up = wave(7.0, z + s * 2.0) * 0.03; solid_ball(#{ x: x, y: 0.98 + up, z: z, w: 0.17, h: 0.3 + up, d: 0.17, color: zone.lamp, look: "glow" }); } } }
    }
    // The wall at the way in, and night all around
    let z = this.deep * 1.0;
    if model("end " + this.zone) { solid_block(#{ x: 5.5, y: 0.35, z: 0.5, w: 11.0, h: 0.7, d: 1.0, color: zone.wall, look: "stone" }); solid_block(#{ x: 5.5, y: 0.74, z: 0.5, w: 11.16, h: 0.14, d: 1.16, round: 0.05, color: zone.cap }); for s in [-1, 1] { put_box(5.5 + s * 9.6, 0.5, 0.0, 8.2, 1.0, 60.0, mix(zone.wall, zone.night, 0.62)); } put_box(5.5, 0.3, 11.0, 11.0, 0.6, 20.0, mix(zone.wall, zone.night, 0.7)); end_model(); }
    solid_model("end " + this.zone, #{ x: 0.0, y: 0.0, z: z });
    // (The way out, with stairs that go up into the light)
    if this.in_view(-2.0, 2.0) { put_box(5.5, 0.4, -14.3, 11.0, 0.8, 24.0, mix(zone.wall, zone.night, 0.7)); for k in 0..5 { solid_block(#{ x: 5.5, y: 0.1 + k * 0.17, z: -0.2 - k * 0.42, w: 1.9, h: 0.2 + k * 0.34, d: 0.46, round: 0.04, color: mix(zone.cap, "star", 0.12 + k * 0.16) }); } for s in [-1, 1] { put_can(5.5 + s * 1.15, 0.8, -2.2, 0.34, 1.6, zone.cap); put_lamp(5.5 + s * 1.15, 1.75, -2.2, 0.34, zone.lamp); } }
    dark(#{ color: zone.dark, much: 0.62, wet: 0.08, rows: this.rows, lamps: lamps });
}

fn build_hall(name, turned, zone, land) {
    let rows = content("halls")[name].rows; let deep = rows.len();
    if turned { let all = []; for r in rows { let out = ""; for c in 0..11 { out += r[10 - c]; } all.push(out); } rows = all; }
    solid_block(#{ x: 5.5, y: -0.2, z: deep / 2.0, w: 11.0, h: 0.4, d: deep * 1.0, color: zone.floor });
    for r in 0..deep { for c in 1..10 { let l = rows[r][c]; if (r + c) % 2 == 0 && l != "#" && l != "~" && l != "=" { solid_block(#{ x: c + 0.5, y: 0.004, z: r + 0.5, w: 0.95, h: 0.03, d: 0.95, round: 0.012, color: mix(zone.floor, zone.tile, 0.8 + luck(r * 11 + c) * 0.2) }); } } }
    // A runner down the middle, where nothing stands on it
    for r in 1..deep { if rows[r][5] == "." || rows[r][5] == "o" { solid_block(#{ x: 5.5, y: 0.02, z: r + 0.5, w: 1.3, h: 0.03, d: 1.0, color: zone.rug }); for s in [-1, 1] { solid_block(#{ x: 5.5 + s * 0.56, y: 0.03, z: r + 0.5, w: 0.07, h: 0.03, d: 1.0, color: "star" }); } } }
    for b in big_boxes(rows, "#") {
        let x = b[0] + b[2] / 2.0; let z = b[1] + b[3] / 2.0; let w = b[2] * 1.0; let d = b[3] * 1.0;
        solid_block(#{ x: x, y: 0.53, z: z, w: w, h: 1.06, d: d, color: zone.wall, look: "stone" });
        solid_block(#{ x: x, y: 1.1, z: z, w: w + 0.12, h: 0.14, d: d + 0.12, round: 0.05, color: zone.cap });
    }
    // (An owl has a perch of its own in place of a pillar)
    let perches = []; for who in content("halls")[name].who { if who.k == "owl" { let at = who.way[0]; perches.push(at[1] * 11 + if turned { 10 - at[0] } else { at[0] }); } }
    for r in 0..deep { for c in 1..10 {
        let x = c + 0.5; let z = r + 0.5; let l = rows[r][c]; let k = r * 11 + c;
        if perches.contains(k) { continue; }
        if l == "I" {
            put_can(x, 0.09, z, 0.98, 0.18, zone.cap); solid_can(#{ x: x, y: 0.72, z: z, w: 0.68, h: 1.2, color: mix(zone.wall, zone.cap, 0.5), look: "stone" }); put_can(x, 1.36, z, 0.96, 0.16, zone.cap); put_ball(x, 1.52, z, 0.34, "star");
        } else if l == "B" { build_stuff(x, z, land, k); }
        else if l == "D" { build_frame(x, z); }
        else if l == "~" {
            for q in 0..3 { solid_block(#{ x: x, y: 0.05, z: z - 0.32 + q * 0.32, w: 0.98, h: 0.09, d: 0.27, round: 0.02, roll: (luck(k * 3 + q) - 0.5) * 2.5, color: mix("#a86f4c", "#7c4a3a", luck(k + q * 5)), look: "wood" }); }
            for s in [-1, 1] { put_ball(x + s * 0.36, 0.1, z, 0.07, "#ffe0a0"); }
        } else if l == "=" {
            // Bars that end a little over the floor, where it's wet
            solid_block(#{ x: x, y: 0.01, z: z, w: 1.0, h: 0.04, d: 1.0, color: mix(zone.floor, zone.night, 0.5) });
            solid_block(#{ x: x, y: 0.035, z: z, w: 0.86, h: 0.03, d: 0.86, round: 0.01, color: "#7fd4ff", look: "jelly" });
            for q in 0..4 { put_can(x - 0.375 + q * 0.25, 0.66, z, 0.1, 0.9, "iron"); put_can(x - 0.375 + q * 0.25, 0.2, z, 0.1, 0.12, "iron", 1.0); }
            put_box(x, 1.12, z, 1.1, 0.16, 0.24, "iron", 0.05); put_box(x, 0.5, z, 1.0, 0.07, 0.13, "iron", 0.03);
        }
    } }
    // On the walls that face you: shields, frames with the King in them, and shelves
    for r in 0..deep - 1 { for c in 1..10 {
        if rows[r][c] != "#" || rows[r + 1][c] == "#" || abs(c - 5) < 2 || c % 2 == 1 { continue; }
        let x = c + 0.5; let z = r + 1.04; let k = (r * 5 + c) % 3;
        if k == 0 { put_box(x, 0.62, z, 0.62, 0.68, 0.07, "star", 0.03); put_box(x, 0.62, z + 0.03, 0.5, 0.55, 0.06, zone.night); put_egg(x, 0.55, z + 0.06, 0.3, 0.3, 0.08, "king"); for q in [-1, 1] { put_ball(x + q * 0.07, 0.6, z + 0.12, 0.08, "light"); put_ball(x + q * 0.07, 0.59, z + 0.16, 0.035, "ink"); } put_box(x, 0.72, z + 0.09, 0.2, 0.06, 0.08, "star"); for q in [-1, 0, 1] { put_can(x + q * 0.075, 0.78, z + 0.09, 0.06, 0.09, "star", 0); } }
        else if k == 1 { solid_can(#{ x: x, y: 0.62, z: z, w: 0.6, h: 0.1, tilt: 90, color: zone.rug }); solid_can(#{ x: x, y: 0.62, z: z + 0.03, w: 0.42, h: 0.1, tilt: 90, color: "star" }); solid_can(#{ x: x, y: 0.62, z: z + 0.05, w: 0.2, h: 0.12, tilt: 90, color: zone.rug }); }
        else { put_box(x, 0.6, z, 0.78, 0.07, 0.2, zone.cap, 0.02); for q in 0..3 {
            // A round flask, a square bottle, and a tall one, each with a neck and a cork
            let o = x + [-0.24, 0.02, 0.26][q]; let color = ["leaf", zone.rug, "#7fd4ff"][q]; let up = [0.22, 0.18, 0.28][q];
            if q == 0 { put_ball(o, 0.73, z + 0.02, 0.21, color); } else if q == 1 { put_box(o, 0.72, z + 0.02, 0.17, 0.18, 0.14, color, 0.03); } else { put_can(o, 0.75, z + 0.02, 0.13, 0.24, color); put_can(o, 0.89, z + 0.02, 0.13, 0.05, color, 0.5); }
            put_can(o, 0.63 + up, z + 0.02, 0.07, 0.1, mix(color, "light", 0.35)); put_can(o, 0.7 + up, z + 0.02, 0.08, 0.05, "#c98a5a"); put_box(o, 0.72, z + 0.1, 0.09, 0.07, 0.04, "light", 0.01);
        } }
    } }
    // Torches along the sides
    for r in [3, deep - 3] { for s in [0, 1] { let x = [1.0, 10.0][s]; let way = [1.0, -1.0][s]; solid_can(#{ x: x + way * 0.02, y: 0.62, z: r + 0.5, w: 0.17, h: 0.44, top: 1.0, roll: way * -14.0, color: "iron" }); put_can(x + way * 0.0, 0.83, r + 0.5, 0.24, 0.1, "star"); } }
}
// Large things to hide behind, others in each part of the castle
fn build_stuff(x, z, land, k) {
    let a = (luck(k) - 0.5) * 16.0;
    switch land {
        0 => {
            if k % 2 == 0 { draw_barrel(x, 0.0, z, 0.92, 1.05, "#b0644e", "iron"); }
            else {
                // A stove with a glowing window, knobs, and a pot of soup that steams up its lid
                put_box(x, 0.06, z, 0.86, 0.12, 0.8, "#3c4468", 0.03); put_box(x, 0.5, z, 0.96, 0.82, 0.88, "#7c93c9", 0.06); put_box(x, 0.95, z, 1.0, 0.09, 0.94, "#dbe6ff", 0.03);
                put_box(x, 0.4, z + 0.44, 0.74, 0.48, 0.06, "#5c70a8", 0.04); put_box(x, 0.37, z + 0.47, 0.5, 0.26, 0.05, "#3a2038", 0.04); solid_block(#{ x: x, y: 0.35, z: z + 0.485, w: 0.42, h: 0.17, d: 0.05, round: 0.03, color: "#ff9a3c", look: "glow" }); put_rod(x, 0.6, z + 0.51, 0.06, 0.6, "#f0f4ff", 0, 90);
                for q in 0..4 { solid_can(#{ x: x + (q - 1.5) * 0.21, y: 0.79, z: z + 0.46, w: 0.11, h: 0.07, tilt: 90, round: 0.02, color: if q % 2 == 0 { "star" } else { "#f0f4ff" } }); }
                put_can(x + 0.24, 1.0, z - 0.2, 0.34, 0.04, "#3c4468"); put_can(x + 0.24, 1.02, z - 0.2, 0.2, 0.04, "#ff7a4a");
                put_can(x - 0.14, 1.14, z + 0.04, 0.46, 0.28, "#e0713f", 1.06); put_can(x - 0.14, 1.28, z + 0.04, 0.53, 0.05, "#f09a5c"); solid_ball(#{ x: x - 0.14, y: 1.3, z: z + 0.04, w: 0.46, h: 0.18, color: "#f09a5c" }); put_ball(x - 0.14, 1.41, z + 0.04, 0.11, "star"); for s in [-1, 1] { put_box(x - 0.14 + s * 0.29, 1.2, z + 0.04, 0.12, 0.05, 0.15, "#8f3f28", 0.02); }
            }
        }
        1 => {
            // Old armor on a stand
            let steel = "#c5d0ec"; let dim = "#8d9cc6";
            put_box(x, 0.09, z, 0.92, 0.18, 0.9, "#5b4a94", 0.05); put_box(x, 0.2, z, 0.76, 0.06, 0.74, "star", 0.02);
            // Boots, a belt, a breastplate with a ridge, and round shoulders
            for s in [-1, 1] { put_can(x + s * 0.13, 0.38, z, 0.19, 0.34, dim, 0.86); put_egg(x + s * 0.13, 0.27, z + 0.08, 0.2, 0.14, 0.32, steel); put_ball(x + s * 0.13, 0.5, z + 0.04, 0.17, steel); }
            put_can(x, 0.6, z, 0.46, 0.14, dim, 0.8); put_can(x, 0.68, z, 0.4, 0.06, "star"); solid_can(#{ x: x, y: 0.86, z: z, w: 0.42, h: 0.34, top: 1.4, color: steel }); put_egg(x, 0.93, z + 0.11, 0.46, 0.38, 0.32, steel); solid_block(#{ x: x, y: 0.9, z: z + 0.26, w: 0.05, h: 0.34, d: 0.05, color: "star" });
            for s in [-1, 1] { put_egg(x + s * 0.33, 1.02, z, 0.3, 0.26, 0.34, steel); put_egg(x + s * 0.35, 1.0, z, 0.32, 0.08, 0.36, "star"); put_can(x + s * 0.38, 0.82, z + 0.03, 0.14, 0.3, dim); put_ball(x + s * 0.38, 0.64, z + 0.07, 0.17, steel); }
            // A helmet with a slit to look out of, a visor with holes, and a red plume
            put_can(x, 1.13, z, 0.26, 0.08, dim); put_can(x, 1.27, z, 0.38, 0.24, steel); put_ball(x, 1.38, z, 0.385, steel); put_box(x, 1.31, z + 0.17, 0.31, 0.055, 0.08, "#1d1538", 0.02); solid_ball(#{ x: x, y: 1.23, z: z + 0.09, w: 0.36, h: 0.15, d: 0.3, color: dim }); put_box(x, 1.38, z + 0.14, 0.05, 0.22, 0.15, "star", 0.02);
            for q in 0..5 { put_ball(x, 1.6 + 0.07 * (2 - abs(q - 1)), z + 0.12 - q * 0.1, 0.2 - q * 0.015, "#e0506a"); }
            // Its long axe
            put_can(x + 0.42, 0.95, z + 0.16, 0.06, 1.5, "#a8543f"); solid_can(#{ x: x + 0.42, y: 1.78, z: z + 0.16, w: 0.11, h: 0.24, top: 0, color: steel }); solid_can(#{ x: x + 0.34, y: 1.56, z: z + 0.16, w: 0.32, h: 0.05, tilt: 90, sides: 6, color: steel }); put_ball(x + 0.42, 1.56, z + 0.16, 0.12, "star");
        }
        2 => {
            // A basket of washing
            draw_basket(x, 0.0, z, 0.98, 0.74, "#d9a35f");
            for s in [-1, 1] { for q in 0..5 { let r = (q - 2) * 0.7; put_ball(x + s * (0.5 + cos(r) * 0.1), 0.62 + sin(r) * 0.13, z, 0.07, "#f0c284"); } }
            // Folded towels with stripes on their ends, and a sock over the edge
            for q in 0..3 { let color = ["#ffffff", "#ff9ec4", "#8fd8ff", "#ffe08a"][(k + q) % 4]; let o = (q - 1) * 0.24; let up = 0.84 + (q % 2) * 0.05; let turn = (luck(k + q) - 0.5) * 16.0;
                for y in 0..2 { solid_block(#{ x: x + o, y: up + y * 0.12, z: z - 0.04, w: 0.25, h: 0.115, d: 0.62 - y * 0.05, round: 0.055, turn: turn, color: if y == 0 { color } else { mix(color, "light", 0.35) } }); }
                solid_block(#{ x: x + o + sin(turn.to_radians()) * 0.2, y: up + 0.12, z: z + 0.16, w: 0.26, h: 0.125, d: 0.07, round: 0.03, turn: turn, color: "#5f86d8" }); }
            solid_block(#{ x: x + 0.12, y: 0.66, z: z + 0.52, w: 0.16, h: 0.34, d: 0.08, round: 0.04, color: "light" }); solid_ball(#{ x: x + 0.17, y: 0.47, z: z + 0.53, w: 0.27, h: 0.16, d: 0.12, roll: 12, color: "light" }); for y in [0.62, 0.71] { put_box(x + 0.12, y, z + 0.525, 0.17, 0.04, 0.09, "#e0506a", 0.01); }
        }
        _ => {
            // Shelves full of books, with a globe or a pile of them on top
            if k % 2 == 0 { put_can(x + 0.1, 1.35, z, 0.26, 0.07, "#a8543f"); put_ball(x + 0.1, 1.55, z, 0.34, "#4fa8e8"); for q in 0..4 { put_egg(x + 0.1 + sin(q * 1.9) * 0.1, 1.56 + (q % 2) * 0.09 - 0.04, z + 0.09 + cos(q * 1.9) * 0.04, 0.17, 0.12, "#5fc870"); } solid_can(#{ x: x + 0.1, y: 1.55, z: z, w: 0.42, h: 0.03, roll: 66, color: "star" }); }
            else { for q in 0..3 { let turn = (luck(k + q) - 0.5) * 40.0; solid_block(#{ x: x, y: 1.38 + q * 0.11, z: z, w: 0.56, h: 0.1, d: 0.4, round: 0.02, turn: turn, color: ["#4fa8e8", "#e0506a", "#58c08a"][q] }); solid_block(#{ x: x, y: 1.38 + q * 0.11, z: z + 0.02, w: 0.52, h: 0.065, d: 0.4, turn: turn, color: "#fff6e4" }); } }
            solid_block(#{ x: x, y: 0.62, z: z, w: 0.98, h: 1.24, d: 0.8, round: 0.04, color: "#5a2f5e" }); put_box(x, 1.27, z, 1.04, 0.09, 0.88, "star", 0.03);
            for row in 0..2 { put_box(x, 0.36 + row * 0.48, z + 0.36, 0.84, 0.38, 0.1, "#2b1538"); for q in 0..6 { let h = 0.24 + luck(k * 3 + q + row * 7) * 0.12; put_box(x - 0.34 + q * 0.136, 0.17 + row * 0.48 + h / 2.0, z + 0.38, 0.11, h, 0.1, ["#e0506a", "#4fa8e8", "#ffc83d", "#58c08a", "#c98be0"][(q + k + row) % 5]); } }
        }
    }
}

// The frame a locked door hangs in, which stays when it's open: two posts, a beam, and a worn step
fn build_frame(x, z) {
    for s in [-1, 1] { put_box(x + s * 0.46, 0.58, z, 0.13, 1.16, 0.96, "#6a7499", 0.03); put_ball(x + s * 0.46, 1.24, z + 0.3, 0.17, "star"); }
    put_box(x, 1.14, z, 1.04, 0.12, 0.5, "#6a7499", 0.03); put_box(x, 0.03, z, 0.86, 0.06, 0.96, "#8d97b8", 0.02);
}
// A locked door: planks, iron straps with studs that taper, and a gold lock
fn build_door() {
    put_box(0, 0.55, -0.04, 0.82, 1.04, 0.2, "#4a2433");
    for q in 0..4 { solid_block(#{ x: (q - 1.5) * 0.21, y: 0.55, z: 0.02, w: 0.2, h: 1.04, d: 0.26, round: 0.03, color: if q % 2 == 0 { "#a8543f" } else { "#96472f" }, look: "wood" }); }
    for y in [0.24, 0.88] { put_box(0, y, 0.15, 0.8, 0.09, 0.06, "iron", 0.02); for q in 0..5 { put_ball((q - 2) * 0.17, y, 0.19, 0.06, "#c5d0ec"); } }
    solid_can(#{ y: 0.56, z: 0.17, w: 0.38, h: 0.1, tilt: 90, round: 0.03, color: "star" }); solid_can(#{ y: 0.56, z: 0.2, w: 0.28, h: 0.08, tilt: 90, round: 0.02, color: "#ffe08a" }); solid_can(#{ y: 0.6, z: 0.24, w: 0.11, h: 0.03, tilt: 90, color: "ink" }); put_box(0, 0.52, 0.24, 0.055, 0.15, 0.03, "ink");
}

// What's there once and gone later, or moves
fn draw_things(zone) {
    if new_shape("pillow", 1) { shape("pillow", 1, #{ parts: [#{ form: "block", y: 0.3, w: 0.86, h: 0.2, d: 0.62, round: 0.1, color: "pillow" }, #{ y: 0.3, w: 0.8, h: 0.42, d: 0.56, color: "pillow", soft: 0.2 }, #{ form: "block", y: 0.3, w: 0.16, h: 0.44, d: 0.5, round: 0.05, color: "hero", soft: 0.05 }] }); }
    let first = limit((this.cam[1] - 11.0).to_int(), 0, this.deep); let last = limit((this.cam[1] + 8.5).to_int(), 0, this.deep);
    for r in first..last { for c in 1..10 {
        let what = this.cells[r * 11 + c];
        if what < 2 || what == 3 || what == 4 || what > 6 { continue; }
        let x = c + 0.5; let z = r + 0.5;
        switch what {
            2 => { let up = 0.42 + wave(1.8, x + z) * 0.06; solid_shape("pillow", #{ x: x, y: up - 0.2, z: z, size: 0.86, turn: this.time * 40.0 % 360.0, tilt: 18.0 }); glow_at(x, 0.4, z, 0.13, "light"); }
            5 => { put_key(x, 0.62 + wave(2.0, z) * 0.06, z, 1.5, "star"); glow_at(x, 0.6, z, 0.12, "star"); }
            6 => { let near = this.pot < 0 && abs(this.x - x) < 0.8 && abs(this.z - z) < 0.9; this.draw_curtain(x, z, zone, near); }
            _ => {}
        }
    } }
    // Doors, each on its hinge, which swing into the room behind once they're unlocked
    for h in this.halls {
        if !this.in_view(h[2] + h[3] / 2.0, h[3] / 2.0) { continue; }
        let rows = content("halls")[h[0]].rows;
        for r in 0..rows.len() {
            let c = rows[r].index_of("D"); if c < 0 { continue; } if h[1] { c = 10 - c; }
            let z = h[2] + r + 0.5; if !this.in_view(z, 1.0) { continue; }
            if model("locked door") { build_door(); end_model(); }
            let turn = glide("door" + (h[2] + r) + " " + c, if this.cells[(h[2] + r) * 11 + c] == 8 { 0.0 } else { 98.0 }); let a = turn / 57.29578;
            solid_model("locked door", #{ x: c + 0.11 + cos(a) * 0.4, y: 0, z: z - 0.1 - sin(a) * 0.4, turn: turn });
        }
    }
    for i in 0..this.pots.len() { let p = this.pots[i]; if this.in_view(p[1], 0.0) { this.draw_pot(i, p); } }
    for c in this.carts { if this.in_view(c.z, 0.0) { this.draw_cart(c); } }
}
fn glow_at(x, y, z, size, color) { let at = on_screen(x, y, z); if at != () { glow(at.x - size / 2.0, at.y - size / 2.0, size, size, size / 2.0, fade(color, 0.16)); } }
fn draw_curtain(x, z, zone, near) {
    put_box(x, 1.12, z, 1.3, 0.1, 0.14, "star", 0.04);
    for q in 0..5 {
        let side = if q < 2 { -1.0 } else if q > 2 { 1.0 } else { 0.0 };
        if near && q == 2 { continue; }
        let at = x - 0.4 + q * 0.2 + if near { side * 0.12 } else { 0.0 };
        solid_can(#{ x: at, y: 0.6, z: z + sin(q * 2.0) * 0.05, w: 0.24, h: 0.98, top: 0.75, roll: wave(1.0, q) * 1.5 - side * if near { 8.0 } else { 0.0 }, color: mix(zone.rug, "ink", if q % 2 == 0 { 0.0 } else { 0.18 }) });
    }
}
fn draw_pot(i, p) {
    let me = this.pot == i; let x = p[0]; let z = p[1];
    if model("pot") {
        solid_can(#{ y: 0.25, w: 0.6, h: 0.5, top: 1.28, color: "#e0713f" }); solid_can(#{ y: 0.5, w: 0.86, h: 0.14, round: 0.05, color: "#f08a52" }); solid_can(#{ y: 0.55, w: 0.68, h: 0.06, color: "#4a3038" });
        for q in 0..6 { let r = q * 1.0472; put_ball(sin(r) * 0.36, 0.3, cos(r) * 0.36, 0.1, "#ffd9a0"); }
        end_model();
    }
    solid_model("pot", #{ x: x, y: 0.0, z: z });
    if me && this.phase != "caught" { return; }
    // An empty pot has a small flag where it waits for you, and the last one you hid in has a flower
    if i == this.home { solid_stalk(#{ x: x, y: 0.55, z: z, w: 0.07, h: 0.45, top: 0.6, lean_x: 0.1, color: "leaf" }); for q in 0..5 { let r = q * 1.2566 + 0.3; put_ball(x + 0.1 + sin(r) * 0.12, 1.02 + cos(r) * 0.12, z + 0.02, 0.15, "light"); } put_ball(x + 0.1, 1.02, z + 0.08, 0.13, "star"); }
    else { for s in [-1, 1] { solid_ball(#{ x: x + s * 0.09, y: 0.66, z: z, w: 0.2, h: 0.1, d: 0.12, roll: s * 30.0, color: "leaf" }); } }
}
fn draw_cart(c) {
    let x = c.x; let z = c.z; let spin = (c.x + c.z) * 150.0;
    if model("cart") {
        solid_block(#{ y: 0.62, w: 1.16, h: 0.8, d: 0.9, round: 0.08, color: "#ffffff" }); solid_block(#{ y: 1.04, w: 1.26, h: 0.08, d: 1.0, round: 0.03, color: "#ff9ec4" });
        for q in 0..6 { put_can(-0.5 + q * 0.2, 0.96, 0.47, 0.19, 0.16, "#ff9ec4"); }
        for q in 0..4 { put_box(-0.36 + (q % 2) * 0.66, 1.16 + (q / 2) * 0.15, -0.05, 0.56, 0.15, 0.6, ["#8fd8ff", "#ffe08a", "#ffffff", "#b9f0c4"][q], 0.06); }
        end_model();
    }
    solid_model("cart", #{ x: x, y: 0.0, z: z });
    for q in 0..4 { solid_can(#{ x: x + [-0.42, 0.42][q % 2], y: 0.13, z: z + [-0.3, 0.42][q / 2], w: 0.26, h: 0.08, tilt: 90, roll: spin, color: "iron" }); }
    // The one who pushes can't see over it
    let to = c.stops[c.to]; let way = if abs(to[0] - x) < 0.01 && abs(to[1] - z) < 0.01 { () } else { way_to([x, z], to) }; let r = (way ?? 90.0) * 0.0174533;
    solid_goo(#{ name: "pusher", x: x - sin(r) * 1.0, y: 0.0, z: z - cos(r) * 0.9, size: 0.62, color: "leaf", turn: way ?? 0.0, mood: "happy", wears: ["beanie"] });
}

/* ---- Everybody in the castle, and what they see ---- */

fn draw_goos(zone) {
    for i in 0..this.goos.len() {
        let g = this.goos[i];
        if !this.in_view(g.z, 1.0) { continue; }
        let eyes = eyes_of(g.k); let sees = g.sees > 0.0 && this.phase == "play" || (this.phase == "caught" && this.by == i);
        // What they see, as light on the floor that stops at walls, in narrow slices
        let n = if g.k == "owl" { 6 } else { 9 }; let each = eyes[1] * 2.0 / n; let half = tan(each * 0.00872665);
        let color = if sees { "#ff5a4a" } else if g.k == "mop" { "#3fe0d4" } else { "#ffcf3a" };
        for k in 0..n {
            let a = g.a - eyes[1] + each * (k + 0.5); let far = this.look_far(g.x, g.z, a, eyes[0]); let r = a * 0.0174533;
            // (A slice has its point at the goo, and gets as wide as it's long)
            solid_block(#{ x: g.x + sin(r) * far / 2.0, y: 0.125, z: g.z + cos(r) * far / 2.0, w: far, h: 0.012, d: far * half, fan: each, turn: a + 90.0, color: fade(color, if sees { 0.8 } else { 0.66 }), look: "glow" });
        }
        this.draw_one(g, i, eyes[2], sees);
        if g.ear > 0.0 && this.phase == "play" { let at = on_screen(g.x, eyes[2] + 0.55, g.z); text_on_scene("?", at.x, at.y, 0.085, "light"); }
        if sees { let at = on_screen(g.x, eyes[2] + 0.62, g.z); let pop = 1.0 + changed("sees" + i, sees) * 0.5; rect(at.x - 0.028 * pop, at.y - 0.045 * pop, 0.056 * pop, 0.09 * pop, 0.024, "#ff5a4a"); text("!", at.x, at.y + 0.003, 0.075 * pop, "light"); }
    }
}
fn draw_one(g, i, size, sees) {
    let r = g.a * 0.0174533; let name = "goo " + i; let y = 0.0;
    let mood = if sees { "surprised" } else if g.ear > 0.0 { "worried" } else { "happy" };
    switch g.k {
        "owl" => {
            if model("perch") { put_can(0.0, 0.16, 0.0, 0.92, 0.32, "#8f9ac0"); put_can(0.0, 0.4, 0.0, 0.7, 0.2, "#aab4d6"); end_model(); }
            solid_model("perch", #{ x: g.x, y: 0.0, z: g.z });
            if new_shape("owl", 1) { shape("owl", 1, #{ parts: [#{ y: 0.42, w: 0.74, h: 0.84, d: 0.68, color: "#aab4d6" }, #{ y: 0.86, w: 0.78, h: 0.56, d: 0.66, color: "#bcc6e4", soft: 0.12 }, #{ form: "can", x: -0.25, y: 1.16, w: 0.2, h: 0.32, top: 0.1, roll: 16, color: "#8f9ac0", soft: 0.06 }, #{ form: "can", x: 0.25, y: 1.16, w: 0.2, h: 0.32, top: 0.1, roll: -16, color: "#8f9ac0", soft: 0.06 }, #{ x: -0.38, y: 0.46, w: 0.18, h: 0.56, d: 0.44, color: "#8f9ac0", soft: 0.05 }, #{ x: 0.38, y: 0.46, w: 0.18, h: 0.56, d: 0.44, color: "#8f9ac0", soft: 0.05 }, #{ form: "can", y: 0.72, z: 0.36, w: 0.13, h: 0.18, top: 0.1, tilt: 120, color: "star", soft: 0.02 }] }); }
            solid_shape("owl", #{ x: g.x, y: 0.5, z: g.z, turn: g.a, size: 0.9 });
            let c = cos(r); let s = sin(r);
            for q in [-1, 1] { let px = g.x + s * 0.3 + c * q * 0.17; let pz = g.z + c * 0.3 - s * q * 0.17; put_lamp(px, 1.29, pz, 0.25, if sees { "#ff5a4a" } else { "#ffe27a" }); put_ball(px + s * 0.1, 1.29, pz + c * 0.1, 0.12, "ink"); }
        }
        "king" => solid_goo(#{ name: "king", x: g.x, y: y, z: g.z, size: size, color: "king", turn: g.a, mood: if sees { "angry" } else { "sleepy" }, wears: ["crown", "cape"] }),
        "mop" => {
            solid_goo(#{ name: name, x: g.x, y: y, z: g.z, size: size, color: "mop", eyes: "one", turn: g.a, mood: mood, wears: ["beanie"] });
            let swing = sin(this.time * 6.0) * 0.3; let px = g.x + sin(r) * 0.62 + cos(r) * swing; let pz = g.z + cos(r) * 0.62 - sin(r) * swing;
            solid_can(#{ x: (px + g.x + cos(r) * 0.4) / 2.0, y: 0.55, z: (pz + g.z - sin(r) * 0.4) / 2.0, w: 0.07, h: 1.1, turn: g.a, tilt: -24.0, color: "#ffd9a0" });
            for q in 0..4 { put_egg(px + cos(r) * (q - 1.5) * 0.13, 0.1, pz - sin(r) * (q - 1.5) * 0.13, 0.2, 0.2, "light"); }
        }
        _ => {
            solid_goo(#{ name: name, x: g.x, y: y, z: g.z, size: size, color: "guard", eyes: "slits", turn: g.a, mood: mood, wears: ["helmet"] });
            // A lantern in the hand
            let px = g.x + sin(r) * 0.4 + cos(r) * -0.44; let pz = g.z + cos(r) * 0.4 + sin(r) * 0.44;
            put_can(px, 0.66, pz, 0.2, 0.05, "iron"); put_lamp(px, 0.52, pz, 0.21, if sees { "#ff8a6a" } else { "#ffe27a" }); put_can(px, 0.38, pz, 0.2, 0.05, "iron");
        }
    }
}

fn draw_me() {
    let x = this.x; let z = this.z; let seen = this.alarm > 0.02;
    if this.phase == "caught" {
        // Up in surprise, then down into the floor
        let t = 1.25 - this.wait; let size = if t < 0.75 { 0.86 } else { max(0.86 * (1.0 - (t - 0.75) / 0.5), 0.05) };
        solid_goo(#{ name: "hero", x: x, y: max(sin(min(t, 0.4) * 7.85), 0.0) * 0.5, z: z, size: size, color: "hero", mood: if t < 0.75 { "surprised" } else { "worried" }, turn: this.face });
        return;
    }
    if this.pot >= 0 {
        // A plant, with leaves all around, that dares to look when nobody is near
        let near = false; for g in this.goos { if distance(g.x, g.z, x, z) < 3.4 { near = true; break; } }
        let sway = wave(1.3, 0.0) * 4.0;
        solid_goo(#{ name: "hero", x: x, y: 0.42, z: z, w: 0.66, h: 0.72, d: 0.66, color: "hero", mood: if this.phase == "won" { "joy" } else if near { "asleep" } else { "happy" }, turn: 0.0 });
        for q in 0..7 { let r = q * 0.8976 + 0.45; solid_ball(#{ x: x + sin(r) * 0.4, y: 0.72, z: z + cos(r) * 0.4, w: 0.24, h: 0.08, d: 0.56, turn: r * 57.2958, tilt: -38.0 + sway, color: if q % 2 == 0 { "leaf" } else { "leaf2" } }); }
        for q in 0..5 { let r = q * 1.2566; put_ball(x + sin(r) * 0.15, 1.2 + cos(r) * 0.03, z + cos(r) * 0.15, 0.2, "#ff8fb8"); } put_ball(x, 1.24, z, 0.18, "star");
        return;
    }
    let m = this.melt; let size = 0.86;
    let mood = if this.phase == "won" { "joy" } else if seen { "worried" } else { "happy" };
    solid_goo(#{ name: "hero", x: x, y: 0.03, z: z, w: size * (1.0 + m * 0.62), h: size * (1.0 - m * 0.74), d: size * (1.0 + m * 0.5), color: "hero", mood: mood, turn: if m > 0.5 { 0.0 } else { this.face }, loose: 1.0 - m * 0.7, wears: if m > 0.35 { [] } else { ["sprout"] } });
    if m > 0.6 { for q in 0..3 { let r = q * 2.1 + 0.7; solid_ball(#{ x: x + sin(r) * 0.78 * m, y: 0.04, z: z + cos(r) * 0.58 * m, w: 0.34 - q * 0.06, h: 0.07, d: 0.26 - q * 0.04, color: fade("hero", 0.85), look: "jelly" }); } }
    // How much longer they're fooled
    if seen && this.phase == "play" {
        let at = on_screen(x, 1.0 - m * 0.5, z); let y = at.y - 0.075;
        bar(this.alarm, at.x - 0.09, y, 0.18, 0.034, if this.alarm > 0.6 { "#ff5a4a" } else { "star" });
        draw_eye(at.x - 0.135, y - 0.012, 0.058, true);
    }
}

/* ---- Behind the map: the castle at night ---- */

fn draw_castle() {
    let land = this.trek.page; let zone = content("zones")[land];
    camera(0.0, 6.4, 26.0, 0.0, 5.6, 0.0, 21.0);
    sky(zone.night, mix(zone.night, zone.wall, 0.75)); haze(mix(zone.night, zone.wall, 0.6), 34, 90); sunlight(-0.5, 0.6, 0.6, 0.62);
    put_lamp(3.5, 12.2, -18.0, 2.4, "#fff3c0");
    for i in 0..14 { let x = (luck(i * 3 + 1) - 0.5) * 22.0; let y = 5.0 + luck(i * 7 + 2) * 9.5; put_lamp(x, y, -26.0, 0.07 + abs(wave(0.8, i)) * 0.07, "#ffffff"); }
    if model("castle " + land) {
        solid_ball(#{ x: 0.0, y: -6.0, z: -5.0, w: 34.0, h: 12.6, d: 20.0, color: mix("leaf", zone.night, 0.5), look: "grass" });
        for t in [[-4.0, 6.4, 2.5], [4.0, 5.6, 2.5], [-1.7, 9.4, 2.7], [2.0, 8.0, 2.2]] {
            let z = if abs(t[0]) > 3.0 { -1.0 } else { -4.0 };
            solid_can(#{ x: t[0], y: t[1] / 2.0, z: z, w: t[2], h: t[1], color: zone.wall, look: "stone" }); put_can(t[0], t[1], z, t[2] * 1.18, 0.5, zone.cap); solid_can(#{ x: t[0], y: t[1] + 1.35, z: z, w: t[2] * 1.3, h: 2.4, top: 0, color: zone.rug }); put_ball(t[0], t[1] + 2.6, z, 0.3, "star");
            for k in 0..(t[1] / 2.4).to_int() { put_box(t[0] + [-0.3, 0.35][k % 2], 1.6 + k * 2.3, z + t[2] / 2.0 - 0.05, 0.42, 0.75, 0.2, "#ffd86a", 0.1); }
        }
        solid_block(#{ x: 0.0, y: 1.9, z: -1.2, w: 7.0, h: 3.8, d: 1.8, color: zone.wall, look: "stone" });
        for k in 0..7 { put_box(-3.0 + k, 4.0, -0.6, 0.6, 0.6, 0.6, zone.cap, 0.06); }
        solid_can(#{ x: 0.0, y: 1.3, z: -0.28, w: 2.0, h: 0.2, tilt: 90, color: "#2b1538" }); put_box(0.0, 0.7, -0.28, 2.0, 1.4, 0.2, "#2b1538");
        end_model();
    }
    solid_model("castle " + land, #{});
}
