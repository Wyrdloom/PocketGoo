// Goo Doodle: draw somebody, and they come alive among everyone else you've drawn.
// `screen` is "home" (one of the four homes), "homes" (choosing one), "draw", or "wake" (somebody comes off the paper).
// Each goo in `goos` has its `face` and what the engine saw in it (`look`: legs, wings, size). Its drawing, as strokes, is in
// `art0` to `art3`, one for each home, by its id: a script's value only holds so many letters. `live` is where those at home are now and what they're up to, by id.

fn theme() { #{ button: "go", star: "sun", shade: "deep" } }

fn start(puzzle) {
    #{ screen: "home", home: 0, goos: [], art0: #{}, art1: #{}, art2: #{}, art3: #{}, next_id: 1, drawn: 0, live: #{}, picked: -1, moving: -1, gone: (), opened: 1, note: "", note_time: 0.0,
       lines: [], face: (), editing: -1, back: [], line: [], tool: "line", color: 4, size: 1, mirror: false, stamps: false, stamp: "", idea: "", ask_face: false,
       pen: false, cursor: [0.5, 0.5], inking: false, waking: 0.0, awake: (), time: 0.0, told: [], talk: [] }
}

/* ---- Helpers ---- */

fn colors() { content("colors") }
fn homes() { content("homes") }
fn paper() { #{ x: 0.045, y: 0.135, size: 0.91 } }
fn all_lines() { let all = ""; for l in this.lines { all += " " + l; } all }
fn letters_in(list) { let n = 0; for l in list { n += l.len() + 1; } n }
fn lines_of(g) { this["art" + g.home]["" + g.id] ?? "" }
fn keep_lines(g, lines) { let art = this["art" + g.home]; art["" + g.id] = lines; this["art" + g.home] = art; }
fn drop_lines(g) { let art = this["art" + g.home]; art.remove("" + g.id); this["art" + g.home] = art; }
fn goo_at(id) { for g in this.goos { if g.id == id { return g; } } () }
fn those_in(home) { this.goos.filter(|g| g.home == home) }
fn is_open(home) { home < this.opened }
fn say(words) { this.note = words; this.note_time = 2.6; }

/* ---- What somebody is like, from how they were drawn ---- */

// How they get around: "fly", "run", "stomp", "walk", or "hop"
fn way_of(look) {
    if look.wings > 1 { "fly" } else if look.w * look.h > 0.42 { "stomp" } else if look.legs > 1 { if look.leg > look.h * 0.36 { "run" } else { "walk" } } else { "hop" }
}
fn pace_of(look) { switch way_of(look) { "fly" => 2.3, "run" => 3.4, "stomp" => 1.1, "walk" => 1.6, _ => 1.4 } }
fn traits(look) {
    switch way_of(look) {
        "fly" => "Has wings, so flies wherever it likes.",
        "stomp" => "So big that the ground shakes a little.",
        "run" => "Long legs. Runs everywhere.",
        "walk" => if look.legs > 3 { "Lots of legs, all of them busy." } else { "Likes a good walk." },
        _ => if look.w > look.h * 1.7 { "Long and low. Boings along happily." } else { "No legs? No problem. It hops." }
    }
}
fn voice(look) { let big = look.w * look.h; if big > 0.36 { "low" } else if big > 0.15 { "middle" } else { "high" } }

/* ---- Living ---- */

fn somewhere(home, i) {
    let h = homes()[home];
    let x = h.walk[0] + random() * (h.walk[2] - h.walk[0]);
    let z = h.walk[1] + random() * (h.walk[3] - h.walk[1]);
    let at = in_view(x, z, h);
    [dry(at[0], at[1], h), at[1]]
}
// Where to stand beside the water rather than in it, on the side toward the middle
fn dry(x, z, h) {
    for w in h.avoid { let dz = z - w[1]; let half = w[2] * w[2] - dz * dz; if half > 0.0 { half = half.sqrt(); if abs(x - w[0]) < half { return if w[0] > 22.0 { w[0] - half } else { w[0] + half }; } } }
    x
}
fn arrive(home) {
    this.home = home; this.live = #{}; this.picked = -1;
    let i = 0;
    for g in this.those_in(home) { let at = somewhere(home, i); this.live["" + g.id] = new_life(at); i += 1; }
}
fn new_life(at) { #{ x: at[0], z: at[1], to: (), does: "look", left: 0.5 + random() * 2.0, up: 0.0, turn: 0.0, hop: 0.0, glad: 0.0, friend: -1 } }

fn live_on(seconds) {
    let here = this.those_in(this.home);
    let h = homes()[this.home];
    for g in here {
        let key = "" + g.id;
        let a = this.live[key] ?? new_life(somewhere(this.home, 0));
        let look = g.look;
        let way = way_of(look);
        a.left -= seconds;
        a.glad = max(a.glad - seconds, 0.0);
        if a.to != () {
            let dx = a.to[0] - a.x;
            let dz = a.to[1] - a.z;
            let far = distance(a.to[0], a.to[1], a.x, a.z);
            let pace = pace_of(look) * if a.does == "come" { 1.7 } else { 1.0 };
            if far < 0.15 || a.left < -9.0 {
                a.to = ();
                let was = a.does;
                a.does = "look"; a.left = 1.0 + random() * 3.0;
                if was == "nap" { a.does = "asleep"; a.left = 7.0 + random() * 6.0; }
                if was == "friend" { a.does = "play"; a.left = 3.2; a.glad = 3.2; }
            } else {
                let step = min(pace * seconds, far);
                a.x += dx / far * step;
                a.z += dz / far * step;
                // (Around the water)
                if way != "fly" { a.x = dry(a.x, a.z, h); }
                a.turn = limit(dx / max(abs(dz), 0.4) * 40.0, -52.0, 52.0);
                let last = a.hop;
                a.hop += seconds * switch way { "stomp" => 1.5, "hop" => 2.1, _ => 3.0 };
                if way == "stomp" && a.hop.to_int() > last.to_int() { shake(0.12); }
            }
        } else if a.left <= 0.0 {
            let what = random(10);
            a.to = somewhere(this.home, 0);
            a.does = "walk";
            a.friend = -1;
            if what == 0 { a.does = "nap"; a.to = [h.nap[0] + random() * 2.0 - 1.0, h.nap[1] + random() * 1.4]; }
            else if what < 4 && here.len() > 1 {
                // Off to see somebody who isn't asleep
                let other = pick(here);
                let b = this.live["" + other.id];
                if other.id != g.id && b != () && b.does != "asleep" && b.does != "nap" {
                    let side = if a.x < b.x { -1.0 } else { 1.0 };
                    a.does = "friend"; a.friend = other.id; a.to = in_view(b.x + side * (look.w + other.look.w) * 1.9, b.z + 0.1, h);
                    b.to = (); b.does = "wait"; b.left = 6.0; b.friend = g.id;
                    this.live["" + other.id] = b;
                }
            }
            a.left = 0.0;
        }
        if a.does == "play" && a.friend >= 0 {
            let b = this.live["" + a.friend];
            if b != () {
                a.turn = if b.x > a.x { 34.0 } else { -34.0 };
                if b.does == "wait" { b.does = "play"; b.left = a.left; b.glad = a.left; b.turn = -a.turn; this.live["" + a.friend] = b; this.now_friends(g.id, a.friend); }
            }
        } else if a.to == () && a.does != "asleep" { a.turn *= 1.0 - min(seconds * 2.0, 1.0); }
        a.up = glide("up" + key, if way == "fly" && a.does != "asleep" { if a.to != () { 1.7 } else { 0.7 } } else { 0.0 });
        this.live[key] = a;
    }
}
fn now_friends(a, b) { for i in 0..this.goos.len() { let g = this.goos[i]; if g.id == a { g.friend = b; this.goos[i] = g; } else if g.id == b && g.friend == -1 { g.friend = a; this.goos[i] = g; } } }

// Somebody was tapped: they say hello in a way of their own
fn greet(id) {
    let g = this.goo_at(id);
    let a = this.live["" + id];
    if a == () { return; }
    if a.does == "asleep" { this.say(g.name + " wakes up and stretches."); }
    a.does = "hello"; a.left = 2.0; a.glad = 2.0; a.to = ();
    this.live["" + id] = a;
    this.picked = id;
    sound(voice(g.look));
}
// Everybody comes to see what's there
fn call_over(x, z) {
    let i = 0;
    let h = homes()[this.home];
    for g in this.those_in(this.home) {
        let a = this.live["" + g.id];
        if a == () { continue; }
        let way = i * 2.4;
        let off = 1.1 + 0.35 * i;
        a.does = "come"; a.left = 0.0;
        a.to = in_view(x + way.cos() * off, z + way.sin() * off * 0.6, h);
        this.live["" + g.id] = a;
        i += 1;
    }
    if i > 0 { sound("call"); }
}

/* ---- Drawing ---- */

fn open_paper(id) {
    this.screen = "draw"; this.editing = id; this.back = []; this.line = []; this.stamps = false; this.stamp = ""; this.ask_face = false; this.pen = false; this.inking = false; this.picked = -1;
    if id < 0 { this.lines = []; this.face = (); this.idea = ""; } else { let g = this.goo_at(id); this.lines = this.lines_of(g).split(" "); this.face = g.face; this.idea = ""; }
}
// What Undo goes back to: how many strokes there were, the face, and any strokes cleaned away
fn remember() { this.back.push([this.lines.len(), this.face, ()]); if this.back.len() > 60 { this.back.remove(0); } }
fn add_stroke(points) {
    if points.len() == 0 { return; }
    let s = stroke(this.tool, this.color, [1, 4, 8][this.size], points);
    if this.mirror { s = s.sub_string(0, 1).to_upper() + s.sub_string(1); }
    if letters_in(this.lines) + s.len() > 1200 { this.say("This paper is full. Time to wake it up!"); sound("no"); return; }
    this.remember();
    this.lines.push(s);
    sound(if this.tool == "erase" { "rub" } else { "ink" });
}
fn undo_line() { if this.back.len() == 0 { return false; } let was = this.back.pop(); if was[2] != () { this.lines = was[2]; } else { this.lines.truncate(was[0]); } this.face = was[1]; sound("undo"); true }

// A face goes where the paper is touched, and a stamp is drawn there
fn put_stamp(x, y) {
    let size = [0.18, 0.28, 0.4][this.size];
    if this.stamp.starts_with("face") { if this.face == () { this.remember(); } this.face = #{ x: x, y: y, size: size, eyes: ["round", "one", "slits"][parse_int(this.stamp.sub_string(4, 1))] }; return; }
    let more = [];
    for part in content("stamps")[this.stamp] {
        let points = [];
        for p in part[3] { points.push([x + p[0] * size, y + p[1] * size]); }
        more.push(stroke(part[0], part[1], min(part[2] + this.size, 9), points));
    }
    if letters_in(this.lines) + letters_in(more) > 1200 { this.say("This paper is full. Time to wake it up!"); sound("no"); return; }
    this.remember();
    this.lines += more;
}
fn on_paper(x, y) { let p = paper(); [(x - p.x) / p.size, (y - p.y) / p.size] }
fn off_paper(at) { at[0] < -0.01 || at[1] < -0.01 || at[0] > 1.01 || at[1] > 1.01 }

fn on_press(x, y) {
    if this.talking() { return false; }
    if this.screen == "draw" && !this.ask_face {
        let at = on_paper(x, y);
        if off_paper(at) { return false; }
        this.pen = false;
        if this.stamp != "" { this.put_stamp(at[0], at[1]); sound("ink"); return true; }
        this.line = [at];
        return true;
    }
    if this.screen == "home" {
        // (With somebody's card open, a tap beside it closes that)
        if this.picked >= 0 { this.picked = -1; return true; }
        this.aim();
        ground(this.home);
        let at = land_seen("home" + this.home, x, y);
        if at != () { this.call_over(at.x, at.z); }
        return true;
    }
    false
}
fn on_move(x, y) {
    if this.screen != "draw" || this.ask_face { return false; }
    let at = on_paper(x, y);
    at = [limit(at[0], 0.0, 1.0), limit(at[1], 0.0, 1.0)];
    if this.stamp != "" { if this.stamp.starts_with("face") && this.face != () { this.face.x = at[0]; this.face.y = at[1]; } return true; }
    if this.line.len() == 0 { return false; }
    this.add_point(at);
    true
}
fn add_point(at) { let last = this.line[this.line.len() - 1]; if distance(last[0], last[1], at[0], at[1]) > 0.006 && this.line.len() < 1500 { this.line.push(at); } }
fn on_release(x, y) {
    if this.line.len() == 0 { return "keep"; }
    let points = this.line;
    this.line = [];
    this.add_stroke(points);
    "keep"
}

/* ---- Coming alive ---- */

fn wake() {
    let look = drawing_look(this.all_lines(), colors());
    if look == () || look.w + look.h < 0.16 { this.say("Draw a little more first."); sound("no"); return; }
    if this.face == () && !this.ask_face { this.ask_face = true; sound("tap"); return; }
    this.finish_waking(look);
}
fn finish_waking(look) {
    this.ask_face = false;
    let lines = joined(this.lines);
    if this.editing >= 0 {
        for i in 0..this.goos.len() { let g = this.goos[i]; if g.id == this.editing { g.face = this.face; g.look = look; g.version += 1; this.goos[i] = g; this.keep_lines(g, lines); this.awake = g; } }
    } else {
        let home = this.home;
        if this.those_in(home).len() >= 10 { for i in 0..this.opened { if this.those_in(i).len() < 10 { home = i; break; } } }
        let names = content("names");
        let g = #{ id: this.next_id, version: 1, name: names[(this.next_id * 17 + 5) % names.len()], face: this.face, look: look, home: home, friend: -1 };
        this.next_id += 1; this.drawn += 1;
        this.goos.push(g);
        this.keep_lines(g, lines);
        this.awake = g;
    }
    this.awake.lines = lines;
    this.screen = "wake"; this.waking = 0.0;
    sound("puff");
}
fn joined(list) { let all = ""; for l in list { if l != "" { all += (if all == "" { "" } else { " " }) + l; } } all }
fn is_full() { this.goos.len() >= this.opened * 10 }

fn settle_in() {
    let g = this.awake;
    let fresh = this.editing < 0;
    this.awake = (); this.lines = []; this.face = (); this.back = [];
    this.arrive(g.home);
    this.live["" + g.id] = new_life([homes()[g.home].walk[0] * 0.5 + homes()[g.home].walk[2] * 0.5, homes()[g.home].walk[3] - 1.0]);
    this.screen = "home";
    this.greet(g.id);
    this.picked = -1;
    let open = 0;
    for h in homes() { if this.drawn >= h.after { open += 1; } }
    if fresh && open > this.opened { this.opened = open; this.say(homes()[open - 1].name + " is open!"); sound("open"); fireworks(["sun", "rose", "leaf"], 0.4); if open == 4 { this.tell("king"); } }
}

fn let_go(id) {
    let left = [];
    for g in this.goos { if g.id == id { this.gone = g; this.gone.lines = this.lines_of(g); this.drop_lines(g); } else { if g.friend == id { g.friend = -1; } left.push(g); } }
    this.goos = left;
    this.live.remove("" + id);
    this.picked = -1;
    this.say(this.gone.name + " sets off to see the world.");
    sound("bye");
}
fn call_back() {
    let g = this.gone;
    if g == () || this.those_in(this.home).len() >= 10 { this.say("There's no room here just now."); return; }
    let lines = g.lines;
    g.remove("lines");
    g.home = this.home;
    this.goos.push(g);
    this.keep_lines(g, lines);
    this.gone = ();
    this.live["" + g.id] = new_life(somewhere(this.home, 0));
    this.greet(g.id);
    this.picked = -1;
    this.say(g.name + " is back!");
}

/* ---- Time ---- */

fn on_frame(seconds) {
    if demo() { this.demo_frame(seconds); }
    if this.talk_frame(seconds) { return true; }
    this.time += seconds;
    this.note_time = max(this.note_time - seconds, 0.0);
    if this.screen == "home" {
        if !this.told.contains("start") && this.time > 0.4 { this.tell("start"); }
        if this.live.len() < this.those_in(this.home).len() { this.arrive(this.home); }
        this.live_on(seconds);
    }
    if this.screen == "wake" {
        let was = this.waking;
        this.waking += seconds;
        if was < 0.9 && this.waking >= 0.9 { sound("alive"); burst(0.5, 0.72, "sun", 18); burst(0.5, 0.72, "rose", 14); }
        if was < 1.7 && this.waking >= 1.7 { sound(voice(this.awake.look)); }
    }
    if this.screen == "draw" && this.pen {
        let x = (if held("ArrowRight") { 1.0 } else { 0.0 }) - if held("ArrowLeft") { 1.0 } else { 0.0 };
        let y = (if held("ArrowDown") { 1.0 } else { 0.0 }) - if held("ArrowUp") { 1.0 } else { 0.0 };
        if x != 0.0 || y != 0.0 { this.cursor = [limit(this.cursor[0] + x * seconds * 0.42, 0.0, 1.0), limit(this.cursor[1] + y * seconds * 0.42, 0.0, 1.0)]; if this.inking && this.line.len() > 0 { this.add_point(this.cursor); } }
    }
    true
}

/* ---- Buttons ---- */

fn spot(id, x, y, w, h, label) { #{ id: id, x: x, y: y, w: w, h: h, label: label } }
fn color_names() { ["Red", "Orange", "Yellow", "Green", "Blue", "Purple", "Pink", "Teal", "Brown", "White", "Gray", "Black"] }
fn tool_list() { [["line", "Pen"], ["fill", "Fill a loop"], ["erase", "Eraser"], ["size0", "Thin"], ["size1", "Medium"], ["size2", "Thick"], ["mirror", "Mirror"]] }
fn stamp_list() { [["face0", "Two eyes"], ["face1", "One eye"], ["face2", "Sly eyes"], ["smile", "Smile"], ["teeth", "Teeth"], ["cheeks", "Cheeks"], ["whiskers", "Whiskers"], ["eye", "Another eye"]] }

fn draw_spots() {
    if this.ask_face { return [spot("face_yes", 0.1, 0.86, 0.8, 0.13, "Give it a face"), spot("face_no", 0.1, 1.01, 0.8, 0.13, "It has one already"), spot("face_back", 0.1, 1.16, 0.8, 0.1, "Keep drawing")]; }
    let all = [spot("home", 0.02, 0.02, 0.13, 0.09, "Put the pen down and go back"), spot("idea", 0.17, 0.02, 0.27, 0.09, "Give me an idea"), spot("undo", 0.46, 0.02, 0.25, 0.09, "Undo"), spot("clear", 0.73, 0.02, 0.25, 0.09, "Clean paper")];
    if this.stamps {
        let list = stamp_list();
        for i in 0..8 { all.push(spot("stamp_" + list[i][0], 0.03 + (i % 4) * 0.237, 1.06 + (i / 4) * 0.135, 0.229, 0.125, list[i][1])); }
        for i in 0..3 { all.push(spot("size" + i, 0.03 + i * 0.075, 1.345, 0.07, 0.125, ["Small", "Medium", "Large"][i])); }
        all.push(spot("stamps", 0.27, 1.345, 0.24, 0.125, "Back to colors"));
    } else {
        for i in 0..12 { all.push(spot("color" + i, 0.03 + (i % 6) * 0.158, 1.06 + (i / 6) * 0.088, 0.15, 0.08, color_names()[i])); }
        let list = tool_list();
        for i in 0..7 { all.push(spot(list[i][0], 0.03 + i * 0.1355, 1.24, 0.127, 0.095, list[i][1])); }
        all.push(spot("stamps", 0.03, 1.345, 0.3, 0.125, "Faces to put on"));
    }
    all.push(if this.stamps { spot("wake", 0.53, 1.345, 0.44, 0.125, "Wake it up") } else { spot("wake", 0.35, 1.345, 0.62, 0.125, "Wake it up") });
    all
}
fn card_y(i) { 0.14 + i * 0.325 }
// On a phone held sideways: the paper, and beside it what's above it, then the colors and tools
fn sideways() { if this.screen != "draw" || this.ask_face { () } else { [[0.027, 0.123, 0.946, 0.93], [0.02, 0.02, 0.96, 0.09], [0.02, 1.055, 0.96, 0.42]] } }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.screen == "draw" { return this.draw_spots(); }
    if this.screen == "wake" { return if this.waking > 2.0 { [spot("on", 0.0, 0.0, 1.0, view_height(), "Go home together")] } else { [] }; }
    if this.screen == "homes" {
        let all = [spot("home", 0.02, 0.02, 0.13, 0.09, "Back")];
        for i in 0..4 { let h = homes()[i]; all.push(spot("go" + i, 0.04, card_y(i), 0.92, 0.305, h.name + if this.is_open(i) { ", " + this.those_in(i).len() + " of 10 live here" } else { ", opens when you've drawn " + h.after })); }
        return all;
    }
    let all = [];
    this.aim();
    ground(this.home);
    for g in this.those_in(this.home) {
        let a = this.live["" + g.id];
        if a == () { continue; }
        let at = on_screen(a.x, a.up + land_high("home" + this.home, a.x, a.z) + g.look.h * 1.8, a.z);
        if at == () { continue; }
        let w = max(g.look.w * 3.6 * at.far_size(), 0.1);
        let h = max(g.look.h * 3.6 * at.far_size(), 0.1);
        all.push(spot("goo" + g.id, limit(at.x - w / 2.0, 0.0, 1.0 - w), at.y - h / 2.0, w, h, g.name + if a.does == "asleep" { ", asleep" } else { "" }));
    }
    if this.picked >= 0 {
        all.push(spot("change", 0.05, 1.355, 0.29, 0.105, "Change the drawing"));
        all.push(spot("move", 0.355, 1.355, 0.29, 0.105, "Move to another home"));
        all.push(spot("bye", 0.66, 1.355, 0.29, 0.105, "Let go"));
        all.push(spot("name", 0.76, 1.175, 0.2, 0.08, "Another name"));
    } else {
        all.push(spot("draw", 0.33, 1.33, 0.64, 0.14, "Draw somebody"));
        all.push(spot("homes", 0.03, 1.33, 0.28, 0.14, "Choose a home"));
        if this.gone != () { all.push(spot("call", 0.03, 1.22, 0.42, 0.085, "Call " + this.gone.name + " back")); }
    }
    all
}
// How large something 1 wide looks at a place on the screen
fn far_size() { 1.37 / this.far }

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id.starts_with("goo") { this.greet(parse_int(id.sub_string(3))); return "keep"; }
    if id.starts_with("color") && id.len() > 5 { this.color = parse_int(id.sub_string(5)); if this.tool == "erase" { this.tool = "line"; } sound("tap"); return "keep"; }
    if id.starts_with("size") { this.size = parse_int(id.sub_string(4)); if this.stamp.starts_with("face") && this.face != () { this.face.size = [0.18, 0.28, 0.4][this.size]; } sound("tap"); return "keep"; }
    if id.starts_with("stamp_") {
        this.stamp = id.sub_string(6);
        // (A face goes on at once, where there's room for it, and can be moved)
        if this.stamp.starts_with("face") { let look = drawing_look(this.all_lines(), colors()); if this.face != () { this.put_stamp(this.face.x, this.face.y); } else if look != () { this.put_stamp(look.face_x, look.face_y); } }
        sound("tap"); return "keep";
    }
    if id.starts_with("go") && id.len() == 3 {
        let i = parse_int(id.sub_string(2));
        if !this.is_open(i) { this.say("Draw " + (homes()[i].after - this.drawn) + " more to open it."); sound("no"); return "keep"; }
        if this.moving >= 0 {
            if this.those_in(i).len() >= 10 { this.say("There's no room there just now."); sound("no"); return "keep"; }
            for k in 0..this.goos.len() { let g = this.goos[k]; if g.id == this.moving { let lines = this.lines_of(g); this.drop_lines(g); g.home = i; this.goos[k] = g; this.keep_lines(g, lines); } }
        }
        this.arrive(i); this.screen = "home"; this.moving = -1;
        sound("open");
        return "keep";
    }
    switch id {
        "draw" => { if this.is_full() { this.say(if this.opened < 4 { "It's full here. Another home opens soon!" } else { "Everybody's home is full. Let somebody go first." }); sound("no"); return "keep"; } this.open_paper(-1); }
        "homes" => { this.screen = "homes"; this.moving = -1; }
        "home" => { this.screen = "home"; this.moving = -1; this.pen = false; this.line = []; this.inking = false; this.arrive(this.home); }
        "idea" => { let list = content("ideas"); let was = this.idea; while this.idea == was { this.idea = pick(list); } }
        "undo" => { return if this.undo_line() { "keep" } else { false }; }
        "clear" => { if this.lines.len() == 0 && this.face == () { return false; } let i = this.back.len();
            // (Only the last clean keeps its strokes, and nothing from before an older one can come back)
            while i > 0 { i -= 1; if this.back[i][2] != () { for k in 0..=i { this.back.remove(0); } break; } }
            this.back.push([0, this.face, this.lines]); this.lines = []; this.face = (); sound("rub"); return "keep"; }
        "line" | "fill" | "erase" => { this.tool = id; this.stamp = ""; }
        "mirror" => { this.mirror = !this.mirror; }
        "stamps" => { this.stamps = !this.stamps; this.stamp = ""; }
        "wake" => { this.stamp = ""; this.wake(); return "keep"; }
        "face_yes" => { let look = drawing_look(this.all_lines(), colors()); this.remember(); this.face = #{ x: look.face_x, y: look.face_y, size: limit(look.room * 1.05, 0.14, 0.42), eyes: "round" }; this.finish_waking(look); return "keep"; }
        "face_no" => { this.finish_waking(drawing_look(this.all_lines(), colors())); return "keep"; }
        "face_back" => { this.ask_face = false; }
        "on" => { this.settle_in(); return "keep"; }
        "change" => { this.open_paper(this.picked); }
        "move" => { this.moving = this.picked; this.screen = "homes"; }
        "bye" => { this.let_go(this.picked); return "keep"; }
        "name" => { let names = content("names"); for k in 0..this.goos.len() { let g = this.goos[k]; if g.id == this.picked { g.name = names[(names.index_of(g.name) + 1) % names.len()]; this.goos[k] = g; } } }
        "call" => { this.call_back(); return "keep"; }
        _ => { return false; }
    }
    sound("tap");
    "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.screen == "draw" && !this.ask_face {
        if key == "d" { this.pen = !this.pen; if this.inking { this.inking = false; this.on_release(0.0, 0.0); } sound("tap"); return true; }
        if key == "u" { this.undo_line(); return true; }
        if this.pen {
            if key.starts_with("Arrow") { return true; }
            if key == "Enter" || key == " " {
                if this.stamp != "" { this.put_stamp(this.cursor[0], this.cursor[1]); sound("ink"); return true; }
                this.inking = !this.inking;
                if this.inking { this.line = [this.cursor]; } else { this.on_release(0.0, 0.0); }
                return true;
            }
            if key == "Escape" { this.pen = false; if this.inking { this.inking = false; this.on_release(0.0, 0.0); } return true; }
        }
    }
    if key == "Escape" {
        if this.screen == "wake" { if this.waking > 2.0 { this.settle_in(); } return true; }
        if this.ask_face { this.ask_face = false; return true; }
        if this.screen != "home" { this.on_spot("home"); return true; }
        if this.picked >= 0 { this.picked = -1; return true; }
    }
    false
}
fn finished() { false }
fn status() { "" }
fn share() { if this.goos.len() == 0 { "" } else { "I drew " + this.drawn + if this.drawn == 1 { " goo" } else { " goos" } + " in Pocket Goo's Goo Doodle, and they all came alive!" } }

/* ---- The homes ---- */

fn aim() { camera(22.0, 11.6, 39.5, 22.0, 0.7, 17.0, 40.0); }
// Keeps a place where the camera sees all of whoever stands there
fn in_view(x, z, h) { let z = limit(z, h.walk[1], h.walk[3]); let side = (39.0 - z) * 0.35 - 1.6; [limit(x, 22.0 - side, 22.0 + side), z] }

fn ground(n) {
    let name = "home" + n;
    if new_land(name, 1) { let h = content("land" + n); land(name, 1, #{ wide: 72, deep: 60, step: 0.45, base: h.base, rough: h.rough, ragged: 0.12, seed: 5 + n, kinds: h.kinds, parts: h.parts }); }
}
// What stands around, once: [what, x, z, size]
fn build(n) {
    let name = "home" + n;
    if !model("things" + n, 1) { return; }
    let h = content("land" + n);
    for i in 0..h.things.len() {
        let t = h.things[i];
        let x = 22.0 + (t[1] - 22.0) * 0.87; let z = t[2]; let s = t[3] * if t[0] == "flower" { 1.35 } else { 1.0 };
        let y = land_high(name, x, z);
        switch t[0] {
            "tree" => { solid_tree(#{ x: x, y: y - 0.1, z: z, w: 3.0 * s, h: 4.4 * s, color: ["leaf", "leaf2"][i % 2], trunk: "bark", seed: i + 1 }); }
            "pine" => { solid_tree(#{ x: x, y: y - 0.1, z: z, w: 2.4 * s, h: 5.0 * s, color: "pine", trunk: "bark", seed: i + 1, kind: "pine" }); }
            "stone" => { solid_ball(#{ x: x, y: y + 0.2 * s, z: z, w: 1.6 * s, h: 1.1 * s, d: 1.3 * s, color: "stone", look: "rock" }); }
            "flower" => { flower(x, y, z, s, ["rose", "light", "sun", "sky2"][i % 4]); }
            "mushroom" => { solid_can(#{ x: x, y: y + 0.45 * s, z: z, w: 0.42 * s, h: 1.0 * s, top: 0.8, round: 0.1, color: "light" }); solid_ball(#{ x: x, y: y + 1.05 * s, z: z, w: 1.5 * s, h: 0.95 * s, d: 1.5 * s, color: ["glow1", "glow2", "glow3"][i % 3], look: "glow" }); }
            "palm" => {
                for k in 0..6 { solid_can(#{ x: x + k * k * 0.045 * s, y: y + (k + 0.5) * 0.7 * s, z: z, w: (0.5 - k * 0.04) * s, h: 0.76 * s, round: 0.08, color: "palmbark" }); }
                for k in 0..7 { let a = k * 0.8976; for m in 0..4 { solid_ball(#{ x: x + 1.2 * s + a.cos() * (0.5 + m * 0.52) * s, y: y + (4.35 - m * m * 0.11) * s, z: z + a.sin() * (0.5 + m * 0.52) * s, w: 0.85 * s, h: 0.16 * s, d: (0.5 - m * 0.08) * s, turn: -a * 57.3, color: "leaf2" }); } }
            }
            "umbrella" => { solid_can(#{ x: x, y: y + 1.4, z: z, w: 0.14, h: 2.9, color: "light" }); solid_can(#{ x: x, y: y + 3.0, z: z, w: 4.4, h: 0.9, top: 0.08, round: 0.1, color: "rose" }); solid_ball(#{ x: x, y: y + 3.5, z: z, size: 0.3, color: "sun" }); solid_block(#{ x: x, y: y + 0.08, z: z + 0.6, w: 2.2, h: 0.1, d: 3.2, round: 0.05, color: "sky2" }); }
            "snowgoo" => { solid_ball(#{ x: x, y: y + 0.7, z: z, w: 1.9, h: 1.7, d: 1.9, color: "light" }); solid_ball(#{ x: x, y: y + 1.95, z: z, size: 1.25, color: "light" }); for k in 0..2 { solid_ball(#{ x: x - 0.22 + k * 0.44, y: y + 2.1, z: z + 0.56, size: 0.14, color: "ink" }); } solid_can(#{ x: x, y: y + 1.92, z: z + 0.75, w: 0.18, h: 0.5, top: 0.1, tilt: 90, color: "peach" }); solid_can(#{ x: x, y: y + 2.62, z: z, w: 0.95, h: 0.5, top: 0.9, round: 0.08, color: "rose" }); }
            "lantern" => { solid_can(#{ x: x, y: y + 1.1, z: z, w: 0.14, h: 2.3, color: "bark" }); solid_ball(#{ x: x, y: y + 2.5, z: z, size: 0.75, color: "sun", look: "glow" }); }
            "moon" => { solid_ball(#{ x: x, y: 9.6, z: z, size: s, color: "moon", look: "glow" }); }
            _ => {}
        }
    }
    end_model();
}
fn flower(x, y, z, s, color) {
    solid_stalk(#{ x: x, y: y - 0.05, z: z, w: 0.08 * s, h: 0.75 * s, color: "leaf" });
    for k in 0..5 { let a = k * 1.2566; solid_ball(#{ x: x + a.cos() * 0.2 * s, y: y + 0.74 * s, z: z + a.sin() * 0.2 * s, w: 0.28 * s, h: 0.14 * s, d: 0.28 * s, color: color }); }
    solid_ball(#{ x: x, y: y + 0.78 * s, z: z, size: 0.2 * s, color: "sun" });
}

fn draw_ground(n) {
    let h = homes()[n];
    sky(h.sky[0], h.sky[1]);
    haze(h.sky[1], 34, 74);
    sunlight(h.sun[0], h.sun[1], h.sun[2], h.sun[3]);
    this.aim();
    ground(n);
    build(n);
    solid_land("home" + n);
    solid_model("things" + n, #{ sway: 0.012 });
    if h.water != () { let w = h.water; solid_block(#{ x: w[0], y: w[2], z: w[1], w: w[3], h: 0.1, d: w[4], color: fade(w[5], w[6]), look: if w[7] == "ice" { "plain" } else { "water" }, flow: this.time }); }
}

/* ---- Showing somebody ---- */

fn shape_of(g) { "doodle" + g.id }
// Makes the shapes that are missing, one a frame, so a home with many still opens at once
fn make_shape(g) {
    let name = shape_of(g);
    if !new_shape(name, g.version) { return true; }
    let how = #{ drawing: this.lines_of(g), colors: colors(), fine: 42 };
    if g.face != () { how.face = #{ x: g.face.x, y: g.face.y, size: g.face.size, tilt: 8 }; }
    shape(name, g.version, how);
    false
}
fn show_goo(g, a) {
    let look = g.look;
    let way = way_of(look);
    let asleep = a.does == "asleep";
    let y = land_high("home" + this.home, a.x, a.z);
    let moving = a.to != ();
    let jump = if a.glad > 0.0 { abs((this.time * 7.0 + g.id).sin()) * 0.55 } else if moving && way == "hop" { abs((a.hop * 3.14159).sin()) * 0.6 } else if moving && way == "stomp" { abs((a.hop * 3.14159).sin()) * 0.16 } else { 0.0 };
    let bob = if a.up > 0.05 { wave(2.2, g.id * 1.3) * 0.16 } else { 0.0 };
    let size = 3.6 * grow("in" + g.id);
    solid_shape(shape_of(g), #{ name: shape_of(g), x: a.x, y: y + a.up + bob + jump - 0.03, z: a.z, size: size, turn: glide("turn" + g.id, a.turn), roll: glide("lie" + g.id, if asleep { 14.0 } else { 0.0 }) + (if moving && way == "walk" { (a.hop * 6.283).sin() * 4.0 } else { 0.0 }),
        mood: if asleep { "asleep" } else if a.glad > 0.0 { "joy" } else if a.does == "nap" { "sleepy" } else if a.does == "come" { "surprised" } else { "happy" }, eyes: if g.face == () { "round" } else { g.face.eyes }, clear: 0.25,
        wave: if a.glad > 0.0 { 0.5 } else { 0.0 }, steps: if moving { 1.0 } else { 0.3 }, flap: if look.wings > 0 { if a.up > 0.3 { 1.0 } else if a.glad > 0.0 { 0.8 } else { 0.12 } } else { 0.0 } });
}

/* ---- Drawing the screens ---- */

fn draw_back_button() { rect(0.02, 0.02, 0.13, 0.09, 0.045, "deep"); sign("arrow", 0.055, 0.035, 0.06, 0.06, "light", 180); }
fn draw_note_at(y) { if this.note_time > 0.0 { hint(this.note, y); } }

fn draw_home() {
    let h = homes()[this.home];
    this.draw_ground(this.home);
    let here = this.those_in(this.home);
    let made = false;
    let marks = [];
    for g in here {
        let a = this.live["" + g.id];
        if a == () || made { continue; }
        // (At most one new shape a frame)
        if !this.make_shape(g) { made = true; }
        this.show_goo(g, a);
        if a.does == "asleep" || a.does == "play" || g.id == this.picked { marks.push([g, a]); }
    }
    // You live here too, or there'd be nobody to begin with
    let at = h.you;
    solid_goo(#{ name: "you", x: at[0], y: land_high("home" + this.home, at[0], at[1]), z: at[1], size: 1.7, color: "hero", mood: if here.len() == 0 { "happy" } else { "joy" }, wears: ["beanie"] });
    for m in marks {
        let g = m[0]; let a = m[1];
        let top = on_screen(a.x, a.up + land_high("home" + this.home, a.x, a.z) + g.look.h * 3.6 + 0.35, a.z);
        if top == () { continue; }
        if a.does == "asleep" { for k in 0..3 { let t = (this.time * 0.4 + k / 3.0) % 1.0; text("z", top.x + 0.02 + t * 0.05, top.y - t * 0.08, 0.03 + t * 0.025, fade("light", 1.0 - t)); } }
        else if a.does == "play" { let s = 0.05 + wave(5.0, g.id) * 0.006; sign("heart", top.x - s / 2.0, top.y - s, s, s, "rose"); }
        if g.id == this.picked { let x = limit(top.x, 0.15, 0.85); rect(x - 0.13, top.y - 0.115, 0.26, 0.06, 0.03, "deep"); text(g.name, x, top.y - 0.084, fits(g.name, 0.23, 0.044), "light"); }
    }
    badge(h.name, 0.03, 0.03, 0.42);
    badge(here.len() + " of 10", 0.71, 0.03, 0.26);
    this.draw_note_at(0.17);
    if this.talking() { return; }
    if this.picked >= 0 {
        let g = this.goo_at(this.picked);
        rect(0.02, 1.155, 0.96, 0.33, 0.05, "panel");
        text_left(g.name, 0.06, 1.215, 0.062, "ink");
        draw_button(spot("name", 0.76, 1.175, 0.2, 0.08, ""), "Rename", "calm", true);
        let friend = if g.friend >= 0 { this.goo_at(g.friend) } else { () };
        text_box(traits(g.look) + (if friend != () { " Best friend: " + friend.name + "." } else { "" }), 0.05, 1.26, 0.9, 0.088, 0.036, "ink");
        draw_button(spot("change", 0.05, 1.355, 0.29, 0.105, ""), "Change", "go", true);
        draw_button(spot("move", 0.355, 1.355, 0.29, 0.105, ""), "Move", "calm", true);
        draw_button(spot("bye", 0.66, 1.355, 0.29, 0.105, ""), "Let go", "calm", true);
    } else {
        if here.len() == 0 { hint("Nobody lives here yet. Draw somebody!", 1.26); }
        draw_button(spot("draw", 0.33, 1.33, 0.64, 0.14, ""), "Draw somebody", "go", true);
        draw_button(spot("homes", 0.03, 1.33, 0.28, 0.14, ""), "Homes", "calm", true);
        if this.gone != () { draw_button(spot("call", 0.03, 1.22, 0.42, 0.085, ""), "Call " + this.gone.name + " back", "calm", true); }
    }
}

fn draw_paper() {
    let p = paper();
    let s = p.size;
    draw_back_button();
    draw_button(spot("idea", 0.17, 0.02, 0.27, 0.09, ""), "Idea", "calm", true);
    draw_button(spot("undo", 0.46, 0.02, 0.25, 0.09, ""), "Undo", "calm", this.back.len() > 0);
    draw_button(spot("clear", 0.73, 0.02, 0.25, 0.09, ""), "Clean", "calm", this.lines.len() > 0);
    rect(p.x - 0.018, p.y - 0.012, s + 0.036, s + 0.03, 0.035, "light");
    rect(p.x, p.y, s, s, 0.02, "paper");
    if this.mirror { for i in 0..19 { plain_rect(p.x + s / 2.0 - 0.0015, p.y + 0.01 + i * s / 19.0, 0.003, s / 38.0, "guide"); } }
    if this.lines.len() == 0 && this.line.len() == 0 { text_box(if this.idea == "" { "Draw somebody here" } else { this.idea }, p.x + 0.1, p.y + 0.3, s - 0.2, 0.3, 0.064, "faint"); }
    else if this.idea != "" { text_box(this.idea, p.x + 0.05, p.y + 0.012, s - 0.1, 0.05, 0.036, "faint"); }
    let all = this.all_lines();
    if this.line.len() > 0 { let now = stroke(this.tool, this.color, [1, 4, 8][this.size], this.line); if this.mirror { now = now.sub_string(0, 1).to_upper() + now.sub_string(1); } all += " " + now; }
    if all != "" { drawing(all, p.x, p.y, s, colors(), "paper"); }
    if this.face != () { let f = this.face; goo(#{ name: "face", x: p.x + (f.x - f.size / 2.0) * s, y: p.y + (f.y - f.size / 2.0) * s, size: f.size * s, body: false, eyes: f.eyes, mood: "happy", loose: 0 }); }
    if this.pen { let c = this.cursor; let w = [0.024, 0.062, 0.112][this.size] * s; ring(p.x + c[0] * s - w / 2.0 - 0.008, p.y + c[1] * s - w / 2.0 - 0.008, w + 0.016, w + 0.016, 0.006, if this.inking { "go" } else { "ink" }); }
    if this.stamps {
        let list = stamp_list();
        for i in 0..8 {
            let x = 0.03 + (i % 4) * 0.237; let y = 1.06 + (i / 4) * 0.135;
            rect(x, y, 0.229, 0.125, 0.035, if this.stamp == list[i][0] { "sun" } else { "stamp" });
            if i < 3 { goo(#{ name: "stamp" + i, x: x + 0.0545, y: y - 0.004, size: 0.12, body: false, eyes: ["round", "one", "slits"][i], loose: 0 }); }
            else { let some = ""; for part in content("stamps")[list[i][0]] { let points = []; for q in part[3] { points.push([0.5 + q[0] * 0.95, 0.5 + q[1] * 0.95]); } some += " " + stroke(part[0], part[1], part[2] + 2, points); } drawing(some, x + 0.052, y, 0.125, colors(), "stamp"); }
        }
    } else {
        for i in 0..12 {
            let x = 0.03 + (i % 6) * 0.158; let y = 1.06 + (i / 6) * 0.088;
            let on = this.color == i && this.tool != "erase";
            if on { rect(x - 0.007, y - 0.007, 0.164, 0.094, 0.04, "light"); }
            rect(x, y, 0.15, 0.08, 0.034, colors()[i]);
            if on { sign("check", x + 0.05, y + 0.016, 0.05, 0.05, if i == 9 || i == 2 { "ink" } else { "light" }); }
        }
        let list = tool_list();
        for i in 0..7 {
            let x = 0.03 + i * 0.1355;
            let id = list[i][0];
            let on = this.tool == id || (id == "mirror" && this.mirror) || (id.starts_with("size") && this.size == i - 3);
            rect(x, 1.24, 0.127, 0.095, 0.034, if on { "sun" } else { "light" });
            let mid = x + 0.0635;
            switch id {
                "line" => { line(mid - 0.02, 1.312, mid + 0.022, 1.268, 0.02, "calm"); triangle(mid - 0.036, 1.3, 0.022, 0.022, "ink"); }
                "fill" => { sign("drop", mid - 0.03, 1.255, 0.06, 0.066, colors()[this.color]); }
                "erase" => { rect(mid - 0.034, 1.268, 0.068, 0.04, 0.01, "rose", -25); }
                "mirror" => { sign("arrow", mid + 0.004, 1.267, 0.044, 0.044, "calm"); sign("arrow", mid - 0.048, 1.267, 0.044, 0.044, "calm", 180); }
                _ => { let w = [0.02, 0.038, 0.062][i - 3]; plain_oval(mid - w / 2.0, 1.2875 - w / 2.0, w, w, "ink"); }
            }
        }
    }
    if this.stamps {
        for i in 0..3 { let x = 0.03 + i * 0.075; rect(x, 1.345, 0.07, 0.125, 0.03, if this.size == i { "sun" } else { "light" }); let w = [0.018, 0.034, 0.052][i]; plain_oval(x + 0.035 - w / 2.0, 1.4075 - w / 2.0, w, w, "ink"); }
        draw_button(spot("stamps", 0.27, 1.345, 0.24, 0.125, ""), "Colors", "calm", true);
        draw_button(spot("wake", 0.53, 1.345, 0.44, 0.125, ""), "Wake up!", "go", true);
    } else {
        draw_button(spot("stamps", 0.03, 1.345, 0.3, 0.125, ""), "Faces", "calm", true);
        draw_button(spot("wake", 0.35, 1.345, 0.62, 0.125, ""), "Wake up!", "go", true);
    }
    this.draw_note_at(0.98);
    if this.ask_face {
        rect(-1.6, -0.5, 4.2, 2.6, 0.0, "veil");
        rect(0.05, 0.56, 0.9, 0.73, 0.06, "panel");
        goo(#{ name: "asks", x: 0.41, y: 0.58, size: 0.18, color: "hero", mood: "happy" });
        text("Does it have a face?", 0.5, 0.81, 0.058, "ink");
        draw_button(spot("face_yes", 0.1, 0.86, 0.8, 0.13, ""), "Give it a face", "go", true);
        draw_button(spot("face_no", 0.1, 1.01, 0.8, 0.13, ""), "I drew one", "calm", true);
        draw_button(spot("face_back", 0.1, 1.16, 0.8, 0.1, ""), "Keep drawing", "calm", true);
    }
}

// The drawing lifts off its paper, puffs up, and looks around
fn draw_wake() {
    let g = this.awake;
    let t = this.waking;
    sky("wake1", "wake2");
    camera(0.0, 1.25, 5.4, 0.0, 0.85, 0.0, 40.0);
    this.make_shape(g);
    solid_can(#{ y: -0.32, w: 3.4, h: 0.5, top: 0.94, round: 0.2, color: "sun" });
    solid_can(#{ y: -0.7, w: 4.3, h: 0.5, top: 0.94, round: 0.2, color: "rose" });
    let up = limit((t - 0.9) * 1.6, 0.0, 1.0);
    let out = up * up * (3.0 - 2.0 * up);
    if t > 0.9 {
        let pop = 1.0 + 0.22 * (up * 9.42).sin() * (1.0 - up);
        let spin = 360.0 * (1.0 - (1.0 - out) * (1.0 - out)) + if t > 1.9 { wave(1.1, 0.0) * 24.0 } else { 0.0 };
        solid_shape(shape_of(g), #{ name: "wakes", x: 0.0, y: -0.08 + abs((up * 3.14159).sin()) * 0.7, z: 0.0, size: 2.1 * (0.35 + 0.65 * out) * pop, turn: spin, mood: if t < 1.7 { "surprised" } else { "joy" }, eyes: if g.face == () { "round" } else { g.face.eyes }, clear: 0.25, wave: if t > 1.7 { 0.45 } else { 0.0 }, flap: if g.look.wings > 0 && t > 1.7 { 0.8 } else { 0.0 } });
        for i in 0..8 { let a = i * 0.785 + t * 0.5; sign("star", 0.5 + a.cos() * 0.43 - 0.02, 0.74 + a.sin() * 0.5 - 0.02, 0.04 * out, 0.04 * out, "sun"); }
    } else {
        // Still flat, on a paper that shrinks to where it'll stand
        let k = 1.0 - limit(t / 0.9, 0.0, 1.0) * 0.38;
        let s = 0.91 * k;
        let shiver = if t > 0.45 { (t * 60.0).sin() * 0.006 } else { 0.0 };
        rect(0.5 - s / 2.0 - 0.02 + shiver, 0.76 - s / 2.0 - 0.02, s + 0.04, s + 0.04, 0.035, "light");
        drawing(g.lines, 0.5 - s / 2.0 + shiver, 0.76 - s / 2.0, s, colors(), "light");
        if g.face != () { let f = g.face; goo(#{ name: "face", x: 0.5 - s / 2.0 + (f.x - f.size / 2.0) * s + shiver, y: 0.76 - s / 2.0 + (f.y - f.size / 2.0) * s, size: f.size * s, body: false, eyes: f.eyes, mood: "surprised", loose: 0 }); }
    }
    if t > 1.9 { text("Hello! I'm " + g.name + ".", 0.5, 0.14, fits("Hello! I'm " + g.name + ".", 0.9, 0.075), "light"); text_box(traits(g.look), 0.08, 0.19, 0.84, 0.1, 0.044, "light"); }
    if t > 2.0 { rect(0.27, 1.345, 0.46, 0.11, 0.05, "go"); text("Go home", 0.5, 1.402, 0.054, "light"); }
}

fn draw_homes() {
    draw_back_button();
    text(if this.moving >= 0 { "Where should " + this.goo_at(this.moving).name + " live?" } else { "Four homes" }, 0.56, 0.068, if this.moving >= 0 { 0.044 } else { 0.062 }, "light");
    for i in 0..4 {
        let h = homes()[i];
        let y = card_y(i);
        let open = this.is_open(i);
        rect(0.04, y, 0.92, 0.305, 0.05, if open { h.card[0] } else { "off" });
        rect(0.055, y + 0.165, 0.89, 0.125, 0.04, if open { h.card[1] } else { "deep" });
        text_left(h.name, 0.09, y + 0.065, 0.06, "light");
        let here = this.those_in(i);
        text_left(if open { here.len() + " of 10 live here" } else { "Draw " + (h.after - this.drawn) + " more to open it" }, 0.09, y + 0.125, 0.038, "light");
        if !open { sign("cross", 0.8, y + 0.04, 0.09, 0.09, "light"); continue; }
        sign(h.sign, 0.82, y + 0.03, 0.09, 0.09, "sun");
        for k in 0..min(here.len(), 7) { let g = here[k]; drawing(this.lines_of(g), 0.075 + k * 0.123, y + 0.165, 0.12, colors(), h.card[1]); }
    }
    this.draw_note_at(1.465);
}

fn draw() {
    if this.screen == "home" { this.draw_home(); } else if this.screen == "draw" { this.draw_paper(); } else if this.screen == "wake" { this.draw_wake(); } else { this.draw_homes(); }
    this.draw_demo_plan(colors()[this.color]);
    this.draw_talk();
}

/* ---- A demo: it draws one goo after another, and lives with them ---- */
fn demo_frame(seconds) {
    if this.auto != () && !this.demo_plays(seconds) { return; }
    let n = if this.auto == () { 0 } else { this.auto.n + 1 };
    if n % 8 == 0 { this.demo_open(n); this.told += ["start", "king"]; }
    this.auto.n = n; this.auto.plan = this.demo_doodle(n % 4);
}
// One goo's strokes as [tool, color, width, points], on half of the paper with the mirror on
fn demo_doodle(n) {
    let half = n != 2;
    let strokes = [
        // One with wings
        [["fill", 5, 1, [[0.5, 0.28], [0.62, 0.31], [0.71, 0.45], [0.69, 0.62], [0.6, 0.72], [0.5, 0.74]]], ["fill", 6, 1, [[0.69, 0.45], [0.82, 0.24], [0.95, 0.3], [0.93, 0.47], [0.8, 0.57], [0.69, 0.52]]], ["line", 2, 1, [[0.55, 0.3], [0.57, 0.2], [0.64, 0.14]]], ["line", 1, 2, [[0.57, 0.73], [0.57, 0.82], [0.64, 0.84]]]],
        // One that runs
        [["fill", 1, 1, [[0.5, 0.2], [0.63, 0.23], [0.69, 0.35], [0.64, 0.48], [0.5, 0.52]]], ["fill", 2, 1, [[0.58, 0.23], [0.66, 0.07], [0.71, 0.27], [0.58, 0.23]]], ["line", 0, 2, [[0.57, 0.5], [0.6, 0.68], [0.57, 0.86], [0.66, 0.88]]], ["line", 1, 2, [[0.67, 0.4], [0.78, 0.47], [0.82, 0.38]]]],
        // A long, low one
        [["fill", 3, 1, [[0.08, 0.66], [0.13, 0.5], [0.25, 0.52], [0.36, 0.47], [0.48, 0.52], [0.6, 0.46], [0.7, 0.42], [0.8, 0.34], [0.92, 0.42], [0.93, 0.6], [0.84, 0.7], [0.5, 0.72], [0.2, 0.72], [0.08, 0.66]]], ["line", 2, 2, [[0.22, 0.6], [0.24, 0.62]]], ["line", 2, 2, [[0.4, 0.59], [0.42, 0.61]]], ["line", 2, 2, [[0.57, 0.6], [0.59, 0.62]]], ["line", 8, 1, [[0.2, 0.72], [0.2, 0.79]]], ["line", 8, 1, [[0.38, 0.72], [0.38, 0.79]]], ["line", 8, 1, [[0.56, 0.72], [0.56, 0.79]]], ["line", 8, 1, [[0.74, 0.71], [0.74, 0.79]]], ["line", 6, 1, [[0.83, 0.36], [0.86, 0.24]]]],
        // A big one with a crown
        [["fill", 4, 1, [[0.5, 0.2], [0.68, 0.24], [0.8, 0.45], [0.84, 0.72], [0.72, 0.84], [0.5, 0.84]]], ["fill", 7, 1, [[0.5, 0.56], [0.62, 0.59], [0.66, 0.7], [0.58, 0.79], [0.5, 0.8]]], ["fill", 2, 1, [[0.5, 0.07], [0.555, 0.15], [0.62, 0.08], [0.63, 0.23], [0.5, 0.22]]], ["line", 4, 2, [[0.79, 0.5], [0.91, 0.56], [0.94, 0.46]]], ["line", 5, 2, [[0.62, 0.84], [0.63, 0.92], [0.7, 0.92]]]]
    ][n];
    let plan = [["spot", "draw"]];
    if this.mirror != half { plan.push(["spot", "mirror"]); }
    let was = [];
    for s in strokes {
        if was != [s[0], s[1], s[2]] { plan += [["spot", "color" + s[1]], ["spot", s[0]], ["spot", "size" + s[2]]]; was = [s[0], s[1], s[2]]; }
        plan.push(["line", if half && s[1] == 2 && s[3].len() < 6 && s[0] == "fill" { s[3] } else { demo_curve(s[3]) }]);
    }
    plan + [["wait", 0.6], ["spot", "wake"], ["spot", "face_yes"], ["wait", 3.4], ["spot", "on"], ["wait", 4.0], ["tap", [0.3, 0.7, 0.45, 0.6][n], 0.95], ["wait", 4.0]]
}
