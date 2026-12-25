// What Changed?: a room full of things, a blink, and something is different.
// A room in `content` is [name, how many things, seconds to look, changes at once, kinds of change]. The kinds are gone, new,
// other (swapped for something else), move, and state (open or shut, up or down). `things` has every thing: where it can be
// (small, big, or wall), its name, and what to say when it changes to its first and its second state, if it has two.
// A room has five rows of three places: the wall, the shelf, the floor behind, the table, and the floor in front.

fn theme() { #{ button: "#e2673c", panel: "#fffaf4", path: "#ffe2b0", closed: "#8f82ae", good: "#24965a", shade: "#21163adc" } }
fn journey() {
    let names = []; for p in 0..3 { for r in content("rooms" + p) { names.push(r[0]); } }
    #{ pages: ["The Sitting Room", "The Kitchen", "Borrow's Attic"], each: 10, names: names, wild: "New Room" }
}
fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, tries: 0, luck: 1,
        time: 0.0, phase: "look", wait: 0.0, plan: #{}, round: 0, things: [], before: [], changes: [], found: [], misses: 0, last: [], places: [],
        wrong: -1, wrong_time: 0.0, says: "", hinted: false
    };
    game.trek_play(1);
    game.tell("start");
    game
}

/* ---- Rooms ---- */

fn words_of(text) { let all = []; for w in text.split(" ") { if w != "" { all.push(w); } } all }
fn make(plan) {
    let kinds = ["new"]; for k in ["gone", "other", "move", "state"] { if plan[k] { kinds.push(k); } }
    #{ name: "New Room", room: parse_int(plan.room), things: plan.things - if plan.two { 1 } else { 0 }, seconds: plan.seconds + if plan.two { 1.5 } else { 0.0 }, many: if plan.two { 2 } else { 1 }, kinds: kinds }
}
fn begin(n) {
    let plan = if n == 0 { make_level(10, today()) } else if n > trek_last() { make_level(n - trek_last()) } else { let r = content("rooms" + (n - 1) / 10)[(n - 1) % 10]; #{ name: r[0], room: (n - 1) / 10, things: r[1], seconds: r[2], many: r[3], kinds: words_of(r[4]) } };
    plan.rounds = if n > 0 && n < 4 { 3 } else { 4 };
    this.tries += 1;
    this.luck = if n == 0 { (today() * 7919 + 53) % 2000000011 } else { (n * 104729 + this.tries * 15485863 + 19) % 2000000011 };
    this.plan = plan;
    this.round = 0; this.misses = 0; this.last = []; this.found = []; this.changes = []; this.says = ""; this.wrong = -1; this.hinted = false;
    this.places = look_for();
    this.before = [];
    this.furnish();
    this.before = this.things;
    if n > 10 && n <= 30 && n % 10 == 1 { this.tell("land" + (n - 1) / 10); }
    this.phase = "look"; this.wait = -0.7;
}
fn sort_of(place) { ["wall", "small", "big", "small", "big"][place / 3] }
fn sort_of_thing(name) { content("things")[name][0] }
fn has_states(name) { content("things")[name].len() > 2 }
// Things that can go in a place, but for those in the room, or in it before the blink (so one that's gone never seems to have moved)
fn fits_in(place) {
    let sort = sort_of(place); let all = [];
    let known = content("things");
    for name in known.keys() { if known[name][0] == sort && this.where_is(name) < 0 && !this.was_here(name) { all.push(name); } }
    all
}
fn where_is(name) { for i in 0..this.things.len() { if this.things[i] != () && this.things[i][0] == name { return i; } } -1 }
fn was_here(name) { for t in this.before { if t != () && t[0] == name { return true; } } false }
fn furnish() {
    this.things = []; for i in 0..15 { this.things.push(()); }
    let left = this.plan.things;
    // (A thing in every row first, so no row looks bare)
    let order = [];
    for row in 0..5 { order.push(row * 3 + this.dice(3)); }
    while order.len() < 15 { let p = this.dice(15); if !order.contains(p) { order.push(p); } }
    for p in order {
        if left == 0 { break; }
        let all = this.fits_in(p);
        if all.len() == 0 { continue; }
        let name = all[this.dice(all.len())];
        this.things[p] = [name, if has_states(name) { this.dice(2) } else { 0 }];
        left -= 1;
    }
}

/* ---- Changes ---- */

// One change of a kind, as #{ kind, at: the places where it can be seen, name, say }, made in this.things, or ()
fn change(kind, taken) {
    let full = []; let empty = [];
    for i in 0..15 { if taken.contains(i) { continue; } if this.things[i] == () { empty.push(i); } else { full.push(i); } }
    switch kind {
        "gone" => {
            if full.len() < this.plan.things - 1 { return (); }
            let p = full[this.dice(full.len())]; let name = this.things[p][0];
            this.things[p] = ();
            #{ kind: kind, at: [p], say: content("things")[name][1] + if many(name) { " are gone." } else { " is gone." } }
        }
        "new" => {
            if full.len() > this.plan.things + 1 || empty.len() == 0 { return (); }
            let p = empty[this.dice(empty.len())]; let all = this.fits_in(p);
            if all.len() == 0 { return (); }
            let name = all[this.dice(all.len())];
            this.things[p] = [name, if has_states(name) { this.dice(2) } else { 0 }];
            #{ kind: kind, at: [p], say: content("things")[name][1] + if many(name) { " are new." } else { " is new." } }
        }
        "other" => {
            let p = full[this.dice(full.len())]; let all = this.fits_in(p);
            if all.len() == 0 { return (); }
            let old = this.things[p][0]; let name = all[this.dice(all.len())];
            this.things[p] = [name, if has_states(name) { this.dice(2) } else { 0 }];
            #{ kind: kind, at: [p], say: content("things")[old][1] + " became " + lower(content("things")[name][1]) + "." }
        }
        "state" => {
            let some = []; for p in full { if has_states(this.things[p][0]) { some.push(p); } }
            if some.len() == 0 { return (); }
            let p = some[this.dice(some.len())]; let to = 1 - this.things[p][1];
            this.things[p][1] = to;
            let words = content("things")[this.things[p][0]];
            #{ kind: kind, at: [p], say: words[1] + " " + words[2 + to] + "." }
        }
        _ => {
            if full.len() == 0 { return (); }
            let p = full[this.dice(full.len())]; let to = [];
            for e in empty { if sort_of(e) == sort_of(p) { to.push(e); } }
            if to.len() == 0 { return (); }
            let q = to[this.dice(to.len())];
            let name = this.things[p][0];
            this.things[q] = this.things[p]; this.things[p] = ();
            #{ kind: "move", at: [p, q], say: content("things")[name][1] + " moved." }
        }
    }
}
fn many(name) { name == "cups" || name == "boxes" }
fn lower(words) { words.sub_string(0, 1).to_lower() + words.sub_string(1) }
fn change_things() {
    this.before = this.things;
    this.changes = []; this.found = [];
    let kinds = this.plan.kinds;
    // (Never the same place twice running)
    let taken = this.last;
    let tried = 0;
    while this.changes.len() < this.plan.many && tried < 60 {
        tried += 1;
        let c = this.change(if tried > 40 { "other" } else { kinds[this.dice(kinds.len())] }, taken);
        if c != () { this.changes.push(c); this.found.push(false); taken.append(c.at); }
    }
    this.last = []; for c in this.changes { this.last.append(c.at); }
}

/* ---- Time ---- */

fn shut_time() { 0.32 }
fn look_time() { if this.round == 0 { this.plan.seconds * 1.0 } else { this.plan.seconds * 0.55 } }
fn on_frame(seconds) {
    let seconds = min(seconds, 0.05);
    this.time += seconds;
    if this.talk_frame(seconds) { return true; }
    if this.on_map() { return true; }
    this.wait += seconds;
    this.wrong_time = max(this.wrong_time - seconds, 0.0);
    switch this.phase {
        "look" => { if this.wait > this.look_time() { this.blink(); } }
        // Eyes shut, the room changes, and eyes open
        "blink" => { if this.wait > shut_time() * 2.0 { if this.changes.len() == 0 { this.change_things(); } this.phase = "find"; this.wait = -shut_time(); sound("open"); } }
        // Eyes shut, the room as it was, and eyes shut again
        "back" => { if this.wait > 3.0 { this.phase = "find"; this.wait = -shut_time(); } }
        "right" => {
            if this.wait > 1.9 {
                if this.found.contains(false) { this.phase = "find"; this.wait = 0.0; return true; }
                this.round += 1; this.hinted = false;
                if this.round < this.plan.rounds { this.phase = "look"; this.wait = 0.0; this.before = this.things; this.changes = []; return true; }
                this.phase = "won"; this.wait = 0.0;
                sound("won"); fireworks(["star", "borrow", "hero", "star"], 0.45);
                if this.trek.level == trek_last() { this.tell("end"); }
            }
        }
        _ => {}
    }
    true
}
// Three stars for no slips, and two for up to three
fn stars_now() { if this.misses == 0 { 3 } else if this.misses < 4 { 2 } else { 1 } }
fn blink() { this.phase = "blink"; this.wait = 0.0; this.changes = []; sound("blink"); }
// How far shut the eyes are, from 0 to 1
fn shut_now() {
    if this.talking() { return 0.0; }
    let t = this.wait; let s = shut_time();
    switch this.phase {
        "look" => if this.round == 0 && t < 0.0 { limit(-t / 0.5, 0.0, 1.0) } else { 0.0 },
        "blink" => limit(t / s, 0.0, 1.0),
        "find" => limit(-t / s, 0.0, 1.0),
        "back" => if t < s { t / s } else if t < s * 2.0 { 2.0 - t / s } else { limit((t - 3.0 + s) / s, 0.0, 1.0) },
        _ => 0.0
    }
}

/* ---- Pressing ---- */

fn choose(place) {
    if this.phase != "find" { return false; }
    for i in 0..this.changes.len() {
        if !this.found[i] && this.changes[i].at.contains(place) {
            this.found[i] = true; this.says = this.changes[i].say; this.phase = "right"; this.wait = 0.0; this.wrong = -1;
            // (Kept at once, so leaving before the end card doesn't lose it)
            if !this.found.contains(false) && this.round + 1 >= this.plan.rounds { this.trek_won(this.stars_now()); }
            sound("right");
            return true;
        }
        if this.found[i] && this.changes[i].at.contains(place) { return false; }
    }
    this.misses += 1; this.wrong = place; this.wrong_time = 1.0;
    // (From the second wrong one on, the row it's in glows)
    if this.misses > 1 { this.hinted = true; }
    sound("wrong");
    true
}
fn look_back() { this.misses += 1; this.phase = "back"; this.wait = 0.0; this.wrong = -1; sound("blink"); }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.phase == "won" { return this.trek_end_spots(); }
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }];
    if this.phase == "look" { all.push(#{ id: "blink", x: 0.3, y: view_height() - 0.145, w: 0.4, h: 0.115, label: "Blink" }); }
    if this.phase == "find" {
        all.push(#{ id: "back", x: 0.85, y: 0.03, w: 0.12, h: 0.12, label: "See the room as it was" });
        for i in 0..15 { let b = this.places[i]; all.push(#{ id: "place" + i, x: b[0], y: b[1], w: b[2], h: b[3], label: place_name(i) + ": " + if this.things[i] == () { "nothing" } else { lower(content("things")[this.things[i][0]][1]) } }); }
    }
    all
}
fn place_name(i) { ["Wall", "Shelf", "Back of the room", "Table", "Front of the room"][i / 3] + ", " + ["left", "middle", "right"][i % 3] }
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if !this.on_map() {
        if id == "blink" { if this.phase != "look" { return false; } this.blink(); return "keep"; }
        if id == "back" { this.look_back(); return "keep"; }
        if id.starts_with("place") { return if this.choose(parse_int(id.sub_string(5))) { "keep" } else { false }; }
    }
    this.trek_spot(id)
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if key == "m" || key == "Escape" { if this.on_map() { return this.trek_play(this.trek.level); } this.open_trek(); return "keep"; }
    if this.on_map() { return false; }
    if key == " " && this.phase == "look" { this.blink(); return "keep"; }
    if key == "h" && this.phase == "find" { this.look_back(); return "keep"; }
    false
}
fn status() { "" }
fn finished() { false }
fn share() {
    if this.trek.level == 0 && this.phase == "won" { return "Today's What Changed?: " + this.stars_now() + " of 3 stars."; }
    if this.trek.reached < 2 { return ""; }
    let got = 0; for s in this.trek.stars { got += s; }
    "I put " + counted(min(this.trek.reached - 1, 30), "room") + " right and won " + counted(got, "star") + "."
}

/* ---- Drawing ---- */

fn see() { camera_flat(0, 7.75, 12.0, 0, 1.95, 0, 8.4); }
// Where a place is in the scene
fn spot_of(i) {
    let x = (i % 3 - 1) * 2.55;
    switch i / 3 { 0 => [x, 5.55, -2.9], 1 => [x, 3.22, -2.45], 2 => [x, 0.0, -1.5], 3 => [x * 0.93, 1.12, 4.3], _ => [x, 0.0, 7.7] }
}
// Its box on the screen, worked out once
fn look_for() {
    see();
    let all = [];
    for i in 0..15 {
        let p = spot_of(i);
        let row = i / 3;
        let low = on_screen(p[0], p[1] - if row == 0 { 1.0 } else { 0.25 }, p[2]); let top = on_screen(p[0], p[1] + [1.0, 1.45, 2.0, 1.45, 1.85][row], p[2]);
        let w = if row == 3 { 0.28 } else { 0.294 };
        all.push([low.x - w / 2.0, top.y, w, low.y - top.y]);
    }
    all
}

// Makes a thing around 0, 0, 0, standing at 0 (or hanging around 0, on the wall)
fn make_thing(name, s) {
    switch name {
        "books" => { for i in 0..if s == 0 { 2 } else { 6 } { solid_block(#{ x: sin(i * 2.3) * 0.08, y: 0.1 + i * 0.2, z: 0, w: 1.15 - (i % 3) * 0.08, h: 0.17, d: 0.75, turn: sin(i * 1.7) * 14, round: 0.03, color: ["#e2574c", "#3f8fd2", "#ffc64a", "#5bb36a", "#9b6ad8", "#f08a3c"][i] }); solid_block(#{ x: sin(i * 2.3) * 0.08 + 0.03, y: 0.1 + i * 0.2, z: 0.02, w: 1.1 - (i % 3) * 0.08, h: 0.11, d: 0.75, turn: sin(i * 1.7) * 14, color: "#fff6e2" }); } }
        "vase" => {
            solid_can(#{ y: 0.12, w: 0.5, h: 0.24, top: 1.35, round: 0.04, color: "#3fa7c9" }); solid_ball(#{ y: 0.42, w: 0.8, h: 0.66, d: 0.8, color: "#3fa7c9" }); solid_can(#{ y: 0.76, w: 0.36, h: 0.22, top: 1.3, round: 0.04, color: "#3fa7c9" }); solid_can(#{ y: 0.43, w: 0.82, h: 0.1, round: 0.04, color: "#fff3d6" });
            if s == 1 { for i in 0..5 { let a = i * 1.257; let x = sin(a) * 0.36; let y = 1.25 + (i % 2) * 0.22; solid_stalk(#{ x: x * 0.2, y: 0.75, z: 0.0, w: 0.07, h: y - 0.75, lean_x: x * 0.8, color: "#4fa24f" }); for k in 0..5 { let b = k * 1.257; solid_ball(#{ x: x + sin(b) * 0.13, y: y + cos(b) * 0.13, z: 0.05, size: 0.18, color: ["#ff6f9f", "#ffd34d", "#ffffff"][i % 3] }); } solid_ball(#{ x: x, y: y, z: 0.12, size: 0.15, color: "#f28a2e" }); } }
        }
        "cake" => {
            solid_can(#{ y: 0.05, w: 1.35, h: 0.08, round: 0.03, color: "#f4f0ff" });
            if s == 0 { solid_can(#{ y: 0.35, w: 1.1, h: 0.52, round: 0.08, color: "#c97a4a" }); solid_can(#{ y: 0.62, w: 1.16, h: 0.16, round: 0.07, color: "#ffb3cf" }); solid_can(#{ y: 0.85, w: 0.7, h: 0.36, round: 0.07, color: "#c97a4a" }); solid_can(#{ y: 1.04, w: 0.76, h: 0.13, round: 0.06, color: "#ffb3cf" }); for i in 0..3 { solid_can(#{ x: (i - 1) * 0.2, y: 1.2, w: 0.06, h: 0.24, color: "#58b8f0" }); solid_ball(#{ x: (i - 1) * 0.2, y: 1.38, w: 0.09, h: 0.14, color: "#ffd34d", look: "glow" }); } for i in 0..9 { let a = i * 0.698; solid_ball(#{ x: sin(a) * 0.53, y: 0.72, z: cos(a) * 0.53, size: 0.15, color: "#e2394c" }); } }
            else { solid_block(#{ x: 0.2, y: 0.25, z: 0, w: 0.62, h: 0.34, d: 0.36, turn: 20, round: 0.03, color: "#c97a4a" }); solid_block(#{ x: 0.2, y: 0.46, z: 0, w: 0.66, h: 0.12, d: 0.4, turn: 20, round: 0.05, color: "#ffb3cf" }); for i in 0..5 { solid_ball(#{ x: -0.35 + sin(i * 2.1) * 0.16, y: 0.11, z: cos(i * 2.1) * 0.22, size: 0.08, color: "#c97a4a" }); } }
        }
        "gift" => {
            solid_block(#{ y: 0.42, w: 0.98, h: 0.8, d: 0.86, round: 0.05, color: "#8b5fe0" }); solid_block(#{ y: 0.42, w: 0.2, h: 0.82, d: 0.88, color: "#ffd34d" });
            if s == 0 { solid_block(#{ y: 0.86, w: 1.08, h: 0.2, d: 0.96, round: 0.05, color: "#a47cf0" }); solid_block(#{ y: 0.87, w: 0.21, h: 0.21, d: 0.98, color: "#ffd34d" }); for k in [-1, 1] { solid_ball(#{ x: k * 0.2, y: 1.08, w: 0.4, h: 0.24, d: 0.2, roll: k * 28, color: "#ffd34d" }); } solid_ball(#{ y: 1.03, size: 0.18, color: "#f2b52e" }); }
            else { solid_block(#{ x: 0.72, y: 0.42, z: 0.1, w: 1.0, h: 0.18, d: 0.9, roll: 68, round: 0.05, color: "#a47cf0" }); solid_star(#{ x: -0.05, y: 1.2, w: 0.7, h: 0.7, d: 0.2, color: "#ffd34d", look: "glow" }); for i in 0..5 { solid_ball(#{ x: sin(i * 1.3) * 0.36, y: 0.88, z: cos(i * 1.3) * 0.25, size: 0.2, color: ["#ff8fb0", "#7fe0ff", "#a5f08a"][i % 3] }); } }
        }
        "cactus" => {
            solid_can(#{ y: 0.22, w: 0.6, h: 0.42, top: 1.25, round: 0.04, color: "#e2673c" }); solid_can(#{ y: 0.43, w: 0.82, h: 0.12, round: 0.04, color: "#f0834f" });
            solid_ball(#{ y: 0.85, w: 0.52, h: 1.0, d: 0.52, color: "#4fae5e" }); for i in 0..6 { solid_ball(#{ x: sin(i * 1.05) * 0.2, y: 0.9, z: cos(i * 1.05) * 0.2, w: 0.09, h: 0.8, d: 0.09, color: "#7ccf7e" }); }
            if s == 1 { for k in [-1, 1] { solid_can(#{ x: k * 0.38, y: 0.86, w: 0.24, h: 0.36, roll: 90, round: 0.1, color: "#4fae5e" }); solid_ball(#{ x: k * 0.56, y: 1.06 + k * 0.06, w: 0.26, h: 0.6, d: 0.26, color: "#4fae5e" }); } for i in 0..6 { solid_ball(#{ x: sin(i * 1.05) * 0.16, y: 1.4, z: cos(i * 1.05) * 0.16, size: 0.2, color: "#ff6f9f" }); } solid_ball(#{ y: 1.45, size: 0.18, color: "#ffd34d" }); }
        }
        "boat" => {
            solid_ball(#{ y: 0.24, w: 1.35, h: 0.52, d: 0.56, color: "#d9473e" }); solid_block(#{ y: 0.42, w: 1.3, h: 0.14, d: 0.5, round: 0.06, color: "#fff3d6" }); solid_can(#{ x: -0.05, y: if s == 1 { 0.95 } else { 0.62 }, w: 0.08, h: if s == 1 { 1.05 } else { 0.4 }, color: "#8a6bc4" });
            if s == 1 { for i in 0..6 { let w = 0.62 * (1.0 - i / 6.5); solid_block(#{ x: 0.02 + w / 2.0, y: 0.6 + i * 0.145, w: w, h: 0.15, d: 0.05, color: if i % 2 == 0 { "#ffffff" } else { "#8fd0ff" } }); solid_block(#{ x: -0.12 - w * 0.33, y: 0.6 + i * 0.13, w: w * 0.66, h: 0.135, d: 0.05, color: if i % 2 == 0 { "#ffffff" } else { "#8fd0ff" } }); } solid_block(#{ x: 0.1, y: 1.5, w: 0.3, h: 0.16, d: 0.04, color: "#ffd34d" }); }
        }
        "robot" => {
            solid_block(#{ y: 0.52, w: 0.62, h: 0.56, d: 0.42, round: 0.08, color: "#7fb4c9" }); solid_block(#{ y: 1.04, w: 0.7, h: 0.44, d: 0.44, round: 0.1, color: "#a8d3e0" }); for k in [-1, 1] { solid_can(#{ x: k * 0.17, y: 1.07, z: 0.22, w: 0.17, h: 0.06, tilt: 90, color: "#fff2a8", look: "glow" }); solid_block(#{ x: k * 0.17, y: 0.13, w: 0.2, h: 0.26, d: 0.32, round: 0.05, color: "#51798c" }); solid_block(#{ x: k * if s == 1 { 0.52 } else { 0.42 }, y: if s == 1 { 0.98 } else { 0.42 }, w: 0.15, h: 0.62, d: 0.18, roll: k * if s == 1 { 32 } else { 6 }, round: 0.06, color: "#51798c" }); solid_ball(#{ x: k * if s == 1 { 0.7 } else { 0.47 }, y: if s == 1 { 1.3 } else { 0.12 }, size: 0.22, color: "#e2574c" }); }
            solid_can(#{ y: 1.36, w: 0.05, h: 0.22, color: "#51798c" }); solid_ball(#{ y: 1.48, size: 0.14, color: "#e2574c" }); solid_block(#{ y: 0.55, z: 0.22, w: 0.32, h: 0.2, d: 0.04, round: 0.02, color: "#ffd34d" });
        }
        "cups" => { for i in 0..if s == 0 { 1 } else { 4 } { let y = i * 0.31; let c = ["#e8538a", "#ffb93d", "#4fb8a8", "#5a8de8"][i]; let x = sin(i * 2.2) * 0.07; solid_can(#{ x: x, y: y + 0.17, w: 0.52, h: 0.32, top: 1.3, round: 0.04, color: c }); solid_can(#{ x: x, y: y + 0.32, w: 0.6, h: 0.03, color: "#fff6e6" }); solid_can(#{ x: x + if i % 2 == 0 { 0.4 } else { -0.4 }, y: y + 0.19, w: 0.24, h: 0.08, tilt: 90, round: 0.03, color: c }); } if s == 0 { solid_can(#{ y: 0.02, w: 0.95, h: 0.05, round: 0.02, color: "#fff6e6" }); } }
        "teapot" => { solid_ball(#{ y: 0.45, w: 0.98, h: 0.84, d: 0.86, color: "#f2f0ff" }); solid_can(#{ y: 0.86, w: 0.46, h: 0.1, round: 0.04, color: "#5a8de8" }); solid_ball(#{ y: 0.98, size: 0.18, color: "#5a8de8" }); solid_can(#{ x: 0.62, y: 0.6, w: 0.24, h: 0.62, top: 0.55, roll: 48, round: 0.03, color: "#f2f0ff" }); for i in 0..7 { let a = 0.4 + i * 0.38; solid_ball(#{ x: -0.44 - sin(a) * 0.26, y: 0.5 + cos(a) * 0.28, size: 0.13, color: "#5a8de8" }); } for i in 0..7 { let a = (i - 3) * 0.42; solid_ball(#{ x: sin(a) * 0.45, y: 0.45, z: cos(a) * 0.41, size: 0.14, color: "#5a8de8" }); } }
        "globe" => { solid_can(#{ y: 0.07, w: 0.72, h: 0.14, top: 0.7, round: 0.04, color: "#c98a3a" }); solid_can(#{ y: 0.2, w: 0.1, h: 0.2, color: "#e8b04a" }); solid_ball(#{ y: 0.78, size: 0.95, color: "#4a9fe0" }); for p in [[-0.2, 0.95, 0.36, 0.34, 0.3], [0.18, 0.75, 0.42, 0.3, 0.4], [-0.1, 0.5, 0.38, 0.32, 0.2]] { solid_ball(#{ x: p[0], y: p[1], z: p[2], w: p[3], h: p[4], d: 0.16, color: "#6fc05a" }); } for i in 0..11 { let a = i * 0.32 - 0.2; solid_ball(#{ x: -sin(a) * 0.56, y: 0.78 + cos(a) * 0.56, size: 0.1, color: "#e8b04a" }); } }
        "drum" => { solid_can(#{ y: 0.42, w: 1.05, h: 0.7, round: 0.03, color: "#e2394c" }); for y in [0.1, 0.76] { solid_can(#{ y: y, w: 1.14, h: 0.13, round: 0.04, color: "#ffd34d" }); } solid_can(#{ y: 0.83, w: 1.0, h: 0.04, color: "#fffaf0" }); for i in 0..8 { solid_can(#{ x: sin(i * 0.785) * 0.53, y: 0.43, z: cos(i * 0.785) * 0.53, w: 0.05, h: 0.62, roll: if i % 2 == 0 { 16 } else { -16 }, color: "#fffaf0" }); } for k in [-1, 1] { solid_can(#{ x: k * 0.16, y: 0.95, z: 0.1, w: 0.07, h: 0.9, roll: 90 - k * 24, color: "#c98a3a" }); solid_ball(#{ x: k * 0.55, y: 0.95 - 0.02, z: 0.1, size: 0.16, color: "#fff0cf" }); } }
        "trophy" => { solid_block(#{ y: 0.12, w: 0.62, h: 0.24, d: 0.5, round: 0.03, color: "#4b3f86" }); solid_can(#{ y: 0.38, w: 0.16, h: 0.34, color: "#ffc83d" }); solid_can(#{ y: 0.82, w: 0.42, h: 0.62, top: 1.75, round: 0.05, color: "#ffc83d" }); for k in [-1, 1] { for i in 0..6 { let a = i * 0.5 + 0.2; solid_ball(#{ x: k * (0.32 + sin(a) * 0.24), y: 0.86 + cos(a) * 0.22, size: 0.1, color: "#ffc83d" }); } } solid_star(#{ y: 0.86, z: 0.31, w: 0.34, h: 0.34, d: 0.08, color: "#fff6cf" }); }
        "mushroom" => { solid_can(#{ y: 0.34, w: 0.42, h: 0.68, top: 0.75, round: 0.08, color: "#fff3dc" }); solid_ball(#{ y: 0.82, w: 1.2, h: 0.78, d: 1.1, color: "#e8415f" }); solid_can(#{ y: 0.62, w: 1.02, h: 0.1, round: 0.04, color: "#ffe9c4", look: "glow" }); for p in [[0, 1.02, 0.42, 0.24], [-0.38, 0.92, 0.3, 0.2], [0.38, 0.95, 0.28, 0.22], [0.12, 1.18, 0.05, 0.2]] { solid_ball(#{ x: p[0], y: p[1], z: p[2], size: p[3], color: "#fffaf0" }); } }
        "chair" => {
            let place = |x, y, z| [x, y, z];
            let t = if s == 1 { 90.0 } else { 0.0 };
            // (Fallen over, it lies on its side)
            for p in [[0.0, 0.72, 0.0, 0.95, 0.16, 0.85, "#4fb8a8"], [0.0, 0.8, 0.02, 0.82, 0.14, 0.72, "#ffd98a"], [0.0, 1.4, -0.36, 0.95, 1.2, 0.14, "#4fb8a8"], [-0.38, 0.33, 0.33, 0.13, 0.66, 0.13, "#3a9488"], [0.38, 0.33, 0.33, 0.13, 0.66, 0.13, "#3a9488"], [-0.38, 0.33, -0.33, 0.13, 0.66, 0.13, "#3a9488"], [0.38, 0.33, -0.33, 0.13, 0.66, 0.13, "#3a9488"]] {
                if s == 0 { solid_block(#{ x: p[0], y: p[1], z: p[2], w: p[3], h: p[4], d: p[5], round: 0.05, color: p[6] }); } else { solid_block(#{ x: p[1] - 0.95, y: 0.48 - p[0], z: p[2], w: p[4], h: p[3], d: p[5], round: 0.05, color: p[6] }); }
            }
            if s == 0 { solid_star(#{ y: 1.55, z: -0.27, w: 0.44, h: 0.44, d: 0.08, color: "#ffd98a" }); } else { solid_star(#{ x: 0.6, y: 0.48, z: -0.27, w: 0.44, h: 0.44, d: 0.08, roll: 90, color: "#ffd98a" }); }
        }
        "plant" => {
            solid_can(#{ y: 0.3, w: 0.72, h: 0.6, top: 1.25, round: 0.05, color: "#8b6fd8" }); solid_can(#{ y: 0.58, w: 0.96, h: 0.14, round: 0.05, color: "#a58cf0" });
            if s == 0 { for i in 0..5 { solid_stalk(#{ x: 0, y: 0.6, z: 0, w: 0.16, h: 0.42, top: 0.2, lean_x: sin(i * 1.257) * 0.35, lean_z: cos(i * 1.257) * 0.3, color: "#5fb85a" }); } }
            else { solid_can(#{ y: 1.0, w: 0.16, h: 0.9, color: "#9a7ac0" }); for i in 0..12 { let a = i * 2.4; let y = 1.35 + (i % 4) * 0.17; solid_ball(#{ x: sin(a) * 0.36, y: y, z: cos(a) * 0.32, size: 0.52, color: if i % 3 == 0 { "#4fa24f" } else { "#66bb5c" }, look: "grass" }); } for i in 0..5 { solid_ball(#{ x: sin(i * 1.3) * 0.5, y: 1.4 + (i % 3) * 0.2, z: 0.4, size: 0.2, color: "#ff9a3d" }); } }
        }
        "chest" => {
            solid_block(#{ y: 0.42, w: 1.4, h: 0.76, d: 0.9, round: 0.05, color: "#3f8fd2" }); for x in [-0.5, 0.5] { solid_block(#{ x: x, y: 0.42, w: 0.14, h: 0.78, d: 0.94, round: 0.02, color: "#ffc83d" }); }
            if s == 0 { solid_can(#{ y: 0.8, w: 0.92, h: 1.42, roll: 90, round: 0.04, color: "#5aa8ea" }); for x in [-0.5, 0.5] { solid_can(#{ x: x, y: 0.8, w: 0.97, h: 0.14, roll: 90, color: "#ffc83d" }); } solid_block(#{ y: 0.72, z: 0.47, w: 0.24, h: 0.28, d: 0.08, round: 0.04, color: "#ffc83d" }); }
            else { solid_block(#{ y: 1.2, z: -0.52, w: 1.42, h: 0.9, d: 0.22, round: 0.1, color: "#5aa8ea" }); for x in [-0.5, 0.5] { solid_block(#{ x: x, y: 1.2, z: -0.5, w: 0.14, h: 0.92, d: 0.24, round: 0.03, color: "#ffc83d" }); } for i in 0..12 { solid_can(#{ x: sin(i * 2.4) * 0.5, y: 0.84 + (i % 3) * 0.08, z: cos(i * 2.4) * 0.26, w: 0.28, h: 0.06, tilt: i * 25, round: 0.02, color: "#ffd34d", look: "glow" }); } solid_ball(#{ x: 0.1, y: 1.02, z: 0.1, size: 0.32, color: "#ff6f9f" }); }
        }
        "boxes" => { for i in 0..if s == 0 { 1 } else { 3 } { let w = 1.2 - i * 0.24; let y = [0.42, 1.12, 1.68][i]; let h = [0.8, 0.6, 0.5][i]; solid_block(#{ x: sin(i * 2.0) * 0.08, y: y, w: w, h: h, d: w * 0.8, turn: i * 11, round: 0.04, color: ["#e8a35a", "#6fc4b8", "#e87f9a"][i] }); solid_block(#{ x: sin(i * 2.0) * 0.08, y: y, w: w * 0.18, h: h + 0.02, d: w * 0.82, turn: i * 11, color: "#fff3dc" }); } }
        "umbrella" => {
            if s == 0 { solid_can(#{ y: 0.3, w: 0.6, h: 0.6, top: 1.1, round: 0.04, color: "#5a6fb8" }); solid_can(#{ y: 1.05, w: 0.34, h: 1.1, top: 0.25, roll: 4, color: "#e8538a" }); solid_can(#{ y: 1.7, w: 0.07, h: 0.3, color: "#fff3dc" }); }
            else { solid_can(#{ y: 0.95, w: 0.07, h: 1.9, color: "#fff3dc" }); solid_ball(#{ x: 0.1, y: 0.06, size: 0.16, color: "#fff3dc" }); solid_can(#{ y: 1.5, w: 1.8, h: 0.6, top: 0.12, round: 0.02, color: "#e8538a", sides: 6 }); solid_ball(#{ y: 1.86, size: 0.14, color: "#ffd34d" }); for i in 0..6 { solid_ball(#{ x: sin(i * 1.047 + 0.52) * 0.86, y: 1.2, z: cos(i * 1.047 + 0.52) * 0.86, size: 0.13, color: "#ffd34d" }); } }
        }
        "lamp" => {
            solid_can(#{ y: 0.06, w: 0.76, h: 0.12, round: 0.05, color: "#4b3f86" });
            let r = if s == 0 { 0.0 } else { 34.0 }; let x = sin(r / 57.29578); let y = cos(r / 57.29578);
            solid_can(#{ x: x * 0.75, y: 0.1 + y * 0.75, w: 0.09, h: 1.4, roll: r, color: "#ffc83d" }); solid_can(#{ x: x * 1.45, y: 0.1 + y * 1.45, w: 0.95, h: 0.6, top: 0.6, roll: r, round: 0.04, color: "#ffe9a8", look: "glow" }); solid_can(#{ x: x * 1.18, y: 0.1 + y * 1.18, w: 0.99, h: 0.08, roll: r, round: 0.03, color: "#e2673c" });
        }
        "guitar" => { solid_can(#{ y: 0.42, z: 0, w: 0.92, h: 0.24, tilt: 90, round: 0.06, color: "#f0913a" }); solid_can(#{ y: 0.92, z: 0, w: 0.68, h: 0.24, tilt: 90, round: 0.06, color: "#f0913a" }); solid_can(#{ y: 0.72, z: 0.13, w: 0.3, h: 0.03, tilt: 90, color: "#4b2f5c" }); solid_block(#{ y: 1.45, z: 0.06, w: 0.16, h: 0.9, d: 0.1, round: 0.02, color: "#6a4a8c" }); solid_block(#{ y: 1.95, z: 0.06, w: 0.28, h: 0.26, d: 0.12, round: 0.04, color: "#4b2f5c" }); for x in [-0.045, 0.0, 0.045] { solid_block(#{ x: x, y: 1.12, z: 0.15, w: 0.012, h: 1.5, d: 0.012, color: "#fff6dc" }); } solid_block(#{ y: 0.3, z: 0.14, w: 0.36, h: 0.08, d: 0.05, color: "#4b2f5c" }); }
        "bucket" => { solid_can(#{ x: 0.1, y: 0.34, w: 0.7, h: 0.66, top: 1.28, round: 0.03, color: "#58b0d8" }); solid_can(#{ x: 0.1, y: 0.66, w: 0.94, h: 0.08, round: 0.03, color: "#d8eef8" }); solid_ball(#{ x: 0.1, y: 0.68, w: 0.8, h: 0.26, d: 0.8, color: "#ffffff" }); for i in 0..5 { solid_ball(#{ x: 0.1 + sin(i * 1.3) * 0.3, y: 0.78, z: cos(i * 1.3) * 0.28, size: 0.22, color: "#f4fbff" }); } solid_can(#{ x: -0.22, y: 1.05, z: -0.2, w: 0.08, h: 1.9, roll: -12, color: "#e8b04a" }); for i in 0..5 { solid_ball(#{ x: -0.62 + i * 0.1, y: 1.98 + sin(i * 1.5) * 0.06, z: -0.2, w: 0.2, h: 0.4, d: 0.2, roll: -30 + i * 14, color: "#ffd0dc" }); } }
        "telescope" => { for i in 0..3 { let a = i * 2.094; solid_can(#{ x: sin(a) * 0.28, y: 0.5, z: cos(a) * 0.28, w: 0.08, h: 1.08, roll: -sin(a) * 30, tilt: cos(a) * 30, color: "#c98a3a" }); } solid_ball(#{ y: 1.05, size: 0.24, color: "#ffc83d" }); solid_can(#{ x: 0.0, y: 1.25, w: 0.34, h: 1.0, top: 1.25, roll: 52, color: "#5b56c4" }); solid_can(#{ x: 0.42, y: 1.58, w: 0.48, h: 0.16, roll: 52, round: 0.03, color: "#ffc83d" }); solid_can(#{ x: -0.48, y: 0.88, w: 0.24, h: 0.26, roll: 52, color: "#ffc83d" }); }
        "star picture" | "moon picture" => {
            let star = name == "star picture"; let r = if s == 1 { 30.0 } else { 0.0 };
            solid_block(#{ w: if star { 1.5 } else { 1.2 }, h: if star { 1.2 } else { 1.6 }, d: 0.12, roll: r, round: 0.05, color: if star { "#ffc83d" } else { "#e8e0ff" } }); solid_block(#{ z: 0.05, w: if star { 1.24 } else { 0.96 }, h: if star { 0.94 } else { 1.34 }, d: 0.1, roll: r, color: if star { "#3f6fd2" } else { "#33306e" } });
            if star { solid_star(#{ z: 0.13, w: 0.75, h: 0.75, d: 0.1, roll: r, color: "#fff0a8" }); } else { solid_ball(#{ y: 0.18, z: 0.1, w: 0.62, h: 0.62, d: 0.12, color: "#fff3cf" }); solid_ball(#{ x: -0.16, y: 0.27, z: 0.14, w: 0.5, h: 0.5, d: 0.1, color: "#33306e" }); for i in 0..3 { solid_star(#{ x: (i - 1) * 0.27, y: -0.38 - (i % 2) * 0.12, z: 0.12, w: 0.18, h: 0.18, d: 0.04, color: "#fff3cf" }); } }
        }
        "window" => {
            solid_block(#{ w: 1.6, h: 1.7, d: 0.12, round: 0.05, color: "#fff6e6" }); solid_block(#{ z: 0.03, w: 1.36, h: 1.46, d: 0.12, color: "#7cc8f4", look: "glow" }); solid_ball(#{ x: 0.3, y: 0.35, z: 0.1, w: 0.34, h: 0.34, d: 0.04, color: "#fff2a8", look: "glow" }); solid_ball(#{ x: -0.25, y: -0.62, z: 0.09, w: 0.9, h: 0.6, d: 0.04, color: "#6fc05a" }); solid_block(#{ z: 0.11, w: 0.09, h: 1.46, d: 0.06, color: "#fff6e6" }); solid_block(#{ z: 0.11, w: 1.36, h: 0.09, d: 0.06, color: "#fff6e6" }); solid_can(#{ y: 0.98, z: 0.2, w: 0.08, h: 2.0, roll: 90, color: "#ffc83d" });
            if s == 0 { for k in [-1, 1] { for i in 0..2 { solid_can(#{ x: k * (0.76 + i * 0.13), y: 0.05, z: 0.22 + i * 0.05, w: 0.18, h: 1.8, color: "#e2574c" }); } } } else { for i in 0..9 { solid_can(#{ x: (i - 4) * 0.215, y: 0.02, z: 0.22 + (i % 2) * 0.06, w: 0.27, h: 1.85, color: if i % 2 == 0 { "#e2574c" } else { "#c94238" } }); } }
        }
        "clock" => { solid_can(#{ w: 1.5, h: 0.16, tilt: 90, round: 0.06, color: "#4b3f86" }); solid_can(#{ z: 0.06, w: 1.24, h: 0.1, tilt: 90, color: "#fffaf0" }); for i in 0..12 { solid_block(#{ x: sin(i * 0.5236) * 0.5, y: cos(i * 0.5236) * 0.5, z: 0.12, w: 0.06, h: if i % 3 == 0 { 0.16 } else { 0.08 }, d: 0.03, roll: i * 30, color: "#4b3f86" }); } solid_block(#{ x: 0.1, y: 0.12, z: 0.14, w: 0.08, h: 0.36, d: 0.04, roll: 40, round: 0.02, color: "#4b3f86" }); solid_block(#{ x: -0.08, y: 0.19, z: 0.16, w: 0.06, h: 0.48, d: 0.04, roll: -22, round: 0.02, color: "#e2574c" }); solid_ball(#{ z: 0.17, size: 0.12, color: "#ffc83d" }); }
        "hook" => {
            solid_block(#{ y: 0.72, w: 1.1, h: 0.2, d: 0.12, round: 0.05, color: "#c98a3a" }); solid_can(#{ y: 0.66, z: 0.16, w: 0.1, h: 0.26, tilt: 60, round: 0.04, color: "#ffc83d" });
            if s == 0 { solid_can(#{ y: 0.3, z: 0.3, w: 1.3, h: 0.1, tilt: 62, round: 0.04, color: "#ffd98a" }); solid_can(#{ y: 0.42, z: 0.46, w: 0.7, h: 0.4, top: 0.85, tilt: 62, round: 0.1, color: "#ffd98a" }); solid_can(#{ y: 0.36, z: 0.38, w: 0.74, h: 0.12, tilt: 62, color: "#e2574c" }); }
            else { solid_can(#{ y: -0.12, z: 0.26, w: 1.2, h: 1.5, top: 0.45, round: 0.06, color: "#3f8f6a" }); for k in [-1, 1] { solid_can(#{ x: k * 0.52, y: 0.02, z: 0.26, w: 0.26, h: 1.0, roll: -k * 16, round: 0.08, color: "#357a5a" }); } for i in 0..3 { solid_ball(#{ y: 0.25 - i * 0.35, z: 0.74 + i * 0.06, size: 0.12, color: "#ffc83d" }); } }
        }
        "kite" => { solid_block(#{ x: 0, y: 0.15, w: 0.98, h: 0.98, d: 0.08, roll: 45, round: 0.03, color: "#58c48a" }); solid_block(#{ y: 0.15, z: 0.05, w: 0.06, h: 1.36, d: 0.04, color: "#fff6e6" }); solid_block(#{ y: 0.15, z: 0.05, w: 1.36, h: 0.06, d: 0.04, color: "#fff6e6" }); for i in 0..4 { let x = sin(i * 1.6) * 0.16; let y = -0.62 - i * 0.15; solid_ball(#{ x: x - 0.08, y: y, z: 0.05, w: 0.18, h: 0.11, d: 0.06, color: "#ff8fb0" }); solid_ball(#{ x: x + 0.08, y: y, z: 0.05, w: 0.18, h: 0.11, d: 0.06, color: "#ff8fb0" }); } }
        "flags" => { for i in 0..5 { let x = (i - 2) * 0.42; let y = 0.35 + x * x * 0.28; solid_can(#{ x: x, y: y - 0.22, z: 0.05, w: 0.44, h: 0.56, d: 0.05, top: 0.04, roll: 180, color: ["#e2574c", "#ffc83d", "#58b0d8", "#58c48a", "#a47cf0"][i] }); solid_block(#{ x: x, y: y + 0.06, z: 0.05, w: 0.46, h: 0.06, d: 0.06, roll: -x * 28, color: "#fff6e6" }); } }
        _ => {}
    }
}
fn draw_thing(thing, i, size) {
    if thing == () { return; }
    let p = spot_of(i); let name = thing[0]; let s = thing[1];
    let k = size * if i / 3 == 4 { 0.95 } else { 1.0 };
    if name == "pet" { solid_goo(#{ name: "pet" + i, x: p[0], y: p[1], z: p[2], w: 0.92 * k, h: 0.9 * k, color: "#5fd6c0", mood: "happy", wears: if s == 1 { #{ party_hat: "#ff77ae", scarf: "#ef4d4d" } } else { [] } }); return; }
    let id = name + " " + s;
    if model(id) { make_thing(name, s); end_model(); }
    solid_model(id, #{ x: p[0], y: p[1], z: p[2], size: k });
}

fn draw_room(land) {
    if model("room" + land) {
        let wall = ["#f0b48a", "#8fcfc4", "#8a7cc8"][land]; let floor = ["#a8688a", "#e8c9d8", "#6a5a9c"][land]; let trim = ["#fff0dc", "#fffaf0", "#c4b4f0"][land]; let dark = mix(wall, "#3b2a5c", 0.3);
        solid_block(#{ y: 5, z: -3.3, w: 34, h: 16, d: 0.5, color: wall });
        solid_block(#{ y: -0.5, z: 8, w: 34, h: 1, d: 24, color: floor });
        switch land {
            0 => { for i in 0..45 { solid_block(#{ x: (i - 22) * 0.75, y: 6, z: -3.04, w: 0.3, h: 14, d: 0.02, color: mix(wall, "#ffffff", 0.16) }); } for i in 0..13 { solid_block(#{ y: 0.005, z: -2.4 + i * 1.5, w: 34, h: 0.02, d: 0.05, color: mix(floor, "#3b2a5c", 0.25) }); } }
            1 => { for r in 0..9 { for c in 0..15 { solid_block(#{ x: (c - 7) * 1.3, y: 1.6 + r * 1.05, z: -3.04, w: 1.24, h: 0.98, d: 0.04, round: 0.02, color: mix(wall, "#ffffff", 0.12 + ((r * 7 + c * 3) % 5) * 0.05) }); } } for r in 0..10 { for c in 0..12 { if (r + c) % 2 == 0 { solid_block(#{ x: (c - 5.5) * 1.6, y: 0.005, z: -2.2 + r * 1.6, w: 1.58, h: 0.02, d: 1.58, color: "#c99ab8" }); } } } }
            _ => { for i in 0..13 { solid_block(#{ y: 0.6 + i * 0.95, z: -3.03, w: 34, h: 0.9, d: 0.06, round: 0.03, color: mix(wall, "#2a1d4c", 0.04 + luck(i) * 0.12) }); } for x in [-4.1, 4.1] { solid_block(#{ x: x, y: 5, z: -2.8, w: 0.5, h: 16, d: 0.5, round: 0.04, color: "#5c4c94" }); } solid_block(#{ y: 7.6, z: -2.8, w: 34, h: 0.5, d: 0.5, round: 0.04, color: "#5c4c94" }); for i in 0..14 { solid_block(#{ x: (i - 6.5) * 1.4, y: 0.005, z: 6, w: 0.05, h: 0.02, d: 20, color: "#54467f" }); } }
        }
        solid_block(#{ y: 0.32, z: -2.98, w: 34, h: 0.64, d: 0.16, round: 0.03, color: trim }); if land < 2 { solid_block(#{ y: 0.8, z: -3.0, w: 34, h: 0.1, d: 0.1, color: dark }); }
        // The shelf
        solid_block(#{ y: 3.12, z: -2.5, w: 7.9, h: 0.18, d: 1.1, round: 0.05, color: trim }); for x in [-3.2, 0, 3.2] { solid_block(#{ x: x, y: 2.86, z: -2.72, w: 0.18, h: 0.4, d: 0.6, round: 0.04, color: dark }); }
        // A rug, and the table on it
        let rug = ["#5a8fc8", "#f0a85a", "#c4577f"][land];
        solid_can(#{ y: 0.02, z: 4.6, w: 9.4, d: 5.2, h: 0.06, round: 0.02, color: mix(rug, "#ffffff", 0.55) }); solid_can(#{ y: 0.04, z: 4.6, w: 8.9, d: 4.75, h: 0.06, round: 0.02, color: rug }); solid_can(#{ y: 0.05, z: 4.6, w: 7.9, d: 3.9, h: 0.06, round: 0.02, color: mix(rug, "#ffffff", 0.22) });
        let top = ["#7a5cc0", "#e2673c", "#4f8fb8"][land];
        solid_block(#{ y: 1.0, z: 4.3, w: 7.7, h: 0.24, d: 1.9, round: 0.1, color: top }); solid_block(#{ y: 0.84, z: 4.3, w: 7.2, h: 0.14, d: 1.6, round: 0.03, color: mix(top, "#2a1d4c", 0.3) });
        for x in [-3.3, 3.3] { for z in [3.6, 5.0] { solid_can(#{ x: x, y: 0.42, z: z, w: 0.2, h: 0.84, top: 1.5, color: mix(top, "#2a1d4c", 0.2) }); } }
        end_model();
    }
    solid_model("room" + land, #{ x: 0 });
}
fn land_now() { if this.on_map() { this.trek.page } else { this.plan.room } }

fn draw() {
    see();
    let map = this.on_map();
    let land = this.land_now();
    sky("#3b2a5c", "#3b2a5c"); sunlight(-0.5, 0.75, 0.62, [1.0, 1.0, 0.85][land]);
    draw_room(land);
    if map {
        solid_goo(#{ name: "borrow", x: 0, y: 1.12, z: 4.3, w: 1.6, h: 1.6, color: "borrow", mood: "joy", eyes: "slits", wears: #{ backpack: "#5b56c4", beanie: "#5b56c4" } });
        this.draw_trek(); this.draw_talk(); return;
    }
    let was = this.phase == "back" && this.wait > shut_time() && this.wait < 3.0;
    let things = if was { this.before } else { this.things };
    for i in 0..15 {
        let pop = if this.phase == "right" && this.is_found(i) { 1.0 + abs(sin(this.wait * 5.0)) * 0.12 * max(0.0, 1.0 - this.wait * 0.6) } else if this.wrong == i && this.wrong_time > 0.0 { 1.0 + sin(this.wrong_time * 30.0) * 0.04 } else { 1.0 };
        draw_thing(things[i], i, pop);
    }
    if this.phase == "right" { this.draw_borrow(); }
    this.draw_marks();
    draw_lids(this.shut_now());
    this.draw_words();
    this.draw_talk();
}
fn is_found(i) { for k in 0..this.changes.len() { if this.found[k] && this.changes[k].at.contains(i) { return true; } } false }
// Borrow looks in from the side of what was found
fn draw_borrow() {
    let i = 0; for k in 0..this.changes.len() { if this.found[k] { i = this.changes[k].at[this.changes[k].at.len() - 1]; } }
    let side = if i % 3 == 0 { 1.0 } else { -1.0 };
    let t = this.wait; let e = limit(min(t * 3.0, (1.9 - t) * 4.0), 0.0, 1.0);
    let y = spot_of(4 * 3)[1];
    solid_goo(#{ name: "borrow", x: side * (5.6 - e * 2.6), y: y, z: 9.6, w: 1.7, h: 1.7, turn: -side * 24, color: "borrow", mood: "joy", eyes: "slits", wears: #{ backpack: "#5b56c4", beanie: "#5b56c4" } });
}
fn draw_marks() {
    if this.phase == "right" || (this.phase == "find" && this.found.contains(true)) {
        for k in 0..this.changes.len() { if this.found[k] { for i in this.changes[k].at { let b = this.places[i]; frame(b[0] + 0.01, b[1], b[2] - 0.02, b[3], 0.05, 0.01, paint("star")); } } }
        for k in 0..this.changes.len() { let at = this.changes[k].at; if this.found[k] && at.len() > 1 { let a = this.middle(at[0]); let b = this.middle(at[1]); let far = max(distance(a[0], a[1], b[0], b[1]), 0.01); for s in 1..8 { let t = s / 8.0; plain_oval(a[0] + (b[0] - a[0]) * t - 0.009, a[1] + (b[1] - a[1]) * t - 0.009, 0.018, 0.018, paint("star")); } } }
    }
    if this.phase == "find" && this.hinted {
        for k in 0..this.changes.len() { if !this.found[k] { let row = this.changes[k].at[0] / 3; let b = this.places[row * 3]; let h = b[3]; frame(0.02, b[1], 0.96, h, 0.05, 0.008, fade("#ffffff", 0.55 + wave(3, 0) * 0.3)); break; } }
    }
    if this.wrong >= 0 && this.wrong_time > 0.0 { let m = this.middle(this.wrong); let g = 0.12; plain_oval(m[0] - g / 2.0, m[1] - g / 2.0, g, g, "#d23c4ee0"); sign("cross", m[0] - 0.034, m[1] - 0.034, 0.068, 0.068, "#ffffff"); }
}
fn middle(i) { let b = this.places[i]; [b[0] + b[2] / 2.0, b[1] + b[3] / 2.0] }
// The player's own eyelids, from above and below: goo, with light coming through, bubbles in it, a thick shiny edge, and lashes
fn lid_edge(mid, bend, x) { let t = (x - 0.5) / 2.1; mid + bend * (sqrt(max(1.0 - t * t, 0.0)) - 1.0) }
fn edge_line(all, down, wide, color) { for i in 0..all.len() - 1 { line(all[i][0], all[i][1] + down, all[i + 1][0], all[i + 1][1] + down, wide, color); } }
fn draw_lids(shut) {
    if shut <= 0.0 { return; }
    let h = view_height(); let e = shut * shut * (3.0 - 2.0 * shut);
    let mid = h * 0.56;
    let top = -0.75 + (mid + 0.75) * e; let low = h + 0.75 - (h + 0.75 - mid) * e;
    // How round the edges are: nearly straight once they meet
    let bend = 2.6 * (1.0 - e) + 0.5 * e;
    let up = []; let down = [];
    for i in 0..15 { let x = -1.0 + i * 0.2143; up.push([x, lid_edge(top, bend, x)]); down.push([x, 2.0 * low - lid_edge(low, bend * (1.0 - e), x)]); }
    // (The lower lid goes under the upper one)
    for i in 0..14 { let y = min(down[i][1], down[i + 1][1]); plain_rect(down[i][0] - 0.004, y, 0.2223, h + 2.5 - y, 0.0, "#1c62c4"); }
    glow(-0.4, low + 0.1, 1.8, 0.9, 0.8, "#4d9cf2a0");
    edge_line(down, 0.0, 0.05, "#3a87e8"); edge_line(down, -0.012, 0.012, "#8cc3ff");
    // Rosy cheeks under it
    for x in [0.02, 0.62] { glow(x, low + 0.2, 0.36, 0.26, 0.9, "#ff8fb070"); }
    rect(0.72, low + 0.16, 0.07, 0.035, 0.016, "#ffffff40", -8); rect(0.81, low + 0.15, 0.03, 0.03, 0.014, "#ffffff34", -8);
    plain_oval(-1.6, top - bend * 2.0, 4.2, bend * 2.0, "#2272dd"); plain_rect(-2.0, -3.0, 5.0, max(top - bend + 3.0, 0.0), 0.0, "#2272dd");
    // Daylight, warm, through the goo
    glow(-0.35, top - 1.05, 1.7, 1.0, 0.9, "#6fb8ffc0"); glow(0.1, top - 0.72, 0.8, 0.5, 0.9, "#ffd9c060");
    // A window's shine, and bubbles that hang in it
    rect(0.13, top - 0.74, 0.09, 0.13, 0.04, "#ffffff48", -14); rect(0.245, top - 0.765, 0.035, 0.12, 0.016, "#ffffff38", -14);
    for b in [[0.78, 0.62, 0.07], [0.87, 0.5, 0.036], [0.3, 0.33, 0.045], [0.62, 0.86, 0.05], [0.44, 0.52, 0.026], [0.08, 0.42, 0.034]] {
        let y = top - b[1] + wave(0.7, b[0] * 9.0) * 0.008; let s = b[2];
        plain_oval(b[0] - s / 2.0, y - s / 2.0, s, s, "#ffffff26"); ring(b[0] - s / 2.0, y - s / 2.0, s, s, s * 0.09, "#ffffff50"); plain_oval(b[0] - s * 0.3, y - s * 0.32, s * 0.26, s * 0.2, "#ffffffc0");
    }
    // The fold over the eye, the edge, and its lashes
    let fold = []; for i in 0..15 { let x = -1.0 + i * 0.2143; fold.push([x, lid_edge(top - 0.2, bend * 0.8, x)]); }
    edge_line(fold, 0.0, 0.012, "#2a70cf"); edge_line(fold, 0.01, 0.008, "#7dbaff");
    for i in 0..9 {
        let x = 0.1 + i * 0.1; let out = (x - 0.5) * 0.16; let y = lid_edge(top, bend, x);
        line(x, y, x + out * 0.45, y + 0.052, 0.018, "#12336e"); line(x + out * 0.45, y + 0.052, x + out * 1.3, y + 0.09, 0.012, "#12336e");
    }
    edge_line(up, 0.0, 0.066, "#1f63c0"); edge_line(up, -0.006, 0.054, "#4c9bf5"); edge_line(up, -0.018, 0.013, "#b5dbff");
}
fn draw_words() {
    let h = view_height();
    if this.phase == "won" {
        if this.talking() { return; }
        let m = this.misses;
        this.draw_trek_end(#{ title: if m == 0 { "Sharp eyes!" } else { "You found it all!" }, good: true, stars: this.stars_now(), goo: "borrow", says: if m == 0 { "Borrow can't believe it." } else if m == 1 { "Only one slip." } else { "You made " + m + " slips." } });
        return;
    }
    draw_map_button(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 });
    let name = if this.trek.level > 0 && this.trek.level <= trek_last() { this.trek.level + ". " + this.plan.name } else { this.trek_name() };
    rect(0.19, 0.045, 0.62, 0.09, 0.045, paint("shade")); text(name, 0.5, 0.092, fits(name, 0.56, 0.05), paint("light"));
    let n = this.plan.rounds;
    for i in 0..n { let x = 0.5 + (i - (n - 1) / 2.0) * 0.066; plain_oval(x - 0.03, 0.147, 0.06, 0.06, paint("shade")); sign("star", x - 0.021, 0.155, 0.042, 0.042, if i < this.round { "star" } else { "#ffffff50" }); }
    if this.phase == "look" && !this.talking() {
        let b = #{ x: 0.3, y: h - 0.145, w: 0.4, h: 0.115 };
        draw_button(b, "Blink");
        bar(1.0 - max(this.wait, 0.0) / this.look_time(), 0.12, h - 0.2, 0.76, 0.036, paint("star"));
    }
    if this.phase == "find" {
        rect(0.85, 0.03, 0.12, 0.12, 0.04, "#7a5cc8"); sign("leaf", 0.88, 0.038, 0.06, 0.104, "#ffffff", 90); plain_oval(0.89, 0.07, 0.04, 0.04, "#2e2342"); plain_oval(0.905, 0.076, 0.013, 0.013, "#ffffff");
        let left = 0; for f in this.found { if !f { left += 1; } }
        if this.wait >= 0.0 { hint(if this.plan.many > 1 { if left > 1 { "Two things changed. Tap them." } else { "One more to find" } } else { "What changed? Tap it." }, h - 0.075); }
    }
    if this.phase == "back" && this.wait > shut_time() * 1.5 && this.wait < 2.8 { hint("This is how it was", h - 0.075); }
    if this.phase == "right" { rect(0.04, h - 0.13, 0.92, 0.1, 0.05, paint("shade")); text(this.says, 0.5, h - 0.079, fits(this.says, 0.88, 0.055), paint("light")); }
}

/* ---- A demo ---- */

// (A try of its own, so it's never what the player sees next, and no story)
fn watch_start() { this.tries = 1000 + random(90000); this.told = content("tale").keys(); this.hush(); this.trek_play(pick([9, 19, 25])); }

fn next_press() {
    let next = this.trek_demo(this.phase == "won"); if next != () { return next; }
    if this.phase == "look" { return if this.wait > 3.2 { ["spot", "blink"] } else { () }; }
    if this.phase != "find" || this.wait < 0.9 { return (); }
    let at = this.changes[this.found.index_of(false)].at;
    #{ act: ["spot", "place" + at[at.len() - 1]], aim: 1.1, rest: 0.3 }
}
