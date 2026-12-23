// Goo Studio. `look` is how the goo looks now: its color, mood, eyes, room, and what it wears in each place,
// as #{ head: ["crown", "yellow"] }. Saved looks are the same.

fn start(puzzle) {
    #{ look: plain_look(), saved: [(), (), (), (), (), ()], group: "head", turn: 0.0, slide: 0.0, spin: 0.0, time: 0.0, cheer: 0.0 }
}

fn plain_look() { #{ color: "pink", mood: "happy", eyes: "round", room: 0, size: 1, wears: #{ head: ["sprout", ""] } } }

fn group_of(id) { for g in content("groups") { if g.id == id { return g; } } () }

fn title(name) {
    if name == "headphones" { return "Headset"; }
    if name == "surprised" { return "Wow"; }
    let words = name.split("_");
    let out = "";
    for w in words { out += (if out == "" { w.sub_string(0, 1).to_upper() + w.sub_string(1) } else { " " + w }); }
    out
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

// Where each choice goes: 7 to a row at most, in two rows
fn choice_box(i, count) {
    let cols = if count > 7 { (count + 1) / 2 } else { max(count, 4) };
    let w = 0.94 / cols;
    let h = if count > 7 { 0.143 } else { 0.18 };
    [0.03 + (i % cols) * w, 1.25 + (i / cols) * h + (if count > 7 { 0.0 } else { 0.05 }), w - 0.012, h - 0.012]
}

fn spots() {
    let all = [];
    for i in 0..6 {
        let x = 0.03 + i * 0.158;
        all.push(#{ id: "look " + i, x: x, y: 0.03, w: 0.145, h: 0.17, label: if this.saved[i] == () { "Save this look" } else { "Wear look " + (i + 1) } });
        if this.saved[i] != () { all.push(#{ id: "clear " + i, x: x + 0.095, y: 0.025, w: 0.05, h: 0.05, label: "Clear look " + (i + 1) }); }
    }
    all.push(#{ id: "dice", x: 0.84, y: 0.23, w: 0.13, h: 0.13, label: "Surprise look" });
    let i = 0;
    for g in content("groups") {
        all.push(#{ id: "group " + g.id, x: 0.02 + i * 0.1375, y: 1.045, w: 0.13, h: 0.085, label: g.name });
        i += 1;
    }
    if this.group != "room" {
        let i = 0;
        for c in content("colors") { all.push(#{ id: "color " + c, x: 0.03 + i * 0.094, y: 1.147, w: 0.088, h: 0.088, label: title(c) }); i += 1; }
    }
    let list = this.choices();
    for i in 0..list.len() {
        let b = choice_box(i, list.len());
        all.push(#{ id: list[i][0], x: b[0], y: b[1], w: b[2], h: b[3], label: list[i][1] });
    }
    all.push(#{ id: "goo", x: 0.12, y: 0.38, w: 0.76, h: 0.64, label: "Your goo. Drag to turn it", drag: true });
    all
}

fn on_spot(id) {
    let at = id.split(" ");
    let what = at[0];
    switch what {
        "goo" => { this.cheer = 1.2; sound("on"); return "keep"; }
        "group" => { this.group = at[1]; return "keep"; }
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
            if this.saved[i] == () { this.saved[i] = this.look; this.cheer = 1.4; sound("save"); burst(0.1 + i * 0.158, 0.11, this.look.color, 14); }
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
        let often = switch g.id { "head" => 0.9, "face" => 0.5, "neck" => 0.4, _ => 0.5 };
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
    if this.spin > 0.0 {
        // Once around
        let step = min(seconds * 0.8, this.spin);
        this.turn += step * 360.0;
        this.spin -= step;
        if this.spin <= 0.001 { this.spin = 0.0; this.turn = this.turn % 360.0; }
    }
    this.spin > 0.0 || this.cheer > 0.0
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
            solid_can(#{ x: x, y: 0.4, z: z, w: 0.2, h: 0.9, top: 0.7, color: "wood", look: "wood" });
            solid_ball(#{ x: x, y: 1.3, z: z, w: 1.2, h: 1.1, color: if room == 2 { "moss" } else { "leaves" }, look: "grass" });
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
            thing(at[1], x, y, s, if worn != () && worn[0] == at[1] { worn[1] } else { "" });
        }
    }
}

// Something to wear, in a box `s` wide, in its own color when `c` is ""
fn thing(name, x, y, s, c) {
    let in_color = |own| if c == "" { own } else { c };
    switch name {
        "party_hat" => {
            cone(x + s * 0.18, y + s * 0.16, s * 0.64, s * 0.76, in_color.call("pink"));
            for d in [[0.45, 0.42], [0.34, 0.68], [0.56, 0.7]] { plain_oval(x + s * d[0], y + s * d[1], s * 0.12, s * 0.12, "yellow"); }
            oval(x + s * 0.39, y + s * 0.04, s * 0.22, s * 0.22, "yellow");
        }
        "top_hat" => { rect(x + s * 0.24, y + s * 0.1, s * 0.52, s * 0.72, s * 0.05, in_color.call("night")); plain_rect(x + s * 0.24, y + s * 0.6, s * 0.52, s * 0.13, "red"); rect(x + s * 0.06, y + s * 0.74, s * 0.88, s * 0.16, s * 0.08, in_color.call("night")); }
        "crown" => { sign("crown", x + s * 0.06, y + s * 0.08, s * 0.88, s * 0.84, in_color.call("yellow")); plain_oval(x + s * 0.43, y + s * 0.62, s * 0.14, s * 0.14, "red"); }
        "straw_hat" => { oval(x + s * 0.02, y + s * 0.52, s * 0.96, s * 0.34, in_color.call("yellow")); oval(x + s * 0.24, y + s * 0.18, s * 0.52, s * 0.56, in_color.call("yellow")); plain_rect(x + s * 0.25, y + s * 0.52, s * 0.5, s * 0.11, "red"); }
        "wizard_hat" => { oval(x + s * 0.02, y + s * 0.7, s * 0.96, s * 0.24, in_color.call("violet")); cone(x + s * 0.2, y + s * 0.02, s * 0.6, s * 0.84, in_color.call("violet")); plain_sign("star", x + s * 0.38, y + s * 0.46, s * 0.26, s * 0.26, "star"); }
        "beanie" => { oval(x + s * 0.12, y + s * 0.2, s * 0.76, s * 0.8, in_color.call("blue")); rect(x + s * 0.06, y + s * 0.62, s * 0.88, s * 0.28, s * 0.1, "white"); oval(x + s * 0.38, y + s * 0.03, s * 0.24, s * 0.24, "white"); }
        "chef_hat" => { for p in [[0.06, 0.2], [0.5, 0.2], [0.27, 0.06]] { oval(x + s * p[0], y + s * p[1], s * 0.46, s * 0.46, in_color.call("white")); } rect(x + s * 0.22, y + s * 0.46, s * 0.56, s * 0.44, s * 0.06, in_color.call("white")); }
        "bow" | "bow_tie" => {
            sign("leaf", x + s * 0.02, y + s * 0.2, s * 0.44, s * 0.6, in_color.call(if name == "bow" { "pink" } else { "red" }), 65);
            sign("leaf", x + s * 0.54, y + s * 0.2, s * 0.44, s * 0.6, in_color.call(if name == "bow" { "pink" } else { "red" }), -65);
            oval(x + s * 0.37, y + s * 0.37, s * 0.26, s * 0.26, in_color.call(if name == "bow" { "pink" } else { "red" }));
        }
        "flowers" => { for f in [[0.02, 0.36, "pink"], [0.54, 0.36, "violet"], [0.27, 0.14, "yellow"]] { small_flower(x + s * f[0], y + s * f[1], s * 0.45, in_color.call(f[2])); } }
        "flower" => { tube([[x + s * 0.5, y + s * 0.5], [x + s * 0.5, y + s * 0.95]], s * 0.08, "leaves"); small_flower(x + s * 0.2, y + s * 0.02, s * 0.6, in_color.call("pink")); }
        "halo" => { ring(x + s * 0.03, y + s * 0.3, s * 0.94, s * 0.48, s * 0.18, "wood"); ring(x + s * 0.06, y + s * 0.3, s * 0.88, s * 0.42, s * 0.12, in_color.call("yellow")); }
        "horns" => { sign("leaf", x + s * 0.1, y + s * 0.12, s * 0.32, s * 0.78, in_color.call("red"), -18); sign("leaf", x + s * 0.58, y + s * 0.12, s * 0.32, s * 0.78, in_color.call("red"), 18); }
        "headphones" => { ring(x + s * 0.12, y + s * 0.1, s * 0.76, s * 0.8, s * 0.09, "ink"); for e in [0.02, 0.7] { rect(x + s * e, y + s * 0.42, s * 0.28, s * 0.44, s * 0.12, in_color.call("blue")); } }
        "sprout" => { tube([[x + s * 0.5, y + s * 0.42], [x + s * 0.5, y + s * 0.95]], s * 0.09, "leaves"); sign("leaf", x + s * 0.1, y + s * 0.06, s * 0.3, s * 0.56, in_color.call("green"), -55); sign("leaf", x + s * 0.6, y + s * 0.06, s * 0.3, s * 0.56, in_color.call("green"), 55); }
        "helmet" => { oval(x + s * 0.08, y + s * 0.14, s * 0.84, s * 0.84, in_color.call("orange")); rect(x + s * 0.02, y + s * 0.62, s * 0.96, s * 0.2, s * 0.08, in_color.call("orange")); plain_rect(x + s * 0.43, y + s * 0.17, s * 0.14, s * 0.45, fade("light", 0.6)); }
        "glasses" | "sunglasses" => {
            plain_rect(x + s * 0.4, y + s * 0.44, s * 0.2, s * 0.07, "ink");
            for e in [0.02, 0.54] { if name == "glasses" { ring(x + s * e, y + s * 0.28, s * 0.44, s * 0.44, s * 0.07, in_color.call("ink")); } else { rect(x + s * e, y + s * 0.32, s * 0.44, s * 0.36, s * 0.12, in_color.call("ink")); } }
        }
        "monocle" => { ring(x + s * 0.2, y + s * 0.08, s * 0.56, s * 0.56, s * 0.09, in_color.call("yellow")); tube([[x + s * 0.72, y + s * 0.5], [x + s * 0.8, y + s * 0.95]], s * 0.04, in_color.call("yellow")); }
        "moustache" => { sign("leaf", x + s * 0.1, y + s * 0.2, s * 0.34, s * 0.62, in_color.call("ink"), 68); sign("leaf", x + s * 0.56, y + s * 0.2, s * 0.34, s * 0.62, in_color.call("ink"), -68); }
        "scarf" => { rect(x + s * 0.58, y + s * 0.4, s * 0.24, s * 0.54, s * 0.06, in_color.call("red")); rect(x + s * 0.06, y + s * 0.2, s * 0.88, s * 0.32, s * 0.16, in_color.call("red")); plain_rect(x + s * 0.6, y + s * 0.76, s * 0.2, s * 0.07, "white"); }
        "wings" | "bat_wings" => { for w in [[0.04, -28], [0.52, 28]] { for f in 0..3 { sign("leaf", x + s * (w[0] + 0.05), y + s * (0.05 + f * 0.14), s * 0.34, s * (0.74 - f * 0.1), in_color.call(if name == "wings" { "white" } else { "night" }), w[1] * (1 + f)); } } }
        "cape" => { cone(x + s * 0.08, y + s * 0.06, s * 0.84, s * 0.88, in_color.call("red")); oval(x + s * 0.38, y + s * 0.06, s * 0.24, s * 0.2, "yellow"); }
        "backpack" => { rect(x + s * 0.14, y + s * 0.08, s * 0.72, s * 0.84, s * 0.2, in_color.call("orange")); rect(x + s * 0.24, y + s * 0.5, s * 0.52, s * 0.32, s * 0.08, in_color.call("orange")); plain_rect(x + s * 0.42, y + s * 0.46, s * 0.16, s * 0.12, "yellow"); }
        "sword" => { tube([[x + s * 0.4, y + s * 0.6], [x + s * 0.88, y + s * 0.12]], s * 0.15, in_color.call("white")); tube([[x + s * 0.22, y + s * 0.48], [x + s * 0.52, y + s * 0.78]], s * 0.12, "yellow"); tube([[x + s * 0.14, y + s * 0.86], [x + s * 0.32, y + s * 0.68]], s * 0.12, "wood"); }
        "wand" => { tube([[x + s * 0.14, y + s * 0.88], [x + s * 0.6, y + s * 0.42]], s * 0.1, "wood"); sign("star", x + s * 0.4, y + s * 0.02, s * 0.56, s * 0.56, in_color.call("yellow")); }
        "shield" => { sign("shield", x + s * 0.12, y + s * 0.06, s * 0.76, s * 0.88, in_color.call("blue")); plain_sign("star", x + s * 0.32, y + s * 0.26, s * 0.36, s * 0.36, "light"); }
        "balloon" => { tube([[x + s * 0.5, y + s * 0.7], [x + s * 0.46, y + s * 0.98]], s * 0.03, "ink"); oval(x + s * 0.2, y + s * 0.02, s * 0.6, s * 0.7, in_color.call("red")); }
        _ => { tube([[x + s * 0.2, y + s * 0.9], [x + s * 0.7, y + s * 0.34]], s * 0.11, "wood"); tube([[x + s * 0.34, y + s * 0.14], [x + s * 0.76, y + s * 0.26], [x + s * 0.92, y + s * 0.66]], s * 0.15, in_color.call("white")); }
    }
}

// A pointed shape, for hats and capes
fn cone(x, y, w, h, c) { sign("arrow", x + (w - h) / 2.0, y + (h - w) / 2.0, h, w, c, -90); }

fn small_flower(x, y, s, c) {
    sign("flower", x, y, s, s, c);
    oval(x + s * 0.33, y + s * 0.33, s * 0.34, s * 0.34, if c == "yellow" { "orange" } else { "yellow" });
}

fn shape_of(size) { [[0.95, 0.85], [1.05, 1.25], [1.4, 1.05]][size] }

fn draw() {
    let l = this.look;
    camera(0, 1.55, 5.4, 0, 0.62, 0, 41);
    draw_room(l.room);
    solid_can(#{ x: 0, y: 0.1, z: 0, w: 2.1, h: 0.22, round: 0.06, color: "stand" });
    solid_can(#{ x: 0, y: 0.215, z: 0, w: 1.7, h: 0.04, color: "stand2" });
    let s = shape_of(l.size);
    let hop = if this.cheer > 0.0 { abs(sin(this.cheer * 7.0)) * 0.22 * min(this.cheer * 2.0, 1.0) } else { 0.0 };
    let pulled = drag();
    if pulled != () { this.slide = pulled.dx * 260.0; }
    let turn = this.turn + this.slide;
    solid_goo(#{ name: "star", x: 0, y: 0.23 + hop, z: 0, w: s[0], h: s[1], turn: turn, color: l.color, mood: if this.cheer > 0.1 && l.mood == "happy" { "joy" } else { l.mood }, eyes: l.eyes, wears: worn_by(l) });

    /* Saved looks */
    for i in 0..6 {
        let x = 0.03 + i * 0.158;
        let look = this.saved[i];
        rect(x, 0.03, 0.145, 0.17, 0.03, if look == () { "#ffffff80" } else { "panel" });
        if look == () { picture("plus", x + 0.045, 0.087, 0.055, 0.055, "ink", 0); }
        else {
            goo(#{ x: x + 0.022, y: 0.075, size: 0.1, color: look.color, mood: look.mood, eyes: look.eyes });
            let h = look.wears["head"];
            if h != () {
                if h[0] == "headphones" { thing(h[0], x + 0.018, 0.075, 0.108, h[1]); } else { thing(h[0], x + 0.042, if h[0] == "halo" { 0.035 } else { 0.044 }, 0.06, h[1]); }
            }
            let f = look.wears["face"];
            if f != () { thing(f[0], x + 0.047, if f[0] == "moustache" { 0.112 } else { 0.092 }, 0.05, f[1]); }
            oval(x + 0.095, 0.025, 0.05, 0.05, "bad");
            picture("cross", x + 0.108, 0.038, 0.024, 0.024, "light", 0);
        }
    }
    rect(0.84, 0.23, 0.13, 0.13, 0.035, "button");
    picture("dice", 0.863, 0.253, 0.084, 0.084, "light", 0);

    /* The shelf */
    rect(0.01, 1.03, 0.98, 0.56, 0.045, "shelf");
    let i = 0;
    for g in content("groups") {
        rect(0.02 + i * 0.1375, 1.045, 0.13, 0.085, 0.025, if this.group == g.id { "button" } else { "panel" });
        text(g.name, 0.085 + i * 0.1375, 1.089, 0.036, "ink");
        i += 1;
    }
    if this.group != "room" {
        let i = 0;
        let can = this.group == "body" || this.look.wears[this.group] != ();
        let now = this.color_shown();
        for c in content("colors") {
            let x = 0.036 + i * 0.094;
            if c == now { oval(x - 0.006, 1.147, 0.088, 0.088, "light"); }
            oval(x + 0.004, 1.157, 0.068, 0.068, if can { c } else { fade(c, 0.35) });
            i += 1;
        }
    }
    let list = this.choices();
    for i in 0..list.len() {
        let b = choice_box(i, list.len());
        rect(b[0], b[1], b[2], b[3], 0.022, if this.lit(list[i][0]) { "button" } else { "panel" });
        // A picture of each, with its name under it where there's room for one
        let named = list.len() <= 7;
        let s = min(b[2] * 0.84, b[3] - (if named { 0.066 } else { 0.022 }));
        this.show_choice(list[i][0], b[0] + (b[2] - s) / 2.0, b[1] + 0.01, s);
        if named { text(list[i][1], b[0] + b[2] / 2.0, b[1] + b[3] - 0.031, min(0.036, b[2] * 1.45 / max(list[i][1].len(), 5)), "ink"); }
    }
}
