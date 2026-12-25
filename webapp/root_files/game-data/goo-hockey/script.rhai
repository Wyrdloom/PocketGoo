// Goo Hockey. The table lies flat: x goes from -1 to 1 across, and z from -1.5 at the far end to 1.5 at the near one. Side 0
// is the near player, and side 1 the far one, a person or the computer. All that's on a table looks the same from both
// ends, half a turn around its middle, so neither side has an advantage.
//
// `phase` is menu, pick, map, count, play, goal, between, over, or hold (stopped for a moment). `mode` is solo, two, or cup.
// `pads` are the two paddles: where they are, how they move, `level` (-1 for a person, or one of `foes`), and what the
// computer has in mind. `pucks` are one or two. `past` has where the pucks were a moment ago, since the computer sees late.
// `power` is the surprise that's on, as #{ kind, left }.

fn start(puzzle) {
    let game = #{
        v: 1, phase: "menu", show: true, back: "menu", mode: "solo", table: 0, foe: 0, hat: "", hats: [""], stars: [], round: 0, won_round: -1,
        pads: [new_pad(0, 2), new_pad(1, 2)], pucks: [], score: [0, 0], games: [0, 0], clock: 0.0, time: 0.0, count: 0.0, serve: -1,
        last: "", winner: -1, power: (), next_power: 12.0, past: [], past_wait: 0.0, half: 0.0, side_in: 0, quiet: 0.0, upright: false, steps: 0,
        talk: [], said: 0, told: [], hold_from: "play"
    };
    game.attract();
    game
}

fn new_pad(side, level) {
    let z = if side == 0 { 1.1 } else { -1.1 };
    #{ x: 0.0, z: z, vx: 0.0, vz: 0.0, tx: 0.0, tz: z, kx: 0.0, kz: 0.0, level: level, finger: -1, hit: 0.0, joy: 0.0, aim: 0.0, bank: 0, wait: 0.0, off: 0.0, think: 0.0 }
}

fn theme() { #{ button: "button", panel: "panel" } }
fn the_table() { content("tables")[this.table] }
fn puck_size(p) { if p.giant { 0.17 } else { 0.11 } }
fn goal_half() { min(0.5 + max(this.clock - setting("slow_after"), 0.0) * 0.01 + if this.power != () && this.power.kind == "wide" { 0.22 } else { 0.0 }, 0.74) }
fn two_people() { this.mode == "two" }
// Whether what the far player reads is turned to face them
fn turned() { this.mode == "two" && !this.upright }

/* ---- Beginning, scoring, and ending ---- */

// Behind the menu, two goos play by themselves
fn attract() {
    this.show = true; this.phase = "menu"; this.table = random(8);
    this.pads = [new_pad(0, 2), new_pad(1, 2)];
    this.score = [0, 0]; this.games = [0, 0];
    this.new_game(0.0);
}

fn begin_match() {
    this.pads = [new_pad(0, -1), new_pad(1, if this.mode == "two" { -1 } else { this.foe })];
    this.show = false; this.games = [0, 0]; this.winner = -1; this.upright = false;
    this.new_game(3.0);
}

fn new_game(wait) {
    this.score = [0, 0]; this.clock = 0.0; this.power = (); this.next_power = 11.0 + random() * 4.0; this.last = "";
    this.serve = -1;
    this.put_puck();
    this.count = wait;
    if !this.show { this.phase = if wait > 0.0 { "count" } else { "play" }; }
}

// One puck: in the middle, drifting to one side, or in front of whoever lost the last goal
fn put_puck() {
    let z = if this.serve < 0 { 0.0 } else if this.serve == 0 { 0.5 } else { -0.5 };
    let way = if random(2) == 0 { 1.0 } else { -1.0 };
    this.pucks = [new_puck(0.0, z, way * if z == 0.0 { 0.9 } else { 0.12 }, 0.0, "a")];
    // (The middle may have a bumper on it, or a gate)
    if z == 0.0 { this.pucks[0].x = way * 0.72; this.pucks[0].vx = 0.0; if this.table == 7 { this.pucks[0].x = way * 0.3; } }
    this.pucks[0].giant = this.power != () && this.power.kind == "giant";
    this.past = []; this.half = 0.0; this.quiet = 0.0;
}
fn new_puck(x, z, vx, vz, name) { #{ x: x, z: z, vx: vx, vz: vz, name: name, giant: false, hole: 0.0, wall: 0.0, trail: [], born: 0.0 } }

fn scored(side, at) {
    this.score[side] += 1;
    this.pads[side].joy = 1.6; this.pads[1 - side].joy = -1.6;
    if !this.show { sound(if side == 0 || this.mode == "two" { "goal" } else { "missed" }); shake(0.3); if side == 0 || this.mode == "two" { sound("cheer"); } }
    look_at(this);
    let there = on_screen(at.x, 0.1, if side == 0 { -1.5 } else { 1.5 });
    if there != () { burst(there.x, there.y, if at.name == "a" { "puck" } else { "puck2" }, 26); }
    this.pucks = this.pucks.filter(|p| p.name != at.name);
    if this.score[side] >= setting("goals") {
        if this.show { this.new_game(0.0); return; }
        this.games[side] += 1; this.power = ();
        this.pucks = [];
        this.last = side;
        if this.games[side] >= 2 { this.end_match(side); } else { this.phase = "between"; this.count = 2.6; sound("win"); }
        return;
    }
    if this.pucks.len() == 0 { this.serve = 1 - side; if this.show { this.put_puck(); return; } this.phase = "goal"; this.count = 1.1; this.last = side; }
}

fn end_match(side) {
    this.phase = "over"; this.winner = side; this.count = 0.8; this.won_round = -1;
    this.pads[side].joy = 99.0; this.pads[1 - side].joy = -99.0;
    sound(if side == 0 || this.mode == "two" { "win" } else { "lose" });
    if this.mode == "cup" && side == 0 {
        let stars = if this.games[1] == 0 { 3 } else { 2 };
        let first = this.round >= this.stars.len();
        while this.stars.len() <= this.round { this.stars.push(0); }
        this.stars[this.round] = max(this.stars[this.round], stars);
        this.won_round = stars;
        let hat = content("cup")[this.round][2];
        if !this.hats.contains(hat) { this.hats.push(hat); this.hat = hat; }
        if first && this.round == 7 { this.tell("end"); }
    }
    if this.mode == "two" || side == 0 { fireworks(["star", "puck", "blue", "red"], 0.5); }
}

fn play_round(n) {
    this.round = n; this.mode = "cup";
    let one = content("cup")[n];
    this.foe = one[0]; this.table = one[1];
    this.begin_match();
    this.tell("c" + (n + 1));
}

/* ---- Moments of play ---- */

// A demo: the hardest goo at both ends, match after match, around the tables
fn demo_match() {
    this.mode = "solo"; this.foe = content("foes").len() - 1; this.rest = 0.0;
    this.begin_match();
    this.pads = [new_pad(0, this.foe), new_pad(1, this.foe)];
}
fn demo_on(seconds) {
    if this.demoing != true { this.demoing = true; this.talk = []; this.demo_match(); return; }
    if this.phase == "hold" { this.phase = this.hold_from; }
    if this.phase == "over" { this.rest += seconds; if this.rest > 4.0 { this.table = (this.table + 1) % content("tables").len(); this.demo_match(); } }
}

fn on_frame(seconds) {
    if demo() { this.demo_on(seconds); }
    if this.talk_frame(seconds) { return true; }
    this.time += seconds;
    if this.phase == "hold" { return true; }
    for s in 0..2 { this.pads[s].hit = max(this.pads[s].hit - seconds * 5.0, 0.0); let joy = this.pads[s].joy; this.pads[s].joy = if joy > 0.0 { max(joy - seconds, 0.0) } else { min(joy + seconds, 0.0) }; }
    if this.phase == "over" { this.count = max(this.count - seconds, 0.0); return true; }
    if this.phase == "count" || this.phase == "goal" || this.phase == "between" {
        let was = this.count.ceiling();
        this.count -= seconds;
        if this.phase == "count" && this.count.ceiling() < was { sound(if this.count > 0.0 { "count" } else { "start" }); }
        if this.count <= 0.0 {
            if this.phase == "between" { this.new_game(1.6); } else {
                if this.phase == "goal" { this.put_puck(); }
                this.phase = "play";
            }
        }
        // (Paddles can take their places meanwhile)
        this.guide_pads(seconds);
        let pucks = this.pucks; this.pucks = [];
        this.move_all(seconds);
        if this.pucks.len() == 0 { this.pucks = pucks; }
        for p in this.pucks { for s in 0..2 {
            // (Room is kept around a puck that waits)
            let d = distance(this.pads[s].x, this.pads[s].z, p.x, p.z);
            if d < 0.31 { let nx = if d > 0.001 { (this.pads[s].x - p.x) / d } else { 0.0 }; let nz = if d > 0.001 { (this.pads[s].z - p.z) / d } else { 1.0 - s * 2.0 }; if abs(p.x + nx * 0.31) > 0.83 { nx = -nx; } this.pads[s].x = p.x + nx * 0.31; this.pads[s].z = p.z + nz * 0.31; }
        } }
        return true;
    }
    this.clock += seconds;
    this.surprise(seconds);
    this.remember(seconds);
    this.guide_pads(seconds);
    this.move_all(seconds);
    if this.show || this.phase == "play" { this.keep_going(seconds); }
    true
}

fn surprise(seconds) {
    if this.power != () {
        this.power.left -= seconds;
        if this.power.left <= 0.0 {
            if this.power.kind == "two" && this.pucks.len() > 1 {
                // The one that's further from both goals melts away
                let go_first = if abs(this.pucks[0].z) < abs(this.pucks[1].z) { 0 } else { 1 };
                this.pucks.remove(go_first);
            }
            for i in 0..this.pucks.len() { this.pucks[i].giant = false; }
            this.power = (); this.next_power = 9.0 + random() * 6.0;
        }
        return;
    }
    this.next_power -= seconds;
    if this.next_power > 0.0 { return; }
    let kinds = [];
    for k in ["two", "wide", "sticky", "giant"] { if k != this.last_kind && !(k == "sticky" && this.table == 3) { kinds.push(k); } }
    let kind = pick(kinds);
    this.last_kind = kind;
    this.power = #{ kind: kind, left: 10.0 };
    if !this.show { sound("surprise"); }
    if kind == "two" {
        let way = if this.pucks[0].x > 0.0 { -1.0 } else { 1.0 };
        let name = if this.pucks[0].name == "a" { "b" } else { "a" };
        this.pucks.push(new_puck(way * 0.7, 0.0, 0.0, 0.0, name));
    }
    if kind == "giant" { for i in 0..this.pucks.len() { this.pucks[i].giant = true; } }
}

// Sees that play never stops: a puck that lies where nobody gets it, or stays at one end too long, slips away toward the other
fn keep_going(seconds) {
    if this.pucks.len() == 0 { return; }
    let p = this.pucks[0];
    let side = if p.z > 0.0 { 0 } else { 1 };
    this.half = if side == this.side_in { this.half + seconds } else { 0.0 };
    this.side_in = side;
    for i in 0..this.pucks.len() {
        let p = this.pucks[i];
        if distance(0, 0, p.vx, p.vz) < 0.12 { this.pucks[i].still = (p.still ?? 0.0) + seconds; } else { this.pucks[i].still = 0.0; }
    }
    if this.half > 7.0 || (p.still ?? 0.0) > 3.0 {
        let to = if this.half > 7.0 { if side == 0 { -1.0 } else { 1.0 } } else if random(2) == 0 { 1.0 } else { -1.0 };
        this.pucks[0].vz = to * 1.5; this.pucks[0].vx = (random() - 0.5) * 1.4; this.pucks[0].still = 0.0;
        this.half = 0.0;
        sound("whoosh");
    }
    for i in 1..this.pucks.len() { if (this.pucks[i].still ?? 0.0) > 3.0 { this.pucks[i].vz = if this.pucks[i].z > 0.0 { -1.5 } else { 1.5 }; this.pucks[i].still = 0.0; } }
}

/* ---- Who moves the paddles ---- */

fn guide_pads(seconds) {
    let touches = fingers();
    if touches.len() > 0 { look_at(this); }
    for s in 0..2 {
        if this.pads[s].level >= 0 { this.think(s, seconds); continue; }
        // A finger belongs to the half it came down on, until it's lifted
        let mine = ();
        for f in touches {
            let from = on_ground(f.from_x, f.from_y, 0.05);
            if from == () || (this.mode == "two" && (from.z < 0.0) != (s == 1)) { continue; }
            if mine == () || f.id == this.pads[s].finger { mine = f; }
        }
        let pad = this.pads[s];
        if mine != () {
            let at = on_ground(mine.x, mine.y, 0.05);
            pad.finger = mine.id;
            // (The paddle is a little ahead of the finger, so it can be seen)
            if at != () { pad.tx = at.x; pad.tz = at.z + if s == 0 { -0.12 } else { 0.12 }; }
            pad.kx = 0.0; pad.kz = 0.0;
            if s == 1 { this.upright = false; }
        } else {
            pad.finger = -1;
            let way = keys_of(s, this.mode == "two");
            if s == 1 && (way[0] != 0.0 || way[1] != 0.0) { this.upright = true; }
            let part = min(seconds * 13.0, 1.0);
            pad.kx += (way[0] * 2.9 - pad.kx) * part; pad.kz += (way[1] * 2.9 - pad.kz) * part;
            pad.tx = pad.x + pad.kx * seconds; pad.tz = pad.z + pad.kz * seconds;
        }
        this.pads[s] = pad;
    }
}
fn keys_of(side, two) {
    let x = 0.0; let z = 0.0;
    let near = side == 0;
    if (near && held("ArrowLeft")) || (!(two && near) && held("a")) || (!near && held("2:ArrowLeft")) { x -= 1.0; }
    if (near && held("ArrowRight")) || (!(two && near) && held("d")) || (!near && held("2:ArrowRight")) { x += 1.0; }
    if (near && held("ArrowUp")) || (!(two && near) && held("w")) || (!near && held("2:ArrowUp")) { z -= 1.0; }
    if (near && held("ArrowDown")) || (!(two && near) && held("s")) || (!near && held("2:ArrowDown")) { z += 1.0; }
    if x != 0.0 && z != 0.0 { x *= 0.71; z *= 0.71; }
    [x, z]
}

// What the pucks did lately, for the computer to see late
fn remember(seconds) {
    this.past_wait -= seconds;
    if this.past_wait > 0.0 { return; }
    this.past_wait = 0.03;
    this.past.push([this.clock, this.pucks.map(|p| [p.x, p.z, p.vx, p.vz])]);
    if this.past.len() > 18 { this.past.remove(0); }
}
fn seen_ago(late) {
    let i = this.past.len() - 1;
    while i > 0 && this.clock - this.past[i][0] < late { i -= 1; }
    if i < 0 { [] } else { this.past[i][1] }
}

// The computer's paddle: it sees late, guesses where the puck is by now, is a little off, and only moves so fast. It thinks
// as if its own goal were at z = 1.5
fn think(s, seconds) {
    let who = content("foes")[this.pads[s].level];
    let own = if s == 0 { 1.0 } else { -1.0 };
    let pad = this.pads[s];
    let x = pad.x * own; let z = pad.z * own;
    pad.think -= seconds;
    if pad.think <= 0.0 {
        pad.think = 0.5 + random() * 0.4;
        pad.off = (random() - 0.5) * 2.0 * who.off;
        pad.aim = (random() - 0.5) * (0.76 + who.off * 2.0);
        pad.bank = if random() < who.bank { if random(2) == 0 { 1 } else { -1 } } else { 0 };
    }
    let tx = 0.0; let tz = who.home;
    let pace = who.pace;
    // The puck that matters most: the one closest to its goal, or on its way there
    let best = (); let worst = -99.0;
    for p in this.seen_ago(who.react) {
        let near = p[1] * own + limit(p[3] * own, -1.0, 2.5) * 0.4;
        if near > worst { worst = near; best = p; }
    }
    if best != () && (this.show || this.phase == "play") {
        let late = who.react * 0.85;
        let vx = best[2] * own; let vz = best[3] * own;
        let px = fold(best[0] * own + vx * late); let pz = min(best[1] * own + vz * late, 1.39);
        let fast = distance(0, 0, vx, vz);
        if vz > 0.55 && z > pz {
            // Coming: get in its way
            let t = max(who.home - pz, 0.0) / vz;
            tx = limit(fold(px + vx * t) + pad.off, -0.7, 0.7);
            if pz > 0.7 { tz = min(pz + 0.24, 1.3); }
            pad.wait = who.rest * 0.4;
        } else if pz > -0.04 && fast < 2.2 {
            pad.wait -= seconds;
            if pad.wait <= 0.0 {
                // Get behind it, then hit it through
                let gx = pad.aim; if pad.bank != 0 { gx = pad.bank * (1.78 - pad.aim); }
                let dx = gx - px; let dz = -1.5 - pz;
                let far = distance(0, 0, dx, dz); dx /= far; dz /= far;
                let bx = px - x; let bz = pz - z;
                let to = max(distance(0, 0, bx, bz), 0.01);
                if z < pz + 0.05 {
                    // It got past: go around it, not through it into the own goal
                    tx = px + if x > px { 0.36 } else { -0.36 }; if abs(tx) > 0.83 { tx = px + if x > px { -0.36 } else { 0.36 }; }
                    tz = min(pz + 0.4, 1.33);
                } else if (bx * dx + bz * dz) / to > 0.86 || pz > 1.12 { tx = px + dx * 0.3 + pad.off * 0.4; tz = pz + dz * 0.3; }
                else { tx = px - dx * 0.4 + pad.off * 0.3; tz = pz - dz * 0.4; pace *= 0.9; }
            } else { tx = px * 0.55; }
        } else {
            pad.wait = who.rest;
            tx = limit(px * 0.4 + pad.off * 0.6, -0.4, 0.4);
            pace *= 0.7;
        }
    } else { pace *= 0.6; }
    tx *= own; tz *= own;
    // Up to speed a little at a time, and slower as it gets there
    let dx = tx - pad.x; let dz = tz - pad.z;
    let far = distance(0, 0, dx, dz);
    let want = min(pace, far * 9.0);
    let wx = if far > 0.001 { dx / far * want } else { 0.0 }; let wz = if far > 0.001 { dz / far * want } else { 0.0 };
    let gx = wx - pad.kx; let gz = wz - pad.kz;
    let gap = distance(0, 0, gx, gz);
    let most = who.quick * seconds;
    if gap > most { gx = gx / gap * most; gz = gz / gap * most; }
    pad.kx += gx; pad.kz += gz;
    pad.tx = pad.x + pad.kx * seconds; pad.tz = pad.z + pad.kz * seconds;
    this.pads[s] = pad;
}
// Where a puck that bounces off the sides is by now
fn fold(x) { while x > 0.89 || x < -0.89 { x = if x > 0.89 { 1.78 - x } else { -1.78 - x }; } x }

/* ---- Everything that moves ---- */

fn bumpers() { if this.table == 1 { [[0.5, -0.3, 0.1], [-0.5, 0.3, 0.1], [0.0, 0.0, 0.1]] } else { [] } }
fn gate_x() { sin(this.time * 1.1) * 0.36 }
fn wind() { if this.table != 4 { 0.0 } else { limit(sin(this.time * 0.8) * 2.2, -1.0, 1.0) } }
// Round places that slow a puck: [x, z, how wide from the middle, how much]
fn sticky_places() {
    let all = if this.table == 3 { [[0.52, -0.62, 0.3, 2.2], [-0.52, 0.62, 0.3, 2.2]] } else { [] };
    if this.power != () && this.power.kind == "sticky" { for at in [[0.42, 0.8], [-0.42, -0.8], [-0.62, 0.34], [0.62, -0.34]] { all.push([at[0], at[1], 0.21, 3.0]); } }
    all
}

// Moves the paddles and pucks on by a moment, in steps short enough that nothing can pass through anything: a puck goes
// under 0.04 in one, and a paddle under 0.05, while a paddle and a puck touch from 0.28 apart
fn move_all(seconds) {
    let steps = max((seconds / 0.0085).ceiling().to_int(), 1);
    let dt = seconds / steps;
    let pads = this.pads; let pucks = this.pucks;
    let goal = this.goal_half(); let table = this.table;
    let bumps = this.bumpers(); let slows = this.sticky_places(); let blow = this.wind();
    let gate = this.gate_x(); let slick = if table == 2 { 0.03 } else { 0.22 }; let most = if table == 2 { 4.6 } else { 4.2 };
    let keep = exp(-slick * dt);
    let quiet = this.show;
    let ways = [];
    for s in 0..2 {
        // As fast as a hand, and no faster
        let dx = pads[s].tx - pads[s].x; let dz = pads[s].tz - pads[s].z;
        let far = distance(0, 0, dx, dz);
        let part = if far > 5.0 * seconds { 5.0 * seconds / far } else { 1.0 };
        ways.push([dx * part / steps, dz * part / steps]);
        // (What a puck feels is the paddle's speed over the last few moments, so a finger that jumps doesn't launch it)
        let ease = min(seconds * 28.0, 1.0);
        pads[s].vx += (dx * part / seconds - pads[s].vx) * ease; pads[s].vz += (dz * part / seconds - pads[s].vz) * ease;
    }
    let done = [];
    for step in 0..steps {
        for s in 0..2 {
            let x = limit(pads[s].x + ways[s][0], -0.83, 0.83);
            let z = pads[s].z + ways[s][1];
            z = if s == 0 { limit(z, 0.17, 1.33) } else { limit(z, -1.33, -0.17) };
            // Round corners
            if abs(x) > 0.76 && abs(z) > 1.26 { let cx = if x > 0.0 { 0.76 } else { -0.76 }; let cz = if z > 0.0 { 1.26 } else { -1.26 }; let d = distance(x, z, cx, cz); if d > 0.07 { x = cx + (x - cx) / d * 0.07; z = cz + (z - cz) / d * 0.07; } }
            for b in bumps { let d = distance(x, z, b[0], b[1]); if d < b[2] + 0.17 && d > 0.001 { let by = (b[2] + 0.17) / d; x = b[0] + (x - b[0]) * by; z = b[1] + (z - b[1]) * by; } }
            pads[s].x = x; pads[s].z = z;
        }
        for i in 0..pucks.len() {
            let p = pucks[i];
            let r = if p.giant { 0.17 } else { 0.11 };
            let slow = keep;
            for at in slows { if distance(p.x, p.z, at[0], at[1]) < at[2] { slow *= 1.0 - at[3] * dt; } }
            p.vx = p.vx * slow + blow * 0.9 * dt; p.vz *= slow;
            if table == 5 {
                let d = distance(0, 0, p.x, p.z);
                if d < 0.62 && d > 0.02 { let by = 3.4 * (1.0 - d / 0.62) * dt; p.vx -= p.z / d * by - p.x / d * by * 0.35; p.vz += p.x / d * by + p.z / d * by * 0.35; }
            }
            let fast = distance(0, 0, p.vx, p.vz);
            if fast > most { p.vx *= most / fast; p.vz *= most / fast; }
            p.x += p.vx * dt; p.z += p.vz * dt;
            p.wall -= dt; p.hole -= dt;
            if table == 7 {
                for side in [-1.0, 1.0] { if p.hole <= 0.0 && distance(p.x, p.z, side * 0.62, 0.0) < 0.1 { p.x -= side * 1.24; p.hole = 0.45; p.trail = []; if !quiet { sound("whoosh"); } } }
            }
            for b in bumps {
                let d = distance(p.x, p.z, b[0], b[1]);
                if d < b[2] + r && d > 0.001 {
                    let nx = (p.x - b[0]) / d; let nz = (p.z - b[1]) / d;
                    p.x = b[0] + nx * (b[2] + r); p.z = b[1] + nz * (b[2] + r);
                    let along = p.vx * nx + p.vz * nz;
                    if along < 0.0 { let by = max(-along * 2.0, 0.9 - along); p.vx += nx * by; p.vz += nz * by; this.bumped = [b[0], b[1], this.time]; if !quiet { sound("boing"); } }
                }
            }
            if table == 6 {
                // The gate, 0.44 wide and 0.12 deep
                let cx = limit(p.x, gate - 0.22, gate + 0.22); let cz = limit(p.z, -0.06, 0.06);
                let d = distance(p.x, p.z, cx, cz);
                if d < r {
                    let nx = 0.0; let nz = if p.vz > 0.0 { -1.0 } else { 1.0 };
                    if d > 0.001 { nx = (p.x - cx) / d; nz = (p.z - cz) / d; p.x = cx + nx * r; p.z = cz + nz * r; } else { p.z = nz * (0.06 + r); }
                    let along = p.vx * nx + p.vz * nz;
                    if along < 0.0 { p.vx -= nx * along * 1.9; p.vz -= nz * along * 1.9; if !quiet && along < -0.3 { sound("wall"); } }
                }
            }
            for s in 0..2 {
                let d = distance(p.x, p.z, pads[s].x, pads[s].z);
                let touch = r + 0.17;
                if d >= touch { continue; }
                let nx = 0.0; let nz = if s == 0 { -1.0 } else { 1.0 };
                if d > 0.001 { nx = (p.x - pads[s].x) / d; nz = (p.z - pads[s].z) / d; }
                p.x = pads[s].x + nx * touch; p.z = pads[s].z + nz * touch;
                let along = (p.vx - pads[s].vx) * nx + (p.vz - pads[s].vz) * nz;
                if along < 0.0 {
                    p.vx -= nx * along * 1.85; p.vz -= nz * along * 1.85;
                    if along < -0.35 && pads[s].hit < 0.6 { if !quiet { sound(if along < -2.2 { "smack" } else { "hit" }); } pads[s].hit = 1.0; p.squash = [nx, nz, this.time, min(-along / 4.0, 1.0)]; }
                }
            }
            // Sides, round corners, and ends with a goal in the middle
            let hit = 0.0;
            let deep = 1.5 - r; let wide = 1.0 - r;
            let in_goal = abs(p.x) < goal && abs(p.z) > deep - 0.02;
            if !in_goal && abs(p.x) > 0.76 && abs(p.z) > 1.26 {
                let cx = if p.x > 0.0 { 0.76 } else { -0.76 }; let cz = if p.z > 0.0 { 1.26 } else { -1.26 };
                let d = distance(p.x, p.z, cx, cz);
                if d > 0.24 - r && d > 0.001 {
                    let nx = (p.x - cx) / d; let nz = (p.z - cz) / d;
                    p.x = cx + nx * (0.24 - r); p.z = cz + nz * (0.24 - r);
                    let along = p.vx * nx + p.vz * nz;
                    if along > 0.0 { p.vx -= nx * along * 1.88; p.vz -= nz * along * 1.88; hit = along; }
                }
            }
            if abs(p.x) > wide { let side = if p.x > 0.0 { 1.0 } else { -1.0 }; p.x = side * wide; if p.vx * side > 0.0 { hit = abs(p.vx); p.vx *= -0.92; p.squash = [-side, 0.0, this.time, min(hit / 4.0, 0.8)]; } }
            if abs(p.z) > deep {
                let end = if p.z > 0.0 { 1.0 } else { -1.0 };
                if !in_goal { p.z = end * deep; if p.vz * end > 0.0 { hit = abs(p.vz); p.vz *= -0.92; p.squash = [0.0, -end, this.time, min(hit / 4.0, 0.8)]; } }
                else {
                    // The posts, and then the way in
                    for side in [-1.0, 1.0] {
                        let d = distance(p.x, p.z, side * goal, end * 1.5);
                        if d < r && d > 0.001 && abs(p.z) < 1.5 { let nx = (p.x - side * goal) / d; let nz = (p.z - end * 1.5) / d; p.x = side * goal + nx * r; p.z = end * 1.5 + nz * r; let along = p.vx * nx + p.vz * nz; if along < 0.0 { p.vx -= nx * along * 1.6; p.vz -= nz * along * 1.6; hit = -along; } }
                    }
                    if abs(p.z) >= 1.5 { p.x = limit(p.x, -(goal - r), goal - r); }
                    if abs(p.z) > 1.56 { done.push([if end > 0.0 { 1 } else { 0 }, p]); }
                }
            }
            if hit > 0.3 && p.wall <= 0.0 { p.wall = 0.08; if !quiet { sound("wall"); } }
            // A paddle never presses a puck into a wall: the paddle gives way, and the puck slips out to the middle
            for s in 0..2 {
                let d = distance(p.x, p.z, pads[s].x, pads[s].z);
                let touch = r + 0.17;
                if d < touch - 0.004 {
                    let nx = if d > 0.001 { (pads[s].x - p.x) / d } else { 0.0 }; let nz = if d > 0.001 { (pads[s].z - p.z) / d } else { if s == 0 { 1.0 } else { -1.0 } };
                    pads[s].x = limit(p.x + nx * touch, -0.83, 0.83); pads[s].z = if s == 0 { limit(p.z + nz * touch, 0.17, 1.33) } else { limit(p.z + nz * touch, -1.33, -0.17) };
                    p.vx -= (if p.x > 0.0 { 1.0 } else { -1.0 }) * 4.0 * dt; p.vz -= (if p.z > 0.0 { 1.0 } else { -1.0 }) * 5.0 * dt;
                    if abs(p.x) > wide - 0.02 { p.z -= (if p.z > 0.0 { 1.0 } else { -1.0 }) * dt; }
                }
            }
            pucks[i] = p;
        }
        if pucks.len() == 2 {
            let a = pucks[0]; let b = pucks[1];
            let touch = (if a.giant { 0.17 } else { 0.11 }) + if b.giant { 0.17 } else { 0.11 };
            let d = distance(a.x, a.z, b.x, b.z);
            if d < touch && d > 0.001 {
                let nx = (b.x - a.x) / d; let nz = (b.z - a.z) / d; let by = (touch - d) / 2.0;
                a.x -= nx * by; a.z -= nz * by; b.x += nx * by; b.z += nz * by;
                let along = (b.vx - a.vx) * nx + (b.vz - a.vz) * nz;
                if along < 0.0 { a.vx += nx * along * 0.95; a.vz += nz * along * 0.95; b.vx -= nx * along * 0.95; b.vz -= nz * along * 0.95; if !quiet { sound("hit"); } }
                pucks[0] = a; pucks[1] = b;
            }
        }
        if done.len() > 0 { break; }
    }
    // Drops of goo that it leaves behind
    for i in 0..pucks.len() {
        let p = pucks[i];
        let last = if p.trail.len() > 0 { p.trail[p.trail.len() - 1] } else { [9.0, 9.0] };
        if distance(p.x, p.z, last[0], last[1]) > 0.1 { p.trail.push([p.x, p.z, this.time]); if p.trail.len() > 9 { p.trail.remove(0); } }
        else if p.trail.len() > 0 && this.time - p.trail[0][2] > 0.6 { p.trail.remove(0); }
        pucks[i] = p;
    }
    this.pads = pads; this.pucks = pucks;
    for one in done { if this.show || this.phase == "play" { this.scored(one[0], one[1]); } }
}

/* ---- Presses and keys ---- */

fn playing() { ["count", "play", "goal", "between"].contains(this.phase) }

fn cup_map() {
    #{ title: "The Bubble Cup", places: map_places(8, 0.16, 0.42, 0.68, 0.86), names: content("cup").map(|c| content("foes")[c[0]].who + " at " + content("tables")[c[1]].name), stars: this.stars, reached: min(this.stars.len() + 1, 8), now: min(this.stars.len() + 1, 8), each: "Match" }
}
fn over_buttons() {
    if this.mode == "two" { return [["again", "Again"], ["menu", "Menu"]]; }
    if this.mode == "cup" { return if this.winner == 0 { if this.round < 7 { [["next", "Next match"], ["menu", "Menu"]] } else { [["map", "The cup"], ["menu", "Menu"]] } } else { [["again", "Try again"], ["menu", "Menu"]] }; }
    [["again", "Again"], ["pick", "Change"]]
}

fn spots() {
    if this.talking() { return talk_spots(); }
    let all = [];
    switch this.phase {
        "menu" => {
            all.push(#{ id: "cup", x: 0.1, y: 0.62, w: 0.8, h: 0.17, label: "The Bubble Cup" });
            all.push(#{ id: "solo", x: 0.1, y: 0.82, w: 0.8, h: 0.17, label: "Play the computer" });
            all.push(#{ id: "two", x: 0.1, y: 1.02, w: 0.8, h: 0.17, label: "Two players" });
            if this.hats.len() > 1 { all.push(#{ id: "hat", x: 0.3, y: 1.25, w: 0.4, h: 0.3, label: "Change what you wear" }); }
        }
        "pick" => {
            for i in 0..8 { all.push(#{ id: "t" + i, x: 0.03 + (i % 2) * 0.475, y: 0.15 + (i / 2) * 0.215, w: 0.465, h: 0.205, label: content("tables")[i].name + ". " + content("tables")[i].says }); }
            if this.mode == "solo" { for i in 0..4 { let f = content("foes")[i]; all.push(#{ id: "f" + i, x: 0.03 + i * 0.2375, y: 1.09, w: 0.2275, h: 0.29, label: f.who + ", " + f.says }); } }
            all.push(#{ id: "play", x: 0.36, y: 1.42, w: 0.61, h: 0.14, label: "Play" });
            all.push(#{ id: "menu", x: 0.03, y: 1.42, w: 0.3, h: 0.14, label: "Back" });
        }
        "map" => all = map_spots(this.cup_map()),
        "hold" => { all.push(#{ id: "on", x: 0.14, y: 0.72, w: 0.72, h: 0.16, label: "Keep playing" }); all.push(#{ id: "menu", x: 0.14, y: 0.92, w: 0.72, h: 0.13, label: "Leave the match" }); }
        "over" => {
            if this.count > 0.0 { return []; }
            if this.mode == "two" { all.push(#{ id: "again", x: 0.08, y: 0.72, w: 0.41, h: 0.16, label: "Again" }); all.push(#{ id: "menu", x: 0.51, y: 0.72, w: 0.41, h: 0.16, label: "Menu" }); }
            else { all = card_spots(this.over_buttons()); }
        }
        _ => all.push(#{ id: "hold", x: 0.0, y: 0.76, w: 0.08, h: 0.08, label: "Stop for a moment" })
    }
    all
}

fn on_spot(id) {
    if this.talk_spot(id) { return true; }
    sound("tap");
    switch id {
        "cup" | "map" => { this.phase = "map"; }
        "solo" | "two" => { this.mode = id; this.phase = "pick"; }
        "pick" => { this.phase = "pick"; }
        "play" => this.begin_match(),
        "again" => if this.mode == "cup" { this.play_round(this.round); } else { this.begin_match(); },
        "next" => this.play_round(min(this.round + 1, 7)),
        "hold" => this.stop_for_now(),
        "on" => { this.phase = this.hold_from; },
        "hat" => { let i = this.hats.index_of(this.hat); this.hat = this.hats[(i + 1) % this.hats.len()]; }
        "menu" | "close" => if this.show { this.phase = "menu"; } else { this.attract(); }
        _ => {
            if this.phase == "map" { let n = map_choice(this.cup_map(), id); if n > 0 { this.play_round(n - 1); } }
            else if id.starts_with("t") { this.table = parse_int(id.sub_string(1)); }
            else if id.starts_with("f") { this.foe = parse_int(id.sub_string(1)); }
        }
    }
    true
}
fn stop_for_now() { if this.playing() { this.hold_from = this.phase; this.phase = "hold"; } }

// (Fingers are followed in guide_pads)
fn on_press(x, y) { this.playing() }

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if key == "p" || key == "Escape" || key == "2:p" || (key == "r" && (this.playing() || this.phase == "hold")) { if this.phase == "hold" { this.phase = this.hold_from; } else { this.stop_for_now(); } return true; }
    if this.playing() { let k = if key.starts_with("2:") { key.sub_string(2) } else { key }; return is_steering(k); }
    false
}

fn finished() { false }
fn status() { "" }

/* ---- Drawing ---- */

// Straight above for two people. Against the computer it leans back a little, so the table stands out more
fn look_at(game) { if game.mode == "two" && !game.show { camera(0, 7.6, 0, 0, 0, 0, 17.2); camera_up(0, 0, -1); } else { camera(0, 7.5, 1.9, 0, 0, 0.03, 17.6); } }

fn bl(x, y, z, w, h, d, round, color) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, round: round, color: color }); }
fn disc(x, y, z, w, h, round, color) { solid_can(#{ x: x, y: y, z: z, w: w, h: h, round: round, color: color }); }

fn make_table(n) {
    let t = content("tables")[n];
    if model("table" + n) {
        solid_block(#{ x: 0, y: -1.1, z: 0, w: 12, h: 1, d: 12, color: t.ground, look: t.look });
        // The table's body, its floor, and what's painted on it
        let under = mix(t.rail, "#1b2350", 0.35);
        bl(0, -0.2, 0, 2.24, 0.36, 2.52, 0.0, under); bl(0, -0.2, 0, 1.52, 0.36, 3.24, 0.0, under);
        bl(0, -0.05, 0, 2.02, 0.1, 2.52, 0.0, t.floor); bl(0, -0.05, 0, 1.52, 0.1, 3.02, 0.0, t.floor);
        for side in [-1.0, 1.0] {
            for end in [-1.0, 1.0] { disc(side * 0.76, -0.2, end * 1.26, 0.72, 0.36, 0.0, under); disc(side * 0.76, -0.05, end * 1.26, 0.5, 0.1, 0.0, t.floor); }
            for k in 0..13 { let a = (k + 0.5) / 13.0 * 3.1416; solid_block(#{ x: cos(a) * 0.62, y: 0.002, z: side * (1.5 - sin(a) * 0.62), w: 0.022, h: 0.006, d: 0.153, turn: side * a * 57.3, color: t.line }); }
        }
        for k in 0..3 { for side in [-1.0, 1.0] { bl(0, -0.05, side * (0.2 + k * 0.4), 2.02, 0.1015, 0.2, 0.0, mix(t.floor, t.floor2, 0.6)); } }
        disc(0, -0.05, 0, 0.74, 0.106, 0.0, t.line); disc(0, -0.05, 0, 0.7, 0.11, 0.0, t.floor2);
        for side in [-1.0, 1.0] { bl(side * 0.685, 0.002, 0, 0.63, 0.006, 0.022, 0.0, t.line); }
        disc(0, -0.05, 0, 0.07, 0.114, 0.0, t.line);
        // Rails, with round corners
        for side in [-1.0, 1.0] {
            bl(side * 1.06, 0.04, 0, 0.12, 0.2, 2.54, 0.05, t.rail);
            bl(side * 1.06, 0.142, 0, 0.03, 0.01, 2.4, 0.0, mix(t.rail, "#ffffff", 0.55));
            for end in [-1.0, 1.0] {
                for k in 0..10 { let a = (k + 0.5) / 10.0 * 1.5708; solid_block(#{ x: side * (0.76 + cos(a) * 0.3), y: 0.04, z: end * (1.26 + sin(a) * 0.3), w: 0.12, h: 0.2, d: 0.07, round: 0.02, turn: -side * end * a * 57.3, color: t.rail }); }
            }
        }
        scenery(n, t);
        end_model();
    }
}

// What stands around each table, the same from both ends
fn scenery(n, t) {
    for i in 0..26 {
        let side = if i % 2 == 0 { 1.0 } else { -1.0 };
        let x = side * (-1.7 + luck(i + n * 40) * 3.4); let z = side * (1.95 + luck(i * 3 + n * 17) * 1.5);
        if i >= 16 { x = side * (1.4 + luck(i * 5 + n) * 1.2); z = side * (-1.6 + (i - 16) / 10.0 * 3.4); }
        let s = 0.5 + luck(i * 7 + n) * 0.7;
        switch n {
            0 | 1 => if n == 1 && i % 3 == 0 { disc(x, -0.45, z, 0.1 * s, 0.4, 0.03, "#fff1dc"); solid_ball(#{ x: x, y: -0.25, z: z, w: 0.36 * s, h: 0.22 * s, d: 0.36 * s, color: t.rail }); } else if i % 4 == 1 { solid_ball(#{ x: x, y: -0.45, z: z, size: 0.11, color: ["#ffffff", "#ffd23e", "#ff8fd0"][i % 3] }); } else { solid_ball(#{ x: x, y: -0.6, z: z, w: 0.6 * s, h: 0.5 * s, d: 0.55 * s, color: "leaves0", look: "grass" }); },
            2 => { solid_can(#{ x: x, y: -0.3, z: z, w: 0.3 * s, h: 0.6 * s, top: 0.2, color: "#9ad4ff", sides: 6, turn: i * 40, roll: side * 14 }); }
            3 => { solid_can(#{ x: x, y: -0.5, z: z, w: 0.4 * s, h: 0.24, color: if i % 2 == 0 { "#f2a51f" } else { "#ffc94d" }, sides: 6, round: 0.03 }); }
            4 | 5 => if i % 3 == 0 { solid_ball(#{ x: x, y: -0.62, z: z, w: 0.6 * s, h: 0.4, d: 0.5 * s, color: "#8fa3b8", look: "rock" }); } else if n == 4 && i % 3 == 1 { solid_ball(#{ x: x, y: -0.55, z: z, size: 0.22, color: if i % 2 == 0 { "#ff5a4f" } else { "#ffffff" } }); } else { disc(x, -0.6, z, 0.34 * s, 0.04, 0.0, "#5cc27a"); },
            6 => { solid_ball(#{ x: x, y: -0.6, z: z, w: 0.6 * s, h: 0.5 * s, d: 0.5 * s, color: "#d79a68", look: "rock" }); }
            _ => { solid_can(#{ x: x, y: -0.35, z: z, w: 0.22 * s, h: 0.7 * s, top: 0.1, color: if i % 2 == 0 { "#a77bff" } else { "#ff7fd0" }, look: "glow", sides: 6, roll: side * 18 }); }
        }
    }
}

fn draw_table() {
    let t = this.the_table();
    make_table(this.table);
    let two = this.mode == "two";
    solid_model("table" + this.table, #{});
    // The ends, open as wide as the goals are now
    let goal = glide("goal", this.goal_half());
    for s in 0..2 {
        let end = if s == 0 { 1.0 } else { -1.0 };
        let color = this.side_color(s);
        bl(0, -0.03, end * 1.62, goal * 2.0 + 0.02, 0.12, 0.24, 0.0, mix(color, "#141030", 0.72));
        bl(0, 0.0, end * 1.76, goal * 2.0 + 0.16, 0.16, 0.07, 0.03, color);
        for side in [-1.0, 1.0] {
            let w = 0.8 - goal;
            if w > 0.04 { bl(side * (goal + w / 2.0), 0.04, end * 1.56, w, 0.2, 0.12, 0.05, t.rail); }
            bl(side * (goal + 0.03), 0.0, end * 1.66, 0.07, 0.16, 0.2, 0.03, color);
            solid_can(#{ x: side * (goal + 0.03), y: 0.1, z: end * 1.55, w: 0.13, h: 0.26, round: 0.05, color: color });
            solid_ball(#{ x: side * (goal + 0.03), y: 0.25, z: end * 1.55, size: 0.1, color: "#ffffff", look: "glow" });
        }
    }
    switch this.table {
        1 => for b in this.bumpers() {
            let hit = if this.bumped != () && this.bumped[0] == b[0] && this.time - this.bumped[2] < 0.25 { 1.0 - (this.time - this.bumped[2]) * 4.0 } else { 0.0 };
            disc(b[0], 0.05, b[1], 0.15, 0.12, 0.02, "#fff1dc");
            solid_ball(#{ x: b[0], y: 0.13, z: b[1], w: 0.24 + hit * 0.07, h: 0.2 - hit * 0.05, d: 0.24 + hit * 0.07, color: "#e2508f" });
            for k in 0..4 { let a = k * 1.5708 + 0.5; solid_ball(#{ x: b[0] + sin(a) * 0.07, y: 0.195, z: b[1] + cos(a) * 0.07, w: 0.05, h: 0.03, d: 0.05, color: "#ffffff" }); }
        },
        4 => { let w = this.wind(); if abs(w) > 0.15 { for i in 0..9 { let far = (this.time * w * 0.9 + luck(i) * 2.0 + 200.0) % 2.0 - 1.0; bl(far, 0.006, -1.25 + i * 0.31, 0.1 + abs(w) * 0.16, 0.004, 0.018, 0.0, fade("#ffffff", 0.75)); } } }
        5 => for k in 0..3 { for i in 0..8 {
            let r = 0.6 - i * 0.066; let a = this.time * 1.5 + k * 2.0944 + i * 0.34; let r2 = r - 0.066; let a2 = a + 0.34;
            let x = cos(a) * r; let z = sin(a) * r; let x2 = cos(a2) * r2; let z2 = sin(a2) * r2;
            solid_block(#{ x: (x + x2) / 2.0, y: 0.007, z: (z + z2) / 2.0, w: 0.05 - i * 0.004, h: 0.008, d: distance(x, z, x2, z2) + 0.02, turn: atan(x2 - x, z2 - z) * 57.3, color: fade("#ffffff", 0.35 + i * 0.07) });
        } },
        6 => { let x = this.gate_x(); bl(0, 0.004, 0, 1.16, 0.008, 0.03, 0.0, t.line); bl(x, 0.08, 0, 0.44, 0.18, 0.12, 0.05, t.rail); bl(x, 0.172, 0, 0.3, 0.01, 0.03, 0.0, "#ffd9c8"); for side in [-1.0, 1.0] { solid_ball(#{ x: x + side * 0.19, y: 0.17, z: 0, size: 0.07, color: "#ffd23e", look: "glow" }); } }
        7 => for side in [-1.0, 1.0] { disc(side * 0.62, 0.005, 0, 0.3, 0.01, 0.0, "#ff9af0"); disc(side * 0.62, 0.008, 0, 0.24, 0.012, 0.0, "#241440"); for k in 0..5 { let a = this.time * 2.4 * side + k * 1.2566; solid_ball(#{ x: side * 0.62 + cos(a) * 0.08, y: 0.02, z: sin(a) * 0.08, size: 0.025, color: "#ffd8fa", look: "glow" }); } },
        _ => {}
    }
    for at in this.sticky_places() {
        let color = if at[3] > 2.5 { "sticky" } else { "honey" };
        let grown = if at[3] > 2.5 { min((10.0 - this.power.left) * 4.0, 1.0) * min(this.power.left * 3.0, 1.0) } else { 1.0 };
        solid_ball(#{ x: at[0], y: 0.0, z: at[1], w: at[2] * 2.0 * grown, h: 0.05, d: at[2] * 2.0 * grown, color: fade(color, 0.8), look: "jelly" });
        for k in 0..6 { let a = k * 1.047 + at[0] * 3.0; let s = at[2] * [1.1, 0.7, 0.95, 0.6, 1.0, 0.75][k] * grown; solid_ball(#{ x: at[0] + sin(a) * at[2] * 0.68 * grown, y: 0.0, z: at[1] + cos(a) * at[2] * 0.68 * grown, w: s, h: 0.048, d: s, color: fade(color, 0.8), look: "jelly" }); }
    }
}

// Those who watch: a few behind each goal, and benches along both sides, which a wide page has room for
fn draw_crowd() {
    let joy = this.pads[0].joy; let two = this.mode == "two";
    let glad = if joy > 0.0 || two && joy < 0.0 { 1.0 } else { 0.0 }; let sad = joy < 0.0 && !two;
    let t = this.the_table(); let color = mix(t.rail, "#ffffff", 0.5);
    let places = [];
    // (Behind the near goal only their backs would show, unless somebody sits at the other end too)
    for end in if two { [-1, 1] } else { [-1] } { for side in [-1, 1] { for p in [[0.68, 2.06], [0.9, 1.99], [1.1, 1.88]] { places.push([side * p[0], -0.55, end * p[1], if end > 0 { 180.0 } else { 0.0 }]); } } }
    draw_fans(places, #{ size: 0.24, flags: false, glad: glad, sad: sad, key: 3 });
    for s in [-1, 1] { draw_stand(#{ x: s * 1.62, y: -0.6, z: 0.0, turn: -s * 90, seats: 8, rows: 2, size: 0.32, color: color, glad: glad, sad: sad, key: s + 5 }); }
}

fn side_color(s) { if s == 0 { "blue" } else if this.show || this.mode == "two" { "red" } else { content("foes")[if this.pads[1].level < 0 { this.foe } else { this.pads[1].level }].color } }
fn side_name_of(s) { if this.mode == "two" { if s == 0 { "Blue" } else { "Red" } } else if s == 0 { if demo() { "Blue" } else { "You" } } else { content("foes")[this.foe].who } }
fn side_wears(s) { if s == 0 { if this.hat == "" { [] } else { [this.hat] } } else if this.show || this.mode == "two" { ["bow"] } else { content("foes")[if this.pads[1].level < 0 { this.foe } else { this.pads[1].level }].wears } }
fn side_eyes(s) { if s == 0 { "round" } else if this.show || this.mode == "two" { "slits" } else { content("foes")[if this.pads[1].level < 0 { this.foe } else { this.pads[1].level }].eyes } }

fn draw_pads() {
    for s in 0..2 {
        let p = this.pads[s];
        let color = this.side_color(s);
        let mood = if p.joy > 0.0 { "joy" } else if p.joy < 0.0 { "sad" } else if p.hit > 0.4 { "angry" } else { "happy" };
        disc(p.x, 0.04, p.z, 0.34, 0.08, 0.03, color);
        disc(p.x, 0.07, p.z, 0.3, 0.05, 0.02, mix(color, "#ffffff", 0.7));
        disc(p.x, 0.08, p.z, 0.25, 0.05, 0.02, mix(color, "#1b2350", 0.35));
        let away = s == 1 && this.turned();
        solid_goo(#{ name: "pad" + s, x: p.x, y: 0.08, z: p.z + if away { -0.03 } else { 0.03 }, size: 0.22 + p.hit * 0.03, color: color, mood: mood, eyes: this.side_eyes(s), wears: this.side_wears(s), turn: if away { 180 } else { 0 }, tilt: if this.mode == "two" && !this.show { -68 } else { -52 }, loose: 0.35, clear: 0.35 });
    }
    for p in this.pucks {
        let color = if p.name == "a" { "puck" } else { "puck2" };
        let r = if p.giant { 0.17 } else { 0.11 };
        r = glide("puck size " + p.name, r);
        for i in 0..p.trail.len() {
            let age = (this.time - p.trail[i][2]) / 0.6;
            if age < 1.0 { let w = r * 1.5 * (1.0 - age) * (0.5 + 0.5 * (i + 1) / p.trail.len()); solid_ball(#{ x: p.trail[i][0], y: 0.0, z: p.trail[i][1], w: w, h: 0.03, d: w, color: fade(color, 0.75), look: "jelly" }); }
        }
        // It stretches the way it goes, and flattens against what it hits
        let fast = distance(0, 0, p.vx, p.vz);
        let long = 1.0 + min(fast * 0.055, 0.2); let turn = atan(p.vx, p.vz) * 57.3;
        if p.squash != () && this.time - p.squash[2] < 0.16 { long = 1.0 - 0.42 * p.squash[3] * (1.0 - (this.time - p.squash[2]) / 0.16); turn = atan(p.squash[0], p.squash[1]) * 57.3; }
        solid_ball(#{ x: p.x, y: 0.06, z: p.z, w: r * 2.0 / sqrt(long), h: 0.15, d: r * 2.0 * long, turn: turn, color: color, look: "jelly" });
        solid_ball(#{ x: p.x, y: 0.03, z: p.z, w: r * 2.1 / sqrt(long), h: 0.07, d: r * 2.1 * long, turn: turn, color: mix(color, "#c06a10", 0.35) });
        let at = on_screen(p.x, 0.13, p.z);
        if at != () {
            // (Its face turns to whoever has it)
            let face = if this.turned() { glide("face " + p.name, if p.z < 0.0 { 180.0 } else { 0.0 }) } else { 0.0 };
            let size = r * 0.84;
            goo(#{ name: "face " + p.name, x: at.x - size / 2.0, y: at.y - size / 2.0, size: size, color: color, body: false, loose: 0, turn: face, mood: if fast > 2.6 { "surprised" } else if fast < 0.3 { "sleepy" } else { "joy" } });
        }
    }
}

/* ---- Words, each facing whoever they're for ---- */

// A place in a strip 0.1 high in front of a player, turned with it for the far one
fn strip(s, x, y) { let high = view_height(); if s == 0 { [x, high - 0.105 + y] } else if this.turned() { [1.0 - x, 0.105 - y] } else { [x, 0.005 + y] } }
fn say_to(s, words, x, y, size, color) { let at = this.strip(s, x, y); text(words, at[0], at[1], size, color, if s == 1 && this.turned() { 180 } else { 0 }); }
fn box_to(s, x, y, w, h, round, color) { let at = this.strip(s, x + w / 2.0, y + h / 2.0); rect(at[0] - w / 2.0, at[1] - h / 2.0, w, h, round, color); }
fn sign_to(s, name, x, y, size, color) { let at = this.strip(s, x, y); sign(name, at[0] - size / 2.0, at[1] - size / 2.0, size, size, color, if s == 1 && this.turned() { 180 } else { 0 }); }

fn draw_score() {
    for s in 0..2 {
        let color = this.side_color(s);
        this.box_to(s, 0.02, 0.008, 0.6, 0.086, 0.043, "shade");
        this.box_to(s, 0.028, 0.015, 0.13, 0.072, 0.036, color);
        this.say_to(s, "" + this.score[s], 0.093, 0.053, 0.066, "light");
        let name = this.side_name_of(s);
        this.say_to(s, name, 0.3, 0.053, fits(name, 0.24, 0.05), "light");
        for i in 0..2 { this.sign_to(s, "star", 0.47 + i * 0.075, 0.05, 0.062, if i < this.games[s] { "star" } else { "#ffffff38" }); }
        if this.power != () {
            let what = content("surprises")[this.power.kind];
            this.box_to(s, 0.64, 0.008, 0.34, 0.086, 0.043, "shade");
            this.say_to(s, what[0], 0.81, 0.04, fits(what[0], 0.31, 0.04), "star");
            let w = 0.28 * this.power.left / 10.0;
            if w > 0.02 { this.box_to(s, 0.67, 0.068, w, 0.013, 0.006, "star"); }
        } else if this.clock > setting("slow_after") {
            this.box_to(s, 0.64, 0.008, 0.34, 0.086, 0.043, "shade");
            this.say_to(s, "Goals are growing!", 0.81, 0.053, 0.034, "star");
        }
    }
}

// Large words in the middle of each player's half, or once for one player
fn call_out(far_words, near_words, small, color) {
    let high = view_height();
    let sides = if this.mode == "two" { [0, 1] } else { [0] };
    for s in sides {
        let words = if s == 0 { near_words } else { far_words };
        let y = if this.mode != "two" { high / 2.0 - 0.0 } else if s == 0 { high * 0.7 } else { high * 0.3 };
        let turn = if s == 1 && this.turned() { 180 } else { 0 };
        let size = fits(words, 0.84, 0.15);
        let w = min(words.len() * size * 0.56 + 0.12, 0.96); let h = if small == "" { 0.2 } else { 0.27 };
        rect(0.5 - w / 2.0, y - h / 2.0, w, h, 0.06, "shade");
        let up = if turn == 180 { -1.0 } else { 1.0 };
        text(words, 0.5, y - if small == "" { 0.0 } else { 0.035 * up }, size, color, turn);
        if small != "" { text(small, 0.5, y + 0.075 * up, fits(small, w - 0.06, 0.05), "light", turn); }
    }
}

fn face_of(s, x, y, size, mood) { goo(#{ name: "face of" + s + x, x: x, y: y, size: size, color: this.side_color(s), mood: mood, eyes: this.side_eyes(s) }); }

fn draw() {
    look_at(this);
    this.draw_table();
    this.draw_crowd();
    this.draw_pads();
    let high = view_height();
    switch this.phase {
        "menu" => this.draw_menu(),
        "pick" => this.draw_pick(),
        "map" => { rect(-1.6, -0.6, 4.2, high + 1.2, 0.0, "#1b2350d8"); let map = this.cup_map(); draw_map_of(map); for i in 0..8 { let who = content("foes")[content("cup")[i][0]].who; text(who, map.places[i][0], map.places[i][1] + 0.118, 0.034, "light"); } }
        _ => {
            this.draw_score();
            if this.phase == "count" {
                let n = "" + this.count.ceiling().to_int();
                let says = if this.count > 2.0 && this.clock == 0.0 && this.games == [0, 0] { this.the_table().says } else { "" };
                if !this.talking() { this.call_out(n, n, says, "star"); }
            } else if this.phase == "goal" {
                if this.mode == "two" { this.call_out(if this.last == 1 { "Goal!" } else { "Your serve" }, if this.last == 0 { "Goal!" } else { "Your serve" }, "", "star"); }
                else { let words = if this.last == 0 { "Goal!" } else { this.side_name_of(1) + " scores" }; this.call_out(words, words, if this.last == 0 || demo() { "" } else { "Your serve" }, "star"); }
            } else if this.phase == "between" {
                let near = if this.last == 0 { if demo() { "Blue wins this one" } else { "You win this one!" } } else if this.mode == "two" { "So close!" } else { this.side_name_of(1) + " wins this one" };
                let far = if this.last == 1 { "You win this one!" } else { "So close!" };
                this.call_out(far, near, if this.games[0] == this.games[1] { "One game each. The next one decides" } else { "One more wins the match" }, "star");
            }
            if this.phase == "hold" { this.draw_hold(); }
            else if this.phase == "over" { this.draw_over(); }
            else { let b = 0.8; plain_oval(0.004, b - 0.03, 0.06, 0.06, "shade"); for k in 0..2 { plain_rect(0.022 + k * 0.014, b - 0.013, 0.009, 0.026, "light"); } }
        }
    }
    this.draw_talk();
}

fn draw_menu() {
    let high = view_height();
    // (Only the part behind the words is dark, so the rink and its crowd stay bright)
    glow(-0.1, 0.02, 1.2, high - 0.1, 0.35, "#1b2350b0");
    text("Goo Hockey", 0.504, 0.21, 0.145, "#1b2350b0"); text("Goo Hockey", 0.5, 0.2, 0.145, "light");
    goo(#{ name: "menu you", x: 0.12, y: 0.31, size: 0.24, color: "blue", mood: "joy", look_x: 0.6 });
    goo(#{ name: "menu puck", x: 0.43, y: 0.4, size: 0.14, color: "puck", mood: "surprised", foot: 0 });
    goo(#{ name: "menu foe", x: 0.64, y: 0.31, size: 0.24, color: "red", mood: "happy", eyes: "slits", look_x: -0.6 });
    for b in this.spots() {
        if b.id == "hat" { rect(b.x, b.y, b.w, b.h, 0.05, "shade"); goo(#{ name: "hat you", x: 0.41, y: b.y + 0.07, size: 0.18, color: "blue", mood: "happy" }); text(hat_words(this.hat), 0.5, b.y + 0.265, fits(hat_words(this.hat), 0.36, 0.036), "light"); continue; }
        let main = b.id == "cup";
        rect(b.x, b.y, b.w, b.h, 0.06, if main { "button" } else { "shade" });
        sign(#{ cup: "crown", solo: "star", two: "heart" }[b.id], b.x + 0.04, b.y + 0.035, 0.1, 0.1, if b.id == "two" { "red" } else { "star" });
        text_left(#{ cup: "The Bubble Cup", solo: "Play the computer", two: "Two players" }[b.id], b.x + 0.18, b.y + 0.065, 0.062, "light");
        text_left(#{ cup: if this.stars.len() == 0 { "Eight matches and a story" } else { "" + this.stars.len() + " of 8 won" }, solo: "Any table, four goos", two: "One at each end" }[b.id], b.x + 0.18, b.y + 0.12, 0.038, "#ffffffc0");
    }
}
fn hat_words(hat) { if hat == "" { "Wearing nothing" } else { "Wearing: " + switch hat { "bear_ears" => "bear ears", "wizard_hat" => "wizard hat", _ => hat } } }

fn draw_pick() {
    let high = view_height();
    rect(-1.6, -0.6, 4.2, high + 1.2, 0.0, "#1b2350e6");
    text("Choose a table", 0.5, 0.08, 0.07, "light");
    for b in this.spots() {
        if b.id.starts_with("t") && b.id.len() == 2 {
            let i = parse_int(b.id.sub_string(1)); let t = content("tables")[i];
            let on = i == this.table;
            rect(b.x, b.y, b.w, b.h, 0.035, if on { "star" } else { "tile" });
            rect(b.x + 0.01, b.y + 0.01, b.w - 0.02, b.h - 0.02, 0.028, if on { "#33407e" } else { "#2a3468" });
            // The table, small
            rect(b.x + 0.025, b.y + 0.025, 0.11, 0.155, 0.02, t.rail); rect(b.x + 0.035, b.y + 0.035, 0.09, 0.135, 0.014, t.floor);
            plain_rect(b.x + 0.035, b.y + 0.101, 0.09, 0.004, t.line);
            sign(t.sign, b.x + 0.052, b.y + 0.075, 0.056, 0.056, t.rail);
            text_box(t.name, b.x + 0.145, b.y + 0.03, 0.31, 0.06, 0.044, "light");
            text_box(t.says, b.x + 0.145, b.y + 0.095, 0.31, 0.085, 0.035, "#ffffffb8");
        } else if b.id.starts_with("f") {
            let i = parse_int(b.id.sub_string(1)); let f = content("foes")[i];
            let on = i == this.foe;
            rect(b.x, b.y, b.w, b.h, 0.035, if on { "star" } else { "tile" });
            rect(b.x + 0.01, b.y + 0.01, b.w - 0.02, b.h - 0.02, 0.028, if on { "#33407e" } else { "#2a3468" });
            goo(#{ name: "foe" + i, x: b.x + 0.04, y: b.y + 0.035, size: 0.147, color: f.color, eyes: f.eyes, mood: if on { "joy" } else { "happy" } });
            text(f.who, b.x + b.w / 2.0, b.y + 0.215, fits(f.who, 0.2, 0.042), "light");
            text(f.says, b.x + b.w / 2.0, b.y + 0.257, 0.034, "#ffffffb8");
        } else if b.id == "play" { draw_button(b, "Play"); } else { draw_button(b, "Back", "off", true); }
    }
    if this.mode == "two" {
        rect(0.03, 1.09, 0.94, 0.29, 0.035, "#2a3468");
        goo(#{ name: "two a", x: 0.07, y: 1.13, size: 0.17, color: "blue", mood: "happy" }); goo(#{ name: "two b", x: 0.76, y: 1.13, size: 0.17, color: "red", eyes: "slits", mood: "happy" });
        text_box("Put the phone between you. Each plays on their own half, with one finger.", 0.26, 1.11, 0.48, 0.25, 0.042, "light");
    }
}

fn draw_hold() {
    rect(-1.6, -0.6, 4.2, view_height() + 1.2, 0.0, "#1b235090");
    text("Taking a break", 0.5, 0.6, 0.085, "light");
    for b in this.spots() { draw_button(b, if b.id == "on" { "Keep playing" } else { "Leave" }, if b.id == "on" { "button" } else { "off" }, true); }
}

fn draw_over() {
    if this.count > 0.0 || this.talking() { return; }
    let high = view_height();
    let games = max(this.games[0], this.games[1]) + " to " + min(this.games[0], this.games[1]);
    if this.mode == "two" {
        for s in 0..2 {
            let won = this.winner == s; let flip = s == 1 && this.turned();
            let y = if s == 0 { 1.2 } else { high - 1.2 };
            rect(0.08, y - 0.25, 0.84, 0.5, 0.07, "shade");
            let up = if flip { -1.0 } else { 1.0 };
            goo(#{ name: "over" + s, x: 0.39, y: y - 0.03 * up - 0.11 - if flip { 0.0 } else { 0.05 }, size: 0.22, color: this.side_color(s), mood: if won { "joy" } else { "happy" }, eyes: this.side_eyes(s), turn: if flip { 180 } else { 0 } });
            text(if won { "You win!" } else { "Good game!" }, 0.5, y + 0.12 * up, 0.095, if won { "star" } else { "light" }, if flip { 180 } else { 0 });
            text(games, 0.5, y + 0.2 * up, 0.045, "light", if flip { 180 } else { 0 });
        }
        for b in this.spots() {
            rect(b.x, b.y, b.w, b.h, 0.05, if b.id == "again" { "button" } else { "off" });
            let words = if b.id == "again" { "Again" } else { "Menu" };
            text(words, b.x + b.w / 2.0, b.y + if this.turned() { 0.115 } else { 0.08 }, 0.055, "light");
            if this.turned() { text(words, b.x + b.w / 2.0, b.y + 0.045, 0.055, "light", 180); }
        }
        return;
    }
    let won = this.winner == 0;
    let foe = this.side_name_of(1);
    let says = if demo() { this.side_name_of(if won { 0 } else { 1 }) + " wins the match, " + games + "." } else if won { if this.mode == "cup" && this.round == 7 { "The Bubble Cup is yours!" } else { "You beat " + foe + ", " + games + "." } } else { foe + " wins, " + games + ". Try once more!" };
    let card = #{ title: if demo() { this.side_name_of(if won { 0 } else { 1 }) + " wins!" } else if won { "You win!" } else { "So close!" }, good: won || demo(), says: says, goo: if won { "blue" } else { this.side_color(1) }, mood: "joy" };
    if this.won_round >= 0 { card.stars = this.won_round; }
    draw_card(card, this.over_buttons());
}
