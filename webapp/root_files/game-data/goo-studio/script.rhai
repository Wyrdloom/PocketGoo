// Goo Studio. `look` is how the goo looks now: its color, mood, eyes, room, and what it wears in each place,
// as #{ head: ["crown", "yellow"] }. Saved looks are the same. `wish` is the place in the content's wishes of what somebody would
// like to look like, with the clue it's at in `clue`, or -1 before they've been shown anything. Nobody has to be dressed for one.

fn start(puzzle) {
    #{ look: plain_look(), saved: [(), (), (), (), (), ()], group: "head", turn: 0.0, slide: 0.0, spin: 0.0, time: 0.0, cheer: 0.0, wish: 0, clue: -1, glad: 0.0 }
}

fn plain_look() { #{ color: "pink", mood: "happy", eyes: "round", room: 0, size: 1, wears: #{ head: ["sprout", ""] } } }

fn group_of(id) { for g in content("groups") { if g.id == id { return g; } } () }

// (What it can wear is drawn and named by the shared functions)
fn title(name) { worn_name(name) }

/* ---- Somebody with a wish ---- */

fn wishes() { content("wishes") }
fn wish() { wishes()[(this.wish ?? 0) % wishes().len()] }
// Whether something is on: a thing by its name, or "room 1", "mood sleepy", "color blue", "eyes one", or "size 2"
fn is_on(id) {
    let at = id.split(" ");
    if at.len() > 1 { return switch at[0] { "room" => this.look.room == parse_int(at[1]), "size" => this.look.size == parse_int(at[1]), "mood" => this.look.mood == at[1], "eyes" => this.look.eyes == at[1], _ => this.look.color == at[1] }; }
    for w in this.look.wears.values() { if w[0] == id { return true; } }
    false
}
// The first part of the wish that isn't there yet, or -1
fn missing() {
    let parts = this.wish().parts;
    for i in 0..parts.len() { let ok = false; for id in parts[i].any { if this.is_on(id) { ok = true; break; } } if !ok { return i; } }
    -1
}
fn wish_words() {
    if (this.glad ?? 0.0) > 0.0 { return "That's it! That's me!"; }
    let clue = this.clue ?? -1;
    if clue >= 0 { this.wish().parts[clue].clue } else { this.wish().says }
}
fn show_them() {
    if (this.glad ?? 0.0) > 0.0 { return; }
    this.clue = this.missing();
    if this.clue >= 0 { sound("hm"); return; }
    this.glad = 2.4; this.cheer = 2.0; this.spin = 1.0;
    sound("love");
    for i in 0..4 { burst(0.2 + i * 0.2, 0.55, ["pink", "yellow", "mint", "violet"][i], 20); }
}

fn color_shown() {
    if this.group == "body" || this.group == "room" { return this.look.color; }
    let worn = this.look.wears[this.group];
    if worn == () { "" } else { worn[1] }
}

/* ---- What can be pressed ---- */

// The choices in the open group: [id, words]
fn choices() {
    switch this.group {
        "body" => {
            let all = [];
            for m in content("moods") { all.push(["mood " + m, title(m)]); }
            for e in content("eyes") { all.push(["eyes " + e, switch e { "round" => "Two eyes", "one" => "One eye", _ => "Cool eyes" }]); }
            for s in [["0", "Small"], ["1", "Tall"], ["2", "Wide"]] { all.push(["size " + s[0], s[1]]); }
            all
        }
        "room" => {
            let all = [];
            let i = 0;
            for r in content("rooms") { all.push(["room " + i, r]); i += 1; }
            all
        }
        _ => {
            let all = [];
            for t in group_of(this.group).things { all.push(["wear " + t, title(t)]); }
            all
        }
    }
}

// How much there is on each side of the view, in views, when it's enough to use, as on a phone held sideways. Then the goo has
// the middle to itself, with the saved looks at its left and the shelf at its right, where everything on it is larger
fn beside() { let b = spare()[0]; if b < 0.75 { 0.0 } else { min(b, 1.2) } }
// One of so many boxes in the shelf at the right, so many to a row, from one height to another
fn on_shelf(i, cols, rows, y, h) { let w = (beside() - 0.1) / cols; [1.05 + (i % cols) * w, y + (i / cols) * h / rows, w - 0.014, h / rows - 0.014] }
fn look_box(i) { let b = beside(); if b == 0.0 { [0.03 + i * 0.158, 0.03, 0.145, 0.17] } else { let w = min((b - 0.08) / 2.0, 0.42); [0.04 - b + (i % 2) * w, 0.1 + (i / 2) * w * 1.17, w - 0.03, (w - 0.03) * 1.17] } }
fn wish_top() { if beside() == 0.0 { 0.23 } else { 0.03 } }
fn group_box(i) { if beside() == 0.0 { [0.02 + i * 0.1072, 1.045, 0.1, 0.085] } else { on_shelf(i, 5, 2, 0.05, 0.3) } }
fn color_box(i) { if beside() == 0.0 { [0.03 + i * 0.094, 1.147, 0.088, 0.088] } else { on_shelf(i, 5, 2, 0.37, 0.32) } }

// Where each choice goes: 7 to a row at most, in two rows
fn choice_box(i, count) {
    if beside() > 0.0 { let rows = max((count + 3) / 4, 3); return on_shelf(i, 4, rows, 0.71, 0.85); }
    let cols = if count > 7 { (count + 1) / 2 } else { max(count, 4) };
    let w = 0.94 / cols;
    let h = if count > 7 { 0.143 } else { 0.18 };
    [0.03 + (i % cols) * w, 1.25 + (i / cols) * h + (if count > 7 { 0.0 } else { 0.05 }), w - 0.012, h - 0.012]
}

fn spots() {
    let all = [];
    for i in 0..6 {
        let b = look_box(i); let k = b[2] / 0.145;
        all.push(#{ id: "look " + i, x: b[0], y: b[1], w: b[2], h: b[3], label: if this.saved[i] == () { "Save this look" } else { "Wear look " + (i + 1) } });
        if this.saved[i] != () { all.push(#{ id: "clear " + i, x: b[0] + 0.095 * k, y: b[1] - 0.005 * k, w: 0.05 * k, h: 0.05 * k, label: "Clear look " + (i + 1) }); }
    }
    all.push(#{ id: "show", x: 0.03, y: wish_top(), w: 0.79, h: 0.13, label: "Show them. " + this.wish_words() });
    all.push(#{ id: "dice", x: 0.84, y: wish_top(), w: 0.13, h: 0.13, label: "Surprise look" });
    let i = 0;
    for g in content("groups") {
        let b = group_box(i); all.push(#{ id: "group " + g.id, x: b[0], y: b[1], w: b[2], h: b[3], label: g.name });
        i += 1;
    }
    if this.group != "room" {
        let i = 0;
        for c in content("colors") { let b = color_box(i); all.push(#{ id: "color " + c, x: b[0], y: b[1], w: b[2], h: b[3], label: title(c) }); i += 1; }
    }
    let list = this.choices();
    for i in 0..list.len() {
        let b = choice_box(i, list.len());
        all.push(#{ id: list[i][0], x: b[0], y: b[1], w: b[2], h: b[3], label: list[i][1] });
    }
    let high = if beside() == 0.0 { 0.64 } else { 1.18 };
    all.push(#{ id: "goo", x: 0.12, y: 0.38, w: 0.76, h: high, label: "Your goo. Drag to turn it", drag: true });
    all
}

fn on_spot(id) {
    let at = id.split(" ");
    let what = at[0];
    switch what {
        "goo" => { this.cheer = 1.2; sound("on"); return "keep"; }
        "group" => { this.group = at[1]; return "keep"; }
        "show" => { this.show_them(); return "keep"; }
        "dice" => { this.surprise(); }
        "color" => {
            if this.group == "body" { this.look.color = at[1]; }
            else {
                if this.look.wears[this.group] == () { return false; }
                // (The same color again gives it back its own)
                this.look.wears[this.group][1] = if this.look.wears[this.group][1] == at[1] { "" } else { at[1] };
            }
            sound("on");
        }
        "mood" => { this.look.mood = at[1]; sound("on"); }
        "eyes" => { this.look.eyes = at[1]; sound("on"); }
        "size" => { this.look.size = parse_int(at[1]); sound("on"); }
        "room" => { this.look.room = parse_int(at[1]); sound("on"); }
        "wear" => {
            let worn = this.look.wears[this.group];
            if worn != () && worn[0] == at[1] { this.look.wears.remove(this.group); sound("off"); }
            else {
                this.look.wears[this.group] = [at[1], ""];
                this.cheer = 0.9;
                // What goes on the back is best seen from behind.
                if this.group == "back" && cos(this.turn / 57.29578) > 0.5 { this.spin = 1.0; }
                sound("on");
            }
        }
        "look" => {
            let i = parse_int(at[1]);
            if this.saved[i] == () { this.saved[i] = this.look; this.cheer = 1.4; sound("save"); let b = look_box(i); burst(b[0] + b[2] / 2.0, b[1] + b[3] / 2.0, this.look.color, 14); }
            else { this.look = this.saved[i]; this.cheer = 0.9; sound("on"); }
        }
        "clear" => { this.saved[parse_int(at[1])] = (); sound("off"); }
        _ => return false
    }
    true
}

fn lit(id) {
    let at = id.split(" ");
    switch at[0] {
        "group" => this.group == at[1],
        "mood" => this.look.mood == at[1],
        "eyes" => this.look.eyes == at[1],
        "size" => this.look.size == parse_int(at[1]),
        "room" => this.look.room == parse_int(at[1]),
        "wear" => this.look.wears[this.group] != () && this.look.wears[this.group][0] == at[1],
        "color" => this.color_shown() == at[1],
        _ => false
    }
}

fn any(list) { list[random(list.len())] }

fn surprise() {

    this.look.color = any(content("colors"));
    this.look.mood = any(["happy", "joy", "sleepy", "surprised", "angry"]);
    this.look.eyes = if random(3) == 0 { any(content("eyes")) } else { "round" };
    this.look.size = random(3);
    this.look.room = random(content("rooms").len());
    this.look.wears = #{};
    for g in content("groups") {
        if g.things == () { continue; }
        let often = switch g.id { "head" => 0.9, "face" => 0.5, "neck" => 0.4, "ears" | "tail" => 0.35, _ => 0.5 };
        if random() < often { this.look.wears[g.id] = [any(g.things), if random(2) == 0 { "" } else { any(content("colors")) }]; }
    }
    this.cheer = 1.2;
    this.spin = 1.0;
    sound("save");
}

// (`slide` is how far the goo is being turned by a drag, which `draw` finds)
fn on_drop(id, over) { this.turn += this.slide; this.slide = 0.0; "keep" }

fn on_key(key) {
    switch key {
        "a" => { this.turn -= 15.0; "keep" }
        "d" => { this.turn += 15.0; "keep" }
        "r" => { this.surprise(); true }
        _ => false
    }
}

fn on_frame(seconds) {
    this.time += seconds;
    this.cheer = max(this.cheer - seconds, 0.0);
    if (this.glad ?? 0.0) > 0.0 {
        this.glad -= seconds;
        if this.glad <= 0.0 { this.glad = 0.0; this.wish = (this.wish ?? 0) + 1; this.clue = -1; }
    }
    if this.spin > 0.0 {
        // Once around
        let step = min(seconds * 0.8, this.spin);
        this.turn += step * 360.0;
        this.spin -= step;
        if this.spin <= 0.001 { this.spin = 0.0; this.turn = this.turn % 360.0; }
    }
    this.spin > 0.0 || this.cheer > 0.0 || (this.glad ?? 0.0) > 0.0
}

fn finished() { false }

fn status() {
    let worn = "";
    for g in content("groups") {
        let w = this.look.wears[g.id];
        if w != () { worn += (if worn == "" { "" } else { ", " }) + title(w[0]).to_lower(); }
    }
    title(this.look.color) + " goo wearing " + if worn == "" { "nothing" } else { worn }
}

/* ---- Drawing ---- */

fn worn_by(look) {
    let all = #{};
    for g in content("groups") { let w = look.wears[g.id]; if w != () { all[w[0]] = w[1]; } }
    all
}

fn draw_room(room) {
    switch room {
        1 => { sky("dusk", "dusk_low"); solid_block(#{ x: 0, y: -0.5, z: 0, w: 60, h: 1, d: 60, color: "sand", look: "stone" }); }
        2 => { sky("dark", "dark_low"); solid_block(#{ x: 0, y: -0.5, z: 0, w: 60, h: 1, d: 60, color: "moss", look: "grass" }); }
        3 => { sky("curtain", "curtain_low"); solid_block(#{ x: 0, y: -0.5, z: 0, w: 60, h: 1, d: 60, color: "boards", look: "wood" }); }
        _ => { sky("sky", "haze"); solid_block(#{ x: 0, y: -0.5, z: 0, w: 60, h: 1, d: 60, color: "grass", look: "grass" }); }
    }
    if room == 3 {
        for i in -12..27 { solid_can(#{ x: -4.2 + i * 0.6, y: 2.5, z: -2.6 - (i % 2) * 0.16, w: 0.66, h: 6, color: "curtain" }); }
        // Lamps along the front, and two beams of light that sway slowly over the stage
        for side in [-1, 1] {
            for i in 0..4 {
                let x = side * (1.45 + i * 0.14);
                let z = 0.9 - i * 0.7;
                solid_can(#{ x: x, y: 0.08, z: z, w: 0.3, h: 0.16, top: 0.7, color: "ink" });
                solid_ball(#{ x: x, y: 0.19, z: z, w: 0.2, h: 0.14, color: "star", look: "glow" });
            }
            solid_can(#{ x: side * 1.5, y: 2.3, z: -1.4, w: 1.5, h: 4.4, top: 0.12, roll: side * (20.0 + wave(0.5, side) * 5.0), color: fade("star", 0.16), look: "jelly" });
        }
        return;
    }
    for i in 0..9 {
        let x = [-3.4, -2.6, -1.9, 1.7, 2.4, 3.3, -4.4, 4.2, 0.6][i];
        let z = [-2.2, -3.4, -4.6, -4.4, -2.8, -3.6, -4.2, -5.0, -6.5][i];
        if room == 1 {
            // Palm-like goo reeds beside the sea
            solid_can(#{ x: x, y: 0.6, z: z, w: 0.14, h: 1.3, top: 0.6, roll: i * 5 - 20, color: "wood", look: "wood" });
            for a in 0..5 { solid_ball(#{ x: x + cos(a * 1.257) * 0.35, y: 1.25, z: z + sin(a * 1.257) * 0.35, w: 0.7, h: 0.14, d: 0.26, turn: -a * 72, color: "leaves", look: "grass" }); }
        } else {
            solid_tree(#{ x: x, y: -0.05, z: z, w: 1.35, h: 1.95, color: if room == 2 { "moss" } else { "leaves" }, trunk: "wood", seed: i });
        }
    }
    if room == 1 { solid_block(#{ x: 0, y: 0.02, z: -9, w: 60, h: 0.04, d: 8, color: "blue", look: "water" }); solid_ball(#{ x: 0.9, y: 1.7, z: -14, size: 2.6, color: "star", look: "glow" }); }
    if room == 2 {
        solid_ball(#{ x: -1.5, y: 4.4, z: -9, size: 1.3, color: "star", look: "glow" });
        for i in 0..14 { solid_star(#{ x: -4.6 + i * 0.7, y: 3.0 + (i * 7 % 5) * 0.55, z: -9, size: 0.16 + (i % 3) * 0.05, d: 0.04, color: "star", look: "glow" }); }
        for i in 0..6 { solid_can(#{ x: -1.9 + i * 0.75, y: 0.12, z: -1.6 - (i % 2) * 0.6, w: 0.07, h: 0.24, color: "light" }); solid_ball(#{ x: -1.9 + i * 0.75, y: 0.26, z: -1.6 - (i % 2) * 0.6, w: 0.26, h: 0.16, color: "mint", look: "glow" }); }
    }
    if room == 0 { for i in 0..12 { solid_ball(#{ x: -2.3 + i * 0.42, y: 0.06, z: 0.5 - (i * 5 % 7) * 0.4, w: 0.13, h: 0.1, color: ["pink", "yellow", "white", "violet"][i % 4] }); } }
}

// A small picture of a choice, in a box `s` wide
fn show_choice(id, x, y, s) {
    let at = id.split(" ");
    let l = this.look;
    switch at[0] {
        "mood" => goo(#{ x: x, y: y, size: s, color: l.color, mood: at[1], eyes: l.eyes }),
        "eyes" => goo(#{ x: x, y: y, size: s, color: l.color, mood: "happy", eyes: at[1] }),
        "size" => {
            let w = [0.62, 0.66, 1.0][parse_int(at[1])] * s;
            let h = [0.6, 1.0, 0.76][parse_int(at[1])] * s;
            goo(#{ x: x + (s - w) / 2.0, y: y + s - h, w: w, h: h, color: l.color, mood: "happy", eyes: l.eyes });
        }
        "room" => {
            let i = parse_int(at[1]);
            rect(x, y, s, s, 0.02, ["sky", "dusk", "dark", "curtain"][i]);
            plain_rect(x + s * 0.03, y + s * 0.66, s * 0.94, s * 0.26, ["grass", "sand", "moss", "boards"][i]);
            switch i {
                0 => { plain_rect(x + s * 0.64, y + s * 0.44, s * 0.08, s * 0.3, "wood"); oval(x + s * 0.48, y + s * 0.18, s * 0.4, s * 0.38, "leaves"); plain_oval(x + s * 0.12, y + s * 0.14, s * 0.2, s * 0.2, "star"); }
                1 => { plain_oval(x + s * 0.3, y + s * 0.26, s * 0.4, s * 0.4, "star"); plain_rect(x + s * 0.03, y + s * 0.6, s * 0.94, s * 0.1, "blue"); }
                2 => { plain_sign("moon", x + s * 0.54, y + s * 0.14, s * 0.3, s * 0.3, "star"); plain_sign("star", x + s * 0.16, y + s * 0.18, s * 0.16, s * 0.16, "star"); plain_sign("star", x + s * 0.34, y + s * 0.42, s * 0.12, s * 0.12, "star"); }
                _ => { for f in 0..5 { plain_rect(x + s * (0.1 + f * 0.19), y + s * 0.03, s * 0.05, s * 0.63, fade("ink", 0.25)); } plain_oval(x + s * 0.25, y + s * 0.68, s * 0.5, s * 0.16, "star"); }
            }
        }
        _ => {
            let worn = l.wears[this.group];
            worn_picture(at[1], x, y, s, if worn != () && worn[0] == at[1] { worn[1] } else { "" });
        }
    }
}

fn shape_of(size) { [[0.95, 0.85], [1.05, 1.25], [1.4, 1.05]][size] }

fn draw() {
    let l = this.look;
    if beside() == 0.0 { camera(0, 1.55, 5.4, 0, 0.62, 0, 41); } else { camera(0, 1.6, 4.1, 0, 0.78, 0, 41); }
    draw_room(l.room);
    solid_can(#{ x: 0, y: 0.1, z: 0, w: 2.1, h: 0.22, round: 0.06, color: "stand" });
    solid_can(#{ x: 0, y: 0.215, z: 0, w: 1.7, h: 0.04, color: "stand2" });
    let s = shape_of(l.size);
    let hop = if this.cheer > 0.0 { abs(sin(this.cheer * 7.0)) * 0.22 * min(this.cheer * 2.0, 1.0) } else { 0.0 };
    let pulled = drag();
    if pulled != () { this.slide = pulled.dx * 260.0; }
    let turn = this.turn + this.slide;
    solid_goo(#{ name: "star", x: 0, y: 0.23 + hop, z: 0, w: s[0], h: s[1], turn: turn, color: l.color, mood: if this.cheer > 0.1 && l.mood == "happy" { "joy" } else { l.mood }, eyes: l.eyes, wears: worn_by(l) });

    // Everybody who got their wish comes to watch, the last ten of them
    let come = this.wish ?? 0;
    for i in max(come - 10, 0)..come {
        let k = i % 10; let w = wishes()[i % wishes().len()];
        let side = if k % 2 == 0 { -1 } else { 1 };
        solid_goo(#{ name: "fan" + i, x: side * (1.12 + (k / 2) * 0.27), y: abs(wave(if (this.glad ?? 0.0) > 0.0 { 8.0 } else { 1.0 }, k)) * 0.06, z: 0.55 - (k / 2) * 0.72, w: 0.4, h: 0.42, turn: -side * 40, color: w.color, mood: if this.cheer > 0.1 { "joy" } else { "happy" }, wears: w.wears });
    }

    /* Saved looks */
    for i in 0..6 {
        let b = look_box(i); let x = b[0]; let y = b[1]; let k = b[2] / 0.145;
        let look = this.saved[i];
        rect(x, y, b[2], b[3], 0.03 * k, if look == () { "#ffffff80" } else { "panel" });
        if look == () { picture("plus", x + 0.045 * k, y + 0.057 * k, 0.055 * k, 0.055 * k, "ink", 0); }
        else {
            goo(#{ x: x + 0.022 * k, y: y + 0.045 * k, size: 0.1 * k, color: look.color, mood: look.mood, eyes: look.eyes });
            let h = look.wears["head"];
            if h != () {
                if h[0] == "headphones" { worn_picture(h[0], x + 0.018 * k, y + 0.045 * k, 0.108 * k, h[1]); } else { worn_picture(h[0], x + 0.042 * k, y + if h[0] == "halo" { 0.005 * k } else { 0.014 * k }, 0.06 * k, h[1]); }
            }
            let f = look.wears["face"];
            if f != () { worn_picture(f[0], x + 0.047 * k, y + if f[0] == "moustache" { 0.082 * k } else { 0.062 * k }, 0.05 * k, f[1]); }
            oval(x + 0.095 * k, y - 0.005 * k, 0.05 * k, 0.05 * k, "bad");
            picture("cross", x + 0.108 * k, y + 0.008 * k, 0.024 * k, 0.024 * k, "light", 0);
        }
    }
    // Who's asking, what for, and a button to show them
    let top = wish_top(); let w = this.wish(); let glad = (this.glad ?? 0.0) > 0.0;
    rect(0.03, top, 0.79, 0.13, 0.04, "panel");
    goo_wearing(#{ name: "asks" + (this.wish ?? 0), x: 0.045, y: top + 0.022 - (if glad { abs(wave(6.0, 0)) * 0.015 } else { 0.0 }), size: 0.098, color: w.color, mood: if glad { "joy" } else if (this.clue ?? -1) >= 0 { "worried" } else { "happy" } }, w.wears);
    let words = this.wish_words(); let cut = 0;
    for i in 0..words.len() { if words.sub_string(i, 1) == " " && abs(i - words.len() / 2) < abs(cut - words.len() / 2) { cut = i; } }
    if words.len() < 26 { text(words, 0.405, top + 0.067, 0.039, "ink"); } else { let a = words.sub_string(0, cut); let b = words.sub_string(cut + 1); let size = min(fits(a, 0.5, 0.039), fits(b, 0.5, 0.039)); text(a, 0.405, top + 0.042, size, "ink"); text(b, 0.405, top + 0.09, size, "ink"); }
    rect(0.672, top + 0.017, 0.135, 0.096, 0.032, "good"); text("Show", 0.7395, top + 0.067, 0.042, "light");
    rect(0.84, top, 0.13, 0.13, 0.035, "button");
    picture("dice", 0.863, top + 0.023, 0.084, 0.084, "light", 0);

    /* The shelf */
    if beside() == 0.0 { rect(0.01, 1.03, 0.98, 0.56, 0.045, "shelf"); } else { rect(1.02, 0.02, beside() - 0.04, 1.56, 0.06, "shelf"); }
    let i = 0;
    for g in content("groups") {
        let b = group_box(i);
        rect(b[0], b[1], b[2], b[3], b[3] * 0.3, if this.group == g.id { "button" } else { "panel" });
        text(g.name, b[0] + b[2] / 2.0, b[1] + b[3] * 0.52, fits(g.name, b[2] - 0.012, b[3] * 0.4), "ink");
        i += 1;
    }
    if this.group != "room" {
        let i = 0;
        let can = this.group == "body" || this.look.wears[this.group] != ();
        let now = this.color_shown();
        for c in content("colors") {
            let b = color_box(i); let s = min(b[2], b[3]); let x = b[0] + (b[2] - s) / 2.0;
            if c == now { oval(x, b[1], s, s, "light"); }
            oval(x + s * 0.114, b[1] + s * 0.114, s * 0.772, s * 0.772, if can { c } else { fade(c, 0.35) });
            i += 1;
        }
    }
    let list = this.choices();
    for i in 0..list.len() {
        let b = choice_box(i, list.len());
        rect(b[0], b[1], b[2], b[3], 0.022, if this.lit(list[i][0]) { "button" } else { "panel" });
        // A picture of each, with its name under it where there's room for one
        let named = list.len() <= 7 || beside() > 0.0;
        let s = min(b[2] * 0.84, b[3] - (if named { 0.066 } else { 0.022 }));
        this.show_choice(list[i][0], b[0] + (b[2] - s) / 2.0, b[1] + 0.01, s);
        if named { text(list[i][1], b[0] + b[2] / 2.0, b[1] + b[3] - 0.031, min(0.036, b[2] * 1.45 / max(list[i][1].len(), 5)), "ink"); }
    }
}

/* ---- A demo ---- */
// A goo is dressed for a few wishes: something for each part of the wish, and then it's shown

fn watch_start() { this.wish = random(wishes().len()); this.clue = -1; this.look = plain_look(); this.look.color = content("colors")[random(8)]; this.saved = [(), (), (), (), (), ()]; this.acts = 0; }
fn next_press() {
    if (this.glad ?? 0.0) > 0.0 { return (); }
    if this.acts >= 3 { return "next"; }
    let k = this.missing();
    if k < 0 {
        this.acts += 1;
        return #{ act: ["spot", "show"], aim: 1.6, rest: 1.5 };
    }
    let any = this.wish().parts[k].any; let id = any[(k + this.wish) % any.len()];
    let group = if id.starts_with("room ") { "room" } else if id.contains(" ") { "body" } else { let g = ""; for one in content("groups") { if one.things != () && one.things.contains(id) { g = one.id; } } g };
    if this.group != group { return #{ act: ["spot", "group " + group], aim: if k == 0 { 2.0 } else { 0.9 } }; }
    #{ act: ["spot", if id.contains(" ") { id } else { "wear " + id }], aim: 0.9, rest: 1.1 }
}
