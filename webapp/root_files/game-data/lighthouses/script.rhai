// Lighthouses. A level is how many squares wide it is, and then a letter for each square: `.` water, `*` water where a
// lighthouse goes, `#` a rock, and 0 to 4 a rock that says how many lighthouses are beside it. `rock` has -2 for water, -1
// for a plain rock, or its number. `set` is what the player put on each square: 0 nothing, 1 a lighthouse, and 2 a buoy
// for "none here". `sees` has the squares each one shines on, and `beside` the water beside each.

fn theme() { #{ button: "#ff7a4d", good: "#2f9e55", star: "#ffd23f", path: "#bfe6ff", panel: "#fffffff4", shade: "#0c1838d8" } }
fn journey() { #{ pages: content("seas").map(|s| s.name), each: 10, wild: "Open sea", more: "To the open sea" } }
fn sea_now() { let all = content("seas"); if this.on_map() { all[this.trek.page] } else { let n = this.trek.level; all[if n > trek_last() || n == 0 { this.setup % 4 } else { trek_page(n) }] } }

fn start(puzzle) {
    let game = new_logic();
    game.w = 1; game.h = 1; game.rock = [-2]; game.set = [0]; game.right = [0]; game.sees = [[]]; game.beside = [[]];
    game.begin(1); game.trek.screen = "map"; game.talk = []; game.told = []; game.tell("start");
    game
}

/* ---- The board ---- */

fn set_up(text, way) {
    let w = parse_int(text.sub_string(0, 1)); let h = (text.len() - 1) / w;
    let wide = if way >= 4 { h } else { w }; let high = if way >= 4 { w } else { h };
    this.w = wide; this.h = high;
    let rock = []; rock.pad(w * h, -2); let right = []; right.pad(w * h, 0); let set = []; set.pad(w * h, 0);
    let i = -1;
    for c in text.to_chars() {
        if i >= 0 {
            let at = logic_turned(i % w, i / w, w, h, way); let k = at[1] * wide + at[0];
            switch c { '.' => (), '*' => right[k] = 1, '#' => rock[k] = -1, _ => rock[k] = parse_int("" + c) }
        }
        i += 1;
    }
    let sees = []; let beside = [];
    for i in 0..w * h {
        let far = []; let near = []; let x = i % wide; let y = i / wide;
        for d in [[0, -1], [1, 0], [0, 1], [-1, 0]] {
            let a = x + d[0]; let b = y + d[1]; let first = true;
            while a >= 0 && b >= 0 && a < wide && b < high && rock[b * wide + a] == -2 { if first { near.push(b * wide + a); first = false; } far.push(b * wide + a); a += d[0]; b += d[1]; }
        }
        sees.push(if rock[i] == -2 { far } else { [] }); beside.push(near);
    }
    this.rock = rock; this.right = right; this.set = set; this.sees = sees; this.beside = beside;
}
// How many lighthouses shine on each square
fn light() {
    let lit = []; let set = this.set; lit.pad(set.len(), 0);
    for i in 0..set.len() { if set[i] == 1 { lit[i] += 1; for j in this.sees[i] { lit[j] += 1; } } }
    lit
}
fn has(i) { let n = 0; for j in this.beside[i] { if this.set[j] == 1 { n += 1; } } n }
fn is_done() {
    let lit = this.light();
    for i in 0..lit.len() { let r = this.rock[i]; if r == -2 { if lit[i] == 0 { return false; } } else if r >= 0 && this.has(i) != r { return false; } }
    true
}

fn take_back(step) { for s in step { this.set[s[0]] = s[1]; } }
fn put(list) { let step = []; for s in list { step.push([s[0], this.set[s[0]]]); this.set[s[0]] = s[1]; } this.past.push(step); }
// A tap goes from nothing to a lighthouse, to a buoy, and back. Where light falls already, there's only the buoy
fn turn(i) {
    if this.rock[i] != -2 { return false; }
    let was = this.set[i]; let lit = this.light();
    let to = switch was { 0 => if lit[i] > 0 { 2 } else { 1 }, 1 => 2, _ => 0 };
    this.put([[i, to]]);
    if was == 0 && to == 2 { this.logic_say("A lighthouse here would shine on another one, so it's a buoy: none here."); }
    sound(["back", "lamp", "buoy"][to]);
    if to == 1 { this.cheer(i); }
    this.logic_after();
    true
}
fn buoy(i) {
    if this.rock[i] != -2 { return false; }
    this.put([[i, if this.set[i] == 2 { 0 } else { 2 }]]); sound("buoy"); this.logic_after();
    true
}
fn cheer(i) { this.look_at_it(); let p = on_screen(i % this.w + 0.5, 0.9, i / this.w + 0.5); if p != () { burst(p.x, p.y, "star", 12); } }

/* ---- Hints: the easiest step there is, and why ---- */

fn find_step() {
    let set = this.set; let right = this.right; let rock = this.rock; let all = set.len();
    for i in 0..all {
        if set[i] == 1 && right[i] == 0 { return #{ why: "mistake", says: "This lighthouse can't stand here, or the rest won't work out. Take it down?", set: [[i, 0]], look: [] }; }
        if set[i] == 2 && right[i] == 1 { return #{ why: "mistake", says: "This buoy is on a square that needs a lighthouse after all. Take it away?", set: [[i, 0]], look: [] }; }
    }
    let lit = this.light(); let can = []; let need = [];
    for i in 0..all { can.push(rock[i] == -2 && set[i] == 0 && lit[i] == 0); need.push(if rock[i] < 0 { -1 } else { rock[i] - this.has(i) }); }
    // A rock has all it wants, or wants all there's room for
    for i in 0..all {
        if need[i] < 0 { continue; }
        let room = this.beside[i].filter(|j| can[j]); let n = room.len();
        if n == 0 { continue; }
        if need[i] == 0 { return #{ why: "full", says: if rock[i] == 0 { "This rock wants no lighthouses, so there's none beside it." } else { "This " + rock[i] + " has all its lighthouses, so there are no more beside it." }, set: room.map(|j| [j, 2]), look: [i] }; }
        if need[i] == n { return #{ why: "room", says: "This " + rock[i] + " still wants " + need[i] + ", and that's just how many dark squares are left beside it.", set: room.map(|j| [j, 1]), look: [i] }; }
    }
    // One square is all that can still light a dark one
    let dark = [];
    for i in 0..all {
        if rock[i] != -2 || lit[i] > 0 { continue; }
        let from = this.sees[i].filter(|j| can[j]); if can[i] { from.insert(0, i); }
        if from.len() == 1 { return #{ why: "only", says: if from[0] == i { "No other square can light this one, so its lighthouse stands right here." } else { "The ringed square is dark, and only a lighthouse here can still light it." }, set: [[from[0], 1]], look: [i] }; }
        dark.push([i, from]);
    }
    // A lighthouse here would light squares a rock needs
    for i in 0..all {
        if need[i] < 1 { continue; }
        let room = this.beside[i].filter(|j| can[j]);
        for x in 0..all {
            if !can[x] { continue; }
            let left = 0; let sees = this.sees[x];
            for j in room { if j == x || !sees.contains(j) { left += 1; } }
            if left < need[i] { return #{ why: "short", says: "This " + rock[i] + " still wants " + need[i] + ". A lighthouse here would light the squares it needs, so there's none here.", set: [[x, 2]], look: [i] }; }
        }
    }
    // With a lighthouse here, a dark square could never be lit
    for d in dark {
        for x in 0..all {
            if !can[x] || x == d[0] { continue; }
            let sees = this.sees[x]; if sees.contains(d[0]) { continue; }
            let none = true; for j in d[1] { if j != x && !sees.contains(j) { none = false; break; } }
            if none { return #{ why: "never", says: "A lighthouse here would light every square that could still light the ringed one. So there's none here.", set: [[x, 2]], look: [d[0]] }; }
        }
    }
    ()
}
fn do_step(tip) { this.put(tip.set); sound(if tip.set[0][1] == 1 { "lamp" } else { "buoy" }); if tip.set[0][1] == 1 { this.cheer(tip.set[0][0]); } this.logic_after(); }

fn words_now() {
    let n = this.trek.level;
    if this.past.len() == 0 && n > 0 && n < 5 { return content("first")[n - 1]; }
    let lit = this.light(); let dark = 0; let over = false;
    for i in 0..lit.len() { if this.rock[i] == -2 && lit[i] == 0 { dark += 1; } if this.rock[i] >= 0 && this.has(i) > this.rock[i] { over = true; } }
    if over { "A rock has more lighthouses beside it than it wants." } else if dark == 0 { "All is lit, but a rock still wants another lighthouse." } else { counted(dark, "square") + (if dark == 1 { " is" } else { " are" }) + " still dark." }
}
fn host_joy() { "Every wave is aglow. Good night!" }

/* ---- What the player does ---- */

fn more_spots() { [] }
fn other_spot(id) { false }
fn square_at(x, y) {
    this.look_at_it(); let at = on_ground(x, y, 0.05); if at == () { return -1; }
    let c = at.x.floor().to_int(); let r = at.z.floor().to_int();
    if c < 0 || r < 0 || c >= this.w || r >= this.h { -1 } else { r * this.w + c }
}
fn on_press(x, y) {
    if this.trek.screen != "play" || this.talking() || this.won > 0 { return false; }
    let i = this.square_at(x, y); if i < 0 { return false; }
    this.pick = -1; this.turn(i)
}
fn board_key(key) {
    let way = key_way(key); let act = key == " " || key == "Enter";
    if way < 0 && !act && key != "x" && key != "Backspace" { return false; }
    if this.pick < 0 { this.pick = this.h / 2 * this.w + this.w / 2; if !act && way < 0 { return true; } if act { return true; } return true; }
    if way < 0 { return if act { this.turn(this.pick) } else { this.buoy(this.pick) }; }
    let x = (this.pick % this.w + [0, 1, 0, -1][way] + this.w) % this.w; let y = (this.pick / this.w + [-1, 0, 1, 0][way] + this.h) % this.h;
    this.pick = y * this.w + x; sound("tap");
    true
}
fn status() {
    if this.trek.screen != "play" { return ""; }
    let words = this.trek_name(); if this.pick < 0 { return words; }
    let i = this.pick; let r = this.rock[i]; let lit = this.light();
    words + ". Row " + (i / this.w + 1) + ", column " + (i % this.w + 1) + ": " + if r == -1 { "a rock" } else if r >= 0 { "a rock that wants " + r + " and has " + this.has(i) } else { ["water", "a lighthouse", "a buoy"][this.set[i]] + if lit[i] > 0 { ", lit" } else { ", dark" } }
}
fn share() { let n = this.trek.reached - 1; if n < 1 { "" } else { "Lighthouses: lit " + n + if n == 1 { " bay" } else { " bays" } + ", " + counted(this.trek_total(), "star") } }

/* ---- What a demo does ---- */
fn watch_start() { this.trek_away(); }
fn next_press() { this.logic_demo() }
fn step_press(tip) {
    if tip.set.len() != 1 || tip.set[0][1] != 1 { return (); }
    let i = tip.set[0][0]; this.look_at_it();
    let p = on_screen(i % this.w + 0.5, 0.05, i / this.w + 0.5);
    ["press", p.x, p.y]
}

/* ---- Drawing ---- */

fn look_at_it() {
    let w = this.w; let h = this.h; let far = max((w + 0.7) * 1.8, (h + 0.4) * 1.55) + 0.4;
    camera_in(0, 0.296, [w / 2.0, far * 0.93, h / 2.0 + far * 0.4], [w / 2.0, 0.0, h / 2.0 - 0.2], 33.0);
}

fn draw() {
    let sea = this.sea_now();
    sky(sea.sky, sea.sky); sunlight(-0.45, 0.85, 0.3, 0.75);
    if this.on_map() {
        camera(0, 9, 11, 0, 0, 0.6, 34);
        let name = "bay" + this.trek.page;
        if model(name) {
            solid_block(#{ x: 0, y: -0.7, z: 0, w: 50, h: 1, d: 50, color: sea.water, look: "water" });
            for i in 0..26 { let a = i * 0.2417; let r = 4.0 + luck(i) * 2.4; put_rock(sin(a) * r * 0.86, 0.0, cos(a) * r - 0.6, 0.9 + luck(i + 3), 0.6 + luck(i + 7) * 1.3, 0.9 + luck(i + 5), sea.rock, i * 37); }
            end_model();
        }
        solid_model(name, #{ x: 0, y: 0, z: 0 });
        make_tower();
        for i in 0..3 { let x = [-2.7, 2.75, -2.3][i]; let z = [-3.3, -1.2, 2.6][i]; solid_model("tower", #{ x: x, y: -0.1, z: z, size: 1.5 }); solid_goo(#{ name: "keeper" + i, x: x, y: 1.2, z: z, size: 0.7, color: "lamp", glow: 0.8 }); }
        this.draw_trek(); this.draw_talk(); return;
    }
    this.look_at_it();
    this.draw_sea(sea);
    this.draw_board(sea);
    this.draw_numbers();
    this.draw_logic_top("host");
    this.draw_logic_bottom();
}
fn make_tower() {
    if model("tower") {
        solid_can(#{ x: 0, y: 0.05, z: 0, w: 0.78, h: 0.14, round: 0.05, color: "#8fa3c4" });
        solid_can(#{ x: 0, y: 0.25, z: 0, w: 0.52, h: 0.3, top: 0.9, color: "#ffffff" });
        solid_can(#{ x: 0, y: 0.48, z: 0, w: 0.47, h: 0.18, top: 0.93, color: "#e8384f" });
        solid_can(#{ x: 0, y: 0.65, z: 0, w: 0.435, h: 0.18, top: 0.93, color: "#ffffff" });
        solid_can(#{ x: 0, y: 0.77, z: 0, w: 0.6, h: 0.07, round: 0.03, color: "#e8384f" });
        end_model();
    }
}
// The sea, the floor of dark glass, and the rocks, none of which ever change
fn draw_sea(sea) {
    let w = this.w; let h = this.h; let name = "sea" + this.setup;
    if model(name) {
        solid_block(#{ x: w / 2.0, y: -0.86, z: h / 2.0, w: 60, h: 1, d: 60, color: sea.water, look: "water" });
        solid_block(#{ x: w / 2.0, y: -0.24, z: h / 2.0, w: w + 0.34, h: 0.3, d: h + 0.34, round: 0.14, color: sea.edge });
        for i in 0..w * h {
            let x = i % w + 0.5; let z = i / w + 0.5;
            if this.rock[i] == -2 { continue; }
            put_rock(x, 0.12, z, 0.94, 0.62, 0.94, sea.rock, luck(i + this.setup) * 14.0 - 7.0);
            if this.rock[i] < 0 { put_rock(x + 0.05, 0.48, z - 0.05, 0.6, 0.4, 0.56, sea.rock, luck(i * 3) * 80.0); }
        }
        for i in 0..26 {
            let a = i * 0.2417; let x = w / 2.0 + sin(a) * (w * 0.5 + 1.3 + luck(i) * 2.4); let z = h / 2.0 - cos(a) * (h * 0.5 + 1.6 + luck(i + 8) * 3.0);
            if abs(x - w / 2.0) < w * 0.5 + 0.6 && abs(z - h / 2.0) < h * 0.5 + 0.8 { continue; }
            put_rock(x, -0.3, z, 0.6 + luck(i + 3) * 0.8, 0.4 + luck(i + 5) * 0.9, 0.6 + luck(i + 7) * 0.8, sea.rock, i * 41);
        }
        end_model();
    }
    solid_model(name, #{ x: 0, y: 0, z: 0 });
}
fn draw_board(sea) {
    let w = this.w; let lit = this.light(); let tip = this.tip; let won = this.won > 0;
    make_tower();
    // Dark water lies low. Where light falls it's warm, bright, and a little higher, with a glint
    for i in 0..lit.len() {
        if this.rock[i] != -2 { continue; }
        let x = i % w + 0.5; let z = i / w + 0.5; let on = glide("lit" + this.setup + "-" + i, if lit[i] > 0 { 1.0 } else { 0.0 });
        let bob = if won { wave(1.6, (x + z) * 0.6) * 0.05 } else { 0.0 };
        solid_block(#{ x: x, y: -0.06 + on * 0.05 + bob, z: z, w: 0.92, h: 0.16, d: 0.92, round: 0.07, color: mix(sea.dark, mix(sea.lit, "#f08a1c", 0.1 + luck(i * 5 + 2) * 0.28), on), look: if on > 0.5 { "plain" } else { "water" } });
        if on > 0.5 && this.set[i] == 0 { let s = 0.07 + wave(0.7, i * 1.7) * 0.025; solid_ball(#{ x: x + (luck(i) - 0.5) * 0.4, y: 0.09 + bob, z: z + (luck(i + 5) - 0.5) * 0.4, w: s * 2.4, h: 0.03, d: s, color: "#ffffff", look: "glow" }); }
        if this.set[i] == 1 {
            let g = grow("tower" + this.setup + "-" + i);
            solid_model("tower", #{ x: x, y: bob, z: z, size: max(g, 0.05) });
            solid_goo(#{ name: "lamp" + this.setup + "-" + i, x: x, y: 0.79 * g + bob, z: z, size: 0.5 * max(g, 0.05), color: "lamp", glow: 0.9, mood: if won { "joy" } else if tip != () && tip.why == "mistake" && tip.set[0][0] == i { "worried" } else { "happy" } });
        } else if this.set[i] == 2 {
            solid_can(#{ x: x, y: 0.09 + bob, z: z, w: 0.42, h: 0.12, round: 0.05, color: "#ffffff" });
            solid_can(#{ x: x, y: 0.2 + bob, z: z, w: 0.26, h: 0.24, top: 0.35, color: "#e8384f" });
        }
    }
    // Beams, from each lighthouse to the rocks around it
    for i in 0..lit.len() {
        if this.set[i] != 1 { continue; }
        let x = i % w; let z = i / w; let left = x; let right = x; let top = z; let low = z;
        for j in this.sees[i] { left = min(left, j % w); right = max(right, j % w); top = min(top, j / w); low = max(low, j / w); }
        let g = grow("beam" + this.setup + "-" + i); let soft = fade("beam", 0.34 + wave(0.6, i) * 0.06);
        if right > left { solid_block(#{ x: x + 0.5 + ((left + right) / 2.0 - x) * g, y: 0.13, z: z + 0.5, w: (right - left + 0.9) * g, h: 0.03, d: 0.2, round: 0.014, color: soft, look: "glow" }); }
        if low > top { solid_block(#{ x: x + 0.5, y: 0.13, z: z + 0.5 + ((top + low) / 2.0 - z) * g, w: 0.2, h: 0.03, d: (low - top + 0.9) * g, round: 0.014, color: soft, look: "glow" }); }
    }
    if tip != () { for i in tip.look { this.ring_square(i, "#ffffff", 0.0); } for s in tip.set { this.ring_square(s[0], "star", 0.05); } }
    if this.pick >= 0 { this.ring_square(this.pick, "star", 0.02); }
}
fn ring_square(i, color, up) {
    let x = i % this.w + 0.5; let z = i / this.w + 0.5; let s = 0.47 + wave(1.6, 0) * 0.02; let y = (if this.rock[i] == -2 { 0.12 } else { 0.46 }) + up;
    for d in [[0, -1], [1, 0], [0, 1], [-1, 0]] { solid_block(#{ x: x + d[0] * s, y: y, z: z + d[1] * s, w: if d[0] == 0 { s * 2.0 + 0.08 } else { 0.08 }, h: 0.08, d: if d[1] == 0 { s * 2.0 + 0.08 } else { 0.08 }, round: 0.03, color: color, look: "glow" }); }
}
// Numbers lie on their rocks: with a check once they have what they want, and a cross when it's too many
fn draw_numbers() {
    let size = 0.6 / max(this.w, this.h * 0.86);
    for i in 0..this.rock.len() {
        let r = this.rock[i]; if r < 0 { continue; }
        let p = on_screen(i % this.w + 0.5, 0.46, i / this.w + 0.52); if p == () { continue; }
        let n = this.has(i); let s = size * 1.12;
        plain_oval(p.x - s / 2.0, p.y - s / 2.0, s, s, if n == r { "good" } else if n > r { "bad" } else { "#0c1838" });
        text("" + r, p.x, p.y + s * 0.03, s * 0.86, "light");
        if n >= r && (n > r || r > 0) { let k = s * 0.5 * grow("mark" + this.setup + "-" + i + (n > r)); let x = p.x + s * 0.46; let y = p.y - s * 0.4; plain_oval(x - k / 2.0, y - k / 2.0, k, k, "light"); plain_sign(if n == r { "check" } else { "cross" }, x - k * 0.34, y - k * 0.34, k * 0.68, k * 0.68, if n == r { "good" } else { "bad" }); }
    }
}
/* ---- Levels, the clock, hints, and the end are the shared logic boards' (logic_ and draw_logic_) ---- */

fn make(plan) { logic_board(plan) }
fn begin(n) { this.logic_begin(n) }
fn on_frame(seconds) { this.logic_frame(seconds) }
// On a phone held sideways: the bay, and beside it the name, the words, and the buttons
fn sideways() { this.logic_sideways([0.0, 0.296, 1.0, 1.03], []) }
fn spots() { this.logic_spots([]) }
fn on_spot(id) { this.logic_spot(id) }
fn on_key(key) { this.logic_key(key) }
fn finished() { false }
