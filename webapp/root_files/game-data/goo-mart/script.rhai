// Goo Mart. The store is a map of squares, X to the right and Z toward the player. `things` has all that stands in it:
// #{ id, k: its kind, x, z: its top left square, t: which way it faces (quarter turns), g: its goods, n: how much is left, paid },
// and lay_out() works out `rows` (the map that's walked on), where goos stand at each thing (`by`), and the line of each till.
// `folk` has everybody: you first, then the crew, then shoppers, each with `st`, what they're doing:
//   a shopper is in (coming), seek (walking to `at`), take, join (on the way to the end of a line), line, or out, and has a list of [good, 0 to get, 1 got, 2 not there].
//   you and the crew are idle, fetch (to the stock room), carry (to a shelf), fill, or till, and a greeter stands at the door.
// An oven stands in the bakery, bakes by itself, and smells so good that goos notice it from farther off.
// What a store earns comes from where things stand: shoppers walk to all on their list until their feet hurt, and may
// pick up a treat they pass, more so when it goes with something they have.

fn theme() { #{ button: "button", panel: "panel", shade: "shade" } }

fn wide() { 24 }
fn deep() { 15 }
// The squares of each room: x, z, how wide, how deep. The stock room is always there
fn rooms() { content("rooms") }
fn kind(k) { content("kinds", k) }
fn good(g) { content("goods", g) }
fn is_treat(g) { good(g).treat ?? false }
fn good_list() { content("order") }
fn dock() { [15, 4] }

fn start(puzzle) {
    let game = #{
        day: 1, t: 0.0, coins: 90, goal: 0, love: 55.0, best: 0, mode: "open", card: false, open: ["shop"], things: [], ids: 1,
        folk: [], people: 0, jobs: [], rows: [], feet: [], came: 0, crowd: 10, next: 1.5, tick: 0.0, turn: 0, sights: [], tills: [], hands: 1, rest: (),
        earned: 0, was: 0, sold: #{}, said_all: #{}, extras: 0, rung: 0, fills: 0, extras_today: 0, theme: "", then: "", days: 0,
        cx: 12.0, cz: 8.3, far: 11.4, from: (), carry: (), pick: 0, watch: 0, crewing: false, fast: false, cur: [12, 9], aim: (), record: false, keys: false,
        note: "", note_time: 0.0, avg: 0.0, last_seen: (), away: (), talk: [], told: [], said: 0, version: 1, began: false, time: 0.0
    };
    for i in 0..wide() * deep() { game.feet.push(0); }
    game.put_out("shelf", 9, 6, 0, "bread", 3);
    game.put_out("stand", 13, 5, 0, "apples", 6);
    game.put_out("till", 13, 8, 0, "", 0);
    game.lay_out();
    game.folk = [worker("you", -1, 12.5, 7.5)];
    game.crowd = game.how_many();
    game
}

/* ---- What stands where ---- */

fn put_out(k, x, z, t, g, n) { this.things.push(#{ id: this.ids, k: k, x: x, z: z, t: t, g: g, n: n, paid: 0, by: [], sold: 0 }); this.ids += 1; }
fn size_of(k, t) { let s = kind(k); if t % 2 == 0 { [s.w, s.d] } else { [s.d, s.w] } }
fn cap(k) { kind(k).cap }
fn holds(k) { cap(k) > 0 }
fn middle(f) { let s = size_of(f.k, f.t); [f.x + s[0] / 2.0, f.z + s[1] / 2.0] }
fn thing(id) { this.things.place_of("id", id) }
fn thing_at(x, z) { for i in 0..this.things.len() { let f = this.things[i]; let s = size_of(f.k, f.t); if x >= f.x && x < f.x + s[0] && z >= f.z && z < f.z + s[1] { return i; } } -1 }
fn room_at(x, z) { for r in rooms() { if x >= r.x && x < r.x + r.w && z >= r.z && z < r.z + r.d { return r.id; } } "" }
fn is_floor(x, z) { let r = room_at(x, z); r != "" && this.open.contains(r) }
// Kept clear: inside the door, and in front of the stock room
fn kept(x, z) { (z == 11 && (x == 11 || x == 12)) || (x == 15 && z == 4) }
fn ways() { [[0, 1], [1, 0], [0, -1], [-1, 0]] }

// The map as lists of true for open, without the things but for one that's in someone's hand
fn squares(but) {
    let all = [];
    for z in 0..deep() { let row = []; for x in 0..wide() { row.push(z > 12 || (z == 12 && (x == 11 || x == 12)) || this.is_floor(x, z)); } all.push(row); }
    for f in this.things { if f.id == but { continue; } let s = size_of(f.k, f.t); for i in f.x..f.x + s[0] { for j in f.z..f.z + s[1] { all[j][i] = false; } } }
    all
}
// The squares that can be walked to from the door
fn reached(open) {
    let seen = [];
    for z in 0..deep() { let row = []; row.pad(wide(), false); seen.push(row); }
    let next = [[11, 12]];
    seen[12][11] = true;
    while next.len() > 0 {
        let at = next.pop();
        for w in ways() { let x = at[0] + w[0]; let z = at[1] + w[1]; if x >= 0 && z >= 0 && x < wide() && z < 13 && open[z][x] && !seen[z][x] { seen[z][x] = true; next.push([x, z]); } }
    }
    seen
}
// The squares goos can stand on at a thing: along its long sides, or else at its ends. For a till, the one behind it
fn beside(k, x, z, t, seen) {
    if k == "till" { let b = staff_square(x, z, t); return if b[1] >= 0 && b[0] >= 0 && b[0] < wide() && seen[b[1]][b[0]] { [b] } else { [] }; }
    let s = size_of(k, t);
    let long = []; let ends = [];
    for i in 0..s[0] { for j in [z - 1, z + s[1]] { if j >= 0 && j < 12 && seen[j][x + i] { if s[0] >= s[1] { long.push([x + i, j]); } else { ends.push([x + i, j]); } } } }
    for j in 0..s[1] { for i in [x - 1, x + s[0]] { if i >= 0 && i < wide() && seen[z + j][i] { if s[1] >= s[0] { long.push([i, z + j]); } else { ends.push([i, z + j]); } } } }
    if long.len() > 0 { long } else { ends }
}
fn staff_square(x, z, t) { switch t % 4 { 0 => [x, z - 1], 1 => [x - 1, z + 1], 2 => [x + 1, z + 1], _ => [x + 1, z] } }
fn front_square(x, z, t) { switch t % 4 { 0 => [x, z + 1], 1 => [x + 1, z + 1], 2 => [x + 1, z - 1], _ => [x - 1, z] } }

// Why a thing can't stand somewhere, or ""
fn why_not(id, k, x, z, t) {
    let s = size_of(k, t);
    if k == "oven" { for i in x..x + s[0] { for j in z..z + s[1] { if room_at(i, j) != "bakery" { return "An oven goes in the bakery"; } } } }
    let open = this.squares(id);
    for i in x..x + s[0] { for j in z..z + s[1] {
        if i < 0 || j < 0 || i >= wide() || j > 11 || !this.is_floor(i, j) { return "That's outside the store"; }
        if kept(i, j) { return if j == 11 { "The door has to stay clear" } else { "The stock room needs its door" }; }
        if !open[j][i] { return "Something stands there"; }
        open[j][i] = false;
    } }
    let seen = this.reached(open);
    if !seen[4][15] { return "Nobody could get to the stock room"; }
    if beside(k, x, z, t, seen).len() == 0 { return if k == "till" { "Somebody has to fit behind the till" } else { "Nobody could get to it there" }; }
    if k == "till" { let a = front_square(x, z, t); if a[0] < 0 || a[1] < 0 || a[0] >= wide() || !seen[a[1]][a[0]] { return "There's no room for a line there"; }
        // (A line that began behind another till would stand on whoever minds it)
        let b = staff_square(x, z, t);
        for f in this.things { if f.k == "till" && f.id != id && (staff_square(f.x, f.z, f.t) == a || front_square(f.x, f.z, f.t) == b) { return "One till's line would stand behind the other"; } } }
    for f in this.things {
        if f.id == id { continue; }
        if beside(f.k, f.x, f.z, f.t, seen).len() == 0 { return "That would close off the " + this.name_of(f); }
        if f.k == "till" { let a = front_square(f.x, f.z, f.t); if !seen[a[1]][a[0]] { return "That would block the till"; } }
    }
    ""
}
fn name_of(f) { if f.g != "" { good(f.g).name.to_lower() } else { kind(f.k).name.to_lower() } }

fn lay_out() {
    let open = this.squares(-1);
    let seen = this.reached(open);
    let taken = [[11, 11], [12, 11]];
    for i in 0..this.things.len() {
        let f = this.things[i];
        this.things[i].by = beside(f.k, f.x, f.z, f.t, seen);
        if f.k == "till" { taken.push(this.things[i].by[0]); }
    }
    // A line goes straight on from its till, and turns where it has to
    for i in 0..this.things.len() {
        let f = this.things[i];
        if f.k != "till" { continue; }
        let at = front_square(f.x, f.z, f.t); let way = ways()[f.t % 4];
        let line = [at]; taken.push(at);
        while line.len() < 12 {
            let found = ();
            for w in [way, [way[1], way[0]], [-way[1], -way[0]]] { let to = [at[0] + w[0], at[1] + w[1]]; if to[0] >= 0 && to[1] >= 0 && to[0] < wide() && to[1] < 12 && seen[to[1]][to[0]] && !taken.contains(to) { found = to; way = w; break; } }
            // (Where it can go on neither way, whoever comes next stands on the closest free square)
            if found == () { let least = 2.3; for z in max(at[1] - 2, 0)..min(at[1] + 3, 12) { for x in max(at[0] - 2, 0)..min(at[0] + 3, wide()) { let d = distance(x, z, at[0], at[1]); if d < least && seen[z][x] && !taken.contains([x, z]) { least = d; found = [x, z]; } } } }
            if found == () { break; }
            at = found; line.push(at); taken.push(at);
        }
        this.things[i].line = line;
        if f.queue == () { this.things[i].queue = []; this.things[i].scan = 0.0; }
    }
    this.sights = []; this.tills = [];
    for i in 0..this.things.len() {
        let f = this.things[i];
        if f.k == "till" { this.tills.push(i); }
        if f.g != "" { let z = size_of(f.k, f.t); let far = if f.k == "oven" { 2.6 } else { 0.95 }; this.sights.push([f.id, f.x - far, f.x + z[0] + far, f.z - far, f.z + z[1] + far, f.g, good(f.g).pull * (if this.mate_by(i) != () { 1.0 } else { 0.15 }) * (if this.near_plant(middle(f)) { 1.35 } else { 1.0 })]); }
    }
    this.rows = [];
    for row in open { let words = ""; for one in row { words += if one { "." } else { "#" }; } this.rows.push(words); }
    // Where you wait when there's nothing to do: out of every line, in front of nothing, and not in a narrow aisle
    for f in this.things { for b in f.by { taken.push(b); } }
    let least = 99.0; for z in 4..11 { for x in 8..16 { if !seen[z][x] || kept(x, z) || taken.contains([x, z]) { continue; } let d = distance(x, z, 12.0, 6.5); for w in ways() { if !seen[z + w[1]][x + w[0]] { d += 2.0; } } if d < least { least = d; this.rest = [x + 0.5, z + 0.5]; } } }
    // Whoever stands where something is now steps aside, and what they were on their way to may have moved
    for i in 0..this.folk.len() {
        let f = this.folk[i];
        let x = limit(f.x.floor().to_int(), 0, wide() - 1); let z = limit(f.z.floor().to_int(), 0, deep() - 1);
        if !open[z][x] || (z < 12 && !seen[z][x]) { let to = places_near(this.rows, 12.0, 10.5, 1 + i % 5, 0.7); if to.len() > 0 { this.folk[i].x = to[-1][0]; this.folk[i].z = to[-1][1]; } }
        switch f.st {
            "seek" => { this.choose(i); }
            "carry" | "fetch" | "fill" => { this.folk[i].st = "idle"; this.folk[i].to = (); this.folk[i].at = 0; }
            "till" => { this.folk[i].to = (); if this.thing(f.at) < 0 { this.folk[i].st = "idle"; this.folk[i].at = 0; } }
            "join" => { this.join_line(i); }
            "line" => { if this.thing(f.at) < 0 { this.join_line(i); } }
            _ => {}
        }
    }
}

/* ---- Goods, and what shoppers want ---- */

fn unlocked(g) { let c = good(g); c.from <= this.goal && (c.on != "oven" || this.open.contains("bakery")) }
fn on_show(g) { for f in this.things { if f.g == g { return true; } } false }
fn kinds_out() { let n = 0; for g in good_list() { if this.on_show(g) { n += 1; } } n }
fn day_theme(id) { for t in content("themes") { if t.id == id { return t; } } () }
fn how_many() {
    let n = (6.0 + this.kinds_out() * 4.0 + (this.open.len() - 1) * 5.0) * (0.45 + this.love / 100.0);
    let th = day_theme(this.theme);
    if th != () { n *= th.crowd; }
    limit(n.to_int(), 8, 76)
}
fn new_list() {
    let all = []; let sum = 0.0;
    let th = day_theme(this.theme);
    for g in good_list() {
        if !this.unlocked(g) { continue; }
        // (What isn't out yet is asked for now and then, so somebody says so)
        let w = good(g).need * if this.on_show(g) { 1.0 } else { 0.18 };
        if th != () && th.wants.contains(g) { w *= 3.5; }
        all.push([g, w]); sum += w;
    }
    let n = min(1 + random(min(2 + all.len() / 3, 4)), all.len());
    let list = [];
    while list.len() < n {
        let at = random() * sum;
        for i in 0..all.len() { at -= all[i][1]; if at <= 0.0 || i == all.len() - 1 { list.push([all[i][0], 0]); sum -= all[i][1]; all.remove(i); break; } }
    }
    list
}

fn worker(role, who, x, z) { #{ id: -1 - who, role: role, who: who, x: x, z: z, to: (), pace: 4.6, size: 0.6, near: 0.2, turn: 0.0, st: "idle", at: 0, t: 0.0, load: 0, held_up: 0.0 } }
// How many of `folk` work here: they come before the shoppers. (Counted again only when what's kept is no longer so)
fn workers() { let n = this.hands ?? 0; if n > 0 && n <= this.folk.len() && this.folk[n - 1].role != () && (n == this.folk.len() || this.folk[n].role == ()) { n } else { this.count_hands() } }
fn count_hands() { let n = 0; while n < this.folk.len() && this.folk[n].role != () { n += 1; } n }
fn crew_of(role) { let n = 0; for i in 0..this.workers() { if this.folk[i].role == role { n += 1; } } n }

fn new_shopper() {
    this.people += 1; this.came += 1;
    let left = random(2) == 0;
    let list = this.new_list();
    this.folk.push(#{ id: this.people, look: random(9973), x: if left { 0.5 } else { 23.5 }, z: 13.9 + random() * 0.9, to: [11.4, 11.5], pace: 1.9 + random() * 0.6, size: 0.74, near: 0.3, firm: false, turn: 0.0, held_up: 0.0,
        st: "in", at: 0, t: 0.0, list: list, bag: [], seen: [], legs: 16.0 + random() * 12.0, gone: 0.0, extra: 0, feet: 0.0, hap: 62.0, why: "", tight: 0, wish: list[0][0], wish_t: 2.6, wish_how: "" });
}
fn wishes(i, g, how, long) { this.folk[i].wish = g; this.folk[i].wish_how = how; this.folk[i].wish_t = long; }
fn feel(i, much) { this.folk[i].hap = limit(this.folk[i].hap + much, 0.0, 100.0); }
// What they'll say about the store: the worst that happened, or what was best
fn gripe(i, why) { if this.folk[i].why == "" { this.folk[i].why = why; } }

// The closest square to stand on at a thing
fn stand_by(f, x, z) { let best = f.by[0]; let least = 99.0; for b in f.by { let d = distance(b[0] + 0.5, b[1] + 0.5, x, z); if d < least { least = d; best = b; } } [best[0] + 0.5, best[1] + 0.5] }

// Where to next: the closest thing on the list, then a till
fn choose(i) {
    let f = this.folk[i];
    if f.gone > f.legs { let left = false; for one in f.list { if one[1] == 0 { left = true; } } if left { this.gripe(i, "far"); this.feel(i, -14.0); this.join_line(i); return; } }
    let best = -1; let least = 999.0; let which = -1;
    for k in 0..f.list.len() {
        if f.list[k][1] != 0 { continue; }
        let found = false;
        for n in 0..this.things.len() {
            let s = this.things[n];
            if s.g != f.list[k][0] || s.by.len() == 0 { continue; }
            found = true;
            let m = middle(s);
            let d = distance(m[0], m[1], f.x, f.z) + if s.n == 0 { 30.0 } else { 0.0 };
            if d < least { least = d; best = n; which = k; }
        }
        if !found { this.folk[i].list[k][1] = 2; this.gripe(i, "none " + f.list[k][0]); this.feel(i, -9.0); this.wishes(i, f.list[k][0], "none", 2.4); }
    }
    if best < 0 { this.join_line(i); return; }
    this.seek(i, best);
}
fn seek(i, n) { let f = this.folk[i]; this.folk[i].st = "seek"; this.folk[i].at = this.things[n].id; this.folk[i].to = this.stand_by(this.things[n], f.x, f.z); }

fn leave(i) { this.folk[i].st = "out"; this.folk[i].at = 0; this.folk[i].firm = false; this.folk[i].to = [12.6, 13.1]; }
fn join_line(i) {
    if this.folk[i].bag.len() == 0 { this.speak(i); this.leave(i); return; }
    let best = -1; let least = 99.0;
    for n in 0..this.things.len() {
        let f = this.things[n];
        if f.k != "till" { continue; }
        // (A till that nobody minds seems longer)
        let coming = 0; for k in this.workers()..this.folk.len() { if this.folk[k].st == "join" && this.folk[k].at == f.id && k != i { coming += 1; } }
        let d = (f.queue.len() + coming) * 1.6 + distance(f.x, f.z, this.folk[i].x, this.folk[i].z) * 0.25 + if this.minded(f.id) { 0.0 } else { 3.0 };
        if d < least { least = d; best = n; }
    }
    if best < 0 { this.speak(i); this.leave(i); return; }
    this.folk[i].st = "join"; this.folk[i].at = this.things[best].id; this.folk[i].t = 0.0; this.folk[i].to = this.line_end(best);
}
// Whoever comes to the end of a line first is next in it, so nobody has to pass anybody
fn line_end(n) { let line = this.things[n].line; let at = line[min(this.things[n].queue.len(), line.len() - 1)]; [at[0] + 0.5, at[1] + 0.5] }
fn minded(id) { for i in 0..this.workers() { if this.folk[i].st == "till" && this.folk[i].at == id { return true; } } false }

// On the way out: everybody has something to say, which is what decides who comes tomorrow
fn speak(i) {
    let f = this.folk[i];
    let whole = true;
    for one in f.list { if one[1] != 1 { whole = false; } }
    if whole { this.feel(i, 16.0); this.gripe(i, if f.extra > 0 { "extra" } else { "nice" }); }
    let why = this.folk[i].why; if why == "" { why = "nice"; this.folk[i].why = why; }
    this.said_all[why] = (this.said_all[why] ?? 0) + 1;
    this.love += (this.folk[i].hap - this.love) * 0.035;
    this.folk[i].wish = ""; this.folk[i].wish_how = if this.folk[i].hap > 72.0 { "love" } else if this.folk[i].hap < 40.0 { "sad" } else { "" }; this.folk[i].wish_t = 2.4;
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    this.time += seconds;
    if !this.began { this.began = true; this.tell("start"); }
    this.note_frame(seconds);
    this.welcome_back();
    if this.pinch() || this.talk_frame(seconds) || this.away != () { return true; }
    if this.aim != () {
        let part = min(seconds * 7.0, 1.0);
        this.cx += (this.aim[0] - this.cx) * part; this.cz += (this.aim[1] - this.cz) * part; this.far += (this.aim[2] - this.far) * part;
        if abs(this.aim[0] - this.cx) + abs(this.aim[1] - this.cz) + abs(this.aim[2] - this.far) < 0.03 { this.aim = (); }
    }
    if this.mode == "plan" || this.card || this.crewing { return true; }
    for n in 0..if this.fast { 2 } else { 1 } { this.go_by(seconds); if this.card { break; } }
    true
}

fn go_by(seconds) {
    this.t += seconds / setting("day_seconds");
    if this.t < 0.96 && this.came < this.crowd {
        this.next -= seconds;
        if this.next <= 0.0 && this.folk.len() < 34 {
            this.new_shopper();
            // (They come thickest around noon)
            this.next = setting("day_seconds") * 0.9 / this.crowd * (0.45 + random() * 0.6) * (1.55 - sin(limit(this.t, 0.0, 1.0) * 3.1416) * 0.75);
        }
    }
    this.folk.walk(this.rows, seconds);
    let n = this.workers();
    // (The crew and the tills have one moment, the shoppers the next, and each of them twice the time)
    this.turn = (this.turn + 1) % 8;
    let crew = this.turn % 2 == 0;
    if crew { for i in 0..n { this.work(i, seconds * 2.0); } }
    this.tick += seconds;
    let look = this.tick > 0.25; if look { this.tick -= 0.25; }
    if look { this.bake(0.25); }
    if look || crew { for i in this.tills { if look { this.line_up(i); } if crew { this.run_till(i, seconds * 2.0); } } }
    let i = this.folk.len() - 1;
    if !crew { while i >= n { this.shop(i, seconds * 2.0); if this.folk[i].st == "gone" { this.folk.remove(i); } i -= 1; } }
    // (Those who look around take turns, so no one frame has them all)
    this.look_around(this.workers(), seconds * 8.0);
    if look { this.check_goal(); }
    if this.t >= 1.0 && this.folk.len() == n { this.end_day(); }
}

// (A shopper has a lot to them, so this reads only what it needs rather than a copy of them all)
fn shop(i, seconds) {
    if this.folk[i].wish_t > 0.0 { this.folk[i].wish_t -= seconds; }
    let there = this.folk[i].to == ();
    switch this.folk[i].st {
        "in" => { if there { if this.greeted() { this.folk[i].legs += 9.0; this.feel(i, 8.0); this.wishes(i, "", "love", 1.4); } this.choose(i); } }
        "seek" => { if there { this.folk[i].st = "take"; this.folk[i].t = 0.55; let n = this.thing(this.folk[i].at); if n >= 0 { this.face(i, middle(this.things[n])); } } }
        "take" => { this.folk[i].t -= seconds; if this.folk[i].t <= 0.0 { this.take(i); } }
        "join" => {
            let n = this.thing(this.folk[i].at); if n < 0 { this.join_line(i); return; }
            let end = this.line_end(n);
            if there || distance(this.folk[i].x, this.folk[i].z, end[0], end[1]) < 0.7 { this.things[n].queue.push(this.folk[i].id); this.folk[i].st = "line"; this.folk[i].t = 0.0; this.folk[i].to = end; }
            else if abs(this.folk[i].to[0] - end[0]) + abs(this.folk[i].to[1] - end[1]) > 0.1 { this.folk[i].to = end; }
        }
        "line" => {
            this.folk[i].t += seconds;
            let long = this.folk[i].t;
            if long > 15.0 && !this.calm_at(this.folk[i].at) { this.feel(i, -1.3 * seconds); if long > 20.0 { this.gripe(i, "line"); } }
            // (Nobody waits forever, but they go without what they had)
            if long > 75.0 { let n = this.thing(this.folk[i].at); let id = this.folk[i].id; if n >= 0 { this.things[n].queue = this.things[n].queue.filter(|one| one != id); } this.folk[i].bag = []; this.speak(i); this.leave(i); }
        }
        // (In at one side of the door and out at the other)
        "out" => { if there { if this.folk[i].z < 12.8 { this.folk[i].to = [if random(2) == 0 { 0.4 } else { 23.6 }, 13.9 + random() * 0.9]; } else { this.folk[i].st = "gone"; } } }
        _ => {}
    }
}
fn greeted() { for i in 1..this.workers() { if this.folk[i].role == "greet" { return this.folk[i].to == () && this.folk[i].st == "greet"; } } false }
fn face(i, at) { let x = at[0] - this.folk[i].x; let z = at[1] - this.folk[i].z; if abs(x) + abs(z) > 0.2 { this.folk[i].turn = turn_to(x, z); } }
fn turn_to(x, z) { to_degrees(atan(x * 1.0, z * 1.0)) }

fn take(i) {
    let f = this.folk[i];
    let n = this.thing(f.at);
    if n < 0 { this.choose(i); return; }
    let g = this.things[n].g;
    let k = -1; for j in 0..f.list.len() { if f.list[j][0] == g { k = j; } }
    if this.things[n].n > 0 {
        this.things[n].n -= 1; this.things[n].sold += 1;
        this.folk[i].bag.push(g);
        if k >= 0 { this.folk[i].list[k][1] = 1; this.feel(i, 5.0); } else { this.folk[i].extra += 1; this.extras += 1; this.extras_today += 1; this.feel(i, 5.0); this.wishes(i, g, "extra", 1.7); }
    } else if k >= 0 { this.folk[i].list[k][1] = 2; this.feel(i, -10.0); this.gripe(i, "empty " + g); this.wishes(i, g, "none", 2.2); }
    this.choose(i);
}

// An oven makes one more every few seconds, until it's full
fn bake(seconds) {
    for n in 0..this.things.len() {
        if this.things[n].k != "oven" || this.things[n].n >= cap("oven") { continue; }
        let t = (this.things[n].bake ?? 0.0) + seconds;
        if t >= setting("bake_seconds") { t = 0.0; this.things[n].n += 1; }
        this.things[n].bake = t;
    }
}

// An eighth of them at a time: what's in sight, how crowded it is, and where everybody walks
fn look_around(first, seconds) {
    let i = first + this.turn;
    while i < this.folk.len() {
        let st = this.folk[i].st;
        if this.folk[i].z < 12.0 && (st == "seek" || st == "join" || st == "line" || st == "in") {
            let f = this.folk[i];
            this.folk[i].feet = f.feet + seconds;
            if f.st != "line" && f.feet > 0.25 {
                this.folk[i].feet = 0.0;
                if f.held_up < 0.1 { this.folk[i].gone = f.gone + f.pace * f.feet; }
                let at = f.z.floor().to_int() * wide() + f.x.floor().to_int();
                this.feet[at] = this.feet[at] + 1;
                if f.st == "seek" {
                    let close = -1;
                    for k in first..this.folk.len() { if abs(this.folk[k].x - f.x) < 0.9 && abs(this.folk[k].z - f.z) < 0.9 { close += 1; } }
                    if close > 2 { this.folk[i].tight = f.tight + 1; this.feel(i, -0.8); if f.tight > 9 { this.gripe(i, "tight"); } }
                }
            }
            if f.st != "in" && f.extra < 4 && f.hap > 30.0 { this.notice(i, f); }
        }
        i += 8;
    }
}
// Something right beside where they walk that isn't on their list may still come along, far more so when it stands side by
// side with what it goes with. Each thing is looked at once. `sights` has [id, left, right, back, front, its goods, how
// likely it is to come along] of all there is
fn notice(i, f) {
    for s in this.sights {
        if f.x < s[1] || f.x > s[2] || f.z < s[3] || f.z > s[4] || s[0] == f.at || f.seen.contains(s[0]) { continue; }
        let n = this.thing(s[0]);
        if n < 0 || this.things[n].n == 0 { continue; }
        this.folk[i].seen.push(s[0]);
        let g = s[5];
        let on = f.bag.contains(g);
        for one in f.list { if one[0] == g { on = true; } }
        if on { continue; }
        if random() > s[6] { continue; }
        if f.st == "line" || f.st == "join" { this.things[n].n -= 1; this.things[n].sold += 1; this.folk[i].bag.push(g); this.folk[i].extra += 1; this.extras += 1; this.extras_today += 1; this.feel(i, 4.0); this.wishes(i, g, "extra", 1.7); return; }
        this.seek(i, n);
        return;
    }
}
// Where a thing touches one with what its goods go with, as a place on the floor, or ()
fn mate_by(n) {
    let a = this.things[n]; if a.g == "" { return (); }
    let mate = good(a.g).mate; let s = size_of(a.k, a.t);
    for b in this.things {
        if b.g != mate { continue; }
        let z = size_of(b.k, b.t);
        let wide = min(a.x + s[0], b.x + z[0]) - max(a.x, b.x); let deep = min(a.z + s[1], b.z + z[1]) - max(a.z, b.z);
        if (wide == 0 && deep > 0) || (deep == 0 && wide > 0) { return [max(a.x, b.x) + wide / 2.0, max(a.z, b.z) + deep / 2.0]; }
    }
    ()
}
fn near_plant(m) { for f in this.things { if f.k == "plant" && distance(f.x + 0.5, f.z + 0.5, m[0], m[1]) < 2.3 { return true; } } false }

/* ---- Tills ---- */

fn who_minds(id) { for i in 0..this.workers() { if this.folk[i].st == "till" && this.folk[i].at == id && this.folk[i].to == () { return i; } } -1 }
fn skill(f) { if f.who < 0 { "" } else { content("crew", f.who).id } }
fn calm_at(id) { let n = this.who_minds(id); n >= 0 && skill(this.folk[n]) == "ollie" }
fn line_up(n) {
    // Everybody moves up, one to a square. Those who stand still in it aren't pushed about by those who pass
    let line = this.things[n].line; let last = line.len() - 1;
    for k in 0..this.things[n].queue.len() {
        let i = this.folk.place_of("id", this.things[n].queue[k]);
        if i < 0 { this.things[n].queue.remove(k); return; }
        let at = line[min(k, last)]; let x = at[0] + 0.5; let z = at[1] + 0.5;
        let to = this.folk[i].to;
        if distance(this.folk[i].x, this.folk[i].z, x, z) > 0.34 { if to == () || abs(to[0] - x) + abs(to[1] - z) > 0.1 { this.folk[i].to = [x, z]; this.folk[i].firm = false; } }
        else if to == () { this.folk[i].firm = true; this.face(i, if k == 0 { middle(this.things[n]) } else { let b = line[min(k - 1, last)]; [b[0] + 0.5, b[1] + 0.5] }); }
    }
}
fn run_till(n, seconds) {
    if this.things[n].queue.len() == 0 { return; }
    let by = this.who_minds(this.things[n].id);
    if by < 0 { return; }
    let f = this.things[n];
    let i = this.folk.place_of("id", f.queue[0]);
    let at = f.line[0];
    if distance(this.folk[i].x, this.folk[i].z, at[0] + 0.5, at[1] + 0.5) > 0.75 { return; }
    let how = skill(this.folk[by]);
    let each = switch how { "" => 0.34, "penny" => 0.34, _ => 0.5 };
    this.things[n].scan = f.scan + seconds;
    if this.things[n].scan < 0.5 + each * this.folk[i].bag.len() { return; }
    this.things[n].scan = 0.0;
    // Somebody at the till may think of one thing more
    if how == "twill" && random(3) == 0 { let more = this.till_treat(); if more >= 0 { let g = this.things[more].g; this.things[more].n -= 1; this.things[more].sold += 1; this.folk[i].bag.push(g); this.folk[i].extra += 1; this.extras += 1; this.extras_today += 1; this.wishes(i, g, "extra", 1.7); } }
    let coins = 0;
    for g in this.folk[i].bag { coins += good(g).price; this.sold[g] = (this.sold[g] ?? 0) + 1; }
    this.coins += coins; this.earned += coins; this.rung += 1;
    this.things[n].queue.remove(0);
    let m = middle(f);
    this.look(); this.seen_rise("+" + coins, m[0], 1.5, m[1], 0.055, "gold");
    sound(if by == 0 || random(3) == 0 { "coins" } else { "tap" });
    this.speak(i); this.leave(i);
}
fn till_treat() { let all = []; for n in 0..this.things.len() { let f = this.things[n]; if f.g != "" && f.n > 0 && is_treat(f.g) { all.push(n); } } if all.len() == 0 { -1 } else { pick(all) } }
fn seen_rise(words, x, y, z, size, color) { let at = on_screen(x, y, z); if this.clear_at(at) { rise(words, at.x, at.y, size, color); } }

/* ---- You, and the crew ---- */

fn wants_stock(least) {
    // The emptiest thing that nobody is seeing to
    let best = -1; let low = least;
    for n in 0..this.things.len() {
        let f = this.things[n];
        if f.g == "" || f.k == "oven" { continue; }
        let part = f.n * 1.0 / cap(f.k);
        if part >= low { continue; }
        let seen_to = false;
        for i in 0..this.workers() { if this.folk[i].at == f.id && this.folk[i].st != "till" { seen_to = true; } }
        if !seen_to { low = part; best = n; }
    }
    best
}
fn fill_up(n, much) {
    let f = this.things[n]; let room = cap(f.k) - f.n; let put = min(much, room);
    this.things[n].n += put; this.fills += 1;
    let m = middle(f);
    this.look(); let at = on_screen(m[0], 0.9, m[1]);
    if this.clear_at(at) { burst(at.x, at.y, good(f.g).color, 9); }
    put
}
fn work(i, seconds) {
    if this.folk[i].to != () { return; }
    let f = this.folk[i];
    if f.role == "you" {
        switch f.st {
            "carry" => { this.folk[i].st = "fill"; this.folk[i].t = 0.35; }
            "fill" => { this.folk[i].t = f.t - seconds; if f.t <= seconds { let n = this.thing(f.at); if n >= 0 { this.fill_up(n, 99); sound("fill"); } this.folk[i].st = "idle"; this.folk[i].at = 0; } }
            "till" => { let n = this.thing(f.at); if n < 0 { this.folk[i].st = "idle"; return; } this.folk[i].turn = turn_to(middle(this.things[n])[0] - f.x, middle(this.things[n])[1] - f.z); if (this.jobs.len() > 0 && this.things[n].scan == 0.0) || this.cashier_for(f.at) { this.folk[i].st = "idle"; this.folk[i].at = 0; } }
            _ => {}
        }
        if this.folk[i].st == "idle" && this.jobs.len() > 0 {
            let id = this.jobs.remove(0);
            let n = this.thing(id);
            if n < 0 { return; }
            this.folk[i].at = id; this.folk[i].st = if this.things[n].k == "till" { "till" } else { "carry" };
            this.folk[i].to = this.stand_by(this.things[n], f.x, f.z);
        } else if this.folk[i].st == "idle" && this.rest != () && distance(f.x, f.z, this.rest[0], this.rest[1]) > 0.6 { this.folk[i].to = this.rest; }
        return;
    }
    if f.role == "cash" {
        let mine = this.till_of(i);
        if mine < 0 { this.folk[i].st = "idle"; return; }
        let t = this.things[mine]; let at = t.by[0];
        if f.at != t.id || distance(f.x, f.z, at[0] + 0.5, at[1] + 0.5) > 0.5 { this.folk[i].at = t.id; this.folk[i].st = "till"; this.folk[i].to = [at[0] + 0.5, at[1] + 0.5]; return; }
        this.folk[i].st = "till"; this.folk[i].turn = turn_to(middle(t)[0] - f.x, middle(t)[1] - f.z);
        return;
    }
    if f.role == "greet" {
        if distance(f.x, f.z, 10.3, 13.3) > 0.5 { this.folk[i].st = "walk"; this.folk[i].firm = false; this.folk[i].to = [10.3, 13.3]; return; }
        this.folk[i].st = "greet"; this.folk[i].firm = true; this.folk[i].turn = 40.0 + wave(3.0, 0) * 25.0;
        return;
    }
    // A stocker goes to the stock room, picks up a box, and takes it to what's emptiest
    let how = skill(f);
    switch f.st {
        // (They wait by the stock room, out of the way)
        "idle" => { this.folk[i].t = f.t - seconds; if f.t > 0.0 { return; } this.folk[i].t = 0.4; let n = this.wants_stock(if how == "nell" { 0.85 } else { 0.5 }); if n >= 0 { this.folk[i].at = this.things[n].id; if f.load > 0 { this.folk[i].st = "carry"; this.folk[i].to = this.stand_by(this.things[n], f.x, f.z); } else { this.folk[i].st = "fetch"; this.folk[i].to = [15.5, 4.5]; } } else if abs(f.x - 15.5) + abs(f.z - 4.5) > 2.0 { let near = places_near(this.rows, 15.5, 4.5, i + 1, 0.95); if near.len() > 0 { this.folk[i].to = near[-1]; } } }
        "fetch" => { this.folk[i].load = if how == "bobbin" { 24 } else { 12 }; let n = this.thing(f.at); if n < 0 { this.folk[i].st = "idle"; return; } this.folk[i].st = "carry"; this.folk[i].to = this.stand_by(this.things[n], f.x, f.z); }
        "carry" => { this.folk[i].st = "fill"; this.folk[i].t = 0.7; }
        "fill" => { this.folk[i].t = f.t - seconds; if f.t <= seconds { let n = this.thing(f.at); if n >= 0 { this.folk[i].load = max(f.load - this.fill_up(n, f.load), 0); if how != "bobbin" { this.folk[i].load = 0; } } this.folk[i].st = "idle"; this.folk[i].at = 0; } }
        _ => { this.folk[i].st = "idle"; }
    }
}
// The first cashier has the first till, and the second the next
fn till_of(i) { let k = 0; for j in 0..i { if this.folk[j].role == "cash" { k += 1; } } for n in 0..this.things.len() { if this.things[n].k == "till" { if k == 0 { return n; } k -= 1; } } -1 }
fn cashier_for(id) { for i in 1..this.workers() { if this.folk[i].role == "cash" { let n = this.till_of(i); if n >= 0 && this.things[n].id == id { return true; } } } false }

fn send_you(id) { if !this.jobs.contains(id) && !(this.folk[0].at == id && this.folk[0].st != "idle") { this.jobs.push(id); sound("tap"); } }

fn hire_cost(c) { (c.cost * [1.0, 2.2][min(this.crew_of(c.role), 1)]).to_int() }
fn hired(n) { for i in 1..this.workers() { if this.folk[i].who == n { return i; } } -1 }
fn hire(n) {
    let c = content("crew", n);
    let i = this.hired(n);
    // Somebody who's sent home gives back what they cost, so trying another is free
    if i > 0 { this.coins += this.folk[i].paid; this.folk.remove(i); this.hands = this.count_hands(); sound("off"); this.say_so(c.name + " takes a break"); return; }
    if this.goal < c.from { sound("no"); return; }
    if this.crew_of(c.role) > 1 { sound("no"); this.say_so("Two is plenty. Send one home first"); return; }
    let cost = this.hire_cost(c);
    if !this.spend(cost) { return; }
    let w = worker(c.role, n, 15.5, 4.5); w.paid = cost; w.pace = if c.id == "zip" { 4.8 } else { 3.0 };
    this.folk.insert(this.workers(), w); this.hands = this.count_hands();
    sound("goal"); this.say_so(c.name + " starts right away!");
}

/* ---- Days ---- */

fn end_day() {
    this.card = true; this.watch = 0;
    this.days += 1;
    this.avg = if this.days == 1 { this.earned * 1.0 } else { this.avg * 0.6 + this.earned * 0.4 };
    this.record = this.earned > this.best && this.day > 1;
    this.best = max(this.best, this.earned);
    this.then = "";
    if this.day > 1 && random(4) > 0 { let all = []; for t in content("themes") { let n = 0; for g in t.wants { if this.unlocked(g) { n += 1; } } if n == t.wants.len() && t.id != this.theme { all.push(t.id); } } if all.len() > 0 { this.then = pick(all); } }
    this.check_goal();
    sound("new");
}
fn next_day() {
    this.card = false; this.day += 1; this.t = 0.0; this.next = 0.8; this.came = 0;
    this.was = this.earned; this.earned = 0; this.extras_today = 0; this.said_all = #{}; this.sold = #{};
    for i in 0..this.things.len() { this.things[i].sold = 0; }
    for i in 0..this.feet.len() { this.feet[i] = this.feet[i] / 3; }
    this.theme = this.then; this.then = "";
    this.crowd = this.how_many(); this.lay_out();
    if this.theme != "" { let t = day_theme(this.theme); this.say_so(t.name + "!"); }
    sound("door");
}

/* ---- Goals ---- */

fn goal_now() {
    let all = content("goals");
    if this.goal < all.len() { return all[this.goal]; }
    // After the last one there's always a better day to have
    let k = this.goal - all.len();
    let n = (all[-1].n * 1.0); for i in 0..k + 1 { n *= 1.12; }
    #{ what: "day", n: (n / 50.0).round().to_int() * 50, says: "Make " + short((n / 50.0).round().to_int() * 50) + " coins in a day", pay: 300 + k * 50 }
}
fn goal_at(g) {
    switch g.what {
        "fill" => this.fills, "rung" => this.rung, "day" => this.earned, "extras" => this.extras, "love" => this.love.to_int(),
        "kinds" => this.kinds_out(), "rooms" => this.open.len() - 1, "crew" => this.workers() - 1,
        "have" => { let n = 0; for f in this.things { if f.k == g.k { n += 1; } } n }
        "role" => this.crew_of(g.k),
        "beside" => { let n = 0; for i in 0..this.things.len() { if this.mate_by(i) != () { n = 1; } } n }
        _ => 0
    }
}
fn check_goal() {
    let g = this.goal_now();
    if this.goal_at(g) < g.n { return; }
    this.goal += 1; this.coins += g.pay;
    sound("goal"); fireworks(["gold", "good", "button", "rose"], 0.3);
    let words = "Done! +" + g.pay + " coins";
    let more = [];
    for id in good_list() { if good(id).from == this.goal { more.push(good(id).name.to_lower()); } }
    if more.len() > 0 { words = "You can sell " + more[0] + (if more.len() > 1 { " and " + more[1] } else { "" }) + " now!"; }
    this.say_so(words);
    if g.tale != () { this.tell(g.tale); }
    if this.goal == content("goals").len() { this.tell("all"); }
}

/* ---- Planning ---- */

fn price_of(k) { let n = 0; for f in this.things { if f.k == k { n += 1; } } (kind(k).cost * (1.0 + max(n - 1, 0) * 0.12)).to_int() }
fn plan_on() { this.mode = "plan"; this.pick = 0; this.watch = 0; this.crewing = false; this.carry = (); this.from = (); this.tell("plan"); }
fn plan_off() { this.mode = "open"; this.pick = 0; this.carry = (); this.from = (); if this.card { this.next_day(); } else if this.came == 0 { this.crowd = this.how_many(); } }
fn first_good(k) { let any = ""; for g in good_list() { if good(g).on == k && this.unlocked(g) { if any == "" { any = g; } if !this.on_show(g) { return g; } } } any }
fn most(k) { kind(k).most ?? 60 }
fn buy(k) {
    if this.goal < kind(k).from { sound("no"); return; }
    let n = 0; for f in this.things { if f.k == k { n += 1; } }
    if n >= this.most(k) { sound("no"); this.say_so("That's all of those a store needs"); return; }
    if k == "oven" && !this.open.contains("bakery") { sound("no"); this.say_so("Open the bakery first"); return; }
    let cost = this.price_of(k);
    if this.coins < cost { this.spend(cost); return; }
    // The free place closest to the middle of the view
    let best = ();
    let tries = [];
    for x in 3..21 { for z in 0..12 { if !this.is_floor(x, z) || this.thing_at(x, z) >= 0 || (k == "oven" && room_at(x, z) != "bakery") { continue; } tries.push([distance(x + 0.5, z + 0.5, this.cx, this.cz), x, z]); } }
    tries.sort(|a, b| if a[0] < b[0] { -1 } else if a[0] > b[0] { 1 } else { 0 });
    for one in tries {
        // (Not right against another, when there's room)
        let tight = false; let s = size_of(k, 0);
        // (Nor right inside the door)
        if one[2] > 8 && one[1] < 13 && one[1] + s[0] > 11 { continue; }
        for i in one[1] - 1..one[1] + s[0] + 1 { for j in one[2] - 1..one[2] + s[1] + 1 { if this.thing_at(i, j) >= 0 { tight = true; } } }
        if tight { if best == () && this.why_not(-1, k, one[1], one[2], 0) == "" { best = [one[1], one[2]]; } continue; }
        if this.why_not(-1, k, one[1], one[2], 0) == "" { best = [one[1], one[2]]; break; }
    }
    if best == () { sound("no"); this.say_so("There's no room left for that"); return; }
    this.spend(cost);
    this.put_out(k, best[0], best[1], 0, if holds(k) { this.first_good(k) } else { "" }, if holds(k) { cap(k) / 2 } else { 0 });
    this.things[-1].paid = cost;
    this.pick = this.things[-1].id;
    this.lay_out();
    if distance(best[0], best[1], this.cx, this.cz) > this.far * 0.4 { this.aim = [best[0] + 1.0, best[1] + 0.5, this.far]; }
    sound("build");
}
fn put_away(n) {
    let f = this.things[n];
    if f.k == "till" { let tills = 0; for o in this.things { if o.k == "till" { tills += 1; } } if tills < 2 { sound("no"); this.say_so("A store needs a till"); return; } }
    this.coins += f.paid;
    this.things.remove(n); this.pick = 0;
    this.lay_out(); sound("off");
    if f.paid > 0 { this.say_so("+" + counted(f.paid, "coin") + " back"); }
}
fn turn_it(n) {
    let f = this.things[n];
    for by in 1..4 {
        let t = (f.t + by) % 4;
        // (A turn may need it to step over a square)
        for d in [[0, 0], [-1, 0], [0, -1], [1, 0], [0, 1]] { if this.why_not(f.id, f.k, f.x + d[0], f.z + d[1], t) == "" { this.things[n].t = t; this.things[n].x = f.x + d[0]; this.things[n].z = f.z + d[1]; this.lay_out(); sound("tap"); return; } }
        if f.k != "till" && by == 1 { continue; }
    }
    sound("no"); this.say_so("There's no room to turn it");
}
fn swap_goods(n, g) { if this.things[n].g == g { return; } this.things[n].g = g; this.things[n].n = cap(this.things[n].k) / 2; this.lay_out(); sound("fill"); }
fn open_room(id) {
    for r in rooms() { if r.id == id && !this.open.contains(id) {
        if this.goal < r.from { sound("no"); this.say_so("That opens a little later"); return; }
        if !this.spend(r.cost) { return; }
        this.open.push(id); this.version += 1; this.lay_out();
        this.aim = [r.x + r.w / 2.0, r.z + r.d / 2.0, this.far];
        sound("goal"); fireworks(["gold", "good", "rose", "button"], 0.45); this.say_so(r.name + " is open!");
    } }
}

/* ---- The view, and fingers ---- */

// On a screen wider than the view, what's over the store goes to its sides: how far. (What's at the left is moved so far to
// the left, and what's at the right so far to the right)
fn aside() { let room = spare()[0]; if room < 0.3 { 0.0 } else { min(room, 1.5) } }
fn card_down() { if aside() < 0.5 { 0.0 } else { 0.125 } }
// Whether something lies over the store there
fn covered(x, y) {
    let a = aside();
    if a == 0.0 { return y < 0.21 || y > this.bottom(); }
    (y < 0.21 && x < 1.0 - a) || (y > if this.mode == "plan" { 1.17 } else { 1.44 } && x > a) || (this.watch != 0 && this.mode == "open" && y > 1.13 + card_down() && x < 1.0 - a)
}
// Whether something the size of a mark shows whole there
fn clear_at(at) { let a = aside(); if at != () && a == 0.0 { return at.x > 0.05 && at.x < 0.95 && at.y >= 0.27 && at.y < 1.53 && at.y + 0.04 <= this.bottom(); } at != () && at.x > 0.05 - a && at.x < 0.95 + a && at.y > 0.09 && at.y < 1.53 && !this.covered(at.x, at.y - 0.06) && !this.covered(at.x, at.y + 0.04) }
fn low() { if this.mode == "plan" && aside() == 0.0 { 0.2 * this.far } else { 0.0 } }
fn look() { let l = this.low(); camera(this.cx, this.far * 0.86, this.cz + l + this.far * 0.66, this.cx, 0.0, this.cz + l, 45); }
fn keep_in() {
    this.far = limit(this.far, 7.5, 21.0);
    this.cx = limit(this.cx, if this.open.contains("west") { 3.5 } else { 7.0 }, if this.open.contains("east") { 20.5 } else { 17.0 });
    this.cz = limit(this.cz, if this.open.contains("hall") || this.open.contains("bakery") { 1.0 } else { 4.0 }, 13.0);
}
fn zoom(by) { let to = limit((if this.aim == () { this.far } else { this.aim[2] }) * by, 7.5, 21.0); this.aim = [this.cx, this.cz, to]; }
fn pinch() {
    let all = fingers();
    if all.len() < 2 { if this.from != () && this.from.two { if all.len() == 0 { this.from = (); } } return false; }
    let a = all[0]; let b = all[1];
    let far = max(hypot(a.x - b.x, a.y - b.y), 0.04); let mid = [(a.x + b.x) / 2.0, (a.y + b.y) / 2.0];
    this.look();
    if this.from == () || !this.from.two { let at = on_ground(mid[0], mid[1], 0.0) ?? #{ x: this.cx, z: this.cz }; this.from = #{ two: true, moved: true, wide: far, far: this.far, gx: at.x, gz: at.z, id: 0 }; this.carry = (); this.aim = (); }
    this.far = limit(this.from.far * this.from.wide / far, 7.5, 21.0);
    this.look();
    this.hold_ground(mid[0], mid[1]);
    true
}
// What was under the finger stays under it
fn hold_ground(x, y) { let at = on_ground(x, y, 0.0); if at != () { this.cx += limit(this.from.gx - at.x, -4.0, 4.0); this.cz += limit(this.from.gz - at.z, -4.0, 4.0); this.keep_in(); } }
fn bottom() { if this.mode == "plan" { 1.17 } else if this.watch != 0 { 1.13 } else { 1.44 } }

fn on_press(x, y) {
    if this.talking() || this.away != () || this.crewing || (this.card && this.mode != "plan") || this.covered(x, y) { return false; }
    this.look(); this.keys = false;
    let at = on_ground(x, y, 0.0) ?? #{ x: this.cx, z: this.cz };
    this.from = #{ two: false, moved: false, x: x, y: y, gx: at.x, gz: at.z, id: 0 };
    this.aim = ();
    if this.mode == "plan" { let n = this.thing_seen(x, y); if n >= 0 { let f = this.things[n]; let g = on_ground(x, y, 0.4) ?? at; this.from.id = f.id; this.from.dx = g.x - f.x; this.from.dz = g.z - f.z; } }
    "keep"
}
// The thing at a place in the view: its top stands before what's behind it
fn thing_seen(x, y) { for high in [0.9, 0.5, 0.1] { let at = on_ground(x, y, high); if at != () { let n = this.thing_at(at.x.floor().to_int(), at.z.floor().to_int()); if n >= 0 { return n; } } }
    // (Seen from far away things are small, so close to one is enough)
    let at = on_ground(x, y, 0.4); let best = -1;
    if at != () { let least = this.far * 0.05; for i in 0..this.things.len() { let m = middle(this.things[i]); let d = distance(m[0], m[1], at.x, at.z); if d < least { least = d; best = i; } } }
    best
}
fn on_move(x, y) {
    let h = this.from;
    if h == () || h.two { return false; }
    if !h.moved && hypot(x - h.x, y - h.y) < 0.022 { return false; }
    this.from.moved = true;
    this.look();
    if h.id != 0 {
        let n = this.thing(h.id); let at = on_ground(x, y, 0.4);
        if n < 0 || at == () { return false; }
        let cx = (at.x - h.dx + 0.5).floor().to_int(); let cz = (at.z - h.dz + 0.5).floor().to_int();
        if this.carry == () || this.carry.x != cx || this.carry.z != cz { let f = this.things[n]; this.carry = #{ id: h.id, x: cx, z: cz, why: this.why_not(f.id, f.k, cx, cz, f.t) }; this.pick = h.id; }
        return "keep";
    }
    this.hold_ground(x, y);
    "keep"
}
fn on_release(x, y) {
    let h = this.from; this.from = ();
    if h == () { return false; }
    if this.carry != () {
        let c = this.carry; this.carry = ();
        let n = this.thing(c.id);
        if n >= 0 { this.set_down(n, c); }
        return "keep";
    }
    if h.moved || h.two { return "keep"; }
    this.look();
    this.tap(x, y);
    "keep"
}
fn set_down(n, c) {
    if c.why != "" { sound("no"); this.say_so(c.why); return; }
    if this.things[n].x == c.x && this.things[n].z == c.z { return; }
    this.things[n].x = c.x; this.things[n].z = c.z; this.lay_out(); sound("build");
}
fn tap(x, y) {
    if this.mode == "plan" {
        let n = this.thing_seen(x, y);
        if n >= 0 { this.pick = if this.pick == this.things[n].id { 0 } else { this.things[n].id }; sound("tap"); return; }
        let at = on_ground(x, y, 0.0);
        if at != () && this.pick != 0 { this.pick = 0; sound("off"); }
        return;
    }
    // What asks for you comes first, by the mark over it
    for m in this.marks() { if hypot(m.x - x, m.y - y) < 0.062 { this.send_you(m.id); return; } }
    let at = on_ground(x, y, 0.35);
    if at == () { return; }
    let best = 0; let least = max(0.55, this.far * 0.045);
    for f in this.folk { if f.role != () { continue; } let d = distance(f.x, f.z, at.x, at.z); if d < least { least = d; best = f.id; } }
    if best != 0 { this.watch = if this.watch == best { 0 } else { best }; sound("tap"); return; }
    let n = this.thing_seen(x, y);
    if n >= 0 { this.touch(n); return; }
    for r in rooms() { if !this.open.contains(r.id) && at.x >= r.x && at.x < r.x + r.w && at.z >= r.z && at.z < r.z + r.d { sound("tap"); this.say_so(r.name + if this.goal < r.from { ": room to grow into later" } else { ": open it in Plan" }); return; } }
    if this.watch != 0 { this.watch = 0; sound("off"); }
}
fn touch(n) {
    let f = this.things[n];
    if f.k == "till" { if this.cashier_for(f.id) { this.say_so("The till is in good hands"); sound("tap"); } else { this.send_you(f.id); } return; }
    if f.g == "" { sound("tap"); this.say_so(kind(f.k).says); return; }
    if f.k == "oven" { sound("tap"); this.say_so(if f.n == 0 { "It bakes by itself. More soon" } else { good(f.g).name + ": it bakes by itself, and " + f.sold + " sold today" }); return; }
    if f.n < cap(f.k) { this.send_you(f.id); } else { sound("tap"); this.say_so(good(f.g).name + ": full, and " + f.sold + " sold today"); }
}

// What asks to be tapped: low shelves, and tills with a line that nobody minds
fn marks() {
    let all = [];
    if this.mode == "plan" || this.card { return all; }
    this.look();
    for n in 0..this.things.len() {
        // (Nothing holds so much that more than three left is low)
        if this.things[n].n > 3 { continue; }
        let g = this.things[n].g; let k = this.things[n].k;
        let what = if g != "" && k != "oven" && this.things[n].n * 4 <= cap(k) { g } else if k == "till" && this.things[n].queue.len() > 0 && !this.minded(this.things[n].id) && !this.cashier_for(this.things[n].id) { "till" } else { "" };
        if what == "" { continue; }
        let f = this.things[n];
        let m = middle(f); let at = on_screen(m[0], if f.k == "till" { 1.75 } else { 1.7 }, m[1]);
        if this.clear_at(at) { all.push(#{ id: f.id, what: what, x: at.x, y: at.y, on: this.jobs.contains(f.id) || (this.folk[0].at == f.id && this.folk[0].st != "idle") }); }
    }
    all
}

fn tray_spots() {
    let n = this.thing(this.pick);
    let all = []; let a = aside();
    if n < 0 {
        let names = content("cards");
        for i in 0..names.len() { let k = names[i]; let c = kind(k); all.push(#{ id: "buy " + k, x: 0.03 + i * 0.158, y: 1.2, w: 0.15, h: 0.2, label: c.name + if this.goal < c.from { ", later" } else { ", " + counted(this.price_of(k), "coin") } }); }
    } else {
        let f = this.things[n];
        let list = []; for g in good_list() { if good(g).on == f.k && this.unlocked(g) { list.push(g); } }
        for i in 0..list.len() { all.push(#{ id: "sell " + list[i], x: 0.03 + i * 0.1895, y: 1.255, w: 0.182, h: 0.165, label: "Sell " + good(list[i]).name.to_lower() + " here" }); }
        if f.k != "stand" && f.k != "plant" { all.push(#{ id: "turn", x: 0.03, y: 1.445, w: 0.28, h: 0.12, label: "Turn it" }); }
        all.push(#{ id: "away", x: if f.k != "stand" && f.k != "plant" { 0.325 } else { 0.03 }, y: 1.445, w: 0.3, h: 0.12, label: "Put it away" });
    }
    all.push(#{ id: "ready", x: 0.67, y: 1.445, w: 0.3, h: 0.12, label: if this.card { "Open the store" } else { "Done planning" } });
    if n < 0 { all.push(#{ id: "out", x: 0.03, y: 1.445, w: 0.13, h: 0.12, label: "Zoom out" }); all.push(#{ id: "in", x: 0.17, y: 1.445, w: 0.13, h: 0.12, label: "Zoom in" }); }
    for i in 0..all.len() { all[i].x += a; }
    this.look();
    for r in rooms() {
        if this.open.contains(r.id) || r.cost == 0 || this.goal < r.from { continue; }
        let at = on_screen(r.x + r.w / 2.0, 0.3, r.z + r.d / 2.0);
        if at == () || at.x < 0.05 - a || at.x > 0.95 + a || at.y < 0.3 || at.y > 1.08 { continue; }
        // (Two rooms seen close together have their buttons one over the other)
        let x = limit(at.x - 0.16, 0.01 - a, 0.67 + a); let y = at.y - 0.065;
        for o in all { if o.id.starts_with("room ") && abs(o.x - x) < 0.33 && abs(o.y - y) < 0.135 { y = o.y - 0.14; } }
        all.push(#{ id: "room " + r.id, x: x, y: y, w: 0.32, h: 0.13, label: "Open the " + r.name + ", " + counted(r.cost, "coin") });
    }
    all
}
fn crew_box(i) { #{ x: 0.045, y: 0.33 + i * 0.153, w: 0.91, h: 0.145 } }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.away != () { return card_spots([["take", "Collect"]]); }
    if this.mode == "plan" { return this.tray_spots(); }
    if this.card { return [#{ id: "next", x: 0.43, y: 1.27, w: 0.5, h: 0.135, label: "Open for day " + (this.day + 1) }, #{ id: "plan", x: 0.07, y: 1.27, w: 0.34, h: 0.135, label: "Plan the store" }]; }
    let all = [];
    if this.crewing {
        let list = content("crew");
        for i in 0..list.len() { let b = crew_box(i); b.id = "hire " + i; b.label = list[i].name + ", " + list[i].says + (if this.hired(i) > 0 { ", works here" } else if this.goal < list[i].from { ", later" } else { ", " + counted(this.hire_cost(list[i]), "coin") }); all.push(b); }
        all.push(#{ id: "close", x: 0.3, y: 1.42, w: 0.4, h: 0.12, label: "Done" });
        return all;
    }
    all.push(#{ id: "plan", x: 0.03, y: 1.455, w: 0.28, h: 0.12, label: "Plan the store" });
    all.push(#{ id: "crew", x: 0.322, y: 1.455, w: 0.25, h: 0.12, label: "Crew" });
    all.push(#{ id: "fast", x: 0.584, y: 1.455, w: 0.13, h: 0.12, label: if this.fast { "Usual speed" } else { "Faster" } });
    all.push(#{ id: "out", x: 0.726, y: 1.455, w: 0.116, h: 0.12, label: "Zoom out" });
    all.push(#{ id: "in", x: 0.854, y: 1.455, w: 0.116, h: 0.12, label: "Zoom in" });
    let a = aside(); for i in 0..all.len() { all[i].x += a; }
    if this.watch != 0 { all.push(#{ id: "unwatch", x: 0.84 - a, y: 1.14 + card_down(), w: 0.13, h: 0.11, label: "Close" }); }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    let at = id.split(" ");
    let n = this.thing(this.pick);
    switch at[0] {
        "take" => this.take_away(),
        "plan" => { sound("tap"); this.plan_on(); }
        "ready" => { sound("tap"); this.plan_off(); }
        "next" => { this.next_day(); }
        "crew" => { sound("tap"); this.crewing = true; this.watch = 0; }
        "close" => { sound("tap"); this.crewing = false; }
        "hire" => this.hire(parse_int(at[1])),
        "fast" => { sound("tap"); this.fast = !this.fast; }
        "out" => { sound("tap"); this.zoom(1.3); }
        "in" => { sound("tap"); this.zoom(0.77); }
        "unwatch" => { sound("tap"); this.watch = 0; }
        "buy" => this.buy(at[1]),
        "sell" => { if n >= 0 { this.swap_goods(n, at[1]); } }
        "turn" => { if n >= 0 { this.turn_it(n); } }
        "away" => { if n >= 0 { this.put_away(n); } }
        "room" => this.open_room(at[1]),
        _ => return false
    }
    this.check_goal();
    "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    let yes = key == "Enter" || key == " "; let back = key == "Backspace" || key == "Escape";
    if this.away != () { if yes { this.take_away(); return true; } return false; }
    if this.crewing { if back { this.crewing = false; sound("tap"); return true; } return false; }
    if key == "+" || key == "=" { this.zoom(0.77); return true; }
    if key == "-" { this.zoom(1.3); return true; }
    if this.mode != "plan" {
        if key == "p" { this.on_spot("plan"); return true; }
        if this.card { if yes { this.next_day(); return true; } return false; }
        if key == "c" { this.on_spot("crew"); return true; }
        if key == "f" { this.on_spot("fast"); return true; }
        if back && this.watch != 0 { this.watch = 0; return true; }
    } else {
        let n = this.thing(this.pick);
        if key == "p" { this.on_spot("ready"); return true; }
        if key == "t" && n >= 0 { this.turn_it(n); return true; }
        if key == "x" && n >= 0 { this.put_away(n); return true; }
        if back { if this.carry != () { this.carry = (); } else if this.pick != 0 { this.pick = 0; } else { this.plan_off(); } sound("off"); return true; }
    }
    let way = switch key { "ArrowUp" => [0, -1], "ArrowDown" => [0, 1], "ArrowLeft" => [-1, 0], "ArrowRight" => [1, 0], _ => () };
    if way != () {
        this.keys = true;
        this.cur = [limit(this.cur[0] + way[0], 3, 20), limit(this.cur[1] + way[1], 0, 11)];
        this.aim = [limit(this.cur[0] + 0.5, 7.0, 17.0), limit(this.cur[1] + 0.5, 4.0, 11.0), this.far];
        if this.carry != () { this.carry_to(this.cur[0], this.cur[1]); }
        return true;
    }
    if yes {
        this.keys = true;
        if this.carry != () { let c = this.carry; this.carry = (); let n = this.thing(c.id); if n >= 0 { this.set_down(n, c); this.check_goal(); } return true; }
        let n = this.thing_at(this.cur[0], this.cur[1]);
        if this.mode == "plan" { if n >= 0 { this.pick = this.things[n].id; this.carry_to(this.things[n].x, this.things[n].z); this.cur = [this.things[n].x, this.things[n].z]; sound("tap"); } else { this.pick = 0; } return true; }
        if n >= 0 { this.touch(n); return true; }
        let best = 0; let least = 1.6;
        for f in this.folk { if f.role != () { continue; } let d = distance(f.x, f.z, this.cur[0] + 0.5, this.cur[1] + 0.5); if d < least { least = d; best = f.id; } }
        this.watch = best; sound("tap");
        return true;
    }
    false
}
fn carry_to(x, z) { let n = this.thing(this.pick); if n < 0 { this.carry = (); return; } let f = this.things[n]; this.carry = #{ id: f.id, x: x, z: z, why: this.why_not(f.id, f.k, x, z, f.t) }; }

fn finished() { false }
fn status() { if this.mode == "plan" { "Planning the store" } else if this.card { "Day " + this.day + " is done: " + counted(this.earned, "coin") } else { "Day " + this.day + ", " + counted(this.folk.len() - this.workers(), "shopper") } }
fn share() { if this.rung == 0 { "" } else { "My Goo Mart is open for day " + this.day + ", with " + counted(this.kinds_out(), "kind") + " of goods. The best day made " + counted(this.best, "coin") + "!" } }

/* ---- Goods, solid: each stands at y, about 0.4 wide. put_small() is the same from far away, without what's too small to see ---- */

fn put_small(g, x, y, z) {
    switch g {
        "bread" => { stand_egg(x, y, z, 0.42, 0.25, 0.28, "crust"); solid_ball(#{ x: x, y: y + 0.21, z: z, w: 0.22, h: 0.08, d: 0.18, turn: 24, color: "crumb" }); }
        "jam" => { stand_can(x, y, z, 0.29, 0.27, 1.0, "jam"); stand_can(x, y + 0.27, z, 0.31, 0.08, 0.94, "cloth"); }
        "cookies" => { stand_can(x, y, z, 0.35, 0.225, 0.96, "cookie"); put_ball(x, y + 0.21, z, 0.13, "choc"); }
        "soap" => { stand_can(x, y, z, 0.23, 0.27, 0.86, "soapy"); stand_box(x + 0.02, y + 0.27, z, 0.14, 0.12, 0.09, "light"); }
        "toys" => { solid_block(#{ x: x, y: y + 0.07, z: z, w: 0.4, h: 0.14, d: 0.2, round: 0.06, color: "toy" }); stand_box(x - 0.03, y + 0.13, z, 0.2, 0.15, 0.14, "light"); }
        "milk" => { stand_box(x, y, z, 0.23, 0.3, 0.23, "light"); solid_block(#{ x: x, y: y + 0.12, z: z, w: 0.235, h: 0.11, d: 0.235, color: "milky" }); stand_box(x, y + 0.29, z, 0.06, 0.06, 0.2, "milky"); }
        "ice" => { stand_can(x, y, z, 0.25, 0.2, 1.18, "tub"); put_ball(x, y + 0.24, z, 0.26, "cream"); put_ball(x + 0.02, y + 0.38, z, 0.09, "jam"); }
        "apples" => solid_ball(#{ x: x, y: y + 0.12, z: z, w: 0.27, h: 0.24, d: 0.27, color: "apple" }),
        "carrots" => { solid_can(#{ x: x, y: y + 0.08, z: z + 0.02, w: 0.15, h: 0.34, top: 0.12, round: 0.02, tilt: 82, color: "carrot" }); solid_ball(#{ x: x, y: y + 0.12, z: z - 0.2, w: 0.15, h: 0.08, d: 0.16, color: "leafy" }); }
        "pie" => { stand_can(x, y, z, 0.31, 0.12, 1.1, "crust"); stand_can(x, y + 0.12, z, 0.26, 0.03, 0.9, "jam"); }
        "buns" => { stand_egg(x, y, z, 0.3, 0.2, 0.3, "crust"); put_ball(x, y + 0.18, z, 0.14, "cream"); }
        "flowers" => { stand_can(x, y, z, 0.13, 0.24, 1.7, "wrap"); let c = ["rose", "sun", "rose"]; for i in 0..3 { let a = i * 2.094; put_ball(x + sin(a) * 0.075, y + 0.29, z + cos(a) * 0.075, 0.17, c[i]); } }
        _ => {}
    }
}
fn put_good(g, x, y, z) {
    switch g {
        "bread" => { stand_egg(x, y, z, 0.42, 0.25, 0.28, "crust"); for i in -1..2 { solid_ball(#{ x: x + i * 0.11, y: y + 0.225, z: z, w: 0.05, h: 0.05, d: 0.2, turn: 24, color: "crumb" }); } }
        "jam" => { stand_can(x, y, z, 0.29, 0.27, 1.0, "jam"); stand_can(x, y + 0.27, z, 0.31, 0.08, 0.94, "cloth"); solid_block(#{ x: x, y: y + 0.13, z: z + 0.142, w: 0.17, h: 0.13, d: 0.02, color: "light" }); }
        "cookies" => { for i in 0..3 { stand_can(x + (i % 2) * 0.03, y + i * 0.075, z, 0.35, 0.075, 0.96, "cookie"); } for i in 0..4 { let a = i * 1.7; put_ball(x + sin(a) * 0.1, y + 0.23, z + cos(a) * 0.1, 0.06, "choc"); } }
        "soap" => { stand_can(x, y, z, 0.23, 0.27, 0.86, "soapy"); stand_can(x, y + 0.27, z, 0.09, 0.08, 1.0, "light"); stand_box(x + 0.03, y + 0.34, z, 0.16, 0.05, 0.08, "light"); put_ball(x, y + 0.14, z + 0.1, 0.09, "#ffffffc0"); }
        "toys" => { solid_block(#{ x: x, y: y + 0.07, z: z, w: 0.4, h: 0.14, d: 0.2, round: 0.06, color: "toy" }); stand_box(x - 0.03, y + 0.13, z, 0.2, 0.11, 0.14, "light"); stand_can(x + 0.02, y + 0.23, z, 0.08, 0.13, 1.0, "button"); }
        "milk" => { stand_box(x, y, z, 0.23, 0.27, 0.23, "light"); solid_block(#{ x: x, y: y + 0.12, z: z, w: 0.235, h: 0.11, d: 0.235, color: "milky" }); solid_block(#{ x: x, y: y + 0.29, z: z, w: 0.15, h: 0.15, d: 0.2, roll: 45, color: "light" }); stand_box(x, y + 0.36, z, 0.03, 0.06, 0.2, "milky"); }
        "ice" => { stand_can(x, y, z, 0.25, 0.2, 1.18, "tub"); put_ball(x, y + 0.24, z, 0.26, "cream"); put_ball(x + 0.02, y + 0.38, z, 0.08, "jam"); }
        "apples" => { solid_ball(#{ x: x, y: y + 0.12, z: z, w: 0.27, h: 0.24, d: 0.27, color: "apple" }); put_rod(x, y + 0.26, z, 0.03, 0.08, "bark", 0, 12); solid_ball(#{ x: x + 0.06, y: y + 0.27, z: z, w: 0.1, h: 0.03, d: 0.06, roll: 20, color: "leafy" }); }
        "carrots" => { solid_can(#{ x: x, y: y + 0.08, z: z + 0.02, w: 0.15, h: 0.34, top: 0.12, round: 0.02, tilt: 82, color: "carrot" }); for i in -1..2 { solid_ball(#{ x: x + i * 0.05, y: y + 0.12, z: z - 0.2, w: 0.06, h: 0.08, d: 0.17, turn: i * 24, color: "leafy" }); } }
        "pie" => { stand_can(x, y, z, 0.27, 0.1, 1.2, "steel"); stand_can(x, y + 0.08, z, 0.33, 0.05, 0.96, "crust"); stand_can(x, y + 0.12, z, 0.26, 0.03, 0.9, "jam"); for i in -1..2 { solid_block(#{ x: x + i * 0.08, y: y + 0.155, z: z, w: 0.03, h: 0.02, d: 0.25, color: "crumb" }); solid_block(#{ x: x, y: y + 0.165, z: z + i * 0.08, w: 0.25, h: 0.02, d: 0.03, color: "crumb" }); } }
        "buns" => { stand_egg(x, y, z, 0.3, 0.2, 0.3, "crust"); for i in 0..7 { let a = i * 0.95; put_ball(x + sin(a) * i * 0.015, y + 0.2 - i * 0.004, z + cos(a) * i * 0.015, 0.09, if i % 2 == 0 { "cream" } else { "choc" }); } }
        "flowers" => { stand_can(x, y, z, 0.13, 0.24, 1.7, "wrap"); let c = ["rose", "sun", "light", "rose", "sun"]; for i in 0..5 { let a = i * 1.257; let r = if i == 4 { 0.0 } else { 0.095 }; put_ball(x + sin(a) * r, y + 0.27 + (i % 2) * 0.03, z + cos(a) * r, 0.13, c[i]); put_ball(x + sin(a) * r, y + 0.335 + (i % 2) * 0.03, z + cos(a) * r, 0.05, "carrot"); } }
        _ => {}
    }
}
fn slot_at(k, i) {
    switch k {
        "shelf" => { let x = (i % 4) * 0.47 - 0.705; if i < 4 { [x, 0.33, 0.3] } else if i < 8 { [x, 0.8, 0.0] } else { [x, 0.33, -0.3] } }
        "oven" => [i * 0.31 - 0.775, 0.58, 0.27],
        "fridge" => [(i % 6) * 0.3 - 0.75, 0.42, if i < 6 { 0.17 } else { -0.17 }],
        _ => { let at = [[-0.27, 0.27], [0.0, 0.27], [0.27, 0.27], [-0.27, 0.0], [0.27, 0.0], [0.0, 0.0], [-0.27, -0.27], [0.27, -0.27]][i]; [at[0], 0.62 - at[1] * 0.3, at[1]] }
    }
}
// A thing with its goods, made once for each number that's left
fn thing_model(k, g, n, small) {
    let name = (if small { "mart far " } else { "mart " }) + k + " " + g + " " + n;
    if !model(name) { return name; }
    if small {
        switch k {
            "shelf" => { stand_box(0, 0, 0, 1.96, 0.31, 0.94, "shelf"); stand_box(0, 0.13, 0, 1.94, 0.64, 0.3, "shelf"); stand_box(0, 0.76, 0, 1.96, 0.05, 0.4, "light"); for x in [-0.975, 0.975] { stand_box(x, 0, 0, 0.06, 0.9, 0.36, "shelf2"); stand_box(x, 0, 0, 0.06, 0.42, 0.96, "shelf2"); } }
            "fridge" => { stand_box(0, 0, 0, 1.96, 0.38, 0.96, "light"); for z in [-0.43, 0.43] { stand_box(0, 0.36, z, 1.96, 0.4, 0.12, "steel"); } for x in [-0.93, 0.93] { stand_box(x, 0.36, 0, 0.12, 0.4, 0.94, "steel"); } solid_block(#{ x: 0, y: 0.55, z: 0.5, w: 1.96, h: 0.34, d: 0.02, color: "light" }); solid_block(#{ x: 0, y: 0.4, z: 0, w: 1.78, h: 0.04, d: 0.78, color: "icy" }); }
            "stand" => { stand_can(0, 0, 0, 0.6, 0.4, 1.35, "crate2"); solid_block(#{ x: 0, y: 0.5, z: 0, w: 0.94, h: 0.2, d: 0.94, tilt: 16, round: 0.05, color: "crate" }); solid_block(#{ x: 0, y: 0.59, z: 0.02, w: 0.82, h: 0.08, d: 0.82, tilt: 16, color: "leafy" }); }
            _ => {}
        }
        for i in 0..n { let at = slot_at(k, i); put_small(g, at[0], at[1], at[2]); }
        if k == "fridge" { solid_block(#{ x: 0, y: 0.74, z: 0, w: 1.78, h: 0.03, d: 0.8, color: "#d8f2ff30" }); }
        end_model();
        return name;
    }
    switch k {
        "shelf" => {
            stand_box(0, 0, 0, 1.96, 0.13, 0.94, "shelf2");
            for z in [-0.31, 0.31] { stand_box(0, 0.13, z, 1.94, 0.18, 0.31, "shelf"); solid_block(#{ x: 0, y: 0.315, z: z * 1.52, w: 1.9, h: 0.05, d: 0.03, color: "light" }); }
            stand_box(0, 0.13, 0, 1.94, 0.64, 0.3, "shelf"); stand_box(0, 0.76, 0, 1.96, 0.05, 0.4, "light");
            for x in [-0.975, 0.975] { stand_box(x, 0, 0, 0.06, 0.9, 0.36, "shelf2"); stand_box(x, 0, 0, 0.06, 0.42, 0.96, "shelf2"); }
        }
        "fridge" => {
            stand_box(0, 0, 0, 1.96, 0.1, 0.94, "steel"); stand_box(0, 0.08, 0, 1.96, 0.3, 0.96, "light"); solid_block(#{ x: 0, y: 0.2, z: 0.49, w: 1.7, h: 0.1, d: 0.02, color: "icy", look: "glow" });
            for z in [-0.43, 0.43] { stand_box(0, 0.36, z, 1.96, 0.36, 0.1, "light"); solid_block(#{ x: 0, y: 0.73, z: z, w: 1.96, h: 0.05, d: 0.12, color: "steel" }); }
            for x in [-0.93, 0.93] { stand_box(x, 0.36, 0, 0.1, 0.36, 0.94, "light"); solid_block(#{ x: x, y: 0.73, z: 0, w: 0.12, h: 0.05, d: 0.94, color: "steel" }); }
            solid_block(#{ x: 0, y: 0.4, z: 0, w: 1.78, h: 0.04, d: 0.78, color: "icy" });
        }
        "stand" => {
            stand_can(0, 0, 0, 0.6, 0.4, 1.35, "crate2");
            solid_block(#{ x: 0, y: 0.5, z: 0, w: 0.94, h: 0.2, d: 0.94, tilt: 16, round: 0.05, color: "crate" });
            solid_block(#{ x: 0, y: 0.59, z: 0.02, w: 0.82, h: 0.08, d: 0.82, tilt: 16, color: "leafy" });
        }
        "oven" => {
            // A counter with what's done, and the oven behind it: two glowing doors, a hood, and a chimney
            stand_box(0, 0, 0, 1.96, 0.1, 0.94, "slate"); stand_box(0, 0.1, 0, 1.94, 0.42, 0.94, "wall2"); stand_box(0, 0.52, 0.02, 2.0, 0.06, 0.98, "light");
            for x in [-0.46, 0.46] { solid_block(#{ x: x, y: 0.31, z: 0.475, w: 0.7, h: 0.26, d: 0.03, round: 0.08, color: "belt" }); solid_block(#{ x: x, y: 0.3, z: 0.49, w: 0.56, h: 0.16, d: 0.02, round: 0.05, color: "warm", look: "glow" }); solid_block(#{ x: x, y: 0.47, z: 0.5, w: 0.5, h: 0.03, d: 0.04, color: "gold" }); }
            stand_box(0, 0.58, -0.26, 1.9, 0.44, 0.42, "wall"); stand_box(0, 1.02, -0.26, 1.98, 0.06, 0.48, "light"); solid_block(#{ x: 0, y: 0.8, z: -0.04, w: 1.2, h: 0.22, d: 0.03, round: 0.08, color: "belt" }); solid_block(#{ x: 0, y: 0.79, z: -0.025, w: 1.06, h: 0.13, d: 0.02, round: 0.05, color: "warm", look: "glow" });
            stand_can(0.6, 1.08, -0.26, 0.3, 0.42, 0.8, "steel"); stand_can(0.6, 1.48, -0.26, 0.36, 0.07, 1.0, "wall2");
        }
        "till" => {
            stand_box(0, 0, 0, 1.96, 0.56, 0.92, "till"); stand_box(0, 0.56, 0, 2.0, 0.07, 0.98, "light"); solid_block(#{ x: 0, y: 0.28, z: 0.47, w: 1.8, h: 0.12, d: 0.02, color: "gold" });
            solid_block(#{ x: 0.42, y: 0.64, z: 0.1, w: 1.0, h: 0.03, d: 0.56, round: 0.02, color: "belt" }); for i in 0..5 { solid_block(#{ x: 0.02 + i * 0.2, y: 0.657, z: 0.1, w: 0.02, h: 0.01, d: 0.54, color: "steel" }); }
            stand_box(-0.62, 0.63, -0.12, 0.42, 0.14, 0.4, "steel"); solid_block(#{ x: -0.62, y: 0.92, z: -0.16, w: 0.44, h: 0.3, d: 0.07, tilt: -14, round: 0.03, color: "belt" }); solid_block(#{ x: -0.62, y: 0.92, z: -0.12, w: 0.36, h: 0.22, d: 0.03, tilt: -14, color: "icy", look: "glow" });
        }
        "plant" => {
            stand_can(0, 0, 0, 0.42, 0.36, 1.3, "rose"); stand_can(0, 0.34, 0, 0.5, 0.04, 1.0, "bark");
            for i in 0..7 { let a = i * 0.9; solid_ball(#{ x: sin(a) * 0.17, y: 0.66 + (i % 3) * 0.1, z: cos(a) * 0.17, w: 0.17, h: 0.62, d: 0.1, turn: a * 57.3, tilt: 24, color: if i % 2 == 0 { "leafy" } else { "leafy2" } }); }
        }
        _ => {}
    }
    for i in 0..n { let at = slot_at(k, i); put_good(g, at[0], at[1], at[2]); }
    if k == "fridge" { solid_block(#{ x: 0, y: 0.74, z: 0, w: 1.78, h: 0.03, d: 0.8, color: "#d8f2ff30" }); }
    end_model();
    name
}

/* ---- The store itself ---- */

fn wall(x, z, w, d, h, color) { solid_block(#{ x: x + w / 2.0, y: h / 2.0, z: z + d / 2.0, w: w, h: h, d: d, color: color }); solid_block(#{ x: x + w / 2.0, y: h + 0.03, z: z + d / 2.0, w: w + 0.06, h: 0.08, d: d + 0.06, round: 0.03, color: "light" }); if h > 1.0 { solid_block(#{ x: x + w / 2.0, y: 0.32, z: z + d / 2.0, w: w + 0.02, h: 0.12, d: d + 0.02, color: "gold" }); } }
fn store_model() {
    let v = this.version;
    if !model("store", v) { return; }
    for r in rooms() {
        let on = this.open.contains(r.id);
        if !on {
            // A plot that's still to be had: mown, marked out with chalk, roped off, and with a sign that has a store on it
            let mx = r.x + r.w / 2.0; let mz = r.z + r.d / 2.0;
            for i in 0..r.w { for j in 0..r.d { solid_block(#{ x: r.x + i + 0.5, y: -0.03, z: r.z + j + 0.5, w: 1.0, h: 0.05, d: 1.0, round: 0.0, color: if (r.x + i + r.z + j) % 2 == 0 { "mown" } else { "mown2" }, look: "grass" }); } }
            for s in [0, 1] { solid_block(#{ x: mx, y: 0.01, z: r.z + 0.25 + s * (r.d - 0.5), w: r.w - 0.4, h: 0.02, d: 0.09, color: "light" }); solid_block(#{ x: r.x + 0.25 + s * (r.w - 0.5), y: 0.01, z: mz, w: 0.09, h: 0.02, d: r.d - 0.4, color: "light" }); }
            for c in [[0, 0], [1, 0], [0, 1], [1, 1]] { stand_can(r.x + 0.25 + c[0] * (r.w - 0.5), 0, r.z + 0.25 + c[1] * (r.d - 0.5), 0.13, 0.5, 0.8, "carrot"); put_ball(r.x + 0.25 + c[0] * (r.w - 0.5), 0.53, r.z + 0.25 + c[1] * (r.d - 0.5), 0.14, "light"); }
            for s in [-0.5, 0.5] { stand_box(mx + s, 0, mz, 0.09, 0.8, 0.09, "steel"); }
            solid_block(#{ x: mx, y: 0.98, z: mz, w: 1.5, h: 0.95, d: 0.09, tilt: -24, round: 0.04, color: "light" });
            solid_block(#{ x: mx, y: 0.99, z: mz + 0.04, w: 1.36, h: 0.81, d: 0.05, tilt: -24, round: 0.03, color: "till" });
            for b in [[0, -0.12, 0.62, 0.3, "light"], [0, 0.13, 0.76, 0.17, "rose"], [0, -0.19, 0.15, 0.17, "till"]] { let up = b[1] * 0.914; solid_block(#{ x: mx + b[0], y: 0.99 + up, z: mz + 0.085 - b[1] * 0.407, w: b[2], h: b[3], d: 0.05, tilt: -24, round: 0.02, color: b[4] }); }
            continue;
        }
        solid_block(#{ x: r.x + r.w / 2.0, y: -0.02, z: r.z + r.d / 2.0, w: r.w, h: 0.05, d: r.d, color: "tile" });
        for i in 0..r.w { for j in 0..r.d { if (r.x + i + r.z + j) % 2 == 0 { solid_block(#{ x: r.x + i + 0.5, y: 0.004, z: r.z + j + 0.5, w: 0.97, h: 0.012, d: 0.97, color: r.tile }); } } }
    }
    // Walls wherever a floor ends: high behind, lower at the sides, so nothing hides
    let t = 0.16;
    for z in 0..12 { let from = -1; for x in 3..22 { let edge = x < 21 && this.is_floor(x, z) && !this.is_floor(x, z - 1); if edge && from < 0 { from = x; } if !edge && from >= 0 { wall(from - t, z - t, x - from + t * 2.0, t, 1.45, "wall"); from = -1; } } }
    for x in 3..21 { for side in [-1, 1] { let from = -1; for z in 0..13 { let edge = z < 12 && this.is_floor(x, z) && !this.is_floor(x + side, z) && !(x == 15 && side == 1 && (z == 4 || z < 6)); if edge && from < 0 { from = z; } if !edge && from >= 0 { wall(if side < 0 { x - t } else { x + 1.0 }, from, t, z - from, 0.62, "wall"); from = -1; } } } }
    // The front: low walls with glass in them, a bed of flowers before each, and the door with its awning
    for run in [[3, 5, "west"], [8, 3, "shop"], [13, 3, "shop"], [16, 5, "east"]] {
        if !this.open.contains(run[2]) { continue; }
        wall(run[0], 12.0, run[1], t, 0.34, "wall");
        solid_block(#{ x: run[0] + run[1] / 2.0, y: 0.62, z: 12.08, w: run[1] - 0.1, h: 0.5, d: 0.04, color: "#cfefff40" });
        stand_box(run[0] + run[1] / 2.0, 0, 12.55, run[1] - 0.3, 0.22, 0.5, "wall2");
        for i in 0..run[1] * 3 { let x = run[0] + 0.3 + i * 0.33; put_bush(x, 0.27, 12.55, 0.34, 0.24, "leafy"); put_ball(x + 0.05, 0.4, 12.5 + (i % 2) * 0.14, 0.12, ["rose", "sun", "light"][i % 3]); }
    }
    // Pictures on the back wall, flags along it, and daylight that falls in at the door
    let back = if this.open.contains("hall") { 0.0 } else { 4.0 };
    for i in 0..3 { let x = 9.4 + i * 2.6; solid_block(#{ x: x, y: 0.88, z: back + 0.02, w: 0.92, h: 0.7, d: 0.05, round: 0.02, color: "light" }); solid_block(#{ x: x, y: 0.88, z: back + 0.045, w: 0.8, h: 0.58, d: 0.03, round: 0.01, color: ["sun", "icy", "tile3"][i] });
        if i == 0 { for k in 0..3 { put_ball(x - 0.18 + k * 0.18, 0.84 + (k % 2) * 0.1, back + 0.06, 0.2, ["apple", "leafy2", "apple"][k]); } }
        if i == 1 { solid_block(#{ x: x, y: 0.82, z: back + 0.07, w: 0.2, h: 0.32, d: 0.05, color: "milky" }); solid_block(#{ x: x, y: 1.02, z: back + 0.07, w: 0.14, h: 0.12, d: 0.05, color: "light" }); }
        if i == 2 { for k in 0..5 { let a = k * 1.257; put_ball(x + sin(a) * 0.13, 0.88 + cos(a) * 0.13, back + 0.06, 0.16, "rose"); } put_ball(x, 0.88, back + 0.08, 0.14, "sun"); }
    }
    if this.open.contains("bakery") {
        // (Its sign stands on the wall, where no oven hides it)
        for x in [4.9, 6.1] { stand_box(x, 1.45, 0, 0.08, 0.25, 0.08, "steel"); }
        solid_block(#{ x: 5.5, y: 1.95, z: 0, w: 1.9, h: 0.62, d: 0.09, round: 0.04, color: "light" }); solid_block(#{ x: 5.5, y: 1.95, z: 0.03, w: 1.76, h: 0.48, d: 0.06, round: 0.03, color: "till" });
        for i in 0..3 { let x = 4.95 + i * 0.55; solid_ball(#{ x: x, y: 1.95, z: 0.07, w: 0.42, h: 0.28, d: 0.1, color: "crust" }); for k in -1..2 { solid_block(#{ x: x + k * 0.1, y: 1.97, z: 0.12, w: 0.035, h: 0.15, d: 0.02, roll: 20, color: "crumb" }); } }
        for i in 0..8 { solid_block(#{ x: 3.4 + i * 0.6, y: 1.3 + abs((i % 4) - 1.5) * 0.05, z: 0.05, w: 0.2, h: 0.2, d: 0.03, roll: 45, color: ["wall2", "sun", "rose"][i % 3] }); }
    }
    for i in 0..15 { let x = 8.35 + i * 0.52; let sag = abs((i % 5) - 2) * 0.05; solid_block(#{ x: x, y: 1.3 + sag, z: back + 0.05, w: 0.2, h: 0.2, d: 0.03, roll: 45, color: ["rose", "sun", "soapy", "till"][i % 4] }); }
    for i in 0..4 { solid_block(#{ x: 12, y: 0.013 + i * 0.001, z: 10.9 - i * 0.42, w: 2.3 + i * 0.3, h: 0.004, d: 2.3 + i * 0.84, round: 0.0, color: "#ffd98a2e" }); }
    for x in [10.92, 13.08] { stand_box(x, 0, 12.1, 0.2, 1.25, 0.24, "wall2"); put_lamp(x, 1.36, 12.1, 0.2, "sun"); }
    solid_block(#{ x: 12, y: 0.0, z: 12.5, w: 1.96, h: 0.03, d: 1.0, color: "pave" }); solid_block(#{ x: 12, y: 0.02, z: 11.45, w: 1.7, h: 0.03, d: 0.7, round: 0.01, color: "till" });
    // The stock room: a darker floor, racks of boxes, and flaps in its doorway
    solid_block(#{ x: 18.5, y: -0.02, z: 3.0, w: 5.0, h: 0.05, d: 6.0, color: "slate" });
    wall(16.0, -t, 5.0 + t, t, 1.45, "wall2"); wall(21.0, 0, t, 6, 0.62, "wall2"); wall(16.0, 0, t, 4, 1.1, "wall2"); wall(16.0, 5, t, 1, 1.1, "wall2"); wall(16.0, 5.84, 5.0, t, 0.62, "wall2");
    for i in 0..4 { solid_block(#{ x: 16.08, y: 0.45, z: 4.14 + i * 0.24, w: 0.03, h: 0.9, d: 0.22, color: fade("icy", 0.5) }); }
    for i in 0..3 { let x = 17.4 + i * 1.35; for y in [0.35, 0.95] { stand_box(x, y, 0.55, 1.2, 0.05, 0.7, "steel"); for j in 0..2 { stand_box(x - 0.28 + j * 0.55, y + 0.05, 0.55, 0.42 + luck(i * 3 + j) * 0.08, 0.34, 0.44, ["carton", "crate", "milky"][(i + j) % 3]); } } for s in [-0.6, 0.6] { stand_box(x + s, 0, 0.3, 0.05, 1.4, 0.05, "steel"); stand_box(x + s, 0, 0.8, 0.05, 1.4, 0.05, "steel"); } }
    for b in [[18.0, 3.4, 0.6], [18.7, 3.5, 0.52], [18.3, 3.45, 0.44], [19.9, 2.6, 0.62], [20.1, 4.6, 0.56], [19.4, 4.8, 0.48]] { let up = if b[0] == 18.3 { 0.6 } else { 0.0 }; stand_box(b[0], up, b[1], b[2], b[2], b[2], "carton", "plain", b[0] * 40.0, 0, 0); solid_block(#{ x: b[0], y: up + b[2] * 1.0, z: b[1], w: b[2] * 0.2, h: 0.02, d: b[2], turn: b[0] * 40.0, color: "sun" }); }
    end_model();
}
fn street_model() {
    if !model("mart street", 1) { return; }
    solid_block(#{ x: 12, y: -0.55, z: 4, w: 130, h: 1.0, d: 110, color: "grass", look: "grass" });
    solid_block(#{ x: 12, y: -0.04, z: 14.1, w: 130, h: 0.06, d: 2.3, color: "pave" });
    for i in 0..66 { solid_block(#{ x: -20.0 + i, y: -0.008, z: 14.1, w: 0.03, h: 0.004, d: 2.2, color: "slate" }); }
    solid_block(#{ x: 12, y: -0.06, z: 17.8, w: 130, h: 0.05, d: 4.8, color: "road", look: "road" });
    solid_block(#{ x: 12, y: -0.02, z: 15.32, w: 130, h: 0.12, d: 0.16, color: "light" });
    for i in 0..26 { solid_block(#{ x: -27.0 + i * 3.0, y: -0.03, z: 17.8, w: 1.4, h: 0.012, d: 0.14, color: "light" }); }
    for i in 0..22 { let x = -24.0 + i * 3.4; solid_tree(#{ x: x + luck(i) * 1.6, y: -0.05, z: -4.5 - luck(i + 40) * 5.0, w: 2.2 + luck(i + 9) * 0.8, h: 2.9 + luck(i + 3), color: ["leafy", "leafy2"][i % 2], trunk: "bark", seed: i + 1 }); }
    for i in 0..5 { for s in [-1, 1] { let x = 12.0 + s * (13.5 + i * 3.6 + luck(i * 2 + s) * 1.4); solid_tree(#{ x: x, y: -0.05, z: 2.0 + luck(i + s + 60) * 8.0, w: 2.1, h: 2.8, color: ["leafy2", "leafy"][i % 2], trunk: "bark", seed: 40 + i * 2 + s }); } }
    for x in [-9.0, 1.4, 22.6, 33.0] { stand_can(x, 0, 14.95, 0.22, 0.12, 0.9, "slate"); stand_can(x, 0.1, 14.95, 0.09, 1.3, 0.8, "slate"); put_lamp(x, 1.5, 14.95, 0.32, "sun"); }
    for i in 0..18 { let x = -18.0 + i * 3.7; put_bush(x, 0.1, 21.4 + luck(i) * 1.5, 1.1, 0.8, "leafy"); }
    end_model();
}

fn draw_store() {
    sky("sky1", "sky2");
    let t = limit(this.t, 0.0, 1.0);
    sunlight(-0.5 + t * 0.35, 0.85, 0.45, 1.0 - t * t * 0.18);
    street_model(); this.store_model();
    solid_model("mart street", #{ x: 0, y: 0, z: 0 }); solid_model("store", #{ x: 0, y: 0, z: 0 });
    let room = spare(); let side = room[0]; let above = room[1];
    let held = if this.carry == () { 0 } else { this.carry.id };
    // (Read bit by bit, since a till has its whole line to it)
    let small = this.far > 15.0;
    let picked = if this.mode == "plan" { this.pick } else { 0 };
    for i in 0..this.things.len() {
        let id = this.things[i].id; if id == held { continue; }
        let k = this.things[i].k; let t = this.things[i].t; let s = content("kinds", k); let w = s.w / 2.0; let d = s.d / 2.0; let flat = t % 2 == 0;
        solid_model(thing_model(k, this.things[i].g, this.things[i].n, small && (k == "shelf" || k == "fridge" || k == "stand")), #{ x: this.things[i].x + if flat { w } else { d }, y: if id == picked { 0.05 + abs(wave(3.0, 0)) * 0.04 } else { 0.0 }, z: this.things[i].z + if flat { d } else { w }, turn: t * 90 });
    }
    // The smell of an oven, over its chimney
    if this.open.contains("bakery") { for f in this.things { if f.k != "oven" || f.id == held { continue; } let m = middle(f); let a = (f.t * 90.0).to_radians(); for i in 0..3 { let up = (this.time * 0.35 + i / 3.0) % 1.0; put_ball(m[0] + cos(a) * 0.6 - sin(a) * 0.26 + sin(up * 6.0 + i) * 0.1, 1.6 + up * 0.8, m[1] - sin(a) * 0.6 - cos(a) * 0.26, 0.16 + up * 0.2, fade("light", 0.55 * (1.0 - up))); } } }
    if held != 0 {
        let f = this.things[this.thing(held)]; f.x = this.carry.x; f.z = this.carry.z;
        let m = middle(f); let s = size_of(f.k, f.t); let ok = this.carry.why == "";
        solid_block(#{ x: m[0], y: 0.04, z: m[1], w: s[0], h: 0.03, d: s[1], color: if ok { "good" } else { "bad" } });
        solid_model(thing_model(f.k, f.g, f.n, false), #{ x: m[0], y: 0.28, z: m[1], turn: f.t * 90 });
    }
    if this.mode == "plan" { this.draw_feet(); }
    if this.keys && !this.card && !this.crewing && held == 0 { for d in [[0, 0.47, 1.0, 0.06], [0, -0.47, 1.0, 0.06], [0.47, 0, 0.06, 1.0], [-0.47, 0, 0.06, 1.0]] { solid_block(#{ x: this.cur[0] + 0.5 + d[0], y: 0.05, z: this.cur[1] + 0.5 + d[1], w: d[2], h: 0.05, d: d[3], color: "gold", look: "glow" }); } }
    // Everybody in sight, with room for their shadow. Each is read once, and what they think of is given back, to go on top
    // (From far away only what they've just found or missed, or there'd be more bubbles than goos)
    let far = this.far; let watch = this.watch; let hands = this.workers(); let all = [];
    for i in 0..this.folk.len() {
        let x = this.folk[i].x; let z = this.folk[i].z;
        let at = on_screen(x, 1.05, z);
        if at == () || at.x < -0.12 - side || at.x > 1.12 + side || at.y < -0.1 - above || at.y > 1.75 + above { continue; }
        let f = this.folk[i];
        if i < hands { this.draw_worker(f); continue; }
        let st = f.st; let how = f.wish_how; let long = f.wish_t;
        if long > 0.0 { all.push([at, f.wish, how, long]); } else if far > 15.0 { } else if st == "seek" { all.push([at, f.at, "", 1.0]); } else if st == "in" { all.push([at, f.list[0][0], "", 1.0]); }
        // (They come in and go out of sight at the ends of the street)
        let street = z > 12.6; let edge = limit(min(x, 24.0 - x) * 0.9, 0.05, 1.0);
        solid_goo(#{ name: "s" + f.id, x: x, y: 0, z: z, size: if street { 0.76 * edge } else { 0.76 }, color: color_of(f.look), mood: mood_of(how, long, f.hap, st, f.t), turn: f.turn, eyes: if f.look % 5 == 0 { "slits" } else { "round" }, wears: wears_of(f.look) });
        if f.id == watch { for k in 0..8 { let a = k * 0.7854 + this.time; solid_ball(#{ x: x + sin(a) * 0.46, y: 0.05, z: z + cos(a) * 0.46, size: 0.1, color: "gold", look: "glow" }); } }
        if edge < 1.0 && street { continue; }
        // A basket in front of them, with what's in it. From far away one thing shows as well as four
        let a = f.turn.to_radians(); let bx = x + sin(a) * 0.36 + cos(a) * 0.2; let bz = z + cos(a) * 0.36 - sin(a) * 0.2;
        let n = f.bag.len();
        if far > 13.0 { solid_model(basket_model(if n > 0 { f.bag[n - 1] } else { "" }), #{ x: bx, y: 0.115, z: bz, turn: f.turn }); continue; }
        solid_model(basket_model(""), #{ x: bx, y: 0.115, z: bz, turn: f.turn });
        for k in 0..min(n, 4) { put_ball(bx + (k % 2) * 0.13 - 0.065, 0.3 + (k / 2) * 0.07, bz + (k / 2) * 0.05 - 0.02, 0.14, good(f.bag[n - 1 - k]).color); }
    }
    all
}
fn basket_model(g) {
    let name = "mart basket " + g;
    if model(name) { solid_block(#{ x: 0, y: 0.085, z: 0, w: 0.3, h: 0.17, d: 0.23, round: 0.04, color: "basket" }); if g != "" { put_ball(0, 0.185, 0, 0.2, good(g).color); } end_model(); }
    name
}
// Where everybody walked: a print on each square, darker and larger the more of them there were
fn draw_feet() {
    let most = 6; for n in this.feet { if n > most { most = n; } }
    for z in 0..12 { for x in 3..21 {
        let n = this.feet[z * wide() + x];
        if n * 12 < most { continue; }
        let part = sqrt(n * 1.0 / most);
        let c = mix("cool", "warm", part);
        for s in [-1, 1] { solid_ball(#{ x: x + 0.5 + s * 0.13, y: 0.03, z: z + 0.5 - s * 0.09, w: 0.12 + part * 0.13, h: 0.03, d: 0.18 + part * 0.2, color: fade(c, 0.55 + part * 0.4) }); }
    } }
}
fn color_of(look) { "g" + look % 9 }
fn wears_of(look) { let n = look % 31; if n < 13 { [["straw_hat", "beanie", "bow", "top_hat", "sprout", "headphones", "flowers", "glasses", "scarf", "bunny_ears", "cat_ears", "antennae", "bow_tie"][n]] } else { [] } }
fn mood_of(how, long, hap, st, t) { if long > 0.0 && how == "none" { "sad" } else if long > 0.0 && (how == "extra" || how == "love") { "joy" } else if hap < 34.0 { "sad" } else if st == "line" && t > 15.0 { "sleepy" } else if hap < 48.0 { "worried" } else { "happy" } }
fn name_for(f) { content("names")[f.look % content("names").len()] }
// As small as it is from far away: its shape and its color, without what's too small to see
fn draw_small(g, x, y, s) {
    switch g {
        "bread" => { rect(x + s * 0.06, y + s * 0.26, s * 0.88, s * 0.52, s * 0.26, "crust"); plain_rect(x + s * 0.45, y + s * 0.34, s * 0.09, s * 0.28, s * 0.04, "crumb", 24); }
        "jam" => { plain_rect(x + s * 0.2, y + s * 0.24, s * 0.6, s * 0.64, s * 0.13, "jam"); plain_rect(x + s * 0.16, y + s * 0.12, s * 0.68, s * 0.2, s * 0.07, "cloth"); }
        "cookies" => { oval(x + s * 0.1, y + s * 0.1, s * 0.8, s * 0.8, "cookie"); for d in [[0.28, 0.32], [0.55, 0.28], [0.43, 0.6]] { plain_oval(x + s * d[0], y + s * d[1], s * 0.17, s * 0.17, "choc"); } }
        "milk" => { plain_rect(x + s * 0.22, y + s * 0.3, s * 0.56, s * 0.62, s * 0.05, "milky"); plain_rect(x + s * 0.3, y + s * 0.08, s * 0.4, s * 0.26, s * 0.06, "milky"); plain_rect(x + s * 0.22, y + s * 0.36, s * 0.56, s * 0.14, 0, "#ffffff"); }
        "apples" => { oval(x + s * 0.12, y + s * 0.22, s * 0.76, s * 0.7, "apple"); plain_sign("leaf", x + s * 0.47, y + s * 0.03, s * 0.34, s * 0.27, "leafy"); }
        "flowers" => { plain_rect(x + s * 0.46, y + s * 0.5, s * 0.08, s * 0.42, s * 0.03, "leafy"); plain_sign("flower", x + s * 0.16, y + s * 0.05, s * 0.68, s * 0.66, "rose"); }
        _ => draw_good(g, x, y, s)
    }
}
fn draw_worker(f) {
    let c = if f.who < 0 { () } else { content("crew", f.who) };
    solid_goo(#{ name: "w" + f.id, x: f.x, y: 0, z: f.z, size: 0.86, color: if c == () { "hero" } else { c.color }, mood: if f.st == "idle" { "happy" } else { "joy" }, turn: f.turn, wears: if c == () { ["chef_hat"] } else { [c.wears] } });
    if f.st != "carry" && f.st != "fill" { return; }
    let a = f.turn.to_radians();
    stand_box(f.x + sin(a) * 0.42, 0.24, f.z + cos(a) * 0.42, 0.4, 0.28, 0.32, "carton", "plain", f.turn, 0, 0);
}

/* ---- Goods, flat, for bubbles, lists, and cards: s wide ---- */

fn draw_good(g, x, y, s) {
    switch g {
        "bread" => { rect(x + s * 0.06, y + s * 0.26, s * 0.88, s * 0.52, s * 0.26, "crust"); for i in 0..3 { plain_rect(x + s * (0.27 + i * 0.18), y + s * 0.34, s * 0.07, s * 0.24, s * 0.035, "crumb", 24); } }
        "jam" => { rect(x + s * 0.2, y + s * 0.26, s * 0.6, s * 0.62, s * 0.13, "jam"); rect(x + s * 0.16, y + s * 0.12, s * 0.68, s * 0.2, s * 0.07, "cloth"); plain_rect(x + s * 0.3, y + s * 0.47, s * 0.4, s * 0.25, s * 0.05, "light"); plain_oval(x + s * 0.43, y + s * 0.52, s * 0.14, s * 0.14, "jam"); }
        "cookies" => { oval(x + s * 0.1, y + s * 0.1, s * 0.8, s * 0.8, "cookie"); for d in [[0.28, 0.3], [0.55, 0.24], [0.42, 0.5], [0.65, 0.52], [0.3, 0.66], [0.55, 0.72]] { plain_oval(x + s * d[0], y + s * d[1], s * 0.12, s * 0.12, "choc"); } }
        "soap" => { rect(x + s * 0.26, y + s * 0.36, s * 0.48, s * 0.54, s * 0.13, "soapy"); rect(x + s * 0.42, y + s * 0.2, s * 0.16, s * 0.2, s * 0.03, "light"); rect(x + s * 0.24, y + s * 0.11, s * 0.36, s * 0.12, s * 0.05, "light"); plain_oval(x + s * 0.4, y + s * 0.52, s * 0.2, s * 0.2, "#ffffffc0"); }
        "toys" => { rect(x + s * 0.06, y + s * 0.56, s * 0.88, s * 0.28, s * 0.13, "toy"); rect(x + s * 0.24, y + s * 0.34, s * 0.46, s * 0.26, s * 0.05, "light"); rect(x + s * 0.42, y + s * 0.1, s * 0.17, s * 0.28, s * 0.04, "button"); }
        "milk" => { rect(x + s * 0.22, y + s * 0.3, s * 0.56, s * 0.62, s * 0.05, "light"); rect(x + s * 0.3, y + s * 0.08, s * 0.4, s * 0.26, s * 0.06, "milky"); plain_rect(x + s * 0.22, y + s * 0.5, s * 0.56, s * 0.24, 0, "milky"); plain_sign("drop", x + s * 0.41, y + s * 0.52, s * 0.18, s * 0.2, "light"); }
        "ice" => { oval(x + s * 0.24, y + s * 0.14, s * 0.52, s * 0.52, "cream"); rect(x + s * 0.18, y + s * 0.46, s * 0.64, s * 0.42, s * 0.1, "tub"); oval(x + s * 0.42, y + s * 0.06, s * 0.16, s * 0.16, "jam"); }
        "apples" => { oval(x + s * 0.12, y + s * 0.22, s * 0.76, s * 0.7, "apple"); plain_rect(x + s * 0.47, y + s * 0.08, s * 0.06, s * 0.22, s * 0.02, "bark"); sign("leaf", x + s * 0.52, y + s * 0.06, s * 0.28, s * 0.22, "leafy"); }
        "carrots" => { sign("leaf", x + s * 0.5, y + s * 0.04, s * 0.38, s * 0.34, "leafy"); sign("drop", x + s * 0.18, y + s * 0.22, s * 0.52, s * 0.72, "carrot", 210); }
        "pie" => { rect(x + s * 0.14, y + s * 0.5, s * 0.72, s * 0.32, s * 0.1, "steel"); oval(x + s * 0.04, y + s * 0.22, s * 0.92, s * 0.46, "crust"); plain_oval(x + s * 0.14, y + s * 0.28, s * 0.72, s * 0.32, "jam"); for i in 0..3 { plain_rect(x + s * (0.28 + i * 0.19), y + s * 0.29, s * 0.06, s * 0.3, s * 0.02, "crumb", 14); } plain_rect(x + s * 0.17, y + s * 0.41, s * 0.66, s * 0.05, s * 0.02, "crumb"); }
        "buns" => { oval(x + s * 0.08, y + s * 0.16, s * 0.84, s * 0.74, "crust"); ring(x + s * 0.22, y + s * 0.25, s * 0.56, s * 0.52, s * 0.07, "choc"); plain_oval(x + s * 0.37, y + s * 0.38, s * 0.26, s * 0.25, "cream"); }
        "flowers" => { plain_rect(x + s * 0.46, y + s * 0.5, s * 0.08, s * 0.42, s * 0.03, "leafy"); sign("flower", x + s * 0.16, y + s * 0.05, s * 0.68, s * 0.66, "rose"); sign("leaf", x + s * 0.5, y + s * 0.62, s * 0.3, s * 0.24, "leafy"); }
        _ => {}
    }
}
fn draw_kind(k, x, y, s) {
    switch k {
        "shelf" => { for i in 0..3 { rect(x, y + s * (0.12 + i * 0.29), s, s * 0.09, s * 0.03, "shelf2"); } for i in 0..3 { rect(x + s * (0.1 + i * 0.28), y + s * 0.23, s * 0.21, s * 0.18, s * 0.04, ["jam", "crust", "soapy"][i]); rect(x + s * (0.1 + i * 0.28), y + s * 0.52, s * 0.21, s * 0.18, s * 0.04, ["cookie", "toy", "jam"][i]); } for i in 0..2 { rect(x + i * s * 0.92, y + s * 0.05, s * 0.08, s * 0.84, s * 0.03, "shelf"); } }
        "fridge" => { rect(x, y + s * 0.3, s, s * 0.55, s * 0.08, "steel"); rect(x + s * 0.07, y + s * 0.37, s * 0.86, s * 0.22, s * 0.05, "icy"); for i in 0..3 { rect(x + s * (0.16 + i * 0.25), y + s * 0.24, s * 0.17, s * 0.28, s * 0.03, ["light", "tub", "milky"][i]); } }
        "stand" => { rect(x + s * 0.06, y + s * 0.42, s * 0.88, s * 0.4, s * 0.07, "crate"); for i in 0..3 { oval(x + s * (0.12 + i * 0.25), y + s * 0.2, s * 0.27, s * 0.27, ["apple", "leafy2", "apple"][i]); } }
        "till" => { rect(x, y + s * 0.52, s, s * 0.34, s * 0.06, "till"); rect(x + s * 0.24, y + s * 0.14, s * 0.52, s * 0.36, s * 0.06, "belt"); rect(x + s * 0.31, y + s * 0.2, s * 0.38, s * 0.23, s * 0.03, "icy"); }
        "oven" => { rect(x + s * 0.66, y, s * 0.16, s * 0.28, s * 0.03, "steel"); rect(x + s * 0.02, y + s * 0.18, s * 0.96, s * 0.7, s * 0.09, "wall"); rect(x + s * 0.16, y + s * 0.38, s * 0.68, s * 0.36, s * 0.12, "belt"); rect(x + s * 0.24, y + s * 0.46, s * 0.52, s * 0.21, s * 0.08, "warm"); }
        "plant" => { for i in 0..3 { sign("leaf", x + s * [0.04, 0.28, 0.5][i], y + s * [0.2, 0.0, 0.2][i], s * 0.46, s * 0.5, if i == 1 { "leafy" } else { "leafy2" }, [-60, -40, 20][i]); } rect(x + s * 0.27, y + s * 0.58, s * 0.46, s * 0.34, s * 0.07, "rose"); }
        _ => {}
    }
}

/* ---- Over the scene ---- */

fn draw_top() {
    let a = -aside();
    rect(a + 0.03, 0.025, 0.285, 0.085, 0.042, "shade"); coins_text(this.coins, a + 0.05, 0.068, 0.05, "light");
    rect(a + 0.33, 0.025, 0.2, 0.085, 0.042, "shade"); sign("heart", a + 0.347, 0.041, 0.054, 0.054, "rose"); text_left("" + this.love.to_int(), a + 0.413, 0.069, 0.046, "light");
    // The day goes by along its own badge
    rect(a + 0.545, 0.025, 0.425, 0.085, 0.042, "shade");
    text_left("Day " + this.day, a + 0.568, 0.06, 0.042, "light"); text_right(if this.t >= 1.0 { "Closed" } else { hour_words(8.0 + this.t * 12.0) }, a + 0.95, 0.06, 0.038, "light");
    rect(a + 0.57, 0.09, 0.375, 0.01, 0.005, "#ffffff38"); rect(a + 0.57, 0.09, 0.375 * limit(this.t, 0.03, 1.0), 0.01, 0.005, "gold");
    let g = this.goal_now(); let at = this.goal_at(g);
    draw_goal_card(g, at, this.goal, 0.122, "star", a);
    if this.theme != "" && this.mode == "open" { let t = day_theme(this.theme); let w = 0.07 + t.name.len() * 0.02 + t.wants.len() * 0.062; rect(a + 0.03, 0.217, w, 0.068, 0.034, fade("till", 0.92)); text_left(t.name, a + 0.055, 0.252, 0.036, "light"); for i in 0..t.wants.len() { draw_good(t.wants[i], a + 0.03 + w - 0.02 - (t.wants.len() - i) * 0.06, 0.224, 0.052); } }
}
fn cross_over(x, y, s) { plain_sign("cross", x + s * 0.45, y + s * 0.45, s * 0.6, s * 0.6, "bad", 0); }
// What's thought of over each head: [where that is on the screen, goods or the thing they walk to, how, for how long yet]
fn draw_bubbles(all) {
    this.look();
    let size = limit(0.7 / this.far, 0.04, 0.075);
    let small = this.far > 15.0;
    for b in all {
        let at = b[0];
        if !this.clear_at(at) { continue; }
        let g = b[1]; let how = b[2]; let s = size * min(b[3] * 5.0, 1.0);
        if type_of(g) == "i64" { let n = this.thing(g); if n < 0 { continue; } g = this.things[n].g; }
        if g == "" { if how == "love" { sign("heart", at.x - s * 0.5, at.y - s, s, s, "rose"); } else if how == "sad" { sign("cloud", at.x - s * 0.6, at.y - s, s * 1.2, s * 0.9, "steel"); } continue; }
        let up = if how == "extra" { (1.7 - b[3]) * 0.02 } else { 0.0 };
        oval(at.x - s * 0.72, at.y - s * 1.25 - up, s * 1.44, s * 1.44, if how == "extra" { "gold" } else { "light" });
        if small { draw_small(g, at.x - s * 0.5, at.y - s * 1.03 - up, s); } else { draw_good(g, at.x - s * 0.5, at.y - s * 1.03 - up, s); }
        if how == "none" { cross_over(at.x - s * 0.5, at.y - s * 1.03, s); }
    }
    for m in this.marks() {
        let s = 0.1 + if m.on { 0.0 } else { abs(wave(2.2, m.id)) * 0.008 };
        plain_rect(m.x - 0.014, m.y + s * 0.38, 0.028, 0.028, 0.004, if m.on { "good" } else { "bad" }, 45);
        rect(m.x - s / 2.0, m.y - s / 2.0, s, s, 0.034, if m.on { "good" } else { "bad" }); rect(m.x - s * 0.42, m.y - s * 0.42, s * 0.84, s * 0.84, 0.028, "light");
        if m.what == "till" { oval(m.x - 0.03, m.y - 0.03, 0.06, 0.06, "gold"); plain_rect(m.x - 0.0045, m.y - 0.015, 0.009, 0.03, mix("gold", "#8a4a00", 0.4)); } else { draw_good(m.what, m.x - 0.032, m.y - 0.032, 0.064); }
        if m.on { sign("check", m.x + 0.012, m.y + 0.006, 0.05, 0.05, "good"); }
    }
}
fn thinks(f) {
    let why = (if f.why == "" { "nice" } else { f.why }).split(" ");
    if f.wish_how == "extra" && f.wish_t > 0.0 { return "Ooh, " + good(f.wish).name.to_lower() + "! That wasn't on my list."; }
    let g = if why.len() > 1 { good(why[1]).name.to_lower() } else { "" };
    switch why[0] {
        "none" => "I can't find any " + g + " here.",
        "empty" => "The " + g + if good(why[1]).many ?? false { " were all gone!" } else { " was all gone!" },
        "far" => "What a long walk. My foot hurts.",
        "line" => "I'm growing roots in this line.",
        "tight" => "Squish! These aisles are a squeeze.",
        "extra" => "I came for " + counted(f.list.len(), "thing") + ". Look at me now!",
        _ => if f.st == "line" { "Just this, please." } else if f.st == "join" { "That's everything. To the till!" } else if f.st == "out" { "Found it all. Bye!" } else { let k = f.look % 4; ["Now, where was it?", "I love a list.", "It smells nice in here.", "Mind my basket!"][k] }
    }
}
fn draw_watch() {
    let n = this.folk.place_of("id", this.watch);
    if n < 0 { this.watch = 0; return; }
    let f = this.folk[n];
    let a = -aside(); let d = card_down();
    rect(a + 0.03, d + 1.13, 0.94, 0.305, 0.05, "panel");
    let look = #{ name: "seen", x: a + 0.045, y: d + 1.17, size: 0.19, color: color_of(f.look), mood: mood_of(f.wish_how, f.wish_t, f.hap, f.st, f.t), eyes: if f.look % 5 == 0 { "slits" } else { "round" } };
    goo_wearing(look, wears_of(f.look));
    text_left(name_for(f), a + 0.255, d + 1.175, 0.05, "ink");
    let words = this.thinks(f); text_left(words, a + 0.255, d + 1.248, fits(words, 0.58, 0.037), "ink");
    // The list, with a check for what they have and a cross for what wasn't there, and then what they picked up on the way
    let all = []; for one in f.list { all.push(one); }
    for g in f.bag { let on = false; for one in f.list { if one[0] == g { on = true; } } if !on { all.push([g, 3]); } }
    let w = min(0.7 / max(all.len(), 1), 0.105);
    for i in 0..all.len() {
        let x = a + 0.255 + i * w; let one = all[i];
        rect(x, d + 1.315, w - 0.012, 0.1, 0.022, if one[1] == 3 { "gold" } else { "faint" });
        let s = min(w - 0.03, 0.066); draw_good(one[0], x + (w - 0.012 - s) / 2.0, d + 1.324, s);
        if one[1] == 1 { sign("check", x + w * 0.4, d + 1.368, 0.045, 0.045, "good"); } else if one[1] == 2 { plain_sign("cross", x + w * 0.42, d + 1.37, 0.04, 0.04, "bad"); } else if one[1] == 3 { sign("heart", x + w * 0.42, d + 1.37, 0.04, 0.04, "rose"); }
    }
    let b = #{ x: a + 0.84, y: d + 1.14, w: 0.13, h: 0.11 }; plain_sign("cross", b.x + 0.035, b.y + 0.025, 0.055, 0.055, "off");
}
fn plate(b, color) { let down = if pressing(b.id) { 0.004 } else { 0.0 }; rect(b.x + down, b.y + down, b.w - down * 2.0, b.h - down * 2.0, min(0.036, b.h * 0.3), color); }
fn draw_glass(b, more) { plate(b, "button"); let x = b.x + b.w / 2.0; let y = b.y + b.h / 2.0; ring(x - 0.036, y - 0.036, 0.055, 0.055, 0.01, "light"); line(x + 0.013, y + 0.013, x + 0.034, y + 0.034, 0.013, "light"); line(x - 0.02, y - 0.0085, x + 0.003, y - 0.0085, 0.008, "light"); if more { line(x - 0.0085, y - 0.02, x - 0.0085, y + 0.003, 0.008, "light"); } }
fn draw_bar(spots) {
    let want = this.goal_now().press ?? "";
    for b in spots {
        let mid = b.y + b.h / 2.0;
        if want == b.id && this.mode == "open" { glow(b.x - 0.01, b.y - 0.01, b.w + 0.02, b.h + 0.02, 0.05, fade("gold", 0.5 + 0.3 * wave(2.0, 0))); }
        switch b.id {
            "plan" => { plate(b, "plan"); draw_kind("shelf", b.x + 0.025, mid - 0.036, 0.074); text("Plan", b.x + 0.19, mid + 0.002, 0.052, "light"); }
            "crew" => { plate(b, "till"); goo(#{ name: "crew bar", x: b.x + 0.018, y: mid - 0.041, size: 0.08, color: "g4", mood: "happy" }); text("Crew", b.x + 0.17, mid + 0.002, 0.045, "light"); }
            "fast" => { plate(b, if this.fast { "good" } else { "button" }); for i in 0..2 { sign("arrow", b.x + 0.024 + i * 0.036, mid - 0.024, 0.048, 0.048, "light"); } }
            "out" => draw_glass(b, false), "in" => draw_glass(b, true),
            _ => {}
        }
    }
}
fn draw_tray(spots) {
    let n = this.thing(this.pick);
    let a = aside();
    if a > 0.0 { rect(a, 1.17, 1.6, 0.41, 0.05, "panel"); } else { rect(-1.0, 1.17, 3.0, 1.6, 0.05, "panel"); }
    if n >= 0 {
        let f = this.things[n]; let c = kind(f.k);
        text_left(if f.g == "" { c.name } else { good(f.g).name }, a + 0.04, 1.215, 0.045, "ink");
        let words = if f.g == "" { c.says } else { "Goes with " + good(good(f.g).mate).name.to_lower() + if is_treat(f.g) { ". A treat" } else { "" } };
        text_right(words, a + 0.96, 1.215, fits(words, 0.56, 0.036), "soft");
        if c.cap == 0 { text(if f.k == "till" { "Drag it anywhere. The line starts at its left end." } else { "Goos notice more beside it. Drag it to a treat." }, a + 0.5, 1.34, 0.038, "ink"); }
    }
    for b in spots {
        let mid = b.x + b.w / 2.0; let at = b.id.split(" ");
        switch at[0] {
            "buy" => {
                let c = kind(at[1]); let on = this.goal >= c.from; let price = this.price_of(at[1]);
                plate(b, if on { "light" } else { "faint" });
                draw_kind(at[1], mid - 0.042, b.y + 0.016, 0.084);
                text(c.name, mid, b.y + 0.122, fits(c.name, b.w - 0.02, 0.038), if on { "ink" } else { "off" });
                if on { coins_text(price, mid - coins_wide(price, 0.036) / 2.0, b.y + 0.166, 0.036, if price <= this.coins { "good" } else { "bad" }); } else { text("Later", mid, b.y + 0.166, 0.034, "off"); }
            }
            "sell" => {
                let on = n >= 0 && this.things[n].g == at[1];
                plate(b, if on { "good" } else { "light" }); draw_good(at[1], mid - 0.042, b.y + 0.014, 0.084);
                text(good(at[1]).name, mid, b.y + 0.125, fits(good(at[1]).name, b.w - 0.02, 0.034), if on { "light" } else { "ink" });
                if this.on_show(at[1]) && !on { sign("check", b.x + b.w - 0.05, b.y + 0.01, 0.04, 0.04, "good"); }
            }
            "turn" => draw_button(b, "Turn", "button", true),
            "away" => draw_button(b, "Put away", "off", true),
            "ready" => draw_button(b, if this.card { "Open" } else { "Done" }, "good", true),
            "out" => draw_glass(b, false), "in" => draw_glass(b, true),
            "room" => {
                for r in rooms() { if r.id != at[1] { continue; } plate(b, if r.cost <= this.coins { "plan" } else { "shade" }); text(r.name, mid, b.y + 0.042, fits(r.name, b.w - 0.04, 0.04), "light"); coins_text(r.cost, mid - coins_wide(r.cost, 0.04) / 2.0, b.y + 0.09, 0.04, "light"); }
            }
            _ => {}
        }
    }
}
fn draw_crew() {
    plain_rect(-2.0, -0.6, 5.0, 3.2, fade("#141030", 0.4));
    rect(0.02, 0.215, 0.96, 1.345, 0.06, "panel"); text("The crew", 0.5, 0.278, 0.062, "ink");
    let list = content("crew");
    for i in 0..list.len() {
        let c = list[i]; let b = crew_box(i); b.id = "hire " + i; let on = this.hired(i) > 0; let ready = this.goal >= c.from;
        plate(b, if on { mix("good", "light", 0.72) } else { "light" });
        goo_wearing(#{ name: "crew" + i, x: b.x + 0.02, y: b.y + 0.02, size: 0.112, color: c.color, mood: if on { "joy" } else { "happy" } }, [c.wears]);
        text_left(c.name, b.x + 0.17, b.y + 0.037, 0.045, "ink"); text_right(switch c.role { "stock" => "Fills shelves", "cash" => "Minds a till", _ => "Stands at the door" }, b.x + b.w - 0.02, b.y + 0.037, 0.034, "soft");
        text_left(c.says, b.x + 0.17, b.y + 0.078, fits(c.says, 0.7, 0.036), "ink");
        if on { sign("check", b.x + 0.168, b.y + 0.096, 0.042, 0.042, "good"); text_left("Works here. Tap for a break", b.x + 0.215, b.y + 0.118, 0.034, "good"); }
        else if ready { let p = this.hire_cost(c); coins_text(p, b.x + 0.17, b.y + 0.118, 0.04, if p <= this.coins { "good" } else { "bad" }); } else { text_left("Later", b.x + 0.17, b.y + 0.118, 0.036, "off"); }
    }
    draw_button(#{ x: 0.3, y: 1.42, w: 0.4, h: 0.12 }, "Done");
}
// What was said most today, the worst of it first: [why, how many]
fn heard() {
    let bad = []; let glad = [];
    for why in this.said_all.keys() { if why == "nice" || why == "extra" { glad.push([why, this.said_all[why]]); } else { bad.push([why, this.said_all[why]]); } }
    let more = |a, b| b[1] - a[1];
    bad.sort(more); glad.sort(more);
    let all = bad.extract(0, 2); for g in glad { if all.len() < 3 { all.push(g); } }
    all
}
fn report(why) {
    let at = why.split(" "); let g = if at.len() > 1 { good(at[1]).name.to_lower() } else { "" };
    switch at[0] {
        "none" => ["\"No " + g + " anywhere!\"", "Put some out in Plan"],
        "empty" => ["\"No " + g + " left!\"", "Fill it sooner, or put out more"],
        "far" => ["\"Such a long walk!\"", "Bring what's on most lists closer"],
        "line" => ["\"That line!\"", "Mind the till, or add another"],
        "tight" => ["\"It's a squeeze!\"", "Leave wider aisles"],
        "extra" => ["\"I found more than I came for!\"", "Treats by the way do that"],
        _ => ["\"They had it all!\"", ""]
    }
}
fn draw_end() {
    plain_rect(-2.0, -0.6, 5.0, 3.2, fade("#141030", 0.36));
    rect(0.04, 0.3, 0.92, 1.14, 0.07, "panel");
    rect(0.03, 0.285, 0.94, 0.12, 0.03, "good"); text("Day " + this.day + " is done", 0.5, 0.348, 0.066, "light");
    goo_wearing(#{ name: "end you", x: 0.08, y: 0.44, size: 0.2, color: "hero", mood: "joy" }, ["chef_hat"]);
    coins_text(this.earned, 0.33, 0.49, 0.09, "ink");
    let than = if this.record { "The best day yet!" } else if this.day < 2 { "from " + counted(this.came, "shopper") } else if this.earned >= this.was { short(this.earned - this.was) + " more than yesterday" } else { "Yesterday made " + short(this.was) };
    text_left(than, 0.335, 0.57, fits(than, 0.58, 0.04), if this.record { "good" } else { "soft" });
    sign("heart", 0.335, 0.6, 0.05, 0.05, "rose"); text_left("" + this.love.to_int(), 0.395, 0.627, 0.042, "ink"); sign("star", 0.51, 0.6, 0.05, 0.05, "gold"); text_left(counted(this.extras_today, "extra") + " sold", 0.57, 0.627, 0.038, "ink");
    text_left("What they said", 0.09, 0.71, 0.042, "soft");
    let all = this.heard();
    for i in 0..all.len() {
        let y = 0.74 + i * 0.128; let r = report(all[i][0]); let glad = all[i][0] == "nice" || all[i][0] == "extra";
        rect(0.08, y, 0.84, 0.118, 0.03, "faint");
        goo(#{ name: "said" + i, x: 0.095, y: y + 0.017, size: 0.085, color: ["g2", "g5", "g7"][i], mood: if glad { "joy" } else { "worried" } });
        text_left(r[0], 0.2, y + 0.04, fits(r[0], 0.58, 0.04), "ink"); if r[1] != "" { text_left(r[1], 0.2, y + 0.084, fits(r[1], 0.6, 0.034), "good"); }
        text_right("x" + all[i][1], 0.9, y + 0.058, 0.042, "soft");
    }
    // What's coming, so the store can be made ready for it
    let t = day_theme(this.then);
    if t == () { let g = this.goal_now(); sign("star", 0.09, 1.15, 0.065, 0.065, "gold"); text_left("Next up", 0.17, 1.163, 0.036, "soft"); text_left(g.says, 0.17, 1.208, fits(g.says, 0.72, 0.042), "till"); }
    else { text_left("Tomorrow: " + t.name, 0.09, 1.165, 0.042, "till"); text_left(t.says, 0.09, 1.215, fits(t.says, 0.6, 0.034), "soft"); for i in 0..t.wants.len() { draw_good(t.wants[i], 0.9 - (t.wants.len() - i) * 0.078, 1.148, 0.07); } }
    let s = this.spots(); draw_button(s[0], "Day " + (this.day + 1), "button", true); draw_button(s[1], "Plan", "plan", true);
}

// While planning, a heart where two things that go together touch
fn draw_pairs() {
    this.look();
    for i in 0..this.things.len() { if this.carry != () && this.carry.id == this.things[i].id { continue; } let m = this.mate_by(i); if m == () { continue; } let at = on_screen(m[0], 0.95, m[1]); if this.clear_at(at) { let s = 0.06 + wave(1.5, i) * 0.004; oval(at.x - s * 0.7, at.y - s * 0.7, s * 1.4, s * 1.4, "light"); sign("heart", at.x - s * 0.45, at.y - s * 0.42, s * 0.9, s * 0.9, "rose"); } }
}
fn draw() {
    this.look();
    let thoughts = this.draw_store();
    if this.mode == "plan" { this.draw_pairs(); }
    if this.mode == "plan" { this.draw_top(); this.draw_tray(this.spots()); if this.carry != () && this.carry.why != "" { hint(this.carry.why, 0.27); } else { this.draw_note(0.235); } if this.talking() { this.draw_talk(); } return; }
    if this.card { this.draw_end(); return; }
    this.draw_bubbles(thoughts);
    this.draw_top();
    if this.talking() { this.draw_talk(); return; }
    if this.away != () { this.draw_welcome("hero"); return; }
    if this.crewing { this.draw_crew(); this.draw_note(0.13); return; }
    this.draw_bar(this.spots());
    if this.watch != 0 { this.draw_watch(); }
    this.draw_note(if this.theme != "" { 0.3 } else { 0.222 });
}

/* ---- A demo: a store that does well is looked after, and made better at night ---- */

fn watch_start() {
    let show = content("show");
    this.told = content("tale").keys(); this.talk = []; this.began = true;
    this.day = 9; this.t = 0.66; this.shown = false; this.goal = 14; this.coins = 900 + random(500); this.love = 72.0; this.open = ["shop", "west"]; this.version += 1;
    this.things = [];
    for s in show { this.put_out(s[0], s[1], s[2], s[3], s[4], if holds(s[0]) { cap(s[0]) - random(5) } else { 0 }); }
    this.lay_out();
    for n in [0, 3] { let c = content("crew", n); let w = worker(c.role, n, 15.5, 4.5); w.paid = c.cost; w.pace = 3.0; this.folk.insert(this.workers(), w); this.hands = this.count_hands(); }
    this.crowd = this.how_many(); this.cx = 9.5; this.cz = 7.6; this.far = 14.0; this.acts = 0; this.plan = [];
    for i in 0..5 { this.new_shopper(); }
}
fn next_press() {
    if this.carry != () { return (); }
    this.acts = (this.acts ?? 0) + 1;
    let next = this.from_plan();
    if next != () { return next; }
    if this.card && this.mode != "plan" { if this.shown { return "next"; } this.shown = true; this.plan = [["wait", 3.5], "plan", ["wait", 1.0]]; return this.from_plan(); }
    if this.mode == "plan" {
        // Buys something it can pay for, carries it beside what it goes with, and sells something new
        if this.pick == 0 && this.coins > 150 && this.things.len() < 22 { this.plan = ["buy " + pick(["shelf", "stand", "fridge", "plant"]), ["wait", 1.0]]; return this.from_plan(); }
        if this.pick != 0 { let to = this.better_place(); this.moved_to = true; if to != () { return to; } }
        return ["spot", "ready"];
    }
    if this.crewing { return ["spot", "close"]; }
    for m in this.marks() { if !m.on { return #{ act: ["press", m.x, m.y], aim: 0.5, rest: 0.4 }; } }
    switch this.acts % 12 {
        2 | 7 => { this.look(); for f in this.folk { if f.role != () || f.st != "seek" || this.watch != 0 { continue; } let at = on_screen(f.x, 0.35, f.z); if at != () && at.x > 0.1 && at.x < 0.9 && at.y > 0.4 && at.y < 1.05 { return #{ act: ["press", at.x, at.y], aim: 0.3, rest: 3.0 }; } } return ["wait", 0.8]; }
        4 | 9 => { if this.watch != 0 { return ["spot", "unwatch"]; } return ["wait", 0.8]; }
        5 => { return ["spot", "in"]; }
        8 => { return ["spot", "out"]; }
        11 => { return if this.cx > 10.0 { ["pull", 0.35, 0.9, 0.6, 0.88] } else { ["pull", 0.65, 0.9, 0.35, 0.88] }; }
        _ => { return ["wait", 1.2]; }
    }
}
// A drag that takes what's picked to a free place beside what it goes with
fn better_place() {
    if this.moved_to ?? false { this.moved_to = false; return (); }
    let n = this.thing(this.pick); if n < 0 { return (); }
    let f = this.things[n]; let g = f.g; let best = (); let least = 6.0;
    this.look();
    let m = middle(f); let from = on_screen(m[0], 0.4, m[1]);
    if from == () || from.x < 0.05 || from.x > 0.95 || from.y < 0.3 || from.y > 1.1 { return (); }
    for o in this.things {
        if o.id == f.id || o.g == "" || (g != "" && good(g).mate != o.g) || (g == "" && !is_treat(o.g)) { continue; }
        for dx in -3..4 { for dz in -3..4 {
            let far = distance(0, 0, dx, dz); if far >= least || far < 1.5 { continue; }
            let to = on_screen(m[0] + o.x + dx - f.x, 0.4, m[1] + o.z + dz - f.z);
            if to == () || to.x < 0.08 || to.x > 0.92 || to.y < 0.32 || to.y > 1.08 { continue; }
            if this.why_not(f.id, f.k, o.x + dx, o.z + dz, f.t) == "" { least = far; best = ["pull", from.x, from.y, to.x, to.y]; }
        } }
    }
    best
}
