// Lost in the Goo Lands. The words and the puzzles are all in the game's content, so the story changes there:
// - `chapters` has each chapter's name, first scene, goal, and opening lines. `scene x` lists what can be tapped in a scene (`at` is
//   its middle in the scene, and w and h how much of the view it takes), and `words x` what tapping it says: `look` lines, one after
//   another, and `no` for things from the bag that do nothing there.
// - `steps 1` has a chapter's puzzle steps. A step is done once, for good: it `needs` others, `takes` things from the bag, and `gives`
//   some. Its kind is tap, use (something from the bag), ask (a choice in a talk), mix (two things from the bag), or panel. Nothing
//   else changes what can be done, so there's no way to get stuck. `tell 1` has what's said for each, and its three hints.
// - `talk x` has a talk's parts: what's said, then what you can answer.
// A line is "who: words", with "you" for the blue goo, or only words for what happens.

fn theme() { #{ button: "button", panel: "panel", ink: "ink", star: "gold", shade: "shade", off: "off" } }

fn start(puzzle) {
    let game = #{
        ch: 0, scene: "", done: [], bag: [], held: "", heard: #{}, asked: [], glow: #{},
        talk: [], said: 0, quiet: 0.0, node: "", soft: false, then: "", log: [], sheet: "", card: "", deep: #{},
        arms: [2, 0, 1], dials: [0, 0, 0], notes: [], says: "", played: 0, x: 0.0, z: 2.4, tx: 0.0, tz: 2.4, turn: 0.0,
        zoom: 0.0, who: "", fresh: 1.0, poked: "", pokes: 0, show: false, keys: false, time: 0.0, page: 0
    };
    game.begin(1);
    game
}

/* ---- What was done, and what can be done ---- */

fn is_done(id) { this.done.contains(id) }
fn all_done(needs) { if needs == () { return true; } for id in needs { if !this.done.contains(id) { return false; } } true }
fn steps() { content("steps " + this.ch) }
fn told_of(id) { content("tell " + this.ch)[id] }
fn ready(s) { !this.done.contains(s.id) && this.all_done(s.needs) }
fn things() { let all = []; for t in content("scene " + this.scene).things { if t.shows == () || this.done.contains(t.shows) { all.push(t); } } all }
fn thing_of(id) { for t in this.things() { if t.id == id { return t; } } if id == "you" { return #{ id: "you", name: if demo() { "Blue" } else { "You" }, the: if demo() { "Blue" } else { "yourself" }, at: [this.x, 0.7, this.z] }; } () }
fn item_of(id) { content("items")[id] }

fn begin(ch) {
    this.ch = ch;
    let c = content("chapters")[ch - 1];
    // (Only what the new chapter still has a use for comes along)
    let keep = [];
    for id in this.bag { for s in content("steps " + ch) { if s.takes != () && s.takes.contains(id) && !keep.contains(id) { keep.push(id); } } }
    this.bag = keep;
    this.held = ""; this.sheet = ""; this.asked = []; this.glow = #{};
    this.arrive(c.start);
    this.x = 0.0; this.tx = 0.0;
    this.card = "chapter";
}
fn opening() { this.card = ""; this.say(content("chapters")[this.ch - 1].intro, false); }

fn arrive(scene) {
    this.scene = scene; this.fresh = 0.0; this.zoom = 0.0; this.who = ""; this.poked = ""; this.held = "";
    this.x = 0.0; this.z = 3.0; this.tx = 0.0; this.tz = 1.9; this.turn = 0.0;
}
fn travel(scene) { sound("door"); this.arrive(scene); }
// Which of the chapter's places can be gone to
fn is_open(scene) { let s = content("places")[scene]; s.ch == this.ch && (s.needs == () || this.done.contains(s.needs)) }

// Does a step, with everything it changes, and tells about it
fn do_step(s) {
    let t = this.thing_of(s.at);
    if s.takes != () { for id in s.takes { let i = this.bag.index_of(id); if i >= 0 { this.bag.remove(i); } } }
    if s.gives != () { for id in s.gives { if !this.bag.contains(id) { this.bag.push(id); } } }
    this.done.push(s.id);
    if s.also != () { for id in s.also { if !this.done.contains(id) { this.done.push(id); } } }
    this.held = "";
    if t != () { this.light_up(t.at[0], t.at[2]); }
    sound(if s.sound != () { s.sound } else if s.gives != () { "take" } else { "good" });
    burst(0.5, 0.75, "gold", 14);
    this.say(this.told_of(s.id).says, false);
    if s.end == true { this.then = "end"; }
}
fn light_up(x, z) { let all = this.glow[this.scene] ?? []; all.push([x, z]); this.glow[this.scene] = all; this.fresh = 0.0; }

/* ---- Talking ---- */

// A line as [who, words]. Nobody says what only happens.
fn line_of(words) {
    let i = words.index_of(": ");
    if i > 0 && i < 9 { let who = words.sub_string(0, i); if content("people")[who] != () { return [who, words.sub_string(i + 2)]; } }
    ["", words]
}
// `soft` lines are only a remark, so the next thing can be tapped without closing them first
fn say(lines, soft) {
    if type_of(lines) == "string" { lines = [lines]; }
    let all = []; for l in lines { all.push(line_of(l)); }
    this.talk = all; this.said = 0; this.quiet = 0.0; this.soft = soft && all.len() == 1; this.then = "";
    this.speak();
}
// Kept to be read again
fn write(l) { this.log.push(l); while this.log.len() > 30 { this.log.remove(0); } }
fn speak() {
    let l = this.talk[this.said];
    this.write(l);
    sound(if l[0] == "" { "tap" } else { "voice " + (content("people")[l[0]].voice ?? 2) });
    if l[0] != "" && l[0] != "you" { this.who = l[0]; }
}
fn hush() {
    this.talk = []; this.said = 0; this.soft = false;
    let then = this.then; this.then = "";
    // (A demo tells nothing of the next chapter)
    if then == "end" && demo() { this.node = ""; this.over = true; return; }
    if then == "end" { this.node = ""; this.card = if this.ch < content("chapters").len() { "" } else { "end" }; if this.card == "" { this.begin(this.ch + 1); } else { fireworks(["gold", "hero", "rose", "leaf"], 0.5); sound("won"); } return; }
    if this.node != "" {
        let n = this.node_of(this.node);
        if n.asks == () { if n.next != () { this.open_node(this.node.split("/")[0], n.next); } else { this.node = ""; this.who = ""; } }
    } else { this.who = ""; }
}
fn go_on() {
    if this.quiet < 0.25 { return; }
    this.said += 1; this.quiet = 0.0;
    if this.said >= this.talk.len() { sound("tap"); this.hush(); } else { this.speak(); }
}
fn node_of(node) { let p = node.split("/"); content("talk " + p[0]).nodes[p[1]] }
fn open_node(talk, node) {
    this.node = talk + "/" + node; this.held = "";
    let n = this.node_of(this.node);
    this.say(n.says, false);
}
// The part of a talk to begin with is the last one whose step is done
fn begin_talk(talk) {
    let part = ""; for s in content("talk " + talk).start { if s[0] == "" || this.done.contains(s[0]) { part = s[1]; } }
    this.open_node(talk, part);
}
fn choosing() { this.node != "" && this.talk.is_empty() }
// What can be answered now, each with its place in the talk
fn answers() {
    let all = [];
    let list = this.node_of(this.node).asks;
    for i in 0..list.len() {
        let a = list[i];
        if !this.all_done(a.needs) || (a.unless != () && this.done.contains(a.unless)) { continue; }
        if a.step != () { let s = this.step_named(a.step); if !this.ready(s) { continue; } }
        a.i = i; all.push(a);
    }
    all
}
fn step_named(id) { for s in this.steps() { if s.id == id { return s; } } }
fn answer(i) {
    let a = this.node_of(this.node).asks[i];
    let key = this.node + "/" + i; if !this.asked.contains(key) { this.asked.push(key); }
    let talk = this.node.split("/")[0];
    this.write(["you", a.t]);
    sound("voice 2");
    if a.step != () { this.node = ""; this.do_step(this.step_named(a.step)); if a.next != () { this.node = talk + "/" + a.next; } }
    else if a.next != () { this.open_node(talk, a.next); }
    else { this.node = ""; this.who = ""; }
}

/* ---- Tapping things, and using what's in the bag ---- */

fn walk_to(t) {
    if t.id == "you" { return; }
    let w = content("scene " + this.scene).walk;
    let side = if t.at[0] > 0.0 { -1.0 } else { 1.0 };
    this.tx = limit(t.at[0] + side * 1.15, -w[2], w[2]); this.tz = limit(t.at[2] + 1.1, w[0], w[1]);
}
fn poke(id) { this.poked = id; this.pokes += 1; }
// The next line of a list, counted for each thing by itself, so nothing is said twice before everything was said once
fn next_of(key, list) { let n = this.heard[key] ?? 0; this.heard[key] = n + 1; list[n % list.len()] }

fn tap(id) {
    let t = this.thing_of(id);
    if t == () { return; }
    this.node = ""; this.talk = []; this.who = "";
    this.walk_to(t); this.poke(id);
    if this.held != "" { let item = this.held; this.held = ""; this.use_on(item, t); return; }
    let late = ();
    for s in this.steps() {
        if s.at != id || (s.scene != () && s.scene != this.scene) || this.done.contains(s.id) { continue; }
        if s.kind == "tap" && this.all_done(s.needs) { this.do_step(s); return; }
        if s.kind != "tap" && s.kind != "ask" { let b = this.told_of(s.id).before; if b != () { late = [s.id, b]; } }
        else if s.kind == "tap" && this.told_of(s.id).before != () { late = [s.id, this.told_of(s.id).before]; }
    }
    if t.to != () && (t.needs == () || this.done.contains(t.needs)) { this.travel(t.to); return; }
    if t.panel != () && (t.panel == "tune" || late == () && !this.panel_done(t.panel)) { sound("tap"); this.sheet = t.panel; this.says = ""; return; }
    if t.talk != () { this.begin_talk(t.talk); return; }
    if t.sound != () { sound(t.sound); }
    let lines = if late != () { late[1] } else if id == "you" { content("words you").look[this.ch - 1] } else { content("words " + this.scene)[id].look };
    this.say(this.next_of(if late != () { "before " + late[0] } else { this.scene + "/" + id + if id == "you" { "" + this.ch } else { "" } }, lines), true);
}
fn panel_done(panel) { for s in this.steps() { if s.panel == panel && !this.done.contains(s.id) { return false; } } true }

fn filled(words, item, t) {
    let the = t.the; let a = this.item_of(item).name;
    words.replace("{thing}", the); words.replace("{Thing}", capital(the)); words.replace("{item}", a); words.replace("{Item}", capital(a)); words.replace("{ITEM}", a.to_upper());
    words
}
fn capital(words) { words.sub_string(0, 1).to_upper() + words.sub_string(1) }

fn use_on(item, t) {
    let not_yet = ();
    for s in this.steps() {
        if s.at != t.id || s.item != item || (s.scene != () && s.scene != this.scene) || this.done.contains(s.id) { continue; }
        if this.all_done(s.needs) { if s.kind == "ask" { this.open_node(t.talk, item); } else { this.do_step(s); } return; }
        not_yet = this.told_of(s.id).not_yet;
    }
    if not_yet != () { this.say(not_yet, false); return; }
    // (Something else than was meant, so it gets an answer of its own)
    let own = if t.id == "you" { content("words you").no[item] } else { let w = content("words " + this.scene)[t.id]; if w == () || w.no == () { () } else { w.no[item] } };
    if own == () { let list = if t.who != () { content("people")[t.who].no } else { this.item_of(item).no }; own = this.filled(this.next_of(if t.who != () { "no " + t.who } else { "no " + item }, list), item, t); }
    this.say(own, true);
}
fn mix(a, b) {
    this.node = ""; this.held = "";
    for s in this.steps() { if s.kind == "mix" && s.mix.contains(a) && s.mix.contains(b) && this.ready(s) { this.do_step(s); return; } }
    let key = if a < b { a + "+" + b } else { b + "+" + a };
    this.say(content("pairs")[key] ?? "They've nothing to say to each other.", true);
}
fn pick_up(id) {
    if !this.bag.contains(id) { return; }
    if this.held == id { this.held = ""; sound("tap"); } else if this.held != "" { this.mix(this.held, id); } else { this.held = id; sound("take"); }
}

/* ---- Things to set and to play ---- */

fn named_step(panel) { for s in this.steps() { if s.panel == panel { return s; } } () }
fn turn_arm(i) {
    this.arms[i] = (this.arms[i] + 1) % 3; sound("click");
    this.says = this.next_of("arms", content("panels").arms);
    if this.arms == [0, 1, 2] { this.sheet = ""; this.do_step(this.named_step("arms")); }
}
fn turn_dial(i) {
    this.dials[i] = (this.dials[i] + 1) % 3; sound("click");
    this.says = this.next_of("dials", content("panels").dials);
    if this.dials == [1, 2, 0] { this.sheet = ""; this.do_step(this.named_step("dials")); }
}
fn play_note(n) {
    this.played = n; this.pokes += 1;
    if n == 3 && !this.is_done("dry") { sound("pff"); this.says = "Pff, says the third one. It's full of drips."; this.notes = []; return; }
    sound("note " + n); this.says = "";
    this.notes.push(n); if this.notes.len() > 6 { this.notes.remove(0); }
    if this.notes == [2, 4, 5, 3, 2, 1] && !this.is_done("tune") { this.sheet = ""; this.notes = []; this.do_step(this.named_step("tune")); }
}

/* ---- Hints ---- */

// The first step that can be done now. There's always one, which a test checks for every way to play.
fn next_step() { for s in this.steps() { if this.ready(s) { return s; } } () }

/* ---- What was pressed ---- */


fn view_from() { content("scene " + this.scene).view }
fn look_from() { let v = this.view_from(); camera(v[0], v[1], v[2], v[3], v[4], v[5], v[6]); }

fn answer_spots() {
    let list = this.answers(); let n = list.len(); let all = [];
    for i in 0..n { all.push(#{ id: "say " + list[i].i, x: 0.04, y: view_height() - 0.03 - (n - i) * 0.112, w: 0.92, h: 0.1, label: list[i].t }); }
    all
}
fn bag_spots() {
    let all = []; let n = this.bag.len(); if n == 0 { return all; }
    let w = min(0.94 / n, 0.17);
    for i in 0..n { all.push(#{ id: "bag " + this.bag[i], x: 0.5 - w * n / 2.0 + i * w + 0.006, y: view_height() - 0.185, w: w - 0.012, h: 0.16, label: this.item_of(this.bag[i]).name, drag: true }); }
    all
}
fn tool_spots() {
    let list = [["hint", "Hint"], ["show", if this.show { "Hide the names" } else { "Show everything you can tap" }], ["map", "Go somewhere else"], ["log", "Read it again"]];
    let all = []; for i in 0..4 { all.push(#{ id: list[i][0], x: 0.5 + (i - 2) * 0.13 + 0.225, y: 0.025, w: 0.12, h: 0.11, label: list[i][1] }); }
    all
}
// What can be tapped in the scene, by where it's seen
fn scene_spots() {
    this.look_from();
    let all = [];
    let list = [this.thing_of("you")]; list += this.things();
    for t in list {
        let at = on_screen(t.at[0], t.at[1], t.at[2]);
        if at == () { continue; }
        let w = t.w ?? 0.17; let h = t.h ?? 0.16;
        all.push(#{ id: "at " + t.id, x: limit(at.x - w / 2.0, 0.005, 0.995 - w), y: at.y - h / 2.0, w: w, h: h, label: t.name });
    }
    all
}
fn sheet_spots() {
    let high = view_height(); let all = [];
    switch this.sheet {
        "hint" => { if this.next_step() != () && (this.deep[this.next_step().id] ?? 0) < 2 { all.push(#{ id: "more", x: 0.12, y: 1.13, w: 0.76, h: 0.12, label: "Tell me more" }); } }
        "map" => { let list = content("chapters")[this.ch - 1].scenes; for i in 0..list.len() { if this.is_open(list[i]) { all.push(#{ id: "go " + list[i], x: 0.1, y: 0.42 + i * 0.17, w: 0.8, h: 0.15, label: content("places")[list[i]].name }); } } }
        "log" => { if this.page < (this.log.len() - 1) / 5 { all.push(#{ id: "older", x: 0.12, y: 1.27, w: 0.36, h: 0.11, label: "Older" }); } if this.page > 0 { all.push(#{ id: "newer", x: 0.52, y: 1.27, w: 0.36, h: 0.11, label: "Newer" }); } }
        "arms" => { for i in 0..3 { all.push(#{ id: "turn " + i, x: 0.1, y: 0.5 + i * 0.21, w: 0.8, h: 0.19, label: ["Echo Hollow", "Bandstand", "Gorge"][i] + " points to the " + ["windy", "mushroom", "pebbly"][this.arms[i]] + " path" }); } }
        "dials" => { for i in 0..3 { all.push(#{ id: "turn " + i, x: 0.1 + i * 0.275, y: 0.52, w: 0.25, h: 0.42, label: ["Mirror", "Lens", "Handle"][i] + ": " + ["sun", "moon", "star"][this.dials[i]] }); } }
        "tune" => { for i in 0..5 { let p = shroom_place(i); all.push(#{ id: "note " + (i + 1), x: p[0] - 0.085, y: p[1] - 0.1, w: 0.17, h: 0.24, label: "Mushroom with " + (i + 1) + if i == 0 { " spot" } else { " spots" } }); } }
        _ => {}
    }
    all.push(#{ id: "close", x: 0.3, y: high - 0.16, w: 0.4, h: 0.12, label: "Close" });
    all
}
fn shroom_place(i) { [0.145 + i * 0.1775, 0.86 - [0.0, 0.05, 0.07, 0.05, 0.0][i]] }

fn spots() {
    let high = view_height();
    if this.card != "" { return [#{ id: "card", x: 0.16, y: 1.05, w: 0.68, h: 0.14, label: "Go on" }]; }
    if this.sheet != "" { return this.sheet_spots(); }
    if !this.talk.is_empty() && !this.soft {
        let all = [#{ id: "next", x: 0.0, y: 0.0, w: 1.0, h: high, label: "Go on" }];
        if this.talk.len() > 1 { all.push(#{ id: "skip", x: 0.77, y: this.box_top() - 0.115, w: 0.2, h: 0.085, label: "Skip" }); }
        return all;
    }
    if this.choosing() { return this.answer_spots(); }
    let all = [];
    if this.soft { all.push(#{ id: "next", x: 0.0, y: 0.0, w: 1.0, h: high, label: "Go on" }); }
    all += this.scene_spots();
    if this.soft { all.push(#{ id: "next box", x: 0.0, y: this.box_top(), w: 1.0, h: high - this.box_top(), label: "Go on" }); } else { all += this.bag_spots(); }
    all + this.tool_spots()
}
fn box_top() { view_height() - 0.4 }

fn on_spot(id) {
    if id == "next" || id == "next box" { this.go_on(); return "keep"; }
    if id == "skip" { for i in this.said + 1..this.talk.len() { this.write(this.talk[i]); } this.said = this.talk.len(); sound("tap"); this.hush(); return "keep"; }
    if id == "card" { sound("tap"); if this.card == "end" { this.card = ""; } else { this.opening(); } return "keep"; }
    if id == "close" { sound("tap"); this.sheet = ""; return "keep"; }
    let cut = id.index_of(" ");
    let what = if cut < 0 { id } else { id.sub_string(0, cut) }; let which = if cut < 0 { "" } else { id.sub_string(cut + 1) };
    switch what {
        "at" => this.tap(which),
        "bag" => this.pick_up(which),
        "say" => this.answer(parse_int(which)),
        "hint" => { sound("tap"); this.sheet = "hint"; }
        "map" => { sound("tap"); this.sheet = "map"; }
        "log" => { sound("tap"); this.sheet = "log"; this.page = 0; }
        "show" => { sound("tap"); this.show = !this.show; }
        "older" => { sound("tap"); this.page += 1; }
        "newer" => { sound("tap"); this.page -= 1; }
        "more" => { sound("tap"); let s = this.next_step().id; this.deep[s] = (this.deep[s] ?? 0) + 1; }
        "go" => { this.sheet = ""; if which != this.scene { this.travel(which); } else { sound("tap"); } }
        "turn" => { if this.sheet == "arms" { this.turn_arm(parse_int(which)); } else { this.turn_dial(parse_int(which)); } }
        "note" => this.play_note(parse_int(which)),
        _ => return false
    }
    "keep"
}
// Something from the bag was dragged onto something else
fn on_drop(id, over) {
    if !id.starts_with("bag ") || this.sheet != "" || !this.talk.is_empty() { return false; }
    let item = id.sub_string(4);
    if !this.bag.contains(item) { return false; }
    if over.starts_with("at ") { this.held = item; this.tap(over.sub_string(3)); return "keep"; }
    if over.starts_with("bag ") { this.mix(item, over.sub_string(4)); return "keep"; }
    this.held = ""; "keep"
}
fn on_key(key) {
    // (With keys or a controller, the names of things show where you are)
    if key.starts_with("Arrow") { if !this.keys { this.keys = true; } return false; }
    if key == "Backspace" || key == "Escape" || key == "b" {
        if this.sheet != "" { this.on_spot("close"); return true; }
        if !this.talk.is_empty() { if this.talk.len() > 1 { this.on_spot("skip"); } else { this.quiet = 1.0; this.go_on(); } return true; }
        if this.held != "" { this.held = ""; sound("tap"); return true; }
        if this.choosing() { let list = this.answers(); this.answer(list[list.len() - 1].i); return true; }
        return false;
    }
    if this.sheet == "tune" && ["1", "2", "3", "4", "5"].contains(key) { this.play_note(parse_int(key)); return true; }
    if this.card != "" || !this.talk.is_empty() && !this.soft || this.choosing() {
        if this.choosing() && ["1", "2", "3", "4", "5"].contains(key) { let list = this.answers(); let n = parse_int(key) - 1; if n < list.len() { this.answer(list[n].i); return true; } }
        return false;
    }
    let tool = switch key { "h" => "hint", "e" | "n" => "show", "m" => "map", "r" => "log", _ => return false };
    if this.sheet != "" { this.sheet = ""; sound("tap"); } else { this.on_spot(tool); }
    true
}

fn finished() { false }
fn status() { "" }

/* ---- The demo ---- */

// There's only one story, so it shows a chapter that was finished, or else how the first one begins
fn watch_own() { let all = []; for i in 1..if this.card == "end" { 7 } else { this.ch } { if i < 6 { all.push(i); } } all }
fn watch_start(finished) {
    this.taste = finished.len() == 0;
    let ch = if this.taste { 1 } else { finished[random(finished.len())] };
    // What was done and found in the chapters before
    this.done = []; this.bag = [];
    for i in 1..ch { for s in content("steps " + i) { this.done.push(s.id); if s.also != () { this.done += s.also; } if s.gives != () { for id in s.gives { if !this.bag.contains(id) { this.bag.push(id); } } } } }
    this.began = this.done.len();
    this.begin(ch);
}
// The answer that leads from this part of a talk to a step, or the last one, which says goodbye
fn way_to(step) {
    let cut = this.node.index_of("/"); let nodes = content("talk " + this.node.sub_string(0, cut)).nodes;
    let open = [[this.node.sub_string(cut + 1), -1]]; let seen = [open[0][0]]; let i = 0;
    while i < open.len() {
        let at = open[i]; let n = nodes[at[0]]; i += 1;
        let on = [];
        if n.asks == () { if n.next != () { on.push([n.next, at[1]]); } }
        else { for k in 0..n.asks.len() {
            let a = n.asks[k];
            if !this.all_done(a.needs) || (a.unless != () && this.done.contains(a.unless)) { continue; }
            let first = if at[1] < 0 { k } else { at[1] };
            if a.step == step { return first; }
            if a.step == () && a.next != () { on.push([a.next, first]); }
        } }
        for o in on { if !seen.contains(o[0]) { seen.push(o[0]); open.push(o); } }
    }
    let all = this.answers(); all[all.len() - 1].i
}
fn next_press() {
    if this.over == true { return "next"; }
    if this.card != "" { return #{ act: ["spot", "card"], aim: 2.2, rest: 0.6 }; }
    if this.taste && this.done.len() > this.began + 2 {
        if this.end_seen == true { return "next"; }
        this.end_seen = true; this.node = ""; this.say("And then? Come in and find out!", false);
        return ();
    }
    let s = this.next_step();
    if s == () { return "next"; }
    switch this.sheet {
        "" => {}
        "map" => { return #{ act: ["spot", "go " + s.scene], aim: 0.9, rest: 0.9 }; }
        "arms" | "dials" => {
            let right = if this.sheet == "arms" { [0, 1, 2] } else { [1, 2, 0] }; let now = if this.sheet == "arms" { this.arms } else { this.dials };
            for i in 0..3 { if now[i] != right[i] { return #{ act: ["spot", "turn " + i], aim: 0.9, rest: 0.8 }; } }
        }
        "tune" => { if s.panel == "tune" {
            let tune = [2, 4, 5, 3, 2, 1]; let n = min(this.notes.len(), 5);
            while n > 0 && this.notes.extract(this.notes.len() - n) != tune.extract(0, n) { n -= 1; }
            return #{ act: ["spot", "note " + tune[n]], aim: 0.45, rest: 0.35 };
        } }
        _ => {}
    }
    if this.sheet != "" { return #{ act: ["spot", "close"], aim: 0.6, rest: 0.4 }; }
    if this.choosing() { return #{ act: ["spot", "say " + this.way_to(s.id)], aim: 1.6, rest: 0.5 }; }
    if s.kind == "mix" { return #{ act: ["carry", "bag " + s.mix[0], "bag " + s.mix[1]], aim: 1.0, rest: 0.8 }; }
    if s.scene != () && s.scene != this.scene { return #{ act: ["spot", "map"], aim: 0.8, rest: 0.6 }; }
    #{ act: if s.item != () { ["carry", "bag " + s.item, "at " + s.at] } else { ["spot", "at " + s.at] }, aim: 1.0, rest: 0.8 }
}

/* ---- Movement ---- */

fn on_frame(seconds) {
    this.time += seconds;
    let busy = false;
    if !this.talk.is_empty() && this.quiet < 0.5 { this.quiet += seconds; busy = true; }
    let near = if this.who != "" && !this.soft && this.sheet == "" { 1.0 } else { 0.0 };
    if abs(this.zoom - near) > 0.004 { this.zoom += (near - this.zoom) * min(seconds * 5.0, 1.0); busy = true; } else { this.zoom = near; }
    if this.fresh < 1.0 { this.fresh = min(this.fresh + seconds * 0.8, 1.0); busy = true; }
    let far = distance(this.x, this.z, this.tx, this.tz);
    if far > 0.02 {
        let step = min(far, seconds * max(far * 3.4, 1.6));
        this.x += (this.tx - this.x) / far * step; this.z += (this.tz - this.z) / far * step;
        this.turn = atan(this.tx - this.x, this.tz - this.z) * 57.3; busy = true;
    }
    busy
}

/* ---- Building the scenes ---- */
// Every helper takes the middle of where a thing stands, then how large it is, so nothing has to be worked out from its middle.

// (Rounder than the usual one)
fn stand_box(x, y, z, w, h, d, color, look) { solid_block(#{ x: x, y: y + h / 2.0, z: z, w: w, h: h, d: d, round: min(min(w, h), d) * 0.12, color: color, look: look }); }
fn can(x, y, z, w, h, c) { solid_can(#{ x: x, y: y + h / 2.0, z: z, w: w, h: h, round: min(w, h) * 0.1, color: c }); }
fn star3(x, y, z, s, c) { solid_star(#{ x: x, y: y, z: z, w: s, h: s, d: s * 0.35, color: c, look: "glow" }); }
fn tree(x, z, w, h, c, seed) { solid_tree(#{ x: x, y: 0.0, z: z, w: w, h: h, color: c, trunk: "bark", seed: seed }); }
fn pine(x, z, w, h, c, seed) { solid_tree(#{ x: x, y: 0.0, z: z, w: w, h: h, color: c, trunk: "bark", seed: seed, kind: "pine" }); }
fn shroom(x, y, z, w, h, c, spots) {
    stand_can(x, y, z, w * 0.42, h * 0.75, 0.72, "#f6ead6", "plain");
    stand_egg(x, y + h * 0.55, z, w, h * 0.55, w, c, "jelly");
    for i in 0..spots { let a = (i - (spots - 1) / 2.0) * 0.52; stand_egg(x + sin(a) * w * 0.4, y + h * 0.76 + cos(a) * h * 0.03, z + cos(a) * w * 0.4, w * 0.17, w * 0.17, w * 0.1, "#ffffff"); }
}
fn lantern(x, y, z, c) { put_rod(x, y + 0.75, z, 0.03, 0.9, "#4a4458", 0, 0); stand_can(x, y + 0.28, z, 0.34, 0.1, 0.6, "#5a5270", "plain"); stand_egg(x, y - 0.1, z, 0.34, 0.42, 0.34, c, "glow"); stand_can(x, y - 0.14, z, 0.26, 0.07, 1.0, "#5a5270", "plain"); }
fn lamp_post(x, z, h, c) { stand_can(x, 0, z, 0.3, 0.2, 0.8, "#4a4660", "plain"); stand_can(x, 0, z, 0.13, h, 0.8, "#5c5878", "plain"); stand_egg(x, h - 0.05, z, 0.48, 0.52, 0.48, c, "glow"); stand_can(x, h + 0.4, z, 0.56, 0.2, 0.2, "#4a4660", "plain"); }
fn crate(x, y, z, s, c, turn) { stand_box(x, y, z, s, s, s, c, "wood", turn, 0, 0); for i in [-1, 1] { stand_box(x, y + s * (0.5 + i * 0.4) - s * 0.06, z, s * 1.05, s * 0.12, s * 1.05, mix(c, "#000000", 0.3), "plain", turn, 0, 0); } }
fn bush(x, z, s, c) { stand_egg(x, -s * 0.16, z, s, s * 0.8, s, c, "grass"); stand_egg(x + s * 0.5, -s * 0.16, z + s * 0.2, s * 0.7, s * 0.6, s * 0.7, c, "grass"); }
fn stone(x, y, z, w, h, d, c) { stand_egg(x, y - h * 0.2, z, w, h * 1.2, d, c, "rock"); }
fn books(x, y, z, n, seed) { let at = x; for i in 0..n { let h = 0.42 + luck(seed + i) * 0.22; let w = 0.1 + luck(seed + i * 3) * 0.08; stand_box(at + w / 2.0, y, z, w, h, 0.4, ["#d8574e", "#4f8fd6", "#e2b13c", "#5bb381", "#9a6fd0", "#e58a4a"][(seed + i * 5) % 6]); at += w + 0.012; } }

// A room: a floor that goes on past the view, a wall with panels, and a rail
fn room(floor, look, wall, trim) {
    stand_box(0, -1.0, 2, 46, 1.0, 22, floor, look);
    stand_box(0, -1, -5.6, 46, 16, 0.6, wall, "plain");
    stand_box(0, 0, -5.24, 46, 0.5, 0.2, trim); stand_box(0, 2.7, -5.22, 46, 0.16, 0.2, trim);
    for i in -9..10 { stand_box(i * 2.4 + 1.2, 0.8, -5.26, 1.9, 1.6, 0.1, mix(wall, trim, 0.35)); }
    for i in -9..10 { stand_box(i * 2.4, 2.8, -5.27, 0.1, 10.0, 0.08, mix(wall, "#ffffff", 0.12)); }
}
// A shelf on a wall, with its brackets
fn shelf(x, y, z, w, c) { stand_box(x, y, z, w, 0.16, 0.95, c); for i in [-1, 1] { stand_box(x + i * w * 0.38, y - 0.4, z - 0.2, 0.1, 0.5, 0.42, mix(c, "#000000", 0.25), "plain", 0, 28, 0); } }
// Land with hills behind it
fn land(ground, look, hill) {
    stand_box(0, -3.0, 2, 60, 3.0, 26, ground, look);
    for i in 0..9 { let x = (i - 4) * 5.4 + luck(i) * 2.0; stand_egg(x, -3.4, -13 - luck(i + 3) * 4.0, 9, 8 + luck(i + 7) * 4.5, 6, mix(hill, "haze", luck(i + 5) * 0.4), "grass"); }
}
fn path(x, z, to_x, to_z, w, c) { let n = 7; for i in 0..n { let t = i / (n - 1.0); stand_egg(x + (to_x - x) * t + sin(t * 5.0) * 0.18, -0.07, z + (to_z - z) * t, w * (1.0 - t * 0.25), 0.16, w * 0.62, c, "rock"); } }

fn make_scene(id) {
    switch id {
        "office" => {
            room("#6d6fa8", "stone", "#5f4a8c", "#8f78c4");
            // The counter, with its flap and brass rail
            stand_box(0.7, 0, -2.0, 5.3, 1.6, 1.0, "#7d4f9e", "plain"); stand_box(0.7, 1.6, -2.0, 5.6, 0.18, 1.25, "#efb94a");
            for i in 0..5 { stand_box(-1.4 + i * 1.05, 0.3, -1.46, 0.86, 1.0, 0.08, "#9a68bf"); stand_egg(-1.4 + i * 1.05, 0.72, -1.42, 0.13, 0.13, 0.13, "#ffd86a"); }
            // Pigeonholes, all full
            for r in 0..4 { for c in 0..8 { let x = -4.2 + c * 1.2; if r == 3 && abs(x) < 1.7 { continue; } if x > 2.6 && r < 3 { continue; } let y = 3.0 + r * 0.98; stand_box(x, y, -5.0, 1.12, 0.9, 0.5, "#48376e"); stand_box(x, y + 0.07, -4.8, 0.94, 0.74, 0.2, "#2c2148");
                let k = (r * 8 + c) % 6; if k == 0 { stand_egg(x, y + 0.1, -4.62, 0.5, 0.5, 0.3, "#ff8f6b"); } else if k == 1 { books(x - 0.35, y + 0.08, -4.7, 4, r * 9 + c); } else if k == 2 { stand_can(x, y + 0.1, -4.6, 0.42, 0.45, 1.25, "#57c4b8", "plain"); } else if k == 3 { stand_box(x, y + 0.1, -4.62, 0.62, 0.34, 0.3, "#c98ad9"); } else if k == 4 { stand_can(x, y + 0.1, -4.6, 0.6, 0.12, 1.0, "#5a8be0", "plain"); stand_can(x, y + 0.2, -4.6, 0.36, 0.34, 0.9, "#5a8be0", "plain"); } else { stand_egg(x - 0.15, y + 0.1, -4.6, 0.3, 0.55, 0.25, "#ffd15c"); stand_egg(x + 0.18, y + 0.1, -4.6, 0.3, 0.4, 0.25, "#8fd46a"); } } }
            for x in [-9, -7, 6.4, 8.6, 11] { crate(x, 0, -3.6, 1.5, "#7a5fae", x * 9.0); crate(x + 0.2, 1.5, -3.7, 1.1, "#c97f5a", x * 5.0); }
            for x in [-1.7, 1.9] { lantern(x, 5.0, -2.4, "#ffd98a"); }
            // Piles of lost things at the sides
            stand_box(-3.2, 0, 3.9, 1.5, 0.9, 1.0, "#d9654f"); stand_box(-3.3, 0.9, 3.9, 1.1, 0.5, 0.8, "#4f9ad9"); stand_can(3.4, 0, 3.2, 1.0, 1.0, 1.15, "#4fb39a", "plain"); put_rod(3.3, 1.4, 3.2, 0.09, 1.8, "#ffd15c", 0, 14); put_rod(3.6, 1.3, 3.1, 0.09, 1.6, "#ff8f6b", 8, -10);
        }
        "shelves" => {
            room("#4f7f8f", "stone", "#2f5f6e", "#58a3a8");
            for y in [1.5, 3.5, 4.6 + 1.0] { if y < 5.0 { shelf(-0.1, y, -4.3, 5.2, "#c8663f"); } }
            shelf(0.6, 4.55, -4.4, 4.0, "#c8663f");
            // Bottles, hats, and odds and ends along them
            for i in 0..5 { let x = -1.9 + i * 0.5; if i % 2 == 0 { stand_can(x, 3.66, -4.3, 0.3, 0.6, 0.5, ["#7fd6e8", "#ffb35c", "#c98ad9"][i % 3], "jelly"); } else { stand_egg(x, 3.66, -4.3, 0.4, 0.4, 0.4, "#ff7f8a"); } }
            books(-1.6, 1.66, -4.3, 7, 11); books(0.9, 1.66, -4.35, 9, 31); stand_can(-2.2, 1.66, -4.2, 0.7, 0.12, 1.0, "#ffd15c", "plain"); stand_can(-2.2, 1.76, -4.2, 0.42, 0.42, 0.9, "#ffd15c", "plain");
            // A desk for Blot
            stand_box(-1.0, 0, -2.0, 2.2, 1.15, 1.3, "#7a4fa8"); stand_box(-1.0, 1.15, -2.0, 2.5, 0.16, 1.5, "#efa24a");
            // Tall racks at the sides
            for s in [-1, 1] { for x in [5.2, 7.8, 10.4] { stand_box(s * x, 0, -3.6, 0.2, 8, 1.2, "#b5563c"); for y in 0..5 { stand_box(s * (x + 1.2), 0.6 + y * 1.6, -3.6, 2.5, 0.16, 1.2, "#c8663f"); crate(s * (x + 0.7), 0.76 + y * 1.6, -3.6, 0.9, ["#5f86c9", "#d98a4a", "#6fb58a"][y % 3], y * 7.0); stand_egg(s * (x + 1.7), 0.76 + y * 1.6, -3.6, 0.7, 0.8, 0.7, ["#e8697f", "#ffd15c", "#8f78d8"][(y + 1) % 3]); } } }
            lantern(-2.5, 5.7, -2.6, "#ffe0a0"); lantern(2.2, 5.9, -1.8, "#ffe0a0");
            stand_box(3.4, 0, 3.3, 1.2, 0.7, 1.2, "#e2994a"); stand_egg(3.4, 0.7, 3.3, 0.8, 0.7, 0.8, "#5fb7e8");
        }
        "attic" => {
            stand_box(0, -1.0, 2, 46, 1.0, 22, "#8a5f7f", "wood");
            stand_box(0, -1, -5.6, 46, 16, 0.6, "#7a5a94", "plain");
            // Beams and a sloping roof
            for i in -6..7 { stand_box(i * 2.9 + 1.4, 0, -5.2, 0.34, 12, 0.34, "#4f3a63", "wood"); }
            for s in [-1, 1] { solid_block(#{ x: s * 5.6, y: 8.2, z: -2.6, w: 9, h: 0.4, d: 7, color: "#5a4270", roll: s * 38, look: "wood" }); }
            stand_box(0, 3.0, -5.1, 46, 0.3, 0.4, "#4f3a63", "wood");
            // Cobwebs of string, boxes, and a globe
            for p in [[-3.6, -3.8, 1.5, "#e08a5a"], [3.6, -4.3, 1.4, "#6f8fd6"], [0.3, -4.3, 1.2, "#c97fb8"], [-5.6, -2.5, 1.7, "#5fae9a"], [6.0, -3, 1.8, "#e0b04a"], [8.4, -4, 2.2, "#b06fd0"], [-8, -4, 2.2, "#d9654f"]] { crate(p[0], 0, p[1], p[2], p[3], p[0] * 11.0); }
            crate(3.7, 1.4, -4.3, 0.9, "#e8697f", 20); stand_egg(-3.6, 1.5, -3.8, 0.9, 0.9, 0.9, "#4fa8d8"); stand_can(1.0, 0, -1.2, 1.7, 0.55, 0.85, "#8f78c4", "plain"); stand_can(1.0, 0.55, -1.2, 1.5, 0.12, 1.0, "#ffd86a", "plain");
            for i in 0..7 { stand_egg(-1.4 + i * 0.75, 0.01, 0.4 + luck(i) * 2.0, 0.9, 0.05, 0.6, "#a57a9a"); }
            lantern(3.4, 6.0, -2.8, "#ffcf7a");
            // The tall clock Old Tock lives in, with its door left open
            stand_box(-2.1, 0, -4.3, 2.3, 5.0, 0.5, "#8a4f3a", "wood"); stand_box(-2.1, 0, -3.6, 2.5, 0.75, 1.8, "#a8623f", "wood");
            for s in [-1, 1] { stand_box(-2.1 + s * 1.05, 0.7, -3.7, 0.28, 2.6, 1.5, "#a8623f", "wood"); stand_egg(-2.1 + s * 1.05, 5.15, -3.6, 0.34, 0.4, 0.34, "#ffcf5a"); }
            stand_box(-2.1, 3.2, -3.6, 2.6, 1.9, 1.7, "#b8704a", "wood"); solid_can(#{ x: -2.1, y: 5.0, z: -3.6, w: 2.0, h: 1.6, round: 0.1, color: "#a8623f", tilt: 90 });
            solid_can(#{ x: -2.1, y: 4.3, z: -2.76, w: 1.75, h: 0.16, color: "#ffcf5a", tilt: 90 }); solid_can(#{ x: -2.1, y: 4.3, z: -2.7, w: 1.5, h: 0.16, color: "#fff8ea", tilt: 90 });
            for i in 0..12 { if i == 4 { continue; } let a = i * 0.5236; stand_egg(-2.1 + sin(a) * 0.6, 4.24 + cos(a) * 0.6, -2.62, 0.12, 0.12, 0.05, "#5a4a78"); }
            solid_block(#{ x: -2.13, y: 4.55, z: -2.6, w: 0.07, h: 0.55, d: 0.04, color: "#2b2144", roll: -3 }); solid_block(#{ x: -1.92, y: 4.2, z: -2.6, w: 0.09, h: 0.42, d: 0.04, color: "#2b2144", roll: 118 });
        }
        "halt" => {
            land("#4f9a5c", "grass", "#3f8f6a");
            // Rails that stop, and a little platform
            for i in 0..12 { stand_box(-3.0 - i * 0.02, -0.02, 6.0 - i * 0.7, 2.0, 0.12, 0.28, "#6b5470", "wood"); } for s in [-0.6, 0.6] { stand_box(-3.0 + s, 0.08, 2.2, 0.13, 0.13, 8.4, "#b9c4d6"); }
            stand_box(1.2, 0, -0.9, 4.4, 0.28, 2.5, "#9a8fc0", "stone");
            // The halt's own roof
            for p in [[2.0, -1.9], [3.6, -1.9]] { stand_can(p[0], 0.2, p[1], 0.2, 3.0, 1.0, "#e0683f", "plain"); } solid_block(#{ x: 2.8, y: 3.35, z: -1.5, w: 3.0, h: 0.2, d: 2.0, round: 0.08, color: "#e0683f", tilt: 12 }); for i in 0..5 { solid_block(#{ x: 1.6 + i * 0.6, y: 3.45, z: -1.48, w: 0.28, h: 0.1, d: 2.02, color: "#fff2dc", tilt: 12 }); } stand_box(2.8, 0.7, -2.0, 1.9, 0.14, 0.6, "#5aa0d8"); for i in [-1, 1] { stand_box(2.8 + i * 0.7, 0.28, -2.0, 0.14, 0.45, 0.5, "#4a86ba"); }
            path(-1.2, 1.2, -4.0, -4.6, 1.3, "#b9a58f"); path(0.4, -1.8, 0.9, -6.0, 1.2, "#b9a58f"); path(2.4, 1.6, 4.4, -4.6, 1.2, "#b9a58f");
            for p in [[-5.4, -2.6, 2.6, 5.6, 1], [-1.8, -5.6, 2.8, 6.4, 2], [2.6, -6.4, 2.6, 6.6, 3], [5.6, -3.4, 2.8, 5.8, 4], [-7.8, -5, 3.2, 7.2, 5], [8.2, -5.6, 3.2, 7.4, 6], [-6.4, 1.6, 2.5, 5.2, 7], [6.4, 1.4, 2.5, 5.0, 8], [-11, -3, 3, 6.6, 9], [11, -2, 3, 6.6, 10]] { tree(p[0], p[1], p[2], p[3], if p[4] % 3 == 0 { "leaf2" } else { "leaf" }, p[4]); }
            for i in 0..5 { let p = [[0.2, -5.0], [1.7, -5.2], [0.0, -4.0], [1.9, -4.2], [-0.4, -5.9]][i]; shroom(p[0], 0, p[1], 0.7 + luck(i) * 0.4, 0.8 + luck(i + 2) * 0.7, ["#ff7f6a", "#ffb84f", "#c27fe0"][i % 3], 2); }
            for i in 0..9 { stone(3.4 + luck(i) * 1.5, 0, -4.9 + i * 0.4, 0.4, 0.3, 0.4, "#c9cede"); }
            bush(-4.4, -4.8, 1.3, "leaf2"); bush(4.7, 2.8, 1.2, "leaf"); bush(-1.4, 4.9, 1.0, "leaf2");
        }
        "hollow" => {
            land("#5aa06a", "grass", "#4a8f7a");
            // Cliffs all around, with ledges
            for p in [[-5.0, -5.2, 5.0, 7.6, 3.6], [0.4, -6.2, 6.0, 6.0, 3.2], [5.2, -5.0, 5.0, 8.2, 3.8], [-8.6, -2.6, 5.0, 8.6, 5.0], [9.2, -2.4, 5.4, 9.0, 5.0], [0.3, -3.1, 3.0, 1.75, 2.0]] { stand_box(p[0], -0.5, p[1], p[2], p[3], p[4], "#8d84b8", "rock"); stand_box(p[0], p[3] - 0.62, p[1], p[2] * 1.03, 0.34, p[4] * 1.03, "#6fb56a", "grass"); }
            for p in [[3.0, 1.0, -3.0], [2.7, 5.2, -3.15]] { let s = if p[1] > 3 { 0.8 } else { 1.4 }; stand_egg(p[0], p[1] - s * 0.55, p[2], s, s * 1.15, 0.35, "#2b2144"); }
            // A stream with stones to cross
            solid_block(#{ x: 1.6, y: 0.0, z: 1.4, w: 14, h: 0.12, d: 1.2, color: "#4fb8e8", look: "water", round: 0.05, flow: 0.4, turn: -8 }); for i in 0..14 { stone(-4.6 + i * 0.95, 0, (if i % 2 == 0 { 0.62 } else { 2.2 }) + i * 0.13 - 0.5, 0.5 + luck(i) * 0.3, 0.32, 0.45, "#c2c6dc"); }
            for p in [[-4.4, 2.8, 2.0, 4.2, 21], [4.8, 3.2, 2.2, 4.4, 22], [-6.8, 0.6, 2.6, 5.6, 23], [7.0, 0.8, 2.6, 5.6, 24]] { tree(p[0], p[1], p[2], p[3], "leaf2", p[4]); }
            for i in 0..6 { shroom(-3.9 + i * 1.5 + luck(i), 0, -2.0 + luck(i + 5) * 1.4 - 1.0, 0.4, 0.5, "#ff9a7a", 2); }
        }
        "stand" => {
            land("#4a9462", "grass", "#3f8a70");
            // A round stage of stone, with a shell behind it
            stand_can(0, 0, -1.4, 7.6, 0.42, 0.97, "#a49ad0", "stone"); stand_can(0, 0.42, -1.4, 7.0, 0.12, 1.0, "#d8c4f0", "plain");
            for i in 0..9 { let a = (i - 4) * 0.36; solid_block(#{ x: sin(a) * 4.4, y: 2.5, z: -2.0 - cos(a) * 2.6, w: 1.55, h: 4.6, d: 0.4, round: 0.18, color: if i % 2 == 0 { "#ff9f6e" } else { "#ffd58a" }, turn: -a * 57.3, tilt: 10 }); stand_egg(sin(a) * 4.3, 4.6, -1.7 - cos(a) * 2.6, 1.5, 0.9, 0.6, if i % 2 == 0 { "#ff9f6e" } else { "#ffd58a" }); }
            for s in [-1, 1] { lamp_post(s * 4.2, 1.4, 2.6, "#ffe08a"); for i in 0..4 { let x = s * (5.4 + i * 2.6); tree(x, -3.4 + luck(i) * 5.0, 2.8, 6.0 + luck(i + 2) * 1.6, if i % 2 == 0 { "leaf" } else { "leaf2" }, 40 + i + s * 10); } }
            for p in [[-2.6, -7.0, 3.0, 8.0, 31], [2.8, -7.4, 3.0, 8.2, 32], [0.2, -8.4, 3.2, 8.6, 33]] { tree(p[0], p[1], p[2], p[3], "leaf", p[4]); }
            // The branch that drips
            put_rod(3.6, 5.6, -2.4, 0.34, 3.2, "bark", 0, 74); stand_egg(2.0, 5.0, -2.4, 1.5, 0.8, 1.2, "leaf2", "grass"); stand_egg(3.2, 5.4, -2.6, 1.6, 1.0, 1.4, "leaf", "grass");
            for i in 0..5 { bush(-4.6 + i * 2.4, 5.0 + luck(i) * 0.6, 0.6, "leaf2"); }
        }
        "gorge" => {
            for s in [-1, 1] { let near = s > 0; stand_box(0, -9.0, if near { 5.6 } else { -7.6 }, 60, 9.0, if near { 8.6 } else { 9.2 }, "#8a7fb0", "rock"); stand_box(0, -0.35, if near { 5.6 } else { -7.6 }, 60, 0.4, if near { 8.8 } else { 9.4 }, "#5fa85a", "grass"); }
            stand_box(0, -9.5, -1.0, 60, 1.0, 6.0, "#3f9fd0", "water");
            for i in 0..5 { stone(-4 + i * 2.6, -8.6, -1.0 + luck(i), 1.4, 1.0, 1.2, "#8f8ab8"); }
            for i in 0..16 { stone(2.0 + luck(i) * 2.2, 0, -4.0 + luck(i + 9) * 0.9, 0.3 + luck(i + 4) * 0.25, 0.3, 0.35, ["#d3d8e6", "#b9bfd6", "#e6dfd2"][i % 3]); }
            for p in [[-9, -24, 15, 11, "#8fb0e0"], [3, -28, 20, 9, "#a8b8ea"], [13, -23, 13, 12, "#8fa8dc"]] { stand_egg(p[0], -3, p[1], p[2], p[3], 5, p[4], "grass"); }
            for p in [[-4.6, 8.6, 1.0], [3.4, 10.4, 1.3], [6.6, 7.6, 0.8]] { for k in 0..3 { stand_egg(p[0] + (k - 1) * 1.1 * p[2], p[1] - abs(k - 1) * 0.2, -18, 1.9 * p[2], 1.2 * p[2], 1.0, "#ffffff", "glow"); } }
            // The market's lights on the far side
            for i in 0..4 { let x = 0.8 + i * 1.5; stand_can(x, 0, -7.4, 1.3, 1.1, 1.0, ["#e8697f", "#5aa0d8", "#f0b04a", "#7fc06a"][i], "plain"); stand_can(x, 1.1, -7.4, 1.8, 0.9, 0.06, ["#fff2dc", "#ffd15c", "#e8697f", "#fff2dc"][i], "plain"); stand_egg(x + 0.7, 1.3, -6.9, 0.22, 0.26, 0.22, "#ffe08a", "glow"); }
            for p in [[-3.6, -6.0, 2.6, 6.0, 51], [-6.4, -5.4, 3.0, 6.8, 52], [6.8, -6.2, 2.8, 6.4, 53], [-6.6, 4.4, 2.8, 5.8, 54], [6.8, 4.0, 2.8, 5.8, 55], [-10, -6, 3, 7, 56], [10.4, -6, 3, 7, 57]] { tree(p[0], p[1], p[2], p[3], if p[4] % 2 == 0 { "leaf" } else { "leaf2" }, p[4]); }
            bush(4.2, 4.4, 1.1, "leaf"); bush(-4.6, 2.6, 0.9, "leaf2");
        }
        "square" => {
            stand_box(0, -1.0, 2, 60, 1.0, 26, "#a78fb8", "stone");
            // Tall crooked houses with lit windows
            for i in 0..11 { let x = (i - 5) * 3.3 + 0.5; let h = 6.2 + luck(i + 2) * 3.0; let c = ["#d9735f", "#5f8fc9", "#e0a84a", "#7f6fc0", "#5fae8f"][i % 5]; if i == 5 { h = 7.6; } stand_box(x, 0, -6.2, 3.1, h, 2.4, c, "plain", 0, 0, (luck(i) - 0.5) * 5.0); solid_block(#{ x: x, y: h + 0.35, z: -6.1, w: 3.6, h: 0.7, d: 3.0, round: 0.2, color: mix(c, "#2a1f4a", 0.45), roll: (luck(i) - 0.5) * 9.0 });
                for r in 0..3 { for k in [-1, 1] { let y = 1.0 + r * 1.9; if y > h - 1.4 || (i == 5 && r > 0) || (i == 4 && r == 2) { continue; } stand_box(x + k * 0.75, y, -4.96, 0.95, 1.15, 0.12, "#fff2dc"); stand_box(x + k * 0.75, y + 0.1, -4.9, 0.75, 0.95, 0.1, if luck(i * 7 + r * 3 + k) > 0.35 { "#ffd98a" } else { "#4a4a78" }, if luck(i * 7 + r * 3 + k) > 0.35 { "glow" } else { "plain" }); } } }
            // Bunting across the square
            for i in 0..19 { let x = (i - 9) * 0.75; let y = 6.6 + x * x * 0.03; solid_can(#{ x: x, y: y, z: -2.6, w: 0.5, h: 0.6, d: 0.1, top: 0.0, color: ["#ff7f6a", "#ffd15c", "#6fc7e8", "#9fd86a"][i % 4], roll: 180 }); }
            // Haggle's stall
            stand_box(1.7, 0, -1.4, 2.7, 1.15, 0.9, "#3f9f9a"); stand_box(1.7, 1.15, -1.4, 2.9, 0.14, 1.1, "#ffcf5a"); for x in [0.4, 3.0] { stand_can(x, 0, -2.6, 0.14, 3.7, 1.0, "#fff2dc", "plain"); stand_can(x, 0, -1.0, 0.14, 3.3, 1.0, "#fff2dc", "plain"); }
            for i in 0..7 { solid_block(#{ x: 0.35 + i * 0.45, y: 3.6, z: -1.7, w: 0.45, h: 0.12, d: 2.3, color: if i % 2 == 0 { "#ff7f5a" } else { "#fff2dc" }, tilt: 14 }); }
            for i in 0..4 { stand_egg(0.8 + i * 0.35, 1.29, -1.1, 0.3, 0.3, 0.3, ["#ff8f6b", "#8fd46a", "#ffd15c", "#c98ad9"][i]); }
            for s in [-1, 1] { for i in 0..3 { let x = s * (6.4 + i * 3.2); stand_box(x, 0, -1.5 + i, 2.4, 1.1, 1.2, ["#d9735f", "#5f8fc9", "#7fc06a"][i]); stand_can(x, 2.4, -1.5 + i, 3.2, 1.2, 0.05, ["#ffd15c", "#fff2dc", "#ff8f6b"][i], "plain"); stand_can(x, 1.0, -1.5 + i, 0.15, 1.6, 1.0, "#fff2dc", "plain"); } }
            lamp_post(-4.5, 0.6, 3.0, "#ffe08a"); crate(-2.0, 0, -3.6, 0.9, "#5f8fc9", 12); crate(-2.1, 0.9, -3.6, 0.7, "#e0a84a", 30);
        }
        "soup" => {
            stand_box(0, -1.0, 2, 46, 1.0, 22, "#b07a5f", "stone");
            // The tent's striped walls and its middle pole
            for i in 0..27 { let x = (i - 13) * 1.3; solid_block(#{ x: x, y: 4.6, z: -5.4, w: 1.3, h: 11.4, d: 0.4, round: 0.2, color: if i % 2 == 0 { "#e0563f" } else { "#ffe9c9" } }); }
            for i in 0..9 { let a = (i - 4) * 0.3; put_rod(sin(a) * 3.2, 7.6, -3.4, 0.08, 6.0, "#ffd15c", 0, 90 - a * 20); }
            stand_can(0.1, 0, -4.6, 0.3, 11, 0.9, "#ffcf5a", "plain");
            // The counter with bowls
            stand_box(-1.6, 0, -2.0, 3.0, 1.2, 0.9, "#3f8f8a"); stand_box(-1.6, 1.2, -2.0, 3.3, 0.16, 1.15, "#ffcf5a"); for i in 0..4 { stand_can(-2.8 + i * 0.5, 1.36, -1.8, 0.42, 0.22, 1.5, ["#ffffff", "#7fc7e8", "#ffffff", "#ff9f7a"][i], "plain"); }
            for i in 0..5 { stand_can(-3.6 + i * 0.8, 4.4, -4.9, 0.6, 0.6, 1.2, ["#c98a4a", "#d8dbe8", "#c98a4a"][i % 3], "plain"); put_rod(-3.6 + i * 0.8, 5.4, -4.95, 0.05, 0.9, "#6b5470", 0, 0); }
            // Fire under the pot
            for i in 0..7 { let a = i * 0.9; stand_egg(1.3 + sin(a) * 1.1, 0, -1.9 + cos(a) * 1.1, 0.5, 0.4, 0.5, "#8d84a8", "rock"); } for i in 0..4 { stand_egg(1.0 + i * 0.25, 0.05, -1.5, 0.35, 0.5, 0.3, "#ffa03c", "glow"); }
            for s in [-1, 1] { for i in 0..3 { crate(s * (5.4 + i * 2.2), 0, -2.8 + i, 1.4, "#c97f5a", i * 17.0); stand_egg(s * (5.4 + i * 2.2), 1.4, -2.8 + i, 0.9, 0.7, 0.9, ["#ffb84f", "#7fc06a", "#e8697f"][i]); lantern(s * (5 + i * 3), 5.0, -2.0, "#ffd98a"); } }
            lantern(-2.7, 5.4, -1.2, "#ffd98a"); lantern(2.4, 5.6, -1.4, "#ffd98a");
            stand_can(3.2, 0, -0.6, 1.5, 0.95, 1.0, "#7d5fae", "plain"); stand_can(3.2, 0.95, -0.6, 1.8, 0.14, 1.0, "#ffcf5a", "plain");
            for i in 0..3 { stand_can([-3.2, -0.5, 3.4][i], 0, [2.8, 2.5, 2.6][i], 0.8, 0.6, 1.1, "#e8a04a", "plain"); }
        }
        "cart" => {
            stand_box(0, -1.0, 2, 60, 1.0, 26, "#8f86b8", "stone");
            // The cart: an open wagon, with a roof and big wheels
            stand_box(0.7, 0.7, -3.0, 7.2, 0.3, 2.8, "#8a4fa8", "plain"); stand_box(0.7, 1.0, -4.3, 7.2, 5.0, 0.24, "#c986d8", "plain"); for s in [-2.8, 4.2] { stand_box(s, 1.0, -3.2, 0.24, 5.0, 2.4, "#a85fc0", "plain"); }
            for i in 0..9 { solid_can(#{ x: 0.7 + (i - 4) * 0.86, y: 6.4, z: -3.0, w: 0.95, h: 3.4, round: 0.1, color: if i % 2 == 0 { "#ff8fb0" } else { "#fff0f6" }, tilt: 90 }); }
            for x in [-2.6, 4.0] { solid_can(#{ x: x, y: 0.9, z: -1.45, w: 1.9, h: 0.24, round: 0.08, color: "#ffcf5a", tilt: 90 }); solid_can(#{ x: x, y: 0.9, z: -1.4, w: 1.4, h: 0.26, round: 0.05, color: "#5a3a78", tilt: 90 }); for k in 0..4 { solid_block(#{ x: x, y: 0.9, z: -1.32, w: 0.14, h: 1.5, d: 0.1, color: "#ffcf5a", roll: k * 45 }); } }
            stand_box(0.9, 0, -0.9, 2.4, 0.3, 0.8, "#ffcf5a"); 
            for i in 0..6 { stand_can(-1.7 + i * 0.5, 2.6 + (i % 2) * 0.1, -4.0, 0.36, 0.5, 1.0, ["#ff7f8a", "#6fc7e8", "#ffd15c", "#9fd86a", "#c98ad9", "#ff9f5a"][i], "plain"); } shelf(-0.4, 2.45, -3.9, 3.4, "#fff0f6");
            // Houses behind, with their lights
            for i in 0..13 { let x = (i - 6) * 3.2; let h = 7 + luck(i + 21) * 3.4; stand_box(x, 0, -7.6, 3.1, h, 2.0, ["#5f8fc9", "#d9735f", "#7f6fc0", "#5fae8f"][i % 4]); for r in 0..4 { stand_box(x + 0.7, 1.4 + r * 1.9, -6.58, 0.7, 0.9, 0.1, "#ffd98a", "glow"); } }
            lamp_post(4.6, 1.8, 3.0, "#ffe08a"); lamp_post(-4.8, -0.6, 3.0, "#ffe08a");
            for p in [[-0.9, 0.5]] { stand_can(p[0], 0, p[1], 0.9, 1.05, 0.8, "#3f9f9a", "plain"); stand_can(p[0], 1.05, p[1], 1.2, 0.12, 1.0, "#fff0f6", "plain"); }
            for i in 0..5 { solid_can(#{ x: 3.4 + luck(i) * 0.5, y: 0.2, z: 2.2 + i * 0.45, w: 0.4, h: 1.5, color: ["#ff7f8a", "#6fc7e8", "#ffd15c", "#9fd86a", "#c98ad9"][i], roll: 90, turn: 14 }); }
        }
        "pier" => {
            stand_box(0, -4.0, -8, 90, 3.4, 40, "#2f86b8", "water");
            // The pier on its posts
            for i in 0..13 { stand_box(-1.0, -0.2, 6.4 - i * 0.72, 4.4, 0.24, 0.66, if i % 2 == 0 { "#a58ac0" } else { "#957ab2" }, "wood"); } for i in 0..5 { for s in [-3.2, 1.2] { stand_can(s, -3.0, 5.8 - i * 2.0, 0.34, 3.6, 0.95, "#6b5490", "wood"); stand_egg(s, 0.5, 5.8 - i * 2.0, 0.42, 0.26, 0.42, "#ffd86a"); } }
            stand_box(2.6, -0.2, 3.4, 3.2, 0.24, 5.0, "#957ab2", "wood");
            // The Inspector's barrier
            stand_can(-2.4, 0, -0.1, 0.24, 1.3, 1.0, "#d8dbe8", "plain"); for i in 0..5 { stand_box(-2.1 + i * 0.52, 0.98, -0.1, 0.52, 0.2, 0.14, if i % 2 == 0 { "#e2574c" } else { "#ffffff" }); }
            // Far islands, and boats that didn't leave either
            for p in [[-7, -22, 9, 4], [9, -26, 12, 5]] { stand_egg(p[0], -2.2, p[1], p[2], p[3], 5, "#6a9ab0", "grass"); }
            stand_can(-1.4, -0.5, -20, 1.1, 4.6, 0.7, "#e8ecf6", "plain"); stand_can(-1.4, 4.0, -20, 1.3, 0.9, 0.9, "#8a94b0", "plain"); stand_can(-1.4, 4.9, -20, 1.3, 0.8, 0.0, "#c96a5f", "plain"); stand_egg(-1.4, -1.9, -20, 7, 2.2, 4, "#7a8f9a", "rock");
            for p in [[-6.4, -3.4, "#e0a84a"], [6.6, -5.0, "#d9735f"], [-9.6, 1.5, "#7f6fc0"]] { stand_egg(p[0], -1.2, p[1], 2.0, 1.3, 3.6, p[2]); stand_can(p[0], 0, p[1], 0.14, 3.4, 0.8, "#fff2dc", "plain"); }
        }
        "beach" => {
            stand_box(0, -4.0, -10, 90, 3.7, 50, "#2fa0c0", "water");
            stand_egg(0, -3.4, -0.6, 17, 3.7, 14, "#f0d79a", "sand"); stand_egg(-7, -2.4, -4, 8, 3.2, 7, "#74bc5f", "grass"); stand_egg(6.6, -2.6, -6, 9, 4.0, 7, "#74bc5f", "grass");
            // Rocks and the cave
            stone(0.3, 0, -5.4, 5.6, 4.0, 3.0, "#9a8fc0"); stone(-2.6, 0, -6.4, 4.0, 5.6, 3.0, "#8a80b4"); stand_egg(0.3, 0.1, -3.95, 1.8, 2.3, 0.6, "#2b2144");
            // The lighthouse on its hill
            stone(3.4, 0, -6.6, 4.0, 2.6, 3.4, "#9a8fc0"); for i in 0..5 { stand_can(3.3, 1.4 + i * 1.05, -6.6, 1.75 - i * 0.14, 1.06, 0.92, if i % 2 == 0 { "#ffffff" } else { "#e8697f" }, "plain"); } stand_can(3.3, 6.6, -6.6, 1.6, 0.2, 1.0, "#5a5a88", "plain"); stand_can(3.3, 6.8, -6.6, 0.9, 0.9, 1.0, "#cfe8ff", "jelly"); stand_can(3.3, 7.7, -6.6, 1.3, 0.8, 0.05, "#e8697f", "plain");
            path(1.6, -0.6, 3.2, -4.6, 0.9, "#cbb89a");
            // Sock Hall on the left, and washing lines everywhere
            stand_box(-4.9, 0, -0.6, 2.6, 2.8, 3.0, "#5f8fc9"); solid_block(#{ x: -4.9, y: 3.2, z: -0.6, w: 3.2, h: 0.8, d: 3.6, round: 0.3, color: "#ffcf5a" }); stand_egg(-3.62, 0.1, -0.1, 0.3, 1.9, 1.2, "#3a2d5f");
            for i in 0..3 { stand_can([-1.6, 5.2, 9.0][i], 0, [-1.6, 0.4, -2.0][i], 0.14, 3.2, 0.9, "#8a5f7f", "plain"); }
            for p in [[-7, 3, 2.0, 4.6, 61], [7.2, 3.6, 2.0, 4.6, 62], [-9, -3, 2.6, 6, 63], [10, -3, 2.6, 6, 64]] { tree(p[0], p[1], p[2], p[3], "leaf", p[4]); }
            for i in 0..8 { stone(-4 + i * 1.3 + luck(i), 0, 4.4 + luck(i + 3) * 0.8, 0.5, 0.3, 0.4, "#d8d3e6"); }
        }
        "hall" => {
            room("#c98a6a", "stone", "#4f6fae", "#ffcf5a");
            // The stage, a curtain made of socks' cousins, and a banner
            stand_box(1.3, 0, -3.2, 5.4, 0.7, 2.6, "#7a4fa0"); stand_box(1.3, 0.7, -3.2, 5.6, 0.12, 2.8, "#ffcf5a");
            for i in 0..11 { if i > 6 && i < 9 { continue; } stand_can(-1.2 + i * 0.5, 1.6 + (if i > 4 { 0.9 } else { 0.0 }), -4.85, 0.56, 5.6 - (if i > 4 { 0.9 } else { 0.0 }), 1.0, if i % 2 == 0 { "#e8587a" } else { "#d2466a" }, "plain"); }
            put_rod(1.3, 7.2, -4.7, 0.16, 6.4, "#ffcf5a", 0, 90);
            // Socks on a line from wall to wall
            for i in 0..17 { let x = (i - 8) * 1.5; let y = 6.6 - cos(x * 0.5) * 0.3; let c = ["#ff8f6b", "#6fc7e8", "#ffd15c", "#9fd86a", "#c98ad9"][i % 5]; stand_box(x, y - 0.8, -1.8, 0.32, 0.8, 0.2, c); stand_box(x + 0.16, y - 0.95, -1.8, 0.6, 0.3, 0.22, c); stand_box(x, y - 0.12, -1.8, 0.36, 0.14, 0.24, "#ffffff"); } put_rod(0, 6.5, -1.8, 0.04, 26, "#fff2dc", 0, 90);
            for s in [-1, 1] { for i in 0..3 { let x = s * (6 + i * 2.6); stand_can(x, 0, -3.0, 0.7, 6.8, 0.95, "#f0dfff", "plain"); stand_can(x, 0, -3.0, 1.0, 0.5, 0.9, "#ffcf5a", "plain"); } }
            stand_box(-1.2, 0, -0.9, 1.2, 0.75, 0.9, "#3f9f9a"); stand_box(-1.2, 0.75, -0.9, 1.4, 0.1, 1.1, "#fff2dc");
        }
        "loom" => {
            stand_box(0, -1.0, 2, 46, 1.0, 22, "#7f6a9a", "rock");
            for i in 0..13 { let x = (i - 6) * 2.3; stone(x, -1, -6.2 - luck(i) * 0.8, 3.8, 9.6 + luck(i + 3) * 2.0, 2.4, if i % 2 == 0 { "#6f6298" } else { "#7d6fa6" }); }
            for i in 0..11 { let x = (i - 5) * 1.5 + luck(i); solid_can(#{ x: x, y: 8.2 - luck(i + 2), z: -3.0 - luck(i) * 2.0, w: 0.8, h: 2.6, top: 0.05, color: "#8d80b8", look: "rock", roll: 180 }); }
            // Glowing mushrooms for light, and yarn on pegs
            for p in [[-3.9, -3.4, 0.9], [3.9, -1.6, 0.8], [-3.7, 2.9, 0.6], [4.6, 1.8, 0.7], [-6, -1, 1.3], [7, -2, 1.4]] { stand_can(p[0], 0, p[1], p[2] * 0.4, p[2], 0.8, "#dff6ff", "plain"); stand_egg(p[0], p[2] * 0.7, p[1], p[2], p[2] * 0.7, p[2], "#6ff0d8", "glow"); }
            for i in 0..6 { stand_egg(-1.6 + i * 0.62, 3.6 + luck(i) * 0.4, -4.6, 0.6, 0.6, 0.5, ["#ff8f6b", "#6fc7e8", "#ffd15c", "#9fd86a", "#c98ad9", "#ff7f9f"][i]); } put_rod(0, 4.4, -4.8, 0.12, 4.6, "#a5704f", 0, 90);
            stand_can(-0.7, 0, -1.6, 1.8, 0.5, 0.95, "#a5563c", "plain"); stand_can(-0.7, 0.5, -1.6, 1.6, 0.14, 1.0, "#ffb06a", "plain");
        }
        "light" => {
            stand_can(0, -0.6, 0, 13, 0.6, 1.0, "#5f86b0", "stone"); stand_can(0, -0.02, 0, 9.0, 0.06, 1.0, "#d8e2f0", "plain"); stand_can(0, 0.02, 0, 8.4, 0.06, 1.0, "#6f96c0", "stone");
            // Tall windows all around, and the sea and stars outside
            for i in 0..9 { let a = (i - 4) * 0.42; let x = sin(a) * 6.4; let z = 0.6 - cos(a) * 6.0; stand_can(x, 0, z, 0.36, 8.6, 1.0, "#f4f7ff", "plain"); if i < 8 { let b = a + 0.21; solid_block(#{ x: sin(b) * 6.3, y: 0.7, z: 0.6 - cos(b) * 5.9, w: 2.7, h: 1.4, d: 0.3, round: 0.1, color: "#e8697f", turn: -b * 57.3 }); solid_block(#{ x: sin(b) * 6.3, y: 7.4, z: 0.6 - cos(b) * 5.9, w: 2.7, h: 1.0, d: 0.3, round: 0.1, color: "#e8697f", turn: -b * 57.3 }); } }
            stand_box(0, -12, -30, 120, 4, 50, "#2a5f96", "water"); for p in [[-14, -30, 12, 7], [15, -34, 16, 9]] { stand_egg(p[0], -9.5, p[1], p[2], p[3], 6, "#4a6a90", "grass"); }
            for i in 0..14 { star3(-13 + i * 2.0, 9.0 + luck(i) * 9.0, -30, 0.35, "#fff2c0"); }
            // The lamp's own stand
            stand_can(0.6, 0, -1.5, 3.0, 0.4, 0.95, "#ffcf5a", "plain"); stand_can(0.6, 0.4, -1.5, 2.4, 1.7, 0.9, "#5a5a94", "plain"); stand_can(0.6, 2.1, -1.5, 2.9, 0.26, 1.0, "#ffcf5a", "plain");
            stand_can(3.0, 0, -0.8, 1.0, 0.2, 0.9, "#5a5a94", "plain"); stand_can(3.0, 0.2, -0.8, 0.2, 1.7, 0.9, "#ffcf5a", "plain");
        }
        "gate" => {
            stand_box(0, -1.0, 2.5, 60, 1.0, 26, "#6a7a8a", "grass");
            // The castle wall, with towers and lit slits
            stand_box(-8.95, 0, -5.2, 16.1, 7.0, 2.4, "#7a78a0", "stone"); stand_box(9.45, 0, -5.2, 15.1, 7.0, 2.4, "#7a78a0", "stone"); stand_box(0.4, 3.9, -5.2, 3.2, 3.1, 2.4, "#7a78a0", "stone"); for i in 0..17 { stand_box((i - 8) * 1.5, 7.0, -5.0, 0.95, 0.8, 1.6, "#8a88b0", "stone"); }
            for s in [-1, 1] { stand_can(s * 3.1, 0, -4.4, 2.3, 7.6, 0.94, "#8482ac", "stone"); stand_can(s * 3.1, 7.6, -4.4, 2.7, 2.6, 0.02, "#5a4a88", "plain"); stand_box(s * 3.1, 3.0, -3.28, 0.34, 1.1, 0.12, "#ffd98a", "glow"); stand_can(s * 8, 0, -4.6, 3.0, 10, 0.92, "#74729a", "stone"); stand_can(s * 8, 10, -4.6, 3.4, 3.4, 0.02, "#4f4078", "plain"); }
            // The arch that Hinge fills
            // (Behind it, the castle's hall: a long carpet to a stair, between two fires, and a window with the moon in it)
            stand_box(0.4, -0.08, -7.6, 5.0, 0.12, 8.0, "#8a88b0", "stone"); stand_box(0.4, 0.04, -7.2, 1.3, 0.04, 7.4, "#e8587a"); for s in [-1, 1] { stand_box(0.4 + s * 2.4, 0, -9.0, 0.3, 5.2, 5.4, "#5f5a8c", "stone"); }
            for i in 0..4 { stand_box(0.4, 0, -9.6 - i * 0.5, 4.6, 0.26 * (i + 1), 0.52, if i % 2 == 0 { "#a09ac8" } else { "#8f89ba" }); }
            stand_box(0.4, 0, -11.6, 5.0, 5.4, 0.3, "#6d68a0", "stone"); stand_box(0.4, 1.7, -11.42, 1.5, 2.2, 0.1, "#ffcf5a"); stand_box(0.4, 1.82, -11.36, 1.24, 1.96, 0.08, "#33408c", "glow"); stand_egg(0.62, 2.8, -11.3, 0.5, 0.5, 0.08, "#fff2c0", "glow");
            for s in [-1, 1] { stand_can(0.4 + s * 1.1, 0, -8.4, 0.16, 1.5, 1.0, "#ffcf5a", "plain"); stand_egg(0.4 + s * 1.1, 1.5, -8.4, 0.36, 0.56, 0.36, "#ffb04a", "glow"); }
            stand_can(-0.95, 0, -3.6, 0.5, 4.0, 1.0, "#b4aedb", "stone"); stand_can(1.75, 0, -3.6, 0.5, 4.0, 1.0, "#b4aedb", "stone"); stand_box(0.4, 3.9, -3.7, 3.5, 0.6, 0.9, "#b4aedb", "stone");
            // The moat, and the bridge over it
            stand_box(-2.0, -0.12, 2.7, 34, 0.18, 1.7, "#4f8fb8", "water"); for i in 0..6 { stand_box(1.0, 0.05, 1.7 + i * 0.4, 1.9, 0.18, 0.36, "#8a6fa0", "wood"); } for i in 0..15 { stone(-9 + i * 1.3, 0, 1.6 + (i % 2) * 2.1, 0.6, 0.35, 0.5, "#a6a4c4"); }
            for p in [[-6, 0, 1.6, 4.6, 71], [6.4, 0.6, 1.6, 4.8, 72], [-9, 1.5, 2, 5.6, 73], [9.6, 0, 2, 5.6, 74], [-5.4, 4.4, 1.5, 3.6, 75], [5.6, 4.6, 1.5, 3.6, 76]] { pine(p[0], p[1], p[2], p[3], "leaf2", p[4]); }
            for s in [-1, 1] { lamp_post(s * 1.9 + 0.4, -1.9, 2.4, "#ffd98a"); }
        }
        "kitchen" => {
            room("#8a6f86", "stone", "#6f7fa0", "#c97f5a");
            // Pans on a rail, a dresser, and a long table
            put_rod(1.4, 6.2, -4.8, 0.1, 5.4, "#ffcf5a", 0, 90); for i in 0..6 { let x = -0.8 + i * 0.9; stand_can(x, 4.9 - (i % 2) * 0.2, -4.75, 0.72, 0.34, 0.9, ["#e08a4a", "#cfd6e6"][i % 2], "plain"); put_rod(x, 5.7, -4.8, 0.07, 0.9, "#6b5470", 0, 0); }
            stand_box(-3.2, 0, -4.1, 2.2, 1.7, 1.4, "#3f8f8a"); stand_box(-3.2, 1.7, -4.1, 2.4, 0.14, 1.6, "#ffcf5a"); shelf(-3.2, 3.6, -4.8, 2.2, "#ffcf5a"); for i in 0..4 { stand_can(-4.0 + i * 0.5, 3.76, -4.8, 0.36, 0.44, 0.9, ["#ff9f7a", "#ffffff", "#7fc7e8", "#ffd15c"][i], "plain"); }
            stand_box(-1.0, 0, -1.6, 2.4, 0.5, 1.2, "#c97f5a");
            stand_box(2.2, 0, 0.4, 2.4, 0.95, 1.4, "#7a5fa0"); stand_box(2.2, 0.95, 0.4, 2.7, 0.14, 1.7, "#ffe9c9");
            stand_box(2.6, 0, -4.2, 3.0, 4.2, 1.6, "#a86a5f", "stone"); stand_can(2.6, 4.2, -4.4, 1.2, 6, 0.8, "#8f5a54", "stone");
            for s in [-1, 1] { for i in 0..3 { let x = s * (6 + i * 2.4); stand_box(x, 0, -4.0, 2.1, 2.2, 1.4, ["#3f8f8a", "#7a5fa0", "#c97f5a"][i]); for k in 0..3 { stand_can(x - 0.6 + k * 0.6, 2.2, -4.0, 0.46, 0.6, 0.8, ["#ffd15c", "#e8697f", "#8fd46a"][k], "plain"); } } }
            for i in 0..3 { stand_can(-3.4 + i * 0.8, 0, 1.2 + i * 0.3 - 0.6, 0.7, 0.8 + i * 0.1, 0.85, "#e8dcc6", "plain"); }
            lantern(-1.8, 5.8, -1.6, "#ffcf7a"); lantern(2.4, 6.0, -0.4, "#ffcf7a");
        }
        "jars" => {
            room("#5a5478", "stone", "#4a4070", "#8a78c0");
            // Shelf after shelf of jars, each with a dim color in it
            for r in 0..6 { stand_box(-1.7, 0.6 + r * 1.25, -4.7, 5.4, 0.14, 1.0, "#a07fd0"); for c in 0..7 { if r == 2 && c > 1 && c < 5 { continue; } let x = -4.0 + c * 0.77; let k = (r * 7 + c * 3) % 8; let color = ["#ff6a5a", "#ff9f3c", "#ffe05a", "#7fd85f", "#3fc9b8", "#4f9cf0", "#9a78f0", "#ff7fbf"][k]; stand_can(x, 0.74 + r * 1.25, -4.55, 0.52, 0.7, 0.95, mix(color, "#5a5478", 0.25), "jelly"); stand_can(x, 1.42 + r * 1.25, -4.55, 0.42, 0.12, 0.9, "#ffcf5a", "plain"); } }
            for s in [-1, 1] { for b in 0..2 { for r in 0..6 { let mid = s * (8.4 + b * 5.4); stand_box(mid, 0.6 + r * 1.25, -4.7, 4.6, 0.14, 1.0, "#a07fd0"); for c in 0..6 { let color = ["#ff6a5a", "#ff9f3c", "#ffe05a", "#7fd85f", "#3fc9b8", "#4f9cf0"][(r + c * 5 + b) % 6]; stand_can(mid - 1.95 + c * 0.78, 0.74 + r * 1.25, -4.55, 0.52, 0.7, 0.95, mix(color, "#5a5478", 0.25), "jelly"); } } } }
            // The carpet, and the bedroom door
            stand_box(0.2, 0, 2.0, 2.6, 0.06, 13, "#8a3f6a"); for s in [-1, 1] { stand_box(0.2 + s * 1.15, 0.03, 2.0, 0.16, 0.06, 13, "#ffcf5a"); }
            stand_box(2.6, 0, -5.0, 2.7, 5.4, 0.4, "#ffcf5a"); stand_box(2.6, 0, -4.86, 2.2, 5.0, 0.3, "#6a4a9a", "wood"); stand_egg(1.85, 2.1, -4.6, 0.22, 0.22, 0.22, "#ffcf5a"); solid_star(#{ x: 2.6, y: 1.2, z: -4.66, w: 0.8, h: 0.8, d: 0.12, color: "#ffcf5a" });
            for x in [-5.0, 5.0] { stand_can(x, 0, 0.4, 0.8, 5.6, 0.95, "#7a6fae", "stone"); stand_can(x, 5.6, 0.4, 1.1, 0.5, 1.1, "#ffcf5a", "plain"); }
        }
        "bedroom" => {
            room("#5f5690", "stone", "#3f3a74", "#8a78c0");
            // A bed far too big, with curtains
            stand_box(0.6, 0, -3.0, 4.0, 0.9, 3.4, "#7a4f9a"); stand_egg(0.6, 0.55, -2.8, 4.2, 1.3, 3.6, "#8fa0e8"); stand_egg(-0.4, 1.4, -4.1, 1.7, 0.8, 0.9, "#ffffff"); stand_egg(1.6, 1.4, -4.1, 1.7, 0.8, 0.9, "#ffffff"); stand_box(0.6, 0, -4.8, 4.4, 3.8, 0.3, "#a06fc8"); stand_egg(0.6, 3.2, -4.8, 2.6, 1.6, 0.4, "#a06fc8"); star3(0.6, 4.0, -4.5, 0.7, "#ffd86a");
            for x in [-1.6, 2.8] { for z in [-4.6, -1.4] { stand_can(x, 0, z, 0.2, 6.0, 0.9, "#ffcf5a", "plain"); } stand_can(x, 1.2, -4.5, 0.7, 4.9, 0.8, "#c05a90", "plain"); } stand_box(0.6, 6.0, -3.0, 5.0, 0.3, 3.8, "#c05a90"); for i in 0..9 { stand_egg(-1.6 + i * 0.55, 5.6, -1.1, 0.5, 0.6, 0.2, "#ff9fc8"); }
            // Bedside table, rug, and stars painted on the wall
            stand_can(-1.9, 0, -1.4, 1.1, 1.15, 0.9, "#3f8f9a", "plain"); stand_can(-1.9, 1.15, -1.4, 1.3, 0.12, 1.0, "#ffcf5a", "plain");
            stand_can(0.4, 0, 2.1, 4.6, 0.06, 1.0, "#7f6fd0", "plain"); stand_can(0.4, 0.03, 2.1, 3.8, 0.06, 1.0, "#a89af0", "plain");
            for i in 0..22 { let x = -11 + i * 1.05; solid_star(#{ x: x, y: 4.2 + luck(i) * 3.4, z: -5.2, w: 0.3, h: 0.3, d: 0.1, color: "#8f86d8" }); }
            for s in [-1, 1] { for i in 0..3 { stand_box(s * (6 + i * 2.6), 0, -4.2, 2.2, 3.0 + i, 1.4, ["#7a4f9a", "#3f8f9a", "#a06fc8"][i]); } }
            stand_box(2.9, 0, -2.2, 1.0, 1.0, 1.0, "#3f8f9a");
        }
        "home" => {
            land("#66b85a", "grass", "#5fae6a");
            stand_can(0, 0, -0.6, 9.4, 0.12, 1.0, "#f0d79a", "sand");
            // Bunting, trees, and a table with the roundest cake
            for i in 0..23 { let x = (i - 11) * 0.72; solid_can(#{ x: x, y: 5.6 + x * x * 0.05, z: -5.2, w: 0.5, h: 0.6, d: 0.1, top: 0.0, color: ["#ff7f6a", "#ffd15c", "#6fc7e8", "#9fd86a", "#c98ad9"][i % 5], roll: 180 }); }
            for i in 0..12 { let a = (i - 5.5) * 0.42; tree(sin(a) * 9.5, -1.0 - cos(a) * 7.0, 3.0, 6.0 + luck(i) * 1.6, ["leaf", "leaf2", "#ffb04a", "#ff8f8f"][i % 4], 80 + i); }
            stand_can(0.0, 0, -2.7, 1.7, 0.7, 1.0, "#ffffff", "plain"); stand_can(0.0, 0.7, -2.7, 1.2, 0.5, 1.0, "#ffb0c8", "plain"); stand_can(0.0, 1.2, -2.7, 0.8, 0.4, 1.0, "#fff2dc", "plain"); stand_egg(0.0, 1.6, -2.7, 0.2, 0.34, 0.2, "#ffd15c", "glow");
            for s in [-1, 1] { lamp_post(s * 4.4, 0.2, 2.8, "#ffe08a"); lamp_post(s * 4.0, 3.6, 2.8, "#ffe08a"); }
        }
        _ => {}
    }
}

/* ---- What can be tapped, each made on its own so it can hop when it is ---- */
// `after` is true once the thing's step is done, for one that looks different then

fn sock3(x, y, z, s, c) { stand_box(x, y + s * 0.3, z, s * 0.42, s * 0.8, s * 0.36, c); stand_box(x + s * 0.2, y, z, s * 0.8, s * 0.38, s * 0.4, c); stand_box(x, y + s, z, s * 0.48, s * 0.18, s * 0.42, "#ffffff"); }
fn umbrella3(x, y, z, s, c) { put_rod(x, y + s * 0.55, z, s * 0.06, s * 1.1, "#ffd15c", 0, 0); stand_can(x, y + s * 0.72, z, s * 1.3, s * 0.48, 0.06, c, "plain"); for i in 0..6 { let a = i * 1.047; stand_egg(x + sin(a) * s * 0.6, y + s * 0.68, z + cos(a) * s * 0.6, s * 0.12, s * 0.12, s * 0.12, "#ffffff"); } }

fn make_thing(id, after) {
    switch id {
        "bell" => { stand_can(0, 0, 0, 0.62, 0.12, 0.9, "#5a3a78", "plain"); stand_egg(0, -0.12, 0, 0.54, 0.62, 0.54, "#ffd15c"); stand_egg(0, 0.46, 0, 0.14, 0.14, 0.14, "#ffe9a8"); }
        "machine" => { stand_box(0, 0, 0, 1.2, 2.5, 0.9, "#e8587a"); stand_box(0, 2.5, 0, 1.35, 0.25, 1.05, "#ffd15c"); stand_box(0, 1.4, 0.44, 0.8, 0.62, 0.1, "#fff2dc"); stand_egg(-0.2, 1.62, 0.46, 0.2, 0.26, 0.12, "#2b2144"); stand_egg(0.2, 1.62, 0.46, 0.2, 0.26, 0.12, "#2b2144"); stand_box(0, 1.1, 0.46, 0.5, 0.1, 0.1, "#2b2144"); if !after { stand_box(0.05, 0.75, 0.56, 0.36, 0.42, 0.04, "#ffffff"); } stand_egg(0.62, 1.4, 0.2, 0.3, 0.3, 0.3, "#ffd15c"); }
        "board" => { stand_box(0, 0, 0, 3.0, 1.35, 0.3, "#ffd15c"); stand_box(0, 0.12, 0.14, 2.7, 1.1, 0.2, "#2b2144"); }
        "exit" => { stand_box(0, 0, 0, 2.0, 4.2, 0.34, "#ffd15c"); stand_box(0, 0, 0.1, 1.65, 3.9, 0.34, "#3f9f9a", "wood"); stand_egg(-0.6, 1.8, 0.32, 0.22, 0.22, 0.22, "#ffd15c"); stand_box(0, 2.6, 0.28, 1.1, 0.8, 0.08, "#cfe8ff"); }
        "tray" => { stand_box(0, 0, 0, 1.4, 0.9, 1.0, "#5f86c9"); stand_box(0, 0.9, 0, 1.6, 0.16, 1.2, "#ffcf5a"); for i in 0..5 { let c = ["#ff7f6a", "#ffd15c", "#9fd86a", "#c98ad9", "#6fc7e8"][i]; let x = -0.5 + i * 0.25; stand_egg(x, 1.0 + (i % 2) * 0.12, 0.1, 0.34, 0.4, 0.26, c); for k in 0..3 { stand_egg(x - 0.1 + k * 0.1, 1.3 + (i % 2) * 0.12, 0.1, 0.1, 0.28, 0.12, c); } } }
        "rug" => { stand_can(0, 0, 0, 3.4, 0.05, 1.0, "#d2466a", "plain"); stand_can(0, 0.02, 0, 2.7, 0.05, 1.0, "#ffd15c", "plain"); stand_can(0, 0.04, 0, 2.2, 0.05, 1.0, "#4f7fc0", "plain"); }
        "to shelves" => { stand_box(0, 0, 0, 0.3, 3.4, 1.9, "#ffd15c"); stand_box(0.1, 0, 0, 0.3, 3.1, 1.5, "#2f6f7a"); for y in [0.5, 1.3, 2.1] { stand_box(0.24, y, 0, 0.12, 0.1, 1.4, "#c8663f"); books(0.0, y + 0.1, 0, 2, 3); stand_egg(0.3, y + 0.1, 0.4, 0.2, 0.36, 0.3, "#6fc7e8"); stand_egg(0.3, y + 0.1, -0.3, 0.2, 0.3, 0.3, "#ff8f6b"); } }
        "stand" => { stand_can(0, 0, 0, 1.1, 1.3, 1.15, "#3f6fae", "plain"); stand_can(0, 0.4, 0, 1.12, 0.2, 1.02, "#ffd15c", "plain"); for i in 0..5 { let c = ["#ff7f6a", "#ffd15c", "#9fd86a", "#c98ad9", "#ffffff"][i]; if after && i == 2 { continue; } let x = -0.36 + i * 0.18; solid_can(#{ x: x, y: 1.75, z: (i % 2) * 0.2 - 0.1, w: 0.26, h: 1.3, top: 0.3, color: c, roll: (i - 2) * 9 }); stand_egg(x + (i - 2) * 0.13, 2.36, (i % 2) * 0.2 - 0.1, 0.16, 0.16, 0.16, "#ffcf5a"); } }
        "lostdoor" => { stand_box(0, 0, 0, 1.9, 3.9, 0.3, "#c0503f", "wood"); for y in [0.5, 2.2] { stand_box(0, y, 0.13, 1.3, 1.2, 0.1, "#d9735f"); } stand_egg(0.65, 1.8, 0.2, 0.22, 0.22, 0.22, "#ffd15c"); if after { stand_can(0, 2.7, 0.2, 0.05, 0.05, 1.0, "#ffd15c", "plain"); } }
        "marbles" => { stand_can(0, 0, 0, 0.72, 0.8, 1.0, "#cfe8ff90", "jelly"); for i in 0..14 { stand_egg(-0.2 + luck(i) * 0.42, 0.05 + i * 0.045, -0.12 + luck(i + 5) * 0.3, 0.18, 0.18, 0.18, ["#ff6a5a", "#ffe05a", "#4f9cf0", "#7fd85f", "#c98ad9"][i % 5]); } stand_can(0, 0.8, 0, 0.6, 0.14, 1.0, "#ffcf5a", "plain"); }
        "trombone" => { let c = "#ffcf5a"; put_rod(-0.4, 0.3, 0, 0.1, 2.6, c, 0, 90); put_rod(-0.2, 0.0, 0, 0.1, 2.2, c, 0, 90); stand_egg(-1.65, 0.0, 0, 0.14, 0.34, 0.14, c); put_rod(0.9, 0.0, 0, 0.1, 0.5, c, 0, 90); solid_can(#{ x: 1.2, y: 0.3, z: 0, w: 0.95, h: 0.8, top: 0.1, color: c, roll: 90 }); put_rod(-0.5, 0.15, 0, 0.06, 0.32, "#fff2dc", 0, 0); }
        "suitcase" => { stand_box(0, 0, 0, 1.7, 1.05, 0.7, "#e08a3f"); for x in [-0.5, 0.5] { stand_box(x, -0.01, 0, 0.16, 1.08, 0.74, "#7a4f3f"); } stand_box(0, 1.05, 0, 0.5, 0.14, 0.16, "#7a4f3f"); stand_egg(0.05, 0.5, 0.34, 0.36, 0.36, 0.08, "#6fc7e8"); star3(-0.75 + 0.4, 0.3, 0.38, 0.2, "#fff2c0"); }
        "to office" => { stand_box(0, 0, 0, 1.5, 1.1, 0.3, "#7d4f9e"); stand_box(0, 1.1, 0, 1.7, 0.14, 0.5, "#efb94a"); stand_egg(0.35, 1.2, 0, 0.32, 0.34, 0.32, "#ffd15c"); }
        "to attic" => { for s in [-1, 1] { put_rod(s * 0.42, 3.4, 0, 0.13, 7.2, "#ffcf5a", -8, 0); } for i in 0..9 { put_rod(0, 0.4 + i * 0.75, 0.42 - i * 0.1, 0.1, 0.9, "#ffe9a8", 0, 90); } }
        "duster" => { stand_box(0, 0, -0.3, 1.0, 1.4, 0.8, "#5f86c9"); put_rod(0.1, 2.0, 0, 0.1, 1.5, "#c0503f", 0, 10); for i in 0..9 { let a = i * 0.7; solid_ball(#{ x: -0.08 + sin(a) * 0.26, y: 2.9 + (i % 3) * 0.16, z: cos(a) * 0.2, w: 0.3, h: 0.7, d: 0.22, color: ["#ff8fc0", "#ffb8d8", "#ff6fa8"][i % 3], roll: sin(a) * 40 }); } }
        "box" => { stand_box(0, 0, 0, 1.15, 0.85, 0.95, "#e8b04a"); stand_box(0, 0.82, 0, 1.25, 0.2, 1.05, "#ffcf6f"); stand_box(0, 0, 0, 0.12, 1.05, 1.08, "#ffffff"); stand_box(0, 0, 0, 1.28, 1.05, 0.12, "#ffffff"); for s in [-1, 1] { stand_egg(s * 0.18, 1.0, 0, 0.34, 0.22, 0.2, "#ffffff"); } }
        "window" => { solid_can(#{ x: 0, y: 0, z: 0, w: 2.2, h: 0.24, color: "#ffcf5a", tilt: 90 }); solid_can(#{ x: 0, y: 0, z: 0.06, w: 1.85, h: 0.24, color: "#9fd0ff", tilt: 90, look: "glow" }); stand_box(0, -0.95, 0.16, 0.12, 1.9, 0.1, "#ffcf5a"); stand_box(0, -0.06, 0.16, 1.9, 0.12, 0.1, "#ffcf5a"); }
        "horse" => { for s in [-1, 1] { for i in 0..5 { let a = (i - 2) * 0.3; stand_box(sin(a) * 1.6, 0.1 + (1.0 - cos(a)) * 1.6, s * 0.3, 0.55, 0.14, 0.14, "#4f7fc0"); } } stand_egg(0, 0.7, 0, 1.6, 0.8, 0.75, "#fff2dc"); for x in [-0.5, 0.5] { for s in [-1, 1] { put_rod(x, 0.55, s * 0.26, 0.16, 0.8, "#fff2dc", 0, 0); } } stand_egg(0.75, 1.2, 0, 0.55, 1.0, 0.45, "#fff2dc"); stand_egg(1.05, 1.75, 0, 0.75, 0.5, 0.42, "#fff2dc"); stand_egg(1.2, 1.95, 0.2, 0.12, 0.14, 0.1, "#2b2144"); for i in 0..4 { stand_egg(0.62 - i * 0.06, 2.0 - i * 0.25, 0, 0.3, 0.36, 0.24, "#ff7f6a"); } stand_egg(-0.85, 0.9, 0, 0.3, 0.8, 0.3, "#ff7f6a"); stand_box(0, 1.36, 0, 0.6, 0.14, 0.7, "#d2466a"); }
        "trunk" => { stand_box(0, 0, 0, 1.7, 0.8, 1.05, "#6f4fa0"); solid_can(#{ x: 0, y: 0.8, z: 0, w: 1.05, h: 1.7, color: "#8a63c0", roll: 90 }); for x in [-0.6, 0.6] { solid_can(#{ x: x, y: 0.8, z: 0, w: 1.12, h: 0.16, color: "#ffcf5a", roll: 90 }); stand_box(x, 0, 0, 0.16, 0.8, 1.1, "#ffcf5a"); } stand_box(0, 0.62, 0.52, 0.3, 0.36, 0.1, "#ffcf5a"); }
        "ladder" => { stand_can(0, -0.02, 0, 2.0, 0.06, 1.0, "#ffcf5a", "plain"); stand_can(0, 0.0, 0, 1.7, 0.06, 1.0, "#241a3f", "plain"); for s in [-1, 1] { put_rod(s * 0.35, 0.3, -0.2, 0.1, 0.9, "#ffe9a8", 0, 0); } put_rod(0, 0.4, -0.2, 0.08, 0.7, "#ffe9a8", 0, 90); }
        "signpost" => { put_rod(0, 1.9, 0, 0.24, 3.8, "#8f6fc0", 0, if after { 0 } else { 5 }); stand_can(0, 3.75, 0, 0.42, 0.24, 0.3, "#ffcf5a", "plain"); for i in 0..3 { let c = ["#6fc7e8", "#ff8f6b", "#9fd86a"][i]; stand_box((if i == 0 { -0.4 } else if i == 2 { 0.4 } else { 0.0 }), 3.1 - i * 0.55, 0.16, 1.6, 0.42, 0.12, c, "plain", if after { 0 } else { [14, -22, 30][i] }, 0, if after { 0 } else { [-16, 20, -28][i] }); } stone(0, 0, 0, 0.9, 0.4, 0.9, "#c2c6dc"); }
        "train" => { stand_box(0, 0.35, 0, 1.6, 0.3, 3.0, "#3a3560"); solid_can(#{ x: 0, y: 1.25, z: 0.5, w: 1.35, h: 1.9, color: "#e8587a", tilt: 90 }); solid_can(#{ x: 0, y: 1.25, z: 1.45, w: 1.42, h: 0.2, color: "#ffcf5a", tilt: 90 }); stand_box(0, 0.6, -1.0, 1.7, 2.1, 1.1, "#4f7fc0"); stand_box(0, 2.6, -1.0, 2.0, 0.2, 1.4, "#ffcf5a"); stand_box(0, 1.7, -0.42, 1.1, 0.6, 0.1, "#cfe8ff"); stand_can(0, 1.8, 0.95, 0.42, 0.9, 1.4, "#3a3560", "plain"); stand_can(0, 2.65, 0.95, 0.7, 0.14, 1.0, "#ffcf5a", "plain"); for s in [-1, 1] { for z in [-0.9, 0.1, 1.0] { solid_can(#{ x: s * 0.82, y: 0.4, z: z, w: 0.75, h: 0.18, color: "#ffcf5a", roll: 90 }); } stand_egg(s * 0.3, 1.32, 1.5, 0.34, 0.08, 0.1, "#2b2144"); } stand_egg(0, 0.95, 1.5, 0.22, 0.14, 0.12, "#2b2144"); solid_can(#{ x: 0, y: 0.72, z: 1.2, w: 1.5, h: 0.32, round: 0.1, color: "#9fd86a", tilt: 90 }); stand_box(0.45, 0.1, 1.55, 0.3, 0.7, 0.12, "#9fd86a"); }
        "puddle" => { solid_can(#{ x: 0, y: 0.03, z: 0, w: 2.4, h: 0.06, color: "#5fc0f0", look: "water" }); solid_can(#{ x: 0.9, y: 0.03, z: 0.4, w: 1.2, h: 0.055, color: "#5fc0f0", look: "water" }); }
        "mailbox" => { stand_can(0, 0, 0, 0.85, 0.2, 1.0, "#3a3560", "plain"); stand_can(0, 0.2, 0, 0.75, 1.5, 1.0, "#e2473f", "plain"); stand_egg(0, 1.35, 0, 0.86, 0.7, 0.86, "#e2473f"); stand_box(0, 1.3, 0.34, 0.5, 0.1, 0.12, "#2b2144"); stand_box(0, 0.7, 0.36, 0.42, 0.4, 0.06, "#ffffff"); }
        "to hollow" => { stand_can(0, 0, 0, 0.12, 1.4, 1.0, "#8f6fc0", "plain"); solid_can(#{ x: 0.42, y: 1.45, z: 0, w: 0.62, h: 1.0, top: 0.5, color: "#ff8f6b", roll: 90 }); for i in 0..3 { stand_egg(0.9 + i * 0.35, 1.7 + i * 0.12, 0, 0.6, 0.12, 0.3, "#ffffffb0"); } }
        "dandelion" => { solid_stalk(#{ x: 0, y: 0, z: 0, w: 0.26, h: 4.2, top: 0.8, color: "#7fc05a" }); for i in 0..3 { solid_ball(#{ x: sin(i * 2.1) * 0.7, y: 0.35, z: cos(i * 2.1) * 0.5, w: 1.5, h: 0.2, d: 0.5, color: "#6fb04a", turn: i * 120 + 90, roll: 24 }); } stand_egg(0, 4.2, 0, 0.7, 0.7, 0.7, "#e8d9a0"); let n = if after { 12 } else { 26 }; for i in 0..n { let a = i * 2.4; let up = 1.0 - (i + 0.5) / n * 2.0; let r = sqrt(max(1.0 - up * up, 0.0)); stand_egg(sin(a) * r * 0.85, 4.3 + up * 0.85, cos(a) * r * 0.85, 0.46, 0.46, 0.46, "#ffffffd0"); } }
        "third" => { shroom(0, 0, 0, 1.7, 2.0, "#ffd15c", 3); if after { umbrella3(-0.75, 0, 0.3, 2.9, "#9fd86a"); } else { for i in 0..4 { stand_egg(0.1 + luck(i) * 0.4, 2.3 + i * 0.7, 0, 0.12, 0.2, 0.12, "#7fd0ff"); } } }
        "band" => { shroom(-1.75, 0, 0.35, 1.15, 1.2, "#ff6f6a", 1); shroom(-0.75, 0, -0.35, 1.25, 1.75, "#ff9f3c", 2); shroom(0.6, 0, -0.35, 1.25, 2.05, "#6fc7e8", 4); shroom(1.75, 0, 0.3, 1.15, 1.45, "#b98af0", 5); }
        "drip" => { stand_egg(0, -0.5, 0, 0.2, 0.34, 0.2, "#7fd0ff"); stand_egg(0, 0, 0, 0.5, 0.3, 0.5, "#6fb56a"); }
        "snail" => { stand_egg(0, 0, 0, 1.3, 0.34, 0.5, "#ffcf8a"); stand_egg(0.55, 0.05, 0, 0.4, 0.7, 0.38, "#ffcf8a"); solid_can(#{ x: -0.1, y: 0.7, z: 0, w: 1.0, h: 0.5, round: 0.2, color: "#c06fd0", tilt: 90 }); solid_can(#{ x: -0.1, y: 0.7, z: 0.06, w: 0.62, h: 0.5, round: 0.2, color: "#ffb0e0", tilt: 90 }); solid_can(#{ x: -0.1, y: 0.7, z: 0.1, w: 0.28, h: 0.5, round: 0.1, color: "#c06fd0", tilt: 90 }); for s in [-1, 1] { put_rod(0.62, 0.85, s * 0.1, 0.05, 0.36, "#ffcf8a", 0, 12); stand_egg(0.68, 0.98, s * 0.1, 0.13, 0.13, 0.13, "#2b2144"); } }
        "seats" => { for i in 0..5 { stand_can((i - 2) * 0.62, 0, (i % 2) * 0.3, 0.5, 0.42, 1.2, ["#ff8f6b", "#6fc7e8", "#ffd15c", "#9fd86a", "#c98ad9"][i], "plain"); } }
        "pebbles" => { for i in 0..12 { stone(-0.8 + luck(i) * 1.7, (i % 3) * 0.12, -0.5 + luck(i + 4) * 1.0, 0.5, 0.4, 0.46, ["#d3d8e6", "#b9bfd6", "#e6dfd2"][i % 3]); } if after { stand_egg(0, 0.35, 0, 2.2, 0.75, 1.3, "#a8c4f0"); for i in 0..5 { stand_egg(-0.9 + i * 0.45, 0.85, 0.2, 0.36, 0.3, 0.3, "#ffffff"); } } }
        "notice" => { put_rod(0, 0.7, 0, 0.14, 1.5, "#8f6fc0", 0, 4); stand_box(0, 1.1, 0.06, 1.35, 0.95, 0.1, "#fff2dc", "plain", 0, 0, 4); for i in 0..3 { stand_box(-0.05, 1.8 - i * 0.22, 0.1, 0.9 - i * 0.2, 0.08, 0.05, "#7a6f94"); } }
        "back" => { put_rod(0, 0.55, 0, 0.13, 1.1, "#8f6fc0", 0, 0); stand_box(0.05, 0.75, 0.08, 1.15, 0.42, 0.1, "#ffcf5a", "plain", 0, 0, 0); solid_block(#{ x: 0.62, y: 0.96, z: 0.08, w: 0.3, h: 0.3, d: 0.1, color: "#ffcf5a", roll: 45 }); }
        "banner" => { stand_box(0, 1.3, -0.05, 2.9, 0.14, 0.14, "#ffcf5a"); if !after { stand_box(0, 0, 0, 2.6, 1.35, 0.1, "#8d8d9a"); for i in 0..3 { stand_box(0, 0.95 - i * 0.3, 0.06, 1.9 - i * 0.3, 0.1, 0.05, "#5a5a68"); } } else { stand_box(0, 0, -0.08, 2.4, 1.1, 0.04, "#fff2dc"); } }
        "junk" => { crate(0, 0, 0, 1.2, "#7f6fc0", 10); for s in [-1, 1] { put_rod(-0.1 + s * 0.22, 1.9, 0.1, 0.09, 1.6, "#ffcf5a", 0, 8); } for i in 0..3 { put_rod(-0.1 + i * 0.04, 1.4 + i * 0.4, 0.1, 0.07, 0.5, "#ffcf5a", 0, 98); } stand_can(0.35, 1.2, 0.3, 0.42, 0.5, 1.0, "#6fc7e8a0", "jelly"); stand_egg(0.35, 1.25, 0.3, 0.3, 0.3, 0.3, "#ff8f6b"); }
        "fountain" => { stand_can(0, 0, 0, 2.6, 0.55, 1.05, "#c9c2e6", "stone"); stand_can(0, 0.5, 0, 2.2, 0.08, 1.0, "#8f86b0", "plain"); stand_can(0, 0.5, 0, 0.5, 1.2, 0.8, "#c9c2e6", "stone"); stand_can(0, 1.6, 0, 1.4, 0.25, 1.4, "#c9c2e6", "stone"); solid_fish(#{ x: 0, y: 2.2, z: 0, size: 0.9, color: "#6fc7e8", mark: "#ffffff", pattern: "stripes", turn: 60, tilt: -30 }); }
        "goose" => { stand_egg(0, 0.25, 0, 1.2, 0.8, 0.8, "#ffffff"); stand_egg(-0.6, 0.6, 0, 0.5, 0.4, 0.4, "#ffffff"); for i in 0..5 { stand_egg(0.42 + i * 0.03, 0.7 + i * 0.2, 0, 0.3, 0.34, 0.3, "#ffffff"); } stand_egg(0.62, 1.6, 0, 0.46, 0.42, 0.4, "#ffffff"); solid_can(#{ x: 0.94, y: 1.76, z: 0, w: 0.2, h: 0.4, top: 0.4, color: "#ff9f3c", roll: 90 }); stand_egg(0.72, 1.84, 0.17, 0.1, 0.12, 0.08, "#2b2144"); for s in [-1, 1] { put_rod(0, 0.16, s * 0.18, 0.08, 0.34, "#ff9f3c", 0, 0); stand_egg(0.08, 0, s * 0.2, 0.34, 0.08, 0.24, "#ff9f3c"); } stand_box(0.5, 1.12, 0, 0.36, 0.12, 0.36, "#e8587a"); }
        "tent" => { stand_can(0, 0, 0, 2.3, 2.0, 0.95, "#fff2dc", "plain"); for i in 0..5 { let a = (i - 2) * 0.5; stand_box(sin(a) * 1.06, 0, cos(a) * 1.06, 0.4, 2.0, 0.14, "#e0563f"); } stand_can(0, 2.0, 0, 2.9, 1.5, 0.04, "#e0563f", "plain"); stand_egg(0, 3.35, 0, 0.3, 0.3, 0.3, "#ffcf5a"); stand_box(0.1, 0, 1.12, 0.7, 1.4, 0.12, "#4a2a3f"); }
        "cart" => { stand_box(0, 0.4, 0, 1.9, 0.9, 1.1, "#c986d8"); solid_can(#{ x: 0, y: 1.4, z: 0, w: 1.3, h: 2.0, color: "#ff8fb0", roll: 90 }); for x in [-0.6, 0.6] { solid_can(#{ x: x, y: 0.4, z: 0.6, w: 0.8, h: 0.14, color: "#ffcf5a", tilt: 90 }); solid_can(#{ x: x, y: 0.4, z: 0.66, w: 0.4, h: 0.12, color: "#7a4f9a", tilt: 90 }); } }
        "to pier" => { stand_box(0, 0, 0, 2.0, 0.7, 0.3, "#a58ac0", "wood"); put_rod(0, 1.9, 0, 0.16, 3.4, "#fff2dc", 0, 0); solid_can(#{ x: 0, y: 2.8, z: 0.1, w: 1.0, h: 0.2, round: 0.08, color: "#6fc7e8", tilt: 90 }); stand_box(0, 2.45, 0.24, 0.12, 0.6, 0.06, "#ffffff"); stand_box(0, 2.75, 0.24, 0.4, 0.1, 0.06, "#ffffff"); stand_box(0, 2.42, 0.24, 0.5, 0.1, 0.06, "#ffffff"); }
        "pot" => { stand_can(0, 0.5, 0, 1.9, 1.5, 1.15, "#5a5a7a", "plain"); stand_can(0, 1.9, 0, 2.4, 0.2, 1.0, "#7a7a9e", "plain"); stand_can(0, 2.0, 0, 2.0, 0.14, 1.0, "#ff9f3c", "jelly"); for i in 0..5 { stand_egg(sin(i * 1.9) * 0.6, 2.05, cos(i * 1.9) * 0.6, 0.3, 0.2, 0.3, ["#ffd98a", "#8fd46a", "#ff7f5a"][i % 3]); } for s in [-1, 1] { stand_egg(s * 1.15, 1.3, 0, 0.3, 0.4, 0.3, "#ffcf5a"); } }
        "dumplings" => { stand_can(0, 0, 0, 1.3, 0.1, 1.2, "#ffffff", "plain"); for i in 0..5 { if after && i == 4 { continue; } let p = [[-0.35, 0.08, 0.1], [0.3, 0.08, 0.2], [0.0, 0.08, -0.3], [0.05, 0.42, 0.05], [0.0, 0.75, 0.05]][i]; stand_egg(p[0], p[1], p[2], 0.6, 0.48, 0.6, "#f0dcb4"); stand_egg(p[0], p[1] + 0.38, p[2], 0.2, 0.14, 0.2, "#e0c490"); } }
        "menu" => { stand_box(0, 0, 0, 1.8, 2.0, 0.14, "#ffcf5a"); stand_box(0, 0.12, 0.06, 1.56, 1.76, 0.12, "#2f4a4a"); for i in 0..4 { stand_box(-0.1, 1.45 - i * 0.36, 0.13, 1.0 - (i % 2) * 0.2, 0.1, 0.04, "#fff2dc"); } stand_can(0.45, 0.25, 0.14, 0.4, 0.2, 1.5, "#ff9f7a", "plain"); }
        "table" => { stand_can(0, 1.0, 0, 2.0, 0.14, 1.0, "#6fc7e8", "plain"); for i in 0..4 { let a = i * 1.57 + 0.7; put_rod(sin(a) * 0.65, 0.5, cos(a) * 0.65, 0.13, 1.0, "#ffcf5a", 0, 0); } stand_can(-0.3, 1.14, 0.1, 0.46, 0.22, 1.5, "#ff9f7a", "plain"); stand_can(0.4, 1.14, -0.1, 0.24, 0.4, 1.0, "#c98ad9", "plain"); }
        "mirror" => { solid_ball(#{ x: 0, y: 2.6, z: 0, w: 2.1, h: 4.6, d: 0.3, color: "#ffcf5a" }); solid_ball(#{ x: 0, y: 2.6, z: 0.08, w: 1.75, h: 4.2, d: 0.26, color: "#cfeaff" }); solid_block(#{ x: -0.2, y: 3.0, z: 0.22, w: 0.16, h: 1.5, d: 0.05, round: 0.02, color: "#ffffff", roll: 24 }); for s in [-1, 1] { put_rod(s * 0.6, 0.4, -0.2, 0.14, 1.2, "#ffcf5a", 0, s * -14); } }
        "mannequin" => { stand_can(0, 0, 0, 0.9, 0.14, 0.9, "#ffcf5a", "plain"); put_rod(0, 0.8, 0, 0.12, 1.4, "#ffcf5a", 0, 0); stand_egg(0, 1.3, 0, 1.1, 1.7, 0.8, "#fff0f6"); stand_egg(-0.28, 1.35, 0.06, 0.62, 1.6, 0.8, "#6f7fd0"); stand_egg(0, 2.9, 0, 0.3, 0.4, 0.3, "#ffcf5a"); for i in 0..3 { stand_egg(-0.1, 2.5 - i * 0.35, 0.4, 0.1, 0.1, 0.08, "#ffd15c"); } }
        "pins" => { stand_egg(0, 0, 0, 0.9, 0.6, 0.8, "#e8587a"); for i in 0..12 { let a = i * 2.4; let r = 0.12 + (i % 4) * 0.09; put_rod(sin(a) * r, 0.66, cos(a) * r, 0.025, 0.36, "#d8dbe8", cos(a) * 22, sin(a) * 22); stand_egg(sin(a) * r * 1.5, 0.78, cos(a) * r * 1.5, 0.09, 0.09, 0.09, ["#ffd15c", "#6fc7e8", "#9fd86a", "#ffffff"][i % 4]); } stand_egg(0.42, 0.18, 0.2, 0.12, 0.12, 0.12, "#2b2144"); }
        "rolls" => { stand_box(0, -0.3, 0, 4.2, 0.14, 0.9, "#fff0f6"); for i in 0..6 { let x = -1.65 + i * 0.66; solid_can(#{ x: x, y: 0.12, z: 0, w: 0.58, h: 1.0, color: ["#e8697f", "#6fc7e8", "#ffd15c", "#9fd86a", "#c98ad9", "#ff9f5a"][i], tilt: 90 }); solid_can(#{ x: x, y: 0.12, z: 0.1, w: 0.22, h: 1.0, color: "#fff2dc", tilt: 90 }); if i < 5 { solid_can(#{ x: x + 0.33, y: 0.6, z: 0, w: 0.55, h: 1.0, color: ["#5f8fc9", "#d9735f", "#8f78d8", "#5fae8f", "#f0b04a"][i], tilt: 90 }); solid_can(#{ x: x + 0.33, y: 0.6, z: 0.1, w: 0.2, h: 1.0, color: "#fff2dc", tilt: 90 }); } } }
        "boat" => { stand_egg(0, -0.9, 0, 4.4, 2.0, 2.2, "#e8697f"); stand_egg(0, 0.1, 0, 4.1, 0.95, 1.9, "#ffe9c9"); stand_egg(0, 0.35, 0, 3.7, 0.85, 1.6, "#a5704f"); put_rod(0.4, 2.4, -0.3, 0.16, 4.2, "#fff2dc", 0, 0); solid_can(#{ x: 1.3, y: 2.9, z: -0.3, w: 1.9, h: 2.8, top: 0.02, d: 0.14, color: "#ffffff", roll: 0 }); stand_box(0.8, 4.2, -0.3, 0.8, 0.4, 0.08, "#ffcf5a"); stand_box(0.4, 0.8, -0.2, 2.6, 0.16, 1.2, "#8a4fa8"); }
        "hole" => { solid_can(#{ x: 0, y: 0, z: 0, w: 0.62, h: 0.2, color: "#ffcf5a", tilt: 90 }); if after { stand_egg(0, -0.3, 0.1, 0.56, 0.56, 0.4, "#f0dcb4"); } else { solid_can(#{ x: 0, y: 0, z: 0.04, w: 0.44, h: 0.2, color: "#241a3f", tilt: 90 }); stand_egg(0.05, -0.9, 0.16, 0.16, 0.5, 0.12, "#7fd0ff"); } }
        "gull" => { put_rod(0, -1.6, 0, 0.32, 3.0, "#6b5490", 0, 0); stand_egg(0, 0, 0, 0.9, 0.6, 0.6, "#ffffff"); stand_egg(0.35, 0.36, 0, 0.42, 0.42, 0.4, "#ffffff"); solid_can(#{ x: 0.64, y: 0.54, z: 0, w: 0.15, h: 0.34, top: 0.2, color: "#ffb03c", roll: 98 }); stand_egg(0.44, 0.58, 0.16, 0.09, 0.1, 0.07, "#2b2144"); stand_egg(-0.12, 0.14, 0.24, 0.8, 0.34, 0.16, "#a9b4c9"); stand_egg(-0.12, 0.14, -0.24, 0.8, 0.34, 0.16, "#a9b4c9"); }
        "rope" => { for i in 0..4 { stand_can(0, i * 0.17, 0, 1.2 - i * 0.14, 0.2, 1.0, if i % 2 == 0 { "#ffd98a" } else { "#e8b866" }, "plain"); } stand_egg(0.5, 0.5, 0.3, 0.4, 0.22, 0.24, "#ffd98a"); }
        "cloud" => { for p in [[0, 0, 0, 1.5], [-0.8, -0.05, 0.1, 1.1], [0.8, -0.08, 0.05, 1.15], [-0.35, 0.45, -0.1, 1.05], [0.4, 0.4, 0, 1.0]] { let s = if after { 0.72 } else { 1.0 }; stand_egg(p[0] * s, p[1] * s, p[2], p[3] * s, p[3] * 0.85 * s, p[3] * s, "#ffffff", if after { "plain" } else { "glow" }); } stand_egg(-0.25, 0.42, 0.72, 0.13, 0.16, 0.08, "#2b2144"); stand_egg(0.25, 0.42, 0.72, 0.13, 0.16, 0.08, "#2b2144"); stand_egg(0, 0.28, 0.76, 0.2, 0.08, 0.08, "#2b2144"); put_rod(0.6, -1.9, 0, 0.05, 4.2, "#ffcf5a", 0, 8); stand_can(0.9, -4.5, 0, 0.3, 1.0, 0.8, "#a5704f", "plain"); }
        "shells" => { for i in 0..6 { let x = -0.7 + i * 0.28; solid_ball(#{ x: x, y: 0.14, z: (i % 2) * 0.35 - 0.1, w: 0.42, h: 0.3, d: 0.4, color: ["#ffb0c8", "#fff2dc", "#ffcf9a"][i % 3], turn: i * 40 }); stand_egg(x, 0.2, (i % 2) * 0.35 + 0.02, 0.14, 0.16, 0.14, "#e88fa8"); } }
        "carving" => { stone(0, 0, 0, 1.9, 2.9, 1.2, "#b0a6d6"); solid_can(#{ x: 0, y: 1.6, z: 0.56, w: 1.1, h: 0.12, color: "#8d84b8", tilt: 80 }); solid_star(#{ x: 0, y: 1.62, z: 0.68, w: 0.8, h: 0.8, d: 0.12, color: "#ffd86a" }); }
        "crab" => { stand_egg(0, 0.12, 0, 0.8, 0.42, 0.56, "#ff6f4f"); for s in [-1, 1] { stand_egg(s * 0.55, 0.3, 0.15, 0.32, 0.3, 0.26, "#ff6f4f"); put_rod(s * 0.16, 0.6, 0.1, 0.05, 0.3, "#ff6f4f", 0, 0); stand_egg(s * 0.16, 0.7, 0.1, 0.15, 0.16, 0.15, "#ffffff"); stand_egg(s * 0.16, 0.74, 0.17, 0.07, 0.08, 0.05, "#2b2144"); for i in 0..3 { put_rod(s * 0.42, 0.12, -0.1 + i * 0.14, 0.06, 0.4, "#e8583f", 0, s * 50); } } sock3(0.55, 0.42, 0.15, 0.34, "#6fc7e8"); }
        "ballot" => { stand_box(0, 0, 0, 1.0, 0.95, 0.8, "#6fc7e8"); stand_box(0, 0.95, 0, 1.1, 0.14, 0.9, "#ffcf5a"); stand_box(0, 1.05, 0, 0.5, 0.06, 0.12, "#2b2144"); if after { stand_box(0.06, 1.05, 0, 0.36, 0.3, 0.04, "#ffffff"); } sock3(-0.05, 0.2, 0.42, 0.5, "#ff7fa8"); }
        "pile" => { for i in 0..16 { let a = i * 2.4; let r = 0.95 - (i / 16.0) * 0.8; sock3(sin(a) * r, i * 0.09, cos(a) * r * 0.8, 0.75, ["#ff8f6b", "#6fc7e8", "#ffd15c", "#9fd86a", "#c98ad9", "#ff7f9f"][i % 6]); } }
        "painting" => { stand_box(0, 0, 0, 2.2, 1.9, 0.16, "#ffcf5a"); stand_box(0, 0.14, 0.05, 1.9, 1.62, 0.14, "#6fb0e8"); stand_box(0, 0.14, 0.09, 1.9, 0.4, 0.12, "#3f7fb8"); stand_can(0.3, 0.35, 0.14, 0.36, 0.95, 0.75, "#ffffff", "plain"); stand_egg(0.3, 1.25, 0.14, 0.34, 0.3, 0.14, "#ffe05a"); solid_can(#{ x: -0.4, y: 1.15, z: 0.14, w: 0.62, h: 0.08, color: "#fff2c0", tilt: 90 }); solid_can(#{ x: -0.26, y: 1.23, z: 0.17, w: 0.5, h: 0.08, color: "#6fb0e8", tilt: 90 }); }
        "thread" => { let h = if after { 1.2 } else { 2.2 }; stand_box(0, 1.6 - h, 0, 1.0, h, 0.3, "#e8587a"); for i in 0..6 { stand_egg(0.35 + sin(i * 1.4) * 0.14, 1.4 - h - i * 0.2, 0.1, 0.09, 0.3, 0.09, "#ffd15c"); } }
        "audience" => { for i in 0..2 { let x = -0.5 + i; stand_can(x, 0, 0, 0.6, 0.5, 0.9, "#ffcf5a", "plain"); sock3(x, 0.5, 0, 0.85, ["#6fc7e8", "#9fd86a"][i]); for s in [-1, 1] { stand_egg(x + 0.3 + s * 0.12, 0.72, 0.18, 0.12, 0.14, 0.08, "#ffffff"); stand_egg(x + 0.3 + s * 0.12, 0.74, 0.22, 0.06, 0.08, 0.05, "#2b2144"); } } }
        "loom" => { for s in [-1, 1] { stand_box(s * 1.25, 0, 0, 0.24, 5.0, 0.4, "#c97f5a", "wood"); } for y in [0.5, 4.6] { solid_can(#{ x: 0, y: y, z: 0, w: 0.34, h: 2.8, color: "#ffcf5a", roll: 90 }); } for i in 0..13 { stand_box(-0.96 + i * 0.16, 0.6, 0, 0.05, 3.9, 0.05, "#fff2dc"); } for i in 0..7 { stand_box(0, 0.7 + i * 0.3, 0.05, 2.1, 0.28, 0.12, ["#ff8f6b", "#ffd15c", "#9fd86a", "#6fc7e8", "#c98ad9", "#ff7f9f", "#ffd15c"][i]); } }
        "scarf" => { for i in 0..22 { let t = i * 0.42; stand_egg(sin(t) * 1.35, 0.02 + (i % 2) * 0.03 + i * 0.012, cos(t * 0.5) * 0.7, 0.62, 0.24, 0.62, ["#ff8f6b", "#ffd15c", "#6fc7e8", "#c98ad9"][i / 2 % 4]); } }
        "moths" => { for p in [[-0.6, 0.2, 0], [0.45, 0.5, 0.2], [0.1, -0.4, 0.3]] { stand_egg(p[0], p[1], p[2], 0.2, 0.42, 0.2, "#b9a0d8"); for s in [-1, 1] { solid_ball(#{ x: p[0] + s * 0.26, y: p[1] + 0.28, z: p[2], w: 0.44, h: 0.4, d: 0.07, color: "#ffe0b0", roll: s * 24 }); stand_egg(p[0] + s * 0.28, p[1] + 0.2, p[2] + 0.03, 0.14, 0.14, 0.06, "#ff9f6e"); } stand_box(p[0], p[1] + 0.08, p[2] + 0.09, 0.2, 0.18, 0.05, "#ffffff"); } }
        "basket" => { stand_can(0, 0, 0, 1.3, 0.75, 1.2, "#d99a5a", "plain"); stand_can(0, 0.7, 0, 1.6, 0.14, 1.0, "#ffcf5a", "plain"); for i in 0..5 { stand_egg([-0.4, 0.3, 0, -0.1, 0.35][i], 0.65 + (i / 3) * 0.3, [0, 0.2, -0.3, 0.25, -0.1][i], 0.66, 0.66, 0.66, ["#ff8f6b", "#6fc7e8", "#9fd86a", "#c98ad9", "#ffd15c"][i]); } }
        "lamp" => { stand_can(0, 0, 0, 1.5, 0.2, 1.0, "#ffcf5a", "plain"); solid_can(#{ x: 0, y: 1.15, z: 0, w: 1.7, h: 1.9, round: 0.3, color: "#cfeaff70", look: "jelly" }); stand_can(0, 2.1, 0, 1.6, 0.2, 1.0, "#ffcf5a", "plain"); stand_can(0, 2.3, 0, 1.2, 0.5, 0.2, "#e8697f", "plain"); }
        "machine2" => { for i in 0..3 { let x = -0.85 + i * 0.85; solid_can(#{ x: x, y: 0.75, z: 0.4, w: 0.72, h: 0.2, color: "#ffcf5a", tilt: 90 }); solid_can(#{ x: x, y: 0.75, z: 0.46, w: 0.55, h: 0.2, color: "#fff2dc", tilt: 90 }); } put_rod(1.45, 1.0, 0.2, 0.12, 0.9, "#e8697f", 0, 20); stand_egg(1.6, 1.36, 0.2, 0.26, 0.26, 0.26, "#e8697f"); }
        "telescope" => { solid_can(#{ x: 0.1, y: 0.3, z: 0, w: 0.5, h: 1.6, top: 0.75, color: "#ffcf5a", roll: 62 }); solid_can(#{ x: -0.62, y: -0.08, z: 0, w: 0.62, h: 0.24, color: "#e8697f", roll: 62 }); }
        "bucket" => { stand_can(0, 0, 0, 0.8, 0.8, 1.25, "#6fc7e8", "plain"); stand_can(0, 0.72, 0, 1.02, 0.12, 1.0, "#ffffff", "plain"); stand_can(0, 0.78, 0, 0.86, 0.07, 1.0, "#3f7fb8", "plain"); stand_egg(0.1, 0.8, 0.1, 0.3, 0.06, 0.3, "#fff2c0", "glow"); }
        "birds" => { for p in [[-0.7, 0, 0], [0.1, 0.4, 0.2], [0.8, -0.1, -0.1]] { stand_egg(p[0], p[1], p[2], 0.3, 0.22, 0.4, "#ffffff"); for s in [-1, 1] { solid_ball(#{ x: p[0] + s * 0.3, y: p[1] + 0.2, z: p[2], w: 0.6, h: 0.1, d: 0.26, color: "#ffffff", roll: s * -26 }); } } }
        "stairs" => { stand_can(0, -0.02, 0, 2.0, 0.08, 1.0, "#ffcf5a", "plain"); stand_can(0, 0.02, 0, 1.7, 0.06, 1.0, "#1f2a4f", "plain"); for i in 0..3 { stand_box(0.2, 0.0, 0.5 - i * 0.4, 1.0, 0.12, 0.3, "#d8e2f0"); } put_rod(-0.85, 0.5, 0, 0.1, 1.1, "#e8697f", 0, 0); }
        "gargoyle" => { stand_egg(0, 0, 0, 1.1, 1.1, 0.9, "#a8a2c8", "rock"); for s in [-1, 1] { solid_can(#{ x: s * 0.36, y: 1.15, z: 0, w: 0.24, h: 0.5, top: 0.05, color: "#8d86b4", roll: s * 20 }); stand_egg(s * 0.22, 0.6, 0.4, 0.22, 0.24, 0.12, "#ffffff"); stand_egg(s * 0.2, 0.64, 0.46, 0.1, 0.12, 0.06, "#2b2144"); solid_ball(#{ x: s * 0.72, y: 0.55, z: -0.1, w: 0.7, h: 0.6, d: 0.12, color: "#8d86b4", roll: s * 30 }); } stand_egg(0, 0.3, 0.42, 0.34, 0.12, 0.1, "#4a3f6a"); }
        "moat" => { stand_egg(0, 0.05, 0, 0.8, 0.45, 0.55, "#ffe05a"); stand_egg(0.28, 0.35, 0, 0.42, 0.42, 0.4, "#ffe05a"); stand_egg(0.52, 0.46, 0, 0.24, 0.12, 0.2, "#ff9f3c"); stand_egg(0.36, 0.56, 0.17, 0.08, 0.1, 0.06, "#2b2144"); stand_can(0.26, 0.74, 0, 0.26, 0.16, 1.2, "#ffcf5a", "plain"); }
        "flag" => { put_rod(-0.8, -0.8, -0.2, 0.12, 3.6, "#ffcf5a", 0, 0); for i in 0..5 { stand_box(-0.55 + i * 0.36, -0.35 + sin(i * 1.3) * 0.06, sin(i * 1.3) * 0.1 - 0.1, 0.38, 1.0, 0.08, if i % 2 == 0 { "#8f8fa8" } else { "#7a7a94" }); } solid_star(#{ x: 0.7, y: -0.15, z: 0.02, w: 0.24, h: 0.24, d: 0.08, color: "#ffe05a" }); }
        "oven" => { stand_box(0, 0.3, 0, 2.2, 1.9, 0.3, "#5a4a78"); stand_box(0, 0.5, 0.12, 1.7, 1.4, 0.14, "#ffb03c", "glow"); for i in 0..4 { stand_box(-0.6 + i * 0.4, 0.5, 0.2, 0.08, 1.4, 0.08, "#3a2f55"); } stand_can(-0.1, 0.75, 0.05, 0.9, 0.16, 0.9, "#fff2dc", "plain"); stand_box(0, 2.4, 0.15, 1.6, 0.14, 0.14, "#ffcf5a"); for i in 0..3 { stand_egg(-0.5 + i * 0.5, 2.7, 0.15, 0.24, 0.24, 0.2, ["#ff7f6a", "#ffd15c", "#9fd86a"][i]); } }
        "cakes" => { stand_can(-0.6, 0, 0, 0.95, 0.06, 1.0, "#ffffff", "plain"); stand_can(-0.6, 0.06, 0, 0.75, 0.2, 0.9, "#ffb0c8", "plain"); stand_can(0.55, 0, 0.1, 1.0, 0.06, 1.0, "#ffffff", "plain"); if !after { stand_can(0.55, 0.06, 0.1, 0.8, 0.05, 1.0, "#ffd98a", "plain"); } stand_can(0, 0, -0.45, 0.9, 0.3, 1.0, "#8fd0f0", "plain"); stand_egg(0, 0.18, -0.45, 0.8, 0.3, 0.8, "#fff2dc"); stand_egg(-0.6, 0.24, 0, 0.18, 0.18, 0.18, "#e2473f"); }
        "milk" => { stand_can(0, 0, 0, 0.5, 0.62, 1.0, "#6fc7e8", "plain"); stand_can(0, 0.6, 0, 0.42, 0.05, 1.0, "#ffffff", "plain"); solid_can(#{ x: 0.32, y: 0.32, z: 0, w: 0.36, h: 0.1, color: "#6fc7e8", tilt: 90 }); }
        "clock" => { solid_can(#{ x: 0, y: 0, z: 0, w: 1.6, h: 0.3, round: 0.1, color: "#e8697f", tilt: 90 }); solid_can(#{ x: 0, y: 0, z: 0.06, w: 1.3, h: 0.3, color: "#fff8ea", tilt: 90 }); for i in 0..12 { let a = i * 0.5236; stand_egg(sin(a) * 0.52, cos(a) * 0.52 - 0.04, 0.2, 0.08, 0.08, 0.05, "#5a4a78"); } solid_block(#{ x: -0.03, y: 0.22, z: 0.24, w: 0.07, h: 0.45, d: 0.04, color: "#2b2144", roll: -6 }); solid_block(#{ x: 0.14, y: -0.1, z: 0.24, w: 0.08, h: 0.34, d: 0.04, color: "#2b2144", roll: 120 }); }
        "to jars" => { stand_box(0.2, 0, 0, 0.3, 2.2, 1.8, "#a07fd0"); stand_box(0.1, 0, 0, 0.3, 1.95, 1.4, "#3a2f5f"); for i in 0..3 { stand_can(-0.1, 0.2 + i * 0.55, 0, 0.36, 0.44, 0.95, ["#ff6a5a", "#ffe05a", "#4f9cf0"][i], "jelly"); } }
        "shelf" => { for i in 0..3 { let x = (i - 1) * 0.72; if after && i == 1 { continue; } stand_can(x, 0, 0, 0.56, 0.74, 0.95, ["#ff6a5a", "#ffe05a", "#7fd85f"][i], "jelly"); stand_can(x, 0.72, 0, 0.46, 0.14, 0.9, "#ffcf5a", "plain"); stand_box(x, 0.2, 0.27, 0.34, 0.24, 0.05, "#ffffff"); } }
        "sign" => { stand_box(0, 0, 0, 1.9, 0.95, 0.12, "#ffcf5a"); stand_box(0, 0.08, 0.05, 1.72, 0.79, 0.1, "#fffdf4"); if after { stand_egg(0, 0.32, 0.1, 0.8, 0.32, 0.1, "#b4b4c4"); } }
        "lamps" => { for i in 0..5 { let p = [[-0.6, 0], [0.1, 0.3], [0.65, -0.1], [-0.2, -0.5], [0.4, -0.7]][i]; stand_can(p[0], 0, p[1], 0.4, 0.12, 0.8, "#6a6488", "plain"); stand_can(p[0], 0.1, p[1], 0.1, 0.5 + i * 0.12, 1.0, "#8a84a8", "plain"); stand_can(p[0], 0.55 + i * 0.12, p[1], 0.62, 0.42, 0.55, ["#ff9f7a", "#9fd86a", "#ffd15c", "#6fc7e8", "#c98ad9"][i], "plain"); } }
        "book" => { for s in [-1, 1] { solid_block(#{ x: s * 0.3, y: 0.1, z: 0, w: 0.62, h: 0.1, d: 0.8, round: 0.02, color: "#fffdf4", roll: s * 8 }); } stand_box(0, 0, 0, 1.36, 0.06, 0.92, "#c0503f"); if !after { stand_box(0.25, 0.14, 0.45, 0.14, 0.04, 0.4, "#ffd15c"); } else { stand_box(0.25, 0.14, 0.45, 0.34, 0.03, 0.3, "#ffe9b0"); } }
        "night" => { stand_box(0, -1.5, 0, 2.2, 3.2, 0.2, "#ffcf5a"); stand_box(0, -1.35, 0.05, 1.9, 2.9, 0.2, "#16205a"); stand_box(0, -1.35, 0.14, 0.1, 2.9, 0.1, "#ffcf5a"); stand_box(0, 0.05, 0.14, 1.9, 0.1, 0.1, "#ffcf5a"); solid_star(#{ x: -0.45, y: 0.75, z: 0.18, w: 0.5, h: 0.5, d: 0.06, color: "#ffe9a8", look: "glow" }); for s in [-1, 1] { stand_can(s * 1.2, -1.7, 0.1, 0.5, 3.4, 0.9, "#c05a90", "plain"); } }
        "candles" => { for i in 0..9 { let x = -0.4 + (i % 3) * 0.4; let z = -0.3 + (i / 3) * 0.3; let h = 0.12 + luck(i + 3) * 0.6; stand_can(x, 0, z, 0.2, h, 0.95, "#fff2dc", "plain"); stand_can(x, 0, z, 0.32, 0.07, 1.0, "#ffcf5a", "plain"); put_rod(x, h + 0.05, z, 0.03, 0.12, "#2b2144", 0, 0); } }
        "slippers" => { for s in [-1, 1] { stand_egg(s * 0.36, 0, 0, 0.5, 0.36, 0.95, "#b0a8d8"); for k in [-1, 1] { solid_ball(#{ x: s * 0.36 + k * 0.1, y: 0.52, z: 0.12, w: 0.13, h: 0.5, d: 0.1, color: "#b0a8d8", roll: k * 12 }); stand_egg(s * 0.36 + k * 0.1, 0.22, 0.4, 0.07, 0.08, 0.05, "#2b2144"); } stand_egg(s * 0.36, 0.14, 0.45, 0.1, 0.08, 0.06, "#ff8fc0"); } }
        "bear" => { stand_box(0, 0, 0, 1.0, 0.3, 0.8, "#7f6fd0"); stand_egg(0, 0.28, 0, 0.95, 0.95, 0.8, "#8fd4a8"); for s in [-1, 1] { stand_egg(s * 0.46, 0.55, 0.15, 0.26, 0.4, 0.26, "#8fd4a8"); } stand_egg(-0.17, 0.85, 0.34, 0.15, 0.17, 0.08, "#2b2144"); solid_block(#{ x: 0.17, y: 0.93, z: 0.38, w: 0.2, h: 0.05, d: 0.04, round: 0.01, color: "#2b2144", roll: 45 }); solid_block(#{ x: 0.17, y: 0.93, z: 0.38, w: 0.2, h: 0.05, d: 0.04, round: 0.01, color: "#2b2144", roll: -45 }); stand_box(0, 0.4, 0.4, 0.44, 0.34, 0.16, "#ffcf5a"); }
        "tag" => { put_rod(0, 1.15, 0, 0.05, 0.7, "#ffffff", 0, 14); stand_box(0, 0, 0, 1.6, 0.95, 0.12, "#fff2c8"); solid_can(#{ x: 0, y: 0.8, z: 0.05, w: 0.2, h: 0.1, color: "#ff8f6b", tilt: 90 }); for i in 0..4 { stand_box([-0.1, 0.05, -0.05, 0.1][i], 0.62 - i * 0.17, 0.07, [1.1, 1.3, 1.2, 0.9][i], 0.08, 0.03, ["#4f9cf0", "#e2574c", "#5fae4f", "#a06fd0"][i]); } }
        _ => {}
    }
}

/* ---- Pictures of what's in the bag, in a box so large ---- */

fn icon(id, x, y, s) {
    switch id {
        "ticket" | "stub" => { let c = if id == "stub" { "#f2c98a" } else { "#fff2dc" }; rect(x + s * 0.08, y + s * 0.24, s * 0.84, s * 0.52, s * 0.08, c, -10); if id == "stub" { plain_oval(x + s * 0.82, y + s * 0.12, s * 0.2, s * 0.2, "shade"); } text(if id == "stub" { "No. 1" } else { "9" }, x + s * 0.48, y + s * 0.51, s * if id == "stub" { 0.27 } else { 0.5 }, "#c0406a"); }
        "form" | "claim" | "paper" | "signed" => { rect(x + s * 0.16, y + s * 0.06, s * 0.68, s * 0.88, s * 0.05, "#fffdf4"); for i in 0..4 { plain_rect(x + s * 0.26, y + s * (0.2 + i * 0.12), s * (0.48 - (i % 2) * 0.12), s * 0.045, "#a9a3c0"); } if id == "claim" { ring(x + s * 0.44, y + s * 0.52, s * 0.36, s * 0.36, s * 0.06, "#8a4fd0"); sign("star", x + s * 0.52, y + s * 0.6, s * 0.2, s * 0.2, "#8a4fd0"); } if id == "signed" { tube([[x + s * 0.28, y + s * 0.8], [x + s * 0.4, y + s * 0.7], [x + s * 0.5, y + s * 0.82], [x + s * 0.7, y + s * 0.72]], s * 0.05, "#3f3a86"); } if id == "paper" { line(x + s * 0.28, y + s * 0.8, x + s * 0.72, y + s * 0.8, s * 0.03, "#e2574c"); } }
        "pad" | "inked" => { rect(x + s * 0.08, y + s * 0.24, s * 0.84, s * 0.58, s * 0.1, "#5a5a88"); rect(x + s * 0.16, y + s * 0.31, s * 0.68, s * 0.42, s * 0.06, if id == "pad" { "#b9b6c9" } else { "#7a3fd8" }); if id == "inked" { sign("drop", x + s * 0.62, y, s * 0.26, s * 0.3, "#7a3fd8"); } }
        "umbrella" => { tube([[x + s * 0.5, y + s * 0.2], [x + s * 0.5, y + s * 0.8], [x + s * 0.62, y + s * 0.92], [x + s * 0.74, y + s * 0.8]], s * 0.07, "#ffc83d"); pool(x + s * 0.06, y + s * 0.1, s * 0.88, s * 0.44, s * 0.22, "#6fc04a"); for i in 0..3 { plain_oval(x + s * (0.12 + i * 0.27), y + s * 0.44, s * 0.23, s * 0.16, "#4f9a38"); } }
        "four" => { oval(x + s * 0.1, y + s * 0.1, s * 0.8, s * 0.8, "#e0a020"); text("4", x + s * 0.49, y + s * 0.51, s * 0.62, "#fff6d8"); }
        "feather" => { sign("leaf", x + s * 0.12, y + s * 0.06, s * 0.76, s * 0.76, "#ff8fc0"); line(x + s * 0.2, y + s * 0.92, x + s * 0.72, y + s * 0.24, s * 0.035, "#ffffff"); }
        "postcard" => { rect(x + s * 0.05, y + s * 0.2, s * 0.9, s * 0.62, s * 0.05, "#fffdf4", -6); rect(x + s * 0.68, y + s * 0.24, s * 0.18, s * 0.2, s * 0.02, "#e2574c", -6); for i in 0..3 { let n = [2, 4, 5][i]; text("" + n, x + s * (0.2 + i * 0.2), y + s * 0.6, s * 0.28, "#4f6fc0"); } }
        "mailbag" => { pool(x + s * 0.1, y + s * 0.24, s * 0.8, s * 0.68, s * 0.2, "#6f8fd8"); tube([[x + s * 0.22, y + s * 0.34], [x + s * 0.4, y + s * 0.06], [x + s * 0.62, y + s * 0.06], [x + s * 0.8, y + s * 0.34]], s * 0.06, "#4a66a8"); rect(x + s * 0.32, y + s * 0.46, s * 0.36, s * 0.24, s * 0.03, "#ffffff"); line(x + s * 0.34, y + s * 0.48, x + s * 0.5, y + s * 0.6, s * 0.025, "#8a94b8"); line(x + s * 0.66, y + s * 0.48, x + s * 0.5, y + s * 0.6, s * 0.025, "#8a94b8"); }
        "fluff" | "wool" => { let c = if id == "wool" { "#fff2a8" } else { "#ffffff" }; if id == "wool" { glow(x - s * 0.1, y - s * 0.1, s * 1.2, s * 1.2, s * 0.4, "#ffe05a90"); } for p in [[0.08, 0.36, 0.46], [0.46, 0.36, 0.46], [0.26, 0.12, 0.48], [0.28, 0.44, 0.44]] { oval(x + s * p[0], y + s * p[1], s * p[2], s * p[2], c); } }
        "pillow" => { rect(x + s * 0.06, y + s * 0.24, s * 0.88, s * 0.56, s * 0.2, "#a8c4f0", -6); for i in 0..3 { plain_oval(x + s * (0.24 + i * 0.2), y + s * (0.5 - i * 0.03), s * 0.1, s * 0.1, "#ffffff"); } }
        "soup" => { for i in 0..2 { tube([[x + s * (0.36 + i * 0.24), y + s * 0.34], [x + s * (0.3 + i * 0.24), y + s * 0.2], [x + s * (0.4 + i * 0.24), y + s * 0.04]], s * 0.05, "#ffffffb0"); } pool(x + s * 0.06, y + s * 0.42, s * 0.88, s * 0.46, s * 0.23, "#6fc7e8"); oval(x + s * 0.1, y + s * 0.38, s * 0.8, s * 0.2, "#ff9f3c"); }
        "tape" => { oval(x + s * 0.06, y + s * 0.12, s * 0.68, s * 0.68, "#ff7fa8"); oval(x + s * 0.27, y + s * 0.33, s * 0.26, s * 0.26, "#ffd0e0"); rect(x + s * 0.4, y + s * 0.66, s * 0.56, s * 0.16, s * 0.03, "#ffe05a"); for i in 0..4 { plain_rect(x + s * (0.48 + i * 0.12), y + s * 0.67, s * 0.025, s * 0.08, "#5a4a30"); } }
        "paddle" => { line(x + s * 0.18, y + s * 0.88, x + s * 0.6, y + s * 0.4, s * 0.1, "#e0a05a"); oval(x + s * 0.48, y + s * 0.06, s * 0.44, s * 0.48, "#f0b870"); oval(x + s * 0.58, y + s * 0.15, s * 0.26, s * 0.28, "#c98a4a"); }
        "hat" => { rect(x + s * 0.24, y + s * 0.1, s * 0.52, s * 0.64, s * 0.06, "#6a6880"); rect(x + s * 0.24, y + s * 0.54, s * 0.52, s * 0.12, 0.0, "#3a3850"); rect(x + s * 0.06, y + s * 0.68, s * 0.88, s * 0.16, s * 0.08, "#6a6880"); }
        "moustache" => { for k in [-1, 1] { sign("petal", x + s * (0.5 + k * 0.21 - 0.24), y + s * 0.3, s * 0.48, s * 0.42, "#6a3f2a", k * 66); } oval(x + s * 0.4, y + s * 0.4, s * 0.2, s * 0.2, "#6a3f2a"); }
        "banner" => { line(x + s * 0.06, y + s * 0.14, x + s * 0.94, y + s * 0.14, s * 0.07, "#ffc83d"); rect(x + s * 0.14, y + s * 0.15, s * 0.72, s * 0.7, s * 0.04, "#a2a2b0"); for i in 0..3 { plain_rect(x + s * 0.24, y + s * (0.3 + i * 0.15), s * (0.52 - i * 0.1), s * 0.05, "#62626f"); } }
        "tie" => { for k in [0, 1] { sign("petal", x + s * (0.02 + k * 0.44), y + s * 0.26, s * 0.52, s * 0.48, "#8f8f9e", if k == 0 { 90 } else { -90 }); } rect(x + s * 0.4, y + s * 0.38, s * 0.2, s * 0.24, s * 0.05, "#6f6f80"); }
        "dumpling" => { oval(x + s * 0.08, y + s * 0.2, s * 0.84, s * 0.72, "#f2dcae"); for i in 0..3 { line(x + s * 0.5, y + s * 0.26, x + s * (0.3 + i * 0.2), y + s * 0.44, s * 0.03, "#c9a66a"); } oval(x + s * 0.4, y + s * 0.12, s * 0.2, s * 0.18, "#e0c088"); }
        "shells" => { for p in [[0.04, 0.42, "#ff9fc0"], [0.48, 0.46, "#ffe2b8"], [0.26, 0.06, "#ffbf8a"]] { let a = x + s * p[0]; let b = y + s * p[1]; pool(a, b, s * 0.48, s * 0.4, s * 0.18, p[2]); rect(a + s * 0.17, b + s * 0.32, s * 0.14, s * 0.12, s * 0.03, p[2]); for k in [-1, 0, 1] { line(a + s * (0.24 + k * 0.04), b + s * 0.34, a + s * (0.24 + k * 0.13), b + s * 0.09, s * 0.022, "#a8607a"); } } }
        "thread" => { for k in [0, 1] { rect(x + s * 0.18, y + s * (0.08 + k * 0.66), s * 0.64, s * 0.18, s * 0.07, "#8f78c4"); } rect(x + s * 0.28, y + s * 0.22, s * 0.44, s * 0.56, s * 0.05, "#ffc83d"); for k in 0..4 { line(x + s * 0.3, y + s * (0.35 + k * 0.11), x + s * 0.7, y + s * (0.31 + k * 0.11), s * 0.025, "#c98a18"); } tube([[x + s * 0.7, y + s * 0.7], [x + s * 0.88, y + s * 0.74], [x + s * 0.9, y + s * 0.94]], s * 0.04, "#ffc83d"); }
        "beads" => { ring(x + s * 0.14, y + s * 0.14, s * 0.72, s * 0.72, s * 0.04, "#ffc83d"); for i in 0..9 { let a = i * 0.698; oval(x + s * (0.5 + sin(a) * 0.36 - 0.1), y + s * (0.5 + cos(a) * 0.36 - 0.1), s * 0.2, s * 0.2, ["#ffb0c8", "#fff2dc", "#ff9f7a"][i % 3]); } }
        "shears" => { line(x + s * 0.3, y + s * 0.62, x + s * 0.74, y + s * 0.08, s * 0.11, "#d3d9ea"); line(x + s * 0.7, y + s * 0.62, x + s * 0.26, y + s * 0.08, s * 0.11, "#b3bbd4"); ring(x + s * 0.1, y + s * 0.56, s * 0.36, s * 0.36, s * 0.09, "#e2574c"); ring(x + s * 0.54, y + s * 0.56, s * 0.36, s * 0.36, s * 0.09, "#e2574c"); }
        "wick" => { glow(x - s * 0.1, y - s * 0.1, s * 1.2, s * 1.2, s * 0.4, "#ffe05a"); for i in 0..5 { tube([[x + s * 0.32, y + s * (0.86 - i * 0.16)], [x + s * 0.5, y + s * (0.78 - i * 0.16)], [x + s * 0.68, y + s * (0.86 - i * 0.16)]], s * 0.14, "#fff2a8"); } sign("star", x + s * 0.36, y - s * 0.02, s * 0.28, s * 0.28, "#ffb020"); }
        "key" => { ring(x + s * 0.06, y + s * 0.28, s * 0.44, s * 0.44, s * 0.13, "#ff7fa8"); line(x + s * 0.5, y + s * 0.5, x + s * 0.9, y + s * 0.5, s * 0.13, "#ff7fa8"); for i in 0..2 { line(x + s * (0.7 + i * 0.18), y + s * 0.52, x + s * (0.7 + i * 0.18), y + s * 0.72, s * 0.1, "#ff7fa8"); } for i in 0..4 { plain_oval(x + s * (0.5 + i * 0.1), y + s * 0.47, s * 0.05, s * 0.05, "#ffffffa0"); } }
        "sock" => { tube([[x + s * 0.4, y + s * 0.2], [x + s * 0.4, y + s * 0.66], [x + s * 0.76, y + s * 0.74]], s * 0.3, "#6fc7e8"); rect(x + s * 0.21, y + s * 0.06, s * 0.38, s * 0.16, s * 0.06, "#ffffff"); sign("bolt", x + s * 0.64, y + s * 0.16, s * 0.28, s * 0.36, "#ffc83d"); }
        "icing" => { sign("drop", x + s * 0.2, y + s * 0.12, s * 0.6, s * 0.74, "#c4c4d2", 180); rect(x + s * 0.2, y + s * 0.08, s * 0.6, s * 0.18, s * 0.08, "#8f78c4"); oval(x + s * 0.4, y + s * 0.8, s * 0.2, s * 0.16, "#e6e6f0"); }
        "flatcake" => { oval(x + s * 0.02, y + s * 0.56, s * 0.96, s * 0.26, "#ffffff"); oval(x + s * 0.1, y + s * 0.52, s * 0.8, s * 0.2, "#ffd98a"); sign("arrow", x + s * 0.38, y + s * 0.08, s * 0.24, s * 0.34, "#ff8f6b", 180); }
        "box" => { rect(x + s * 0.08, y + s * 0.3, s * 0.84, s * 0.6, s * 0.06, "#e8b04a"); rect(x + s * 0.03, y + s * 0.2, s * 0.94, s * 0.2, s * 0.05, "#ffcf6f"); rect(x + s * 0.43, y + s * 0.2, s * 0.14, s * 0.7, 0.0, "#ffffff"); for k in [-1, 1] { oval(x + s * (0.5 + k * 0.14 - 0.13), y + s * 0.06, s * 0.26, s * 0.18, "#ffffff"); } }
        "jar" => { glow(x - s * 0.1, y - s * 0.05, s * 1.2, s * 1.2, s * 0.4, "#ffe05ab0"); pool(x + s * 0.16, y + s * 0.24, s * 0.68, s * 0.7, s * 0.16, "#ffd83a"); rect(x + s * 0.22, y + s * 0.1, s * 0.56, s * 0.18, s * 0.05, "#a07fd0"); }
        _ => oval(x, y, s, s, "gold")
    }
}

/* ---- The scene ---- */

// The sky, how far you see, and the light
fn air() {
    let a = content("scene " + this.scene).air;
    let dull = if this.ch == 6 { 0.0 } else { max(0.5 - (this.glow[this.scene] ?? []).len() * 0.2, 0.0) };
    sky(mix(a[0], "#8f94ac", dull), mix(a[1], "#c3c6d4", dull)); haze(mix(a[1], "#c3c6d4", dull), a[2], a[3]); sunlight(a[4], a[5], a[6], a[7]);
}
// Closer to whoever talks
fn aim() {
    let v = this.view_from(); let z = this.zoom * this.zoom * (3.0 - 2.0 * this.zoom);
    let to = [v[3], v[4], v[5]]; let from = [v[0], v[1], v[2]];
    if z > 0.0 && this.who != "" {
        for t in this.things() { if t.who == this.who {
            let mid = [(t.at[0] * 2.0 + this.x) / 3.0, t.at[1] * 0.75 - 0.9, t.at[2] * 0.7 + this.z * 0.3];
            for i in 0..3 { let near = mid[i] + (from[i] - to[i]) * 0.56; from[i] += (near - from[i]) * z; to[i] += (mid[i] - to[i]) * z; }
            break;
        } }
    }
    camera(from[0], from[1], from[2], to[0], to[1], to[2], v[6]);
}
fn colors() {
    let list = [];
    let done = this.glow[this.scene] ?? [];
    let n = done.len();
    let grown = this.fresh * this.fresh * (3.0 - 2.0 * this.fresh);
    for i in 0..n { list.push([done[i][0], done[i][1], if i == n - 1 { 1.0 + 5.4 * grown } else { 6.4 }]); }
    for t in this.things() { if t.who != () { list.push([t.at[0], t.at[2] - 0.2, 3.5]); } }
    list.push([this.x, this.z, 3.6]);
    if this.ch == 6 || this.is_done("spark") && this.ch == 4 { list = [[0, 0, 5.0 + 24.0 * grown]]; }
    color_in(list, #{ x: 0, z: -2, wide: 34, gray: "#dfe2ff" });
}
// 1 just after it was tapped, falling to 0
fn poke_of(id) { if this.poked == id { changed("poke", this.pokes) } else { 0.0 } }

fn draw_things() {
    let list = this.things();
    let busy = !this.talk.is_empty() && !this.soft;
    for t in list {
        let p = this.poke_of(t.id);
        if t.who != () {
            let who = content("people")[t.who];
            let speaks = busy && this.who == t.who && this.talk[min(this.said, this.talk.len() - 1)][0] == t.who;
            let size = t.size ?? [1.7, 1.7];
            let mood = if speaks && this.quiet < 0.35 { "surprised" } else if t.after != () && this.done.contains(t.after) { "joy" } else { t.mood ?? who.mood ?? "happy" };
            let up = abs(wave(if speaks { 9.0 } else { 1.6 }, t.at[0])) * if speaks { 0.16 } else { 0.03 };
            // (Hinge is the castle's gate: once open, he swings aside)
            let aside = if t.id == "hinge" { glide("hinge", if mood == "joy" || t.after != () && this.done.contains(t.after) { 1.0 } else { 0.0 }) } else { 0.0 };
            solid_goo(#{ name: "p " + t.id, x: t.at[0] - aside * 2.1, y: t.y + up + sin(p * 3.14) * 0.4, z: t.at[2], w: size[0], h: size[1], color: who.color, mood: mood, wears: who.wears ?? [], eyes: who.eyes ?? "round", turn: limit((this.x - t.at[0]) * 7.0, -30, 30) * (1.0 - aside) + aside * 42.0, marks: who.marks ?? "", mark: who.mark ?? "#ffffff", clear: 0.45 });
            continue;
        }
        if t.model == () { continue; }
        let after = t.after != () && this.done.contains(t.after);
        let name = "thing " + t.model + if after { " after" } else { "" };
        if model(name) { make_thing(t.model, after); end_model(); }
        let at = t.base ?? [t.at[0], 0.0, t.at[2]];
        solid_model(name, #{ x: at[0], y: at[1] + sin(p * 3.14) * 0.22, z: at[2], turn: (t.turn ?? 0.0) + sin(p * 12.0) * 7.0 * p, roll: sin(p * 14.0) * 4.0 * p, size: (t.scale ?? 1.0) * (1.0 + p * 0.06) });
    }
}
fn draw_you() {
    let wears = ["backpack"];
    if this.ch == 3 { if this.is_done("wear hat") { wears.push("top_hat"); } if this.is_done("wear moustache") { wears.push("moustache"); } if this.is_done("wear tie") { wears.push("bow_tie"); } }
    if this.ch == 4 && this.is_done("static") { wears.push("antennae"); }
    let speaks = !this.talk.is_empty() && this.talk[min(this.said, this.talk.len() - 1)][0] == "you";
    let still = abs(this.tx - this.x) + abs(this.tz - this.z) < 0.1;
    let mood = if this.ch == 6 { "joy" } else if this.is_done("static") && this.ch == 4 { "surprised" } else if speaks { "happy" } else { "" };
    solid_goo(#{ name: "you", x: this.x, y: (content("scene " + this.scene).floor ?? 0.0) + (if speaks { abs(wave(8.0, 0.0)) * 0.12 } else { 0.0 }) + sin(this.poke_of("you") * 3.14) * 0.6, z: this.z, size: 1.3, color: "hero", mood: mood, wears: wears, turn: if still { 0.0 } else { this.turn } });
}
// What moves or shines by itself in a scene
fn draw_extras() {
    switch this.scene {
        "gorge" => { if this.is_done("rest") { solid_ball(#{ x: 2.6, y: 0.5, z: -3.9, w: 1.7, h: 0.7, d: 1.1, color: "#a8c4f0" }); } }
        "light" => {
            if this.is_done("fit") { solid_ball(#{ x: 0.6, y: 3.5, z: -1.5, w: 0.5, h: 0.95, d: 0.5, color: if this.is_done("spark") { "#fff6c0" } else { "#ffcf5a" }, look: "glow" }); }
            if this.is_done("spark") { for k in [-1, 1] { let a = k * (118.0 + wave(0.5, 0.0) * 24.0); let to = a / 57.3; solid_can(#{ x: 0.6 + sin(to) * 7.0, y: 3.6, z: -1.5 + cos(to) * 7.0, w: 3.2, h: 14.0, top: 0.06, color: "#fff2a858", look: "glow", tilt: -90, turn: a }); } }
            if this.is_done("dials") { for i in 0..3 { solid_ball(#{ x: -0.25 + i * 0.85, y: 1.05, z: -0.2, size: 0.26, color: "#9fd86a", look: "glow" }); } }
        }
        "bedroom" => { if this.is_done("light") { solid_ball(#{ x: 1.75, y: 1.95, z: -1.0, size: 0.5, color: if this.is_done("glow") { "#ffe05a" } else { "#c9c4b0" }, look: if this.is_done("glow") { "glow" } else { "plain" } }); solid_can(#{ x: 1.75, y: 1.7, z: -1.0, w: 0.46, h: 0.12, color: "#ffffff" }); } }
        "gate" => { if this.is_done("post") && !this.is_done("hand over") { if model("thing box") { make_thing("box", false); end_model(); } solid_model("thing box", #{ x: 3.7, y: 0, z: 1.6, size: 0.9, turn: -14 }); } }
        "pier" => { let bob = wave(1.0, 0.0) * 0.06; if model("thing boat") { make_thing("boat", false); end_model(); } solid_model("thing boat", #{ x: 2.6, y: 0.25 + bob, z: -1.75, size: 0.9, roll: bob * 12.0 }); if this.is_done("oar") { solid_can(#{ x: 1.5, y: 1.3 + bob, z: -0.7, w: 0.12, h: 2.8, color: "#e0a05a", roll: 64 }); solid_ball(#{ x: 2.75, y: 1.9 + bob, z: -0.7, w: 0.7, h: 0.5, d: 0.16, color: "#f0b870", roll: -26 }); } }
        _ => {}
    }
}
// Letters on signs in the scene, as large as they'd be there
fn letters(words, x, y, z, size, color) { let at = on_screen(x, y, z); if at != () { text(words, at.x, at.y, size * 15.8 / at.far, color); } }
fn draw_letters() {
    switch this.scene {
        "office" => { letters("NOW SERVING", 0, 5.76, -3.95, 0.027, "#ffd98a"); letters("6", 0, 5.24, -3.95, 0.07, "#ff9f6a"); letters("EXIT", 3.2, 3.02, -4.3, 0.034, "#2b5a6a"); }
        "shelves" => { if this.is_done("address") { letters("4", -3.0, 2.8, -3.1, 0.075, "#ffe05a"); } }
        "attic" => letters("No. 1", 1.0, 1.25, -0.6, 0.032, "#8a4a20"),
        "square" => { if this.is_done("banner") { letters("THANK YOU", -1.0, 5.25, -4.2, 0.03, "#c97f5a"); } }
        "jars" => { letters(if this.is_done("sign") { "DO           DISTURB" } else { "DO NOT DISTURB" }, 2.6, 4.02, -3.95, 0.0195, "#8a2f4a"); }
        _ => {}
    }
}

/* ---- Buttons and boxes over it ---- */

fn draw_tools() {
    let c = content("scene " + this.scene);
    rect(0.02, 0.035, 0.425, 0.09, 0.045, "shade"); text(c.name, 0.2325, 0.081, fits(c.name, 0.38, 0.046), "light");
    for b in this.tool_spots() {
        let lit = b.id == "show" && this.show;
        rect(b.x, b.y, b.w, b.h, 0.038, if lit { "gold" } else { "shade" });
        let x = b.x + 0.06; let y = b.y + 0.055; let ink = if lit { "ink" } else { "light" };
        switch b.id {
            "hint" => { oval(x - 0.026, y - 0.038, 0.052, 0.052, "gold"); rect(x - 0.013, y + 0.013, 0.026, 0.024, 0.005, "light"); }
            "show" => { plain_oval(x - 0.042, y - 0.025, 0.084, 0.05, ink); plain_oval(x - 0.017, y - 0.017, 0.034, 0.034, if lit { "gold" } else { "#3f7fe0" }); plain_oval(x - 0.007, y - 0.007, 0.014, 0.014, if lit { "ink" } else { "#1d1538" }); }
            "map" => { tube([[x - 0.032, y + 0.03], [x + 0.012, y + 0.014], [x - 0.012, y - 0.008], [x + 0.03, y - 0.026]], 0.013, "path"); oval(x - 0.042, y + 0.018, 0.024, 0.024, "gold"); oval(x + 0.018, y - 0.04, 0.026, 0.026, "rose"); }
            _ => { rect(x - 0.036, y - 0.032, 0.072, 0.05, 0.016, ink); triangle(x - 0.024, y + 0.012, 0.022, 0.022, ink); for i in 0..2 { plain_rect(x - 0.024, y - 0.02 + i * 0.015, 0.048 - i * 0.014, 0.007, "#6d6286"); } }
        }
    }
}
fn draw_bag() {
    let high = view_height();
    rect(0.02, high - 0.195, 0.96, 0.18, 0.05, "shade");
    let list = this.bag_spots();
    if list.is_empty() { text(if demo() { "The bag is empty. For now." } else { "Your bag is empty. For now." }, 0.5, high - 0.105, 0.042, "#ffffffb0"); }
    let d = drag();
    for b in list {
        let id = b.id.sub_string(4);
        let on = this.held == id;
        let s = min(b.w * 0.86, 0.135) * grow("bag " + id);
        let x = glide("bag x " + id, b.x + b.w / 2.0) - s / 2.0; let y = b.y + b.h / 2.0 - s / 2.0 - if on { 0.012 } else { 0.0 };
        if on { rect(b.x, b.y, b.w, b.h, 0.035, "gold"); } else { rect(b.x, b.y, b.w, b.h, 0.035, "#ffffff24"); }
        if d != () && d.id == b.id { continue; }
        icon(id, x, y, s);
    }
    if d != () && d.id.starts_with("bag ") { for b in list { if b.id == d.id { lift(0.03); icon(d.id.sub_string(4), b.x + b.w / 2.0 - 0.09 + d.dx, b.y - 0.01 + d.dy, 0.18); lift(0.0); } } }
    if this.held != "" && d == () {
        let it = this.item_of(this.held);
        rect(0.03, high - 0.355, 0.94, 0.15, 0.045, "panel");
        text(capital(it.name), 0.5, high - 0.323, fits(it.name, 0.86, 0.036), "rose");
        text_box(it.look, 0.06, high - 0.302, 0.88, 0.09, 0.038, "ink");
    }
}
fn draw_names() {
    let on = this.show || this.keys;
    if !on { return; }
    let list = this.scene_spots();
    for b in list { let x = b.x + b.w / 2.0; let y = b.y + b.h / 2.0; let r = 0.055 + wave(3.0, 0.0) * 0.004; ring(x - r, y - r, r * 2.0, r * 2.0, 0.01, "#ffffff"); ring(x - r * 0.72, y - r * 0.72, r * 1.44, r * 1.44, 0.006, "gold"); }
    for b in list { let w = b.label.len() * 0.0172 + 0.036; let x = limit(b.x + b.w / 2.0, w / 2.0 + 0.006, 0.994 - w / 2.0); let y = min(b.y + b.h / 2.0 + 0.072, 1.36); rect(x - w / 2.0, y - 0.024, w, 0.048, 0.024, "shade"); text(b.label, x, y + 0.001, 0.0325, "light"); }
}

fn draw_line(l, y, h, more) {
    let who = if l[0] == "" { () } else { content("people")[l[0]] };
    let color = if who == () { "#6d6286" } else { who.color };
    rect(0.03, y, 0.94, h, 0.055, color); rect(0.042, y + 0.012, 0.916, h - 0.024, 0.045, "panel");
    if who != () { if demo() && l[0] == "you" { who.who = "Blue"; } let w = min(who.who.len() * 0.028 + 0.09, 0.6); let x = if l[0] == "you" { 0.07 } else { 0.93 - w }; rect(x, y - 0.044, w, 0.078, 0.037, mix(color, "#1d1538", 0.34)); text(who.who, x + w / 2.0, y - 0.004, 0.045, "light"); }
    text_box(l[1], 0.075, y + 0.04, 0.85, h - 0.075, 0.052, if who == () { "#5a4f86" } else { "ink" });
    if more { plain_oval(0.9, y + h - 0.05 + wave(4.0, 0.0) * 0.006, 0.032, 0.032, color); }
}
fn draw_said() {
    let y = this.box_top();
    if this.said >= this.talk.len() { return; }
    draw_line(this.talk[this.said], y, 0.37, true);
    if !this.soft && this.talk.len() > 1 { rect(0.77, y - 0.115, 0.2, 0.062, 0.031, "shade"); text("Skip", 0.87, y - 0.082, 0.038, "light"); }
}
fn draw_answers() {
    let list = this.answers(); let spots = this.answer_spots();
    let top = spots[0].y;
    let last = (); for l in this.log { if l[0] != "you" || last == () { last = l; } }
    draw_line(last, top - 0.27, 0.25, false);
    for i in 0..spots.len() {
        let b = spots[i]; let asked = this.asked.contains(this.node + "/" + list[i].i);
        rect(b.x, b.y, b.w, b.h, 0.04, if asked { mix("button", "#8a86a0", 0.6) } else { "button" });
        if asked { sign("check", b.x + 0.022, b.y + 0.03, 0.04, 0.04, "#ffffffc0"); }
        text(b.label, 0.5 + if asked { 0.02 } else { 0.0 }, b.y + b.h / 2.0 + 0.002, fits(b.label, b.w - 0.11, 0.047), "light");
    }
}

fn draw_frame(title, y, h) { let high = view_height(); rect(-1.6, -1.0, 4.2, high + 2.0, 0.0, "#1d153890"); rect(0.04, y, 0.92, h, 0.07, "#8f78c4"); rect(0.055, y + 0.015, 0.89, h - 0.03, 0.058, "panel"); text(title, 0.5, y + 0.09, fits(title, 0.8, 0.066), "ink"); }
fn draw_close(words) { for b in this.sheet_spots() { if b.id == "close" { draw_button(b, words); } } }
fn draw_sheet() {
    let high = view_height();
    let spots = this.sheet_spots();
    switch this.sheet {
        "hint" => {
            let s = this.next_step();
            if s == () { draw_frame("Need a hand?", 0.12, 1.29); text_box("You've done everything. You can still poke things, though. They'd miss it.", 0.12, 0.5, 0.76, 0.3, 0.055, "ink"); this.draw_close("Thanks"); return; }
            let n = this.deep[s.id] ?? 0; let hints = this.told_of(s.id).hint;
            draw_frame("Need a hand?", 0.12, 1.29);
            rect(0.09, 0.27, 0.82, 0.13, 0.04, "#8f78c430"); text("What you're here for", 0.5, 0.3, 0.032, "soft"); text_box(content("chapters")[this.ch - 1].goal, 0.11, 0.315, 0.78, 0.08, 0.042, "ink");
            for i in 0..3 {
                let y = 0.425 + i * 0.232;
                rect(0.09, y, 0.82, 0.217, 0.04, if i <= n { ["#fff0c0", "#ffe0b8", "#d8f2d0"][i] } else { "#00000012" });
                text_left(["A nudge", "A clue", "The answer"][i], 0.125, y + 0.034, 0.034, if i <= n { "#8a5a20" } else { "#8a86a0" });
                if i <= n { text_box(hints[i], 0.12, y + 0.055, 0.76, 0.15, 0.041, "ink"); } else { sign("shield", 0.465, y + 0.075, 0.07, 0.08, "#00000020"); }
            }
            for b in spots { if b.id == "more" { draw_button(b, if n == 0 { "I'd like a clue" } else { "Just tell me" }, "rose", true); } }
            this.draw_close("Thanks");
        }
        "map" => {
            let c = content("chapters")[this.ch - 1];
            draw_frame(c.name, 0.12, 1.29); text("Where to?", 0.5, 0.31, 0.042, "soft"); let n = 0;
            for b in spots { if b.id == "close" { continue; } let id = b.id.sub_string(3); let here = id == this.scene;
                rect(b.x, b.y, b.w, b.h, 0.05, if here { "gold" } else { "button" });
                text_left(b.label, b.x + 0.05, b.y + 0.056, fits(b.label, 0.68, 0.05), if here { "ink" } else { "light" });
                let all = 0; let got = 0; for t in content("scene " + id).things { if t.who == () && t.to == () { all += 1; if this.heard[id + "/" + t.id] != () { got += 1; } } }
                text_left(if here { "You're here. " } else { "" } + "Poked " + got + " of " + all, b.x + 0.05, b.y + 0.111, 0.032, if here { "ink" } else { "#ffffffd0" }); n += 1; }
            this.draw_close("Close");
        }
        "log" => {
            draw_frame("What was said", 0.12, 1.29);
            let n = this.log.len(); let end = n - this.page * 5; let from = max(end - 5, 0);
            for i in from..end { let l = this.log[i]; let y = 0.25 + (i - from) * 0.2; let who = if l[0] == "" { "" } else { content("people")[l[0]].who };
                rect(0.08, y, 0.84, 0.188, 0.035, if l[0] == "" { "#00000010" } else { fade(content("people")[l[0]].color, 0.22) });
                if who != "" { text_left(who, 0.11, y + 0.03, 0.034, mix(content("people")[l[0]].color, "#1d1538", 0.5)); }
                text_box(l[1], 0.11, y + if who == "" { 0.02 } else { 0.046 }, 0.78, if who == "" { 0.15 } else { 0.132 }, 0.037, "ink"); }
            for b in spots { if b.id == "older" { draw_button(b, "Older"); } if b.id == "newer" { draw_button(b, "Newer"); } }
            this.draw_close("Close");
        }
        "arms" => {
            draw_frame("The signpost", 0.12, 1.29); text_box("The arms have been put back all wrong. Tap one to turn it.", 0.1, 0.25, 0.8, 0.12, 0.042, "soft");
            for i in 0..3 { let b = spots[i]; let k = this.arms[i];
                rect(b.x + b.w - 0.075, b.y + 0.03, 0.13, 0.13, 0.02, ["#3f9fd0", "#e0683f", "#5fae4a"][i], 45); rect(b.x, b.y, b.w, b.h, 0.05, ["#3f9fd0", "#e0683f", "#5fae4a"][i]); 
                text_left(["Echo Hollow", "Bandstand", "Gorge"][i], b.x + 0.04, b.y + 0.062, 0.05, "light"); text_left(["the windy path", "the mushroom path", "the pebbly path"][k], b.x + 0.04, b.y + 0.127, 0.038, "light");
                way_sign(k, b.x + b.w - 0.2, b.y + 0.025, 0.14); }
            text_box(this.says, 0.1, 1.15, 0.8, 0.12, 0.042, "soft");
            this.draw_close("Close");
        }
        "dials" => {
            draw_frame("The lamp works", 0.12, 1.29); text_box(if this.panel_done("dials") { "It's all lined up." } else { "Three dials, and a picture for each. Tap one to turn it." }, 0.1, 0.25, 0.8, 0.12, 0.042, "soft");
            for i in 0..3 { let b = spots[i]; let k = this.dials[i];
                rect(b.x, b.y, b.w, b.h, 0.05, "#6f6fc0"); text(["Mirror", "Lens", "Handle"][i], b.x + b.w / 2.0, b.y + 0.05, 0.046, "light");
                oval(b.x + 0.02, b.y + 0.1, 0.21, 0.21, "gold"); oval(b.x + 0.035, b.y + 0.115, 0.18, 0.18, "#2f2f6a"); let p = 1.0 - changed("dial " + i, k) * 0.3; sign(["sun", "moon", "star"][k], b.x + 0.125 - 0.065 * p, b.y + 0.205 - 0.065 * p, 0.13 * p, 0.13 * p, ["#ffb020", "#cfe0ff", "#ffe05a"][k]);
                text(["sun", "moon", "star"][k], b.x + b.w / 2.0, b.y + 0.365, 0.04, "light"); }
            text_box(this.says, 0.1, 1.0, 0.8, 0.18, 0.046, "ink");
            this.draw_close("Close");
        }
        "tune" => {
            draw_frame("The mushroom band", 0.12, 1.29);
            // What's known of the night song so far
            text("The night song, by how many spots", 0.5, 0.275, 0.037, "soft");
            for i in 0..6 { let known = i < 3 && this.is_done("mail") || i > 2 && this.is_done("echo"); rect(0.105 + i * 0.135, 0.31, 0.115, 0.115, 0.03, if known { "#fff0c0" } else { "#00000012" }); text(if known { "" + [2, 4, 5, 3, 2, 1][i] } else { "?" }, 0.1625 + i * 0.135, 0.369, 0.07, if known { "#c0406a" } else { "#8a86a0" }); }
            for i in 0..5 { let p = shroom_place(i); let n = i + 1; let hop = if this.played == n { changed("note", this.pokes) } else { 0.0 }; let y = p[1] - hop * 0.03; let w = 0.165 * (1.0 + hop * 0.12);
                rect(p[0] - 0.032, y, 0.064, 0.13, 0.024, "#f0e2cc"); pool(p[0] - w / 2.0, y - 0.09, w, 0.13, 0.062, ["#ff6f6a", "#ff9f3c", "#e8b820", "#4fb0e0", "#a878ec"][i]);
                for k in 0..n { let q = [[[0, 0]], [[-1, 0], [1, 0]], [[-1, 0.6], [1, 0.6], [0, -0.8]], [[-1, -0.7], [1, -0.7], [-1, 0.8], [1, 0.8]], [[-1.2, -0.8], [1.2, -0.8], [-1.2, 0.8], [1.2, 0.8], [0, 0]]][i][k]; plain_oval(p[0] + q[0] * 0.03 - 0.0125, y - 0.025 + q[1] * 0.026 - 0.0125, 0.025, 0.025, "#ffffff"); }
                if n == 3 && !this.is_done("dry") { for k in 0..2 { sign("drop", p[0] - 0.03 + k * 0.035, y - 0.15 + k * 0.02, 0.028, 0.034, "#58b8f0"); } } }
            text(if demo() { "The way it went" } else { "You played" }, 0.5, 1.045, 0.035, "soft");
            for i in 0..6 { oval(0.13 + i * 0.128, 1.075, 0.1, 0.1, if i < this.notes.len() { "button" } else { "#d5d0e2" }); if i < this.notes.len() { text("" + this.notes[i], 0.18 + i * 0.128, 1.126, 0.058, "light"); } }
            if this.says != "" { text_box(this.says, 0.1, 1.185, 0.8, 0.07, 0.04, "ink"); }
            this.draw_close("Close");
        }
        _ => {}
    }
}
fn way_sign(k, x, y, s) {
    rect(x, y, s, s, s * 0.25, "#ffffffd8");
    switch k {
        0 => { for i in 0..3 { let a = y + s * (0.3 + i * 0.2); tube([[x + s * 0.15, a], [x + s * 0.4, a - s * 0.06], [x + s * 0.62, a + s * 0.05], [x + s * (0.85 - (i % 2) * 0.12), a - s * 0.02]], s * 0.08, "#58a8e0"); } }
        1 => { rect(x + s * 0.4, y + s * 0.45, s * 0.2, s * 0.42, s * 0.06, "#e8d8bc"); pool(x + s * 0.17, y + s * 0.17, s * 0.66, s * 0.42, s * 0.2, "#e8584f"); for i in 0..2 { plain_oval(x + s * (0.3 + i * 0.24), y + s * 0.28, s * 0.14, s * 0.14, "#ffffff"); } }
        _ => { for p in [[0.14, 0.5, 0.34], [0.48, 0.52, 0.38], [0.32, 0.2, 0.34]] { oval(x + s * p[0], y + s * p[1], s * p[2], s * p[2] * 0.85, "#a9afc6"); } }
    }
}
fn draw_the_card() {
    if this.card == "end" {
        let n = 0; for key in this.heard.keys() { if key.contains("/") { n += 1; } }
        draw_frame("The End", 0.34, 0.9);
        goo(#{ name: "card goo", x: 0.36, y: 0.5, size: 0.28, color: "hero", mood: "joy" });
        text("Found, by nearly everybody", 0.5, 0.86, 0.05, "rose");
        text_box((if demo() { "Poked " } else { "You poked " }) + counted(n, "thing") + " on the way. They all enjoyed it, except the goose.", 0.12, 0.89, 0.76, 0.14, 0.042, "ink");
        draw_button(#{ x: 0.16, y: 1.05, w: 0.68, h: 0.14 }, "Stay a bit"); return;
    }
    let c = content("chapters")[this.ch - 1];
    draw_frame(c.name, 0.42, 0.83);
    text(if this.ch == 6 { "The last chapter" } else { "Chapter " + this.ch }, 0.5, 0.6, 0.045, "rose");
    goo(#{ name: "card goo", x: 0.39, y: 0.64, size: 0.22, color: "hero", mood: "happy" });
    text_box(c.goal, 0.12, 0.9, 0.76, 0.12, 0.048, "ink");
    draw_button(#{ x: 0.16, y: 1.05, w: 0.68, h: 0.14 }, if this.ch == 1 { "Wake up" } else { "Go on" });
}

fn draw() {
    this.air(); this.aim(); this.colors();
    let name = "scene " + this.scene;
    if model(name) { make_scene(this.scene); end_model(); }
    solid_model(name, #{});
    this.draw_things(); this.draw_extras(); this.draw_you();
    this.draw_letters();
    if this.card != "" { this.draw_the_card(); return; }
    if this.sheet != "" { this.draw_sheet(); return; }
    if !this.talk.is_empty() && !this.soft { this.draw_said(); return; }
    if this.choosing() { this.draw_answers(); return; }
    if this.zoom == 0.0 { this.draw_names(); }
    this.draw_tools();
    if this.soft && !this.talk.is_empty() { this.draw_said(); return; }
    this.draw_bag();
    if this.ch == 1 && this.done.is_empty() && this.held == "" { hint(if this.pokes < 2 { "Tap anything" } else if this.pokes < 6 { "Go on. Tap it again." } else { "Stuck? Tap the light bulb." }, 1.33); }
}
