// Goo Hoops. A show is a list of things in `content.shows`, with X to the right, Y up, and the way ahead below 0 in Z:
//   hoop x y z radius tilt (0 upright, 90 flat as a basket) and, for one that moves, right up away every start
//        (away is always 0: finding a toss counts on each hoop keeping its distance)
//   wall x y z wide high deep, and the same for one that moves      big x z size right away every start (Gus, out for a walk)
//   post x z high       sail x y z long turn (degrees a second)     wind x y z wide high deep right up away
// A toss is a yaw in radians (0 straight ahead, and it grows to the right), a power from 0 to 1, and a spin, which bends its
// way to the right above 0. It sets off a little to the other side, so it comes back to where it was aimed.

fn theme() { #{ button: "button", good: "good", star: "star", path: "path", shade: "#3a1a4ad0" } }
fn journey() {
    let names = []; for s in content("shows") { names.push(s.name); }
    #{ pages: content("venues"), each: 6, names: names, called: "Show", wild: "Encore", more: "Encore!", low: 0.13 }
}
fn from_x() { 0.0 }
fn stool() { 1.42 }
fn goo_size() { 0.86 }
fn duel_tosses() { 6 }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0,
        time: 0.0, phase: "aim", hoops: [], things: [], lit: [], tosses: 0, ball: #{}, yaw: 0.0, power: 0.5, spin: 0.0, keys: false, swipe: (), air: 0.0, down: 0.0, wait: 0.0, through: 0,
        think: (), tip: (), won: 0, version: 0, land: 0, players: 1, turn: 1, points: [0, 0], left: [0, 0], who: 0, cheer: 0.0, quip: "", quip_left: 0.0, over: false
    };
    game.trek.screen = "map";
    game.set_show(content("shows")[0], 0);
    game.tell("start");
    game
}

/* ---- Shows ---- */

fn set_show(show, land) {
    this.hoops = []; this.things = []; this.lit = [];
    for t in show.things { if t[0] == "hoop" { this.hoops.push(t); this.lit.push(0); } else { this.things.push(t); } }
    this.land = land; this.version += 1; this.time = 0.0; this.tosses = 0; this.think = (); this.tip = (); this.won = 0; this.cheer = 0.0;
    this.ready(); this.lay_out();
}
fn ready() { this.phase = "aim"; this.ball = new_ball(); this.swipe = (); this.through = 0; if !this.keys { this.yaw = 0.0; this.power = 0.5; } this.spin = 0.0; }
fn new_ball() { #{ x: from_x(), y: stool(), z: 0.0, vx: 0.0, vy: 0.0, vz: 0.0, size: goo_size(), hit: 0.0, touch: "", thing: -1, held: (), on: false, rest: false, curve: 0.0 } }
fn begin(n) {
    this.players = 1; this.keys = false;
    let show = if n == 0 { made_show("days", today()) } else if n > trek_last() { made_show("encores", n - trek_last() - 1) } else { make_level(n) };
    this.set_show(show, show.land ?? trek_page(n));
    if n > 1 && n <= trek_last() && n == trek_first(trek_page(n)) { this.tell("page" + trek_page(n)); }
}
// Made shows have seeds in `content` that work at the first try, so nobody waits for one, and after the last they come around
// again. The test file's `find_seeds` finds them again after a change to `make` or to how a goo flies
fn made_show(list, i) { let seeds = content(list); let k = i % seeds.len(); make_level(if list == "days" { 8 } else { trek_last() + 1 + k }, seeds[k]) }
fn begin_duel() {
    let page = this.trek.page;
    this.players = 2; this.turn = 1; this.points = [0, 0]; this.left = [duel_tosses(), duel_tosses()]; this.over = false; this.quip = "";
    this.set_show(content("duels")[page], page);
    this.trek.screen = "play";
}
fn lay_out() { if new_course("show", this.version) { course("show", this.version, course_of(this.hoops, this.things)); } }

fn part(t, i) { if t.len() > i { t[i] * 1.0 } else { 0.0 } }
// Where the middle of a hoop is at a time
fn hoop_at(h, time) {
    if h.len() < 11 { return [h[1] * 1.0, h[2] * 1.0, h[3] * 1.0]; }
    let k = 0.5 - 0.5 * cos((time / h[9] + h[10]) * 6.283185);
    [h[1] + h[6] * k, h[2] + h[7] * k, h[3] + h[8] * k]
}
fn course_of(hoops, things) {
    let solids = [#{ x: 0.0, y: -1.0, z: -12.0, w: 60.0, h: 2.0, d: 60.0, kind: "ground" }]; let winds = [];
    for h in hoops {
        let r = h[4] * 1.0; let tilt = h[5] * 0.0174533;
        for k in 0..14 {
            let a = k * 0.448799;
            let s = #{ form: "ball", x: h[1] + sin(a) * r, y: h[2] + cos(a) * cos(tilt) * r, z: h[3] - cos(a) * sin(tilt) * r, w: 0.2, kind: "rim" };
            if h.len() > 10 { s.slide = [h[6] * 1.0, h[7] * 1.0, h[8] * 1.0]; s.every = h[9]; s.start = h[10]; }
            solids.push(s);
        }
    }
    for t in things {
        switch t[0] {
            "wall" => { let s = #{ x: t[1], y: t[2], z: t[3], w: t[4], h: t[5], d: t[6], kind: "wall" }; if t.len() > 11 { s.slide = [t[7] * 1.0, t[8] * 1.0, t[9] * 1.0]; s.every = t[10]; s.start = t[11]; } solids.push(s); }
            "big" => solids.push(#{ form: "ball", x: t[1], y: t[3] * 0.46, z: t[2], w: t[3], slide: [t[4] * 1.0, 0.0, t[5] * 1.0], every: t[6], start: t[7], kind: "soft" }),
            "post" => solids.push(#{ form: "can", x: t[1], y: t[3] / 2.0, z: t[2], w: 0.5, h: t[3], kind: "wall" }),
            "sail" => solids.push(#{ x: t[1], y: t[2], z: t[3], w: t[4], h: 0.7, d: 0.3, whirl: t[5], kind: "wall" }),
            "wind" => winds.push(#{ x: t[1], y: t[2], z: t[3], w: t[4], h: t[5], d: t[6], push: [t[7] * 1.0, t[8] * 1.0, t[9] * 1.0] }),
            _ => {}
        }
    }
    #{ pull: 14, solids: solids, winds: winds, kinds: #{ ground: #{ slow: 5.0, bounce: 0.55 }, rim: #{ bounce: 0.45 }, wall: #{ bounce: 0.35 }, soft: #{ bounce: 0.95 } } }
}
// Whether a goo that goes from one place to another in a moment goes through a hoop on the way: from the front, or from above
fn passes(h, a, b, time) {
    let c = hoop_at(h, time); let tilt = h[5] * 0.0174533; let ny = sin(tilt); let nz = cos(tilt);
    let da = (a[1] - c[1]) * ny + (a[2] - c[2]) * nz;
    if da <= 0.0 || da > 3.0 { return false; }
    let db = (b[1] - c[1]) * ny + (b[2] - c[2]) * nz;
    if db > 0.0 { return false; }
    let k = da / (da - db);
    let x = a[0] + (b[0] - a[0]) * k - c[0]; let y = a[1] + (b[1] - a[1]) * k - c[1]; let z = a[2] + (b[2] - a[2]) * k - c[2];
    sqrt(x * x + y * y + z * z) < h[4] - 0.12
}

/* ---- Tosses ---- */

fn speed_of(power) { 7.0 + 10.5 * power }
fn sent(yaw, power, spin) {
    let v = speed_of(power); let up = v * 0.8387; let on = v * 0.5446;
    let side = -spin * up / 14.0;
    let b = new_ball();
    b.vx = sin(yaw) * on + cos(yaw) * side; b.vz = -cos(yaw) * on + sin(yaw) * side; b.vy = up; b.curve = spin * 1.0;
    b
}
fn toss() {
    if this.phase != "aim" { return; }
    this.ball = sent(this.yaw, this.power, this.spin);
    this.phase = "fly"; this.air = 0.0; this.down = 0.0; this.through = 0; this.tosses += 1; this.swipe = (); this.tip = (); this.think = ();
    if this.players == 2 { this.left[this.turn - 1] -= 1; }
    sound("toss");
}
fn hoop_worth(h) { if h[3] < -13.0 { 3 } else if h[3] < -10.0 { 2 } else { 1 } }
fn hoops_lit() { let n = 0; for l in this.lit { if l > 0 { n += 1; } } n }
fn few() { this.hoops.len() + 1 }
fn some() { this.hoops.len() * 2 + 2 }

fn on_frame(seconds) {
    if demo() { this.demo_on(min(seconds, 0.05)); }
    this.cheer = max(this.cheer - seconds, 0.0);
    if this.trek.screen != "play" { this.time += seconds; return true; }
    this.lay_out();
    if this.talk_frame(seconds) { this.time += seconds; return true; }
    let step = min(seconds, 0.05);
    this.time += step;
    switch this.phase {
        "aim" => this.aim_on(step),
        "fly" => this.fly_on(step),
        "next" => { this.wait -= step; if this.wait <= 0.0 { this.ready(); } }
        "bow" => { this.wait -= step; if this.wait <= 0.0 { this.ended(); } }
        _ => {}
    }
    true
}
fn is_held(key) { held(key) || (this.players == 2 && held("2:" + key)) }
fn aim_on(step) {
    let turn = 0.0; let more = 0.0; let spin = 0.0;
    if this.is_held("ArrowLeft") || held("a") { turn -= 1.0; } if this.is_held("ArrowRight") || held("d") { turn += 1.0; }
    if this.is_held("ArrowUp") || held("w") { more += 1.0; } if this.is_held("ArrowDown") || held("s") { more -= 1.0; }
    if this.is_held("q") { spin -= 1.0; } if this.is_held("e") { spin += 1.0; }
    if turn != 0.0 || more != 0.0 || spin != 0.0 {
        this.keys = true; this.tip = ();
        this.turning = min((this.turning ?? 0.0) + step * 1.2, 0.7);
        this.yaw = limit(this.yaw + turn * (0.12 + this.turning) * step, -0.75, 0.75);
        this.power = limit(this.power + more * 0.45 * step, 0.0, 1.0);
        this.spin = limit(this.spin + spin * 8.0 * step, -9.0, 9.0);
    } else { this.turning = 0.0; }
    if this.think != () { this.think_on(3); }
    if this.tip != () && this.time > this.tip.at + 0.5 { this.ask(); }
}
fn fly_on(step) {
    this.air += step;
    let b = this.ball; let was = [b.x, b.y, b.z];
    this.ball = roll([b], "show", this.time, step)[0]; b = this.ball;
    for i in 0..this.hoops.len() {
        if !passes(this.hoops[i], was, [b.x, b.y, b.z], this.time) { continue; }
        if this.players == 1 && this.lit[i] > 0 { continue; }
        this.through += 1;
        let c = hoop_at(this.hoops[i], this.time);
        this.lit[i] = if this.players == 2 { this.turn } else { 1 };
        this.cheer = 1.6;
        sound(if this.through > 1 { "double" } else { "hoop" }); if this.through == 1 { sound("cheer"); }
        set_camera(); let at = on_screen(c[0], c[1], c[2]);
        if at != () { burst(at.x, at.y, "star", 18); burst(at.x, at.y, "hoop", 12); }
        if this.players == 2 { let n = hoop_worth(this.hoops[i]) * this.through; this.points[this.turn - 1] += n; rise_at("+" + n, c[0], c[1], c[2], 0.08, "star"); }
        else { rise_at(if this.through > 1 { ["Double!", "Triple!"][min(this.through - 2, 1)] } else { ["Hoopla!", "Lovely!", "Hop!", "Bravo!"][random(4)] }, c[0], c[1] + 1.0, c[2], 0.07, "star"); }
    }
    if b.hit > 1.5 { if b.touch == "rim" { sound("rim"); } else if b.hit > 2.5 { sound("thud"); } }
    if b.touch == "ground" { this.down += step + 0.001; }
    if b.on || this.down > 0.0 { this.down += step; }
    let done = this.players == 1 && this.hoops_lit() == this.hoops.len();
    if this.down > 0.75 || this.air > 6.0 || b.rest || b.z < -30.0 || (done && this.air > 0.2 && this.down > 0.05) { this.landed(done); }
}
fn landed(done) {
    if this.players == 2 {
        for i in 0..this.lit.len() { this.lit[i] = 0; }
        if this.through == 0 { sound("aww"); }
        this.who = (this.who + 1) % 3;
        this.turn = 3 - this.turn;
        if this.left[0] + this.left[1] == 0 { this.over = true; this.phase = "bow"; this.wait = 0.9; sound("win"); return; }
        this.phase = "next"; this.wait = 0.4; return;
    }
    if done {
        this.won = if this.tosses <= this.few() { 3 } else if this.tosses <= this.some() { 2 } else { 1 };
        this.phase = "bow"; this.wait = 1.5; this.cheer = 4.0;
        this.trek_won(this.won);
        sound("win"); fireworks(["star", "hoop", "hero", "third"], 0.45);
        return;
    }
    if this.through == 0 { sound("aww"); }
    this.who = (this.who + 1) % 3;
    this.phase = "next"; this.wait = 0.4;
}
fn ended() {
    if this.players == 2 { this.trek.screen = "duel"; return; }
    this.trek.screen = "end"; if this.trek.level == trek_last() { this.tell("end"); }
}

/* ---- A good toss, for the bulb and for the bot that proves each show ---- */
// For each strength and spin there's one yaw that meets a hoop, so only how high the goo is then has to be tried out.

fn ask() { if this.phase != "aim" { return; } this.think = #{ k: 0, best: () }; this.tip = (); }
fn waits() { [0.6, 1.1, 1.7, 2.3, 2.9, 3.5, 4.1, 4.7] }
fn think_on(steps) {
    let t = this.think; let waits = waits();
    for s in 0..steps {
        let w = t.k / 21;
        // (A sure one now is better than a surer one later)
        if t.k % 21 == 0 && t.best != () && t.best.score >= 2.4 || w >= waits.len() {
            this.think = ();
            if t.best == () { this.failed = true; return; }
            this.failed = false; this.tip = t.best; this.yaw = t.best.yaw; this.power = t.best.power; this.spin = t.best.spin; sound("idea");
            return;
        }
        t.best = better(t.best, good_toss("show", this.hoops, this.lit, this.time - (t.since ?? 0.0) + waits[w], (t.k % 21) / 20.0));
        t.k += 1;
    }
    this.think = t;
}
fn better(a, b) { if a == () || (b != () && b.score > a.score + 0.01) { b } else { a } }
// The best toss of one strength at a moment: a point for a hoop, and up to two more for one that a shaky hand still makes
fn good_toss(name, hoops, lit, time, power) { good_toss(name, hoops, lit, time, power, [0.0, -5.0, 5.0, -8.0, 8.0]) }
fn good_toss(name, hoops, lit, time, power, spins) {
    let v = speed_of(power); let on = v * 0.5446; let up = v * 0.8387; let best = ();
    for i in 0..hoops.len() {
        if lit[i] > 0 { continue; }
        let h = hoops[i];
        for spin in spins {
            if spin != 0.0 && best != () && best.score >= 2.4 { break; }
            let c = hoop_at(h, time); let far = distance(c[0], c[2], 0.0, 0.0); let t = far / on;
            c = hoop_at(h, time + t); far = distance(c[0], c[2], 0.0, 0.0); t = far / on;
            if abs(stool() + up * t - 7.0 * t * t - c[1]) > h[4] * 0.95 + 2.2 { continue; }
            // (Wind and spin carry it off, so the yaw is put right once)
            let yaw = asin(limit(c[0] / max(far, 0.1), -1.0, 1.0));
            for again in 0..3 {
                let off = miss_by(name, h, yaw, power, spin, time);
                if off == () { break; }
                yaw += atan(off, far);
                if abs(off) < 0.08 { break; }
            }
            if abs(yaw) > 0.75 { continue; }
            let got = went_through(name, hoops, lit, yaw, power, spin, time);
            if got == 0 { continue; }
            let score = got * 1.0 - abs(spin) * 0.01;
            let bad = 0;
            for off in [[-0.025, 0.0, 0.0], [0.025, 0.0, 0.0], [0.0, -0.025, 0.08], [0.0, 0.025, -0.08]] { if went_through(name, hoops, lit, yaw + off[0], limit(power + off[1], 0.0, 1.0), spin, time + off[2]) > 0 { score += 0.5; } else { bad += 1; if bad > 1 { break; } } }
            if best == () || score > best.score { best = #{ yaw: yaw, power: power, spin: spin, at: time, score: score }; }
        }
    }
    best
}
// How far to its left a goo goes by the middle of a hoop
fn miss_by(name, h, yaw, power, spin, time) {
    let p = roll_ahead(sent(yaw, power, spin), name, time, 3.0, 0.05).points;
    let z = h[3]; for i in 1..p.len() { if p[i][2] > z { continue; } let c = hoop_at(h, time + (i + 1) * 0.05); if p[i][2] <= c[2] && (h[5] < 45 || p[i][1] <= c[1] || i + 1 == p.len()) { return c[0] - p[i][0]; } }
    ()
}
fn went_through(name, hoops, lit, yaw, power, spin, time) {
    let p = roll_ahead(sent(yaw, power, spin), name, time, 3.0, 0.04).points;
    let n = 0;
    for j in 0..hoops.len() { if lit[j] > 0 { continue; } let z = hoops[j][3]; for i in 1..p.len() { if abs(p[i][2] - z) < 2.6 && passes(hoops[j], p[i - 1], p[i], time + (i + 1) * 0.04) { n += 1; break; } } }
    n
}

// A made show: hoops where a goo can fly, and something in between. Each hoop has a good toss, or it's made again
fn make(plan) {
    let land = switch plan.land { "fair" => 0, "top" => 1, "pier" => 2, _ => 3 };
    let count = plan.hoops.round().to_int(); let hoops = []; let lit = []; let things = [];
    for i in 0..count {
        let z = -8.0 - random(8); for t in 0..12 { let near = false; for o in hoops { if abs(o[3] - z) < 2.2 { near = true; } } if !near { break; } z = -8.0 - random(8); }
        let flat = random(4) == 0; let r = [1.5, 1.4, 1.3][min((plan.hard * 3.0).to_int(), 2)] + if flat { 0.1 } else { 0.0 };
        let x = (random(7) - 3) * 1.0; let y = if flat { 2.4 } else { 2.8 + random(7) * 0.5 };
        let h = ["hoop", x, y, z, r, if flat { 90 } else { [0, 0, 0, 30][random(4)] }];
        if random(3) == 0 { let side = if x > 0.0 { -1.0 } else { 1.0 }; h += if random(3) == 0 && !flat { [0.0, 2.6, 0.0, 5, 0.0] } else { [side * (3.0 + random(4)), 0.0, 0.0, 5 + random(2), random(4) / 4.0] }; }
        for o in hoops { if abs(o[3] - z) < 2.2 { return; } }
        hoops.push(h); lit.push(0);
    }
    for i in 0..1 + (plan.hard * 1.5).to_int() {
        let z = -6.0 - random(6);
        for h in hoops { if abs(h[3] - z) < 1.8 { z = -5.5; } }
        things.push(switch if land == 1 && random(2) == 0 { 1 } else if land == 2 { 3 + random(2) } else { random(5) } {
            0 => ["wall", (random(5) - 2) * 1.0, 1.2 + random(3) * 0.2, z, 4.0 + random(4), 2.4 + random(2), 0.7],
            1 => ["big", -3.2, z, 2.2 + random(3) * 0.3, 6.4, 0.0, 5, 0.0],
            2 => ["post", (random(5) - 2) * 1.0, z, 6 + random(3)],
            3 => ["wind", 0.0, 4.0, -6.0, 16.0, 9.0, 6.0, (random(2) * 2 - 1) * (4.0 + random(3)), 0.0, 0.0],
            _ => ["sail", (random(3) - 1) * 1.5, 3.4, z, 5.0 + random(3), (random(2) * 2 - 1) * 50]
        });
        if i > 0 && things[i][0] == things[0][0] { things.remove(i); }
    }
    course("made", random(1000000000), course_of(hoops, things));
    // (Where nothing moves, one moment is like another)
    let still = true; for h in hoops { if h.len() > 10 { still = false; } } for t in things { if t[0] == "big" || t[0] == "sail" || t.len() > 11 { still = false; } }
    let times = if still { [0.6] } else { [0.6, 1.7, 2.9, 4.1] };
    // (The farthest first: that's the one most often out of reach)
    let order = []; for i in 0..count { order.push(i); } order.sort(|a, b| if hoops[a][3] < hoops[b][3] { -1 } else { 1 });
    for i in order {
        let only = lit; for j in 0..count { only[j] = if i == j { 0 } else { 1 }; }
        if !can_be_met("made", hoops, only, times) { return; }
    }
    #{ name: "", land: land, things: hoops + things }
}

// Whether there's a toss through the hoop that isn't lit which a shaky hand makes too: straight ones first, then with spin
fn can_be_met(name, hoops, lit, times) {
    for spins in [[0.0], [-5.0, 5.0], [-8.0, 8.0]] { for t in times { for p in 0..14 {
        let toss = good_toss(name, hoops, lit, t, 0.1 + ((p * 5 + 6) % 14) * 0.07, spins);
        if toss != () && toss.score >= 2.4 { return true; }
    } } }
    false
}

/* ---- The demo ---- */
// It plays a tour of the shows with the most to see (-1 is a match for two), and then encores without end.
// Never today's, nor the show the player would open next, since that would give it away.
// In `dm`: the place in the tour, how long until the next move, how long a line or a card has shown, and for a toss the
// search, the plan, and where the aim was.

fn demo_tour() { [6, 4, 8, 10, 12, 13, 14, -1, 16, 17, 23, 19, 24] }
fn demo_entry(i) {
    let tour = demo_tour();
    let n = if i < tour.len() { tour[i] } else { trek_last() + 1 + i - tour.len() };
    if n == this.dm.skip { n + 1 } else { n }
}
fn demo_wait(time) { this.dm.wait = time; this.dm.shown = 0.0; this.dm.find = (); this.dm.plan = (); }

fn demo_on(step) {
    if this.dm == () { this.dm = #{ i: 0, wait: 1.5, shown: 0.0, read: 0.0, find: (), plan: (), from: (), aimed: 0.0, shots: 0, fails: 0, skip: this.trek.reached }; this.trek.screen = "map"; }
    // (Time to read each line of the story)
    if this.talking() { this.dm.read += step; if this.dm.read >= 2.6 { this.dm.read = 0.0; this.go_on(); } return; }
    if this.trek.screen == "play" { if this.phase == "aim" { this.demo_aim(step); } else { this.demo_wait(0.7); } return; }
    if this.on_map() {
        let n = this.demo_entry(this.dm.i);
        this.dm.wait -= step;
        // (The page is turned first, so the next place can be seen)
        if n > 0 && this.dm.wait < 0.9 { this.trek.page = trek_page(n); }
        if this.dm.wait > 0.0 { return; }
        this.demo_wait(1.0); this.dm.shots = 0; this.dm.fails = 0; sound("tap");
        if n < 0 { this.trek.page = 1; this.begin_duel(); } else { this.trek_play(n); }
        return;
    }
    // The end card of a show or a match stays a while
    this.dm.shown += step;
    if this.dm.shown >= 3.2 { this.demo_next(); }
}
// On to the next of the tour: with the Next button when it's the next show, and by the map otherwise
fn demo_next() {
    this.dm.i += 1; this.dm.shots = 0; this.dm.fails = 0;
    let n = this.demo_entry(this.dm.i);
    this.demo_wait(1.0); sound("tap");
    if this.trek.screen == "end" && n > 1 && n == this.trek.level + 1 { this.trek_play(n); } else { this.open_trek(); this.dm.wait = 1.8; }
}

fn demo_aim(step) {
    if this.dm.wait > 0.0 { this.dm.wait -= step; return; }
    if this.players == 1 && (this.tosses > this.some() + 6 || this.dm.fails > 3) { this.demo_next(); return; }
    // Once in a while it asks the bulb, and tosses when the ring says so
    if this.players == 1 && this.trek.level == 12 && this.tosses == 0 {
        if this.tip != () {
            if this.time + step >= this.tip.at { this.time = this.tip.at; this.toss(); }
        } else if this.think == () { this.keys = false; this.ask(); this.think.since = -1.5; }
        return;
    }
    if this.dm.plan == () { this.demo_search(); return; }
    let p = this.dm.plan; let from = this.dm.from;
    this.dm.aimed += step;
    let k = min(this.dm.aimed / 0.75, 1.0); k = k * k * (3.0 - 2.0 * k);
    this.keys = true;
    // The aim swings past and back, as a person lines one up, and then the strength builds
    this.yaw = limit(lined_up(from[0], p.yaw, if this.dm.shots % 2 == 0 { 0.13 } else { -0.13 }, this.dm.aimed / 1.5), -0.75, 0.75);
    this.power = built_up(from[1], p.power, (this.dm.aimed - 0.6) / 1.1); this.spin = p.spin * k;
    // (The aim is held a moment, and then for as long as it takes for what moves to come around)
    if this.dm.aimed >= 1.9 && (this.demo_still() || this.time + step >= p.at) {
        if !this.demo_still() { this.time = p.at; }
        this.yaw = p.yaw; this.power = p.power; this.spin = p.spin;
        this.dm.shots += 1; this.dm.plan = ();
        this.toss();
    }
}
fn demo_still() {
    for h in this.hoops { if h.len() > 10 { return false; } }
    for t in this.things { if t[0] == "big" || t[0] == "sail" || t.len() > 11 { return false; } }
    true
}
// Looks for a toss, a few in each frame. In a match it takes the hoops in turn, the far ones first, and on a show with
// something in the way it likes to bend one around it
fn demo_search() {
    if this.dm.find == () {
        let only = ();
        if this.players == 2 {
            let order = []; for i in 0..this.hoops.len() { order.push(i); }
            let hoops = this.hoops;
            order.sort(|a, b| if hoops[a][3] < hoops[b][3] { -1 } else { 1 });
            only = order[(this.dm.shots / 2 + this.dm.shots % 2) % order.len()];
        }
        let level = this.trek.level;
        this.dm.find = #{ k: 0, best: (), base: this.time + 2.8, only: only, curve: this.players == 1 && this.tosses == 0 && (level == 10 || level == 14 || level == 8) };
    }
    let f = this.dm.find; let waits = waits(); let still = this.demo_still();
    let lit = this.lit;
    if f.only != () { for i in 0..lit.len() { lit[i] = if i == f.only { 0 } else { 1 }; } }
    for s in 0..3 {
        let w = f.k / 21;
        if f.k % 21 == 0 && f.best != () && f.best.score >= 2.4 || w >= waits.len() || still && w >= 2 {
            if f.best != () {
                this.dm.find = ();
                // (Too late for that moment, so it looks again)
                if !still && f.best.at < this.time + 2.0 { return; }
                this.dm.plan = f.best; this.dm.from = [this.yaw, this.power]; this.dm.aimed = 0.0; this.dm.fails = 0;
                return;
            }
            if f.only != () || f.curve { f.only = (); f.curve = false; f.k = 0; this.dm.find = f; return; }
            this.dm.find = (); this.dm.fails += 1; this.dm.wait = 0.4;
            return;
        }
        // (A curve isn't looked for longer than this)
        if f.curve && w >= 2 { f.curve = false; f.k = 0; continue; }
        let spins = if f.curve { [-5.0, 5.0, -8.0, 8.0] } else { [0.0, -5.0, 5.0, -8.0, 8.0] };
        let toss = good_toss("show", this.hoops, lit, f.base + waits[w], (f.k % 21) / 20.0, spins);
        // (Two hoops in one toss beat a sure single one)
        if toss != () && went_through("show", this.hoops, lit, toss.yaw, toss.power, toss.spin, toss.at) > 1 { toss.score += 2.0; }
        f.best = better(f.best, toss);
        f.k += 1;
    }
    this.dm.find = f;
}

/* ---- Touch and keys ---- */

fn on_press(x, y) {
    if this.trek.screen != "play" || this.talking() || this.phase == "bow" { return false; }
    this.swipe = [[x, y]]; this.keys = false; this.tip = (); this.think = (); "keep"
}
fn on_move(x, y) {
    if this.swipe == () { return false; }
    let last = this.swipe[this.swipe.len() - 1];
    if distance(last[0], last[1], x, y) < 0.008 { return false; }
    if this.swipe.len() > 40 { this.swipe.remove(1 + this.swipe.len() / 2); }
    this.swipe.push([x, y]);
    this.aim_by(this.swipe);
    "keep"
}
fn swiped() { this.swipe != () && this.swipe.len() > 1 && this.swipe[0][1] - this.swipe[this.swipe.len() - 1][1] > 0.04 }
fn aim_by(path) {
    let a = path[0]; let b = path[path.len() - 1];
    let dx = b[0] - a[0]; let up = a[1] - b[1]; let long = distance(0, 0, dx, up);
    if up < 0.04 { return; }
    // How far the finger's way bows out to the right of a straight one
    let bow = 0.0;
    for p in path { let off = ((p[0] - a[0]) * up + (p[1] - a[1]) * dx) / long; if abs(off) > abs(bow) { bow = off; } }
    bow /= long;
    this.yaw = limit(atan(dx, up) * 0.6, -0.75, 0.75); this.power = limit((long - 0.08) / 0.5, 0.0, 1.0);
    this.spin = if abs(bow) < 0.045 { 0.0 } else { limit(-(bow - if bow > 0.0 { 0.045 } else { -0.045 }) * 60.0, -9.0, 9.0) };
}
fn on_release(x, y) {
    if this.swipe == () { return false; }
    let good = this.swiped();
    if good { this.aim_by(this.swipe); this.toss(); }
    this.swipe = ();
    "keep"
}
fn on_key(key) {
    if key.starts_with("2:") { if this.players != 2 { return false; } key = key.sub_string(2); }
    if this.talk_key(key) { return true; }
    if this.trek.screen == "end" { return this.trek_key(key); }
    if this.trek.screen != "play" { return false; }
    if is_steering(key) || key == "q" || key == "e" { return true; }
    switch key {
        " " | "Enter" => { this.keys = true; this.toss(); return true; }
        "h" => { this.ask(); return true; }
        "m" => { if !this.nearly_done() { this.open_trek(); } return true; }
        _ => {}
    }
    false
}
fn two_spot() { #{ id: "two", x: 0.05, y: view_height() - 0.3, w: 0.9, h: 0.11, label: "Two players, six tosses each" } }
fn duel_buttons() { [["two", "Again"], ["map", "Map"]] }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { let all = this.trek_spots(); all.push(two_spot()); return all; }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    if this.trek.screen == "duel" { return card_spots(duel_buttons()); }
    let y = if this.players == 2 { 1.38 } else { 0.03 };
    let all = [#{ id: "map", x: 0.03, y: y, w: 0.12, h: 0.1, label: "Open the map" }];
    if this.players == 1 { all.push(#{ id: "bulb", x: 0.85, y: y, w: 0.12, h: 0.1, label: "Show a good toss" }); }
    all
}
// Whether the goo in the air is on its way through all that's left, which the map shouldn't take away
fn nearly_done() {
    if this.players == 2 || (this.phase != "fly" && this.phase != "bow") { return false; }
    let left = []; for i in 0..this.hoops.len() { if this.lit[i] == 0 { left.push(this.hoops[i]); } }
    if left.len() == 0 { return true; }
    let b = this.ball; let p = [[b.x, b.y, b.z]] + roll_ahead(b, "show", this.time, 3.0, 0.04).points;
    for h in left {
        let through = false;
        for i in 1..p.len() { if passes(h, p[i - 1], p[i], this.time + i * 0.04) { through = true; break; } }
        if !through { return false; }
    }
    true
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id == "two" { sound("tap"); this.begin_duel(); return "fresh"; }
    if this.trek.screen == "play" && id == "bulb" { this.ask(); return "keep"; }
    if this.trek.screen == "play" && id == "map" && this.nearly_done() { return true; }
    if this.trek.screen == "duel" && id == "map" { sound("tap"); this.trek.screen = "map"; return "keep"; }
    this.trek_spot(id)
}
fn rival() { () }
fn status() { "" }
fn finished() { false }
fn share() {
    if this.trek.screen == "duel" { return "Goo Hoops for two: Blue " + this.points[0] + ", Red " + this.points[1]; }
    if this.trek.screen != "end" { return ""; }
    let n = this.trek.level; let line = ""; for i in 0..3 { line += if i < this.won { "⭐" } else { "▫️" }; }
    (if n == 0 { "Goo Hoops, " + date_of(this.trek.day).name } else { "Goo Hoops, " + this.trek_name() }) + "\n" + line + " in " + this.tosses + if this.tosses == 1 { " toss" } else { " tosses" }
}

/* ---- Drawing ---- */

fn set_camera() { camera(0.0, 5.0, 9.2, 0.0, 3.3, -9.0, 41.0); }
fn acrobat(n) { [#{ color: "hero", eyes: "round", wears: ["cape"] }, #{ color: "second", eyes: "one", wears: ["bow"] }, #{ color: "third", eyes: "slits", wears: ["party_hat"] }][n] }

fn draw() {
    set_camera();
    if this.on_map() {
        this.draw_venue(this.trek.page, false);
        if this.talking() { this.draw_talk(); return; }
        this.draw_trek();
        let b = two_spot(); draw_button(b, "Two players", "#8a4ad0", true); goo(#{ name: "map one", x: b.x + 0.03, y: b.y + 0.012, size: 0.085, color: "blue" }); goo(#{ name: "map two", x: b.x + b.w - 0.115, y: b.y + 0.012, size: 0.085, color: "red", eyes: "slits" });
        return;
    }
    this.lay_out();
    this.draw_venue(this.land, this.cheer > 0.0);
    this.draw_things();
    this.draw_hoops();
    this.draw_goos();
    if this.trek.screen == "end" {
        let n = this.trek.level;
        this.draw_trek_end(#{ title: ["Show's over!", "Well thrown!", "Standing ovation!"][this.won - 1], good: true, stars: this.won, goo: "hero", says: "" + this.tosses + (if this.tosses == 1 { " toss" } else { " tosses" }) + ". Three stars take " + this.few() + " or fewer" });
        this.draw_talk(); return;
    }
    if this.trek.screen == "duel" {
        let by = this.points[0] - this.points[1];
        draw_card(#{ title: if by == 0 { "All square!" } else if by > 0 { "Blue wins!" } else { "Red wins!" }, good: true, goo: if by >= 0 { "blue" } else { "red" }, says: "" + this.points[0] + " to " + this.points[1] }, duel_buttons());
        return;
    }
    if !this.talking() { this.draw_aim(); this.draw_top(); }
    this.draw_talk();
}

fn draw_top() {
    for s in this.spots() {
        if s.id == "map" { rect(s.x, s.y, s.w, s.h, 0.035, paint("shade")); for i in 0..3 { rect(s.x + 0.03, s.y + 0.026 + i * 0.019, 0.06, 0.01, 0.005, paint("light")); } }
        if s.id == "bulb" { rect(s.x, s.y, s.w, s.h, 0.035, if this.think != () { "button" } else { paint("shade") }); glow(s.x + 0.02, s.y + 0.008, 0.08, 0.08, 0.03, fade("star", 0.4)); oval(s.x + 0.035, s.y + 0.014, 0.05, 0.05, "star"); rect(s.x + 0.046, s.y + 0.062, 0.028, 0.02, 0.006, "#c9d3ea"); }
    }
    if this.players == 2 {
        this.draw_rivals(0.02, if this.phase == "aim" { side_look(this.turn).who + "'s toss. " + this.left[this.turn - 1] + " left" } else { "" }, [this.points[0], this.points[1]]);
        return;
    }
    badge(this.trek_name(), 0.17, 0.037, 0.24);
    // A small hoop for each in the show, and the tosses
    let n = this.hoops.len(); rect(0.425, 0.037, 0.19, 0.085, 0.042, paint("shade"));
    for i in 0..n { let x = 0.52 + (i - (n - 1) / 2.0) * 0.054; ring(x - 0.022, 0.0575, 0.044, 0.044, 0.009, if this.lit[i] > 0 { "star" } else { "#ffffff66" }); if this.lit[i] > 0 { plain_oval(x - 0.009, 0.0705, 0.018, 0.018, "star"); } }
    badge("arrow", "light", "" + this.tosses + "/" + this.few(), 0.63, 0.037, 0.2);
    if this.trek.level == 1 && this.tosses == 0 && this.swipe == () && this.phase == "aim" && !this.keys && this.tip == () { let f = (this.time * 0.6) % 1.0; plain_oval(0.68, 1.32 - f * 0.28, 0.07, 0.07, fade("light", 0.6 * (1.0 - f))); hint("Slide up, and let go", 1.42); }
    if this.failed == true && this.think == () && this.tip == () && this.phase == "aim" && this.keys { hint("Wait a moment, and ask again", 1.42); }
}

fn draw_aim() {
    if this.phase != "aim" { return; }
    let tip = this.tip != ();
    if !tip && !this.keys && !this.swiped() { return; }
    let p = roll_ahead(sent(this.yaw, this.power, this.spin), "show", this.time, 2.2, 0.075).points;
    let n = if tip { p.len() } else { min((p.len() * 0.62).to_int(), 15) };
    for i in 0..n { let at = on_screen(p[i][0], p[i][1], p[i][2]); if at == () { break; } let s = limit(0.3 / at.far, 0.009, 0.03); plain_oval(at.x - s / 2.0 - 0.003, at.y - s / 2.0 - 0.003, s + 0.006, s + 0.006, "#3a1a4a66"); plain_oval(at.x - s / 2.0, at.y - s / 2.0, s, s, if tip { "star" } else { "light" }); }
    if this.keys && !tip { bar(this.power, 0.36, 1.4, 0.28, 0.035, "good"); if this.spin != 0.0 { text(if this.spin > 0.0 { "Spin right" } else { "Spin left" }, 0.5, 1.365, 0.036, "light"); } }
    if tip {
        // A ring that closes on the goo until it's time
        let left = this.tip.at - this.time; let at = on_screen(from_x(), stool(), 0.0); let r = 0.07 + max(left, 0.0) * 0.11;
        ring(at.x - r, at.y - r, r * 2.0, r * 2.0, 0.01, if left < 0.12 { "good" } else { "star" });
        hint(if left < 0.12 { "Now!" } else { "Wait for it" }, 1.42);
    }
}

fn draw_goos() {
    let b = this.ball; let size = goo_size(); let x0 = from_x();
    // A stool to jump from, and the two who wait
    solid_can(#{ x: x0, y: 0.5, z: 0.0, w: 1.0, h: 0.92, top: 0.8, color: "#ff5f8f" }); solid_can(#{ x: x0, y: 0.94, z: 0.0, w: 1.06, h: 0.12, round: 0.05, color: "star" });
    for k in 0..5 { solid_star(#{ x: x0 + (k - 2) * 0.24, y: 0.5, z: 0.5 - abs(k - 2) * 0.09, size: 0.22, d: 0.06, color: "#ffffff" }); }
    let two = this.players == 2;
    if this.phase != "next" {
        let look = if two { #{ color: ["blue", "red"][this.turn - 1], eyes: ["round", "slits"][this.turn - 1], wears: [["cape"], ["bow"]][this.turn - 1] } } else { acrobat(this.who) };
        let fly = this.phase == "fly" || (this.phase == "bow" && this.air > 0.0);
        let pull = if this.swiped() || this.keys { this.power } else { 0.0 };
        let tilt = if fly && this.down == 0.0 { -this.air * 420.0 } else { 0.0 };
        solid_goo(#{ name: "tossed " + look.color, x: b.x, y: b.y - size / 2.0, z: b.z, w: size * (1.0 + pull * 0.2), h: size * (1.0 - if fly { 0.0 } else { pull * 0.22 }), d: size, color: look.color, eyes: look.eyes, wears: look.wears, turn: if fly { 180 } else { 180 - this.yaw * 57.0 + if pull == 0.0 && this.tip == () { 180 } else { 0 } }, roll: if fly { this.spin * this.air * 14.0 } else { 0.0 }, mood: if this.phase == "bow" { "joy" } else if fly { if this.down > 0.0 && this.through == 0 { "dizzy" } else { "joy" } } else { "happy" }, foot: if fly && this.down == 0.0 { 0 } else { 1 } });
    } else {
        let f = 1.0 - this.wait / 0.4; let look = if two { #{ color: ["blue", "red"][this.turn - 1], eyes: ["round", "slits"][this.turn - 1], wears: [["cape"], ["bow"]][this.turn - 1] } } else { acrobat(this.who) };
        solid_goo(#{ name: "tossed " + look.color, x: x0 + 1.7 * (1.0 - f), y: 0.1 + f * 0.9 + sin(f * 3.14) * 0.9, z: 0.5 * (1.0 - f), size: size, color: look.color, eyes: look.eyes, wears: look.wears, mood: "joy" });
    }
    if !two { for k in 1..3 { let look = acrobat((this.who + k) % 3); let x = x0 + [1.75, -1.75][k - 1]; solid_goo(#{ name: "waits " + look.color, x: x, y: 0.0, z: 0.4, size: size, color: look.color, eyes: look.eyes, wears: look.wears, turn: if this.phase == "fly" { 180 } else { -x * 14 }, mood: if this.cheer > 0.0 { "joy" } else { "happy" } }); } }
}

fn draw_hoops() {
    for i in 0..this.hoops.len() {
        let h = this.hoops[i]; let c = hoop_at(h, this.time); let r = h[4] * 1.0; let lit = this.lit[i] > 0; let flat = h[5] > 60;
        let color = if lit { "lit" } else if flat { "basket" } else { "hoop" };
        let name = "ring " + r + color;
        if new_shape(name, 1) { shape(name, 1, #{ fine: 40, parts: [#{ form: "ring", w: r * 2.0 + 0.3, h: 0.3, d: r * 2.0 + 0.3, color: color }] }); }
        solid_shape(name, #{ x: c[0], y: c[1], z: c[2], tilt: 90.0 - h[5], glow: if lit { 0.8 } else { 0.0 } });
        // White bands around it, as on a circus hoop
        let t = h[5] * 0.0174533;
        for k in 0..8 { let a = k * 0.7854 + 0.39; solid_ball(#{ x: c[0] + sin(a) * r, y: c[1] + cos(a) * cos(t) * r, z: c[2] - cos(a) * sin(t) * r, size: 0.36, color: "#ffffff" }); }
        let foot = c[1] - cos(t) * r;
        if flat { for k in 0..8 { let a = k * 0.7854; solid_stalk(#{ x: c[0] + sin(a) * r * 0.6, y: c[1] - 1.3, z: c[2] + cos(a) * r * 0.6, w: 0.06, h: 1.3, top: 1.0, lean_x: sin(a) * r * 0.38, lean_z: cos(a) * r * 0.38, color: "#ffffff" }); } }
        if c[1] > 5.4 {
            // High ones hang from balloons
            for s in [-1, 1] { let bx = c[0] + s * r * 0.9; let by = c[1] + r + 1.3 + wave(0.8, i + s) * 0.08; solid_ball(#{ x: bx + s * 0.35, y: by, z: c[2] - 0.2, w: 1.0, h: 1.2, d: 1.0, color: if s < 0 { "#8fd8ff" } else { "#ffd23f" } }); solid_stalk(#{ x: c[0] + s * r * 0.72, y: c[1] + r * 0.7 * cos(t), z: c[2] - 0.1, w: 0.05, h: by - c[1] - r * 0.7 * cos(t) - 0.5, top: 1.0, lean_x: s * r * 0.3 + s * 0.2, color: "light" }); }
        } else {
            solid_can(#{ x: c[0], y: foot / 2.0, z: c[2], w: 0.2, h: foot, color: "#ffffff" });
            let moves = h.len() > 10 && h[6] != 0;
            if moves { solid_block(#{ x: h[1] + h[6] / 2.0, y: 0.06, z: c[2], w: abs(h[6]) + 1.8, h: 0.1, d: 0.5, round: 0.04, color: "#8a5ad0" }); solid_block(#{ x: c[0], y: 0.4, z: c[2], w: 1.5, h: 0.4, d: 0.9, round: 0.14, color: "#ffd23f" }); for s in [-1, 1] { solid_can(#{ x: c[0] + s * 0.45, y: 0.22, z: c[2] + 0.46, w: 0.4, h: 0.14, tilt: 90, roll: 0, color: "#5a2a7a" }); } }
            else { solid_can(#{ x: c[0], y: 0.14, z: c[2], w: 1.2, h: 0.28, top: 0.7, round: 0.08, color: "#8a5ad0" }); }
        }
        if this.players == 2 && this.phase == "aim" { let at = on_screen(c[0], c[1], c[2]); text("" + hoop_worth(h), at.x, at.y, 0.07, "light"); }
        else if !lit { solid_star(#{ x: c[0], y: c[1], z: c[2], size: 0.5, d: 0.16, roll: wave(0.8, i) * 20.0, tilt: if flat { 30 } else { 0 }, color: "star", look: "glow" }); }
    }
}

fn draw_things() {
    let at = #{}; for c in course_now("show", this.time) { at["" + c.thing] = c; }
    let k = 1 + this.hoops.len() * 14; let n = 0;
    for t in this.things {
        n += 1;
        switch t[0] {
            "wall" => {
                let c = at["" + k] ?? #{ x: t[1], y: t[2], z: t[3] }; k += 1;
                // Striped as a tent, with a scalloped top
                let w = t[4] * 1.0; let h = t[5] * 1.0; let name = "wall " + w + " " + h;
                if model(name) {
                    let many = max((w / 0.7).round().to_int(), 3); let one = w / many;
                    for i in 0..many { solid_block(#{ x: -w / 2.0 + one * (i + 0.5), w: one, h: h, d: 0.6, round: 0.05, color: if i % 2 == 0 { "#ff6f91" } else { "#fff6fb" } }); solid_ball(#{ x: -w / 2.0 + one * (i + 0.5), y: h / 2.0, w: one, h: one * 0.7, d: 0.62, color: if i % 2 == 0 { "#ff6f91" } else { "#fff6fb" } }); }
                    solid_block(#{ y: -h / 2.0 + 0.16, w: w + 0.2, h: 0.32, d: 0.8, round: 0.08, color: "#8a5ad0" });
                    end_model();
                }
                solid_model(name, #{ x: c.x, y: c.y, z: c.z });
            }
            "big" => {
                let c = at["" + k]; k += 1;
                let way = -sin((this.time / t[6] + t[7]) * 6.283185) * if t[4] < 0 { -1.0 } else { 1.0 };
                solid_goo(#{ name: "gus " + n, x: c.x, y: 0.0, z: c.z, w: t[3] * 1.05, h: t[3] * 0.98, d: t[3], color: "big", eyes: "one", mood: "sleepy", turn: -way * 40.0, wears: ["top_hat", "bow_tie"], marks: "belly", mark: "#d8b8ff" });
            }
            "post" => { k += 1; solid_can(#{ x: t[1], y: t[3] / 2.0, z: t[2], w: 0.46, h: t[3], color: "#fff6fb" }); for i in 0..t[3].to_int() { solid_can(#{ x: t[1], y: i + 0.5, z: t[2], w: 0.5, h: 0.4, color: "#5fc8ff" }); } solid_ball(#{ x: t[1], y: t[3] + 0.2, z: t[2], size: 0.7, color: "star" }); }
            "sail" => {
                let c = at["" + k]; k += 1;
                solid_can(#{ x: t[1], y: t[2] / 2.0, z: t[3] - 0.4, w: 0.34, h: t[2], color: "#8a5ad0" });
                solid_block(#{ x: c.x, y: c.y, z: c.z, w: t[4], h: 0.6, d: 0.24, round: 0.1, roll: c.roll, color: "#5fc8ff" }); solid_block(#{ x: c.x, y: c.y, z: c.z + 0.06, w: t[4] * 0.92, h: 0.16, d: 0.22, round: 0.06, roll: c.roll, color: "#ffffff" });
                solid_ball(#{ x: c.x, y: c.y, z: c.z + 0.15, size: 0.8, color: "star" });
                for s in [-1, 1] { let r = c.roll * 0.0174533; solid_ball(#{ x: c.x + cos(r) * s * t[4] / 2.0, y: c.y - sin(r) * s * t[4] / 2.0, z: c.z, size: 0.62, color: "#ff6f91" }); }
            }
            "wind" => {
                let px = t[7] * 1.0; let py = t[8] * 1.0;
                for i in 0..10 {
                    let f = (luck(i * 5 + 3) + this.time * (0.3 + luck(i) * 0.15)) % 1.0; let show = min(f, 1.0 - f) * 1.3;
                    if py > abs(px) { solid_ball(#{ x: t[1] + (luck(i * 9) - 0.5) * 9.0, y: 0.5 + f * 7.5, z: t[3] + (luck(i * 3) - 0.5) * t[6], w: 0.08, h: 1.4, d: 0.08, color: fade("#ffffff", show) }); }
                    else { solid_ball(#{ x: (if px < 0.0 { 0.5 - f } else { f - 0.5 }) * 13.0, y: 1.0 + luck(i * 9) * 6.0, z: t[3] + (luck(i * 3) - 0.5) * t[6], w: 1.5, h: 0.08, d: 0.08, color: fade("#ffffff", show) }); }
                }
                // A flag that shows which way it blows
                let far = -5.2; for s in [0] { solid_can(#{ x: far, y: 2.6, z: t[3], w: 0.14, h: 5.2, color: "#ffffff" }); for i in 0..5 { let way = if px < 0.0 { -1.0 } else { 1.0 }; if py > abs(px) { solid_ball(#{ x: far + sin(this.time * 3.0 + i) * 0.12, y: 5.4 + i * 0.36, z: t[3], w: 0.6 - i * 0.07, h: 0.4, d: 0.3, color: if i % 2 == 0 { "#ff6f91" } else { "#ffffff" } }); } else { solid_ball(#{ x: far + way * (0.3 + i * 0.36), y: 4.9 + sin(this.time * 6.0 + i) * 0.06 * i, z: t[3], w: 0.42, h: 0.6 - i * 0.07, d: 0.4, color: if i % 2 == 0 { "#ff6f91" } else { "#ffffff" } }); } } }
            }
            _ => {}
        }
    }
}

/* ---- The four places the circus goes ---- */

fn draw_venue(land, cheering) {
    let top = ["#5ab4f0", "#3a1a5a", "#ff9a6a", "#141040"][land]; let low = ["#d8f2ff", "#7a2f6a", "#ffe0b0", "#4a3a9a"][land];
    sky(top, low); haze(low, 30, 90); sunlight([-0.4, -0.3, -0.6, -0.3][land], 0.75, [0.5, 0.7, 0.5, 0.6][land], [1.05, 0.85, 1.0, 0.75][land]);
    let name = "venue " + land;
    if model(name) { build_venue(land); end_model(); }
    solid_model(name, #{ x: 0.0, y: 0.0, z: 0.0 });
    if land == 2 { solid_block(#{ x: 0.0, y: -1.6, z: -40.0, w: 160.0, h: 1.0, d: 120.0, color: "#3a9ad8", look: "water", flow: this.time * 0.5 }); }
    // Lamps on strings over the ring
    for i in 0..16 { let side = if i % 2 == 0 { -1.0 } else { 1.0 }; let z = -2.0 - (i / 2) * 2.6; let on = 0.5 + 0.5 * wave(1.2, i * 0.8); solid_ball(#{ x: side * (5.6 + sin(i * 1.3) * 0.2), y: 7.6 - sin((i / 2 % 4) * 0.785) * 0.7, z: z, size: 0.34, color: mix(["#ffd23f", "#ff8ab0", "#8fe0ff", "#a8f0a0"][i / 2 % 4], "#ffffff", on * 0.5), look: "glow" }); }
    // The crowd on its benches
    let places = [];
    for i in 0..20 { let side = if i % 2 == 0 { -1.0 } else { 1.0 }; let row = i / 2; let back = row % 2; places.push([side * (6.2 + back * 1.9), 0.72 + back * 0.88, -5.6 - row * 1.55, -side * 48.0]); }
    draw_fans(places, #{ size: 1.1, glad: if cheering { 1.0 } else { 0.0 }, sad: this.phase == "next" && this.through == 0, key: land });
    solid_goo(#{ name: "hoopla", x: -4.4, y: 0.0, z: -3.2, size: 1.3, color: "#e0457a", wears: ["top_hat", "cape"], turn: 24, mood: if cheering { "joy" } else { "happy" } });
}
fn build_venue(land) {
    let ground = ["#6fc04f", "#8a3a78", "#c8b8d8", "#3a4a8a"][land];
    if land == 2 {
        // A pier of pale planks over the sea
        for i in 0..18 { solid_block(#{ x: 0.0, y: -0.15, z: 8.0 - i * 2.0, w: 17.0, h: 0.3, d: 1.92, round: 0.04, color: if i % 2 == 0 { "#c8d4f0" } else { "#b8c6e8" } }); }
        for i in 0..7 { for s in [-1, 1] { solid_can(#{ x: s * 8.3, y: -0.8, z: 4.0 - i * 5.0, w: 0.6, h: 3.4, color: "#8a9ac8" }); solid_ball(#{ x: s * 8.3, y: 1.1, z: 4.0 - i * 5.0, size: 0.7, color: "#ff6f91" }); } }
        for i in 0..3 { let x = [-13.0, 12.0, 17.0][i]; let z = [-26.0, -30.0, -22.0][i]; solid_ball(#{ x: x, y: -1.0, z: z, w: 5.0, h: 1.8, d: 2.2, color: ["#ff6f91", "#ffd23f", "#5fc8a8"][i] }); solid_can(#{ x: x, y: 2.0, z: z, w: 0.2, h: 5.0, color: "#ffffff" }); solid_can(#{ x: x + 0.9, y: 2.2, z: z, w: 2.6, h: 3.6, top: 0, color: "#ffffff" }); }
        solid_can(#{ x: -9.0, y: 4.0, z: -36.0, w: 3.0, h: 10.0, top: 0.65, color: "#ffffff" }); for k in 0..3 { solid_can(#{ x: -9.0, y: 1.6 + k * 2.8, z: -36.0, w: 2.95 - k * 0.32, h: 1.1, top: 0.9, color: "#ff6f7a" }); } solid_ball(#{ x: -9.0, y: 9.6, z: -36.0, size: 1.8, color: "#ffe27a", look: "glow" });
    } else {
        solid_block(#{ x: 0.0, y: -1.0, z: -16.0, w: 90.0, h: 2.0, d: 60.0, color: ground, look: if land == 1 { "plain" } else { "grass" } });
    }
    // The ring: a carpet down the middle, with a line every few steps to tell how far things are
    solid_block(#{ x: 0.0, y: 0.02, z: -8.0, w: 10.4, h: 0.08, d: 24.0, round: 0.04, color: ["#ff7aa0", "#e05a8f", "#8f7ae0", "#6a4ac0"][land] });
    solid_block(#{ x: 0.0, y: 0.04, z: -8.0, w: 9.8, h: 0.08, d: 23.4, round: 0.04, color: ["#ffa8c4", "#ff8ab0", "#b8a8ff", "#8a6ae0"][land] });
    for k in 0..4 { solid_block(#{ x: 0.0, y: 0.07, z: -5.0 - k * 4.0, w: 9.8, h: 0.06, d: 0.18, color: "#ffffff" }); }
    for s in [-1, 1] {
        for k in 0..12 { solid_ball(#{ x: s * 5.25, y: 0.15, z: 2.0 - k * 1.9, size: 0.5, color: ["#ffd23f", "#ffffff"][k % 2] }); }
        // Benches, and posts for the lamps
        solid_block(#{ x: s * 6.5, y: 0.36, z: -12.8, w: 2.0, h: 0.72, d: 17.0, round: 0.1, color: ["#5fa8e8", "#6a3aa0", "#7a9ae0", "#4a3a9a"][land] }); solid_block(#{ x: s * 8.4, y: 0.8, z: -12.8, w: 2.0, h: 1.6, d: 17.0, round: 0.1, color: ["#4f98d8", "#5a2f90", "#6a8ad0", "#3f3288"][land] });
        for k in 0..3 { let z = -2.0 - k * 10.0; solid_can(#{ x: s * 5.8, y: 4.0, z: z, w: 0.24, h: 8.0, color: "#ffffff" }); solid_ball(#{ x: s * 5.8, y: 8.1, z: z, size: 0.5, color: "star" }); }
    }
    switch land {
        0 => {
            for i in 0..4 { solid_ball(#{ x: -24.0 + i * 16.0, y: -2.0, z: -42.0 - (i % 2) * 6.0, w: 26.0, h: 15.0 + (i % 2) * 5.0, d: 12.0, color: "#7fcf5f", look: "grass" }); }
            for q in [[-11.0, -20.0, 3.4], [11.5, -23.0, 4.2], [-15.0, -28.0, 5.0], [14.5, -14.0, 3.0]] { solid_tree(#{ x: q[0], y: 0.0, z: q[1], w: q[2], h: q[2] * 1.4, color: "#4fa84a", trunk: "#8a5a3f", seed: (q[2] * 10.0).to_int() }); }
            build_tent(0.0, -29.0, 11.0, 7.0);
        }
        1 => {
            // Inside the big top: striped cloth all around, up to its king pole
            for i in 0..17 { let a = -1.5708 + i * 0.19635; solid_block(#{ x: sin(a) * 19.0, y: 6.0, z: -8.0 - cos(a) * 19.0, w: 3.86, h: 16.0, d: 0.5, turn: -a * 57.2958, color: if i % 2 == 0 { "#c83a78" } else { "#ffe4ee" } }); solid_block(#{ x: sin(a) * 11.0, y: 17.0, z: -8.0 - cos(a) * 11.0, w: 3.86, h: 0.4, d: 18.0, turn: -a * 57.2958, tilt: 24, color: if i % 2 == 0 { "#a82a66" } else { "#ffcfe0" } }); }
            solid_can(#{ x: 0.0, y: 7.0, z: -24.5, w: 0.6, h: 16.0, color: "star" });
            for i in 0..5 { solid_star(#{ x: -6.0 + i * 3.0, y: 9.4 - abs(i - 2) * 0.7, z: -24.0, size: 1.2, d: 0.3, color: "star", look: "glow" }); }
        }
        3 => {
            solid_ball(#{ x: 9.0, y: 15.0, z: -48.0, size: 11.0, color: "#fff4cf", look: "glow" });
            for i in 0..4 { solid_ball(#{ x: -24.0 + i * 16.0, y: -2.0, z: -40.0 - (i % 2) * 5.0, w: 26.0, h: 13.0 + (i % 2) * 5.0, d: 12.0, color: "#2f3f88", look: "grass" }); }
            for i in 0..12 { let a = i * 0.5236; solid_ball(#{ x: -7.5 + sin(a) * 4.0, y: 6.4 + cos(a) * 4.0, z: -30.0, size: 1.1, color: ["#ff8ab0", "#8fe0ff", "#ffd23f"][i % 3], look: "glow" }); solid_can(#{ x: -7.5 + sin(a) * 2.0, y: 6.4 + cos(a) * 2.0, z: -30.2, w: 0.12, h: 4.0, roll: a * 57.2958, color: "#b8b0ff" }); }
            for s in [-1, 1] { solid_can(#{ x: -7.5 + s * 1.4, y: 3.0, z: -30.6, w: 0.3, h: 7.0, roll: -s * 22, color: "#b8b0ff" }); }
            for q in [[-10.5, -17.0, 2.2, "#8fe8ff"], [11.0, -20.0, 2.8, "#ff9ec4"], [10.0, -12.0, 1.6, "#ffd86a"]] { grow_glowcap(q[0], 0.0, q[1], q[2], q[2] * 1.7, 0.3, "#dfe4ff", q[3], "glow"); }
            build_tent(5.0, -32.0, 8.0, 6.0);
        }
        _ => {}
    }
}
// A round tent with stripes, a pointed roof, and a flag
fn build_tent(x, z, w, h) {
    for i in 0..16 { let a = i * 0.3927; let c = if i % 2 == 0 { "#ff5f8f" } else { "#fff6fb" }; solid_block(#{ x: x + sin(a) * w * 0.48, y: h * 0.28, z: z + cos(a) * w * 0.48, w: w * 0.2, h: h * 0.56, d: 0.3, turn: a * 57.2958, color: c }); }
    solid_can(#{ x: x, y: h * 0.82, z: z, w: w * 1.12, h: h * 0.56, top: 0, color: "#ff5f8f" }); solid_can(#{ x: x, y: h * 0.58, z: z, w: w * 1.16, h: 0.3, color: "star" });
    solid_can(#{ x: x, y: h * 1.2, z: z, w: 0.14, h: 1.8, color: "#ffffff" }); solid_block(#{ x: x + 0.7, y: h * 1.2 + 0.6, z: z, w: 1.3, h: 0.6, d: 0.08, color: "star" });
}
