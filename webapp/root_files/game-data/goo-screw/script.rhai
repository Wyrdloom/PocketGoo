// Goo Screw. A plate is #{ x, y, z, w, h, a, look, there }: its middle, how far it is from the wood, its sides, and its
// turn in degrees. A screw is #{ plate, x, y, c, at }: its plate, place, and color, and where it is now: "in", "spare",
// "box", or "gone", with the box or hole it's in as `to` and `slot`. `boxes` are the colors in the order they come, with
// the ones up to `came` having been opened, and `open` has the two that are. `way` is an order that works, for the tests.

fn start(puzzle) {
    let game = #{ stage: 1 };
    game.build();
    game
}

/* ---- Making a board ---- */

// Whether a point is on a plate, or that far from it.
fn on_plate(p, x, y, more) {
    let a = p.a.to_radians();
    let dx = x - p.x;
    let dy = y - p.y;
    abs(dx * cos(a) + dy * sin(a)) < p.w / 2 + more && abs(dy * cos(a) - dx * sin(a)) < p.h / 2 + more
}

// A plate's places for screws, near its corners or its ends
fn holes(p, many) {
    let a = p.a.to_radians();
    let w = p.w / 2 - 0.42;
    let h = p.h / 2 - 0.42;
    let all = if many == 2 { [[-w, 0.0], [w, 0.0]] } else if many == 3 { [[-w, h], [w, h], [0.0, -h]] } else { [[-w, h], [w, h], [w, -h], [-w, -h]] };
    let out = [];
    for s in all { out.push([p.x + s[0] * cos(a) - s[1] * sin(a), p.y + s[0] * sin(a) + s[1] * cos(a)]); }
    out
}

// A board at once, for a game that's opened. One that comes after another is made a plate at a time, in `on_frame`
fn build() { this.begin_board(); while this.phase == "build" { this.add_plate(); } }
fn begin_board() {
    this.phase = "build"; this.turn = 0; this.boxes = []; this.open = [#{ box: 0, n: 0 }, #{ box: 1, n: 0 }]; this.spares = []; this.came = 0; this.way = [];
    this.wait = 0.0; this.falls = []; this.plates = []; this.screws = []; this.taken = 0; this.time = 0.0;
    this.order = []; this.tip = (); this.seek = (); this.hints = 0;
}
// Lays the next plate where it makes the best puzzle, or once they're all there, picks the colors
fn add_plate() {
    let many = min(4 + this.stage / 2, 11);
    let i = this.plates.len();
    if i == many || this.turn == many * 3 { this.finish_board(); return; }
    this.turn += 1;
    let best = ();
    let least = 999;
    for tries in 0..14 {
        // Big plates first, then smaller ones and bars over them
        let kind = if i == 0 { 0 } else if i == 1 { 1 } else { random(4) + 1 };
        let p = switch kind {
            0 => #{ w: 5.4, h: 4.4, a: 0 },
            1 => #{ w: 3.0 + random() * 1.2, h: 2.4 + random() * 0.8, a: random(3) * 15 - 15 },
            2 => #{ w: 2.4, h: 2.3, a: random(4) * 15 },
            _ => #{ w: 2.6 + random() * 2.2, h: 0.95, a: random(12) * 15 }
        };
        let half_w = (abs(p.w * cos((p.a * 1.0).to_radians())) + abs(p.h * sin((p.a * 1.0).to_radians()))) / 2;
        let half_h = (abs(p.w * sin((p.a * 1.0).to_radians())) + abs(p.h * cos((p.a * 1.0).to_radians()))) / 2;
        if half_w > 3.3 || half_h > 3.9 { continue; }
        p.a = p.a * 1.0;
        p.x = (random() * 2.0 - 1.0) * (3.3 - half_w);
        p.y = 1.35 + (random() * 2.0 - 1.0) * (3.9 - half_h);
        p.many = if p.h < 1.0 { 2 } else if i < 2 { 4 } else { 3 + random(2) };
        let bad = 0;
        // No screw may be half under its edge
        for s in this.screws { if on_plate(p, s.x, s.y, 0.42) && !on_plate(p, s.x, s.y, -0.3) { bad += 100; break; } }
        // (As soon as it can't be the best any more, there's no need to look on)
        if bad >= least { continue; }
        let own = holes(p, p.many);
        for h in own { for s in this.screws { if distance(h[0], h[1], s.x, s.y) < 0.75 { bad += 100; break; } } if bad >= least { break; } for q in this.plates { if on_plate(q, h[0], h[1], 0.3) { bad += 1; } } }
        if bad >= least { continue; }
        // Plates that overlap make it a puzzle
        let over = 0;
        for s in this.screws { if on_plate(p, s.x, s.y, 0.0) { over += 1; } }
        bad += if i > 0 && over == 0 { 4 } else if over > 3 { over } else { 0 };
        if bad < least { least = bad; best = p; }
    }
    if best == () || least >= 100 { return; }
    let p = best;
    // As far out as what's under it needs
    let z = 0.0;
    let points = []; let ca = cos(p.a.to_radians()); let sa = sin(p.a.to_radians());
    for u in 0..7 { for v in 0..5 { let dx = (u / 6.0 - 0.5) * p.w; let dy = (v / 4.0 - 0.5) * p.h; points.push([p.x + dx * ca - dy * sa, p.y + dx * sa + dy * ca]); } }
    for q in this.plates {
        // (Too far off to touch, or already lower than something else that does)
        if q.z + 0.24 <= z || distance(p.x, p.y, q.x, q.y) > (p.w + p.h + q.w + q.h) / 2.0 { continue; }
        let touch = false;
        for at in points { if on_plate(q, at[0], at[1], 0.05) { touch = true; break; } }
        if touch { z = max(z, q.z + 0.24); }
    }
    p.z = z; p.there = true; p.look = i % 6 + 1;
    let id = this.plates.len();
    this.plates.push(p);
    for h in holes(p, p.many) { this.screws.push(#{ plate: id, x: h[0], y: h[1], c: 0, at: "in", to: 0, slot: 0 }); }
}
fn finish_board() {
    // Boxes hold three, so there have to be threes of screws
    let i = this.screws.len() - 1;
    while this.screws.len() % 3 != 0 && i >= 0 {
        let left = 0;
        for s in this.screws { if s.plate == this.screws[i].plate { left += 1; } }
        if left > 2 { this.screws.remove(i); }
        i -= 1;
    }
    this.color();
    this.phase = "play";
}

// Takes the screws out in an order that can be done, and gives each a box in turn, so the board can always be won.
fn color() {
    let state = this.plates;
    let left = [];
    let out = [];
    for p in state { left.push(0); }
    for i in 0..this.screws.len() {
        let s = this.screws[i]; left[s.plate] += 1; out.push(false);
        let over = []; for k in s.plate + 1..this.plates.len() { if on_plate(this.plates[k], s.x, s.y, 0.0) { over.push(k); } }
        this.screws[i].over = over;
    }
    this.way = [];
    let last = -1;
    for turn in 0..this.screws.len() {
        let can = [];
        for i in 0..this.screws.len() { if !out[i] && is_free(this.screws[i], this.plates, left) { can.push(i); } }
        // (Often from the same plate as before, as a person would)
        let same = [];
        for i in can { if this.screws[i].plate == last { same.push(i); } }
        let pick = if same.len() > 0 && random() < 0.6 { same[random(same.len())] } else { can[random(can.len())] };
        out[pick] = true;
        last = this.screws[pick].plate;
        left[last] -= 1;
        this.way.push(pick);
    }
    let total = this.screws.len() / 3;
    this.boxes = [];
    let colors = min(4 + this.stage / 4, 6);
    for b in 0..total {
        let c = random(colors) + 1;
        for tries in 0..20 { let near = false; for k in max(b - 3, 0)..b { if this.boxes[k] == c { near = true; } } if !near { break; } c = random(colors) + 1; }
        this.boxes.push(c);
    }
    // Which box each goes to. Some are for a box that comes later, and wait in a spare hole until then.
    let room = [];
    for b in this.boxes { room.push(3); }
    let inside = room;
    for i in 0..inside.len() { inside[i] = 0; }
    let first = [0, 1];
    let next = 2;
    let early = 0;
    let most = min(1 + this.stage / 3, 3);
    for id in this.way {
        let can = [];
        for b in first { if b < total && room[b] > 0 { can.push(b); } }
        let b = -1;
        if early < most && random() < 0.35 || can.len() == 0 { for k in next..min(next + 2, total) { if room[k] > 0 { b = k; break; } } }
        if b < 0 { b = if can.len() > 0 { can[random(can.len())] } else { let k = 0; while room[k] == 0 { k += 1; } k }; }
        room[b] -= 1;
        this.screws[id].c = this.boxes[b];
        if first.contains(b) { inside[b] += 1; } else { early += 1; }
        // Full boxes leave, and what waited goes into the ones that come
        for turn in 0..3 { for k in 0..2 { if first[k] < total && inside[first[k]] == 3 { first[k] = next; if next < total { let waited = 3 - room[next]; inside[next] = waited; early -= waited; } next += 1; } } }
    }
    this.open = [];
    for k in 0..2 { this.open.push(#{ box: k, n: 0 }); }
    this.came = min(2, total);
    this.spares = [];
    for i in 0..setting("spares") - (if this.stage < 5 { 0 } else if this.stage < 11 { 1 } else { 2 }) { this.spares.push(-1); }
}

// Whether nothing is over a screw. `left` has how many screws each plate still has.
fn is_free(s, plates, left) {
    // (`over` has the plates over it, except on boards saved by an earlier version)
    if s.over != () { for i in s.over { if left[i] > 0 { return false; } } return true; }
    for i in s.plate + 1..plates.len() { if left[i] > 0 && on_plate(plates[i], s.x, s.y, 0.0) { return false; } }
    true
}

fn left_in() { let left = []; for p in this.plates { left.push(0); } for s in this.screws { if s.at == "in" { left[s.plate] += 1; } } left }

/* ---- Playing ---- */

fn buttons() { if this.phase == "won" { [["on", "Board " + (this.stage + 1)]] } else { [["back", "Take it back", "Go back to where it can still be done"], ["on", "Again", "Start this board again"]] } }
fn spots() {
    if this.phase == "build" { return []; }
    if this.phase != "play" { return if this.wait > 0.0 { [] } else { card_spots(this.buttons()) }; }
    look();
    let left = this.left_in();
    let all = [#{ id: "hint", x: 0.36, y: 0.035, w: 0.2, h: 0.085, label: "Show a good screw" }];
    for i in 0..this.screws.len() {
        let s = this.screws[i];
        if s.at != "in" || !is_free(s, this.plates, left) { continue; }
        let at = on_screen(s.x, s.y, this.plates[s.plate].z + 0.35);
        all.push(#{ id: "s" + i, x: at.x - 0.052, y: at.y - 0.052, w: 0.104, h: 0.104, label: name_of(s.c) + " screw" });
    }
    all
}

fn name_of(c) { ["", "Yellow", "Red", "Blue", "Green", "Purple", "Pink"][c] }

fn on_spot(id) {
    if id == "on" { sound("tap"); if this.phase == "won" { this.stage += 1; } this.begin_board(); return true; }
    if id == "back" { sound("tap"); this.phase = "play"; this.begin_seek(true); return true; }
    if id == "hint" { return this.hint_pressed(); }
    this.take(parse_int(id.sub_string(1)))
}

// Takes a screw out. `quiet` is for going back, when the ones before are taken again unseen
fn take(i) { this.take(i, false) }
fn take(i, quiet) {
    let s = this.screws[i];
    this.tip = (); this.seek = ();
    let to = -1;
    for k in 0..2 { if this.open[k].box < this.boxes.len() && this.open[k].n < 3 && this.boxes[this.open[k].box] == s.c { to = k; break; } }
    if to >= 0 { this.put(i, to); if !quiet { sound("out"); } }
    else {
        let hole = -1;
        for k in 0..this.spares.len() { if this.spares[k] < 0 { hole = k; break; } }
        if hole < 0 { this.phase = "lost"; this.wait = 0.5; sound("lose"); shake(0.4); return true; }
        this.spares[hole] = i;
        this.screws[i].at = "spare"; this.screws[i].slot = hole;
        if !quiet { sound("spare"); }
    }
    this.taken += 1;
    if this.order != () { this.order.push(i); }
    let left = this.left_in();
    if left[s.plate] == 0 {
        this.plates[s.plate].there = false;
        if !quiet { this.falls.push(#{ plate: s.plate, t: 0.0 }); sound("fall"); }
    }
    this.fill(quiet);
    if this.taken == this.screws.len() {
        this.phase = "won"; this.wait = 1.1;
        sound("win");
        fireworks(["s1", "s2", "s3", "s4"], 0.5);
    }
    true
}

fn put(i, k) { this.screws[i].at = "box"; this.screws[i].to = this.open[k].box; this.screws[i].slot = this.open[k].n; this.open[k].n += 1; }

// A full box leaves, and the next one takes what's been waiting for it.
fn fill(quiet) {
    let again = true;
    while again {
        again = false;
        for k in 0..2 {
            if this.open[k].n < 3 { continue; }
            for i in 0..this.screws.len() { if this.screws[i].at == "box" && this.screws[i].to == this.open[k].box { this.screws[i].at = "gone"; } }
            if !quiet {
                let at = on_screen_box(k);
                burst(at.x, at.y, "s" + this.boxes[this.open[k].box], 16);
                sound("full");
            }
            this.open[k] = #{ box: this.came, n: 0 };
            this.came += 1;
            again = true;
        }
        for h in 0..this.spares.len() {
            let i = this.spares[h];
            if i < 0 { continue; }
            for k in 0..2 { if this.open[k].box < this.boxes.len() && this.open[k].n < 3 && this.boxes[this.open[k].box] == this.screws[i].c { this.spares[h] = -1; this.put(i, k); again = true; break; } }
        }
    }
}

/* ---- Hints. For the search, how things stand is a list: a bit for each screw that's out, how many of those wait in a hole,
   the first open box and what's in it, the second one and what's in it, and how many boxes have come ---- */

fn at_first() { [0, 0, 0, 0, 1, 0, min(2, this.boxes.len())] }
// How things stand once a screw is out, or () when it has no hole to wait in
fn stands(at, i) {
    let c = this.screws[i].c; let total = this.boxes.len();
    at[0] |= 1 << i;
    let k = if at[2] < total && at[3] < 3 && this.boxes[at[2]] == c { 2 } else if at[4] < total && at[5] < 3 && this.boxes[at[4]] == c { 4 } else { 0 };
    if k == 0 { at[1] += 1; return if at[1] > this.spares.len() { () } else { at }; }
    at[k + 1] += 1;
    if at[k + 1] < 3 { return at; }
    // A box is full. What waits for the next one goes into it, and may fill that too
    let waits = [0, 0, 0, 0, 0, 0, 0];
    for j in 0..this.screws.len() { if (at[0] & (1 << j)) != 0 { waits[this.screws[j].c] += 1; } }
    for b in 0..min(at[6], total) { waits[this.boxes[b]] -= if b == at[2] { at[3] } else if b == at[4] { at[5] } else { 3 }; }
    while at[3] == 3 || at[5] == 3 {
        for k in [2, 4] {
            if at[k + 1] < 3 { continue; }
            at[k] = at[6]; at[k + 1] = 0; at[6] += 1;
            if at[k] >= total { continue; }
            let c = this.boxes[at[k]]; let n = min(waits[c], 3);
            waits[c] -= n; at[1] -= n; at[k + 1] = n;
        }
    }
    at
}
fn screws_from(at) {
    if at[0] == (1 << this.screws.len()) - 1 { return true; }
    let left = []; for p in this.plates { left.push(0); }
    let inside = [];
    for i in 0..this.screws.len() { if (at[0] & (1 << i)) == 0 { left[this.screws[i].plate] += 1; inside.push(i); } }
    let wait = []; let soon = [];
    let next = if at[6] < this.boxes.len() { this.boxes[at[6]] } else { 0 };
    for i in inside {
        let s = this.screws[i];
        if !is_free(s, this.plates, left) { continue; }
        let to = this.stands(at, i);
        // One that goes right into a box never does harm
        if to != () && to[1] <= at[1] { return [[i, to]]; }
        if to != () { if s.c == next || left[s.plate] == 1 { soon.push([i, to]); } else { wait.push([i, to]); } }
    }
    soon + wait
}
fn on_key(key) { if key == "h" && this.phase == "play" { this.on_spot("hint") } else { false } }
fn hint_pressed() {
    if this.seek != () { return false; }
    if this.tip != () { if this.tip.back != () { this.go_back(this.tip.back); return true; } if this.tip.screw != () { return this.take(this.tip.screw); } }
    this.hints = (this.hints ?? 0) + 1;
    this.begin_seek(false);
    "keep"
}
// `goes` is whether it goes back by itself when nothing works from here
fn begin_seek(goes) {
    this.tip = ();
    if this.order == () { this.tip = #{ says: "Undo takes back as many steps as you like" }; return; }
    let at = this.at_first(); let all = [at];
    for i in this.order { at = this.stands(at, i); all.push(at); }
    this.seek = #{ all: all, asked: 0, goes: goes };
}
fn go_back(n) {
    let order = this.order; order.truncate(order.len() - n);
    for i in 0..this.screws.len() { this.screws[i].at = "in"; this.screws[i].to = 0; this.screws[i].slot = 0; }
    for i in 0..this.plates.len() { this.plates[i].there = true; }
    for i in 0..this.spares.len() { this.spares[i] = -1; }
    this.open = [#{ box: 0, n: 0 }, #{ box: 1, n: 0 }]; this.came = min(2, this.boxes.len()); this.taken = 0; this.falls = []; this.order = [];
    for i in order { this.take(i, true); }
    this.tip = (); sound("tap");
}
// A little of the looking each moment
fn seek_on() {
    let seek = this.seek; let last = seek.all.len() - 1;
    let found = this.search_deep("screws", "screws_from", seek.all[last], 12);
    seek.asked += 1;
    if found.left > 0 {
        let back = this.order.len() - last; let goes = seek.goes;
        this.seek = ();
        if back > 0 && goes { this.go_back(back); this.tip = #{ says: "It can still be done from here" }; return; }
        this.tip = if back > 0 { #{ back: back, says: "Nothing works from here. Hint again goes back " + counted(back, "screw") } }
            else { let i = found.steps[0][0]; #{ screw: i, says: if found.steps[0][1][1] > seek.all[last][1] { "This one, though it has to wait in a hole" } else { "This one next. Hint again takes it out" } } };
        sound("idea");
        return;
    }
    if found.done || seek.asked > 150 { if last == 0 { this.seek = (); this.tip = #{ says: "Undo takes back as many steps as you like" }; return; } seek.all.pop(); seek.asked = 0; }
    this.seek = seek;
}

fn on_frame(seconds) {
    if this.phase == "build" { this.add_plate(); return true; }
    if this.seek != () { this.seek_on(); }
    this.wait = max(this.wait - seconds, 0.0);
    let i = 0;
    while i < this.falls.len() { this.falls[i].t += seconds; if this.falls[i].t > 1.4 { this.falls.remove(i); } else { i += 1; } }
    this.falls.len() > 0 || this.wait > 0.0 || this.seek != ()
}

/* ---- The demo ---- */

fn watch_start() { this.stage = 8 + random(8); this.begin_board(); }
fn next_press() {
    if this.phase == "build" { return (); }
    if this.phase != "play" { if this.wait > 0.0 { return (); } if this.end_seen != true { this.end_seen = true; return ["wait", 3.0]; } return "next"; }
    if this.taken == 0 && this.end_seen != false { this.end_seen = false; return ["wait", 1.4]; }
    #{ act: ["spot", "s" + this.way[this.taken]], aim: 0.75, rest: 0.45 }
}

fn finished() { false }
fn status() { if this.phase == "build" { return "Board " + this.stage + " is being put together"; } "Board " + this.stage + ". " + counted(this.screws.len() - this.taken, "screw") + " left" + (if this.phase == "lost" { ". No spare hole left. Undo, or start again" } else { "" }) }

/* ---- Drawing. The board faces the player: X goes right, Y up, and Z out of the wood ---- */

fn look() { camera(0.0, 1.0, 21.0, 0.0, 0.0, 0.0, 22); }
fn box_x(k) { if k == 0 { -1.42 } else { 1.42 } }
fn on_screen_box(k) { look(); on_screen(box_x(k), -5.35, 0.3) }

fn draw() {
    look();
    sky("sky", "low");
    // A wall of large, still cogs, far enough back to be faint
    if model("cogs") {
        for i in 0..7 {
            let x = [-3.6, 3.4, -0.4, 3.9, -3.9, 0.6, -2.2][i]; let y = [4.2, 5.6, 0.6, 0.4, -1.8, -4.4, 8.0][i]; let s = [3.4, 2.8, 3.8, 2.6, 3.0, 3.4, 2.4][i]; let c = mix("sky", "low", 0.25 + (i % 3) * 0.18);
            for k in 0..5 { solid_block(#{ x: x, y: y, z: -3.2, w: s * 1.14, h: s * 0.17, d: 0.3, round: 0.06, roll: k * 36.0 + i * 9.0, color: c }); }
            solid_can(#{ x: x, y: y, z: -3.15, w: s, h: 0.4, round: 0.08, tilt: 90, color: c }); solid_can(#{ x: x, y: y, z: -2.95, w: s * 0.62, h: 0.1, tilt: 90, color: mix(c, "sky", 0.45) }); solid_can(#{ x: x, y: y, z: -2.88, w: s * 0.24, h: 0.1, tilt: 90, color: mix(c, "light", 0.3) });
        }
        // Brass on their hubs, and a brass frame with bolts around the board
        for i in 0..7 { let x = [-3.6, 3.4, -0.4, 3.9, -3.9, 0.6, -2.2][i]; let y = [4.2, 5.6, 0.6, 0.4, -1.8, -4.4, 8.0][i]; let s = [3.4, 2.8, 3.8, 2.6, 3.0, 3.4, 2.4][i]; solid_can(#{ x: x, y: y, z: -2.8, w: s * 0.13, h: 0.12, round: 0.03, tilt: 90, color: "p6" }); for k in 0..6 { let a = k * 1.0472; solid_can(#{ x: x + sin(a) * s * 0.4, y: y + cos(a) * s * 0.4, z: -2.94, w: s * 0.09, h: 0.08, tilt: 90, color: mix("sky", "ink", 0.3) }); } }
        for s in [-1, 1] { solid_block(#{ x: s * 3.62, y: 1.32, z: -0.2, w: 0.16, h: 8.3, d: 0.34, round: 0.06, color: "p6" }); solid_block(#{ x: 0, y: 1.32 + s * 4.1, z: -0.2, w: 7.4, h: 0.16, d: 0.34, round: 0.06, color: "p6" }); for k in 0..2 { solid_can(#{ x: s * 3.62, y: 1.32 + (k * 2 - 1) * 4.1, z: 0.0, w: 0.36, h: 0.14, round: 0.05, tilt: 90, color: mix("p6", "light", 0.3) }); } for k in 0..6 { solid_ball(#{ x: s * 3.36, y: 4.72 - k * 1.36, z: -0.08, w: 0.2, h: 0.2, d: 0.1, color: "p1" }); } }
        end_model();
    }
    solid_model("cogs", #{ x: 0 });
    // Planks across, held by a beam on each side
    for k in 0..6 { solid_block(#{ x: 0, y: 4.72 - k * 1.36, z: -0.35, w: 7.2, h: 1.3, d: 0.5, round: 0.08, color: fade(if k % 2 == 0 { "wood" } else { "wood2" }, 0.5), look: "jelly" }); }
    for s in [-1, 1] { solid_block(#{ x: s * 2.7, y: 1.3, z: -0.75, w: 0.9, h: 8.9, d: 0.4, round: 0.08, color: fade("wood2", 0.6), look: "jelly" }); }
    for i in 0..this.plates.len() { if this.plates[i].there { this.plate(i, 0.0); } }
    for f in this.falls { this.plate(f.plate, f.t); }
    // Where screws go: spare holes, and two boxes
    let many = this.spares.len();
    solid_block(#{ x: 0, y: -4.05, z: -0.2, w: many * 0.92 + 0.3, h: 0.98, d: 0.5, round: 0.2, color: "tray" });
    for h in 0..many { solid_can(#{ x: spare_x(h, many), y: -4.05, z: 0.05, w: 0.66, h: 0.06, tilt: 90, color: "hole" }); }
    for k in 0..2 {
        let o = this.open[k];
        if o.box >= this.boxes.len() { continue; }
        let c = "s" + this.boxes[o.box];
        let come = grow("box" + o.box);
        solid_block(#{ x: box_x(k), y: -5.35 - (1.0 - come) * 2.0, z: -0.2, w: 2.6, h: 1.05, d: 0.6, round: 0.22, color: c });
        for n in 0..3 {
            let x = box_x(k) + (n - 1) * 0.8;
            solid_can(#{ x: x, y: -5.35 - (1.0 - come) * 2.0, z: 0.1, w: 0.66, h: 0.06, tilt: 90, color: mix(c, "ink", 0.6) });
        }
    }
    if this.phase == "build" { this.over(); return; }
    for i in 0..this.screws.len() {
        let s = this.screws[i];
        if s.at == "gone" { continue; }
        let to = switch s.at {
            "in" => [s.x, s.y, this.plates[s.plate].z + 0.22],
            "spare" => [spare_x(s.slot, many), -4.05, 0.12],
            _ => { let k = if this.open[0].box == s.to { 0 } else { 1 }; [box_x(k) + (s.slot - 1) * 0.8, -5.35, 0.16] }
        };
        let x = glide("x" + this.stage + "-" + i, to[0]);
        let y = glide("y" + this.stage + "-" + i, to[1]);
        let on_way = limit(distance(x, y, to[0], to[1]) * 0.8, 0.0, 1.4);
        screw(x, y, to[2] + on_way, s.c, on_way * 400.0, "s" + this.stage + "-" + i, if on_way > 0.05 { "joy" } else if this.phase == "lost" { "sad" } else if s.at == "in" { "happy" } else { "joy" });
    }
    this.over();
}

fn spare_x(h, many) { (h - (many - 1) / 2.0) * 0.92 }

fn plate(i, t) {
    let p = this.plates[i];
    solid_block(#{ x: p.x, y: p.y - t * t * 11.0, z: p.z + 0.06 + min(t * 3.0, 1.2), w: p.w, h: p.h, d: 0.18, round: 0.08, roll: -p.a - t * 40.0, tilt: -t * 30.0, color: "p" + p.look });
    // A raised middle, so each plate reads as one piece where they overlap, with a groove around the inside of it
    if min(p.w, p.h) > 0.6 { let y = p.y - t * t * 11.0; let z = p.z + 0.06 + min(t * 3.0, 1.2); let k = 0; for q in [[0.2, 0.2, "light"], [0.44, 0.16, "ink"], [0.52, 0.1, "light"]] { k += 1; if min(p.w, p.h) < q[0] + 0.3 { continue; } solid_block(#{ x: p.x, y: y, z: z + k * 0.012, w: p.w - q[0], h: p.h - q[0], d: 0.18, round: 0.06, roll: -p.a - t * 40.0, tilt: -t * 30.0, color: mix("p" + p.look, q[2], q[1]) }); } }
}

// A goo that holds on tight, wearing its color's mark. It hops off with the screw it sat on.
fn screw(x, y, z, c, turn, name, mood) {
    let color = "s" + c;
    solid_can(#{ x: x, y: y, z: z - 0.02, w: 0.7, h: 0.1, top: 0.9, round: 0.04, tilt: 90, color: mix(color, "mark", 0.45) });
    if turn > 5.0 { solid_can(#{ x: x, y: y, z: z - 0.4, w: 0.26, h: 0.7, tilt: 90, color: mix(color, "light", 0.4) }); }
    solid_goo(#{ name: name, x: x, y: y - 0.33, z: z + 0.08, w: 0.66, h: 0.68, color: color, mood: mood, face: 0.6 });
    y -= 0.13;
    let f = z + 0.42;
    turn = 0.0;
    // Each color has its own mark
    switch c {
        1 => { solid_block(#{ x: x, y: y, z: f, w: 0.36, h: 0.09, d: 0.03, roll: 45 + turn, color: "mark" }); solid_block(#{ x: x, y: y, z: f, w: 0.36, h: 0.09, d: 0.03, roll: -45 + turn, color: "mark" }); }
        2 => solid_block(#{ x: x, y: y, z: f, w: 0.42, h: 0.1, d: 0.03, roll: 20 + turn, color: "mark" }),
        3 => solid_block(#{ x: x, y: y, z: f, w: 0.24, h: 0.24, d: 0.03, roll: turn, color: "mark" }),
        4 => solid_star(#{ x: x, y: y, z: f, w: 0.38, h: 0.38, d: 0.05, roll: turn, color: "mark" }),
        5 => for k in 0..3 { let a = (k * 120.0 + turn).to_radians(); solid_can(#{ x: x + sin(a) * 0.11, y: y + cos(a) * 0.11, z: f, w: 0.12, h: 0.03, tilt: 90, color: "mark" }); },
        _ => solid_can(#{ x: x, y: y, z: f, w: 0.2, h: 0.03, tilt: 90, color: "mark" })
    }
}

fn over() {
    badge("Board " + this.stage, 0.03, 0.035, 0.3);
    if this.phase == "play" {
        draw_button(#{ x: 0.36, y: 0.035, w: 0.2, h: 0.085 }, "Hint");
        if this.tip != () && this.tip.screw != () {
            let s = this.screws[this.tip.screw];
            let at = on_screen(s.x, s.y, this.plates[s.plate].z + 0.35); let g = 0.128 + 0.012 * wave(1.4, 0);
            ring(at.x - g / 2, at.y - g / 2, g, g, 0.022, "ink"); ring(at.x - g / 2 + 0.004, at.y - g / 2 + 0.004, g - 0.008, g - 0.008, 0.014, "hint");
            sign("arrow", at.x - 0.04, at.y - 0.16 + 0.012 * wave(1.4, 0), 0.08, 0.08, "hint", 90);
        }
        let says = if this.seek != () { "Hm, let me think..." } else if this.tip != () { this.tip.says } else { "" };
        if says != "" { hint(says, 0.185); }
    }
    // The colors that come next
    let left = this.boxes.len() - this.came;
    if left > 0 {
        let show = min(left, 4);
        let wide = 0.13 + show * 0.062;
        rect(0.97 - wide, 0.035, wide, 0.085, 0.042, "shade");
        text("Next", 0.97 - wide + 0.062, 0.079, 0.036, "light");
        for k in 0..show { rect(0.97 - wide + 0.118 + k * 0.062, 0.052, 0.052, 0.05, 0.014, "s" + this.boxes[this.came + k]); }
    }
    if (this.phase == "won" || this.phase == "lost") && this.wait <= 0.0 {
        let won = this.phase == "won";
        draw_card(#{ title: if won { "All taken apart!" } else { "No spare hole left" }, good: won, goo: "hero", says: if won { if (this.hints ?? 0) > 0 { with_hints(this.hints).sub_string(1) } } else { "Take back what didn't work, and go on" } }, this.buttons());
    }
}
