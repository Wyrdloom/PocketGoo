// Shadow Goo. A level is one or two things, each a pile of parts, whose shadow makes a picture once they're turned the right way.
// A thing in `content` is a few words for each part of that picture, with ; between them, as it's seen on the wall:
//   kind  x  y  wide  high  roll  top
// The kinds are b (a block), e (an egg), c (a cone, or with a `top` from 0 to 1 a post), s (a star), and g (a goo, which can
// be squeezed). X goes right, Y up, and roll is clockwise. Each part then gets a place of its own in depth, which never shows in
// the shadow, and a rod to a part it lies over, so all of it holds together. In a level with two walls, three more words say how
// deep a part lies, how thick it is, and which wall it's for.
//
// `at` is how a thing is held, as [turn, tilt, roll] seen from the lamp, and [0, 0, 0] is the answer.

fn theme() { #{ button: "#ffb03a", button_ink: "#2b1c3f", panel: "#fff6e6", shade: "#150f2ac8", path: "#ffdf9a", off: "#6f668c", closed: "#4a4268", star: "#ffd34d", good: "#2f9e6a" } }
fn land_of(n) { if n > 40 { (n - 41) / 5 % 4 } else { (n - 1) / 10 } }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), told: [], talk: [], said: 0, quiet: 0.0, note: "", note_time: 0.0,
        time: 0.0, phase: "turn", wait: 0.0, plan: #{}, held: [], twins: [], squeeze: 1.0, lamp: 0.0, picked: 0, hints: 0, near: 0.0, fit: 0.0, parts: [], shown: 0.0, was: 0.0, made: 1,
        grab: "", last: [0.0, 0.0], twist: (), push: [0.0, 0.0, 0.0], still: 0.0, taught: false
    };
    game.trek.screen = "map";
    game.set_level(1);
    game.tell("start");
    game
}

/* ---- Levels ---- */

fn level_plan(n) { if n > 40 { make_level(n - 40) } else { content("rooms" + land_of(n))[(n - 1) % 10] } }
fn journey() { let pages = []; for l in content("lands") { pages.push(l.name); } #{ pages: pages, each: 10, called: "Shadow", wild: "Loose Shadow", more: "Loose Shadows", daily: false } }
fn trek_names(page) { let all = []; for l in content("rooms" + page) { all.push(l.name); } all }
fn begin(n) {
    this.set_level(n);
    if n % 10 == 1 && n > 10 && n < 41 { this.tell("land" + land_of(n)); }
    if n == 41 { if !this.told.contains("end") { this.told.push("wild"); this.tell("end"); } else { this.tell("wild"); } }
    this.ready(); this.measure();
}

fn set_level(n) {
    let plan = level_plan(n);
    this.plan = #{ name: plan.name, move: plan.move, color: plan.color, eye: plan.eye, eye2: plan.eye2 ?? (), turns: plan.turns ?? 3, pair: plan.pair ?? false, joins: plan.joins ?? [], lamp: plan.lamp ?? (), goo: false, things: [], home: [] };
    let i = 0;
    for words in plan.things {
        let parts = read_parts(words, n * 17 + i * 5);
        // (It turns about its own middle)
        let home = if this.plan.pair { [0.0, 0.0] } else { middle_of(parts) };
        for k in 0..parts.len() { parts[k].x -= home[0]; parts[k].y -= home[1]; if parts[k].k == "g" { this.plan.goo = true; } }
        if !this.plan.pair { parts.append(rods(parts)); }
        this.plan.things.push(parts);
        this.plan.home.push(home);
        i += 1;
    }
    this.made = n * 1000 + (this.made + 1) % 1000;
    this.hints = 0; this.phase = "turn"; this.wait = 0.0; this.picked = 0; this.near = 0.0; this.fit = 0.0; this.parts = []; this.shown = 0.0; this.was = 0.0; this.still = 0.0;
    this.push = [0.0, 0.0, 0.0]; this.grab = "";
    this.scramble(n);
}
// How everything stands at first: far from right, and the same each time
fn scramble(n) {
    this.held = []; this.twins = [];
    let turns = this.plan.turns;
    for i in 0..this.plan.things.len() {
        let side = if luck(n * 3 + i) < 0.5 { -1.0 } else { 1.0 };
        let other = if luck(n * 5 + i + 2) < 0.5 { -1.0 } else { 1.0 };
        let turn = side * (62.0 + luck(n * 7 + i * 3) * 50.0);
        this.held.push(if turns == 1 { [turn, 0.0, 0.0] } else if turns == 2 { turn_by([turn, 0.0, 0.0], 0, other * (28.0 + luck(n + 11 + i) * 30.0), 0) } else { turn_by([turn, 0.0, 0.0], 0, other * (30.0 + luck(n + 11 + i) * 40.0), -side * (35.0 + luck(n * 2 + i + 5) * 70.0)) });
    }
    this.squeeze = if this.plan.goo { if luck(n * 4 + 1) < 0.5 { 0.7 } else { 1.34 } } else { 1.0 };
    this.lamp = if this.plan.lamp == () { 0.0 } else if this.plan.lamp > 0.0 { -0.55 } else { 0.55 };
}

fn read_parts(words, seed) {
    let all = [];
    let i = 0;
    for part in words.split(";") {
        part.trim();
        let w = [];
        for word in part.split(" ") { if word != "" { w.push(word); } }
        if w.len() < 5 { continue; }
        let n = [];
        for k in 1..w.len() { n.push(parse_float(w[k])); }
        let p = #{ k: w[0], x: n[0], y: n[1], w: n[2], h: n[3], r: if n.len() > 4 { n[4] } else { 0.0 }, t: if n.len() > 5 { n[5] } else { 0.0 }, z: 0.0, d: 0.3, s: 0, c: (i * 2 + seed) % 5, l: (luck(seed + i * 3) * 6.0).to_int() };
        if n.len() > 8 { p.z = n[6]; p.d = n[7]; p.s = n[8].to_int(); }
        else {
            // (One in front, one behind, and so on, so a thing looks like a pile from anywhere else)
            p.z = (if i % 2 == 0 { 1.0 } else { -1.0 }) * (0.16 + luck(seed + i * 7) * 0.74);
            p.d = if p.k == "g" { p.w } else { limit(min(p.w, p.h) * (0.7 + luck(seed + i) * 0.5), 0.14, 0.75) };
        }
        all.push(p);
        i += 1;
    }
    all
}
fn middle_of(parts) {
    let box = [9.0, 9.0, -9.0, -9.0];
    for p in parts { let c = abs(cos(p.r / 57.29578)); let s = abs(sin(p.r / 57.29578)); let w = (p.w * c + p.h * s) / 2.0; let h = (p.w * s + p.h * c) / 2.0; box = [min(box[0], p.x - w), min(box[1], p.y - h), max(box[2], p.x + w), max(box[3], p.y + h)]; }
    [(box[0] + box[2]) / 2.0, (box[1] + box[3]) / 2.0]
}
// Whether a place in the picture is inside a part, by a margin at least
fn covers(p, x, y, m) {
    let dx = x - p.x; let dy = y - p.y;
    let c = cos(p.r / 57.29578); let s = sin(p.r / 57.29578);
    let a = dx * c - dy * s; let b = dx * s + dy * c;
    switch p.k {
        "b" => abs(a) < p.w / 2.0 - m && abs(b) < p.h / 2.0 - m,
        "c" => { let up = b / p.h + 0.5; b.abs() < p.h / 2.0 - m && abs(a) < p.w / 2.0 * (1.0 + (p.t - 1.0) * up) - m * 1.2 }
        "s" => distance(a, b, 0.0, 0.0) < p.w * 0.24 - m,
        _ => { let u = max(p.w / 2.0 - m, 0.001); let v = max(p.h / 2.0 - m, 0.001); a * a / (u * u) + b * b / (v * v) < 1.0 }
    }
}
// A rod from each part to one before it that it lies over, where both hide it from the lamp
fn rods(parts) {
    let all = [];
    for i in 1..parts.len() {
        let p = parts[i];
        let found = ();
        for m in [0.055, 0.03] {
            for j in 0..i {
                let q = parts[i - 1 - j];
                if abs(p.x - q.x) > (max(p.w, p.h) + max(q.w, q.h)) / 2.0 || abs(p.y - q.y) > (max(p.w, p.h) + max(q.w, q.h)) / 2.0 { continue; }
                let c = cos(p.r / 57.29578); let s = sin(p.r / 57.29578);
                for g in 0..25 {
                    let a = (g % 5 - 2) * 0.21 * p.w; let b = (g / 5 - 2) * 0.21 * p.h;
                    let x = p.x + a * c + b * s; let y = p.y - a * s + b * c;
                    if covers(p, x, y, m) && covers(q, x, y, m) { found = [x, y, q.z, m]; break; }
                }
                if found != () { break; }
            }
            if found != () { break; }
        }
        if found == () || abs(found[2] - p.z) < 0.05 { continue; }
        all.push(#{ k: "r", x: found[0], y: found[1], w: found[3] * 1.3, h: found[3] * 1.3, r: 0.0, t: 1.0, z: (found[2] + p.z) / 2.0, d: abs(found[2] - p.z), s: 0, c: 0, l: 0 });
    }
    all
}

/* ---- Levels without end: a creature or a thing put together from chance ---- */

fn near_to(a, b) { ((a + random() * (b - a)) * 100.0).round() / 100.0 }
fn part(k, x, y, w, h, r, t) { k + " " + x + " " + y + " " + w + " " + h + " " + r + " " + t + ";" }
fn part(k, x, y, w, h, r) { part(k, x, y, w, h, r, 0.0) }
fn part(k, x, y, w, h) { part(k, x, y, w, h, 0.0, 0.0) }

fn make(plan) {
    let body = ""; let more = ""; let eye = [0.0, 0.0, 0.3]; let move = "sway";
    let goo = plan.goo == true;
    let joins = [];
    switch plan.kind {
        "beast" => {
            // Four legs, a neck as long as it likes, and any ears and tail
            let long = near_to(1.1, 1.7); let fat = near_to(0.6, 1.0); let leg = near_to(0.35, 0.75); let neck = near_to(0.0, 0.8); let y = -1.1 + leg + fat * 0.4;
            body = part("e", 0.2, y, long, fat);
            for x in [-0.36, -0.2, 0.24, 0.38] { body += part("b", 0.2 + x * long, -1.1 + leg / 2.0, 0.17, leg + 0.2); }
            let tail = random(3);
            let right = 0.2 + long / 2.0;
            if tail == 0 { body += part("b", right + 0.08, y + 0.2, 0.1, 0.7, near_to(20, 60)); } else if tail == 1 { body += part("e", right + 0.02, y + 0.12, 0.36, 0.36); } else { body += part("c", right + 0.1, y + 0.1, 0.3, 0.8, near_to(70, 110)); }
            let hx = 0.2 - long / 2.0 - neck * 0.35 - 0.05; let hy = y + fat * 0.3 + neck + 0.15;
            if neck > 0.25 { more = part("b", (hx + 0.2 - long * 0.36) / 2.0, (hy + y) / 2.0, 0.26, distance(hx, hy, 0.2 - long * 0.36, y) + 0.1, -atan(0.2 - long * 0.36 - hx, hy - y) * 57.29578); }
            let head = near_to(0.55, 0.8);
            more += part("e", hx, hy, head, head * near_to(0.75, 1.0));
            let ears = random(4);
            if ears == 0 { for s in [-1, 1] { more += part("e", hx + s * 0.13, hy + head * 0.75, 0.18, near_to(0.5, 0.9), s * 9.0); } }
            else if ears == 1 { for s in [-1, 1] { more += part("c", hx + s * 0.16, hy + head * 0.5, 0.26, 0.42, s * 14.0, 0.0); } }
            else if ears == 2 { for s in [-1, 1] { more += part("e", hx + s * 0.22, hy + head * 0.38, 0.3, 0.3); } }
            else { more += part("c", hx, hy + head * 0.62, 0.18, 0.7, -14.0, 0.0); }
            if random(2) == 0 { more += part("b", hx - head * 0.5, hy - 0.25, 0.18, 0.7, 14.0); }
            eye = [hx - 0.04, hy + 0.04, 0.2]; move = "run";
            joins = [["grass", -1.35, -1.25, 0.5], ["grass", 1.3, -1.25, 0.6], ["cloud", 1.0, 1.2, 0.6]];
        }
        "bird" => {
            let fat = near_to(0.9, 1.3);
            body = part(if goo { "g" } else { "e" }, 0.1, -0.3, fat * 1.25, fat) + part("c", 0.1 + fat * 0.72, near_to(-0.2, 0.1), near_to(0.3, 0.5), near_to(0.6, 0.9), near_to(45, 85), 0.0);
            body += part("b", -0.05, -0.3 - fat / 2.0 - 0.1, 0.09, 0.5) + part("b", 0.25, -0.3 - fat / 2.0 - 0.1, 0.09, 0.5);
            let x = 0.1 - fat * 0.55; let y = -0.3 + fat * 0.55 + 0.15;
            more = part("e", x, y, 0.66, 0.64) + part("c", x - 0.42, y - 0.03, 0.26, near_to(0.35, 0.65), -90.0, 0.1) + part("b", x + 0.1, y - 0.32, 0.34, 0.5, -20.0);
            if random(2) == 0 { for s in [-1, 0, 1] { more += part("c", x + s * 0.13, y + 0.4, 0.12, 0.42, s * 22.0, 0.0); } }
            else { more += part("b", x, y + 0.3, 0.75, 0.1) + part("b", x, y + 0.5, 0.45, 0.45); }
            eye = [x - 0.05, y + 0.05, 0.19]; move = "hop";
            joins = [["flower", 1.25, -1.0, 0.6], ["cloud", 1.0, 1.15, 0.7], ["heart", -1.3, 1.2, 0.35]];
        }
        "tower" => {
            // A house or a castle, with any roofs
            let wide = near_to(0.9, 1.4); let tall = near_to(0.7, 1.1);
            body = part("b", 0.0, -1.1 + tall / 2.0, wide, tall);
            if random(2) == 0 { body += part("c", 0.0, -1.1 + tall + 0.38, wide * 1.3, 0.85, 0.0, 0.0); } else { for s in [-1, 0, 1] { body += part("b", s * wide * 0.36, -1.1 + tall + 0.1, wide * 0.18, 0.3); } }
            for s in [-1, 1] {
                let h = near_to(1.0, 1.9); let x = s * (wide / 2.0 + 0.16);
                more += part("b", x, -1.1 + h / 2.0, 0.44, h);
                let top = random(3);
                more += if top == 0 { part("c", x, -1.1 + h + 0.25, 0.66, 0.6, 0.0, 0.0) } else if top == 1 { part("e", x, -1.1 + h, 0.6, 0.6) } else { part("b", x, -1.1 + h, 0.6, 0.2) };
            }
            more += part("b", 0.0, -1.0, wide + 0.4, 0.2);
            eye = [0.0, -1.1 + tall * 0.55, 0.32];
            joins = [["star", -1.2, 1.2, 0.35], ["star", 1.35, 0.9, 0.3], ["cloud", 0.2, 1.35, 0.6]];
        }
        "ship" => {
            let long = near_to(1.7, 2.4); let mast = near_to(-0.3, 0.3); let tall = near_to(1.3, 1.8);
            body = part("c", 0.0, -0.75, long, 0.5, 180.0, near_to(1.25, 1.6)) + part("b", mast, -0.75 + tall / 2.0, 0.12, tall + 0.1);
            if random(2) == 0 { body += part("b", mast + long * 0.24, -0.42, 0.5, 0.4) + part("b", mast + long * 0.24, -0.1, 0.24, 0.5); }
            let kind = random(3);
            if kind == 0 { more = part("c", mast + 0.36, 0.05, near_to(0.7, 1.0), tall * 0.75, 0.0, 0.0) + part("c", mast - 0.3, -0.05, 0.62, tall * 0.55, 0.0, 0.0); }
            else if kind == 1 { more = part("b", mast, 0.2, near_to(0.9, 1.3), tall * 0.5) + part("b", mast, 0.68, 0.7, 0.3); }
            else { more = part("e", mast, 0.35, near_to(0.9, 1.4), 0.8) + part("e", mast, -0.05, 0.7, 0.5); }
            more += part("b", mast + 0.2, -0.75 + tall + 0.02, 0.42, 0.2);
            eye = [0.0, -0.72, 0.24]; move = "sail";
            joins = [["wave", -0.9, -1.15, 1.0], ["wave", 0.6, -1.2, 1.0], ["gull", 1.2, 1.1, 0.5]];
        }
        "fish" => {
            let long = near_to(1.4, 1.9); let fat = near_to(0.8, 1.4);
            body = part("e", -0.15, 0.0, long, fat) + part("c", -0.1, fat * 0.48, near_to(0.4, 0.8), near_to(0.4, 0.7), near_to(-10, 30), 0.2) + part("c", -0.1, -fat * 0.47, 0.4, 0.4, 170.0, 0.2);
            let x = -0.15 + long / 2.0 + 0.2;
            more = if random(2) == 0 { part("c", x, 0.0, near_to(0.8, 1.2), 0.75, -90.0, 0.15) } else { part("e", x + 0.05, 0.24, 0.75, 0.32, -40.0) + part("e", x + 0.05, -0.24, 0.75, 0.32, 40.0) };
            more += part("b", x - 0.3, 0.0, 0.5, 0.2);
            if random(3) == 0 { body += part("b", -0.15 - long * 0.3, fat * 0.5, 0.09, 0.6, -20.0) + part("e", -0.15 - long * 0.36, fat * 0.5 + 0.3, 0.24, 0.24); }
            eye = [-0.15 - long * 0.27, 0.08, 0.24]; move = "swim";
            joins = [["ball", -1.3, 0.7, 0.16], ["ball", -1.2, 1.05, 0.22], ["grass", 1.2, -1.2, 0.8], ["grass", -0.9, -1.25, 0.6]];
        }
        "bloom" => {
            let tall = near_to(0.9, 1.5); let y = -1.15 + tall; let n = 5 + random(3); let r = near_to(0.36, 0.46);
            body = part("b", 0.0, -1.15 + tall / 2.0, 0.13, tall) + part("e", 0.0, -1.15, near_to(0.8, 1.4), 0.28);
            for s in [-1, 1] { if random(4) > 0 { body += part("e", s * 0.36, -1.15 + tall * near_to(0.3, 0.6), 0.72, 0.26, -s * 30.0); } }
            let y2 = y + 0.35;
            more = part("e", 0.0, y2, 0.6, 0.6);
            for i in 0..n { let a = i * 6.2832 / n; more += part("e", ((sin(a) * r) * 100.0).round() / 100.0, y2 + ((cos(a) * r) * 100.0).round() / 100.0, 0.4, 0.4); }
            eye = [0.0, y2, 0.26];
            joins = [["flower", -1.2, -1.05, 0.7], ["flower", 1.2, -1.1, 0.55], ["heart", 1.1, 1.1, 0.35]];
        }
        _ => {
            // Somebody with a hat
            let wide = near_to(1.0, 1.5); let h = near_to(0.9, 1.3); let top = -1.1 + h;
            body = part(if goo { "g" } else { "b" }, 0.0, -1.1 + h / 2.0, wide, h);
            for s in [-1, 1] { body += part("b", s * (wide * 0.5 + 0.05), -1.1 + h * 0.62, 0.62, 0.12, -s * near_to(-30, 50)); }
            let w = near_to(0.6, 0.85);
            more = part(if goo || random(2) == 0 { "e" } else { "b" }, 0.0, top + 0.22, w, 0.62);
            let hat = random(4);
            let y = top + 0.5;
            if hat == 0 { more += part("c", 0.0, y + 0.3, 0.7, 0.75, 0.0, 0.0) + part("e", 0.0, y + 0.66, 0.2, 0.2); }
            else if hat == 1 { more += part("b", 0.0, y, w * 1.4, 0.1) + part("b", 0.0, y + 0.22, w * 0.8, 0.42); }
            else if hat == 2 { more += part("b", 0.0, y, w * 0.95, 0.2); for s in [-1, 0, 1] { more += part("c", s * w * 0.32, y + 0.24, w * 0.3, 0.42, s * 6.0, 0.0); } }
            else { for s in [-1, 1] { more += part("b", s * 0.16, y + 0.12, 0.07, 0.5, s * 18.0) + part("e", s * 0.24, y + 0.38, 0.17, 0.17); } }
            eye = [0.0, top + 0.24, 0.24]; move = "dance";
            joins = [["note", -1.25, 0.7, 0.45], ["note", 1.25, 0.95, 0.5], ["star", 1.2, -0.2, 0.25]];
        }
    }
    let two = plan.two == true;
    #{ name: "Loose Shadow", things: if two { [body, more] } else { [body + more] }, eye: eye, move: move, turns: 3, color: pick(["#ff8a5c", "#58b8f0", "#8fd160", "#ffc83d", "#e58ae0", "#5fd9c4"]), joins: joins, lamp: if two && plan.moves == true { near_to(-0.3, 0.3) } else { () } }
}

/* ---- Making things, and their shadows ---- */

fn colors_of(land) { [["#ff7a6b", "#ffd166", "#6ecbf5", "#8ee08a", "#c79bff"], ["#4f8fd8", "#e8b04a", "#7fd0c6", "#d86f5a", "#a7b4d8"], ["#7ecb5f", "#ff9f5a", "#f7e07a", "#d987c9", "#69b8e0"], ["#e0455e", "#f2c14e", "#8a63d8", "#4fb8b0", "#f08a4b"]][land] }

// A part as a solid thing. Its stripes lie inside it, so its shadow is always the part itself
fn draw_part(p, squeeze, paints) { draw_part(p, squeeze, paints, false) }
// (`plain` leaves out the bands, whose edges would show in the outline)
fn draw_part(p, squeeze, paints, plain) {
    let how = #{ x: p.x, y: p.y, z: p.z, w: p.w, h: p.h, d: p.d, roll: p.r, color: paints[p.c] };
    if p.s == 1 { how.x = p.z; how.z = -p.x; how.turn = 90.0; }
    let other = paints[(p.c + 2) % 5];
    switch p.k {
        "r" => { how.color = "#d9d4ea"; solid_block(how); }
        "g" => { how.w *= squeeze; how.d = how.w; how.h /= squeeze; how.y -= how.h / 2.0; how.name = (); how.remove("name"); how.mood = if abs(squeeze - 1.0) > 0.11 { "surprised" } else { "joy" }; how.clear = 0.35; solid_goo(how); }
        "e" => { how.look = ["plain", "jelly", "plain", "rock", "plain", "jelly"][p.l]; how.seed = p.c + 1; solid_ball(how); }
        "s" => { how.look = "plain"; solid_star(how); }
        "c" => {
            how.round = 0.0; how.top = p.t;
            solid_can(how);
            if p.l < 4 && p.h > 0.4 && !plain {
                // (Bands of another color, each a slice of the same cone, a hair wider)
                let c = cos(p.r / 57.29578); let s = sin(p.r / 57.29578);
                let n = 5;
                for i in [0, 2, 4] {
                    let a = 1.0 + (p.t - 1.0) * i / n; let b = 1.0 + (p.t - 1.0) * (i + 1) / n; let up = ((i + 0.5) / n - 0.5) * p.h;
                    let q = how; q.w = p.w * a + 0.014; q.d = p.d * a + 0.014; q.h = p.h / n; q.top = (p.w * b + 0.014) / max(p.w * a + 0.014, 0.001); q.color = other;
                    if p.s == 1 { q.z = how.z - up * s; } else { q.x += up * s; }
                    q.y += up * c;
                    solid_can(q);
                }
            }
        }
        _ => {
            how.round = min(min(p.w, p.h), p.d) * 0.12;
            if plain { solid_block(how); return; }
            let long = max(p.w, p.h);
            if p.l < 3 && long > 0.5 && p.s == 0 {
                // Stripes along its length, as on a pencil or a stick of rock
                let c = cos(p.r / 57.29578); let s = sin(p.r / 57.29578);
                let n = limit((long / 0.48).round(), 1.0, 3.0).to_int() * 2 + 1;
                solid_block(how);
                for i in 0..n {
                    if i % 2 == 0 { continue; }
                    let at = ((i + 0.5) / n - 0.5) * long;
                    let q = how; q.color = other; q.d += 0.014;
                    if p.w >= p.h { q.h += 0.014; q.w = long / n; q.x += at * c; q.y -= at * s; } else { q.w += 0.014; q.h = long / n; q.x += at * s; q.y += at * c; }
                    solid_block(q);
                }
            } else {
                how.look = ["plain", "plain", "plain", "wood", "stone", "plain"][p.l]; how.seed = p.c + 1;
                if p.l == 5 && p.w > 0.3 && p.h > 0.3 && p.s == 0 {
                    // A book: its pages show between two covers
                    solid_block(how); how.d += 0.05; how.w -= 0.1; how.h -= 0.1; how.color = "#fff3dc"; how.look = "plain"; how.d -= 0.02;
                }
                solid_block(how);
            }
        }
    }
}

fn extra_model(name) {
    if !model("with " + name) { return; }
    let c = "#ffffff";
    switch name {
        "star" => solid_star(#{ w: 1, h: 1, d: 0.2, color: c }),
        "ball" => solid_ball(#{ size: 1, color: c }),
        "heart" => { solid_ball(#{ x: -0.21, y: 0.14, w: 0.52, h: 0.52, color: c }); solid_ball(#{ x: 0.21, y: 0.14, w: 0.52, h: 0.52, color: c }); solid_block(#{ y: -0.08, w: 0.53, h: 0.53, d: 0.2, roll: 45, color: c }); }
        "cloud" => { solid_ball(#{ x: -0.36, y: -0.08, w: 0.5, h: 0.36, color: c }); solid_ball(#{ x: 0.0, y: 0.04, w: 0.6, h: 0.56, color: c }); solid_ball(#{ x: 0.36, y: -0.06, w: 0.52, h: 0.4, color: c }); }
        "wave" => for i in 0..4 { solid_ball(#{ x: (i - 1.5) * 0.36, y: 0.0, w: 0.44, h: 0.3, color: c }); solid_can(#{ x: (i - 1.5) * 0.36 + 0.08, y: 0.16, w: 0.2, h: 0.2, top: 0, roll: 40, color: c }); },
        "gull" => { solid_ball(#{ x: -0.27, y: 0.06, w: 0.62, h: 0.16, d: 0.1, roll: -24, color: c }); solid_ball(#{ x: 0.27, y: 0.06, w: 0.62, h: 0.16, d: 0.1, roll: 24, color: c }); solid_ball(#{ y: -0.05, w: 0.24, h: 0.2, color: c }); }
        "grass" => for i in 0..5 { solid_can(#{ x: (i - 2) * 0.17, y: 0.2 - abs(i - 2) * 0.05, w: 0.16, h: 0.75 - abs(i - 2) * 0.12, top: 0, roll: (i - 2) * 11, color: c }); },
        "flower" => { solid_block(#{ y: -0.15, w: 0.06, h: 0.7, d: 0.06, color: c }); for i in 0..5 { solid_ball(#{ x: sin(i * 1.2566) * 0.17, y: 0.3 + cos(i * 1.2566) * 0.17, size: 0.24, color: c }); } solid_ball(#{ x: 0.14, y: -0.2, w: 0.3, h: 0.12, roll: -30, color: c }); }
        "note" => { solid_ball(#{ x: -0.16, y: -0.34, w: 0.34, h: 0.26, roll: -20, color: c }); solid_block(#{ x: -0.02, y: 0.02, w: 0.07, h: 0.76, d: 0.07, color: c }); solid_ball(#{ x: 0.12, y: 0.28, w: 0.36, h: 0.16, roll: 40, color: c }); }
        "fish" => { solid_ball(#{ x: -0.08, w: 0.7, h: 0.4, color: c }); solid_can(#{ x: 0.36, w: 0.36, h: 0.34, top: 0.1, roll: -90, color: c }); }
        "moon" => { solid_ball(#{ size: 1, color: c }); }
        "mouse" => { solid_ball(#{ y: -0.1, w: 0.8, h: 0.46, color: c }); solid_ball(#{ x: -0.36, y: -0.06, w: 0.34, h: 0.28, color: c }); solid_ball(#{ x: -0.24, y: 0.14, size: 0.24, color: c }); solid_block(#{ x: 0.55, y: -0.2, w: 0.5, h: 0.06, d: 0.06, roll: -16, color: c }); }
        "smoke" => { solid_ball(#{ y: -0.3, size: 0.3, color: c }); solid_ball(#{ x: 0.12, y: 0.02, size: 0.4, color: c }); solid_ball(#{ x: -0.02, y: 0.36, size: 0.5, color: c }); }
        "house" => { solid_block(#{ y: -0.2, w: 0.7, h: 0.5, d: 0.3, color: c }); solid_can(#{ y: 0.25, w: 1, h: 0.45, top: 0, color: c }); }
        _ => solid_ball(#{ size: 0.5, color: c })
    }
    end_model();
}

fn squeezed() { (this.squeeze * 100.0).round() / 100.0 }
// Makes whatever isn't made yet: after a level begins, and after a saved game is opened again
fn ready() {
    let paints = colors_of(land_of(this.trek.level));
    let fresh = false;
    for i in 0..this.plan.things.len() {
        // (Shadows come from things without their bands, which are quicker to work out)
        if this.plan.goo && model("plain" + i, this.made * 1000 + (this.squeezed() * 100.0).to_int()) { for p in this.plan.things[i] { draw_part(p, this.squeezed(), paints, true); } end_model(); }
        if model("goal" + i, this.made) { for p in this.plan.things[i] { draw_part(p, 1.0, paints, true); } end_model(); fresh = true; }
        if model("thing" + i, this.made * 1000 + (this.squeezed() * 100.0).to_int()) { for p in this.plan.things[i] { draw_part(p, this.squeezed(), paints); } end_model(); }
    }
    if !fresh { return; }
    let all = [];
    for i in 0..this.plan.things.len() { all.push(this.placed("goal" + i, i, [0.0, 0.0, 0.0], 0.0)); }
    shade("goal", all, #{ wide: 3.6, right: this.plan.lamp ?? 0.0 });
    if this.plan.pair { shade("goal2", all, #{ wide: 3.6, turn: 90 }); }
    if this.held.len() > 1 { for i in 0..2 { shade("part" + i, [all[i]], #{ wide: 3.6, right: this.plan.lamp ?? 0.0 }); } }
    // Some look the same from behind or upside down, and that's as good
    this.twins = [];
    for i in 0..this.plan.things.len() {
        let good = [[0.0, 0.0, 0.0]];
        for side in 0..if this.plan.pair { 2 } else { 1 } { shade("one" + side, [#{ model: "goal" + i }], #{ wide: 3.6, turn: side * 90 }); }
        for way in [[180.0, 0.0, 0.0], [0.0, 180.0, 0.0], [0.0, 0.0, 180.0]] {
            let same = true;
            for side in 0..if this.plan.pair { 2 } else { 1 } {
                shade("other", [#{ model: "goal" + i, turn: way[0], tilt: way[1], roll: way[2] }], #{ wide: 3.6, turn: side * 90 });
                if alike("one" + side, "other") < 0.94 { same = false; }
            }
            if same { good.push(way); }
        }
        this.twins.push(good);
    }
}

// How far in front of the wall a thing hangs, for a lamp that moves: it sends the shadow of a far one further aside
fn deep(i) { [0.55, 1.75][i] }
fn placed(name, i, at, off) {
    let home = this.plan.home[i];
    let lamp = this.plan.lamp;
    let z = if this.plan.pair { 0.0 } else if lamp == () { 1.2 } else { deep(i) };
    #{ model: name, x: home[0] + if lamp == () { 0.0 } else { lamp * z }, y: home[1], z: z, turn: at[0], tilt: at[1], roll: at[2] }
}
fn measure() {
    let all = [];
    for i in 0..this.held.len() { all.push(this.placed(if this.plan.goo { "plain" } else { "goal" } + i, i, this.held[i], 0.0)); }
    shade("now", all, #{ wide: 3.6, right: this.lamp, blur: 0.15 });
    let near = alike("now", "goal", 0.06);
    if this.plan.pair { shade("now2", all, #{ wide: 3.6, turn: 90, blur: 0.15 }); near = min(near, alike("now2", "goal2", 0.06)); }
    this.fit = near; this.near = near;
    if this.held.len() < 2 { return; }
    // (Of two things, each wakes the shadow by its own part of it too, or one that's right would seem wrong until the other is)
    for i in 0..this.held.len() {
        if i < this.parts.len() && i != this.picked { continue; }
        // (Thrown by the lamp from where it should be, so turning a thing and rolling the lamp are told apart)
        shade("own", [all[i]], #{ wide: 3.6, right: this.plan.lamp ?? 0.0, blur: 0.15 });
        let own = alike("own", "part" + i, 0.3);
        if i < this.parts.len() { this.parts[i] = own; } else { this.parts.push(own); }
    }
    this.near = (near + this.parts[0] + this.parts[1]) / 3.0;
}
// The nearest way of holding a thing that's right, and how many degrees away it is
fn right_way(i) {
    let best = (); let far = 999.0;
    for way in this.twins[i] { let a = turn_apart(this.held[i], way); if a < far { far = a; best = way; } }
    [best, far]
}
fn lamp_off() { if this.plan.lamp == () { 0.0 } else { abs(this.lamp - this.plan.lamp) } }
fn squeeze_off() { if this.plan.goo { abs(this.squeeze - 1.0) } else { 0.0 } }

// Once the hand lets go: near enough is right, and one thing of two that's right settles into place
fn settle() {
    if this.phase != "turn" { return; }
    this.ready(); this.measure();
    let far = 0.0;
    for i in 0..this.held.len() { far = max(far, this.right_way(i)[1]); }
    let close = far < 11.0 && this.lamp_off() < 0.07 && this.squeeze_off() < 0.11;
    if close || this.fit > 0.93 {
        this.phase = "snap"; this.trek_won(this.stars_now()); this.wait = 0.0; this.push = [0.0, 0.0, 0.0]; this.grab = "";
        sound("snap");
        return;
    }
    if this.held.len() > 1 {
        let one = this.right_way(this.picked);
        if one[1] < 11.0 && one[1] > 0.5 { this.held[this.picked] = one[0]; this.push = [0.0, 0.0, 0.0]; sound("click"); this.measure(); }
    }
}

fn frame_turn() { if this.plan.pair { 45.0 } else { 0.0 } }
fn turn_thing(turn, tilt, roll) {
    let i = this.picked;
    if this.plan.turns == 1 { tilt = 0.0; roll = 0.0; }
    if this.plan.turns == 2 { roll = 0.0; }
    let a = this.frame_turn();
    let at = this.held[i];
    // (As the player sees it, wherever the camera is)
    if a != 0.0 { at = turn_by(turn_by(turn_by(at, -a, 0, 0), turn, tilt, roll), a, 0, 0); } else { at = turn_by(at, turn, tilt, roll); }
    this.held[i] = at;
    this.still = 0.0;
    this.taught = true;
}

/* ---- Time ---- */

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, lets go now)
    if this.grab != "" && fingers().len() == 0 { this.on_release(0.0, 0.0); }
    let seconds = min(seconds, 0.05);
    this.time += seconds;
    if this.talk_frame(seconds) { return true; }
    if this.trek.screen != "play" { return true; }
    this.ready();
    switch this.phase {
        "turn" => {
            let moved = false;
            let two = fingers();
            if two.len() == 2 && this.grab == "turn" {
                // Two fingers turn it as they'd turn a page on a table
                let a = atan(two[1].x - two[0].x, two[1].y - two[0].y) * 57.29578;
                if this.twist != () { let by = a - this.twist; if by > 180.0 { by -= 360.0; } if by < -180.0 { by += 360.0; } this.turn_thing(0.0, 0.0, -by); moved = true; }
                this.twist = a; this.push = [0.0, 0.0, 0.0];
            } else { this.twist = (); }
            let x = 0.0; let y = 0.0; let r = 0.0;
            if held("ArrowLeft") { x -= 1.0; } if held("ArrowRight") { x += 1.0; } if held("ArrowUp") { y -= 1.0; } if held("ArrowDown") { y += 1.0; }
            if held("q") { r -= 1.0; } if held("e") { r += 1.0; }
            if x != 0.0 || y != 0.0 || r != 0.0 {
                this.still += seconds;
                // (Slow at first, for small steps)
                let pace = 26.0 + min(this.quiet, 0.7) * 120.0; this.quiet += seconds;
                this.turn_thing(x * pace * seconds, y * pace * seconds, r * pace * seconds); moved = true;
            } else { this.quiet = 0.0; }
            let slide = 0.0;
            if held("w") || held("d") { slide += 1.0; } if held("s") || held("a") { slide -= 1.0; }
            if slide != 0.0 && this.has_strip() { this.slide_by(slide * 0.3 * seconds); moved = true; }
            if !moved && this.grab == "" && (this.push[0] != 0.0 || this.push[1] != 0.0 || this.push[2] != 0.0) {
                // It goes on a little after a flick
                this.turn_thing(this.push[0] * seconds, this.push[1] * seconds, this.push[2] * seconds);
                let slow = exp(-5.0 * seconds);
                for k in 0..3 { this.push[k] *= slow; if abs(this.push[k]) < 6.0 { this.push[k] = 0.0; } }
                moved = true;
            }
            if moved { this.measure(); this.still = 0.0; }
            else if this.grab == "" && this.still >= 0.0 { this.still += seconds; if this.still > 0.18 { this.still = -1.0; this.settle(); } }
            let step = [0.62, 0.74, 0.85];
            for s in step { if this.was < s && this.near >= s { sound(["warm", "warmer", "warmest"][step.index_of(s)]); } }
            this.was = this.near;
        }
        "snap" => {
            this.wait += seconds;
            let all = true;
            for i in 0..this.held.len() {
                let to = this.right_way(i);
                // (A way that looks right without being one of ours stays as it is)
                if to[1] > 26.0 { continue; }
                if to[1] > 0.05 { this.held[i] = turn_toward(this.held[i], to[0], max(to[1] * 7.0, 8.0) * seconds); all = false; }
            }
            if this.plan.goo { let d = 1.0 - this.squeeze; this.squeeze += limit(d, -seconds, seconds); if abs(d) > 0.004 { all = false; } else { this.squeeze = 1.0; } }
            if this.plan.lamp != () { let d = this.plan.lamp - this.lamp; this.lamp += limit(d, -seconds * 0.5, seconds * 0.5); if abs(d) > 0.002 { all = false; } }
            this.ready(); this.measure();
            if (all || this.wait > 1.2) && this.wait > 0.3 { this.come_alive(); }
        }
        "alive" => { this.wait += seconds; if this.wait > 4.2 { this.phase = "done"; } }
        _ => { this.wait += seconds; }
    }
    // (What's shown of how near it is follows a moment later, so the shadow wakes rather than blinks)
    let to = if this.phase == "turn" { limit((this.near - 0.55) / 0.36, 0.0, 1.0) } else { 1.0 };
    this.shown += (to - this.shown) * min(1.0, seconds * 5.0);
    this.note_frame(seconds);
    true
}
fn stars_now() { max(3 - this.hints, 1) }
fn come_alive() {
    // (The win was kept as soon as it was right, so leaving before the end card doesn't lose it)
    this.phase = "alive"; this.wait = 0.0;
    sound("alive");
    fireworks([this.plan.color, "star", this.plan.color, "star"], 0.42);
}

/* ---- Pressing ---- */

fn has_strip() { this.plan.goo || this.plan.lamp != () }
fn slide_by(by) {
    if this.plan.goo { this.squeeze = limit(this.squeeze + by * 1.3, 0.6, 1.5); } else { this.lamp = limit(this.lamp + by * 1.4, -0.6, 0.6); }
    this.still = 0.0; this.parts = []; this.ready();
}
fn on_press(x, y) {
    if this.talking() || this.trek.screen != "play" { return false; }
    if this.phase == "alive" { if this.wait > 0.6 { this.phase = "done"; return "keep"; } return false; }
    if this.phase != "turn" { return false; }
    this.push = [0.0, 0.0, 0.0];
    this.last = [x, y];
    let h = view_height();
    this.grab = if y > h - 0.15 && this.plan.turns == 3 { "roll" } else if y > h - 0.29 && this.has_strip() { "slide" } else { "turn" };
    if this.grab == "turn" && this.held.len() > 1 { let i = if x < 0.5 { 0 } else { 1 }; if i != this.picked { this.picked = i; sound("tap"); } }
    if this.grab == "slide" { let now = this.strip_at(); if abs(now - x) > 0.09 { this.slide_to(x); } }
    "keep"
}
fn strip_at() { if this.plan.goo { 0.14 + (this.squeeze - 0.6) / 0.9 * 0.72 } else { 0.5 + this.lamp / 0.6 * 0.36 } }
fn slide_to(x) {
    let part = limit((x - 0.14) / 0.72, 0.0, 1.0);
    if this.plan.goo { this.squeeze = 0.6 + part * 0.9; } else { this.lamp = (part - 0.5) * 1.2; }
    this.parts = []; this.ready(); this.measure();
}
fn on_move(x, y) {
    if this.grab == "" || this.phase != "turn" { return false; }
    let dx = x - this.last[0]; let dy = y - this.last[1];
    this.last = [x, y];
    if fingers().len() > 1 { return "keep"; }
    this.ready();
    switch this.grab {
        "turn" => { let by = [dx * 210.0, dy * 210.0]; this.turn_thing(by[0], by[1], 0.0); for k in 0..2 { this.push[k] = limit(this.push[k] * 0.6 + by[k] * 14.0, -260.0, 260.0); } }
        "roll" => { this.turn_thing(0.0, 0.0, dx * 190.0); this.push = [0.0, 0.0, limit(this.push[2] * 0.6 + dx * 190.0 * 14.0, -260.0, 260.0)]; }
        _ => { this.slide_to(x); return "keep"; }
    }
    this.measure();
    "keep"
}
fn on_release(x, y) {
    if this.grab == "" { return false; }
    this.grab = "";
    if abs(this.push[0]) + abs(this.push[1]) + abs(this.push[2]) < 60.0 { this.push = [0.0, 0.0, 0.0]; }
    this.settle();
    this.still = 0.0;
    "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if this.on_map() { return false; }
    if key == "m" || key == "Escape" { return this.on_spot("map"); }
    if this.phase == "alive" { this.phase = "done"; return "keep"; }
    if this.phase == "done" { if key == " " { return this.on_spot("on"); } if key == "r" { return this.on_spot("again"); } return false; }
    if this.phase != "turn" { return false; }
    if key == "h" { return this.on_spot("hint"); }
    if key == " " || key == "Enter" { if this.held.len() > 1 { this.picked = 1 - this.picked; sound("tap"); return "keep"; } return false; }
    let by = switch key { "ArrowLeft" => [-3.0, 0.0, 0.0], "ArrowRight" => [3.0, 0.0, 0.0], "ArrowUp" => [0.0, -3.0, 0.0], "ArrowDown" => [0.0, 3.0, 0.0], "q" => [0.0, 0.0, -3.0], "e" => [0.0, 0.0, 3.0], _ => () };
    if by != () { this.push = [0.0, 0.0, 0.0]; this.turn_thing(by[0], by[1], by[2]); this.ready(); this.measure(); return "keep"; }
    if ["w", "a", "s", "d"].contains(key) && this.has_strip() { return "keep"; }
    false
}

fn spots() {
    if this.talking() { return talk_spots(); }
    let h = view_height();
    if this.on_map() { return this.trek_spots(); }
    if this.phase == "done" { return this.trek_end_spots(); }
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }];
    if this.phase == "turn" { all.push(#{ id: "hint", x: 0.85, y: 0.03, w: 0.12, h: 0.12, label: this.hint_words() }); }
    all
}
fn outlined() { this.hints > 0 || (this.trek.level <= 10) }
fn hint_words() { if this.outlined() { "Help me turn it" } else { "Show the outline" } }
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id == "hint" { sound("tap"); this.help(); return "keep"; }
    // (A shadow that fits already is won, though nobody waited to see it wake)
    if id == "map" { this.settle(); }
    let ended = id == "map" && this.phase == "done" && this.trek.level == 40;
    let done = this.trek_spot(id);
    if ended { this.tell("end"); }
    done
}
// First the outline, then a turn of the way there each time, so nobody stays stuck
fn help() {
    if this.phase != "turn" { return; }
    this.hints += 1;
    sound("idea");
    if this.hints == 1 && this.trek.level > 10 { this.say_so("Fill the chalk line."); return; }
    this.push = [0.0, 0.0, 0.0];
    let worst = 0; let far = -1.0;
    for i in 0..this.held.len() { let a = this.right_way(i)[1]; if a > far { far = a; worst = i; } }
    if far > 11.0 { this.picked = worst; this.held[worst] = turn_toward(this.held[worst], this.right_way(worst)[0], max(far * 0.5, 14.0)); this.say_so("A little more this way."); }
    else if this.squeeze_off() > 0.1 { this.squeeze += (1.0 - this.squeeze) * 0.7; this.say_so(if this.squeeze > 1.0 { "Pull the goo taller." } else { "Press the goo flatter." }); }
    else if this.lamp_off() > 0.06 { this.lamp += (this.plan.lamp - this.lamp) * 0.7; this.say_so("Roll the lamp along."); }
    this.parts = []; this.ready(); this.measure(); this.still = 0.0;
}

fn status() { "" }
fn finished() { false }
fn share() { if this.trek.reached < 2 { return ""; } "I woke " + counted((this.trek.reached - 1), "shadow") + " and won " + counted(this.trek_total(), "star") + "." }

/* ---- The demo ---- */

fn watch_start() { this.trek_away(); }
// How far a thing still is from right as [turn, tilt, roll], in the order they're undone, as the camera sees it
fn to_undo(i) {
    let a = this.frame_turn(); let h = this.held[i];
    if this.plan.turns != 2 { return turn_by(turn_by(turn_by([a, 0.0, 0.0], 0, 0, h[2]), 0, h[1], 0), h[0] - a, 0, 0); }
    // (One that can't be rolled is tilted back first, by however much leaves it upright)
    let best = 0.0; let least = 999.0;
    for step in [3.0, 0.3] { let mid = best; for k in -24..=24 { let now = turn_by(h, 0, mid + k * step, 0); let off = abs(now[1]) + abs(now[2]); if off > 180.0 { off = 360.0 - off; } if off < least { least = off; best = mid + k * step; } } }
    [turn_by(h, 0, best, 0)[0], -best, 0.0]
}
fn next_press() {
    let h = view_height();
    if this.phase == "done" { if this.end_seen != true { this.end_seen = true; return ["wait", 2.5]; } return #{ act: ["spot", "on"], aim: 0.6, rest: 1.0 }; }
    if this.phase != "turn" { return (); }
    if this.end_seen != false { this.end_seen = false; return ["wait", 1.6]; }
    this.push = [0.0, 0.0, 0.0]; this.ready();
    if this.squeeze_off() > 0.03 { return #{ act: ["pull", this.strip_at(), h - 0.22, 0.46, h - 0.22], aim: 0.8, rest: 0.4 }; }
    if this.lamp_off() > 0.02 { return #{ act: ["pull", this.strip_at(), h - 0.22, 0.5 + this.plan.lamp / 0.6 * 0.36, h - 0.22], aim: 0.8, rest: 0.4 }; }
    let i = this.picked;
    if this.held.len() > 1 && this.right_way(i)[1] < 2.0 { i = 1 - i; }
    if this.right_way(i)[1] < 1.0 { return (); }
    let off = this.to_undo(i); let upright = this.plan.turns == 2;
    if abs(off[0]) < 2.0 && abs(off[1]) < 2.0 { let by = limit(-off[2] / 190.0, -0.8, 0.8); return #{ act: ["pull", 0.5 - by / 2.0, h - 0.07, 0.5 + by / 2.0, h - 0.07], aim: 0.7, rest: 0.0 }; }
    // From its own half of the picture, when there are two
    let many = this.held.len() > 1; let least = if many && i == 1 { 0.54 } else { 0.08 }; let most = if many && i == 0 { 0.46 } else { 0.92 };
    let right = -off[0] / 210.0; let down = -off[1] / 210.0;
    let x = limit(0.5 - right / 2.0, least, most); let y = 0.85 - down / 2.0; let to = limit(x + right, 0.04, 0.96);
    let act = if upright { ["pull", x, y, x, y + down, to, y + down] } else if abs(to - x - right) > 0.001 { ["pull", x, y, to, y] } else { ["pull", x, y, to, y, to, y + down] };
    #{ act: act, aim: 0.8, rest: 0.0 }
}

/* ---- Drawing ---- */

// Where the light falls: the middle of the picture on the wall, how wide it's shown, and where the pile hangs
fn wall_y() { 3.35 }
fn wall_wide() { if this.plan.pair { 3.2 } else { 4.0 } }
fn pile_size() { if this.plan.pair { 0.6 } else if this.held.len() > 1 { 0.5 } else { 0.64 } }
fn pile_at(i) {
    let y = if this.has_strip() { 1.36 } else { 1.2 };
    if this.plan.pair { return [2.3, 1.15, 2.3]; }
    if this.held.len() == 1 { return [0.0, y, 2.6]; }
    [[-0.88, y, 2.6], [0.88, y, 2.6]][i]
}
fn look_at_it() {
    if this.plan.pair { camera(8.8, 3.3, 8.8, 0.45, 2.15, 0.45, 26); } else { camera(0, 2.5, 11.6, 0, 2.2, 0, 23.5); }
}
// How the shadow moves once it's awake, as a push to the right and up, and a roll
fn alive_at() {
    if this.phase != "alive" && this.phase != "done" { return [0.0, 0.0, 0.0]; }
    let t = this.wait; let soft = min(t, 1.0);
    let w = sin(t * 4.0);
    let at = switch this.plan.move {
        "hop" => [0.0, abs(sin(t * 5.0)) * 0.2, sin(t * 5.0) * 4.0],
        "run" => [sin(t * 1.6) * -0.2, abs(sin(t * 9.0)) * 0.07, sin(t * 9.0) * 2.5],
        "fly" => [sin(t * 1.3) * 0.12, 0.1 + sin(t * 2.2) * 0.12, sin(t * 1.3) * 5.0],
        "swim" => [sin(t * 1.5) * -0.16, sin(t * 2.6) * 0.08, sin(t * 3.0) * 5.0],
        "sail" => [sin(t * 1.2) * 0.12, sin(t * 2.4) * 0.05, sin(t * 2.0) * 6.0],
        "spin" => [0.0, 0.0, t * 40.0],
        "dance" => [sin(t * 3.0) * 0.1, abs(w) * 0.08, sin(t * 3.0) * 8.0],
        "wag" => [0.0, abs(sin(t * 3.0)) * 0.03, sin(t * 6.0) * 2.5],
        _ => [0.0, sin(t * 2.0) * 0.03, sin(t * 2.2) * 3.0]
    };
    for k in 0..3 { at[k] *= soft; }
    at
}

fn draw_room(land) {
    let look = content("lands")[land];
    if model("room" + land) {
        let wall = look.wall; let trim = look.trim;
        solid_block(#{ x: 0, y: 3, z: -0.25, w: 26, h: 12, d: 0.5, color: wall });
        solid_block(#{ x: 0, y: -1.25, z: 4, w: 26, h: 3, d: 14, color: look.floor, look: look.floor_look });
        // (Only a hair above the wall, so shadows lie flat on both)
        if look.paper == "stripes" { for i in 0..17 { solid_block(#{ x: (i - 8) * 0.8, y: 3, z: 0.0, w: 0.34, h: 12, d: 0.02, color: mix(wall, "#ffffff", 0.07) }); } }
        if look.paper == "boards" { for i in 0..12 { solid_block(#{ x: (i - 5.5) * 1.05, y: 3, z: 0.0, w: 1.02, h: 12, d: 0.05, round: 0.025, color: mix(wall, if i % 2 == 0 { "#ffffff" } else { "#1a1030" }, 0.03 + luck(i) * 0.06) }); } }
        if look.paper == "bricks" { solid_block(#{ x: 0, y: 3, z: -0.02, w: 14, h: 12, d: 0.06, color: wall, look: "stone" }); }
        solid_block(#{ x: 0, y: 0.95, z: 0.08, w: 14, h: 0.16, d: 0.16, round: 0.03, color: trim });
        solid_block(#{ x: 0, y: 0.1, z: 0.03, w: 14, h: 1.7, d: 0.1, color: mix(wall, "#1a1030", 0.35) });
        switch land {
            0 => {
                // The bedroom: a window on the night, a bed's end, and blocks
                solid_block(#{ x: -2.1, y: 4.95, z: 0.05, w: 1.1, h: 1.5, d: 0.12, round: 0.05, color: "#efe6ff" });
                solid_block(#{ x: -2.1, y: 4.95, z: 0.1, w: 0.92, h: 1.32, d: 0.1, color: "#22357c", look: "glow" });
                solid_ball(#{ x: -2.0, y: 5.25, z: 0.16, w: 0.34, h: 0.34, d: 0.06, color: "#fff3c4", look: "glow" });
                solid_block(#{ x: -2.1, y: 4.95, z: 0.17, w: 0.06, h: 1.32, d: 0.05, color: "#efe6ff" }); solid_block(#{ x: -2.1, y: 4.95, z: 0.17, w: 0.92, h: 0.06, d: 0.05, color: "#efe6ff" });
                solid_block(#{ x: 2.35, y: 0.7, z: 1.0, w: 1.4, h: 0.9, d: 1.8, round: 0.2, color: "#7a5cc8" }); solid_block(#{ x: 2.35, y: 1.25, z: 0.9, w: 1.3, h: 0.36, d: 1.5, round: 0.17, color: "#ff9fb8" });
                solid_block(#{ x: -1.75, y: 0.5, z: 1.2, w: 0.5, h: 0.5, d: 0.5, round: 0.05, turn: 20, color: "#ff7a6b" }); solid_block(#{ x: -2.2, y: 0.5, z: 1.3, w: 0.5, h: 0.5, d: 0.5, round: 0.05, turn: -14, color: "#ffd166" }); solid_block(#{ x: -1.95, y: 1.0, z: 1.2, w: 0.46, h: 0.46, d: 0.46, round: 0.05, turn: 40, color: "#6ecbf5" });
            }
            1 => {
                // The attic: beams, a trunk, and a coil of rope
                solid_block(#{ x: -2.35, y: 4.9, z: 0.4, w: 0.36, h: 5, d: 0.5, roll: 38, color: "#7a669c", look: "wood" }); solid_block(#{ x: 2.35, y: 4.9, z: 0.4, w: 0.36, h: 5, d: 0.5, roll: -38, color: "#7a669c", look: "wood" });
                solid_block(#{ x: 2.05, y: 0.62, z: 1.0, w: 1.2, h: 0.7, d: 0.8, round: 0.05, turn: -12, color: "#4a80c4", look: "wood" }); solid_can(#{ x: 2.05, y: 0.98, z: 1.0, w: 0.8, h: 1.2, turn: -12, roll: 90, color: "#5a94da", look: "wood" });
                for x in [-0.4, 0.4] { solid_block(#{ x: 2.05 + x, y: 0.82, z: 1.0 + x * 0.2, w: 0.1, h: 1.14, d: 0.86, turn: -12, round: 0.03, color: "#e8b04a" }); }
                for i in 0..4 { solid_can(#{ x: -1.95, y: 0.35 + i * 0.15, z: 1.2, w: 0.95 - i * 0.07, h: 0.16, round: 0.075, color: if i % 2 == 0 { "#d8cfee" } else { "#b8abd8" } }); }
            }
            2 => {
                // The garden shed: a shelf of pots, a can for watering, and a bush
                solid_block(#{ x: -2.15, y: 4.75, z: 0.35, w: 1.2, h: 0.08, d: 0.5, color: "#a56fb8", look: "wood" });
                for i in 0..2 { let x = -2.35 + i * 0.46; solid_can(#{ x: x, y: 4.96, z: 0.36, w: 0.26, h: 0.34, top: 1.35, round: 0.03, color: ["#e2694a", "#58b8f0"][i] }); solid_ball(#{ x: x, y: 5.28, z: 0.36, w: 0.42, h: 0.42, color: "#6fc05a", look: "grass" }); }
                solid_can(#{ x: 2.05, y: 0.75, z: 1.1, w: 0.75, h: 0.8, top: 0.8, round: 0.06, color: "#4fb8b0" }); solid_can(#{ x: 1.58, y: 0.9, z: 1.1, w: 0.16, h: 0.72, roll: -50, round: 0.04, color: "#4fb8b0" }); solid_can(#{ x: 1.34, y: 1.1, z: 1.1, w: 0.3, h: 0.1, roll: -50, color: "#f2c14e" });
                solid_can(#{ x: -1.95, y: 0.65, z: 1.1, w: 0.62, h: 0.66, top: 1.35, round: 0.05, color: "#e2694a" }); for i in 0..5 { solid_ball(#{ x: -1.95 + sin(i * 1.26) * 0.25, y: 1.2 + (i % 2) * 0.2, z: 1.1 + cos(i * 1.26) * 0.25, size: 0.44, color: "#6fc05a", look: "grass" }); }
            }
            _ => {
                // The little theater: red curtains, tied with gold
                for s in [-1, 1] { for i in 0..4 { solid_can(#{ x: s * (1.92 + i * 0.28), y: 3, z: 0.3 + (i % 2) * 0.14, w: 0.38, h: 12, color: if i % 2 == 0 { "#d4294c" } else { "#a81d3e" } }); } solid_can(#{ x: s * 2.2, y: 1.6, z: 0.5, w: 1.0, h: 0.12, round: 0.05, color: "#f2c14e" }); }
                for i in 0..7 { solid_ball(#{ x: (i - 3) * 0.76, y: 5.65, z: 0.55, w: 0.92, h: 1.0, d: 0.4, color: if i % 2 == 0 { "#d4294c" } else { "#b82245" } }); solid_ball(#{ x: (i - 3) * 0.76, y: 5.16, z: 0.6, size: 0.13, color: "#f2c14e" }); }
            }
        }
        end_model();
    }
    solid_model("room" + land, #{ x: 0 });
}
fn draw_corner(land) {
    let look = content("lands")[land];
    if model("corner" + land) {
        let wall = look.wall;
        solid_block(#{ x: 6, y: 3, z: -0.25, w: 13, h: 12, d: 0.5, color: wall }); solid_block(#{ x: -0.25, y: 3, z: 6, w: 0.5, h: 12, d: 13, color: mix(wall, "#1a1030", 0.12) });
        for i in 0..14 { solid_block(#{ x: 0.35 + i * 0.7, y: 3, z: 0.0, w: 0.3, h: 12, d: 0.02, color: mix(wall, "#ffffff", 0.06) }); solid_block(#{ x: 0.0, y: 3, z: 0.35 + i * 0.7, w: 0.02, h: 12, d: 0.3, color: mix(wall, "#ffffff", 0.05) }); }
        solid_block(#{ x: 6, y: -1.3, z: 6, w: 14, h: 3, d: 14, color: look.floor, look: look.floor_look });
        solid_block(#{ x: 6, y: 0.6, z: 0.08, w: 13, h: 0.16, d: 0.16, round: 0.03, color: look.trim }); solid_block(#{ x: 0.08, y: 0.6, z: 6, w: 0.16, h: 0.16, d: 13, round: 0.03, color: look.trim });
        for i in 0..4 { solid_can(#{ x: 4.6 + i * 0.32, y: 3, z: 0.3 + (i % 2) * 0.14, w: 0.42, h: 12, color: if i % 2 == 0 { "#b3203f" } else { "#8f1734" } }); solid_can(#{ x: 0.3 + (i % 2) * 0.14, y: 3, z: 4.6 + i * 0.32, w: 0.42, h: 12, color: if i % 2 == 0 { "#b3203f" } else { "#8f1734" } }); }
        end_model();
    }
    solid_model("corner" + land, #{ x: 0 });
}
fn draw_lamp(x, y, z, turn, land) {
    if model("lamp") {
        // A lantern: a glass with a flame in it, between a foot and a cap
        solid_can(#{ y: -0.36, w: 0.5, h: 0.12, top: 0.8, round: 0.03, color: "#e8b04a" }); solid_can(#{ y: -0.27, w: 0.34, h: 0.08, round: 0.02, color: "#b9782e" });
        solid_ball(#{ y: -0.04, w: 0.42, h: 0.46, color: "#ffd98a", look: "glow" });
        for i in 0..4 { solid_block(#{ x: sin(i * 1.571 + 0.78) * 0.2, z: cos(i * 1.571 + 0.78) * 0.2, y: -0.03, w: 0.035, h: 0.46, d: 0.035, round: 0.01, color: "#b9782e" }); }
        solid_can(#{ y: 0.24, w: 0.46, h: 0.16, top: 0.45, round: 0.02, color: "#e8b04a" }); solid_ball(#{ y: 0.36, size: 0.1, color: "#e8b04a" });
        for i in 0..7 { let a = i * 0.52 - 1.57; solid_ball(#{ x: sin(a) * 0.15, y: 0.4 + cos(a) * 0.13, size: 0.045, color: "#b9782e" }); }
        end_model();
    }
    solid_model("lamp", #{ x: x, y: y, z: z, turn: turn });
}

fn draw() {
    if this.on_map() { this.draw_map(); this.draw_talk(); return; }
    this.ready();
    let land = land_of(this.trek.level);
    let look = content("lands")[land];
    this.look_at_it();
    let glow = this.shown;
    let awake = this.phase == "alive" || this.phase == "done";
    let bright = if awake { min(this.wait, 1.0) } else { 0.0 };
    // The room is dim, so what the lamp lights stands out
    sunlight(-0.45, 0.7, 0.75, 0.35 + bright * 0.15);
    dark(#{ color: look.dusk, much: 1, x: 0, z: 0, wide: 40, deep: 40, lamps: [[if this.plan.pair { 4 } else { 0 }, if this.plan.pair { 4 } else { 4.6 }, 6, "#ffca80a0"]] });
    if this.plan.pair { draw_corner(land); } else { draw_room(land); }

    // The pile, which moves as its shadow does
    let go_to = this.alive_at();
    let size = this.pile_size();
    let lean = if this.plan.pair { 0.0 } else { 20.0 };
    let all = [];
    let more = [];
    for i in 0..this.held.len() {
        let at = this.pile_at(i);
        let seen = this.held[i];
        let shade_at = this.placed("thing" + i, i, seen, 0.0);
        if awake { seen = turn_by(seen, 0, 0, go_to[2]); shade_at.turn = seen[0]; shade_at.tilt = seen[1]; shade_at.roll = seen[2]; let c = cos(go_to[2] / 57.29578); let s = sin(go_to[2] / 57.29578); let x = shade_at.x; let y = shade_at.y; shade_at.x = x * c + y * s + go_to[0]; shade_at.y = y * c - x * s + go_to[1]; }
        all.push(shade_at);
        let show = turn_by(seen, 0, lean, 0);
        let bob = wave(0.8, i * 2.0) * 0.03 + go_to[1] * size;
        solid_model("thing" + i, #{ x: at[0] + go_to[0] * size, y: at[1] + bob, z: at[2], turn: show[0], tilt: show[1], roll: show[2], size: size });
        if this.held.len() > 1 && this.phase == "turn" { solid_can(#{ x: at[0], y: at[1] - 0.78, z: at[2], w: 0.9, h: 0.05, round: 0.02, color: if i == this.picked { "#f2b84b" } else { "#6f668c" }, look: if i == this.picked { "jelly" } else { "plain" } }); }
    }
    // What joins it on the wall once it's awake
    if awake {
        let i = 0;
        for w in this.plan.joins {
            extra_model(w[0]);
            let t = limit((this.wait - 0.5 - i * 0.35) * 2.2, 0.0, 1.0);
            if t > 0.0 {
                let drift = switch w[0] { "wave" => [sin(this.wait * 1.4 + i) * 0.12, sin(this.wait * 2.5 + i) * 0.03], "cloud" => [this.wait * 0.05, 0.0], "gull" => [this.wait * -0.09, sin(this.wait * 3.0 + i) * 0.06], "ball" | "smoke" | "note" | "heart" => [sin(this.wait * 2.0 + i) * 0.05, this.wait * 0.05], "mouse" | "fish" => [this.wait * -0.09, abs(sin(this.wait * 8.0)) * 0.04], _ => [0.0, 0.0] };
                (if this.plan.pair && i % 2 == 1 { more } else { all }).len();
                let one = #{ model: "with " + w[0], x: w[1] + drift[0], y: w[2] + drift[1], z: 0.3, size: w[3] * t * (2.0 - t), roll: sin(this.wait * 2.2 + i * 2.0) * 7.0 };
                if this.plan.lamp != () { one.x += this.lamp * 0.3; }
                all.push(one);
            }
            i += 1;
        }
    }
    let how = #{ wide: 3.6, right: this.lamp, blur: 0.15 };
    shade("now", all, how);
    let wide = this.wall_wide();
    let light = mix("#ffdca6", "#fff0cf", glow);
    let ink = mix("#17102c", this.plan.color, if awake { 0.35 + bright * 0.65 } else { glow * 0.45 });
    let y = this.wall_y();
    let mid = if this.plan.pair { 1.62 } else { 0.0 };
    let one = #{ shade: "now", x: mid, y: y, z: 0, wide: wide, reach: wide * 0.5, color: light, bright: 1.25, soft: 0.075 - glow * 0.05, ink: fade(ink, if awake { 0.55 + bright * 0.4 } else { 0.35 + glow * 0.3 }), thick: 0.018 };
    let chalk = this.outlined() && !awake;
    if chalk { one.outline = "goal"; one.line = "#ffffffd0"; }
    beam(one);
    if this.plan.pair {
        shade("now2", all, #{ wide: 3.6, turn: 90, blur: 0.15 });
        one.shade = "now2"; one.x = 0; one.z = mid; one.turn = 90;
        if chalk { one.outline = "goal2"; }
        beam(one);
    }
    if this.plan.pair { draw_lamp(1.7, 0.75, 4.6, 0, land); draw_lamp(4.6, 0.75, 1.7, 90, land); }
    else { draw_lamp(this.lamp * 1.7, 0.52, 3.9, this.lamp * 40.0, land); }
    // Dust in the light
    for i in 0..16 {
        let a = this.time * (0.05 + luck(i) * 0.05) + luck(i + 30) * 9.0;
        let part = (a - a.floor());
        let x = sin(i * 2.4 + this.time * 0.11) * 1.3; let up = 1.0 + part * 2.6;
        solid_ball(#{ x: x + if this.plan.pair { 2.2 } else { 0.0 }, y: up + sin(this.time * 0.4 + i) * 0.2, z: 2.6 - part * 2.2 + if this.plan.pair { 0.6 } else { 0.0 }, size: 0.016 + luck(i + 9) * 0.016, color: fade("#ffe9b8", 0.75 * sin(part * 3.1416)), look: "glow" });
    }

    this.draw_face(this.plan.eye, all[0], glow, awake, false);
    if this.plan.pair && this.plan.eye2 != () { this.draw_face(this.plan.eye2, all[0], glow, awake, true); }
    this.draw_words(look, land);
    this.draw_note(0.24);
    this.draw_talk();
}

// The shadow opens its eyes as it gets near
fn draw_face(eye, first, glow, awake, side) {
    if eye == () || glow < 0.35 { return; }
    let go_to = this.alive_at();
    let c = cos(go_to[2] / 57.29578); let s = sin(go_to[2] / 57.29578);
    let scale = this.wall_wide() / 3.6;
    let x = eye[0] * c + eye[1] * s + go_to[0]; let y = eye[1] * c - eye[0] * s + go_to[1];
    let at = if this.plan.pair { if side { on_screen(0.0, this.wall_y() + y * scale, 1.62 - x * scale) } else { on_screen(1.62 + x * scale, this.wall_y() + y * scale, 0.0) } } else { on_screen(x * scale, this.wall_y() + y * scale, 0.0) };
    if at == () { return; }
    let size = eye[2] * scale * (if this.plan.pair { 0.2 } else { 0.235 }) * 2.1;
    // (Two eyes, whose lids lift with how near it is)
    let open = if awake { 1.0 } else { limit((glow - 0.35) / 0.6, 0.0, 1.0) };
    let blink = if awake && (this.wait * 0.7) % 1.0 > 0.93 { 0.1 } else { 1.0 };
    let r = size * 0.23;
    for k in [-1.0, 1.0] {
        let ex = at.x + k * size * 0.29 * (if this.plan.pair { 0.85 } else { 1.0 }); let ey = at.y;
        let h = max(r * 2.0 * open * blink, 0.004);
        glow(ex - r * 1.8, ey - r * 1.8, r * 3.6, r * 3.6, 0.6, fade("#fff2c8", 0.35 * open));
        plain_oval(ex - r, ey - h / 2.0, r * 2.0, h, "#fffaf0");
        if open * blink > 0.4 { let look_x = sin(this.time * 0.9) * r * 0.35; let p = r * 1.15; plain_oval(ex - p / 2.0 + look_x, ey - min(p, h) / 2.0, p, min(p, h), "#22163a"); plain_oval(ex + look_x, ey - p * 0.32, p * 0.3, p * 0.3, "#ffffff"); }
    }
    if awake { let w = size * 0.2; tube([[at.x - w, at.y + size * 0.3], [at.x - w * 0.55, at.y + size * 0.365], [at.x, at.y + size * 0.39], [at.x + w * 0.55, at.y + size * 0.365], [at.x + w, at.y + size * 0.3]], size * 0.06, "#22163a"); }
}

fn draw_words(look, land) {
    let h = view_height();
    if this.phase == "done" {
        this.draw_trek_end(#{ title: this.plan.name, good: true, stars: this.stars_now(), goo: this.plan.color, mood: "joy" });
        return;
    }
    for b in this.spots() {
        if b.id == "map" { draw_map_button(b); }
        if b.id == "hint" { rect(b.x, b.y, b.w, b.h, 0.04, paint("button")); draw_bulb(b.x + b.w / 2.0, b.y + b.h / 2.0); }
    }
    let name = if this.phase == "alive" { this.plan.name } else { this.trek_name() };
    rect(0.26, 0.045, 0.48, 0.09, 0.045, paint("shade"));
    text(name, 0.5, 0.092, fits(name, 0.42, 0.05), paint("light"));
    if this.phase != "turn" { return; }
    if this.has_strip() {
        let y = h - 0.245;
        let x = this.strip_at();
        rect(0.1, y - 0.012, 0.8, 0.03, 0.015, paint("shade"));
        if this.plan.goo {
            // Flat at one end, tall at the other
            rect(0.03, y - 0.004, 0.055, 0.015, 0.007, "#ffffffc0"); rect(0.922, y - 0.032, 0.026, 0.07, 0.013, "#ffffffc0");
            goo(#{ name: "knob", x: x - 0.045, y: y - 0.045, w: 0.09, h: 0.09, color: "#5fd9c4", mood: "happy" });
        } else {
            rect(x - 0.05, y - 0.042, 0.1, 0.09, 0.035, paint("button")); sign("sun", x - 0.03, y - 0.027, 0.06, 0.06, "#fffbe8");
            sign("arrow", 0.035, y - 0.02, 0.045, 0.045, "#ffffffb0", 180); sign("arrow", 0.92, y - 0.02, 0.045, 0.045, "#ffffffb0", 0);
        }
    }
    if this.plan.turns == 3 {
        // A wheel under the thumb: it rolls the thing
        let y = h - 0.135;
        rect(0.1, y, 0.8, 0.095, 0.045, paint("shade"));
        let turn = this.held[this.picked][2] + this.held[this.picked][0] * 0.0;
        for i in 0..17 {
            let a = ((i * 10.0 + turn) % 170.0 + 170.0) % 170.0 - 85.0;
            let x = 0.5 + sin(a / 57.29578) * 0.37; let c = cos(a / 57.29578);
            rect(x - 0.006 * c - 0.002, y + 0.018, 0.004 + 0.012 * c, 0.059, 0.006, fade("#ffe2b0", 0.25 + 0.6 * c));
        }
        draw_turning(0.052, y + 0.047, -1.0); draw_turning(0.948, y + 0.047, 1.0);
    }
    if !this.taught && !this.talking() {
        let t = this.time % 2.4 / 2.4; let x = 0.3 + 0.4 * (t * t * (3.0 - 2.0 * t)); let y = h - 0.42;
        glow(x - 0.07, y - 0.07, 0.14, 0.14, 0.7, "#ffe2a0b0"); ring(x - 0.035, y - 0.035, 0.07, 0.07, 0.009, fade("#ffffff", 1.0 - t * 0.7));
        hint("Slide to turn it", h - if this.plan.turns == 3 { 0.32 } else { 0.09 });
    }
}
fn draw_bulb(x, y) { oval(x - 0.03, y - 0.04, 0.06, 0.06, "#fffbe8"); rect(x - 0.014, y + 0.014, 0.028, 0.022, 0.005, "#fffbe8"); plain_rect(x - 0.012, y + 0.021, 0.024, 0.004, "#c98a2a"); }
fn draw_turning(x, y, side) {
    let points = []; for i in 0..7 { let a = (i * 34.0 - 100.0) / 57.29578 * side; points.push([x + sin(a) * 0.026, y - cos(a) * 0.026]); }
    tube(points, 0.009, "#ffffffc8");
    let a = 118.0 / 57.29578 * side;
    sign("arrow", x + sin(a) * 0.026 - 0.015, y - cos(a) * 0.026 - 0.015, 0.03, 0.03, "#ffffffc8", if side > 0.0 { 200 } else { -20 });
}

fn draw_map() {
    let land = this.trek.page;
    let look = content("lands")[land];
    camera(0, 2.5, 11.6, 0, 2.16, 0, 22.5);
    sunlight(-0.45, 0.7, 0.75, 0.4);
    dark(#{ color: look.dusk, much: 0.8, x: 0, z: 0, wide: 40, deep: 40, lamps: [[0, 4.6, 7, "#ffca80a0"]] });
    draw_room(land);
    extra_model("ball");
    shade("map", [#{ model: "with ball", x: 9 }], #{ wide: 3.6 });
    beam(#{ shade: "map", x: 0, y: 2.6, z: 0, wide: 6, reach: 3.0, color: "#ffe0b0", bright: 0.8 });
    draw_lamp(0, 0.62, 3.9, 0, land);
    this.draw_trek();
}
