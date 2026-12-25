// Two Goos. An island is rows of letters: # wall, . floor, a you, b your friend, A and B the homes of each, ~ ice, o a hole,
// x a cloud that goes once somebody leaves it, p and P a plate and the door it opens, q and Q another such pair, and t one of
// two rings. With `way` 1 the friend goes left when you go right, as in a mirror. `path` is a way home (u, r, d, and l) in
// the fewest moves there are, `par`.
//
// How things stand is a list, `at`: your square, your friend's, and bits for the clouds that are gone. A goo that fell is at
// -2. The rules at the end of this script have `hall` as `this`.

fn theme() { #{ button: "#e0559a", good: "#2f9e55", star: "#ffc83d", path: "#fff1d0", panel: "#fffffff4" } }
fn journey() { let pages = []; for l in content("lands") { pages.push(l.name); } #{ pages: pages, each: 10, names: "levels", called: "Island", wild: "Far island", more: "Farther islands", daily: false } }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), told: [], talk: [], said: 0, quiet: 0.0, time: 0.0, setup: 0, held: 0.0,
        plan: #{}, land: 0, hall: #{}, at: [], past: "", act: (), next: -1, hints: 0, won: 0, end: 0.0,
        known: "", state: "way", seek: 0, asked: false, tip: -1, says: "", says_time: 0.0, press: ()
    };
    game.trek.screen = "map";
    game.load(first_level());
    game.tell("start");
    game
}

/* ---- Islands ---- */

// A made island: one that was worked out beforehand, seen as in a mirror every second time round
fn make(plan) {
    let all = content("islands"); let n = plan.number - trek_last() - 1;
    if n < 0 { n = plan.number; }
    let round = n / all.len(); let isle = all[n % all.len()];
    isle.land = (n + round) % 4;
    if round % 2 == 1 {
        let rows = []; for row in isle.rows { let line = ""; for letter in row.split("") { line = letter + line; } rows.push(line); }
        isle.rows = rows;
        let path = ""; for step in isle.path.split("") { path += if step == "l" { "r" } else if step == "r" { "l" } else { step }; }
        isle.path = path;
    }
    let words = content("words");
    isle.name = words[0][(n * 5 + round) % words[0].len()] + " " + words[1][(n * 3 + n / 12 + round) % words[1].len()];
    isle
}

fn load(n) {
    let plan = if n <= trek_last() { content("levels")[n - 1] } else { make_level(n) };
    this.plan = plan; this.land = plan.land ?? trek_page(n);
    this.hall = hall_of(plan.rows, plan.way ?? 0); this.setup += 1;
    this.at = this.hall.first; this.past = ""; this.hints = 0; this.won = 0; this.end = 0.0;
    this.known = plan.path; this.act = (); this.next = -1; this.press = ();
    this.unsure();
}
fn unsure() { this.state = if this.known.starts_with(this.past) { "way" } else { "new" }; this.asked = false; this.tip = -1; }
fn after(path) { let at = this.hall.first; for step in path.split("") { if step != "" { at = this.hall.moved(at, "urdl".index_of(step)); } } at }

fn go_way(way) {
    if this.won > 0 { return false; }
    this.act = (); this.press = ();
    if this.hall.fell(this.at) { this.say("Somebody fell! Take back a move."); sound("no"); return true; }
    let was = this.at;
    this.hall.film = [was]; let to = this.hall.moved(was, way); let film = this.hall.film; this.hall.film = ();
    if to == was { sound("bump"); return true; }
    this.act = #{ film: film, t: 0.0, heard: 0 };
    this.at = to; this.past += "urdl".sub_string(way, 1);
    sound("hop");
    this.unsure();
    if this.hall.home(to) { this.won = riddle_stars(this.past.len() + this.hints, this.plan.par); this.end = 0.7; }
    true
}
fn say(words) { this.says = words; this.says_time = 2.4; }
fn go_back_to(n) {
    if this.won > 0 || n < 0 || n >= this.past.len() { return false; }
    this.past = this.past.sub_string(0, n); this.at = this.after(this.past);
    this.act = (); this.next = -1; this.unsure(); sound("back");
    true
}

/* ---- Whether there's a way ---- */

fn look(path, many) {
    if this.known.starts_with(path) { return "way"; }
    let at = this.after(path);
    if this.hall.fell(at) { return "never"; }
    let name = "island " + this.setup;
    let found = this.hall.search(name, "steps_from", at, many);
    if !found.done { return "looking"; }
    if found.left < 0 { return "never"; }
    while found.steps.len() > 0 { let to = found.steps[0]; path += to[0]; found = this.hall.search(name, "steps_from", to[1], 20); }
    this.known = path;
    "way"
}
fn think() {
    if this.won > 0 || this.act != () { return; }
    let many = if this.asked { 40 } else { 10 };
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
        if this.state == "way" { this.hints += 1; this.tip = "urdl".index_of(this.known.sub_string(this.past.len(), 1)); sound("idea"); }
    }
}
// The first press shows a move, and the second makes it
fn hint() {
    if this.won > 0 { return false; }
    this.act = ();
    if this.state == "lost" { return this.go_back_to(this.seek); }
    if this.tip >= 0 { return this.go_way(this.tip); }
    this.asked = true; this.think();
    true
}

/* ---- Time ---- */

fn pace() { 0.13 }
fn on_frame(seconds) {
    this.time += seconds;
    if this.on_map() { return true; }
    if this.talk_frame(seconds) { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    if this.trek.screen == "end" { return true; }
    if this.act != () {
        this.act.t += seconds;
        let n = min((this.act.t / pace()).to_int(), this.act.film.len() - 1);
        while this.act.heard < n { this.act.heard += 1; this.hear(this.act.film[this.act.heard - 1], this.act.film[this.act.heard]); }
        if this.act.t >= pace() * (this.act.film.len() - 1) { this.act = (); if this.hall.fell(this.at) { this.say("Splash! Somebody fell."); } }
    }
    if this.won > 0 { if this.act == () { this.end -= seconds; if this.end <= 0.0 { this.trek_won(this.won); this.trek.screen = "end"; sound("win"); if this.trek.level == trek_last() { this.tell("end"); } } } return true; }
    if this.act == () && this.next >= 0 { let way = this.next; this.next = -1; this.go_way(way); }
    let way = this.held_way(seconds, 0.2);
    if way >= 0 && this.act == () { this.go_way(way); }
    this.think();
    true
}
fn hear(was, now) {
    this.look_at_it();
    for i in 0..2 {
        if now[i] == -2 && was[i] != -2 { sound("fall"); }
        if now[i] >= 0 && was[i] != now[i] {
            let k = this.hall.fix[now[i]];
            if k == "p" || k == "q" { sound("plate"); }
            if k == "~" { sound("slide"); }
            if k == "t" && this.hall.fix[was[i]] == "t" { sound("ring"); }
            if now[i] == this.hall.homes[i] { sound("home"); let c = this.place(now[i]); let p = on_screen(c[0], 0.4, c[1]); if p != () { burst(p.x, p.y, ["hero", "pal"][i], 12); } }
        }
    }
    if now[2] != was[2] { sound("puff"); }
}

/* ---- What the player does ---- */

fn begin(n) { this.load(n); if n > trek_last() { this.tell("wild"); } else { this.tell("island" + n); } }

// On a phone held sideways: the island, and beside it the name over the buttons
fn sideways() { if this.trek.screen != "play" || this.talking() { () } else { [[0.0, 0.215, 1.0, 0.905], [0.02, 0.02, 0.96, 0.195], [0.02, 1.122, 0.96, 0.36]] } }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }];
    // (Nothing to press until the end is told, or leaving now would lose it)
    if this.won > 0 { return []; }
    let none = this.past == "";
    for s in riddle_row([["undo", 1, "Undo", "Take back a move", none], ["again", 1, "Again", "Start the island again", none], ["hint", 1.2, if this.asked { "Hm..." } else if this.tip >= 0 { "Do it" } else { "Hint" }, if this.tip >= 0 { "Make the move that's shown" } else { "Show a good move" }]]) { all.push(s); }
    if this.state == "lost" { all.push(#{ id: "good", x: 0.14, y: view_height() - 0.29, w: 0.72, h: 0.1, label: "Go back to when it could be done" }); }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.trek.screen != "play" { return this.trek_spot(id); }
    let done = switch id {
        "map" => { this.act = (); return this.trek_spot(id); }
        "undo" => this.go_back_to(this.past.len() - 1),
        "again" => this.go_back_to(0),
        "hint" => this.hint(),
        "good" => if this.state == "lost" { this.go_back_to(this.seek) } else { false },
        _ => false
    };
    if done { "keep" } else { false }
}
// A move, or the next one while the goos are still on their way
fn press_way(way) {
    if this.won > 0 { return false; }
    if this.act != () { this.next = way; return true; }
    this.go_way(way)
}
fn on_press(x, y) { if this.trek.screen != "play" || this.talking() || this.won > 0 { return false; } this.press = [x, y]; true }
fn on_move(x, y) { this.press != () }
fn on_release(x, y) {
    if this.press == () { return false; }
    let dx = x - this.press[0]; let dy = y - this.press[1]; this.press = ();
    if max(abs(dx), abs(dy)) < 0.045 {
        // A tap goes the way it lies from you
        if this.at[0] < 0 { return this.press_way(0); }
        this.look_at_it(); let c = this.place(this.at[0]); let p = on_screen(c[0], 0.2, c[1]); if p == () { return false; }
        dx = x - p.x; dy = y - p.y;
        if max(abs(dx), abs(dy)) < 0.05 { return false; }
    }
    this.press_way(if abs(dx) > abs(dy) { if dx > 0 { 1 } else { 3 } } else if dy > 0 { 2 } else { 0 })
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    let act = key == " " || key == "Enter";
    if this.trek.screen != "play" { return this.trek_key(key); }
    if this.talking() { return false; }
    if this.won > 0 { return true; }
    let way = key_way(key);
    if way >= 0 { return this.press_way(way); }
    switch key {
        "z" | "Backspace" => this.on_spot("undo"), "r" => this.on_spot("again"), "h" => this.on_spot("hint"), "b" => this.on_spot("good"), "m" => this.on_spot("map"),
        _ => if act { this.on_spot(if this.state == "lost" { "good" } else { "hint" }) } else { false }
    }
}

fn status() {
    if this.on_map() { return ""; }
    this.trek_name() + ", " + this.plan.name + ". Moves: " + this.past.len() + if this.hall.way == 1 { (if demo() { ". The friend" } else { ". Your friend" }) + " goes as in a mirror" } else { "" } + if this.state == "lost" { ". There's no way home from here" } else { "" }
}
fn finished() { false }
fn share() { let n = this.trek.reached - 1; if n < 1 { "" } else { "Two Goos: brought us both home on " + counted(n, "island") + ", " + counted(this.trek_total(), "star") } }

/* ---- The demo ---- */

fn watch_start() { this.trek_away(); }
fn next_press() {
    let next = this.trek_demo();
    if next != () { return next; }
    if this.won > 0 || this.act != () { return (); }
    let first = this.past == "" && this.tip < 0;
    this.tip = "urdl".index_of(this.known.sub_string(this.past.len(), 1));
    if first { return ["wait", 1.6]; }
    let d = [[0.0, -0.1], [0.1, 0.0], [0.0, 0.1], [-0.1, 0.0]][this.tip];
    #{ act: ["pull", 0.5 - d[0], 0.8 - d[1], 0.5 + d[0], 0.8 + d[1]], aim: 0.45, rest: 0.15 }
}

/* ---- Drawing ---- */

fn place(q) { let w = this.hall.wide; [q % w - (w - 1) / 2.0, q / w - (this.hall.high - 1) / 2.0] }
fn look_at_it() {
    let far = max((this.hall.wide - 2) * 1.92, (this.hall.high - 2) * 1.62) + 2.2;
    camera_in(0, 0.215, [0.0, far * 0.9, far * 0.5 + 0.35], [0.0, 0.0, 0.35], 33.0);
}

fn draw() {
    let page = if this.on_map() { this.trek.page } else { this.land };
    let land = content("lands")[page];
    sky(land.sky[0], land.sky[1]); sunlight(-0.5, 0.85, 0.35, land.sun);
    if this.on_map() {
        camera(0, 12.5, 11.5, 0, 0, 0.8, 33);
        this.draw_around(land, page, 3.4, 4.2);
        this.draw_trek(); this.draw_talk(); return;
    }
    this.look_at_it();
    this.draw_around(land, page, this.hall.wide / 2.0, this.hall.high / 2.0);
    // The moment that's seen, from one of the film to the next
    let was = this.at; let now = this.at; let part = 1.0;
    if this.act != () { let on = this.act.t / pace(); let n = min(on.to_int(), this.act.film.len() - 2); was = this.act.film[n]; now = this.act.film[n + 1]; part = min(on - n, 1.0); }
    this.draw_isle(land, page, was, now, part);
    this.draw_goos(was, now, part);
    if this.tip >= 0 { for i in 0..2 { let c = this.place(this.at[i]); draw_way(c[0], 0.68, c[1], if i == 1 && this.hall.way == 1 && this.tip % 2 == 1 { 4 - this.tip } else { this.tip }, "gold"); } }
    this.draw_words();
    this.draw_talk();
}

fn draw_isle(land, page, was, now, part) {
    let hall = this.hall;
    if model("isle", this.setup) {
        for q in 0..hall.fix.len() {
            let k = hall.fix[q]; let c = this.place(q); let x = c[0]; let z = c[1];
            let edge = q % hall.wide == 0 || q % hall.wide == hall.wide - 1 || q / hall.wide == 0 || q / hall.wide == hall.high - 1;
            if edge || k == "o" || k == "x" { continue; }
            let odd = (q % hall.wide + q / hall.wide) % 2;
            if k == "#" {
                solid_block(#{ x: x, y: -0.36, z: z, w: 1.0, h: 0.72, d: 1.0, round: 0.08, color: land.side });
                switch page {
                    0 => { solid_block(#{ x: x, y: 0.26, z: z, w: 0.96, h: 0.62, d: 0.96, round: 0.16, color: "#4fae45", look: "grass" }); for i in 0..3 { put_ball(x + luck(q * 3 + i) * 0.6 - 0.3, 0.58, z + luck(q * 5 + i) * 0.6 - 0.3, 0.14, ["#ffffff", "#ffd23f", "#ff9fd0"][i]); } }
                    1 => { solid_block(#{ x: x, y: 0.2, z: z, w: 0.95, h: 0.56, d: 0.95, round: 0.18, color: "#f4fbff" }); solid_ball(#{ x: x + 0.1, y: 0.5, z: z, w: 0.7, h: 0.34, d: 0.66, color: "#ffffff" }); if q % 3 == 0 { solid_tree(#{ x: x, y: 0.4, z: z, w: 0.8, h: 1.0, color: "#7fc8c0", trunk: "#7a6a98", seed: q }); } }
                    2 => { for i in 0..5 { solid_ball(#{ x: x + (luck(q * 7 + i) - 0.5) * 0.46, y: 0.22 + luck(q + i) * 0.24, z: z + (luck(q * 3 + i) - 0.5) * 0.46, size: 0.52 + luck(q * 2 + i) * 0.16, color: ["#ffffff", "#ffe6f4"][i % 2] }); } }
                    _ => { solid_block(#{ x: x, y: 0.22, z: z, w: 0.94, h: 0.6, d: 0.94, round: 0.13, color: ["#ff8fbf", "#8f7cf0", "#ffb04a"][q % 3] }); solid_block(#{ x: x, y: 0.23, z: z, w: 0.97, h: 0.14, d: 0.97, round: 0.05, color: "#fff4e0" }); solid_ball(#{ x: x, y: 0.52, z: z, w: 0.4, h: 0.22, d: 0.4, color: "#fff4e0" }); }
                }
                continue;
            }
            if k == "~" {
                solid_block(#{ x: x, y: -0.36, z: z, w: 1.0, h: 0.7, d: 1.0, round: 0.05, color: "#8fdcff" });
                solid_block(#{ x: x, y: 0.0, z: z, w: 0.96, h: 0.04, d: 0.96, round: 0.02, color: "#d6f6ff" });
                for s in [-1, 1] { solid_block(#{ x: x + s * 0.14, y: 0.025, z: z + s * 0.1, w: 0.5, h: 0.01, d: 0.05, turn: 45, color: "#ffffff", look: "glow" }); }
                continue;
            }
            solid_block(#{ x: x, y: -0.36, z: z, w: 0.99, h: 0.6, d: 0.99, round: 0.08, color: land.side });
            solid_block(#{ x: x, y: -0.08, z: z, w: 0.96, h: 0.2, d: 0.96, round: 0.07, color: land.tile[odd] });
            switch k {
                "p" | "q" => solid_can(#{ x: x, y: 0.03, z: z, w: 0.86, h: 0.06, color: "#4a3f78" }),
                "P" | "Q" => solid_block(#{ x: x, y: 0.03, z: z, w: 0.94, h: 0.04, d: 0.94, round: 0.02, color: "#4a3f78" }),
                "t" => { solid_can(#{ x: x, y: 0.03, z: z, w: 0.8, h: 0.04, color: "#3a2c80" }); for i in 0..18 { let a = i * 0.349066; solid_ball(#{ x: x + sin(a) * 0.38, y: 0.1, z: z + cos(a) * 0.38, size: 0.14, color: "#a77bff", look: "glow" }); } }
                _ => ()
            }
            for i in 0..2 { if hall.homes[i] == q {
                let color = ["hero", "pal"][i];
                solid_can(#{ x: x, y: 0.035, z: z, w: 0.9, h: 0.06, color: color }); solid_can(#{ x: x, y: 0.05, z: z, w: 0.7, h: 0.06, color: "#ffffff" });
                for n in 0..12 { let a = n * 0.5236; solid_ball(#{ x: x + sin(a) * 0.42, y: 0.1, z: z + cos(a) * 0.42, size: 0.11, color: color, look: "glow" }); }
            } }
        }
        end_model();
    }
    solid_model("isle", #{ x: 0, y: 0, z: 0 });
    for q in 0..hall.fix.len() {
        let k = hall.fix[q]; let c = this.place(q);
        switch k {
            "x" => {
                let gone = (now[2] & hall.bit[q]) != 0; let before = (was[2] & hall.bit[q]) != 0;
                let size = if before { 0.0 } else if gone { 1.0 - part } else { 1.0 };
                if size > 0.05 {
                    if model("puff") { for i in 0..6 { let a = i * 1.0472; solid_ball(#{ x: sin(a) * 0.26, y: -0.17, z: cos(a) * 0.26, w: 0.5, h: 0.34, d: 0.5, color: "#ffffff" }); } solid_ball(#{ x: 0, y: -0.12, z: 0, w: 0.66, h: 0.28, d: 0.66, color: "#ffeaf6" }); for i in 0..5 { let a = i * 1.2566; solid_ball(#{ x: sin(a) * 0.24, y: 0.005, z: cos(a) * 0.24, w: 0.09, h: 0.05, d: 0.09, color: "#b9a2e8" }); } end_model(); }
                    solid_model("puff", #{ x: c[0], y: wave(0.4, q) * 0.02, z: c[1], size: size });
                }
            }
            "p" | "q" => {
                let on = now[0] == q || now[1] == q;
                solid_can(#{ x: c[0], y: if on { 0.06 } else { 0.11 }, z: c[1], w: 0.66, h: 0.12, color: if k == "p" { "sunny" } else { "moony" }, look: if on { "glow" } else { "plain" } });
            }
            "P" | "Q" => {
                let plate = if k == "P" { "p" } else { "q" }; let open = false;
                for i in 0..2 { if now[i] >= 0 && hall.fix[now[i]] == plate { open = true; } if now[i] == q { open = true; } }
                let high = if open { 0.06 } else { 0.62 };
                for s in 0..3 { solid_block(#{ x: c[0] + (s - 1) * 0.3, y: 0.05 + high / 2.0, z: c[1], w: 0.24, h: high, d: 0.7, round: min(0.08, high / 3.0), color: if k == "P" { "sunny" } else { "moony" } }); }
                if !open { solid_block(#{ x: c[0], y: 0.42, z: c[1], w: 0.92, h: 0.12, d: 0.76, round: 0.04, color: "#fff4e0" }); }
            }
            "t" => solid_can(#{ x: c[0], y: 0.07, z: c[1], w: 0.6 + wave(1.0, 0) * 0.05, h: 0.02, color: fade("#c9a8ff", 0.7), look: "glow" }),
            _ => ()
        }
    }
    // Signs on the homes, plates, and doors, so nobody has to go by the colors
    let size = 0.4 / max(hall.wide - 2, hall.high * 0.8);
    for q in 0..hall.fix.len() {
        let k = hall.fix[q]; let home = hall.homes.index_of(q); if home < 0 && !"pqPQ".contains(k) { continue; }
        if now[0] == q || now[1] == q { continue; }
        let c = this.place(q); let p = on_screen(c[0], if "PQ".contains(k) { 0.5 } else { 0.12 }, c[1] + if "PQ".contains(k) { 0.3 } else { 0.0 }); if p == () { continue; }
        if home >= 0 { plain_sign(["drop", "flower"][home], p.x - size / 2.0, p.y - size / 2.0, size, size, ["hero", "pal"][home]); }
        else { plain_sign(if k == "p" || k == "P" { "sun" } else { "moon" }, p.x - size * 0.4, p.y - size * 0.4, size * 0.8, size * 0.8, "ink"); }
    }
}

// Both goos, and the taffy that ties them together
fn draw_goos(was, now, part) {
    let seen = [];
    for i in 0..2 {
        let a = was[i]; let b = now[i]; let fell = b == -2; let from = a;
        if fell { from = this.last_square(i); if a == -2 { a = from; } b = from; }
        let p = this.place(a); let to = this.place(b); let far = abs(p[0] - to[0]) + abs(p[1] - to[1]) > 1.5;
        let x = p[0] + (to[0] - p[0]) * part; let z = p[1] + (to[1] - p[1]) * part; let y = 0.0; let size = 0.82;
        // Through a ring: smaller, and then larger at the other one
        if far { x = if part < 0.5 { p[0] } else { to[0] }; z = if part < 0.5 { p[1] } else { to[1] }; size *= 0.3 + abs(part - 0.5) * 1.4; }
        else if a != b && this.hall.fix[b] != "~" { y = sin(part * 3.14159) * 0.22; }
        if fell { let deep = if was[i] == -2 { 1.0 } else { part }; y = -1.1 * deep; size *= 1.0 - deep * 0.35; }
        if this.won > 0 && this.act == () { y = abs(sin(this.time * 7.0 + i)) * 0.25; }
        let home = now[i] == this.hall.homes[i];
        solid_goo(#{ name: "goo" + this.setup + "-" + i, x: x, y: y + 0.03, z: z, size: size, color: ["hero", "pal"][i], wears: if i == 0 { [] } else { ["bow"] }, mood: if fell { "surprised" } else if this.won > 0 { "joy" } else if this.state == "lost" { "sad" } else if home { "joy" } else { "happy" } });
        seen.push([x, y + 0.3, z]);
    }
    let a = seen[0]; let b = seen[1]; let far = distance(a[0], a[2], b[0], b[2]);
    // It hangs over the walls between them, and trembles after each move
    let shake = if this.act != () { sin(this.act.t * 40.0) * 0.06 } else { wave(0.5, 0) * 0.02 };
    let many = limit((far * 5.0).to_int(), 4, 34);
    for k in 1..many {
        let t = k * 1.0 / many; let up = 4.0 * t * (1.0 - t); let thick = 0.09 + 0.09 * abs(t - 0.5) * 2.0;
        solid_ball(#{ x: a[0] + (b[0] - a[0]) * t, y: a[1] + (b[1] - a[1]) * t + up * (0.35 + far * 0.07 + shake), z: a[2] + (b[2] - a[2]) * t, size: thick * 1.5, color: if k % 4 < 2 { "taffy" } else { "#ffffff" } });
    }
}
// Where a goo that fell went down
fn last_square(i) {
    let way = "urdl".index_of(this.past.sub_string(this.past.len() - 1, 1)); let was = this.after(this.past.sub_string(0, this.past.len() - 1)); let hall = this.hall;
    hall.film = [was]; hall.moved(was, way);
    let at = was[i]; for f in hall.film { if f[i] >= 0 { at = f[i]; } }
    at
}

// What lies around and below the island
fn draw_around(land, page, half_w, half_h) {
    let name = "around" + page + " " + (half_w * 10.0).to_int() + " " + (half_h * 10.0).to_int();
    if model(name) {
        switch page {
            0 => solid_block(#{ x: 0, y: -1.7, z: 0, w: 60, h: 1, d: 60, color: "#4fc0e8", look: "water" }),
            1 => solid_block(#{ x: 0, y: -1.7, z: 0, w: 60, h: 1, d: 60, color: "#4a8fd8", look: "water" }),
            3 => solid_block(#{ x: 0, y: -1.7, z: 0, w: 60, h: 1, d: 60, color: "#ff8fc0", look: "water" }),
            _ => ()
        }
        for i in 0..26 {
            let side = i % 4; let along = (luck(i * 3) - 0.5) * 2.2; let out = 1.3 + luck(i * 5 + 1) * 2.6;
            let x = if side == 0 { -half_w - out } else if side == 1 { half_w + out } else { along * (half_w + 2.0) };
            let z = if side < 2 { along * half_h } else if side == 2 { -half_h - out } else { half_h + out * 1.3 };
            let size = 0.8 + luck(i + 40) * 1.0;
            switch page {
                0 => { solid_can(#{ x: x, y: -1.0, z: z, w: size * 1.7, h: 0.7, top: 0.85, color: "#c98a6a", look: "rock" }); solid_can(#{ x: x, y: -0.6, z: z, w: size * 1.6, h: 0.24, color: "#6cc650", look: "grass" }); if i % 3 == 0 { solid_tree(#{ x: x, y: -0.5, z: z, w: size * 1.1, h: size * 1.4, color: ["#6fc24a", "#ffb3cf"][i % 2], trunk: "#7a5a78", seed: i }); } else { for k in 0..4 { put_ball(x + (luck(i + k) - 0.5) * size, -0.42, z + (luck(i * 2 + k) - 0.5) * size, 0.16, ["#ffffff", "#ffd23f", "#ff9fd0", "#a48bff"][k]); } } }
                1 => { solid_can(#{ x: x, y: -1.0, z: z, w: size * 1.7, h: 0.5, top: 0.92, color: "#c8ecff" }); solid_ball(#{ x: x, y: -0.72, z: z, w: size * 1.3, h: 0.5, d: size * 1.2, color: "#ffffff" }); if i % 3 == 0 { solid_tree(#{ x: x, y: -0.6, z: z, w: size, h: size * 1.6, color: "#6fbcb8", trunk: "#7a6a98", seed: i }); } }
                2 => for k in 0..6 { solid_ball(#{ x: x + (luck(i * 7 + k) - 0.5) * 2.2, y: -1.4 - luck(i) * 1.6 + luck(i + k) * 0.4, z: z + (luck(i * 3 + k) - 0.5) * 1.2, size: 0.8 + luck(i * 2 + k) * 0.7, color: ["#ffffff", "#ffe2f2", "#e8e2ff"][k % 3] }); },
                _ => { let color = ["#ff6f9f", "#8f7cf0", "#ffb04a", "#5fd0c0"][i % 4]; if i % 3 == 0 { solid_can(#{ x: x, y: -0.5, z: z, w: 0.16, h: size * 1.5, color: "#ffffff" }); solid_can(#{ x: x, y: size * 0.6, z: z, w: size * 0.95, h: 0.24, tilt: 70, color: color }); solid_can(#{ x: x, y: size * 0.6 + 0.04, z: z + 0.09, w: size * 0.6, h: 0.16, tilt: 70, color: "#fff4e0" }); } else { solid_ball(#{ x: x, y: -1.0, z: z, w: size * 1.3, h: size * 1.1, d: size * 1.3, color: color }); solid_ball(#{ x: x, y: -0.7, z: z, w: size * 0.9, h: size * 0.7, d: size * 0.9, color: "#fff4e0" }); } }
            }
        }
        end_model();
    }
    solid_model(name, #{ x: 0, y: 0, z: 0 });
}

fn draw_words() {
    let h = view_height();
    if this.trek.screen == "end" {
        if !this.talking() { this.draw_trek_end(#{ title: ["Home at last!", "Both home!", "Home, sweet home!"][this.won - 1], good: true, stars: this.won, goo: "hero", says: riddle_tells(this.past.len(), "move", this.hints, this.plan.par) }); }
        return;
    }
    if this.talking() { return; }
    let used = this.past.len() + this.hints;
    draw_riddle_top(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 }, this.trek_title(this.plan.name), "Moves " + used, riddle_stars(used, this.plan.par));
    // How the two of you go: the same way, or as in a mirror
    let mirrored = this.hall.way == 1;
    rect(0.77, 0.135, 0.2, 0.075, 0.035, "#2b2340d8");
    plain_sign("arrow", 0.79, 0.147, 0.05, 0.05, "#7fbcff"); plain_sign("arrow", 0.9, 0.147, 0.05, 0.05, "pal", if mirrored { 180 } else { 0 });
    if mirrored { for i in 0..3 { plain_rect(0.867, 0.145 + i * 0.02, 0.006, 0.012, "#ffffff"); } }
    if this.won > 0 { return; }
    draw_riddle_row(this.spots(), #{ hint: "#2f9e55" }, if this.tip >= 0 { "hint" } else { "" });
    for s in this.spots() { if s.id == "good" { let n = this.past.len() - this.seek; draw_button(s, if n == 1 { "Take back the last move" } else { "Go back " + counted(n, "move") }, paint("good"), true); } }
    if this.act != () { return; }
    if this.state == "lost" { hint(if this.hall.fell(this.at) { "Splash! Somebody fell." } else { "There's no way home from here" }, h - 0.34); }
    else if this.says_time > 0.0 { hint(this.says, h - 0.225); }
    else if this.plan.says != () && this.trek.level <= trek_last() { lines_in_pill(this.plan.says, h - 0.235); }
}

/* ---- The rules ---- */
// `this` is the hall: `fix` has the letter of each square, `bit` the bit of each cloud that can go, `rings` the squares of
// both rings, `homes` both homes, `steps` how far on the next square is each way, `way` how the friend goes, `first` how it
// all stands at the start, and `film` every moment of a move while it's a list.

fn hall_of(rows, way) {
    let w = rows[0].len();
    let hall = #{ wide: w, high: rows.len(), fix: [], bit: [], rings: [], homes: [0, 0], steps: [-w, 1, w, -1], way: way, first: [0, 0, 0], film: () };
    let clouds = 0;
    for row in rows { for letter in row.split("") {
        if letter == "" { continue; }
        let q = hall.fix.len(); let bit = 0;
        switch letter { "a" => hall.first[0] = q, "b" => hall.first[1] = q, "A" => hall.homes[0] = q, "B" => hall.homes[1] = q, "t" => hall.rings.push(q), "x" => { bit = 1 << clouds; clouds += 1; } _ => () }
        hall.fix.push(if "abAB".contains(letter) { "." } else { letter }); hall.bit.push(bit);
    } }
    hall
}
fn home(at) { at[0] == this.homes[0] && at[1] == this.homes[1] }
fn fell(at) { at[0] < 0 || at[1] < 0 }
// Both go one square, and on over ice until something stops them
fn moved(at, way) {
    let by = [this.steps[way], this.steps[if this.way == 1 && way % 2 == 1 { 4 - way } else { way }]];
    let on = [true, true]; let fix = this.fix; let n = 0;
    while n < 20 {
        n += 1;
        let a = at[0]; let b = at[1]; let to = [a, b];
        for i in 0..2 {
            if !on[i] { continue; }
            let q = at[i] + by[i]; let k = fix[q];
            if k == "#" { continue; }
            if k == "P" && fix[a] != "p" && fix[b] != "p" { continue; }
            if k == "Q" && fix[a] != "q" && fix[b] != "q" { continue; }
            to[i] = q;
        }
        // In each other's way: whoever stands stays there, and if they'd meet, neither goes
        if to[0] == to[1] || to[0] == b && to[1] == a { to = [a, b]; }
        if to[0] == a && to[1] == b { break; }
        for i in 0..2 { if to[i] == at[i] { on[i] = false; } else { at[2] |= this.bit[at[i]]; } }
        at[0] = to[0]; at[1] = to[1];
        if this.film != () { this.film.push(at); }
        let more = false;
        for i in 0..2 {
            if !on[i] { continue; }
            let k = fix[at[i]];
            if k == "o" || k == "x" && (at[2] & this.bit[at[i]]) != 0 { at[i] = -2; on[i] = false; more = true; }
            else if k == "t" { let other = if this.rings[0] == at[i] { this.rings[1] } else { this.rings[0] }; if at[1 - i] != other { at[i] = other; more = true; } on[i] = false; }
            else if k != "~" { on[i] = false; }
        }
        if more && this.film != () { this.film.push(at); }
        if at[0] < 0 || at[1] < 0 || !on[0] && !on[1] { break; }
    }
    at
}
fn steps_from(at) {
    if this.home(at) { return true; }
    let all = [];
    for way in 0..4 { let to = this.moved(at, way); if to != at && to[0] >= 0 && to[1] >= 0 { all.push(["urdl".sub_string(way, 1), to]); } }
    all
}
