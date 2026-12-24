// Goo Siege. Places are seen from the side, x to the right and y down, with the ground at 0. `things` are what physics()
// moves: #{ kind, x, y, w, h, ... }, where kind is "ground", "stone", "wood", "foe", or "shot" with its `ammo`.
// `ammo` is how many goos, spike balls, and boulders are left. A shot goes from the sling at 2.2, -2.2.

fn start(puzzle) {
    let game = #{ stage: 1, stars: [] };
    game.build();
    game
}

// What a castle is built from: hills [x, width, height], towers [x, floors, how high its foot is], walls [x, height, foot], and
// whether a bridge joins the first two towers. (See Levels in Fabric Creator Web)
fn make(plan) {
    let n = plan.number;
    let tall = plan.floors.round().to_int();
    let low = max(1, tall - 1 - random(2));
    let hills = [];
    let towers = [];
    let walls = [];
    let bridge = false;
    let left = random(2) == 0;
    let a = if left { tall } else { low };
    let b = if left { low } else { tall };
    switch plan.castle {
        "tower" => { towers = [[9.4 + random() * 1.6, tall, 0.0]]; if n > 2 { walls = [[7.0, 1.4, 0.0]]; } }
        "two" => { towers = [[8.7, a, 0.0], [12.1, b, 0.0]]; }
        "hill" => { hills = [[10.5, 7.4, plan.rise]]; towers = [[8.7, a, plan.rise], [12.1, b, plan.rise]]; }
        "steps" => { hills = [[12.3, 3.8, plan.rise]]; towers = [[8.5, tall, 0.0], [12.3, low, plan.rise]]; }
        "peak" => { hills = [[8.3, 3.8, plan.rise]]; towers = [[8.3, low, plan.rise], [12.2, tall, 0.0]]; }
        "bridge" => { let floors = max(1, tall - 1); towers = [[8.2, floors, 0.0], [12.0, floors, 0.0]]; bridge = true; }
        "wall" => { towers = [[10.0, tall, 0.0]]; walls = [[7.3, 2.0, 0.0], [12.7, 1.4, 0.0]]; }
        _ => { towers = [[5.9, 1, 0.0], [9.1, tall, 0.0], [12.3, 1, 0.0]]; }
    }
    #{ hills: hills, towers: towers, walls: walls, bridge: bridge }
}

fn build() {
    this.phase = "aim"; this.time = 0.0; this.left = 0.0; this.wait = 0.0; this.since = 0.0; this.quiet = 0.0; this.chosen = 0; this.angle = 38.0; this.power = 0.75; this.pull = (); this.shots = 0; this.keys = false; this.next_id = 1;
    let stage = this.stage;
    this.ammo = [if stage < 3 { 3 } else { 2 }, if stage < 3 { 0 } else { 1 }, if stage < 6 { 0 } else { 1 }];
    this.things = [fixed(7.0, 1.0, 40.0, 2.0)];
    let level = make_level(stage);
    for h in level.hills { this.things.push(fixed(h[0], -h[2] / 2, h[1], h[2])); }
    let tops = [];
    for t in level.towers { tops.push(this.tower(t[0], -t[2], t[1], !level.bridge)); }
    for w in level.walls { this.piece("stone", w[0], -w[2] - w[1] / 2, 0.7, w[1], false); }
    if level.bridge {
        // It lies across both towers, with room for somebody on it
        let a = level.towers[0][0];
        let b = level.towers[1][0];
        this.piece("wood", (a + b) / 2, tops[0] - 0.15, b - a + 2.6, 0.3, true);
        for x in [a - 0.9, b + 0.9] { this.piece("stone", x, tops[0] - 0.6, 0.6, 0.6, false); }
    }
    // Red goos, from the top down and never fewer than the towers
    let places = [];
    for i in 0..this.things.len() { if this.things[i].room == true { places.push(i); } }
    places = shuffled(places);
    let many = min(1 + (stage + 1) / 2, min(places.len(), 6));
    for i in 0..many { let t = this.things[places[i]]; this.foe(t.x, t.y - t.h / 2 - 0.46, i == 0 && stage % 5 == 0); }
    // Everything settles before anyone sees it
    for i in 0..60 { this.things = physics(this.things, 14.0, 0.02); }
    this.all = many;
}

fn fixed(x, y, w, h) { #{ kind: "ground", x: x, y: y, w: w, h: h, angle: 0.0, fixed: true, grip: 0.8 } }

fn foe(x, y, king) { let size = if king { 1.25 } else { 0.92 }; this.things.push(#{ kind: "foe", id: this.next_id, king: king, ball: true, size: size, x: x, y: y - (size - 0.92) / 2, angle: 0.0, vx: 0.0, vy: 0.0, spin: 0.0, grip: 0.9, bounce: 0.05, weight: 0.8, hp: if king { 2 } else { 1 } }); this.next_id += 1; }

fn piece(kind, x, y, w, h, room) { this.things.push(#{ kind: kind, id: this.next_id, x: x, y: y, w: w, h: h, angle: 0.0, vx: 0.0, vy: 0.0, spin: 0.0, grip: 0.8, bounce: 0.02, weight: if kind == "stone" { 1.8 } else { 0.8 }, room: room, look: random(3) }); this.next_id += 1; }

// Gives how high it reaches. One that's not `open` has a bridge on it, so all of those are the same height.
fn tower(x, base, floors, open) {
    this.things[0].room = false;
    let y = base;
    for f in 0..floors {
        let kind = if random() < 0.25 + min(this.stage * 0.03, 0.4) { "stone" } else { "wood" };
        if f == 0 && open && floors > 1 && random() < 0.35 {
            // A solid foot
            for k in 0..3 { this.piece("stone", x - 0.95 + k * 0.95, y - 0.45, 0.94, 0.9, false); }
            this.piece("wood", x, y - 1.05, 3.1, 0.3, true);
            y -= 1.2;
            continue;
        }
        let tall = if open { 1.5 + random(2) * 0.2 } else { 1.5 };
        for side in [-1, 1] { this.piece(kind, x + side * 1.15, y - tall / 2, 0.52, tall, false); }
        this.piece("wood", x, y - tall - 0.15, 3.1, 0.3, true);
        y -= tall + 0.3;
    }
    // Battlements
    if open { for side in [-1, 1] { this.piece("stone", x + side * 1.15, y - 0.3, 0.62, 0.6, false); } }
    y
}

/* ---- Aiming ---- */

fn sling() { [2.2, -2.3] }
fn speed() { 6.0 + this.power * 13.0 }

fn on_press(x, y) {
    if this.phase != "aim" { return false; }
    this.pull = [x, y]; this.keys = false; this.power = 0.0;
    true
}

fn on_move(x, y) {
    if this.pull == () || this.phase != "aim" { return true; }
    let dx = this.pull[0] - x;
    let dy = y - this.pull[1];
    let far = distance(0, 0, dx, dy);
    this.power = limit((far - 0.03) / 0.3, 0.0, 1.0);
    if far > 0.02 { this.angle = limit(atan(dy, dx).to_degrees(), -35.0, 88.0); }
    true
}

fn on_release(x, y) {
    if this.pull == () || this.phase != "aim" { return true; }
    this.pull = ();
    if this.power < 0.06 { this.power = 0.75; return true; }
    this.launch();
    true
}

fn on_key(key) {
    if key == "1" || key == "2" || key == "3" { return this.choose(parse_int(key) - 1); }
    if key == " " && this.phase == "aim" { if this.power < 0.05 { this.power = 0.75; } this.launch(); return true; }
    // (Held, they turn it a little each moment)
    this.phase == "aim" && (key == "ArrowUp" || key == "ArrowDown" || key == "ArrowLeft" || key == "ArrowRight")
}

fn choose(i) { if this.phase == "won" || this.phase == "lost" || this.ammo[i] == 0 { sound("tap"); return false; } this.chosen = i; sound("tap"); true }

fn launch() {
    let at = sling();
    let a = this.angle.to_radians();
    let i = this.chosen;
    this.ammo[i] -= 1; this.shots += 1;
    this.things.push(#{ kind: "shot", ammo: i, id: this.next_id, ball: true, size: [0.95, 0.85, 1.15][i], x: at[0], y: at[1], angle: 0.0, vx: cos(a) * this.speed(), vy: -sin(a) * this.speed(), spin: 200.0, grip: 0.5, bounce: 0.2, weight: [2.0, 1.4, 6.0][i], age: 0.0 });
    this.next_id += 1;
    this.phase = "fly"; this.since = 0.0; this.quiet = 0.0;
    sound("go");
    if this.ammo[i] == 0 { for k in 0..3 { if this.ammo[k] > 0 { this.chosen = k; break; } } }
}

fn left_over() { this.ammo[0] + this.ammo[1] + this.ammo[2] }

fn spots() {
    if this.phase == "won" || this.phase == "lost" {
        if this.wait > 0.0 { return []; }
        if this.phase == "lost" { return [#{ id: "again", x: 0.13, y: 0.86, w: 0.74, h: 0.12, label: "Try again" }]; }
        return [#{ id: "next", x: 0.52, y: 0.86, w: 0.35, h: 0.12, label: "Next stage" }, #{ id: "again", x: 0.13, y: 0.86, w: 0.35, h: 0.12, label: "Play this stage again" }];
    }
    let all = [];
    for i in 0..3 { if this.ammo[i] > 0 { all.push(#{ id: "a" + i, x: 0.05 + i * 0.31, y: 1.27, w: 0.28, h: 0.2, label: ["Goo", "Spike ball", "Boulder"][i] + ", " + this.ammo[i] + " left" }); } }
    if this.shots > 0 { all.push(#{ id: "again", x: 0.36, y: 0.035, w: 0.28, h: 0.075, label: "Start this stage again" }); }
    all
}

fn on_spot(id) {
    if id.starts_with("a") && id.len() == 2 { return this.choose(parse_int(id.sub_string(1))); }
    sound("tap");
    if id == "next" { this.stage += 1; }
    this.build();
    true
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    this.wait = max(this.wait - seconds, 0.0);
    this.time += seconds;
    if this.phase == "aim" {
        let by = min(seconds, 0.05);
        let up = (if held("ArrowUp") { 1 } else { 0 }) - (if held("ArrowDown") { 1 } else { 0 });
        let more = (if held("ArrowRight") { 1 } else { 0 }) - (if held("ArrowLeft") { 1 } else { 0 });
        if up != 0 || more != 0 { this.keys = true; this.angle = limit(this.angle + up * by * 40.0, -35.0, 88.0); this.power = limit(this.power + more * by * 0.6, 0.1, 1.0); }
        return true;
    }
    // Always in the same small steps, so a shot goes the same way on every device
    this.left = min(this.left + seconds, 0.1);
    while this.left >= 0.02 { this.left -= 0.02; if this.phase == "fly" || this.wait > 0.0 { this.step(); } }
    true
}

fn puff(x, y, color, many) { look(); let at = on_screen(x, -y, 0.0); if at != () { burst(at.x, at.y, color, many); } }

fn step() {
    let before = this.things;
    this.things = physics(before, 14.0, 0.02);
    this.since += 0.02;
    let fastest = 0.0;
    let gone = [];
    let boom = ();
    for i in 0..this.things.len() {
        let t = this.things[i];
        if t.fixed == true { continue; }
        let was = before[i];
        // How hard it was hit
        let hit = distance(t.vx, t.vy, was.vx, was.vy + 0.28);
        fastest = max(fastest, abs(t.vx) + abs(t.vy));
        if t.x > 17.0 || t.x < -4.0 { gone.push(i); if t.kind == "foe" { this.beat(t); } continue; }
        switch t.kind {
            "foe" => if hit > 3.4 { if t.hp > 1 { this.things[i].hp -= 1; this.puff(t.x, t.y, "king", 12); sound("thud"); } else { gone.push(i); this.beat(t); } },
            "wood" => if hit > 5.5 { gone.push(i); sound("crack"); this.puff(t.x, t.y, "wood", 14); },
            "stone" => if hit > 8.5 { gone.push(i); sound("smash"); this.puff(t.x, t.y, "stone", 16); },
            _ => {
                this.things[i].age += 0.02;
                if hit > 2.5 { sound("thud"); this.puff(t.x, t.y, ["hero", "spike", "dust"][t.ammo], 8); if t.ammo == 1 { boom = [t.x, t.y]; gone.push(i); } }
                if t.age > 5.0 { gone.push(i); this.puff(t.x, t.y, ["hero", "spike", "dust"][t.ammo], 12); }
            }
        }
    }
    if boom != () {
        // A spike ball throws everything around it outward, and breaks what's closest
        sound("boom"); shake(0.6); this.puff(boom[0], boom[1], "fire", 34); this.puff(boom[0], boom[1], "spike", 20);
        for i in 0..this.things.len() {
            let t = this.things[i];
            if t.fixed == true || gone.contains(i) { continue; }
            let far = distance(t.x, t.y, boom[0], boom[1]);
            if far > 3.0 { continue; }
            if far < 1.7 && t.kind != "shot" { gone.push(i); if t.kind == "foe" { this.beat(t); } else { this.puff(t.x, t.y, t.kind, 10); } continue; }
            this.things[i].vx += (t.x - boom[0]) / far * (3.4 - far) * 3.5;
            this.things[i].vy += (t.y - boom[1]) / far * (3.4 - far) * 3.5 - 1.5;
        }
    }
    gone.sort();
    gone.reverse();
    for i in gone { this.things.remove(i); }
    let foes = 0;
    for t in this.things { if t.kind == "foe" { foes += 1; } }
    this.foes = foes;
    if this.phase != "fly" { return; }
    this.quiet = if fastest < 0.5 { this.quiet + 0.02 } else { 0.0 };
    if foes == 0 {
        this.phase = "won"; this.wait = 1.1;
        while this.stars.len() < this.stage { this.stars.push(0); }
        this.stars[this.stage - 1] = max(this.stars[this.stage - 1], this.earned());
        sound("win");
        for k in 0..4 { burst(0.2 + k * 0.2, 0.4, ["hero", "star", "foe", "spike"][k], 20); }
    } else if this.quiet > 0.4 || this.since > 6.0 {
        let i = 0;
        while i < this.things.len() { if this.things[i].kind == "shot" { this.things.remove(i); } else { i += 1; } }
        if this.left_over() == 0 { this.phase = "lost"; this.wait = 0.5; sound("lose"); } else { this.phase = "aim"; }
    }
}

fn beat(t) { sound("pop"); this.puff(t.x, t.y, if t.king { "king" } else { "foe" }, 22); look(); let at = on_screen(t.x, -t.y, 0.0); if at != () { rise("Pop!", limit(at.x, 0.1, 0.9), at.y - 0.05, 0.06, "light"); } }

fn earned() { let left = this.left_over(); if left >= 2 { 3 } else if left == 1 { 2 } else { 1 } }
fn finished() { false }
fn count() { let n = 0; for t in this.things { if t.kind == "foe" { n += 1; } } n }
fn status() { "Stage " + this.stage + ". " + this.count() + " red goos left, " + this.left_over() + " shots left" }

/* ---- Drawing ---- */

fn look() { camera(7.0, 8.6, 26.0, 7.0, 5.5, 0.0, 30); }

fn draw() {
    look();
    sky("sky", "low");
    solid_block(#{ x: 7, y: -4.0, z: -4, w: 60, h: 8, d: 14, color: "grass", look: "grass" });
    for i in 0..7 { solid_ball(#{ x: -8 + i * 5.2, y: -1.5, z: -16 - (i % 2) * 5, w: 11, h: 7 + (i * 3 % 4) * 1.7, d: 6, color: if i % 2 == 0 { "hill" } else { "far" }, look: "grass" }); }
    for i in 0..10 {
        let x = -3.5 + i * 2.2 + (i % 3) * 0.5;
        let z = -6.5 - (i * 5 % 4);
        solid_can(#{ x: x, y: 0.7, z: z, w: 0.4, h: 1.5, color: "trunk", look: "wood" });
        solid_ball(#{ x: x, y: 2.3, z: z, w: 2.1, h: 2.2 + (i % 3) * 0.4, color: "leaves", look: "grass" });
    }
    for i in 0..9 { let x = -1.0 + i * 1.9; solid_ball(#{ x: x, y: 0.05, z: 2.2 - (i % 3) * 0.3, w: 0.5 + (i % 2) * 0.4, h: 0.4, color: if i % 3 == 0 { "rock" } else { "leaves" }, look: if i % 3 == 0 { "stone" } else { "grass" } }); }
    this.draw_sling();
    let top = ();
    for t in this.things {
        let x = t.x;
        let y = -t.y;
        switch t.kind {
            "ground" => if t.y < 0.0 { solid_block(#{ x: x, y: y, z: -0.6, w: t.w, h: t.h, d: 3.6, color: "stone", look: "stone" }); solid_block(#{ x: x, y: y + t.h / 2 - 0.06, z: -0.6, w: t.w + 0.1, h: 0.16, d: 3.7, color: "grass", look: "grass" }); },
            "stone" => solid_block(#{ x: x, y: y, z: 0, w: t.w, h: t.h, d: if t.w > t.h * 2 { 1.7 } else { 1.3 }, round: 0.05, roll: t.angle, color: mix("stone", "ink", t.look * 0.05), look: "stone" }),
            "wood" => solid_block(#{ x: x, y: y, z: 0, w: t.w, h: t.h, d: if t.w > t.h * 2 { 1.7 } else { 0.9 }, round: 0.04, roll: t.angle, color: mix("wood", "dark", t.look * 0.14), look: "wood" }),
            "foe" => {
                let s = t.size * 1.06;
                solid_goo(#{ name: "foe" + t.id, x: x, y: y - t.size / 2, z: 0.1, w: s, h: s, color: if t.king { "king" } else { "foe" }, turn: -18, mood: if this.phase == "fly" { "surprised" } else { "angry" }, eyes: "slits", wears: if t.king { ["crown"] } else { [] } });
            }
            _ => this.draw_shot(t.ammo, x, y, t.size, t.angle, "s" + t.id)
        }
    }
    if this.phase == "aim" { this.dots(); }
    this.over();
}

fn draw_shot(ammo, x, y, size, angle, name) {
    switch ammo {
        0 => solid_goo(#{ name: name, x: x, y: y - size / 2, z: 0.1, w: size, h: size, color: "hero", turn: 40, foot: 0, mood: "joy" }),
        1 => { solid_ball(#{ x: x, y: y, z: 0.1, size: size * 0.8, color: "spike", look: "jelly" }); for k in 0..8 { let a = (k * 45.0 + angle).to_radians(); solid_can(#{ x: x + sin(a) * size * 0.44, y: y + cos(a) * size * 0.44, z: 0.1, w: size * 0.24, h: size * 0.3, top: 0, roll: k * 45.0 + angle, color: "spike" }); } }
        _ => solid_ball(#{ x: x, y: y, z: 0.1, size: size, roll: angle, color: "rock", look: "stone" })
    }
}

// Where a pulled shot sits: back from the sling, the way it's pulled
fn held_at() {
    let a = this.angle.to_radians();
    let far = if this.phase == "aim" { 0.25 + this.power * 1.5 } else { 0.0 };
    [sling()[0] - cos(a) * far, -sling()[1] - sin(a) * far]
}

fn bar(x1, y1, z1, x2, y2, z2, wide, color, look) {
    let long = distance(x1, y1, x2, y2);
    if long < 0.02 { return; }
    solid_block(#{ x: (x1 + x2) / 2, y: (y1 + y2) / 2, z: (z1 + z2) / 2, w: wide, h: long + wide * 0.5, d: wide, round: wide * 0.2, roll: atan(x2 - x1, y2 - y1).to_degrees(), color: color, look: look });
}

fn draw_sling() {
    let x = sling()[0];
    bar(x, 0.0, 0.0, x, 1.3, 0.0, 0.42, "dark", "wood");
    for z in [-0.55, 0.55] { bar(x, 1.15, z * 0.5, x + 0.1, 2.75, z, 0.28, "dark", "wood"); }
    solid_block(#{ x: x, y: 1.25, z: 0, w: 0.5, h: 0.4, d: 0.9, round: 0.08, color: "wood", look: "wood" });
    if this.phase == "aim" {
        let h = this.held_at();
        bar(x + 0.1, 2.6, -0.5, h[0] - 0.2, h[1], -0.2, 0.12, "band", "plain");
        this.draw_shot(this.chosen, h[0], h[1], [0.95, 0.85, 1.15][this.chosen], 0.0, "held" + this.shots);
        bar(x + 0.1, 2.6, 0.5, h[0] - 0.2, h[1], 0.35, 0.12, "band", "plain");
    } else { bar(x + 0.1, 2.6, 0.5, x + 0.1, 2.2, 0.0, 0.12, "band", "plain"); }
    // Those that wait their turn
    let n = 0;
    for i in 0..3 { for k in 0..this.ammo[i] - (if this.phase == "aim" && i == this.chosen { 1 } else { 0 }) { if n < 4 { this.draw_shot(i, 0.9 - n * 0.85 + (if n > 1 { 1.4 } else { 0.0 }), 0.42 , 0.72, 0.0, "w" + i + "-" + k); } n += 1; } }
}

fn dots() {
    let a = this.angle.to_radians();
    let v = this.speed();
    for i in 1..13 {
        let t = i * 0.085;
        let x = sling()[0] + cos(a) * v * t;
        let y = -sling()[1] + sin(a) * v * t - 7.0 * t * t;
        if y < 0.0 { break; }
        solid_ball(#{ x: x, y: y, z: 0.1, size: 0.26 - i * 0.011, color: "dot", look: "glow" });
    }
}

fn over() {
    rect(0.03, 0.03, 0.27, 0.085, 0.042, "shade");
    text("Stage " + this.stage, 0.165, 0.073, 0.05, "light");
    rect(0.71, 0.03, 0.26, 0.085, 0.042, "shade");
    let now = if this.phase == "aim" || this.phase == "fly" { min(this.left_over(), 3) } else if this.phase == "won" { this.earned() } else { 0 };
    for i in 0..3 { picture("star", 0.727 + i * 0.076, 0.037, 0.07, 0.07, if i < now { "star" } else { "ink" }); }
    if this.shots > 0 && (this.phase == "aim" || this.phase == "fly") { rect(0.36, 0.035, 0.28, 0.075, 0.035, "button"); text("Try again", 0.5, 0.074, 0.04, "light"); }
    for i in 0..3 {
        let x = 0.05 + i * 0.31;
        let there = this.ammo[i] > 0;
        rect(x, 1.27, 0.28, 0.2, 0.045, if this.chosen == i && there { "chosen" } else { "shade" });
        rect(x + 0.01, 1.28, 0.26, 0.18, 0.038, if there { "button" } else { "shade" });
        switch i {
            0 => goo(#{ name: "button", x: x + 0.035, y: 1.31, size: 0.12, color: "hero", mood: "happy" }),
            1 => { for k in 0..8 { let a = k * 0.7854; line(x + 0.095, 1.37, x + 0.095 + sin(a) * 0.062, 1.37 + cos(a) * 0.062, 0.016, "spike"); } oval(x + 0.05, 1.325, 0.09, 0.09, "spike"); }
            _ => oval(x + 0.035, 1.31, 0.12, 0.12, "rock")
        }
        text("" + this.ammo[i], x + 0.21, 1.373, 0.08, if there { "light" } else { "faint" });
    }
    if this.phase == "aim" && this.shots == 0 && this.stage == 1 && this.pull == () { rect(0.17, 0.62, 0.66, 0.09, 0.045, "shade"); text("Pull back, and let go", 0.5, 0.666, 0.052, "light"); }
    if (this.phase == "won" || this.phase == "lost") && this.wait <= 0.0 {
        let won = this.phase == "won";
        rect(0.07, 0.42, 0.86, 0.6, 0.06, "shade");
        rect(0.09, 0.44, 0.82, 0.56, 0.05, "panel");
        text(if won { "The castle is yours!" } else { "Out of shots" }, 0.5, 0.53, 0.068, if won { "button" } else { "bad" });
        if won { for i in 0..3 { let g = grow("star" + this.stage + i); picture("star", 0.5 + (i - 1) * 0.2 - 0.09 * g, 0.7 - 0.09 * g, 0.18 * g, 0.18 * g, if i < now { "star" } else { "faint" }); } }
        else { goo(#{ name: "cheer", x: 0.4, y: 0.6, size: 0.2, color: "hero", mood: "sad" }); }
        if won {
            rect(0.13, 0.86, 0.35, 0.12, 0.045, "button"); text("Again", 0.305, 0.92, 0.048, "light");
            rect(0.52, 0.86, 0.35, 0.12, 0.045, "button"); text("Next", 0.695, 0.92, 0.048, "light");
        } else { rect(0.13, 0.86, 0.74, 0.12, 0.045, "button"); text("Try again", 0.5, 0.92, 0.052, "light"); }
    }
}
