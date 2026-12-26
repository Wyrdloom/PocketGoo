// Tiny Quest. Six short tales, each a book on the shelf. A page in `content` is named by its tale and its own name, such as
// "2 whale": the place it's in (`set`, at a `time`), who's there (`goos`: [who, x, z, mood]), what's there (`props`: [name, x, how
// far to the front, or how high for what hangs, size]), the text, and the choices (`picks`: words, the page they lead `to`, what they
// `gives` you, what they `needs`, with a `hint`, and the endings each still `leads` to, by what's carried). A page with an `end` ends the tale.
//
// `found` has each ending found as "2 E5", `tried` each choice made as "2 whale 1", and `way` the pages gone through, with what
// was carried then, so a player can go back.

fn theme() { #{ button: "#6a45e8", good: "#1f8f5a", star: "star", shade: "#1f1740d8" } }
fn high() { 1.6 }

fn start(puzzle) {
    #{
        v: 1, screen: "shelf", tale: 0, page: "start", way: [], has: [], found: [], tried: [], snails: [], fresh: false, sparks: false, came: 0.0, poked: -1, poke: 0.0, words: "", pokes: 0,
        time: 0.0, note: "", note_time: 0.0, talk: [], said: 0, quiet: 0.0, told: []
    }
}
fn now() { content("" + this.tale + " " + this.page) }
fn ends_found(t) { let n = 0; let first = "" + t + " "; for f in this.found { if f.starts_with(first) { n += 1; } } n }
fn ends_all() { let n = 0; for t in content("tales") { n += t.ends.len(); } n }

/* ---- Turning pages ---- */

fn open_page(id) {
    this.page = id; this.came = 0.0; this.poked = -1; this.words = ""; this.fresh = false; this.screen = "page";
    let p = this.now();
    if p.end == () { return; }
    // (An ending is kept as soon as it's reached)
    let name = "" + this.tale + " " + id;
    if !this.found.contains(name) {
        this.found.push(name); this.fresh = true; sound("fresh"); fireworks(["star", "hero", "#ff6fa0", "#5fd08a"], 0.35);
        if this.found.len() == this.ends_all() { this.tell("all"); }
    } else { sound("win"); }
}
fn begin(t) { this.tale = t; this.way = []; this.has = []; this.open_page("start"); }
fn choose(i) {
    let p = this.now(); let k = p.picks[i];
    if k.needs != () && !this.has.contains(k.needs) { sound("no"); this.say_so(k.hint + "."); return "keep"; }
    let name = "" + this.tale + " " + this.page + " " + i;
    if !this.tried.contains(name) { this.tried.push(name); }
    this.way.push([this.page, this.has]);
    if k.gives != () && !this.has.contains(k.gives) { this.has.push(k.gives); }
    sound("pick"); sound("turn");
    this.open_page(k.to);
    true
}
// Whether a choice can still lead to an ending that hasn't been found
// from there, with what's carried
fn leads_on(k, has) { let tale = content("tales")[this.tale]; let ends = tale.ends; let held = ""; for c in tale.carry { if has.contains(c) { held += (if held == "" { "" } else { "+" }) + c; } } for e in k.leads[held] { if !this.found.contains("" + this.tale + " " + ends[e][0]) { return true; } } false }
// Back to the last page that has something left to find, or else just one back
fn go_back() {
    let i = this.way.len() - 1;
    while i >= 0 {
        let p = content("" + this.tale + " " + this.way[i][0]); let some = false;
        for k in p.picks { if (k.needs == () || this.way[i][1].contains(k.needs)) && this.leads_on(k, this.way[i][1]) { some = true; } }
        if some { break; }
        i -= 1;
    }
    if i < 0 { i = this.way.len() - 1; }
    if i < 0 { this.open_page("start"); return; }
    this.turn_back(i);
}
// To a page already read. What was found since stays found, which is why this isn't left to Undo.
fn turn_back(i) { let to = this.way[i]; this.way = this.way.extract(0, i); this.has = to[1]; sound("turn"); this.open_page(to[0]); }

/* ---- What goes on ---- */

fn on_frame(seconds) {
    if this.talk_frame(seconds) { return true; }
    let moving = this.note_time > 0.0;
    this.note_frame(seconds); this.time += seconds;
    if this.came < 1.6 { this.came += seconds; moving = true; }
    if this.poke > 0.0 { this.poke = max(this.poke - seconds, 0.0); moving = true; }
    moving
}
fn finished() { false }
fn status() {
    let n = this.found.len();
    "" + n + " of " + this.ends_all() + " endings"
}
fn share() {
    let n = this.found.len();
    if n > 0 { "I've found " + n + " of " + this.ends_all() + " endings in Tiny Quest, and every one's a good one." } else { "" }
}

/* ---- Buttons ---- */

fn book_box(i) { #{ x: 0.045 + (i % 3) * 0.31, y: 0.33 + (i / 3) * 0.555, w: 0.29, h: 0.51 } }
fn shelf_y(i) { if i < 3 { 2.35 } else { -1.15 } }
fn end_box(i) { #{ x: 0.06 + (i % 3) * 0.3, y: 0.66 + (i / 3) * 0.2, w: 0.28, h: 0.185 } }
fn quote_high(p) { if p.say == () { 0.0 } else { if p.say[1].len() > 40 { 0.145 } else { 0.1 } } }
fn text_high(p) { if p.text.len() > 125 { 0.2 } else if p.text.len() > 82 { 0.155 } else { 0.11 } }
fn panel_top(p) { let n = if p.end == () { p.picks.len() * 0.098 } else { 0.105 }; high() - 0.045 - n - text_high(p) - quote_high(p) - if p.end == () { 0.0 } else { 0.11 } }

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.screen == "shelf" { let all = []; let tales = content("tales"); for i in 0..tales.len() { let b = book_box(i); b.id = "book" + i; b.label = tales[i].name; all.push(b); } return all; }
    if this.screen == "cover" { return [#{ id: "shelf", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "Back to the shelf" }, #{ id: "read", x: 0.1, y: 1.41, w: 0.8, h: 0.13, label: "Read the tale" }]; }
    let p = this.now();
    let all = [#{ id: "cover", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "Close the book" }];
    let top = panel_top(p);
    if this.way.len() > 0 { all.push(#{ id: "page", x: 0.16, y: 0.03, w: 0.12, h: 0.12, label: "Back a page" }); }
    if p.end == () {
        all.push(#{ id: "hint", x: 0.85, y: 0.03, w: 0.12, h: 0.12, label: "Which choices lead to new endings" });
        for i in 0..p.picks.len() { all.push(#{ id: "pick" + i, x: 0.05, y: high() - 0.035 - (p.picks.len() - i) * 0.098, w: 0.9, h: 0.088, label: p.picks[i].w }); }
    } else {
        all.push(#{ id: "back", x: 0.05, y: high() - 0.14, w: 0.5, h: 0.1, label: "Try another way" }); all.push(#{ id: "again", x: 0.57, y: high() - 0.14, w: 0.38, h: 0.1, label: "From the start" });
    }
    this.look_at_it();
    let people = content("cast");
    for i in 0..p.goos.len() {
        let g = p.goos[i]; let s = 1.3 * (people[g[0]].size ?? 1.0); let at = on_screen(g[1], this.floor_of(p) + s * 0.45, g[2]);
        if at != () && at.y < top { let w = 0.13 * max(s, 0.8); all.push(#{ id: "goo" + i, x: limit(at.x - w / 2.0, 0.0, 1.0 - w), y: at.y - w / 2.0, w: w, h: w, label: people[g[0]].who }); }
    }
    let n = snail_at(p.set); let at = on_screen(n[0], n[1] + 0.12, n[2]);
    if at != () { all.push(#{ id: "snail", x: limit(at.x - 0.045, 0.0, 0.91), y: at.y - 0.045, w: 0.09, h: 0.09, label: if this.snails.contains(p.set) { "A snail you've met" } else { "Something tiny" } }); }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id.starts_with("book") { this.tale = parse_int(id.sub_string(4)); this.screen = "cover"; this.came = 0.0; sound("turn"); if this.told.len() == 0 { this.tell("start"); } return "fresh"; }
    if id.starts_with("pick") { return this.choose(parse_int(id.sub_string(4))); }
    if id.starts_with("goo") {
        let i = parse_int(id.sub_string(3)); let lines = content("cast")[this.now().goos[i][0]].pokes;
        this.poked = i; this.poke = 0.6; this.pokes += 1; sound("boing"); this.words = lines[this.pokes % lines.len()];
        return "keep";
    }
    switch id {
        "read" => { sound("turn"); this.begin(this.tale); return "fresh"; }
        "again" => { sound("turn"); this.begin(this.tale); return "fresh"; }
        "shelf" => { sound("tap"); this.screen = "shelf"; return "fresh"; }
        "cover" => { sound("tap"); this.screen = "cover"; this.came = 0.0; return "fresh"; }
        "back" => { this.go_back(); return "fresh"; }
        "page" => { this.turn_back(this.way.len() - 1); return "fresh"; }
        "hint" => { this.sparks = !this.sparks; sound("hint"); if this.sparks { this.say_so("A spark means a new ending that way."); } return "keep"; }
        "snail" => {
            let set = this.now().set;
            if this.snails.contains(set) { sound("tap"); this.say_so("The snail nods. You're old friends."); return "keep"; }
            this.snails.push(set); sound("snail"); this.say_so("You found a snail! " + this.snails.len() + " of " + content("sets").len() + ".");
            return "keep";
        }
        _ => return false
    }
}
fn on_key(key) {
    if this.talk_key(key) { return "keep"; }
    if key == "m" || key == "Escape" { return switch this.screen { "page" => this.on_spot("cover"), "cover" => this.on_spot("shelf"), _ => false }; }
    if this.screen == "page" && (key == "b" || key == "Backspace") { return if this.way.len() > 0 { this.on_spot("page") } else { this.on_spot("cover") }; }
    if this.screen == "page" && this.now().end == () {
        if ["1", "2", "3", "4"].contains(key) { let i = parse_int(key) - 1; return if i < this.now().picks.len() { this.choose(i) } else { false }; }
        if key == "h" { return this.on_spot("hint"); }
    }
    false
}

/* ---- Pictures ---- */

fn floor_of(p) { if p.set == "sea" { 0.62 } else { 0.0 } }
fn look_at_it() {
    let sway = if this.screen == "page" { max(1.0 - this.came, 0.0) } else { 0.0 };
    // (A tall card would cover their feet, so the picture moves up for it)
    let up = max(1.0 - panel_top(this.now()), 0.0) * 5.4;
    camera(sway * sway * 1.4, 3.1 - up, 10.6 + sway * sway * 1.6, 0, 0.35 - up, -0.4, 34);
}
// The colors of the sky at the top and low down, of the light, and how strong that is
fn air(set, time) {
    if set == "cellar" { return ["#241a48", "#4a3478", 0.8]; }
    if set == "deepsea" { return ["#0a3a6e", "#1fa0b4", 0.75]; }
    if set == "treehouse" { return ["#5a2f7a", "#a85a9a", 0.95]; }
    switch time {
        "night" | "lanterns" => ["#100c38", "#3a3288", 0.55], "stars" => ["#141048", "#5a46a8", 0.7], "dusk" => ["#6a4fc0", "#ffb08a", 0.85], "snow" => ["#a9cdf0", "#f2f8ff", 1.0],
        _ => switch set { "kitchen" => ["#ffcf9a", "#ffe9cf", 1.0], "forest" => ["#3f9fae", "#c9f0c0", 0.95], _ => ["#4fb0f5", "#dff4ff", 1.0] }
    }
}
fn snail_at(set) { switch set { "kitchen" => [2.5, 1.55, -2.4], "garden" => [-2.35, 0.95, -1.5], "street" => [2.35, 0.0, 0.2], "cellar" => [-2.5, 1.62, -2.2], "beach" => [2.45, 0.0, 0.3], "sea" => [-2.35, 1.0, -2.6], "hill" => [2.45, 0.0, 0.4], "sky" => [-2.2, 1.7, -2.2], "ship" => [-2.45, 1.0, -0.9], "island" => [2.4, 0.0, 0.5], "deepsea" => [-2.4, 0.0, 0.4], "track" => [2.45, 1.02, -1.2], "forest" => [-2.45, 0.0, 0.6], "treehouse" => [2.3, 1.95, -2.4], _ => [-2.4, 0.0, 0.5] } }
fn put_snail(x, y, z, met) {
    let c = if met { "#ffc83d" } else { "#ff8fb8" };
    solid_ball(#{ x: x, y: y + 0.06, z: z, w: 0.4, h: 0.12, d: 0.15, color: "#fff0d8" }); solid_ball(#{ x: x - 0.17, y: y + 0.15, z: z, w: 0.12, h: 0.18, d: 0.12, color: "#fff0d8" });
    solid_can(#{ x: x + 0.05, y: y + 0.2, z: z, w: 0.27, h: 0.15, tilt: 90, round: 0.06, color: c }); solid_can(#{ x: x + 0.05, y: y + 0.2, z: z + 0.03, w: 0.15, h: 0.13, tilt: 90, round: 0.04, color: mix(c, "#ffffff", 0.5) });
    for s in [-1, 1] { put_ball(x - 0.2, y + 0.29, z + s * 0.045, 0.045, "#2b2340"); }
}

fn draw_set(set, time) {
    let a = air(set, time); sky(a[0], a[1]); haze(a[1], 16, 46); sunlight(-0.45, 0.8, 0.6, a[2]);
    if model("set " + set, if time == "snow" { 2 } else { 1 }) { set_pieces(set, time == "snow"); end_model(); }
    solid_model("set " + set, #{});
    let dark = time == "night" || time == "stars" || time == "lanterns";
    if dark && set != "cellar" {
        if time != "night" && set == "hill" || set != "hill" { if model("stars") { for i in 0..60 { let s = 0.05 + luck(i * 3) * 0.12; put_lamp(luck(i * 7) * 22.0 - 11.0, 2.0 + luck(i * 5 + 1) * 6.5, -13.0 - luck(i) * 2.0, s, ["#ffffff", "#ffe9a8", "#cfe0ff"][i % 3]); } end_model(); } solid_model("stars", #{}); }
        put_lamp(3.1, 4.2, -9.0, 1.2, "#fff3c8");
    }
    if time == "lanterns" { for i in 0..9 { put_lamp(i * 0.72 - 2.9, 2.1 + sin(i * 1.3) * 0.3, -1.8 - luck(i) * 0.8, 0.34, ["#ffd76a", "#ff9ac0", "#8fe0ff"][i % 3]); } for x in [-3.1, 3.1] { put_can(x, 1.2, -2.0, 0.12, 2.6, "#7a5cc8"); } }
    if time == "snow" { for i in 0..26 { let y = 4.4 - (luck(i * 3) * 4.4 + this.time * 0.5) % 4.4; put_ball(luck(i * 7) * 7.0 - 3.5, y, luck(i * 5) * 4.0 - 3.0, 0.09, "#ffffff"); } }
    if set == "sea" { solid_block(#{ x: 0, y: -0.3, z: -8, w: 40, h: 0.6, d: 24, color: if time == "milk" { "#f4f0ff" } else { "#2f9fe0" }, look: "water", flow: this.time * 0.5 }); }
    if set == "beach" { solid_block(#{ x: 0, y: -0.22, z: -9.6, w: 40, h: 0.5, d: 14, color: "#38b4e8", look: "water", flow: this.time * 0.5 }); }
    if set == "island" { solid_block(#{ x: 0, y: -1.7, z: -5, w: 44, h: 0.5, d: 30, color: "#38a4e0", look: "water", flow: this.time * 0.5 }); }
    if set == "ship" { solid_block(#{ x: 0, y: -1.6, z: -12, w: 50, h: 0.5, d: 24, color: "#2f9fe0", look: "water", flow: this.time * 0.6 }); }
    if set == "sky" && !dark { if model("rainbow") { for i in 0..5 { let r = 3.9 - i * 0.28; for k in 0..20 { let a = k * 0.1653 - 1.57; solid_block(#{ x: sin(a) * r, y: cos(a) * r - 0.4, z: -5.4, w: r * 0.18, h: 0.26, d: 0.1, roll: a * 57.3, color: ["#ff7f8f", "#ffb35a", "#ffe27a", "#7fd88a", "#7fb0ff"][i] }); } } end_model(); } solid_model("rainbow", #{}); }
    if set == "deepsea" { for i in 0..12 { let y = (luck(i) * 5.0 + this.time * 0.5) % 5.0; solid_ball(#{ x: luck(i * 3) * 7.0 - 3.5, y: y, z: -2.0 - luck(i * 5) * 2.0, size: 0.12 + luck(i * 7) * 0.14, color: "#bff4ff80", look: "jelly" }); } }
}
fn put_cloud(x, y, z, s, c) { for b in [[0.0, 0.0, 0.0, 1.0], [-0.55, -0.1, 0.05, 0.7], [0.55, -0.12, 0.02, 0.74], [-0.24, 0.24, -0.05, 0.72], [0.28, 0.2, -0.08, 0.66]] { solid_ball(#{ x: x + b[0] * s, y: y + b[1] * s, z: z + b[2] * s, w: b[3] * s, h: b[3] * s * 0.78, d: b[3] * s * 0.8, color: c }); } }
fn put_hills(color, far) { for i in 0..5 { solid_ball(#{ x: i * 5.2 - 10.4, y: -1.2, z: -11.0 - i % 2 * 2.5, w: 8.4, h: 4.6 + i % 2 * 1.4, d: 5.0, color: if i % 2 == 0 { color } else { far }, look: "grass" }); } }
fn put_house(x, z, w, h, wall, roof) {
    stand_box(x, 0, z, w, h, w * 0.8, wall); solid_can(#{ x: x, y: h + w * 0.34, z: z, w: w * 1.32, h: w * 0.7, top: 0.06, sides: 6, turn: 30, color: roof });
    solid_block(#{ x: x, y: 0.5, z: z + w * 0.4, w: w * 0.3, h: 1.0, d: 0.1, round: 0.04, color: roof }); for s in [-1, 1] { solid_block(#{ x: x + s * w * 0.27, y: h * 0.68, z: z + w * 0.4, w: w * 0.24, h: w * 0.26, d: 0.08, round: 0.04, color: "#ffe79a", look: "glow" }); }
}
// A teapot, `s` wide, standing at y: a round pot on a foot, a spout that bends, a handle, a lid with a knob, and painted flowers
fn build_teapot(x, y, z, s, color, dark) {
    let pale = mix(color, "#ffffff", 0.45); let far = s / 2.0;
    put_can(x, y + s * 0.03, z, s * 0.52, s * 0.07, dark); solid_ball(#{ x: x, y: y + s * 0.43, z: z, w: s, h: s * 0.8, color: color }); put_can(x, y + s * 0.79, z, s * 0.5, s * 0.06, dark); solid_ball(#{ x: x, y: y + s * 0.82, z: z, w: s * 0.44, h: s * 0.17, color: pale }); put_ball(x, y + s * 0.94, z, s * 0.13, "#ffc83d");
    // The spout, bent up in five parts, and a lip
    for i in 0..5 { put_ball(x + far * [0.86, 1.02, 1.14, 1.23, 1.33][i], y + s * [0.34, 0.41, 0.5, 0.6, 0.69][i], z, s * [0.3, 0.25, 0.21, 0.18, 0.16][i], color); } solid_can(#{ x: x + far * 1.38, y: y + s * 0.73, z: z, w: s * 0.19, h: s * 0.05, roll: 35, color: "#ffc83d" });
    for i in 0..9 { let a = i * 0.39; put_ball(x - far * 0.9 - sin(a) * s * 0.2, y + s * 0.43 + cos(a) * s * 0.21, z, s * 0.1, dark); }
    for k in 0..3 { let a = (k - 1) * 0.72; let px = x + sin(a) * far * 0.93; let pz = z + cos(a) * far * 0.93; let py = y + s * (0.44 + (k % 2) * 0.05); for i in 0..5 { let q = i * 1.2566; put_ball(px + sin(q) * s * 0.055 * cos(a), py + cos(q) * s * 0.055, pz - sin(q) * s * 0.055 * sin(a), s * 0.075, "#ffffff"); } put_ball(px + sin(a) * s * 0.02, py, pz + cos(a) * s * 0.02, s * 0.065, "#ffc83d"); }
}
fn put_shelf(x, y, z, w) {
    put_box(x, y, z, w, 0.12, 0.7, "#e0b4ff", 0.04);
    for i in 0..(w / 0.42).to_int() { let k = x - w / 2.0 + 0.26 + i * 0.42; let c = ["#ff7f8f", "#5fc8e8", "#ffc84a", "#7fd88a", "#a98bf5"][i % 5]; if i % 3 == 2 { put_ball(k, y + 0.21, z, 0.33, c); put_can(k, y + 0.4, z, 0.13, 0.16, mix(c, "#ffffff", 0.4)); put_can(k, y + 0.5, z, 0.15, 0.09, "#c98a5a"); } else {
            // (A jar with a neck, a cloth lid tied with string, and a label)
            let h = 0.36 + i % 2 * 0.14; solid_can(#{ x: k, y: y + 0.06 + h / 2.0, z: z, w: 0.32, h: h, round: 0.07, color: c }); put_can(k, y + 0.08 + h, z, 0.25, 0.09, "#ffffff"); put_can(k, y + 0.14 + h, z, 0.33, 0.06, mix(c, "#2b2340", 0.3), 0.8); put_ball(k, y + 0.19 + h, z, 0.1, "#ffc83d"); put_box(k, y + 0.05 + h * 0.5, z + 0.16, 0.19, 0.16, 0.03, "#ffffff", 0.015);
        } }
}
fn set_pieces(set, snowy) {
    let grass = if snowy { "#eef6ff" } else { "#62c65a" };
    switch set {
        "kitchen" => {
            solid_block(#{ x: 0, y: -0.25, z: 0.3, w: 40.0, h: 0.5, d: 4.4, round: 0.16, color: "#ff9d8a" }); put_box(0, -3.4, 0.2, 39.6, 6.0, 4.0, "#7fc9c0");
            for y in 0..7 { for x in -14..25 { solid_block(#{ x: x * 0.92 - 4.6, y: y * 0.92 + 0.3, z: -2.95, w: 0.88, h: 0.88, d: 0.2, round: 0.05, color: if (x + y) % 2 == 0 { "#ffe3ee" } else { "#ffd0e0" } }); } }
            // A window with the garden behind it
            put_box(1.5, 2.95, -2.82, 2.3, 1.9, 0.14, "#8fd8ff", 0.05); solid_ball(#{ x: 1.0, y: 2.25, z: -2.74, w: 1.4, h: 0.7, d: 0.05, color: "#7fd06a" }); solid_ball(#{ x: 2.1, y: 2.3, z: -2.73, w: 1.1, h: 0.8, d: 0.05, color: "#5fb85a" }); put_ball(2.2, 3.45, -2.72, 0.32, "#ffe27a");
            for s in [[1.5, 3.94, 2.6, 0.16], [1.5, 1.96, 2.7, 0.18], [0.34, 2.95, 0.16, 2.0], [2.66, 2.95, 0.16, 2.0], [1.5, 2.95, 0.1, 1.9]] { put_box(s[0], s[1], -2.66, s[2], s[3], 0.22, "#ffffff", 0.05); }
            put_shelf(-2.2, 2.6, -2.6, 2.2);
            // The kettle, the jar, and a pile of cups
            build_teapot(-2.7, 0.0, -1.5, 1.62, "#5a8cf5", "#3f6fe0");
            // A jar of candy with a lid, and a label tied on
            solid_can(#{ x: 2.75, y: 0.8, z: -1.6, w: 1.25, h: 1.6, round: 0.16, color: "#bfeaff90", look: "jelly" }); put_can(2.75, 1.6, -1.6, 1.16, 0.12, "#ffffff"); put_can(2.75, 1.74, -1.6, 1.24, 0.2, "#ff7f8f"); for i in 0..14 { let a = i * 0.4488; put_box(2.75 + sin(a) * 0.62, 1.74, -1.6 + cos(a) * 0.62, 0.09, 0.2, 0.09, "#ffa0ac", 0.03); } put_ball(2.75, 1.92, -1.6, 0.24, "#ffc83d");
            for i in 0..12 { let a = i * 2.4; let c = ["#ff9d8a", "#ffc83d", "#a98bf5", "#7fd88a"][i % 4]; let x = 2.75 + sin(a) * 0.36; let y = 0.2 + (i / 3) * 0.27; let z = -1.5 + cos(a) * 0.26; put_ball(x, y, z, 0.28, c); for q in [-1, 1] { solid_can(#{ x: x + q * 0.17, y: y, z: z, w: 0.17, h: 0.13, top: 0.2, roll: q * -90, color: c }); } }
            put_box(2.75, 0.85, -0.96, 0.6, 0.42, 0.05, "#ffffff", 0.03); put_ball(2.75, 0.85, -0.93, 0.18, "#ff7f8f");
            // Three cups in a pile, each with its handle, a foot, and a stripe
            for i in 0..3 { let c = ["#ffc83d", "#7fd88a", "#ff8ab8"][i]; let y = 0.05 + i * 0.36; let x = 0.1 + [0.0, 0.05, -0.02][i]; put_can(x, y + 0.02, -2.1, 0.36, 0.06, mix(c, "#2b2340", 0.2)); solid_can(#{ x: x, y: y + 0.2, z: -2.1, w: 0.5, h: 0.32, top: 1.32, round: 0.04, color: c }); put_can(x, y + 0.35, -2.1, 0.7, 0.05, "#ffffff"); put_can(x, y + 0.2, -2.1, 0.6, 0.06, "#ffffff"); let side = if i == 1 { -1 } else { 1 }; for k in 0..5 { let a = k * 0.7 - 1.4; put_ball(x + side * (0.3 + cos(a) * 0.16), y + 0.2 + sin(a) * 0.13, -2.05, 0.1, c); } }
        }
        "garden" => {
            solid_block(#{ x: 0, y: -0.5, z: -5, w: 40, h: 1.0, d: 24, color: grass, look: "grass" }); put_hills("#5fbf6a", "#4aa86a");
            for i in 0..13 { solid_block(#{ x: i * 0.62 - 3.72, y: 0.56, z: -1.9, w: 0.44, h: 1.1 + (i % 2) * 0.14, d: 0.14, round: 0.06, color: "#ffffff" }); } put_box(0, 0.45, -2.0, 8.2, 0.14, 0.1, "#e6defc"); put_box(0, 0.85, -2.0, 8.2, 0.14, 0.1, "#e6defc");
            for r in 0..2 { solid_block(#{ x: 0.2 + r * 0.2, y: 0.03, z: -0.55 - r * 0.7, w: 4.2, h: 0.2, d: 0.48, round: 0.09, color: "#8a5c6a" }); for i in 0..7 { let x = i * 0.6 - 1.6 + r * 0.2; solid_can(#{ x: x, y: 0.16, z: -0.55 - r * 0.7, w: 0.2, h: 0.18, color: "#ff8a3d" }); for s in [-1, 0, 1] { solid_ball(#{ x: x + s * 0.08, y: 0.42, z: -0.55 - r * 0.7, w: 0.08, h: 0.42, d: 0.08, roll: -s * 22, color: "#3fae5a" }); } } }
            solid_tree(#{ x: -3.5, y: 0, z: -3.6, w: 2.6, h: 3.9, color: "#58c06a", trunk: "#9a6a8a", seed: 3 }); solid_tree(#{ x: 3.7, y: 0, z: -4.2, w: 2.8, h: 4.4, color: "#8fd85a", trunk: "#9a6a8a", seed: 5 });
            for i in 0..9 { let x = luck(i * 3) * 7.0 - 3.5; put_flower(x, 0.0, 0.9 + luck(i * 5) * 0.9, 0.34, ["#ff6f8f", "#ffc83d", "#a98bf5", "#ffffff"][i % 4]); }
        }
        "street" => {
            solid_block(#{ x: 0, y: -0.5, z: -5, w: 40, h: 1.0, d: 24, color: grass, look: "grass" });
            solid_block(#{ x: 0, y: 0.0, z: 0.6, w: 14, h: 0.08, d: 2.6, round: 0.03, color: if snowy { "#dfeaf8" } else { "#b9b0dc" } }); for i in 0..22 { solid_block(#{ x: i * 0.62 - 6.6, y: 0.05, z: 0.1 + (i % 3) * 0.6, w: 0.5, h: 0.06, d: 0.4, round: 0.03, color: if snowy { "#f4f8ff" } else { "#cac2ea" } }); }
            let roofs = if snowy { ["#ffffff", "#f4f8ff", "#ffffff", "#f4f8ff"] } else { ["#ff6f7f", "#5a7cf0", "#ffb03a", "#3fae9a"] };
            for i in 0..4 { put_house(i * 2.05 - 3.1, -2.5 - i % 2 * 0.5, 1.7, 1.9 + i % 2 * 0.6, ["#ffe0b8", "#ffc9da", "#cfe6ff", "#e0d2ff"][i], roofs[i]); }
            for x in [-2.9, 2.9] { put_can(x, 0.95, -0.9, 0.11, 1.9, "#5a4a9a"); put_lamp(x, 2.0, -0.9, 0.4, "#ffe79a"); put_can(x, 2.24, -0.9, 0.3, 0.1, "#5a4a9a"); }
            put_hills("#6fc87a", "#58b47a");
        }
        "cellar" => {
            put_box(0, -0.25, -1, 40, 0.5, 8, "#6a5a9e"); put_box(0, -3.5, -1.2, 39.6, 6.0, 7.8, "#4a3f7a"); for r in 0..7 { for i in -14..24 { solid_block(#{ x: i * 1.1 - 5.0 + r % 2 * 0.5, y: r * 0.95 + 0.4, z: -3.3, w: 1.04, h: 0.88, d: 0.5, round: 0.12, color: ["#5a4a92", "#64539e", "#53448a"][(i * 2 + r + 60) % 3] }); } }
            for r in 0..4 { for i in -12..20 { solid_block(#{ x: i * 1.1 - 3.9 + r % 2 * 0.5, y: 0.02, z: r * 0.95 - 1.5, w: 1.0, h: 0.12, d: 0.86, round: 0.05, color: if (i + r) % 2 == 0 { "#7a69b2" } else { "#7262a8" } }); } }
            put_shelf(-2.5, 1.5, -2.6, 1.9); put_shelf(2.7, 2.6, -2.6, 1.9);
            for x in [-1.0, 1.5] { put_can(x, 3.7, -2.0, 0.05, 1.2, "#3a2f66"); put_lamp(x, 3.0, -2.0, 0.42, "#ffd76a"); solid_can(#{ x: x, y: 3.24, z: -2.0, w: 0.66, h: 0.22, top: 0.4, color: "#ff8a6a" }); }
            for p in [[-3.3, 0.55], [-3.9, 0.4], [3.6, 0.6]] { draw_barrel(p[0], 0.0, -1.5, p[1] * 1.76, p[1] * 2.0, "#c05a8a", "#ffc83d"); }
        }
        "beach" => {
            solid_block(#{ x: 0, y: -0.5, z: 0, w: 40, h: 1.0, d: 6.0, round: 0.4, color: "#ffd89a" }); for i in 0..5 { solid_ball(#{ x: i * 2.0 - 4.2, y: 0.0, z: -1.6 + i % 2 * 0.5, w: 2.6, h: 0.42, d: 1.2, color: "#ffe2b0" }); }
            grow_palm(-2.9, 0, -1.5, 1.25, 3.3, 0.7); grow_palm(3.4, 0, -2.0, 1.1, 2.7, -0.6);
            solid_ball(#{ x: 2.2, y: -0.2, z: -9.5, w: 4.0, h: 2.2, d: 2.4, color: "#6fc87a", look: "grass" }); for p in [[-1.6, 1.6, "#ff8fb0"], [1.9, 1.75, "#ffffff"], [-2.5, 0.6, "#a98bf5"]] { solid_ball(#{ x: p[0], y: 0.07, z: p[1], w: 0.3, h: 0.18, d: 0.26, color: p[2] }); }
            put_cloud(-2.4, 4.4, -8.0, 1.7, "#ffffff"); put_cloud(3.0, 3.8, -10.0, 1.5, "#ffffff");
        }
        "sea" => {
            solid_ball(#{ x: 0, y: 0.24, z: 0.2, w: 4.4, h: 1.2, d: 2.0, color: "#ff7a5c" }); solid_ball(#{ x: 0, y: 0.5, z: 0.2, w: 3.9, h: 0.5, d: 1.6, color: "#ffd7a0" }); put_can(-0.1, 1.9, -0.5, 0.14, 3.2, "#8a5cc8");
            solid_block(#{ x: 0.75, y: 2.35, z: -0.55, w: 1.5, h: 1.7, d: 0.06, round: 0.03, color: "#ffffff" }); solid_block(#{ x: 0.75, y: 2.35, z: -0.54, w: 1.5, h: 0.4, d: 0.08, round: 0.03, color: "#ff6f8f" }); solid_can(#{ x: 0.15, y: 3.5, z: -0.5, w: 0.3, h: 0.5, top: 0.0, roll: -90, color: "#ffc83d" });
            put_cloud(-2.7, 3.8, -8.0, 1.7, "#ffffff"); put_cloud(2.6, 4.6, -9.0, 1.9, "#ffffff"); for p in [[-2.35, -2.6, 1.0], [3.6, -5.0, 1.8], [-5.0, -7.0, 2.2]] { solid_block(#{ x: p[0], y: 0.4, z: p[1], w: p[2] * 1.1, h: 1.2, d: p[2], round: 0.2, turn: 20, color: "#8a86c8", look: "rock" }); }
        }
        "hill" => {
            solid_ball(#{ x: 0, y: -4.0, z: -0.6, w: 15, h: 8.2, d: 9, color: "#5cbf62", look: "grass" }); put_hills("#4aa86a", "#3f987a");
            solid_tree(#{ x: -3.1, y: -0.3, z: -2.1, w: 2.2, h: 3.4, color: "#58c08a", trunk: "#8a6a9a", seed: 2 }); solid_tree(#{ x: 3.4, y: -0.5, z: -2.6, w: 1.9, h: 2.9, color: "#6ad07a", trunk: "#8a6a9a", seed: 8 });
            for i in 0..8 { put_flower(luck(i * 3) * 5.6 - 2.8, -0.06, 0.9 + luck(i * 5) * 0.7, 0.3, ["#ffffff", "#ffc83d", "#ff8fb0"][i % 3]); }
        }
        "sky" => {
            put_cloud(0.0, -0.75, 0.6, 3.6, "#ffffff"); put_cloud(-3.3, -0.9, 0.0, 2.4, "#f0eaff"); put_cloud(3.4, -0.9, 0.1, 2.4, "#ffeaf4"); solid_ball(#{ x: 0, y: -0.42, z: 0.9, w: 7.4, h: 0.86, d: 2.8, color: "#ffffff" });
            for p in [[-2.6, 1.2, -2.8, 1.5], [2.9, 2.4, -4.0, 1.8], [-3.4, 3.6, -6.0, 2.0], [0.9, 3.9, -8.0, 1.8]] { put_cloud(p[0], p[1], p[2], p[3], "#f6f2ff"); }
        }
        "ship" => {
            for i in 0..12 { solid_block(#{ x: i * 0.62 - 3.4, y: -0.1, z: 0, w: 0.59, h: 0.2, d: 4.4, round: 0.04, color: if i % 2 == 0 { "#ffb37a" } else { "#f8a56c" } }); }
            for s in 0..9 { solid_can(#{ x: s * 0.85 - 3.4, y: 0.42, z: -1.6, w: 0.18, h: 0.86, round: 0.05, color: "#ffffff" }); } put_box(0, 0.88, -1.6, 7.4, 0.18, 0.3, "#e0486a", 0.06); put_box(0, -0.7, -1.8, 7.8, 1.1, 0.3, "#5a45c8", 0.1);
            put_can(0, 2.6, -1.9, 0.26, 5.6, "#8a5cc8"); solid_block(#{ x: 0, y: 3.2, z: -2.05, w: 4.4, h: 2.3, d: 0.1, round: 0.05, color: "#ffffff" }); for i in 0..3 { solid_block(#{ x: i * 1.5 - 1.5, y: 3.2, z: -2.03, w: 0.7, h: 2.3, d: 0.12, round: 0.05, color: "#ff6f8f" }); } put_can(0, 4.36, -2.0, 0.16, 0.16, "#ffc83d");
            // Its wheel: a rim with a stripe, eight turned spokes with grips, and a gold hub, on a stand
            solid_can(#{ x: 2.7, y: 0.9, z: -0.98, w: 0.9, h: 0.04, tilt: 90, color: "#5a3a8a" }); for i in 0..16 { let a = i * 22.5; let q = a.to_radians(); solid_block(#{ x: 2.7 + sin(q) * 0.47, y: 0.9 + cos(q) * 0.47, z: -0.9, w: 0.2, h: 0.13, d: 0.13, roll: a, round: 0.04, color: if i % 2 == 0 { "#c0502a" } else { "#d8683c" } }); }
            for i in 0..4 { solid_can(#{ x: 2.7, y: 0.9, z: -0.88, w: 0.075, h: 1.3, roll: i * 45, color: "#ffb37a" }); } for i in 0..8 { let q = i * 0.7854; put_egg(2.7 + sin(q) * 0.68, 0.9 + cos(q) * 0.68, -0.88, 0.14, 0.14, 0.14, "#ffc83d"); } solid_can(#{ x: 2.7, y: 0.9, z: -0.84, w: 0.3, h: 0.14, tilt: 90, round: 0.04, color: "#ffc83d" }); put_ball(2.7, 0.9, -0.76, 0.14, "#fff0b0");
            put_box(2.7, 0.35, -1.12, 0.3, 0.8, 0.22, "#8a5cc8", 0.05); put_box(2.7, 0.05, -1.1, 0.6, 0.14, 0.44, "#6a45a8", 0.04);
            for x in [-2.6, -3.3] { draw_barrel(x, 0.0, -1.0, 0.7, 0.88, "#c05a8a", "#ffc83d"); }
            put_cloud(-3.6, 3.7, -8.0, 1.7, "#ffffff"); put_cloud(3.8, 4.3, -10.0, 2.0, "#ffffff");
        }
        "island" => {
            // The back of somebody very large, with palms on it
            solid_ball(#{ x: 0, y: -1.6, z: 0.2, w: 9.0, h: 3.3, d: 5.2, color: "#4fbf8a", look: "grass" }); for i in 0..9 { solid_ball(#{ x: luck(i * 3) * 6.4 - 3.2, y: -0.1 - abs(luck(i * 3) - 0.5) * 1.2, z: 0.6 - luck(i * 7) * 2.0, w: 0.7, h: 0.3, d: 0.6, color: "#3fa87a" }); }
            grow_palm(-2.2, -0.35, -1.0, 1.1, 2.6, -0.4); grow_palm(2.4, -0.4, -1.2, 1.2, 2.9, 0.5);
            // Its face, looking back over its shoulder
            solid_ball(#{ x: 0.1, y: 0.1, z: -3.6, w: 3.8, h: 3.2, d: 2.6, color: "#5fcf9a" }); for s in [-1, 1] { put_ball(0.1 + s * 0.74, 0.95, -2.52, 0.62, "#ffffff"); put_ball(0.1 + s * 0.7, 0.98, -2.26, 0.3, "#2b2340"); put_ball(0.16 + s * 0.7, 1.06, -2.12, 0.09, "#ffffff"); solid_ball(#{ x: 0.1 + s * 1.2, y: 0.42, z: -2.52, w: 0.5, h: 0.24, d: 0.2, color: "#ff9ac0" }); }
            solid_ball(#{ x: 0.1, y: 0.42, z: -2.36, w: 0.62, h: 0.18, d: 0.12, color: "#2f7a5a" }); put_cloud(-3.6, 3.9, -9.0, 1.8, "#ffffff"); put_cloud(3.6, 4.4, -9.0, 1.6, "#ffffff");
        }
        "deepsea" => {
            solid_block(#{ x: 0, y: -0.5, z: -3, w: 34, h: 1.0, d: 16, round: 0.3, color: "#e6c9a8" }); for i in 0..3 { put_house(i * 2.5 - 2.6, -2.7 - i % 2 * 0.6, 1.6, 1.9 + i % 2 * 0.7, ["#ff9ac0", "#ffd27a", "#a9a0ff"][i], ["#a04fc0", "#e0604f", "#2f8fae"][i]); }
            for i in 0..11 { let x = [-3.4, -2.9, -2.4, 2.6, 3.1, 3.6, -1.2, 1.3, 0.2, -3.8, 4.0][i]; for k in 0..5 { solid_ball(#{ x: x + sin(k * 1.2 + i) * 0.13, y: 0.2 + k * 0.32, z: -1.5 - i % 3 * 0.4, w: 0.18, h: 0.44, d: 0.1, color: if i % 2 == 0 { "#3fc48a" } else { "#5fd8a8" } }); } }
            for p in [[-2.9, 0.8, "#ff7f6f"], [2.9, 0.6, "#ff9a4a"]] { for k in 0..5 { solid_can(#{ x: p[0] + (k - 2) * 0.17, y: 0.34, z: p[1] - 1.2, w: 0.15, h: 0.7 - abs(k - 2) * 0.14, round: 0.06, roll: (2 - k) * 14, color: p[2] }); } }
            for i in 0..6 { let x = i * 1.2 - 3.0; let y = 2.5 + luck(i) * 1.4; solid_ball(#{ x: x, y: y, z: -2.6, w: 0.44, h: 0.26, d: 0.14, color: ["#ffc83d", "#ff7f8f", "#8fe0ff"][i % 3] }); solid_can(#{ x: x - 0.28, y: y, z: -2.6, w: 0.24, h: 0.2, top: 0.1, roll: -90, color: ["#ffc83d", "#ff7f8f", "#8fe0ff"][i % 3] }); }
        }
        "track" => {
            solid_block(#{ x: 0, y: -0.5, z: -5, w: 40, h: 1.0, d: 24, color: grass, look: "grass" }); solid_block(#{ x: 0, y: 0.0, z: 1.0, w: 16, h: 0.1, d: 2.5, round: 0.03, color: "#ff9a6a" }); for z in [0.4, 1.3] { put_box(0, 0.06, z, 16, 0.03, 0.07, "#ffffff"); }
            for r in 0..5 { for c in 0..3 { put_box(2.62 + c * 0.24, 0.07, 0.02 + r * 0.46, 0.24, 0.04, 0.46, if (r + c) % 2 == 0 { "#ffffff" } else { "#2b2340" }); } }
            for x in [2.86] { for z in [-0.35] { put_can(x, 1.5, z, 0.16, 3.0, "#ffffff"); } } solid_block(#{ x: 2.2, y: 2.6, z: -0.35, w: 1.4, h: 0.62, d: 0.08, round: 0.05, color: "#e0486a" }); solid_star(#{ x: 2.2, y: 2.6, z: -0.28, w: 0.44, h: 0.44, d: 0.08, color: "#ffc83d" });
            // The stand, with a crowd of small round friends
            for r in 0..3 { solid_block(#{ x: -0.4, y: 0.25 + r * 0.42, z: -1.5 - r * 0.6, w: 5.6, h: 0.5 + r * 0.1, d: 0.62, round: 0.06, color: ["#7a5cf0", "#8f74f5", "#a48cf9"][r] }); for i in 0..9 { let x = i * 0.6 - 2.8 + r % 2 * 0.25; let c = ["#ff7f8f", "#ffc84a", "#5fc8a8", "#6aa8ff", "#d88af5"][(i * 2 + r) % 5]; let y = 0.72 + r * 0.46; solid_can(#{ x: x, y: y, z: -1.45 - r * 0.6, w: 0.42, h: 0.46, top: 0.62, round: 0.18, color: c }); for s in [-1, 1] { put_ball(x + s * 0.075, y + 0.05, -1.23 - r * 0.6, 0.07, "#2b2340"); } } }
            put_box(2.45, 0.55, -1.2, 0.5, 0.9, 0.3, "#ffffff", 0.05); put_hills("#5fbf6a", "#4aa86a");
        }
        "forest" => {
            solid_block(#{ x: 0, y: -0.5, z: -5, w: 40, h: 1.0, d: 24, color: "#4fae6a", look: "grass" });
            for p in [[-3.6, -1.8, 1.0], [3.7, -1.9, 1.1], [-1.9, -3.4, 1.0], [1.5, -4.0, 1.2], [-4.6, -4.4, 1.3], [4.4, -4.6, 1.2], [0.0, -6.0, 1.3], [-2.8, -6.6, 1.3], [3.0, -6.8, 1.3]] { solid_can(#{ x: p[0], y: 2.8, z: p[1], w: p[2] * 0.95, h: 6.4, top: 0.8, round: 0.1, color: ["#8a5a9a", "#7a5290"][(p[0].abs()).to_int() % 2] }); put_bush(p[0], 5.0, p[1], 3.2, 2.2, "#3f9f6a"); for s in 0..3 { let a = s * 2.1 + p[0]; put_egg(p[0] + sin(a) * 0.45, 0.05, p[1] + cos(a) * 0.45, 0.7, 0.4, 0.7, "#8a5a9a"); } }
            grow_toadstool(-2.2, 0, -0.7, 0.8, "#ff5f6f"); grow_toadstool(-2.75, 0, -0.3, 0.5, "#ff8a5c"); grow_toadstool(2.75, 0, -0.5, 0.66, "#a98bf5"); for i in 0..7 { put_bush(luck(i * 7) * 9.0 - 4.5, 0.1, -2.4 - luck(i) * 1.4, 1.0, 0.8, "#5fc07a"); }
            for i in 0..7 { put_flower(luck(i * 3) * 6.0 - 3.0, 0, 0.9 + luck(i * 5) * 0.8, 0.26, ["#ffffff", "#ffd76a"][i % 2]); }
        }
        "treehouse" => {
            put_box(0, -0.2, -0.6, 40, 0.4, 5.6, "#e89ac8"); put_box(0, -3.4, -0.7, 39.6, 6.0, 5.4, "#8a4f98"); solid_can(#{ x: 0.2, y: 0.03, z: -0.9, w: 3.0, h: 0.1, color: "#ffffff" }); solid_can(#{ x: 0.2, y: 0.06, z: -0.9, w: 2.7, h: 0.1, color: "#4fc0f0" });
            for i in -16..28 { solid_block(#{ x: i * 0.86 - 4.7, y: 3.7, z: -3.2, w: 0.82, h: 8.0, d: 0.3, round: 0.1, color: if i % 2 == 0 { "#b86ab8" } else { "#ac60ae" } }); }
            for i in 0..8 { solid_block(#{ x: -3.5 + i * 0.42, y: 0.2 + i * 0.4, z: -2.5, w: 0.5, h: 0.2, d: 0.9, round: 0.06, color: "#ffd27a" }); }
            for r in 0..2 { put_box(2.4, 1.85 + r * 1.05, -2.75, 2.4, 0.13, 0.6, "#ffd27a", 0.04); for i in 0..9 { let h = 0.5 + luck(i * 3 + r) * 0.26; if r == 0 && i > 5 { continue; } solid_block(#{ x: 1.4 + i * 0.24, y: 1.92 + r * 1.05 + h / 2.0, z: -2.75, w: 0.2, h: h, d: 0.44, round: 0.03, color: ["#ff6f7f", "#5fc8e8", "#ffc84a", "#7fd88a", "#8a7bf5"][(i + r) % 5] }); } }
            put_can(0, 4.0, -1.6, 0.05, 1.0, "#6a3f8a"); for i in 0..5 { let a = i * 1.2566; put_lamp(sin(a) * 0.5, 3.4, -1.6 + cos(a) * 0.5, 0.24, "#ffe79a"); } solid_can(#{ x: 0, y: 3.5, z: -1.6, w: 1.1, h: 0.1, round: 0.04, color: "#ffc83d" });
            solid_can(#{ x: -2.9, y: 0.4, z: -1.2, w: 0.7, h: 0.8, round: 0.2, color: "#5fc8a8" }); put_bush(-2.9, 1.1, -1.2, 1.1, 1.0, "#5fd07a");
        }
        _ => {
            for r in 0..3 { for i in 0..9 { solid_ball(#{ x: i * 1.15 - 4.6 + r % 2 * 0.5, y: -0.75 - r * 0.1, z: 1.4 - r * 1.3, w: 1.9, h: 1.6, d: 1.9, color: ["#5fc07a", "#54b472", "#6acc84"][(i + r) % 3], look: "grass" }); } }
            solid_can(#{ x: 0, y: 0.0, z: 0.7, w: 6.4, h: 0.22, round: 0.08, color: "#ffc78a" }); for i in 0..15 { let a = i * 0.20944 - 1.4661; solid_can(#{ x: sin(a) * 3.05, y: 0.45, z: 0.4 - cos(a) * 1.5, w: 0.12, h: 0.84, round: 0.04, color: "#ffffff" }); }
            for i in 0..14 { let a = i * 0.20944 - 1.3614; solid_block(#{ x: sin(a) * 3.05, y: 0.88, z: 0.4 - cos(a) * 1.5, w: 0.72, h: 0.12, d: 0.2, round: 0.05, turn: -a * 40, color: "#ff8ab8" }); }
            for p in [[-3.9, -4.0, 2.6], [3.6, -4.6, 3.0], [0.4, -7.0, 3.6], [-1.9, -9.0, 3.0], [5.6, -8.0, 3.4]] { solid_ball(#{ x: p[0], y: -0.2, z: p[1], w: p[2] * 1.2, h: p[2], d: p[2], color: "#4fae7a", look: "grass" }); } put_cloud(-2.8, 4.0, -9.0, 1.7, "#ffffff"); put_cloud(3.0, 3.6, -10.0, 1.6, "#ffffff");
        }
    }
}
fn put_flower(x, y, z, s, c) { put_can(x, y + s * 0.55, z, s * 0.12, s * 1.1, "#3fae5a"); for i in 0..5 { let a = i * 1.2566; put_egg(x + sin(a) * s * 0.26, y + s * 1.2 + cos(a) * s * 0.26, z, s * 0.36, s * 0.36, s * 0.16, c); } put_ball(x, y + s * 1.2, z + s * 0.06, s * 0.28, "#ffb52e"); }

// What stands on a page, `s` high, around the middle of its foot, or of itself for what hangs in the air
fn make_props() {
    if model("p cookie") { cookie_piece(); end_model(); }
    if model("p star_cookie") { solid_star(#{ y: 0.42, w: 0.95, h: 0.95, d: 0.22, color: "#e8a55a" }); solid_star(#{ y: 0.42, z: 0.07, w: 0.72, h: 0.72, d: 0.16, color: "#ff9ac8" }); for s in [-1, 1] { put_egg(s * 0.1, 0.45, 0.17, 0.08, 0.12, 0.05, "#2b2340"); put_egg(s * 0.2, 0.36, 0.16, 0.09, 0.05, 0.04, "#ff5f8f"); } solid_ball(#{ y: 0.35, z: 0.17, w: 0.1, h: 0.05, d: 0.04, color: "#a03a5a" }); end_model(); }
    if model("p cake") { put_can(0, 0.04, 0, 0.96, 0.06, "#ffffff"); solid_can(#{ y: 0.24, w: 0.78, h: 0.34, round: 0.06, color: "#ffd9a0" }); solid_can(#{ y: 0.4, w: 0.82, h: 0.12, round: 0.05, color: "#ff8ab8" }); solid_can(#{ y: 0.56, w: 0.48, h: 0.24, round: 0.05, color: "#fff4e0" }); for i in 0..7 { let a = i * 0.8976; put_ball(sin(a) * 0.33, 0.48, cos(a) * 0.33, 0.11, "#e0384f"); } put_can(0, 0.78, 0, 0.05, 0.24, "#5fc8e8"); put_lamp(0, 0.94, 0, 0.1, "#ffd24a"); end_model(); }
    if model("p round_door") { solid_can(#{ y: 0.5, w: 1.0, h: 0.14, tilt: 90, round: 0.04, color: "#ffc83d" }); solid_can(#{ y: 0.5, z: 0.05, w: 0.84, h: 0.12, tilt: 90, round: 0.04, color: "#e0607a" }); for i in 0..3 { put_box(i * 0.2 - 0.2, 0.5, 0.115, 0.02, 0.66, 0.02, "#b8405c"); } put_ball(0.26, 0.48, 0.14, 0.1, "#ffc83d"); solid_can(#{ y: 0.64, z: 0.12, w: 0.22, h: 0.04, tilt: 90, color: "#ffe79a", look: "glow" }); end_model(); }
    if model("p umbrella") { put_can(0, 0.55, 0, 0.04, 1.1, "#ffffff"); for i in 0..8 { let a = i * 0.7854; solid_ball(#{ x: sin(a) * 0.24, y: 1.02, z: cos(a) * 0.24, w: 0.34, h: 0.22, d: 0.5, turn: i * 45, color: if i % 2 == 0 { "#ff6f7f" } else { "#ffffff" } }); } put_ball(0, 1.14, 0, 0.09, "#ffc83d"); end_model(); }
    if model("p cloud") { put_cloud(0, 0, 0, 0.66, "#ffffff"); for s in [-1, 1] { put_egg(s * 0.13, 0.0, 0.29, 0.075, 0.12, 0.05, "#2b2340"); put_egg(s * 0.26, -0.08, 0.27, 0.1, 0.06, 0.04, "#ff9ac0"); } solid_ball(#{ y: -0.08, z: 0.3, w: 0.1, h: 0.05, d: 0.04, color: "#c05a8a" }); end_model(); }
    if model("p washing") { for x in [-0.62, 0.62] { put_can(x, 0.36, 0, 0.035, 0.76, "#8a5cc8"); } put_box(0, 0.7, 0, 1.26, 0.015, 0.015, "#ffffff"); for i in 0..5 { let x = i * 0.23 - 0.46; solid_block(#{ x: x, y: 0.56 - i % 2 * 0.04, z: 0.01, w: 0.17, h: 0.26 + i % 2 * 0.08, d: 0.03, round: 0.012, color: ["#ff7f8f", "#5fc8e8", "#ffc84a", "#a98bf5", "#7fd88a"][i] }); } end_model(); }
    if model("p map") { solid_block(#{ y: 0.42, w: 1.1, h: 0.78, d: 0.04, round: 0.02, tilt: -14, color: "#ffe2a8" }); for p in [[-0.36, 0.55], [-0.2, 0.46], [-0.06, 0.52], [0.08, 0.42]] { put_ball(p[0], p[1], 0.05 - (p[1] - 0.42) * 0.25, 0.045, "#7a5cf0"); } for r in [-1, 1] { solid_block(#{ x: 0.28, y: 0.38, z: 0.06, w: 0.28, h: 0.06, d: 0.04, round: 0.015, roll: r * 45, tilt: -14, color: "#e0384f" }); } solid_ball(#{ x: 0.24, y: 0.62, z: 0.0, w: 0.3, h: 0.16, d: 0.04, color: "#5fc07a" }); end_model(); }
    if model("p chest") { draw_chest(0, 0, 0, 1.0, 0.0, "#c0503a", "#ffc83d"); draw_lock(0, 0.4, 0.36, 0.3); end_model(); }
    if model("p lantern") { put_can(0, 0.06, 0, 0.5, 0.12, "#7a4fd0"); put_lamp(0, 0.38, 0, 0.36, "#ffe27a"); solid_can(#{ y: 0.38, w: 0.48, h: 0.54, round: 0.1, color: "#fff2b040", look: "jelly" }); solid_can(#{ y: 0.74, w: 0.54, h: 0.2, top: 0.3, color: "#7a4fd0" }); put_ball(0, 0.88, 0, 0.12, "#ffc83d"); end_model(); }
    if model("p flowers") { for i in 0..5 { put_flower((i - 2) * 0.2, 0, abs(i - 2) * -0.08, 0.62 - abs(i - 2) * 0.1, ["#ff6f8f", "#ffc83d", "#ff9a4a", "#a98bf5", "#ff8ac8"][i]); } end_model(); }
    if model("p chair") {
        // An armchair: a round back with buttons, a plump cushion, rolled arms, and turned feet
        put_box(0, 0.3, 0, 0.92, 0.22, 0.72, "#e0607a", 0.07); solid_ball(#{ y: 0.45, z: 0.06, w: 0.72, h: 0.24, d: 0.66, color: "#ffa3ae" }); put_box(0, 0.42, 0.04, 0.66, 0.16, 0.62, "#ffa3ae", 0.07); put_box(0, 0.72, -0.28, 0.86, 0.72, 0.2, "#ff7f8f", 0.1); solid_can(#{ y: 1.02, z: -0.28, w: 0.78, h: 0.2, tilt: 90, round: 0.08, color: "#ff7f8f" });
        for r in 0..2 { for i in 0..3 - r { put_ball((i - (2 - r) / 2.0) * 0.24, 0.78 + r * 0.24, -0.17, 0.07, "#ffc83d"); } }
        for s in [-1, 1] { put_box(s * 0.44, 0.48, 0.0, 0.17, 0.36, 0.7, "#ff7f8f", 0.06); solid_can(#{ x: s * 0.45, y: 0.66, z: 0.02, w: 0.24, h: 0.74, tilt: 90, round: 0.05, color: "#ff8f9e" }); solid_can(#{ x: s * 0.45, y: 0.66, z: 0.385, w: 0.13, h: 0.03, tilt: 90, color: "#ffc83d" }); for z in [-0.26, 0.26] { put_ball(s * 0.36, 0.15, z, 0.14, "#ffc83d"); put_can(s * 0.36, 0.06, z, 0.09, 0.12, "#ffc83d"); } }
        end_model();
    }
    if model("p telescope") { for i in 0..3 { let a = i * 2.0944; put_rod(sin(a) * 0.2, 0.28, cos(a) * 0.2, 0.05, 0.66, "#8a5cc8", -cos(a) * 32, sin(a) * 32); } solid_can(#{ x: 0.02, y: 0.74, z: 0, w: 0.24, h: 0.84, top: 0.8, roll: 48, round: 0.04, color: "#5a7cf0" }); solid_can(#{ x: -0.28, y: 1.01, w: 0.24, h: 0.12, roll: 48, round: 0.03, color: "#ffc83d" }); end_model(); }
    if model("p switch") { solid_block(#{ y: 0.55, w: 0.8, h: 0.96, d: 0.14, round: 0.06, color: "#ffffff" }); solid_block(#{ y: 0.48, z: 0.09, w: 0.26, h: 0.44, d: 0.08, round: 0.04, color: "#4a3a8a" }); solid_block(#{ y: 0.4, z: 0.18, w: 0.17, h: 0.17, d: 0.2, round: 0.05, color: "#ff5f6f" }); solid_star(#{ y: 0.86, z: 0.08, w: 0.22, h: 0.22, d: 0.08, color: "#ffc83d" }); end_model(); }
    if model("p star_lamp") { solid_star(#{ w: 0.95, h: 0.95, d: 0.3, color: "#ffd24a", look: "glow" }); for s in [-1, 1] { put_egg(s * 0.11, 0.03, 0.19, 0.08, 0.12, 0.06, "#2b2340"); } solid_ball(#{ y: -0.08, z: 0.19, w: 0.12, h: 0.06, d: 0.05, color: "#b0502a" }); end_model(); }
    if model("p tree_door") { solid_can(#{ y: 1.3, z: -0.5, w: 1.3, h: 2.8, top: 0.78, round: 0.1, color: "#8f5fa0" }); for i in 0..5 { let a = i * 1.2566 + 0.4; put_egg(sin(a) * 0.62, 0.02, -0.5 + cos(a) * 0.6, 0.6, 0.3, 0.5, "#8f5fa0"); } solid_block(#{ y: 0.26, z: 0.14, w: 0.36, h: 0.5, d: 0.08, round: 0.03, color: "#ff5f7f" }); solid_can(#{ y: 0.5, z: 0.14, w: 0.36, h: 0.08, tilt: 90, round: 0.03, color: "#ff5f7f" }); put_ball(0.1, 0.28, 0.2, 0.06, "#ffc83d"); solid_can(#{ y: 0.5, z: 0.19, w: 0.14, h: 0.03, tilt: 90, color: "#ffe79a", look: "glow" }); solid_block(#{ x: 0.36, y: 0.6, z: 0.12, w: 0.26, h: 0.16, d: 0.05, round: 0.02, roll: -6, color: "#ffffff" }); for i in 0..2 { put_box(0.36, 0.63 - i * 0.05, 0.15, 0.17, 0.018, 0.01, "#7a6aa0"); } end_model(); }
    if model("p letter") { solid_block(#{ y: 0.36, w: 0.96, h: 0.62, d: 0.06, round: 0.03, tilt: -10, color: "#ffffff" }); for r in [-1, 1] { solid_block(#{ x: r * 0.21, y: 0.48, z: 0.02, w: 0.52, h: 0.035, d: 0.05, round: 0.01, tilt: -10, roll: r * 30, color: "#c9bdf0" }); } solid_can(#{ y: 0.36, z: 0.05, w: 0.18, h: 0.05, tilt: 80, round: 0.02, color: "#e0384f" }); end_model(); }
    if model("p teapot") { build_teapot(0, 0, 0, 0.82, "#5fc8a8", "#3fa88a"); end_model(); }
    if model("p tiny_ship") { solid_can(#{ y: 0.04, z: 0, w: 1.3, h: 0.06, color: "#7fd8ff" }); solid_ball(#{ y: 0.18, w: 0.7, h: 0.26, d: 0.3, color: "#e0604f" }); put_can(0, 0.52, 0, 0.03, 0.66, "#8a5cc8"); solid_block(#{ x: 0.0, y: 0.58, z: 0.02, w: 0.42, h: 0.38, d: 0.03, round: 0.012, color: "#ffffff" }); solid_can(#{ x: 0.06, y: 0.88, w: 0.08, h: 0.12, top: 0.0, roll: -90, color: "#ffc83d" }); end_model(); }
    if model("p walking_tree") { for s in [-1, 1] { solid_can(#{ x: s * 0.2, y: 0.14, w: 0.2, h: 0.36, round: 0.07, roll: s * 10, color: "#7f528f" }); put_egg(s * 0.24, 0.03, 0.08, 0.28, 0.12, 0.36, "#7f528f"); } solid_can(#{ y: 0.72, w: 0.62, h: 1.0, top: 0.8, round: 0.1, color: "#8f5fa0" }); put_bush(0, 1.42, 0, 1.4, 1.0, "#5fc07a"); solid_block(#{ y: 0.54, z: 0.28, w: 0.2, h: 0.28, d: 0.08, round: 0.03, color: "#ff5f7f" }); for s in [-1, 1] { put_ball(s * 0.13, 0.92, 0.27, 0.13, "#ffffff"); put_ball(s * 0.13, 0.92, 0.33, 0.07, "#2b2340"); } put_rod(0.42, 0.6, -0.1, 0.1, 0.44, "#8f5fa0", 0, -50); put_ball(0.62, 0.76, -0.1, 0.2, "#5fc07a"); end_model(); }
    if model("p giant_flower") { put_can(0, 0.6, 0, 0.09, 1.2, "#3fae5a"); solid_ball(#{ x: 0.2, y: 0.4, w: 0.44, h: 0.1, d: 0.2, roll: 24, color: "#5fc87a" }); for i in 0..7 { let a = i * 0.8976; put_egg(sin(a) * 0.27, 1.25 + cos(a) * 0.27, 0, 0.32, 0.32, 0.12, "#ff7fb0"); } put_ball(0, 1.25, 0.05, 0.3, "#ffc83d"); end_model(); }
    if model("p island_guest") { solid_ball(#{ y: 0.3, w: 1.7, h: 1.4, d: 1.0, color: "#5fcf9a" }); for s in [-1, 1] { put_ball(s * 0.32, 0.55, 0.42, 0.26, "#ffffff"); put_ball(s * 0.31, 0.56, 0.53, 0.13, "#2b2340"); } solid_ball(#{ y: 0.3, z: 0.48, w: 0.36, h: 0.13, d: 0.08, color: "#2f7a5a" }); solid_can(#{ y: 1.02, w: 1.15, h: 0.1, round: 0.04, color: "#3a2f7a" }); solid_can(#{ y: 1.3, w: 0.74, h: 0.56, round: 0.05, color: "#3a2f7a" }); put_can(0, 1.14, 0, 0.77, 0.12, "#ff6f8f"); end_model(); }
}
fn cookie_piece() {
    solid_can(#{ y: 0.42, w: 0.86, h: 0.2, tilt: 90, round: 0.08, color: "#e0a050" }); solid_can(#{ y: 0.42, z: 0.06, w: 0.7, h: 0.14, tilt: 90, round: 0.06, color: "#ecb468" });
    for p in [[-0.24, 0.62], [0.05, 0.7], [0.27, 0.58], [-0.3, 0.34], [0.3, 0.3], [0.0, 0.17]] { solid_ball(#{ x: p[0], y: p[1], z: 0.12, w: 0.12, h: 0.12, d: 0.08, color: "#6a3a4a" }); }
    for s in [-1, 1] { put_egg(s * 0.11, 0.47, 0.14, 0.08, 0.13, 0.05, "#2b2340"); put_egg(s * 0.21, 0.37, 0.13, 0.09, 0.05, 0.04, "#ff8a8a"); } solid_ball(#{ y: 0.36, z: 0.14, w: 0.13, h: 0.06, d: 0.04, color: "#a03a3a" });
}
fn hangs(name) { name == "cloud" || name == "star_lamp" }

fn draw() {
    if this.screen == "shelf" { this.draw_shelf(); this.draw_note(0.27); this.draw_talk(); return; }
    if this.screen == "cover" { this.draw_cover(); this.draw_note(0.2); this.draw_talk(); return; }
    this.look_at_it();
    let p = this.now(); let y = this.floor_of(p);
    this.draw_set(p.set, p.time); make_props();
    let people = content("cast");
    for i in 0..p.props.len() {
        let a = p.props[i]; let since = limit((this.came - 0.15 - i * 0.12) * 3.0, 0.0, 1.0); if since <= 0.0 { continue; }
        let grow = a[3] * (since + sin(since * 3.1416) * 0.16);
        if hangs(a[0]) { solid_model("p " + a[0], #{ x: a[1], y: a[2] + wave(0.8, i) * 0.09, z: -0.3, size: grow }); } else { solid_model("p " + a[0], #{ x: a[1], y: y, z: a[2], size: grow, turn: -a[1] * 5.0 }); }
    }
    for i in 0..p.goos.len() {
        let g = p.goos[i]; let who = people[g[0]]; let since = limit((this.came - 0.1 - i * 0.13) * 2.6, 0.0, 1.0); if since <= 0.0 { continue; }
        let hop = sin(since * 3.1416) * 0.7 + if this.poked == i { abs(sin(this.poke * 10.4)) * 0.45 } else { 0.0 } + if g[3] == "joy" { max(wave(5.0, i), 0.0) * 0.07 } else { 0.0 };
        solid_goo(#{ name: "goo " + g[0] + i, x: g[1], y: y + hop, z: g[2], size: 1.3 * (who.size ?? 1.0), color: who.color, mood: g[3], eyes: who.eyes ?? "round", turn: -g[1] * 14.0, wears: who.wears ?? [] });
    }
    let n = snail_at(p.set); put_snail(n[0], n[1], n[2], this.snails.contains(p.set));
    this.draw_page(p);
    this.draw_note(0.2); this.draw_talk();
}
fn draw_page(p) {
    let tale = content("tales")[this.tale]; let top = panel_top(p); let c = tale.color; let people = content("cast");
    // What somebody says when they're tapped
    if this.words != "" && this.poked >= 0 {
        this.look_at_it(); let g = p.goos[this.poked]; let at = on_screen(g[1], this.floor_of(p) + 1.75 * (people[g[0]].size ?? 1.0) + 0.1, g[2]);
        if at != () { let w = max(this.words.len() * 0.0215 + 0.06, 0.16); let x = limit(at.x - w / 2.0, 0.02, 0.98 - w); let yy = limit(at.y - 0.09, 0.17, top - 0.1); rect(x, yy, w, 0.075, 0.036, "panel"); sign("arrow", limit(at.x - 0.02, x + 0.03, x + w - 0.07), yy + 0.052, 0.04, 0.04, "panel", 90); text(this.words, x + w / 2.0, yy + 0.039, fits(this.words, w - 0.04, 0.042), "ink"); }
    }
    let left = if this.way.len() > 0 { 0.295 } else { 0.17 }; let wide = (if p.end == () { 0.835 } else { 0.965 }) - left;
    rect(left, 0.045, wide, 0.085, 0.042, paint("shade")); text(tale.name, left + wide / 2.0, 0.089, fits(tale.name, wide - 0.06, 0.05), "light");
    rect(0.025, top - 0.03, 0.95, high() - top + 0.015, 0.05, "panel"); rect(0.025, top - 0.03, 0.95, 0.016, 0.008, c);
    let y = top;
    if p.end != () {
        let e = p.end; rect(0.05, y + 0.005, 0.9, 0.1, 0.035, mix(c, "#ffffff", 0.78)); sign(e[1], 0.075, y + 0.018, 0.074, 0.074, mix(c, "#2b2340", 0.25)); text_left(e[0], 0.17, y + 0.057, fits(e[0], if this.fresh { 0.52 } else { 0.72 }, 0.056), "ink");
        if this.fresh { rect(0.775, y + 0.024, 0.155, 0.062, 0.03, "star"); text("New!", 0.852, y + 0.057, 0.044, "ink"); }
        y += 0.11;
    }
    let th = text_high(p); text_box(p.text, 0.065, y + 0.005, 0.87, th - 0.012, if th > 0.18 { 0.045 } else { 0.048 }, "ink"); y += th;
    if p.say != () {
        let h = quote_high(p); let s = p.say; let own = if s[2] == "hero" { "#2f6fe0" } else { mix(s[2], "#2b2340", 0.45) };
        rect(0.05, y + 0.012, 0.9, h - 0.018, 0.035, mix(s[2], "#ffffff", 0.76)); let w = s[0].len() * 0.0215 + 0.05; rect(0.075, y - 0.012, w, 0.046, 0.023, own); text(s[0], 0.075 + w / 2.0, y + 0.012, 0.034, "light");
        text_box(s[1], 0.085, y + 0.038, 0.83, h - 0.05, 0.046, "ink"); y += h;
    }
    for s in this.spots() {
        let mx = s.x + s.w / 2.0; let my = s.y + s.h / 2.0;
        if s.id.starts_with("pick") {
            let i = parse_int(s.id.sub_string(4)); let k = p.picks[i]; let open = k.needs == () || this.has.contains(k.needs);
            rect(s.x, s.y, s.w, s.h, 0.04, if open { "button" } else { "#b9b2cf" });
            oval(s.x + 0.017, my - 0.027, 0.054, 0.054, if open { "#ffffff30" } else { "#ffffff50" });
            if this.tried.contains("" + this.tale + " " + this.page + " " + i) { sign("check", s.x + 0.027, my - 0.017, 0.034, 0.034, if open { "light" } else { "ink" }); } else { text("" + (i + 1), s.x + 0.044, my + 0.002, 0.036, if open { "light" } else { "ink" }); }
            let words = if open { k.w } else { k.hint };
            if open { text(words, 0.51, my + 0.002, fits(words, 0.68, 0.052), "light"); } else { text(words, 0.51, my + 0.002, fits(words, 0.76, 0.038), "ink"); }
            if this.sparks && open && this.leads_on(k, this.has) { sign("star", s.x + s.w - 0.072, my - 0.027 , 0.054, 0.054, "star"); }
        } else { switch s.id {
            "cover" => { rect(s.x, s.y, s.w, s.h, 0.04, paint("button")); sign("cross", mx - 0.027, my - 0.027, 0.054, 0.054, "light"); }
            "page" => { rect(s.x, s.y, s.w, s.h, 0.04, paint("button")); sign("arrow", mx - 0.032, my - 0.032, 0.064, 0.064, "light", 180); }
            "hint" => { rect(s.x, s.y, s.w, s.h, 0.04, if this.sparks { "teal" } else { paint("button") }); oval(mx - 0.027, my - 0.04, 0.054, 0.054, "#ffe27a"); rect(mx - 0.014, my + 0.012, 0.028, 0.024, 0.006, "light"); }
            "back" => draw_button(s, "Try another way", paint("button"), true),
            "again" => draw_button(s, "From the start", "teal", true),
            _ => {}
        } }
    }
}

// The shelf: every tale is a book, with something from it on the cover
fn draw_shelf() {
    let tales = content("tales");
    camera(0, 2.3, 10.6, 0, 1.85, 0, 34); sky("#2a1f5e", "#6a4aa8"); haze("#6a4aa8", 20, 60); sunlight(-0.4, 0.75, 0.7, 1.0); make_props();
    if model("shelf") {
        for i in 0..12 { solid_block(#{ x: i * 0.9 - 4.95, y: 3, z: -1.3, w: 0.86, h: 13, d: 0.3, round: 0.1, color: if i % 2 == 0 { "#5a45a8" } else { "#52409e" } }); }
        for y in [-1.15, 2.35] { solid_block(#{ x: 0, y: y - 0.12, z: 0.0, w: 8.4, h: 0.22, d: 2.0, round: 0.08, color: "#ffb37a" }); solid_block(#{ x: 0, y: y - 0.12, z: 1.0, w: 8.4, h: 0.08, d: 0.05, round: 0.02, color: "#ffe79a", look: "glow" }); }
        for i in 0..6 { put_book(i, tales[i].color); }
        for i in 0..14 { put_lamp(luck(i * 7) * 7.0 - 3.5, 5.6 + luck(i * 3) * 0.9, -1.0, 0.05 + luck(i) * 0.07, "#ffe9a8"); }
        end_model();
    }
    solid_model("shelf", #{});
    for i in 0..6 { let t = tales[i]; let x = (i % 3 - 1) * 1.98; let y = shelf_y(i); shelf_prop(t.pic, x, y, wave(1.1, i), 1.0); }
    rect(0.1, 0.045, 0.8, 0.2, 0.07, paint("shade")); text("Tiny Quest", 0.5, 0.115, 0.115, "star"); text("Pick a book, and choose what happens", 0.5, 0.2, 0.038, "light");
    for i in 0..6 {
        let b = book_box(i); let t = tales[i]; let n = this.ends_found(i); let all = t.ends.len();
        let two = halves(t.name); let y = b.y + b.h - 0.11; rect(b.x + 0.005, y - 0.012, b.w - 0.01, 0.118, 0.026, "panel");
        if two.len() == 1 { text(two[0], b.x + b.w / 2.0, y + 0.024, fits(two[0], b.w - 0.03, 0.036), "ink"); } else { for k in 0..2 { text(two[k], b.x + b.w / 2.0, y + 0.01 + k * 0.032, fits(two[k], b.w - 0.03, 0.034), "ink"); } }
        if n == all { sign("star", b.x + 0.05, y + 0.058, 0.036, 0.036, "star"); text("All " + all, b.x + b.w / 2.0 + 0.015, y + 0.078, 0.032, "good"); } else { text("" + n + " of " + all, b.x + b.w / 2.0, y + 0.078, 0.032, "soft"); }
    }
    let n = this.snails.len(); rect(0.2, 1.49, 0.6, 0.075, 0.037, paint("shade")); text(counted(this.found.len(), "ending") + "   " + n + (if n == 1 { " snail" } else { " snails" }), 0.5, 1.529, 0.042, "light");
}
fn halves(words) { let all = words.split(" "); if all.len() < 3 && words.len() < 13 { return [words]; } let a = ""; let b = ""; for w in all { if b == "" && (a.len() + w.len() < words.len() / 2 + 2) { a += (if a == "" { "" } else { " " }) + w; } else { b += (if b == "" { "" } else { " " }) + w; } } if b == "" { [a] } else { [a, b] } }
fn put_book(i, c) {
    let x = (i % 3 - 1) * 1.98; let y = shelf_y(i);
    solid_block(#{ x: x, y: y + 1.16, z: 0.1, w: 1.62, h: 2.2, d: 0.42, round: 0.07, tilt: -4, color: c }); solid_block(#{ x: x + 0.05, y: y + 1.16, z: 0.1, w: 1.6, h: 2.08, d: 0.3, round: 0.03, tilt: -4, color: "#fff8ee" });
    solid_block(#{ x: x - 0.68, y: y + 1.16, z: 0.13, w: 0.14, h: 2.21, d: 0.42, round: 0.04, tilt: -4, color: mix(c, "#2b2340", 0.3) }); solid_can(#{ x: x + 0.07, y: y + 1.3, z: 0.28, w: 1.22, h: 0.08, tilt: 86, round: 0.03, color: mix(c, "#ffffff", 0.72) });
}
fn shelf_prop(name, x, y, w, s) {
    let at = #{ x: x + 0.07, y: y + 0.82, z: 0.42, size: 1.05 * s, turn: w * 9.0 };
    switch name { "cookie" => solid_model("p cookie", at), "cloud" => { at.y = y + 1.3; at.z = 0.55; at.size = 0.95 * s; solid_model("p cloud", at); } "boat" => { at.size = 1.0 * s; at.y = y + 0.86; solid_model("p tiny_ship", at); } "flag" => put_big_snail(x + 0.1, y + 0.95, 0.6, 2.2 * s), "star" => { at.y = y + 1.3; at.z = 0.5; at.size = 0.9 * s; solid_model("p star_lamp", at); } _ => { at.size = 0.9 * s; at.y = y + 0.86; solid_model("p round_door", at); } }
}
fn put_big_snail(x, y, z, s) {
    if model("big snail") { put_snail(0, 0, 0, false); end_model(); }
    solid_model("big snail", #{ x: x, y: y, z: z, size: s });
}

// A book opened at its first page, with a sticker for each ending
fn draw_cover() {
    let t = content("tales")[this.tale]; let c = t.color;
    camera(0, 2.3, 10.6, 0, 1.85, 0, 34); sky(mix(c, "#2a1f5e", 0.55), mix(c, "#ffffff", 0.35)); sunlight(-0.4, 0.75, 0.7, 1.0); make_props();
    shelf_prop(t.pic, -0.07, 3.0, wave(1.1, 0), 1.25);
    text(t.name, 0.5, 0.235, fits(t.name, 0.9, 0.09), "light");
    rect(0.035, 0.58, 0.93, 0.8, 0.05, "panel"); rect(0.035, 0.58, 0.93, 0.016, 0.008, c);
    text_box(t.sub, 0.1, 0.505, 0.8, 0.06, 0.042, "light");
    text("" + this.ends_found(this.tale) + " of " + t.ends.len() + " endings", 0.5, 0.63, 0.04, "soft");
    for i in 0..t.ends.len() {
        let b = end_box(i); let e = t.ends[i]; let on = this.found.contains("" + this.tale + " " + e[0]);
        rect(b.x, b.y, b.w, b.h, 0.03, if on { mix(c, "#ffffff", 0.7) } else { "quiet" });
        if on { sign(e[2], b.x + b.w / 2.0 - 0.04, b.y + 0.014, 0.08, 0.08, mix(c, "#2b2340", 0.25)); text_box(e[1], b.x + 0.015, b.y + 0.1, b.w - 0.03, 0.076, 0.034, "ink"); } else { text("?", b.x + b.w / 2.0, b.y + b.h / 2.0, 0.09, "#6a45e870"); }
    }
    for s in this.spots() { if s.id == "read" { draw_button(s, "Read the tale", paint("button"), true); } else if s.id == "shelf" { rect(s.x, s.y, s.w, s.h, 0.04, paint("button")); sign("arrow", s.x + 0.028, s.y + 0.028, 0.064, 0.064, "light", 180); } }
}

/* ---- A demo ---- */
// A tale is taken from the shelf and read to one of its endings, and each page stays for as long as it takes to read

fn watch_start() { this.told = content("tale").keys(); this.talk = []; this.tale = random(content("tales").len()); this.acts = -1; }
fn next_press() {
    if this.screen == "shelf" { return #{ act: ["spot", "book" + this.tale], aim: 1.4 }; }
    if this.screen == "cover" { return #{ act: ["spot", "read"], aim: 2.4 }; }
    let p = this.now();
    if this.acts != this.way.len() { this.acts = this.way.len(); return ["wait", 1.0 + p.text.len() * 0.032]; }
    // (Then the next book on the shelf, so none is told again before the others)
    if p.end != () && this.found.len() >= content("tales").len() { return "next"; }
    if p.end != () { this.tale = (this.tale + 1) % content("tales").len(); this.screen = "shelf"; this.way = []; this.acts = -1; sound("turn"); return ["wait", 0.6]; }
    // (Never back to a page that's been read)
    let all = []; for i in 0..p.picks.len() { let k = p.picks[i]; if (k.needs == () || this.has.contains(k.needs)) && !this.way.some(|w| w[0] == k.to) { all.push(i); } }
    if all.is_empty() { return "next"; }
    #{ act: ["spot", "pick" + all[random(all.len())]], aim: 1.4 }
}
