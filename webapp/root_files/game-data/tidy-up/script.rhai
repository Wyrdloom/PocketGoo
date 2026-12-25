// Tidy Up. A room is a map of letters: squares with the same letter are one box, and a dot is no place at all. Each thing
// covers some squares (`cells` in game.json), can be turned but not turned over, and has to stay inside one box.
//
// `things` are the room's: id, tint (which of its three colors), turn (quarter turns), and at, [x, y] of the square its
// corner is on, or () on the floor. `plan.things` has where each went when the room was made, so every room can be done,
// and Help puts one of them there.

fn theme() { #{ button: "button", panel: "panel", shade: "shade" } }

fn journey() { let pages = []; for h in content("homes") { pages.push(h.name); } #{ pages: pages, each: 6, called: "Room", wild: "Moving day", more: "Moving days" } }
fn trek_names(page) { let all = []; for r in content("rooms").extract(page * 6, 6) { all.push(r.name); } all }

fn start(puzzle) {
    let game = #{
        trek: new_trek(), diary: new_diary(), plan: #{}, things: [], wishes: [], picked: -1, helped: 0, met: [], given: 0, stars: 0, time: 0.0, bump: [-1, 0.0],
        note: "", note_time: 0.0, talk: [], told: [], said: 0, quiet: 0.0, setup: 0
    };
    game.trek.screen = "map";
    game.begin(1);
    game.talk = []; game.told = [];
    game.tell("start");
    game
}

/* ---- Rooms ---- */

fn thing(id) { for t in content("things") { if t.id == id { return t; } } () }
// The squares a thing covers, each [x, y] from its corner, after some quarter turns to the right
fn cells_of(rows, turn) {
    let all = [];
    for y in 0..rows.len() { let x = 0; for l in rows[y] { if l == '#' { all.push([x, y]); } x += 1; } }
    for k in 0..turn { let h = 0; for c in all { h = max(h, c[1]); } let next = []; for c in all { next.push([h - c[1], c[0]]); } all = next; }
    all
}
fn size_of(cells) { let w = 0; let h = 0; for c in cells { w = max(w, c[0] + 1); h = max(h, c[1] + 1); } [w, h] }
fn shape_of(t) { cells_of(thing(t.id).cells, t.turn) }

// A room without end: a map is filled with whatever fits, then all of it goes on the floor
fn make(plan) {
    let map = content("maps")[random(content("maps").len())];
    let wide = map[0].len(); let high = map.len();
    let taken = []; let open = 0; let zone = [];
    for row in map { for l in row { zone.push(l.to_string()); taken.push(l == '.'); if l != '.' { open += 1; } } }
    let want = (open * limit(plan.fill, 0.6, 0.95)).round().to_int();
    let pool = shuffled(content("things")); let out = []; let full = 0; let owner = [];
    for i in 0..taken.len() { owner.push(-1); }
    let small = 0;
    for t in pool {
        if full >= want { break; }
        let n = 0; for r in t.cells { for l in r { if l == '#' { n += 1; } } }
        if n > want - full || (n == 1 && small > 1) { continue; }
        // The place where it touches the most is best, so little is wasted
        let best = (); let most = -1;
        for turn in 0..4 {
            let cells = cells_of(t.cells, turn); let size = size_of(cells);
            for y in 0..high - size[1] + 1 { for x in 0..wide - size[0] + 1 {
                let z = ""; let ok = true; let touch = random(3);
                for c in cells {
                    let k = (y + c[1]) * wide + x + c[0];
                    if taken[k] || (z != "" && z != zone[k]) { ok = false; break; }
                    z = zone[k];
                    let cx = x + c[0]; let cy = y + c[1];
                    if cx == 0 || taken[k - 1] { touch += 2; } if cx == wide - 1 || taken[k + 1] { touch += 2; }
                    if cy == 0 || taken[k - wide] { touch += 2; } if cy == high - 1 || taken[k + wide] { touch += 2; }
                }
                if ok && touch > most { most = touch; best = [turn, x, y, cells]; }
            } }
        }
        if best == () { continue; }
        for c in best[3] { let k = (best[2] + c[1]) * wide + best[1] + c[0]; taken[k] = true; owner[k] = out.len(); }
        if n == 1 { small += 1; }
        full += n; out.push([t.id, best[0], best[1], best[2], random(3)]);
    }
    if full < want || out.len() < 4 { return (); }
    // Two wishes that this way of packing meets
    let beside = []; let other = [];
    for y in 0..high { for x in 0..wide {
        let a = owner[y * wide + x]; if a < 0 { continue; }
        if y == 0 { other.push(["top", out[a][0]]); } if y == high - 1 { other.push(["low", out[a][0]]); }
        if x + 1 < wide { let b = owner[y * wide + x + 1]; if b >= 0 && b != a && zone[y * wide + x] == zone[y * wide + x + 1] { beside.push(["beside", out[a][0], out[b][0]]); } }
    } }
    if beside.is_empty() { return (); }
    let first = pick(beside); let rest = [];
    for w in other { if w[1] != first[1] && w[1] != first[2] { rest.push(w); } }
    if rest.is_empty() { return (); }
    #{ name: content("names")[plan.number % content("names").len()], map: map, home: random(5), things: out, wishes: [first, pick(rest)] }
}

fn begin(n) {
    let plan = if n == 0 { make_level(trek_last() + 15, today()) } else { make_level(n) };
    this.plan = plan; this.things = [];
    for t in plan.things { this.things.push(#{ id: t[0], tint: t[4], turn: 0, at: () }); }
    this.wishes = plan.wishes; this.met = [false, false];
    this.picked = -1; this.helped = 0; this.given = 0; this.stars = 0; this.setup += 1;
    if n > trek_last() { this.tell("wild"); } else if n > 0 { this.tell("room" + n); }
}

fn wide() { this.plan.map[0].len() }
fn high() { this.plan.map.len() }
fn zone_at(x, y) { if x < 0 || y < 0 || x >= this.wide() || y >= this.high() { "." } else { this.plan.map[y][x].to_string() } }
// Which thing is on each square, or -1
fn owners() {
    let w = this.wide(); let all = []; for i in 0..w * this.high() { all.push(-1); }
    for i in 0..this.things.len() { let t = this.things[i]; if t.at == () { continue; } for c in shape_of(t) { all[(t.at[1] + c[1]) * w + t.at[0] + c[0]] = i; } }
    all
}
fn owner_at(x, y) { if this.zone_at(x, y) == "." { -1 } else { this.owners()[y * this.wide() + x] } }
fn fits_at(i, turn, x, y) {
    let own = this.owners(); let zone = "";
    for c in cells_of(thing(this.things[i].id).cells, turn) {
        let cx = x + c[0]; let cy = y + c[1]; let z = this.zone_at(cx, cy);
        if z == "." || (zone != "" && z != zone) { return false; }
        zone = z;
        let o = own[cy * this.wide() + cx]; if o >= 0 && o != i { return false; }
    }
    true
}
fn left() { let n = 0; for t in this.things { if t.at == () { n += 1; } } n }

fn find_thing(id) { for i in 0..this.things.len() { if this.things[i].id == id { return i; } } -1 }
fn is_met(w) {
    let i = this.find_thing(w[1]); let t = this.things[i]; if t.at == () { return false; }
    let mine = shape_of(t);
    switch w[0] {
        "top" => return t.at[1] == 0,
        "low" => return t.at[1] + size_of(mine)[1] == this.high(),
        _ => {}
    }
    let u = this.things[this.find_thing(w[2])]; if u.at == () { return false; }
    if w[0] == "apart" { return this.zone_of(t) != this.zone_of(u); }
    if this.zone_of(t) != this.zone_of(u) { return false; }
    for a in mine { for b in shape_of(u) { if abs(t.at[0] + a[0] - u.at[0] - b[0]) + abs(t.at[1] + a[1] - u.at[1] - b[1]) == 1 { return true; } } }
    false
}
fn zone_of(t) { let c = shape_of(t)[0]; this.zone_at(t.at[0] + c[0], t.at[1] + c[1]) }
fn wish_words(w, n) {
    let a = thing(w[1]).name; let k = (this.setup * 3 + n + w[1].len()) % 3;
    switch w[0] {
        "top" => ["Top row for the " + a, "The " + a + " up high: top row", "A view for the " + a + ": top row"][k],
        "low" => ["Bottom row for the " + a, "The " + a + " down low: bottom row", "Bottom row, please, for the " + a][k],
        "apart" => "The " + a + " and the " + thing(w[2]).name + " in two boxes",
        _ => "The " + a + [" and the ", " right beside the ", " touching the "][k] + thing(w[2]).name + if k == 0 { ", side by side" } else { "" }
    }
}

/* ---- Moving things ---- */

// Looks at the wishes again, and says so when one has just been met
fn look_again() {
    for i in 0..2 { let now = this.is_met(this.wishes[i]); if now && !this.met[i] { sound("wish"); let b = wish_box(i); burst(0.1, b[1] + 0.03, "gold", 12); } this.met[i] = now; }
}
fn put(i, x, y) {
    if !this.fits_at(i, this.things[i].turn, x, y) { sound("no"); this.bump = [i, 0.35]; return false; }
    this.things[i].at = [x, y]; this.picked = -1; sound("drop"); this.look_again();
    true
}
// Puts it so that it covers a square, its middle as near to that as can be
fn put_over(i, x, y) {
    let t = this.things[i]; let cells = shape_of(t); let size = size_of(cells); let best = (); let near = 99.0;
    for c in cells {
        if !this.fits_at(i, t.turn, x - c[0], y - c[1]) { continue; }
        let far = distance(c[0] + 0.5, c[1] + 0.5, size[0] / 2.0, size[1] / 2.0);
        if far < near { near = far; best = [x - c[0], y - c[1]]; }
    }
    if best == () { sound("no"); this.bump = [i, 0.35]; if this.note_time <= 0.0 { this.say_so("It won't go in there. Try turning it."); } return false; }
    this.put(i, best[0], best[1])
}
fn to_floor(i) { this.things[i].at = (); this.look_again(); }
fn turn_it() {
    if this.picked < 0 { sound("no"); this.say_so("Tap a thing first, then turn it."); return; }
    let t = this.things[this.picked]; let next = (t.turn + 1) % 4;
    // One that's in a box is turned where it stands when there's room, and comes out when there isn't
    if t.at != () && !this.fits_at(this.picked, next, t.at[0], t.at[1]) { this.things[this.picked].at = (); }
    this.things[this.picked].turn = next; sound("turn"); this.look_again();
}
fn help() {
    // The largest one that isn't where it was when the room was made
    let best = -1; let most = 0;
    for i in 0..this.things.len() {
        let t = this.things[i]; let p = this.plan.things[i];
        if t.at != () && t.turn == p[1] && t.at[0] == p[2] && t.at[1] == p[3] { continue; }
        let n = shape_of(t).len(); if n > most { most = n; best = i; }
    }
    if best < 0 { return; }
    let p = this.plan.things[best]; let own = this.owners();
    for c in cells_of(thing(p[0]).cells, p[1]) { let o = own[(p[3] + c[1]) * this.wide() + p[2] + c[0]]; if o >= 0 && o != best { this.things[o].at = (); } }
    this.things[best].turn = p[1]; this.things[best].at = [p[2], p[3]];
    if this.helped == 0 { this.say_so("There's one. With Help, a room gives up to two stars."); }
    this.helped += 1; this.picked = -1; sound("drop"); this.look_again();
}
fn finish_room() {
    if this.left() > 0 { sound("no"); this.say_so("" + this.left() + (if this.left() == 1 { " thing is" } else { " things are" }) + " still on the floor."); return; }
    this.look_again();
    this.stars = 1 + if this.met[0] { 1 } else { 0 } + if this.met[1] { 1 } else { 0 };
    if this.helped > 0 { this.stars = min(this.stars, 2); }
    this.note_time = 0.0; this.trek_won(this.stars); this.trek.screen = "end"; this.picked = -1;
    sound("won"); fireworks(["gold", "button", "good", "light"], 0.5);
    if this.trek.level > 0 && this.trek.level <= trek_last() { this.tell("done" + this.trek.level); }
}

/* ---- Where everything is on the view ---- */

fn wish_box(i) { [0.03, 0.128 + i * 0.056, 0.94, 0.052] }
// The boxes: how wide a square is, and where the first one begins
fn square() { min(0.92 / this.wide(), 0.71 / this.high()) }
fn left_edge() { 0.5 - this.square() * this.wide() / 2.0 }
fn top_edge() { 0.615 - this.square() * this.high() / 2.0 }
// The floor: a place for each thing, whether it's there or not, so nothing moves about
fn floor_across() { let n = this.things.len(); if n < 5 { max(n, 3) } else if n < 9 { (n + 1) / 2 } else { (n + 2) / 3 } }
fn floor_rows() { let a = this.floor_across(); (this.things.len() + a - 1) / a }
fn floor_box(i) {
    let across = this.floor_across(); let w = 0.96 / across; let h = 0.415 / this.floor_rows();
    [0.02 + (i % across) * w, 1.06 + (i / across) * h, w, h]
}
// How wide a square of a thing on the floor is
fn floor_square(i) { let b = this.floor_box(i); let s = size_of(shape_of(this.things[i])); min(min((b[2] - 0.02) / s[0], (b[3] - 0.02) / s[1]), this.square() * 0.72) }
fn place_of(i) {
    let t = this.things[i]; let s = size_of(shape_of(t));
    if t.at == () { let b = this.floor_box(i); [b[0] + b[2] / 2.0, b[1] + b[3] / 2.0, this.floor_square(i)] }
    else { let q = this.square(); [this.left_edge() + (t.at[0] + s[0] / 2.0) * q, this.top_edge() + (t.at[1] + s[1] / 2.0) * q, q] }
}

fn row_spots() {
    [#{ id: "turn", x: 0.03, y: 1.49, w: 0.29, h: 0.09, label: "Turn" }, #{ id: "help", x: 0.355, y: 1.49, w: 0.29, h: 0.09, label: "Help" }, #{ id: "done", x: 0.68, y: 1.49, w: 0.29, h: 0.09, label: "Done" }]
}
fn thing_words(i) { let t = this.things[i]; "The " + thing(t.id).name + if this.picked == i { ", chosen" } else { "" } }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    let all = [#{ id: "map", x: 0.02, y: 0.015, w: 0.17, h: 0.09, label: "The map" }];
    let q = this.square(); let own = this.owners();
    for y in 0..this.high() { for x in 0..this.wide() {
        if this.zone_at(x, y) == "." { continue; }
        let o = own[y * this.wide() + x];
        all.push(#{ id: "sq" + x + "," + y, x: this.left_edge() + x * q, y: this.top_edge() + y * q, w: q, h: q, drag: o >= 0, label: if o < 0 { "Free, across " + (x + 1) + ", down " + (y + 1) } else { this.thing_words(o) } });
    } }
    for i in 0..this.things.len() { if this.things[i].at == () { let b = this.floor_box(i); all.push(#{ id: "t" + i, x: b[0], y: b[1], w: b[2], h: b[3], drag: true, label: this.thing_words(i) + ", on the floor" }); } }
    for s in row_spots() { all.push(s); }
    all
}

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.trek.screen != "play" || id == "map" { return this.trek_spot(id); }
    switch id { "turn" => { this.turn_it(); return "keep"; } "help" => { this.help(); return "keep"; } "done" => { this.finish_room(); return "keep"; } _ => {} }
    if id.starts_with("sq") { let at = id.sub_string(2).split(","); this.tap_square(parse_int(at[0]), parse_int(at[1])); return "keep"; }
    this.tap_thing(parse_int(id.sub_string(1)));
    "keep"
}
fn tap_thing(i) { if this.picked == i { this.turn_it(); } else { this.picked = i; sound("lift"); } }
fn tap_square(x, y) {
    let o = this.owner_at(x, y);
    if this.picked >= 0 && (o < 0 || o == this.picked) { if o == this.picked { this.turn_it(); } else { this.put_over(this.picked, x, y); } return; }
    if o >= 0 { this.tap_thing(o); }
}

// The thing a spot is for, or -1
fn thing_of(id) { if id.starts_with("sq") { let at = id.sub_string(2).split(","); this.owner_at(parse_int(at[0]), parse_int(at[1])) } else if id.starts_with("t") && id != "turn" { parse_int(id.sub_string(1)) } else { -1 } }
// What's being dragged, or (): which, and where its middle is, a little above the finger so it can be seen
fn held() {
    let d = drag(); if d == () || this.trek.screen != "play" { return (); }
    let i = this.thing_of(d.id); if i < 0 { return (); }
    let p = this.place_of(i);
    #{ i: i, x: p[0] + d.dx, y: p[1] + d.dy - 0.045 }
}
// The square its corner is nearest, when it fits there
fn held_square(h) {
    let s = size_of(shape_of(this.things[h.i])); let q = this.square();
    let x = ((h.x - this.left_edge()) / q - s[0] / 2.0).round().to_int(); let y = ((h.y - this.top_edge()) / q - s[1] / 2.0).round().to_int();
    if this.fits_at(h.i, this.things[h.i].turn, x, y) { [x, y] } else { () }
}
fn on_drop(id, over) {
    let h = this.held(); if h == () { return false; }
    let to = this.held_square(h);
    glide_from("x" + h.i, h.x); glide_from("y" + h.i, h.y);
    if to != () { this.put(h.i, to[0], to[1]); return "keep"; }
    // Let go over the floor, it stays there. Anywhere else, it goes back to where it was
    this.picked = -1;
    if h.y > 0.985 { if this.things[h.i].at != () { this.to_floor(h.i); } sound("lift"); } else { sound("no"); this.bump = [h.i, 0.35]; }
    "keep"
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if this.trek.screen == "end" { return this.trek_key(key); }
    if this.on_map() { return if key == " " { this.on_spot("play") } else { false }; }
    switch key {
        "r" => { this.turn_it(); true }
        "h" => { this.help(); true }
        "d" => { this.finish_room(); true }
        "m" => this.on_spot("map"),
        "Backspace" => { if this.picked < 0 { return false; } if this.things[this.picked].at != () { this.to_floor(this.picked); } this.picked = -1; sound("lift"); true }
        _ => false
    }
}
fn on_frame(seconds) {
    this.time += seconds;
    let more = this.talk_frame(seconds);
    if !more { more = this.note_frame(seconds) == true || this.note_time > 0.0; }
    if this.bump[1] > 0.0 { this.bump[1] -= seconds; more = true; }
    more
}
fn finished() { false }
fn status() { if this.on_map() { "" } else if this.trek.screen == "end" { "All tidy!" } else { let n = this.left(); if n == 0 { "All put away" } else { "" + n + " left on the floor" } } }
fn share() { let n = this.trek_total(); if n == 0 { "" } else { "I have " + counted(n, "star") + " for tidying rooms in Tidy Up!" } }

/* ---- Things, for squares 1 wide, around their middle. All fill their squares from front to back ---- */

fn slab(x, y, w, h, c) { solid_block(#{ x: x, y: y, z: 0, w: w, h: h, d: 0.62, round: 0.08, color: c }); }
fn front(x, y, w, h, c) { solid_block(#{ x: x, y: y, z: 0.32, w: w, h: h, d: 0.06, round: 0.03, color: c }); }
fn dot(x, y, z, s, c) { solid_ball(#{ x: x, y: y, z: z, size: s, color: c }); }
fn disc(x, y, z, s, d, c) { solid_can(#{ x: x, y: y, z: z, w: s, h: d, tilt: 90, round: 0.02, color: c }); }
fn stick(x, y, w, long, roll, c) { solid_can(#{ x: x, y: y, z: 0, w: w, h: long, round: w * 0.25, roll: roll, color: c }); }
fn build(id, c) {
    let pale = mix(c, "#ffffff", 0.55); let deep = mix(c, "#2a1838", 0.35); let cream = "#fff6e6"; let steel = "#c8d0dc"; let gold = "#ffc83d"; let dark = "#4a3a50";
    switch id {
        "mug" => { solid_can(#{ x: -0.08, y: -0.02, z: 0, w: 0.62, h: 0.76, round: 0.08, color: c }); solid_can(#{ x: -0.08, y: 0.355, z: 0, w: 0.5, h: 0.03, color: "#6a3a28" }); solid_can(#{ x: -0.08, y: 0.0, z: 0, w: 0.64, h: 0.16, color: cream }); for i in 0..9 { let a = 0.25 + i * 0.33; dot(0.22 + sin(a) * 0.18, cos(a) * 0.19, 0, 0.12, c); } }
        "apple" => { for s in [-1, 1] { solid_ball(#{ x: s * 0.13, y: -0.05, z: 0, w: 0.58, h: 0.72, d: 0.62, color: c }); } stick(0.02, 0.35, 0.06, 0.22, 12, "#7a4a30"); solid_ball(#{ x: 0.17, y: 0.38, z: 0, w: 0.28, h: 0.13, d: 0.12, roll: -24, color: "#5fae4a" }); }
        "clock" => { disc(0, 0.0, 0, 0.74, 0.34, c); disc(0, 0.0, 0.17, 0.58, 0.06, cream); solid_block(#{ x: 0, y: 0.1, z: 0.22, w: 0.05, h: 0.22, d: 0.03, color: dark }); solid_block(#{ x: 0.08, y: 0, z: 0.22, w: 0.18, h: 0.05, d: 0.03, color: dark }); for s in [-1, 1] { solid_ball(#{ x: s * 0.22, y: 0.36, z: 0, w: 0.26, h: 0.2, d: 0.26, roll: s * 32, color: gold }); stick(s * 0.24, -0.38, 0.08, 0.16, s * -25, deep); } }
        "ball" => { dot(0, 0, 0, 0.84, c); solid_can(#{ x: 0, y: 0, z: 0, w: 0.855, h: 0.16, roll: 28, color: cream }); solid_star(#{ x: 0.0, y: 0.0, z: 0.41, size: 0.26, d: 0.08, color: gold }); }
        "candle" => { solid_can(#{ x: 0, y: -0.34, z: 0, w: 0.72, h: 0.12, round: 0.04, color: gold }); solid_can(#{ x: 0, y: -0.06, z: 0, w: 0.36, h: 0.5, round: 0.05, color: c }); for i in 0..3 { solid_ball(#{ x: -0.1 + i * 0.1, y: 0.12 - (i % 2) * 0.09, z: 0.15, w: 0.1, h: 0.2, d: 0.08, color: pale }); } solid_ball(#{ x: 0, y: 0.32, z: 0, w: 0.17, h: 0.27, d: 0.17, color: "#ffb84a", look: "glow" }); }
        "books" => { for i in 0..5 { let w = 0.86 - (i * 7 % 3) * 0.08; let col = [c, "#fff0d0", deep, gold, pale][i]; slab((i % 2) * 0.06 - 0.03, -0.77 + i * 0.36, w, 0.33, col); solid_block(#{ x: 0.02, y: -0.77 + i * 0.36, z: -0.05, w: w + 0.02, h: 0.22, d: 0.6, color: cream }); front((i % 2) * 0.06 - 0.2, -0.77 + i * 0.36, 0.1, 0.34, mix(col, "#ffffff", 0.4)); } }
        "bottle" => { solid_can(#{ x: 0, y: -0.3, z: 0, w: 0.68, h: 1.26, round: 0.14, color: fade(c, 0.55), look: "jelly" }); solid_can(#{ x: 0, y: 0.44, z: 0, w: 0.64, h: 0.3, top: 0.42, color: fade(c, 0.6), look: "jelly" }); solid_can(#{ x: 0, y: 0.66, z: 0, w: 0.28, h: 0.24, color: c }); solid_can(#{ x: 0, y: 0.84, z: 0, w: 0.24, h: 0.2, round: 0.04, color: "#c98a50" }); solid_can(#{ x: 0, y: -0.34, z: 0, w: 0.26, h: 0.86, roll: 14, color: cream }); solid_can(#{ x: 0, y: -0.34, z: 0, w: 0.28, h: 0.12, roll: 14, color: "#e0485a" }); }
        "vase" => { solid_ball(#{ x: 0, y: -0.52, z: 0, w: 0.8, h: 0.84, d: 0.72, color: c }); solid_can(#{ x: 0, y: -0.12, z: 0, w: 0.34, h: 0.4, top: 1.5, color: c }); solid_can(#{ x: 0, y: -0.52, z: 0, w: 0.815, h: 0.14, color: cream }); for f in [[-0.2, 0.52, "#ff7faf"], [0.2, 0.44, "#ffd84a"], [0.02, 0.76, "#ffffff"]] { stick(f[0] * 0.6, f[1] / 2.0 + 0.04, 0.05, f[1], f[0] * 60, "#4f9a4a"); for i in 0..5 { let a = i * 1.257; dot(f[0] + sin(a) * 0.1, f[1] + cos(a) * 0.1, 0.06, 0.15, f[2]); } dot(f[0], f[1], 0.12, 0.12, "#ff9a3d"); } }
        "shoes" => { for s in [-1, 1] { let x = s * 0.48; solid_block(#{ x: x, y: -0.32, z: 0, w: 0.86, h: 0.13, d: 0.5, round: 0.05, color: cream }); solid_ball(#{ x: x + 0.17, y: -0.16, z: 0, w: 0.54, h: 0.42, d: 0.48, color: c }); solid_block(#{ x: x - 0.18, y: -0.01, z: 0, w: 0.4, h: 0.52, d: 0.44, round: 0.12, color: c }); for i in 0..3 { solid_block(#{ x: x + 0.02 + i * 0.08, y: 0.12 - i * 0.09, z: 0, w: 0.05, h: 0.07, d: 0.47, roll: -40, color: cream }); } } }
        "radio" => { slab(0, -0.08, 1.78, 0.7, c); disc(-0.5, -0.08, 0.32, 0.5, 0.06, cream); disc(-0.5, -0.08, 0.36, 0.34, 0.04, dark); front(0.36, 0.06, 0.76, 0.2, cream); front(0.24, 0.06, 0.04, 0.22, "#e8404f"); for i in 0..3 { dot(0.12 + i * 0.24, -0.22, 0.34, 0.15, [gold, deep, pale][i]); } stick(0.66, 0.36, 0.05, 0.4, 40, steel); }
        "umbrella" => { solid_can(#{ x: 0, y: 0.36, z: 0, w: 0.2, h: 1.9, top: 2.6, color: c }); for i in 0..4 { solid_can(#{ x: 0, y: -0.3 + i * 0.45, z: 0, w: 0.28 + i * 0.085, h: 0.07, color: if i % 2 == 0 { cream } else { deep } }); } stick(0, 1.38, 0.07, 0.2, 0, gold); stick(0, -0.85, 0.09, 0.6, 0, "#a8623c"); for i in 0..6 { let a = 1.57 + i * 0.6; dot(0.14 + sin(a) * -0.14 + 0.0, -1.2 + cos(a) * 0.14, 0, 0.12, "#a8623c"); } }
        "scope" => { for i in 0..3 { solid_can(#{ x: -0.92 + i * 0.92, y: 0, z: 0, w: 0.46 + i * 0.16, h: 0.94, roll: 90, color: [deep, c, deep][i] }); solid_can(#{ x: -0.5 + i * 0.92, y: 0, z: 0, w: 0.52 + i * 0.16, h: 0.12, roll: 90, color: gold }); } solid_can(#{ x: 1.4, y: 0, z: 0, w: 0.66, h: 0.06, roll: 90, color: "#bfe8ff" }); dot(0.0, 0.0, 0.3, 0.16, gold); }
        "broom" => { stick(0, 0.62, 0.13, 2.6, 0, "#fff0d0"); solid_can(#{ x: 0, y: -0.78, z: 0, w: 0.4, h: 0.22, color: "#e0486a" }); solid_can(#{ x: 0, y: -1.36, z: 0, w: 0.82, h: 1.0, top: 0.46, round: 0.05, color: c }); for i in 0..4 { stick(-0.27 + i * 0.18, -1.42, 0.035, 0.84, (i - 1.5) * -9, deep); } solid_can(#{ x: 0, y: -1.12, z: 0, w: 0.66, h: 0.08, color: "#e0486a" }); dot(0, 1.86, 0, 0.18, "#e0486a"); }
        "rug" => { solid_can(#{ x: 0, y: 0, z: 0, w: 0.78, h: 3.8, roll: 90, round: 0.06, color: c }); for i in 0..5 { solid_can(#{ x: -1.5 + i * 0.75, y: 0, z: 0, w: 0.795, h: 0.2, roll: 90, color: if i % 2 == 0 { cream } else { gold } }); } for s in [-1, 1] { solid_can(#{ x: s * 0.9, y: 0, z: 0, w: 0.83, h: 0.07, roll: 90, color: deep }); solid_can(#{ x: s * 1.905, y: 0, z: 0, w: 0.5, h: 0.03, roll: 90, color: cream }); solid_can(#{ x: s * 1.92, y: 0, z: 0, w: 0.26, h: 0.03, roll: 90, color: deep }); } }
        "ladder" => { for s in [-1, 1] { solid_block(#{ x: s * 0.74, y: 0, z: 0, w: 0.24, h: 2.84, d: 0.3, round: 0.06, color: c }); for k in [-1, 1] { solid_block(#{ x: s * 0.74, y: k * 1.38, z: 0, w: 0.28, h: 0.14, d: 0.34, round: 0.04, color: dark }); } } for i in 0..4 { solid_can(#{ x: 0, y: -1.02 + i * 0.68, z: 0, w: 0.2, h: 1.4, roll: 90, color: pale }); } }
        "tv" => { slab(0, -0.16, 1.8, 1.4, c); front(-0.24, -0.1, 1.14, 1.0, dark); solid_block(#{ x: -0.24, y: -0.1, z: 0.36, w: 0.98, h: 0.84, d: 0.05, round: 0.1, color: "#8fe0e8" }); solid_ball(#{ x: -0.4, y: 0.08, z: 0.4, w: 0.3, h: 0.18, d: 0.03, color: "#ffffff" }); for i in 0..2 { dot(0.63, 0.22 - i * 0.32, 0.33, 0.2, gold); } for i in 0..3 { front(0.63, -0.44 - i * 0.09, 0.28, 0.04, deep); } for s in [-1, 1] { stick(s * 0.24, 0.75, 0.05, 0.6, s * 42, steel); dot(s * 0.44, 0.94, 0, 0.1, "#e8404f"); stick(s * 0.6, -0.9, 0.12, 0.14, 0, dark); } }
        "globe" => { dot(0, 0.14, 0, 1.4, c); for p in [[-0.3, 0.42, 0.5, 0.46, 0.4], [0.3, 0.05, 0.55, 0.4, 0.56], [-0.32, -0.16, 0.54, 0.34, 0.26], [0.2, 0.56, 0.42, 0.3, 0.2]] { solid_ball(#{ x: p[0], y: p[1], z: p[2] - 0.1, w: p[3], h: p[4], d: 0.3, color: "#7fcf6a" }); } for i in 0..13 { let a = 0.25 + i * 0.24; dot(sin(a) * 0.84, 0.14 + cos(a) * 0.84, 0, 0.13, gold); } stick(0, -0.76, 0.14, 0.2, 0, gold); solid_can(#{ x: 0, y: -0.88, z: 0, w: 0.96, h: 0.14, round: 0.05, color: "#a8623c" }); }
        "bowl" => { solid_ball(#{ x: 0, y: -0.1, z: 0, w: 1.74, h: 1.6, d: 1.0, color: fade("#c8f0ff", 0.35), look: "jelly" }); solid_can(#{ x: 0, y: 0.72, z: 0, w: 1.12, h: 0.12, round: 0.05, color: "#e8fbff" }); solid_ball(#{ x: 0, y: -0.3, z: 0, w: 1.6, h: 1.1, d: 0.86, color: fade("#5fc0f0", 0.5), look: "jelly" }); solid_ball(#{ x: 0, y: -0.72, z: 0, w: 1.1, h: 0.3, d: 0.6, color: "#ffe2a8" }); solid_ball(#{ x: -0.02, y: -0.2, z: 0.34, w: 0.6, h: 0.4, d: 0.24, color: c }); for s in [-1, 1] { solid_ball(#{ x: 0.36, y: -0.2 + s * 0.11, z: 0.34, w: 0.3, h: 0.17, d: 0.1, roll: s * -34, color: c }); } dot(-0.2, -0.14, 0.45, 0.1, "#ffffff"); dot(-0.21, -0.14, 0.5, 0.05, dark); }
        "boot" => { solid_can(#{ x: -0.5, y: 0.26, z: 0, w: 0.76, h: 1.32, round: 0.06, color: c }); solid_can(#{ x: -0.5, y: 0.86, z: 0, w: 0.82, h: 0.14, round: 0.05, color: cream }); solid_ball(#{ x: 0.1, y: -0.5, z: 0, w: 1.5, h: 0.72, d: 0.7, color: c }); solid_block(#{ x: 0.0, y: -0.84, z: 0, w: 1.78, h: 0.2, d: 0.7, round: 0.08, color: deep }); solid_can(#{ x: -0.5, y: 0.5, z: 0, w: 0.78, h: 0.08, color: pale }); }
        "can" => { solid_can(#{ x: -0.3, y: -0.46, z: 0, w: 1.0, h: 0.84, round: 0.06, color: c }); solid_can(#{ x: -0.3, y: -0.36, z: 0, w: 1.02, h: 0.12, color: cream }); for i in 0..11 { let a = -1.5 + i * 0.3; dot(-0.42 + sin(a) * 0.4, 0.02 + cos(a) * 0.72, 0, 0.14, deep); } stick(0.42, -0.4, 0.17, 0.8, 52, c); solid_can(#{ x: 0.74, y: -0.15, z: 0, w: 0.4, h: 0.14, roll: 52, top: 1.2, color: gold }); }
        "lamp" => { solid_can(#{ x: -0.5, y: -1.38, z: 0, w: 0.86, h: 0.18, round: 0.06, color: deep }); stick(-0.5, -0.4, 0.13, 1.8, 0, steel); dot(-0.5, 0.52, 0, 0.26, gold); stick(-0.2, 0.78, 0.12, 0.8, 62, steel); solid_can(#{ x: 0.42, y: 0.92, z: 0, w: 0.86, h: 0.66, top: 0.42, round: 0.05, color: c }); solid_ball(#{ x: 0.42, y: 0.6, z: 0, w: 0.5, h: 0.24, d: 0.5, color: "#fff2b0", look: "glow" }); }
        "sax" => { stick(-0.5, 0.1, 0.26, 1.8, 0, c); solid_can(#{ x: -0.5, y: -0.6, z: 0, w: 0.4, h: 0.7, color: c }); for i in 0..7 { let a = 1.57 + i * 0.5236; dot(-0.02 + sin(a) * 0.48, -0.94 + cos(a) * 0.38, 0, 0.42, c); } solid_can(#{ x: 0.48, y: -0.66, z: 0, w: 0.42, h: 0.6, top: 2.0, color: c }); solid_can(#{ x: 0.48, y: -0.36, z: 0, w: 0.72, h: 0.03, color: deep }); stick(-0.32, 1.1, 0.14, 0.5, 66, c); stick(-0.05, 1.24, 0.13, 0.26, 66, dark); for i in 0..5 { dot(-0.4, 0.74 - i * 0.3, 0.14, 0.18, [cream, gold][i % 2]); } }
        "plant" => { solid_can(#{ x: 0, y: -0.5, z: 0, w: 0.64, h: 0.86, top: 1.3, round: 0.06, color: c }); solid_can(#{ x: 0, y: -0.12, z: 0, w: 0.88, h: 0.16, round: 0.05, color: mix(c, "#ffffff", 0.3) }); for i in 0..7 { let a = -1.35 + i * 0.45; let l = 1.4 - abs(i - 3) * 0.06; solid_ball(#{ x: sin(a) * l * 0.5, y: 0.0 + cos(a) * 0.48 + (3 - abs(i - 3)) * 0.05, z: (i % 2) * 0.14, w: 0.3, h: l * 0.78, d: 0.14, roll: a * 57.3, color: ["#3f9a5a", "#5fc074"][i % 2] }); } }
        "snake" => { let p = [[-1.2, -0.62], [-0.9, -0.44], [-0.5, -0.54], [-0.1, -0.5], [0.0, -0.1], [0.0, 0.3], [0.3, 0.52], [0.7, 0.46], [1.05, 0.56]]; for i in 0..p.len() - 1 { for k in 0..4 { let f = k / 4.0; let n = i * 4 + k; dot(p[i][0] + (p[i + 1][0] - p[i][0]) * f, p[i][1] + (p[i + 1][1] - p[i][1]) * f, 0, 0.36 + min(n, 14) * 0.017, if n / 3 % 2 == 0 { c } else { pale }); } } solid_ball(#{ x: 1.08, y: 0.54, z: 0.02, w: 0.74, h: 0.6, d: 0.6, color: c }); for s in [-1, 1] { dot(1.08 + s * 0.16, 0.68, 0.26, 0.2, "#ffffff"); dot(1.09 + s * 0.16, 0.68, 0.35, 0.1, dark); } solid_block(#{ x: 1.44, y: 0.44, z: 0.1, w: 0.16, h: 0.06, d: 0.05, color: "#e8404f" }); }
        "worm" => { let p = [[-1.02, 0.5], [-0.5, 0.5], [-0.04, 0.34], [0.04, -0.3], [0.48, -0.5], [1.0, -0.5]]; for i in 0..p.len() { dot(p[i][0], p[i][1], 0, if i == 0 { 0.86 } else { 0.74 }, if i % 2 == 0 { c } else { pale }); for s in [-1, 1] { if i > 0 { dot(p[i][0] + s * 0.14, p[i][1] - 0.36, 0.14, 0.16, deep); } } } for s in [-1, 1] { dot(-1.02 + s * 0.16, 0.56, 0.36, 0.2, "#ffffff"); dot(-1.02 + s * 0.16, 0.56, 0.45, 0.1, dark); stick(-1.02 + s * 0.17, 0.92, 0.05, 0.2, s * 24, deep); } dot(-1.02, 0.34, 0.42, 0.12, "#e8608a"); }
        "pot" => { solid_ball(#{ x: -0.5, y: -0.22, z: 0, w: 1.72, h: 1.34, d: 0.9, color: c }); solid_can(#{ x: -0.5, y: 0.44, z: 0, w: 0.84, h: 0.12, round: 0.04, color: cream }); solid_ball(#{ x: -0.5, y: 0.5, z: 0, w: 0.76, h: 0.32, d: 0.7, color: c }); dot(-0.5, 0.74, 0, 0.24, gold); stick(0.56, -0.34, 0.3, 1.0, 58, c); solid_can(#{ x: 1.04, y: -0.12, z: 0, w: 0.36, h: 0.2, top: 1.2, roll: 40, color: cream }); solid_can(#{ x: -0.5, y: -0.84, z: 0, w: 0.92, h: 0.14, color: deep }); for i in 0..5 { let a = i * 1.257; dot(-0.5 + sin(a) * 0.2, -0.2 + cos(a) * 0.2, 0.4, 0.22, cream); } dot(-0.5, -0.2, 0.46, 0.2, gold); }
        "magnet" => { for i in 0..15 { let a = 1.57 + i * 0.2244; dot(sin(a) * 1.0, -0.1 + cos(a) * 0.52, 0, 0.72, c); } for s in [-1, 1] { solid_can(#{ x: s * 1.0, y: 0.18, z: 0, w: 0.72, h: 0.6, color: c }); solid_can(#{ x: s * 1.0, y: 0.68, z: 0, w: 0.72, h: 0.44, round: 0.05, color: steel }); } solid_block(#{ x: 0, y: -0.56, z: 0, w: 1.3, h: 0.64, d: 0.66, round: 0.2, color: c }); solid_star(#{ x: 0, y: -0.55, z: 0.34, size: 0.4, d: 0.08, color: gold }); }
        "fan" => { disc(0, 0, -0.1, 0.9, 0.3, deep); for i in 0..4 { let a = i * 1.5708; solid_ball(#{ x: sin(a) * 0.82, y: cos(a) * 0.82, z: 0.06, w: 0.78, h: 1.14, d: 0.2, roll: a * 57.3, color: if i % 2 == 0 { c } else { pale } }); } disc(0, 0, 0.18, 0.56, 0.2, gold); dot(0, 0, 0.28, 0.26, cream); }
        "parasol" => { solid_ball(#{ x: 0, y: 0.99, z: 0, w: 2.8, h: 0.92, d: 0.8, color: c }); solid_ball(#{ x: 0, y: 1.0, z: 0.01, w: 0.86, h: 0.93, d: 0.82, color: cream }); for s in [-1, 1] { solid_ball(#{ x: s * 1.1, y: 0.84, z: 0.0, w: 0.42, h: 0.58, d: 0.66, roll: s * 48, color: cream }); } solid_block(#{ x: 0, y: 0.62, z: 0, w: 2.7, h: 0.12, d: 0.6, round: 0.05, color: deep }); dot(0, 1.44, 0, 0.16, gold); stick(0, -0.38, 0.15, 2.0, 0, "#fff0d0"); solid_can(#{ x: 0, y: -1.38, z: 0, w: 0.62, h: 0.18, round: 0.05, color: deep }); }
        "chair" => { slab(-1.0, 0.62, 0.4, 1.72, c); front(-1.0, 1.0, 0.24, 0.5, pale); slab(0.0, 0.0, 2.84, 0.44, c); solid_block(#{ x: 0.24, y: 0.28, z: 0, w: 2.1, h: 0.26, d: 0.66, round: 0.12, color: pale }); for s in [-1, 1] { stick(s * 1.08, -0.8, 0.26, 1.24, 0, deep); dot(s * 1.08, -1.38, 0, 0.24, gold); } dot(-1.0, 1.44, 0, 0.26, gold); }
        "sled" => { for i in 0..8 { let a = -1.57 - i * 0.24; dot(-1.24 + sin(a) * 0.52, 0.1 + cos(a) * 0.6 * -1.0, 0, 0.16, steel); } solid_block(#{ x: 0.2, y: -0.84, z: 0, w: 3.4, h: 0.14, d: 0.6, round: 0.05, color: steel }); for i in 0..3 { stick(-0.8 + i * 1.1, -0.6, 0.14, 0.4, 0, deep); } solid_block(#{ x: 0.14, y: -0.32, z: 0, w: 3.5, h: 0.26, d: 0.74, round: 0.09, color: c }); front(0.14, -0.32, 3.2, 0.08, cream); solid_block(#{ x: -1.52, y: 0.24, z: 0, w: 0.26, h: 1.2, d: 0.66, round: 0.1, roll: -10, color: c }); dot(-1.6, 0.84, 0, 0.26, gold); }
        "cactus" => { let g = c; solid_ball(#{ x: 0, y: -0.02, z: 0, w: 0.72, h: 2.0, d: 0.6, color: g }); solid_block(#{ x: 0, y: 0.02, z: 0, w: 2.3, h: 0.5, d: 0.5, round: 0.22, color: g }); for s in [-1, 1] { solid_ball(#{ x: s * 1.0, y: 0.6, z: 0, w: 0.62, h: 1.6, d: 0.54, color: g }); for i in 0..3 { dot(s * 1.0, 0.36 + i * 0.36, 0.26, 0.08, cream); } } for i in 0..4 { dot((i % 2) * 0.2 - 0.1, -0.2 + i * 0.26, 0.29, 0.08, cream); } for i in 0..5 { let a = i * 1.257; dot(1.0 + sin(a) * 0.13, 1.34 + cos(a) * 0.09, 0.05, 0.16, "#ff7faf"); } solid_can(#{ x: 0, y: -1.1, z: 0, w: 0.66, h: 0.72, top: 1.3, round: 0.05, color: "#ff9a5a" }); solid_can(#{ x: 0, y: -0.76, z: 0, w: 0.9, h: 0.14, round: 0.04, color: "#ffb88a" }); }
        "case" => { slab(0, -0.1, 2.82, 1.6, c); for s in [-1, 1] { front(s * 0.86, -0.1, 0.22, 1.64, deep); front(s * 0.86, 0.1, 0.3, 0.2, gold); for k in [-1, 1] { dot(s * 1.32, -0.1 + k * 0.7, 0.26, 0.2, gold); } } solid_block(#{ x: 0, y: 0.84, z: 0, w: 0.8, h: 0.13, d: 0.2, round: 0.05, color: deep }); for s in [-1, 1] { stick(s * 0.34, 0.77, 0.12, 0.2, 0, deep); } disc(-0.28, 0.1, 0.33, 0.46, 0.05, "#ffe14a"); disc(-0.28, 0.1, 0.36, 0.26, 0.04, "#ff8a3d"); solid_block(#{ x: 0.3, y: -0.4, z: 0.33, w: 0.5, h: 0.34, d: 0.05, round: 0.03, roll: 12, color: "#8fe0e8" }); }
        "stairs" => { for q in [[-1, 1], [-1, 0], [0, 0], [0, -1], [1, -1]] { let k = q[0] + q[1]; slab(q[0] * 0.99, q[1] * 0.99, 0.94, 0.94, if k == 0 { c } else { pale }); front(q[0] * 0.99, q[1] * 0.99, 0.56, 0.56, if k == 0 { cream } else { c }); } for q in [[-1, 1], [0, 0], [1, -1]] { solid_star(#{ x: q[0] * 0.99, y: q[1] * 0.99, z: 0.38, size: 0.42, d: 0.08, color: gold }); } }
        _ => slab(0, 0, 0.9, 0.9, c)
    }
}

/* ---- Drawing. The scene is seen from a little above, 10 wide ---- */

fn vx(u) { (u - 0.5) * 10.0 }
fn vy(v, z) { ((0.8 - v) * 10.0 + z * 0.2079) / 0.9781 }
fn draw_room() {
    camera_flat(0, 4.158, 19.563, 0, 0, 0, 10);
    sunlight(-0.45, 0.8, 1.3, 1.0);
    let home = content("homes")[if this.on_map() { this.trek.page } else { this.plan.home }]; let q = this.square() * 10.0;
    let key = if this.on_map() { "hall" } else { "room" };
    if model(key, if this.on_map() { this.trek.page } else { this.setup }) {
        let wall = mix(home.color, "#fff6ea", 0.62);
        put_box(0, 0, -1.6, 40, 30, 0.2, wall);
        for i in -6..7 { put_box(i * 1.0, 3.2, -1.48, 0.5, 11, 0.05, mix(wall, "#ffffff", 0.35)); }
        let floor = vy(1.045, 0.0);
        put_box(0, floor - 0.22 + 0.3, -1.3, 40, 0.5, 0.4, mix(home.color, "#ffffff", 0.75), 0.06);
        // The floor and its rug, seen from above, so what's on it lies flat
        put_box(0, floor - 10.0, -2.2, 40, 20, 2.4, mix(home.dark, "#ffffff", 0.3));
        for i in 0..6 { put_box(0, floor - 0.75 - i * 0.95, -0.98, 40, 0.05, 0.03, mix(home.dark, "#ffffff", 0.2)); }
        for i in 0..3 { solid_block(#{ x: 0, y: vy(1.265, 0.0), z: -0.98 + i * 0.03, w: 9.7 - i * 0.35, h: 4.25 - i * 0.35, d: 0.05, round: 0.5, color: [mix(home.color, "#ffffff", 0.75), mix(home.color, "#ffffff", 0.2), mix(home.color, "#ffffff", 0.5)][i] }); }
        if this.on_map() { this.build_hall(home); } else { this.build_boxes(home, q); }
        end_model();
    }
    solid_model(key, #{});
    if this.on_map() { this.draw_kept(); }
}
// What stands on the shelves of the map's room: each at its place, on its foot
fn draw_kept() {
    let all = [["books", -1.5, 0], ["plant", 1.5, 0], ["clock", -3.1, 1], ["bottle", -1.9, 1], ["globe", -0.2, 1], ["mug", 1.5, 1], ["vase", -7.4, 0], ["radio", -9.2, 0], ["ball", -11.0, 0], ["candle", -7.4, 1], ["tv", -9.4, 1], ["apple", -11.2, 1], ["globe", 7.6, 0], ["mug", 9.4, 0], ["books", 11.0, 0], ["plant", 7.4, 1], ["clock", 9.0, 1], ["vase", 10.8, 1]];
    let feet = #{ books: 0.94, plant: 0.93, clock: 0.47, bottle: 0.94, globe: 0.95, mug: 0.4, vase: 0.94, radio: 0.44, ball: 0.42, candle: 0.4, tv: 0.88, apple: 0.42 };
    for t in all {
        let name = "thing " + t[0];
        if model(name, 0) { build(t[0], thing(t[0]).colors[0]); end_model(); }
        let size = 0.92;
        solid_model(name, #{ x: t[1], y: [2.62, -0.23][t[2]] + feet[t[0]] * size, z: -0.75, size: size });
    }
}
// The map's room, with everything where it belongs: shelves between the rows of rooms, and a window at each side
fn build_hall(home) {
    let trim = mix(home.color, "#ffffff", 0.82);
    for row in 0..4 {
        let y = [2.5, -0.35][row % 2]; let side = row > 1;
        for s in if side { [-1, 1] } else { [0] } {
            let x = s * 9.2; let w = if side { 5.4 } else { 7.4 };
            solid_block(#{ x: x, y: y, z: -1.0, w: w, h: 0.24, d: 1.0, round: 0.06, color: trim }); solid_block(#{ x: x, y: y - 0.2, z: -1.2, w: w - 0.3, h: 0.2, d: 0.5, color: mix(home.color, home.dark, 0.3) });
            for e in [-1, 1] { solid_block(#{ x: x + e * w * 0.38, y: y - 0.36, z: -1.15, w: 0.22, h: 0.5, d: 0.6, round: 0.05, color: home.dark }); }
        }
    }
}
fn build_boxes(home, q) {
    let kind = home.kind; let line = 0.13;
    let tints = [home.color, mix(home.dark, "#ff8a5a", 0.72), mix(home.color, "#ffd04a", 0.75), mix(home.dark, "#4fc8b8", 0.72)];
    for y in 0..this.high() { for x in 0..this.wide() {
        let z = this.zone_at(x, y); if z == "." { continue; }
        let c = tints[place_in(["a", "b", "c", "d"], z)]; let edge = if kind == "shelf" { "#fffaf2" } else if kind == "case" { mix(c, "#2a1838", 0.35) } else { mix(c, "#ffffff", 0.35) };
        let mx = vx(this.left_edge()) + (x + 0.5) * q; let my = vy(this.top_edge(), 0.0) - (y + 0.5) * q / 0.9781;
        let h = q / 0.9781;
        put_box(mx, my, -0.62, q + 0.01, h + 0.01, 0.1, mix(c, "#2a1838", 0.28));
        // A faint square, so it's plain how much room there is
        solid_block(#{ x: mx, y: my, z: -0.56, w: q * 0.9, h: h * 0.9, d: 0.05, round: 0.02, color: mix(c, "#2a1838", 0.2) });
        if this.zone_at(x - 1, y) != z { solid_block(#{ x: mx - q / 2.0, y: my, z: -0.1, w: line, h: h + line, d: 1.1, round: 0.03, color: edge }); }
        if this.zone_at(x + 1, y) != z { solid_block(#{ x: mx + q / 2.0, y: my, z: -0.1, w: line, h: h + line, d: 1.1, round: 0.03, color: edge }); }
        if this.zone_at(x, y - 1) != z { solid_block(#{ x: mx, y: my + h / 2.0, z: -0.1, w: q + line, h: line, d: 1.1, round: 0.03, color: edge }); }
        if this.zone_at(x, y + 1) != z { solid_block(#{ x: mx, y: my - h / 2.0, z: -0.1, w: q + line, h: line, d: 1.1, round: 0.03, color: edge }); }
        if kind == "case" && this.zone_at(x, y - 1) != z && this.zone_at(x - 1, y) != z { put_ball(mx - q / 2.0, my + h / 2.0, 0.42, 0.3, "gold"); }
    } }
}
fn place_in(list, id) { for i in 0..list.len() { if list[i] == id { return i; } } 0 }

fn draw_thing(i, held) {
    let t = this.things[i]; let p = this.place_of(i); let on = this.picked == i; let z = if t.at == () { -0.6 } else { 0.0 };
    let how = #{};
    if held != () && held.i == i {
        p = [held.x, held.y, this.square()]; z = 2.2;
        glide_from("x" + i, p[0]); glide_from("y" + i, p[1]); glide_from("s" + i, p[2]);
    } else {
        if on { z += 0.7; }
        p = [glide("x" + i, p[0]), glide("y" + i, p[1]), glide("s" + i, p[2])];
    }
    let shake = if this.bump[0] == i && this.bump[1] > 0.0 { sin(this.bump[1] * 50.0) * 0.012 } else { 0.0 };
    let name = "thing " + t.id;
    let c = thing(t.id).colors[t.tint];
    if model(name, t.tint) { build(t.id, c); end_model(); }
    // It swings round the short way
    let roll = glide("r" + i, t.turn * 90.0); if t.turn == 0 && roll > 180.0 { glide_from("r" + i, roll - 360.0); roll -= 360.0; }
    let up = if on { abs(wave(3.2, 0.0)) * 0.006 } else { 0.0 };
    solid_model(name, #{ x: vx(p[0] + shake), y: vy(p[1] - up, z), z: z, size: p[2] * 10.0 * 0.97, roll: roll });
}

fn draw() {
    this.draw_room();
    if this.on_map() { this.draw_trek(); this.draw_talk(); return; }
    let held = this.held();
    for i in 0..this.things.len() { this.draw_thing(i, held); }
    let q = this.square();
    // Where what's held would go, or where the chosen one is
    if held != () { let to = this.held_square(held); if to != () { for c in shape_of(this.things[held.i]) { let x = this.left_edge() + (to[0] + c[0]) * q; let y = this.top_edge() + (to[1] + c[1]) * q; frame_box(x + 0.006, y + 0.006, q - 0.012, q - 0.012); } } }
    this.draw_top();
    if this.trek.screen == "end" {
        let n = this.stars;
        this.draw_trek_end(#{ title: ["", "All put away!", "Neat as a pin!", "Perfect!"][n], good: true, stars: n, goo: "hero", mood: "joy", says: if n == 3 && demo() { "Both wishes came true" } else if n == 3 { "Both wishes, and all by yourself" } else if this.helped > 0 { "Without Help, there can be three" } else { "A wish is another star" } });
    } else {
        draw_button(row_spots()[0], "Turn", if this.picked >= 0 { "button" } else { "off" }, this.picked >= 0);
        draw_button(row_spots()[1], "Help", "off", true);
        draw_button(row_spots()[2], "Done", "good", this.left() == 0);
    }
    this.draw_note(1.0);
    this.draw_talk();
}
fn frame_box(x, y, w, h) { rect(x, y, w, h, 0.012, fade("light", 0.55)); }
fn draw_top() {
    draw_button(#{ x: 0.02, y: 0.015, w: 0.17, h: 0.09 }, "Map", "off", true);
    let name = this.plan.name; rect(0.21, 0.015, 0.56, 0.09, 0.044, "shade"); text(name, 0.49, 0.062, fits(name, 0.5, 0.05), "light");
    let n = this.things.len(); badge("" + (n - this.left()) + "/" + n, 0.79, 0.015, 0.19);
    for i in 0..2 {
        let b = wish_box(i); let ok = this.met[i]; let words = this.wish_words(this.wishes[i], i);
        rect(b[0], b[1], b[2], b[3], 0.025, if ok { "good" } else { "panel" });
        sign(if ok { "check" } else { "star" }, b[0] + 0.014, b[1] + 0.009, 0.034, 0.034, if ok { "light" } else { "gold" });
        text_left(words, b[0] + 0.06, b[1] + 0.028, min(0.034, 1.62 / words.len()), if ok { "light" } else { "ink" });
    }
}

/* ---- A demo: everything goes where it was when the room was made, the largest first ---- */

fn watch_start() { this.trek_away(); }
fn next_press() {
    let next = this.trek_demo(); if next != () { return next; }
    let best = -1; let most = 0;
    for i in 0..this.things.len() { let n = shape_of(this.things[i]).len(); if this.things[i].at == () && n > most { most = n; best = i; } }
    if best < 0 { return #{ act: ["spot", "done"], aim: 1.2 }; }
    let t = this.things[best]; let to = this.plan.things[best]; let cells = cells_of(thing(t.id).cells, to[1]);
    let same = true; for c in shape_of(t) { if !cells.contains(c) { same = false; } }
    if !same { return #{ act: ["spot", if this.picked == best { "turn" } else { "t" + best }], aim: 0.45, rest: 0.3 }; }
    // (What's carried is a little above the finger)
    let from = this.place_of(best); let s = size_of(cells); let q = this.square();
    #{ act: ["pull", from[0], from[1], this.left_edge() + (to[2] + s[0] / 2.0) * q, this.top_edge() + (to[3] + s[1] / 2.0) * q + 0.045], aim: 0.55, rest: 0.4 }
}
