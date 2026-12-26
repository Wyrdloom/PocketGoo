// Paint Fight. The floor is 20 squares across and 26 deep, and a place is given in squares: x from 0 to 20, and z from 0 at the
// far end to 26 at the near one. Side 1 is you, or blue, at the near end, and side 2 the rival, or red, at the far one.
// An arena's `rows` are its far half, and the near half is the same turned half around, so neither side has an advantage:
// . floor, # a wall, i ice, o gold (counts three times), D a door to the same place across, g a wall that comes and goes, and
// f a fountain.
//
// `phase` is count, play, tell (who covered more is counted out), or done. `floor` is who each square belongs to (0 for nobody, 9 where
// it's gone), and `strips` the same as strips to draw, for each row. `open` is the map as it is now, for walking on. `goos` are the
// two who paint: where they are and how they move, `ink` (their splat fills up to 1), `air` (seconds of a jump left), `dizzy`,
// and what the computer has in mind.

fn versus() { #{ title: "Paint Fight", cup: "The Drip Cup", cup_says: "Eight arenas and a story", solo_says: "Any arena, three goos", two_says: "One thumb each", pick: "Choose an arena", two_tips: "Put the phone between you. Each runs with a thumb on their own half." } }

fn start(puzzle) {
    let game = #{
        v: 1, vs: new_versus(), talk: [], said: 0, told: [], phase: "play", goos: [], floor: [], strips: [], open: [], time: 0.0, left: 60.0, count: 0.0, count_of: [0, 0], total: 1, told_part: 0.0,
        fallen: 0, up: false, owners: [], drops: [], turned: true, keyed: false, demo: true, last_step: 0.0, splats: [], rolled: 0.0
    };
    game.lay_floor();
    game
}

/* ---- The floor ---- */

fn rows_of(n) {
    let half = content("arenas")[n].rows; let all = half;
    for i in 0..half.len() { let row = half[half.len() - 1 - i]; let back = ""; for k in 0..row.len() { back += row.sub_string(row.len() - 1 - k, 1); } all.push(back); }
    all
}
fn lay_floor() {
    let rows = rows_of(this.vs.arena);
    let floor = []; let open = []; let total = 0; let owners = [];
    for r in 0..26 {
        let line = []; let way = "";
        for c in 0..20 {
            let k = rows[r].sub_string(c, 1);
            let solid = k == "#" || k == "f";
            line.push(if solid { 9 } else { 0 });
            way += if solid { "#" } else { "." };
            if !solid { total += if k == "o" { 3 } else { 1 }; }
            if k == "f" { owners.push([c + 0.5, r + 0.5, 0, 0.0]); }
        }
        floor.push(line); open.push(way);
    }
    this.floor = floor; this.open = open; this.total = total; this.owners = owners;
    this.strips = []; for r in 0..26 { this.strips.push([]); }
    this.goos = [new_painter(10.0, 24.0), new_painter(10.0, 2.0)];
    this.count_of = [0, 0]; this.fallen = 0; this.up = false; this.splats = []; this.time = 0.0; this.left = setting("seconds") * 1.0;
}
fn new_painter(x, z) { #{ x: x, z: z, vx: 0.0, vz: 0.0, ink: 0.0, air: 0.0, dizzy: 0.0, face: 0.0, way: [], think: 0.4, door: 0.0, finger: -1, down: 0.0, was: [0.0, 0.0], pushed: false, joy: 0.0 } }

fn match_begins() { this.demo = false; this.lay_floor(); this.phase = "count"; this.count = 3.0; this.told_part = 0.0; this.turned = !this.keyed; }

// Whether somebody can't be at a square
fn shut(open, c, r) { c < 0 || r < 0 || c > 19 || r > 25 || open[r].sub_string(c, 1) == "#" }

// Paints all within `wide` of some places, each [x, z, wide, side, whether what's won fills a splat]. Side 0 wipes it clean
fn paint_at(places) {
    let floor = this.floor; let kinds = this.kinds(); let changed = []; let sums = this.count_of; let won = [0, 0];
    for p in places {
        let x = p[0]; let z = p[1]; let wide = p[2]; let side = p[3];
        for r in max((z - wide).to_int(), 0)..=min((z + wide).to_int(), 25) {
            let line = floor[r]; let touched = false;
            for c in max((x - wide).to_int(), 0)..=min((x + wide).to_int(), 19) {
                let was = line[c];
                if was == side || was == 9 { continue; }
                let dx = c + 0.5 - x; let dz = r + 0.5 - z;
                if dx * dx + dz * dz > wide * wide { continue; }
                let n = if kinds.contains(r * 20 + c) { 3 } else { 1 };
                if was > 0 { sums[was - 1] -= n; }
                if side > 0 { sums[side - 1] += n; won[side - 1] += p[4]; }
                line[c] = side; touched = true;
            }
            if touched { floor[r] = line; if !changed.contains(r) { changed.push(r); } }
        }
    }
    if changed.len() == 0 { return won; }
    this.floor = floor; this.count_of = sums;
    let strips = this.strips;
    for r in changed { strips[r] = strips_of(floor[r]); }
    this.strips = strips;
    won
}
fn strips_of(line) {
    let all = []; let from = 0; let side = line[0];
    for c in 1..=20 { let now = if c < 20 { line[c] } else { -1 }; if now != side { if side == 1 || side == 2 { all.push([side, from, c]); } from = c; side = now; } }
    all
}
// Which squares are gold, as row * 20 + column
fn kinds() {
    let gold = this.gold;
    if gold == () || gold[0] != this.vs.arena { let all = []; let rows = rows_of(this.vs.arena); for r in 0..26 { for c in 0..20 { if rows[r].sub_string(c, 1) == "o" { all.push(r * 20 + c); } } } this.gold = [this.vs.arena, all]; }
    this.gold[1]
}
fn letter_at(rows, x, z) { rows[limit(z.to_int(), 0, 25)].sub_string(limit(x.to_int(), 0, 19), 1) }
fn arena_rows() { if this.rows == () || this.rows[0] != this.vs.arena { this.rows = [this.vs.arena, rows_of(this.vs.arena)]; } this.rows[1] }

/* ---- Moments ---- */

fn on_frame(seconds) {
    // A demo starts at the menu, whatever was being played, and the shared match against the cup's last goo takes it on.
    // (`this.demo` is another thing: the two goos behind the menu)
    if demo() && this.demo_on != true {
        this.demo_on = true; this.talk = []; this.vs.screen = "menu"; this.vs.arena = 0;
        this.vs_frame(seconds);
        return true;
    }
    if this.demo && !demo() {
        // Two goos paint by themselves behind the menu
        this.play_on(seconds);
        if this.left < 25.0 { this.lay_floor(); }
        this.vs_frame(seconds);
        return true;
    }
    if this.vs_frame(seconds) { return true; }
    switch this.phase {
        "count" => {
            let was = this.count.ceiling(); this.count -= seconds;
            if this.count.ceiling() < was { sound(if this.count > 0.0 { "count" } else { "start" }); }
            this.read_hands(seconds);
            if this.count <= 0.0 { this.phase = "play"; }
        }
        "play" => {
            let was = this.left.ceiling();
            this.play_on(seconds);
            if this.left <= 5.0 && this.left > 0.0 && this.left.ceiling() < was { sound("count"); }
            if this.left <= 0.0 { this.phase = "tell"; this.told_part = -0.7; sound("start"); for s in 0..2 { this.goos[s].vx = 0.0; this.goos[s].vz = 0.0; } }
        }
        "tell" => {
            this.told_part += seconds * 0.42; this.rolled -= seconds;
            if this.told_part > 0.0 && this.told_part < 1.0 && this.rolled <= 0.0 { this.rolled = 0.09; sound("roll"); }
            if this.told_part >= 1.0 && this.goos[0].joy == 0.0 {
                let side = this.ahead();
                if side > 0 { this.goos[side - 1].joy = 1.0; this.goos[2 - side].joy = -1.0; } else { this.goos[0].joy = 0.5; this.goos[1].joy = 0.5; }
                sound(if side == 1 || (side == 2 && this.vs_two()) { "win" } else { "lose" }); if side == 1 || this.vs_two() { sound("cheer"); }
            }
            if this.told_part >= 1.7 { this.phase = "done"; this.finish(); }
        }
    }
    true
}
fn ahead() { if this.count_of[0] > this.count_of[1] { 1 } else if this.count_of[1] > this.count_of[0] { 2 } else { 0 } }
fn parts() { [this.count_of[0] * 100.0 / this.total, this.count_of[1] * 100.0 / this.total] }
fn finish() {
    let side = this.ahead(); let p = this.parts(); let by = abs(p[0] - p[1]);
    this.match_over(side, if by >= 14.0 { 3 } else if by >= 6.0 { 2 } else { 1 }, "" + part_words(max(p[0], p[1])) + " to " + part_words(min(p[0], p[1])));
}
fn part_words(p) { let n = (p * 10.0).round().to_int(); "" + n / 10 + "." + n % 10 + "%" }

// Who moves how: a thumb on their own half, keys, a controller, or the computer
fn read_hands(seconds) {
    let two = this.vs_two(); let touches = fingers(); let half = view_height() / 2.0; let ways = [];
    for s in 0..2 {
        let goo = this.goos[s]; let way = [0.0, 0.0]; let jump = false;
        if demo() && !this.demo {
            let way = this.think(s, seconds);
            // (Blue's thumb shows, sliding the way it runs)
            if s == 0 {
                let was = this.goos[0].at ?? [0.0, 0.0, 0.0, 0.0];
                let part = min(seconds * 12.0, 1.0);
                this.goos[0].at = [0.34, view_height() - 0.14, was[2] + (way[0] * 0.11 - was[2]) * part, was[3] + (way[1] * 0.11 - was[3]) * part];
            }
            ways.push(way);
            continue;
        }
        if this.demo || (s == 1 && !two) { ways.push(this.think(s, seconds)); continue; }
        let mine = ();
        for f in touches { if two && (f.from_y < half) != (s == 1) { continue; } if mine == () || f.id == goo.finger { mine = f; } }
        if mine != () {
            if goo.finger != mine.id { goo.finger = mine.id; goo.down = 0.0; goo.was = [mine.from_x, mine.from_y]; }
            goo.down += seconds;
            // (The stick follows a thumb that goes further than it reaches)
            let dx = mine.x - goo.was[0]; let dy = mine.y - goo.was[1]; let far = distance(0, 0, dx, dy);
            if far > 0.11 { goo.was = [mine.x - dx / far * 0.11, mine.y - dy / far * 0.11]; dx = dx / far * 0.11; dy = dy / far * 0.11; far = 0.11; }
            if far > 0.014 { let by = min(far / 0.06, 1.0) / far; way = [dx * by, dy * by]; }
            goo.at = [goo.was[0], goo.was[1], dx, dy];
            if s == 1 { this.turned = true; }
        } else { goo.finger = -1; goo.at = (); }
        let keys = keys_for(s, two);
        if keys[0] != 0.0 || keys[1] != 0.0 { way = keys; this.turned = false; }
        let press = pressing("splat" + (s + 1)) || (if two { if s == 0 { held("Enter") } else { held(" ") || held("2:Enter") || held("2: ") } } else { held("Enter") || held(" ") });
        if press && !goo.pushed { jump = true; }
        goo.pushed = press;
        this.goos[s] = goo;
        ways.push([way[0], way[1], jump]);
    }
    ways
}
fn keys_for(s, two) {
    let x = 0.0; let z = 0.0; let near = s == 0; let letters = !near || !two;
    if (near && held("ArrowLeft")) || (letters && held("a")) || (!near && held("2:ArrowLeft")) { x -= 1.0; }
    if (near && held("ArrowRight")) || (letters && held("d")) || (!near && held("2:ArrowRight")) { x += 1.0; }
    if (near && held("ArrowUp")) || (letters && held("w")) || (!near && held("2:ArrowUp")) { z -= 1.0; }
    if (near && held("ArrowDown")) || (letters && held("s")) || (!near && held("2:ArrowDown")) { z += 1.0; }
    if x != 0.0 && z != 0.0 { x *= 0.71; z *= 0.71; }
    [x, z]
}

fn play_on(seconds) {
    this.left -= seconds; this.time += seconds;
    let ways = this.read_hands(seconds);
    let rows = this.arena_rows(); let open = this.open; let goos = this.goos; let places = [];
    let fast = [1.0, 1.0]; if !(this.vs_two() || this.demo) { fast[1] = this.vs_foe().pace; }
    if demo() && !this.demo { fast[0] = fast[1]; }
    let quiet = this.demo;
    for s in 0..2 {
        let g = goos[s]; let way = ways[s];
        g.dizzy = max(g.dizzy - seconds, 0.0); g.door -= seconds;
        let on = this.floor[limit(g.z.to_int(), 0, 25)][limit(g.x.to_int(), 0, 19)];
        let ice = letter_at(rows, g.x, g.z) == "i";
        let pace = 5.4 * fast[s] * if g.air > 0.0 { 1.15 } else if on == s + 1 { 1.18 } else if on == 2 - s { 0.7 } else { 1.0 };
        if g.dizzy > 0.0 { way = [0.0, 0.0, false]; }
        let part = min(seconds * if ice && g.air <= 0.0 { 1.9 } else if g.dizzy > 0.0 { 4.0 } else { 13.0 }, 1.0);
        g.vx += (way[0] * pace - g.vx) * part; g.vz += (way[1] * pace - g.vz) * part;
        if way[2] && g.ink >= 1.0 && g.air <= 0.0 { g.air = 0.45; g.ink = 0.0; if !quiet { sound("jump"); } }
        // One way at a time, so it slides along what's in the way
        for step in 0..2 {
            let x = g.x + if step == 0 { g.vx * seconds } else { 0.0 }; let z = g.z + if step == 1 { g.vz * seconds } else { 0.0 };
            let hit = false;
            for dx in [-0.45, 0.45] { for dz in [-0.45, 0.45] { let c = (x + dx).floor().to_int(); let r = (z + dz).floor().to_int(); if shut(open, c, r) && !shut_in(open, g.x, g.z) { hit = true; } } }
            if hit || x < 0.62 || z < 0.62 || x > 19.38 || z > 25.38 {
                // A corner that's barely in the way is slid around, when it's open straight ahead
                if step == 0 {
                    let on = g.x.floor().to_int() + if g.vx > 0.0 { 1 } else { -1 };
                    if hit && abs(way[0]) > 0.3 && !shut(open, on, g.z.floor().to_int()) { let to = g.z.floor() + 0.5 - g.z; g.z += limit(to, -3.5 * seconds, 3.5 * seconds); } else { g.vx *= -0.2; }
                } else {
                    let on = g.z.floor().to_int() + if g.vz > 0.0 { 1 } else { -1 };
                    if hit && abs(way[1]) > 0.3 && !shut(open, g.x.floor().to_int(), on) { let to = g.x.floor() + 0.5 - g.x; g.x += limit(to, -3.5 * seconds, 3.5 * seconds); } else { g.vz *= -0.2; }
                }
            } else { g.x = x; g.z = z; }
        }
        g.x = limit(g.x, 0.62, 19.38); g.z = limit(g.z, 0.62, 25.38);
        if g.vx * g.vx + g.vz * g.vz > 0.3 { g.face = atan(g.vx, g.vz) * 57.3; }
        if letter_at(rows, g.x, g.z) == "D" { if g.door <= 0.0 { g.x = 20.0 - g.x; g.z = 26.0 - g.z; if !quiet { sound("door"); } } g.door = 0.6; }
        if g.air > 0.0 {
            g.air -= seconds;
            if g.air <= 0.0 {
                g.air = 0.0; places.push([g.x, g.z, 3.3, s + 1, 0]);
                this.splats.push([g.x, g.z, s + 1, this.time]); if this.splats.len() > 6 { this.splats.remove(0); }
                if !quiet { sound("splat"); shake(0.12); }
                // Whoever stands there is thrown back
                let o = goos[1 - s]; let far = distance(g.x, g.z, o.x, o.z);
                if far < 3.4 && o.air <= 0.0 && o.dizzy <= 0.0 { let by = 9.0 / max(far, 0.3); o.vx = (o.x - g.x) * by; o.vz = (o.z - g.z) * by; o.dizzy = 0.9; goos[1 - s] = o; if !quiet { sound("dizzy"); } }
            }
        } else if g.dizzy <= 0.0 { places.push([g.x, g.z, 1.25, s + 1, 1]); }
        goos[s] = g;
    }
    // They bump, and both give way as much
    let far = distance(goos[0].x, goos[0].z, goos[1].x, goos[1].z);
    if far < 1.3 && goos[0].air <= 0.0 && goos[1].air <= 0.0 {
        let nx = if far > 0.01 { (goos[1].x - goos[0].x) / far } else { 0.0 }; let nz = if far > 0.01 { (goos[1].z - goos[0].z) / far } else { -1.0 };
        for s in 0..2 { let by = if s == 0 { -5.0 } else { 5.0 }; goos[s].vx += nx * by; goos[s].vz += nz * by; }
        if !quiet { sound("bump"); }
    }
    this.goos = goos;
    for one in this.arena_does(seconds, quiet) { places.push(one); }
    let won = this.paint_at(places);
    for s in 0..2 { if won[s] > 0 { let was = this.goos[s].ink; this.goos[s].ink = min(was + won[s] * 1.0 / setting("fill"), 1.0); if was < 1.0 && this.goos[s].ink >= 1.0 && (s == 0 || this.vs_two()) && !quiet { sound("ready"); } } }
    if !quiet && this.time - this.last_step > 0.21 && (abs(ways[0][0]) + abs(ways[0][1])) > 0.2 { this.last_step = this.time; sound("step"); }
}
// (Somebody a wall came up under can still walk out)
fn shut_in(open, x, z) { shut(open, x.to_int(), z.to_int()) }

/* What each arena does by itself, the same for both sides. It gives more places to paint */

fn mops(time) {
    // Two mops that go around, each half a turn from the other
    let t = time * 0.2 % 4.0; let part = t % 1.0; let corners = [[3.0, 8.5], [17.0, 8.5], [17.0, 1.5], [3.0, 1.5]];
    let a = corners[t.to_int()]; let b = corners[(t.to_int() + 1) % 4];
    let x = a[0] + (b[0] - a[0]) * part; let z = a[1] + (b[1] - a[1]) * part;
    [[x, z, atan(b[0] - a[0], b[1] - a[1]) * 57.3], [20.0 - x, 26.0 - z, atan(a[0] - b[0], a[1] - b[1]) * 57.3]]
}
fn walls_up(time) { time % 14.0 > 7.0 }
fn falls_at(n) { [16.0, 30.0, 44.0][n] }

fn arena_does(seconds, quiet) {
    let a = this.vs_arena(); let places = [];
    if a.mops != () { for m in mops(this.time) { places.push([m[0], m[1], 1.3, 0, 0]); } }
    if this.owners.len() > 0 {
        let owners = this.owners;
        for i in 0..owners.len() {
            let f = owners[i]; let near = [];
            for s in 0..2 { if this.goos[s].dizzy <= 0.0 && distance(this.goos[s].x, this.goos[s].z, f[0], f[1]) < 1.9 { near.push(s + 1); } }
            if near.len() == 1 && near[0] != f[2] { f[2] = near[0]; f[3] = 0.6; if !quiet { sound("claim"); } }
            if f[2] > 0 { f[3] -= seconds; if f[3] <= 0.0 { f[3] = 3.0; places.push([f[0], f[1], 2.9, f[2], 0]); this.splats.push([f[0], f[1], f[2], this.time]); if this.splats.len() > 6 { this.splats.remove(0); } if !quiet { sound("fountain"); } } }
            owners[i] = f;
        }
        this.owners = owners;
    }
    if this.vs.arena == 6 {
        let up = walls_up(this.time);
        if up != this.up {
            this.up = up; let rows = this.arena_rows(); let open = this.open;
            for r in 0..26 { if !rows[r].contains("g") { continue; } let way = ""; for c in 0..20 { let k = rows[r].sub_string(c, 1); way += if k == "#" || (k == "g" && up) { "#" } else { "." }; } open[r] = way; }
            this.open = open; if !quiet { sound("wall"); }
        }
    }
    if a.crumbles != () && this.fallen < 3 && this.time >= falls_at(this.fallen) { this.crumble(quiet); }
    places
}
// The outermost squares fall away, with their paint
fn crumble(quiet) {
    let n = this.fallen; this.fallen += 1;
    let floor = this.floor; let open = this.open; let sums = this.count_of; let strips = this.strips; let total = this.total;
    for r in 0..26 {
        let way = "";
        for c in 0..20 {
            if min(min(r, 25 - r), min(c, 19 - c)) == n { let was = floor[r][c]; if was != 9 { total -= 1; } if was == 1 || was == 2 { sums[was - 1] -= 1; } floor[r][c] = 9; way += "#"; } else { way += open[r].sub_string(c, 1); }
        }
        open[r] = way; strips[r] = strips_of(floor[r]);
    }
    this.floor = floor; this.open = open; this.count_of = sums; this.strips = strips; this.total = total;
    // Whoever stood there hops back in
    for s in 0..2 { let g = this.goos[s]; let low = n + 1.7; let x = limit(g.x, low, 20.0 - low); let z = limit(g.z, low, 26.0 - low); if x != g.x || z != g.z { g.x = x; g.z = z; g.vx = 0.0; g.vz = 0.0; g.dizzy = 0.6; if !quiet { sound("dizzy"); } this.goos[s] = g; } }
    if !quiet { sound("crumble"); shake(0.4); }
}

/* ---- The computer ---- */

fn between(low, high) { (low + random() * (high - low)).to_int() }

// It looks at a few places, some better goos at more, and runs to the one with the most to win on the way there
fn think(s, seconds) {
    let foe = if this.demo { content("foes")[1] } else { this.vs_foe() };
    let g = this.goos[s]; let jump = false;
    g.think -= seconds;
    if g.think <= 0.0 || g.way.len() == 0 {
        g.think = foe.think * (0.8 + random() * 0.4);
        let best = -99.0; let to = ();
        // Bare floor comes before theirs, or two computers only paint over each other in one corner and leave the rest
        let bare = foe.steals + 0.8;
        let floor = this.floor; let open = this.open; let gold = this.kinds(); let edge = if this.vs_arena().crumbles != () { this.fallen + 1 } else { 0 };
        // (It also looks again at where it was going, and rather keeps on, or it turns around every time it thinks)
        let kept = if g.way.len() > 0 { g.way[g.way.len() - 1] } else { () };
        for i in 0..foe.looks + 1 {
            // (Mostly close by, and the rest anywhere. Picked between the walls, since places moved back inside would crowd the edges)
            let wide = if i % 3 == 0 { 26.0 } else { 5.5 };
            let x = between(max(g.x - wide, 1.0), min(g.x + wide, 19.0)); let z = between(max(g.z - wide, 1.0), min(g.z + wide, 25.0));
            let again = i == foe.looks;
            if again { if kept == () { continue; } x = kept[1]; z = kept[0]; }
            if shut(open, x, z) || min(min(z, 25 - z), min(x, 19 - x)) < edge { continue; }
            let far = distance(g.x, g.z, x, z); if far < 2.0 { continue; }
            let good = 0.0;
            // What there is to win around it, and halfway
            for p in [[x, z, 1.0], [(g.x + x) / 2.0, (g.z + z) / 2.0, 1.0]] {
                let px = p[0].to_int(); let pz = p[1].to_int();
                for r in max(pz - 1, 0)..=min(pz + 1, 25) { for c in max(px - 1, 0)..=min(px + 1, 19) { let was = floor[r][c]; if was == s + 1 || was == 9 { continue; } good += (if was == 0 { bare } else { foe.steals }) * if gold.contains(r * 20 + c) { 3.0 } else { 1.0 }; } }
            }
            good -= far * 0.35;
            if again { good += 8.0; }
            for f in this.owners { if f[2] != s + 1 && distance(x, z, f[0], f[1]) < 2.4 { good += 6.0 * (foe.steals - 0.7); } }
            if good > best { best = good; to = [z, x]; }
        }
        if to != () {
            let way = route(open, [limit(g.z.to_int(), 0, 25), limit(g.x.to_int(), 0, 19)], to);
            g.way = if way.len() > 1 { way.extract(1) } else { [] };
        }
    }
    // Along the way, cutting corners it can see past
    let go_x = 0.0; let go_z = 0.0;
    while g.way.len() > 0 && distance(g.x, g.z, g.way[0][1] + 0.5, g.way[0][0] + 0.5) < 0.4 { g.way.remove(0); }
    if g.way.len() > 0 { let dx = g.way[0][1] + 0.5 - g.x; let dz = g.way[0][0] + 0.5 - g.z; let far = max(distance(0, 0, dx, dz), 0.01); go_x = dx / far; go_z = dz / far; }
    if g.ink >= 1.0 && g.air <= 0.0 && random() < foe.splat * seconds * 2.4 {
        // A splat where it wins a good deal, or where it lands on the other
        let floor = this.floor; let win = 0;
        for r in max(g.z.to_int() - 2, 0)..=min(g.z.to_int() + 2, 25) { for c in max(g.x.to_int() - 2, 0)..=min(g.x.to_int() + 2, 19) { let was = floor[r][c]; if was == 0 { win += 1; } else if was == 2 - s { win += 2; } } }
        let o = this.goos[1 - s];
        jump = win > 15 * foe.splat || distance(g.x, g.z, o.x, o.z) < 2.6 || this.left < 3.0;
    }
    this.goos[s] = g;
    [go_x, go_z, jump]
}

/* ---- Presses and keys ---- */

fn splat_spot(s) { let y = view_height() - 0.215; if s == 0 { #{ id: "splat1", x: 0.79, y: y, w: 0.18, h: 0.18, label: "Splat", hold: true } } else { #{ id: "splat2", x: 0.03, y: 0.035, w: 0.18, h: 0.18, label: "Red's splat", hold: true } } }
fn hold_spot() { if this.vs_two() { #{ id: "hold", x: 0.0, y: view_height() / 2.0 - 0.05, w: 0.1, h: 0.1, label: "Stop for a moment" } } else { #{ id: "hold", x: 0.02, y: 0.15, w: 0.1, h: 0.1, label: "Stop for a moment" } } }
fn spots() {
    if this.vs_away() { return this.vs_spots(); }
    let all = [this.hold_spot(), splat_spot(0)]; if this.vs_two() { all.push(splat_spot(1)); }
    all
}
fn on_spot(id) {
    if this.vs_spot(id) { if (this.vs.screen == "menu" || id.starts_with("arena")) { this.demo = true; this.lay_floor(); } return true; }
    // (A splat goes by what's pressed, in read_hands. A press too quick for a frame to see counts here)
    if id.starts_with("splat") && this.phase == "play" { let s = parse_int(id.sub_string(5)) - 1; let g = this.goos[s]; if g.ink >= 1.0 && g.air <= 0.0 && g.dizzy <= 0.0 && !g.pushed { this.goos[s].air = 0.45; this.goos[s].ink = 0.0; sound("jump"); } return true; }
    false
}
fn on_press(x, y) { this.keyed = false; !this.vs_away() }
fn on_key(key) {
    this.keyed = true;
    if this.vs_key(key) { return true; }
    if this.vs_away() { return false; }
    let k = if key.starts_with("2:") { key.sub_string(2) } else { key };
    is_steering(k) || k == "Enter" || k == " "
}
fn finished() { false }
fn status() { "" }

/* ---- Drawing ---- */

// A square is 0.5 wide in the scene, whose middle is the middle of the floor
fn sx(x) { (x - 10.0) * 0.5 }
fn sz(z) { (z - 13.0) * 0.5 }
fn look_at(game) {
    if game.vs_two() && !game.demo { camera(0, 26.0, 0, 0, 0, 0, 23.6); camera_up(0, 0, -1); }
    else { camera(0, 17.5, 9.6, 0, 0, 0.75, 31.0); }
}

// A low wall with a foot, panels at its front, a rim around its top, and on long ones a pail of paint that ran over
fn build_wall(x, z, w, d, color, edge, k) {
    let dark = mix(color, "#1d1a40", 0.35); let pale = mix(edge, "#ffffff", 0.4);
    put_box(x, 0.06, z, w, 0.14, d, dark, 0.04); put_box(x, 0.28, z, w - 0.1, 0.56, d - 0.1, color, 0.05);
    let n = max((w / 0.95).round().to_int(), 1); let each = (w - 0.12) / n; for i in 0..n { put_box(x + (i - (n - 1) / 2.0) * each, 0.31, z + d / 2.0 - 0.05, each - 0.1, 0.3, 0.06, edge, 0.03); }
    put_box(x, 0.55, z, w - 0.12, 0.06, d - 0.12, mix(color, "#ffffff", 0.12)); for s in [-1, 1] { put_box(x, 0.57, z + s * (d / 2.0 - 0.07), w, 0.11, 0.14, pale, 0.045); put_box(x + s * (w / 2.0 - 0.07), 0.57, z, 0.14, 0.11, d, pale, 0.045); }
    if max(w, d) > 1.8 {
        // (Its paint is of neither side's color)
        let c = ["#ffd23e", "#5fd88a", "#c98bff"][k % 3]; let px = x + if w > d { w * 0.3 } else { 0.0 }; let pz = z + if w > d { 0.0 } else { d * 0.3 };
        solid_can(#{ x: px, y: 0.73, z: pz, w: 0.28, h: 0.3, top: 1.18, color: "#d5dcea" }); put_can(px, 0.87, pz, 0.36, 0.05, "#ffffff"); put_can(px, 0.885, pz, 0.29, 0.05, c); put_can(px, 0.73, pz, 0.315, 0.12, c);
        for q in 0..3 { let tall = [0.14, 0.24, 0.1][q]; solid_block(#{ x: px + (q - 1) * 0.09, y: 0.88 - tall / 2.0, z: pz + 0.165, w: 0.08, h: tall, d: 0.05, round: 0.024, color: c }); } solid_ball(#{ x: px + 0.02, y: 0.595, z: pz + 0.24, w: 0.4, h: 0.05, d: 0.24, color: c });
    }
}
// A sprinkler: a foot with bolts, a neck with a tap, and a head with three arms, in its owner's color. Marks tell the sides apart
fn build_sprinkler(color, block, owner) {
    put_can(0, 0.05, 0, 0.9, 0.12, mix(block, "#1d1a40", 0.35)); solid_can(#{ y: 0.14, w: 0.76, h: 0.12, top: 0.86, color: block }); put_can(0, 0.205, 0, 0.6, 0.05, color); for i in 0..4 { let a = i * 1.5708 + 0.785; put_ball(sin(a) * 0.37, 0.13, cos(a) * 0.37, 0.09, "#ffffff"); }
    put_can(0, 0.38, 0, 0.17, 0.38, "#aeb9d0"); put_can(0, 0.3, 0, 0.25, 0.06, "#ffffff"); put_can(0, 0.52, 0, 0.25, 0.06, "#ffffff"); put_rod(0.15, 0.4, 0, 0.07, 0.2, "#aeb9d0", 0, 90); solid_can(#{ x: 0.27, y: 0.4, w: 0.2, h: 0.05, roll: 90, round: 0.02, color: color });
    if owner == 2 { for k in 0..3 { put_ball(sin(k * 2.1) * 0.13, 0.76, cos(k * 2.1) * 0.13, 0.08, "#ffffff"); } }
}
fn build_nozzles(color) {
    put_egg(0, 0.66, 0, 0.34, 0.22, color);
    for i in 0..3 { let a = i * 2.0944; let t = a.to_degrees(); solid_can(#{ x: sin(a) * 0.2, y: 0.68, z: cos(a) * 0.2, w: 0.1, h: 0.26, tilt: 74, turn: t, color: "#d5dcea" }); solid_can(#{ x: sin(a) * 0.33, y: 0.72, z: cos(a) * 0.33, w: 0.13, h: 0.09, top: 1.35, tilt: 74, turn: t, color: color }); }
}
fn make_arena(n) {
    if !model("arena" + n) { return; }
    let a = content("arenas")[n]; let rows = rows_of(n);
    solid_block(#{ x: 0, y: -1.5, z: 0, w: 40, h: 1, d: 44, color: a.ground, look: a.look });
    let edge = mix(a.block, "#ffffff", 0.25);
    if a.crumbles == () { solid_block(#{ x: 0, y: -0.55, z: 0, w: 10.7, h: 1.0, d: 13.7, round: 0.2, color: a.block }); solid_block(#{ x: 0, y: -0.1, z: 0, w: 10.4, h: 0.16, d: 13.4, round: 0.07, color: edge }); }
    // Tiles in two shades, laid in large squares
    if a.crumbles == () { stand_box(0, -0.06, 0, 10.0, 0.06, 13.0, a.floor); for r in 0..13 { for c in 0..10 { if (r + c) % 2 == 0 { put_box(sx(c * 2 + 1), 0.0, sz(r * 2 + 1), 0.985, 0.012, 0.985, mix(a.floor, "#ffffff", 0.35)); } } } }
    for b in big_boxes(rows, "i") { put_box(sx(b[0] + b[2] / 2.0), 0.0, sz(b[1] + b[3] / 2.0), b[2] * 0.5, 0.02, b[3] * 0.5, "#a8e0ff"); for k in 0..4 { solid_block(#{ x: sx(b[0] + b[2] * (0.2 + k * 0.2)), y: 0.011, z: sz(b[1] + b[3] / 2.0), w: 0.03, h: 0.003, d: min(b[3] * 0.4, 0.9), turn: 24, color: "#ffffff" }); } }
    for b in big_boxes(rows, "o") { for r in 0..b[3] { for c in 0..b[2] { put_box(sx(b[0] + c + 0.5), 0.0, sz(b[1] + r + 0.5), 0.46, 0.035, 0.46, "gold", 0.02); } } }
    for b in big_boxes(rows, "#") {
        let x = sx(b[0] + b[2] / 2.0); let z = sz(b[1] + b[3] / 2.0);
        build_wall(x, z, b[2] * 0.5 - 0.02, b[3] * 0.5 - 0.02, a.block, edge, b[0] + b[1]);
    }
    if a.crumbles != () { for b in big_boxes(rows, "#") { put_can(sx(b[0] + b[2] / 2.0), 0.9, sz(b[1] + 0.5), 0.3, 0.7, a.block); put_lamp(sx(b[0] + b[2] / 2.0), 1.3, sz(b[1] + 0.5), 0.26, "#ffb8f0"); } }
    // What stands around, the same from both ends
    for i in 0..24 {
        let turn = if i % 2 == 0 { 1.0 } else { -1.0 }; let k = i / 2; let s = 0.75 + luck(k * 7 + n) * 0.6;
        let x = turn * (if k % 3 == 0 { -4.6 + k * 0.85 } else { 6.4 + luck(k * 3 + n * 5) * 1.6 }); let z = turn * (if k % 3 == 0 { 8.1 + luck(k + n) * 1.6 } else { -6.4 + k * 1.15 });
        // (The benches stand there)
        if turn < 0.0 && k % 3 == 0 { continue; }
        switch n {
            0 | 5 => if k % 3 == 1 { put_bush(x, -1.0, z, 1.3 * s, 0.9 * s, "leaves"); } else { solid_tree(#{ x: x, y: -1.0, z: z, w: 1.6 * s, h: 1.9 * s, color: "leaves", trunk: "wood", seed: i + n * 30 }); },
            1 => grow_cactus(x, -1.0, z, 0.8 * s, 1.5 * s, "leaves", i),
            2 => grow_crystals(x, -1.0, z, 1.2 * s, "#8fd8ff", "jelly"),
            3 | 7 => grow_crystals(x, -1.0, z, 1.1 * s, if k % 2 == 0 { "#a77bff" } else { "#ff7fd0" }, "glow"),
            4 => if k % 2 == 0 { solid_ball(#{ x: x, y: -0.95, z: z, w: 1.1 * s, h: 0.5, d: 0.9 * s, color: "#8fa3b8", look: "rock" }); } else { put_can(x, -0.96, z, 0.9 * s, 0.05, "#5cc27a"); },
            _ => { solid_ball(#{ x: x, y: -0.9, z: z, w: 1.3 * s, h: 0.9 * s, d: 1.1 * s, color: "#d79a68", look: "rock" }); }
        }
    }
    // Buckets of paint that somebody left at the corners
    for k in 0..4 { let x = [-5.15, 5.15, -5.15, 5.15][k]; let z = [-6.65, -6.65, 6.65, 6.65][k]; let c = ["red", "star", "star", "blue"][k];
        // (Large pails, with a band, a handle, and paint that ran over)
        stand_can(x, 0.0, z, 0.46, 0.46, 1.15, "#e8ecf4"); put_can(x, 0.44, z, 0.57, 0.06, "#ffffff"); put_can(x, 0.46, z, 0.48, 0.06, c); put_can(x, 0.22, z, 0.525, 0.14, c); for i in 0..5 { let a = i * 1.25; let long = 0.14 + luck(i + k) * 0.14; solid_block(#{ x: x + sin(a) * 0.27, y: 0.46 - long / 2.0, z: z + cos(a) * 0.27, w: 0.1, h: long, d: 0.06, turn: a.to_degrees(), round: 0.025, color: c }); } for i in 0..7 { let a = i * 0.35 - 1.05; put_ball(x + sin(a) * 0.29, 0.42 + cos(a) * 0.24, z - 0.1, 0.05, "#8f9ab8"); } }
    end_model();
}

// Those who watch, on benches behind the far edge. They cheer whoever covered more, and for the rival's tumbles on the way
fn draw_crowd(a) {
    let two = this.vs_two() && !this.demo; let joy = this.goos[0].joy;
    let glad = if joy > 0.0 || two && joy < 0.0 { 1.0 } else if this.goos[1].dizzy > 0.0 || two && this.goos[0].dizzy > 0.0 { 0.6 } else { 0.0 };
    draw_stand(#{ x: 0, y: -1.0, z: -8.0, seats: 9, rows: 2, size: 0.95, color: mix(a.block, "#ffffff", 0.35), glad: glad, sad: joy < 0.0 && !two, key: this.vs.arena });
}

fn draw_floor() {
    let a = this.vs_arena(); let n = this.vs.arena;
    make_arena(n);
    solid_model("arena" + n, #{});
    this.draw_crowd(a);
    if a.crumbles != () {
        // What's left of it, whose next edge shakes before it falls
        let f = this.fallen; let soon = f < 3 && this.time > falls_at(f) - 3.0;
        for k in 0..=f { if k < f && this.time - falls_at(k) > 1.2 { continue; }
            let w = 10.0 - k; let d = 13.0 - k; let drop = if k < f { let t = this.time - falls_at(k); t * t * 3.0 } else { 0.0 };
            // (A ring that falls is four long pieces, and what still stands is one)
            if k < f { for side in [-1, 1] { put_box(0, -0.35 - drop, side * (d / 2.0 - 0.25), w, 0.7, 0.5, a.block, 0.05); put_box(side * (w / 2.0 - 0.25), -0.35 - drop, 0, 0.5, 0.7, d, a.block, 0.05); } }
            else {
                put_box(0, -0.4, 0, w - 1.0, 0.76, d - 1.0, a.block, 0.05);
                let by = if soon { wave(26.0, 0) * 0.035 } else { 0.0 };
                for side in [-1, 1] { let c = if soon { mix(a.floor, "#ff8f4a", 0.45 + wave(7.0, 0) * 0.3) } else { a.floor }; put_box(by, -0.35, side * (d / 2.0 - 0.25), w, 0.7, 0.5, a.block, 0.05); put_box(by, 0.0, side * (d / 2.0 - 0.25), w - 0.04, 0.024, 0.46, c); put_box(side * (w / 2.0 - 0.25) + by, -0.35, 0, 0.5, 0.7, d - 1.0, a.block, 0.05); put_box(side * (w / 2.0 - 0.25) + by, 0.0, 0, 0.46, 0.024, d - 1.0, c); }
                put_box(0, -0.005, 0, w - 1.0, 0.03, d - 1.0, a.floor);
            }
        }
    }
    // The paint: a thick, round strip for each stretch of a row, which run into each other
    let looks = [this.vs_look(1).color, this.vs_look(2).color];
    if this.demo { looks = ["blue", content("foes")[1].color]; }
    let strips = this.strips;
    for r in 0..26 { for p in strips[r] {
        let wide = (p[2] - p[1]) * 0.5; let x = sx((p[1] + p[2]) / 2.0); let z = sz(r + 0.5);
        let tall = 0.09 + (r % 2) * 0.006; let c = looks[p[0] - 1];
        // (Its ends are round, so an edge looks poured and not cut)
        if wide > 0.6 { solid_block(#{ x: x, y: 0.012, z: z, w: wide - 0.5, h: tall, d: 0.6, round: 0.04, color: c }); }
        for end in [-1, 1] { solid_can(#{ x: x + end * max(wide / 2.0 - 0.27, 0.0), y: 0.012, z: z, w: 0.62, h: tall, round: 0.04, color: c }); if wide < 0.6 { break; } }
        // (The second side's has white drops in it, so nobody needs to see its color)
        if p[0] == 2 { let c = p[1] + (3 - (p[1] + r * 2) % 4) % 4; while c < p[2] { solid_can(#{ x: sx(c + 0.5), y: 0.05, z: z, w: 0.13, h: 0.03, sides: 6, color: "#ffffff" }); c += 4; } }
    } }
    for b in this.splats {
        let age = this.time - b[3]; if age > 0.5 || age < 0.0 { continue; }
        for k in 0..9 { let an = k * 0.698 + b[0]; let far = 0.4 + age * 3.6; put_ball(sx(b[0]) + sin(an) * far, 0.1 + sin(min(age * 6.3, 3.14)) * 0.8, sz(b[1]) + cos(an) * far, 0.24 - age * 0.32, looks[b[2] - 1]); }
    }
    let rows = this.arena_rows();
    switch n {
        3 => for d in [[2.5, 2.5], [17.5, 2.5], [7.5, 9.5], [12.5, 9.5]] { for half in 0..2 {
            let x = if half == 0 { d[0] } else { 20.0 - d[0] }; let z = if half == 0 { d[1] } else { 26.0 - d[1] };
            let c = if d[1] < 5.0 { if d[0] < 10.0 { "#ffb02e" } else { "#3fd8c0" } } else if d[0] < 10.0 { "#ff7fd0" } else { "#c8f04a" };
            put_can(sx(x), 0.05, sz(z), 0.86, 0.1, "#ffffff"); put_can(sx(x), 0.075, sz(z), 0.7, 0.1, "#2a1c50");
            for k in 0..5 { let an = this.time * 2.6 + k * 1.2566; put_lamp(sx(x) + cos(an) * 0.24, 0.15, sz(z) + sin(an) * 0.24, 0.1, c); }
        } },
        4 => for m in mops(this.time) {
            let x = sx(m[0]); let z = sz(m[1]); let rub = wave(9.0, m[0]) * 10.0;
            solid_goo(#{ name: "mop" + (if m[1] > 13.0 { 1 } else { 0 }), x: x, y: 0.05, z: z, size: 0.8, color: "bristle", mood: "sleepy", turn: if this.vs_two() { 0 } else { m[2] }, tilt: this.tilt_of(0), wears: ["moustache"] });
            let ahead = m[2] / 57.3 + rub / 57.3; solid_ball(#{ x: x + sin(ahead) * 0.55, y: 0.1, z: z + cos(ahead) * 0.55, w: 0.95, h: 0.24, d: 0.5, turn: m[2] + rub, color: "#f4f6fa" });
        },
        5 => for f in this.owners {
            let x = sx(f[0]); let z = sz(f[1]); let c = if f[2] == 0 { "#e8eef4" } else { looks[f[2] - 1] };
            let id = "sprinkler " + f[2]; if model(id) { build_sprinkler(c, a.block, f[2]); end_model(); } if model("nozzles " + f[2]) { build_nozzles(c); end_model(); }
            solid_model(id, #{ x: x, z: z }); solid_model("nozzles " + f[2], #{ x: x, z: z, turn: if f[2] > 0 { this.time * 150.0 % 360.0 } else { 0.0 } });
            if f[2] > 0 { for k in 0..5 { let t = (this.time * 1.4 + k * 0.2) % 1.0; let an = k * 1.2566; put_ball(x + sin(an) * t * 0.36, 0.74 + t * (1.0 - t) * 1.4 - t * 0.5, z + cos(an) * t * 0.36, 0.09, c); } }
        },
        6 => { let t = this.time % 14.0; let up = if t > 7.0 { min((t - 7.0) * 3.0, 1.0) } else { max(1.0 - t * 3.0, 0.0) }; if this.time < 1.0 { up = 0.0; } let soon = t > 5.4 && t < 7.0;
            for b in big_boxes(rows, "g") { let x = sx(b[0] + b[2] / 2.0); let z = sz(b[1] + b[3] / 2.0); put_box(x + if soon { wave(28.0, b[0]) * 0.03 } else { 0.0 }, -0.27 + up * 0.55, z, b[2] * 0.5 - 0.05, 0.66, b[3] * 0.5 - 0.06, if soon { "#ffd23e" } else { "#ff9a5a" }, 0.08); for k in 0..b[2] { put_box(sx(b[0] + k + 0.5), 0.07 + up * 0.55, z, 0.14, 0.02, 0.3, "#ffffff"); } } }
        _ => {}
    }
}
// Which way a goo leans back, so its face is seen from straight above
fn tilt_of(s) { if this.vs_two() && !this.demo { -58 } else { -38 } }

fn draw_goos() {
    for s in 0..2 {
        let g = this.goos[s]; let look = if this.demo && s == 1 { content("foes")[1] } else { this.vs_look(s + 1) };
        let two = this.vs_two() && !this.demo; let away = two && s == 1 && this.turned;
        let up = if g.air > 0.0 { sin((0.45 - g.air) / 0.45 * 3.1416) * 1.3 } else { 0.0 };
        let fast = distance(0, 0, g.vx, g.vz);
        let mood = if g.joy > 0.0 { "joy" } else if g.joy < 0.0 { "sad" } else if g.dizzy > 0.0 { "dizzy" } else if g.air > 0.0 { "surprised" } else if g.ink >= 1.0 { "joy" } else { "happy" };
        let x = sx(g.x); let z = sz(g.z);
        // A roller in front of it, wet with its color
        if g.air <= 0.0 && g.dizzy <= 0.0 && this.phase != "tell" && this.phase != "done" {
            let a = g.face / 57.3; let rx = x + sin(a) * 0.5; let rz = z + cos(a) * 0.5;
            solid_can(#{ x: rx, y: 0.17, z: rz, w: 0.26, h: 0.82, roll: 90, turn: g.face, round: 0.05, color: look.color }); solid_can(#{ x: rx, y: 0.17, z: rz, w: 0.1, h: 0.96, roll: 90, turn: g.face, color: "#f4f6fa" });
        }
        if up > 0.0 { solid_can(#{ x: x, y: 0.09, z: z, w: 3.3, h: 0.015, color: fade(look.color, 0.35) }); }
        solid_goo(#{ name: "painter " + s, x: x, y: 0.05 + up, z: z, size: 0.95 + up * 0.15, color: look.color, eyes: look.eyes, wears: look.wears, mood: mood, turn: if away { 180 } else { limit(g.vx * 5.0, -35, 35) }, tilt: this.tilt_of(s), clear: 0.35 });
    }
}

// The share of each side, as one bar in which they push each other
fn draw_share(y) {
    // (Nothing gives it away while it's counted out)
    let p = if this.phase == "tell" && this.told_part < 1.0 { [0.0, 0.0] } else { this.parts() }; let looks = [this.vs_look(1), this.vs_look(2)]; let w = 0.6; let x = 0.2;
    rect(x - 0.012, y - 0.012, w + 0.024, 0.074, 0.037, "shade");
    let a = glide("share 1", p[0]) / 100.0 * w; let b = glide("share 2", p[1]) / 100.0 * w;
    if a > 0.03 { rect(x, y, a, 0.05, 0.022, looks[0].color); }
    if b > 0.03 { rect(x + w - b, y, b, 0.05, 0.022, looks[1].color); }
    plain_rect(x + w / 2.0 - 0.002, y, 0.004, 0.05, "#ffffff70");
}

fn draw_button_splat(s) {
    let b = splat_spot(s); let g = this.goos[s]; let look = this.vs_look(s + 1); let full = g.ink >= 1.0; let mid_x = b.x + b.w / 2.0; let mid_y = b.y + b.h / 2.0;
    let away = s == 1 && this.turned;
    let size = b.w * if full { 1.0 + wave(6.0, 0) * 0.04 } else { 0.94 };
    oval(mid_x - size / 2.0, mid_y - size / 2.0, size, size, if full { "star" } else { "shade" });
    let inner = size * 0.84; oval(mid_x - inner / 2.0, mid_y - inner / 2.0, inner, inner, if full { look.color } else { mix("shade", look.color, 0.25) });
    // It fills from its foot
    if !full && g.ink > 0.08 { let q = inner * g.ink; plain_oval(mid_x - q / 2.0, mid_y - q / 2.0, q, q, look.color); }
    sign("sun", mid_x - 0.045, mid_y - 0.045, 0.09, 0.09, if full { "light" } else { "#ffffff60" }, if away { 180 } else { 0 });
}
fn draw_stick_of(s) {
    let g = this.goos[s]; if g.at == () { return; }
    let c = fade("light", 0.5); ring(g.at[0] - 0.1, g.at[1] - 0.1, 0.2, 0.2, 0.01, c); plain_oval(g.at[0] + g.at[2] * 0.6 - 0.04, g.at[1] + g.at[3] * 0.6 - 0.04, 0.08, 0.08, c);
}
// Words for a side: over the near end, or turned around over the far one
fn tell_side(s, words, size, color) {
    let high = view_height(); let away = s == 1 && this.turned; let y = if !this.vs_two() { high * 0.44 } else if s == 0 { high * 0.66 } else { high * 0.34 };
    let fit = fits(words, 0.84, size); let w = words.len() * fit * 0.56 + 0.14; rect(0.5 - w / 2.0, y - fit * 0.75, w, fit * 1.5, 0.06, "shade");
    text(words, 0.5, y + 0.003, fit, color, if away { 180 } else { 0 });
}

fn draw() {
    let a = this.vs_arena(); let high = view_height();
    look_at(this);
    sky(a.sky[0], a.sky[1]); sunlight(-0.4, 0.8, 0.3, if this.vs.arena == 7 || this.vs.arena == 3 { 0.75 } else { 0.9 });
    this.draw_floor();
    this.draw_goos();
    if !this.demo { this.draw_words(); }
    this.draw_vs();
}
fn draw_words() {
    let high = view_height(); let two = this.vs_two(); let a = this.vs_arena();
    if this.vs.screen == "over" { return; }
    let clock = "" + max(this.left.ceiling().to_int(), 0); let late = this.left <= 10.0;
    let p = this.parts();
    if two {
        // A clock on each side, facing who reads it
        for s in 0..2 {
            let y = if s == 0 { high - 0.125 } else { 0.125 }; let x = if s == 0 { 0.12 } else { 0.88 }; let away = s == 1 && this.turned; if s == 1 && !away { x = 0.88; }
            oval(x - 0.075, y - 0.075, 0.15, 0.15, if late { "bad" } else { "shade" }); text(clock, x, y + 0.002, 0.08, "light", if away { 180 } else { 0 });
            let look = this.vs_look(s + 1); rect(0.27, y - 0.045, 0.46, 0.09, 0.045, "shade"); this.vs_goo(s + 1, "bar goo" + s, if away { 0.62 } else { 0.28 }, y - 0.055, 0.1, "happy");
            text(if this.phase == "tell" && this.told_part < 1.0 { "?" } else { part_words(p[s]) }, if away { 0.45 } else { 0.55 }, y + 0.002, 0.062, "light", if away { 180 } else { 0 });
        }
        for s in 0..2 { this.draw_button_splat(s); }
    } else {
        this.vs_goo(1, "bar goo1", 0.05, 0.02, 0.12, "happy"); this.vs_goo(2, "bar goo2", 0.83, 0.02, 0.12, "happy");
        this.draw_share(0.055);
        oval(0.425, 0.012, 0.15, 0.15, if late { "bad" } else { "shade" }); text(clock, 0.5, 0.09, if late { 0.085 + changed("clock", clock) * 0.02 } else { 0.08 }, "light");
        this.draw_button_splat(0);
    }
    draw_hold(this.hold_spot());
    if this.talking() { return; }
    for s in 0..if two { 2 } else { 1 } { this.draw_stick_of(s); }
    if this.phase == "count" {
        let n = "" + max(this.count.ceiling().to_int(), 1);
        for s in 0..if two { 2 } else { 1 } { this.tell_side(s, n, 0.17, "star"); }
        if !two { hint(a.says, high * 0.44 + 0.19); hint("Slide a thumb to run", high - 0.05); }
    } else if this.phase == "tell" {
        // Both shares grow together, and one stops first
        let t = limit(this.told_part, 0.0, 1.0); let top = max(max(p[0], p[1]), 1.0);
        rect(0.08, high * 0.36, 0.84, 0.44, 0.07, "shade");
        text(if this.told_part < 0.0 { "Time!" } else if this.told_part < 1.0 { "Who covered more?" } else { let s = this.ahead(); if s == 0 { "Just as much!" } else { this.vs_does(s, "win!", "wins!") } }, 0.5, high * 0.36 + 0.075, 0.075, "star");
        for s in 0..2 {
            let y = high * 0.36 + 0.15 + s * 0.135; let now = min(top * t, p[s]); let look = this.vs_look(s + 1);
            this.vs_goo(s + 1, "tell goo" + s, 0.11, y - 0.01, 0.12, if this.told_part >= 1.0 && this.ahead() == s + 1 { "joy" } else { "happy" });
            rect(0.26, y + 0.025, 0.42, 0.07, 0.035, "#ffffff28"); let w = 0.42 * now / max(top, 60.0) ; if w > 0.04 { rect(0.26, y + 0.025, w, 0.07, 0.033, look.color); }
            text(part_words(now), 0.79, y + 0.062, 0.06, "light");
        }
    } else if this.phase == "play" && a.crumbles != () && this.fallen < 3 && this.time > falls_at(this.fallen) - 3.0 { hint("The edge is about to fall!", if two { high / 2.0 } else { 0.26 }); }
}
