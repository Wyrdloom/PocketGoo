// Mirror Paint: what's painted on one side blooms on all the others. The tools and the paper are the shared sketch's (`art`).
// `screen` is "paint", "gallery", or "show" (one painting, painted again before your eyes). `way` is which of the eight mirrors
// is used and `paper` which color is under it, by their places in the content. A picture is #{ way, paper, lines }, with the way's name.

fn start(puzzle) {
    #{ screen: "paint", way: 5, paper: 0, art: new_sketch(), pictures: [], seen: -1, shown: (), play: 0.0, spin: false, turned: 0.0, look: [0.0, 0.3], round: 0, gone: (), code: "", idea: -1, bloom: 0.0, time: 0.0, note: "", note_time: 0.0, talk: [], said: 0, told: [] }
}
fn theme() { #{ button: "go", shade: "shade", panel: "panel" } }

/* ---- Mirrors ---- */

fn way_name(way) { content("ways")[way][0] }
fn way_place(name) { let all = content("ways"); for i in 0..all.len() { if all[i][0] == name { return i; } } -1 }

// Where everything painted shows again: [x, y, size, degrees, mirrored]. `turn` turns all of it
fn copies_of(name, turn) {
    let all = [];
    switch name {
        "wings" => { return all_around(1, true, turn); }
        "window" => { return all_around(2, true, turn); }
        "pinwheel" => { return all_around(5, false, turn); }
        "star" => { return all_around(5, true, turn); }
        "snow" => { return all_around(6, true, turn); }
        "flower" => { return all_around(8, true, turn); }
        "whirl" => { let size = 1.0; for i in 0..5 { for arm in 0..3 { all.push([0.5, 0.5, size, turn + i * 38.0 + arm * 120.0, false]); } size *= 0.74; } }
        _ => for i in 0..7 { let m = posy_middle(i, turn); all.push([m[0], m[1], 0.36, turn + max(i - 1, 0) * 60.0, i % 2 == 1]); }
    }
    all
}
fn all_around(count, both, turn) { let all = []; for i in 0..count { let a = turn + i * 360.0 / count; all.push([0.5, 0.5, 1.0, a, false]); if both { all.push([0.5, 0.5, 1.0, a, true]); } } all }
// The middle of each round of a posy: one in the middle, and six around it
fn posy_middle(i, turn) { if i == 0 { [0.5, 0.5] } else { let a = (turn + (i - 1) * 60.0) / 57.29578; [0.5 + sin(a) * 0.306, 0.5 - cos(a) * 0.306] } }
fn posy_at(at) { let best = 0; let near = 9.0; for i in 0..7 { let m = posy_middle(i, 0.0); let far = distance(at[0], at[1], m[0], m[1]); if far < near { near = far; best = i; } } best }
// A place on the paper as one in the round that's touched
fn in_round(at, i) {
    let m = posy_middle(i, 0.0); let a = max(i - 1, 0) * 60.0 / 57.29578;
    let x = (at[0] - m[0]) / 0.36; let y = (at[1] - m[1]) / 0.36;
    [0.5 + (x * cos(a) + y * sin(a)) * if i % 2 == 1 { -1.0 } else { 1.0 }, 0.5 - x * sin(a) + y * cos(a)]
}

/* ---- What the shared paper asks ---- */

fn sketch_sizes() { [0, 2, 5] }
// (Sixteen of everything have to fit in what a view can hold)
fn sketch_room() { #{ letters: 4500, things: 420 } }
// The paper is round
fn sketch_keep(at) { let x = at[0] - 0.5; let y = at[1] - 0.5; let far = sqrt(x * x + y * y); if far <= 0.485 { at } else { [0.5 + x / far * 0.485, 0.5 + y / far * 0.485] } }
// Goo runs away from the middle, so a ring of drips opens like a flower
fn sketch_way(at) { let x = at[0] - 0.5; let y = at[1] - 0.5; let far = sqrt(x * x + y * y); if far < 0.02 { [0.0, 1.0] } else { [x / far, y / far] } }

/* ---- Painting ---- */

fn paper() { #{ x: 0.045, y: 0.125, size: 0.91 } }
fn on_paper(x, y) { let p = paper(); [(x - p.x) / p.size, (y - p.y) / p.size] }
fn place_of(x, y) { let at = on_paper(x, y); if way_name(this.way) == "posy" { in_round(at, this.round) } else { at } }
fn on_press(x, y) {
    if this.talking() || this.screen != "paint" { return false; }
    let at = on_paper(x, y);
    if distance(at[0], at[1], 0.5, 0.5) > 0.53 { return false; }
    this.round = posy_at(at);
    this.sketch_down(this.place_of(x, y));
    this.look = [(at[0] - 0.5) * 2.0, (at[1] - 0.5) * 2.0];
    true
}
fn on_move(x, y) {
    if this.screen != "paint" || this.art.line.len() == 0 { return false; }
    let at = on_paper(x, y);
    this.look = [limit((at[0] - 0.5) * 2.0, -1.0, 1.0), limit((at[1] - 0.5) * 2.0, -1.0, 1.0)];
    this.sketch_move(this.place_of(x, y))
}
fn on_release(x, y) { if this.art.line.len() > 0 { if this.sketch_up() { this.bloom = 1.0; } this.full_words(); } "keep" }
fn full_words() { if this.art.full { this.art.full = false; this.say_so("This painting is full. Keep it, and start another!"); } }

fn change_way(step) { let n = content("ways").len(); this.sketch_dry(); this.way = (this.way + step + n) % n; this.bloom = 1.0; sound("bloom"); }
fn keep_it() {
    this.sketch_dry();
    if this.sketch_empty() { this.say_so("Paint something first"); sound("no"); return; }
    let one = #{ way: way_name(this.way), paper: this.paper, lines: this.art.all };
    if !this.gallery_hang(one) { this.screen = "gallery"; return; }
    fireworks(["star", "twin", "hero"], 0.5);
    this.see(one, this.pictures.len() - 1);
}
fn see(one, i) { this.shown = one; this.seen = i; this.screen = "show"; this.play = 0.0; this.spin = false; this.turned = 0.0; this.code = picture_code(one); }

/* ---- A painting as a link: its way, its paper, and its strokes ---- */

fn picture_code(one) { let l = link_letters(); sketch_link(l.sub_string(way_place(one.way), 1) + l.sub_string(one.paper, 1), one.lines.split(" ")) }
fn read_picture(code) {
    if code.len() < 10 { return (); }
    let way = link_letters().index_of(code.sub_string(0, 1)); let paper = link_letters().index_of(code.sub_string(1, 1));
    if way < 0 || way >= content("ways").len() || paper < 0 || paper >= content("papers").len() { return (); }
    let lines = sketch_read(code, 2);
    if lines == () { () } else { #{ way: way_name(way), paper: paper, lines: sketch_join(lines) } }
}
fn link() { if this.screen == "show" { this.code } else { "" } }
fn open_link(code) {
    let one = read_picture(code);
    if one == () { return false; }
    this.talk = []; this.see(one, -1);
    this.say_so("Somebody sent you this painting!");
    "keep"
}
fn share() { if this.screen == "show" { "Look at this pattern from Mirror Paint, on Pocket Goo!" } else { "" } }

/* ---- Time ---- */

fn on_frame(seconds) {
    if demo() { this.demo_frame(seconds); }
    if this.talk_frame(seconds) { return true; }
    this.time += seconds;
    this.note_frame(seconds);
    this.bloom = max(this.bloom - seconds * 2.0, 0.0);
    if !this.told.contains("start") && this.time > 0.4 { this.tell("start"); }
    if this.screen == "show" { if this.spin { this.turned += seconds * 9.0; } if this.play < 1.0 { let was = this.play; this.play = min(this.play + seconds / 5.0, 1.0); if this.play >= 1.0 { sound("bloom"); } } }
    else if this.screen == "paint" { this.sketch_frame(seconds); }
    true
}

/* ---- Buttons ---- */

fn spot(id, x, y, w, h, label) { #{ id: id, x: x, y: y, w: w, h: h, label: label } }
fn gallery_label(one) { content("ways")[way_place(one.way)][1].to_lower() }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.screen == "gallery" {
        let all = [spot("back", 0.03, 0.03, 0.13, 0.095, "Back to painting")];
        for s in this.gallery_spots() { all.push(s); }
        return all;
    }
    if this.screen == "show" {
        let all = [spot("gallery", 0.03, 1.4, 0.3, 0.12, if this.seen < 0 { "Close it" } else { "Back to the gallery" }), spot("copy", 0.35, 1.4, 0.3, 0.12, "Paint on a copy of it")];
        all.push(if this.seen < 0 { spot("hang", 0.67, 1.4, 0.3, 0.12, "Hang it in your gallery") } else { spot("down", 0.67, 1.4, 0.3, 0.12, "Take it down") });
        all.push(spot("again", 0.03, 1.26, 0.46, 0.115, "Watch it again")); all.push(spot("spin", 0.51, 1.26, 0.46, 0.115, "Turn it slowly"));
        return all;
    }
    let all = [spot("gallery", 0.02, 0.02, 0.24, 0.085, "Your gallery"), spot("undo", 0.275, 0.02, 0.17, 0.085, "Undo"), spot("clean", 0.46, 0.02, 0.17, 0.085, "Clean paper"), spot("paper", 0.645, 0.02, 0.16, 0.085, "Another paper"), spot("keep", 0.82, 0.02, 0.16, 0.085, "Keep it in your gallery")];
    for s in sketch_spots(1.065) { all.push(s); }
    for i in 0..8 { all.push(spot("way" + i, 0.03 + i * 0.1185, 1.385, 0.1115, 0.135, content("ways")[i][1])); }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.screen == "paint" && this.sketch_spot(id) { return "keep"; }
    if id.starts_with("way") { this.change_way(parse_int(id.sub_string(3)) - this.way); return "keep"; }
    if this.gallery_spot(id) { return "keep"; }
    switch id {
        "gallery" => { this.sketch_dry(); if this.screen == "show" && this.seen < 0 { this.screen = "paint"; } else { this.screen = "gallery"; } this.shown = (); this.code = ""; }
        "back" => { this.screen = "paint"; }
        "undo" => { if !this.sketch_undo() { return false; } return "keep"; }
        "clean" => { if !this.sketch_clean() { return false; } this.idea = (this.idea + 1) % content("ideas").len(); return "keep"; }
        "paper" => { this.paper = (this.paper + 1) % content("papers").len(); }
        "keep" => { this.keep_it(); return "keep"; }
        "again" => { this.play = 0.0; }
        "spin" => { this.spin = !this.spin; if !this.spin { this.turned = (this.turned / 360.0).round() * 360.0; } }
        "hang" => { if this.gallery_hang(this.shown) { this.seen = this.pictures.len() - 1; } return "keep"; }
        "down" => { this.gallery_down(this.seen); this.screen = "gallery"; this.shown = (); this.code = ""; return "keep"; }
        "copy" => {
            let one = this.shown;
            // (What was on the paper comes back with Undo)
            let was = this.art.lines;
            this.sketch_set(one.lines.split(" ")); if was.len() > 0 { this.art.back = [[0, was]]; }
            this.way = way_place(one.way); this.paper = one.paper; this.screen = "paint"; this.shown = (); this.code = "";
        }
        _ => { return false; }
    }
    sound("tap");
    "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.screen == "paint" {
        if this.sketch_key(key) { this.full_words(); return true; }
        switch key { "m" => { this.change_way(1); return true; } "n" => { this.change_way(-1); return true; } "p" => { this.on_spot("paper"); return true; } "k" => { this.keep_it(); return true; } _ => {} }
    } else if key == "Escape" { this.on_spot(if this.screen == "show" { "gallery" } else { "back" }); return true; }
    false
}
fn finished() { false }
fn status() { "" }

/* ---- Drawing ---- */

// A round paper with a rim, and a painting on it
fn draw_round(paper, x, y, size) {
    let color = content("papers")[paper][1];
    plain_oval(x - size * 0.018, y - size * 0.006, size * 1.036, size * 1.036, "#1a123c50");
    oval(x - size * 0.02, y - size * 0.02, size * 1.04, size * 1.04, mix("star", "#ffffff", 0.45));
    plain_oval(x - size * 0.004, y - size * 0.004, size * 1.008, size * 1.008, mix(color, "#000000", 0.35));
    plain_oval(x, y + size * 0.003, size, size * 0.998, color);
}
fn show_picture(one, x, y, size, how) {
    draw_round(one.paper, x, y, size);
    how.copies = copies_of(one.way, how.turn ?? 0.0);
    drawing(one.lines, x, y, size, content("inks"), content("papers")[one.paper][1], how);
}
// A small sign for each mirror: where its lines are, and one petal in each part
fn way_picture(name, x, y, s, color) {
    let line = switch name { "wings" => [[0.42, 0.75], [0.16, 0.55], [0.2, 0.22], [0.42, 0.42], [0.42, 0.75]], "window" => [[0.42, 0.42], [0.14, 0.36], [0.2, 0.14], [0.36, 0.14], [0.42, 0.42]], "whirl" => [[0.5, 0.05], [0.72, 0.1], [0.88, 0.26]], "posy" => [[0.5, 0.8], [0.24, 0.42], [0.5, 0.18], [0.76, 0.42], [0.5, 0.8]], "pinwheel" => [[0.5, 0.5], [0.56, 0.24], [0.78, 0.1]], "star" => [[0.5, 0.44], [0.4, 0.24], [0.5, 0.05]], "snow" => [[0.5, 0.5], [0.5, 0.06], [0.4, 0.16]], _ => [[0.5, 0.42], [0.42, 0.2], [0.5, 0.06]] };
    drawing(stroke("line", 0, switch name { "posy" => 9, "wings" | "window" => 6, "flower" => 4, _ => 5 }, line), x, y, s, [color], "light", #{ copies: copies_of(name, 0.0), most: 160 });
}

fn draw_paint() {
    let p = paper(); let papers = content("papers");
    // Two of you, one on each side of the mirror, who watch the brush
    let look = this.look;
    let busy = this.art.line.len() > 0;
    for side in 0..2 {
        let mood = if this.bloom > 0.0 { "joy" } else if busy { "surprised" } else { "happy" };
        goo_wearing(#{ name: "twin" + side, x: if side == 0 { 0.012 } else { 0.873 }, y: 0.132 + this.bloom * sin(this.bloom * 9.4) * -0.02, size: 0.115, color: "hero", mood: mood, look_x: if side == 0 { 0.7 + look[0] * 0.3 } else { -0.7 + look[0] * 0.3 }, look_y: 0.45 + look[1] * 0.5 }, ["beanie"]);
    }
    let one = #{ way: way_name(this.way), paper: this.paper, lines: this.sketch_all() };
    show_picture(one, p.x, p.y, p.size, #{ most: 7000, bright: 1.0 + wave(1.6, 0.0) * 0.2 + this.bloom * 0.3 });
    if this.sketch_empty() && this.art.line.len() == 0 {
        // Where the mirrors are, until something is painted
        let ink = if this.paper % 2 == 0 { "#ffffff" } else { "#2b2340" };
        way_picture(way_name(this.way), p.x + p.size * 0.1, p.y + p.size * 0.1, p.size * 0.8, fade(ink, 0.1));
        text_box(if this.idea < 0 { "Paint anywhere" } else { content("ideas")[this.idea] }, p.x + 0.2, p.y + 0.36, p.size - 0.4, 0.2, 0.06, fade(ink, 0.75));
    }
    if way_name(this.way) != "posy" { this.draw_sketch_pen(p.x, p.y, p.size); }
    else if this.art.pen { this.draw_sketch_pen(p.x + 0.32 * p.size, p.y + 0.32 * p.size, p.size * 0.36); }
    draw_button(spot("", 0.02, 0.02, 0.24, 0.085, ""), "Gallery", "calm", true);
    draw_button(spot("", 0.275, 0.02, 0.17, 0.085, ""), "Undo", "calm", this.art.back.len() > 0);
    draw_button(spot("", 0.46, 0.02, 0.17, 0.085, ""), "Clean", "calm", this.art.lines.len() > 0);
    draw_button(spot("", 0.645, 0.02, 0.16, 0.085, ""), "Paper", "calm", true);
    draw_button(spot("", 0.82, 0.02, 0.16, 0.085, ""), "Keep", "go", this.art.lines.len() > 0);
    this.draw_sketch_tools(1.065);
    for i in 0..8 {
        let x = 0.03 + i * 0.1185; let on = i == this.way;
        rect(x, 1.385, 0.1115, 0.135, 0.032, if on { "star" } else { "#3a2f78" });
        way_picture(way_name(i), x + 0.012, 1.408, 0.0875, if on { "ink" } else { "#d9d2ff" });
    }
    this.draw_note(0.98);
}
fn gallery_show(one, x, y, size) { show_picture(one, x, y, size, #{ most: 540 }); }
fn gallery_empty(x, y, size) { plain_oval(x, y, size, size, "#1a123c38"); ring(x + 0.01, y + 0.01, size - 0.02, size - 0.02, 0.004, "#ffffff30"); }
fn draw_walls() {
    rect(0.03, 0.03, 0.13, 0.095, 0.045, "shade"); sign("arrow", 0.064, 0.047, 0.062, 0.062, "light", 180);
    text(if demo() { "The gallery" } else { "Your gallery" }, 0.52, 0.08, 0.07, "light");
    let tried = 0; for w in content("ways") { for one in this.pictures { if one.way == w[0] { tried += 1; break; } } }
    this.draw_gallery();
    let words = if this.pictures.len() == 0 { "Paintings you keep hang here" } else if tried == 8 { "Every mirror hangs here. How lovely!" } else { "Painted with " + tried + " of the 8 mirrors" };
    text(words, 0.5, 1.525, 0.042, "light");
    this.draw_note(0.13);
}
fn draw_show() {
    // (It turns back to how it was painted when it stops)
    show_picture(this.shown, 0.045, 0.2, 0.91, #{ part: this.play, turn: glide("spin", this.turned), most: 7000, bright: 1.0 + wave(1.6, 0.0) * 0.25 });
    text(content("ways")[way_place(this.shown.way)][1], 0.5, 0.1, 0.08, "light");
    let words = if demo() { "" } else if this.code == "" { "Too full for a link, but it's all yours" } else { "The Share button sends this painting" };
    text(words, 0.5, 1.21, 0.038, "light");
    draw_button(spot("", 0.03, 1.26, 0.46, 0.115, ""), "Watch again", "calm", true);
    draw_button(spot("", 0.51, 1.26, 0.46, 0.115, ""), if this.spin { "Hold still" } else { "Spin" }, "calm", true);
    draw_button(spot("", 0.03, 1.4, 0.3, 0.12, ""), if this.seen < 0 { "Close" } else { "Gallery" }, "off", true);
    draw_button(spot("", 0.35, 1.4, 0.3, 0.12, ""), "Paint on", "go", true);
    if this.seen < 0 { draw_button(spot("", 0.67, 1.4, 0.3, 0.12, ""), "Hang it", "good", true); } else { draw_button(spot("", 0.67, 1.4, 0.3, 0.12, ""), "Take down", "off", true); }
    this.draw_note(0.14);
}
fn draw() {
    if this.screen == "gallery" { this.draw_walls(); } else if this.screen == "show" { this.draw_show(); } else { this.draw_paint(); }
    this.draw_demo_plan(content("inks")[this.art.color]);
    this.draw_talk();
}

/* ---- A demo: four paintings, each with another mirror, kept and hung in its gallery ---- */
fn demo_frame(seconds) {
    if this.auto != () && !this.demo_plays(seconds) { return; }
    let n = if this.auto == () { 0 } else { this.auto.n + 1 };
    if n % 4 == 0 { this.demo_open(n); this.told.push("start"); }
    this.auto.n = n; this.auto.plan = demo_painting(n % 4);
}
// Points as [how far from the middle, degrees from straight up], on the paper
fn rays(list) { let all = []; for p in list { let a = p[1] / 57.29578; all.push([0.5 + p[0] * sin(a), 0.5 - p[0] * cos(a)]); } all }
fn demo_painting(n) {
    let round = |from, r| { let all = []; for i in 0..13 { all.push([r, from + i * 30.0]); } all };
    let twist = []; for i in 0..15 { twist.push([0.012 + i * 0.0085, i * 40.0]); }
    // Each mirror, then its strokes as [brush, color, width, points], and the mirrors to try the same lines in
    let one = [
        [5, [["fill", 5, 1, [[0.1, 0], [0.2, 10], [0.34, 13], [0.46, 0], [0.34, -13], [0.2, -10], [0.1, 0]]], ["goo", 6, 2, [[0.14, 22.5], [0.26, 22.5], [0.36, 19], [0.45, 22.5]]], ["beads", 2, 1, [[0.17, 0], [0.28, 0], [0.4, 0]]], ["glow", 7, 1, [[0.48, 3], [0.43, 13], [0.48, 22.5]]], ["drip", 1, 2, [[0.03, 0], [0.07, 22]]]], [3, 6]],
        [2, [["fill", 0, 1, [[0.05, 0], [0.24, -12], [0.46, 8], [0.38, 32], [0.18, 30], [0.05, 0]]], ["goo", 1, 2, [[0.12, 42], [0.28, 46], [0.45, 60]]], ["beads", 2, 1, [[0.17, 8], [0.3, 12], [0.4, 18]]], ["drip", 4, 1, [[0.43, -8], [0.38, -20]]], ["glow", 5, 1, [[0.2, 52], [0.33, 58], [0.42, 68]]]], [5, 1]],
        [4, [["glow", 9, 1, [[0.03, 0], [0.25, 0], [0.47, 0]]], ["glow", 7, 1, [[0.28, 0], [0.42, 15]]], ["glow", 7, 1, [[0.16, 0], [0.29, 23]]], ["beads", 9, 1, [[0.32, 30], [0.46, 30]]], ["goo", 4, 1, [[0.13, 0], [0.15, 15], [0.13, 30]]]], [6, 0]],
        [7, [["fill", 6, 1, round.call(0.0, 0.15)], ["goo", 1, 2, twist], ["beads", 7, 2, round.call(0.0, 0.155)]], [5]]
    ][n];
    let plan = [["spot", "way" + one[0]]];
    for s in one[1] { plan += [["spot", "brush_" + s[0]], ["spot", "ink" + s[1]], ["spot", "wide" + s[2]], ["line", demo_curve(rays(s[3]))]]; }
    for way in one[2] { plan += [["spot", "way" + way], ["wait", 1.4]]; }
    plan + [["spot", "way" + one[0]], ["wait", 0.8], ["spot", "keep"], ["wait", 6.0], ["spot", "spin"], ["wait", 4.0], ["spot", "gallery"], ["wait", 2.0], ["spot", "back"], ["spot", "clean"], ["spot", "paper"]]
}

// On a phone held sideways: the paper, then the buttons and the brushes beside it
fn sideways() {
    if this.talking() || this.screen != "paint" { return (); }
    [[0.0, 0.106, 1.0, 0.939], [0.01, 0.01, 0.98, 0.095], [0.02, 1.06, 0.96, 0.29], [0.02, 1.38, 0.96, 0.145]]
}
