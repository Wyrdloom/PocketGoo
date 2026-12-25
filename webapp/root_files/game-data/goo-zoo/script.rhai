// Goo Zoo: homes for strange goo creatures, eggs that mix two parents, and visitors who come to see them all.
//
// A creature is its genes, `g`, 14 numbers: [body, color, the color of its marks, marks, ears, horns, tail, back, glow, temper,
// the ground it likes, the thing it wants, eyes, favorite food]. gene_list(i) has what each number means. Its kind is its ears,
// back, and tail together (216 of them), which the book keeps.
// `goos` live in a home (`h`), at x and z in the scene. Those with no room are in the `meadow`, as #{ id, n, g }.
// There are four lands side by side, 11 squares wide, each with three homes of 4 by 4 squares and something of its own.
// A home is #{ open, land: 16 grounds, has: 16 things, v: which goes up when it changes }.

/* ---- What genes mean ---- */

fn gene_list(i) {
    switch i {
        0 => ["drop", "tall", "wide", "small", "big"],
        3 => ["none", "spots", "stripes", "belly", "freckles", "dipped", "swirl", "patches"],
        4 => ["", "bunny_ears", "cat_ears", "bear_ears", "floppy_ears", "fox_ears"],
        5 => ["", "horns", "antennae", "antlers", "unicorn_horn"],
        6 => ["", "puff_tail", "curly_tail", "lizard_tail", "fox_tail", "fish_tail"],
        7 => ["", "wings", "spikes", "butterfly_wings", "bat_wings", "shell"],
        9 => ["Bouncy", "Diggy", "Floaty", "Shy", "Sleepy", "Cheeky"],
        10 => ["grass", "sand", "water", "snow", "moss"],
        11 => ["bush", "tree", "rock", "ball", "cactus", "cave", "pine", "bell", "glowcap", "lamp"],
        12 => ["round", "one", "slits"],
        13 => ["berry", "cookie", "honey", "mushroom", "melon"],
        _ => []
    }
}
fn gene_name(i) { ["Body", "Color", "", "Marks", "Ears", "Horns", "Tail", "Back", "Glow"][i] }
fn said(word) { let out = ""; for w in word.split("_") { out += (if out == "" { "" } else { " " }) + w; } out }
// How high a gene goes with so many lands open, so there's more to find as the zoo grows. White, night, gold, and the
// unicorn's horn only come from a rare goo.
fn pool(i, lands) { switch i { 0 => 4, 1 => 11, 3 => min(3 + lands, 7), 4 => min(2 + lands, 5), 5 => min(lands, 3), 6 => min(2 + lands, 5), 7 => min(1 + lands, 5), 10 => min(lands, 4), 11 => min(1 + lands * 2, 9), _ => gene_list(i).len() - 1 } }

fn kind_of(g) { g[4] * 36 + g[7] * 6 + g[6] }
fn kind_name(k) {
    let start = ["Plo", "Bun", "Miv", "Bru", "Flum", "Zif"][k / 36];
    let mid = ["", "fli", "spi", "flo", "dra", "shel"][k / 6 % 6];
    start + mid + ["let", "puff", "curl", "zard", "swish", "fin"][k % 6]
}
fn kind_says(k) {
    let all = [];
    if k / 36 > 0 { all.push(said(gene_list(4)[k / 36])); }
    if k / 6 % 6 > 0 { all.push(said(gene_list(7)[k / 6 % 6])); }
    if k % 6 > 0 { all.push("a " + said(gene_list(6)[k % 6])); }
    if all.len() == 0 { return "No ears, back, or tail at all"; }
    let out = "";
    for i in 0..all.len() { out += (if i == 0 { "" } else if i == all.len() - 1 { " and " } else { ", " }) + all[i]; }
    out.sub_string(0, 1).to_upper() + out.sub_string(1)
}
fn name_of(n) { let all = content("names"); all[n % all.len()] }
fn color_of(c) { "c" + c }
// What visitors like to see: every part counts, and a rare one more
fn charm(g) { let n = 1; for i in 3..8 { if g[i] > 0 { n += 1; } } if g[8] > 0 { n += 2; } if g[1] > 11 { n += 3; } if g[5] == 4 { n += 2; } n }

fn some_goo(lands) {
    let g = [];
    for i in 0..14 {
        g.push(switch i {
            1 | 2 => random(12),
            // (Guests come with one or two parts. The rest are up to their children)
            3 | 4 | 6 => if random() < 0.55 { 1 + random(pool(i, lands)) } else { 0 },
            5 | 7 => if random() < 0.25 { 1 + random(pool(i, lands)) } else { 0 },
            8 => 0,
            12 => if random(4) == 0 { 1 + random(2) } else { 0 },
            _ => random(pool(i, lands) + 1)
        });
    }
    if g[2] == g[1] { g[2] = (g[1] + 4 + random(5)) % 12; }
    g
}

/* ---- Eggs ---- */

// The color halfway between two on the wheel. White, night, and gold don't mix, so it's one or the other
fn mix_of(a, b) {
    if a == b { return a; }
    if a > 11 || b > 11 { return if random(2) == 0 { a } else { b }; }
    let far = (b - a + 12) % 12;
    if far > 6 || (far == 6 && random(2) == 0) { let c = a; a = b; b = c; far = 12 - far; }
    (a + (far + random(2)) / 2) % 12
}
// A baby of two: each part comes from one parent or the other, and its color from both. When they look different, it always
// has something of each. Now and then one thing is new. `from` says where each came from: 0, 1, 2 for both, or 3 for new
fn breed(a, b, lands, sure) {
    let g = [];
    let from = [];
    for i in 0..14 {
        let s = random(2);
        // (A part wins over no part, more often than not)
        if i > 2 && i < 9 && (a[i] == 0) != (b[i] == 0) { s = if (random() < 0.68) == (a[i] == 0) { 1 } else { 0 }; }
        g.push(if s == 0 { a[i] } else { b[i] });
        from.push(if a[i] == b[i] { 2 } else { s });
    }
    if random() < 0.6 { g[1] = mix_of(a[1], b[1]); from[1] = if g[1] == a[1] && a[1] != b[1] { 0 } else if g[1] == b[1] && a[1] != b[1] { 1 } else { 2 }; }
    let fresh = -1;
    if sure || random() < if kind_of(a) == kind_of(b) { 0.5 } else { 0.3 } {
        let i = [0, 3, 4, 5, 6, 7, 4, 6, 7][random(9)];
        let all = [];
        for v in 1..=pool(i, lands) { if v != a[i] && v != b[i] { all.push(v); } }
        if all.len() > 0 { fresh = i; g[i] = pick(all); from[i] = 3; }
    }
    if fresh < 0 && lands > 3 && random() < 0.08 && a[8] + b[8] == 0 { fresh = 8; g[8] = 1; from[8] = 3; }
    let differ = [];
    for i in [0, 3, 4, 5, 6, 7] { if a[i] != b[i] && i != fresh { differ.push(i); } }
    if differ.len() > 1 {
        for side in 0..2 {
            let has = false;
            for i in differ { if from[i] == side { has = true; } }
            if !has { let i = pick(differ); g[i] = if side == 0 { a[i] } else { b[i] }; from[i] = side; }
        }
    }
    // Its marks are in the color of the parent it takes after less
    g[2] = if g[1] == a[1] { b[1] } else if g[1] == b[1] { a[1] } else { if random(2) == 0 { a[1] } else { b[1] } };
    if g[2] == g[1] { g[2] = if a[2] != g[1] { a[2] } else if b[2] != g[1] { b[2] } else { 12 }; }
    if g[2] == g[1] { g[2] = 0; }
    #{ g: g, from: from, fresh: fresh }
}

/* ---- The start ---- */

fn start(puzzle) {
    let homes = [];
    for h in 0..12 { homes.push(a_home(h)); }
    homes[0].open = true;
    homes[0].has[1] = "bush"; homes[0].has[7] = "ball";
    let zoo = #{
        coins: setting("coins"), earned: 0, avg: 0.0, day: 0.0, time: 0.0, lands: 1, rows: rows_of(1), ids: 2, homes: homes, goos: [], meadow: [], nests: [], book: #{}, looks: [], rares: [], news: 0,
        folk: [], next_goo: 3.0, seen: 0, crew: [0, 0, 0, 0], goal: 0, hatched: 0, guests: 0, treats: 0, coaxed: 0, guest: (), guest_t: 0.0, out: 0, coax: (), show: (), mind: 0, rare_t: 0.0, near_rare: (),
        land: 0, cx: 5.0, home: -1, zoom: 0.0, tool: "", pick: 0, sheet: "", page: 0, two: [], moving: 0, spot: -1, keys: false, from: (), note: "", note_time: 0.0, last_seen: (), away: (), goal_t: 0.0, bo: 0.0,
        talk: [], said: 0, quiet: 0.0, told: [], stick: (), pull: [0.0, 0.0],
        caller: (), met: [], owed: [], call_in: 40.0, last_call: -1, invited: 0
    };
    // The first egg is about to hatch: a bunny that likes the grass it finds
    let g = some_goo(1);
    g[0] = 0; g[1] = [0, 3, 7, 9][random(4)]; g[2] = 12; g[3] = 1; g[4] = 1; g[6] = 1; g[5] = 0; g[7] = 0; g[9] = 0; g[10] = 0; g[11] = 3; g[12] = 0;
    zoo.show = #{ kind: "egg", g: g, n: random(60), taps: 0, t: 1.0, from: (), fresh: -1, a: "", b: "", first: true };
    zoo
}
fn a_home(h) { let land = []; let has = []; for i in 0..16 { land.push([0, 1, 3, 4][h / 3]); has.push(""); } #{ open: false, land: land, has: has, v: 1 } }
fn theme() { #{ button: "button", panel: "panel", ink: "ink", star: "gold", shade: "shade", good: "good" } }

/* ---- Where things are ---- */

fn home_x(h) { (h / 3) * 11.0 + if h % 3 == 2 { 6.0 } else { 0.0 } }
fn home_z(h) { if h % 3 == 0 { 0.0 } else { 6.0 } }
fn home_mid(h) { [home_x(h) + 2.0, home_z(h) + 2.0] }
fn rows_of(lands) {
    let all = [];
    for r in 0..12 {
        let row = "";
        for l in 0..4 {
            let side = if r == 4 || r == 5 || r > 9 { "...." } else { "xxxx" };
            row += if l >= lands { "xxxxxxxxxxx" } else { side + ".." + side + if (r == 4 || r == 5) && l + 1 < lands { "." } else { "x" } };
        }
        all.push(row);
    }
    all
}
// Where visitors stand to look at a home
fn view_of(h) { let x = home_x(h); let z = home_z(h); if random(2) == 0 { [x + 0.5 + random() * 3.0, if z == 0.0 { 4.45 } else { 10.4 }] } else { [if h % 3 == 2 { x - 0.45 } else { x + 4.45 }, z + 0.5 + random() * 3.0] } }
fn goos_in(h) { let all = []; for i in 0..this.goos.len() { if this.goos[i].h == h && this.goos[i].id != this.out { all.push(i); } } all }
// (By number, since `for a in this.goos` copies every goo)
fn count_in(h) { let n = 0; for i in 0..this.goos.len() { if this.goos[i].h == h { n += 1; } } n }
fn room_in(h) { this.homes[h].open && this.count_in(h) < 3 }
fn at_goo(id) { this.goos.place_of("id", id) }

/* ---- What makes a goo happy ---- */

// Each temper has one it likes to live with and one it can't stand
fn likes(t) { [5, 3, 4, 4, 2, 0][t] }
fn hates(t) { [4, 2, 1, 5, 0, 3][t] }
fn squares_of(h, ground) { let n = 0; for v in this.homes[h].land { if v == ground { n += 1; } } n }
// How a goo with these genes would like a home. `own` is its id, so it isn't its own friend
fn judge(g, h, own) {
    let r = #{ ground: min(this.squares_of(h, g[10]), 5), thing: this.homes[h].has.contains(gene_list(11)[g[11]]), friend: false, foe: "" };
    for i in 0..this.goos.len() {
        if this.goos[i].h != h { continue; }
        let a = this.goos[i];
        if a.id == own || a.id == this.out { continue; }
        if a.g[9] == likes(g[9]) { r.friend = true; }
        if a.g[9] == hates(g[9]) { r.foe = name_of(a.n); }
    }
    r.score = 22 + r.ground * 6 + (if r.thing { 22 } else { 0 }) + (if r.friend { 16 } else { 0 }) - (if r.foe != "" { 28 } else { 0 }) + if this.lands > 2 { 4 } else { 0 };
    r
}
// The one thing it misses most, for its bubble
fn missing(r) { if r.foe != "" { "foe" } else if r.ground < 5 { "ground" } else if !r.thing { "thing" } else if !r.friend { "friend" } else { "" } }
fn happy_count(from) { let n = 0; for i in 0..this.goos.len() { if this.goos[i].joy >= from { n += 1; } } n }
fn grown(a) { this.time - a.born > 45.0 }
fn can_parent(a) { this.grown(a) && a.joy >= 55.0 && a.id != this.out }

fn best_home(g, id) {
    let best = -1; let most = -100;
    for h in 0..12 { if !this.room_in(h) { continue; } let s = this.judge(g, h, id).score; if s > most { most = s; best = h; } }
    best
}
// Somebody comes to stay: in the home that suits them best, or in the meadow until there's room
fn settle(g, n, baby) {
    this.ids += 1;
    let id = this.ids;
    this.meet(g, n);
    let h = this.best_home(g, id);
    if h < 0 { this.to_meadow(#{ id: id, n: n, g: g }); this.say_so(name_of(n) + " waits in the meadow for a home"); return id; }
    this.goos.push(new_goo(id, n, g, h, if baby { this.time } else { -100.0 }));
    this.say_so(name_of(n) + " has come to stay!");
    this.land = h / 3;
    id
}
fn new_goo(id, n, g, h, born) { let m = home_mid(h); #{ id: id, n: n, g: g, h: h, born: born, joy: 60.0, sulk: 0.0, treat: 0.0, calm: 45.0, x: m[0] + random() - 0.5, z: m[1] + random() - 0.5, fx: 0.0, fz: 0.0, tx: 0.0, tz: 0.0, st: "stand", t: 0.5, turn: 0.0, way: 0.0, heart: 0.0, why: "" } }
// (Nobody is ever lost: past 60 in the meadow, the one who's waited longest goes traveling, and comes back from the book)
fn to_meadow(a) {
    this.meadow.push(a);
    if this.meadow.len() > 60 { let gone = this.meadow.remove(0); this.book["k" + kind_of(gone.g)] = [gone.n, gone.g]; this.say_so(name_of(gone.n) + " went traveling. Call them from the book"); }
}
fn is_here(k) { for a in this.goos { if kind_of(a.g) == k { return true; } } for a in this.meadow { if kind_of(a.g) == k { return true; } } false }
fn meet(g, n) {
    let k = "k" + kind_of(g);
    let first = !(k in this.book);
    this.book[k] = [n, g];
    for i in [0, 1, 3, 4, 5, 6, 7, 8] { if g[i] > 0 || i < 2 { let l = i * 20 + g[i]; if !this.looks.contains(l) { this.looks.push(l); } } }
    if first { this.news += 1; }
    first
}
fn kinds() { this.book.len() }

/* ---- Goals, lands, and helpers ---- */

fn goal_now(goal) {
    switch goal.what {
        "guest" => this.guests, "happy" => this.happy_count(70.0), "hatch" => this.hatched, "kinds" => this.kinds(), "land" => this.lands, "treat" => this.treats, "rare" => this.rares.len(), "looks" => this.looks.len(),
        "homes" => { let n = 0; for h in this.homes { if h.open { n += 1; } } n }
        "crew" => { let n = 0; for c in this.crew { n += c; } n }
        "live" => this.goos.len(),
        _ => 0
    }
}
fn check_goal() {
    let all = content("goals");
    if this.goal >= all.len() { return; }
    let goal = all[this.goal];
    if this.goal_now(goal) < goal.n { return; }
    this.goal += 1; this.goal_t = 1.0;
    this.coins += goal.pays;
    sound("goal"); fireworks(["c0", "gold", "c7", "c4"], 0.22);
    rise("+" + goal.pays, 0.5, 0.3, 0.07, "gold");
}
fn home_cost(h) { content("homes")[h] }
fn open_home(h) {
    if h / 3 >= this.lands || this.homes[h].open { return; }
    if !this.spend(home_cost(h)) { return; }
    this.homes[h].open = true; this.homes[h].v += 1;
    sound("build"); burst(0.5, 0.7, "gold", 24);
}
fn open_land() {
    if this.lands > 3 { return; }
    let l = content("lands")[this.lands];
    if this.kinds() < l.kinds { sound("no"); this.say_so("Meet " + counted(l.kinds, "kind") + " first. You've met " + this.kinds()); return; }
    if !this.spend(l.cost) { return; }
    this.homes[this.lands * 3].open = true; this.homes[this.lands * 3].v += 1;
    this.land = this.lands; this.lands += 1; this.rows = rows_of(this.lands);
    sound("win"); fireworks(["c0", "gold", "c7", "c4"], 0.6);
    this.tell("land" + this.lands);
}
fn crew_cost(i) { let c = content("crew")[i]; if this.crew[i] > 2 { () } else { price_at(c.price, 4.0, this.crew[i]) } }
fn hire(i) {
    let c = this.crew_cost(i);
    if c == () { sound("no"); return; }
    if !this.spend(c) { return; }
    this.crew[i] += 1;
    sound("win"); burst(0.2, 0.62 + i * 0.2, "gold", 14);
    this.say_so(if this.crew[i] == 1 { content("crew")[i].name + " joins the zoo!" } else { content("crew")[i].name + " got better at it" });
}

/* ---- Nests ---- */

fn nest_room() { [1, 2, 2, 3][this.lands - 1] }
fn egg_time() { (28.0 + min(this.hatched, 12) * 4.0) * [1.0, 0.72, 0.52, 0.36][this.crew[2]] }
fn lay() {
    if this.two.len() < 2 { sound("no"); this.say_so("Choose two happy goos"); return; }
    if this.nests.len() >= this.nest_room() { sound("no"); this.say_so("The nests are full"); return; }
    let a = this.at_goo(this.two[0]); let b = this.at_goo(this.two[1]);
    if a < 0 || b < 0 { this.two = []; return; }
    a = this.goos[a]; b = this.goos[b];
    let made = breed(a.g, b.g, this.lands, this.hatched == 1);
    let t = this.egg_time();
    this.nests.push(#{ g: made.g, from: made.from, fresh: made.fresh, a: name_of(a.n), b: name_of(b.n), ca: a.g[1], cb: b.g[1], t: t, all: t });
    this.two = []; this.sheet = ""; this.land = 0; this.home = -1;
    sound("egg"); this.say_so("An egg! " + name_of(a.n) + " and " + name_of(b.n) + " are so proud");
}
fn tap_egg(i) {
    if i >= this.nests.len() { return; }
    let e = this.nests[i];
    if e.t > 0.0 { this.nests[i].t = max(e.t - 0.6, 0.0); sound("tap"); return; }
    this.nests.remove(i);
    this.sheet = ""; this.home = -1;
    this.show = #{ kind: "egg", g: e.g, n: this.new_name(), taps: 0, t: 1.0, from: e.from, fresh: e.fresh, a: e.a, b: e.b, first: false };
    sound("tap");
}
// A name nobody here has, when there is one
fn new_name() {
    let used = [];
    for a in this.goos { used.push(a.n); } for a in this.meadow { used.push(a.n); }
    let many = content("names").len();
    for i in 0..12 { let n = random(many); if !used.contains(n) { return n; } }
    random(many)
}
fn crack() {
    if this.show == () || this.show.kind != "egg" { return; }
    if this.show.t < 0.12 { return; }
    this.show.taps += 1; this.show.t = 0.0;
    sound("crack"); shake(0.2); burst(0.5, 0.78, "shell1", 8);
    if this.show.taps < 3 { return; }
    this.show.kind = "baby";
    this.hatched += 1;
    this.show.fresh_kind = this.meet(this.show.g, this.show.n);
    sound("hatch"); fireworks([color_of(this.show.g[1]), "gold", color_of(this.show.g[2]), "light"], 0.62);
}
fn welcome() {
    let s = this.show;
    if s == () || s.t < 0.35 { return; }
    this.show = ();
    if s.kind == "rare" { this.show = (); }
    else {
        this.settle(s.g, s.n, s.kind == "baby");
        if s.first { this.come_by(); this.tell("start"); }
    }
    sound("tap");
}

/* ---- Guests at the gate ---- */

fn come_by() { let all = []; for i in 0..3 { all.push([this.new_name(), some_goo(this.lands)]); } if this.guests == 0 { all[0][1][9] = 5; for i in 0..3 { all[i][1][10] = min(i, 1); } } this.guest = all; this.guest_t = 0.0; sound("bell"); }
fn invite(i) {
    if this.guest == () || i >= this.guest.len() { return; }
    let one = this.guest[i];
    this.guest = (); this.guest_t = 0.0; this.guests += 1; this.sheet = "";
    this.settle(one[1], one[0], false);
    sound("win"); burst(0.5, 0.7, color_of(one[1][1]), 24);
}

/* ---- Rare goos, who come by themselves ---- */

fn rare_fits(r, h) {
    if h / 3 != r.land || !this.homes[h].open { return false; }
    for w in r.land_of { if this.squares_of(h, w[0]) < w[1] { return false; } }
    for t in r.has { if !this.homes[h].has.contains(t) { return false; } }
    true
}
fn look_for_rares() {
    let all = content("rares");
    for i in 0..all.len() {
        if this.rares.contains(i) || all[i].land >= this.lands { continue; }
        for h in all[i].land * 3..all[i].land * 3 + 3 {
            if !this.rare_fits(all[i], h) || !this.room_in(h) { continue; }
            this.rares.push(i);
            this.ids += 1;
            let g = all[i].g;
            this.meet(g, 100 + i);
            this.goos.push(new_goo(this.ids, 100 + i, g, h, -100.0));
            this.show = #{ kind: "rare", g: g, n: 100 + i, t: 0.0, taps: 0, from: (), fresh: -1, a: "", b: "", first: false };
            this.land = h / 3; this.home = -1; this.sheet = "";
            sound("win"); fireworks([color_of(g[1]), "gold", "light", color_of(g[2])], 0.62);
            if this.rares.len() == all.len() { this.tell("all"); }
            return;
        }
    }
}

/* ---- How goos live ---- */

fn open_square(h, x, z) {
    // A square beside this one with nothing on it, so nobody walks through a rock
    let all = [];
    let c = limit((x - home_x(h)).floor().to_int(), 0, 3); let r = limit((z - home_z(h)).floor().to_int(), 0, 3);
    for dr in -1..2 { for dc in -1..2 { let a = c + dc; let b = r + dr; if (dr != 0 || dc != 0) && a >= 0 && b >= 0 && a < 4 && b < 4 && this.homes[h].has[b * 4 + a] == "" { all.push([a, b]); } } }
    if all.len() == 0 { return [home_x(h) + random(4) + 0.5, home_z(h) + random(4) + 0.5]; }
    let s = pick(all);
    [home_x(h) + s[0] + 0.3 + random() * 0.4, home_z(h) + s[1] + 0.3 + random() * 0.4]
}
fn long_of(t) { [0.55, 1.6, 2.6, 0.9, 2.4, 0.5][t] }
fn live(i, seconds) {
    let a = this.goos[i];
    let t = a.g[9];
    a.t -= seconds; a.heart = max(a.heart - seconds, 0.0); a.treat = max(a.treat - seconds, 0.0); a.calm = max(a.calm - seconds, 0.0);
    if a.st == "move" {
        let part = 1.0 - max(a.t, 0.0) / long_of(t);
        a.x = a.fx + (a.tx - a.fx) * part; a.z = a.fz + (a.tz - a.fz) * part;
        if a.t <= 0.0 { a.st = "stand"; a.t = switch t { 0 => if random(3) == 0 { 1.6 } else { 0.12 }, 1 => 2.5 + random() * 2.0, 2 => 0.3, 3 => 4.0 + random() * 4.0, 4 => 9.0 + random() * 8.0, _ => if random(4) == 0 { 1.4 } else { 0.05 } }; }
    } else if a.t <= 0.0 {
        if a.joy < 32.0 { a.t = 1.0; } // (Sulking, it stays where it is with its back turned)
        else {
            let to = this.open_square(a.h, a.x, a.z);
            a.st = "move"; a.t = long_of(t); a.fx = a.x; a.fz = a.z; a.tx = to[0]; a.tz = to[1];
            a.way = atan(to[0] - a.x, to[1] - a.z) * 57.3;
        }
    } else if a.joy >= 32.0 { a.way = if a.t > 0.6 { 0.0 } else { a.way }; }
    if a.joy < 32.0 { a.way = 180.0; }
    let turn = (a.way - a.turn + 540.0) % 360.0 - 180.0;
    a.turn += turn * min(seconds * 9.0, 1.0);
    this.goos[i] = a;
}
// Once a second for each: how it feels, and whether it slips out
fn feel(i, seconds) {
    let a = this.goos[i];
    if a.id == this.out { return; }
    let r = this.judge(a.g, a.h, a.id);
    let to = min(r.score + (if a.treat > 0.0 { 10 } else { 0 }) + (if a.calm > 0.0 && a.sulk == 0.0 { 14 } else { 0 }), 100) * 1.0;
    a.joy = if to > a.joy { min(a.joy + seconds * 7.0, to) } else { max(a.joy - seconds * 1.4, to) };
    a.why = missing(r);
    a.sulk = if a.joy < 32.0 { a.sulk + seconds } else { 0.0 };
    this.goos[i] = a;
    if a.sulk > 70.0 && this.out == 0 && this.told.contains("start") {
        this.out = a.id; this.goos[i].sulk = 0.0; this.goos[i].t = 0.0;
        this.goos[i].x = (a.h / 3) * 11.0 + 5.0; this.goos[i].z = 7.6;
        sound("slip"); this.say_so(name_of(a.n) + " slipped out! Coax them back");
    }
}
fn come_home(id) {
    let i = this.at_goo(id);
    this.out = 0;
    if i < 0 { return; }
    let m = home_mid(this.goos[i].h);
    this.goos[i].x = m[0]; this.goos[i].z = m[1]; this.goos[i].st = "stand"; this.goos[i].t = 1.0;
    this.goos[i].joy = 75.0; this.goos[i].sulk = 0.0; this.goos[i].calm = 200.0; this.goos[i].heart = 2.0;
}
fn treat(i) {
    if this.goos[i].treat > 0.0 { return false; }
    this.goos[i].treat = 60.0; this.goos[i].heart = 1.6; this.goos[i].joy = min(this.goos[i].joy + 8.0, 100.0);
    true
}

/* ---- Callers (see callers.rhai) ---- */

fn can_call() { this.sheet == "" && this.home < 0 && this.moving == 0 && this.coax == () && this.show == () }
fn caller_fits(caller) { switch caller.has { "egg" => { for e in this.nests { if e.t > 20.0 { return true; } } false } "gate" => this.guest == (), "goo" => this.goos.len() > 0, _ => true } }
fn caller_words(what, n) { switch what { "treat" => ["heart", "Treats for all"], "eggs" => ["sun", "Warm eggs"], "visitors" => ["flower", counted(n, "visitor")], _ => ["star", "A new goo"] } }
fn caller_gives(what, n) {
    switch what {
        "treat" => { for i in 0..this.goos.len() { this.goos[i].treat = 0.0; this.treat(i); } sound("eat"); }
        "eggs" => { for i in 0..this.nests.len() { this.nests[i].t = min(this.nests[i].t, 4.0); } }
        "visitors" => { this.invited = (this.invited ?? 0) + n; }
        _ => { if this.guest == () { this.come_by(); } }
    }
}

/* ---- Coaxing somebody back ---- */
// Hold to wave the food while it isn't looking up, and it creeps closer. Wave while it's startled, and it hops back.

fn begin_coax() {
    let i = this.at_goo(this.out);
    if i < 0 { this.out = 0; return; }
    let g = this.goos[i].g;
    let foods = [g[13]];
    for f in shuffled([0, 1, 2, 3, 4]) { if foods.len() < 3 && f != g[13] { foods.push(f); } }
    this.coax = #{ far: 9.0, food: -1, foods: shuffled(foods), t: 0.0, up: false, next: 1.4, hop: 0.0, hold: false, no: 0.0, done: 0.0, side: 0.0 };
    this.sheet = ""; this.home = -1; sound("tap");
}
fn choose_food(i) {
    let c = this.coax;
    let a = this.goos[this.at_goo(this.out)];
    if c.foods[i] == a.g[13] { this.coax.food = c.foods[i]; this.coax.t = 0.0; this.coax.next = 1.6; sound("goal"); }
    else { this.coax.no = 1.1; sound("no"); }
}
fn on_coax(seconds) {
    let c = this.coax;
    c.t += seconds; c.no = max(c.no - seconds, 0.0); c.hop = max(c.hop - seconds, 0.0);
    if c.done > 0.0 {
        c.done -= seconds;
        this.coax = c;
        if c.done <= 0.0 { let id = this.out; this.coax = (); this.coaxed += 1; this.come_home(id); sound("win"); }
        return;
    }
    if c.food < 0 { this.coax = c; return; }
    let waves = c.hold || held(" ") || held("Enter");
    let i = this.at_goo(this.out);
    if i < 0 { this.coax = (); this.out = 0; return; }
    let t = this.goos[i].g[9];
    c.next -= seconds;
    if c.next <= 0.0 { c.up = !c.up; c.next = if c.up { 0.9 + random() * 0.5 } else { [1.1, 1.8, 1.6, 1.3, 2.2, 1.0][t] + random() * 0.9; }; if c.up { sound("peek"); } }
    // (It takes a moment to let go, so the first bit of a startle doesn't count)
    if waves && c.up && c.t > 0.0 && c.next < 0.62 && c.hop <= 0.0 { c.far = min(c.far + 1.3, 9.0); c.hop = 0.9; sound("no"); shake(0.15); }
    else if waves && !c.up && c.hop <= 0.0 { c.far -= seconds * [2.2, 1.7, 1.6, 1.6, 1.5, 2.4][t]; }
    if c.far <= 1.5 { c.far = 1.5; c.done = 1.8; sound("hatch"); fireworks(["c0", "gold", "c7", "c4"], 0.6); }
    this.coax = c;
}

/* ---- Visitors ---- */

fn visitors_wanted() { let much = if this.goos.len() == 0 { 0 } else { 3 + this.lands * 2 + this.kinds() / 9 + this.crew[0] * 2 + this.rares.len() / 2 }; min(much, setting("crowd")) }
fn choose_home() {
    let all = [];
    for a in this.goos { if !all.contains(a.h) { all.push(a.h); } }
    if all.len() == 0 { return 0; }
    pick(all)
}
fn visitor() { this.ids += 1; #{ id: this.ids, x: 4.4 + random() * 1.2, z: 11.6, to: (), pace: 1.3 + random() * 0.4, size: 0.4, thin: true, near: 0.35, turn: 180.0, st: "new", t: 0.0, left: 4 + random(4) + this.crew[0], at: 0, look: random(1000), like: 3 + random(5), heart: 0.0 } }
fn mind_visitor(i, seconds) {
    let f = this.folk[i];
    f.heart = max(f.heart - seconds, 0.0);
    switch f.st {
        "walk" => if f.to == () { f.st = "look"; f.t = 1.6 + random() * 1.4; let m = home_mid(f.at); f.turn = atan(m[0] - f.x, m[1] - f.z) * 57.3; },
        "home" => if f.to == () { this.folk.remove(i); return; },
        "look" => { f.t -= seconds; if f.t <= 0.0 { f.st = "new"; let paid = this.pay_for(f); f.heart = paid; } }
        _ => {
            f.left -= 1;
            if f.left < 0 { f.st = "home"; f.to = [5.0, 11.7]; } else { f.st = "walk"; f.at = this.choose_home(); f.to = view_of(f.at); }
        }
    }
    this.folk[i] = f;
}
// They pay for the one they like best there, and twice as much when it has what they came to see
fn pay_for(f) {
    let best = -1; let most = 0.0; let twice = false;
    for i in this.goos_in(f.at) {
        let a = this.goos[i];
        if a.joy < 35.0 { continue; }
        let likes = a.g[f.like] > 0;
        let v = charm(a.g) * a.joy / 100.0 * if likes { 2.0 } else { 1.0 };
        if v > most { most = v; best = i; twice = likes; }
    }
    if best < 0 { return 0.0; }
    let coins = max((most * setting("pay") * if this.lands > 1 { 1.25 } else { 1.0 }).round().to_int(), 1);
    this.coins += coins; this.earned += coins; this.seen += 1;
    this.goos[best].heart = 1.0;
    if this.show == () && this.coax == () && this.sheet == "" && this.home < 0 && (this.goos[best].h / 3) == this.land { this.look(); let at = on_screen(f.x, 1.3, f.z); if at != () && at.x > 0.04 && at.x < 0.96 && at.y > 0.3 && at.y < 1.3 { rise("+" + coins, at.x, at.y, if twice { 0.045 } else { 0.036 }, "gold"); } }
    if twice { 1.6 } else { 1.0 }
}

/* ---- Each moment ---- */

fn came_back() { this.sheet = ""; this.home = -1; this.tool = ""; this.moving = 0; }
fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if fingers().len() == 0 { if this.from != () { this.from = (); } if this.coax != () && this.coax.hold { this.coax.hold = false; } }
    let was = this.last_seen;
    this.welcome_back();
    // Eggs keep warm while nobody plays
    if was != () && this.last_seen != () && this.last_seen - was > 5 { let gone = min(this.last_seen - was, 86400) * 1.0; for i in 0..this.nests.len() { this.nests[i].t = max(this.nests[i].t - gone, 0.0); } }
    this.note_frame(seconds);
    let to = this.land * 11.0 + 5.0;
    let part = min(seconds * 7.0, 1.0);
    if this.from == () || this.from.len() < 5 || !this.from[4] { this.cx += (to - this.cx) * part; }
    this.zoom += ((if this.home >= 0 { 1.0 } else { 0.0 }) - this.zoom) * part;
    if this.talk_frame(seconds) || this.away != () { return true; }
    if this.show != () { this.show.t += seconds; this.time += seconds; return true; }
    if this.coax != () { this.on_coax(seconds); this.time += seconds; return true; }
    if this.can_call() && this.callers_frame(seconds) { return true; }
    if this.sheet != "" && this.sheet != "gate" { return this.note_time > 0.0 || this.sheet == "crew"; }
    this.time += seconds; this.day += seconds;
    this.goal_t = max(this.goal_t - seconds, 0.0);
    if this.day > setting("day_seconds") { this.avg = if this.avg < 1.0 { this.earned * 1.0 } else { (this.avg + this.earned) / 2.0 }; this.day = 0.0; this.earned = 0; }
    for i in 0..this.nests.len() { if this.nests[i].t > 0.0 { this.nests[i].t -= seconds; if this.nests[i].t <= 0.0 { this.nests[i].t = 0.0; sound("bell"); this.say_so("An egg is ready to hatch!"); } } }
    let many = this.goos.len();
    for i in 0..many { if this.goos[i].h / 3 == this.land { this.live(i, seconds); } else if this.goos[i].treat > 0.0 || this.goos[i].calm > 0.0 { this.goos[i].treat = max(this.goos[i].treat - seconds, 0.0); this.goos[i].calm = max(this.goos[i].calm - seconds, 0.0); } }
    // (One at a time, so each is looked at about once a second)
    this.mind += seconds * max(many, 1);
    while this.mind >= 1.0 { this.mind -= 1.0; this.spot = (this.spot + 1) % max(many, 1); if many > 0 && this.spot < many { this.feel(this.spot, 1.0); } }
    if this.folk.len() > 0 { this.folk.walk(this.rows, seconds); }
    let i = this.folk.len() - 1;
    while i >= 0 { this.mind_visitor(i, seconds); i -= 1; }
    this.next_goo -= seconds;
    if this.next_goo <= 0.0 { this.next_goo = 1.2 + random() * 1.4; if (this.invited ?? 0) > 0 && this.folk.len() < setting("crowd") { this.invited -= 1; this.next_goo = 0.4; let one = this.visitor(); this.folk.push(one); } else if this.folk.len() < this.visitors_wanted() { let one = this.visitor(); this.folk.push(one); } }
    if this.guest == () { this.guest_t += seconds; if this.guest_t > setting("guest_seconds") && this.told.contains("start") { this.come_by(); } }
    this.rare_t += seconds;
    if this.rare_t > 2.0 { this.rare_t = 0.0; this.look_for_rares(); this.check_goal(); }
    // The helpers: Bo gives treats, and Rook brings back whoever slipped out
    if this.crew[1] > 0 { this.bo += seconds; if this.bo > [0.0, 9.0, 5.0, 3.0][this.crew[1]] { this.bo = 0.0; let low = -1; for i in 0..many { let a = this.goos[i]; if a.treat <= 0.0 && a.id != this.out && (low < 0 || a.joy < this.goos[low].joy) { low = i; } } if low >= 0 { this.treat(low); } } }
    if this.out != 0 { let i = this.at_goo(this.out); if i < 0 { this.out = 0; } else { this.goos[i].sulk += seconds; if this.goos[i].sulk > [150.0, 40.0, 22.0, 10.0][this.crew[3]] { let n = this.goos[i].n; this.come_home(this.out); this.say_so(name_of(n) + if this.crew[3] > 0 { " came back with Rook" } else { " came back for supper" }); } } }
    true
}

fn finished() { false }
fn status() { let l = content("lands")[this.land]; l.name + ", " + counted(this.kinds(), "kind") + " met, " + counted(this.goos.len(), "goo") + " at home" }


/* ---- What can be pressed ---- */

fn pan_y() { 1.09 }
fn tools() { ["sand", "grass", "water", "snow", "moss", "remove"] }
fn tool_open(t) { let g = gene_list(10).index_of(t); if g >= 0 { return g <= pool(10, this.lands); } let n = gene_list(11).index_of(t); n < 0 || n <= pool(11, this.lands) }
fn thing_cost(t) { content("things")[t] ?? 0 }
fn grid_box(i) { [0.05 + (i % 3) * 0.305, 0.27 + (i / 3) * 0.285] }
// Who can be chosen in the sheet that's open
fn listed() {
    let all = [];
    if this.sheet == "eggs" { for a in this.goos { all.push([a.id, a.n, a.g, if this.can_parent(a) { "" } else if a.id == this.out { "Slipped out" } else if !this.grown(a) { "Too young" } else { "Not happy yet" }]); } }
    if this.sheet == "meadow" { for a in this.meadow { all.push([a.id, a.n, a.g, ""]); } }
    all
}
fn pages(n) { max((n + 11) / 12, 1) }

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.away != () { return card_spots([["take", "Collect"]]); }
    if this.asking() { return this.caller_spots(); }
    if this.show != () { return if this.show.kind == "egg" { [#{ id: "crack", x: 0.1, y: 0.35, w: 0.8, h: 0.95, label: "Tap the egg" }] } else { [#{ id: "welcome", x: 0.2, y: 1.42, w: 0.6, h: 0.13, label: "Welcome!" }] }; }
    if this.coax != () {
        if this.coax.done > 0.0 { return []; }
        let all = [#{ id: "later", x: 0.76, y: 0.03, w: 0.21, h: 0.09, label: "Later" }];
        if this.coax.food < 0 { for i in 0..3 { all.push(#{ id: "food " + i, x: 0.06 + i * 0.3, y: 1.27, w: 0.28, h: 0.27, label: "Offer " + gene_list(13)[this.coax.foods[i]] }); } }
        return all;
    }
    let all = [];
    if this.sheet == "book" { return this.book_spots(); }
    if this.sheet == "eggs" || this.sheet == "meadow" {
        all.push(#{ id: "close", x: 0.83, y: 0.035, w: 0.14, h: 0.1, label: "Close" });
        let list = this.listed();
        for i in 0..12 { let n = this.page * 12 + i; if n < list.len() { let b = grid_box(i); all.push(#{ id: "pick " + list[n][0], x: b[0], y: b[1], w: 0.29, h: 0.27, label: name_of(list[n][1]) + ", " + kind_name(kind_of(list[n][2])) + if list[n][3] == "" { "" } else { ". " + list[n][3] } }); } }
        if pages(list.len()) > 1 { all.push(#{ id: "before", x: 0.04, y: 1.44, w: 0.13, h: 0.12, label: "The page before" }); all.push(#{ id: "after", x: 0.83, y: 1.44, w: 0.13, h: 0.12, label: "The next page" }); }
        if this.sheet == "eggs" { all.push(#{ id: "lay", x: 0.2, y: 1.44, w: 0.6, h: 0.12, label: "Make an egg" }); }
        return all;
    }
    if this.sheet == "crew" {
        all.push(#{ id: "close", x: 0.83, y: 0.355, w: 0.13, h: 0.1, label: "Close" });
        for i in 0..4 { let c = this.crew_cost(i); all.push(#{ id: "hire " + i, x: 0.67, y: 0.5 + i * 0.235, w: 0.27, h: 0.13, label: if c == () { content("crew")[i].name + " is as good as it gets" } else { "Hire " + content("crew")[i].name + ", " + counted(c, "coin") } }); }
        return all;
    }
    if this.sheet == "gate" && this.guest != () {
        all.push(#{ id: "close", x: 0.83, y: 0.035, w: 0.14, h: 0.1, label: "Close" });
        for i in 0..3 { let one = this.guest[i]; all.push(#{ id: "invite " + i, x: 0.03 + i * 0.32, y: 0.5, w: 0.3, h: 0.86, label: "Invite " + name_of(one[0]) + ", a " + gene_list(9)[one[1][9]] + " goo that likes " + gene_list(10)[one[1][10]] }); }
        return all;
    }
    if this.home >= 0 {
        all.push(#{ id: "close", x: 0.83, y: 0.23, w: 0.14, h: 0.1, label: "Back to the zoo" });
        let i = if this.pick > 0 { this.at_goo(this.pick) } else { -1 };
        if i >= 0 {
            all.push(#{ id: "treat", x: 0.04, y: 1.43, w: 0.3, h: 0.12, label: "Give a treat" });
            all.push(#{ id: "move", x: 0.355, y: 1.43, w: 0.29, h: 0.12, label: "Move to another home" });
            all.push(#{ id: "rest", x: 0.66, y: 1.43, w: 0.3, h: 0.12, label: "Send to the meadow" });
        } else {
            let list = tools(); let costs = content("things");
            for i in 0..6 { let t = list[i]; all.push(#{ id: "tool " + t, x: 0.035 + i * 0.156, y: 1.16, w: 0.149, h: 0.13, label: if i == 5 { "Take something away" } else if i > 1 && i > this.lands { "Opens with another land" } else { title(t) + ", " + counted(costs[t], "coin") } }); }
            let things = gene_list(11); let most = pool(11, this.lands);
            for i in 0..10 { let t = things[i]; all.push(#{ id: "tool " + t, x: 0.035 + (i % 5) * 0.1872, y: 1.302 + (i / 5) * 0.142, w: 0.18, h: 0.134, label: if i > most { "Opens with another land" } else { title(t) + ", " + counted(costs[t], "coin") } }); }
        }
        if this.keys {
            this.look();
            if this.tool != "" { for i in 0..16 { let at = on_screen(home_x(this.home) + i % 4 + 0.5, 0.0, home_z(this.home) + i / 4 + 0.5); all.push(#{ id: "square " + i, x: at.x - 0.07, y: at.y - 0.05, w: 0.14, h: 0.1, label: "Square " + (i / 4 + 1) + ", " + (i % 4 + 1) }); } }
            for i in this.goos_in(this.home) { let a = this.goos[i]; let at = on_screen(a.x, 0.6, a.z); if this.tool == "" { all.push(#{ id: "goo " + a.id, x: at.x - 0.09, y: at.y - 0.1, w: 0.18, h: 0.2, label: name_of(a.n) }); } }
        }
        return all;
    }
    // The zoo itself
    if this.can_call() { let caller = this.caller_button(0.864, 0.25); if caller != () { all.push(caller); } }
    if this.moving > 0 { all.push(#{ id: "stay", x: 0.3, y: 1.452, w: 0.4, h: 0.115, label: "Stay there after all" }); }
    else {
        let names = [["eggs", "Eggs"], ["meadow", "Meadow"], ["crew", "Helpers"], ["book", "Book"]];
        for i in 0..4 { all.push(#{ id: names[i][0], x: 0.03 + i * 0.238, y: 1.452, w: 0.226, h: 0.12, label: names[i][1] }); }
        if this.out != 0 { all.push(#{ id: "coax", x: 0.175, y: 1.33, w: 0.65, h: 0.1, label: "Coax back the goo that slipped out" }); }
        else if this.guest != () { all.push(#{ id: "gate", x: 0.175, y: 1.33, w: 0.65, h: 0.1, label: "See who's at the gate" }); }
    }
    if this.land > 0 { all.push(#{ id: "left", x: 0.03, y: 1.33, w: 0.13, h: 0.1, label: "The land to the left" }); }
    if this.land < this.lands && this.land < 3 { all.push(#{ id: "right", x: 0.84, y: 1.33, w: 0.13, h: 0.1, label: "The land to the right" }); }
    if this.land >= this.lands { all.push(#{ id: "open land", x: 0.2, y: 0.86, w: 0.6, h: 0.14, label: "Open " + content("lands")[this.land].name + ", " + counted(content("lands")[this.land].cost, "coin") + " and " + counted(content("lands")[this.land].kinds, "kind") + " met" }); }
    else {
        this.look();
        for h in this.land * 3..this.land * 3 + 3 {
            let m = home_mid(h);
            let at = on_screen(m[0], 0.2, m[1]);
            if !this.homes[h].open { all.push(#{ id: "open " + h, x: at.x - 0.14, y: at.y - 0.055, w: 0.28, h: 0.11, label: "Open this home, " + counted(home_cost(h), "coin") }); }
            else if this.keys { all.push(#{ id: "home " + h, x: at.x - 0.16, y: at.y - 0.12, w: 0.32, h: 0.24, label: "Home " + (h + 1) + ", with " + counted(this.count_in(h), "goo") }); }
        }
        if this.land == 0 && this.moving == 0 { for i in 0..this.nests.len() { let p = nest_at(i); let at = on_screen(p[0], 0.5, p[1]); if this.keys || this.nests[i].t <= 0.0 { all.push(#{ id: "egg " + i, x: at.x - 0.07, y: at.y - 0.08, w: 0.14, h: 0.15, label: if this.nests[i].t <= 0.0 { "Hatch the egg" } else { "Warm the egg" } }); } } }
    }
    all
}
fn book_spots() {
    let all = [#{ id: "close", x: 0.83, y: 0.035, w: 0.14, h: 0.1, label: "Close" }];
    for i in 0..3 { all.push(#{ id: "tab " + i, x: 0.04 + i * 0.26, y: 0.045, w: 0.25, h: 0.085, label: ["Kinds", "Rare goos", "Looks"][i] }); }
    if this.page >= 200 { return all; }
    if this.page >= 100 { for i in 0..12 { all.push(#{ id: "rare " + i, x: 0.05 + (i % 3) * 0.305, y: 0.2 + (i / 3) * 0.275, w: 0.29, h: 0.26, label: if this.rares.contains(i) { content("rares")[i].name } else { "Somebody you haven't met" } }); } return all; }
    for i in 0..36 { let k = this.page * 36 + i; all.push(#{ id: "kind " + k, x: 0.035 + (i % 6) * 0.156, y: 0.24 + (i / 6) * 0.165, w: 0.15, h: 0.158, label: if ("k" + k) in this.book { kind_name(k) } else { "Not met yet: " + kind_says(k) } }); }
    all.push(#{ id: "before", x: 0.04, y: 0.145, w: 0.13, h: 0.085, label: "The page before" });
    all.push(#{ id: "after", x: 0.83, y: 0.145, w: 0.13, h: 0.085, label: "The next page" });
    if this.pick < 0 { let k = -this.pick - 1; if ("k" + k) in this.book && !this.is_here(k) { all.push(#{ id: "call", x: 0.6, y: 1.43, w: 0.36, h: 0.12, label: "Call them back" }); } }
    all
}

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.caller_spot(id) { return "keep"; }
    let at = id.split(" ");
    let n = if at.len() > 1 { let all = at[1].to_chars(); if all.len() > 0 && all[0] >= '0' && all[0] <= '9' { parse_int(at[1]) } else { 0 } } else { 0 };
    switch at[0] {
        "take" => this.take_away(),
        "crack" => this.crack(),
        "welcome" => this.welcome(),
        "later" => { this.coax = (); sound("tap"); }
        "food" => this.choose_food(n),
        "eggs" => { this.sheet = "eggs"; this.page = 0; this.two = []; sound("tap"); }
        "meadow" => { this.sheet = "meadow"; this.page = 0; sound("tap"); }
        "crew" => { this.sheet = "crew"; sound("tap"); }
        "book" => { this.sheet = "book"; this.page = 0; this.pick = 0; this.news = 0; sound("tap"); }
        "gate" => { this.sheet = "gate"; this.land = 0; sound("tap"); }
        "invite" => this.invite(n),
        "coax" => { let i = this.at_goo(this.out); this.land = this.goos[i].h / 3; this.begin_coax(); }
        "close" => { if this.sheet != "" { this.sheet = ""; this.pick = 0; this.page = 0; } else if this.pick > 0 { this.pick = 0; } else { this.home = -1; this.tool = ""; } sound("tap"); }
        "left" => { this.land = max(this.land - 1, 0); sound("tap"); }
        "right" => { this.land = min(this.land + 1, min(this.lands, 3)); sound("tap"); }
        "open" => if at[1] == "land" { this.open_land(); } else { this.open_home(n); },
        "home" => this.enter_home(n),
        "egg" => this.tap_egg(n),
        "stay" => { this.moving = 0; sound("tap"); }
        "tool" => if !this.tool_open(at[1]) { sound("no"); this.say_so("Opens with another land"); } else { this.tool = if this.tool == at[1] { "" } else { at[1] }; sound("tap"); },
        "square" => this.use_tool(n),
        "goo" => { this.pick = n; sound("tap"); }
        "treat" => { let i = this.at_goo(this.pick); if this.treat(i) { this.treats += 1; sound("eat"); } else { sound("no"); this.say_so(name_of(this.goos[i].n) + " is full for now"); } }
        "move" => { this.moving = this.pick; this.pick = 0; this.home = -1; this.tool = ""; sound("tap"); }
        "rest" => { let i = this.at_goo(this.pick); let a = this.goos.remove(i); if this.out == a.id { this.out = 0; } this.pick = 0; this.to_meadow(#{ id: a.id, n: a.n, g: a.g }); this.say_so(name_of(a.n) + " runs off to play in the meadow"); sound("tap"); }
        "hire" => this.hire(n),
        "lay" => this.lay(),
        "tab" => { this.page = n * 100; this.pick = 0; sound("tap"); }
        "before" | "after" => { let many = if this.sheet == "book" { 6 } else { pages(this.listed().len()) }; this.page = (this.page + if at[0] == "after" { 1 } else { many - 1 }) % many; this.pick = 0; sound("tap"); }
        "kind" | "rare" => { this.pick = -n - 1; sound("tap"); }
        "call" => { let one = this.book["k" + (-this.pick - 1)]; this.sheet = ""; this.pick = 0; this.page = 0; this.settle(one[1], one[0], false); sound("win"); }
        "pick" => {
            if this.sheet == "eggs" {
                let i = this.at_goo(n);
                if this.two.contains(n) { this.two.retain(|v| v != n); }
                else if !this.can_parent(this.goos[i]) { sound("no"); this.say_so(if !this.grown(this.goos[i]) { name_of(this.goos[i].n) + " is still a baby" } else { name_of(this.goos[i].n) + " has to be happier first" }); return "keep"; }
                else { if this.two.len() > 1 { this.two.remove(0); } this.two.push(n); }
                sound("tap");
            } else {
                // From the meadow, somebody goes to the home that suits them best
                let i = this.meadow.place_of("id", n);
                let a = this.meadow[i];
                let h = this.best_home(a.g, a.id);
                if h < 0 { sound("no"); this.say_so("Every home is full. Open another, or move somebody"); return "keep"; }
                this.meadow.remove(i);
                this.goos.push(new_goo(a.id, a.n, a.g, h, -100.0));
                this.page = 0; this.sheet = ""; this.land = h / 3; this.say_so(name_of(a.n) + " has moved in!"); sound("win");
            }
        }
        _ => return false
    }
    "keep"
}
fn enter_home(h) {
    if !this.homes[h].open { this.open_home(h); return; }
    if this.moving > 0 {
        let i = this.at_goo(this.moving);
        if i < 0 { this.moving = 0; return; }
        if this.goos[i].h != h {
            if !this.room_in(h) { sound("no"); this.say_so("Three goos live there already"); return; }
            let m = home_mid(h);
            this.goos[i].h = h; this.goos[i].x = m[0]; this.goos[i].z = m[1]; this.goos[i].st = "stand"; this.goos[i].t = 0.5; this.goos[i].calm = 30.0;
            if this.out == this.moving { this.out = 0; }
            this.say_so(name_of(this.goos[i].n) + " moved in"); sound("win");
        }
        this.moving = 0;
        return;
    }
    this.home = h; this.land = h / 3; this.pick = 0; this.tool = ""; sound("tap");
}
fn use_tool(i) {
    let h = this.home;
    let t = this.tool;
    if t == "" { return; }
    let has = this.homes[h].has[i];
    if t == "remove" {
        if has == "" { return; }
        this.coins += this.thing_cost(has); this.homes[h].has[i] = ""; this.homes[h].v += 1; sound("off"); return;
    }
    let g = gene_list(10).index_of(t);
    if g >= 0 {
        if this.homes[h].land[i] == g || !this.spend(this.thing_cost(t)) { return; }
        this.homes[h].land[i] = g; this.homes[h].v += 1; sound("paint"); return;
    }
    if has == t { return; }
    if has != "" { sound("no"); this.say_so("Something stands there already"); return; }
    if !this.spend(this.thing_cost(t)) { return; }
    this.homes[h].has[i] = t; this.homes[h].v += 1; sound("build");
}

/* ---- The view, and presses on the scene ---- */

fn look() {
    let p = this.zoom;
    let h = max(this.home, 0);
    let m = home_mid(h);
    let x = this.cx; let z = 6.7; let far = 17.0;
    if this.home >= 0 || this.zoom > 0.01 { if this.home < 0 { m = [this.cx, 6.7]; } x += (m[0] - x) * p; z += (m[1] + 1.55 - z) * p; far += (8.7 - far) * p; }
    camera(x, far * 0.76, z + far * 0.65, x, 0.0, z, 38);
}
fn on_press(x, y) {
    if this.talking() || this.away != () || this.asking() || this.show != () { return false; }
    if this.coax != () { if this.coax.food >= 0 { this.coax.hold = true; return "keep"; } return false; }
    this.keys = false;
    if this.sheet != "" { return false; }
    if y < 0.2 || (this.home >= 0 && y > pan_y()) { return false; }
    this.from = [x, y, this.cx, this.home, false];
    if this.home >= 0 && this.tool != "" { let i = this.square_at(x, y); if i >= 0 { this.use_tool(i); } }
    "keep"
}
fn square_at(x, y) {
    this.look();
    let at = on_ground(x, y, 0.0);
    if at == () { return -1; }
    let c = (at.x - home_x(this.home)).floor().to_int(); let r = (at.z - home_z(this.home)).floor().to_int();
    if c < 0 || r < 0 || c > 3 || r > 3 { -1 } else { r * 4 + c }
}
fn on_move(x, y) {
    if this.coax != () || this.from == () { return false; }
    if this.home >= 0 {
        if this.tool == "" || gene_list(10).index_of(this.tool) < 0 { return false; }
        let i = this.square_at(x, y);
        if i >= 0 && this.homes[this.home].land[i] != gene_list(10).index_of(this.tool) { this.use_tool(i); return "keep"; }
        return false;
    }
    let dx = x - this.from[0];
    if !this.from[4] && abs(dx) < 0.03 { return false; }
    this.from[4] = true;
    this.cx = limit(this.from[2] - dx * 11.0, 2.0, min(this.lands, 3) * 11.0 + 8.0);
    "keep"
}
fn on_release(x, y) {
    if this.coax != () { this.coax.hold = false; return "keep"; }
    if this.from == () { return false; }
    let from = this.from;
    this.from = ();
    if from[4] {
        let dx = x - from[0];
        this.land = limit(this.land + if dx < -0.12 { 1 } else if dx > 0.12 { -1 } else { 0 }, 0, min(this.lands, 3));
        return "keep";
    }
    this.look();
    if this.home >= 0 {
        if this.tool != "" { return "keep"; }
        let near = 0; let least = 0.13;
        for i in this.goos_in(this.home) { let a = this.goos[i]; let at = on_screen(a.x, 0.55, a.z); let far = distance(x, y, at.x, at.y); if far < least { least = far; near = a.id; } }
        this.pick = near; if near > 0 { sound("tap"); }
        return "keep";
    }
    if this.land == 0 && this.moving == 0 { for i in 0..this.nests.len() { let p = nest_at(i); let at = on_screen(p[0], 0.5, p[1]); if distance(x, y, at.x, at.y) < 0.08 { this.tap_egg(i); return "keep"; } } }
    let at = on_ground(x, y, 0.3);
    if at == () { return "keep"; }
    if this.out != 0 { let a = this.goos[this.at_goo(this.out)]; if distance(at.x, at.z, a.x, a.z) < 1.0 { this.begin_coax(); return "keep"; } }
    if this.land < this.lands {
        for h in this.land * 3..this.land * 3 + 3 { let hx = home_x(h); let hz = home_z(h); if at.x > hx - 0.2 && at.x < hx + 4.2 && at.z > hz - 0.3 && at.z < hz + 4.2 { this.enter_home(h); return "keep"; } }
        if this.land == 0 && this.moving == 0 && at.x > 5.8 && at.x < 10.2 && at.z > -0.5 && at.z < 4.2 { this.on_spot("eggs"); }
    }
    "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    let yes = key == "Enter" || key == " ";
    let back = key == "Backspace" || key == "Escape";
    if this.away != () { if yes { this.take_away(); return true; } return false; }
    if this.can_call() && this.caller_key(key) { return true; }
    if this.asking() { return false; }
    if this.show != () { if yes { if this.show.kind == "egg" { this.crack(); } else { this.welcome(); } return true; } return false; }
    if this.coax != () { if back { this.coax = (); return true; } return this.coax.food >= 0 && yes; }
    if back {
        if this.tool != "" { this.tool = ""; sound("tap"); return true; }
        if this.sheet != "" || this.home >= 0 { this.on_spot("close"); return true; }
        if this.moving > 0 { this.moving = 0; return true; }
        return false;
    }
    if this.sheet == "" && this.home < 0 && this.moving == 0 {
        let id = switch key { "e" => "eggs", "m" => "meadow", "h" => "crew", "b" => "book", "g" => if this.out != 0 { "coax" } else if this.guest != () { "gate" } else { "" }, "q" => "left", "r" => "right", _ => "" };
        if id != "" { if (id == "left" && this.land == 0) || (id == "right" && this.land >= min(this.lands, 3)) { return false; } this.on_spot(id); return true; }
    }
    if key.starts_with("Arrow") { this.keys = true; }
    false
}

/* ---- Drawing: small pictures ---- */

fn title(word) { let w = said(word); w.sub_string(0, 1).to_upper() + w.sub_string(1) }
// A ground, a thing, a food, or a temper, in a box `s` wide
fn icon(name, x, y, s) { picture(name, x, y, s, s, "light"); }
fn plate(b, color) { let d = if pressing(b.id) { 0.004 } else { 0.0 }; rect(b.x + d, b.y + d, b.w - d * 2.0, b.h - d * 2.0, min(b.h * 0.32, 0.036), color); }

/* ---- Drawing: goos ---- */

fn size_of(b) { [[1.0, 1.0], [0.84, 1.24], [1.22, 0.86], [0.76, 0.78], [1.18, 1.16]][b] }
// What solid_goo needs to show these genes, `size` wide
fn shown(size) {
    let g = this;
    let b = size_of(g[0]);
    let one = color_of(g[1]); let two = color_of(g[2]);
    let w = #{};
    if g[4] > 0 { w[gene_list(4)[g[4]]] = mix(one, "#ffffff", 0.16); }
    if g[5] > 0 { w[gene_list(5)[g[5]]] = ""; }
    if g[6] > 0 { w[gene_list(6)[g[6]]] = two; }
    if g[7] > 0 { w[gene_list(7)[g[7]]] = two; }
    #{ w: size * b[0], h: size * b[1], color: one, marks: gene_list(3)[g[3]], mark: two, glow: g[8], eyes: gene_list(12)[g[12]], wears: w }
}
fn draw_goo_at(g, name, x, y, z, size, turn, mood) { let s = g.shown(size); s.name = name; s.x = x; s.y = y; s.z = z; s.turn = turn; s.mood = mood; solid_goo(s); }
// (`this` is the goo itself. `watched` has the homes somebody is looking at)
fn draw_live(time, watched) {
    let t = this.g[9];
    let size = 1.2 * limit(0.58 + (time - this.born) / 45.0 * 0.42, 0.58, 1.0);
    let y = 0.0; let turn = this.turn;
    let mood = if this.heart > 0.0 { "joy" } else if this.joy < 32.0 { "angry" } else if this.joy < 46.0 { "sad" } else if this.joy > 82.0 && t != 4 { "joy" } else { "happy" };
    let sulks = this.joy < 32.0;
    if this.st == "move" {
        let part = 1.0 - max(this.t, 0.0) / long_of(t);
        switch t {
            0 => y = sin(part * 3.1416) * 0.75,
            1 => { let under = limit(min(part, 1.0 - part) * 5.0, 0.0, 1.0); y = -under * 1.5 * size; if under > 0.05 { for i in 0..5 { solid_ball(#{ x: this.x + sin(i * 1.26) * 0.4, y: 0.04, z: this.z + cos(i * 1.26) * 0.3, w: 0.36, h: 0.26 + 0.08 * wave(9.0, i), d: 0.44, color: "soil" }); } } }
            5 => { y = sin(part * 3.1416) * 0.12; }
            _ => {}
        }
    } else if !sulks {
        if t == 4 && this.heart <= 0.0 && this.t > 1.0 { mood = "asleep"; }
        if t == 5 && this.t > 0.6 { turn += (1.4 - this.t) * 450.0; }
    }
    if t == 2 && !sulks { y += 0.42 + wave(1.6, this.id) * 0.1; }
    let s = this.g.shown(size);
    // (A shy one makes itself small while somebody's looking)
    if t == 3 && this.st == "stand" && !sulks && this.heart <= 0.0 && watched.contains(this.h) { s.h = s.h * 0.6; s.w = s.w * 1.1; mood = "worried"; }
    s.name = "g" + this.id; s.x = this.x; s.y = y; s.z = this.z; s.turn = turn; s.mood = mood;
    solid_goo(s);
}
// A bubble with what it's missing, over its head
fn draw_bubble(big) {
    let at = on_screen(this.x, 1.55 * size_of(this.g[0])[1] + (if this.g[9] == 2 { 0.4 } else { 0.0 }) + if this.g[4] > 0 || this.g[5] > 0 { 0.3 } else { 0.0 }, this.z);
    if at == () || at.x < 0.0 || at.x > 1.0 || at.y < 0.2 { return; }
    let s = if big { 0.1 } else { 0.074 };
    let y = at.y - s * 1.1 + wave(2.0, this.id) * 0.004;
    if this.heart > 0.0 { sign("heart", at.x - s * 0.4, y + s * 0.2, s * 0.8, s * 0.76, "c0"); return; }
    if this.why == "" || (!big && this.joy > 72.0) { return; }
    plain_oval(at.x - s * 0.16, y + s * 0.94, s * 0.2, s * 0.2, "light");
    oval(at.x - s / 2.0, y, s, s, "light");
    let p = s * 0.6;
    let px = at.x - p / 2.0; let py = y + s * 0.2;
    switch this.why {
        "ground" => icon(gene_list(10)[this.g[10]], px, py, p),
        "thing" => icon(gene_list(11)[this.g[11]], px, py, p),
        "friend" => { icon(gene_list(9)[likes(this.g[9])], px, py, p); plain_sign("heart", px + p * 0.62, py + p * 0.62, p * 0.55, p * 0.5, "c0"); }
        _ => { icon(gene_list(9)[hates(this.g[9])], px, py, p); sign("cross", px + p * 0.5, py + p * 0.5, p * 0.7, p * 0.7, "bad"); }
    }
}

/* ---- Drawing: things made once ---- */

// A thing in a home, standing at x and z
fn build_thing(t, x, z, n) {
    switch t {
        "bush" => { solid_ball(#{ x: x, y: 0.34, z: z, w: 0.95, h: 0.86, d: 0.9, color: "leaves", look: "grass" }); for i in 0..4 { put_ball(x + [-0.3, 0.26, 0.02, 0.36][i], [0.5, 0.62, 0.36, 0.26][i], z + [0.28, 0.24, 0.44, 0.24][i], 0.13, "c0"); } }
        "tree" => solid_tree(#{ x: x, y: 0.0, z: z, w: 1.3, h: 1.9, color: "leaves", trunk: "bark", seed: n }),
        "pine" => solid_tree(#{ x: x, y: 0.0, z: z, w: 1.1, h: 2.0, color: "pine", trunk: "bark", seed: n, kind: "pine" }),
        "rock" => { solid_ball(#{ x: x - 0.1, y: 0.24, z: z, w: 0.8, h: 0.8, d: 0.72, color: "rock", look: "rock" }); solid_ball(#{ x: x + 0.3, y: 0.12, z: z + 0.18, w: 0.44, h: 0.4, d: 0.44, color: "rock", look: "rock" }); }
        "cave" => { solid_ball(#{ x: x, y: 0.2, z: z - 0.08, w: 1.06, h: 1.3, d: 0.9, color: "rock", look: "rock" }); solid_ball(#{ x: x, y: 0.24, z: z + 0.27, w: 0.56, h: 0.66, d: 0.3, color: "#2a2140" }); put_ball(x - 0.4, 0.1, z + 0.34, 0.24, "leaves"); }
        "ball" => { put_ball(x, 0.32, z, 0.64, "c0"); solid_can(#{ x: x, y: 0.32, z: z, w: 0.655, h: 0.17, roll: 26, tilt: 12, color: "light" }); }
        "cactus" => { solid_can(#{ x: x, y: 0.5, z: z, w: 0.34, h: 1.06, round: 0.16, color: "cactus" }); for s in [-1.0, 1.0] { solid_can(#{ x: x + s * 0.26, y: 0.5 + s * 0.08, z: z, w: 0.17, h: 0.34, round: 0.08, roll: 90, color: "cactus" }); solid_can(#{ x: x + s * 0.38, y: 0.65 + s * 0.08, z: z, w: 0.17, h: 0.38, round: 0.08, color: "cactus" }); } put_ball(x, 1.06, z, 0.2, "c0"); put_ball(x, 1.12, z, 0.1, "gold"); }
        "bell" => { for s in [-0.42, 0.42] { put_can(x + s, 0.5, z, 0.1, 1.0, "c8", 1.0); put_ball(x + s, 1.04, z, 0.16, "gold"); } solid_can(#{ x: x, y: 0.94, z: z, w: 0.08, h: 0.86, roll: 90, color: "c8" }); solid_can(#{ x: x, y: 0.64, z: z, w: 0.56, h: 0.4, top: 0.5, round: 0.04, color: "gold" }); put_can(x, 0.45, z, 0.62, 0.06, "gold", 1.0); put_ball(x, 0.4, z, 0.14, "bark"); }
        "glowcap" => { for p in [[0.0, 0.0, 1.0], [0.34, 0.2, 0.55], [-0.32, 0.22, 0.45]] { put_can(x + p[0], 0.24 * p[2], z + p[1], 0.2 * p[2], 0.5 * p[2], "#f3ead8", 0.8); solid_ball(#{ x: x + p[0], y: 0.54 * p[2], z: z + p[1], w: 0.76 * p[2], h: 0.42 * p[2], d: 0.76 * p[2], color: "#b58cff", look: "glow" }); } }
        "lamp" => { put_can(x, 0.05, z, 0.42, 0.1, "bark", 0.7); put_can(x, 0.5, z, 0.1, 0.9, "bark", 1.0); solid_ball(#{ x: x, y: 1.06, z: z, size: 0.46, color: "#ffe9a0", look: "glow" }); put_can(x, 1.3, z, 0.3, 0.1, "bark", 0.3); }
        _ => {}
    }
}
fn ground_color(v) { ["grass", "sand", "water", "snow", "moss"][v] }
// The squares of a ground as few pieces, so its edges are only where it ends
fn lay_ground(land, v, x, z) {
    let left = []; for s in land { left.push(s == v); }
    let y = [0.17, 0.13, 0.06, 0.2, 0.18][v];
    for i in 0..16 {
        if !left[i] { continue; }
        let r = i / 4; let c = i % 4;
        let w = 1; while c + w < 4 && left[r * 4 + c + w] { w += 1; }
        let d = 1; let more = true;
        while more && r + d < 4 { for k in c..c + w { if !left[(r + d) * 4 + k] { more = false; } } if more { d += 1; } }
        for a in r..r + d { for b in c..c + w { left[a * 4 + b] = false; } }
        let one = #{ x: x + c + w / 2.0, y: y - 0.25, z: z + r + d / 2.0, w: w + 0.02, h: 0.5, d: d + 0.02, round: if v == 2 { 0.0 } else { 0.07 }, color: ground_color(v), look: ["grass", "plain", "water", "plain", "grass"][v] };
        solid_block(one);
        // (Something small on it, so sand and snow aren't bare)
        for k in 0..w * d { let n = i * 7 + k * 3; if v == 1 { solid_ball(#{ x: x + c + k % w + luck(n) * 0.8 + 0.1, y: y, z: z + r + k / w + luck(n + 40) * 0.8 + 0.1, w: 0.16, h: 0.07, d: 0.13, color: "sand2" }); } else if v == 3 { solid_ball(#{ x: x + c + k % w + 0.5, y: y - 0.05, z: z + r + k / w + 0.3 + luck(n) * 0.4, w: 0.9, h: 0.24, d: 0.7, color: "snow" }); } }
    }
}
fn home_model(h) {
    let home = this.homes[h];
    let name = "home " + h;
    if model(name, home.v) {
        let x = home_x(h); let z = home_z(h);
        let rim = ["#f49ac0", "#ffc36b", "#8cc9f5", "#9a83e0"][h / 3];
        for s in [[2.0, -0.08, 4.36, 0.2], [2.0, 4.08, 4.36, 0.2]] { solid_block(#{ x: x + s[0], y: 0.14, z: z + s[1], w: s[2], h: 0.42, d: s[3], round: 0.09, color: rim }); }
        for s in [-0.08, 4.08] { solid_block(#{ x: x + s, y: 0.14, z: z + 2.0, w: 0.2, h: 0.42, d: 4.2, round: 0.09, color: rim }); }
        for a in [-0.08, 4.08] { for b in [-0.08, 4.08] { put_can(x + a, 0.3, z + b, 0.28, 0.66, "light", 0.8); put_ball(x + a, 0.68, z + b, 0.3, rim); } }
        if home.open {
            for v in 0..5 { lay_ground(home.land, v, x, z); }
            for i in 0..16 { if home.has[i] != "" { build_thing(home.has[i], x + i % 4 + 0.5, z + i / 4 + 0.5, h * 16 + i + 1); } }
        } else {
            solid_block(#{ x: x + 2.0, y: -0.1, z: z + 2.0, w: 4.0, h: 0.5, d: 4.0, color: ["#ff9dbf", "#ffbf7a", "#93bff5", "#7f70c9"][h / 3], look: "plain" });
            // (Not open yet: dots of clover, and a few pebbles)
            for i in 0..9 { let a = x + 0.5 + (i % 3) * 1.5; let b = z + 0.5 + (i / 3) * 1.5; if i % 2 == 0 { solid_ball(#{ x: a, y: 0.15, z: b, w: 0.7, h: 0.3, d: 0.6, color: "leaves", look: "grass" }); } else { solid_ball(#{ x: a, y: 0.17, z: b, w: 0.36, h: 0.22, d: 0.3, color: "rock", look: "rock" }); } }
        }
        end_model();
    }
    solid_model(name, #{});
}
fn nest_at(i) { [6.75 + i * 1.25, 2.9] }
fn build_nest(x, z, size) {
    solid_can(#{ x: x, y: 0.08 * size, z: z, w: 0.9 * size, h: 0.16 * size, color: "straw2" });
    for i in 0..16 { let a = i * 0.3927; solid_can(#{ x: x + sin(a) * 0.45 * size, y: (0.16 + 0.05 * (i % 3)) * size, z: z + cos(a) * 0.45 * size, w: 0.13 * size, h: 0.46 * size, round: 0.05 * size, turn: a * 57.3, roll: 90 + (i % 5 - 2) * 8, tilt: 0, color: if i % 2 == 0 { "straw" } else { "straw2" } }); }
}
fn land_model(l) {
    let name = "land " + l;
    if model(name) {
        let x = l * 11.0;
        // The ground goes on past the view at both ends
        let from = if l == 0 { x - 26.0 } else { x }; let to = if l == 3 { x + 37.0 } else { x + 11.0 };
        solid_block(#{ x: (from + to) / 2.0, y: -0.5, z: 0.0, w: to - from, h: 1.0, d: 60.0, color: ["lawn", "sand", "snow", "moss"][l], look: ["grass", "plain", "plain", "grass"][l] });
        let path = ["#ffbfcb", "#ffc79a", "#a9c8f2", "#a392ea"][l];
        for p in [[5.0, 6.0, 1.7, 12.6], [5.5, 5.0, 11.0, 1.6], [5.5, 11.0, 11.0, 1.6]] { solid_block(#{ x: x + p[0], y: -0.06, z: p[1], w: p[2], h: 0.26, d: p[3], round: 0.08, color: path }); }
        // Trees and hills behind, and a hedge between the lands
        for i in 0..7 {
            let n = l * 20 + i;
            let tx = x + 0.4 + i * 1.7 + luck(n) * 0.8; let tz = -2.0 - luck(n + 7) * 2.6;
            switch l {
                0 => solid_tree(#{ x: tx, y: 0.0, z: tz, w: 2.0 + luck(n + 3), h: 2.8 + luck(n + 5) * 1.2, color: if i % 3 == 1 { "blossom" } else { "leaves" }, trunk: "bark", seed: n + 1 }),
                1 => if i % 2 == 0 { build_palm(tx, tz, 2.4 + luck(n)); } else { solid_ball(#{ x: tx, y: 0.0, z: tz, w: 2.6, h: 1.0, d: 1.7, color: "sand2" }); },
                2 => { solid_tree(#{ x: tx, y: 0.0, z: tz, w: 1.8 + luck(n + 3), h: 3.0 + luck(n + 5) * 1.6, color: "pine", trunk: "bark", seed: n + 1, kind: "pine" }); solid_ball(#{ x: tx + 0.6, y: 0.0, z: tz + 0.9, w: 1.7, h: 0.7, d: 1.0, color: "snow" }); }
                _ => { put_can(tx, 0.8, tz, 0.5, 1.7, "#d9c8f0", 0.7); solid_ball(#{ x: tx, y: 1.8, z: tz, w: 2.0 + luck(n), h: 1.2, d: 2.0, color: ["#7f5fe0", "#4fb8c9", "#c065d8"][i % 3], look: "glow" }); }
            }
        }
        for i in 0..5 { solid_ball(#{ x: x + 1.0 + i * 2.6, y: -1.0, z: -9.0 - (i % 2) * 2.5, w: 7.0, h: 5.0 + (i * 7 % 3) * 1.4, d: 5.0, color: ["#7cc65a", "#f0cf92", "#dbeaff", "#4a4a9a"][l], look: if l == 0 { "grass" } else { "plain" } }); }
        if l < 3 { for z in [0.6, 1.8, 3.0, 7.0, 8.2, 9.4] { solid_ball(#{ x: x + 10.5, y: 0.3, z: z, w: 0.8, h: 0.95, d: 1.3, color: if l == 2 { "#a8d4c8" } else { "hedge" }, look: "grass" }); } }
        // Low flowers along the front
        for i in 0..14 { let n = l * 31 + i; put_ball(x + luck(n) * 11.0, 0.08, 12.6 + luck(n + 9) * 1.6, 0.2, ["c0", "c3", "light", "c9"][i % 4]); }
        switch l {
            0 => {
                // The nursery: a big round goo house, with the nests before it
                solid_ball(#{ x: x + 8.0, y: 0.6, z: 0.6, w: 3.4, h: 3.0, d: 2.4, color: "#ff9dc0" }); solid_ball(#{ x: x + 8.0, y: 0.5, z: 1.55, w: 1.1, h: 1.6, d: 0.8, color: "#6b2f5a" });
                for s in [-1.05, 1.05] { solid_ball(#{ x: x + 8.0 + s, y: 1.15, z: 1.42, w: 0.6, h: 0.6, d: 0.3, color: "light" }); solid_ball(#{ x: x + 8.0 + s, y: 1.15, z: 1.52, w: 0.4, h: 0.4, d: 0.25, color: "#ffe9a0", look: "glow" }); }
                for i in 0..5 { put_ball(x + 7.0 + i * 0.5, 2.0 + [0.0, 0.2, 0.26, 0.2, 0.0][i], 1.0, 0.36, ["light", "#ff6fa5"][i % 2]); }
                solid_can(#{ x: x + 8.0, y: 0.03, z: 2.7, w: 4.0, h: 0.16, d: 2.4, color: "#ffd3e2", round: 0.05 });
            }
            1 => {
                // The snack bar: visitors spend a little more
                solid_block(#{ x: x + 8.0, y: 0.55, z: 1.6, w: 3.0, h: 1.1, d: 1.2, round: 0.12, color: "#35c9c0" }); solid_block(#{ x: x + 8.0, y: 1.14, z: 1.7, w: 3.3, h: 0.14, d: 1.5, round: 0.06, color: "light" });
                for s in [-1.4, 1.4] { put_can(x + 8.0 + s, 1.7, 1.1, 0.14, 1.6, "light", 1.0); }
                for i in 0..7 { solid_block(#{ x: x + 6.44 + i * 0.52, y: 2.5, z: 1.5, w: 0.52, h: 0.16, d: 1.9, tilt: 14, round: 0.05, color: if i % 2 == 0 { "#ff6f61" } else { "light" } }); }
                for i in 0..3 { put_can(x + 7.2 + i * 0.7, 1.38, 1.9, 0.26, 0.38, ["c0", "c3", "c4"][i], 1.3); put_ball(x + 7.2 + i * 0.7, 1.6, 1.9, 0.28, ["#ffd0e2", "#fff2c0", "#d8f5b0"][i]); }
            }
            2 => {
                // The warm spring, which cheers everyone a little
                for i in 0..14 { let a = i * 0.4488; solid_ball(#{ x: x + 8.0 + sin(a) * 1.75, y: 0.1, z: 2.0 + cos(a) * 1.5, w: 0.9, h: 0.7, d: 0.8, color: "rock", look: "rock" }); }
                solid_can(#{ x: x + 8.0, y: 0.1, z: 2.0, w: 3.3, h: 0.3, d: 2.8, color: "#4fd0e0", look: "water" });
            }
            _ => {
                // The star tower
                solid_can(#{ x: x + 8.0, y: 1.5, z: 1.6, w: 2.0, h: 3.0, top: 0.62, round: 0.1, color: "#6a55c8" }); solid_ball(#{ x: x + 8.0, y: 3.1, z: 1.6, w: 1.7, h: 1.5, d: 1.7, color: "#9f8cf0" });
                solid_star(#{ x: x + 8.0, y: 4.4, z: 1.6, w: 1.2, h: 1.2, d: 0.4, color: "#ffe27a", look: "glow" });
                for i in 0..3 { solid_ball(#{ x: x + 7.55 + i * 0.45, y: 1.2 + i * 0.5, z: 2.42 - i * 0.13, w: 0.34, h: 0.42, d: 0.2, color: "#ffe9a0", look: "glow" }); }
            }
        }
        if l == 0 {
            // The gate
            for s in [-1.5, 1.5] { solid_can(#{ x: 5.0 + s, y: 0.9, z: 12.2, w: 0.5, h: 1.8, round: 0.08, color: "#8f6fe8" }); put_ball(5.0 + s, 1.95, 12.2, 0.66, "gold"); }
            for i in 0..9 { let a = i / 8.0 * 3.1416; put_ball(5.0 - cos(a) * 1.5, 1.95 + sin(a) * 0.95, 12.2, 0.4, ["c0", "c2", "c3", "c4", "c7", "c9", "c0", "c2", "c3"][i]); }
        }
        end_model();
    }
    solid_model(name, #{});
}
fn build_palm(x, z, high) {
    for i in 0..5 { put_can(x + i * i * 0.03, high * (i + 0.5) / 5.0, z, 0.34 - i * 0.03, high / 5.0 + 0.04, if i % 2 == 0 { "bark" } else { "#b98658" }, 0.8); }
    for i in 0..7 { let a = i * 51.4; solid_ball(#{ x: x + 0.5 + sin(a / 57.3) * 0.75, y: high - 0.05, z: z + cos(a / 57.3) * 0.75, w: 0.4, h: 0.14, d: 1.7, turn: a, tilt: 22, color: "leaves" }); }
}

/* ---- Drawing: the zoo ---- */

fn skies() { let l = content("lands")[min(this.land, 3)]; sky(l.sky[0], l.sky[1]); haze(l.sky[1], 26, 46); }
fn draw_places() {
    for l in 0..4 { if abs(l * 11.0 + 5.5 - this.cx) < 15.0 { land_model(l); for h in l * 3..l * 3 + 3 { this.home_model(h); } } }
}
fn draw_nests() {
    if this.cx > 14.0 { return; }
    if model("nest") { build_nest(0.0, 0.0, 1.0); end_model(); }
    for i in 0..this.nest_room() { let p = nest_at(i); solid_model("nest", #{ x: p[0], y: 0.1, z: p[1] }); }
    for i in 0..this.nests.len() {
        let e = this.nests[i]; let p = nest_at(i);
        let ready = e.t <= 0.0;
        draw_egg(e.g, p[0], 0.26, p[1], 0.62 * grow("egg" + e.a + e.b), if ready { wave(14.0, i) * 9.0 } else { wave(2.0, i) * 3.0 });
    }
}
fn draw_egg(g, x, y, z, size, roll) {
    let spin = roll / 57.3;
    solid_ball(#{ x: x + sin(spin) * size * 0.6, y: y + size * 0.6, z: z, w: size, h: size * 1.26, d: size, roll: roll, color: mix(color_of(g[1]), "#ffffff", 0.45) });
    for i in 0..7 { let a = [0.3, -0.5, 0.75, -0.1, -0.9, 0.55, 0.05][i]; let h = [0.34, 0.2, -0.1, -0.22, -0.16, -0.4, 0.5][i]; let r = sqrt(1.0 - h * h * 0.9); let ex = sin(a) * r * 0.46 * size; let ey = h * 0.63 * size + size * 0.6; solid_ball(#{ x: x + ex * cos(spin) + ey * sin(spin), y: y + ey * cos(spin) - ex * sin(spin), z: z + cos(a) * r * 0.46 * size, w: size * 0.2, h: size * 0.22, d: size * 0.12, turn: a * 57.3, tilt: -h * 50.0, color: color_of(g[2]) }); }
}
fn visitor_wears(f) { let n = f.look % 19; if n < 10 { [["party_hat", "straw_hat", "beanie", "bow", "top_hat", "sprout", "headphones", "flowers", "glasses", "balloon"][n]] } else { [] } }
fn crew_wears(i) { [["straw_hat", "flower"], ["chef_hat"], ["flowers", "scarf"], ["helmet", "backpack"]][i] }
fn draw_crew() {
    for i in 0..4 { if this.crew[i] > 0 { let c = content("crew")[i]; let m = this.land * 11.0; let p = [[3.4, 11.2], [4.35, 5.3], [9.6, 4.9], [6.8, 11.3]][i]; solid_goo(#{ name: "crew" + i, x: m + p[0] + wave(0.35, i * 2) * 0.35, y: 0.08, z: p[1], size: 0.74, color: c.color, eyes: c.eyes, mood: "happy", wears: crew_wears(i) }); } }
}
fn draw_zoo() {
    this.skies();
    this.look();
    this.draw_places();
    this.draw_nests();
    let watched = []; for f in this.folk { if f.st == "look" { watched.push(f.at); } }
    let time = this.time; let out = this.out;
    for i in 0..this.goos.len() { if abs(this.goos[i].x - this.cx) < 8.5 && (this.home < 0 || this.goos[i].h == this.home || this.zoom < 0.9) { if this.goos[i].id == out { solid_goo_out(this.goos[i], time); } else { this.goos[i].draw_live(time, watched); } } }
    for f in this.folk { if abs(f.x - this.cx) < 8.0 { solid_goo(#{ name: "v" + f.id, x: f.x, y: 0.07, z: f.z, size: 0.56 + (f.look % 5) * 0.02, color: color_of(f.look % 12), turn: f.turn, mood: if f.heart > 0.0 { "joy" } else { "happy" }, wears: visitor_wears(f) }); } }
    this.draw_crew();
    if this.guest != () && this.land == 0 { for i in 0..3 { draw_goo_at(this.guest[i][1], "guest" + this.guest[i][0], 5.0 + (i - 1) * 1.3, 0.05, 13.1, 0.95, 0, "happy"); } }
    // Mist over a land that isn't open yet
    for l in this.lands..4 { if abs(l * 11.0 + 5.5 - this.cx) < 13.0 { for i in 0..9 { solid_ball(#{ x: l * 11.0 + 1.2 + (i % 3) * 4.2 + wave(0.3, i) * 0.4, y: 1.0, z: 0.6 + (i / 3) * 4.3, w: 5.6, h: 2.2, d: 4.4, color: fade("mist", 0.62) }); } } }
    this.look();
    let big = this.home >= 0;
    if this.sheet == "" { let near = abs(this.cx - this.land * 11.0 - 5.0) < 3.0; for i in 0..this.goos.len() { let h = this.goos[i].h; if this.goos[i].id != out && (if big { h == this.home } else { near && h / 3 == this.land }) { this.goos[i].draw_bubble(big); } } }
    if this.out != 0 && !big { let i = this.at_goo(this.out); if i >= 0 && this.goos[i].h / 3 == this.land { let a = this.goos[i]; let at = on_screen(a.x, 1.5, a.z); if at != () { sign("shield", at.x - 0.034, at.y - 0.05, 0.068, 0.076, "bad"); text("!", at.x, at.y - 0.014, 0.056, "light"); } } }
}
fn solid_goo_out(a, time) { draw_goo_at(a.g, "g" + a.id, a.x + wave(1.3, 0) * 0.5, 0.08, a.z, 1.2, wave(0.65, 1) * 60.0, "surprised"); }

/* ---- Drawing: over the zoo ---- */

fn draw_top() {
    coin_badge(short(this.coins), 0.03, 0.03, 0.28);
    badge("star", "gold", counted(this.kinds(), "kind"), 0.33, 0.03, 0.31);
    badge(counted(this.goos.len() + this.meadow.len(), "goo"), 0.66, 0.03, 0.31);
    let all = content("goals");
    if this.goal >= all.len() { return; }
    let g = all[this.goal];
    let now = min(this.goal_now(g), g.n);
    rect(0.03, 0.125, 0.94, 0.088, 0.032, "panel");
    let line = g.says;
    text_left(line, 0.06, 0.158, min(0.037, 1.2 / line.len()), "ink");
    rect(0.06, 0.181, 0.6, 0.017, 0.008, "#d9d2ea"); if now > 0 { rect(0.06, 0.181, 0.6 * now / g.n, 0.017, 0.008, "good"); }
    text_right(now + " of " + g.n, 0.77, 0.189, 0.032, "ink");
    coins_text(g.pays, 0.8, 0.169, 0.042, "ink");
}
fn draw_home(spots) {
    let h = this.home;
    let i = if this.pick > 0 { this.at_goo(this.pick) } else { -1 };
    if this.tool == "" && i < 0 && this.count_in(h) > 0 { hint("Tap a goo to see what it likes", pan_y() - 0.055); }
    else if this.tool != "" { hint(if gene_list(10).contains(this.tool) { "Slide over the squares to paint" } else if this.tool == "remove" { "Tap something to take it away" } else { "Tap a square to put it there" }, pan_y() - 0.055); }
    rect(0.012, pan_y(), 0.976, 0.52, 0.05, "panel");
    if i >= 0 { this.draw_goo_card(this.goos[i], pan_y() + 0.02, spots); }
    else { text_left("Paint the ground, then add things", 0.05, pan_y() + 0.036, 0.034, "soft"); }
    let costs = content("things");
    for b in spots {
        if b.id.starts_with("tool ") {
            let t = b.id.sub_string(5);
            let on = b.label != "Opens with another land";
            let mine = this.tool == t;
            plate(b, if mine { "gold" } else if on { "#e9e3f6" } else { "#cfc9dc" });
            if on {
                icon(t, b.x + b.w / 2.0 - 0.036, b.y + 0.01, 0.072);
                if t == "remove" { text("Remove", b.x + b.w / 2.0, b.y + b.h - 0.025, 0.029, "ink"); }
                else { let c = costs[t]; let s = 0.031; coins_text(c, b.x + b.w / 2.0 - coins_wide(c, s) / 2.0, b.y + b.h - 0.025, s, if this.coins < c { "bad" } else { "ink" }); }
            } else { icon(t, b.x + b.w / 2.0 - 0.03, b.y + 0.014, 0.06); rect(b.x, b.y, b.w, b.h, 0.036, "#cfc9dcb0"); text("Later", b.x + b.w / 2.0, b.y + b.h - 0.025, 0.029, "ink"); }
        }
    }
}
fn row_of(y, pic, words, good) {
    icon(pic, 0.06, y, 0.058);
    text_left(words, 0.135, y + 0.031, min(0.038, 1.05 / max(words.len(), 1)), "ink");
    sign(if good { "check" } else { "cross" }, 0.83, y + 0.008, 0.042, 0.042, if good { "good" } else { "bad" });
}
fn draw_goo_card(a, y, spots) {
    let r = this.judge(a.g, a.h, a.id);
    text_left(name_of(a.n), 0.05, y + 0.03, 0.052, "ink");
    text_right(gene_list(9)[a.g[9]] + " " + kind_name(kind_of(a.g)), 0.95, y + 0.03, 0.036, "soft");
    bar(a.joy / 100.0, 0.05, y + 0.06, 0.9, 0.03, if a.joy < 32.0 { "bad" } else if a.joy < 70.0 { "gold" } else { "good" });
    let ground = gene_list(10)[a.g[10]];
    row_of(y + 0.102, ground, title(ground) + ", " + r.ground + " of 5 squares", r.ground > 4);
    let thing = gene_list(11)[a.g[11]];
    row_of(y + 0.166, thing, "A " + thing + " to enjoy", r.thing);
    if r.foe != "" { row_of(y + 0.23, gene_list(9)[hates(a.g[9])], "Can't stand living with " + r.foe, false); }
    else { row_of(y + 0.23, gene_list(9)[likes(a.g[9])], "A " + gene_list(9)[likes(a.g[9])].to_lower() + " friend", r.friend); }
    let b = spot_named(spots, "treat");
    plate(b, if a.treat > 0.0 { "off" } else { "c0" }); icon(gene_list(13)[a.g[13]], b.x + 0.022, b.y + 0.026, 0.066); text(if a.treat > 0.0 { "Full" } else { "Treat" }, b.x + 0.19, b.y + 0.062, 0.046, "light");
    draw_button(spot_named(spots, "move"), "Move", "button", true);
    draw_button(spot_named(spots, "rest"), "Meadow", "off", true);
}
fn draw_bar(spots) {
    for b in spots {
        switch b.id {
            "eggs" | "meadow" | "crew" | "book" => {
                plate(b, #{ eggs: "c0", meadow: "good", crew: "c2", book: "button" }[b.id]);
                let s = 0.056; let x = b.x + b.w / 2.0 - s / 2.0; let y = b.y + 0.011;
                switch b.id {
                    "eggs" => { oval(x + 0.006, y, s - 0.012, s, "#fff3df"); plain_oval(x + 0.017, y + 0.014, 0.012, 0.012, "c0"); plain_oval(x + 0.03, y + 0.029, 0.012, 0.012, "c7"); }
                    "meadow" => sign("flower", x, y, s, s, "light"),
                    "crew" => goo(#{ x: x - 0.004, y: y - 0.004, size: s + 0.008, color: "c7", name: "crewface" }),
                    _ => { rect(x, y + 0.004, s, s - 0.008, 0.01, "light"); plain_rect(x + s * 0.47, y + 0.004, s * 0.06, s - 0.008, "button"); sign("star", x + s * 0.55, y + 0.014, s * 0.38, s * 0.38, "gold"); }
                }
                text(#{ eggs: "Eggs", meadow: "Meadow", crew: "Helpers", book: "Book" }[b.id], b.x + b.w / 2.0, b.y + 0.094, 0.036, "light");
                let n = switch b.id { "meadow" => this.meadow.len(), "book" => this.news, _ => 0 };
                if n > 0 { oval(b.x + b.w - 0.05, b.y - 0.012, 0.056, 0.056, "bad"); text("" + n, b.x + b.w - 0.022, b.y + 0.017, 0.032, "light"); }
            }
            "coax" => { let i = this.at_goo(this.out); draw_button(b, name_of(this.goos[i].n) + " slipped out! Coax", "bad", true); }
            "gate" => draw_button(b, "Someone's at the gate!", "good", true),
            "stay" => draw_button(b, "Never mind", "off", true),
            "left" | "right" => { plate(b, "button"); sign("arrow", b.x + 0.036, b.y + 0.022, 0.058, 0.056, "light", if b.id == "left" { 180 } else { 0 }); }
            "open land" => {
                let l = content("lands")[this.land];
                let ready = this.kinds() >= l.kinds && this.coins >= l.cost;
                rect(b.x - 0.08, b.y - 0.23, b.w + 0.16, 0.4, 0.06, "panel");
                text(l.name, 0.5, b.y - 0.17, 0.066, "ink"); text(l.about, 0.5, b.y - 0.11, fits(l.about, 0.68, 0.038), "soft");
                text(min(this.kinds(), l.kinds) + " of " + l.kinds + " kinds met", 0.5, b.y - 0.05, 0.042, if this.kinds() >= l.kinds { "good" } else { "ink" });
                plate(b, if ready { "good" } else { "off" }); let s = 0.06; coins_text(l.cost, 0.5 - coins_wide(l.cost, s) / 2.0, b.y + 0.07, s, "light");
            }
            _ => if b.id.starts_with("open ") { let c = home_cost(parse_int(b.id.sub_string(5))); plate(b, if this.coins >= c { "good" } else { "off" }); text("Open", b.x + b.w / 2.0, b.y + 0.034, 0.038, "light"); coins_text(c, b.x + b.w / 2.0 - coins_wide(c, 0.04) / 2.0, b.y + 0.077, 0.04, "light"); }
        }
    }
    if this.land < this.lands && (this.moving > 0 || (this.out == 0 && this.guest == ())) { let l = content("lands")[this.land].name; let w = l.len() * 0.024 + 0.09; rect(0.5 - w / 2.0, 1.342, w, 0.076, 0.038, "shade"); text(if this.moving > 0 { "Tap a home for " + name_of(this.goos[max(this.at_goo(this.moving), 0)].n) } else { l }, 0.5, 1.381, if this.moving > 0 { 0.03 } else { 0.042 }, "light"); }
    if this.land == 0 && this.moving == 0 && this.sheet == "" { this.look(); for i in 0..this.nests.len() { let e = this.nests[i]; let p = nest_at(i); let at = on_screen(p[0], 1.35, p[1]); if e.t > 0.0 { bar(1.0 - e.t / e.all, at.x - 0.05, at.y - 0.01, 0.1, 0.022, "gold"); } else { let s = 0.062 + wave(5.0, 0) * 0.006; sign("heart", at.x - s / 2.0, at.y - 0.04, s, s, "c0"); } } }
}
fn draw_crew_sheet(spots) {
    rect(0.02, 0.33, 0.96, 1.13, 0.055, "panel");
    text_left("Helpers", 0.07, 0.405, 0.062, "ink");
    draw_close(spots);
    let all = content("crew");
    for i in 0..4 {
        let c = all[i]; let y = 0.475 + i * 0.235;
        rect(0.05, y, 0.9, 0.222, 0.04, "#e9e3f6");
        goo(#{ name: "face" + i, x: 0.075, y: y + 0.045, size: 0.135, color: c.color, eyes: c.eyes, mood: if this.crew[i] > 0 { "joy" } else { "happy" } });
        sign(["leaf", "crown", "flower", "shield"][i], 0.117, y + 0.016, 0.052, 0.046, ["c3", "light", "c0", "c2"][i]);
        text_left(c.name, 0.24, y + 0.05, 0.048, "ink");
        let half = c.about.split("|");
        for k in 0..half.len() { text_left(half[k], 0.24, y + 0.097 + k * 0.038, 0.03, "soft"); }
        for k in 0..3 { plain_oval(0.24 + k * 0.034, y + 0.182, 0.024, 0.024, if k < this.crew[i] { "good" } else { "#c9c2da" }); }
        let b = spot_named(spots, "hire " + i); let cost = this.crew_cost(i);
        b.y = y + 0.045;
        plate(b, if cost != () && this.coins >= cost { "good" } else { "off" });
        if cost == () { text("Done", b.x + b.w / 2.0, b.y + 0.066, 0.046, "light"); } else { text(if this.crew[i] == 0 { "Hire" } else { "Better" }, b.x + b.w / 2.0, b.y + 0.04, 0.038, "light"); coins_text(cost, b.x + b.w / 2.0 - coins_wide(cost, 0.044) / 2.0, b.y + 0.09, 0.044, "light"); }
    }
}
fn draw_close(spots) { let b = spot_named(spots, "close"); if b == () { return; } plate(b, "off"); sign("cross", b.x + b.w / 2.0 - 0.027, b.y + b.h / 2.0 - 0.027, 0.054, 0.054, "light"); }

/* ---- Drawing: pages of goos, in rows on a wall ---- */

fn wall(wide, top, low) {
    sky(top, low);
    camera_flat(0, 0, 10, 0, 0, 0, wide);
    solid_block(#{ x: 0, y: 0, z: -4, w: wide * 5.0, h: wide * 5.0, d: 1, color: low });
}
fn wall_x(x, wide) { (x - 0.5) * wide }
fn wall_y(y, wide) { (0.8 - y) * wide / 0.9766 }
fn draw_list(spots) {
    let eggs = this.sheet == "eggs";
    wall(5.0, "page1", "page1");
    let list = this.listed();
    for i in 0..12 {
        let n = this.page * 12 + i;
        if n >= list.len() { break; }
        let b = grid_box(i); let one = list[n];
        let mine = this.two.contains(one[0]);
        solid_block(#{ x: wall_x(b[0] + 0.145, 5.0), y: wall_y(b[1] + 0.135, 5.0), z: -1.6, w: 1.42, h: 1.36, d: 0.1, round: 0.05, color: if mine { "gold" } else if one[3] == "" { "page2" } else { "page3" } });
        draw_goo_at(one[2], "g" + one[0], wall_x(b[0] + 0.145, 5.0), wall_y(b[1] + 0.17, 5.0) - 0.05, 0.0, 0.6, if mine { 0 } else { 14 }, if mine { "joy" } else if one[3] == "" { "happy" } else { "sleepy" });
    }
    text_left(if eggs { "Choose two parents" } else { "The meadow" }, 0.05, 0.085, 0.062, "light");
    let more = if eggs { "Their egg mixes both. Nests: " + this.nests.len() + " of " + this.nest_room() } else if list.len() == 0 { "Goos with no home wait here. Nobody does now." } else { "Tap a goo to find it a home" };
    text_left(more, 0.05, 0.16, min(0.037, 1.5 / more.len()), "light");
    if eggs && list.len() == 0 { text("Nobody lives here yet", 0.5, 0.7, 0.05, "light"); }
    for i in 0..12 { let n = this.page * 12 + i; if n < list.len() { let b = grid_box(i); let one = list[n]; text(name_of(one[1]), b[0] + 0.145, b[1] + 0.206, 0.038, "ink"); let w = if one[3] == "" { kind_name(kind_of(one[2])) } else { one[3] }; text(w, b[0] + 0.145, b[1] + 0.234, fits(w, 0.26, 0.027), "soft"); } }
    draw_close(spots);
    this.draw_pages(spots);
    if eggs { let b = spot_named(spots, "lay"); draw_button(b, if this.nests.len() >= this.nest_room() { "The nests are full" } else if this.two.len() < 2 { "Choose " + (2 - this.two.len()) + " more" } else { "Make an egg" }, "good", this.two.len() > 1 && this.nests.len() < this.nest_room()); }
}
fn draw_pages(spots) { for id in ["before", "after"] { let b = spot_named(spots, id); if b != () { plate(b, "button"); sign("arrow", b.x + b.w / 2.0 - 0.028, b.y + b.h / 2.0 - 0.027, 0.056, 0.054, "light", if id == "before" { 180 } else { 0 }); } } }
fn draw_book(spots) {
    wall(10.0, "page1", "page1");
    let tab = if this.page >= 200 { 2 } else if this.page >= 100 { 1 } else { 0 };
    if tab == 0 {
        for i in 0..36 {
            let k = this.page * 36 + i;
            let b = spots[4 + i];
            let x = wall_x(b.x + b.w / 2.0, 10.0); let y = wall_y(b.y + b.h / 2.0, 10.0);
            let got = this.book["k" + k];
            solid_block(#{ x: x, y: y, z: -2.6, w: 1.46, h: 1.52, d: 0.1, round: 0.05, color: if this.pick == -k - 1 { "gold" } else if got == () { "#5b4f92" } else { "page2" } });
            if got != () { draw_goo_at(got[1], "k" + k, x, y - 0.6, 0.0, 0.62, 12, "happy"); }
        }
        for i in 0..36 { let k = this.page * 36 + i; if !(("k" + k) in this.book) { let b = spots[4 + i]; text("?", b.x + b.w / 2.0, b.y + b.h / 2.0, 0.066, "#ffffff70"); } }
        let ears = if this.page == 0 { "No ears" } else { title(gene_list(4)[this.page]) };
        let have = 0; for i in 0..36 { if ("k" + (this.page * 36 + i)) in this.book { have += 1; } }
        text(ears + ", " + have + " of 36", 0.5, 0.188, 0.048, "light");
        this.draw_pages(spots);
        let k = -this.pick - 1;
        if k >= 0 {
            let met = ("k" + k) in this.book; let words = if met { kind_says(k) } else { "Look for " + kind_says(k).to_lower() };
            text_left(if met { kind_name(k) } else { "Not met yet" }, 0.05, 1.29, 0.058, "light"); text_left(words, 0.05, 1.36, min(0.038, 1.6 / words.len()), "light");
            let b = spot_named(spots, "call"); if b != () { draw_button(b, "Call back", "good", true); }
        } else { text(if demo() { this.kinds() + " of 216 kinds met" } else { "You've met " + this.kinds() + " of 216 kinds" }, 0.5, 1.33, 0.05, "light"); text("Each row has another back, each column another tail", 0.5, 1.395, 0.032, "light"); }
    } else if tab == 1 {
        let all = content("rares");
        for i in 0..12 {
            let b = spots[4 + i];
            let x = wall_x(b.x + b.w / 2.0, 10.0); let y = wall_y(b.y + b.h / 2.0, 10.0);
            let got = this.rares.contains(i);
            solid_block(#{ x: x, y: y, z: -2.6, w: 2.8, h: 2.55, d: 0.1, round: 0.08, color: if this.pick == -i - 1 { "gold" } else if got { "page2" } else { "#5b4f92" } });
            if got { draw_goo_at(all[i].g, "r" + i, x, y - 0.6, 0.0, 1.05, 10, "joy"); }
        }
        for i in 0..12 {
            let b = spots[4 + i];
            if this.rares.contains(i) { text(all[i].name, b.x + b.w / 2.0, b.y + 0.226, 0.036, "ink"); continue; }
            // What its home needs, as pictures
            text("?", b.x + b.w / 2.0, b.y + 0.062, 0.09, "#ffffff80");
            let list = []; for w in all[i].land_of { list.push([gene_list(10)[w[0]], "" + w[1]]); } for t in all[i].has { list.push([t, ""]); }
            let s = min(0.056, 0.27 / list.len() - 0.01); let w = list.len() * (s + 0.01);
            for j in 0..list.len() { let ix = b.x + b.w / 2.0 - w / 2.0 + j * (s + 0.01) + 0.005; icon(list[j][0], ix, b.y + 0.128, s); if list[j][1] != "" { text(list[j][1], ix + s / 2.0, b.y + 0.212, 0.036, "light"); } }
        }
        let i = -this.pick - 1;
        if i >= 0 && i < 12 { let r = all[i]; let place = content("lands")[r.land].name; let words = if this.rares.contains(i) { r.about } else { "Comes by itself to a home in " + place }; text(if this.rares.contains(i) { r.name } else { "Who could it be?" }, 0.5, 1.37, 0.054, "light"); text(words, 0.5, 1.44, min(0.038, 1.65 / words.len()), "light"); }
        else { text(this.rares.len() + " of 12 rare goos have come", 0.5, 1.37, 0.05, "light"); text("Make a home with what's shown, and leave room in it", 0.5, 1.44, 0.032, "light"); }
    } else {
        // Every part there is, with those met so far
        let y = 0.2; let many = 0;
        for i in [1, 0, 3, 4, 5, 6, 7, 8] {
            let names = switch i { 1 => ["Pink", "Red", "Orange", "Gold", "Lime", "Green", "Mint", "Sky", "Blue", "Violet", "Plum", "Rose", "White", "Night", "Honey"], 8 => ["", "Glows"], _ => gene_list(i) };
            text_left(gene_name(i), 0.05, y + 0.03, 0.042, "light");
            let from = if i < 2 { 0 } else { 1 };
            for v in from..names.len() {
                let got = this.looks.contains(i * 20 + v);
                if got { many += 1; }
                let n = v - from; let cols = if i == 1 { 8 } else { 4 };
                let w = 0.76 / cols;
                let x = 0.21 + (n % cols) * w; let top = y + (n / cols) * 0.072;
                if i == 1 { if got { oval(x + 0.012, top, 0.06, 0.06, color_of(v)); } else { plain_oval(x + 0.012, top, 0.06, 0.06, "#5b4f92"); text("?", x + 0.042, top + 0.031, 0.036, "#ffffff80"); } }
                else { rect(x, top, w - 0.012, 0.06, 0.026, if got { "page2" } else { "#5b4f92" }); let word = if got { title(names[v]).split(" ")[0] } else { "?" }; text(word, x + (w - 0.012) / 2.0, top + 0.031, fits(word, w - 0.03, 0.034), if got { "ink" } else { "#ffffff80" }); }
            }
            y += ((names.len() - from + (if i == 1 { 7 } else { 3 })) / (if i == 1 { 8 } else { 4 })) * 0.072 + 0.028;
        }
        text(many + " of 44 looks found", 0.5, 1.47, 0.05, "light");
    }
    for i in 0..3 { let b = spots[1 + i]; plate(b, if i == tab { "gold" } else { "button" }); text(["Kinds", "Rare", "Looks"][i], b.x + b.w / 2.0, b.y + 0.043, 0.044, if i == tab { "ink" } else { "light" }); }
    draw_close(spots);
}

/* ---- Drawing: the gate, the egg, and coaxing ---- */

fn draw_gate(spots) {
    this.skies();
    camera(5.0, 3.4, 21.5, 5.0, 0.75, 13.0, 34);
    this.draw_places();
    for f in this.folk { if abs(f.x - 5.0) < 7.0 { solid_goo(#{ name: "v" + f.id, x: f.x, y: 0.07, z: f.z, size: 0.46, color: color_of(f.look % 12), turn: f.turn, wears: visitor_wears(f) }); } }
    for i in 0..3 { let one = this.guest[i]; draw_goo_at(one[1], "guest" + one[0], 5.0 + (i - 1) * 1.74, 0.0, 13.6, 0.98, (1 - i) * 8, if pressing("invite " + i) { "joy" } else { "happy" }); }
    text("Who'd like to stay?", 0.47, 0.095, 0.066, "ink"); let line = "One can come in today. They're all friendly."; text(line, 0.47, 0.165, 0.036, "ink");
    draw_close(spots);
    for i in 0..3 {
        let one = this.guest[i]; let g = one[1]; let x = 0.03 + i * 0.32;
        rect(x, 0.95, 0.3, 0.41, 0.04, "panel");
        text(name_of(one[0]), x + 0.15, 0.995, 0.046, "ink");
        icon(gene_list(9)[g[9]], x + 0.03, 1.035, 0.044); text_left(gene_list(9)[g[9]], x + 0.085, 1.058, 0.036, "soft");
        icon(gene_list(10)[g[10]], x + 0.05, 1.105, 0.09); icon(gene_list(11)[g[11]], x + 0.16, 1.105, 0.09);
        let unmet = !(("k" + kind_of(g)) in this.book);
        text(if unmet { "New kind!" } else { "Met before" }, x + 0.15, 1.225, 0.035, if unmet { "bad" } else { "soft" });
        rect(x + 0.025, 1.258, 0.25, 0.08, 0.034, "good"); text("Invite", x + 0.15, 1.299, 0.042, "light");
    }
}
fn draw_show() {
    let s = this.show;
    this.skies();
    camera(0, 2.7, 7.4, 0, if s.kind == "egg" { 0.85 } else { 0.5 }, 0, 36);
    solid_block(#{ x: 0, y: -0.5, z: -8, w: 60, h: 1, d: 40, color: "lawn", look: "grass" });
    if model("glade") { for i in 0..11 { solid_tree(#{ x: -9.0 + i * 1.8, y: 0.0, z: -6.0 - luck(i + 60) * 3.0, w: 2.6, h: 3.6 + luck(i), color: if i % 3 == 0 { "blossom" } else { "leaves" }, trunk: "bark", seed: i + 200 }); } for i in 0..18 { put_ball(-5.0 + luck(i + 5) * 10.0, 0.06, -3.5 + luck(i + 80) * 4.2, 0.17, ["c0", "c3", "light", "c9"][i % 4]); } build_nest(0.0, 0.0, 2.3); end_model(); }
    solid_model("glade", #{});
    if s.kind == "egg" {
        let kick = max(0.0, 0.5 - s.t) * 2.0;
        draw_egg(s.g, 0.0, 0.18, 0.0, 1.45 * (1.0 + s.taps * 0.04), wave(5.0 + s.taps * 2.0, 0) * (3.0 + s.taps * 2.5) + sin(s.t * 40.0) * kick * 12.0);
        let at = on_screen(0.0, 1.35, 0.75);
        for i in 0..s.taps { let d = [-1.0, 1.0][i % 2]; let x = at.x; let y = at.y + i * 0.05; tube([[x, y], [x + d * 0.03, y - 0.025], [x + d * 0.055, y + 0.012], [x + d * 0.09, y - 0.02], [x + d * 0.115, y + 0.012]], 0.009, "ink"); }
        if s.first && s.taps == 0 { rect(0.13, 0.12, 0.74, 0.13, 0.05, "panel"); text("Something's humming in here...", 0.5, 0.187, 0.043, "ink"); }
        hint(["Tap the egg!", "Again!", "Once more!"][min(s.taps, 2)], 1.32);
        return;
    }
    let part = grow("show" + s.n + s.kind);
    for i in 0..10 { let a = i * 36.0 + s.t * 14.0; solid_ball(#{ x: sin(a / 57.3) * 2.0, y: 1.2 + cos(a / 57.3) * 2.0, z: -1.6, w: 0.24, h: 1.2, d: 0.1, roll: a, color: "#ffe9a0", look: "glow" }); }
    for d in [-1.0, 1.0] { if s.kind == "baby" { solid_can(#{ x: d * 1.15, y: 0.24, z: 0.5, w: 0.8, h: 0.5, top: 1.3, roll: d * 34, color: mix(color_of(s.g[1]), "#ffffff", 0.45) }); } }
    draw_goo_at(s.g, "show" + s.n, 0.0, 0.3 + max(sin(s.t * 6.0), 0.0) * max(1.2 - s.t, 0.0) * 0.5, 0.0, (if s.kind == "rare" { 1.7 } else { 1.45 }) * max(part, 0.05), wave(1.1, 0) * 28.0, "joy");
    if s.kind == "rare" { text("A rare goo came by itself!", 0.5, 0.13, 0.058, "ink"); } else if s.fresh_kind { badge("star", "gold", "New kind!", 0.29, 0.1, 0.42); }
    rect(0.05, 1.06, 0.9, 0.5, 0.055, "panel");
    let k = kind_name(kind_of(s.g));
    text(if s.kind == "rare" { content("rares")[s.n - 100].name } else { name_of(s.n) }, 0.5, 1.115, 0.07, "ink");
    text(gene_list(9)[s.g[9]] + " " + k, 0.5, 1.178, 0.04, "soft");
    let lines = [];
    if s.kind == "rare" { lines.push(content("rares")[s.n - 100].about); }
    else if s.from == () { lines.push("The very first goo in your zoo"); }
    else {
        // What came from whom
        for side in 0..2 { let parts = []; for i in [1, 4, 5, 6, 7, 3, 0] { if s.from[i] == side && parts.len() < 3 && (s.g[i] > 0 || i < 2) { parts.push(gene_name(i).to_lower()); } } if parts.len() > 0 { let line = ""; for i in 0..parts.len() { line += (if i == 0 { "" } else if i == parts.len() - 1 { " and " } else { ", " }) + parts[i]; } lines.push(line.sub_string(0, 1).to_upper() + line.sub_string(1) + " from " + if side == 0 { s.a } else { s.b }); } }
        if s.fresh >= 0 { let what = if s.fresh == 0 { "shape" } else if s.fresh == 8 { "glow" } else { said(gene_list(s.fresh)[s.g[s.fresh]]) }; lines.push("And something new: " + what + "!"); }
        if lines.len() == 0 { lines.push("Just like both parents"); }
    }
    for i in 0..lines.len() { text(lines[i], 0.5, 1.236 + i * 0.056, fits(lines[i], 0.8, 0.04), if i == lines.len() - 1 && s.fresh >= 0 { "bad" } else { "ink" }); }
    let b = this.spots()[0]; draw_button(b, "Welcome!", "good", true);
}
fn food_model(f) {
    let name = "food " + f;
    if model(name) {
        switch gene_list(13)[f] {
            "berry" => { for p in [[-0.2, 0.0], [0.2, 0.0], [0.0, 0.3]] { put_ball(p[0], p[1], 0.0, 0.46, "c10"); } solid_ball(#{ x: 0.1, y: 0.56, w: 0.3, h: 0.08, d: 0.16, roll: -30, color: "leaves" }); }
            "cookie" => { solid_can(#{ w: 0.9, h: 0.18, round: 0.06, tilt: 78, color: "#e0a050" }); for p in [[-0.2, 0.16], [0.18, 0.2], [0.0, -0.06], [0.24, -0.16], [-0.2, -0.2]] { put_ball(p[0], p[1], 0.1, 0.13, "#6b3f22"); } }
            "honey" => { solid_can(#{ w: 0.66, h: 0.62, round: 0.14, color: "#ffb52e" }); put_can(0.0, 0.38, 0.0, 0.6, 0.16, "light", 0.9); }
            "mushroom" => { put_can(0.0, -0.1, 0.0, 0.3, 0.5, "#f3ead8", 0.8); solid_ball(#{ y: 0.18, w: 0.86, h: 0.5, d: 0.86, color: "c0" }); for p in [[-0.2, 0.28], [0.16, 0.3], [0.0, 0.18]] { put_ball(p[0], p[1], 0.34, 0.13, "light"); } }
            _ => { solid_ball(#{ size: 0.86, color: "c4" }); solid_ball(#{ z: 0.12, w: 0.72, h: 0.72, d: 0.7, color: "#ff6b7d" }); for p in [[-0.14, 0.12], [0.16, 0.1], [0.0, -0.12]] { put_ball(p[0], p[1], 0.45, 0.08, "ink"); } }
        }
        end_model();
    }
    name
}
fn draw_coax(spots) {
    let c = this.coax;
    let i = this.at_goo(this.out);
    if i < 0 { return; }
    let a = this.goos[i]; let t = a.g[9];
    this.skies();
    camera(0, 3.3, 8.4, 0, 0.9, -1.0, 42);
    if model("lane " + this.land) {
        solid_block(#{ x: 0, y: -0.5, z: -8, w: 60, h: 1, d: 50, color: ["lawn", "sand", "snow", "moss"][min(this.land, 3)], look: ["grass", "plain", "plain", "grass"][min(this.land, 3)] });
        solid_block(#{ x: 0, y: -0.06, z: -4, w: 2.5, h: 0.26, d: 30, round: 0.08, color: ["#ffbfcb", "#ffc79a", "#a9c8f2", "#a392ea"][min(this.land, 3)] });
        for k in 0..12 { let s = if k % 2 == 0 { -1.0 } else { 1.0 }; solid_ball(#{ x: s * (2.3 + luck(k) * 0.7), y: 0.3, z: 2.0 - k * 1.05, w: 1.5, h: 1.2, d: 1.3, color: "hedge", look: "grass" }); }
        for k in 0..9 { solid_tree(#{ x: -9.0 + k * 2.25, y: 0.0, z: -11.0 - luck(k) * 2.0, w: 2.8, h: 4.0, color: "leaves", trunk: "bark", seed: 300 + k }); }
        end_model();
    }
    solid_model("lane " + this.land, #{});
    let z = 4.4 - c.far;
    let y = if t == 2 { 0.5 + wave(2.0, 0) * 0.12 } else { 0.06 };
    let waves = (c.hold || held(" ") || held("Enter")) && c.food >= 0 && c.done <= 0.0;
    if waves && !c.up { y += abs(sin(c.t * [9.0, 5.0, 3.0, 6.0, 4.0, 13.0][t])) * [0.5, 0.1, 0.15, 0.12, 0.1, 0.25][t]; if t == 1 { y -= 0.35; } }
    if c.hop > 0.0 { y += sin((0.9 - c.hop) / 0.9 * 3.1416) * 1.0; }
    let mood = if c.done > 0.0 { "joy" } else if c.no > 0.0 { "sad" } else if c.hop > 0.0 { "dizzy" } else if c.up { "surprised" } else if c.food < 0 { "worried" } else { "happy" };
    draw_goo_at(a.g, "coax", if c.food < 0 { 1.5 } else { sin(z * 1.1) * 0.3 }, y, if c.food < 0 { -2.2 } else { z }, 1.25, if c.food < 0 { wave(2.0, 0) * 14.0 - 10.0 } else if c.hop > 0.0 { c.hop * 400.0 } else if c.done > 0.0 { c.done * 400.0 } else { 0 }, mood);
    if c.food >= 0 { let sway = if waves { sin(c.t * 14.0) * 0.28 } else { 0.0 }; if c.done < 1.0 && c.done > 0.0 { } else { solid_model(food_model(c.food), #{ x: 0.5 + sway, y: 0.75 + abs(sway) * 0.4, z: 4.5, size: 0.85, roll: sway * 60.0 }); } }
    let later = spot_named(spots, "later"); if later != () { draw_button(later, "Later", "off", true); }
    let n = name_of(a.n);
    if c.food < 0 {
        let at = on_screen(1.5, 2.1, -2.2);
        if at != () { for d in [[0.05, 0.1, 0.03], [0.02, 0.055, 0.045]] { plain_oval(at.x + d[0] - 0.05, at.y + d[1] - 0.05, d[2], d[2], "light"); } oval(at.x - 0.13, at.y - 0.16, 0.2, 0.17, "light"); icon(if c.no > 0.0 { "remove" } else { gene_list(13)[a.g[13]] }, at.x - 0.08, at.y - 0.125, 0.1); }
        lines_in_pill(n + " is dreaming of something. What does it want?", 1.16);
        for b in spots { if b.id.starts_with("food ") { plate(b, "panel"); let f = c.foods[parse_int(b.id.sub_string(5))]; icon(gene_list(13)[f], b.x + 0.065, b.y + 0.035, 0.15); text(title(gene_list(13)[f]), b.x + 0.14, b.y + 0.228, 0.036, "ink"); } }
        return;
    }
    bar(1.0 - (c.far - 1.5) / 7.5, 0.1, 0.16, 0.8, 0.045, "good");
    if c.done > 0.0 { lines_in_pill(n + " can't resist. Back home we go!", 0.3); return; }
    if c.up { let at = on_screen(0.0, y + 2.1, z); if at != () { sign("shield", at.x - 0.045, at.y - 0.05, 0.09, 0.1, "bad"); text("!", at.x, at.y - 0.002, 0.075, "light"); } }
    hint(if c.up { "It's looking! Keep still" } else if waves { "Closer... closer..." } else { "Hold to wave the " + gene_list(13)[c.food] }, 1.42);
}

fn draw() {
    if this.show != () { this.draw_show(); if this.away != () { this.draw_welcome("c0"); } return; }
    if this.coax != () && this.at_goo(this.out) >= 0 { this.draw_coax(this.spots()); this.draw_note(0.24); return; }
    let spots = if this.talking() || this.away != () || this.asking() { [] } else { this.spots() };
    if this.sheet == "book" && spots.len() > 0 { this.draw_book(spots); this.draw_note(1.2); return; }
    if (this.sheet == "eggs" || this.sheet == "meadow") && spots.len() > 0 { this.draw_list(spots); this.draw_note(1.35); return; }
    if this.sheet == "gate" && this.guest != () && spots.len() > 0 { this.draw_gate(spots); return; }
    this.draw_zoo();
    if this.home >= 0 && spots.len() > 0 { coin_badge(short(this.coins), 0.03, 0.03, 0.28); let h = this.home; badge(this.count_in(h) + " of 3 live here", 0.33, 0.03, 0.42); this.draw_home(spots); draw_close(spots); }
    else {
        this.draw_top();
        if this.sheet == "crew" { this.draw_crew_sheet(spots); }
        else { this.draw_bar(spots); }
    }
    if this.can_call() && !this.talking() && this.away == () { this.draw_caller_button(0.864, 0.25); }
    this.draw_note(0.24);
    if this.asking() { this.draw_caller(); return; }
    if this.away != () { this.draw_welcome("c0"); return; }
    this.draw_talk();
}

/* ---- A demo ---- */

// A zoo with all its lands is shown round: homes get what their goos dream of, a guest moves in, and two goos have a baby

fn watch_start() { this.watch_set(0); this.told = content("tale").keys(); this.coins = 4000; this.land = random(4); this.cx = this.land * 11.0 + 5.0; }
fn next_press() {
    if this.asking() { return this.watch_answer(); }
    if this.show != () { return #{ act: ["spot", if this.show.kind == "egg" { "crack" } else { "welcome" }], aim: if this.show.kind == "egg" { 0.5 } else { 2.0 } }; }
    if this.coax != () { return ["spot", "later"]; }
    // (With homes and goos to press by name, as on the keys)
    this.keys = true;
    let next = this.from_plan();
    if next != () { return next; }
    if this.sheet != "" || this.home >= 0 { return ["spot", "close"]; }
    if this.land == 0 { for i in 0..this.nests.len() { if this.nests[i].t <= 0.0 { return ["spot", "egg " + i]; } } }
    if this.caller != () { return ["spot", "caller"]; }
    this.acts += 1;
    switch this.acts % 4 {
        1 => {
            // Whoever is missing something gets it, and somebody else a treat
            let h = this.land * 3 + random(3); let of = this.goos_in(h);
            for k in this.land * 3..this.land * 3 + 3 { for i in this.goos_in(k) { if this.goos[i].why == "thing" || this.goos[i].why == "ground" { h = k; of = [i]; } } }
            this.plan = ["home " + h, ["wait", 0.8]];
            if of.len() > 0 {
                let a = this.goos[of[0]];
                let thing = gene_list(11)[a.g[11]]; let ground = gene_list(10)[a.g[10]];
                this.plan += ["goo " + a.id, "treat", "close"];
                let bare = []; for i in 0..16 { if this.homes[h].has[i] == "" { bare.push(i); } }
                if !this.homes[h].has.contains(thing) && bare.len() > 0 && this.tool_open(thing) { this.plan += ["tool " + thing, "square " + bare[bare.len() / 2]]; }
                if this.tool_open(ground) { this.plan.push("tool " + ground); let n = 0; for i in 0..16 { if n < 2 && this.homes[h].land[i] != a.g[10] { this.plan.push("square " + i); n += 1; } } }
            }
            this.plan += [["wait", 1.0], "close", "close"];
        }
        2 => {
            let two = []; for a in this.goos { if this.can_parent(a) && two.len() < 12 { two.push(a.id); } }
            if this.nests.len() < 2 && two.len() > 1 { this.plan = ["eggs", "pick " + two[0], "pick " + two[1 + this.acts / 4 % (two.len() - 1)], "lay", "close"]; }
            else { this.plan = ["gate", ["wait", 1.5], "invite " + random(3)]; }
        }
        3 => { this.plan = if this.acts % 8 == 3 { ["book", ["wait", 1.5], "after", ["wait", 1.0], "close"] } else { ["gate", ["wait", 1.5], "invite 1"] }; }
        _ => {
            if this.acts >= 12 { return "next"; }
            // (Eggs hatch in the first land)
            this.plan = [if this.land < 3 && this.acts % 8 == 4 { "right" } else { "left" }, ["wait", 1.2]];
        }
    }
    let next = this.from_plan();
    if next == () { ["wait", 0.5] } else { next }
}
