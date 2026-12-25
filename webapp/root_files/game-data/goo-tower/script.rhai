// Goo Tower. Places are in blocks, with 7.2 across the view: x from the middle, and y down from the top of the stand.
// `things` are what `physics` moves: the stands first, then the blocks that were dropped.

fn across() { 7.2 }

// Each kind's width and height. Kind 3 is a ball.
fn shape(k) { [[1.15, 1.15], [2.0, 0.85], [0.85, 1.7], [1.1, 1.1], [1.55, 1.55], [2.7, 0.65]][k] }

fn start(puzzle) {
    let game = #{ stage: 1, things: [], stands: 1, goals: [], queue: [], held: -1, turned: false, x: 0.0, aim: false, wait: 0.0, still: 0.0, hearts: 3, lift: 0.0, phase: "play" };
    game.set_stage();
    game
}

// Which blocks there are, and what they stand on. (See Levels in Fabric Creator Web)
fn make(plan) {
    let n = plan.number;
    // Each shape comes along by itself first
    let kinds = switch n { 1 => [0, 1], 2 => [1, 2], 3 => [0, 1, 3], 4 => [0, 1, 4], 5 => [2, 5, 0], _ => () };
    if kinds == () {
        // Something wide to build on, one or two others, and now and then the round goo
        kinds = [if random(2) == 0 { 1 } else { 5 }];
        let others = shuffled([0, 1, 2, 4, 5].filter(|k| k != kinds[0]));
        for i in 0..(if n > 8 && random(2) == 0 { 3 } else { 2 }) { kinds.push(others[i]); }
        if plan.ball { kinds.push(3); }
    }
    let wide = plan.wide;
    let side = if random(2) == 0 { 1 } else { -1 };
    // [middle, width, how far its top is below the first one's]
    let stands = switch if n < 4 { "one" } else { plan.stand } {
        "two" => [[-1.55, 2.1, 0.0], [1.55, 2.1, 0.0]],
        "big and small" => [[side * -1.05, 2.9, 0.0], [side * 1.95, 1.6, 0.0]],
        "step" => [[side * -0.95, 2.3, 0.0], [side * 1.3, 2.2, 0.65]],
        "valley" => [[-1.85, 1.3, 0.0], [0.0, 2.4, 0.65], [1.85, 1.3, 0.0]],
        "three" => [[-2.1, 1.55, 0.0], [0.0, 1.55, 0.0], [2.1, 1.55, 0.0]],
        _ => [[0.0, wide, 0.0]]
    };
    #{ kinds: kinds, stands: stands }
}

fn set_stage() {
    let n = this.stage;
    let level = make_level(n);
    let kinds = level.kinds;
    let much = min(5 + n / 2, 12);
    this.goals = [];
    for i in 0..kinds.len() {
        // (Only ever one ball, since hardly anything rests on it)
        let count = much / kinds.len() + (if i < much % kinds.len() { 1 } else { 0 });
        this.goals.push(#{ k: kinds[i], want: if kinds[i] == 3 { 1 } else { count } });
    }
    let all = [];
    for g in this.goals { for i in 0..g.want { all.push(g.k); } }
    // The round goo comes last.
    this.queue = shuffled(all.filter(|k| k != 3));
    this.queue += all.filter(|k| k == 3);
    this.things = [];
    for s in level.stands { this.things.push(#{ x: s[0], y: 0.3 + s[2], w: s[1], h: 0.6, fixed: true, grip: 0.9 }); }
    this.stands = this.things.len();
    this.hearts = 3;
    this.lift = 0.0;
    this.x = 0.0;
    this.phase = "play";
    this.wait = 0.0;
    this.still = 0.0;
    this.held = -1;
    this.take_next();
}

fn take_next() {
    this.turned = false;
    this.held = if this.queue.len() > 0 { this.queue.remove(0) } else { -1 };
}

fn count_on(k) {
    let n = 0;
    for t in this.things { if t.k == k { n += 1; } }
    n
}

fn size_held() {
    let s = shape(this.held);
    if this.turned { [s[1], s[0]] } else { s }
}

// The highest place anything reaches, not counting what's still falling
fn top() {
    let top = 0.0;
    for t in this.things { if t.k != () && t.touches != () && t.touches.len() > 0 { top = min(top, t.y - max(t.w, t.h) / 2.0); } }
    top
}

fn held_y() { this.top() - 2.1 }

/* ---- Playing ---- */

fn place(x) {
    let half = this.size_held()[0] / 2.0;
    this.x = limit((x - 0.5) * across(), half - 3.5, 3.5 - half);
}

fn ready() { this.phase == "play" && this.held >= 0 && this.wait <= 0.0 }

fn on_press(x, y) {
    if this.phase != "play" { this.go_on(); return true; }
    if !this.ready() { return true; }
    this.aim = true;
    this.place(x);
    true
}
fn on_move(x, y) { if this.aim { this.place(x); } true }
fn on_release(x, y) { if this.aim { this.aim = false; this.place(x); this.drop_it(); } true }

fn on_button(id) { this.turn_it(); true }

fn turn_it() {
    if !this.ready() || this.held == 3 { return; }
    this.turned = !this.turned;
    this.place(this.x / across() + 0.5);
    sound("turn");
}

fn on_key(key) {
    if this.phase != "play" { if key == " " || key == "Enter" { this.go_on(); return true; } return false; }
    switch key {
        "ArrowLeft" | "a" => this.place((this.x - 0.22) / across() + 0.5),
        "ArrowRight" | "d" => this.place((this.x + 0.22) / across() + 0.5),
        "ArrowUp" | "w" => this.turn_it(),
        " " | "Enter" | "ArrowDown" | "s" => { if this.ready() { this.drop_it(); } }
        _ => return false
    }
    true
}

fn drop_it() {
    let s = this.size_held();
    this.things.push(#{ k: this.held, x: this.x, y: this.held_y(), w: s[0], h: s[1], ball: this.held == 3, angle: 0.0, vx: 0.0, vy: 0.0, spin: 0.0, bounce: 0.12, grip: if this.held == 3 { 1.0 } else { 0.85 }, side: this.turned, landed: false });
    this.held = -1;
    this.wait = 0.75;
    this.still = 0.0;
    sound("drop");
}

fn on_frame(seconds) {
    seconds = min(seconds, 0.05);
    if demo() { this.demo_build(seconds); }
    if this.phase != "play" { return false; }
    if this.wait > 0.0 {
        this.wait -= seconds;
        if this.wait <= 0.0 { this.take_next(); if this.held >= 0 { this.place(this.x / across() + 0.5); } }
    }
    let to = max(-this.top() - 3.1, 0.0);
    let moving = abs(to - this.lift) > 0.01;
    this.lift += (to - this.lift) * min(seconds * 4.0, 1.0);
    // (A tower that has come to rest is left alone until something is dropped)
    if this.still < 1.0 {
        moving = true;
        this.things = physics(this.things, 13.0, seconds);
        let fastest = 0.0;
        let i = this.stands;
        while i < this.things.len() {
            let t = this.things[i];
            if !t.landed && t.touches.len() > 0 { this.things[i].landed = true; sound("land"); }
            if t.y > 2.6 {
                this.things.remove(i);
                this.lose_one(t);
                if this.phase != "play" { return true; }
                continue;
            }
            if t.ball && t.touches.len() > 0 {
                // Soft goo doesn't roll for long.
                this.things[i].vx *= 1.0 - 4.0 * seconds;
                this.things[i].spin *= 1.0 - 4.0 * seconds;
            }
            fastest = max(fastest, max(distance(0, 0, t.vx, t.vy), abs(t.spin) / 60.0));
            i += 1;
        }
        this.still = if fastest < 0.09 { this.still + seconds } else { 0.0 };
    }
    if this.still >= 1.0 && this.held < 0 && this.queue.len() == 0 && this.wait <= 0.0 {
        this.phase = "won";
        sound("win");
        for i in 0..6 { burst(0.15 + i * 0.14, 0.5 + (i % 2) * 0.2, "k" + i, 16); }
        return true;
    }
    moving || this.wait > 0.0
}

fn lose_one(t) {
    this.hearts -= 1;
    let at = this.queue.index_of(3);
    if t.k == 3 || at < 0 { this.queue.push(t.k); } else { this.queue.insert(at, t.k); }
    if this.held < 0 && this.wait <= 0.0 { this.wait = 0.4; }
    shake(0.4);
    sound("ouch");
    burst(limit(0.5 + t.x / across(), 0.05, 0.95), 1.5, "k" + t.k, 14);
    if this.hearts < 1 { this.phase = "lost"; sound("lose"); }
}

fn go_on() {
    if this.phase == "won" { this.stage += 1; }
    this.set_stage();
}

fn finished() { false }

fn status() {
    let left = this.queue.len() + (if this.held >= 0 { 1 } else { 0 });
    "Level " + this.stage + ". " + left + " blocks left. Hearts: " + this.hearts
}

/* ---- A demo ---- */

// Each block is moved over the lowest place that carries it well, turned when it lies better that way, and dropped. It begins at the fifth
// level, and again after ten
fn demo_build(seconds) {
    if this.auto == () || this.stage > 13 { this.demo_fresh(); this.stage = 5; this.set_stage(); this.auto = #{ t: 0.0 }; }
    if this.demo_wait(seconds, this.phase != "play", 3.5) { this.go_on(); }
    if !this.ready() || (this.queue.len() + 1 < 99 && this.still < 0.35 && this.things.len() > this.stands) { return; }
    if this.auto.to == () {
        // (One of the places is tried out each moment, so none takes long: the dozen that look best, and the rest while nothing holds)
        if this.auto.ways == () { this.auto.ways = this.demo_places(); this.auto.best = 99.0; this.auto.tried = 0; this.auto.like = [0.0, false]; this.aim = true; return; }
        if this.auto.ways.len() > 0 && (this.auto.tried < 12 || this.auto.best > 0.4) {
            this.auto.tried += 1;
            let way = this.auto.ways.remove(0); let bad = this.demo_try(way) - way[2] * 0.15;
            // (Not where one like it has just fallen)
            let last = this.auto.last; if last != () && this.hearts < this.auto.had && last[1] == way[1] && abs(last[0] - way[0]) < 0.6 { bad += 2.0; }
            if bad < this.auto.best { this.auto.best = bad; this.auto.like = way; }
            return;
        }
        this.auto.to = this.auto.like; this.auto.ways = (); this.auto.rest = 0.0;
    }
    let to = this.auto.to;
    if to[1] != this.turned { this.auto.rest += seconds; if this.auto.rest > 0.4 { this.turn_it(); this.auto.rest = 0.0; } return; }
    let by = to[0] - this.x;
    if abs(by) > 0.01 { this.x += limit(by, -4.5 * seconds, 4.5 * seconds); return; }
    this.auto.rest += seconds;
    if this.auto.rest > 0.45 { this.aim = false; this.auto.last = to; this.auto.had = this.hearts; this.drop_it(); this.auto.to = (); }
}
// The best places for the block that's held, as [x, turned, how good it looks, how high]
fn demo_places() {
    let s = shape(this.held); let all = [];
    for turned in if this.held == 3 || s[0] == s[1] { [false] } else { [false, true] } {
        let w = if turned { s[1] } else { s[0] }; let h = if turned { s[0] } else { s[1] };
        for i in 0..29 {
            let x = -3.08 + i * 0.22;
            if abs(x) + w / 2.0 > 3.5 { continue; }
            // How high it would lie, and how much of it on either side lies on something that high.
            // (Measured a little wider than it is, as it would tip over on the edge of the next one)
            let tops = [];
            for k in 0..7 {
                let px = x + (k - 3) * (w + 0.06) * 0.167; let top = 9.0;
                for t in this.things { let half = if t.k == () { t.w / 2.0 } else { let a = t.angle * 0.01745; (abs(cos(a)) * t.w + abs(sin(a)) * t.h) / 2.0 }; if abs(t.x - px) < half { let tall = if t.k == () { t.h / 2.0 } else { let a = t.angle * 0.01745; (abs(cos(a)) * t.h + abs(sin(a)) * t.w) / 2.0 }; top = min(top, t.y - tall); } }
                tops.push(top);
            }
            let high = 9.0; for t in tops { high = min(high, t); }
            if high > 8.0 { continue; }
            let left = 0; let right = 0; for k in 0..7 { if tops[k] - high < 0.09 { if k < 3 { left += 1; } else if k > 3 { right += 1; } } }
            let good = high * 1.2 + min(left, right) * 1.3 + (left + right) * 0.25 - h * 0.35 - abs(x) * 0.05;
            all.push([x, turned, good, high]);
        }
    }
    all.sort(|a, b| if a[2] > b[2] { -1 } else if a[2] < b[2] { 1 } else { 0 });
    all
}
// How much would move, were it dropped there
fn demo_try(way) {
    let s = shape(this.held); let w = if way[1] { s[1] } else { s[0] }; let h = if way[1] { s[0] } else { s[1] };
    let all = this.things; let ball = this.held == 3;
    all.push(#{ k: this.held, x: way[0], y: way[3] - h / 2.0 - 0.2, w: w, h: h, ball: ball, angle: 0.0, vx: 0.0, vy: sqrt(max(way[3] - h / 2.0 - 0.2 - this.held_y(), 0.3) * 26.0), spin: 0.0, bounce: 0.12, grip: if ball { 1.0 } else { 0.85 }, side: way[1], landed: false });
    for i in 0..45 { all = physics(all, 13.0, 0.04); if ball { let n = all.len() - 1; all[n].vx *= 0.84; all[n].spin *= 0.84; } }
    let bad = 0.0;
    for i in this.stands..all.len() {
        let t = all[i]; let was = if i < this.things.len() { this.things[i] } else { #{ x: way[0], angle: 0.0, y: t.y } };
        bad += abs(t.x - was.x) + abs(t.y - was.y) + distance(0, 0, t.vx, t.vy); if !ball || i < this.things.len() { bad += abs(t.angle - was.angle) / 40.0; }
    }
    bad
}

/* ---- Drawing. The scene is flat on: its x is the view's x - 0.5, and its y is 0.8 - the view's y. ---- */

fn view_x(x) { 0.5 + x / across() }
fn view_y(y) { 1.24 + (y + this.lift) / across() }

fn solid_at(kind, x, y, z, w, h, d, round, color, look) {
    let map = #{ x: x - 0.5, y: 0.8 - y, z: z, w: w, h: h, d: d, round: round, color: color, look: look };
    if kind == "ball" { solid_ball(map); } else { solid_block(map); }
}

fn draw_block(name, k, x, y, w, h, angle, scale, mood) {
    let map = #{ x: x - 0.5, y: 0.8 - y, z: 0, w: w * scale, h: h * scale, d: 0.7 * scale, round: 0.2 * scale, roll: angle, color: fade("k" + k, 0.9), look: "jelly" };
    if k == 3 { map.d = map.w; solid_ball(map); } else { solid_block(map); }
    let face = min(min(w, h) * 0.78, 0.85) * scale;
    face = face * 1.7;
    goo(#{ name: name, body: false, loose: 0, x: x - face / 2.0, y: y - face * 0.5, size: face, turn: angle, color: "k" + k, mood: mood });
}

// What the tower stands on: more of it, already built, down past the bottom of the view. Its top row fills the stand.
fn draw_base(i, t) {
    let top = t.y - t.h / 2.0;
    for r in 0..7 {
        let high = if r == 0 { t.h } else { [0.0, 1.05, 0.7, 1.2, 0.65, 1.05, 0.8][r] };
        let wide = if r == 0 { t.w } else { t.w * [0.0, 0.8, 0.95, 0.72, 0.9, 0.78, 0.92][r] };
        let many = max((wide / high / (if high > 0.9 { 1.25 } else { 2.6 }) + 0.5).to_int(), 1);
        for n in 0..many {
            let k = [5, 0, 1, 4, 2][(i * 2 + r + n * 3) % 5];
            draw_block("base" + i + "-" + r + "-" + n, k, view_x(t.x - wide / 2.0 + wide * (n + 0.5) / many), this.view_y(top + high / 2.0), wide / many, high, 0.0, 1.0 / across(), "happy");
        }
        top += high;
    }
}

fn theme() { #{ button_ink: "ink" } }
fn draw() {
    camera_flat(0, 0, 10, 0, 0, 0, 1);
    sky("sky", "haze");
    let low = this.lift / across();
    // Hills further away move less as the tower goes up
    solid_at("ball", 0.15, 1.62 + low * 0.3, -4, 1.0, 0.9, 0.5, 0, "leaves", "grass");
    solid_at("ball", 0.9, 1.66 + low * 0.3, -4.5, 1.1, 1.1, 0.5, 0, "grass", "grass");
    for i in 0..5 {
        let x = [0.04, 0.17, 0.8, 0.9, 0.99][i];
        let y = [1.2, 1.17, 1.13, 1.1, 1.16][i] + low * 0.3;
        solid_tree(#{ x: x - 0.5, y: 0.69 - y, z: -2.5, w: 0.15, h: 0.22, color: "leaves", trunk: "dark_wood", seed: i });
    }
    solid_at("ball", 0.5, 1.75 + low, -1.5, 1.6, 0.6, 0.6, 0, "grass", "grass");
    // (And past the view's sides and bottom, for full screen)
    for i in 0..6 {
        let x = [-2.0, -1.2, -0.5, 1.6, 2.3, 3.1][i];
        solid_at("ball", x, [1.75, 1.66, 1.78, 1.74, 1.62, 1.78][i] + low * 0.3, -4.2 + (i % 2) * 0.3, 1.3, 1.0, 0.5, 0, if i % 2 == 0 { "leaves" } else { "grass" }, "grass");
        for j in 0..2 {
            let y = [1.75, 1.66, 1.78, 1.74, 1.62, 1.78][i] - 0.57 + j * 0.015 + low * 0.3;
            solid_tree(#{ x: x - 0.6 + j * 0.25, y: 0.69 - y, z: -2.5, w: 0.15, h: 0.22, color: "leaves", trunk: "dark_wood", seed: i * 2 + j + 7 });
        }
    }
    solid_at("block", 0.5, 3.1 + low * 0.3, -3.5, 7.0, 2.6, 0.2, 0, "grass", "grass");

    for i in 0..this.stands {
        let t = this.things[i];
        this.draw_base(i, t);
    }
    let scale = 1.0 / across();
    for i in this.stands..this.things.len() {
        let t = this.things[i];
        let fast = distance(0, 0, t.vx, t.vy) > 1.2 || abs(t.spin) > 50.0;
        draw_block("block" + i, t.k, view_x(t.x), this.view_y(t.y), t.w, t.h, t.angle, scale, if fast { "worried" } else { "happy" });
    }
    if this.held >= 0 && this.phase == "play" {
        let s = this.size_held();
        let y = this.view_y(this.held_y());
        let w = s[0] * scale;
        let under = y + s[1] * scale / 2.0;
        // The way down, as far as the first thing it would land on
        let land = 1.215 + low;
        for t in this.things {
            if abs(t.x - this.x) < (t.w + s[0]) / 2.0 - 0.02 { let top = this.view_y(t.y) - t.h * scale / 2.0; if top > under - 0.01 { land = min(land, top); } }
        }
        let tall = max(land - under, 0.0);
        plain_rect(view_x(this.x) - w / 2.0, under, w, tall, fade("k" + this.held, 0.16));
        for side in [-1, 1] { for i in 0..(tall / 0.034).to_int() { plain_oval(view_x(this.x) + side * w / 2.0 - 0.005, under + 0.012 + i * 0.034, 0.01, 0.01, fade("k" + this.held, 0.75)); } }
        rect(view_x(this.x) - w / 2.0, land - 0.012, w, 0.012, 0.006, "k" + this.held);
        draw_block("held", this.held, view_x(this.x), y, s[0], s[1], 0.0, scale, "happy");
    }

    /* Over the scene */
    rect(0.03, 0.03, 0.72, 0.17, 0.04, "panel");
    text("Level " + this.stage, 0.39, 0.063, 0.046, "ink");
    let wide = 0.72 / this.goals.len();
    for i in 0..this.goals.len() {
        let g = this.goals[i];
        let x = 0.03 + wide * (i + 0.5);
        let s = shape(g.k);
        let big = 0.062 / max(s[0], s[1]);
        let r = if g.k == 3 { 0.031 } else { 0.012 };
        rect(x - 0.034 - s[0] * big / 2.0, 0.14 - s[1] * big / 2.0, s[0] * big, s[1] * big, r, "k" + g.k);
        let on = this.count_on(g.k);
        text("" + on + "/" + g.want, x + 0.04, 0.142, 0.042, if on >= g.want { "done" } else { "ink" });
    }
    rect(0.79, 0.03, 0.18, 0.39, 0.04, "panel");
    text("Next", 0.88, 0.06, 0.04, "ink");
    for i in 0..min(this.queue.len(), 3) {
        let k = this.queue[i];
        let s = shape(k);
        let big = if i == 0 { 0.05 } else { 0.036 };
        rect(0.88 - s[0] * big / 2.0, 0.145 + i * 0.1 - s[1] * big / 2.0, s[0] * big, s[1] * big, if k == 3 { big / 2.0 } else { 0.012 }, "k" + k);
    }
    if this.queue.len() > 3 { text("+" + (this.queue.len() - 3), 0.88, 0.391, 0.034, "ink"); }
    for i in 0..3 { picture("heart", 0.04 + i * 0.075, 0.215, 0.066, 0.066, if i < this.hearts { "heart" } else { "slot" }, 0); }

    if this.phase != "play" {
        let won = this.phase == "won";
        draw_card(#{ title: if won { "Level " + this.stage + " done!" } else { "It fell down" }, good: won, goo: if won { "k0" } else { "k1" } }, [["", if won { "Next level" } else { "Try again" }]]);
    }
}
