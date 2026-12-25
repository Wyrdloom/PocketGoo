// Goo Railways. `this.b` is the railway being played, and `kept` has the free one while a map is played, and the other way
// round. Its land is `rows` of letters: . grass, t tree, ^ hill, ~ water. A square is known by one number, row * across + column.
//
// `rail` has which sides each square's track goes to (1 up, 2 right, 4 down, 8 left). A `yard` is where a train can stand:
// a station, or a passing place. It's three squares long, with a way in at each end (0 left or top, 1 right or bottom),
// and has one track or two. Yard n is station n while n is below the number of stations.
//
// Signals look after themselves by one rule: one train at a time between two yards, and only when there's a free track in the
// next one. So trains only jam when each has the track another needs, which `find_jams` looks for.

fn start(puzzle) {
    let game = #{ phase: "play", stage: 1, reached: 1, stars: [], talk: [], said: 0, told: [], quiet: 0.0, last_seen: 0, b: (), kept: #{}, cx: 6.0, cz: 8.0, zoom: 12.6, near: false, follow: 0, press: (), lay: (), sheet: (), picks: (), cur: (), says: "", says_for: 0.0, fast: 1, away: (), won_stars: 0, wait: 0.0 };
    game.begin(first_level());
    game
}

fn theme() { #{ button: "button", shade: "shade", good: "good", bad: "bad" } }
fn maps() { content("maps") }
fn land() { content("lands")[this.b.land] }

/* ---- What stations give and want ---- */

fn sorts(kind) {
    switch kind {
        "town" | "castle" => #{ gives: "goo", wants: ["goo", "pie", "lamp", "toy", "ice"] },
        "farm" => #{ gives: "berry", wants: [] }, "bakery" => #{ gives: "pie", wants: ["berry"] },
        "mine" => #{ gives: "gem", wants: [] }, "works" => #{ gives: "lamp", wants: ["gem"] },
        "camp" => #{ gives: "log", wants: [] }, "maker" => #{ gives: "toy", wants: ["log"] },
        "field" => #{ gives: "snow", wants: [] }, _ => #{ gives: "ice", wants: ["snow"] }
    }
}
fn many(good) { switch good { "goo" => "goos", "berry" => "berries", "gem" => "crystals", "log" => "logs", "snow" => "snow", "pie" => "pies", "lamp" => "lamps", "toy" => "toys", _ => "ices" } }
fn is_made(good) { ["pie", "lamp", "toy", "ice"].contains(good) }
fn is_town(kind) { kind == "town" || kind == "castle" }

/* ---- A railway begins ---- */

fn begin(n) {
    let map = make_level(n);
    this.stage = n;
    this.open_world(map, n);
    this.tell("map" + n);
}

fn open_world(map, n) {
    let w = map.rows[0].len();
    let h = map.rows.len();
    let none = [];
    none.pad(w * h, 0);
    this.b = #{ n: n, name: map.name, land: map.land, rows: map.rows, w: w, h: h, rail: none, yard_at: none, busy: none, paid: none, bare: 0, cut: [], yards: [], st: [], all: map.stations, trains: [], links: [], ways: #{}, ver: 1, box: [], fog: [], open: [], coins: map.coins ?? 300, time: 0.0, spent: 0, goal: 0, goals: map.goals, days: map.days ?? 0, count: #{}, happy: 0.0, grumpy: 0.0, ids: 1, soon: 0.0, jam: [], jammed: 0.0, earned: 0, lately: 0.0, opened: 0, marks: #{}, asks: 0 };
    this.open_stations(true);
    this.phase = "play"; this.wait = 0.0; this.near = false;
    this.fresh_view();
    this.zoom = this.far_zoom();
    this.look_at((this.b.box[1] + this.b.box[3]) / 2.0, (this.b.box[0] + this.b.box[2]) / 2.0);
}
fn fresh_view() { this.press = (); this.lay = (); this.sheet = (); this.picks = (); this.cur = (); this.says = ""; this.says_for = 0.0; this.follow = 0; }

// The stations of this goal, and the land around them
fn open_stations(first) {
    let new_ones = [];
    for i in 0..this.b.all.len() {
        let s = this.b.all[i];
        if s.at > this.b.goal || i < this.b.st.len() { continue; }
        let k = this.b.st.len();
        this.b.st.push(#{ k: s.k, name: s.name, r: s.r, c: s.c, line: [], have: if s.k == "farm" || s.k == "mine" || s.k == "camp" || s.k == "field" { 4 } else { 0 }, store: 0, make: 0.0, size: 1, fed: 0, served: false, came: this.b.time });
        this.b.yards.push(#{ k: "st", r: s.r, c: s.c, v: false, two: false, held: [0, 0], ends: [false, false] });
        for d in -1..2 { this.b.yard_at[s.r * this.b.w + s.c + d] = this.b.yards.len(); }
        new_ones.push(k);
    }
    // (Passing places come after the stations in the list, so their numbers move on)
    if !first && new_ones.len() > 0 { this.renumber(); }
    let box = [99, 99, -1, -1];
    for s in this.b.st { box = [min(box[0], s.r - 5), min(box[1], s.c - 5), max(box[2], s.r + 4), max(box[3], s.c + 5)]; }
    this.b.box = [max(box[0], 0), max(box[1], 0), min(box[2], this.b.h - 1), min(box[3], this.b.w - 1)];
    let seen = [];
    for r in 0..this.b.h { let line = ""; for c in 0..this.b.w { line += if r >= this.b.box[0] && r <= this.b.box[2] && c >= this.b.box[1] && c <= this.b.box[3] { "2" } else { "0" }; } seen.push(line); }
    this.b.fog = seen;
    this.changed_track();
    new_ones
}
// Stations are always first in `yards`, and passing places after them
fn renumber() {
    let was = this.b.yards;
    let order = [];
    for i in 0..was.len() { if was[i].k == "st" { order.push(i); } }
    for i in 0..was.len() { if was[i].k != "st" { order.push(i); } }
    let to = [];
    to.pad(was.len(), 0);
    for i in 0..order.len() { to[order[i]] = i; }
    this.b.yards = order.map(|i| was[i]);
    for q in 0..this.b.yard_at.len() { let y = this.b.yard_at[q]; if y > 0 { this.b.yard_at[q] = to[y - 1] + 1; } }
    this.renumber_trains(to);
}
fn renumber_trains(to) {
    for i in 0..this.b.trains.len() {
        if this.b.trains[i].yard >= 0 { this.b.trains[i].yard = to[this.b.trains[i].yard]; }
        this.b.trains[i].block = -1;
        for part in ["leg", "ahead"] {
            let g = this.b.trains[i][part];
            if g == () { continue; }
            // (One that has just left a passing place that's gone is still shown on its way out)
            if g.from >= 0 { if to[g.from] < 0 { let a = this.b.yards[g.from]; g.gone = [a.r, a.c, a.v]; } g.from = to[g.from]; }
            g.to = to[g.to];
            this.b.trains[i][part] = g;
        }
    }
}

/* ---- Track ---- */

fn letter(q) { this.b.rows[q / this.b.w][q % this.b.w] }
// Whether a square is under a station's houses, and whose
fn town_of(r, c) { for i in 0..this.b.st.len() { let s = this.b.st[i]; if r >= s.r - 2 && r <= s.r && c >= s.c - 1 && c <= s.c + 1 { return i; } } -1 }
fn cost_of(q) {
    switch this.letter(q) { '~' => 22, '^' => 26, 't' => if this.b.cut.contains(q) { 4 } else { 8 }, _ => 4 }
}
// The square just outside an end of a yard, or -1 past the map's edge
fn outside(y, end) {
    let a = this.b.yards[y];
    let r = a.r + if a.v { if end == 0 { -2 } else { 2 } } else { 0 };
    let c = a.c + if a.v { 0 } else if end == 0 { -2 } else { 2 };
    if r < 0 || c < 0 || r >= this.b.h || c >= this.b.w { -1 } else { r * this.b.w + c }
}
// Which way a step from one square to the next goes, as in `rail`
fn way_to(from, to) { let d = to - from; if d == 1 { 2 } else if d == -1 { 8 } else if d > 1 { 4 } else { 1 } }
fn back(side) { switch side { 1 => 4, 4 => 1, 2 => 8, _ => 2 } }
fn beside(q, side) { switch side { 1 => q - this.b.w, 4 => q + this.b.w, 2 => q + 1, _ => q - 1 } }
// The side of the square outside a yard's end that the yard is on
fn yard_side(y, end) { if this.b.yards[y].v { if end == 0 { 4 } else { 1 } } else if end == 0 { 2 } else { 8 } }
fn sides_of(mask) { let all = []; for s in [1, 2, 4, 8] { if (mask & s) != 0 { all.push(s); } } all }

// After anything about the track changed: where trains can go, and which squares are free to build on
fn changed_track() {
    this.b.ver += 1;
    this.b.ways = #{};
    let open = [];
    let w = this.b.w;
    for r in 0..this.b.h {
        let line = [];
        for c in 0..w { line.push(if this.b.fog[r][c] == '2' && this.b.yard_at[r * w + c] == 0 { 0 } else { 1 }); }
        open.push(line);
    }
    // (Nothing can be built where a station is going to be, either)
    for s in this.b.all { for r in s.r - 2..s.r + 1 { for c in s.c - 1..s.c + 2 { open[r][c] = 1; } } }
    this.b.open = open;
    // From each end of each yard, the closest way to every other yard with none in between
    let links = [];
    for y in 0..this.b.yards.len() {
        let ends = [];
        for end in 0..2 {
            let found = [];
            let first = this.outside(y, end);
            this.b.yards[y].ends[end] = false;
            if first >= 0 {
                let side = this.yard_side(y, end);
                let next_yard = this.b.yard_at[first];
                if next_yard > 0 {
                    // (Two yards end to end)
                    if this.b.marks["" + min(first, this.beside(first, side))] == true { this.b.yards[y].ends[end] = true; found.push(#{ to: next_yard - 1, end: this.end_at(next_yard - 1, first), tiles: [] }); }
                } else if (this.b.rail[first] & side) != 0 { this.b.yards[y].ends[end] = true; found = this.explore(y, first, side); }
            }
            ends.push(found);
        }
        links.push(ends);
    }
    this.b.links = links;
    this.b.lines = this.chains();
    // A scene has room for only so many solid things, so a land that's crowded with track is drawn more simply:
    // 0 for in full, 1 with fewer sleepers, 2 with none, and 3 with plain crossings
    let much = 0;
    for l in this.b.lines { much += if l.fork != () { l.fork.len() * (l.fork.len() - 1) * 6 } else { l.tiles.len() * 7 + 6 }; }
    much = much * min(1.0, 330.0 / (this.b.w * this.b.h));
    this.b.crowded = if much < 1000.0 { 0 } else if much < 1500.0 { 1 } else if much < 2100.0 { 2 } else { 3 };
    this.serve();
}
// Which end of a yard a square of it is
fn end_at(y, q) { let a = this.b.yards[y]; let mid = a.r * this.b.w + a.c; if q < mid { 0 } else { 1 } }

fn explore(home, first, side) {
    let came = #{};
    came["" + first] = -1;
    let queue = [first];
    let found = [];
    let had = [];
    let at = 0;
    while at < queue.len() {
        let q = queue[at];
        at += 1;
        for s in sides_of(this.b.rail[q]) {
            if q == first && s == side { continue; }
            let to = this.beside(q, s);
            let y = this.b.yard_at[to];
            if y > 0 {
                let end = this.end_at(y - 1, to);
                let key = y * 2 + end;
                if y - 1 == home || had.contains(key) { continue; }
                had.push(key);
                let tiles = [q];
                while came["" + tiles[0]] >= 0 { tiles.insert(0, came["" + tiles[0]]); }
                found.push(#{ to: y - 1, end: end, tiles: tiles });
            } else if came["" + to] == () && this.b.rail[to] != 0 { came["" + to] = q; queue.push(to); }
        }
    }
    found
}

// The track cut into lines from one yard, fork, or loose end to the next, for drawing. `ends` has the side it comes in by and goes out by
fn chains() {
    let all = [];
    let done = #{};
    let special = [];
    for q in 0..this.b.rail.len() {
        let m = this.b.rail[q];
        if m == 0 { continue; }
        let n = sides_of(m).len();
        if n != 2 { special.push(q); }
    }
    let begin_at = [];
    for y in 0..this.b.yards.len() { for end in 0..2 { if this.b.yards[y].ends[end] { let q = this.outside(y, end); if this.b.yard_at[q] == 0 { begin_at.push([q, this.yard_side(y, end)]); } } } }
    for q in special {
        let sides = sides_of(this.b.rail[q]);
        all.push(#{ tiles: [q], fork: sides });
        for s in sides { let to = this.beside(q, s); if this.b.yard_at[to] == 0 { begin_at.push([to, back(s)]); } }
    }
    // (And a ring with nothing on it)
    for q in 0..this.b.rail.len() { if this.b.rail[q] != 0 { begin_at.push([q, sides_of(this.b.rail[q])[0]]); } }
    for b in begin_at {
        let q = b[0]; let side = b[1];
        if done["" + q] == true || special.contains(q) { continue; }
        let tiles = [];
        let first = side;
        while this.b.yard_at[q] == 0 && !special.contains(q) && done["" + q] != true {
            done["" + q] = true;
            tiles.push(q);
            let out = this.b.rail[q] - side;
            side = back(out);
            q = this.beside(q, out);
        }
        all.push(#{ tiles: tiles, into: first, out: back(side) });
    }
    all
}

/* ---- Laying it ---- */

fn free_to_build(q) { let w = this.b.w; this.b.open[q / w][q % w] == 0 }
// Begins at a station, or at track that's there already
fn lay_from(x, z) {
    let r = z.floor().to_int(); let c = x.floor().to_int();
    if r < 0 || c < 0 || r >= this.b.h || c >= this.b.w { return false; }
    let q = r * this.b.w + c;
    let s = this.town_of(r, c);
    // (A little below the track counts too, since a thumb covers a lot)
    if s < 0 && r > 0 && this.b.rail[q] == 0 { s = this.town_of(r - 1, c); }
    if s < 0 && this.b.rail[q] == 0 { return false; }
    this.lay = #{ from: s, end: 0, way: if s >= 0 { [] } else { [q] }, to: -1, to_end: 0, had: 0, last: q, cost: 0 };
    this.sheet = ();
    true
}
// The shortest way over open land, from an end of a station to a square
fn way_from(s, end, q) {
    let from = this.outside(s, end);
    if from < 0 || !this.free_to_build(from) { return []; }
    let w = this.b.w;
    route(this.b.open, [from / w, from % w], [q / w, q % w]).map(|p| p[0] * w + p[1])
}
fn best_from(s, q) {
    let a = this.way_from(s, 0, q);
    let b = this.way_from(s, 1, q);
    if a.len() == 0 || (b.len() > 0 && b.len() < a.len()) { [1, b] } else { [0, a] }
}
fn lay_to(x, z) {
    let l = this.lay;
    let r = limit(z.floor().to_int(), 0, this.b.h - 1); let c = limit(x.floor().to_int(), 0, this.b.w - 1);
    let q = r * this.b.w + c;
    if q == l.last { return false; }
    this.lay.last = q;
    let s = this.town_of(r, c);
    if l.to >= 0 {
        if s == l.to { return true; }
        // It left the station again
        this.lay.to = -1; this.lay.way.truncate(l.had); l = this.lay;
    }
    if s >= 0 {
        if s == l.from { if l.way.len() < 8 { this.lay.way = []; } this.price_lay(); return true; }
        // The nearer of its ends
        let best = []; let end = 0;
        for e in 0..2 {
            let to = this.outside(s, e);
            if to < 0 || !this.free_to_build(to) { continue; }
            let way = if l.way.len() == 0 { let b = this.best_from(l.from, to); this.lay.end = if best.len() == 0 || b[1].len() < best.len() { b[0] } else { this.lay.end }; b[1] } else { this.longer(l.way, to) };
            if way.len() > 0 && (best.len() == 0 || way.len() < best.len()) { best = way; end = e; }
        }
        if best.len() > 0 { this.lay.had = l.way.len(); this.lay.way = best; this.lay.to = s; this.lay.to_end = end; }
        this.price_lay();
        return true;
    }
    if !this.free_to_build(q) { return true; }
    if l.from >= 0 && l.way.len() < 10 {
        // Near its station, it begins at whichever end is better, and otherwise it goes where the finger went
        let b = this.best_from(l.from, q);
        let on = if l.way.len() > 0 { this.longer(l.way, q) } else { [] };
        if b[1].len() > 0 && (on.len() == 0 || (b[0] != l.end && on.len() > b[1].len())) { this.lay.way = b[1]; this.lay.end = b[0]; } else if on.len() > 0 { this.lay.way = on; }
    } else { let on = this.longer(l.way, q); if on.len() > 0 { this.lay.way = on; } }
    this.price_lay();
    true
}
// A way that goes on to a square, or back to where it was next to it
fn longer(way, q) {
    let w = this.b.w;
    let at = way.index_of(q);
    if at >= 0 { way.truncate(at + 1); return way; }
    for i in 0..way.len() { let d = abs(way[i] - q); if d == w || (d == 1 && way[i] / w == q / w) { way.truncate(i + 1); way.push(q); return way; } }
    let last = way[way.len() - 1];
    let on = route(this.b.open, [last / w, last % w], [q / w, q % w]);
    if on.len() == 0 { return []; }
    for i in 1..on.len() { way = this.longer_by_one(way, on[i][0] * w + on[i][1]); }
    way
}
fn longer_by_one(way, q) { let at = way.index_of(q); if at >= 0 { way.truncate(at + 1); } else { way.push(q); } way }

// The steps between squares that a way needs and that aren't there yet
fn price_lay() {
    let cost = 0; let fresh = false;
    let way = this.lay.way;
    for i in 0..way.len() {
        let mask = 0;
        if i > 0 { mask |= way_to(way[i], way[i - 1]); } else if this.lay.from >= 0 { mask |= this.yard_side(this.lay.from, this.lay.end); }
        if i + 1 < way.len() { mask |= way_to(way[i], way[i + 1]); } else if this.lay.to >= 0 { mask |= this.yard_side(this.lay.to, this.lay.to_end); }
        let has = this.b.rail[way[i]];
        if has == 0 { cost += this.cost_of(way[i]); fresh = true; } else if (has & mask) != mask { fresh = true; }
    }
    this.lay.cost = cost; this.lay.fresh = fresh;
}
fn end_lay() {
    let l = this.lay;
    this.lay = ();
    if l == () || l.way.len() == 0 || l.fresh != true { return; }
    if l.cost > this.b.coins { this.say("That needs " + (l.cost - this.b.coins) + if l.cost - this.b.coins == 1 { " more coin" } else { " more coins" }); sound("no"); return; }
    for i in 0..l.way.len() {
        let q = l.way[i];
        let mask = 0;
        if i > 0 { mask |= way_to(q, l.way[i - 1]); } else if l.from >= 0 { mask |= this.yard_side(l.from, l.end); }
        if i + 1 < l.way.len() { mask |= way_to(q, l.way[i + 1]); } else if l.to >= 0 { mask |= this.yard_side(l.to, l.to_end); }
        if this.b.rail[q] == 0 {
            this.b.paid[q] = this.cost_of(q);
            if this.letter(q) == 't' && !this.b.cut.contains(q) { this.b.cut.push(q); this.b.bare += 1; }
        }
        this.b.rail[q] = this.b.rail[q] | mask;
    }
    this.b.coins -= l.cost; this.b.spent += l.cost;
    sound("lay");
    this.changed_track();
    if l.to >= 0 {
        let s = this.seen_at(this.b.st[l.to].c + 0.5, 0.2, this.b.st[l.to].r + 0.5);
        burst(s[0], s[1], "gold", 12);
        // What to do next, where nobody goes yet
        if !this.b.st[l.to].served && this.b.trains.len() == 0 { this.say("Now tap a station to start a train there"); }
    }
}
// The whole line a square is on, from one fork or yard to the next
fn line_of(q) { for l in this.b.lines { if l.tiles.contains(q) { return l; } } () }
fn take_up(q) {
    let l = this.line_of(q);
    if l == () { return; }
    for t in l.tiles { if this.b.busy[t] != 0 { this.say("A train is on it. Try again when it's past"); sound("no"); return; } }
    let back_coins = 0;
    for t in l.tiles {
        back_coins += this.b.paid[t]; this.b.paid[t] = 0;
        for s in sides_of(this.b.rail[t]) { let o = this.beside(t, s); if this.b.yard_at[o] == 0 && !l.tiles.contains(o) { let m = this.b.rail[o]; if (m & back(s)) != 0 { this.b.rail[o] = m - back(s); } } }
        this.b.rail[t] = 0;
    }
    this.b.coins += back_coins; this.b.spent -= back_coins;
    sound("take");
    this.say("You got all " + counted(back_coins, "coin") + " back");
    this.changed_track();
}

// Three plain squares in a row can become a passing place. Its middle is this square, or one beside it
fn pass_at(q) {
    for d in [0, -1, 1] {
        for v in [false, true] {
            let step = if v { this.b.w } else { 1 };
            let mid = q + d * step;
            let need = if v { 5 } else { 10 };
            let ok = true;
            for k in -1..2 { let t = mid + k * step; if t < 0 || t >= this.b.rail.len() || this.b.rail[t] != need || this.b.busy[t] != 0 { ok = false; } }
            if ok { return #{ mid: mid, v: v }; }
        }
    }
    ()
}
fn add_pass(q) {
    let at = this.pass_at(q);
    if at == () { this.say("It needs three straight squares in a row"); sound("no"); return; }
    if this.b.coins < 40 { this.say("A passing place costs 40 coins"); sound("no"); return; }
    let step = if at.v { this.b.w } else { 1 };
    this.b.yards.push(#{ k: "pass", r: at.mid / this.b.w, c: at.mid % this.b.w, v: at.v, two: true, held: [0, 0], ends: [true, true] });
    for k in -1..2 { this.b.rail[at.mid + k * step] = 0; this.b.yard_at[at.mid + k * step] = this.b.yards.len(); }
    // (Where it's end to end with another yard, that has to be remembered)
    for side in [-2, 2] { let o = at.mid + side * step; if this.b.yard_at[o] > 0 { this.b.marks["" + min(o, at.mid + side / 2 * step)] = true; } }
    this.b.coins -= 40; this.b.spent += 40;
    sound("lay");
    this.changed_track();
    this.sheet = ();
    this.say("Now two trains can pass here");
}
fn drop_pass(y) {
    let a = this.b.yards[y];
    for id in a.held { if id != 0 { this.lift_off(this.b.trains.index_of(|t| t.id == id)); } }
    // (A train on its way here has the track kept for it, so it was lifted too)
    let step = if a.v { this.b.w } else { 1 };
    let mid = a.r * this.b.w + a.c;
    for k in -1..2 { this.b.yard_at[mid + k * step] = 0; this.b.rail[mid + k * step] = if a.v { 5 } else { 10 }; }
    for side in [-2, 2] { this.b.marks.remove("" + min(mid + side * step, mid + side / 2 * step)); }
    let to = [];
    for i in 0..this.b.yards.len() { to.push(if i < y { i } else if i == y { -1 } else { i - 1 }); }
    this.renumber_trains(to);
    this.b.yards.remove(y);
    for q in 0..this.b.yard_at.len() { if this.b.yard_at[q] > y + 1 { this.b.yard_at[q] -= 1; } }
    this.b.coins += 40; this.b.spent -= 40;
    sound("take");
    this.changed_track();
    this.sheet = ();
}
fn second_track(i) {
    if this.b.yards[i].two { return; }
    if this.b.coins < 60 { this.say("A second platform costs 60 coins"); sound("no"); return; }
    this.b.coins -= 60; this.b.spent += 60;
    this.b.yards[i].two = true;
    // (The train standing here keeps its track)
    sound("lay");
    this.b.ver += 1;
    this.say(this.b.st[i].name + " has room for two trains now");
}

/* ---- Where trains go ---- */

// The first step from one yard toward another, as [end, which link], or ()
fn way(from, goal, avoid) {
    let key = from + ">" + goal + ">" + avoid;
    let known = this.b.ways[key];
    if known != () { return if known.len() == 0 { () } else { known }; }
    let n = this.b.yards.len();
    let far = []; far.pad(n, 99999);
    let first = []; first.pad(n, []);
    let done = []; done.pad(n, false);
    far[from] = 0;
    loop {
        let at = -1;
        for i in 0..n { if !done[i] && far[i] < 99999 && (at < 0 || far[i] < far[at]) { at = i; } }
        if at < 0 || at == goal { break; }
        done[at] = true;
        for end in 0..2 {
            let list = this.b.links[at][end];
            for k in 0..list.len() {
                let to = list[k].to;
                let d = far[at] + list[k].tiles.len() + 3 + if to == avoid { 60 } else { 0 } + if to < this.b.st.len() { 2 } else { 0 };
                if d < far[to] { far[to] = d; first[to] = if at == from { [end, k] } else { first[at] }; }
            }
        }
    }
    this.b.ways[key] = first[goal];
    if first[goal].len() == 0 { () } else { first[goal] }
}
fn can_reach(from, goal) { this.way(from, goal, -1) != () }

// Which stations a train calls at with somewhere to take its goos
fn serve() {
    for i in 0..this.b.st.len() {
        let on = false;
        for t in this.b.trains { if t.stops.contains(i) { if !is_town(this.b.st[i].k) { on = true; } else { for o in t.stops { if o != i && is_town(this.b.st[o].k) { on = true; } } } } }
        this.b.st[i].served = on;
    }
}

/* ---- Trains ---- */

fn train_price() { 100 }
fn wagon_price() { 30 }
fn speed_price(level) { [70, 140, 0][level] }
fn long_of(t) { 0.74 + t.wag.len() * 0.61 }
fn hold_of(t, sort) { let n = 0; for w in t.wag { if w == sort { n += 6; } } n }
fn train_at(id) { this.b.trains.index_of(|t| t.id == id) }

fn new_train(stops) {
    let id = this.b.ids;
    this.b.ids += 1;
    let towns = 0; let goods = false;
    for i in stops { if is_town(this.b.st[i].k) { towns += 1; } else { goods = true; } }
    let wag = [];
    if towns > 1 { wag.push("seat"); }
    if goods { wag.push("truck"); }
    if wag.len() == 0 { wag.push("seat"); }
    // The first color nobody has
    let look = 0;
    while look < 7 && this.b.trains.some(|t| t.look == look) { look += 1; }
    let cost = train_price() + wag.len() * wagon_price();
    if cost > this.b.coins && wag.len() == 2 { wag.remove(1); cost -= wagon_price(); }
    if cost > this.b.coins { this.say("This train costs " + counted(cost, "coin")); sound("no"); return; }
    this.b.coins -= cost;
    this.b.trains.push(#{ id: id, look: look, stops: stops, next: 0, wag: wag, fast: 0, paid: cost, load: [], st: "off", yard: -1, slot: 0, leg: (), far: 0.0, v: 0.0, rest: 0.0, face: 1, waited: 0.0, stuck: false, why: "", from: this.b.time });
    this.serve();
    sound("whistle");
    this.set_down(this.b.trains.len() - 1);
}
// Puts a train on the track at one of its stops that has room
fn set_down(i) {
    let t = this.b.trains[i];
    let missing = false;
    for k in 0..t.stops.len() {
        let j = (t.next + k) % t.stops.len();
        let y = t.stops[j];
        if !this.can_reach(y, t.stops[(j + 1) % t.stops.len()]) { missing = true; continue; }
        for slot in 0..if this.b.yards[y].two { 2 } else { 1 } {
            if this.b.yards[y].held[slot] != 0 { continue; }
            this.b.yards[y].held[slot] = t.id;
            t.yard = y; t.slot = slot; t.next = j; t.st = "stand"; t.rest = 1.6; t.why = ""; t.waited = 0.0; t.stuck = false; t.v = 0.0;
            t.face = if this.b.yards[y].ends[1] || !this.b.yards[y].ends[0] { 1 } else { 0 };
            t.leg = #{ from: -1, to: y, slot2: slot, end2: 1 - t.face, tiles: [], ver: this.b.ver, lead: true, still: true };
            t.far = 1.5;
            this.b.trains[i] = t;
            this.arrive(i);
            return true;
        }
    }
    this.b.trains[i].why = if missing { "way" } else { "room" }; this.b.trains[i].rest = 1.0;
    false
}
// Off the track, with everything it holds, until there's room again
fn lift_off(i) {
    let t = this.b.trains[i];
    for y in 0..this.b.yards.len() { for s in 0..2 { if this.b.yards[y].held[s] == t.id { this.b.yards[y].held[s] = 0; } } }
    for q in 0..this.b.busy.len() { if this.b.busy[q] == t.id { this.b.busy[q] = 0; } }
    if t.yard >= 0 && t.yard < this.b.yards.len() { let a = this.b.yards[t.yard]; let s = this.seen_at(a.c + 0.5, 0.3, a.r + 0.5); burst(s[0], s[1], "light", 14); }
    this.b.trains[i].st = "off"; this.b.trains[i].yard = -1; this.b.trains[i].leg = (); this.b.trains[i].ahead = (); this.b.trains[i].stuck = false; this.b.trains[i].why = "lifted"; this.b.trains[i].rest = 9.0; this.b.trains[i].v = 0.0;
    sound("take");
}
fn sell(i) {
    let t = this.b.trains[i];
    this.lift_off(i);
    this.b.coins += t.paid;
    this.b.trains.remove(i);
    if this.follow == t.id { this.follow = 0; }
    this.serve();
    this.say("You got all " + counted(t.paid, "coin") + " back");
}

fn slot_in(y, end) {
    let a = this.b.yards[y];
    if !a.two { return if a.held[0] == 0 && a.held[1] == 0 { 0 } else { -1 }; }
    // Trains keep to the right
    let right = if a.v { 1 - end } else { end };
    if a.held[right] == 0 { right } else if a.k == "st" && a.held[1 - right] == 0 { 1 - right } else { -1 }
}
// Keeps the track to the next yard for a train, when it's free. It gives the leg, or () and says why not
fn next_leg(i) {
    let t = this.b.trains[i];
    let goal = t.stops[t.next];
    let w = this.way(t.yard, goal, -1);
    if w == () { this.b.trains[i].why = "way"; return (); }
    if t.waited > 5.0 {
        // Another way round, if there's one
        let first = this.b.links[t.yard][w[0]][w[1]].to;
        let other = this.way(t.yard, goal, first);
        if other != () && this.b.links[t.yard][other[0]][other[1]].to != first && (t.waited * 2.0).to_int() % 2 == 0 { w = other; }
    }
    let l = this.b.links[t.yard][w[0]][w[1]];
    this.b.trains[i].block = l.to; this.b.trains[i].block_end = l.end;
    for q in l.tiles { if this.b.busy[q] != 0 { this.b.trains[i].why = "busy"; return (); } }
    let slot = this.slot_in(l.to, l.end);
    if slot < 0 { this.b.trains[i].why = "full"; return (); }
    for q in l.tiles { this.b.busy[q] = t.id; }
    this.b.yards[l.to].held[slot] = t.id;
    this.b.trains[i].why = "";
    #{ from: t.yard, slot1: t.slot, end1: w[0], to: l.to, slot2: slot, end2: l.end, tiles: l.tiles, ver: this.b.ver, lead: t.face == w[0], still: false, left: false }
}
fn depart(i, leg, over) {
    this.b.trains[i].leg = leg;
    this.b.trains[i].st = "run";
    this.b.trains[i].far = this.half(leg.from) + over;
    this.b.trains[i].waited = 0.0;
    this.b.trains[i].stuck = false;
}
fn half(y) { if y >= 0 && this.b.yards[y].two { 1.58 } else { 1.5 } }

fn move_train(i, seconds) {
    let st = this.b.trains[i].st;
    if st == "off" {
        this.b.trains[i].rest -= seconds;
        if this.b.trains[i].rest <= 0.0 { this.set_down(i); }
        return;
    }
    if st == "stand" {
        this.b.trains[i].rest -= seconds;
        if this.b.trains[i].rest > 0.0 { return; }
        this.b.trains[i].st = "wait"; this.b.trains[i].soon = 0.0;
        // (What came while it stood there gets on too)
        this.load_up(i);
        st = "wait";
    }
    if st == "wait" {
        this.b.trains[i].waited += seconds;
        this.b.trains[i].soon -= seconds;
        if this.b.trains[i].soon > 0.0 { return; }
        this.b.trains[i].soon = 0.3;
        let leg = this.next_leg(i);
        if leg != () { if this.b.trains[i].waited > 0.5 { this.load_up(i); } this.b.trains[i].v = 0.0; this.depart(i, leg, 0.0); }
        return;
    }
    let t = this.b.trains[i];
    let leg = t.leg;
    let name = this.lay_leg(leg);
    let end = track_long(name) - this.half(leg.to);
    let left = end - t.far;
    let stops = t.stops.contains(leg.to);
    // One that only passes through asks for the track ahead before it gets there
    if left < 1.5 && !stops && t.ahead == () {
        this.b.trains[i].yard = leg.to; this.b.trains[i].slot = leg.slot2; this.b.trains[i].face = if leg.lead { 1 - leg.end2 } else { leg.end2 };
        let on = this.next_leg(i);
        if on != () { this.b.trains[i].ahead = on; t.ahead = on; } else { t.ahead = (); }
    }
    let top = [1.9, 2.6, 3.3][t.fast];
    let want = if t.ahead != () { top } else { min(top, sqrt(max(left, 0.0) * 3.6) + 0.12) };
    let v = if t.v < want { min(t.v + seconds * 1.7, want) } else { want };
    let far = t.far + v * seconds;
    this.b.trains[i].v = v;
    this.b.trains[i].far = far;
    // The yard it came from is free once the last wagon is out
    if !leg.left && leg.from >= 0 && far > this.half(leg.from) + 1.6 + long_of(t) / 2.0 { this.free_slot(leg.from, t.id, leg); this.b.trains[i].leg.left = true; }
    if far >= end - 0.004 {
        for q in leg.tiles { if this.b.busy[q] == t.id { this.b.busy[q] = 0; } }
        if !leg.left && leg.from >= 0 { this.free_slot(leg.from, t.id, leg); }
        this.b.trains[i].yard = leg.to; this.b.trains[i].slot = leg.slot2;
        this.b.trains[i].face = if leg.lead { 1 - leg.end2 } else { leg.end2 };
        if t.ahead != () { this.b.trains[i].ahead = (); this.keep_track(t.ahead, t.id); this.depart(i, t.ahead, max(far - end, 0.0)); return; }
        this.b.trains[i].far = end;
        this.b.trains[i].leg.left = true;
        this.b.trains[i].v = 0.0;
        if stops { this.b.trains[i].st = "stand"; this.arrive(i); } else { this.b.trains[i].st = "wait"; this.b.trains[i].waited = 0.0; this.b.trains[i].soon = 0.0; }
    }
}
// (Where a line leaves and comes back to the same squares, freeing the old leg must not free the new one's)
fn keep_track(leg, id) { for q in leg.tiles { this.b.busy[q] = id; } }
fn free_slot(y, id, leg) { if y < this.b.yards.len() && this.b.yards[y].held[leg.slot1] == id && !(leg.to == y && leg.slot2 == leg.slot1) { this.b.yards[y].held[leg.slot1] = 0; } }

/* ---- Goos and goods ---- */

fn far_between(a, b) { let p = this.b.st[a]; let q = this.b.st[b]; abs(p.r - q.r) + abs(p.c - q.c) }

fn arrive(i) {
    let t = this.b.trains[i];
    let y = t.yard;
    let s = this.b.st[y];
    if t.stops[t.next] == y { this.b.trains[i].next = (t.next + 1) % t.stops.len(); }
    let pay = 0;
    let off = 0;
    let stay = [];
    let wants = sorts(s.k).wants;
    for one in t.load {
        if one.from == y || !wants.contains(one.g) { stay.push(one); continue; }
        off += 1;
        let far = this.far_between(one.from, y);
        if one.g == "goo" { let cross = one.cross == true; pay += (2.0 + far * 0.45) * if cross { 0.5 } else { 1.0 } * if this.boosted("fare") { 2.0 } else { 1.0 }; if cross { this.b.grumpy += 1.0; } else { this.b.happy += 1.0; } }
        else if is_made(one.g) { pay += 5.0 + far * 0.6; }
        else { pay += 1.0 + far * 0.25; this.b.st[y].store += 1; }
        this.b.count[one.g] = (this.b.count[one.g] ?? 0) + 1;
        let key = one.g + " " + y;
        this.b.count[key] = (this.b.count[key] ?? 0) + 1;
        if is_town(s.k) { this.b.st[y].fed += if one.g == "goo" { 1 } else { 2 }; }
    }
    this.b.trains[i].load = stay;
    if this.b.happy + this.b.grumpy > 80.0 { this.b.happy *= 0.85; this.b.grumpy *= 0.85; }
    if pay > 0.0 {
        let coins = pay.round().to_int();
        this.b.coins += coins; this.b.earned += coins; this.b.lately += coins;
        this.rise_from(y, "+" + coins);
        sound("coin");
    }
    let had = this.b.trains[i].load.len();
    this.load_up(i);
    this.b.trains[i].rest = 1.1 + (off + this.b.trains[i].load.len() - had) * 0.09;
    // A town grows with everything that comes
    if is_town(s.k) { let size = 1; for need in [14, 40, 90, 170] { if this.b.st[y].fed >= need { size += 1; } } if size > s.size { this.b.st[y].size = size; this.b.st[y].grew = this.b.time; sound("grow"); this.say(s.name + " is growing!"); } }
    this.check_goal();
}
fn load_up(i) {
    let t = this.b.trains[i];
    let y = t.yard;
    if y < 0 || y >= this.b.st.len() || !t.stops.contains(y) { return; }
    let s = this.b.st[y];
    let g = sorts(s.k).gives;
    // Only when it calls somewhere that wants it
    let on = false;
    for o in t.stops { if o != y && sorts(this.b.st[o].k).wants.contains(g) { on = true; } }
    if !on { return; }
    let sort = if g == "goo" { "seat" } else { "truck" };
    let room = hold_of(t, sort);
    for one in t.load { if (one.g == "goo") == (g == "goo") { room -= 1; } }
    if g == "goo" {
        while room > 0 && this.b.st[y].line.len() > 0 { let since = this.b.st[y].line.shift(); this.b.trains[i].load.push(#{ g: g, from: y, cross: this.b.time - since > 45.0 }); room -= 1; }
    } else {
        while room > 0 && this.b.st[y].have > 0 { this.b.st[y].have -= 1; this.b.trains[i].load.push(#{ g: g, from: y }); room -= 1; }
    }
}
fn make_things(i, seconds) {
    let s = this.b.st[i];
    let sort = sorts(s.k);
    this.b.st[i].make += seconds;
    if sort.gives == "goo" {
        // (Nobody waits where no train takes them anywhere)
        if s.served && s.make > 7.6 / (0.65 + s.size * 0.35) { this.b.st[i].make = 0.0; if s.line.len() < 8 + s.size * 2 { this.b.st[i].line.push(this.b.time); } }
        if s.line.len() > 0 && this.b.time - s.line[0] > 110.0 { this.b.st[i].line.shift(); this.b.grumpy += 1.0; }
    } else if sort.wants.len() == 0 {
        if s.make > 3.0 { this.b.st[i].make = 0.0; if s.have < if s.served { 18 } else { 6 } { this.b.st[i].have += 1; } }
    } else if s.make > 2.2 {
        this.b.st[i].make = 0.0;
        if s.store > 0 && s.have < 18 { this.b.st[i].store -= 1; this.b.st[i].have += 1; }
    }
}
fn cheer() { (this.b.happy + 4.0) / (this.b.happy + this.b.grumpy + 4.0) }
fn day() { (this.b.time / 80.0).to_int() + 1 }

/* ---- Goals ---- */

fn goal_now() { if this.b.goal < this.b.goals.len() { this.b.goals[this.b.goal] } else { () } }
fn goal_have(g) {
    switch g.k {
        "bring" => (this.b.count[if g.to == () { g.what } else { g.what + " " + g.to }] ?? 0) - (this.b.base ?? 0),
        "earn" => this.b.earned - (this.b.base ?? 0),
        "grow" => { let most = 0; for i in 0..this.b.st.len() { if g.to == () || g.to == i { most = max(most, if is_town(this.b.st[i].k) { this.b.st[i].size } else { 0 }); } } most }
        _ => 0
    }
}
fn goal_words(g) {
    switch g.k {
        "bring" => if g.what == "goo" { "Give " + counted(g.n, "goo") + " a ride" + if g.to == () { "" } else { " to " + this.b.all[g.to].name } } else { "Bring " + g.n + " " + many(g.what) + " to " + if g.to == () { "town" } else { this.b.all[g.to].name } },
        "earn" => "Earn " + counted(g.n, "coin"),
        "choose" => "Two goos have a wish. Choose one!",
        _ => "Help " + (if g.to == () { "a town" } else { this.b.all[g.to].name }) + " grow to size " + g.n
    }
}
fn check_goal() {
    let g = this.goal_now();
    if g == () || this.phase != "play" || this.goal_have(g) < g.n { return; }
    this.b.goal += 1;
    sound("goal");
    let pays = g.pay ?? 0;
    this.b.coins += pays;
    if g.gift != () { this.b.boost = #{ k: g.gift, till: this.b.time + 240.0 }; fireworks(["gold", "t0", "t1", "t3"], 0.5); }
    if this.b.free == true { this.b.asks += 1; this.ask(); }
    let g2 = this.goal_now();
    if g2 == () { this.phase = "win"; this.wait = 1.8; this.sheet = (); this.picks = (); this.lay = (); this.press = (); fireworks(["gold", "t0", "t1", "t3"], 0.5); return; }
    // (What was brought before doesn't count again, unless it's all one goal)
    this.b.base = 0;
    if g2.k != "grow" { this.b.base = if g2.more == true { 0 } else { this.goal_have(g2) }; }
    let new_ones = this.open_stations(false);
    if new_ones.len() > 0 {
        let s = this.b.st[new_ones[0]];
        this.near = false;
        this.look_at(s.c + 0.5, s.r * 1.0);
        this.say(if new_ones.len() > 1 { s.name + " and " + this.b.st[new_ones[1]].name + " are here now!" } else { s.name + " is here now!" });
    } else if g.gift != () { this.say(gift_words(g.gift) + " for 3 days, and +" + counted(pays, "coin") + "!"); }
    else { this.say(if pays > 0 { "Well done! +" + counted(pays, "coin") } else { "Well done!" }); }
    if g2.tale != () { this.tell(g2.tale); }
}
fn stars_now() { [true, this.b.days == 0 || this.day() <= this.b.days, this.cheer() >= 0.75] }
fn win() {
    let n = 0;
    for on in this.stars_now() { if on { n += 1; } }
    this.won_stars = n;
    while this.stars.len() < this.b.n { this.stars.push(0); }
    this.stars[this.b.n - 1] = max(this.stars[this.b.n - 1], n);
    this.reached = max(this.reached, this.b.n + 1);
    sound("win");
    this.phase = "won"; this.wait = 0.0;
    this.tell("win" + this.b.n);
}

/* ---- Jams ---- */

// Trains that wait for a track held by one that waits as well, and so on around
fn find_jams() {
    let stuck = [];
    for t in this.b.trains { if t.st == "wait" && (t.why == "way" || (t.why == "full" && t.block >= 0)) { stuck.push(t.id); } }
    let fewer = stuck.len() > 0;
    while fewer {
        fewer = false;
        for t in this.b.trains {
            if t.why == "way" || !stuck.contains(t.id) { continue; }
            // It isn't stuck when a track it could use is free, or held by a train that can still leave
            let free = false;
            for id in this.tracks_for(t) { if id == 0 || !stuck.contains(id) { free = true; } }
            if free { stuck.retain(|id| id != t.id); fewer = true; }
        }
    }
    // (One with no track to its next stop is only a jam when it's in another's way)
    let ways = [];
    for t in this.b.trains { if t.why == "way" { ways.push(t.id); } }
    if stuck.len() == ways.len() { stuck = []; } else { stuck.sort(|a, b| if ways.contains(a) == ways.contains(b) { 0 } else if ways.contains(a) { 1 } else { -1 }); }
    let was = this.b.jam.len();
    for i in 0..this.b.trains.len() { this.b.trains[i].stuck = stuck.contains(this.b.trains[i].id); }
    this.b.jam = stuck;
    if stuck.len() > 0 && was == 0 { sound("jam"); this.say("A jam! Tap the red sign to see why"); }
}
// Who has the tracks a waiting train could go to next
fn tracks_for(t) {
    let a = this.b.yards[t.block];
    if !a.two { return [a.held[0]]; }
    if a.k == "st" { a.held } else { [a.held[if a.v { 1 - t.block_end } else { t.block_end }]] }
}
fn jam_words() {
    let ids = this.b.jam;
    if ids.len() == 0 { return ""; }
    let t = this.b.trains[this.train_at(ids[0])];
    let there = this.yard_name(t.block);
    let here = this.yard_name(t.yard);
    if ids.len() > 1 && this.b.trains[this.train_at(ids[ids.len() - 1])].why == "way" { return "The train at " + here + " needs a track at " + there + ", but the one there has no track to its next stop"; }
    if ids.len() == 1 { return "The train at " + here + " needs a track that's in its own way"; }
    "The train at " + here + " needs a track at " + there + ", and the one there can't leave. A second platform or a train less fixes it"
}
fn yard_name(y) { if y < 0 || y >= this.b.yards.len() { "the line" } else if y < this.b.st.len() { this.b.st[y].name } else { "a passing place" } }
// A station in the jam that would be better with two tracks, or -1
fn jam_station() { for id in this.b.jam { let t = this.b.trains[this.train_at(id)]; for y in [t.block, t.yard] { if y >= 0 && y < this.b.st.len() && !this.b.yards[y].two { return y; } } } -1 }

/* ---- Time ---- */

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.press != () && fingers().len() == 0 { this.press = (); this.lay = (); }
    if this.talk_frame(seconds) { return true; }
    if this.says_for > 0.0 { this.says_for -= seconds; }
    this.move_view(seconds);
    if demo() && this.demo_to != () { let was = this.cz; this.look_at(this.cx, was + limit(this.demo_to - was, -seconds * 9.0, seconds * 9.0)); if abs(this.cz - was) < 0.001 { this.demo_to = (); } }
    if this.phase == "win" { this.wait -= seconds; if this.wait <= 0.0 { this.win(); } }
    if this.phase == "map" || this.phase == "won" { return true; }
    if this.b.free == true && this.away == () { this.come_back(); }
    // Time waits while you plan
    if this.sheet != () || this.picks != () || this.lay != () || this.away != () { return true; }
    let left = seconds * [0.0, 1.0, 3.0][this.fast];
    while left > 0.0001 { let part = min(left, 0.05); this.pass(part); left -= part; }
    true
}
fn pass(seconds) {
    // (The days only count from the first train)
    if this.b.trains.len() > 0 && this.phase == "play" { this.b.time += seconds; }
    let quick = if this.boosted("fast") { 1.5 } else { 1.0 };
    for i in 0..this.b.trains.len() { this.move_train(i, seconds * quick); }
    this.b.soon += seconds;
    if this.b.soon < 0.25 { return; }
    for i in 0..this.b.st.len() { this.make_things(i, this.b.soon); }
    if this.b.free == true { this.b.lately *= 1.0 - this.b.soon / 160.0; }
    this.b.soon = 0.0;
    this.find_jams();
    if this.b.jam.len() > 0 { this.b.jammed += 0.25; }
}
// The free railway earns a part of what it did lately while nobody plays, for a day at most
fn come_back() {
    let gone = this.time_away(86400);
    if gone < 60.0 || this.b.trains.len() == 0 { return; }
    let coins = (min(this.b.lately / 160.0, 12.0) * 0.12 * gone).to_int();
    if coins > 4 { this.away = #{ gone: gone, coins: coins }; }
}

/* ---- The free railway ---- */

fn open_free() {
    this.swap_world();
    if this.kept.free != () { this.b = this.kept.free; this.kept.free = (); this.last_seen = this.kept.free_seen ?? 0; this.phase = "play"; this.fresh_view(); this.b.ver += 1; this.zoom = this.far_zoom(); this.look_at((this.b.box[1] + this.b.box[3]) / 2.0, (this.b.box[0] + this.b.box[2]) / 2.0); return; }
    let kinds = ["town", "town", "farm", "bakery", "town", "mine", "works", "castle", "camp", "maker", "town", "field", "parlour", "town"];
    let map = ();
    for tries in 0..12 { if map == () { map = lay_land(22, 32, kinds, random(4), 4, 7, 12, [2, 0, 1, 1, 2, 3, 3, 4, 5, 5, 6, 7, 7, 8]); } }
    // (The first two stations are open together)
    for i in 0..map.stations.len() { map.stations[i].at = [0, 0, 1, 1, 2, 3, 3, 4, 5, 5, 6, 7, 7, 8][i]; }
    map.name = "Your Own Railway"; map.coins = 420; map.days = 0;
    map.goals = [#{ k: "bring", what: "goo", n: 10, pay: 80 }];
    this.open_world(map, 0);
    this.b.free = true;
    this.last_seen = clock();
    this.tell("free");
}
// Puts the railway being played away, to go on with later
fn swap_world() {
    if this.b == () { return; }
    this.b.ways = #{};
    if this.b.free == true { this.kept.free = this.b; this.kept.free_seen = this.last_seen; } else if this.phase == "play" { this.kept.level = this.b; }
}
// Another thing somebody asks for, a little more each time
fn ask() {
    let k = this.b.asks;
    // (With every station open, there's a choice)
    if k > 8 { this.b.goals.push(#{ k: "choose", n: 1, two: this.two_wishes() }); return; }
    let options = ["goo"];
    for s in this.b.all { if s.at > this.b.goal { continue; } let g = sorts(s.k).gives; if is_made(g) { options.push(g); } }
    let what = if k > 0 && k <= 8 && this.b.all.len() > 0 { let new_one = "goo"; for s in this.b.all { if s.at == this.b.goal { let g = sorts(s.k).gives; if is_made(g) { new_one = g; } } } new_one } else { options[random(options.len())] };
    let n = if what == "goo" { 12 + k * 4 } else { 6 + k * 2 };
    if k > 3 && k % 4 == 0 { this.b.goals.push(#{ k: "earn", n: 300 + k * 90, pay: 60 + k * 20 }); }
    else { this.b.goals.push(#{ k: "bring", what: what, n: min(n, 90), pay: 80 + k * 20 }); }
}

// Two wishes from two goos, for different things. A wish is a goal with `who`, what they say, and maybe a gift for everybody
fn two_wishes() {
    let k = this.b.asks; let all = shuffled(content("askers")); let two = [];
    for a in all {
        if two.len() == 2 { break; }
        if two.len() == 1 && (a.id == this.b.last_wish || two[0].what == (a.what ?? "")) { continue; }
        let g = #{ k: a.k, what: a.what ?? "", who: a.id, pay: 120 + min(k, 40) * 22 };
        if a.gift != () { g.gift = a.gift; g.pay = g.pay * 3 / 5; }
        if a.k == "earn" { g.n = 300 + min(k, 40) * 60; two.push(g); continue; }
        if a.what != () && !this.b.st.some(|s| sorts(s.k).gives == a.what) { continue; }
        let towns = [];
        for i in 0..this.b.st.len() { let s = this.b.st[i]; if is_town(s.k) && (a.k != "grow" || s.size < 5) { towns.push(i); } }
        if towns.len() == 0 { continue; }
        g.to = pick(towns);
        g.n = if a.k == "grow" { this.b.st[g.to].size + 1 } else if a.what == "goo" { min(14 + k, 50) } else { min(8 + k / 2, 30) };
        two.push(g);
    }
    // (There's always work that pays)
    while two.len() < 2 { two.push(#{ k: "bring", what: "goo", who: "fair", n: min(20 + k, 70), pay: 120 + min(k, 40) * 22 }); }
    two
}
fn asker(id) { for a in content("askers") { if a.id == id { return a; } } content("askers")[0] }
fn choose_wish(i) {
    let g = this.goal_now();
    if g == () || g.k != "choose" { return; }
    let g = g.two[i];
    this.b.goals[this.b.goal] = g; this.b.last_wish = g.who;
    this.b.base = 0;
    if g.k != "grow" { this.b.base = this.goal_have(g); }
    this.sheet = ();
    sound("whistle");
    if g.to != () { let s = this.b.st[g.to]; this.near = false; this.look_at(s.c + 0.5, s.r * 1.0); }
    this.say(this.asker(g.who).thanks);
}
// A gift that lasts three days: "fast" trains, or "fare", twice the fare from goos
fn boosted(k) { this.b.boost != () && this.b.boost.k == k && this.b.time < this.b.boost.till }
fn gift_words(k) { if k == "fast" { "Fast trains" } else { "Double fares" } }

/* ---- Maps the game makes ---- */

fn make(plan) {
    let n = limit(plan.stations.round().to_int(), 4, 8);
    let kinds = ["town", "town"];
    let pairs = [["farm", "bakery"], ["mine", "works"], ["camp", "maker"], ["field", "parlour"]];
    let first = pairs.index_of(|p| p[0] == plan.goods);
    kinds.push(pairs[first][0]); kinds.push(pairs[first][1]);
    if n > 4 { kinds.push(if n % 2 == 0 { "castle" } else { "town" }); }
    if n > 6 { let p = pairs[(first + 1) % 4]; kinds.push(p[0]); kinds.push(p[1]); } else if n > 5 { kinds.push("town"); }
    let at = [0, 0, 1, 1, 2, 3, 3, 3];
    let map = lay_land(12, plan.deep.round().to_int(), kinds, plan.number % 4, plan.rivers.round().to_int(), plan.hills.round().to_int(), plan.woods.round().to_int(), at);
    if map == () { return (); }
    let good = sorts(kinds[3]).gives;
    map.goals = [#{ k: "bring", what: "goo", n: 10 }, #{ k: "bring", what: good, n: 10 + (plan.hard * 8.0).to_int() }];
    // Then two goos have a wish, and the player chooses. What comes last differs from line to line
    let two = line_wishes(kinds, good, plan.hard); let grows = two.some(|g| g.k == "grow");
    map.goals.push(#{ k: "choose", n: 1, two: two });
    if kinds.len() > 6 { map.goals.push(#{ k: "bring", what: sorts(kinds[6]).gives, n: 12 + (plan.hard * 6.0).to_int() }); }
    else if kinds.len() > 4 {
        let last = random(if grows { 2 } else { 3 });
        map.goals.push(if last == 0 { #{ k: "earn", n: 300 + (plan.hard * 300.0).to_int() } } else if last == 1 { #{ k: "bring", what: good, to: random(2), n: 8 + (plan.hard * 5.0).to_int() } } else { #{ k: "grow", n: 3 } });
    }
    map.coins = 380;
    map.days = 6 + map.goals.len() * 2;
    map.name = "Line " + plan.number;
    map
}
// Two goos who ask for different things on a line the game makes, for its newest town when there is one
fn line_wishes(kinds, good, hard) {
    let two = []; let to = if kinds.len() > 4 && is_town(kinds[4]) { 4 } else { random(2) };
    for a in shuffled(content("askers")) {
        if two.len() == 2 { break; }
        let what = a.what ?? "";
        if (what != "" && what != "goo" && what != good) || two.some(|g| g.k == a.k && g.what == what) { continue; }
        let g = #{ k: a.k, what: what, who: a.id, pay: 90 };
        if a.gift != () { g.gift = a.gift; g.pay = 50; }
        if a.k == "earn" { g.n = 220 + (hard * 200.0).to_int(); }
        else { g.to = to; g.n = if a.k == "grow" { 2 } else if what == "goo" { 14 + (hard * 10.0).to_int() } else { 8 + (hard * 5.0).to_int() }; }
        two.push(g);
    }
    two
}
// A land with stations set apart, rivers around them, hills, and woods. Everywhere can be reached, since a bridge or a tunnel goes anywhere
fn lay_land(w, h, kinds, land, rivers, hills, woods, at) {
    let names = shuffled(content("names"));
    let rows = [];
    for r in 0..h { let line = []; line.pad(w, "."); rows.push(line); }
    let keep = [];
    for r in 0..h { let line = []; line.pad(w, 0); keep.push(line); }
    let stations = [];
    for i in 0..kinds.len() {
        let found = false;
        // (Later ones are further out, so the land opens up little by little)
        let mid = h / 2;
        for tries in 0..90 {
            let c = 2 + random(w - 4);
            let reach = min(5 + at[i] * 3 + tries / 12, h);
            let r = limit(mid - reach + random(reach * 2 + 1), 3, h - 2);
            if w > 14 { let side = min(6 + at[i] * 3 + tries / 12, w); c = limit(w / 2 - side + random(side * 2 + 1), 2, w - 3); }
            let ok = true;
            for s in stations { if abs(s.r - r) < 5 && abs(s.c - c) < 6 { ok = false; } }
            if !ok { continue; }
            stations.push(#{ k: kinds[i], name: if is_town(kinds[i]) { if kinds[i] == "castle" { "King's Keep" } else { names[i] } } else { place_name(kinds[i]) }, r: r, c: c, at: at[i] });
            for rr in max(r - 3, 0)..min(r + 2, h) { for cc in max(c - 2, 0)..min(c + 3, w) { keep[rr][cc] = 1; } }
            found = true;
            break;
        }
        if !found { return (); }
    }
    let had = 0;
    for tries in 0..rivers * 8 {
        if had >= rivers { break; }
        let grid = keep;
        for k in 0..w * h / 8 { grid[random(h)][random(w)] = 1; }
        let a = 1 + random(h - 2); let b = limit(a - 6 + random(13), 1, h - 2);
        let from = if had % 2 == 0 { [a, 0] } else { [0, random(w)] };
        let to = if had % 2 == 0 { [b, w - 1] } else { [h - 1, random(w)] };
        if keep[from[0]][from[1]] == 1 || keep[to[0]][to[1]] == 1 { continue; }
        let way = route(grid, from, to);
        if way.len() > 0 { had += 1; }
        for p in way {
            rows[p[0]][p[1]] = "~";
            // (Wider here and there)
            if random(3) == 0 && p[0] + 1 < h && keep[p[0] + 1][p[1]] == 0 { rows[p[0] + 1][p[1]] = "~"; }
        }
    }
    for i in 0..hills {
        let r = random(h); let c = random(w);
        for k in 0..4 + random(4) { if r >= 0 && c >= 0 && r < h && c < w && keep[r][c] == 0 && rows[r][c] == "." { rows[r][c] = "^"; } if random(2) == 0 { r += random(3) - 1; } else { c += random(3) - 1; } }
    }
    for i in 0..woods {
        let r = random(h); let c = random(w);
        for k in 0..5 { if r >= 0 && c >= 0 && r < h && c < w && keep[r][c] == 0 && rows[r][c] == "." { rows[r][c] = "t"; } r += random(3) - 1; c += random(3) - 1; }
    }
    #{ rows: as_text(rows), stations: stations, land: land }
}
fn place_name(kind) { switch kind { "farm" => "Berry Farm", "bakery" => "Bakery", "mine" => "Crystal Mine", "works" => "Lamp Works", "camp" => "Log Camp", "maker" => "Toy Maker", "field" => "Snow Field", _ => "Ice Parlor" } }

/* ---- The view ---- */

fn far_zoom() { 12.6 }
fn seen_at(x, y, z) { [0.5 + (x - this.cx) / this.zoom, 0.735 + ((z - this.cz) * 0.79 - y * 0.613) / this.zoom] }
fn place_at(x, y) { [this.cx + (x - 0.5) * this.zoom, this.cz + (y - 0.735) * this.zoom / 0.79] }
fn look_at(x, z) {
    let b = this.b.box;
    let half = this.zoom / 2.0 - 0.3;
    let high = 0.6 * this.zoom / 0.79;
    let left = b[1] + half; let right = b[3] + 1.0 - half;
    let top = b[0] + high - 0.4; // (A sheet covers the lower part, so there the land can go up further)
    let low = b[2] + 1.0 - high + 0.4 + if this.sheet != () { 0.3 * this.zoom / 0.79 } else { 0.0 };
    if this.sheet != () && low < top { top = low; }
    this.cx = if left > right { (left + right) / 2.0 } else { limit(x * 1.0, left, right) };
    this.cz = if top > low { (top + low) / 2.0 } else { limit(z * 1.0, top, low) };
}
fn move_view(seconds) {
    if this.phase == "map" { return; }
    let want = if this.near { 7.4 } else { this.far_zoom() };
    if abs(this.zoom - want) > 0.01 { this.zoom += (want - this.zoom) * min(seconds * 6.0, 1.0); this.look_at(this.cx, this.cz); }
    // What a sheet is about stays in sight above it, and the land goes back when it closes
    if this.sheet != () && this.press == () {
        let at = this.sheet_place();
        if at != () { let y = this.seen_at(at[0], 0.0, at[1])[1]; if y > 0.96 { this.look_at(this.cx, this.cz + min((y - 0.94) * this.zoom / 0.79, seconds * 14.0)); } }
        this.below = true;
    } else if this.below == true {
        let was = this.cz;
        this.look_at(this.cx, this.cz);
        let left = was - this.cz;
        if left > seconds * 14.0 { this.cz = was - seconds * 14.0; } else { this.below = false; }
    }
    let i = if this.follow > 0 { this.train_at(this.follow) } else { -1 };
    if i >= 0 && this.b.trains[i].leg != () && this.press == () {
        let p = track_at(this.lay_leg(this.b.trains[i].leg), this.b.trains[i].far);
        let part = min(seconds * 3.0, 1.0);
        this.look_at(this.cx + (p.x - this.cx) * part, this.cz + (p.z - this.cz) * part);
    }
    let dx = (if held("d") { 1.0 } else { 0.0 }) - (if held("a") { 1.0 } else { 0.0 });
    let dz = (if held("s") { 1.0 } else { 0.0 }) - (if held("w") { 1.0 } else { 0.0 });
    if dx != 0.0 || dz != 0.0 { this.follow = 0; this.look_at(this.cx + dx * seconds * 10.0, this.cz + dz * seconds * 10.0); }
    // Laying toward the edge of the view moves it along
    if this.lay != () && this.press != () && this.press.at != () {
        let x = this.press.at[0]; let y = this.press.at[1];
        let mx = if x < 0.07 { -1.0 } else if x > 0.93 { 1.0 } else { 0.0 };
        let mz = if y < 0.17 { -1.0 } else if y > 1.36 { 1.0 } else { 0.0 };
        if mx != 0.0 || mz != 0.0 { this.look_at(this.cx + mx * seconds * 5.0, this.cz + mz * seconds * 5.0); let at = this.place_at(x, y); this.lay_to(at[0], at[1]); }
    }
}
// Where the thing a sheet is about is
fn sheet_place() {
    let s = this.sheet;
    let y = switch s.k {
        "station" => s.i, "pass" => s.y,
        "train" => { let i = this.train_at(s.id); if i < 0 { -1 } else { this.b.trains[i].yard } },
        "jam" => if this.b.jam.len() > 0 { this.b.trains[this.train_at(this.b.jam[0])].yard } else { -1 },
        "track" => return [s.q % this.b.w + 0.5, s.q / this.b.w + 0.5],
        _ => -1
    };
    if y < 0 || y >= this.b.yards.len() { () } else { [this.b.yards[y].c + 0.5, this.b.yards[y].r + 0.5] }
}
fn say(words) { this.says = words; this.says_for = 3.4; }
fn rise_from(y, words) { let s = this.b.st[y]; let p = this.seen_at(s.c + 0.5, 1.4, s.r - 0.2); if p[0] > 0.0 && p[0] < 1.0 && p[1] > 0.1 && p[1] < 1.4 { rise(words, p[0], p[1], 0.055, "gold"); } }

/* ---- A demo ---- */

// A line where the first train has reached the first goal, and new stations wait for track
fn watch_start() {
    this.begin(1 + random(9000) / 7 % maps().len()); this.hush();
    this.demo_lay(0, 1); let l = this.lay; if l != () { this.price_lay(); this.end_lay(); }
    this.b.coins = max(this.b.coins, 60) + 200; this.second_track(0); this.second_track(1); this.new_train([0, 1]);
    for i in 0..1200 { this.pass(0.1); if this.b.goal > 0 { break; } }
    this.hush(); this.b.coins = max(this.b.coins, 300);
    this.says_for = 0.0; this.demo_do = []; this.demo_had = [[0, 1]]; this.demo_idle = 0; this.demo_since = 0;
}
// `demo_do` has what's still to be pressed: a spot's id, ["at", x, z] on the land, or ["lay", squares]
fn next_press() {
    if this.phase == "won" { if this.demo_since < 0 { return "next"; } this.demo_since = -1; return ["wait", 3.5]; }
    if this.phase != "play" || this.demo_to != () { return (); }
    if this.demo_do.len() == 0 {
        if this.sheet != () { return ["spot", "shut"]; }
        if this.demo_since > 90 { return "next"; }
        this.demo_since += 1; this.demo_plan();
        if this.demo_do.len() == 0 { return ["wait", 2.0]; }
        this.demo_idle = 0; if this.near { this.near = false; this.follow = 0; }
    }
    let one = this.demo_do[0];
    if one.type_of() == "string" {
        this.demo_do.remove(0);
        for s in this.spots() { if s.id == one { return #{ act: ["spot", one], aim: 0.6, rest: if one == "watch" { 8.0 } else if this.demo_do.len() == 0 { 1.6 } else { 0.5 } }; } }
        this.demo_do = []; if this.picks != () { return ["spot", "cancel"]; }
        return ();
    }
    let ends = if one[0] == "at" { [[one[1], one[2]]] } else { one[1] };
    let mid = (ends[0][1] + ends[ends.len() - 1][1]) / 2.0; let way = []; for p in ends { way.push(this.seen_at(p[0], 0.0, p[1])); }
    if way.some(|p| p[1] < 0.2 || p[1] > 1.2) && this.demo_tried != one { this.demo_tried = one; this.follow = 0; this.demo_to = mid + if one[0] == "at" { 1.5 } else { 0.6 }; return (); }
    this.demo_do.remove(0); this.demo_tried = ();
    if one[0] == "at" { return #{ act: ["press", way[0][0], way[0][1]], aim: 0.6 }; }
    let act = ["pull"]; for p in way { act += p; }
    #{ act: act, aim: 0.6, rest: 0.7 }
}
// What to do next: a jam, then stations without track, room to pass, trains for everything, longer ones, and faster ones
fn demo_plan() {
    let b = this.b; let coins = b.coins; let count = b.st.len();
    if b.jam.len() > 0 { this.demo_do = ["jam", if this.jam_station() >= 0 && coins >= 60 { "second" } else { "lift" }]; return; }
    for s in 1..count {
        let alone = true; for o in 0..s { if this.can_reach(s, o) { alone = false; break; } }
        if !alone { continue; }
        this.demo_lay(s, -1); let l = this.lay; this.lay = (); if l == () { return; }
        this.lay = l; this.price_lay(); let cost = this.lay.cost; this.lay = (); if cost > coins { return; }
        // From the middle of one station to the middle of the other, a part at a time, as a thumb would
        let all = [[b.st[s].c + 0.5, b.st[s].r + 0.5]]; for q in l.way { all.push([q % b.w + 0.5, q / b.w + 0.5]); } all.push([b.st[l.to].c + 0.5, b.st[l.to].r + 0.5]);
        let at = 0; while at + 1 < all.len() { let to = if all.len() - at < 14 { all.len() - 1 } else { at + 10 }; this.demo_do.push(["lay", all.extract(at, to - at + 1)]); at = to; }
        return;
    }
    for s in 0..count { if !b.yards[s].two { if coins >= 60 { this.demo_do = [["at", b.st[s].c + 0.5, b.st[s].r - 1.0], "second"]; } return; } }
    for want in this.demo_trains() {
        if this.demo_had.contains(want) { continue; }
        if coins >= 170 && b.trains.len() < 8 { this.demo_had.push(want); this.demo_do = ["trains", "add"]; for s in want { this.demo_do.push(["at", b.st[s].c + 0.5, b.st[s].r - 0.6]); } this.demo_do.push("done"); }
        return;
    }
    for i in 0..b.trains.len() {
        let t = b.trains[i]; let n = t.wag.len();
        if n < 3 && coins >= 90 { this.demo_do = ["trains", "t" + i, "w" + n]; if t.wag.contains("truck") && t.wag.filter(|w| w == "truck").len() < 2 && t.wag.contains("seat") { this.demo_do.push("w" + n); } return; }
        if t.fast < 2 && coins >= [130, 220][t.fast] { this.demo_do = ["trains", "t" + i, "speed"]; return; }
    }
    // Nothing to do: time goes faster, and then a ride along
    this.demo_idle += 1;
    if this.demo_idle == 1 && this.fast == 1 { this.demo_do = ["fast"]; } else if this.demo_idle == 4 && this.follow == 0 { this.demo_do = ["trains", "t" + random(b.trains.len()), "watch"]; }
}
// Which stops the trains should have: each made good goes from its source to a town
fn demo_trains() {
    let st = this.b.st; let g = this.goal_now(); let towns = []; for i in 0..st.len() { if is_town(st[i].k) { towns.push(i); } }
    let all = [[towns[0], towns[1]]];
    for i in 0..st.len() {
        for m in 0..st.len() {
            if is_town(st[i].k) || !sorts(st[m].k).wants.contains(sorts(st[i].k).gives) || is_town(st[m].k) { continue; }
            let to = if g != () && towns.contains(g.to) { g.to } else { let best = towns[0]; for q in towns { if this.far_between(m, q) < this.far_between(m, best) { best = q; } } best };
            all.push([i, m, to]);
        }
    }
    for k in 2..towns.len() { let best = towns[0]; for q in towns { if q != towns[k] && this.far_between(towns[k], q) < this.far_between(towns[k], best) { best = q; } } all.push([towns[k], best]); }
    all
}
// The cheapest new track from a station to `to`, or for -1 to any of those before it, as `lay` has it
fn demo_lay(s, to) {
    this.lay = (); let w = this.b.w; let many = w * this.b.h; let came = []; came.pad(many, -2); let least = []; least.pad(many, 9999); let line = []; line.pad(700, []);
    for e in 0..2 { let q = this.outside(s, e); if q >= 0 && this.free_to_build(q) { least[q] = 1; came[q] = -1 - e * 4; line[1].push(q); } }
    let goals = #{}; for o in if to >= 0 { [to] } else { let all = []; for o in 0..s { all.push(o); } all } { for e in 0..2 { let q = this.outside(o, e); if q >= 0 { goals["" + q] = [o, e]; } } }
    for far in 1..660 {
        for q in line[far] {
            if least[q] != far { continue; }
            let there = goals["" + q];
            if there != () {
                let way = [q]; while came[way[way.len() - 1]] >= 0 { way.push(came[way[way.len() - 1]]); } let end = if came[way[way.len() - 1]] == -1 { 0 } else { 1 }; way.reverse();
                this.lay = #{ from: s, end: end, way: way, to: there[0], to_end: there[1], had: 0, last: q, cost: 0 };
                return;
            }
            for d in [1, w, -1, -w] {
                let n = q + d; if n < 0 || n >= many || abs(n % w - q % w) > 1 || !this.free_to_build(n) { continue; }
                let on = far + 1 + if this.b.rail[n] == 0 { this.cost_of(n) } else { 0 };
                if on < least[n] { least[n] = on; came[n] = q; line[on].push(n); }
            }
        }
    }
}

/* ---- Pressing ---- */

fn sheet_top() { if this.sheet == () && this.picks == () { 1.36 } else if this.picks != () { 1.3 } else { 1.08 } }
fn on_press(x, y) {
    if this.phase != "play" || this.away != () || y > this.sheet_top() { return false; }
    this.press = #{ x: x, y: y, at: (), cx: this.cx, cz: this.cz, moved: false };
    true
}
fn on_move(x, y) {
    let p = this.press;
    if p == () || this.phase != "play" { return false; }
    if !p.moved {
        if distance(p.x, p.y, x, y) < 0.028 { return false; }
        this.press.moved = true; this.follow = 0; this.cur = ();
        let at = this.place_at(p.x, p.y);
        if this.picks == () { this.lay_from(at[0], at[1]); }
    }
    this.press.at = [x, y];
    if this.lay != () { let at = this.place_at(x, y); this.lay_to(at[0], at[1]); return true; }
    this.look_at(p.cx - (x - p.x) * this.zoom, p.cz - (y - p.y) * this.zoom / 0.79);
    true
}
fn on_release(x, y) {
    let p = this.press;
    this.press = ();
    if p == () || this.phase != "play" { return true; }
    if this.lay != () { this.end_lay(); return true; }
    if !p.moved { let at = this.place_at(x, y); this.cur = (); this.tap(at[0], at[1]); }
    true
}
fn station_near(x, z) { let r = z.floor().to_int(); let c = x.floor().to_int(); let s = this.town_of(r, c); if s < 0 { s = this.town_of(r - 1, c); } s }
fn tap(x, z) {
    if this.picks != () { let s = this.station_near(x, z); if s >= 0 { this.pick_stop(s); } return; }
    // The jam's sign, then a train, a station, and track
    let best = 0.75; let who = -1;
    for i in 0..this.b.trains.len() {
        let t = this.b.trains[i];
        if t.leg == () { continue; }
        let p = track_at(this.lay_leg(t.leg), t.far);
        let d = min(distance(p.x, p.z, x, z), if t.stuck { distance(p.x, p.z - 1.25, x, z) } else { 9.0 });
        if d < best { best = d; who = i; }
    }
    if who >= 0 { sound("tap"); if this.b.trains[who].stuck { this.sheet = #{ k: "jam" }; } else { this.sheet = #{ k: "train", id: this.b.trains[who].id }; } return; }
    let r = z.floor().to_int(); let c = x.floor().to_int();
    let q = if r >= 0 && c >= 0 && r < this.b.h && c < this.b.w { r * this.b.w + c } else { -1 };
    if q >= 0 && this.b.rail[q] != 0 { sound("tap"); this.sheet = #{ k: "track", q: q }; return; }
    if q >= 0 && this.b.yard_at[q] > this.b.st.len() { sound("tap"); this.sheet = #{ k: "pass", y: this.b.yard_at[q] - 1 }; return; }
    let s = this.station_near(x, z);
    if s >= 0 { sound("tap"); this.sheet = #{ k: "station", i: s }; return; }
    this.sheet = ();
}
fn pick_stop(s) {
    let at = this.picks.stops.index_of(s);
    if at >= 0 { this.picks.stops.remove(at); sound("tap"); return; }
    if this.picks.stops.len() > 0 && !this.can_reach(this.picks.stops[0], s) { this.say("No track goes to " + this.b.st[s].name + " yet"); sound("no"); return; }
    if this.picks.stops.len() >= 6 { this.say("Six stops is the most"); return; }
    this.picks.stops.push(s);
    sound("tap");
}
fn picks_done() {
    let p = this.picks;
    if p.stops.len() < 2 { this.say("Tap two stations, or more"); sound("no"); return; }
    this.picks = ();
    if p.id == 0 { this.new_train(p.stops); return; }
    let i = this.train_at(p.id);
    if i < 0 { return; }
    this.b.trains[i].stops = p.stops; this.b.trains[i].next = 0;
    // (What no stop wants any more stays behind)
    let keep = [];
    for one in this.b.trains[i].load { for s in p.stops { if s != one.from && sorts(this.b.st[s].k).wants.contains(one.g) { keep.push(one); break; } } }
    this.b.trains[i].load = keep;
    this.serve();
    sound("whistle");
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.phase != "play" || this.away != () { return false; }
    if key == "Escape" || key == "Backspace" { if this.lay != () { this.lay = (); } else if this.picks != () { this.picks = (); } else if this.sheet != () { this.sheet = (); } else { return false; } sound("tap"); return true; }
    if key == "f" { return this.on_spot("fast"); }
    if key == "t" { return this.on_spot("trains"); }
    if key == "z" { return this.on_spot("zoom"); }
    if key == "m" { return this.on_spot("map"); }
    if key == "Enter" || key == " " {
        if this.sheet != () { return false; }
        if this.cur == () { this.cur = [this.cx.floor() + 0.5, this.cz.floor() + 0.5]; return true; }
        let r = this.cur[1].floor().to_int(); let c = this.cur[0].floor().to_int();
        if this.lay != () { this.end_lay(); return true; }
        this.tap(this.cur[0], this.cur[1]);
        return true;
    }
    if key == "l" {
        // Track with the keyboard: L begins and ends it
        if this.lay != () { this.end_lay(); return true; }
        if this.cur == () || this.picks != () { return false; }
        this.sheet = ();
        if !this.lay_from(this.cur[0], this.cur[1]) { this.say("Track begins at a station, or at other track"); }
        return true;
    }
    let d = switch key { "ArrowLeft" => [-1, 0], "ArrowRight" => [1, 0], "ArrowUp" => [0, -1], "ArrowDown" => [0, 1], _ => () };
    if d == () || this.sheet != () { return false; }
    if this.cur == () { let s = this.b.st[0]; this.cur = [s.c + 0.5, s.r + 0.5]; }
    else { let b = this.b.box; this.cur = [limit(this.cur[0] + d[0], b[1] + 0.5, b[3] + 0.5), limit(this.cur[1] + d[1], b[0] + 0.5, b[2] + 0.5)]; }
    this.follow = 0;
    this.look_at(limit(this.cx, this.cur[0] - this.zoom * 0.36, this.cur[0] + this.zoom * 0.36), limit(this.cz, this.cur[1] - this.zoom * 0.55, this.cur[1] + this.zoom * 0.5));
    if this.lay != () { this.lay_to(this.cur[0], this.cur[1]); }
    true
}

/* ---- Spots ---- */

fn way_map() { #{ title: "The Goo Line", places: map_places(maps().len(), 0.2, 0.3, 0.6, 0.86), names: maps().map(|m| m.name), stars: this.stars, reached: this.reached, now: if this.b.free == true { 0 } else { this.b.n }, far: "More Lines", far_says: "Lines without end" } }
fn own_spot() { #{ id: "own", x: 0.14, y: 1.25, w: 0.72, h: 0.12, label: "Your own railway, which goes on without end" } }
fn win_buttons() { [["on", "Next"], ["again", "Again"], ["map", "Map"]] }

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.phase == "map" { let all = map_spots(this.way_map()); all.push(own_spot()); return all; }
    if this.phase == "won" { return card_spots(win_buttons()); }
    if this.phase == "win" { return []; }
    if this.away != () { return [#{ id: "take", x: 0.14, y: card_top() + 0.54, w: 0.72, h: 0.13, label: "Take " + counted(this.away.coins, "coin") }]; }
    let all = [];
    if this.picks != () { return [#{ id: "done", x: 0.52, y: 1.46, w: 0.44, h: 0.11, label: "Done" }, #{ id: "cancel", x: 0.04, y: 1.46, w: 0.44, h: 0.11, label: "Cancel" }]; }
    if this.sheet != () { return this.sheet_spots(); }
    let names = [["map", "Map of lines"], ["trains", "Trains"], ["zoom", if this.near { "See more of the land" } else { "Look closer" }], ["fast", ["Paused. Press to go on", "Normal speed. Press to go three times as fast", "Three times as fast. Press to pause"][this.fast]]];
    for i in 0..4 { all.push(#{ id: names[i][0], x: 0.03 + i * 0.24, y: 1.465, w: 0.22, h: 0.11, label: names[i][1] }); }
    all.push(#{ id: "goal", x: 0.03, y: 1.365, w: 0.94, h: 0.085, label: "Goals" });
    if this.b.jam.len() > 0 { all.push(#{ id: "jam", x: 0.68, y: 0.135, w: 0.29, h: 0.09, label: "A jam. See why" }); }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.phase == "map" {
        if id == "close" { sound("tap"); this.phase = this.map_from ?? "play"; return "keep"; }
        if id == "own" { sound("tap"); if this.b.free == true { this.phase = "play"; } else { this.phase = this.map_from ?? "play"; this.open_free(); } return "fresh"; }
        let n = map_choice(this.way_map(), id);
        if n == 0 { return false; }
        sound("tap");
        let from = this.map_from ?? "play";
        if this.b.free != true && this.b.n == n && from == "play" { this.phase = "play"; return "keep"; }
        this.phase = from;
        this.swap_world();
        // A line that was left halfway goes on
        if this.b.free == true && this.kept.level != () && this.kept.level.n == n { this.b = this.kept.level; this.kept.level = (); this.stage = n; this.b.ver += 1; this.phase = "play"; this.fresh_view(); this.zoom = this.far_zoom(); this.look_at(0, 0); }
        else { this.begin(n); }
        return "fresh";
    }
    if this.phase == "won" {
        sound("tap");
        if id == "on" { this.begin(this.b.n + 1); } else if id == "again" { this.begin(this.b.n); } else { this.map_from = "won"; this.phase = "map"; return "keep"; }
        return "fresh";
    }
    if id == "take" { let a = this.away; this.away = (); this.b.coins += a.coins; sound("coin"); fireworks(["gold"], 0.6); return "keep"; }
    if this.picks != () { if id == "done" { this.picks_done(); } else { this.picks = (); sound("tap"); } return "keep"; }
    if this.sheet != () { return this.sheet_spot(id); }
    sound("tap");
    switch id {
        "map" => { this.map_from = "play"; this.phase = "map"; this.press = (); this.lay = (); },
        "trains" => this.sheet = #{ k: "trains" },
        "zoom" => { this.near = !this.near; this.follow = 0; },
        "fast" => this.fast = (this.fast + 1) % 3,
        "goal" => this.sheet = #{ k: "goal" },
        "jam" => this.sheet = #{ k: "jam" },
        _ => return false
    }
    "keep"
}

// What a sheet has to press, as [id, words, price or (), whether it can be pressed, words for a screen reader]
fn offers() {
    let s = this.sheet;
    let coins = this.b.coins;
    switch s.k {
        "station" => { let all = [["new", "New train here", train_price() + 30, coins >= 130]]; if !this.b.yards[s.i].two { all.push(["second", "Second platform", 60, coins >= 60]); } all }
        "track" => [["pass", "Passing place", 40, coins >= 40 && this.pass_at(s.q) != ()], ["up", "Take up this line", (), true]],
        "pass" => [["drop", "Take it away", (), true]],
        "jam" => { let all = [["lift", "Lift a train off", (), this.b.jam.len() > 0]]; let y = this.jam_station(); if y >= 0 { all.push(["second", "2nd platform, " + this.b.st[y].name, 60, coins >= 60]); } all }
        "goal" => if (this.goal_now() ?? #{ k: "" }).k == "choose" { let two = this.goal_now().two; [["wish0", this.goal_words(two[0]), (), true], ["wish1", this.goal_words(two[1]), (), true]] } else if this.b.free == true { [] } else { [["restart", "Begin this line again", (), true]] },
        _ => []
    }
}
fn offer_box(i, n) { #{ x: if n == 1 { 0.04 } else { 0.04 + i * 0.47 }, y: 1.44, w: if n == 1 { 0.92 } else { 0.45 }, h: 0.125 } }
fn wish_box(i) { #{ x: 0.03, y: 1.2 + i * 0.195, w: 0.94, h: 0.185 } }
fn sheet_spots() {
    let s = this.sheet;
    let all = [];
    if s.k == "train" {
        let i = this.train_at(s.id);
        if i < 0 { this.sheet = (); return []; }
        let t = this.b.trains[i];
        for k in 0..3 { all.push(#{ id: "w" + k, x: 0.04 + k * 0.155, y: 1.235, w: 0.145, h: 0.13, label: if k >= t.wag.len() { if k == t.wag.len() { "Add a wagon for 30 coins" } else { "Room for a wagon" } } else if t.wag[k] == "seat" { "A carriage with seats. Press for a truck" } else { "A truck. Press to take it off" } }); }
        all.push(#{ id: "speed", x: 0.52, y: 1.235, w: 0.44, h: 0.13, label: if t.fast == 2 { "As fast as it gets" } else { "Faster, " + counted(speed_price(t.fast), "coin") } });
        all.push(#{ id: "stops", x: 0.04, y: 1.44, w: 0.29, h: 0.125, label: "Change its stops" });
        all.push(#{ id: "watch", x: 0.355, y: 1.44, w: 0.29, h: 0.125, label: "Ride along" });
        all.push(#{ id: "sell", x: 0.67, y: 1.44, w: 0.29, h: 0.125, label: "Give it back for all " + counted(t.paid, "coin") });
    } else if s.k == "trains" {
        let n = this.b.trains.len();
        for i in 0..min(n, 8) { all.push(#{ id: "t" + i, x: 0.04 + (i % 4) * 0.235, y: 1.2 + i / 4 * 0.18, w: 0.215, h: 0.165, label: "Train " + (i + 1) + ", " + this.train_says(i) }); }
        if n < 8 { all.push(#{ id: "add", x: 0.04 + (n % 4) * 0.235, y: 1.2 + n / 4 * 0.18, w: 0.215, h: 0.165, label: "New train" }); }
    } else {
        let list = this.offers();
        for i in 0..list.len() { let b = if list[i][0].starts_with("wish") { wish_box(i) } else { offer_box(i, list.len()) }; b.id = list[i][0]; b.label = list[i][1] + if list[i][2] == () { "" } else { ", " + counted(list[i][2], "coin") }; all.push(b); }
    }
    all.push(#{ id: "shut", x: 0.86, y: 1.095, w: 0.1, h: 0.09, label: "Close" });
    all
}
fn sheet_spot(id) {
    let s = this.sheet;
    if id == "shut" { sound("tap"); this.sheet = (); return "keep"; }
    if s.k == "train" {
        let i = this.train_at(s.id);
        if i < 0 { this.sheet = (); return "keep"; }
        let t = this.b.trains[i];
        if id.starts_with("w") && id != "watch" {
            let k = parse_int(id.sub_string(1));
            if k > t.wag.len() { return false; }
            if k == t.wag.len() {
                if this.b.coins < 30 { this.say("A wagon costs 30 coins"); sound("no"); return "keep"; }
                this.b.coins -= 30; this.b.trains[i].paid += 30;
                this.b.trains[i].wag.push(if t.wag.contains("truck") && !t.wag.contains("seat") { "truck" } else { "seat" });
            } else if t.wag[k] == "seat" { this.b.trains[i].wag[k] = "truck"; }
            else if t.wag.len() > 1 { this.b.trains[i].wag.remove(k); this.b.coins += 30; this.b.trains[i].paid -= 30; }
            else { this.b.trains[i].wag[k] = "seat"; }
            // (What no longer fits gets off)
            let seats = hold_of(this.b.trains[i], "seat"); let trucks = hold_of(this.b.trains[i], "truck");
            let keep = [];
            for one in t.load { if one.g == "goo" { if seats > 0 { seats -= 1; keep.push(one); } } else if trucks > 0 { trucks -= 1; keep.push(one); } }
            this.b.trains[i].load = keep;
            sound("lay");
            return "keep";
        }
        switch id {
            "speed" => {
                if t.fast >= 2 { return false; }
                let price = speed_price(t.fast);
                if this.b.coins < price { this.say("A faster engine costs " + counted(price, "coin")); sound("no"); return "keep"; }
                this.b.coins -= price; this.b.trains[i].paid += price; this.b.trains[i].fast += 1; sound("whistle");
            },
            "stops" => { sound("tap"); this.sheet = (); this.says_for = 0.0; this.picks = #{ id: t.id, stops: t.stops }; },
            "watch" => { sound("whistle"); this.sheet = (); this.follow = t.id; this.near = true; },
            "sell" => { this.sheet = (); this.sell(i); },
            _ => return false
        }
        return "keep";
    }
    if s.k == "trains" {
        sound("tap");
        if id == "add" { this.sheet = (); this.says_for = 0.0; this.picks = #{ id: 0, stops: [] }; return "keep"; }
        this.sheet = #{ k: "train", id: this.b.trains[parse_int(id.sub_string(1))].id };
        return "keep";
    }
    switch id {
        "wish0" => this.choose_wish(0),
        "wish1" => this.choose_wish(1),
        "new" => {
            if this.b.trains.len() >= 8 { this.say("Eight trains is the most a line can have"); sound("no"); return "keep"; }
            if this.b.coins < 130 { this.say("A train costs 130 coins"); sound("no"); return "keep"; }
            sound("tap"); this.sheet = (); this.says_for = 0.0; this.picks = #{ id: 0, stops: [s.i] };
        },
        "second" => { this.second_track(if s.k == "jam" { this.jam_station() } else { s.i }); this.sheet = (); },
        "pass" => this.add_pass(s.q),
        "up" => { this.sheet = (); this.take_up(s.q); },
        "drop" => this.drop_pass(s.y),
        "lift" => { this.sheet = (); let n = this.b.jam.len(); if n > 0 { this.lift_off(this.train_at(this.b.jam[n - 1])); this.b.jam = []; this.say("It comes back as soon as there's room"); } },
        "restart" => { sound("tap"); this.begin(this.b.n); return "fresh"; },
        _ => return false
    }
    "keep"
}
fn train_says(i) {
    let t = this.b.trains[i];
    if t.stuck { return "in a jam"; }
    switch t.st {
        "off" => if t.why == "way" { "no track between its stops" } else if t.why == "room" { "waiting for a free platform" } else { "off the track for a moment" },
        "run" => "on its way to " + this.b.st[t.stops[t.next]].name,
        "wait" => switch t.why { "way" => "no track to " + this.b.st[t.stops[t.next]].name + " yet", "busy" => "waiting for a train to pass", "full" => "waiting for room ahead", _ => "at " + this.yard_name(t.yard) },
        _ => "at " + this.yard_name(t.yard)
    }
}

fn finished() { false }
fn status() { "" }

/* ---- Ways a train follows ---- */

// Points along a yard's track, in at one end and out at the other
fn yard_way(r, c, v, two, slot, end) {
    let off = if two { if slot == 0 { 0.27 } else { -0.27 } } else { 0.0 };
    let dir = if end == 0 { 1.0 } else { -1.0 };
    [[-1.5, 0.0], [-1.1, off], [0.0, off], [1.1, off], [1.5, 0.0]].map(|p| if v { [c + 0.5 + p[1], r + 0.5 + p[0] * dir] } else { [c + 0.5 + p[0] * dir, r + 0.5 + p[1]] })
}
fn yard_line(y, slot, end) { let a = this.b.yards[y]; yard_way(a.r, a.c, a.v, a.two, slot, end) }
// The middle of a square's side
fn side_at(q, side) { let r = q / this.b.w; let c = q % this.b.w; switch side { 1 => [c + 0.5, r * 1.0], 4 => [c + 0.5, r + 1.0], 2 => [c + 1.0, r + 0.5], _ => [c * 1.0, r + 0.5] } }
// Points over some squares: in by one side of the first, and out by one side of the last. A staircase becomes a straight slant
fn over(tiles, into, out) {
    let ins = [into]; let outs = [];
    for i in 1..tiles.len() { let w = way_to(tiles[i - 1], tiles[i]); outs.push(w); ins.push(back(w)); }
    outs.push(out);
    let all = [this.side_at(tiles[0], into)];
    for i in 0..tiles.len() {
        if ins[i] != back(outs[i]) {
            let a = this.side_at(tiles[i], ins[i]); let b = this.side_at(tiles[i], outs[i]);
            let slant = 0.0;
            if i > 0 && ins[i - 1] == back(outs[i]) && outs[i - 1] != back(ins[i - 1]) { slant += 0.5; }
            if i + 1 < tiles.len() && outs[i + 1] == back(ins[i]) && outs[i + 1] != back(ins[i + 1]) { slant += 0.5; }
            let q = tiles[i];
            let mx = q % this.b.w + 0.5; let mz = q / this.b.w + 0.5;
            let bow = 0.414 * (1.0 - slant);
            all.push([(a[0] + b[0]) / 2.0 + (mx - (a[0] + b[0]) / 2.0) * bow, (a[1] + b[1]) / 2.0 + (mz - (a[1] + b[1]) / 2.0) * bow]);
        }
        all.push(this.side_at(tiles[i], outs[i]));
    }
    all
}
// The whole way of a leg as a track, from the far end of one yard to the far end of the next. It gives the track's name
fn lay_leg(leg) {
    let name = if leg.still { "Y" + this.b.n + "." + leg.to + "." + leg.slot2 + "." + leg.end2 + "." + this.b.yards[leg.to].two } else { "L" + this.b.n + "." + leg.from + "." + leg.slot1 + "." + leg.end1 + "." + leg.to + "." + leg.slot2 + "." + leg.end2 + "." + leg.ver + "." + this.b.ver };
    if track(name) {
        let points = [];
        if !leg.still {
            if leg.from >= 0 { points = this.yard_line(leg.from, leg.slot1, 1 - leg.end1); } else if leg.gone != () { points = yard_way(leg.gone[0], leg.gone[1], leg.gone[2], false, 0, 1 - leg.end1); }
            if leg.tiles.len() > 0 {
                let last = leg.tiles.len() - 1;
                let into = if leg.from >= 0 { this.yard_side(leg.from, leg.end1) } else if leg.gone != () { if leg.gone[2] { if leg.end1 == 0 { 4 } else { 1 } } else if leg.end1 == 0 { 2 } else { 8 } } else { 8 };
                points += this.over(leg.tiles, into, this.yard_side(leg.to, leg.end2));
            }
        }
        points += this.yard_line(leg.to, leg.slot2, leg.end2);
        for p in points { track_point(p[0], 0.12, p[1]); }
        end_track();
    }
    name
}

/* ---- Drawing: the land ---- */

fn draw() {
    if this.phase == "map" { this.draw_lines(); return; }
    let l = this.land();
    let z = this.cz + 0.065 * this.zoom / 0.79;
    camera_flat(this.cx, 14, z + 10.864, this.cx, 0, z, this.zoom);
    sky(l.mist, l.mist);
    // What can be seen now, in squares. A wide screen shows twice as much across, as long as there's not too much track to draw
    let across = this.zoom * (if this.b.lines.len() < 120 { 1.0 } else { 0.5 }) + 1.5;
    let view = [this.cx - across, this.cz - this.zoom * 0.95 - 1.0, this.cx + across, this.cz + this.zoom * 1.1 + 2.0];
    this.draw_land(l, view);
    this.draw_rails(l, view);
    for i in 0..this.b.st.len() { let s = this.b.st[i]; if s.c > view[0] - 2.0 && s.c < view[2] + 2.0 && s.r > view[1] && s.r < view[3] + 2.0 { this.draw_station(i, s, l); } }
    for i in 0..this.b.trains.len() { this.draw_train(i, view); }
    veil(this.b.fog, 1, l.mist);
    let dark = this.dark_now();
    if dark > 0.01 { this.draw_night(dark, view); }
    if this.phase == "play" { this.draw_marks(); }
    this.draw_labels(view);
    this.draw_hud();
    if !this.talking() && this.phase == "won" {
        let on = this.stars_now();
        draw_card(#{ title: this.b.name + " runs!", good: true, stars: this.won_stars, goo: "hero", wears: ["top_hat"], says: if this.won_stars == 3 { "On time, with happy goos" } else if !on[2] { "Happier goos earn another star" } else { "Done by day " + this.b.days + " earns another star" } }, win_buttons());
    }
    if this.away != () {
        draw_card(#{ title: "Welcome back!", good: true, goo: "fern", wears: ["top_hat"], says: "Your trains earned " + counted(this.away.coins, "coin") }, [["take", "Take " + this.away.coins]]);
    }
    this.draw_talk();
}

// How dark it is, from 0 to 1. A day is 80 seconds
fn dark_now() { let t = (this.b.time % 80.0) / 80.0; if t < 0.62 { 0.0 } else if t < 0.74 { (t - 0.62) / 0.12 } else if t < 0.92 { 1.0 } else { (1.0 - t) / 0.08 } }

fn draw_land(l, view) {
    let w = this.b.w; let h = this.b.h;
    solid_block(#{ x: w / 2.0, y: -0.5, z: h / 2.0, w: w + 8, h: 1, d: h + 8, color: l.grass, look: l.ground });
    let deep = if h > 24 { 8 } else { 6 };
    for a in 0..(h + deep - 1) / deep { for b in 0..(w + 7) / 8 {
        if a * deep > view[3] || (a + 1) * deep < view[1] || b * 8 > view[2] || (b + 1) * 8 < view[0] { continue; }
        let name = "land" + this.b.n + "." + this.b.w + "." + a + "." + b;
        if model(name, this.b.bare + this.b.st.len() * 1000 + this.b.asks * 100000) { this.make_land(l, a * deep, b * 8, min((a + 1) * deep, h), min((b + 1) * 8, w)); end_model(); }
        solid_model(name, #{ x: 0, y: 0, z: 0 });
    } }
}
fn at_is(r, c, ch) { r < 0 || c < 0 || r >= this.b.h || c >= this.b.w || this.b.rows[r][c] == ch }
fn make_land(l, r0, c0, r1, c1) {
    for r in r0..r1 {
        let c = c0;
        while c < c1 {
            let ch = this.b.rows[r][c];
            let q = r * this.b.w + c;
            let x = c + 0.5; let z = r + 0.5;
            if ch == '~' {
                // Rounded shores: a disc of bank and one of water for each square, and bars between those side by side
                solid_can(#{ x: x, y: 0.0, z: z, w: 1.5, h: 0.05, round: 0.02, color: l.bank, look: "rock" });
                solid_can(#{ x: x, y: 0.0, z: z, w: 1.26, h: 0.08, color: l.water, look: "water" });
                let side = this.b.w > c + 1 && this.b.rows[r][c + 1] == '~'; let down = this.b.h > r + 1 && this.b.rows[r + 1][c] == '~';
                if side { solid_block(#{ x: x + 0.5, y: 0.0, z: z, w: 1.0, h: 0.05, d: 1.4, color: l.bank, look: "rock" }); solid_block(#{ x: x + 0.5, y: 0.0, z: z, w: 1.0, h: 0.08, d: 1.18, color: l.water, look: "water" }); }
                if down { solid_block(#{ x: x, y: 0.0, z: z + 0.5, w: 1.4, h: 0.05, d: 1.0, color: l.bank, look: "rock" }); solid_block(#{ x: x, y: 0.0, z: z + 0.5, w: 1.18, h: 0.08, d: 1.0, color: l.water, look: "water" }); }
                if side && down && this.b.rows[r + 1][c + 1] == '~' { solid_block(#{ x: x + 0.5, y: 0.0, z: z + 0.5, w: 1.0, h: 0.08, d: 1.0, color: l.water, look: "water" }); }
                let j = luck(q);
                if j > 0.45 && !this.at_is(r + 1, c, '~') { solid_ball(#{ x: x + j * 0.6 - 0.4, y: 0.02, z: z + 0.66, w: 0.32, h: 0.26, d: 0.26, color: l.bank, look: "rock" }); solid_ball(#{ x: x + j * 0.6 - 0.14, y: 0.02, z: z + 0.7, w: 0.2, h: 0.16, color: l.bank, look: "rock" }); }
                if j < 0.3 && this.b.land != 2 { solid_can(#{ x: x + j, y: 0.05, z: z - 0.2, w: 0.3, h: 0.02, color: l.leaves2 }); solid_ball(#{ x: x + j, y: 0.08, z: z - 0.2, w: 0.11, h: 0.1, color: l.bloom }); }
                c += 1;
                continue;
            }
            if ch == '^' {
                // Higher in the middle of a hill than at its edges
                let high = 0.9 + luck(q) * 0.2;
                for d in [[-1, 0], [1, 0], [0, -1], [0, 1]] { if this.at_is(r + d[0], c + d[1], '^') { high += 0.14; } }
                solid_ball(#{ x: x + luck(q * 3 + 1) * 0.16 - 0.08, y: 0.0, z: z + luck(q * 5 + 2) * 0.16 - 0.08, w: 1.62 + luck(q + 9) * 0.34, h: high * 2.0, d: 1.6 + luck(q + 4) * 0.24, turn: luck(q + 2) * 90.0, color: l.hill, look: l.ground });
                if luck(q + 7) > 0.5 { solid_ball(#{ x: x - 0.3 + luck(q) * 0.5, y: 0.16, z: z + 0.62, w: 0.62, h: 0.52, d: 0.4, turn: luck(q) * 60.0, color: l.rock, look: "rock" }); }
                if luck(q + 5) > 0.55 { solid_tree(#{ x: x + luck(q) * 0.3 - 0.15, y: high - 0.05, z: z, w: 0.6, h: 0.85, color: l.leaves, trunk: "trunk", seed: q, kind: l.tree ?? "leafy" }); }
            } else if ch == 't' && !this.b.cut.contains(q) {
                let j = luck(q);
                // (Away from the water's edge)
                if this.at_is(r - 1, c, '~') { z += 0.22; } else if this.at_is(r + 1, c, '~') { z -= 0.2; }
                solid_tree(#{ x: x - 0.2 + j * 0.3, y: 0.0, z: z - 0.1, w: 0.86 + j * 0.2, h: 1.15 + j * 0.4, color: if j > 0.5 { l.leaves } else { l.leaves2 }, trunk: "trunk", seed: q, kind: l.tree ?? "leafy" });
                if luck(q + 3) > 0.5 { solid_tree(#{ x: x + 0.28, y: 0.0, z: z + 0.27, w: 0.5, h: 0.68, color: l.leaves2, trunk: "trunk", seed: q + 999, kind: l.tree ?? "leafy" }); }
            } else if ch == '.' && luck(q + 11) > 0.8 && this.town_of(r, c) < 0 {
                // Little things in the grass
                let j = luck(q + 1);
                for k in 0..3 { let a = luck(q + k * 7) - 0.5; let b = luck(q + k * 5 + 2) - 0.5; if this.b.land == 3 { solid_can(#{ x: x + a * 0.8, y: 0.07, z: z + b * 0.8, w: 0.05, h: 0.16, color: "#fff4e2" }); solid_ball(#{ x: x + a * 0.8, y: 0.17, z: z + b * 0.8, w: 0.17, h: 0.12, color: l.bloom, look: "glow" }); } else { solid_ball(#{ x: x + a * 0.8, y: 0.05, z: z + b * 0.8, w: 0.12, h: 0.09, color: if j > 0.5 { l.bloom } else { "#ffffff" } }); } }
            }
            c += 1;
        }
    }
    // A fenced lot where a station will be
    for s in this.b.all {
        if s.at <= this.b.goal || s.r < r0 || s.r >= r1 || s.c < c0 || s.c >= c1 { continue; }
        for d in 0..4 { for e in 0..2 {
            solid_can(#{ x: s.c - 1.0 + d, y: 0.16, z: s.r - 1.9 + e * 2.8, w: 0.1, h: 0.36, color: "#ffffff" }); solid_ball(#{ x: s.c - 1.0 + d, y: 0.36, z: s.r - 1.9 + e * 2.8, size: 0.14, color: "stop" });
            if d < 3 { solid_can(#{ x: s.c - 0.5 + d, y: 0.27, z: s.r - 1.9 + e * 2.8, w: 0.04, h: 1.0, roll: 90, color: "gold" }); solid_can(#{ x: s.c - 1.0 + e * 3.0, y: 0.27, z: s.r - 1.44 + d * 0.93, w: 0.04, h: 0.94, tilt: 90, color: "gold" }); }
        } }
        solid_can(#{ x: s.c + 0.5, y: 0.3, z: s.r - 0.6, w: 0.08, h: 0.6, color: "#ffffff" }); solid_block(#{ x: s.c + 0.5, y: 0.72, z: s.r - 0.57, w: 0.86, h: 0.42, d: 0.07, round: 0.05, color: "gold" }); solid_star(#{ x: s.c + 0.5, y: 0.72, z: s.r - 0.52, w: 0.3, h: 0.3, d: 0.06, color: "#ffffff" });
    }
}

/* ---- Drawing: the track ---- */

// Rails on sleepers over a bed of stones, through some points
fn rails(name, points, l, crowded) {
    if points.len() < 2 { return; }
    if track(name) { for p in points { track_point(p[0], 0.12, p[1]); } end_track(); }
    solid_track(name, #{ wide: 0.26, rail: 0.05, color: l.rail, ties: [0.25, 0.5, 0.0, 0.0][crowded], tie: l.tie });
    if track(name + "b") { for p in points { track_point(p[0], 0.075, p[1]); } end_track(); }
    solid_track(name + "b", #{ wide: 0.6, rail: 0.0, color: l.bed, floor: l.bed, look: "rock" });
}
fn draw_rails(l, view) {
    let n = this.b.n + "." + this.b.w;
    for i in 0..this.b.lines.len() {
        let line = this.b.lines[i];
        let a = line.tiles[0]; let b = line.tiles[line.tiles.len() - 1]; let far = line.tiles.len();
        // (No part of a line is further from its first square than it's long)
        if (a / this.b.w > view[3] + far || a / this.b.w < view[1] - far) && (b / this.b.w > view[3] || b / this.b.w < view[1]) { continue; }
        let side = a % this.b.w;
        if side > view[2] + far || side < view[0] - far { continue; }
        let name = "line" + i;
        if model(name, this.b.ver * 100 + this.b.n % 100) { this.make_line(line, "r" + n + "." + this.b.ver + "." + i, l); end_model(); }
        solid_model(name, #{ x: 0, y: 0, z: 0 });
    }
    for y in 0..this.b.yards.len() {
        let a = this.b.yards[y];
        if a.r < view[1] - 2.0 || a.r > view[3] + 2.0 || a.c < view[0] - 2.0 || a.c > view[2] + 2.0 { continue; }
        let name = "yard" + this.b.land + (if a.v { "v" } else { "h" }) + if a.two { 2 } else { 1 };
        if model(name) { for s in 0..if a.two { 2 } else { 1 } { rails(name + "." + s, yard_way(0, 0, a.v, a.two, s, 0), l, 0); } end_model(); }
        solid_model(name, #{ x: a.c, y: 0, z: a.r });
        // Signals: an arm that's up when a train may go that way, and a lamp
        for end in 0..2 {
            if !a.ends[end] { continue; }
            let d = if end == 0 { -1.42 } else { 1.42 };
            let q = this.outside(y, end);
            let free = this.b.yard_at[q] > 0 || this.b.busy[q] == 0;
            solid_model(if this.signal(free) { "sig1" } else { "sig0" }, if a.v { #{ x: a.c + 0.96, y: 0, z: a.r + 0.5 + d } } else { #{ x: a.c + 0.5 + d, y: 0, z: a.r + 0.98 } });
        }
    }
}
fn signal(free) {
    let name = if free { "sig1" } else { "sig0" };
    if model(name) {
        solid_can(#{ x: 0, y: 0.03, z: 0, w: 0.2, h: 0.08, color: "steel" });
        solid_can(#{ x: 0, y: 0.35, z: 0, w: 0.06, h: 0.7, color: "#ffffff" });
        solid_block(#{ x: 0.12, y: if free { 0.72 } else { 0.64 }, z: 0.03, w: 0.3, h: 0.09, d: 0.04, roll: if free { 40.0 } else { 0.0 }, color: if free { "go" } else { "stop" } });
        solid_ball(#{ x: 0, y: 0.72, z: 0.02, size: 0.17, color: if free { "go" } else { "stop" }, look: "glow" });
        end_model();
    }
    free
}
fn make_line(line, name, l) {
    let crowded = this.b.crowded ?? 0;
    if line.fork != () {
        // A fork joins each of its ways to each other one
        let q = line.tiles[0];
        let n = line.fork.len();
        if n == 1 {
            let a = this.side_at(q, line.fork[0]);
            let mid = [q % this.b.w + 0.5, q / this.b.w + 0.5];
            rails(name, [a, mid], l, crowded);
            let up = line.fork[0] == 1 || line.fork[0] == 4;
            solid_block(#{ x: mid[0], y: 0.18, z: mid[1], w: if up { 0.44 } else { 0.1 }, h: 0.16, d: if up { 0.1 } else { 0.44 }, color: "stop" });
        }
        if crowded == 3 && n > 1 {
            let x = q % this.b.w + 0.5; let z = q / this.b.w + 0.5;
            solid_block(#{ x: x, y: 0.02, z: z, w: 1.0, h: 0.08, d: 1.0, color: l.bed, look: "rock" });
            for d in 0..2 { solid_block(#{ x: x, y: 0.09, z: z, w: 1.0, h: 0.06, d: 0.07, turn: d * 90, color: l.rail }); }
        } else { for i in 0..n { for j in i + 1..n { rails(name + "." + i + j, this.over([q], line.fork[i], line.fork[j]), l, crowded); } } }
    } else { rails(name, this.over(line.tiles, line.into, line.out), l, crowded); }
    for q in line.tiles {
        let ch = this.letter(q);
        let x = q % this.b.w + 0.5; let z = q / this.b.w + 0.5;
        let mask = this.b.rail[q];
        if ch == '~' {
            solid_block(#{ x: x, y: -0.03, z: z, w: if (mask & 10) != 0 { 1.0 } else { 0.72 }, h: 0.12, d: if (mask & 5) != 0 { 1.0 } else { 0.72 }, round: 0.02, color: l.stone, look: "stone" });
            for s in [1, 2, 4, 8] {
                if (mask & s) != 0 { continue; }
                // A low wall on each side that no track goes to
                let flat = s == 1 || s == 4;
                let d = if s == 1 || s == 8 { -0.4 } else { 0.4 };
                solid_block(#{ x: if flat { x } else { x + d }, y: 0.14, z: if flat { z + d } else { z }, w: if flat { 1.0 } else { 0.12 }, h: 0.24, d: if flat { 0.12 } else { 1.0 }, round: 0.03, color: l.stone, look: "stone" });
            }
        }
        if ch == '^' {
            for s in sides_of(mask) {
                let o = this.beside(q, s);
                if this.letter(o) == '^' { continue; }
                let flat = s == 1 || s == 4;
                let d = if s == 1 || s == 8 { -0.68 } else { 0.68 };
                let px = if flat { x } else { x + d }; let pz = if flat { z + d } else { z };
                solid_block(#{ x: px, y: 0.36, z: pz, w: if flat { 0.52 } else { 0.1 }, h: 0.62, d: if flat { 0.1 } else { 0.52 }, color: "#1a1428" });
                for e in [-0.33, 0.33] { solid_block(#{ x: if flat { px + e } else { px }, y: 0.38, z: if flat { pz } else { pz + e }, w: 0.17, h: 0.78, d: 0.17, round: 0.03, color: l.stone, look: "stone" }); }
                solid_block(#{ x: px, y: 0.79, z: pz, w: if flat { 0.92 } else { 0.22 }, h: 0.18, d: if flat { 0.22 } else { 0.92 }, round: 0.05, color: l.stone, look: "stone" });
            }
        }
    }
}

/* ---- Drawing: stations ---- */

// A round goo house with a glowing window
fn house(x, z, w, h, wall, roof) {
    solid_can(#{ x: x, y: h / 2.0, z: z, w: w, h: h, top: 0.92, round: 0.05, color: wall });
    if (w * 100.0).round().to_int() % 4 == 2 { solid_ball(#{ x: x, y: h, z: z, w: w * 1.3, h: w * 0.95, d: w * 1.3, color: roof }); solid_can(#{ x: x + w * 0.3, y: h + w * 0.42, z: z - 0.05, w: w * 0.2, h: w * 0.4, color: wall }); }
    else { solid_can(#{ x: x, y: h + w * 0.42, z: z, w: w * 1.36, h: w * 0.95, top: 0.06, round: 0.03, color: roof }); }
    solid_block(#{ x: x, y: h * 0.45, z: z + w * 0.48, w: w * 0.3, h: h * 0.42, d: 0.05, round: 0.02, color: "window", look: "glow" });
}
fn block_house(x, z, w, h, d, wall, roof) {
    solid_block(#{ x: x, y: h / 2.0, z: z, w: w, h: h, d: d, round: 0.05, color: wall });
    for s in [-1.0, 1.0] { solid_block(#{ x: x, y: h + d * 0.2, z: z + s * d * 0.27, w: w + 0.12, h: 0.08, d: d * 0.68, tilt: s * 38.0, round: 0.02, color: roof }); }
    for k in 0..(w / 0.34).to_int() { solid_block(#{ x: x - w / 2.0 + 0.2 + k * 0.32, y: h * 0.5, z: z + d / 2.0 + 0.01, w: 0.15, h: h * 0.4, d: 0.04, round: 0.02, color: "window", look: "glow" }); }
}
fn make_station(kind, size, l) {
    // The platform, with a white edge
    solid_block(#{ x: 0, y: 0.08, z: -0.76, w: 2.86, h: 0.18, d: 0.46, round: 0.04, color: l.stone, look: "stone" });
    solid_block(#{ x: 0, y: 0.175, z: -0.565, w: 2.8, h: 0.03, d: 0.06, color: "#ffffff" });
    if is_town(kind) {
        let walls = ["#fff1dd", "#ffd9e4", "#d8ecff", "#e6ffd9"];
        let roofs = if kind == "castle" { ["t4", "#5a3fb0", "t4", "#7c5ae0"] } else { ["t1", "t0", "t3", "t2"] };
        let places = [[-0.95, -1.4], [0.98, -1.45], [-0.5, -2.05], [0.55, -2.15], [-1.2, -2.2], [1.25, -2.2], [0.05, -2.45]];
        let sizes = [0.52, 0.5, 0.46, 0.5, 0.42, 0.42, 0.4];
        for i in 0..min(size + 2, 7) { house(places[i][0], places[i][1], sizes[i], 0.38 + (i * 7 % 4) * 0.09 + size * 0.03, walls[i % 4], roofs[i % 4]); }
        if kind == "castle" {
            for x in [-0.32, 0.32] { solid_can(#{ x: x, y: 0.6, z: -1.35, w: 0.3, h: 1.2, color: "#8d7bd0", look: "stone" }); solid_can(#{ x: x, y: 1.4, z: -1.35, w: 0.42, h: 0.46, top: 0, color: "#5a3fb0" }); }
            solid_block(#{ x: 0, y: 0.42, z: -1.35, w: 0.56, h: 0.84, d: 0.3, round: 0.03, color: "#a393e0", look: "stone" });
            solid_block(#{ x: 0, y: 0.3, z: -1.19, w: 0.22, h: 0.4, d: 0.04, round: 0.08, color: "window", look: "glow" });
        } else {
            block_house(0, -1.3, 0.94, 0.42, 0.42, "#ffffff", "t0");
            if size >= 3 { let up = 0.75 + size * 0.1; solid_block(#{ x: 0, y: up / 2.0, z: -1.72, w: 0.3, h: up, d: 0.3, round: 0.03, color: "#ffffff" }); solid_can(#{ x: 0, y: up + 0.17, z: -1.72, w: 0.46, h: 0.36, top: 0, color: "t0" }); solid_can(#{ x: 0, y: up - 0.16, z: -1.56, w: 0.22, h: 0.03, tilt: 90, color: "window", look: "glow" }); }
        }
        return;
    }
    switch kind {
        "farm" => {
            block_house(-0.8, -1.6, 0.8, 0.5, 0.62, "#e2574c", "#ffffff");
            for r in 0..3 { for c in 0..4 { let x = 0.02 + c * 0.4; let z = -1.3 - r * 0.42; solid_ball(#{ x: x, y: 0.13, z: z, w: 0.34, h: 0.32, color: "leaves", look: "grass" }); for k in 0..3 { solid_ball(#{ x: x - 0.09 + k * 0.09, y: 0.24 + (k % 2) * 0.05, z: z + 0.1, size: 0.09, color: "berry" }); } } }
        },
        "mine" => {
            solid_ball(#{ x: 0.05, y: 0.1, z: -1.85, w: 2.5, h: 1.7, d: 1.3, color: l.rock, look: "rock" });
            solid_block(#{ x: 0, y: 0.32, z: -1.22, w: 0.5, h: 0.6, d: 0.12, round: 0.05, color: "#1a1428" });
            for x in [-0.31, 0.31] { solid_block(#{ x: x, y: 0.34, z: -1.2, w: 0.13, h: 0.72, d: 0.16, color: l.tie, look: "wood" }); }
            solid_block(#{ x: 0, y: 0.72, z: -1.2, w: 0.86, h: 0.13, d: 0.18, color: l.tie, look: "wood" });
            for k in 0..6 { solid_can(#{ x: [-1.05, -0.75, 0.72, 1.05, -0.45, 0.5][k], y: [0.2, 0.42, 0.45, 0.2, 0.88, 0.92][k], z: [-1.25, -1.35, -1.35, -1.25, -1.6, -1.65][k], w: 0.2, h: 0.5, top: 0, round: 0.0, roll: [30, 14, -12, -30, 10, -14][k], color: "gem", look: "glow" }); }
        },
        "camp" => {
            for k in 0..5 { solid_can(#{ x: 0.7, y: [0.14, 0.14, 0.14, 0.36, 0.36][k], z: [-1.2, -1.45, -1.7, -1.32, -1.58][k], w: 0.25, h: 0.95, roll: 90, color: "log", look: "wood" }); }
            block_house(-0.6, -1.7, 0.85, 0.4, 0.6, "#a8d08c", "leaves");
            for k in 0..3 { solid_tree(#{ x: -1.2 + k * 1.2, y: 0, z: -2.35, w: 0.7, h: 1.1, color: l.leaves, trunk: "trunk", seed: k + 70, kind: l.tree ?? "leafy" }); }
        },
        "field" => {
            for k in 0..5 { solid_ball(#{ x: [-1.0, -0.4, 0.3, 0.95, 0.0][k], y: 0.05, z: [-1.5, -2.0, -1.5, -1.95, -2.35][k], w: 0.95, h: 0.6, d: 0.8, color: "#ffffff" }); }
            solid_ball(#{ x: 0.5, y: 0.1, z: -1.45, w: 0.85, h: 0.85, color: "#d5f0ff" }); solid_block(#{ x: 0.5, y: 0.17, z: -1.02, w: 0.26, h: 0.3, d: 0.1, round: 0.1, color: "#4b6fa8" });
        },
        "bakery" => {
            block_house(0, -1.7, 1.9, 0.55, 0.8, "#ffe3c2", "#ff8f6b");
            solid_can(#{ x: 0, y: 1.0, z: -1.65, w: 0.86, h: 0.24, top: 1.15, color: "crust" }); solid_ball(#{ x: 0, y: 1.12, z: -1.65, w: 0.86, h: 0.32, color: "berry" }); for k in 0..3 { solid_block(#{ x: -0.22 + k * 0.22, y: 1.25, z: -1.65, w: 0.07, h: 0.07, d: 0.78, color: "crust" }); }
        },
        "works" => {
            block_house(0, -1.7, 1.9, 0.55, 0.8, "#dfe6ff", "#5b7be0");
            solid_can(#{ x: 0, y: 0.92, z: -1.6, w: 0.3, h: 0.24, color: "steel" }); solid_ball(#{ x: 0, y: 1.28, z: -1.6, size: 0.66, color: "lampglow", look: "glow" });
        },
        "maker" => {
            block_house(0, -1.7, 1.9, 0.55, 0.8, "#ffdff0", "#e0559a");
            solid_can(#{ x: 0, y: 0.98, z: -1.6, w: 0.62, h: 0.34, top: 0.2, roll: 180, color: "t3" }); solid_can(#{ x: 0, y: 1.22, z: -1.6, w: 0.64, h: 0.14, color: "t0" }); solid_can(#{ x: 0, y: 1.42, z: -1.6, w: 0.1, h: 0.3, color: "#ffffff" });
        },
        _ => {
            block_house(0, -1.7, 1.9, 0.55, 0.8, "#e3fbff", "#36b8cd");
            solid_can(#{ x: 0, y: 1.02, z: -1.6, w: 0.44, h: 0.5, top: 0, roll: 180, color: "crust" }); solid_ball(#{ x: 0, y: 1.32, z: -1.6, size: 0.52, color: "ice" }); solid_ball(#{ x: 0, y: 1.6, z: -1.6, size: 0.36, color: "#ffffff" }); solid_ball(#{ x: 0.03, y: 1.8, z: -1.6, size: 0.13, color: "t1" });
        }
    }
}
fn draw_station(i, s, l) {
    let name = "st" + this.b.land + s.k + s.size;
    if model(name) { make_station(s.k, s.size, l); end_model(); }
    let up = if s.grew != () && this.b.time - s.grew < 1.0 { 1.0 + sin((this.b.time - s.grew) * 3.14) * 0.12 } else { 1.0 };
    solid_model(name, #{ x: s.c + 0.5, y: 0, z: s.r + 0.5, size: up });
    if is_town(s.k) {
        let n = min(s.line.len(), 6);
        for k in 0..n {
            let since = this.b.time - s.line[k];
            let id = (s.line[k] * 10.0).to_int();
            solid_goo(#{ name: "w" + i + "." + id, x: s.c + 0.5 - 1.15 + k * 0.45, y: 0.17, z: s.r - 0.25, size: 0.36, color: "g" + id % 6, mood: if since > 45.0 { "angry" } else if since > 28.0 { "worried" } else { "happy" }, loose: 0.6 });
        }
    } else {
        for k in 0..min(s.have, 6) { crate_of(sorts(s.k).gives, s.c - 0.62 + k * 0.42, 0.17, s.r - 0.25); }
    }
}
// Some of a good, on a platform or in a truck
fn crate_of(good, x, y, z) {
    let name = "of " + good;
    if model(name) {
        switch good {
            "berry" => for k in 0..4 { solid_ball(#{ x: [-0.07, 0.07, 0, 0][k], y: [0.08, 0.08, 0.08, 0.18][k], z: [0.03, 0.03, -0.08, 0][k], size: 0.16, color: "berry" }); },
            "gem" => { solid_can(#{ x: 0, y: 0.15, z: 0, w: 0.17, h: 0.3, top: 0, color: "gem", look: "glow" }); solid_can(#{ x: 0.09, y: 0.09, z: 0.04, w: 0.12, h: 0.2, top: 0, roll: -20, color: "gem", look: "glow" }); },
            "log" => for k in 0..3 { solid_can(#{ x: 0, y: [0.06, 0.06, 0.16][k], z: [-0.06, 0.06, 0][k], w: 0.12, h: 0.3, roll: 90, color: "log", look: "wood" }); },
            "snow" => { solid_ball(#{ x: -0.04, y: 0.09, z: 0, size: 0.21, color: "#ffffff" }); solid_ball(#{ x: 0.09, y: 0.07, z: 0.04, size: 0.15, color: "#e4f6ff" }); },
            "pie" => { solid_can(#{ x: 0, y: 0.06, z: 0, w: 0.28, h: 0.11, top: 1.15, color: "crust" }); solid_ball(#{ x: 0, y: 0.11, z: 0, w: 0.27, h: 0.12, color: "berry" }); },
            "lamp" => { solid_can(#{ x: 0, y: 0.04, z: 0, w: 0.14, h: 0.09, color: "steel" }); solid_ball(#{ x: 0, y: 0.18, z: 0, size: 0.23, color: "lampglow", look: "glow" }); },
            "toy" => { solid_can(#{ x: 0, y: 0.08, z: 0, w: 0.25, h: 0.15, top: 0.2, roll: 180, color: "t3" }); solid_can(#{ x: 0, y: 0.18, z: 0, w: 0.26, h: 0.06, color: "t0" }); solid_can(#{ x: 0, y: 0.25, z: 0, w: 0.05, h: 0.12, color: "#ffffff" }); },
            _ => { solid_can(#{ x: 0, y: 0.1, z: 0, w: 0.16, h: 0.2, top: 0, roll: 180, color: "crust" }); solid_ball(#{ x: 0, y: 0.23, z: 0, size: 0.2, color: "ice" }); }
        }
        end_model();
    }
    solid_model(name, #{ x: x, y: y, z: z });
}

/* ---- Drawing: trains ---- */

// Each train has a color and a sign of its own
fn train_sign(look) { ["star", "heart", "moon", "leaf", "bolt", "drop", "flower", "crown"][look % 8] }
// (Everything on rails looks toward +Z, as a goo does)
fn make_engine(look, fast) {
    let paint = "t" + look;
    solid_block(#{ x: 0, y: 0.13, z: 0, w: 0.32, h: 0.09, d: 0.74, round: 0.03, color: "#3b3558" });
    solid_can(#{ x: 0, y: 0.31, z: 0.13, w: 0.3, h: 0.46, tilt: 90, round: 0.03, color: paint });
    solid_can(#{ x: 0, y: 0.31, z: 0.36, w: 0.32, h: 0.06, tilt: 90, round: 0.02, color: "gold" });
    solid_ball(#{ x: 0, y: 0.33, z: 0.4, size: 0.13, color: "lampglow", look: "glow" });
    solid_can(#{ x: 0, y: 0.52, z: 0.27, w: 0.11, h: 0.22, top: 1.5, color: "#3b3558" });
    solid_can(#{ x: 0, y: 0.63, z: 0.27, w: 0.19, h: 0.05, color: "gold" });
    solid_ball(#{ x: 0, y: 0.47, z: 0.06, size: 0.14, color: "gold" });
    // The cab, open at the top for its driver
    solid_block(#{ x: 0, y: 0.27, z: -0.24, w: 0.38, h: 0.24, d: 0.27, round: 0.04, color: paint });
    solid_block(#{ x: 0, y: 0.4, z: -0.24, w: 0.42, h: 0.04, d: 0.31, round: 0.02, color: "gold" });
    for z in [0.27, 0.04, -0.24] { let w = if z < -0.1 { 0.23 } else { 0.17 }; for x in [-0.17, 0.17] { solid_can(#{ x: x, y: w / 2.0, z: z, w: w, h: 0.05, roll: 90, color: "#ff5a5a" }); } }
    solid_block(#{ x: 0, y: 0.08, z: 0.41, w: 0.32, h: 0.1, d: 0.12, tilt: 30, color: "gold" });
    for k in 0..fast { solid_can(#{ x: 0, y: 0.31, z: 0.02 + k * 0.16, w: 0.325, h: 0.04, tilt: 90, color: "#ffffff" }); }
}
fn make_wagon(look, sort) {
    let paint = "t" + look;
    solid_block(#{ x: 0, y: 0.12, z: 0, w: 0.3, h: 0.07, d: 0.56, round: 0.02, color: "#3b3558" });
    if sort == "seat" {
        solid_block(#{ x: 0, y: 0.24, z: 0, w: 0.38, h: 0.2, d: 0.55, round: 0.05, color: paint });
        solid_block(#{ x: 0, y: 0.33, z: 0, w: 0.4, h: 0.035, d: 0.57, round: 0.015, color: "#ffffff" });
    } else {
        solid_block(#{ x: 0, y: 0.18, z: 0, w: 0.34, h: 0.06, d: 0.54, color: "steel" });
        for x in [-0.18, 0.18] { solid_block(#{ x: x, y: 0.26, z: 0, w: 0.04, h: 0.2, d: 0.56, round: 0.01, color: "steel" }); }
        for z in [-0.27, 0.27] { solid_block(#{ x: 0, y: 0.26, z: z, w: 0.38, h: 0.2, d: 0.04, round: 0.01, color: "steel" }); }
        for x in [-0.2, 0.2] { solid_block(#{ x: x, y: 0.33, z: 0, w: 0.03, h: 0.05, d: 0.57, color: paint }); }
    }
    for z in [0.17, -0.17] { for x in [-0.16, 0.16] { solid_can(#{ x: x, y: 0.08, z: z, w: 0.16, h: 0.05, roll: 90, color: "#ff5a5a" }); } }
}
fn draw_train(i, view) {
    let t = this.b.trains[i];
    if t.leg == () { return; }
    let name = this.lay_leg(t.leg);
    let mid = track_at(name, t.far);
    if mid.x < view[0] - 1.0 || mid.x > view[2] + 1.0 || mid.z < view[1] - 1.0 || mid.z > view[3] + 1.0 { return; }
    let long = long_of(t) - 0.05;
    let way = if t.leg.lead { 1.0 } else { -1.0 };
    let turned = if t.leg.lead { 0.0 } else { 180.0 };
    let engine = "e" + t.look + "." + t.fast;
    if model(engine) { make_engine(t.look, t.fast); end_model(); }
    let p = track_at(name, t.far + (long / 2.0 - 0.37) * way);
    solid_model(engine, #{ x: p.x, y: 0.13, z: p.z, turn: p.turn + turned });
    let back_way = if t.leg.lead { p.ahead } else { [-p.ahead[0], 0.0, -p.ahead[2]] };
    solid_goo(#{ name: "driver" + t.id, x: p.x - back_way[0] * 0.24, y: 0.44, z: p.z - back_way[2] * 0.24, size: 0.36, color: "g" + (t.look + 2) % 6, mood: if t.stuck { "dizzy" } else if t.st == "wait" && t.waited > 4.0 { "worried" } else { "joy" }, turn: p.turn + turned, loose: 0.5, wears: ["beanie"] });
    // What it holds, in its wagons
    let goos = []; let goods = [];
    for one in t.load { if one.g == "goo" { goos.push(one); } else { goods.push(one.g); } }
    for k in 0..t.wag.len() {
        let sort = t.wag[k];
        let w = track_at(name, t.far + (long / 2.0 - 0.79 - 0.28 - k * 0.61) * way);
        let wagon = "g" + t.look + sort;
        if model(wagon) { make_wagon(t.look, sort); end_model(); }
        solid_model(wagon, #{ x: w.x, y: 0.13, z: w.z, turn: w.turn });
        for s in 0..2 {
            let d = if s == 0 { 0.13 } else { -0.13 };
            if sort == "seat" { if goos.len() > 0 { let one = goos.remove(0); for x in 0..2 { if goos.len() > 0 { goos.remove(0); } } solid_goo(#{ name: "ride" + t.id + "." + k + s, x: w.x + w.ahead[0] * d, y: 0.4, z: w.z + w.ahead[2] * d, size: 0.29, color: "g" + (one.from * 2 + k + s) % 6, mood: if one.cross == true { "angry" } else { "joy" }, loose: 0.3 }); } }
            else if goods.len() > 0 { let g = goods.remove(0); for x in 0..2 { if goods.len() > 0 { goods.remove(0); } } crate_of(g, w.x + w.ahead[0] * d, 0.34, w.z + w.ahead[2] * d); }
        }
    }
    // Steam, which stays where it was let out
    if t.st == "run" && t.v > 0.3 {
        for k in 0..4 {
            let age = (this.b.time * 1.6 + k / 4.0) % 1.0;
            let s = track_at(name, t.far + (long / 2.0 - 0.1) * way - age * t.v * 0.62);
            solid_ball(#{ x: s.x, y: 0.84 + age * 0.75, z: s.z, size: 0.13 + age * 0.3, color: fade("#ffffff", 0.75 * (1.0 - age)) });
        }
    }
}

/* ---- Drawing: over the land ---- */

fn draw_night(d, view) {
    plain_rect(-2.0, -1.0, 5.0, view_height() + 2.0, fade("night", d * 0.46));
    let k = 12.6 / this.zoom;
    for s in this.b.st {
        if s.r < view[1] || s.r > view[3] + 2.0 { continue; }
        let p = this.seen_at(s.c + 0.5, 0.3, s.r - 1.0);
        glow(p[0] - 0.15 * k, p[1] - 0.09 * k, 0.3 * k, 0.19 * k, 0.08 * k, fade("lampglow", d * 0.34));
    }
    for t in this.b.trains {
        if t.leg == () { continue; }
        let p = track_at(this.lay_leg(t.leg), t.far + (long_of(t) / 2.0 + 0.3) * if t.leg.lead { 1.0 } else { -1.0 });
        let s = this.seen_at(p.x, 0.2, p.z);
        glow(s[0] - 0.06 * k, s[1] - 0.05 * k, 0.12 * k, 0.1 * k, 0.045 * k, fade("lampglow", d * 0.6));
    }
}

fn trail(points, wide, color) { for i in 1..points.len() { line(points[i - 1][0], points[i - 1][1], points[i][0], points[i][1], wide, color); } }
// The way a train takes between two stations, as places in the view
fn way_seen(from, goal) {
    let all = [];
    let y = from;
    for step in 0..20 {
        let a = this.b.yards[y];
        all.push(this.seen_at(a.c + 0.5, 0.1, a.r + 0.5));
        if y == goal { break; }
        let w = this.way(y, goal, -1);
        if w == () { return []; }
        let l = this.b.links[y][w[0]][w[1]];
        for q in l.tiles { all.push(this.seen_at(q % this.b.w + 0.5, 0.1, q / this.b.w + 0.5)); }
        y = l.to;
    }
    all
}
fn draw_stops(stops, look) {
    let k = 12.6 / this.zoom;
    if stops.len() > 1 { for i in 0..if stops.len() == 2 { 1 } else { stops.len() } { trail(this.way_seen(stops[i], stops[(i + 1) % stops.len()]), 0.018 * k, fade("t" + look, 0.75)); } }
    for i in 0..stops.len() {
        let s = this.b.st[stops[i]];
        let p = this.seen_at(s.c + 0.5, 0.9, s.r - 0.6);
        let size = 0.095 * k * (1.0 + changed("stop" + stops[i], i) * 0.2);
        lift(0.01);
        oval(p[0] - size / 2.0, p[1] - size / 2.0, size, size, "t" + look);
        lift(0);
        text("" + (i + 1), p[0], p[1] + 0.003, size * 0.62, "light");
    }
}
fn draw_marks() {
    let k = 12.6 / this.zoom;
    if this.picks != () {
        let look = if this.picks.id == 0 { this.b.trains.len() % 8 } else { this.b.trains[this.train_at(this.picks.id)].look };
        for i in 0..this.b.st.len() { if !this.picks.stops.contains(i) { let s = this.b.st[i]; let p = this.seen_at(s.c + 0.5, 0.4, s.r - 0.5); let g = (0.23 + wave(3, i) * 0.012) * k; ring(p[0] - g / 2.0 - 0.006 * k, p[1] - g / 2.0 - 0.006 * k, g + 0.012 * k, g + 0.012 * k, 0.021 * k, "#1b1236c0"); ring(p[0] - g / 2.0, p[1] - g / 2.0, g, g, 0.009 * k, "light"); } }
        this.draw_stops(this.picks.stops, look);
    } else if this.sheet != () && this.sheet.k == "train" { let i = this.train_at(this.sheet.id); if i >= 0 { this.draw_stops(this.b.trains[i].stops, this.b.trains[i].look); } }
    if this.sheet != () && this.sheet.k == "track" { let l = this.line_of(this.sheet.q); if l != () { for q in l.tiles { let p = this.seen_at(q % this.b.w + 0.5, 0.1, q / this.b.w + 0.5); let g = 0.05 * k; oval(p[0] - g / 2.0, p[1] - g / 2.0, g, g, fade("gold", 0.8)); } } }
    // The track being laid
    let l = this.lay;
    if l != () && l.way.len() > 0 {
        let points = l.way.map(|q| q);
        let all = [];
        if l.from >= 0 { let s = this.b.st[l.from]; all.push(this.seen_at(s.c + 0.5 + if l.end == 0 { -1.5 } else { 1.5 }, 0.1, s.r + 0.5)); }
        for q in points { all.push(this.seen_at(q % this.b.w + 0.5, 0.1, q / this.b.w + 0.5)); }
        if l.to >= 0 { let s = this.b.st[l.to]; all.push(this.seen_at(s.c + 0.5 + if l.to_end == 0 { -1.5 } else { 1.5 }, 0.1, s.r + 0.5)); }
        let ok = l.cost <= this.b.coins;
        trail(all, 0.034 * k, fade("shade2", 0.55));
        trail(all, 0.022 * k, if ok { "gold" } else { "bad" });
        // Where it costs more, a mark says what's needed there
        for q in points { let ch = this.letter(q); if this.b.rail[q] == 0 && (ch == '~' || ch == '^') { let p = this.seen_at(q % this.b.w + 0.5, 0.1, q / this.b.w + 0.5); let g = 0.05 * k; oval(p[0] - g / 2.0, p[1] - g / 2.0, g, g, "light"); if ch == '~' { sign("drop", p[0] - g * 0.32, p[1] - g * 0.36, g * 0.64, g * 0.68, "berry2"); } else { triangle(p[0] - g * 0.34, p[1] - g * 0.32, g * 0.68, g * 0.56, "off"); } } }
        let end = all[all.len() - 1];
        let y = if end[1] > 0.3 { end[1] - 0.13 } else { end[1] + 0.13 };
        coin_badge("" + l.cost, limit(end[0] - 0.11, 0.02, 0.76), y - 0.042, 0.22);
        if l.to >= 0 { sign("check", limit(end[0] + 0.12, 0.2, 0.92), y - 0.035, 0.07, 0.07, "good"); }
    }
    if this.cur != () && this.sheet == () { let p = this.seen_at(this.cur[0], 0.05, this.cur[1]); let g = 0.09 * k; frame(p[0] - g / 2.0, p[1] - g * 0.42, g, g * 0.84, 0.02, 0.009, "light"); }
}
// What a good looks like, small
fn icon(good, x, y, size) {
    let s = size;
    switch good {
        "goo" => goo(#{ x: x - s / 2.0, y: y - s / 2.0, size: s, color: "g0", mood: "happy", loose: 0 }),
        "berry" => for k in 0..3 { oval(x + [-0.4, 0.0, -0.2][k] * s, y + [-0.02, -0.02, -0.4][k] * s, s * 0.45, s * 0.45, "berry"); },
        "gem" => sign("gem", x - s / 2.0, y - s / 2.0, s, s, "gem"),
        "log" => for k in 0..2 { rect(x - s * 0.48, y + (k * 0.42 - 0.42) * s, s * 0.96, s * 0.38, s * 0.19, "log"); oval(x + s * 0.12, y + (k * 0.42 - 0.42) * s, s * 0.36, s * 0.38, "#ffe0b8"); },
        "snow" => for k in 0..3 { oval(x + [-0.48, -0.02, -0.28][k] * s, y + [-0.06, -0.06, -0.44][k] * s, s * 0.52, s * 0.52, "#ffffff"); },
        "pie" => { sign("heart", x - s * 0.4, y - s * 0.46, s * 0.8, s * 0.6, "berry"); rect(x - s / 2.0, y + s * 0.02, s, s * 0.36, s * 0.14, "crust"); },
        "lamp" => { oval(x - s * 0.36, y - s / 2.0, s * 0.72, s * 0.72, "lampglow"); rect(x - s * 0.18, y + s * 0.2, s * 0.36, s * 0.28, s * 0.06, "steel"); },
        "toy" => { rect(x - s * 0.06, y - s / 2.0, s * 0.12, s * 0.4, 0, "steel"); oval(x - s * 0.46, y - s * 0.24, s * 0.92, s * 0.42, "t0"); picture("spin", x - s * 0.3, y + s * 0.06, s * 0.6, s * 0.44); },
        "ice" => { picture("cone", x - s * 0.24, y, s * 0.48, s * 0.54); oval(x - s * 0.32, y - s * 0.5, s * 0.64, s * 0.6, "ice"); },
        _ => ()
    }
}
fn draw_labels(view) {
    let k = limit(12.6 / this.zoom, 1.0, 1.35);
    for i in 0..this.b.st.len() {
        let s = this.b.st[i];
        let p = this.seen_at(s.c + 0.5, 0.0, s.r + 1.26);
        if p[0] < -0.1 || p[0] > 1.1 || p[1] < 0.08 || p[1] > 1.4 { continue; }
        // Its name, and what waits there
        let size = 0.0335 * k;
        let count = if is_town(s.k) { s.line.len() } else { s.have };
        let w = s.name.len() * size * 0.57 + 0.045;
        let more = 0.092 * k;
        let x = limit(p[0] - (w + more) / 2.0, 0.01, 0.99 - w - more);
        rect(x, p[1] - 0.026 * k, w + more, 0.052 * k, 0.026 * k, "shade");
        icon(sorts(s.k).gives, x + 0.031 * k, p[1], 0.034 * k);
        text("" + count, x + 0.07 * k, p[1] + 0.002, size, if count > 10 { "gold" } else { "light" });
        text(s.name, x + more + w / 2.0 - 0.008, p[1] + 0.002, size, "light");
        // What a workshop still needs
        if s.k != "farm" && !is_town(s.k) && sorts(s.k).wants.len() > 0 && s.store == 0 && s.have == 0 {
            let u = this.seen_at(s.c + 1.7, 1.05, s.r - 1.2);
            let g = 0.075 * k;
            oval(u[0] - g / 2.0, u[1] - g / 2.0, g, g, "light"); icon(sorts(s.k).wants[0], u[0], u[1], g * 0.58);
        }
    }
    // Trains that can't go on, each with a line to the one in its way
    for id in this.b.jam {
        let i = this.train_at(id);
        if i < 0 { continue; }
        let t = this.b.trains[i];
        if t.yard < 0 { continue; }
        let a = this.b.yards[t.yard];
        let off = if a.two { if t.slot == 0 { 0.3 } else { -0.3 } } else { 0.0 };
        let p = this.seen_at(a.c + 0.5 + if a.v { off } else { off * 2.0 }, 1.0, a.r + 0.5);
        if t.block >= 0 { let b = this.b.yards[t.block]; let e = this.seen_at(b.c + 0.5, 0.4, b.r + 0.5); for n in 1..10 { let part = n / 10.0; let g = 0.016; plain_oval(p[0] + (e[0] - p[0]) * part - g / 2.0, p[1] + (e[1] - p[1]) * part - g / 2.0, g, g, "stop"); } }
        let g = 0.085 + wave(5, 0) * 0.005;
        lift(0.012); oval(p[0] - g / 2.0, p[1] - g / 2.0, g, g, "stop"); lift(0);
        text("!", p[0], p[1] + 0.002, 0.066, "light");
    }
}

/* ---- Drawing: counters, buttons, and sheets ---- */

fn draw_hud() {
    coin_badge(short(this.b.coins), 0.03, 0.03, 0.28);
    let night = this.dark_now() > 0.5;
    let late = this.b.days > 0 && this.day() > this.b.days;
    badge(if night { "moon" } else { "sun" }, "gold", "Day " + this.day() + if this.b.days > 0 && !late { " of " + this.b.days } else { "" }, 0.325, 0.03, 0.35);
    let c = this.cheer();
    rect(0.69, 0.03, 0.28, 0.085, 0.042, "shade");
    goo(#{ name: "cheer", x: 0.703, y: 0.037, size: 0.07, color: "g2", mood: if c >= 0.88 { "joy" } else if c >= 0.75 { "happy" } else if c > 0.5 { "worried" } else { "angry" } });
    text((c * 100.0).round().to_int() + "%", 0.868, 0.074, 0.048, "light");
    if this.phase != "play" || this.talking() { return; }
    if this.b.boost != () && this.b.time < this.b.boost.till {
        let left = ((this.b.boost.till - this.b.time) / 80.0).to_int() + 1;
        rect(0.03, 0.135, 0.56, 0.08, 0.04, "shade"); sign(if this.b.boost.k == "fast" { "bolt" } else { "heart" }, 0.05, 0.151, 0.048, 0.048, "gold");
        text_left(gift_words(this.b.boost.k) + ", " + left + if left == 1 { " day" } else { " days" }, 0.112, 0.176, 0.038, "light");
    }
    if this.picks != () { this.draw_picks(); }
    else if this.sheet != () { this.draw_sheet(); }
    else {
        this.draw_goal();
        for b in this.spots() { if ["map", "trains", "zoom", "fast"].contains(b.id) { this.draw_tool(b); } }
        if this.b.jam.len() > 0 { let b = #{ x: 0.68, y: 0.135, w: 0.29, h: 0.09 }; rect(b.x, b.y, b.w, b.h, 0.045, "stop"); text("Jam! Why?", b.x + b.w / 2.0, b.y + 0.047, 0.045, "light"); }
        // What to do first
        if this.b.trains.len() == 0 && this.says_for <= 0.0 && this.lay == () {
            let a = this.b.st[0];
            let near_one = 1; let linked = -1;
            for i in 0..this.b.st.len() { for j in 0..this.b.st.len() { if linked < 0 && i != j && this.can_reach(i, j) { linked = i; } } }
            if linked < 0 {
                hint("Drag from one station to another", 1.3);
                let b = this.b.st[1];
                let part = min((wave(0.8, 0) + 1.0) * 0.62, 1.0);
                let p = this.seen_at(a.c + 0.5 + (b.c - a.c) * part, 0.2, a.r + 0.5 + (b.r - a.r) * part);
                oval(p[0] - 0.035, p[1] - 0.035, 0.07, 0.07, fade("light", 0.85)); ring(p[0] - 0.055, p[1] - 0.055, 0.11, 0.11, 0.008, fade("light", 0.6));
            } else { hint("Tap a station, then New Train", 1.3); let s = this.b.st[linked]; let p = this.seen_at(s.c + 0.5, 0.4, s.r - 0.5); let g = 0.25 + wave(3, 0) * 0.015; ring(p[0] - g / 2.0 - 0.006, p[1] - g / 2.0 - 0.006, g + 0.012, g + 0.012, 0.023, "#1b1236c0"); ring(p[0] - g / 2.0, p[1] - g / 2.0, g, g, 0.011, "light"); }
        }
    }
    if this.says_for > 0.0 && this.says != "" { if this.says.len() > 34 { lines_in_pill(this.says, 0.3); } else { hint(this.says, 0.3); } }
}
fn draw_tool(b) {
    rect(b.x, b.y, b.w, b.h, 0.04, if b.id == "trains" { "build" } else { "button" });
    let x = b.x + b.w / 2.0; let y = b.y + b.h / 2.0;
    switch b.id {
        "map" => { tube([[x - 0.045, y + 0.025], [x - 0.015, y - 0.01], [x + 0.01, y + 0.012], [x + 0.045, y - 0.025]], 0.011, "path"); for d in [-1.0, 1.0] { plain_oval(x + d * 0.045 - 0.012, y - d * 0.025 - 0.012, 0.024, 0.024, "gold"); } },
        "trains" => { icon_train(x, y, 0.085, "light", "gold"); let n = this.b.trains.len(); if n > 0 { text("" + n, b.x + b.w - 0.032, b.y + 0.032, 0.036, "light"); } },
        "zoom" => { ring(x - 0.036, y - 0.038, 0.058, 0.058, 0.011, "light"); line(x + 0.014, y + 0.012, x + 0.036, y + 0.034, 0.014, "light"); plain_rect(x - 0.02, y - 0.012, 0.026, 0.007, "light"); if !this.near { plain_rect(x - 0.0105, y - 0.0215, 0.007, 0.026, "light"); } },
        _ => if this.fast == 0 { for d in [-0.022, 0.008] { plain_rect(x + d, y - 0.028, 0.015, 0.056, "light"); } } else { let n = if this.fast == 1 { 1 } else { 3 }; for i in 0..n { picture("play", x - 0.02 + (i - (n - 1) / 2.0) * 0.036, y - 0.026, 0.044, 0.052); } }
    }
}
fn icon_train(x, y, s, body, trim) {
    rect(x - s * 0.5, y - s * 0.38, s * 0.36, s * 0.56, s * 0.06, body);
    rect(x - s * 0.18, y - s * 0.12, s * 0.62, s * 0.3, s * 0.1, body);
    rect(x + s * 0.2, y - s * 0.4, s * 0.14, s * 0.3, s * 0.03, trim);
    for d in [-0.42, -0.1, 0.18] { oval(x + s * d, y + s * 0.12, s * 0.26, s * 0.26, trim); }
}
fn goal_icon(g) { if g.k == "bring" { g.what } else { "" } }
fn draw_goal() {
    let g = this.goal_now();
    if g == () { return; }
    let have = min(this.goal_have(g), g.n);
    rect(0.03, 1.365, 0.94, 0.085, 0.042, "shade");
    if g.k == "choose" { rect(0.03, 1.365, 0.94, 0.085, 0.042, fade("build", 0.75 + wave(2.5, 0) * 0.2)); sign("heart", 0.065, 1.38, 0.056, 0.056, "light"); text(this.goal_words(g), 0.54, 1.41, fits(this.goal_words(g), 0.78, 0.045), "light"); return; }
    let full = 0.924 * have / g.n;
    if full > 0.07 { rect(0.038, 1.373, full, 0.069, 0.034, fade("good", 0.85)); }
    if g.k == "bring" { icon(g.what, 0.085, 1.408, 0.055); } else { sign(if g.k == "earn" { "gem" } else { "sun" }, 0.058, 1.381, 0.054, 0.054, "gold"); }
    let words = this.goal_words(g);
    text(words, 0.47, 1.41, fits(words, 0.68, 0.043), "light");
    text(have + "/" + g.n, 0.89, 1.41, fits(have + "/" + g.n, 0.14, 0.044), "light");
}
fn panel(top) { rect(-1.6, top, 4.2, 1.4, 0.06, "panel"); }
fn draw_picks() {
    panel(1.3);
    let p = this.picks;
    let words = "Tap the stations it calls at";
    if p.stops.len() > 0 { words = ""; for s in p.stops { words += (if words == "" { "" } else { ", " }) + this.b.st[s].name; } }
    text(words, 0.5, 1.375, fits(words, 0.9, 0.05), "ink");
    for b in this.spots() { draw_button(b, if b.id == "done" { "Done" } else { "Cancel" }, if b.id == "done" { "good" } else { "off" }, b.id != "done" || p.stops.len() > 1); }
}
fn draw_offer(b, words, price, color, on) {
    rect(b.x, b.y, b.w, b.h, 0.042, if on { color } else { "off" });
    if price == () { text(words, b.x + b.w / 2.0, b.y + b.h / 2.0 + 0.002, fits(words, b.w - 0.04, 0.047), "light"); return; }
    text(words, b.x + b.w / 2.0, b.y + 0.04, fits(words, b.w - 0.04, 0.042), "light");
    let at = b.x + b.w / 2.0;
    oval(at - 0.055, b.y + 0.067, 0.042, 0.042, "gold"); text_left("" + price, at - 0.004, b.y + 0.089, 0.042, "light");
}
fn draw_sheet() {
    let s = this.sheet;
    panel(1.08);
    let title = ""; let color = "ink";
    if s.k == "train" {
        let i = this.train_at(s.id);
        if i < 0 { return; }
        let t = this.b.trains[i];
        rect(0.04, 1.1, 0.085, 0.085, 0.025, "t" + t.look); sign(train_sign(t.look), 0.054, 1.114, 0.057, 0.057, "light");
        let words = this.train_says(i);
        words = words.sub_string(0, 1).to_upper() + words.sub_string(1);
        text_left(words, 0.145, 1.145, fits(words, 0.68, 0.045), "ink");
        text_left("Tap a wagon to change it", 0.045, 1.212, 0.031, "soft");
        for b in this.sheet_spots() {
            if b.id == "shut" { continue; }
            if b.id.starts_with("w") && b.id != "watch" {
                let k = parse_int(b.id.sub_string(1));
                rect(b.x, b.y, b.w, b.h, 0.03, if k < t.wag.len() { "faint" } else { "faint2" });
                let x = b.x + b.w / 2.0; let y = b.y + b.h / 2.0;
                if k < t.wag.len() {
                    rect(x - 0.055, y - 0.005, 0.11, 0.04, 0.012, if t.wag[k] == "seat" { "t" + t.look } else { "steel" });
                    for d in [-0.042, 0.018] { oval(x + d, y + 0.025, 0.026, 0.026, "ink"); }
                    if t.wag[k] == "seat" { for d in [-0.048, 0.002] { goo(#{ x: x + d, y: y - 0.045, size: 0.046, color: if d < 0.0 { "g1" } else { "g2" }, loose: 0 }); } } else { rect(x - 0.045, y - 0.038, 0.04, 0.036, 0.006, "crust"); rect(x + 0.002, y - 0.043, 0.042, 0.041, 0.006, "log"); }
                } else if k == t.wag.len() { text("+", x, y - 0.02, 0.07, "good"); text("30", x, y + 0.036, 0.034, "ink"); }
                continue;
            }
            if b.id == "speed" { if t.fast < 2 { draw_offer(b, "Faster engine", speed_price(t.fast), "button", this.b.coins >= speed_price(t.fast)); } else { draw_offer(b, "Fastest engine", (), "good", true); } continue; }
            draw_offer(b, switch b.id { "stops" => "Stops", "watch" => "Ride along", _ => "Give back" }, (), switch b.id { "stops" => "button", "watch" => "good", _ => "off" }, true);
        }
    } else if s.k == "trains" {
        title = if this.b.trains.len() == 0 { "No trains yet" } else if demo() { "Trains" } else { "Your trains" };
        for b in this.sheet_spots() {
            if b.id == "shut" { continue; }
            rect(b.x, b.y, b.w, b.h, 0.035, "faint");
            let x = b.x + b.w / 2.0;
            if b.id == "add" { text("+", x, b.y + 0.06, 0.09, "good"); text("New train", x, b.y + 0.13, 0.036, "ink"); continue; }
            let t = this.b.trains[parse_int(b.id.sub_string(1))];
            rect(x - 0.095, b.y + 0.018, 0.075, 0.075, 0.022, "t" + t.look); sign(train_sign(t.look), x - 0.083, b.y + 0.03, 0.051, 0.051, "light");
            goo(#{ x: x + 0.005, y: b.y + 0.018, size: 0.078, color: "g" + (t.look + 2) % 6, mood: if t.stuck { "dizzy" } else if t.st == "off" { "sleepy" } else if t.st == "wait" && t.waited > 4.0 { "worried" } else { "joy" }, loose: 0 });
            let words = if t.stuck { "Jam" } else if t.st == "off" { "Off the track" } else if t.st == "wait" && t.waited > 4.0 { "Waiting" } else { this.b.st[t.stops[t.next]].name };
            text(words, x, b.y + 0.13, fits(words, b.w - 0.03, 0.033), if t.stuck { "bad" } else { "ink" });
        }
    } else {
        let says = "";
        if s.k == "station" {
            let st = this.b.st[s.i]; title = st.name; let sort = sorts(st.k);
            text_left("Gives", 0.05, 1.245, 0.038, "soft"); icon(sort.gives, 0.2, 1.243, 0.062); text_left(many(sort.gives), 0.245, 1.245, 0.04, "ink");
            if sort.wants.len() == 1 { text_left("Wants", 0.5, 1.245, 0.038, "soft"); icon(sort.wants[0], 0.66, 1.243, 0.062); text_left(many(sort.wants[0]), 0.705, 1.245, 0.04, "ink"); }
            else if sort.wants.len() > 1 { text_left("Wants", 0.5, 1.245, 0.038, "soft"); for i in 0..sort.wants.len() { icon(sort.wants[i], 0.665 + i * 0.066, 1.243, 0.054); } }
            says = if is_town(st.k) { if !st.served { "Goos come once a train goes to another town" } else if st.line.len() > 10 { "It's crowded. More seats or trains would help" } else { "Size " + st.size + ". It grows with everything you bring" } } else if sort.wants.len() == 0 { st.have + " waiting for a truck" } else { st.store + " " + many(sort.wants[0]) + " to use, and " + st.have + " " + many(sort.gives) + " done" };
        } else if s.k == "track" { title = "Track"; says = if this.pass_at(s.q) != () { "Trains going both ways can pass at a passing place" } else { "A passing place needs three straight squares in a row" }; }
        else if s.k == "pass" { title = "Passing place"; says = "Trains keep to the right, and wait here for each other"; }
        else if s.k == "jam" { title = if this.b.jam.len() > 0 { "A jam" } else { "All clear" }; color = if this.b.jam.len() > 0 { "bad" } else { "good" }; says = if this.b.jam.len() > 0 { this.jam_words() } else { "Every train can go on" }; }
        else { title = this.b.name; }
        if s.k == "goal" {
            if (this.goal_now() ?? #{ k: "" }).k == "choose" { title = "Whose wish comes first?"; this.draw_wishes(); }
            else if this.b.free == true { let g = this.goal_now(); let w = this.goal_words(g); text(w, 0.5, 1.25, fits(w, 0.88, 0.05), "ink"); text(if g.who != () { "Pays " + counted(g.pay, "coin") + if g.gift != () { ", and " + gift_words(g.gift).to_lower() + " for 3 days" } else { "" } } else { "Pays " + counted(g.pay, "coin") + ". Something new opens with many of them" }, 0.5, 1.33, 0.034, "soft"); text("Your trains go on earning while you're away", 0.5, 1.39, 0.034, "soft"); }
            else {
                let on = this.stars_now();
                let words = ["Do all " + this.b.goals.len() + " goals (now on " + min(this.b.goal + 1, this.b.goals.len()) + ")", "Finish by day " + this.b.days, "Keep cheer at 75% or more"];
                for i in 0..3 { sign("star", 0.05, 1.202 + i * 0.076, 0.056, 0.056, if i > 0 && on[i] { "gold" } else { fade("off", 0.45) }); text_left(words[i], 0.125, 1.232 + i * 0.076, 0.041, "ink"); }
            }
        } else if says.len() > 44 { text_box(says, 0.05, if s.k == "station" { 1.295 } else { 1.21 }, 0.9, 0.13, 0.04, "ink"); }
        else { text(says, 0.5, if s.k == "station" { 1.36 } else { 1.3 }, fits(says, 0.9, 0.04), "ink"); }
        let list = this.offers();
        let boxes = this.sheet_spots();
        for i in 0..list.len() { if list[i][0].starts_with("wish") { continue; } draw_offer(boxes[i], list[i][1], list[i][2], if list[i][0] == "up" || list[i][0] == "drop" || list[i][0] == "restart" { "off" } else if list[i][0] == "lift" || list[i][0] == "new" { "good" } else { "button" }, list[i][3]); }
    }
    if title != "" { text_left(title, 0.05, 1.142, fits(title, 0.76, 0.055), color); }
    rect(0.87, 1.1, 0.085, 0.085, 0.042, "faint"); sign("cross", 0.888, 1.118, 0.049, 0.049, "ink");
}

fn draw_wishes() {
    let two = this.goal_now().two;
    for i in 0..2 {
        let g = two[i]; let b = wish_box(i); let a = this.asker(g.who);
        let d = if pressing("wish" + i) { 0.005 } else { 0.0 };
        rect(b.x + d, b.y + d, b.w - d * 2.0, b.h - d * 2.0, 0.045, "faint");
        goo_wearing(#{ name: "wish" + i, x: b.x + 0.025, y: b.y + 0.045, size: 0.115, color: a.color, mood: "happy" }, a.wears);
        let words = a.says; let what = this.goal_words(g);
        text_left(words, b.x + 0.165, b.y + 0.038, fits(words, 0.75, 0.037), "soft");
        text_left(what, b.x + 0.165, b.y + 0.091, fits(what, 0.75, 0.046), "ink");
        oval(b.x + 0.165, b.y + 0.124, 0.042, 0.042, "gold"); text_left("" + g.pay, b.x + 0.218, b.y + 0.147, 0.042, "ink");
        if g.gift != () { sign(if g.gift == "fast" { "bolt" } else { "heart" }, b.x + 0.38, b.y + 0.122, 0.046, 0.046, "build"); text_left(gift_words(g.gift) + " for 3 days", b.x + 0.435, b.y + 0.147, 0.038, "ink"); }
    }
}
fn draw_lines() {
    let map = this.way_map();
    draw_map_of(map);
    // A little train stands by the line you're on
    if this.b.free != true && this.b.n <= map.places.len() { let p = map.places[this.b.n - 1]; let x = p[0] + if p[0] > 0.7 { -0.14 } else { 0.14 }; lift(0.01); icon_train(x, p[1] - 0.075 + wave(3, 0) * 0.004, 0.13, "build", "gold"); lift(0); }
    let b = own_spot();
    draw_button(b, "Your Own Railway", "build", true);
}
