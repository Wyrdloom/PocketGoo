// King for a Day. A visit in `content.visits` has who comes (w), what they say (s), and what no (n) and yes (y) do, each
// [words, what comes of it, [fun, rest, food, order], then]. `then` is "goose 2y@5" for a visit that comes that many later,
// or "*goose knight" for a memory. `pool` has the visits that stand alone, and `stories` where each longer one begins.
// Moods go from 0 to 20. The golden middle is 6 to 14, and a day ends early at 0 or 20.

fn theme() { #{ star: "gold", gold: "gold", good: "good", bad: "bad", button: "button" } }
fn a_day() { 10 }
fn most() { 20 }
fn mood_names() { ["Fun", "Rest", "Food", "Order"] }
fn mood_keys() { ["fun", "rest", "food", "order"] }
fn mood_signs() { ["star", "moon", "leaf", "shield"] }
fn is_golden(v) { v >= 6 && v <= 14 }

fn start(puzzle) {
    let game = #{
        v: 1, day: 1, came: 0, total: 0, moods: [10, 10, 10, 10], now: #{}, now_id: "", next_id: "", next_who: "tuck", phase: "visit", said_back: "", side: "", left: 0.0, long: 1.0,
        seen: #{}, due: [], open: [], found: [], fresh: [], stars: [], muddles: 0, muddle: "", week: "", time: 0.0, walk: 0.0, lean: 0.0, grab: (), focus: "", page: -1, look: "", got: "",
        talk: [], said: 0, quiet: 0.0, told: []
    };
    let pool = content("pool");
    game.next_id = pool[random(pool.len())]; game.next_who = content("visits")[game.next_id].w;
    game.bring();
    game.tell("start");
    game
}

/* ---- Who comes, and when ---- */

fn weather() { let all = content("weather"); if this.day == 1 { all[0] } else { all[(luck(this.day * 7 + 3) * all.len()).to_int() % all.len()] } }
// The one who's waiting comes in, and somebody new joins the line
fn bring() {
    let all = content("visits");
    this.now_id = this.next_id; this.now = all[this.now_id];
    this.seen[this.now_id] = this.total + 1;
    this.next_id = this.choose(all); this.next_who = all[this.next_id].w;
    this.phase = "visit"; this.walk = 0.0; this.lean = 0.0; this.grab = (); this.side = ""; this.focus = ""; this.got = "";
}
fn choose(all) {
    let best = -1;
    for i in 0..this.due.len() { if this.due[i][1] <= this.total + 1 && (best < 0 || this.due[i][1] < this.due[best][1]) { best = i; } }
    if best >= 0 { let id = this.due[best][0]; this.due.remove(best); if id != this.now_id { return id; } }
    // A new story every third visit or so, as long as few are going on: those never told first, then those with an end to find
    if this.open.len() < 4 && this.total % 3 == 1 {
        let least = 99; let from = [];
        for s in content("stories") {
            if this.open.contains(s[0]) { continue; }
            let ends = 0; for m in this.found { if this.story_of(m) == s[0] { ends += 1; } }
            if ends < 2 && ends < least { least = ends; from = []; }
            if ends == least && ends < 2 { from.push(s); }
        }
        if from.len() > 0 { let s = from[random(from.len())]; this.open.push(s[0]); return s[1]; }
    }
    // Then somebody who hasn't come for the longest time
    let pool = []; for id in content("pool") { if id != this.now_id { pool.push([this.seen[id] ?? 0, id]); } }
    let old = pool.filter(|p| p[0] == 0);
    if old.len() == 0 { pool.sort(|a, b| a[0] - b[0]); old = pool.extract(0, 20); }
    old[random(old.len())][1]
}
// Which story a memory ends, by its first word, or the odd ones by name
fn story_of(memory) { let word = memory.split(" ")[0]; switch word { "dragon" => "egg", "mumble" => "under", "king" => "lunch", _ => word } }

/* ---- Answers ---- */

fn answer(side) {
    if this.phase != "visit" || this.walk < 0.5 { return false; }
    let a = this.now[side];
    this.side = side; this.said_back = a[1]; this.phase = "reply"; this.grab = ();
    this.long = 1.6 + a[1].len() * 0.05; this.left = this.long;
    for i in 0..4 { this.moods[i] = limit(this.moods[i] + a[2][i], 0, most()); }
    sound(if side == "y" { "yes" } else { "no" });
    this.total += 1; this.came += 1;
    if a.len() > 3 {
        if a[3].starts_with("*") { let id = a[3].sub_string(1); this.remember(id); let i = this.open.index_of(this.story_of(id)); if i >= 0 { this.open.remove(i); } }
        else { let p = a[3].split("@"); this.due.push([p[0], this.total + p[1].parse_int()]); }
    }
    if this.came % 3 == 0 && this.day > 1 { let w = this.weather(); if w[2] >= 0 { this.moods[w[2]] = limit(this.moods[w[2]] + w[3], 0, most()); } }
    // A mood that ran out or boiled over ends the day, and so does sunset. What was won is kept from now on
    for i in 0..4 { if this.muddle == "" && (this.moods[i] <= 0 || this.moods[i] >= most()) { this.muddle = (if this.moods[i] <= 0 { "low " } else { "high " }) + mood_keys()[i]; } }
    if this.muddle != "" || this.came >= a_day() {
        this.stars.push(if this.muddle != "" { 1 } else { this.golden_stars() });
        if this.muddle != "" { this.muddles += 1; this.remember(this.muddle); sound("muddle"); }
        if this.day % 5 == 0 { this.end_week(); }
    } else { for v in this.moods { if v <= 3 || v >= most() - 3 { sound("warn"); break; } } }
    true
}
fn golden_stars() { let n = 0; for v in this.moods { if is_golden(v) { n += 1; } } max(n - 1, 1) }
fn remember(id) {
    if this.found.contains(id) { return; }
    // Some stories have somebody come by again later
    if id.starts_with("ghost") { this.due.push(["quiet", this.total + 8]); } else if id.starts_with("mumble") { this.due.push(["custard", this.total + 6]); }
    this.found.push(id); this.fresh.push(id); this.got = id;
    sound("memory"); burst(0.5, 0.62, "gold", 26);
}
fn end_week() {
    let got = 0; for i in 0..5 { got += this.stars[this.stars.len() - 1 - i]; }
    let top = 0; for i in 1..4 { if this.moods[i] > this.moods[top] { top = i; } }
    this.week = if this.muddles >= 3 { "week muddle" } else if got >= 13 { "week golden" } else { "week " + mood_keys()[top] };
    this.muddles = 0;
}

fn move_on() {
    if this.phase != "reply" { return; }
    if this.muddle != "" || this.came >= a_day() { this.sunset(); return; }
    this.bring(); sound("come");
}
fn sunset() {
    this.phase = "evening"; this.walk = 0.0;
    sound("won");
    let all = content("evenings");
    if this.muddle == "" { this.say_lines(all[if this.day <= all.len() { this.day - 1 } else { (luck(this.day) * all.len()).to_int() % all.len() }]); }
    else { this.say_lines([["king", ["I heard a noise, so I came down. Is it always like this? It's marvelous.", "Never mind. We'll tidy up tomorrow. Is there any soup?", "In my day it went wrong as well, but nobody ever laughed about it."][this.day % 3]]]); }
}
fn next_day() {
    if this.phase == "evening" && this.week != "" { this.phase = "week"; this.remember(this.week); sound("won"); return; }
    this.day += 1; this.came = 0; this.fresh = []; this.week = "";
    for i in 0..4 { this.moods[i] = if this.muddle != "" { 10 } else { 10 + (this.moods[i] - 10) / 2 }; }
    this.muddle = "";
    if this.day == 3 { this.due.push(["chair", this.total + 3]); } else if this.day == 7 { this.due.push(["hello", this.total + 3]); }
    this.bring();
}

fn on_frame(seconds) {
    this.time += seconds;
    if this.talk_frame(seconds) { return true; }
    let step = min(seconds, 0.05);
    this.walk = min(this.walk + step * 1.5, 1.0);
    // (Somebody kept while a finger leaned them opens with none)
    if this.grab != () && fingers().len() == 0 { this.grab = (); }
    // Let go of, whoever leans comes back to the middle
    if this.grab == () && this.lean != 0.0 { this.lean *= exp(-9.0 * step); if abs(this.lean) < 0.01 { this.lean = 0.0; } }
    if this.phase == "reply" && this.page < 0 { this.left -= step; if this.left <= 0.0 { this.move_on(); } }
    true
}

/* ---- The demo ---- */

// The end of a week, with a few memories in the album already
fn watch_start() {
    this.hush();
    this.day = 4; this.total = 30; this.stars = [3, 2, 3];
    for m in shuffled(content("memories")).extract(0, 9) { this.found.push(m.id); }
}
// How well an answer leaves the moods, less being better
fn judge(a) {
    let bad = 0;
    for i in 0..4 { let v = this.moods[i] + a[2][i]; bad += (v - 10) * (v - 10) + if v < 4 || v > most() - 4 { 200 } else { 0 }; }
    if a.len() > 3 { bad - 14 } else { bad }
}
fn next_press() {
    if this.page >= 0 {
        // A look at a memory in the album
        if this.look != "" { this.read = true; return #{ act: ["spot", "unlook"], aim: 2.4, rest: 0.6 }; }
        for s in this.spots() { if this.read != true && s.id.starts_with("m ") { return #{ act: ["spot", s.id], aim: 1.2, rest: 0.4 }; } }
        if this.read != true && this.page < 3 { return #{ act: ["spot", "after"], aim: 0.8, rest: 0.6 }; }
        this.read = true;
        return #{ act: ["spot", "shut"], aim: 0.8, rest: 0.4 };
    }
    if this.phase == "week" { if this.end_seen != true { this.end_seen = true; return ["wait", 4.0]; } return "next"; }
    if this.phase == "evening" {
        if this.end_seen != this.day { this.end_seen = this.day; this.read = false; return ["wait", 3.0]; }
        return #{ act: ["spot", if this.read == false { "album" } else { "on" }], aim: 0.8, rest: 0.8 };
    }
    if this.phase != "visit" || this.walk < 1.0 { return (); }
    if this.end_seen != this.total { this.end_seen = this.total; return ["wait", 1.2 + this.now.s.len() * 0.028]; }
    let yes = this.judge(this.now.y) <= this.judge(this.now.n);
    // Slid to the side of the answer, or the answer is pressed
    if this.total % 3 == 2 { return #{ act: ["spot", if yes { "yes" } else { "no" }], aim: 1.0, rest: 0.4 }; }
    #{ act: ["pull", 0.5, 0.86, if yes { 0.76 } else { 0.24 }, 0.86, if yes { 0.8 } else { 0.2 }, 0.84], aim: 0.5, rest: 0.4 }
}

/* ---- Touch and keys ---- */

fn memory_pages() { [["Friends' Stories", 0, 12], ["More Stories", 12, 12], ["Muddled Days", 24, 8], ["Weeks to Remember", 32, 6]] }
fn album_box(i) { #{ x: 0.045 + (i % 3) * 0.31, y: 0.2 + i / 3 * 0.265, w: 0.29, h: 0.25 } }
fn answer_spots() { [#{ id: "no", x: 0.03, y: 1.335, w: 0.455, h: 0.235, label: this.now.n[0] + ". " + effect_words(this.now.n[2]) }, #{ id: "yes", x: 0.515, y: 1.335, w: 0.455, h: 0.235, label: this.now.y[0] + ". " + effect_words(this.now.y[2]) }] }
fn effect_words(e) { let all = ""; for i in 0..4 { if e[i] != 0 { all += (if all == "" { "" } else { ", " }) + mood_names()[i] + (if e[i] > 0 { " up" } else { " down" }) + if abs(e[i]) > 2 { " a lot" } else { "" }; } } all }
fn end_buttons() { if this.phase == "week" { [["on", "Next Week"], ["album", "Album"]] } else { [["on", if this.week != "" { "The Week" } else { "Next Day" }], ["album", "Album"]] } }
fn spots() {
    if this.page >= 0 {
        if this.look != "" { return [#{ id: "unlook", x: 0.25, y: 1.12, w: 0.5, h: 0.13, label: "Back to the album" }]; }
        let p = memory_pages()[this.page]; let all = []; let list = content("memories");
        for i in 0..p[2] { let b = album_box(i); let m = list[p[1] + i]; if this.found.contains(m.id) { b.id = "m " + m.id; b.label = m.name; all.push(b); } }
        all.push(#{ id: "before", x: 0.05, y: 1.42, w: 0.15, h: 0.13, label: "The page before" });
        all.push(#{ id: "shut", x: 0.25, y: 1.42, w: 0.5, h: 0.13, label: "Close the album" });
        all.push(#{ id: "after", x: 0.8, y: 1.42, w: 0.15, h: 0.13, label: "The next page" });
        return all;
    }
    if this.talking() { return talk_spots(); }
    if this.phase == "evening" || this.phase == "week" { return card_spots(this.end_buttons()); }
    let all = [#{ id: "album", x: 0.82, y: 0.205, w: 0.15, h: 0.09, label: "Open the album" }];
    if this.phase == "visit" { all += this.answer_spots(); } else { all.push(#{ id: "next", x: 0.03, y: 1.335, w: 0.94, h: 0.235, label: "Go on" }); }
    all
}
fn on_spot(id) {
    if this.page < 0 && this.talk_spot(id) { return "keep"; }
    if id.starts_with("m ") { this.look = id.sub_string(2); sound("tap"); return "keep"; }
    switch id {
        "no" => { return if this.answer("n") { "keep" } else { false }; }
        "yes" => { return if this.answer("y") { "keep" } else { false }; }
        "next" => { sound("tap"); this.move_on(); return "keep"; }
        "on" => { sound("tap"); this.next_day(); return "keep"; }
        "album" => { sound("tap"); this.page = 0; this.look = ""; return "keep"; }
        "shut" => { sound("tap"); this.page = -1; return "keep"; }
        "unlook" => { sound("tap"); this.look = ""; return "keep"; }
        "before" => { sound("tap"); this.page = (this.page + 3) % 4; return "keep"; }
        "after" => { sound("tap"); this.page = (this.page + 1) % 4; return "keep"; }
        _ => {}
    }
    false
}
fn playing() { this.page < 0 && !this.talking() && this.phase == "visit" }
fn on_key(key) {
    if this.page >= 0 { if key == "a" || key == "Escape" || key == "Backspace" { if this.look != "" { this.look = ""; } else { this.page = -1; } return true; } return false; }
    if this.talk_key(key) { return true; }
    if key == "a" { this.page = 0; this.look = ""; sound("tap"); return true; }
    if this.phase == "reply" { if key == " " || key == "Enter" { this.move_on(); return true; } return false; }
    if this.phase != "visit" { return false; }
    switch key { "n" => { return this.answer("n"); } "y" => { return this.answer("y"); } _ => {} }
    false
}
// Sliding the visitor to a side answers, too
fn on_press(x, y) { if !this.playing() || y < 0.3 || y > 1.33 { return false; } this.grab = x - this.lean * 0.24; "keep" }
fn on_move(x, y) { if this.grab == () { return false; } this.lean = limit((x - this.grab) / 0.24, -1.0, 1.0); "keep" }
fn on_release(x, y) {
    if this.grab == () { return false; }
    let lean = this.lean; this.grab = ();
    if lean > 0.75 { this.answer("y"); } else if lean < -0.75 { this.answer("n"); }
    "keep"
}
fn status() { "" }
fn finished() { false }
fn share() {
    if this.stars.len() == 0 { return ""; }
    let line = ""; let from = max(this.stars.len() - 5, 0);
    for i in from..this.stars.len() { for k in 0..3 { line += if k < this.stars[i] { "⭐" } else { "▫️" }; } line += " "; }
    "King for a Day: " + this.stars.len() + (if this.stars.len() == 1 { " day" } else { " days" }) + " on the throne, " + this.found.len() + " of " + content("memories").len() + " memories\n" + line
}

/* ---- Drawing ---- */

fn set_view() { camera(0.0, 3.0, 10.5, 0.0, 0.85, 0.0, 27.0); }
// From morning to night
fn hour() { if this.phase == "evening" || this.phase == "week" { 1.0 } else { glide("hour", this.came * 0.9 / a_day()) } }
fn blend(list, t) { let k = limit(t, 0.0, 0.999) * (list.len() - 1); let i = k.to_int(); mix(list[i], list[i + 1], k - i) }

fn room() {
    if !model("throne room") { return; }
    stand_box(0, -0.4, -2, 26, 0.4, 22, "#4b3f86", "stone");
    for i in -4..5 { stand_box(i * 2.9, 0, -6.4, 0.42, 9.5, 0.5, "#5a4a94"); stand_can(i * 2.9, 0, -6.05, 0.62, 0.5, 0.8, "gold"); stand_can(i * 2.9, 7.0, -6.05, 0.62, 0.4, 1.2, "gold"); }
    stand_box(0, 0, -6.8, 27, 12, 0.5, "wall");
    stand_box(0, 0, -6.48, 27, 1.5, 0.14, "#54468a"); stand_box(0, 1.5, -6.44, 27, 0.14, 0.2, "gold");
    // The carpet, from the door to the chair
    solid_block(#{ x: -1.55, y: 0.02, z: -2.2, w: 1.9, h: 0.05, d: 9.4, color: "carpet" });
    for s in [-1, 1] { solid_block(#{ x: -1.55 + s * 0.83, y: 0.035, z: -2.2, w: 0.1, h: 0.05, d: 9.4, color: "gold" }); }
    // The door
    stand_box(-1.5, 0, -6.3, 2.5, 3.5, 0.25, "#8b5fb8", "stone"); stand_box(-1.5, 0, -6.2, 1.9, 3.1, 0.25, "#7a4a3a", "wood"); put_ball(-0.85, 1.4, -6.0, 0.2, "gold");
    for y in [0.7, 2.3] { stand_box(-1.5, y, -6.05, 1.9, 0.14, 0.06, "#c8a040"); }
    // The King's chair, on three round steps
    for i in 0..2 { stand_can(1.75, i * 0.16, -0.5, 2.9 - i * 0.5, 0.17, 1, ["#6a58b0", "#8570cc"][i], "stone"); }
    solid_block(#{ x: 1.95, y: 0.72, z: -0.65, w: 1.5, h: 0.75, d: 1.3, round: 0.12, turn: -32, color: "#8a35c9" });
    solid_block(#{ x: 2.3, y: 1.9, z: -1.2, w: 1.5, h: 2.7, d: 0.3, round: 0.14, turn: -32, color: "gold" }); solid_block(#{ x: 2.23, y: 1.95, z: -1.08, w: 1.2, h: 2.3, d: 0.2, round: 0.1, turn: -32, color: "carpet" });
    for s in [-1, 1] { put_ball(2.3 + s * 0.63, 3.35, -1.2 + s * 0.39, 0.34, "gold"); }
    solid_star(#{ x: 2.3, y: 3.5, z: -1.15, w: 0.62, h: 0.62, d: 0.2, turn: -32, color: "gold" });
    // Two lamps on stands
    for x in [-3.1, 3.55] { stand_can(x, 0, -3.4, 0.7, 0.14, 0.8, "gold"); stand_can(x, 0.1, -3.4, 0.13, 2.1, 1, "gold"); put_lamp(x, 2.42, -3.4, 0.5, "#ffdf9a"); }
    end_model();
}
fn draw_room() {
    let t = this.hour();
    set_view();
    sunlight(0.5 - t * 0.9, 0.85, 0.55, 1.0 - max(t - 0.6, 0.0) * 1.1);
    room();
    solid_model("throne room", #{ x: 0, y: 0, z: 0 });
    // What's outside the windows says how late it is
    let out = blend(["#7cc0ee", "#5aaaf0", "#5aaaf0", "#ffc98a", "#ff8f6a", "#2f2f78"], t);
    for x in [-4.35, 1.45, 4.35] {
        solid_can(#{ x: x, y: 4.6, z: -6.5, w: 1.6, h: 0.2, tilt: 90, color: out, look: "glow" }); solid_block(#{ x: x, y: 3.7, z: -6.5, w: 1.6, h: 1.9, d: 0.2, color: out, look: "glow" });
        put_box(x, 3.9, -6.36, 0.09, 2.9, 0.08, "gold"); put_box(x, 3.9, -6.36, 1.6, 0.09, 0.08, "gold"); put_box(x, 2.7, -6.3, 1.9, 0.16, 0.3, "gold");
    }
    let sun = [1.45 + 0.4 - t * 0.8, 3.1 + sin(t * 3.0) * 1.5]; solid_ball(#{ x: sun[0], y: sun[1], z: -6.33, w: 0.42, h: 0.42, d: 0.06, color: if t > 0.92 { "#fdf6d8" } else { "#ffe27a" }, look: "glow" });
}
fn say_goo(id, who, name, x, z, size, turn, mood) {
    let s = size * (who.size ?? 1.0);
    solid_goo(#{ name: name, x: x, y: 0.05, z: z, size: s, color: who.color, eyes: who.eyes ?? "round", mood: mood, wears: who.wears, turn: turn, marks: who.marks ?? "", mark: who.mark ?? "#ffffff", clear: who.clear ?? 0.45, glow: who.glow ?? 0.0 });
    if who.two == true { solid_goo(#{ name: name + " b", x: x - s * 0.72, y: 0.05, z: z - 0.5, size: s * 0.8, color: who.color, eyes: "slits", mood: mood, wears: who.wears, turn: turn, marks: who.marks ?? "", mark: who.mark ?? "#ffffff", clear: 0.45 }); }
}
fn ease(t) { t * t * (3.0 - 2.0 * t) }
fn draw_goos() {
    let people = content("people"); let evening = this.phase == "evening" || this.phase == "week";
    // You, in a crown that's too large
    let happy = if this.muddle != "" && this.phase == "reply" { "surprised" } else if evening { "joy" } else if this.side == "y" { "joy" } else { "happy" };
    solid_goo(#{ name: "you", x: 1.72, y: 1.1, z: -0.35, size: 1.15, color: "hero", mood: happy, wears: ["crown", "cape"], turn: -34, look_x: -0.5 });
    if evening { say_goo("king", people.king, "king up", -0.75, 0.2, 1.75, 24, "joy"); }
    else {
        // Whoever's next waits by the door, and comes up as the last one goes
        let now = people[this.now.w]; let w = ease(this.walk); let x = -0.95 + this.lean * 0.7;
        if this.phase == "visit" { x += this.now_side() * 0.25; }
        let mood = if this.phase == "reply" { this.reply_mood() } else { now.mood ?? "happy" };
        say_goo(this.now.w, now, "visitor " + this.total % 2 + (if this.phase == "reply" { "r" } else { "" }), -2.5 + (x + 2.5) * w, -3.4 + 3.9 * w, 1.6, 26 + this.lean * 30, mood);
        let next = people[this.next_who];
        say_goo(this.next_who, next, "waiting " + this.total, -1.5 - 1.0 * w, -5.4 + 2.0 * w, 1.6, 14, next.mood ?? "happy");
    }
    // Those whose stories ended here stay, along the wall
    let places = [[0.45, -4.2], [3.0, -4.4], [-3.6, -4.9], [1.35, -5.3], [-0.35, -5.4]]; let k = 0;
    let list = content("memories");
    for i in 0..this.found.len() {
        let id = this.found[this.found.len() - 1 - i];
        if k >= 5 { break; }
        for m in list { if m.id == id && m.stays != "" && m.stays != this.now.w && m.stays != this.next_who { let p = places[k]; say_goo(m.stays, people[m.stays], "stays " + m.stays, p[0], p[1], 1.15, -p[0] * 12, if this.phase == "reply" { "joy" } else { "happy" }); k += 1; } }
    }
}
fn now_side() { if this.focus == "yes" { 1.0 } else if this.focus == "no" { -1.0 } else { 0.0 } }
fn reply_mood() { let e = this.now[this.side][2]; if this.muddle != "" { "surprised" } else if e[0] < 0 { "sad" } else if e[0] > 1 { "joy" } else { "happy" } }

fn draw_moods() {
    rect(0.02, 0.02, 0.96, 0.172, 0.04, paint("shade"));
    let lean = if this.phase != "visit" { "" } else if this.lean > 0.35 { "y" } else if this.lean < -0.35 { "n" } else { "" };
    for i in 0..4 {
        let x = 0.035 + i * 0.234; let v = this.moods[i]; let key = mood_keys()[i]; let edge = v <= 3 || v >= most() - 3;
        let pop = changed("mood" + i, v);
        sign(mood_signs()[i], x + 0.012 - pop * 0.008, 0.036 - pop * 0.008, 0.052 + pop * 0.016, 0.052 + pop * 0.016, key);
        text_left(mood_names()[i], x + 0.075, 0.064, 0.042, "light");
        // The golden middle, and where the mood is now
        let w = 0.212; let y = 0.115;
        rect(x, y, w, 0.044, 0.022, "#ffffff2a"); rect(x + w * 0.3, y, w * 0.4, 0.044, 0.012, "#ffc83d90");
        let at = x + 0.018 + (w - 0.036) * glide("at" + i, v * 1.0) / most();
        if edge { glow(at - 0.05, y - 0.028, 0.1, 0.1, 0.05, fade("bad", 0.6 + wave(6.0, i) * 0.3)); }
        rect(at - 0.016, y - 0.012, 0.032, 0.068, 0.016, if edge { "bad" } else { "light" }); plain_oval(at - 0.008, y + 0.014, 0.016, 0.016, key);
        if lean != "" { let e = this.now[lean][2][i]; if e != 0 { sign("arrow", at + (if e > 0 { 0.018 } else { -0.058 }), y + 0.002, 0.04, 0.04, "light", if e > 0 { 0 } else { 180 }); } }
    }
}
fn draw_strip() {
    // The day and its weather, a dot for each visitor, and the album
    let w = this.weather();
    rect(0.03, 0.205, 0.77, 0.09, 0.04, paint("shade"));
    text_left("Day " + this.day, 0.06, 0.251, 0.048, "light");
    for i in 0..a_day() { plain_oval(0.225 + i * 0.0225, 0.242, 0.016, 0.016, if i < this.came { "gold" } else { "#ffffff50" }); }
    if w[2] >= 0 { text_right(w[0], 0.7, 0.25, 0.034, "light"); sign(mood_signs()[w[2]], 0.708, 0.231, 0.038, 0.038, mood_keys()[w[2]]); sign("arrow", 0.75, 0.234, 0.032, 0.032, "light", if w[3] > 0 { -90 } else { 90 }); }
    else { text_right(w[0], 0.77, 0.25, 0.034, "light"); }
    rect(0.82, 0.205, 0.15, 0.09, 0.04, "button"); sign("heart", 0.835, 0.226, 0.048, 0.048, "#ffd0dc"); text("" + this.found.len(), 0.927, 0.252, 0.046, "light");
}
fn draw_effects(e, x, y, w) {
    let n = 0; for v in e { if v != 0 { n += 1; } }
    let step = 0.118; let left = x + w / 2.0 - n * step / 2.0;
    for i in 0..4 {
        if e[i] == 0 { continue; }
        rect(left + 0.005, y, step - 0.01, 0.078, 0.03, "#1d153860");
        sign(mood_signs()[i], left + 0.014, y + 0.017, 0.044, 0.044, mood_keys()[i]);
        let deg = if e[i] > 0 { -90 } else { 90 };
        if abs(e[i]) > 2 { sign("arrow", left + 0.063, y + 0.006, 0.034, 0.034, "light", deg); sign("arrow", left + 0.063, y + 0.036, 0.034, 0.034, "light", deg); }
        else { sign("arrow", left + 0.063, y + 0.021, 0.036, 0.036, "light", deg); }
        left += step;
    }
}
fn draw_words() {
    let reply = this.phase == "reply"; let who = content("people")[this.now.w];
    let says = if reply { this.said_back } else { this.now.s };
    rect(0.03, 1.005, 0.94, 0.305, 0.05, "panel");
    triangle(0.24, 0.967, 0.09, 0.05, "panel");
    let w = 0.06 + who.who.len() * 0.0215; rect(0.06, 0.98, w, 0.064, 0.03, mix(who.color, "ink", 0.45)); text(who.who, 0.06 + w / 2.0, 1.013, 0.038, "light");
    text_box(says, 0.07, 1.055, 0.86, 0.24, 0.054, "ink");
}
fn draw_answers() {
    if this.phase == "reply" {
        let s = this.spots()[1];
        rect(s.x, s.y + 0.05, s.w, 0.135, 0.05, "button");
        plain_rect(s.x + 0.05, s.y + 0.168, (s.w - 0.1) * limit(this.left / this.long, 0.0, 1.0), 0.008, "#ffffffa0");
        text(if this.muddle != "" || this.came >= a_day() { "To Supper" } else { "Next Visitor" }, 0.5, s.y + 0.112, 0.056, "light");
        return;
    }
    let all = this.answer_spots();
    for i in 0..2 {
        let s = all[i]; let a = if i == 0 { this.now.n } else { this.now.y }; let on = if i == 0 { this.lean < -0.35 } else { this.lean > 0.35 }; let g = if on { 0.008 } else { 0.0 };
        rect(s.x - g, s.y - g, s.w + g * 2.0, s.h + g * 2.0, 0.05, if i == 0 { "no" } else { "yes" });
        text(a[0], s.x + s.w / 2.0, s.y + 0.068, fits(a[0], s.w - 0.04, 0.056), "light");
        draw_effects(a[2], s.x, s.y + 0.132, s.w);
    }
}
fn memory(id) { for m in content("memories") { if m.id == id { return m; } } }
fn draw_got() {
    if this.got == "" || this.phase != "reply" { return; }
    let m = memory(this.got); let g = grow("got " + this.got);
    rect(0.5 - 0.42 * g, 0.325, 0.84 * g, 0.115, 0.05, "#2b2340e8"); if g < 0.7 { return; }
    sign(m.sign, 0.11, 0.35, 0.065, 0.065, "gold"); text("A new memory", 0.54, 0.358, 0.034, "gold"); text(m.name, 0.54, 0.402, fits(m.name, 0.68, 0.052), "light");
}
fn draw_album() {
    let p = memory_pages()[this.page]; let list = content("memories"); let people = content("people");
    plain_rect(-1.6, -0.4, 4.2, 2.6, "#241b4ae6");
    rect(0.05, 0.035, 0.9, 0.13, 0.05, paint("shade")); text(p[0], 0.5, 0.08, 0.06, "light");
    text("" + this.found.len() + " of " + list.len() + " memories", 0.5, 0.133, 0.036, "gold");
    for i in 0..p[2] {
        let b = album_box(i); let m = list[p[1] + i]; let on = this.found.contains(m.id);
        rect(b.x, b.y, b.w, b.h, 0.035, if on { "panel" } else { "#ffffff1c" });
        if !on { text("?", b.x + b.w / 2.0, b.y + 0.125, 0.1, "#ffffff50"); continue; }
        let who = people[m.who];
        rect(b.x + 0.012, b.y + 0.012, b.w - 0.024, 0.15, 0.028, mix(who.color, "#ffffff", 0.55));
        goo_wearing(#{ name: "mem " + m.id, x: b.x + b.w / 2.0 - 0.06, y: b.y + 0.036, size: 0.12, color: who.color, eyes: who.eyes ?? "round", mood: "joy" }, who.wears);
        sign(m.sign, b.x + b.w - 0.068, b.y + 0.105, 0.05, 0.05, "gold");
        text_box(m.name, b.x + 0.012, b.y + 0.166, b.w - 0.024, 0.078, 0.034, "ink");
    }
    for s in this.spots() {
        switch s.id { "before" | "after" => { rect(s.x, s.y, s.w, s.h, 0.045, "button"); sign("arrow", s.x + 0.042, s.y + 0.032, 0.066, 0.066, "light", if s.id == "before" { 180 } else { 0 }); } "shut" => draw_button(s, "Close"), _ => {} }
    }
    if this.look != "" {
        let m = memory(this.look); let who = people[m.who];
        plain_rect(-1.6, -0.4, 4.2, 2.6, "#1a1238b0");
        rect(0.07, 0.35, 0.86, 0.94, 0.06, "panel"); rect(0.1, 0.38, 0.8, 0.4, 0.045, mix(who.color, "#ffffff", 0.55));
        goo_wearing(#{ name: "look " + m.id, x: 0.36, y: 0.45, size: 0.28, color: who.color, eyes: who.eyes ?? "round", mood: "joy" }, who.wears);
        sign(m.sign, 0.76, 0.65, 0.1, 0.1, "gold");
        text(m.name, 0.5, 0.845, fits(m.name, 0.76, 0.064), "ink"); text_box(m.says, 0.13, 0.89, 0.74, 0.21, 0.05, "soft");
        draw_button(this.spots()[0], "Back");
    }
}
fn day_card() {
    if this.phase == "week" { let m = memory(this.week); return #{ title: m.name, good: true, goo: content("people")[m.who].color, mood: "joy", says: m.says }; }
    let stars = this.stars[this.stars.len() - 1]; let n = this.fresh.len();
    let gold = 0; for v in this.moods { if is_golden(v) { gold += 1; } }
    #{ title: if this.muddle != "" { memory(this.muddle).name } else { ["Day " + this.day + " Is Done", "A Good Day", "A Golden Day"][stars - 1] }, good: true, stars: stars, goo: "hero", mood: if this.muddle != "" { "dizzy" } else { "joy" },
        says: if n > 0 { "" + n + (if n == 1 { " new memory" } else { " new memories" }) + " for your album" } else if this.muddle != "" { "It'll all look better after supper" } else { "" + gold + " of 4 moods in the golden middle" } }
}
fn draw() {
    this.draw_room(); this.draw_goos();
    let evening = this.phase == "evening" || this.phase == "week";
    if this.page >= 0 { this.draw_album(); return; }
    if !evening { this.draw_moods(); this.draw_strip(); }
    if this.talking() { this.draw_talk(); return; }
    if evening { draw_card(this.day_card(), this.end_buttons()); return; }
    this.draw_words(); this.draw_answers(); this.draw_got();
    if this.day == 1 && this.came == 0 && this.phase == "visit" { hint("Tap an answer, or slide the visitor", 0.93); }
}
