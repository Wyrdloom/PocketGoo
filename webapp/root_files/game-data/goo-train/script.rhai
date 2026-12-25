// Goo Train: a board of squares with track on some. Time goes in beats, and every train moves one square a beat, so what
// happens is always the same for the same track and the same turns of the points.
// Sides and ways are 0 up, 1 right, 2 down, 3 left. A square of the board `b` is () or #{ k, p }: k is "R" for track, "P" for
// the player's, "D" where a train starts, "S" its station, "M" a tunnel's mouth, "T" a turntable, and "#" for what's in the
// way. `p` are the pairs of sides that its track joins. Two pairs that share a side are points: that side is the `stem`,
// `to` are the two others, and `now` says which of them it leads to. On a turntable `now` is the side it leads to.
// A level is written as each train's own way home (see build), and everything else follows from that.
// The functions under "The board" have the board as `this`, and those under "A run" have the run.

fn journey() { let pages = []; for l in content("lands") { pages.push(l.name); } #{ pages: pages, each: 10, called: "Level", wild: "Extra", more: "More levels", daily: false, back: "Back" } }
fn trek_names(page) { let all = []; for l in content("land" + page) { all.push(l.name); } all }
fn dx(d) { [0, 1, 0, -1][d] }
fn dz(d) { [-1, 0, 1, 0][d] }
fn back(d) { (d + 2) % 4 }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), told: [], talk: [], said: 0, quiet: 0.0, note: "", note_time: 0.0,
        b: (), plan: (), par: 0, name: "", land: 0, turns: 0, run: (), quick: false, guided: false, bumps: 0, won: 0, moves: 0,
        cur: [3, 3], keys: false, lay: (), press: (), cx: 4.0, cz: 4.0, zoom: 8.0, near: false, time: 0.0
    };
    game.set_level(1);
    game.tell("start");
    game
}
fn theme() { #{ button: "button" } }

/* ---- The board ---- */

fn next_to(q, d) {
    let x = q % this.w + dx(d); let z = q / this.w + dz(d);
    if x < 0 || z < 0 || x >= this.w || z >= this.d { -1 } else { z * this.w + x }
}
fn is_straight(a, b) { b == back(a) }
// Whether a square's track could join two more sides
fn can_join(c, a, b) {
    if a == b { return false; }
    if c == () { return true; }
    if c.k == "T" { return true; }
    if c.k != "R" && c.k != "P" { return false; }
    if c.p.contains([a, b]) || c.p.contains([b, a]) { return true; }
    if c.p.len() != 1 { return c.p.len() == 0; }
    let o = c.p[0];
    let touches = o.contains(a) || o.contains(b);
    // (Points, or two straight tracks that cross)
    touches || (is_straight(a, b) && is_straight(o[0], o[1]))
}
fn join(q, a, b) {
    let c = this.cells[q];
    if !can_join(c, a, b) { return false; }
    if c == () { this.cells[q] = #{ k: "R", p: [[a, b]] }; return true; }
    if c.k == "T" { for s in [a, b] { if !c.to.contains(s) { c.to.push(s); } } c.to.sort(); c.p.push([a, b]); this.cells[q] = c; return true; }
    if c.p.contains([a, b]) || c.p.contains([b, a]) { return true; }
    c.p.push([a, b]);
    if c.p.len() == 2 {
        let o = c.p[0];
        for s in o { if s == a || s == b { c.stem = s; c.to = [if o[0] == s { o[1] } else { o[0] }, if a == s { b } else { a }]; c.now = 0; } }
    }
    this.cells[q] = c;
    true
}
// "N3e2" as [way, missing] for each step. T goes through a tunnel.
fn steps_of(words) {
    let all = [];
    let i = 0;
    while i < words.len() {
        let c = words.sub_string(i, 1); i += 1;
        let digits = "";
        while i < words.len() && "0123456789".contains(words.sub_string(i, 1)) { digits += words.sub_string(i, 1); i += 1; }
        let up = c.to_upper();
        let step = if up == "T" { [-1, false] } else { ["N", "E", "S", "W"].index_of(up) };
        if up != "T" { step = [step, c != up]; }
        for n in 0..if digits == "" { 1 } else { parse_int(digits) } { all.push(step); }
    }
    all
}
// A level's plan has
//   size: [w, d]
//   trains: [[look, beats it waits, x, z, "N3E2"], ...], each with its way home. Small letters are squares left for the player
//   spare: [[x, z, "E3"], ...], more track, from a square that has some to another
//   rocks: [[x, z], ...], where no track can go
//   wagons: [[x, z, look], ...], which a train takes along as it passes. Its station wants them in the order of its way
//   cows, tables: [[x, z], ...], tunnels: [[x, z, x, z], ...], and turned: points that begin the other way
fn build(plan) {
    let b = #{ w: plan.size[0], d: plan.size[1], cells: [], trains: [], wagons: [], cows: [], fix: [], bad: "" };
    b.cells.pad(b.w * b.d, ());
    let w = b.w;
    for r in plan.rocks ?? [] { b.cells[r[1] * w + r[0]] = #{ k: "#", p: [] }; }
    for t in plan.tables ?? [] { b.cells[t[1] * w + t[0]] = #{ k: "T", p: [], to: [], now: 0 }; }
    for t in plan.tunnels ?? [] {
        let one = t[1] * w + t[0]; let two = t[3] * w + t[2];
        b.cells[one] = #{ k: "M", p: [], link: two, side: -1 }; b.cells[two] = #{ k: "M", p: [], link: one, side: -1 };
    }
    for g in plan.wagons ?? [] { b.wagons.push([g[1] * w + g[0], g[2]]); }
    for c in plan.cows ?? [] { b.cows.push(c[1] * w + c[0]); }
    let first = [];
    for t in plan.trains { first.push([steps_of(t[4]), t[3] * w + t[2], true]); }
    for s in plan.spare ?? [] { first.push([steps_of(s[2]), s[1] * w + s[0], false]); }
    for i in 0..first.len() {
        let steps = first[i][0]; let q = first[i][1]; let train = first[i][2];
        let wants = [];
        if train { b.cells[q] = #{ k: "D", p: [], i: plan.trains[i][0], side: steps[0][0] }; }
        for n in 0..steps.len() {
            let d = steps[n][0];
            if d == -1 { q = b.cells[q].link; if n + 1 < steps.len() { b.cells[q].side = steps[n + 1][0]; } continue; }
            let to = b.next_to(q, d);
            if to < 0 { b.bad = "goes over the edge at step " + n + " of way " + i; return b; }
            q = to;
            if n == steps.len() - 1 {
                if train { if b.cells[q] != () { b.bad = "the station of way " + i + " is on something"; return b; } b.cells[q] = #{ k: "S", p: [], i: plan.trains[i][0], side: back(d) }; }
                continue;
            }
            for g in b.wagons { if train && g[0] == q { wants.push(g[1]); } }
            let out = steps[n + 1][0];
            if out == -1 { if b.cells[q] == () || b.cells[q].k != "M" { b.bad = "no tunnel at step " + n + " of way " + i; return b; } b.cells[q].side = back(d); continue; }
            if steps[n][1] {
                if !b.fix.contains([q, back(d), out]) && !b.fix.contains([q, out, back(d)]) { b.fix.push([q, back(d), out]); }
            } else if !b.join(q, back(d), out) { b.bad = "track can't join at step " + n + " of way " + i + ", square " + q % w + "," + q / w; return b; }
        }
        if train { b.trains.push(#{ look: plan.trains[i][0], at: plan.trains[i][1], q: first[i][1], wants: wants }); }
    }
    for i in 0..b.cells.len() { if b.cells[i] != () && b.cells[i].k == "T" { b.cells[i].now = b.cells[i].to[0]; } }
    for t in plan.turned ?? [] { let q = t[1] * w + t[0]; if b.cells[q].k == "T" { b.turn_at(q); } else { b.cells[q].now = 1; } }
    b.budget = b.fix.len();
    b.find_idle();
    b
}
// Points that no train can come to by their stem are only where two ways become one, and need no turning
fn find_idle() {
    let cells = this.solved();
    if cells == () { return; }
    let seen = []; seen.pad(cells.len() * 4, false);
    let met = [];
    let open = [];
    for t in this.trains { open.push([this.next_to(t.q, cells[t.q].side), back(cells[t.q].side)]); }
    while open.len() > 0 {
        let o = open.pop(); let q = o[0]; let side = o[1];
        if q < 0 || seen[q * 4 + side] { continue; }
        seen[q * 4 + side] = true;
        let c = cells[q];
        if c == () || c.k == "#" || c.k == "D" || c.k == "S" { continue; }
        let outs = [];
        if c.k == "M" { q = c.link; outs = [cells[q].side]; }
        else if c.k == "T" { for e in c.to { if e != side { outs.push(e); } } }
        else if c.to != () && side == c.stem { met.push(q); outs = c.to; }
        else { let e = way_out(c, side); if e >= 0 { outs = [e]; } }
        for e in outs { open.push([this.next_to(q, e), back(e)]); }
    }
    for q in 0..this.cells.len() { let c = this.cells[q]; if c != () && c.k == "R" && c.to != () && !met.contains(q) { this.cells[q].idle = true; } }
}
// How many pieces the player has laid
fn laid() { let n = 0; for c in this.cells { if c != () { n += c.mine ?? 0; } } n }
// Lays a piece in a square, or changes the player's own that's there. False when it can't
fn put(q, a, b) {
    let c = this.cells[q];
    let had = if c == () { 0 } else { c.mine ?? 0 };
    if c == () { c = #{ k: "P", p: [[a, b]], mine: 1 }; }
    else if c.k == "P" {
        if c.p.contains([a, b]) || c.p.contains([b, a]) { return true; }
        let o = c.p[0];
        if c.p.len() == 1 && is_straight(a, b) && is_straight(o[0], o[1]) && this.budget > this.laid() { c.p.push([a, b]); c.mine = 2; } else { c.p = [[a, b]]; c.mine = 1; }
    } else if c.k == "R" {
        if c.p.contains([a, b]) || c.p.contains([b, a]) { return true; }
        if c.p.len() != 1 || !is_straight(a, b) || !is_straight(c.p[0][0], c.p[0][1]) { return false; }
        c.p.push([a, b]); c.mine = 1;
    } else { return false; }
    if this.laid() - had + c.mine > this.budget { return false; }
    this.cells[q] = c;
    true
}
fn take(q) {
    let c = this.cells[q];
    if c == () || (c.mine ?? 0) == 0 { return false; }
    if c.k == "P" { this.cells[q] = (); } else { c.p.pop(); c.mine = 0; this.cells[q] = c; }
    true
}
fn is_points(c) { c != () && ((c.p.len() == 2 && c.to != () && c.idle == ()) || (c.k == "T" && c.to.len() > 1)) }
fn turn_at(q) {
    let c = this.cells[q];
    if c.k == "T" { c.now = c.to[(c.to.index_of(c.now) + 1) % c.to.len()]; } else { c.now = 1 - c.now; }
    this.cells[q] = c;
}
// Which side a train leaves a square by when it came in by `side`, or -1
fn way_out(c, side) {
    if c.to != () && c.k != "T" { if side == c.stem { return c.to[c.now]; } return if c.to.contains(side) { c.stem } else { -1 }; }
    for p in c.p { if p[0] == side { return p[1]; } if p[1] == side { return p[0]; } }
    -1
}
// Whether a square has track that ends at that side of it
fn opens(q, side) {
    let c = this.cells[q];
    if c == () { return false; }
    if c.k == "D" || c.k == "S" || c.k == "M" { return c.side == side; }
    if c.k == "T" { return c.to.contains(side); }
    for p in c.p { if p.contains(side) { return true; } }
    false
}

/* ---- A run ---- */
// Each train has the way it came as `trail`: [square, side in, side out], where -1 is the square's middle.

fn new_run() {
    let r = #{ w: this.w, d: this.d, cells: this.cells, wagons: this.wagons, cows: [], trains: [], t: 0.0, beat: 0, bump: (), turns: 0, heard: [], home: 0 };
    for c in this.cows { r.cows.push(#{ q: c, up: -1 }); }
    for i in 0..this.trains.len() { let t = this.trains[i]; r.trains.push(#{ i: i, look: t.look, at: t.at, wants: t.wants, got: [], st: "depot", q: t.q, since: t.at, moved: false, trail: [[t.q, -1, this.cells[t.q].side]] }); }
    r
}
fn run_on(beats) {
    let left = beats;
    while left > 0.0 && this.bump == () {
        let next = min(left, this.beat + 1 - this.t);
        this.t += next; left -= next;
        if this.t >= this.beat + 1 - 0.000001 { this.t = this.beat + 1.0; this.step(); }
        if next <= 0.0 { break; }
    }
}
fn cow_at(q) { for i in 0..this.cows.len() { if this.cows[i].q == q { return i; } } -1 }
fn crash(kind, i, j) { this.bump = #{ kind: kind, i: i, j: j, t: this.t }; this.heard.push(["bump", i]); }
fn step() {
    this.beat += 1;
    for i in 0..this.trains.len() { this.move_train(i); if this.bump != () { return; } }
    // Whoever is in the same square, or went through each other
    for i in 0..this.trains.len() { for j in i + 1..this.trains.len() {
        let a = this.trains[i]; let b = this.trains[j];
        if a.st == "depot" || b.st == "depot" || a.st == "home" || b.st == "home" { continue; }
        let meet = false;
        let at = covers(b);
        for q in covers(a) { if at.contains(q) { meet = true; } }
        if a.moved && b.moved && a.trail.len() > 1 && b.trail.len() > 1 && a.trail[a.trail.len() - 2][0] == b.q && b.trail[b.trail.len() - 2][0] == a.q { meet = true; }
        if meet { this.crash("meet", i, j); return; }
    } }
}
// The squares a train is in: its engine's, and one more for each wagon
fn covers(t) { let all = []; let n = t.trail.len(); for k in 0..min(t.got.len() + 1, n) { all.push(t.trail[n - 1 - k][0]); } all }
fn move_train(i) {
    let t = this.trains[i];
    this.trains[i].moved = false;
    if t.st == "home" || (t.st == "depot" && this.beat <= t.at) { return; }
    let last = t.trail[t.trail.len() - 1];
    let c = this.cells[t.q];
    if t.st == "table" {
        // On the turntable: off again the way it leads, unless that's where the train came from
        if c.now == last[1] { return; }
        t.trail.push([t.q, -1, c.now]); t.st = "on"; t.since = this.beat;
        this.trains[i] = t;
        return;
    }
    if last[2] == -1 {
        // Out at a tunnel's other end
        let o = this.cells[c.link];
        t.q = c.link; t.trail.push([c.link, -1, o.side]); t.since = this.beat; t.moved = true;
        this.trains[i] = t;
        return;
    }
    let to = this.next_to(t.q, last[2]);
    let side = back(last[2]);
    if to >= 0 {
        let cow = this.cow_at(to);
        if cow >= 0 {
            let up = this.cows[cow].up;
            if up == -1 { this.cows[cow].up = this.beat + 3; this.heard.push(["moo", i]); return; }
            if this.beat < up { return; }
        }
    }
    let o = if to < 0 { () } else { this.cells[to] };
    if o == () || o.k == "#" || o.k == "D" { this.crash("end", i, -1); return; }
    t.since = this.beat; t.moved = true;
    if t.st == "depot" { this.heard.push(["off", i]); }
    t.st = "on"; t.q = to;
    if o.k == "S" {
        if o.side != side { this.crash("end", i, -1); return; }
        t.trail.push([to, side, -1]);
        if o.i != t.look { this.trains[i] = t; this.crash("wrong", i, -1); return; }
        if t.got != t.wants { this.trains[i] = t; this.crash("order", i, -1); return; }
        t.st = "home"; this.home += 1; this.heard.push(["home", i]);
        this.trains[i] = t;
        return;
    }
    if o.k == "M" { if o.side != side { this.crash("end", i, -1); return; } t.trail.push([to, side, -1]); this.heard.push(["tunnel", i]); this.trains[i] = t; return; }
    if o.k == "T" { if !o.to.contains(side) { this.crash("end", i, -1); return; } t.trail.push([to, side, -1]); t.st = "table"; this.trains[i] = t; return; }
    let out = way_out(o, side);
    if out == -1 { this.crash("end", i, -1); return; }
    t.trail.push([to, side, out]);
    for g in 0..this.wagons.len() { if this.wagons[g][0] == to { t.got.push(this.wagons[g][1]); this.wagons.remove(g); this.heard.push(["hook", i]); break; } }
    this.trains[i] = t;
}
// Nobody turns points under a train
fn busy(q) { for t in this.trains { if (t.st == "on" || (t.st == "table" && t.q != q)) && covers(t).contains(q) { return true; } } false }

/* ---- The solver ---- */
// Every way each train could take to its own station, then the ways that never meet with the fewest turns of the points,
// and with time enough for a person to make each. It counts on every cow being woken at the start, or else on none.

fn solve(cells) {
    let best = ();
    for asleep in if this.cows.len() > 0 { [false, true] } else { [false] } {
        let ways = [];
        for i in 0..this.trains.len() { let all = this.ways_home(cells, i, asleep); if all.len() == 0 { return (); } ways.push(all); }
        let s = #{ ways: ways, picks: [], best: (), leaves: 0, enough: (this.most ?? 10) * 25, w: this.w, cells: cells };
        s.choose();
        if s.best != () && (best == () || s.best.turns < best.turns) { best = s.best; best.asleep = asleep; }
        if best != () { return best; }
    }
    best
}
fn ways_home(cells, i, asleep) {
    let t = this.trains[i];
    let found = [];
    let most = this.most ?? 10;
    let open = [#{ q: t.q, out: cells[t.q].side, way: [[t.q, -1, cells[t.q].side, t.at]], beat: t.at, got: 0 }];
    let tries = 0;
    while open.len() > 0 && found.len() < most && tries < most * 5 {
        tries += 1;
        let o = open.remove(0);
        while true {
            let c = cells[o.q];
            let to = 0; let side = -1;
            if o.out == -1 { to = c.link; } else { to = this.next_to(o.q, o.out); side = back(o.out); }
            if to < 0 { break; }
            let n = cells[to];
            o.beat += 1;
            if n == () || n.k == "#" || n.k == "D" || o.way.len() > 70 { break; }
            if asleep && this.cows.contains(to) { for k in 0..3 { o.way.push([o.q, -2, -2, o.beat]); o.beat += 1; } }
            o.q = to;
            if side == -1 { o.out = n.side; o.way.push([to, -1, n.side, o.beat]); continue; }
            if n.k == "S" { if n.side == side && n.i == t.look && o.got == t.wants.len() { o.way.push([to, side, -1, o.beat]); found.push(o.way); } break; }
            if n.k == "M" { if n.side != side { break; } o.out = -1; o.way.push([to, side, -1, o.beat]); continue; }
            // (Only wagons that are its own, and in the right order)
            let wrong = false;
            for g in this.wagons { if g[0] == to { if o.got < t.wants.len() && t.wants[o.got] == g[1] { o.got += 1; } else { wrong = true; } } }
            if wrong { break; }
            let outs = [];
            if n.k == "T" { if !n.to.contains(side) { break; } o.way.push([to, side, -1, o.beat]); o.beat += 1; for e in n.to { if e != side { outs.push(e); } } }
            else if n.to != () && side == n.stem { outs = n.to; }
            else { let e = way_out(n, side); if e == -1 { break; } outs = [e]; }
            let into = if n.k == "T" { -1 } else { side };
            // (Round and round is no way home)
            let again = false;
            for p in o.way { if p[0] == to && p[1] == into && outs.contains(p[2]) { again = true; } }
            if again || outs.len() == 0 { break; }
            for k in 1..outs.len() { let other = o; other.way.push([to, into, outs[k], o.beat]); other.out = outs[k]; open.push(other); }
            o.way.push([to, into, outs[0], o.beat]); o.out = outs[0];
        }
    }
    // What it covers at each beat, for finding out who meets whom
    let all = [];
    for way in found {
        let covers = [];
        let wants = 0;
        let trail = [];
        for p in way {
            while covers.len() < p[3] { covers.push(if trail.len() == 0 || covers.len() <= t.at { [] } else { covers[covers.len() - 1] }); }
            if p[1] != -2 { trail.push(p[0]); for g in this.wagons { if g[0] == p[0] && p[2] != -1 { wants += 1; } } }
            let at = []; for k in 0..min(wants + 1, trail.len()) { at.push(trail[trail.len() - 1 - k]); }
            covers.push(if trail.len() <= 1 { [] } else { at });
        }
        // (At its station it's out of everybody's way)
        covers.pop();
        all.push(#{ way: way, covers: covers, long: wants });
    }
    all
}
fn they_meet(a, b) {
    let n = min(a.len(), b.len());
    for t in 0..n {
        let one = a[t]; let two = b[t];
        if one.len() == 0 || two.len() == 0 { continue; }
        for q in one { if two.contains(q) { return true; } }
        if t > 0 && a[t - 1].len() > 0 && b[t - 1].len() > 0 && one[0] == b[t - 1][0] && two[0] == a[t - 1][0] { return true; }
    }
    false
}
fn choose() {
    if this.leaves > this.enough { return; }
    let i = this.picks.len();
    if i == this.ways.len() {
        this.leaves += 1;
        let made = this.turns_for();
        if made != () && (this.best == () || made.turns < this.best.turns) { this.best = made; }
        return;
    }
    for way in this.ways[i] {
        let fine = true;
        for o in this.picks { if they_meet(o.covers, way.covers) { fine = false; break; } }
        if !fine { continue; }
        this.picks.push(way);
        this.choose();
        this.picks.pop();
    }
}
// Which points to turn, and when, for the ways picked: [square, how it has to be, from, until]. () when nobody is that quick.
fn turns_for() {
    let uses = [];
    for p in this.picks { for s in p.way {
        if s[1] == -2 { continue; }
        let c = this.cells[s[0]];
        if c.k == "T" { if s[1] == -1 { uses.push([s[3] * 1000 + s[0], s[0], s[2], s[3], s[3]]); } }
        else if c.k == "R" && c.to != () { uses.push([s[3] * 1000 + s[0], s[0], if s[1] == c.stem { c.to.index_of(s[2]) } else { -1 }, s[3], s[3] + 1 + p.long]); }
    } }
    uses.sort(|a, b| a[0] - b[0]);
    let now = []; now.pad(this.cells.len(), -1);
    let free = []; free.pad(this.cells.len(), 0);
    let turns = 0;
    let list = [];
    for u in uses {
        let q = u[1]; let c = this.cells[q];
        if now[q] == -1 { now[q] = c.now; }
        if u[2] != -1 && u[2] != now[q] {
            let taps = 1;
            if c.k == "T" { taps = (c.to.index_of(u[2]) - c.to.index_of(now[q]) + c.to.len()) % c.to.len(); }
            turns += taps; now[q] = u[2];
            list.push([q, u[2], free[q], u[3], taps]);
        }
        free[q] = max(free[q], u[4]);
    }
    // One hand makes them all, the most urgent first. What can be turned before the trains set off costs no time.
    let hand = 0.0;
    for l in list { if l[2] > 0 { hand = max(hand, l[2] * 1.0) + 0.5 + l[4] * 0.3; if hand > l[3] - 0.4 { return; } } }
    #{ turns: turns, list: list }
}
// The board's squares with everything laid as it was meant
fn solved() {
    let b = this;
    for q in 0..b.cells.len() { b.take(q); if b.cells[q] != () && (b.cells[q].mine ?? 0) > 0 { b.take(q); } }
    b.budget = 999;
    for f in this.fix { if !b.put(f[0], f[1], f[2]) { return (); } }
    b.cells
}

/* ---- Levels ---- */

fn level_plan(n) {
    if n > trek_last() { return make_level(n - trek_last()); }
    let l = content("land" + (n - 1) / 10)[(n - 1) % 10];
    l.land = (n - 1) / 10;
    l
}
fn set_level(n) {
    let plan = level_plan(n);
    this.name = plan.name; this.land = plan.land; this.trek.screen = "play";
    this.b = build(plan);
    let cells = this.b.solved();
    this.plan = if cells == () { () } else { this.b.solve(cells) };
    this.par = this.b.budget + if this.plan == () { 0 } else { this.plan.turns };
    this.turns = 0; this.run = (); this.guided = false; this.bumps = 0; this.lay = (); this.press = (); this.near = false; this.quick = false; this.note_time = 0.0;
    this.cur = [this.b.w / 2, this.b.d / 2];
    this.zoom = this.fit();
    this.see(this.b.w / 2.0, this.b.d / 2.0);
}
fn begin(n) {
    this.set_level(n);
    let part = "level" + n;
    if n <= trek_last() && (n - 1) % 10 == 0 && n > 1 { this.tell("land" + (n - 1) / 10); } else if n > trek_last() { this.tell("wild"); } else { this.tell(part); }
}
fn moves_now() { this.b.laid() + this.turns + if this.run != () { this.run.turns } else { 0 } }

// Makes a level: trains one after another, each by a way that would sooner share track than lay its own
fn make(plan) {
    let w = 7 + (plan.hard * 2.0).to_int(); let d = 9 + (plan.hard * 3.0).to_int();
    let n = limit(plan.trains.round().to_int(), 2, 5);
    let made = #{ size: [w, d], trains: [], rocks: [], cows: [], wagons: [], tunnels: [], tables: [], turned: [], land: ["meadow", "shore", "snow", "night"].index_of(plan.land), name: pick(["Clover", "Button", "Pebble", "Thimble", "Lantern", "Biscuit", "Puddle", "Acorn", "Ribbon", "Marmalade"]) + " " + pick(["Junction", "Halt", "Corner", "Crossing", "Sidings", "Bend", "Loop", "End", "Vale", "Hill"]) };
    let b = #{ w: w, d: d, cells: [], budget: 0 };
    b.cells.pad(w * d, ());
    for i in 0..(w * d * 0.12).to_int() { let q = random(w * d); let x = q % w; let z = q / w; if x > 0 && z > 0 && x < w - 1 && z < d - 1 { b.cells[q] = #{ k: "#", p: [] }; made.rocks.push([x, z]); } }
    let looks = [0, 1, 2, 3, 4, 5]; looks = shuffled(looks);
    for i in 0..n {
        // (A few goes at each, since the next may have no room or no way)
        let done = false;
        for again in 0..6 {
            // From below or the left, to above or the right
            let from = if random(3) > 0 { [1 + random(w - 2), d - 1, 0] } else { [0, d / 2 + random(d / 2 - 1), 1] };
            let to = if random(3) > 0 { [1 + random(w - 2), 0, 0] } else { [w - 1, 1 + random(d / 2 - 1), 1] };
            let a = from[1] * w + from[0]; let z = to[1] * w + to[0];
            // (With room before each, for their houses)
            if b.cells[a] != () || b.cells[z] != () { continue; }
            let near = false;
            for side in [a - 1, a + 1, z - 1, z + 1] { if side >= 0 && side < w * d && b.cells[side] != () && (b.cells[side].k == "D" || b.cells[side].k == "S") { near = true; } }
            if near { continue; }
            let had = b.cells;
            b.cells[a] = #{ k: "D", p: [], i: looks[i], side: from[2] }; b.cells[z] = #{ k: "S", p: [], i: looks[i], side: back(to[2]) };
            let way = b.wander(a, from[2], z, back(to[2]));
            let words = "";
            let fits = way != ();
            if fits {
                let q = a;
                for k in 0..way.len() {
                    words += ["N", "E", "S", "W"][way[k]];
                    q = b.next_to(q, way[k]);
                    if k < way.len() - 1 && !b.join(q, back(way[k]), way[k + 1]) { fits = false; break; }
                }
            }
            if !fits { b.cells = had; continue; }
            made.trains.push([looks[i], i * (5 - plan.hard.round().to_int()), from[0], from[1], words]);
            done = true;
            break;
        }
        if !done { return; }
    }
    // Points begin either way
    let points = 0;
    for q in 0..w * d { if b.cells[q] != () && b.cells[q].to != () { points += 1; if random(2) == 0 { made.turned.push([q % w, q / w]); } } }
    if points == 0 { return; }
    // A few squares are the player's to lay
    let gone = (plan.lay ?? 0.0).round().to_int();
    let plain = [];
    for q in 0..w * d { let c = b.cells[q]; if c != () && c.k == "R" && c.p.len() == 1 { plain.push(q); } }
    if plain.len() < gone + 4 { return; }
    let taken = shuffled(plain).extract(0, gone);
    // Squares that only one train passes, for a cow, or for wagons that nobody else takes
    let quiet = [];
    for q in shuffled(plain) { let passes = 0; for t in made.trains { if way_squares(t, w).contains(q) { passes += 1; } } if passes == 1 && !taken.contains(q) { quiet.push(q); } }
    if plan.cow == true && quiet.len() > 0 { let q = quiet.pop(); made.cows.push([q % w, q / w]); }
    if plan.wagons == true { for k in 0..min(2, quiet.len()) { let q = quiet.pop(); made.wagons.push([q % w, q / w, looks[5 - k]]); } }
    for i in 0..n {
        let t = made.trains[i];
        let squares = way_squares(t, w);
        let words = "";
        for k in 0..squares.len() { let l = t[4].sub_string(k, 1); words += if taken.contains(squares[k]) { l.to_lower() } else { l }; }
        made.trains[i][4] = words;
    }
    // (Whether the trains can all get home was found out when its try was noted in game.json)
    if plan.known { return made; }
    let board = build(made);
    if board.bad != "" { return; }
    board.most = 4;
    let cells = board.solved();
    if cells == () { return; }
    let s = board.solve(cells);
    if s == () || s.turns < 1 + (plan.hard * 1.8).to_int() { return; }
    made
}
fn shuffled(list) { let all = []; while list.len() > 0 { all.push(list.remove(random(list.len()))); } all }
fn way_squares(t, w) { let all = []; let q = t[3] * w + t[2]; for s in steps_of(t[4]) { q += dx(s[0]) + dz(s[0]) * w; all.push(q); } all }
// A way from one square to another that likes track that's there already, as a list of ways
fn wander(a, out, z, side) {
    let far = []; far.pad(this.cells.len() * 4, 99999);
    let from = []; from.pad(this.cells.len() * 4, -1);
    let queue = []; queue.pad(240, []);
    let costs = []; for c in this.cells { costs.push(if c == () { 2 + random(4) } else { 1 }); }
    let first = this.next_to(a, out) * 4 + back(out);
    far[first] = 0; queue[0].push(first);
    for cost in 0..240 {
        let k = 0;
        while k < queue[cost].len() {
            let at = queue[cost][k]; k += 1;
            if far[at] != cost { continue; }
            let q = at / 4; let into = at % 4;
            if q == z {
                if into != side { continue; }
                let all = [];
                let s = at;
                while s != -1 { all.insert(0, back(s % 4)); s = from[s]; }
                return all;
            }
            let c = this.cells[q];
            if c != () && c.k != "R" { continue; }
            for d in 0..4 {
                if d == into || !can_join(c, into, d) { continue; }
                let n = this.next_to(q, d);
                if n < 0 { continue; }
                let more = cost + costs[n] + if d == back(into) { 0 } else { 1 };
                let to = n * 4 + back(d);
                if more < 240 && more < far[to] { far[to] = more; from[to] = at; queue[more].push(to); }
            }
        }
    }
    ()
}

/* ---- The view ---- */

// The camera looks down at 45 degrees, so what's deep and what's high both shrink by this
fn lean() { 0.7071 }
fn fit() { max(max(this.b.w + 0.7, (this.b.d + 1.9) * lean() / 1.13), 6.6) }
fn far_zoom() { if this.b.budget > 0 { this.fit() } else { min(this.fit(), 10.4) } }
fn seen_at(x, y, z) { [0.5 + (x - this.cx) / this.zoom, 0.8 + ((z - this.cz) - y) * lean() / this.zoom] }
fn place_at(x, y) { [this.cx + (x - 0.5) * this.zoom, this.cz + (y - 0.8) * this.zoom / lean()] }
fn see(x, z) {
    let half = this.zoom / 2.0 - 0.35; let high = 0.56 * this.zoom / lean() - 0.7;
    let w = this.b.w; let d = this.b.d;
    this.cx = if half * 2.0 >= w { w / 2.0 } else { limit(x * 1.0, half, w - half) };
    this.cz = if high * 2.0 >= d { d / 2.0 } else { limit(z * 1.0, high, d - high) };
}
fn square_at(x, y) { let p = this.place_at(x, y); let c = p[0].floor().to_int(); let r = p[1].floor().to_int(); if c < 0 || r < 0 || c >= this.b.w || r >= this.b.d { -1 } else { r * this.b.w + c } }
fn cells_now() { if this.run != () { this.run.cells } else { this.b.cells } }

/* ---- Laying track ---- */

fn side_to(from, to) { let d = to - from; if d == 1 { 1 } else if d == -1 { 3 } else if d > 1 { 2 } else { 0 } }
// How a piece lies best in a square: it joins track that ends beside it, or goes straight on from where it's drawn
fn best_piece(q, into) {
    let ends = [];
    for d in [0, 1, 2, 3] { let n = this.b.next_to(q, d); if n >= 0 && this.b.opens(n, back(d)) { ends.push(d); } }
    if into >= 0 {
        if ends.contains(back(into)) { return [into, back(into)]; }
        for e in ends { if e != into { return [into, e]; } }
        return [into, back(into)];
    }
    if ends.len() >= 2 { for e in ends { if ends.contains(back(e)) { return [e, back(e)]; } } return [ends[0], ends[1]]; }
    if ends.len() == 1 { return [ends[0], back(ends[0])]; }
    [0, 2]
}
fn put_piece(q, a, b) {
    let before = this.b.laid();
    let had = this.b.cells[q];
    if this.b.put(q, a, b) { if this.b.cells[q] != had { sound("lay"); return true; } return false; }
    if before >= this.b.budget && (had == () || had.k == "R") { this.say_so("That's all the track. Tap a piece to take it up."); }
    false
}
// Track drawn with a finger or the keys: `lay` is the square it's at, and the side it came in by
fn lay_to(q) {
    let from = this.lay.q;
    if q < 0 || q == from { return; }
    let x = q % this.b.w - from % this.b.w; let z = q / this.b.w - from / this.b.w;
    if abs(x) + abs(z) != 1 {
        // (A quick finger skips squares, so they're taken one at a time)
        let next = if abs(x) > abs(z) { from + if x > 0 { 1 } else { -1 } } else { from + if z > 0 { this.b.w } else { -this.b.w } };
        this.lay_to(next);
        if this.lay.q == next { this.lay_to(q); }
        return;
    }
    let d = side_to(from, q);
    let c = this.b.cells[from];
    // The square it leaves joins the way it came to the way it goes
    if c == () || (c.mine ?? 0) > 0 || (c.k == "R" && this.lay.into >= 0) {
        let into = this.lay.into;
        if into < 0 { into = this.best_piece(from, d)[1]; }
        if into != d { this.put_piece(from, into, d); }
    }
    this.lay = #{ q: q, into: back(d) };
    if this.b.cells[q] == () { this.put_piece(q, back(d), this.best_piece(q, back(d))[1]); }
}
fn tap_square(q) {
    if q < 0 { return false; }
    let c = this.b.cells[q];
    if is_points(c) { return this.turn_points(q); }
    if this.b.budget == 0 { return false; }
    if c != () && (c.mine ?? 0) > 0 { this.b.take(q); sound("up"); return true; }
    if c == () { let p = this.best_piece(q, -1); return this.put_piece(q, p[0], p[1]) || this.note_time > 0.0; }
    if c.k == "R" && c.p.len() == 1 && is_straight(c.p[0][0], c.p[0][1]) {
        // Across other track, but only where some leads there, so a stray tap uses none up
        let a = (c.p[0][0] + 1) % 4;
        for d in [a, back(a)] { let n = this.b.next_to(q, d); if n >= 0 && this.b.opens(n, back(d)) { return this.put_piece(q, a, back(a)); } }
    }
    false
}
// The player's own piece in a square, turned to the next of the six ways it can lie
fn turn_piece(q) {
    let c = this.b.cells[q];
    if c == () || c.k != "P" || c.p.len() != 1 { return false; }
    let all = [[0, 2], [1, 3], [0, 1], [1, 2], [2, 3], [3, 0]];
    let at = 0;
    for i in 0..6 { if c.p[0].contains(all[i][0]) && c.p[0].contains(all[i][1]) { at = i; } }
    let p = all[(at + 1) % 6];
    this.b.cells[q].p = [p];
    sound("lay");
    true
}
fn turn_points(q) {
    if this.run != () {
        if this.run.bump != () { return false; }
        let c = this.run.cells[q];
        if !is_points(c) { return false; }
        if this.run.busy(q) { sound("no"); return "keep"; }
        this.run.turn_at(q); this.run.turns += 1;
        sound("click");
        return "keep";
    }
    if !is_points(this.b.cells[q]) { return false; }
    this.b.turn_at(q); this.turns += 1;
    sound("click");
    true
}
fn wake(i) {
    if this.run == () { this.say_so("She only wakes for a train."); return "keep"; }
    if this.run.cows[i].up == -1 { this.run.cows[i].up = this.run.beat + 2; sound("moo"); }
    "keep"
}

/* ---- Playing ---- */

fn depart() {
    if this.run != () { this.run = (); this.lay = (); sound("tap"); return "keep"; }
    this.run = this.b.new_run();
    this.run.after = 0.0;
    this.lay = (); this.press = ();
    sound("whistle");
    "keep"
}
// How long a beat is, in seconds
fn beat_long() { if this.quick { 0.5 } else { 1.1 } }
fn on_frame(seconds) {
    this.time += seconds;
    if this.talk_frame(seconds) { return true; }
    let moving = this.note_time > 0.0;
    this.note_frame(seconds);
    if this.trek.screen != "play" { return moving; }
    let want = if this.near { min(this.far_zoom(), 6.4) } else { this.far_zoom() };
    if abs(this.zoom - want) > 0.01 { this.zoom += (want - this.zoom) * min(seconds * 6.0, 1.0); this.see(this.cx, this.cz); moving = true; }
    if this.run == () { return moving; }
    let r = this.run;
    if r.bump != () {
        this.run.after += seconds;
        if this.run.after > 1.7 { this.send_back(r.bump); }
        return true;
    }
    if r.home == r.trains.len() {
        // (Kept at once, so leaving before the end card doesn't lose it)
        if r.after == 0.0 { this.keep_win(); }
        this.run.after += seconds;
        if this.run.after > 0.9 { this.win(); }
        return true;
    }
    this.run.run_on(min(seconds, 0.1) / this.beat_long());
    for h in this.run.heard { switch h[0] { "off" => sound("puff"), "home" => { sound("home"); this.cheer(h[1]); }, "hook" => sound("hook"), "moo" => sound("moo"), "tunnel" => sound("tunnel"), _ => sound("bump") } }
    this.run.heard = [];
    // Round and round for ever is only fun for a while
    if this.run.t > 150.0 { this.send_back(#{ kind: "long", i: 0, j: -1 }); }
    true
}
fn cheer(i) { let q = this.run.trains[i].q; let p = this.seen_at(q % this.b.w + 0.5, 0.8, q / this.b.w + 0.5); burst(limit(p[0], 0.05, 0.95), p[1], look_of(this.run.trains[i].look).color, 14); }
// A bump costs nothing: the trains go back to where they started, and the track stays as it is
fn send_back(b) {
    this.run = (); this.bumps += 1;
    this.say_so(switch b.kind {
        "meet" => pick(["Oops, a bump! Everybody's fine.", "Bonk! They're only dizzy."]),
        "wrong" => "Wrong station! Look at the signs.",
        "order" => "The wagons are in the wrong order.",
        "long" => "They've been round and round. Let's try again!",
        _ => "The track ends there!"
    });
    sound("aw");
}
fn keep_win() {
    this.moves = this.moves_now();
    this.won = 1 + (if this.bumps == 0 { 1 } else { 0 }) + (if this.moves <= this.par { 1 } else { 0 });
    this.trek_won(this.won);
}
fn win() {
    this.run = (); this.trek.screen = "end";
    fireworks(["star", "hero", "good", "second"], 0.4);
    sound("win");
    if this.trek.level == trek_last() { this.tell("end"); }
}
// Lays one piece where it belongs, and once they all are, shows when to turn which points
fn give_hint() {
    let b = this.b;
    if this.run == () {
        for f in b.fix {
            let c = b.cells[f[0]];
            if c != () && (c.p.contains([f[1], f[2]]) || c.p.contains([f[2], f[1]])) { continue; }
            // Make room for it, by taking up what doesn't belong
            if c != () && c.k == "P" { let keep = false; for g in b.fix { if g[0] == f[0] && g != f && (c.p.contains([g[1], g[2]]) || c.p.contains([g[2], g[1]])) { keep = true; } } if !keep { this.b.take(f[0]); } }
            if this.b.laid() >= b.budget { for q in 0..b.cells.len() { let o = this.b.cells[q]; if o != () && (o.mine ?? 0) > 0 && !b.fix.some(|g| g[0] == q) { this.b.take(q); break; } } }
            if this.b.laid() >= b.budget { for g in b.fix { let o = this.b.cells[g[0]]; if o != () && (o.mine ?? 0) > 0 && !(o.p.contains([g[1], g[2]]) || o.p.contains([g[2], g[1]])) { this.b.take(g[0]); break; } } }
            if this.b.put(f[0], f[1], f[2]) { sound("hint"); let p = this.seen_at(f[0] % b.w + 0.5, 0.2, f[0] / b.w + 0.5); burst(p[0], p[1], "star", 10); return true; }
        }
        // What's left over isn't needed
        for q in 0..b.cells.len() { let o = b.cells[q]; if o != () && (o.mine ?? 0) > 0 && !b.fix.some(|g| g[0] == q) { this.b.take(q); sound("up"); return true; } }
    }
    this.guided = !this.guided;
    sound("hint");
    this.say_so(if !this.guided { "No more help. You've got this!" } else if this.plan != () && this.plan.list.len() == 0 { "All set. Let them go!" } else { "Turn the points as they light up." });
    "keep"
}
// Which points a hint would turn now: [square, how], or ()
fn guide_now() {
    if this.plan == () { return; }
    let cells = this.cells_now();
    let beat = if this.run == () { -1 } else { this.run.beat };
    let seen = [];
    for l in this.plan.list {
        if seen.contains(l[0]) || l[3] <= beat { continue; }
        seen.push(l[0]);
        let how = if cells[l[0]].k == "T" { l[1] } else { l[1] };
        if cells[l[0]].now == how { continue; }
        if (this.run == () && l[2] == 0) || (this.run != () && l[2] <= beat && !this.run.busy(l[0])) { return [l[0], how]; }
    }
    ()
}

/* ---- The demo ---- */

fn watch_start() { this.trek_away(); }
fn next_press() {
    let next = this.trek_demo(); if next != () { return next; }
    if this.seen_level != this.trek.level { this.seen_level = this.trek.level; this.tried = -1; return ["wait", 1.6]; }
    let b = this.b;
    if this.run != () {
        if this.run.bump != () || this.run.home == this.run.trains.len() { return (); }
        // The cows are up before the trains come, unless it counts on waiting for them
        if this.plan != () && !this.plan.asleep { for i in 0..b.cows.len() { if this.run.cows[i].up == -1 && this.shows("cow" + i) { return #{ act: ["spot", "cow" + i], aim: 0.3, rest: 0.1 }; } } }
        let turn = this.guide_now();
        if turn != () { return this.turn_press(turn[0], 0.3, 0.1); }
        // Nothing left to turn, so they can hurry
        let beat = this.run.beat;
        if !this.quick && beat > 3 && this.plan != () && !this.plan.list.some(|l| l[3] > beat) { return #{ act: ["spot", "quick"], aim: 0.5, rest: 0.2 }; }
        return ();
    }
    if this.bumps > 1 { return "next"; }
    // Track that's missing is drawn in one go, from the square before it to the one after
    for i in 0..b.fix.len() {
        let f = b.fix[i]; let c = b.cells[f[0]];
        if c != () && (c.p.contains([f[1], f[2]]) || c.p.contains([f[2], f[1]])) { continue; }
        if this.tried == i { this.give_hint(); return ["wait", 0.6]; }
        this.tried = i;
        let way = [b.next_to(f[0], f[1]), f[0], b.next_to(f[0], f[2])];
        for k in i + 1..b.fix.len() { let g = b.fix[k]; if g[0] != way[way.len() - 1] || b.next_to(g[0], g[1]) != way[way.len() - 2] { break; } way.push(b.next_to(g[0], g[2])); }
        let act = ["pull"]; for q in way { act += this.seen_at(q % b.w + 0.5, 0.0, q / b.w + 0.5); }
        return #{ act: act, aim: 0.9, rest: 0.6 };
    }
    let turn = this.guide_now();
    if turn != () { return this.turn_press(turn[0], 0.7, 0.4); }
    #{ act: ["spot", "depart"], aim: 0.9, rest: 0.4 }
}
fn shows(id) { for s in this.spots() { if s.id == id { return true; } } false }
fn turn_press(q, aim, rest) { if !this.shows("q" + q) { this.turn_points(q); return ["wait", rest]; } #{ act: ["spot", "q" + q], aim: aim, rest: rest } }

/* ---- Pressing ---- */

fn spots() {
    let h = view_height();
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    let all = [
        #{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" },
        #{ id: "hint", x: 0.85, y: 0.03, w: 0.12, h: 0.12, label: if this.guided { "Stop the hints" } else { "A hint" } },
        #{ id: "depart", x: 0.6, y: h - 0.18, w: 0.36, h: 0.14, label: if this.run == () { "Let the trains go" } else { "Call the trains back" } }
    ];
    if this.run != () { all.push(#{ id: "quick", x: 0.42, y: h - 0.18, w: 0.15, h: 0.14, label: if this.quick { "Slower" } else { "Faster" } }); }
    if this.fit() > 7.2 { all.push(#{ id: "near", x: 0.715, y: 0.03, w: 0.12, h: 0.12, label: if this.near { "Further away" } else { "Closer" } }); }
    let cells = this.cells_now();
    let size = limit(0.95 / this.zoom, 0.085, 0.13);
    for q in 0..cells.len() {
        let c = cells[q];
        if !is_points(c) { continue; }
        let p = this.seen_at(q % this.b.w + 0.5, 0.0, q / this.b.w + 0.5);
        if p[0] < 0.02 || p[0] > 0.98 || p[1] < 0.18 || p[1] > h - 0.2 { continue; }
        let way = if c.k == "T" { c.now } else { c.to[c.now] };
        all.push(#{ id: "q" + q, x: p[0] - size / 2.0, y: p[1] - size / 2.0, w: size, h: size, label: (if c.k == "T" { "Turntable" } else { "Points" }) + " in row " + (q / this.b.w + 1) + ", column " + (q % this.b.w + 1) + ", leading " + ["up", "right", "down", "left"][way] });
    }
    for i in 0..this.b.cows.len() {
        if this.run != () && this.run.cows[i].up != -1 { continue; }
        let q = this.b.cows[i];
        let p = this.seen_at(q % this.b.w + 0.5, 0.2, q / this.b.w + 0.5);
        if p[0] > 0.02 && p[0] < 0.98 && p[1] > 0.18 && p[1] < h - 0.2 { all.push(#{ id: "cow" + i, x: p[0] - size / 2.0, y: p[1] - size / 2.0, w: size, h: size, label: "A sleeping cow. Wake her" }); }
    }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    // (Going back from the map begins the level again)
    if id == "shut" { sound("tap"); return this.trek_play(this.trek.level); }
    if this.trek.screen != "play" { return this.trek_spot(id); }
    if id.starts_with("cow") { return this.wake(parse_int(id.sub_string(3))); }
    if id.starts_with("q") && id != "quick" { return this.turn_points(parse_int(id.sub_string(1))); }
    switch id {
        "map" => { this.run = (); return this.trek_spot(id); }
        "hint" => return this.give_hint(),
        "depart" => return this.depart(),
        "quick" => { this.quick = !this.quick; sound("tap"); return "keep"; }
        "near" => { this.near = !this.near; sound("tap"); return "keep"; }
        _ => false
    }
}
fn on_press(x, y) {
    if this.trek.screen != "play" || y < 0.17 || y > view_height() - 0.19 { return false; }
    this.keys = false;
    this.press = #{ x: x, y: y, cx: this.cx, cz: this.cz, moved: false, counted: false, q: this.square_at(x, y) };
    "keep"
}
fn on_move(x, y) {
    let p = this.press;
    if p == () { return false; }
    if !p.moved {
        if distance(p.x, p.y, x, y) < 0.025 { return false; }
        this.press.moved = true;
        // From an empty square, or from the end of some track, it's drawn. From anywhere else the view moves
        if this.run == () && this.b.budget > 0 && p.q >= 0 && (this.b.cells[p.q] == () || this.b.cells[p.q].k != "#") { this.lay = #{ q: p.q, into: -1 }; }
    }
    if this.lay != () {
        // (All that's drawn in one go is one step to undo)
        let had = this.b;
        this.lay_to(this.square_at(x, y));
        if this.b != had && !p.counted { this.press.counted = true; return true; }
        return "keep";
    }
    this.see(p.cx - (x - p.x) * this.zoom, p.cz - (y - p.y) * this.zoom / lean());
    "keep"
}
fn on_release(x, y) {
    let p = this.press;
    this.press = (); this.lay = ();
    if p == () || this.trek.screen != "play" { return false; }
    if p.moved { return "keep"; }
    if this.run != () { return "keep"; }
    this.tap_square(p.q)
}
fn on_key(key) {
    if this.talk_key(key) { return "keep"; }
    if this.trek.screen != "play" { return false; }
    switch key {
        " " => return this.depart(),
        "h" => return this.give_hint(),
        "m" => return this.on_spot("map"),
        "z" => return this.on_spot("near"),
        "f" => return if this.run != () { this.on_spot("quick") } else { false }
    }
    // With nothing to lay, or once they roll, the arrows go from one set of points to the next by themselves
    if this.run != () || this.b.budget == 0 { return false; }
    if !this.keys { this.lay = (); }
    this.keys = true;
    let q = this.cur[1] * this.b.w + this.cur[0];
    if key.starts_with("Arrow") {
        let d = key_way(key);
        let to = this.b.next_to(q, d);
        if to < 0 { return "keep"; }
        this.cur = [to % this.b.w, to / this.b.w];
        // While track is being drawn it follows
        if this.lay != () { let had = this.b; this.lay_to(to); return if this.b != had { true } else { "keep" }; }
        return "keep";
    }
    switch key {
        "Enter" => { this.lay = (); let c = this.b.cells[q]; return if c != () && c.k == "P" { this.turn_piece(q) } else { this.tap_square(q) }; }
        "d" => { this.lay = if this.lay == () { #{ q: q, into: -1 } } else { () }; sound("tap"); return "keep"; }
        "x" | "Backspace" => { this.lay = (); if this.b.take(q) { sound("up"); return true; } return false; }
        _ => false
    }
}
fn finished() { false }
fn status() { if this.trek.screen == "play" { this.trek_name() + ", " + this.name + if this.b.budget > 0 { ", " + counted((this.b.budget - this.b.laid()), "piece") + " of track left" } else { "" } } else { "" } }
fn share() { let n = this.trek_total(); if n == 0 { "" } else { "I have " + counted(n, "star") + " in Goo Train!" } }

/* ---- Drawing ---- */

fn look_of(i) { content("looks")[i] }
fn side_x(d) { dx(d) * 0.5 }
fn side_z(d) { dz(d) * 0.5 }
// Where the trail is after so many squares: [x, z, ahead x, ahead z, the square, how far through it]
fn on_trail(trail, far, w) {
    let far = max(far, 0.0);
    let i = min(far.floor().to_int(), trail.len() - 1);
    let f = min(far - i, 1.0);
    let e = trail[i]; let q = e[0];
    let mx = q % w + 0.5; let mz = q / w + 0.5;
    if e[1] == -1 { return [mx + side_x(e[2]) * f, mz + side_z(e[2]) * f, dx(e[2]), dz(e[2]), i, f]; }
    if e[2] == -1 { return [mx + side_x(e[1]) * (1.0 - f), mz + side_z(e[1]) * (1.0 - f), -dx(e[1]), -dz(e[1]), i, f]; }
    if is_straight(e[1], e[2]) { return [mx + side_x(e[1]) * (1.0 - 2.0 * f), mz + side_z(e[1]) * (1.0 - 2.0 * f), dx(e[2]), dz(e[2]), i, f]; }
    let c = cos(f * 1.5708); let s = sin(f * 1.5708);
    let ax = side_x(e[1]); let az = side_z(e[1]); let bx = side_x(e[2]); let bz = side_z(e[2]);
    [mx + ax + bx - bx * c - ax * s, mz + az + bz - bz * c - az * s, bx * s - ax * c, bz * s - az * c, i, f]
}
// A piece of track, as a model for each land: straight up and down, or a curve from up to right
fn make_pieces(l) {
    let n = this.land;
    for bend in [false, true] {
        let name = (if bend { "bend" } else { "rail" }) + n;
        if !model(name) { continue; }
        for part in ["bed", "top"] {
            if track(name + part) {
                let high = if part == "bed" { 0.05 } else { 0.1 };
                if bend { for i in 0..7 { let a = i * 0.2618; track_point(0.5 - 0.5 * cos(a), high, -0.5 + 0.5 * sin(a)); } } else { track_point(0, high, 0.5); track_point(0, high, 0); track_point(0, high, -0.5); }
                end_track();
            }
        }
        solid_track(name + "bed", #{ wide: 0.62, rail: 0.0, color: l.bed, floor: l.bed, look: "rock" });
        solid_track(name + "top", #{ wide: 0.27, rail: 0.06, color: l.rail, ties: 0.25, tie: l.tie });
        end_model();
    }
    for bend in [false, true] {
        let name = if bend { "lit bend" } else { "lit rail" };
        if !model(name) { continue; }
        solid_track((if bend { "bend" } else { "rail" }) + n + "top", #{ wide: 0.27, rail: 0.075, color: "lit" });
        end_model();
    }
}
fn piece(p, x, y, z, n, lit) {
    let a = p[0]; let b = p[1];
    let bend = !is_straight(a, b);
    let turn = if !bend { a % 2 * 90.0 } else { -90.0 * if (a + 1) % 4 == b { a } else { b } };
    solid_model(if lit { if bend { "lit bend" } else { "lit rail" } } else { (if bend { "bend" } else { "rail" }) + n }, #{ x: x, y: y, z: z, turn: turn });
}
// Something to stand in the way, or about the board
fn stand(land, x, z, size, k, l) {
    let j = luck(k + 11);
    switch land {
        0 => if k % 5 == 0 { grow_toadstool(x, 0.0, z, 0.7 * size, "#ff5f6d"); } else { solid_tree(#{ x: x, y: 0.0, z: z, w: 0.95 * size, h: (1.2 + j * 0.4) * size, color: ["#5fae3f", "#8fcf4a", "#4f9a4f"][k % 3], trunk: "#8a5a3c", seed: k }); },
        1 => if k % 3 == 0 { solid_ball(#{ x: x, y: 0.06, z: z, w: 0.72 * size, h: 0.56 * size, d: 0.6 * size, color: "#c9b49a", look: "rock" }); solid_ball(#{ x: x + 0.24 * size, y: 0.04, z: z + 0.2 * size, size: 0.3 * size, color: "#b8a288", look: "rock" }); } else { grow_palm(x, 0.0, z, 0.41 * size, (1.1 + j * 0.4) * size, (j - 0.5) * 0.5); },
        2 => if k % 4 == 0 { grow_crystals(x, 0.0, z, 0.9 * size, "#a8dcff", "jelly"); } else { solid_tree(#{ x: x, y: 0.0, z: z, w: 0.86 * size, h: (1.35 + j * 0.4) * size, color: ["#3f8a7c", "#5fa89a"][k % 2], trunk: "#7a5a4c", seed: k, kind: "pine" }); },
        _ => grow_glowcap(x, 0.0, z, 0.86 * size, (0.8 + j * 0.6) * size, (j - 0.5) * 0.4, "#c8b8ff", ["#ff6fc8", "#5fd8ff", "#b88cff"][k % 3], "glow")
    }
}
fn make_board(l) {
    let b = this.b; let w = b.w; let d = b.d;
    solid_block(#{ x: w / 2.0, y: -1.0, z: d / 2.0, w: 60, h: 1, d: 60, color: l.ground, look: l.ground_look });
    solid_block(#{ x: w / 2.0, y: -0.27, z: d / 2.0, w: w + 0.5, h: 0.5, d: d + 0.5, round: 0.2, color: l.edge });
    solid_block(#{ x: w / 2.0, y: -0.25, z: d / 2.0, w: w + 0.1, h: 0.5, d: d + 0.1, round: 0.08, color: l.top });
    // A lighter tile where track can still go, so it's plain to see
    for q in 0..b.cells.len() {
        let x = q % w + 0.5; let z = q / w + 0.5; let c = b.cells[q];
        if (q % w + q / w) % 2 == 0 { solid_block(#{ x: x, y: -0.24, z: z, w: 0.96, h: 0.5, d: 0.96, round: 0.04, color: l.square }); }
        if c == () { if b.budget == 0 && !b.cows.contains(q) && luck(q * 3 + this.trek.level) > 0.62 { stand(this.land, x, z, 0.62 + luck(q) * 0.28, q + this.trek.level, l); } continue; }
        if c.k == "#" { stand(this.land, x, z, 0.85 + luck(q) * 0.15, q + this.trek.level, l); }
        if c.k == "R" { for p in c.p { piece(p, x, if p == c.p[0] { 0.0 } else { 0.004 }, z, this.land, false); } }
        if c.k == "T" { solid_can(#{ x: x, y: 0.03, z: z, w: 1.02, h: 0.07, color: l.rail }); solid_can(#{ x: x, y: 0.05, z: z, w: 0.9, h: 0.07, color: l.bed }); }
        if c.k == "M" { this.make_mouth(c, x, z, l); }
        if c.k == "D" || c.k == "S" { this.make_house(c, x, z, l); }
    }
    // And a little of the world around it
    for i in 0..26 { let a = i * 2.4; let x = w / 2.0 + sin(a) * (w / 2.0 + 1.6 + luck(i) * 3.0); let z = d / 2.0 + cos(a) * (d / 2.0 + 1.5 + luck(i + 5) * 3.0); if x < -0.8 || x > w + 0.8 || z < -1.0 || z > d + 0.9 { solid_model("stand" + this.land + "." + i % 4, #{ x: x, y: -0.5, z: z, size: 1.1 + luck(i) * 0.5 }); } }
}
// A hill with a way in on one side
fn make_mouth(c, x, z, l) {
    let s = max(c.side, 0);
    solid_ball(#{ x: x - side_x(s) * 0.45, y: 0.05, z: z - side_z(s) * 0.45, w: 1.12 - abs(dx(s)) * 0.12, h: 1.7, d: 1.12 - abs(dz(s)) * 0.12, color: l.hill, look: l.ground_look });
    let turn = -90.0 * s;
    let ex = x + side_x(s) * 0.5; let ez = z + side_z(s) * 0.5;
    solid_block(#{ x: ex, y: 0.32, z: ez, w: 0.56, h: 0.64, d: 0.08, turn: turn, color: "#1a1428" });
    for e in [-0.35, 0.35] { solid_block(#{ x: ex + abs(dz(s)) * e, y: 0.36, z: ez + abs(dx(s)) * e, w: 0.16, h: 0.74, d: 0.2, turn: turn, round: 0.03, color: l.stone, look: "stone" }); }
    solid_block(#{ x: ex, y: 0.76, z: ez, w: 0.92, h: 0.18, d: 0.22, turn: turn, round: 0.05, color: l.stone, look: "stone" });
    solid_block(#{ x: x + side_x(s) * 0.8, y: 0.05, z: z + side_z(s) * 0.8, w: 0.3, h: 0.08, d: 0.2, turn: turn, color: l.rail });
}
// Where a train starts is an open shed, and its station a house with a roof of its color and a clock
fn make_house(c, x, z, l) {
    let color = look_of(c.i).color; let s = c.side; let turn = -90.0 * s;
    let ax = dx(s); let az = dz(s);
    // (Half a piece of track, to the side it's open to)
    solid_block(#{ x: x, y: 0.03, z: z, w: 0.92, h: 0.08, d: 0.92, round: 0.03, color: l.stone, look: "stone" });
    for e in [-0.135, 0.135] { solid_block(#{ x: x + ax * 0.12 + az * e, y: 0.1, z: z + az * 0.12 + ax * e, w: 0.06, h: 0.06, d: 0.76, turn: turn, color: l.rail }); }
    let bx = x - ax * 0.16; let bz = z - az * 0.16;
    if c.k == "S" {
        for e in [-0.36, 0.36] { solid_block(#{ x: bx + az * e, y: 0.36, z: bz + ax * e, w: 0.12, h: 0.62, d: 0.62, turn: turn, round: 0.03, color: "#fff6ea" }); }
        solid_block(#{ x: x - ax * 0.42, y: 0.36, z: z - az * 0.42, w: 0.8, h: 0.62, d: 0.1, turn: turn, round: 0.03, color: "#fff6ea" });
        solid_block(#{ x: bx, y: 0.72, z: bz, w: 0.98, h: 0.14, d: 0.78, turn: turn, round: 0.06, color: color });
        solid_block(#{ x: bx, y: 0.84, z: bz, w: 0.66, h: 0.16, d: 0.5, turn: turn, round: 0.07, color: color });
    } else {
        for e in [-0.4, 0.4] { for f in [-0.3, 0.3] { solid_can(#{ x: x + az * e + ax * f, y: 0.32, z: z + ax * e + az * f, w: 0.08, h: 0.6, color: "#ffffff" }); } }
        solid_block(#{ x: x - ax * 0.4, y: 0.22, z: z - az * 0.4, w: 0.5, h: 0.14, d: 0.1, turn: turn, round: 0.03, color: color });
    }
}
fn make_engine(i) {
    let paint = look_of(i).color;
    solid_block(#{ x: 0, y: 0.13, z: 0, w: 0.34, h: 0.09, d: 0.76, round: 0.03, color: "#3b3558" });
    solid_can(#{ x: 0, y: 0.31, z: 0.13, w: 0.32, h: 0.46, tilt: 90, round: 0.03, color: paint });
    solid_can(#{ x: 0, y: 0.31, z: 0.36, w: 0.34, h: 0.06, tilt: 90, round: 0.02, color: "gold" });
    solid_ball(#{ x: 0, y: 0.33, z: 0.41, size: 0.14, color: "#fff2b8", look: "glow" });
    solid_can(#{ x: 0, y: 0.54, z: 0.25, w: 0.12, h: 0.24, top: 1.6, color: "#3b3558" });
    solid_can(#{ x: 0, y: 0.66, z: 0.25, w: 0.21, h: 0.05, color: "gold" });
    solid_block(#{ x: 0, y: 0.27, z: -0.24, w: 0.42, h: 0.25, d: 0.29, round: 0.04, color: paint });
    solid_block(#{ x: 0, y: 0.4, z: -0.24, w: 0.45, h: 0.04, d: 0.33, round: 0.02, color: "gold" });
    for z in [0.27, 0.04, -0.24] { let w = if z < -0.1 { 0.23 } else { 0.17 }; for x in [-0.18, 0.18] { solid_can(#{ x: x, y: w / 2.0, z: z, w: w, h: 0.05, roll: 90, color: "#ffffff" }); } }
}
fn make_wagon(i) {
    let paint = look_of(i).color;
    solid_block(#{ x: 0, y: 0.12, z: 0, w: 0.32, h: 0.07, d: 0.56, round: 0.02, color: "#3b3558" });
    solid_block(#{ x: 0, y: 0.24, z: 0, w: 0.4, h: 0.2, d: 0.55, round: 0.05, color: paint });
    solid_block(#{ x: 0, y: 0.33, z: 0, w: 0.42, h: 0.035, d: 0.57, round: 0.015, color: "#ffffff" });
    for z in [0.17, -0.17] { for x in [-0.17, 0.17] { solid_can(#{ x: x, y: 0.08, z: z, w: 0.16, h: 0.05, roll: 90, color: "gold" }); } }
}
fn make_cow() {
    solid_ball(#{ x: 0, y: 0.2, z: 0, w: 0.72, h: 0.42, d: 0.46, color: "#fffaf2" });
    solid_ball(#{ x: 0.12, y: 0.31, z: 0.08, w: 0.26, h: 0.2, d: 0.26, color: "#5a4a6a" }); solid_ball(#{ x: -0.2, y: 0.3, z: -0.05, w: 0.24, h: 0.18, d: 0.28, color: "#5a4a6a" });
    solid_ball(#{ x: 0.4, y: 0.26, z: 0.1, w: 0.28, h: 0.26, d: 0.26, color: "#fffaf2" }); solid_ball(#{ x: 0.5, y: 0.2, z: 0.16, w: 0.18, h: 0.14, d: 0.2, color: "#ffb0c0" });
    for z in [-0.06, 0.24] { solid_can(#{ x: 0.36, y: 0.4, z: z, w: 0.05, h: 0.12, top: 0.3, color: "gold" }); }
    solid_ball(#{ x: 0.36, y: 0.12, z: 0.22, size: 0.11, color: "gold" });
}
// A sign that says which train or station it is: a shape as well as a color
fn mark(i, x, y, size) {
    let l = look_of(i);
    oval(x - size * 0.5, y - size * 0.5, size, size, "ink");
    oval(x - size * 0.44, y - size * 0.44, size * 0.88, size * 0.88, "light");
    sign(l.sign, x - size * 0.31, y - size * 0.31, size * 0.62, size * 0.62, l.color);
}
fn face(i, name, x, y, z, turn, size, mood) { let l = look_of(i); solid_goo(#{ name: name, x: x, y: y, z: z, turn: turn, size: size, color: l.color, eyes: l.eyes, wears: l.wears, mood: mood, loose: 0.4 }); }

fn draw() {
    let l = content("lands")[this.land];
    if this.on_map() { this.draw_map(); this.draw_talk(); return; }
    camera_flat(this.cx, 16, this.cz + 16, this.cx, 0, this.cz, this.zoom);
    sky(l.sky[0], l.sky[1]); sunlight(l.sun[0], l.sun[1], l.sun[2], l.sun[3]);
    this.make_pieces(l);
    for i in 0..4 { if model("stand" + this.land + "." + i) { stand(this.land, 0.0, 0.0, 1.0, i + 1, l); end_model(); } }
    if model("board", this.trek.level) { this.make_board(l); end_model(); }
    solid_model("board", #{ x: 0, y: 0, z: 0 });
    let cells = this.cells_now(); let w = this.b.w;
    for q in 0..cells.len() {
        let c = cells[q];
        if c == () { continue; }
        let x = q % w + 0.5; let z = q / w + 0.5;
        if (c.mine ?? 0) > 0 { for k in 0..c.p.len() { if c.k == "P" || k > 0 { piece(c.p[k], x, 0.008 * (k + 1), z, this.land, false); } } }
        if c.k == "R" && c.to != () && c.idle == () { piece([c.stem, c.to[c.now]], x, 0.012, z, this.land, true); }
        if c.k == "T" { let turn = -90.0 * c.now; solid_block(#{ x: x, y: 0.1, z: z, w: 0.44, h: 0.05, d: 0.94, turn: turn, round: 0.02, color: l.tie }); for e in [-0.135, 0.135] { solid_block(#{ x: x + dz(c.now) * e, y: 0.14, z: z + dx(c.now) * e, w: 0.06, h: 0.06, d: 0.94, turn: turn, color: "lit" }); } }
    }
    this.draw_cows();
    this.draw_wagons();
    this.draw_trains();
    if this.keys && this.run == () && this.b.budget > 0 && this.trek.screen == "play" { for d in 0..4 { solid_block(#{ x: this.cur[0] + 0.5 + side_x(d) * 0.94, y: 0.14, z: this.cur[1] + 0.5 + side_z(d) * 0.94, w: if d % 2 == 0 { 1.0 } else { 0.07 }, h: 0.07, d: if d % 2 == 0 { 0.07 } else { 1.0 }, color: if this.lay != () { "good" } else { "star" }, look: "glow" }); } }
    this.draw_signs(cells);
    this.draw_hud();
    this.draw_talk();
}
fn draw_cows() {
    if this.b.cows.len() == 0 { return; }
    if model("cow") { make_cow(); end_model(); }
    for i in 0..this.b.cows.len() {
        let q = this.b.cows[i]; let x = q % this.b.w + 0.5; let z = q / this.b.w + 0.5;
        let part = 0.0;
        if this.run != () && this.run.cows[i].up != -1 { part = limit(1.0 - (this.run.cows[i].up - this.run.t) / 2.0, 0.0, 1.0); }
        // Up and off to the side she goes
        let c = this.b.cells[q]; let s = if c != () && c.p.len() > 0 && c.p[0].contains(1) { 2 } else { 1 };
        solid_model("cow", #{ x: x + dx(s) * part * 0.62, y: 0.06 + sin(part * 9.4).abs() * 0.12, z: z + dz(s) * part * 0.62, turn: part * 30.0, size: 1.0 });
        if part == 0.0 { let p = this.seen_at(x + 0.3, 0.7, z); let k = (this.time * 0.6) % 1.0; if this.run == () { k = 0.5; } text("z", p[0] + 0.01 + k * 0.012, p[1] - k * 0.03, 0.045 + k * 0.012, fade("ink", 1.0 - k * 0.5)); }
    }
}
fn draw_wagons() {
    let all = if this.run != () { this.run.wagons } else { this.b.wagons };
    for g in all {
        let name = "wagon" + g[1];
        if model(name) { make_wagon(g[1]); end_model(); }
        let c = this.b.cells[g[0]];
        let across = c != () && c.p.len() > 0 && c.p[0].contains(1);
        let x = g[0] % this.b.w + 0.5; let z = g[0] / this.b.w + 0.5;
        solid_model(name, #{ x: x, y: 0.12, z: z, turn: if across { 90 } else { 0 } });
        face(g[1], "waits" + g[0], x, 0.4, z, 0, 0.34, "happy");
    }
}
fn draw_trains() {
    let r = this.run;
    let trains = if r != () { r.trains } else { this.b.trains };
    for i in 0..trains.len() {
        let t = trains[i];
        if r != () && t.st == "home" { let q = t.q; let s = this.b.cells[q].side; face(t.look, "driver" + i, q % this.b.w + 0.5 + dx(s) * 0.36, 0.08 + abs(sin(r.t * 4.0)) * 0.16, q / this.b.w + 0.5 + dz(s) * 0.36, 0, 0.4, "joy"); continue; }
        let trail = if r != () { t.trail } else { [[t.q, -1, this.b.cells[t.q].side]] };
        let far = 0.0;
        if r != () { far = trail.len() - 1 + limit(r.t - t.since, 0.0, 1.0); }
        let name = "engine" + t.look;
        if model(name) { make_engine(t.look); end_model(); }
        let p = on_trail(trail, far - 0.36, this.b.w);
        let bumped = r != () && r.bump != () && (r.bump.i == i || r.bump.j == i);
        let turn = atan(p[2], p[3]) * 57.29578;
        let hop = if bumped { abs(sin(r.after * 9.0)) * 0.2 * max(1.0 - r.after, 0.0) } else { 0.0 };
        let got = if r != () { t.got } else { [] };
        if !this.in_tunnel(trail, p) {
            solid_model(name, #{ x: p[0], y: 0.12 + hop, z: p[1], turn: turn, roll: if bumped { sin(r.after * 14.0) * 9.0 * max(1.0 - r.after * 0.7, 0.0) } else { 0.0 } });
            face(t.look, "driver" + i, p[0] - p[2] * 0.24, 0.42 + hop, p[1] - p[3] * 0.24, turn, 0.38, if bumped { "dizzy" } else if r != () && r.t - t.since > 1.5 && t.st != "depot" { "worried" } else { "joy" });
            // Puffs of steam stay where they were let out
            if r != () && r.bump == () && r.t - t.since < 1.0 && (t.st != "depot" || r.t > t.at) { for k in 0..3 { let age = (r.t * 1.5 + k / 3.0) % 1.0; let s = on_trail(trail, far - 0.1 - age * 0.66, this.b.w); solid_ball(#{ x: s[0], y: 0.88 + age * 0.6, z: s[1], size: 0.13 + age * 0.26, color: fade("#ffffff", 0.7 * (1.0 - age)) }); } }
        }
        for k in 0..got.len() {
            let g = on_trail(trail, far - 1.05 - k * 0.63, this.b.w);
            if this.in_tunnel(trail, g) { continue; }
            let one = "wagon" + got[k];
            if model(one) { make_wagon(got[k]); end_model(); }
            let turn = atan(g[2], g[3]) * 57.29578;
            solid_model(one, #{ x: g[0], y: 0.12, z: g[1], turn: turn });
            face(got[k], "rides" + i + "." + k, g[0], 0.4, g[1], turn, 0.34, "joy");
        }
    }
}
fn in_tunnel(trail, p) { let e = trail[p[4]]; if this.b.cells[e[0]].k != "M" { return false; } if e[1] == -1 { p[5] < 0.35 } else { p[5] > 0.6 } }
fn draw_signs(cells) {
    let w = this.b.w; let r = this.run;
    let size = limit(0.62 / this.zoom, 0.052, 0.085);
    let tip = if this.guided && this.trek.screen == "play" { this.guide_now() } else { () };
    // Who starts where, who lives where, and which wagons they're waiting for
    for q in 0..this.b.cells.len() {
        let c = this.b.cells[q];
        if c == () || c.k != "S" { continue; }
        let p = this.seen_at(q % w + 0.5, 1.25, q / w + 0.5);
        mark(c.i, p[0], p[1], size * 1.25);
        for t in this.b.trains { if t.look == c.i && t.wants.len() > 0 {
            let n = t.wants.len(); let s = size * 0.85;
            let x = limit(p[0] + size * 0.8, 0.02, 0.98 - s * n);
            rect(x - 0.006, p[1] - s * 0.6, s * n + 0.012, s * 1.2, s * 0.5, "ink");
            for k in 0..n { mark(t.wants[k], x + s * (k + 0.5), p[1], s * 0.94); }
        } }
    }
    let trains = if r != () { r.trains } else { this.b.trains };
    for i in 0..trains.len() {
        let t = trains[i];
        if r != () && t.st == "home" { continue; }
        let trail = if r != () { t.trail } else { [[t.q, -1, this.b.cells[t.q].side]] };
        let g = on_trail(trail, if r != () { trail.len() - 1 + limit(r.t - t.since, 0.0, 1.0) - 0.36 } else { 0.0 }, w);
        let p = this.seen_at(g[0], 1.45, g[1]);
        if this.in_tunnel(trail, g) { continue; }
        // A train out of sight shows at the edge where it is
        let x = limit(p[0], size * 0.7, 1.0 - size * 0.7); let y = limit(p[1], 0.2, view_height() - 0.24);
        mark(t.look, x, y, size * 1.05);
        let left = if r != () { t.at - r.t } else { t.at * 1.0 };
        if left > 0.0 && (r == () || t.st == "depot") { rect(x + size * 0.42, y - size * 0.42, size * 0.8, size * 0.84, size * 0.3, "ink"); text("" + left.ceiling().to_int(), x + size * 0.82, y + 0.002, size * 0.62, "light"); }
    }
    for g in if r != () { r.wagons } else { this.b.wagons } { let p = this.seen_at(g[0] % w + 0.5, 1.2, g[0] / w + 0.5); mark(g[1], p[0], p[1], size * 0.85); }
    // Points go over the rest, so one that has to be turned is never hidden by a train's sign
    for q in 0..cells.len() {
        let c = cells[q];
        if !is_points(c) { continue; }
        let p = this.seen_at(q % w + 0.5, 0.1, q / w + 0.5);
        let way = if c.k == "T" { c.now } else { c.to[c.now] };
        let on = tip != () && tip[0] == q;
        if on { let k = 1.35 + sin(this.time * 7.0) * 0.12; oval(p[0] - size * k / 2.0, p[1] - size * k / 2.0, size * k, size * k, "star"); }
        let held = r != () && r.busy(q);
        oval(p[0] - size / 2.0, p[1] - size / 2.0, size, size, if held { "off" } else if c.k == "T" { "table" } else { "button" });
        sign("arrow", p[0] - size * 0.31, p[1] - size * 0.31, size * 0.62, size * 0.62, "light", [270, 0, 90, 180][way]);
    }
    if r != () && r.bump != () { let t = r.trains[r.bump.i]; let g = on_trail(t.trail, t.trail.len() - 0.2, w); let p = this.seen_at(g[0], 1.2, g[1]); for k in 0..3 { let a = r.after * 4.0 + k * 2.1; sign("star", p[0] + sin(a) * 0.07 - 0.02, p[1] + cos(a) * 0.024 - 0.02, 0.04, 0.04, "star"); } }
}
fn round_box(s, color) { rect(s.x, s.y, s.w, s.h, min(s.w, s.h) * 0.34, color); }
fn draw_hud() {
    let h = view_height();
    if this.trek.screen == "end" {
        if this.talking() { return; }
        this.draw_trek_end(#{ title: if this.won == 3 { "Right on time!" } else { "Everybody's home!" }, good: true, stars: this.won, goo: look_of(this.b.trains[0].look).color, wears: look_of(this.b.trains[0].look).wears,
            says: if this.won == 3 { "In " + this.moves + if this.moves == 1 { " move, and no bumps" } else { " moves, and no bumps" } } else if this.moves > this.par { "It can be done in " + this.par + if this.par == 1 { " move" } else { " moves" } } else { "Without a bump there's another star" } });
        return;
    }
    let wide = if this.fit() > 7.2 { 0.505 } else { 0.64 };
    rect(0.18, 0.04, wide, 0.1, 0.045, paint("shade")); text(this.name, 0.18 + wide / 2.0, 0.092, fits(this.name, wide - 0.05, 0.056), "light");
    let y = h - 0.18;
    for s in this.spots() {
        let mx = s.x + s.w / 2.0; let my = s.y + s.h / 2.0;
        switch s.id {
            "map" => draw_map_button(s),
            "hint" => { round_box(s, if this.guided { paint("button") } else { paint("shade") }); oval(mx - 0.026, my - 0.036, 0.052, 0.052, "star"); rect(mx - 0.013, my + 0.012, 0.026, 0.022, 0.006, "light"); }
            "near" => { round_box(s, paint("shade")); let r = 0.052; ring(mx - r / 2.0 - 0.006, my - r / 2.0 - 0.006, r, r, 0.009, "light"); line(mx + 0.018, my + 0.018, mx + 0.034, my + 0.034, 0.012, "light"); line(mx - 0.017, my - 0.006, mx + 0.005, my - 0.006, 0.007, "light"); if !this.near { line(mx - 0.006, my - 0.017, mx - 0.006, my + 0.005, 0.007, "light"); } }
            "depart" => { draw_button(s, "", if this.run == () { paint("good") } else { paint("bad") }, true); if this.run == () { triangle_right(mx, my, 0.06); } else { rect(mx - 0.026, my - 0.026, 0.052, 0.052, 0.012, "light"); } }
            "quick" => { round_box(s, if this.quick { paint("button") } else { paint("shade") }); triangle_right(mx - 0.018, my, 0.042); triangle_right(mx + 0.02, my, 0.042); }
            _ => {}
        }
    }
    // What's been done of what it takes, and the track that's left
    let moves = this.moves_now();
    if this.par > 0 { badge("star", if moves <= this.par && this.bumps == 0 { paint("star") } else { paint("off") }, moves + " of " + this.par, 0.04, if this.b.budget > 0 { y - 0.03 } else { y + 0.027 }, 0.26); }
    if this.b.budget > 0 { let left = this.b.budget - this.b.laid(); rect(0.04, y + 0.07, 0.26, 0.085, 0.042, paint("shade")); for k in 0..2 { line(0.062, y + 0.1 + k * 0.026, 0.118, y + 0.1 + k * 0.026, 0.008, "light"); } for k in 0..3 { line(0.072 + k * 0.018, y + 0.092, 0.072 + k * 0.018, y + 0.134, 0.006, paint("path")); } text(left + " left", 0.205, y + 0.114, 0.046, "light"); }
    this.draw_note(0.17);
}
fn triangle_right(x, y, size) { sign("arrow", x - size / 2.0, y - size / 2.0, size, size, "light"); }
fn draw_map() {
    let l = content("lands")[this.trek.page]; let h = view_height();
    camera(0, 13, 13, 0, 0, 0.6, 43);
    sky(l.sky[0], l.sky[1]); haze(l.sky[1], 24, 60); sunlight(l.sun[0], l.sun[1], l.sun[2], l.sun[3]);
    let name = "map" + this.trek.page;
    if model(name) {
        solid_block(#{ x: 0, y: -1.5, z: 0, w: 160, h: 3, d: 160, color: l.ground, look: l.ground_look });
        for i in 0..46 { let a = i * 2.4; let r = 3.4 + (i % 9) * 1.35; let x = sin(a) * r; let z = cos(a) * r * 1.1; if abs(x) > 3.2 || z < -5.5 { stand(this.trek.page, x, z, 1.3 + luck(i) * 0.9, i, l); } }
        end_model();
    }
    solid_model(name, #{ x: 0, y: 0, z: 0 });
    this.draw_trek();
}
