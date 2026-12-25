// Flip World. A room is rows of letters as it stands at first: # wall, @ you, & a friend who has to get out too, X the way out,
// b a stone, o a balloon, which falls up, k a key and K its lock, g glass, which a stone breaks when it falls on it, s
// brambles, which a stone flattens, and ^ > v < grates, which let things through only that way. `way` is a way out (l and r
// for turns to the left and right) in the fewest turns there are, `par`.
//
// How things stand is a list, `at`: which side of the room is down (0 bottom, 1 left, 2 top, 3 right), how many keys you
// have, bits for each glass, bramble, and lock that's gone, and then the square of each loose thing, -1 for one that's out
// or used, and -2 for a goo caught in brambles. The rules at the end of this script have `hall` as `this`.

fn theme() { #{ button: "#ff6f91", good: "#2f9e55", star: "#ffc83d", path: "#fff1b8", panel: "#fffffff4" } }
fn journey() { let pages = []; for l in content("lands") { pages.push(l.name); } #{ pages: pages, each: 10, names: "levels", called: "Room", wild: "Tumble", more: "More rooms", daily: false } }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), told: [], talk: [], said: 0, quiet: 0.0, time: 0.0, setup: 0,
        plan: #{}, land: 0, hall: #{}, at: [], past: "", act: (), next: "", hints: 0, won: 0, end: 0.0,
        known: "", good: 0, state: "way", seek: 0, asked: false, tip: "", says: "", says_time: 0.0, press: (), lean: 0.0
    };
    game.trek.screen = "map";
    game.load(first_level());
    game.tell("start");
    game
}

/* ---- Rooms ---- */

// A made room: one that was worked out beforehand, begun on another of its sides or as in a mirror each time round
fn make(plan) {
    let all = content("rooms"); let n = plan.number - trek_last() - 1;
    if n < 0 { n = plan.number; }
    let round = n / all.len();
    let room = all[n % all.len()];
    room.land = (n + round) % 4;
    if round % 2 == 1 {
        let rows = []; for row in room.rows { let line = ""; for letter in row.split("") { line = (#{ "<": ">", ">": "<" }[letter] ?? letter) + line; } rows.push(line); }
        room.rows = rows;
        let way = ""; for step in room.way.split("") { way += switch step { "l" => "r", "r" => "l", _ => "" }; }
        room.way = way;
    }
    let words = content("words");
    room.name = words[0][(n * 5 + round) % words[0].len()] + " " + words[1][(n * 3 + n / 12 + round) % words[1].len()];
    room
}

fn load(n) {
    let plan = if n <= trek_last() { content("levels")[n - 1] } else { make_level(n) };
    this.plan = plan; this.land = plan.land ?? trek_page(n);
    this.hall = hall_of(plan.rows);
    this.setup += 1;
    this.at = this.hall.first; this.past = ""; this.hints = 0; this.won = 0; this.end = 0.0;
    this.known = plan.way; this.good = 0;
    this.act = (); this.next = ""; this.press = (); this.lean = 0.0;
    this.unsure();
}
fn unsure() { this.state = if this.known.starts_with(this.past) { "way" } else { "new" }; this.asked = false; this.tip = ""; }

// How things stand after some turns
fn after(turns) { let at = this.hall.first; for way in turns.split("") { if way != "" { at = this.hall.turned(at, way); } } at }

fn turn_room(way) {
    if this.won > 0 { return false; }
    this.act = ();
    if this.hall.stuck(this.at) { this.say("Caught in the brambles! Take back a turn."); sound("no"); return true; }
    let film = [];
    let was = this.at;
    this.hall.film = [];
    let to = this.hall.turned(was, way);
    // (The turn goes on from where a finger let go of the room, and one that's still on it keeps its hold)
    let lean = if this.press == () { this.lean } else { 0.0 };
    this.act = #{ was: was, way: way, film: this.hall.film, t: 0.0, heard: 0, lean: lean };
    if this.press == () { this.lean = 0.0; }
    this.hall.film = ();
    this.at = to; this.past += way;
    sound("turn");
    this.unsure();
    if this.hall.out(to) {
        this.won = riddle_stars(this.past.len() + this.hints, this.plan.par);
        this.end = 0.8;
    }
    true
}
fn say(words) { this.says = words; this.says_time = 2.4; }
fn go_back_to(n) {
    if this.won > 0 || n < 0 || n >= this.past.len() { return false; }
    this.past = this.past.sub_string(0, n); this.at = this.after(this.past);
    this.act = (); this.next = ""; this.unsure();
    sound("back");
    true
}

/* ---- Whether there's a way ---- */

fn look(turns, many) {
    if this.known.starts_with(turns) { return "way"; }
    let at = this.after(turns);
    if this.hall.stuck(at) { return "never"; }
    let name = "room " + this.setup;
    let found = this.hall.search(name, "steps_from", at, many);
    if !found.done { return "looking"; }
    if found.left < 0 { return "never"; }
    while found.steps.len() > 0 { let to = found.steps[0]; turns += to[0]; found = this.hall.search(name, "steps_from", to[1], 20); }
    this.known = turns;
    "way"
}
fn think() {
    if this.won > 0 || this.act != () { return; }
    let many = if this.asked { 30 } else { 8 };
    if this.state == "new" {
        let got = this.look(this.past, many);
        if got == "looking" { return; }
        this.state = got;
        if got == "never" { this.state = "seek"; this.seek = this.past.len() - 1; sound("oh"); }
    }
    if this.state == "seek" {
        let got = this.look(this.past.sub_string(0, this.seek), many);
        if got == "looking" { return; }
        if got == "never" { this.seek -= 1; } else { this.state = "lost"; }
    }
    if this.asked && (this.state == "way" || this.state == "lost") {
        this.asked = false;
        if this.state == "way" { this.hints += 1; this.tip = this.known.sub_string(this.past.len(), 1); sound("idea"); }
    }
}
// The first press shows a turn, and the second makes it
fn hint() {
    if this.won > 0 { return false; }
    this.act = ();
    if this.state == "lost" { return this.go_back_to(this.seek); }
    if this.tip != "" { return this.turn_room(this.tip); }
    this.asked = true; this.think();
    true
}

/* ---- Time ---- */

fn turning() { 0.36 }
fn falling() { 0.075 }
fn on_frame(seconds) {
    this.time += seconds;
    if this.on_map() { return true; }
    if this.talk_frame(seconds) { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    // (A room kept while a finger was on it opens with none)
    if this.press != () && fingers().len() == 0 { this.press = (); }
    // Let go of without a turn, the room swings back
    if this.press == () && this.lean != 0.0 { this.lean *= exp(-14.0 * seconds); if abs(this.lean) < 0.1 { this.lean = 0.0; } }
    if this.trek.screen == "end" { return true; }
    if this.act != () {
        this.act.t += seconds;
        let n = ((this.act.t - turning()) / falling()).to_int();
        while this.act != () && this.act.t > turning() && this.act.heard < min(n, this.act.film.len() - 1) { this.act.heard += 1; this.hear(this.act.film[this.act.heard - 1], this.act.film[this.act.heard]); }
        if this.act.t > turning() + this.act.film.len() * falling() { this.act = (); if this.hall.stuck(this.at) { this.say("Caught in the brambles! They tickle."); } }
    }
    if this.won > 0 { if this.act == () { this.end -= seconds; if this.end <= 0.0 { this.finish(); } } return true; }
    if this.act == () && this.next != "" { let way = this.next; this.next = ""; this.turn_room(way); }
    this.think();
    true
}
// What happened between two moments of a fall
fn hear(was, now) {
    let first = this.hall.loose;
    this.look_at_it();
    if was[2] != now[2] {
        let diff = was[2] ^ now[2];
        for i in 0..this.hall.soft.len() { if (diff & (1 << i)) != 0 { let q = this.hall.soft[i]; let k = this.hall.fix[q]; sound(switch k { "g" => "glass", "s" => "flat", _ => "lock" }); this.pop(q, switch k { "g" => "ice", "s" => "leaf", _ => "gold" }, 18); } }
    }
    if now[1] > was[1] { sound("key"); }
    let land = false;
    for i in first..now.len() {
        if now[i] == -1 && was[i] >= 0 && i < first + this.hall.goos { sound("out"); this.pop(this.hall.exit, "star", 20); }
        if now[i] == -2 && was[i] >= 0 { sound("tickle"); }
        if now[i] == was[i] && now[i] >= 0 && this.act.heard > 1 && this.act.film[this.act.heard - 2][i] != now[i] { land = true; }
    }
    if land { sound("land"); }
}
fn pop(q, color, many) { let at = this.spot(q, this.at[0] * 90.0); let p = on_screen(at[0], at[1], 0.4); if p != () { burst(p.x, p.y, color, many); } }
fn finish() {
    this.trek_won(this.won); this.trek.screen = "end"; sound("win");
    if this.trek.level == trek_last() { this.tell("end"); }
}

/* ---- What the player does ---- */

fn begin(n) { this.load(n); if n > trek_last() { this.tell("wild"); } else { this.tell("room" + n); } }

// On a phone held sideways: the room, and beside it the name over the buttons
fn sideways() { if this.trek.screen != "play" || this.talking() { () } else { [[0.0, 0.19, 1.0, 0.93], [0.02, 0.02, 0.96, 0.14], [0.02, 1.122, 0.96, 0.36]] } }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }];
    // (Nothing to press until the end is told, or leaving now would lose it)
    if this.won > 0 { return []; }
    let none = this.past == "";
    for s in riddle_row([["left", 1.25, "Turn", "Turn the room to the left"], ["undo", 0.85, "Undo", "Take back a turn", none], ["again", 0.85, "Again", "Start the room again", none], ["hint", 0.85, if this.asked { "Hm..." } else if this.tip != "" { "Do it" } else { "Hint" }, if this.tip != "" { "Make the turn that's shown" } else { "Show a good turn" }], ["right", 1.25, "Turn", "Turn the room to the right"]]) { all.push(s); }
    if this.state == "lost" { all.push(#{ id: "good", x: 0.14, y: view_height() - 0.29, w: 0.72, h: 0.1, label: "Go back to when it could be done" }); }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.trek.screen != "play" { return this.trek_spot(id); }
    let done = switch id {
        "map" => { this.act = (); return this.trek_spot(id); }
        "left" => this.press_turn("l"),
        "right" => this.press_turn("r"),
        "undo" => this.go_back_to(this.past.len() - 1),
        "again" => this.go_back_to(0),
        "hint" => this.hint(),
        "good" => if this.state == "lost" { this.go_back_to(this.seek) } else { false },
        _ => false
    };
    if done { "keep" } else { false }
}
// A turn, or the next one while things still fall
fn press_turn(way) {
    if this.won > 0 { return false; }
    if this.act != () && this.act.t < turning() { this.next = way; return true; }
    this.turn_room(way)
}

fn middle() { [0.5, 0.71] }
fn on_press(x, y) { if this.trek.screen != "play" || this.talking() || this.won > 0 { return false; } this.press = [x, y, this.lean]; true }
// The room leans with a finger that turns it, as a wheel would
fn on_move(x, y) {
    if this.press == () { return false; }
    let m = middle(); let p = this.press;
    let far = max(distance(p[0], p[1], m[0], m[1]), 0.12);
    let ax = (p[0] - m[0]) / far; let ay = (p[1] - m[1]) / far;
    let dx = x - p[0]; let dy = y - p[1];
    // (From the very middle, a slide to the side is as good as one over the top)
    let much = if distance(p[0], p[1], m[0], m[1]) < 0.12 { dx } else { ax * dy - ay * dx };
    this.lean = limit((if p.len() > 2 { p[2] } else { 0.0 }) - much * 130.0, -70.0, 70.0);
    true
}
fn on_release(x, y) {
    if this.press == () { return false; }
    this.on_move(x, y);
    let lean = this.lean; let slid = distance(x, y, this.press[0], this.press[1]) > 0.04;
    this.press = ();
    if !slid { return this.press_turn(if x < 0.5 { "l" } else { "r" }); }
    if abs(lean) < 7.0 { return true; }
    this.press_turn(if lean > 0.0 { "l" } else { "r" })
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    let act = key == " " || key == "Enter";
    if this.trek.screen != "play" { return this.trek_key(key); }
    if this.talking() { return false; }
    if this.won > 0 { return true; }
    switch key {
        "ArrowLeft" => this.on_spot("left"),
        "ArrowRight" => this.on_spot("right"),
        "ArrowDown" | "z" | "Backspace" => this.on_spot("undo"),
        "r" => this.on_spot("again"),
        "h" => this.on_spot("hint"),
        "b" => this.on_spot("good"),
        "m" => this.on_spot("map"),
        _ => if act { this.on_spot(if this.state == "lost" { "good" } else { "hint" }) } else { false }
    }
}

fn status() {
    if this.on_map() { return ""; }
    this.trek_name() + ", " + this.plan.name + ". Turns: " + this.past.len() + if this.state == "lost" { ". There's no way out from here" } else { "" }
}
fn finished() { false }
fn share() { let n = this.trek.reached - 1; if n < 1 { "" } else { "Flip World: tumbled out of " + n + " rooms, " + counted(this.trek_total(), "star") } }

/* ---- What a demo does: the way out it knows, with a slide around the room for each turn ---- */
fn watch_start() { this.trek_away(); }
fn next_press() {
    let next = this.trek_demo();
    if next != () { return next; }
    if this.won > 0 || this.act != () { return (); }
    if this.past == "" && this.tip == "" { this.tip = this.known.sub_string(0, 1); return ["wait", 1.6]; }
    this.tip = this.known.sub_string(this.past.len(), 1);
    #{ act: if this.tip == "l" { ["pull", 0.66, 0.4, 0.34, 0.4] } else { ["pull", 0.34, 0.4, 0.66, 0.4] }, aim: 0.7, rest: 0.3 }
}

/* ---- Drawing ---- */

fn reach() { let n = this.hall.wide - 2; n / 2.0 + 0.92 }
fn look_at_it() {
    let r = this.reach() + 0.95;
    let far = r * 3.95;
    camera_in(0, 0.19, [0.0, r * 0.06 + far * 0.13, far], [0.0, -r * 0.06, 0.0], 33.0);
}
// Where a square is seen when the room is turned to the left by so many degrees. (A thing's own roll goes the other way
// round, so what turns with the room has roll: -turn)
fn spot(q, turn) {
    let mid = (this.hall.wide - 1) / 2.0; let x = q % this.hall.wide - mid; let y = mid - q / this.hall.wide;
    let a = turn / 57.29578;
    [x * cos(a) - y * sin(a), x * sin(a) + y * cos(a)]
}

fn draw() {
    let page = if this.on_map() { this.trek.page } else { this.land };
    let land = content("lands")[page];
    if this.on_map() {
        camera(0, 6.0, 26.0, 0, -1.4, 0, 33);
        this.draw_place(land, page, 5.0);
        this.draw_trek(); this.draw_talk(); return;
    }
    this.look_at_it();
    let reach = this.reach();
    this.draw_place(land, page, reach + 0.72);
    // How far the room has turned, and where in the fall everything is
    let turn = this.at[0] * 90.0; let film = (); let on = 0.0;
    if this.act != () {
        let way = if this.act.way == "l" { 90.0 } else { -90.0 };
        let t = min(this.act.t / turning(), 1.0); let lean = this.act.lean ?? 0.0;
        // (Off to a gentle start, unless it's already on the move)
        let ease = if lean == 0.0 { t * t * (3.0 - 2.0 * t) } else { 1.0 - (1.0 - t) * (1.0 - t) };
        turn = this.act.was[0] * 90.0 + lean + (way - lean) * ease;
        film = this.act.film; on = max((this.act.t - turning()) / falling(), 0.0);
    }
    turn += this.lean;
    this.draw_house(land, turn, reach);
    this.draw_loose(land, turn, film, on);
    this.draw_words();
    this.draw_talk();
}

// The round house and what's fixed in it, which all turns as one
fn draw_house(land, turn, reach) {
    let hall = this.hall; let w = hall.wide; let mid = (w - 1) / 2.0;
    if model("house", this.setup) {
        let wide = reach * 2.0 + 0.3;
        solid_can(#{ x: 0, y: 0, z: -0.85, w: wide, h: 0.4, tilt: 90, color: land.back });
        for i in 0..5 { solid_can(#{ x: 0, y: 0, z: -0.65 + i * 0.002, w: wide * (1.0 - i * 0.2), h: 0.02, tilt: 90, color: if i % 2 == 0 { land.back2 } else { land.back } }); }
        for q in 0..hall.fix.len() {
            if hall.fix[q] != "#" { continue; }
            let x = q % w - mid; let y = mid - q / w; let far = distance(0, 0, x, y);
            if far > reach + 0.35 { continue; }
            solid_block(#{ x: x, y: y, z: -0.1, w: 1.0, h: 1.0, d: 1.2, round: 0.1, color: land.wall[(q % w + q / w) % 2], look: land.wall_look });
            if luck(q * 3 + this.trek.level) > 0.66 && far < reach - 0.3 { solid_ball(#{ x: x, y: y, z: 0.48, w: 0.34, h: 0.34, d: 0.12, color: land.dot }); }
        }
        // The rim, with lights all around, a chimney, and two windows
        for i in 0..40 {
            let a = i * 0.1570796; let r = reach + 0.33;
            solid_block(#{ x: -sin(a) * r, y: cos(a) * r, z: -0.05, w: r * 0.1605, h: 0.72, d: 1.75, roll: -i * 9.0, round: 0.06, color: land.rim[i / 2 % 2] });
            if i % 2 == 0 { solid_ball(#{ x: -sin(a + 0.0785) * r, y: cos(a + 0.0785) * r, z: 0.85, size: 0.24, color: ["#fff3b0", "#ffd0e0", "#c8f0ff"][i / 2 % 3], look: "glow" }); }
        }
        for s in [-1, 1] { solid_can(#{ x: 0, y: 0, z: -0.05 + s * 0.86, w: (reach + 0.75) * 2.0, h: 0.01, tilt: 90, color: fade("light", 0.0) }); }
        solid_block(#{ x: -0.9, y: reach + 0.95, z: -0.3, w: 0.62, h: 0.9, d: 0.62, round: 0.05, color: land.rim[0], look: "stone" });
        solid_block(#{ x: -0.9, y: reach + 1.42, z: -0.3, w: 0.8, h: 0.2, d: 0.8, round: 0.05, color: land.rim[1] });
        // The grates
        for q in 0..hall.fix.len() {
            let k = "^>v<".index_of(hall.fix[q]); if k < 0 { continue; }
            let x = q % w - mid; let y = mid - q / w; let a = k * 90.0; let c = [0, 1, 0, -1][k]; let s = [1, 0, -1, 0][k];
            for i in -1..=1 { solid_block(#{ x: x + s * i * 0.36, y: y - c * i * 0.36, z: -0.05, w: 0.1, h: 0.92, d: 0.16, roll: a, round: 0.04, color: "#6b6fa8" }); }
            for i in 0..2 { for side in [-1, 1] { let up = i * 0.36 - 0.2; let out = side * 0.15; solid_block(#{ x: x + c * up + s * out, y: y + s * up - c * out, z: 0.12, w: 0.44, h: 0.12, d: 0.1, roll: a + side * 42.0, round: 0.05, color: "arrow", look: "glow" }); } }
        }
        end_model();
    }
    solid_model("house", #{ x: 0, y: 0, z: 0, roll: -turn });
    // The way out
    let at = this.spot(hall.exit, turn); let on = 1.0 + wave(1.0, 0) * 0.05;
    solid_can(#{ x: at[0], y: at[1], z: -0.5, w: 0.98, h: 0.16, tilt: 90, round: 0.05, color: "star" });
    solid_can(#{ x: at[0], y: at[1], z: -0.42, w: 0.78 * on, h: 0.1, tilt: 90, color: "#fff7c8", look: "glow" });
    for i in 0..6 { let a = i * 1.0472 + this.time * 0.8; solid_ball(#{ x: at[0] + sin(a) * 0.27, y: at[1] + cos(a) * 0.27, z: -0.34, size: 0.1, color: "star", look: "glow" }); }
    solid_star(#{ x: at[0], y: at[1], z: -0.32, w: 0.36, h: 0.36, d: 0.1, color: "star" });
}

fn draw_loose(land, turn, film, on) {
    let hall = this.hall; let first = hall.loose;
    // The moment of the fall that's seen: from one of the film to the next
    let n = 0; let part = 0.0; let was = this.at; let now = this.at;
    if film != () { n = limit(on.to_int(), 0, film.len() - 1); part = if n + 1 < film.len() { on - n } else { 0.0 }; was = film[n]; now = film[min(n + 1, film.len() - 1)]; }
    // Glass, brambles, and locks that are still there
    for i in 0..hall.soft.len() {
        if (was[2] & (1 << i)) != 0 { continue; }
        let q = hall.soft[i]; let at = this.spot(q, turn); let k = hall.fix[q];
        solid_model(soft_model(k), #{ x: at[0], y: at[1], z: 0, size: if k == "s" { 1.4 } else { 1.0 }, roll: -turn });
    }
    let goo = 0;
    for i in first..was.len() {
        let kind = hall.kinds[i - first]; let a = was[i]; let b = now[i];
        if a == -1 { continue; }
        let caught = a == -2;
        if caught { a = this.caught_at(film, n, i); }
        if b < 0 { b = if b == -1 && kind != "k" { hall.exit } else if caught { a } else { this.next_place(a, was[0], kind) }; }
        let p = this.spot(a, turn); let to = this.spot(b, turn);
        let x = p[0] + (to[0] - p[0]) * part; let y = p[1] + (to[1] - p[1]) * part;
        let name = "" + this.setup + kind + i;
        switch kind {
            "@" | "&" => {
                let me = kind == "@"; let out = now[i] == -1 && was[i] >= 0;
                let size = if out { 0.86 * (1.0 - part * 0.7) } else { 0.86 };
                solid_goo(#{ name: name, x: x, y: y - 0.48, z: 0.1, size: size, color: if me { "hero" } else { "dot" }, eyes: if me { "round" } else { "one" }, wears: if me { [] } else { ["bow"] }, mood: if caught { "dizzy" } else if film != () && (on > 0.0 && a != b) { "surprised" } else if this.act != () { "worried" } else if this.state == "lost" { "sad" } else { "happy" } });
            }
            "b" => { solid_model(soft_model("b"), #{ x: x, y: y, z: 0.05, roll: -turn }); }
            "o" => {
                put_egg(x, y + 0.02, 0.1, 0.78, 0.86, "balloon");
                for side in [-1, 1] { put_ball(x + side * 0.13, y + 0.06, 0.47, 0.09, "ink"); }
                solid_can(#{ x: x, y: y - 0.42, z: 0.1, w: 0.16, h: 0.1, top: 0.03, color: "balloon" });
                solid_stalk(#{ x: x, y: y - 0.95, z: 0.1, w: 0.035, h: 0.52, top: 1, lean_x: wave(0.8, i) * 0.1, color: "light" });
            }
            _ => { solid_model(soft_model("k"), #{ x: x, y: y + wave(1.0, i) * 0.03, z: 0.1, turn: this.time * 60.0 }); }
        }
    }
    // The keys you have
    for i in 0..was[1] { solid_model(soft_model("k"), #{ x: this.reach() * -0.98 + i * 0.5, y: this.reach() + 0.15, z: 1.2, size: 0.8, turn: this.time * 60.0 }); }
}
// The square a goo was in when brambles caught it, one further on
fn caught_at(film, n, i) {
    let list = if film == () { let was = this.after(this.past.sub_string(0, this.past.len() - 1)); let hall = this.hall; hall.film = []; let to = hall.turned(was, this.past.sub_string(this.past.len() - 1)); hall.film } else { film };
    let j = min(n, list.len() - 1);
    while j > 0 && list[j][i] < 0 { j -= 1; }
    this.next_place(list[j][i], list[j][0], "@")
}
fn next_place(q, down, kind) { q + this.hall.down[down] * if kind == "o" { -1 } else { 1 } }

// Things that are made once: stones, glass, brambles, locks, and keys
fn soft_model(k) {
    let name = "thing " + k;
    if model(name) {
        switch k {
            "b" => {
                solid_block(#{ x: 0, y: 0, z: 0, w: 0.92, h: 0.92, d: 0.92, round: 0.14, color: "stone", look: "rock" });
                for s in [-1, 1] { solid_block(#{ x: s * 0.0, y: s * 0.27, z: 0.0, w: 0.95, h: 0.1, d: 0.95, round: 0.04, color: "#c9b8ff" }); }
                for s in [-1, 1] { for i in -1..=1 { solid_ball(#{ x: s * 0.16 + i * 0.045, y: 0.02 + i * i * 0.022, z: 0.47, size: 0.05, color: "ink" }); } }
            }
            "g" => {
                solid_block(#{ x: 0, y: 0, z: -0.05, w: 0.94, h: 0.94, d: 1.0, round: 0.05, color: fade("ice", 0.42) });
                for s in [-1, 1] { solid_block(#{ x: s * 0.14, y: s * 0.1, z: 0.46, w: 0.5, h: 0.05, d: 0.02, roll: 45, color: "light" }); }
                for s in [-1, 1] { solid_block(#{ x: s * 0.46, y: 0, z: 0.44, w: 0.06, h: 0.96, d: 0.06, round: 0.02, color: "light" }); solid_block(#{ x: 0, y: s * 0.46, z: 0.44, w: 0.96, h: 0.06, d: 0.06, round: 0.02, color: "light" }); }
            }
            "s" => {
                for i in 0..5 { let a = i * 1.2566; solid_stalk(#{ x: sin(a) * 0.1, y: cos(a) * 0.1 - 0.2, z: 0.05, w: 0.1, h: 0.5, top: 0.6, lean_x: sin(a) * 0.4, lean_z: cos(a) * 0.35, color: "leaf" }); }
                for i in 0..13 { let a = i * 2.39996; let r = 0.12 + (i % 4) * 0.095; solid_can(#{ x: sin(a) * r, y: cos(a) * r, z: 0.1 + (0.42 - r) * 0.7, w: 0.17, h: 0.34, top: 0.04, roll: a * 57.3, tilt: 32, color: if i % 2 == 0 { "leaf" } else { "leaf2" } }); }
                for i in 0..3 { let a = i * 2.1 + 0.6; solid_ball(#{ x: sin(a) * 0.24, y: cos(a) * 0.24, z: 0.42, size: 0.15, color: "#ff7fc0", look: "glow" }); }
            }
            "K" => {
                solid_block(#{ x: 0, y: 0, z: -0.05, w: 0.94, h: 0.94, d: 1.0, round: 0.1, color: "gold" });
                solid_can(#{ x: 0, y: 0, z: 0.46, w: 0.62, h: 0.04, tilt: 90, color: "#fff1b8" });
                solid_ball(#{ x: 0, y: 0.08, z: 0.47, w: 0.22, h: 0.22, d: 0.06, color: "ink" }); solid_block(#{ x: 0, y: -0.08, z: 0.48, w: 0.1, h: 0.26, d: 0.03, round: 0.01, color: "ink" });
            }
            _ => put_key(0, 0, 0, 1.0, "gold")
        }
        end_model();
    }
    name
}

// Where the round house has rolled to
fn draw_place(land, page, foot) {
    sky(land.sky[0], land.sky[1]); haze(land.sky[1], 40, 110);
    sunlight(-0.45, 0.7, 0.65, land.sun);
    let name = "place" + page + " " + (foot * 10.0).to_int();
    let g = -foot;
    if page == 3 { sea(#{ color: "#1a8fc0", top: 9, deep: 0.016, light: 1.0, specks: 1 }); }
    if model(name) {
        switch page {
            0 | 1 => {
                solid_block(#{ x: 0, y: g - 0.6, z: 0, w: 140, h: 1, d: 60, color: if page == 0 { "#79cf55" } else { "#3f9a5a" }, look: "grass" });
                for i in 0..7 { solid_ball(#{ x: -24 + i * 8, y: g - 1.0, z: -24 - (i % 3) * 4, w: 17 + luck(i) * 6, h: 9 + luck(i + 3) * 9, d: 8, color: if page == 0 { ["#8fdc6a", "#6cc650"][i % 2] } else { ["#2f8a5a", "#3f9f68"][i % 2] }, look: "grass" }); }
                for i in 0..14 { let x = -13.0 + i * 2.0 + luck(i) * 1.2; let z = -5.0 - luck(i + 5) * 8.0; if page == 1 && i % 3 == 0 { grow_toadstool(x, g - 0.1, z, 1.6 + luck(i), "#ff5f8d"); } else { solid_tree(#{ x: x, y: g - 0.1, z: z, w: 2.4 + luck(i + 1) * 1.2, h: 3.2 + luck(i + 2) * 2.0, color: if page == 0 { ["#6fc24a", "#ffb3cf", "#8ed35a"][i % 3] } else { ["#2f7a4f", "#4f9a4a"][i % 2] }, trunk: "#7a5a78", seed: i }); } }
                for i in 0..36 { let x = -9.0 + luck(i * 3) * 18.0; let z = 1.6 + luck(i * 7 + 1) * 4.0; put_ball(x, g - 0.02, z, 0.2, ["#ffffff", "#ffd23f", "#ff8fc8", "#a48bff"][i % 4]); }
                if page == 1 { for i in 0..12 { let x = -8.0 + i * 1.5; let z = 2.4 + luck(i) * 1.6; for k in 0..5 { let a = k * 1.2566 + i; solid_can(#{ x: x + sin(a) * 0.16, y: g + 0.22, z: z + cos(a) * 0.16, w: 0.2, h: 0.62, top: 0.05, roll: sin(a) * 40, tilt: cos(a) * 40, color: ["leaf", "leaf2"][k % 2] }); } } }
            }
            2 => {
                solid_block(#{ x: 0, y: g - 1.9, z: -10, w: 160, h: 1, d: 90, color: "#3fb4e0", look: "water" });
                solid_block(#{ x: 0, y: g - 0.35, z: 0.6, w: 60, h: 0.6, d: 5.4, round: 0.1, color: "#f3a6b8", look: "stone" });
                for i in 0..15 { let x = -14 + i * 2; solid_can(#{ x: x, y: g + 0.5, z: -2.0, w: 0.26, h: 1.3, color: "#ffffff" }); put_lamp(x, g + 1.25, -2.0, 0.34, "#ffe9a0"); if i > 0 { solid_block(#{ x: x - 1, y: g + 0.75, z: -2.0, w: 2, h: 0.1, d: 0.1, color: "#ffffff" }); } solid_can(#{ x: x, y: g - 1.5, z: 2.6, w: 0.5, h: 2.6, color: "#c98aa8" }); }
                for i in 0..4 { solid_ball(#{ x: -20 + i * 13, y: g - 2, z: -30, w: 13, h: 8 + luck(i) * 6, d: 7, color: "#7ccf8a", look: "grass" }); }
            }
            _ => {
                solid_block(#{ x: 0, y: g - 0.6, z: 0, w: 140, h: 1, d: 60, color: "#f2d39a", look: "sand" });
                for i in 0..8 { solid_ball(#{ x: -16.0 + i * 4.4 + luck(i), y: g - 0.6, z: -7.0 - luck(i + 2) * 6.0, w: 4.0 + luck(i) * 3.0, h: 2.6 + luck(i + 1) * 4.0, d: 3, color: ["#8a7fc8", "#6f8fd0"][i % 2], look: "rock" }); }
                for i in 0..16 {
                    let x = -9.0 + i * 1.2 + luck(i) * 0.6; let front = i % 2 == 1; let z = if front { 2.2 + luck(i) * 1.4 } else { -3.0 - luck(i) * 3.0 }; let size = if front { 0.6 } else { 1.3 };
                    let color = ["#ff6f9f", "#35c98a", "#ffa03d", "#b07cff"][i % 4];
                    if i % 4 == 1 { for k in 0..4 { solid_stalk(#{ x: x + k * 0.16 * size, y: g - 0.1, z: z + luck(i + k) * 0.3, w: 0.2 * size, h: (0.9 + luck(i * 5 + k) * 0.9) * size, top: 0.3, lean_x: (luck(k + i) - 0.5) * 0.5, color: color }); } }
                    else { for k in 0..5 { let a = k * 1.2566 + i; let up = (0.7 + luck(i * 3 + k) * 0.8) * size; let ax = x + sin(a) * 0.32 * size; let az = z + cos(a) * 0.25 * size; solid_stalk(#{ x: x, y: g - 0.1, z: z, w: 0.22 * size, h: up, top: 0.8, lean_x: sin(a) * 0.32 * size, lean_z: cos(a) * 0.25 * size, color: color }); solid_ball(#{ x: ax, y: g - 0.1 + up, z: az, size: 0.34 * size, color: color }); } }
                }
            }
        }
        // What keeps it from rolling on
        for s in [-1, 1] { solid_block(#{ x: s * foot * 0.52, y: g + foot * 0.05, z: 0.1, w: foot * 0.34, h: foot * 0.2, d: 2.0, round: 0.12, roll: -s * 24, color: land.rim[1] }); }
        end_model();
    }
    solid_model(name, #{ x: 0, y: 0, z: 0 });
    switch page {
        2 => for i in 0..7 { let x = -9.0 + (luck(i) * 18.0 + this.time * (0.2 + luck(i + 5) * 0.2)) % 18.0; let y = foot * (0.4 + luck(i + 2) * 0.9) + wave(0.4, i) * 0.3; put_egg(x, y, -6.0 - i * 0.6, 1.3, 1.5, ["#ff6f91", "#ffd04a", "#6fd0ff", "#a88bff"][i % 4]); solid_stalk(#{ x: x, y: y - 1.9, z: -6.0 - i * 0.6, w: 0.05, h: 1.2, top: 1, lean_x: wave(0.5, i) * 0.3, color: "light" }); },
        3 => { school("reds", #{ x: sin(this.time * 0.1) * 5.0, y: foot * 0.9, z: -5, count: 14, wide: 5, high: 1.4, size: 0.6, pace: 0.8, color: "#ff8a5c", pattern: "half" }); school("blues", #{ x: cos(this.time * 0.08) * 5.0, y: -foot * 0.3, z: -6, count: 12, wide: 6, high: 1.5, size: 0.5, pace: 0.7, color: "#ffd04a", pattern: "stripes" }); }
        _ => ()
    }
}

fn draw_words() {
    let h = view_height();
    if this.trek.screen == "end" {
        if !this.talking() { this.draw_trek_end(#{ title: [if demo() { "Out at last!" } else { "You're out!" }, "Nicely turned!", "Head over heels!"][this.won - 1], good: true, stars: this.won, goo: "hero", says: riddle_tells(this.past.len(), "turn", this.hints, this.plan.par) }); }
        return;
    }
    if this.talking() { return; }
    let used = this.past.len() + this.hints;
    draw_riddle_top(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 }, this.trek_title(this.plan.name), "Turns " + used, riddle_stars(used, this.plan.par));
    if this.won > 0 { return; }
    draw_riddle_row(this.spots(), #{ left: paint("button"), right: paint("button"), hint: "#2f9e55" }, if this.tip == "l" { "left" } else if this.tip == "r" { "right" } else { "" });
    for s in this.spots() { if s.id == "good" { let n = this.past.len() - this.seek; draw_button(s, if n == 1 { "Take back the last turn" } else { "Go back " + counted(n, "turn") }, paint("good"), true); } }
    if this.act != () { return; }
    if this.state == "lost" { hint(if this.hall.stuck(this.at) { "Caught in the brambles!" } else { "There's no way out from here" }, h - 0.34); }
    else if this.says_time > 0.0 { hint(this.says, h - 0.225); }
    else if this.plan.says != () && this.trek.level <= trek_last() { lines_in_pill(this.plan.says, h - 0.235); }
}

/* ---- The rules ---- */
// `this` is the hall: `fix` has the letter of each square, `soft` the squares of glass, brambles, and locks, `down` how far
// on the next square is toward each side, `kinds` what each loose thing is, `loose` where those begin in a position, `goos`
// how many of them are goos, `first` how it all stands at the start, and `film` every moment of a fall while it's a list.

fn hall_of(rows) {
    let w = rows[0].len();
    let hall = #{ wide: w, fix: [], soft: [], bit: [], down: [w, -1, -w, 1], kinds: [], loose: 3, goos: 1, exit: 0, first: [0, 0, 0], film: () };
    let found = #{ "@": [], "&": [], b: [], o: [], k: [] };
    for r in 0..rows.len() { for letter in rows[r].split("") {
        if letter == "" { continue; }
        let q = hall.fix.len();
        if letter in found { found[letter].push(q); letter = "."; }
        if letter == "X" { hall.exit = q; }
        if "gsK".contains(letter) { hall.bit.push(1 << hall.soft.len()); hall.soft.push(q); } else { hall.bit.push(0); }
        hall.fix.push(letter);
    } }
    for k in ["@", "&", "b", "o", "k"] { for q in found[k] { hall.kinds.push(k); hall.first.push(q); } }
    hall.goos = 1 + found["&"].len();
    hall.first = hall.fall(hall.first);
    hall
}
fn out(at) { for i in 0..this.goos { if at[3 + i] != -1 { return false; } } true }
fn stuck(at) { for i in 0..this.goos { if at[3 + i] == -2 { return true; } } false }
fn turned(at, way) { at[0] = (at[0] + if way == "l" { 1 } else { 3 }) % 4; this.fall(at) }
// Everything falls until nothing can, one square at a time
fn fall(at) {
    let down = this.down[at[0]]; let w = this.wide; let n = at.len(); let side = at[0];
    // Those furthest down go first, so what's above them can follow
    let order = []; let deep = [];
    for i in 3..n {
        let q = at[i]; if q < 0 { continue; }
        // (Counted from the middle, so that a balloon and a stone take turns alike whichever side is down)
        let row = q / w * 2 - w + 1; let col = q % w * 2 - w + 1;
        let d = switch side { 0 => row, 1 => -col, 2 => -row, _ => col };
        if this.kinds[i - 3] == "o" { d = -d; }
        let j = 0; while j < order.len() && deep[j] >= d { j += 1; }
        order.insert(j, i); deep.insert(j, d);
    }
    if this.film != () { this.film.push(at); }
    let fell = [0, 0, 0]; for i in 3..n { fell.push(0); }
    let turn = 0;
    while turn < 60 {
        turn += 1;
        let any = false;
        for i in order {
            let q = at[i]; if q < 0 { continue; }
            let kind = this.kinds[i - 3];
            let by = if kind == "o" { -down } else { down };
            let to = q + by; let what = this.fix[to];
            if what == "#" { continue; }
            if what != "." && what != "X" {
                let bit = this.bit[to];
                if bit > 0 {
                    if (at[2] & bit) == 0 {
                        if what == "g" { if kind != "b" || fell[i] == 0 { continue; } at[2] |= bit; }
                        else if what == "s" { if kind == "b" { at[2] |= bit; } else if i < 3 + this.goos { at[i] = -2; any = true; continue; } else { continue; } }
                        else { if i >= 3 + this.goos || at[1] == 0 { continue; } at[2] |= bit; }
                    }
                }
                else if by != (switch what { "^" => -w, "v" => w, ">" => 1, _ => -1 }) { continue; }
            }
            let there = -1; for j in 3..n { if at[j] == to { there = j; break; } }
            if there >= 0 {
                if i < 3 + this.goos && this.kinds[there - 3] == "k" { at[there] = -1; at[1] += 1; }
                else if kind == "k" && there < 3 + this.goos { at[i] = -1; at[1] += 1; any = true; continue; }
                else { continue; }
            }
            at[i] = to; fell[i] += 1; any = true;
            if what == "X" && i < 3 + this.goos { at[i] = -1; }
        }
        if this.film != () { this.film.push(at); }
        if !any { break; }
    }
    at
}
fn steps_from(at) {
    if this.out(at) { return true; }
    let all = [];
    for way in ["l", "r"] { let to = this.turned(at, way); if !this.stuck(to) { all.push([way, to]); } }
    all
}
