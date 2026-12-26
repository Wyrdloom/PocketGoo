// Sticky Climb. A floor is a few hand-made parts, one on top of the other, each a map of letters in `content.parts`:
//   # stone   m metal   g glass      all of them hold
//   t thorns                         back to the last lantern
//   i ice                            slippery, nothing sticks to it
//   s snow                           holds, but slides down
//   c a cracked block                holds for a moment, and comes back after a while
//   b a spring    * the spark        and . is air
// Every part begins with the same ledge and its lantern, so any part fits on any other. `more` has what moves:
//   slide x y wide high right up every start     gear x y wide turn     arm x y long turn
//   balloon x y                                  wind x y wide high right up
// A floor names its parts, with - before one that's turned the other way round.
//
// X goes from 0 to 10 across the shaft and Y up. An aim is in degrees from straight up, and grows to the right.

fn theme() { #{ button: "button", good: "good", star: "star", path: "path", shade: "#141b38d0" } }
fn journey() {
    let pages = []; for z in content("zones") { pages.push(z.name); }
    let names = []; for f in content("floors") { names.push(f.name); }
    #{ pages: pages, each: 5, names: names, called: "Floor", wild: "Sky", more: "To the Sky", low: 0.0 }
}
fn goo_size() { 0.92 }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0,
        time: 0.0, phase: "stick", ball: #{}, parts: [], lamp: 0, flings: 0, falls: 0, wait: 0.0, air: 0.0, held_on: "", since: 0.0, lean: 0.0, lean_from: 0.0,
        aim: 0.0, power: 0.6, keys: false, sling: (), pulled: false, gone: [], things: [], think: (), way: [], cam: 0.0, laid: 0, sky: 0.0, best: 0, won: 0, slid: 0.0, version: 0
    };
    game.trek.screen = "map";
    game.set_floor(1, false);
    game.tell("start");
    game
}

/* ---- Floors ---- */

fn floor_plan(n) { if n == 0 { make_level(8, today()) } else { make_level(n) } }

// A made floor: four parts, harder ones as it goes up, and never the same one twice
fn make(plan) {
    let lands = [["w", 0.0], ["i", 0.1], ["c", 0.2], ["b", 0.3]];
    let all = []; let had = [];
    while all.len() < 4 {
        let land = lands[random(4)];
        let most = limit(3 + (plan.hard * 8.0).to_int(), 3, 8);
        let name = land[0] + (1 + random(most));
        if had.contains(name) { continue; }
        had.push(name);
        all.push((if random(2) == 0 { "-" } else { "" }) + name);
    }
    #{ name: "", parts: all }
}

// One part of a floor: its name, whether it's turned round, and where it stands
fn part_of(name, y) {
    let turned = name.starts_with("-");
    if turned { name = name.sub_string(1); }
    let map = content("parts")[name];
    #{ name: name, turned: turned, y: y, h: map.rows.len(), got: false }
}

// Sets a floor up. `on` is true when the climb goes on from the sky below, whose last ledge is the first one here
fn set_floor(n, on) {
    let y = 0.0;
    let parts = [];
    if on {
        // (The part just left is still in view)
        let was = this.parts[this.parts.len() - 2]; was.got = true;
        y = this.parts[this.parts.len() - 1].y;
        parts.push(was);
    }
    let first = parts.len();
    for name in floor_plan(n).parts { let p = part_of(name, y); parts.push(p); y += p.h; }
    parts.push(#{ name: "top", turned: false, y: y, h: 7, got: true });
    this.parts = parts; this.lamp = first; this.first = first;
    this.version += 1;
    this.lay_out();
    this.flings = 0; this.falls = 0; this.gone = []; this.think = (); this.way = []; this.sling = ();
    if on {
        // (What it holds on to has another number in the new tower, so it takes hold again where it is)
        let b = this.ball; b.held = (); b.thing = -1; b.on = false; b.rest = false; b.vx = -b.nx * 2.0; b.vy = -b.ny * 2.0;
        this.ball = roll([b], "tower", this.time, 0.1, false, this.movers())[0];
    }
    if !on { this.sky = 0.0; this.time = 0.0; this.put_back(); this.cam = this.cam_goal(); this.aim = 0.0; this.power = 0.6; }
}
fn turn_letters(row) { let out = ""; for i in 0..10 { out += row[9 - i]; } out }
fn rows_of(p) { let rows = content("parts")[p.name].rows; if p.turned { let all = []; for r in rows { all.push(turn_letters(r)); } all } else { rows } }

// The solid things of the whole floor, for the physics, and a list of what each of them is
fn lay_out() {
    if this.laid == this.version && !new_course("tower", this.version) { return; }
    let solids = []; let things = []; let winds = []; let cracks = 0;
    for p in this.parts {
        let y = p.y;
        if p.name == "top" {
            solids.push(#{ x: 5.0, y: y + 0.5, z: 0.0, w: 4.0, h: 1.0, d: 2.0, kind: "hold" }); things.push(["#", -1]);
            for x in [0.5, 9.5] { solids.push(#{ x: x, y: y + p.h / 2.0 + 10.0, z: 0.0, w: 1.0, h: p.h + 20.0, d: 2.0, kind: "hold" }); things.push(["#", -1]); }
            continue;
        }
        let rows = rows_of(p);
        for letter in ["#", "m", "g", "t", "i", "s", "c", "b"] {
            for b in big_boxes(rows, letter) {
                let s = #{ x: b[0] + b[2] / 2.0, y: y + p.h - b[1] - b[3] / 2.0, z: 0.0, w: b[2] * 1.0, h: b[3] * 1.0, d: 2.0, kind: switch letter { "t" => "thorn", "i" => "ice", "s" => "snow", "b" => "spring", _ => "hold" } };
                let k = -1;
                if letter == "c" { k = cracks; cracks += 1; s.by = "c" + k; s.slide = [0.0, 0.0, -40.0]; }
                solids.push(s); things.push([letter, k, s.x, s.y, s.w]);
            }
        }
        let way = if p.turned { -1.0 } else { 1.0 };
        for m in content("parts")[p.name].more {
            let x = if p.turned { 10.0 - m[1] } else { m[1] * 1.0 };
            let at = y + m[2];
            switch m[0] {
                "slide" => { solids.push(#{ x: x, y: at, z: 0.0, w: m[3], h: m[4], d: 2.0, slide: [m[5] * way, m[6] * 1.0, 0.0], every: m[7], start: m[8], kind: "hold" }); things.push(["slide", -1, x, at, m[3] * 1.0]); }
                "gear" => { solids.push(#{ form: "ball", x: x, y: at, z: 0.0, w: m[3], whirl: m[4] * way, kind: "hold" }); things.push(["gear", -1, x, at, m[3] * 1.0]); }
                "arm" => { solids.push(#{ x: x, y: at, z: 0.0, w: m[3], h: 0.6, d: 2.0, whirl: m[4] * way, kind: "hold" }); things.push(["arm", -1, x, at, m[3] * 1.0]); }
                "balloon" => { solids.push(#{ form: "ball", x: x, y: at, z: 0.0, w: 1.3, by: "c" + cracks, slide: [0.0, 0.0, -40.0], kind: "hold" }); things.push(["balloon", cracks, x, at, 1.3]); cracks += 1; }
                "wind" => { winds.push(#{ x: x, y: at, z: 0.0, w: m[3], h: m[4], d: 4.0, push: [m[5] * way, m[6] * 1.0, 0.0] }); }
                _ => {}
            }
        }
    }
    course("tower", this.version, #{ pull: 20, solids: solids, winds: winds, kinds: #{ hold: #{ sticky: true }, snow: #{ sticky: true }, thorn: #{ sticky: true }, ice: #{ slow: 0.3, bounce: 0.25 }, spring: #{ slow: 0.0, bounce: 0.4, kick: 14.5 } } });
    this.things = things; this.winds = winds; this.laid = this.version;
}

fn spark_at(p) { let rows = rows_of(p); for r in 0..rows.len() { let c = rows[r].index_of("*"); if c >= 0 { return [c + 0.5, p.y + p.h - r - 0.5]; } } () }
// Which cracked blocks and balloons are away now
fn movers() { let all = #{}; for g in this.gone { all["c" + g[0]] = 1.0; } all }

fn new_ball(x, y) { #{ x: x, y: y, z: 0.0, vx: 0.0, vy: 0.0, vz: 0.0, size: goo_size(), on: false, rest: false, hit: 0.0, touch: "", thing: -1, held: (), nx: 0.0, ny: 1.0 } }
// Back at the last lantern
fn put_back() {
    let p = this.parts[this.lamp];
    this.ball = roll([new_ball(5.0, p.y + 1.6)], "tower", this.time, 0.3, false, this.movers())[0];
    this.phase = "stick"; this.air = 0.0; this.since = 0.0; this.held_on = "#"; this.lean = 0.0; this.lean_from = 0.0; this.pulled = false;
}

/* ---- Flinging ---- */

fn speed_of(power) { 5.0 + 11.0 * power }
// The goo as it leaves, and it never presses itself into what it's on
fn flung(ball, aim, power) {
    let x = sin(aim * 0.0174533); let y = cos(aim * 0.0174533);
    let into = x * ball.nx + y * ball.ny;
    if into < 0.12 { x += ball.nx * (0.12 - into); y += ball.ny * (0.12 - into); }
    let v = speed_of(power);
    ball.vx = x * v; ball.vy = y * v; ball.vz = 0.0;
    ball.x += ball.nx * 0.02; ball.y += ball.ny * 0.02;
    ball.held = (); ball.rest = false; ball.on = false; ball.touch = "";
    ball
}
fn can_fling() { this.phase == "stick" }

fn fling() {
    if !this.can_fling() { return; }
    this.let_go_of();
    this.ball = flung(this.ball, this.aim, this.power);
    this.phase = "air"; this.air = 0.0; this.flings += 1; this.sling = (); this.pulled = false; this.think = (); this.way = [];
    sound("fling");
}
// A balloon pops as it's left, and a cracked block drops
fn let_go_of() {
    let thing = this.ball.thing;
    if thing < 0 || thing >= this.things.len() { return; }
    let t = this.things[thing];
    if t[1] < 0 { return; }
    this.gone.push([t[1], this.time + 3.0, this.time]);
    sound(if t[0] == "balloon" { "pop" } else { "crack" });
}

fn on_frame(seconds) {
    if demo() { if this.demo_trek(seconds, 6, this.trek.screen == "end") { this.time += seconds; return true; } if this.trek.screen == "play" { this.lay_out(); this.demo_climb(seconds); } }
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.sling != () && fingers().len() == 0 { this.sling = (); this.pulled = false; }
    if this.trek.screen != "play" { this.time += seconds; return true; }
    this.lay_out();
    if this.talk_frame(seconds) { this.time += seconds; return true; }
    let step = min(seconds, 0.05);
    this.time += step;
    let still = [];
    for g in this.gone { if this.time < g[1] { still.push(g); } }
    this.gone = still;
    switch this.phase {
        "stick" => this.stick_on(step),
        "air" => this.air_on(step),
        "back" => { this.wait -= step; if this.wait <= 0.0 { this.put_back(); } }
        "ring" => { this.wait -= step; if this.wait <= 0.0 { this.ended(); } }
        _ => {}
    }
    if this.think != () && this.phase == "stick" { this.think_on(5); }
    let goal = this.cam_goal();
    this.cam += (goal - this.cam) * min(step * if this.phase == "back" { 5.0 } else { 3.2 }, 1.0);
    this.cam = limit(this.cam, goal - 5.0, goal + 5.0);
    true
}
fn cam_goal() { max(this.ball.y + 2.4, this.parts[0].y + 5.6) }

fn stick_on(step) {
    this.since += step;
    let turn = 0.0; let more = 0.0;
    if held("ArrowLeft") || held("a") { turn -= 1.0; }
    if held("ArrowRight") || held("d") { turn += 1.0; }
    if held("ArrowUp") || held("w") { more += 1.0; }
    if held("ArrowDown") || held("s") { more -= 1.0; }
    if turn != 0.0 || more != 0.0 {
        this.keys = true;
        this.turning = min((this.turning ?? 0.0) + step * 200.0, 130.0);
        this.aim += turn * (30.0 + this.turning) * step; if this.aim > 180.0 { this.aim -= 360.0; } if this.aim < -180.0 { this.aim += 360.0; }
        this.power = limit(this.power + more * 0.7 * step, 0.05, 1.0);
    } else { this.turning = 0.0; }
    let thing = this.ball.thing;
    if this.held_on == "s" && this.ball.held != () && this.since > 0.35 {
        // Snow gives way a little at a time
        this.ball.held[2] -= step * 0.95; this.slid += step;
    }
    this.ball = roll([this.ball], "tower", this.time, step, false, this.movers())[0];
    if this.held_on == "s" && this.ball.held != () && !this.beside(this.ball) { this.ball.held = (); this.ball.rest = false; this.phase = "air"; this.air = 0.0; return; }
    if this.ball.held != () && thing >= 0 && this.things[thing][1] >= 0 && this.since > 1.5 {
        this.let_go_of(); this.ball.held = (); this.ball.rest = false; this.ball.x += this.ball.nx * 0.02; this.phase = "air"; this.air = 0.0; return;
    }
    if this.ball.held == () && !this.ball.on { this.phase = "air"; this.air = 0.0; }
}
// Whether there's still snow beside a goo that slides down it
fn beside(b) {
    for p in this.parts {
        if p.name == "top" || b.y < p.y || b.y >= p.y + p.h { continue; }
        let row = rows_of(p)[limit((p.y + p.h - b.y).floor().to_int(), 0, p.h - 1)];
        for x in [b.x - 0.7, b.x + 0.7] { if x > 0.0 && x < 10.0 && row[x.to_int()] == "s" { return true; } }
        // (On top of a heap or under it there's nowhere to slide)
        return abs(b.ny) > 0.7;
    }
    false
}

fn air_on(step) {
    this.air += step;
    let vy = this.ball.vy;
    this.ball = roll([this.ball], "tower", this.time, step, false, this.movers())[0];
    let b = this.ball;
    this.take_sparks(b);
    if b.hit > 1.2 && b.held == () { sound(if b.touch == "spring" { "boing" } else { "slip" }); if b.touch == "spring" { this.splash(b, "spring", 10); } }
    if b.touch == "thorn" { this.oops(true); return; }
    // (Past the ledge it's on its way to nothing, and nobody floats about forever)
    if b.y < this.parts[this.lamp].y - 2.5 || this.air > 9.0 { this.oops(false); return; }
    if b.held != () || (b.on && distance(0, 0, b.vx, b.vy) < 0.7) { this.landed(); }
}

fn landed() {
    let b = this.ball;
    this.phase = "stick"; this.since = 0.0;
    this.held_on = if b.thing >= 0 { this.things[b.thing][0] } else { "" };
    this.lean = atan(b.nx, b.ny) * 57.2958; this.lean = lean_of(b);
    this.lean_from = this.roll_of(b.thing);
    sound("stick");
    this.splash(b, "hero", 7);
    if !this.keys && !this.pulled { this.aim = if b.nx > 0.7 { 35.0 } else if b.nx < -0.7 { -35.0 } else { 0.0 }; }
    // A lantern lights as soon as the goo holds on above its ledge
    for i in this.lamp + 1..this.parts.len() {
        if b.y > this.parts[i].y + 1.0 { this.lamp = i; sound("lamp"); this.at_view(5.0, this.parts[i].y + 2.2, "lit"); }
    }
    if this.trek.level > trek_last() { this.best = max(this.best, this.height()); }
    if this.lamp == this.parts.len() - 1 { this.topped(); }
}
fn lean_of(b) { let a = acos(limit(b.ny, -1.0, 1.0)) * 57.2958; if b.nx < 0.0 { -a } else { a } }
fn roll_of(thing) { if thing < 0 { return 0.0; } if !["gear", "arm"].contains(this.things[thing][0]) { return 0.0; } for c in course_now("tower", this.time) { if c.thing == thing { return c.roll; } } 0.0 }

fn oops(thorns) {
    this.falls += 1; this.phase = "back"; this.wait = 0.55; this.sling = (); this.think = (); this.way = [];
    sound("ouch"); shake(if thorns { 0.35 } else { 0.15 });
    this.splash(this.ball, "hero", 16);
    this.gone = [];
}
fn take_sparks(b) {
    for i in this.first..this.parts.len() {
        if this.parts[i].got { continue; }
        let at = spark_at(this.parts[i]);
        if at != () && distance(at[0], at[1], b.x, b.y) < 0.95 { this.parts[i].got = true; sound("spark"); this.splash(#{ x: at[0], y: at[1] }, "spark", 14); }
    }
}
fn sparks() { let n = 0; for i in this.first..this.parts.len() - 1 { if this.parts[i].got { n += 1; } } n }
fn spark_count() { this.parts.len() - 1 - this.first }
// How many flings still earn a star: what a careful climber takes, and a few more
fn most_flings() { let n = 0; for i in this.first..this.parts.len() - 1 { n += content("parts")[this.parts[i].name].par; } n }
// How high up the sky, in meters
fn height() { let start = this.parts[this.first].y; max((this.sky + this.ball.y - start - 1.0).to_int(), 0) }

fn topped() {
    let stars = 1 + if this.sparks() == this.spark_count() { 1 } else { 0 } + if this.flings <= this.most_flings() { 1 } else { 0 };
    this.won = stars;
    this.sling = (); this.way = []; this.think = ();
    let n = this.trek.level;
    this.trek_won(stars);
    if n > trek_last() {
        // The sky goes on from here, with no end to look at
        this.sky += this.parts[this.parts.len() - 1].y - this.parts[this.first].y;
        this.trek.level = n + 1;
        this.set_floor(n + 1, true);
        this.at_view(5.0, this.parts[this.lamp].y + 2.2, "cheer");
        this.version_note = this.time;
        return;
    }
    this.phase = "ring"; this.wait = 1.5;
    sound("bell");
    fireworks(["star", "hero", "spark", "good"], 0.5);
}
fn ended() {
    sound("win");
    this.trek.screen = "end";
    if this.trek.level == trek_last() { this.tell("end"); }
}

fn begin(n) {
    this.set_floor(n, false);
    if n > 1 && n <= trek_last() && n == trek_first(trek_page(n)) { this.tell("zone" + trek_page(n)); }
}

/* ---- A good way on, for the bulb and for the bot that proves each part ---- */
// It looks at flings from here and from where those lead, the most promising first, a few at a time in on_frame. `spark` is
// for one that takes the next spark along.

fn ask(spark) {
    if this.phase != "stick" { return; }
    let p = this.parts[this.lamp];
    let goal = this.parts[min(this.lamp + 1, this.parts.len() - 1)].y + 1.2;
    let at = if spark && !p.got { spark_at(p) } else { () };
    this.think = #{ open: [#{ ball: this.ball, t: this.time + 0.2, cost: 0.0, f: 0.0, first: (), got: at == () }], seen: #{}, goal: goal, floor: p.y - 2.5, spark: at, asked: 0, node: (), at: 0 };
}
fn think_on(many) {
    let think = this.think;
    let movers = this.movers();
    let ways = [0, -10, 10, -20, 20, -32, 32, -45, 45, -60, 60, -80, 80, 110, -110];
    for s in 0..many {
        if think.node == () || think.at >= ways.len() {
            // (Nothing found from here in so many looks: whoever asked is told so)
            if think.open.len() == 0 || think.asked > if think.spark == () { 45 } else { 90 } { this.think = (); this.failed = true; return; }
            let k = 0; for i in 1..think.open.len() { if think.open[i].f < think.open[k].f { k = i; } }
            think.node = think.open.remove(k); think.at = 0; think.asked += 1;
            if think.node.done == true {
                this.failed = false; this.think = ();
                this.aim = think.node.first[0]; this.power = think.node.first[1]; this.keys = true;
                this.way = roll_ahead(flung(this.ball, this.aim, this.power), "tower", this.time, 2.5, 0.07, movers).points;
                sound("idea");
                return;
            }
        }
        let a = ways[think.at]; think.at += 1;
        let ball = think.node.ball; let t = think.node.t;
        if a * ball.nx < -20.0 && abs(ball.nx) > 0.8 { continue; }
        for w in [0.25, 0.5, 0.75, 1.0] {
            let sent = flung(ball, a, w);
            if sent.vy < -7.0 { continue; }
            let r = roll_ahead(sent, "tower", t, 2.6, 0.06, movers);
            if !good_end(r, think) { continue; }
            let cost = think.node.cost + 1.0; let got = think.node.got;
            if !got { for q in r.points { if distance(q[0], q[1], think.spark[0], think.spark[1]) < 0.7 { got = true; break; } } }
            let key = "" + r.thing + " " + (r.x * 0.9).to_int() + " " + (r.y * 0.9).to_int() + got;
            if (think.seen[key] ?? 999.0) <= cost { continue; }
            // A hand is never quite steady, so a way that nearly goes wrong counts as longer
            for off in [[-3.5, -0.03, 0.0], [3.5, 0.04, 0.2]] {
                let near = roll_ahead(flung(ball, a + off[0], w + off[1]), "tower", t + off[2], 2.6, 0.06, movers);
                if !good_end(near, think) || near.y < r.y - 2.0 { cost += 1.2; }
            }
            if (think.seen[key] ?? 999.0) <= cost { continue; }
            think.seen[key] = cost;
            let done = got && r.y > think.goal && r.y > ball.y;
            think.open.push(#{ ball: r, t: t + r.took + 0.5, cost: cost, f: cost + max(think.goal - r.y, 0.0) * 0.3 + if got { 0.0 } else { 0.7 + distance(r.x, r.y, think.spark[0], think.spark[1]) * 0.1 }, first: think.node.first ?? [a * 1.0, w], got: got, done: done });
        }
    }
    this.think = think;
}
fn good_end(r, think) { r.rest && r.touch != "thorn" && r.y > think.floor && r.y < think.goal + 6.0 }

/* ---- A demo ---- */

// Looks for a way on that takes the spark along, shows it, and flings
fn demo_climb(seconds) {
    if this.phase != "stick" { this.auto.asked = 0; this.auto.rest = 0.0; this.auto.shot = (); return; }
    if this.think != () { return; }
    if this.auto.asked == () { this.auto.asked = 0; this.auto.rest = 0.0; }
    this.auto.rest += seconds;
    if this.auto.asked == 0 || (this.failed ?? false) && this.auto.asked < 2 {
        if this.since > 0.25 { this.failed = false; this.auto.asked += 1; this.auto.rest = 0.0; this.ask(this.auto.asked == 1); }
        return;
    }
    if this.failed ?? false { this.aim = if this.ball.nx > 0.7 { 35.0 } else if this.ball.nx < -0.7 { -35.0 } else { this.demo_side() }; this.power = 0.9; this.failed = false; return; }
    // The pull goes back and round to it, a little past and back, with the dots showing the way
    let quick = this.things[max(this.ball.thing, 0)][0] == "c";
    let long = if quick { 0.5 } else { 1.2 };
    if this.auto.shot == () { this.auto.shot = [this.aim, this.power]; this.auto.rest = 0.0; }
    let to = this.auto.shot; let t = this.auto.rest / long;
    this.aim = lined_up(to[0] * 0.4, to[0], if this.flings % 2 == 0 { 14.0 } else { -14.0 }, t);
    this.power = built_up(0.3, to[1], t); this.keys = true;
    this.way = roll_ahead(flung(this.ball, this.aim, this.power), "tower", this.time, 2.5, 0.07, this.movers()).points;
    if this.auto.rest > long + 0.15 { this.auto.shot = (); this.fling(); }
}
fn demo_side() { if this.ball.x < 5.0 { 25.0 } else { -25.0 } }

/* ---- Touch and keys ---- */

fn on_press(x, y) {
    if this.trek.screen != "play" || this.talking() || this.phase == "ring" { return false; }
    this.sling = [x, y]; this.pulled = false; this.way = []; "keep"
}
fn on_move(x, y) {
    if this.sling == () { return false; }
    let dx = this.sling[0] - x; let dy = y - this.sling[1];
    let far = distance(0, 0, dx, dy);
    if far > 0.32 { this.sling = [x + dx / far * 0.32, y - dy / far * 0.32]; }
    this.pulled = far > 0.035;
    if this.pulled { this.keys = false; this.aim = pull_aim(dx, dy); this.power = limit((far - 0.03) / 0.27, 0.05, 1.0); }
    "keep"
}
fn pull_aim(dx, dy) { let a = acos(limit(dy / max(distance(0, 0, dx, dy), 0.001), -1.0, 1.0)) * 57.2958; if dx < 0.0 { -a } else { a } }
fn on_release(x, y) {
    if this.sling == () { return false; }
    let sent = this.pulled;
    this.sling = (); this.pulled = false;
    if sent { this.fling(); }
    "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.trek.screen == "end" { return this.trek_key(key); }
    if this.trek.screen != "play" { return false; }
    if is_steering(key) { return true; }
    switch key {
        " " | "Enter" => { this.keys = true; this.fling(); return true; }
        "h" => { this.ask(false); return true; }
        "g" => { this.ask(true); return true; }
        "m" => { if !this.nearly_there() { this.open_trek(); } return true; }
        _ => {}
    }
    false
}
fn spots() {
    this.lay_out();
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.1, label: "Open the map" }, #{ id: "bulb", x: 0.85, y: 0.03, w: 0.12, h: 0.1, label: "Show a good way on" }]
}
// Whether it's in the air on its way to the last ledge, which the map shouldn't take away
fn nearly_there() {
    if this.phase != "air" { return false; }
    let r = roll_ahead(this.ball, "tower", this.time, 3.0, 0.06, this.movers());
    r.held != () && r.touch != "thorn" && r.y > this.parts[this.parts.len() - 1].y + 1.0
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.trek.screen == "play" && id == "map" && this.nearly_there() { return true; }
    if this.trek.screen == "play" && id == "bulb" { this.ask(this.way != []); return "keep"; }
    this.trek_spot(id)
}
fn score() { this.best }
fn status() { "" }
fn finished() { false }
fn share() {
    let n = this.trek.level;
    if n > trek_last() { return "I climbed " + counted(this.height(), "meter") + " into the sky in Sticky Climb"; }
    if this.trek.screen != "end" { return ""; }
    let line = ""; for i in 0..3 { line += if i < this.won { "⭐" } else { "▫️" }; }
    (if n == 0 { "Sticky Climb, " + date_of(this.trek.day).name } else { "Sticky Climb, floor " + n }) + "\n" + line + " in " + counted(this.flings, "fling")
}

/* ---- Drawing ---- */

fn at_view(x, y, what) {
    this.set_camera();
    let at = on_screen(x, y, 0.0);
    if at == () { return; }
    if what == "lit" { burst(at.x, limit(at.y, 0.2, 1.4), "spark", 14); }
    else { rise(counted(this.height(), "meter"), 0.5, 0.5, 0.1, "star"); fireworks(["star", "hero", "spark", "good"], 0.35); }
}
fn splash(b, color, n) { this.set_camera(); let at = on_screen(b.x, b.y, 0.0); if at != () { burst(at.x, at.y, color, n); } }
fn set_camera() { camera(5.0, this.cam + 1.2, 30.0, 5.0, this.cam, 0.0, 20.8); }

// Which land a part belongs to, by its name
fn land_of(name) { switch name.sub_string(0, 1) { "w" => 0, "i" => 1, "c" => 2, "b" => 3, _ => -1 } }

fn draw() {
    if this.on_map() { this.draw_map_scene(); if this.talking() { this.draw_talk(); } else { this.draw_trek(); } return; }
    this.lay_out();
    this.set_camera();
    this.draw_tower();
    this.draw_goo();
    this.draw_light();
    if this.trek.screen == "end" {
        let n = this.trek.level;
        let says = "" + this.sparks() + " of " + this.spark_count() + " sparks, " + counted(this.flings, "fling") + " (" + this.most_flings() + " for a star)";
        this.draw_trek_end(#{ title: if n == 0 { "Up in time!" } else { [if demo() { "Made it!" } else { "You made it!" }, "Well climbed!", "Top of the tower!"][this.won - 1] }, good: true, stars: this.won, goo: "hero", says: says });
        this.draw_talk();
        return;
    }
    this.draw_top();
    this.draw_talk();
}

fn draw_top() {
    let wild = this.trek.level > trek_last();
    for s in this.spots() {
        if s.id == "map" { rect(s.x, s.y, s.w, s.h, 0.035, paint("shade")); for i in 0..3 { rect(s.x + 0.03, s.y + 0.026 + i * 0.019, 0.06, 0.01, 0.005, paint("light")); } }
        if s.id == "bulb" { rect(s.x, s.y, s.w, s.h, 0.035, if this.think != () { "button" } else { paint("shade") }); glow(s.x + 0.02, s.y + 0.008, 0.08, 0.08, 0.03, fade("star", 0.4)); oval(s.x + 0.035, s.y + 0.014, 0.05, 0.05, "star"); rect(s.x + 0.046, s.y + 0.062, 0.028, 0.02, 0.006, "#c9d3ea"); }
    }
    let name = if wild { "" + this.height() + " m" } else { this.trek_name() };
    badge(name, 0.17, 0.037, 0.24);
    badge("star", "spark", "" + this.sparks() + "/" + this.spark_count(), 0.425, 0.037, 0.19);
    badge("bolt", "light", "" + this.flings + if wild { "" } else { "/" + this.most_flings() }, 0.63, 0.037, 0.2);
    if !this.talking() && this.think == () && this.way == [] && this.flings == 0 && this.phase == "stick" && this.sling == () && this.trek.level < 3 { hint("Pull back anywhere, and let go", 1.38); }
    if wild && this.version_note != () && this.time - this.version_note < 2.0 && this.trek.level > trek_last() + 1 { hint("Best so far: " + counted(this.best, "meter"), 1.38); }
}

fn draw_goo() {
    let b = this.ball;
    if this.phase == "back" { return; }
    let size = goo_size();
    let mood = "";
    let roll = 0.0;
    let nx = b.nx; let ny = b.ny;
    let power = if this.pulled { this.power } else { 0.0 };
    if this.phase == "stick" || this.phase == "ring" {
        roll = this.lean + this.roll_of(b.thing) - this.lean_from;
        nx = sin(roll * 0.0174533); ny = cos(roll * 0.0174533);
        mood = if this.phase == "ring" { "joy" } else if this.held_on == "s" || (b.thing >= 0 && b.thing < this.things.len() && this.things[b.thing][1] >= 0) { "worried" } else { "happy" };
    } else {
        // In the air it leans the way it flies
        roll = limit(b.vx * 3.0, -35.0, 35.0); nx = 0.0; ny = 1.0;
        mood = if b.vy > 3.0 { "joy" } else if b.vy < -9.0 { "surprised" } else { "happy" };
    }
    let look = sin(this.aim * 0.0174533);
    solid_goo(#{ name: "hero", x: b.x - nx * size * 0.5, y: b.y - ny * size * 0.5, z: 0.35, w: size * (1.12 + power * 0.28), h: size * (1.04 - power * 0.3), d: size, roll: roll, color: "hero", mood: mood, foot: if this.phase == "air" { 0 } else { 1 }, look_x: if this.phase == "stick" { look } else { limit(b.vx * 0.1, -1.0, 1.0) }, look_y: if this.phase == "stick" { -cos(this.aim * 0.0174533) * 0.8 } else { limit(-b.vy * 0.1, -1.0, 1.0) } });
    if this.phase != "stick" || this.talking() || this.trek.screen != "play" { return; }
    if this.way != [] {
        for i in 0..min(this.way.len(), 30) { let p = this.way[i]; let at = on_screen(p[0], p[1], 0.4); let s = 0.024; plain_oval(at.x - s / 2.0, at.y - s / 2.0, s, s, fade("star", 0.95)); }
        return;
    }
    if this.pulled || this.keys {
        // The start of the way, and an arm of goo that shows how hard
        let ahead = roll_ahead(flung(b, this.aim, this.power), "tower", this.time, 0.62, 0.07, this.movers()).points;
        for i in 0..ahead.len() { let p = ahead[i]; let at = on_screen(p[0], p[1], 0.4); let s = 0.03 - i * 0.0018; plain_oval(at.x - s / 2.0 - 0.004, at.y - s / 2.0 - 0.004, s + 0.008, s + 0.008, "#14204888"); plain_oval(at.x - s / 2.0, at.y - s / 2.0, s, s, "light"); }
        if this.keys { let at = on_screen(b.x, b.y - 1.0, 0.4); bar(this.power, limit(at.x - 0.09, 0.04, 0.78), at.y, 0.18, 0.03, "good"); }
    }
    if this.pulled && this.sling != () {
        let at = on_screen(b.x, b.y, 0.0); let r = this.aim * 0.0174533; let far = 0.05 + this.power * 0.13;
        tube([[at.x - sin(r) * 0.03, at.y + cos(r) * 0.03], [at.x - sin(r) * far, at.y + cos(r) * far]], 0.034 - this.power * 0.012, fade("hero", 0.75));
        plain_oval(at.x - sin(r) * far - 0.022, at.y + cos(r) * far - 0.022, 0.044, 0.044, "hero");
    }
}

/* ---- The tower ---- */

fn draw_tower() {
    let low = this.cam - 11.0; let high = this.cam + 11.0;
    let here = this.land_here();
    let zone = content("zones")[here];
    sky(mix(zone.out, "#2a3a8a", 0.55), zone.out);
    haze(mix(zone.deep, zone.out, 0.75), 50, 150);
    sunlight(-0.45, 0.62, 0.8, 1.05);
    this.draw_far(here);
    for i in 0..this.parts.len() {
        let p = this.parts[i];
        if p.y > high || p.y + p.h < low { continue; }
        let land = if p.name == "top" { this.land_at(i) } else { land_of(p.name) };
        let zone = content("zones")[land];
        let name = "part " + p.name + p.turned + land;
        if model(name) { build_part(p, land, zone); end_model(); }
        solid_model(name, #{ x: 0.0, y: p.y, z: 0.0 });
        this.draw_lantern(i, p);
        if !p.got { this.draw_spark(p); }
        if p.name == "top" && this.trek.level <= trek_last() { this.draw_bell(p); }
        this.draw_folk(p, land, i);
    }
    // Under the first part and over the last, the tower just goes on
    let first = this.parts[0]; let last = this.parts[this.parts.len() - 1];
    let land = this.land_at(0);
    if first.y > low { let name = "shaft " + land; if model(name) { build_empty(land, content("zones")[land]); end_model(); } solid_model(name, #{ x: 0.0, y: first.y - 14.0, z: 0.0 }); }
    if last.y + last.h < high { let land = this.land_at(this.parts.len() - 1); let name = "shaft " + land; if model(name) { build_empty(land, content("zones")[land]); end_model(); } solid_model(name, #{ x: 0.0, y: last.y + last.h, z: 0.0 }); }
    this.draw_moving(low, high);
}
fn land_at(i) { let p = this.parts[limit(i, 0, this.parts.len() - 2)]; land_of(p.name) }
fn land_here() { for i in 0..this.parts.len() { let p = this.parts[i]; if this.cam < p.y + p.h { return this.land_at(i); } } this.land_at(this.parts.len() - 1) }

// The walls beside the shaft and the wall behind it, `h` high
fn build_shaft(h, land, zone) {
    for x in [-5.0, 15.0] { solid_block(#{ x: x, y: h / 2.0, z: -0.3, w: 10.0, h: h, d: 2.4, color: mix(zone.stone, zone.deep, 0.25), look: "stone" }); }
    build_back(h, land, zone);
}
// The tower where nobody climbs, 14 high
fn build_empty(land, zone) {
    build_shaft(14, land, zone);
    for x in [0.5, 9.5] { solid_block(#{ x: x, y: 7.0, z: 0.0, w: 1.0, h: 14.0, d: 2.4, color: zone.stone, look: "stone" }); }
}
fn build_back(h, land, zone) {
    if land == 3 {
        // Up here it's open: thin columns with arches, and only sky behind them
        for x in [2.6, 7.4] { solid_can(#{ x: x, y: h / 2.0, z: -3.4, w: 0.55, h: h, color: mix(zone.stone, zone.deep, 0.35), look: "stone" }); }
        let y = 3.0;
        while y < h { solid_block(#{ x: 5.0, y: y, z: -3.5, w: 11.0, h: 0.4, d: 0.5, round: 0.1, color: mix(zone.stone, zone.deep, 0.45), look: "stone" }); for x in [2.6, 7.4] { solid_block(#{ x: x, y: y - 0.35, z: -3.4, w: 0.95, h: 0.35, d: 0.8, round: 0.1, color: zone.trim }); } y += 6.0; }
        return;
    }
    // Two tall windows let the day in, with a wall around them
    let color = mix(zone.stone, zone.deep, 0.62);
    let back = -3.6;
    let y = 0.0; let k = 0;
    while y < h {
        let tall = min(h - y, 7.0);
        let left = [2.9, 5.6, 4.0][(k + h) % 3]; k += 1;
        if tall < 6.5 { solid_block(#{ x: 5.0, y: y + tall / 2.0, z: back, w: 11.0, h: tall, d: 1.0, color: color, look: "stone" }); break; }
        solid_block(#{ x: 5.0, y: y + 1.3, z: back, w: 11.0, h: 2.6, d: 1.0, color: color, look: "stone" });
        solid_block(#{ x: 5.0, y: y + 6.3, z: back, w: 11.0, h: 1.4, d: 1.0, color: color, look: "stone" });
        solid_block(#{ x: (left - 0.5) / 2.0, y: y + 4.1, z: back, w: left + 0.5, h: 3.0, d: 1.0, color: color, look: "stone" });
        solid_block(#{ x: (left + 1.9 + 10.5) / 2.0, y: y + 4.1, z: back, w: 10.5 - left - 1.9, h: 3.0, d: 1.0, color: color, look: "stone" });
        // Its frame and bars
        for x in [left, left + 1.9] { solid_block(#{ x: x, y: y + 4.1, z: back + 0.45, w: 0.24, h: 3.2, d: 0.4, round: 0.08, color: zone.stone }); }
        solid_block(#{ x: left + 0.95, y: y + 2.6, z: back + 0.6, w: 2.5, h: 0.26, d: 0.7, round: 0.08, color: zone.stone });
        solid_block(#{ x: left + 0.95, y: y + 5.68, z: back + 0.5, w: 2.4, h: 0.26, d: 0.5, round: 0.08, color: zone.stone });
        solid_block(#{ x: left + 0.95, y: y + 4.1, z: back - 0.1, w: 0.1, h: 3.0, d: 0.1, color: zone.deep });
        solid_block(#{ x: left + 0.95, y: y + 4.3, z: back - 0.1, w: 1.9, h: 0.1, d: 0.1, color: zone.deep });
        y += 7.0;
    }
}

fn build_part(p, land, zone) {
    build_shaft(p.h, land, zone);
    if p.name == "top" {
        for x in [0.5, 9.5] { solid_block(#{ x: x, y: p.h / 2.0, z: 0.0, w: 1.0, h: p.h, d: 2.4, color: zone.stone, look: "stone" }); }
        build_ledge(3.0, 0.0, 4.0, 1.0, land, zone);
        return;
    }
    let rows = rows_of(p);
    let n = 0;
    for letter in ["#", "m", "g", "t", "i", "s", "b"] {
        for b in big_boxes(rows, letter) {
            let x = b[0] * 1.0; let y = p.h - b[1] - b[3] * 1.0; let w = b[2] * 1.0; let h = b[3] * 1.0; n += 1;
            let wall = b[0] == 0 || b[0] == 9;
            let mid = x + w / 2.0; let up = y + h / 2.0;
            switch letter {
                "#" => { if wall && w < 1.5 { solid_block(#{ x: mid, y: up, z: 0.0, w: 1.0, h: h, d: 2.4, color: zone.stone, look: "stone" }); if land == 0 { build_moss(x, y, h, wall, n); } } else { build_ledge(x, y, w, h, land, zone); } }
                "m" => {
                    solid_block(#{ x: mid, y: up, z: 0.0, w: 1.0, h: h, d: 2.4, round: 0.05, color: "metal" });
                    let side = if x < 5.0 { x + 0.98 } else { x + 0.02 };
                    let at = 0.5; while at < h { solid_block(#{ x: side, y: y + at, z: 0.0, w: 0.1, h: 0.16, d: 2.5, round: 0.04, color: "brass" }); solid_ball(#{ x: mid, y: y + at + 0.5, z: 1.2, size: 0.18, color: "brass" }); at += 1.0; }
                }
                "g" => {
                    // A wall of panes in a frame, warm with the evening behind them
                    solid_block(#{ x: mid, y: up, z: -0.1, w: 0.96, h: h, d: 2.1, color: "glass", look: "jelly" });
                    let at = 0.0; while at <= h { solid_block(#{ x: mid, y: y + min(at, h - 0.05), z: 0.0, w: 1.06, h: 0.14, d: 2.44, round: 0.05, color: zone.trim }); at += 2.0; }
                    solid_block(#{ x: mid, y: up, z: 1.05, w: 0.12, h: h, d: 0.2, color: zone.trim });
                }
                "i" => {
                    solid_block(#{ x: mid, y: up, z: 0.0, w: w, h: h, d: 2.3, round: 0.12, color: "ice", look: "jelly" });
                    // Streaks of light in it, and icicles under it
                    for k in 0..max((h / 1.6).to_int(), 1) { solid_block(#{ x: mid + (luck(n * 7 + k) - 0.5) * w * 0.4, y: y + 0.6 + k * 1.6, z: 1.16, w: 0.09, h: min(0.8, h * 0.6), d: 0.04, round: 0.02, roll: 24, color: "#f4fdff" }); }
                    if !wall { for k in 0..(w * 2.0).to_int() { let long = 0.25 + luck(n * 3 + k) * 0.35; solid_can(#{ x: x + 0.25 + k * 0.5, y: y - long / 2.0 + 0.05, z: 0.6, w: 0.22, h: long, top: 1.0, tilt: 180, color: "#d8f5ff" }); } }
                }
                "s" => {
                    solid_block(#{ x: mid, y: up, z: 0.0, w: w * 0.96, h: h, d: 2.2, round: 0.2, color: "snow" });
                    let edge = if x < 5.0 { x + w - 0.12 } else { x + 0.12 };
                    if wall { let at = 0.4; while at < h { solid_ball(#{ x: edge, y: y + at, z: 0.6 - luck(n + (at * 10.0).to_int()) * 0.8, w: 0.55, h: 1.0, d: 1.0, color: "snow" }); at += 0.7; } }
                    else { for k in 0..(w * 1.5).to_int() + 1 { solid_ball(#{ x: x + 0.3 + k * 0.62, y: y + h - 0.12, z: 0.5, w: 0.8, h: 0.4, d: 1.2, color: "snow" }); } }
                }
                "t" => build_thorns(x, y, w, h, wall, n, zone),
                "b" => { for k in 0..w.to_int() { let at = x + 0.5 + k; solid_can(#{ x: at, y: y + 0.3, z: 0.0, w: 0.5, h: 0.6, color: "#fff0e2" }); solid_ball(#{ x: at, y: y + 0.66, z: 0.1, w: 1.06, h: 0.72, d: 1.5, color: "spring" }); for q in [[-0.24, 0.6], [0.2, 0.72], [0.02, 0.4]] { solid_ball(#{ x: at + q[0], y: y + 0.7 + q[1] * 0.3, z: 0.62, size: 0.16, color: "#ffffff" }); } } }
                _ => {}
            }
        }
    }
}
// A ledge to stand on, with what lies on it in each land
fn build_ledge(x, y, w, h, land, zone) {
    let mid = x + w / 2.0;
    solid_block(#{ x: mid, y: y + h / 2.0, z: 0.0, w: w, h: h, d: 2.3, round: 0.1, color: mix(zone.stone, "#ffffff", 0.16), look: "stone" });
    switch land {
        0 => { solid_block(#{ x: mid, y: y + h - 0.1, z: 0.0, w: w + 0.06, h: 0.24, d: 2.36, round: 0.1, color: zone.trim, look: "grass" }); for k in 0..w.to_int() { let long = 0.3 + luck((x * 7.0).to_int() + k * 5) * 0.6; solid_stalk(#{ x: x + 0.3 + k, y: y + h - 0.1 - long, z: 1.2, w: 0.08, h: long, top: 0.5, color: "#3f8a5a" }); } }
        1 => { solid_block(#{ x: mid, y: y + h - 0.06, z: 0.0, w: w + 0.08, h: 0.26, d: 2.4, round: 0.13, color: zone.trim }); for k in 0..w.to_int() { solid_ball(#{ x: x + 0.4 + k, y: y + h - 0.16, z: 1.1, w: 0.5, h: 0.3 + luck(k + (x * 3.0).to_int()) * 0.3, d: 0.3, color: zone.trim }); } }
        2 => { solid_block(#{ x: mid, y: y + h - 0.08, z: 0.0, w: w + 0.08, h: 0.2, d: 2.44, round: 0.06, color: "brass" }); for k in 0..w.to_int() { solid_ball(#{ x: x + 0.5 + k, y: y + h * 0.42, z: 1.14, size: 0.2, color: "brass" }); } }
        _ => { solid_block(#{ x: mid, y: y + h - 0.08, z: 0.0, w: w + 0.12, h: 0.2, d: 2.46, round: 0.08, color: zone.trim }); }
    }
}
fn build_moss(x, y, h, wall, n) {
    let edge = if x < 5.0 { x + 0.98 } else { x + 0.02 };
    for k in 0..(h / 2.2).to_int() { let r = luck(n * 13 + k * 7); solid_ball(#{ x: edge, y: y + 0.8 + k * 2.2 + r, z: 0.9, w: 0.24, h: 0.7 + r * 0.6, d: 0.8, color: "#4f9a62", look: "grass" }); }
}
fn build_thorns(x, y, w, h, wall, n, zone) {
    let inside = if x < 5.0 { 1.0 } else { -1.0 };
    if wall { solid_block(#{ x: x + 0.5 - inside * 0.12, y: y + h / 2.0, z: 0.0, w: 0.76, h: h, d: 2.4, color: mix(zone.stone, "thorn", 0.35), look: "stone" }); }
    else { solid_block(#{ x: x + w / 2.0, y: y + h / 2.0, z: 0.0, w: w - 0.3, h: h - 0.3, d: 1.5, round: 0.2, color: "#5a2048" }); }
    // Stems that wind about, with spikes that catch the light
    if wall {
        let at = 0.0; let k = 0;
        while at < h {
            let z = 0.3 + sin(k * 1.7) * 0.6;
            solid_ball(#{ x: x + 0.5 + inside * 0.32, y: y + at + 0.35, z: z, w: 0.44, h: 0.9, d: 0.5, roll: sin(k * 2.1) * 30.0, color: "thorn" });
            for q in [-1, 1] { solid_can(#{ x: x + 0.5 + inside * 0.56, y: y + at + 0.35 + q * 0.17, z: z + 0.2 + q * 0.22, w: 0.26, h: 0.5, top: 0, roll: inside * (90 - q * 22), color: "#ff8fb8" }); }
            at += 0.62; k += 1;
        }
        return;
    }
    for i in 0..w.to_int() { for q in 0..4 {
        let a = q * 90.0 + 0.0; let r = a * 0.0174533;
        solid_can(#{ x: x + 0.5 + i + sin(r) * 0.42, y: y + h / 2.0 + cos(r) * (h / 2.0 - 0.08), z: 0.35 + (q % 2) * 0.3, w: 0.32, h: 0.46, top: 0, roll: a, color: "#ff8fb8" });
        solid_can(#{ x: x + 0.5 + i + sin(r + 0.8) * 0.36, y: y + h / 2.0 + cos(r + 0.8) * (h / 2.0 - 0.16), z: 0.7, w: 0.26, h: 0.4, top: 0, roll: a + 46.0, color: "#e0608f" });
    } }
}

// Past the windows: hills, a sun, and clouds that drift, further off than anything in the tower
fn draw_far(land) {
    let y = this.cam;
    solid_ball(#{ x: 9.5 - wave(0.05, 0.0), y: y + 5.0, z: -46.0, size: 5.0, color: "#fff3c0", look: "glow" });
    for i in 0..5 {
        let x = -14.0 + ((i * 9.7 + this.time * (0.35 + i * 0.06)) % 42.0); let up = y - 6.0 + (i * 5.3) % 15.0;
        for k in 0..3 { solid_ball(#{ x: x + k * 1.9 - 1.9, y: up + (k % 2) * 0.6, z: -34.0 - i, w: 3.4 - abs(k - 1) * 0.8, h: 1.7, d: 1.5, color: "#ffffff" }); }
    }
}

fn draw_lantern(i, p) {
    let lit = i <= this.lamp;
    let x = 3.55; let y = p.y + 1.0;
    let sway = wave(1.1, i * 1.3) * 5.0;
    solid_can(#{ x: x, y: y + 0.75, z: -0.55, w: 0.13, h: 1.5, color: "metal" });
    solid_can(#{ x: x + 0.28, y: y + 1.46, z: -0.55, w: 0.1, h: 0.66, roll: 90, color: "metal" });
    solid_can(#{ x: x + 0.52, y: y + 1.3, z: -0.55, w: 0.42, h: 0.16, top: 0.3, roll: sway, color: "brass" });
    solid_ball(#{ x: x + 0.52, y: y + 1.03, z: -0.55, w: 0.38, h: 0.44, d: 0.38, color: if lit { "#ffd86a" } else { "#56608a" }, look: if lit { "glow" } else { "plain" } });
}
// The light of the lanterns, and dust that drifts through it
fn draw_light() {
    for i in 0..min(this.lamp + 1, this.parts.len()) {
        let y = this.parts[i].y + 2.0;
        if abs(y - this.cam) > 9.5 { continue; }
        let at = on_screen(4.07, y, -0.5); let r = 0.17 + wave(1.7, i) * 0.012;
        glow(at.x - r, at.y - r, r * 2.0, r * 2.0, r, fade("star", 0.11));
    }
    for i in 0..9 {
        let y = this.cam - 7.5 + (luck(i * 3) * 15.0 + this.time * (0.12 + luck(i) * 0.2)) % 15.0; let x = 1.5 + luck(i * 7 + 1) * 7.0 + sin(this.time * 0.4 + i) * 0.5;
        let at = on_screen(x, y, 0.8); let s = 0.006 + luck(i * 5) * 0.006;
        plain_oval(at.x, at.y, s, s, "#fff6d055");
    }
}
fn draw_spark(p) {
    let at = spark_at(p); let bob = wave(1.6, p.y) * 0.09;
    solid_star(#{ x: at[0], y: at[1] + bob, z: 0.2, size: 0.78, d: 0.26, roll: wave(0.9, p.y + 1.0) * 14.0, color: "spark", look: "glow" });
}
fn draw_bell(p) {
    let ring = if this.phase == "ring" || this.trek.screen == "end" { sin(this.time * 9.0) * 22.0 * if this.phase == "ring" { min(this.wait, 1.0) } else { 0.25 } } else { wave(0.7, 0.0) * 2.5 };
    let r = ring * 0.0174533; let hang = p.y + 6.4;
    solid_block(#{ x: 5.0, y: hang + 0.1, z: -0.8, w: 9.0, h: 0.4, d: 0.5, round: 0.1, color: "metal" });
    if new_shape("bell", 1) { shape("bell", 1, #{ parts: [#{ y: 2.3, w: 1.3, h: 1.1, d: 1.3, color: "brass" }, #{ form: "can", y: 1.35, w: 1.95, h: 1.7, top: 0.62, color: "brass", soft: 0.35 }, #{ form: "can", y: 0.42, w: 2.75, h: 0.7, top: 0.72, color: "#f0b850", soft: 0.3 }, #{ form: "can", y: 0.12, w: 2.8, h: 0.24, round: 0.1, color: "#ffd88a", soft: 0.1 }, #{ form: "ring", y: 2.95, w: 0.5, h: 0.2, d: 0.5, tilt: 90, color: "brass", soft: 0.05 }] }); }
    solid_shape("bell", #{ x: 5.0 - sin(r) * 3.05, y: hang - cos(r) * 3.05, z: -0.8, size: 1.0, roll: ring });
    solid_ball(#{ x: 5.0 - sin(r * 1.5) * 3.0, y: hang - cos(r * 1.5) * 3.0, z: -0.8, size: 0.46, color: "metal" });
    solid_goo(#{ name: "clapper", x: 6.4, y: p.y + 1.0, z: -0.4, size: 0.95, color: "star", turn: -20, mood: if this.phase == "ring" || this.trek.screen == "end" { "joy" } else { "worried" }, wears: ["scarf"] });
}
// Somebody lives in each part, and looks on
fn draw_folk(p, land, i) {
    if p.name == "top" { return; }
    let k = (p.y * 3.0).to_int() + i;
    let near = limit((this.ball.x - 5.0) * 0.2, -1.0, 1.0);
    let y = p.y + [2.73, 2.73, 9.73][k % 3]; if land == 3 { y = p.y + 3.2; }
    let x = if land == 3 { [2.6, 7.4][k % 2] } else { 0.0 };
    // (In the first window, or on a beam where it's open)
    if land != 3 { let at = [2.9, 5.6, 4.0]; let row = if p.h >= 14 && k % 3 == 2 { 1 } else { 0 }; x = at[(row + p.h) % 3] + 0.95; y = p.y + row * 7.0 + 2.73; }
    let look = [#{ color: "#4fc58a", eyes: "one", wears: ["sprout"] }, #{ color: "#c8ecff", eyes: "slits", wears: ["beanie"] }, #{ color: "#ff9a4a", eyes: "round", wears: ["helmet"] }, #{ color: "#ff9ec4", eyes: "round", wears: ["wings"] }][land];
    let cheer = this.phase == "back";
    solid_goo(#{ name: "folk " + p.y, x: x, y: y + abs(wave(1.4, k)) * 0.06, z: -3.1, size: 1.05, color: look.color, eyes: look.eyes, wears: look.wears, look_x: near, look_y: limit((y - this.ball.y) * 0.2, -1.0, 1.0), mood: if cheer { "surprised" } else if abs(this.ball.y - y) < 5.0 { "joy" } else { "happy" } });
}

// What moves or can go away
fn draw_moving(low, high) {
    let away = #{}; for g in this.gone { away["" + g[0]] = [g[1], g[2]]; }
    let me = this.ball.thing; let on = this.phase == "stick";
    for c in course_now("tower", this.time) {
        let t = this.things[c.thing];
        if c.y < low || c.y > high { continue; }
        switch t[0] {
            "slide" => {
                let w = this.wide_of(c.thing);
                solid_block(#{ x: c.x, y: c.y, z: 0.0, w: w, h: 0.7, d: 2.1, round: 0.14, color: "#7f94c4" });
                solid_block(#{ x: c.x, y: c.y + 0.26, z: 0.0, w: w + 0.06, h: 0.2, d: 2.2, round: 0.08, color: "brass" });
                for s in [-1, 1] { solid_can(#{ x: c.x + s * w * 0.3, y: c.y - 0.1, z: 1.08, w: 0.42, h: 0.14, tilt: 90, sides: 6, color: "brass" }); }
            }
            "gear" => {
                let w = this.wide_of(c.thing); let teeth = (w * 4.0).to_int();
                let name = "gear " + w;
                if model(name) {
                    solid_can(#{ w: w * 0.94, h: 1.4, tilt: 90, color: "brass" }); solid_can(#{ z: 0.72, w: w * 0.66, h: 0.12, tilt: 90, color: "#a8702a" });
                    solid_can(#{ z: 0.8, w: w * 0.3, h: 0.3, tilt: 90, color: "metal" });
                    for k in 0..teeth { let a = k * 360.0 / teeth; let r = a * 0.0174533; solid_block(#{ x: sin(r) * w * 0.49, y: cos(r) * w * 0.49, w: 0.26, h: 0.26, d: 1.2, round: 0.05, roll: a, color: "#f0b850" }); }
                    for k in 0..5 { let r = k * 1.2566; solid_can(#{ x: sin(r) * w * 0.24, y: cos(r) * w * 0.24, z: 0.79, w: w * 0.13, h: 0.06, tilt: 90, color: "#ffd88a" }); }
                    end_model();
                }
                solid_model(name, #{ x: c.x, y: c.y, z: 0.0, roll: c.roll });
            }
            "arm" => {
                let w = this.wide_of(c.thing); let name = "arm " + w;
                if model(name) {
                    solid_block(#{ w: w, h: 0.6, d: 1.5, round: 0.16, color: "#7f94c4" }); solid_block(#{ z: 0.76, w: w * 0.9, h: 0.2, d: 0.08, color: "brass" });
                    solid_can(#{ z: 0.1, w: 1.0, h: 1.9, tilt: 90, color: "brass" });
                    for s in [-1, 1] { solid_can(#{ x: s * (w / 2.0 - 0.4), z: 0.82, w: 0.34, h: 0.12, tilt: 90, sides: 6, color: "brass" }); }
                    end_model();
                }
                solid_model(name, #{ x: c.x, y: c.y, z: 0.0, roll: c.roll });
            }
            _ => {
                // A cracked block or a balloon, which shakes when it's about to go
                let gone = away["" + t[1]]; let at = this.place_of_thing(c.thing);
                let size = 1.0;
                if gone != () { let left = gone[0] - this.time; if left > 0.4 { if t[0] == "c" && this.time - gone[1] < 0.8 { let f = this.time - gone[1]; at[1] -= f * f * 9.0; } else { continue; } } else { size = 1.0 - left / 0.4; } }
                let shake = if on && me == c.thing { sin(this.time * 46.0) * 0.045 * min(this.since / 1.2, 1.0) } else { 0.0 };
                if t[0] == "balloon" {
                    let puff = if on && me == c.thing { 1.0 + this.since * 0.16 } else { 1.0 };
                    let bob = wave(0.9, at[1]) * 0.05;
                    solid_ball(#{ x: at[0] + shake, y: at[1] + bob, z: 0.0, w: 1.3 * size * puff, h: 1.42 * size * puff, d: 1.3 * size * puff, color: fade(["balloon", "#ffb84a", "#5fd0a8", "#8f8bff"][t[1] % 4], 0.92), look: "jelly" });
                    solid_can(#{ x: at[0], y: at[1] - 0.76 + bob, z: 0.0, w: 0.26, h: 0.18, top: 0.3, color: "light" });
                    solid_stalk(#{ x: at[0], y: at[1] - 2.3, z: 0.0, w: 0.05, h: 1.5, top: 0.8, lean_x: wave(0.7, at[0]) * 0.2, color: "light" });
                } else {
                    let w = at[2];
                    solid_block(#{ x: at[0] + shake, y: at[1], z: 0.0, w: (w - 0.08) * size, h: 0.92 * size, d: 2.0 * size, round: 0.12, color: "crumb" });
                    for k in 0..(w * 2.0).to_int() { let a = luck(t[1] * 11 + k); solid_block(#{ x: at[0] + shake + (k + 0.5) * 0.5 - w / 2.0, y: at[1] + (a - 0.5) * 0.4, z: 1.0 * size, w: 0.07, h: 0.5 * size, d: 0.03, roll: (a - 0.5) * 110.0, color: "#6b569a" }); }
                }
            }
        }
    }
    // Wind, as streaks that run along with it
    for w in this.winds {
        if w.y + w.h / 2.0 < low || w.y - w.h / 2.0 > high { continue; }
        let up = abs(w.push[1]) > abs(w.push[0]); let long = if up { w.h } else { w.w }; let wide = if up { w.w } else { w.h };
        for k in 0..8 {
            let far = (luck(k * 5 + 3) * long + this.time * (4.0 + luck(k) * 2.0)) % long; let off = (luck(k * 9 + 1) - 0.5) * wide * 0.85;
            let part = far / long; let show = min(part, 1.0 - part) * 1.6;
            if up { solid_ball(#{ x: w.x + off, y: w.y - long / 2.0 + far, z: 0.5, w: 0.09, h: 1.3, d: 0.09, color: fade("#ffffff", min(show, 0.6)) }); }
            else { let way = if w.push[0] < 0.0 { -1.0 } else { 1.0 }; solid_ball(#{ x: w.x + way * (far - long / 2.0), y: w.y + off, z: 0.5, w: 1.3, h: 0.09, d: 0.09, color: fade("#ffffff", min(show, 0.6)) }); }
        }
    }
}
// A block's own place and width, which the course only tells for what moves by the time
fn wide_of(thing) { this.things[thing][4] }
fn place_of_thing(thing) { let t = this.things[thing]; [t[2], t[3], t[4]] }

// Behind the map: the tower from outside, in the land of the page that's open
fn draw_map_scene() {
    let land = this.trek.page; let zone = content("zones")[land];
    camera(5.0, 8.0, 30.0, 5.0, 7.0, 0.0, 20.8);
    sky(mix(zone.out, "#2a3a8a", 0.55), zone.out);
    haze(mix(zone.deep, zone.out, 0.75), 50, 150);
    this.cam = 7.0; this.draw_far(land);
    let name = "shaft " + land; if model(name) { build_empty(land, zone); end_model(); }
    for i in 0..3 { solid_model(name, #{ x: 0.0, y: i * 14.0 - 14.0, z: 0.0 }); }
}
