// Goo Reef: plants bring creatures, creatures bring others, and color spreads from everything that's alive.
//
// A reef (content.reefs, or one that make() gives) is 16 rows of 14 squares:
//   . sand   # rock   , deep sand   % deep rock   ~ sand in the current   = rock in the current
//   c cold sand   k cold rock   w old wood   o open water   O a vent   x a boulder
// Everybody finds what they need within `reach` squares of the plant they live in. `near` is how far plants help or
// bother each other, and `heat` how far a vent is felt. Nothing ever dies: a plant that lacks something fades until it has
// it, and a creature that lacks something drifts off and comes back.

fn theme() { #{ button: "good", button_ink: "light", star: "gold", ink: "ink", shade: "glass", panel: "panel", path: "light", closed: "off" } }
fn plant_of(kind) { content("plants")[kind] }
fn folk_of(kind) { content("folk")[kind] }
fn is_plant(kind) { kind in content("plants") }
fn name_of(kind) { if is_plant(kind) { plant_of(kind).name } else { folk_of(kind).name } }

/* ---- Squares ---- */

fn square(r, c) { if r < 0 || c < 0 || r > 15 || c > 13 { "x" } else { this.l.rows[r].sub_string(c, 1) } }
fn at_x(c) { c - 6.5 }
fn at_z(r) { r - 7.5 }
fn is_deep(s) { s == "," || s == "%" }
fn is_cold(s) { s == "c" || s == "k" }
fn is_flow(s) { s == "~" || s == "=" }
fn base_of(s) { switch s { "." | "," | "~" | "c" => "sand", "#" | "%" | "=" | "k" => "rock", "w" => "wood", "o" => "open", _ => "" } }
fn floor_of(s) { switch s { "," => -1.4, "%" => -1.22, "#" | "=" | "k" => 0.2, "w" => 0.3, "o" => -0.12, _ => 0.0 } }
fn apart(r1, c1, r2, c2) { distance(c1, r1, c2, r2) }
fn is_warm(r, c) { for v in this.l.vents { if apart(r, c, v[0], v[1]) <= 3.2 { return true; } } false }

// Whether a kind of plant can stand on a square at all
fn can_stand(kind, r, c) {
    let s = this.square(r, c);
    let base = base_of(s);
    let p = plant_of(kind);
    if base == "" { return false; }
    // (On open water, what grows on rock can hang on beside a Float Weed)
    if base == "open" { return p.open == true || p.on.contains("rock") && p.flow != true && p.deep != true && p.cold != true && p.warm != true && this.beside("raft", r, c, -1); }
    if !p.on.contains(base) { return false; }
    if p.deep == true && !is_deep(s) || p.cold == true && !is_cold(s) { return false; }
    if p.warm == true && !this.is_warm(r, c) { return false; }
    true
}
// Whether there's a plant of a kind close enough to help or bother one at a square
fn beside(kind, r, c, but) {
    for p in this.plants { if p.kind == kind && p.id != but && apart(p.r, p.c, r, c) <= 1.6 { return true; } }
    false
}
fn beside_soft(r, c) { for p in this.plants { if plant_of(p.kind).soft == true && apart(p.r, p.c, r, c) <= 1.6 { return true; } } false }
// What a plant would lack at a square, or ""
fn trouble(kind, r, c, but) {
    let s = this.square(r, c);
    let p = plant_of(kind);
    if s == "o" && kind != "raft" && !this.beside("raft", r, c, but) { return "raft"; }
    if p.sun == true && is_deep(s) && !this.beside("lamp", r, c, but) { return "sun"; }
    if p.calm == true && is_flow(s) { return "calm"; }
    if p.flow == true && !is_flow(s) { return "flow"; }
    if is_cold(s) {
        let n = 0;
        for q in this.plants { if q.id != but && apart(q.r, q.c, r, c) <= 1.6 { n += 1; } }
        if n < 2 { return "huddle"; }
    }
    if kind != "tube" && !this.l.vents.is_empty() && this.is_warm(r, c) && !this.beside("tube", r, c, but) { return "heat"; }
    if p.soft == true && this.beside("bloom", r, c, but) { return "sting"; }
    ""
}
fn trouble_says(why) {
    switch why {
        "raft" => "It has nothing to hang on to. Put a Float Weed beside it.",
        "sun" => "It's too dark. A Lantern Weed beside it would help.",
        "calm" => "The current pulls at it. It wants calm water.",
        "flow" => "No current reaches it. Put it where the water runs.",
        "huddle" => "It's freezing. It wants two neighbors right beside it.",
        "heat" => "It's too hot. An Ember Tube beside it would drink the heat.",
        "sting" => "The Waving Bloom beside it stings. Keep them two apart.",
        _ => ""
    }
}

/* ---- Beginning ---- */

fn start(puzzle) {
    let game = #{
        reef: 1, reached: 1, l: (), saves: #{}, light: 0.0, plants: [], folk: [], next: 1, done: false, flood: 0.0, card: "", known: [],
        mode: "reef", chosen: "", pick: (), at: [8, 6], keys: false, cx: 0.0, cz: 0.0, wide: 7.4, slide: [0.0, 0.0], hold: (), far: false,
        time: 0.0, beat: 0.0, sun: 0.0, dirty: true, goods: (), web: [], web_pick: "",
        note: "", note_time: 0.0, last_seen: (), away: (), talk: [], told: [], said: 0, quiet: 0.0
    };
    game.enter(1);
    game
}

// Opens a reef: as it was left, or as it was found
fn enter(n) {
    this.reef = n;
    let l = make_level(n);
    l.rows = banked(l.rows);
    l.vents = []; l.least = least_for(l.guests);
    this.pearls = 0; this.calm = 0.0;
    // (Every other square of the current gets a streak, as many as a phone can draw)
    l.streaks = [];
    for r in 0..16 { for c in 0..14 { if is_flow(l.rows[r].sub_string(c, 1)) && (r + c) % 2 == 0 && l.streaks.len() < 26 { l.streaks.push([r, c]); } } }
    for r in 0..16 { for c in 0..14 { if l.rows[r].sub_string(c, 1) == "O" { l.vents.push([r, c]); } } }
    this.l = l;
    this.plants = []; this.folk = []; this.done = false; this.flood = 0.0; this.light = l.light * 1.0; this.next = 1;
    this.chosen = ""; this.pick = (); this.card = ""; this.mode = "reef"; this.goods = (); this.note_time = 0.0; this.hold = (); this.slide = [0.0, 0.0];
    let i = 0;
    for g in l.guests { for k in 0..g[1] {
        let way = luck(i * 3 + 5) * 6.28;
        this.folk.push(#{ kind: g[0], nth: k, state: "", home: -1, r: 0, c: 0, x: sin(way) * 13.0, z: cos(way) * 13.0, y: 1.0, turn: 0.0, wait: 0.0, sad: 0.0, lacks: [], shows: false, given: false, joy: 0.0 });
        i += 1;
    } }
    let saved = this.saves["r" + n];
    if saved != () {
        for p in saved.plants { this.add_plant(p[0], p[1], p[2], p[3]); }
        for i in 0..min(saved.given.len(), this.folk.len()) { this.folk[i].given = saved.given[i]; }
        this.light = saved.light; this.done = saved.done; this.pearls = saved.pearls ?? if saved.done { 1 } else { 0 };
        if this.done { this.flood = 40.0; }
        // (Everyone who has what they need is home already)
        for i in 0..8 { this.look_around(4.0); }
        for i in 0..this.folk.len() { if this.folk[i].state == "home" { let f = this.folk[i]; this.folk[i].x = at_x(f.c); this.folk[i].z = at_z(f.r); this.folk[i].joy = 1.0; } }
    }
    this.lay_web();
    this.cx = 0.0; this.cz = 0.6;
    if this.plants.len() > 0 { let p = this.plants[0]; this.cx = at_x(p.c); this.cz = at_z(p.r); }
    this.keep_in();
    this.dirty = true;
    this.tell("reef" + n);
}
// Deep squares right behind higher ground can't be seen from the front, so the bank is stones there
fn banked(rows) {
    for r in 0..15 { for c in 0..14 { if ",%".contains(rows[r].sub_string(c, 1)) && ".#~=ckw".contains(rows[r + 1].sub_string(c, 1)) { rows[r] = rows[r].sub_string(0, c) + "x" + rows[r].sub_string(c + 1); } } }
    rows
}
fn put_away() {
    let plants = [];
    for p in this.plants { plants.push([p.kind, p.r, p.c, p.age]); }
    let given = [];
    for f in this.folk { given.push(f.given); }
    this.saves["r" + this.reef] = #{ plants: plants, given: given, light: this.light, done: this.done, pearls: this.pearls_of(this.reef) };
    // (Only the newest of the endless ones are kept)
    let old = this.reef - 8;
    if old > 6 { this.saves.remove("r" + old); }
}
fn add_plant(kind, r, c, age) {
    this.plants.push(#{ id: this.next, kind: kind, r: r, c: c, age: age, why: "", well: if age > 0.0 { 1.0 } else { 0.0 }, up: if age > 0.0 { 1.0 } else { 0.0 }, has: #{} });
    this.next += 1;
    this.dirty = true;
}

/* ---- Who needs whom ---- */

// Works out what every plant lacks, and what there is within reach of it. Only when something changed.
fn tally() {
    this.dirty = false;
    let n = this.plants.len();
    let all = [];
    for i in 0..n { let p = this.plants[i]; let why = this.trouble(p.kind, p.r, p.c, p.id); this.plants[i].why = why; if why == "" && p.up >= 1.0 { all.push([p.kind, p.r, p.c]); } }
    for f in this.folk { if f.state == "home" { all.push([f.kind, f.r, f.c]); } }
    let reach = setting("reach");
    for i in 0..n {
        let has = #{};
        let p = this.plants[i];
        for a in all { if apart(p.r, p.c, a[1], a[2]) <= reach { has[a[0]] = (has[a[0]] ?? 0) + 1; } }
        this.plants[i].has = has;
    }
    this.goods = ();
}
// What a creature would lack if it lived in a plant, as [kind, how many more], and how much of it there is, from 0 to 1
fn lacks_at(f, p) {
    let lacks = [];
    let got = 0.0;
    let all = 0.0;
    for need in folk_of(f.kind).needs {
        let wanted = need[1] + if f.kind == "dart" && (p.has.grump ?? 0) > 0 { 1 } else { 0 };
        let have = min(p.has[need[0]] ?? 0, wanted);
        got += have; all += wanted;
        if have < wanted { lacks.push([need[0], wanted - have]); }
    }
    [lacks, got / all]
}
fn plant_at(r, c) { for i in 0..this.plants.len() { let p = this.plants[i]; if p.r == r && p.c == c { return i; } } -1 }

// Has everyone look for a home, stay, or drift off
fn look_around(seconds) {
    if this.dirty { this.tally(); }
    let shy = [];
    for i in 0..this.folk.len() {
        let f = this.folk[i];
        let kind = folk_of(f.kind);
        let best = ();
        let most = 0.0;
        let own = ();
        for p in this.plants {
            if p.kind != kind.home || p.why != "" || p.up < 1.0 { continue; }
            let taken = false;
            for k in 0..this.folk.len() { if k != i && this.folk[k].kind == f.kind && this.folk[k].home == p.id { taken = true; } }
            if taken { continue; }
            let found = lacks_at(f, p);
            let part = found[1] + if p.id == f.home { 0.01 } else { 0.0 };
            if p.id == f.home { own = found; }
            if part > most { most = part; best = [p, found[0]]; }
        }
        let full = best != () && best[1].is_empty();
        if f.state == "home" {
            if own != () && own[0].is_empty() {
                if f.sad > 0.0 { this.folk[i].sad = 0.0; this.folk[i].lacks = []; }
                let to = this.wanted_at(i);
                if to != () { this.move_in(i, to); }
                continue;
            }
            if full { this.move_in(i, best[0]); continue; }
            this.folk[i].lacks = if own == () { [[kind.home, 1]] } else { own[0] };
            this.folk[i].sad += seconds;
            if this.folk[i].sad > 15.0 { this.drift_off(i); }
        } else if full {
            if f.home != best[0].id { this.settle_by(i, best[0]); }
            this.folk[i].state = "peek"; this.folk[i].lacks = []; this.folk[i].shows = true;
            this.folk[i].wait += seconds;
            if this.folk[i].wait > 2.4 { this.move_in(i, best[0]); }
        } else {
            this.folk[i].wait = 0.0;
            if best == () { this.folk[i].state = ""; this.folk[i].home = -1; this.folk[i].shows = false; continue; }
            if f.home != best[0].id { this.settle_by(i, best[0]); }
            this.folk[i].state = "peek"; this.folk[i].lacks = best[1];
            shy.push([most, i]);
        }
    }
    // (Only the three who are closest to moving in show themselves, so they never crowd the reef)
    for one in shy { let ahead = 0; for other in shy { if other[0] > one[0] || other[0] == one[0] && other[1] < one[1] { ahead += 1; } } this.show_one(one[1], ahead < 3); }
}
// A better home for somebody who lives here, when somebody else counts on them there and nobody does where they are: they
// move over, so it never matters which of two homes they took first
fn wanted_at(i) {
    let f = this.folk[i];
    let reach = setting("reach");
    for g in this.folk {
        if g.home < 0 || g.state == "home" || !g.lacks.some(|one| one[0] == f.kind) || apart(g.r, g.c, f.r, f.c) <= reach { continue; }
        for h in this.folk { if h.state == "home" && apart(h.r, h.c, f.r, f.c) <= reach && folk_of(h.kind).needs.some(|one| one[0] == f.kind) { return (); } }
        for p in this.plants {
            if p.kind != folk_of(f.kind).home || p.why != "" || p.up < 1.0 || apart(p.r, p.c, g.r, g.c) > reach || !lacks_at(f, p)[0].is_empty() { continue; }
            let taken = false;
            for h in this.folk { if h.kind == f.kind && h.home == p.id { taken = true; } }
            if !taken { return p; }
        }
    }
    ()
}
fn show_one(i, on) { if on && !this.folk[i].shows { this.meet(this.folk[i].kind); } this.folk[i].shows = on; }
fn settle_by(i, p) { this.folk[i].home = p.id; this.folk[i].r = p.r; this.folk[i].c = p.c; }
fn meet(kind) {
    if this.known.contains(kind) { return; }
    this.known.push(kind);
    sound("peek");
    this.say_so("Somebody new is looking: " + folk_of(kind).name);
}
fn move_in(i, p) {
    this.settle_by(i, p);
    let was = this.folk[i].state;
    this.folk[i].state = "home"; this.folk[i].sad = 0.0; this.folk[i].lacks = []; this.folk[i].shows = true; this.folk[i].wait = 0.0;
    this.dirty = true;
    if was == "home" { return; }
    let kind = this.folk[i].kind;
    if !this.known.contains(kind) { this.known.push(kind); }
    sound("home");
    if !this.folk[i].given {
        this.folk[i].given = true;
        let gift = folk_of(kind).gift;
        this.light += gift;
        this.say_so(folk_of(kind).name + " moved in and brought " + gift + " light");
    } else { this.say_so(folk_of(kind).name + if kind == "dart" || kind == "pip" || kind == "spark" || kind == "skip" { " are back" } else { " is back" }); }
}
fn drift_off(i) {
    this.folk[i].state = ""; this.folk[i].home = -1; this.folk[i].sad = 0.0; this.folk[i].wait = -4.0; this.folk[i].shows = false;
    this.dirty = true;
    sound("off");
    this.say_so(folk_of(this.folk[i].kind).name + if this.folk[i].kind == "dart" { " drifted off. They'll be back" } else { " drifted off, but will be back" });
}
fn at_home() { let n = 0; for f in this.folk { if f.state == "home" { n += 1; } } n }

/* ---- Planting ---- */

// The fewest plants everybody here can live on: enough homes for each kind, and enough of what each one asks for
fn least_for(guests) {
    let all = #{}; let folk = content("folk"); let plants = content("plants");
    for g in guests {
        for need in folk[g[0]].needs { if need[0] in plants { all[need[0]] = max(all[need[0]] ?? 0, need[1]); } }
        let home = folk[g[0]].home; all[home] = max(all[home] ?? 0, g[1]);
        if g[0] == "grump" { all.twig = 3; }
        if g[0] == "crab" { all.button = max(all.button ?? 0, g[1]); }
    }
    let n = 0; for k in all.keys() { n += all[k]; } n
}
// Stars (kept as pearls): one for a living reef, two with one plant to spare, and three with as few plants as there can be
fn least() { this.l.least ?? least_for(this.l.guests) }
fn pearls_for(many) { let least = this.least(); if many <= least { 3 } else if many <= least + 1 { 2 } else { 1 } }
fn pearls_of(n) { if n == this.reef { if this.done { max(this.pearls ?? 0, 1) } else { 0 } } else { let s = this.saves["r" + n]; if s == () { 0 } else { s.pearls ?? if s.done { 1 } else { 0 } } } }
fn room() { if this.done { 36 } else { this.l.room } }
fn plant(kind, r, c) {
    let p = plant_of(kind);
    if this.plant_at(r, c) >= 0 { return false; }
    if !this.can_stand(kind, r, c) { sound("no"); this.say_so(this.stand_says(kind)); return false; }
    if this.plants.len() >= this.room() { sound("no"); this.say_so("This reef is full. Lift something first"); return false; }
    if this.light < p.cost { sound("no"); this.say_so("Not enough light yet. It always comes back"); return false; }
    this.light -= p.cost;
    this.add_plant(kind, r, c, 0.0);
    sound("plant");
    let s = this.square(r, c);
    this.aim();
    let at = on_screen(at_x(c), floor_of(s) + 0.3, at_z(r));
    burst(at.x, at.y, kind, 12);
    let why = this.trouble(kind, r, c, this.next - 1);
    if why != "" { this.say_so(trouble_says(why)); }
    true
}
fn stand_says(kind) {
    let p = plant_of(kind);
    if p.deep == true { "It only grows in the deep" } else if p.cold == true { "It only grows in cold water" } else if p.warm == true { "It only grows close to a vent" } else if p.open == true { "It only floats on open water" } else if p.wood == true { "It only grows on old wood" } else if p.on.len() > 1 { "It can't grow there" } else { "It grows on " + p.on[0] }
}
fn lift(i) {
    let p = this.plants[i];
    this.light += plant_of(p.kind).cost;
    this.plants.remove(i);
    this.dirty = true; this.pick = ();
    sound("lift");
    this.say_so("You have its light back");
}
// The squares where the chosen plant can stand, each with whether it would do well there
fn find_goods() {
    let all = [];
    for r in 0..16 { for c in 0..14 {
        if this.can_stand(this.chosen, r, c) && this.plant_at(r, c) < 0 { all.push([r, c, this.trouble(this.chosen, r, c, -1) == "" && !(this.chosen == "bloom" && this.beside_soft(r, c))]); }
    } }
    this.goods = all;
}

/* ---- Looking around ---- */

fn aim() { camera_flat(this.cx, 9.0, this.cz + 7.5, this.cx, 0.0, this.cz, this.wide); }
fn keep_in() {
    let side = max(7.6 - this.wide * 0.5, 0.0);
    let deep = max(9.6 - this.wide * 0.8, 1.0);
    this.cx = limit(this.cx, -side, side);
    this.cz = limit(this.cz, -deep, deep + 1.5);
}
fn square_at(x, y) {
    this.aim();
    // (Deep squares lie lower, and are seen further down)
    for level in [0.1, -1.35] {
        let at = on_ground(x, y, level);
        if at == () { continue; }
        let r = (at.z + 7.5).round().to_int();
        let c = (at.x + 6.5).round().to_int();
        if r < 0 || c < 0 || r > 15 || c > 13 { continue; }
        let s = this.square(r, c);
        if is_deep(s) == (level < 0.0) && s != "x" && s != "O" { return [r, c]; }
    }
    ()
}
fn tap_square(r, c) {
    let i = this.plant_at(r, c);
    this.at = [r, c];
    if i >= 0 {
        sound("tap");
        // (Tapped again, it shows who lives in it, one after another)
        let from = 0;
        let id = this.plants[i].id;
        if this.pick != () { if this.pick.plant == id { from = 1; } else if this.pick.folk != () && this.folk[this.pick.folk].home == id { from = this.pick.folk + 2; } }
        this.chosen = ""; this.goods = ();
        if from > 0 { for k in from - 1..this.folk.len() { if this.folk[k].shows && this.folk[k].home == id { this.pick = #{ folk: k }; return; } } }
        this.pick = #{ plant: id };
        return;
    }
    if this.chosen != "" { this.pick = (); if this.plant(this.chosen, r, c) && this.light < plant_of(this.chosen).cost { this.chosen = ""; } return; }
    this.pick = ();
}
fn on_press(x, y) {
    if this.talking() || this.mode != "reef" || this.card != "" || this.away != () { return true; }
    this.keys = false;
    this.hold = #{ x: x, y: y, cx: this.cx, cz: this.cz, moved: false, px: x, py: y };
    this.slide = [0.0, 0.0];
    true
}
fn on_move(x, y) {
    if this.hold == () { return false; }
    let h = this.hold;
    if !h.moved && distance(h.x, h.y, x, y) < 0.022 { return false; }
    this.hold.moved = true;
    this.cx = h.cx - (x - h.x) * this.wide;
    this.cz = h.cz - (y - h.y) * this.wide * 1.3;
    this.slide = [(h.px - x) * this.wide * 14.0, (h.py - y) * this.wide * 1.3 * 14.0];
    this.hold.px = x; this.hold.py = y;
    this.keep_in();
    true
}
fn on_release(x, y) {
    if this.hold == () { return false; }
    let moved = this.hold.moved;
    this.hold = ();
    if moved { return true; }
    let at = this.square_at(x, y);
    // A creature under the finger is meant when it's closer than a plant there, unless something is being planted
    if this.chosen == "" {
        this.aim();
        let best = -1;
        let least = 0.085;
        if at != () && this.plant_at(at[0], at[1]) >= 0 { let s = on_screen(at_x(at[1]), floor_of(this.square(at[0], at[1])), at_z(at[0])); least = min(least, distance(s.x, s.y, x, y) * 0.8); }
        for i in 0..this.folk.len() {
            let f = this.folk[i];
            if !f.shows { continue; }
            let s = on_screen(f.x, f.y + 0.3, f.z);
            let far = distance(s.x, s.y, x, y);
            if far < least { least = far; best = i; }
        }
        if best >= 0 { sound("tap"); this.pick = #{ folk: best }; return true; }
    }
    if at == () { this.pick = (); return true; }
    this.tap_square(at[0], at[1]);
    true
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    let close = key == "Backspace" || key == "Escape";
    if this.away != () || this.card != "" { return false; }
    if this.mode != "reef" { if close || key == "w" && this.mode == "web" || key == "c" && this.mode == "map" { sound("tap"); this.mode = "reef"; return true; } return false; }
    let way = switch key { "ArrowLeft" => [0, -1], "ArrowRight" => [0, 1], "ArrowUp" => [-1, 0], "ArrowDown" => [1, 0], _ => () };
    if way != () {
        if this.keys { this.at = [limit(this.at[0] + way[0], 0, 15), limit(this.at[1] + way[1], 0, 13)]; }
        this.keys = true;
        return true;
    }
    if key == "Enter" || key == " " {
        if !this.keys { this.keys = true; return true; }
        this.tap_square(this.at[0], this.at[1]);
        return true;
    }
    if key == "q" || key == "e" {
        let all = this.l.plants;
        let i = all.index_of(this.chosen);
        i = if i < 0 { if key == "e" { 0 } else { all.len() - 1 } } else { (i + if key == "e" { 1 } else { all.len() - 1 }) % all.len() };
        this.choose(all[i]);
        return true;
    }
    if key == "x" && this.pick != () && this.pick.plant != () { this.on_spot("lift"); return true; }
    if key == "x" { let i = this.plant_at(this.at[0], this.at[1]); if i >= 0 && this.keys { this.lift(i); return true; } }
    if key == "w" { this.on_spot("web"); return true; }
    if key == "c" { this.on_spot("map"); return true; }
    if key == "z" { this.on_spot("zoom"); return true; }
    if close { if this.chosen == "" && this.pick == () { return false; } this.chosen = ""; this.pick = (); this.goods = (); return true; }
    false
}
fn choose(kind) { sound("tap"); this.chosen = if this.chosen == kind { "" } else { kind }; this.pick = (); this.goods = (); }

/* ---- Buttons ---- */

fn card_box(i) { let n = this.l.plants.len(); let w = min((0.95 - (n - 1) * 0.014) / n, 0.2); let all = n * w + (n - 1) * 0.014; #{ x: 0.5 - all / 2.0 + i * (w + 0.014), y: 1.385, w: w, h: 0.19 } }
fn won_buttons() { [["on", "Next Reef"], ["stay", "Stay a While"]] }
fn map_page() { #{ places: map_places(6, 0.2, 0.42, 0.6, 0.72), reached: this.reached } }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.away != () { return card_spots([["take", "Lovely"]]); }
    if this.card == "won" { return card_spots(won_buttons()); }
    let all = [];
    if this.mode == "map" {
        let m = this.map_page();
        for i in 0..min(this.reached, 6) { all.push(#{ id: "reef" + (i + 1), x: m.places[i][0] - 0.1, y: m.places[i][1] - 0.1, w: 0.2, h: 0.2, label: content("reefs")[i].name + if this.is_done(i + 1) { ", in color" } else { "" } }); }
        all.push(#{ id: "close", x: 0.04, y: 1.44, w: 0.43, h: 0.12, label: "Back" });
        if this.reached > 6 { all.push(#{ id: "beyond", x: 0.53, y: 1.44, w: 0.43, h: 0.12, label: "Reef " + this.reached }); }
        return all;
    }
    if this.mode == "web" {
        for n in this.web { all.push(#{ id: "node " + n.kind, x: n.x - 0.075, y: n.y - 0.075, w: 0.15, h: 0.15, label: if is_plant(n.kind) || this.known.contains(n.kind) { name_of(n.kind) } else { "Somebody you haven't met" } }); }
        all.push(#{ id: "close", x: 0.86, y: 0.03, w: 0.11, h: 0.11, label: "Back to the reef" });
        return all;
    }
    all.push(#{ id: "map", x: 0.03, y: 0.03, w: 0.11, h: 0.11, label: "Chart of reefs" });
    all.push(#{ id: "zoom", x: 0.73, y: 0.03, w: 0.11, h: 0.11, label: if this.far { "Look closer" } else { "Look from farther away" } });
    all.push(#{ id: "web", x: 0.86, y: 0.03, w: 0.11, h: 0.11, label: "Who needs whom" });
    for i in 0..this.l.plants.len() { let b = this.card_box(i); let p = plant_of(this.l.plants[i]); all.push(#{ id: "card " + this.l.plants[i], x: b.x, y: b.y, w: b.w, h: b.h, label: p.name + ", " + p.cost + " light" }); }
    if this.pick != () {
        all.push(#{ id: "shut", x: 0.88, y: 1.075, w: 0.09, h: 0.09, label: "Close" });
        if this.pick.plant != () { all.push(#{ id: "lift", x: 0.71, y: 1.255, w: 0.25, h: 0.09, label: "Lift it and get its light back" }); }
    }
    if this.done && this.pick == () { all.push(#{ id: "on", x: 0.29, y: 1.27, w: 0.42, h: 0.095, label: "Next reef" }); }
    all
}
fn is_done(n) { if n == this.reef { this.done } else { let s = this.saves["r" + n]; s != () && s.done } }
fn sail_to(n) { this.put_away(); this.enter(n); }
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id == "take" { this.away = (); sound("bright"); burst(0.5, 0.7, "gold", 24); return "keep"; }
    if id == "on" { sound("tap"); this.sail_to(this.reef + 1); return "keep"; }
    if id == "stay" { sound("tap"); this.card = ""; return "keep"; }
    if id == "map" || id == "web" { sound("tap"); this.mode = id; this.chosen = ""; this.pick = (); this.goods = (); this.web_pick = ""; return "keep"; }
    if id == "close" { sound("tap"); this.mode = "reef"; return "keep"; }
    if id == "beyond" { sound("tap"); this.sail_to(this.reached); return "keep"; }
    if id == "zoom" { sound("tap"); this.far = !this.far; return "keep"; }
    if id == "shut" { sound("tap"); this.pick = (); return "keep"; }
    if id == "lift" && this.pick != () { for i in 0..this.plants.len() { if this.plants[i].id == this.pick.plant { this.lift(i); return "keep"; } } this.pick = (); return "keep"; }
    if id.starts_with("reef") { sound("tap"); let n = parse_int(id.sub_string(4)); if n == this.reef { this.mode = "reef"; } else { this.sail_to(n); } return "keep"; }
    if id.starts_with("node ") { sound("tap"); this.web_pick = id.sub_string(5); return "keep"; }
    if id.starts_with("card ") { this.choose(id.sub_string(5)); return "keep"; }
    false
}

/* ---- As time goes by ---- */

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.hold != () && fingers().len() == 0 { this.hold = (); }
    this.catch_up();
    if this.talk_frame(seconds) { this.time += seconds; return true; }
    this.time += seconds;
    this.note_frame(seconds);
    if this.away != () { return true; }
    // The view slides on a little after a finger lets go, and follows the cursor
    if this.hold == () && (abs(this.slide[0]) > 0.02 || abs(this.slide[1]) > 0.02) {
        this.cx += this.slide[0] * seconds; this.cz += this.slide[1] * seconds;
        let slow = max(1.0 - seconds * 4.0, 0.0);
        this.slide = [this.slide[0] * slow, this.slide[1] * slow];
        this.keep_in();
    }
    let wide = if this.far { 13.0 } else { 7.4 };
    if abs(this.wide - wide) > 0.01 { this.wide += (wide - this.wide) * min(seconds * 6.0, 1.0); this.keep_in(); }
    if this.keys && this.mode == "reef" {
        let x = at_x(this.at[1]);
        let z = at_z(this.at[0]);
        let off = min(seconds * 5.0, 1.0);
        let side = this.wide * 0.3;
        if x < this.cx - side { this.cx += (x + side - this.cx) * off; } else if x > this.cx + side { this.cx += (x - side - this.cx) * off; }
        if z < this.cz - side { this.cz += (z + side - this.cz) * off; } else if z > this.cz + side * 0.7 { this.cz += (z - side * 0.7 - this.cz) * off; }
        this.keep_in();
    }
    // Plants come up, and brighten or fade
    for i in 0..this.plants.len() {
        let p = this.plants[i];
        this.plants[i].age = p.age + seconds;
        if p.up < 1.0 { this.plants[i].up = min(p.up + seconds * 0.7, 1.0); if this.plants[i].up >= 1.0 { this.dirty = true; } }
        let to = if p.why == "" && p.up > 0.5 { 1.0 } else { 0.0 };
        if p.well != to { this.plants[i].well = if to > p.well { min(p.well + seconds * 0.45, 1.0) } else { max(p.well - seconds * 0.35, 0.0) }; }
    }
    this.beat += seconds;
    if this.beat > 0.3 { this.look_around(this.beat); this.beat = 0.0; }
    this.swim(seconds);
    // Light: some always comes down from above, most of all to somebody who has little, and what lives gives more
    this.sun += seconds * ((if this.light < 10.0 { 0.34 } else { 0.05 }) + this.at_home() * 0.035);
    if this.sun >= 1.0 { this.sun -= 1.0; this.light += 1.0; this.glint(); }
    if this.done && this.flood < 40.0 { this.flood = min(this.flood + seconds * (3.0 + this.flood), 40.0); if this.flood >= 40.0 && this.card == "" { this.tell("home" + this.reef); this.card = "won"; } }
    // (A living reef can still win more pearls: lift what nobody needs, and see that everybody stays)
    let full = this.folk.len() == this.at_home();
    if this.done && full && this.calm_with == this.plants.len() { this.calm = (this.calm ?? 0.0) + seconds; } else { this.calm = 0.0; this.calm_with = this.plants.len(); }
    if this.done && this.calm > 20.0 && this.pearls_for(this.plants.len()) > this.pearls_of(this.reef) {
        this.pearls = this.pearls_for(this.plants.len()); sound("bright"); fireworks(["gold", "light"], 0.5);
        this.say_so(if this.pearls == 3 { "Three stars! Not a plant too many" } else { "Another star!" });
    }
    if !this.done && full {
        this.done = true; this.pearls = this.pearls_for(this.plants.len()); this.flood = 0.5; this.pick = (); this.chosen = ""; this.goods = (); this.mode = "reef"; this.far = true;
        this.reached = max(this.reached, this.reef + 1);
        sound("bright");
        fireworks(["gold", "bloom", "raft", "skip"], 0.6);
    }
    true
}
// A bit of light rises from somebody who lives here
fn glint() {
    if this.mode != "reef" || this.folk.is_empty() { return; }
    let f = this.folk[random(this.folk.len())];
    if f.state != "home" { return; }
    this.aim();
    let at = on_screen(f.x, f.y + 0.6, f.z);
    if at.x > 0.05 && at.x < 0.95 && at.y > 0.3 && at.y < 1.05 { rise("+1", at.x, at.y, 0.045, "gold"); }
}
// What went on while nobody was here
fn catch_up() {
    let gone = this.time_away(86400);
    if gone < 90.0 { return; }
    let more = min((gone / 600.0 * this.at_home()).to_int(), 60);
    for i in 0..this.plants.len() { this.plants[i].age += gone; }
    this.light += more;
    if gone > 900.0 && this.plants.len() > 0 { this.away = #{ gone: gone, light: more }; }
}

// Everybody goes where they're going
fn swim(seconds) {
    let quarry = ();
    for i in 0..this.folk.len() {
        let f = this.folk[i];
        if f.kind == "dart" && f.state == "home" && quarry == () { quarry = f; }
        let tx = f.x;
        let tz = f.z;
        let ty = 1.2;
        let pace = 1.5;
        if f.state == "" || !f.shows {
            let far = max(distance(0, 0, f.x, f.z), 0.1);
            if far > 13.0 { continue; }
            tx = f.x / far * 14.0; tz = f.z / far * 14.0;
        } else {
            let hx = at_x(f.c);
            let hz = at_z(f.r);
            let floor = floor_of(this.square(f.r, f.c));
            let t = this.time * 0.22 + i * 2.1;
            if f.state == "peek" { let way = i * 2.4 + 0.6; tx = hx + sin(way) * 1.5; tz = hz + cos(way) * 1.1; ty = floor + 0.9; if f.kind == "whale" { tz = hz - 3.6; ty = floor - 1.6; } }
            else {
                let round = switch f.kind { "dart" | "pip" | "spark" => 0.25, "nib" | "crab" => 0.75, "curl" => 0.5, "ray" | "flip" => 2.3, "turtle" => 1.9, "whale" => 4.6, "skip" => 1.2, _ => 1.05 };
                tx = hx + sin(t) * round; tz = hz + cos(t * 1.3) * round * 0.7 + if round < 2.0 { 0.35 } else { 0.0 };
                ty = floor + switch f.kind { "nib" | "crab" => 0.0, "inky" | "smolder" => 0.12, "turtle" => 0.9, "ray" => 1.5, "whale" => -1.3, "skip" => 0.35, "pip" => 0.75, "curl" => 0.75, _ => 1.0 };
                pace = switch f.kind { "nib" => 0.35, "crab" => 0.6, "turtle" => 0.7, "whale" => 0.9, _ => 1.5 };
            }
            if f.kind == "nib" || f.kind == "crab" { ty = floor_of(this.square((f.z + 7.5).round().to_int(), (f.x + 6.5).round().to_int())); }
            // (A Grump goes after the little fish for a while, then gives up and goes home)
            if f.kind == "grump" && f.state == "home" && quarry != () && this.time % 17.0 < 8.0 { tx = quarry.x + sin(this.time * 0.8) * 1.3; tz = quarry.z + cos(this.time * 0.8) * 1.0; pace = 2.2; }
        }
        let dx = tx - f.x;
        let dz = tz - f.z;
        let far = distance(0, 0, dx, dz);
        if far > 2.0 { pace *= 2.6; }
        let step = min(far * min(seconds * 1.8, 1.0), pace * seconds);
        if far > 0.01 {
            this.folk[i].x = f.x + dx / far * step; this.folk[i].z = f.z + dz / far * step;
            this.folk[i].turn = f.turn + (limit(dx / far * min(far * 2.0, 1.0), -1.0, 1.0) * 62.0 - f.turn) * min(seconds * 2.5, 1.0);
        }
        this.folk[i].y = f.y + (ty - f.y) * min(seconds * 1.6, 1.0);
        let joy = if f.state == "home" && f.sad <= 0.0 { 1.0 } else { 0.0 };
        if f.joy != joy { this.folk[i].joy = if joy > f.joy { min(f.joy + seconds * 0.6, 1.0) } else { max(f.joy - seconds * 0.4, 0.0) }; }
    }
}

fn finished() { false }
fn status() { "Reef " + this.reef + ", " + this.l.name + ": " + this.at_home() + " of " + this.folk.len() + " home" }

/* ---- Reefs without end ---- */

// Everybody a creature needs, itself included, as #{ kind: how many }
fn follow(all, kind, n) {
    all[kind] = max(all[kind] ?? 0, n);
    for need in folk_of(kind).needs { if is_plant(need[0]) { all[need[0]] = max(all[need[0]] ?? 0, need[1]); } else { all = follow(all, need[0], need[1]); } }
    all
}
fn blot(rows, letter, r, c, size, over) {
    for y in 0..16 { for x in 0..14 { if apart(r, c, y, x) + random() * 0.7 < size && over.contains(rows[y][x]) { rows[y][x] = letter; } } }
    rows
}
fn make(plan) {
    let last = #{ stream: "turtle", stairs: "ray", cold: "flip", wreck: "inky", vents: "smolder", open: "whale" }[plan.look];
    let all = follow(#{}, last, 1);
    if (all.dart ?? 0) > 0 { all.dart = 2; }
    // A second idea from another water, and more neighbors
    let second = if plan.second == plan.look || plan.look == "open" || plan.look == "stairs" && plan.second == "vents" { "none" } else { plan.second };
    let more = switch second { "stream" => ["curl"], "stairs" => ["moon"], "vents" => ["spark"], _ => [] };
    let pool = shuffled(["grump", "pip", "nib", "dab"]);
    if plan.look == "stream" { pool.insert(0, "curl"); }
    while more.len() < plan.many - 1 && !pool.is_empty() { let k = pool.remove(0); if !(k in all) { more.push(k); } }
    for k in more { all = follow(all, k, 1); }
    if "grump" in all { all.dart = 2; all.twig = 3; }
    // Its water: one sort of ground, with patches of the others
    let rows = table(16, 14, if plan.look == "open" { "o" } else { "." });
    let mid = [6 + random(4), 5 + random(4)];
    if plan.look == "open" {
        rows = blot(rows, ".", mid[0], mid[1] - 1, 2.6, ["o"]);
        rows = blot(rows, ".", random(4), random(14), 2.4, ["o"]);
        rows = blot(rows, ".", 12 + random(4), random(14), 2.4, ["o"]);
    }
    if plan.look == "stairs" { let edge = mid[1] + 1; for r in 0..16 { edge = limit(edge + random(3) - 1, mid[1], mid[1] + 2); for c in edge..14 { rows[r][c] = ","; } } }
    if second == "stairs" { rows = blot(rows, ",", mid[0], mid[1] + 3, 2.8, ["."]); }
    for i in 0..6 { let at = if i == 0 { mid } else if i == 1 { [mid[0] + 1, mid[1] + 2] } else { [random(16), random(14)] }; rows = blot(rows, "#", at[0], at[1], 1.1 + random() * 0.6, ["."]); rows = blot(rows, "%", at[0], at[1], 1.1 + random() * 0.6, [","]); }
    if plan.look == "cold" { let r0 = mid[0]; for r in 0..16 { for c in 0..14 { if r + random(2) <= r0 { rows[r][c] = switch rows[r][c] { "." => "c", "#" => "k", _ => rows[r][c] }; } } } }
    if plan.look == "stream" || second == "stream" { let c = mid[1] + 2; for r in 0..16 { if r > 0 { c = limit(c + random(3) - 1, mid[1] + 1, 12); } for k in [c, c + 1] { if k < 14 { rows[r][k] = switch rows[r][k] { "." => if random(3) == 0 { "=" } else { "~" }, "#" => "=", _ => rows[r][k] }; } } } }
    if plan.look == "wreck" { for r in mid[0]..mid[0] + 3 { for c in mid[1] - 2..mid[1] + 4 { if c >= 0 && c < 14 && !(r != mid[0] + 1 && (c == mid[1] - 2 || c == mid[1] + 3)) { rows[r][c] = "w"; } } } }
    let vents = [];
    // (A wreck lies over the middle, so its vent is just behind it)
    if plan.look == "vents" || second == "vents" { for i in 0..if plan.look == "vents" { 3 } else { 1 } { let at = if i == 0 { [mid[0] + if plan.look == "wreck" { 3 } else { 1 }, mid[1] + 1] } else { [random(16), random(14)] }; if rows[at[0]][at[1]] == "." || rows[at[0]][at[1]] == "#" { rows[at[0]][at[1]] = "O"; vents.push(at); } } }
    if plan.look != "open" { for r in 0..16 { for c in 0..14 { if distance(6.5, 7.5, c, r * 0.9 + 0.75) + random() > 8.3 { rows[r][c] = "x"; } } } }
    let kinds = [];
    for k in ["weed", "twig", "cup", "fan", "bloom", "lamp", "kelp", "button", "tube", "raft"] { if k in all { kinds.push(k); } }
    let guests = [];
    for k in content("folk").keys() { if k in all { guests.push([k, all[k]]); } }
    let l = #{ name: "", look: plan.look, rows: banked(as_text(rows)), plants: kinds, guests: guests, room: 0, light: 16, flow: [0.2, 1], vents: vents };
    // Somewhere on it there has to be a garden where everybody would stay
    l.garden = garden(l, all, mid);
    if l.garden.is_empty() { return (); }
    l.room = l.garden.len() + plan.spare;
    let first = #{ stream: ["Drifting", "Running", "Winding"], stairs: ["Dim", "Sunken", "Twilight"], cold: ["Frosty", "Shivering", "Pale"], wreck: ["Creaky", "Forgotten", "Barnacle"], vents: ["Bubbling", "Steaming", "Glowing"], open: ["Wandering", "Far", "Bottomless"] }[plan.look];
    l.name = "The " + pick(first) + " " + pick(["Garden", "Hollow", "Bank", "Shoal", "Steps", "Meadow", "Corner", "Ledge"]);
    l
}
// Tries to plant everything that's needed in one garden where everybody would stay: how many plants that took, or 0 when it
// can't be done
fn garden(l, all, mid) {
    let order = ["raft", "tube", "lamp", "kelp", "button", "fan", "bloom", "twig", "cup", "weed"];
    for turn in 0..9 {
        let at = [mid[0] + random(5) - 2, mid[1] + random(5) - 2];
        let near_by = [];
        for r in at[0] - 2..at[0] + 3 { for c in at[1] - 2..at[1] + 3 { if r >= 0 && c >= 0 && r < 16 && c < 14 && apart(r, c, at[0], at[1]) <= if turn < 5 { 2.3 } else { 1.8 } { near_by.push([r, c]); } } }
        near_by = shuffled(near_by);
        let sea = #{ l: l, plants: [], folk: [], next: 1, dirty: false, goods: () };
        let good = true;
        for kind in order {
            for k in 0..(all[kind] ?? 0) {
                let best = ();
                for s in near_by {
                    if sea.plant_at(s[0], s[1]) >= 0 || !sea.can_stand(kind, s[0], s[1]) { continue; }
                    let why = sea.trouble(kind, s[0], s[1], -1);
                    if (why == "" || why == "huddle") && !(kind == "bloom" && k > 0) { best = s; break; }
                }
                if best == () { good = false; break; }
                sea.add_plant(kind, best[0], best[1], 1.0);
            }
            if !good { break; }
        }
        if !good { continue; }
        for p in sea.plants { if sea.trouble(p.kind, p.r, p.c, p.id) != "" { good = false; break; } }
        if good && sea.all_settle() { return sea.plants.map(|p| [p.kind, p.r, p.c]); }
    }
    []
}
// Whether everybody in l.guests would find a home, with all of them there
fn all_settle() {
    let left = [];
    for g in this.l.guests { for k in 0..g[1] { left.push(g[0]); } }
    while !left.is_empty() {
        this.tally();
        let more = [];
        for kind in left {
            let f = #{ kind: kind, home: -1 };
            let to = ();
            for p in this.plants {
                if p.kind != folk_of(kind).home || this.folk.some(|q| q.kind == kind && q.home == p.id) { continue; }
                // (Little fish have to be glad with a Grump about)
                if kind == "dart" && this.l.guests.some(|g| g[0] == "grump") && (p.has.twig ?? 0) < 3 { continue; }
                if lacks_at(f, p)[0].is_empty() { to = p; break; }
            }
            if to == () { more.push(kind); } else { this.folk.push(#{ kind: kind, home: to.id, state: "home", r: to.r, c: to.c }); }
        }
        if more.len() == left.len() { return false; }
        left = more;
    }
    true
}

/* ---- The sea floor ---- */

fn sea_of(look) {
    switch look {
        "stairs" => #{ color: "#1a5fae", deep: 0.12, gray: "#8796b0" }, "cold" => #{ color: "#4aa7d8", deep: 0.09, gray: "#9db0c4" },
        "wreck" => #{ color: "#1c7f8f", deep: 0.11, gray: "#8a9a9c" }, "vents" => #{ color: "#3a5f9c", deep: 0.10, gray: "#97929f" },
        "open" => #{ color: "#1268b8", deep: 0.17, gray: "#8397b0" }, _ => #{ color: "#1584b8", deep: 0.10, gray: "#8f9fae" }
    }
}
fn low_of(look, second) { if look == "open" { -6.0 } else if second { -1.4 } else { 0.0 } }
fn make_floor(name) {
    if !model(name) { return; }
    let l = this.l;
    let deep = false;
    for row in l.rows { if row.contains(",") || row.contains("%") { deep = true; } }
    let low = low_of(l.look, deep);
    solid_block(#{ y: low - 0.5, w: 70, h: 1, d: 70, color: if low < 0.0 { "sanddeep" } else { "sand" }, look: "sand" });
    // How high each square's ground is. A boulder stands on the ground of its neighbor toward the middle
    let high = table(16, 14, 0.0);
    for r in 0..16 { for c in 0..14 {
        let k = c;
        while k != 7 && this.square(r, k) == "x" { k += if k < 7 { 1 } else { -1 }; }
        high[r][c] = switch this.square(r, k) { "," | "%" => -1.4, "o" => -6.0, _ => 0.0 };
    } }
    if low < 0.0 { for r in 0..16 {
        let c = 0;
        while c < 14 {
            if high[r][c] < 0.0 { c += 1; continue; }
            let from = c;
            while c < 14 && high[r][c] == 0.0 { c += 1; }
            // (Ground goes on past the edge of the reef, except out at sea)
            let left = if from == 0 && low > -3.0 { -34.0 } else { at_x(from) - 0.62 };
            let right = if c == 14 && low > -3.0 { 34.0 } else { at_x(c - 1) + 0.62 };
            let up = if r == 0 && low > -3.0 { -30.0 } else { at_z(r) - 0.62 };
            let down = if r == 15 && low > -3.0 { 30.0 } else { at_z(r) + 0.62 };
            solid_block(#{ x: (left + right) / 2.0, y: low / 2.0 - 0.2, z: (up + down) / 2.0, w: right - left, h: -low + 0.4, d: down - up, round: 0.3, color: "sand", look: "sand" });
            // (Its steps are softened with stones)
            for x in [from, c - 1] { if x > 0 && x < 13 { let s = 0.7 + luck(r * 14 + x) * 0.5; solid_ball(#{ x: at_x(x) + if x == from { -0.6 } else { 0.6 }, y: -0.35, z: at_z(r) + luck(x + r * 3) * 0.5 - 0.25, w: s, h: 0.8, d: s * 1.1, turn: r * 40, color: "rock", look: "rock" }); } }
        }
    } }
    for r in 0..16 { for c in 0..14 {
        let s = this.square(r, c);
        let n = r * 14 + c + this.reef * 31;
        let x = at_x(c);
        let z = at_z(r);
        let y = high[r][c];
        let a = luck(n);
        let b = luck(n + 400);
        if is_cold(s) { solid_ball(#{ x: x, y: 0.0, z: z, w: 1.75, h: 0.13, d: 1.6, color: "sandcold", look: "sand" }); }
        if s != "O" && s != "x" && !l.vents.is_empty() && this.is_warm(r, c) { solid_ball(#{ x: x, y: 0.0, z: z, w: 1.7, h: 0.12, d: 1.6, color: "sandwarm", look: "sand" }); }
        if base_of(s) == "rock" {
            let color = if is_deep(s) { "rockdeep" } else if is_cold(s) { "rockcold" } else if this.is_warm(r, c) { "rockwarm" } else { "rock" };
            // (Flat slabs that lie over each other, with stones along their edges)
            solid_ball(#{ x: x, y: floor_of(s) - 0.29, z: z, w: 1.5 + a * 0.3, h: 0.6, d: 1.34 + b * 0.3, turn: a * 180.0, color: mix(color, "#ffffff", b * 0.12), look: "rock" });
            for k in 0..2 { let way = (a + k * 0.43) * 6.28; let w = 0.34 + luck(n + k + 50) * 0.3; solid_ball(#{ x: x + sin(way) * 0.68, y: y + 0.04, z: z + cos(way) * 0.62, w: w, h: w * 0.62, d: w * 0.85, turn: way * 90.0, color: color, look: "rock" }); }
        } else if s == "O" {
            solid_can(#{ x: x, y: 0.45, z: z, w: 1.35, h: 1.1, top: 0.45, round: 0.1, color: "rockwarm", look: "rock" });
            solid_can(#{ x: x, y: 0.99, z: z, w: 0.4, h: 0.06, color: "#ff8a3c", look: "glow" });
            for k in 0..3 { solid_ball(#{ x: x + sin(k * 2.1) * 0.65, y: 0.1, z: z + cos(k * 2.1) * 0.6, w: 0.6, h: 0.6, d: 0.5, color: "rockwarm", look: "rock" }); }
        } else if s == "x" && l.look != "open" {
            solid_ball(#{ x: x + a * 0.3, y: y + 0.3, z: z, w: 1.5 + a * 0.5, h: 1.3 + b * 1.2, d: 1.5, turn: b * 180.0, color: if y < 0.0 { "rockdeep" } else { "rock" }, look: "rock" });
        } else if s == "w" {
            for k in 0..2 { solid_block(#{ x: x, y: 0.17, z: z + k * 0.5 - 0.25, w: 1.02, h: 0.24, d: 0.46, round: 0.03, color: mix("wood", "wood2", luck((r * 2 + k) * 3 + (c + r * 2 + k * 3) / 4 * 7)), look: "wood" }); }
        } else if base_of(s) == "sand" && a > 0.86 {
            if b > 0.6 && !is_deep(s) { solid_star(#{ x: x + 0.3, y: y + 0.05, z: z + 0.3, w: 0.34, h: 0.34, d: 0.1, tilt: 90, turn: a * 300.0, color: "#ff9a5c" }); }
            else { for k in 0..3 { solid_ball(#{ x: x + 0.35 - k * 0.14, y: y, z: z + 0.3 + (k % 2) * 0.12, w: 0.2 + k * 0.05, h: 0.16, d: 0.2, color: "rock" }); } }
        }
        // Low tufts that only look nice
        if base_of(s) == "sand" && a < 0.2 { for k in 0..4 { let way = k * 1.6 + b * 6.0; solid_stalk(#{ x: x + 0.3 + sin(way) * 0.06, y: y, z: z - 0.28 + cos(way) * 0.06, w: 0.08, d: 0.035, h: 0.2 + luck(n + k) * 0.17, top: 0.2, lean_x: sin(way) * 0.5, lean_z: cos(way) * 0.35, color: if is_cold(s) { "kelp" } else { mix("weed", "sand", 0.35) } }); } }
        if s == "c" && a > 0.8 { for k in 0..3 { solid_can(#{ x: x - 0.32 + k * 0.13, y: 0.16 + k * 0.05, z: z - 0.33, w: 0.15, h: 0.36 + k * 0.12, top: 0.1, roll: (k - 1) * 16, color: fade("#dff6ff", 0.75), look: "jelly" }); } }
    } }
    if l.look == "wreck" { this.make_ship(); }
    // Beyond the reef: more stones, fewer the farther off
    if l.look != "open" { for i in 0..44 {
        let way = luck(i + 900) * 6.28;
        let far = 9.8 + luck(i + 700) * 9.0;
        let s = 1.2 + luck(i + 800) * 2.0;
        solid_ball(#{ x: sin(way) * far, y: low * (if sin(way) > 0.0 { 1.0 } else { 0.0 }), z: cos(way) * far * 1.1, w: s, h: s * 0.9, d: s, turn: i * 50, color: "rock", look: "rock" });
    } }
    end_model();
}
// What's left of a ship, around its deck
fn make_ship() {
    let r0 = 20; let r1 = -1; let c0 = 20; let c1 = -1;
    for r in 0..16 { for c in 0..14 { if this.square(r, c) == "w" { r0 = min(r0, r); r1 = max(r1, r); c0 = min(c0, c); c1 = max(c1, c); } } }
    if r1 < 0 { return; }
    for c in c0 + 1..c1 { if (c - c0) % 2 == 1 { for side in [-1, 1] {
        let z = if side < 0 { at_z(r0) - 0.62 } else { at_z(r1) + 0.62 };
        solid_stalk(#{ x: at_x(c), y: 0.0, z: z, w: 0.2, h: 0.85 + luck(c + side + 3) * (if side < 0 { 0.9 } else { 0.1 }), top: 0.6, lean_z: side * 0.25, color: "wood2" });
    } } }
    for side in [-1, 1] { let z = if side < 0 { at_z(r0) - 0.6 } else { at_z(r1) + 0.6 }; solid_block(#{ x: (at_x(c0) + at_x(c1)) / 2.0, y: 0.32, z: z, w: c1 - c0 - 0.7, h: 0.3, d: 0.16, round: 0.03, color: "wood2", look: "wood" }); }
    // (Its mast fell over the bow)
    solid_can(#{ x: at_x(c1) + 0.9, y: 0.75, z: at_z(r0) + 0.1, w: 0.26, h: 3.6, d: 0.26, top: 0.7, roll: 66, turn: 20, round: 0.05, color: "wood", look: "wood" });
    solid_can(#{ x: at_x(c1) + 1.7, y: 1.0, z: at_z(r0) - 0.2, w: 0.14, h: 1.7, d: 0.14, tilt: 62, round: 0.04, color: "wood", look: "wood" });
    solid_ball(#{ x: at_x(c0) - 0.9, y: 0.25, z: at_z(r1) + 0.2, w: 0.75, h: 0.75, d: 0.75, color: "#6d7a86", look: "rock" });
}

/* ---- Plants ---- */

// Each kind comes in three shapes
fn make_plants(kind, n) {
    if !model(kind + n) { return; }
    let turn = n * 47;
    switch kind {
        "weed" => { for i in 0..9 { let a = i * 2.4 + n; let far = 0.05 + 0.032 * i; solid_stalk(#{ x: sin(a) * far, z: cos(a) * far, w: 0.15, d: 0.05, h: 0.75 + luck(i + n * 9) * 0.6, top: 0.3, flow: 0.8, turn: i * 61, lean_x: sin(a) * 0.2, lean_z: cos(a) * 0.15, color: if i % 3 == 0 { mix("weed", "#c8f060", 0.4) } else { "weed" } }); } }
        "twig" => {
            for i in 0..5 { let a = i * 72 + turn; let r = a / 57.3; let h = 0.52 + luck(i + n * 7) * 0.25; let lean = 26.0 + luck(i + n) * 14.0;
                solid_stalk(#{ x: sin(r) * 0.08, z: cos(r) * 0.08, w: 0.19, h: h, top: 0.75, turn: a, tilt: lean, color: "twig" });
                for k in 0..2 { let up = h * (0.45 + k * 0.25); let out = sin(lean / 57.3) * up + 0.08; solid_stalk(#{ x: sin(r) * out, y: cos(lean / 57.3) * up, z: cos(r) * out, w: 0.13, h: 0.34, top: 0.85, turn: a + (k * 2 - 1) * 70, tilt: 34, color: mix("twig", "#ffd0a8", 0.25 + k * 0.2) }); } }
            solid_stalk(#{ w: 0.2, h: 0.8, top: 0.8, color: "twig" });
        }
        "cup" => { for i in 0..4 { let a = i * 1.7 + n; let far = if i == 0 { 0.0 } else { 0.3 }; let h = [0.72, 0.5, 0.42, 0.34][i]; let w = [0.46, 0.34, 0.3, 0.25][i];
            solid_can(#{ x: sin(a) * far, y: h / 2.0, z: cos(a) * far, w: w * 0.72, h: h, top: 1.5, round: 0.05, roll: sin(a) * far * -30.0, tilt: cos(a) * far * 30.0, color: "cup" });
            solid_can(#{ x: sin(a) * far * 1.3, y: h - 0.005, z: cos(a) * far * 1.3, w: w * 0.78, h: 0.06, round: 0.02, color: mix("cup", "#2a1040", 0.6) }); } }
        "fan" => {
            for i in 0..9 { let lean = (i - 4) * 17.0; let h = 0.95 - abs(i - 4) * 0.07; solid_stalk(#{ y: 0.06, w: 0.075, h: h, top: 0.5, roll: lean, turn: 12 + n * 8, color: "fan" }); }
            for k in 1..4 { for i in 0..8 { let a = (i - 3.5) * 17.0 / 57.3; let far = k * 0.24; solid_block(#{ x: sin(a) * far, y: 0.06 + cos(a) * far, w: 0.29 * far + 0.03, h: 0.035, d: 0.035, turn: 0, roll: a * 57.3, color: mix("fan", "#ffffff", 0.25) }); } }
            solid_can(#{ y: 0.05, w: 0.24, h: 0.14, top: 0.6, round: 0.03, color: "fan" });
        }
        "bloom" => {
            solid_can(#{ y: 0.14, w: 0.5, h: 0.32, top: 1.25, round: 0.09, color: "bloombase" });
            for i in 0..24 { let a = i * 2.4 + n; let far = sqrt(i / 24.0); solid_stalk(#{ x: sin(a) * far * 0.29, y: 0.24, z: cos(a) * far * 0.29, w: 0.085, h: 0.52 - far * 0.13, top: 1.55, lean_x: sin(a) * far * 0.75, lean_z: cos(a) * far * 0.75, color: if i % 4 == 0 { "#ffe0f2" } else { "bloom" } }); }
        }
        "lamp" => { for i in 0..5 { let a = i * 1.257 + n; let h = 0.65 + luck(i + n * 5) * 0.45; let bend = 0.35; let out = if i == 0 { 0.0 } else { 0.16 };
            solid_stalk(#{ x: sin(a) * out, z: cos(a) * out, w: 0.075, h: h, top: 0.6, lean_x: sin(a) * bend, lean_z: cos(a) * bend, color: "#4fae6a" });
            solid_ball(#{ x: sin(a) * (out + bend * h), y: h + 0.04, z: cos(a) * (out + bend * h), w: 0.21, h: 0.25, color: "lampglow", look: "glow" }); } }
        "kelp" => { for i in 0..6 { let a = i * 1.05 + n; let out = if i == 0 { 0.0 } else { 0.2 }; solid_stalk(#{ x: sin(a) * out, z: cos(a) * out, w: 0.27, d: 0.06, h: 1.0 + luck(i + n * 3) * 0.6, top: 0.35, flow: 0.35, turn: i * 40 - 60, lean_x: sin(a) * 0.1, lean_z: cos(a) * 0.08, color: if i % 2 == 0 { "kelp" } else { mix("kelp", "#ffffff", 0.45) } }); } }
        "button" => { for i in 0..8 { let a = i * 2.4 + n; let far = 0.12 * sqrt(i * 1.0); let w = 0.26 + luck(i + n * 11) * 0.1; let h = 0.24 - far * 0.35 + luck(i + n) * 0.1;
            solid_can(#{ x: sin(a) * far, y: h / 2.0, z: cos(a) * far, w: w, h: h, top: 1.15, round: 0.05, color: "button" });
            solid_ball(#{ x: sin(a) * far, y: h, z: cos(a) * far, w: w * 0.62, h: 0.08, d: w * 0.62, color: "#8fe05a", look: "glow" }); } }
        "tube" => { for i in 0..7 { let a = i * 2.4 + n; let far = 0.115 * sqrt(i * 1.0); let h = 0.95 - far * 1.4 + luck(i + n * 13) * 0.25; let lx = sin(a) * far * 0.5; let lz = cos(a) * far * 0.5;
            solid_stalk(#{ x: sin(a) * far, z: cos(a) * far, w: 0.15, h: h, top: 1.0, lean_x: lx, lean_z: lz, color: "tubebase" });
            for k in 0..3 { let b = k * 2.1 + i; solid_stalk(#{ x: sin(a) * far + lx * h, y: h - 0.05, z: cos(a) * far + lz * h, w: 0.1, h: 0.3, top: 0.45, lean_x: sin(b) * 0.55, lean_z: cos(b) * 0.55, color: "tube" }); } } }
        _ => { for i in 0..11 { let a = i * 2.4 + n; let far = 0.135 * sqrt(i * 1.0); solid_ball(#{ x: sin(a) * far, y: 0.0 + luck(i) * 0.05, z: cos(a) * far, w: 0.3, h: 0.2, d: 0.28, color: if i % 3 == 0 { mix("raft", "#ffe66a", 0.5) } else { "raft" } }); }
            for i in 0..6 { let a = i * 1.05; solid_stalk(#{ x: sin(a) * 0.25, y: 0.0, z: cos(a) * 0.25, w: 0.1, d: 0.04, h: 0.9, top: 0.2, tilt: 180, flow: 0.8, color: "#7f9c2e" }); }
            for i in 0..4 { let a = i * 1.6 + 0.4; solid_stalk(#{ x: sin(a) * 0.3, y: 0.05, z: cos(a) * 0.3, w: 0.12, d: 0.05, h: 0.4, top: 0.3, lean_x: sin(a) * 0.5, lean_z: cos(a) * 0.5, color: "weed" }); } }
    }
    end_model();
}
fn sways(kind) { switch kind { "weed" | "kelp" => 0.16, "bloom" | "fan" => 0.1, "lamp" => 0.12, "raft" => 0.02, "tube" => 0.03, _ => 0.0 } }
fn grown(age) { 0.92 + 0.38 * min(age / 28800.0, 1.0) }
fn draw_plants() {
    for p in this.plants {
        let n = p.id % 3;
        make_plants(p.kind, n);
        let bob = if p.kind == "raft" { wave(0.8, p.id) * 0.04 } else { 0.0 };
        solid_model(p.kind + n, #{ x: at_x(p.c), y: floor_of(this.square(p.r, p.c)) + bob, z: at_z(p.r), turn: if p.kind == "fan" { 0 } else { p.id * 67 % 360 }, tilt: if p.up >= 1.0 { (1.0 - p.well) * 16.0 } else { 0.0 }, size: (0.15 + 0.85 * p.up * (2.0 - p.up)) * grown(p.age) * (0.86 + 0.14 * p.well), sway: sways(p.kind) });
    }
}

/* ---- Creatures ---- */

fn arms(f, count, long, thick, low, color, speed) {
    for k in 0..count { let a = 6.2832 * k / count + 0.35; let s = wave(speed, k * 1.3 + f.nth); solid_stalk(#{ x: f.x + sin(a) * low, y: f.y + 0.08, z: f.z + cos(a) * low, w: thick, h: long, top: 0.25, turn: a * 57.3, tilt: 74.0 + s * 9.0, lean_z: -0.35 + s * 0.12, lean_x: s * 0.2, color: color, look: "jelly" }); }
}
fn paddles(f, out, y, w, d, color, speed) {
    let r = f.turn / 57.3;
    for side in [-1, 1] { solid_ball(#{ x: f.x + cos(r) * out * side, y: y, z: f.z - sin(r) * out * side + 0.05, w: w, h: w * 0.16, d: d, turn: f.turn, roll: side * (18.0 + 26.0 * wave(speed, 0)), color: color, look: "jelly" }); }
}
fn draw_folk() {
    let grumps = [];
    for f in this.folk { if f.kind == "grump" && f.state == "home" { grumps.push([f.x, f.z, 1.15]); } }
    for i in 0..this.folk.len() {
        let f = this.folk[i];
        if distance(0, 0, f.x, f.z) > 12.9 && !f.shows { continue; }
        let id = f.kind + f.nth;
        let ghost = f.state != "home";
        let mood = if f.sad > 0.0 { "worried" } else if ghost { "surprised" } else { "happy" };
        let hue = hue_of(ghost, if f.kind == "turtle" { "dapple" } else { f.kind });
        switch f.kind {
            "dart" => school(id, #{ x: f.x, y: f.y, z: f.z, count: if ghost { 4 } else { 13 }, wide: if ghost { 0.45 } else { 1.05 }, high: 0.6, size: 0.33, pace: 0.85, color: hue, mark: "dartmark", pattern: "half", shy: grumps }),
            "pip" => school(id, #{ x: f.x, y: f.y, z: f.z, count: if ghost { 2 } else { 4 }, wide: 0.42, high: 0.3, size: 0.46, h: 0.58, w: 0.38, pace: 0.5, color: hue, mark: "#ffffff", pattern: "stripes" }),
            "spark" => school(id, #{ x: f.x, y: f.y, z: f.z, count: if ghost { 5 } else { 16 }, wide: 0.6, high: 0.9, size: 0.2, pace: 0.9, color: hue, mark: "#fff0a0", pattern: "line", look: "glow" }),
            "skip" => school(id, #{ x: f.x, y: f.y + 0.1, z: f.z, count: if ghost { 3 } else { 8 }, wide: 1.9, high: 1.5, size: 0.52, h: 0.34, w: 0.2, pace: 2.0, color: hue, mark: "#ffffff", pattern: "line" }),
            "nib" => solid_goo(#{ name: id, x: f.x, y: f.y, z: f.z, size: 0.62, h: 0.5, color: hue, mood: mood, turn: f.turn, wears: #{ shell: "#ff9d5c", antennae: "" } }),
            "dab" => {
                solid_goo(#{ name: id, x: f.x, y: f.y + wave(2.2, i) * 0.07, z: f.z, w: 0.44, h: 0.52, color: hue, mood: mood, turn: f.turn, foot: 0.3, marks: "stripes", mark: "#ffffff", wears: #{ antennae: "#ffffff" } });
                for k in 0..4 { solid_stalk(#{ x: f.x + (k - 1.5) * 0.11, y: f.y + 0.1 + wave(2.2, i) * 0.07, z: f.z + 0.05, w: 0.04, h: 0.26, top: 0.4, tilt: 160 + wave(5.0, k) * 16.0, color: hue }); }
            },
            "curl" => {
                let y = f.y + wave(1.1, i) * 0.08;
                solid_goo(#{ name: id, x: f.x, y: y + 0.18, z: f.z, w: 0.42, h: 0.56, color: hue, mood: mood, turn: f.turn, foot: 0.2, marks: "belly", mark: "#ffe9b8", wears: #{ spikes: "#ffd84a" } });
                for k in 0..11 { let a = k * 0.52; let far = 0.17 - k * 0.012; solid_ball(#{ x: f.x + 0.14 - cos(a) * far, y: y + 0.08 - sin(a) * far - 0.02, z: f.z, size: 0.19 - k * 0.012, color: hue }); }
            },
            "turtle" => {
                paddles(f, 0.72, f.y + 0.34, 0.72, 0.36, "#8fd08a", 1.3); paddles(f, 0.5, f.y + 0.1, 0.4, 0.26, "#8fd08a", 1.1);
                solid_goo(#{ name: id, x: f.x, y: f.y, z: f.z, w: 1.15, h: 0.98, color: hue, mood: if ghost { "sleepy" } else { mood }, turn: f.turn, foot: 0.2, marks: "freckles", mark: "#d6f0a0", wears: #{ shell: "#a8743c", glasses: "" } });
            },
            "moon" => {
                let y = f.y + wave(0.9, i) * 0.14;
                for k in 0..8 { let a = k * 0.785; solid_stalk(#{ x: f.x + sin(a) * 0.2, y: y + 0.16, z: f.z + cos(a) * 0.2, w: 0.07, h: 0.75 + (k % 3) * 0.16, top: 0.3, tilt: 180, flow: 1.2, lean_x: wave(0.9, k * 0.6) * 0.2, color: mix(hue, "#ffffff", 0.35), look: "jelly" }); }
                solid_goo(#{ name: id, x: f.x, y: y, z: f.z, w: 0.82, h: 0.64, color: hue, mood: if ghost { mood } else { "sleepy" }, clear: 1.0, glow: 0.4, marks: "spots", mark: "#ffffff", turn: f.turn });
            },
            "ray" => {
                let flap = wave(1.4, 0);
                for side in [-1, 1] { solid_ball(#{ x: f.x + side * 0.72, y: f.y + 0.2 + flap * 0.1, z: f.z, w: 1.25, h: 0.13, d: 0.85, roll: side * (6.0 + flap * -17.0), color: hue, look: "jelly" }); }
                solid_stalk(#{ x: f.x, y: f.y + 0.2, z: f.z - 0.35, w: 0.1, h: 1.3, top: 0.2, tilt: -86, lean_x: wave(1.0, 1) * 0.2, color: hue });
                solid_goo(#{ name: id, x: f.x, y: f.y, z: f.z, w: 0.95, h: 0.5, color: hue, mood: mood, turn: f.turn * 0.5, foot: 0, marks: "spots", mark: "#d5e6ff" });
            },
            "puff" => solid_goo(#{ name: id, x: f.x, y: f.y - 0.2 + wave(1.0, i * 2) * 0.08, z: f.z, size: 0.62, color: hue, mood: mood, turn: f.turn, foot: 0, wears: #{ scarf: "#ff6f8a", puff_tail: "" } }),
            "grump" => solid_goo(#{ name: id, x: f.x, y: f.y - 0.1 + wave(1.3, 2) * 0.05, z: f.z, w: 0.98, h: 0.86, color: hue, mood: if ghost { mood } else { "angry" }, turn: f.turn, foot: 0, marks: "stripes", mark: "#b8a2f0", wears: #{ spikes: "#ffb03d", fish_tail: "#5b43a0" } }),
            "flip" => {
                paddles(f, 0.55, f.y + 0.3, 0.55, 0.3, "#6d8298", 1.7);
                solid_goo(#{ name: id, x: f.x, y: f.y, z: f.z, w: 0.98, h: 0.92, color: hue, mood: if ghost { mood } else { "joy" }, turn: f.turn, roll: wave(0.7, 0) * 14.0, foot: 0, marks: "belly", mark: "#eef6ff", wears: #{ moustache: "#46536a", fish_tail: "#6d8298", beanie: "#ff7a5c" } });
            },
            "crab" => {
                for side in [-1, 1] {
                    for k in 0..3 { solid_stalk(#{ x: f.x + side * 0.25, y: f.y + 0.2, z: f.z + (k - 1) * 0.14, w: 0.07, h: 0.4, top: 0.4, roll: side * (104 + k * 6 + wave(5.0, k * 2 + side) * 7.0), color: hue }); }
                    solid_stalk(#{ x: f.x + side * 0.28, y: f.y + 0.22, z: f.z + 0.12, w: 0.09, h: 0.34, top: 0.8, roll: side * 50, tilt: 20, color: hue });
                    let snap = abs(wave(1.6, side)) * 16.0;
                    solid_ball(#{ x: f.x + side * 0.58, y: f.y + 0.52, z: f.z + 0.2, w: 0.25, h: 0.32, d: 0.17, roll: side * (8.0 - snap), color: hue, look: "jelly" });
                    solid_ball(#{ x: f.x + side * 0.43, y: f.y + 0.53, z: f.z + 0.21, w: 0.12, h: 0.24, d: 0.12, roll: side * (snap - 20.0), color: hue, look: "jelly" });
                }
                solid_goo(#{ name: id, x: f.x, y: f.y + 0.08, z: f.z, w: 0.66, h: 0.44, color: hue, mood: mood, turn: f.turn * 0.3, foot: 0.3, marks: "freckles", mark: "#ffd0b0" });
            },
            "inky" => {
                arms(f, 8, 0.95, 0.24, 0.3, hue, 1.1);
                solid_goo(#{ name: id, x: f.x, y: f.y + 0.12, z: f.z, w: 1.05, h: 1.25, color: hue, mood: mood, turn: f.turn * 0.5, marks: "spots", mark: "#ffb3ec", wears: #{ flowers: "", glasses: "" } });
            },
            "smolder" => {
                paddles(f, 0.6, f.y + 0.3, 0.42, 0.26, "#a83238", 1.0);
                solid_goo(#{ name: id, x: f.x, y: f.y, z: f.z, w: 1.25, h: 1.2, color: hue, mood: if ghost { "angry" } else { mood }, turn: f.turn * 0.6, marks: "belly", mark: "#ffd27a", glow: 0.35, wears: #{ horns: "#ffe2a8", spikes: "#ffb03d", lizard_tail: "#e2503a" } });
            },
            _ => {
                let y = f.y + wave(0.5, 0) * 0.15;
                for side in [-1, 1] { solid_ball(#{ x: f.x + side * 2.0, y: y + 0.75, z: f.z - 0.1, w: 1.7, h: 0.24, d: 0.85, roll: side * (20.0 + wave(0.6, 0) * -16.0), turn: side * -14, color: hue, look: "jelly" }); }
                for side in [-1, 1] { solid_ball(#{ x: f.x + side * 0.62, y: y + 1.5 + wave(0.6, 1) * 0.3, z: f.z - 3.1, w: 1.5, h: 0.2, d: 0.8, turn: side * 26, roll: side * 14, color: hue, look: "jelly" }); }
                solid_ball(#{ x: f.x, y: y + 1.25, z: f.z - 1.8, w: 1.5, h: 1.25, d: 3.0, tilt: 8, color: hue, look: "jelly" });
                solid_goo(#{ name: id, x: f.x, y: y, z: f.z, w: 3.5, h: 2.5, color: hue, mood: if ghost { "surprised" } else { "happy" }, turn: f.turn * 0.25, foot: 0, clear: 0.25, marks: "belly", mark: "#dceaff", loose: 0.4 });
            }
        }
    }
}
fn hue_of(ghost, name) { if ghost { mix(name, "#b9d3e4", 0.42) } else { name } }

// What moves in the water: streaks in a current, bubbles over a vent
fn draw_water() {
    let l = this.l;
    let turn = atan(l.flow[0], l.flow[1]) * 57.3;
    for s in l.streaks {
        let r = s[0]; let c = s[1]; let n = r * 5 + c;
        let part = (this.time * 0.34 + luck(n * 5)) % 1.0;
        let size = sin(part * 3.14159);
        solid_ball(#{ x: at_x(c) + (part - 0.5) * 2.6 * l.flow[0] + luck(n) * 0.8 - 0.4, y: 0.35 + luck(n + 60) * 0.7, z: at_z(r) + (part - 0.5) * 2.6 * l.flow[1], w: 0.05 * size, h: 0.03, d: 0.95 * size, turn: turn, color: fade("#e8fbff", 0.5), look: "glow" });
    }
    for v in l.vents { for k in 0..5 {
        let part = (this.time * 0.26 + k * 0.2 + v[0] * 0.13) % 1.0;
        solid_ball(#{ x: at_x(v[1]) + sin(part * 9.0 + k) * 0.16, y: 1.0 + part * 3.0, z: at_z(v[0]), size: 0.09 + part * 0.13, color: fade("#eafcff", 0.45), look: "jelly" });
    } }
}

/* ---- Little pictures ---- */

fn fish_icon(x, y, s, color, mark, pattern) {
    picture("wedge", x + s * 0.04, y + s * 0.3, s * 0.34, s * 0.4, color, 90);
    oval(x + s * 0.24, y + s * 0.25, s * 0.7, s * 0.5, color);
    if pattern == "stripes" { for k in 0..2 { plain_rect(x + s * (0.42 + k * 0.17), y + s * 0.28, s * 0.07, s * 0.44, mark); } } else if pattern == "line" { plain_rect(x + s * 0.3, y + s * 0.47, s * 0.42, s * 0.07, mark); } else { plain_oval(x + s * 0.27, y + s * 0.31, s * 0.32, s * 0.38, mark); }
    plain_oval(x + s * 0.7, y + s * 0.36, s * 0.15, s * 0.15, "light"); plain_oval(x + s * 0.75, y + s * 0.39, s * 0.08, s * 0.08, "ink");
}
fn face(x, y, s, w, h, color, more) { let map = #{ x: x + s * (0.5 - w / 2.0), y: y + s * (0.98 - h), w: s * w, h: s * h, color: color, loose: 0.3 }; map += more; goo(map); }
fn icon(kind, x, y, s) {
    switch kind {
        "weed" => for i in 0..4 { let a = x + s * (0.2 + i * 0.2); tube([[a, y + s * 0.96], [a + s * 0.05, y + s * 0.65], [a - s * 0.04, y + s * 0.4], [a + s * 0.03, y + s * (0.08 + (i % 2) * 0.13)]], s * 0.09, "weed"); },
        "twig" => { tube([[x + s * 0.5, y + s * 0.95], [x + s * 0.5, y + s * 0.12]], s * 0.14, "twig"); for i in 0..2 { let m = i * 2 - 1; tube([[x + s * 0.5, y + s * 0.72], [x + s * (0.5 + m * 0.3), y + s * 0.46], [x + s * (0.5 + m * 0.33), y + s * 0.2]], s * 0.12, "twig"); } }
        "cup" => { rect(x + s * 0.12, y + s * 0.36, s * 0.32, s * 0.58, s * 0.1, "cup"); rect(x + s * 0.4, y + s * 0.12, s * 0.46, s * 0.82, s * 0.14, "cup"); plain_oval(x + s * 0.46, y + s * 0.16, s * 0.34, s * 0.16, mix("cup", "#2a1040", 0.65)); plain_oval(x + s * 0.17, y + s * 0.4, s * 0.21, s * 0.1, mix("cup", "#2a1040", 0.65)); }
        "fan" => { for i in 0..5 { let a = (i - 2) * 0.42; tube([[x + s * 0.5, y + s * 0.92], [x + s * (0.5 + sin(a) * 0.72 * 0.62), y + s * (0.92 - cos(a) * 0.8)]], s * 0.055, "fan"); } for k in 1..4 { ring(x + s * (0.5 - k * 0.15), y + s * (0.9 - k * 0.265), s * k * 0.3, s * k * 0.28, s * 0.03, "fan"); } }
        "bloom" => { for i in 0..5 { let a = (i - 2) * 0.5; let tx = x + s * (0.5 + sin(a) * 0.4); let ty = y + s * (0.62 - cos(a) * 0.44); tube([[x + s * (0.5 + (i - 2) * 0.07), y + s * 0.68], [tx, ty]], s * 0.09, "bloom"); oval(tx - s * 0.08, ty - s * 0.08, s * 0.16, s * 0.16, "#ffe0f2"); } rect(x + s * 0.24, y + s * 0.62, s * 0.52, s * 0.33, s * 0.12, "bloombase"); }
        "lamp" => { for i in 0..3 { let tx = x + s * (0.2 + i * 0.3); let ty = y + s * [0.34, 0.14, 0.42][i]; tube([[x + s * 0.5, y + s * 0.95], [tx, ty + s * 0.1]], s * 0.05, "#4fae6a"); glow(tx - s * 0.2, ty - s * 0.2, s * 0.4, s * 0.4, 0.02, fade("lampglow", 0.45)); oval(tx - s * 0.1, ty - s * 0.1, s * 0.2, s * 0.22, "lampglow"); } }
        "kelp" => for i in 0..3 { sign("leaf", x + s * (0.02 + i * 0.27), y + s * (0.05 + (i % 2) * 0.12), s * 0.42, s * 0.84, if i == 1 { mix("kelp", "#ffffff", 0.4) } else { "kelp" }, -45); },
        "button" => for i in 0..4 { let bx = x + s * [0.08, 0.5, 0.12, 0.52][i]; let by = y + s * [0.12, 0.06, 0.52, 0.5][i]; oval(bx, by, s * 0.42, s * 0.42, "button"); plain_oval(bx + s * 0.11, by + s * 0.11, s * 0.2, s * 0.2, "#8fe05a"); },
        "tube" => for i in 0..3 { let bx = x + s * (0.12 + i * 0.27); let by = y + s * [0.34, 0.2, 0.42][i]; oval(bx - s * 0.04, by - s * 0.16, s * 0.3, s * 0.32, "tube"); rect(bx + s * 0.02, by, s * 0.18, y + s * 0.96 - by, s * 0.05, "tubebase"); },
        "raft" => { for i in 0..3 { let bx = x + s * (0.25 + i * 0.25); tube([[bx, y + s * 0.5], [bx + s * 0.05, y + s * 0.72], [bx - s * 0.03, y + s * 0.94]], s * 0.06, "#7f9c2e"); } for i in 0..5 { oval(x + s * (0.04 + i * 0.16), y + s * (0.3 - (i % 2) * 0.12), s * 0.29, s * 0.29, if i % 2 == 0 { "raft" } else { mix("raft", "#ffe66a", 0.5) }); } }
        "dart" => { fish_icon(x + s * 0.32, y, s * 0.62, "dart", "dartmark", "half"); fish_icon(x, y + s * 0.38, s * 0.62, "dart", "dartmark", "half"); }
        "pip" => fish_icon(x, y, s, "pip", "light", "stripes"),
        "spark" => { for i in 0..3 { let fx = x + s * [0.4, 0.02, 0.42][i]; let fy = y + s * [0.0, 0.26, 0.5][i]; glow(fx - s * 0.02, fy, s * 0.54, s * 0.5, 0.02, fade("spark", 0.4)); fish_icon(fx, fy, s * 0.5, "spark", "#fff0a0", "line"); } }
        "skip" => { tube([[x + s * 0.05, y + s * 0.9], [x + s * 0.4, y + s * 0.8], [x + s * 0.7, y + s * 0.9], [x + s * 0.95, y + s * 0.82]], s * 0.05, "#d8f2ff"); sign("leaf", x + s * 0.3, y + s * 0.0, s * 0.4, s * 0.5, "#d8f2ff", -60); fish_icon(x + s * 0.02, y + s * 0.08, s * 0.92, "skip", "light", "line"); }
        "nib" => { oval(x + s * 0.02, y + s * 0.1, s * 0.62, s * 0.62, "#ff9d5c"); ring(x + s * 0.15, y + s * 0.23, s * 0.34, s * 0.34, s * 0.05, "#d8703a"); face(x + s * 0.12, y, s, 0.72, 0.6, "nib", #{}); }
        "dab" => { for m in [-1, 1] { tube([[x + s * (0.5 + m * 0.12), y + s * 0.34], [x + s * (0.5 + m * 0.3), y + s * 0.06]], s * 0.04, "dab"); } face(x, y, s, 0.66, 0.72, "dab", #{}); for k in 0..2 { plain_rect(x + s * 0.24, y + s * (0.78 + k * 0.1), s * 0.52, s * 0.045, "light"); } }
        "curl" => { ring(x + s * 0.34, y + s * 0.6, s * 0.36, s * 0.36, s * 0.1, "curl"); sign("crown", x + s * 0.3, y + s * 0.0, s * 0.4, s * 0.24, "gold"); face(x, y - s * 0.22, s, 0.62, 0.62, "curl", #{ foot: 0.2 }); }
        "turtle" => { oval(x + s * 0.02, y + s * 0.08, s * 0.96, s * 0.8, "#a8743c"); for k in 0..3 { oval(x + s * (0.12 + k * 0.27), y + s * (0.16 - (k % 2) * 0.05), s * 0.22, s * 0.2, "#f3dfae"); } face(x, y, s, 0.7, 0.66, "dapple", #{ mood: "sleepy" }); }
        "moon" => { for k in 0..4 { let a = x + s * (0.26 + k * 0.16); tube([[a, y + s * 0.55], [a + s * 0.04, y + s * 0.75], [a - s * 0.03, y + s * 0.97]], s * 0.05, mix("moon", "#ffffff", 0.4)); } face(x, y - s * 0.3, s, 0.8, 0.62, "moon", #{ mood: "sleepy", foot: 0.4 }); }
        "ray" => { picture("wedge", x - s * 0.02, y + s * 0.24, s * 0.55, s * 0.4, "ray", -32); picture("wedge", x + s * 0.47, y + s * 0.24, s * 0.55, s * 0.4, "ray", 32); tube([[x + s * 0.5, y + s * 0.6], [x + s * 0.55, y + s * 0.98]], s * 0.05, "ray"); face(x, y - s * 0.18, s, 0.56, 0.5, "ray", #{ foot: 0.2 }); }
        "puff" => { face(x, y, s, 0.86, 0.86, "puff", #{ foot: 0.1 }); rect(x + s * 0.18, y + s * 0.74, s * 0.64, s * 0.12, s * 0.05, "#ff6f8a"); }
        "grump" => { picture("wedge", x + s * 0.68, y + s * 0.4, s * 0.3, s * 0.32, "#5b43a0", -90); for k in 0..3 { triangle(x + s * (0.24 + k * 0.16), y + s * (0.05 + abs(k - 1) * 0.05), s * 0.18, s * 0.2, "#ffb03d"); } face(x - s * 0.08, y - s * 0.03, s, 0.74, 0.74, "grump", #{ mood: "angry", foot: 0.2 }); }
        "flip" => { for m in [-1, 1] { oval(x + s * (0.36 + m * 0.34), y + s * 0.6, s * 0.28, s * 0.2, "#6d8298"); } face(x, y, s, 0.7, 0.84, "flip", #{}); rect(x + s * 0.26, y + s * 0.1, s * 0.48, s * 0.2, s * 0.09, "#ff7a5c"); }
        "crab" => { for m in [-1, 1] { tube([[x + s * (0.5 + m * 0.26), y + s * 0.7], [x + s * (0.5 + m * 0.4), y + s * 0.42]], s * 0.07, "crab"); oval(x + s * (0.36 + m * 0.36), y + s * 0.12, s * 0.28, s * 0.34, "crab"); plain_oval(x + s * (0.45 + m * 0.36), y + s * 0.08, s * 0.1, s * 0.18, "#0c3350"); } face(x, y, s, 0.68, 0.52, "crab", #{}); }
        "inky" => { for k in 0..5 { let a = (k - 2) * 0.2; tube([[x + s * (0.5 + a * 0.7), y + s * 0.6], [x + s * (0.5 + a), y + s * 0.82], [x + s * (0.5 + a * 1.25), y + s * 0.96]], s * 0.11, "inky"); } sign("flower", x + s * 0.6, y + s * 0.0, s * 0.3, s * 0.3, "bloom"); face(x, y - s * 0.24, s, 0.72, 0.72, "inky", #{}); }
        "smolder" => { for m in [-1, 1] { picture("wedge", x + s * (0.4 + m * 0.24), y + s * 0.02, s * 0.2, s * 0.28, "#ffe2a8", m * 18); } face(x, y, s, 0.86, 0.8, "smolder", #{}); }
        _ => { tube([[x + s * 0.86, y + s * 0.62], [x + s * 0.93, y + s * 0.4]], s * 0.12, "whale"); oval(x + s * 0.72, y + s * 0.2, s * 0.3, s * 0.18, "whale"); face(x - s * 0.07, y - s * 0.04, s, 0.86, 0.74, "whale", #{ foot: 0.2 }); plain_oval(x + s * 0.2, y + s * 0.76, s * 0.46, s * 0.14, "#dceaff"); for m in [-1, 1] { tube([[x + s * 0.43, y + s * 0.2], [x + s * (0.43 + m * 0.12), y + s * 0.05]], s * 0.045, "#d8f2ff"); } }
    }
}
fn ripples(x, y, s, color) { for k in 0..3 { let a = y + s * (0.25 + k * 0.25); tube([[x + s * 0.08, a], [x + s * 0.35, a - s * 0.09], [x + s * 0.62, a + s * 0.03], [x + s * 0.92, a - s * 0.06]], s * 0.09, color); } }
fn trouble_icon(why, x, y, s) {
    switch why {
        "sun" => sign("sun", x, y, s, s, "gold"),
        "flow" => ripples(x, y, s, "#3fa9f5"),
        "calm" => { ripples(x, y, s, "#3fa9f5"); line(x + s * 0.15, y + s * 0.9, x + s * 0.85, y + s * 0.1, s * 0.1, "bad"); }
        "huddle" => { for k in 0..3 { let a = k * 1.047; line(x + s * (0.5 - sin(a) * 0.44), y + s * (0.5 - cos(a) * 0.44), x + s * (0.5 + sin(a) * 0.44), y + s * (0.5 + cos(a) * 0.44), s * 0.1, "#4bb7ea"); } }
        "heat" => { icon("tube", x, y, s); }
        "sting" => { icon("bloom", x, y, s); line(x + s * 0.12, y + s * 0.9, x + s * 0.88, y + s * 0.1, s * 0.1, "bad"); }
        _ => icon("raft", x, y, s)
    }
}

/* ---- Drawing ---- */

fn bubble(x, y, w, h) { picture("wedge", x - 0.018, y + h / 2.0 - 0.006, 0.036, 0.03, "panel", 180); rect(x - w / 2.0, y - h / 2.0, w, h, h * 0.42, "panel"); }
fn draw_bubbles() {
    let small = if this.wide > 10.0 { 0.75 } else { 1.0 };
    let taken = [];
    for p in this.plants {
        if p.why == "" || p.up < 1.0 { continue; }
        let at = on_screen(at_x(p.c), floor_of(this.square(p.r, p.c)) + 1.15, at_z(p.r));
        if at.x < 0.0 || at.x > 1.0 || at.y < 0.24 || at.y > 1.36 { continue; }
        let s = 0.062 * small;
        taken.push([at.x, at.y, s * 1.45]);
        bubble(at.x, at.y, s * 1.45, s * 1.4); trouble_icon(p.why, at.x - s / 2.0, at.y - s / 2.0, s);
    }
    for f in this.folk {
        if !f.shows || f.lacks.is_empty() { continue; }
        let tall = switch f.kind { "turtle" | "inky" | "smolder" | "flip" => 1.4, "whale" => 2.7, "nib" | "crab" => 0.85, "dart" | "skip" => 0.65, _ => 0.8 };
        let at = on_screen(f.x, f.y + tall, f.z);
        if at.x < 0.0 || at.x > 1.0 || at.y < 0.24 || at.y > 1.36 { continue; }
        let n = f.lacks.len();
        let s = 0.066 * small;
        let each = s * 1.72;
        let w = n * each + 0.016;
        let mid = limit(at.x, w / 2.0 + 0.01, 0.99 - w / 2.0);
        // (Above one that's there already)
        let y = at.y;
        for one in taken { if abs(one[0] - mid) < (one[2] + w) / 2.0 && abs(one[1] - y) < s * 1.45 { y = one[1] - s * 1.55; } }
        taken.push([mid, y, w]);
        bubble(mid, y, w, s * 1.42);
        for k in 0..n {
            let x = mid - w / 2.0 + 0.012 + k * each;
            let one = f.lacks[k];
            if is_plant(one[0]) || this.known.contains(one[0]) { icon(one[0], x, y - s / 2.0, s); } else { text("?", x + s / 2.0, y + 0.002, s, "ink"); }
            text("+" + one[1], x + s * 1.32, y + s * 0.12, s * 0.62, "bad");
        }
    }
}
// Where the chosen plant can go: bright where it would do well, and faint where it would lack something
fn draw_goods() {
    if this.chosen == "" { return; }
    if this.goods == () { this.find_goods(); }
    let o = on_screen(0, 0, 0);
    let each = 1.0 / this.wide;
    let size = each * (0.44 + wave(2.0, 0) * 0.03);
    for g in this.goods {
        let y = floor_of(this.square(g[0], g[1]));
        let sx = o.x + at_x(g[1]) * each;
        if sx < -0.05 || sx > 1.05 { continue; }
        let at = on_screen(at_x(g[1]), y, at_z(g[0]));
        if at.y < 0.27 || at.y > 1.34 { continue; }
        if g[2] { plain_oval(at.x - size / 2.0, at.y - size * 0.385, size, size * 0.77, "#ffffff40"); ring(at.x - size / 2.0, at.y - size * 0.385, size, size * 0.77, 0.006, "#ffffffd8"); }
        else { plain_oval(at.x - size * 0.15, at.y - size * 0.115, size * 0.3, size * 0.23, "#ffffff58"); }
    }
}
fn circle_at(r, c, reach, wide, color) { let at = on_screen(at_x(c), floor_of(this.square(r, c)), at_z(r)); let w = reach * 2.0 / this.wide; ring(at.x - w / 2.0, at.y - w * 0.385, w, w * 0.77, wide, color); at }
fn draw_picked() {
    if this.pick == () { return; }
    if this.pick.folk != () {
        let f = this.folk[this.pick.folk];
        if !f.shows || f.home < 0 { return; }
        this.circle_at(f.r, f.c, setting("reach"), 0.006, "#ffffff90");
        // Lines to everybody it counts on
        let from = on_screen(f.x, f.y + 0.3, f.z);
        for need in folk_of(f.kind).needs {
            for p in this.plants { if p.kind == need[0] && p.why == "" && apart(p.r, p.c, f.r, f.c) <= setting("reach") { let at = on_screen(at_x(p.c), floor_of(this.square(p.r, p.c)) + 0.4, at_z(p.r)); line(from.x, from.y, at.x, at.y, 0.009, "#fff3a8b0"); plain_oval(at.x - 0.014, at.y - 0.014, 0.028, 0.028, "gold"); } }
            for q in this.folk { if q.kind == need[0] && q.state == "home" && apart(q.r, q.c, f.r, f.c) <= setting("reach") { let at = on_screen(q.x, q.y + 0.3, q.z); line(from.x, from.y, at.x, at.y, 0.009, "#fff3a8b0"); plain_oval(at.x - 0.014, at.y - 0.014, 0.028, 0.028, "gold"); } }
        }
        return;
    }
    for p in this.plants { if p.id == this.pick.plant { this.circle_at(p.r, p.c, setting("reach"), 0.006, "#ffffff90"); this.circle_at(p.r, p.c, 0.5, 0.009, "gold"); } }
}
fn draw_sheet() {
    if this.pick == () { return; }
    rect(0.03, 1.075, 0.94, 0.285, 0.05, "panel");
    text("×", 0.925, 1.118, 0.06, "ink");
    if this.pick.folk != () {
        let f = this.folk[this.pick.folk];
        let kind = folk_of(f.kind);
        icon(f.kind, 0.055, 1.12, 0.18);
        text_left(kind.name, 0.27, 1.118, 0.052, "ink");
        let x = 0.27;
        for need in kind.needs {
            let short = 0;
            for one in f.lacks { if one[0] == need[0] { short = one[1]; } }
            let n = need[1] + if f.kind == "dart" && short + need[1] > 2 && f.lacks.len() > 0 && this.scared(f) { 1 } else { 0 };
            rect(x, 1.152, 0.155, 0.09, 0.03, if short > 0 { "#e0566a26" } else { "#1fae7a26" });
            if is_plant(need[0]) || this.known.contains(need[0]) { icon(need[0], x + 0.008, 1.16, 0.074); } else { text("?", x + 0.045, 1.199, 0.06, "ink"); }
            text((n - short) + "/" + n, x + 0.117, 1.199, 0.036, if short > 0 { "bad" } else { "good" });
            x += 0.165;
        }
        text_box(kind.says, 0.27, 1.25, 0.67, 0.1, 0.036, "ink");
        return;
    }
    for p in this.plants { if p.id == this.pick.plant {
        let kind = plant_of(p.kind);
        icon(p.kind, 0.055, 1.12, 0.18);
        text_left(kind.name, 0.27, 1.118, 0.052, "ink");
        text_box(if p.why != "" { trouble_says(p.why) } else { kind.about }, 0.27, 1.145, 0.58, 0.105, 0.036, if p.why != "" { "bad" } else { "ink" });
        rect(0.71, 1.255, 0.25, 0.09, 0.04, "good");
        text("Lift", 0.782, 1.301, 0.044, "light"); sign("sun", 0.838, 1.275, 0.05, 0.05, "gold"); text("+" + kind.cost, 0.92, 1.301, 0.036, "light");
        let x = 0.27;
        for f in this.folk { if f.home == p.id && f.shows && x < 0.62 { icon(f.kind, x, 1.262, 0.074); x += 0.088; } }
    } }
}
fn scared(f) { for p in this.plants { if p.id == f.home { return (p.has.grump ?? 0) > 0; } } false }
fn draw_guests() {
    let n = this.folk.len();
    let s = min(0.072, 0.84 / n - 0.01);
    let w = n * (s + 0.012) + 0.03;
    rect(0.5 - w / 2.0, 0.15, w, s + 0.026, 0.04, "glass");
    for i in 0..n {
        let f = this.folk[i];
        let x = 0.5 - w / 2.0 + 0.021 + i * (s + 0.012);
        if f.state == "home" {
            let g = s * (1.0 + 0.35 * changed("guest" + i, f.state));
            icon(f.kind, x + (s - g) / 2.0, 0.163 + (s - g) / 2.0, g);
            if f.sad > 0.0 { plain_oval(x + s * 0.66, 0.158, s * 0.42, s * 0.42, "bad"); text("!", x + s * 0.87, 0.159 + s * 0.21, s * 0.4, "light"); }
        } else if this.known.contains(f.kind) { icon(f.kind, x, 0.163, s); plain_oval(x - s * 0.05, 0.163 - s * 0.05, s * 1.1, s * 1.1, "#0c3350a8"); }
        else { plain_oval(x + s * 0.06, 0.163 + s * 0.06, s * 0.88, s * 0.88, "#ffffff24"); text("?", x + s / 2.0, 0.165 + s / 2.0, s * 0.62, "#ffffffb0"); }
    }
}
fn web_icon(x, y, s) { let at = [[0.5, 0.18], [0.18, 0.76], [0.82, 0.76]]; for k in 0..3 { let a = at[k]; let b = at[(k + 1) % 3]; line(x + s * a[0], y + s * a[1], x + s * b[0], y + s * b[1], s * 0.08, "light"); } for k in 0..3 { oval(x + s * (at[k][0] - 0.16), y + s * (at[k][1] - 0.16), s * 0.32, s * 0.32, ["gold", "bloom", "raft"][k]); } }
fn draw_bar() {
    draw_map_button(#{ x: 0.03, y: 0.03, w: 0.11, h: 0.11 });
    badge("sun", "gold", "" + this.light.floor().to_int(), 0.17, 0.042, 0.23);
    badge("leaf", "raft", this.plants.len() + "/" + this.room(), 0.42, 0.042, 0.27);
    rect(0.73, 0.03, 0.11, 0.11, 0.036, "glass"); ring(0.752, 0.05, 0.05, 0.05, 0.01, "light"); line(0.796, 0.094, 0.816, 0.115, 0.013, "light");
    line(0.765, 0.075, 0.789, 0.075, 0.007, "light"); if this.far { line(0.777, 0.063, 0.777, 0.087, 0.007, "light"); }
    rect(0.86, 0.03, 0.11, 0.11, 0.036, "glass"); web_icon(0.877, 0.045, 0.076);
    this.draw_guests();
    for i in 0..this.l.plants.len() {
        let kind = this.l.plants[i];
        let on = this.chosen == kind;
        let b = this.card_box(i);
        let up = glide("card up " + kind, if on { 0.02 } else { 0.0 });
        let can = this.light >= plant_of(kind).cost && this.plants.len() < this.room();
        rect(b.x, b.y - up, b.w, b.h, 0.036, if on { "chosen" } else { "glass" });
        let s = min(b.w - 0.03, 0.115);
        icon(kind, b.x + (b.w - s) / 2.0, b.y - up + 0.013, s);
        sign("sun", b.x + b.w / 2.0 - 0.048, b.y - up + 0.137, 0.042, 0.042, "gold");
        text("" + plant_of(kind).cost, b.x + b.w / 2.0 + 0.02, b.y - up + 0.16, 0.042, if on { "ink" } else if can { "light" } else { "#ffffff80" });
    }
    if this.done && this.pick == () { draw_button(#{ x: 0.29, y: 1.27, w: 0.42, h: 0.095 }, "Next Reef"); }
}

// Who needs whom, from the plants at the bottom to whoever comes last at the top
fn tier(kind) { if is_plant(kind) { return 0; } let most = 0; for need in folk_of(kind).needs { most = max(most, tier(need[0])); } most + 1 }
fn lay_web() {
    let rows = [[], [], [], [], [], [], []];
    for k in this.l.plants { rows[0].push(k); }
    for g in this.l.guests { rows[tier(g[0])].push(g[0]); }
    let used = [];
    for row in rows { if !row.is_empty() { used.push(row); } }
    let step = min(0.92 / max(used.len() - 1, 1), 0.27);
    this.web = [];
    for i in 0..used.len() { let n = used[i].len(); let wide = min(0.8 / n, 0.24); for k in 0..n { this.web.push(#{ kind: used[i][k], x: 0.5 + (k - (n - 1) / 2.0) * wide, y: 1.2 - i * step + if n > 2 && k % 2 == 1 { -0.035 } else { 0.0 } }); } }
}
fn web_at(kind) { for n in this.web { if n.kind == kind { return n; } } () }
fn draw_web() {
    plain_rect(-2.0, -1.0, 5.0, 4.0, "#08263fd8");
    text("Who Needs Whom", 0.44, 0.085, 0.058, "light");
    rect(0.86, 0.03, 0.11, 0.11, 0.036, "glass"); text("×", 0.915, 0.083, 0.09, "light");
    let home = [];
    for f in this.folk { if f.state == "home" { home.push(f.kind); } }
    for p in this.plants { if p.why == "" { home.push(p.kind); } }
    let pick = this.web_pick;
    for n in this.web { if !is_plant(n.kind) && this.known.contains(n.kind) { for need in folk_of(n.kind).needs {
        let to = this.web_at(need[0]);
        if to == () { continue; }
        let about = pick == n.kind || pick == need[0];
        line(n.x, n.y + 0.05, to.x, to.y - 0.05, if about { 0.013 } else { 0.007 }, if about { "gold" } else if home.contains(n.kind) { "#8ff0c8c0" } else { "#ffffff60" });
    } } }
    for n in this.web {
        let known = is_plant(n.kind) || this.known.contains(n.kind);
        let there = home.contains(n.kind);
        if n.kind == pick { ring(n.x - 0.082, n.y - 0.082, 0.164, 0.164, 0.012, "gold"); }
        oval(n.x - 0.07, n.y - 0.07, 0.14, 0.14, if there { "#2f9fc8" } else { "#33506a" });
        if known { icon(n.kind, n.x - 0.046, n.y - 0.048, 0.092); if !there { plain_oval(n.x - 0.07, n.y - 0.07, 0.14, 0.14, "#08263f66"); } } else { text("?", n.x, n.y + 0.004, 0.08, "#ffffff90"); }
        if there { sign("check", n.x + 0.03, n.y + 0.025, 0.05, 0.05, "#7dffb0"); }
    }
    rect(0.05, 1.32, 0.9, 0.22, 0.05, "panel");
    if pick == "" { text_box("Tap somebody. Whoever you haven't met yet is a question mark.", 0.09, 1.34, 0.82, 0.18, 0.045, "ink"); return; }
    if !is_plant(pick) && !this.known.contains(pick) { text_box("Somebody you haven't met. Try planting something new.", 0.09, 1.34, 0.82, 0.18, 0.045, "ink"); return; }
    text_left(name_of(pick), 0.09, 1.365, 0.05, "ink");
    if is_plant(pick) { text_box(plant_of(pick).about, 0.09, 1.395, 0.82, 0.13, 0.04, "ink"); return; }
    let x = 0.09;
    for need in folk_of(pick).needs { let met = is_plant(need[0]) || this.known.contains(need[0]); if met { icon(need[0], x, 1.4, 0.064); } else { text("?", x + 0.03, 1.434, 0.05, "ink"); } let words = need[1] + " " + if met { name_of(need[0]) } else { "of somebody new" }; text_left(words, x + 0.072, 1.434, 0.032, "ink"); x += 0.095 + words.len() * 0.0165; }
    text_box(folk_of(pick).says, 0.09, 1.468, 0.82, 0.062, 0.036, "ink");
}
fn draw_map() {
    plain_rect(-2.0, -1.0, 5.0, 4.0, "#08263fe0");
    text("The Gray Ocean", 0.5, 0.11, 0.075, "light");
    let n = 0;
    for i in 1..=6 { if this.is_done(i) { n += 1; } }
    badge("sun", "gold", n + " of 6 in color", 0.27, 0.17, 0.46);
    let m = this.map_page();
    let path = [];
    for p in m.places { path.push([p[0], p[1]]); }
    for i in 0..5 { line(path[i][0], path[i][1], path[i + 1][0], path[i + 1][1], 0.016, if this.reached > i + 1 { "#8ff0c8" } else { "#ffffff30" }); }
    for i in 0..6 {
        let l = content("reefs")[i];
        let open = i < this.reached;
        let done = this.is_done(i + 1);
        let x = m.places[i][0];
        let y = m.places[i][1];
        let color = if done { sea_of(l.look).color } else { "#5f7382" };
        if this.reef == i + 1 { ring(x - 0.105, y - 0.105, 0.21, 0.21, 0.011, "gold"); }
        pool(x - 0.09, y - 0.09, 0.18, 0.18, 0.09, if open { mix(color, "#ffffff", if done { 0.3 } else { 0.15 }) } else { "#33485a" });
        if open { icon(l.plants[l.plants.len() - 1], x - 0.068, y - 0.05, 0.08); icon(l.guests[l.guests.len() - 1][0], x - 0.01, y - 0.055, 0.085); if !done { plain_oval(x - 0.09, y - 0.09, 0.18, 0.18, "#5f738270"); } } else { text("" + (i + 1), x, y + 0.003, 0.07, "#ffffff70"); }
        if done { let many = this.pearls_of(i + 1); for k in 0..3 { sign("star", x - 0.081 + k * 0.054, y + 0.046, 0.054, 0.054, if k < many { "gold" } else { "#0c2c47" }); } }
        if open { let w = l.name.len() * 0.0185 + 0.03; rect(x - w / 2.0, y + 0.106, w, 0.046, 0.022, "#0c2c47"); text(l.name, x, y + 0.13, 0.034, "light"); }
    }
    draw_button(#{ x: 0.04, y: 1.44, w: 0.43, h: 0.12 }, "Back");
    if this.reached > 6 { draw_button(#{ x: 0.53, y: 1.44, w: 0.43, h: 0.12 }, "Reef " + this.reached, "#e08a2a", true); }
}

fn draw() {
    let name = "reef " + this.reef;
    this.make_floor(name);
    this.aim();
    let look = sea_of(this.l.look);
    sea(#{ color: look.color, top: 3.0, deep: look.deep, light: limit(0.86 - (this.wide - 7.4) * 0.07 - min(this.flood, 10.0) * 0.01, 0.35, 1.0) });
    let spots = [];
    for p in this.plants { if p.well > 0.0 { spots.push([at_x(p.c), at_z(p.r), (1.15 + (grown(p.age) - 0.92) * 1.6) * p.well]); } }
    for f in this.folk { if f.joy > 0.0 { spots.push([at_x(f.c), at_z(f.r), 1.9 * f.joy]); } }
    if this.flood > 0.0 { spots.push([this.cx * 0.5, this.cz * 0.5, this.flood]); }
    color_in(spots, #{ wide: 30, gray: look.gray });
    solid_model(name, #{});
    this.draw_plants();
    if this.mode == "web" { this.draw_web(); return; }
    if this.mode == "map" { this.draw_map(); return; }
    this.draw_folk();
    this.draw_water();
    this.draw_goods();
    this.draw_picked();
    if this.keys && !this.talking() { let c = if this.chosen != "" { this.chosen } else { "gold" }; this.circle_at(this.at[0], this.at[1], 0.5, 0.012, "ink"); this.circle_at(this.at[0], this.at[1], 0.5, 0.007, if this.chosen != "" { "light" } else { "gold" }); }
    if !this.talking() { this.draw_bubbles(); }
    if this.talking() { this.draw_talk(); return; }
    if this.away != () {
        draw_card(#{ title: "The reef lived on", good: true, says: "You were away for " + how_long(this.away.gone) }, [["take", "Lovely"]]);
        icon(this.folk[0].kind, 0.18, 0.66, 0.2); sign("sun", 0.45, 0.68, 0.13, 0.13, "gold"); text_left("+" + this.away.light, 0.6, 0.75, 0.095, "ink");
        return;
    }
    if this.card == "won" { draw_card(#{ title: "In full color!", good: true, says: if this.pearls_of(this.reef) > 2 { "Not a plant too many" } else { "Three stars: " + counted(this.least(), "plant") }, stars: this.pearls_of(this.reef), goo: "hero" }, won_buttons()); return; }
    this.draw_bar();
    this.draw_sheet();
    this.draw_note(0.262);
    if this.pick == () && this.note_time <= 0.0 && !this.done {
        if this.reef == 1 && this.plants.is_empty() { hint(if this.chosen == "" { "Pick a plant" } else { "Tap a bright circle" }, 1.3); }
        else if this.reef == 1 && this.plants.len() == 1 && this.chosen == "" { hint("Drag to look around", 1.3); }
    }
}

/* ---- A demo ---- */
// A reef past those made by hand, half planted: the rest of a garden where everybody would stay is planted, and they move in

fn watch_start() {
    this.told = content("tale").keys(); this.talk = []; this.saves = #{};
    // (Now and then none can be made, and there is a reef made by hand instead, without its garden)
    for i in 0..9 { this.enter(20 + random(260)); if this.l.garden != () { break; } }
    this.light = 90.0; let all = this.l.garden;
    for i in 0..all.len() / 4 { let g = all[i]; this.add_plant(g[0], g[1], g[2], 200.0); }
    this.cx = at_x(all[0][2]); this.cz = at_z(all[0][1]); this.keep_in(); this.acts = 0;
}
fn next_press() {
    if this.card == "won" { return "next"; }
    if this.mode == "web" { return #{ act: ["spot", "close"], aim: 3.0 }; }
    for g in this.l.garden {
        if this.plant_at(g[1], g[2]) >= 0 { continue; }
        if this.chosen != g[0] { return if this.light < plant_of(g[0]).cost { () } else { ["spot", "card " + g[0]] }; }
        this.aim(); let at = on_screen(at_x(g[2]), floor_of(this.square(g[1], g[2])), at_z(g[1]));
        return #{ act: ["press", at.x, at.y], aim: 1.0, rest: 0.9 };
    }
    // Everybody has what they need now, so there's time to look round
    this.acts += 1;
    if this.done && this.acts > 5 { return "next"; }
    if this.chosen != "" { return ["spot", "card " + this.chosen]; }
    if this.pick != () { return #{ act: ["spot", "shut"], aim: 2.6 }; }
    if this.acts % 12 == 4 { return ["spot", "web"]; }
    if this.acts % 4 == 1 { this.aim(); for f in this.folk { if f.state == "home" && luck(this.acts + f.kind.len()) > 0.4 { let s = on_screen(f.x, f.y + 0.3, f.z); if s.x > 0.1 && s.x < 0.9 && s.y > 0.25 && s.y < 1.2 { return ["press", s.x, s.y]; } } } }
    ["wait", 1.5]
}
