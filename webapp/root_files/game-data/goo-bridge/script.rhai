// Goo Bridge. The race goes toward smaller z. Island `i` starts at `starts[i]` and is 9 long, and after it comes water with
// three bridges, `gaps[i]` planks long each. `bridges[i][lane][k]` is who laid plank `k`, or -1. `racers` are the player (0) and
// two others: #{ x, z, planks, isle, safe, ... }. `slots[i]` has the places where planks lie, and `back`, when they return. A plank of 9 is a stone that
// anybody can step on. `wings[i]` is where an island has a pair of wings, for a few seconds of speed, and when they're back, and
// `raft` is the lane of the raft in the last water. `gold[i]` is an island's golden stack, which is anybody's, and a ball rolls across the end of some islands.

fn start(puzzle) {
    let game = #{ race: 1, stars: 0, trek: new_trek() };
    game.build();
    game
}

fn journey() { let pages = []; for i in 0..5 { pages.push("Races " + (i * 8 + 1) + " to " + (i * 8 + 8)); } #{ pages: pages, each: 8, called: "Race", daily: false, back: "Back" } }
// A game kept from before there was a map
fn catch_up() { if this.trek == () { this.trek = trek_from(this.race, this.phase == "won" || this.phase == "lost" && this.place == 2, this.sum ?? 0); } }
fn begin(n) { this.race = n; this.tries = 0; this.build(); }

fn long() { 9.0 }
fn step() { 0.62 }
// Every other race is somewhere else, with its own colors
fn place_now() { (this.race - 1) / 2 % 4 }
fn tint(name) { let p = this.place_now(); if p == 0 { name } else { name + p } }
fn balls() { this.race > 3 }
// More to think about in the later races: wings from the seventh, a goo that comes after your planks from the ninth, and a raft
// from the eleventh
fn has_wings() { this.race > 6 }
fn chases() { this.race > 8 }
fn raft_z() { let i = this.gaps.len() - 1; let from = this.starts[i] - long(); let far = this.gaps[i] * step() - 1.8; from - 0.9 - far * (0.5 - 0.5 * cos(this.time * 0.42)) }
fn on_raft(isle, lane, z) { (this.raft ?? -1) == lane && isle == this.gaps.len() - 1 && abs(z - this.raft_z()) < 0.95 }
fn ball_x(i) { sin(this.time * 1.15 + i * 2.0) * 3.9 }
fn ball_z(i) { this.starts[i] - 7.95 }
fn lanes() { [-2.7, 0.0, 2.7] }
fn pace(who) { if who == 0 { 3.7 } else { min(2.35 + this.race * 0.12 + who * 0.1, 3.6) - min(this.tries ?? 0, 4) * 0.15 } }

fn build() {
    this.phase = "ready"; this.time = 0.0; this.wait = 0.0; this.count = 2.4; this.stick_up(); this.place = 0;
    let isles = 2 + min(this.race / 2, 2);
    this.wings = []; this.raft = -1; this.chase = 0.0;
    this.starts = []; this.gaps = []; this.bridges = []; this.slots = []; this.gold = []; this.stars = 0; this.winner = 0;
    let z = 0.0;
    for i in 0..isles {
        this.starts.push(z);
        let gap = 9 + i * 2 + min(this.race, 6) / 2;
        this.gaps.push(gap);
        let over = [];
        for l in 0..3 { let row = []; for k in 0..gap { row.push(-1); } over.push(row); }
        // One of the three may have stones in it already, which everybody can use
        if this.race > 1 && i % 2 == (this.race + 1) % 2 { let l = random(3); for k in 0..gap { if k % 2 == 1 { over[l][k] = 9; } } }
        this.bridges.push(over);
        this.gold.push(#{ x: 0.0, z: z - 4.5, back: 0.0 });
        // Eight planks for each racer, on 24 of the places
        let who = [];
        for k in 0..24 { who.push(k % 3); }
        who = shuffled(who);
        let there = [];
        for k in 0..24 { there.push(#{ x: -3.5 + (k % 6) * 1.4, z: z - 2.0 - (k / 6) * 1.65, who: who[k], back: 0.0 }); }
        this.slots.push(there);
        this.wings.push(#{ x: [-3.2, 3.2][(this.race + i) % 2], z: z - 7.0, back: if this.has_wings() && (this.race + i) % 2 == 1 { 0.0 } else { -1.0 } });
        z -= long() + gap * step();
    }
    this.end = z;
    if this.race > 10 && this.race % 2 == 1 {
        this.raft = random(3);
        for k in 0..this.gaps[isles - 1] { this.bridges[isles - 1][this.raft][k] = -1; }
    }
    this.racers = [];
    for i in 0..3 { this.racers.push(#{ x: [0.0, -2.7, 2.7][i], z: -0.7, planks: 0, isle: 0, safe: 0.0, way: 0.0, want: 4 + random(3), lane: [1, 0, 2][i], to: (), going: false, stuck: 0.0, home: 0 }); }
}

/* ---- Steering ---- */

fn on_press(x, y) { if this.on_map() || this.phase == "won" || this.phase == "lost" { return false; } this.stick_down(x, y); true }

fn on_move(x, y) {
    this.stick_move(x, y);
    true
}

fn on_release(x, y) { this.stick_up(); true }

fn buttons() {
    if this.phase == "won" || this.place == 2 { [["on", "Race " + (this.race + 1)], ["again", "Again", "Race this one again"], ["map", "Map"]] }
    else { [["again", "Race again"], ["map", "Map"]] }
}
// (Small, and out of the way of a thumb)
fn map_button() { #{ id: "map", x: 0.45, y: 0.022, w: 0.1, h: 0.1, label: "Map of the races" } }
fn playing() { this.phase == "race" || this.phase == "ready" }
fn spots() { this.catch_up(); if this.on_map() { return this.trek_spots(); } if this.playing() { [map_button()] } else if this.wait <= 0.0 { card_spots(this.buttons()) } else { [] } }

fn on_spot(id) {
    this.catch_up();
    if this.on_map() { return this.trek_spot(id); }
    sound("tap");
    this.trek.level = this.race;
    if id == "map" { this.stick_up(); this.open_trek(); return "keep"; }
    if id == "on" && (this.phase == "won" || this.place == 2) { return this.trek_play(this.race + 1); }
    this.tries = if this.place > 2 { (this.tries ?? 0) + 1 } else { 0 };
    this.build();
    true
}

fn on_key(key) { this.catch_up(); if this.on_map() { this.trek_key(key) } else if key == "m" && this.spots().some(|s| s.id == "map") { this.on_spot("map") } else { this.playing() && (key == " " || key == "Enter") } }

/* ---- Each moment ---- */

fn on_frame(seconds) {
    if demo() {
        if this.demo_trek(seconds, 5, this.phase == "won" || this.phase == "lost") { return true; }
        if this.phase == "race" { this.demo_walk(min(seconds, 0.05)); }
    }
    this.catch_up(); if this.on_map() { return false; }
    this.wait = max(this.wait - seconds, 0.0);
    this.time += seconds;
    seconds = min(seconds, 0.05);
    if this.phase == "ready" { this.count -= seconds; if this.count <= 0.0 { this.phase = "race"; sound("far"); } return true; }
    if this.phase != "race" { return true; }
    let push = this.steer();
    let dx = push[0];
    let dz = push[1];
    // The raft takes along whoever stands on it
    if (this.raft ?? -1) >= 0 {
        let was = this.raft_z(); this.time += seconds; let by = this.raft_z() - was; this.time -= seconds;
        let me = this.racers[0];
        if me.z < this.starts[me.isle] - long() && this.on_raft(me.isle, me.lane, me.z) { this.racers[0].z += by; }
    }
    this.walk(0, dx, dz, seconds);
    this.chase = max((this.chase ?? 0.0) - seconds, 0.0);
    for i in 1..3 { if this.phase == "race" { let to = this.think(i, seconds); this.walk(i, to[0], to[1], seconds); } }
    this.bumps();
    if this.phase == "race" { this.roll_over(); }
    true
}

// Which bridge an x is on, or -1 between them
fn lane_at(x) { for l in 0..3 { if abs(x - lanes()[l]) < 0.62 { return l; } } -1 }

fn walk(i, dx, dz, seconds) {
    let me = this.racers[i];
    this.racers[i].safe = max(me.safe - seconds, 0.0);
    if (me.fast ?? 0.0) > 0.0 { this.racers[i].fast = me.fast - seconds; }
    let far = distance(0, 0, dx, dz);
    if far < 0.15 { return; }
    if far > 1.0 { dx /= far; dz /= far; }
    this.racers[i].way = atan(dx, dz).to_degrees();
    let by = this.pace(i) * seconds * (if (me.fast ?? 0.0) > 0.0 { 1.45 } else { 1.0 }) * (if me.safe > 1.4 { 0.35 } else { 1.0 });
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
        } else if this.on_raft(isle, lane, z) {
            // (Afloat: no planks needed)
        } else if this.on_raft(isle, lane, me.z) && me.planks == 0 && this.bridges[isle][lane][k] != i {
            z = me.z;
        } else if this.bridges[isle][lane][k] != i && this.bridges[isle][lane][k] != 9 {
            if me.planks > 0 { this.racers[i].planks -= 1; this.bridges[isle][lane][k] = i; if i == 0 { sound("lay"); } }
            else { z = max(z, edge - k * step() + 0.02); z = max(z, me.z - by); if z < edge - k * step() { z = me.z; } this.racers[i].stuck += seconds; }
        }
    } else {
        x = limit(x, -4.1, 4.1);
        let back = this.starts[isle] - 0.3;
        // (There's no going back to an island already left)
        z = min(z, back);
        if this.gold != () {
            let gold = this.gold[isle];
            if gold.back <= this.time && (i == 0 || this.race > 5) && distance(gold.x, gold.z, x, z) < 0.75 {
                this.gold[isle].back = this.time + 14.0;
                this.racers[i].planks += 4;
                this.look();
                let at = on_screen(gold.x, 0.5, gold.z);
                if at != () { burst(at.x, at.y, "star", 16); }
                if i == 0 { sound("gold"); this.say(0, "+4 planks!", "star"); }
            }
        }
        let wings = if this.wings == () { () } else { this.wings[isle] };
        if wings != () && wings.back >= 0.0 && wings.back <= this.time && (i == 0 || this.race > 8) && distance(wings.x, wings.z, x, z) < 0.8 {
            this.wings[isle].back = this.time + 16.0;
            this.racers[i].fast = 5.0;
            if i == 0 { sound("gold"); this.say(0, "Wings!", "star"); }
        }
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

// A ball that rolls to and fro knocks half the planks off anybody it meets
fn roll_over() {
    if !this.balls() { return; }
    for i in 0..3 {
        let me = this.racers[i];
        if me.safe > 0.0 || distance(me.x, me.z, this.ball_x(me.isle), this.ball_z(me.isle)) > 0.78 { continue; }
        this.racers[i].planks = me.planks / 2;
        this.racers[i].safe = 2.2;
        this.look();
        let at = on_screen(me.x, 0.8, me.z);
        if at != () { burst(at.x, at.y, "p" + i, 12); }
        if i == 0 { sound("bump"); shake(0.4); this.say(0, if me.planks > 1 { "Oof! Half gone" } else { "Oof!" }, "light"); }
    }
}

fn say(i, words, color) { let me = this.racers[i]; this.look(); rise_at(words, me.x, 1.4, me.z, 0.065, color); }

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
    // The purple one comes after somebody with fewer planks who's close, for a moment, and then has better things to do
    if i == 1 && this.chases() && me.z > edge {
        let you = this.racers[0];
        let near = you.isle == isle && you.z > edge && you.planks > 2 && you.planks < me.planks && you.safe <= 0.0 && me.safe <= 0.0;
        if near && this.chase <= 0.0 && distance(you.x, you.z, me.x, me.z) < 3.4 { this.chase = 9.0; this.look(); rise_at("Hee hee!", me.x, 1.5, me.z, 0.06, "light"); sound("cheeky"); }
        if near && this.chase > 6.8 { return [(you.x - me.x) * 3.0, (you.z - me.z) * 3.0]; }
    }
    if !me.going && me.planks >= me.want {
        // The bridge it has most of already, and then any that's free
        let best = -1000;
        for l in 0..3 { let n = random(3); for who in this.bridges[isle][l] { if who == i { n += 4; } else if who == 9 { n -= 3; } else if who >= 0 { n -= 2; } } if n > best { best = n; this.racers[i].lane = l; } }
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

fn keep_stars(n) { this.catch_up(); this.stars = n; this.trek.level = this.race; this.trek_won(n); }

fn arrive(i) {
    this.stick_up(); this.wait = 1.3;
    this.racers[i].z = this.end - 2.4; this.racers[i].x = 0.0; this.racers[i].way = 0.0;
    if i == 0 { this.phase = "won"; this.place = 1; sound("win"); sound("cheer"); this.keep_stars(3); fireworks(["c0", "star", "flag", "c1"], 0.4); }
    else { this.phase = "lost"; this.winner = i; let ahead = 1; for k in 1..3 { if this.racers[k].z < this.racers[0].z { ahead += 1; } } this.place = ahead; if ahead == 2 { this.keep_stars(2); } else { this.stars = 0; } sound(if ahead == 2 { "far" } else { "lose" }); }
}

fn finished() { false }
fn status() { "Race " + this.race + ". " + counted(this.racers[0].planks, "plank") + ", on island " + (this.racers[0].isle + 1) + " of " + this.gaps.len() }

/* ---- A demo ---- */

// It thinks as the others do, only it gathers more at a time, takes a golden stack that's close, and lets the ball go by
fn demo_walk(seconds) {
    let me = this.racers[0];
    let edge = this.starts[me.isle] - long();
    if me.planks == 0 { this.racers[0].want = 9; }
    let to = this.think(0, seconds);
    let gold = this.gold[me.isle];
    if me.z > edge && gold.back <= this.time && distance(gold.x, gold.z, me.x, me.z) < 2.0 { to = [gold.x - me.x, gold.z - me.z]; }
    let past = me.z - this.ball_z(me.isle);
    if this.balls() && to[1] < 0.0 && past > 0.0 && past < 1.5 && abs(me.x - this.ball_x(me.isle)) < 1.5 { to = [0.0, 1.0]; }
    let far = max(distance(0, 0, to[0], to[1]), 0.01);
    if far > 0.15 { this.demo_steer(to[0] / far, to[1] / far); } else { this.demo_steer(0.0, 0.0); }
}

/* ---- Drawing ---- */

fn look() { let me = this.racers[0]; let z = if this.phase == "won" { this.end - 2.4 } else { me.z }; camera(me.x * 0.45, 8.4, z + 8.2, me.x * 0.45, 0.2, z - 3.6, 46); }

fn draw() {
    this.catch_up();
    this.look();
    sky(this.tint("sky"), this.tint("low"));
    haze(this.tint("low"), 22.0, 44.0);
    let at = this.racers[0].z;
    solid_block(#{ x: 0, y: -1.6, z: at - 14, w: 90, h: 1, d: 90, color: this.tint("sea"), look: "water" });
    for i in 0..this.starts.len() + 1 {
        let from = if i < this.starts.len() { this.starts[i] } else { this.end };
        if from - at > 18.0 || at - from > 34.0 { continue; }
        this.isle(i, from);
        if i < this.starts.len() { this.draw_bridges(i, from - long()); }
    }
    for i in 0..3 { this.draw_racer(i); }
    if this.on_map() { this.draw_trek(); } else { this.over(); }
}

fn isle(i, from) {
    let mid = from - long() / 2;
    solid_block(#{ x: 0, y: -1.06, z: mid, w: 9.8, h: 1.5, d: long() + 0.7, round: 0.5, color: this.tint("sand"), look: "stone" });
    solid_block(#{ x: 0, y: -0.25, z: mid, w: 9.4, h: 0.5, d: long() + 0.3, round: 0.2, color: this.tint("grass"), look: "grass" });
    for side in [-1, 1] {
        for k in 0..3 {
            let z = from - 1.2 - k * 3.2 - (i % 2) * 0.5;
            let x = side * (5.9 + (k * 3 + i) % 3 * 0.5);
            solid_ball(#{ x: x, y: -0.9, z: z, w: 2.4, h: 1.7, d: 2.1, turn: k * 50, color: this.tint("rock"), look: "stone" });
            if (k + i) % 2 == 0 { solid_tree(#{ x: x, y: -0.15, z: z, w: 2.0, h: 2.8, color: this.tint("leaves"), trunk: "trunk", seed: k * 5 + i * 3 + side }); }
        }
    }
    for k in 0..7 { let x = sin(k * 5.3 + i) * 4.3; let z = from - 0.5 - (k * 1.27) % 8.0; solid_ball(#{ x: x, y: 0.05, z: z, w: 0.16, h: 0.1, color: if k % 2 == 0 { "petal" } else { "star" } }); }
    if i < this.slots.len() {
        for s in this.slots[i] {
            if s.back > this.time { continue; }
            plank(s.who, s.x, 0.1, s.z, 0.72, 0.27, 20 * ((s.x * 3.0).to_int() % 3), 0);
        }
        if this.gold != () && this.gold[i].back <= this.time {
            let g = this.gold[i];
            for k in 0..4 { solid_block(#{ x: g.x, y: 0.12 + k * 0.17, z: g.z, w: 0.86, h: 0.15, d: 0.34, round: 0.04, turn: this.time * 60.0 + k * 24, color: "star", look: "glow" }); }
        }
        if this.wings != () && this.wings[i].back >= 0.0 && this.wings[i].back <= this.time {
            let w = this.wings[i]; let up = 0.62 + sin(this.time * 3.0) * 0.08; let flap = 24.0 + sin(this.time * 9.0) * 22.0;
            solid_ball(#{ x: w.x, y: up, z: w.z, w: 0.34, h: 0.34, color: "star", look: "glow" });
            for side in [-1, 1] { for k in 0..3 { solid_ball(#{ x: w.x + side * (0.26 + k * 0.15), y: up + 0.05 + k * 0.05 * flap / 24.0, z: w.z, w: 0.36 - k * 0.05, h: 0.13, d: 0.24, roll: side * flap, color: "light" }); } }
        }
        if this.balls() { let x = this.ball_x(i); solid_ball(#{ x: x, y: 0.62, z: this.ball_z(i), size: 1.25, roll: -x * 92.0, color: this.tint("rock"), look: "stone" }); }
    } else {
        // The flag at the end
        solid_can(#{ x: 0, y: 0.15, z: from - 4.2, w: 2.6, h: 0.3, color: this.tint("rock"), look: "stone" });
        solid_can(#{ x: 0, y: 1.7, z: from - 4.2, w: 0.14, h: 3.2, color: "light" });
        for k in 0..5 { solid_block(#{ x: 0.2 + k * 0.26, y: 2.8 + sin(this.time * 5.0 - k * 0.8) * 0.05 * k, z: from - 4.2 + sin(this.time * 5.0 - k * 0.8) * 0.07 * k, w: 0.28, h: 0.9, d: 0.06, color: "flag" }); }
        // Those who wait there to see who comes first, louder as somebody gets near
        let glad = if this.phase == "won" { 1.0 } else if this.phase == "lost" { 0.2 } else if this.racers[0].isle >= this.gaps.len() - 1 { 0.4 } else { 0.0 };
        draw_stand(#{ x: 0, y: 0.0, z: from - 7.0, seats: 8, rows: 2, size: 0.9, color: this.tint("rock"), glad: glad, key: this.place_now() });
    }
}

// Each racer's planks have a shape of their own as well as a color: flat ones, round logs, and pairs of slats
fn plank(who, x, y, z, w, d, turn, seed) {
    let color = "p" + who;
    switch who {
        1 => solid_can(#{ x: x, y: y, z: z, w: min(d * 0.8, 0.36), h: w, roll: 90, turn: turn, color: color, look: "wood", seed: seed }),
        2 => { let a = turn * 0.0174533; for s in [-0.33, 0.33] { solid_block(#{ x: x + sin(a) * d * s, y: y, z: z + cos(a) * d * s, w: w, h: 0.13, d: d * 0.32, round: 0.03, turn: turn, color: color, look: "wood", seed: seed }); } }
        _ => solid_block(#{ x: x, y: y, z: z, w: w, h: 0.14, d: d, round: 0.04, turn: turn, color: color, look: "wood", seed: seed })
    }
}

fn draw_bridges(i, edge) {
    let gap = this.gaps[i];
    if (this.raft ?? -1) >= 0 && i == this.gaps.len() - 1 {
        let x = lanes()[this.raft]; let z = this.raft_z();
        for k in 0..5 { solid_can(#{ x: x, y: -0.1, z: z - 0.76 + k * 0.38, w: 0.36, h: 1.36, roll: 90, color: "trunk", look: "wood", seed: k }); }
        for side in [-1, 1] { solid_block(#{ x: x + side * 0.42, y: 0.07, z: z, w: 0.1, h: 0.06, d: 1.8, color: "star" }); }
        solid_can(#{ x: x + 0.6, y: 0.5, z: z - 0.7, w: 0.07, h: 1.1, color: "light" }); solid_block(#{ x: x + 0.6 + 0.2, y: 0.9, z: z - 0.7, w: 0.36, h: 0.26, d: 0.04, turn: sin(this.time * 3.0) * 12.0, color: "flag" });
    }
    for l in 0..3 {
        let x = lanes()[l];
        // The posts say where a bridge can go
        for side in [-1, 1] { solid_can(#{ x: x + side * 0.62, y: 0.25, z: edge + 0.1, w: 0.17, h: 0.9, color: "post", look: "wood" }); solid_ball(#{ x: x + side * 0.62, y: 0.76, z: edge + 0.1, size: 0.22, color: "star" }); }
        for k in 0..gap {
            let who = this.bridges[i][l][k];
            let z = edge - (k + 0.5) * step();
            if who == 9 { solid_can(#{ x: x, y: -0.12, z: z, w: 0.95, h: 0.3, round: 0.08, color: "stone", look: "stone" }); }
            else if who >= 0 { plank(who, x, -0.09, z, 1.24, step() - 0.07, 0, 0); }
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
    if (me.fast ?? 0.0) > 0.0 { let a = me.way * 0.0174533; for side in [-1, 1] { solid_ball(#{ x: me.x + cos(a) * side * 0.6, y: 0.6 + sin(this.time * 22.0) * 0.08, z: me.z - sin(a) * side * 0.6, w: 0.5, h: 0.12, d: 0.3, turn: me.way, roll: side * (20.0 + sin(this.time * 22.0) * 25.0), color: "light" }); } }
    // Its planks, in a stack on its back
    let back = me.way * 0.0174533;
    for k in 0..min(me.planks, 22) { plank(i, me.x - sin(back) * 0.5, 0.32 + k * 0.13, me.z - cos(back) * 0.5, 0.74, 0.27, me.way, k + 1); }
}

fn over() {
    badge("Race " + this.race, 0.03, 0.03, 0.27);
    rect(0.72, 0.03, 0.25, 0.085, 0.042, "shade");
    rect(0.745, 0.058, 0.09, 0.03, 0.008, "p0", -15);
    text("" + this.racers[0].planks, 0.9, 0.073, 0.055, "light");
    if this.playing() { draw_map_button(map_button()); }
    // Everyone's place on the way
    rect(0.08, 0.155, 0.84, 0.03, 0.015, "shade");
    for i in 0..this.starts.len() { let at = 0.1 + this.starts[i] / this.end * 0.78; rect(at, 0.16, long() / -this.end * 0.78, 0.02, 0.01, "grass"); }
    rect(0.888, 0.125, 0.008, 0.075, 0.004, "light"); rect(0.894, 0.127, 0.05, 0.035, 0.006, "flag");
    for i in [2, 1, 0] { let part = limit(this.racers[i].z / this.end, 0.0, 1.0); goo(#{ name: "tag" + i, x: 0.07 + part * 0.78, y: 0.137, size: 0.062, color: "c" + i, eyes: ["round", "one", "slits"][i] }); }
    if this.phase == "ready" { let n = min((this.count / 0.8).ceiling().to_int(), 3); rect(0.38, 0.5, 0.24, 0.24, 0.12, "shade"); text("" + max(n, 1), 0.5, 0.625, 0.15, "light"); }
    if this.phase == "race" || this.phase == "ready" {
        if this.stick != () {
            this.draw_stick();
        } else if this.time < 7.0 && this.race == 1 { hint("Slide to walk. Take the flat blue planks", 1.405); }
        else if this.time < 7.0 && this.race == 2 { hint("Gray stones are for everybody", 1.405); }
        else if this.time < 7.0 && this.race == 4 { hint("Mind the rolling balls", 1.405); }
        else if this.time < 7.0 && this.race == 7 { hint("Wings make you fast for a while", 1.405); }
        else if this.time < 7.0 && this.race == 9 { hint("The purple one is after your planks!", 1.405); }
        else if this.time < 7.0 && this.race == 11 { hint("Ride the raft: it needs no planks", 1.405); }
    } else if this.wait <= 0.0 {
        let won = this.phase == "won";
        let card = #{ title: if won { if demo() { "First home!" } else { "You're first!" } } else { (if demo() { "Came " } else { "You came " }) + (if this.place == 2 { "second" } else { "third" }) }, good: this.place < 3, goo: "c0", mood: if won { "joy" } else if this.place == 2 { "happy" } else { "sad" }, wears: if won { ["crown"] } else { [] } };
        if this.place < 3 { card.stars = this.stars ?? 3; card.says = "Stars so far: " + this.trek_total(); } else { card.says = "The others will go a little slower"; }
        draw_card(card, this.buttons());
    }
}
