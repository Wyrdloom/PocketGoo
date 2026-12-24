// Goo Bridge. The race goes toward smaller z. Island `i` starts at `starts[i]` and is 9 long, and after it comes water with
// three bridges, `gaps[i]` planks long each. `bridges[i][lane][k]` is who laid plank `k`, or -1. `racers` are the player (0) and
// two others: #{ x, z, planks, isle, safe, ... }. `slots[i]` has the places where planks lie, and `back`, when they return.

fn start(puzzle) {
    let game = #{ race: 1, stars: 0 };
    game.build();
    game
}

fn long() { 9.0 }
fn step() { 0.62 }
fn lanes() { [-2.7, 0.0, 2.7] }
fn pace(who) { if who == 0 { 3.7 } else { min(2.35 + this.race * 0.12 + who * 0.1, 3.6) } }

fn build() {
    this.phase = "ready"; this.time = 0.0; this.wait = 0.0; this.count = 2.4; this.stick = (); this.pull = [0.0, 0.0]; this.place = 0;
    let isles = 2 + min(this.race / 2, 2);
    this.starts = []; this.gaps = []; this.bridges = []; this.slots = [];
    let z = 0.0;
    for i in 0..isles {
        this.starts.push(z);
        let gap = 9 + i * 2 + min(this.race, 6) / 2;
        this.gaps.push(gap);
        let over = [];
        for l in 0..3 { let row = []; for k in 0..gap { row.push(-1); } over.push(row); }
        this.bridges.push(over);
        // Eight planks for each racer, on 24 of the places
        let who = [];
        for k in 0..24 { who.push(k % 3); }
        who = shuffled(who);
        let there = [];
        for k in 0..24 { there.push(#{ x: -3.5 + (k % 6) * 1.4, z: z - 2.0 - (k / 6) * 1.65, who: who[k], back: 0.0 }); }
        this.slots.push(there);
        z -= long() + gap * step();
    }
    this.end = z;
    this.racers = [];
    for i in 0..3 { this.racers.push(#{ x: [0.0, -2.7, 2.7][i], z: -0.7, planks: 0, isle: 0, safe: 0.0, way: 0.0, want: 4 + random(3), lane: [1, 0, 2][i], to: (), going: false, stuck: 0.0, home: 0 }); }
}

/* ---- Steering ---- */

fn on_press(x, y) { if this.phase == "won" || this.phase == "lost" { return false; } this.stick = [x, y]; this.pull = [0.0, 0.0]; true }

fn on_move(x, y) {
    if this.stick == () { return true; }
    let dx = x - this.stick[0];
    let dy = y - this.stick[1];
    let far = distance(0, 0, dx, dy);
    if far > 0.13 { this.stick = [x - dx / far * 0.13, y - dy / far * 0.13]; dx = dx / far * 0.13; dy = dy / far * 0.13; }
    this.pull = if far < 0.012 { [0.0, 0.0] } else { [dx / 0.1, dy / 0.1] };
    true
}

fn on_release(x, y) { this.stick = (); this.pull = [0.0, 0.0]; true }

fn spots() { if (this.phase == "won" || this.phase == "lost") && this.wait <= 0.0 { [#{ id: "on", x: 0.2, y: 0.88, w: 0.6, h: 0.13, label: if this.phase == "won" { "Race " + (this.race + 1) } else { "Race again" } }] } else { [] } }

fn on_spot(id) { sound("tap"); if this.phase == "won" { this.race += 1; } this.build(); true }

/* ---- Each moment ---- */

fn on_frame(seconds) {
    this.wait = max(this.wait - seconds, 0.0);
    this.time += seconds;
    seconds = min(seconds, 0.05);
    if this.phase == "ready" { this.count -= seconds; if this.count <= 0.0 { this.phase = "race"; sound("far"); } return true; }
    if this.phase != "race" { return true; }
    let dx = this.pull[0];
    let dz = this.pull[1];
    if held("ArrowLeft") || held("a") { dx -= 1.0; }
    if held("ArrowRight") || held("d") { dx += 1.0; }
    if held("ArrowUp") || held("w") { dz -= 1.0; }
    if held("ArrowDown") || held("s") { dz += 1.0; }
    this.walk(0, dx, dz, seconds);
    for i in 1..3 { if this.phase == "race" { let to = this.think(i, seconds); this.walk(i, to[0], to[1], seconds); } }
    this.bumps();
    true
}

// Which bridge an x is on, or -1 between them
fn lane_at(x) { for l in 0..3 { if abs(x - lanes()[l]) < 0.62 { return l; } } -1 }

fn walk(i, dx, dz, seconds) {
    let me = this.racers[i];
    this.racers[i].safe = max(me.safe - seconds, 0.0);
    let far = distance(0, 0, dx, dz);
    if far < 0.15 { return; }
    if far > 1.0 { dx /= far; dz /= far; }
    this.racers[i].way = atan(dx, dz).to_degrees();
    let by = this.pace(i) * seconds * (if me.safe > 1.4 { 0.35 } else { 1.0 });
    let x = me.x + dx * by;
    let z = me.z + dz * by;
    let isle = me.isle;
    let edge = this.starts[isle] - long();
    if me.z >= edge && z < edge {
        // From the island onto a bridge
        let lane = lane_at(x);
        if lane < 0 { z = edge; } else { this.racers[i].lane = lane; }
    }
    if z < edge {
        let lane = this.racers[i].lane;
        x = limit(x, lanes()[lane] - 0.32, lanes()[lane] + 0.32);
        let k = ((edge - z) / step()).floor().to_int();
        let gap = this.gaps[isle];
        if k >= gap {
            // Across
            if isle + 1 >= this.gaps.len() { this.racers[i].z = z; this.arrive(i); return; }
            this.racers[i].isle += 1;
            if i == 0 { sound("far"); this.say(i, "Island " + (isle + 2), "light"); }
        } else if this.bridges[isle][lane][k] != i {
            if me.planks > 0 { this.racers[i].planks -= 1; this.bridges[isle][lane][k] = i; if i == 0 { sound("lay"); } }
            else { z = max(z, edge - k * step() + 0.02); z = max(z, me.z - by); if z < edge - k * step() { z = me.z; } this.racers[i].stuck += seconds; }
        }
    } else {
        x = limit(x, -4.1, 4.1);
        let back = this.starts[isle] - 0.3;
        // (There's no going back to an island already left)
        z = min(z, back);
        for s in 0..24 {
            let slot = this.slots[isle][s];
            if slot.who != i || slot.back > this.time || abs(slot.x - x) > 0.62 || abs(slot.z - z) > 0.62 { continue; }
            this.slots[isle][s].back = this.time + 5.0;
            this.racers[i].planks += 1;
            if i == 0 { sound("pick"); }
        }
    }
    this.racers[i].x = x; this.racers[i].z = z;
}

fn say(i, words, color) { let me = this.racers[i]; this.look(); let at = on_screen(me.x, 1.4, me.z); if at != () { rise(words, limit(at.x, 0.2, 0.8), at.y, 0.065, color); } }

fn bumps() {
    for a in 0..3 {
        for b in 0..3 {
            let p = this.racers[a];
            let q = this.racers[b];
            if a == b || p.safe > 0.0 || q.safe > 0.0 || q.planks == 0 || p.planks <= q.planks || distance(p.x, p.z, q.x, q.z) > 0.75 { continue; }
            this.racers[b].planks = 0;
            this.racers[b].safe = 2.6;
            this.racers[b].to = ();
            this.racers[b].going = false;
            this.look();
            let at = on_screen(q.x, 0.8, q.z);
            if at != () { burst(at.x, at.y, "p" + b, 18); }
            if a == 0 || b == 0 { sound("bump"); if b == 0 { shake(0.5); this.say(0, "Dropped them!", "light"); } }
        }
    }
}

// What another racer does: gather some planks, lay them, and come back for more
fn think(i, seconds) {
    let me = this.racers[i];
    let isle = me.isle;
    let edge = this.starts[isle] - long();
    if me.home != isle { this.racers[i].home = isle; this.racers[i].going = false; this.racers[i].want = 4 + random(5); this.racers[i].to = (); }
    if !me.going && me.planks >= me.want {
        // The bridge it has most of already, and then any that's free
        let best = -1000;
        for l in 0..3 { let n = random(3); for who in this.bridges[isle][l] { if who == i { n += 4; } else if who >= 0 { n -= 2; } } if n > best { best = n; this.racers[i].lane = l; } }
        this.racers[i].going = true;
    }
    if me.going {
        if me.planks == 0 && me.stuck > 0.15 { this.racers[i].going = false; this.racers[i].stuck = 0.0; this.racers[i].want = 4 + random(5) + min(this.race / 3, 3); this.racers[i].to = (); return [0.0, 1.0]; }
        let x = lanes()[this.racers[i].lane];
        if me.z > edge + 0.3 && abs(me.x - x) > 0.3 { return [x - me.x, max((edge + 0.5 - me.z), -abs(x - me.x) * 1.2)]; }
        return [(x - me.x) * 2.0, -1.0];
    }
    if me.z < edge { return [0.0, 1.0]; }
    if me.to == () || this.slots[isle][me.to].back > this.time {
        let best = 1000.0;
        this.racers[i].to = ();
        for s in 0..24 { let slot = this.slots[isle][s]; if slot.who != i || slot.back > this.time { continue; } let far = distance(slot.x, slot.z, me.x, me.z); if far < best { best = far; this.racers[i].to = s; } }
        if this.racers[i].to == () { if me.planks > 0 { this.racers[i].want = me.planks; } return [0.0, 0.0]; }
    }
    let slot = this.slots[isle][this.racers[i].to];
    [(slot.x - me.x) * 3.0, (slot.z - me.z) * 3.0]
}

fn arrive(i) {
    this.stick = (); this.pull = [0.0, 0.0]; this.wait = 1.3;
    this.racers[i].z = this.end - 2.4; this.racers[i].x = 0.0; this.racers[i].way = 0.0;
    if i == 0 { this.phase = "won"; this.place = 1; sound("win"); for k in 0..4 { burst(0.2 + k * 0.2, 0.4, ["c0", "star", "flag", "c1"][k], 22); } }
    else { this.phase = "lost"; this.winner = i; let ahead = 1; for k in 1..3 { if this.racers[k].z < this.racers[0].z { ahead += 1; } } this.place = ahead; sound("lose"); }
}

fn finished() { false }
fn status() { "Race " + this.race + ". " + this.racers[0].planks + " planks, on island " + (this.racers[0].isle + 1) + " of " + this.gaps.len() }

/* ---- Drawing ---- */

fn look() { let me = this.racers[0]; let z = if this.phase == "won" { this.end - 2.4 } else { me.z }; camera(me.x * 0.45, 8.4, z + 8.2, me.x * 0.45, 0.2, z - 3.6, 46); }

fn draw() {
    this.look();
    sky("sky", "low");
    haze("low", 22.0, 44.0);
    let at = this.racers[0].z;
    solid_block(#{ x: 0, y: -1.6, z: at - 14, w: 90, h: 1, d: 90, color: "sea", look: "water" });
    for i in 0..this.starts.len() + 1 {
        let from = if i < this.starts.len() { this.starts[i] } else { this.end };
        if from - at > 18.0 || at - from > 34.0 { continue; }
        this.isle(i, from);
        if i < this.starts.len() { this.draw_bridges(i, from - long()); }
    }
    for i in 0..3 { this.draw_racer(i); }
    this.over();
}

fn isle(i, from) {
    let mid = from - long() / 2;
    solid_block(#{ x: 0, y: -1.06, z: mid, w: 9.8, h: 1.5, d: long() + 0.7, round: 0.5, color: "sand", look: "stone" });
    solid_block(#{ x: 0, y: -0.25, z: mid, w: 9.4, h: 0.5, d: long() + 0.3, round: 0.2, color: "grass", look: "grass" });
    for side in [-1, 1] {
        for k in 0..3 {
            let z = from - 1.2 - k * 3.2 - (i % 2) * 0.5;
            let x = side * (5.9 + (k * 3 + i) % 3 * 0.5);
            solid_ball(#{ x: x, y: -0.9, z: z, w: 2.4, h: 1.7, d: 2.1, turn: k * 50, color: "rock", look: "stone" });
            if (k + i) % 2 == 0 { solid_can(#{ x: x, y: 0.4, z: z, w: 0.36, h: 1.4, color: "trunk", look: "wood" }); solid_ball(#{ x: x, y: 1.6, z: z, w: 1.8, h: 1.7, color: "leaves", look: "grass" }); }
        }
    }
    for k in 0..7 { let x = sin(k * 5.3 + i) * 4.3; let z = from - 0.5 - (k * 1.27) % 8.0; solid_ball(#{ x: x, y: 0.05, z: z, w: 0.16, h: 0.1, color: if k % 2 == 0 { "petal" } else { "star" } }); }
    if i < this.slots.len() {
        for s in this.slots[i] {
            if s.back > this.time { continue; }
            solid_block(#{ x: s.x, y: 0.1, z: s.z, w: 0.72, h: 0.15, d: 0.27, round: 0.04, turn: 20 * ((s.x * 3.0).to_int() % 3), color: "p" + s.who, look: "wood" });
        }
    } else {
        // The flag at the end
        solid_can(#{ x: 0, y: 0.15, z: from - 4.2, w: 2.6, h: 0.3, color: "rock", look: "stone" });
        solid_can(#{ x: 0, y: 1.7, z: from - 4.2, w: 0.14, h: 3.2, color: "light" });
        for k in 0..5 { solid_block(#{ x: 0.2 + k * 0.26, y: 2.8 + sin(this.time * 5.0 - k * 0.8) * 0.05 * k, z: from - 4.2 + sin(this.time * 5.0 - k * 0.8) * 0.07 * k, w: 0.28, h: 0.9, d: 0.06, color: "flag" }); }
    }
}

fn draw_bridges(i, edge) {
    let gap = this.gaps[i];
    for l in 0..3 {
        let x = lanes()[l];
        // The posts say where a bridge can go
        for side in [-1, 1] { solid_can(#{ x: x + side * 0.62, y: 0.25, z: edge + 0.1, w: 0.17, h: 0.9, color: "post", look: "wood" }); solid_ball(#{ x: x + side * 0.62, y: 0.76, z: edge + 0.1, size: 0.22, color: "star" }); }
        for k in 0..gap {
            let who = this.bridges[i][l][k];
            let z = edge - (k + 0.5) * step();
            if who >= 0 { solid_block(#{ x: x, y: -0.09, z: z, w: 1.24, h: 0.16, d: step() - 0.07, round: 0.04, color: "p" + who, look: "wood" }); }
            else if k % 2 == 0 { for side in [-1, 1] { solid_ball(#{ x: x + side * 0.55, y: -0.95, z: z, w: 0.14, h: 0.1, color: "light" }); } }
        }
    }
}

fn draw_racer(i) {
    let me = this.racers[i];
    if me.z > this.racers[0].z + 9.0 || this.racers[0].z - me.z > 34.0 { return; }
    if me.safe > 0.0 && this.phase == "race" && (this.time * 9.0).to_int() % 3 == 0 { return; }
    let win = (this.phase == "won" && i == 0) || (this.phase == "lost" && i == this.winner);
    solid_goo(#{ name: "racer" + i, x: me.x, y: if win { 0.3 } else { 0.0 }, z: me.z, w: 0.95, h: 0.95, color: "c" + i, turn: if win { 0.0 } else { me.way }, mood: if win { "joy" } else if me.safe > 1.4 { "dizzy" } else { "happy" }, eyes: ["round", "one", "slits"][i], wears: if win { ["crown"] } else { [] } });
    // Its planks, in a stack on its back
    let back = me.way * 0.0174533;
    for k in 0..min(me.planks, 22) { solid_block(#{ x: me.x - sin(back) * 0.5, y: 0.32 + k * 0.13, z: me.z - cos(back) * 0.5, w: 0.74, h: 0.12, d: 0.27, round: 0.03, turn: me.way, color: "p" + i, look: "wood" }); }
}

fn over() {
    rect(0.03, 0.03, 0.27, 0.085, 0.042, "shade");
    text("Race " + this.race, 0.165, 0.073, 0.05, "light");
    rect(0.72, 0.03, 0.25, 0.085, 0.042, "shade");
    rect(0.745, 0.058, 0.09, 0.03, 0.008, "p0", -15);
    text("" + this.racers[0].planks, 0.9, 0.073, 0.055, "light");
    // Everyone's place on the way
    rect(0.08, 0.155, 0.84, 0.03, 0.015, "shade");
    for i in 0..this.starts.len() { let at = 0.1 + this.starts[i] / this.end * 0.78; rect(at, 0.16, long() / -this.end * 0.78, 0.02, 0.01, "grass"); }
    rect(0.888, 0.125, 0.008, 0.075, 0.004, "light"); rect(0.894, 0.127, 0.05, 0.035, 0.006, "flag");
    for i in [2, 1, 0] { let part = limit(this.racers[i].z / this.end, 0.0, 1.0); goo(#{ name: "tag" + i, x: 0.07 + part * 0.78, y: 0.137, size: 0.062, color: "c" + i, eyes: ["round", "one", "slits"][i] }); }
    if this.phase == "ready" { let n = min((this.count / 0.8).ceiling().to_int(), 3); rect(0.38, 0.5, 0.24, 0.24, 0.12, "shade"); text("" + max(n, 1), 0.5, 0.625, 0.15, "light"); }
    if this.phase == "race" || this.phase == "ready" {
        if this.stick != () {
            ring(this.stick[0] - 0.12, this.stick[1] - 0.12, 0.24, 0.24, 0.012, "stick");
            plain_oval(this.stick[0] + this.pull[0] * 0.07 - 0.05, this.stick[1] + this.pull[1] * 0.07 - 0.05, 0.1, 0.1, "stick");
        } else if this.time < 7.0 && this.race == 1 { rect(0.12, 1.36, 0.76, 0.09, 0.045, "shade"); text("Slide to walk. Take the blue planks", 0.5, 1.406, 0.04, "light"); }
    } else if this.wait <= 0.0 {
        let won = this.phase == "won";
        rect(0.09, 0.42, 0.82, 0.62, 0.06, "shade");
        rect(0.11, 0.44, 0.78, 0.58, 0.05, "panel");
        text(if won { "You're first!" } else { "You came " + (if this.place == 2 { "second" } else { "third" }) }, 0.5, 0.53, 0.072, if won { "button" } else { "bad" });
        goo(#{ name: "cheer", x: 0.38, y: 0.59, size: 0.24, color: "c0", mood: if won { "joy" } else { "sad" }, wears: if won { ["crown"] } else { [] } });
        rect(0.2, 0.88, 0.6, 0.12, 0.05, "button");
        text(if won { "Race " + (this.race + 1) } else { "Race again" }, 0.5, 0.942, 0.056, "light");
    }
}
