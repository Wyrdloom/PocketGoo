// Goo Theater. A show is where it opens (`place`), its `cast`, and its `beats`, the steps it's made of: [who, move, line, mood].
// Who is 0 to 3 for an actor, or 4 for the stage itself, whose move is one of `effects`, or a place to go to after those. Every
// part of an actor, #{ c, m, e, h, x, n }, is a number in a list of game.json: colors, marks, eyes, hats, extras, and names.
//
// `shows` has six shows as codes, which are links too. `act` is how far a step is that's being shown while a show is written, and
// `run` a show that's played: which step (`i`, or -1 before the first), its time `t`, its `phase`, and `now`, how everybody stood
// before it. `took` counts how the house took it so far.

fn theme() { #{ button: "#c22a68", good: "#1f8f5a", star: "star", shade: "#1f0f30d8" } }
fn high() { 1.6 }
fn most_beats() { 30 }
fn slots() { 6 }

fn start(puzzle) {
    #{
        v: 1, screen: "home", shelf: 0, shows: ["", "", "", "", "", ""], slot: 0, show: new_show(0), at: 0, tab: "move", group: 1, dress: "color", who: 0, goal: -1, stars: [], sure: -1, guest: false, name: "",
        act: 9.0, run: (), view: 0.0, time: 0.0, took: #{ laugh: 0, gasp: 0, sigh: 0, clap: 0 }, won: false, fans: 0.0, mood: "", words: (), note: "", note_time: 0.0, talk: [], said: 0, quiet: 0.0, told: []
    }
}
fn new_actor(i) { #{ c: [0, 1, 2, 3][i], m: 0, e: 0, h: [1, 9, 0, 11][i], x: [0, 0, 4, 0][i], n: [0, 1, 5, 15][i] } }
fn new_show(place) { #{ place: place, cast: [new_actor(0), new_actor(1)], beats: [[0, 9, 1, 0]] } }

/* ---- Codes and links ---- */
// A T, the place, how many actors, six letters for each, and five for each step. There's nothing in it but numbers of things
// in the lists of game.json, so nobody can write words of their own into a link.

fn fold(show) {
    let all = link_letters(); let code = "T" + all.sub_string(show.place, 1) + all.sub_string(show.cast.len(), 1);
    for a in show.cast { for n in [a.c, a.m, a.e, a.h, a.x, a.n] { code += all.sub_string(n, 1); } }
    for b in show.beats { for n in [b[0], b[1], b[2] / 64, b[2] % 64, b[3]] { code += all.sub_string(n, 1); } }
    code
}
// The show in a code, or () when it isn't one. Anybody can write one, so every number in it is checked
fn unfold(code) {
    let all = link_letters(); let v = [];
    if code.len() < 9 || code.len() > 200 || code.sub_string(0, 1) != "T" { return (); }
    for i in 0..code.len() { let n = all.index_of(code.sub_string(i, 1)); if n < 0 { return (); } v.push(n); }
    let many = v[2]; let places = content("places").len();
    if v[1] >= places || many < 1 || many > 4 || code.len() < 3 + many * 6 || (code.len() - 3 - many * 6) % 5 != 0 { return (); }
    let most = [content("colors").len(), content("marks").len(), content("eyes").len(), content("hats").len(), content("extras").len(), content("names").len()];
    let show = #{ place: v[1], cast: [], beats: [] }; let i = 3;
    for a in 0..many { for k in 0..6 { if v[i + k] >= most[k] { return (); } } show.cast.push(#{ c: v[i], m: v[i + 1], e: v[i + 2], h: v[i + 3], x: v[i + 4], n: v[i + 5] }); i += 6; }
    let effects = content("effects").len() + places; let moves = content("moves").len(); let lines = content("line_count"); let moods = content("moods").len();
    while i < v.len() {
        let b = [v[i], v[i + 1], v[i + 2] * 64 + v[i + 3], v[i + 4]]; i += 5;
        if b[0] == 4 { if b[1] >= effects || b[2] != 0 || b[3] != 0 { return (); } } else if b[0] >= many || b[1] >= moves || b[2] >= lines || b[3] >= moods { return (); }
        show.beats.push(b);
    }
    if show.beats.len() < 1 || show.beats.len() > most_beats() { return (); }
    show
}
// Only what a poster shows of a code that has been checked already
fn glance(code) {
    let all = link_letters(); let v = []; let many = all.index_of(code.sub_string(2, 1)); for i in 3..3 + min(many, 3) * 6 { v.push(all.index_of(code.sub_string(i, 1))); }
    let cast = []; for a in 0..min(many, 3) { let i = a * 6; cast.push(#{ c: v[i], m: v[i + 1], e: v[i + 2], h: v[i + 3], x: v[i + 4], n: v[i + 5] }); }
    #{ place: all.index_of(code.sub_string(1, 1)), cast: cast, steps: (code.len() - 3 - many * 6) / 5 }
}
fn link() { if this.screen == "home" || this.screen == "goal" { "" } else { fold(this.show) } }
fn open_link(code) {
    let show = unfold(code);
    if show == () { this.say_so("That show couldn't be read."); return "keep"; }
    this.talk = []; this.show = show; this.guest = true; this.name = "A show for you"; this.goal = -1; this.play();
    "fresh"
}
// What's written is in its place on the wall after every change
fn keep_show() { if !this.guest { this.shows[this.slot] = fold(this.show); } }
fn free_slot() { for i in 0..slots() { if this.shows[i] == "" { return i; } } -1 }
fn write_at(slot, show) { this.slot = slot; this.show = show; this.guest = false; this.at = 0; this.tab = if show.beats[0][0] == 4 { "who" } else { "move" }; this.who = 0; this.act = 9.0; this.screen = "edit"; this.sure = -1; this.name = "Show " + (slot + 1); this.keep_show(); this.tell("edit"); }

/* ---- What a step does ---- */

// Everybody before the first step. Somebody whose first step is to come in waits outside
fn opening(show) {
    let all = []; let n = show.cast.len();
    for i in 0..n { let on = true; for b in show.beats { if b[0] == i { on = b[1] != 1; break; } } all.push(#{ x: (i - (n - 1) / 2.0) * 1.3, on: on, big: false, up: false, down: false, hid: false, mood: 0 }); }
    #{ all: all, place: show.place, dark: false, moon: false }
}
// Somebody after a step of theirs
fn moved(a, b) {
    let m = b[1]; a.mood = b[3];
    if m != 0 { a.up = m == 13; a.down = m == 12; a.hid = m == 10; }
    switch m { 3 => { a.x = max(a.x - 1.1, -2.0); } 4 => { a.x = min(a.x + 1.1, 2.0); } 11 => { a.big = !a.big; } _ => {} }
    a.on = m != 2;
    a
}
// And everything after one
fn after(now, b) {
    if b[0] < 4 {
        let old = now.all[b[0]]; let a = moved(old, b); now.all[b[0]] = a;
        // (Whoever stood there makes room: they change places, or step aside for somebody who comes in)
        if a.on && (a.x != old.x || !old.on) { for i in 0..now.all.len() { let o = now.all[i]; if i != b[0] && o.on && abs(o.x - a.x) < 0.7 { now.all[i].x = if old.on { old.x } else if a.x <= 0.0 { a.x + 1.1 } else { a.x - 1.1 }; } } }
        return now;
    }
    let fx = content("effects").len();
    if b[1] >= fx { now.place = b[1] - fx; now.moon = false; } else { switch b[1] { 1 => { now.dark = true; } 2 => { now.dark = false; } 8 => { now.moon = true; } _ => {} } }
    now
}
fn before(show, i) { let now = opening(show); for k in 0..min(i, show.beats.len()) { now = after(now, show.beats[k]); } now }
// (Each line is by itself in game.json, `line 1` and on, as reading a long list for every frame is slow)
fn said_in(n) { content("line " + n)[0] }
fn taken_as(n) { content("line " + n)[1] }
fn line_time(n) { if n == 0 { 0.0 } else { 1.0 + said_in(n).len() * 0.055 } }
fn beat_time(b) { if b[0] == 4 { 1.7 } else { max(if b[1] == 0 { 0.5 } else { 1.35 }, line_time(b[2])) + 0.35 } }
fn place_name(p) { let name = content("places")[p]; switch name { "Space" => "Into space", "Seaside" => "To the sea", _ => "To the " + name.to_lower() } }

/* ---- The house ---- */
// How the house takes step `i`: laugh, gasp, sigh, clap, or "" when it only watches
fn react(show, i) {
    let b = show.beats[i]; let same = 0;
    // (The same again at once is no news)
    if i > 0 { let last = show.beats[i - 1]; if b[0] == last[0] && b[1] == last[1] && b[2] == last[2] { return ""; } }
    if b[0] == 4 { let fx = content("effects").len(); return if b[1] >= fx { "" } else { ["gasp", "gasp", "", "sigh", "clap", "clap", "gasp", "sigh", "sigh"][b[1]] }; }
    if b[2] > 0 {
        for k in 0..i { if show.beats[k][0] != 4 && show.beats[k][2] == b[2] { same += 1; } }
        if same == 2 { return "laugh"; }
        let how = taken_as(b[2]);
        if same == 0 && ["laugh", "gasp", "sigh", "clap"].contains(how) { return how; }
        if how == "answer" && answers(show, i) { return "laugh"; }
    }
    for k in 0..i { if show.beats[k][0] == b[0] && show.beats[k][1] == b[1] { return ""; } }
    switch b[1] { 7 | 8 => "clap", 12 | 15 => "laugh", 11 | 13 => "gasp", _ => "" }
}
// Whether somebody answers what another has just asked. (The stage may do something in between)
fn answers(show, i) {
    let b = show.beats[i]; let k = i - 1;
    if b[0] == 4 || b[2] == 0 || taken_as(b[2]) == "ask" { return false; }
    while k >= 0 && show.beats[k][0] == 4 { k -= 1; }
    k >= 0 && show.beats[k][0] != b[0] && show.beats[k][2] > 0 && taken_as(show.beats[k][2]) == "ask"
}
fn house(show) { let n = #{ laugh: 0, gasp: 0, sigh: 0, clap: 0 }; for i in 0..show.beats.len() { let r = react(show, i); if r != "" { n[r] += 1; } } n }
fn roses(show) { let n = house(show); let kinds = 0; let all = 0; for k in ["laugh", "gasp", "sigh", "clap"] { all += n[k]; if n[k] > 0 { kinds += 1; } } if all >= 6 && kinds >= 3 { 3 } else if all >= 3 { 2 } else { 1 } }

fn index_in(list, name) { for i in 0..list.len() { if list[i] == name { return i; } } -1 }
fn times(show, stage, part, value) { let n = 0; for b in show.beats { if (b[0] == 4) == stage && b[part] == value { n += 1; } } n }
// A need of a goal: [how much of it there is, how much it takes, and what it says]
fn need(show, w) {
    let n = 0; let fx = content("effects"); let moves = content("moves"); let beats = show.beats;
    switch w[0] {
        "beats" => [beats.len(), w[1], counted(w[1], "step")],
        "cast" => [show.cast.len(), w[1], "" + w[1] + " actors"],
        "react" => [house(show)[w[1]], w[2], "" + w[2] + switch w[1] { "laugh" => " laughs", "gasp" => " gasps", "sigh" => " sighs", _ => " claps" }],
        "move" => [times(show, false, 1, index_in(moves, w[1])), w[2], w[1]],
        "each" => { let m = index_in(moves, w[1]); for i in 0..show.cast.len() { for b in beats { if b[0] == i && b[1] == m { n += 1; break; } } } [n, show.cast.len(), "All: " + w[1]] }
        "fx" => [times(show, true, 1, index_in(fx, w[1])), w[2], w[1]],
        "ends" => { let b = beats[beats.len() - 1]; [if b[0] == 4 && b[1] == index_in(fx, w[1]) { 1 } else { 0 }, 1, "End: " + w[1]] }
        "mood" => [times(show, false, 3, index_in(content("moods"), w[1])), w[2], "Somebody " + w[1]],
        "pair" => { for i in 0..beats.len() { if answers(show, i) { n += 1; } } [n, w[1], counted(w[1], "answer")] }
        "dark" => { let dark = false; for b in beats { if b[0] == 4 { if b[1] == 1 { dark = true; } else if b[1] == 2 { dark = false; } } else if dark { n += 1; } } [n, w[1], counted(w[1], "step") + " in the dark"] }
        "places" => { let been = [show.place]; for b in beats { if b[0] == 4 && b[1] >= fx.len() && !been.contains(b[1] - fx.len()) { been.push(b[1] - fx.len()); } } [been.len(), w[1], counted(w[1], "place")] }
        "three" => { for b in beats { if b[0] < 4 && b[2] > 0 && times(show, false, 2, b[2]) >= 3 { n = 1; } } [n, 1, "One line 3 times"] }
        _ => { for b in beats { if b[2] > 0 { n = 1; } } [1 - n, 1, "Nobody talks"] }
    }
}
fn goal_met(show, g) { for w in content("goals")[g].needs { let n = need(show, w); if n[0] < n[1] { return false; } } true }

/* ---- Playing ---- */

fn play() {
    this.screen = "play"; this.act = 9.0; this.won = false; this.took = #{ laugh: 0, gasp: 0, sigh: 0, clap: 0 }; this.mood = ""; this.fans = 0.0;
    this.run = #{ i: -1, t: 0.0, phase: "open", now: opening(this.show), told: false };
    sound("curtain");
}
fn next_beat() {
    let i = this.run.i;
    if i >= 0 { this.run.now = after(this.run.now, this.show.beats[i]); }
    this.run.i = i + 1; this.run.t = 0.0; this.run.told = false;
    if i + 1 >= this.show.beats.len() { this.run.phase = "close"; sound("curtain"); return; }
    this.run.phase = "beat"; this.heard(this.show.beats[i + 1]);
}
// How the house takes the step that's played, once
fn take_it() {
    if this.run.told { return; }
    this.run.told = true; let r = react(this.show, this.run.i);
    if r != "" { this.took[r] += 1; this.mood = r; this.fans = 1.5; sound(r); }
}
fn heard(b) {
    if b[0] == 4 { let fx = content("effects").len(); sound(if b[1] >= fx { "curtain" } else { ["thunder", "dark", "twinkle", "twinkle", "win", "fanfare", "thunder", "twinkle", "twinkle"][b[1]] }); if b[1] == 0 || b[1] == 6 { shake(0.35); } }
    else if b[1] == 15 { sound("sneeze"); } else if b[1] > 0 { sound("step"); }
}
// Whoever speaks makes a sound for every few letters
fn babble(b, was, now) { if b[0] < 4 && b[2] > 0 && now < line_time(b[2]) - 0.8 && (was / 0.13).to_int() != (now / 0.13).to_int() { sound("say" + b[0]); } }
fn on_frame(seconds) {
    if this.talk_frame(seconds) { return true; }
    let moving = this.note_time > 0.0; this.note_frame(seconds); this.time += seconds;
    let to = if this.screen == "play" || this.screen == "end" { 1.0 } else { 0.0 };
    if this.view != to { this.view = if this.view < to { min(this.view + seconds * 1.6, 1.0) } else { max(this.view - seconds * 1.6, 0.0) }; moving = true; }
    if this.fans > 0.0 { this.fans = max(this.fans - seconds, 0.0); moving = true; }
    if this.screen == "edit" && this.act < 8.0 {
        let b = this.show.beats[this.at]; let was = this.act; this.act += seconds; this.babble(b, was, this.act);
        if this.act > beat_time(b) { this.act = 9.0; }
        moving = true;
    }
    if this.screen != "play" { return moving; }
    let was = this.run.t; this.run.t += seconds; let t = this.run.t;
    switch this.run.phase {
        "open" => { if t > 1.5 { this.next_beat(); } }
        "beat" => {
            let b = this.show.beats[this.run.i]; this.babble(b, was, t);
            // (The house waits for the end of the line)
            if t > max(line_time(b[2]) * 0.7, 0.8) { this.take_it(); }
            if t > beat_time(b) { this.next_beat(); }
        }
        _ => { if t > 1.4 { this.end_show(); } }
    }
    true
}
fn end_show() {
    this.screen = "end"; this.run = (); this.mood = "clap"; this.fans = 3.0; sound("clap"); sound("win"); fireworks(["#ff5f8f", "star", "#ff8ab8"], 0.4);
    if !this.guest && this.goal >= 0 && goal_met(this.show, this.goal) {
        this.won = true;
        if !this.stars.contains(this.goal) { this.stars.push(this.goal); if this.stars.len() == content("goals").len() { this.tell("all"); } }
    }
}
fn finished() { false }
fn status() { "" + this.stars.len() + " of " + content("goals").len() + " stars" }
fn share() { switch this.screen { "edit" | "dress" | "play" | "end" => "I made a show in Goo Theater. Come and watch!", _ => "" } }

/* ---- What can be pressed ---- */

fn slot_box(i) { #{ x: 0.045 + (i % 3) * 0.31, y: 0.55 + (i / 3) * 0.48, w: 0.29, h: 0.45 } }
fn shelf_box(i) { #{ x: 0.045, y: 0.55 + i * 0.25, w: 0.91, h: 0.23 } }
fn goal_box(i) { #{ x: 0.045 + (i % 3) * 0.31, y: 0.55 + (i / 3) * 0.24, w: 0.29, h: 0.225 } }
fn grid(list, id, cols, y, h) { let all = []; let w = 0.95 / cols; for i in 0..list.len() { all.push(#{ id: id + i, x: 0.025 + (i % cols) * w, y: y + (i / cols) * h, w: w - 0.01, h: h - 0.01, label: "" + list[i] }); } all }
fn strip_from() { limit(this.at - 2, 0, max(this.show.beats.len() - 5, 0)) }
fn beat_words(b) {
    if b[0] == 4 { let fx = content("effects"); return "The stage: " + if b[1] >= fx.len() { place_name(b[1] - fx.len()) } else { fx[b[1]] }; }
    content("names")[this.show.cast[b[0]].n] + ": " + content("moves")[b[1]] + if b[2] > 0 { ", " + said_in(b[2]) } else { "" }
}

// On a phone held sideways, while writing: what there is to choose, and beside it the stage (part 1), what the show needs, and the name
fn sideways() {
    if this.screen != "edit" || this.talking() { return (); }
    let all = [[0.0, 0.735, 1.0, 0.865], [0.0, 0.245, 1.0, 0.485]]; if this.goal >= 0 { all.push([0.02, 0.16, 0.96, 0.08]); }
    all.push([0.02, 0.025, 0.96, 0.13]); all
}
fn spots() {
    if this.talking() { return talk_spots(); }
    switch this.screen { "home" => this.home_spots(), "goal" => [#{ id: "home", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "Back" }, #{ id: "take", x: 0.14, y: 1.2, w: 0.72, h: 0.13, label: "Write this show" }], "play" => [#{ id: "stop", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "Stop the show" }, #{ id: "skip", x: 0.02, y: 0.2, w: 0.96, h: 1.36, label: "Next step" }], "end" => this.end_spots(), "dress" => this.dress_spots(), _ => this.edit_spots() }
}
fn home_spots() {
    let all = grid(["My shows", "Goals", "To watch"], "shelf", 3, 0.43, 0.105);
    if this.shelf == 0 {
        for i in 0..slots() { let b = slot_box(i); b.id = "slot" + i; b.label = if this.shows[i] == "" { "Write a new show" } else { "Open show " + (i + 1) }; all.push(b); }
        for i in 0..slots() { if this.shows[i] != "" { let b = slot_box(i); all.push(#{ id: "bin" + i, x: b.x + b.w - 0.09, y: b.y + b.h - 0.095, w: 0.09, h: 0.09, label: if this.sure == i { "Yes, take it down" } else { "Take show " + (i + 1) + " down" } }); } }
    } else if this.shelf == 1 { let goals = content("goals"); for i in 0..goals.len() { let b = goal_box(i); b.id = "goal" + i; b.label = goals[i].name + if this.stars.contains(i) { ", done" } else { "" }; all.push(b); } }
    else { let shows = content("shows"); for i in 0..shows.len() { let b = shelf_box(i); b.id = "watch" + i; b.label = "Watch " + shows[i].name; all.push(b); } }
    all
}
fn end_spots() { [#{ id: "again", x: 0.08, y: 1.31, w: 0.4, h: 0.11, label: "Play it again" }, #{ id: if this.guest { "keepit" } else { "write" }, x: 0.52, y: 1.31, w: 0.4, h: 0.11, label: if this.guest { "Make it mine" } else { "Write more" } }, #{ id: "home", x: 0.3, y: 1.445, w: 0.4, h: 0.1, label: "All shows" }] }
fn dress_spots() {
    let all = [#{ id: "done", x: 0.72, y: 0.03, w: 0.25, h: 0.105, label: "Done" }]; all += grid(["Color", "Marks", "Eyes", "Hat", "Extra", "Part"], "dress", 6, 0.755, 0.1);
    let names = []; for i in 0..content(#{ color: "colors", marks: "marks", eyes: "eyes", hat: "hats", extra: "extras", part: "names" }[this.dress]).len() { names.push(this.wear_name(i)); }
    all + if this.dress == "part" { grid(names, "wear", 2, 0.87, 0.088) } else { grid(names, "wear", if names.len() == 10 { 5 } else if names.len() == 3 { 3 } else { 4 }, 0.87, 0.172) }
}
fn edit_spots() {
    let all = [#{ id: "home", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "All shows" }, #{ id: "play", x: 0.72, y: 0.03, w: 0.25, h: 0.12, label: "Play the show" }];
    let from = this.strip_from(); let n = this.show.beats.len();
    all.push(#{ id: "opening", x: 0.025, y: 0.75, w: 0.1, h: 0.125, label: "Where it opens" });
    for i in from..min(from + 5, n) { all.push(#{ id: "beat" + i, x: 0.135 + (i - from) * 0.145, y: 0.75, w: 0.137, h: 0.125, label: "Step " + (i + 1) + ", " + this.beat_words(this.show.beats[i]) }); }
    if n < most_beats() { all.push(#{ id: "add", x: 0.87, y: 0.75, w: 0.105, h: 0.125, label: "Add a step" }); }
    if this.tab == "place" { return all + grid(content("places"), "open", 4, 0.93, 0.2); }
    let b = this.show.beats[this.at];
    for t in [["who", 0], ["move", 1], ["say", 2], ["feel", 3]] { if b[0] < 4 || t[1] < 2 { all.push(#{ id: "tab_" + t[0], x: 0.025 + t[1] * 0.238, y: 0.89, w: 0.228, h: 0.085, label: ["Who", "Does", "Says", "Feels"][t[1]] }); } }
    switch this.tab {
        "who" => {
            let names = content("names"); let many = this.show.cast.len();
            for i in 0..many { all.push(#{ id: "who" + i, x: 0.025 + i * 0.19, y: 0.99, w: 0.18, h: 0.21, label: names[this.show.cast[i].n] }); }
            if many < 4 { all.push(#{ id: "newactor", x: 0.025 + many * 0.19, y: 0.99, w: 0.18, h: 0.21, label: "New actor" }); }
            all.push(#{ id: "who4", x: 0.785, y: 0.99, w: 0.18, h: 0.21, label: "The stage" });
            if b[0] < 4 { all.push(#{ id: "dressup", x: 0.025, y: 1.225, w: 0.465, h: 0.105, label: "Dress up" }); if many > 1 { all.push(#{ id: "sendoff", x: 0.51, y: 1.225, w: 0.465, h: 0.105, label: "Send home" }); } }
            if this.at > 0 { all.push(#{ id: "sooner", x: 0.025, y: 1.35, w: 0.3, h: 0.105, label: "Sooner" }); }
            if this.at < n - 1 { all.push(#{ id: "later", x: 0.35, y: 1.35, w: 0.3, h: 0.105, label: "Later" }); }
            if n > 1 { all.push(#{ id: "remove", x: 0.675, y: 1.35, w: 0.3, h: 0.105, label: "Remove" }); }
            all
        }
        "move" => { let list = content(if b[0] < 4 { "moves" } else { "effects" }); if b[0] == 4 { for p in 0..content("places").len() { list.push(place_name(p)); } } all + grid(list, "move", 4, 0.99, if b[0] < 4 { 0.147 } else { 0.118 }) }
        "say" => {
            all += grid(["Nothing"] + content("groups"), "group", 4, 0.99, 0.076); if this.group == 0 { return all; }
            let list = []; for i in 0..12 { list.push(said_in((this.group - 1) * 12 + i + 1)); }
            all + grid(list, "line", 2, 1.148, 0.0715)
        }
        _ => all + grid(content("moods"), "mood", 4, 0.99, 0.2)
    }
}
fn wear_name(i) {
    let or_none = |list, none| { let n = content(list)[i]; if n == "" || n == "none" { none } else { worn_name(n) } };
    switch this.dress { "color" => ["Blue", "Pink", "Gold", "Green", "Purple", "Orange", "Teal", "White", "Red", "Gray"][i], "marks" => or_none.call("marks", "Plain"), "eyes" => ["Two eyes", "One eye", "Narrow eyes"][i], "hat" => or_none.call("hats", "No hat"), "extra" => or_none.call("extras", "Nothing"), _ => content("names")[i] }
}

fn act_now() { this.act = 0.0; this.heard(this.show.beats[this.at]); }
fn add_step() {
    if this.show.beats.len() >= most_beats() { sound("no"); this.say_so("That's as long as a show can be."); return "keep"; }
    // (The next to act is whoever didn't just now)
    let b = this.show.beats[this.at]; let who = if b[0] < 4 { (b[0] + 1) % this.show.cast.len() } else { 0 };
    this.show.beats.insert(this.at + 1, [who, 0, 0, if b[0] < 4 { b[3] } else { 0 }]); this.at += 1; this.tab = "move"; this.act = 9.0; sound("pick"); this.keep_show();
    true
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if !id.starts_with("bin") { this.sure = -1; }
    if id == "home" { sound("tap"); this.screen = "home"; this.shelf = if this.goal >= 0 { 1 } else if this.guest { 2 } else { 0 }; this.goal = -1; this.guest = false; this.act = 9.0; this.fans = 0.0; return "fresh"; }
    if id == "take" || id == "keepit" {
        let i = this.free_slot(); if i < 0 { sound("no"); this.say_so("The wall is full. Take a show down first."); return "keep"; }
        sound("pick"); this.write_at(i, if id == "take" { new_show(this.goal % content("places").len()) } else { this.show }); return "fresh";
    }
    switch this.screen {
        "home" => this.home_spot(id),
        "play" => {
            if id == "stop" { sound("tap"); if this.guest { this.end_show(); } else { this.screen = "edit"; this.run = (); } return "keep"; }
            if this.run.phase == "beat" && this.run.t > 0.4 { this.take_it(); this.next_beat(); }
            "keep"
        }
        "end" => { if id == "again" { this.play(); } else { sound("tap"); this.screen = "edit"; } "fresh" }
        "dress" => this.dress_spot(id),
        _ => this.edit_spot(id)
    }
}
fn home_spot(id) {
    if id.starts_with("shelf") { this.shelf = parse_int(id.sub_string(5)); sound("tap"); return "keep"; }
    if id.starts_with("slot") { let i = parse_int(id.sub_string(4)); this.goal = -1; sound("pick"); this.write_at(i, unfold(this.shows[i]) ?? new_show(i)); return "fresh"; }
    if id.starts_with("bin") { let i = parse_int(id.sub_string(3)); if this.sure != i { this.sure = i; sound("tap"); this.say_so("Press again to take it down."); return "keep"; } this.shows[i] = ""; this.sure = -1; sound("curtain"); this.say_so("Undo brings it back."); return true; }
    if id.starts_with("goal") { this.goal = parse_int(id.sub_string(4)); this.screen = "goal"; sound("tap"); return "fresh"; }
    let s = content("shows")[parse_int(id.sub_string(5))]; this.show = unfold(s.code); this.guest = true; this.goal = -1; this.name = s.name; this.play();
    "fresh"
}
fn dress_spot(id) {
    if id == "done" { this.screen = "edit"; sound("tap"); return "keep"; }
    if id.starts_with("dress") { this.dress = ["color", "marks", "eyes", "hat", "extra", "part"][parse_int(id.sub_string(5))]; sound("tap"); return "keep"; }
    let i = parse_int(id.sub_string(4)); let part = #{ color: "c", marks: "m", eyes: "e", hat: "h", extra: "x", part: "n" }[this.dress];
    if this.show.cast[this.who][part] == i { return false; }
    this.show.cast[this.who][part] = i; sound("pick"); this.keep_show();
    true
}
fn edit_spot(id) {
    if id == "play" { this.play(); return "fresh"; }
    if id == "add" { return this.add_step(); }
    if id == "opening" { this.tab = "place"; this.act = 9.0; sound("tap"); return "keep"; }
    if id.starts_with("open") { let p = parse_int(id.sub_string(4)); if this.show.place == p { return false; } this.show.place = p; sound("curtain"); this.keep_show(); return true; }
    if id.starts_with("beat") { this.at = parse_int(id.sub_string(4)); if this.tab == "place" || (this.show.beats[this.at][0] == 4 && this.tab != "who") { this.tab = "move"; } this.act_now(); return "keep"; }
    let b = this.show.beats[this.at];
    if id.starts_with("tab_") { this.tab = id.sub_string(4); if this.tab == "say" && b[2] > 0 { this.group = (b[2] - 1) / 12 + 1; } sound("tap"); return "keep"; }
    if id.starts_with("group") { this.group = parse_int(id.sub_string(5)); sound("tap"); if this.group == 0 && b[2] != 0 { this.show.beats[this.at][2] = 0; this.keep_show(); return true; } return "keep"; }
    if id.starts_with("who") {
        let w = parse_int(id.sub_string(3)); if b[0] == w { return false; }
        this.show.beats[this.at] = if w == 4 { [4, 0, 0, 0] } else if b[0] == 4 { [w, 0, 0, 0] } else { [w, b[1], b[2], b[3]] };
    } else if id.starts_with("move") { this.show.beats[this.at][1] = parse_int(id.sub_string(4)); }
    else if id.starts_with("line") { this.show.beats[this.at][2] = (this.group - 1) * 12 + parse_int(id.sub_string(4)) + 1; }
    else if id.starts_with("mood") { this.show.beats[this.at][3] = parse_int(id.sub_string(4)); }
    else {
        switch id {
            "newactor" => { let n = this.show.cast.len(); this.show.cast.push(new_actor(n)); this.show.beats[this.at] = [n, 1, if b[0] < 4 { b[2] } else { 0 }, 0]; }
            "dressup" => { this.who = b[0]; this.screen = "dress"; this.act = 9.0; sound("tap"); return "keep"; }
            // (Their steps go to somebody else, so nothing that was written is lost)
            "sendoff" => { let w = b[0]; let to = max(w - 1, 0); this.show.cast.remove(w); for i in 0..this.show.beats.len() { let k = this.show.beats[i][0]; if k < 4 && k >= w { this.show.beats[i][0] = if k == w { to } else { k - 1 }; } } this.say_so("Somebody else has their steps now."); }
            "sooner" | "later" => { let to = this.at + if id == "sooner" { -1 } else { 1 }; this.show.beats[this.at] = this.show.beats[to]; this.show.beats[to] = b; this.at = to; }
            "remove" => { this.show.beats.remove(this.at); this.at = min(this.at, this.show.beats.len() - 1); }
            _ => return false
        }
    }
    sound("pick"); this.keep_show(); this.act_now();
    true
}
fn on_key(key) {
    if this.talk_key(key) { return "keep"; }
    if key == "m" || key == "Escape" { return switch this.screen { "home" => false, "play" => this.on_spot("stop"), "dress" => this.on_spot("done"), _ => this.on_spot("home") }; }
    if key == "p" { return switch this.screen { "edit" => this.on_spot("play"), "end" => this.on_spot("again"), _ => false }; }
    if key == "n" && this.screen == "edit" { return this.add_step(); }
    false
}

/* ---- The stage ---- */

fn ease(t) { t * t * (3.0 - 2.0 * t) }
fn look_at_stage() {
    if this.screen == "dress" { camera(0, 1.0, 7.2, 0, -0.35, 0, 34); return; }
    // (On the front page there's only a little room for it, above the posters)
    if this.screen == "home" || this.screen == "goal" { camera(0, 0.6, 12.4, 0, -2.95, 0, 34); return; }
    let v = ease(this.view); camera_in(1, 0.245, [0.0, 1.3 + v * 2.1, 11.4 + v * 1.6], [0.0, -0.95 + v * 1.25, 0.0], 34.0);
}
fn put_flower(x, y, z, s, c) { put_can(x, y + s * 0.55, z, s * 0.12, s * 1.1, "#3fae5a"); for i in 0..5 { let a = i * 1.2566; put_egg(x + sin(a) * s * 0.26, y + s * 1.2 + cos(a) * s * 0.26, z, s * 0.36, s * 0.36, s * 0.16, c); } put_ball(x, y + s * 1.2, z + s * 0.06, s * 0.28, "#ffb52e"); }
// Scenery is painted boards, as in a theater, each a little way before the last
fn board(x, y, z, w, h, c) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: 0.12, round: 0.05, color: c }); }
// A ring tipped toward the viewer: its near half passes before the planet, and the far half behind it
fn planet_ring(x, y, wide, high, thick, c) {
    let at = [];
    for i in 0..25 { let a = i * 0.2618; let u = sin(a) * wide; let v = 0.0 - cos(a) * high; at.push([x + u * 0.97 - v * 0.24, y + v * 0.97 + u * 0.24, if cos(a) >= 0.0 { -2.17 } else { -2.42 }]); }
    for i in 0..24 { let p = at[i]; let q = at[i + 1]; let dx = q[0] - p[0]; let dy = q[1] - p[1]; solid_can(#{ x: (p[0] + q[0]) / 2.0, y: (p[1] + q[1]) / 2.0, z: (p[2] + q[2]) / 2.0, w: thick, h: sqrt(dx * dx + dy * dy) + thick * 0.4, round: thick * 0.4, roll: atan(dx, dy).to_degrees(), color: c }); }
}
fn disc(x, y, z, w, c) { solid_can(#{ x: x, y: y, z: z, w: w, h: 0.12, tilt: 90, round: 0.04, color: c }); }
fn put_place(p) {
    board(0, 2.3, -2.5, 7.4, 5.2, ["#8fdcff", "#8f7af0", "#7fd4ff", "#1c1450", "#ffc2d6", "#5fbfae", "#4a4fb8", "#5a2050"][p]);
    switch p {
        0 => { disc(1.9, 3.3, -2.35, 1.0, "#ffd84a"); for i in 0..4 { disc(i * 2.0 - 3.0, -0.1 + i % 2 * 0.2, -2.2, 2.9, ["#6fd070", "#58bf66"][i % 2]); } for c in [[-1.7, 3.0], [0.4, 3.5]] { for k in 0..3 { disc(c[0] + k * 0.4 - 0.4, c[1] + (if k == 1 { 0.14 } else { 0.0 }), -2.3 + k * 0.02, 0.62, "#ffffff"); } } for i in 0..7 { put_flower(i * 0.85 - 2.6, 0.0, -1.75, 0.42, ["#ff5f8f", "#ffffff", "#a06bf5"][i % 3]); } }
        1 => { for x in [-2.1, 2.1] { board(x, 1.4, -2.2, 1.3, 2.8, "#c9bdf5"); solid_can(#{ x: x, y: 3.3, z: -2.2, w: 1.6, h: 1.1, top: 0.05, color: "#ff5f8f" }); board(x, 1.9, -2.12, 0.4, 0.7, "#5a45b0"); } board(0, 1.2, -2.3, 3.2, 2.4, "#b8a9f0"); for i in 0..5 { board(i * 0.68 - 1.36, 2.55, -2.3, 0.4, 0.4, "#b8a9f0"); } board(0, 0.6, -2.2, 1.1, 1.2, "#6a3fa8"); disc(0, 1.2, -2.2, 1.1, "#6a3fa8"); for x in [-1.05, 1.05] { board(x, 1.65, -2.2, 0.36, 1.0, "#ffc83d"); } }
        2 => { disc(-1.8, 3.2, -2.35, 0.95, "#fff2a0"); for r in 0..3 { for i in 0..9 { disc(i * 0.8 - 3.2 + r % 2 * 0.4, 0.75 - r * 0.32, -2.25 + r * 0.16, 1.0, ["#2f9fe0", "#45b4ee", "#6fcdf8"][r]); } } board(1.3, 1.45, -2.28, 1.5, 0.4, "#ff6a4a"); board(1.3, 2.3, -2.3, 0.08, 1.5, "#7a4fc0"); board(1.7, 2.4, -2.28, 0.62, 0.9, "#ffffff"); }
        3 => { for i in 0..26 { put_lamp(luck(i * 3) * 6.0 - 3.0, 0.9 + luck(i * 7) * 3.2, -2.4, 0.06 + luck(i) * 0.07, "#ffffff"); } disc(-1.5, 2.9, -2.3, 1.4, "#ff9a5a"); planet_ring(-1.5, 2.9, 1.08, 0.24, 0.1, "#ffd9a0"); planet_ring(-1.5, 2.9, 1.28, 0.31, 0.05, "#e0a9d8"); disc(2.0, 3.4, -2.3, 0.7, "#8fe0ff"); for i in 0..3 { disc(i * 2.4 - 2.4, -0.35, -2.1, 2.6, "#8a86c8"); } disc(1.7, 0.62, -1.96, 0.42, "#6a66a8"); }
        4 => { for i in 0..5 { board(i * 1.4 - 2.8, 2.3, -2.4, 0.7, 5.0, "#ffadc8"); } board(-1.8, 0.7, -2.1, 1.9, 1.4, "#f4f1fa"); for x in [-2.2, -1.4] { disc(x, 1.16, -2.0, 0.2, "#e0486a"); } board(-1.8, 0.5, -2.0, 1.2, 0.6, "#4a4668"); solid_can(#{ x: -1.8, y: 1.62, z: -2.1, w: 0.8, h: 0.44, round: 0.08, color: "#5a7cf0" }); board(1.2, 2.4, -2.3, 2.6, 0.14, "#e0486a"); for i in 0..5 { board(i * 0.46 + 0.28, 2.7, -2.25, 0.3, 0.46, ["#5fc8a8", "#ffc83d", "#a06bf5"][i % 3]); } board(1.4, 0.6, -2.1, 1.9, 1.2, "#5fc8a8"); }
        5 => { for i in 0..6 { let x = [-2.7, -1.6, -0.5, 0.7, 1.8, 2.8][i]; let z = -2.3 + i % 2 * 0.2; board(x, 0.6, z, 0.3, 1.4, "#7a4f98"); for k in 0..3 { solid_can(#{ x: x, y: 1.4 + k * 0.62, z: z, w: 1.6 - k * 0.36, h: 0.9, top: 0.1, round: 0.04, color: ["#2f9f6a", "#3fb87a"][i % 2] }); } } grow_toadstool(-2.2, 0, -1.7, 0.5, "#ff5f6f"); grow_toadstool(2.3, 0, -1.7, 0.5, "#ffb52e"); }
        6 => { for i in 0..6 { let h = [2.4, 3.3, 1.9, 2.8, 3.6, 2.2][i]; let x = i * 1.12 - 2.8; board(x, h / 2.0, -2.3 + i % 2 * 0.1, 1.05, h, ["#7a7ff0", "#e07ad0", "#5fb8e8"][i % 3]); for r in 0..(h / 0.55).to_int() { for k in [-1, 1] { if luck(i * 31 + r * 7 + k + 1) > 0.3 { board(x + k * 0.23, 0.4 + r * 0.52, -2.2 + i % 2 * 0.1, 0.2, 0.26, "#ffe79a"); } } } } }
        _ => { solid_can(#{ x: 0.2, y: 1.2, z: -2.3, w: 5.2, h: 2.4, top: 0.26, color: "#8a3f5f" }); solid_can(#{ x: 0.2, y: 2.42, z: -2.25, w: 1.4, h: 0.16, color: "#ffb52e", look: "glow" }); for i in 0..4 { board(i * 0.36 - 0.36, 2.1 - i % 2 * 0.3, -1.6 + i % 2 * 0.1, 0.2, 0.7 + i % 2 * 0.7, "#ff8a3d"); } for i in 0..4 { put_ball(luck(i * 3) * 2.4 - 1.0, 2.9 + i * 0.25, -2.3, 0.24, "#ffc83d"); } grow_palm(-2.5, 0, -1.8, 0.8, 1.9, 0.3); grow_palm(2.7, 0, -1.8, 0.7, 1.6, -0.3); }
    }
}
fn draw_theater(place, open, dark, moon) {
    sky("#2a0f3a", "#4a1a55"); haze("#2a0f3a", 24, 60); sunlight(-0.25, 0.8, 0.75, if dark { 0.3 } else { 1.0 });
    if model("place" + place) { put_place(place); end_model(); }
    solid_model("place" + place, #{});
    if model("house") {
        for i in 0..11 { solid_block(#{ x: i * 0.7 - 3.5, y: -0.12, z: -0.4, w: 0.68, h: 0.24, d: 4.2, round: 0.03, color: if i % 2 == 0 { "#d98ac0" } else { "#cf7cb6" } }); }
        solid_block(#{ x: 0, y: -0.75, z: 1.62, w: 40.0, h: 1.4, d: 0.24, round: 0.05, color: "#7a2468" }); solid_block(#{ x: 0, y: -0.08, z: 1.72, w: 40.0, h: 0.16, d: 0.2, round: 0.05, color: "#ffc83d" });
        for i in 0..7 { put_lamp(i * 0.8 - 2.4, 0.08, 1.74, 0.17, "#ffe9a8"); solid_can(#{ x: i * 0.8 - 2.4, y: -0.72, z: 1.76, w: 0.5, h: 0.1, tilt: 90, round: 0.03, color: "#ff9ac0" }); }
        // The arch, and the drape along its top
        for x in [-3.2, 3.2] { solid_can(#{ x: x, y: 2.2, z: 1.3, w: 0.6, h: 5.0, round: 0.08, color: "#ffd98a" }); for y in [0.0, 4.5] { solid_can(#{ x: x, y: y, z: 1.3, w: 0.86, h: 0.3, round: 0.08, color: "#ffc83d" }); } }
        solid_block(#{ x: 0, y: 5.0, z: 1.3, w: 40.0, h: 0.7, d: 0.7, round: 0.12, color: "#ffd98a" }); solid_star(#{ x: 0, y: 5.0, z: 1.72, w: 0.8, h: 0.8, d: 0.2, color: "#ff5f8f" });
        for i in 0..9 { solid_ball(#{ x: i * 0.8 - 3.2, y: 4.5, z: 1.1, w: 0.94, h: 1.1, d: 0.34, color: if i % 2 == 0 { "#d02a6a" } else { "#b81f5c" } }); put_ball(i * 0.8 - 3.2, 3.94, 1.15, 0.16, "#ffc83d"); }
        // The walls of the house to each side, with panels and lamps, for a wide screen
        for s in [-1, 1] {
            solid_block(#{ x: s * 11.6, y: 1.6, z: 1.2, w: 16.4, h: 8.0, d: 0.3, color: "#5a2058" });
            for i in 0..5 { let x = s * (4.9 + i * 2.3); solid_block(#{ x: x, y: 2.3, z: 1.38, w: 1.8, h: 3.7, d: 0.1, round: 0.05, color: "#ffc83d" }); solid_block(#{ x: x, y: 2.3, z: 1.42, w: 1.64, h: 3.54, d: 0.1, round: 0.05, color: "#7a2c70" }); solid_can(#{ x: x, y: 2.0, z: 1.56, w: 0.16, h: 0.5, top: 1.6, color: "#ffd98a" }); put_lamp(x, 2.45, 1.58, 0.34, "#ffe9a8"); }
        }
        solid_block(#{ x: 0, y: -4.4, z: 1.5, w: 40.0, h: 6.2, d: 0.2, color: "#43163f" });
        end_model();
    }
    solid_model("house", #{});
    // The curtain: folds that bunch up at the sides as it opens
    for s in [-1, 1] { for i in 0..7 { let shut = 0.24 + i * 0.5; let wide = 2.6 + i * 0.09; let x = shut + (wide - shut) * open; solid_can(#{ x: s * x, y: 2.2, z: 0.95 + (i % 2) * 0.1, w: 0.56 - open * 0.3, h: 4.5, round: 0.06, color: if i % 2 == 0 { "#d8306f" } else { "#bd2460" } }); } }
    if moon { put_lamp(-0.4, 3.3, -2.2, 0.9, "#fff3c8"); }
}
// Somebody, `t` seconds into a step, who was as `was` before it and is `a` after
fn draw_actor(i, was, a, b, t) {
    let one = this.show.cast[i]; let mine = b != () && b[0] == i; let m = if mine { b[1] } else { 0 }; let u = limit(t / 1.1, 0.0, 1.0); let s = ease(u);
    if !a.on && !(m == 2 && was.on && u < 1.0) { return; }
    let mix_in = |from, to| (if from { 1.0 - s } else { 0.0 }) + (if to { s } else { 0.0 });
    let x = was.x + (a.x - was.x) * s; let y = mix_in.call(was.up, a.up); let big = 1.0 + 0.45 * mix_in.call(was.big, a.big); let low = mix_in.call(was.hid, a.hid);
    let tall = 1.0 - 0.52 * low; let wide = 1.0 + 0.16 * low; let roll = 0.0; let tilt = 0.0; let turn = -a.x * 7.0;
    let side = if a.x < 0.0 || (a.x == 0.0 && i % 2 == 0) { -4.4 } else { 4.4 }; let half = sin(u * 3.1416); let hop = abs(sin(u * 9.42));
    switch m {
        1 => { if !was.on { x = side + (a.x - side) * s; turn += (if side < 0.0 { 50.0 } else { -50.0 }) * (1.0 - s); } y += hop * 0.3; }
        2 => { x = was.x + (side - was.x) * s; turn = if side < 0.0 { -60.0 } else { 60.0 }; y += hop * 0.3; }
        3 | 4 => { y += hop * 0.26; turn += (if m == 3 { -50.0 } else { 50.0 }) * half; }
        5 => { y += abs(sin(u * 6.2832)); tall *= 1.0 + 0.1 * sin(u * 12.566); }
        6 => { turn += 720.0 * s; y += half * 0.2; }
        7 => { x += sin(u * 12.566) * 0.36 * half; roll = sin(u * 12.566) * 17.0 * half; y += abs(sin(u * 12.566)) * 0.2 * half; }
        8 => { tilt = half * 42.0; }
        9 => { roll = sin(u * 15.7) * 13.0 * half; }
        14 => { x += sin(t * 60.0) * 0.035 * (1.0 - u * 0.4); }
        15 => { let k = sin((u * 2.0 % 1.0) * 3.1416); if u < 0.5 { tilt = -26.0 * k; } else if u < 1.0 { tilt = 34.0 * k; y += 0.24 * k; } }
        _ => {}
    }
    let lying = mix_in.call(was.down, a.down); roll += 84.0 * lying * if a.x > 0.6 { -1.0 } else { 1.0 };
    if a.up { y += wave(1.6, i) * 0.07 * y; }
    let mood = if a.down { "dizzy" } else { content("moods")[a.mood] };
    let wears = []; let hat = content("hats")[one.h]; let extra = content("extras")[one.x]; if hat != "" { wears.push(hat); } if extra != "" { wears.push(extra); }
    // (Whoever talks bobs with every word)
    let long = if mine { line_time(b[2]) } else { 0.0 }; if t < long - 0.6 { tall *= 1.0 + abs(sin(t * 13.0)) * 0.06; }
    let size = 1.12 * big;
    solid_goo(#{ name: "actor" + i, x: x, y: y, z: -0.1 + i % 2 * 0.5, w: size * wide, h: size * tall, color: content("colors")[one.c], marks: content("marks")[one.m], mark: if one.c == 7 { "#ff9ac0" } else { "#ffffff" }, eyes: content("eyes")[one.e], mood: mood, turn: turn, roll: roll, tilt: tilt, wears: wears });
    if t < long { this.words = [x, y + size * tall + (if hat == "" { 0.1 } else { 0.5 }), -0.1 + i % 2 * 0.5, b[2], one.n]; }
}
// What the stage does
fn draw_effect(b, t) {
    switch b[1] {
        0 => { if t > 0.12 && t < 0.62 { for i in 0..4 { solid_block(#{ x: 0.7 + (i % 2) * 0.34, y: 3.6 - i * 0.62, z: -1.7, w: 0.2, h: 0.8, d: 0.12, round: 0.04, roll: if i % 2 == 0 { 28 } else { -28 }, color: "#ffe27a", look: "glow" }); } } }
        3 => { for i in 0..34 { let y = 4.4 - (luck(i * 3) * 4.4 + t * 1.7) % 4.4; put_ball(luck(i * 7) * 5.6 - 2.8 + sin(t * 2.0 + i) * 0.1, y, luck(i * 5) * 2.4 - 1.5, 0.11, "#ffffff"); } }
        4 => { for i in 0..34 { let y = 4.6 - (luck(i * 3) * 1.6 + t * 2.4); if y > 0.03 { solid_block(#{ x: luck(i * 7) * 5.6 - 2.8, y: y, z: luck(i * 5) * 2.4 - 1.3, w: 0.15, h: 0.03, d: 0.1, round: 0.01, turn: i * 40 + t * 200, tilt: t * 300 + i * 30, color: ["#ff5f8f", "#ffc83d", "#5fd8e8", "#8fe06a"][i % 4] }); } } }
        5 => { for s in [-1, 1] { let x = s * (4.2 - 1.9 * sin(min(t / 1.4, 1.0) * 3.1416)); solid_can(#{ x: x, y: 3.0, z: 0.5, w: 0.14, h: 1.3, roll: s * 90, color: "#ffc83d" }); solid_can(#{ x: x - s * 0.75, y: 3.0, z: 0.5, w: 0.2, h: 0.4, top: 3.2, roll: s * 90, color: "#ffd84a" }); solid_block(#{ x: x, y: 2.68, z: 0.5, w: 0.5, h: 0.5, d: 0.05, round: 0.02, color: "#d8306f" }); } }
        7 => { for i in 0..18 { let y = luck(i * 3) * 1.4 - 1.2 + t * 2.4; if y > 0.0 { solid_ball(#{ x: luck(i * 7) * 5.2 - 2.6 + sin(t * 2.0 + i) * 0.14, y: y, z: luck(i * 5) * 2.0 - 1.0, size: 0.2 + luck(i) * 0.26, color: "#c8f2ff70", look: "jelly" }); } } }
        _ => {}
    }
}
// The house: two rows, seen from behind
fn draw_house(v) {
    if v <= 0.02 { return; }
    let cheer = min(this.fans, 1.0); let colors = content("colors"); let hats = ["", "party_hat", "bunny_ears", "top_hat", "bow", "sprout", "", "beanie", "cat_ears"]; let down = (1.0 - v) * 2.4;
    for i in 0..9 {
        let row = if i < 4 { 0 } else { 1 }; let x = if row == 0 { (i - 1.5) * 1.3 } else { (i - 6.0) * 1.2 };
        let up = switch this.mood { "sigh" => 0.0, "gasp" => sin(cheer * 3.1416) * 0.34, _ => abs(sin(this.time * 9.0 + i * 1.7)) * 0.26 * cheer }; let sway = if this.mood == "sigh" { sin(this.time * 4.0) * 9.0 * cheer } else { 0.0 };
        solid_goo(#{ name: "fan" + i, x: x, y: -1.75 - row * 0.62 - down + up, z: 2.7 + row, size: 1.0, color: colors[(i * 3 + 2) % 7], turn: 180, roll: sway, mood: "happy", wears: if hats[i] == "" { [] } else { [hats[i]] } });
        solid_block(#{ x: x, y: -1.95 - row * 0.62 - down, z: 3.32 + row, w: 1.05, h: 0.9, d: 0.2, round: 0.1, color: "#a01f58" });
    }
}
fn draw_scene(now, b, t, open) {
    this.words = (); let dark = now.dark; let place = now.place; let moon = now.moon; let stage = b != () && b[0] == 4;
    if stage {
        let fx = content("effects").len(); if b[1] == 1 { dark = dark || t > 0.3; } else if b[1] == 2 { dark = dark && t < 0.3; } else if b[1] == 8 { moon = true; }
        // (The curtain hides the change of scenery)
        if b[1] >= fx { open *= if t < 0.6 { 1.0 - ease(t / 0.6) } else if t < 0.9 { 0.0 } else { ease(min((t - 0.9) / 0.6, 1.0)) }; if t > 0.75 { place = b[1] - fx; moon = false; } }
    }
    this.look_at_stage(); this.draw_theater(place, open, dark, moon);
    let next = if b == () || stage { now } else { after(now, b) }; for i in 0..now.all.len() { this.draw_actor(i, now.all[i], next.all[i], b, t); }
    if stage { draw_effect(b, t); }
}
// What's being said, in a bubble over whoever says it
fn draw_words(top, bottom) {
    if this.words == () { return; }
    let w = this.words; let at = on_screen(w[0], w[1], w[2]); if at == () { return; }
    let line = said_in(w[3]); let two = line.len() > 20; let wide = if two { 0.62 } else { max(line.len() * 0.027 + 0.08, 0.3) }; let h = if two { 0.15 } else { 0.1 };
    let x = limit(at.x - wide / 2.0, 0.02, 0.98 - wide); let y = limit(at.y - h - 0.04, top, bottom - h);
    sign("arrow", limit(at.x - 0.03, x + 0.04, x + wide - 0.1), y + h - 0.03, 0.06, 0.06, "panel", 90); rect(x, y, wide, h, 0.045, "panel");
    if two { text_box(line, x + 0.03, y + 0.022, wide - 0.06, h - 0.035, 0.05, "ink"); } else { text(line, x + wide / 2.0, y + h / 2.0 + 0.006, 0.048, "ink"); }
    let name = content("names")[w[4]]; let nw = name.len() * 0.019 + 0.045; rect(x + 0.02, y - 0.026, nw, 0.042, 0.021, "button"); text(name, x + 0.02 + nw / 2.0, y - 0.004, 0.031, "light");
}

/* ---- Pictures ---- */

fn draw() {
    switch this.screen { "home" | "goal" => this.draw_home(), "play" => this.draw_play(), "end" => this.draw_end(), "dress" => this.draw_dress(), _ => this.draw_edit() }
    this.draw_note(if this.screen == "edit" { 0.62 } else { 0.2 }); this.draw_talk();
}
fn draw_play() {
    let r = this.run; let open = switch r.phase { "open" => ease(limit((r.t - 0.4) / 1.0, 0.0, 1.0)), "beat" => 1.0, _ => 1.0 - ease(limit((r.t - 0.2) / 0.9, 0.0, 1.0)) };
    this.draw_scene(r.now, if r.phase == "beat" { this.show.beats[r.i] } else { () }, r.t, open); this.draw_house(ease(this.view)); this.draw_words(0.19, 0.9);
    if this.fans > 0.0 {
        let k = 1.0 - min(this.fans / 1.5, 1.0); let words = switch this.mood { "laugh" => "Ha ha!", "gasp" => "Oooh!", "sigh" => "Awww!", _ => "Bravo!" }; let picture = took_sign(this.mood);
        for i in 0..3 { let x = [0.2, 0.52, 0.82][i]; let y = 1.17 - k * 0.12 - [0.0, 0.05, 0.02][i]; rect(x - 0.12, y, 0.24, 0.08, 0.04, "panel"); sign(picture[0], x - 0.1, y + 0.016, 0.048, 0.048, picture[1]); text(words, x + 0.03, y + 0.043, 0.042, "ink"); }
    }
    rect(0.03, 0.03, 0.12, 0.12, 0.04, paint("button")); rect(0.067, 0.067, 0.046, 0.046, 0.008, "light");
    rect(0.17, 0.045, 0.8, 0.085, 0.042, paint("shade")); text(this.name, 0.57, 0.08, fits(this.name, 0.7, 0.046), "light");
    let n = this.show.beats.len(); rect(0.2, 0.112, 0.74, 0.009, 0.004, "#ffffff30"); if r.i >= 0 { rect(0.2, 0.112, 0.74 * limit(min(r.i, n) * 1.0 / n, 0.02, 1.0), 0.009, 0.004, "star"); }
}
fn took_sign(how) { switch how { "laugh" => ["sun", "#d9820a"], "gasp" => ["bolt", "#7a4fe0"], "sigh" => ["heart", "#d23a5a"], _ => ["star", "#1f8f5a"] } }
fn draw_end() {
    // Everybody comes back for a bow
    let now = opening(this.show); for i in 0..now.all.len() { now.all[i].on = true; now.all[i].mood = 1; }
    this.draw_scene(now, (), 0.0, 1.0); this.draw_house(1.0);
    let n = roses(this.show);
    if model("rose") { solid_can(#{ x: 0.2, y: 0.02, w: 0.04, h: 0.5, roll: 90, color: "#3fae5a" }); solid_ball(#{ x: -0.08, y: 0.06, w: 0.2, h: 0.18, d: 0.2, color: "#ff3f6f" }); solid_ball(#{ x: -0.15, y: 0.08, w: 0.12, h: 0.12, d: 0.12, color: "#ff8aa8" }); solid_ball(#{ x: 0.22, y: 0.04, z: 0.07, w: 0.16, h: 0.03, d: 0.08, color: "#5fc87a" }); end_model(); }
    for i in 0..n * 5 { solid_model("rose", #{ x: luck(i * 7) * 4.6 - 2.3, y: 0.05, z: 0.9 + luck(i * 5) * 0.6, turn: i * 70, size: 1.0 }); }
    rect(0.05, 0.9, 0.9, 0.675, 0.05, "panel"); rect(0.05, 0.9, 0.9, 0.016, 0.008, paint("button"));
    let title = if this.won { content("goals")[this.goal].name + "!" } else { ["A lovely little show!", "They loved it!", "The house went wild!"][n - 1] }; text(title, 0.5, 0.965, fits(title, 0.8, 0.064), "ink");
    let i = 0; for k in [["laugh", "laughs"], ["gasp", "gasps"], ["sigh", "sighs"], ["clap", "claps"]] { let x = 0.1 + i * 0.205; let p = took_sign(k[0]); rect(x, 1.01, 0.19, 0.12, 0.03, "quiet"); sign(p[0], x + 0.024, 1.026, 0.054, 0.054, p[1]); text("" + this.took[k[0]], x + 0.13, 1.056, 0.06, "ink"); text(k[1], x + 0.095, 1.105, 0.036, "soft"); i += 1; }
    if this.won { sign("star", 0.1, 1.165, 0.09, 0.09, "star"); text_box("You did it! That's a star for your wall.", 0.21, 1.165, 0.7, 0.1, 0.046, "soft"); }
    else { text_box(if this.goal >= 0 && !this.guest { "Not quite what was asked for yet, but there were roses." } else { this.review() }, 0.1, 1.16, 0.8, 0.11, 0.044, "soft"); }
    for s in this.end_spots() { draw_button(s, s.label, if s.id == "again" { "teal" } else if s.id == "home" { "#7a5a98" } else { paint("button") }, true); }
}
// What it says in the paper the next day
fn review() {
    let n = house(this.show); let best = "clap"; for k in ["sigh", "gasp", "laugh"] { if n[k] > n[best] { best = k; } }
    if n[best] == 0 { return "\"Very calm. I had a lovely nap,\" says the paper."; }
    switch best { "laugh" => "\"I laughed so much that my hat fell off,\" says the paper.", "gasp" => "\"I hid under my seat. I'm going again tomorrow,\" says the paper.", "sigh" => "\"I used up nine handkerchiefs,\" says the paper.", _ => "\"I clapped until I was twice as wide,\" says the paper." }
}

fn flat_actor(a, x, y, s, mood) { let wears = []; let hat = content("hats")[a.h]; let extra = content("extras")[a.x]; if extra != "" { wears.push(extra); } if hat != "" { wears.push(hat); } goo_wearing(#{ x: x, y: y, size: s, color: content("colors")[a.c], mood: mood, eyes: content("eyes")[a.e] }, wears); }
// A picture of a move, or of what the stage does
fn move_picture(who, m, x, y, s, color) {
    if who == 4 {
        let fx = content("effects").len(); if m >= fx { place_picture(m - fx, x, y, s); return; }
        switch m {
            0 => sign("bolt", x, y, s, s, "#e0900a"), 1 => sign("moon", x, y, s, s, "#5a45b0"), 2 => sign("sun", x, y, s, s, "#e0900a"),
            3 => { for p in [[0.05, 0.1], [0.6, 0.0], [0.35, 0.4], [0.0, 0.68], [0.7, 0.62]] { oval(x + s * p[0], y + s * p[1], s * 0.28, s * 0.28, "#6fb8f0"); } }
            4 => { for i in 0..7 { rect(x + s * [0.05, 0.5, 0.75, 0.2, 0.55, 0.0, 0.72][i], y + s * [0.05, 0.0, 0.3, 0.4, 0.5, 0.75, 0.8][i], s * 0.24, s * 0.14, 0.004, ["#ff5f8f", "#e0900a", "#22b8b0"][i % 3], i * 40); } }
            5 => { sign("arrow", x, y + s * 0.1, s * 0.8, s * 0.8, "#e0900a", 180); rect(x + s * 0.5, y + s * 0.42, s * 0.5, s * 0.16, 0.006, "#e0900a"); }
            6 => { for k in 0..3 { line(x + s * (0.1 + k * 0.3), y + s * 0.15, x + s * (0.3 + k * 0.3), y + s * 0.85, 0.012, "#e0486a"); } }
            7 => { for p in [[0.0, 0.35, 0.5], [0.55, 0.05, 0.36], [0.55, 0.55, 0.42]] { ring(x + s * p[0], y + s * p[1], s * p[2], s * p[2], 0.008, "#22a0c8"); } }
            _ => oval(x + s * 0.1, y + s * 0.1, s * 0.8, s * 0.8, "#ffd35a")
        }
        return;
    }
    let k = s * 0.72; let gx = x + (s - k) / 2.0; let gy = y + s - k; let c = "#8a5fc8"; let a = s * 0.4;
    let one = |ox, oy, size, mood, turn| goo(#{ x: x + s * ox, y: y + s * oy, size: s * size, color: color, mood: mood, turn: turn });
    switch m {
        1 => { one.call(0.4, 0.28, 0.72, "happy", 0); sign("arrow", x - s * 0.18, y + s * 0.4, a, a, c); }
        2 => { one.call(-0.12, 0.28, 0.72, "happy", 0); sign("arrow", x + s * 0.76, y + s * 0.4, a, a, c); }
        3 => { one.call(0.3, 0.28, 0.72, "happy", 0); sign("arrow", x - s * 0.18, y + s * 0.4, a, a, c, 180); }
        4 => { one.call(0.0, 0.28, 0.72, "happy", 0); sign("arrow", x + s * 0.78, y + s * 0.4, a, a, c); }
        5 => { one.call(0.14, -0.05, 0.72, "joy", 0); rect(x + s * 0.25, y + s * 0.9, s * 0.5, s * 0.08, 0.004, c); }
        6 => { one.call(0.14, 0.28, 0.72, "dizzy", 0); ring(x - s * 0.02, y + s * 0.5, s * 1.04, s * 0.4, 0.008, c); }
        7 => { one.call(0.14, 0.28, 0.72, "joy", 16); for p in [[-0.08, 0.1], [0.84, 0.0]] { oval(x + s * p[0], y + s * (p[1] + 0.22), s * 0.18, s * 0.14, c); line(x + s * (p[0] + 0.16), y + s * (p[1] + 0.28), x + s * (p[0] + 0.16), y + s * (p[1] - 0.04), 0.006, c); } }
        8 => one.call(0.14, 0.28, 0.72, "sleepy", 38),
        9 => { one.call(0.14, 0.28, 0.72, "joy", 0); for d in [-1, 1] { line(x + s * (0.5 + d * 0.5), y + s * 0.2, x + s * (0.5 + d * 0.42), y + s * 0.42, 0.01, c); } }
        10 => goo(#{ x: x + s * 0.08, y: y + s * 0.6, w: s * 0.84, h: s * 0.4, color: color, mood: "worried" }),
        11 => one.call(-0.02, -0.06, 1.04, "joy", 0),
        12 => one.call(0.14, 0.26, 0.72, "dizzy", 82),
        13 => { sign("cloud", x + s * 0.2, y + s * 0.7, s * 0.6, s * 0.34, "#a9c8f0"); one.call(0.14, -0.06, 0.72, "surprised", 0); }
        14 => { one.call(0.14, 0.28, 0.72, "worried", 0); for d in [-0.02, 0.94] { for r in 0..2 { line(x + s * d, y + s * (0.4 + r * 0.3), x + s * (d + 0.08), y + s * (0.52 + r * 0.3), 0.008, c); } } }
        15 => { one.call(-0.08, 0.28, 0.72, "surprised", 0); for p in [[0.76, 0.4], [0.94, 0.56], [0.78, 0.74]] { oval(x + s * p[0], y + s * p[1], s * 0.13, s * 0.13, "#5fb8f0"); } }
        _ => one.call(0.14, 0.28, 0.72, "happy", 0)
    }
}
fn place_picture(p, x, y, s) {
    let c = [["#8fdcff", "#58bf66"], ["#8f7af0", "#c9bdf5"], ["#9fe0ff", "#2f9fe0"], ["#1c1450", "#8a86c8"], ["#ffc2d6", "#5fc8a8"], ["#8fd8c8", "#2f9f6a"], ["#4a4fb8", "#e07ad0"], ["#5a2050", "#ff8a3d"]][p];
    rect(x, y, s, s, 0.016, c[0]); rect(x, y + s * 0.7, s, s * 0.3, 0.012, c[1]);
    switch p {
        0 => sign("flower", x + s * 0.3, y + s * 0.34, s * 0.44, s * 0.44, "#ff5f8f"), 1 => sign("crown", x + s * 0.2, y + s * 0.2, s * 0.6, s * 0.56, "#ffc83d"), 2 => triangle(x + s * 0.3, y + s * 0.16, s * 0.46, s * 0.54, "#ffffff"), 3 => sign("star", x + s * 0.24, y + s * 0.12, s * 0.52, s * 0.52, "#ffd84a"),
        4 => worn_picture("chef_hat", x + s * 0.22, y + s * 0.16, s * 0.56, ""), 5 => triangle(x + s * 0.18, y + s * 0.1, s * 0.64, s * 0.66, "#1f7f52"), 6 => { rect(x + s * 0.16, y + s * 0.3, s * 0.28, s * 0.5, 0.004, "#5fb8e8"); rect(x + s * 0.52, y + s * 0.14, s * 0.3, s * 0.66, 0.004, "#ffe79a"); } _ => triangle(x + s * 0.12, y + s * 0.2, s * 0.76, s * 0.6, "#c0506a")
    }
}
fn tile(s, on) { if on { rect(s.x - 0.005, s.y - 0.005, s.w + 0.01, s.h + 0.01, 0.034, "button"); } rect(s.x, s.y, s.w, s.h, 0.03, if on { "#ffd9ea" } else { "#ffffff" }); }
fn chip(s, on) { rect(s.x, s.y, s.w, s.h, 0.036, if on { "button" } else { "#dcc8ea" }); text(s.label, s.x + s.w / 2.0, s.y + s.h / 2.0 + 0.002, fits(s.label, s.w - 0.02, 0.046), if on { "light" } else { "ink" }); }
fn back_button(s) { rect(s.x, s.y, s.w, s.h, 0.04, paint("button")); sign("arrow", s.x + 0.028, s.y + 0.028, 0.064, 0.064, "light", 180); }

fn draw_dress() {
    let now = opening(this.show); for i in 0..now.all.len() { now.all[i].on = i == this.who; } now.all[this.who].x = 0.0; now.all[this.who].mood = 1; this.draw_scene(now, (), 0.0, 1.0);
    rect(0.0, 0.735, 1.0, 0.9, 0.04, "#efe2f6"); let a = this.show.cast[this.who]; let title = content("names")[a.n]; rect(0.03, 0.04, 0.66, 0.085, 0.042, paint("shade")); text(title, 0.36, 0.084, fits(title, 0.6, 0.05), "light");
    let c = content("colors")[a.c]; let k = 0.092; let worn = switch this.dress { "color" => a.c, "marks" => a.m, "eyes" => a.e, "hat" => a.h, "extra" => a.x, _ => a.n }; let open = index_in(["color", "marks", "eyes", "hat", "extra", "part"], this.dress);
    for s in this.dress_spots() {
        if s.id == "done" { draw_button(s, s.label, "teal", true); continue; }
        if s.id.starts_with("dress") { chip(s, s.id == "dress" + open); continue; }
        let i = parse_int(s.id.sub_string(4)); let mx = s.x + s.w / 2.0; let y = s.y + 0.014; tile(s, i == worn);
        switch this.dress {
            "part" => { text(s.label, mx, s.y + s.h / 2.0 + 0.002, fits(s.label, s.w - 0.03, 0.044), "ink"); continue; }
            "color" => goo(#{ x: mx - k / 2.0, y: y, size: k, color: content("colors")[i], mood: "happy" }),
            "marks" => goo(#{ x: mx - k / 2.0, y: y, size: k, color: c, mood: "happy", marks: content("marks")[i], mark: if a.c == 7 { "#ff9ac0" } else { "#ffffff" } }),
            "eyes" => goo(#{ x: mx - k / 2.0, y: y, size: k, color: c, mood: "happy", eyes: content("eyes")[i] }),
            _ => { let n = content(if this.dress == "hat" { "hats" } else { "extras" })[i]; if n == "" { sign("cross", mx - 0.03, y + 0.018, 0.06, 0.06, "#c9b6dc"); } else { worn_picture(n, mx - k / 2.0, y, k, ""); } }
        }
        text(s.label, mx, s.y + s.h - 0.031, fits(s.label, s.w - 0.02, 0.036), "ink");
    }
}
fn draw_edit() {
    let beats = this.show.beats; let b = beats[this.at]; let tab = this.tab;
    if tab == "place" { this.draw_scene(opening(this.show), (), 0.0, 1.0); }
    else { let now = before(this.show, this.at); if this.act > 8.0 { this.draw_scene(after(now, b), (), 0.0, 1.0); } else { this.draw_scene(now, b, this.act, 1.0); } this.draw_words(0.27, 0.68); }
    rect(0.0, 0.735, 1.0, 0.9, 0.04, "#efe2f6");
    let title = if this.goal >= 0 { content("goals")[this.goal].name } else { this.name }; rect(0.17, 0.045, 0.53, 0.09, 0.042, paint("shade")); text(title, 0.435, 0.091, fits(title, 0.47, 0.046), "light");
    if this.goal >= 0 {
        let needs = content("goals")[this.goal].needs; let w = 0.94 / needs.len();
        for i in 0..needs.len() {
            let n = need(this.show, needs[i]); let ok = n[0] >= n[1]; let x = 0.03 + i * w; let words = if ok || n[1] < 2 { n[2] } else if n[2].starts_with("" + n[1] + " ") { "" + n[0] + "/" + n[2] } else { n[2] + " " + n[0] + "/" + n[1] };
            rect(x, 0.165, w - 0.012, 0.072, 0.03, if ok { "good" } else { "panel" }); if ok { sign("check", x + 0.014, 0.183, 0.036, 0.036, "light"); }
            text(words, x + (w - 0.012) / 2.0 + if ok { 0.022 } else { 0.0 }, 0.203, fits(words, w - if ok { 0.09 } else { 0.03 }, 0.042), if ok { "light" } else { "ink" });
        }
    }
    let color = if b[0] < 4 { content("colors")[this.show.cast[b[0]].c] } else { "#a06bf5" };
    for s in this.edit_spots() {
        let mx = s.x + s.w / 2.0; let my = s.y + s.h / 2.0; let id = s.id;
        if id.starts_with("beat") {
            let i = parse_int(id.sub_string(4)); let k = beats[i]; tile(s, i == this.at && tab != "place"); let c = if k[0] < 4 { content("colors")[this.show.cast[k[0]].c] } else { "#a06bf5" };
            move_picture(k[0], k[1], mx - 0.032, s.y + 0.032, 0.064, c); text("" + (i + 1), s.x + 0.022, s.y + 0.022, 0.032, "soft"); if k[2] > 0 { rect(s.x + s.w - 0.05, s.y + 0.008, 0.042, 0.026, 0.012, "button"); for d in 0..3 { oval(s.x + s.w - 0.041 + d * 0.01, s.y + 0.018, 0.006, 0.006, "light"); } }
            rect(s.x + 0.02, s.y + s.h - 0.017, s.w - 0.04, 0.009, 0.004, c); continue;
        }
        if id.starts_with("tab_") { chip(s, id == "tab_" + tab); continue; }
        if id.starts_with("move") { let i = parse_int(id.sub_string(4)); tile(s, i == b[1]); let k = min(s.h - 0.066, 0.07); move_picture(b[0], i, mx - k / 2.0, s.y + 0.01, k, color); text(s.label, mx, s.y + s.h - 0.03, fits(s.label, s.w - 0.02, 0.036), "ink"); continue; }
        if id.starts_with("mood") { let i = parse_int(id.sub_string(4)); tile(s, i == b[3]); goo(#{ x: mx - 0.05, y: s.y + 0.025, size: 0.1, color: color, mood: content("moods")[i], eyes: content("eyes")[this.show.cast[b[0]].e] }); text(worn_name(content("moods")[i]), mx, s.y + s.h - 0.03, 0.038, "ink"); continue; }
        if id.starts_with("group") { let i = parse_int(id.sub_string(5)); let on = i == this.group; rect(s.x, s.y, s.w, s.h, 0.03, if on { "teal" } else { "#ffffff" }); text(s.label, mx, my + 0.001, 0.04, if on { "light" } else { "ink" }); continue; }
        if id.starts_with("line") { let i = (this.group - 1) * 12 + parse_int(id.sub_string(4)) + 1; tile(s, b[2] == i); let words = s.label; if words.len() > 22 { text_box(words, s.x + 0.012, s.y + 0.003, s.w - 0.024, s.h - 0.006, 0.035, "ink"); } else { text(words, mx, my + 0.001, 0.036, "ink"); } continue; }
        if id.starts_with("open") && id != "opening" { let i = parse_int(id.sub_string(4)); tile(s, i == this.show.place); place_picture(i, mx - 0.06, s.y + 0.016, 0.12); text(s.label, mx, s.y + s.h - 0.024, 0.038, "ink"); continue; }
        if id.starts_with("who") {
            let i = parse_int(id.sub_string(3)); tile(s, i == b[0]);
            if i == 4 { rect(mx - 0.05, s.y + 0.03, 0.1, 0.1, 0.012, "#7a2468"); for d in [-0.05, 0.014] { rect(mx + d, s.y + 0.03, 0.036, 0.09, 0.01, "#ff5f8f"); } rect(mx - 0.056, s.y + 0.12, 0.112, 0.018, 0.006, "star"); } else { flat_actor(this.show.cast[i], mx - 0.045, s.y + 0.045, 0.09, "happy"); }
            text_box(s.label, s.x + 0.006, s.y + s.h - 0.068, s.w - 0.012, 0.064, 0.031, "ink"); continue;
        }
        switch id {
            "home" => back_button(s),
            "play" => { rect(s.x, s.y, s.w, s.h, 0.04, "teal"); sign("arrow", s.x + 0.02, my - 0.027, 0.054, 0.054, "light"); text("Play", s.x + 0.155, my + 0.003, 0.054, "light"); }
            "opening" => { tile(s, tab == "place"); place_picture(this.show.place, mx - 0.034, s.y + 0.018, 0.068); text("Place", mx, s.y + s.h - 0.019, 0.03, "ink"); }
            "add" => { rect(s.x, s.y, s.w, s.h, 0.03, "teal"); rect(mx - 0.026, my - 0.006, 0.052, 0.012, 0.004, "light"); rect(mx - 0.006, my - 0.026, 0.012, 0.052, 0.004, "light"); }
            "newactor" => { rect(s.x, s.y, s.w, s.h, 0.03, "#dcc8ea"); rect(mx - 0.032, my - 0.028, 0.064, 0.014, 0.005, "button"); rect(mx - 0.007, my - 0.053, 0.014, 0.064, 0.005, "button"); text("New actor", mx, s.y + s.h - 0.038, 0.034, "ink"); }
            "dressup" => draw_button(s, s.label, "teal", true),
            _ => draw_button(s, s.label, "#7a5a98", true)
        }
    }
    if tab == "say" && this.group == 0 { text_box("Not a word. Sometimes that's the best line of all.", 0.1, 1.25, 0.8, 0.12, 0.046, "soft"); }
}

// The front of the theater: the stage with its curtain half open, and posters below
fn draw_home() {
    this.look_at_stage(); this.draw_theater(1, 0.72 + wave(0.5, 0) * 0.03, false, false);
    solid_goo(#{ name: "cue", x: -0.72, y: 0, z: 0.5, size: 1.1, color: "#ffb52e", mood: "joy", turn: 8, wears: ["headphones"] }); solid_goo(#{ name: "hero", x: 0.72, y: abs(wave(2.0, 0)) * 0.06, z: 0.5, size: 1.1, color: "hero", mood: "joy", turn: -8, wears: ["crown", "cape"] });
    // (Up to the stage's edge, so its lights are the top of the wall)
    plain_rect(-1.6, 0.68, 4.2, 2.0, "#2a0f3a"); rect(0.12, 0.03, 0.76, 0.12, 0.05, paint("shade")); text("Goo Theater", 0.5, 0.093, 0.098, "star");
    if this.screen == "goal" { this.draw_goal(); return; }
    let goals = content("goals"); let shows = content("shows"); rect(0.0, 0.415, 1.0, 1.25, 0.05, "#2a0f3a");
    for s in this.home_spots() {
        let mx = s.x + s.w / 2.0; let id = s.id;
        if id.starts_with("shelf") { let on = id == "shelf" + this.shelf; rect(s.x, s.y, s.w, s.h, 0.04, if on { "button" } else { "#5a3570" }); text(s.label, mx, s.y + s.h / 2.0 + 0.002, 0.048, "light"); }
        else if id.starts_with("slot") {
            let i = parse_int(id.sub_string(4)); let code = this.shows[i];
            if code == "" { rect(s.x, s.y, s.w, s.h, 0.03, "#432058"); frame(s.x + 0.01, s.y + 0.01, s.w - 0.02, s.h - 0.02, 0.024, 0.005, "#ffffff48"); rect(mx - 0.045, s.y + 0.176, 0.09, 0.018, 0.006, "star"); rect(mx - 0.009, s.y + 0.14, 0.018, 0.09, 0.006, "star"); text("New show", mx, s.y + 0.31, 0.046, "light"); continue; }
            let show = glance(code); rect(s.x, s.y, s.w, s.h, 0.03, "panel"); place_picture(show.place, s.x + 0.02, s.y + 0.02, s.w - 0.04); let n = show.cast.len(); for k in 0..n { flat_actor(show.cast[k], mx - 0.04 + (k - (n - 1) / 2.0) * 0.078, s.y + 0.165, 0.08, "joy"); }
            text("Show " + (i + 1), mx, s.y + 0.315, 0.048, "ink"); let many = show.steps; text_left("" + many + if many == 1 { " step" } else { " steps" }, s.x + 0.028, s.y + 0.4, 0.036, "soft");
        }
        else if id.starts_with("bin") { let sure = id == "bin" + this.sure; rect(s.x + 0.01, s.y + 0.01, 0.07, 0.07, 0.03, if sure { "bad" } else { "#7a5a98" }); sign(if sure { "check" } else { "cross" }, s.x + 0.027, s.y + 0.027, 0.036, 0.036, "light"); }
        else if id.starts_with("goal") {
            let i = parse_int(id.sub_string(4)); let g = goals[i]; let on = this.stars.contains(i); rect(s.x, s.y, s.w, s.h, 0.03, if on { "#fff0c8" } else { "panel" }); sign(g.sign, mx - 0.045, s.y + 0.02, 0.09, 0.09, if on { "#d08a08" } else { "#a98bc8" });
            text_box(g.name, s.x + 0.015, s.y + 0.118, s.w - 0.03, 0.1, 0.04, "ink"); if on { sign("check", s.x + s.w - 0.062, s.y + 0.016, 0.046, 0.046, "good"); }
        }
        else { let w = shows[parse_int(id.sub_string(5))]; let show = glance(w.code); rect(s.x, s.y, s.w, s.h, 0.035, "panel"); place_picture(show.place, s.x + 0.02, s.y + 0.02, 0.19); for k in 0..2 { flat_actor(show.cast[k], s.x + 0.035 + k * 0.083, s.y + 0.12, 0.078, "joy"); } text_left(w.name, s.x + 0.235, s.y + 0.09, fits(w.name, 0.49, 0.056), "ink"); text_left(counted(show.steps, "step"), s.x + 0.235, s.y + 0.15, 0.04, "soft"); rect(s.x + s.w - 0.14, s.y + 0.06, 0.11, 0.11, 0.04, "teal"); sign("arrow", s.x + s.w - 0.112, s.y + 0.088, 0.054, 0.054, "light"); }
    }
    let words = ["Tap a poster to write a show", "" + this.stars.len() + " of " + goals.len() + " stars", ""][this.shelf]; text(words, 0.5, 1.555, 0.042, "#e6cdf2");
}
fn draw_goal() {
    let g = content("goals")[this.goal]; rect(0.06, 0.47, 0.88, 0.9, 0.05, "panel"); rect(0.06, 0.47, 0.88, 0.016, 0.008, paint("button")); text(g.name, 0.5, 0.56, fits(g.name, 0.76, 0.072), "ink");
    goo_wearing(#{ x: 0.12, y: 0.7, size: 0.15, color: content("colors")[(this.goal * 3 + 1) % 7], mood: "happy" }, [["monocle", "bow", "top_hat", "flowers"][this.goal % 4]]);
    rect(0.31, 0.64, 0.58, 0.22, 0.04, "quiet"); text_box(g.says, 0.33, 0.655, 0.54, 0.19, 0.046, "ink");
    for i in 0..g.needs.len() { let n = need(new_show(0), g.needs[i]); let y = 0.91 + i * 0.066; sign(g.sign, 0.16, y - 0.023, 0.046, 0.046, "#c22a68"); text_left(n[2], 0.23, y + 0.002, 0.05, "ink"); }
    for s in this.spots() { if s.id == "take" { draw_button(s, s.label, paint("button"), true); } else { back_button(s); } }
}

/* ---- A demo ---- */
// The last steps of a show are written, one choice at a time, and then the curtain opens for all of it

fn watch_start() {
    this.told = content("tale").keys(); this.talk = []; let s = content("shows"); this.want = unfold(s[random(s.len())].code);
    let first = 3; let show = this.want; show.beats = show.beats.extract(0, first); this.write_at(0, show); this.screen = "edit"; this.at = first - 1; this.acts = 0;
}
fn next_press() {
    if this.screen == "play" { return (); }
    if this.screen == "end" { this.acts += 1; return if this.acts > 1 { "next" } else { ["wait", 4.0] }; }
    let n = this.show.beats.len(); let b = this.show.beats[this.at]; let to = this.want.beats[this.at];
    if this.act < 8.0 && b != to { return (); }
    let tab = "";
    let id = if b[0] != to[0] { tab = "who"; "who" + to[0] }
        else if b[1] != to[1] { tab = "move"; "move" + to[1] }
        else if b[0] < 4 && b[2] != to[2] { tab = "say"; let g = if to[2] == 0 { 0 } else { (to[2] - 1) / 12 + 1 }; if this.group != g || g == 0 { "group" + g } else { "line" + (to[2] - 1) % 12 } }
        else if b[0] < 4 && b[3] != to[3] { tab = "feel"; "mood" + to[3] }
        else { "" };
    if id == "" { return if this.act < 8.0 { () } else if n < min(6, this.want.beats.len()) { ["spot", "add"] } else { #{ act: ["spot", "play"], aim: 1.2 } }; }
    if this.tab != tab { return ["spot", "tab_" + tab]; }
    #{ act: ["spot", id], aim: 0.9 }
}
