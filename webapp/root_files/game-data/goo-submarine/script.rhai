// Goo Submarine. A dive in `content.dives` is carved out of the ground: `rooms` are round, [x, y, how far from the middle], and
// `ways` run from place to place, [x, y, x, y, how wide]. Places are in squares, 44 across, with the top of the sea at 0.
// Things: friends and pearls [x, y], treasure [x, y], corals that light up when they're pinged [x, y], jellies that swim to and
// fro [x, y, right, down, seconds], eels that come to a ping [x, y], doors that a ping opens [x, y, w, h], and currents that
// push [x, y, w, h, right, down].

fn theme() { #{ star: "gold", good: "good", button: "button", path: "path" } }
fn journey() { let names = []; for d in content("dives") { names.push(d.name); } #{ pages: ["Sunny Shelf", "Singing Caves", "The Old Deep"], each: 5, names: names, called: "Dive", back: "Back", wild: "Dark Water", more: "Dark Water" } }
fn cols() { 44 }
fn sq() { 0.058 }
fn home() { [22.0, 4.0] }
fn seabed() { 9 }
fn reach() { 13.0 }
fn wave_pace() { 15.0 }
fn body() { 0.95 }

fn start(puzzle) {
    let game = #{ v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, stick: (), pull: [0.0, 0.0], time: 0.0,
        dive: #{}, rows: [], x: 22.0, y: 4.0, vx: 0.0, vy: 0.0, face: 1.0, ping: (), wait: 0.0, lit: [], pearls: [], chain: [], saved: 0, treasure: false, bumps: 0, dizzy: 0.0, safe: 0.0, trail: [], eels: [], open: [], won: 0, line: "", line_left: 0.0, moved: false, pinged: 0, friends: [] };
    game.trek.screen = "map";
    game.set_dive(content("dives")[0]);
    game.tell("start");
    game
}

/* ---- Dives ---- */

fn carve(dive) {
    let rows = []; let deep = dive.deep;
    for r in 0..deep { let row = []; row.pad(cols(), if r < seabed() { 0 } else { 1 }); rows.push(row); }
    for r in dive.rooms { rows = dig(rows, r[0], r[1], r[0], r[1], r[2]); }
    for w in dive.ways { rows = dig(rows, w[0], w[1], w[2], w[3], w[4] / 2.0); }
    for d in dive.doors { for r in d[1]..d[1] + d[3] { for c in d[0]..d[0] + d[2] { if rows[r][c] < 1 { rows[r][c] = 2; } } } }
    rows
}
// Clears everything within so far of a line, but for the outermost squares
fn dig(rows, x1, y1, x2, y2, wide) {
    let dx = (x2 - x1) * 1.0; let dy = (y2 - y1) * 1.0; let long = max(dx * dx + dy * dy, 0.0001);
    let top = max((min(y1, y2) - wide).floor().to_int(), seabed()); let low = min((max(y1, y2) + wide).ceiling().to_int(), rows.len() - 2);
    for r in top..low + 1 {
        let row = rows[r];
        for c in max((min(x1, x2) - wide).floor().to_int(), 1)..min((max(x1, x2) + wide).ceiling().to_int(), cols() - 2) + 1 {
            let k = limit(((c + 0.5 - x1) * dx + (r + 0.5 - y1) * dy) / long, 0.0, 1.0);
            if distance(c + 0.5, r + 0.5, x1 + dx * k, y1 + dy * k) <= wide { row[c] = -1; }
        }
        rows[r] = row;
    }
    rows
}
fn set_dive(dive) {
    this.dive = dive; this.rows = carve(dive);
    this.x = home()[0]; this.y = home()[1] + 1.5; this.vx = 0.0; this.vy = 0.0; this.face = 1.0; this.ping = (); this.wait = 0.0; this.lit = []; this.pearls = []; this.chain = []; this.saved = 0; this.treasure = false; this.bumps = 0;
    this.dizzy = 0.0; this.safe = 0.0; this.trail = []; this.won = 0; this.line = ""; this.line_left = 0.0; this.moved = false; this.pinged = 0; this.time = 0.0; this.stick = (); this.pull = [0.0, 0.0];
    this.friends = []; for f in dive.friends { this.friends.push(#{ x: f[0] * 1.0, y: f[1] * 1.0, at: "lost", mark: 0.0 }); }
    this.eels = []; for e in dive.eels { this.eels.push(#{ x: e[0] * 1.0, y: e[1] * 1.0, tx: 0.0, ty: 0.0, after: 0.0, mark: 0.0 }); }
    this.open = []; for d in dive.doors { this.open.push(0.0); }
}
fn begin(n) {
    this.set_dive(if n == 0 { make_level(20, today()) } else { make_level(n) });
    if n > 1 && n <= trek_last() && n == trek_first(trek_page(n)) { this.tell("page" + trek_page(n)); }
    if n > 0 && n <= 15 { this.tell("dive" + n); }
}

fn solid(rows, x, y) { let c = x.floor().to_int(); let r = y.floor().to_int(); if c < 0 || c >= cols() || r >= rows.len() { return true; } if r < 0 { return y < 0.0; } rows[r][c] > 0 }

/* ---- Moving ---- */

fn on_frame(seconds) {
    if demo() {
        if this.demo_trek(seconds, 6, this.trek.screen == "end") { this.time += seconds; return true; }
        if this.trek.screen == "play" { this.demo_swim(min(seconds, 0.05)); let p = this.auto.pull ?? [0.0, 0.0]; if this.won == 0 { this.demo_steer(p[0], p[1]); } }
    }
    if this.trek.screen != "play" { this.time += seconds; return true; }
    if this.talk_frame(seconds) { this.time += seconds; return true; }
    let step = min(seconds, 0.05); this.time += step;
    if this.won > 0 { this.wait -= step; if this.wait <= 0.0 { this.trek.screen = "end"; if this.trek.level == trek_last() { this.tell("end"); } } return true; }
    this.wait = max(this.wait - step, 0.0); this.dizzy = max(this.dizzy - step, 0.0); this.safe = max(this.safe - step, 0.0); this.line_left = max(this.line_left - step, 0.0);
    // (A dive that was saved with a thumb down is opened again without one)
    if this.stick != () && fingers().len() == 0 && !demo() { this.stick_up(); }
    let s = this.steer(); if s[0] != 0.0 || s[1] != 0.0 { this.moved = true; }
    if this.dizzy > 0.0 { s = [0.0, 0.0]; }
    this.vx += s[0] * 17.0 * step; this.vy += s[1] * 17.0 * step;
    for c in this.dive.currents { if this.x > c[0] && this.x < c[0] + c[2] && this.y > c[1] && this.y < c[1] + c[3] { this.vx += c[4] * step; this.vy += c[5] * step; } }
    let slow = max(1.0 - 2.7 * step, 0.0); this.vx *= slow; this.vy *= slow;
    if abs(this.vx) > 0.4 { this.face = if this.vx > 0.0 { 1.0 } else { -1.0 }; }
    this.x += this.vx * step; this.y = max(this.y + this.vy * step, 2.0);
    if this.y <= 2.0 && this.vy < 0.0 { this.vy = 0.0; }
    this.keep_out();
    // The way it came, for the friends behind it
    let last = if this.trail.len() > 0 { this.trail[0] } else { [this.x, this.y + 0.01] };
    if this.trail.len() == 0 || distance(last[0], last[1], this.x, this.y) > 0.35 { this.trail.insert(0, [this.x, this.y]); if this.trail.len() > 36 { this.trail.pop(); } }
    this.ping_on(step); this.doors_on(step); this.foes_on(step); this.finds();
    true
}
// Away from the rock, by feeling all around
fn keep_out() {
    for again in 0..4 {
        let px = 0.0; let py = 0.0;
        for i in 0..12 { let a = i * 0.5236; if solid(this.rows, this.x + cos(a) * body(), this.y + sin(a) * body()) { px -= cos(a); py -= sin(a); } }
        let long = distance(0, 0, px, py); if long < 0.01 { return; }
        px /= long; py /= long; this.x += px * 0.1; this.y += py * 0.1;
        let into = this.vx * px + this.vy * py; if into < 0.0 { this.vx -= px * into * 1.2; this.vy -= py * into * 1.2; }
    }
}
fn ping_now() {
    if this.trek.screen != "play" || this.talking() || this.wait > 0.0 || this.won > 0 || this.dizzy > 0.0 { return false; }
    // What the ring will meet, looked up once: how far the rock is each way
    let hits = []; let rows = this.rows;
    for i in 0..60 { let a = i * 0.10472; let dx = cos(a) * 0.5; let dy = sin(a) * 0.5; let x = this.x; let y = this.y; let far = -1.0; for k in 1..26 { x += dx; y += dy; if solid(rows, x, y) { far = k * 0.5; break; } } hits.push(far); }
    this.ping = #{ x: this.x, y: this.y, t: 0.0, hits: hits, far: () }; this.wait = 1.1; this.pinged += 1;
    // Nobody near? Then somebody hums back from far away, and the ring glows on that side
    let best = 999.0; let who = ();
    for f in this.friends { if f.at == "lost" { let d = distance(this.x, this.y, f.x, f.y); if d < best { best = d; who = f; } } }
    let to = if who == () { if this.chain.len() > 0 { home() } else { () } } else { [who.x, who.y] };
    if to != () { let d = distance(this.x, this.y, to[0], to[1]); if d > 3.0 { this.ping.far = [(to[0] - this.x) / d, (to[1] - this.y) / d, if who == () { 1 } else { 0 }]; } }
    for i in 0..this.eels.len() { let e = this.eels[i]; if distance(e.x, e.y, this.x, this.y) < 12.0 { this.eels[i].tx = this.x; this.eels[i].ty = this.y; this.eels[i].after = 3.4; } }
    sound("ping");
    true
}
fn ping_on(step) {
    if this.ping == () { return; }
    let p = this.ping; let was = p.t * wave_pace(); this.ping.t += step; let now = this.ping.t * wave_pace();
    if this.ping.t > 4.6 { this.ping = (); return; }
    if was > reach() { return; }
    for i in 0..this.dive.corals.len() { if !this.lit.contains(i) { let c = this.dive.corals[i]; let d = distance(p.x, p.y, c[0], c[1]); if d >= was && d < now && d < 7.0 { this.lit.push(i); sound("coral"); } } }
    for i in 0..this.dive.doors.len() { let c = this.dive.doors[i]; let d = distance(p.x, p.y, c[0] + c[2] / 2.0, c[1] + c[3] / 2.0); if d >= was && d < now && d < 8.0 { if this.open[i] <= 0.0 { sound("door"); this.set_door(i, -1); } this.open[i] = 8.0; } }
}
fn set_door(i, v) { let d = this.dive.doors[i]; let base = carve_open(this.dive, d); for r in d[1]..d[1] + d[3] { for c in d[0]..d[0] + d[2] { if base[r - d[1]][c - d[0]] { this.rows[r][c] = v; } } } }
// Which squares of a door lie in its way, and not in the rock beside it
fn carve_open(dive, d) {
    let all = [];
    for r in d[1]..d[1] + d[3] { let row = []; for c in d[0]..d[0] + d[2] {
        let open = false;
        for w in dive.ways { let dx = (w[2] - w[0]) * 1.0; let dy = (w[3] - w[1]) * 1.0; let k = limit(((c + 0.5 - w[0]) * dx + (r + 0.5 - w[1]) * dy) / max(dx * dx + dy * dy, 0.0001), 0.0, 1.0); if distance(c + 0.5, r + 0.5, w[0] + dx * k, w[1] + dy * k) <= w[4] / 2.0 { open = true; } }
        for w in dive.rooms { if distance(c + 0.5, r + 0.5, w[0], w[1]) <= w[2] { open = true; } }
        row.push(open);
    } all.push(row); }
    all
}
fn doors_on(step) {
    for i in 0..this.open.len() {
        if this.open[i] <= 0.0 { continue; }
        this.open[i] -= step;
        if this.open[i] <= 0.0 { let d = this.dive.doors[i]; if this.x > d[0] - 1.5 && this.x < d[0] + d[2] + 1.5 && this.y > d[1] - 1.5 && this.y < d[1] + d[3] + 1.5 { this.open[i] = 0.5; } else { this.set_door(i, 2); sound("shut"); } }
    }
}
fn jelly_at(j, time) { let k = 0.5 - 0.5 * cos(time / j[4] * 6.2832); [j[0] + j[2] * k, j[1] + j[3] * k] }
fn foes_on(step) {
    for j in this.dive.jellies { let at = jelly_at(j, this.time); if distance(at[0], at[1], this.x, this.y) < 1.9 { this.shock("jelly", at); } }
    for i in 0..this.eels.len() {
        let e = this.eels[i]; let h = this.dive.eels[i];
        let to = if e.after > 0.0 { [e.tx, e.ty] } else { [h[0] * 1.0, h[1] * 1.0] };
        this.eels[i].after = max(e.after - step, 0.0);
        let d = distance(e.x, e.y, to[0], to[1]);
        if d > 0.2 { let go_far = min((if e.after > 0.0 { 4.4 } else { 2.2 }) * step / d, 1.0); let nx = e.x + (to[0] - e.x) * go_far; let ny = e.y + (to[1] - e.y) * go_far; if e.after <= 0.0 || !solid(this.rows, nx, ny) { this.eels[i].x = nx; this.eels[i].y = ny; } }
        if distance(e.x, e.y, this.x, this.y) < 1.8 { if this.shock("eel", [e.x, e.y]) { this.eels[i].after = 0.0; } }
    }
}
// A tickle or a sting: dizzy for a moment, and the last friend in line lets go and waits right there
fn shock(by, at) {
    if this.safe > 0.0 { return false; }
    this.safe = 3.2; this.dizzy = 0.9; this.bumps += 1;
    let d = max(distance(at[0], at[1], this.x, this.y), 0.1); this.vx = (this.x - at[0]) / d * 7.0; this.vy = (this.y - at[1]) / d * 7.0;
    if this.chain.len() > 0 { let i = this.chain.pop(); let p = this.behind(this.chain.len()); this.friends[i].at = "lost"; this.friends[i].x = p[0]; this.friends[i].y = p[1]; this.friends[i].wait = this.time + 1.5; this.tells("Eek! Come back for me!"); }
    else { this.tells(if by == "eel" { "That tickles! It only wanted to say hello" } else { "Bzzt! Mind the jellies" }); }
    sound("shock"); shake(0.3);
    true
}
fn tells(words) { this.line = words; this.line_left = 2.6; }
fn behind(k) { let i = 4 + k * 5; if i < this.trail.len() { this.trail[i] } else if this.trail.len() > 0 { this.trail[this.trail.len() - 1] } else { [this.x, this.y] } }
fn looks() { [#{ who: "Pip", color: "#ff7fb8", wears: ["bow"], says: "You found me! I've been humming for hours!" }, #{ who: "Moss", color: "#5fc04a", wears: ["glasses"], says: "I wasn't lost. I was reading." }, #{ who: "Biscuit", color: "#ffb347", wears: ["beanie"], says: "Is it lunch yet? Down here it's always night." }, #{ who: "Plum", color: "#a06ae8", wears: ["headphones"], says: "Shh, listen! The whole sea is singing." }, #{ who: "Dot", color: "#ff6a5a", wears: ["party_hat"], says: "Surprise! Oh. I thought you were the others." }] }
fn look_of(i) { looks()[(i + this.trek.level) % 5] }
// With every friend found, it says what's still down there before anybody goes home without it
fn hidden() {
    let left = this.dive.pearls.len() - this.pearls.len();
    let all = if left == 0 { "" } else if left == 1 { "a pearl" } else { counted(left, "pearl") };
    if this.treasure { all } else if all == "" { "a chest" } else { all + " and a chest" }
}
fn told_left() { this.chain.len() + this.saved == this.friends.len() && this.hidden() != "" }
fn finds() {
    for i in 0..this.friends.len() { let f = this.friends[i];
        if f.at == "lost" && (f.wait ?? 0.0) < this.time && distance(f.x, f.y, this.x, this.y) < 1.9 { this.friends[i].at = "tow"; this.chain.push(i); this.tells(if this.told_left() { "All here! Still hidden: " + this.hidden() } else { this.look_of(i).who + ": " + this.look_of(i).says }); sound("friend"); let s = this.on_view(f.x, f.y); burst(s[0], s[1], this.look_of(i).color, 16); }
    }
    for i in 0..this.dive.pearls.len() { let p = this.dive.pearls[i]; if !this.pearls.contains(i) && distance(p[0], p[1], this.x, this.y) < 1.6 { this.pearls.push(i); sound("pearl"); let s = this.on_view(p[0], p[1]); burst(s[0], s[1], "light", 12); rise(if this.pearls.len() == this.dive.pearls.len() { "All the pearls!" } else { this.pearls.len() + " of " + this.dive.pearls.len() }, s[0], s[1] - 0.05, 0.05, "light"); } }
    if !this.treasure { let t = this.dive.treasure; if distance(t[0], t[1], this.x, this.y) < 1.8 { this.treasure = true; sound("treasure"); let s = this.on_view(t[0], t[1]); burst(s[0], s[1], "gold", 24); this.tells((if demo() { "Found " } else { "You found " }) + this.dive.what + "!"); } }
    if this.chain.len() > 0 && distance(this.x, this.y, home()[0], home()[1]) < 3.6 {
        for i in this.chain { this.friends[i].at = "home"; } this.saved += this.chain.len(); this.chain = []; sound("home"); let s = this.on_view(home()[0], home()[1]); burst(s[0], s[1], "gold", 20);
        if this.saved == this.friends.len() {
            this.won = 1 + (if this.treasure { 1 } else { 0 }) + if this.pearls.len() == this.dive.pearls.len() { 1 } else { 0 };
            this.trek_won(this.won); this.wait = 1.5; this.stick_up(); sound("win"); fireworks(["gold", "hero", "coral", "good"], 0.4);
        } else { this.tells("Home! " + (this.friends.len() - this.saved) + " more to find"); }
    }
}

/* ---- A demo ---- */

// Swims to whatever is nearest and not found yet, then home, around the jellies, with a ping now and then and for doors
fn demo_swim(seconds) {
    if this.won > 0 { this.auto.pull = [0.0, 0.0]; return; }
    if this.auto.dive != this.trek.level {
        // Where there's room for the submarine: in a corner where no rock is in any of the four squares
        let rows = this.rows; let deep = rows.len(); let shut = [];
        for r in 0..deep { let row = []; let up = rows[max(r - 1, 0)]; let low = rows[r]; for c in 0..cols() { let b = max(c - 1, 0); row.push(r < 2 || up[b] == 1 || up[c] == 1 || low[b] == 1 || low[c] == 1); } shut.push(row); }
        this.auto.dive = this.trek.level; this.auto.shut = shut; this.auto.to = (); this.auto.rest = 0.0; this.auto.last = 0.0; this.auto.long = 0.0; this.auto.way = [];
    }
    this.auto.rest -= seconds; this.auto.last += seconds; this.auto.long += seconds;
    if this.auto.rest > 0.0 { return; }
    this.auto.rest = 0.12;
    let left = []; for i in 0..this.dive.pearls.len() { if !this.pearls.contains(i) { left.push(this.dive.pearls[i]); } }
    if !this.treasure { left.push(this.dive.treasure); }
    for f in this.friends { if f.at == "lost" { left.push([f.x, f.y]); } }
    let goal = this.auto.to;
    if goal == () || (if goal == home() { left.len() > 0 } else { !left.contains(goal) }) || this.auto.long > 25.0 {
        let near = 999; goal = home(); this.auto.way = []; this.auto.long = 0.0;
        for t in left { let way = this.demo_route(t[0], t[1]); if way.len() > 0 && way.len() < near { near = way.len(); goal = t; this.auto.way = way; } }
        this.auto.to = goal;
        if this.auto.way.len() == 0 { this.auto.way = this.demo_route(goal[0], goal[1]); }
    }
    // As far along the way as it can see
    let way = this.auto.way; let at = 0; let near = 99.0;
    for i in 0..way.len() { let d = distance(way[i][1], way[i][0], this.x, this.y); if d < near { near = d; at = i; } }
    if near > 4.0 { this.auto.to = (); return; }
    let end = way.len() - 1;
    for i in at + 1..min(at + 14, end) { let x = way[i][1] * 1.0; let y = way[i][0] * 1.0; if i > at + 1 && !this.demo_open(x, y) { break; } goal = [x, y]; }
    let d = max(distance(this.x, this.y, goal[0], goal[1]), 0.1); let x = (goal[0] - this.x) / d; let y = (goal[1] - this.y) / d;
    // Away from whoever stings, or a dash past when it has waited long enough
    let fear = if this.safe > 0.3 { 0.0 } else if this.auto.long % 10.0 < 6.0 { 3.8 } else { 2.3 }; let foes = [];
    for j in this.dive.jellies { foes.push(jelly_at(j, this.time + 0.35)); }
    for e in this.eels { foes.push([e.x, e.y]); }
    for f in foes { let far = distance(this.x, this.y, f[0], f[1]); if far < fear { let push = (fear - far) * 0.9 / max(far, 0.1); x += (this.x - f[0]) * push; y += (this.y - f[1]) * push; } }
    let door = false; for i in 0..this.dive.doors.len() { let c = this.dive.doors[i]; if this.open[i] < 2.5 && distance(this.x, this.y, c[0] + c[2] / 2.0, c[1] + c[3] / 2.0) < 6.0 { door = true; } }
    // (A ping calls the eels, so there's none for show with one about)
    if (door || this.auto.last > 5.0 && !this.demo_eel()) && this.ping_now() { this.auto.last = 0.0; }
    this.auto.pull = [x, y];
}
fn demo_eel() { for e in this.eels { if distance(e.x, e.y, this.x, this.y) < 13.0 { return true; } } false }
fn demo_route(x, y) {
    let from = this.demo_near(this.x, this.y); let to = this.demo_near(x * 1.0, y * 1.0);
    if from == () || to == () { [] } else { route(this.auto.shut, from, to) }
}
// The corner with room that's nearest to a place
fn demo_near(x, y) {
    let best = (); let near = 9.0; let shut = this.auto.shut; let c = x.floor().to_int(); let r = y.floor().to_int();
    for a in max(r - 3, 0)..min(r + 4, shut.len()) { for b in max(c - 3, 0)..min(c + 4, cols()) { if !shut[a][b] { let d = distance(b, a, x, y); if d < near { near = d; best = [a, b]; } } } }
    best
}
fn demo_open(x, y) {
    let n = (distance(this.x, this.y, x, y) / 0.4).ceiling().to_int(); let shut = this.auto.shut;
    for i in 1..n { let k = i * 1.0 / n; if shut[(this.y + (y - this.y) * k).round().to_int()][(this.x + (x - this.x) * k).round().to_int()] { return false; } }
    true
}

/* ---- Made dives ---- */

fn make(plan) {
    let n = plan.rooms.round().to_int(); let deep = 34 + n * 5;
    let rooms = [[22, 17, 3.6]]; let ways = [[22, 7, 22, 17, 4.2]]; let ends = [];
    for i in 1..n {
        let placed = false;
        for t in 0..14 {
            let from = random(rooms.len()); let a = rooms[from]; let turn = random() * 3.4 - 0.13; let far = 8.0 + random() * 5.0; let r = 2.8 + random() * 1.6;
            let x = (a[0] + cos(turn) * far).round().to_int(); let y = (a[1] + sin(turn) * far).round().to_int();
            if x < 6 || x > 37 || y < 15 || y > deep - 6 { continue; }
            let ok = true; for b in rooms { if distance(b[0], b[1], x, y) < b[2] + r + 2.6 { ok = false; } } if !ok { continue; }
            rooms.push([x, y, r]); ways.push([a[0], a[1], x, y, 3.5 + random() * 0.9]); ends.push([x, y, from]); placed = true; break;
        }
        if !placed { return; }
    }
    let last = rooms.len() - 1; let friends = []; let pearls = []; let corals = []; let jellies = []; let eels = []; let doors = []; let currents = [];
    let order = []; for i in 1..=last { order.push(i); } order = shuffled(order);
    for k in 0..order.len() { let r = rooms[order[k]]; if k < plan.friends.round().to_int() { friends.push([r[0], r[1]]); } else { pearls.push([r[0], r[1]]); } if k % 2 == 0 { corals.push([r[0] - r[2] + 0.7, r[1] + 0.5]); } }
    while pearls.len() > 5 { pearls.pop(); }
    if friends.len() < 2 || pearls.len() < 2 { return; }
    let t = pearls.pop();
    for i in 1..ways.len() {
        let w = ways[i]; let mx = (w[0] + w[2]) / 2.0; let my = (w[1] + w[3]) / 2.0;
        if random() < plan.hard * 0.3 { doors.push([mx.to_int() - 2, my.to_int() - 2, 4, 4]); }
    }
    for i in 1..rooms.len() { let r = rooms[i]; if random() < 0.15 + plan.hard * 0.4 { jellies.push([r[0] - r[2] + 1.0, r[1] - r[2] * 0.5, r[2] * 2.0 - 2.0, 0.0, 5 + random(3)]); } else if random() < plan.hard * 0.4 { eels.push([r[0] + r[2] - 1.0, r[1] + 0.5]); } }
    #{ name: "", deep: deep, rooms: rooms, ways: ways, friends: friends, pearls: pearls, treasure: t, what: content("odd")[random(content("odd").len())], corals: corals, jellies: jellies, eels: eels, doors: doors, currents: currents }
}

/* ---- Touch and keys ---- */

fn on_press(x, y) { if this.trek.screen != "play" || this.talking() || this.won > 0 { return false; } this.stick_down(x, y); "keep" }
fn on_move(x, y) { if this.stick == () { return false; } this.stick_move(x, y); "keep" }
fn on_release(x, y) { if this.stick == () { return false; } this.stick_up(); "keep" }
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.trek.screen != "play" { return false; }
    if is_steering(key) { return true; }
    if key == " " || key == "Enter" { this.ping_now(); return true; }
    if this.won > 0 { return false; }
    if key == "m" { this.stick_up(); this.open_trek(); return true; }
    false
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    if this.won > 0 { return []; }
    [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.1, label: "Open the map" }, #{ id: "ping", x: 0.72, y: 1.31, w: 0.25, h: 0.25, label: "Send out a sonar ring", hold: true }]
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.trek.screen == "play" { if id == "ping" { return if this.ping_now() { "keep" } else { false }; } if id == "map" { sound("tap"); this.stick_up(); this.open_trek(); return "keep"; } }
    this.trek_spot(id)
}
fn status() { "" }
fn finished() { false }
fn share() { if this.trek.screen != "end" { return ""; } let line = ""; for i in 0..3 { line += if i < this.won { "⭐" } else { "▫️" }; } "Goo Submarine, " + this.trek_name() + "\n" + line + (if this.treasure { " and I found " + this.dive.what } else { "" }) }

/* ---- Drawing ---- */

fn high() { view_height() / sq() }
fn eye() {
    // It looks a little ahead, and never past the sides
    let w = 1.0 / sq(); let h = high();
    [limit(glide("eye x", this.x + this.vx * 0.35) - w / 2.0, 0.0, cols() - w), limit(glide("eye y", this.y + this.vy * 0.3) - h * 0.47, -4.5, max(this.rows.len() - h, 0.0))]
}
fn on_view(x, y) { let e = this.eye(); [(x - e[0]) * sq(), (y - e[1]) * sq()] }
fn is_seen(p) { p[0] > -0.2 && p[0] < 1.2 && p[1] > -0.2 && p[1] < 1.8 }
// How well a thing is seen now: by the lamp, by a lit coral, near home, or for a moment after the ring has met it
fn shown(x, y) {
    let d = distance(x, y, this.x, this.y); let best = limit(1.0 - (d - 3.8) / 1.6, 0.0, 1.0);
    if y < seabed() { return 1.0; }
    for i in this.lit { let c = this.dive.corals[i]; best = max(best, limit(1.0 - (distance(x, y, c[0], c[1]) - 4.0) / 1.5, 0.0, 1.0)); }
    max(best, this.echo(x, y))
}
fn echo(x, y) { if this.ping == () { return 0.0; } let d = distance(x, y, this.ping.x, this.ping.y); if d > reach() { return 0.0; } let t = this.ping.t - d / wave_pace(); if t < 0.0 { 0.0 } else { limit((3.6 - t) / 1.2, 0.0, 1.0) } }

fn draw_sea(e) {
    let tops = ["#4cc4ec", "#2f7fc0", "#234f96"]; let page = if this.trek.level > trek_last() || this.trek.level == 0 { 1 } else { trek_page(this.trek.level) };
    let y = -e[1] * sq();
    if y > -0.3 {
        plain_rect(-1.6, -0.6, 4.2, y + 0.62, ["#ffe0b0", "#ffc0b8", "#c8c4f0"][page]); plain_oval(0.68, y - 0.2, 0.13, 0.13, "#fff6d8");
        for i in 0..3 { let x = ((i * 0.43 + this.time * 0.008) % 1.6) - 0.3; plain_oval(x, y - 0.21 + i * 0.03, 0.26, 0.05, "#ffffff90"); plain_oval(x + 0.06, y - 0.235 + i * 0.03, 0.13, 0.06, "#ffffff90"); }
    }
    for i in 0..32 { let t = y + i * 0.45 * sq(); if t < 1.7 && t > -0.7 { plain_rect(-1.6, t, 4.2, 0.47 * sq() + if i == 31 { 2.6 } else { 0.0 }, mix(tops[page], "#060c22", min(i / 26.0, 1.0))); } }
    if y + 31 * 0.45 * sq() < -0.7 { plain_rect(-1.6, -0.6, 4.2, 2.8, "#060c22"); }
    if y > -0.5 {
        for i in 0..5 { let x = 0.1 + i * 0.22 + wave(0.5, i) * 0.03; triangle_ray(x, y, 0.5); }
        for i in -17..27 { plain_oval(i * 0.1 + wave(1.2, i) * 0.012 - 0.03, y - 0.022, 0.14, 0.04, "#ffffff66"); }
    }
}
fn triangle_ray(x, y, h) { line(x, y, x - 0.12, y + h, 0.05, "#ffffff12"); line(x + 0.04, y, x - 0.04, y + h * 0.8, 0.03, "#ffffff14"); }
fn draw_ground(e) {
    let page = if this.trek.level > trek_last() || this.trek.level == 0 { (max(this.trek.level, 0)) % 3 } else { trek_page(this.trek.level) };
    let look = [#{ soil: "#8a5a48", top: "#e8b870", wall: "#2f5a78", light: "#fff0c0" }, #{ soil: "#4c4488", top: "#48b8a0", wall: "#243f74", light: "#d8f4ff" }, #{ soil: "#2f3a60", top: "#8a5cc8", wall: "#222a56", light: "#ffe0b0" }][page];
    let lamps = [[(this.x - e[0]) * sq(), (this.y - e[1]) * sq(), 6.4 * sq()]];
    let h = this.on_view(home()[0], 8.0); lamps.push([h[0], h[1], 0.75]); lamps.push([h[0] - 0.8, h[1], 0.6]); lamps.push([h[0] + 0.8, h[1], 0.6]);
    for i in this.lit { let c = this.on_view(this.dive.corals[i][0], this.dive.corals[i][1]); if c[0] > -0.4 && c[0] < 1.4 && c[1] > -0.4 && c[1] < 2.0 && lamps.len() < 8 { lamps.push([c[0], c[1], 5.6 * sq()]); } }
    // A ping lights the rock a little as it goes by
    if this.ping != () && lamps.len() < 8 { let p = this.on_view(this.ping.x, this.ping.y); let t = this.ping.t; if t < 1.0 { lamps.push([p[0], p[1], min(t * wave_pace(), reach()) * sq() * (1.0 - t * 0.6)]); } }
    this.rows.earth(#{ x: -e[0] * sq(), y: -e[1] * sq(), size: sq(), soil: look.soil, top: look.top, stone: "#d890b8", wall: look.wall, grows: "moss", dark: 1.42, light: look.light, lamps: lamps });
}
fn draw_ping(e) {
    if this.ping == () { return; }
    let p = this.ping; let r = p.t * wave_pace(); let at = this.on_view(p.x, p.y);
    if r < reach() { let k = 1.0 - r / reach(); for i in 0..3 { let q = (r - i * 0.8) * sq(); if q > 0.02 { ring(at[0] - q, at[1] - q, q * 2.0, q * 2.0, 0.012 - i * 0.003, fade("echo", (0.25 + k * 0.65) / (i + 1))); } } }
    // The rock it met stays drawn for a moment
    let n = p.hits.len();
    for i in 0..n {
        let d = p.hits[i]; if d < 0.0 { continue; }
        let t = p.t - d / wave_pace(); if t < 0.0 || t > 3.6 { continue; }
        let f = limit((3.6 - t) / 2.6, 0.0, 1.0); let a = i * 0.10472; let x = at[0] + cos(a) * d * sq(); let y = at[1] + sin(a) * d * sq();
        let j = (i + 1) % n; let d2 = p.hits[j];
        if d2 >= 0.0 && abs(d2 - d) < 2.6 { let b = j * 0.10472; line(x, y, at[0] + cos(b) * d2 * sq(), at[1] + sin(b) * d2 * sq(), 0.008, fade("echo", f * 0.85)); }
        plain_oval(x - 0.007, y - 0.007, 0.014, 0.014, fade("light", f * 0.8));
    }
    // A hum from far off, on the side it comes from: a note for a friend, and a star for home
    if p.far != () && p.t > 0.35 && p.t < 3.4 {
        let f = limit((3.4 - p.t) / 0.8, 0.0, 1.0); let me = this.on_view(this.x, this.y); let far = 0.2 + wave(5.0, 0) * 0.008;
        for i in 0..3 { let q = far + i * 0.045; let s = 0.05 - i * 0.008; sign("arrow", me[0] + p.far[0] * q - s / 2.0, me[1] + p.far[1] * q - s / 2.0, s, s, fade(if p.far[2] == 1 { "gold" } else { "hum" }, f), 90.0 - atan(p.far[0], p.far[1]) * 57.3); }
        // (With a heart or a house of its own at the end, so nobody needs to see the color)
        let q = far + 0.15; let x = me[0] + p.far[0] * q; let y = me[1] + p.far[1] * q; let c = fade(if p.far[2] == 1 { "gold" } else { "hum" }, f);
        if p.far[2] == 1 { triangle(x - 0.035, y - 0.034, 0.07, 0.036, c); rect(x - 0.022, y, 0.044, 0.03, 0.004, c); } else { sign("heart", x - 0.028, y - 0.028, 0.056, 0.056, c); }
    }
}
fn draw_things() {
    let d = this.dive;
    for i in 0..d.corals.len() {
        let c = d.corals[i]; let p = this.on_view(c[0], c[1]); if !is_seen(p) { continue; }
        let on = this.lit.contains(i); let k = if on { 1.0 } else { this.shown(c[0], c[1]) * 0.75 }; if k < 0.05 { continue; }
        if on { glow(p[0] - 0.16, p[1] - 0.16, 0.32, 0.32, 0.16, fade("coral", 0.32 + wave(1.5, i) * 0.06)); }
        let color = if on { "coral" } else { mix("coral", "#4a5a80", 0.6) };
        for b in [[-0.045, -0.04], [0.0, -0.075], [0.045, -0.045]] { line(p[0], p[1] + 0.03, p[0] + b[0], p[1] + b[1] + 0.01, 0.022, fade(color, k)); oval(p[0] + b[0] - 0.021, p[1] + b[1] - 0.018, 0.042, 0.042, fade(if on { "#ffe6f2" } else { color }, k)); }
    }
    for c in d.currents { let n = 9; for i in 0..n { let t = (this.time * 0.6 + luck(i * 3 + 1)) % 1.0; let along = abs(c[4]) > abs(c[5]); let x = if along { c[0] + c[2] * if c[4] > 0 { t } else { 1.0 - t } } else { c[0] + c[2] * luck(i * 7 + 2) }; let y = if along { c[1] + c[3] * luck(i * 7 + 2) } else { c[1] + c[3] * if c[5] > 0 { t } else { 1.0 - t } }; if solid(this.rows, x, y) { continue; } let k = this.shown(x, y); if k < 0.1 { continue; } let p = this.on_view(x, y); let far = distance(0, 0, c[4], c[5]); line(p[0], p[1], p[0] + c[4] / far * 0.07, p[1] + c[5] / far * 0.07, 0.007, fade("light", 0.5 * k)); } }
    for i in 0..d.doors.len() {
        let r = d.doors[i]; let mx = r[0] + r[2] / 2.0; let my = r[1] + r[3] / 2.0; let k = this.shown(mx, my); let p = this.on_view(mx, my); if k < 0.05 || !is_seen(p) { continue; }
        let on = this.open[i] > 0.0;
        if !on { let s = r[2] * sq() * 1.35; oval(p[0] - s / 2.0, p[1] - s / 2.0, s, s, fade("#e08ab8", k)); for q in -2..3 { line(p[0], p[1] + s * 0.36, p[0] + q * s * 0.16, p[1] - s * 0.36, 0.008, fade("#ffd8ea", k * 0.8)); } goo(#{ name: "door" + i, x: p[0] - 0.05, y: p[1] - 0.05, size: 0.1, color: "#e08ab8", mood: "asleep", body: false, loose: 0 }); }
        else if this.open[i] < 2.5 { ring(p[0] - 0.05, p[1] - 0.05, 0.1, 0.1, 0.01, fade("#ffd8ea", 0.5 + wave(8.0, 0) * 0.4)); }
    }
    for i in 0..d.pearls.len() { if this.pearls.contains(i) { continue; } let q = d.pearls[i]; let p = this.on_view(q[0], q[1]); let k = this.shown(q[0], q[1]); if k < 0.05 || !is_seen(p) { continue; } let s = 0.06 + wave(2.0, i) * 0.003; glow(p[0] - 0.07, p[1] - 0.07, 0.14, 0.14, 0.07, fade("light", 0.25 * k)); triangle(p[0] - 0.05, p[1] + 0.005, 0.1, 0.05, fade("#c890d8", k)); oval(p[0] - s / 2.0, p[1] - s / 2.0, s, s, fade("#fff4fa", k)); }
    if !this.treasure { let q = d.treasure; let p = this.on_view(q[0], q[1]); let k = this.shown(q[0], q[1]); if k > 0.05 && is_seen(p) { glow(p[0] - 0.1, p[1] - 0.1, 0.2, 0.2, 0.1, fade("gold", 0.3 * k)); rect(p[0] - 0.06, p[1] - 0.01, 0.12, 0.065, 0.012, fade("#b0584a", k)); rect(p[0] - 0.064, p[1] - 0.05, 0.128, 0.05, 0.024, fade("#d0705a", k)); rect(p[0] - 0.013, p[1] - 0.055, 0.026, 0.11, 0.006, fade("gold", k)); oval(p[0] - 0.017, p[1] - 0.018, 0.034, 0.034, fade("#fff0b0", k)); } }
    for i in 0..this.friends.len() {
        let f = this.friends[i]; let look = this.look_of(i);
        if f.at == "lost" {
            let k = this.shown(f.x, f.y); let y = f.y + wave(1.3, i) * 0.15; let p = this.on_view(f.x, y); if !is_seen(p) || k < 0.05 { continue; }
            if k > 0.5 { goo_wearing(#{ name: "friend" + i, x: p[0] - 0.05, y: p[1] - 0.045, size: 0.1, color: look.color, mood: if this.echo(f.x, f.y) > 0.5 { "surprised" } else { "worried" } }, look.wears); }
            oval(p[0] - 0.082, p[1] - 0.082, 0.164, 0.164, fade("#bfeaff", 0.32 * k)); ring(p[0] - 0.082, p[1] - 0.082, 0.164, 0.164, 0.006, fade("light", 0.8 * k));
            if k <= 0.5 { sign("heart", p[0] - 0.03, p[1] - 0.03, 0.06, 0.06, fade("hum", k * 1.6)); }
        }
    }
    for k in 0..this.chain.len() { let i = this.chain[this.chain.len() - 1 - k]; let n = this.chain.len() - 1 - k; let a = this.behind(n); let p = this.on_view(a[0], a[1]); let to = if n == 0 { [this.x, this.y] } else { this.behind(n - 1) }; let q = this.on_view(to[0], to[1]); line(p[0], p[1], q[0], q[1], 0.007, "#ffffff90"); let look = this.look_of(i); goo_wearing(#{ name: "friend" + i, x: p[0] - 0.045, y: p[1] - 0.045, size: 0.09, color: look.color, mood: if this.dizzy > 0.0 { "dizzy" } else { "joy" } }, look.wears); ring(p[0] - 0.066, p[1] - 0.066, 0.132, 0.132, 0.005, "#ffffffa0"); }
}
fn draw_foes() {
    for i in 0..this.dive.jellies.len() {
        let at = jelly_at(this.dive.jellies[i], this.time); let k = this.shown(at[0], at[1]); let p = this.on_view(at[0], at[1]); if k < 0.05 || !is_seen(p) { continue; }
        glow(p[0] - 0.12, p[1] - 0.12, 0.24, 0.24, 0.12, fade("jelly", 0.28 * k));
        for t in 0..4 { let x = p[0] - 0.042 + t * 0.028; tube([[x, p[1] + 0.02], [x + wave(2.2, t) * 0.012, p[1] + 0.065], [x - wave(2.2, t) * 0.014, p[1] + 0.105]], 0.011, fade("jelly", 0.8 * k)); }
        if k > 0.4 { goo(#{ name: "jelly" + i, x: p[0] - 0.065, y: p[1] - 0.075, w: 0.13, h: 0.11, color: "jelly", eyes: "one", mood: "happy", clear: 0.9 }); } else { oval(p[0] - 0.06, p[1] - 0.07, 0.12, 0.1, fade("jelly", k)); }
        sign("bolt", p[0] - 0.02, p[1] - 0.128, 0.04, 0.04, fade("gold", k));
    }
    for i in 0..this.eels.len() {
        let e = this.eels[i]; let k = this.shown(e.x, e.y); let p = this.on_view(e.x, e.y); if k < 0.05 || !is_seen(p) { continue; }
        let h = this.dive.eels[i]; let side = if e.after > 0.0 { if e.tx > e.x { 1.0 } else { -1.0 } } else { if this.x > e.x { 1.0 } else { -1.0 } };
        let pts = []; for t in 0..6 { pts.push([p[0] - side * t * 0.036, p[1] + 0.012 * t * (0.3 + 0.2 * t) * wave(3.0, t * 0.7) * 0.4]); }
        tube(pts, 0.062, fade("eel", k), fade("#1f7a6a", k));
        if k > 0.4 { goo(#{ name: "eel" + i, x: p[0] - 0.05, y: p[1] - 0.052, size: 0.104, color: "eel", eyes: "slits", mood: if e.after > 0.0 { "joy" } else { "asleep" } }); }
        if e.after > 0.0 { sign("heart", p[0] - 0.02, p[1] - 0.11, 0.04, 0.04, fade("hum", k)); }
    }
}
fn draw_home() {
    let h = home(); let p = this.on_view(h[0], 2.0 - 2.0); if p[1] < -0.6 { return; }
    let y = p[1] + wave(1.0, 0) * 0.006; let x = p[0];
    // A small round harbor boat with its bell, and who has come home
    line(x, y + 0.03, x, y + 0.21, 0.006, "#ffffff80"); ring(x - 0.2, y + 0.03, 0.4, 0.4, 0.006, "#ffffff40");
    rect(x - 0.17, y - 0.035, 0.34, 0.085, 0.04, "#e8484f"); rect(x - 0.17, y - 0.035, 0.34, 0.026, 0.012, "light"); line(x + 0.11, y - 0.03, x + 0.11, y - 0.19, 0.012, "light"); triangle(x + 0.075, y - 0.2, 0.07, 0.06, "gold"); oval(x + 0.098, y - 0.15, 0.024, 0.024, "gold");
    let k = 0; for i in 0..this.friends.len() { if this.friends[i].at == "home" { goo_wearing(#{ name: "friend" + i, x: x - 0.165 + k * 0.075, y: y - 0.11, size: 0.085, color: this.look_of(i).color, mood: "joy" }, this.look_of(i).wears); k += 1; } }
}
fn draw_sub() {
    let p = this.on_view(this.x, this.y); let x = p[0]; let y = p[1] + wave(1.6, 0) * 0.003; let f = this.face; let tilt = limit(this.vy * 2.2, -16.0, 16.0) * f + if this.dizzy > 0.0 { wave(9.0, 0) * 12.0 } else { 0.0 };
    // Its lamp shines ahead
    for i in 0..4 { let q = 0.1 + i * 0.055; glow(x + f * q - 0.04 - i * 0.022, y - 0.035 - i * 0.02, 0.08 + i * 0.044, 0.08 + i * 0.044, 0.04, fade("#fff2b0", 0.2 - i * 0.035)); }
    let t = this.time * (6.0 + distance(0, 0, this.vx, this.vy) * 4.0); let s = 0.012 + abs(sin(t)) * 0.036;
    oval(x - f * 0.087 - 0.008, y - s, 0.016, s * 2.0, "#c9d3ea"); rect(x - f * 0.074 - 0.012, y - 0.012, 0.024, 0.024, 0.008, "#8a94b0");
    rect(x - 0.016 - f * 0.012, y - 0.085, 0.032, 0.05, 0.012, "#ff9f2e", tilt); rect(x - 0.012 - f * 0.012 + f * 0.012, y - 0.096, 0.036, 0.018, 0.008, "#ff9f2e", tilt);
    rect(x - 0.078, y - 0.052, 0.156, 0.104, 0.05, "sub", tilt); rect(x - 0.06, y + 0.022, 0.12, 0.02, 0.01, "#ff9f2e", tilt);
    oval(x + f * 0.012 - 0.043, y - 0.045, 0.086, 0.086, "#fffbe8"); oval(x + f * 0.012 - 0.036, y - 0.038, 0.072, 0.072, "#1d3a6a");
    goo(#{ name: "pilot", x: x + f * 0.012 - 0.03, y: y - 0.031, size: 0.06, color: "hero", mood: if this.dizzy > 0.0 { "dizzy" } else if this.won > 0 || this.chain.len() > 0 { "joy" } else { "happy" }, look_x: f });
    oval(x + f * 0.012 - 0.026, y - 0.032, 0.022, 0.014, "#ffffff70"); oval(x + f * 0.07 - 0.012, y - 0.004, 0.024, 0.024, "#fff2b0");
    for i in 0..4 { let b = (this.time * 0.7 + i * 0.25) % 1.0; plain_oval(x - f * (0.1 + b * 0.06) - 0.005, y - b * 0.12, 0.006 + b * 0.008, 0.006 + b * 0.008, fade("light", 0.5 * (1.0 - b))); }
}
fn draw_top() {
    rect(0.03, 0.03, 0.12, 0.1, 0.035, paint("shade")); for i in 0..3 { rect(0.06, 0.056 + i * 0.019, 0.06, 0.01, 0.005, "light"); }
    badge(this.trek_name(), 0.17, 0.037, 0.25);
    // Friends still to find, the treasure, and the pearls
    let n = this.friends.len(); let all = this.dive.pearls.len();
    rect(0.44, 0.037, 0.53, 0.085, 0.042, paint("shade"));
    for i in 0..n { let at = this.friends[i].at; if at == "lost" { ring(0.46 + i * 0.055, 0.056, 0.047, 0.047, 0.006, "#ffffff70"); } else { goo(#{ name: "top" + i, x: 0.457 + i * 0.055, y: 0.051, size: 0.053, color: this.look_of(i).color, mood: "joy" }); if at == "home" { sign("check", 0.485 + i * 0.055, 0.084, 0.026, 0.026, "good"); } } }
    sign("star", 0.735, 0.053, 0.053, 0.053, if this.treasure { "gold" } else { "#ffffff40" });
    oval(0.805, 0.06, 0.04, 0.04, "#fff4fa"); text(this.pearls.len() + "/" + all, 0.902, 0.081, 0.044, "light");
    // The ping, which fills up again
    let ready = 1.0 - limit(this.wait / 1.1, 0.0, 1.0); let on = ready >= 1.0;
    oval(0.72, 1.31, 0.25, 0.25, if on { "button" } else { mix("button", "ink", 0.45) }); for i in 0..3 { let r = 0.03 + i * 0.032 + if on { wave(2.0, i * -0.7) * 0.004 } else { 0.0 }; ring(0.845 - r, 1.435 - r, r * 2.0, r * 2.0, 0.009, fade("light", (1.0 - i * 0.25) * (0.35 + ready * 0.65))); } plain_oval(0.835, 1.425, 0.02, 0.02, "light");
    if this.line_left > 0.0 { lines_in_pill(this.line, 0.2); }
    else if this.trek.level == 1 && this.pinged == 0 && this.moved { hint("Tap the rings to send out a ping", 1.22); }
    else if this.chain.len() + this.saved == n && this.saved < n { hint("Everybody's here. Home is at the top!", 0.2); }
    if this.stick == () && !this.moved { draw_stick_hint(0.24, 1.4); hint("Slide anywhere to swim", 1.22); }
}
fn draw() {
    let e = this.eye();
    this.draw_sea(e); this.draw_ground(e);
    if this.on_map() { plain_rect(-1.6, -0.6, 4.2, 2.8, "#0c1c4a99"); if this.talking() { this.draw_talk(); return; } this.draw_trek(); return; }
    this.draw_home(); this.draw_things(); this.draw_foes(); this.draw_ping(e); this.draw_sub();
    if this.trek.screen == "end" { let n = this.dive.pearls.len(); this.draw_trek_end(#{ title: ["All Home!", "Well Explored!", "Every Last Pearl!"][this.won - 1], good: true, stars: this.won, goo: "hero", says: if this.treasure { "Found: " + this.dive.what } else if this.pearls.len() < n { counted((n - this.pearls.len()), "pearl") + " and a chest are still down there" } else { "There's still a chest down there" } }); this.draw_talk(); return; }
    if this.talking() { this.draw_talk(); return; }
    this.draw_top(); this.draw_stick();
}
