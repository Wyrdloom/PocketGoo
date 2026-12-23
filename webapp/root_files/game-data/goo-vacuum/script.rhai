// Goo Vacuum. Things are #{ kind, x, z, s }, where s is how wide they are, and goos are the same with a way they go. Anything
// up to `fits()` of the player's own width is pulled in. Places are x across and z down, with the middle at 0.

fn start(puzzle) {
    let game = #{ stage: 1 };
    game.begin();
    game
}

fn begin() {
    this.phase = "play"; this.time = 0.0; this.wait = 0.0; this.x = 0.0; this.z = 0.0; this.way = [0.3, 1.0]; this.size = 1.0; this.zoom = 1.0; this.safe = 0.0;
    this.stick = (); this.pull = [0.0, 0.0]; this.got = 0.0; this.things = []; this.goos = []; this.eaten = 0; this.turn = 0;
    let out = this.edge();
    // Gardens of small things, then the larger ones wherever there's room
    for g in 0..9 {
        let a = g * 0.6981 + random() * 0.4;
        let far = if g < 3 { 2.6 + random() * 1.5 } else { 4.0 + random() * (out - 5.0) };
        if g < 3 { a = g * 2.1; }
        for i in 0..8 {
            let kind = ["flower", "flower", "mushroom", "gem", "mushroom", "flower", "rock", "gem"][i];
            this.things.push(#{ kind: kind, x: sin(a) * far + (random() - 0.5) * 3.0, z: cos(a) * far + (random() - 0.5) * 3.0, s: wide(kind) });
        }
    }
    for kind in ["bush", "tree", "house", "tower"] {
        for i in 0..(switch kind { "bush" => 15, "tree" => 11, "house" => 5, _ => 3 }) {
            for tries in 0..12 {
                let a = random() * 6.2832;
                let far = 3.5 + random() * (out - 4.5);
                let x = sin(a) * far;
                let z = cos(a) * far;
                let room = true;
                for t in this.things { if t.s > 0.8 && distance(t.x, t.z, x, z) < (t.s + wide(kind)) * 0.6 { room = false; break; } }
                if room { this.things.push(#{ kind: kind, x: x, z: z, s: wide(kind) }); break; }
            }
        }
    }
    for i in 0..6 + min(this.stage, 10) {
        let a = i * 2.4;
        let far = 6.5 + random() * (out - 7.5);
        this.goos.push(#{ id: i, x: sin(a) * far, z: cos(a) * far, s: [0.5, 0.7, 1.2, 0.6, 1.7, 0.8, 1.4, 2.1][i % 8], to: random() * 6.28, think: 0.0 });
    }
    this.all = 0.0;
    for t in this.things { this.all += t.s * t.s; }
    for g in this.goos { this.all += g.s * g.s; }
}

fn wide(kind) { switch kind { "flower" => 0.3, "mushroom" => 0.4, "gem" => 0.45, "rock" => 0.65, "bush" => 0.95, "tree" => 1.5, "house" => 2.1, _ => 2.5 } }
fn edge() { min(11.0 + this.stage * 0.5, 16.0) }
fn fits() { this.size * 0.88 }
fn goal() { min(0.42 + this.stage * 0.04, 0.8) }
fn part() { min(this.got / this.all, 1.0) }

/* ---- Steering ---- */

fn on_press(x, y) {
    if this.phase != "play" { return false; }
    this.stick = [x, y]; this.pull = [0.0, 0.0];
    true
}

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

fn spots() { if this.phase == "play" || this.wait > 0.0 { [] } else { [#{ id: "on", x: 0.2, y: 0.88, w: 0.6, h: 0.13, label: if this.phase == "won" { "Stage " + (this.stage + 1) } else { "Try this stage again" } }] } }

fn on_spot(id) {
    sound("tap");
    if this.phase == "won" { this.stage += 1; }
    this.begin();
    true
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    this.wait = max(this.wait - seconds, 0.0);
    if this.phase != "play" { return this.wait > 0.0; }
    seconds = min(seconds, 0.05);
    this.time += seconds;
    this.turn += 1;
    this.safe = max(this.safe - seconds, 0.0);
    this.zoom += (1.0 + (this.size - 0.9) * 0.42 - this.zoom) * min(seconds * 2.0, 1.0);
    this.walk(seconds);
    this.pull_in(seconds);
    this.move_goos(seconds);
    if this.part() >= this.goal() {
        this.phase = "won"; this.wait = 0.9; this.stick = (); this.pull = [0.0, 0.0];
        sound("win");
        for k in 0..4 { burst(0.2 + k * 0.2, 0.5, ["hero", "yellow", "good", "foe"][k], 22); }
    } else if this.time >= setting("seconds") {
        this.phase = "lost"; this.wait = 0.6; this.stick = (); this.pull = [0.0, 0.0];
        sound("lose");
    }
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
    let pace = (3.4 + this.size * 0.7) * min(much, 1.0) * seconds;
    this.x += this.way[0] * pace;
    this.z += this.way[1] * pace;
    this.stay();
}

fn stay() {
    let out = distance(0, 0, this.x, this.z);
    let edge = this.edge();
    if out > edge { this.x *= edge / out; this.z *= edge / out; }
}

fn pull_in(seconds) {
    let i = 0;
    let fits = this.fits();
    let reach = this.size * 0.5 + 0.75;
    let from = this.eaten;
    while i < this.things.len() {
        let t = this.things[i];
        let dx = this.x - t.x;
        let dz = this.z - t.z;
        let near = reach + t.s * 0.5;
        if abs(dx) > near || abs(dz) > near { i += 1; continue; }
        let far = max(sqrt(dx * dx + dz * dz), 0.01);
        if t.s <= fits {
            if far < this.size * 0.4 { this.things.remove(i); this.eat(t); continue; }
            if far < near { let by = min((4.5 + this.size) * seconds / far, 1.0); this.things[i].x += dx * by; this.things[i].z += dz * by; }
        } else if far < (this.size + t.s) * 0.42 {
            // Too large to absorb, so it's in the way
            let out = (this.size + t.s) * 0.42;
            this.x = t.x + dx / far * out;
            this.z = t.z + dz / far * out;
        }
        i += 1;
    }
    this.stay();
}

fn eat(t) {
    this.got += t.s * t.s;
    this.size = sqrt(this.size * this.size + t.s * t.s * 0.14);
    this.eaten += 1;
    this.look();
    let at = on_screen(this.x, this.size * 0.5, this.z);
    burst(at.x, at.y, switch t.kind { "gem" => "gem", "mushroom" => "cap", "bush" | "tree" => "leaves2", "rock" => "rock", "house" => "roof", "tower" => "roof2", "goo" => "foe", _ => "petal" }, if t.s > 0.9 { 18 } else { 5 });
    if t.s > 0.9 { rise(switch t.kind { "tree" => "Tree!", "house" => "House!", "tower" => "Tower!", "goo" => "Goo!", _ => "Bush!" }, at.x, at.y - 0.08, 0.07, "light"); shake(0.15 + t.s * 0.1); sound("big"); } else { sound("eat"); }
}

fn move_goos(seconds) {
    let i = 0;
    let edge = this.edge();
    while i < this.goos.len() {
        let g = this.goos[i];
        let dx = this.x - g.x;
        let dz = this.z - g.z;
        let far = max(sqrt(dx * dx + dz * dz), 0.01);
        let small = g.s <= this.fits();
        g.think -= seconds;
        if g.think <= 0.0 { g.think = 1.5 + random() * 2.0; g.to = random() * 6.2832; }
        let mx = sin(g.to) * 0.7;
        let mz = cos(g.to) * 0.7;
        if small && far < this.size * 0.5 + 0.75 + g.s * 0.5 { mx = dx / far * 3.2; mz = dz / far * 3.2; }
        else if small && far < 4.0 + this.size { mx = -dx / far * 2.0; mz = -dz / far * 2.0; }
        // (Nothing chases at the start, so there's time to look around)
        else if !small && far < 4.0 + this.stage * 0.15 && this.time > 4.0 && this.safe <= 0.0 { let fast = min(1.9 + this.stage * 0.08, 2.8); mx = dx / far * fast; mz = dz / far * fast; }
        g.x += mx * seconds;
        g.z += mz * seconds;
        let out = distance(0, 0, g.x, g.z);
        if out > edge { g.x *= edge / out; g.z *= edge / out; g.think = 0.0; }
        this.goos[i] = g;
        if small && far < this.size * 0.45 { this.goos.remove(i); this.eat(#{ kind: "goo", s: g.s }); continue; }
        if !small && far < (this.size + g.s) * 0.45 && this.safe <= 0.0 {
            this.safe = 2.0;
            this.size = max(this.size * 0.9, 0.9);
            this.x -= -dx / far * 0.8;
            this.z -= -dz / far * 0.8;
            this.stay();
            this.look();
            let at = on_screen(this.x, 0.5, this.z);
            burst(at.x, at.y, "hero", 20);
            rise("Smaller!", at.x, at.y - 0.06, 0.07, "warn");
            shake(0.5);
            sound("ouch");
        }
        i += 1;
    }
}

fn finished() { false }
fn left() { max(setting("seconds") - this.time, 0.0).ceiling().to_int() }
fn status() { "Stage " + this.stage + ". " + (this.part() * 100.0).to_int() + " of " + (this.goal() * 100.0).round().to_int() + " percent, " + this.left() + " seconds left" }

/* ---- Drawing ---- */

fn look() {
    let k = this.zoom * 1.0;
    camera(this.x * 1.0, 9.6 * k, this.z + 6.9 * k, this.x * 1.0, 0.0, this.z - 0.2, 40);
}

fn draw() {
    this.look();
    let theme = (this.stage - 1) % 4 + 1;
    let k = this.zoom;
    sky("sky" + theme, "low" + theme);
    haze("low" + theme, 14.0 * k, 25.0 * k);
    solid_block(#{ x: 0, y: -0.5, z: 0, w: 90, h: 1, d: 90, color: "ground" + theme, look: "grass" });
    let edge = this.edge() + 1.3;
    for i in 0..40 {
        let a = i * 0.15708;
        let x = sin(a) * edge;
        let z = cos(a) * edge;
        if abs(x - this.x) > 9.0 * k || z - this.z > 7.0 * k { continue; }
        solid_ball(#{ x: x, y: 0.25, z: z, w: 1.9, h: 1.3 + i % 3 * 0.3, d: 1.5, turn: i * 50, color: "rock", look: "stone" });
    }
    for t in this.things {
        if abs(t.x - this.x) > 7.0 * k || t.z - this.z > 6.0 * k || t.z - this.z < -13.0 * k { continue; }
        thing(t, this.time);
    }
    for g in this.goos {
        let small = g.s <= this.fits();
        let far = distance(g.x, g.z, this.x, this.z);
        let turn = if far < 5.5 { atan(this.x - g.x, this.z - g.z) * 57.29578 + (if small { 180.0 } else { 0.0 }) } else { g.to * 57.29578 };
        solid_goo(#{ name: "g" + this.stage + "-" + g.id, x: g.x, y: 0, z: g.z, w: g.s, h: g.s * 0.92, turn: if small { 25 } else { turn }, color: "foe", mood: if small { "worried" } else { "angry" }, eyes: if small { "round" } else { "slits" }, wears: if g.s > 1.3 { ["horns"] } else { [] } });
    }
    if this.safe <= 0.0 || this.phase != "play" || (this.time * 9.0).to_int() % 3 != 0 {
        solid_goo(#{ name: "hero", x: this.x, y: 0, z: this.z, w: this.size * (1.0 + 0.12 * changed("eaten", this.eaten)), h: this.size * 0.88, turn: atan(this.way[0], this.way[1]) * 57.29578, color: "hero", mood: if this.phase == "won" || changed("yum", this.eaten) > 0.2 { "joy" } else if this.phase == "lost" { "sad" } else { "happy" } });
    }
    // How far it pulls
    let reach = this.size * 0.5 + 0.75;
    for i in 0..18 { let a = i * 0.349 - this.time * 2.2; let r = reach - (i % 3) * 0.14; solid_ball(#{ x: this.x + sin(a) * r, y: 0.06, z: this.z + cos(a) * r, w: 0.13 * k, h: 0.06, color: "pull", look: "glow" }); }
    this.over();
}

fn thing(t, time) {
    let x = t.x;
    let z = t.z;
    switch t.kind {
        "flower" => { for i in 0..5 { solid_ball(#{ x: x + sin(i * 1.2566) * 0.1, y: 0.16, z: z + cos(i * 1.2566) * 0.1, w: 0.13, h: 0.07, color: "petal" }); } solid_ball(#{ x: x, y: 0.19, z: z, w: 0.11, h: 0.08, color: "yellow" }); }
        "mushroom" => { solid_can(#{ x: x, y: 0.12, z: z, w: 0.14, h: 0.24, color: "stem" }); solid_ball(#{ x: x, y: 0.27, z: z, w: 0.4, h: 0.28, color: "cap" }); }
        "gem" => { let y = 0.3 + sin(time * 3.0 + x) * 0.05; solid_can(#{ x: x, y: y + 0.12, z: z, w: 0.34, h: 0.24, top: 0, turn: time * 90.0, color: "gem", look: "glow" }); solid_can(#{ x: x, y: y - 0.12, z: z, w: 0.34, h: 0.24, top: 0, tilt: 180, turn: time * 90.0, color: "gem", look: "glow" }); }
        "rock" => { solid_ball(#{ x: x, y: 0.15, z: z, w: 0.65, h: 0.5, d: 0.55, turn: x * 60.0, color: "rock", look: "stone" }); }
        "bush" => { solid_ball(#{ x: x, y: 0.3, z: z, w: 0.95, h: 0.8, color: "bush", look: "grass" }); for i in 0..4 { solid_ball(#{ x: x + sin(i * 1.7) * 0.3, y: 0.5, z: z + cos(i * 1.7) * 0.3, size: 0.13, color: "berry" }); } }
        "tree" => { solid_can(#{ x: x, y: 0.45, z: z, w: 0.36, h: 1.0, color: "trunk", look: "wood" }); solid_ball(#{ x: x, y: 1.4, z: z, w: 1.5, h: 1.35, color: "leaves", look: "grass" }); solid_ball(#{ x: x + 0.3, y: 1.9, z: z, size: 0.85, color: "leaves2", look: "grass" }); }
        "house" => {
            solid_block(#{ x: x, y: 0.6, z: z, w: 1.7, h: 1.2, d: 1.4, round: 0.04, color: "wall" });
            for s in [-1, 1] { solid_block(#{ x: x + s * 0.46, y: 1.5, z: z, w: 1.25, h: 0.12, d: 1.65, roll: s * 38, color: "roof", look: "wood" }); }
            solid_block(#{ x: x, y: 0.38, z: z + 0.71, w: 0.4, h: 0.75, d: 0.06, round: 0.03, color: "door", look: "wood" });
            for s in [-1, 1] { solid_block(#{ x: x + s * 0.55, y: 0.7, z: z + 0.71, w: 0.32, h: 0.32, d: 0.05, round: 0.03, color: "lamp", look: "glow" }); }
        }
        _ => {
            solid_can(#{ x: x, y: 1.2, z: z, w: 1.6, h: 2.4, top: 0.86, color: "tower", look: "stone" });
            solid_can(#{ x: x, y: 2.5, z: z, w: 1.8, h: 0.3, color: "tower", look: "stone" });
            solid_can(#{ x: x, y: 3.2, z: z, w: 1.9, h: 1.2, top: 0, color: "roof2" });
            solid_block(#{ x: x, y: 1.4, z: z + 0.76, w: 0.3, h: 0.5, d: 0.08, round: 0.05, color: "lamp", look: "glow" });
        }
    }
}

fn over() {
    rect(0.03, 0.03, 0.27, 0.085, 0.042, "shade");
    text("Stage " + this.stage, 0.165, 0.073, 0.05, "light");
    let left = this.left();
    rect(0.74, 0.03, 0.23, 0.085, 0.042, if left <= 10 && this.phase == "play" { "warn" } else { "shade" });
    text((left / 60) + ":" + (if left % 60 < 10 { "0" } else { "" }) + (left % 60), 0.855, 0.073, 0.05, "light");
    rect(0.1, 0.135, 0.8, 0.066, 0.033, "shade");
    let full = min(this.part() / this.goal(), 1.0);
    if full > 0.05 { rect(0.108, 0.143, 0.784 * full, 0.05, 0.025, "good"); }
    text((this.part() * 100.0).to_int() + "% of " + (this.goal() * 100.0).round().to_int() + "%", 0.5, 0.169, 0.042, "light");
    if this.stick != () {
        ring(this.stick[0] - 0.12, this.stick[1] - 0.12, 0.24, 0.24, 0.012, "stick");
        plain_oval(this.stick[0] + this.pull[0] * 0.07 - 0.05, this.stick[1] + this.pull[1] * 0.07 - 0.05, 0.1, 0.1, "stick");
    } else if this.time < 6.0 && this.phase == "play" { ring(0.38, 1.26, 0.24, 0.24, 0.012, "stick"); plain_oval(0.45, 1.33, 0.1, 0.1, "stick"); }
    if this.phase != "play" && this.wait <= 0.0 {
        let won = this.phase == "won";
        rect(0.09, 0.44, 0.82, 0.61, 0.06, "shade");
        rect(0.11, 0.46, 0.78, 0.57, 0.05, "panel");
        text(if won { "All cleaned up!" } else { "Out of time" }, 0.5, 0.55, 0.074, if won { "button" } else { "heart" });
        goo(#{ name: "cheer", x: 0.4, y: 0.6, size: 0.19, color: "hero", mood: if won { "joy" } else { "sad" } });
        text(this.eaten + " things absorbed", 0.5, 0.835, 0.045, "soft");
        rect(0.2, 0.88, 0.6, 0.13, 0.05, "button");
        text(if won { "Stage " + (this.stage + 1) } else { "Try this stage again" }, 0.5, 0.945, 0.052, "light");
    }
}
