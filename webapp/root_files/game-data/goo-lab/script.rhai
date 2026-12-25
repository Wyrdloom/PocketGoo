// Goo Lab. Everybody there is to find is in content.goos: who they come `from` (two ids with + between, in order of the
// alphabet), how they look, what they say, and the wish a visitor makes for them. The first four come from nobody.
//
// The state has `found` (ids, and the same as a map, `have`, which is quicker to ask), `all` (how many there are), `tried` (pairs that gave nobody), and `on`, the two goos in the lab. The goos on the page of
// the shelves that's open are kept whole in `view`, so nothing has to look through the long list while drawing.

fn theme() { #{ button: "button", panel: "panel", shade: "shade" } }

fn start(puzzle) {
    let game = #{
        found: [], have: #{}, all: content("goos").len(), tried: [], on: [(), ()], turn: 0, bowl: (), mix: -1.0, came: (), out: 0.0, fresh: false,
        kind: "all", page: 0, view: [], dull: [], total: 0, of: 0, stars: [],
        want: (), visitor: 0, lamp: 0, lit: [], misses: 0, glad: 0.0, note: "", note_time: 0.0, gift: "", gift_time: 0.0,
        talk: [], told: [], said: 0, quiet: 0.0
    };
    for g in content("goos") { if g.from.is_empty() { game.found.push(g.id); game.have[g.id] = 1; } }
    game.tally();
    game.turn_to("all", 0);
    game.wish_for();
    game.tell("start");
    game
}

/* ---- Who comes from whom ---- */

fn goo_of(id) { for g in content("goos") { if g.id == id { return g; } } () }
fn pair_of(a, b) { if a < b { a + "+" + b } else { b + "+" + a } }
fn both(pair) { pair.split("+") }
fn made_by(pair) { for g in content("goos") { if g.from.contains(pair) { return g; } } () }

// Everybody not found yet who could be made now, each with the pair that makes them
fn can_come() {
    let all = [];
    for g in content("goos") {
        if (g.id in this.have) { continue; }
        for p in g.from { let two = both(p); if (two[0] in this.have) && (two[1] in this.have) { all.push([g.id, p]); break; } }
    }
    all
}
// Goos who have made everybody they can get a star
fn tally() {
    let open = #{};
    for g in content("goos") { if !(g.id in this.have) { for p in g.from { for id in both(p) { open[id] = 1; } } } }
    this.stars = [];
    for id in this.found { if !(id in open) { this.stars.push(id); } }
}
// How many could still be found with one of them, with whoever is on the shelves now
fn left_with(id) {
    if this.stars.contains(id) { return 0; }
    let n = 0;
    for g in content("goos") {
        if (g.id in this.have) { continue; }
        for p in g.from { let two = both(p); if (two[0] == id && (two[1] in this.have)) || (two[1] == id && (two[0] in this.have)) { n += 1; break; } }
    }
    n
}

/* ---- The shelves ---- */

fn turn_to(kind, page) {
    let list = [];
    let n = 0;
    for g in content("goos") { if kind == "all" || g.kind == kind { n += 1; if (g.id in this.have) { list.push(g); } } }
    this.kind = kind; this.total = list.len(); this.of = n;
    let pages = max((list.len() + 11) / 12, 1);
    this.page = (page + pages) % pages;
    this.view = if list.is_empty() { [] } else { list.extract(this.page * 12, 12) };
    this.fade_tried();
}
fn pages() { max((this.total + 11) / 12, 1) }
// Who has been tried already with the goo that's waiting in the lab
fn fade_tried() {
    this.dull = [];
    let one = if this.came == () && this.on[1] == () { this.on[0] } else { () };
    for g in this.view {
        let dull = false;
        if one != () { let p = pair_of(one.id, g.id); dull = this.tried.contains(p); if !dull { let m = made_by(p); dull = m != () && (m.id in this.have); } }
        this.dull.push(dull);
    }
}
// (index_of would call the function wave for "wave")
fn place_in(list, id) { for i in 0..list.len() { if list[i] == id { return i; } } 0 }
// Opens the shelf page with somebody on it
fn show_goo(id) {
    let list = [];
    let g = goo_of(id);
    let kind = if this.kind == "all" { "all" } else { g.kind };
    for o in content("goos") { if (kind == "all" || o.kind == kind) && (o.id in this.have) { list.push(o.id); } }
    this.turn_to(kind, place_in(list, id) / 12);
}

/* ---- Visitors, and the lamp ---- */

fn wish_for() {
    let all = this.can_come();
    this.lamp = 0; this.lit = [];
    if all.is_empty() { this.want = (); return; }
    // (One of the earliest there are, and another than the last)
    let few = all.extract(0, 5);
    if few.len() > 1 && this.want != () { let but = this.want.id; few = few.filter(|w| w[0] != but); }
    let w = few[random(few.len())];
    let g = goo_of(w[0]);
    this.want = #{ id: g.id, wish: g.wish, pair: w[1] };
    this.visitor = (this.visitor + 1 + random(3)) % content("visitors").len();
}

fn light_lamp() {
    if this.want == () { return; }
    let two = both(this.want.pair);
    // (The rarer of the two first, as it's the harder one to think of)
    if place_in(this.found, two[0]) < place_in(this.found, two[1]) { two = [two[1], two[0]]; }
    this.lamp = min(this.lamp + 1, 2);
    this.lit = two.extract(0, this.lamp);
    this.misses = 0;
    sound("lamp");
    let who = goo_of(this.lit[this.lamp - 1]);
    this.show_goo(who.id);
    this.say_so(if this.lamp == 1 { who.name + " would be a good start." } else if two[0] == two[1] { who.name + ", and then " + who.name + " again!" } else { "And " + who.name + ". Go on, try it!" });
}

/* ---- Mixing ---- */

fn put_in(g) {
    if this.mix >= 0.0 { return; }
    if this.came != () { this.on = [(), ()]; this.came = (); }
    if this.on[0] == () { this.on[0] = g; this.turn = this.left_with(g.id); sound("tap"); this.fade_tried(); return; }
    this.on[1] = g;
    this.mix = 0.0;
    this.note_time = 0.0;
    sound("drop");
}

fn end_mix() {
    this.mix = -1.0;
    let pair = pair_of(this.on[0].id, this.on[1].id);
    let g = made_by(pair);
    if g == () { this.nobody(pair); return; }
    this.came = g; this.out = 0.0;
    this.fresh = !(g.id in this.have);
    burst(lab_x(0.5), lab_y(0.52), g.color, if this.fresh { 34 } else { 10 });
    if !this.fresh { sound("tap"); this.fade_tried(); return; }
    sound("new");
    this.misses = 0;
    this.found.push(g.id); this.have[g.id] = 1;
    burst(lab_x(0.5), lab_y(0.45), "gold", 20);
    this.tally();
    if this.kind != "all" && this.kind != g.kind { this.turn_to("all", 0); }
    this.show_goo(g.id);
    if this.want != () && this.want.id == g.id { this.glad = 2.6; sound("shine"); this.wish_for(); }
    // (A wish that can't be helped along any more, or the last one)
    else if this.want == () { this.wish_for(); }
    this.lamp = 0; this.lit = [];
    let n = this.found.len();
    for gift in content("gifts") { if gift[0] == n { this.gift = gift[1]; this.gift_time = 4.0; sound("gift"); burst(lab_x(0.2), lab_y(0.3), "gold", 20); burst(lab_x(0.8), lab_y(0.3), "gold", 20); } }
    if n == 5 { this.tell("first"); }
    if n == 40 { this.tell("40"); }
    if g.id == "king" || g.id == "smile" { this.tell(g.id); }
    if n == this.all { this.tell("all"); }
}

fn nobody(pair) {
    let a = this.on[0]; let b = this.on[1];
    sound("no");
    let again = this.tried.contains(pair);
    if !again { this.tried.push(pair); if this.tried.len() > 1500 { this.tried.remove(0); } }
    this.misses += 1;
    // The first of the two stays, for somebody else to try. If it has nobody left to meet, it goes too.
    this.on = [a, ()];
    this.fade_tried();
    if this.misses == 5 && this.want != () { this.say_so("The lamp knows a thing or two. Give it a tap."); return; }
    if again { this.say_so(a.name + " and " + b.name + " have met before."); return; }
    // (Somebody who could still be found with it: it looks toward their shelf)
    let to = "";
    for g in content("goos") {
        if (g.id in this.have) { continue; }
        for p in g.from { let two = both(p); if two.contains(a.id) && (two[0] in this.have) && (two[1] in this.have) { to = goo_of(if two[0] == a.id { two[1] } else { two[0] }).kind; } }
        if to != "" { break; }
    }
    if to == "" { this.say_so(a.name + " has nobody new to meet just now."); return; }
    let shelf = ""; for k in content("kinds") { if k[0] == to { shelf = k[1]; } }
    this.say_so([a.name + " shrugs, and looks toward " + shelf + ".", "Not a drop. " + a.name + " peeks at " + shelf + "."][random(2)]);
}

/* ---- What can be pressed ---- */

// How much there is on each side of the view, in views, when it's enough to use, as on a phone held sideways. Then the lab is
// larger and in the left half, with the kinds and the pages under it, and the shelves have the right half to themselves
fn beside() { let b = spare()[0]; if b < 0.75 { 0.0 } else { min(b, 1.2) } }
// How many times as large the lab is, and where a place in it is on the view
// (Worked out in one go, since it's asked for with everything that's drawn: [left, times as large])
fn lab_at() { let b = spare()[0]; if b < 0.75 { return [0.0, 1.0]; } b = min(b, 1.2); [0.01 - b, min(b + 0.48, 1.55)] }
fn zoom() { lab_at()[1] }
fn lab_x(x) { let a = lab_at(); a[0] + x * a[1] }
fn lab_y(y) { y * zoom() }
fn lab_spot(id, x, y, w, h, label) { let a = lab_at(); let z = a[1]; #{ id: id, x: a[0] + x * z, y: y * z, w: w * z, h: h * z, label: label } }

fn tab_box(i) { if beside() == 0.0 { [0.026 + i * 0.1055, 0.805, 0.1, 0.083] } else { let z = zoom(); [lab_x(0.026 + i * 0.1055), 1.245, 0.1 * z, 0.165] } }
fn shelf_box(i) {
    if beside() == 0.0 { return [0.025 + (i % 4) * 0.2385, 0.917 + (i / 4) * 0.203, 0.234, 0.203]; }
    let x = lab_x(1.0) + 0.04; let w = (0.98 + beside() - x) / 4.0;
    [x + (i % 4) * w, 0.02 + (i / 4) * 0.52, w - 0.005, 0.515]
}
// How much larger the goos on the shelves are, and how high on the view the foot of a shelf is
fn shelf_size() { if beside() == 0.0 { 1.0 } else { min(shelf_box(0)[2] / 0.234 * 1.42 / zoom(), 1.6) } }
fn shelf_foot(row) { if beside() == 0.0 { 1.056 + row * 0.203 } else { 0.435 + row * 0.52 } }
fn page_box(side) { if beside() == 0.0 { [if side == 0 { 0.03 } else { 0.77 }, 1.527, 0.2, 0.065] } else { [lab_x(if side == 0 { 0.026 } else { 0.774 }), 1.435, 0.2 * zoom(), 0.145] } }

fn spots() {
    if this.talking() { return talk_spots(); }
    let all = [];
    if this.want != () { all.push(lab_spot("wish", 0.02, 0.02, 0.8, 0.165, this.want.wish + " Ask for another wish")); all.push(lab_spot("lamp", 0.835, 0.025, 0.145, 0.155, "Light the lamp for a hint")); }
    if this.mix < 0.0 && this.on[0] != () { all.push(lab_spot("clear", 0.03, 0.36, 0.94, 0.42, "Clear the lab")); }
    let kinds = content("kinds");
    for i in 0..9 { let b = tab_box(i); all.push(#{ id: "kind" + i, x: b[0], y: b[1], w: b[2], h: b[3], label: kinds[i][1] }); }
    for i in 0..this.view.len() { let b = shelf_box(i); all.push(#{ id: "goo" + i, x: b[0], y: b[1], w: b[2], h: b[3], label: this.view[i].name }); }
    if this.pages() > 1 {
        for side in [0, 1] { let b = page_box(side); all.push(#{ id: ["before", "after"][side], x: b[0], y: b[1], w: b[2], h: b[3], label: ["The page before", "The next page"][side] }); }
    }
    all
}

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id == "wish" { sound("page"); this.wish_for(); return "keep"; }
    if id == "lamp" { this.light_lamp(); return "keep"; }
    if id == "clear" { this.clear(); return "keep"; }
    if id == "before" || id == "after" { sound("page"); this.turn_to(this.kind, this.page + if id == "after" { 1 } else { -1 }); return "keep"; }
    if id.starts_with("kind") { sound("page"); this.turn_to(content("kinds")[parse_int(id.sub_string(4))][0], 0); return "keep"; }
    if id.starts_with("goo") { let i = parse_int(id.sub_string(3)); if i < this.view.len() { this.put_in(this.view[i]); return "keep"; } }
    false
}
fn clear() { if this.mix >= 0.0 { return; } this.on = [(), ()]; this.came = (); sound("page"); this.fade_tried(); }

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    switch key {
        "q" => { sound("page"); this.turn_to(this.kind, this.page - 1); }
        "e" => { sound("page"); this.turn_to(this.kind, this.page + 1); }
        "h" => { this.light_lamp(); }
        "Backspace" => { this.clear(); }
        "1" | "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9" => { sound("page"); this.turn_to(content("kinds")[parse_int(key) - 1][0], 0); }
        _ => return false
    }
    true
}

fn on_frame(seconds) {
    if this.came != () && this.out < 1.0 { this.out = min(this.out + seconds * 2.2, 1.0); }
    if this.talk_frame(seconds) { return true; }
    let busy = this.out < 1.0 && this.came != () || this.note_time > 0.0 || this.glad > 0.0 || this.gift_time > 0.0;
    this.note_frame(seconds);
    if this.glad > 0.0 { this.glad -= seconds; }
    if this.gift_time > 0.0 { this.gift_time -= seconds; }
    if this.mix >= 0.0 {
        let was = this.mix;
        this.mix += seconds;
        if was < 0.35 && this.mix >= 0.35 { sound("stir"); }
        if this.mix >= setting("mix_time") { this.end_mix(); }
        busy = true;
    }
    busy
}

fn finished() { false }
fn status() {
    if this.came != () { return this.came.name + if this.fresh { " is new!" } else { "" }; }
    "" + this.found.len() + " of " + this.all + " goos found"
}
fn share() { "I've found " + this.found.len() + " of " + this.all + " goos in Goo Lab!" }

/* ---- Drawing: places on the view, in the scene ---- */
// The view is 6 wide in the scene, seen almost from the front.

// The middle of what's seen, which is what puts the lab where lab_x and lab_y say it is
fn middle() { let z = zoom(); if z == 1.0 { [0.0, -0.33] } else { [6.0 * (0.5 - lab_x(0.0) - z / 2.0) / z, 4.824 * (1.0 - 1.0 / z) - 0.33] } }
fn wide_of(x) { middle()[0] + (x - 0.5) * 6.0 / zoom() }
fn high_of(y) { middle()[1] + (0.8 - y) * 6.03 / zoom() }

fn solid(form, x, y, z, w, h, d, color, look) {
    let how = #{ x: x, y: y, z: z, w: w, h: h, d: d, color: color, look: look, round: min(min(w, h), d) * 0.3 };
    switch form { "ball" => solid_ball(how), "star" => solid_star(how), _ => solid_block(how) }
}
fn orb(x, y, z, size, color) { put_ball(x, y, z, size, color); }
fn glow_orb(x, y, z, w, h, color) { solid("ball", x, y, z, w, h, w, color, "glow"); }
fn cone(x, y, z, w, h, color, top) { solid_can(#{ x: x, y: y, z: z, w: w, h: h, top: top, round: min(w, h) * 0.12, color: color }); }
fn cone(x, y, z, w, h, color, top, tilt, roll) { solid_can(#{ x: x, y: y, z: z, w: w, h: h, top: top, round: min(w, h) * 0.12, color: color, tilt: tilt, roll: roll }); }
fn leaf(x, y, z, w, h, color, roll) { solid_ball(#{ x: x, y: y, z: z, w: w, h: h, d: w * 0.35, color: color, roll: roll }); }
// A ring of things around a middle: calls back with the way around, in radians
fn around_ring(n, each) { for i in 0..n { each.call(i * 6.2832 / n, i); } }

// What a goo has on it, made of solids, for a goo 1 wide. Its 0 is on the top of the head, but for those of `held_low`
fn build(kind, c) {
    switch kind {
        "flame" => { glow_orb(0, 0.1, 0, 0.42, 0.42, "#ff7a1f"); solid_can(#{ x: 0, y: 0.36, z: 0, w: 0.36, h: 0.5, top: 0, color: "#ff7a1f", look: "glow" }); glow_orb(0, 0.1, 0.12, 0.26, 0.34, c); for s in [-1, 1] { solid_can(#{ x: s * 0.2, y: 0.18, z: 0, w: 0.2, h: 0.34, top: 0, roll: s * -14, color: "#ff9a2e", look: "glow" }); } }
        "drop" => { orb(0, 0.12, 0, 0.32, c); cone(0, 0.32, 0, 0.27, 0.3, c, 0); }
        "sprig" => { solid_stalk(#{ x: 0, y: -0.06, z: 0, w: 0.07, h: 0.26, top: 0.6, color: mix(c, "#2f6a24", 0.4) }); leaf(-0.13, 0.24, 0, 0.17, 0.3, c, -58); leaf(0.13, 0.26, 0, 0.17, 0.3, c, 58); }
        "puff" => { for i in 0..3 { orb(0.1 + i * 0.17, 0.02 + i * 0.1, 0, 0.24 - i * 0.05, c); } }
        "puffs" => { orb(0, 0.1, 0, 0.36, c); orb(-0.24, 0.04, 0, 0.26, c); orb(0.24, 0.05, 0.02, 0.28, c); orb(0.09, 0.32, 0, 0.24, c); orb(-0.08, 0.5, 0, 0.15, c); }
        "cloud" => { orb(0, 0.2, 0, 0.44, c); orb(-0.27, 0.13, 0, 0.32, c); orb(0.28, 0.14, 0, 0.34, c); orb(0.1, 0.12, 0.14, 0.3, c); }
        "rays" => { around_ring(8, |a, i| { let r = 0.62 + (i % 2) * 0.05; solid_can(#{ x: sin(a) * r, y: -0.45 + cos(a) * r, z: -0.18, w: 0.17, h: 0.24, top: 0, roll: a * 57.3, color: c, look: "glow" }); }); }
        "swirls" => { for i in 0..4 { solid_can(#{ x: sin(i * 1.7) * 0.07, y: 0.05 + i * 0.13, z: 0, w: 0.26 + i * 0.15, h: 0.09, round: 0.04, color: c }); } }
        "lily" => { solid_can(#{ x: 0.12, y: 0.0, z: 0.05, w: 0.5, h: 0.05, color: c }); for i in 0..5 { let a = i * 1.2566; leaf(0.12 + sin(a) * 0.09, 0.1, 0.05 + cos(a) * 0.09, 0.11, 0.2, "#ffd1e6", sin(a) * 35); } orb(0.12, 0.12, 0.08, 0.09, "#ffd23d"); }
        "blobs" => { orb(-0.24, 0.0, 0.1, 0.24, c); orb(0.13, 0.05, 0.0, 0.32, c); orb(0.34, -0.12, 0.1, 0.18, c); }
        "bubbles" => { for i in 0..4 { solid("ball", [-0.22, 0.06, 0.28, -0.02][i], [0.1, 0.24, 0.12, 0.48][i], 0, [0.2, 0.28, 0.17, 0.14][i], [0.2, 0.28, 0.17, 0.14][i], [0.2, 0.28, 0.17, 0.14][i], fade(c, 0.6), "jelly"); } }
        "pebbles" => { for i in 0..4 { solid_ball(#{ x: [-0.22, 0.05, 0.27, 0.02][i], y: [-0.02, 0.04, -0.05, 0.2][i], z: 0.02, w: [0.24, 0.32, 0.2, 0.2][i], h: [0.17, 0.2, 0.15, 0.14][i], d: 0.24, color: mix(c, "#ffffff", i * 0.08), look: "rock" }); } }
        "nightcap" => { cone(0, 0.1, 0, 0.56, 0.3, c, 0.6); cone(0.14, 0.3, 0, 0.32, 0.3, c, 0.35, 0, 38); orb(0.32, 0.34, 0.04, 0.16, "#ffffff"); solid_can(#{ x: 0, y: -0.04, z: 0, w: 0.64, h: 0.11, round: 0.05, color: "#ffffff" }); }
        "moon" => { for i in 0..7 { let a = 0.5 + i * 0.36; let s = 0.1 + 0.09 * sin(i * 3.1416 / 6.0); glow_orb(-0.02 - sin(a) * 0.2, 0.28 + cos(a) * 0.22, 0, s, s, c); } }
        "star" => { solid("star", 0, 0.24, 0, 0.5, 0.5, 0.16, c, "plain"); }
        "tailstar" => { solid("star", 0.12, 0.2, 0.05, 0.42, 0.42, 0.14, c, "plain"); for i in 0..4 { glow_orb(-0.08 - i * 0.13, 0.26 + i * 0.09, 0, 0.17 - i * 0.03, 0.12 - i * 0.02, mix(c, "#ffffff", 0.3)); } }
        "orbit" => { around_ring(26, |a, i| { put_ball(sin(a) * 0.74, -0.5 + sin(a) * 0.1, cos(a) * 0.74, 0.1, c); }); orb(0.56, 0.02, 0.2, 0.15, mix(c, "#ffffff", 0.5)); }
        "arch" | "rainbowlet" => { let all = ["#ff5a5a", "#ffb02e", "#ffe23d", "#4fcf6a", "#4fa4ff"]; for k in 0..5 { let r = 0.42 - k * 0.065; for i in 0..13 { let a = -1.57 + i * 0.2618; orb(sin(a) * r, -0.02 + cos(a) * r, -0.05, 0.085, all[k]); } } }
        "curtain" => { for i in 0..7 { solid_stalk(#{ x: (i - 3) * 0.13, y: -0.12 + sin(i * 1.3) * 0.05, z: -0.05, w: 0.11, h: 0.55 + sin(i * 2.1) * 0.12, d: 0.04, top: 0.5, flow: i, color: [c, "#b08cff", "#ff9fe0"][i % 3], look: "glow" }); } }
        "bolt" => { for s in [[0.06, 0.42, 24], [-0.03, 0.24, -42], [-0.02, 0.06, 24]] { solid_block(#{ x: s[0], y: s[1], z: 0, w: 0.11, h: 0.27, d: 0.1, roll: s[2], color: c, look: "glow" }); } }
        "snowcap" => { solid_ball(#{ x: 0, y: -0.08, z: 0, w: 0.72, h: 0.3, d: 0.72, color: c }); orb(0.05, 0.08, 0, 0.3, c); orb(-0.24, -0.08, 0.2, 0.18, c); }
        "peak" => { cone(0, 0.12, 0, 0.62, 0.5, "#8b94a8", 0.12); cone(0, 0.27, 0, 0.3, 0.26, c, 0.12); }
        "crater" => { cone(0, 0.08, 0, 0.72, 0.36, "#5a3630", 0.55); solid_can(#{ x: 0, y: 0.26, z: 0, w: 0.34, h: 0.07, color: c, look: "glow" }); glow_orb(0.12, 0.42, 0, 0.13, 0.13, c); glow_orb(-0.11, 0.5, 0, 0.1, 0.1, "#ffcf4a"); glow_orb(0.2, 0.18, 0.18, 0.1, 0.2, c); }
        "cactus" => { cone(0, 0.18, 0, 0.18, 0.42, c, 0.9); cone(0.17, 0.2, 0, 0.1, 0.2, c, 0.9); orb(0.1, 0.13, 0, 0.1, c); cone(-0.17, 0.27, 0, 0.1, 0.2, c, 0.9); orb(-0.1, 0.2, 0, 0.1, c); orb(0, 0.42, 0, 0.13, "#ff7fa8"); }
        "gem" => { solid_can(#{ x: 0, y: 0.2, z: 0, w: 0.46, h: 0.16, top: 0.6, sides: 6, color: c, look: "jelly" }); solid_can(#{ x: 0, y: 0.0, z: 0, w: 0.46, h: 0.26, top: 0.05, sides: 6, tilt: 180, color: mix(c, "#5a1040", 0.15), look: "jelly" }); glow_orb(-0.1, 0.24, 0.18, 0.07, 0.07, "#ffffff"); }
        "nuts" => { for s in [-1, 1] { solid_can(#{ x: s * 0.52, y: -0.42, z: 0, w: 0.26, h: 0.16, sides: 6, roll: 90, color: c }); } solid_can(#{ x: 0, y: 0.02, z: 0, w: 0.3, h: 0.14, sides: 6, color: c }); }
        "coins" => { for i in 0..5 { solid_can(#{ x: [-0.2, 0.18, 0.0, 0.02, -0.02][i], y: [0.0, 0.0, 0.05, 0.12, 0.19][i], z: [0.08, 0.05, 0, 0, 0][i], w: 0.3, h: 0.075, round: 0.02, turn: i * 9, color: if i % 2 == 0 { c } else { "#ffbf2e" } }); } }
        "layers" => { for i in 0..3 { put_box(-0.24 + i * 0.03, 0.02 + i * 0.12, 0, 0.32 - i * 0.05, 0.11, 0.36, [c, "#b85a34", "#f0b888"][i], 0.03); put_box(0.27 - i * 0.03, 0.0 + i * 0.1, 0, 0.24 - i * 0.04, 0.1, 0.34, ["#b85a34", c, "#8f4028"][i], 0.03); } }
        "icicles" => { for i in 0..5 { solid_can(#{ x: (i - 2) * 0.17, y: 0.1 - abs(i - 2) * 0.05, z: 0, w: 0.17, h: 0.36 - abs(i - 2) * 0.07, top: 0.05, sides: 6, roll: (i - 2) * 13, color: c, look: "jelly" }); } }
        "palm" => { solid_stalk(#{ x: 0, y: -0.05, z: 0, w: 0.12, h: 0.42, top: 0.7, lean_x: 0.06, color: "#a87848" }); for i in 0..7 { let a = i * 0.8976; solid_ball(#{ x: 0.06 + sin(a) * 0.2, y: 0.36, z: cos(a) * 0.2, w: 0.13, h: 0.05, d: 0.46, turn: a * 57.3, tilt: 24, color: c }); } orb(0.1, 0.29, 0.07, 0.09, "#7a4a2c"); }
        "parasol" => { put_rod(0.1, 0.16, 0, 0.045, 0.55, "#ffffff", 0, 10); for i in 0..6 { solid_can(#{ x: 0.15, y: 0.44 - i * 0.002, z: 0, w: 0.74 - i * 0.12, h: 0.1 + i * 0.035, top: 0.35, roll: 10, color: if i % 2 == 0 { c } else { "#ffffff" } }); } }
        "waves" => { for i in 0..3 { solid_ball(#{ x: (i - 1) * 0.26, y: -0.02 + (i % 2) * 0.05, z: 0.02, w: 0.3, h: 0.26, d: 0.3, color: mix(c, "#4fb4ee", 0.3) }); orb((i - 1) * 0.26 + 0.07, 0.11 + (i % 2) * 0.05, 0.05, 0.13, "#ffffff"); } }
        "fall" => { for i in 0..5 { solid_ball(#{ x: (i - 2) * 0.14, y: -0.02, z: 0.1, w: 0.17, h: 0.24 + (i % 2) * 0.09, d: 0.4, color: if i % 2 == 0 { c } else { "#9fdcff" } }); } orb(-0.3, 0.0, 0, 0.16, "#8d93a1"); orb(0.32, 0.0, 0, 0.18, "#8d93a1"); }
        "blades" => { for i in 0..7 { solid_stalk(#{ x: (i - 3) * 0.09, y: -0.09, z: (i % 2) * 0.06, w: 0.1, h: 0.36 - abs(i - 3) * 0.05, top: 0.1, lean_x: (i - 3) * 0.06, color: if i % 2 == 0 { c } else { mix(c, "#2f7a24", 0.3) } }); } }
        "petals" => { around_ring(9, |a, i| { solid_ball(#{ x: sin(a) * 0.56, y: -0.47 + cos(a) * 0.52, z: -0.12, w: 0.27, h: 0.4, d: 0.12, roll: a * 57.3, color: if i % 2 == 0 { c } else { mix(c, "#ff8ac0", 0.12) } }); }); }
        "treetop" => { orb(0, 0.2, 0, 0.56, c); orb(-0.26, 0.1, 0, 0.38, mix(c, "#1f5a28", 0.15)); orb(0.27, 0.11, 0, 0.4, mix(c, "#1f5a28", 0.1)); orb(0.06, 0.38, 0, 0.36, mix(c, "#d8f08a", 0.25)); }
        "trees" => { for i in 0..3 { let x = (i - 1) * 0.31; put_can(x, 0.02, 0, 0.09, 0.2, "#7a5434"); orb(x, 0.22 + (i % 2) * 0.09, 0, 0.32, mix(c, "#cdeb80", i * 0.12)); orb(x + 0.05, 0.36 + (i % 2) * 0.09, 0, 0.2, mix(c, "#cdeb80", 0.2 + i * 0.1)); } }
        "leaves" => { leaf(-0.22, 0.08, 0, 0.2, 0.32, c, -50); leaf(0.03, 0.16, 0, 0.2, 0.34, "#e8502e", 12); leaf(0.26, 0.06, 0, 0.2, 0.3, "#ffd04a", 60); leaf(0.48, -0.42, 0.18, 0.15, 0.25, c, 100); }
        "leafcap" => { around_ring(6, |a, i| { solid_ball(#{ x: sin(a) * 0.17, y: 0.0, z: cos(a) * 0.17, w: 0.17, h: 0.06, d: 0.34, turn: a * 57.3, tilt: 28, color: c }); }); put_can(0, 0.1, 0, 0.07, 0.17, mix(c, "#2f6a24", 0.4)); }
        "stem" => { cone(0.03, 0.09, 0, 0.11, 0.25, "#6b4a2c", 0.7, 0, -12); leaf(0.2, 0.13, 0, 0.17, 0.32, c, 66); }
        "clover" => { put_can(0, 0.04, 0, 0.06, 0.2, "#2f7a44"); for a in [0.785, 2.356, 3.927, 5.498] { solid_ball(#{ x: sin(a) * 0.14, y: 0.27 + cos(a) * 0.14, z: 0, w: 0.25, h: 0.25, d: 0.09, color: c }); } orb(0, 0.27, 0.03, 0.08, "#d8ffc8"); }
        "mushcap" => { solid_ball(#{ x: 0, y: -0.02, z: 0, w: 1.18, h: 0.62, d: 1.0, color: c }); for d in [[-0.3, 0.12, 0.33], [0.03, 0.19, 0.31], [0.34, 0.1, 0.3], [-0.05, 0.02, 0.48], [0.22, -0.04, 0.44]] { solid_ball(#{ x: d[0], y: d[1], z: d[2], w: 0.17, h: 0.13, d: 0.12, color: "#ffffff" }); } }
        "pine" => { for i in 0..3 { cone(0, 0.02 + i * 0.2, 0, 0.74 - i * 0.2, 0.34, mix(c, "#8fe0a0", i * 0.12), 0.1); } orb(-0.2, 0.0, 0.26, 0.12, "#ffffff"); orb(0.15, 0.2, 0.18, 0.1, "#ffffff"); }
        "weeds" => { for i in 0..5 { solid_stalk(#{ x: (i - 2) * 0.13, y: -0.08, z: 0, w: 0.13, h: 0.5 - abs(i - 2) * 0.1, d: 0.05, top: 0.3, lean_x: (i - 2) * 0.05, flow: i * 0.7, color: if i % 2 == 0 { c } else { "#2f7a5a" } }); } }
        "lotus" => { solid_can(#{ x: 0, y: -0.02, z: 0, w: 0.76, h: 0.06, color: "#4aa86a" }); for ring in 0..2 { let n = 8 - ring * 3; for i in 0..n { let a = (i + ring * 0.5) * 6.2832 / n; let r = 0.21 - ring * 0.11; solid_ball(#{ x: sin(a) * r, y: 0.12 + ring * 0.06, z: cos(a) * r, w: 0.15, h: 0.3, d: 0.1, turn: a * 57.3, tilt: 30 - ring * 12, color: if ring == 0 { c } else { "#ffe3f0" } }); } } orb(0, 0.18, 0, 0.12, "#ffd23d"); }
        "rings" => { solid_can(#{ x: 0, y: 0.0, z: 0, w: 0.56, h: 0.14, round: 0.03, color: "#7a4f2e" }); for i in 0..3 { solid_can(#{ x: 0, y: 0.075 + i * 0.004, z: 0, w: 0.48 - i * 0.16, h: 0.02, color: if i % 2 == 0 { c } else { "#c89a64" } }); } leaf(0.32, 0.06, 0, 0.13, 0.24, "#6cc644", 70); }
        "fin" => { solid_can(#{ x: 0, y: 0.08, z: -0.1, w: 0.46, h: 0.42, d: 0.09, top: 0.15, color: c }); solid_ball(#{ x: -0.04, y: 0.05, z: -0.1, w: 0.12, h: 0.5, d: 0.34, tilt: -28, color: c }); }
        "frogeyes" => { for s in [-1, 1] { orb(s * 0.27, 0.0, 0.05, 0.31, c); solid_ball(#{ x: s * 0.27, y: 0.02, z: 0.16, w: 0.2, h: 0.2, d: 0.12, color: "#ffffff" }); orb(s * 0.26, 0.02, 0.21, 0.1, "#22301f"); } }
        "spines" => { for i in 0..5 { solid_can(#{ x: 0, y: 0.06 - i * i * 0.022, z: 0.12 - i * 0.12, w: 0.15, h: 0.24, top: 0, tilt: -i * 14, color: c }); } }
        "bone" => { put_rod(0, 0.1, 0, 0.12, 0.44, c, 0, 78); for s in [-1, 1] { orb(s * 0.23, 0.16 - s * 0.045, 0, 0.15, c); orb(s * 0.23, 0.05 - s * 0.045, 0, 0.15, c); } }
        "beak" => { solid_can(#{ x: 0, y: -0.09, z: 0.06, w: 0.24, h: 0.27, top: 0, tilt: 90, color: c }); }
        "bill" => { solid_ball(#{ x: 0, y: -0.09, z: 0.05, w: 0.38, h: 0.1, d: 0.34, color: c }); solid_ball(#{ x: 0, y: -0.13, z: 0.02, w: 0.32, h: 0.09, d: 0.26, color: mix(c, "#b84a10", 0.25) }); }
        "legs" => { for s in [-1, 1] { for i in 0..4 { solid_ball(#{ x: s * (0.5 + 0.02 * i), y: 0.2 - i * 0.05, z: 0.3 - i * 0.2, w: 0.42, h: 0.1, d: 0.1, roll: s * 36, color: c }); orb(s * (0.68 + 0.02 * i), 0.06 - i * 0.03, 0.3 - i * 0.2, 0.12, mix(c, "#ffffff", 0.2)); } } }
        "claws" => { for s in [-1, 1] { solid_ball(#{ x: s * 0.52, y: 0.32, z: 0.15, w: 0.12, h: 0.3, d: 0.12, roll: s * 30, color: c }); orb(s * 0.62, 0.56, 0.15, 0.27, c); for k in [-1, 1] { solid_can(#{ x: s * 0.62 + k * 0.08, y: 0.73, z: 0.15, w: 0.12, h: 0.2, top: 0.1, roll: k * 14, color: mix(c, "#ffffff", 0.15) }); } } }
        "horns2" => { for s in [-1, 1] { put_rod(s * 0.17, 0.12, 0, 0.07, 0.34, c, 0, s * 12); orb(s * 0.21, 0.31, 0, 0.14, mix(c, "#4a2a18", 0.3)); } }
        "trunk" => { for i in 0..7 { let a = i / 6.0; orb(0, -0.14 - sin(a * 1.9) * 0.3, 0.04 + a * 0.24 + a * a * 0.1, 0.25 - i * 0.017, if i == 6 { mix(c, "#ffffff", 0.2) } else { c }); } for s in [-1, 1] { solid_can(#{ x: s * 0.2, y: -0.24, z: 0.08, w: 0.08, h: 0.24, top: 0.3, tilt: 140, color: "#fffaf0" }); } }
        "mane" => { around_ring(14, |a, i| { put_ball(sin(a) * 0.55, -0.44 + cos(a) * 0.52, -0.1, 0.3, if i % 2 == 0 { c } else { mix(c, "#ffb04a", 0.25) }); }); }
        "maneh" => { for i in 0..5 { orb(0.02 * (i % 2), 0.05 - i * i * 0.02, 0.14 - i * 0.13, 0.22, if i % 2 == 0 { c } else { mix(c, "#ffffff", 0.18) }); } solid_ball(#{ x: 0.05, y: -0.07, z: 0.33, w: 0.16, h: 0.24, d: 0.12, roll: 18, color: c }); }
        "wool" => { around_ring(9, |a, i| { put_ball(sin(a) * 0.5, -0.42 + cos(a) * 0.44, -0.1, 0.34, c); }); orb(0, 0.05, 0.08, 0.32, c); orb(-0.17, -0.02, 0.12, 0.25, c); orb(0.17, -0.02, 0.12, 0.25, c); }
        "snout" => { solid_can(#{ x: 0, y: -0.1, z: 0.03, w: 0.3, h: 0.14, round: 0.05, tilt: 90, color: c }); for s in [-1, 1] { solid_ball(#{ x: s * 0.06, y: -0.1, z: 0.1, w: 0.05, h: 0.09, d: 0.04, color: "#9c4a62" }); } }
        "humps" => { orb(-0.2, -0.02, -0.06, 0.4, c); orb(0.22, -0.02, -0.06, 0.4, c); }
        "spout" => { put_can(0, 0.1, 0, 0.09, 0.26, c); for s in [-1, 0, 1] { orb(s * 0.17, 0.27 - abs(s) * 0.05, 0, 0.17, c); orb(s * 0.27, 0.14, 0, 0.1, c); } }
        "tentacles" => { for i in 0..6 { solid_stalk(#{ x: (i - 2.5) * 0.15, y: -0.22, z: 0.1 - (i % 2) * 0.2, w: 0.09, h: 0.46, top: 1.0, flow: i, color: c }); } }
        "fan" => { for ring in 0..2 { let n = 9 - ring * 2; for i in 0..n { let a = -1.35 + i * 2.7 / (n - 1); let r = 0.82 - ring * 0.2; solid_ball(#{ x: sin(a) * r, y: -0.42 + cos(a) * r, z: -0.3 + ring * 0.06, w: 0.2, h: 0.46, d: 0.05, roll: a * 57.3, color: if ring == 0 { c } else { "#2f9fb8" } }); solid_ball(#{ x: sin(a) * r * 1.1, y: -0.42 + cos(a) * r * 1.1, z: -0.26 + ring * 0.06, w: 0.12, h: 0.14, d: 0.05, color: "#ffd23d" }); solid_ball(#{ x: sin(a) * r * 1.1, y: -0.42 + cos(a) * r * 1.1, z: -0.23 + ring * 0.06, w: 0.06, h: 0.07, d: 0.04, color: "#24408f" }); } } }
        "crust" => { for i in 0..3 { solid_ball(#{ x: (i - 1) * 0.26, y: -0.04 + (i % 2) * 0.04, z: 0, w: 0.36, h: 0.22, d: 0.6, color: c }); } }
        "butter" => { put_box(0.02, 0.05, 0.04, 0.32, 0.13, 0.26, c, 0.03); solid_ball(#{ x: 0.12, y: -0.05, z: 0.22, w: 0.2, h: 0.12, d: 0.16, color: c }); }
        "drips" => { solid_ball(#{ x: 0, y: -0.06, z: 0, w: 0.8, h: 0.26, d: 0.8, color: c, look: "jelly" }); for i in 0..4 { solid_ball(#{ x: [-0.3, -0.1, 0.14, 0.33][i], y: -0.17 - (i % 2) * 0.06, z: 0.28, w: 0.13, h: 0.3, d: 0.12, color: c }); } put_rod(0.14, 0.22, 0, 0.06, 0.4, "#b87a44", 0, 20); orb(0.21, 0.42, 0, 0.15, "#c98a50"); }
        "cherry" => { solid_ball(#{ x: 0, y: -0.02, z: 0, w: 0.7, h: 0.22, d: 0.66, color: "#fffaf4" }); orb(0, 0.12, 0, 0.23, c); put_rod(0.04, 0.28, 0, 0.025, 0.2, "#5a8f3a", 0, -20); }
        "candles" => { solid_ball(#{ x: 0, y: -0.04, z: 0, w: 0.74, h: 0.2, d: 0.66, color: "#fffaf4" }); for i in 0..3 { let x = (i - 1) * 0.2; put_can(x, 0.14, 0.06, 0.06, 0.24, ["#ff6a8a", "#5fb8ff", "#8fd86a"][i]); glow_orb(x, 0.31, 0.06, 0.08, 0.13, c); } }
        "sprinkles" => { for i in 0..11 { let a = i * 2.399; let r = 0.09 + i * 0.028; put_rod(sin(a) * r, 0.02 - r * r * 0.9, cos(a) * r, 0.045, 0.14, ["#ffffff", "#ffe23d", "#5fc8ff", "#9ff08a"][i % 4], 0, i * 47); } }
        "lid" => { solid_can(#{ x: 0, y: 0.04, z: 0, w: 0.56, h: 0.16, round: 0.04, color: c }); solid_can(#{ x: 0, y: 0.13, z: 0, w: 0.44, h: 0.04, color: mix(c, "#ffffff", 0.35) }); }
        "scoop" => { orb(0, 0.15, 0, 0.6, c); orb(-0.17, -0.03, 0.2, 0.2, c); orb(0.14, -0.05, 0.24, 0.17, c); solid_can(#{ x: 0.2, y: 0.42, z: -0.05, w: 0.1, h: 0.36, roll: 24, color: "#c98a4a" }); orb(-0.04, 0.47, 0.04, 0.15, "#e83a50"); }
        "straw" => { put_rod(0.1, 0.2, 0, 0.08, 0.5, c, 0, 12); solid_can(#{ x: -0.2, y: 0.04, z: 0.08, w: 0.34, h: 0.06, tilt: 74, color: "#ffc04a" }); solid_can(#{ x: -0.2, y: 0.045, z: 0.12, w: 0.26, h: 0.03, tilt: 74, color: "#fff0b8" }); }
        "steamlet" => { for i in 0..3 { solid_stalk(#{ x: (i - 1) * 0.19, y: 0.04, z: 0, w: 0.08, h: 0.36 + (i % 2) * 0.1, top: 0.3, flow: i * 2.0, color: fade(c, 0.75) }); } }
        "yolk" => { solid_ball(#{ x: 0, y: -0.02, z: 0.02, w: 0.56, h: 0.4, d: 0.56, color: c }); solid_ball(#{ x: -0.12, y: 0.11, z: 0.12, w: 0.13, h: 0.08, d: 0.1, color: "#fff4c0" }); }
        "marsh" => { for i in 0..3 { solid_can(#{ x: [-0.17, 0.13, -0.02][i], y: [0.04, 0.05, 0.2][i], z: 0.03, w: 0.22, h: 0.18, round: 0.06, roll: [12, -16, 5][i], color: c }); } }
        "stickup" => { put_rod(0, 0.16, 0, 0.08, 0.5, c, 0, 0); solid_block(#{ x: 0.13, y: 0.1, z: 0, w: 0.22, h: 0.13, d: 0.05, roll: 20, color: "#6fd0ff" }); solid_block(#{ x: -0.13, y: 0.1, z: 0, w: 0.22, h: 0.13, d: 0.05, roll: -20, color: "#6fd0ff" }); }
        "tire" => { around_ring(16, |a, i| { solid_block(#{ x: sin(a) * 0.6, y: -0.5 + cos(a) * 0.6, z: -0.06, w: 0.25, h: 0.17, d: 0.3, round: 0.04, roll: a * 57.3, color: c }); }); }
        "wheels" => { for s in [-1, 1] { solid_can(#{ x: s * 0.36, y: 0.13, z: 0.42, w: 0.34, h: 0.1, tilt: 90, color: c }); solid_can(#{ x: s * 0.36, y: 0.13, z: 0.48, w: 0.14, h: 0.06, tilt: 90, color: "#f0c890" }); } }
        "sail" => { put_can(0, 0.24, 0, 0.055, 0.62, "#8a5a34"); solid_block(#{ x: 0.17, y: 0.28, z: 0, w: 0.3, h: 0.36, d: 0.04, round: 0.02, roll: 4, color: c }); solid_block(#{ x: -0.13, y: 0.24, z: 0, w: 0.2, h: 0.27, d: 0.04, round: 0.02, roll: -6, color: c }); solid_block(#{ x: 0.08, y: 0.57, z: 0, w: 0.17, h: 0.09, d: 0.03, color: "#ff5a5a" }); }
        "roof" => { for s in [-1, 1] { solid_block(#{ x: s * 0.27, y: 0.1, z: 0, w: 0.72, h: 0.11, d: 0.84, round: 0.03, roll: s * 34, color: c }); } solid_block(#{ x: 0.3, y: 0.26, z: -0.12, w: 0.15, h: 0.32, d: 0.15, color: "#b8553f" }); }
        "roofs" => { for i in 0..3 { let x = (i - 1) * 0.34; let y = (i % 2) * 0.14; put_box(x, y, 0, 0.26, 0.2, 0.26, ["#fff0d8", "#ffd8c8", "#e8f4d8"][i], 0.02); solid_can(#{ x: x, y: y + 0.21, z: 0, w: 0.44, h: 0.25, top: 0, color: ["#5a8fd0", "#e0604a", "#58a86a"][i] }); } }
        "towers" => { for i in 0..3 { let x = (i - 1) * 0.36; let up = (i % 2) * 0.12; solid_can(#{ x: x, y: 0.04 + up, z: 0, w: 0.25, h: 0.36, color: c }); for k in 0..4 { let a = 0.785 + k * 1.571; put_box(x + sin(a) * 0.1, 0.26 + up, cos(a) * 0.1, 0.07, 0.09, 0.07, mix(c, "#ffffff", 0.2)); } } put_can(0, 0.52, 0, 0.03, 0.36, "#ffffff"); solid_block(#{ x: 0.12, y: 0.62, z: 0, w: 0.22, h: 0.13, d: 0.03, color: "#ff5a6a" }); }
        "notes" => { for i in 0..2 { let x = -0.2 + i * 0.42; let y = 0.14 + i * 0.13; solid_ball(#{ x: x, y: y, z: 0, w: 0.17, h: 0.13, d: 0.1, roll: 20, color: c }); put_can(x + 0.07, y + 0.16, 0, 0.035, 0.32, c); solid_block(#{ x: x + 0.13, y: y + 0.29, z: 0, w: 0.15, h: 0.06, d: 0.04, roll: -24, color: c }); } }
        "shade2" => { cone(0, 0.14, 0, 0.66, 0.36, c, 0.58); orb(0, 0.36, 0, 0.09, "#ffd23d"); glow_orb(0, -0.05, 0, 0.4, 0.16, "#fff6c8"); }
        "beacon" => { solid_can(#{ x: 0, y: 0.02, z: 0, w: 0.44, h: 0.07, color: "#4a4f6a" }); solid_can(#{ x: 0, y: 0.17, z: 0, w: 0.27, h: 0.24, color: c, look: "glow" }); solid_can(#{ x: 0, y: 0.36, z: 0, w: 0.42, h: 0.18, top: 0, color: "#e0443c" }); for s in [-1, 1] { solid_can(#{ x: s * 0.42, y: 0.17, z: 0, w: 0.34, h: 0.56, top: 0.15, roll: s * -90, color: fade(c, 0.35), look: "jelly" }); } }
        "scope" => { solid_can(#{ x: 0.08, y: 0.17, z: 0.1, w: 0.24, h: 0.42, top: 0.75, tilt: 0, roll: 56, color: c }); solid_can(#{ x: 0.26, y: 0.29, z: 0.1, w: 0.29, h: 0.07, roll: 56, color: "#fff0b8" }); solid_can(#{ x: 0.3, y: 0.32, z: 0.1, w: 0.2, h: 0.04, roll: 56, color: "#8fd8ff", look: "glow" }); }
        "frame" => { around_ring(18, |a, i| { put_ball(sin(a) * 0.52, -0.55 + cos(a) * 0.6, -0.06, 0.15, c); }); orb(0, 0.12, 0, 0.2, c); }
        "caps" => { solid_can(#{ x: 0, y: 0.03, z: 0, w: 0.78, h: 0.12, round: 0.03, color: c }); orb(0, 0.12, 0, 0.13, c); }
        "bells" => { for s in [-1, 1] { solid_ball(#{ x: s * 0.24, y: 0.06, z: 0, w: 0.32, h: 0.24, d: 0.32, roll: s * 28, color: c }); } put_rod(0, 0.22, 0, 0.05, 0.26, "#6a5a4a", 0, 24); orb(0.06, 0.34, 0, 0.1, "#6a5a4a"); }
        "poles" => { for s in [-1, 1] { put_can(s * 0.24, 0.1, 0, 0.21, 0.3, c); put_can(s * 0.24, 0.3, 0, 0.21, 0.13, "#f4f7fb"); } }
        "aerial" => { put_can(0, 0.12, 0, 0.05, 0.28, "#6d7a8c"); glow_orb(0, 0.29, 0, 0.14, 0.14, c); for s in [-1, 1] { solid_can(#{ x: s * 0.5, y: -0.5, z: 0, w: 0.24, h: 0.13, roll: 90, color: "#6d7a8c" }); } }
        "knob" => { around_ring(8, |a, i| { put_ball(sin(a) * 0.1, 0.12 + cos(a) * 0.1, 0, 0.085, c); }); solid_ball(#{ x: 0, y: -1.0, z: 0.12, w: 0.26, h: 0.2, d: 0.26, color: mix(c, "#8a5a10", 0.4) }); }
        "chimney" => { put_can(0, 0.12, 0, 0.21, 0.3, c); put_can(0, 0.28, 0, 0.32, 0.09, c); for i in 0..3 { orb(0.08 + i * 0.15, 0.42 + i * 0.08, 0, 0.2 - i * 0.03, "#ffffff"); } }
        "nose" => { cone(0, 0.12, 0, 0.5, 0.42, c, 0); for s in [-1, 1] { solid_block(#{ x: s * 0.46, y: -1.05, z: 0, w: 0.2, h: 0.36, d: 0.08, round: 0.03, roll: s * -18, color: c }); } glow_orb(0, -1.3, 0, 0.32, 0.3, "#ffb02e"); }
        "carrot" => { solid_can(#{ x: 0, y: -0.06, z: 0.12, w: 0.14, h: 0.4, top: 0, tilt: 90, color: c }); }
        "bigballoon" => { solid_ball(#{ x: 0, y: 0.68, z: 0, w: 0.86, h: 0.92, d: 0.86, color: c }); for s in [-1, 0, 1] { solid_ball(#{ x: s * 0.2, y: 0.68, z: 0.05, w: 0.17, h: 0.9, d: 0.86 - abs(s) * 0.1, color: "#ffe27a" }); } for s in [-1, 1] { put_rod(s * 0.24, 0.13, 0, 0.03, 0.36, "#8a6238", 0, s * 12); } }
        "brolly" => { put_can(0, 0.2, 0, 0.05, 0.5, "#6a4a3a"); solid_can(#{ x: 0, y: 0.46, z: 0, w: 1.0, h: 0.3, top: 0.12, round: 0.06, color: c }); for i in 0..5 { orb((i - 2) * 0.2, 0.33, 0.36 - abs(i - 2) * 0.09, 0.11, "#ffffff"); } orb(0, 0.65, 0, 0.09, "#ffffff"); }
        "arch2" => { for i in 0..9 { let a = -1.3 + i * 0.325; solid_block(#{ x: sin(a) * 0.52, y: -0.24 + cos(a) * 0.42, z: 0.06, w: 0.2, h: 0.08, d: 0.4, round: 0.02, roll: a * 40, color: if i % 2 == 0 { c } else { "#c89a64" } }); } for s in [-1, 1] { put_can(s * 0.52, 0.08, 0.2, 0.07, 0.36, c); } }
        "periscope" => { put_can(0.06, 0.18, 0, 0.12, 0.42, c); solid_can(#{ x: 0.06, y: 0.39, z: 0.1, w: 0.17, h: 0.26, tilt: 90, color: c }); solid_can(#{ x: 0.06, y: 0.39, z: 0.24, w: 0.12, h: 0.03, tilt: 90, color: "#8fe0ff", look: "glow" }); put_box(-0.12, 0.02, 0, 0.5, 0.12, 0.3, c, 0.05); }
        "sparks" => { for b in [[-0.3, 0.3, "#ffd23d"], [0.12, 0.46, "#ff6fa8"], [0.42, 0.16, "#6fe0ff"]] { for i in 0..8 { let a = i * 0.7854; let r = 0.14; glow_orb(b[0] + sin(a) * r, b[1] + cos(a) * r, 0, 0.06, 0.06, b[2]); } glow_orb(b[0], b[1], 0, 0.08, 0.08, "#ffffff"); } }
        "zzz" => { for i in 0..3 { let s = 0.1 + i * 0.045; let x = 0.12 + i * 0.17; let y = 0.12 + i * 0.17; put_box(x, y + s * 0.8, 0, s * 1.5, s * 0.36, 0.05, c); put_box(x, y - s * 0.8, 0, s * 1.5, s * 0.36, 0.05, c); solid_block(#{ x: x, y: y, z: 0, w: s * 1.9, h: s * 0.34, d: 0.05, roll: 46, color: c }); } }
        "sheet" => { for i in 0..5 { orb((i - 2) * 0.2, -0.92, 0.1, 0.24, c); } for s in [-1, 1] { solid_ball(#{ x: s * 0.52, y: -0.4, z: 0.12, w: 0.2, h: 0.32, d: 0.2, roll: s * 46, color: c }); } }
        "heart" => { for s in [-1, 1] { solid_ball(#{ x: s * 0.095, y: 0.3, z: 0, w: 0.25, h: 0.36, d: 0.18, roll: s * 38, color: c }); } }
        "rosebud" => { for i in 0..5 { let a = i * 1.2566; solid_ball(#{ x: sin(a) * 0.15, y: 0.14, z: cos(a) * 0.15, w: 0.27, h: 0.32, d: 0.14, turn: a * 57.3, tilt: 16, color: mix(c, "#ffffff", (i % 2) * 0.1) }); } orb(0, 0.23, 0, 0.21, mix(c, "#7a0f24", 0.25)); leaf(-0.29, 0.02, 0, 0.14, 0.28, "#4fa04a", -70); leaf(0.29, 0.02, 0, 0.14, 0.28, "#4fa04a", 70); }
        "flowerlet" => { for i in 0..6 { let a = i * 1.0472; solid_ball(#{ x: 0.14 + sin(a) * 0.1, y: 0.1 + cos(a) * 0.1, z: 0.05, w: 0.12, h: 0.12, d: 0.07, color: c }); } orb(0.14, 0.1, 0.09, 0.09, "#ffd23d"); }
        "turban" => { solid_ball(#{ x: 0, y: 0.03, z: 0, w: 0.68, h: 0.32, d: 0.64, color: "#ffffff" }); solid_ball(#{ x: 0, y: 0.13, z: 0, w: 0.5, h: 0.28, d: 0.5, color: "#e8f0ff" }); orb(0, 0.08, 0.31, 0.13, "#e83a6a"); leaf(0, 0.36, 0.1, 0.12, 0.34, c, -8); }
        "saucer" => { solid_ball(#{ x: 0, y: -0.86, z: 0, w: 1.45, h: 0.26, d: 1.3, color: c }); for i in 0..5 { glow_orb((i - 2) * 0.28, -0.88, 0.56 - abs(i - 2) * 0.07, 0.11, 0.09, ["#ff6f8f", "#ffe23d", "#6fe0ff", "#ffe23d", "#ff6f8f"][i]); } }
        "bulb" => { glow_orb(0, 0.32, 0, 0.42, 0.44, c); put_can(0, 0.08, 0, 0.2, 0.16, "#8a94a8"); for i in 0..5 { let a = -1.2 + i * 0.6; solid_block(#{ x: sin(a) * 0.36, y: 0.32 + cos(a) * 0.36, z: 0, w: 0.035, h: 0.13, d: 0.035, roll: a * 57.3, color: c, look: "glow" }); } }
        _ => { orb(0, 0.1, 0, 0.2, c); }
    }
}
// Some are on the face, and some at the foot, rather than on top of the head
fn anchor(kind) { switch kind { "beak" | "bill" | "trunk" | "snout" | "carrot" => 0.5, "wheels" | "legs" | "claws" | "tentacles" => 0.0, _ => 0.95 } }

// How far up what's on top of a goo goes, so it's drawn small enough for its shelf
fn reach(g) {
    let up = switch g.top { () => 0.0, "bigballoon" => 1.15, "flame" | "brolly" | "towers" | "sail" | "bulb" | "notes" | "sparks" | "tailstar" => 0.68, "swirls" | "heart" | "star" | "bubbles" | "puffs" | "straw" | "zzz" | "scoop" | "crater" | "pine" | "treetop" | "trees" | "beacon" | "palm" | "parasol" | "candles" | "steamlet" | "drips" | "bolt" => 0.52, "beak" | "bill" | "trunk" | "snout" | "carrot" | "wheels" | "legs" | "claws" | "tentacles" | "tire" | "saucer" => 0.05, _ => 0.36 };
    for w in g.wears ?? [] { up = max(up, switch w { "balloon" => 0.95, "bunny_ears" | "unicorn_horn" | "party_hat" | "wizard_hat" | "top_hat" => 0.6, "antennae" | "chef_hat" | "crown" | "beanie" => 0.4, _ => 0.0 }); }
    up
}

// A goo as it is in the list, standing at a place, `size` wide. `slot` is a place in the lab or on a shelf, and `more` can
// change how it's drawn
fn draw_one(g, slot, x, y, z, size, more) {
    let w = (g.w ?? 1.0) * size; let h = (g.h ?? 1.0) * size;
    let how = #{ name: slot + g.id, x: x, y: y, z: z, w: w, h: h, color: g.color, mood: g.mood, loose: 0.35, clear: 0.45, wears: g.wears ?? [] };
    if g.marks != () { how.marks = g.marks; how.mark = g.mark; }
    if g.eyes != () { how.eyes = g.eyes; }
    if g.glow != () { how.glow = g.glow; }
    how += more;
    solid_goo(how);
    if g.top == () { return; }
    // (One model for each place, made again when somebody else stands there)
    let number = 0; for l in g.id { number = number * 31 % 1000003 + l.to_int(); }
    if model(slot, number) { build(g.top, g.tint); end_model(); }
    let part = anchor(g.top);
    solid_model(slot, #{ x: x, y: y + h * part, z: z + if part == 0.5 { w * 0.44 } else { 0.0 }, size: w, turn: more.turn ?? 0.0 });
}

/* ---- The room ---- */

fn draw_room() {
    let at = middle(); let wide = beside() > 0.0;
    camera_flat(at[0], at[1] + 1.2, 14, at[0], at[1], 0, 6.0 / zoom());
    sunlight(-0.3, 0.2, 1.0, 1);
    let n = this.found.len();
    if model("room", (beside() * 100.0).to_int()) {
        put_box(0, 0, -2.6, 30, 30, 0.4, "wall");
        // Panels on the wall, up to the counter
        for i in -4..5 { put_box(i * 1.5, 2.6, -2.38, 1.36, 4.9, 0.1, "wall2", 0.05); }
        // The counter, with a metal edge
        put_box(0, -0.18, -0.4, 30, 0.62, 2.6, "counter", 0.08);
        // Behind the shelves
        put_box(0, -8.2, -0.2, 30, 15.7, 0.3, "floor");
        // (Held sideways, the shelves are a cabinet that stands in front of the counter, from the floor up)
        let one = shelf_box(0); let last = shelf_box(3); let left = wide_of(one[0]); let right = wide_of(last[0] + last[2]);
        let x = if wide { (left + right) / 2.0 } else { 0.0 }; let w = if wide { right - left } else { 5.86 }; let front = shelf_front();
        if wide {
            put_box(x, high_of(0.8), 1.0, w + 0.16, 7.0, 0.1, "floor");
            for s in [-1, 1] { put_box(x + s * (w / 2.0 + 0.06), high_of(0.8), 1.9, 0.12, 7.0, 1.8, "ledge", 0.04); }
        }
        for r in 0..3 { let y = high_of(shelf_foot(r)) + front * 0.086; put_box(x, y - 0.05, front + 0.75, w, 0.1, 1.5, "ledge", 0.04); put_box(x, y - 0.17, front + 1.5, w, 0.27, 0.06, "#f3f7ff", 0.03); }
        // The bowl's stand, and two round plates with a tube to it
        stand_can(0, 0.13, 0, 1.0, 0.16, 0.8, "metal"); stand_can(0, 0.27, 0, 0.5, 0.12, 1.0, "metal");
        for s in [-1, 1] {
            stand_can(s * 2.0, 0.13, 0, 1.3, 0.1, 0.94, "metal"); stand_can(s * 2.0, 0.23, 0, 1.1, 0.05, 1.0, "#dfe8ff");
            put_lamp(s * 2.0 + s * 0.5, 0.19, 0.42, 0.1, "button");
            put_rod(s * 1.05, 0.24, -0.1, 0.13, 0.9, "metal", 0, 90);
        }
        end_model();
    }
    solid_model("room", #{});
    if model("gifts", n) { for g in content("gifts") { if n >= g[0] { build_gift(g[2]); } } end_model(); }
    solid_model("gifts", #{});
    if n >= 142 { let a = wave(3.0, 0.0); for i in 0..3 { solid_block(#{ x: 2.7 + sin(i * 2.1 + a * 3.0) * 0.08, y: 2.2 + cos(i * 2.1 + a * 2.0) * 0.08, z: -1.85, w: 0.025, h: 0.26, d: 0.03, roll: i * 60 + a * 80, color: "#ff9ff0", look: "glow" }); } }
}

// What the lab gets as more are found, on the wall and the counter behind the bowl
fn build_gift(kind) {
    switch kind {
        "plant" => { stand_can(-2.72, 0.13, -1.3, 0.42, 0.4, 1.25, "#ff9a5a"); for i in 0..7 { solid_stalk(#{ x: -2.72, y: 0.5, z: -1.3, w: 0.16, h: 0.9 - abs(i - 3) * 0.14, d: 0.05, top: 0.3, lean_x: (i - 3) * 0.17, color: ["#4fae6a", "#7cd07a"][i % 2] }); } }
        "window" => { put_box(-1.85, 2.35, -2.3, 1.5, 1.1, 0.1, "#dfe8ff", 0.06); put_box(-1.85, 2.35, -2.26, 1.32, 0.92, 0.1, "#26317a"); put_lamp(-1.5, 2.55, -2.2, 0.28, "#fff3c0"); for i in 0..6 { put_lamp(-2.35 + luck(i) * 0.8, 2.05 + luck(i + 9) * 0.65, -2.2, 0.05, "#ffffff"); } put_box(-1.85, 2.35, -2.16, 0.06, 1.0, 0.05, "#dfe8ff"); put_box(-1.85, 2.35, -2.16, 1.4, 0.06, 0.05, "#dfe8ff"); put_box(-1.85, 1.77, -2.1, 1.7, 0.09, 0.4, "#dfe8ff", 0.03); }
        "bottles" => { put_box(2.1, 1.8, -2.0, 1.75, 0.08, 0.5, "ledge", 0.03); for i in 0..4 { let x = 1.42 + i * 0.29; let c = ["#ff6f8f", "#ffc83d", "#5fd68a", "#5fb8ff"][i]; solid_ball(#{ x: x, y: 1.96, z: -2.0, w: 0.25, h: 0.25 + (i % 2) * 0.09, d: 0.25, color: c, look: "jelly" }); put_can(x, 2.15, -2.0, 0.09, 0.17, "#e8f4ff"); orb(x, 2.26, -2.0, 0.09, "#c98a50"); } }
        "lights" => { for i in 0..13 { let x = -2.9 + i * 0.483; let y = 3.12 - sin((i % 4) * 0.785) * 0.2; put_lamp(x, y, -1.9, 0.13, ["#ffd23d", "#ff7fa8", "#7fe0ff", "#9ff08a"][i % 4]); } }
        "clock" => { solid_can(#{ x: 1.3, y: 2.6, z: -2.2, w: 0.68, h: 0.12, tilt: 90, color: "button" }); solid_can(#{ x: 1.3, y: 2.6, z: -2.12, w: 0.56, h: 0.06, tilt: 90, color: "#ffffff" }); solid_block(#{ x: 1.3, y: 2.69, z: -2.06, w: 0.05, h: 0.2, d: 0.03, color: "ink" }); solid_block(#{ x: 1.37, y: 2.58, z: -2.06, w: 0.17, h: 0.05, d: 0.03, roll: -20, color: "ink" }); }
        "globe" => { stand_can(2.72, 0.13, -1.3, 0.4, 0.08, 1.0, "gold"); put_can(2.72, 0.28, -1.3, 0.07, 0.2, "gold"); orb(2.72, 0.66, -1.3, 0.62, "#4fa8f0"); for p in [[2.6, 0.74, -1.03, 0.26], [2.86, 0.58, -1.04, 0.22], [2.7, 0.92, -1.17, 0.18]] { solid_ball(#{ x: p[0], y: p[1], z: p[2], w: p[3], h: p[3] * 0.8, d: 0.1, color: "#6cc86a" }); } }
        "pipes" => { put_rod(-2.86, 1.9, -2.1, 0.15, 4.4, "#e08a5a", 0, 0); put_rod(-1.86, 1.66, -2.15, 0.12, 2.0, "#e08a5a", 0, 90); put_rod(-0.9, 2.5, -2.15, 0.12, 1.7, "#e08a5a", 0, 0); for y in [1.66, 3.3] { orb(-0.9, y, -2.15, 0.19, "#c8703f"); } solid_can(#{ x: -0.9, y: 2.3, z: -2.02, w: 0.32, h: 0.08, tilt: 90, color: "#ffe9c8" }); solid_block(#{ x: -0.87, y: 2.33, z: -1.96, w: 0.03, h: 0.13, d: 0.02, roll: 40, color: "bad" }); }
        "scope" => { put_rod(1.42, 0.55, -1.7, 0.07, 0.9, "metal", 0, -14); put_rod(1.14, 0.55, -1.7, 0.07, 0.9, "metal", 0, 14); solid_can(#{ x: 1.28, y: 1.08, z: -1.6, w: 0.24, h: 0.8, top: 1.35, roll: 50, color: "#ff8fb8" }); solid_can(#{ x: 1.6, y: 1.35, z: -1.6, w: 0.37, h: 0.1, roll: 50, color: "gold" }); solid_can(#{ x: 0.95, y: 0.81, z: -1.6, w: 0.26, h: 0.08, roll: 50, color: "gold" }); }
        "zap" => { stand_can(2.7, 1.84, -1.9, 0.26, 0.13, 0.7, "ink"); solid_ball(#{ x: 2.7, y: 2.2, z: -1.9, size: 0.52, color: fade("#c9a4ff", 0.4), look: "jelly" }); put_lamp(2.7, 2.2, -1.9, 0.12, "#ff9ff0"); }
        "painting" => { put_box(2.35, 2.68, -2.25, 0.92, 0.76, 0.1, "gold", 0.05); put_box(2.35, 2.68, -2.2, 0.76, 0.6, 0.08, "#8fd8ff"); put_box(2.35, 2.48, -2.15, 0.74, 0.2, 0.04, "#7cc86a"); orb(2.31, 2.64, -2.12, 0.28, "gloom"); for s in [-1, 1] { solid_ball(#{ x: 2.31 + s * 0.05, y: 2.68, z: -1.98, w: 0.04, h: 0.07, d: 0.03, color: "ink" }); } solid_can(#{ x: 2.31, y: 2.81, z: -2.1, w: 0.17, h: 0.09, top: 1.3, sides: 6, color: "gold" }); }
        "player" => { stand_box(-1.15, 0.13, -1.6, 0.62, 0.22, 0.6, "#c8553f"); solid_can(#{ x: -1.15, y: 0.38, z: -1.6, w: 0.5, h: 0.05, color: "ink" }); solid_can(#{ x: -1.28, y: 0.85, z: -1.7, w: 0.2, h: 0.6, top: 2.7, tilt: 20, roll: -20, color: "gold" }); }
        "cup" => { stand_can(0.0, 1.62, -2.0, 0.44, 0.1, 0.9, "gold"); put_can(0.0, 1.8, -2.0, 0.1, 0.28, "gold"); solid_can(#{ x: 0.0, y: 2.14, z: -2.0, w: 0.34, h: 0.46, top: 1.6, round: 0.05, color: "gold" }); solid("star", 0.0, 2.2, -1.72, 0.26, 0.26, 0.06, "#ffffff", "glow"); put_box(0.0, 1.57, -2.0, 0.9, 0.08, 0.5, "ledge", 0.03); }
        _ => {}
    }
}

/* ---- Drawing ---- */

// (The shelves stand further to the front when they're beside the lab)
fn shelf_front() { if beside() == 0.0 { 0.0 } else { 1.25 } }
fn draw_shelf() {
    let front = shelf_front(); let large = shelf_size();
    let across = []; for i in 0..4 { let b = shelf_box(i); across.push(wide_of(b[0] + b[2] / 2.0)); }
    let down = []; for r in 0..3 { down.push(high_of(shelf_foot(r)) + front * 0.086); }
    for i in 0..this.view.len() {
        let g = this.view[i];
        let x = across[i % 4];
        let y = down[i / 4];
        let lit = this.lit.contains(g.id);
        let more = #{};
        if this.on[0] != () && this.mix < 0.0 && this.came == () { more.look_y = -0.7; more.look_x = -x * 0.25; }
        if lit { more.mood = "joy"; more.loose = 1.0; }
        draw_one(g, "s" + i, x, y + if lit { abs(wave(5.0, 0.0)) * 0.12 } else { 0.0 }, front + 0.75, min(0.69, 0.93 / ((g.h ?? 1.0) + reach(g))) * large, more);
    }
}
fn draw_plates() {
    let first = shelf_box(0); let step = shelf_box(1)[0] - first[0]; let w = first[2]; let z = zoom();
    let k = if z == 1.0 { 1.0 } else { w / 0.234 };
    let down = []; for r in 0..3 { down.push(shelf_foot(r) + 0.037 * z); }
    for i in 0..this.view.len() {
        let g = this.view[i];
        let left = first[0] + i % 4 * step; let mid = left + w / 2.0;
        let y = down[i / 4];
        let star = this.stars.contains(g.id);
        if this.lit.contains(g.id) { rect(left + 0.008, y - 0.021 * k, w - 0.016, 0.044 * k, 0.02 * k, "button"); }
        let room = w - if star { 0.055 * k } else { 0.012 };
        text(g.name, mid + if star { 0.017 * k } else { 0.0 }, y + 0.001, min(0.037 * k, room * 1.72 / max(g.name.len(), 1)), if this.lit.contains(g.id) { "light" } else if this.dull[i] == true { "pale" } else { "ink" });
        if star { sign("star", left + 0.006, y - 0.019 * k, 0.036 * k, 0.036 * k, "gold"); }
    }
}

fn draw_lab() {
    let whole = setting("mix_time");
    let going = this.mix >= 0.0;
    let part = if going { limit(this.mix / 0.35, 0.0, 1.0) } else { 0.0 };
    // Both on their plates, then in an arc into the bowl
    if !(going && part >= 1.0) {
        for i in 0..2 {
            let g = this.on[i];
            if g == () { continue; }
            let from = if i == 0 { -2.0 } else { 2.0 };
            let more = #{};
            if this.came != () { more.mood = "joy"; more.look_x = -from; more.look_y = -0.3; }
            else if !going { more.look_x = 0.0; more.look_y = 0.3; }
            else { more.mood = "surprised"; }
            draw_one(g, "lab" + i, from * (1.0 - part), 0.28 + sin(part * 3.1416) * 1.5 + part * 0.7, 0.0, 0.92 * (1.0 - part * 0.35), more);
        }
    }
    // The bowl, with what's in it
    let color = "#5fd0ff";
    if going && part >= 1.0 { color = mix(this.on[0].color, this.on[1].color, 0.5 + 0.5 * sin(this.mix * 16.0)); }
    else if this.came != () { color = this.came.color; }
    let slosh = if going { sin(this.mix * 22.0) * 7.0 } else { wave(1.3, 0.0) * 1.2 };
    solid_ball(#{ x: 0, y: 0.82, z: 0, w: 1.3, h: 0.86, d: 1.3, roll: slosh, color: color, look: "jelly" });
    solid_can(#{ x: 0, y: 0.98, z: 0, w: 1.56, h: 1.02, top: 1.12, round: 0.3, color: fade("glass", 0.24), look: "jelly" });
    solid_can(#{ x: 0, y: 1.48, z: 0, w: 1.82, h: 0.07, round: 0.03, color: fade("#ffffff", 0.55) });
    if going && part >= 1.0 {
        for i in 0..7 { let t = (this.mix * 1.7 + i * 0.143) % 1.0; put_ball(sin(i * 2.4 + this.mix * 9.0) * 0.45, 1.0 + t * 1.3, 0.3, 0.1 + (i % 3) * 0.06 * (1.0 - t), mix(color, "#ffffff", 0.35)); }
    }
    if this.came != () {
        let up = this.out * this.out * (3.0 - 2.0 * this.out);
        let size = min(1.35, 2.15 / ((this.came.h ?? 1.0) + reach(this.came))) * up;
        if size > 0.05 { draw_one(this.came, "came", 0.0, 0.72 + up * 0.52, 0.2, size, #{ loose: 0.7, look_x: 0.0, look_y: 0.1 }); }
    }
}

fn draw_tabs() {
    let z = zoom();
    if z == 1.0 { rect(0.012, 0.795, 0.976, 0.1, 0.03, "shade"); } else { rect(lab_x(0.012), 1.23, 0.976 * z, 0.36, 0.045, "shade"); }
    let kinds = content("kinds");
    for i in 0..9 {
        let b = tab_box(i);
        let on = kinds[i][0] == this.kind;
        rect(b[0], b[1], b[2] - 0.006, b[3], 0.022, if on { "button" } else { "#4f62ad" });
        let s = 0.056 * z; let x = b[0] + (b[2] - 0.006 - s) / 2.0; let y = b[1] + (b[3] - s) / 2.0;
        let c = if on { "light" } else { "#d3dcff" };
        switch kinds[i][0] {
            "all" => { for k in 0..4 { rect(x + (k % 2) * 0.031 * z, y + (k / 2) * 0.031 * z, 0.025 * z, 0.025 * z, 0.007 * z, c); } }
            "sky" => sign("cloud", x, y, s, s, c),
            "land" => { triangle(x - 0.006 * z, y + 0.012 * z, 0.042 * z, 0.04 * z, c); triangle(x + 0.018 * z, y, 0.045 * z, 0.052 * z, c); }
            "sea" => sign("drop", x, y, s, s, c),
            "plant" => sign("leaf", x, y, s, s, c),
            "beast" => { oval(x + 0.011 * z, y + 0.024 * z, 0.034 * z, 0.03 * z, c); for k in 0..4 { oval(x + [0.0, 0.013, 0.029, 0.043][k] * z, y + [0.014, 0.0, 0.0, 0.014][k] * z, 0.014 * z, 0.019 * z, c); } }
            "food" => { line(x + 0.014 * z, y + 0.034 * z, x + 0.034 * z, y + 0.002 * z, 0.005 * z, c); line(x + 0.042 * z, y + 0.034 * z, x + 0.034 * z, y + 0.002 * z, 0.005 * z, c); oval(x, y + 0.028 * z, 0.026 * z, 0.026 * z, c); oval(x + 0.03 * z, y + 0.028 * z, 0.026 * z, 0.026 * z, c); }
            "thing" => { triangle(x, y, s, 0.028 * z, c); rect(x + 0.008 * z, y + 0.026 * z, 0.04 * z, 0.028 * z, 0.004 * z, c); }
            _ => sign("moon", x, y, s, s, c)
        }
    }
}

// The same as without "lab_", at a place in the lab
fn lab_rect(x, y, w, h, round, color) { let a = lab_at(); let z = a[1]; rect(a[0] + x * z, y * z, w * z, h * z, round * z, color); }
fn lab_plain_rect(x, y, w, h, color) { let a = lab_at(); let z = a[1]; plain_rect(a[0] + x * z, y * z, w * z, h * z, color); }
fn lab_oval(x, y, w, h, color) { let a = lab_at(); let z = a[1]; oval(a[0] + x * z, y * z, w * z, h * z, color); }
fn lab_sign(kind, x, y, w, h, color) { let a = lab_at(); let z = a[1]; sign(kind, a[0] + x * z, y * z, w * z, h * z, color); }
fn lab_glow(x, y, w, h, round, color) { let a = lab_at(); let z = a[1]; glow(a[0] + x * z, y * z, w * z, h * z, round * z, color); }
fn lab_text(words, x, y, size, color) { let a = lab_at(); let z = a[1]; text(words, a[0] + x * z, y * z, size * z, color); }
fn lab_text_left(words, x, y, size, color) { let a = lab_at(); let z = a[1]; text_left(words, a[0] + x * z, y * z, size * z, color); }
fn lab_text_right(words, x, y, size, color) { let a = lab_at(); let z = a[1]; text_right(words, a[0] + x * z, y * z, size * z, color); }
fn lab_text_box(words, x, y, w, h, size, color) { let a = lab_at(); let z = a[1]; text_box(words, a[0] + x * z, y * z, w * z, h * z, size * z, color); }
fn lab_worn_picture(kind, x, y, size, color) { let a = lab_at(); let z = a[1]; worn_picture(kind, a[0] + x * z, y * z, size * z, color); }
fn lab_hint(words, y) { if zoom() == 1.0 { hint(words, y); } else { let s = fits(words, 0.82, 0.046); let w = min(words.len() * s * 0.6 + 0.08, 0.94); lab_rect(0.5 - w / 2.0, y - 0.04, w, 0.08, 0.04, "shade"); lab_text(words, 0.5, y, s, "light"); } }

fn draw_wish() {
    if this.want == () {
        lab_rect(0.02, 0.02, 0.96, 0.15, 0.045, "panel");
        lab_text(if this.found.len() == this.all { "Everybody's here. All " + this.found.len() + " of them!" } else { "Mix something!" }, 0.5, 0.097, 0.048, "ink");
        return;
    }
    let v = content("visitors")[this.visitor];
    let happy = this.glad > 0.0;
    lab_rect(0.1, 0.034, 0.72, 0.146, 0.04, "panel");
    goo(#{ name: "visitor" + this.visitor, x: lab_x(0.022), y: lab_y(0.052), size: 0.135 * zoom(), color: v[1], mood: if happy { "joy" } else { "happy" }, eyes: v[2] });
    lab_worn_picture(v[3], 0.053, 0.002, 0.074, "");
    lab_text_box(if happy { "Oh, thank you! Now I'd like..." } else { this.want.wish }, 0.175, 0.045, 0.63, 0.124, 0.04, "ink");
    let ask = this.misses >= 5;
    let s = if ask { 0.008 + wave(6.0, 0.0) * 0.005 } else { 0.0 };
    lab_rect(0.835 - s, 0.034 - s, 0.145 + s * 2.0, 0.146 + s * 2.0, 0.04, if this.lamp > 0 { "gold" } else { "button" });
    if this.lamp > 0 || ask { lab_glow(0.835, 0.03, 0.145, 0.13, 0.05, "#fff6c8"); }
    lab_oval(0.874, 0.05, 0.067, 0.067, "light"); lab_rect(0.89, 0.108, 0.035, 0.026, 0.006, "light"); lab_plain_rect(0.893, 0.137, 0.029, 0.006, "light"); lab_plain_rect(0.893, 0.147, 0.029, 0.006, "light");
}

fn draw_words() {
    let n = this.found.len();
    // How many there are, and what the lab gets next
    if this.came == () || this.out < 1.0 {
        let next = (); for g in content("gifts") { if next == () && g[0] > n { next = g; } }
        if next != () && this.gift_time <= 0.0 {
            let words = next[1] + " at " + next[0];
            lab_rect(0.25, 0.2, 0.5, 0.058, 0.029, "shade");
            lab_sign("star", 0.262, 0.207, 0.044, 0.044, "gold");
            lab_text_left("" + n, 0.313, 0.231, 0.036, "light");
            lab_text_right(words, 0.732, 0.231, min(0.032, 0.7 / words.len()), "#cfd8ff");
        }
    }
    if this.gift_time > 0.0 && this.gift != "" { let w = this.gift + " for the lab!"; lab_hint(w, 0.232); }
    if this.came != () && this.out >= 1.0 {
        if this.gift_time <= 0.0 { let s = fits(this.came.name, 0.8, 0.085); lab_text(this.came.name, 0.503, 0.241, s, "#141a3a"); lab_text(this.came.name, 0.5, 0.238, s, "light"); }
        if this.fresh { lab_rect(0.03, 0.275, 0.17, 0.056, 0.028, "button"); lab_text("New!", 0.115, 0.304, 0.038, "light"); }
        lab_rect(0.03, 0.705, 0.94, 0.078, 0.03, "panel");
        lab_text(this.came.says, 0.5, 0.746, min(0.04, 1.6 / this.came.says.len()), "ink");
    } else if this.mix < 0.0 && this.came == () && this.on[0] != () && this.note_time <= 0.0 && !this.talking() {
        let a = this.on[0];
        let words = a.name + " and..." + if this.turn == 0 { " nobody new for now" } else { "" };
        lab_rect(0.03, 0.705, 0.94, 0.078, 0.03, "panel");
        lab_text(words, 0.5, 0.746, min(0.042, 1.6 / words.len()), "ink");
    } else if this.on[0] == () && this.note_time <= 0.0 && n < 8 { lab_hint("Tap two goos to mix them", 0.742); }
    for i in 0..2 {
        if this.on[i] == () || this.mix >= 0.0 || this.came == () || this.out < 1.0 { continue; }
        let words = this.on[i].name; let x = if i == 0 { 0.165 } else { 0.835 };
        let size = min(0.034, 0.5 / words.len());
        lab_rect(x - 0.13, 0.42, 0.26, 0.048, 0.024, "shade"); lab_text(words, x, 0.445, size, "light");
    }
    if this.note_time > 0.0 {
        let part = min(this.note_time * 4.0, 1.0);
        lab_rect(0.03, 0.705, 0.94, 0.078, 0.03, fade("panel", part)); lab_text(this.note, 0.5, 0.746, min(0.04, 1.62 / this.note.len()), fade("ink", part));
    }
    // The shelf that's open, and its pages
    let name = ""; for k in content("kinds") { if k[0] == this.kind { name = k[1]; } }
    let words = (if this.kind == "all" { "Everybody" } else { name }) + "  " + this.total + " of " + this.of;
    if beside() == 0.0 { text(words, 0.5, 1.56, 0.042, "light"); } else { text(words, lab_x(0.5), 1.508, fits(words, 0.52 * zoom(), 0.065), "light"); }
    if this.pages() > 1 { for side in [0, 1] { let b = page_box(side); let s = b[3] * 0.72; rect(b[0], b[1], b[2], b[3], b[3] * 0.46, "#4f62ad"); sign("arrow", b[0] + (b[2] - s) / 2.0, b[1] + (b[3] - s) / 2.0, s, s, "light", if side == 0 { 180 } else { 0 }); } }
}

fn draw() {
    this.draw_room();
    this.draw_lab();
    this.draw_shelf();
    this.draw_plates();
    this.draw_tabs();
    this.draw_wish();
    this.draw_words();
    this.draw_talk();
}

/* ---- A demo ---- */
// A lab with many goos found: whoever a visitor wishes for is looked up on the shelves, and made of the two they come from

fn watch_start() {
    // (Everybody up to somewhere in the long list, and whoever comes from them is still to be found)
    this.talk = []; this.told = content("tale").keys(); this.found = []; this.have = #{};
    let all = content("goos"); let many = 60 + random(all.len() / 2);
    for g in all {
        let can = g.from.is_empty();
        if this.found.len() < many { for p in g.from { let two = both(p); if (two[0] in this.have) && (two[1] in this.have) { can = true; break; } } }
        if can { this.found.push(g.id); this.have[g.id] = 1; }
    }
    this.tally(); this.turn_to("all", 0); this.want = (); this.wish_for(); this.acts = 0;
}
fn next_press() {
    if this.mix >= 0.0 || this.gift_time > 0.0 { return (); }
    if this.came != () { return if this.acts >= 4 { "next" } else { #{ act: ["spot", "clear"], aim: 2.6 } }; }
    if this.want == () { return "next"; }
    let pair = both(this.want.pair);
    let one = if this.on[0] == () { pair[0] } else { pair[1] };
    for i in 0..this.view.len() { if this.view[i].id == one { if this.on[0] != () { this.acts += 1; } return #{ act: ["spot", "goo" + i], aim: 1.0 }; } }
    // The shelf where that goo is, and then its page
    let g = goo_of(one); let kinds = content("kinds");
    if this.kind != g.kind { for i in 0..kinds.len() { if kinds[i][0] == g.kind { return ["spot", "kind" + i]; } } }
    #{ act: ["spot", "after"], aim: 0.5 }
}
