// Goo Grapple. A cave is a few stretches, one after the other, each a map of letters in `content.parts`, 12 high:
//   # rock     = a ledge that holds     t thorns, back to the last lantern     b a mushroom that springs
//   o a bud to swing from     c a crystal, which snaps when you hang on for long     * a note     and . is air
// Under everything lies the lake. Every stretch begins with the same ledge and its lantern, so any fits after any other.
// `more` has what moves:
//   fly x y right up every       a bud that a bat carries that way and back
//   ball x y long degrees every  a ball of thorns that swings on a chain from there
//   wind x y wide high right up  wind that pushes that way, from its middle
//
// X goes along the cave and Y up. One finger does it all: hold to grab the bud with the ring, and let go to fly.

fn theme() { #{ button: "button", good: "good", star: "star", path: "path", shade: "#141a38d0" } }
fn journey() {
    let pages = []; for z in content("zones") { pages.push(z.name); }
    #{ pages: pages, each: 5, names: "caves", called: "Cave", wild: "The Deep", more: "Into the Deep" }
}
fn goo_size() { 0.82 }
fn reach() { 6.6 }
fn swings() { 2.6 }   // How long a crystal holds

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0,
        time: 0.0, phase: "play", wait: 0.0, parts: [], first: 0, lamp: 0, ball: #{}, arm: (), aim: (), last: "", holding: false, tapped: (), keys: false,
        snapped: [], falls: 0, notes: 0, of: 0, won: 0, cam: [0.0, 0.0], version: 0, laid: 0, far: 0.0, best: 0, began: 0.0, grabs: 0, lost: 0.0
    };
    game.trek.screen = "map";
    game.set_cave(1, false);
    game.tell("start");
    game
}

/* ---- Caves ---- */

// A made cave: four stretches, harder ones as it goes deeper, and never the same one twice
fn make(plan) {
    let all = content("wild"); let had = [];
    let from = (plan.hard * (all.len() - 12)).to_int(); let to = min(from + 12, all.len());
    while had.len() < 4 { let name = all[from + random(to - from)]; if !had.contains(name) { had.push(name); } }
    #{ name: "", parts: had }
}
fn plan_of(n) { if n == 0 { make_level(26, today()) } else { make_level(n) } }

fn part_of(name, x) {
    let map = content("parts")[name];
    #{ name: name, x: x, w: map.rows[0].len(), got: false }
}
// Sets a cave up. `on` is true when it goes on from the one before, whose last ledge is the first one here
fn set_cave(n, on) {
    let x = 0.0; let parts = [];
    if on { let was = this.parts[this.parts.len() - 2]; was.got = true; parts.push(was); x = this.parts[this.parts.len() - 1].x; }
    let first = parts.len();
    for name in plan_of(n).parts { let p = part_of(name, x); parts.push(p); x += p.w; }
    parts.push(#{ name: "end", x: x, w: 16, got: true });
    this.parts = parts; this.first = first; this.lamp = first; this.of = parts.len() - 1 - first; this.version += 1;
    this.zone = if n == 0 { today() % 4 } else if n > trek_last() { (n / 2) % 4 } else { trek_page(n) };
    this.snapped = []; this.aim = (); this.lay_out();
    if on {
        // (What it holds on to has another number now, so it takes hold again where it is)
        let b = this.ball; if b.held != () { b.held = (); b.thing = -1; b.on = false; b.rest = false; b.vx = 0.0; b.vy = -2.0; } this.ball = b;
    } else {
        this.time = 0.0; this.far = 0.0; this.falls = 0; this.notes = 0; this.phase = "play"; this.wait = 0.0; this.grabs = 0; this.tapped = (); this.holding = false;
        this.put_back(); this.cam = this.cam_goal();
    }
}
fn begin(n) {
    this.set_cave(n, false);
    let page = trek_page(n);
    if n > 1 && n <= trek_last() && n == trek_first(page) { this.tell("zone" + page); }
}

// The solid things of the whole cave, for the physics, with the buds, notes, and winds
fn lay_out() {
    if this.laid == this.version && !new_course("cave", this.version) { return; }
    let solids = []; let winds = []; let buds = []; let notes = []; let balls = [];
    for i in 0..this.parts.len() {
        let p = this.parts[i];
        if p.name == "end" {
            solids.push(#{ x: p.x + 8.0, y: 2.0, z: 0.0, w: 16.0, h: 4.0, d: 2.0, kind: "hold" }); solids.push(#{ x: p.x + 14.0, y: 8.0, z: 0.0, w: 4.0, h: 12.0, d: 2.0, kind: "rock" }); solids.push(#{ x: p.x + 8.0, y: 12.5, z: 0.0, w: 16.0, h: 3.0, d: 2.0, kind: "rock" });
            notes.push(()); continue;
        }
        let map = content("parts")[p.name]; let rows = map.rows; let note = ();
        for letter in ["#", "=", "t", "b"] { for b in big_boxes(rows, letter) {
            solids.push(#{ x: p.x + b[0] + b[2] / 2.0, y: 12.0 - b[1] - b[3] / 2.0, z: 0.0, w: b[2] * 1.0, h: b[3] * 1.0, d: 2.0, kind: switch letter { "=" => "hold", "t" => "thorn", "b" => "spring", _ => "rock" } });
        } }
        solids.push(#{ x: p.x + p.w / 2.0, y: 13.0, z: 0.0, w: p.w * 1.0, h: 2.0, d: 2.0, kind: "rock" });
        for r in 0..12 { for c in 0..p.w {
            let l = rows[r][c];
            if l == "." || l == "#" { continue; }
            let x = p.x + c + 0.5; let y = 11.5 - r;
            if l == "*" { note = [x, y]; }
            if l == "o" || l == "c" { let up = 0; while r - up - 1 > 0 && rows[r - up - 1][c] != "#" { up += 1; } buds.push([if l == "o" { "bud" } else { "crystal" }, x, y, up + 0.5, 0.0, 0.0, 1.0]); }
        } }
        notes.push(note);
        for m in map.more { switch m[0] {
            "fly" => buds.push(["fly", p.x + m[1], m[2] * 1.0, 0.0, m[3] * 1.0, m[4] * 1.0, m[5] * 1.0]),
            "ball" => { balls.push([p.x + m[1], m[2] * 1.0, m[3] * 1.0, m[4] * 1.0, m[5] * 1.0]); solids.push(#{ form: "ball", x: p.x + m[1], y: m[2] - m[3], z: 0.0, w: 1.3, swing: m[4], hang: m[3], every: m[5], kind: "thorn" }); }
            "wind" => winds.push(#{ x: p.x + m[1], y: m[2] * 1.0, z: 0.0, w: m[3] * 1.0, h: m[4] * 1.0, d: 4.0, push: [m[5] * 1.0, m[6] * 1.0, 0.0] }),
            _ => {}
        } }
    }
    course("cave", this.version, #{ pull: 20, solids: solids, winds: winds, kinds: #{ hold: #{ sticky: true }, rock: #{ slow: 2.0, bounce: 0.35 }, thorn: #{ sticky: true }, spring: #{ slow: 0.0, bounce: 0.4, kick: 13.5 } } });
    this.buds = buds; this.song = notes; this.winds = winds; this.balls = balls; this.laid = this.version;
}

fn put_back() {
    let p = this.parts[this.lamp];
    this.ball = roll([#{ x: p.x + 2.2, y: 5.2, z: 0.0, vx: 0.0, vy: 0.0, vz: 0.0, size: goo_size(), on: false, rest: false, hit: 0.0, touch: "", thing: -1, held: (), nx: 0.0, ny: 1.0 }], "cave", this.time, 0.35)[0];
    this.arm = (); this.phase = "play"; this.last = ""; this.lost = 0.0; this.tapped = (); this.snapped = []; this.holding = false;
}

/* ---- Buds ---- */

// Where a bud is now: only the ones bats carry ever move
fn bud_at(i) { let b = this.buds[i]; if b[4] == 0.0 && b[5] == 0.0 { [b[1], b[2]] } else { let part = 0.5 - 0.5 * cos(this.time * 6.28318 / b[6]); [b[1] + b[4] * part, b[2] + b[5] * part] } }
fn is_there(i) { for s in this.snapped { if s[0] == i { return false; } } true }
fn letter_at(x, y) {
    for p in this.parts { if x >= p.x && x < p.x + p.w { if p.name == "end" || y < 0.0 || y >= 12.0 { return "#"; } return content("parts")[p.name].rows[11 - y.to_int()][(x - p.x).to_int()]; } }
    "#"
}
// The bud that a press grabs: one ahead and above, in reach, with nothing between
fn find_bud() {
    let b = this.ball; let best = (); let least = 99.0;
    for i in 0..this.buds.len() {
        if abs(this.buds[i][1] - b.x) > 13.0 || !this.is_there(i) { continue; }
        let at = this.bud_at(i); let dx = at[0] - b.x; let dy = at[1] - b.y; let far = distance(0, 0, dx, dy);
        if far > reach() + if b.held != () { 1.3 } else { 0.0 } || dy < 0.6 { continue; }
        // (From a ledge it only goes on, so it can always hop off when there's nothing ahead)
        if b.held != () && dx < -0.6 { continue; }
        // (The one it just let go of only comes back once it's falling, to be caught by)
        if this.last == "" + i && b.held == () && !b.on && b.vy > -2.5 && dx < 1.0 { continue; }
        let cost = abs(dx - 3.0) + abs(dy - 3.4) * 0.35 + if dx < -0.6 { 3.0 } else { 0.0 } + if this.last == "" + i { 4.0 } else { 0.0 };
        if cost >= least { continue; }
        let open = true; for k in 1..6 { let l = this.letter_at(b.x + dx * k / 6.5, b.y + dy * k / 6.5); if l == "#" || l == "t" || l == "=" { open = false; break; } }
        if open { best = i; least = cost; }
    }
    best
}
// One that was tapped, if it's in reach
fn bud_near(x, y) {
    this.set_camera();
    for i in 0..this.buds.len() {
        if abs(this.buds[i][1] - this.ball.x) > 12.0 || !this.is_there(i) { continue; }
        let at = this.bud_at(i); let seen = on_screen(at[0], at[1], 0.0);
        if seen != () && distance(seen.x, seen.y, x, y) < 0.085 && distance(at[0], at[1], this.ball.x, this.ball.y) < reach() + if this.ball.held != () { 1.3 } else { 0.0 } { return i; }
    }
    ()
}

/* ---- Swinging and flying ---- */

fn can_play() { this.trek.screen == "play" && !this.talking() && this.phase == "play" }
fn grab() {
    let i = this.tapped ?? this.find_bud(); this.tapped = ();
    let b = this.ball;
    if i == () {
        // Nothing to hold on to: from the ground it hops on, so it's never stuck
        if b.held != () || (b.on && abs(b.vy) < 1.0) { b.held = (); b.rest = false; b.on = false; b.y += 0.05; b.vx = 4.2; b.vy = 7.5; this.ball = b; sound("hop"); } else { sound("miss"); }
        return;
    }
    let at = this.bud_at(i); let far = distance(b.x, b.y, at[0], at[1]);
    if b.held != () { b.held = (); b.rest = false; b.on = false; b.x += b.nx * 0.03; b.y += b.ny * 0.03; b.vx = 3.2; b.vy = 2.0; this.ball = b; }
    this.arm = #{ bud: i, long: far, least: max(far * 0.74, 2.3), time: 0.0 }; this.grabs += 1;
    sound("grab"); this.pop_at(at[0], at[1], if this.buds[i][0] == "crystal" { "crystal" } else { "bud" }, 6);
}
fn let_go() {
    if this.arm == () { return; }
    let b = this.ball; b.vx *= 1.06; b.vy = b.vy * 1.06 + if b.vy > 0.0 { 1.0 } else { 0.0 };
    this.ball = b; this.last = "" + this.arm.bud; this.arm = (); sound("fly");
}

fn on_frame(seconds) {
    if demo() { if this.demo_trek(seconds, 7, this.trek.screen == "end") { this.time += seconds; return true; } if this.trek.screen == "play" { this.lay_out(); this.demo_swing(seconds); } }
    if this.trek.screen != "play" { this.time += seconds; return true; }
    this.lay_out();
    if this.talk_frame(seconds) { this.time += seconds; return true; }
    // (A key was let go of, or a game that was saved with a finger down opened without one)
    if this.holding && fingers().len() == 0 && !held(" ") && !held("Enter") && !held("ArrowUp") && !held("w") { this.holding = false; if this.keys { this.let_go(); } else { this.arm = (); } }
    let left = min(seconds, 0.05);
    while left > 0.0001 { let step = min(left, 0.0125); left -= step; this.moment(step); }
    let goal = this.cam_goal(); let cam = this.cam; let part = min(seconds * 4.5, 1.0);
    this.cam = [limit(cam[0] + (goal[0] - cam[0]) * part, goal[0] - 4.0, goal[0] + 4.0), cam[1] + (goal[1] - cam[1]) * part * 0.6];
    this.aim = if this.can_play() && this.arm == () { this.find_bud() } else { () };
    true
}
fn cam_goal() { [limit(this.ball.x + 2.3, 3.6, this.parts[this.parts.len() - 1].x + 7.0), 6.3 + (this.ball.y - 6.0) * 0.22] }

fn moment(step) {
    this.time += step;
    if this.phase == "back" { this.wait -= step; if this.wait <= 0.0 { this.put_back(); } return; }
    if this.snapped.len() > 0 { let still = []; for s in this.snapped { if this.time < s[1] { still.push(s); } } this.snapped = still; }
    let was = this.ball; let b = roll([was], "cave", this.time, step)[0];
    if this.arm != () && b.held != () && b.touch != "thorn" {
        // On its arm it brushes past a ledge, and doesn't stay on it
        let into = min(was.vx * b.nx + was.vy * b.ny, 0.0);
        b.held = (); b.rest = false; b.on = false; b.x += b.nx * 0.03; b.y += b.ny * 0.03; b.vx = was.vx - b.nx * into; b.vy = was.vy - b.ny * into;
    }
    if this.phase == "play" && b.touch == "thorn" { this.ball = b; this.oops(true); return; }
    if b.hit > 1.5 { if b.touch == "spring" { sound("boing"); b.vx = max(b.vx, 3.2); this.pop_at(b.x, b.y - 0.4, "spring", 9); } else if b.held != () { sound("land"); this.pop_at(b.x, b.y - 0.3, "hero", 6); } else { sound("bump"); } }
    if this.arm != () { b = this.pulled(b, step); }
    this.ball = b;
    if b.y < 0.55 { this.oops(false); return; }
    if this.phase == "done" { this.wait -= step; if this.wait <= 0.0 { this.ended(); } return; }
    this.take_notes(b);
    // A lantern lights as you pass it, on the ledge or over it
    let next = this.lamp + 1;
    if b.x > this.parts[next].x - 0.2 && b.y > 3.9 {
        this.lamp = next; sound("lamp"); this.pop_at(this.parts[next].x + 1.0, 5.6, "star", 14);
        if next == this.parts.len() - 1 { this.through(); }
    }
    // (Left lying where there's nothing in reach, a hint comes up)
    this.lost = if b.held != () || (b.on && abs(b.vx) < 0.5) { this.lost + step } else { 0.0 };
}
// What the arm does: it keeps the goo no further than it's long, gets shorter for a while, and swings a little higher each time
fn pulled(b, step) {
    let arm = this.arm; arm.time += step;
    let at = this.bud_at(arm.bud);
    if this.buds[arm.bud][0] == "crystal" && arm.time > swings() {
        this.snapped.push([arm.bud, this.time + 3.0]); this.arm = (); this.last = ""; sound("snap"); this.pop_at(at[0], at[1], "crystal", 16); return b;
    }
    arm.long = max(arm.long - 1.9 * step, arm.least); this.arm = arm;
    let dx = b.x - at[0]; let dy = b.y - at[1]; let far = max(distance(0, 0, dx, dy), 0.01); let nx = dx / far; let ny = dy / far;
    if far > arm.long {
        b.x = at[0] + nx * arm.long; b.y = at[1] + ny * arm.long;
        // (As seen from the bud, which may be on its way somewhere)
        let bud = this.buds[arm.bud]; let part = if bud[4] == 0.0 && bud[5] == 0.0 { 0.0 } else { sin(this.time * 6.28318 / bud[6]) * 3.14159 / bud[6] };
        b.vx -= bud[4] * part; b.vy -= bud[5] * part;
        let out = b.vx * nx + b.vy * ny; if out > 0.0 { b.vx -= nx * out; b.vy -= ny * out; }
        // The way along the swing, to the right at the bottom
        let along = b.vx * -ny + b.vy * nx; let high = along * along / 40.0 + arm.long * (1.0 + ny);
        let most = arm.long * 0.72;
        if high < most { let way = if along >= -0.2 { 1.0 } else { -1.0 }; b.vx += -ny * way * 5.2 * step; b.vy += nx * way * 5.2 * step; }
        else if high > arm.long * 1.05 { b.vx *= 1.0 - 0.8 * step; b.vy *= 1.0 - 0.8 * step; }
        b.vx += bud[4] * part; b.vy += bud[5] * part;
    }
    b
}
fn take_notes(b) {
    for i in this.first..this.parts.len() {
        let at = this.song[i]; if at == () || this.parts[i].got || abs(at[0] - b.x) > 1.2 { continue; }
        if distance(at[0], at[1], b.x, b.y) < 1.05 { this.parts[i].got = true; this.notes += 1; sound("note"); this.pop_at(at[0], at[1], "note", 14); this.say_at(["Hel...", "...lo...", "...lo!"][(this.notes - 1) % 3], at[0], at[1] + 0.6, "note"); }
    }
}
fn oops(thorns) {
    this.falls += 1; this.phase = "back"; this.wait = 0.7; this.arm = (); this.holding = false; this.aim = ();
    if thorns { sound("ouch"); shake(0.3); this.pop_at(this.ball.x, this.ball.y, "hero", 16); } else { sound("splash"); this.pop_at(this.ball.x, 0.8, content("zones")[this.zone].lake, 18); }
}
// How many falls still give a star
fn most_falls() { 1 }

fn through() {
    this.won = 1 + if this.notes == this.of { 1 } else { 0 } + if this.falls <= most_falls() { 1 } else { 0 };
    let n = this.trek.level; let on = this.holding; this.arm = ();
    this.trek_won(this.won);
    if n > trek_last() {
        // The deep goes on from here, with no end to look at
        this.far += this.parts[this.parts.len() - 1].x - this.parts[this.first].x; this.best = max(this.best, this.far.to_int());
        this.trek.level = n + 1; this.falls = 0; this.notes = 0;
        this.set_cave(n + 1, true);
        rise(counted(this.far.to_int(), "meter"), 0.5, 0.45, 0.09, "star"); fireworks(["star", "hero", "note"], 0.35);
        return;
    }
    this.phase = "done"; this.wait = 1.6; fireworks(["star", "hero", "note", "good"], 0.5);
}
fn ended() { sound("win"); this.trek.screen = "end"; if this.trek.level == trek_last() { this.tell("end"); } }
fn meters() { max((this.far + this.ball.x - this.parts[this.first].x).to_int(), 0) }

/* ---- A demo ---- */

// Takes hold of the bud with the ring, and lets go on the way up, unless a ball of thorns is in the way
fn demo_swing(seconds) {
    if this.phase != "play" { return; }
    if this.auto.rest == () { this.auto.rest = 0.0; this.auto.turn = 45.0; }
    let b = this.ball;
    if this.arm != () {
        let at = this.bud_at(this.arm.bud); let up = atan(b.x - at[0], at[1] - b.y) * 57.2958;
        this.auto.turn -= seconds * 2.5;
        if up > this.auto.turn && b.vx > 0.0 && b.vy > 0.0 && (this.arm.time > 5.0 || !this.demo_meets()) { this.let_go(); this.auto.rest = 0.12; }
        return;
    }
    // (Back to the one it came from only when it's going to miss the ledge)
    if this.aim == () && this.lost < 0.8 || this.last == "" + this.aim && this.demo_lands() { this.auto.rest = 0.12; return; }
    this.auto.rest -= seconds;
    if this.auto.rest <= 0.0 { this.grab(); this.auto.turn = 44.0; }
}
// Whether it comes down on a ledge, going on as it does
fn demo_lands() {
    let b = this.ball; let x = b.x; let y = b.y; let vy = b.vy;
    for i in 0..80 {
        x += b.vx * 0.03; y += vy * 0.03; vy -= 0.6;
        if y < 0.4 { return false; }
        if y > 12.0 { continue; }
        if x > this.parts[this.parts.len() - 1].x { return y > 4.0; }
        let l = this.letter_at(x, y - 0.4); if l == "=" || l == "b" { return true; } if l == "#" || l == "t" { return false; }
    }
    false
}
// Whether a ball of thorns would be in the way, going on as it does for a moment
fn demo_meets() {
    let b = this.ball;
    for w in this.balls { if abs(w[0] - b.x) > 14.0 { continue; } for n in 1..25 {
        let t = n * 0.03; let a = w[3] * 0.0174533 * sin((this.time + t) / w[4] * 6.28318);
        if distance(w[0] + sin(a) * w[2], w[1] - cos(a) * w[2], b.x + b.vx * t, b.y + b.vy * t - 10.0 * t * t) < 1.25 { return true; }
    } }
    false
}

/* ---- Touch and keys ---- */

fn press_down() { this.holding = true; this.grab(); }
fn on_press(x, y) { if !this.can_play() { return false; } this.keys = false; this.tapped = this.bud_near(x, y); this.press_down(); "keep" }
fn on_release(x, y) { if !this.holding { return false; } this.holding = false; this.let_go(); "keep" }
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.trek.screen != "play" { return this.trek_key(key); }
    switch key {
        " " | "Enter" | "ArrowUp" | "w" => { if !this.holding && this.can_play() { this.keys = true; this.press_down(); } return true; }
        "m" => { this.open_trek(); return true; }
        "r" => { if this.phase == "play" { return this.trek_play(this.trek.level); } return true; }
        _ => {}
    }
    false
}
fn spots() {
    this.lay_out();
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.1, label: "Open the map" }]
}
fn on_spot(id) { if this.talk_spot(id) { return "keep"; } this.trek_spot(id) }
fn score() { this.best }
fn status() { "" }
fn finished() { false }
fn share() {
    let n = this.trek.level;
    if n > trek_last() { return "I swung " + counted(this.meters(), "meter") + " into the deep in Goo Grapple"; }
    if this.trek.screen != "end" { return ""; }
    let line = ""; for i in 0..3 { line += if i < this.won { "⭐" } else { "▫️" }; }
    (if n == 0 { "Goo Grapple, " + date_of(this.trek.day).name } else { "Goo Grapple, cave " + n }) + "\n" + line
}

/* ---- Drawing ---- */

fn set_camera() { camera(this.cam[0] - 0.6, this.cam[1] + 1.1, 30.0, this.cam[0], this.cam[1], 0.0, 21.2); }
fn pop_at(x, y, color, many) { this.set_camera(); let at = on_screen(x, y, 0.0); if at != () { burst(at.x, at.y, color, many); } }
fn say_at(words, x, y, color) { this.set_camera(); rise_at(words, x, y, 0.0, 0.07, color); }

fn draw() {
    if this.on_map() { this.draw_map_scene(); if this.talking() { this.draw_talk(); } else { this.draw_trek(); } return; }
    this.lay_out();
    this.set_camera();
    let zone = content("zones")[this.zone];
    this.draw_cave(zone);
    this.draw_goo();
    if this.trek.screen == "end" {
        // (What the two of them say comes first, and then the card)
        if this.talking() { this.draw_talk(); return; }
        let n = this.trek.level;
        let says = "" + this.notes + " of " + this.of + if this.of == 1 { " note, " } else { " notes, " } + switch this.falls { 0 => "and not one fall", 1 => "one fall", _ => "" + this.falls + " falls" };
        this.draw_trek_end(#{ title: if n == 0 { "Heard you today!" } else { [if demo() { "Made it!" } else { "You made it!" }, "Well swung!", "Hello, hello!"][this.won - 1] }, good: true, stars: this.won, goo: "hero", says: says });
        return;
    }
    this.draw_top();
    this.draw_talk();
}
fn draw_top() {
    let wild = this.trek.level > trek_last();
    let s = this.spots()[0];
    if s.id == "map" { rect(s.x, s.y, s.w, s.h, 0.035, paint("shade")); for i in 0..3 { rect(s.x + 0.03, s.y + 0.026 + i * 0.019, 0.06, 0.01, 0.005, paint("light")); } }
    badge(if wild { "" + this.meters() + " m" } else { this.trek_name() }, 0.17, 0.037, 0.26);
    rect(0.45, 0.037, 0.23, 0.085, 0.042, paint("shade")); draw_note(0.468, 0.05, 0.06); text("" + this.notes + "/" + this.of, 0.598, 0.081, 0.048, paint("light"));
    rect(0.7, 0.037, 0.27, 0.085, 0.042, paint("shade")); sign("drop", 0.716, 0.05, 0.058, 0.058, "hero"); let falls = if this.falls == 1 { "1 fall" } else { "" + this.falls + " falls" }; text(falls, 0.87, 0.081, 0.044, paint(if this.falls > most_falls() { "path" } else { "light" }));
    if this.talking() || this.phase != "play" { return; }
    let n = this.trek.level;
    if n == 1 && this.lamp == this.first {
        let slow = this.arm != () && this.ball.vx > 2.0 && this.ball.vy > 1.5;
        hint(if this.arm == () { if this.grabs == 0 { "Hold anywhere to grab the bud" } else { "Hold again!" } } else if slow { "Let go now!" } else { "Keep holding, and swing..." }, 1.38);
    } else if this.lost > 0.8 && this.aim == () { hint("Tap to hop on", 1.38); }
}
fn draw_note(x, y, size) { plain_oval(x + size * 0.02, y + size * 0.62, size * 0.42, size * 0.33, "note"); line(x + size * 0.38, y + size * 0.78, x + size * 0.38, y + size * 0.1, size * 0.1, "note"); line(x + size * 0.38, y + size * 0.1, x + size * 0.8, y + size * 0.32, size * 0.13, "note"); }

fn draw_goo() {
    if this.phase == "back" { return; }
    let b = this.ball; let size = goo_size(); let x = b.x; let y = b.y;
    if this.arm != () {
        // The arm, thinner the longer it is, with a hand that wraps around the bud
        let at = this.bud_at(this.arm.bud); let dx = at[0] - x; let dy = at[1] - y; let far = max(distance(0, 0, dx, dy), 0.1); let out = min(this.arm.time / 0.08, 1.0);
        let turn = atan(dx, -dy) * -57.2958 + 180.0;
        solid_can(#{ x: x + dx * out / 2.0, y: y + dy * out / 2.0, z: 0.1, w: 0.34 - far * 0.022, h: far * out, top: 0.7, roll: turn, color: "hero" });
        for k in 1..5 { let part = k / 5.0 * out; put_ball(x + dx * part, y + dy * part, 0.1, 0.3 - far * 0.016 + sin(this.time * 9.0 - k * 1.3) * 0.03, "hero"); }
        if out >= 1.0 { for k in 0..5 { let r = k * 1.2566 + 0.4; put_ball(at[0] + sin(r) * 0.3, at[1] + cos(r) * 0.3, 0.32, 0.24, "hero"); } }
        // It hangs along its arm
        let lean = atan(dx, dy) * 57.2958;
        solid_goo(#{ name: "hero", x: x - dx / far * size * 0.5, y: y - dy / far * size * 0.5, z: 0.15, w: size * 0.98, h: size * 1.08, d: size, roll: lean, foot: 0, color: "hero", mood: if b.vy > 1.0 && b.vx > 0.0 { "joy" } else { "happy" }, look_x: limit(b.vx * 0.12, -1.0, 1.0), look_y: limit(-b.vy * 0.1, -1.0, 1.0) });
        return;
    }
    let still = b.held != () || b.on;
    let mood = if this.phase == "done" { "joy" } else if still { "happy" } else if b.vy > 1.0 { "joy" } else if b.vy < -6.0 { "surprised" } else { "happy" };
    solid_goo(#{ name: "hero", x: x, y: y - size * 0.5, z: 0.15, w: size * 1.06, h: size, d: size, roll: if still { 0.0 } else { limit(b.vx * 3.0, -35.0, 35.0) }, foot: if still { 1 } else { 0 }, color: "hero", mood: mood, turn: if still { 14.0 } else { 0.0 }, look_x: 0.6, look_y: -0.4 });
}

/* ---- The cave ---- */

fn draw_cave(zone) {
    let x = this.cam[0]; let from = x - 17.0; let to = x + 17.0;
    // (What's behind fades toward the air, so the rock we swing from stands out)
    sky(zone.deep, zone.air); haze(mix(zone.deep, zone.air, 0.72), 31, 47); sunlight(-0.35, 0.75, 0.75, 1.0);
    this.draw_behind(zone, x);
    for i in 0..this.parts.len() {
        let p = this.parts[i];
        if p.x > to || p.x + p.w < from { continue; }
        let name = "part " + p.name + this.zone;
        if model(name) { build_part(p.name, p.w, zone, this.zone); end_model(); }
        solid_model(name, #{ x: p.x, y: 0.0, z: 0.0 });
        this.draw_lantern(i, p);
        let at = this.song[i];
        if at != () && !p.got { this.draw_song(at[0], at[1] + wave(1.7, p.x) * 0.1); }
        if p.name == "end" { this.draw_end(p, zone); }
    }
    // Before the first ledge the rock just goes on
    if from < this.parts[0].x { if model("shut " + this.zone) { for k in 0..5 { put_rock(-1.6 - luck(k) * 0.8, 1.4 + k * 2.9, 0.2, 4.4, 3.6, 4.4, mix(zone.rock, zone.deep, luck(k + 3) * 0.2), luck(k + 7) * 30.0); } put_box(-10.0, 6.0, -1.0, 14.0, 30.0, 4.0, mix(zone.rock, zone.deep, 0.5)); end_model(); } solid_model("shut " + this.zone, #{ x: this.parts[0].x, y: 0.0, z: 0.0 }); }
    // Rock above it all, for a tall screen
    solid_block(#{ x: x, y: 19.2, z: -0.3, w: 40.0, h: 10.0, d: 3.6, color: mix(zone.rock, zone.deep, 0.4), look: "rock" });
    // The lake, or what's hot
    solid_block(#{ x: x, y: -1.05, z: 3.0, w: 40.0, h: 3.0, d: 24.0, color: zone.lake, look: if this.zone == 3 { "jelly" } else { "water" }, flow: this.time });
    if this.zone == 3 { for k in 0..7 { let at = ((x / 5.0).floor() + k - 3.0) * 5.0 + luck(k) * 3.0; let up = (this.time * 0.5 + luck((at * 3.0).abs().to_int())) % 1.0; put_lamp(at, 0.3 + up * 0.5, 1.2, 0.5 * (1.0 - up) + 0.05, "#ffd86a"); } }
    this.draw_buds(from, to, zone);
    this.draw_moving(from, to);
    this.draw_front(zone, x);
}

// Further back: pillars, glowing things, and the far end of the cave, each layer of it standing still in the world
fn draw_behind(zone, x) {
    let land = this.zone;
    for l in [[-7.0, 15.0, "near"], [-15.0, 21.0, "far"]] {
        let first = ((x - 22.0) / l[1]).floor().to_int();
        for k in first..first + 5 {
            let kind = ((k % 3) + 3) % 3; let name = "back " + l[2] + kind + land;
            if model(name) { if l[2] == "near" { build_near(kind, zone, land); } else { build_far(kind, zone, land); } end_model(); }
            solid_model(name, #{ x: k * l[1], y: 0.0, z: l[0] });
        }
    }
    if land == 2 {
        // Light that falls in from holes far above
        for k in ((x - 18.0) / 9.0).floor().to_int()..((x + 18.0) / 9.0).floor().to_int() + 1 { solid_can(#{ x: k * 9.0 + 2.0, y: 7.0, z: -10.0, w: 4.6, h: 20.0, top: 0.4, roll: 14, color: "#fff6c014" }); }
    }
    for i in 0..10 {
        // Small lights that drift about
        let at = ((x + (luck(i * 3) - 0.5) * 24.0) / 1.0); let far = -3.0 - luck(i * 5) * 5.0;
        let px = ((luck(i * 7 + 1) * 26.0 - x + sin(this.time * 0.3 + i) * 0.8) % 26.0 + 26.0) % 26.0 - 13.0;
        put_lamp(x - px, 3.0 + luck(i * 11 + 2) * 8.0 + sin(this.time * 0.5 + i * 2.0) * 0.5, far, 0.11 + luck(i) * 0.08, zone.glow);
    }
}
fn build_near(kind, zone, land) {
    let color = mix(zone.rock, zone.deep, 0.42);
    // A wall with an opening somewhere, made of large round rocks
    for k in 0..6 { let h = 2.6 + luck(kind * 7 + k) * 2.4; put_rock(k * 2.7, h / 2.0 - 0.6, luck(k + kind) * 1.4 - 0.7, 3.4, h, 3.0, mix(color, zone.deep, luck(k * 3) * 0.25), luck(k * 5 + kind) * 50.0); }
    for k in 0..6 { let h = 2.2 + luck(kind * 5 + k + 40) * 3.0; put_rock(k * 2.7 + 1.0, 13.4 - h / 2.0, luck(k) * 1.4 - 0.7, 3.4, h, 3.0, mix(color, zone.deep, luck(k * 3 + 1) * 0.25), luck(k * 5) * 50.0); }
    let x = 3.0 + kind * 4.0;
    solid_can(#{ x: x, y: 6.5, z: -0.6, w: 2.3, h: 14.0, color: color, look: "rock" }); put_rock(x, 1.6, -0.4, 3.3, 3.4, 3.0, color, 20.0); put_rock(x + 0.2, 11.4, -0.4, 3.4, 3.2, 3.0, color, 50.0);
    match_land(land, x + 4.2, 2.4 + luck(kind) * 1.2, 0.8, zone, kind);
    match_land(land, x - 3.4, 1.9, 1.2, zone, kind + 5);
}
fn match_land(land, x, y, z, zone, k) {
    switch land {
        0 => { grow_glowcap(x, y, z, 1.7, 1.7, 0.2, "#d8ecff", zone.glow, "jelly"); grow_glowcap(x + 1.1, y - 0.5, z + 0.5, 1.0, 1.0, 0.15, "#d8ecff", zone.glow, "jelly"); }
        1 => { grow_crystals(x, y, z, 2.6, if k % 2 == 0 { zone.glow } else { "crystal" }, "glow"); }
        2 => { put_bush(x, y + 0.2, z, 2.2, 1.3, "#6fbf6a"); put_bush(x + 1.0, y - 0.1, z + 0.4, 1.4, 0.9, "#8fd878"); solid_stalk(#{ x: x - 0.6, y: y + 6.0, z: z, w: 0.12, h: -3.0, top: 0.6, color: "#5fae62" }); }
        _ => { for q in 0..3 { put_can(x + (q - 1) * 0.6, y + 0.4 + luck(k + q) * 0.4, z, 0.7, 1.6, mix(zone.rock, zone.deep, 0.5), 0.45); put_lamp(x + (q - 1) * 0.6, y + 1.2 + luck(k + q) * 0.4, z, 0.34, zone.glow); } }
    }
}
fn build_far(kind, zone, land) {
    let color = mix(zone.rock, zone.air, 0.45);
    for k in 0..6 { let h = 3.4 + luck(kind * 9 + k + 7) * 4.6; put_rock(k * 3.7, h / 2.0 - 1.0, 0.0, 4.8, h, 3.0, mix(color, zone.deep, luck(k + kind) * 0.3), luck(k * 2 + kind) * 60.0); let g = 2.4 + luck(kind * 3 + k + 80) * 4.0; put_rock(k * 3.7 + 1.6, 15.4 - g / 2.0, 0.0, 4.8, g, 3.0, mix(color, zone.deep, luck(k + kind + 9) * 0.3), luck(k * 4 + kind) * 60.0); }
    if land == 1 { grow_crystals(9.0, 3.0, 1.6, 4.2, "crystal", "glow"); }
    if land == 0 { grow_glowcap(8.0, 2.4, 1.8, 3.2, 3.2, 0.5, "#a8c8f0", zone.glow, "glow"); }
    if land == 3 { solid_fall(#{ x: 9.0, y: -0.6, z: 1.6, w: 2.2, h: 9.0, d: 1.0, out: 0.5, color: "#ff9a3a", flow: 0.4 }); }
    if land == 2 { solid_fall(#{ x: 9.0, y: -0.6, z: 1.6, w: 2.0, h: 9.0, d: 1.0, out: 0.5, color: "#bff0ff", flow: 0.4 }); }
}
// Close to the eye, dark, and out of the way at the edges
fn draw_front(zone, x) {
    let first = ((x - 12.0) / 13.0).floor().to_int(); let color = mix(zone.deep, "#05060f", 0.35);
    if model("front " + this.zone) {
        for q in 0..3 { solid_can(#{ x: 6.4 + q * 0.9, y: 15.6 - q % 2 * 0.5, z: 0.0, w: 1.2 - q * 0.2, h: 3.8 - q * 0.8, top: 0.0, tilt: 180, color: color }); }
        end_model();
    }
    for k in first..first + 3 { solid_model("front " + this.zone, #{ x: k * 13.0 + luck(k.abs()) * 3.0, y: 0.0, z: 6.0 }); }
}

// One stretch, from its map: rounded rocks along every edge, so nothing looks like squares
fn build_part(name, wide, zone, land) {
    if name == "end" {
        put_box(8.0, 1.6, -0.3, 16.0, 4.6, 3.4, zone.rock, 0.3); for k in 0..8 { put_rock(k * 2.0 + 0.6, 2.2, 1.0, 2.5, 3.2, 1.8, mix(zone.rock, zone.deep, luck(k) * 0.25), luck(k + 3) * 40.0); }
        build_top(0.0, 16.0, 4.0, zone, 5); for k in 0..6 { put_rock(13.6 + luck(k), 4.0 + k * 1.9, 0.2, 3.6, 3.2, 3.8, mix(zone.rock, zone.deep, luck(k + 5) * 0.2), luck(k) * 60.0); }
        for k in 0..8 { put_rock(k * 2.1, 13.0 - luck(k * 3) * 0.6, 0.2, 2.9, 3.0, 3.6, mix(zone.rock, zone.deep, luck(k + 2) * 0.25), luck(k) * 60.0); }
        put_box(8.0, 17.0, -1.0, 16.0, 6.0, 4.0, mix(zone.rock, zone.deep, 0.4));
        return;
    }
    let rows = content("parts")[name].rows; let n = 0;
    let open = |c, r| c >= 0 && c < wide && r >= 0 && r < 12 && rows[r][c] != "#" && rows[r][c] != "=";
    put_box(wide / 2.0, 17.2, -1.0, wide * 1.0, 6.0, 4.0, mix(zone.rock, zone.deep, 0.4));
    for b in big_boxes(rows, "#") {
        let h = b[3] * 1.0; let y = 12.0 - b[1] - h / 2.0;
        // (The lowest go on down into the lake, and the highest up out of sight)
        if b[1] + b[3] == 12 { h += 2.0; y -= 1.0; } if b[1] == 0 { h += 2.4; y += 1.2; }
        solid_block(#{ x: b[0] + b[2] / 2.0, y: y, z: -0.3, w: b[2] * 1.0, h: h, d: 3.0, round: 0.28, color: zone.rock, look: "rock" });
    }
    for r in 0..12 { for c in 0..wide {
        if rows[r][c] != "#" { continue; }
        n += 1; let y = 11.5 - r; let x = c + 0.5;
        let side = open.call(c - 1, r) || open.call(c + 1, r); let low = open.call(c, r + 1);
        if !side && !low && (c + r) % 3 != 0 { continue; }
        let s = 1.15 + luck(n * 3) * 0.35;
        put_rock(x + (luck(n) - 0.5) * 0.3, y + (luck(n + 9) - 0.5) * 0.2 + if low { 0.12 } else { 0.0 }, 0.5 + luck(n * 5) * 0.6, s, s * 0.95, 1.5, mix(zone.rock, zone.deep, luck(n * 7) * 0.3), luck(n * 11) * 70.0);
        // Icicles of stone, short enough to be only for show
        if low && c % 2 == 0 { let long = 0.4 + luck(n * 13) * 0.45; solid_can(#{ x: x + 0.2, y: y - 0.45 - long / 2.0, z: 0.9, w: 0.42, h: long, top: 0.0, tilt: 180, color: mix(zone.rock, zone.deep, 0.15) }); }
    } }
    for b in big_boxes(rows, "=") { build_top(b[0] * 1.0, b[2] * 1.0, 12.0 - b[1], zone, n); solid_block(#{ x: b[0] + b[2] / 2.0, y: 11.5 - b[1], z: -0.2, w: b[2] * 1.0, h: 1.0, d: 3.2, round: 0.25, color: zone.rock, look: "rock" }); }
    for b in big_boxes(rows, "t") { for i in 0..b[2] { for q in 0..b[3] { build_thorns(b[0] + i + 0.5, 11.5 - b[1] - q, rows[0][b[0]] == "#" && b[1] < 6, b[0] * 7 + i + q); } } }
    for b in big_boxes(rows, "b") { for i in 0..b[2] { let x = b[0] + i + 0.5; let y = 11.0 - b[1]; put_can(x, y + 0.25, 0.2, 0.46, 0.9, "#fff0e2"); put_egg(x, y + 0.72, 0.2, 1.12, 0.66, 1.5, "spring"); for q in [[-0.26, 0.86], [0.2, 0.94], [0.02, 0.72]] { put_ball(x + q[0], y + q[1], 0.78, 0.17, "light"); } } }
}
// The top of a ledge, with what grows on it
fn build_top(x, w, y, zone, n) {
    solid_block(#{ x: x + w / 2.0, y: y - 0.12, z: 0.0, w: w + 0.12, h: 0.3, d: 3.5, round: 0.13, color: zone.trim, look: "grass" });
    for k in 0..w.to_int() { let long = 0.3 + luck(n + k * 5) * 0.6; solid_stalk(#{ x: x + 0.4 + k, y: y - 0.2 - long, z: 1.7, w: 0.09, h: long, top: 0.6, color: mix(zone.trim, zone.deep, 0.25) }); }
}
fn build_thorns(x, y, hangs, n) {
    let way = if hangs { -1.0 } else { 1.0 };
    put_ball(x, y - way * 0.2, 0.0, 0.92, "thorn");
    for q in 0..5 { let a = (q - 2) * 38.0 + (luck(n + q) - 0.5) * 14.0; let r = a * 0.0174533; solid_can(#{ x: x + sin(r) * 0.42, y: y - way * 0.2 + way * cos(r) * 0.42, z: 0.35 + (q % 2) * 0.25, w: 0.3, h: 0.66, top: 0, roll: if hangs { 180.0 - a } else { a }, color: "spike" }); }
    for q in 0..2 { solid_can(#{ x: x + (q - 0.5) * 0.5, y: y - way * 0.05, z: 0.75, w: 0.24, h: 0.5, top: 0, tilt: 55, roll: if hangs { 180 } else { 0 }, color: "#e0608f" }); }
}

fn draw_lantern(i, p) {
    let lit = i <= this.lamp; let x = p.x + 0.7; let sway = wave(1.1, i * 1.3) * 5.0;
    put_can(x, 4.9, -0.9, 0.14, 1.9, "iron"); solid_can(#{ x: x + 0.3, y: 5.8, z: -0.9, w: 0.11, h: 0.7, roll: 90, color: "iron" });
    solid_can(#{ x: x + 0.56, y: 5.62, z: -0.9, w: 0.46, h: 0.18, top: 0.3, roll: sway, color: "gold" });
    solid_ball(#{ x: x + 0.56, y: 5.32, z: -0.9, w: 0.42, h: 0.5, d: 0.42, color: if lit { "#ffd86a" } else { "#4a5478" }, look: if lit { "glow" } else { "plain" } });
    if lit { let at = on_screen(x + 0.56, 5.32, -0.9); if at != () { let r = 0.15 + wave(1.7, i) * 0.01; glow(at.x - r, at.y - r, r * 2.0, r * 2.0, r, fade("star", 0.16)); } }
}
fn draw_song(x, y) {
    solid_ball(#{ x: x - 0.14, y: y - 0.24, z: 0.2, w: 0.44, h: 0.34, d: 0.3, roll: 20, color: "note", look: "glow" }); put_can(x + 0.06, y + 0.1, 0.2, 0.09, 0.76, "note"); solid_can(#{ x: x + 0.2, y: y + 0.4, z: 0.2, w: 0.12, h: 0.36, roll: 118, color: "note" });
    let at = on_screen(x, y, 0.2); let r = 0.075 + wave(2.0, x) * 0.006; if at != () { glow(at.x - r, at.y - r, r * 2.0, r * 2.0, r, fade("note", 0.3)); }
}
fn draw_end(p, zone) {
    // Whoever is at the end: an echo that you never quite catch, but for the last cave
    let last = this.trek.level == trek_last(); let near = this.phase == "done" || this.trek.screen == "end";
    if last || this.trek.level == 0 { solid_goo(#{ name: "echo", x: p.x + 9.4, y: 4.0 + if near { abs(sin(this.time * 6.0)) * 0.4 } else { 0.0 }, z: 0.0, size: 0.95, color: "echo", clear: 0.9, turn: -24, mood: if near { "joy" } else { "worried" } }); }
    else {
        // Hello is still written in the air there
        for k in 0..3 { let r = (this.time * 0.35 + k / 3.0) % 1.0; let at = on_screen(p.x + 10.6, 6.2, -1.0); if at != () { let s = 0.05 + r * 0.24; ring(at.x - s / 2.0, at.y - s / 2.0, s, s, 0.008, fade("echo", (1.0 - r) * 0.7)); } }
    }
    grow_glowcap(p.x + 7.2, 4.0, -1.2, 1.3, 1.5, 0.2, "#e8f2ff", zone.glow, "jelly");
}

fn draw_buds(from, to, zone) {
    let mine = if this.arm != () { this.arm.bud } else { -1 };
    for i in 0..this.buds.len() {
        let b = this.buds[i]; if b[1] < from - 6.0 || b[1] > to { continue; }
        let at = this.bud_at(i); let x = at[0]; let y = at[1]; let there = this.is_there(i); let on = mine == i;
        let sway = wave(1.0, i * 1.7) * 0.05;
        if b[0] == "fly" {
            let flap = sin(this.time * 13.0 + i) * 24.0;
            solid_goo(#{ name: "bat " + i, x: x, y: y + 0.42, z: 0.0, size: 0.74, color: "bat", foot: 0, wears: ["bat_wings"], mood: if on { "surprised" } else { "happy" }, roll: flap * 0.12, look_y: if on { 1.0 } else { 0.0 } });
            for s in [-1, 1] { put_can(x + s * 0.12, y + 0.3, 0.1, 0.06, 0.3, "iron"); }
        } else {
            let root = b[3] + 0.4; solid_stalk(#{ x: x, y: y + 0.1, z: 0.0, w: 0.12, h: root, top: 1.7, color: mix(zone.trim, zone.deep, 0.3) });
        }
        if b[0] == "crystal" {
            // It cracks and shakes as it's about to go, and grows back
            let size = 1.0; for s in this.snapped { if s[0] == i { size = max(1.0 - (s[1] - this.time) / 0.8, 0.0); } }
            let left = if on { 1.0 - this.arm.time / swings() } else { 1.0 }; let shake = if on { sin(this.time * 50.0) * 0.05 * (1.0 - left) } else { 0.0 };
            if size > 0.05 {
                for q in [[0.0, 0.0, 0.62], [-0.22, 24.0, 0.44], [0.22, -24.0, 0.44]] { solid_can(#{ x: x + q[0] * size + shake, y: y - 0.02, z: 0.1 - abs(q[0]) * 0.6, w: 0.34 * size, h: q[2] * 1.3 * size, top: 0.05, tilt: 180, sides: 6, roll: q[1], color: "crystal", look: "glow" }); solid_can(#{ x: x + q[0] * size + shake, y: y + q[2] * 0.75 * size, z: 0.1 - abs(q[0]) * 0.6, w: 0.34 * size, h: 0.22 * size, top: 0.05, sides: 6, roll: q[1], color: "#d8fbff" }); }
                if on { let p = on_screen(x, y + 0.95, 0.0); if p != () { bar(left, p.x - 0.075, p.y, 0.15, 0.028, "crystal"); } }
            }
        } else {
            let pulse = 0.52 + wave(1.6, i) * 0.03;
            solid_ball(#{ x: x + if b[0] == "fly" { 0.0 } else { sway }, y: y, z: 0.05, w: pulse, h: pulse * 1.12, d: pulse, color: "bud", look: "glow" });
            for q in 0..4 { let r = q * 1.5708 + 0.785; solid_ball(#{ x: x + sway + sin(r) * 0.2, y: y + 0.24, z: 0.05 + cos(r) * 0.2, w: 0.24, h: 0.12, d: 0.24, color: zone.trim }); }
        }
        if there && !on { let p = on_screen(x, y, 0.0); if p != () { let r = 0.075; glow(p.x - r, p.y - r, r * 2.0, r * 2.0, r, fade(if b[0] == "crystal" { "crystal" } else { "bud" }, 0.22)); } }
    }
    // The ring around the one that a press grabs now, and the way there
    if this.aim != () && this.can_play() {
        let at = this.bud_at(this.aim); let p = on_screen(at[0], at[1], 0.3); let me = on_screen(this.ball.x, this.ball.y, 0.3);
        if p != () && me != () {
            let r = 0.062 + wave(3.0, 0.0) * 0.006; let far = distance(p.x, p.y, me.x, me.y);
            ring(p.x - r, p.y - r, r * 2.0, r * 2.0, 0.013, "light");
            let n = (far / 0.034).to_int(); for k in 2..n - 1 { let t = k * 1.0 / n; if t > 0.1 { plain_oval(me.x + (p.x - me.x) * t - 0.004, me.y + (p.y - me.y) * t - 0.004, 0.008, 0.008, "#ffffffa0"); } }
        }
    }
}
fn draw_moving(from, to) {
    for q in this.balls {
        if q[0] < from - 5.0 || q[0] > to + 5.0 { continue; }
        // (The course knows where it is, and the chain goes from its nail to there)
        let at = (); for c in course_now("cave", this.time) { if abs(c.x - q[0]) < q[2] + 0.1 && abs(distance(c.x, c.y, q[0], q[1]) - q[2]) < 0.05 { at = c; break; } }
        if at == () { continue; }
        let dx = at.x - q[0]; let dy = at.y - q[1];
        put_ball(q[0], q[1] + 0.05, 0.0, 0.4, "iron");
        for k in 1..8 { let t = k / 8.0; solid_ball(#{ x: q[0] + dx * t, y: q[1] + dy * t, z: 0.0, w: 0.17, h: 0.3, d: 0.17, roll: atan(dx, -dy) * 57.2958, color: "iron" }); }
        if model("spiky") { put_ball(0.0, 0.0, 0.0, 1.05, "thorn"); for k in 0..10 { let r = k * 0.62832; solid_can(#{ x: sin(r) * 0.56, y: cos(r) * 0.56, z: 0.1, w: 0.28, h: 0.42, top: 0, roll: r * 57.2958, color: "spike" }); } for k in 0..5 { let r = k * 1.2566; solid_can(#{ x: sin(r) * 0.3, y: cos(r) * 0.3, z: 0.46, w: 0.24, h: 0.34, top: 0, tilt: 70, roll: r * 57.2958, color: "#e0608f" }); } end_model(); }
        solid_model("spiky", #{ x: at.x, y: at.y, z: 0.0, roll: dx * 30.0 });
    }
    // Wind, as streaks and leaves that run along with it
    for w in this.winds {
        if w.x + w.w / 2.0 < from || w.x - w.w / 2.0 > to { continue; }
        let up = abs(w.push[1]) > abs(w.push[0]) * 1.2; let long = if up { w.h } else { w.w }; let wide = if up { w.w } else { w.h };
        for k in 0..12 {
            let far = (luck(k * 5 + 3) * long + this.time * (4.5 + luck(k) * 2.5)) % long; let off = (luck(k * 9 + 1) - 0.5) * wide * 0.9;
            let show = min(far, long - far) / long * 1.7; let x = if up { w.x + off } else { w.x + far - long / 2.0 }; let y = if up { w.y - long / 2.0 + far } else { w.y + off };
            if k % 4 == 0 { solid_ball(#{ x: x, y: y, z: 0.4, w: 0.3, h: 0.1, d: 0.2, roll: this.time * 200.0 + k * 40.0, color: fade("#8fd878", min(show * 2.0, 1.0)) }); }
            else { solid_ball(#{ x: x, y: y, z: 0.4, w: if up { 0.08 } else { 1.4 }, h: if up { 1.4 } else { 0.08 }, d: 0.08, color: fade("#ffffff", min(show, 0.6)) }); }
        }
    }
}

// Behind the map: a cave of the page that's open, going by slowly
fn draw_map_scene() {
    let land = this.trek.page; let zone = content("zones")[land]; this.zone = land;
    camera(-0.6, 7.4, 30.0, 0.0, 6.3, 0.0, 21.2);
    let x = this.time * 0.25; let was = this.cam; this.cam = [x, 6.3]; this.set_camera();
    sky(zone.deep, zone.air); haze(mix(zone.deep, zone.air, 0.72), 31, 47); sunlight(-0.35, 0.75, 0.75, 1.0);
    this.draw_behind(zone, x);
    solid_block(#{ x: x, y: -1.05, z: 3.0, w: 40.0, h: 3.0, d: 24.0, color: zone.lake, look: if land == 3 { "jelly" } else { "water" }, flow: this.time });
    this.draw_front(zone, x);
    this.cam = was;
}
