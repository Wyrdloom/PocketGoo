// Copy the Goo: a guest in costume shows for a few seconds, and the player dresses another goo the same from memory.
// A guest in `content` is [name, color, seconds to look, how many choices there are for each part, costume], where a
// costume is words such as "head:crown tail:none", and a second guest's color and costume can follow. What isn't in it is
// never asked. `parts` has each part's name and all there is for it.

fn theme() { #{ button: "#d9447c", panel: "#fffaf6", path: "#ffdca8", closed: "#9a82b4", good: "#24965a", shade: "#2a1238dc" } }
fn journey() {
    let names = []; for p in 0..3 { for g in content("guests" + p) { names.push(g[0]); } }
    #{ pages: ["The Fitting Room", "The Costume Shop", "The Grand Ball"], each: 10, names: names, wild: "Late Guest" }
}
fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, tries: 0, luck: 1,
        time: 0.0, phase: "ready", wait: 0.0, plan: #{}, ask: 0, mine: #{}, options: #{}, part: 0, looks: 0, right: [], kept: [], stars: 0,
        turn: 0.0, aim: 0.0, last: (), shut: 1.0, hop: 0.0
    };
    game.trek_play(1);
    game.tell("start");
    game
}

/* ---- Costumes ---- */

fn read_look(text) { let look = #{}; for w in text.split(" ") { let at = w.split(":"); look[at[0]] = at[1]; } look }
fn part_order() { ["shape", "mood", "eyes", "marks", "head", "ears", "face", "neck", "back", "tail", "hand"] }
fn parts_in(look) { let all = []; for p in part_order() { if look[p] != () { all.push(p); } } all }
fn can_be_bare(part) { !["shape", "mood", "eyes"].contains(part) }
// A goo before it's dressed
fn bare(part) { switch part { "shape" => "tall", "mood" => "happy", "eyes" => "round", _ => "none" } }
fn guest_plan(g) {
    let guests = [#{ color: g[1], look: read_look(g[4]) }];
    if g.len() > 5 { guests.push(#{ color: g[5], look: read_look(g[6]) }); }
    #{ name: g[0], seconds: g[2], choices: g[3], guests: guests }
}
fn make(plan) {
    let known = content("parts");
    let count = plan.parts - if plan.two { 2 } else { 0 };
    // (Nothing is asked that something else on the goo could hide, as a glad face shuts its eyes)
    let pool = shuffled(["mood", "marks", "head", "ears", "face", "neck", "back", "tail", "hand", "shape", "eyes"]);
    let parts = [];
    for p in pool {
        if parts.len() >= count { break; }
        let no = switch p { "head" => ["ears"], "ears" => ["head"], "eyes" => ["face", "mood"], "mood" => ["face", "eyes"], "face" => ["eyes", "mood"], "tail" => ["back"], "back" => ["tail"], _ => [] };
        let hidden = false; for n in no { if parts.contains(n) { hidden = true; } }
        if !hidden { parts.push(p); }
    }
    if parts.len() < count { return (); }
    let colors = shuffled(["pink", "red", "orange", "yellow", "green", "mint", "blue", "violet"]);
    let guests = [];
    for i in 0..if plan.two { 2 } else { 1 } {
        let look = #{};
        for p in parts {
            let all = known[p];
            look[p] = if can_be_bare(p) && random() < 0.14 { "none" } else { all[1 + random(all.len() - 1)] };
            if i == 1 && look[p] == guests[0].look[p] { look[p] = if can_be_bare(p) { "none" } else { all[1 + (all.index_of(look[p]) % (all.len() - 1))] }; if look[p] == guests[0].look[p] { look[p] = all[1]; } }
        }
        guests.push(#{ color: colors[i], look: look });
    }
    let bare_ones = 0; for p in parts { if guests[0].look[p] == "none" { bare_ones += 1; } }
    if bare_ones > 2 { return (); }
    #{ name: if plan.two { "Two Late Guests" } else { "Late Guest" }, seconds: plan.seconds * (count + if plan.two { 2.5 } else { 0.8 }), choices: plan.choices, guests: guests }
}

fn begin(n) {
    let plan = if n == 0 { make_level(12, today()) } else if n > trek_last() { make_level(n - trek_last()) } else { guest_plan(content("guests" + (n - 1) / 10)[(n - 1) % 10]) };
    this.tries += 1;
    this.luck = if n == 0 { (today() * 7919 + 31) % 2000000011 } else { (n * 104729 + this.tries * 15485863 + 7) % 2000000011 };
    this.plan = plan;
    this.ask = if plan.guests.len() > 1 { this.dice(2) } else { 0 };
    this.plan.parts = parts_in(plan.guests[this.ask].look);
    // What there is to choose from: what the guest has, what the other one has, and more by chance
    this.options = #{};
    let known = content("parts");
    for p in this.plan.parts {
        let all = []; for g in plan.guests { let v = g.look[p]; if v != () && v != "none" && !all.contains(v) { all.push(v); } }
        let rest = known[p].extract(1);
        let many = min(plan.choices, rest.len());
        while all.len() < many { let v = rest[this.dice(rest.len())]; if !all.contains(v) { all.push(v); } }
        // (In the order they always have, so their place says nothing)
        let row = []; for v in rest { if all.contains(v) { row.push(v); } }
        if can_be_bare(p) { row.push("none"); }
        this.options[p] = row;
    }
    this.mine = #{}; this.kept = []; this.right = []; this.looks = 0; this.stars = 0; this.part = 0; this.shut = 1.0;
    if n > 10 && n <= 30 && n % 10 == 1 { this.tell("land" + (n - 1) / 10); }
    this.get_ready();
}
fn get_ready() { this.phase = "ready"; this.wait = 0.0; this.turn = 0.0; this.aim = 0.0; }
fn look_time() { if this.looks == 0 { this.plan.seconds * 1.0 } else { max(this.plan.seconds * 0.6, 4.0) } }
fn has_back(parts) { parts.contains("back") || parts.contains("tail") }
fn to_dress() { let left = []; for i in 0..this.plan.parts.len() { if this.mine[this.plan.parts[i]] == () { left.push(i); } } left }

/* ---- Time ---- */

fn on_frame(seconds) {
    let seconds = min(seconds, 0.05);
    this.time += seconds;
    if this.talk_frame(seconds) { return true; }
    if this.on_map() { return true; }
    this.wait += seconds;
    this.hop = max(this.hop - seconds * 2.5, 0.0);
    let open = this.phase == "look" || this.phase == "dress" || this.phase == "show" || this.phase == "card";
    this.shut = limit(this.shut + if open { -seconds * 2.4 } else { seconds * 3.0 }, 0.0, 1.0);
    switch this.phase {
        "ready" => { if this.wait > 1.5 { this.phase = "look"; this.wait = 0.0; sound("curtain"); } }
        "look" => { if this.wait > this.look_time() { this.phase = "fall"; this.wait = 0.0; sound("curtain"); } }
        "fall" => { if this.wait > 0.75 { this.phase = "dress"; this.wait = 0.0; let left = this.to_dress(); this.part = if left.len() > 0 { left[0] } else { 0 }; this.face_part(); } }
        "dress" => {
            let by = 0.0; if held("q") { by -= 1.0; } if held("e") { by += 1.0; }
            if by != 0.0 { this.aim += by * 170.0 * seconds; }
            this.turn += (this.aim - this.turn) * min(1.0, seconds * 8.0);
        }
        "show" => {
            // One part after another is checked
            let was = this.checked(this.wait - seconds); let now = this.checked(this.wait);
            if now > was && now <= this.right.len() { sound(if this.right[now - 1] { "right" } else { "wrong" }); if now == this.right.len() { this.judge(); } }
        }
        _ => {}
    }
    true
}
// How many parts have been checked so many seconds after the two stand side by side
fn checked(wait) { if wait < 0.9 { 0 } else { min(((wait - 0.9) / 0.32).floor().to_int() + 1, this.plan.parts.len()) } }
fn all_checked() { this.phase == "show" && this.checked(this.wait) >= this.plan.parts.len() }
fn wrong_ones() { let n = 0; for r in this.right { if !r { n += 1; } } n }
// The stars for what's right. Half of it is enough to go on
fn earned() { let wrong = this.wrong_ones(); if wrong * 2 > this.right.len() { 0 } else { max(3 - wrong - this.looks, 1) } }
fn judge() {
    let wrong = this.wrong_ones();
    if this.earned() == 0 { this.stars = 0; return; }
    this.stars = this.earned();
    if wrong == 0 { sound("won"); fireworks(["pink", "star", "mint", "violet"], 0.4); }
    if this.trek.level == trek_last() { this.tell("end"); }
}
fn face_part() { let p = this.plan.parts[this.part]; this.aim = if p == "back" || p == "tail" { 152.0 } else { 0.0 }; }

/* ---- Pressing ---- */

fn wear(value) {
    let p = this.plan.parts[this.part];
    let first = this.mine[p] == ();
    this.mine[p] = value;
    this.hop = 1.0;
    sound(if value == "none" { "off" } else { "on" });
    // On to the next part that has nothing yet, the first time round
    if first {
        let n = this.plan.parts.len();
        for i in 1..n { let k = (this.part + i) % n; if this.mine[this.plan.parts[k]] == () { this.part = k; this.face_part(); break; } }
    }
}
fn done() {
    if this.to_dress().len() > 0 { return false; }
    let look = this.plan.guests[this.ask].look;
    this.right = []; this.kept = [];
    for p in this.plan.parts { let ok = this.mine[p] == look[p]; this.right.push(ok); if ok { this.kept.push(p); } }
    this.phase = "show"; this.wait = 0.0;
    // (Kept at once, so leaving before the end card doesn't lose it)
    if this.earned() > 0 { this.trek_won(this.earned()); }
    sound("curtain");
    true
}
fn look_again() {
    this.looks += 1;
    // What was right stays on
    if this.phase == "show" { for p in this.plan.parts { if !this.kept.contains(p) { this.mine[p] = (); } } }
    sound("tap");
    this.get_ready();
}
fn end_buttons() {
    if this.stars == 0 { return [["look", "Look again"], ["map", "Map"]]; }
    if this.trek.level == 0 { return [["week", "Go on"], ["again", "Again"]]; }
    this.trek_buttons()
}
fn end_spots() {
    let names = this.end_buttons(); let all = []; let x = 0.04;
    for i in 1..names.len() { all.push(#{ id: names[i][0], x: x, y: 1.46, w: 0.2, h: 0.11, label: names[i][1] }); x += 0.215; }
    all.insert(0, #{ id: names[0][0], x: x, y: 1.46, w: 0.96 - x, h: 0.11, label: names[0][1] });
    all
}
fn tile_box(i, n) {
    let cols = if n > 4 { (n + 1) / 2 } else { max(n, 3) };
    let rows = if n > 4 { 2 } else { 1 };
    let w = 0.94 / cols; let h = 0.29 / rows;
    [0.03 + (i % cols) * w + 0.006, 1.15 + (i / cols) * h, w - 0.012, h - 0.012]
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.phase == "card" { return this.trek_end_spots(); }
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }];
    if this.phase == "show" { if this.all_checked() { all.append(this.end_spots()); } return all; }
    if this.phase != "dress" { return all; }
    let n = this.plan.parts.len();
    let known = content("parts");
    for i in 0..n { let p = this.plan.parts[i]; all.push(#{ id: "part" + i, x: 0.03 + i * 0.94 / n, y: 1.035, w: 0.94 / n - 0.008, h: 0.1, label: known[p][0] + if this.kept.contains(p) { ", right" } else if this.mine[p] != () { ", " + value_name(p, this.mine[p]) } else { ", not chosen yet" } }); }
    let p = this.plan.parts[this.part];
    let list = this.options[p];
    if !this.kept.contains(p) { for i in 0..list.len() { let b = tile_box(i, list.len()); all.push(#{ id: "wear" + i, x: b[0], y: b[1], w: b[2], h: b[3], label: value_name(p, list[i]) }); } }
    all.push(#{ id: "peek", x: 0.03, y: 1.46, w: 0.2, h: 0.11, label: "Open the curtain again, for a star" });
    all.push(#{ id: "done", x: 0.25, y: 1.46, w: 0.72, h: 0.11, label: if this.to_dress().len() > 0 { "Done, once every part is chosen" } else { "Done" } });
    all
}
fn value_name(part, value) { if value == "none" { "Nothing" } else { worn_name(switch value { "one" => "one_eye", "round" => "two_eyes", "slits" => "cool_eyes", _ => value }) } }
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.on_map() || this.phase == "card" { return this.trek_spot(id); }
    if id == "week" { sound("tap"); this.phase = "card"; this.wait = 0.0; return "keep"; }
    if id == "look" { this.look_again(); return "keep"; }
    if this.phase == "dress" {
        if id == "peek" { this.look_again(); return "keep"; }
        if id == "done" { if this.done() { return "keep"; } this.part = this.to_dress()[0]; this.face_part(); sound("wrong"); return "keep"; }
        if id.starts_with("part") { this.part = parse_int(id.sub_string(4)); this.face_part(); sound("tap"); return "keep"; }
        if id.starts_with("wear") { this.wear(this.options[this.plan.parts[this.part]][parse_int(id.sub_string(4))]); return "keep"; }
    }
    this.trek_spot(id)
}
fn on_press(x, y) { if this.phase != "dress" || this.on_map() || this.talking() || y > 1.02 { return false; } this.last = x; "keep" }
fn on_move(x, y) { if this.last == () || this.phase != "dress" { return false; } let by = (x - this.last) * 330.0; this.last = x; this.aim += by; this.turn += by; "keep" }
fn on_release(x, y) { if this.last == () { return false; } this.last = (); "keep" }
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if key == "m" || key == "Escape" { if this.on_map() { return this.trek_play(this.trek.level); } this.open_trek(); return "keep"; }
    if this.on_map() || this.phase != "dress" { return false; }
    if key == "h" { this.look_again(); return "keep"; }
    if key == "q" || key == "e" { return "keep"; }
    false
}
fn status() { "" }
fn finished() { false }
fn share() {
    if this.trek.level == 0 && this.stars > 0 {
        let line = ""; for r in this.right { line += if r { "🟩" } else { "⬜" }; }
        return "Today's Copy the Goo: " + this.stars + " of 3 stars.\n" + line;
    }
    if this.trek.reached < 2 { return ""; }
    let got = 0; for s in this.trek.stars { got += s; }
    "I dressed " + counted(min(this.trek.reached - 1, 30), "goo") + " from memory and won " + counted(got, "star") + "."
}

/* ---- Drawing ---- */

fn shape_size(name) { switch name { "small" => [0.95, 0.85], "wide" => [1.4, 1.05], _ => [1.05, 1.25] } }
fn draw_dressed(name, color, look, x, y, turn, mood) {
    let s = shape_size(look.shape ?? "tall");
    let worn = [];
    for p in ["head", "ears", "face", "neck", "back", "tail", "hand"] { let v = look[p]; if v != () && v != "none" { worn.push(v); } }
    solid_goo(#{ name: name, x: x, y: y, z: 0, w: s[0], h: s[1], turn: turn, color: color, mood: look.mood ?? mood, eyes: look.eyes ?? "round", marks: look.marks ?? "none", mark: if color == "white" { "#8f86c9" } else { "#fff6e6" }, clear: 0.35, look_x: 0, look_y: 0, wears: worn });
}

fn room_of() { if this.on_map() { this.trek.page } else if this.trek.level == 0 { 2 } else { trek_page(this.trek.level) } }
fn draw_room(land) {
    if model("room" + land) {
        let wall = ["#b46a9c", "#4f8fb0", "#4a3a8c"][land]; let trim = ["#ffe3c4", "#fff0cf", "#ffd34d"][land]; let floor = ["#8a4a7c", "#3d6f94", "#6a4fb4"][land];
        solid_block(#{ y: 3, z: -3.2, w: 24, h: 14, d: 0.4, color: wall });
        solid_block(#{ y: -0.5, z: 2, w: 24, h: 1, d: 12, color: floor });
        // Boards that run toward us, and a round rug with a border under whoever stands there
        for i in 0..19 { solid_block(#{ x: (i - 9) * 0.66, y: 0.002, z: 2, w: 0.63, h: 0.01, d: 12, color: mix(floor, if i % 2 == 0 { "#ffffff" } else { "#2a1238" }, 0.05 + luck(i + 4) * 0.12) }); }
        let rug = ["#e2688f", "#ff8a6b", "#c2458f"][land];
        for i in 0..4 { solid_can(#{ y: 0.012 + i * 0.007, z: 0.35, w: 5.6 - [0.0, 0.3, 1.3, 1.55][i], h: 0.02, round: 0.006, color: [trim, rug, mix(rug, trim, 0.55), mix(rug, "#2a1238", 0.12)][i] }); }
        for i in 0..24 { let a = i * 0.261799; solid_ball(#{ x: sin(a) * 2.32, y: 0.03, z: 0.35 + cos(a) * 2.32, w: 0.17, h: 0.03, d: 0.17, color: trim }); }
        for i in 0..21 { solid_block(#{ x: (i - 10) * 0.62, y: 3.4, z: -2.99, w: 0.26, h: 12, d: 0.03, color: mix(wall, "#ffffff", 0.1) }); }
        solid_block(#{ y: 0.55, z: -2.95, w: 24, h: 1.1, d: 0.14, color: mix(wall, "#2a1238", 0.32) }); solid_block(#{ y: 1.13, z: -2.9, w: 24, h: 0.1, d: 0.2, round: 0.03, color: trim });
        switch land {
            0 => {
                // The frame of the mirror that's away, and a stand with hats
                solid_block(#{ y: 2.1, z: -2.9, w: 2.3, h: 3.5, d: 0.16, round: 0.08, color: "#ffcf5a" }); solid_block(#{ y: 2.1, z: -2.84, w: 1.95, h: 3.15, d: 0.16, round: 0.06, color: "#7d4a86" });
                solid_ball(#{ y: 3.95, z: -2.85, size: 0.4, color: "#ff8fb0" }); for s in [-1, 1] { solid_ball(#{ x: s * 1.12, y: 3.8, z: -2.85, size: 0.24, color: "#ffe3c4" }); }
                for s in [-1, 1] { solid_can(#{ x: s * 2.3, y: 1.0, z: -2.1, w: 0.1, h: 2.0, color: "#ffcf5a" }); solid_can(#{ x: s * 2.3, y: 0.05, z: -2.1, w: 0.7, h: 0.1, round: 0.04, color: "#ffcf5a" }); solid_ball(#{ x: s * 2.3, y: 2.1, z: -2.1, w: 0.5, h: 0.6, d: 0.5, color: "#fff0d8", look: "glow" }); }
            }
            1 => {
                // Shelves of hats and boxes
                for r in 0..3 { let y = 1.75 + r * 1.05;
                    for s in [-1, 1] {
                        solid_block(#{ x: s * 1.75, y: y, z: -2.7, w: 1.9, h: 0.09, d: 0.6, round: 0.03, color: "#fff0cf" });
                        for k in 0..3 { let c = ["#ff8a6b", "#ffd34d", "#8fd694", "#c79cf0", "#ff8fb0", "#6fc4e8"][(r * 3 + k + s + 1) % 6]; let x = s * 1.75 + (k - 1) * 0.6;
                            if (r + k) % 2 == 0 { solid_can(#{ x: x, y: y + 0.08, z: -2.65, w: 0.56, h: 0.06, round: 0.02, color: c }); solid_can(#{ x: x, y: y + 0.26, z: -2.65, w: 0.34, h: 0.36, top: 0.9, round: 0.06, color: c }); solid_can(#{ x: x, y: y + 0.15, z: -2.65, w: 0.36, h: 0.08, color: "#fffaf0" }); }
                            else { solid_block(#{ x: x, y: y + 0.24, z: -2.65, w: 0.46, h: 0.38, d: 0.4, round: 0.04, color: c }); solid_block(#{ x: x, y: y + 0.42, z: -2.65, w: 0.5, h: 0.08, d: 0.44, round: 0.03, color: "#fffaf0" }); }
                        }
                    }
                }
            }
            _ => {
                // Tall windows on the night, and a chandelier
                for s in [-1, 1] { solid_block(#{ x: s * 1.75, y: 2.7, z: -2.93, w: 1.3, h: 3.0, d: 0.14, round: 0.06, color: "#ffd34d" }); solid_block(#{ x: s * 1.75, y: 2.7, z: -2.88, w: 1.1, h: 2.8, d: 0.14, round: 0.04, color: "#28398f", look: "glow" }); solid_block(#{ x: s * 1.75, y: 2.7, z: -2.8, w: 0.06, h: 2.8, d: 0.06, color: "#ffd34d" }); solid_block(#{ x: s * 1.75, y: 2.9, z: -2.8, w: 1.1, h: 0.06, d: 0.06, color: "#ffd34d" });
                    for k in 0..4 { solid_star(#{ x: s * 1.75 + [-0.32, 0.28, -0.2, 0.36][k], y: [3.6, 3.3, 2.4, 2.0][k], z: -2.78, w: 0.16, h: 0.16, d: 0.03, color: "#fff2c2", look: "glow" }); } }
                solid_can(#{ y: 5.0, z: -1.6, w: 0.05, h: 2.0, color: "#ffd34d" }); solid_can(#{ y: 4.0, z: -1.6, w: 1.5, h: 0.09, round: 0.04, color: "#ffd34d" });
                for k in 0..8 { let a = k * 0.7854; solid_can(#{ x: sin(a) * 0.68, y: 4.13, z: -1.6 + cos(a) * 0.3, w: 0.08, h: 0.2, color: "#fffaf0" }); solid_ball(#{ x: sin(a) * 0.68, y: 4.3, z: -1.6 + cos(a) * 0.3, w: 0.13, h: 0.2, color: "#ffe9a8", look: "glow" }); }
            }
        }
        end_model();
    }
    solid_model("room" + land, #{ x: 0 });
}
fn draw_stand(x, wide) {
    if model("stand") {
        solid_can(#{ y: 0.06, w: 1.9, h: 0.14, round: 0.06, color: "#fff0d8" });
        solid_can(#{ y: 0.17, w: 1.62, h: 0.14, round: 0.06, color: "#ffcf5a" });
        solid_can(#{ y: 0.235, w: 1.44, h: 0.04, round: 0.015, color: "#d9447c" });
        end_model();
    }
    solid_model("stand", #{ x: x, size: wide });
}
// Two curtains that meet in the middle, gathered at the sides when they're open
fn draw_curtains(shut) {
    if model("curtain") {
        for i in 0..9 { solid_can(#{ x: i * 0.36 + 0.18, y: 2.6, z: (i % 2) * 0.16, w: 0.46, h: 5.6, color: if i % 2 == 0 { "#e04a80" } else { "#c33a6c" } }); solid_ball(#{ x: i * 0.36 + 0.18, y: -0.16, z: (i % 2) * 0.16, w: 0.44, h: 0.16, color: "#ffd34d" }); }
        end_model();
    }
    let e = shut * shut * (3.0 - 2.0 * shut);
    for s in [-1, 1] { solid_model("curtain", #{ x: if s > 0 { (1.0 - e) * 2.6 } else { -(1.0 - e) * 2.6 }, y: 0.3, z: 1.25, turn: if s > 0 { 0 } else { 180 } }); }
}

fn draw() {
    let map = this.on_map();
    let land = this.room_of();
    let two = !map && (this.phase == "show" || this.phase == "card" || this.plan.guests.len() > 1 && this.phase != "dress");
    let dress = !map && this.phase == "dress";
    if map || dress { camera(0, 1.6, 5.7, 0, 0.55, 0, 41); } else if this.phase == "show" || this.phase == "card" { camera(0, 1.75, 7.6, 0, 0.62, 0, 40); }
    else if two { camera(0, 1.7, 6.7, 0, 1.0, 0, 38); } else { camera(0, 1.6, 5.0, 0, 0.95, 0, 40); }
    sky("#3a1c4a", "#5a2a5e"); sunlight(-0.45, 0.75, 0.6, 1);
    draw_room(land);
    if map { solid_goo(#{ name: "velour", x: 0, y: 0, z: -0.6, w: 1.3, h: 1.5, color: "velour", mood: "happy", wears: ["flowers", "monocle", "bow_tie"] }); this.draw_trek(); this.draw_talk(); return; }
    let guests = this.plan.guests;
    let wave_at = sin(this.time * 1.4) * 9.0;
    if this.phase == "show" || this.phase == "card" {
        let g = guests[this.ask];
        let t = this.wait;
        // They turn around together
        let turn = if has_back(this.plan.parts) { t * 60.0 } else { sin(t * 1.2) * 32.0 };
        draw_stand(-0.98, 0.92); draw_stand(0.98, 0.92);
        let glad = if this.stars > 0 { abs(sin(t * 5.0)) * 0.1 } else { 0.0 };
        draw_dressed("guest", g.color, g.look, -0.98, 0.24 + glad, turn, "happy");
        draw_dressed("mine", g.color, this.mine, 0.98, 0.24 + glad, turn, "happy");
    } else if this.phase == "dress" {
        draw_stand(0, 1);
        draw_dressed("mine", guests[this.ask].color, this.mine, 0, 0.25 + sin(this.hop * 3.14159) * 0.14, this.turn, "happy");
    } else {
        // (Nothing of a guest can be seen before the curtain opens or after it fell)
        let seen = this.phase == "look" || (this.phase == "fall" && this.shut < 1.0);
        let t = if this.phase == "look" { this.wait / this.look_time() } else { 1.0 };
        let back = has_back(parts_in(guests[0].look));
        let round = limit((t - 0.22) / 0.5, 0.0, 1.0);
        let turn = if back { 360.0 * round * round * (3.0 - 2.0 * round) } else { sin(this.wait * 1.5) * 24.0 };
        for i in 0..guests.len() {
            let x = if guests.len() > 1 { [-0.98, 0.98][i] } else { 0.0 };
            draw_stand(x, if guests.len() > 1 { 0.92 } else { 1.0 });
            if seen { draw_dressed("guest" + i, guests[i].color, guests[i].look, x, 0.24, turn, "happy"); }
        }
    }
    if this.shut > 0.0 { draw_curtains(this.shut); }
    if this.phase == "ready" && !this.talking() { solid_goo(#{ name: "velour", x: 0.0, y: 0, z: 2.3, w: 0.8, h: 0.95, color: "velour", mood: "happy", turn: wave_at, wears: ["flowers", "monocle", "bow_tie"] }); }
    this.draw_words();
    this.draw_talk();
}

fn draw_words() {
    if this.phase == "card" { let wrong = this.wrong_ones(); this.draw_trek_end(#{ title: if wrong == 0 { "A perfect copy!" } else { "Very close!" }, good: true, stars: this.stars, goo: "velour", says: (this.right.len() - wrong) + " of " + this.right.len() + " parts were right." }); return; }
    draw_map_button(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 });
    let name = if this.trek.level > 0 && this.trek.level <= trek_last() { this.trek.level + ". " + this.plan.name } else { this.trek_name() };
    rect(0.19, 0.045, 0.62, 0.09, 0.045, paint("shade")); text(name, 0.5, 0.092, fits(name, 0.56, 0.05), paint("light"));
    let h = view_height();
    switch this.phase {
        "ready" => hint(if this.looks > 0 { "One more look" } else if this.plan.guests.len() > 1 { "Two guests. Look at both!" } else { "Look closely!" }, h - 0.12),
        "look" => {
            bar(1.0 - this.wait / this.look_time(), 0.14, h - 0.14, 0.72, 0.05, paint("star"));
            this.draw_guest_names(h - 0.2);
        }
        "dress" => {
            if this.plan.guests.len() > 1 { hint(if this.ask == 0 { "Dress the one on the left" } else { "Dress the one on the right" }, 0.21); }
            this.draw_shelf();
        }
        "show" => this.draw_checks(),
        _ => {}
    }
}
fn draw_guest_names(y) { if this.plan.guests.len() > 1 { for i in 0..2 { badge(["Left", "Right"][i], 0.12 + i * 0.46, y - 0.08, 0.3); } } }

// A small picture of what a part can be
fn draw_value(part, value, x, y, s) {
    let color = this.plan.guests[this.ask].color;
    switch part {
        "mood" => goo(#{ x: x, y: y, size: s, color: color, mood: value }),
        "eyes" => goo(#{ x: x, y: y, size: s, color: color, mood: "happy", eyes: value }),
        "shape" => { let b = switch value { "small" => [0.6, 0.58], "wide" => [1.0, 0.74], _ => [0.66, 1.0] }; goo(#{ x: x + s * (1.0 - b[0]) / 2.0, y: y + s * (1.0 - b[1]), w: s * b[0], h: s * b[1], color: color, mood: "happy" }); }
        "marks" => {
            goo(#{ x: x, y: y, size: s, color: color, mood: "none", clear: 0.2 });
            if value == "none" { return; }
            let c = "#fff6e6f0";
            switch value {
                "spots" => { for p in [[0.3, 0.36, 0.17], [0.56, 0.28, 0.13], [0.5, 0.54, 0.2], [0.24, 0.64, 0.14], [0.7, 0.68, 0.13]] { plain_oval(x + s * p[0], y + s * p[1], s * p[2], s * p[2], c); } }
                "stripes" => { for p in [[0.3, 0.7, 0.3], [0.22, 0.78, 0.52], [0.17, 0.83, 0.74]] { tube([[x + s * p[0], y + s * p[2]], [x + s * 0.5, y + s * (p[2] + 0.05)], [x + s * p[1], y + s * p[2]]], s * 0.1, c); } }
                "belly" => plain_oval(x + s * 0.27, y + s * 0.44, s * 0.46, s * 0.46, c),
                "freckles" => { for i in 0..11 { plain_oval(x + s * (0.22 + (i * 5 % 11) * 0.053), y + s * (0.3 + i * 0.054), s * 0.06, s * 0.06, c); } }
                "dipped" => rect(x + s * 0.11, y + s * 0.6, s * 0.78, s * 0.35, s * 0.14, c),
                "swirl" => { let all = []; for i in 0..15 { let a = i * 0.72; let far = 0.3 - i * 0.017; all.push([x + s * (0.5 + sin(a) * far), y + s * (0.56 + cos(a) * far)]); } tube(all, s * 0.075, c); }
                _ => { oval(x + s * 0.2, y + s * 0.34, s * 0.32, s * 0.24, c); oval(x + s * 0.54, y + s * 0.56, s * 0.3, s * 0.3, c); }
            }
        }
        _ => { if value == "none" { ring(x + s * 0.2, y + s * 0.2, s * 0.6, s * 0.6, s * 0.09, "#b9a9c4"); tube([[x + s * 0.32, y + s * 0.68], [x + s * 0.68, y + s * 0.32]], s * 0.09, "#b9a9c4"); } else { worn_picture(value, x, y, s, ""); } }
    }
}
fn draw_shelf() {
    let known = content("parts");
    rect(0.01, 1.015, 0.98, 0.575, 0.045, paint("shade"));
    let n = this.plan.parts.len();
    let focus = this.plan.parts[this.part];
    for s in this.spots() {
        if s.id.starts_with("part") {
            let p = this.plan.parts[parse_int(s.id.sub_string(4))];
            let on = p == focus;
            rect(s.x, s.y, s.w, s.h, 0.03, if on { paint("button") } else if this.mine[p] != () { "#ffe3c4" } else { "#fffaf6" });
            text(known[p][0], s.x + s.w / 2.0, s.y + if this.mine[p] == () { 0.052 } else { 0.034 }, min(0.042, s.w * 0.3), if on { paint("light") } else { paint("ink") });
            if this.mine[p] != () { sign("check", s.x + s.w / 2.0 - 0.018, s.y + 0.056, 0.036, 0.036, if on { "#ffffff" } else { paint("good") }); }
        }
        if s.id.starts_with("wear") {
            let v = this.options[focus][parse_int(s.id.sub_string(4))];
            let on = this.mine[focus] == v;
            rect(s.x, s.y, s.w, s.h, 0.03, if on { "#ffc6da" } else { paint("panel") });
            if on { frame(s.x, s.y, s.w, s.h, 0.03, 0.008, paint("button")); }
            let named = s.h > 0.2;
            let size = min(s.w * 0.86, s.h - if named { 0.085 } else { 0.022 });
            this.draw_value(focus, v, s.x + (s.w - size) / 2.0, s.y + 0.011 + if named { 0.01 } else { 0.0 }, size);
            if named { text(s.label, s.x + s.w / 2.0, s.y + s.h - 0.038, fits(s.label, s.w - 0.02, 0.042), paint("ink")); }
        }
        if s.id == "peek" { draw_button(s, "", "#7a5cc8", true); draw_eye(s.x + s.w / 2.0, s.y + s.h / 2.0); }
        if s.id == "done" { draw_button(s, "Done", paint("good"), this.to_dress().len() == 0); }
    }
    if this.kept.contains(focus) { let v = this.mine[focus]; rect(0.3, 1.155, 0.4, 0.28, 0.04, paint("panel")); this.draw_value(focus, v, 0.4, 1.165, 0.2); text("Already right", 0.5, 1.4, 0.042, paint("good")); }
}
fn draw_eye(x, y) {
    sign("leaf", x - 0.03, y - 0.05, 0.06, 0.1, "#ffffff", 90);
    plain_oval(x - 0.019, y - 0.019, 0.038, 0.038, "#33243f"); plain_oval(x - 0.004, y - 0.014, 0.013, 0.013, "#ffffff");
}
// Every part, theirs above and yours below, with a check or a cross
fn draw_checks() {
    let n = this.plan.parts.len();
    let known = content("parts");
    let look = this.plan.guests[this.ask].look;
    badge(if this.plan.guests.len() > 1 { ["Left guest", "Right guest"][this.ask] } else { "Guest" }, 0.1, 0.93, 0.31); badge(if demo() { "Copy" } else { "Yours" }, 0.59, 0.93, 0.31);
    rect(0.01, 1.035, 0.98, 0.555, 0.045, paint("shade"));
    let w = min(0.94 / n, 0.24);
    let left = 0.5 - w * n / 2.0;
    let shown = this.checked(this.wait);
    for i in 0..n {
        let p = this.plan.parts[i];
        let x = left + i * w;
        let size = min(w * 0.72, 0.105);
        text(known[p][0], x + w / 2.0, 1.07, min(0.038, w * 0.28), paint("light"));
        rect(x + 0.005, 1.1, w - 0.01, 0.33, 0.025, paint("panel"));
        this.draw_value(p, look[p], x + (w - size) / 2.0, 1.112, size);
        this.draw_value(p, this.mine[p], x + (w - size) / 2.0, 1.313, size);
        if i < shown {
            let ok = this.right[i];
            let g = grow("check" + i + "-" + this.looks) * 0.062;
            plain_oval(x + w / 2.0 - g * 0.72, 1.264 - g * 0.72, g * 1.44, g * 1.44, if ok { paint("good") } else { "#d23c4e" });
            sign(if ok { "check" } else { "cross" }, x + w / 2.0 - g / 2.0, 1.264 - g / 2.0, g, g, "#ffffff");
        }
    }
    if !this.all_checked() { return; }
    let wrong = this.wrong_ones();
    let words = if this.stars == 0 { "Not quite. What's right stays on." } else if wrong == 0 { "A perfect copy!" } else if wrong == 1 { "One part was different." } else { counted(wrong, "part") + " were different." };
    rect(0.08, 0.17, 0.84, if this.stars > 0 { 0.2 } else { 0.1 }, 0.045, paint("shade"));
    text(words, 0.5, 0.222, fits(words, 0.76, 0.052), if wrong == 0 { paint("star") } else { paint("light") });
    if this.stars > 0 { for i in 0..3 { let g = (if i < this.stars { grow("star" + i + "-" + this.tries) } else { 1.0 }) * 0.085; sign("star", 0.5 + (i - 1) * 0.1 - g / 2.0, 0.312 - g / 2.0, g, g, if i < this.stars { paint("star") } else { "#ffffff38" }); } }
    let names = this.end_buttons(); let spots = this.end_spots();
    for i in 0..spots.len() { draw_button(spots[i], names[i][1], if i == 0 { paint("button") } else { paint("off") }, true); }
}

/* ---- A demo ---- */

fn watch_start() { this.trek_away(); }
fn next_press() {
    if this.phase == "show" && this.all_checked() { return if this.wait < this.checks_done() + 2.6 { () } else { #{ act: ["spot", "on"], aim: 0.6, rest: 0.6 } }; }
    if this.phase != "dress" { return (); }
    if this.to_dress().len() == 0 { return #{ act: ["spot", "done"], aim: 0.8 }; }
    // (A look at the shelf before each)
    let p = this.plan.parts[this.part];
    #{ act: ["spot", "wear" + this.options[p].index_of(this.plan.guests[this.ask].look[p])], aim: 0.75, rest: 0.55 }
}
fn checks_done() { 0.9 + this.plan.parts.len() * 0.32 }
