// Goo Multiplier: an army of goo runs along a road, towards -Z. `far` is how far it has come, and `army` how many it has.
// `things` are what's on the road, nearest first: #{ kind: "gate", at, left, right }, "foes" and "king" with a count, and
// "blade". A gate's side is #{ op, by }.

fn start(puzzle) {
    let game = #{ stage: 1, phase: "run", army: 10, far: 0.0, x: 0.0, to: 0.0, from: (), things: [], end: 0.0, fight: 0.0, time: 0.0, wait: 0.0 };
    game.lay_out();
    game
}

/* ---- The road ---- */

fn after_gate(count, side) {
    let now = switch side.op { "+" => count + side.by, "-" => count - side.by, "×" => count * side.by, _ => (count + side.by - 1) / side.by };
    max(now, 1)
}

fn rounded(n) { let step = if n > 200 { 50 } else if n > 60 { 10 } else if n > 15 { 5 } else { 1 }; max((n / step).round().to_int() * step, 1) }

// Lays out a stage. `best` is how many someone has who always takes the better gate, so there's always a way to win.
fn lay_out() {
    this.things = [];
    this.army = 10;
    let best = 10;
    let at = 20.0;
    let hard = min(this.stage, 12);
    let just = false;
    for i in 0..5 + min(this.stage / 2, 4) {
        let good = if !just && random() < 0.5 { #{ op: "×", by: if best < 40 && random() < 0.4 { 3 } else { 2 } } } else { #{ op: "+", by: rounded(best * (0.4 + random() * 0.5)) } };
        just = good.op == "×";
        let other = if random() < 0.35 + hard * 0.02 {
            if random(2) == 0 { #{ op: "÷", by: 2 } } else { #{ op: "-", by: rounded(best * (0.2 + random() * 0.3)) } }
        } else if just { #{ op: "+", by: rounded(best * (0.35 + random() * 0.5)) } } else { #{ op: "+", by: rounded(best * (0.1 + random() * 0.25)) } };
        let swap = random(2) == 0;
        this.things.push(#{ kind: "gate", at: at, left: if swap { other } else { good }, right: if swap { good } else { other } });
        best = max(after_gate(best, good), after_gate(best, other));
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
        }
    }
    let count = max((best * min(0.5 + this.stage * 0.03, 0.85)).to_int(), 3);
    this.things.push(#{ kind: "king", at: at + 4.0, count: count, was: count });
    this.end = at + 4.0;
}

fn begin(stage) {
    this.stage = stage;
    this.phase = "run";
    this.far = 0.0; this.x = 0.0; this.to = 0.0; this.from = (); this.fight = 0.0; this.wait = 0.0;
    this.lay_out();
}

/* ---- Steering ---- */

fn go_on() {
    if this.wait > 0.0 { return; }
    sound("tap");
    this.begin(if this.phase == "won" { this.stage + 1 } else { this.stage });
}

fn on_press(x, y) {
    if this.phase != "run" { this.go_on(); return true; }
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
    if this.phase != "run" { if key == " " || key == "Enter" { this.go_on(); return true; } return false; }
    ["ArrowLeft", "ArrowRight", "a", "d"].contains(key)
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

fn lose() { this.phase = "lost"; this.army = 0; this.wait = 0.7; sound("lose"); shake(0.6); }

fn meet(t) {
    switch t.kind {
        "gate" => {
            let side = if this.x < 0.0 { t.left } else { t.right };
            let was = this.army;
            this.army = after_gate(this.army, side);
            let more = this.army >= was;
            sound(if more { "good" } else { "bad" });
            this.at_place(this.x, t.at, if more { "good" } else { "bad" }, 26);
            rise(side.op + side.by, 0.5, 0.75, 0.13, if more { "light" } else { "bad" });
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

fn blade_x(t) { sin(this.time * 1.5 + t.swing) * 1.45 }

fn on_frame(seconds) {
    seconds = min(seconds, 0.05);
    this.time += seconds;
    this.wait = max(this.wait - seconds, 0.0);
    if this.phase != "run" { return true; }
    let reach = setting("reach");
    let way = (if held("ArrowRight") || held("d") { 1.0 } else { 0.0 }) - (if held("ArrowLeft") || held("a") { 1.0 } else { 0.0 });
    this.to = limit(this.to + way * 5.0 * seconds, -reach, reach);
    this.x += limit(this.to - this.x, -8.0 * seconds, 8.0 * seconds);

    let first = this.things[0];
    let fights = first.kind == "foes" || first.kind == "king";
    if fights && first.at - this.far < 2.3 {
        // One for one, until one side has none left
        this.fight += max(min(this.army, first.count) * 1.6, 9.0) * seconds;
        let lost = min(this.fight.to_int(), min(this.army, first.count));
        if lost > 0 {
            this.fight -= lost;
            this.army -= lost;
            this.things[0].count -= lost;
            sound("pop");
            this.at_place(this.x * 0.5, this.far + 1.3, if random(2) == 0 { "goo" } else if first.kind == "king" { "king" } else { "foe" }, 5);
        }
        if this.things[0].count <= 0 {
            this.things.remove(0);
            this.fight = 0.0;
            if this.army <= 0 { this.lose(); return true; }
            if first.kind == "king" { this.phase = "won"; this.wait = 0.7; sound("win"); shake(0.5); for i in 0..4 { burst(0.2 + i * 0.2, 0.4, ["goo", "gold", "king", "good"][i], 24); } }
        } else if this.army <= 0 { this.lose(); }
        return true;
    }
    this.far += setting("speed") * (1.0 + min(this.stage, 12) * 0.02) * seconds;
    if !fights && this.far >= first.at { this.meet(first); this.things.remove(0); }
    true
}

fn finished() { false }

fn status() { "Stage " + this.stage + ". " + (if this.army == 1 { "1 goo" } else { "" + this.army + " goos" }) }

/* ---- Drawing ---- */

fn look() {
    camera(this.x * 0.35, 4.9, -this.far + 5.6, this.x * 0.45, 0.4, -this.far - 5.2, 56);
    bend(sin(this.far * 0.008) * 0.0016, -0.0011);
}

fn luck(n) { ((n * 7919 + 1301) * (n % 13 + 5) % 997).abs() / 997.0 }

fn scenery() {
    solid_block(#{ x: 0, y: -3.0, z: -this.far - 26.0, w: 80, h: 0.4, d: 90, color: "sea", look: "water", flow: this.time * 0.15 });
    let first = (this.far / 9.0).to_int() - 1;
    for n in first..first + 8 {
        for side in [-1, 1] {
            let k = n * 2 + (side + 1) / 2;
            let x = side * (6.4 + luck(k) * 3.5);
            let z = -(n * 9.0 + luck(k + 50) * 4.0);
            let size = 3.0 + luck(k + 20) * 2.6;
            solid_can(#{ x: x, y: -2.6, z: z, w: size * 1.1, h: 2.2, top: 0.9, color: "rock", look: "stone" });
            solid_can(#{ x: x, y: -1.4, z: z, w: size * 1.12, h: 0.5, round: 0.22, color: "grass", look: "grass" });
            solid_can(#{ x: x, y: -0.5, z: z, w: 0.3, h: 1.6, color: "trunk", look: "wood" });
            solid_ball(#{ x: x, y: 0.9, z: z, w: 1.9, h: 1.6, color: "leaves", look: "grass" });
            solid_ball(#{ x: x + 0.6, y: 0.4, z: z + 0.3, size: 1.1, color: "leaves", look: "grass" });
        }
    }
}

fn road() {
    let first = (this.far / 2.0).to_int() - 4;
    for n in first..first + 32 {
        if n * 2.0 > this.end + 10.0 { break; }
        solid_block(#{ x: 0, y: -0.25, z: -n * 2.0, w: 5.0, h: 0.5, d: 2.0, color: if n % 2 == 0 { "road" } else { mix("road", "edge", 0.35) }, look: "stone" });
        for s in [-1, 1] { solid_block(#{ x: s * 2.62, y: 0.0, z: -n * 2.0, w: 0.3, h: 0.75, d: 1.9, color: "edge", look: "stone" }); }
    }
}

fn gate(t) {
    for s in [-1, 1] {
        let side = if s < 0 { t.left } else { t.right };
        let color = if side.op == "+" || side.op == "×" { "good" } else { "bad" };
        for p in [0.12, 2.36] { solid_can(#{ x: s * p, y: 1.0, z: -t.at, w: 0.2, h: 2.0, color: "post" }); }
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
    this.look();
    sky("sky", "haze");
    haze("haze", 28.0, 56.0);
    this.scenery();
    this.road();
    let seen = [];
    for t in this.things {
        if t.at > this.far + 50.0 { break; }
        seen.push(t);
        switch t.kind {
            "gate" => this.gate(t),
            "foes" => this.crowd(t.count, 0.0, t.at, "foe", 0.0, "angry", "foe"),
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
                    solid_can(#{ x: s * 2.2, y: 1.6, z: -t.at - 2.6, w: 1.3, h: 4.2, color: "edge", look: "stone" });
                    solid_can(#{ x: s * 2.2, y: 4.3, z: -t.at - 2.6, w: 1.6, h: 1.4, top: 0, color: "king" });
                }
                solid_block(#{ x: 0, y: 1.2, z: -t.at - 2.9, w: 4.2, h: 3.0, d: 0.7, color: "edge", look: "stone" });
                solid_goo(#{ name: "king", x: 0, y: 0, z: -t.at, w: 2.3 * part, h: 2.1 * part, color: "king", mood: "angry", wears: ["crown"] });
            }
        }
    }
    this.crowd(this.army, this.x, this.far, "goo", if this.phase == "won" { 0.0 } else { 180.0 }, if this.phase == "won" { "joy" } else { "happy" }, "goo");

    // (From far to near, so nearer words are on top)
    seen.reverse();
    for t in seen {
        if t.at < this.far - 0.5 { continue; }
        switch t.kind {
            "gate" => for s in [-1, 1] {
                let side = if s < 0 { t.left } else { t.right };
                let spot = on_screen(s * 1.24, 1.05, -t.at);
                if spot != () { let size = min(1.25 / spot.far, 0.16); text(side.op + side.by, spot.x, spot.y, size, "light"); }
            },
            "foes" => this.tag(t.count, 0.0, 2.0, t.at, "foe"),
            "king" => {
                let spot = on_screen(0, 2.9, -t.at);
                if spot != () { let size = limit(0.7 / spot.far, 0.03, 0.09); rect(spot.x - size * 1.5, spot.y - size * 0.7, size * 3.0, size * 1.4, size * 0.7, "king"); text("" + t.count, spot.x, spot.y, size, "light"); }
            }
            _ => ()
        }
    }
    if this.army > 0 { this.tag(this.army, this.x, 0.35, this.far - 2.0, "button"); }

    rect(0.03, 0.03, 0.27, 0.085, 0.042, "shade");
    text("Stage " + this.stage, 0.165, 0.073, 0.05, "light");
    rect(0.34, 0.052, 0.62, 0.042, 0.021, "shade");
    plain_rect(0.348, 0.06, 0.604 * limit(this.far * 1.0 / this.end, 0.0, 1.0), 0.026, "gold");
    if this.phase != "run" {
        rect(0.09, 0.42, 0.82, 0.56, 0.06, "shade");
        rect(0.11, 0.44, 0.78, 0.52, 0.05, "panel");
        let won = this.phase == "won";
        text(if won { "The king is beaten!" } else { "Not enough goo" }, 0.5, 0.53, 0.07, if won { "king" } else { "foe" });
        goo(#{ name: "cheer", x: 0.4, y: 0.59, size: 0.2, color: "goo", mood: if won { "joy" } else { "sad" } });
        rect(0.2, 0.82, 0.6, 0.12, 0.05, "button");
        text(if won { "Stage " + (this.stage + 1) } else { "Try this stage again" }, 0.5, 0.882, 0.052, "light");
    }
}
