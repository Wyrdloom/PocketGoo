// Goo Aquarium: a tank of small sea goos to raise, decorate for, and get to know. Nothing here ever goes wrong while nobody plays.
// `screen` is "tank", "goos" (the book and its eggs), or "decorate". Each of `goos` is somebody of one of the twelve `kinds` in the
// content: `egg` is how long until it hatches, `grow` goes from 0 to 1, `full` says whether it's hungry, and `does` what it's up to:
// look, swim, eat, come (to a tap), friend and play, rest, or habit (what it does with its favorite thing). `pals` counts how often
// two of them played, by their kinds, as "2-5". `decor` is what stands in the tank, each [id, x, z, turn], and `own` how many there are.

fn start(puzzle) {
    #{ screen: "tank", goos: [new_goo(0, 0.3, 0.6)], pals: #{}, decor: [], own: #{ weed: 1, chest: 1 }, coins: 20, goal: 0, fed: 0, flakes: [], bubbles: [], picked: -1, moving: -1, dragging: false, page: 0,
       sand: 0, water: 0, night: false, time: 0.0, note: "", note_time: 0.0, avg: 0.0, last_seen: (), away: (), talk: [], said: 0, told: [],
       visitor: (), visit_in: 30.0, met: [] }
}
fn new_goo(kind, x, z) { #{ kind: kind, name: content("kinds")[kind].name, grow: 0.0, egg: 9.0, full: 0.0, habit: false, x: x, y: 0.55, z: z, to: (), does: "look", left: 1.0, time: 0.0, turn: 0.0, pal: -1, coin: 8.0, glad: 0.0, told: false } }

fn theme() { #{ button: "button", panel: "panel", shade: "shade" } }

/* ---- What there is, and what was found ---- */

fn kind_of(g) { content("kinds")[g.kind] }
fn pal_key(a, b) { if a < b { "" + a + "-" + b } else { "" + b + "-" + a } }
fn are_pals(a, b) { (this.pals[pal_key(a, b)] ?? 0) >= 3 }
fn pals_of(kind) { let all = []; for g in this.goos { if g.kind != kind && this.are_pals(kind, g.kind) { all.push(g); } } all }
fn stars_of(g) { [g.grow >= 1.0, g.habit, this.pals_of(g.kind).len() > 0] }
fn who_is(kind) { for i in 0..this.goos.len() { if this.goos[i].kind == kind { return i; } } -1 }
fn spot_of(id) { for d in this.decor { if d[0] == id { return d; } } () }
fn decor_named(id) { for d in content("decor") { if d.id == id { return d; } } () }
fn placed(id) { let n = 0; for d in this.decor { if d[0] == id { n += 1; } } n }

fn count_of(what) {
    let n = 0;
    switch what {
        "fed" => return this.fed,
        "placed" => return this.decor.len(),
        "pals" => { for key in this.pals.keys() { if this.pals[key] >= 3 { n += 1; } } }
        _ => for g in this.goos {
            switch what {
                "hatch" => if g.egg <= 0.0 { n += 1; },
                "grown" => if g.grow >= 1.0 { n += 1; },
                "habits" => if g.habit { n += 1; },
                _ => for s in this.stars_of(g) { if s { n += 1; } }
            }
        }
    }
    n
}
fn check_goal() {
    let list = content("goals");
    if this.goal >= list.len() { return; }
    let g = list[this.goal];
    if this.count_of(g[0]) < g[2] { return; }
    this.goal += 1; this.coins += g[3];
    this.say_so("Done! +" + counted(g[3], "coin")); sound("goal"); burst(0.5, 0.17, "gold", 16);
    if this.goal == list.len() { this.tell("all"); }
}

/* ---- The tank's days ---- */

fn size_of(g) { 0.62 + 0.5 * min(g.grow, 1.0) }
fn free_place() { [random() * 5.4 - 2.7, 1.5 + random() * 4.2, random() * 1.7 - 0.8] }
fn stage_name(g) { if g.egg > 0.0 { "Still an egg" } else if g.grow >= 1.0 { "Grown up" } else if g.grow >= 0.4 { "Growing" } else { "Tiny" } }

// What a grown goo does with its favorite thing `d`, `t` seconds into it: where, how it's turned, and how it feels
fn habit_at(act, d, t) {
    let x = d[1]; let z = d[2];
    let a = t * 1.7;
    switch act {
        "ride" => { let p = (t / 5.0) % 1.0; let up = if p < 0.6 { p / 0.6 } else { 1.0 - (p - 0.6) / 0.4 }; #{ x: x + sin(t * 2.0) * 0.25, y: 1.1 + up * 3.6, z: z + 0.2, turn: sin(t) * 40.0, roll: 0.0, mood: if p < 0.6 { "joy" } else { "happy" } } }
        "loop" => #{ x: x + sin(a) * 1.0, y: 1.35 - cos(a) * 0.0 + sin(a * 2.0) * 0.18, z: z + cos(a) * 0.75, turn: atan(cos(a), -sin(a)) * 57.3, roll: 0.0, mood: "joy" },
        "peek" => { let out = limit(sin(t * 1.3) * 1.6, -0.3, 1.0); #{ x: x + 0.1, y: 0.5, z: z + 0.1 + max(out, 0.0) * 0.85, turn: 0.0, roll: 0.0, mood: if out > 0.5 { "surprised" } else { "worried" } } }
        "sway" => #{ x: x + 0.55 + sin(t * 1.4) * 0.22, y: 1.5 + sin(t * 0.7) * 0.3, z: z + 0.5, turn: 0.0, roll: sin(t * 1.4) * 20.0, mood: "sleepy" },
        "bounce" => #{ x: x, y: 0.95 + abs(sin(t * 3.0)) * 1.5, z: z, turn: t * 60.0 % 360.0, roll: 0.0, mood: "joy" },
        "admire" => #{ x: x + 0.75, y: 0.6 + sin(t * 2.0) * 0.12, z: z + 0.65, turn: -50.0 + sin(t * 0.9) * 30.0, roll: sin(t * 1.8) * 9.0, mood: "joy" },
        "nap" => #{ x: x, y: 0.42 + sin(t) * 0.03, z: z + 0.12, turn: 12.0, roll: 8.0, mood: "asleep" },
        "guard" => #{ x: x, y: 3.05 + sin(t * 1.2) * 0.06, z: z + 0.05, turn: sin(t * 0.8) * 65.0, roll: 0.0, mood: if sin(t * 0.8) > 0.93 { "surprised" } else { "happy" } },
        "spin" => #{ x: x + sin(t * 1.2) * 0.98, y: 1.18 - cos(t * 1.2) * 0.98, z: z + 0.42, turn: 0.0, roll: -(t * 68.75) % 360.0, mood: "joy" },
        "pop" => { let out = limit(sin(t * 1.8) * 1.5, 0.0, 1.0); #{ x: x, y: 0.75 + out * 1.0, z: z, turn: t * 40.0 % 360.0 * out, roll: 0.0, mood: if out > 0.4 { "joy" } else { "surprised" } } }
        "dig" => #{ x: x + 0.7, y: 0.02 + max(sin(t * 0.9), 0.0) * 0.35 - 0.3, z: z + 0.6, turn: sin(t * 0.5) * 30.0, roll: sin(t * 9.0) * 4.0, mood: "happy" },
        _ => #{ x: x + sin(a) * 1.05, y: 1.9 + sin(t * 1.1) * 0.7, z: z + 0.2 + cos(a) * 0.7, turn: a * 57.3 % 360.0 + 90.0, roll: 0.0, mood: "joy" }
    }
}

// Somebody with nothing to do picks what's next
fn choose(i) {
    let g = this.goos[i];
    let k = kind_of(g);
    g.time = 0.0; g.pal = -1;
    let what = random();
    let d = this.spot_of(k.likes);
    if d != () && g.grow >= 1.0 && what < if g.habit { 0.3 } else { 0.7 } {
        let at = habit_at(k.act, d, 0.0);
        g.does = "to_habit"; g.to = [at.x, at.y, at.z]; g.left = 9.0;
    } else if what > 0.68 && this.goos.len() > 1 {
        // Off to see somebody, a friend more often than not
        let other = random(this.goos.len());
        let close = this.pals_of(g.kind);
        if close.len() > 0 && random(2) == 0 { other = this.who_is(pick(close).kind); }
        let b = this.goos[other];
        if other == i || b.egg > 0.0 || !["look", "swim", "rest"].contains(b.does) { g.does = "swim"; g.to = free_place(); g.left = 9.0; }
        else {
            let side = if g.x < b.x { -1.0 } else { 1.0 };
            let x = limit(b.x + side * 0.95, -2.9, 2.9);
            g.does = "friend"; g.pal = b.kind; g.to = [x, max(b.y, 0.9), b.z]; g.left = 9.0;
            b.does = "wait"; b.left = 9.0; b.to = (); b.pal = g.kind; b.time = 0.0;
            this.goos[other] = b;
        }
    } else if what > 0.6 || (this.night && what > 0.38) { g.does = "to_rest"; g.to = [limit(g.x, -2.6, 2.6), 0.42, random() * 0.8]; g.left = 9.0; }
    else { g.does = "swim"; g.to = free_place(); g.left = 9.0; }
    this.goos[i] = g;
}

// The first goos grow up sooner, so there's something new to see from early on
fn grow_seconds() { [200.0, 300.0, 400.0, 500.0, 600.0][min(this.count_of("grown"), 4)] }
fn live_on(seconds) {
    let slow = this.grow_seconds();
    for i in 0..this.goos.len() {
        let g = this.goos[i];
        if g.egg > 0.0 {
            g.egg -= seconds;
            this.goos[i] = g;
            if g.egg <= 0.0 { this.hatch(i); }
            continue;
        }
        let k = kind_of(g);
        g.time += seconds; g.left -= seconds;
        g.full = max(g.full - seconds / 150.0, 0.0);
        g.glad = max(g.glad - seconds, 0.0);
        g.grow = min(g.grow + seconds / slow, 1.0);
        g.coin -= seconds * (0.7 + g.full * 0.6);
        if g.coin <= 0.0 {
            g.coin = 22.0 + random() * 12.0;
            if this.bubbles.len() < 14 { this.bubbles.push(#{ x: g.x, y: g.y + size_of(g), z: g.z, worth: 1 + (g.grow * 2.0).to_int(), id: random(1000000) }); }
        }
        if g.grow >= 1.0 && !g.told {
            g.told = true; g.glad = 2.4; g.does = "look"; g.left = 1.0; g.to = ();
            this.say_so(g.name + " is all grown up!"); sound("grown");
        }
        // Food comes before everything but an errand that's going well
        if this.flakes.len() > 0 && g.full < 0.95 && g.does != "play" && g.does != "wait" && g.does != "friend" {
            let best = -1; let near = 99.0;
            for f in 0..this.flakes.len() { let one = this.flakes[f]; let far = abs(one.x - g.x) + abs(one.y - g.y) + abs(one.z - g.z); if far < near { near = far; best = f; } }
            let one = this.flakes[best];
            g.does = "eat"; g.to = [one.x, one.y - 0.25, one.z]; g.left = 1.0;
            if near < 0.55 + size_of(g) * 0.3 {
                this.flakes.remove(best); this.fed += 1;
                g.full = min(g.full + 0.3, 1.0); g.grow = min(g.grow + 0.05, 1.0); g.glad = 0.7; g.coin -= 6.0; g.does = "look"; g.to = ();
                sound("eat");
            }
        } else if g.does == "eat" { g.does = "look"; g.to = (); g.left = 0.6; }
        let done = false;
        if g.does == "habit" {
            let d = this.spot_of(k.likes);
            if d == () || g.left <= 0.0 { done = true; }
            else {
                let at = habit_at(k.act, d, g.time);
                g.x = at.x; g.y = at.y; g.z = at.z; g.turn = at.turn;
                if !g.habit && g.time > 2.5 { g.habit = true; g.glad = 2.0; this.say_so(g.name + " " + k.does + "!"); sound("love"); this.coins += 5; }
            }
        } else if g.to != () {
            let dx = g.to[0] - g.x; let dy = g.to[1] - g.y; let dz = g.to[2] - g.z;
            let far = sqrt(dx * dx + dy * dy + dz * dz);
            let pace = switch g.does { "eat" => 1.9, "come" | "friend" => 1.5, "to_rest" => 0.7, _ => 0.95 };
            let step = pace * seconds;
            if far <= step + 0.03 || g.left < 0.0 {
                g.to = (); g.time = 0.0;
                switch g.does {
                    "to_habit" => { g.does = "habit"; g.left = 11.0; }
                    "to_rest" => { g.does = "rest"; g.left = 6.0 + random() * 5.0; }
                    "friend" => {
                        g.does = "play"; g.left = 3.6;
                        let b = this.who_is(g.pal);
                        if b >= 0 && this.goos[b].does == "wait" { let f = this.goos[b]; f.does = "play"; f.left = 3.6; f.time = 0.0; this.goos[b] = f; this.played(g.kind, f.kind); } else { g.does = "look"; }
                    }
                    "come" => { g.does = "look"; g.left = 2.0; g.glad = 1.2; }
                    _ => { g.does = "look"; g.left = 0.6 + random() * 2.4; }
                }
            } else {
                // (Off gently, and slower as it gets there)
                let part = step * min(1.0, 0.35 + far) / far;
                g.x += dx * part; g.y += dy * part; g.z += dz * part;
                let want = limit(dx / max(abs(dz) * 0.8, 0.5) * 60.0, -75.0, 75.0);
                g.turn += (want - g.turn) * min(seconds * 4.0, 1.0);
            }
        } else if g.does == "play" || g.does == "wait" {
            let b = this.who_is(g.pal);
            if b >= 0 { g.turn += ((if this.goos[b].x > g.x { 48.0 } else { -48.0 }) - g.turn) * min(seconds * 5.0, 1.0); }
            if g.left <= 0.0 { done = true; }
        } else {
            g.turn *= 1.0 - min(seconds * 1.5, 1.0);
            if g.left <= 0.0 { done = true; }
        }
        this.goos[i] = g;
        if done { this.choose(i); }
    }
}
fn played(a, b) {
    let key = pal_key(a, b);
    let n = (this.pals[key] ?? 0) + 1;
    this.pals[key] = n;
    if n == 3 { let one = this.goos[this.who_is(a)].name; let two = this.goos[this.who_is(b)].name; this.say_so(one + " and " + two + " are friends now!"); sound("love"); this.coins += 5; }
}
/* ---- Visitors ---- */
// Now and then somebody from the sea dives in, swims across, and leaves again. `visitor` is #{ k: who, t: how long they've been
// here, way: 1 or -1, got: whether they were tapped }, and `met` has everyone who was. Nothing is lost when one swims by

fn visit_long() { 17.0 }
fn visit_on(seconds) {
    if this.met == () { this.met = []; this.visit_in = 30.0; }
    if this.visitor != () { this.visitor.t += seconds; if this.visitor.t >= visit_long() { this.visitor = (); this.visit_in = 35.0 + random() * 25.0; } return; }
    if this.count_of("hatch") == 0 { return; }
    this.visit_in -= seconds;
    if this.visit_in > 0.0 { return; }
    let all = content("visitors"); let fresh = [];
    for i in 0..all.len() { if !this.met.contains(i) { fresh.push(i); } }
    this.visitor = #{ k: if fresh.len() > 0 { fresh[random(fresh.len())] } else { random(all.len()) }, t: 0.0, way: if random(2) == 0 { 1.0 } else { -1.0 }, got: false };
    sound("splash");
}
fn visitor_at() { let p = this.visitor.t / visit_long(); #{ x: this.visitor.way * (p * 5.8 - 2.9), y: 7.7 - sin(p * 3.14159265) * 4.2 + sin(this.visitor.t * 1.7) * 0.12, z: 0.75 } }
fn greet() {
    if this.visitor == () || this.visitor.got { return; }
    this.visitor.got = true;
    let all = content("visitors"); let who = all[this.visitor.k]; let gift = 5;
    let words = who.name + " " + who.does;
    if !this.met.contains(this.visitor.k) {
        this.met.push(this.visitor.k); gift = 10;
        words = (if demo() { "This is " } else { "You met " }) + who.name + "! " + this.met.len() + " of " + all.len();
        if this.met.len() == all.len() { gift = 60; words = (if demo() { "Met all " } else { "You've met all " }) + counted(all.len(), "visitor") + "!"; }
    }
    this.coins += gift;
    this.aim(); let p = this.visitor_at(); let at = on_screen(p.x, p.y, p.z);
    if at != () { burst(at.x, at.y, "#ff8fb8", 14); rise("+" + gift, at.x, at.y - 0.06, 0.055, "gold"); }
    this.say_so(words); sound(if gift > 5 { "love" } else { "giggle" });
}
fn draw_visitor() {
    if this.visitor == () { return; }
    let who = content("visitors")[this.visitor.k]; let p = this.visitor_at(); let t = this.visitor.t;
    let spin = if this.visitor.got { limit((t * 2.0) % 6.2831853, 0.0, 6.2831853) } else { 0.0 };
    solid_goo(#{ name: "visitor" + this.visitor.k, x: p.x, y: p.y, z: p.z, w: 0.98, h: 0.88, turn: this.visitor.way * 38.0 + sin(spin) * 14.0, roll: sin(t * 2.2) * 6.0, foot: 0, color: who.color, mood: if this.visitor.got { "joy" } else { "happy" }, wears: who.wears });
    // (Something in the water behind them, so they're seen to have come from far away)
    for k in 1..5 { let b = p.x - this.visitor.way * (0.45 + k * 0.27); solid_ball(#{ x: b, y: p.y + sin(t * 3.0 + k) * 0.13, z: p.z, size: 0.15 - k * 0.022, color: fade("#eafcff", 0.45), look: "jelly" }); }
}

fn hatch(i) {
    let g = this.goos[i];
    g.egg = 0.0; g.glad = 2.5; g.does = "look"; g.left = 2.5; g.y = 0.9; g.turn = 0.0;
    this.goos[i] = g;
    this.say_so("Hello, " + g.name + "!");
    sound("hatch");
}
fn feed(x, z) {
    if this.flakes.len() > 14 { this.say_so("That's plenty for now"); return; }
    for i in 0..4 { this.flakes.push(#{ x: limit(x + random() * 1.1 - 0.55, -3.1, 3.1), y: 7.0 + random() * 0.5, z: limit(z + random() * 0.8 - 0.4, -0.9, 1.1), left: 24.0, id: random(1000000) }); }
    sound("food");
}
fn pop_bubble(id) {
    let i = this.bubbles.place_of("id", id);
    if i < 0 { return; }
    let b = this.bubbles[i];
    this.aim();
    let at = on_screen(b.x, b.y, b.z);
    if at != () { burst(at.x, at.y, "#bfefff", 9); rise("+" + (b.worth + 1), at.x, at.y, 0.05, "gold"); }
    this.coins += b.worth + 1;
    this.bubbles.remove(i);
    sound("coin");
}
// Up to a day passes while nobody plays: everybody grows a little, and saves up some coins
fn came_back() { }
fn while_away() {
    if this.last_seen != () { let gone = limit(clock() - this.last_seen, 0, 86400) * 1.0; if gone > 60.0 { for i in 0..this.goos.len() { let g = this.goos[i]; if g.egg <= 0.0 { g.grow = min(g.grow + gone / 21600.0, 1.0); this.goos[i] = g; } } } }
    this.avg = 60.0 + this.goos.len() * 45.0;
    this.welcome_back();
}

fn on_frame(seconds) {
    if this.talk_frame(seconds) { return true; }
    this.while_away();
    if this.away != () { return true; }
    this.time += seconds;
    this.note_frame(seconds);
    if !this.told.contains("start") && this.time > 0.5 { this.tell("start"); }
    if this.screen == "goos" { return true; }
    this.live_on(seconds);
    this.visit_on(seconds);
    let i = this.flakes.len();
    while i > 0 { i -= 1; let f = this.flakes[i]; f.left -= seconds; f.y = max(f.y - seconds * 0.75, 0.35); if f.left <= 0.0 { this.flakes.remove(i); } else { this.flakes[i] = f; } }
    let i = this.bubbles.len();
    while i > 0 {
        i -= 1; let b = this.bubbles[i]; b.y += seconds * 0.6;
        if b.y > 7.0 { this.coins += b.worth; this.bubbles.remove(i); sound("coin"); } else { this.bubbles[i] = b; }
    }
    if this.screen == "tank" { this.check_goal(); }
    true
}

/* ---- Decorating ---- */

// The free place nearest to one, away from what stands there already
fn room_near(x, z, but) {
    let best = [x, z]; let most = -1.0;
    for n in 0..26 {
        let a = n * 2.4; let far = 0.32 * sqrt(n);
        let px = limit(x + cos(a) * far * 1.5, -3.0, 3.0); let pz = limit(z + sin(a) * far, -1.0, 1.0);
        let near = 9.0;
        for i in 0..this.decor.len() { if i != but { let d = this.decor[i]; near = min(near, distance(px, pz * 1.4, d[1], d[2] * 1.4)); } }
        if near > 0.75 { return [px, pz]; }
        if near > most { most = near; best = [px, pz]; }
    }
    best
}
fn take_out(id) {
    let d = decor_named(id);
    let have = this.own[id] ?? 0;
    if this.placed(id) >= have {
        if have >= d.most { this.moving = this.decor.len() - 1; for i in 0..this.decor.len() { if this.decor[i][0] == id { this.moving = i; } } sound("tap"); return; }
        if !this.spend(d.price) { return; }
        this.own[id] = have + 1;
    }
    let at = this.room_near(random() * 4.0 - 2.0, random() * 1.2 - 0.6, -1);
    this.decor.push([id, at[0], at[1], 0]);
    this.moving = this.decor.len() - 1;
    sound("put");
}
fn put_away() { if this.moving < 0 { return; } this.decor.remove(this.moving); this.moving = -1; sound("turn"); }
fn nudge(x, z) { let d = this.decor[this.moving]; d[1] = limit(d[1] + x, -3.1, 3.1); d[2] = limit(d[2] + z, -1.1, 1.1); this.decor[this.moving] = d; sound("turn"); }

fn on_press(x, y) {
    if this.talking() || this.away != () { return false; }
    if this.screen == "tank" {
        if this.picked >= 0 { this.picked = -1; return true; }
        this.aim();
        let at = on_ground(x, limit(y, 0.3, 1.3), 0.0);
        let px = (x - 0.5) * 8.0;
        this.feed(px, 0.1);
        return true;
    }
    if this.screen == "decorate" {
        this.aim();
        let best = -1; let near = 0.13;
        for i in 0..this.decor.len() {
            let d = this.decor[i];
            let foot = on_screen(d[1], 0.2, d[2]); let top = on_screen(d[1], tall(d[0]), d[2]);
            if foot == () || top == () { continue; }
            let far = distance(x, y, foot.x, limit(y, top.y, foot.y));
            if far < near { near = far; best = i; }
        }
        this.moving = best; this.dragging = best >= 0;
        if best >= 0 { sound("tap"); }
        return true;
    }
    false
}
fn on_move(x, y) {
    if !this.dragging || this.moving < 0 { return false; }
    this.aim();
    let at = on_ground(x, max(y, 0.7), 0.2);
    if at != () { let d = this.decor[this.moving]; d[1] = limit(at.x, -3.1, 3.1); d[2] = limit(at.z, -1.1, 1.1); this.decor[this.moving] = d; }
    true
}
fn on_release(x, y) { if this.dragging { this.dragging = false; sound("put"); } "keep" }

/* ---- Buttons ---- */

fn spot(id, x, y, w, h, label) { #{ id: id, x: x, y: y, w: w, h: h, label: label } }
fn card_box(i) { [0.03 + (i % 3) * 0.317, 0.155 + (i / 3) * 0.325, 0.306, 0.314] }
fn tray_box(i) { [0.025 + (i % 8) * 0.119, 1.055 + (i / 8) * 0.15, 0.115, 0.144] }

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.away != () { return card_spots([["take", "Collect"]]); }
    if this.screen == "goos" {
        let all = [spot("back", 0.03, 0.03, 0.13, 0.095, "Back to the tank")];
        for i in 0..12 { let b = card_box(i); let who = this.who_is(i); all.push(spot("kind" + i, b[0], b[1], b[2], b[3], if who >= 0 { this.goos[who].name } else { "An egg for " + counted(content("kinds")[i].price, "coin") })); }
        return all;
    }
    if this.screen == "decorate" {
        let all = [spot("sand", 0.36, 0.03, 0.19, 0.085, "Another sand"), spot("water", 0.565, 0.03, 0.2, 0.085, "Other water"), spot("done", 0.78, 0.03, 0.19, 0.085, "Done")];
        let list = content("decor");
        for i in 0..16 { let b = tray_box(i); let d = list[i]; let have = this.own[d.id] ?? 0; let left = have - this.placed(d.id); all.push(spot("buy_" + d.id, b[0], b[1], b[2], b[3], d.name + if left > 0 { ", ready to put in" } else if have >= d.most { ", in the tank" } else { ", " + counted(d.price, "coin") })); }
        if this.moving >= 0 { all.push(spot("turn", 0.05, 1.37, 0.43, 0.1, "Turn it")); all.push(spot("store", 0.52, 1.37, 0.43, 0.1, "Put it away")); }
        return all;
    }
    this.aim();
    let all = [spot("light", 0.84, 0.03, 0.13, 0.085, if this.night { "Turn the light on" } else { "Turn the light off" })];
    for i in 0..this.goos.len() {
        let g = this.goos[i];
        let s = size_of(g) * if g.egg > 0.0 { 0.9 } else { 1.0 };
        let at = on_screen(g.x, g.y + s * 0.5, g.z);
        if at == () { continue; }
        let w = max(s * 0.135, 0.11);
        all.push(spot(if g.egg > 0.0 { "egg" + i } else { "goo" + i }, limit(at.x - w / 2.0, 0.0, 1.0 - w), at.y - w / 2.0, w, w, if g.egg > 0.0 { "An egg. Tap it to help" } else { g.name }));
    }
    for b in this.bubbles { let at = on_screen(b.x, b.y, b.z); if at != () { all.push(spot("bubble" + b.id, limit(at.x - 0.045, 0.0, 0.91), at.y - 0.045, 0.09, 0.09, "A bubble with a coin")); } }
    if this.visitor != () && !this.visitor.got { let p = this.visitor_at(); let at = on_screen(p.x, p.y + 0.4, p.z); if at != () { all.push(spot("visitor", limit(at.x - 0.075, 0.0, 0.85), at.y - 0.075, 0.15, 0.15, content("visitors")[this.visitor.k].name + ", a visitor. Say hello")); } }
    if this.picked >= 0 { all.push(spot("name", 0.72, 1.175, 0.22, 0.085, "Another name")); all.push(spot("close", 0.72, 1.375, 0.22, 0.085, "Close")); }
    else {
        all.push(spot("feed", 0.03, 1.36, 0.3, 0.115, "Drop some food"));
        all.push(spot("decorate", 0.35, 1.36, 0.33, 0.115, "Decorate the tank"));
        all.push(spot("goos", 0.7, 1.36, 0.27, 0.115, "Goos and eggs"));
    }
    all
}

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id == "take" { this.take_away(); return "keep"; }
    if id == "visitor" { this.greet(); return "keep"; }
    if id.starts_with("bubble") { this.pop_bubble(parse_int(id.sub_string(6))); return "keep"; }
    if id.starts_with("egg") {
        let i = parse_int(id.sub_string(3)); let g = this.goos[i];
        g.egg -= 2.6; this.goos[i] = g; sound("crack");
        if g.egg <= 0.0 { this.hatch(i); }
        return "keep";
    }
    if id.starts_with("goo") && id != "goos" {
        let i = parse_int(id.sub_string(3)); let g = this.goos[i];
        g.glad = 1.6; if g.does == "rest" || g.does == "look" { g.does = "look"; g.left = 2.0; }
        this.goos[i] = g; this.picked = i; sound("giggle");
        return "keep";
    }
    if id.starts_with("kind") {
        let k = parse_int(id.sub_string(4)); let who = this.who_is(k);
        if who >= 0 { this.screen = "tank"; this.picked = if this.goos[who].egg > 0.0 { -1 } else { who }; sound("tap"); return "keep"; }
        if !this.spend(content("kinds")[k].price) { return "keep"; }
        this.goos.push(new_goo(k, random() * 3.6 - 1.8, 0.7 + random() * 0.3));
        this.screen = "tank"; this.picked = -1; this.say_so("A new egg! Tap it to help"); sound("put");
        return "keep";
    }
    if id.starts_with("buy_") { this.take_out(id.sub_string(4)); return "keep"; }
    switch id {
        "feed" => { this.feed(random() * 3.0 - 1.5, 0.2); return "keep"; }
        "decorate" => { this.screen = "decorate"; this.picked = -1; this.moving = -1; }
        "goos" => { this.screen = "goos"; this.picked = -1; }
        "back" | "done" => { this.screen = "tank"; this.moving = -1; this.dragging = false; }
        "light" => { this.night = !this.night; }
        "sand" => { this.sand = (this.sand + 1) % 4; }
        "water" => { this.water = (this.water + 1) % 4; }
        "turn" => { if this.moving < 0 { return false; } this.decor[this.moving][3] = (this.decor[this.moving][3] + 30) % 360; sound("turn"); return "keep"; }
        "store" => { this.put_away(); return "keep"; }
        "close" => { this.picked = -1; }
        "name" => { if this.picked < 0 { return false; } let names = content("names"); this.goos[this.picked].name = names[(names.index_of(this.goos[this.picked].name) + 1) % names.len()]; }
        _ => return false
    }
    sound("tap");
    "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.away != () { if key == "Escape" { this.take_away(); return true; } return false; }
    if key == "Escape" { if this.screen != "tank" { this.on_spot("done"); return true; } if this.picked >= 0 { this.picked = -1; return true; } return false; }
    if this.screen == "decorate" && this.moving >= 0 {
        switch key {
            "a" => { this.nudge(-0.25, 0.0); return true; } "s" => { this.nudge(0.25, 0.0); return true; }
            "w" => { this.nudge(0.0, -0.2); return true; } "z" => { this.nudge(0.0, 0.2); return true; }
            "t" => { this.on_spot("turn"); return true; } "Backspace" => { this.put_away(); return true; }
            _ => {}
        }
    }
    switch key {
        "f" => { if this.screen == "tank" { this.on_spot("feed"); return true; } }
        "g" => { this.on_spot(if this.screen == "goos" { "back" } else { "goos" }); return true; }
        "d" => { this.on_spot(if this.screen == "decorate" { "done" } else { "decorate" }); return true; }
        "n" => { this.on_spot("light"); return true; }
        _ => {}
    }
    false
}
fn finished() { false }
fn status() { "" }
fn share() { let n = this.count_of("hatch"); if n == 0 { "" } else { "My Goo Aquarium has " + n + if n == 1 { " goo" } else { " goos" } + " and " + this.count_of("found") + " of 36 stars!" } }

/* ---- The tank ---- */

// (Lower while decorating, so nothing on the sand is behind the tray)
fn aim() { let low = if this.screen == "decorate" { 2.6 } else { 0.0 }; camera(0.0, 4.9 - low, 15.2, 0.0, 3.15 - low, 0.0, 31.5); }
fn tall(id) { switch id { "kelp" => 3.6, "castle" => 2.9, "wheel" => 2.2, "ring" => 2.3, "lantern" => 2.4, "jar" | "fan" => 1.7, "cave" | "crystal" | "sponge" | "coral" | "weed" => 1.4, _ => 0.9 } }

// Around the glass: a table, a wall with a window's worth of light, and what stands on the table, all made once
fn draw_room() {
    if model("room", 1) {
        put_box(0.0, -1.35, 0.0, 40.0, 1.2, 9.0, "table", 0.25);
        put_box(0.0, 5.0, -5.5, 60.0, 34.0, 0.4, "wall");
        for i in -9..10 { put_box(i * 2.6, 5.0, -5.28, 0.12, 34.0, 0.12, "#6b5a9a", 0.05); }
        // The tank's foot and lid
        put_box(0.0, -0.45, 0.0, 8.5, 0.62, 4.0, "rim", 0.16);
        put_box(0.0, -0.1, 0.0, 8.1, 0.14, 3.6, "#445a92", 0.06);
        put_box(0.0, 7.95, 0.0, 8.5, 0.4, 4.0, "rim", 0.16);
        put_box(0.0, 8.25, 0.0, 5.4, 0.35, 2.0, "#445a92", 0.15);
        solid_block(#{ x: 0.0, y: 7.7, z: 0.3, w: 6.6, h: 0.1, d: 1.4, round: 0.05, color: "#fff6d0", look: "glow" });
        for x in [-4.02, 4.02] { for z in [-1.78, 1.78] { solid_block(#{ x: x, y: 3.85, z: z, w: 0.1, h: 7.9, d: 0.1, round: 0.05, color: "#7f95c8" }); } }
        // Beside it, for a wide screen
        for side in [-1.0, 1.0] {
            stand_can(side * 7.4, -0.75, 0.2, 1.5, 1.3, 1.25, "#ffb86b", "plain"); 
            for k in 0..9 { let a = k * 0.7; solid_stalk(#{ x: side * 7.4 + sin(a) * 0.2, y: 0.4, z: 0.2 + cos(a) * 0.2, w: 0.42, d: 0.1, h: 1.9 + luck(k + 4) * 1.0, top: 0.15, turn: a * 57.3, lean_x: sin(a) * 1.3, lean_z: cos(a) * 0.9, color: if k % 2 == 0 { "#3f9f66" } else { "#57b97a" } }); }
        }
        end_model();
    }
    solid_model("room", #{});
}
fn draw_floor() {
    let sand = content("sands")[this.sand]; let water = content("waters")[this.water];
    let name = "floor" + this.sand + this.water;
    if model(name, 1) {
        solid_block(#{ x: 0.0, y: -0.05, z: 0.0, w: 7.95, h: 0.42, d: 3.5, round: 0.05, color: sand[0], look: "sand" });
        for i in 0..11 { solid_ball(#{ x: -3.3 + i * 0.66, y: 0.05, z: -1.3 + luck(i) * 0.5, w: 1.6, h: 0.5 + luck(i + 20) * 0.5, d: 0.9, color: sand[0], look: "sand" }); }
        for i in 0..26 { let s = 0.1 + luck(i + 50) * 0.14; solid_ball(#{ x: -3.7 + luck(i * 3 + 1) * 7.4, y: 0.17, z: -0.9 + luck(i * 5 + 2) * 2.5, w: s * 1.4, h: s * 0.8, d: s, turn: i * 40, color: mix(sand[1], ["#ffffff", "#7f8fb0", "#ff9f8a"][i % 3], 0.4) }); }
        // The back of the tank: a painted reef, far away and pale
        solid_block(#{ x: 0.0, y: 3.8, z: -1.86, w: 8.0, h: 7.9, d: 0.08, color: mix(water[0], water[1], 0.35) });
        for i in 0..9 { let h = 1.4 + luck(i + 7) * 2.4; solid_ball(#{ x: -3.1 + i * 0.775, y: 0.1, z: -1.78, w: 1.6, h: h * 1.6, d: 0.08, color: mix(water[1], water[0], 0.25 + luck(i + 30) * 0.3) }); }
        end_model();
    }
    solid_model(name, #{});
}

fn build_decor(id) {
    if !model("decor " + id, 1) { return; }
    switch id {
        "weed" => for i in 0..11 { let a = i * 2.4; let far = 0.035 * i; solid_stalk(#{ x: sin(a) * far, z: cos(a) * far, w: 0.17, d: 0.05, h: 0.75 + luck(i) * 0.75, top: 0.25, flow: 0.8, turn: i * 61, lean_x: sin(a) * 0.3, lean_z: cos(a) * 0.2, color: if i % 3 == 0 { "#8fdc5a" } else { "#4cb860" } }); },
        "kelp" => for i in 0..6 { let a = i * 1.05; let out = if i == 0 { 0.0 } else { 0.26 }; let h = 2.6 + luck(i + 3) * 1.4; solid_stalk(#{ x: sin(a) * out, z: cos(a) * out, w: 0.12, h: h, top: 0.5, flow: 0.4, lean_x: sin(a) * 0.35, color: "#3f9a74" }); for k in 0..7 { let up = h * (0.14 + k * 0.125); solid_ball(#{ x: sin(a) * out + sin(a) * 0.35 * up / h + (k % 2 * 2 - 1) * 0.2, y: up, z: cos(a) * out, w: 0.46, h: 0.16, d: 0.07, roll: (k % 2 * 2 - 1) * 32, color: if k % 2 == 0 { "#5fd0a0" } else { "#48b98a" } }); } },
        "coral" => for i in 0..7 { let a = i * 0.9; let out = if i == 0 { 0.0 } else { 0.24 }; let h = 0.8 + luck(i + 9) * 0.55; solid_stalk(#{ x: sin(a) * out, z: cos(a) * out, w: 0.2, h: h, top: 0.8, lean_x: sin(a) * 0.35, lean_z: cos(a) * 0.25, color: "#ff6f61" }); for k in 0..2 { solid_stalk(#{ x: sin(a) * (out + 0.13), y: h * (0.4 + k * 0.25), z: cos(a) * (out + 0.1), w: 0.13, h: 0.34, top: 0.9, lean_x: sin(a + k * 2.0 - 1.0) * 0.3, lean_z: cos(a) * 0.1, color: "#ff8f7a" }); } },
        "fan" => { for i in 0..11 { let lean = (i - 5) * 14.0; let h = 1.65 - abs(i - 5) * 0.11; solid_stalk(#{ y: 0.1, w: 0.075, h: h, top: 0.5, roll: lean, color: "#c65be0" }); } for r in 0..4 { let far = 0.5 + r * 0.3; for i in 0..9 { let a = (i - 4) * 0.27; solid_block(#{ x: sin(a) * far, y: 0.1 + cos(a) * far, w: far * 0.28, h: 0.045, d: 0.045, roll: a * 57.3, color: "#e08cf4" }); } } stand_can(0.0, 0.0, 0.0, 0.4, 0.22, 0.7, "#9a7fb8", "rock"); }
        "stars" => for s in [[-0.45, 0.1, "#ff9a4d", 0.55], [0.3, 0.35, "#ff6f8f", 0.44], [0.15, -0.3, "#ffd45a", 0.36]] { solid_star(#{ x: s[0], y: 0.07, z: s[1], w: s[3], h: s[3], d: 0.14, tilt: -82, roll: s[3] * 90, color: s[2] }); },
        "chest" => {
            // (Coins heaped in the hollow of it, below its rim at the sides and over it in the middle)
            draw_chest(0.0, 0.0, 0.0, 1.1, 0.95, "#b5553a", "#ffcf4a"); put_egg(0.0, 0.36, 0.0, 0.9, 0.36, 0.5, "#ffd45a");
            for i in 0..11 { put_can(-0.36 + (i % 6) * 0.145, 0.45 + (2.5 - abs(i % 6 - 2.5)) * 0.045, -0.12 + (i / 6) * 0.2, 0.17, 0.05, if i % 2 == 0 { "#ffe07a" } else { "#f5b82e" }); }
            for i in 0..3 { solid_can(#{ x: -0.2 + i * 0.2, y: 0.58 - abs(i - 1) * 0.04, z: 0.06, w: 0.14, h: 0.14, top: 0.4, sides: 6, color: ["#ff7fb0", "#5fd8ff", "#8fe08a"][i] }); }
        }
        "ring" => { for i in 0..14 { let a = i * 0.4488; solid_block(#{ x: sin(a) * 0.92, y: 1.12 - cos(a) * 0.92, w: 0.46, h: 0.34, d: 0.5, round: 0.12, roll: 180.0 - a * 57.3 + luck(i) * 8.0, color: if i % 3 == 0 { "#a9b8c8" } else { "#8fa2b8" }, look: "rock" }); } stand_can(0.0, -0.1, 0.0, 1.1, 0.3, 0.8, "#8fa2b8", "rock"); for i in 0..5 { solid_ball(#{ x: sin(i * 1.2) * 0.9, y: 1.3 - cos(i * 1.2) * 0.95 + 0.1, z: 0.2, w: 0.32, h: 0.14, d: 0.24, color: "#6fc47a" }); } }
        "cave" => { for i in 0..7 { let a = (i - 3) * 0.5; solid_ball(#{ x: sin(a) * 0.82, y: 0.2 + cos(a) * 0.86, z: -0.12, w: 0.75, h: 0.72, d: 1.25, roll: i * 23, color: if i % 2 == 0 { "#8a7fa8" } else { "#75699a" }, look: "rock" }); } solid_ball(#{ y: 0.45, z: -0.65, w: 1.6, h: 1.5, d: 0.5, color: "#2e2748" }); for i in 0..4 { put_ball(-0.6 + i * 0.4, 1.35 + (i % 2) * 0.08, 0.32, 0.17, "#7fe0a0"); } }
        "sponge" => { stand_can(0.0, 0.0, 0.0, 1.0, 0.75, 1.2, "#ffb03a", "plain"); solid_ball(#{ y: 0.78, w: 1.25, h: 0.36, d: 1.25, color: "#ffc45a" }); for i in 0..13 { let a = i * 2.4; let out = 0.14 * sqrt(i) ; solid_ball(#{ x: sin(a) * out, y: 0.93, z: cos(a) * out, w: 0.13, h: 0.05, d: 0.13, color: "#d9822a" }); } for i in 0..10 { let a = i * 0.628; solid_ball(#{ x: sin(a) * 0.54, y: 0.25 + (i % 3) * 0.17, z: cos(a) * 0.54, size: 0.12, color: "#d9822a" }); } }
        "crystal" => { grow_crystals(0.0, 0.0, 0.0, 1.15, "#7fe8ff", "jelly"); stand_egg(0.0, -0.1, 0.0, 1.0, 0.3, 0.8, "#7f8fb0", "rock"); }
        "shell" => { solid_ball(#{ y: 0.16, z: 0.1, w: 1.3, h: 0.34, d: 1.05, color: "#ffd3dc" }); solid_ball(#{ y: 0.27, z: 0.1, w: 1.05, h: 0.2, d: 0.82, color: "#fff4f6" }); for i in 0..9 { let lean = (i - 4) * 17.0; solid_stalk(#{ y: 0.2, z: -0.36, w: 0.3, d: 0.12, h: 1.05 - abs(i - 4) * 0.06, top: 1.1, roll: lean, tilt: -14, color: if i % 2 == 0 { "#ff9fb8" } else { "#ffc0d0" } }); } }
        "castle" => {
            let stone = "#d8a8c8"; let roof = "#6f5fd0";
            stand_box(0.0, 0.0, 0.0, 1.5, 1.15, 0.9, stone, "stone");
            for x in [-0.78, 0.78] { solid_can(#{ x: x, y: 0.85, z: 0.1, w: 0.62, h: 1.75, color: stone, look: "stone" }); solid_can(#{ x: x, y: 2.05, z: 0.1, w: 0.86, h: 0.75, top: 0.0, color: roof }); put_ball(x, 2.45, 0.1, 0.13, "#ffd45a"); }
            solid_can(#{ y: 1.6, z: -0.1, w: 0.95, h: 2.0, color: stone, look: "stone" }); solid_can(#{ y: 2.68, z: -0.1, w: 1.15, h: 0.22, color: "#c68fb6", look: "stone" });
            for k in 0..8 { let a = k * 0.785; put_box(sin(a) * 0.5, 2.86, cos(a) * 0.5 - 0.1, 0.18, 0.2, 0.18, stone, 0.03); }
            for k in 0..5 { put_box(-0.6 + k * 0.3, 1.22, 0.36, 0.17, 0.2, 0.17, stone, 0.03); }
            solid_can(#{ y: 0.5, z: 0.42, w: 0.52, h: 0.12, tilt: 90, color: "#3a2f5c" }); put_box(0.0, 0.25, 0.42, 0.52, 0.5, 0.1, "#3a2f5c");
            for x in [-0.78, 0.0, 0.78] { solid_ball(#{ x: x, y: 1.35 + if x == 0.0 { 0.55 } else { 0.0 }, z: if x == 0.0 { 0.37 } else { 0.4 }, w: 0.18, h: 0.28, d: 0.06, color: "#ffe9a0", look: "glow" }); }
        }
        "wheel" => { for i in 0..12 { let a = i * 0.5236; solid_block(#{ x: sin(a) * 0.86, y: 1.18 - cos(a) * 0.86, w: 0.5, h: 0.17, d: 0.2, round: 0.05, roll: 180.0 - a * 57.3, color: "#c9803f" }); if i % 2 == 0 { solid_can(#{ x: sin(a) * 0.52, y: 1.18 - cos(a) * 0.52, w: 0.1, h: 1.0, roll: 180.0 - a * 57.3, color: "#e09a52" }); put_ball(sin(a) * 1.1, 1.18 - cos(a) * 1.1, 0.0, 0.15, "#ffcf4a"); } } solid_can(#{ y: 1.18, w: 0.34, h: 0.34, tilt: 90, color: "#ffcf4a" }); stand_egg(-0.35, -0.12, 0.0, 0.7, 0.4, 0.6, "#8fa2b8", "rock"); stand_egg(0.35, -0.1, 0.1, 0.6, 0.35, 0.6, "#9fb0c4", "rock"); }
        "jar" => { solid_ball(#{ y: 0.62, w: 1.05, h: 1.25, d: 1.05, color: "#4f8fd8" }); solid_can(#{ y: 1.2, w: 0.6, h: 0.32, top: 0.95, color: "#4f8fd8" }); solid_can(#{ y: 1.4, w: 0.84, h: 0.13, round: 0.06, color: "#ffd45a" }); solid_can(#{ y: 1.47, w: 0.6, h: 0.02, color: "#16305c" }); for i in 0..12 { let a = i * 0.5236; solid_ball(#{ x: sin(a) * 0.51, y: 0.72 + (i % 2) * 0.12, z: cos(a) * 0.51, size: 0.13, color: "#ffe9a0" }); } for side in [-1.0, 1.0] { for k in 0..4 { let a = k * 0.8 + 0.3; put_ball(side * (0.36 + sin(a) * 0.27), 1.28 - k * 0.14, 0.0, 0.15, "#ffd45a"); } } }
        "stones" => for s in [[0.0, 0.28, 0.0, 0.95, 0.6, "#9fb0c4"], [0.05, 0.75, 0.0, 0.7, 0.42, "#c4b2d8"], [-0.02, 1.08, 0.0, 0.48, 0.3, "#8fc4c0"], [0.62, 0.15, 0.25, 0.5, 0.34, "#b8a894"], [-0.6, 0.12, 0.3, 0.42, 0.28, "#d8a8a0"]] { solid_ball(#{ x: s[0], y: s[1], z: s[2], w: s[3], h: s[4], d: s[3] * 0.85, turn: s[3] * 200.0, color: s[5], look: "rock" }); },
        _ => { solid_can(#{ y: 0.09, w: 0.75, h: 0.2, top: 0.7, color: "#5a6a98" }); solid_can(#{ y: 0.85, w: 0.12, h: 1.5, color: "#5a6a98" }); solid_can(#{ y: 1.55, w: 0.66, h: 0.12, top: 0.8, color: "#5a6a98" }); solid_ball(#{ y: 1.92, w: 0.62, h: 0.72, d: 0.62, color: "#fff2a0", look: "glow" }); for k in 0..4 { let a = k * 1.5708 + 0.785; solid_can(#{ x: sin(a) * 0.33, y: 1.92, z: cos(a) * 0.33, w: 0.05, h: 0.72, color: "#5a6a98" }); } solid_can(#{ y: 2.38, w: 0.7, h: 0.28, top: 0.2, color: "#5a6a98" }); }
    }
    end_model();
}
fn sways(id) { switch id { "weed" => 0.12, "kelp" => 0.07, "coral" => 0.03, "fan" => 0.05, _ => 0.0 } }

fn draw_goo(i, g) {
    let k = kind_of(g);
    let s = size_of(g);
    if g.egg > 0.0 {
        let shake = if g.egg < 7.0 { sin(this.time * 17.0) * 7.0 * max(sin(this.time * 2.0), 0.0) } else { 0.0 };
        solid_ball(#{ x: g.x, y: 0.58, z: g.z, w: 0.66, h: 0.86, d: 0.66, roll: shake, color: "egg" });
        for n in 0..5 { let a = n * 1.26 - 0.5; solid_ball(#{ x: g.x + sin(a) * 0.24 + shake * -0.004 * n, y: 0.45 + (n % 3) * 0.17, z: g.z + 0.18 + cos(a) * 0.08, w: 0.17, h: 0.17, d: 0.1, color: k.color }); }
        return;
    }
    let mood = if g.does == "habit" { let d = this.spot_of(k.likes); if d == () { "happy" } else { habit_at(k.act, d, g.time).mood } } else if g.glad > 0.0 || g.does == "play" { "joy" } else if g.does == "rest" { "asleep" } else if g.does == "to_rest" { "sleepy" } else if g.does == "eat" { "surprised" } else { "happy" };
    let roll = if g.does == "habit" { let d = this.spot_of(k.likes); if d == () { 0.0 } else { habit_at(k.act, d, g.time).roll } } else if g.does == "rest" { 10.0 } else if g.to != () { sin(this.time * 6.0 + i) * 5.0 } else { 0.0 };
    let still = g.does == "rest" || g.does == "habit";
    let bob = if still { 0.0 } else { wave(1.4, i * 1.7) * 0.12 };
    let hop = if g.does == "play" { abs(sin(g.time * 5.0)) * 0.4 } else if g.glad > 0.0 && !still { sin(g.glad * 9.0) * 0.12 } else { 0.0 };
    let turn = g.turn + if g.does == "play" { sin(g.time * 2.6) * 25.0 } else { 0.0 };
    let wears = #{};
    for w in k.wears { if w == "fish_tail" || g.grow >= 0.4 { wears[w] = if w == "fish_tail" { k.mark } else { "" }; } }
    solid_goo(#{ name: "sea" + g.kind, x: g.x, y: g.y + bob + hop, z: g.z, w: s * 1.06, h: s * 0.94, turn: turn, roll: roll, foot: 0, color: k.color, marks: k.marks, mark: k.mark, mood: mood, wears: wears, glow: glide("glow" + g.kind, if k.act == "glow" { if this.night { 0.9 } else { 0.25 } } else if this.night && g.kind % 3 == 2 { 0.55 } else { 0.0 }) });
}

fn draw_tank() {
    this.aim();
    let water = content("waters")[this.water];
    let dark = glide("dark", if this.night { 1.0 } else { 0.0 });
    sky(mix("#8f7cc8", "#1c1a3c", dark), mix("#c4a8dc", "#2c2654", dark));
    sunlight(-0.32, 0.5, 0.8, 1.0 - dark * 0.72);
    sea(#{ tank: [0.0, 0.0, 8.0, 3.7], color: mix(water[0], water[1], dark), top: 7.35, deep: 0.03 + dark * 0.05, light: 1.0 - dark * 0.7, specks: 0.6 });
    draw_room();
    this.draw_floor();
    for i in 0..this.decor.len() {
        let d = this.decor[i];
        build_decor(d[0]);
        let up = if i == this.moving && this.screen == "decorate" { 0.14 + wave(3.0, 0.0) * 0.05 } else { 0.0 };
        solid_model("decor " + d[0], #{ x: d[1], y: 0.15 + up, z: d[2], turn: d[3], sway: sways(d[0]) });
        if d[0] == "chest" { for k in 0..5 { let p = (this.time * 0.22 + k * 0.2) % 1.0; solid_ball(#{ x: d[1] + sin(p * 11.0 + k) * 0.16, y: 0.8 + p * 6.3, z: d[2], size: 0.09 + p * 0.14, color: fade("#eafcff", 0.42), look: "jelly" }); } }
    }
    for i in 0..this.goos.len() { this.draw_goo(i, this.goos[i]); }
    this.draw_visitor();
    for f in this.flakes { solid_ball(#{ x: f.x + sin(f.y * 3.0) * 0.08, y: f.y, z: f.z, w: 0.2, h: 0.09, d: 0.16, turn: f.y * 90.0, color: "food", look: "glow" }); }
    for b in this.bubbles { solid_ball(#{ x: b.x + sin(b.y * 2.0) * 0.1, y: b.y, z: b.z, size: 0.52, color: fade("#dff8ff", 0.35), look: "jelly" }); solid_can(#{ x: b.x + sin(b.y * 2.0) * 0.1, y: b.y, z: b.z, w: 0.27, h: 0.07, tilt: 90, turn: sin(b.y * 2.0) * 40.0, color: "gold", look: "glow" }); }
    // The water's top, and light along the glass
    solid_block(#{ x: 0.0, y: 7.3, z: 0.0, w: 7.9, h: 0.06, d: 3.5, color: fade("#c8f4ff", 0.3), look: "jelly" });
}
fn draw_glass() {
    for k in 0..2 { let x = [0.085, 0.125][k]; line(x + 0.05, 0.36, x, 0.58, [0.012, 0.005][k], fade("light", 0.34)); }
    line(0.93, 0.98, 0.905, 1.09, 0.008, fade("light", 0.24));
}

/* ---- Small pictures of what goes in the tank ---- */

fn decor_picture(id, x, y, s) {
    let at = |px, py| [x + px * s, y + py * s];
    switch id {
        "weed" => for i in 0..4 { let h = [0.6, 0.85, 0.7, 0.5][i]; plain_sign("leaf", x + s * (0.1 + i * 0.18), y + s * (0.95 - h), s * 0.26, s * h, if i % 2 == 0 { "#4cb860" } else { "#8fdc5a" }, -45 + (i - 1) * 8); },
        "kelp" => { line(x + s * 0.5, y + s * 0.95, x + s * 0.5, y + s * 0.06, s * 0.08, "#3f9a74"); for i in 0..5 { let side = i % 2 * 2 - 1; oval(x + s * (0.5 + side * 0.2 - 0.18), y + s * (0.08 + i * 0.16), s * 0.36, s * 0.14, "#5fd0a0"); } }
        "coral" => for l in [[0.5, 0.95, 0.5, 0.2], [0.5, 0.7, 0.22, 0.35], [0.5, 0.6, 0.8, 0.28], [0.32, 0.48, 0.34, 0.15], [0.7, 0.42, 0.62, 0.12]] { line(x + s * l[0], y + s * l[1], x + s * l[2], y + s * l[3], s * 0.13, "#ff6f61"); },
        "fan" => for i in 0..7 { let a = (i - 3) * 0.33; line(x + s * 0.5, y + s * 0.95, x + s * (0.5 + sin(a) * 0.5), y + s * (0.95 - cos(a) * 0.82), s * 0.06, if i % 2 == 0 { "#c65be0" } else { "#e08cf4" }); },
        "stars" => { sign("star", x + s * 0.02, y + s * 0.3, s * 0.6, s * 0.6, "#ff9a4d", -14); sign("star", x + s * 0.5, y + s * 0.1, s * 0.45, s * 0.45, "#ff6f8f", 12); }
        "chest" => { rect(x + s * 0.08, y + s * 0.2, s * 0.84, s * 0.34, s * 0.14, "#c9654a"); oval(x + s * 0.2, y + s * 0.38, s * 0.6, s * 0.24, "#ffe07a"); rect(x + s * 0.08, y + s * 0.5, s * 0.84, s * 0.4, s * 0.07, "#b5553a"); for k in 0..2 { plain_rect(x + s * (0.2 + k * 0.48), y + s * 0.5, s * 0.11, s * 0.4, "#ffcf4a"); } }
        "ring" => { ring(x + s * 0.08, y + s * 0.06, s * 0.84, s * 0.84, s * 0.2, "#8fa2b8"); for k in 0..6 { let a = k * 1.047; plain_oval(x + s * (0.46 + sin(a) * 0.32), y + s * (0.44 - cos(a) * 0.32), s * 0.08, s * 0.08, "#b9c8d8"); } }
        "cave" => { oval(x + s * 0.04, y + s * 0.12, s * 0.92, s * 1.0, "#8a7fa8"); oval(x + s * 0.26, y + s * 0.42, s * 0.48, s * 0.62, "#2e2748"); plain_rect(x, y + s * 0.92, s, s * 0.2, "panel"); }
        "sponge" => { rect(x + s * 0.12, y + s * 0.3, s * 0.76, s * 0.62, s * 0.16, "#ffb03a"); oval(x + s * 0.06, y + s * 0.18, s * 0.88, s * 0.32, "#ffc45a"); for k in 0..5 { plain_oval(x + s * [0.25, 0.5, 0.7, 0.35, 0.62][k], y + s * [0.27, 0.32, 0.26, 0.6, 0.72][k], s * 0.1, s * 0.09, "#d9822a"); } }
        "crystal" => { sign("gem", x + s * 0.02, y + s * 0.35, s * 0.5, s * 0.55, "#7fe8ff"); sign("gem", x + s * 0.35, y + s * 0.08, s * 0.6, s * 0.8, "#5fc8f4"); }
        "shell" => { for i in 0..5 { let a = (i - 2) * 0.42; line(x + s * 0.5, y + s * 0.82, x + s * (0.5 + sin(a) * 0.4), y + s * (0.82 - cos(a) * 0.6), s * 0.2, if i % 2 == 0 { "#ff9fb8" } else { "#ffc0d0" }); } oval(x + s * 0.12, y + s * 0.68, s * 0.76, s * 0.24, "#fff4f6"); }
        "castle" => { rect(x + s * 0.14, y + s * 0.48, s * 0.72, s * 0.45, s * 0.03, "#d8a8c8"); rect(x + s * 0.36, y + s * 0.2, s * 0.28, s * 0.4, s * 0.03, "#c68fb6"); for k in 0..2 { rect(x + s * (0.06 + k * 0.66), y + s * 0.4, s * 0.22, s * 0.53, s * 0.03, "#e2b8d4"); triangle(x + s * (0.02 + k * 0.66), y + s * 0.14, s * 0.3, s * 0.28, "#6f5fd0"); } rect(x + s * 0.4, y + s * 0.66, s * 0.2, s * 0.27, s * 0.09, "#3a2f5c"); }
        "wheel" => { ring(x + s * 0.12, y + s * 0.12, s * 0.76, s * 0.76, s * 0.12, "#c9803f"); for k in 0..4 { let a = k * 0.785; line(x + s * (0.5 - sin(a) * 0.46), y + s * (0.5 - cos(a) * 0.46), x + s * (0.5 + sin(a) * 0.46), y + s * (0.5 + cos(a) * 0.46), s * 0.06, "#e09a52"); } oval(x + s * 0.39, y + s * 0.39, s * 0.22, s * 0.22, "#ffcf4a"); }
        "jar" => { oval(x + s * 0.12, y + s * 0.26, s * 0.76, s * 0.7, "#4f8fd8"); rect(x + s * 0.32, y + s * 0.12, s * 0.36, s * 0.24, s * 0.02, "#4f8fd8"); rect(x + s * 0.24, y + s * 0.06, s * 0.52, s * 0.11, s * 0.05, "#ffd45a"); for k in 0..4 { plain_oval(x + s * (0.22 + k * 0.16), y + s * 0.56, s * 0.08, s * 0.08, "#ffe9a0"); } }
        "stones" => { oval(x + s * 0.1, y + s * 0.58, s * 0.8, s * 0.36, "#9fb0c4"); oval(x + s * 0.2, y + s * 0.34, s * 0.6, s * 0.3, "#c4b2d8"); oval(x + s * 0.32, y + s * 0.14, s * 0.38, s * 0.24, "#8fc4c0"); }
        _ => { line(x + s * 0.5, y + s * 0.9, x + s * 0.5, y + s * 0.55, s * 0.09, "#5a6a98"); rect(x + s * 0.27, y + s * 0.86, s * 0.46, s * 0.08, s * 0.03, "#5a6a98"); glow(x + s * 0.05, y - s * 0.02, s * 0.9, s * 0.8, s * 0.3, fade("#ffe27a", 0.7)); oval(x + s * 0.26, y + s * 0.18, s * 0.48, s * 0.5, "#fff2a0"); triangle(x + s * 0.24, y + s * 0.02, s * 0.52, s * 0.2, "#5a6a98"); }
    }
}

/* ---- The screens ---- */

fn draw_book() {
    rect(-1.6, -0.5, 4.2, 2.6, 0.0, fade("#143058", 0.55));
    let b = this.spots()[0];
    rect(b.x, b.y, b.w, b.h, 0.045, "shade"); sign("arrow", b.x + 0.034, b.y + 0.017, 0.062, 0.062, "light", 180);
    rect(0.18, 0.03, 0.5, 0.095, 0.045, "shade"); sign("star", 0.2, 0.046, 0.062, 0.062, "star"); text(this.count_of("found") + " of 36", 0.45, 0.08, 0.055, "light");
    coin_badge(short(this.coins), 0.7, 0.035, 0.27);
    let kinds = content("kinds");
    for i in 0..12 {
        let c = card_box(i); let k = kinds[i]; let who = this.who_is(i); let mid = c[0] + c[2] / 2.0;
        rect(c[0], c[1], c[2], c[3], 0.04, if who >= 0 { "panel" } else { "#d5e4f6e8" });
        if who < 0 {
            rect(mid - 0.055, c[1] + 0.028, 0.11, 0.146, 0.055, "egg");
            for n in 0..4 { plain_oval(mid - 0.036 + (n % 2) * 0.045, c[1] + 0.055 + n * 0.024, 0.027, 0.027, k.color); }
            let on = this.coins >= k.price;
            rect(c[0] + 0.03, c[1] + 0.205, c[2] - 0.06, 0.082, 0.038, if on { "good" } else { "off" });
            coins_text(k.price, mid - coins_wide(k.price, 0.05) / 2.0, c[1] + 0.246, 0.05, "light");
            continue;
        }
        let g = this.goos[who];
        if g.egg > 0.0 { rect(mid - 0.055, c[1] + 0.028, 0.11, 0.146, 0.055, "egg"); for n in 0..4 { plain_oval(mid - 0.036 + (n % 2) * 0.045, c[1] + 0.055 + n * 0.024, 0.027, 0.027, k.color); } }
        else { let s = 0.13 + 0.045 * g.grow; let on = []; for w in k.wears { if w != "fish_tail" && g.grow >= 0.4 { on.push(w); } } goo_wearing(#{ name: "book" + i, x: mid - s / 2.0, y: c[1] + 0.19 - s, size: s, color: k.color, mood: if g.habit { "joy" } else { "happy" } }, on); }
        text(g.name, mid, c[1] + 0.222, 0.046, "ink");
        let stars = this.stars_of(g);
        for n in 0..3 { sign("star", mid - 0.088 + n * 0.06, c[1] + 0.246, 0.056, 0.056, if stars[n] { "star" } else { "#c3cde0" }); }
    }
    this.draw_note(1.42);
}
fn draw_tray() {
    draw_button(spot("", 0.36, 0.03, 0.19, 0.085, ""), "Sand", "calm", true);
    draw_button(spot("", 0.565, 0.03, 0.2, 0.085, ""), "Water", "calm", true);
    draw_button(spot("", 0.78, 0.03, 0.19, 0.085, ""), "Done", "go", true);
    rect(0.01, 1.04, 0.98, 0.315, 0.035, "panel");
    let list = content("decor");
    for i in 0..16 {
        let b = tray_box(i); let d = list[i]; let have = this.own[d.id] ?? 0; let left = have - this.placed(d.id);
        rect(b[0], b[1], b[2], b[3], 0.022, if left > 0 { "#d3f2dc" } else { "#e2ebf8" });
        decor_picture(d.id, b[0] + 0.018, b[1] + 0.01, 0.079);
        let mid = b[0] + b[2] / 2.0;
        if left > 0 { text("Put in", mid, b[1] + 0.119, 0.032, "good"); }
        else if have >= d.most { sign("check", mid - 0.018, b[1] + 0.1, 0.036, 0.036, "good"); }
        else { coins_text(d.price, mid - coins_wide(d.price, 0.032) / 2.0, b[1] + 0.119, 0.032, if this.coins >= d.price { "ink" } else { "off" }); }
    }
    if this.moving >= 0 { draw_button(spot("", 0.05, 1.37, 0.43, 0.1, ""), "Turn", "calm", true); draw_button(spot("", 0.52, 1.37, 0.43, 0.1, ""), "Put away", "off", true); }
    else { hint("Pick something, or drag what's there", 1.42); }
}
fn draw_card_of(g) {
    let k = kind_of(g);
    rect(0.03, 1.15, 0.94, 0.33, 0.05, "panel");
    text_left(g.name, 0.07, 1.205, 0.062, "ink");
    text_left(stage_name(g), 0.07, 1.255, 0.037, "calm");
    let stars = this.stars_of(g);
    for n in 0..3 { sign("star", 0.42 + n * 0.075, 1.18, 0.068, 0.068, if stars[n] { "star" } else { "#c3cde0" }); }
    let love = if g.habit { "Loves the " + decor_named(k.likes).name.to_lower() + ", and " + k.does + "." } else if g.grow < 1.0 { "Still too small for a favorite thing. Feed it!" } else { "Favorite thing: " + hint_for(k.likes) };
    let pals = this.pals_of(g.kind);
    let friends = if pals.len() == 0 { if this.goos.len() < 2 { "Would like some company." } else { "Still making friends." } } else { let all = ""; for p in pals { if all.len() < 40 { all += (if all == "" { "" } else { ", " }) + p.name; } } "Friends: " + all };
    text_box(k.says + " " + love, 0.06, 1.283, 0.64, 0.115, 0.037, "ink");
    text_left(friends, 0.07, 1.435, fits(friends, 0.62, 0.036), "calm");
    draw_button(spot("", 0.72, 1.175, 0.22, 0.085, ""), "Rename", "calm", true);
    draw_button(spot("", 0.72, 1.375, 0.22, 0.085, ""), "Close", "off", true);
    // How far it has grown
    bar(g.grow, 0.72, 1.295, 0.22, 0.045, "good");
}
fn hint_for(id) { switch id { "chest" => "something full of treasure.", "ring" => "something to swim through.", "cave" => "somewhere dark to hide.", "kelp" => "something tall and green.", "sponge" => "something soft and springy.", "crystal" => "something that shines like glass.", "shell" => "a bed that opens.", "castle" => "somewhere high up, fit for a king.", "wheel" => "something round from an old ship.", "jar" => "something with a narrow neck.", "stones" => "something piled up in the sand.", _ => "a light of its own." } }

fn draw() {
    this.draw_tank();
    if this.screen == "goos" { this.draw_book(); this.draw_talk(); return; }
    draw_glass();
    // Zs over who's asleep, and hearts over those who play
    for g in this.goos {
        if g.egg > 0.0 { continue; }
        let napping = g.does == "rest" || (g.does == "habit" && kind_of(g).act == "nap");
        if !napping && g.does != "play" { continue; }
        let top = on_screen(g.x, g.y + size_of(g) + 0.25, g.z);
        if top == () { continue; }
        if napping { for k in 0..2 { let t = (this.time * 0.35 + k * 0.5) % 1.0; text("z", top.x + 0.015 + t * 0.04, top.y - t * 0.07, 0.03 + t * 0.022, fade("light", 1.0 - t)); } }
        else { let s = 0.045 + wave(5.0, g.kind) * 0.005; sign("heart", top.x - s / 2.0, top.y - s - 0.02, s, s, "#ff6f9c"); }
    }
    coin_badge(short(this.coins), 0.03, 0.03, 0.29);
    if this.screen == "decorate" { this.draw_tray(); this.draw_note(0.15); }
    else {
        rect(0.84, 0.03, 0.13, 0.085, 0.042, "shade"); sign(if this.night { "moon" } else { "sun" }, 0.873, 0.04, 0.065, 0.065, "gold");
        let list = content("goals");
        if this.goal < list.len() { let g = list[this.goal]; draw_goal_card(#{ says: g[1], n: g[2] }, this.count_of(g[0]), this.goal, 0.13, "star"); }
        else { draw_goal_card(#{ says: "Everybody's happy here", n: 0 }, 0, this.goal, 0.13, "heart"); }
        if this.picked >= 0 && this.picked < this.goos.len() {
            let g = this.goos[this.picked]; this.draw_card_of(g);
            let top = on_screen(g.x, g.y + size_of(g) + 0.3, g.z); if top != () { sign("arrow", top.x - 0.025, top.y - 0.06 + wave(4.0, 0.0) * 0.008, 0.05, 0.05, "gold", 90); }
        }
        else if !this.talking() { draw_button(spot("", 0.03, 1.36, 0.3, 0.115, ""), "Feed", "#b8480f", true); draw_button(spot("", 0.35, 1.36, 0.33, 0.115, ""), "Decorate", "calm", true); draw_button(spot("", 0.7, 1.36, 0.27, 0.115, ""), "Goos", "go", true); }
        this.draw_note(0.24);
    }
    if this.away != () { this.draw_welcome("hero"); }
    this.draw_talk();
}

/* ---- A demo ---- */

// A tank with a few goos is looked after: food, bubbles, visitors, something new for the floor, and an egg to hatch

fn watch_start() {
    this.watch_set(0); this.told = content("tale").keys(); this.coins = 900; this.visit_in = 6.0;
    this.water = random(4); this.sand = random(4); this.night = random(3) == 0;
}
fn next_press() {
    if this.screen == "tank" && this.picked < 0 {
        if this.visitor != () && !this.visitor.got && this.visitor.t > 3.0 && this.visitor.t < 14.0 { return #{ act: ["spot", "visitor"], aim: 0.5 }; }
        for i in 0..this.goos.len() { if this.goos[i].egg > 0.0 { return #{ act: ["spot", "egg" + i], aim: 0.5 }; } }
        for b in this.bubbles { if b.y > 1.5 && b.y < 6.0 { return #{ act: ["spot", "bubble" + b.id], aim: 0.4 }; } }
    }
    let next = this.from_plan();
    if next != () { return next; }
    this.acts += 1;
    switch this.acts {
        1 | 5 | 9 | 13 => { this.plan = ["feed", ["wait", 1.5]]; }
        2 | 8 | 12 => { this.plan = ["goo" + random(this.goos.len()), ["wait", 1.5], "close"]; }
        3 | 10 => { for i in 0..12 { if this.who_is(i) < 0 { this.plan = ["goos", ["wait", 1.0], "kind" + i]; break; } } }
        4 | 7 | 11 => {
            this.plan = ["decorate"];
            for d in content("decor") { if this.placed(d.id) == 0 && (this.own[d.id] ?? 0) == 0 { this.plan.push("buy_" + d.id); break; } }
            this.plan.push("turn"); this.plan.push(if this.acts == 7 { "sand" } else { "water" }); this.plan.push("done");
        }
        6 | 14 => { this.plan = ["light", ["wait", 2.5]]; }
        15 => return "next",
        _ => {}
    }
    this.from_plan()
}
