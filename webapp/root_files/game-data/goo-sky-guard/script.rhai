// Goo Sky Guard. Places are on the board, 1 wide, and the ground is at 1.27. `houses` says which of the six stand. `slings` are how
// many splats the three slingshots have. `falls` come down from `fx` to `tx`, and `part` is how far each has got. `shots` fly
// to where they burst, and `bursts` grow and fade.

fn start(puzzle) {
    let game = #{ wave: 1, score: 0, best: 0, from: 0, houses: [true, true, true, true, true, true] };
    game.build();
    game
}

fn floor_y() { 1.27 }
fn house_x(i) { [0.17, 0.28, 0.39, 0.61, 0.72, 0.83][i] }
fn sling_x(i) { [0.06, 0.5, 0.94][i] }
fn big() { 0.105 }

fn build() {
    this.phase = "play"; this.time = 0.0; this.wait = 0.0; this.slings = [10, 10, 10]; this.falls = []; this.shots = []; this.bursts = []; this.sight = [0.5, 0.6]; this.keys = false; this.popped = 0; this.slow = 0.0; this.sum = 0; this.back = -1; this.last = 1;
    if this.wave % 5 == 1 { this.from = this.score; }
    // Who falls, and when
    let n = min(7 + this.wave * 2, 27);
    this.coming = [];
    for i in 0..n {
        let kind = "spike";
        let luck = random();
        if this.wave > 1 && luck < 0.16 { kind = "split"; } else if this.wave > 3 && luck < 0.3 { kind = "tough"; } else if this.wave > 2 && luck < 0.42 { kind = "quick"; }
        // They come in small groups, with a rest between
        this.coming.push(#{ kind: kind, at: 1.0 + (i / 4) * max(4.2 - this.wave * 0.14, 2.2) + (i % 4) * max(0.7 - this.wave * 0.03, 0.25) });
    }
    if this.wave % 2 == 0 { this.coming.push(#{ kind: "gift", at: 5.0 + random() * 4.0 }); this.coming.sort(|a, b| if a.at < b.at { -1 } else if a.at > b.at { 1 } else { 0 }); }
}

fn standing() { let n = 0; for h in this.houses { if h { n += 1; } } n }
fn splats() { this.slings[0] + this.slings[1] + this.slings[2] }

/* ---- Launching ---- */

fn on_press(x, y) {
    if this.phase != "play" || y > floor_y() - 0.06 { return false; }
    this.keys = false; this.sight = [x, y];
    this.launch(x, y);
    true
}

fn launch(x, y) {
    let best = 9.0;
    let from = -1;
    for i in 0..3 { let far = distance(sling_x(i), floor_y(), x, y); if this.slings[i] > 0 && far < best { best = far; from = i; } }
    if from < 0 { sound("none"); rise("Out of splats", 0.5, 1.12, 0.05, "light"); return; }
    this.slings[from] -= 1;
    let sx = sling_x(from);
    this.shots.push(#{ x: sx, y: floor_y() - 0.09, fx: sx, tx: x, ty: y });
    this.last = from;
    sound("go");
}

fn on_key(key) {
    if this.phase != "play" { return false; }
    if key == " " { this.keys = true; this.launch(this.sight[0], this.sight[1]); return true; }
    if ["ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight"].contains(key) { this.keys = true; return true; }
    false
}

fn spots() { if this.phase == "play" || this.wait > 0.0 { [] } else { [#{ id: "on", x: 0.2, y: 0.88, w: 0.6, h: 0.13, label: if this.phase == "won" { "Wave " + (this.wave + 1) } else { "Play again from wave " + this.again() } }] } }
fn again() { (this.wave - 1) / 5 * 5 + 1 }

fn on_spot(id) {
    sound("tap");
    if this.phase == "won" { this.wave += 1; }
    else { this.wave = this.again(); this.score = this.from; this.houses = [true, true, true, true, true, true]; }
    this.build();
    true
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    seconds = min(seconds, 0.05);
    this.wait = max(this.wait - seconds, 0.0);
    if this.phase != "play" { this.fade(seconds); return true; }
    if this.keys {
        let by = seconds * 0.75;
        if held("ArrowLeft") { this.sight[0] = max(this.sight[0] - by, 0.02); }
        if held("ArrowRight") { this.sight[0] = min(this.sight[0] + by, 0.98); }
        if held("ArrowUp") { this.sight[1] = max(this.sight[1] - by, 0.14); }
        if held("ArrowDown") { this.sight[1] = min(this.sight[1] + by, floor_y() - 0.08); }
    }
    this.time += seconds;
    this.slow = max(this.slow - seconds, 0.0);
    while this.coming.len() > 0 && this.coming[0].at <= this.time { this.drop(this.coming[0].kind); this.coming.remove(0); }
    this.shoot(seconds);
    this.fade(seconds);
    this.fall(seconds * (if this.slow > 0.0 { 0.35 } else { 1.0 }));
    if this.phase == "play" && this.coming.len() == 0 && this.falls.len() == 0 && this.shots.len() == 0 && this.bursts.len() == 0 { this.count_up(); }
    true
}

fn drop(kind) {
    let to = [];
    for i in 0..6 { to.push(house_x(i)); if this.houses[i] { to.push(house_x(i)); } }
    let tx = if kind == "gift" { 0.2 + random() * 0.6 } else { to[random(to.len())] };
    let speed = (0.088 + min(this.wave, 20) * 0.0055) * (switch kind { "quick" => 1.6, "tough" => 0.8, "gift" => 1.25, _ => 1.0 }) * (0.9 + random() * 0.2);
    let fx = limit(tx + (random() - 0.5) * 0.9, 0.05, 0.95);
    this.falls.push(#{ kind: kind, fx: fx, fy: -0.04, tx: tx, part: 0.0, speed: speed / 1.31, hp: if kind == "tough" { 2 } else { 1 }, safe: 0.0, turn: random(360) });
}

fn at(f) { [f.fx + (f.tx - f.fx) * f.part, f.fy + (floor_y() - 0.02 - f.fy) * f.part] }

fn fall(seconds) {
    let i = 0;
    while i < this.falls.len() {
        let f = this.falls[i];
        f.part += f.speed * seconds;
        f.safe = max(f.safe - seconds, 0.0);
        this.falls[i].part = f.part;
        this.falls[i].safe = f.safe;
        let p = at(f);
        // Caught in a burst?
        let caught = false;
        if f.safe <= 0.0 { for b in this.bursts { let r = b.most * size_of(b.age / b.long) + 0.018; if abs(p[0] - b.x) < r && distance(p[0], p[1], b.x, b.y) < r { caught = true; break; } } }
        if caught {
            if f.hp > 1 { this.falls[i].hp -= 1; this.falls[i].safe = 1.2; sound("tough"); burst(p[0], p[1], "tough", 8); i += 1; continue; }
            this.falls.remove(i);
            if f.kind == "gift" { this.gift(p); continue; }
            this.popped += 1;
            let worth = switch f.kind { "split" => 40, "tough" => 50, "quick" => 35, _ => 25 };
            this.score += worth;
            sound("pop"); burst(p[0], p[1], f.kind, 14); rise("" + worth, p[0], p[1], 0.036, "light");
            this.bursts.push(#{ x: p[0], y: p[1], age: 0.0, long: 0.65, most: 0.06 });
            continue;
        }
        if f.kind == "split" && f.part > 0.42 {
            // Three smaller ones go on from here
            this.falls.remove(i);
            sound("split"); burst(p[0], p[1], "split", 12);
            for k in 0..3 { let tx = house_x(random(6)); this.falls.push(#{ kind: "spike", fx: p[0], fy: p[1], tx: tx, part: 0.0, speed: f.speed * 1.31 / (floor_y() - p[1]) , hp: 1, safe: 0.0, turn: k * 40 }); }
            continue;
        }
        if f.part >= 1.0 {
            this.falls.remove(i);
            if f.kind == "gift" { continue; }
            burst(p[0], p[1], "glow", 26); sound("land"); shake(0.6);
            for h in 0..6 { if this.houses[h] && abs(house_x(h) - f.tx) < 0.03 { this.houses[h] = false; burst(p[0], p[1] - 0.03, "wall", 20); rise("Oh no!", limit(p[0], 0.15, 0.85), p[1] - 0.12, 0.05, "light"); } }
            if this.standing() == 0 { this.phase = "lost"; this.wait = 1.4; this.best = max(this.best, this.score); sound("lose"); return; }
            continue;
        }
        i += 1;
    }
}

fn gift(p) {
    sound("gift"); burst(p[0], p[1], "star", 30);
    let gone = -1;
    for h in 0..6 { if !this.houses[h] { gone = h; } }
    if gone >= 0 && random(2) == 0 { this.houses[gone] = true; rise("A house is back!", 0.5, p[1], 0.06, "star"); burst(house_x(gone), floor_y() - 0.05, "star", 20); }
    else if random(2) == 0 { this.slow = 6.0; rise("Slow time!", 0.5, p[1], 0.065, "star"); }
    else { for i in 0..3 { this.slings[i] += 3; } rise("+9 splats", 0.5, p[1], 0.065, "star"); }
}

fn shoot(seconds) {
    let i = 0;
    while i < this.shots.len() {
        let s = this.shots[i];
        let far = distance(s.x, s.y, s.tx, s.ty);
        let by = 1.5 * seconds;
        if far <= by { this.shots.remove(i); this.bursts.push(#{ x: s.tx, y: s.ty, age: 0.0, long: 1.15, most: big() }); sound("burst"); continue; }
        this.shots[i].x += (s.tx - s.x) / far * by;
        this.shots[i].y += (s.ty - s.y) / far * by;
        i += 1;
    }
}

// How large a burst is, at a part of its time
fn size_of(t) { if t < 0.3 { let u = 1.0 - t / 0.3; 1.0 - u * u } else if t < 0.65 { 1.0 } else { max(1.0 - (t - 0.65) / 0.35, 0.0) } }

fn fade(seconds) { let i = 0; while i < this.bursts.len() { this.bursts[i].age += seconds; if this.bursts[i].age >= this.bursts[i].long { this.bursts.remove(i); } else { i += 1; } } }

fn count_up() {
    this.sum = this.standing() * 100 + this.splats() * 5;
    this.score += this.sum;
    this.best = max(this.best, this.score);
    // A new house after every third wave
    this.back = -1;
    if this.wave % 3 == 0 { for h in 0..6 { if !this.houses[h] { this.houses[h] = true; this.back = h; burst(house_x(h), floor_y() - 0.05, "star", 20); break; } } }
    this.phase = "won"; this.wait = 0.9;
    sound("win");
}

fn finished() { false }
fn status() { "Wave " + this.wave + ". " + this.score + " points, " + this.standing() + " houses, " + this.splats() + " splats left" }

/* ---- Drawing ---- */

fn draw() {
    // The sky, in bands from night to dusk
    for i in 0..68 { let t = i / 67.0; plain_rect(-0.6, i * 0.02 - 0.1, 2.2, 0.021, if t < 0.6 { mix("night", "night2", t / 0.6) } else { mix("night2", "dusk", (t - 0.6) / 0.4 * 0.75) }); }
    for i in 0..46 { let x = (i * 0.7548777) % 1.0 * 1.3 - 0.15; let y = (i * 0.5698403) % 1.0 * 0.95; let s = 0.004 + (i % 4) * 0.0016; plain_oval(x, y, s, s, fade("light", 0.45 + wave(1.0 + i % 3, i) * 0.35)); }
    glow(0.76, 0.17, 0.13, 0.13, 0.1, fade("moon", 0.5));
    oval(0.76, 0.17, 0.13, 0.13, "moon");
    for c in [[0.79, 0.2, 0.03], [0.835, 0.245, 0.022], [0.8, 0.255, 0.015]] { plain_oval(c[0], c[1], c[2], c[2], mix("moon", "soft", 0.22)); }
    for i in 0..7 { plain_oval(i * 0.3 - 0.55, 1.04 + (i % 3) * 0.045, 0.62, 0.62, "hill"); }
    for i in 0..8 { plain_oval(i * 0.26 - 0.55, 1.13 + (i % 2) * 0.03, 0.48, 0.5, "hill2"); }
    // The ground
    plain_rect(-0.6, floor_y(), 2.2, 0.5, "soil");
    rect(-0.6, floor_y() - 0.012, 2.2, 0.05, 0.02, "ground");
    line(-0.6, floor_y() - 0.01, 1.6, floor_y() - 0.01, 0.008, "ground2");
    for i in 0..9 { plain_oval(i * 0.28 - 0.6, floor_y() + 0.13 + (i % 3) * 0.02, 0.42, 0.4, mix("soil", "ink", 0.28)); }
    for i in 0..14 { let x = (i * 0.37) % 1.3 - 0.15; let y = floor_y() + 0.11 + (i * 0.23) % 0.14; let s = 0.02 + (i % 3) * 0.009; if i % 3 == 0 { oval(x, y, s * 1.4, s, "rubble"); } else { plain_oval(x, y, s * 1.6, s, mix("soil", "ink", 0.45)); } }
    for i in 0..60 { let x = i * 0.037 - 0.6; line(x, floor_y() - 0.004, x + wave(1.4, i * 0.6) * 0.007, floor_y() - 0.022 - (i % 4) * 0.004, 0.006, if i % 2 == 0 { "ground" } else { "ground2" }); }
    for i in 0..6 { this.house(i); }
    for i in 0..3 { this.sling(i); }
    // Trails first, so everything else is over them
    for f in this.falls {
        if f.kind == "gift" { continue; }
        let p = at(f);
        for k in 0..7 { let a = max(f.part - k * 0.028, 0.0); let b = max(f.part - (k + 1) * 0.028, 0.0); if a == b { break; } let q = f; q.part = a; let q2 = f; q2.part = b; let u = at(q); let v = at(q2); line(u[0], u[1], v[0], v[1], 0.015 - k * 0.0018, fade(f.kind, 0.55 - k * 0.07)); }
    }
    for s in this.shots {
        line(s.x, s.y, s.fx + (s.x - s.fx) * 0.72, floor_y() - 0.09 + (s.y - floor_y() + 0.09) * 0.72, 0.012, fade("shot", 0.4));
        glow(s.x - 0.016, s.y - 0.016, 0.032, 0.032, 0.03, fade("shot", 0.6));
        oval(s.x - 0.016, s.y - 0.016, 0.032, 0.032, "shot");
        let c = 0.018;
        line(s.tx - c, s.ty - c, s.tx + c, s.ty + c, 0.005, fade("light", 0.75)); line(s.tx - c, s.ty + c, s.tx + c, s.ty - c, 0.005, fade("light", 0.75));
    }
    for b in this.bursts {
        let r = b.most * size_of(b.age / b.long);
        if r < 0.004 { continue; }
        glow(b.x - r, b.y - r, r * 2, r * 2, r * 0.7, fade("burst", 0.5));
        // A splat of goo: a round middle, with drops at its edge
        for k in 0..9 { let a = k * 0.698 + b.x * 9.0; let far = r * (0.72 + (k * 5 % 3) * 0.1); let d = r * (0.5 - (k * 7 % 4) * 0.06); plain_oval(b.x + sin(a) * far - d / 2, b.y + cos(a) * far - d / 2, d, d, fade("burst", 0.85)); }
        plain_oval(b.x - r * 0.82, b.y - r * 0.82, r * 1.64, r * 1.64, fade("burst", 0.9));
        plain_oval(b.x - r * 0.5, b.y - r * 0.5, r, r, fade("burst2", 0.8));
    }
    for f in this.falls {
        let p = at(f);
        if f.kind == "gift" { let s = 0.075 + wave(4.0, 0.0) * 0.006; glow(p[0] - 0.03, p[1] - 0.03, 0.06, 0.06, 0.05, fade("star", 0.6)); sign("star", p[0] - s / 2, p[1] - s / 2, s, s, "star"); continue; }
        let s = switch f.kind { "tough" => 0.062, "split" => 0.058, "quick" => 0.04, _ => 0.046 };
        for k in 0..8 { let a = (k * 45 + f.turn + this.time * 90.0) * 0.0174533; line(p[0], p[1], p[0] + sin(a) * s * 0.78, p[1] + cos(a) * s * 0.78, s * 0.2, mix(f.kind, "ink", 0.35)); }
        goo(#{ x: p[0] - s / 2, y: p[1] - s / 2, size: s, color: f.kind, mood: if f.safe > 0.0 { "surprised" } else { "angry" }, eyes: if f.kind == "quick" { "one" } else { "slits" } });
        if f.hp > 1 { ring(p[0] - s * 0.62, p[1] - s * 0.62, s * 1.24, s * 1.24, 0.005, fade("light", 0.6)); }
    }
    if this.keys && this.phase == "play" {
        let x = this.sight[0];
        let y = this.sight[1];
        ring(x - 0.035, y - 0.035, 0.07, 0.07, 0.007, "sight");
        for w in [[-1, 0], [1, 0], [0, -1], [0, 1]] { line(x + w[0] * 0.022, y + w[1] * 0.022, x + w[0] * 0.052, y + w[1] * 0.052, 0.006, "sight"); }
    }
    this.over();
}

fn house(i) {
    let x = house_x(i);
    let y = floor_y();
    if !this.houses[i] {
        for k in 0..3 { rect(x - 0.035 + k * 0.024, y - 0.018 - (k % 2) * 0.01, 0.026, 0.024, 0.004, "rubble", k * 25 - 20); }
        for k in 0..2 { let u = (this.time * 0.3 + k * 0.5 + i * 0.2) % 1.0; plain_oval(x - 0.01 + sin(u * 6.0) * 0.01, y - 0.03 - u * 0.09, 0.02 + u * 0.025, 0.02 + u * 0.025, fade("tough", 0.45 * (1.0 - u))); }
        return;
    }
    let w = [0.076, 0.07, 0.08, 0.08, 0.07, 0.076][i];
    let h = [0.062, 0.078, 0.058, 0.066, 0.056, 0.076][i];
    rect(x - w / 2, y - h, w, h + 0.004, 0.006, ["wall", "wall2", "wall3"][i % 3]);
    triangle(x - w * 0.66, y - h - 0.045, w * 1.32, 0.05, ["roof", "roof2", "roof3"][(i + i / 3) % 3]);
    rect(x - w * 0.38, y - 0.036, w * 0.28, 0.038, 0.005, "door");
    glow(x + w * 0.06, y - h * 0.72, w * 0.28, 0.022, 0.012, fade("window", 0.5));
    rect(x + w * 0.06, y - h * 0.72, w * 0.28, 0.022, 0.004, "window");
    // Whoever lives there looks out while it's quiet
    goo(#{ name: "home" + i, x: x + w * 0.1, y: y - 0.031, size: 0.03, color: ["hero", "star", "split", "ground2", "quick", "spike"][i], mood: if this.falls.len() > 4 { "worried" } else { "happy" } });
}

fn sling(i) {
    let x = sling_x(i);
    let y = floor_y();
    oval(x - 0.058, y - 0.03, 0.116, 0.06, "ground");
    line(x, y - 0.015, x, y - 0.06, 0.016, "wood");
    for s in [-1, 1] { line(x, y - 0.055, x + s * 0.028, y - 0.105, 0.013, "wood"); }
    line(x - 0.027, y - 0.1, x + 0.027, y - 0.1, 0.006, "band");
    if this.slings[i] > 0 { goo(#{ name: "sling" + i, x: x - 0.024, y: y - 0.135, size: 0.048, color: "hero", mood: "happy" }); }
    rect(x - 0.047, y + 0.045, 0.094, 0.052, 0.024, "shade");
    text("" + this.slings[i], x, y + 0.073, 0.04, if this.slings[i] < 3 { "quick" } else { "light" });
}

fn over() {
    rect(0.03, 0.03, 0.27, 0.08, 0.04, "shade");
    text("Wave " + this.wave, 0.165, 0.071, 0.046, "light");
    rect(0.33, 0.03, 0.34, 0.08, 0.04, "shade");
    text("" + this.score, 0.5, 0.071, 0.05, "light");
    rect(0.7, 0.03, 0.27, 0.08, 0.04, "shade");
    goo(#{ name: "left", x: 0.722, y: 0.042, size: 0.055, color: "spike", mood: "angry", eyes: "slits" });
    text("" + (this.coming.len() + this.falls.len()), 0.87, 0.071, 0.046, "light");
    if this.phase == "play" && this.time < 3.5 && this.wave == 1 && this.shots.len() == 0 { rect(0.13, 0.62, 0.74, 0.09, 0.045, "shade"); text("Tap ahead of the falling blobs", 0.5, 0.666, 0.042, "light"); }
    if this.phase != "play" && this.wait <= 0.0 {
        let won = this.phase == "won";
        rect(0.09, 0.34, 0.82, 0.7, 0.06, "shade");
        rect(0.11, 0.36, 0.78, 0.66, 0.05, "panel");
        text(if won { "Wave " + this.wave + " is over" } else { "The village has fallen" }, 0.5, 0.445, 0.062, if won { "button" } else { "bad" });
        if won {
            for h in 0..6 { goo(#{ name: "safe" + h, x: 0.18 + h * 0.108, y: 0.5, size: 0.095, color: if this.houses[h] { ["hero", "star", "split", "ground2", "quick", "spike"][h] } else { "tough" }, mood: if this.houses[h] { "joy" } else { "sad" } }); }
            text("Houses and splats left: +" + this.sum, 0.5, 0.67, 0.042, "ink");
            text(if this.back >= 0 { "A house was built again" } else { "Best score " + this.best }, 0.5, 0.755, 0.04, "soft");
        } else {
            goo(#{ name: "cheer", x: 0.41, y: 0.49, size: 0.18, color: "hero", mood: "sad" });
            text(this.score + " points", 0.5, 0.735, 0.056, "ink");
            text(if this.score >= this.best { "That's your best score!" } else { "Best score " + this.best }, 0.5, 0.81, 0.04, "soft");
        }
        rect(0.2, 0.88, 0.6, 0.12, 0.05, "button");
        text(if won { "Wave " + (this.wave + 1) } else { "Play from wave " + this.again() }, 0.5, 0.942, 0.05, "light");
    }
}
