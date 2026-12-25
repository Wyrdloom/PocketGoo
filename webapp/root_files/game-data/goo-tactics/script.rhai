// Goo Tactics. The board is 8 squares across (x from 0) and 10 deep (z from 0, toward the player), and square c is z * 8 + x.
//
// A mission in `content.missions` has rows of letters: `.` is ground, `1` and `2` are higher ground, `l` something low to hide
// behind, `H` something tall, `w` water, `S` where the squad starts, `X` where to go, `C` a cage, `P` the paint pot, `B` the
// boss, and `g`, `c`, `p`, `h`, `d` foes. `foes` and `exits` put them on higher ground, and `later` says who comes on which turn.
//
// From mission 13 on each has a `dare`, something extra to try for 6 more drops, and `tally` counts towards it.
//
// Everything is certain. After each thing a player does, `foresee` works out what the foes are going to do, in their order, and
// End Turn plays exactly that. Then each foe moves and plans its next turn, so a player always sees it first.

fn wide() { 8 }
fn deep() { 10 }

fn start(puzzle) {
    let game = #{ stage: first_level(), reached: first_level(), stars: [], told: [], talk: [], said: 0, quiet: 0.0, drops: 0, known: ["you", "tack", "boing"], grown: #{}, tired: [], team: ["you", "tack", "boing"], picks: [], phase: "you", before: "you", won: 0, got: 0, time: 0.0 };
    game.lay_out();
    game.tell("map1");
    game
}

fn theme() { #{ panel: "panel", ink: "ink", light: "light", star: "star", good: "good", bad: "bad", button: "button", off: "off", shade: "shade", path: "path" } }

fn mission() { make_level(this.stage) }
fn land() { content("lands")[this.land_no] }

fn dare_of(stage) { if stage > 12 { ["pair", "bonk", "calm", "tricks"][stage % 4] } else { "" } }
fn dare_words(dare) { "Dare: " + switch dare { "pair" => "splat 2 in one turn", "bonk" => "bonk or splash 2 foes", "tricks" => "use 5 tricks", _ => "lose 4 hearts at most" } }
// What there is to try, how far along it is, and whether it's done or can't be any more
fn the_dare() {
    let n = this.tally ?? 0;
    switch this.dare ?? "" {
        "pair" => #{ words: dare_words("pair"), done: n >= 2, gone: false },
        "bonk" => #{ words: dare_words("bonk") + ", did " + min(n, 2), done: n >= 2, gone: false },
        "tricks" => #{ words: dare_words("tricks") + ", did " + min(n, 5), done: n >= 5, gone: false },
        "calm" => #{ words: dare_words("calm") + ", lost " + n, done: n <= 4 && this.phase == "won", gone: n > 4 },
        _ => ()
    }
}
fn dared() { let d = this.the_dare(); d != () && d.done && this.helped != true }
fn count(what, n) {
    if this.dare != what { return; }
    let was = this.dared();
    this.tally += n;
    if !was && this.dared() { rise("Dare done!", 0.5, 0.4, 0.075, "star"); sound("grow"); }
}

/* ---- Setting up a mission ---- */

fn foe_letter(l) { switch l { "g" => "grunt", "c" => "chomp", "p" => "plop", "h" => "shell", "d" => "drum", _ => () } }

fn lay_out() {
    let m = this.mission();
    this.land_no = m.land; this.goal = m.goal; this.par = m.par ?? 0; this.need = m.need ?? 0; this.turns = m.turns ?? 0;
    this.open = []; this.high = []; this.cover = []; this.water = []; this.tops = [];
    this.exits = []; this.units = []; this.later = m.later ?? []; this.next_id = 1;
    this.turn = 1; this.picked = 0; this.asked = 0; this.mode = "hit"; this.back = []; this.queue = []; this.wait = 0.0;
    this.coming = []; this.losses = #{}; this.reach = []; this.aims = []; this.ink = []; this.fx = []; this.puddles = []; this.splatted = []; this.popped = 0; this.places = []; this.squares = []; this.tough = m.tough ?? 0;
    let starts = [];
    let foes = [];
    let boss = ();
    for z in 0..deep() { for x in 0..wide() {
        let l = m.rows[z].sub_string(x, 1);
        let h = if l == "1" { 1 } else if l == "2" { 2 } else { 0 };
        this.high.push(h);
        this.open.push(l != "l" && l != "H" && l != "w");
        this.cover.push(if l == "l" { 1 } else if l == "H" { 2 } else { 0 });
        this.water.push(l == "w");
        this.tops.push(if l == "l" { 0.45 } else if l == "H" { 1.6 } else if l == "w" { -0.1 } else { h * 0.5 });
        let kind = foe_letter(l);
        if kind != () { foes.push([kind, x, z]); }
        switch l {
            "S" => starts.push([x, z]),
            "X" => this.exits.push(z * 8 + x),
            "B" => { boss = [x, z]; }
            "C" => this.add("cage", "thing", x, z),
            "P" => this.add("pot", "thing", x, z),
            _ => {}
        }
    } }
    if boss != () { foes.push([m.boss ?? ["soot", "soot", "soot", "soot", "clank", "clank", "hush", "hush", "hush", "king", "king", "king"][min(this.stage, 12) - 1], boss[0], boss[1]]); }
    for at in m.exits ?? [] { this.exits.push(at[1] * 8 + at[0]); }
    for f in foes + (m.foes ?? []) { this.add(f[0], "foe", f[1], f[2]); }
    for i in 0..min(this.team.len(), starts.len()) { this.add(this.team[i], "goo", starts[i][0], starts[i][1]); }
    this.start_squad = min(this.team.len(), starts.len());
    this.phase = "you";
    // (On the first turn nobody has noticed the squad yet, so there's time to look around)
    for i in 0..this.units.len() { if this.units[i].side == "foe" { this.units[i].plan = #{ kind: "nap" }; } }
    this.moments = []; this.helped = false; this.rewinds = 0;
    this.dare = dare_of(this.stage);
    this.tally = 0;
    this.pick_next();
    this.keep_moment();
    this.refresh();
}

// How it stood as each of the last turns began, so that a lost mission can go on from a little before
fn keep_moment() {
    let kept = this.moments ?? [];
    kept.push(#{ turn: this.turn, units: [] + this.units, later: [] + this.later, puddles: [] + this.puddles, splatted: [] + this.splatted, popped: this.popped, next_id: this.next_id });
    if kept.len() > 3 { kept.remove(0); }
    this.moments = kept;
}
// Back to the turn before the one it was lost in, and one farther each time it's lost again. Everybody gets a heart for each time, and it's worth one star
fn step_back() {
    let kept = this.moments;
    this.rewinds = (this.rewinds ?? 0) + 1;
    for k in 0..this.rewinds { if kept.len() > 1 { kept.pop(); } }
    let m = kept[kept.len() - 1];
    this.turn = m.turn; this.units = [] + m.units; this.later = [] + m.later; this.puddles = [] + m.puddles; this.splatted = [] + m.splatted; this.popped = m.popped; this.next_id = m.next_id;
    this.moments = kept;
    for i in 0..this.units.len() { let u = this.units[i]; if u.side == "goo" { this.units[i].hp = min(u.hp + this.rewinds, u.most); } }
    // (What losing paid is given back, or losing over and over would pay)
    this.drops = max(this.drops - this.got, 0);
    this.got = 0; this.helped = true; this.phase = "you"; this.mode = "hit"; this.back = []; this.queue = []; this.fx = []; this.ink = []; this.wait = 0.0; this.asked = 0; this.picked = 0;
    this.pick_next();
    this.refresh();
    sound("back");
}

fn grown_in(kind, what) { let g = this.grown[kind]; if g == () { 0 } else { g[what] ?? 0 } }

fn add(kind, side, x, z) {
    let u = #{ id: this.next_id, kind: kind, side: side, x: x, z: z, px: x * 1.0, pz: z * 1.0, way: [], turn: if side == "goo" { 180.0 } else { 0.0 }, hit: 0, pace: 0, reach: 0, moved: false, done: false, cool: 0, stuck: 0, bubble: false, guard: false, boss: false, plan: #{ kind: "none" }, twin: false, guest: false, kick: 0.0, spent: 0 };
    this.next_id += 1;
    switch side {
        "goo" => {
            let k = content("goos")[kind];
            u.hp = k.hp + this.grown_in(kind, "hearts");
            u.most = u.hp;
            // (Brought along when it should have rested)
            if this.tired.contains(kind) { u.hp = (u.hp + 1) / 2; }
            u.hit = k.hit + this.grown_in(kind, "hit"); u.pace = k.pace + this.grown_in(kind, "pace"); u.reach = k.reach;
        }
        "foe" => {
            let k = content("foes")[kind];
            u.boss = k.boss ?? false;
            u.hp = k.hp + if u.boss { this.tough * 3 } else if kind == "echo" || kind == "drum" { 0 } else { this.tough };
            u.most = u.hp; u.hit = k.hit; u.pace = k.pace; u.reach = k.reach;
            u.guard = kind == "shell" || kind == "clank";
        }
        _ => { u.hp = if kind == "pot" { 12 } else { 1 }; u.most = u.hp; }
    }
    this.units.push(u);
}

/* ---- Finding things ---- */

fn index(id) { for i in 0..this.units.len() { if this.units[i].id == id { return i; } } -1 }
fn who_at(x, z) { for i in 0..this.units.len() { if this.units[i].x == x && this.units[i].z == z { return i; } } -1 }
fn inside(x, z) { x >= 0 && z >= 0 && x < 8 && z < 10 }
fn sign_of(v) { if v > 0 { 1 } else if v < 0 { -1 } else { 0 } }

// Who stands where: 0 for nobody, 1 for goos, 2 for foes, 3 for things nobody walks through
fn fill_full(units) {
    let full = []; full.pad(80, 0);
    for u in units { if u.hp > 0 { full[u.z * 8 + u.x] = switch u.side { "goo" => 1, "foe" => 2, _ => 3 }; } }
    this.full = full;
}

// How many steps to each square, or -1. `pass` is whose squares can be walked through: 1, 2, or 3 for anybody's.
fn flood(from, steps, pass) {
    let far = []; far.pad(80, -1);
    let line = [];
    for c in from { far[c] = 0; line.push(c); }
    let k = 0;
    while k < line.len() {
        let c = line[k]; k += 1;
        let d = far[c];
        if d >= steps { break; }
        let up = this.high[c] + 1;
        let x = c % 8;
        for w in 0..4 {
            let n = switch w { 0 => { if x == 0 { continue; } c - 1 } 1 => { if x == 7 { continue; } c + 1 } 2 => { if c < 8 { continue; } c - 8 } _ => { if c > 71 { continue; } c + 8 } };
            if far[n] >= 0 || !this.open[n] || this.high[n] > up { continue; }
            if pass != 3 { let who = this.full[n]; if who != 0 && who != pass { continue; } }
            far[n] = d + 1;
            line.push(n);
        }
    }
    far
}

// The squares on the way to one that `flood` got to, without the first
fn way_to(far, c) {
    let way = [];
    while far[c] > 0 {
        way.insert(0, [c % 8, c / 8]);
        let next = -1;
        let x = c % 8;
        for n in [if x > 0 { c - 1 } else { -1 }, if x < 7 { c + 1 } else { -1 }, c - 8, if c < 72 { c + 8 } else { -1 }] {
            if n >= 0 && far[n] == far[c] - 1 && this.high[c] <= this.high[n] + 1 { next = n; break; }
        }
        if next < 0 { break; }
        c = next;
    }
    way
}

// Whether one square can be seen from another, both ways alike. A line that only brushes a corner goes by.
fn sees(ax, az, bx, bz) {
    let from = az * 8 + ax;
    let to = bz * 8 + bx;
    if this.ink.len() > 0 && (this.ink.contains(from) || this.ink.contains(to)) { return false; }
    let dx = (bx - ax) * 1.0;
    let dz = (bz - az) * 1.0;
    let n = max(abs(bx - ax), abs(bz - az)) * 4;
    let ha = this.high[from] * 0.5 + 0.7;
    let hb = this.high[to] * 0.5 + 0.7;
    let was = from;
    for k in 1..n {
        let t = k * 1.0 / n;
        let x = ax + dx * t + 0.5;
        let z = az + dz * t + 0.5;
        let cx = x.floor();
        let cz = z.floor();
        if x - cx < 0.08 || x - cx > 0.92 || z - cz < 0.08 || z - cz > 0.92 { continue; }
        let c = cz.to_int() * 8 + cx.to_int();
        if c == was || c == to { continue; }
        was = c;
        if this.tops[c] > ha + (hb - ha) * t || this.ink.len() > 0 && this.ink.contains(c) { return false; }
    }
    true
}

// How much what stands beside somebody stops of a shot from there: 0, 1, or 2
fn cover_from(x, z, ax, az) {
    let dx = ax - x;
    let dz = az - z;
    let c = z * 8 + x;
    let best = 0;
    if abs(dx) >= abs(dz) && dx != 0 && abs(dx) + abs(dz) > 1 { let n = c + sign_of(dx); best = max(this.cover[n], if this.high[n] > this.high[c] { 1 } else { 0 }); }
    if abs(dz) >= abs(dx) && dz != 0 && abs(dx) + abs(dz) > 1 { let n = c + sign_of(dz) * 8; best = max(best, max(this.cover[n], if this.high[n] > this.high[c] { 1 } else { 0 })); }
    best
}

// What a shot takes, after cover and height
fn shot(ax, az, bx, bz, hit) {
    let up = this.high[az * 8 + ax] > this.high[bz * 8 + bx];
    let c = this.cover_from(bx, bz, ax, az);
    max(hit + (if up { 1 } else { 0 }) - (if up && c == 1 { 0 } else { c }), 0)
}

fn plus(c) { let all = [c]; let x = c % 8; if x > 0 { all.push(c - 1); } if x < 7 { all.push(c + 1); } if c > 7 { all.push(c - 8); } if c < 72 { all.push(c + 8); } all }

// A straight line of squares, up to something tall or the edge
fn line_from(x, z, dx, dz) {
    let all = [];
    loop {
        x += dx; z += dz;
        if !inside(x, z) || this.cover[z * 8 + x] == 2 { break; }
        all.push(z * 8 + x);
    }
    all
}

// Where somebody pushed ends up, and what that takes. Bosses don't budge.
fn shove(u, dx, dz) {
    if u.boss || u.side == "thing" { return #{ x: u.x, z: u.z, takes: 0 }; }
    let x = u.x + dx;
    let z = u.z + dz;
    if !inside(x, z) { return #{ x: u.x, z: u.z, takes: 1 }; }
    let c = z * 8 + x;
    let was = u.z * 8 + u.x;
    if this.water[c] { return #{ x: u.x, z: u.z, takes: 2 }; }
    if !this.open[c] || this.high[c] > this.high[was] || this.who_at(x, z) >= 0 { return #{ x: u.x, z: u.z, takes: 1 }; }
    #{ x: x, z: z, takes: this.high[was] - this.high[c] }
}

/* ---- What the foes are about to do ---- */

// Works through every foe's plan on a copy of the units. What it gives is what's shown, and what End Turn plays.
fn foresee() {
    let us = this.units;
    let list = [];
    let losses = #{};
    this.fill_full(us);
    for i in 0..us.len() {
        let f = us[i];
        if f.side != "foe" || f.hp <= 0 { continue; }
        let item = #{ id: f.id, kind: f.plan.kind, way: [], hits: [], squares: [] };
        if f.stuck > 0 { item.kind = "stuck"; list.push(item); continue; }
        let hit = f.hit;
        for d in us { if d.kind == "drum" && d.hp > 0 && d.stuck == 0 && d.id != f.id && distance(d.x, d.z, f.x, f.z) < 2.3 { hit += 1; break; } }
        let hits = [];
        switch f.plan.kind {
            "aim" | "watch" => {
                let best = -1;
                let most = 0;
                for j in 0..us.len() {
                    let t = us[j];
                    if t.side == "foe" || t.kind == "cage" || t.hp <= 0 || f.plan.kind == "aim" && t.id != f.plan.who || distance(f.x, f.z, t.x, t.z) > f.reach { continue; }
                    if !this.sees(f.x, f.z, t.x, t.z) { continue; }
                    let h = this.shot(f.x, f.z, t.x, t.z, hit);
                    if best < 0 || h > most { best = j; most = h; }
                }
                if best >= 0 { hits.push([best, most]); }
            }
            "bite" => {
                let j = -1;
                for k in 0..us.len() { if us[k].id == f.plan.who && us[k].hp > 0 { j = k; } }
                if j >= 0 {
                    let t = us[j];
                    let own = f.z * 8 + f.x;
                    let far = this.flood([own], f.pace, 2);
                    let near = this.flood([t.z * 8 + t.x], 40, 3);
                    let to = own;
                    // (Beside it if it can be, or else as close as it gets)
                    for c in 0..80 { if far[c] > 0 && this.full[c] == 0 && near[c] >= 0 && (near[to] < 0 || near[c] < near[to] || near[c] == near[to] && far[c] < far[to]) { to = c; } }
                    if to != own {
                        item.way = this.way_to(far, to);
                        this.full[own] = 0; this.full[to] = 2;
                        us[i].x = to % 8; us[i].z = to / 8;
                    }
                    if abs(to % 8 - t.x) + abs(to / 8 - t.z) == 1 && abs(this.high[to] - this.high[t.z * 8 + t.x]) < 2 { hits.push([j, hit]); }
                }
            }
            "area" => {
                item.squares = f.plan.squares;
                for j in 0..us.len() { let t = us[j]; if t.hp > 0 && t.kind != "cage" && t.id != f.id && item.squares.contains(t.z * 8 + t.x) { hits.push([j, hit]); } }
            }
            "call" => { item.squares = f.plan.squares; }
            _ => {}
        }
        for h in hits {
            let t = us[h[0]];
            let takes = h[1];
            let note = "";
            if takes > 0 && t.bubble { us[h[0]].bubble = false; takes = 0; note = "bubble"; } else if takes > 0 && t.guard { us[h[0]].guard = false; takes = 0; note = "guard"; }
            us[h[0]].hp -= takes;
            if us[h[0]].hp <= 0 { this.full[t.z * 8 + t.x] = 0; }
            item.hits.push([t.id, takes, note]);
            let key = "" + t.id;
            losses[key] = (losses[key] ?? 0) + takes;
        }
        list.push(item);
    }
    this.coming = list;
    this.losses = losses;
}

/* ---- What can be done with the goo that's picked ---- */

fn skill_reach(u) { switch u.kind { "you" => 4 + this.grown_in("you", "skill") * 2, "tack" => 4, "boing" => 4, "pud" => 3, "dither" => 1, _ => 5 } }
fn cool_of(kind) { content("goos")[kind].cool - if kind == "tack" { this.grown_in("tack", "skill") } else { 0 } }

// Every square it can use its hit or its trick on, with what that takes: #{ at, id, hurt, pop, note }
fn find_aims(u, mode) {
    let all = [];
    if u.done { return all; }
    let own = u.z * 8 + u.x;
    this.fill_full(this.units);
    if mode == "hit" {
        let bend = if u.kind == "you" { this.flood([own], u.reach, 3) } else { () };
        for t in this.units {
            let c = t.z * 8 + t.x;
            let beside = abs(t.x - u.x) + abs(t.z - u.z) == 1 && abs(this.high[c] - this.high[own]) < 2;
            if t.kind == "cage" && beside && !u.twin { all.push(#{ at: c, id: t.id, hurt: 0, pop: false, note: "open" }); }
            if t.side != "foe" || u.hit == 0 { continue; }
            let takes = switch u.kind {
                "you" => if bend[c] > 0 { u.hit } else { -1 },
                "boing" | "pud" => if beside { u.hit } else { -1 },
                _ => if distance(u.x, u.z, t.x, t.z) <= u.reach + 0.3 && this.sees(u.x, u.z, t.x, t.z) { this.shot(u.x, u.z, t.x, t.z, u.hit) } else { -1 }
            };
            if takes < 0 { continue; }
            let note = "";
            if t.guard && takes > 0 { takes = 0; note = "guard"; }
            else if u.kind == "boing" && takes < t.hp { takes += this.shove(t, t.x - u.x, t.z - u.z).takes; }
            all.push(#{ at: c, id: t.id, hurt: takes, pop: takes >= t.hp, note: note });
        }
        return all;
    }
    let reach = this.skill_reach(u);
    switch u.kind {
        "you" => {
            let bend = this.flood([own], reach, 3);
            for t in this.units { let c = t.z * 8 + t.x; if t.id != u.id && !t.boss && t.side != "thing" && bend[c] > 1 { let end = this.tugged(bend, t); if end.x != t.x || end.z != t.z { all.push(#{ at: c, id: t.id, hurt: end.takes, pop: end.takes >= t.hp, note: "tug" }); } } }
        }
        "tack" => for t in this.units { if t.side == "foe" && t.stuck == 0 && distance(u.x, u.z, t.x, t.z) <= reach + 0.3 && this.sees(u.x, u.z, t.x, t.z) { all.push(#{ at: t.z * 8 + t.x, id: t.id, hurt: 0, pop: false, note: "stick" }); } },
        "pud" => for t in this.units { if (t.side == "goo" || t.kind == "pot") && !t.bubble && distance(u.x, u.z, t.x, t.z) <= reach + 0.3 { all.push(#{ at: t.z * 8 + t.x, id: t.id, hurt: 0, pop: false, note: "bubble" }); } },
        "dither" => if !u.twin { for c in plus(own) { if c != own && this.open[c] && this.full[c] == 0 && this.high[c] <= this.high[own] + 1 { all.push(#{ at: c, id: 0, hurt: 0, pop: false, note: "split" }); } } },
        "boing" => for c in 0..80 { if this.open[c] && this.full[c] == 0 && distance(u.x, u.z, c % 8, c / 8) <= reach + 0.3 {
            let n = 0;
            for t in this.units { if t.side == "foe" && abs(t.x - c % 8) + abs(t.z - c / 8) == 1 { n += 1; } }
            all.push(#{ at: c, id: 0, hurt: n, pop: false, note: "land" });
        } },
        _ => for c in 0..80 { if this.open[c] && distance(u.x, u.z, c % 8, c / 8) <= reach + 0.3 { all.push(#{ at: c, id: 0, hurt: 0, pop: false, note: "ink" }); } }
    }
    all
}

// Where a tug brings somebody: up to 2 squares along the way
fn tugged(bend, t) {
    let c = t.z * 8 + t.x;
    let takes = 0;
    for k in 0..2 {
        let next = -1;
        for n in plus(c) { if bend[n] >= 1 && bend[n] == bend[c] - 1 && this.full[n] == 0 && this.high[c] <= this.high[n] + 1 && this.high[n] <= this.high[c] + 1 { next = n; break; } }
        if next < 0 { break; }
        if t.side == "foe" { takes += max(this.high[c] - this.high[next], 0); }
        c = next;
    }
    #{ x: c % 8, z: c / 8, takes: takes }
}

fn refresh() {
    this.foresee();
    this.reach = [];
    this.aims = [];
    let i = this.index(this.picked);
    if i >= 0 && this.phase == "you" {
        let u = this.units[i];
        if !u.moved && !u.done {
            this.fill_full(this.units);
            let far = this.flood([u.z * 8 + u.x], u.pace, 1);
            for c in 0..80 { if far[c] > 0 && this.full[c] == 0 { this.reach.push(c); } }
        }
        this.aims = this.find_aims(u, this.mode);
    }
    this.name_squares();
}

// Each square in words, for people who can't see it
fn name_squares() {
    if this.places.len() == 0 { this.find_places(); }
    let words = [];
    for c in 0..80 { words.push(if this.water[c] { "Water" } else if this.cover[c] == 2 { "Something tall" } else if this.cover[c] == 1 { "Something low" } else if this.high[c] > 0 { "High ground" } else { "Ground" }); }
    for c in this.exits { words[c] = "Green square, the place to go"; }
    for u in this.units {
        let c = u.z * 8 + u.x;
        words[c] = this.name_of(u) + ", " + u.hp + " of " + u.most + " hearts";
        let less = this.losses["" + u.id] ?? 0;
        if less > 0 { words[c] += ", about to lose " + less; }
    }
    for c in this.reach { words[c] += ", in reach"; }
    for a in this.aims { words[a.at] += switch a.note { "open" => ", can be opened", "" => ", can be hit for " + a.hurt, "guard" => ", its shield stops the next hit", "land" => ", lands beside " + a.hurt, _ => ", can be chosen" }; }
    let all = [];
    let own = -1;
    let i = this.index(this.picked);
    if i >= 0 { own = this.units[i].z * 8 + this.units[i].x; }
    for c in 0..80 {
        let p = this.places[c];
        let s = #{ id: "sq " + c % 8 + " " + c / 8, aim: true, x: p[0], y: p[1], w: p[2], h: p[3], label: words[c] + ", row " + (c / 8 + 1) + ", column " + (c % 8 + 1) };
        // (First in the list is where the arrow keys begin)
        if c == own { all.insert(0, s); } else { all.push(s); }
    }
    this.squares = all;
}
// (In a demo nobody is You)
fn goo_name(kind) { if kind == "you" && demo() { "Blue" } else { content("goos")[kind].name } }
fn name_of(u) { if u.side == "goo" { if u.guest && u.kind == "guest" { "Little One" } else { goo_name(u.kind) } } else if u.side == "foe" { content("foes")[u.kind].name } else if u.kind == "pot" { "The paint pot" } else { "A cage" } }

// Where each square is on the screen. The camera never moves, so once for each mission is enough.
fn find_places() {
    look();
    for c in 0..80 {
        let x = c % 8 - 3.5;
        let z = c / 8 - 4.5;
        let y = max(this.high[c] * 0.5, 0.0);
        let a = on_screen(x - 0.5, y, z - 0.5);
        let b = on_screen(x + 0.5, y, z + 0.5);
        this.places.push([a.x, a.y, b.x - a.x, b.y - a.y]);
    }
}

/* ---- The player's turn ---- */

fn can_lead(u) { u.side == "goo" && u.hp > 0 }
fn pick_next() {
    let from = this.index(this.picked);
    let n = this.units.len();
    for k in 1..n + 1 {
        let u = this.units[(from + k + n) % n];
        if this.can_lead(u) && !u.done { this.picked = u.id; this.mode = "hit"; this.asked = 0; return true; }
    }
    false
}

fn walk(i, way) {
    if way.len() == 0 { return; }
    let u = this.units[i];
    let last = way[way.len() - 1];
    this.units[i].way = u.way + way;
    this.units[i].x = last[0];
    this.units[i].z = last[1];
}

fn face(i, x, z) { let u = this.units[i]; if x != u.x || z != u.z { this.units[i].turn = atan((x - u.x) * 1.0, (z - u.z) * 1.0) * 57.29578; } }

fn press_square(x, z) {
    let c = z * 8 + x;
    let on = this.who_at(x, z);
    let i = this.index(this.picked);
    if i >= 0 && this.phase == "you" {
        for a in this.aims { if a.at == c && (this.reach.len() == 0 || !this.reach.contains(c) || this.mode == "skill") { this.use_on(i, a); return; } }
        if on < 0 && this.reach.contains(c) {
            let u = this.units[i];
            this.fill_full(this.units);
            let far = this.flood([u.z * 8 + u.x], u.pace, 1);
            this.back.push([u.id, u.x, u.z]);
            this.walk(i, this.way_to(far, c));
            this.units[i].moved = true;
            this.asked = 0;
            this.mode = "hit";
            sound("step");
            if !this.check_goal() { this.refresh(); }
            return;
        }
    }
    if on >= 0 && this.can_lead(this.units[on]) {
        this.picked = this.units[on].id; this.mode = "hit"; this.asked = 0;
        sound("tap");
    } else if on >= 0 {
        this.asked = if this.asked == this.units[on].id { 0 } else { this.units[on].id };
        sound("tap");
    } else { this.asked = 0; }
    this.refresh();
}

fn take_back() {
    if this.back.len() == 0 { sound("no"); return; }
    let b = this.back.pop();
    let i = this.index(b[0]);
    if i < 0 { return; }
    this.units[i].x = b[1]; this.units[i].z = b[2];
    this.units[i].way = [[b[1], b[2]]];
    this.units[i].moved = false;
    this.picked = b[0];
    this.mode = "hit";
    sound("back");
    this.refresh();
}

fn use_on(i, a) {
    let u = this.units[i];
    let t = this.index(a.id);
    this.back = [];
    this.asked = 0;
    this.face(i, a.at % 8, a.at / 8);
    this.units[i].kick = 1.0;
    this.units[i].done = true;
    this.units[i].spent = this.units[i].spent + 1;
    if a.note == "open" { this.open_cage(t); this.units[i].done = true; }
    else if this.mode == "hit" {
        this.fx.push(#{ kind: if u.reach > 1 && u.kind != "you" { "shot" } else { "arm" }, x: u.x, z: u.z, tx: a.at % 8, tz: a.at / 8, t: 0.0, color: content("goos")[u.kind].color });
        let foe = this.units[t];
        let takes = switch u.kind { "tack" | "dither" | "squint" => this.shot(u.x, u.z, foe.x, foe.z, u.hit), _ => u.hit };
        let guarded = foe.guard;
        let stays = !this.hurt(a.id, takes, "");
        if u.kind == "boing" && stays && !guarded { this.push(a.id, foe.x - u.x, foe.z - u.z); }
    } else {
        // (It counts down at the end of each turn, this one too)
        this.units[i].cool = this.cool_of(u.kind) + 1;
        sound("trick");
        this.count("tricks", 1);
        switch u.kind {
            "you" => {
                let bend = this.flood([u.z * 8 + u.x], this.skill_reach(u), 3);
                let end = this.tugged(bend, this.units[t]);
                let a_foe = this.units[t].side == "foe";
                this.fx.push(#{ kind: "arm", x: u.x, z: u.z, tx: a.at % 8, tz: a.at / 8, t: 0.0, color: "hero" });
                this.walk(t, [[end.x, end.z]]);
                if end.takes > 0 { this.hurt(a.id, end.takes, "Ouch"); if a_foe { this.count("bonk", 1); } }
                // (A friend who was tugged may be where it should be)
            }
            "tack" => { this.units[t].stuck = 1; this.fx.push(#{ kind: "shot", x: u.x, z: u.z, tx: a.at % 8, tz: a.at / 8, t: 0.0, color: "tack" }); this.say_at(a.at, "Stuck!", "good"); }
            "pud" => { this.units[t].bubble = true; if this.grown_in("pud", "skill") > 0 { this.units[i].bubble = true; } }
            "dither" => {
                this.add("dither", "goo", a.at % 8, a.at / 8);
                let n = this.units.len() - 1;
                this.units[n].hp = 2; this.units[n].most = 2; this.units[n].twin = true;
                this.units[n].hit = u.hit + this.grown_in("dither", "skill");
                this.units[n].px = u.x * 1.0; this.units[n].pz = u.z * 1.0; this.units[n].way = [[a.at % 8, a.at / 8]];
                // (Splitting is quick, so the first one can still hit somebody)
                this.units[i].done = false;
                this.mode = "hit";
            }
            "boing" => {
                this.units[i].x = a.at % 8; this.units[i].z = a.at / 8; this.units[i].way = [[a.at % 8, a.at / 8]];
                this.fx.push(#{ kind: "leap", id: u.id, x: u.x, z: u.z, tx: a.at % 8, tz: a.at / 8, t: 0.0, color: "boing" });
                let near = [];
                for f in this.units { if f.side == "foe" && abs(f.x - a.at % 8) + abs(f.z - a.at / 8) == 1 { near.push(f.id); } }
                for id in near {
                    let f = this.units[this.index(id)];
                    if !this.hurt(id, 1 + this.grown_in("boing", "skill"), "") && !f.guard { this.push(id, f.x - a.at % 8, f.z - a.at / 8); }
                }
            }
            _ => {
                this.ink = plus(a.at);
                if this.grown_in("squint", "skill") > 0 { let x = a.at % 8; let z = a.at / 8; this.ink = []; for dz in -1..2 { for dx in -1..2 { if inside(x + dx, z + dz) { this.ink.push((z + dz) * 8 + x + dx); } } } }
            }
        }
    }
    if this.check_goal() { return; }
    if this.units[this.index(this.picked)].done && !this.pick_next() { this.refresh(); this.end_turn(); return; }
    this.refresh();
}

fn open_cage(t) {
    let cage = this.units[t];
    let kind = this.mission().guest ?? "guest";
    this.units.remove(t);
    this.add(kind, "goo", cage.x, cage.z);
    this.units[this.units.len() - 1].guest = true;
    this.units[this.units.len() - 1].turn = 0.0;
    this.say_at(cage.z * 8 + cage.x, "Free!", "good");
    sound("win");
}

// Takes hearts away, and says whether that was the last of them
fn hurt(id, takes, why) {
    let i = this.index(id);
    if i < 0 { return true; }
    let u = this.units[i];
    let c = u.z * 8 + u.x;
    if takes <= 0 { this.say_at(c, "Safe", "steel"); sound("block"); return false; }
    if u.bubble { this.units[i].bubble = false; this.say_at(c, "Bubble!", "glass"); sound("block"); return false; }
    if u.guard { this.units[i].guard = false; this.say_at(c, "Shield!", "steel"); sound("block"); return false; }
    this.units[i].hp -= takes;
    if u.side == "goo" && !u.twin { this.count("calm", min(takes, u.hp)); }
    this.units[i].kick = -1.0;
    this.say_at(c, (if why == "" { "" } else { why + " " }) + "-" + takes, if u.side == "foe" { "star" } else { "bad" });
    sound(if u.side == "foe" { "hit" } else { "hurt" });
    if this.units[i].hp > 0 { return false; }
    this.splat(i);
    true
}

fn splat(i) {
    let u = this.units[i];
    let at = this.seen_at(u.z * 8 + u.x);
    burst(at.x, at.y, this.color_of(u), 16);
    sound("pop");
    if u.side == "foe" { this.popped += 1; if this.phase == "you" { this.count("pair", 1); } }
    if u.side == "goo" && !u.twin && !u.guest && !this.splatted.contains(u.kind) { this.splatted.push(u.kind); }
    if u.side != "thing" { this.puddles.push([u.x, u.z, this.color_of(u), if u.side == "goo" && !u.twin { u.kind } else { "" }]); if this.puddles.len() > 10 { this.puddles.remove(0); } }
    this.units.remove(i);
}

fn push(id, dx, dz) {
    let i = this.index(id);
    if i < 0 { return; }
    let u = this.units[i];
    let end = this.shove(u, dx, dz);
    if end.x != u.x || end.z != u.z { this.walk(i, [[end.x, end.z]]); }
    if end.takes > 0 { if u.side == "foe" { this.count("bonk", 1); } this.hurt(id, end.takes, if inside(u.x + dx, u.z + dz) && this.water[(u.z + dz) * 8 + u.x + dx] { "Splash" } else { "Bonk" }); }
}

fn color_of(u) { if u.side == "goo" { content("goos")[u.kind].color } else if u.side == "foe" { u.kind_color ?? content("foes")[u.kind].color } else { "drop" } }

/* ---- The foes' turn ---- */

fn end_turn() {
    this.back = [];
    this.asked = 0;
    this.mode = "hit";
    this.phase = "foes";
    this.reach = []; this.aims = [];
    this.queue = [];
    for item in this.coming { this.queue.push(["act", item]); }
    this.queue.push(["plan"]);
    this.queue.push(["turn"]);
    this.wait = 0.45;
    sound("foes");
}

fn next_thing() {
    let q = this.queue.remove(0);
    switch q[0] {
        "act" => {
            let item = q[1];
            let i = this.index(item.id);
            this.wait = 0.08;
            if i < 0 { return; }
            this.asked = 0;
            if item.way.len() > 0 { this.walk(i, item.way); this.wait = 0.3; }
            let f = this.units[i];
            if item.kind == "area" || item.kind == "call" {
                this.fx.push(#{ kind: if item.kind == "area" { "drops" } else { "swirl" }, x: f.x, z: f.z, tx: f.x, tz: f.z, squares: item.squares, t: 0.0, color: content("foes")[f.kind].color });
                this.units[i].kick = 1.0;
                this.wait = 0.5;
                if item.kind == "call" { let kinds = f.plan.kinds; for n in 0..item.squares.len() { this.arrive(kinds[n], item.squares[n]); } }
            }
            for h in item.hits {
                let t = this.index(h[0]);
                if t < 0 { continue; }
                let u = this.units[t];
                if item.kind != "area" {
                    this.face(i, u.x, u.z);
                    this.units[i].kick = 1.0;
                    if item.kind != "bite" { this.fx.push(#{ kind: "shot", x: f.x, z: f.z, tx: u.x, tz: u.z, t: 0.0, color: content("foes")[f.kind].color }); }
                }
                this.wait = 0.5;
                // (A bubble or a shield is told apart by `hurt` itself)
                this.hurt(h[0], if h[2] == "" { h[1] } else { 9 }, "");
            }
            this.units_lost();
        }
        "plan" => {
            // (Whatever only lasts for a turn is over)
            this.ink = [];
            let k = 0;
            while k < this.units.len() { if this.units[k].twin { let at = this.seen_at(this.units[k].z * 8 + this.units[k].x); burst(at.x, at.y, "dither", 8); this.units.remove(k); } else { k += 1; } }
            this.fill_full(this.units);
            let goos = [];
            for u in this.units { if u.side == "goo" || u.kind == "pot" { goos.push(u.z * 8 + u.x); } }
            this.near = this.flood(goos, 40, 3);
            let ids = [];
            for u in this.units { if u.side == "foe" { ids.push(["think", u.id]); } }
            this.queue = ids + this.queue;
            this.wait = 0.1;
        }
        "think" => { let i = this.index(q[1]); if i >= 0 { this.think(i); } this.wait = 0.09; }
        "turn" => this.new_turn(),
        _ => {}
    }
}

fn units_lost() {
    let goos = 0;
    let guest = false;
    for u in this.units { if u.side == "goo" && !u.twin && !u.guest { goos += 1; } if u.guest || u.kind == "cage" { guest = true; } }
    if goos < max(this.need, 1) || this.goal == "free" && !guest || this.goal == "hold" && !this.has("pot") { this.lose(); return true; }
    false
}
fn has(kind) { for u in this.units { if u.kind == kind { return true; } } false }

fn arrive(kind, c) {
    if this.who_at(c % 8, c / 8) >= 0 { this.say_at(c, "Blocked!", "good"); return; }
    this.add(kind, "foe", c % 8, c / 8);
    let i = this.units.len() - 1;
    this.units[i].plan = #{ kind: if kind == "drum" { "cheer" } else { "watch" } };
    this.units[i].fresh = true;
    sound("arrive");
}

fn new_turn() {
    this.turn += 1;
    let keep = [];
    for l in this.later { if l[0] <= this.turn { this.arrive(l[1], l[3] * 8 + l[2]); this.think_new(); } else { keep.push(l); } }
    this.later = keep;
    for i in 0..this.units.len() {
        let u = this.units[i];
        this.units[i].moved = false; this.units[i].done = false;
        this.units[i].cool = max(u.cool - 1, 0);
        if u.kind == "shell" || u.kind == "clank" { this.units[i].guard = true; }
    }
    this.phase = "you";
    if this.dare == "pair" && !this.dared() { this.tally = 0; }
    if this.check_goal() { return; }
    this.picked = 0;
    this.pick_next();
    this.keep_moment();
    sound("turn");
    this.refresh();
}
// (Somebody who has just come still plans its first turn, so it's no surprise)
fn think_new() { let i = this.units.len() - 1; if this.units[i].side == "foe" && this.units[i].fresh == true { this.units[i].fresh = false; let pace = this.units[i].pace; this.units[i].pace = 0; this.think(i); this.units[i].pace = pace; } }

// Moves a foe, and makes up its mind what it does next
fn think(i) {
    let f = this.units[i];
    if f.stuck > 0 { this.units[i].stuck = 0; f.pace = 0; }
    this.fill_full(this.units);
    let own = f.z * 8 + f.x;
    let far = this.flood([own], f.pace, 2);
    let near = this.near;
    let targets = [];
    for u in this.units { if (u.side == "goo" || u.kind == "pot") && u.hp > 0 { targets.push(u); } }
    if targets.len() == 0 { return; }
    let to = own;
    let plan = #{ kind: "watch" };
    let shoots = false;
    switch f.kind {
        "chomp" => {
            let from = this.flood([own], 40, 3);
            let best = 999.0;
            for t in targets { let d = from[t.z * 8 + t.x]; if d < 0 { continue; } let v = d + t.hp * 0.2 - if t.kind == "pot" { 1.5 } else { 0.0 }; if v < best { best = v; plan = #{ kind: "bite", who: t.id }; } }
        }
        "plop" => {
            let best = -999.0;
            for c in 0..80 {
                if far[c] < 0 || this.full[c] != 0 && c != own { continue; }
                let away = max(near[c], 0);
                let v = -abs(away - 4) * 1.0;
                if v > best { best = v; to = c; }
            }
            plan = this.lob(to, f.reach, 1);
        }
        "drum" => {
            let best = -999.0;
            for c in 0..80 {
                if far[c] < 0 || this.full[c] != 0 && c != own { continue; }
                let v = min(max(near[c], 0), 5) * 0.4 - far[c] * 0.05;
                for u in this.units { if u.side == "foe" && u.id != f.id && distance(u.x, u.z, c % 8, c / 8) < 2.3 { v += 1.5; } }
                if v > best { best = v; to = c; }
            }
            plan = #{ kind: "cheer" };
        }
        "soot" => {
            if this.turn % 3 == 2 { plan = this.call_up(1); if plan.kind == "call" { to = own; } else { shoots = true; } }
            if plan.kind != "call" {
                shoots = false;
                let best = -999.0;
                for c in 0..80 {
                    if far[c] < 0 || this.full[c] != 0 && c != own { continue; }
                    for w in [[0, 1], [1, 0], [-1, 0], [0, -1]] {
                        let line = this.line_from(c % 8, c / 8, w[0], w[1]);
                        let v = -max(near[c], 0) * 0.5;
                        for t in targets { if line.contains(t.z * 8 + t.x) { v += 10.0 + (if t.kind == "pot" { 3.0 } else { 0.0 }); } }
                        if v > best { best = v; to = c; plan = if v > 2.0 { #{ kind: "area", squares: line } } else { #{ kind: "watch" } }; }
                    }
                }
            }
        }
        "clank" => {
            let best = 999.0;
            for c in 0..80 { if far[c] < 0 || this.full[c] != 0 && c != own { continue; } let v = abs(max(near[c], 0) - 3) * 1.0; if v < best { best = v; to = c; } }
            plan = this.lob(to, f.reach, 2);
        }
        "king" => {
            let best = 999.0;
            for c in 0..80 { if far[c] < 0 || this.full[c] != 0 && c != own { continue; } let v = abs(max(near[c], 0) - 3) * 1.0 + far[c] * 0.01; if v < best { best = v; to = c; } }
            switch this.turn % 3 {
                0 => { plan = this.call_up(2); if plan.kind != "call" { plan = this.lob(to, 20, 4); } }
                1 => {
                    let all = [];
                    for t in targets { let c = t.z * 8 + t.x; for n in [c, if t.x > 0 { c - 1 } else { c }, if t.x < 7 { c + 1 } else { c }] { if !all.contains(n) && n != to { all.push(n); } } }
                    plan = #{ kind: "area", squares: all };
                }
                _ => { let all = []; for w in [[0, 1], [1, 0], [-1, 0], [0, -1]] { all += this.line_from(to % 8, to / 8, w[0], w[1]); } plan = #{ kind: "area", squares: all }; }
            }
        }
        _ => { shoots = true; }
    }
    if shoots {
        // (Hush is anywhere at once, and leaves an echo where she was)
        let jumps = f.kind == "hush" && f.pace > 0;
        let best = -9999.0;
        let who = 0;
        for c in 0..80 {
            if jumps { if !this.open[c] || this.full[c] != 0 || near[c] < 3 || near[c] > 5 { continue; } }
            else if far[c] < 0 || this.full[c] != 0 && c != own { continue; }
            let x = c % 8;
            let z = c / 8;
            let v = -(if near[c] < 0 { 30 } else { near[c] }) * 1.0;
            let aim = 0;
            for t in targets {
                let d = distance(x, z, t.x, t.z);
                if d > f.reach { continue; }
                let takes = this.shot(x, z, t.x, t.z, f.hit);
                if takes == 0 { continue; }
                let s = takes * 10.0 + (if takes >= t.hp { 6.0 } else { 0.0 }) + (if t.kind == "pot" { 4.0 } else { 0.0 }) + d * 0.6 + this.cover_from(x, z, t.x, t.z) * 3.0 - t.hp * 0.1;
                if s > v && this.sees(x, z, t.x, t.z) { v = s; aim = t.id; }
            }
            if v > best { best = v; to = c; who = aim; }
        }
        plan = if who > 0 { #{ kind: "aim", who: who } } else { #{ kind: "watch" } };
        if jumps && to != own {
            let at = this.seen_at(own);
            burst(at.x, at.y, "hush", 14);
            this.units[i].x = to % 8; this.units[i].z = to / 8; this.units[i].px = to % 8 * 1.0; this.units[i].pz = to / 8 * 1.0; this.units[i].way = [];
            let echoes = 0;
            for u in this.units { if u.kind == "echo" { echoes += 1; } }
            if echoes < 2 { this.add("echo", "foe", own % 8, own / 8); this.queue.insert(0, ["think", this.next_id - 1]); }
        }
    }
    this.units[i].plan = plan;
    if to != own && !(f.kind == "hush" && f.pace > 0) { this.walk(i, this.way_to(far, to)); }
    if plan.who != () { let t = this.index(plan.who); this.face(i, this.units[t].x, this.units[t].z); }
}

// Lobs at up to `count` goos within reach, each square around them too
fn lob(from, reach, count) {
    let list = [];
    for t in this.units { if (t.side == "goo" || t.kind == "pot") && distance(from % 8, from / 8, t.x, t.z) <= reach { let c = t.z * 8 + t.x; let n = if t.kind == "pot" { 1.5 } else { 0.0 }; for u in this.units { if plus(c).contains(u.z * 8 + u.x) { if u.side == "goo" { n += 1.0; } else if u.side == "foe" { n -= 1.2; } } } list.push([n, c]); } }
    if list.len() == 0 { return #{ kind: "watch" }; }
    list.sort(|a, b| if a[0] < b[0] { 1 } else if a[0] > b[0] { -1 } else { a[1] - b[1] });
    let all = [];
    for k in 0..min(count, list.len()) { for c in plus(list[k][1]) { if c != from && this.cover[c] != 2 && !all.contains(c) { all.push(c); } } }
    #{ kind: "area", squares: all }
}

// Calls for help, which comes out of swirls near the far edge
fn call_up(count) {
    let foes = 0;
    for u in this.units { if u.side == "foe" { foes += 1; } }
    if foes > 4 { return #{ kind: "watch" }; }
    let squares = [];
    let kinds = [];
    for c in [17, 22, 9, 14, 8, 15, 16, 23, 1, 6, 24, 31] { if squares.len() < count && this.open[c] && this.full[c] == 0 { kinds.push(if squares.len() == 0 { "grunt" } else { "chomp" }); squares.push(c); } }
    if squares.len() == 0 { #{ kind: "watch" } } else { #{ kind: "call", squares: squares, kinds: kinds } }
}

/* ---- Winning, losing, and growing ---- */

fn check_goal() {
    let done = switch this.goal {
        "all" => { let left = this.later.len(); for u in this.units { if u.side == "foe" { left += 1; } } left == 0 }
        "boss" => { let left = 0; for u in this.units { if u.boss { left += 1; } } left == 0 }
        "free" => { let home = false; for u in this.units { if u.guest && this.exits.contains(u.z * 8 + u.x) { home = true; } } home }
        "reach" => this.arrived() >= this.needed(),
        _ => this.turn > this.turns
    };
    if done { this.win(); }
    done
}
fn arrived() { let n = 0; for u in this.units { if u.side == "goo" && !u.twin && this.exits.contains(u.z * 8 + u.x) { n += 1; } } n }
fn needed() { this.need }

fn pot_hearts() { for u in this.units { if u.kind == "pot" { return u.hp; } } 0 }
fn third_star() { if this.goal == "hold" { this.pot_hearts() >= 6 } else { this.turn <= this.par } }
fn third_words() { if this.goal == "hold" { "The pot keeps half" } else { "In " + counted(this.par, "turn") } }

fn win() {
    this.phase = "won";
    this.won = if this.helped == true { 1 } else { 1 + (if this.splatted.len() == 0 { 1 } else { 0 }) + (if this.third_star() { 1 } else { 0 }) };
    while this.stars.len() < min(this.stage, 12) { this.stars.push(0); }
    let had = if this.stage <= 12 { this.stars[this.stage - 1] } else { 0 };
    this.got = if this.stage >= this.reached { 10 + this.won } else { 3 + max(this.won - had, 0) * 2 };
    if this.dared() && this.stage >= this.reached { this.got += 6; }
    if this.stage <= 12 { this.stars[this.stage - 1] = max(had, this.won); }
    this.reached = max(this.reached, this.stage + 1);
    this.drops += this.got;
    this.tired = this.splatted;
    if this.stage == 2 { this.meet("pud"); }
    if this.stage == 4 { this.meet("dither"); }
    if this.stage == 7 { this.meet("squint"); }
    this.finish_off();
    sound("win");
    this.tell("win" + this.stage);
}
fn meet(kind) { if !this.known.contains(kind) { this.known.push(kind); } }

fn lose() {
    this.phase = "lost";
    this.won = 0;
    this.got = 1 + min(this.popped, 5);
    this.drops += this.got;
    this.finish_off();
    sound("lose");
}
fn finish_off() { this.queue = []; this.reach = []; this.aims = []; this.back = []; this.coming = []; this.losses = #{}; this.picked = 0; this.asked = 0; }

fn lessons() { #{ hearts: [3, "+1 heart", "heart", "heart"], hit: [1, "+1 hit", "bolt", "star"], pace: [1, "+1 step", "arrow", "button"], skill: [1, "", "star", "trick"] } }
fn next_after() {
    if this.drops >= setting("jar") {
        let pool = [];
        for kind in this.known { for what in ["hearts", "hit", "pace", "skill"] { if this.grown_in(kind, what) < lessons()[what][0] { pool.push([kind, what]); } } }
        if pool.len() > 0 {
            // (Three different goos, as long as there are three)
            let picks = [];
            for p in shuffled(pool) { if picks.len() < 3 && !picks.some(|q| q[0] == p[0]) { picks.push(p); } }
            for p in pool { if picks.len() < 3 && !picks.contains(p) { picks.push(p); } }
            this.picks = picks;
            this.phase = "grow";
            return;
        }
        this.drops = setting("jar") - 1;
    }
    this.open_camp(if this.won > 0 { this.stage + 1 } else { this.stage });
}
fn learn(n) {
    let p = this.picks[n];
    if this.grown[p[0]] == () { this.grown[p[0]] = #{ hearts: 0, hit: 0, pace: 0, skill: 0 }; }
    this.grown[p[0]][p[1]] += 1;
    this.drops -= setting("jar");
    this.picks = [];
    sound("grow");
    this.next_after();
}

/* ---- Choosing who comes ---- */

fn squad_size() { this.mission().squad ?? 4 }
fn open_camp(n) {
    this.stage = min(n, this.reached);
    let size = this.squad_size();
    // Who came last time, without those who should rest, then whoever is rested, then the rest
    let team = [];
    for k in this.team { if team.len() < size && !this.tired.contains(k) { team.push(k); } }
    for k in this.known { if team.len() < size && !this.tired.contains(k) && !team.contains(k) { team.push(k); } }
    for k in this.known { if team.len() < size && !team.contains(k) { team.push(k); } }
    this.team = team;
    this.phase = "camp";
    // (With nobody to choose between, there's nothing to ask)
    if this.known.len() <= size { this.set_off(); }
}
fn set_off() {
    this.lay_out();
    this.tell("map" + this.stage);
}

/* ---- Buttons and other places to press ---- */

fn map_button() { #{ id: "map", x: 0.875, y: 0.022, w: 0.105, h: 0.105, label: "Map of missions" } }
fn end_buttons() { if this.phase == "won" { [["on", "Next"], ["again", "Again"], ["map", "Map"]] } else { (if (this.moments ?? []).len() > 0 { [["rewind", "Step Back", "Go back a turn or two, and go on for one star"]] } else { [] }) + [["on", "Try Again"], ["map", "Map"]] } }
fn the_map() {
    let names = [];
    for m in content("missions") { names.push(m.name); }
    #{ title: "The Way to the Castle", places: map_stops(), names: names, stars: this.stars, reached: min(this.reached, 13), now: this.stage, far: "Mission " + max(this.reached, 13) }
}
fn map_stops() {
    let all = [];
    for n in 0..12 { let l = n / 3; let k = n % 3; let x = [0.2, 0.5, 0.8][if l % 2 == 0 { k } else { 2 - k }]; all.push([x, 1.235 - l * 0.28 - [0.0, 0.035, 0.07][k]]); }
    all
}

fn camp_card(i) { #{ x: 0.03 + (i % 3) * 0.3175, y: 0.42 + (i / 3) * 0.485, w: 0.305, h: 0.47 } }

fn spots() {
    if this.talking() { return talk_spots(); }
    let all = [];
    switch this.phase {
        "map" => { return map_spots(this.the_map()); }
        "won" | "lost" => { return card_spots(this.end_buttons()); }
        "grow" => {
            for i in 0..this.picks.len() { let p = this.picks[i]; all.push(#{ id: "learn" + i, x: 0.05, y: 0.42 + i * 0.37, w: 0.9, h: 0.34, label: goo_name(p[0]) + ": " + lesson_words(p) }); }
            return all;
        }
        "camp" => {
            all.push(#{ id: "start", x: 0.36, y: 1.42, w: 0.6, h: 0.14, label: "Start the mission" });
            for i in 0..this.known.len() {
                let k = this.known[i];
                let s = camp_card(i);
                s.id = "pick " + k;
                s.label = goo_name(k) + if this.team.contains(k) { ", coming along" } else { ", staying behind" } + if this.tired.contains(k) { ", needs a rest" } else { "" };
                all.push(s);
            }
            all.push(#{ id: "map", x: 0.04, y: 1.42, w: 0.29, h: 0.14, label: "Map of missions" });
            return all;
        }
        _ => {}
    }
    all = this.squares;
    if this.phase == "you" {
        let i = this.index(this.picked);
        if i >= 0 {
            let u = this.units[i];
            let k = content("goos")[u.kind];
            if u.hit > 0 { all.push(#{ id: "hit", x: 0.03, y: 1.435, w: 0.25, h: 0.135, label: k.act + ", takes " + u.hit + ". " + k.about }); }
            if k.skill != "" && !u.twin { all.push(#{ id: "skill", x: 0.295, y: 1.435, w: 0.25, h: 0.135, label: k.skill + (if u.cool > 0 { ", ready in " + counted(u.cool, "turn") + ". " } else { ". " }) + k.skill_about }); }
        }
        if this.back.len() > 0 { all.push(#{ id: "back", x: 0.56, y: 1.435, w: 0.15, h: 0.135, label: "Take back the last move" }); }
        all.push(#{ id: "end", x: 0.725, y: 1.435, w: 0.245, h: 0.135, label: "End your turn" });
    }
    all.push(map_button());
    all
}

fn lesson_words(p) { if p[1] == "skill" { content("goos")[p[0]].learn } else { lessons()[p[1]][1] } }

fn open_map() { this.before = this.phase; this.phase = "map"; sound("tap"); }

fn on_spot(id) {
    if this.talk_spot(id) { return true; }
    if this.talking() { return false; }
    if id == "map" { this.open_map(); return true; }
    switch this.phase {
        "map" => {
            sound("tap");
            if id == "close" { this.phase = this.before; return true; }
            let n = map_choice(this.the_map(), id);
            if id == "far" { n = this.reached; }
            if n > 0 { this.open_camp(n); }
        }
        "won" | "lost" => { sound("tap"); if id == "rewind" { if this.phase == "lost" { this.step_back(); } } else if id == "on" { this.next_after(); } else if id == "again" { this.open_camp(this.stage); } }
        "grow" => { if id.starts_with("learn") { this.learn(parse_int(id.sub_string(5))); } }
        "camp" => {
            sound("tap");
            if id == "start" { if this.team.len() > 0 { this.set_off(); } return true; }
            let k = id.sub_string(5);
            let at = this.team.index_of(k);
            if at >= 0 { if this.team.len() > 1 { this.team.remove(at); } }
            else { if this.team.len() >= this.squad_size() { this.team.remove(0); } this.team.push(k); }
        }
        "you" => switch id {
            "hit" => { this.mode = "hit"; sound("tap"); this.refresh(); }
            "skill" => this.press_skill(),
            "back" => this.take_back(),
            "end" => this.end_turn(),
            _ => { if !id.starts_with("sq ") { return false; } let at = id.split(" "); this.press_square(parse_int(at[1]), parse_int(at[2])); }
        },
        "foes" => {
            // (While they move, a tap on somebody only asks who that is)
            if !id.starts_with("sq ") { return false; }
            let at = id.split(" ");
            let on = this.who_at(parse_int(at[1]), parse_int(at[2]));
            this.asked = if on >= 0 && this.units[on].side == "foe" { this.units[on].id } else { 0 };
        }
        _ => return false
    }
    true
}

fn press_skill() {
    let i = this.index(this.picked);
    if i < 0 { return; }
    let u = this.units[i];
    this.asked = 0;
    if this.mode == "skill" { this.mode = "hit"; sound("tap"); this.refresh(); return; }
    if u.cool > 0 || u.done || u.twin || content("goos")[u.kind].skill == "" { sound("no"); rise(if u.cool > 0 { "Ready in " + u.cool } else { "Not now" }, 0.42, 1.38, 0.05, "star"); return; }
    this.mode = "skill";
    this.refresh();
    if this.aims.len() == 0 { this.mode = "hit"; this.refresh(); sound("no"); rise("Nobody in reach", 0.42, 1.38, 0.05, "star"); return; }
    sound("tap");
}

fn on_key(key) {
    if this.talking() { return this.talk_key(if key == "Backspace" { "r" } else { key }); }
    if key == "m" && this.phase != "map" { this.open_map(); return true; }
    if this.phase == "map" && (key == "Backspace" || key == "Escape") { this.phase = this.before; return true; }
    if this.phase != "you" { return false; }
    switch key {
        "1" => { this.mode = "hit"; this.refresh(); }
        "2" => this.press_skill(),
        "e" | "Tab" => { this.pick_next(); sound("tap"); this.refresh(); }
        "Backspace" | "b" => this.take_back(),
        "n" => this.end_turn(),
        _ => return false
    }
    true
}

fn on_frame(seconds) {
    this.time += seconds;
    if this.talk_frame(seconds) { return true; }
    let busy = false;
    for i in 0..this.units.len() {
        let u = this.units[i];
        if u.kick != 0.0 { this.units[i].kick = if abs(u.kick) < seconds * 4.0 { 0.0 } else { u.kick - sign_of(u.kick) * seconds * 4.0 }; busy = true; }
        if u.way.len() == 0 { continue; }
        busy = true;
        let to = u.way[0];
        let far = distance(u.px, u.pz, to[0], to[1]);
        let step = seconds * (if this.phase == "you" { 8.0 } else { 6.0 }) * (1.0 + u.way.len() * 0.15);
        if far <= step { this.units[i].px = to[0] * 1.0; this.units[i].pz = to[1] * 1.0; this.units[i].way.remove(0); }
        else { this.units[i].px += (to[0] - u.px) / far * step; this.units[i].pz += (to[1] - u.pz) / far * step; this.units[i].turn = atan(to[0] - u.px, to[1] - u.pz) * 57.29578; }
    }
    let k = 0;
    while k < this.fx.len() { this.fx[k].t += seconds * 3.2; if this.fx[k].t >= 1.0 { this.fx.remove(k); } else { k += 1; } busy = true; }
    if this.phase == "foes" {
        this.wait -= seconds;
        if this.wait <= 0.0 && this.queue.len() > 0 { this.next_thing(); }
        return true;
    }
    busy
}

fn finished() { false }

fn goal_words() {
    switch this.goal {
        "all" => { let n = this.later.len(); for u in this.units { if u.side == "foe" { n += 1; } } if n == 1 { "Beat the last foe" } else { "Beat all " + n + " foes" } }
        "boss" => { for u in this.units { if u.boss { return "Beat " + content("foes")[u.kind].name; } } "Beat the boss" }
        "free" => if this.has("cage") { "Open the cage" } else { "Bring your friend home" },
        "reach" => "Get " + counted(this.needed(), "goo") + " to the green",
        _ => { let n = this.turns - this.turn + 1; if n == 1 { "Hold out: last turn!" } else { "Hold out: " + counted(n, "turn") } }
    }
}

fn status() {
    switch this.phase {
        "map" => "Map of missions",
        "camp" => "Who comes along?",
        "grow" => "Somebody has learned something",
        "won" => "Mission " + this.stage + " done",
        "lost" => "Not this time",
        _ => { let name = this.mission().name; if name.starts_with("Mission ") { name } else { "Mission " + this.stage + ", " + name } }
    }
}

/* ---- The demo ---- */

// A mission far past the castle, with a squad that has learned a lot
fn watch_start() {
    this.hush();
    this.known = ["you", "tack", "boing", "pud", "dither", "squint"];
    for k in this.known { this.grown[k] = #{ hearts: 2, hit: 1, pace: 1, skill: 1 }; }
    this.team = ["you", "tack", pick(["pud", "boing"]), pick(["dither", "squint"])];
    this.stage = 30 + random(60); this.reached = this.stage; this.drops = setting("jar") - 4;
    for i in 0..12 { this.stars.push(3); }
    if this.squad_size() < 4 { this.team.pop(); }
    this.lay_out(); this.idle = []; this.steps = []; this.mind = ();
}
fn on_square(c, aim, rest) { #{ act: ["spot", "sq " + c % 8 + " " + c / 8], aim: aim, rest: rest } }
fn next_press() {
    switch this.phase {
        "won" => { if this.end_seen != true { this.end_seen = true; return ["wait", 3.0]; } return #{ act: ["spot", "on"], aim: 0.7, rest: 0.6 }; }
        "grow" => { return #{ act: ["spot", "learn" + random(this.picks.len())], aim: 1.6, rest: 0.8 }; }
        "lost" => { if this.end_seen != true { this.end_seen = true; return ["wait", 3.0]; } return "next"; }
        "camp" | "map" => { return "next"; }
        "foes" => { this.idle = []; this.steps = []; this.mind = (); return (); }
        _ => {}
    }
    if this.end_seen == true { return "next"; }
    if this.fx.len() > 0 || this.units.some(|u| u.way.len() > 0) { return (); }
    if this.steps.len() > 0 { return this.steps.remove(0); }
    let idle = this.idle; let me = ();
    for u in this.units { if me == () && this.can_lead(u) && !u.done && !idle.contains(u.id) { me = u; } }
    if me == () { this.idle = []; return #{ act: ["spot", "end"], aim: 0.8, rest: 0.5 }; }
    if this.picked != me.id { this.mind = (); return on_square(me.z * 8 + me.x, 0.4, 0.2); }
    this.think_on(me);
    ["wait", 0.0]
}
// Tries out one thing after another, a few for each frame: every square to go to, and then what can be done from the best ones
fn think_on(me) {
    let own = me.z * 8 + me.x;
    if this.mind == () {
        // (All the squares closest to where the squad is wanted, and a few of the others)
        let far = this.steps_from(this.exits); let near = far;
        if this.goal != "reach" { let foes = []; for u in this.units { if u.side != "goo" && u.kind != "pot" { foes.push(u.z * 8 + u.x); } } near = this.steps_from(foes); }
        let line = this.reach; line.sort(|a, b| near[a] - near[b]);
        let jobs = [#{ c: own }]; let k = 0; for c in line { if c != own && (k < 6 || k % 5 == 0) { jobs.push(#{ c: c }); } k += 1; }
        this.mind = #{ jobs: jobs, at: 0, look: 0, places: [], best: (), far: far, hunt: this.hunted() };
        return;
    }
    let m = this.mind;
    if m.at >= m.jobs.len() && m.look < 5 {
        // From each of the best squares, one a time, whom it could hit or use its trick on
        if m.look == 0 {
            let all = m.jobs; all.sort(|a, b| if a.v > b.v { -1 } else if a.v < b.v { 1 } else { 0 });
            m.best = all[0]; m.places = all;
        }
        if m.look < m.places.len() {
            let i = this.index(me.id); let kept = this.full; let c = m.places[m.look].c;
            this.units[i].x = c % 8; this.units[i].z = c / 8;
            for mode in ["hit", "skill"] {
                if mode == "skill" && (m.look > 2 || me.cool > 0 || me.twin || content("goos")[me.kind].skill == "") { continue; }
                let n = 0;
                for a in this.find_aims(this.units[i], mode) { if n < 4 && (a.note != "land" || a.hurt > 0) { n += 1; m.jobs.push(#{ c: c, mode: mode, aim: a }); } }
            }
            this.units[i].x = me.x; this.units[i].z = me.z; this.full = kept;
        }
        m.look += 1; this.mind = m;
        return;
    }
    for k in 0..2 { if m.at < m.jobs.len() { m.jobs[m.at].v = this.worth_of(m.jobs[m.at], me.id, m.far, m.hunt); if m.best != () && m.jobs[m.at].v > m.best.v { m.best = m.jobs[m.at]; } m.at += 1; } }
    this.mind = m;
    if m.at < m.jobs.len() || m.look < 5 { return; }
    this.mind = ();
    let to = m.best;
    if to.c != own { this.steps.push(on_square(to.c, 0.7, 0.3)); }
    if to.aim != () { if to.mode == "skill" { this.steps.push(#{ act: ["spot", "skill"], aim: 0.6, rest: 0.4 }); } this.steps.push(on_square(to.aim.at, 0.8, 0.5)); }
    // (After splitting it can still hit somebody)
    if to.aim == () || to.aim.note != "split" { this.idle.push(me.id); }
}
// How good it would be for the squad, with what the foes would then do counted in. Nothing stays changed
fn worth_of(job, id, home, hunt) {
    let kept = [this.units, this.coming, this.losses, this.full, this.ink];
    let i = this.index(id); let more = 0.0;
    this.units[i].x = job.c % 8; this.units[i].z = job.c / 8;
    if job.aim != () {
        let a = job.aim; let u = this.units[i]; let hit = [];
        more = 0.02;
        switch a.note {
            "open" => { this.units.remove(this.index(a.id)); more = 40.0; }
            "tug" => { let end = this.tugged(this.flood([job.c], this.skill_reach(u), 3), this.units[this.index(a.id)]); hit.push([a.id, end.takes, end.x, end.z]); }
            "stick" => { this.units[this.index(a.id)].stuck = 1; }
            "bubble" => { this.units[this.index(a.id)].bubble = true; }
            "split" => { more = 3.0; }
            "ink" => { this.ink = plus(a.at); }
            "land" => {
                this.units[i].x = a.at % 8; this.units[i].z = a.at / 8;
                for f in this.units { let dx = f.x - a.at % 8; let dz = f.z - a.at / 8; if f.side == "foe" && abs(dx) + abs(dz) == 1 { let end = this.shove(f, dx, dz); hit.push([f.id, 1 + this.grown_in("boing", "skill") + end.takes, end.x, end.z]); } }
            }
            _ => { let f = this.units[this.index(a.id)]; let end = if u.kind == "boing" { this.shove(f, f.x - u.x, f.z - u.z) } else { f }; hit.push([a.id, a.hurt, end.x, end.z]); }
        }
        for h in hit {
            let k = this.index(h[0]); let f = this.units[k];
            if f.guard && a.note != "tug" { this.units[k].guard = false; more += 1.5; continue; }
            this.units[k].hp -= h[1]; this.units[k].x = h[2]; this.units[k].z = h[3];
            if this.units[k].hp <= 0 { this.units.remove(k); }
        }
    }
    this.foresee();
    if this.units.len() < kept[0].len() { hunt = this.hunted(); }
    let v = more + this.worth_now(home, hunt);
    this.units = kept[0]; this.coming = kept[1]; this.losses = kept[2]; this.full = kept[3]; this.ink = kept[4];
    v
}
// Steps from every square to a foe, or to the one that counts
fn hunted() { let all = []; for u in this.units { if u.side == "foe" && (this.goal != "boss" || u.boss) { all.push(u.z * 8 + u.x); } } this.steps_from(all) }
fn worth_now(home, hunt) {
    let goal = this.goal; let all = 0.0; let foes = 0; let bosses = 0; let here = 0;
    for u in this.units { if u.side == "foe" { foes += 1; if u.boss { bosses += 1; } } }
    if (goal == "all" && foes + this.later.len() == 0) || (goal == "boss" && bosses == 0) { return 10000.0; }
    for u in this.units {
        let less = this.losses["" + u.id] ?? 0; let stays = less < u.hp; less = min(less, u.hp); let c = u.z * 8 + u.x;
        if u.side == "foe" {
            let heavy = if u.boss && goal == "boss" { 3.5 } else { 2.0 };
            all -= (u.hp - less) * heavy + if !stays { 0.0 } else if goal == "reach" || goal == "free" { 4.0 } else { 9.0 };
        }
        else if u.kind == "pot" { all += (u.hp - less) * 5.0 - if stays { 0.0 } else { 300.0 }; }
        else if u.kind == "cage" { let to = this.steps_from([c]); let near = 40; for g in this.units { if g.side == "goo" { near = min(near, to[g.z * 8 + g.x]); } } all -= 60.0 + near * 3.0; }
        else if !u.twin {
            all += (u.hp - less) * 2.2 + if stays { 14.0 } else { 0.0 };
            if this.exits.contains(c) { here += 1; if u.guest && goal == "free" { return 10000.0; } }
            all -= switch goal { "reach" => home[c] * 2.2, "free" => if u.guest { home[c] * 3.0 + if stays { 0.0 } else { 300.0 } } else { 0.1 * min(hunt[c], 30) }, "hold" => 0.2 * min(hunt[c], 30), _ => 0.6 * min(hunt[c], 30) };
        }
    }
    if goal == "reach" && here >= this.need { 10000.0 } else { all }
}
// Steps from every square to the nearest of some, over the ground alone
fn steps_from(line) {
    let far = []; far.pad(80, 40); for c in line { far[c] = 0; }
    let k = 0;
    while k < line.len() {
        let c = line[k]; k += 1; let d = far[c] + 1; let x = c % 8; let h = this.high[c];
        for w in 0..4 {
            let n = switch w { 0 => { if x == 0 { continue; } c - 1 } 1 => { if x == 7 { continue; } c + 1 } 2 => { if c < 8 { continue; } c - 8 } _ => { if c > 71 { continue; } c + 8 } };
            // (It's the way back that has to be climbed)
            if far[n] > d && this.open[n] && h <= this.high[n] + 1 { far[n] = d; line.push(n); }
        }
    }
    far
}

/* ---- Drawing. Square x, z is around x - 3.5, z - 4.5 in the scene, and a step up is 0.5. ---- */

// (From far off with a long lens, so the back rows are nearly as large as the front ones)
fn look() { camera(0, 45.0, 18.0, 0, 0, 0.62, 12.2); }

// Where a square is seen, a little above its ground
fn seen_at(c) { look(); on_screen(c % 8 - 3.5, max(this.high[c] * 0.5, 0.0) + 0.6, c / 8 - 4.5) }
fn say_at(c, words, color) { let at = this.seen_at(c); rise(words, at.x, at.y - 0.03, 0.055, color); }

// The ground, what stands on it, and what's around: made once for each mission
fn draw_ground() {
    let l = this.land();
    let n = this.land_no;
    sky(l.sky, l.sky2);
    let name = "ground " + this.stage;
    if model(name) {
        solid_block(#{ x: 0, y: -0.85, z: 0, w: 120, h: 0.9, d: 120, color: l.lawn, look: "grass" });
        // A border of stone holds the squares, and the water, together
        for s in [-1, 1] {
            solid_block(#{ x: s * 4.2, y: -0.2, z: 0, w: 0.36, h: 0.56, d: 10.76, round: 0.07, color: l.rim, look: "stone" });
            solid_block(#{ x: 0, y: -0.2, z: s * 5.2, w: 8.04, h: 0.56, d: 0.36, round: 0.07, color: l.rim, look: "stone" });
        }
        solid_block(#{ x: 0, y: -0.3, z: 0, w: 8.06, h: 0.3, d: 10.06, color: mix(l.tile2, "#000000", 0.45) });
        for c in 0..80 {
            let x = c % 8 - 3.5;
            let z = c / 8 - 4.5;
            if this.water[c] { continue; }
            let top = this.high[c] * 0.5;
            let color = if (c % 8 + c / 8) % 2 == 0 { l.tile } else { l.tile2 };
            solid_block(#{ x: x, y: (top - 0.3) / 2.0, z: z, w: 0.95, h: top + 0.3, d: 0.95, round: 0.05, color: if top > 0.0 { mix(color, "#ffffff", 0.16 * this.high[c]) } else { color }, look: if top > 0.0 { "stone" } else { "plain" } });
            if this.cover[c] == 1 { draw_low(n, x, z, c, l); } else if this.cover[c] == 2 { draw_tall(n, x, z, c, l); }
        }
        // Water, a run of squares at a time
        for z in 0..10 { let x = 0; while x < 8 { let from = x; while x < 8 && this.water[z * 8 + x] { x += 1; } if x > from { solid_block(#{ x: (from + x) / 2.0 - 4.0, y: -0.12, z: z - 4.5, w: x - from + 0.02, h: 0.1, d: 1.02, color: l.water, look: "water", flow: 0.2 }); } x += 1; } }
        for k in 0..30 {
            let side = if k % 2 == 0 { -1 } else { 1 };
            let x = side * (5.5 + luck(k) * 3.4);
            let z = -7.5 + k * 0.52;
            draw_outside(n, x, z, k, l);
        }
        for k in 0..13 { draw_outside(n, -7.0 + k * 1.15, -7.0 - luck(k + 40) * 1.5, k + 40, l); }
        end_model();
    }
    solid_model(name, #{ x: 0, y: 0, z: 0 });
}

fn draw_low(n, x, z, c, l) {
    switch n {
        0 => { solid_ball(#{ x: x, y: 0.16, z: z, w: 0.9, h: 0.62, d: 0.8, color: l.leaves, look: "grass" }); for k in 0..3 { solid_ball(#{ x: x - 0.24 + k * 0.24, y: 0.42 - (k % 2) * 0.05, z: z + 0.16 - (k % 2) * 0.24, size: 0.17, color: if (k + c) % 2 == 0 { l.low } else { "#fff3a6" } }); } }
        1 => { solid_block(#{ x: x, y: 0.2, z: z, w: 0.8, h: 0.42, d: 0.74, turn: luck(c) * 24.0 - 12.0, round: 0.05, color: l.low, look: "rock" }); solid_ball(#{ x: x + 0.2, y: 0.44, z: z + 0.05, w: 0.3, h: 0.24, color: mix(l.low, "#ffffff", 0.3), look: "rock" }); }
        2 => for k in 0..3 { let a = [-0.24, 0.22, 0.02][k]; let b = [0.14, 0.18, -0.2][k]; let h = [0.34, 0.26, 0.42][k]; solid_can(#{ x: x + a, y: h / 2.0, z: z + b, w: 0.13, h: h, color: "#fff4e2" }); solid_ball(#{ x: x + a, y: h, z: z + b, w: 0.42, h: 0.28, color: if k == 1 { "#ffce5a" } else { l.low } }); },
        _ => { solid_block(#{ x: x, y: 0.2, z: z, w: 0.9, h: 0.4, d: 0.5, round: 0.04, color: l.tall, look: "stone" }); for k in 0..2 { solid_ball(#{ x: x - 0.22 + k * 0.44, y: 0.46, z: z, size: 0.18, color: l.low, look: "glow" }); } }
    }
}

fn draw_tall(n, x, z, c, l) {
    switch n {
        0 => solid_tree(#{ x: x, y: 0, z: z, w: 1.16, h: 1.62, color: l.tall, trunk: "wood", seed: c + 1 }),
        1 => { solid_block(#{ x: x, y: 0.4, z: z, w: 0.88, h: 0.9, d: 0.86, turn: luck(c) * 16.0 - 8.0, round: 0.06, color: l.tall, look: "rock" }); solid_block(#{ x: x + 0.05, y: 0.98, z: z - 0.05, w: 0.6, h: 0.5, d: 0.6, turn: luck(c + 5) * 60.0, round: 0.05, color: mix(l.tall, "#ffffff", 0.18), look: "rock" }); }
        2 => { solid_can(#{ x: x, y: 0.45, z: z, w: 0.34, h: 0.95, top: 0.7, color: "#fff4e2" }); solid_ball(#{ x: x, y: 1.0, z: z, w: 1.02, h: 0.74, color: l.tall }); for k in 0..4 { solid_ball(#{ x: x + [-0.26, 0.24, 0.0, 0.1][k], y: 1.25 - (k % 2) * 0.05, z: z + [0.12, 0.16, 0.34, -0.16][k], size: 0.17, color: "#ffe9f4" }); } }
        _ => { solid_block(#{ x: x, y: 0.55, z: z, w: 0.95, h: 1.15, d: 0.95, round: 0.03, color: l.tall, look: "stone" }); for k in 0..4 { solid_block(#{ x: x + [-0.3, 0.3, -0.3, 0.3][k], y: 1.22, z: z + [-0.3, -0.3, 0.3, 0.3][k], w: 0.3, h: 0.24, d: 0.3, round: 0.03, color: mix(l.tall, "#ffffff", 0.12), look: "stone" }); } }
    }
}

// Past the edge, down on the lawn
fn draw_outside(n, x, z, k, l) {
    let s = 0.9 + luck(k + 11) * 0.7;
    switch n {
        0 => solid_tree(#{ x: x, y: -0.45, z: z, w: 1.5 * s, h: 2.0 * s, color: l.leaves, trunk: "wood", seed: k + 100 }),
        1 => if k % 3 == 0 { solid_tree(#{ x: x, y: -0.45, z: z, w: 1.3 * s, h: 1.8 * s, color: l.leaves, trunk: "wood", seed: k + 100 }); } else { solid_ball(#{ x: x, y: -0.3, z: z, w: 1.5 * s, h: 1.3 * s, color: l.tall, look: "rock" }); },
        2 => if k % 2 == 0 { solid_tree(#{ x: x, y: -0.45, z: z, w: 1.4 * s, h: 2.1 * s, color: l.leaves, trunk: "wood", seed: k + 100 }); } else { solid_can(#{ x: x, y: 0.1, z: z, w: 0.3 * s, h: 1.1 * s, top: 0.7, color: "#fff4e2" }); solid_ball(#{ x: x, y: 0.1 + 0.6 * s, z: z, w: 1.1 * s, h: 0.8 * s, color: if k % 4 == 1 { l.tall } else { l.low } }); },
        _ => if k % 3 == 0 { solid_can(#{ x: x, y: 0.3, z: z, w: 0.7, h: 1.6 * s, color: l.tall, look: "stone" }); solid_ball(#{ x: x, y: 0.3 + 0.95 * s, z: z, size: 0.55, color: "#ffb0e0", look: "glow" }); } else { solid_tree(#{ x: x, y: -0.45, z: z, w: 1.2 * s, h: 2.3 * s, kind: "pine", color: l.leaves, trunk: "#4a3560", seed: k + 100 }); }
    }
}

// A thin sheet of light on a square
fn mark(c, color, size) { solid_block(#{ x: c % 8 - 3.5, y: max(this.high[c] * 0.5, 0.0) + 0.03, z: c / 8 - 4.5, w: size, h: 0.05, d: size, round: 0.08, color: color, look: "glow" }); }

fn draw_board() {
    look();
    this.draw_ground();
    for p in this.puddles {
        let y = this.high[p[1] * 8 + p[0]] * 0.5;
        if p[3] == "" { solid_ball(#{ x: p[0] - 3.5, y: y + 0.02, z: p[1] - 4.5, w: 0.8, h: 0.08, color: p[2], look: "jelly" }); }
        else { solid_goo(#{ name: "flat " + p[3], x: p[0] - 3.5, y: y, z: p[1] - 4.5, w: 0.95, h: 0.26, color: p[2], mood: "dizzy" }); }
    }
    let own = this.index(this.picked);
    for c in this.exits { this.mark(c, fade("out", 0.6 + wave(1.5, c * 0.4) * 0.1), 0.92); }
    if this.phase == "you" {
        let red = [];
        for item in this.coming {
            let swirl = item.kind == "call";
            for c in item.squares { if swirl || !red.contains(c) { if !swirl { red.push(c); } this.mark(c, fade(if swirl { "swirl" } else { "danger" }, 0.62), 0.9); } }
        }
        for l in this.later { if l[0] == this.turn + 1 { let c = l[3] * 8 + l[2]; this.mark(c, fade("swirl", 0.6), 0.9); } }
        if this.mode == "hit" { for c in this.reach { this.mark(c, fade("walk", if red.contains(c) { 0.35 } else { 0.5 }), 0.72); } }
        else { for a in this.aims { this.mark(a.at, fade("ring", 0.6), 0.8); } }
        // The square a finger is on, before it lets go
        let at = aimed(); if at != () && at.id != () && at.id.starts_with("sq ") { let p = at.id.split(" "); this.mark(parse_int(p[2]) * 8 + parse_int(p[1]), fade("light", 0.85), 1.0); }
        if own >= 0 { let u = this.units[own]; solid_can(#{ x: u.px - 3.5, y: this.high[u.z * 8 + u.x] * 0.5 + 0.05, z: u.pz - 4.5, w: 0.98 + wave(3.0, 0) * 0.03, h: 0.06, color: "light", look: "glow" }); }
    }
    for c in this.ink { solid_ball(#{ x: c % 8 - 3.5, y: 0.5 + wave(1.0, c) * 0.05, z: c / 8 - 4.5, w: 1.25, h: 1.1, color: fade("inky", 0.72) }); }
    for u in this.units { this.draw_unit(u); }
    for f in this.fx { this.draw_fx(f); }
}

fn draw_unit(u) {
    let x = u.px - 3.5;
    let z = u.pz - 4.5;
    // (Up and down steps as it gets to them)
    let c = limit(u.pz.round().to_int(), 0, 9) * 8 + limit(u.px.round().to_int(), 0, 7);
    let y = glide("up " + u.id, max(this.high[c], 0) * 0.5);
    let hop = if u.way.len() > 0 { abs(sin((u.px + u.pz) * 3.14159)) * 0.14 } else { 0.0 };
    for f in this.fx { if f.kind == "leap" && f.id == u.id { hop += sin(f.t * 3.14159) * 1.6; } }
    // (Somebody with nothing to do looks round at the player)
    let turn = glide("turn " + u.id, if u.way.len() > 0 || u.kick != 0.0 { ((u.turn + 540.0) % 360.0) - 180.0 } else { sin(u.turn / 57.29578) * 38.0 });
    let s = sin(u.turn / 57.29578);
    let k = cos(u.turn / 57.29578);
    x += s * u.kick * 0.18; z += k * u.kick * 0.18;
    if u.kind == "cage" {
        let kind = this.mission().guest ?? "guest";
        solid_can(#{ x: x, y: y + 0.07, z: z, w: 0.92, h: 0.14, color: "steel" });
        solid_goo(#{ name: "caged", x: x, y: y + 0.13, z: z, size: 0.56, color: content("goos")[kind].color, mood: "worried", wears: content("goos")[kind].wears });
        for i in 0..8 { let a = i * 0.7854; solid_can(#{ x: x + sin(a) * 0.4, y: y + 0.5, z: z + cos(a) * 0.4, w: 0.055, h: 0.8, color: "steel" }); }
        solid_can(#{ x: x, y: y + 0.93, z: z, w: 0.94, h: 0.1, top: 0.7, color: "steel" });
        return;
    }
    if u.kind == "pot" {
        // More of it is gone with every hit
        let full = u.hp * 1.0 / u.most;
        solid_can(#{ x: x, y: y + 0.3, z: z, w: 0.62, h: 0.6, top: 1.2, round: 0.04, color: "steel" });
        solid_can(#{ x: x, y: y + 0.6, z: z, w: 0.68, h: 0.08, color: if full > 0.5 { "#ff5fa8" } else { "#c86a98" }, look: "jelly" });
        for i in 0..3 { let a = i * 2.1 + this.time * 0.4; solid_ball(#{ x: x + sin(a) * 0.24, y: y + 0.62 + (0.12 + wave(1.3, i * 2) * 0.08) * full, z: z + cos(a) * 0.24, size: 0.16 * full + 0.04, color: ["#ffd23d", "#4fc3ff", "#6fe07a"][i], look: "jelly" }); }
        return;
    }
    let foe = u.side == "foe";
    let k2 = if foe { content("foes")[u.kind] } else { content("goos")[u.kind] };
    let size = if foe { k2.size } else if u.twin { 0.7 } else if u.guest && u.kind == "guest" { 0.66 } else { 0.86 };
    let less = this.losses["" + u.id] ?? 0;
    let mood = if u.stuck > 0 { "worried" } else if u.kick < -0.2 { "dizzy" } else if this.phase == "won" { if foe { "surprised" } else { "joy" } } else if this.phase == "lost" { if foe { "joy" } else { "sad" } } else if foe { if u.plan.kind == "nap" { "asleep" } else if u.plan.kind == "watch" { "sleepy" } else if u.kind == "drum" { "joy" } else { "angry" } } else if less >= u.hp { "surprised" } else if less > 0 { "worried" } else { "happy" };
    let wears = k2.wears;
    if foe && u.guard && !wears.contains("shield") && u.kind != "clank" { wears.push("shield"); }
    if u.kind == "shell" && !u.guard { wears = []; }
    let map = #{ name: "unit " + u.id, x: x, y: y + 0.03 + hop, z: z, size: size, turn: turn, tilt: -25, color: if foe || !u.done || this.phase != "you" { k2.color } else { mix(k2.color, "#6a6880", 0.45) }, mood: mood, wears: wears };
    if foe { map.eyes = k2.eyes; }
    solid_goo(map);
    if u.kind == "drum" { solid_can(#{ x: x + 0.3, y: y + 0.17, z: z + 0.3, w: 0.42, h: 0.3, round: 0.03, color: "bad" }); solid_can(#{ x: x + 0.3, y: y + 0.33, z: z + 0.3, w: 0.44, h: 0.05, color: "light" }); }
    if u.stuck > 0 { solid_ball(#{ x: x, y: y + 0.06, z: z, w: 1.02, h: 0.2, color: "tack", look: "jelly" }); solid_ball(#{ x: x + 0.2, y: y + 0.16, z: z + 0.28, size: 0.26, color: "tack", look: "jelly" }); }
}

fn draw_fx(f) {
    let ha = max(this.high[f.z * 8 + f.x], 0) * 0.5 + 0.45;
    let hb = max(this.high[f.tz * 8 + f.tx], 0) * 0.5 + 0.45;
    switch f.kind {
        "arm" => {
            // An arm of goo that shoots out and springs back
            let t = sin(f.t * 3.14159);
            for i in 0..9 { let p = i / 8.0 * t; solid_ball(#{ x: f.x + (f.tx - f.x) * p - 3.5, y: ha + (hb - ha) * p + sin(p * 3.14159) * 0.25, z: f.z + (f.tz - f.z) * p - 4.5, size: if i == 8 { 0.36 } else { 0.2 }, color: f.color, look: "jelly" }); }
        }
        "shot" => { let t = min(f.t * 1.5, 1.0); for i in 0..3 { let p = max(t - i * 0.08, 0.0); solid_ball(#{ x: f.x + (f.tx - f.x) * p - 3.5, y: ha + (hb - ha) * p + sin(p * 3.14159) * 0.4, z: f.z + (f.tz - f.z) * p - 4.5, size: 0.3 - i * 0.07, color: f.color, look: "jelly" }); } }
        "drops" => for c in f.squares { solid_ball(#{ x: c % 8 - 3.5, y: max(this.high[c], 0) * 0.5 + (1.0 - f.t) * 3.0, z: c / 8 - 4.5, w: 0.34, h: 0.46, color: f.color, look: "jelly" }); },
        _ => {}
    }
}

/* ---- Over the scene ---- */

// Hearts in a row, with those about to go in red, and those gone already dark
fn draw_hearts(x, y, hp, most, less, size) {
    // (Six small hearts can't be counted at a glance over a goo's feet, so there it's a bar with its number)
    if most > 6 || most > 4 && size < 0.03 {
        let w = if size < 0.03 { 0.092 } else { size * 6.4 };
        rect(x - w / 2.0 - 0.004, y - 0.004, w + 0.008, size + 0.008, size / 2.0, "deep");
        let part = hp * 1.0 / most;
        plain_rect(x - w / 2.0 + 0.003, y + 0.002, (w - 0.006) * part, size - 0.004, "good");
        if less > 0 { let l = min(less, hp) * 1.0 / most; plain_rect(x - w / 2.0 + 0.003 + (w - 0.006) * (part - l), y + 0.002, (w - 0.006) * l, size - 0.004, mix("danger", "light", 0.25 + wave(5.0, 0) * 0.25)); }
        text("" + hp, x, y + size / 2.0, size * if size < 0.03 { 1.45 } else { 1.0 }, "light");
        return;
    }
    let step = size * 1.02;
    let from = x - most * step / 2.0;
    rect(from - 0.005, y - 0.004, most * step + 0.01, size + 0.008, size / 2.0, "deep");
    for i in 0..most { plain_sign("heart", from + i * step, y, size, size, if i >= hp { "gone" } else if i >= hp - less { mix("danger", "light", 0.25 + wave(5.0, 0) * 0.25) } else { "good" }); }
}

fn draw_over() {
    let own = this.index(this.picked);
    let playing = this.phase == "you" && !this.talking();
    let tops = [];
    for u in this.units {
        let c = u.z * 8 + u.x;
        let size = if u.side == "foe" { content("foes")[u.kind].size } else { 0.86 };
        let y = max(this.high[c], 0) * 0.5;
        tops.push([on_screen(u.px - 3.5, y + size + 0.2, u.pz - 4.5), on_screen(u.px - 3.5, y, u.pz - 4.06)]);
    }
    if playing {
        // A line from each foe to whoever it's going to hit
        for item in this.coming {
            let i = this.index(item.id);
            if i < 0 || item.kind == "area" || item.hits.len() == 0 { continue; }
            let j = this.index(item.hits[0][0]);
            if j < 0 { continue; }
            let f = this.units[i];
            let t = this.units[j];
            let a = on_screen(f.px - 3.5, max(this.high[f.z * 8 + f.x], 0) * 0.5 + 0.4, f.pz - 4.5);
            let b = on_screen(t.px - 3.5, max(this.high[t.z * 8 + t.x], 0) * 0.5 + 0.4, t.pz - 4.5);
            let far = distance(a.x, a.y, b.x, b.y);
            if far < 0.02 { continue; }
            let strong = this.asked == f.id;
            let n = max((far / 0.03).round().to_int(), 2);
            for k in 1..n { let p = (k + (this.time * 0.0)) * 1.0 / n; let d = if strong { 0.016 } else { 0.011 }; plain_oval(a.x + (b.x - a.x) * p - d / 2.0, a.y + (b.y - a.y) * p - d / 2.0, d, d, fade("danger", if strong { 1.0 } else { 0.85 })); }
        }
    }
    for i in 0..this.units.len() {
        let u = this.units[i];
        if u.kind == "cage" { continue; }
        let at = tops[i][1];
        if u.bubble {
            let d = 0.142 + wave(1.8, u.id) * 0.004;
            let bx = tops[i][0].x - d / 2.0;
            let by = (tops[i][0].y + at.y) / 2.0 - d / 2.0 + 0.004;
            plain_oval(bx, by, d, d, fade("glass", 0.3));
            ring(bx, by, d, d, 0.006, fade("light", 0.9));
            plain_oval(bx + d * 0.2, by + d * 0.16, d * 0.2, d * 0.13, fade("light", 0.85));
        }
        draw_hearts(at.x, at.y - 0.012, u.hp, u.most, if playing { this.losses["" + u.id] ?? 0 } else { 0 }, if u.most > 4 { 0.023 } else { 0.0245 });
        if u.side == "foe" && playing { this.draw_plan(u, tops[i][0].x, tops[i][0].y - 0.036); }
    }
    for c in this.exits { this.sign_on(c, "star", 0.04); }
    if !playing { return; }
    // Signs on the squares, so none of them is told by its color alone
    for item in this.coming { if item.kind == "area" { for c in item.squares { this.sign_on(c, "drop", 0.036); } } else if item.kind == "call" { for c in item.squares { this.swirl_on(c); } } }
    for l in this.later { if l[0] == this.turn + 1 { this.swirl_on(l[3] * 8 + l[2]); } }
    // What the picked goo would do to each of them
    for a in this.aims {
        if a.id == 0 { if a.hurt > 0 { let p = this.places[a.at]; text("-" + a.hurt, p[0] + p[2] / 2.0, p[1] + p[3] / 2.0, 0.036, "ink"); } continue; }
        let i = this.index(a.id);
        if i < 0 { continue; }
        let u = this.units[i];
        let p = on_screen(u.px - 3.5, max(this.high[a.at], 0) * 0.5 + 0.1, u.pz - 4.5 + 0.3);
        let words = switch a.note { "open" => "Open", "guard" => "Shield", "stick" => "Stick", "tug" => if a.hurt > 0 { "Tug -" + a.hurt } else { "Tug" }, "bubble" => "Bubble", _ => if a.pop { "Pop!" } else { "-" + a.hurt } };
        let w = 0.032 + words.len() * 0.0165;
        ring(p.x - 0.062, p.y - 0.082, 0.124, 0.11, 0.007, "ring");
        rect(p.x - w / 2.0, p.y - 0.005, w, 0.042, 0.02, if a.pop { "good" } else if a.note == "guard" { "off" } else { "ring" });
        text(words, p.x, p.y + 0.0165, 0.031, if a.pop || a.note == "guard" { "light" } else { "ink" });
    }
}

fn sign_on(c, name, size) { if this.who_at(c % 8, c / 8) >= 0 { return; } let p = this.places[c]; plain_sign(name, p[0] + (p[2] - size) / 2.0, p[1] + (p[3] - size) / 2.0, size, size, fade("light", 0.85)); }
fn swirl_on(c) {
    let p = this.places[c];
    let x = p[0] + p[2] / 2.0;
    let y = p[1] + p[3] / 2.0;
    for i in 0..3 { let s = 0.07 - i * 0.022 + wave(2.0, i * 1.3) * 0.004; ring(x - s / 2.0, y - s * 0.4, s, s * 0.8, 0.005, fade("light", 0.9)); }
}

// What a foe is going to do, in a small pill over it
fn draw_plan(u, x, y) {
    let item = ();
    for c in this.coming { if c.id == u.id { item = c; } }
    if item == () { return; }
    let takes = 0;
    for h in item.hits { takes += h[1]; }
    let kind = item.kind;
    let misses = takes == 0;
    let color = if kind == "stuck" { "tack" } else if kind == "cheer" { "drum" } else if kind == "call" { "swirl" } else if misses { "off" } else { "danger" };
    let number = item.hits.len() > 0 && kind != "area";
    let w = if number { 0.074 } else { 0.044 };
    rect(x - w / 2.0, y, w, 0.04, 0.019, color);
    let s = x - if number { 0.018 } else { 0.0 };
    switch kind {
        "stuck" => plain_sign("cross", s - 0.012, y + 0.008, 0.024, 0.024, "light"),
        "cheer" => text("+1", s, y + 0.021, 0.031, "light"),
        "nap" => text("z", s, y + 0.017, 0.036, "light"),
        "call" => plain_sign("cloud", s - 0.015, y + 0.007, 0.03, 0.026, "light"),
        "area" => plain_sign("drop", s - 0.013, y + 0.005, 0.026, 0.03, "light"),
        "bite" => for i in 0..2 { plain_triangle(s - 0.016 + i * 0.017, y + 0.01, 0.015, 0.02, "light"); },
        "watch" => { plain_oval(s - 0.016, y + 0.009, 0.032, 0.022, "light"); plain_oval(s - 0.006, y + 0.013, 0.013, 0.013, "ink"); }
        _ => plain_sign("bolt", s - 0.012, y + 0.006, 0.024, 0.028, "light")
    }
    if number { text("" + takes, x + 0.016, y + 0.021, 0.034, "light"); }
}

fn draw_top() {
    let words = this.goal_words();
    badge(words, 0.02, 0.025, 0.56);
    let good = this.goal == "hold" || this.turn <= this.par;
    if this.goal == "hold" { badge("shield", "drop", "Turn " + this.turn, 0.6, 0.025, 0.255); }
    else { badge("star", if good { "star" } else { "off" }, "Turn " + this.turn + "/" + this.par, 0.6, 0.025, 0.255); }
    draw_map_button(map_button());
    let d = if this.helped == true { () } else { this.the_dare() };
    if d != () { badge(if d.gone { "cross" } else if d.done { "check" } else { "star" }, if d.gone { "bad" } else if d.done { "good" } else { "star" }, d.words, 0.02, 0.115, 0.7); }
}

fn draw_bar() {
    rect(0.0, 1.26, 1.0, 0.5, 0.05, "deep");
    let i = this.index(this.picked);
    let y = 1.28;
    if this.phase == "foes" {
        text("The foes' turn", 0.5, 1.43, 0.07, "light");
        return;
    }
    if this.asked != 0 && this.index(this.asked) >= 0 { this.draw_about(this.units[this.index(this.asked)], y); }
    else if i >= 0 {
        let u = this.units[i];
        let k = content("goos")[u.kind];
        goo(#{ name: "bar goo", x: 0.035, y: y + 0.018, size: 0.11, color: k.color, mood: if (this.losses["" + u.id] ?? 0) > 0 { "worried" } else { "happy" } });
        text_left(this.name_of(u), 0.165, y + 0.035, 0.05, "light");
        draw_hearts(0.165 + min(u.most, 6) * 0.03 / 2.0 + if u.most > 6 { 0.004 } else { 0.0 }, y + 0.072, u.hp, u.most, this.losses["" + u.id] ?? 0, 0.028);
        text_box(if u.guest && u.hit == 0 { k.about } else if this.mode == "skill" { k.skill_about } else if this.aims.len() > 0 && this.reach.len() > 0 { "Hit a foe with a ring, or walk to a lit square." } else if this.aims.len() > 0 { "Tap a foe with a ring to hit it." } else if this.reach.len() > 0 { "Tap a lit square to walk there." } else { "Nobody in reach. Tap another goo, or end the turn." }, 0.43, y + 0.008, 0.54, 0.125, 0.036, "light");
    }
    if i < 0 { return; }
    let u = this.units[i];
    let k = content("goos")[u.kind];
    let top = 1.435;
    if u.hit > 0 {
        let on = !u.done;
        rect(0.03, top, 0.25, 0.135, 0.035, if !on { "off" } else { "button" });
        if this.mode == "hit" { frame(0.03, top, 0.25, 0.135, 0.035, 0.009, "light"); }
        text(k.act, 0.155, top + 0.046, fits(k.act, 0.23, 0.044), "light");
        text("takes " + u.hit, 0.155, top + 0.095, 0.034, "light");
    }
    if k.skill != "" && !u.twin {
        let on = !u.done && u.cool == 0;
        rect(0.295, top, 0.25, 0.135, 0.035, if on { "trick" } else { "off" });
        if this.mode == "skill" { frame(0.295, top, 0.25, 0.135, 0.035, 0.009, "light"); }
        text(k.skill, 0.42, top + 0.046, fits(k.skill, 0.23, 0.044), "light");
        if u.cool > 0 { text(if u.cool == 1 { "next turn" } else { "in " + counted(u.cool, "turn") }, 0.42, top + 0.095, 0.034, "light"); }
        else { text("ready", 0.42, top + 0.095, 0.034, "light"); }
    }
    if this.back.len() > 0 { rect(0.56, top, 0.15, 0.135, 0.035, "shade"); frame(0.56, top, 0.15, 0.135, 0.035, 0.005, "off"); plain_sign("arrow", 0.61, top + 0.018, 0.05, 0.05, "light", 180); text("Back", 0.635, top + 0.1, 0.038, "light"); }
    rect(0.725, top, 0.245, 0.135, 0.035, "good");
    text("End Turn", 0.8475, top + 0.069, 0.047, "light");
}

// Who a foe is, and what's coming from it
fn draw_about(u, y) {
    let foe = u.side == "foe";
    if !foe {
        text(this.name_of(u), 0.5, y + 0.035, 0.05, "light");
        text_box(if u.kind == "pot" { "Don't let them spill it! It has " + u.hp + " of " + u.most + " hearts." } else { "Stand beside it and tap it to open it." }, 0.06, y + 0.06, 0.88, 0.08, 0.04, "light");
        return;
    }
    let k = content("foes")[u.kind];
    goo(#{ name: "bar foe", x: 0.035, y: y + 0.018, size: 0.11, color: k.color, mood: "angry", eyes: k.eyes });
    text_left(k.name, 0.165, y + 0.03, fits(k.name, 0.5, 0.044), "light");
    text_right("pace " + min(u.pace, 8) + ", hits for " + u.hit, 0.97, y + 0.03, 0.034, "star");
    text_box(k.about, 0.165, y + 0.05, 0.8, 0.095, 0.036, "light");
}

/* ---- Other screens ---- */

fn draw_map() {
    let lands = content("lands");
    for i in 0..4 {
        let low = 1.36 - i * 0.28;
        plain_rect(-2.0, if i == 3 { -1.0 } else { low - 0.28 }, 5.0, if i == 3 { low + 1.0 } else if i == 0 { 2.0 } else { 0.281 }, lands[i].band);
        for k in 0..6 { plain_oval([-0.1, 0.3, 0.68, 0.94, -0.5, 1.2][k], low - 0.24 + (k * 5 % 4) * 0.045, 0.3, 0.08, fade(lands[i].tile2, 0.35)); }
        text(lands[i].name, 0.5, low - 0.258, 0.034, "light");
    }
    draw_map_of(this.the_map());
}

fn draw_camp() {
    let m = this.mission();
    let l = content("lands")[m.land];
    plain_rect(-2.0, -1.0, 5.0, 4.0, l.band);
    for k in 0..14 { plain_oval(luck(k) * 1.5 - 0.35, luck(k + 20) * 1.6, 0.4, 0.1, fade(l.tile2, 0.22)); }
    let more = if this.stage > 12 { dare_words(dare_of(this.stage)) + " (+6 drops)" } else { "Mission " + this.stage };
    text(more, 0.5, 0.055, fits(more, 0.9, 0.045), "star");
    text(m.name, 0.5, 0.115, fits(m.name, 0.9, 0.07), "light");
    rect(0.04, 0.165, 0.92, 0.235, 0.045, "shade");
    text(switch m.goal { "all" => "Beat every foe.", "boss" => "Beat the one in charge.", "free" => "Open the cage and bring your friend home.", "reach" => "Get " + counted(m.need, "goo") + " to the green squares.", _ => "Keep the paint pot safe for " + counted(m.turns, "turn") + "." }, 0.5, 0.207, 0.038, "light");
    let stars = ["Win", "Nobody splatted", if m.goal == "hold" { "The pot keeps half" } else { "In " + counted(m.par, "turn") }];
    for i in 0..3 { let had = this.stage <= this.stars.len() && this.stars[this.stage - 1] > i; let x = 0.18 + i * 0.32; sign("star", x - 0.03, 0.245, 0.06, 0.06, if had { "star" } else { "off" }); text(stars[i], x, 0.34, fits(stars[i], 0.3, 0.036), "light"); }
    let size = this.squad_size();
    for i in 0..this.known.len() {
        let kind = this.known[i];
        let k = content("goos")[kind];
        let s = camp_card(i);
        let on = this.team.contains(kind);
        let tired = this.tired.contains(kind);
        rect(s.x, s.y, s.w, s.h, 0.04, if on { "panel" } else { fade("light", 0.45) });
        if on { frame(s.x, s.y, s.w, s.h, 0.04, 0.011, "good"); }
        goo(#{ name: "camp " + kind, x: s.x + s.w / 2.0 - 0.075, y: s.y + 0.03, size: 0.15, color: k.color, mood: if tired { "asleep" } else if on { "joy" } else { "sleepy" } });
        if on { sign("check", s.x + s.w - 0.066, s.y + 0.012, 0.052, 0.052, "good"); }
        text(goo_name(kind), s.x + s.w / 2.0, s.y + 0.21, 0.046, "ink");
        let hp = k.hp + this.grown_in(kind, "hearts");
        plain_sign("heart", s.x + 0.03, s.y + 0.24, 0.036, 0.036, "bad");
        text_left("" + (if tired { (hp + 1) / 2 } else { hp }), s.x + 0.072, s.y + 0.259, 0.036, "ink");
        plain_sign("bolt", s.x + 0.118, s.y + 0.24, 0.036, 0.036, "boing");
        text_left("" + (k.hit + this.grown_in(kind, "hit")), s.x + 0.16, s.y + 0.259, 0.036, "ink");
        plain_sign("arrow", s.x + 0.204, s.y + 0.24, 0.036, 0.036, "button");
        text_left("" + (k.pace + this.grown_in(kind, "pace")), s.x + 0.247, s.y + 0.259, 0.036, "ink");
        if tired { text_box("Needs a rest. Comes with half its hearts.", s.x + 0.015, s.y + 0.285, s.w - 0.03, 0.135, 0.031, "bad"); }
        else { text(k.skill, s.x + s.w / 2.0, s.y + 0.307, 0.034, "trick"); text_box(k.skill_about, s.x + 0.015, s.y + 0.324, s.w - 0.03, 0.13, 0.03, "soft"); }
    }
    draw_button(#{ x: 0.36, y: 1.42, w: 0.6, h: 0.14 }, "Start with " + this.team.len() + " of " + size, "good", true);
    draw_button(#{ x: 0.04, y: 1.42, w: 0.29, h: 0.14 }, "Map", "button", true);
}

fn draw_grow() {
    plain_rect(-2.0, -1.0, 5.0, 4.0, "#2c4f9c");
    for k in 0..16 { plain_oval(luck(k) * 1.5 - 0.35, luck(k + 20) * 1.6, 0.4, 0.1, fade("walk", 0.13)); }
    text("What have they learned?", 0.5, 0.08, 0.07, "light");
    // The jar that fills up with drops
    sign("drop", 0.12, 0.15, 0.1, 0.12, "drop");
    rect(0.25, 0.185, 0.62, 0.05, 0.025, "deep");
    rect(0.255, 0.19, 0.61 * min(this.drops * 1.0 / setting("jar"), 1.0), 0.04, 0.02, "drop");
    text(counted(this.drops, "drop") + ". A choice takes " + setting("jar") + ".", 0.56, 0.27, 0.038, "light");
    text("Pick one", 0.5, 0.36, 0.05, "star");
    for i in 0..this.picks.len() {
        let p = this.picks[i];
        let k = content("goos")[p[0]];
        let y = 0.42 + i * 0.37;
        let how = lessons()[p[1]];
        rect(0.05, y, 0.9, 0.34, 0.05, "panel");
        frame(0.05, y, 0.9, 0.34, 0.05, 0.009, k.color);
        goo(#{ name: "learner " + p[0], x: 0.085, y: y + 0.065, size: 0.2, color: k.color, mood: "joy" });
        text_left(goo_name(p[0]), 0.33, y + 0.07, 0.056, "ink");
        if p[1] != "skill" { text_left(how[1], 0.33, y + 0.155, 0.075, how[3]); }
        else { text_box(k.learn, 0.32, y + 0.105, 0.44, 0.12, 0.05, "trick"); }
        let now = switch p[1] { "hearts" => k.hp, "hit" => k.hit, "pace" => k.pace, _ => 0 } + this.grown_in(p[0], p[1]);
        text_left(switch p[1] { "hearts" => counted(now, "heart") + " now", "hit" => "Its hit takes " + now + " now", "pace" => "Walks " + counted(now, "square") + " now", _ => "Its trick: " + k.skill }, 0.33, y + 0.27, 0.036, "soft");
        sign(how[2], 0.79, y + 0.1, 0.12, 0.12, how[3]);
    }
}

fn draw() {
    switch this.phase {
        "map" => { this.draw_map(); return; }
        "camp" => { this.draw_camp(); return; }
        "grow" => { this.draw_grow(); return; }
        _ => {}
    }
    this.draw_board();
    this.draw_over();
    if this.talking() { this.draw_talk(); return; }
    if this.phase == "won" || this.phase == "lost" {
        let won = this.phase == "won";
        let says = if won && this.dared() { "A dare done! " } else { "" } + "+" + this.got + if this.got == 1 { " drop" } else { " drops" } + if won { if this.won == 3 { ". Nothing went wrong!" } else if this.splatted.len() > 0 { ". Somebody needs a rest." } else { ". Quicker is worth a star." } } else { ". Everybody rests up." };
        let card = #{ title: if won { "Mission done!" } else { "Not this time" }, good: won, goo: "hero", says: says };
        if won { card.stars = this.won; }
        draw_card(card, this.end_buttons());
        return;
    }
    this.draw_top();
    this.draw_bar();
}

/* ---- Missions without end. `recipe` in the game's data says what each is to have. ---- */

fn make(plan) {
    let cells = [];
    for c in 0..80 { cells.push("."); }
    let land = parse_int(plan.land);
    let goal = plan.goal;
    // Each thing has another like it across from it, so neither side is much better
    let put = 0;
    let tries = 0;
    while put < plan.blocks && tries < 200 {
        tries += 1;
        let x = random(4);
        let z = 1 + random(7);
        let c = z * 8 + x;
        let other = z * 8 + 7 - x;
        if cells[c] != "." { continue; }
        let r = random(10);
        let what = if plan.ponds && r < 2 { "w" } else if plan.hills && r < 5 { "1" } else if r < 7 { "H" } else { "l" };
        if what == "H" && z > 0 && (cells[c - 8] == "H" || c + 8 < 80 && cells[c + 8] == "H") { continue; }
        cells[c] = what;
        put += 1;
        if random(4) > 0 { cells[other] = what; put += 1; }
    }
    // The squad starts at the near edge
    for c in 72..80 { cells[c] = "."; }
    let map = #{ name: "Mission " + plan.number, land: land, goal: goal, squad: 4, tough: plan.tough.round().to_int() };
    let near = shuffled([[2, 9], [3, 9], [4, 9], [5, 9]]);
    for s in near { cells[s[1] * 8 + s[0]] = "S"; }
    let foes = plan.foes;
    let kinds = ["grunt", "chomp", "grunt", "plop", "chomp", "grunt", "plop", "chomp"];
    if plan.shells { kinds[2] = "shell"; kinds[5] = "shell"; }
    if plan.drums { kinds[3] = "drum"; }
    map.par = 7;
    switch goal {
        "boss" => { cells[3] = "B"; map.boss = plan.boss; foes = foes / 2 + 1; map.par = 9; }
        "free" => { let x = random(8); cells[x] = "C"; map.guest = "guest"; for c in [66, 67, 68, 69] { cells[c] = "X"; } map.par = 8; foes -= 1; }
        "reach" => { map.need = 3; for c in 2..6 { cells[c] = "X"; } map.par = 7; }
        "hold" => { cells[7 * 8 + 3 + random(2)] = "P"; map.turns = 6; foes -= 2; }
        _ => {}
    }
    let rows = [];
    for z in 0..10 { let row = ""; for x in 0..8 { row += cells[z * 8 + x]; } rows.push(row); }
    // Everything that can be stood on can be walked to
    let walls = [];
    for row in rows { let line = ""; for x in 0..8 { let l = row.sub_string(x, 1); line += if l == "l" || l == "H" || l == "w" { "1" } else { "0" }; } walls.push(line); }
    for c in 0..80 { if walls[c / 8].sub_string(c % 8, 1) == "0" && c != 74 && route(walls, [9, 2], [c / 8, c % 8]).len() == 0 { return (); } }
    let list = [];
    let free = [];
    for c in 0..32 { if cells[c] == "." || cells[c] == "1" { free.push(c); } }
    free = shuffled(free);
    if free.len() < foes + 4 { return (); }
    for i in 0..foes { let c = free[i]; list.push([kinds[i % 8], c % 8, c / 8]); }
    map.foes = list;
    map.later = [];
    let gates = [];
    for c in [0, 1, 6, 7, 8, 15, 16, 23, 24, 31, 32, 39] { if cells[c] == "." { gates.push(c); } }
    gates = shuffled(gates);
    if goal == "hold" { for i in 0..min(4, gates.len()) { map.later.push([2 + i, ["chomp", "grunt", "plop", "chomp"][i], gates[i] % 8, gates[i] / 8]); } }
    else if goal != "all" { for i in 0..min(2, gates.len()) { map.later.push([4 + i, ["grunt", "chomp"][i], gates[i] % 8, gates[i] / 8]); } }
    map.rows = rows;
    map
}
