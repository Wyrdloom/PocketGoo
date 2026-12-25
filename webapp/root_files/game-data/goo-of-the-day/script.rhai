// Goo of the Day. Each day a goo knocks with one small challenge, the same for everybody. There are 14 kinds (`kinds` in
// content), each in the spirit of one of the site's games. A week has seven of them and the next week the other seven, so
// no kind comes twice in eight days. Saturdays and Sundays are a little harder.
//
// `screen` is home, play, end, or list (what to practice), and `mode` today, late (a day that was missed), or more
// (practice). `c` is the challenge being played, made by make_level: number 1 + 2 * kind + (1 when it's hard), with the day
// as its seed. Each kind has its own part below: make_, tap_, frame_, help_, and draw_. `album` has each day that was played,
// as [day, stars, seconds], in order. Days can be caught up on for a week, and the streak counts those too.

fn theme() { #{ button: "#2f7de0", good: "#24965a", star: "#ffc83d", shade: "#1a1540d8", panel: "#fffdf8" } }
fn kind(i) { content("kinds")[i] }

fn start(puzzle) {
    let game = #{
        v: 1, screen: "home", mode: "more", day: 0, kind: 0, hard: false, c: #{}, turn: 0, album: [], done: [], tries: [],
        helps: 0, slips: 0, time: 0.0, moved: false, won: 0.0, stars: 0, says: "", says_time: 0.0, clock: 0.0, holding: false,
        told: [], talk: [], said: 0, quiet: 0.0
    };
    for i in 0..content("kinds").len() { game.done.push(0); game.tries.push(0); }
    game.tell("start");
    game
}

/* ---- Days ---- */

fn weekday(day) { (day + 3) % 7 }
fn is_hard(day) { weekday(day) > 4 }
// Seven kinds for one week, in an order of their own
fn kind_of(day) {
    let week = (day + 3) / 7;
    let half = if week % 2 == 0 { [0, 1, 2, 3, 4, 5, 6] } else { [7, 8, 9, 10, 11, 12, 13] };
    let luck = (week * 7919 + 104729) % 1000003;
    for i in 0..6 {
        luck = (luck * 48271 + 11) % 2147483647;
        let j = 6 - i; let k = (luck / 97) % (j + 1);
        let was = half[j]; half[j] = half[k]; half[k] = was;
    }
    half[weekday(day)]
}
// Who knocks that day. On Sundays it's the King, who only happened to be passing by
fn goo_of(day) {
    if weekday(day) == 6 { return #{ name: "The King of Gloom", color: "king", wears: [["crown", "cape"], ["crown", "scarf"], ["crown", "flower"], ["crown", "moustache"]][(day / 7) % 4], marks: "", eyes: "round" }; }
    let names = content("names"); let wears = content("wears"); let colors = content("goos");
    let n = day * 31 + 7;
    #{ name: names[(day * 17) % names.len()], color: colors[(day * 5 + day / 7) % colors.len()], wears: wears[(day * 11) % wears.len()], marks: ["", "spots", "", "belly", "", "stripes", "freckles", ""][(luck(n) * 8.0).to_int() % 8], eyes: if luck(n + 1) > 0.86 { "one" } else { "round" } }
}
fn went(day) { for a in this.album { if a[0] == day { return a; } } () }
fn keep(day, stars, seconds) {
    if this.went(day) != () { return; }
    let at = this.album.len();
    while at > 0 && this.album[at - 1][0] > day { at -= 1; }
    this.album.insert(at, [day, stars, seconds]);
    if this.album.len() > 800 { this.album.remove(0); }
}
// Days in a row up to today. One missed day is forgiven, and a day that was caught up on counts like any other
fn streak_now() {
    let n = 0; let gap = 0; let day = today();
    if this.went(day) == () { day -= 1; }
    for i in 0..800 { if this.went(day - i) != () { n += 1; gap = 0; } else { gap += 1; if gap > 1 { break; } } }
    n
}
// How many of the days of a week were played, by the day it began
fn week_count(monday) { let n = 0; for i in 0..7 { if this.went(monday + i) != () { n += 1; } } n }

/* ---- Opening and ending a challenge ---- */

fn open(mode, day, kind, hard, seed) {
    this.mode = mode; this.day = day; this.kind = kind; this.hard = hard;
    this.turn += 1; this.helps = 0; this.slips = 0; this.time = 0.0; this.moved = false; this.won = 0.0; this.says = ""; this.says_time = 0.0; this.holding = false;
    this.c = make_level(1 + kind * 2 + if hard { 1 } else { 0 }, seed);
    this.screen = "play";
    if mode != "more" && weekday(day) == 6 { this.tell("king"); }
}
fn open_day(day) { this.open(if day == today() { "today" } else { "late" }, day, kind_of(day), is_hard(day), day); }
// Each practice of a kind is another one, and they get harder after the first two
fn open_more(kind) { this.tries[kind] += 1; this.open("more", 0, kind, this.done[kind] >= 2, 1000000 + kind * 10007 + this.tries[kind]); }

fn win() {
    if this.won > 0.0 { return; }
    this.won = 1.3; this.holding = false;
    let cost = this.helps + this.slips / 2;
    this.stars = if cost == 0 { 3 } else if cost < 3 { 2 } else { 1 };
    sound("win");
    fireworks(["star", "hero", "good", "pink"], 0.55);
}
fn finish() {
    this.screen = "end"; this.won = 0.0;
    this.done[this.kind] += 1;
    if this.mode != "more" {
        this.keep(this.day, this.stars, this.time.to_int());
        if this.week_count(this.day - weekday(this.day)) == 7 { this.tell("week"); }
    }
}
fn slip(words) { this.slips += 1; this.say(words); sound("no"); }
fn say(words) { this.says = words; this.says_time = 2.4; }
fn visitor() { if this.mode == "more" { #{ name: "Latch", color: "latch", wears: ["bow_tie"], marks: "", eyes: "round" } } else { goo_of(this.day) } }

/* ---- Levels, made from the number and the seed ---- */

fn make(plan) {
    let n = plan.number - 1; let hard = n % 2 == 1;
    let c = switch n / 2 {
        0 => make_shadow(hard), 1 => make_crate(hard), 2 => make_word(hard), 3 => make_pipes(hard), 4 => make_stack(hard), 5 => make_odd(hard), 6 => make_path(hard),
        7 => make_hats(hard), 8 => make_pour(hard), 9 => make_echo(hard), 10 => make_bridge(hard), 11 => make_picture(hard), 12 => make_count(hard), _ => make_bank(hard)
    };
    c
}
fn ways() { [[-1, 0], [0, 1], [1, 0], [0, -1]] }
fn within(r, c, rows, cols) { r >= 0 && c >= 0 && r < rows && c < cols }

/* ---- 0. A shadow to match (Shadow Goo) ---- */

fn make_shadow(hard) {
    let from = (70 + random(220)) * 1.0;
    #{ thing: random(content("things").len()), turn: from, tilt: if hard { (if random(2) == 0 { -1 } else { 1 }) * (28.0 + random(14)) } else { 0.0 }, two: hard, near: 0.0, held: 0.0, key: "", grab: () }
}
fn thing_model(i) {
    let name = "thing" + i;
    if model(name) {
        for p in content("things")[i].parts {
            let s = #{ x: p[1], y: p[2], z: p[3], w: p[4], h: p[5], d: p[6], color: p[7] };
            if p.len() > 8 { s.roll = p[8]; }
            if p.len() > 9 { s.top = p[9]; }
            switch p[0] { "ball" => solid_ball(s), "can" => solid_can(s), _ => { s.round = 0.05; solid_block(s); } }
        }
        end_model();
    }
    name
}
fn cast_shadow() {
    let c = this.c;
    let m = thing_model(c.thing);
    shade("goal" + c.thing, [#{ model: m, z: 2.2 }], #{ wide: 3.6, blur: 0.05 });
    // (Only worked out again when it was turned)
    shade("now", [#{ model: m, z: 2.2, turn: c.turn, tilt: c.tilt }], #{ wide: 3.6, blur: 0.05 });
}
fn shadow_look() { this.cast_shadow(); alike("now", "goal" + this.c.thing, 0.05) }
fn turn_thing(right, down) {
    this.c.turn = (this.c.turn + right + 720.0) % 360.0;
    if this.c.two { this.c.tilt = limit(this.c.tilt + down, -60.0, 60.0); }
    this.c.near = this.shadow_look();
}
fn frame_shadow(seconds) {
    let dx = 0.0; let dy = 0.0;
    if held("ArrowLeft") { dx -= 1.0; } if held("ArrowRight") { dx += 1.0; }
    if held("ArrowUp") { dy -= 1.0; } if held("ArrowDown") { dy += 1.0; }
    if dx != 0.0 || (dy != 0.0 && this.c.two) { this.turn_thing(dx * 75.0 * seconds, dy * 60.0 * seconds); }
    // (A moment at the right place is enough, with a finger still down or not)
    if this.moved && this.shadow_fits() { this.c.held += seconds; if this.c.held > 0.35 { this.c.turn = 0.0; this.c.tilt = 0.0; this.c.near = 1.0; this.win(); } } else { this.c.held = 0.0; }
}
// Very much alike, or turned to within a few degrees, where some thin things still look a little different
fn shadow_fits() { this.c.near > 0.91 || (min(this.c.turn, 360.0 - this.c.turn) < 4.0 && abs(this.c.tilt) < 5.0) }
fn help_shadow() {
    let t = this.c.turn; let to = if t > 180.0 { t - 360.0 } else { t };
    this.turn_thing(-to * 0.6, -this.c.tilt * 0.6);
    this.say("That way! A bit more.");
}
fn draw_shadow() {
    sky("#2a2360", "#e88a6a"); sunlight(-0.3, 0.5, 0.8, 0.38);
    if model("wall") {
        solid_block(#{ x: 0, y: 2.6, z: -0.25, w: 9.4, h: 7.2, d: 0.5, round: 0.05, color: "#f4e6d0" });
        for x in [-4.9, 4.9] { solid_block(#{ x: x, y: 2.6, z: 0, w: 0.9, h: 7.4, d: 1.2, round: 0.08, color: "#a9785f", look: "stone" }); }
        solid_block(#{ x: 0, y: -1.45, z: 4, w: 40, h: 1, d: 9.4, color: "#4f9a50", look: "grass" });
        solid_block(#{ x: 0, y: -0.9, z: 0.3, w: 9.4, h: 0.3, d: 0.7, round: 0.05, color: "#a9785f", look: "stone" });
        for i in 0..14 { let x = -5.4 + i * 0.83; solid_ball(#{ x: x, y: -0.72, z: 0.75 + luck(i) * 0.3, size: 0.22 + luck(i + 4) * 0.12, color: ["#ff9fc4", "#ffd35f", "#ffffff"][i % 3] }); }
        end_model();
    }
    solid_model("wall", #{ x: 0, y: 0, z: 0 });
    let c = this.c;
    this.look();
    this.cast_shadow();
    beam(#{ shade: "now", x: 0, y: 2.95, z: 0, reach: 2.5, color: "#ffe2b0", soft: 0.05, ink: "#3a2a5a", outline: "goal" + c.thing, line: "#ff5f8f", thick: 0.05 });
    solid_can(#{ x: 0, y: -0.82, z: 2.9, w: 2.0, h: 0.3, round: 0.1, color: "#6d5bd0" });
    solid_can(#{ x: 0, y: -0.66, z: 2.9, w: 1.75, h: 0.1, round: 0.04, color: "star" });
    solid_model(thing_model(c.thing), #{ x: 0, y: 0.12, z: 2.9, turn: c.turn, tilt: c.tilt, size: 0.6 });
    bar(limit((c.near - 0.35) / 0.58, 0.0, 1.0), 0.17, 1.375, 0.46, 0.05, if this.shadow_fits() { "good" } else { "star" });
    sign("heart", 0.085, 1.365, 0.07, 0.07, "bad");
}

/* ---- 1. Crates to push home (Goo Pusher) ---- */

fn make_crate(hard) {
    let s = if hard { 8 } else { 7 };
    let cells = [];
    for r in 0..s { let row = []; for c in 0..s { row.push(if r == 0 || c == 0 || r == s - 1 || c == s - 1 { "#" } else { "." }); } cells.push(row); }
    for i in 0..(if hard { 6 } else { 4 }) { cells[1 + random(s - 2)][1 + random(s - 2)] = "#"; }
    let first = [s / 2, s / 2]; cells[first[0]][first[1]] = ".";
    // What can't be reached is wall
    let seen = [first]; let i = 0; let kept = table(s, s, "#"); kept[first[0]][first[1]] = ".";
    while i < seen.len() { let at = seen[i]; i += 1; for d in ways() { let r = at[0] + d[0]; let c = at[1] + d[1]; if cells[r][c] == "." && kept[r][c] == "#" { kept[r][c] = "."; seen.push([r, c]); } } }
    if seen.len() < s * 2 + 2 { return (); }
    let crates = [];
    for i in 0..30 {
        if crates.len() == 2 { break; }
        let at = seen[random(seen.len())]; let r = at[0]; let c = at[1];
        if (kept[r - 1][c] == "#" || kept[r + 1][c] == "#") && (kept[r][c - 1] == "#" || kept[r][c + 1] == "#") { continue; }
        if crates.some(|k| k[0] == r && k[1] == c) { continue; }
        crates.push([r, c, "plain"]);
    }
    if crates.len() < 2 { return (); }
    let you = ();
    for i in 0..20 { let at = seen[random(seen.len())]; if !crates.some(|k| k[0] == at[0] && k[1] == at[1]) { you = at; break; } }
    if you == () { return (); }
    let rows = as_text(kept);
    let got = hard_marks(rows, crates, you, if hard { 13 } else { 7 }, 2500);
    if got == () || got.pushes < if hard { 9 } else { 4 } { return (); }
    for at in got.marks { kept[at[0]][at[1]] = "x"; }
    #{ rows: as_text(kept), crates: crates, first: crates, you: you, from: you, face: 0.0, past: [], walk: [], pace: 0.0, least: got.pushes, grab: () }
}
fn letter(r, c) { if within(r, c, this.c.rows.len(), this.c.rows.len()) { this.c.rows[r].sub_string(c, 1) } else { "#" } }
fn crate_at(r, c) { for i in 0..this.c.crates.len() { if this.c.crates[i][0] == r && this.c.crates[i][1] == c { return i; } } -1 }
fn step_crate(way) {
    let d = ways()[way]; let r = this.c.you[0] + d[0]; let c = this.c.you[1] + d[1];
    this.c.face = [180.0, 90.0, 0.0, -90.0][way];
    if this.letter(r, c) == "#" { sound("bump"); return true; }
    if this.crate_at(r, c) >= 0 {
        let got = push_crate(this.c.rows, this.c.crates, [r, c], way);
        if got == () { sound("bump"); return true; }
        this.c.past.push([this.c.crates, this.c.you]);
        this.c.crates = got.crates;
        sound("push");
        if this.letter(r + d[0], c + d[1]) == "x" { sound("good"); this.burst_at(r + d[0], c + d[1], this.c.rows.len(), "star"); }
        if crates_home(this.c.rows, this.c.crates) { this.c.you = [r, c]; this.win(); return true; }
    } else { sound("step"); }
    this.c.you = [r, c];
    true
}
fn grid_x(c, cols) { c - (cols - 1) / 2.0 }
fn burst_at(r, c, size, color) { this.look(); let p = on_screen(grid_x(c, size), 0.5, grid_x(r, size)); if p != () { burst(p.x, p.y, color, 14); } }
fn tap_crate(r, c) {
    let you = this.c.you;
    for w in 0..4 { let d = ways()[w]; if you[0] + d[0] == r && you[1] + d[1] == c { return this.step_crate(w); } }
    if this.letter(r, c) == "#" || this.crate_at(r, c) >= 0 { return false; }
    let rows = []; for i in 0..this.c.rows.len() { let line = ""; for j in 0..this.c.rows.len() { line += if this.letter(i, j) == "#" || this.crate_at(i, j) >= 0 { "#" } else { "." }; } rows.push(line); }
    let way = route(rows, you, [r, c]);
    if way.len() == 0 { sound("bump"); return true; }
    this.c.walk = way; this.c.pace = 0.1;
    true
}
fn frame_crate(seconds) {
    if this.c.walk.len() == 0 { return; }
    this.c.pace += seconds;
    if this.c.pace < 0.09 { return; }
    this.c.pace = 0.0;
    let to = this.c.walk.remove(0);
    for w in 0..4 { let d = ways()[w]; if this.c.you[0] + d[0] == to[0] && this.c.you[1] + d[1] == to[1] { this.step_crate(w); } }
}
fn help_crate() {
    this.c.walk = [];
    for i in 0..60 {
        let way = crates_way(this.c.rows, this.c.crates, this.c.you, 20000);
        if way == "never" && this.c.past.len() > 0 { let was = this.c.past.pop(); this.c.crates = was[0]; this.c.you = was[1]; this.say("Let's go back a little."); continue; }
        if way == "looking" || way == "unsure" || way == "never" { this.start_over(); return; }
        let p = way[0]; let d = ways()[p[2]];
        // (It stands behind the crate, ready to push)
        this.c.you = [p[0] - d[0], p[1] - d[1]]; this.c.face = [180.0, 90.0, 0.0, -90.0][p[2]];
        if this.says_time < 2.3 { this.say("Push from here!"); }
        return;
    }
}
fn draw_crate() {
    let c = this.c; let size = c.rows.len(); let t = this.tiles();
    if model("crates", this.turn) {
        for r in 0..size { for k in 0..size {
            let x = grid_x(k, size); let z = grid_x(r, size); let l = this.letter(r, k);
            if l == "#" { let h = 0.6 + luck(r * 7 + k + this.turn) * 0.16; solid_block(#{ x: x, y: h / 2.0 - 0.02, z: z, w: 0.98, h: h, d: 0.98, round: 0.2, color: t.wall[(r + k) % 2], look: t.wall_look });
                if luck(r * 5 + k * 3 + this.turn) > 0.7 { solid_ball(#{ x: x, y: h + 0.03, z: z, size: 0.24, color: ["#ff9fc4", "#ffffff", "#ffd35f"][(r + k) % 3] }); } }
            else {
                solid_block(#{ x: x, y: 0.02, z: z, w: 0.96, h: 0.16, d: 0.96, round: 0.05, color: t.tile[(r + k) % 2] });
                if l == "x" { solid_can(#{ x: x, y: 0.12, z: z, w: 0.86, h: 0.08, round: 0.03, color: "star", look: "glow" }); solid_can(#{ x: x, y: 0.15, z: z, w: 0.62, h: 0.08, round: 0.03, color: "#ff7fae" }); }
            }
        } }
        end_model();
    }
    solid_model("crates", #{ x: 0, y: 0, z: 0 });
    crate_shape();
    for i in 0..c.crates.len() {
        let k = c.crates[i]; let home = this.letter(k[0], k[1]) == "x";
        solid_shape("crate", #{ name: "crate" + this.turn + "-" + i, x: glide("cx" + i, grid_x(k[1], size)), y: if home { 0.17 } else { 0.1 }, z: glide("cz" + i, grid_x(k[0], size)), size: 1, loose: 0.5, mood: if this.won > 0.0 { "joy" } else if home { "asleep" } else { "sleepy" } });
    }
    solid_goo(#{ name: "you", x: glide("yx", grid_x(c.you[1], size)), y: 0.1, z: glide("yz", grid_x(c.you[0], size)), size: 0.78, color: "hero", turn: glide("yt", c.face), mood: if this.won > 0.0 { "joy" } else { "happy" } });
}
fn crate_shape() {
    if new_shape("crate", 1) { shape("crate", 1, #{ fine: 26, face: #{ y: 0.42, z: 0.41, size: 0.52 }, parts: [
        #{ form: "block", y: 0.4, w: 0.8, h: 0.76, d: 0.8, round: 0.14, color: "#ffa14f" },
        #{ form: "block", y: 0.1, w: 0.86, h: 0.13, d: 0.86, round: 0.05, color: "#ffd08a" }, #{ form: "block", y: 0.72, w: 0.86, h: 0.13, d: 0.86, round: 0.05, color: "#ffd08a" }] }); }
}

/* ---- 2. A five-letter word (Five Letters) ---- */

fn make_word(hard) {
    let all = []; for line in content("words") { for w in line.split(" ") { all.push(w); } }
    let word = all[random(all.len())];
    let letters = word.split("").filter(|l| l != "");
    let extra = shuffled(if hard { ["A", "E", "I", "O", "S", "T", "R", "N", "L", "D", "C", "M"] } else { ["A", "E", "O", "S", "T", "R", "N", "L"] });
    for l in extra { if letters.len() < (if hard { 10 } else { 8 }) && !letters.contains(l) { letters.push(l); } }
    #{ word: word, letters: shuffled(letters), tries: [], typed: [], shown: 9.0, told: 0, marks: [], known: #{} }
}
fn mark(word, guess) { let all = []; for i in 0..5 { all.push(if guess.sub_string(i, 1) == word.sub_string(i, 1) { 2 } else if word.contains(guess.sub_string(i, 1)) { 1 } else { 0 }); } all }
fn letter_mark(l) { this.c.known[l] ?? -1 }
fn type_letter(l) {
    if this.c.typed.contains(l) || !this.c.letters.contains(l) || this.c.typed.len() >= 5 { return false; }
    this.c.typed.push(l); sound("tap"); true
}
fn try_word() {
    if this.c.typed.len() < 5 { return false; }
    let guess = ""; for l in this.c.typed { guess += l; }
    let m = mark(this.c.word, guess); this.c.marks.push(m);
    for i in 0..5 { let l = guess.sub_string(i, 1); this.c.known[l] = max(this.letter_mark(l), m[i]); }
    this.c.tries.push(guess); this.c.typed = []; this.c.shown = 0.0;
    if guess == this.c.word { this.win(); } else { sound("push"); if this.c.tries.len() > 4 { this.slips += 1; } }
    true
}
fn help_word() {
    // Its first letters go to their places: up to the first that isn't known yet, and one more each time
    let known = 0;
    for i in 0..5 { let there = false; for m in this.c.marks { if m[i] == 2 { there = true; } } if there && known == i { known += 1; } }
    this.c.told = min(max(this.c.told, known) + 1, 5);
    let typed = []; for i in 0..this.c.told { typed.push(this.c.word.sub_string(i, 1)); }
    this.c.typed = typed;
    this.say("It begins like this.");
}
fn key_box(i) { let n = this.c.letters.len() / 2; #{ x: 0.5 - n * 0.09 + (i % n) * 0.18 + 0.005, y: 0.955 + (i / n) * 0.17, w: 0.17, h: 0.16 } }
fn draw_word() {
    this.look(); this.draw_yard();
    let c = this.c; let first = max(c.tries.len() - 4, 0);
    rect(0.07, 0.27, 0.86, 0.66, 0.06, "#1a1540b8");
    for row in 0..5 {
        let n = first + row; let y = 0.285 + row * 0.125;
        let guess = if n < c.tries.len() { c.tries[n] } else { "" };
        let m = if guess == "" { [] } else { c.marks[n] };
        for i in 0..5 {
            let x = 0.5 + (i - 2.5) * 0.155 + 0.0125; let s = 0.13;
            if guess != "" { this.letter_goo("w" + n + "-" + i, guess.sub_string(i, 1), x, y - 0.012, s, m[i], n == c.tries.len() - 1 && c.shown < 0.12 * i); }
            else if n == c.tries.len() {
                if i < c.typed.len() { this.letter_goo("t" + i, c.typed[i], x, y - 0.012, s, -1, false); }
                else { dent(x, y, s, 0.108, 0.03, "#ffffff30"); }
            } else { dent(x, y + 0.02, s, 0.07, 0.03, "#ffffff14"); }
        }
    }
    if c.tries.len() == 0 { text("Any five will do for a first try.", 0.5, 0.52, 0.044, "light"); text_box("A star is in its place. Arrows go somewhere else. One asleep isn't in it.", 0.13, 0.6, 0.74, 0.2, 0.044, "light"); }
    for i in 0..c.letters.len() {
        let b = this.key_box(i); let l = c.letters[i]; let used = c.typed.contains(l);
        rect(b.x, b.y, b.w, b.h, 0.045, "#1a1540a0");
        if !used { this.letter_goo("k" + i, l, b.x + 0.01, b.y + 0.002, 0.15, this.letter_mark(l), false); }
    }
}
// A goo with a letter on its belly. A star says it's in its place, arrows that it goes somewhere else, and one that isn't in the word is asleep
fn letter_goo(name, l, x, y, s, m, wait) {
    if wait { m = -1; }
    goo(#{ name: name, x: x, y: y, size: s, color: switch m { 2 => "good", 1 => "hero", 0 => "#8a86a0", _ => "yellow" }, mood: switch m { 2 => "joy", 1 => "happy", 0 => "asleep", _ => "happy" }, face: 0.56, clear: 0.35 });
    text(l, x + s / 2.0, y + s * 0.72, s * 0.5, if m < 0 { "ink" } else { "light" });
    if m == 2 { plain_oval(x + s * 0.66, y - s * 0.02, s * 0.36, s * 0.36, "ink"); sign("star", x + s * 0.71, y + s * 0.02, s * 0.27, s * 0.27, "star"); }
    if m == 1 { plain_oval(x + s * 0.66, y - s * 0.02, s * 0.36, s * 0.36, "ink"); plain_sign("arrow", x + s * 0.84, y + s * 0.09, s * 0.14, s * 0.14, "light"); plain_sign("arrow", x + s * 0.7, y + s * 0.09, s * 0.14, s * 0.14, "light", 180); }
}

/* ---- 3. Pipes to turn (Pipe Goo) ---- */

// Which sides a piece is open to: 1 up, 2 right, 4 down, 8 left. Turning it clockwise doubles each
fn turned(mask, times) { for i in 0..times { mask = (mask * 2) % 16 + mask / 8; } mask }
fn make_pipes(hard) {
    let s = if hard { 5 } else { 4 };
    let mask = table(s, s, 0);
    let from = [s / 2, s / 2]; let line = [from]; let count = 1; let seen = table(s, s, false); seen[from[0]][from[1]] = true;
    while line.len() > 0 {
        let i = if random(3) == 0 { random(line.len()) } else { line.len() - 1 };
        let at = line[i]; let open = [];
        for w in 0..4 { let r = at[0] + ways()[w][0]; let c = at[1] + ways()[w][1]; if within(r, c, s, s) && !seen[r][c] { open.push([w, r, c]); } }
        // (Never one with four ways out, which can't be turned)
        let n = 0; for w in 0..4 { if (mask[at[0]][at[1]] >> w) % 2 == 1 { n += 1; } }
        if open.len() == 0 || n > 2 { line.remove(i); continue; }
        let to = open[random(open.len())];
        mask[at[0]][at[1]] += 1 << to[0]; mask[to[1]][to[2]] += 1 << ((to[0] + 2) % 4);
        seen[to[1]][to[2]] = true; count += 1; line.push([to[1], to[2]]);
    }
    if count < s * s { return (); }
    let turns = table(s, s, 0); let wrong = 0;
    for r in 0..s { for c in 0..s { let k = random(4); turns[r][c] = k; if turned(mask[r][c], k) != mask[r][c] { wrong += 1; } } }
    if wrong < s * s / 2 { return (); }
    #{ size: s, mask: mask, turns: turns, pins: table(s, s, false), from: from, wet: wet_now(mask, turns, from, s) }
}
fn wet_now(mask, turns, from, s) {
    let now = []; for r in 0..s { let row = []; for c in 0..s { row.push(turned(mask[r][c], turns[r][c] % 4)); } now.push(row); }
    let wet = table(s, s, false); wet[from[0]][from[1]] = true;
    let line = [from]; let i = 0;
    while i < line.len() {
        let at = line[i]; i += 1;
        for w in 0..4 {
            if (now[at[0]][at[1]] >> w) % 2 == 0 { continue; }
            let r = at[0] + ways()[w][0]; let c = at[1] + ways()[w][1];
            if within(r, c, s, s) && !wet[r][c] && (now[r][c] >> ((w + 2) % 4)) % 2 == 1 { wet[r][c] = true; line.push([r, c]); }
        }
    }
    wet
}
fn after_pipe(r, c) {
    let was = this.c.wet;
    this.c.wet = wet_now(this.c.mask, this.c.turns, this.c.from, this.c.size);
    let all = true; let more = false;
    for i in 0..this.c.size { for j in 0..this.c.size { if !this.c.wet[i][j] { all = false; } else if !was[i][j] { more = true; } } }
    if more { sound("flow"); this.burst_at(r, c, this.c.size * 1.0, "goo"); } else { sound("push"); }
    if all { this.win(); }
}
fn tap_pipe(r, c) {
    if this.c.pins[r][c] { sound("bump"); return true; }
    this.c.turns[r][c] += 1;
    this.after_pipe(r, c);
    true
}
fn help_pipes() {
    // The wrong one closest to where the goo comes from is turned right, and stays that way
    let best = (); let least = 99;
    for r in 0..this.c.size { for c in 0..this.c.size { if turned(this.c.mask[r][c], this.c.turns[r][c] % 4) != this.c.mask[r][c] { let far = abs(r - this.c.from[0]) + abs(c - this.c.from[1]); if far < least { least = far; best = [r, c]; } } } }
    if best == () { return; }
    let r = best[0]; let c = best[1];
    while turned(this.c.mask[r][c], this.c.turns[r][c] % 4) != this.c.mask[r][c] { this.c.turns[r][c] += 1; }
    this.c.pins[r][c] = true;
    this.say("That one's right now.");
    this.after_pipe(r, c);
}
fn pipe_model(mask, wet) {
    // (The same for each way it's turned, so there are only five shapes)
    let name = "pipe" + mask + if wet { "wet" } else { "" };
    if model(name) {
        let color = if wet { "#59e07a" } else { "#93a8cc" }; let rim = if wet { "#2fae58" } else { "#5f78a8" };
        for w in 0..4 {
            if (mask >> w) % 2 == 0 { continue; }
            let d = ways()[w];
            solid_can(#{ x: d[1] * 0.25, y: 0.3, z: d[0] * 0.25, w: 0.3, h: 0.5, round: 0.02, tilt: if d[0] != 0 { 90 } else { 0 }, roll: if d[1] != 0 { 90 } else { 0 }, color: color });
            solid_can(#{ x: d[1] * 0.42, y: 0.3, z: d[0] * 0.42, w: 0.4, h: 0.14, round: 0.04, tilt: if d[0] != 0 { 90 } else { 0 }, roll: if d[1] != 0 { 90 } else { 0 }, color: rim });
        }
        solid_ball(#{ x: 0, y: 0.3, z: 0, size: 0.33, color: color });
        end_model();
    }
    name
}
fn draw_pipes() {
    let c = this.c; let s = c.size; let t = this.tiles();
    if model("pipe floor", this.turn) {
        solid_block(#{ x: 0, y: -0.04, z: 0, w: s + 0.5, h: 0.22, d: s + 0.5, round: 0.12, color: t.edge });
        for r in 0..s { for k in 0..s { solid_block(#{ x: grid_x(k, s), y: 0.04, z: grid_x(r, s), w: 0.95, h: 0.14, d: 0.95, round: 0.06, color: t.tile[(r + k) % 2] }); } }
        end_model();
    }
    solid_model("pipe floor", #{ x: 0, y: 0, z: 0 });
    for r in 0..s { for k in 0..s {
        let wet = c.wet[r][k]; let x = grid_x(k, s); let z = grid_x(r, s); let m = c.mask[r][k];
        solid_model(pipe_model(m, wet), #{ x: x, y: 0.08, z: z, turn: glide("p" + this.turn + "-" + r + "-" + k, c.turns[r][k] * -90.0) });
        let source = c.from == [r, k];
        if source { solid_goo(#{ name: "source", x: x, y: 0.25, z: z, size: 0.66, color: "good", mood: "joy" }); }
        else if m == 1 || m == 2 || m == 4 || m == 8 { solid_goo(#{ name: "thirsty" + r + k, x: x, y: 0.22, z: z, size: 0.56, color: if wet { "goo" } else { "#c3cbe0" }, mood: if wet { "joy" } else { "asleep" } }); }
        if c.pins[r][k] { solid_can(#{ x: x + 0.36, y: 0.2, z: z + 0.36, w: 0.16, h: 0.14, round: 0.05, color: "star" }); }
    } }
}

/* ---- 4. Slabs to stack (Stack Up) ---- */

// How large the first one is, how quick they are, and where they come from are different each time
fn make_stack(hard) {
    let w = (22 + random(9)) / 10.0; let d = (22 + random(9)) / 10.0; let from = []; for i in 0..14 { from.push(if random(2) == 0 { -1 } else { 1 }); }
    #{ need: (if hard { 10 } else { 7 }) + random(3), pace: (if hard { 1.1 } else { 0.8 }) + random(12) / 100.0, slabs: [[0.0, 0.0, w, d]], wide: w, deep: d, from: from, hue: random(8), at: 2.8 * from[0], way: -from[0], falls: [] }
}
fn frame_stack(seconds) {
    for i in 0..this.c.falls.len() { this.c.falls[i][5] += 14.0 * seconds; this.c.falls[i][1] -= this.c.falls[i][5] * seconds; }
    if this.c.falls.len() > 0 && this.c.falls[0][1] < -4.0 { this.c.falls.remove(0); }
    if this.won > 0.0 { return; }
    let pace = this.c.pace * (2.6 + this.c.slabs.len() * 0.12);
    this.c.at += this.c.way * pace * seconds;
    if this.c.at > 2.8 { this.c.at = 2.8; this.c.way = -1; } else if this.c.at < -2.8 { this.c.at = -2.8; this.c.way = 1; }
}
fn drop_slab() {
    let n = this.c.slabs.len(); let last = this.c.slabs[n - 1]; let side = n % 2;
    let off = this.c.at - last[side]; let size = last[2 + side]; let left = size - abs(off);
    let y = n * 0.42;
    let now = [last[0], last[1], last[2], last[3]];
    if left < 0.3 {
        now[side] = this.c.at; this.c.falls.push([now[0], y, now[1], now[2], now[3], 0.0, n]);
        this.slip("Whoops! Here's another one.");
    } else {
        if abs(off) < 0.13 { sound("good"); }
        else {
            sound("push");
            now[2 + side] = left; now[side] = last[side] + off / 2.0;
            let cut = [now[0], y, now[1], now[2], now[3], 0.0, n]; cut[3 + side] = abs(off);
            cut[if side == 0 { 0 } else { 2 }] = last[side] + off / 2.0 + (if off > 0.0 { 1.0 } else { -1.0 }) * size / 2.0;
            this.c.falls.push(cut);
        }
        this.c.slabs.push(now);
        if this.c.slabs.len() > this.c.need { this.win(); return true; }
    }
    if this.c.falls.len() > 4 { this.c.falls.remove(0); }
    this.c.way = -this.c.from[this.c.slabs.len() % 14]; this.c.at = -2.8 * this.c.way;
    true
}
fn help_stack() {
    let n = this.c.slabs.len() - 1; let s = this.c.slabs[n];
    this.c.slabs[n] = [s[0], s[1], min(s[2] + 0.8, this.c.wide), min(s[3] + 0.8, this.c.deep)];
    this.c.pace = max(this.c.pace * 0.75, 0.4);
    this.say("Wider, and slower too.");
}
fn slab(x, y, z, w, d, n) { solid_block(#{ x: x, y: y, z: z, w: w, h: 0.4, d: d, round: 0.08, color: content("goos")[n % content("goos").len()], look: "jelly" }); }
fn draw_stack() {
    let c = this.c; let n = c.slabs.len();
    this.look();
    this.draw_yard();
    solid_can(#{ x: 0, y: 0.05, z: 0, w: 4.6, h: 0.2, round: 0.08, color: "light" });
    for i in 0..n { let s = c.slabs[i]; slab(s[0], 0.36 + i * 0.42, s[1], s[2], s[3], i + c.hue); }
    for f in c.falls { slab(f[0], f[1] + 0.36, f[2], f[3], f[4], f[6] + c.hue); }
    let s = c.slabs[n - 1];
    if this.won > 0.0 { solid_goo(#{ name: "you", x: s[0], y: 0.56 + (n - 1) * 0.42, z: s[1], size: 1.1, color: "hero", turn: 33, mood: "joy" }); }
    else {
        let at = [s[0], s[1]]; at[n % 2] = c.at;
        let y = 0.36 + n * 0.42;
        slab(at[0], y, at[1], s[2], s[3], n + c.hue);
        // (It rides along, looking down)
        solid_goo(#{ name: "you", x: at[0], y: y + 0.2, z: at[1], size: 0.75, color: "hero", turn: 33, mood: "happy" });
    }
    badge((n - 1) + " of " + c.need, 0.71, 0.165, 0.26);
}

/* ---- 5. The odd one out (Odd One Out) ---- */

fn make_odd(hard) {
    let rounds = []; let kinds = shuffled([0, 1, 2, 3, 4, 5, 6, 7, 8]); let colors = shuffled(content("goos"));
    let sizes = if hard { [[4, 4], [5, 4], [6, 5]] } else { [[3, 3], [4, 3], [5, 4]] };
    for i in 0..3 { let n = sizes[i][0] * sizes[i][1]; rounds.push(#{ rows: sizes[i][0], cols: sizes[i][1], odd: random(n), what: kinds[i], color: colors[i], swap: random(2) == 0 }); }
    #{ rounds: rounds, at: 0, out: [], wait: 0.0 }
}
fn odd_look(what, odd) {
    switch what {
        0 => if odd { #{ eyes: "one" } } else { #{} }, 1 => #{ wears: [if odd { "sprout" } else { "flowers" }] }, 2 => #{ marks: if odd { "spots" } else { "stripes" }, mark: "light" },
        3 => #{ wears: [if odd { "bow_tie" } else { "scarf" }] }, 4 => #{ wears: [if odd { "cat_ears" } else { "bear_ears" }] }, 5 => #{ wears: [if odd { "glasses" } else { "sunglasses" }] },
        6 => #{ look_x: if odd { -1 } else { 1 }, look_y: 0 }, 7 => #{ wears: [if odd { "antennae" } else { "horns" }] }, _ => #{ marks: if odd { "belly" } else { "dipped" }, mark: "light" }
    }
}
fn tap_odd(i) {
    let c = this.c; let round = c.rounds[c.at];
    if c.wait > 0.0 || c.out.contains(i) { return false; }
    if i != round.odd { this.c.out.push(i); this.slip("Not that one. It's just like the others!"); return true; }
    sound("good"); this.c.wait = 0.8;
    let p = this.odd_place(i); burst(p.x, p.y, "star", 18);
    if c.at == 2 { this.win(); }
    true
}
fn odd_place(i) { this.look(); let round = this.c.rounds[this.c.at]; on_screen(grid_x(i % round.cols, round.cols) * 1.3, 0.45, grid_x(i / round.cols, round.rows) * 1.3) }
fn frame_odd(seconds) { if this.c.wait > 0.0 && this.won == 0.0 { this.c.wait -= seconds; if this.c.wait <= 0.0 { this.c.wait = 0.0; this.c.at += 1; this.c.out = []; } } }
fn help_odd() {
    let round = this.c.rounds[this.c.at]; let left = [];
    for i in 0..round.rows * round.cols { if i != round.odd && !this.c.out.contains(i) { left.push(i); } }
    left = shuffled(left);
    for i in 0..left.len() * 2 / 3 { this.c.out.push(left[i]); }
    this.say("It isn't one of those.");
}
fn draw_odd() {
    let c = this.c; let round = c.rounds[c.at];
    for i in 0..round.rows * round.cols {
        let odd = i == round.odd; let found = odd && c.wait > 0.0; let out = c.out.contains(i);
        let g = odd_look(round.what, odd != round.swap);
        g.x = grid_x(i % round.cols, round.cols) * 1.3; g.z = grid_x(i / round.cols, round.rows) * 1.3; g.size = (if out { 0.4 } else { 0.98 }) * min(grow("odd" + this.turn + "-" + c.at + "-" + i), 1.1);
        g.y = 0.1 + if found { abs(wave(4.0, 0)) * 0.5 } else { 0.0 }; g.color = round.color;
        g.mood = if found { "joy" } else if out { "asleep" } else { "happy" };
        solid_goo(g);
    }
    badge("Look " + (c.at + 1) + " of 3", 0.71, 0.165, 0.26);
}

/* ---- 6. A path over every square (Slime Trail) ---- */

fn make_path(hard) {
    let s = if hard { 6 } else { 5 }; let need = if hard { 26 } else { 17 };
    for tries in 0..12 {
        let at = [random(s), random(s)]; let way = [at]; let seen = table(s, s, false);
        // A few squares are never walked on, so no two fields are alike
        let shut = []; for i in 0..(if hard { 4 } else { 3 }) { let q = [random(s), random(s)]; if q != at { shut.push(q); seen[q[0]][q[1]] = true; } }
        seen[at[0]][at[1]] = true;
        while way.len() < need + 4 {
            // To where there's least room to go on from, mostly, which leaves few holes
            let best = (); let least = 99;
            for d in ways() {
                let r = at[0] + d[0]; let c = at[1] + d[1];
                if !within(r, c, s, s) || seen[r][c] { continue; }
                let room = random(3); for e in ways() { if within(r + e[0], c + e[1], s, s) && !seen[r + e[0]][c + e[1]] { room += 2; } }
                if room < least { least = room; best = [r, c]; }
            }
            if best == () { break; }
            at = best; seen[at[0]][at[1]] = true; way.push(at);
        }
        if way.len() < need { continue; }
        for q in shut { seen[q[0]][q[1]] = false; }
        return #{ size: s, open: seen, answer: way, line: [way[0]] };
    }
    ()
}
fn path_to(r, c) {
    if !within(r, c, this.c.size, this.c.size) || !this.c.open[r][c] { return false; }
    let line = this.c.line; let last = line[line.len() - 1];
    if last == [r, c] { return false; }
    for i in 0..line.len() { if line[i] == [r, c] { line.truncate(i + 1); this.c.line = line; sound("back"); return true; } }
    if abs(last[0] - r) + abs(last[1] - c) != 1 { return false; }
    this.c.line.push([r, c]); sound("step");
    if this.c.line.len() == this.c.answer.len() { this.win(); }
    else {
        let stuck = true; for d in ways() { let a = r + d[0]; let b = c + d[1]; if within(a, b, this.c.size, this.c.size) && this.c.open[a][b] && !this.c.line.contains([a, b]) { stuck = false; } }
        if stuck { this.say("Slide back a bit, and try another way."); sound("bump"); }
    }
    true
}
fn help_path() {
    let line = this.c.line; let n = 0;
    while n < line.len() && line[n] == this.c.answer[n] { n += 1; }
    this.c.line = this.c.answer.extract(0, min(n + 4, this.c.answer.len()));
    this.say("It can begin like this.");
    if this.c.line.len() == this.c.answer.len() { this.win(); }
}
fn draw_path() {
    let c = this.c; let s = c.size; let t = this.tiles();
    if model("path floor", this.turn) {
        solid_block(#{ x: 0, y: -0.02, z: 0, w: s + 0.4, h: 0.22, d: s + 0.4, round: 0.1, color: t.edge });
        for r in 0..s { for k in 0..s {
            let x = grid_x(k, s); let z = grid_x(r, s);
            if c.open[r][k] { solid_block(#{ x: x, y: 0.06, z: z, w: 0.92, h: 0.16, d: 0.92, round: 0.07, color: t.tile[(r + k) % 2] }); }
            else { solid_block(#{ x: x, y: 0.2, z: z, w: 0.9, h: 0.46, d: 0.9, round: 0.22, color: t.wall[(r + k) % 2], look: t.wall_look }); solid_ball(#{ x: x + 0.1, y: 0.46, z: z, size: 0.26, color: ["#ff9fc4", "#ffffff", "#ffd35f"][(r + k) % 3] }); }
        } }
        end_model();
    }
    solid_model("path floor", #{ x: 0, y: 0, z: 0 });
    for i in 0..c.line.len() {
        let a = c.line[i]; let x = grid_x(a[1], s); let z = grid_x(a[0], s);
        solid_can(#{ x: x, y: 0.16, z: z, w: 0.62, h: 0.12, round: 0.05, color: "good", look: "jelly" });
        if i > 0 { let b = c.line[i - 1]; solid_block(#{ x: (x + grid_x(b[1], s)) / 2.0, y: 0.16, z: (z + grid_x(b[0], s)) / 2.0, w: if a[0] == b[0] { 1.0 } else { 0.6 }, h: 0.12, d: if a[0] == b[0] { 0.6 } else { 1.0 }, round: 0.05, color: "good", look: "jelly" }); }
    }
    let you = c.line[c.line.len() - 1];
    solid_goo(#{ name: "trail", x: glide("yx", grid_x(you[1], s)), y: 0.2, z: glide("yz", grid_x(you[0], s)), size: 0.8, color: "good", mood: if this.won > 0.0 { "joy" } else { "happy" } });
    badge((c.answer.len() - c.line.len()) + " to go", 0.71, 0.165, 0.26);
}

/* ---- 7. Hats to win (Chess) ---- */

// Each goo on the board wears a hat that says how it moves: a top hat straight, a wizard hat slantwise, a unicorn horn
// in a knight's jump, and a crown one step any way. Whoever is caught gives you its hat
fn hats() { #{ R: "top_hat", B: "wizard_hat", N: "unicorn_horn", K: "crown" } }
fn reach(goos, at, hat, s) {
    let all = [];
    let on = |r, c| { for i in 0..goos.len() { if goos[i][0] == r && goos[i][1] == c { return i; } } -1 };
    if hat == "N" || hat == "K" {
        for i in 0..goos.len() { let a = abs(goos[i][0] - at[0]); let b = abs(goos[i][1] - at[1]); if if hat == "N" { a * b == 2 } else { max(a, b) == 1 } { all.push(i); } }
        return all;
    }
    for d in if hat == "R" { ways() } else { [[-1, -1], [-1, 1], [1, 1], [1, -1]] } {
        let r = at[0] + d[0]; let c = at[1] + d[1];
        while within(r, c, s, s) { let hit = -1; for i in 0..goos.len() { if goos[i][0] == r && goos[i][1] == c { hit = i; } } if hit >= 0 { all.push(hit); break; } r += d[0]; c += d[1]; }
    }
    all
}
// Every way from here: how many get them all, how many get stuck, and the first good one
fn hat_ways(goos, at, hat, s) {
    if goos.len() == 0 { return [1, 0, []]; }
    let good = 0; let bad = 0; let way = ();
    for i in reach(goos, at, hat, s) {
        let rest = goos; let got = rest.remove(i);
        let more = hat_ways(rest, [got[0], got[1]], got[2], s);
        good += more[0]; bad += more[1];
        if way == () && more[2] != () { way = more[2]; way.insert(0, [got[0], got[1]]); }
    }
    if good + bad == 0 { [0, 1, ()] } else { [good, bad, way] }
}
fn make_hats(hard) {
    let s = if hard { 5 } else { 4 }; let n = if hard { 7 } else { 5 };
    for tries in 0..8 {
        let squares = []; for i in 0..s * s { squares.push(i); }
        squares = shuffled(squares);
        let goos = [];
        for i in 1..=n { goos.push([squares[i] / s, squares[i] % s, pick(["R", "R", "B", "B", "N", "N", "K"])]); }
        let at = [squares[0] / s, squares[0] % s]; let hat = pick(["R", "B", "N", "K"]);
        let found = hat_ways(goos, at, hat, s);
        if found[0] > 0 && found[0] <= 4 && found[1] >= 2 { return #{ size: s, goos: goos, you: at, hat: hat, first: [goos, at, hat], past: [], show: () }; }
    }
    ()
}
fn take_hat(i) {
    let all = reach(this.c.goos, this.c.you, this.c.hat, this.c.size);
    if !all.contains(i) { return false; }
    this.c.past.push([this.c.goos, this.c.you, this.c.hat]);
    let got = this.c.goos.remove(i);
    this.c.you = [got[0], got[1]]; this.c.hat = got[2]; this.c.show = ();
    sound("take"); this.burst_at(got[0], got[1], this.c.size, "star");
    if this.c.goos.len() == 0 { this.win(); }
    else if reach(this.c.goos, this.c.you, this.c.hat, this.c.size).len() == 0 { this.say("Nobody's in reach. Take one back!"); sound("bump"); }
    true
}
fn help_hats() {
    for i in 0..10 {
        let found = hat_ways(this.c.goos, this.c.you, this.c.hat, this.c.size);
        if found[2] != () { this.c.show = found[2][0]; this.say("That one next!"); return; }
        if this.c.past.len() == 0 { return; }
        this.undo_hat();
    }
}
fn undo_hat() { let was = this.c.past.pop(); this.c.goos = was[0]; this.c.you = was[1]; this.c.hat = was[2]; this.c.show = (); }
fn draw_hats() {
    let c = this.c; let s = c.size;
    if model("hat floor", this.turn) {
        solid_block(#{ x: 0, y: -0.1, z: 0, w: s * 1.25 + 0.5, h: 0.3, d: s * 1.25 + 0.5, round: 0.14, color: "#3d2f8f" });
        for r in 0..s { for k in 0..s { solid_block(#{ x: grid_x(k, s) * 1.25, y: 0.02, z: grid_x(r, s) * 1.25, w: 1.22, h: 0.18, d: 1.22, round: 0.05, color: if (r + k) % 2 == 0 { "#fdfbff" } else { "#8f7bf0" } }); } }
        end_model();
    }
    solid_model("hat floor", #{ x: 0, y: 0, z: 0 });
    let all = reach(c.goos, c.you, c.hat, s);
    for i in 0..c.goos.len() {
        let g = c.goos[i]; let x = grid_x(g[1], s) * 1.25; let z = grid_x(g[0], s) * 1.25; let near = all.contains(i);
        if near { let w = 1.02 + wave(2.2, 0) * 0.06; solid_can(#{ x: x, y: 0.12, z: z, w: w, h: 0.06, round: 0.02, color: if c.show == [g[0], g[1]] { "star" } else { "#59e07a" }, look: "glow" }); }
        solid_goo(#{ name: "hat" + this.turn + "-" + g[0] + g[1], x: x, y: 0.12, z: z, size: 0.86, color: switch g[2] { "R" => "yellow", "B" => "purple", "N" => "pink", _ => "orange" }, wears: [hats()[g[2]]], mood: if near { "worried" } else { "happy" } });
    }
    solid_goo(#{ name: "you", x: glide("yx", grid_x(c.you[1], s) * 1.25), y: 0.12, z: glide("yz", grid_x(c.you[0], s) * 1.25), size: 1.0, color: "hero", wears: [hats()[c.hat]], mood: if this.won > 0.0 { "joy" } else if all.len() == 0 { "sad" } else { "happy" } });
}

/* ---- 8. Goo to sort (Color Sort) ---- */

fn make_pour(hard) {
    let colors = if hard { 4 } else { 3 }; let cap = if hard { 4 } else { 3 }; let empty = if hard { 2 } else { 1 };
    let all = []; for i in 0..colors * cap { all.push(i / cap); }
    all = shuffled(all);
    let jars = []; for i in 0..colors { jars.push(all.extract(i * cap, cap)); } for i in 0..empty { jars.push([]); }
    let way = pour_way(jars, cap);
    if way == () || way.len() < (if hard { 9 } else { 5 }) { return (); }
    #{ jars: jars, first: jars, cap: cap, picked: -1, past: [], way: () }
}
fn pour_one(jars, from, to, cap) {
    let a = jars[from]; let b = jars[to]; let color = a[a.len() - 1];
    while a.len() > 0 && a[a.len() - 1] == color && b.len() < cap { b.push(a.pop()); }
    jars[from] = a; jars[to] = b;
    jars
}
fn can_pour(jars, from, to, cap) { let a = jars[from]; let b = jars[to]; from != to && a.len() > 0 && b.len() < cap && (b.len() == 0 || b[b.len() - 1] == a[a.len() - 1]) }
fn one_color(jar) { for g in jar { if g != jar[0] { return false; } } true }
fn sorted(jars, cap) { for j in jars { if j.len() > 0 && (j.len() < cap || !one_color(j)) { return false; } } true }
// Some way to sort them, looking no longer than it's worth, as [from, to] each
fn pour_way(jars, cap) {
    let seen = #{}; let line = [[jars, []]]; let looks = 0;
    while line.len() > 0 && looks < 260 {
        let at = line.pop(); let now = at[0];
        if sorted(now, cap) { return at[1]; }
        // (The same jars in another order are the same)
        let key = []; for j in now { let k = "/"; for g in j { k += g; } key.push(k); } key.sort(); let name = ""; for k in key { name += k; }
        if name in seen { continue; }
        seen[name] = 1; looks += 1;
        for from in 0..now.len() {
            if now[from].len() == 0 || (now[from].len() == cap && one_color(now[from])) { continue; }
            let was_empty = false;
            for to in 0..now.len() {
                if !can_pour(now, from, to, cap) { continue; }
                if now[to].len() == 0 { if was_empty || one_color(now[from]) { continue; } was_empty = true; }
                let way = at[1]; way.push([from, to]);
                line.push([pour_one(now, from, to, cap), way]);
            }
        }
    }
    ()
}
fn tap_jar(i) {
    let c = this.c;
    if c.picked >= 0 && c.picked != i && can_pour(c.jars, c.picked, i, c.cap) {
        if c.way != () && c.way.len() > 0 && c.way[0] == [c.picked, i] { this.c.way.remove(0); } else { this.c.way = (); }
        this.c.past.push(c.jars);
        this.c.jars = pour_one(c.jars, c.picked, i, c.cap);
        this.c.picked = -1; sound("pour");
        let j = this.c.jars[i];
        if j.len() == c.cap && one_color(j) { sound("good"); let p = this.jar_place(i); burst(p.x, p.y, content("pours")[j[0]][0], 16); }
        if sorted(this.c.jars, c.cap) { this.win(); }
        return true;
    }
    this.c.picked = if c.picked == i || c.jars[i].len() == 0 { -1 } else { i };
    sound("tap");
    true
}
fn jar_x(i) { let n = this.c.jars.len(); let row = if n > 4 { n / 2 } else { n }; [grid_x(i % row, row) * 1.65, if n > 4 { (i / row) * 3.3 - 1.75 } else { 0.0 }] }
fn jar_place(i) { this.look(); let p = this.jar_x(i); on_screen(p[0], 1.1, p[1]) }
fn help_pour() {
    this.c.picked = -1;
    for i in 0..60 {
        if this.c.way == () || this.c.way.len() == 0 { this.c.way = pour_way(this.c.jars, this.c.cap); }
        if this.c.way != () { let s = this.c.way[0]; this.c.picked = s[0]; this.tap_jar(s[1]); this.say("Like this!"); return; }
        if this.c.past.len() == 0 { return; }
        this.c.jars = this.c.past.pop();
    }
}
fn draw_pour() {
    let c = this.c; let tall = c.cap * 0.55 + 0.35;
    for i in 0..c.jars.len() {
        let p = this.jar_x(i); let j = c.jars[i]; let up = glide("jar" + i, if c.picked == i { 0.45 } else { 0.0 });
        let full = j.len() == c.cap && one_color(j);
        solid_can(#{ x: p[0], y: 0.13, z: p[1], w: 1.5, h: 0.1, round: 0.04, color: if c.picked == i { "star" } else { "light" }, look: if c.picked == i { "glow" } else { "plain" } });
        for k in 0..j.len() {
            let look = content("pours")[j[k]]; let y = 0.36 + up + k * 0.55 + 0.25;
            solid_can(#{ x: p[0], y: y, z: p[1], w: 1.08, h: 0.56, round: 0.06, color: look[0], look: "jelly" });
        }
        solid_can(#{ x: p[0], y: 0.25 + up + tall / 2.0, z: p[1], w: 1.26, h: tall + 0.1, round: 0.12, color: fade("#e4f4ff", 0.22) });
        solid_can(#{ x: p[0], y: 0.3 + up + tall, z: p[1], w: 1.36, h: 0.1, round: 0.05, color: fade("#ffffff", 0.55) });
        if full { solid_goo(#{ name: "jar goo" + i, x: p[0], y: 0.32 + up + tall, z: p[1], size: 0.8, color: content("pours")[j[0]][0], mood: "joy" }); }
    }
    // A sign for each color, so nobody has to go by color alone
    for i in 0..c.jars.len() { let p = this.jar_x(i); let j = c.jars[i]; for k in 0..j.len() { let at = on_screen(p[0], 0.62 + (if c.picked == i { 0.45 } else { 0.0 }) + k * 0.55, p[1] + 0.6); let look = content("pours")[j[k]]; plain_sign(look[1], at.x - 0.024, at.y - 0.024, 0.048, 0.048, "#ffffffd0"); } }
}

/* ---- 9. A tune to remember (Echo) ---- */

fn make_echo(hard) {
    let n = if hard { 5 } else { 4 }; let seq = [];
    for i in 0..(if hard { 6 } else { 5 }) { let k = random(n); if i > 1 && seq[i - 1] == k && seq[i - 2] == k { k = (k + 1) % n; } seq.push(k); }
    #{ count: n, seq: seq, long: if hard { 4 } else { 3 }, at: 0, show: 0, t: -0.7, lit: -1, lit_time: 0.0, slow: 1.0 }
}
fn sing(i) { this.c.lit = i; this.c.lit_time = 0.36; sound("sing" + i); }
fn frame_echo(seconds) {
    if this.c.lit_time > 0.0 { this.c.lit_time -= seconds; if this.c.lit_time <= 0.0 { this.c.lit = -1; } }
    if this.won > 0.0 || this.c.show < 0 { return; }
    this.c.t += seconds;
    if this.c.t < 0.0 { return; }
    if this.c.show >= this.c.long { this.c.show = -1; this.c.at = 0; return; }
    this.sing(this.c.seq[this.c.show]);
    this.c.show += 1; this.c.t = -0.52 * this.c.slow;
}
fn again_echo(wait) { this.c.show = 0; this.c.t = -wait; this.c.at = 0; }
fn tap_echo(i) {
    if this.c.show >= 0 { return false; }
    if i != this.c.seq[this.c.at] { this.slip("Not quite. Listen once more."); this.again_echo(1.1); return true; }
    this.sing(i); this.c.at += 1;
    if this.c.at == this.c.long {
        if this.c.long == this.c.seq.len() { this.win(); } else { this.c.long += 1; this.again_echo(1.0); }
    }
    true
}
fn help_echo() { this.c.slow = 1.6; this.again_echo(0.4); this.say("Slowly, then."); }
fn singer_place(i) { let n = this.c.count; if n == 4 { [[-1.45, -1.3], [1.45, -1.3], [-1.45, 1.6], [1.45, 1.6]][i] } else { [[-1.5, -1.8], [1.5, -1.8], [0.0, 0.1], [-1.5, 2.0], [1.5, 2.0]][i] } }
fn draw_echo() {
    let c = this.c;
    for i in 0..c.count {
        let look = content("singers")[i]; let p = this.singer_place(i); let on = c.lit == i || this.won > 0.0;
        solid_can(#{ x: p[0], y: 0.22, z: p[1], w: 2.05, h: 0.3, round: 0.1, color: if on { mix(look[0], "#ffffff", 0.45) } else { mix(look[0], "#2b2340", 0.25) }, look: if on { "glow" } else { "plain" } });
        solid_can(#{ x: p[0], y: 0.4, z: p[1], w: 1.75, h: 0.1, round: 0.04, color: "light" });
        solid_goo(#{ name: "singer" + i, x: p[0], y: 0.44 + if on { 0.22 } else { 0.0 }, z: p[1], size: 1.35, color: look[0], wears: [look[1]], mood: if on { "joy" } else if c.show >= 0 { "happy" } else { "happy" } });
        let at = on_screen(p[0], 0.2, p[1] + 1.05);
        plain_oval(at.x - 0.037, at.y - 0.037, 0.074, 0.074, "light"); plain_sign(look[2], at.x - 0.024, at.y - 0.024, 0.048, 0.048, "ink");
        if on { let a = on_screen(p[0] + 0.75, 1.7, p[1]); text("♪", a.x, a.y - 0.02 + wave(3.0, 0) * 0.01, 0.09, "light"); }
    }
    badge(if c.show >= 0 { "Listen" } else if demo() { "Now again" } else { "Your turn" }, 0.63, 0.165, 0.34);
    // How much of the tune there is, and how far you are
    for i in 0..c.seq.len() { plain_oval(0.5 + (i - c.seq.len() / 2.0) * 0.05 + 0.01, 1.19, 0.03, 0.03, if i < c.at && c.show < 0 { "good" } else if i < c.long { "light" } else { "#1a154080" }); }
}

/* ---- 10. Planks over the water (Goo Bridge) ---- */

fn make_bridge(hard) {
    let gaps = []; for i in 0..(if hard { 5 } else { 3 }) { gaps.push([(16 + random(28)) / 10.0, if hard { 0.8 + random(5) / 10.0 } else { 1.1 + random(6) / 10.0 }]); }
    #{ gaps: gaps, at: 0, long: 0.0, phase: "ready", t: 0.0, planks: [], mark: false, keyed: "" }
}
// Where an island begins and ends
fn island(i) { let x = 0.0; let w = 2.0; for k in 0..i { x += w + this.c.gaps[k][0]; w = this.c.gaps[k][1]; } [x, x + w] }
fn grow_plank() { if this.c.phase == "ready" { this.c.phase = "grow"; this.c.long = 0.1; true } else { false } }
fn let_plank_go() { if this.c.phase == "grow" { this.c.phase = "tip"; this.c.t = 0.0; sound("push"); true } else { false } }
fn frame_bridge(seconds) {
    let c = this.c; let gap = if c.at < c.gaps.len() { c.gaps[c.at] } else { [0.0, 0.0] };
    this.c.t += seconds;
    switch c.phase {
        "grow" => {
            if c.keyed != "" && !held(c.keyed) { this.c.keyed = ""; this.let_plank_go(); return; }
            this.c.long = min(c.long + seconds * 2.3, 6.5); if (c.long * 4.0).to_int() != (this.c.long * 4.0).to_int() { sound("grow"); } if this.c.long >= 6.5 { this.let_plank_go(); } }
        "tip" => if this.c.t > 0.4 {
            let good = c.long >= gap[0] && c.long <= gap[0] + gap[1];
            sound(if good { "good" } else { "bump" });
            this.c.phase = if good { "walk" } else { "fall" }; this.c.t = 0.0;
        },
        "walk" => if this.c.t > 0.8 {
            this.c.planks.push(c.long); this.c.at += 1; this.c.long = 0.0; this.c.phase = "ready"; this.c.mark = false;
            if this.c.at == c.gaps.len() { this.win(); }
        },
        "fall" => if this.c.t > 1.5 { this.c.phase = "ready"; this.c.long = 0.0; this.slip(if c.long < gap[0] { "Too short! Hold a little longer." } else { "Too long! Let go sooner." }); },
        _ => {}
    }
}
fn help_bridge() { this.c.mark = true; this.say("Let go at the golden mark."); }
fn draw_bridge() {
    let c = this.c; let here = this.island(c.at);
    let x = here[1] + 1.3;
    let t = this.tiles();
    sky(t.sky[0], t.sky[1]); haze(t.sky[1], 26, 60); sunlight(-0.5, 0.8, 0.5, 1);
    solid_block(#{ x: x, y: -2.6, z: -6, w: 70, h: 2, d: 60, color: "#2c8fd0", look: "water", flow: this.clock * 0.4 });
    for i in 0..5 { let s = 5.0 + luck(i + 3) * 4.0; solid_ball(#{ x: -14.0 + i * 8.0, y: -1.9, z: -20.0 - luck(i) * 6.0, w: s * 2.0, h: s * 0.9, d: s, color: mix(t.ground, t.sky[1], 0.35) }); }
    for i in max(c.at - 1, 0)..min(c.at + 3, c.gaps.len() + 1) {
        let a = this.island(i); let w = a[1] - a[0]; let m = (a[0] + a[1]) / 2.0;
        solid_block(#{ x: m, y: -1.45, z: 0, w: w * 0.94, h: 2.5, d: 2.0, round: 0.1, color: "#b98a62", look: "rock", seed: i });
        solid_block(#{ x: m, y: -0.12, z: 0, w: w, h: 0.32, d: 2.3, round: 0.1, color: t.ground, look: if t.ground_look == "grass" { "grass" } else { "plain" } });
        if i > 0 && i < c.gaps.len() { solid_can(#{ x: m, y: 0.055, z: 0, w: min(w * 0.4, 0.5), h: 0.05, round: 0.02, color: "#ff7fae" }); }
        if i == c.gaps.len() { solid_can(#{ x: a[1] - 0.25, y: 0.75, z: -0.5, w: 0.09, h: 1.5, color: "light" }); solid_block(#{ x: a[1] - 0.6, y: 1.25, z: -0.5, w: 0.65, h: 0.42, d: 0.05, round: 0.02, color: "bad" }); }
        if i < c.at { let l = c.planks[i]; solid_block(#{ x: a[1] + l / 2.0 - 0.06, y: 0.07, z: 0, w: l, h: 0.13, d: 0.9, round: 0.03, color: "#ffb35c", look: "wood", seed: i }); }
    }
    let edge = here[1] - 0.06;
    if c.long > 0.0 {
        let a = switch c.phase { "grow" => 90.0, "tip" => 90.0 * (1.0 - (c.t / 0.4) * (c.t / 0.4)), _ => 0.0 };
        if c.phase == "fall" { a = -min(max(c.t - 0.7, 0.0) * 200.0, 75.0); }
        let r = a / 57.29578;
        solid_block(#{ x: edge + cos(r) * c.long / 2.0, y: 0.07 + sin(r) * c.long / 2.0, z: 0, w: c.long, h: 0.13, d: 0.9, roll: a, round: 0.03, color: "#ffb35c", look: "wood", seed: 99 });
    }
    if c.mark && c.at < c.gaps.len() && (c.phase == "ready" || c.phase == "grow") {
        let g = c.gaps[c.at]; let y = 0.07 + g[0] + g[1] / 2.0;
        solid_block(#{ x: edge, y: y, z: 0, w: 0.7, h: min(g[1] * 0.7, 0.7), d: 1.0, round: 0.05, color: fade("star", 0.5), look: "glow" });
    }
    let at = here[1] - 0.55; let y = 0.05; let mood = "happy"; let turn = 60.0;
    if c.phase == "walk" { let part = min(c.t / 0.8, 1.0); let next = this.island(c.at + 1); at += (next[1] - 0.55 - at) * part; y = 0.13; turn = 90.0; }
    if c.phase == "fall" { let to = here[1] + c.long; if c.t < 0.7 { at += (to - at) * (c.t / 0.7); y = 0.13; } else { at = to; y = 0.13 - (c.t - 0.7) * (c.t - 0.7) * 9.0; mood = "surprised"; } }
    if c.phase == "grow" { mood = "surprised"; }
    if this.won > 0.0 { mood = "joy"; turn = 0.0; }
    if y > -3.0 { solid_goo(#{ name: "you", x: at, y: y, z: 0.1, size: 0.95, color: "hero", mood: mood, turn: turn }); }
    badge("Gap " + min(c.at + 1, c.gaps.len()) + " of " + c.gaps.len(), 0.67, 0.165, 0.3);
}

/* ---- 11. A picture from numbers (Picture Grid) ---- */

fn runs(line) { let all = []; let n = 0; for on in line { if on { n += 1; } else if n > 0 { all.push(n); n = 0; } } if n > 0 { all.push(n); } if all.len() == 0 { [0] } else { all } }
fn make_picture(hard) {
    let s = if hard { 6 } else { 5 };
    // Every row there can be, by its numbers
    let kinds = #{};
    for k in 0..1 << s { let line = []; for i in 0..s { line.push((k >> i) % 2 == 1); } let name = "" + runs(line); if name in kinds { kinds[name].push(line); } else { kinds[name] = [line]; } }
    for tries in 0..5 {
        // The same on both sides more often than not, as a face or a flower is
        let same = random(3) > 0; let cells = []; let count = 0;
        for r in 0..s { let row = []; for c in 0..s { row.push(if same && c >= (s + 1) / 2 { row[s - 1 - c] } else { random(100) < 60 }); } for on in row { if on { count += 1; } } cells.push(row); }
        if count < s * s * 45 / 100 || count > s * s * 72 / 100 { continue; }
        let clues = [[], []];
        for i in 0..s { clues[0].push(runs(cells[i])); let col = []; for r in 0..s { col.push(cells[r][i]); } clues[1].push(runs(col)); }
        // It can be worked out one row at a time, without a guess
        let known = table(s, s, -1); let left = s * s; let more = true;
        while more && left > 0 {
            more = false;
            for side in 0..2 { for i in 0..s {
                let can = []; for k in 0..s { can.push(0); }
                for line in kinds["" + clues[side][i]] {
                    let fits = true;
                    for k in 0..s { let now = if side == 0 { known[i][k] } else { known[k][i] }; if now >= 0 && (now == 1) != line[k] { fits = false; break; } }
                    if fits { for k in 0..s { can[k] = can[k] | if line[k] { 2 } else { 1 }; } }
                }
                for k in 0..s { if can[k] < 3 { let now = if side == 0 { known[i][k] } else { known[k][i] }; if now < 0 { if side == 0 { known[i][k] = can[k] - 1; } else { known[k][i] = can[k] - 1; } left -= 1; more = true; } } }
            } }
        }
        if left > 0 { continue; }
        return #{ size: s, answer: cells, clues: clues, on: table(s, s, false), sure: table(s, s, false) };
    }
    ()
}
fn picture_line(side, i) { let line = []; for k in 0..this.c.size { line.push(if side == 0 { this.c.on[i][k] } else { this.c.on[k][i] }); } line }
fn tap_picture(r, c) {
    if this.c.sure[r][c] { sound("bump"); return true; }
    this.c.on[r][c] = !this.c.on[r][c]; sound(if this.c.on[r][c] { "tap" } else { "back" });
    this.check_picture(); true
}
fn check_picture() {
    let size = this.c.size;
    for i in 0..size { for side in 0..2 { if runs(this.picture_line(side, i)) != this.c.clues[side][i] { return; } } }
    this.win();
}
fn help_picture() {
    let wrong = [];
    for r in 0..this.c.size { for c in 0..this.c.size { if this.c.on[r][c] != this.c.answer[r][c] { wrong.push([r, c]); } } }
    wrong = shuffled(wrong);
    for i in 0..min(3, wrong.len()) { let w = wrong[i]; this.c.on[w[0]][w[1]] = this.c.answer[w[0]][w[1]]; this.c.sure[w[0]][w[1]] = true; }
    this.say("Three squares are right now, for sure.");
    this.check_picture();
}
fn picture_box(r, c) { let s = this.c.size; let w = 0.7 / s; #{ x: 0.245 + c * w, y: 0.51 + r * w, w: w, h: w } }
fn draw_picture() {
    this.look(); this.draw_yard();
    let c = this.c; let s = c.size; let w = 0.7 / s; let color = content("goos")[(this.turn + this.day) % content("goos").len()];
    tray(0.245, 0.51, 0.7, 0.7, "#ffffffc8", "#4a3aa0c0");
    for r in 0..s { for k in 0..s {
        let b = this.picture_box(r, k);
        rect(b.x + 0.004, b.y + 0.004, b.w - 0.008, b.h - 0.008, 0.014, if c.on[r][k] { mix(color, "#ffffff", 0.55) } else if (r + k) % 2 == 0 { "#f3f0ff" } else { "#e4defa" });
        if c.on[r][k] { let g = b.w * 0.94 * min(grow("px" + this.turn + r + "-" + k), 1.08); goo(#{ name: "px" + r + "-" + k, x: b.x + (b.w - g) / 2.0, y: b.y + (b.h - g) / 2.0, size: g, color: color, mood: if this.won > 0.0 { "joy" } else { "happy" }, clear: 0.3 }); }
        if c.sure[r][k] { plain_oval(b.x + b.w - 0.028, b.y + 0.008, 0.02, 0.02, if c.on[r][k] { "light" } else { "bad" }); if !c.on[r][k] { plain_sign("cross", b.x + b.w * 0.3, b.y + b.h * 0.3, b.w * 0.4, b.h * 0.4, "bad"); } }
    } }
    for i in 0..s {
        for side in 0..2 {
            let clue = c.clues[side][i]; let good = runs(this.picture_line(side, i)) == clue; let ink = if good { "light" } else { "ink" }; let fill = if good { "good" } else { "#fffdf8e8" };
            let n = clue.len();
            if side == 0 { rect(0.05, 0.51 + i * w + 0.006, 0.165, w - 0.012, 0.025, fill); for j in 0..n { text(clue[j], 0.193 - (n - 1 - j) * 0.05, 0.51 + (i + 0.5) * w, 0.058, ink); } }
            else { rect(0.245 + i * w + 0.006, 0.315, w - 0.012, 0.165, 0.025, fill); for j in 0..n { text(clue[j], 0.245 + (i + 0.5) * w, 0.455 - (n - 1 - j) * 0.05, 0.058, ink); } }
        }
    }
}

/* ---- 12. Blocks to count (Block Count) ---- */

fn make_count(hard) {
    let rounds = []; let last = 0;
    for i in 0..3 {
        let s = if hard { 4 } else { 3 }; let high = if hard { 4 } else { 3 }; let rows = []; let total = 0;
        // Never higher toward the player, so every pile can be seen
        for r in 0..s { let row = []; for c in 0..s {
            let most = high; if r > 0 { most = min(most, rows[r - 1][c]); } if c > 0 { most = min(most, row[c - 1]); }
            let h = max(most - [0, 0, 1, 1, 2][random(5)], if r + c == 0 { 2 } else { 0 }); row.push(h); total += h;
        } rows.push(row); }
        if total < 6 + i * 2 || total == last { return (); }
        last = total;
        let first = total - random(4); let options = []; for k in 0..4 { options.push(first + k); }
        rounds.push(#{ rows: rows, total: total, options: options });
    }
    #{ rounds: rounds, at: 0, out: [], wait: 0.0 }
}
fn tap_count(i) {
    let round = this.c.rounds[this.c.at];
    if this.c.wait > 0.0 || this.c.out.contains(i) { return false; }
    if round.options[i] != round.total { this.c.out.push(i); this.slip("Not quite. Some may be under others."); return true; }
    sound("good"); this.c.wait = 0.9;
    if this.c.at == 2 { this.win(); }
    true
}
fn help_count() {
    let round = this.c.rounds[this.c.at]; let wrong = [];
    for i in 0..4 { if round.options[i] != round.total && !this.c.out.contains(i) { wrong.push(i); } }
    wrong = shuffled(wrong);
    for i in 0..min(2, wrong.len()) { this.c.out.push(wrong[i]); }
    this.say("It's one of these.");
}
fn draw_count() {
    let c = this.c; let round = c.rounds[c.at]; let s = round.rows.len();
    this.look();
    this.draw_yard();
    let step = 3.9 / s; let spread = if c.wait > 0.0 { 1.0 } else { 0.0 };
    solid_block(#{ x: 0, y: 0.06, z: 0, w: 4.5, h: 0.2, d: 4.5, round: 0.1, color: "#4a3aa0" });
    for r in 0..s { for k in 0..s { for h in 0..round.rows[r][k] {
        solid_block(#{ x: grid_x(k, s) * step, y: 0.16 + (h + 0.5) * step * (1.0 + glide("spread", spread) * 0.25), z: grid_x(r, s) * step, w: step * 0.97, h: step * 0.97, d: step * 0.97, round: step * 0.08, color: ["#ff8fb4", "#6fc6ff", "#ffd35f", "#8fe08a"][h % 4] });
    } } }
    let b = round.rows[0][0];
    solid_goo(#{ name: "top", x: grid_x(0, s) * step, y: 0.16 + b * step * (1.0 + glide("spread", spread) * 0.25), z: grid_x(0, s) * step, size: step * 0.9, color: "hero", turn: 38, mood: if c.wait > 0.0 { "joy" } else { "happy" }, wears: ["helmet"] });
    for i in 0..4 { let x = this.option_box(i); let out = c.out.contains(i); let right = c.wait > 0.0 && round.options[i] == round.total; rect(x.x, x.y, x.w, x.h, 0.05, if right { "good" } else if out { "#8a86a080" } else { "#fffdf8" }); text(round.options[i], x.x + x.w / 2.0, x.y + x.h / 2.0, 0.085, if right || out { "light" } else { "ink" }); }
    badge("Pile " + (c.at + 1) + " of 3", 0.67, 0.165, 0.3);
}
fn option_box(i) { #{ x: 0.055 + i * 0.226, y: 1.1, w: 0.21, h: 0.15 } }

/* ---- 13. One shot off the walls (Goo Hockey) ---- */

// The rink goes from -2.7 to 2.7 across and -3.7 to 3.7 toward the player, which is where the puck's middle can be. It
// bounces off straight sides, so each stretch of its way is worked out at once. Gives the points it goes through, and whether
// it ends in the cup
fn bounce_way(blocks, from, angle, cup, most) {
    let x = from[0]; let z = from[1]; let dx = sin(angle); let dz = -cos(angle);
    let points = [[x, z]]; let left = 26.0;
    for i in 0..=most {
        let far = 99.0; let side = 0;
        if dx > 0.0001 { far = (2.7 - x) / dx; side = 0; } else if dx < -0.0001 { far = (-2.7 - x) / dx; side = 0; }
        let b = if dz > 0.0001 { (3.7 - z) / dz } else if dz < -0.0001 { (-3.7 - z) / dz } else { 99.0 };
        if b < far { far = b; side = 1; }
        for k in blocks {
            // Where it goes in and out of the block, grown by the puck's size
            let x1 = k[0] - k[2]; let x2 = k[0] + k[2]; let z1 = k[1] - k[3]; let z2 = k[1] + k[3];
            let a1 = -99.0; let a2 = 99.0; let b1 = -99.0; let b2 = 99.0;
            if abs(dx) > 0.0001 { a1 = (x1 - x) / dx; a2 = (x2 - x) / dx; if a1 > a2 { let t = a1; a1 = a2; a2 = t; } } else if x < x1 || x > x2 { continue; }
            if abs(dz) > 0.0001 { b1 = (z1 - z) / dz; b2 = (z2 - z) / dz; if b1 > b2 { let t = b1; b1 = b2; b2 = t; } } else if z < z1 || z > z2 { continue; }
            let enter = max(a1, b1);
            if enter > 0.001 && enter < min(a2, b2) && enter < far { far = enter; side = if a1 > b1 { 0 } else { 1 }; }
        }
        far = min(far, left);
        // Over the cup on its way
        let t = (cup[0] - x) * dx + (cup[1] - z) * dz;
        if t > 0.0 && t < far { let cx = x + dx * t; let cz = z + dz * t; if distance(cx, cz, cup[0], cup[1]) < 0.42 { points.push([cup[0], cup[1]]); return #{ points: points, home: true, bounces: i }; } }
        x += dx * far; z += dz * far; left -= far;
        points.push([x, z]);
        if left <= 0.0 { break; }
        if side == 0 { dx = -dx; } else { dz = -dz; }
    }
    #{ points: points, home: false, bounces: most }
}
fn make_bank(hard) {
    let cup = [(random(41) - 20) / 10.0, -3.0]; let from = [(random(31) - 15) / 10.0, 3.0];
    let blocks = [];
    // One between them, and the others anywhere in the middle
    let m = [(cup[0] + from[0]) / 2.0, -0.4 + random(9) / 10.0];
    blocks.push([m[0], m[1], 1.0 + random(5) / 10.0, 0.62]);
    for i in 0..(if hard { 3 } else { 1 }) {
        let b = [(random(45) - 22) / 10.0, (random(41) - 20) / 10.0, 0.62 + random(5) / 10.0, 0.62 + random(4) / 10.0];
        if blocks.some(|o| abs(o[0] - b[0]) < o[2] + b[2] - 0.5 && abs(o[1] - b[1]) < o[3] + b[3] - 0.5) { continue; }
        blocks.push(b);
    }
    // Every way to shoot, looking for one that's wide enough to hit and has to bounce
    let least = if hard { 2 } else { 1 }; let run = 0; let best = (); let wide = 0; let hits = 0;
    for i in -40..=40 {
        let got = bounce_way(blocks, from, i * 2 / 57.29578, cup, 3);
        if got.home { hits += 1; }
        if got.home && got.bounces >= least { run += 1; if run > wide { wide = run; best = (i - (run - 1) / 2.0) * 2.0; } } else { run = 0; }
        if got.home && got.bounces < least { return (); }
    }
    if wide < 2 || hits > 12 { return (); }
    if !bounce_way(blocks, from, best / 57.29578, cup, 3).home { return (); }
    #{ blocks: blocks, from: from, cup: cup, answer: best, angle: 0.0, aiming: false, way: (), gone: 0.0, last: (), help: false }
}
fn aim_at(x, y) {
    this.look(); let p = on_ground(x, y, 0.3);
    if p == () { return; }
    let dx = p.x - this.c.from[0]; let dz = this.c.from[1] - p.z;
    if dz < 0.15 { dz = 0.15; }
    this.c.angle = limit(atan(dx, -dz) * 57.29578, -999.0, 999.0);
    // (atan counts from straight down)
    let a = 180.0 - this.c.angle; while a > 180.0 { a -= 360.0; } while a < -180.0 { a += 360.0; }
    this.c.angle = limit(a, -82.0, 82.0);
}
fn shoot() {
    if this.c.way != () { return false; }
    this.c.way = bounce_way(this.c.blocks, this.c.from, this.c.angle / 57.29578, this.c.cup, 3); this.c.gone = 0.0; this.c.aiming = false; this.c.last = ();
    sound("shoot"); true
}
// A place so far along some points, and how many corners came before it
fn along(points, far) {
    for i in 1..points.len() { let a = points[i - 1]; let b = points[i]; let d = distance(a[0], a[1], b[0], b[1]); if far <= d && d > 0.0 { return [a[0] + (b[0] - a[0]) * far / d, a[1] + (b[1] - a[1]) * far / d, i - 1]; } far -= d; }
    let p = points[points.len() - 1]; [p[0], p[1], points.len()]
}
fn frame_bank(seconds) {
    if this.c.way == () {
        let by = (if held("ArrowRight") { 1.0 } else { 0.0 }) - (if held("ArrowLeft") { 1.0 } else { 0.0 });
        if by != 0.0 { this.c.angle = limit(this.c.angle + by * 40.0 * seconds, -82.0, 82.0); this.c.aiming = true; this.moved = true; }
        return;
    }
    if this.won > 0.0 { return; }
    let was = along(this.c.way.points, this.c.gone)[2];
    this.c.gone += 11.0 * seconds;
    let now = along(this.c.way.points, this.c.gone)[2];
    if now == this.c.way.points.len() {
        if this.c.way.home { this.win(); return; }
        this.c.last = this.c.way.points; this.c.way = (); this.slip("Close! It comes right back to you.");
    } else if now != was { sound("bounce"); }
}
fn help_bank() { this.c.help = true; this.c.angle = this.c.answer + (if this.c.angle > this.c.answer { 5.0 } else { -5.0 }); this.c.aiming = true; this.say("Nearly there. Now you see further."); }
fn draw_bank() {
    let c = this.c;
    if model("rink", this.turn) {
        solid_block(#{ x: 0, y: 0.0, z: 0, w: 6.2, h: 0.24, d: 8.2, round: 0.1, color: "#bfeaf2" });
        for i in 0..3 { solid_block(#{ x: 0, y: 0.125, z: -2.6 + i * 2.6, w: 5.8, h: 0.01, d: 0.07, color: if i == 1 { "#ff7f9f" } else { "#6fb8e8" } }); }
        for x in [-3.2, 3.2] { solid_block(#{ x: x, y: 0.22, z: 0, w: 0.36, h: 0.55, d: 8.7, round: 0.16, color: "#ff6fa0" }); }
        for z in [-4.2, 4.2] { solid_block(#{ x: 0, y: 0.22, z: z, w: 6.7, h: 0.55, d: 0.36, round: 0.16, color: "#ff6fa0" }); }
        solid_can(#{ x: c.cup[0], y: 0.125, z: c.cup[1], w: 1.12, h: 0.03, color: "star", look: "glow" });
        solid_can(#{ x: c.cup[0], y: 0.135, z: c.cup[1], w: 0.9, h: 0.03, color: "#1f1a48" });
        for b in c.blocks { let w = b[2] * 2.0 - 0.6; let d = b[3] * 2.0 - 0.6; solid_block(#{ x: b[0], y: 0.4, z: b[1], w: w, h: 0.66, d: d, round: 0.18, color: "#7a5fe0" }); solid_block(#{ x: b[0], y: 0.72, z: b[1], w: w * 0.8, h: 0.1, d: d * 0.7, round: 0.05, color: "#a893ff" }); }
        end_model();
    }
    solid_model("rink", #{ x: 0, y: 0, z: 0 });
    // A flag that stands behind the cup
    solid_can(#{ x: c.cup[0], y: 0.8, z: c.cup[1] - 0.5, w: 0.07, h: 1.4, color: "light" });
    solid_block(#{ x: c.cup[0] + 0.3, y: 1.3, z: c.cup[1] - 0.5, w: 0.55, h: 0.36, d: 0.04, round: 0.02, color: "good" });
    if c.way == () {
        if c.last != () { for i in 1..60 { let p = along(c.last, i * 0.45); if p[2] >= c.last.len() { break; } solid_ball(#{ x: p[0], y: 0.16, z: p[1], size: 0.1, color: "#8fa8c8" }); } }
        let way = bounce_way(c.blocks, c.from, c.angle / 57.29578, c.cup, 3).points;
        // As far as the first bounce and a little past it, or the whole way with help
        let first = distance(way[0][0], way[0][1], way[1][0], way[1][1]);
        let far = if c.help { 26.0 } else { first + 1.4 }; let i = 0;
        while i < 60 { i += 1; let d = i * 0.42 + (wave(1.0, 0) + 1.0) * 0.05; if d > far { break; } let p = along(way, d); if p[2] >= way.len() { break; } solid_ball(#{ x: p[0], y: 0.3, z: p[1], size: max(0.2 - d * 0.006, 0.09), color: "light", look: "glow" }); }
    }
    let p = if c.way == () { c.from } else { along(c.way.points, c.gone) };
    let sunk = c.way != () && c.way.home && this.won > 0.0;
    solid_goo(#{ name: "puck", x: p[0], y: if sunk { 0.0 } else { 0.13 }, z: p[1], size: if sunk { 0.62 } else { 0.74 }, color: "hero", mood: if this.won > 0.0 { "joy" } else if c.way != () { "surprised" } else { "happy" }, turn: if c.way == () { 180.0 - c.angle * 0.5 } else { 0 } });
}

/* ---- What's the same for every kind ---- */

fn start_over() {
    let c = this.c;
    switch this.kind {
        1 => { this.c.crates = c.first; this.c.you = c.from; this.c.past = []; this.c.walk = []; }
        6 => { this.c.line = [c.answer[0]]; }
        7 => { this.c.goos = c.first[0]; this.c.you = c.first[1]; this.c.hat = c.first[2]; this.c.past = []; this.c.show = (); }
        8 => { this.c.jars = c.first; this.c.past = []; this.c.picked = -1; this.c.way = (); }
        _ => {}
    }
    sound("back");
}
fn can_undo() { [1, 7, 8].contains(this.kind) && this.c.past.len() > 0 }
fn undo_one() {
    if !this.can_undo() || this.won > 0.0 { return false; }
    sound("back");
    switch this.kind { 1 => { let was = this.c.past.pop(); this.c.crates = was[0]; this.c.you = was[1]; this.c.walk = []; } 7 => this.undo_hat(), _ => { this.c.jars = this.c.past.pop(); this.c.picked = -1; this.c.way = (); } }
    true
}
fn help() {
    if this.won > 0.0 { return false; }
    this.helps += 1; this.moved = true; sound("idea");
    switch this.kind { 0 => this.help_shadow(), 1 => this.help_crate(), 2 => this.help_word(), 3 => this.help_pipes(), 4 => this.help_stack(), 5 => this.help_odd(), 6 => this.help_path(), 7 => this.help_hats(), 8 => this.help_pour(), 9 => this.help_echo(), 10 => this.help_bridge(), 11 => this.help_picture(), 12 => this.help_count(), _ => this.help_bank() }
    true
}

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.holding && fingers().len() == 0 { this.holding = false; if this.kind == 10 && this.c.phase == "grow" { this.c.phase = "ready"; this.c.long = 0.0; } }
    this.clock += seconds;
    if this.talk_frame(seconds) { return true; }
    if this.screen != "play" { return this.clock < 1.0; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    if this.won > 0.0 { this.won -= seconds; if this.won <= 0.0 { this.finish(); return true; } }
    else if this.moved { this.time += seconds; }
    switch this.kind {
        0 => if this.won == 0.0 { this.frame_shadow(seconds); }, 1 => this.frame_crate(seconds), 2 => { this.c.shown += seconds; }, 4 => this.frame_stack(seconds), 5 => this.frame_odd(seconds), 9 => this.frame_echo(seconds), 10 => this.frame_bridge(seconds),
        12 => if this.c.wait > 0.0 && this.won == 0.0 { this.c.wait -= seconds; if this.c.wait <= 0.0 { this.c.wait = 0.0; this.c.at += 1; this.c.out = []; } }, 13 => this.frame_bank(seconds), _ => {}
    }
    true
}

fn spots() {
    let h = view_height();
    if this.talking() { return talk_spots(); }
    switch this.screen {
        "home" => { let all = [#{ id: "today", x: 0.05, y: 0.985, w: 0.9, h: 0.145, label: "Today's challenge" }]; all += this.week_spots(1.2); all.push(#{ id: "list", x: 0.05, y: 1.375, w: 0.44, h: 0.1, label: "Practice" }); all.push(#{ id: "book", x: 0.51, y: 1.375, w: 0.44, h: 0.1, label: "The goos you've met" }); return all; }
        "list" => { let all = [#{ id: "home", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "Back" }]; for i in 0..14 { let b = list_box(i); b.id = "more" + i; b.label = kind(i).name + ", " + this.done[i] + " done"; all.push(b); } return all; }
        "book" => return [#{ id: "home", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "Back" }],
        "end" => { let all = this.end_spots(); if this.mode != "more" { all += this.week_spots(1.22); } return all; }
        _ => {}
    }
    let all = [#{ id: "home", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "Back" }];
    if this.won > 0.0 { return all; }
    all += this.kind_spots();
    all.push(#{ id: "help", x: 0.69, y: h - 0.16, w: 0.27, h: 0.125, label: "Help, which costs a star" });
    if [1, 6, 7, 8].contains(this.kind) { all.push(#{ id: "again", x: 0.365, y: h - 0.16, w: 0.27, h: 0.125, label: "Start it again" }); }
    if [1, 7, 8].contains(this.kind) { all.push(#{ id: "undo", x: 0.04, y: h - 0.16, w: 0.27, h: 0.125, label: "Take the last one back" }); }
    if this.kind == 2 { all.push(#{ id: "wipe", x: 0.04, y: h - 0.16, w: 0.27, h: 0.125, label: "Take a letter back" }); all.push(#{ id: "try", x: 0.365, y: h - 0.16, w: 0.27, h: 0.125, label: "Try this word" }); }
    all
}
// A spot around a point of the scene
fn spot_around(id, x, y, z, w, h, label) { let p = on_screen(x, y, z); #{ id: id, x: p.x - w / 2.0, y: p.y - h / 2.0, w: w, h: h, label: label } }
fn kind_spots() {
    let c = this.c; let all = [];
    this.look();
    switch this.kind {
        2 => for i in 0..c.letters.len() { let b = this.key_box(i); b.id = "k" + i; b.label = c.letters[i] + [", not in the word", ", in the word", ", found its place", ""][if this.letter_mark(c.letters[i]) < 0 { 3 } else { this.letter_mark(c.letters[i]) }]; all.push(b); },
        3 => for r in 0..c.size { for k in 0..c.size { let w = 0.94 / this.across(); all.push(spot_around("k" + (r * c.size + k), grid_x(k, c.size), 0.2, grid_x(r, c.size), w, w * 0.86, "Pipe in row " + (r + 1) + ", column " + (k + 1) + if c.wet[r][k] { ", with goo in it" } else { "" })); } },
        5 => { let round = c.rounds[c.at]; for i in 0..round.rows * round.cols { let p = this.odd_place(i); all.push(#{ id: "k" + i, x: p.x - 0.08, y: p.y - 0.075, w: 0.16, h: 0.15, label: "Goo " + (i + 1) }); } }
        7 => for i in reach(c.goos, c.you, c.hat, c.size) { let g = c.goos[i]; all.push(spot_around("k" + i, grid_x(g[1], c.size) * 1.25, 0.5, grid_x(g[0], c.size) * 1.25, 0.17, 0.17, "Goo in row " + (g[0] + 1) + ", column " + (g[1] + 1))); },
        8 => for i in 0..c.jars.len() { let p = this.jar_x(i); let says = if c.jars[i].len() == 0 { "empty" } else { "" }; for k in 0..c.jars[i].len() { says = content("pours")[c.jars[i][k]][2] + (if k > 0 { ", " } else { "" }) + says; } all.push(spot_around("k" + i, p[0], 1.1, p[1], 0.2, 0.3, "Jar " + (i + 1) + ": " + says)); },
        9 => for i in 0..c.count { let p = this.singer_place(i); all.push(spot_around("k" + i, p[0], 0.8, p[1], 0.3, 0.27, content("singers")[i][3])); },
        11 => for r in 0..c.size { for k in 0..c.size { let b = this.picture_box(r, k); b.id = "k" + (r * c.size + k); b.label = "Row " + (r + 1) + ", column " + (k + 1) + if c.on[r][k] { ", filled" } else { "" }; all.push(b); } },
        12 => for i in 0..4 { let b = this.option_box(i); b.id = "k" + i; b.label = "" + c.rounds[c.at].options[i] + " blocks"; all.push(b); },
        _ => {}
    }
    all
}
fn tap_kind(i) {
    switch this.kind {
        2 => this.type_letter(this.c.letters[i]), 3 => this.tap_pipe(i / this.c.size, i % this.c.size), 5 => this.tap_odd(i), 7 => this.take_hat(i), 8 => this.tap_jar(i), 9 => this.tap_echo(i),
        11 => this.tap_picture(i / this.c.size, i % this.c.size), 12 => this.tap_count(i), _ => false
    }
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id.starts_with("day") {
        let day = today() - 6 + parse_int(id.sub_string(3));
        if this.went(day) != () { return false; }
        sound("knock"); this.open_day(day); return "fresh";
    }
    if id.starts_with("more") { sound("tap"); this.open_more(parse_int(id.sub_string(4))); return "fresh"; }
    if id.starts_with("k") { if this.tap_kind(parse_int(id.sub_string(1))) { this.moved = true; return "keep"; } return false; }
    switch id {
        "today" => { sound("knock"); if this.went(today()) != () { this.screen = "list"; } else if this.mode == "today" && this.day == today() && this.c.len() > 0 && this.won == 0.0 { this.screen = "play"; } else { this.open_day(today()); } }
        "home" => { sound("tap"); if this.won > 0.0 { this.finish(); } this.holding = false; this.screen = "home"; this.clock = 0.0; }
        "list" => { sound("tap"); this.screen = "list"; }
        "book" => { sound("tap"); this.screen = "book"; }
        "on" => { sound("tap"); if this.mode == "more" { this.open_more(this.kind); return "fresh"; } this.screen = "list"; }
        "help" => { return if this.help() { "keep" } else { false }; }
        "undo" => { return if this.undo_one() { "keep" } else { false }; }
        "again" => { this.start_over(); }
        "wipe" => { if this.c.typed.len() == 0 { return false; } this.c.typed.pop(); sound("back"); }
        "try" => { this.moved = true; if !this.try_word() { this.say("Five letters first."); sound("bump"); } }
        _ => { return false; }
    }
    "keep"
}

fn free() { this.screen == "play" && !this.talking() && this.won == 0.0 }
fn square_at(x, y) { this.look(); let p = on_ground(x, y, 0.15); if p == () { return (); } let s = if this.kind == 1 { this.c.rows.len() } else { this.c.size }; [(p.z + (s - 1) / 2.0).round().to_int(), (p.x + (s - 1) / 2.0).round().to_int()] }
fn on_press(x, y) {
    if !this.free() { return false; }
    switch this.kind {
        0 => { this.c.grab = [x, y]; }
        1 => { this.c.grab = [x, y]; }
        4 => { this.moved = true; return this.drop_slab(); }
        6 => { this.moved = true; let at = this.square_at(x, y); if at != () { this.path_to(at[0], at[1]); } }
        10 => { this.moved = true; this.holding = true; this.c.keyed = ""; return this.grow_plank(); }
        13 => { if this.c.way != () { return false; } this.moved = true; this.c.aiming = true; this.aim_at(x, y); }
        _ => { return false; }
    }
    true
}
fn on_move(x, y) {
    if !this.free() { return false; }
    switch this.kind {
        0 => { if this.c.grab == () { return false; } let g = this.c.grab; this.moved = true; this.turn_thing((x - g[0]) * 210.0, (y - g[1]) * 160.0); this.c.grab = [x, y]; }
        6 => { let at = this.square_at(x, y); if at == () { return false; } return this.path_to(at[0], at[1]); }
        13 => { if !this.c.aiming || this.c.way != () { return false; } this.aim_at(x, y); }
        _ => { return false; }
    }
    true
}
fn on_release(x, y) {
    if this.kind == 10 && this.holding { this.holding = false; return this.let_plank_go(); }
    if !this.free() { return false; }
    switch this.kind {
        0 => { this.c.grab = (); return true; }
        1 => {
            let g = this.c.grab; this.c.grab = (); if g == () { return false; }
            this.moved = true; this.c.walk = [];
            let dx = x - g[0]; let dy = y - g[1];
            if max(abs(dx), abs(dy)) > 0.05 { return this.step_crate(if abs(dx) > abs(dy) { if dx > 0.0 { 1 } else { 3 } } else if dy > 0.0 { 2 } else { 0 }); }
            let at = this.square_at(x, y);
            return at != () && this.tap_crate(at[0], at[1]);
        }
        13 => { return if this.c.aiming { this.shoot() } else { false }; }
        _ => {}
    }
    false
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.screen != "play" { if key == "Escape" && this.screen != "home" { return this.on_spot("home"); } return false; }
    if key == "Escape" || key == "m" { return if this.kind == 2 && key == "m" { this.type_key(key) } else { this.on_spot("home") }; }
    if this.won > 0.0 || this.talking() { return false; }
    let act = key == " " || key == "Enter";
    let way = ["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft"].index_of(key);
    switch this.kind {
        0 => if way >= 0 { this.moved = true; this.turn_thing([0.0, 3.0, 0.0, -3.0][way], [-3.0, 0.0, 3.0, 0.0][way]); return true; },
        1 => if way >= 0 { this.moved = true; this.c.walk = []; return this.step_crate(way); },
        2 => { if key == "Backspace" { return this.on_spot("wipe"); } if this.type_key(key) { return true; } if key == "Enter" && this.c.typed.len() == 5 { return this.on_spot("try"); } }
        4 => if act { this.moved = true; return this.drop_slab(); },
        6 => if way >= 0 { this.moved = true; let at = this.c.line[this.c.line.len() - 1]; let d = ways()[way]; if !this.path_to(at[0] + d[0], at[1] + d[1]) { sound("bump"); } return true; },
        10 => if act { this.moved = true; this.holding = false; return if this.c.phase == "ready" { this.c.keyed = key; this.grow_plank() } else { true }; },
        13 => { if act { this.moved = true; return this.shoot(); } if way == 1 || way == 3 { this.moved = true; this.c.angle = limit(this.c.angle + if way == 1 { 1.0 } else { -1.0 }, -82.0, 82.0); return true; } }
        _ => {}
    }
    if this.kind == 2 { return false; }
    switch key { "h" => this.on_spot("help"), "z" | "Backspace" => if this.can_undo() { this.on_spot("undo") } else { false }, "r" => if [1, 6, 7, 8].contains(this.kind) { this.on_spot("again") } else { false }, _ => false }
}
fn type_key(key) { if key.len() == 1 && this.type_letter(key.to_upper()) { this.moved = true; true } else { false } }

/* ---- The demo ---- */

// Practice of a kind by chance, far from any the player will be given
fn watch_key() { this.shows = random(14); "" + this.shows }
fn watch_start() { this.hush(); this.open("more", 0, this.shows, random(2) == 0, 2000000 + random(900000000)); }
fn at_ground(x, y, z) { let p = on_screen(x, y, z); [p.x, p.y] }
fn next_press() {
    if this.screen == "end" { if this.end_seen != true { this.end_seen = true; return ["wait", 2.5]; } return "next"; }
    if this.won > 0.0 { return (); }
    if this.end_seen != false { this.end_seen = false; return ["wait", 1.8]; }
    let c = this.c; this.look();
    let tap = |i, aim, rest| #{ act: ["spot", "k" + i], aim: aim, rest: rest };
    switch this.kind {
        0 => {
            if this.shadow_fits() { return (); }
            let t = if c.turn > 180.0 { c.turn - 360.0 } else { c.turn }; let by = limit(-t / 210.0, -0.4, 0.4); let down = -c.tilt / 160.0;
            #{ act: ["pull", 0.5 - by / 2.0, 1.0 - down / 2.0, 0.5 + by / 2.0, 1.0 + down / 2.0], aim: 0.8, rest: 0.4 }
        }
        1 => {
            if c.walk.len() > 0 { return (); }
            if c.plan == () { let way = crates_way(c.rows, c.crates, c.you, 20000); if way == "looking" { return (); } if type_of(way) == "string" { return "next"; } this.c.plan = way; }
            let p = this.c.plan[0]; let d = ways()[p[2]]; let to = [p[0] - d[0], p[1] - d[1]]; let s = c.rows.len();
            // Behind the crate first, and then against it
            if c.you == to { to = [p[0], p[1]]; this.c.plan.remove(0); }
            #{ act: ["press"] + at_ground(grid_x(to[1], s), 0.15, grid_x(to[0], s)), aim: 0.45, rest: 0.2 }
        }
        2 => {
            if c.shown < 1.6 { return (); }
            if c.plan == () {
                // A word that all the tries so far allow, and not at once the right one
                let can = [];
                for line in content("words") { for w in line.split(" ") {
                    let fits = true;
                    for l in w { if !c.letters.contains("" + l) { fits = false; break; } }
                    for i in 0..c.tries.len() { if !fits || mark(w, c.tries[i]) != c.marks[i] { fits = false; break; } }
                    if fits && (w != c.word || c.tries.len() > 0) { can.push(w); }
                } }
                this.c.plan = if can.len() == 0 { c.word } else { can[random(can.len())] };
                return ["wait", 1.0];
            }
            let n = c.typed.len();
            if n < 5 { return tap.call(c.letters.index_of(c.plan.sub_string(n, 1)), 0.35, 0.12); }
            this.c.plan = ();
            #{ act: ["spot", "try"], aim: 0.4, rest: 0.3 }
        }
        3 => {
            // Piece after piece, from where the goo comes in
            let wrong = |i| turned(c.mask[i / c.size][i % c.size], c.turns[i / c.size][i % c.size] % 4) != c.mask[i / c.size][i % c.size];
            if c.plan != () && wrong.call(c.plan) { return tap.call(c.plan, 0.2, 0.15); }
            let best = -1; let least = 99;
            for i in 0..c.size * c.size { let far = abs(i / c.size - c.from[0]) + abs(i % c.size - c.from[1]); if far < least && wrong.call(i) { least = far; best = i; } }
            this.c.plan = best;
            tap.call(best, 0.6, 0.15)
        }
        4 => {
            // It comes over the one below, and that's when to let go
            let n = c.slabs.len(); let to = c.slabs[n - 1][n % 2]; let pace = c.pace * (2.6 + n * 0.12);
            let far = (to - c.at) * c.way; if far < 0.0 { far = (2.8 - c.at * c.way) + (2.8 - to * c.way); }
            if far / pace < 0.2 { return (); }
            #{ act: ["press", 0.5, 0.95], aim: far / pace, rest: 0.2 }
        }
        5 => { if c.wait > 0.0 { return (); } if c.plan != c.at { this.c.plan = c.at; return ["wait", 1.4]; } tap.call(c.rounds[c.at].odd, 0.9, 0.2) }
        6 => {
            // A stretch at a time, over squares that lead to all the others
            let n = c.line.len(); let act = ["pull"];
            for q in c.answer.extract(n - 1, 8) { act += at_ground(grid_x(q[1], c.size), 0.15, grid_x(q[0], c.size)); }
            #{ act: act, aim: 0.9, rest: 0.3 }
        }
        7 => {
            let next = hat_ways(c.goos, c.you, c.hat, c.size)[2][0];
            if c.show != next { this.c.show = next; return ["wait", 0.9]; }
            for i in 0..c.goos.len() { if c.goos[i][0] == next[0] && c.goos[i][1] == next[1] { return tap.call(i, 0.6, 0.6); } }
        }
        8 => {
            if c.way == () || c.way.len() == 0 { this.c.way = pour_way(c.jars, c.cap); if this.c.way == () { return "next"; } }
            let step = this.c.way[0];
            if c.picked < 0 { tap.call(step[0], 0.6, 0.15) } else { tap.call(step[1], 0.45, 0.5) }
        }
        9 => { if c.show >= 0 { return (); } tap.call(c.seq[c.at], 0.25, 0.25) }
        10 => {
            if c.phase == "grow" {
                // (Let go a little before, since it's asked ten times a second)
                let gap = c.gaps[c.at];
                return if c.long < gap[0] + gap[1] / 2.0 - 0.12 { () } else { #{ act: ["press", 0.5, 0.95], aim: 0.0, rest: 0.3 } };
            }
            if c.phase != "ready" { return (); }
            if !c.mark { this.c.mark = true; return ["wait", 0.9]; }
            #{ act: ["keep", 0.5, 0.95], aim: 0.6, rest: 0.0 }
        }
        11 => {
            // The line with the most in it that isn't done
            let best = (); let most = -1;
            for side in 0..2 { for i in 0..c.size {
                let sum = -1; for n in c.clues[side][i] { sum += n + 1; }
                if sum <= most { continue; }
                for k in 0..c.size { let r = if side == 0 { i } else { k }; let q = if side == 0 { k } else { i }; if c.answer[r][q] && !c.on[r][q] { best = [r * c.size + q, side * 10 + i]; most = sum; break; } }
            } }
            if c.plan != best[1] { this.c.plan = best[1]; return ["wait", 0.7]; }
            tap.call(best[0], 0.25, 0.1)
        }
        12 => { if c.wait > 0.0 { return (); } if c.plan != c.at { this.c.plan = c.at; return ["wait", 2.4]; } tap.call(c.rounds[c.at].options.index_of(c.rounds[c.at].total), 0.9, 0.2) }
        _ => {
            if c.way != () { return (); }
            this.c.help = true;
            let act = ["pull"];
            for i in 0..=8 { let a = c.answer * i / 8.0 / 57.29578; act += at_ground(c.from[0] + sin(a) * 2.3, 0.3, c.from[1] - cos(a) * 2.3); }
            #{ act: act, aim: 0.9, rest: 0.4 }
        }
    }
}

/* ---- Drawing ---- */

fn tiles() { content("yards")[if this.screen == "home" || this.screen == "book" { weekday(today()) } else if this.mode == "more" { this.kind % 6 } else { weekday(this.day) }] }
fn across() { switch this.kind { 1 => this.c.rows.len() + 0.2, 3 => this.c.size + 1.5, 6 => this.c.size + 1.4, 7 => this.c.size * 1.25 + 1.3, 8 => if this.c.jars.len() > 4 { 6.8 } else { 7.2 }, 13 => 7.6, 5 => if this.hard { 7.6 } else { 6.6 }, _ => 7.0 } }
fn look() {
    let far = this.across() * 1.72;
    if this.screen != "play" { far = 12.0; }
    // (Higher up for the rink, which is long, and lower for jars)
    if this.screen == "play" {
        switch this.kind {
            0 => { camera(0, 3.0, 12.2, 0, 1.68, 0, 28); return; }
            4 => { let up = glide("up", max(this.c.slabs.len() * 0.42 - 1.6, 0.0)); camera(6.2, up + 7.2, 8.9, 0, up + 0.5, 0, 34); return; }
            10 => { let x = glide("bridge cam", this.island(this.c.at)[1] + 1.3); camera(x - 0.8, 5.2, 19.5, x, 0.8, 0, 27); return; }
            12 => { camera(8.6, 10.6, 10.4, 0, 0.75, 0, 34); return; }
            _ => {}
        }
    }
    if this.kind == 8 { camera(0, far * 0.62, far * 0.78, 0, 0.7, 0.1, 34); }
    else if this.kind == 13 { camera(0, far * 0.9, far * 0.44, 0, 0, 0.1, 34); }
    else { camera(0, far * 0.81, 0.15 + far * 0.6, 0, 0, 0.15, 34); }
}
// The clearing where every challenge is, which looks different each day of the week
fn draw_yard() {
    let t = this.tiles();
    sky(t.sky[0], t.sky[1]); haze(t.sky[1], 34, 70); sunlight(t.sun[0], t.sun[1], t.sun[2], t.sun[3]);
    let name = "yard " + t.name;
    if model(name) {
        solid_block(#{ x: 0, y: -0.62, z: -6, w: 90, h: 1, d: 90, color: t.ground, look: t.ground_look });
        solid_can(#{ x: 0, y: -0.06, z: 0, w: 11.6, h: 0.16, round: 0.06, color: t.edge });
        solid_can(#{ x: 0, y: -0.02, z: 0, w: 11.0, h: 0.16, round: 0.05, color: mix(t.floor, t.edge, 0.45) });
        // It's paved in rings, each stone a shade of its own
        solid_can(#{ x: 0, y: 0.05, z: 0, w: 1.2, h: 0.06, round: 0.03, color: mix(t.floor, t.edge, 0.2) });
        for ring in 0..5 {
            let r = 1.12 + ring * 0.94; let n = (r * 5.6).round().to_int(); let wide = 6.28318 * r / n - 0.07;
            for i in 0..n { let a = (i + luck(ring + 3)) * 6.28318 / n; solid_block(#{ x: sin(a) * r, y: 0.05, z: cos(a) * r, w: wide, h: 0.06, d: 0.86, turn: a * 57.29578, round: 0.03, color: mix(t.floor, t.edge, luck(ring * 31 + i) * 0.3) }); }
        }
        for i in 0..34 {
            let a = i * 2.399; let r = 8.0 + luck(i * 3 + 1) * 9.0; let x = sin(a) * r; let z = cos(a) * r - 2.0;
            if z > 5.0 { continue; }
            let s = 0.8 + luck(i + 9) * 0.7;
            if i % 4 == 3 { solid_ball(#{ x: x, y: 0.0, z: z, w: s * 1.5, h: s * 1.1, d: s * 1.3, color: "#9a94a8", look: "rock" }); }
            else if t.name == "beach" { solid_can(#{ x: x, y: s * 1.1, z: z, w: 0.3, h: s * 2.4, top: 0.6, color: "#c98f5a", look: "wood" }); for k in 0..6 { solid_ball(#{ x: x + sin(k * 1.05) * s * 0.8, y: s * 2.2, z: z + cos(k * 1.05) * s * 0.8, w: s * 1.5, h: 0.16, d: 0.4, turn: k * 60 - 90, roll: -18, color: t.leaf }); } }
            else { solid_tree(#{ x: x, y: -0.1, z: z, w: s * 2.0, h: s * 2.9, color: t.leaf, trunk: "#9a6a48", seed: i + 1, kind: if t.name == "snow" { "pine" } else { "leafy" } }); }
        }
        for i in 0..40 { let a = i * 1.7; let r = 6.0 + luck(i + 50) * 2.4; solid_ball(#{ x: sin(a) * r, y: 0.02, z: cos(a) * r, size: 0.2 + luck(i) * 0.14, color: t.flowers[i % 3] }); }
        end_model();
    }
    solid_model(name, #{ x: 0, y: 0, z: 0 });
    if t.lamps { for x in [-5.6, 5.6] { solid_can(#{ x: x, y: 0.9, z: -4.5, w: 0.14, h: 1.8, color: "#4a4270" }); solid_ball(#{ x: x, y: 2.0, z: -4.5, size: 0.6, color: "#ffd98a", look: "glow" }); } }
}

fn draw() {
    switch this.screen {
        "home" => this.draw_home(),
        "list" => this.draw_list(),
        "book" => this.draw_book(),
        "end" => this.draw_end(),
        _ => this.draw_play()
    }
    this.draw_talk();
}
fn draw_play() {
    let h = view_height();
    // (Some have a camera or a place of their own, and draw it first)
    if [1, 3, 5, 6, 7, 8, 9, 13].contains(this.kind) { this.look(); this.draw_yard(); }
    // Whoever brought it looks on from behind, with Latch
    let deep = switch this.kind { 1 => this.c.rows.len(), 3 | 6 => this.c.size, 7 => this.c.size * 1.25, 8 => if this.c.jars.len() > 4 { 5.0 } else { 1.8 }, 5 => this.c.rounds[this.c.at].rows * 1.3, 9 => 5.0, _ => 0 };
    if deep > 0 {
        let v = this.visitor(); let z = deep * -0.5 - 0.95;
        solid_goo(#{ name: "looks on", x: if this.mode == "more" { 0.0 } else { -1.1 }, y: 0.06, z: z, size: 1.15, color: v.color, wears: v.wears, eyes: v.eyes, mood: if this.won > 0.0 { "joy" } else { "happy" } });
        if this.mode != "more" { solid_goo(#{ name: "latch", x: 1.1, y: 0.06, z: z, size: 0.85, color: "latch", wears: ["bow_tie"], turn: -12, mood: if this.won > 0.0 { "joy" } else { "happy" } }); }
    }
    switch this.kind { 0 => this.draw_shadow(), 1 => this.draw_crate(), 2 => this.draw_word(), 3 => this.draw_pipes(), 4 => this.draw_stack(), 5 => this.draw_odd(), 6 => this.draw_path(), 7 => this.draw_hats(), 8 => this.draw_pour(), 9 => this.draw_echo(), 10 => this.draw_bridge(), 11 => this.draw_picture(), 12 => this.draw_count(), _ => this.draw_bank() }
    if this.talking() { return; }
    rect(0.03, 0.03, 0.12, 0.12, 0.04, paint("shade")); plain_sign("arrow", 0.058, 0.058, 0.064, 0.064, "light", 180);
    // Who brought it, and what to do
    let who = this.visitor();
    rect(0.17, 0.03, 0.8, 0.12, 0.045, paint("shade"));
    text_left(if this.mode == "more" { kind(this.kind).name } else { date_of(this.day).name }, 0.31, 0.065, 0.036, "star");
    let how = if this.kind == 0 && this.hard { "Turn and tip it until the shadow fits." } else { kind(this.kind).how };
    text_left(how, 0.31, 0.113, min(0.043, 1.18 / how.len()), "light");
    dressed("visitor", who, 0.18, 0.03, 0.115, if this.won > 0.0 { "joy" } else { "happy" });
    if this.says_time > 0.0 { hint(this.says, if this.kind == 2 { 0.17 } else { h - 0.215 }); }
    if this.won > 0.0 { return; }
    for s in this.spots() {
        let mid = s.x + s.w / 2.0;
        switch s.id {
            "help" | "undo" | "again" | "wipe" | "try" => {
                let off = (s.id == "undo" && !this.can_undo()) || (s.id == "wipe" && this.c.typed.len() == 0) || (s.id == "try" && this.c.typed.len() < 5);
                draw_button(s, switch s.id { "help" => "Help", "undo" => "Undo", "again" => "Again", "wipe" => "Back", _ => "Try it" }, if s.id == "help" { paint("button") } else if s.id == "try" { paint("good") } else { "#4a4270" }, !off);
            }
            _ => {}
        }
    }
    if !this.moved && this.says_time <= 0.0 && kind(this.kind).first != "" { hint(if this.kind == 0 && this.hard { "Slide a finger any way" } else { kind(this.kind).first }, h - 0.215); }
}

/* ---- The front door, the goos you've met, and practice ---- */

// Somebody flat, with small pictures of what they wear
fn dressed(name, g, x, y, size, mood) {
    goo(#{ name: name, x: x + size * 0.05, y: y + size * 0.1, size: size * 0.9, color: g.color, eyes: g.eyes, mood: mood, clear: 0.4 });
    for w in g.wears {
        switch w {
            "cape" => {}
            "flower" => worn_picture(w, x + size * 0.68, y + size * 0.48, size * 0.36, ""),
            "scarf" | "bow_tie" => worn_picture(w, x + size * 0.3, y + size * 0.7, size * 0.4, ""),
            "glasses" | "sunglasses" | "monocle" => worn_picture(w, x + size * 0.22, y + size * 0.27, size * 0.56, ""),
            "moustache" => worn_picture(w, x + size * 0.31, y + size * 0.5, size * 0.38, ""),
            "headphones" => worn_picture(w, x + size * 0.1, y + size * 0.02, size * 0.8, ""),
            _ => worn_picture(w, x + size * 0.27, y - size * 0.13, size * 0.46, "")
        }
    }
}
fn draw_goo_of(day, name, x, y, size, mood) { dressed(name, goo_of(day), x, y, size, mood); }
fn week_spots(y) { let all = []; let now = today(); for i in 0..7 { let day = now - 6 + i; if this.went(day) == () && (i < 6 || this.screen != "home") && this.album.len() + i > 0 { all.push(#{ id: "day" + i, x: 0.04 + i * 0.1314, y: y - 0.005, w: 0.1314, h: 0.15, label: "Play " + date_of(day).name }); } } all }
// The last seven days. One that wasn't played sleeps, and can be woken up until it's a week old
fn draw_days(y) {
    let now = today();
    rect(0.03, y - 0.015, 0.94, 0.165, 0.045, paint("shade"));
    for i in 0..7 {
        let day = now - 6 + i; let got = this.went(day); let x = 0.04 + i * 0.1314;
        if i == 6 { rect(x, y - 0.006, 0.128, 0.147, 0.035, "#ffffff28"); }
        if got != () { this.draw_goo_of(day, "week" + day, x + 0.012, y - 0.006, 0.106, if got[1] == 3 { "joy" } else { "happy" }); }
        else { goo(#{ name: "week" + day, x: x + 0.012, y: y - 0.006, size: 0.106, color: "#9a96b4", mood: if i == 6 { "happy" } else { "asleep" }, clear: 0.9 }); }
        text(if i == 6 { "Today" } else { date_of(day).weekday.sub_string(0, 3) }, x + 0.065, y + 0.122, 0.035, "light");
    }
}
fn draw_home() {
    let day = today(); let t = this.tiles(); let who = goo_of(day); let done = this.went(day) != ();
    camera(0, 3.5, 11.8, 0, 1.05, 0, 31);
    sky(t.sky[0], t.sky[1]); haze(t.sky[1], 26, 60); sunlight(t.sun[0], t.sun[1], t.sun[2], t.sun[3]);
    if model("home" + weekday(day)) {
        solid_block(#{ x: 0, y: -0.6, z: -4, w: 80, h: 1, d: 60, color: t.ground, look: t.ground_look });
        // A house in a hill, with a round door
        solid_ball(#{ x: 0, y: -0.3, z: -3.6, w: 10.5, h: 9.4, d: 7, color: t.ground, look: if t.ground_look == "grass" { "grass" } else { "plain" } });
        solid_can(#{ x: 0, y: 1.75, z: -0.35, w: 4.5, h: 0.9, tilt: 90, round: 0.12, color: t.edge, look: "stone" });
        solid_can(#{ x: 0, y: 1.75, z: 0.1, w: 3.7, h: 0.3, tilt: 90, round: 0.08, color: "#d6506e" });
        solid_can(#{ x: 0, y: 1.75, z: 0.22, w: 3.1, h: 0.2, tilt: 90, round: 0.06, color: "#ef7490" });
        solid_can(#{ x: 0, y: 2.55, z: 0.33, w: 0.95, h: 0.1, tilt: 90, round: 0.04, color: "#fff0b8", look: "glow" });
        solid_block(#{ x: 0, y: 2.55, z: 0.4, w: 0.95, h: 0.07, d: 0.05, color: "#d6506e" }); solid_block(#{ x: 0, y: 2.55, z: 0.4, w: 0.07, h: 0.95, d: 0.05, color: "#d6506e" });
        solid_ball(#{ x: 1.15, y: 1.55, z: 0.42, size: 0.26, color: "star" });
        solid_block(#{ x: 0, y: -0.02, z: 1.0, w: 5.2, h: 0.24, d: 2.0, round: 0.1, color: t.edge, look: "stone" });
        solid_block(#{ x: 0, y: 0.13, z: 1.15, w: 2.6, h: 0.08, d: 1.2, round: 0.04, color: "#6d5bd0" });
        for i in 0..4 { solid_can(#{ x: sin(i * 1.7) * 0.4, y: -0.1, z: 3.0 + i * 1.3, w: 1.5, h: 0.14, round: 0.06, color: t.floor }); }
        // Lamps, pots, and a letterbox
        for s in [-1, 1] {
            solid_ball(#{ x: s * 2.75, y: 3.3, z: 0.25, size: 0.52, color: "#ffe09a", look: "glow" }); solid_can(#{ x: s * 2.75, y: 3.62, z: 0.25, w: 0.42, h: 0.14, top: 0.4, color: "#4a4270" });
            solid_can(#{ x: s * 2.15, y: 0.4, z: 1.05, w: 0.85, h: 0.65, top: 1.25, round: 0.06, color: "#ff9f5a" });
            for k in 0..5 { solid_ball(#{ x: s * 2.15 + sin(k * 1.26) * 0.26, y: 0.95 + (k % 2) * 0.16, z: 1.05 + cos(k * 1.26) * 0.26, size: 0.36, color: t.flowers[k % 3] }); }
            solid_tree(#{ x: s * 5.0, y: -0.1, z: -2.0, w: 3.0, h: 4.4, color: t.leaf, trunk: "#9a6a48", seed: s + 5 });
        }
        solid_can(#{ x: 3.25, y: 0.5, z: 2.1, w: 0.14, h: 1.2, color: "light" }); solid_block(#{ x: 3.25, y: 1.25, z: 2.1, w: 0.62, h: 0.5, d: 0.85, round: 0.16, color: "hero" }); solid_block(#{ x: 3.25, y: 1.25, z: 2.54, w: 0.4, h: 0.05, d: 0.03, color: "ink" });
        // A chimney
        solid_block(#{ x: 1.7, y: 4.6, z: -3.0, w: 0.8, h: 1.5, d: 0.8, round: 0.06, color: t.edge, look: "stone" });
        end_model();
    }
    solid_model("home" + weekday(day), #{ x: 0, y: 0, z: 0 });
    solid_goo(#{ name: "guest", x: 0, y: 0.17, z: 1.35, size: 1.85, color: who.color, wears: who.wears, marks: who.marks, mark: "light", eyes: who.eyes, mood: if done { "joy" } else { "happy" } });
    solid_goo(#{ name: "latch", x: -1.72, y: 0.1, z: 2.1, size: 0.95, color: "latch", wears: ["bow_tie"], turn: 28, mood: "happy" });
    if this.talking() { return; }
    rect(0.05, 0.03, 0.9, 0.125, 0.05, paint("shade"));
    text(date_of(day).weekday + ", " + date_of(day).name, 0.5, 0.068, 0.046, "light");
    text(if done { who.name + " says thanks!" } else { who.name + " is at the door" }, 0.5, 0.12, 0.041, "star");
    if this.album.len() > 0 { badge("sun", "star", "Streak: " + this.streak_words(), 0.05, 0.17, 0.42); }
    for s in this.spots() {
        switch s.id {
            "today" => {
                rect(s.x, s.y, s.w, s.h, 0.05, if done { "good" } else { paint("button") });
                let on = !done && this.mode == "today" && this.day == day && this.c.len() > 0;
                sign(if done { "check" } else { "sun" }, s.x + 0.045, s.y + 0.029, 0.087, 0.087, "star");
                let words = if done { "Done! Play some more" } else if on { "Go on with today's" } else { "Open the door" };
                text(words, s.x + 0.51, s.y + 0.054, fits(words, 0.68, 0.063), "light");
                text(if done { "The next goo knocks tomorrow" } else if is_hard(day) { "A weekend one, a bit harder" } else { "A small challenge from " + who.name }, s.x + 0.51, s.y + 0.111, 0.036, "light");
            }
            "list" => draw_button(s, "Practice", "#6d5bd0", true),
            "book" => draw_button(s, "Goos met", "#6d5bd0", true),
            _ => {}
        }
    }
    this.draw_days(1.2);
}

fn list_box(i) { #{ x: 0.04 + (i % 2) * 0.47, y: 0.2 + (i / 2) * 0.18, w: 0.45, h: 0.165 } }
fn draw_back() { this.look(); this.draw_yard(); plain_rect(-2.0, -0.6, 5.0, 3.0, "#1a154066"); rect(0.03, 0.03, 0.12, 0.12, 0.04, paint("shade")); plain_sign("arrow", 0.058, 0.058, 0.064, 0.064, "light", 180); }
fn draw_list() {
    this.draw_back();
    rect(0.17, 0.03, 0.8, 0.12, 0.045, paint("shade")); text("Practice, as much as you like", 0.57, 0.092, 0.048, "light");
    for i in 0..14 {
        let b = list_box(i); let k = kind(i);
        rect(b.x, b.y, b.w, b.h, 0.04, "#fffdf8f0");
        rect(b.x + 0.012, b.y + 0.0125, 0.12, 0.14, 0.03, mix(k.color, "#ffffff", 0.55));
        dressed("list" + i, #{ color: k.color, eyes: "round", wears: [k.wears] }, b.x + 0.017, b.y + 0.03, 0.11, "happy");
        text_left(k.name, b.x + 0.145, b.y + 0.057, fits(k.name, 0.3, 0.043), "ink");
        text_left(k.game, b.x + 0.145, b.y + 0.1, fits(k.game, 0.27, 0.034), "#6d6286");
        for s in 0..min(this.done[i], 5) { plain_sign("star", b.x + 0.145 + s * 0.034, b.y + 0.122, 0.03, 0.03, "#f0a800"); }
    }
}
// Everybody who knocked in the last four weeks, and how many there were in all
fn draw_book() {
    this.draw_back();
    let n = this.album.len();
    rect(0.17, 0.03, 0.8, 0.12, 0.045, paint("shade")); text(if n == 0 { "Nobody yet. Open the door!" } else { "You've met " + n + (if n == 1 { " goo" } else { " goos" }) }, 0.57, 0.092, 0.052, "light");
    let now = today(); let monday = now - weekday(now);
    for w in 0..5 {
        let first = monday - w * 7; let y = 0.19 + w * 0.255; let full = this.week_count(first) == 7;
        rect(0.03, y, 0.94, 0.235, 0.045, if full { "#fff0b8f2" } else { "#fffdf8e8" });
        text_left(if w == 0 { "This week" } else if w == 1 { "Last week" } else { "Week of " + date_of(first).name }, 0.06, y + 0.036, 0.038, "ink");
        if full { text_right("The whole week!", 0.88, y + 0.036, 0.038, "#8a5a00"); sign("star", 0.895, y + 0.012, 0.05, 0.05, "star"); }
        for i in 0..7 {
            let day = first + i; let got = this.went(day); let x = 0.045 + i * 0.1305;
            if got != () { this.draw_goo_of(day, "book" + day, x + 0.008, y + 0.062, 0.112, "happy"); for s in 0..got[1] { plain_sign("star", x + 0.065 + (s - got[1] / 2.0) * 0.032, y + 0.19, 0.03, 0.03, "#f0a800"); } }
            else { dent(x + 0.014, y + 0.075, 0.1, 0.1, 0.04, "#2b234022"); text(if day > now { "" } else { "zz" }, x + 0.064, y + 0.125, 0.04, "#6d6286"); }
        }
    }
}

/* ---- The end of a challenge ---- */

fn end_spots() { let y = if this.mode == "more" { 1.13 } else { 1.05 }; [#{ id: "on", x: 0.48, y: y, w: 0.44, h: 0.125, label: if this.mode == "more" { "Another one" } else { "Practice" } }, #{ id: "home", x: 0.08, y: y, w: 0.37, h: 0.125, label: "Home" }] }
fn draw_end() {
    let who = this.visitor(); let k = kind(this.kind); let y = if this.mode == "more" { 0.28 } else { 0.2 };
    this.look(); this.draw_yard(); plain_rect(-2.0, -0.6, 5.0, 3.0, "#1a154040");
    rect(0.04, y, 0.92, 1.0, 0.07, paint("shade")); rect(0.06, y + 0.02, 0.88, 0.96, 0.055, paint("panel"));
    let title = if this.stars == 3 { "Wonderful!" } else if this.stars == 2 { "Nicely done!" } else if demo() { "Done!" } else { "You did it!" };
    text(title, 0.5, y + 0.09, 0.085, "good");
    for i in 0..3 { let g = (if i < this.stars { grow("end star" + this.turn + i) } else { 1.0 }) * [0.13, 0.16, 0.13][i]; sign("star", 0.5 + (i - 1) * 0.16 - g / 2.0, y + 0.215 - g / 2.0 - (if i == 1 { 0.012 } else { 0.0 }), g, g, if i < this.stars { "star" } else { "#8a86a050" }); }
    dressed("end goo", who, 0.1, y + 0.32, 0.27, "joy");
    let lines = if this.mode == "more" { content("thanks") } else if weekday(this.day) == 6 { content("king_thanks") } else { content("thanks") };
    let says = lines[(this.day + this.tries[this.kind]) % lines.len()];
    rect(0.385, y + 0.335, 0.51, 0.2, 0.05, "#ece7ff"); triangle(0.365, y + 0.41, 0.05, 0.045, "#ece7ff");
    text(who.name, 0.64, y + 0.372, fits(who.name, 0.46, 0.04), "#5a46b8");
    text_box(says, 0.405, y + 0.395, 0.47, 0.125, 0.043, "ink");
    text("In " + minutes(this.time) + (if this.helps > 0 { ", with a little help" } else { "" }), 0.5, y + 0.635, 0.048, "ink");
    // Which game it's from
    rect(0.1, y + 0.685, 0.8, 0.125, 0.04, mix(k.color, "#ffffff", 0.72));
    text("More like this", 0.5, y + 0.722, 0.036, "#5c5470"); text(k.game, 0.5, y + 0.774, 0.055, "ink");
    let b = this.end_spots();
    draw_button(b[0], if this.mode == "more" { "Another one" } else { "Practice" }); draw_button(b[1], "Home", "#6d5bd0", true);
    if this.mode != "more" { this.draw_days(1.255); badge("sun", "star", "Streak: " + this.streak_words(), 0.29, 0.075, 0.42); }
}

/* ---- What's said ---- */

fn status() {
    if this.screen != "play" { return ""; }
    let c = this.c;
    kind(this.kind).how + switch this.kind {
        1 => { let n = 0; for k in c.crates { if this.letter(k[0], k[1]) == "x" { n += 1; } } " " + n + " of " + c.crates.len() + " home." }
        3 => { let n = 0; for row in c.wet { for w in row { if w { n += 1; } } } " Goo in " + n + " of " + c.size * c.size + "." }
        6 => " " + (c.answer.len() - c.line.len()) + " to go.", 7 => " " + c.goos.len() + " left.", _ => ""
    }
}
fn finished() { false }
fn today_over() { this.screen == "end" && this.mode == "today" && this.day == today() }
fn share() {
    let day = if this.mode == "today" || this.mode == "late" { this.day } else { today() }; let got = this.went(day);
    if got == () { return ""; }
    let stars = ""; for i in 0..3 { stars += if i < got[1] { "⭐" } else { "▫️" }; }
    let words = "Goo of the Day, " + date_of(day).name + "\n" + stars + " in " + minutes(got[2]);
    if this.streak_now() > 1 { words += "\n🔥 " + this.streak_words() + " in a row"; }
    words
}
