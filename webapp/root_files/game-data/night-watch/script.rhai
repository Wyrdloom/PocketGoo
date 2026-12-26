// Night Watch: little goos hide in the dark. The lantern finds them, the sun comes up, and the player says where each one is.
// A night in `content` is [name, hiding places, goos, how many hop to an empty place before morning, how many pairs trade
// places]. `folk` has every little goo: what it wears, its color, and how it's asked for. `lands` has each land's hiding places.

fn theme() { #{ button: "#e2673c", panel: "#fffaf4", path: "#ffdf9e", closed: "#7f86b8", good: "#24965a", shade: "#141a40dc" } }
fn journey() {
    let names = []; for p in 0..3 { for r in content("rooms" + p) { names.push(r[0]); } }
    #{ pages: ["The Garden", "The Harbor", "The Snowy Camp"], each: 10, names: names, wild: "Late Night" }
}
fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, tries: 0, luck: 1,
        time: 0.0, phase: "seek", wait: 0.0, plan: #{}, places: [], boxes: [], goos: [], up: [], out_for: [], found: [], moves: [], move_n: 0, order: [], asked: 0,
        lamp: [0.0, 7.4], to: [0.0, 7.4], day: 0.0, still: 0.0, slips: 0, hinted: false, wrong: -1, wrong_time: 0.0
    };
    game.trek_play(1);
    game.tell("start");
    game
}

/* ---- Nights ---- */

fn make(plan) {
    let whole = |n| (n * 1.0).round().to_int();
    #{ name: "Late Night", land: parse_int(plan.land), places: 12, goos: whole.call(plan.goos), hops: whole.call(plan.hops), swaps: if plan.swap { 1 } else { 0 } }
}
fn mixed(count) { let all = []; for i in 0..count { all.push(i); } let out = []; while all.len() > 0 { out.push(all.remove(this.dice(all.len()))); } out }
fn begin(n) {
    let plan = if n == 0 { make_level(8, today()) } else if n > trek_last() { make_level(n - trek_last()) } else { let r = content("rooms" + (n - 1) / 10)[(n - 1) % 10]; #{ name: r[0], land: (n - 1) / 10, places: r[1], goos: r[2], hops: r[3], swaps: r[4] } };
    this.tries += 1;
    this.luck = if n == 0 { (today() * 7919 + 71) % 2000000011 } else { (n * 104729 + this.tries * 15485863 + 23) % 2000000011 };
    this.plan = plan;
    // Twelve spots, three across, with some left empty, and a hiding place on each
    let kinds = content("lands")[plan.land]; let mix_kinds = this.mixed(12); let spots = this.mixed(12); spots.truncate(plan.places); spots.sort();
    this.places = []; this.boxes = [];
    see();
    for i in 0..spots.len() {
        let c = spots[i] % 3; let r = spots[i] / 3;
        let x = (c - 1) * 2.55 + (this.dice(100) / 100.0 - 0.5) * 0.16; let z = -4.7 + r * 3.1 + (if c == 1 { -0.45 } else { 0.2 });
        this.places.push(#{ x: x, z: z, kind: kinds[mix_kinds[i]] });
        let at = on_screen(x, 0.8, z);
        this.boxes.push([at.x - 0.125, at.y - 0.095, 0.25, 0.19]);
    }
    let who = this.mixed(content("folk").len()); let where_to = this.mixed(plan.places);
    this.goos = []; this.up = []; this.out_for = []; this.found = [];
    for k in 0..plan.goos { this.goos.push(#{ who: who[k], at: where_to[k] }); this.up.push(0.0); this.out_for.push(0.0); this.found.push(false); }
    this.plan_moves();
    this.order = this.mixed(plan.goos);
    this.asked = 0; this.move_n = 0; this.slips = 0; this.hinted = false; this.wrong = -1; this.wrong_time = 0.0; this.day = 0.0; this.still = 0.0;
    this.lamp = [0.0, 7.4]; this.to = this.lamp;
    if n > 10 && n <= 30 && n % 10 == 1 { this.tell("land" + (n - 1) / 10); }
    this.phase = "seek"; this.wait = 0.0;
}
// What moves before morning: each a list of [goo, from, to], all at once
fn plan_moves() {
    this.moves = [];
    let at = []; for g in this.goos { at.push(g.at); }
    let turns = []; for i in 0..this.plan.hops { turns.push("hop"); } for i in 0..this.plan.swaps { turns.push("swap"); }
    let last = -1;
    for turn in turns {
        let k = this.dice(at.len()); while k == last { k = this.dice(at.len()); }
        last = k;
        if turn == "hop" {
            let free = []; for p in 0..this.plan.places { if !at.contains(p) { free.push(p); } }
            if free.len() == 0 { continue; }
            let to = free[this.dice(free.len())];
            this.moves.push([[k, at[k], to]]); at[k] = to;
        } else {
            let o = (k + 1 + this.dice(at.len() - 1)) % at.len();
            this.moves.push([[k, at[k], at[o]], [o, at[o], at[k]]]);
            let was = at[k]; at[k] = at[o]; at[o] = was;
        }
    }
}

/* ---- Time ---- */

fn move_time() { 2.3 }
fn near(p) { let a = this.places[p]; distance(this.lamp[0], this.lamp[1], a.x, a.z + 1.15) < 1.2 }
fn on_frame(seconds) {
    let seconds = min(seconds, 0.05);
    this.time += seconds;
    if this.talk_frame(seconds) || this.on_map() { return true; }
    this.wait += seconds;
    this.wrong_time = max(this.wrong_time - seconds, 0.0);
    // Taper walks
    let far = distance(this.lamp[0], this.lamp[1], this.to[0], this.to[1]);
    if far > 0.001 { let t = min(seconds * 8.0 / far, 1.0); this.lamp = [this.lamp[0] + (this.to[0] - this.lamp[0]) * t, this.lamp[1] + (this.to[1] - this.lamp[1]) * t]; }
    let light = !["seek", "moves", "late"].contains(this.phase);
    this.day = limit(this.day + if light { seconds / 1.1 } else { -seconds }, 0.0, 1.0);
    // Who peeks out now
    let out = [];
    for k in 0..this.goos.len() {
        out.push(switch this.phase {
            // (One the light only passes stays out long enough to be seen)
            "seek" | "late" => this.near(this.goos[k].at) || this.out_for[k] > 0.0,
            "peek" => this.wait < 2.6,
            "ask" | "right" | "won" => this.order.index_of(k) < this.asked + if this.phase == "right" { 1 } else { 0 },
            _ => false
        });
    }
    for k in 0..out.len() { this.up[k] = limit(this.up[k] + if out[k] { seconds * 3.6 } else { -seconds * 3.6 }, 0.0, 1.0); }
    switch this.phase {
        "seek" => {
            this.still += seconds;
            for k in 0..this.goos.len() { this.out_for[k] = max(this.out_for[k] - seconds, 0.0); if this.up[k] > 0.0 && this.out_for[k] == 0.0 && !this.found[k] { this.out_for[k] = 1.8; } if this.up[k] >= 1.0 && !this.found[k] { this.found[k] = true; this.still = 0.0; sound("found"); } }
            if !this.found.contains(false) { this.phase = "late"; this.wait = 0.0; }
        }
        // A last look at the one found last
        "late" => { if this.wait > 1.9 { this.wait = 0.0; if this.moves.len() > 0 { this.phase = "moves"; this.move_n = 0; this.to = [0.0, 7.4]; sound("hop"); } else { this.sunrise(); } } }
        "moves" => {
            if this.wait > move_time() {
                for m in this.moves[this.move_n] { this.goos[m[0]].at = m[2]; }
                this.move_n += 1; this.wait = 0.0;
                if this.move_n >= this.moves.len() { this.sunrise(); } else { sound("hop"); }
            }
        }
        "dawn" => { if this.wait > 1.5 { this.phase = "ask"; this.wait = 0.0; } }
        "peek" => { if this.wait > 3.0 { this.phase = "ask"; this.wait = 0.0; } }
        "right" => {
            if this.wait > 0.9 {
                this.asked += 1; this.wait = 0.0; this.hinted = false; this.phase = "ask";
                if this.asked == this.goos.len() {
                    this.phase = "won";
                    sound("won"); fireworks(["star", "taper", "hero", "star"], 0.45);
                    if this.trek.level == trek_last() { this.tell("end"); }
                }
            }
        }
        _ => {}
    }
    true
}
fn sunrise() { this.phase = "dawn"; this.wait = 0.0; this.to = [0.0, 7.4]; sound("morning"); }
// Three stars for no slips, and two for one or two
fn stars_now() { if this.slips == 0 { 3 } else if this.slips < 3 { 2 } else { 1 } }

/* ---- Pressing ---- */

fn choose(p) {
    if this.phase == "seek" { this.to = [this.places[p].x, this.places[p].z + 1.15]; sound("walk"); return true; }
    if this.phase != "ask" { return false; }
    let k = this.order[this.asked];
    // (Kept at once, so leaving before the end card doesn't lose it)
    if this.goos[k].at == p && this.asked + 1 == this.goos.len() { this.trek_won(this.stars_now()); }
    if this.goos[k].at == p { this.phase = "right"; this.wait = 0.0; this.wrong = -1; sound("right"); return true; }
    // (A place with somebody out already isn't a guess)
    for i in 0..this.asked { if this.goos[this.order[i]].at == p { return false; } }
    this.slips += 1; this.wrong = p; this.wrong_time = 1.0; sound("wrong");
    if this.slips > 1 { this.hinted = true; }
    true
}
fn peek() { this.slips += 1; this.phase = "peek"; this.wait = 0.0; this.wrong = -1; sound("peek"); }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.phase == "won" { return this.trek_end_spots(); }
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }];
    if this.phase == "ask" { all.push(#{ id: "peek", x: 0.85, y: 0.03, w: 0.12, h: 0.12, label: "Let everybody peek out" }); }
    if this.phase == "seek" || this.phase == "ask" { for p in 0..this.places.len() { let b = this.boxes[p]; all.push(#{ id: "place" + p, x: b[0], y: b[1], w: b[2], h: b[3], label: "The " + this.places[p].kind }); } }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if !this.on_map() {
        if id == "peek" { this.peek(); return "keep"; }
        if id.starts_with("place") { return if this.choose(parse_int(id.sub_string(5))) { "keep" } else { false }; }
    }
    this.trek_spot(id)
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if key == "m" || key == "Escape" { if this.on_map() { return this.trek_play(this.trek.level); } this.open_trek(); return "keep"; }
    if this.on_map() { return false; }
    if key == "h" && this.phase == "ask" { this.peek(); return "keep"; }
    false
}
// The light goes where a finger does
fn lead(x, y) {
    if this.talking() || this.on_map() || this.phase != "seek" { return false; }
    see();
    let at = on_ground(x, y, 0.0);
    if at == () { return false; }
    this.to = [limit(at.x, -3.6, 3.6), limit(at.z, -5.0, 7.4)];
    "keep"
}
fn on_press(x, y) { this.lead(x, y) }
fn on_move(x, y) { this.lead(x, y) }
fn status() { "" }
fn finished() { false }
fn share() {
    if this.trek.level == 0 && this.phase == "won" { return "Today's Night Watch: " + this.stars_now() + " of 3 stars."; }
    if this.trek.reached < 2 { return ""; }
    "I got everybody to bed on " + counted(min(this.trek.reached - 1, 30), "night") + " and won " + counted(this.trek_total(), "star") + "."
}

/* ---- Hiding places ---- */

fn see() { camera(0, 16.5, 17.5, 0, 0.0, 1.35, 20.5); }
// Where the foot of a goo that peeks out is: how high, how far behind the middle of the place, and how far to its right.
// From behind something tall it leans out at the side
fn peeks(kind) {
    switch kind {
        "bush" => [0.75, -0.55, 0.0], "barrel" => [0.85, 0.0, 0.0], "pot" => [0.72, 0.0, 0.0], "well" => [0.6, 0.0, 0.0], "pumpkin" => [0.7, -0.6, 0.0], "stump" => [0.75, 0.0, 0.0], "beehive" => [0.55, -0.45, 0.62], "kennel" => [0.95, -0.55, 0.0], "wagon" => [0.6, 0.0, 0.0], "mushroom" => [0.9, -0.55, 0.0], "watering can" => [0.62, 0.0, 0.0], "tree" => [0.8, 0.0, 0.0],
        "boat" => [0.4, 0.0, 0.0], "crate" => [0.7, 0.0, 0.0], "basket" => [0.62, 0.0, 0.0], "buoy" => [0.9, -0.55, 0.0], "rock" => [0.7, -0.6, 0.0], "umbrella" => [0.3, -0.35, 0.72], "shell" => [0.8, -0.5, 0.0], "chest" => [0.6, 0.05, 0.0], "rope" => [0.5, 0.0, 0.0], "lighthouse" => [0.55, -0.45, 0.62],
        "tent" => [0.45, -0.45, 0.8], "snowman" => [0.55, -0.45, 0.62], "igloo" => [0.8, -0.6, 0.0], "sled" => [0.5, 0.0, 0.0], "pine" => [0.55, -0.45, 0.62], "logs" => [0.7, -0.5, 0.0], "snow pile" => [0.55, 0.0, 0.0], "gift" => [0.7, 0.0, 0.0], "bell" => [1.35, -0.5, 0.0], "kettle" => [0.75, 0.0, 0.0],
        _ => [0.8, -0.5, 0.0]
    }
}
fn make_place(kind) {
    switch kind {
        "bush" => { for i in 0..11 { let a = i * 2.4; solid_ball(#{ x: sin(a) * 0.55, y: 0.45 + (i % 3) * 0.24, z: cos(a) * 0.34 + 0.1, size: 0.78, color: if i % 3 == 0 { "#3f9a56" } else { "#58b863" }, look: "grass" }); } for i in 0..8 { let a = i * 0.9; solid_ball(#{ x: sin(a) * 0.72, y: 0.5 + (i % 3) * 0.26, z: 0.42 + cos(a) * 0.2, size: 0.17, color: "#ff8fb8" }); } }
        "barrel" => { tub(0.98, 1.05, "#c9743f", "#5d6a92"); }
        "pot" => { solid_can(#{ y: 0.45, w: 0.95, h: 0.9, top: 1.35, round: 0.05, color: "#e2673c" }); solid_can(#{ y: 0.88, w: 1.42, h: 0.22, round: 0.07, color: "#f0834f" }); solid_can(#{ y: 0.985, w: 1.14, h: 0.03, color: "#4a2f4a" }); for i in 0..6 { solid_star(#{ x: sin(i * 1.05) * 0.57, y: 0.48, z: cos(i * 1.05) * 0.57, w: 0.26, h: 0.26, d: 0.1, turn: i * 60, color: "#ffe0a8" }); } }
        "well" => { for r in 0..3 { for i in 0..10 { let a = (i + (r % 2) * 0.5) * 0.628; solid_block(#{ x: sin(a) * 0.68, y: 0.16 + r * 0.27, z: cos(a) * 0.68, w: 0.42, h: 0.25, d: 0.24, turn: a * 57.3, round: 0.05, color: mix("#9aa6c8", "#6f7ba6", ((i * 3 + r) % 4) / 3.0) }); } } solid_can(#{ y: 0.42, w: 1.12, h: 0.1, color: "#26407a" }); for x in [-0.72, 0.72] { solid_can(#{ x: x, y: 1.25, w: 0.12, h: 1.3, color: "#c9743f" }); } for k in [-1, 1] { solid_block(#{ y: 2.02, z: k * 0.3, w: 1.9, h: 0.1, d: 0.78, tilt: k * 32, round: 0.03, color: "#e2574c" }); } }
        "pumpkin" => { for i in 0..9 { let a = i * 0.698; solid_ball(#{ x: sin(a) * 0.36, y: 0.52, z: cos(a) * 0.36, w: 0.72, h: 1.0, d: 0.72, color: if i % 2 == 0 { "#ff9636" } else { "#f2822a" } }); } solid_stalk(#{ y: 0.95, w: 0.2, h: 0.36, top: 0.7, lean_x: 0.15, color: "#4f9a4a" }); solid_ball(#{ x: 0.4, y: 1.0, z: 0.1, w: 0.5, h: 0.08, d: 0.34, color: "#58b863" }); }
        "stump" => { solid_can(#{ y: 0.42, w: 1.25, h: 0.86, top: 0.88, round: 0.04, color: "#a5673f", look: "wood" }); solid_can(#{ y: 0.86, w: 1.08, h: 0.04, color: "#f0c890" }); solid_can(#{ y: 0.88, w: 0.82, h: 0.03, color: "#3a2440" }); for i in 0..5 { solid_ball(#{ x: sin(i * 1.25 + 0.3) * 0.6, y: 0.1, z: cos(i * 1.25 + 0.3) * 0.6, w: 0.42, h: 0.3, d: 0.42, color: "#a5673f" }); } solid_can(#{ x: 0.6, y: 0.5, z: 0.35, w: 0.34, h: 0.1, round: 0.04, color: "#ff7f6a" }); solid_can(#{ x: 0.5, y: 0.28, z: 0.48, w: 0.28, h: 0.09, round: 0.04, color: "#ff7f6a" }); }
        "beehive" => { solid_can(#{ y: 0.12, w: 1.1, h: 0.24, round: 0.04, color: "#7a6ac0" }); for i in 0..5 { solid_can(#{ y: 0.36 + i * 0.26, w: [1.05, 1.2, 1.1, 0.86, 0.5][i], h: 0.3, round: 0.14, color: if i % 2 == 0 { "#ffc93d" } else { "#f5b32a" } }); } solid_can(#{ y: 0.52, z: 0.55, w: 0.34, h: 0.14, tilt: 90, color: "#4a2f4a" }); for i in 0..2 { solid_ball(#{ x: 0.6 - i * 1.1, y: 1.2 + i * 0.3, z: 0.4, w: 0.2, h: 0.15, d: 0.15, color: "#ffd34d", look: "glow" }); } }
        "kennel" => { solid_block(#{ y: 0.5, w: 1.3, h: 1.0, d: 1.0, round: 0.04, color: "#58a8e0" }); solid_can(#{ y: 0.42, z: 0.49, w: 0.66, h: 0.06, tilt: 90, color: "#243060" }); solid_block(#{ y: 0.2, z: 0.49, w: 0.66, h: 0.4, d: 0.06, color: "#243060" }); for k in [-1, 1] { solid_block(#{ x: k * 0.4, y: 1.18, w: 1.0, h: 0.13, d: 1.24, roll: k * 38, round: 0.04, color: "#e2574c" }); } solid_ball(#{ y: 1.0, z: 0.52, size: 0.22, color: "#fff3dc" }); }
        "wagon" => { // (A toy wagon: slatted sides, wheels with spokes, and a handle to pull it by)
            put_box(0, 0.54, 0, 1.44, 0.1, 0.9, "#9a2a24", 0.03); put_box(0, 0.6, 0, 1.34, 0.05, 0.8, "#5a2430");
            for r in 0..2 { for k in [-1, 1] { put_box(0, 0.7 + r * 0.23, k * 0.47, 1.56, 0.19, 0.09, if r == 0 { "#e2574c" } else { "#ee6a5c" }, 0.04); put_box(k * 0.75, 0.7 + r * 0.23, 0, 0.09, 0.19, 0.9, if r == 0 { "#e2574c" } else { "#ee6a5c" }, 0.04); } }
            for x in [-0.72, 0, 0.72] { put_box(x, 0.8, 0.52, 0.11, 0.54, 0.05, "#fff3dc", 0.02); for y in [0.68, 0.92] { put_ball(x, y, 0.55, 0.05, "#ffc83d"); } }
            for x in [-0.46, 0.46] { put_rod(x, 0.3, 0, 0.08, 1.0, "#6b78b0", 90, 0); for z in [-0.5, 0.5] { solid_can(#{ x: x, y: 0.3, z: z, w: 0.62, h: 0.14, tilt: 90, round: 0.05, color: "#33406e" }); solid_can(#{ x: x, y: 0.3, z: z + 0.03, w: 0.46, h: 0.12, tilt: 90, round: 0.02, color: "#fff3dc" }); if z > 0 { for i in 0..3 { solid_block(#{ x: x, y: 0.3, z: z + 0.07, w: 0.44, h: 0.06, d: 0.08, roll: i * 60, color: "#e2574c" }); } solid_ball(#{ x: x, y: 0.3, z: z + 0.11, size: 0.15, color: "#ffc83d" }); } } }
            put_rod(1.02, 0.6, 0, 0.08, 0.72, "#33406e", 0, 52); solid_can(#{ x: 1.3, y: 0.83, w: 0.1, h: 0.5, tilt: 90, round: 0.04, color: "#ffc83d" }); }
        "mushroom" => { solid_can(#{ y: 0.4, w: 0.6, h: 0.8, top: 0.8, round: 0.1, color: "#fff0dc" }); solid_ball(#{ y: 0.98, w: 1.6, h: 0.95, d: 1.4, color: "#e8415f" }); solid_can(#{ y: 0.76, w: 1.36, h: 0.08, round: 0.03, color: "#ffe0c4" }); for p in [[0, 1.2, 0.52, 0.3], [-0.48, 1.12, 0.35, 0.24], [0.5, 1.15, 0.3, 0.26], [0.15, 1.42, 0.05, 0.26], [-0.3, 1.38, -0.05, 0.2]] { solid_ball(#{ x: p[0], y: p[1], z: p[2], size: p[3], color: "#fffaf0" }); } }
        "watering can" => { solid_can(#{ y: 0.46, w: 1.05, h: 0.9, top: 0.94, round: 0.05, color: "#4fb8a8" }); solid_can(#{ y: 0.92, w: 1.04, h: 0.1, round: 0.04, color: "#7fd8c8" }); solid_can(#{ y: 0.965, w: 0.84, h: 0.03, color: "#1f4a5c" }); solid_can(#{ x: 0.78, y: 0.72, w: 0.18, h: 0.95, roll: 48, color: "#4fb8a8" }); solid_can(#{ x: 1.12, y: 1.05, w: 0.24, h: 0.2, top: 1.7, roll: 48, round: 0.03, color: "#7fd8c8" }); for i in 0..7 { let a = i * 0.45 + 0.15; solid_ball(#{ x: -0.48 - sin(a) * 0.34, y: 0.55 + cos(a) * 0.34, size: 0.15, color: "#7fd8c8" }); } }
        "tree" => { solid_can(#{ y: 0.55, w: 1.0, h: 1.1, top: 0.8, round: 0.05, color: "#8a5a6a", look: "wood" }); solid_can(#{ y: 1.1, w: 0.78, h: 0.05, color: "#35203c" }); for k in [-1, 1] { solid_can(#{ x: k * 0.62, y: 1.2, z: -0.1, w: 0.24, h: 0.95, roll: k * 38, color: "#8a5a6a", look: "wood" }); for i in 0..5 { solid_ball(#{ x: k * (0.95 + sin(i * 1.9) * 0.22), y: 1.65 + (i % 3) * 0.17, z: -0.1 + cos(i * 1.9) * 0.24, size: 0.56, color: if i % 2 == 0 { "#58b863" } else { "#3f9a56" }, look: "grass" }); } } for i in 0..4 { solid_ball(#{ x: sin(i * 1.6) * 0.5, y: 0.12, z: cos(i * 1.6) * 0.45, w: 0.44, h: 0.28, d: 0.44, color: "#8a5a6a" }); } }
        "boat" => { // (A rowing boat: three rows of planks that meet at the bow, a flat stern, a seat, and an oar)
            for r in 0..3 { let far = 0.36 + r * 0.075; for k in [-1, 1] { for i in 0..8 { let t = i / 8.0; let u = (i + 1) / 8.0; let xa = -0.95 + t * 1.95; let xb = -0.95 + u * 1.95; let za = far * (1.0 - max(t - 0.25, 0.0) ** 2.0 * 1.72); let zb = far * (1.0 - max(u - 0.25, 0.0) ** 2.0 * 1.72); let long = distance(xa, za, xb, zb);
                put_turned((xa + xb) / 2.0, 0.17 + r * 0.19 + t * t * 0.16, k * (za + zb) / 2.0, long + 0.05, 0.2, 0.09, if r == 2 { "#fff3dc" } else if r == 1 { "#e2574c" } else { "#c0392f" }, k * atan((za - zb) / (xb - xa)).to_degrees()); } } put_box(-0.95, 0.17 + r * 0.19, 0, 0.1, 0.2, far * 1.95, if r == 2 { "#fff3dc" } else { "#c0392f" }, 0.03); }
            solid_can(#{ x: -0.12, y: 0.5, w: 1.62, d: 0.7, h: 0.05, color: "#5a3350" }); put_box(-0.42, 0.5, 0, 1.0, 0.049, 0.82, "#5a3350"); solid_can(#{ x: 1.0, y: 0.5, w: 0.13, h: 0.86, roll: 8, round: 0.04, color: "#ffc83d" }); put_box(-0.62, 0.56, 0, 0.26, 0.07, 0.8, "#ffd98a", 0.02);
            solid_can(#{ x: 0.42, y: 0.86, z: 0.36, w: 0.08, h: 1.3, roll: 62, color: "#ffd98a" }); solid_block(#{ x: 1.08, y: 1.2, z: 0.36, w: 0.2, h: 0.46, d: 0.07, roll: 62, round: 0.04, color: "#e2574c" }); }
        "crate" => { // (Boards in a frame, a star burned into its front, and its lid leaning on it)
            put_box(0, 0.5, 0, 1.08, 0.94, 0.94, "#a86a34"); for i in 0..4 { put_box(0, 0.14 + i * 0.24, 0, 1.12, 0.22, 0.98, if i % 2 == 0 { "#e8a35a" } else { "#dc944a" }, 0.03); }
            for x in [-0.54, 0.54] { for z in [-0.47, 0.47] { put_box(x, 0.5, z, 0.17, 1.02, 0.17, "#c97f3c", 0.03); for y in [0.1, 0.9] { put_ball(x, y, z + 0.085, 0.065, "#6a4a7a"); } } }
            for y in [0.09, 0.94] { for k in [-1, 1] { put_box(0, y, k * 0.49, 0.96, 0.15, 0.12, "#c97f3c", 0.03); put_box(k * 0.55, y, 0, 0.12, 0.15, 0.84, "#c97f3c", 0.03); } } put_box(0, 0.975, 0, 0.92, 0.03, 0.78, "#4a2f4a");
            solid_star(#{ y: 0.51, z: 0.5, w: 0.44, h: 0.44, d: 0.08, color: "#fff3dc" });
            for i in 0..4 { solid_block(#{ x: 0.82 + 0.0, y: 0.42, z: (i - 1.5) * 0.23, w: 0.07, h: 0.96, d: 0.215, roll: -14, round: 0.02, color: if i % 2 == 0 { "#e8a35a" } else { "#dc944a" } }); } for y in [-0.3, 0.3] { solid_block(#{ x: 0.87 - sin(0.244) * -y * -1.0, y: 0.42 + y, z: 0, w: 0.07, h: 0.13, d: 0.9, roll: -14, round: 0.02, color: "#c97f3c" }); } }
        "basket" => { // (Woven, with a hoop to carry it by, a checked cloth over its edge, and a fish beside it)
            draw_basket(0, 0, 0, 1.36, 0.9, "#e0a94c"); solid_can(#{ y: 0.86, w: 1.12, h: 0.04, color: "#4a2f4a" });
            for i in 0..13 { let a = -1.5 + i * 0.25; solid_ball(#{ x: sin(a) * 0.66, y: 0.85 + cos(a) * 0.66, z: -0.12, w: 0.2, h: 0.15, d: 0.15, roll: a.to_degrees(), color: if i % 2 == 0 { "#d99f45" } else { "#f0c878" } }); }
            for i in 0..5 { for r in 0..3 { let a = (i - 2) * 0.17 - 0.62; solid_block(#{ x: sin(a) * (0.69 - r * 0.025), y: 0.93 - r * 0.13, z: cos(a) * (0.69 - r * 0.025), w: 0.135, h: 0.14, d: 0.06, turn: a.to_degrees(), color: if (i + r) % 2 == 0 { "#e2574c" } else { "#ffffff" } }); } }
            solid_ball(#{ x: 0.78, y: 0.16, z: 0.5, w: 0.56, h: 0.28, d: 0.18, color: "#7fd0f0" }); for k in [-1, 1] { solid_ball(#{ x: 1.08, y: 0.16 + k * 0.08, z: 0.5, w: 0.26, h: 0.1, d: 0.08, roll: -k * 38, color: "#5ab0e0" }); } put_ball(0.62, 0.2, 0.585, 0.07, "#ffffff"); put_ball(0.61, 0.2, 0.61, 0.04, "#262a52"); solid_ball(#{ x: 0.8, y: 0.31, z: 0.5, w: 0.24, h: 0.12, d: 0.06, color: "#5ab0e0" }); }
        "buoy" => { solid_can(#{ y: 0.2, w: 1.35, h: 0.36, round: 0.14, color: "#ffffff" }); solid_can(#{ y: 0.75, w: 1.05, h: 0.8, top: 0.5, round: 0.05, color: "#e2394c" }); solid_can(#{ y: 0.72, w: 0.88, h: 0.24, top: 0.84, color: "#ffffff" }); solid_can(#{ y: 1.2, w: 0.3, h: 0.24, color: "#33406e" }); solid_ball(#{ y: 1.4, size: 0.34, color: "#ffe28a", look: "glow" }); }
        "rock" => { for p in [[0, 0.5, 0.1, 1.3, 1.05, 0.95], [-0.62, 0.3, 0.3, 0.75, 0.6, 0.7], [0.62, 0.36, 0.2, 0.8, 0.75, 0.7]] { solid_ball(#{ x: p[0], y: p[1], z: p[2], w: p[3], h: p[4], d: p[5], color: "#8792bd", look: "rock" }); } for i in 0..4 { solid_ball(#{ x: -0.35 + i * 0.25, y: 0.86 - (i % 2) * 0.1, z: 0.38, w: 0.34, h: 0.14, d: 0.24, color: "#7fcf9a" }); } }
        "umbrella" => { solid_can(#{ y: 0.9, z: 0.1, w: 0.09, h: 1.8, color: "#fff3dc" }); for i in 0..2 { solid_can(#{ y: 1.05 + i * 0.28, z: 0.1, w: 1.75 - i * 0.87, h: 0.28, top: 0.5 - i * 0.4, color: if i == 0 { "#3fa7c9" } else { "#fff3dc" }, sides: 6 }); } solid_block(#{ x: 0, y: 0.04, z: 0.65, w: 1.35, h: 0.07, d: 0.7, round: 0.03, color: "#ffd34d" }); solid_block(#{ x: 0, y: 0.05, z: 0.65, w: 0.35, h: 0.08, d: 0.7, color: "#ff8f5c" }); }
        "shell" => { solid_ball(#{ y: 0.42, z: 0.1, w: 1.5, h: 0.95, d: 0.9, color: "#ff9fb8" }); for i in 0..7 { let a = (i - 3) * 0.42; solid_ball(#{ x: sin(a) * 0.55, y: 0.5 + cos(a) * 0.32, z: 0.32, w: 0.22, h: 0.85, d: 0.5, roll: a * 50, color: if i % 2 == 0 { "#ffd0dc" } else { "#ff86a8" } }); } solid_ball(#{ y: 0.18, z: 0.55, w: 0.6, h: 0.34, d: 0.3, color: "#ffd0dc" }); }
        "chest" => { // (Open: planks bound in gold, a round lid leaning back, a lock, handles, and coins that show)
            put_box(0, 0.06, 0, 1.5, 0.12, 1.0, "#5a3aa8", 0.03); for i in 0..3 { put_box(0, 0.23 + i * 0.22, 0, 1.4, 0.205, 0.9, if i % 2 == 0 { "#8b5fe0" } else { "#7a4fd0" }, 0.04); }
            for x in [-0.64, 0.0, 0.64] { put_box(x, 0.43, 0, 0.16, 0.8, 0.95, "#ffc83d", 0.03); for y in [0.2, 0.62] { put_ball(x, y, 0.48, 0.08, "#fff0b0"); } }
            put_box(0, 0.8, 0.43, 1.5, 0.09, 0.1, "#ffd96a", 0.03); for x in [-0.72, 0.72] { put_box(x, 0.8, 0, 0.1, 0.09, 0.95, "#ffd96a", 0.03); solid_can(#{ x: x * 1.05, y: 0.45, w: 0.3, h: 0.08, roll: 90, round: 0.03, color: "#ffd96a" }); } put_box(0, 0.79, 0, 1.3, 0.04, 0.75, "#33204c");
            for i in 0..9 { let a = i * 2.4; solid_can(#{ x: sin(a) * 0.52, y: 0.84, z: cos(a) * 0.25, w: 0.24, h: 0.05, tilt: 18, roll: (i % 3 - 1) * 22, round: 0.015, color: if i % 2 == 0 { "#ffc83d" } else { "#ffe48a" } }); }
            for i in 0..5 { let a = (i - 2) * 38.0; let q = a.to_radians(); solid_block(#{ y: 1.22 + sin(q) * 0.4, z: -0.52 - cos(q) * 0.2, w: 1.42, h: 0.31, d: 0.12, tilt: -a, round: 0.03, color: if i % 2 == 0 { "#a47cf0" } else { "#9468e6" } }); for x in [-0.64, 0.0, 0.64] { solid_block(#{ x: x, y: 1.22 + sin(q) * 0.4, z: -0.5 - cos(q) * 0.2, w: 0.16, h: 0.32, d: 0.16, tilt: -a, round: 0.03, color: "#ffc83d" }); } } put_box(0, 1.22, -0.52, 1.36, 0.72, 0.06, "#4a2f7a", 0.03);
            put_box(0, 0.6, 0.5, 0.32, 0.34, 0.1, "#ffd96a", 0.06); solid_can(#{ y: 0.64, z: 0.555, w: 0.12, h: 0.03, tilt: 90, color: "#33204c" }); put_box(0, 0.55, 0.555, 0.06, 0.14, 0.03, "#33204c"); }
        "rope" => { for r in 0..4 { for i in 0..14 { let a = i * 0.449 + r * 0.2; solid_ball(#{ x: sin(a) * 0.56, y: 0.13 + r * 0.2, z: cos(a) * 0.56, w: 0.32, h: 0.23, d: 0.32, color: if (i + r) % 2 == 0 { "#ffe0a0" } else { "#e8bb6a" } }); } } solid_can(#{ y: 0.5, w: 0.8, h: 0.05, color: "#4a2f4a" }); }
        "lighthouse" => { for i in 0..4 { solid_can(#{ y: 0.24 + i * 0.4, w: 0.98 - i * 0.12, h: 0.42, top: 0.88, color: if i % 2 == 0 { "#ffffff" } else { "#e2394c" } }); } solid_can(#{ y: 1.7, w: 0.78, h: 0.1, round: 0.03, color: "#33406e" }); solid_can(#{ y: 1.9, w: 0.42, h: 0.34, color: "#ffe28a", look: "glow" }); solid_can(#{ y: 2.2, w: 0.64, h: 0.32, top: 0.1, color: "#e2394c" }); solid_can(#{ y: 0.2, z: 0.43, w: 0.32, h: 0.4, d: 0.12, round: 0.04, color: "#33406e" }); }
        "tent" => { for k in [-1, 1] { solid_block(#{ x: k * 0.42, y: 0.66, w: 0.1, h: 1.6, d: 1.15, roll: -k * 32, round: 0.03, color: "#ff8f3d" }); solid_block(#{ x: k * 0.43, y: 0.67, w: 0.11, h: 1.6, d: 0.28, roll: -k * 32, round: 0.02, color: "#ffd98a" }); } solid_block(#{ y: 0.4, z: 0.2, w: 0.85, h: 0.8, d: 0.5, color: "#4a2f5c" }); solid_ball(#{ y: 0.4, z: 0.46, size: 0.2, color: "#ffe28a", look: "glow" }); solid_can(#{ y: 1.55, w: 0.05, h: 0.4, color: "#fff3dc" }); solid_block(#{ x: 0.16, y: 1.66, w: 0.3, h: 0.17, d: 0.04, color: "#e2394c" }); }
        "snowman" => { solid_ball(#{ y: 0.46, w: 1.15, h: 1.0, d: 1.05, color: "#ffffff" }); solid_ball(#{ y: 1.22, w: 0.8, h: 0.76, d: 0.75, color: "#ffffff" }); for x in [-0.14, 0.14] { solid_ball(#{ x: x, y: 1.3, z: 0.35, size: 0.1, color: "#262a52" }); } solid_can(#{ y: 1.18, z: 0.5, w: 0.13, h: 0.36, top: 0.1, tilt: 90, color: "#ff8f3d" }); solid_can(#{ y: 0.9, w: 0.76, h: 0.16, round: 0.07, color: "#3fa7c9" }); solid_block(#{ x: 0.24, y: 0.7, z: 0.45, w: 0.17, h: 0.42, d: 0.09, round: 0.03, color: "#3fa7c9" }); for y in [0.4, 0.62] { solid_ball(#{ y: y, z: 0.53, size: 0.11, color: "#262a52" }); } for k in [-1, 1] { solid_can(#{ x: k * 0.7, y: 0.75, w: 0.07, h: 0.6, roll: k * 55, color: "#8a5a6a" }); } }
        "igloo" => { solid_ball(#{ y: 0.12, w: 1.75, h: 1.9, d: 1.5, color: "#d4ecff" }); for r in 0..3 { for i in 0..9 { let e = 0.2 + r * 0.42; let a = (i + (r % 2) * 0.5) * 0.698; solid_block(#{ x: sin(a) * cos(e) * 0.86, y: 0.12 + sin(e) * 0.93, z: cos(a) * cos(e) * 0.73, w: 0.5 - r * 0.1, h: 0.32, d: 0.1, turn: a * 57.3, tilt: -e * 50, round: 0.05, color: "#f4fbff" }); } } solid_can(#{ y: 0.3, z: 0.75, w: 0.75, h: 0.4, tilt: 90, round: 0.05, color: "#f4fbff" }); solid_can(#{ y: 0.28, z: 0.94, w: 0.5, h: 0.05, tilt: 90, color: "#2f4a86" }); }
        "sled" => { for z in [-0.4, 0.4] { solid_can(#{ y: 0.12, z: z, w: 0.1, h: 1.8, roll: 90, color: "#5d6a92" }); solid_ball(#{ x: 0.92, y: 0.22, z: z, size: 0.2, color: "#5d6a92" }); } solid_block(#{ y: 0.34, w: 1.6, h: 0.12, d: 0.95, round: 0.04, color: "#e2394c" }); solid_ball(#{ x: -0.1, y: 0.56, w: 1.35, h: 0.6, d: 0.95, color: "#4fb8a8" }); solid_can(#{ y: 0.8, x: -0.1, w: 0.7, h: 0.1, round: 0.04, color: "#7fd8c8" }); }
        "pine" => { solid_can(#{ y: 0.15, w: 0.3, h: 0.36, color: "#8a5a6a" }); for i in 0..4 { solid_can(#{ y: 0.55 + i * 0.42, w: 1.5 - i * 0.32, h: 0.62, top: 0.25, round: 0.03, color: "#2f8a5f" }); solid_can(#{ y: 0.78 + i * 0.42, w: 0.95 - i * 0.22, h: 0.22, top: 0.45, round: 0.03, color: "#ffffff" }); } solid_star(#{ y: 2.2, w: 0.36, h: 0.36, d: 0.12, color: "#ffd34d", look: "glow" }); }
        "logs" => { for p in [[0.2, 0.32], [0.2, -0.32], [0.62, 0.0]] { solid_can(#{ y: p[0] + 0.03, z: p[1] + 0.15, w: 0.52, h: 1.6, roll: 90, round: 0.04, color: "#a5673f", look: "wood" }); for k in [-1, 1] { solid_can(#{ x: k * 0.8, y: p[0] + 0.03, z: p[1] + 0.15, w: 0.42, h: 0.04, roll: 90, color: "#f0c890" }); } } solid_ball(#{ y: 0.88, z: 0.15, w: 1.3, h: 0.24, d: 0.42, color: "#ffffff" }); }
        "snow pile" => { for p in [[0, 0.25, 0, 1.7, 1.0, 1.3], [-0.6, 0.15, 0.25, 0.9, 0.7, 0.8], [0.62, 0.18, 0.15, 0.9, 0.75, 0.8]] { solid_ball(#{ x: p[0], y: p[1], z: p[2], w: p[3], h: p[4], d: p[5], color: "#f2f8ff" }); } solid_can(#{ x: 0.62, y: 0.95, z: -0.05, w: 0.08, h: 1.2, roll: 14, color: "#c9743f" }); solid_block(#{ x: 0.8, y: 1.55, z: -0.05, w: 0.34, h: 0.1, d: 0.12, roll: 14, round: 0.03, color: "#e2394c" }); }
        "gift" => { // (Its lid leans on it, with the bow still tied)
            put_box(0, 0.47, 0, 1.15, 0.92, 1.0, "#4a8fe0", 0.05); for i in 0..8 { put_ball([-0.36, 0.34, -0.4, 0.38, -0.3, 0.3, -0.42, 0.42][i], 0.14 + i * 0.1, 0.49, 0.1, "#a8d4ff"); }
            put_box(0, 0.47, 0, 0.24, 0.94, 1.04, "#ffd34d", 0.02); put_box(0, 0.47, 0, 1.19, 0.94, 0.24, "#ffd34d", 0.02); for k in [-1, 1] { put_box(0, 0.93, k * 0.47, 1.17, 0.07, 0.08, "#7fbcff", 0.02); put_box(k * 0.55, 0.93, 0, 0.08, 0.07, 1.0, "#7fbcff", 0.02); } put_box(0, 0.955, 0, 1.0, 0.03, 0.86, "#22336a");
            solid_block(#{ x: 0.86, y: 0.52, z: 0.1, w: 1.2, h: 0.2, d: 1.1, roll: 68, round: 0.05, color: "#6fb0f8" }); solid_block(#{ x: 0.87, y: 0.52, z: 0.1, w: 1.22, h: 0.22, d: 0.24, roll: 68, round: 0.02, color: "#ffd34d" });
            for k in [-1, 1] { solid_ball(#{ x: 1.04 + k * 0.07, y: 0.62 + k * 0.17, z: 0.1, w: 0.18, h: 0.34, d: 0.26, roll: -20 + k * 24, color: "#ffe48a" }); } solid_ball(#{ x: 1.03, y: 0.62, z: 0.1, size: 0.16, color: "#ffb52e" }); }
        "bell" => { for x in [-0.72, 0.72] { solid_can(#{ x: x, y: 0.9, w: 0.16, h: 1.8, color: "#7a6ac0" }); } solid_block(#{ y: 1.8, w: 1.8, h: 0.18, d: 0.3, round: 0.05, color: "#7a6ac0" }); solid_can(#{ y: 1.12, w: 1.0, h: 0.85, top: 0.55, round: 0.1, color: "#ffc83d" }); solid_can(#{ y: 0.72, w: 1.12, h: 0.13, round: 0.05, color: "#f0a92a" }); solid_ball(#{ y: 0.62, size: 0.24, color: "#c9743f" }); solid_block(#{ y: 0.24, z: 0.1, w: 1.2, h: 0.46, d: 0.7, round: 0.06, color: "#f2f8ff" }); }
        "kettle" => { solid_ball(#{ y: 0.52, w: 1.35, h: 1.0, d: 1.25, color: "#4b5688" }); solid_can(#{ y: 0.95, w: 1.05, h: 0.15, round: 0.06, color: "#6b78b0" }); solid_can(#{ y: 1.02, w: 0.84, h: 0.03, color: "#7a3f3a" }); for i in 0..5 { let a = i * 1.257; solid_can(#{ x: sin(a) * 0.55, y: 0.1, z: cos(a) * 0.5, w: 0.2, h: 0.7, roll: 90, turn: i * 72, color: "#a5673f" }); solid_ball(#{ x: sin(a + 0.6) * 0.62, y: 0.14, z: cos(a + 0.6) * 0.56, w: 0.2, h: 0.34, d: 0.2, color: "#ff9a3d", look: "glow" }); } }
        _ => {}
    }
}
fn tub(w, h, wood, band) { solid_can(#{ y: h * 0.26, w: w * 0.9, h: h * 0.52, top: 1.14, color: wood }); solid_can(#{ y: h * 0.75, w: w * 1.03, h: h * 0.5, top: 0.92, color: wood }); for b in [[0.16, 0.98], [0.5, 1.08], [0.88, 1.02]] { solid_can(#{ y: h * b[0], w: w * b[1], h: 0.12, round: 0.03, color: band }); } solid_can(#{ y: h, w: w * 0.82, h: 0.03, color: "#3a2440" }); }

/* ---- Drawing ---- */

fn draw_ground(land) {
    if model("ground" + land) {
        solid_block(#{ y: -0.5, z: 0, w: 70, h: 1, d: 34, color: ["#5fae62", "#c99a78", "#e4efff"][land], look: ["grass", "plain", "plain"][land] });
        switch land {
            0 => {
                // A path of flat stones that winds down the middle, flowers, and a fence
                for i in 0..14 { solid_can(#{ x: sin(i * 0.8) * 1.2, y: 0.02, z: 8.0 - i * 1.2, w: 0.95, d: 0.7, h: 0.08, round: 0.03, turn: i * 37, color: mix("#b9c0de", "#8f98c4", luck(i)) }); }
                for i in 0..46 { let x = (luck(i) - 0.5) * 9.4; let z = -6.6 + luck(i + 71) * 15.0; solid_stalk(#{ x: x, y: 0, z: z, w: 0.05, h: 0.26, color: "#3f8a4a" }); solid_ball(#{ x: x, y: 0.3, z: z, size: 0.19, color: ["#ff8fb8", "#ffe08a", "#ffffff", "#b79cff"][i % 4] }); }
                for i in 0..15 { solid_block(#{ x: (i - 7) * 0.72, y: 0.5, z: -7.4, w: 0.42, h: 1.0, d: 0.12, round: 0.06, color: "#f4efff" }); } for y in [0.3, 0.7] { solid_block(#{ y: y, z: -7.48, w: 12, h: 0.12, d: 0.08, color: "#d8cff5" }); }
            }
            1 => {
                for i in 0..22 { solid_block(#{ x: 0, y: 0.01, z: -7.0 + i * 0.78, w: 70, h: 0.06, d: 0.72, round: 0.02, color: mix("#d3a07c", "#b98262", luck(i + 5)) }); }
                for i in 0..5 { solid_can(#{ x: (i - 2) * 2.2, y: 0.4, z: -7.3, w: 0.4, h: 1.1, round: 0.06, color: "#7d5a78" }); solid_can(#{ x: (i - 2) * 2.2, y: 0.95, z: -7.3, w: 0.48, h: 0.14, round: 0.05, color: "#ffffff" }); }
                for i in 0..24 { let t = (i % 6) / 5.0; solid_ball(#{ x: (i / 6 - 2 + t) * 2.2, y: 0.8 - sin(t * 3.14159) * 0.25, z: -7.2, w: 0.42, h: 0.13, d: 0.13, color: "#ffe0a0" }); }
                for i in 0..9 { solid_star(#{ x: (luck(i + 3) - 0.5) * 8.6, y: 0.07, z: -6 + luck(i + 40) * 13.5, w: 0.4, h: 0.4, d: 0.1, tilt: -90, color: ["#ff9a7a", "#ffd08a"][i % 2] }); }
            }
            _ => {
                for i in 0..16 { solid_ball(#{ x: (luck(i) - 0.5) * 10.0, y: -0.12, z: -6.5 + luck(i + 31) * 14.5, w: 1.6 + luck(i + 9), h: 0.42, d: 1.1, color: "#f6faff" }); }
                for i in 0..9 { let x = (i - 4) * 1.15; solid_can(#{ x: x, y: 0.7, z: -7.8 - (i % 2) * 0.7, w: 1.3, h: 1.4, top: 0.1, round: 0.03, color: "#2f7f62" }); solid_can(#{ x: x, y: 1.35, z: -7.8 - (i % 2) * 0.7, w: 0.95, h: 1.1, top: 0.1, round: 0.03, color: "#e8f4ff" }); }
                for i in 0..16 { solid_ball(#{ x: sin(i * 0.5) * 1.4 + (i % 2) * 0.24, y: 0.0, z: 8 - i * 0.95, w: 0.24, h: 0.08, d: 0.34, color: "#b4c8ee" }); }
            }
        }
        end_model();
    }
    solid_model("ground" + land, #{ x: 0 });
    // The sea past the pier
    if land == 1 { solid_block(#{ y: 0.03, z: -12.9, w: 70, h: 0.1, d: 11, color: "#3f8fd2", look: "water", flow: this.time * 0.5 }); }
}
fn draw_goo(k, x, y, z, mood) {
    let who = content("folk")[this.goos[k].who];
    solid_goo(#{ name: "little" + k, x: x, y: y, z: z, w: 0.92, h: 0.95, color: who[1], mood: mood, wears: [who[0]] });
}
// Taper, with the lantern in front
fn draw_taper(x, z, mood) {
    let walking = distance(this.lamp[0], this.lamp[1], this.to[0], this.to[1]) > 0.05;
    let hop = if walking { abs(sin(this.time * 11.0)) * 0.16 } else { 0.0 };
    solid_goo(#{ name: "taper", x: x + 0.42, y: hop, z: z + 0.25, w: 0.9, h: 0.9, color: "taper", mood: mood, wears: #{ beanie: "#4b5fc0", scarf: "#4b5fc0" } });
    if model("lantern") {
        solid_can(#{ y: 0.08, w: 0.42, h: 0.12, round: 0.04, color: "#4b3f6e" }); solid_can(#{ y: 0.32, w: 0.32, h: 0.4, round: 0.06, color: "#ffe6a0", look: "glow" }); solid_can(#{ y: 0.6, w: 0.46, h: 0.18, top: 0.4, round: 0.03, color: "#4b3f6e" });
        for i in 0..4 { solid_block(#{ x: sin(i * 1.571 + 0.785) * 0.19, y: 0.32, z: cos(i * 1.571 + 0.785) * 0.19, w: 0.05, h: 0.42, d: 0.05, color: "#4b3f6e" }); } for i in 0..7 { let a = -1.5 + i * 0.5; solid_ball(#{ x: sin(a) * 0.16, y: 0.68 + cos(a) * 0.17, size: 0.06, color: "#4b3f6e" }); }
        end_model();
    }
    solid_model("lantern", #{ x: x - 0.28, y: 0.1 + hop, z: z + 0.45, roll: if walking { sin(this.time * 11.0) * 12.0 } else { sin(this.time * 1.6) * 3.0 } });
}
// Where a goo that moves is: up, over, and down
fn moving_at(m) {
    let t = this.wait / move_time(); let a = this.places[m[1]]; let b = this.places[m[2]]; let pa = peeks(a.kind); let pb = peeks(b.kind);
    if t < 0.22 { let e = t / 0.22; return [a.x + pa[2], pa[0] * e - (1.0 - e) * 1.1, a.z + pa[1]]; }
    if t > 0.78 { let e = max((1.0 - t) / 0.22, 0.0); return [b.x + pb[2], pb[0] * e - (1.0 - e) * 1.1, b.z + pb[1]]; }
    let e = (t - 0.22) / 0.56; let s = e * e * (3.0 - 2.0 * e);
    [a.x + pa[2] + (b.x + pb[2] - a.x - pa[2]) * s, pa[0] + (pb[0] - pa[0]) * s + sin(e * 3.14159) * 1.9, a.z + pa[1] + (b.z + pb[1] - a.z - pa[1]) * s]
}
fn draw() {
    see();
    let map = this.on_map();
    let land = if map { this.trek.page } else { this.plan.land };
    let day = if map { 0.45 } else { this.day };
    sky(mix("#141a44", "#8fd0ff", day), mix("#2b3474", "#ffe3b8", day));
    sunlight(-0.45 + day * 0.1, 0.75, 0.5, 0.55 + day * 0.45);
    this.draw_ground(land);
    let lamps = [];
    let lit = 1.0 + sin(this.time * 7.0) * 0.015;
    if map {
        this.draw_taper(-2.5, -3.3, "happy");
        lamps.push([-2.6, -3.0, 5.0, "#ffc870"]);
    } else {
        // Somebody not found for a while rustles
        let help = -1;
        if this.phase == "seek" && this.still > 7.0 && this.wait % 3.2 < 0.7 { for k in 0..this.goos.len() { if !this.found[k] { help = this.goos[k].at; break; } } }
        for p in 0..this.places.len() {
            let a = this.places[p]; let id = "place " + a.kind;
            if model(id) { make_place(a.kind); end_model(); }
            let shake = if p == help { sin(this.time * 38.0) * 5.0 } else if p == this.wrong && this.wrong_time > 0.0 { sin(this.wrong_time * 28.0) * 5.0 * this.wrong_time } else { 0.0 };
            solid_model(id, #{ x: a.x, z: a.z, roll: shake });
        }
        let movers = [];
        if this.phase == "moves" { for m in this.moves[this.move_n] { movers.push(m[0]); let at = this.moving_at(m); this.draw_goo(m[0], at[0], at[1], at[2], "joy"); lamps.push([at[0], at[2] + 0.4, 2.5, "#7fe0b8"]); } }
        for k in 0..this.goos.len() {
            if movers.contains(k) || this.up[k] <= 0.0 { continue; }
            let a = this.places[this.goos[k].at]; let p = peeks(a.kind); let e = this.up[k]; e = e * (2.0 - e);
            this.draw_goo(k, a.x + p[2], p[0] * e - (1.0 - e) * 1.1, a.z + p[1], if this.phase == "seek" || this.phase == "late" { "surprised" } else { "joy" });
        }
        this.draw_taper(this.lamp[0], this.lamp[1], if this.phase == "won" { "joy" } else { "happy" });
        lamps.push([this.lamp[0] - 0.2, this.lamp[1] - 0.1, (4.3 - this.plan.land * 0.3) * lit * (1.0 - day * 0.9), "#ffd08a"]);
        // Fireflies
        if day < 0.9 { for i in 0..7 { let x = sin(this.time * 0.21 + i * 2.3) * 3.6; let z = cos(this.time * 0.17 + i * 1.7) * 5.5; solid_ball(#{ x: x, y: 1.5 + sin(this.time * 0.9 + i) * 0.4, z: z, size: 0.09, color: "#f4ff9a", look: "glow" }); } }
    }
    dark(#{ color: ["#4a5ab0", "#4e58ae", "#566ac0"][land], much: 0.72 * (1.0 - day), x: 0, z: -1, wide: 20, deep: 26, lamps: lamps });
    if map { this.draw_trek(); } else { this.draw_words(); }
    this.draw_talk();
}
fn draw_words() {
    let h = view_height();
    if this.phase == "won" {
        if this.talking() { return; }
        let m = this.slips;
        this.draw_trek_end(#{ title: if m == 0 { "What a memory!" } else { "All in bed!" }, good: true, stars: this.stars_now(), goo: "taper", says: if m == 0 { "Taper is impressed." } else if m == 1 { "Only one slip." } else { "You made " + m + " slips." } });
        return;
    }
    if this.phase == "ask" && this.hinted { let r = this.boxes[this.goos[this.order[this.asked]].at]; let mid = r[1] + r[3] / 2.0; frame(0.02, mid - 0.13, 0.96, 0.24, 0.06, 0.008, fade("#ffffff", 0.55 + wave(3, 0) * 0.3)); }
    if this.wrong >= 0 && this.wrong_time > 0.0 { let b = this.boxes[this.wrong]; let g = 0.12; let x = b[0] + b[2] / 2.0; let y = b[1] + b[3] / 2.0; plain_oval(x - g / 2.0, y - g / 2.0, g, g, "#d23c4ee0"); sign("cross", x - 0.034, y - 0.034, 0.068, 0.068, "#ffffff"); }
    draw_map_button(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 });
    let name = if this.trek.level > 0 && this.trek.level <= trek_last() { this.trek.level + ". " + this.plan.name } else { this.trek_name() };
    rect(0.19, 0.045, 0.62, 0.09, 0.045, paint("shade")); text(name, 0.5, 0.092, fits(name, 0.56, 0.05), paint("light"));
    if this.talking() { return; }
    if ["seek", "late"].contains(this.phase) {
        // How many are found
        let n = this.goos.len(); let w = n * 0.115 + 0.04; rect(0.5 - w / 2.0, h - 0.165, w, 0.13, 0.05, paint("shade"));
        let seen = 0;
        for f in this.found { if f { seen += 1; } }
        for i in 0..n { let x = 0.5 + (i - (n - 1) / 2.0) * 0.115; if i < seen { sign("star", x - 0.04, h - 0.14, 0.08, 0.08, "star"); } else { plain_oval(x - 0.035, h - 0.135, 0.07, 0.07, "#ffffff30"); text("?", x, h - 0.098, 0.05, paint("light")); } }
    }
    if this.phase == "moves" { hint(if this.moves[this.move_n].len() > 1 { "Two are trading places!" } else { "Somebody is moving!" }, h - 0.09); }
    if this.phase == "dawn" { hint("Good morning!", h - 0.09); }
    if ["ask", "right", "peek"].contains(this.phase) {
        let who = content("folk")[this.goos[this.order[this.asked]].who];
        rect(0.04, h - 0.225, 0.92, 0.2, 0.05, paint("panel"));
        goo(#{ name: "asked" + this.asked, x: 0.07, y: h - 0.205, size: 0.16, color: who[1], mood: "happy" });
        worn_picture(who[0], 0.24, h - 0.195, 0.14, "");
        text("Where is the one", 0.67, h - 0.155, 0.055, paint("ink")); let words = "with " + who[2] + "?"; text(words, 0.67, h - 0.085, fits(words, 0.52, 0.055), paint("ink"));
    }
    if this.phase == "ask" { rect(0.85, 0.03, 0.12, 0.12, 0.04, "#7a5cc8"); rect(0.885, 0.065, 0.05, 0.055, 0.012, "#ffe08a"); rect(0.878, 0.055, 0.064, 0.016, 0.006, "#ffffff"); rect(0.878, 0.115, 0.064, 0.016, 0.006, "#ffffff"); rect(0.899, 0.042, 0.022, 0.014, 0.005, "#ffffff"); }
}

/* ---- A demo ---- */

// (A try of its own, so it's never what the player sees next, and no story)
fn watch_start() { this.tries = 1000 + random(90000); this.told = content("tale").keys(); this.hush(); this.trek_play(pick([8, 18, 26])); }

fn next_press() {
    let next = this.trek_demo(this.phase == "won"); if next != () { return next; }
    if this.phase == "ask" { return #{ act: ["spot", "place" + this.goos[this.order[this.asked]].at], aim: 1.0, rest: 0.3 }; }
    // It goes round the hiding places, always on to the nearest one it hasn't lit
    if this.phase != "seek" || distance(this.lamp[0], this.lamp[1], this.to[0], this.to[1]) > 0.05 { return (); }
    if this.wait < 0.5 || this.lit == () { this.lit = []; }
    let best = -1; let near = 99.0;
    for p in 0..this.places.len() { let a = this.places[p]; let far = distance(this.lamp[0], this.lamp[1], a.x, a.z + 1.15); if far < near && !this.lit.contains(p) { near = far; best = p; } }
    if best < 0 { this.lit = []; return (); }
    this.lit.push(best);
    #{ act: ["spot", "place" + best], aim: 0.35, rest: 0.55 }
}

// A plank turned to face another way
fn put_turned(x, y, z, w, h, d, color, turn) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, round: 0.03, turn: turn, color: color }); }
