// Goo Survivor. Places are x across and z down the field, with the middle at 0. `powers` counts how often each upgrade was
// taken, and while `choice` has the names of three, everything waits.

fn start(puzzle) {
    let game = #{ night: 1 };
    game.begin();
    game
}

fn begin() {
    this.phase = "play"; this.time = 0.0; this.x = 0.0; this.z = 0.0; this.way = [0.3, 1.0];
    this.hearts = setting("hearts"); this.most = setting("hearts"); this.safe = 0.0; this.calm = 1.5;
    this.foes = []; this.shots = []; this.drops = []; this.next_id = 1; this.beaten = 0; this.gap = 0.0; this.fire = 0.0; this.turn = 0; this.wait = 0.0;
    this.level = 1; this.points = 0; this.choice = []; this.king = false;
    this.powers = #{ rate: 0, many: 0, power: 0, pierce: 0, orbit: 0, swift: 0, reach: 0, heart: 0 };
    this.stick = (); this.pull = [0.0, 0.0];
}

fn edge() { 15.0 }
fn needed() { 3 + this.level * 3 }

/* ---- Steering ---- */

fn on_press(x, y) {
    if this.phase != "play" || this.choice.len() > 0 { return false; }
    this.stick = [x, y]; this.pull = [0.0, 0.0];
    true
}

fn on_move(x, y) {
    if this.stick == () { return true; }
    let dx = x - this.stick[0];
    let dy = y - this.stick[1];
    let far = distance(0, 0, dx, dy);
    // (The stick follows a finger that goes further than it reaches)
    if far > 0.13 { this.stick = [x - dx / far * 0.13, y - dy / far * 0.13]; dx = dx / far * 0.13; dy = dy / far * 0.13; }
    this.pull = if far < 0.012 { [0.0, 0.0] } else { [dx / 0.1, dy / 0.1] };
    true
}

fn on_release(x, y) { this.stick = (); this.pull = [0.0, 0.0]; true }

fn spots() {
    if this.phase != "play" { return if this.wait > 0.0 { [] } else { [#{ id: "go", x: 0.2, y: 0.88, w: 0.6, h: 0.13, label: if this.phase == "won" { "Night " + (this.night + 1) } else { "Try this night again" } }] }; }
    let all = [];
    for i in 0..this.choice.len() { let p = about(this.choice[i]); all.push(#{ id: "pick" + i, x: 0.09, y: 0.48 + i * 0.25, w: 0.82, h: 0.22, label: p.name + ". " + p.says }); }
    all
}

fn about(id) { for p in content("powers") { if p.id == id { return p; } } }

fn on_key(key) {
    if this.choice.len() > 0 && ["1", "2", "3"].contains(key) { return this.take(parse_int(key) - 1); }
    false
}

fn on_spot(id) {
    if id == "go" {
        sound("tap");
        if this.phase == "won" { this.night += 1; }
        this.begin();
        return true;
    }
    this.take(parse_int(id.sub_string(4)))
}

fn take(i) {
    let id = this.choice[i];
    this.powers[id] += 1;
    if id == "heart" { this.most += 1; this.hearts = min(this.hearts + 3, this.most); }
    this.choice = [];
    this.safe = max(this.safe, 0.8);
    sound("tap");
    true
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    this.wait = max(this.wait - seconds, 0.0);
    if this.phase != "play" { return this.wait > 0.0; }
    if this.choice.len() > 0 { return false; }
    seconds = min(seconds, 0.05);
    this.time += seconds;
    this.turn += 1;
    this.safe = max(this.safe - seconds, 0.0);
    this.walk(seconds);
    this.come(seconds);
    this.move_foes(seconds);
    this.shoot(seconds);
    this.gather(seconds);
    true
}

fn walk(seconds) {
    let dx = this.pull[0];
    let dz = this.pull[1];
    if held("ArrowLeft") || held("a") { dx -= 1.0; }
    if held("ArrowRight") || held("d") { dx += 1.0; }
    if held("ArrowUp") || held("w") { dz -= 1.0; }
    if held("ArrowDown") || held("s") { dz += 1.0; }
    let much = distance(0, 0, dx, dz);
    if much < 0.05 { return; }
    this.way = [dx / much, dz / much];
    let pace = setting("pace") * (1.0 + this.powers.swift * 0.12) * min(much, 1.0) * seconds;
    this.x += this.way[0] * pace;
    this.z += this.way[1] * pace;
    let out = distance(0, 0, this.x, this.z);
    if out > edge() { this.x *= edge() / out; this.z *= edge() / out; }
}

// More come as the night goes on, from every side and out of reach.
fn come(seconds) {
    this.calm = max(this.calm - seconds, 0.0);
    if this.calm > 0.0 { return; }
    let night = setting("night");
    if this.time > night && !this.king {
        this.king = true;
        let hp = 150 + this.night * 130;
        this.add("K", hp);
        sound("boom");
        shake(0.6);
    }
    this.gap -= seconds;
    if this.gap > 0.0 || this.foes.len() >= 45 { return; }
    let late = min(this.time / night, 1.0);
    this.gap = (if this.king { 0.75 } else { 0.85 - late * 0.63 }) / (0.85 + (this.night - 1) * 0.17);
    let kind = random();
    let tough = 1.0 + late * 1.6 + (this.night - 1) * 0.5;
    if kind < 0.12 && late > 0.35 { this.add("big", (7 * tough).to_int()); }
    else if kind < 0.4 && late > 0.15 { this.add("quick", max((1 * tough).to_int(), 1)); }
    else { this.add("walker", max((1.4 * tough).to_int(), 1)); }
}

fn add(kind, hp) {
    let a = random() * 6.2832;
    this.foes.push(#{ id: this.next_id, kind: kind, x: this.x + sin(a) * 9.5, z: this.z + cos(a) * 9.5, hp: hp, most: hp, hurt: 0.0, star: 0.0, think: 4.0, dx: 0.0, dz: 0.0 });
    this.next_id += 1;
}

fn wide(kind) { switch kind { "quick" => 0.55, "big" => 1.25, "K" => 2.3, _ => 0.8 } }

fn move_foes(seconds) {
    let n = this.foes.len();
    let orbit = this.powers.orbit;
    let around = [];
    for s in 0..orbit { let a = this.time * 3.0 + s * 6.2832 / orbit; around.push([this.x + sin(a) * 1.7, this.z + cos(a) * 1.7]); }
    for i in 0..n {
        let f = this.foes[i];
        let dx = this.x - f.x;
        let dz = this.z - f.z;
        let far = max(sqrt(dx * dx + dz * dz), 0.01);
        let half = wide(f.kind) / 2.0;
        f.hurt = max(f.hurt - seconds, 0.0);
        f.star = max(f.star - seconds, 0.0);
        let pace = switch f.kind { "quick" => 2.5, "big" => 1.25, "K" => 1.3, _ => 1.7 };
        if f.hurt > 0.0 && f.kind != "K" { pace *= 0.3; }
        if f.kind == "K" {
            // He walks, stops and shakes, then charges straight on
            f.think -= seconds;
            if f.think <= 0.0 { f.think = 4.5; }
            if f.think < 0.7 { f.x += f.dx * 8.0 * seconds; f.z += f.dz * 8.0 * seconds; pace = 0.0; }
            else if f.think < 1.7 { f.dx = dx / far; f.dz = dz / far; pace = 0.0; }
        }
        f.x += dx / far * pace * seconds;
        f.z += dz / far * pace * seconds;
        // Pushed apart from a few others each moment, which is enough and stays quick
        for k in 1..4 {
            let j = (i + k * (1 + this.turn % 7)) % n;
            if j == i { continue; }
            let o = this.foes[j];
            let ox = f.x - o.x;
            let oz = f.z - o.z;
            let room = half + wide(o.kind) / 2.0;
            if abs(ox) < room && abs(oz) < room {
                let gap = max(sqrt(ox * ox + oz * oz), 0.05);
                if gap < room { f.x += ox / gap * min(room - gap, 0.08); f.z += oz / gap * min(room - gap, 0.08); }
            }
        }
        if f.star <= 0.0 { for s in around { if distance(f.x, f.z, s[0], s[1]) < half + 0.3 { f.star = 0.5; f.hurt = 0.18; f.hp -= 1 + orbit + this.powers.power; } } }
        this.foes[i] = f;
        if far < half + 0.3 && this.safe <= 0.0 { this.hit(); if this.phase != "play" { return; } }
    }
    this.clear();
}

fn hit() {
    this.hearts -= 1;
    this.safe = 1.6;
    let at = on_screen_at(this.x, this.z, this);
    burst(at.x, at.y, "hero", 16);
    rise("-1", at.x, at.y - 0.05, 0.09, "warn");
    shake(0.5);
    if this.hearts > 0 { sound("ouch"); return; }
    this.phase = "lost"; this.wait = 0.7; this.stick = (); this.pull = [0.0, 0.0];
    sound("lose");
}

// Takes away the beaten, which leave crystals.
fn clear() {
    let i = 0;
    while i < this.foes.len() {
        let f = this.foes[i];
        if f.hp > 0 {
            // The ones left far behind come round again
            if f.kind != "K" && distance(f.x, f.z, this.x, this.z) > 13.0 { let a = random() * 6.2832; this.foes[i].x = this.x + sin(a) * 9.5; this.foes[i].z = this.z + cos(a) * 9.5; }
            i += 1;
            continue;
        }
        this.foes.remove(i);
        this.beaten += 1;
        let at = on_screen_at(f.x, f.z, this);
        if at.x > -0.1 && at.x < 1.1 { burst(at.x, at.y, color_of(f.kind), if f.kind == "K" { 60 } else { 9 }); }
        sound("pop");
        if f.kind == "K" {
            this.phase = "won"; this.wait = 0.9; this.stick = (); this.pull = [0.0, 0.0];
            sound("win"); shake(0.8);
            return;
        }
        // (Only so many lie around. More make the last one worth more)
        let worth = if f.kind == "big" { 4 } else { 1 };
        if this.drops.len() < 40 { this.drops.push(#{ x: f.x, z: f.z, n: worth }); } else { this.drops[39].n += worth; }
    }
}

fn color_of(kind) { if kind == "K" { "king" } else { kind } }

fn shoot(seconds) {
    if this.phase != "play" { return; }
    let i = 0;
    let hurts = 1 + this.powers.power;
    while i < this.shots.len() {
        let s = this.shots[i];
        s.x += s.dx * 9.0 * seconds;
        s.z += s.dz * 9.0 * seconds;
        s.left -= seconds;
        for j in 0..this.foes.len() {
            let f = this.foes[j];
            let near = wide(f.kind) / 2.0 + 0.2;
            if abs(f.x - s.x) > near || abs(f.z - s.z) > near || f.hp <= 0 || s.hit.contains(f.id) { continue; }
            this.foes[j].hp -= hurts;
            this.foes[j].hurt = 0.14;
            sound("hit");
            s.hit.push(f.id);
            if s.hit.len() > this.powers.pierce { s.left = 0.0; break; }
        }
        if s.left <= 0.0 { this.shots.remove(i); continue; }
        this.shots[i] = s;
        i += 1;
    }
    this.clear();
    this.fire -= seconds;
    if this.fire > 0.0 || this.phase != "play" { return; }
    let best = 7.5;
    let at = ();
    for f in this.foes { let d = distance(f.x, f.z, this.x, this.z); if d < best { best = d; at = f; } }
    if at == () { return; }
    this.fire = 0.62 / (1.0 + this.powers.rate * 0.4);
    let way = atan(at.x - this.x, at.z - this.z);
    let n = 1 + this.powers.many;
    for k in 0..n {
        let a = way + (k - (n - 1) / 2.0) * 0.2;
        if this.shots.len() < 36 { this.shots.push(#{ x: this.x + sin(a) * 0.4, z: this.z + cos(a) * 0.4, dx: sin(a), dz: cos(a), left: 0.95, hit: [] }); }
    }
    sound("shot");
}

fn gather(seconds) {
    if this.phase != "play" { return; }
    let reach = 1.2 + this.powers.reach * 0.9;
    let i = 0;
    while i < this.drops.len() {
        let d = this.drops[i];
        let far = distance(d.x, d.z, this.x, this.z);
        if far < 0.5 { this.points += d.n; this.drops.remove(i); sound("find"); continue; }
        if far < reach { let go_by = min(9.0 * seconds / far, 1.0); this.drops[i].x += (this.x - d.x) * go_by; this.drops[i].z += (this.z - d.z) * go_by; }
        i += 1;
    }
    if this.points < this.needed() { return; }
    this.points -= this.needed();
    this.level += 1;
    let open = [];
    for p in content("powers") { if this.powers[p.id] < 5 { open.push(p.id); } }
    open = shuffled(open);
    this.choice = [];
    for i in 0..min(3, open.len()) { this.choice.push(open[i]); }
    this.stick = (); this.pull = [0.0, 0.0];
    sound("level");
}

fn finished() { false }

fn status() {
    let left = max(setting("night") - this.time, 0.0).ceiling().to_int();
    "Night " + this.night + ". " + this.hearts + (if this.hearts == 1 { " heart" } else { " hearts" }) + ". " + (if this.phase == "won" { "The king is beaten" } else if this.phase == "lost" { "Out of hearts" } else if this.king { "The king is here" } else { (left / 60) + ":" + (if left % 60 < 10 { "0" } else { "" }) + (left % 60) + " until the king" })
}

/* ---- Drawing ---- */

fn look() {
    let x = this.x * 1.0;
    let z = this.z * 1.0;
    camera(x, 10.5, z + 7.4, x, 0.0, z - 0.2, 40);
}

fn on_screen_at(x, z, game) {
    game.look();
    let at = on_screen(x, 0.4, z);
    if at == () { #{ x: -1.0, y: -1.0 } } else { at }
}

fn draw() {
    this.look();
    sky("sky", "low");
    haze("low", 15.0, 27.0);
    solid_block(#{ x: 0, y: -0.5, z: 0, w: 70, h: 1, d: 70, color: "grass", look: "grass" });
    this.field();
    let t = this.time;
    for d in this.drops {
        if abs(d.x - this.x) > 7.0 { continue; }
        solid_can(#{ x: d.x, y: 0.42 + sin(t * 4.0 + d.x) * 0.06, z: d.z, w: 0.26, h: 0.24, top: 0, turn: t * 120.0, color: "crystal", look: "glow" });
        solid_can(#{ x: d.x, y: 0.2 + sin(t * 4.0 + d.x) * 0.06, z: d.z, w: 0.26, h: 0.2, top: 0, tilt: 180, turn: t * 120.0, color: "crystal", look: "glow" });
    }
    for f in this.foes {
        if abs(f.x - this.x) > 8.0 { continue; }
        let size = wide(f.kind) * 1.05;
        let turn = atan(this.x - f.x, this.z - f.z) * 57.29578;
        let shiver = 0.0;
        if f.kind == "K" && f.think < 1.7 && f.think >= 0.7 {
            shiver = sin(t * 60.0) * 0.07;
            // Where he's about to charge
            for k in 1..8 { solid_can(#{ x: f.x + f.dx * k * 0.85, y: 0.03, z: f.z + f.dz * k * 0.85, w: 0.4, h: 0.04, color: "warn", look: "glow" }); }
        }
        solid_goo(#{ name: "f" + f.id, x: f.x + shiver, y: 0, z: f.z, w: size, h: size * 0.94, turn: turn, color: if f.hurt > 0.0 { mix(color_of(f.kind), "light", 0.6) } else { color_of(f.kind) },
            mood: if f.hurt > 0.0 { "surprised" } else { "angry" }, eyes: switch f.kind { "quick" => "one", "K" => "slits", _ => "round" },
            wears: switch f.kind { "big" => ["horns"], "K" => ["crown", "cape"], "quick" => ["sprout"], _ => [] } });
    }
    for s in this.shots {
        solid_ball(#{ x: s.x, y: 0.42, z: s.z, size: 0.3, color: "shot", look: "glow" });
        solid_ball(#{ x: s.x - s.dx * 0.24, y: 0.42, z: s.z - s.dz * 0.24, size: 0.18, color: "shot", look: "glow" });
    }
    let stars = this.powers.orbit;
    for s in 0..stars { let a = t * 3.0 + s * 6.2832 / stars; solid_star(#{ x: this.x + sin(a) * 1.7, y: 0.5, z: this.z + cos(a) * 1.7, w: 0.6, h: 0.6, d: 0.2, turn: t * 240.0, color: "star", look: "glow" }); }
    // (Blinks while nothing can hurt it)
    if this.safe <= 0.0 || this.phase != "play" || this.choice.len() > 0 || (this.time * 9.0).to_int() % 3 != 0 {
        solid_goo(#{ name: "hero", x: this.x, y: 0, z: this.z, w: 0.95, h: 0.95, turn: atan(this.way[0], this.way[1]) * 57.29578, color: "hero", mood: if this.phase == "lost" { "dizzy" } else if this.phase == "won" { "joy" } else if this.safe > 0.8 { "worried" } else { "happy" }, wears: ["cape", "wand"] });
    }
    this.over();
}

// Trees around the field, with rocks and flowers in it, always in the same places
fn field() {
    for i in 0..44 {
        let a = i * 0.1428;
        let out = edge() + 1.6 + (i * 7 % 5) * 0.5;
        let x = sin(a) * out;
        let z = cos(a) * out;
        if abs(x - this.x) > 11.0 || z - this.z > 7.0 { continue; }
        solid_can(#{ x: x, y: 0.5, z: z, w: 0.4, h: 1.1, color: "trunk", look: "wood" });
        solid_ball(#{ x: x, y: 1.7, z: z, w: 1.9, h: 1.7 + (i % 3) * 0.3, color: if i % 3 == 0 { "leaves2" } else { "leaves" }, look: "grass" });
    }
    for i in 1..130 {
        let x = sin(i * 12.9) * 14.6;
        let z = cos(i * 7.7) * 14.6;
        if abs(x - this.x) > 7.5 || z - this.z > 5.5 || z - this.z < -14.0 { continue; }
        switch i % 9 {
            0 => { solid_ball(#{ x: x, y: 0.08, z: z, w: 0.95, h: 0.7, d: 0.75, turn: i * 40, color: "rock", look: "stone" }); solid_ball(#{ x: x + 0.5, y: 0.03, z: z + 0.15, w: 0.45, h: 0.32, d: 0.4, color: "rock", look: "stone" }); }
            3 => { solid_ball(#{ x: x, y: 0.2, z: z, w: 0.9, h: 0.75, color: "leaves", look: "grass" }); solid_ball(#{ x: x + 0.42, y: 0.12, z: z + 0.1, size: 0.55, color: "leaves2", look: "grass" }); }
            // Mushrooms that glow in the dusk
            6 => for k in 0..3 {
                let mx = x + sin(k * 2.1) * 0.28;
                let mz = z + cos(k * 2.1) * 0.24;
                let tall = 0.24 + k * 0.09;
                solid_can(#{ x: mx, y: tall / 2, z: mz, w: 0.1, h: tall, color: "light" });
                solid_ball(#{ x: mx, y: tall, z: mz, w: 0.3 + k * 0.05, h: 0.2, color: "cap", look: "glow" });
            },
            _ => for k in 0..4 { solid_ball(#{ x: x + sin(k * 1.6 + i) * 0.22, y: 0.1, z: z + cos(k * 1.6 + i) * 0.22, w: 0.15, h: 0.1, color: if i % 2 == 0 { "petal" } else { "star" } }); }
        }
    }
}

fn over() {
    rect(0.03, 0.03, 0.94, 0.05, 0.025, "shade");
    let full = min(this.points * 1.0 / this.needed(), 1.0);
    if full > 0.03 { rect(0.036, 0.036, 0.928 * full, 0.038, 0.019, "crystal"); }
    text("Level " + this.level, 0.5, 0.056, 0.036, "light");
    rect(0.03, 0.095, 0.03 + this.most * 0.062, 0.078, 0.036, "shade");
    for i in 0..this.most { picture("heart", 0.045 + i * 0.062, 0.106, 0.056, 0.056, if i < this.hearts { "heart" } else { "faint" }, 0); }
    let left = max(setting("night") - this.time, 0.0).ceiling().to_int();
    rect(0.76, 0.095, 0.21, 0.078, 0.036, "shade");
    text(if this.king { "King!" } else { (left / 60) + ":" + (if left % 60 < 10 { "0" } else { "" }) + (left % 60) }, 0.865, 0.135, 0.05, "light");
    for f in this.foes {
        if f.kind == "K" {
            text("King of Dusk", 0.5, 0.215, 0.05, "light");
            rect(0.15, 0.245, 0.7, 0.04, 0.02, "shade");
            rect(0.157, 0.252, max(0.686 * f.hp / f.most, 0.03), 0.026, 0.012, "warn");
        }
    }
    if this.time < 5.0 && this.phase == "play" && this.choice.len() == 0 { rect(0.3, 0.3, 0.4, 0.1, 0.05, "shade"); text("Night " + this.night, 0.5, 0.352, 0.06, "light"); }
    if this.stick != () {
        ring(this.stick[0] - 0.12, this.stick[1] - 0.12, 0.24, 0.24, 0.012, "stick");
        plain_oval(this.stick[0] + this.pull[0] * 0.07 - 0.05, this.stick[1] + this.pull[1] * 0.07 - 0.05, 0.1, 0.1, "stick");
    } else if this.time < 6.0 && this.phase == "play" {
        ring(0.38, 1.26, 0.24, 0.24, 0.012, "stick");
        plain_oval(0.45, 1.33, 0.1, 0.1, "stick");
    }
    if this.choice.len() > 0 {
        rect(0.04, 0.33, 0.92, 0.92, 0.06, "shade");
        text("Choose an upgrade", 0.5, 0.405, 0.068, "light");
        for i in 0..this.choice.len() {
            let p = about(this.choice[i]);
            let y = 0.48 + i * 0.25;
            let g = grow("card" + this.level + "-" + i);
            rect(0.5 - 0.41 * g, y, 0.82 * g, 0.22, 0.045, "panel");
            if g < 0.85 { continue; }
            icon(p.id, 0.205, y + 0.11, p.color);
            text_left(p.name, 0.33, y + 0.075, 0.056, "ink");
            text_left(p.says, 0.33, y + 0.128, 0.034, "soft");
            for k in 0..5 { plain_oval(0.33 + k * 0.045, y + 0.165, 0.028, 0.028, if k < this.powers[p.id] { p.color } else if k == this.powers[p.id] { mix(p.color, "light", 0.5) } else { "card" }); }
        }
    }
    if this.phase != "play" && this.wait <= 0.0 {
        let won = this.phase == "won";
        rect(0.09, 0.44, 0.82, 0.61, 0.06, "shade");
        rect(0.11, 0.46, 0.78, 0.57, 0.05, "panel");
        text(if won { "The night is over!" } else { "Out of hearts" }, 0.5, 0.55, 0.07, if won { "king" } else { "heart" });
        goo(#{ name: "cheer", x: 0.4, y: 0.6, size: 0.19, color: "hero", mood: if won { "joy" } else { "sad" } });
        text(this.beaten + " goos beaten", 0.5, 0.835, 0.045, "soft");
        rect(0.2, 0.88, 0.6, 0.13, 0.05, "button");
        text(if won { "Night " + (this.night + 1) } else { "Try this night again" }, 0.5, 0.945, 0.052, "light");
    }
}

fn icon(id, x, y, color) {
    oval(x - 0.075, y - 0.075, 0.15, 0.15, color);
    switch id {
        "rate" => for k in 0..3 { oval(x - 0.055 + k * 0.036, y - 0.018, 0.036, 0.036, "light"); },
        "many" => for k in 0..3 { oval(x - 0.018 + (k - 1) * 0.038, y - 0.02 - (if k == 1 { 0.022 } else { -0.008 }), 0.038, 0.038, "light"); },
        "power" => oval(x - 0.04, y - 0.04, 0.08, 0.08, "light"),
        "pierce" => { line(x - 0.05, y, x + 0.03, y, 0.014, "light"); line(x + 0.015, y - 0.025, x + 0.045, y, 0.014, "light"); line(x + 0.015, y + 0.025, x + 0.045, y, 0.014, "light"); }
        "orbit" => { ring(x - 0.05, y - 0.05, 0.1, 0.1, 0.009, "light"); oval(x + 0.022, y - 0.055, 0.04, 0.04, "light"); oval(x - 0.017, y - 0.017, 0.034, 0.034, "light"); }
        "swift" => for k in 0..2 { line(x - 0.035 + k * 0.034, y - 0.032, x - 0.004 + k * 0.034, y, 0.014, "light"); line(x - 0.035 + k * 0.034, y + 0.032, x - 0.004 + k * 0.034, y, 0.014, "light"); },
        "reach" => { ring(x - 0.055, y - 0.055, 0.11, 0.11, 0.008, "light"); ring(x - 0.033, y - 0.033, 0.066, 0.066, 0.008, "light"); oval(x - 0.013, y - 0.013, 0.026, 0.026, "light"); }
        _ => picture("heart", x - 0.045, y - 0.04, 0.09, 0.09, "light", 0)
    }
}
