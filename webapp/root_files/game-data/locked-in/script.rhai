// Locked In: twelve small rooms to get out of. Each room is told in `content.room1` to `content.room12`:
// `places` are what can be looked at from near, each on a wall `w` (0 back, 1 right, 2 front, 3 left, 4 the middle of the
// floor) around `at`, seen `wide` across. `parts` are what can be touched there: `tap` is a list of [when, what happens],
// of which the first that fits is done, and `use` has the same for things from the bag. `rules` happen by themselves.
// `steps` are the hints: the first that fits is the next thing to do, with a nudge, a clue, and what to do.
// (`turn` counts whole rounds too, in a number of the same name with a t, so what turns goes on the same way.)
// `when` is words that must all be true of the room's numbers `v`: a, !a, a=2, a>2, a<2, has:key.
// What happens is split by "; ": set a 1 | next a 4 | turn a 4 | order a 2 312 | give key | take key | say ... | snd x | see x |
// read x | burst | copy a b | mark ran (when something set off).

fn theme() { #{ button: "button", panel: "panel", ink: "ink", star: "gold", shade: "shade", off: "off", good: "good", bad: "bad" } }
fn room_count() { 12 }
fn half() { 2.9 }
fn land_of(n) { (n - 1) / 3 }

fn start(puzzle) {
    #{ screen: "map", n: 1, best: #{}, v: #{}, bag: [], pick: "", place: "", near: (), lean: [0.0, 0.0], turn: 28.0, tilt: 32.0, cam: (), slide: 0.0, press: (), helps: 0, step: -1, tip: 0, says: "", since: 9.0, here: [], paper: "", held: "", held_at: [0.0, 0.0, 0.0], took: 0.0, clock: false, me: [0.6, 1.6], to: [0.6, 1.6], talk: [], said: 0, told: [], quiet: 0.0, leaving: 0.0, time: 0.0, ran: () }
}

/* ---- The language of a room ---- */

fn room_data() { content("room" + this.n) }
fn val(name) { this.v[name] ?? 0 }
fn fits_now(when) {
    if when == "" { return true; }
    for word in when.split(" ") {
        if word.starts_with("has:") { if !this.bag.contains(word.sub_string(4)) { return false; } continue; }
        if word.starts_with("!has:") { if this.bag.contains(word.sub_string(5)) { return false; } continue; }
        if word.starts_with("!") { if this.val(word.sub_string(1)) != 0 { return false; } continue; }
        let at = -1;
        for sign in ["=", ">", "<"] { let i = word.index_of(sign); if i > 0 { at = i; } }
        if at < 0 { if this.val(word) == 0 { return false; } continue; }
        let have = this.val(word.sub_string(0, at));
        let want = parse_int(word.sub_string(at + 1));
        let ok = switch word.sub_string(at, 1) { "=" => have == want, ">" => have > want, _ => have < want };
        if !ok { return false; }
    }
    true
}
fn does(what, at) {
    for one in what.split("; ") {
        let w = one.split(" ");
        switch w[0] {
            "set" => { this.v[w[1]] = parse_int(w[2]); }
            "next" => { this.v[w[1]] = (this.val(w[1]) + 1) % parse_int(w[2]); }
            "turn" => { this.v[w[1]] = this.val(w[1]) + 1; if this.v[w[1]] >= parse_int(w[2]) { this.v[w[1]] = 0; this.v[w[1] + "t"] = this.val(w[1] + "t") + 1; } }
            "add" => { this.v[w[1]] = limit(this.val(w[1]) + parse_int(w[2]), 0, parse_int(w[3])); }
            "order" => {
                // (A wrong one begins again, and may itself be the first)
                let have = this.val(w[1]);
                if w[3].sub_string(have, 1) == w[2] { this.v[w[1]] = have + 1; } else { this.v[w[1]] = if w[3].sub_string(0, 1) == w[2] { 1 } else { 0 }; }
            }
            "give" => { if !this.bag.contains(w[1]) { this.bag.push(w[1]); } this.took = 1.0; sound("take"); }
            "take" => { let i = this.bag.index_of(w[1]); if i >= 0 { this.bag.remove(i); } if this.pick == w[1] { this.pick = ""; } }
            "slide" => { this.v[w[1]] = slid(this.val(w[1]), parse_int(w[2])); }
            "copy" => { this.v[w[1]] = this.val(w[2]); }
            "mark" => { this.ran = this.time; }
            "say" => this.say_it(one.sub_string(4)),
            "snd" => sound(w[1]),
            "see" => this.look_near(w[1]),
            "read" => { this.paper = w[1]; sound("paper"); }
            "burst" => { if at != () { let p = on_screen(at[0], at[1], at[2]); burst(p.x, p.y, "gold", 14); } }
            _ => {}
        }
    }
}
fn say_it(words) { this.says = words; this.since = 0.0; }
fn first_of(list) { for one in list { if this.fits_now(one[0]) { return one[1]; } } () }

// Works out what follows from a change, and what can be touched now
fn settle() {
    let room = this.room_data();
    for i in 0..12 {
        this.work_out();
        let what = this.first_of(room.rules);
        if what == () { break; }
        this.does(what, ());
    }
    this.find_here(room);
    if this.val("open") > 0 && this.leaving == 0.0 { this.leaving = 0.01; this.pick = ""; this.look_near(this.door_place(room)); sound("open"); }
}
// In the mirror's room, left and right have changed places
fn wall(w) { if this.n == 12 && this.val("m") > 0 && (w == 1 || w == 3) { 4 - w } else { w } }
fn side(x) { if this.n == 12 && this.val("m") > 0 { 0.0 - x } else { x } }
fn door_place(room) { room.door }
fn find_here(room) {
    let all = [];
    if this.place == "" {
        for p in room.places { if this.fits_now(p.when ?? "") { let at = world(this.wall(p.w), this.side(p.at[0]), p.at[1], p.at[2]); all.push(#{ id: p.id, at: at, w: this.wall(p.w), wide: p.wide * 0.62, high: (p.high ?? p.wide) * 0.62, label: p.name, done: p.done != () && this.fits_now(p.done) }); } }
    } else {
        for p in room.parts { if p.see == this.place && this.fits_now(p.when ?? "") { if p.flat != () { all.push(#{ id: p.id, flat: p.flat, w: 4, label: p.name, done: false }); continue; } let at = world(p.w ?? this.near.w, this.side(p.at[0]), p.at[1], p.at[2]); all.push(#{ id: p.id, at: at, w: 4, wide: p.size[0], high: p.size[1], label: p.name, done: false }); } }
    }
    this.here = all;
}
fn part_named(id) { for p in this.room_data().parts { if p.id == id { return p; } } () }
fn place_named(id) { for p in this.room_data().places { if p.id == id { return p; } } () }

/* ---- Where things are ---- */

// How a wall stands: things on it are placed from its foot, with X along it and Z into the room
fn wall_how(w) { let r = half(); [#{ x: 0.0, z: -r, turn: 0.0 }, #{ x: r, z: 0.0, turn: -90.0 }, #{ x: 0.0, z: r, turn: 180.0 }, #{ x: -r, z: 0.0, turn: 90.0 }, #{ x: 0.0, z: 0.0, turn: 0.0 }][w] }
fn world(w, x, y, z) {
    let how = wall_how(w);
    let a = how.turn / 57.29578;
    [how.x + x * cos(a) + z * sin(a), y * 1.0, how.z - x * sin(a) + z * cos(a)]
}
fn far_view() { #{ x: 0.0, y: 1.25, z: 0.0, turn: this.turn, tilt: this.tilt, far: 13.0 } }
fn aim() {
    if this.place == "" { return this.far_view(); }
    let p = this.near;
    #{ x: p.x, y: p.y, z: p.z, turn: p.turn + this.lean[0], tilt: p.tilt + this.lean[1], far: p.far }
}
fn set_camera(c) {
    let a = c.turn / 57.29578;
    let b = c.tilt / 57.29578;
    camera(c.x + sin(a) * cos(b) * c.far, c.y + sin(b) * c.far, c.z + cos(a) * cos(b) * c.far, c.x, c.y, c.z, 40);
}
// Whether a wall is seen from its front, from a camera
fn faces(w, c) {
    if w == 4 { return true; }
    let how = wall_how(w);
    let a = (c.turn - how.turn) / 57.29578;
    let t = how.turn / 57.29578;
    c.x * sin(t) + c.z * cos(t) + cos(a) * cos(c.tilt / 57.29578) * c.far > -half() * 0.96
}
fn look_near(id) {
    if id == "" { this.place = ""; this.lean = [0.0, 0.0]; return; }
    let p = this.place_named(id);
    if p == () || this.place == id { return; }
    let w = this.wall(p.w);
    let how = wall_how(w);
    let at = world(w, this.side(p.at[0]), p.at[1], p.at[2]);
    let turn = how.turn + (p.turn ?? 0.0);
    // (The short way round)
    let now = if this.cam == () { this.turn } else { this.cam.turn };
    while turn - now > 180.0 { turn -= 360.0; }
    while turn - now < -180.0 { turn += 360.0; }
    this.near = #{ id: id, w: w, x: at[0], y: at[1] + (p.up ?? 0.0) - p.wide * 0.06, z: at[2], turn: turn, tilt: (p.tilt ?? 12) * 1.0, far: p.wide * 1.62 };
    this.lean = [0.0, 0.0];
    if this.place == "" { this.turn = this.turn; }
    this.place = id;
    let stand = p.stand;
    if stand != () { let s = world(w, this.side(stand[0]), 0.0, stand[1]); this.to = [s[0], s[2]]; }
}
fn step_back() { this.turn = this.near.turn; this.tilt = 32.0; this.look_near(""); this.pick = ""; this.find_here(this.room_data()); sound("tap"); }

/* ---- Playing ---- */

fn begin(n) {
    this.n = n; this.screen = "room"; this.v = #{}; this.bag = []; this.pick = ""; this.place = ""; this.turn = 28.0; this.tilt = 32.0; this.cam = (); this.slide = 0.0; this.press = (); this.near = (); this.lean = [0.0, 0.0];
    this.ran = (); this.helps = 0; this.step = -1; this.tip = 0; this.paper = ""; this.held = ""; this.leaving = 0.0; this.time = 0.0;
    this.me = [0.5, 1.75]; this.to = this.me;
    let room = this.room_data();
    if room.begin != () { this.does(room.begin, ()); }
    this.say_it(room.says);
    this.settle();
    this.tell("room" + n);
}
fn earned() { if this.helps <= 2 { 3 } else if this.helps <= 9 { 2 } else { 1 } }

fn touch(id) {
    if this.leaving > 0.0 { return; }
    if this.place == "" { this.look_near(id); this.settle(); sound("tap"); return; }
    let p = this.part_named(id);
    if p == () || p.see != this.place || !this.fits_now(p.when ?? "") { return; }
    let at = if p.at == () { () } else { world(p.w ?? this.near.w, this.side(p.at[0]), p.at[1], p.at[2]) };
    set_camera(this.aim());
    if this.pick != "" {
        let uses = p.uses;
        let what = if uses != () && uses[this.pick] != () { this.first_of(uses[this.pick]) } else { () };
        if what == () { this.say_it(pick(["That doesn't go here.", "Nothing happens. It was worth a try.", "They don't get along."])); sound("no"); this.pick = ""; return; }
        this.pick = "";
        this.does(what, at);
        this.settle();
        return;
    }
    let what = if p.tap == () { () } else { this.first_of(p.tap) };
    if what == () { sound("no"); return; }
    this.does(what, at);
    this.settle();
}
fn use_on(item, id) { this.pick = item; this.touch(id); }

// The next thing to do, as its place in the list of steps
fn next_step(room) { for i in 0..room.steps.len() { if this.fits_now(room.steps[i][0]) { return i; } } -1 }
fn hint_now() {
    if this.leaving > 0.0 { return; }
    let room = this.room_data();
    let at = this.next_step(room);
    if at < 0 { return; }
    this.pick = "";
    if at != this.step { this.step = at; this.tip = 0; }
    let s = room.steps[at];
    this.paper = ""; this.held = "";
    this.tip += 1;
    this.helps += 1;
    sound("hint");
    if this.tip < 3 { this.say_it(s[this.tip]); return; }
    this.tip = 0;
    this.step = -1;
    for act in s[3].split("; ") { this.act_out(act); }
}
// What a hint shows: "tap x", "use key x", or "till a=2 tap x". It looks at the right place first.
fn act_out(act) {
    let w = act.split(" ");
    if this.leaving > 0.0 { return; }
    let id = w[w.len() - 1];
    let p = this.part_named(id);
    if p == () { return; }
    if this.place != p.see { this.look_near(p.see); }
    switch w[0] {
        "tap" => { this.pick = ""; this.touch(id); }
        "use" => this.use_on(w[1], id),
        // (The crane goes toward a place from either side)
        "till" if w[2] == "crane" => { this.pick = ""; let to = parse_int(w[1].sub_string(3)); for i in 0..4 { if this.val("cx") < to { this.touch("cright"); } if this.val("cx") > to { this.touch("cleft"); } } }
        "till" if w[2] == "arrows" => { this.pick = ""; for way in ["padl", "padu", "padu", "padl"] { this.touch(way); } if !this.fits_now(w[1]) { for way in ["padd", "padl", "padu", "padu", "padl"] { this.touch(way); } } }
        "maze" => { this.pick = ""; for way in slides_from(this.val("k")) { this.touch(["kup", "kright", "kdown", "kleft"][way]); } }
        "till" => { this.pick = ""; for i in 0..14 { if this.fits_now(w[1]) { break; } this.touch(id); } }
        _ => {}
    }
}

fn leave_room() {
    let id = "" + this.n;
    let stars = this.earned();
    this.best[id] = max(this.best[id] ?? 0, stars);
    this.screen = "end";
    this.leaving = 0.0;
    if this.n == room_count() { this.tell("end"); }
    fireworks(["gold", "hero"], 0.5);
    sound("won");
}
fn reached() { let n = 1; while n < room_count() && (this.best["" + n] ?? 0) > 0 { n += 1; } n }

/* ---- What can be pressed ---- */

fn high() { 1.6 }
fn bag_box(i) { let n = max(this.bag.len(), 1); let w = min(0.155, 0.9 / n); #{ x: 0.5 - n * w / 2.0 + i * w + 0.004, y: 1.425, w: w - 0.008, h: 0.148 } }
fn map_doors() { let all = []; for i in 0..12 { all.push([0.2 + (i % 3) * 0.3, 0.385 + (i / 3) * 0.323]); } all }

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.screen == "map" {
        let all = [];
        let n = this.reached();
        let at = map_doors();
        for i in 0..n { let s = this.best["" + (i + 1)] ?? 0; all.push(#{ id: "door" + (i + 1), x: at[i][0] - 0.135, y: at[i][1] - 0.15, w: 0.27, h: 0.3, label: content("names")[i] + if s > 0 { ", " + s + " of 3 stars" } else { "" } }); }
        all.push(#{ id: "clock", x: 0.83, y: 0.045, w: 0.14, h: 0.12, label: if this.clock { "Hide the clock" } else { "Show a clock" } });
        return all;
    }
    if this.screen == "end" { return card_spots(this.end_buttons()); }
    if this.leaving > 0.0 { return []; }
    if this.paper != "" { return [#{ id: "close", x: 0.0, y: 0.0, w: 1.0, h: 1.6, label: "Put it down" }]; }
    if this.held != "" { return [#{ id: "close", x: 0.3, y: 1.42, w: 0.4, h: 0.13, label: "Put it away" }]; }
    let all = [];
    let c = this.aim();
    set_camera(c);
    for h in this.here {
        if this.place == "" && h.w < 4 && cos((c.turn - wall_how(h.w).turn) / 57.29578) < 0.16 { continue; }
        if h.flat != () { let f = h.flat; all.push(#{ id: h.id, x: f[0], y: f[1], w: f[2], h: f[3], label: h.label, drag: true, far: 0.0, flat: true }); continue; }
        let p = on_screen(h.at[0], h.at[1], h.at[2]);
        if p == () { continue; }
        let s = 1.0 / (0.728 * p.far);
        let w = max(h.wide * s, 0.115);
        let k = max(h.high * s, 0.115);
        if p.x < -0.02 || p.x > 1.02 || p.y < 0.1 || p.y > 1.42 { continue; }
        all.push(#{ id: h.id, x: p.x - w / 2.0, y: p.y - k / 2.0, w: w, h: k, label: h.label, drag: true, far: p.far + if this.place == "" && h.w == 4 { 50.0 } else { 0.0 } });
    }
    // (What's nearer is on top, but nothing in the middle of the floor covers a wall)
    all.sort(|a, b| if a.far > b.far { -1 } else if a.far < b.far { 1 } else { 0 });
    all.push(#{ id: "back", x: 0.025, y: 0.025, w: 0.13, h: 0.1, label: if this.place == "" { "All rooms" } else { "Step back" } });
    all.push(#{ id: "hint", x: 0.845, y: 0.025, w: 0.13, h: 0.1, label: ["Hint: a nudge", "Hint: a clue", "Hint: show me"][min(this.tip, 2)] });
    if this.place == "" { all.push(#{ id: "left", x: 0.025, y: 1.27, w: 0.13, h: 0.12, label: "Turn the room left" }); all.push(#{ id: "right", x: 0.845, y: 1.27, w: 0.13, h: 0.12, label: "Turn the room right" }); }
    for i in 0..this.bag.len() { let b = this.bag_box(i); b.id = "bag " + this.bag[i]; b.label = item_name(this.bag[i]) + if this.pick == this.bag[i] { ", in hand" } else { "" }; b.drag = true; all.push(b); }
    if this.pick != "" { all.push(#{ id: "turn it", x: 0.36, y: 1.305, w: 0.28, h: 0.1, label: "Look at it" }); }
    all
}
fn end_buttons() { if this.n < room_count() { [["next", "Next Room"], ["again", "Again"], ["map", "Doors"]] } else { [["map", "All Doors"], ["again", "Again"]] } }

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.screen == "map" {
        sound("tap");
        if id == "clock" { this.clock = !this.clock; return "keep"; }
        this.begin(parse_int(id.sub_string(4)));
        return "keep";
    }
    if this.screen == "end" { sound("tap"); switch id { "next" => this.begin(this.n + 1), "again" => this.begin(this.n), _ => { this.screen = "map"; } } return "keep"; }
    switch id {
        "close" => { this.paper = ""; this.held = ""; sound("tap"); }
        "back" => if this.place == "" { this.screen = "map"; sound("tap"); } else { this.step_back(); },
        "hint" => this.hint_now(),
        "left" => { this.turn = ((this.turn - 45.0) / 45.0).round() * 45.0; sound("tap"); }
        "right" => { this.turn = ((this.turn + 45.0) / 45.0).round() * 45.0; sound("tap"); }
        "turn it" => { this.held = this.pick; this.held_at = [-25.0, 12.0, 0.0]; this.pick = ""; sound("tap"); }
        _ => if id.starts_with("bag ") { let it = id.sub_string(4); if this.pick == it { this.pick = ""; } else { this.pick = it; this.say_it(item_says(it)); } sound("tap"); } else { this.touch(id); }
    }
    "keep"
}
// A thing from the bag dropped where it's needed. Anything else that's dragged turns the room
fn on_drop(id, over) {
    if this.screen != "room" || this.leaving > 0.0 { return "keep"; }
    if id.starts_with("bag ") { let it = id.sub_string(4); if over != "" && !over.starts_with("bag ") && !["back", "hint", "left", "right", "turn it"].contains(over) && this.place != "" { this.use_on(it, over); } this.slide = 0.0; return "keep"; }
    this.swing();
    "keep"
}
fn swing() { if this.place == "" { this.turn -= this.slide * 200.0; } this.slide = 0.0; }
fn on_press(x, y) { if this.screen != "room" { return false; } this.press = [x, y]; "keep" }
fn on_move(x, y) {
    if this.press == () { return false; }
    let dx = x - this.press[0];
    let dy = y - this.press[1];
    this.press = [x, y];
    if this.held != "" { this.held_at = turn_by(this.held_at, dx * 260.0, dy * 260.0, 0.0); return "keep"; }
    if this.place == "" { this.turn -= dx * 200.0; this.tilt = limit(this.tilt + dy * 60.0, 14.0, 52.0); }
    else { this.lean = [limit(this.lean[0] - dx * 60.0, -24.0, 24.0), limit(this.lean[1] + dy * 40.0, -10.0, 22.0)]; }
    "keep"
}
fn on_release(x, y) { this.press = (); "keep" }
fn on_key(key) {
    if this.talk_key(key) { return "keep"; }
    if this.screen != "room" { return false; }
    if this.held != "" && ["q", "e"].contains(key) { this.held_at = turn_by(this.held_at, if key == "q" { -45.0 } else { 45.0 }, 0.0, 0.0); return "keep"; }
    if this.paper != "" || this.held != "" { if key == "Backspace" || key == "Escape" { return this.on_spot("close"); } return false; }
    switch key {
        "q" => if this.place == "" { this.on_spot("left") } else { false },
        "e" => if this.place == "" { this.on_spot("right") } else { false },
        "h" => this.on_spot("hint"),
        "x" => if this.pick != "" { this.on_spot("turn it") } else { false },
        "Backspace" | "Escape" => if this.place != "" { this.on_spot("back") } else { false },
        _ => false
    }
}

fn nearer(now, to, seconds, pace) { if abs(now - to) < 0.003 { to } else { now + (to - now) * min(seconds * pace, 1.0) } }
fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if (this.press != () || this.slide != 0.0) && drag() == () && fingers().len() == 0 { this.press = (); this.slide = 0.0; }
    if this.talk_frame(seconds) { return true; }
    if this.screen != "room" { return false; }
    let d = drag();
    if d != () && !d.id.starts_with("bag ") { this.slide = d.dx; }
    this.since += seconds;
    this.took = max(this.took - seconds * 2.0, 0.0);
    if this.paper == "" { this.time += seconds; }
    let to = this.aim();
    to.turn -= if this.place == "" { this.slide * 200.0 } else { 0.0 };
    if this.cam == () { this.cam = to; this.cam.far = to.far + 4.0; }
    let c = this.cam;
    let quick = if this.press != () || this.slide != 0.0 { 22.0 } else { 7.0 };
    for k in ["x", "y", "z", "turn", "tilt", "far"] { c[k] = nearer(c[k], to[k], seconds, quick); }
    this.cam = c;
    let far = distance(this.me[0], this.me[1], this.to[0], this.to[1]);
    if far > 0.01 { let s = min(seconds * 3.4, far) / far; this.me = [this.me[0] + (this.to[0] - this.me[0]) * s, this.me[1] + (this.to[1] - this.me[1]) * s]; }
    if this.leaving > 0.0 {
        this.leaving += seconds;
        let g = this.way_here(); let out = world(g[0], g[1], 0.0, if this.leaving > 1.1 { -0.95 } else { 2.1 }); this.to = [out[0], out[2]];
        if this.leaving > 2.6 { this.leave_room(); }
    }
    true
}
/* ---- The demo ---- */

// Only rooms the player got out of are shown, so nothing is given away. With none yet, it's how the first one begins
fn watch_own() { let all = []; for i in 1..=room_count() { if (this.best["" + i] ?? 0) > 0 { all.push(i); } } all }
fn watch_start(done) {
    this.taste = done.len() == 0;
    this.hush(); this.begin(if this.taste { 1 } else { done[random(done.len())] }); this.hush();
}
// The steps of a hint, one press at a time, each with its clue first
fn next_press() {
    if this.screen == "end" { if this.end_seen != true { this.end_seen = true; return ["wait", 3.0]; } return "next"; }
    if this.leaving > 0.0 || this.rolling() < 3.0 { return (); }
    if this.paper != "" || this.held != "" { if this.reads != true { this.reads = true; return ["wait", 2.4]; } return #{ act: ["spot", "close"], aim: 0.3, rest: 0.4 }; }
    this.reads = false;
    if this.end_seen == () { this.end_seen = false; return ["wait", 2.6]; }
    let room = this.room_data(); let at = this.next_step(room);
    if at < 0 { return "next"; }
    if this.taste && at > 3 { if this.end_seen != true { this.end_seen = true; this.say_it("And then? Come in and find out!"); return ["wait", 4.0]; } return "next"; }
    if this.todo == () || this.todo[0] != at { this.todo = [at]; this.say_it(room.steps[at][2]); return ["wait", 1.0 + room.steps[at][2].len() * 0.022]; }
    if this.todo.len() == 1 { for act in room.steps[at][3].split("; ") { if act.ends_with("arrows padl") { this.todo += ["tap padl", "tap padu", "tap padu", "tap padl"]; } else { this.todo.push(act); } } }
    let w = this.todo[1].split(" "); let id = w[w.len() - 1]; let item = "";
    switch w[0] {
        "till" => {
            if this.fits_now(w[1]) { this.todo.remove(1); return ["wait", 0.1]; }
            if w[2] == "crane" { id = if this.val("cx") < parse_int(w[1].sub_string(3)) { "cright" } else { "cleft" }; }
        }
        "maze" => { let ways = slides_from(this.val("k")); if ways.len() == 0 { return "next"; } id = ["kup", "kright", "kdown", "kleft"][ways[0]]; }
        "use" => { item = w[1]; }
        _ => {}
    }
    let part = this.part_named(if w[0] == "maze" { "kup" } else { id }); let all = []; for s in this.spots() { all.push(s.id); }
    // What was pressed and changed nothing, as when something else lies over it, is done without a finger
    let now = id + item + this.place + this.turn + this.v.to_json() + this.bag.len(); let again = this.did == now; this.did = now;
    if this.place != part.see {
        if this.place != "" { return #{ act: ["spot", "back"], aim: 0.35, rest: 0.6 }; }
        let to = this.wall(this.place_named(part.see).w); let by = if to == 4 { 0.0 } else { (wall_how(to).turn - this.turn + 900.0) % 360.0 - 180.0 };
        if abs(by) > 30.0 && !again { return #{ act: ["spot", if by > 0.0 { "right" } else { "left" }], aim: 0.3, rest: 0.45 }; }
        if all.contains(part.see) && !again { return #{ act: ["spot", part.see], aim: 0.6, rest: 1.0 }; }
        this.look_near(part.see); this.settle(); return ["wait", 1.0];
    }
    if w[0] != "till" && w[0] != "maze" { this.todo.remove(1); }
    if !all.contains(id) || again && w[0] == "till" { if item != "" { this.use_on(item, id); } else { this.pick = ""; this.touch(id); } return ["wait", 0.6]; }
    if item != "" { return #{ act: ["carry", "bag " + item, id], aim: 0.8, rest: 0.9 }; }
    #{ act: ["spot", id], aim: if w[0] == "till" { 0.3 } else { 0.6 }, rest: if w[0] == "till" { 0.3 } else { 0.8 } }
}

fn finished() { false }
fn status() { if this.screen == "room" && this.clock { minutes(this.time) } else { "" } }

/* ---- What follows from how a room stands ---- */

fn work_out() { switch this.n { 2 => this.work2(), 3 => this.work3(), 4 => this.work4(), 5 => this.work5(), 6 => this.work6(), 7 => this.work7(), 8 => this.work8(), 9 => this.work9(), 10 => this.work10(), 11 => this.work11(), 12 => this.work12(), _ => {} } }

/* ---- Solid parts ---- */

// Boxes, eggs, posts, and rods, whose y is where they stand (a rod's is its middle)
fn bx(x, y, z, w, h, d, c) { solid_block(#{ x: x, y: y + h / 2.0, z: z, w: w, h: h, d: d, round: min(min(w, h), d) * 0.16, color: c }); }
fn bx(x, y, z, w, h, d, c, look) { solid_block(#{ x: x, y: y + h / 2.0, z: z, w: w, h: h, d: d, round: min(min(w, h), d) * 0.1, color: c, look: look }); }
fn tip(x, y, z, w, h, d, c, look, turn, tilt, roll) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, round: min(min(w, h), d) * 0.1, color: c, look: look, turn: turn, tilt: tilt, roll: roll }); }
fn egg(x, y, z, w, h, d, c) { solid_ball(#{ x: x, y: y + h / 2.0, z: z, w: w, h: h, d: d, color: c }); }
fn egg(x, y, z, w, h, d, c, look) { solid_ball(#{ x: x, y: y + h / 2.0, z: z, w: w, h: h, d: d, color: c, look: look }); }
fn can(x, y, z, w, h, top, c) { solid_can(#{ x: x, y: y + h / 2.0, z: z, w: w, h: h, top: top, round: min(w, h) * 0.08, color: c }); }
fn can(x, y, z, w, h, top, c, look) { solid_can(#{ x: x, y: y + h / 2.0, z: z, w: w, h: h, top: top, round: min(w, h) * 0.06, color: c, look: look }); }
fn rod(x, y, z, w, long, c, tilt, roll) { solid_can(#{ x: x, y: y, z: z, w: w, h: long, round: w * 0.3, color: c, tilt: tilt, roll: roll }); }
// A hollow box with its foot at 0, so there's room in it once its lid is up, and bands down its front and back
fn open_box(x, z, w, h, d, c, look, bands, band) {
    let t = 0.08; let dark = dim(c, 0.62);
    for s in [-1, 1] { bx(x, 0.0, z + s * (d - t) / 2.0, w, h, t, c, look); bx(x + s * (w - t) / 2.0, 0.0, z, t, h, d - 0.02, c, look); }
    bx(x, 0.02, z, w - t, h * 0.5, d - t, dark);
    for b in bands { for s in [-1, 1] { bx(b, -0.01, z + s * (d / 2.0 - 0.01), 0.16, h + 0.03, 0.07, band); } }
}
// An arched lid with its hinge at 0, made of staves: from below it's a dark lining with a rim
fn arched_lid(x, w, d, c, look, bands, band) {
    let r = d / 2.0; let n = 9; let t = 0.07;
    let row = |x, w, r, t, c, look| { for i in 0..n { let a = 180.0 * (i + 0.5) / n; let to = a / 57.29578; solid_block(#{ x: x, y: sin(to) * (r - t / 2.0), z: d / 2.0 + cos(to) * (r - t / 2.0), w: w, h: t, d: 2.0 * r * 0.1763 * 1.04, round: 0.012, color: c, look: look, tilt: 90.0 - a }); } };
    row.call(x, w, r, t, c, look);
    for b in bands { row.call(b, 0.16, r + 0.025, 0.05, band, "plain"); }
    for s in [-1, 1] { for i in 0..6 { let y = r * i / 6.0 * 0.95; let top = y + r / 6.0; let half = sqrt(max(r * r * 0.95 - top * top, 0.002)); bx(x + s * (w / 2.0 - 0.045), y, r, 0.05, r / 6.0 + 0.004, half * 2.0, c, look); } }
    bx(x, 0.02, r, w - 0.1, 0.05, d - 0.12, dim(c, 0.62));
}
// A round plate that faces the room, and a ring made of beads or bolts
fn plate(x, y, z, w, thick, c) { solid_can(#{ x: x, y: y, z: z, w: w, h: thick, round: thick * 0.3, color: c, tilt: 90 }); }
fn plate(x, y, z, w, thick, c, look) { solid_can(#{ x: x, y: y, z: z, w: w, h: thick, round: thick * 0.3, color: c, tilt: 90, look: look }); }
fn bolts(x, y, z, w, n, s, c) { for i in 0..n { let a = i * 6.28318 / n; solid_ball(#{ x: x + sin(a) * w / 2.0, y: y + cos(a) * w / 2.0, z: z, w: s, h: s, d: s * 0.7, color: c }); } }
fn hoop(x, y, z, w, thick, c) { let n = 16; for i in 0..n { let a = i * 6.28318 / n; solid_can(#{ x: x + sin(a) * w / 2.0, y: y + cos(a) * w / 2.0, z: z, w: thick, h: w * 3.35 / n, round: thick * 0.4, color: c, roll: a * 57.29578 + 90.0 }); } }
fn hoop(x, y, z, w, thick, c, look) { let n = 16; for i in 0..n { let a = i * 6.28318 / n; solid_can(#{ x: x + sin(a) * w / 2.0, y: y + cos(a) * w / 2.0, z: z, w: thick, h: w * 3.35 / n, round: thick * 0.4, color: c, roll: a * 57.29578 + 90.0, look: look }); } }
fn cog(x, y, z, w, thick, n, c, a0) {
    plate(x, y, z, w, thick, c);
    plate(x, y, z + thick * 0.4, w * 0.72, thick * 0.5, mix(c, "#000000", 0.22));
    plate(x, y, z + thick * 0.6, w * 0.26, thick * 0.6, mix(c, "#ffffff", 0.35));
    for i in 0..n { let a = i * 6.28318 / n + a0; solid_block(#{ x: x + sin(a) * w * 0.53, y: y + cos(a) * w * 0.53, z: z, w: w * 2.0 / n, h: w * 0.16, d: thick * 0.92, round: thick * 0.12, color: c, roll: a * 57.29578 }); }
}
fn dim(c, much) { mix(c, "#000000", much) }

// A model set down on a wall, in that wall's own places, and its flat marks, which are only drawn from near
fn put(w, name, x, y, z, how) {
    let at = world(w, x, y, z);
    how.x = at[0]; how.y = at[1]; how.z = at[2]; how.turn = (how.turn ?? 0.0) + wall_how(w).turn;
    solid_model(name, how);
}
fn put(w, name, x, y, z) { put(w, name, x, y, z, #{}); }
fn spot_on(w, x, y, z) { let at = world(w, x, y, z); on_screen(at[0], at[1], at[2]) }
// (A mark lies on its wall: from the side it's narrower and leans, as the wall does)
fn mark(w, x, y, z, name, size, color) { mark(w, x, y, z, name, size, color, 0.0); }
fn mark(w, x, y, z, name, size, color, degrees) {
    let p = spot_on(w, x, y, z); if p == () || p.far < 0.5 { return; }
    let s = size / (0.728 * p.far);
    let l = spot_on(w, x - 0.05, y, z); let r = spot_on(w, x + 0.05, y, z); let t = spot_on(w, x, y + 0.05, z); let b = spot_on(w, x, y - 0.05, z);
    if l == () || r == () || t == () || b == () || degrees != 0.0 { plain_sign(name, p.x - s / 2.0, p.y - s / 2.0, s, s, color, degrees); return; }
    let across = [r.x - l.x, r.y - l.y]; let wide = hypot(across[0], across[1]); if wide < 0.0001 { return; }
    let w2 = size * wide * 10.0; let h2 = size * abs(across[0] * (b.y - t.y) - across[1] * (b.x - t.x)) / wide * 10.0;
    plain_sign(name, p.x - w2 / 2.0, p.y - h2 / 2.0, w2, h2, color, atan(across[1], across[0]) * 57.29578);
}
// On the front of a ring that turns, whose middle is at `z`: where it's seen best from a little above
fn ring_mark(w, x, y, z, size, name, long) { mark(w, x, y + size * 0.17 * 0.3, z + size * 0.17 * 0.96, name, long, "ink"); }
fn words_on(w, x, y, z, words, size, color) { let p = spot_on(w, x, y, z); if p == () || p.far < 0.5 { return; } text(words, p.x, p.y, size / (0.728 * p.far), color); }

/* ---- Things for the bag, each about 1 across around its middle ---- */

fn metal() { "#e8b04a" }
fn key_shape(c, bits) {
    hoop(-0.3, 0.0, 0.0, 0.34, 0.1, c);
    rod(0.12, 0.0, 0.0, 0.1, 0.62, c, 0, 90);
    for i in 0..bits.len() { bx(0.18 + i * 0.11, -0.05 - bits[i] * 0.07, 0.0, 0.075, 0.05 + bits[i] * 0.07, 0.07, c); }
}
fn draw_item(id, how) { if model("item " + id) { build_item(id); end_model(); } solid_model("item " + id, how); }

// The place in the scene that's seen at a place in the view, so far from the camera
fn before_camera(c, x, y, far) {
    let a = c.turn / 57.29578; let b = c.tilt / 57.29578;
    let ex = c.x + sin(a) * cos(b) * c.far; let ey = c.y + sin(b) * c.far; let ez = c.z + cos(a) * cos(b) * c.far;
    let dx = (x - 0.5) * 0.728 * far; let dy = (0.8 - y) * 0.728 * far;
    [ex - sin(a) * cos(b) * far + cos(a) * dx - sin(a) * sin(b) * dy, ey - sin(b) * far + cos(b) * dy, ez - cos(a) * cos(b) * far - sin(a) * dx - cos(a) * sin(b) * dy]
}
fn draw_bag(c) {
    let d = drag();
    let n = this.bag.len();
    if n == 0 { return; }
    // (A shelf that stands before the camera, behind what lies on it, so none of it shades the room)
    no_shadows();
    let deep = c.far * 0.34;
    let first = this.bag_box(0);
    let mid = before_camera(c, 0.5, first.y + first.h / 2.0, deep);
    let one = 0.728 * deep;
    solid_block(#{ x: mid[0], y: mid[1], z: mid[2], turn: c.turn, tilt: 0.0 - c.tilt, w: (first.w * n + 0.05) * one, h: (first.h + 0.012) * one, d: 0.02 * one, round: 0.012 * one, color: "#8f84e0" });
    for i in 0..n {
        let id = this.bag[i];
        let b = this.bag_box(i);
        let x = b.x + b.w / 2.0; let y = b.y + b.h / 2.0;
        let far = c.far * 0.28;
        let on = this.pick == id;
        if on { y -= 0.012; }
        let size = 0.118;
        if d != () && d.id == "bag " + id { x += d.dx; y += d.dy; size = 0.16; }
        let at = before_camera(c, x, y, far);
        draw_item(id, #{ x: at[0], y: at[1], z: at[2], turn: c.turn - 24.0 + wave(if on { 2.6 } else { 0.7 }, i) * 14.0, tilt: 6.0 - c.tilt, size: size * 0.728 * far });
    }
}

/* ---- The rooms' shells ---- */

fn land_look() {
    [#{ floor: "#2c7f86", floor2: "#25707a", wall: "#3f9aa0", trim: "#d9a441", dark: "#1f5560", sky: "#0b3a4e", low: "#1a6d80" },
     #{ floor: "#8a5aa8", floor2: "#7a4b98", wall: "#4f7fb8", trim: "#e0a93a", dark: "#3c3a7c", sky: "#2a2260", low: "#e08aa0" },
     #{ floor: "#7fc4ee", floor2: "#6bb3e4", wall: "#a9ddf8", trim: "#ffffff", dark: "#3f86c4", sky: "#1d4c8f", low: "#8ad0f5" },
     #{ floor: "#4d5fc0", floor2: "#dfe6ff", wall: "#6f63cf", trim: "#ffc83d", dark: "#37307f", sky: "#1f1550", low: "#7b4fc0" }][land_of(this.n)] + if this.n == 12 && this.val("m") > 0 { #{ floor: "#c0507f", floor2: "#ffe6f0", wall: "#d0608a", dark: "#7a2f5a", sky: "#4a1540", low: "#d0607a" } } else { #{} }
}
// Each room's way out: its wall, the middle of the opening, its foot, how high and wide it is, and whether it's round
fn way_out(n) { [[0, 0.0, 0.42, 2.06, 2.06, true], [1, 1.5, 0.0, 2.6, 1.76, false], [2, 1.4, 0.0, 2.7, 1.62, false], [1, 0.0, 0.4, 1.72, 1.42, false], [0, 2.2, 0.0, 2.5, 1.04, false], [2, 1.75, 0.45, 1.8, 1.8, true], [3, 0.0, 0.0, 2.64, 1.86, false], [0, 1.32, 0.0, 2.52, 1.74, false], [2, 0.9, 0.0, 2.8, 1.98, false], [0, 1.72, 0.0, 2.6, 1.42, false], [3, 1.3, 0.0, 2.8, 1.66, false], [2, -1.0, 0.0, 2.8, 1.66, false]][n - 1] }
// The way out where it stands now: the last room's is the other way round in its other half
fn way_here() { let g = way_out(this.n); g[1] = this.side(g[1]); g }
fn opened() { this.leaving > 0.4 || this.screen == "end" }
// A box of the wall, without the part of it that's in the opening
fn cut(g, x, y, z, w, h, d, c) { cut(g, x, y, z, w, h, d, c, "plain"); }
fn cut(g, x, y, z, w, h, d, c, look) {
    if g == () { bx(x, y, z, w, h, d, c, look); return; }
    let l = g[1] - g[4] / 2.0; let r = g[1] + g[4] / 2.0; let b = g[2]; let t = g[2] + g[3];
    let x0 = x - w / 2.0; let x1 = x + w / 2.0; let y1 = y + h;
    if x1 <= l || x0 >= r || y1 <= b || y >= t { bx(x, y, z, w, h, d, c, look); return; }
    if x0 < l - 0.02 { bx((x0 + l) / 2.0, y, z, l - x0, h, d, c, look); }
    if x1 > r + 0.02 { bx((x1 + r) / 2.0, y, z, x1 - r, h, d, c, look); }
    let m0 = max(x0, l); let m1 = min(x1, r);
    if y1 > t + 0.02 { bx((m0 + m1) / 2.0, t, z, m1 - m0, y1 - t, d, c, look); }
    if y < b - 0.02 { bx((m0 + m1) / 2.0, y, z, m1 - m0, b - y, d, c, look); }
}
// A slat of a door that rolls up: it draws back into the wall, then goes up out of sight in it
fn put_slat(w, name, x, y, z, up, top) { if y + up < top - 0.02 { put(w, name, x, y + up, z - min(up, z + 0.17)); } }
// How thick the wall is around the opening, and where it leads. X is from the opening's middle, and Z goes away below 0
fn build_way(n, l, g) {
    let w = g[4]; let b = g[2]; let h = g[3]; let land = land_of(n);
    if g[5] {
        let r = w / 2.0;
        for i in 0..20 { let a = i * 0.314159; solid_block(#{ x: sin(a) * (r + 0.23), y: b + r + cos(a) * (r + 0.23), z: -0.12, w: 0.5, h: 0.48, d: 0.44, round: 0.03, color: if land == 0 { "#24606b" } else { "#2c1f55" }, roll: a * 57.29578 }); }
    } else {
        for s in [-1, 1] { bx(s * (w / 2.0 + 0.03), b, -0.14, 0.12, h, 0.46, dim(l.trim, 0.12)); }
        bx(0.0, b + h - 0.06, -0.14, w + 0.16, 0.12, 0.46, dim(l.trim, 0.12)); bx(0.0, b - 0.06, -0.14, w, 0.1, 0.46, dim(l.trim, 0.25));
    }
    let deep = 2.7; let wide = w + 0.9; let mid = -0.3 - deep / 2.0; let end = -0.3 - deep;
    if n == 12 {
        // Out at last: a path over the grass, under the night sky
        bx(0.0, b - 0.4, -2.9, 7.0, 0.36, 5.4, "#4fae6a", "grass"); solid_block(#{ x: 0, y: 3.4, z: -5.7, w: 12, h: 9, d: 0.1, round: 0.0, color: "#2b2370" });
        for i in 0..6 { solid_can(#{ x: sin(i * 1.1) * 0.22, y: b - 0.02, z: -0.55 - i * 0.72, w: 0.9 - i * 0.05, h: 0.08, round: 0.03, color: "#e9dcf5" }); }
        for q in [[-1.6, -4.9, 3.4], [1.5, -5.1, 4.2]] { solid_ball(#{ x: q[0], y: 0, z: q[1], w: q[2], h: 1.7, d: 1.0, color: "#3f9a68", look: "grass" }); }
        for i in 0..12 { solid_ball(#{ x: -1.9 + (i * 7 % 12) * 0.35, y: 1.3 + luck(i + 2) * 2.2, z: -5.6, size: 0.05 + luck(i) * 0.06, color: "#ffffff", look: "glow" }); }
        solid_ball(#{ x: -0.35, y: 2.2, z: -5.5, w: 0.7, h: 0.7, d: 0.1, color: "#fff0b8", look: "glow" });
        for s in [-1, 1] { rod(s * 0.62, 0.6, -2.1, 0.08, 1.2, "#6a5ab0", 0, 0); egg(s * 0.62, 1.16, -2.1, 0.28, 0.32, 0.28, "#ffd36a", "glow"); for i in 0..3 { solid_ball(#{ x: s * (0.68 + i * 0.16), y: 0.12, z: -0.95 - i * 0.4, size: 0.17, color: ["#ff9ac8", "#ffffff", "#ffd23f"][i] }); } }
        return;
    }
    // A hall: its floor, its sides, and its end
    for i in 0..4 { bx(0.0, b - 0.12, -0.3 - deep * (i + 0.5) / 4.0, wide, 0.12, deep / 4.0 - 0.03, if i % 2 == 0 { l.floor } else { l.floor2 }, if land == 1 { "wood" } else { "plain" }); }
    let side = mix(l.wall, "#ffffff", 0.08);
    for s in [-1, 1] { bx(s * (wide / 2.0 + 0.06), b - 0.1, mid, 0.14, 3.2 - b, deep, side); bx(s * (wide / 2.0 - 0.03), b, mid, 0.08, 0.2, deep, l.dark); }
    if n == 3 {
        // Up to the deck, where it's day
        for i in 0..6 { bx(0.0, b, -1.35 - i * 0.28, wide, 0.24 * (i + 1), 0.3, if i % 2 == 0 { "#58b0b4" } else { "#4a9da2" }); bx(0.0, b + 0.24 * (i + 1) - 0.03, -1.22 - i * 0.28, wide, 0.05, 0.06, l.trim); }
        bx(0.0, 1.3, end - 0.1, wide, 2.2, 0.1, "#58b8f0", "glow"); solid_ball(#{ x: 0.3, y: 2.35, z: end, w: 0.5, h: 0.5, d: 0.08, color: "#fff3a8", look: "glow" });
        for i in 0..3 { solid_ball(#{ x: -0.6 + i * 0.26, y: 1.86 + (i % 2) * 0.1, z: end, w: 0.5, h: 0.26, d: 0.1, color: "#ffffff", look: "glow" }); }
        for s in [-1, 1] { rod(s * (wide / 2.0 - 0.12), 1.6, -2.1, 0.08, 2.1, l.trim, -49, 0); }
        return;
    }
    bx(0.0, b - 0.1, end, wide + 0.2, 3.2 - b, 0.14, l.wall); bx(0.0, b, end + 0.08, wide, 0.2, 0.08, l.dark);
    if land == 0 {
        // Ribs, pipes, and a round window on the sea
        for i in 0..2 { for s in [-1, 1] { bx(s * (wide / 2.0 - 0.06), b, -1.0 - i * 1.1, 0.16, 2.8 - b, 0.2, l.trim); } }
        for s in [-1, 1] { rod(s * (wide / 2.0 - 0.1), 2.0, mid, 0.12, deep, "#c8584a", 90, 0); }
        let x = if n == 1 { 0.0 } else { -0.3 };
        plate(x, 1.5, end + 0.1, 1.0, 0.1, "#36b0d8", "glow"); hoop(x, 1.5, end + 0.14, 1.02, 0.14, l.trim); solid_ball(#{ x: x + 0.1, y: 1.42, z: end + 0.17, w: 0.34, h: 0.2, d: 0.06, color: "#ffb04a" }); solid_can(#{ x: x - 0.12, y: 1.42, z: end + 0.17, w: 0.16, h: 0.16, d: 0.05, top: 0.0, round: 0.0, color: "#ff8a3a", roll: 90 });
        if n == 2 { for s in [-1, 1] { rod(0.62 + s * 0.2, 1.4, end + 0.3, 0.07, 2.8, l.trim, 0, 0); } for i in 0..7 { rod(0.62, 0.3 + i * 0.36, end + 0.3, 0.06, 0.4, l.trim, 0, 90); } }
    }
    if land == 1 {
        // A stair that climbs along the back, a lantern, and a rug
        bx(0.0, b, mid, w * 0.62, 0.03, deep - 0.3, "#c8584a"); bx(0.0, b + 0.01, mid, w * 0.46, 0.03, deep - 0.5, "#e8806a");
        for i in 0..5 { let k = wide / 5.0; bx(-wide / 2.0 + k * (i + 0.5), b, end + 0.42, k, 0.22 * (i + 1), 0.66, if i % 2 == 0 { "#a874d6" } else { "#9a68c8" }, "wood"); }
        for i in 0..5 { let k = wide / 5.0; rod(-wide / 2.0 + k * (i + 0.5), b + 0.22 * (i + 1) + 0.24, end + 0.78, 0.05, 0.48, l.trim, 0, 0); }
        rod(0.0, b + 1.16, end + 0.78, 0.08, hypot(wide * 0.8, 0.88), l.trim, 0, 90.0 - atan(0.88, wide * 0.8) * 57.29578);
        rod(-w * 0.2, 2.5, -1.7, 0.04, 1.2, l.trim, 0, 0); can(-w * 0.2, 1.5, -1.7, 0.3, 0.38, 0.8, "#ffd98a", "glow"); can(-w * 0.2, 1.86, -1.7, 0.36, 0.12, 0.3, l.trim);
    }
    if land == 2 {
        // Snow at its foot, icicles, and an arched window on the hills
        for i in 0..4 { let s = if i % 2 == 0 { 1 } else { -1 }; solid_ball(#{ x: s * (wide / 2.0 - 0.12), y: b, z: -0.9 - i * 0.55, w: 0.6, h: 0.4, d: 0.7, color: "#ffffff" }); }
        bx(0.0, 0.7, end + 0.06, 1.1, 1.0, 0.08, "#ffffff"); plate(0.0, 1.7, end + 0.06, 1.1, 0.08, "#ffffff"); bx(0.0, 0.78, end + 0.1, 0.92, 0.92, 0.06, "#3a6fd0", "glow"); plate(0.0, 1.7, end + 0.1, 0.92, 0.06, "#3a6fd0", "glow");
        for q in [[-0.2, 0.5], [0.2, 0.7]] { solid_can(#{ x: q[0], y: 0.8 + q[1] / 2.0, z: end + 0.15, w: 0.5, h: q[1], d: 0.05, top: 0.0, round: 0.0, color: "#ffffff" }); }
        solid_ball(#{ x: 0.12, y: 1.86, z: end + 0.15, w: 0.2, h: 0.2, d: 0.05, color: "#fff3b8", look: "glow" });
        for s in [-1, 1] { for i in 0..3 { solid_can(#{ x: s * (wide / 2.0 - 0.1), y: 2.4, z: -0.8 - i * 0.7, w: 0.14, h: 0.6 - i * 0.1, top: 0.0, round: 0.0, color: "#e8f9ff", tilt: 180 }); } rod(s * (w / 2.0 - 0.02), b + 0.5, -2.2, 0.07, 1.0, "#3f86c4", 0, 0); egg(s * (w / 2.0 - 0.02), b + 0.96, -2.2, 0.26, 0.3, 0.26, "#ffe08a", "glow"); }
    }
    if land == 3 {
        // A carpet to a tall window full of stars, between candles
        bx(0.0, b, mid, w * 0.6, 0.03, deep, "#d0508a"); for s in [-1, 1] { bx(s * w * 0.27, b + 0.01, mid, 0.06, 0.03, deep, l.trim); }
        bx(0.0, 0.6, end + 0.08, 1.24, 1.9, 0.1, l.trim); bx(0.0, 0.7, end + 0.12, 1.04, 1.7, 0.08, "#241a66"); bx(0.0, 0.7, end + 0.16, 0.06, 1.7, 0.06, l.trim); bx(0.0, 1.5, end + 0.16, 1.04, 0.06, 0.06, l.trim);
        for i in 0..7 { solid_star(#{ x: -0.42 + (i * 3 % 7) * 0.14, y: 0.86 + i * 0.21, z: end + 0.18, w: 0.13, h: 0.13, d: 0.04, color: "#ffe9a8", look: "glow" }); }
        for s in [-1, 1] { rod(s * (w / 2.0 + 0.1), 0.55, -2.3, 0.08, 1.1, l.trim, 0, 0); can(s * (w / 2.0 + 0.1), 1.1, -2.3, 0.15, 0.3, 1.0, "#fff3dc"); egg(s * (w / 2.0 + 0.1), 1.38, -2.3, 0.14, 0.26, 0.14, "#ffb52e", "glow"); if n == 11 { bx(s * (wide / 2.0 - 0.02), 0.9, -1.2, 0.06, 1.1, 0.8, l.trim); bx(s * (wide / 2.0 - 0.06), 1.0, -1.2, 0.06, 0.9, 0.6, "#58d0c0"); } }
    }
}
fn build_shell(l, land, gap) {
    let r = half();
    let high = 3.3;
    // The wall, from its foot, with the room in front of it
    cut(gap, 0.0, -0.3, -0.16, r * 2.0 + 0.62, high + 0.3, 0.3, l.wall);
    cut(gap, 0.0, 0.0, 0.02, r * 2.0, 0.24, 0.12, l.dark);
    cut(gap, 0.0, high - 0.12, -0.1, r * 2.0 + 0.7, 0.2, 0.46, l.trim);
    if land == 0 {
        // Ribs and rivets
        for x in [-2.0, 0.0, 2.0] { if x != 0.0 { cut(gap, x, 0.0, 0.03, 0.22, high, 0.14, dim(l.wall, 0.18)); for i in 0..6 { let y = 0.45 + i * 0.5; if gap == () || abs(x - gap[1]) > gap[4] / 2.0 + 0.05 || y > gap[2] + gap[3] || y < gap[2] { egg(x, y, 0.1, 0.09, 0.09, 0.06, l.trim); } } } }
        rod(0.0, 2.92, 0.12, 0.16, r * 2.0, l.trim, 0, 90); rod(0.0, 2.7, 0.1, 0.09, r * 2.0, "#c8584a", 0, 90);
        for x in [-1.2, 1.2] { plate(x, 2.92, 0.12, 0.28, 0.3, dim(l.trim, 0.2)); }
    }
    if land == 1 { for i in 0..5 { cut(gap, -2.32 + i * 1.16, 0.24, 0.0, 1.1, high - 0.3, 0.06, if i % 2 == 0 { l.wall } else { mix(l.wall, "#ffffff", 0.08) }, "wood"); } for x in [-2.8, 2.8] { cut(gap, x, 0.0, 0.06, 0.26, high, 0.24, l.dark, "wood"); } cut(gap, 0.0, 2.75, 0.06, r * 2.0, 0.2, 0.2, l.dark, "wood"); }
    if land == 2 { for row in 0..4 { for i in 0..5 { let off = if row % 2 == 0 { 0.0 } else { 0.58 }; cut(gap, -2.32 + i * 1.16 + off - 0.29, 0.26 + row * 0.74, 0.02, 1.08, 0.68, 0.12, mix(l.wall, ["#ffffff", "#5fb0ea", "#d8f3ff"][(row * 2 + i) % 3], 0.35)); } } }
    if land == 3 { for row in 0..3 { for i in 0..8 { cut(gap, -2.53 + i * 0.723, 0.26 + row * 0.5, 0.02, 0.68, 0.46, 0.08, if (row + i) % 2 == 0 { "#eaf0ff" } else { "#9fd0ff" }); } } cut(gap, 0.0, 1.76, 0.04, r * 2.0, 0.12, 0.14, l.trim); }
}
fn build_floor(l, land) {
    let r = half();
    solid_block(#{ x: 0, y: -0.36, z: 0, w: r * 2.0 + 0.6, h: 0.6, d: r * 2.0 + 0.6, round: 0.08, color: l.dark });
    if land == 1 { for i in 0..8 { bx(-2.54 + i * 0.725, -0.08, 0.0, 0.7, 0.1, r * 2.0, if i % 2 == 0 { l.floor } else { l.floor2 }, "wood"); } }
    else { let n = if land == 0 { 4 } else { 6 }; let s = r * 2.0 / n; for a in 0..n { for b in 0..n { bx(-r + s * (a + 0.5), -0.08, -r + s * (b + 0.5), s * 0.965, 0.1, s * 0.965, if (a + b) % 2 == 0 { l.floor } else { l.floor2 }); } } }
}
fn draw_shell(c) {
    let land = land_of(this.n);
    let l = this.land_look();
    let name = "shell" + land + if this.n == 12 && this.val("m") > 0 { "m" } else { "" };
    if model(name + "f") { build_floor(l, land); end_model(); }
    solid_model(name + "f", #{ x: 0, y: 0, z: 0 });
    for w in 0..4 {
        if !faces(w, c) { continue; }
        if this.opened() && w == this.way_here()[0] {
            let g = this.way_here(); let way = "way" + this.n;
            if model(name + way) { build_shell(l, land, g); end_model(); }
            put(w, name + way, 0.0, 0.0, 0.0);
            if model(name + way + " hall") { build_way(this.n, l, g); end_model(); }
            put(w, name + way + " hall", g[1], 0.0, 0.0);
            continue;
        }
        if model(name + "w") { build_shell(l, land, ()); end_model(); }
        put(w, name + "w", 0.0, 0.0, 0.0);
    }
}

/* ---- The whole view ---- */

fn draw_people(c) {
    let away = this.leaving > 1.1 || this.screen == "end";
    let dx = this.to[0] - this.me[0]; let dz = this.to[1] - this.me[1];
    let walking = distance(0, 0, dx, dz) > 0.05;
    let turn = if walking { atan(dx, dz) * 57.29578 } else { c.turn };
    // (Up over the foot of a way out that starts above the floor)
    let rise = 0.0;
    if this.opened() { let g = this.way_here(); let front = world(g[0], g[1], 0.0, 0.6); rise = g[2] * limit(1.5 - distance(this.me[0], this.me[1], front[0], front[2]) * 1.6, 0.0, 1.0); let deep = world(g[0], g[1], 0.0, -0.95); if distance(this.me[0], this.me[1], deep[0], deep[2]) < 1.5 { rise = g[2]; } }
    if c.far > 9.0 || away {
        solid_goo(#{ name: "me", x: this.me[0], y: rise + if walking { abs(wave(9.0, 0)) * 0.12 } else { 0.0 }, z: this.me[1], size: 0.82, color: "hero", turn: turn, mood: if this.leaving > 0.0 { "joy" } else { "happy" } });
    }
}
fn build_duck() { egg(0.0, 0.0, -0.05, 0.62, 0.42, 0.72, "#ffd02e"); egg(0.0, 0.3, 0.16, 0.4, 0.4, 0.4, "#ffd02e"); solid_ball(#{ x: 0.0, y: 0.46, z: 0.38, w: 0.24, h: 0.09, d: 0.2, color: "#ff8a2a" }); for s in [-1, 1] { egg(s * 0.1, 0.5, 0.31, 0.07, 0.09, 0.05, "#2b2340"); solid_ball(#{ x: s * 0.29, y: 0.24, z: -0.08, w: 0.12, h: 0.24, d: 0.42, color: "#f5b919" }); } solid_ball(#{ x: 0.0, y: 0.34, z: -0.42, w: 0.2, h: 0.2, d: 0.2, color: "#f5b919" }); }
fn draw_duck(x, y, z, turn, size) { if model("duck") { build_duck(); end_model(); } solid_model("duck", #{ x: x, y: y + abs(wave(1.7, 1)) * 0.03, z: z, turn: turn, size: size, roll: wave(1.7, 0) * 4.0 }); }

// Whether what stands at a wall is drawn. From near, only what's looked at, so nothing is in the way
fn shows(w, c) {
    if !faces(w, c) { return false; }
    if c.far > 9.0 || this.place == "" { return true; }
    let at = this.near.w;
    w == at || (at == 4 && cos((c.turn - wall_how(w).turn) / 57.29578) > 0.8)
}
fn duck_at(x, z, c, turn) { if c.far > 9.0 { draw_duck(x, 0.0, z, c.turn + turn, 0.62); } }

fn draw() {
    switch this.screen {
        "map" => this.draw_doors(),
        _ => if this.held != "" { this.draw_held(); } else { this.draw_room(); }
    }
    if this.screen == "end" { draw_card(#{ title: ["Out at last!", "Well done!", "Out in style!"][this.earned() - 1], good: true, stars: this.earned(), goo: "hero", says: content("ends")[this.n - 1] }, this.end_buttons()); }
    this.draw_talk();
}
fn draw_held() {
    let l = this.land_look();
    sky(l.sky, l.low);
    camera(0, 0, 4, 0, 0, 0, 40);
    sunlight(-0.3, 0.6, 0.9, 1.0);
    draw_item(this.held, #{ x: 0, y: 0.05, z: 0, turn: this.held_at[0], tilt: this.held_at[1], roll: this.held_at[2], size: 1.9 });
    badge(item_name(this.held), 0.2, 0.05, 0.6);
    hint("Slide to turn it", 1.33);
    draw_button(this.spots()[0], "Put Away");
}
fn draw_room() {
    let l = this.land_look();
    let c = if this.cam == () { this.aim() } else { this.cam };
    if this.n == 4 { if this.val("night") > 0 { sky("#0e0b34", "#3c2f7a"); } else { sky("#4a9fe0", "#c8ecff"); } } else { sky(l.sky, l.low); }
    // (The light turns with the view, so no wall is ever looked at in the dark)
    let sun = (c.turn - 32.0) / 57.29578;
    sunlight(sin(sun) * 0.62, 0.85, cos(sun) * 0.62, 0.95);
    set_camera(c);
    // (What's far below fades away, so the room stands out from it)
    if this.n != 4 { haze(l.low, c.far + 5.0, c.far + 24.0); }
    if this.place == "" || c.far > 9.0 { this.draw_around(c); }
    this.draw_shell(c);
    shared_models();
    let near = if this.place == "" { "" } else { this.place };
    switch this.n { 1 => this.room1(c, near), 2 => this.room2(c, near), 3 => this.room3(c, near), 4 => this.room4(c, near), 5 => this.room5(c, near), 6 => this.room6(c, near), 7 => this.room7(c, near), 8 => this.room8(c, near), 9 => this.room9(c, near), 10 => this.room10(c, near), 11 => this.room11(c, near), _ => this.room12(c, near) }
    this.draw_people(c);
    if this.paper == "" && this.screen == "room" { this.draw_bag(c); }
    if this.screen == "room" { this.draw_hud(c); }
}
fn draw_hud(c) {
    let list = this.spots();
    // Where there's something to touch: a ring that breathes, or a check where nothing's left to do
    if this.paper == "" && this.leaving == 0.0 {
        for s in list {
            if s.far == () { continue; }
            if s.flat == true {
                let way = switch s.id { "kleft" | "west" => 180, "kright" | "east" => 0, "kup" => -90, "kdown" => 90, _ => -1 };
                if way >= -90 && way != -1 { rect(s.x, s.y, s.w, s.h, 0.05, "button"); sign("arrow", s.x + s.w / 2.0 - 0.035, s.y + s.h / 2.0 - 0.035, 0.07, 0.07, "light", way); }
                else if s.id != "flat" { draw_button(s, s.label); }
                continue;
            }
            let x = s.x + s.w / 2.0; let y = s.y + s.h / 2.0;
            let done = false;
            for h in this.here { if h.id == s.id { done = h.done; } }
            if done { plain_oval(x - 0.017, y - 0.017, 0.034, 0.034, fade("shade", 0.55)); plain_sign("check", x - 0.011, y - 0.011, 0.022, 0.022, "#ffffffb0"); continue; }
            if this.place != "" { y += min(s.h / 2.0 + 0.004, 0.085); }
            let b = (if this.place == "" { 0.05 } else { 0.034 }) + wave(2.2, x * 5.0) * 0.005;
            ring(x - b / 2.0, y - b / 2.0, b, b, 0.007, "#ffffffe8");
            plain_oval(x - 0.008, y - 0.008, 0.016, 0.016, "#ffffffe8");
        }
    }
    for s in list {
        switch s.id {
            "back" => { rect(s.x, s.y, s.w, s.h, 0.045, "shade"); sign("arrow", s.x + 0.035, s.y + 0.02, 0.06, 0.06, "light", 180); }
            "hint" => { rect(s.x, s.y, s.w, s.h, 0.045, if this.tip > 0 { "button" } else { "shade" }); draw_bulb(s.x + 0.065, s.y + 0.047); for i in 0..3 { plain_oval(s.x + 0.037 + i * 0.022, s.y + 0.081, 0.012, 0.012, if i < this.tip { "gold" } else { "#ffffff60" }); } }
            "left" => { rect(s.x, s.y, s.w, s.h, 0.05, "shade"); turn_arrow(s.x + 0.065, s.y + 0.06, -1.0); }
            "right" => { rect(s.x, s.y, s.w, s.h, 0.05, "shade"); turn_arrow(s.x + 0.065, s.y + 0.06, 1.0); }
            "turn it" => draw_button(s, "Look at it"),
            _ => if s.id.starts_with("bag ") { let on = "bag " + this.pick == s.id; frame(s.x, s.y, s.w, s.h, 0.035, if on { 0.009 } else { 0.004 }, if on { "gold" } else { "#ffffff70" }); }
        }
    }
    badge(if this.place == "" { content("names")[this.n - 1] } else { this.place_named(this.place).name }, 0.175, 0.0325, 0.4);
    star_badge(this.earned(), 0.595, 0.0325, 0.235);
    if this.says != "" && this.paper == "" && this.since < 2.5 + this.says.len() * 0.09 {
        let y = if this.pick != "" { 1.235 } else if this.bag.len() > 0 { 1.345 } else { 1.49 };
        if this.place == "" && this.says.len() > 30 { y = min(y, 1.2); }
        say_pill(this.says, y);
    }
    if this.paper != "" { this.draw_paper(); }
}
fn draw_bulb(x, y) { plain_oval(x - 0.024, y - 0.034, 0.048, 0.048, "gold"); plain_rect(x - 0.011, y + 0.008, 0.022, 0.018, "#dfe6f5"); }
fn turn_arrow(x, y, way) {
    let points = [];
    for i in 0..9 { let a = -2.3 + i * 0.44; points.push([x + way * sin(a) * 0.031, y - cos(a) * 0.026]); }
    tube(points, 0.011, "light");
    let last = points[8];
    plain_sign("arrow", last[0] - 0.021, last[1] - 0.016, 0.042, 0.042, "light", 90.0 + way * 12.0);
}
// What's around the room, past its walls
fn draw_around(c) {
    let t = this.time;
    // The rest of the tall house, going down out of sight, with lights on in its windows
    let l = this.land_look(); let house = "house" + land_of(this.n) + if this.n == 12 && this.val("m") > 0 { "m" } else { "" };
    if model(house) {
        solid_block(#{ x: 0, y: -7.7, z: 0, w: 4.9, h: 14.4, d: 4.9, round: 0.1, color: mix(l.wall, l.dark, 0.35) });
        for f in 0..5 {
            let y = -2.9 - f * 2.5; solid_block(#{ x: 0, y: y - 0.3, z: 0, w: 5.2, h: 0.2, d: 5.2, round: 0.06, color: l.trim });
            for q in 0..4 { let a = q * 1.570796; for k in -1..2 {
                let x = sin(a) * 2.46 + cos(a) * k * 1.45; let z = cos(a) * 2.46 - sin(a) * k * 1.45; let on = luck(f * 12 + q * 3 + k + 5) > 0.35;
                solid_block(#{ x: x, y: y + 0.95, z: z, w: 0.86, h: 1.2, d: 0.1, round: 0.05, turn: q * 90, color: l.trim });
                if on { solid_block(#{ x: x * 1.02, y: y + 0.95, z: z * 1.02, w: 0.66, h: 1.0, d: 0.1, round: 0.04, turn: q * 90, color: "#ffd98a", look: "glow" }); } else { solid_block(#{ x: x * 1.02, y: y + 0.95, z: z * 1.02, w: 0.66, h: 1.0, d: 0.1, round: 0.04, turn: q * 90, color: mix(l.dark, l.low, 0.3) }); }
            } }
        }
        end_model();
    }
    solid_model(house, #{ x: 0, y: 0, z: 0 });
    switch land_of(this.n) {
        0 => {
            if model("seabed") {
                solid_ball(#{ x: 0, y: -9.5, z: 0, w: 46, h: 11, d: 46, color: "#2e8f86", look: "sand" });
                for i in 0..26 { let a = i * 2.4; let r = 6.2 + luck(i) * 8.0; let x = sin(a) * r; let z = cos(a) * r; let y = -5.0 - r * 0.02; if i % 3 == 0 { egg(x, y, z, 1.6 + luck(i + 5) * 2.0, 1.4 + luck(i + 9) * 1.6, 1.8, "#3b6f8c", "rock"); } else { for k in 0..3 { solid_stalk(#{ x: x + k * 0.4, y: y, z: z + luck(k + i) * 0.6, w: 0.34, d: 0.08, h: 2.4 + luck(i * 3 + k) * 2.4, top: 0.2, flow: 1.0, lean_x: 0.4, color: ["#2fae7c", "#58c98a", "#e2718f"][i % 3], sway: 0.08 }); } } }
                end_model();
            }
            solid_model("seabed", #{ x: 0, y: 0, z: 0 });
            school("reds", #{ x: sin(t * 0.13) * 7.0, y: 3.2, z: cos(t * 0.13) * 7.0, count: 12, wide: 1.6, high: 0.7, size: 0.42, pace: 0.9, color: "#ff8a5c", mark: "#fff3dc", pattern: "stripes" });
            school("blues", #{ x: sin(2.6 - t * 0.1) * 8.0, y: -1.8, z: cos(2.6 - t * 0.1) * 8.0, count: 12, wide: 2.0, high: 0.6, size: 0.36, pace: 0.8, color: "#ffd23f", mark: "#2b3f8c", pattern: "half" });
            for i in 0..14 { let up = (t * (0.5 + luck(i) * 0.5) + luck(i + 3) * 12.0) % 12.0; let a = i * 1.9; solid_ball(#{ x: sin(a) * (4.6 + luck(i) * 3.0), y: -5.0 + up, z: cos(a) * (4.6 + luck(i) * 3.0), size: 0.12 + luck(i + 7) * 0.2, color: "#e9fbff60" }); }
        }
        1 => {
            // Roofs of the town below, and clouds
            if model("roofs") { for i in 0..34 { let a = i * 2.4; let r = 7.0 + i * 0.42; let x = sin(a) * r; let z = cos(a) * r; let y = -12.5 + luck(i + 4) * 3.0; let w = 2.0 + luck(i + 8) * 1.4; bx(x, y - 4.0, z, w, 4.0, w, ["#5d5aa8", "#7a5fb0", "#4f7a9f"][i % 3]); solid_can(#{ x: x, y: y + 0.9, z: z, w: w * 1.6, h: 1.8, top: 0.0, round: 0.0, color: ["#d0506a", "#4b9a8f", "#b0506a"][i % 3] }); for k in 0..2 { let b = k * 1.5708 + 0.4; solid_block(#{ x: x + sin(b) * w * 0.5, y: y - 0.9, z: z + cos(b) * w * 0.5, w: 0.4, h: 0.5, d: 0.4, round: 0.05, color: "#ffd98a", look: "glow" }); } } end_model(); }
            solid_model("roofs", #{ x: 0, y: 0, z: 0 });
            for i in 0..5 { let a = i * 1.3 + t * 0.012; let r = 10.0 + luck(i) * 3.0; for k in 0..3 { solid_ball(#{ x: sin(a) * r + (k - 1) * 0.9, y: -3.2 + luck(i + 2) * 6.0, z: cos(a) * r, w: 2.0 - abs(k - 1) * 0.5, h: 0.8 - abs(k - 1) * 0.2, d: 1.0, color: "#ffffffc0" }); } }
        }
        2 => {
            if model("snowland") { solid_ball(#{ x: 0, y: -11.4, z: 0, w: 60, h: 13, d: 60, color: "#eef8ff" }); for i in 0..15 { let a = i * 2.4; let r = 9.0 + luck(i) * 7.0; let s = 3.0 + luck(i + 3) * 3.4; solid_can(#{ x: sin(a) * r, y: -5.6 + s * 0.4, z: cos(a) * r, w: s * 1.5, h: s, top: 0.0, round: 0.0, color: ["#7fb4e8", "#9cc8f2", "#6aa3de"][i % 3], sides: 6 }); solid_can(#{ x: sin(a) * r, y: -5.6 + s * 0.735, z: cos(a) * r, w: s * 0.55, h: s * 0.36, top: 0.0, round: 0.0, color: "#ffffff", sides: 6 }); } for i in 0..12 { let a = i * 2.4 + 1.0; let r = 6.4 + luck(i + 30) * 5.0; solid_tree(#{ x: sin(a) * r, y: -5.0 - r * 0.03, z: cos(a) * r, w: 1.3, h: 2.4, color: "#cfe9f5", trunk: "#6a5a80", seed: i, kind: "pine" }); } end_model(); }
            solid_model("snowland", #{ x: 0, y: 0, z: 0 });
            for i in 0..26 { let down = (t * (0.6 + luck(i) * 0.5) + luck(i + 3) * 11.0) % 11.0; let a = i * 1.9 + t * 0.05; let r = 4.4 + luck(i) * 4.0; solid_ball(#{ x: sin(a) * r, y: 6.0 - down, z: cos(a) * r, size: 0.09 + luck(i + 7) * 0.08, color: "#ffffff" }); }
        }
        _ => {
            if model("starry") { for i in 0..70 { let a = i * 2.4; let r = 13.0 + luck(i) * 8.0; solid_ball(#{ x: sin(a) * r, y: -9.0 + luck(i * 3 + 1) * 19.0, z: cos(a) * r, size: 0.08 + luck(i + 5) * 0.12, color: ["#ffffff", "#ffe9a8", "#bfe0ff"][i % 3], look: "glow" }); } for i in 0..7 { let a = i * 2.4 + 0.6; let r = 9.0 + luck(i + 2) * 3.0; let y = -5.5 + luck(i + 9) * 4.0; solid_ball(#{ x: sin(a) * r, y: y, z: cos(a) * r, w: 3.4, h: 1.5, d: 3.0, color: "#8f7be0", look: "rock" }); solid_ball(#{ x: sin(a) * r, y: y + 0.5, z: cos(a) * r, w: 3.3, h: 0.8, d: 2.9, color: "#58b88f" }); } end_model(); }
            solid_model("starry", #{ x: 0, y: 0, z: 0 });
            for i in 0..9 { let a = i * 0.7 + t * 0.02; let r = 5.6 + luck(i) * 2.4; let x = sin(a) * r; let z = cos(a) * r; let y = -2.6 + luck(i + 5) * 6.6 + wave(0.7, i) * 0.2; solid_can(#{ x: x, y: y, z: z, w: 0.16, h: 0.5, round: 0.03, color: "#fff3dc" }); solid_ball(#{ x: x, y: y + 0.38, z: z, w: 0.12, h: 0.24, d: 0.12, color: "#ffb52e", look: "glow" }); }
        }
    }
}

fn draw_paper() {
    let p = content("papers")[this.paper];
    rect(0.07, 0.3, 0.86, 0.95, 0.03, "#00000030");
    rect(0.06, 0.28, 0.88, 0.95, 0.03, p.color ?? "#fff8e6");
    text(p.title, 0.5, 0.37, fits(p.title, 0.78, 0.06), "ink");
    let y = 0.44;
    if p.signs != () { let n = p.signs.len(); for i in 0..n { let s = 0.13; let x = 0.5 + (i - (n - 1) / 2.0) * 0.16; sign(p.signs[i], x - s / 2.0, 0.44, s, s, "button"); } y = 0.6; }
    if p.pic != () { this.paper_pic(p.pic); y = p.y; }
    text_box(p.says, 0.13, y, 0.74, 1.13 - y, 0.05, "ink");
    text("Tap to put it down", 0.5, 1.18, 0.036, "soft");
}
fn paper_pic(name) { }

// The way through the rooms: four floors of the same tall house, with three doors each
fn door_look(n) {
    [["#3f9aa0", "#d0564a", "#d9a441", "drop"], ["#4f7fb8", "#8a5fc0", "#e0a93a", "sun"], ["#a9ddf8", "#3f8fd8", "#ffffff", "star"], ["#6f63cf", "#e86aa8", "#ffc83d", "moon"]][land_of(n)]
}
fn build_story(l, land) {
    bx(0.0, -1.19, -0.3, 7.6, 2.36, 0.4, l[0]);
    if land == 1 { for i in 0..9 { bx(-3.36 + i * 0.84, -1.1, -0.08, 0.8, 2.2, 0.06, mix(l[0], "#ffffff", (i % 2) * 0.1), "wood"); } }
    else if land == 2 { for a in 0..3 { for b in 0..6 { bx(-3.3 + b * 1.24 + (a % 2) * 0.6, -1.08 + a * 0.74, -0.08, 1.16, 0.68, 0.08, mix(l[0], ["#ffffff", "#5fb0ea"][(a + b) % 2], 0.35)); } } }
    else if land == 3 { for a in 0..2 { for b in 0..10 { bx(-3.4 + b * 0.75, -1.1 + a * 0.46, -0.08, 0.7, 0.42, 0.08, if (a + b) % 2 == 0 { "#eaf0ff" } else { "#9fd0ff" }); } } }
    else { for x in [-3.3, -1.09, 1.09, 3.3] { bx(x, -1.1, -0.06, 0.2, 2.2, 0.12, dim(l[0], 0.18)); for i in 0..4 { egg(x, -0.9 + i * 0.5, 0.0, 0.09, 0.09, 0.07, l[2]); } } }
    bx(0.0, -1.24, 0.2, 7.8, 0.14, 0.9, l[2]);
}
fn build_front(l, land, open) {
    bx(0.0, -1.1, 0.0, 1.16, 1.86, 0.1, "#1a1240");
    for s in [-1, 1] { bx(s * 0.62, -1.1, 0.06, 0.16, 1.9, 0.24, l[2]); }
    bx(0.0, 0.74, 0.06, 1.42, 0.18, 0.28, l[2]);
    if land == 0 { plate(0.0, -0.2, 0.14, 1.06, 0.12, l[1]); bolts(0.0, -0.2, 0.22, 0.9, 10, 0.08, l[2]); hoop(0.0, -0.2, 0.26, 0.5, 0.08, l[2]); }
    else { bx(0.0, -1.08, 0.08, 1.08, 1.8, 0.12, if open { l[1] } else { mix(l[1], "#3a3a60", 0.45) }, if land == 1 { "wood" } else { "plain" }); for y in [-0.96, -0.12] { bx(0.0, y, 0.15, 0.84, 0.72, 0.05, mix(if open { l[1] } else { mix(l[1], "#3a3a60", 0.45) }, "#ffffff", 0.2)); } egg(0.4, -0.3, 0.22, 0.14, 0.14, 0.14, l[2]); }
}
fn draw_doors() {
    sky("#2a1f63", "#7a58c8");
    sunlight(-0.4, 0.7, 0.8, 0.95);
    camera(0, 0, 10, 0, 0, 0, 40);
    let at = map_doors();
    let far = this.reached();
    for land in 0..4 {
        let l = door_look(land * 3 + 1);
        let y = (0.8 - at[land * 3][1]) * 7.28;
        if model("story" + land) { build_story(l, land); end_model(); }
        solid_model("story" + land, #{ x: 0, y: y, z: 0 });
        for i in 0..3 {
            let n = land * 3 + i + 1;
            let open = n <= far;
            let name = "front" + land + open;
            if model(name) { build_front(l, land, open); end_model(); }
            solid_model(name, #{ x: (at[n - 1][0] - 0.5) * 7.28, y: y, z: 0, size: 0.94 });
            if n == far {
                solid_goo(#{ name: "me", x: (at[n - 1][0] - 0.5) * 7.28 - 0.5, y: y - 1.1, z: 0.42, size: 0.62, color: "hero", turn: 20, mood: "happy" });
                draw_duck((at[n - 1][0] - 0.5) * 7.28 + 0.55, y - 1.1, 0.46, -14.0, 0.5);
            }
        }
    }
    title("Locked In", 0.5, 0.105, 0.095);
    let list = this.spots();
    for i in 0..12 {
        let x = at[i][0]; let y = at[i][1]; let n = i + 1; let s = this.best["" + n] ?? 0;
        plain_oval(x - 0.029, y - 0.058, 0.058, 0.058, if n <= far { "light" } else { "#ffffff70" });
        text("" + n, x, y - 0.028, 0.043, "ink");
        if n > far { let b = 0.05; rect(x - b / 2.0, y + 0.03, b, b * 0.8, 0.01, "gold"); ring(x - b * 0.34, y + 0.004, b * 0.68, b * 0.68, 0.009, "gold"); }
        else if s > 0 { rect(x - 0.066, y + 0.09, 0.132, 0.046, 0.022, "shade"); for k in 0..3 { plain_sign("star", x - 0.058 + k * 0.041, y + 0.095, 0.034, 0.034, if k < s { "gold" } else { "#ffffff40" }); } }
    }
    for s in list { if s.id == "clock" { rect(s.x, s.y, s.w, s.h, 0.05, if this.clock { "button" } else { "shade" }); let x = s.x + s.w / 2.0; let y = s.y + s.h / 2.0; plain_oval(x - 0.034, y - 0.034, 0.068, 0.068, "light"); line(x, y, x, y - 0.024, 0.007, "ink"); line(x, y, x + 0.016, y + 0.008, 0.007, "ink"); if !this.clock { line(x - 0.036, y + 0.036, x + 0.036, y - 0.036, 0.009, "bad"); } } }
}
fn title(words, x, y, size) { text(words, x + 0.004, y + 0.006, size, "shade"); text(words, x, y, size, "light"); }

// What several rooms have: a lock's ring, a needle, and a shelf's odds and ends
fn shared_models() {
    if model("ring") { solid_can(#{ x: 0, y: 0, z: 0, w: 0.34, h: 0.23, round: 0.03, color: "#f0d9a0", roll: 90 }); end_model(); }
    if model("r2 needle") { rod(0.0, 0.11, 0.0, 0.04, 0.24, "#d23c4e", 0, 0); plate(0.0, 0.0, 0.0, 0.1, 0.05, "#2b2340"); end_model(); }
}
// Words at the bottom, on one line or two, as large as they fit
fn say_pill(words, y) {
    let cut = -1;
    let half = words.len() / 2;
    if words.len() > 42 { for i in 0..words.len() { if words.sub_string(i, 1) == " " && (cut < 0 || abs(i - half) < abs(cut - half)) { cut = i; } } }
    let one = if cut < 0 { words } else { words.sub_string(0, cut) };
    let two = if cut < 0 { "" } else { words.sub_string(cut + 1) };
    let size = min(0.039, 1.62 / max(one.len(), two.len()));
    let h = if cut < 0 { 0.075 } else { 0.115 };
    rect(0.025, y - h / 2.0, 0.95, h, 0.035, paint("shade"));
    if cut < 0 { text(one, 0.5, y + 0.002, size, paint("light")); } else { text(one, 0.5, y - 0.024, size, paint("light")); text(two, 0.5, y + 0.025, size, paint("light")); }
}
fn build_item(id) {
    let steel = "#c9ced8"; let brass = "#e8b04a"; let red = "#d6473f";
    switch id {
        "small-key" => key_shape("#f0c050", [2, 1, 2]),
        "crank" => { rod(0.0, -0.05, 0.0, 0.12, 0.7, steel, 0, 90); rod(0.33, 0.14, 0.0, 0.11, 0.42, steel, 0, 0); can(0.33, 0.28, 0.0, 0.19, 0.3, 0.9, red); plate(-0.34, -0.05, 0.0, 0.24, 0.16, "#8a93a6"); }
        "wheel" => { hoop(0.0, 0.0, 0.0, 0.78, 0.11, red); for i in 0..4 { rod(0.0, 0.0, 0.0, 0.07, 0.76, "#e9b949", 0, i * 45); } plate(0.0, 0.0, 0.02, 0.24, 0.16, "#e9b949"); }
        "shovel" | "coal" => { rod(0.12, 0.12, 0.0, 0.08, 0.7, "#b98ae0", 0, 45); rod(0.38, 0.38, 0.0, 0.09, 0.26, brass, 0, -45); tip(-0.24, -0.24, 0.0, 0.36, 0.42, 0.08, steel, "plain", 0, 0, 45); if id == "coal" { for i in 0..5 { solid_ball(#{ x: -0.24 + luck(i) * 0.26 - 0.13, y: -0.24 + luck(i + 4) * 0.26 - 0.13, z: 0.1, size: 0.2, color: "#3a3550", look: "rock", seed: i }); } } }
        "valve" => { hoop(0.0, 0.0, 0.0, 0.7, 0.13, "#2f9e55"); for i in 0..3 { rod(0.0, 0.0, 0.0, 0.08, 0.7, brass, 0, i * 60); } plate(0.0, 0.0, 0.03, 0.22, 0.16, brass); }
        "cloth" => { for i in 0..3 { tip(i * 0.02 - 0.02, -0.12 + i * 0.12, 0.0, 0.78 - i * 0.08, 0.1, 0.5, ["#ffffff", "#8fd0ff", "#ffffff"][i], "plain", i * 7, 0, i * 3); } }
        "horn-cord" => { rod(0.0, 0.14, 0.0, 0.05, 0.6, "#f4e3b0", 0, 0); solid_ball(#{ x: 0, y: -0.24, z: 0, size: 0.32, color: red }); can(0.0, 0.4, 0.0, 0.16, 0.1, 0.9, brass); }
        "hand" => { rod(0.0, 0.0, 0.0, 0.09, 0.7, "#2b3f5c", 0, 0); solid_block(#{ x: 0, y: 0.36, z: 0, w: 0.26, h: 0.26, d: 0.07, round: 0.02, color: "#2b3f5c", roll: 45 }); hoop(0.0, -0.36, 0.0, 0.16, 0.07, "#2b3f5c"); }
        "winder" => { hoop(-0.14, 0.24, 0.0, 0.3, 0.09, brass); hoop(0.16, 0.24, 0.0, 0.3, 0.09, brass); rod(0.0, -0.14, 0.0, 0.12, 0.54, brass, 0, 0); can(0.0, -0.44, 0.0, 0.17, 0.12, 1.0, "#a87a2a"); }
        "cheese" => { solid_block(#{ x: 0, y: 0, z: 0, w: 0.8, h: 0.42, d: 0.5, round: 0.05, color: "#ffc83d" }); for h in [[-0.2, 0.08], [0.14, -0.06], [0.28, 0.12]] { solid_ball(#{ x: h[0], y: h[1], z: 0.24, w: 0.14, h: 0.14, d: 0.08, color: "#e09a1c" }); } }
        "bob" => { rod(0.0, 0.22, 0.0, 0.05, 0.5, steel, 0, 0); plate(0.0, -0.16, 0.0, 0.52, 0.12, brass); plate(0.0, -0.16, 0.06, 0.34, 0.06, "#fff0c0"); }
        "gear-s" => cog(0.0, 0.0, 0.0, 0.52, 0.16, 8, red, 0.0),
        "gear-m" => cog(0.0, 0.0, 0.0, 0.66, 0.16, 12, "#2f9e55", 0.0),
        "gear-l" => cog(0.0, 0.0, 0.0, 0.8, 0.16, 16, "#e9b949", 0.0),
        "coin" => { plate(0.0, 0.0, 0.0, 0.62, 0.1, brass); solid_star(#{ x: 0, y: 0, z: 0.06, w: 0.34, h: 0.34, d: 0.06, color: "#fff0c0" }); }
        "marble" => { solid_ball(#{ x: 0, y: 0, z: 0, size: 0.6, color: "#3f8ff0" }); hoop(0.0, 0.0, 0.0, 0.57, 0.08, "#ffffff"); }
        "handle" => { rod(0.0, -0.08, 0.0, 0.1, 0.62, steel, 0, 0); solid_ball(#{ x: 0, y: 0.3, z: 0, size: 0.28, color: "#2f9e55" }); can(0.0, -0.44, 0.0, 0.24, 0.1, 0.9, brass); }
        "ice-block" => { solid_block(#{ x: 0, y: 0, z: 0, w: 0.78, h: 0.62, d: 0.5, round: 0.08, color: "#bfe8ff90", look: "jelly" }); tip(0.0, 0.0, 0.0, 0.5, 0.3, 0.1, red, "plain", 0, 0, 14); }
        "mold" | "mold-full" | "mold-ice" => { solid_block(#{ x: 0, y: 0, z: -0.05, w: 0.86, h: 0.56, d: 0.14, round: 0.06, color: red }); let c = switch id { "mold" => "#8f2a2a", "mold-full" => "#58b8f0", _ => "#e4f8ff" }; plate(-0.2, 0.0, 0.03, 0.28, 0.04, c); bx(0.12, -0.05, 0.03, 0.46, 0.1, 0.04, c); bx(0.2, -0.17, 0.03, 0.08, 0.14, 0.04, c); bx(0.32, -0.17, 0.03, 0.08, 0.14, 0.04, c); }
        "ladle" | "ladle-full" => { rod(0.1, 0.12, 0.0, 0.07, 0.7, steel, 0, -40); solid_ball(#{ x: -0.2, y: -0.22, z: 0, w: 0.42, h: 0.34, d: 0.42, color: steel }); if id == "ladle-full" { can(-0.2, -0.1, 0.0, 0.36, 0.07, 1.0, "#58b8f0"); } }
        "ice-key" => key_shape("#c8f0ff", [1, 2]),
        "mirror" => { solid_block(#{ x: 0, y: 0.05, z: 0, w: 0.62, h: 0.62, d: 0.08, round: 0.04, color: "#ffffff" }); solid_block(#{ x: 0, y: 0.05, z: 0.04, w: 0.5, h: 0.5, d: 0.05, round: 0.03, color: "#9fe0ff" }); can(0.0, -0.44, 0.0, 0.34, 0.14, 0.7, brass); }
        "knob" => { can(0.0, -0.3, 0.0, 0.6, 0.2, 0.9, brass); rod(0.0, 0.05, 0.0, 0.12, 0.4, steel, 0, 0); solid_ball(#{ x: 0, y: 0.26, z: 0, size: 0.28, color: "#8f5bd0" }); }
        "magnet" => { for i in 0..7 { let a = 1.5708 + i * 0.5236; solid_block(#{ x: cos(a) * 0.3 + 0.05, y: 0.0 - sin(a) * 0.3, z: 0, w: 0.2, h: 0.2, d: 0.18, round: 0.03, color: red, roll: a * 57.3 }); } for s in [-1, 1] { bx(0.17, s * 0.3 - 0.1, 0.0, 0.26, 0.2, 0.18, red); bx(0.38, s * 0.3 - 0.1, 0.0, 0.18, 0.2, 0.185, "#f4f6fa"); } }
        "iron-key" => key_shape("#8a93a6", [1, 1, 2]),
        "fuse" => { rod(0.0, 0.0, 0.0, 0.3, 0.5, "#dff6ffa0", 0, 90); rod(0.0, 0.0, 0.0, 0.06, 0.6, "#ff9a3c", 0, 90); rod(-0.32, 0.0, 0.0, 0.32, 0.16, brass, 0, 90); rod(0.32, 0.0, 0.0, 0.32, 0.16, brass, 0, 90); }
        "lever" => { rod(0.0, 0.02, 0.0, 0.12, 0.7, steel, 0, -20); solid_ball(#{ x: 0.14, y: 0.38, z: 0, size: 0.26, color: red }); bx(-0.12, -0.46, 0.0, 0.3, 0.14, 0.2, "#5b6478"); }
        "plug" => { can(0.0, -0.3, 0.0, 0.6, 0.26, 1.15, "#3a3550"); hoop(0.0, 0.12, 0.0, 0.26, 0.07, steel); for i in 0..3 { solid_ball(#{ x: 0.12 + i * 0.12, y: 0.24 + i * 0.05, z: 0, size: 0.1, color: steel }); } }
        "tap-wheel" => { hoop(0.0, 0.0, 0.0, 0.7, 0.16, "#d23c4e"); for i in 0..2 { rod(0.0, 0.0, 0.0, 0.12, 0.66, "#ffb0a0", 0, i * 90); } solid_ball(#{ x: 0, y: 0, z: 0.08, size: 0.24, color: "#ffffff" }); }
        "bubbles" => { can(0.0, -0.42, 0.0, 0.5, 0.5, 0.9, "#ff8ac4"); can(0.0, 0.08, 0.0, 0.22, 0.2, 0.9, "#ff8ac4"); can(0.0, 0.26, 0.0, 0.26, 0.14, 0.9, "#ffffff"); for b in [[0.2, 0.44, 0.16], [-0.14, 0.5, 0.12]] { solid_ball(#{ x: b[0], y: b[1], z: 0, size: b[2], color: "#ffffff90" }); } }
        "tiny-book" => { bx(0.0, -0.14, 0.0, 0.36, 0.07, 0.28, "#8f5bd0"); bx(0.01, -0.07, 0.0, 0.32, 0.08, 0.25, "#fff8e6"); bx(0.0, 0.01, 0.0, 0.36, 0.06, 0.28, "#8f5bd0"); }
        "pebble" => solid_ball(#{ x: 0, y: 0, z: 0, w: 0.3, h: 0.22, d: 0.26, color: "#8f9ab0", look: "rock", seed: 3 }),
        "boulder" => solid_ball(#{ x: 0, y: 0, z: 0, w: 0.92, h: 0.78, d: 0.84, color: "#8f9ab0", look: "rock", seed: 3 }),
        "giant-key" => { key_shape("#ffd23f", [3, 2, 3]); }
        "gold-key" => { hoop(-0.12, 0.0, 0.0, 0.14, 0.045, "#ffd23f"); rod(0.05, 0.0, 0.0, 0.045, 0.26, "#ffd23f", 0, 90); for i in 0..3 { bx(0.07 + i * 0.045, -0.07, 0.0, 0.03, 0.07, 0.03, "#ffd23f"); } }
        "key-left" => { key_shape("#ff7a9c", [2, 1]); }
        "key-right" => { hoop(0.3, 0.0, 0.0, 0.34, 0.1, "#ff7a9c"); rod(-0.12, 0.0, 0.0, 0.1, 0.62, "#ff7a9c", 0, 90); for i in 0..2 { let b = [2, 1][i]; bx(-0.18 - i * 0.11, -0.05 - b * 0.07, 0.0, 0.075, 0.05 + b * 0.07, 0.07, "#ff7a9c"); } }
        "candle" | "flame" => { can(0.0, -0.4, 0.0, 0.5, 0.08, 1.0, brass); can(0.0, -0.34, 0.0, 0.26, 0.54, 0.95, "#fff3dc"); if id == "flame" { egg(0.0, 0.22, 0.0, 0.18, 0.32, 0.18, "#ffb52e", "glow"); } else { rod(0.0, 0.25, 0.0, 0.04, 0.12, "#3a3550", 0, 0); } }
        "bread" => { solid_ball(#{ x: 0, y: 0, z: 0, w: 0.86, h: 0.46, d: 0.5, color: "#e0a050" }); for i in 0..3 { solid_block(#{ x: -0.2 + i * 0.2, y: 0.2, z: 0.02, w: 0.06, h: 0.07, d: 0.34, round: 0.03, color: "#ffe2a8", roll: 0, turn: 30 }); } }
        _ => egg(0.0, -0.3, 0.0, 0.6, 0.6, 0.6, "#ff7a9c")
    }
}
fn item_name(id) { content("items")[id][0] }
fn item_says(id) { content("items")[id][1] }

/* ---- 1. The Captain's Bunk ---- */

fn five() { ["star", "moon", "drop", "leaf", "heart"] }
fn room1(c, near) {
    let open = this.opened();
    let brass = "#e0a93a"; let steel = "#9fb2c0"; let red = "#c8483c";
    // Back: the hatch out
    if this.shows(0, c) {
        if model("r1 hatch" + open) {
            if !open { plate(0.0, 1.45, 0.0, 2.7, 0.2, "#24606b"); } hoop(0.0, 1.45, 0.12, 2.5, 0.2, brass); bolts(0.0, 1.45, 0.24, 2.5, 12, 0.13, "#fff0c0");
            bx(-2.2, 0.0, 0.35, 0.8, 0.9, 0.6, "#b8463c"); can(-2.2, 0.9, 0.35, 0.5, 0.5, 0.8, brass); egg(-2.2, 1.35, 0.35, 0.36, 0.3, 0.36, "#ffe9a0", "glow");
            bx(2.2, 1.7, 0.1, 0.9, 0.7, 0.1, "#f4ead2"); bx(2.2, 1.78, 0.14, 0.76, 0.54, 0.08, "#5bb7d6"); tip(2.12, 2.0, 0.2, 0.3, 0.12, 0.05, "#e2574c", "plain", 0, 0, 12);
            end_model();
        }
        put(0, "r1 hatch" + open, 0.0, 0.0, 0.0);
        if model("r1 leaf") { plate(1.05, 0.0, 0.0, 2.1, 0.22, "#4fa9ad"); hoop(1.05, 0.0, 0.1, 1.75, 0.1, "#3b878f"); for a in 0..4 { let b = a * 1.5708 + 0.785; solid_block(#{ x: 1.05 + sin(b) * 0.72, y: cos(b) * 0.72, z: 0.14, w: 0.22, h: 0.4, d: 0.12, round: 0.03, color: steel, roll: b * 57.29578 }); } plate(1.05, 0.0, 0.18, 0.46, 0.2, "#2a6670"); end_model(); }
        let wide = glide("hatch", if this.opened() { 112.0 } else { 0.0 });
        put(0, "r1 leaf", -1.05, 1.45, 0.2, #{ turn: 0.0 - wide });
        if model("item wheel now") { build_item("wheel"); end_model(); }
        if this.val("wheel") > 0 && wide < 100.0 { let a = wide / 57.29578; put(0, "item wheel now", -1.05 + 1.05 * cos(a) + 0.3 * sin(a), 1.45, 0.2 + 1.05 * sin(a) + 0.3 * cos(a), #{ turn: 0.0 - wide, roll: glide("spin", this.val("spun") * -120.0), size: 1.35 }); }
    }
    // Right: the round window, its shutter, and the winch that lifts it
    if this.shows(1, c) {
        if model("r1 port") {
            plate(0.0, 1.85, 0.0, 2.3, 0.16, "#24606b"); hoop(0.0, 1.85, 0.14, 2.05, 0.2, brass); bolts(0.0, 1.85, 0.25, 2.05, 10, 0.12, "#fff0c0");
            bx(-1.22, 0.7, 0.16, 0.12, 2.3, 0.16, steel); bx(1.22, 0.7, 0.16, 0.12, 2.3, 0.16, steel); rod(0.0, 3.0, 0.26, 0.14, 2.6, steel, 0, 90);
            bx(1.65, 0.7, 0.2, 0.5, 0.6, 0.36, red); plate(1.65, 1.0, 0.4, 0.34, 0.1, brass); rod(1.65, 2.1, 0.22, 0.04, 1.7, "#f4e3b0", 0, 0);
            bx(-1.7, 0.0, 0.5, 1.0, 0.8, 0.8, "#7d4fb0", "wood"); bx(-1.7, 0.78, 0.5, 1.12, 0.1, 0.92, "#96649f", "wood"); can(-1.85, 0.88, 0.5, 0.3, 0.36, 1.1, "#e9f4ff"); egg(-1.5, 0.88, 0.6, 0.26, 0.24, 0.26, "#ff9a3c");
            end_model();
        }
        put(1, "r1 port", 0.0, 0.0, 0.0);
        if model("r1 sea") { plate(0.0, 0.0, 0.0, 1.9, 0.06, "#1c7fae"); end_model(); }
        put(1, "r1 sea", 0.0, 1.85, 0.12);
        let up = glide("shutter", this.val("wound") * 0.62);
        if model("r1 shutter") { for i in 0..5 { bx(0.0, -1.0 + i * 0.4, 0.0, 2.24, 0.37, 0.1, if i % 2 == 0 { "#5e7f92" } else { "#6f92a5" }); } bx(0.0, -1.08, 0.04, 2.3, 0.12, 0.16, brass); end_model(); }
        put(1, "r1 shutter", 0.0, 1.85 + up, 0.3 - up * 0.02, #{ size: 1.0 });
        if this.val("crank") > 0 { if model("crank on") { rod(0.22, 0.0, 0.0, 0.1, 0.5, steel, 0, 90); rod(0.45, 0.0, 0.18, 0.12, 0.36, "#ffd23f", 90, 0); plate(0.0, 0.0, 0.0, 0.24, 0.14, steel); end_model(); } put(1, "crank on", 1.65, 1.0, 0.5, #{ roll: glide("crank", this.val("wound") * -360.0) }); }
    }
    // Front: the captain's desk
    if this.shows(2, c) {
        if model("r1 desk") {
            bx(0.0, 0.0, 0.6, 2.3, 0.86, 0.95, "#7d4fb0", "wood"); bx(0.0, 0.84, 0.62, 2.5, 0.12, 1.1, "#a874d6", "wood"); for x in [-0.6, 0.6] { bx(x, 0.2, 1.08, 0.9, 0.42, 0.06, "#9a68c8", "wood"); egg(x, 0.36, 1.12, 0.12, 0.12, 0.1, brass); }
            can(0.85, 0.96, 0.55, 0.34, 0.06, 0.9, brass); rod(0.85, 1.25, 0.55, 0.06, 0.56, brass, 0, 0); can(0.85, 1.42, 0.55, 0.5, 0.26, 0.5, "#3fae7c"); egg(0.85, 1.34, 0.55, 0.2, 0.16, 0.2, "#ffe9a0", "glow");
            tip(-0.1, 0.985, 0.72, 0.7, 0.02, 0.5, "#fff8e6", "plain", 12, 0, 0); tip(-0.75, 1.02, 0.5, 0.46, 0.1, 0.34, "#c8483c", "plain", -14, 0, 0); tip(-0.75, 1.11, 0.5, 0.42, 0.08, 0.32, "#2f7de0", "plain", 8, 0, 0);
            for i in 0..2 { bx(-0.9 + i * 1.8, 2.0, 0.12, 0.9, 0.1, 0.4, "#a874d6", "wood"); } can(-1.1, 2.1, 0.2, 0.26, 0.4, 0.8, "#ff8a5c"); egg(-0.7, 2.1, 0.22, 0.34, 0.34, 0.34, "#8fd160"); can(0.75, 2.1, 0.2, 0.3, 0.3, 1.0, "#58b8f0"); can(1.15, 2.1, 0.2, 0.24, 0.46, 0.6, "#ffd23f");
            end_model();
        }
        put(2, "r1 desk", 0.0, 0.0, 0.0);
    }
    // Left: the bunk, its pillow, and the drawer below
    if this.shows(3, c) {
        if model("r1 bunk") {
            bx(0.0, 0.0, 0.75, 3.4, 0.62, 1.3, "#7d4fb0", "wood"); bx(-1.75, 0.0, 0.75, 0.16, 1.5, 1.4, "#96649f", "wood"); bx(1.75, 0.0, 0.75, 0.16, 1.15, 1.4, "#96649f", "wood");
            bx(0.0, 0.62, 0.75, 3.3, 0.24, 1.2, "#f2f6ff"); bx(0.55, 0.72, 0.78, 2.2, 0.22, 1.28, "#e2574c"); for i in 0..4 { bx(-0.35 + i * 0.6, 0.76, 0.78, 0.14, 0.2, 1.3, "#ffd8c8"); }
            bx(0.0, 2.05, 0.2, 3.0, 0.1, 0.5, "#a874d6", "wood"); for i in 0..4 { can(-1.1 + i * 0.5, 2.15, 0.22, 0.26, 0.26 + luck(i) * 0.24, 0.9, ["#ffd23f", "#58b8f0", "#ff7a9c", "#8fd160"][i]); } egg(1.1, 2.15, 0.24, 0.4, 0.4, 0.4, "#ff9a3c");
            end_model();
        }
        put(3, "r1 bunk", 0.0, 0.0, 0.0);
        if model("r1 pillow") { solid_block(#{ x: 0, y: 0, z: 0, w: 0.86, h: 0.26, d: 0.96, round: 0.13, color: "#ffffff" }); for s in [-1, 1] { solid_block(#{ x: s * 0.2, y: 0.02, z: 0, w: 0.09, h: 0.25, d: 0.97, round: 0.04, color: "#8fd0ff" }); } end_model(); }
        let up = glide("pillow", this.val("pillow") * 1.0);
        put(3, "r1 pillow", -1.12 - up * 0.2, 0.98 + up * 0.36, 0.75, #{ roll: up * 58.0 });
        if this.val("pillow") > 0 && this.val("key") == 0 { let at = world(3, -1.0, 0.9, 0.8); draw_item("small-key", #{ x: at[0], y: at[1], z: at[2], turn: 90, tilt: -90, size: 0.5 }); }
        if model("r1 drawer") { bx(0.0, 0.0, 0.0, 1.5, 0.4, 0.1, "#b98ae0", "wood"); bx(0.0, 0.02, -0.5, 1.36, 0.05, 1.0, "#5d3a86", "wood"); for s in [-1, 1] { bx(s * 0.68, 0.02, -0.5, 0.06, 0.32, 1.0, "#8a5cb8", "wood"); } plate(0.0, 0.2, 0.08, 0.24, 0.08, brass); bx(0.0, 0.13, 0.12, 0.05, 0.1, 0.03, "#2b2340"); end_model(); }
        let out = glide("bunk drawer", if this.val("drawer") > 0 { 0.62 } else { 0.0 });
        put(3, "r1 drawer", 0.3, 0.12, 1.42 + out);
        if this.val("drawer") > 0 && this.val("got-crank") == 0 { let at = world(3, 0.3, 0.4, 1.12 + out); draw_item("crank", #{ x: at[0], y: at[1], z: at[2], turn: 90, tilt: -60, size: 0.6 }); }
    }
    // The middle: the sea chest, with three rings that turn
    if this.shows(4, c) {
    if model("r1 chest") { open_box(0.0, 0.0, 1.5, 0.66, 0.95, "#c8483c", "wood", [-0.62, 0.62], brass); bx(0.0, 0.18, 0.5, 0.86, 0.36, 0.1, "#2b3f5c"); end_model(); }
    put(4, "r1 chest", 0.0, 0.0, 0.0);
    if model("r1 lid") { arched_lid(0.0, 1.5, 0.96, "#d85a4c", "wood", [-0.62, 0.62], brass); end_model(); }
    let lid = glide("chest", if this.val("chest") > 0 { -72.0 } else { 0.0 });
    put(4, "r1 lid", 0.0, 0.66, -0.48, #{ tilt: lid });
    if this.val("chest") > 0 && this.val("got-wheel") == 0 { draw_item("wheel", #{ x: 0, y: 0.72, z: 0.02, turn: 0, tilt: -70, size: 0.8 }); }
    for i in 0..3 { put(4, "ring", -0.26 + i * 0.26, 0.36, 0.46, #{ tilt: glide("ring" + i, (this.val("r" + (i + 1)) + this.val("r" + (i + 1) + "t") * 5) * 72.0) }); }
    if near == "chest" { for i in 0..3 { ring_mark(4, -0.26 + i * 0.26, 0.36, 0.46, 1.0, five()[this.val("r" + (i + 1))], 0.16); } }
    if near == "port" && this.val("wound") > 2 {
        for i in 0..3 { let x = -0.56 + i * 0.56; let y = 1.72 + wave(1.3, i) * 0.03; let p = spot_on(1, x, y, 0.2); let s = 1.0 / (0.728 * p.far); line(p.x - 0.13 * s, p.y - 0.34 * s, p.x - 0.13 * s, p.y + 0.42 * s, 0.03 * s, "#7a4b3a"); plain_oval(p.x - 0.29 * s, p.y + 0.34 * s, 0.32 * s, 0.24 * s, "#e2574c"); rect(p.x - 0.12 * s, p.y - 0.34 * s, 0.42 * s, 0.4 * s, 0.02 * s, "#fff8e6"); plain_sign(["star", "drop", "moon"][i], p.x - 0.04 * s, p.y - 0.27 * s, 0.26 * s, 0.26 * s, "ink"); }
    }
    }
    this.duck_at(1.75, 1.75, c, 20.0);
}

/* ---- 2. The Engine Room ---- */

// The pipes: 9 squares, each a straight one (0 across, 1 up and down) or a bend. The ways are 0 up, 1 right, 2 down, 3 left
fn pipe_kinds() { ["b", "b", "s", "b", "s", "b", "s", "b", "b"] }
fn pipe_ends(kind, turned) { if kind == "s" { if turned % 2 == 0 { [1, 3] } else { [0, 2] } } else { [[0, 1], [1, 2], [2, 3], [3, 0]][turned % 4] } }
// Which pipes the steam gets to, from the left of the bottom row, and whether it comes out at the right of the top one
fn pipe_flow() {
    let kinds = pipe_kinds();
    let at = [2, 0]; let from = 3; let wet = [];
    for i in 0..10 {
        let k = at[0] * 3 + at[1];
        let ends = pipe_ends(kinds[k], this.val("p" + k));
        if !ends.contains(from) || wet.contains(k) { return #{ wet: wet, out: false }; }
        wet.push(k);
        let way = if ends[0] == from { ends[1] } else { ends[0] };
        at = [at[0] + [-1, 0, 1, 0][way], at[1] + [0, 1, 0, -1][way]];
        if at == [0, 3] { return #{ wet: wet, out: true }; }
        if at[0] < 0 || at[0] > 2 || at[1] < 0 || at[1] > 2 { return #{ wet: wet, out: false }; }
        from = (way + 2) % 4;
    }
    #{ wet: wet, out: false }
}
fn work2() {
    this.v.flow = if this.val("fire") > 0 && this.pipe_flow().out { 1 } else { 0 };
    let a = this.val("a"); let b = this.val("b"); let c = if this.val("valve") > 0 { this.val("c") } else { 0 };
    this.v.g1 = a + b; this.v.g2 = b + c; this.v.g3 = a + c;
}
fn build_spanner(c) { rod(0.0, 0.0, 0.0, 0.12, 0.62, c, 0, 0); hoop(0.0, 0.38, 0.0, 0.2, 0.09, c); hoop(0.0, -0.38, 0.0, 0.16, 0.08, c); }
fn build_hammer(c) { rod(0.0, -0.08, 0.0, 0.1, 0.7, "#c8483c", 0, 0); bx(0.0, 0.24, 0.0, 0.46, 0.2, 0.18, c); }
fn tool(i) { ["r2 spanner", "r2 hammer", "r2 cog"][i] }
fn room2(c, near) {
    let open = this.opened();
    let brass = "#e0a93a"; let steel = "#9fb2c0"; let red = "#c8483c"; let copper = "#d98352";
    let fire = this.val("fire") > 0; let on = this.val("flow") > 0;
    if model("r2 spanner") { build_spanner(steel); end_model(); }
    if model("r2 hammer") { build_hammer(steel); end_model(); }
    if model("r2 cog") { cog(0.0, 0.0, 0.0, 0.42, 0.12, 8, brass, 0.0); end_model(); }
    if this.shows(0, c) {
        if model("r2 boiler") {
            can(-1.55, 0.2, 0.75, 1.7, 2.0, 1.0, copper); solid_ball(#{ x: -1.55, y: 2.2, z: 0.75, w: 1.7, h: 0.8, d: 1.7, color: copper }); for y in [0.35, 1.15, 2.05] { can(-1.55, y, 0.75, 1.78, 0.12, 1.0, brass); }
            rod(-1.55, 2.8, 0.75, 0.34, 0.9, "#7d6a8c", 0, 0); bx(-1.55, 0.0, 0.75, 1.9, 0.24, 1.6, "#3b4a63", "stone");
            bx(-1.55, 0.44, 1.5, 0.94, 0.74, 0.24, "#3b4a63"); bx(-1.55, 0.52, 1.56, 0.74, 0.58, 0.18, "#241a3a");
            plate(-1.1, 1.62, 1.5, 0.36, 0.1, "#fff8e6");
            bx(1.2, 0.5, 0.02, 2.2, 2.2, 0.12, "#25495c"); rod(-0.35, 0.92, 0.2, 0.2, 0.95, copper, 0, 90); rod(2.55, 2.28, 0.2, 0.2, 0.8, copper, 0, 90);
            end_model();
        }
        put(0, "r2 boiler", 0.0, 0.0, 0.0);
        if model("r2 firedoor") { bx(0.36, -0.3, 0.0, 0.72, 0.58, 0.09, "#5b6b85"); for i in 0..3 { bx(0.2 + i * 0.16, -0.16, 0.05, 0.07, 0.3, 0.04, "#ffb04a"); } egg(0.64, -0.06, 0.08, 0.1, 0.1, 0.1, brass); end_model(); }
        put(0, "r2 firedoor", -1.92, 0.81, 1.68, #{ turn: glide("firedoor", if this.val("box") > 0 { -115.0 } else { 0.0 }) });
        if this.val("coal") > 0 { if model("r2 coals") { for i in 0..7 { solid_ball(#{ x: -0.25 + (i % 4) * 0.17, y: (i / 4) * 0.1, z: luck(i) * 0.1, size: 0.2, color: "#3a3550", look: "rock", seed: i }); } end_model(); } put(0, "r2 coals", -1.55, 0.6, 1.6); }
        if fire { for i in 0..4 { let at = world(0, -1.76 + i * 0.14, 0.78 + wave(7.0, i) * 0.05, 1.62); solid_ball(#{ x: at[0], y: at[1], z: at[2], w: 0.17, h: 0.36 + wave(9.0, i * 2) * 0.09, d: 0.14, color: ["#ff8a2a", "#ffc83d"][i % 2], look: "glow" }); } }
        if model("r2 striker") { bx(0.0, -0.14, 0.0, 0.3, 0.28, 0.12, red); rod(0.0, 0.0, 0.12, 0.1, 0.16, brass, 90, 0); end_model(); }
        put(0, "r2 striker", -0.86, 0.95, 1.36, #{ turn: 40.0 });
        // The pipes
        let wet = if fire { this.pipe_flow().wet } else { [] };
        let kinds = pipe_kinds();
        for k in 0..9 {
            let hot = wet.contains(k);
            let name = "r2 pipe " + kinds[k] + hot;
            if model(name) {
                let p = if hot { "#ff9a5c" } else { "#a9b6c4" };
                bx(0.0, -0.34, -0.06, 0.68, 0.68, 0.06, if hot { "#5a3f63" } else { "#38637a" });
                if kinds[k] == "s" { rod(0.0, 0.0, 0.08, 0.2, 0.7, p, 0, 90); } else { rod(0.0, 0.18, 0.08, 0.2, 0.36, p, 0, 0); rod(0.18, 0.0, 0.08, 0.2, 0.36, p, 0, 90); solid_ball(#{ x: 0, y: 0, z: 0.08, size: 0.26, color: p }); }
                for s in [-1, 1] { if kinds[k] == "s" { rod(s * 0.29, 0.0, 0.08, 0.27, 0.1, brass, 0, 90); } } if kinds[k] == "b" { rod(0.0, 0.29, 0.08, 0.27, 0.1, brass, 0, 0); rod(0.29, 0.0, 0.08, 0.27, 0.1, brass, 0, 90); }
                end_model();
            }
            // (Turned past the last way, a pipe goes on in the same direction)
            put(0, name, 1.2 + (k % 3 - 1) * 0.7, 1.6 - (k / 3 - 1) * 0.7, 0.16, #{ roll: glide("pipe" + k, (this.val("p" + k) + this.val("p" + k + "t") * (if kinds[k] == "s" { 2 } else { 4 })) * 90.0) });
        }
    }
    if this.shows(1, c) {
        if model("r2 panel" + open) {
            bx(-1.35, 0.35, 0.05, 2.6, 2.3, 0.14, "#25495c"); bolts(-1.35, 1.5, 0.14, 0.01, 1, 0.01, brass); for x in [-2.5, -0.2] { for y in [0.5, 2.5] { egg(x, y, 0.13, 0.12, 0.12, 0.08, brass); } }
            for i in 0..3 { plate(-2.15 + i * 0.8, 1.95, 0.16, 0.72, 0.12, brass); plate(-2.15 + i * 0.8, 1.95, 0.2, 0.6, 0.12, "#fff8e6"); rod(-2.15 + i * 0.8, 1.35, 0.16, 0.12, 0.6, copper, 0, 0); }
            rod(-1.75, 1.42, 0.17, 0.1, 0.8, copper, 0, 90); rod(-0.95, 1.3, 0.17, 0.1, 0.8, copper, 0, 90);
            if !open { bx(1.5, 0.0, 0.0, 2.1, 2.75, 0.16, "#2b3f5c"); } for s in [-1, 1] { bx(1.5 + s * 0.98, 0.0, 0.1, 0.2, 2.75, 0.24, brass); } bx(1.5, 2.62, 0.1, 2.16, 0.22, 0.24, brass);
            end_model();
        }
        put(1, "r2 panel" + open, 0.0, 0.0, 0.0);
        for i in 0..3 {
            let x = -2.15 + i * 0.8;
            let g = if on { this.val("g" + (i + 1)) } else { 0 };
            put(1, "r2 needle", x, 1.95, 0.29, #{ roll: glide("gauge" + i, -120.0 + g * 40.0) + if on { wave(9.0, i) * 1.6 } else { 0.0 } });
            let goal = (-120.0 + [4, 5, 3][i] * 40.0) / 57.29578;
            if model("r2 notch") { solid_can(#{ x: 0, y: 0, z: 0, w: 0.13, h: 0.13, top: 0.0, color: "#2f9e55", roll: 180 }); end_model(); }
            put(1, "r2 notch", x + sin(goal) * 0.31, 1.95 + cos(goal) * 0.31, 0.29, #{ roll: goal * 57.29578 });
            let has = i < 2 || this.val("valve") > 0;
            if model("r2 stub") { plate(0.0, 0.0, 0.0, 0.2, 0.2, steel); end_model(); }
            put(1, "r2 stub", x, 0.85, 0.22);
            if has { if model("r2 valve" + i) { hoop(0.0, 0.0, 0.0, 0.52, 0.1, [red, "#2f7de0", "#2f9e55"][i]); for k in 0..2 { rod(0.0, 0.0, 0.0, 0.07, 0.5, brass, 0, k * 90 + 45); } plate(0.0, 0.0, 0.02, 0.18, 0.12, brass); end_model(); } put(1, "r2 valve" + i, x, 0.85, 0.36, #{ roll: glide("valve" + i, (this.val(["a", "b", "c"][i]) + this.val(["a", "b", "c"][i] + "t") * 4) * 90.0) }); }
        }
        let up = glide("r2door", if this.opened() { 2.3 } else { 0.0 });
        for i in 0..4 {
            let name = "r2 door" + if i == 2 { " window" } else { "" };
            if model(name) { bx(0.0, 0.0, 0.0, 1.78, 0.65, 0.14, "#4f8fa3"); bx(0.0, 0.03, 0.05, 1.7, 0.1, 0.1, dim("#4f8fa3", 0.25)); if i == 2 { hoop(0.0, 0.35, 0.1, 0.44, 0.09, brass); plate(0.0, 0.35, 0.06, 0.4, 0.1, "#8fe0ff"); } end_model(); }
            put_slat(1, name, 1.5, i * 0.65, 0.1, up * 1.14, 2.6);
        }
        // The bolts the pistons pull
        let out = glide("bolts", if this.val("open") > 0 { 0.5 } else { 0.0 });
        if model("r2 bolt") { rod(0.0, 0.0, 0.0, 0.2, 0.8, steel, 0, 90); plate(0.0, 0.0, 0.0, 0.0, 0.0, steel); end_model(); }
        for y in [0.9, 1.6] { put(1, "r2 bolt", 0.72 - out, y, 0.3); }
        if near == "valves" { for i in 0..3 { words_on(1, -2.15 + i * 0.8, 0.45, 0.2, "" + (if on { this.val(["a", "b", "c"][i]) } else { 0 }), 0.0, "light"); } }
    }
    if this.shows(2, c) {
        if model("r2 tools") {
            bx(0.0, 0.7, 0.04, 4.6, 2.0, 0.1, "#8d5fc0", "wood"); bx(0.0, 0.0, 0.5, 3.6, 0.8, 0.8, "#4b3a78", "wood"); bx(0.0, 0.8, 0.5, 3.8, 0.12, 0.96, "#6d56a8", "wood");
            can(-1.2, 0.92, 0.5, 0.4, 0.44, 0.9, red); can(1.3, 0.92, 0.5, 0.5, 0.26, 1.1, steel); rod(0.2, 1.0, 0.55, 0.16, 0.9, copper, 0, 90);
            end_model();
        }
        put(2, "r2 tools", 0.0, 0.0, 0.0);
        let n = 0;
        for g in [[0, 3, -1.7], [1, 2, -0.1], [2, 4, 1.0]] { for i in 0..g[1] { let row = if g[0] == 2 { i / 2 } else { 0 }; let col = if g[0] == 2 { i % 2 } else { i }; put(2, tool(g[0]), g[2] + col * 0.55, if g[0] == 2 { 2.28 - row * 0.6 } else { 1.95 }, 0.2, #{ size: 1.0, roll: if g[0] == 2 { 0.0 } else { wave(1.0, n) * 2.0 } }); n += 1; } }
    }
    if this.shows(3, c) {
        if model("r2 coal") {
            for i in 0..16 { solid_ball(#{ x: -1.6 + luck(i) * 1.3 - 0.65, y: 0.16 + luck(i + 20) * 0.5 * (1.0 - (luck(i) - 0.5).abs() * 1.6), z: 0.55 + luck(i + 40) * 0.6, size: 0.44 + luck(i + 7) * 0.2, color: "#4a4466", look: "rock", seed: i }); }
            bx(-2.45, 0.0, 0.7, 0.14, 0.8, 1.4, "#6d56a8", "wood"); bx(-0.75, 0.0, 0.7, 0.14, 0.8, 1.4, "#6d56a8", "wood"); bx(-1.6, 0.0, 1.36, 1.6, 0.34, 0.12, "#8d5fc0", "wood");
            bx(1.3, 0.0, 0.55, 1.9, 2.3, 0.9, "#b8463c"); bx(1.3, 2.26, 0.55, 2.0, 0.12, 1.0, dim("#b8463c", 0.25)); bx(1.3, 0.12, 1.0, 1.7, 0.86, 0.05, dim("#b8463c", 0.18)); bx(1.3, 1.18, 0.99, 1.76, 0.96, 0.05, dim("#b8463c", 0.3));
            for x in [-1.0, 0.0] { rod(x - 1.2, 2.5, 0.14, 0.05, 0.4, "#f4e3b0", 0, 0); }
            end_model();
        }
        put(3, "r2 coal", 0.0, 0.0, 0.0);
        if this.val("shovel") == 0 { let at = world(3, -0.45, 0.85, 1.25); draw_item("shovel", #{ x: at[0], y: at[1], z: at[2], turn: 90, roll: 38, size: 1.4 }); }
        if model("r2 locker") { bx(0.86, -0.46, 0.0, 1.72, 0.92, 0.08, "#d85a4c"); bx(0.86, -0.2, 0.05, 1.1, 0.44, 0.08, "#2b3f5c"); end_model(); }
        put(3, "r2 locker", 0.44, 1.66, 1.03, #{ turn: glide("locker", if this.val("cab") > 0 { -105.0 } else { 0.0 }) });
        if this.val("cab") > 0 && this.val("got-valve") == 0 { let at = world(3, 1.3, 1.66, 1.06); draw_item("valve", #{ x: at[0], y: at[1], z: at[2], turn: 90, size: 0.8 }); }
        if this.val("cab") == 0 {
            for i in 0..3 { put(3, "ring", 0.97 + i * 0.33, 1.68, 0.98, #{ tilt: glide("num" + i, (this.val("d" + (i + 1)) + this.val("d" + (i + 1) + "t") * 6) * 60.0) }); put(3, tool(i), 0.97 + i * 0.33, 1.98, 1.12, #{ size: 0.26 }); }
            if near == "locker" { for i in 0..3 { words_on(3, 0.97 + i * 0.33, 1.675, 1.143, "" + this.val("d" + (i + 1)), 0.2, "ink"); } }
        }
    }
    // The middle: a flywheel, which turns once there's steam
    if this.shows(4, c) {
    if model("r2 base") { bx(0.0, 0.0, 0.0, 1.5, 0.3, 0.9, "#3b4a63", "stone"); for s in [-1, 1] { bx(0.0, 0.3, s * 0.32, 0.4, 0.8, 0.14, steel); } end_model(); }
    put(4, "r2 base", 0.0, 0.0, 0.0);
    if model("r2 fly") { hoop(0.0, 0.0, 0.0, 1.5, 0.2, red); for i in 0..3 { rod(0.0, 0.0, 0.0, 0.12, 1.45, brass, 0, i * 60); } plate(0.0, 0.0, 0.0, 0.4, 0.3, brass); end_model(); }
    solid_model("r2 fly", #{ x: 0, y: 1.06, z: 0, turn: 0, roll: if on { (this.time * -120.0) % 360.0 } else { 12.0 } });
    if on { for i in 0..5 { let up = (this.time * 0.5 + i * 0.2) % 1.0; let at = world(0, -1.55 + sin(i * 2.0 + up * 3.0) * 0.15, 3.2 + up * 1.8, 0.75); if this.shows(0, c) { solid_ball(#{ x: at[0], y: at[1], z: at[2], size: 0.3 + up * 0.6, color: fade("#ffffff", 0.5 * (1.0 - up)) }); } } }
    }
    this.duck_at(-1.75, 1.9, c, -24.0);
}

/* ---- 3. The Lookout ---- */

fn work3() { }
// What there is to see each way the periscope looks: a lighthouse, a whale, a gull, an island, a ship, and nothing
fn sights() { ["The lighthouse", "A whale", "A gull on a rock", "An island", "A ship", "Open sea"] }
fn scope_mid() { [0.5, 0.72, 0.4] }
// Which part of its pattern the light is at: 1 for a short flash, 2 for a long one, 0 in between
fn flash_now() { let t = this.time % 6.0; let at = 0.4; for i in 0..4 { let long = if [2, 1, 1, 2][i] == 2 { 0.9 } else { 0.3 }; if t >= at && t < at + long { return i + 1; } at += long + 0.5; } 0 }
fn draw_scope() {
    let m = scope_mid(); let x = m[0]; let y = m[1]; let r = m[2];
    let t = this.time;
    plain_rect(-1.6, -0.6, 4.2, 2.8, 0.0, "#120d33f0");
    plain_oval(x - r - 0.03, y - r - 0.03, r * 2.0 + 0.06, r * 2.0 + 0.06, "#e0a93a"); 
    let h = this.val("head");
    plain_oval(x - r, y - r, r * 2.0, r * 2.0, "#7fd0f5");
    plain_oval(x - 0.3, y - 0.27, 0.16, 0.05, "#ffffffb0"); plain_oval(x + 0.1, y - 0.22, 0.2, 0.055, "#ffffffb0");
    switch h {
        0 => {
            triangle(x - 0.2, y + 0.04, 0.44, 0.18, "#6d6a8f");
            for i in 0..4 { let w = 0.13 - i * 0.012; rect(x - w / 2.0, y + 0.03 - i * 0.075, w, 0.077, 0.006, if i % 2 == 0 { "#d6473f" } else { "#fff8ee" }); }
            let f = this.flash_now();
            rect(x - 0.045, y - 0.27, 0.09, 0.065, 0.01, if f > 0 { "#ffe98a" } else { "#4a4470" }); triangle(x - 0.06, y - 0.32, 0.12, 0.055, "#d6473f");
            if f > 0 { glow(x - 0.22, y - 0.4, 0.44, 0.34, 0.3, "#ffe98aa0"); }
            // (The flashes in pencil, so nobody has to count time)
            rect(x - 0.17, y + 0.235, 0.34, 0.075, 0.02, "#fff8e6");
            let at = x - 0.135; for i in 0..4 { let w = if [2, 1, 1, 2][i] == 2 { 0.085 } else { 0.03 }; plain_rect(at, y + 0.26, w, 0.026, 0.013, if f == i + 1 { "#d6473f" } else { "ink" }); at += w + 0.022; }
        }
        1 => {
            let b = wave(1.0, 0) * 0.008;
            goo(#{ name: "whale", x: x - 0.2, y: y - 0.13 + b, w: 0.42, h: 0.27, color: "#4f6fd0", foot: 0.4, eyes: "round", mood: "happy" });
            for i in 0..3 { let a = (i - 1) * 0.1; tube([[x + a * 0.3, y - 0.12 + b], [x + a, y - 0.27 + b], [x + a * 1.9, y - 0.23 + b + wave(3.0, i) * 0.01]], 0.026, "#ffffff"); }
        }
        2 => { oval(x - 0.16, y + 0.03, 0.32, 0.14, "#6d6a8f"); oval(x - 0.08, y - 0.07, 0.16, 0.12, "#ffffff"); oval(x + 0.03, y - 0.13, 0.08, 0.08, "#ffffff"); sign("arrow", x + 0.1, y - 0.112, 0.04, 0.034, "#ff9a3c"); plain_oval(x + 0.075, y - 0.105, 0.014, 0.014, "ink"); }
        3 => {
            oval(x - 0.27, y + 0.01, 0.54, 0.16, "#f3dfae");
            for i in 0..5 { let px = x - 0.2 + i * 0.1; let py = y - 0.12 - (i % 2) * 0.05; line(px, y + 0.05, px + 0.008, py, 0.016, "#9a5f3c"); for k in 0..4 { sign("leaf", px - 0.035 + [-0.03, 0.03, -0.022, 0.022][k], py - 0.035 + [0.0, 0.0, -0.02, -0.02][k], 0.075, 0.05, "#3fae58", [200, -20, 230, -50][k]); } }
        }
        4 => {
            let b = wave(1.2, 1) * 0.007;
            rect(x - 0.2, y + 0.03 + b, 0.4, 0.1, 0.04, "#c8483c"); for i in 0..2 { let mx = x - 0.09 + i * 0.18; line(mx, y + 0.04 + b, mx, y - 0.24 + b, 0.012, "#6b4a3a"); rect(mx - 0.075, y - 0.21 + b, 0.15, 0.17, 0.03, "#fff8ee"); }
        }
        _ => { for i in 0..3 { sign("arrow", x - 0.16 + i * 0.13, y - 0.13 + (i % 2) * 0.05, 0.04, 0.025, "#4a4470", -90); } }
    }
    // (The sea hides what's below its line, and stays inside the round of glass)
    for i in 0..18 { let yy = y + 0.085 + i * 0.0175; let d = yy + 0.009 - y; if d < r { let w = sqrt(r * r - d * d); plain_rect(x - w, yy, w * 2.0, 0.0182, 0.0, mix("#2f8fd0", "#1b4f9a", i / 18.0)); } }
    if h == 0 { rect(x - 0.17, y + 0.235, 0.34, 0.075, 0.02, "#fff8e6"); let f = this.flash_now(); let at = x - 0.135; for i in 0..4 { let w = if [2, 1, 1, 2][i] == 2 { 0.085 } else { 0.03 }; plain_rect(at, y + 0.26, w, 0.026, 0.013, if f == i + 1 { "#d6473f" } else { "ink" }); at += w + 0.022; } }
    for i in 0..5 { let wx = x - 0.28 + ((i * 0.14 + t * 0.02) % 0.56); plain_rect(wx, y + 0.13 + (i % 3) * 0.035, 0.07, 0.008, 0.004, "#ffffff70"); }
    line(x - r, y, x - r + 0.05, y, 0.006, "ink"); line(x + r - 0.05, y, x + r, y, 0.006, "ink");
    ring(x - r - 0.03, y - r - 0.03, r * 2.0 + 0.06, r * 2.0 + 0.06, 0.035, "#e0a93a");
    badge(sights()[h], 0.25, 1.15, 0.5);
}
fn room3(c, near) {
    let open = this.opened();
    let brass = "#e0a93a"; let steel = "#9fb2c0"; let red = "#c8483c";
    if this.shows(0, c) {
        if model("r3 front") {
            bx(0.0, 1.25, 0.0, 4.4, 1.7, 0.12, "#24606b"); for x in [-1.45, 0.0, 1.45] { solid_block(#{ x: x, y: 2.1, z: 0.05, w: 1.3, h: 1.4, d: 0.1, round: 0.05, color: "#1c7fae" }); } for x in [-2.17, -0.725, 0.725, 2.17] { bx(x, 1.3, 0.1, 0.16, 1.62, 0.18, brass); } for y in [1.28, 2.8] { bx(0.0, y, 0.1, 4.5, 0.16, 0.2, brass); }
            tip(0.0, 0.62, 0.72, 4.3, 0.9, 1.0, "#2b4f63", "plain", 0, -14, 0); bx(0.0, 0.0, 0.6, 4.1, 0.62, 0.9, "#24414f");
            for i in 0..5 { let x = -1.95 + i * 0.3; egg(x, 1.03, 0.6, 0.16, 0.12, 0.16, [red, "#ffd23f", "#2f9e55", "#58b8f0", "#ff8a5c"][i], "glow"); }
            can(1.55, 1.02, 0.7, 0.7, 0.1, 0.9, brass); rod(1.55, 1.3, 0.7, 0.12, 0.5, brass, 0, 0); solid_can(#{ x: 1.55, y: 1.62, z: 0.8, w: 0.6, h: 0.5, top: 0.3, round: 0.03, color: brass, tilt: -90 });
            end_model();
        }
        put(0, "r3 front", 0.0, 0.0, 0.0);
        let sun = this.val("up") > 0;
        for i in 0..2 { let on = if i == 0 { "S" } else { "L" }; if model("r3 horn" + i) { can(0.0, 0.0, 0.0, 0.42, 0.14, 0.9, brass); can(0.0, 0.1, 0.0, 0.32, 0.14, 0.9, if i == 0 { "#2f7de0" } else { red }); if i == 0 { solid_ball(#{ x: 0, y: 0.25, z: 0, w: 0.1, h: 0.05, d: 0.1, color: "#ffffff" }); } else { solid_block(#{ x: 0, y: 0.25, z: 0, w: 0.22, h: 0.05, d: 0.08, round: 0.02, color: "#ffffff" }); } end_model(); } put(0, "r3 horn" + i, 0.1 + i * 0.6, 1.02 - (changed("horn" + i, this.val("h" + i)) * 0.06), 0.72, #{ tilt: 14 }); }
        if this.val("cord") > 0 { let at = world(0, 1.55, 1.98, 0.7); draw_item("horn-cord", #{ x: at[0], y: at[1], z: at[2], turn: 0, size: 0.7 }); }
        if near == "horn" && this.val("cord") > 0 { for i in 0..4 { let p = spot_on(0, 0.05 + i * 0.22, 1.42, 0.55); plain_oval(p.x - 0.018, p.y - 0.018, 0.036, 0.036, if i < this.val("tune") { "gold" } else { "#ffffff50" }); } }
    }
    if this.shows(1, c) {
        if model("r3 chart") {
            bx(0.0, 0.95, 0.0, 3.4, 1.9, 0.1, "#8d5fc0", "wood"); bx(0.0, 1.05, 0.05, 3.2, 1.7, 0.08, "#fff3d6"); bx(0.0, 0.0, 0.5, 2.6, 0.7, 0.7, "#4b3a78", "wood"); bx(0.0, 0.7, 0.5, 2.8, 0.1, 0.84, "#6d56a8", "wood");
            can(-0.9, 0.8, 0.5, 0.36, 0.3, 1.0, brass); solid_ball(#{ x: 0.8, y: 1.0, z: 0.5, size: 0.42, color: "#58b8f0" }); rod(0.8, 0.86, 0.5, 0.3, 0.1, brass, 0, 0);
            end_model();
        }
        put(1, "r3 chart", 0.0, 0.0, 0.0);
        if near == "chart" {
            let p = spot_on(1, 0.0, 1.9, 0.12); let s = 1.0 / (0.728 * p.far);
            text("Know your neighbors", p.x, p.y - 0.62 * s, 0.17 * s, "ink");
            for i in 0..3 { let x = p.x + (i - 1) * 1.0 * s; let y = p.y + 0.02 * s; sight_mark(i, x, y - 0.08 * s, s); text("How many?", x, y + 0.34 * s, 0.115 * s, "soft"); if i < 2 { plain_sign("arrow", x + 0.4 * s, y - 0.12 * s, 0.18 * s, 0.18 * s, red, 0); } }
            sign("star", p.x - 1.35 * s, p.y + 0.5 * s, 0.17 * s, 0.17 * s, "gold"); text_left("The light blinks. Answer it the same way!", p.x - 1.12 * s, p.y + 0.59 * s, 0.115 * s, "ink");
        }
    }
    if this.shows(2, c) {
        if model("r3 cab" + open) {
            bx(-1.2, 0.0, 0.5, 2.0, 2.2, 0.9, "#6d56a8", "wood"); bx(-1.2, 2.16, 0.5, 2.12, 0.12, 1.02, "#8d74cc", "wood"); bx(-1.2, 0.9, 0.96, 1.72, 1.1, 0.02, "#3a2c66"); bx(-1.2, 0.12, 0.97, 1.76, 0.66, 0.05, "#8d74cc", "wood"); egg(-1.2, 0.4, 1.0, 0.14, 0.14, 0.12, brass);
            if !open { bx(1.4, 0.0, 0.03, 1.9, 2.8, 0.16, "#2b3f5c"); } for s in [-1, 1] { bx(1.4 + s * 0.9, 0.0, 0.1, 0.18, 2.8, 0.24, brass); } bx(1.4, 2.7, 0.1, 1.98, 0.2, 0.24, brass);
            end_model();
        }
        put(2, "r3 cab" + open, 0.0, 0.0, 0.0);
        if model("r3 cabdoor") { bx(0.88, -0.55, 0.0, 1.76, 1.1, 0.08, "#a48be0", "wood"); bx(0.88, -0.24, 0.05, 1.2, 0.5, 0.06, "#2b3f5c"); end_model(); }
        put(2, "r3 cabdoor", -2.08, 1.45, 1.0, #{ turn: glide("cab3", if this.val("cab") > 0 { -108.0 } else { 0.0 }) });
        if this.val("cab") > 0 && this.val("got-cord") == 0 { let at = world(2, -1.2, 1.42, 1.02); draw_item("horn-cord", #{ x: at[0], y: at[1], z: at[2], turn: 180, size: 0.85 }); }
        if this.val("cab") == 0 {
            for i in 0..3 { put(2, "ring", -1.55 + i * 0.35, 1.42, 0.94, #{ tilt: glide("cnum" + i, (this.val("d" + (i + 1)) + this.val("d" + (i + 1) + "t") * 7) * 51.4) }); }
            if near == "cab" { for i in 0..3 { words_on(2, -1.55 + i * 0.35, 1.415, 1.103, "" + this.val("d" + (i + 1)), 0.2, "ink"); let p = spot_on(2, -1.55 + i * 0.35, 1.82, 1.06); sight_mark(i, p.x, p.y, 0.5 / (0.728 * p.far)); } }
        }
        let wide = glide("door3", if this.opened() { -110.0 } else { 0.0 });
        if model("r3 door") { bx(0.82, 0.0, 0.0, 1.64, 2.7, 0.12, "#4fa9ad"); hoop(0.82, 1.9, 0.08, 0.6, 0.12, brass); plate(0.82, 1.9, 0.04, 0.54, 0.1, "#8fe0ff"); bx(0.82, 0.3, 0.07, 1.2, 0.8, 0.06, "#3b878f"); hoop(1.35, 1.2, 0.14, 0.3, 0.08, red); end_model(); }
        put(2, "r3 door", 0.58, 0.02, 0.14, #{ turn: wide });
        let lamp = if this.val("tune") > 3 { "#5fe07a" } else { "#7a3340" };
        if model("r3 lamp" + lamp) { solid_ball(#{ x: 0, y: 0, z: 0, size: 0.24, color: lamp, look: if lamp == "#5fe07a" { "glow" } else { "plain" } }); end_model(); }
        put(2, "r3 lamp" + lamp, 1.4, 3.02, 0.2);
    }
    if this.shows(3, c) {
        if model("r3 pump") {
            bx(-1.4, 0.0, 0.6, 1.3, 0.3, 1.0, "#24414f"); can(-1.6, 0.3, 0.6, 0.56, 1.0, 1.0, brass); can(-1.6, 1.28, 0.6, 0.64, 0.12, 1.0, steel); rod(-1.6, 2.1, 0.3, 0.16, 1.6, steel, 0, 0); bx(-1.0, 0.3, 0.6, 0.14, 1.1, 0.16, steel);
            bx(1.3, 0.4, 0.06, 1.8, 2.0, 0.2, "#25495c"); bx(1.3, 0.75, 0.18, 0.3, 1.2, 0.1, "#16293a"); plate(0.75, 1.9, 0.2, 0.56, 0.1, "#fff8e6"); hoop(0.75, 1.9, 0.24, 0.56, 0.09, brass);
            rod(0.0, 2.3, 0.14, 0.08, 0.7, brass, 0, 90); for x in [-0.25, 0.25] { egg(x, 2.18, 0.2, 0.1, 0.1, 0.1, brass); }
            end_model();
        }
        put(3, "r3 pump", 0.0, 0.0, 0.0);
        if model("r3 handle") { rod(0.0, 0.0, 0.0, 0.1, 1.5, red, 0, 90); solid_ball(#{ x: 0.74, y: 0, z: 0, size: 0.24, color: "#ffd23f" }); end_model(); }
        let p = this.val("pumped");
        put(3, "r3 handle", -1.1, 1.42, 0.62, #{ roll: glide("pump", if p % 2 == 1 { 24.0 } else { -18.0 }) });
        if this.val("cloth") == 0 { let at = world(3, 0.0, 1.95, 0.24); draw_item("cloth", #{ x: at[0], y: at[1], z: at[2], turn: 90, tilt: 78, size: 0.72 }); }
        if model("r3 lever") { rod(0.0, 0.0, 0.18, 0.12, 0.42, steel, 90, 0); solid_ball(#{ x: 0, y: 0, z: 0.42, size: 0.32, color: "#2f9e55" }); end_model(); }
        put(3, "r3 lever", 1.3, 1.78 - glide("ballast", this.val("up") * 0.85), 0.24);
        put(3, "r2 needle", 0.75, 1.9, 0.27, #{ roll: glide("depth", if this.val("up") > 0 { -110.0 } else { 95.0 }) });
    }
    // The middle: the periscope
    if this.shows(4, c) {
    let down = glide("scope", 0.95 - min(this.val("pumped"), 3) * 0.3166);
    if model("r3 floor") { can(0.0, 0.0, 0.0, 1.2, 0.12, 0.95, brass); can(0.0, 0.1, 0.0, 0.6, 0.14, 0.9, steel); end_model(); }
    put(4, "r3 floor", 0.0, 0.0, 0.0);
    if model("r3 scope") { can(0.0, -0.4, 0.0, 0.34, 4.0, 1.0, steel); bx(0.0, 1.35, 0.06, 0.62, 0.6, 0.5, "#2b6a74"); hoop(0.0, 1.66, 0.32, 0.34, 0.08, brass); plate(0.0, 1.66, 0.3, 0.3, 0.05, "#bff0ff"); for s in [-1, 1] { rod(s * 0.52, 1.5, 0.06, 0.12, 0.5, red, 0, 90); } can(0.0, 2.2, 0.0, 0.46, 0.14, 1.0, brass); end_model(); }
    put(4, "r3 scope", 0.0, 0.0 - down, 0.0);
    if this.val("clean") == 0 { if model("r3 jam") { for i in 0..4 { solid_ball(#{ x: -0.08 + luck(i) * 0.16, y: -0.07 + luck(i + 5) * 0.14, z: 0, w: 0.15, h: 0.13, d: 0.05, color: "#d0305a" }); } end_model(); } put(4, "r3 jam", 0.0, 1.66 - down, 0.36); }
    }
    this.duck_at(1.9, 1.6, c, 10.0);
    if near == "scope" && this.val("peek") > 0 { this.draw_scope(); }
}
// A small picture of each neighbor
fn sight_mark(i, x, y, s) {
    if i == 0 { oval(x - 0.2 * s, y - 0.06 * s, 0.4 * s, 0.24 * s, "#4f6fd0"); triangle(x + 0.12 * s, y - 0.12 * s, 0.16 * s, 0.14 * s, "#4f6fd0"); plain_oval(x - 0.13 * s, y + 0.02 * s, 0.04 * s, 0.04 * s, "light"); line(x - 0.03 * s, y - 0.06 * s, x - 0.03 * s, y - 0.2 * s, 0.03 * s, "#58b8f0"); }
    else if i == 1 { oval(x - 0.24 * s, y + 0.08 * s, 0.48 * s, 0.12 * s, "#e0b860"); line(x, y + 0.1 * s, x + 0.02 * s, y - 0.12 * s, 0.035 * s, "#9a5f3c"); for k in 0..3 { plain_sign("leaf", x - 0.08 * s + (k - 1) * 0.1 * s, y - 0.2 * s, 0.17 * s, 0.12 * s, "#2f9e55", [205, -90, -25][k]); } }
    else { rect(x - 0.2 * s, y + 0.07 * s, 0.4 * s, 0.11 * s, 0.03 * s, "#c8483c"); line(x, y + 0.08 * s, x, y - 0.2 * s, 0.025 * s, "#6b4a3a"); triangle(x + 0.01 * s, y - 0.18 * s, 0.18 * s, 0.22 * s, "#58a0e8"); }
}

/* ---- 4. The Cuckoo Wall ---- */

fn work4() { let h = this.val("h"); let on = this.val("hand") > 0; this.v.night = if on && (h >= 9 || h < 5) { 1 } else { 0 }; this.v.cuckoo = if on && h == 3 { 1 } else { 0 }; this.v.mouse = if on && h == 7 { 1 } else { 0 }; }
// A round clock's face, flat, with its short hand at an hour
fn clock_face(x, y, s, hour, color) {
    plain_oval(x - s / 2.0, y - s / 2.0, s, s, color); plain_oval(x - s * 0.43, y - s * 0.43, s * 0.86, s * 0.86, "#fffdf2");
    for i in 0..12 { let a = i * 0.5236; plain_oval(x + sin(a) * s * 0.36 - s * 0.02, y - cos(a) * s * 0.36 - s * 0.02, s * 0.04, s * 0.04, "ink"); }
    if hour >= 0 { let a = hour * 0.5236; line(x, y, x + sin(a) * s * 0.22, y - cos(a) * s * 0.22, s * 0.06, "bad"); line(x, y, x, y - s * 0.31, s * 0.035, "ink"); }
}
fn stars_in(points, x, y, s) { for i in 0..points.len() { let p = points[i]; let q = points[(i + 1) % points.len()]; line(x + p[0] * s, y + p[1] * s, x + q[0] * s, y + q[1] * s, s * 0.03, "#ffffff60"); } for p in points { let b = s * 0.13; plain_sign("star", x + p[0] * s - b / 2.0, y + p[1] * s - b / 2.0, b, b, "#ffe98a"); } }
fn room4(c, near) {
    let open = this.opened();
    let brass = "#e0a93a"; let plum = "#7a4fb0"; let pale = "#c9a4ec"; let night = this.val("night") > 0;
    if this.shows(0, c) {
        if model("r4 master") {
            plate(0.0, 1.95, 0.04, 2.5, 0.2, plum, "wood"); hoop(0.0, 1.95, 0.18, 2.35, 0.16, brass); plate(0.0, 1.95, 0.14, 2.1, 0.1, "#fffaf0");
            for i in 0..12 { let a = i * 0.5236; tip(sin(a) * 0.86, 1.95 + cos(a) * 0.86, 0.22, 0.07, if i % 3 == 0 { 0.28 } else { 0.16 }, 0.05, "#3a2c66", "plain", 0, 0, a * 57.29578); }
            bx(0.0, 0.0, 0.4, 2.0, 0.6, 0.6, plum, "wood"); bx(0.0, 0.56, 0.4, 2.2, 0.1, 0.72, pale, "wood"); for x in [-2.2, 2.2] { cog(x, 2.2, 0.1, 0.8, 0.12, 12, "#b98a3a", 0.0); cog(x * 0.95, 1.4, 0.1, 0.56, 0.12, 9, "#c8584a", 0.0); }
            end_model();
        }
        put(0, "r4 master", 0.0, 0.0, 0.0);
        if model("r4 long") { rod(0.0, 0.4, 0.0, 0.06, 0.84, "#2b3f5c", 0, 0); plate(0.0, 0.0, 0.0, 0.22, 0.12, brass); end_model(); }
        let turned = glide("hour", (this.val("h") + this.val("ht") * 12) * 30.0);
        put(0, "r4 long", 0.0, 1.95, 0.27, #{ roll: turned * 12.0 });
        if this.val("hand") > 0 { if model("r4 short") { rod(0.0, 0.26, 0.0, 0.1, 0.56, "#d23c4e", 0, 0); solid_block(#{ x: 0, y: 0.52, z: 0, w: 0.22, h: 0.22, d: 0.06, round: 0.02, color: "#d23c4e", roll: 45 }); end_model(); } put(0, "r4 short", 0.0, 1.95, 0.34, #{ roll: turned }); }
        if model("r4 crank") { can(0.0, 0.0, 0.0, 0.5, 0.14, 0.9, brass); hoop(0.0, 0.3, 0.0, 0.36, 0.1, "#d23c4e"); end_model(); }
        put(0, "r4 crank", 0.0, 0.66, 0.45, #{ turn: turned * 3.0 });
        if near == "master" { for i in 0..12 { let a = i * 0.5236; words_on(0, sin(a) * 0.62, 1.95 + cos(a) * 0.62, 0.26, "" + if i == 0 { 12 } else { i }, 0.2, "#3a2c66"); } }
    }
    if this.shows(1, c) {
        // The tall clock, which is the way out
        if model("r4 tall" + open) {
            bx(0.0, 0.0, 0.5, 2.0, 0.4, 1.0, plum, "wood"); if !open { bx(0.0, 0.4, 0.2, 1.7, 1.75, 0.36, "#2c1f55", "wood"); } for s in [-1, 1] { bx(s * 0.82, 0.4, 0.5, 0.22, 1.75, 0.86, plum, "wood"); } bx(0.0, 2.1, 0.5, 2.0, 1.05, 1.0, plum, "wood"); plate(0.0, 2.62, 1.0, 0.86, 0.1, brass); plate(0.0, 2.62, 1.04, 0.74, 0.1, "#fffaf0"); solid_can(#{ x: 0, y: 3.35, z: 0.5, w: 2.0, h: 0.5, top: 0.3, round: 0.03, color: pale }); egg(0.0, 3.55, 0.5, 0.2, 0.24, 0.2, brass);
            bx(-1.9, 0.0, 0.5, 1.0, 0.9, 0.8, "#4b9a8f", "wood"); can(-1.9, 0.9, 0.5, 0.5, 0.5, 1.2, "#ff9a5c"); for i in 0..4 { solid_stalk(#{ x: -1.9 + (i - 1.5) * 0.1, y: 1.3, z: 0.5, w: 0.1, h: 0.8, top: 0.3, lean_x: (i - 1.5) * 0.3, color: "#3fae58" }); }
            end_model();
        }
        put(1, "r4 tall" + open, 0.0, 0.0, 0.0);
        let swing = if this.val("bob") > 0 && this.val("wound") > 0 { sin(this.time * 2.6) * 14.0 } else { 0.0 };
        if model("r4 rod") { rod(0.0, -0.45, 0.0, 0.05, 0.9, "#c9ced8", 0, 0); end_model(); }
        // (It draws up out of the way when the clock opens)
        let up = glide("r4 up", if open { 1.35 } else { 0.0 });
        put(1, "r4 rod", 0.0, 2.05 + up, 0.6, #{ roll: swing });
        if this.val("bob") > 0 { let a = swing / 57.29578; let at = world(1, 0.0 - sin(a) * 0.95, 2.05 + up - cos(a) * 0.95, 0.6); draw_item("bob", #{ x: at[0], y: at[1], z: at[2], turn: -90, size: 1.0 }); }
        if model("r4 glass") { bx(0.7, 0.0, 0.0, 1.4, 1.66, 0.07, "#cfe8ff40"); for x in [0.05, 1.35] { bx(x, 0.0, 0.0, 0.12, 1.7, 0.1, pale, "wood"); } for y in [0.0, 1.6] { bx(0.7, y, 0.0, 1.4, 0.12, 0.1, pale, "wood"); } end_model(); }
        put(1, "r4 glass", -0.7, 0.42, 0.96, #{ turn: glide("glass", if this.opened() { -115.0 } else { 0.0 }) });
        if model("r4 hole") { plate(0.0, 0.0, 0.0, 0.2, 0.05, "#2b2340"); end_model(); }
        put(1, "r4 hole", 0.62, 2.3, 1.02);
        if near == "tall" { let p = spot_on(1, 0.0, 2.62, 1.1); let s = 0.72 / (0.728 * p.far); clock_face(p.x, p.y, s, 0, brass); let q = spot_on(1, 0.0, 0.2, 1.03); text("I open at twelve", q.x, q.y, 0.15 / (0.728 * q.far), "#ffe9b0"); }
    }
    if this.shows(2, c) {
        // The cuckoo's house, and the mouse's below
        if model("r4 cuckoo") {
            bx(-1.1, 1.75, 0.3, 1.5, 1.1, 0.6, "#c8584a", "wood"); for s in [-1, 1] { tip(-1.1 + s * 0.45, 3.0, 0.34, 1.16, 0.12, 0.8, "#4b9a8f", "wood", 0, 0, s * 34); } plate(-1.1, 2.0, 0.62, 0.42, 0.06, "#fffaf0"); bx(-1.1, 2.32, 0.6, 0.5, 0.44, 0.04, "#2c1f55");
            for s in [-1, 1] { rod(-1.1 + s * 0.3, 1.3, 0.3, 0.04, 0.9, brass, 0, 0); egg(-1.1 + s * 0.3, 0.72 + s * 0.12, 0.3, 0.2, 0.32, 0.2, "#8a5c3a"); }
            bx(1.3, 0.0, 0.5, 1.8, 0.8, 0.8, plum, "wood"); bx(1.3, 0.78, 0.5, 2.0, 0.1, 0.92, pale, "wood"); bx(1.3, 0.0, 0.92, 0.7, 0.62, 0.04, "#2c1f55"); solid_can(#{ x: 1.3, y: 0.62, z: 0.92, w: 0.7, h: 0.04, round: 0.0, color: "#2c1f55", tilt: 90 }); 
            bx(0.45, 1.5, 0.05, 0.8, 0.9, 0.06, "#fff8e6"); bx(2.2, 1.5, 0.05, 0.8, 0.9, 0.06, "#fff8e6");
            can(1.9, 0.88, 0.5, 0.36, 0.3, 0.8, "#58b8f0"); can(0.8, 0.88, 0.5, 0.3, 0.5, 0.7, "#ffc83d");
            end_model();
        }
        put(2, "r4 cuckoo", 0.0, 0.0, 0.0);
        let out = glide("cuckoo", this.val("cuckoo") * 0.5);
        if model("r4 shutter") { for s in [-1, 1] { bx(s * 0.13, -0.22, 0.0, 0.25, 0.44, 0.05, "#ffd23f"); } end_model(); }
        if out < 0.04 { put(2, "r4 shutter", -1.1, 2.54, 0.63); } else {
            let at = world(2, -1.1, 2.36, 0.42 + out);
            solid_goo(#{ name: "cuckoo", x: at[0], y: at[1] + 0.02, z: at[2], size: 0.42, color: "#ffd23f", turn: 180, mood: "joy", wears: ["wings"] });
            if this.val("got-winder") == 0 { let k = world(2, -1.1, 2.42, 0.86 + out * 0.4); draw_item("winder", #{ x: k[0], y: k[1], z: k[2], turn: 180, size: 0.34 }); }
        }
        let m = glide("mouse", this.val("mouse") * 1.0);
        if m > 0.03 { let at = world(2, 1.3, 0.0, 0.75 + m * 0.75); solid_goo(#{ name: "mouse", x: at[0], y: 0.0, z: at[2], size: 0.56, color: "#b9b2cc", turn: 180, mood: if this.val("fed") > 0 { "joy" } else { "sad" }, wears: ["bear_ears", "curly_tail"] }); }
        if this.val("mouse") > 0 && this.val("fed") > 0 && this.val("got-bob") == 0 { let at = world(2, 0.75, 0.35, 1.5); draw_item("bob", #{ x: at[0], y: at[1], z: at[2], turn: 180, size: 0.6 }); }
        if near == "cuckoo" || near == "mouse" {
            let p = spot_on(2, 0.45, 2.0, 0.12); let s = 1.0 / (0.728 * p.far); clock_face(p.x, p.y + 0.08 * s, 0.56 * s, 3, "#c8584a"); text("Cuckoo", p.x, p.y - 0.33 * s, 0.14 * s, "ink");
            let q = spot_on(2, 2.2, 2.0, 0.12); clock_face(q.x, q.y + 0.08 * s, 0.56 * s, 7, "#8a86a0"); text("Mouse", q.x, q.y - 0.33 * s, 0.14 * s, "ink");
        }
    }
    if this.shows(3, c) {
        if model("r4 window") {
            bx(0.0, 1.1, 0.0, 3.0, 1.9, 0.12, pale, "wood"); bx(0.0, 0.95, 0.14, 3.2, 0.14, 0.4, pale, "wood"); bx(-1.9, 0.0, 0.5, 1.3, 0.76, 0.86, plum, "wood"); bx(-1.9, 0.74, 0.5, 1.46, 0.1, 0.98, pale, "wood");
            bx(1.6, 0.0, 0.5, 1.4, 0.5, 0.9, "#4b9a8f"); for i in 0..3 { tip(1.6, 0.56 + i * 0.13, 0.5, 1.0 - i * 0.12, 0.12, 0.7, ["#ff9a5c", "#58b8f0", "#ffd23f"][i], "plain", i * 13 - 10, 0, 0); }
            end_model();
        }
        put(3, "r4 window", 0.0, 0.0, 0.0);
        let sky_name = if night { "r4 dark sky" } else { "r4 day sky" };
        if model(sky_name) { bx(0.0, 0.0, 0.0, 2.72, 1.62, 0.06, if night { "#1c1650" } else { "#8fd6ff" }); if night { egg(1.0, 1.1, 0.02, 0.34, 0.34, 0.08, "#fff3c4", "glow"); } else { egg(-0.8, 0.9, 0.0, 0.5, 0.5, 0.1, "#ffd84a", "glow"); for i in 0..3 { egg(0.3 + i * 0.26, 0.7 + (i % 2) * 0.1, 0.02, 0.5, 0.3, 0.1, "#ffffff"); } } end_model(); }
        put(3, sky_name, 0.0, 1.24, 0.06);
        if model("r4 bars") { bx(0.0, 0.0, 0.0, 0.1, 1.7, 0.08, pale, "wood"); end_model(); }
        for x in [-0.46, 0.46] { put(3, "r4 bars", x, 1.2, 0.13); }
        if near == "window" && night { let p = spot_on(3, 0.0, 2.05, 0.12); let s = 1.0 / (0.728 * p.far);
            stars_in([[0.12, -0.26], [-0.1, -0.2], [-0.2, 0.0], [-0.1, 0.2], [0.12, 0.26], [0.0, 0.0]], p.x - 0.9 * s, p.y, s);
            stars_in([[0.0, 0.26], [-0.26, 0.0], [-0.14, -0.2], [0.0, -0.08], [0.14, -0.2], [0.26, 0.0]], p.x, p.y, s);
            stars_in([[0.0, -0.28], [0.17, 0.04], [0.1, 0.22], [-0.1, 0.22], [-0.17, 0.04]], p.x + 0.9 * s, p.y + 0.05 * s, s); }
        // The music box
        if model("r4 box") { open_box(0.0, 0.0, 1.0, 0.44, 0.66, "#d0406c", "plain", [], brass); bx(0.0, 0.1, 0.0, 0.92, 0.27, 0.58, dim("#d0406c", 0.62)); bx(0.0, 0.05, 0.33, 0.8, 0.34, 0.04, "#2c1f55"); end_model(); }
        put(3, "r4 box", -1.9, 0.84, 0.55);
        if model("r4 boxlid") { bx(0.0, 0.0, 0.33, 1.06, 0.12, 0.72, "#e86a92"); solid_ball(#{ x: 0, y: 0.16, z: 0.33, size: 0.16, color: brass }); end_model(); }
        put(3, "r4 boxlid", -1.9, 1.28, 0.22, #{ tilt: glide("musicbox", if this.val("box") > 0 { -80.0 } else { 0.0 }) });
        for i in 0..3 { put(3, "ring", -2.15 + i * 0.25, 1.06, 0.78, #{ tilt: glide("box" + i, (this.val("r" + (i + 1)) + this.val("r" + (i + 1) + "t") * 5) * 72.0), size: 0.86 }); }
        if near == "box" { for i in 0..3 { mark(3, -2.15 + i * 0.25, 1.068, 0.93, five()[this.val("r" + (i + 1))], 0.115, "ink"); } }
        if this.val("box") > 0 && this.val("got-cheese") == 0 { let at = world(3, -1.9, 1.42, 0.55); draw_item("cheese", #{ x: at[0], y: at[1], z: at[2], turn: 90, size: 0.5 }); }
    }
    // The middle: tea, and a cake that somebody sliced with the wrong thing
    if this.shows(4, c) {
        if model("r4 table") { can(0.0, 0.0, 0.0, 0.7, 0.1, 0.9, plum); can(0.0, 0.08, 0.0, 0.24, 0.66, 0.9, pale); can(0.0, 0.72, 0.0, 1.7, 0.12, 1.0, pale, "wood"); can(0.0, 0.84, 0.0, 0.96, 0.04, 1.0, "#ffffff"); can(0.0, 0.88, 0.0, 0.8, 0.34, 0.98, "#ff9ab8"); can(0.0, 1.2, 0.0, 0.82, 0.08, 0.96, "#ffffff"); for i in 0..7 { let a = i * 0.9; egg(sin(a) * 0.32, 1.26, cos(a) * 0.32, 0.12, 0.12, 0.12, "#d23c4e"); } can(0.62, 0.84, 0.3, 0.22, 0.2, 1.2, "#58b8f0"); can(-0.62, 0.84, 0.32, 0.22, 0.2, 1.2, "#ffd23f"); end_model(); }
        put(4, "r4 table", 0.0, 0.0, 0.0);
        if this.val("got-hand") == 0 { draw_item("hand", #{ x: 0.0, y: 1.5, z: 0.0, roll: 196, turn: 20, size: 0.8 }); }
    }
    this.duck_at(1.75, 1.8, c, 14.0);
}

/* ---- 5. The Gear Loft ---- */

// Places for gears: the motor, four pegs, and the wheels of the lift and the door, as [x, y] on the back wall
fn pegs() { [[-1.9, 1.15], [-1.22, 1.32], [-0.62, 1.99], [-0.45, 1.24], [0.6, 1.18]] }
fn gear_size(id) { switch id { 1 => 0.3, 2 => 0.45, 3 => 0.6, _ => 0.4 } }
fn work5() {
    let run = this.val("sail") > 0;
    this.v.turning = if run { 1 } else { 0 };
    // Peg 1 holds the small one, peg 2 the large one to the lift, peg 3 the middle one, and peg 4 the large one to the door
    let one = run && this.val("g1") == 1;
    this.v.lifting = if one && this.val("g2") == 3 { 1 } else { 0 };
    this.v.opening = if one && this.val("g3") == 2 && this.val("g4") == 3 { 1 } else { 0 };
}
fn gear_name(k) { ["", "gear-s", "gear-m", "gear-l"][k] }
fn gear_color(k) { ["#a87ad0", "#d6473f", "#2f9e55", "#e9b949"][k] }
fn draw_gear(k, x, y, turn) {
    if model("big gear" + k) { let r = gear_size(k); cog(0.0, 0.0, 0.0, r * 2.0 * 0.92, 0.18, [10, 8, 12, 16][k], gear_color(k), 0.0); end_model(); }
    put(0, "big gear" + k, x, y, 0.3, #{ roll: turn });
}
fn room5(c, near) {
    let open = this.opened();
    let brass = "#e0a93a"; let plum = "#7a4fb0"; let pale = "#c9a4ec"; let run = this.val("turning") > 0;
    if this.shows(0, c) {
        if model("r5 wall" + open) {
            bx(-0.55, 0.5, 0.04, 4.2, 2.3, 0.14, "#3a2c66"); for x in [-2.55, 1.45] { for y in [0.66, 2.64] { egg(x, y, 0.12, 0.14, 0.14, 0.1, brass); } }
            for i in 0..5 { let p = pegs()[i]; rod(p[0], p[1], 0.24, 0.12, 0.36, "#c9ced8", 90, 0); hoop(p[0], p[1], 0.12, [0.7, 0.5, 1.12, 0.8, 1.12][i], 0.03, "#ffffff"); }
            for p in [[0.3, 2.43], [1.55, 1.42]] { rod(p[0], p[1], 0.24, 0.12, 0.36, "#c9ced8", 90, 0); }
            // The shaft of the lift, up on the right, and the hatch
            bx(0.75, 2.86, 0.3, 1.4, 0.14, 0.6, pale, "wood"); rod(0.3, 2.66, 0.2, 0.04, 0.4, "#f4e3b0", 0, 0);
            if !open { bx(2.2, 0.0, 0.1, 1.2, 2.5, 0.2, "#4b2f6b", "wood"); } for s in [-1, 1] { bx(2.2 + s * 0.58, 0.0, 0.2, 0.14, 2.6, 0.24, pale, "wood"); } bx(2.2, 2.5, 0.2, 1.3, 0.16, 0.24, pale, "wood");
            end_model();
        }
        put(0, "r5 wall" + open, 0.0, 0.0, 0.0);
        let t = if run { this.time * 40.0 } else { 0.0 };
        draw_gear(0, -1.9, 1.15, t);
        for i in 1..5 { let k = this.val("g" + i); if k > 0 { let p = pegs()[i]; let turns = switch i { 1 => run, 2 => run && this.val("g1") > 0, 3 => run && this.val("g1") > 0, _ => run && this.val("g1") > 0 && this.val("g3") > 0 }; draw_gear(k, p[0], p[1], if turns { [0.0, -1.33, 0.67, 0.89, -0.67][i] * t } else { 0.0 }); } }
        let lift = this.val("lifting") > 0; let open = this.val("opening") > 0;
        draw_gear(0, 0.3, 2.43, if lift { t * -1.0 } else { 0.0 }); draw_gear(0, 1.55, 1.42, if open { t } else { 0.0 });
        let up = glide("r5 door", if this.opened() { 2.1 } else { 0.0 });
        if model("r5 door") { bx(0.0, 0.0, 0.0, 1.03, 0.615, 0.1, "#d0406c", "wood"); bx(0.0, 0.25, 0.04, 1.0, 0.12, 0.08, brass); end_model(); }
        for i in 0..4 { put_slat(0, "r5 door", 2.2, i * 0.615, 0.22, up * 1.24, 2.5); }
        let down = glide("lift", if this.val("lifted") > 0 { 0.0 } else { 1.0 });
        if model("r5 cage") { bx(0.0, 0.0, 0.0, 0.66, 0.08, 0.5, brass); for s in [-1, 1] { rod(s * 0.29, 0.3, 0.2, 0.05, 0.56, brass, 0, 0); } bx(0.0, 0.58, 0.0, 0.66, 0.07, 0.5, brass); end_model(); }
        put(0, "r5 cage", 1.05, 1.95 + down * 0.98, 0.32);
        if this.val("lifted") > 0 && this.val("got-m") == 0 { let at = world(0, 1.05, 2.3, 0.34); draw_item("gear-m", #{ x: at[0], y: at[1], z: at[2], turn: 0, size: 0.66 }); }
    }
    if this.shows(1, c) {
        // A window, and the cord of the sail on the roof
        if model("r5 sail") {
            bx(0.6, 1.0, 0.0, 2.5, 1.9, 0.12, pale, "wood"); bx(0.6, 1.14, 0.06, 2.24, 1.62, 0.06, "#8fd6ff"); for i in 0..3 { egg(-0.1 + i * 0.4, 1.4 + (i % 2) * 0.1, 0.1, 0.7, 0.3, 0.08, "#ffffff"); } bx(0.6, 0.86, 0.14, 2.7, 0.14, 0.4, pale, "wood");
            can(-1.7, 0.0, 0.6, 1.0, 1.0, 0.92, "#4b9a8f", "wood"); for y in [0.15, 0.75] { can(-1.7, y, 0.6, 1.04, 0.1, 1.0, brass); } can(0.6, 1.0, 0.24, 0.34, 0.3, 1.2, "#ff9a5c"); for i in 0..3 { egg(0.5 + i * 0.1, 1.28, 0.24, 0.16, 0.24, 0.16, ["#ff7a9c", "#ffd23f", "#ff7a9c"][i]); }
            end_model();
        }
        put(1, "r5 sail", 0.0, 0.0, 0.0);
        if model("r5 mill") { for i in 0..4 { solid_block(#{ x: sin(i * 1.5708) * 0.42, y: cos(i * 1.5708) * 0.42, z: 0, w: 0.26, h: 0.7, d: 0.04, round: 0.02, color: ["#d6473f", "#ffffff"][i % 2], roll: i * 90 }); } plate(0.0, 0.0, 0.03, 0.18, 0.1, brass); end_model(); }
        put(1, "r5 mill", 1.1, 1.95, 0.2, #{ roll: if run { (this.time * 160.0) % 360.0 } else { 20.0 } });
        let pull = this.val("sail") * 0.35;
        if model("r5 cord") { rod(0.0, 0.7, 0.0, 0.05, 1.5, "#f4e3b0", 0, 0); solid_ball(#{ x: 0, y: -0.1, z: 0, size: 0.28, color: "#d6473f" }); end_model(); }
        put(1, "r5 cord", -0.95, 2.0 - glide("cord", pull), 0.3);
    }
    if this.shows(2, c) {
        // Three stopped clocks: a round one, a square one, and one like a house
        if model("r5 clocks") {
            plate(-1.6, 2.0, 0.08, 1.2, 0.16, brass); plate(-1.6, 2.0, 0.14, 1.0, 0.1, "#fffaf0"); bx(0.0, 1.4, 0.08, 1.14, 1.14, 0.16, "#4b9a8f"); bx(0.0, 1.5, 0.14, 0.94, 0.94, 0.08, "#fffaf0"); bx(1.6, 1.36, 0.08, 1.1, 0.9, 0.16, "#d0406c"); for s in [-1, 1] { tip(1.6 + s * 0.3, 2.45, 0.1, 0.86, 0.12, 0.26, "#8f2a4a", "plain", 0, 0, s * 38); } plate(1.6, 1.86, 0.16, 0.76, 0.08, "#fffaf0");
            bx(0.0, 0.0, 0.5, 4.4, 0.6, 0.8, plum, "wood"); bx(0.0, 0.58, 0.5, 4.6, 0.1, 0.92, pale, "wood"); for i in 0..5 { let x = -1.8 + i * 0.9; can(x, 0.68, 0.5, 0.3, 0.2 + luck(i) * 0.3, 0.8, ["#58b8f0", "#ffd23f", "#ff9a5c", "#8fd160", "#ff7a9c"][i]); }
            end_model();
        }
        put(2, "r5 clocks", 0.0, 0.0, 0.0);
        for i in 0..3 { let x = -1.6 + i * 1.6; let y = [2.0, 1.97, 1.86][i]; put(2, "r2 needle", x, y, 0.24, #{ roll: [4, 9, 2][i] * 30.0, size: 1.1 }); }
        if near == "clocks" { for i in 0..3 { let x = -1.6 + i * 1.6; let y = [2.0, 1.97, 1.86][i]; for k in 0..12 { let a = k * 0.5236; words_on(2, x + sin(a) * 0.38 * [1.0, 0.95, 0.8][i], y + cos(a) * 0.38 * [1.0, 0.95, 0.8][i], 0.24, "" + if k == 0 { 12 } else { k }, 0.13, "ink"); } } }
    }
    if this.shows(3, c) {
        if model("r5 chest") {
            bx(-1.2, 0.0, 0.55, 2.0, 1.5, 0.95, plum, "wood"); bx(-1.2, 1.46, 0.55, 2.14, 0.12, 1.08, pale, "wood"); bx(-1.2, 0.12, 1.03, 1.8, 0.4, 0.04, pale, "wood"); egg(-1.2, 0.26, 1.06, 0.12, 0.12, 0.1, brass); bx(-1.2, 0.64, 0.98, 1.76, 0.7, 0.06, "#2c1f55");
            can(-1.7, 1.58, 0.5, 0.5, 0.42, 0.9, "#58b8f0"); egg(-0.8, 1.58, 0.5, 0.42, 0.5, 0.42, "#ff9a5c");
            can(1.4, 0.0, 0.7, 0.7, 0.1, 0.9, plum); can(1.4, 0.1, 0.7, 0.2, 0.9, 1.0, pale); egg(1.4, 1.0, 0.7, 0.74, 0.86, 0.6, "#f0c9a0"); 
            end_model();
        }
        put(3, "r5 chest", 0.0, 0.0, 0.0);
        if model("r5 hat") { can(0.0, 0.0, 0.0, 1.0, 0.08, 1.0, "#3a2c66"); can(0.0, 0.06, 0.0, 0.66, 0.5, 1.05, "#3a2c66"); can(0.0, 0.08, 0.0, 0.69, 0.12, 1.0, "#d6473f"); end_model(); }
        put(3, "r5 hat", 1.4 , 1.72 , 0.7, #{ roll: -6 });
        if model("r5 drawer") { bx(0.0, 0.0, 0.0, 1.74, 0.68, 0.08, "#a87ad0", "wood"); bx(0.0, 0.14, 0.05, 1.1, 0.42, 0.06, "#2c1f55"); bx(0.0, 0.04, -0.45, 1.6, 0.05, 0.86, "#4b2f6b", "wood"); for s in [-1, 1] { bx(s * 0.8, 0.04, -0.45, 0.06, 0.4, 0.86, "#6b3f80", "wood"); } end_model(); }
        let out = glide("r5drawer", this.val("drawer") * 0.7);
        put(3, "r5 drawer", -1.2, 0.65, 1.02 + out);
        for i in 0..3 { put(3, "ring", -1.53 + i * 0.33, 1.0, 1.0 + out, #{ tilt: glide("clk" + i, (this.val("d" + (i + 1)) + this.val("d" + (i + 1) + "t") * 12) * 30.0) }); }
        if near == "drawer" && this.val("drawer") == 0 { for i in 0..3 { let v = this.val("d" + (i + 1)); words_on(3, -1.53 + i * 0.33, 0.99, 1.163, "" + if v == 0 { 12 } else { v }, 0.165, "ink"); let p = spot_on(3, -1.53 + i * 0.33, 1.29, 1.12); let s = 0.17 / (0.728 * p.far); clock_shape(i, p.x, p.y, s); } }
        if this.val("drawer") > 0 && this.val("got-s") == 0 { let at = world(3, -1.2, 0.98, 1.36); draw_item("gear-s", #{ x: at[0], y: at[1], z: at[2], turn: 90, tilt: -60, size: 0.6 }); }
    }
    // The middle: a table whose top is a gear
    if this.shows(4, c) {
        if model("r5 leg") { can(0.0, 0.0, 0.0, 0.8, 0.12, 0.9, plum); can(0.0, 0.1, 0.0, 0.3, 0.62, 0.8, pale); end_model(); }
        put(4, "r5 leg", 0.0, 0.0, 0.0);
        if model("big gear3 flat") { cog(0.0, 0.0, 0.0, 1.1, 0.18, 16, gear_color(3), 0.0); end_model(); }
        if this.val("got-l") == 0 { solid_model("big gear3 flat", #{ x: 0, y: 0.8, z: 0, tilt: -90, size: 1.2 }); }
        let away = glide("tea", this.val("tea") * 1.0);
        if model("r5 tea") { can(0.0, 0.0, 0.0, 0.6, 0.05, 1.0, "#ffffff"); can(0.0, 0.05, 0.0, 0.34, 0.28, 1.25, "#58b8f0"); hoop(0.22, 0.2, 0.0, 0.18, 0.05, "#58b8f0"); end_model(); }
        put(4, "r5 tea", away * 1.0, 0.92 * (1.0 - away) + 0.02, away * 0.8);
    }
    this.duck_at(-1.8, 1.9, c, -16.0);
}
fn clock_shape(i, x, y, s) { switch i { 0 => plain_oval(x - s / 2.0, y - s / 2.0, s, s, "#e0a93a"), 1 => plain_rect(x - s / 2.0, y - s / 2.0, s, s, 0.0, "#4b9a8f"), _ => { plain_rect(x - s / 2.0, y - s * 0.1, s, s * 0.6, 0.0, "#d0406c"); plain_triangle(x - s * 0.62, y - s * 0.6, s * 1.24, s * 0.55, "#d0406c"); } } }

/* ---- 6. The Marble Clock ---- */

fn work6() { }
// The way a marble rolls, by how the three switches stand, as [x, y], and where it ends: 0 the drum, 1 to 3 the bells
fn marble_way(a, b, c) {
    let way = [[-0.0, 2.95], [0.0, 2.62]];
    if a == 0 { way += [[-0.95, 2.2], [-1.0, 1.95]]; if b == 0 { way += [[-1.55, 1.5], [-1.6, 1.05]]; } else { way += [[-0.55, 1.5], [-0.5, 1.05]]; } }
    else { way += [[0.95, 2.2], [1.0, 1.95]]; if c == 0 { way += [[0.55, 1.5], [0.6, 1.05]]; } else { way += [[1.55, 1.5], [1.6, 1.05]]; } }
    way
}
fn way_at(way, t) {
    let long = 0.0; for i in 1..way.len() { long += distance(way[i - 1][0], way[i - 1][1], way[i][0], way[i][1]); }
    let left = limit(t, 0.0, 1.0) * long;
    for i in 1..way.len() { let d = distance(way[i - 1][0], way[i - 1][1], way[i][0], way[i][1]); if left <= d { let k = left / d; return [way[i - 1][0] + (way[i][0] - way[i - 1][0]) * k, way[i - 1][1] + (way[i][1] - way[i - 1][1]) * k]; } left -= d; }
    way[way.len() - 1]
}
fn rail(x1, y1, x2, y2) { let long = distance(x1, y1, x2, y2); let roll = 90.0 - atan(x2 - x1, y2 - y1) * 57.29578; tip((x1 + x2) / 2.0, (y1 + y2) / 2.0 - 0.13, 0.36, long, 0.07, 0.26, "#e0a93a", "plain", 0, 0, 0.0 - roll); }
fn bell_signs() { ["", "star", "moon", "sun"] }
fn room6(c, near) {
    let open = this.opened();
    let brass = "#e0a93a"; let plum = "#7a4fb0"; let pale = "#c9a4ec";
    if this.shows(0, c) {
        if model("r6 machine") {
            bx(0.0, 0.3, 0.06, 4.5, 2.9, 0.16, "#2c2160"); bx(0.0, 0.0, 0.3, 4.7, 0.34, 0.7, plum, "wood"); for s in [-1, 1] { bx(s * 2.28, 0.0, 0.2, 0.22, 3.2, 0.4, plum, "wood"); }
            solid_can(#{ x: 0, y: 3.12, z: 0.36, w: 0.4, h: 0.34, top: 1.7, round: 0.02, color: "#58b8f0" });
            for way in [[0.0, 2.62, -0.95, 2.2], [0.0, 2.62, 0.95, 2.2], [-1.0, 1.95, -1.55, 1.5], [-1.0, 1.95, -0.55, 1.5], [1.0, 1.95, 0.55, 1.5], [1.0, 1.95, 1.55, 1.5]] { rail(way[0] * 0.9 + way[2] * 0.1, way[1] * 0.9 + way[3] * 0.1, way[2], way[3]); }
            for i in 0..40 { let x = -2.0 + luck(i) * 4.0; let y = 0.6 + luck(i + 50) * 2.4; egg(x, y, 0.14, 0.05, 0.05, 0.04, "#8f86c9"); }
            bx(-1.96, 0.96, 0.2, 0.58, 0.56, 0.22, plum, "wood"); bx(-1.96, 1.02, 0.3, 0.46, 0.44, 0.04, "#1a1240");
            can(-1.6, 0.36, 0.45, 0.66, 0.46, 1.0, "#d6473f"); can(-1.6, 0.8, 0.45, 0.6, 0.05, 1.0, "#fff3dc");
            for i in 0..3 { let x = [-0.5, 0.6, 1.6][i]; bx(x, 0.34, 0.45, 0.16, 0.2, 0.16, plum, "wood"); solid_can(#{ x: x, y: 0.74, z: 0.45, w: 0.62, h: 0.44, top: 0.45, round: 0.05, color: brass }); egg(x, 0.94, 0.45, 0.16, 0.16, 0.16, brass); }
            end_model();
        }
        put(0, "r6 machine", 0.0, 0.0, 0.0);
        if model("r6 flap") { bx(0.0, 0.0, 0.0, 0.09, 0.44, 0.3, "#5fd0a8"); plate(0.0, 0.0, 0.16, 0.18, 0.08, brass); end_model(); }
        for i in 0..3 { let p = [[0.0, 2.52], [-1.0, 1.86], [1.0, 1.86]][i]; if i == 2 && this.val("handle") == 0 { continue; } put(0, "r6 flap", p[0], p[1], 0.4, #{ roll: glide("flap" + i, if this.val("s" + (i + 1)) == 0 { 40.0 } else { -40.0 }) }); }
        if this.val("handle") == 0 { if model("r6 socket") { plate(0.0, 0.0, 0.0, 0.24, 0.12, "#5b6478"); end_model(); } put(0, "r6 socket", 1.0, 1.86, 0.44); }
        // A little door in the drum's side, which it knocks open
        if model("r6 hatch") { bx(0.24, -0.24, 0.0, 0.48, 0.48, 0.06, "#c9a4ec"); egg(0.4, -0.04, 0.04, 0.08, 0.08, 0.06, brass); end_model(); }
        put(0, "r6 hatch", -2.2, 1.24, 0.36, #{ turn: glide("drum", this.val("knocked") * -105.0) });
        if this.val("knocked") > 0 && this.val("got-handle") == 0 { let at = world(0, -1.98, 1.2, 0.34); draw_item("handle", #{ x: at[0], y: at[1], z: at[2], size: 0.42 }); }
        if model("r6 lever") { rod(0.0, 0.24, 0.0, 0.08, 0.5, "#c9ced8", 0, 0); solid_ball(#{ x: 0, y: 0.52, z: 0, size: 0.24, color: "#d6473f" }); plate(0.0, 0.0, 0.0, 0.24, 0.1, brass); end_model(); }
        put(0, "r6 lever", 0.75, 2.78, 0.4, #{ roll: glide("start", if this.rolling() < 0.5 { 50.0 } else { 0.0 }) });
        if this.val("marble") > 0 {
            let t = this.rolling() / 1.5;
            let v = this.v;
            let at = if t < 1.0 { way_at(marble_way(this.val("w1"), this.val("w2"), this.val("w3")), t * t * 0.45 + t * 0.55) } else { [0.0, 3.28] };
            if model("r6 ball") { solid_ball(#{ x: 0, y: 0, z: 0, size: 0.26, color: "#3f9cff" }); hoop(0.0, 0.0, 0.0, 0.245, 0.035, "#ffffff"); end_model(); }
            put(0, "r6 ball", at[0], at[1], 0.42, #{ roll: t * 700.0 });
        }
        if near == "machine" { for i in 0..3 { let x = [-0.5, 0.6, 1.6][i]; let p = spot_on(0, x, 0.68, 0.74); let s = 0.24 / (0.728 * p.far); sign(bell_signs()[i + 1], p.x - s / 2.0, p.y - s / 2.0, s, s, "#3a2c66"); }
            for i in 0..4 { let p = spot_on(0, -0.36 + i * 0.24, 0.17, 0.68); plain_oval(p.x - 0.016, p.y - 0.016, 0.032, 0.032, if i < this.val("tune") { "gold" } else { "#ffffff50" }); } }
    }
    if this.shows(1, c) {
        if model("r6 coats") {
            bx(0.0, 2.3, 0.06, 3.6, 0.24, 0.14, plum, "wood"); for i in 0..4 { rod(-1.35 + i * 0.9, 2.4, 0.22, 0.08, 0.26, brass, 90, 0); }
            for g in [[-1.35, "#d6473f"], [0.45, "#2f9e55"]] { solid_can(#{ x: g[0], y: 1.6, z: 0.3, w: 0.95, h: 1.5, top: 0.5, round: 0.1, color: g[1] }); for s in [-1, 1] { tip(g[0] + s * 0.4, 1.7, 0.32, 0.22, 1.0, 0.24, dim(g[1], 0.12), "plain", 0, 0, s * -14); } bx(g[0] + 0.12, 1.0, 0.7, 0.32, 0.3, 0.06, dim(g[1], 0.25)); for k in 0..3 { egg(g[0] - 0.05, 1.3 + k * 0.28, 0.62 - k * 0.07, 0.08, 0.08, 0.06, brass); } }
            can(-0.45, 2.1, 0.3, 0.7, 0.07, 1.0, "#3a2c66"); can(-0.45, 2.15, 0.3, 0.44, 0.3, 0.9, "#3a2c66"); solid_stalk(#{ x: 1.35, y: 1.35, z: 0.28, w: 0.3, h: 1.0, top: 0.8, color: "#58b8f0" });
            can(1.6, 0.0, 0.6, 0.6, 0.8, 1.1, "#4b9a8f"); rod(1.55, 0.9, 0.6, 0.07, 1.1, "#d0406c", 0, 8);
            end_model();
        }
        put(1, "r6 coats", 0.0, 0.0, 0.0);
        if this.val("pocket") > 0 && this.val("got-coin") == 0 { let at = world(1, 0.57, 1.36, 0.8); draw_item("coin", #{ x: at[0], y: at[1], z: at[2], turn: -90, size: 0.4 }); }
    }
    if this.shows(2, c) {
        if model("r6 gum") {
            can(-0.0, 0.0, 0.7, 0.9, 0.16, 0.9, "#d6473f"); can(0.0, 0.14, 0.7, 0.4, 0.5, 1.0, "#d6473f"); bx(0.0, 0.6, 0.7, 0.95, 0.7, 0.8, "#d6473f"); plate(0.0, 0.98, 1.12, 0.36, 0.1, brass); bx(0.0, 0.64, 1.1, 0.4, 0.16, 0.1, "#2c1f55"); can(0.0, 2.36, 0.7, 0.7, 0.16, 0.7, "#d6473f"); egg(0.0, 2.5, 0.7, 0.16, 0.14, 0.16, brass);
            for i in 0..22 { let a = i * 2.4; let r = 0.12 + luck(i) * 0.28; solid_ball(#{ x: sin(a) * r, y: 1.46 + luck(i + 9) * 0.36, z: 0.7 + cos(a) * r, size: 0.2, color: ["#ffd23f", "#58b8f0", "#ff7a9c", "#8fd160", "#ff9a5c"][i % 5] }); }
            solid_ball(#{ x: 0, y: 1.84, z: 0.7, size: 1.24, color: "#dff4ff3c" });
            bx(-1.9, 0.0, 0.5, 1.2, 1.9, 0.8, plum, "wood"); for y in [0.6, 1.2] { bx(-1.9, y, 0.6, 1.06, 0.07, 0.7, pale, "wood"); } for i in 0..4 { bx(-2.25 + i * 0.22, 1.27, 0.75, 0.16, 0.4 + luck(i) * 0.12, 0.4, ["#ffd23f", "#4b9a8f", "#d6473f", "#58b8f0"][i]); }
            end_model();
        }
        put(2, "r6 gum", 0.0, 0.0, 0.0);
        if model("r6 turn") { bx(0.0, -0.05, 0.0, 0.34, 0.1, 0.08, "#fff0c0"); end_model(); }
        put(2, "r6 turn", 0.0, 0.98, 1.2, #{ roll: glide("gum", this.val("gum") * 180.0) });
        if this.val("gum") > 0 && this.val("got-marble") == 0 { let at = world(2, 0.0, 0.78, 1.22); draw_item("marble", #{ x: at[0], y: at[1], z: at[2], turn: 180, size: 0.34 }); }
        // The door: a great clock's face
        if model("r6 frame" + open) { if !open { plate(1.75, 1.35, 0.0, 2.1, 0.14, "#2c1f55"); } hoop(1.75, 1.35, 0.1, 2.05, 0.16, brass); end_model(); }
        put(2, "r6 frame" + open, 0.0, 0.0, 0.0);
        if model("r6 door") { plate(0.92, 0.0, 0.0, 1.84, 0.12, "#fffaf0"); for i in 0..12 { let a = i * 0.5236; tip(0.92 + sin(a) * 0.72, cos(a) * 0.72, 0.08, 0.06, 0.18, 0.04, "#3a2c66", "plain", 0, 0, a * 57.29578); } rod(0.92, 0.25, 0.1, 0.07, 0.5, "#3a2c66", 0, 0); rod(1.14, 0.0, 0.1, 0.07, 0.44, "#3a2c66", 0, 90); plate(0.92, 0.0, 0.12, 0.16, 0.06, brass); end_model(); }
        put(2, "r6 door", 0.83, 1.35, 0.14, #{ turn: glide("r6 open", if this.opened() { -110.0 } else { 0.0 }) });
    }
    if this.shows(3, c) {
        // The cat's chair, and the music under it
        if model("r6 chair") {
            bx(-0.6, 0.0, 0.8, 1.7, 0.5, 1.3, "#d0406c"); bx(-0.6, 0.4, 0.86, 1.4, 0.26, 1.2, "#e86a92"); bx(-0.6, 0.3, 0.24, 1.7, 1.7, 0.36, "#d0406c"); for s in [-1, 1] { solid_block(#{ x: -0.6 + s * 0.85, y: 0.6, z: 0.8, w: 0.32, h: 0.7, d: 1.3, round: 0.14, color: "#b8305a" }); }
            bx(1.5, 0.0, 0.6, 1.1, 0.8, 0.9, plum, "wood"); can(1.5, 0.8, 0.6, 0.4, 0.06, 0.9, brass); rod(1.5, 1.1, 0.6, 0.06, 0.6, brass, 0, 0); can(1.5, 1.3, 0.6, 0.7, 0.4, 0.5, "#ffd23f"); bx(-0.6, 2.3, 0.05, 1.3, 0.7, 0.08, brass); bx(-0.6, 2.38, 0.08, 1.14, 0.54, 0.08, "#8fd6ff");
            end_model();
        }
        put(3, "r6 chair", 0.0, 0.0, 0.0);
        let gone = this.val("woke") > 0;
        if model("r6 sheet") { tip(0.0, 0.0, 0.0, 0.9, 0.03, 0.64, "#fff8e6", "plain", 12, 0, 0); for i in 0..4 { tip(-0.26 + i * 0.18, 0.03, 0.02, 0.1, 0.02, 0.1, "#3a2c66", "plain", 12, 0, 0); } end_model(); }
        put(3, "r6 sheet", -0.6, 0.69, 0.95);
        let cx = glide("cat", if gone { 1.0 } else { 0.0 });
        let at = world(3, -0.6 + cx * 1.05, 0.68 - cx * 0.66, 0.95 + cx * 1.0);
        solid_goo(#{ name: "cat", x: at[0], y: at[1] + sin(cx * 3.1416) * 0.5, z: at[2], size: 0.8, color: "#ff9a4a", turn: 90, mood: if gone { "angry" } else { "asleep" }, wears: ["cat_ears", "fox_tail"], marks: "stripes", mark: "#c8602a" });
    }
    this.duck_at(0.4, 0.2, c, 18.0);
}
// How long ago the marble set off, in seconds
fn rolling() { if this.ran == () { 99.0 } else { this.time - this.ran } }

/* ---- 7. The Ice Kitchen ---- */

fn work7() { }
fn penguin(x, y, z, s) { egg(x, y, z, s * 0.62, s * 0.9, s * 0.56, "#2b3f6c"); egg(x, y + s * 0.06, z + s * 0.12, s * 0.42, s * 0.66, s * 0.36, "#ffffff"); solid_ball(#{ x: x, y: y + s * 0.62, z: z + s * 0.27, w: s * 0.16, h: s * 0.09, d: s * 0.16, color: "#ff9a3c" }); for q in [-1, 1] { egg(x + q * s * 0.11, y + s * 0.68, z + s * 0.2, s * 0.09, s * 0.1, s * 0.07, "#1d1538"); egg(x + q * s * 0.16, y - s * 0.03, z + s * 0.2, s * 0.2, s * 0.08, s * 0.24, "#ff9a3c"); solid_ball(#{ x: x + q * s * 0.31, y: y + s * 0.42, z: z, w: s * 0.12, h: s * 0.5, d: s * 0.3, color: "#24345c", roll: q * -14 }); } }
fn room7(c, near) {
    let open = this.opened();
    let ice = "#cfeeff"; let blue = "#5fa9e6"; let deep = "#2f6fb4"; let brass = "#e0a93a"; let hot = this.val("hot") > 0;
    if this.shows(0, c) {
        if model("r7 stove") {
            bx(-1.2, 0.0, 0.7, 2.0, 1.0, 1.2, "#e8584a"); bx(-1.2, 1.0, 0.7, 2.1, 0.1, 1.3, "#3b4a63"); bx(-1.2, 0.16, 1.3, 1.3, 0.56, 0.06, "#8f2f2f"); bx(-1.2, 0.62, 1.34, 1.0, 0.07, 0.08, brass); can(-1.2, 1.08, 0.7, 0.9, 0.06, 1.0, "#20293c");
            solid_can(#{ x: -1.2, y: 2.75, z: 0.5, w: 1.8, h: 0.9, top: 0.35, round: 0.04, color: deep }); bx(-1.2, 2.3, 0.5, 1.9, 0.1, 1.1, brass);
            bx(1.3, 1.1, 0.06, 1.9, 1.5, 0.1, "#ffffff"); bx(1.3, 1.17, 0.1, 1.74, 1.34, 0.06, "#fff8e6"); bx(1.3, 0.0, 0.5, 2.1, 0.8, 0.8, blue); bx(1.3, 0.78, 0.5, 2.2, 0.12, 0.92, ice); can(0.7, 0.9, 0.5, 0.44, 0.34, 1.15, "#ffd23f"); egg(1.9, 0.9, 0.5, 0.4, 0.3, 0.4, "#ff9ab8");
            end_model();
        }
        put(0, "r7 stove", 0.0, 0.0, 0.0);
        if model("r7 pot") { solid_can(#{ x: 0, y: 0.32, z: 0, w: 1.0, h: 0.6, top: 1.08, round: 0.06, color: "#8a93a6" }); can(0.0, 0.58, 0.0, 0.98, 0.05, 1.0, "#2c3448"); for s in [-1, 1] { rod(s * 0.58, 0.44, 0.0, 0.1, 0.26, "#20293c", 90, 0); } end_model(); }
        put(0, "r7 pot", -1.2, 1.12, 0.7);
        let pot = this.val("pot");
        if pot == 1 { let at = world(0, -1.2, 1.98, 0.72); draw_item("ice-block", #{ x: at[0], y: at[1], z: at[2], roll: 8, size: 0.8 }); }
        if pot == 2 { if model("r7 water") { can(0.0, 0.0, 0.0, 0.94, 0.06, 1.0, "#58b8f0"); end_model(); } put(0, "r7 water", -1.2, 1.73, 0.7); if this.val("got-mold") == 0 { let at = world(0, -1.2, 1.92, 0.72); draw_item("mold", #{ x: at[0], y: at[1] + wave(1.4, 0) * 0.03, z: at[2], tilt: -30, size: 0.66 }); }
            if hot { for i in 0..4 { let up = (this.time * 0.6 + i * 0.25) % 1.0; let at = world(0, -1.2 + sin(i * 2.1 + up * 3.0) * 0.25, 1.85 + up * 0.7, 0.7); solid_ball(#{ x: at[0], y: at[1], z: at[2], size: 0.14 + up * 0.26, color: fade("#ffffff", 0.45 * (1.0 - up)) }); } } }
        if hot { for i in 0..6 { let a = i * 1.047; let at = world(0, -1.2 + sin(a) * 0.36, 1.18, 0.7 + cos(a) * 0.36); solid_ball(#{ x: at[0], y: at[1], z: at[2], w: 0.13, h: 0.24 + wave(8.0, i) * 0.05, d: 0.13, color: if i % 2 == 0 { "#ff8a2a" } else { "#ffc83d" }, look: "glow" }); } }
        if model("r7 knob") { plate(0.0, 0.0, 0.0, 0.32, 0.12, brass); bx(0.0, -0.13, 0.08, 0.08, 0.26, 0.08, "#fff0c0"); end_model(); }
        put(0, "r7 knob", -0.4, 0.84, 1.36, #{ roll: glide("stove", if hot { 90.0 } else { 0.0 }) });
        if near == "card" { let p = spot_on(0, 1.3, 1.85, 0.16); let s = 1.0 / (0.728 * p.far); text("Ice Keys", p.x, p.y - 0.5 * s, 0.2 * s, "ink"); let y = p.y - 0.24 * s; for i in 0..3 { let l = ["1  Dip the mold in water", "2  Freeze it, as cold as", "3  Keep it far from fire"][i]; text_left(l, p.x - 0.78 * s, y + i * 0.31 * s, 0.12 * s, "ink"); } text_left("there are penguins here", p.x - 0.6 * s, y + 0.46 * s, 0.108 * s, "soft"); }
    }
    if this.shows(1, c) {
        if model("r7 freezer") {
            bx(0.0, 0.0, 0.6, 2.4, 2.9, 1.1, "#e8f6ff"); bx(0.0, 0.1, 1.12, 2.2, 0.8, 0.08, "#b8def5"); bx(-0.4, 1.0, 1.1, 1.4, 1.7, 0.1, "#1f4f86"); bx(-0.4, 1.02, 0.9, 1.3, 0.08, 0.5, ice); bx(0.0, 2.86, 0.6, 2.5, 0.14, 1.2, blue);
            for i in 0..9 { solid_can(#{ x: -1.1 + i * 0.27, y: 2.8 - 0.12 - luck(i) * 0.08, z: 1.2, w: 0.13, h: 0.24 + luck(i) * 0.2, top: 0.0, color: "#f2fcff", tilt: 180 }); }
            plate(0.78, 2.3, 1.18, 0.62, 0.08, brass); plate(0.78, 2.3, 1.21, 0.52, 0.08, "#fffaf0"); bx(-2.1, 0.0, 0.5, 0.9, 0.7, 0.7, blue); egg(-2.1, 0.66, 0.5, 0.8, 0.6, 0.7, "#ffffff");
            end_model();
        }
        put(1, "r7 freezer", 0.0, 0.0, 0.0);
        let d = this.val("dial");
        put(1, "r2 needle", 0.78, 2.3, 1.29, #{ roll: glide("cold", -90.0 + d * 30.0), size: 1.1 });
        if near == "freezer" { for i in 0..7 { let a = (-90.0 + i * 30.0) / 57.29578; words_on(1, 0.78 + sin(a) * 0.36, 2.3 + cos(a) * 0.36, 1.3, "" + i, 0.13, "ink"); } }
        if this.val("in") > 0 { let at = world(1, -0.4, 1.4, 1.02); draw_item(if this.val("in") == 2 { "mold-ice" } else { "mold-full" }, #{ x: at[0], y: at[1], z: at[2], turn: -90, size: 0.86 }); }
        if model("r7 door") { bx(0.72, -0.85, 0.0, 1.44, 1.7, 0.12, "#f6fcff"); bx(0.72, -0.6, 0.07, 1.1, 1.2, 0.05, "#d3ecfa"); rod(1.26, 0.0, 0.16, 0.1, 0.7, "#8a93a6", 0, 0); solid_star(#{ x: 0.66, y: 0.1, z: 0.1, w: 0.4, h: 0.4, d: 0.05, color: blue }); end_model(); }
        put(1, "r7 door", -1.12, 1.85, 1.18, #{ turn: glide("fz", if this.val("fz") > 0 { -112.0 } else { 0.0 }) });
        if this.val("melted") == 0 { let at = world(1, 0.14, 1.85, 1.38); solid_block(#{ x: at[0], y: at[1], z: at[2], w: 0.34, h: 0.86, d: 0.34, round: 0.1, color: "#c8efffa0", look: "jelly" }); }
    }
    if this.shows(2, c) {
        // Shelves, with four penguins
        if model("r7 shelf") {
            for y in [1.15, 2.1] { bx(0.0, y, 0.24, 4.4, 0.12, 0.56, ice); bx(0.0, y - 0.08, 0.05, 4.4, 0.24, 0.1, blue); }
            penguin(-1.6, 1.27, 0.28, 0.66); penguin(0.7, 1.27, 0.28, 0.6); penguin(-0.5, 2.22, 0.28, 0.7); penguin(1.7, 2.22, 0.28, 0.56);
            can(-0.7, 1.27, 0.26, 0.4, 0.42, 0.9, "#ff9ab8"); can(1.5, 1.27, 0.26, 0.5, 0.24, 1.2, "#ffd23f"); egg(-1.7, 2.22, 0.26, 0.4, 0.44, 0.4, "#8fd160"); can(0.6, 2.22, 0.26, 0.36, 0.36, 0.8, "#ff9a5c");
            bx(0.0, 0.0, 0.5, 3.6, 0.7, 0.8, deep); bx(0.0, 0.68, 0.5, 3.8, 0.12, 0.94, ice);
            end_model();
        }
        put(2, "r7 shelf", 0.0, 0.0, 0.0);
        if this.val("got-ladle") == 0 { let at = world(2, 0.1, 1.0, 0.62); draw_item("ladle", #{ x: at[0], y: at[1], z: at[2], turn: 180, size: 0.66 }); }
    }
    if this.shows(3, c) {
        if model("r7 frame" + open) { if !open { bx(0.0, 0.0, 0.02, 2.3, 2.8, 0.16, deep); } for s in [-1, 1] { can(s * 1.12, 0.0, 0.24, 0.44, 2.7, 1.0, "#f2fcff"); egg(s * 1.12, 2.6, 0.24, 0.52, 0.5, 0.52, blue); } for i in 0..7 { let a = -1.2 + i * 0.4; solid_block(#{ x: sin(a) * 1.14, y: 2.5 + cos(a) * 0.5, z: 0.2, w: 0.44, h: 0.3, d: 0.36, round: 0.08, color: "#ffffff", roll: a * 40.0 }); }
            can(2.1, 0.0, 0.6, 0.8, 0.9, 1.0, blue); for i in 0..5 { egg(1.9 + (i % 3) * 0.18, 0.86 + (i / 3) * 0.14, 0.6 + (i % 2) * 0.16, 0.26, 0.24, 0.26, "#ffffff"); } bx(-2.1, 0.0, 0.5, 0.9, 1.2, 0.7, blue); can(-2.1, 1.2, 0.5, 0.4, 0.5, 0.8, "#ff9ab8"); end_model(); }
        put(3, "r7 frame" + open, 0.0, 0.0, 0.0);
        if model("r7 exit") { bx(0.92, 0.0, 0.0, 1.84, 2.6, 0.14, "#9fdcff"); solid_star(#{ x: 0.92, y: 1.8, z: 0.1, w: 0.8, h: 0.8, d: 0.08, color: "#ffffff" }); bx(0.92, 0.75, 0.08, 0.5, 0.5, 0.06, brass); plate(0.92, 1.06, 0.12, 0.13, 0.06, "#1d1538"); bx(0.92, 0.86, 0.11, 0.07, 0.2, 0.06, "#1d1538"); end_model(); }
        put(3, "r7 exit", -0.92, 0.02, 0.16, #{ turn: glide("r7 out", if this.opened() { -112.0 } else { 0.0 }) });
    }
    if this.shows(4, c) {
        if model("r7 table") { bx(0.0, 0.0, 0.0, 1.3, 0.7, 0.9, blue); bx(0.0, 0.7, 0.0, 1.7, 0.16, 1.2, "#ffffff"); can(0.56, 0.86, -0.3, 0.3, 0.06, 1.0, "#ffd23f"); end_model(); }
        put(4, "r7 table", 0.0, 0.0, 0.0);
        if this.val("got-block") == 0 { draw_item("ice-block", #{ x: 0.0, y: 1.16, z: 0.1, turn: 12, size: 0.86 }); }
    }
    this.duck_at(1.8, 1.8, c, 12.0);
}

/* ---- 8. The Hall of Light ---- */

// Five mirrors on a board of 5 by 5, as [row, column]. A mirror leans one way or the other: / is 0 and \ is 1
fn mirrors() { [[3, 2], [1, 2], (), [4, 2], [4, 4]] }
fn mirror_at(row, col) { let all = mirrors(); for i in 0..5 { if all[i] != () && all[i][0] == row && all[i][1] == col { return i + 1; } } 0 }
// Every square a sunbeam comes by, from the left into the fourth row, with where it leaves the board
fn light_way() {
    let at = [3, -1]; let way = 1; let all = [[3, -2], [3, -1]];
    for i in 0..30 {
        at = [at[0] + [-1, 0, 1, 0][way], at[1] + [0, 1, 0, -1][way]];
        all.push(at);
        if at[0] < 0 || at[0] > 4 || at[1] < 0 || at[1] > 4 { break; }
        let m = mirror_at(at[0], at[1]);
        if m > 0 && (m != 4 || this.val("set4") > 0) { way = if this.val("m" + m) == 0 { [1, 0, 3, 2][way] } else { [3, 2, 1, 0][way] }; }
    }
    all
}
fn work8() {
    this.v.hit = 0;
    if this.val("shutter") == 0 { return; }
    let all = this.light_way();
    let last = all[all.len() - 1];
    this.v.hit = if last == [1, 5] { 1 } else if last == [4, -1] { 2 } else if last == [-1, 4] { 3 } else { 0 };
}
fn board_x(col) { (col - 2) * 0.66 }
fn crystal(x, y, z, s, c, lit) { for i in 0..3 { solid_can(#{ x: x + [0.0, 0.22, -0.2][i] * s, y: y + [0.5, 0.3, 0.26][i] * s, z: z + [0.0, 0.08, 0.1][i] * s, w: [0.36, 0.24, 0.24][i] * s, h: [1.0, 0.6, 0.52][i] * s, top: 0.1, sides: 6, color: c, look: if lit { "glow" } else { "jelly" }, roll: [0, 22, -24][i] }); } }
fn room8(c, near) {
    let open = this.opened();
    let ice = "#cfeeff"; let blue = "#5fa9e6"; let deep = "#2f6fb4"; let brass = "#e0a93a"; let sun = this.val("shutter") > 0; let r = half();
    for i in 0..3 { for lit in [false, true] { let n = "crystal" + i + lit; if model(n) { crystal(0.0, 0.0, 0.0, 1.0, if lit { ["#ff9ad0", "#ffe27a", "#8af0c0"][i] } else { ["#a86a98b0", "#b09a50b0", "#4f9a80b0"][i] }, lit); end_model(); } } }
    let done = [this.val("chest") > 0, this.val("glow") > 0, this.val("open") > 0];
    if this.shows(0, c) {
        if model("r8 back" + open) {
            if !open { bx(1.32, 0.0, 0.02, 2.2, 2.7, 0.16, deep); } for s in [-1, 1] { can(1.32 + s * 1.04, 0.0, 0.24, 0.4, 2.6, 1.0, "#f2fcff"); } bx(1.32, 2.6, 0.2, 2.5, 0.24, 0.5, "#ffffff"); 
            bx(-1.5, 0.0, 0.5, 1.9, 2.0, 0.9, blue); bx(-1.5, 1.96, 0.5, 2.02, 0.14, 1.0, "#ffffff"); bx(-1.5, 0.9, 0.96, 1.6, 0.96, 0.03, "#1f4f86"); bx(-1.5, 0.14, 0.97, 1.66, 0.6, 0.05, ice); egg(-1.5, 0.4, 1.0, 0.14, 0.14, 0.12, brass); 
            end_model();
        }
        put(0, "r8 back" + open, 0.0, 0.0, 0.0);
        if model("r8 exit") { bx(0.86, 0.0, 0.0, 1.72, 2.5, 0.14, "#9fdcff"); for i in 0..3 { let a = i * 60; rod(0.86, 1.5, 0.1, 0.08, 1.1, "#ffffff", 0, a); } bx(1.4, 0.9, 0.1, 0.12, 0.4, 0.1, brass); end_model(); }
        put(0, "r8 exit", 0.46, 0.02, 0.16, #{ turn: glide("r8 out", if this.opened() { -112.0 } else { 0.0 }) });
        put(0, "crystal2" + done[2], 1.32, 2.84, 0.3, #{ size: 0.62 });
        if model("r8 cabdoor") { bx(0.82, -0.48, 0.0, 1.64, 0.96, 0.08, ice); bx(0.82, -0.2, 0.05, 1.1, 0.42, 0.06, "#1f4f86"); end_model(); }
        put(0, "r8 cabdoor", -2.32, 1.38, 1.0, #{ turn: glide("cab8", if this.val("cab") > 0 { -108.0 } else { 0.0 }) });
        if this.val("cab") > 0 && this.val("got-knob") == 0 { let at = world(0, -1.5, 1.34, 1.02); draw_item("knob", #{ x: at[0], y: at[1], z: at[2], size: 0.8 }); }
        if this.val("cab") == 0 { for i in 0..3 { put(0, "ring", -1.83 + i * 0.33, 1.39, 0.94, #{ tilt: glide("lr" + i, (this.val("r" + (i + 1)) + this.val("r" + (i + 1) + "t") * 5) * 72.0) }); if near == "cab" { mark(0, -1.83 + i * 0.33, 1.385, 1.1, five()[this.val("r" + (i + 1))], 0.125, "ink"); } } }
    }
    if this.shows(1, c) {
        if model("r8 chest") { open_box(0.7, 0.6, 1.7, 0.8, 1.0, "#d86aa8", "plain", [0.1, 1.3], brass); for i in 0..5 { let x = -2.2 + i * 0.5; can(x, 0.0, 0.3, 0.3, 1.0 + luck(i) * 1.2, 0.6, "#f2fcff"); } bx(0.7, 1.6, 0.06, 2.6, 1.1, 0.1, "#ffffff"); for i in 0..4 { solid_ball(#{ x: -0.1 + i * 0.5, y: 2.0 + luck(i) * 0.3, z: 0.14, w: 0.5, h: 0.4, d: 0.08, color: ["#b8e4ff", "#ffd0e8", "#d0f5e0", "#fff0c0"][i] }); } end_model(); }
        put(1, "r8 chest", 0.0, 0.0, 0.0);
        if model("r8 lid") { bx(0.0, 0.0, 0.52, 1.76, 0.2, 1.06, "#ec8ac0"); end_model(); }
        put(1, "r8 lid", 0.7, 0.8, 0.08, #{ tilt: glide("c8", if done[0] { -70.0 } else { 0.0 }) });
        put(1, "crystal0" + done[0], if done[0] { 1.9 } else { 0.7 }, if done[0] { 0.0 } else { 1.0 }, 0.6, #{ size: 0.8 });
        if done[0] && this.val("got-mirror") == 0 { let at = world(1, 0.7, 1.1, 0.7); draw_item("mirror", #{ x: at[0], y: at[1], z: at[2], turn: -90, size: 0.8 }); }
    }
    if this.shows(2, c) {
        // A carving in the ice, whose marks show when its crystal shines
        if model("r8 carving") { bx(0.0, 0.7, 0.06, 4.0, 1.9, 0.18, "#8fcdf2"); bx(0.0, 0.82, 0.12, 3.76, 1.66, 0.12, "#3a7fc4"); bx(0.0, 0.0, 0.4, 4.2, 0.6, 0.6, blue); bx(0.0, 0.58, 0.4, 4.4, 0.12, 0.74, "#ffffff"); end_model(); }
        put(2, "r8 carving", 0.0, 0.0, 0.0);
        put(2, "crystal1" + done[1], 0.0, 0.7, 0.45, #{ size: 0.5 }); 
        if near == "carving" { for i in 0..3 { mark(2, -1.2 + i * 1.2, 1.85, 0.2, ["leaf", "drop", "star"][i], if done[1] { 0.8 } else { 0.7 }, if done[1] { "#ffe98a" } else { "#4a8dd0" }); } }
        else if done[1] && c.far > 9.0 && cos((c.turn - 180.0) / 57.29578) > 0.5 { for i in 0..3 { mark(2, -1.2 + i * 1.2, 1.85, 0.2, ["leaf", "drop", "star"][i], 0.7, "#ffe98a"); } }
    }
    if this.shows(3, c) {
        if model("r8 window") { bx(0.0, 0.0, 0.06, 0.1, 0.1, 0.1, ice); bx(-0.66, 1.0, 0.0, 1.9, 2.0, 0.14, "#ffffff"); bx(-0.66, 1.12, 0.05, 1.66, 1.76, 0.08, "#ffe9a8", "glow"); bx(-0.66, 0.86, 0.2, 2.1, 0.14, 0.5, ice); bx(1.7, 0.0, 0.5, 1.2, 0.8, 0.8, blue); egg(1.7, 0.8, 0.5, 0.7, 0.7, 0.7, "#ffffff"); egg(1.7, 1.36, 0.5, 0.46, 0.46, 0.46, "#ffffff"); solid_can(#{ x: 1.7, y: 1.58, z: 0.8, w: 0.1, h: 0.3, top: 0, color: "#ff9a3c", tilt: 90 }); rod(0.75, 2.0, 0.2, 0.05, 1.5, "#ffd23f", 0, 0); end_model(); }
        put(3, "r8 window", 0.0, 0.0, 0.0);
        let up = glide("shut8", if sun { 1.0 } else { 0.0 });
        if model("r8 shutter") { for i in 0..5 { bx(0.0, i * 0.36, 0.0, 1.72, 0.34, 0.08, if i % 2 == 0 { "#7fb8ea" } else { "#92c8f5" }); } end_model(); }
        if up < 0.98 { put(3, "r8 shutter", -0.66, 1.12 + up * 1.8, 0.16); }
        if model("r8 pull") { solid_ball(#{ x: 0, y: 0, z: 0, size: 0.26, color: "#d6473f" }); end_model(); }
        put(3, "r8 pull", 0.75, 1.25 - up * 0.3, 0.2);
    }
    if this.shows(4, c) || near == "light" {
        if model("r8 board") {
            solid_can(#{ x: 0, y: 0.22, z: 0, w: 5.0, h: 0.44, top: 0.94, round: 0.08, color: blue }); bx(0.0, 0.42, 0.0, 3.5, 0.12, 3.5, "#ffffff");
            for a in 0..5 { for b in 0..5 { bx(board_x(b), 0.5, board_x(a), 0.62, 0.07, 0.62, if (a + b) % 2 == 0 { "#b5e2fb" } else { "#97d0f4" }); } }
            end_model();
        }
        put(4, "r8 board", 0.0, 0.0, 0.0);
        // Where the light can go: three small crystals at the edge, each like a large one
        put(4, "crystal0" + (done[0] || this.val("hit") == 1), board_x(5) - 0.08, 0.54, board_x(1), #{ size: 0.42 });
        put(4, "crystal1" + (done[1] || this.val("hit") == 2), board_x(-1) + 0.08, 0.54, board_x(4), #{ size: 0.42 });
        put(4, "crystal2" + (done[2] || this.val("hit") == 3), board_x(4), 0.54, board_x(-1) + 0.08, #{ size: 0.42 });
        if model("r8 glass") { can(0.0, 0.0, 0.0, 0.54, 0.08, 1.0, brass); bx(0.0, 0.08, 0.0, 0.62, 0.5, 0.1, "#ffffff"); bx(0.0, 0.12, 0.0, 0.54, 0.42, 0.12, "#7fd4ff"); end_model(); }
        if model("r8 empty") { can(0.0, 0.0, 0.0, 0.54, 0.08, 1.0, brass); can(0.0, 0.05, 0.0, 0.3, 0.05, 1.0, "#5a4a80"); end_model(); }
        let all = mirrors();
        for i in 0..5 { if all[i] == () { continue; } let there = i != 3 || this.val("set4") > 0; put(4, if there { "r8 glass" } else { "r8 empty" }, board_x(all[i][1]), 0.57, board_x(all[i][0]), #{ turn: glide("mir" + i, if this.val("m" + (i + 1)) == 0 { 45.0 } else { -45.0 }) }); }
        if this.val("turner") == 0 { let at = [board_x(4), 0.7, board_x(4) + 0.28]; solid_block(#{ x: at[0], y: at[1], z: at[2], w: 0.4, h: 0.26, d: 0.2, round: 0.06, color: "#e8faffb0", look: "jelly" }); }
        if sun {
            let way = this.light_way();
            for i in 1..way.len() {
                let a = way[i - 1]; let b = way[i];
                let x = (board_x(a[1]) + board_x(b[1])) / 2.0; let z = (board_x(a[0]) + board_x(b[0])) / 2.0;
                let flat = a[0] == b[0];
                solid_block(#{ x: x, y: 0.86, z: z, w: if flat { 0.7 } else { 0.09 }, h: 0.09, d: if flat { 0.09 } else { 0.7 }, round: 0.04, color: "#ffe45c", look: "glow" });
            }
        }
    }
    this.duck_at(2.35, 2.35, c, -10.0);
}

/* ---- 9. The Cold Store ---- */

fn work9() { this.v.plate = if this.val("at") == 0 && this.val("carry") == 0 && this.val("fuse") > 0 { 1 } else { 0 }; }
// Grooves in the ice table. The key slides until something stops it
fn groove_rows() { ["..#...", "#.#.#.", "#...#.", ".##.#.", ".#..#.", "....#."] }
fn slid(at, way) {
    let rows = groove_rows();
    let r = at / 6; let col = at % 6;
    for i in 0..6 { let a = r + [-1, 0, 1, 0][way]; let b = col + [0, 1, 0, -1][way]; if a < 0 || a > 5 || b < 0 || b > 5 || rows[a].sub_string(b, 1) == "#" { break; } r = a; col = b; }
    r * 6 + col
}
// The slides that bring the key out from where it is, for the third hint
fn slides_from(at) {
    let seen = [at]; let from = [-1]; let ways = [-1]; let i = 0;
    while i < seen.len() {
        if seen[i] == 35 { let all = []; let k = i; while from[k] >= 0 { all.insert(0, ways[k]); k = from[k]; } return all; }
        for way in 0..4 { let to = slid(seen[i], way); if !seen.contains(to) { seen.push(to); from.push(i); ways.push(way); } }
        i += 1;
    }
    []
}
fn track_x(n) { -1.95 + n * 1.3 }
fn room9(c, near) {
    let open = this.opened();
    let ice = "#cfeeff"; let blue = "#5fa9e6"; let deep = "#2f6fb4"; let brass = "#e0a93a"; let steel = "#8a93a6"; let red = "#d6473f";
    let on = this.val("fuse") > 0;
    if this.shows(0, c) {
        if model("r9 crane") {
            bx(0.0, 2.78, 0.75, 5.5, 0.2, 0.3, "#ffd23f"); for i in 0..11 { tip(-2.5 + i * 0.5, 2.88, 0.91, 0.12, 0.26, 0.02, "#2b2340", "plain", 0, 0, 30); }
            for i in 0..4 { bx(track_x(i), 0.0, 0.75, 1.1, 0.06, 1.1, if i == 0 { red } else { "#a8d8f5" }); } can(track_x(0), 0.05, 0.75, 0.8, 0.08, 0.95, brass);
            solid_can(#{ x: track_x(1), y: 0.5, z: 0.75, w: 0.86, h: 0.9, round: 0.06, color: "#a86a4a", look: "wood" }); for y in [0.25, 0.75] { solid_can(#{ x: track_x(1), y: y, z: 0.75, w: 0.92, h: 0.09, round: 0.02, color: "#d8a070" }); }
            end_model();
        }
        put(0, "r9 crane", 0.0, 0.0, 0.0);
        let cx = glide("crane", track_x(this.val("cx")));
        let carry = this.val("carry") > 0;
        let high = glide("hook", if carry { 1.9 } else { 2.05 });
        if model("r9 trolley") { bx(0.0, 0.0, 0.0, 0.6, 0.24, 0.5, red); end_model(); }
        put(0, "r9 trolley", cx, 2.6, 0.75);
        if model("r9 magnet") { can(0.0, 0.0, 0.0, 0.6, 0.18, 0.8, red); can(0.0, -0.06, 0.0, 0.62, 0.08, 1.0, "#f4f6fa"); rod(0.0, 0.5, 0.0, 0.05, 0.8, "#3a3550", 0, 0); end_model(); }
        put(0, "r9 magnet", cx, high, 0.75);
        if model("r9 crate") { bx(0.0, 0.0, 0.0, 0.94, 0.86, 0.86, steel); for s in [-1, 1] { bx(s * 0.42, -0.01, 0.0, 0.12, 0.88, 0.9, dim(steel, 0.25)); } tip(0.0, 0.43, 0.44, 0.1, 0.96, 0.05, dim(steel, 0.25), "plain", 0, 0, 40); for a in [-0.4, 0.4] { for b in [0.06, 0.8] { egg(a, b, 0.46, 0.09, 0.09, 0.06, "#ffffff"); } } end_model(); }
        let bx_at = glide("crate x", if carry { track_x(this.val("cx")) } else { track_x(this.val("at")) });
        let press = if this.val("plate") > 0 { 0.06 } else { 0.1 };
        put(0, "r9 crate", bx_at, glide("crate y", if carry { 1.0 } else { press }), 0.75);
        if (this.val("at") != 2 || carry) && this.val("got-lever") == 0 { let at = world(0, track_x(2), 0.32, 0.9); draw_item("lever", #{ x: at[0], y: at[1], z: at[2], roll: 70, size: 0.8 }); }
    }
    if this.shows(1, c) {
        if model("r9 fridge") {
            bx(1.2, 0.0, 0.55, 1.7, 2.6, 1.0, "#ff9ab8"); bx(1.2, 1.7, 1.04, 1.6, 0.05, 0.05, "#c05a80"); for y in [0.9, 2.0] { rod(0.6, y, 1.12, 0.09, 0.44, "#ffffff", 0, 0); }
            bx(-1.4, 0.0, 0.45, 2.0, 0.9, 0.8, blue); bx(-1.4, 0.88, 0.45, 2.14, 0.12, 0.92, "#ffffff");
            end_model();
        }
        put(1, "r9 fridge", 0.0, 0.0, 0.0);
        let fell = this.val("got-magnet") > 0;
        if model("r9 list") { bx(0.0, -0.4, 0.0, 0.62, 0.8, 0.03, "#fff8e6"); for i in 0..3 { bx(-0.02, 0.1 - i * 0.2, 0.02, 0.4, 0.05, 0.02, "#8a86a0"); } end_model(); }
        put(1, "r9 list", 1.35, if fell { 0.42 } else { 2.1 }, if fell { 1.12 } else { 1.08 }, #{ tilt: if fell { -14 } else { 0 } });
        if !fell { let at = world(1, 1.35, 2.42, 1.16); draw_item("magnet", #{ x: at[0], y: at[1], z: at[2], turn: -90, roll: -90, size: 0.42 }); }
        // The lunch box, with three rings
        if model("r9 lunch") { open_box(0.0, 0.0, 1.2, 0.56, 0.6, "#4fb89a", "plain", [], brass); bx(0.0, 0.1, 0.0, 1.12, 0.38, 0.52, dim("#4fb89a", 0.62)); bx(0.0, 0.08, 0.3, 0.98, 0.3, 0.04, "#1f4f46"); end_model(); }
        put(1, "r9 lunch", -1.4, 1.0, 0.5);
        if model("r9 lunchlid") { bx(0.0, 0.0, 0.3, 1.24, 0.14, 0.64, "#66d0b0"); for i in 0..9 { let a = (i - 4) * 0.3927; solid_can(#{ x: sin(a) * 0.15, y: 0.14 + cos(a) * 0.15, z: 0.3, w: 0.07, h: 0.07, round: 0.028, color: "#ffffff", roll: 90.0 + a * 57.29578 }); } end_model(); }
        put(1, "r9 lunchlid", -1.4, 1.56, 0.2, #{ tilt: glide("lunch", if this.val("lunch") > 0 { -78.0 } else { 0.0 }) });
        for i in 0..3 { put(1, "ring", -1.7 + i * 0.3, 1.23, 0.72, #{ tilt: glide("ln" + i, (this.val("d" + (i + 1)) + this.val("d" + (i + 1) + "t") * 6) * 60.0), size: 0.9 }); }
        if near == "lunch" && this.val("lunch") == 0 { for i in 0..3 { words_on(1, -1.7 + i * 0.3, 1.23, 0.867, "" + this.val("d" + (i + 1)), 0.19, "ink"); let p = spot_on(1, -1.7 + i * 0.3, 1.49, 0.84); food_mark(i, p.x, p.y, 0.2 / (0.728 * p.far)); } }
        if this.val("lunch") > 0 && this.val("got-fuse") == 0 { let at = world(1, -1.4, 1.66, 0.56); draw_item("fuse", #{ x: at[0], y: at[1], z: at[2], turn: -90, size: 0.6 }); }
    }
    if this.shows(2, c) {
        // The way out: a bar holds it, which the red plate and the lever lift
        if model("r9 door" + open) { if !open { bx(0.9, 0.0, 0.02, 2.4, 2.9, 0.18, deep); } for s in [-1, 1] { bx(0.9 + s * 1.12, 0.0, 0.16, 0.26, 2.9, 0.3, "#ffffff"); } bx(0.9, 2.8, 0.16, 2.5, 0.24, 0.3, "#ffffff"); bx(-1.5, 0.9, 0.08, 1.5, 1.4, 0.12, "#ffffff"); bx(-1.5, 0.98, 0.14, 1.34, 1.24, 0.08, "#2b3f5c"); bx(-0.62, 1.2, 0.1, 0.16, 0.7, 0.1, brass); end_model(); }
        put(2, "r9 door" + open, 0.0, 0.0, 0.0);
        if model("r9 leaf") { bx(0.94, 0.0, 0.0, 1.88, 2.7, 0.14, "#9fdcff"); for y in [0.3, 1.9] { bx(0.94, y, 0.08, 1.6, 0.5, 0.05, ice); } egg(1.6, 1.3, 0.12, 0.2, 0.2, 0.2, brass); end_model(); }
        put(2, "r9 leaf", -0.04, 0.02, 0.16, #{ turn: glide("r9 out", if this.opened() { -112.0 } else { 0.0 }) });
        let lifted = glide("bar9", if this.val("open") > 0 { 1.5 } else if this.val("plate") > 0 { 0.2 } else { 0.0 });
        if model("r9 bar") { bx(0.0, 0.0, 0.0, 2.3, 0.26, 0.16, red); end_model(); }
        if !this.opened() { put(2, "r9 bar", 0.9, 1.0 + lifted, 0.4); }
        let green = this.val("plate") > 0;
        let lamp = if green { "r9 yes" } else { "r9 no" };
        if model(lamp) { solid_ball(#{ x: 0, y: 0, z: 0, size: 0.24, color: if green { "#5fe07a" } else { "#7a3340" }, look: if green { "glow" } else { "plain" } }); end_model(); }
        put(2, lamp, -1.5, 1.98, 0.26);
        if this.val("set-lever") > 0 { let at = world(2, -1.5, 1.42, 0.36); draw_item("lever", #{ x: at[0], y: at[1], z: at[2], turn: 180, size: 0.9, tilt: glide("pull9", this.val("open") * 40.0) }); } else { if model("r9 socket") { bx(0.0, -0.08, 0.0, 0.4, 0.16, 0.12, "#8a93a6"); bx(0.0, -0.05, 0.05, 0.28, 0.1, 0.06, "#1d1538"); end_model(); } put(2, "r9 socket", -1.5, 1.2, 0.26); }
        if near == "door" { let p = spot_on(2, -1.5, 1.7, 0.24); let s = 1.0 / (0.728 * p.far); text(if green { "Plate: ready" } else { "Plate: empty" }, p.x, p.y, 0.15 * s, "light"); }
    }
    if this.shows(3, c) {
        if model("r9 board") {
            bx(-0.9, 0.9, 0.3, 1.7, 1.5, 0.4, "#3b4a63"); bx(-0.9, 1.0, 0.5, 1.5, 1.3, 0.04, "#20293c"); bx(1.4, 1.2, 0.2, 1.8, 0.1, 0.5, "#ffffff"); bx(1.4, 2.1, 0.2, 1.8, 0.1, 0.5, "#ffffff"); for i in 0..3 { solid_fish(#{ x: 0.85 + i * 0.55, y: 1.5, z: 0.26, size: 0.5, color: ["#58b8f0", "#ff9a5c", "#8fd160"][i], turn: 90 }); can(0.85 + i * 0.55, 2.2, 0.24, 0.36, 0.4, 0.9, ["#ffd23f", "#ff9ab8", "#8fd0ff"][i]); }
            for i in 0..3 { bx(1.4 + (i % 2) * 0.1, i * 0.34, 0.6, 1.3 - i * 0.15, 0.32, 0.7, ["#8ccbf5", "#a8dcff", "#c8ecff"][i]); }
            end_model();
        }
        put(3, "r9 board", 0.0, 0.0, 0.0);
        if model("r9 lid") { bx(0.8, -0.7, 0.0, 1.6, 1.4, 0.08, steel); plate(1.3, 0.0, 0.06, 0.24, 0.06, brass); plate(1.3, 0.0, 0.09, 0.09, 0.05, "#1d1538"); solid_ball(#{ x: 0.7, y: 0.1, z: 0.06, w: 0.34, h: 0.5, d: 0.06, color: "#ffd23f" }); end_model(); }
        put(3, "r9 lid", -1.7, 1.65, 0.56, #{ turn: glide("box9", if this.val("box") > 0 { -110.0 } else { 0.0 }) });
        if this.val("box") > 0 {
            for i in 0..3 { if model("r9 key" + i) { can(0.0, 0.0, 0.0, 0.36, 0.12, 0.9, ["#2f7de0", red, "#2f7de0"][i]); end_model(); } put(3, "r9 key" + i, -1.4 + i * 0.5, 1.32, 0.52, #{ tilt: 90 }); }
            if near == "panel" { mark(3, -1.4, 1.32, 0.68, "arrow", 0.2, "light", 180); mark(3, -0.4, 1.32, 0.68, "arrow", 0.2, "light"); mark(3, -0.9, 1.32, 0.68, if this.val("carry") > 0 { "arrow" } else { "arrow" }, 0.2, "light", if this.val("carry") > 0 { 90 } else { 270 }); words_on(3, -0.9, 1.62, 0.66, if this.val("carry") > 0 { "Let go" } else { "Lift" }, 0.11, "light"); }
            if on { let at = world(3, -0.9, 1.95, 0.6); draw_item("fuse", #{ x: at[0], y: at[1], z: at[2], turn: 90, size: 0.66 }); } else { if model("r9 clip") { for s in [-1, 1] { bx(s * 0.28, -0.12, 0.0, 0.1, 0.24, 0.12, brass); } end_model(); } put(3, "r9 clip", -0.9, 1.95, 0.56); }
        }
    }
    if this.shows(4, c) {
        if model("r9 table") {
            bx(0.0, 0.0, 0.0, 1.7, 0.6, 1.7, blue); bx(0.0, 0.6, 0.0, 2.3, 0.14, 2.3, "#ffffff"); bx(0.0, 0.74, 0.0, 2.1, 0.04, 2.1, deep);
            let rows = groove_rows();
            for r in 0..6 { for k in 0..6 { if rows[r].sub_string(k, 1) == "#" { bx((k - 2.5) * 0.34, 0.76, (r - 2.5) * 0.34, 0.345, 0.2, 0.345, "#e6f7ff"); } } }
            for s in [-1, 1] { bx(s * 1.1, 0.74, 0.0, 0.14, 0.24, 2.3, "#ffffff"); bx(0.0, 0.74, s * 1.1, 2.3, 0.24, 0.14, "#ffffff"); } bx(0.85, 0.72, 1.1, 0.36, 0.28, 0.2, brass);
            end_model();
        }
        put(4, "r9 table", 0.0, 0.0, 0.0);
        if this.val("got-key") == 0 {
            let k = this.val("k"); let x = glide("kx", (k % 6 - 2.5) * 0.34); let z = glide("kz", (k / 6 - 2.5) * 0.34);
            draw_item("iron-key", #{ x: x, y: 0.86, z: z, tilt: -90, size: 0.34 });
            if this.val("magnet") > 0 { draw_item("magnet", #{ x: x, y: 1.25 + wave(2.0, 0) * 0.02, z: z, roll: 90, size: 0.42 }); }
        }
        // (A sheet of clear ice over the grooves)
        solid_block(#{ x: 0, y: 1.0, z: 0, w: 2.1, h: 0.05, d: 2.1, round: 0.02, color: "#d8f4ff38" });
    }
    this.duck_at(-1.9, 1.9, c, -16.0);
}
fn food_mark(i, x, y, s) {
    if i == 0 { oval(x - s * 0.45, y - s * 0.26, s * 0.76, s * 0.52, "#58b8f0"); sign("arrow", x + s * 0.08, y - s * 0.24, s * 0.48, s * 0.48, "#58b8f0", 180); plain_oval(x - s * 0.28, y - s * 0.1, s * 0.12, s * 0.12, "ink"); }
    else if i == 1 { oval(x - s * 0.34, y - s * 0.44, s * 0.68, s * 0.88, "#fff3dc"); }
    else { triangle(x - s * 0.48, y - s * 0.4, s * 0.96, s * 0.76, "#ffc83d"); plain_oval(x - s * 0.06, y - s * 0.02, s * 0.16, s * 0.16, "#d89a1c"); plain_oval(x + s * 0.1, y + s * 0.14, s * 0.12, s * 0.12, "#d89a1c"); }
}

/* ---- 10. The Wizard's Bathroom ---- */

fn work10() { }
fn water_y(level) { [0.52, 0.72, 0.98, 1.24][level] }
fn room10(c, near) {
    let open = this.opened();
    let gold = "#ffc83d"; let plum = "#5a49b8"; let pale = "#eef2ff"; let pink = "#ff9ac8"; let level = this.val("level");
    if this.shows(0, c) {
        if model("r10 tub" + open) {
            // The tub, on feet, with marks for how high the water is, and the way out beside it
            for s in [-1, 1] { for z in [0.4, 1.3] { egg(-0.9 + s * 1.0, 0.0, z, 0.3, 0.3, 0.3, gold); } }
            bx(-0.9, 0.2, 0.85, 2.5, 0.26, 1.3, pale); bx(-0.9, 0.2, 1.5, 2.6, 1.2, 0.16, pale); bx(-0.9, 0.2, 0.2, 2.6, 1.2, 0.16, pale); for s in [-1, 1] { bx(-0.9 + s * 1.24, 0.2, 0.85, 0.16, 1.2, 1.4, pale); }
            for z in [0.18, 1.52] { rod(-0.9, 1.42, z, 0.16, 2.6, pink, 0, 90); } for s in [-1, 1] { rod(-0.9 + s * 1.26, 1.42, 0.85, 0.16, 1.36, pink, 90, 0); }
            for i in 0..3 { bx(0.06, [0.66, 0.92, 1.18][i], 1.585, 0.3, 0.05, 0.03, "#2f7de0"); }
            // Taps on the wall
            rod(-0.9, 1.86, 0.2, 0.12, 0.9, gold, 0, 90); rod(-0.9, 1.8, 0.36, 0.14, 0.4, gold, 90, 0); rod(-0.9, 1.7, 0.54, 0.13, 0.24, gold, 0, 0);
            // A shelf over the tub, where the boat's mast reaches
            bx(-1.7, 2.5, 0.3, 1.2, 0.1, 0.6, plum, "wood"); can(-2.05, 2.6, 0.28, 0.26, 0.34, 0.8, "#58d0c0"); can(-1.78, 2.6, 0.28, 0.2, 0.24, 0.8, pink);
            // The way out, with a bar across it that hangs from floats
            if !open { bx(1.72, 0.0, 0.02, 1.7, 2.6, 0.16, "#2a2260"); } for s in [-1, 1] { bx(1.72 + s * 0.8, 0.0, 0.14, 0.2, 2.64, 0.24, gold); } bx(1.72, 2.6, 0.14, 1.86, 0.2, 0.28, gold);
            end_model();
        }
        put(0, "r10 tub" + open, 0.0, 0.0, 0.0);
        if model("r10 cold") { hoop(0.0, 0.0, 0.0, 0.34, 0.08, "#2f7de0"); for i in 0..3 { rod(0.0, 0.0, 0.0, 0.05, 0.32, "#8fc4ff", 0, i * 60); } solid_ball(#{ x: 0, y: 0, z: 0.04, size: 0.12, color: "#ffffff" }); end_model(); }
        put(0, "r10 cold", -0.42, 1.86, 0.36, #{ roll: glide("cold10", this.val("turns") * 120.0) });
        if this.val("wheel") > 0 { if model("r10 hot") { hoop(0.0, 0.0, 0.0, 0.34, 0.08, "#d23c4e"); for i in 0..2 { rod(0.0, 0.0, 0.0, 0.06, 0.32, "#ffb0a0", 0, i * 90); } solid_ball(#{ x: 0, y: 0, z: 0.04, size: 0.12, color: "#ffffff" }); end_model(); } put(0, "r10 hot", -1.38, 1.86, 0.36, #{ roll: glide("hot10", this.val("steam") * 180.0) }); }
        else { if model("r10 stub") { plate(0.0, 0.0, 0.0, 0.14, 0.2, "#8a93a6"); end_model(); } put(0, "r10 stub", -1.38, 1.86, 0.34); }
        let y = glide("tub", water_y(level));
        let soap = this.val("foam") > 0;
        if this.val("plug") > 0 { let a = world(0, -0.9, y - 0.06, 0.85); solid_block(#{ x: a[0], y: a[1], z: a[2], w: 2.36, h: 0.1, d: 1.2, round: 0.02, color: "#3f9cf0d8", look: "jelly" }); }
        else { if model("r10 drain") { plate(0.0, 0.0, 0.0, 0.3, 0.04, "#2b2340"); end_model(); } put(0, "r10 drain", -0.9, 0.48, 0.95, #{ tilt: -90 }); }
        if this.val("steam") > 0 && !soap { for i in 0..4 { let up = (this.time * 0.35 + i * 0.25) % 1.0; let a = world(0, -1.6 + i * 0.45, y + 0.2 + up * 1.2, 0.8); solid_ball(#{ x: a[0], y: a[1], z: a[2], size: 0.2 + up * 0.36, color: fade("#ffffff", 0.4 * (1.0 - up)) }); } }
        // The boat, with a hook on its mast
        let a = world(0, -1.7, y - 0.02, 0.66);
        if model("r10 boat") { solid_ball(#{ x: 0, y: 0.06, z: 0, w: 0.76, h: 0.34, d: 0.44, color: "#d6473f" }); bx(0.0, 0.1, 0.0, 0.7, 0.08, 0.38, "#ffffff"); rod(0.0, 0.62, 0.0, 0.05, 1.0, gold, 0, 0); solid_block(#{ x: 0.19, y: 0.62, z: 0, w: 0.34, h: 0.5, d: 0.03, round: 0.02, color: "#ffffff" }); end_model(); }
        solid_model("r10 boat", #{ x: a[0], y: a[1] + wave(1.3, 0) * 0.02, z: a[2], roll: wave(1.1, 1) * 4.0, turn: -8 });
        if this.val("got-wheel") == 0 { let up = level == 3; let b = world(0, if up { -1.66 } else { -1.42 }, if up { glide("tapwheel", 1.52) } else { glide("tapwheel", 2.74) }, if up { 0.76 } else { 0.38 }); draw_item("tap-wheel", #{ x: b[0], y: b[1], z: b[2], size: 0.46, tilt: if up { -70 } else { 0 } }); }
        // Foam that grows, and lifts the bar of the door
        let foam = glide("foam", this.val("foam") * 1.0);
        if foam > 0.02 { for i in 0..26 { let fx = -2.0 + luck(i) * (2.2 + 2.0 * foam); let fz = 0.4 + luck(i + 40) * 1.0; let fy = 0.9 + luck(i + 80) * 1.3 * foam; let s = (0.3 + luck(i + 7) * 0.4) * foam; let p = world(0, fx, fy + wave(1.2, i) * 0.03, fz); solid_ball(#{ x: p[0], y: p[1], z: p[2], size: s, color: ["#ffffffd8", "#ffe4f2d8", "#e0f0ffd8"][i % 3] }); } }
        if model("r10 door") { bx(0.7, 0.0, 0.0, 1.4, 2.54, 0.12, "#8f7be0"); solid_star(#{ x: 0.7, y: 1.8, z: 0.09, w: 0.7, h: 0.7, d: 0.07, color: gold }); for y in [0.3, 1.0] { bx(0.7, y, 0.07, 1.1, 0.5, 0.05, "#a996f0"); } end_model(); }
        put(0, "r10 door", 1.02, 0.02, 0.14, #{ turn: glide("out10", if this.opened() { -108.0 } else { 0.0 }) });
        if model("r10 bar") { bx(0.0, 0.0, 0.0, 1.7, 0.18, 0.12, "#d23c4e"); for x in [-0.95, -1.2] { solid_ball(#{ x: x, y: 0.09, z: 0.2, size: 0.34, color: "#ffffff" }); } rod(-0.98, 0.09, 0.1, 0.07, 0.5, "#ffc83d", 0, 90); end_model(); }
        if !this.opened() { put(0, "r10 bar", 1.72, 1.3 + foam * 1.0, 0.36); }
        // The chain that lets water out
        if this.val("plug") > 0 { if model("r10 chain") { for i in 0..7 { solid_ball(#{ x: 0, y: i * -0.09, z: 0, size: 0.08, color: "#c9ced8" }); } hoop(0.0, -0.7, 0.0, 0.18, 0.05, "#c9ced8"); end_model(); } put(0, "r10 chain", -1.75, 1.42, 1.62); }
        if near == "tub" { for i in 0..3 { words_on(0, -0.2, [0.69, 0.95, 1.21][i], 1.62, "" + (i + 1), 0.16, "#2f5fb0"); } }
    }
    if this.shows(1, c) {
        // A stone goo with something odd on its head
        if model("r10 statue") { can(0.8, 0.0, 0.7, 1.0, 0.9, 0.86, "#b9b6d8"); can(0.8, 0.88, 0.7, 1.1, 0.12, 1.0, "#d6d4ee"); bx(-1.4, 0.0, 0.5, 1.6, 0.9, 0.8, plum, "wood"); bx(-1.4, 0.88, 0.5, 1.74, 0.12, 0.92, "#ffffff"); for i in 0..3 { can(-1.9 + i * 0.5, 1.0, 0.5, 0.3, 0.3 + i * 0.1, 0.8, ["#58d0c0", pink, gold][i]); } bx(0.8, 2.3, 0.05, 1.3, 0.6, 0.06, gold); bx(0.8, 2.36, 0.08, 1.16, 0.48, 0.05, "#2a2260"); end_model(); }
        put(1, "r10 statue", 0.0, 0.0, 0.0);
        let at = world(1, 0.8, 1.0, 0.7);
        solid_goo(#{ name: "statue", x: at[0], y: at[1], z: at[2], size: 0.94, color: "#b9b6d8", turn: -90, mood: "happy" });
        if this.val("got-plug") == 0 { let b = world(1, 0.8, 1.98, 0.7); draw_item("plug", #{ x: b[0], y: b[1], z: b[2], turn: -90, size: 0.7 }); }
        if near == "statue" { words_on(1, 0.8, 2.6, 0.16, "Splashius the First", 0.12, "gold"); }
    }
    if this.shows(2, c) {
        if model("r10 chest") { open_box(0.7, 0.6, 2.0, 0.9, 1.0, "#3fb0a8", "plain", [-0.1, 1.5], gold); bx(0.7, 0.24, 1.1, 1.2, 0.46, 0.05, "#1a1240"); rod(-1.5, 1.7, 0.3, 0.09, 1.5, gold, 0, 90); for i in 0..2 { bx(-1.8 + i * 0.62, 0.9, 0.36, 0.5, 0.86, 0.1, [pink, "#58b8f0"][i]); } can(-1.5, 0.0, 0.6, 0.8, 0.6, 1.1, "#e8b04a", "wood"); for i in 0..3 { rod(-1.68 + i * 0.18, 0.66, 0.6, 0.2, 0.7, [pink, "#ffffff", "#58d0c0"][i], 10, i * 14 - 14); } end_model(); }
        put(2, "r10 chest", 0.0, 0.0, 0.0);
        if model("r10 lid") { arched_lid(0.0, 2.04, 1.04, "#58c8c0", "plain", [-0.8, 0.8], gold); end_model(); }
        put(2, "r10 lid", 0.7, 0.9, 0.08, #{ tilt: glide("ch10", if this.val("chest") > 0 { -84.0 } else { 0.0 }), size: 1.0 });
        for i in 0..3 { put(2, "ring", 0.34 + i * 0.36, 0.48, 1.06, #{ tilt: glide("bt" + i, (this.val("r" + (i + 1)) + this.val("r" + (i + 1) + "t") * 5) * 72.0) }); if near == "chest" { ring_mark(2, 0.34 + i * 0.36, 0.48, 1.06, 1.0, five()[this.val("r" + (i + 1))], 0.17); } }
        if this.val("chest") > 0 && this.val("got-soap") == 0 { let b = world(2, 0.7, 1.3, 0.7); draw_item("bubbles", #{ x: b[0], y: b[1], z: b[2], turn: 180, size: 0.8 }); }
    }
    if this.shows(3, c) {
        if model("r10 sink") { can(0.0, 0.0, 0.6, 0.5, 0.8, 0.8, pale); solid_can(#{ x: 0, y: 0.96, z: 0.6, w: 1.5, h: 0.34, top: 1.2, round: 0.08, color: pale }); can(0.0, 1.1, 0.6, 1.3, 0.05, 1.0, "#9fd0ff"); rod(0.0, 1.3, 0.2, 0.1, 0.4, gold, 0, 0); hoop(0.0, 2.15, 0.08, 1.7, 0.16, gold); plate(0.0, 2.15, 0.02, 1.66, 0.1, gold); for s in [-1, 1] { can(s * 1.6, 1.5, 0.3, 0.3, 0.5, 0.8, "#fff3dc"); egg(s * 1.6, 2.0, 0.3, 0.14, 0.26, 0.14, "#ffb52e", "glow"); bx(s * 1.6, 1.4, 0.24, 0.5, 0.1, 0.46, plum, "wood"); } end_model(); }
        put(3, "r10 sink", 0.0, 0.0, 0.0);
        let mist = this.val("steam") > 0;
        let name = if mist { "r10 misty" } else { "r10 clear" };
        if model(name) { plate(0.0, 0.0, 0.0, 1.54, 0.04, if mist { "#c4d2ea" } else { "#9adcff" }); if !mist { tip(-0.2, 0.2, 0.03, 0.12, 0.8, 0.02, "#d8f4ff", "plain", 0, 0, -40); tip(0.1, 0.1, 0.03, 0.06, 0.9, 0.02, "#d8f4ff", "plain", 0, 0, -40); } end_model(); }
        put(3, name, 0.0, 2.15, 0.09);
        if mist && near == "mirror" { for i in 0..3 { mark(3, -0.44 + i * 0.44, 2.15, 0.14, ["heart", "star", "drop"][i], 0.34, "#3f6fc8"); } }
    }
    if this.shows(4, c) { if model("r10 rug") { can(0.0, 0.0, 0.0, 2.6, 0.05, 1.0, pink); can(0.0, 0.04, 0.0, 2.1, 0.03, 1.0, "#ffffff"); can(0.0, 0.06, 0.0, 1.6, 0.03, 1.0, "#58d0c0"); end_model(); } put(4, "r10 rug", 0.3, 0.0, 0.7); }
    this.duck_at(2.2, 2.2, c, -14.0);
}

/* ---- 11. The Sizing Room ---- */

// What stands on the machine: 1 the book, 2 the pebble, 3 the giant key. `grow` is the switch
fn work11() { }
fn room11(c, near) {
    let open = this.opened();
    let gold = "#ffc83d"; let plum = "#5a49b8"; let pale = "#eef2ff"; let teal = "#3fb0a8"; let on = this.val("on"); let live = this.val("power") > 0;
    if this.shows(0, c) {
        if model("r11 machine") {
            can(-0.9, 0.0, 0.9, 1.7, 0.3, 0.92, "#3b3a78"); can(-0.9, 0.3, 0.9, 1.4, 0.08, 1.0, gold);
            for s in [-1, 1] { rod(-0.9 + s * 1.0, 1.4, 0.5, 0.18, 2.8, plum, 0, 0); egg(-0.9 + s * 1.0, 2.75, 0.5, 0.36, 0.36, 0.36, gold); }
            solid_can(#{ x: -0.9, y: 2.45, z: 0.8, w: 1.5, h: 0.7, top: 0.4, round: 0.06, color: teal }); rod(-0.9, 2.86, 0.5, 0.2, 2.0, plum, 0, 90); can(-0.9, 1.98, 0.8, 0.7, 0.14, 1.0, "#ffffff");
            bx(1.5, 0.0, 0.5, 1.5, 1.3, 0.7, plum); tip(1.5, 1.36, 0.55, 1.4, 0.1, 0.8, "#a996f0", "plain", 0, 20, 0); bx(1.5, 0.2, 0.87, 1.2, 0.6, 0.04, "#2a2260"); for i in 0..3 { plate(1.1 + i * 0.4, 0.5, 0.9, 0.24, 0.06, [gold, teal, "#ff9ac8"][i]); }
            // Its two pictures: a small star and a large one
            end_model();
        }
        put(0, "r11 machine", 0.0, 0.0, 0.0);
        let glow = if live { "r11 light on" } else { "r11 light off" };
        if model(glow) { solid_ball(#{ x: 0, y: 0, z: 0, size: 0.4, color: if live { "#8affd8" } else { "#4a5a7a" }, look: if live { "glow" } else { "plain" } }); end_model(); }
        put(0, glow, -0.9, 1.92, 0.8);
        if model("r11 switch") { rod(0.0, 0.22, 0.0, 0.09, 0.5, "#c9ced8", 0, 0); solid_ball(#{ x: 0, y: 0.48, z: 0, size: 0.22, color: "#ffffff" }); end_model(); }
        put(0, "r11 switch", 1.2, 1.44, 0.6, #{ roll: glide("grow", if this.val("grow") > 0 { -34.0 } else { 34.0 }) });
        if model("r11 button") { solid_can(#{ x: 0, y: 0.08, z: 0, w: 0.42, h: 0.2, round: 0.06, color: "#d6473f" }); end_model(); }
        put(0, "r11 button", 1.86, 1.42, 0.6);
        if near == "machine" { mark(0, 0.95, 1.84, 0.72, "star", 0.13, "gold"); mark(0, 1.5, 1.84, 0.72, "star", 0.28, "gold"); }
        if on > 0 {
            let at = world(0, -0.9, 0.0, 0.9);
            let big = glide("sized", if on == 1 { if this.val("book") > 0 { 1.0 } else { 0.3 } } else if on == 2 { if this.val("rolled") > 0 { 1.2 } else { 0.36 } } else { if this.val("shrunk") > 0 { 0.3 } else { 1.1 } });
            if on == 1 { draw_book(at[0], 0.74, at[2], big, this.val("book") > 0); if near == "machine" && this.val("book") > 0 && big > 0.9 { for i in 0..3 { let q = on_screen(at[0] + [-0.36, 0.36, 0.36][i], [0.86, 0.98, 0.72][i], at[2] + [0.12, 0.05, 0.22][i]); let s = 0.3 / (0.728 * q.far); plain_sign(["moon", "heart", "drop"][i], q.x - s / 2.0, q.y - s / 2.0, s, s, "#7a3fb0"); } } }
            else if on == 2 { draw_item("pebble", #{ x: at[0], y: 0.5, z: at[2], size: 1.0 }); }
            else { draw_item("giant-key", #{ x: at[0], y: 0.4 + big * 0.5, z: at[2], turn: this.time * 20.0, size: big }); }
            if live { let s = this.time * 1.2 % 1.0; for i in 0..3 { let k = (s + i / 3.0) % 1.0; let p = world(0, -0.9, 1.8 - k * 1.4, 0.9); solid_can(#{ x: p[0], y: p[1], z: p[2], w: 0.5 + k * 0.9, h: 0.03, round: 0.01, color: "#8affd828", look: "glow" }); } }
        }
    }
    if this.shows(1, c) {
        // The great scales: the stone goes into one bowl, and the other lifts a cage
        if model("r11 scales") { can(0.0, 0.0, 0.8, 1.3, 0.24, 0.8, plum); rod(0.0, 1.3, 0.8, 0.2, 2.3, plum, 0, 0); egg(0.0, 2.4, 0.8, 0.36, 0.36, 0.36, gold); tip(1.15, 0.42, 1.0, 1.2, 0.1, 1.0, "#a996f0", "wood", 0, 0, 0); for s in [-1, 1] { bx(1.15 + s * 0.5, 0.0, 1.0, 0.1, 0.4, 0.9, plum); } end_model(); }
        put(1, "r11 scales", 0.0, 0.0, 0.0);
        let tilt = glide("scales", if this.val("rolled") > 0 { -13.0 } else { 13.0 });
        if model("r11 beam") { bx(0.0, -0.08, 0.0, 2.7, 0.16, 0.2, gold); end_model(); }
        put(1, "r11 beam", 0.0, 2.5, 0.8, #{ roll: tilt });
        let d = sin(tilt / 57.29578) * 1.25;
        if model("r11 bowl") { for s in [-1, 1] { rod(s * 0.22, 0.55, 0.0, 0.035, 1.0, "#ffe9a8", 0, s * -24); } solid_can(#{ x: 0, y: 0.0, z: 0, w: 0.7, h: 0.24, top: 1.5, round: 0.05, color: gold }); end_model(); }
        put(1, "r11 bowl", -1.25, 1.4 + d, 0.8);
        if this.val("rolled") > 0 { let p = world(1, -1.25, 1.78 + d, 0.8); draw_item("boulder", #{ x: p[0], y: p[1], z: p[2], size: 0.9 }); }
        // (The cage over the giant key hangs from the other end)
        if model("r11 cage") { hoop(0.0, 1.2, 0.0, 0.1, 0.05, gold); can(0.0, 1.1, 0.0, 1.0, 0.1, 0.9, gold); rod(0.0, 1.38, 0.0, 0.04, 0.5, "#ffe9a8", 0, 0); can(0.0, 0.0, 0.0, 1.1, 0.08, 1.0, gold); for i in 0..8 { let a = i * 0.7854; rod(sin(a) * 0.48, 0.58, cos(a) * 0.48, 0.05, 1.08, "#ffe9a8", 0, 0); } end_model(); }
        put(1, "r11 cage", 1.2, 0.5 - d + 0.28, 1.0);
        if this.val("pushed") == 0 { let p = world(1, 1.2, 0.94, 1.0); draw_item("giant-key", #{ x: p[0], y: p[1], z: p[2], turn: -90 + this.time * 12.0, size: 0.84 }); }
    }
    if this.shows(2, c) {
        if model("r11 shelf") {
            bx(0.6, 1.1, 0.25, 3.4, 0.12, 0.6, plum, "wood"); bx(0.6, 2.0, 0.25, 3.4, 0.12, 0.6, plum, "wood"); for i in 0..7 { bx(-0.7 + i * 0.24, 2.12, 0.28, 0.2, 0.5 + luck(i) * 0.2, 0.42, ["#d6473f", teal, gold, "#ff9ac8", "#58b8f0"][i % 5]); } for i in 0..3 { can(1.4 + i * 0.36, 2.12, 0.26, 0.28, 0.3 + luck(i) * 0.2, 0.7, ["#58d0c0", "#ff9ac8", gold][i]); } can(-0.6, 1.22, 0.26, 0.4, 0.5, 0.8, "#ff9ac8"); egg(1.9, 1.22, 0.26, 0.5, 0.56, 0.5, teal);
            bx(-1.95, 0.0, 0.5, 0.9, 0.7, 0.7, pale); can(0.5, 0.0, 0.6, 1.4, 0.44, 1.0, "#ff9ac8"); end_model();
        }
        put(2, "r11 shelf", 0.0, 0.0, 0.0);
        if this.val("got-book") == 0 { let p = world(2, 0.6, 1.34, 0.36); draw_item("tiny-book", #{ x: p[0], y: p[1], z: p[2], turn: 200, size: 0.62 }); }
        // The socket, behind a flower pot
        if model("r11 socket") { bx(0.0, -0.2, 0.0, 0.4, 0.4, 0.06, "#ffffff"); for s in [-1, 1] { plate(s * 0.08, 0.0, 0.03, 0.08, 0.04, "#2b2340"); } end_model(); }
        put(2, "r11 socket", -1.95, 1.15, 0.06);
        if model("r11 flower") { can(0.0, 0.0, 0.0, 0.52, 0.42, 1.2, "#e8743a"); for i in 0..5 { let a = i * 1.257; solid_stalk(#{ x: sin(a) * 0.1, y: 0.7, z: cos(a) * 0.1, w: 0.07, h: 0.7, lean_x: sin(a) * 0.4, lean_z: cos(a) * 0.2, color: "#3fae58" }); solid_ball(#{ x: sin(a) * 0.3, y: 1.06, z: cos(a) * 0.2, size: 0.24, color: ["#ffd23f", "#ff7a9c", "#ffffff"][i % 3] }); } end_model(); }
        put(2, "r11 flower", glide("flower", if this.val("pot") > 0 { -0.95 } else { -1.95 }), glide("flowery", if this.val("pot") > 0 { 0.0 } else { 0.7 }), 0.55 + glide("flowerz", if this.val("pot") > 0 { 0.6 } else { 0.0 }));
        if model("r11 cable") { rod(0.0, 0.0, 0.0, 0.16, 0.24, "#3a3550", 90, 0); for i in 0..8 { solid_ball(#{ x: 0, y: -0.02 - i * i * 0.016, z: 0.14 + i * 0.05, size: 0.09, color: "#3a3550" }); } end_model(); }
        if live { put(2, "r11 cable", -1.95, 1.15, 0.2); } else { put(2, "r11 cable", -1.5, 0.12, 1.0, #{ turn: 60 }); }
    }
    if this.shows(3, c) {
        if model("r11 chest" + open) {
            bx(-1.35, 0.0, 0.5, 1.8, 1.6, 0.9, teal); bx(-1.35, 1.58, 0.5, 1.94, 0.12, 1.02, gold); bx(-1.35, 0.14, 0.96, 1.56, 0.44, 0.05, "#58c8c0"); egg(-1.35, 0.3, 1.0, 0.13, 0.13, 0.12, gold); bx(-1.35, 0.74, 0.9, 1.6, 0.7, 0.06, "#1a1240"); egg(-1.35, 1.7, 0.5, 0.5, 0.5, 0.5, "#ff9ac8");
            // The way out: a tiny lock in a large door
            if !open { bx(1.3, 0.0, 0.02, 2.0, 2.8, 0.16, "#2a2260"); } for s in [-1, 1] { bx(1.3 + s * 0.94, 0.0, 0.14, 0.22, 2.84, 0.26, gold); } bx(1.3, 2.8, 0.14, 2.16, 0.22, 0.3, gold);
            end_model();
        }
        put(3, "r11 chest" + open, 0.0, 0.0, 0.0);
        if model("r11 drawer") { bx(0.0, 0.0, 0.0, 1.56, 0.68, 0.08, "#7ae0d4"); bx(0.0, 0.12, 0.05, 1.16, 0.44, 0.05, "#1a1240"); bx(0.0, 0.04, -0.4, 1.44, 0.05, 0.76, "#2f8f88"); end_model(); }
        let out = glide("dr11", this.val("drawer") * 0.6);
        put(3, "r11 drawer", -1.35, 0.75, 0.94 + out);
        for i in 0..3 { put(3, "ring", -1.7 + i * 0.35, 1.09, 0.92 + out, #{ tilt: glide("sz" + i, (this.val("r" + (i + 1)) + this.val("r" + (i + 1) + "t") * 5) * 72.0) }); if near == "drawer" && this.val("drawer") == 0 { ring_mark(3, -1.7 + i * 0.35, 1.09, 0.92, 1.0, five()[this.val("r" + (i + 1))], 0.17); } }
        if this.val("drawer") > 0 && this.val("got-pebble") == 0 { let p = world(3, -1.35, 0.92, 1.24); draw_item("pebble", #{ x: p[0], y: p[1], z: p[2], size: 1.0 }); }
        if model("r11 door") { bx(0.84, 0.0, 0.0, 1.68, 2.76, 0.12, "#ff9ac8"); for y in [0.25, 1.45] { bx(0.84, y, 0.07, 1.36, 1.0, 0.05, "#ffb8da"); } bx(1.44, 1.16, 0.1, 0.24, 0.3, 0.06, gold); plate(1.44, 1.35, 0.14, 0.06, 0.04, "#2b2340"); bx(1.44, 1.24, 0.13, 0.03, 0.1, 0.04, "#2b2340"); end_model(); }
        put(3, "r11 door", 0.46, 0.02, 0.14, #{ turn: glide("out11", if this.opened() { -108.0 } else { 0.0 }) });
    }
    if this.shows(4, c) { if model("r11 rug") { can(0.0, 0.0, 0.0, 2.4, 0.05, 1.0, plum); can(0.0, 0.04, 0.0, 1.9, 0.03, 1.0, gold); can(0.0, 0.06, 0.0, 1.5, 0.03, 1.0, plum); end_model(); } put(4, "r11 rug", 0.0, 0.0, 0.4); }
    this.duck_at(-0.6, 0.6, c, 20.0);
}
fn draw_book(x, y, z, size, big) { if big { if model("r11 book") { for s in [-1, 1] { tip(s * 0.4, 0.0, 0.0, 0.84, 0.07, 1.06, "#8f5bd0", "plain", 0, 0, s * 8); tip(s * 0.39, 0.06, 0.0, 0.76, 0.08, 0.96, "#fff8e6", "plain", 0, 0, s * 8); } end_model(); } solid_model("r11 book", #{ x: x, y: y, z: z, tilt: 42, size: size }); } else { draw_item("tiny-book", #{ x: x, y: y - 0.25, z: z, size: size * 2.6 }); } }

/* ---- 12. Through the Mirror ---- */

// Everything has its other side: in the mirror's room (m is 1) left is right, so walls and places swap over
fn work12() { }
fn room12(c, near) {
    let open = this.opened();
    let m = this.val("m"); let f = if m > 0 { -1.0 } else { 1.0 }; let e = this.wall(1); let g = this.wall(3); let k = " " + m;
    let gold = "#ffc83d"; let plum = if m > 0 { "#a8467e" } else { "#5a49b8" }; let teal = if m > 0 { "#c8743a" } else { "#3fb0a8" }; let pale = "#eef2ff"; let pink = if m > 0 { "#7ab8ff" } else { "#ff9ac8" };
    let bare = this.val("bare") > 0;
    if this.shows(0, c) {
        if model("r12 frame" + k) {
            bx(0.0, 0.1, 0.1, 2.3, 3.0, 0.24, gold); bx(0.0, 0.26, 0.2, 1.94, 2.66, 0.06, "#2a3f8a"); for s in [-1, 1] { egg(s * 1.1, 2.9, 0.14, 0.42, 0.42, 0.42, pink); can(s * 1.05, 0.0, 0.3, 0.4, 0.2, 0.9, plum); } solid_star(#{ x: 0, y: 3.2, z: 0.24, w: 0.6, h: 0.6, d: 0.1, color: gold });
            for s in [-1, 1] { bx(s * 2.1, 0.0, 0.4, 0.9, 1.0 + (if s * f > 0.0 { 0.5 } else { 0.0 }), 0.6, plum, "wood"); } for i in 0..3 { can(f * 2.1 + (i - 1) * 0.26, 1.5, 0.4, 0.2, 0.3, 0.8, [pink, teal, gold][i]); } egg(f * -2.1, 1.0, 0.4, 0.5, 0.6, 0.5, teal);
            end_model();
        }
        put(0, "r12 frame" + k, 0.0, 0.0, 0.0);
        if bare {
            // The other room shows in the glass, with who's in it
            if model("r12 glass" + k) { bx(0.0, 0.0, 0.0, 1.84, 2.52, 0.03, if m > 0 { "#8fa4ff" } else { "#ff9ad8" }, "jelly"); for i in 0..3 { bx(-0.6 + i * 0.6, 0.02, 0.03, 0.56, 0.5, 0.02, ["#ffffff50", "#ffffff24"][i % 2]); } tip(-0.4, 1.7, 0.03, 0.14, 1.1, 0.02, "#ffffff90", "plain", 0, 0, -36); tip(-0.12, 1.6, 0.03, 0.06, 1.2, 0.02, "#ffffff90", "plain", 0, 0, -36); end_model(); }
            put(0, "r12 glass" + k, 0.0, 0.33, 0.24);
            solid_goo(#{ name: "reflection", x: 0.3 * f, y: 0.38, z: 0.36 - half(), size: 0.62, color: "hero", turn: 14 * f, mood: "happy" });
            if m == 0 && this.val("duck") == 0 { draw_duck(-0.44, 0.38, 0.44 - half(), 20.0, 0.6); }
        }
        let fall = glide("cloth", if bare { 1.0 } else { 0.0 });
        if model("r12 cloth") { for i in 0..9 { solid_can(#{ x: -1.04 + i * 0.26, y: 1.5, z: 0.0 + (i % 2) * 0.08, w: 0.32, h: 2.9, top: 0.92, round: 0.1, color: if i % 2 == 0 { "#7c5fe0" } else { "#6a4fd0" } }); } end_model(); }
        if fall < 0.05 { put(0, "r12 cloth", 0.0, 0.1, 0.42); } else { if model("r12 heap") { for i in 0..6 { solid_ball(#{ x: -0.7 + i * 0.28, y: 0.12, z: (i % 2) * 0.14, w: 0.56, h: 0.34, d: 0.5, color: if i % 2 == 0 { "#7c5fe0" } else { "#6a4fd0" } }); } end_model(); } put(0, "r12 heap", f * 1.8, 0.0, 1.2); }
    }
    if this.shows(e, c) {
        // The fire burns in our room, and the holder on the dark wall is in the other
        if m == 0 { if model("r12 fire") { bx(0.0, 0.0, 0.4, 2.4, 1.8, 0.8, "#8f7be0"); bx(0.0, 1.8, 0.45, 2.7, 0.16, 1.0, gold); bx(0.0, 0.06, 0.76, 1.5, 1.24, 0.12, "#1a1240"); bx(0.0, 0.0, 1.0, 2.0, 0.08, 0.6, "#5a49a8"); for i in 0..3 { can(-0.8 + i * 0.8, 1.96, 0.5, 0.26, 0.34, 0.8, [gold, "#ff9ac8", "#58d0c0"][i]); } for s in [-1, 1] { rod(s * 0.2, 0.2, 0.98, 0.18, 0.9, "#8a5c3a", 0, 90 + s * 14); } bx(0.0, 2.3, 0.05, 1.3, 0.7, 0.08, gold); bx(0.0, 2.37, 0.09, 1.16, 0.56, 0.05, "#58d0c0"); end_model(); }
            put(e, "r12 fire", 0.0, 0.0, 0.0);
            for i in 0..7 { let p = world(e, -0.42 + i * 0.14, 0.26 + luck(i) * 0.1, 0.98); solid_ball(#{ x: p[0], y: p[1] + 0.16, z: p[2], w: 0.24, h: 0.56 + wave(6.0, i) * 0.14 - abs(i - 3) * 0.06, d: 0.2, color: ["#ff8a2a", "#ffc83d", "#ff6a2a"][i % 3], look: "glow" }); }
        } else {
            let lit = this.val("lamp") > 0; let n = "r12 dark" + lit;
            if model(n) { bx(0.0, 0.7, 0.04, 3.4, 1.7, 0.14, gold); bx(0.0, 0.8, 0.1, 3.2, 1.5, 0.1, if lit { "#fff0b8" } else { "#14102e" }, if lit { "glow" } else { "plain" }); bx(0.0, 0.0, 0.5, 1.3, 0.6, 0.7, plum, "wood"); can(0.0, 0.6, 0.5, 0.5, 0.06, 1.0, gold); end_model(); }
            put(e, n, 0.0, 0.0, 0.0);
            if lit { let p = world(e, 0.0, 0.86, 0.5); draw_item("flame", #{ x: p[0], y: p[1], z: p[2], size: 0.5 }); if near == "dark" { for i in 0..4 { let way = [0, -90, -90, 0][i]; mark(e, -1.05 + i * 0.7, 1.72, 0.18, "arrow", 0.42, "#7a3fb0", way); } } }
        }
    }
    if this.shows(2, c) {
        if model("r12 door" + k + open) { if !open { bx(f * -1.0, 0.0, 0.02, 2.0, 2.8, 0.16, "#1a1240"); } for s in [-1, 1] { bx(f * -1.0 + s * 0.94, 0.0, 0.14, 0.22, 2.84, 0.26, gold); } bx(f * -1.0, 2.8, 0.14, 2.16, 0.22, 0.3, gold); bx(f * 1.4, 0.9, 0.06, 1.6, 1.6, 0.12, plum); bx(f * 1.4, 0.98, 0.1, 1.44, 1.44, 0.08, "#1a1240"); end_model(); }
        put(2, "r12 door" + k + open, 0.0, 0.0, 0.0);
        if model("r12 leaf" + k) { bx(0.84, 0.0, 0.0, 1.68, 2.76, 0.12, teal); for y in [0.25, 1.45] { bx(0.84, y, 0.07, 1.36, 1.0, 0.05, mix(teal, "#ffffff", 0.25)); } egg(1.5, 1.24, 0.1, 0.18, 0.18, 0.18, gold); solid_ball(#{ x: 0.84, y: 1.95, z: 0.1, w: 0.5, h: 0.4, d: 0.06, color: "#ffd02e" }); end_model(); }
        put(2, "r12 leaf" + k, f * -1.0 - 0.84, 0.02, 0.14, #{ turn: glide("out12", if this.opened() { -108.0 } else { 0.0 }) });
        if m == 0 {
            if model("r12 pad") { can(0.0, 0.0, 0.0, 0.4, 0.12, 0.9, "#2f7de0"); end_model(); }
            for i in 0..4 { let p = [[1.02, 1.7], [1.78, 1.7], [1.4, 2.04], [1.4, 1.36]][i]; put(2, "r12 pad", p[0], p[1], 0.2, #{ tilt: 90 }); if near == "door" { mark(2, p[0], p[1], 0.36, "arrow", 0.22, "light", [180, 0, -90, 90][i]); } }
            if near == "door" { for i in 0..4 { let p = spot_on(2, 1.13 + i * 0.18, 1.08, 0.2); plain_oval(p.x - 0.014, p.y - 0.014, 0.028, 0.028, if i < this.val("code") { "gold" } else { "#ffffff50" }); } words_on(2, 1.4, 2.62, 0.14, "As the dark wall says,", 0.12, "light"); words_on(2, 1.4, 2.48, 0.14, "seen from this side", 0.12, "light"); }
        }
    }
    if this.shows(g, c) {
        if m == 0 {
            if model("r12 table") { bx(0.0, 0.0, 0.6, 2.6, 0.8, 0.9, plum, "wood"); bx(0.0, 0.8, 0.6, 2.8, 0.12, 1.04, pale); can(-0.8, 0.92, 0.6, 0.8, 0.05, 1.0, "#ffffff"); bx(0.9, 1.9, 0.08, 1.2, 0.5, 0.1, gold); for i in 0..3 { rod(0.55 + i * 0.35, 2.05, 0.18, 0.07, 0.2, "#c9ced8", 90, 0); } can(0.2, 0.92, 0.5, 0.36, 0.46, 0.8, teal); end_model(); }
            put(g, "r12 table", 0.0, 0.0, 0.0);
            if this.val("got-bread") == 0 { let p = world(g, -0.8, 1.16, 0.64); draw_item("bread", #{ x: p[0], y: p[1], z: p[2], turn: 80, size: 0.74 }); }
            if this.val("got-key") == 0 { let p = world(g, 0.9, 1.86, 0.28); draw_item("key-left", #{ x: p[0], y: p[1], z: p[2], turn: 90, size: 0.5 }); }
        } else {
            if model("r12 chest") { open_box(0.0, 0.7, 2.0, 0.9, 1.1, teal, "plain", [-0.8, 0.8], gold); bx(0.0, 0.3, 1.26, 0.6, 0.5, 0.06, gold); plate(0.08, 0.56, 1.3, 0.13, 0.05, "#2b2340"); bx(-0.05, 0.53, 1.29, 0.22, 0.06, 0.05, "#2b2340"); bx(-0.1, 0.45, 1.29, 0.06, 0.1, 0.05, "#2b2340"); bx(0.0, 1.8, 0.05, 1.8, 0.9, 0.1, gold); bx(0.0, 1.88, 0.09, 1.64, 0.74, 0.06, "#ffb8da"); end_model(); }
            put(g, "r12 chest", 0.0, 0.0, 0.0);
            if model("r12 lid") { bx(0.0, 0.0, 0.56, 2.06, 0.24, 1.16, mix(teal, "#ffffff", 0.2)); end_model(); }
            put(g, "r12 lid", 0.0, 0.9, 0.14, #{ tilt: glide("ch12", if this.val("chest") > 0 { -74.0 } else { 0.0 }) });
            if this.val("chest") > 0 && this.val("got-candle") == 0 { let p = world(g, 0.0, 1.16, 0.8); draw_item("candle", #{ x: p[0], y: p[1], z: p[2], size: 0.8 }); }
        }
    }
    if this.shows(4, c) || near == "duck" { if model("r12 rug" + k) { can(0.0, 0.0, 0.0, 2.2, 0.05, 1.0, pink); can(0.0, 0.04, 0.0, 1.7, 0.03, 1.0, "#ffffff"); end_model(); } put(4, "r12 rug" + k, 0.0, 0.0, 0.3); }
    if this.val("duck") > 0 { if c.far > 9.0 { draw_duck(this.me[0] - 0.7, 0.0, this.me[1] + 0.2, c.turn + 14.0, 0.62); } }
    else if m > 0 { draw_duck(0.0, 0.08, 0.3, 24.0, if near == "duck" { 0.9 } else { 0.8 }); }
}
