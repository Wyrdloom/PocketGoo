// Goo Outpost. The keep is at 0, 0. `sites` are where things are built, each with its `kind`, `level`, and what's been `paid`.
// `nodes` are the trees and rocks with how much is `left` in them. By day `clock` runs down, and by night `coming` are the red
// goos still to come and `foes` those that are here. `dawn` keeps the day's start, to go back to when the keep falls.

fn start(puzzle) {
    let game = #{ post: 1 };
    game.build();
    game
}

fn build() {
    this.phase = "day"; this.day = 1; this.time = 0.0; this.wait = 0.0; this.clock = setting("day") * 1.0 + 8.0; this.wood = 0; this.stone = 0;
    this.x = 0.0; this.z = 5.4; this.way = 0.0; this.stick = (); this.pull = [0.0, 0.0]; this.dizzy = 0.0; this.work = 0.0; this.fire = 0.0; this.stood = 0.0; this.next_id = 1;
    this.foes = []; this.shots = []; this.coming = []; this.beaten = 0; this.hp = 22;
    this.sites = [#{ kind: "keep", x: 0.0, z: 1.9, level: 1, paid: [0, 0], load: 0.0 }];
    for i in 0..6 { let a = (i * 60 + 30) * 0.0174533; this.sites.push(#{ kind: "tower", x: round2(sin(a) * 4.3), z: round2(cos(a) * 4.3), level: 0, paid: [0, 0], load: 0.0 }); }
    this.sites.push(#{ kind: "hut", x: -2.7, z: 0.0, level: 0, paid: [0, 0], load: 0.0 });
    this.sites.push(#{ kind: "quarry", x: 2.7, z: 0.0, level: 0, paid: [0, 0], load: 0.0 });
    // Trees on one side and rocks on the other, turned a different way at each outpost
    this.nodes = [];
    let turned = if this.post == 1 { 0.6 } else { random() * 6.28 };
    for g in 0..4 {
        for k in 0..4 {
            let a = turned + g * 1.5708 + (k % 2) * 0.24 + random() * 0.1;
            let out = 6.9 + (k / 2) * 1.35 + random() * 0.4;
            this.nodes.push(#{ kind: if g % 2 == 0 { "tree" } else { "rock" }, x: round2(sin(a) * out), z: round2(cos(a) * out), left: 8, back: 0.0, look: random(3) });
        }
    }
    this.plan();
    this.keep_dawn();
}

fn round2(n) { (n * 100.0).round() / 100.0 }

fn keep_dawn() { this.dawn = #{ sites: this.sites, nodes: this.nodes, wood: this.wood, stone: this.stone, plan: this.sides, wave: this.wave }; }

// Which goos come tonight, and from where
fn plan() {
    let n = 3 + this.day * 2 + min(this.post, 6);
    this.sides = []; this.wave = [];
    let many = min(1 + this.day / 3, 4);
    let first = random(8);
    for i in 0..many { this.sides.push((first + i * 3) % 8 * 45); }
    for i in 0..n {
        let kind = if this.day > 3 && i % 5 == 4 { "big" } else if this.day > 1 && i % 3 == 2 { "quick" } else { "foe" };
        this.wave.push(#{ kind: kind, at: 0.4 + i * max(1.5 - this.day * 0.08, 0.6), side: this.sides[i % many] });
    }
    if this.day % 5 == 0 { this.wave.push(#{ kind: "king", at: n * 0.8, side: this.sides[0] }); }
}

fn cost(site) {
    let l = site.level;
    if l >= most(site.kind) { return (); }
    switch site.kind {
        "keep" => [10 + l * 12, 14 + l * 16],
        "tower" => [[10, 0], [12, 10], [20, 22], [32, 38]][l],
        "hut" => [[14, 0], [18, 10], [26, 22]][l],
        _ => [[16, 4], [22, 12], [30, 26]][l]
    }
}
fn most(kind) { switch kind { "keep" => 5, "tower" => 4, _ => 3 } }
fn full() { 14 + this.sites[0].level * 8 }
fn named(kind) { switch kind { "keep" => "Keep", "tower" => "Tower", "hut" => "Lumber hut", _ => "Quarry" } }

/* ---- Steering ---- */

fn playing() { this.phase == "day" || this.phase == "night" }

fn on_press(x, y) { if !this.playing() { return false; } this.stick = [x, y]; this.pull = [0.0, 0.0]; true }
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

fn spots() {
    if this.phase == "day" { return [#{ id: "defend", x: 0.32, y: 1.4, w: 0.36, h: 0.115, label: "Defend now" }]; }
    if this.phase == "night" || this.wait > 0.0 { return []; }
    [#{ id: "on", x: 0.2, y: 0.9, w: 0.6, h: 0.13, label: if this.phase == "won" { "Outpost " + (this.post + 1) } else { "Try this day again" } }]
}

fn on_key(key) { if key == " " && this.phase == "day" { this.on_spot("defend") } else { false } }

fn on_spot(id) {
    if id == "defend" {
        let more = (this.clock / 3.0).floor().to_int();
        if more > 0 { this.wood += more; this.stone += more / 2; rise("+" + more + " wood", 0.5, 1.3, 0.06, "light"); }
        this.dusk();
        return true;
    }
    sound("tap");
    if this.phase == "won" { this.post += 1; this.build(); return true; }
    let d = this.dawn;
    this.sites = d.sites; this.nodes = d.nodes; this.wood = d.wood; this.stone = d.stone; this.sides = d.plan; this.wave = d.wave;
    this.foes = []; this.shots = []; this.coming = []; this.x = 0.0; this.z = 5.4; this.dizzy = 0.0;
    // (Whatever was cut comes back with the morning)
    for i in 0..this.nodes.len() { this.nodes[i].left = 8; this.nodes[i].back = 0.0; }
    this.hp = this.full(); this.clock = setting("day") + 6.0; this.phase = "day";
    true
}

fn dusk() { this.phase = "night"; this.coming = this.wave; this.night = 0.0; sound("night"); rise("Night " + this.day, 0.5, 0.42, 0.11, "light"); }

/* ---- Each moment ---- */

fn on_frame(seconds) {
    seconds = min(seconds, 0.05);
    this.wait = max(this.wait - seconds, 0.0);
    this.time += seconds;
    if !this.playing() { return true; }
    this.walk(seconds);
    this.gather(seconds);
    this.pay(seconds);
    this.huts(seconds);
    this.fly(seconds);
    if this.phase == "day" {
        this.clock -= seconds;
        if this.clock <= 0.0 { this.dusk(); }
    } else {
        this.night += seconds;
        while this.coming.len() > 0 && this.coming[0].at <= this.night { this.arrive(this.coming[0]); this.coming.remove(0); }
        this.march(seconds);
        this.guard(seconds);
        if this.phase == "night" && this.coming.len() == 0 && this.foes.len() == 0 { this.morning(); }
    }
    true
}

fn morning() {
    if this.day >= setting("nights") { this.phase = "won"; this.wait = 1.2; this.stick = (); this.pull = [0.0, 0.0]; sound("win"); for k in 0..4 { burst(0.2 + k * 0.2, 0.4, ["hero", "gold", "flag", "good"][k], 24); } return; }
    this.day += 1; this.phase = "day"; this.clock = setting("day") * 1.0; this.shots = [];
    this.hp = this.full();
    sound("dawn"); rise("Day " + this.day, 0.5, 0.42, 0.11, "light");
    this.plan();
    this.keep_dawn();
}

fn walk(seconds) {
    this.dizzy = max(this.dizzy - seconds, 0.0);
    this.stood += seconds;
    if this.dizzy > 0.0 { return; }
    let dx = this.pull[0];
    let dz = this.pull[1];
    if held("ArrowLeft") || held("a") { dx -= 1.0; }
    if held("ArrowRight") || held("d") { dx += 1.0; }
    if held("ArrowUp") || held("w") { dz -= 1.0; }
    if held("ArrowDown") || held("s") { dz += 1.0; }
    let far = distance(0, 0, dx, dz);
    if far < 0.15 { return; }
    if far > 1.0 { dx /= far; dz /= far; }
    this.stood = 0.0;
    this.way = atan(dx, dz).to_degrees();
    let x = this.x + dx * 4.0 * seconds;
    let z = this.z + dz * 4.0 * seconds;
    let out = distance(x, z, 0.0, 0.0);
    if out > 9.6 { x *= 9.6 / out; z *= 9.6 / out; }
    // Around the keep and the towers
    if distance(x, z, 0.0, 0.0) < 1.3 { let d = max(distance(x, z, 0.0, 0.0), 0.05); x *= 1.3 / d; z *= 1.3 / d; }
    this.x = x; this.z = z;
}

fn gather(seconds) {
    this.work = max(this.work - seconds, 0.0);
    for i in 0..this.nodes.len() {
        let n = this.nodes[i];
        if n.left == 0 { if n.back < this.time { this.nodes[i].left = 8; } continue; }
        if this.work > 0.0 || this.dizzy > 0.0 || abs(n.x - this.x) > 1.5 || distance(n.x, n.z, this.x, this.z) > 1.45 { continue; }
        this.work = 0.3;
        this.nodes[i].left -= 1;
        if n.left == 1 { this.nodes[i].back = this.time + 16.0; }
        if n.kind == "tree" { this.wood += 1; sound("chop"); } else { this.stone += 1; sound("mine"); }
        this.look();
        let at = on_screen(n.x, 1.0, n.z);
        if at != () { burst(at.x, at.y, if n.kind == "tree" { "leaves" } else { "rock2" }, 6); rise("+1", at.x, at.y - 0.05, 0.045, "light"); }
    }
}

// The site you stand by, or -1
fn beside() { for i in 0..this.sites.len() { let s = this.sites[i]; let p = ring_of(s); if distance(p[0], p[1], this.x, this.z) < 0.85 { return i; } } -1 }

// The ring to stand on is on the outer side of a tower, and in front of the others
fn ring_of(s) { switch s.kind { "keep" => [0.0, 2.3], "tower" => [s.x * 0.76, s.z * 0.76], _ => [s.x, s.z + 1.15] } }

fn pay(seconds) {
    let i = this.beside();
    if i < 0 || this.stood < 0.2 || this.dizzy > 0.0 { return; }
    let s = this.sites[i];
    let c = cost(s);
    if c == () { return; }
    let a = c[0] - s.paid[0];
    let b = c[1] - s.paid[1];
    if a > 0 && this.wood > 0 { this.wood -= 1; this.sites[i].paid[0] += 1; a -= 1; sound("pay"); }
    if b > 0 && this.stone > 0 { this.stone -= 1; this.sites[i].paid[1] += 1; b -= 1; sound("pay"); }
    if a > 0 || b > 0 { return; }
    this.sites[i].level += 1;
    this.sites[i].paid = [0, 0];
    this.stood = -0.6;
    if s.kind == "keep" { this.hp += 8; }
    sound("build");
    this.look();
    let at = on_screen(s.x, 1.0, if s.kind == "keep" { 0.0 } else { s.z });
    if at != () { burst(at.x, at.y, "gold", 26); rise(if s.level == 0 { "Built!" } else { "Level " + (s.level + 1) }, limit(at.x, 0.2, 0.8), at.y - 0.12, 0.07, "gold"); }
}

fn huts(seconds) {
    for i in 7..9 {
        let s = this.sites[i];
        if s.level == 0 { continue; }
        this.sites[i].load += seconds * (0.14 + s.level * 0.16);
        if this.sites[i].load >= 1.0 { this.sites[i].load -= 1.0; if s.kind == "hut" { this.wood += 1; } else { this.stone += 1; } }
    }
}

fn arrive(c) {
    let a = (c.side + random() * 24.0 - 12.0) * 0.0174533;
    let hp = (2.0 + this.day * 0.75 + (this.post - 1) * 1.2) * (switch c.kind { "quick" => 0.7, "big" => 3.0, "king" => 14.0, _ => 1.0 });
    this.foes.push(#{ id: this.next_id, kind: c.kind, x: sin(a) * 13.0, z: cos(a) * 13.0, hp: hp, most: hp, hurt: 0.0, hit: 0.6 });
    this.next_id += 1;
}

fn pace(kind) { switch kind { "quick" => 1.75, "big" => 0.85, "king" => 0.7, _ => 1.15 } }
fn wide(kind) { switch kind { "quick" => 0.62, "big" => 1.15, "king" => 1.75, _ => 0.8 } }

fn march(seconds) {
    let i = 0;
    while i < this.foes.len() {
        let f = this.foes[i];
        let out = distance(f.x, f.z, 0.0, 0.0);
        this.foes[i].hurt = max(f.hurt - seconds, 0.0);
        let stop = 1.45 + wide(f.kind) * 0.4;
        if out > stop {
            let by = pace(f.kind) * seconds / out;
            // They spread out around the keep as they get close
            let turn = if out < 4.0 { (if f.id % 2 == 0 { 0.35 } else { -0.35 }) * seconds } else { 0.0 };
            this.foes[i].x += -f.x * by + f.z * turn;
            this.foes[i].z += -f.z * by - f.x * turn;
        } else {
            this.foes[i].hit -= seconds;
            if this.foes[i].hit <= 0.0 {
                this.foes[i].hit = 1.1;
                this.hp -= switch f.kind { "big" => 3, "king" => 6, _ => 1 };
                sound("hurt"); shake(0.35);
                if this.hp <= 0 { this.hp = 0; this.phase = "lost"; this.wait = 1.0; this.stick = (); this.pull = [0.0, 0.0]; sound("lose"); return; }
            }
        }
        if this.dizzy <= 0.0 && distance(f.x, f.z, this.x, this.z) < 0.4 + wide(f.kind) * 0.45 { this.dizzy = 1.3; sound("hurt"); let d = max(distance(this.x, this.z, f.x, f.z), 0.1); this.x += (this.x - f.x) / d * 1.1; this.z += (this.z - f.z) / d * 1.1; }
        i += 1;
    }
}

fn closest(x, z, reach) {
    let best = reach;
    let found = ();
    for f in this.foes { if abs(f.x - x) > best { continue; } let far = distance(f.x, f.z, x, z); if far < best { best = far; found = f; } }
    found
}

fn shoot(x, y, z, f, power) { if this.shots.len() > 40 { return; } let far = max(distance(x, z, f.x, f.z), 0.1); this.shots.push(#{ x: x, y: y, z: z, to: f.id, power: power, age: 0.0 }); sound("shoot"); }

fn guard(seconds) {
    this.fire = max(this.fire - seconds, 0.0);
    if this.fire <= 0.0 && this.dizzy <= 0.0 { let f = this.closest(this.x, this.z, 4.6); if f != () { this.fire = 0.6; this.way = atan(f.x - this.x, f.z - this.z).to_degrees(); this.shoot(this.x, 0.5, this.z, f, 0.8 + this.sites[0].level * 0.4); } }
    for i in 1..7 {
        let s = this.sites[i];
        if s.level == 0 { continue; }
        this.sites[i].load = max(s.load - seconds, 0.0);
        if this.sites[i].load > 0.0 { continue; }
        let f = this.closest(s.x, s.z, 4.6 + s.level * 0.5);
        if f != () { this.sites[i].load = 1.05 - s.level * 0.11; this.shoot(s.x, 1.6 + s.level * 0.12, s.z, f, 0.5 + s.level * 0.7); }
    }
}

// Shots follow whoever they were meant for
fn fly(seconds) {
    let i = 0;
    while i < this.shots.len() {
        let s = this.shots[i];
        let k = -1;
        for j in 0..this.foes.len() { if this.foes[j].id == s.to { k = j; break; } }
        if k < 0 { this.shots.remove(i); continue; }
        let f = this.foes[k];
        let far = distance(s.x, s.z, f.x, f.z);
        let by = 13.0 * seconds;
        if far <= by + 0.25 {
            this.shots.remove(i);
            this.foes[k].hp -= s.power;
            this.foes[k].hurt = 0.14;
            if this.foes[k].hp <= 0.0 {
                this.foes.remove(k);
                this.beaten += 1;
                sound("pop");
                this.look();
                let at = on_screen(f.x, 0.5, f.z);
                if at != () { burst(at.x, at.y, f.kind, if f.kind == "king" { 50 } else { 14 }); }
            }
            continue;
        }
        this.shots[i].x += (f.x - s.x) / far * by;
        this.shots[i].z += (f.z - s.z) / far * by;
        this.shots[i].y += (0.45 - s.y) * min(by / far, 1.0);
        i += 1;
    }
}

fn finished() { false }
fn status() { "Outpost " + this.post + ", " + (if this.phase == "night" { "night " } else { "day " }) + this.day + ". " + this.wood + " wood, " + this.stone + " stone, keep " + this.hp + " of " + this.full() }

/* ---- Drawing ---- */

fn look() { let x = this.x * 0.62; let z = this.z * 0.75; camera(x, 11.2, z + 9.2, x, 0.0, z - 0.2, 47); }

fn draw() {
    this.look();
    let dark = this.phase == "night" || this.phase == "lost";
    sky(if dark { "dusk" } else { "sky" }, if dark { "dusklow" } else { "low" });
    haze(if dark { "dusklow" } else { "low" }, 22.0, 42.0);
    solid_block(#{ x: 0, y: -0.5, z: 0, w: 80, h: 1, d: 80, color: if dark { "nightgrass" } else { "grass" }, look: "grass" });
    solid_can(#{ x: 0, y: 0.0, z: 0, w: 11.6, h: 0.06, color: mix("path", "grass", if dark { 0.75 } else { 0.55 }), look: "grass" });
    solid_can(#{ x: 0, y: 0.02, z: 0, w: 5.4, h: 0.06, color: mix("path", "wall2", if dark { 0.5 } else { 0.1 }), look: "stone" });
    this.scenery();
    for n in this.nodes { this.draw_node(n); }
    for i in 0..this.sites.len() { this.draw_site(i); }
    for f in this.foes {
        let s = wide(f.kind);
        solid_goo(#{ name: "f" + f.id, x: f.x, y: 0, z: f.z, w: s, h: s * 0.95, color: if f.hurt > 0.0 { mix(f.kind, "light", 0.6) } else { f.kind }, turn: atan(-f.x, -f.z).to_degrees(), mood: "angry", eyes: if f.kind == "quick" { "one" } else { "slits" }, wears: switch f.kind { "big" => ["horns"], "king" => ["crown", "cape"], _ => [] } });
        if f.hp < f.most && f.kind != "foe" { solid_block(#{ x: f.x, y: s + 0.35, z: f.z, w: 0.9 * f.hp / f.most, h: 0.1, d: 0.06, color: "bad", look: "glow" }); }
    }
    for s in this.shots { solid_ball(#{ x: s.x, y: s.y, z: s.z, size: 0.26, color: "shot", look: "glow" }); }
    solid_goo(#{ name: "hero", x: this.x, y: 0, z: this.z, w: 0.9, h: 0.9, color: "hero", turn: this.way, mood: if this.dizzy > 0.0 { "dizzy" } else if this.phase == "won" { "joy" } else if this.phase == "lost" { "sad" } else if dark { "angry" } else { "happy" }, wears: ["helmet"] + (if this.phase == "day" { ["pickaxe"] } else { [] }) });
    this.over();
}

fn draw_node(n) {
    if abs(n.x - this.x * 0.62) > 11.0 { return; }
    let part = n.left / 8.0;
    if n.kind == "tree" {
        if n.left == 0 { solid_can(#{ x: n.x, y: 0.15, z: n.z, w: 0.5, h: 0.32, color: "trunk", look: "wood" }); return; }
        let s = 0.7 + part * 0.3;
        solid_can(#{ x: n.x, y: 0.55, z: n.z, w: 0.42, h: 1.2, color: "trunk", look: "wood" });
        solid_ball(#{ x: n.x, y: 1.75, z: n.z, w: 1.9 * s, h: 1.7 * s, color: if n.look == 0 { "leaves" } else { "leaves2" }, look: "grass" });
        solid_ball(#{ x: n.x + 0.3, y: 2.3, z: n.z + 0.1, w: 1.2 * s, h: 1.1 * s, color: "leaves2", look: "grass" });
    } else {
        let s = 0.45 + part * 0.55;
        solid_ball(#{ x: n.x, y: 0.25 * s, z: n.z, w: 1.7 * s, h: 1.5 * s, d: 1.4 * s, turn: n.look * 60, color: "rock", look: "stone" });
        if n.left > 3 { solid_ball(#{ x: n.x + 0.62, y: 0.12, z: n.z + 0.35, w: 0.85, h: 0.75, d: 0.75, color: "rock2", look: "stone" }); }
    }
}

fn draw_site(i) {
    let s = this.sites[i];
    let x = s.x;
    let z = s.z;
    switch s.kind {
        "keep" => {
            let up = s.level * 0.12;
            solid_can(#{ x: 0, y: 0.75 + up / 2, z: 0, w: 2.2, h: 1.5 + up, top: 0.92, color: "wall", look: "stone" });
            solid_can(#{ x: 0, y: 1.55 + up, z: 0, w: 2.4, h: 0.24, color: "wall2", look: "stone" });
            for k in 0..8 { let a = k * 0.7854; solid_block(#{ x: sin(a) * 1.05, y: 1.8 + up, z: cos(a) * 1.05, w: 0.4, h: 0.36, d: 0.24, turn: k * 45, color: "wall", look: "stone" }); }
            solid_block(#{ x: 0, y: 0.45, z: 1.06, w: 0.7, h: 0.9, d: 0.14, round: 0.1, color: "dark", look: "wood" });
            solid_ball(#{ x: 0, y: 1.75 + up, z: 0, w: 1.6, h: 1.1, color: "roof" });
            solid_can(#{ x: 0, y: 2.7 + up, z: 0, w: 0.09, h: 1.1, color: "light" });
            for k in 0..3 { solid_block(#{ x: 0.17 + k * 0.24, y: 3.0 + up + sin(this.time * 5.0 - k) * 0.03 * k, z: 0, w: 0.26, h: 0.42, d: 0.05, color: "flag" }); }
        }
        "tower" => if s.level > 0 {
            let h = 1.0 + s.level * 0.14;
            solid_can(#{ x: x, y: h / 2, z: z, w: 1.25, h: h, top: 0.86, color: "wall", look: "stone" });
            solid_can(#{ x: x, y: h + 0.05, z: z, w: 1.32, h: 0.2, color: if s.level > 2 { "roof" } else { "wall2" }, look: "stone" });
            for k in 0..6 { let a = k * 1.0472; solid_block(#{ x: x + sin(a) * 0.56, y: h + 0.26, z: z + cos(a) * 0.56, w: 0.28, h: 0.24, d: 0.16, turn: k * 60, color: "wall", look: "stone" }); }
            solid_goo(#{ name: "guard" + i, x: x, y: h + 0.14, z: z, w: 0.72, h: 0.72, color: "hero", turn: atan(x, z).to_degrees(), mood: if this.phase == "night" { "angry" } else { "happy" }, wears: [["helmet"], ["helmet"], ["helmet", "scarf"], ["crown", "scarf"]][s.level - 1] });
        },
        "hut" => if s.level > 0 {
            solid_block(#{ x: x, y: 0.4, z: z, w: 1.35, h: 0.8, d: 1.1, color: "wood", look: "wood" });
            for q in [-1, 1] { solid_block(#{ x: x + q * 0.4, y: 1.02, z: z, w: 1.02, h: 0.12, d: 1.35, roll: q * 36, color: "good", look: "wood" }); }
            solid_block(#{ x: x, y: 0.35, z: z + 0.56, w: 0.4, h: 0.62, d: 0.06, color: "dark", look: "wood" });
            for k in 0..s.level + 1 { solid_can(#{ x: x - 0.95, y: 0.14 + (k / 2) * 0.24, z: z + 0.2 - (k % 2) * 0.27, w: 0.26, h: 0.9, tilt: 90, color: "trunk", look: "wood" }); }
        },
        _ => if s.level > 0 {
            solid_ball(#{ x: x, y: 0.3, z: z - 0.1, w: 1.7, h: 1.6, d: 1.3, color: "rock", look: "stone" });
            solid_block(#{ x: x, y: 0.42, z: z + 0.5, w: 0.62, h: 0.8, d: 0.16, round: 0.05, color: "ink" });
            for q in [-1, 1] { solid_block(#{ x: x + q * 0.37, y: 0.44, z: z + 0.56, w: 0.12, h: 0.88, d: 0.14, color: "dark", look: "wood" }); }
            solid_block(#{ x: x, y: 0.92, z: z + 0.56, w: 0.95, h: 0.14, d: 0.16, color: "dark", look: "wood" });
            for k in 0..s.level + 1 { solid_ball(#{ x: x + 0.8 + (k % 2) * 0.24, y: 0.14 + (k / 2) * 0.24, z: z + 0.6, size: 0.36, color: "rock2", look: "stone" }); }
        }
    }
    if cost(s) == () { return; }
    // The ring to stand on
    let p = ring_of(s);
    let here = distance(p[0], p[1], this.x, this.z) < 0.85;
    solid_can(#{ x: p[0], y: 0.05, z: p[1], w: 1.15, h: 0.05, color: if here { "gold" } else { "ring" }, look: if here { "glow" } else { "plain" } });
    solid_can(#{ x: p[0], y: 0.07, z: p[1], w: 0.88, h: 0.05, color: mix("path", "wall2", 0.3), look: "stone" });
}

fn scenery() {
    for i in 0..30 {
        let a = i * 0.2094 + 0.1;
        let x = sin(a) * (13.6 + i * 7 % 5 * 0.6);
        let z = cos(a) * (13.6 + i * 7 % 5 * 0.6);
        // (Where they come from stays open)
        let open = true;
        for s in this.sides { if abs((a * 57.29578 - s + 540.0) % 360.0 - 180.0) < 16.0 { open = false; } }
        if !open || z - this.z * 0.75 > 6.5 || abs(x - this.x * 0.62) > 14.0 { continue; }
        solid_can(#{ x: x, y: 0.6, z: z, w: 0.42, h: 1.3, color: "trunk", look: "wood" });
        solid_ball(#{ x: x, y: 2.1, z: z, w: 2.4, h: 2.3 + i % 3 * 0.3, color: if i % 2 == 0 { "leaves" } else { "leaves2" }, look: "grass" });
    }
    for i in 0..26 { let a = i * 2.399; let out = 6.0 + (i * 37 % 50) * 0.1; let x = sin(a) * out; let z = cos(a) * out; solid_ball(#{ x: x, y: 0.06, z: z, w: 0.17, h: 0.11, color: if i % 2 == 0 { "petal" } else { "gold" } }); }
    if this.phase == "day" { for s in this.sides { let a = s * 0.0174533; for k in 0..3 { let out = 11.4 - k * 0.8 - (this.time * 0.8) % 0.8; for q in [-1, 1] { solid_block(#{ x: sin(a) * out + cos(a) * q * 0.2, y: 0.06, z: cos(a) * out - sin(a) * q * 0.2, w: 0.62, h: 0.05, d: 0.17, turn: s + q * 40, color: "bad", look: "glow" }); } } } }
}

fn price_tag(x, y, size, a, b) {
    let n = (if a > 0 { 1 } else { 0 }) + (if b > 0 { 1 } else { 0 });
    let w = size * (0.5 + n * 1.75);
    rect(x - w / 2, y - size * 0.6, w, size * 1.2, size * 0.45, "shade");
    let at = x - w / 2 + size * 0.25;
    if a > 0 { log_icon(at + size * 0.35, y, size * 0.7); text("" + a, at + size * 1.17, y + size * 0.03, size * 0.72, "light"); at += size * 1.75; }
    if b > 0 { stone_icon(at + size * 0.35, y, size * 0.7); text("" + b, at + size * 1.17, y + size * 0.03, size * 0.72, "light"); }
}

fn log_icon(x, y, s) { rect(x - s * 0.5, y - s * 0.24, s, s * 0.48, s * 0.2, "trunk", -20); oval(x + s * 0.2, y - s * 0.4, s * 0.36, s * 0.5, "wood"); }
fn stone_icon(x, y, s) { oval(x - s * 0.5, y - s * 0.36, s, s * 0.76, "rock"); oval(x - s * 0.28, y - s * 0.26, s * 0.4, s * 0.26, "rock2"); }

fn over() {
    rect(0.03, 0.03, 0.22, 0.08, 0.04, "shade");
    log_icon(0.075, 0.07, 0.05); text("" + this.wood, 0.165, 0.072, 0.046, "light");
    rect(0.03, 0.12, 0.22, 0.08, 0.04, "shade");
    stone_icon(0.075, 0.16, 0.046); text("" + this.stone, 0.165, 0.162, 0.046, "light");
    // The keep's strength
    let part = limit(this.hp * 1.0 / this.full(), 0.0, 1.0);
    rect(0.28, 0.03, 0.44, 0.08, 0.04, "shade");
    sign("shield", 0.295, 0.044, 0.05, 0.053, "light");
    rect(0.355, 0.053, 0.345, 0.034, 0.017, "ink");
    if part > 0.05 { rect(0.359, 0.057, 0.337 * part, 0.026, 0.013, if part > 0.35 { "good" } else { "bad" }); }
    rect(0.75, 0.03, 0.22, 0.08, 0.04, "shade");
    text((if this.phase == "night" { "Night " } else { "Day " }) + this.day, 0.86, 0.072, 0.042, "light");
    if this.phase == "day" {
        rect(0.75, 0.12, 0.22, 0.08, 0.04, "shade");
        sign("sun", 0.77, 0.135, 0.052, 0.052, "gold"); text("" + max(this.clock.ceiling().to_int(), 0), 0.89, 0.162, 0.046, if this.clock < 6.0 { "gold" } else { "light" });
        this.look();
        let here = this.beside();
        for i in 0..this.sites.len() {
            let s = this.sites[i];
            let c = cost(s);
            if c == () { continue; }
            let p = ring_of(s);
            let at = on_screen(p[0], 0.1, p[1]);
            if at == () || at.y < 0.25 || at.y > 1.36 { continue; }
            let big = i == here;
            price_tag(at.x, at.y + 0.055, if big { 0.062 } else { 0.044 }, c[0] - s.paid[0], c[1] - s.paid[1]);
            if big { let words = (if s.level == 0 { "Build " } else { "Upgrade " }) + named(s.kind).to_lower(); rect(at.x - 0.23, at.y - 0.17, 0.46, 0.066, 0.033, "shade"); text(words, at.x, at.y - 0.135, 0.038, "light"); }
        }
        rect(0.32, 1.4, 0.36, 0.115, 0.045, "bad");
        sign("shield", 0.35, 1.425, 0.056, 0.062, "light"); text("Defend", 0.53, 1.46, 0.05, "light");
        if this.day == 1 && this.time < 8.0 && this.stick == () { rect(0.12, 1.27, 0.76, 0.085, 0.042, "shade"); text("Walk to a tree to gather wood", 0.5, 1.313, 0.041, "light"); }
    } else if this.phase == "night" {
        let n = this.coming.len() + this.foes.len();
        rect(0.75, 0.12, 0.22, 0.08, 0.04, "shade");
        goo(#{ name: "left", x: 0.768, y: 0.132, size: 0.056, color: "foe", mood: "angry", eyes: "slits" }); text("" + n, 0.89, 0.162, 0.046, "light");
    }
    if this.playing() && this.stick != () {
        ring(this.stick[0] - 0.12, this.stick[1] - 0.12, 0.24, 0.24, 0.012, "stick");
        plain_oval(this.stick[0] + this.pull[0] * 0.07 - 0.05, this.stick[1] + this.pull[1] * 0.07 - 0.05, 0.1, 0.1, "stick");
    }
    if !this.playing() && this.wait <= 0.0 {
        let won = this.phase == "won";
        rect(0.09, 0.44, 0.82, 0.62, 0.06, "shade");
        rect(0.11, 0.46, 0.78, 0.58, 0.05, "panel");
        text(if won { "The outpost stands!" } else { "The keep has fallen" }, 0.5, 0.54, 0.064, if won { "button" } else { "bad" });
        goo(#{ name: "cheer", x: 0.4, y: 0.595, size: 0.2, color: "hero", mood: if won { "joy" } else { "sad" } });
        text(this.beaten + " red goos beaten", 0.5, 0.85, 0.044, "soft");
        rect(0.2, 0.9, 0.6, 0.12, 0.05, "button");
        text(if won { "Outpost " + (this.post + 1) } else { "Try day " + this.day + " again" }, 0.5, 0.962, 0.052, "light");
    }
}
