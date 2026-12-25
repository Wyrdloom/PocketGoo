// Goo Multiplier: an army of goo runs along a road, towards -Z. `far` is how far it has come, and `army` how many it has.
// `things` are what's on the road, nearest first: #{ kind: "gate", at, left, right }, "foes" and "king" with a count, 
// "blade", "friends" waiting at an x with a count, and a "pit" that takes one side of the road. A gate's side is #{ op, by },
// and one with the op "?" is worked out as it's gone through. A gate with `swap` changes sides on the way (left and right are how it
// ends). "guards" stand on one side, at x, in front of friends worth more than they cost, for whoever wants to pay. `plan` is the road as it was laid, for another try at it.

fn start(puzzle) {
    let game = #{ stage: 1, phase: "run", army: 10, far: 0.0, x: 0.0, to: 0.0, from: (), things: [], end: 0.0, fight: 0.0, time: 0.0, wait: 0.0, plan: [], tries: 0, par: 1, stars: 0, passed: 0, trek: new_trek() };
    game.lay_out();
    game
}

fn journey() { let pages = []; for i in 0..5 { pages.push("Stages " + (i * 8 + 1) + " to " + (i * 8 + 8)); } #{ pages: pages, each: 8, called: "Stage", daily: false, back: "Back" } }
// A game kept from before there was a map
fn catch_up() { if this.trek == () { this.trek = trek_from(this.stage, this.phase == "won", this.sum ?? 0); } }

/* ---- The road ---- */

// Every other stage is somewhere else, with its own colors and its own king
fn place() { (this.stage - 1) / 2 % 4 }
fn tint(name) { let p = this.place(); if p == 0 { name } else { name + p } }

fn after_gate(count, side) {
    let now = switch side.op { "+" => count + side.by, "-" => count - side.by, "×" => count * side.by, _ => (count + side.by - 1) / side.by };
    max(now, 1)
}

fn rounded(n) { let step = if n > 200 { 50 } else if n > 60 { 10 } else if n > 15 { 5 } else { 1 }; max((n / step).round().to_int() * step, 1) }

// Lays out a stage. `best` is how many someone has who always takes the better gate, so there's always a way to win.
fn lay_out() {
    this.things = []; this.blow = ();
    this.army = 10;
    let best = 10;
    let at = 24.0;
    // A few friends wait near the start
    this.friends(9.0, -1.2, 2);
    this.friends(12.0, -1.2, 2);
    this.friends(16.0, 1.2, 2);
    let hard = min(this.stage, 12);
    let just = false;
    let gates = 5 + min(this.stage / 2, 4);
    // One gate in a stage may be a surprise, for whoever dares
    let odd = if this.stage > 2 { 1 + random(gates - 1) } else { -1 };
    for i in 0..gates {
        let good = if !just && random() < 0.5 { #{ op: "×", by: if best < 40 && random() < 0.4 { 3 } else { 2 } } } else { #{ op: "+", by: rounded(best * (0.4 + random() * 0.5)) } };
        just = good.op == "×";
        let other = if random() < 0.35 + hard * 0.02 {
            if random(2) == 0 { #{ op: "÷", by: 2 } } else { #{ op: "-", by: rounded(best * (0.2 + random() * 0.3)) } }
        } else if just { #{ op: "+", by: rounded(best * (0.35 + random() * 0.5)) } } else { #{ op: "+", by: rounded(best * (0.1 + random() * 0.25)) } };
        if i == odd { other = #{ op: "?", by: 2 }; }
        let swap = random(2) == 0;
        let gate = #{ kind: "gate", at: at, left: if swap { other } else { good }, right: if swap { good } else { other } };
        if this.stage > 4 && this.stage % 2 == 1 && (i == 1 || random() < 0.4) { gate.swap = true; }
        this.things.push(gate);
        best = max(after_gate(best, good), after_gate(best, other));
        if i % 2 == 0 { let side = if random(2) == 0 { -1.2 } else { 1.2 }; for k in 0..2 { this.friends(at + 5.5 + k * 2.2, side, max(best / 14, 1)); } }
        // (Not counted in `best`, since nobody has to)
        if this.stage > 6 && i % 2 == 1 && (i == 1 || random() < 0.4) {
            let x = if random(2) == 0 { -1.2 } else { 1.2 }; let count = max(best / 8, 3);
            this.things.push(#{ kind: "guards", at: at + 7.0, x: x, count: count, was: count });
            for k in 0..3 { this.friends(at + 8.6 + k * 1.6, x, max(best / 7, 2)); }
            at += 6.0;
        }
        at += 15.0;
        if i % 2 == 1 {
            let count = max((best * (0.18 + hard * 0.02 + random() * 0.1)).to_int(), 2);
            this.things.push(#{ kind: "foes", at: at, count: count, was: count });
            best -= count;
            at += 13.0;
        } else if this.stage > 1 && random() < 0.35 + hard * 0.04 {
            this.things.push(#{ kind: "blade", at: at - 3.0, swing: random() * 6.0 });
            // (Room for losing a few, even to someone who steers well)
            best = max((best * 0.85).to_int(), 1);
            at += 9.0;
        } else if this.stage > 1 && random() < 0.6 {
            this.things.push(#{ kind: "pit", at: at - 4.0, side: if random(2) == 0 { -1 } else { 1 } });
            best = max((best * 0.9).to_int(), 1);
            at += 6.0;
        }
    }
    let count = max((best * min(0.5 + this.stage * 0.03, 0.85)).to_int(), 3);
    this.things.push(#{ kind: "king", at: at + 4.0, count: count, was: count });
    this.end = at + 4.0;
    this.par = max(best - count, 1);
    this.plan = [] + this.things;
}

fn friends(at, x, count) { this.things.push(#{ kind: "friends", at: at, x: x, count: count }); }

fn begin(stage) {
    this.stage = stage; this.tries = 0; this.helped = false;
    this.phase = "run";
    this.far = 0.0; this.x = 0.0; this.to = 0.0; this.from = (); this.fight = 0.0; this.wait = 0.0; this.stars = 0; this.passed = 0;
    this.lay_out();
}

// The same road once more, with more goos at the start each time
fn again() {
    let road = this.plan ?? [];
    let tries = (this.tries ?? 0) + 1;
    let end = this.end;
    let par = this.par ?? 1;
    this.begin(this.stage);
    if road.len() > 0 { this.things = [] + road; this.plan = road; this.end = end; this.par = par; }
    this.tries = tries;
    this.army = this.at_start();
}
// On from where it ended, with enough to get past whoever is in the way. It's worth one star then
fn carry_on() {
    if this.things.len() == 0 { this.again(); return; }
    let first = this.things[0];
    this.army = max(10, if first.kind == "foes" || first.kind == "king" { first.count + first.count / 4 + 5 } else { 0 });
    this.helped = true; this.phase = "run"; this.blow = (); this.fight = 0.0; this.wait = 0.0; this.from = ();
    rise("+" + this.army, 0.5, 0.75, 0.13, "gold");
    sound("friend");
}
fn at_start() { 10 + min(this.tries ?? 0, 5) * 5 }

/* ---- Steering ---- */

fn buttons() { if this.phase == "won" { [["on", "Stage " + (this.stage + 1)], ["again", "Again", "Play this stage again"], ["map", "Map"]] } else { [["up", "Go on", "Go on from here, for one star"], ["again", "Try again", "Try this road again, with more goos"], ["map", "Map"]] } }
// (Small, and out of the way of a thumb)
fn map_button() { #{ id: "map", x: 0.86, y: 0.022, w: 0.1, h: 0.1, label: "Map of the stages" } }
fn spots() { this.catch_up(); if this.on_map() { this.trek_spots() } else if this.phase == "run" { [map_button()] } else if this.wait > 0.0 { [] } else { card_spots(this.buttons()) } }

fn on_spot(id) {
    this.catch_up();
    if this.on_map() { return this.trek_spot(id); }
    sound("tap");
    this.trek.level = this.stage;
    if id == "map" { this.from = (); this.open_trek(); return "keep"; }
    if this.phase == "won" { return this.trek_play(if id == "on" { this.stage + 1 } else { this.stage }); }
    if id == "up" { this.carry_on(); } else { this.again(); }
    true
}

fn on_press(x, y) {
    if this.phase != "run" || this.on_map() { return false; }
    this.from = [x, this.to];
    true
}

fn on_move(x, y) {
    if this.from == () { return false; }
    let reach = setting("reach");
    this.to = limit(this.from[1] + (x - this.from[0]) * 5.0, -reach, reach);
    true
}

fn on_release(x, y) { this.from = (); true }

fn on_key(key) {
    this.catch_up();
    if this.on_map() { return this.trek_key(key); }
    if key == "m" && this.spots().some(|s| s.id == "map") { return this.on_spot("map"); }
    if this.phase != "run" { return if (key == " " || key == "Enter") && this.wait <= 0.0 { this.on_spot(this.buttons()[0][0]) } else { false }; }
    ["ArrowLeft", "ArrowRight", "a", "d", " ", "Enter"].contains(key)
}

/* ---- Running ---- */

// Where each goo of a crowd stands from its middle: a spiral, so it's always round and never has a gap.
fn place_in(i) { let a = i * 2.39996; let r = 0.27 * sqrt(i); [sin(a) * r, cos(a) * r] }

fn shown(count) { min(count, 28) }

fn at_place(x, at, color, many) {
    this.look();
    let spot = on_screen(x, 0.6, -at);
    if spot != () { burst(spot.x, spot.y, color, many); }
}

fn lose() { this.phase = "lost"; this.army = 0; this.wait = 1.0; sound("lose"); shake(0.6); }

fn meet(t) {
    switch t.kind {
        "gate" => {
            let side = this.sides(t)[if this.x < 0.0 { 0 } else { 1 }];
            let was = this.army;
            this.passed = (this.passed ?? 0) + 1;
            if side.op == "?" { side = if random(2) == 0 { #{ op: "×", by: 4 } } else { #{ op: "÷", by: 2 } }; }
            this.army = after_gate(this.army, side);
            let more = this.army >= was;
            sound(if more { "good" } else { "bad" });
            this.at_place(this.x, t.at, if more { "good" } else { "bad" }, 26);
            rise(side.op + side.by, 0.5, 0.75, 0.13, if more { "light" } else { "bad" });
            if side.op == "×" && side.by > 3 { fireworks(["gold", "good", "goo", "gold"], 0.45); shake(0.3); }
        }
        "friends" => {
            if abs(this.x - t.x) > 0.85 { return; }
            this.army += t.count;
            this.at_place(t.x, t.at, "gold", 8);
            let spot = on_screen(t.x, 1.2, -t.at);
            if spot != () { rise("+" + t.count, spot.x, spot.y, 0.06, "gold"); }
            sound("friend");
        }
        "pit" => {
            let many = shown(this.army);
            let hit = 0;
            for i in 0..many { if (this.x + place_in(i)[0]) * t.side > 0.25 { hit += 1; } }
            if hit == 0 { return; }
            // (Most of those at the edge pull themselves up again)
            let lost = min(max((this.army * hit / many * 0.6).to_int(), 1), this.army);
            this.army -= lost;
            this.at_place(t.side * 1.2, t.at + 1.0, "goo", 24);
            rise("-" + lost, 0.5, 0.75, 0.11, "bad");
            sound("bad");
            if this.army <= 0 { this.lose(); }
        }
        "blade" => {
            let blade = this.blade_x(t);
            let many = shown(this.army);
            let hit = 0;
            for i in 0..many { if abs(this.x + place_in(i)[0] - blade) < 0.62 { hit += 1; } }
            if hit == 0 { return; }
            let lost = max((this.army * hit / many).to_int(), 1);
            this.army -= lost;
            this.at_place(blade, t.at, "goo", 30);
            rise("-" + lost, 0.5, 0.75, 0.11, "bad");
            sound("bad");
            shake(0.4);
            if this.army <= 0 { this.lose(); }
        }
        _ => ()
    }
}

/* ---- Kings. While the armies fight, a king strikes where a shadow falls: on one side, or the night queen on both. Whoever steers
   clear leaves him dizzy, and that costs him goos. `blow` is #{ left, side, turns }: the seconds until it lands, -1, 1, or 0 for
   both sides, and whether it jumps over to the other side on the way, as Old Horns likes to. ---- */

fn in_shadow(side) { if side == 0 { abs(this.x) > 0.62 } else { this.x * side > -0.35 } }
fn strike(seconds) {
    let king = this.place();
    if this.blow == () { this.blow = #{ left: 1.25, side: if king == 3 && random(2) == 0 { 0 } else if random(2) == 0 { -1 } else { 1 }, turns: king == 1 }; sound("lift"); return; }
    this.blow.left -= seconds;
    if this.blow.turns && this.blow.left < 0.8 { this.blow.turns = false; if random(3) > 0 { this.blow.side = -this.blow.side; sound("lift"); } }
    if this.blow.left > 0.0 { return; }
    let side = this.blow.side;
    let hit = this.in_shadow(side);
    this.blow = ();
    shake(0.5);
    let at = this.things[0].at;
    for s in [-1, 1] { if side == 0 || s == side { this.at_place(s * 1.15, at - 2.2, "edge", 14); } }
    if hit {
        let lost = min(max(this.army / 25, 1), this.army - 1);
        this.army -= lost;
        if lost > 0 { rise("-" + lost, 0.5, 0.75, 0.1, "bad"); }
        sound("bad");
    } else {
        // The ice king drops some friends he had frozen, too
        let gone = min(max(this.things[0].count / 5, 1), this.things[0].count);
        this.things[0].count -= gone;
        this.things[0].dizzy = this.time + 0.8;
        rise("Missed! -" + gone, 0.5, 0.4, 0.09, "gold");
        if king == 2 { let more = max(this.army / 20, 1); this.army += more; rise("+" + more, 0.5, 0.75, 0.09, "gold"); }
        sound("good");
    }
}

// What a gate has on its left and right just now
fn sides(t) { if t.swap == true && ((t.at - this.far) / 7.0).floor().to_int() % 2 == 1 { [t.right, t.left] } else { [t.left, t.right] } }

fn blade_x(t) { sin(this.time * 1.5 + t.swing) * 1.45 }

fn on_frame(seconds) {
    if demo() {
        if this.demo_trek(seconds, 3, this.phase != "run") { return true; }
        if this.phase == "run" { this.demo_run(min(seconds, 0.05)); }
    }
    this.catch_up(); if this.on_map() { return false; }
    seconds = min(seconds, 0.05);
    this.time += seconds;
    this.wait = max(this.wait - seconds, 0.0);
    if this.phase != "run" { return true; }
    let reach = setting("reach");
    let way = (if held("ArrowRight") || held("d") { 1.0 } else { 0.0 }) - (if held("ArrowLeft") || held("a") { 1.0 } else { 0.0 });
    this.to = limit(this.to + way * 5.0 * seconds, -reach, reach);
    this.x += limit(this.to - this.x, -8.0 * seconds, 8.0 * seconds);

    let first = this.things[0];
    let fights = first.kind == "foes" || first.kind == "king" || first.kind == "guards" && abs(this.x - first.x) < 0.95;
    if fights && first.at - this.far < 2.3 {
        // One for one, until one side has none left. (A king takes longer, so there's time to get out of his way)
        let slow = if first.kind == "king" { this.strike(seconds); first = this.things[0]; 0.5 } else { 1.0 };
        this.fight += max(min(this.army, first.count) * 1.6, 9.0) * slow * seconds;
        let lost = min(this.fight.to_int(), min(this.army, first.count));
        if lost > 0 {
            this.fight -= lost;
            this.army -= lost;
            this.things[0].count -= lost;
            sound("pop");
            this.at_place(if first.kind == "guards" { first.x } else { this.x * 0.5 }, this.far + 1.3, if random(2) == 0 { "goo" } else if first.kind == "king" { "king" } else { "foe" }, 5);
        }
        if this.things[0].count <= 0 {
            this.things.remove(0);
            this.fight = 0.0;
            if this.army <= 0 { this.lose(); return true; }
            if first.kind == "king" { this.phase = "won"; this.wait = 1.0; let par = this.par ?? 1; this.stars = if this.helped == true { 1 } else if this.army * 10 >= par * 9 { 3 } else if this.army * 2 >= par { 2 } else { 1 }; this.catch_up(); this.trek.level = this.stage; this.trek_won(this.stars); sound("win"); shake(0.5); fireworks(["goo", "gold", "king", "good"], 0.4); }
        } else if this.army <= 0 { this.lose(); }
        return true;
    }
    this.far += setting("speed") * (1.0 + min(this.stage, 12) * 0.02) * seconds;
    if !fights && this.far >= first.at { this.meet(first); this.things.remove(0); }
    true
}

fn finished() { false }

fn status() { "Stage " + this.stage + ". " + (if this.army == 1 { "1 goo" } else { counted(this.army, "goo") }) }

/* ---- A demo ---- */

// Over to the better gate, to friends on the way, and clear of blades and pits. It dares to try a surprise when half of the army would still be enough
fn demo_run(seconds) {
    let next = this.things[0];
    let to = switch next.kind {
        "gate" => if this.demo_worth(next.right) > this.demo_worth(next.left) { 0.9 } else { -0.9 },
        "friends" => next.x,
        "guards" => if this.army > next.count * 2 { next.x } else { -next.x },
        "pit" => next.side * -1.55,
        "king" => if this.blow == () { this.to } else if this.blow.side == 0 { 0.0 } else { this.blow.side * -1.3 },
        "blade" => { let then = sin((this.time + (next.at - this.far) / (setting("speed") * (1.0 + min(this.stage, 12) * 0.02))) * 1.5 + next.swing); if then > 0.0 { -1.6 } else { 1.6 } }
        _ => 0.0
    };
    this.to += limit(to - this.to, -4.0 * seconds, 4.0 * seconds);
}
fn demo_worth(side) {
    if side.op != "?" { return after_gate(this.army, side); }
    let foes = 15; for t in this.things { if t.kind == "foes" || t.kind == "king" { foes += t.count; } }
    if this.army / 2 > foes { this.army * 7 / 4 } else { this.army / 2 }
}

/* ---- Drawing ---- */

fn look() {
    camera(this.x * 0.35, 4.9, -this.far + 5.6, this.x * 0.45, 0.4, -this.far - 5.2, 56);
    bend(sin(this.far * 0.008) * 0.0016, -0.0011);
}

fn scenery() {
    solid_block(#{ x: 0, y: -3.0, z: -this.far - 26.0, w: 80, h: 0.4, d: 90, color: this.tint("sea"), look: "water", flow: this.time * 0.15 });
    let grass = this.tint("grass");
    let leaves = this.tint("leaves");
    let first = (this.far / 9.0).to_int() - 1;
    for n in first..first + 8 {
        for side in [-1, 1] {
            let k = n * 2 + (side + 1) / 2;
            let x = side * (6.4 + luck(k) * 3.5);
            let z = -(n * 9.0 + luck(k + 50) * 4.0);
            let size = 3.0 + luck(k + 20) * 2.6;
            solid_can(#{ x: x, y: -2.6, z: z, w: size * 1.1, h: 2.2, top: 0.9, color: "rock", look: "stone" });
            solid_can(#{ x: x, y: -1.4, z: z, w: size * 1.12, h: 0.5, round: 0.22, color: grass, look: "grass" });
            solid_tree(#{ x: x, y: -1.2, z: z, w: 2.4, h: 3.0, color: leaves, trunk: "trunk", seed: k });
        }
    }
}

fn road() {
    let road = this.tint("road");
    let edge = this.tint("edge");
    let other = mix(road, edge, 0.35);
    let first = (this.far / 2.0).to_int() - 4;
    let pits = this.plan ?? [];
    pits = pits.filter(|t| t.kind == "pit");
    for n in first..first + 32 {
        if n * 2.0 > this.end + 10.0 { break; }
        let pit = 0;
        for p in pits { if n * 2.0 > p.at - 0.6 && n * 2.0 < p.at + 3.6 { pit = p.side; } }
        solid_block(#{ x: -pit * 1.25, y: -0.25, z: -n * 2.0, w: if pit == 0 { 5.0 } else { 2.5 }, h: 0.5, d: 2.0, color: if n % 2 == 0 { road } else { other }, look: "stone" });
        for s in [-1, 1] { solid_block(#{ x: s * 2.62, y: 0.0, z: -n * 2.0, w: 0.3, h: 0.75, d: 1.9, color: edge, look: "stone" }); }
    }
}

fn gate(t) {
    let sides = this.sides(t);
    for s in [-1, 1] {
        let side = sides[(s + 1) / 2];
        let color = if side.op == "?" { "odd" } else if side.op == "+" || side.op == "×" { "good" } else { "bad" };
        for p in [0.12, 2.36] { solid_can(#{ x: s * p, y: 1.0, z: -t.at, w: 0.2, h: 2.0, color: if t.swap == true { "gold" } else { "post" } }); }
        solid_block(#{ x: s * 1.24, y: 1.05, z: -t.at, w: 2.0, h: 1.6, d: 0.08, color: fade(color, 0.55), look: "glow" });
    }
}

fn crowd(count, x, at, color, turn, mood, name) {
    for i in 0..shown(count) {
        let p = place_in(i);
        let hop = abs(sin(this.time * 9.0 + i * 1.7)) * 0.13;
        // One after another looks back over its shoulder.
        let back = limit(sin(this.time * 0.9 + i * 2.4) * 6.0 - 5.0, 0.0, 1.0);
        solid_goo(#{ x: limit(x + p[0], -2.35, 2.35), y: hop, z: -at + p[1], w: 0.52, h: 0.48, turn: turn * (1.0 - back) + sin(this.time * 2.2 + i * 1.7) * 14.0, color: color, mood: mood });
    }
}

fn king() { [#{ color: "king", eyes: "round", wears: ["crown"], name: "The king is beaten!" }, #{ color: "king1", eyes: "slits", wears: ["horns"], name: "Old Horns is beaten!" }, #{ color: "king2", eyes: "one", wears: ["crown"], name: "The ice king is beaten!" }, #{ color: "king3", eyes: "slits", wears: ["horns", "cape"], name: "The night queen is beaten!" }][this.place()] }

// How many there are, over their heads
fn tag(count, x, up, at, color) {
    let spot = on_screen(x, up, -at);
    if spot == () { return; }
    let size = limit(0.55 / spot.far, 0.035, 0.075);
    let w = size * (1.0 + ("" + count).len() * 0.55);
    rect(spot.x - w / 2, spot.y - size * 0.7, w, size * 1.4, size * 0.7, color);
    text("" + count, spot.x, spot.y, size, "light");
}

fn draw() {
    this.catch_up();
    this.look();
    sky(this.tint("sky"), this.tint("haze"));
    haze(this.tint("haze"), 28.0, 56.0);
    this.scenery();
    this.road();
    let seen = [];
    for t in this.things {
        if t.at > this.far + 50.0 { break; }
        seen.push(t);
        switch t.kind {
            "gate" => this.gate(t),
            "foes" => this.crowd(t.count, 0.0, t.at, "foe", 0.0, "angry", "foe"),
            "guards" => this.crowd(min(t.count, 9), t.x, t.at, "foe", 0.0, "angry", "guard"),
            "friends" => if t.at < this.far + 34.0 { solid_goo(#{ x: t.x, y: abs(sin(this.time * 5.0 + t.at)) * 0.22, z: -t.at, w: 0.56, h: 0.52, color: "gold", mood: "joy" }); },
            "pit" => for k in 0..3 { solid_block(#{ x: t.side * 0.12, y: 0.03, z: -t.at - 0.1 - k * 1.45, w: 0.14, h: 0.1, d: 0.8, color: "gold", look: "glow" }); },
            "blade" => {
                let x = this.blade_x(t);
                solid_block(#{ x: 0, y: 0.03, z: -t.at, w: 4.6, h: 0.06, d: 0.18, color: "ink" });
                solid_can(#{ x: x, y: 0.5, z: -t.at, w: 1.15, h: 0.1, tilt: 90, color: "steel" });
                for i in 0..8 { let a = i * 0.785398 + this.time * 7.0; solid_block(#{ x: x + sin(a) * 0.6, y: 0.5 + cos(a) * 0.6, z: -t.at, w: 0.22, h: 0.22, d: 0.08, roll: 45.0 - a * 57.3, color: "steel" }); }
                solid_can(#{ x: x, y: 0.5, z: -t.at, w: 0.34, h: 0.22, tilt: 90, color: "bad" });
            }
            _ => {
                let part = 0.7 + 0.3 * t.count / t.was;
                for s in [-1, 1] {
                    solid_can(#{ x: s * 2.2, y: 1.6, z: -t.at - 2.6, w: 1.3, h: 4.2, color: this.tint("edge"), look: "stone" });
                    solid_can(#{ x: s * 2.2, y: 4.3, z: -t.at - 2.6, w: 1.6, h: 1.4, top: 0, color: this.king().color });
                }
                solid_block(#{ x: 0, y: 1.2, z: -t.at - 2.9, w: 4.2, h: 3.0, d: 0.7, color: this.tint("edge"), look: "stone" });
                // He leans over to where he'll strike, and hops up before he does
                let blow = this.blow; let lean = 0.0; let up = 0.0;
                if blow != () {
                    lean = blow.side * 0.5; up = max(0.45 - abs(blow.left - 0.35), 0.0) * 1.8;
                    for s in [-1, 1] { if blow.side == 0 || s == blow.side {
                        let r = 1.0 - blow.left * 0.2;
                        solid_can(#{ x: s * 1.2, y: 0.03, z: -t.at + 2.5, w: 2.3 * r, h: 0.05, d: 2.6 * r, color: "bad", look: "glow" });
                        solid_can(#{ x: s * 1.2, y: 0.05, z: -t.at + 2.5, w: 1.9 * r, h: 0.05, d: 2.2 * r, color: this.tint("edge") });
                        solid_can(#{ x: s * 1.2, y: 0.3 + max(blow.left, 0.0) * 4.2, z: -t.at + 2.5, w: 0.9, h: 0.9, round: 0.2, color: this.king().color, look: "stone" });
                    } }
                }
                solid_goo(#{ name: "king", x: lean, y: up, z: -t.at, w: 2.3 * part, h: 2.1 * part, color: this.king().color, mood: if (t.dizzy ?? 0.0) > this.time { "dizzy" } else { "angry" }, eyes: this.king().eyes, wears: this.king().wears });
            }
        }
    }
    this.crowd(this.army, this.x, this.far, "goo", if this.phase == "won" { 0.0 } else { 180.0 }, if this.phase == "won" { "joy" } else { "happy" }, "goo");

    if this.on_map() { this.draw_trek(); return; }

    // (From far to near, so nearer words are on top)
    seen.reverse();
    for t in seen {
        if t.at < this.far - 0.5 { continue; }
        switch t.kind {
            "gate" => for s in [-1, 1] {
                let side = this.sides(t)[(s + 1) / 2];
                let spot = on_screen(s * 1.24, 1.05, -t.at);
                if spot != () { let size = min(1.25 / spot.far, 0.16); text(if side.op == "?" { "?" } else { side.op + side.by }, spot.x, spot.y, size, "light"); }
            },
            "guards" => this.tag(t.count, t.x, 1.6, t.at, "foe"),
            "foes" => this.tag(t.count, 0.0, 2.0, t.at, "foe"),
            "king" => {
                let spot = on_screen(0, 2.9, -t.at);
                if spot != () { let size = limit(0.7 / spot.far, 0.03, 0.09); rect(spot.x - size * 1.5, spot.y - size * 0.7, size * 3.0, size * 1.4, size * 0.7, "king"); text("" + t.count, spot.x, spot.y, size, "light"); }
            }
            _ => ()
        }
    }
    if this.army > 0 { this.tag(this.army, this.x, 0.35, this.far - 2.0, "button"); }

    if this.phase == "run" && this.far < 7.0 && this.time > 0.0 && (this.stage % 2 == 1 || this.stage == 2 || (this.tries ?? 0) > 0) {
        hint(if (this.tries ?? 0) > 0 { counted(this.at_start(), "goo") + " this time" } else if this.stage == 2 { "Mind the gaps and blades" } else if this.stage == 3 { "A ? gate is ×4 or ÷2" } else if this.stage == 5 { "Golden gates change places" } else if this.stage == 7 { "Friends behind guards!" } else { ["The Islands", "Sunset Sands", "The Frosty Isles", "Midnight Road"][this.place()] }, 0.24);
    }
    if this.phase == "run" && this.blow != () && this.far >= 7.0 && (this.stage < 3 || this.stage < 9 && this.stage % 2 == 1) { hint(if this.blow.side == 0 { "Get between the shadows!" } else if this.place() == 1 { "Careful: he changes sides!" } else { "Out of the shadow!" }, 0.24); }
    badge("Stage " + this.stage, 0.03, 0.03, 0.27);
    if this.phase == "run" { draw_map_button(map_button()); }
    rect(0.34, 0.052, 0.49, 0.042, 0.021, "shade");
    plain_rect(0.348, 0.06, 0.474 * limit(this.far * 1.0 / this.end, 0.0, 1.0), 0.026, "gold");
    if this.phase != "run" {
        let won = this.phase == "won";
        let card = #{ title: if won { this.king().name } else { "Not enough goo" }, good: won, goo: "goo", says: if won { counted(this.army, "goo") + " left. Stars so far: " + this.trek_total() } else { "Go on for one star, or start with more goos" } };
        if won { card.stars = this.stars ?? 1; }
        draw_card(card, this.buttons());
    }
}
