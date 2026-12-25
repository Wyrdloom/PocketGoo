// Goo Airport. The field is seen from above: X from -5 to 5, and Z from -8 at the top to 8. An airport in `content.ports` has
// strips [x, z, degrees it's landed on toward (0 is down the screen), how long, kind, whether both ends take planes], where a
// kind is 0 for planes, 1 for seaplanes, which need water, and 2 for copters, whose strip is a round pad. It may also have
// hills [x, z, how wide from the middle], clouds [x, z, right, down, seconds], geese (seconds between flocks), wind (seconds
// until a strip is landed on from its other end), and night. A flight plan in `content.plans` is [airport, how many,
// seconds between them, how many of each kind out of ten as [0, 1, 2, 3]], where 3 is a jet: quick, and lands as a plane does.

fn theme() { #{ star: "gold", good: "good", button: "button", path: "path" } }
fn journey() { let names = []; for p in content("ports") { names.push(p.name); } #{ pages: names, each: 4, called: "Shift", back: "Back", wild: "Extra Shift", more: "Extra Shifts" } }
fn paces() { [1.05, 0.95, 0.75, 1.6] }
fn colors() { ["#ff5f5f", "#2fc4b2", "#ffb02e", "#a06ae8"] }
fn kind_signs() { ["leaf", "drop", "sun", "bolt"] }
fn near() { 0.95 }

fn start(puzzle) {
    let game = #{ v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, time: 0.0, port: #{}, look: 0, plan: [], planes: [], sent: 0, landed: 0, misses: 0, after: 0.0, held: -1, won: 0, wait: 0.0, spot: [0.0, 2.0], keys: false, flipped: false, wind: 0.0, flock: (), next_flock: 0.0, line: "", line_left: 0.0, luck: 7, drawn: 0, queue: [] };
    game.trek.screen = "map";
    game.set_shift(#{ port: content("ports")[0], look: 0, plan: content("plans")[0] }, 1);
    game.tell("start");
    game
}

/* ---- Shifts ---- */

fn set_shift(shift, seed) {
    this.port = shift.port; this.look = shift.look; this.plan = shift.plan; this.luck = seed * 7919 + 13;
    this.planes = []; this.sent = 0; this.landed = 0; this.misses = 0; this.after = 0.6; this.held = -1; this.won = 0; this.wait = 0.0; this.time = 0.0; this.flipped = false; this.wind = (this.port.wind ?? 0) * 1.0; this.flock = (); this.next_flock = (this.port.geese ?? 0) * 0.6; this.line = ""; this.line_left = 0.0; this.keys = false; this.spot = [0.0, 2.0]; this.drawn = 0;
    // The kinds in turn, so there's never only one sort for long
    this.queue = []; let shares = this.plan[3]; let have = [0.0, 0.0, 0.0, 0.0];
    for i in 0..this.plan[1] { let best = -1; for k in 0..4 { if shares[k] == 0 { continue; } have[k] += shares[k] + this.dice(100) / 100.0; if best < 0 || have[k] > have[best] { best = k; } } have[best] -= 10.0; this.queue.push(best); }
}
fn begin(n) {
    let last = trek_last();
    if n >= 1 && n <= last { let plan = content("plans")[n - 1]; this.set_shift(#{ port: content("ports")[plan[0]], look: plan[0], plan: plan }, n); if n == trek_first(trek_page(n)) && n > 1 { this.tell("page" + trek_page(n)); } }
    else { this.set_shift(if n == 0 { make_level(8, today()) } else { make_level(n) }, if n == 0 { today() } else { n }); }
}
// Extra shifts: one of the airports, turned over, with more in the air
fn make(plan) {
    let look = random(5); let port = content("ports")[look]; let flip = random(2) == 0;
    if flip {
        for i in 0..port.strips.len() { port.strips[i][0] = -port.strips[i][0]; port.strips[i][2] = -port.strips[i][2]; }
        for i in 0..port.hills.len() { port.hills[i][0] = -port.hills[i][0]; }
        port.hall[0] = -port.hall[0];
        for i in 0..port.clouds.len() { port.clouds[i][0] = -port.clouds[i][0]; port.clouds[i][2] = -port.clouds[i][2]; }
        if port.water != () { port.water[0] = -port.water[0]; }
        port.flip = true;
    }
    let shares = [0, 0, 0, 0]; for s in port.strips { shares[s[4]] += 3; } if random(2) == 0 { shares[3] = 1 + random(2); }
    if look != 2 && look != 3 && random(3) == 0 { port.geese = 17; }
    #{ port: port, look: look, plan: [look, (14 + plan.hard * 12).round().to_int(), 4.6 - plan.hard * 0.9, shares] }
}

/* ---- Strips ---- */

fn way_of(degrees) { let a = degrees * 0.0174533; [sin(a), cos(a)] }
// Where a strip is landed on, as [x, z, degrees], for each end that takes planes now
fn mouths(s) {
    if s[4] == 2 { return [[s[0] * 1.0, s[1] * 1.0, s[2] * 1.0]]; }
    let w = way_of(s[2]); let h = s[3] / 2.0; let a = [s[0] - w[0] * h, s[1] - w[1] * h, s[2] * 1.0]; let b = [s[0] + w[0] * h, s[1] + w[1] * h, s[2] + 180.0];
    if s[5] == true { [a, b] } else if this.flipped { [b] } else { [a] }
}
fn takes(strip, kind) { strip[4] == if kind == 3 { 0 } else { kind } }

/* ---- Flying ---- */

fn on_frame(seconds) {
    if demo() { if this.demo_trek(seconds, 6, this.trek.screen == "end") { this.time += seconds; return true; } if this.trek.screen == "play" { this.demo_fly(seconds); } }
    if this.trek.screen != "play" { this.time += seconds; return true; }
    if this.talk_frame(seconds) { this.time += seconds; return true; }
    let step = min(seconds, 0.05); this.time += step; this.line_left = max(this.line_left - step, 0.0);
    if this.won > 0 { this.wait -= step; this.roll_on(step); if this.wait <= 0.0 { this.trek.screen = "end"; if this.trek.level == trek_last() { this.tell("end"); } } return true; }
    if this.keys { this.keys_on(step); }
    this.after -= step;
    if this.after <= 0.0 && this.sent < this.plan[1] { this.arrive(); this.after = this.plan[2] * (if this.sent < 3 { 1.35 } else { 1.0 }); }
    // Nobody in the air? Then the next one needn't wait
    if this.planes.len() == 0 && this.after > 0.8 { this.after = 0.8; }
    if this.wind > 0.0 { this.wind -= step; if this.wind <= 0.0 { this.turn_wind(); } }
    this.fly(step); this.flock_on(step); this.meet();
    true
}
fn arrive() {
    let kind = this.queue[this.sent]; let side = this.dice(4); let k = this.dice(100) / 100.0;
    let at = switch side { 0 => [-4.2 + k * 8.4, -8.6], 1 => [-6.0, -6.0 + k * 9.0], 2 => [6.0, -6.0 + k * 9.0], _ => [-4.2 + k * 8.4, 8.2] };
    // (Never right on top of somebody who's just come)
    for p in this.planes { if distance(p.x, p.z, at[0], at[1]) < 3.0 { at = [-at[0], if side == 0 || side == 3 { at[1] } else { -at[1] }]; break; } }
    let to = [(this.dice(100) - 50) / 25.0, (this.dice(100) - 50) / 20.0];
    this.sent += 1;
    this.planes.push(#{ id: this.sent, kind: kind, x: at[0] * 1.0, z: at[1] * 1.0, a: atan(to[0] - at[0], to[1] - at[1]) * 57.2958, path: [], goal: -1, end: 0, phase: "fly", t: 0.0, safe: 0.0, lean: 0.0 });
    sound("come");
}
fn turned(from, to, most) { let d = ((to - from) % 360.0 + 540.0) % 360.0 - 180.0; from + limit(d, -most, most) }
fn turn_wind() {
    this.flipped = !this.flipped; this.wind = this.port.wind * 1.0; sound("wind"); this.tells("The wind has turned! Land from the other end");
    for i in 0..this.planes.len() { let p = this.planes[i]; if p.phase == "fly" && p.goal >= 0 && p.kind != 2 && this.port.strips[p.goal][5] != true { this.planes[i].goal = -1; this.planes[i].path = []; } }
}
fn tells(words) { this.line = words; this.line_left = 2.8; }
fn cloud_at(c) { let k = 0.5 - 0.5 * cos(this.time / c[4] * 6.2832); [c[0] + c[2] * k, c[1] + c[3] * k] }
fn fly(step) {
    for i in 0..this.planes.len() {
        let p = this.planes[i]; p.safe = max(p.safe - step, 0.0); let was = p.a;
        if p.phase == "loop" { p.t -= step; if p.t <= 0.0 { p.phase = "fly"; } this.planes[i] = p; continue; }
        if p.phase == "land" { p = this.land_on(p, step); this.planes[i] = p; continue; }
        let pace = paces()[p.kind];
        for c in this.port.clouds { let at = this.cloud_at(c); if distance(at[0], at[1], p.x, p.z) < 1.5 { pace *= 0.45; } }
        let left = pace * step;
        if p.path.len() > 0 {
            // Along the way that was drawn
            while left > 0.0 && p.path.len() > 0 {
                let to = p.path[0]; let d = distance(p.x, p.z, to[0], to[1]);
                if d <= left { p.x = to[0]; p.z = to[1]; left -= d; p.path.remove(0); }
                else { p.x += (to[0] - p.x) / d * left; p.z += (to[1] - p.z) / d * left; p.a = turned(p.a, atan(to[0] - p.x, to[1] - p.z) * 57.2958, 260.0 * step); left = 0.0; }
            }
            if p.path.len() == 0 && p.goal >= 0 { p.phase = "land"; p.t = 0.0; sound("land"); }
        } else {
            // On its own it flies on, and turns back at the edge and beside hills
            let to = p.a; if abs(p.x) > 4.0 || p.z < -6.3 || p.z > 6.0 { to = atan(-p.x * 0.6, 0.4 - p.z * 0.6) * 57.2958; }
            for h in this.port.hills { if distance(h[0], h[1], p.x, p.z) < h[2] + 1.0 { to = atan(p.x - h[0], p.z - h[1]) * 57.2958; } }
            p.a = turned(p.a, to, 85.0 * step); let w = way_of(p.a); p.x += w[0] * left; p.z += w[1] * left;
        }
        p.lean = p.lean * 0.9 + limit((p.a - was) / step * 0.2, -28.0, 28.0) * 0.1;
        this.planes[i] = p;
    }
    this.gone();
}
fn land_on(p, step) {
    p.t += step; let s = this.port.strips[p.goal];
    if s[4] != 2 { let m = this.mouths_were(s, p.end); let k = 1.0 - limit(p.t / 1.7, 0.0, 1.0); let f = (1.0 - k * k) * s[3] * 0.86; let w = way_of(m[2]); p.x = m[0] + w[0] * f; p.z = m[1] + w[1] * f; p.a = turned(p.a, m[2], 400.0 * step); }
    p.lean *= 0.85;
    p
}
fn mouths_were(s, end) { let w = way_of(s[2]); let h = s[3] / 2.0; if end == 0 { [s[0] - w[0] * h, s[1] - w[1] * h, s[2] * 1.0] } else { [s[0] + w[0] * h, s[1] + w[1] * h, s[2] + 180.0] } }
fn roll_on(step) { for i in 0..this.planes.len() { if this.planes[i].phase == "land" { this.planes[i] = this.land_on(this.planes[i], step); } } this.gone(); }
fn gone() {
    let i = 0;
    while i < this.planes.len() {
        let p = this.planes[i];
        if p.phase == "land" && p.t >= 0.5 && p.counted != true {
            this.planes[i].counted = true; this.landed += 1; sound("down"); let at = this.view(p.x, p.z, 0.6); burst(at[0], at[1], colors()[p.kind], 12);
            if this.landed == this.plan[1] {
                this.won = if this.misses == 0 { 3 } else if this.misses <= 1 { 2 } else { 1 };
                this.trek_won(this.won); this.wait = 1.8; this.held = -1; sound("win"); fireworks(["gold", "hero", "good", "button"], 0.4);
            }
        }
        if p.phase == "land" && p.t >= 2.5 { if this.held >= 0 && this.planes[this.held].id == p.id { this.held = -1; } let id = if this.held >= 0 { this.planes[this.held].id } else { -1 }; this.planes.remove(i); this.held = -1; for k in 0..this.planes.len() { if this.planes[k].id == id { this.held = k; } } }
        else { i += 1; }
    }
}
// Two who come too close both loop the loop, and go on after it. It costs a star, and never the shift
fn meet() {
    let n = this.planes.len();
    for i in 0..n {
        let a = this.planes[i]; if a.phase != "fly" || a.safe > 0.0 || abs(a.x) > 5.3 || abs(a.z) > 7.6 { continue; }
        for j in i + 1..n {
            let b = this.planes[j]; if b.phase != "fly" || b.safe > 0.0 || distance(a.x, a.z, b.x, b.z) > near() { continue; }
            this.missed(i); this.missed(j); this.misses += 1; this.tells(["Whoa! That was close", "Eek! Mind your wings", "Oops! After you. No, after you"][this.misses % 3]);
            break;
        }
    }
}
fn missed(i) { this.planes[i].phase = "loop"; this.planes[i].t = 1.5; this.planes[i].safe = 4.0; sound("whoa"); shake(0.25); let p = this.planes[i]; let at = this.view(p.x, p.z, 1.3); burst(at[0], at[1], "light", 10); }
fn flock_on(step) {
    if (this.port.geese ?? 0) == 0 { return; }
    if this.flock == () { this.next_flock -= step; if this.next_flock <= 0.0 { let left = this.dice(2) == 0; this.flock = #{ x: if left { -6.5 } else { 6.5 }, z: -4.5 + this.dice(80) / 10.0, way: if left { 1.0 } else { -1.0 } }; sound("honk"); } return; }
    this.flock.x += this.flock.way * 1.1 * step; let f = this.flock;
    if abs(f.x) > 7.0 { this.flock = (); this.next_flock = this.port.geese * 1.0; return; }
    for i in 0..this.planes.len() { let p = this.planes[i]; if p.phase == "fly" && p.safe <= 0.0 && abs(p.x) < 5.3 && distance(p.x, p.z, f.x, f.z) < 1.15 { this.missed(i); this.misses += 1; this.tells("HONK! The geese were here first"); } }
}

/* ---- Drawing a way ---- */

fn closest(x, z, far) { let best = -1; for i in 0..this.planes.len() { let p = this.planes[i]; if p.phase == "land" { continue; } let d = distance(p.x, p.z, x, z); if d < far { far = d; best = i; } } best }
fn take(x, z) { let i = this.closest(x, z, 1.35); if i < 0 { return false; } this.held = i; this.planes[i].path = []; this.planes[i].goal = -1; this.drawn += 1; sound("tap"); true }
// On to a place, in short steps, around hills, until it comes to where that plane lands
fn draw_to(x, z) {
    if this.held < 0 || this.held >= this.planes.len() { return; }
    let p = this.planes[this.held]; if p.phase == "land" || p.goal >= 0 { return; }
    x = limit(x, -5.0, 5.0); z = limit(z, -7.6, 7.4);
    let path = p.path; let last = if path.len() > 0 { path[path.len() - 1] } else { [p.x, p.z] };
    let d = distance(last[0], last[1], x, z);
    for turns in 0..40 {
        if d < 0.3 || path.len() > 110 { break; }
        let nx = last[0] + (x - last[0]) / d * 0.3; let nz = last[1] + (z - last[1]) / d * 0.3;
        for h in this.port.hills { let r = distance(h[0], h[1], nx, nz); if r < h[2] + 0.35 { let q = (h[2] + 0.36) / max(r, 0.01); nx = h[0] + (nx - h[0]) * q; nz = h[1] + (nz - h[1]) * q; } }
        if distance(nx, nz, last[0], last[1]) < 0.06 { break; }
        last = [nx, nz]; path.push(last);
        for i in 0..this.port.strips.len() {
            let s = this.port.strips[i]; if !takes(s, p.kind) { continue; }
            let ends = this.mouths(s);
            for m in ends { if distance(m[0], m[1], nx, nz) < 0.75 { path.push([m[0], m[1]]); p.goal = i; p.end = if s[4] != 2 && distance(m[0], m[1], this.mouths_were(s, 0)[0], this.mouths_were(s, 0)[1]) > 0.1 { 1 } else { 0 }; p.path = path; this.planes[this.held] = p; this.held = -1; sound("set"); return; } }
        }
        d = distance(last[0], last[1], x, z);
    }
    p.path = path; this.planes[this.held] = p;
}
fn on_press(x, y) {
    if this.trek.screen != "play" || this.talking() || this.won > 0 { return false; }
    set_view(); let at = on_ground(x, y, 1.3); if at == () { return false; } this.keys = false;
    this.take(at.x, at.z); "keep"
}
fn on_move(x, y) { if this.trek.screen != "play" || this.held < 0 { return false; } set_view(); let at = on_ground(x, y, 1.3); if at == () { return false; } this.draw_to(at.x, at.z); "keep" }
fn on_release(x, y) { if this.held < 0 { return false; } this.held = -1; "keep" }
fn keys_on(step) {
    let s = this.steer(); if s[0] == 0.0 && s[1] == 0.0 { return; }
    this.spot = [limit(this.spot[0] + s[0] * 5.5 * step, -4.8, 4.8), limit(this.spot[1] + s[1] * 6.5 * step, -7.2, 7.0)];
    if this.held >= 0 { this.draw_to(this.spot[0], this.spot[1]); }
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.trek.screen != "play" { return false; }
    if is_steering(key) { this.keys = true; return true; }
    if key == " " || key == "Enter" { if this.won > 0 { return true; } this.keys = true; if this.held >= 0 { this.held = -1; } else if this.take(this.spot[0], this.spot[1]) { } return true; }
    if this.won > 0 { return false; }
    if key == "m" { this.held = -1; this.open_trek(); return true; }
    false
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    if this.won > 0 { return []; }
    [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.1, label: "Open the map" }]
}
fn on_spot(id) { if this.talk_spot(id) { return "keep"; } if this.trek.screen == "play" && id == "map" { sound("tap"); this.held = -1; this.open_trek(); return "keep"; } this.trek_spot(id) }
fn status() { "" }
fn finished() { false }
fn share() { if this.trek.screen != "end" { return ""; } let line = ""; for i in 0..3 { line += if i < this.won { "⭐" } else { "▫️" }; } "Goo Airport, " + this.trek_name() + "\n" + line + " " + this.landed + " landed, " + (if this.misses == 0 { "not one close call" } else { this.misses + " close calls" }) }

/* ---- A demo ---- */

// Draws the way down that keeps farthest from everybody, and draws one again when two would meet
fn demo_fly(seconds) {
    if this.won > 0 { return; }
    if this.auto.rest == () { this.auto.rest = 0.0; this.auto.way = []; }
    this.auto.rest += seconds;
    if this.auto.way.len() > 0 {
        // A finger that slides along the way
        if this.held < 0 { this.auto.way = []; this.auto.rest = 0.0; return; }
        let left = 9.0 * min(seconds, 0.05);
        while left > 0.0 && this.auto.way.len() > 0 {
            let to = this.auto.way[0]; let at = this.auto.at; let d = distance(at[0], at[1], to[0], to[1]);
            if d <= left { this.auto.at = to; this.auto.way.remove(0); left -= d; } else { this.auto.at = [at[0] + (to[0] - at[0]) / d * left, at[1] + (to[1] - at[1]) / d * left]; left = 0.0; }
            this.draw_to(this.auto.at[0], this.auto.at[1]);
        }
        if this.auto.way.len() == 0 { this.held = -1; this.auto.rest = 0.0; }
        return;
    }
    if this.auto.rest < 0.35 { return; }
    this.auto.rest = 0.0;
    // Where everybody will be, five times a second
    let flights = []; for p in this.planes { flights.push(if p.phase == "land" { [] } else { this.demo_flight(p) }); }
    let who = -1; let near = 9.0;
    for i in 0..this.planes.len() { let p = this.planes[i]; if p.phase == "fly" && p.goal < 0 && abs(p.x) < 5.2 && abs(p.z) < 7.4 { who = i; break; } }
    if who < 0 {
        for i in 0..this.planes.len() { let p = this.planes[i]; if p.phase != "fly" || abs(p.x) > 5.2 || abs(p.z) > 7.4 { continue; } let d = this.demo_room(flights, i, flights[i]); if d < 1.1 { who = i; near = d; break; } }
        if who < 0 { return; }
    }
    let p = this.planes[who]; let best = -99.0; let to = [];
    for s in this.port.strips { if takes(s, p.kind) { for m in this.mouths(s) {
        let d = max(distance(p.x, p.z, m[0], m[1]), 0.1); let sx = (m[1] - p.z) / d; let sz = (p.x - m[0]) / d;
        for off in [0.0, 1.4, -1.4, 2.8, -2.8, 4.4, -4.4] {
            let way = if off == 0.0 { [[m[0], m[1]]] } else { [[limit((p.x + m[0]) / 2.0 + sx * off, -4.8, 4.8), limit((p.z + m[1]) / 2.0 + sz * off, -6.6, 7.0)], [m[0], m[1]]] };
            let flight = go_along(p.x, p.z, way, paces()[p.kind] * 0.2); let worth = min(this.demo_room(flights, who, flight), 1.9) * 3.0 - flight.len() * paces()[p.kind] * 0.024;
            for h in this.port.hills { for f in flight { if distance(h[0], h[1], f[0], f[1]) < h[2] + 0.3 { worth -= 20.0; break; } } }
            if worth > best { best = worth; to = way; }
        }
    } } }
    if to.len() == 0 || p.goal >= 0 && best < near * 3.0 { return; }
    this.held = who; this.planes[who].path = []; this.planes[who].goal = -1; this.drawn += 1; sound("tap");
    this.auto.way = to; this.auto.at = [p.x, p.z];
}
// The places somebody comes by, going along a way
fn go_along(x, z, way, step) {
    let all = [[x, z]]; let left = step;
    for to in way {
        let d = distance(x, z, to[0], to[1]);
        while d >= left && all.len() < 60 { x += (to[0] - x) / d * left; z += (to[1] - z) / d * left; d -= left; left = step; all.push([x, z]); }
        left -= d; x = to[0]; z = to[1];
        if all.len() >= 60 { break; }
    }
    all
}
fn demo_flight(p) {
    let way = p.path;
    if way.len() == 0 || p.goal < 0 { let last = if way.len() == 0 { [p.x, p.z] } else { way[way.len() - 1] }; let w = way_of(p.a); way.push([last[0] + w[0] * 5.0, last[1] + w[1] * 5.0]); }
    go_along(p.x, p.z, way, paces()[p.kind] * 0.2)
}
// The closest anybody else comes to a flight, geese too
fn demo_room(flights, who, mine) {
    let least = 9.0; let f = this.flock;
    for i in 0..flights.len() { if i == who { continue; } let other = flights[i]; for k in 0..min(mine.len(), other.len()) { least = min(least, distance(mine[k][0], mine[k][1], other[k][0], other[k][1])); } }
    if f != () { for k in 0..mine.len() { least = min(least, distance(mine[k][0], mine[k][1], f.x + f.way * 0.22 * k, f.z) - 0.3); } }
    least
}

/* ---- Drawing ---- */

fn set_view() { camera_flat(0.0, 18.0, 8.5, 0.0, 0.0, 0.05, 10.9); }
fn view(x, z, y) { set_view(); let at = on_screen(x, y, z); if at == () { [0.5, 0.5] } else { [at.x, at.y] } }

fn plane_models() {
    let c = colors();
    for k in 0..4 {
        if model("flyer" + k) {
            let main = c[k]; let soft = mix(main, "#ffffff", 0.65);
            if k == 2 {
                put_egg(0, 0, 0.05, 0.72, 0.62, 0.95, main); put_egg(0, 0.05, 0.3, 0.6, 0.45, 0.55, "#cfeeff"); put_box(0, 0.04, -0.72, 0.13, 0.13, 0.8, main, 0.05); put_box(0, 0.16, -1.08, 0.07, 0.34, 0.2, soft, 0.03);
                for s in [-1, 1] { put_box(s * 0.3, -0.38, 0.0, 0.08, 0.08, 0.85, "#5a6480", 0.04); put_box(s * 0.27, -0.28, 0.0, 0.05, 0.2, 0.05, "#5a6480"); } put_can(0, 0.4, 0, 0.1, 0.24, "#5a6480");
            } else {
                put_egg(0, 0, 0, if k == 3 { 0.46 } else { 0.58 }, 0.52, if k == 3 { 1.7 } else { 1.4 }, main);
                if k == 3 { for s in [-1, 1] { solid_block(#{ x: s * 0.42, y: -0.02, z: -0.22, w: 0.95, h: 0.08, d: 0.42, turn: s * 32, round: 0.04, color: soft }); } } else { put_box(0, 0.05, 0.08, 2.0, 0.09, 0.46, soft, 0.04); for s in [-1, 1] { put_box(s * 0.88, 0.06, 0.08, 0.2, 0.1, 0.47, main, 0.04); } }
                put_box(0, 0.05, -0.62, 0.8, 0.07, 0.26, soft, 0.03); put_box(0, 0.24, -0.64, 0.07, 0.42, 0.28, main, 0.03);
                if k == 1 { for s in [-1, 1] { put_egg(s * 0.34, -0.42, 0.08, 0.2, 0.18, 1.1, "#ffffff"); put_box(s * 0.3, -0.24, 0.08, 0.05, 0.3, 0.08, "#8a94b0"); } }
                if k < 2 { put_ball(0, 0, 0.7, 0.2, "#ffd84a"); } else { put_can(0, 0, -0.84, 0.26, 0.12, "#5a6480"); }
            }
            end_model();
        }
    }
    if model("prop") { put_box(0, 0, 0, 0.78, 0.08, 0.04, "#fff6e0", 0.02); end_model(); }
    if model("rotor") { put_box(0, 0, 0, 1.7, 0.03, 0.1, "#fff6e0"); put_box(0, 0, 0, 0.1, 0.03, 1.7, "#fff6e0"); end_model(); }
}
fn draw_plane(p) {
    let h = 1.3; let size = 1.0; let tilt = 0.0; let turn = p.a;
    if p.phase == "land" { let k = limit(p.t / 0.7, 0.0, 1.0); h = 1.3 - 0.93 * k; if p.t > 2.0 { size = max(1.0 - (p.t - 2.0) * 2.0, 0.05); } }
    if p.phase == "loop" { let k = p.t / 1.5; h += sin(k * 3.1416) * 1.0; tilt = k * 360.0; }
    if this.held >= 0 && this.held < this.planes.len() && this.planes[this.held].id == p.id { size = 1.14; }
    let w = way_of(turn);
    solid_model("flyer" + p.kind, #{ x: p.x, y: h, z: p.z, turn: turn, tilt: tilt, roll: p.lean, size: size });
    if p.kind == 2 { solid_model("rotor", #{ x: p.x, y: h + 0.54 * size, z: p.z, turn: this.time * 900.0 % 360.0, size: size }); }
    else if p.kind < 2 { solid_model("prop", #{ x: p.x + w[0] * 0.78 * size, y: h, z: p.z + w[1] * 0.78 * size, turn: turn, roll: this.time * 1100.0 % 360.0, size: size }); }
    if p.phase != "loop" { solid_goo(#{ name: "pilot" + p.id, x: p.x + w[0] * 0.1, y: h + 0.1 * size, z: p.z + w[1] * 0.1, size: 0.52 * size, color: ["#ffe27a", "#ff9fd0", "#7fd8ff", "#ffffff"][p.kind], turn: limit(((turn % 360.0) + 540.0) % 360.0 - 180.0, -70.0, 70.0), mood: if p.phase == "land" { "joy" } else if p.safe > 2.0 { "dizzy" } else { "happy" }, wears: ["helmet"], foot: 1 }); }
}

fn lands() { [#{ grass: "#79c653", tree: "#4aa648", road: "#5b6078", wall: "#fff1dc", roof: "#ff6f61" }, #{ grass: "#8fce6a", tree: "#58b070", road: "#5b6078", wall: "#e8f6ff", roof: "#2f9ad0" }, #{ grass: "#a8c860", tree: "#4a9a5a", road: "#6a6070", wall: "#ffe8c8", roof: "#d0704a" }, #{ grass: "#a4d67a", tree: "#6ab04a", road: "#5b6078", wall: "#fff6e0", roof: "#f0a030" }, #{ grass: "#4a8a5c", tree: "#3a7a58", road: "#4a4f6a", wall: "#d8d0f8", roof: "#8a5cd0" }][this.look] }
fn draw_field() {
    let l = this.lands(); let port = this.port;
    if port.night == true { sunlight(-0.4, 0.8, 0.35, 0.32); } else { sunlight(-0.45, 0.8, 0.35, 1.0); }
    // A mown field in stripes, as far as is seen, or on an island at Windy Cape
    let isle = this.look == 3;
    let side = if port.flip == true { "b" } else { "" };
    if model("field " + this.look + side) {
        if isle { solid_block(#{ x: 0, y: -0.22, z: 0.1, w: 10.7, h: 0.4, d: 16.6, round: 0.2, color: "#f3dfa8", look: "sand" }); }
        let wide = if isle { 9.7 } else { 11.4 }; let n = if isle { 12 } else { 26 }; let deep = 1.28;
        for i in 0..n { solid_block(#{ x: 0, y: -0.05, z: (i - (n - 1) / 2.0) * deep, w: if isle { wide } else { 40.0 }, h: 0.12, d: deep, color: mix(l.grass, l.tree, if i % 2 == 0 { 0.34 } else { 0.12 }), look: "road" }); }
        // Clover in patches, and longer tufts at their edges
        for i in 0..16 { let x = (luck(i * 7 + 1) - 0.5) * (wide - 2.4); let z = (luck(i * 3 + 9) - 0.5) * 14.0; for k in 0..3 { solid_can(#{ x: x + (luck(i * 3 + k) - 0.5) * 0.9, y: 0.004 + k * 0.002, z: z + (luck(i * 5 + k + 40) - 0.5) * 0.7, w: 0.6 + luck(i + k * 9) * 0.7, h: 0.03, color: mix(l.grass, l.tree, 0.42), look: "road" }); } }
        for i in 0..46 { let x = (luck(i * 3 + 1) - 0.5) * (wide - 0.6); let z = (luck(i * 5 + 2) - 0.5) * 15.0; put_can(x, 0.03, z, 0.1, 0.05, ["#fff6d0", "#ffd0e0", "#ffe27a"][i % 3]); }
        let t = port.hall; let s = port.strips[0];
        solid_block(#{ x: t[0], y: 0.02, z: t[1] + 0.35, w: 2.9, h: 0.07, d: 2.2, round: 0.03, color: mix(l.road, "#ffffff", 0.28) }); for i in 0..5 { solid_block(#{ x: t[0] - 1.16 + i * 0.58, y: 0.065, z: t[1] + 1.2, w: 0.05, h: 0.02, d: 0.42, color: "#ffe27a" }); }
        let dx = s[0] - t[0]; let dz = s[1] - t[1]; solid_block(#{ x: t[0] + dx / 2.0, y: 0.015, z: t[1] + dz / 2.0, w: 0.62, h: 0.07, d: distance(0, 0, dx, dz), turn: atan(dx, dz) * 57.2958, color: mix(l.road, "#ffffff", 0.28) }); solid_block(#{ x: t[0] + dx / 2.0, y: 0.055, z: t[1] + dz / 2.0, w: 0.06, h: 0.02, d: distance(0, 0, dx, dz), turn: atan(dx, dz) * 57.2958, color: "#ffe27a" });
        end_model();
    }
    if isle { solid_block(#{ x: 0, y: -0.5, z: 0, w: 70, h: 0.4, d: 44, color: "#2f9fdc", look: "water", flow: this.time }); }
    solid_model("field " + this.look + side, #{ x: 0, y: 0, z: 0 });
    if port.water != () { let w = port.water; solid_can(#{ x: w[0], y: 0.02, z: w[1], w: w[2] + 0.9, d: w[3] + 0.9, h: 0.1, color: "#f0dca0", look: "sand" }); solid_can(#{ x: w[0], y: 0.06, z: w[1], w: w[2], d: w[3], h: 0.1, color: "#3aa8e0", look: "water", flow: this.time }); }
    plane_models();
    if model("things " + this.trek.level, this.look * 2 + if port.flip == true { 1 } else { 0 }) {
        for i in 0..port.strips.len() {
            let s = port.strips[i]; let w = way_of(s[2]); let c = colors()[s[4]];
            if s[4] == 2 { solid_can(#{ x: s[0], y: 0.06, z: s[1], w: 2.0, h: 0.14, color: "#ffffff" }); solid_can(#{ x: s[0], y: 0.09, z: s[1], w: 1.78, h: 0.14, color: l.road }); solid_can(#{ x: s[0], y: 0.12, z: s[1], w: 1.2, h: 0.11, color: c }); solid_can(#{ x: s[0], y: 0.14, z: s[1], w: 0.95, h: 0.1, color: l.road }); for k in 0..8 { let a = k * 0.7854; put_lamp(s[0] + sin(a) * 1.0, 0.16, s[1] + cos(a) * 1.0, 0.13, "#ffe9a0"); } }
            else if s[4] == 1 { for k in 0..7 { for side in [-1, 1] { let f = (k / 6.0 - 0.5) * s[3]; put_ball(s[0] + w[0] * f + w[1] * side * 0.72, 0.18, s[1] + w[1] * f - w[0] * side * 0.72, 0.24, if k % 2 == 0 { c } else { "#ffffff" }); } } }
            else {
                solid_block(#{ x: s[0], y: 0.03, z: s[1], w: 1.62, h: 0.1, d: s[3] + 0.5, turn: s[2], color: "#e8ecf4" }); solid_block(#{ x: s[0], y: 0.05, z: s[1], w: 1.44, h: 0.1, d: s[3] + 0.32, turn: s[2], color: l.road });
                for k in 0..6 { let f = (k - 2.5) / 7.6 * s[3]; solid_block(#{ x: s[0] + w[0] * f, y: 0.08, z: s[1] + w[1] * f, w: 0.09, h: 0.06, d: s[3] * 0.07, turn: s[2], color: "#ffffff" }); }
                // (Bars across both ends, where wheels touch down, the marks they leave, and a line along each side)
                for e in [-1, 1] {
                    for k in 0..6 { let f = e * (s[3] * 0.5 - 0.2); let q = (k - 2.5) * 0.2; solid_block(#{ x: s[0] + w[0] * f + w[1] * q, y: 0.08, z: s[1] + w[1] * f - w[0] * q, w: 0.1, h: 0.06, d: 0.46, turn: s[2], color: "#ffffff" }); }
                    for q in [-0.22, 0.22] { let f = e * s[3] * 0.3; solid_block(#{ x: s[0] + w[0] * f + w[1] * q, y: 0.075, z: s[1] + w[1] * f - w[0] * q, w: 0.08, h: 0.06, d: s[3] * 0.26, turn: s[2], color: mix(l.road, "#1a1c2c", 0.4) }); }
                    solid_block(#{ x: s[0] + w[1] * e * 0.66, y: 0.08, z: s[1] - w[0] * e * 0.66, w: 0.05, h: 0.06, d: s[3] + 0.2, turn: s[2], color: "#ffffff" });
                    let f = e * (s[3] * 0.5 + 0.27); solid_block(#{ x: s[0] + w[0] * f, y: 0.09, z: s[1] + w[1] * f, w: 1.62, h: 0.08, d: 0.1, turn: s[2], color: c });
                }
                for k in 0..6 { for side in [-1, 1] { let f = (k / 5.0 - 0.5) * s[3]; put_lamp(s[0] + w[0] * f + w[1] * side * 0.84, 0.14, s[1] + w[1] * f - w[0] * side * 0.84, 0.13, "#ffe9a0"); } }
            }
        }
        for i in 0..port.hills.len() { let h = port.hills[i]; solid_can(#{ x: h[0], y: 0.9, z: h[1], w: h[2] * 2.0, h: 2.0, top: 0.42, round: 0.3, color: "#8a7a94", look: "rock" }); solid_can(#{ x: h[0] + 0.1, y: 1.95, z: h[1], w: h[2] * 0.84, h: 0.75, top: 0.25, round: 0.15, color: "#ffffff" }); put_bush(h[0] - h[2] * 0.8, 0.1, h[1] + h[2] * 0.5, 0.8, 0.6, l.tree); put_bush(h[0] + h[2] * 0.7, 0.1, h[1] + h[2] * 0.7, 0.6, 0.5, l.tree); }
        // The hall, and its tower
        let t = port.hall; stand_box(t[0], 0, t[1], 2.0, 0.8, 1.0, l.wall); stand_box(t[0], 0.78, t[1], 2.15, 0.16, 1.15, l.roof); for k in -2..3 { put_box(t[0] + k * 0.38, 0.44, t[1] + 0.5, 0.31, 0.42, 0.05, "#ffffff", 0.03); put_box(t[0] + k * 0.38, 0.44, t[1] + 0.52, 0.22, 0.32, 0.05, "#5fb8f0", 0.03); }
        put_box(t[0], 0.9, t[1] - 0.02, 1.85, 0.08, 0.86, mix(l.roof, "#ffffff", 0.25), 0.03); for k in 0..3 { put_box(t[0] - 0.75 + k * 0.42, 0.98, t[1] - 0.12, 0.26, 0.14, 0.3, "#dfe5f2", 0.03); put_can(t[0] - 0.75 + k * 0.42, 1.06, t[1] - 0.12, 0.2, 0.04, "#8a94b0"); } put_box(t[0], 0.7, t[1] + 0.68, 2.0, 0.05, 0.34, mix(l.roof, "#ffffff", 0.45), 0.02);
        stand_can(t[0] + 0.62, 0.7, t[1] - 0.1, 0.42, 1.3, 0.8, l.wall); solid_can(#{ x: t[0] + 0.62, y: 2.1, z: t[1] - 0.1, w: 0.7, h: 0.34, top: 1.2, color: "#7fd0ff" }); solid_can(#{ x: t[0] + 0.62, y: 2.36, z: t[1] - 0.1, w: 0.95, h: 0.16, top: 0.7, color: l.roof }); put_lamp(t[0] + 0.62, 2.52, t[1] - 0.1, 0.16, "#ff6a5a");
        end_model();
    }
    solid_model("things " + this.trek.level, #{ x: 0, y: 0, z: 0 });
    // Those who wait to be met
    for i in 0..3 { let t = port.hall; solid_goo(#{ name: "waits" + i, x: t[0] - 1.0 + i * 0.5, y: 0.05, z: t[1] + 0.95 + (i % 2) * 0.22, size: 0.42, color: ["#ff9fd0", "#ffd84a", "#8fe08a"][i], mood: if this.won > 0 || this.landed > 0 && this.time % 7.0 < 2.0 { "joy" } else { "happy" }, wears: [["bow"], ["straw_hat"], ["backpack"]][i], turn: 0 }); }
    let k = 0; for t in [[-5.0, -7.2], [4.9, -7.6], [-5.2, 6.6], [5.1, 7.4], [-5.3, -2.2], [5.4, 0.8], [-5.1, 2.6], [5.3, -3.9], [-3.4, 8.4], [2.2, 8.7], [-1.0, -9.0], [3.1, -9.3]] { k += 1; let clear = true; for s in port.strips { if distance(s[0], s[1], t[0], t[1]) < 1.6 { clear = false; } } if port.water != () && distance(port.water[0], port.water[1], t[0], t[1]) < port.water[3] * 0.6 { clear = false; } if clear { solid_tree(#{ x: t[0], y: 0, z: t[1], w: 1.1 + luck(k) * 0.4, h: 1.3 + luck(k + 9) * 0.5, color: l.tree, trunk: "#7a5a4a", seed: k, kind: if this.look == 2 { "pine" } else { "leafy" } }); } }
    // The windsock points the way they land
    if (port.wind ?? 0) > 0 { let s = port.strips[0]; let a = way_of(s[2] + if this.flipped { 180 } else { 0 }); let x = s[0] + 1.7; let z = s[1]; stand_can(x, 0, z, 0.07, 1.2, 1, "#ffffff"); for i in 0..4 { put_ball(x + a[0] * (0.15 + i * 0.2), 1.2 + wave(4.0, i * 0.5) * 0.04, z + a[1] * (0.15 + i * 0.2), 0.27 - i * 0.04, if i % 2 == 0 { "#ff6a3a" } else { "#ffffff" }); } }
    for i in 0..port.clouds.len() { let at = this.cloud_at(port.clouds[i]); for b in [[0.0, 0.0, 1.5], [-0.85, 0.15, 1.05], [0.85, 0.1, 1.15], [0.25, -0.5, 1.0], [-0.3, 0.5, 0.95]] { solid_ball(#{ x: at[0] + b[0], y: 2.4, z: at[1] + b[1], w: b[2], h: b[2] * 0.55, d: b[2] * 0.85, color: fade("#c8cce8", 0.62) }); } }
    if this.flock != () { let f = this.flock; for i in 0..5 { let side = if i % 2 == 0 { 1.0 } else { -1.0 }; let row = (i + 1) / 2; solid_goo(#{ name: "goose" + i, x: f.x - f.way * row * 0.55, y: 1.25 + wave(5.0, i) * 0.08, z: f.z + side * row * 0.42, size: 0.5, color: "#fdfcf6", wears: ["wings", "puff_tail"], turn: f.way * 62.0, mood: "happy", foot: 0 }); } }
}
fn draw_ways() {
    // (From straight above, a place on the screen is a sum, so it's only worked out from three)
    let o = this.view(0.0, 0.0, 1.3); let ex = this.view(1.0, 0.0, 1.3); let ez = this.view(0.0, 1.0, 1.3); let bx = ex[0] - o[0]; let bz = ez[1] - o[1];
    let g = this.view(0.0, 0.0, 0.2);
    // Where each kind lands: arrows that run in at the right end, with the kind's sign
    for i in 0..this.port.strips.len() {
        let s = this.port.strips[i]; let c = colors()[s[4]]; let want = this.held >= 0 && this.held < this.planes.len() && takes(s, this.planes[this.held].kind); let ends = this.mouths(s);
        for m in ends {
            let x = g[0] + m[0] * bx; let y = g[1] + m[1] * bz; let w = way_of(m[2]);
            let r = if want { 0.075 + wave(6.0, 0) * 0.006 } else { 0.052 };
            if want { glow(x - r * 1.5, y - r * 1.5, r * 3.0, r * 3.0, r, fade("gold", 0.5)); }
            if s[4] != 2 { for k in 0..3 { let f = (this.time * 0.9 + k / 3.0) % 1.0; let q = f * 1.5 - 1.9; sign("arrow", x + w[0] * q * bx - 0.021, y + w[1] * q * bz - 0.021, 0.042, 0.042, fade("light", sin(f * 3.14) * 0.85), atan(w[1], w[0]) * 57.3); } }
            ring(x - r, y - r, r * 2.0, r * 2.0, 0.01, if want { "gold" } else { "light" }); plain_oval(x - r * 0.72, y - r * 0.72, r * 1.44, r * 1.44, fade(c, 0.9)); let q = r * 0.95; sign(kind_signs()[s[4]], x - q / 2.0, y - q / 2.0, q, q, "light");
        }
    }
    for i in 0..this.planes.len() {
        let p = this.planes[i]; if p.phase == "land" || p.path.len() == 0 { continue; }
        let c = if p.goal >= 0 { colors()[p.kind] } else { mix(colors()[p.kind], "#ffffff", 0.45) }; let last = [o[0] + p.x * bx, o[1] + p.z * bz]; let n = p.path.len();
        let k = 0; while k < n { let q = p.path[k]; let at = [o[0] + q[0] * bx, o[1] + q[1] * bz]; line(last[0], last[1], at[0], at[1], 0.017, "#ffffffb8"); last = at; k += if k + 2 >= n { 1 } else { 2 }; }
        k = 1; while k < n { let q = p.path[k]; plain_oval(o[0] + q[0] * bx - 0.006, o[1] + q[1] * bz - 0.006, 0.012, 0.012, c); k += 2; }
        if p.goal < 0 { plain_oval(last[0] - 0.014, last[1] - 0.014, 0.028, 0.028, c); }
    }
    // Two that are getting too close, a kind's sign over each plane, and those who wait for a way
    for i in 0..this.planes.len() {
        let p = this.planes[i]; if p.phase == "land" { continue; } let x = o[0] + p.x * bx; let y = o[1] + p.z * bz;
        for j in 0..this.planes.len() { let b = this.planes[j]; if j != i && b.phase == "fly" && p.phase == "fly" && b.safe <= 0.0 && p.safe <= 0.0 { let d = distance(p.x, p.z, b.x, b.z); if d < 2.1 { let r = 0.085 + wave(9.0, 0) * 0.006; ring(x - r, y - r, r * 2.0, r * 2.0, 0.009, fade("bad", limit((2.1 - d) / 0.8, 0.2, 1.0))); break; } } }
        if p.path.len() == 0 && p.phase == "fly" && abs(p.x) < 5.4 { let b = wave(3.0, i) * 0.006; plain_oval(x + 0.03, y - 0.118 + b, 0.066, 0.066, "#1d2a50d0"); sign(kind_signs()[if p.kind == 3 { 0 } else { p.kind }], x + 0.0435, y - 0.1045 + b, 0.039, 0.039, mix(colors()[p.kind], "#ffffff", 0.25)); }
        // Somebody on the way in from outside
        if abs(p.x) > 5.1 || abs(p.z) > 7.9 { let ax = limit(x, 0.05, 0.95); let ay = limit(y, 0.2, 1.53); sign("arrow", ax - 0.03, ay - 0.03, 0.06, 0.06, fade(colors()[p.kind], 0.6 + wave(6.0, i) * 0.35), atan(way_of(p.a)[1], way_of(p.a)[0]) * 57.3); }
    }
    if this.keys { let x = o[0] + this.spot[0] * bx; let y = o[1] + this.spot[1] * bz; let c = if this.held >= 0 { "gold" } else { "light" }; ring(x - 0.04, y - 0.04, 0.08, 0.08, 0.01, c); plain_oval(x - 0.008, y - 0.008, 0.016, 0.016, c); }
}
fn draw_top() {
    rect(0.03, 0.03, 0.12, 0.1, 0.035, paint("shade")); for i in 0..3 { rect(0.06, 0.056 + i * 0.019, 0.06, 0.01, 0.005, "light"); }
    let name = this.trek_name(); badge(name, 0.17, 0.037, 0.3);
    badge("check", "good", "" + this.landed + "/" + this.plan[1], 0.485, 0.037, 0.225);
    star_badge(if this.misses == 0 { 3 } else if this.misses <= 1 { 2 } else { 1 }, 0.725, 0.037, 0.245);
    if this.line_left > 0.0 { lines_in_pill(this.line, 0.185); }
    else if (this.port.wind ?? 0) > 0 && this.wind < 4.0 { hint("The wind turns in " + (this.wind.to_int() + 1), 0.185); }
    else if this.trek.level == 1 && this.landed == 0 && this.held < 0 && this.planes.len() > 0 && this.planes[0].path.len() == 0 { hint(if this.keys { "Space picks up a plane, then steer" } else { "Slide from a plane to the strip" }, 0.185); }
}
fn draw() {
    set_view(); this.draw_field();
    if this.on_map() { plain_rect(-1.6, -0.6, 4.2, 2.8, "#12306a80"); if this.talking() { this.draw_talk(); return; } this.draw_trek(); return; }
    for p in this.planes { this.draw_plane(p); }
    if this.trek.screen == "end" { this.draw_trek_end(#{ title: ["Everybody's Down!", "Good Landing!", "Smooth as Goo!"][this.won - 1], good: true, stars: this.won, goo: "hero", wears: ["headphones"], says: if this.misses == 0 { "Not one close call" } else if this.misses == 1 { "One close call" } else { "" + this.misses + " close calls. One still gives two stars" } }); this.draw_talk(); return; }
    if this.talking() { this.draw_talk(); return; }
    this.draw_ways(); this.draw_top();
}
