// Goo Riders: a goo races along a bridge in 3D. `far` is how far it has come, which is towards -Z in the scene.
// Lanes are -1, 0, and 1. `things` are what's on the bridge ahead: #{ kind, at, lane }, nearest first.
// A "roller" goes to and fro between its lane and `other`, which is always the lane beside it. A
// "boulder" comes the other way, and `at` is where they meet. `fly` is how much longer a balloon carries the goo.

fn start(puzzle) {
    let game = #{
        far: 0.0, speed: pace_of().speed, lane: 0, x: 0.0, y: 0.0, up: 0.0, duck: 0.0,
        size: 3, safe: 0.0, bubble: false, magnet: 0.0, stars: 0,
        things: [], gaps: [], next: 16.0, rows: 0, from: (), over: false, ended: 0.0, goal: goal_of(0), goals: 0, had: 0, fly: 0.0
    };
    game.build();
    game
}

fn wide() { 1.35 }
// How fast it is. (A demo has its own)
fn pace_of() { if demo() { #{ speed: 11.0, fastest: 17.0 } } else { level() } }

// Every 240 meters the way leads into another land, with its own colors
fn land_long() { 240.0 }
fn land_at(at) { max((at / land_long()).to_int(), 0) % 4 }
fn land_name(n) { ["The Goo Falls", "Sunset Canyon", "The Snowy Cliffs", "Candy Night"][n] }
// What there is to do in each land, for 10 more stars: grab stars, grab high ones, get out of the way late, or bump into nothing
fn goal_of(n) { let more = n / 4; let all = [["star", 15 + more * 5], ["high_star", 6 + more * 2], ["close", 2 + more], ["clean", 1]]; #{ kind: all[n % 4][0], many: all[n % 4][1], got: 0, state: "" } }
fn goal_words(goal) { if goal.kind == "clean" { return "No bumps here"; } let what = switch goal.kind { "star" => "Stars: ", "high_star" => "High stars: ", _ => "Close ones: " }; what + min(goal.got, goal.many) + " of " + goal.many }
fn land_now() { max((this.far / land_long()).to_int(), 0) }
fn count(kind) {
    if this.goal == () || this.goal.kind != kind || this.goal.state != "" { return; }
    this.goal.got += 1;
    if this.goal.got < this.goal.many { return; }
    this.goal.state = "done"; this.goals = (this.goals ?? 0) + 1; this.stars += 10;
    rise("Goal! +10", 0.5, 0.36, 0.085, "star"); sound("land"); sound("cheer"); this.cheers = 2.5;
}
// Splat, and on again from the start of the same land, with a bubble to help. What was gathered in it is gathered once more
fn ride_on() {
    this.top = this.score(); this.longest = this.meters();
    let at = this.land_now() * land_long();
    this.far = at; this.next = at + 16.0; this.things = []; this.gaps = []; this.rush = (); this.moved = -99.0; this.soon = 0.0;
    this.stars = this.had ?? 0; this.goals = this.goals_had ?? 0; this.goal = goal_of(this.land_now());
    this.size = 3; this.bubble = true; this.magnet = 0.0; this.fly = 0.0; this.safe = 0.0; this.y = 0.0; this.up = 0.0; this.duck = 0.0; this.lane = 0; this.x = 0.0; this.from = ();
    this.over = false; this.ended = 0.0; this.speed = min(pace_of().speed + at * 0.018, pace_of().fastest);
    this.build();
}
fn meters() { max(this.longest ?? 0, this.far.to_int()) }

fn tint(name, at) { let n = land_at(at); if n == 0 { name } else { name + n } }
// The color of the air, which changes little by little on the way in
fn air(name) {
    let part = (this.far % land_long()) / 14.0;
    if part >= 1.0 || this.far < land_long() { tint(name, this.far) } else { mix(tint(name, this.far - 20.0), tint(name, this.far), part) }
}

/* ---- What's ahead ---- */

fn put(kind, at, lane) { this.things.push(#{ kind: kind, at: at, lane: lane }); }

fn star_line(at, lane) { for i in 0..4 { this.put("star", at + i * 1.3, lane); } }

// Adds rows of things ahead. Every row leaves a way past: a free lane, or something to jump or duck.
fn build() {
    while this.next < this.far + 62.0 {
        let at = this.next;
        let hard = min(this.rows / 40.0, 1.0);
        let pace = min(pace_of().speed + at * 0.018, pace_of().fastest);
        let free = random(3) - 1;
        if at % land_long() < 30.0 && at > 60.0 && this.rush != land_at(at) {
            // Each land begins with nothing but stars, and a spring to reach the high ones
            this.rush = land_at(at);
            let turn = if free == 0 { 1 } else { -free };
            this.star_line(at, free);
            this.star_line(at + 7.0, 0);
            this.star_line(at + 14.0, turn);
            if (at / land_long()).to_int() % 2 == 0 {
                // Every other land has a balloon there, and a long way of high stars to steer it along
                this.put("balloon", at + 21.0, turn);
                let lane = turn;
                for i in 0..15 { if i % 3 == 2 { lane = if lane == 0 { random(2) * 2 - 1 } else { 0 }; } this.put("high_star", at + 21.0 + pace * 0.27 * (i + 2), lane); }
                this.next += 24.0 + pace * 5.4;
                continue;
            }
            this.put("spring", at + 21.0, turn);
            for i in 0..5 { this.put("high_star", at + 21.0 + pace * 0.12 * (i + 1), turn); }
            this.next += 24.0 + pace * 1.4;
            continue;
        }
        let pick = random();
        if at > land_long() * 4.0 && this.rows % 5 == 2 {
            // From the fifth land on, boulders roll towards you, and from the ninth two side by side
            let lane = (free + 2) % 3 - 1;
            this.put("boulder", at, lane);
            if at > land_long() * 8.0 { this.put("boulder", at, (lane + 2) % 3 - 1); }
            this.star_line(at + 0.5, free);
        } else if this.rows % 9 == 6 {
            let gifts = ["drop", "magnet", "bubble"];
            this.put(gifts[random(3)], at, free);
            for lane in -1..2 { if lane != free { this.put("crate", at, lane); } }
        } else if pick < 0.16 {
            // A gap, with stars over it
            let long = pace * (0.2 + 0.1 * hard);
            this.gaps.push(#{ from: at, to: at + long });
            for i in 0..3 { this.put("high_star", at + long * i / 2.0, free); }
        } else if pick < 0.32 {
            this.put("beam", at, 0);
            this.star_line(at + 1.5, free);
        } else if pick < 0.45 {
            for lane in -1..2 { this.put("crate", at, lane); }
            this.put("high_star", at, free);
        } else if pick < 0.55 + 0.35 * hard {
            for lane in -1..2 { if lane != free { this.put(if random(2) == 0 { "rock" } else { "crate" }, at, lane); } }
            this.star_line(at + 0.5, free);
        } else if at > land_long() && pick < 0.72 + 0.1 * hard && free != 0 {
            this.things.push(#{ kind: "roller", at: at, lane: 0, other: -free, swing: random() * 6.0 });
            this.star_line(at + 0.5, free);
        } else {
            let lane = (free + 2) % 3 - 1;
            this.put(if random(2) == 0 { "rock" } else { "crate" }, at, lane);
            this.star_line(at + 0.5, free);
        }
        this.rows += 1;
        this.next += max(pace * (1.15 - 0.25 * hard), 8.0) + random() * 3.0;
    }
    while this.things.len() > 0 && this.things[0].at < this.far - 6.0 { this.things.remove(0); }
    while this.gaps.len() > 0 && this.gaps[0].to < this.far - 6.0 { this.gaps.remove(0); }
}

fn over_gap(at) {
    for gap in this.gaps { if at > gap.from && at < gap.to { return true; } }
    false
}

/* ---- Moving ---- */

fn steer(way) {
    if this.over { return false; }
    switch way {
        "left" | "right" => {
            let to = limit(this.lane + (if way == "left" { -1 } else { 1 }), -1, 1);
            if to == this.lane { return false; }
            this.moved = this.far;
            this.lane = to;
            sound("lane");
        }
        "up" => {
            // (Pressed just before landing, it jumps as soon as it's down)
            if this.y > 0.05 || this.up != 0.0 { this.soon = 0.18; return true; }
            this.up = setting("jump");
            this.duck = 0.0;
            sound("jump");
        }
        _ => {
            this.duck = setting("duck");
            if this.y > 0.05 { this.up = min(this.up, -10.0); }
            sound("duck");
        }
    }
    true
}

fn on_press(x, y) { if this.over { return false; } this.from = [x, y]; true }

// A swipe counts as soon as it's long enough, without waiting for the finger to leave.
fn on_move(x, y) {
    if this.from == () { return false; }
    let dx = x - this.from[0];
    let dy = y - this.from[1];
    if max(abs(dx), abs(dy)) < 0.07 { return false; }
    this.from = ();
    this.steer(if abs(dx) > abs(dy) { if dx < 0.0 { "left" } else { "right" } } else if dy < 0.0 { "up" } else { "down" });
    true
}

fn on_release(x, y) {
    if this.from == () { return false; }
    this.from = ();
    this.steer(if x < 0.33 { "left" } else if x > 0.67 { "right" } else { "up" });
    true
}

fn on_key(key) {
    if this.over { return if this.ended >= 1.0 && this.done != true && (key == " " || key == "Enter") { this.on_spot("on") } else { false }; }
    let way = switch key {
        "ArrowLeft" | "a" => "left", "ArrowRight" | "d" => "right",
        "ArrowUp" | "w" | " " => "up", "ArrowDown" | "s" => "down", _ => return false
    };
    this.steer(way);
    true
}

/* ---- Riding ---- */

fn show_at(x, y, at, color, many) {
    this.look();
    let spot = on_screen(x, y, -at);
    if spot != () { burst(spot.x, spot.y, color, many); }
}

fn hurt() {
    if this.safe > 0.0 { return; }
    this.show_at(this.x, this.y + 0.5, this.far, if this.bubble { "bubble" } else { "goo" }, 22);
    shake(0.6);
    this.safe = 1.3;
    if this.goal != () && this.goal.kind == "clean" { this.goal.state = "missed"; }
    if this.bubble { this.bubble = false; sound("hit"); return; }
    this.size -= 1;
    if this.size > 0 { sound("hit"); return; }
    this.over = true;
    sound("splat");
}

fn x_of(t) { if t.kind == "roller" { (t.lane + (t.other - t.lane) * (0.5 + 0.5 * sin(this.far * 0.22 + t.swing))) * wide() } else { t.lane * wide() } }

fn meet(thing) {
    let x = this.x_of(thing);
    let here = abs(x - this.x) < 0.75;
    switch thing.kind {
        "star" | "high_star" => {
            let high = if thing.kind == "star" { 0.0 } else { 1.1 };
            if this.magnet <= 0.0 && (!here || abs(this.y - high) > 0.85) { return false; }
            this.stars += 1;
            this.count("star"); if thing.kind == "high_star" { this.count("high_star"); }
            this.show_at(if this.magnet > 0.0 { this.x } else { thing.lane * wide() }, high + 0.6, thing.at, "star", 5);
            sound("star");
            true
        }
        "drop" | "magnet" | "bubble" => {
            if !here || this.y > 1.0 { return false; }
            switch thing.kind {
                "drop" => { if this.size < 3 { this.size += 1; } else { this.stars += 5; } }
                "magnet" => { this.magnet = setting("magnet"); }
                _ => { this.bubble = true; }
            }
            this.show_at(this.x, 0.8, thing.at, thing.kind, 18);
            sound("gift");
            true
        }
        "spring" => {
            if !here || this.y > 0.5 { return false; }
            this.up = setting("jump") * 1.2; this.duck = 0.0;
            this.show_at(this.x, 0.3, thing.at, "magnet", 14);
            sound("spring");
            false
        }
        "balloon" => {
            if !here || this.y > 1.0 { return false; }
            this.fly = 4.4; this.duck = 0.0;
            this.show_at(this.x, 0.8, thing.at, "magnet", 18);
            rise("Up we go!", 0.5, 0.45, 0.085, "star"); sound("spring");
            true
        }
        "beam" => { if this.duck <= 0.0 && this.y < 1.9 { this.hurt(); } false }
        _ => {
            if !here {
                // Out of its way at the last moment
                if abs(x - this.x) < 1.5 && this.safe <= 0.0 && this.far - (this.moved ?? -99.0) < this.speed * 0.32 {
                    this.stars += 2; this.moved = -99.0;
                    this.count("close");
                    rise("Close! +2", 0.5, 0.62, 0.07, "star");
                    this.cheers = 1.2;
                    sound("close");
                }
                return false;
            }
            if thing.kind == "crate" && this.y > 0.55 { return false; }
            let broken = this.safe <= 0.0;
            this.hurt();
            broken
        }
    }
}

fn on_frame(seconds) {
    if demo() { if this.auto == () { this.demo_fresh(); } if this.demo_wait(seconds, this.over, 3.5) { this.on_spot("on"); } this.demo_ride(); }
    if this.over {
        this.ended += seconds;
        this.y = max(this.y - seconds * 3.0, 0.0);
        return this.ended < 1.0;
    }
    seconds = min(seconds, 0.05);
    this.speed = min(pace_of().speed + this.far * 0.018, pace_of().fastest);
    this.cheers = max((this.cheers ?? 0.0) - seconds, 0.0);
    let was = this.far;
    this.far += this.speed * seconds;
    if (was / land_long()).to_int() < (this.far / land_long()).to_int() {
        this.count("clean");
        this.goal = goal_of(this.land_now()); this.had = this.stars; this.goals_had = this.goals ?? 0;
        rise(land_name(land_at(this.far)), 0.5, 0.45, 0.085, "star"); sound("land"); sound("cheer"); this.cheers = 2.5;
    }
    this.soon = max((this.soon ?? 0.0) - seconds, 0.0);
    this.duck = max(this.duck - seconds, 0.0);
    this.safe = max(this.safe - seconds, 0.0);
    this.magnet = max(this.magnet - seconds, 0.0);
    let to = this.lane * wide();
    this.x += limit(to - this.x, -9.0 * seconds, 9.0 * seconds);

    this.up -= setting("gravity") * seconds;
    this.y += this.up * seconds;
    if (this.fly ?? 0.0) > 0.0 {
        this.fly -= seconds;
        this.y = max(this.y, 0.0) + limit(1.7 - this.y, -4.0 * seconds, 4.0 * seconds); this.up = 0.0;
        if this.fly <= 0.0 { this.safe = max(this.safe, 0.5); sound("lane"); }
    }
    let floor = this.safe > 0.0 || !this.over_gap(this.far);
    if this.y <= 0.0 && this.y > -0.45 && floor { this.y = 0.0; this.up = 0.0; if this.soon > 0.0 { this.soon = 0.0; this.steer("up"); } }
    if this.y < -1.2 {
        // It springs back out of a gap, a little smaller.
        this.hurt();
        this.y = 0.0;
        this.up = if this.over { 0.0 } else { setting("jump") };
    }
    let i = 0;
    while i < this.things.len() && this.things[i].at <= this.far + 0.45 {
        if this.things[i].at > was + 0.45 && !this.over && this.meet(this.things[i]) { this.things.remove(i); } else { i += 1; }
    }
    this.build();
    true
}

// (Riding on never makes it less)
fn score() { max(this.top ?? 0, this.far.to_int() + this.stars * 10) }

fn buttons() { [["on", "Ride On"], ["done", "Finish", "Finish this ride"]] }
fn spots() { if this.over && this.ended >= 1.0 && this.done != true { card_spots(this.buttons()) } else { [] } }
fn on_spot(id) { sound("gift"); if id == "done" { this.done = true; } else { this.ride_on(); } "keep" }

fn finished() { if this.done == true { "You rode " + counted(this.meters(), "meter") + " and grabbed " + this.stars + (if this.stars == 1 { " star" } else { " stars" }) + (if (this.goals ?? 0) > 0 { ", with " + this.goals + (if this.goals == 1 { " goal." } else { " goals." }) } else { "." }) } else { false } }

fn status() {
    let has = "Stars: " + this.stars + ". Goo: " + this.size + " of 3";
    if this.bubble { has += ". Bubble"; }
    if this.magnet > 0.0 { has += ". Magnet"; }
    has
}

/* ---- A demo ---- */

// It looks half a second to a second ahead: over to the lane with the most to grab and nothing in the way, over crates and gaps, and under beams
fn demo_ride() {
    if this.over || this.y < -0.05 { return; }
    let far = this.far; let pace = this.speed; let soon = pace * 0.95; let low = this.y < 0.05;
    let cost = [0.0, 0.0, 0.0]; let jump = false; let duck = false; let first = 99.0;
    for t in this.things {
        let left = t.at - far;
        if left < -0.4 { continue; }
        if left > soon + 3.0 { break; }
        switch t.kind {
            "beam" => if left - 0.45 < pace * 0.16 { duck = true; },
            "star" => cost[t.lane + 1] -= 1.0,
            "high_star" => { cost[t.lane + 1] -= 1.5; if t.lane == this.lane && left > pace * 0.2 && left < pace * 0.4 { jump = true; } }
            "drop" | "magnet" | "bubble" | "spring" | "balloon" => cost[t.lane + 1] -= 6.0,
            _ => if left < soon {
                first = min(first, left);
                for l in 0..3 {
                    let there = if t.kind == "roller" { (l == 1 || l - 1 == t.other) } else { l - 1 == t.lane };
                    if there { cost[l] += if t.kind == "crate" { 7.0 } else { 30.0 }; if t.kind == "crate" && l - 1 == this.lane && left - 0.45 < pace * 0.26 { jump = true; } }
                }
            }
        }
    }
    for g in this.gaps { if g.from > far && g.from - far < pace * 0.1 { jump = true; duck = false; } }
    let best = this.lane;
    for l in -1..2 { if cost[l + 1] + abs(l - this.lane) * 0.6 < cost[best + 1] + abs(best - this.lane) * 0.6 { best = l; } }
    // (One lane at a time, and only while there's room to)
    if best != this.lane && abs(this.x - this.lane * wide()) < 0.3 && first > pace * 0.2 { this.steer(if best < this.lane { "left" } else { "right" }); }
    if duck { if this.duck < 0.15 { this.steer("down"); } } else if jump && low && this.up <= 0.0 { this.steer("up"); }
}

/* ---- Drawing ---- */

fn look() {
    camera(this.x * 0.55, 3.5 + max(this.y, 0.0) * 0.25, -this.far + 4.6, this.x * 0.7, 0.7, -this.far - 4.0, 58);
    bend(sin(this.far * 0.012) * 0.0035, -0.0016);
}

fn tree(x, y, z, size, n) {
    let far = -z;
    solid_tree(#{ x: x, y: y, z: z, w: size * 1.7, h: size * 1.85, color: if n % 4 == 0 { tint("blossom", far) } else { tint("leaves", far) }, trunk: "dark_wood", seed: n });
}

// Goos sit and watch on an island beside the bridge, every so often, on one side and then the other. They're up for a jump, a
// close one, a goal, and a new land
fn stand_side(n) { if n % 2 == 0 { 1 } else { -1 } }
fn stand_near(z, side) { let n = (-z / 60.0).to_int(); stand_side(n) == side && abs(-z - n * 60.0 - 30.0) < 8.5 }
fn draw_stands() {
    let n = ((this.far + 27.0) / 60.0).to_int(); let at = n * 60.0 + 30.0;
    if at > this.far + 50.0 { return; }
    let side = stand_side(n); let x = side * 6.3;
    solid_can(#{ x: x, y: -5.6, z: -at, w: 7.4, h: 10.0, top: 1.12, color: tint("rock", at), look: "stone" });
    solid_can(#{ x: x, y: -0.6, z: -at, w: 8.6, h: 0.5, round: 0.22, color: tint("grass", at), look: "grass" });
    let up = (this.cheers ?? 0.0) > 0.0 || this.y > 0.5;
    draw_stand(#{ x: x - side * 0.6, y: -0.38, z: -at + 0.4, turn: side * -48, seats: 5, rows: 2, size: 1.05, color: "magnet", key: n % 4, glad: if up { 1.0 } else { 0.25 }, sad: this.safe > 0.6 && !up });
}

// Rocky islands, trees, and falls of goo on both sides.
fn scenery() {
    let first = (this.far / 7.0).to_int() - 1;
    for n in first..first + 11 {
        for side in [-1, 1] {
            let k = n * 2 + (side + 1) / 2;
            let x = side * (5.6 + luck(k) * 3.5);
            let z = -(n * 7.0 + luck(k + 50) * 3.0);
            if stand_near(z, side) { continue; }
            let top = -2.2 + luck(k + 90) * 3.0;
            let size = 3.4 + luck(k + 20) * 2.4;
            solid_can(#{ x: x, y: top - 5.0, z: z, w: size, h: 10.0, top: 1.25, color: tint("rock", -z), look: "stone" });
            solid_can(#{ x: x, y: top + 0.1, z: z, w: size * 1.32, h: 0.55, round: 0.25, color: tint("grass", -z), look: "grass" });
            tree(x + side * 0.3, top + 0.3, z, 1.1 + luck(k + 33) * 0.9, k);
            if k % 2 == 0 { solid_ball(#{ x: x - side * size * 0.42, y: top + 0.5, z: z + 0.8, w: 0.9, h: 0.6, color: tint("rock", -z), look: "stone" }); }
            if k % 3 == 0 {
                // A cliff behind, with goo pouring over it
                let high = 7.0 + luck(k + 70) * 4.0;
                solid_block(#{ x: side * 15.0, y: high / 2 - 6.0, z: z - 2.0, w: 7.0, h: high + 6.0, d: 9.0, round: 1.2, color: tint("rock", -z), look: "stone" });
                solid_block(#{ x: side * 15.0, y: high - 2.8, z: z - 2.0, w: 7.6, h: 0.9, d: 9.6, round: 0.4, color: tint("grass", -z), look: "grass" });
                solid_block(#{ x: side * 14.2, y: high / 2 - 5.9, z: z + 2.45, w: 3.2, h: high + 6.4, d: 0.5, round: 0.2, color: tint("falls", -z), look: "water", flow: this.far * 0.12 });
                solid_block(#{ x: side * 11.35, y: high / 2 - 5.9, z: z - 2.0, w: 0.5, h: high + 6.4, d: 3.6, round: 0.2, color: tint("falls", -z), look: "water", flow: this.far * 0.12 });
            }
        }
    }
    solid_block(#{ x: 0, y: -8.0, z: -this.far - 30.0, w: 90, h: 0.5, d: 110, color: this.air("falls"), look: "water", flow: this.far * 0.04 });
}

fn bridge() {
    let first = (this.far / 0.8).to_int() - 5;
    let side = wide() * 1.5 + 0.12;
    for n in first..first + 76 {
        let at = n * 0.8;
        if this.over_gap(at) { continue; }
        solid_block(#{ x: (luck(n) - 0.5) * 0.08, y: -0.09 - luck(n + 9) * 0.03, z: -at, w: side * 2.0 + 0.1, h: 0.16, d: 0.74, turn: (luck(n + 4) - 0.5) * 1.6, color: if luck(n + 2) > 0.72 { "dark_wood" } else { "wood" }, look: "wood" });
        if n % 4 != 0 { continue; }
        for s in [-1, 1] {
            solid_can(#{ x: s * side, y: 0.28, z: -at, w: 0.17, h: 0.95, color: "dark_wood", look: "wood" });
            solid_block(#{ x: s * side, y: 0.62, z: -at - 1.6, w: 0.1, h: 0.14, d: 3.25, color: "wood", look: "wood" });
            if n % 12 == 0 { solid_can(#{ x: s * side * 0.8, y: -4.2, z: -at, w: 0.36, h: 8.0, color: "dark_wood", look: "wood" }); }
        }
        // Goo has run over the rail here and there.
        if luck(n + 13) > 0.8 { solid_ball(#{ x: side, y: 0.66, z: -at - 1.0, w: 0.42, h: 0.34, d: 1.1, color: tint("falls", at), look: "jelly" }); }
    }
    // A stone arch over the way, now and then
    let arch = ((this.far / 60.0).to_int() + 1) * 60.0;
    for s in [-1, 1] {
        solid_block(#{ x: s * 3.3, y: 0.6, z: -arch, w: 1.3, h: 8.0, d: 1.5, round: 0.2, color: tint("rock", arch), look: "stone" });
        solid_ball(#{ x: s * 3.3, y: 4.75, z: -arch, w: 2.0, h: 0.9, d: 2.0, color: tint("leaves", arch), look: "grass" });
    }
    solid_block(#{ x: 0, y: 4.9, z: -arch, w: 8.4, h: 1.2, d: 1.7, round: 0.25, color: tint("rock", arch), look: "stone" });
}

fn thing(t) {
    let x = this.x_of(t);
    let z = -t.at;
    let spin = this.far * 24.0 + t.at * 20.0;
    switch t.kind {
        "star" | "high_star" => {
            let y = if t.kind == "star" { 0.6 } else { 1.8 };
            if this.magnet > 0.0 {
                // Pulled over once it's near
                let near = limit(1.0 - (t.at - this.far - 0.4) / 6.0, 0.0, 1.0);
                x += (this.x - x) * near * near;
                y += (this.y + 0.6 - y) * near * near;
            }
            solid_star(#{ x: x, y: y, z: z, w: 0.62, h: 0.62, d: 0.24, turn: spin, color: "star" });
        }
        "crate" => {
            solid_block(#{ x: x, y: 0.41, z: z, w: 0.96, h: 0.82, d: 0.82, round: 0.04, color: "crate", look: "wood" });
            for y in [0.08, 0.74] { solid_block(#{ x: x, y: y, z: z, w: 1.04, h: 0.14, d: 0.9, color: "dark_wood", look: "wood" }); }
        }
        "rock" => {
            solid_can(#{ x: x, y: 0.95, z: z, w: 1.02, h: 1.9, top: 0.72, round: 0.2, color: "rock", look: "stone" });
            solid_ball(#{ x: x, y: 1.9, z: z, w: 0.86, h: 0.36, color: "leaves", look: "grass" });
        }
        "roller" => {
            solid_can(#{ x: x, y: 0.62, z: z, w: 1.24, h: 1.0, turn: 90, tilt: 90, roll: x * 90.0, color: "crate", look: "wood" });
            for s in [-1, 1] { solid_can(#{ x: x, y: 0.62, z: z + s * 0.36, w: 1.3, h: 0.12, tilt: 90, color: "dark_wood", look: "wood" }); solid_block(#{ x: x, y: 0.62, z: z + s * 0.52, w: 0.9, h: 0.16, d: 0.06, roll: -x * 90.0, color: "star" }); }
            solid_block(#{ x: (t.lane + t.other) * wide() * 0.5, y: 0.03, z: z, w: wide() + 0.7, h: 0.05, d: 0.24, color: "dark_wood" });
        }
        "boulder" => {
            // (It looks further off than where they'll meet, so it comes faster than anything else)
            let off = max(t.at - this.far, 0.0) * 0.6;
            solid_ball(#{ x: x, y: 0.62, z: z - off, size: 1.22, tilt: -(t.at + off) * 90.0, color: "rock", look: "stone", seed: 3 });
            solid_can(#{ x: x, y: 0.03, z: z - off, w: 1.3, h: 0.04, color: fade("dark_wood", 0.6) });
        }
        "balloon" => balloon(x, 1.35 + sin(this.far * 0.5) * 0.08, z),
        "spring" => {
            for i in 0..3 { solid_can(#{ x: x, y: 0.08 + i * 0.13, z: z, w: 0.66, h: 0.07, color: "steel" }); }
            solid_can(#{ x: x, y: 0.46, z: z, w: 0.98, h: 0.14, round: 0.06, color: "magnet" });
        }
        "beam" => {
            solid_can(#{ x: 0, y: 1.42, z: z, w: 0.6, h: wide() * 3.0 + 1.0, roll: 90, color: "wood", look: "wood" });
            for s in [-1, 1] { solid_block(#{ x: s * (wide() * 1.5 + 0.35), y: 0.7, z: z, w: 0.36, h: 1.9, d: 0.5, round: 0.05, color: "dark_wood", look: "wood" }); }
            for i in -1..2 { solid_ball(#{ x: i * 1.3 + 0.3, y: 1.14, z: z + 0.12, w: 0.5, h: 0.4, color: "falls", look: "jelly" }); }
        }
        "drop" => {
            solid_goo(#{ x: x, y: 0.4 + sin(spin * 0.03) * 0.08, z: z, size: 0.55, color: "drop", mood: "joy" });
        }
        "magnet" => {
            for s in [-1, 1] {
                solid_block(#{ x: x + s * 0.2, y: 0.72, z: z, w: 0.17, h: 0.36, d: 0.2, color: "magnet" });
                solid_block(#{ x: x + s * 0.2, y: 0.98, z: z, w: 0.17, h: 0.17, d: 0.2, color: "steel" });
            }
            solid_block(#{ x: x, y: 0.52, z: z, w: 0.57, h: 0.2, d: 0.2, round: 0.08, color: "magnet" });
        }
        "bubble" => { solid_ball(#{ x: x, y: 0.75, z: z, size: 0.75, color: fade("bubble", 0.45), look: "jelly" }); }
    }
}

fn balloon(x, y, z) {
    solid_ball(#{ x: x, y: y, z: z, w: 1.15, h: 1.3, color: "magnet", look: "jelly" });
    solid_can(#{ x: x, y: y - 0.68, z: z, w: 0.2, h: 0.14, top: 0.3, color: "magnet" });
    solid_can(#{ x: x, y: y - 1.0, z: z, w: 0.035, h: 0.62, color: "steel" });
}

fn rider() {
    let part = [0.5, 0.66, 0.84, 1.0][this.size];
    let flat = if this.over { limit(this.ended * 5.0, 0.0, 1.0) } else { limit(this.duck * 8.0, 0.0, 1.0) };
    // (It flickers while nothing can hurt it)
    if this.safe > 0.0 && !this.over && (this.safe * 12.0).to_int() % 2 == 1 { return; }
    let w = 1.12 * part * (1.0 + flat * 0.45);
    // (It rises and sinks as it slides along)
    let glad = if this.over { 0.0 } else { sin(this.far * 2.6) * 0.045 };
    let h = 1.0 * part * (1.0 - flat * 0.6) * (1.0 + glad);
    let z = -this.far;
    let mood = if this.over { "dizzy" } else if this.up < -4.0 { "worried" } else { "joy" };
    // It faces the way it's going, and looks back at you at the start and the end.
    let turn = if this.over { 0.0 } else { 180.0 * limit(this.far / 5.0 - 0.3, 0.0, 1.0) };
    let lean = (this.lane * wide() - this.x) * 14.0;
    solid_goo(#{ name: "rider", x: this.x, y: this.y, z: z, w: w, h: h, turn: turn, roll: lean, color: fade("goo", 0.86), mood: mood, wears: if this.over { #{ scarf: "scarf" } } else { #{ backpack: "pack", scarf: "scarf" } }, loose: 0.35 });
    if (this.fly ?? 0.0) > 0.0 && !this.over { balloon(this.x + lean * 0.01, this.y + h + 1.2, z); }
    // Splats it leaves on the planks, which stay where they fell, dry up behind it, and swing over after it
    let down = glide("down", if this.y < 0.1 && this.y >= 0.0 { 1.0 } else { 0.0 });
    let late = glide("late", this.x) - this.x;
    let first = (this.far / 0.62).to_int();
    for n in 0..6 {
        let at = (first - n) * 0.62;
        let age = (this.far - at) / 3.7;
        if at < 0.4 || age < 0.08 || this.gaps.some(|g| at > g.from - 0.3 && at < g.to + 0.3) { continue; }
        let s = part * (0.86 - age * 0.7) * down * (0.85 + luck(first - n) * 0.3);
        if s > 0.05 { solid_ball(#{ x: this.x + late * age + (luck(first - n + 40) - 0.5) * 0.2, y: 0.02, z: -at, w: s, h: 0.07, d: s * 0.8, color: fade("goo", 0.75), look: "jelly" }); }
    }
    // (Its pack comes off when it splats)
    if this.over { solid_block(#{ x: this.x + 0.95 * flat, y: 0.2, z: z + 0.25, w: 0.42, h: 0.4, d: 0.26, turn: 28, roll: -78.0 * flat, round: 0.06, color: "pack" }); }
    if this.bubble { solid_ball(#{ x: this.x, y: this.y + h * 0.5, z: z, size: 1.65 * part, color: fade("bubble", 0.25), look: "jelly" }); }
}

fn draw() {
    this.look();
    sky(this.air("sky"), this.air("haze"));
    haze(this.air("haze"), 24.0, 58.0);
    this.scenery();
    this.draw_stands();
    this.bridge();
    for t in this.things { if t.at < this.far + 56.0 { this.thing(t); } }
    this.rider();

    rect(0.03, 0.03, 0.3, 0.11, 0.055, "panel");
    picture("star", 0.05, 0.043, 0.084, 0.084, "star", 0);
    text_left("" + this.stars, 0.15, 0.087, 0.066, "ink");
    rect(0.67, 0.03, 0.3, 0.11, 0.055, "panel");
    for i in 0..3 { goo(#{ x: 0.695 + i * 0.086, y: 0.048, size: 0.074, color: if i < this.size { "goo" } else { "gone" }, mood: if i < this.size { "happy" } else { "none" } }); }
    if this.goal != () && !this.over {
        let gone = this.goal.state;
        rect(0.24, 0.155, 0.52, 0.075, 0.037, "panel");
        sign(if gone == "done" { "check" } else if gone == "missed" { "cross" } else { "star" }, 0.26, 0.167, 0.05, 0.05, if gone == "done" { paint("good") } else { "ink" });
        text(if gone == "done" { "Goal reached" } else if gone == "missed" { "Next goal ahead" } else { goal_words(this.goal) }, 0.53, 0.194, 0.042, "ink");
    }
    if this.magnet > 0.0 {
        rect(0.35, 0.05, 0.3, 0.05, 0.025, "panel");
        plain_rect(0.36, 0.06, 0.28 * this.magnet / setting("magnet"), 0.03, "magnet");
    }
    if this.over && this.ended >= 1.0 && this.done != true {
        draw_card(#{ title: "Splat! " + counted(this.far.to_int(), "meter"), good: false, goo: "goo", mood: "dizzy", says: "Go on from " + land_name(land_at(this.far)) }, this.buttons());
    }
}
