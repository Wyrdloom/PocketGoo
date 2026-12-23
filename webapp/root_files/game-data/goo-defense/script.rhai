// Goo Defense. The field is 9 squares wide (x from 0) and 11 deep (z from 0, towards the player). Foes are
// #{ id, kind, hp, most, far, slow }, where far is how much of the path they've gone, in squares.

fn wide() { 9 }
fn deep() { 11 }

fn start(puzzle) {
    let way = level().way;
    let path = [];
    let x = way[0][0];
    let z = way[0][1];
    path.push([x, z]);
    for at in way {
        while x != at[0] || z != at[1] {
            x += sign_of(at[0] - x);
            z += sign_of(at[1] - z);
            path.push([x, z]);
        }
    }
    #{
        path: path, towers: [], foes: [], shots: [], hearts: setting("hearts"), crystals: setting("crystals"), wave: 0, coming: [], gap: 0.0, rest: 20.0,
        picked: "cannon", chosen: -1, fast: false, next_id: 1, squares: [], time: 0.0, lost: false
    }
}

fn sign_of(v) { if v > 0 { 1 } else if v < 0 { -1 } else { 0 } }
fn luck(n) { ((n * 7919 + 1301) * (n % 13 + 5) % 997).abs() / 997.0 }

/* ---- Towers ---- */

fn about(kind) {
    switch kind {
        "cannon" => #{ cost: 100, hit: 11.0, wait: 0.9, reach: 2.3, name: "Cannon" },
        "slimer" => #{ cost: 150, hit: 5.0, wait: 1.5, reach: 2.0, name: "Slimer" },
        _ => #{ cost: 200, hit: 42.0, wait: 2.1, reach: 3.5, name: "Wizard" }
    }
}

fn hit_of(t) { about(t.kind).hit * [1.0, 1.9, 3.4][t.level - 1] }
fn reach_of(t) { about(t.kind).reach + (t.level - 1) * 0.3 }
fn up_cost(t) { (about(t.kind).cost * [0.9, 1.6][t.level - 1]).to_int() }
fn sell_for(t) { (about(t.kind).cost * [0.7, 1.3, 2.4][t.level - 1]).to_int() }

fn is_free(x, z) {
    if x < 0 || z < 0 || x >= wide() || z >= deep() || this.path.contains([x, z]) { return false; }
    for t in this.towers { if t.x == x && t.z == z { return false; } }
    true
}

/* ---- What can be pressed ---- */

fn spots() {
    let all = [];
    if this.lost { return all; }
    all = this.squares;
    for t in this.towers {
        for i in 0..all.len() { if all[i].at == t.z * wide() + t.x { all[i].label = about(t.kind).name + ", level " + t.level; break; } }
    }
    if this.chosen >= 0 {
        let t = this.towers[this.chosen];
        if t.level < 3 { all.push(#{ id: "upgrade", x: 0.04, y: 1.405, w: 0.36, h: 0.16, label: "Upgrade for " + up_cost(t) + " crystals" }); }
        all.push(#{ id: "sell", x: 0.42, y: 1.405, w: 0.26, h: 0.16, label: "Sell for " + sell_for(t) + " crystals" });
    } else {
        let i = 0;
        for kind in ["cannon", "slimer", "wizard"] {
            all.push(#{ id: kind, x: 0.04 + i * 0.217, y: 1.405, w: 0.205, h: 0.16, label: about(kind).name + ", " + about(kind).cost + " crystals" });
            i += 1;
        }
    }
    all.push(#{ id: "fast", x: 0.71, y: 1.405, w: 0.12, h: 0.16, label: if this.fast { "Slower" } else { "Faster" } });
    if this.coming.len() == 0 && this.wave < setting("waves") { all.push(#{ id: "next", x: 0.845, y: 1.405, w: 0.12, h: 0.16, label: "Next wave now" }); }
    all
}

// Where every free square is on the screen. The camera never moves, so once is enough.
fn find_squares() {
    look();
    for z in 0..deep() { for x in 0..wide() {
        if this.path.contains([x, z]) { continue; }
        let a = on_screen(x - 4.5, 0, z - 6.0);
        let b = on_screen(x - 3.5, 0, z - 5.0);
        this.squares.push(#{ id: "at " + x + " " + z, at: z * wide() + x, x: a.x, y: a.y, w: b.x - a.x, h: b.y - a.y, label: "Grass, row " + (z + 1) + ", column " + (x + 1) });
    } }
}

fn on_spot(id) {
    switch id {
        "cannon" | "slimer" | "wizard" => { this.picked = id; sound("place"); }
        "fast" => { this.fast = !this.fast; }
        "next" => this.call_wave(),
        "upgrade" => {
            let t = this.towers[this.chosen];
            if this.crystals < up_cost(t) { sound("no"); return true; }
            this.crystals -= up_cost(t);
            this.towers[this.chosen].level += 1;
            sound("up");
        }
        "sell" => {
            this.crystals += sell_for(this.towers[this.chosen]);
            this.towers.remove(this.chosen);
            this.chosen = -1;
            sound("sell");
        }
        _ => {
            let at = id.split(" ");
            let x = parse_int(at[1]);
            let z = parse_int(at[2]);
            for i in 0..this.towers.len() {
                if this.towers[i].x == x && this.towers[i].z == z { this.chosen = if this.chosen == i { -1 } else { i }; return true; }
            }
            // (A press beside a chosen tower only lets go of it)
            if this.chosen >= 0 { this.chosen = -1; return true; }
            let cost = about(this.picked).cost;
            if !this.is_free(x, z) || this.crystals < cost {
                sound("no");
                rise("Need " + cost, 0.5, 1.3, 0.07, "bad");
                return true;
            }
            this.crystals -= cost;
            this.towers.push(#{ kind: this.picked, x: x, z: z, level: 1, wait: 0.2, turn: 180.0, kick: 0.0 });
            sound("place");
        }
    }
    true
}

fn on_key(key) {
    switch key {
        "1" => { this.picked = "cannon"; this.chosen = -1; }
        "2" => { this.picked = "slimer"; this.chosen = -1; }
        "3" => { this.picked = "wizard"; this.chosen = -1; }
        "n" => { if this.coming.len() == 0 && this.wave < setting("waves") { this.call_wave(); } }
        "f" => { this.fast = !this.fast; }
        _ => return false
    }
    true
}

/* ---- Waves ---- */

fn call_wave() {
    if this.wave > 0 && this.rest > 1.0 && this.rest < 19.0 { let more = this.rest.to_int() * 2; this.crystals += more; rise("+" + more, 0.9, 1.36, 0.06, "crystal"); }
    this.wave += 1;
    let n = this.wave;
    let list = [];
    for i in 0..5 + n * 4 / 3 {
        list.push(if n > 2 && i % 4 == 3 { "quick" } else if n > 4 && i % 5 == 4 { "tank" } else { "gloom" });
    }
    if n % 5 == 0 { list.push("boss"); }
    this.coming = list;
    this.gap = 0.0;
    this.rest = 20.0;
    sound("wave");
    rise(if n == setting("waves") { "Last wave!" } else { "Wave " + n }, 0.5, 0.6, 0.13, "light");
}

fn send(kind) {
    let hp = 24.0 * level().hard;
    for i in 1..this.wave { hp *= 1.19; }
    hp *= switch kind { "quick" => 0.6, "tank" => 2.6, "boss" => 9.0, _ => 1.0 };
    this.foes.push(#{ id: this.next_id, kind: kind, hp: hp, most: hp, far: 0.0, slow: 0.0 });
    this.next_id += 1;
}

fn pace(kind) { switch kind { "quick" => 1.75, "tank" => 0.7, "boss" => 0.55, _ => 1.0 } }

// Where something that far along the path is, in the scene
fn on_path(far) {
    let i = limit(far.to_int(), 0, this.path.len() - 2);
    let a = this.path[i];
    let b = this.path[i + 1];
    let part = far - i;
    [a[0] + (b[0] - a[0]) * part - 4.0, a[1] + (b[1] - a[1]) * part - 5.5, (b[0] - a[0]) * 1.0, (b[1] - a[1]) * 1.0]
}

fn on_frame(seconds) {
    if this.squares.len() == 0 { this.find_squares(); }
    if this.lost || this.is_won() { return false; }
    seconds = min(seconds, 0.05);
    for i in 0..if this.fast { 3 } else { 1 } { if !this.lost { this.move_on(seconds); } }
    true
}

fn is_won() { this.wave >= setting("waves") && this.coming.len() == 0 && this.foes.len() == 0 && !this.lost }

fn move_on(seconds) {
    this.time += seconds;
    if this.coming.len() > 0 {
        this.gap -= seconds;
        if this.gap <= 0.0 { this.send(this.coming.remove(0)); this.gap = 1.1; }
    } else if this.wave < setting("waves") {
        this.rest -= seconds;
        if this.rest <= 0.0 { this.call_wave(); }
    }

    let end = this.path.len() - 1.0;
    let i = 0;
    while i < this.foes.len() {
        let f = this.foes[i];
        f.slow = max(f.slow - seconds, 0.0);
        f.far += pace(f.kind) * (if f.slow > 0.0 { 0.5 } else { 1.0 }) * seconds;
        if f.far >= end {
            this.hearts -= switch f.kind { "boss" => 10, "tank" => 2, _ => 1 };
            this.foes.remove(i);
            shake(0.5);
            sound("ouch");
            if this.hearts <= 0 { this.hearts = 0; this.lost = true; }
            continue;
        }
        this.foes[i] = f;
        i += 1;
    }

    for i in 0..this.towers.len() {
        let t = this.towers[i];
        t.wait -= seconds;
        t.kick = max(t.kick - seconds * 4.0, 0.0);
        let reach = reach_of(t);
        // The foe in reach that's closest to the crystal
        let best = ();
        for f in this.foes {
            if best != () && f.far < best.far { continue; }
            let p = this.on_path(f.far);
            if distance(p[0], p[1], t.x - 4.0, t.z - 5.5) <= reach { best = f; }
        }
        if best != () {
            let p = this.on_path(best.far);
            t.turn = atan(p[0] - (t.x - 4.0), p[1] - (t.z - 5.5)) * 57.29578;
            if t.wait <= 0.0 {
                t.wait = about(t.kind).wait;
                t.kick = 1.0;
                this.shots.push(#{ kind: t.kind, x: t.x - 4.0, y: 1.0, z: t.z - 5.5, to: best.id, tx: p[0], tz: p[1], hit: hit_of(t) });
                sound("shoot");
            }
        }
        this.towers[i] = t;
    }

    let i = 0;
    while i < this.shots.len() {
        let s = this.shots[i];
        for f in this.foes { if f.id == s.to { let p = this.on_path(f.far); s.tx = p[0]; s.tz = p[1]; } }
        let far = distance(s.x, s.z, s.tx, s.tz);
        let step = (if s.kind == "wizard" { 13.0 } else { 8.0 }) * seconds;
        if far <= step {
            this.shots.remove(i);
            this.land(s);
            continue;
        }
        s.x += (s.tx - s.x) / far * step;
        s.z += (s.tz - s.z) / far * step;
        s.y += (0.35 - s.y) * step / far;
        this.shots[i] = s;
        i += 1;
    }
}

fn land(s) {
    let i = 0;
    while i < this.foes.len() {
        let f = this.foes[i];
        let p = this.on_path(f.far);
        let near = if s.kind == "slimer" { distance(p[0], p[1], s.tx, s.tz) < 1.25 } else { f.id == s.to };
        if near {
            f.hp -= s.hit;
            if s.kind == "slimer" { f.slow = 2.2; }
            if f.hp <= 0.0 {
                let gives = switch f.kind { "quick" => 7, "tank" => 14, "boss" => 80, _ => 8 };
                this.crystals += gives;
                this.foes.remove(i);
                look();
                let at = on_screen(p[0], 0.5, p[1]);
                burst(at.x, at.y, f.kind, 10);
                rise("+" + gives, at.x, at.y - 0.03, 0.045, "crystal");
                sound("pop");
                continue;
            }
            this.foes[i] = f;
        }
        i += 1;
    }
}

fn finished() { if this.lost { "The crystal is lost. You reached wave " + this.wave + "." } else { this.is_won() } }

fn score() { this.wave * 100 + this.hearts }

fn status() { "Wave " + this.wave + " of " + setting("waves") + ". Hearts: " + this.hearts + ". Crystals: " + this.crystals }

/* ---- Drawing. Square x, z is around x - 4, z - 5.5 in the scene. ---- */

fn look() { camera(0, 13.6, 8.6, 0, 0, 0.5, 43); }

fn tree(x, z, size, color) {
    solid_can(#{ x: x, y: size * 0.4, z: z, w: size * 0.24, h: size * 0.8, top: 0.7, color: "wood", look: "wood" });
    solid_ball(#{ x: x, y: size * 1.1, z: z, w: size * 1.15, h: size, color: color, look: "grass" });
}

fn draw_tower(t, x, z, name) {
    let s = sin(t.turn / 57.29578);
    let c = cos(t.turn / 57.29578);
    let big = 0.62 + t.level * 0.07;
    solid_can(#{ x: x, y: 0.17, z: z, w: 0.86, h: 0.36, top: 0.86, round: 0.05, color: "rock", look: "stone" });
    if t.level > 1 { solid_can(#{ x: x, y: 0.35, z: z, w: 0.8, h: 0.08, round: 0.02, color: if t.level == 3 { "gold" } else { "steel" } }); }
    let foot = 0.36;
    solid_goo(#{ name: name, x: x - s * t.kick * 0.1, y: foot, z: z - c * t.kick * 0.1, w: big, h: big * 0.95, turn: t.turn, color: t.kind, mood: if t.kick > 0.3 { "angry" } else { "happy" }, wears: switch t.kind { "wizard" => ["wizard_hat", "wand"], "slimer" => ["sprout"], _ => [] }, loose: 0.6 });
    if t.kind == "cannon" {
        let far = 0.42 - t.kick * 0.14;
        solid_can(#{ x: x + s * far, y: foot + big * 0.3, z: z + c * far, w: 0.26 + t.level * 0.03, h: 0.5, top: 1.15, round: 0.03, turn: t.turn, tilt: 90, color: "steel" });
        solid_can(#{ x: x + s * (far + 0.25), y: foot + big * 0.3, z: z + c * (far + 0.25), w: 0.36 + t.level * 0.03, h: 0.1, round: 0.03, turn: t.turn, tilt: 90, color: if t.level == 3 { "gold" } else { "steel" } });
    }
    if t.kind == "slimer" {
        solid_ball(#{ x: x + s * 0.4, y: foot + big * 0.32 + (1.0 - t.kick) * 0.05, z: z + c * 0.4, size: 0.34 * (1.0 - t.kick * 0.6), color: "slime", look: "jelly" });
    }
}

fn draw() {
    let l = level();
    look();
    solid_block(#{ x: 0, y: -0.6, z: 0, w: 140, h: 0.9, d: 140, color: l.ground2, look: "grass" });
    solid_block(#{ x: 0, y: -0.2, z: 0, w: 9.3, h: 0.36, d: 11.3, color: l.ground, look: "grass" });
    for z in 0..deep() { for x in 0..wide() { if (x + z) % 2 == 0 { solid_block(#{ x: x - 4.0, y: -0.01, z: z - 5.5, w: 0.98, h: 0.04, d: 0.98, color: l.ground2, look: "grass" }); } } }
    for at in this.path { solid_block(#{ x: at[0] - 4.0, y: 0.0, z: at[1] - 5.5, w: 1.02, h: 0.07, d: 1.02, color: l.path, look: "stone" }); }
    for n in 0..34 {
        let side = if n % 2 == 0 { -1 } else { 1 };
        let z = -8.5 + n * 0.47;
        let x = side * (5.5 + luck(n) * 1.6);
        if luck(n + 60) < 0.72 { tree(x, z, 0.8 + luck(n + 30) * 0.6, l.leaves); } else { solid_ball(#{ x: x, y: 0.1, z: z, w: 1.0, h: 0.7, color: "rock", look: "stone" }); }
    }
    // (Fewer further out, for full screen)
    for n in 0..16 { tree((if n % 2 == 0 { -1 } else { 1 }) * (8.5 + luck(n + 90) * 7.0), -8.0 + n * 0.9, 0.9 + luck(n + 110) * 0.6, l.leaves); }
    for n in 0..9 { tree(-5.0 + n * 1.25, -7.4 - luck(n + 7), 1.0 + luck(n) * 0.5, l.leaves); }

    // Flowers and tufts of grass around the lawn, bending in the wind
    for n in 0..22 {
        let side = if n % 2 == 0 { -1 } else { 1 };
        let x = side * (4.72 + luck(n + 210) * 0.5);
        let z = -5.6 + n * 0.55;
        let lean = wave(1.3, n * 0.7) * 9.0;
        if n % 3 == 0 {
            solid_can(#{ x: x, y: 0.2, z: z, w: 0.05, h: 0.34, roll: lean * 0.5, color: "good" });
            solid_ball(#{ x: x - lean * 0.002, y: 0.4, z: z, w: 0.26, h: 0.16, color: ["heart", "light", "gold", "bolt"][n % 4] });
        } else {
            for b in -1..2 { solid_can(#{ x: x + b * 0.09, y: 0.14, z: z, w: 0.1, h: if b == 0 { 0.4 } else { 0.3 }, top: 0.02, roll: lean - b * 20.0, color: l.leaves }); }
        }
    }

    // Where they come from, and the crystal
    let first = this.path[1];
    for s in [-1, 1] { solid_can(#{ x: first[0] - 4.0 + s * 0.62, y: 0.7, z: -5.9, w: 0.4, h: 1.5, color: "rock", look: "stone" }); }
    solid_block(#{ x: first[0] - 4.0, y: 1.5, z: -5.9, w: 1.8, h: 0.36, d: 0.5, round: 0.08, color: "rock", look: "stone" });
    solid_block(#{ x: first[0] - 4.0, y: 0.65, z: -6.05, w: 0.9, h: 1.4, d: 0.1, color: "gloom", look: "glow" });
    let last = this.path[this.path.len() - 1];
    let bob = 0.85 + sin(this.time * 2.0) * 0.08;
    solid_can(#{ x: last[0] - 4.0, y: 0.15, z: last[1] - 5.5, w: 1.1, h: 0.3, top: 0.8, round: 0.05, color: "rock", look: "stone" });
    let home = [last[0] - 4.0, last[1] - 5.5];
    solid_can(#{ x: home[0], y: 0.32, z: home[1], w: 0.74, h: 0.06, round: 0.02, color: "gold" });
    // (Once it's lost it lies there gray, in pieces)
    if this.lost {
        for i in 0..5 { let a = i * 1.3; solid_block(#{ x: home[0] + sin(a) * 0.34, y: 0.42, z: home[1] + cos(a) * 0.3, w: 0.24, h: 0.24, d: 0.12, tilt: -60, roll: i * 53.0, round: 0.03, color: "steel" }); }
    } else {
        // A cut gem that faces you, since you look down on it, with stars around it
        let sway = wave(0.8, 0.0) * 7.0;
        solid_block(#{ x: home[0], y: bob + 0.1, z: home[1], w: 0.56, h: 0.56, d: 0.2, tilt: -52, roll: 45 + sway, round: 0.09, color: "crystal", look: "jelly" });
        solid_block(#{ x: home[0], y: bob + 0.2, z: home[1] + 0.08, w: 0.3, h: 0.3, d: 0.1, tilt: -52, roll: 45 + sway, round: 0.04, color: "crystal2", look: "glow" });
        for i in 0..3 {
            let a = (this.time * 50.0 + i * 120.0) / 57.29578;
            solid_star(#{ x: home[0] + sin(a) * 0.6, y: 0.6 + 0.06 * wave(1.6, i * 2.0), z: home[1] + cos(a) * 0.6, size: 0.2, d: 0.08, tilt: -52, roll: sway * 3.0, color: "crystal2", look: "glow" });
        }
    }

    for i in 0..this.towers.len() {
        let t = this.towers[i];
        draw_tower(t, t.x - 4.0, t.z - 5.5, "tower " + t.x + " " + t.z);
        if i == this.chosen { solid_can(#{ x: t.x - 4.0, y: 0.07, z: t.z - 5.5, w: reach_of(t) * 2.0, h: 0.04, color: "reach" }); }
    }
    for f in this.foes {
        let p = this.on_path(f.far);
        let size = switch f.kind { "quick" => 0.58, "tank" => 0.92, "boss" => 1.35, _ => 0.72 };
        let hop = abs(sin(f.far * 5.0)) * 0.12;
        solid_goo(#{ name: "foe" + f.id, x: p[0], y: 0.04 + hop, z: p[1], w: size * (1.12 - hop), h: size * (0.9 + hop), turn: atan(p[2], p[3]) * 57.29578, color: f.kind, mood: if this.lost { "joy" } else if f.slow > 0.0 { "worried" } else { "angry" }, eyes: if f.kind == "quick" { "slits" } else if f.kind == "tank" { "one" } else { "round" }, wears: switch f.kind { "boss" => ["crown"], "tank" => ["horns"], _ => [] } });
        if f.slow > 0.0 { solid_ball(#{ x: p[0], y: 0.06, z: p[1], w: size * 1.7, h: 0.08, color: "slime", look: "jelly" }); }
    }
    for s in this.shots {
        switch s.kind {
            "wizard" => solid_star(#{ x: s.x, y: s.y, z: s.z, size: 0.42, d: 0.16, tilt: -50, roll: this.time * 700.0, color: "bolt", look: "glow" }),
            "slimer" => solid_ball(#{ x: s.x, y: s.y, z: s.z, size: 0.34, color: "slime", look: "jelly" }),
            _ => solid_ball(#{ x: s.x, y: s.y, z: s.z, size: 0.24, color: "shot", look: "jelly" })
        }
    }

    /* Over the scene */
    for f in this.foes {
        if f.hp >= f.most { continue; }
        let p = this.on_path(f.far);
        let at = on_screen(p[0], (switch f.kind { "boss" => 2.0, "tank" => 1.4, _ => 0.95 }), p[1]);
        let w = if f.kind == "boss" { 0.12 } else { 0.07 };
        plain_rect(at.x - w / 2.0, at.y, w, 0.013, "dark");
        plain_rect(at.x - w / 2.0, at.y, w * f.hp / f.most, 0.013, "good");
    }
    rect(0.03, 0.03, 0.27, 0.095, 0.047, "panel");
    picture("heart", 0.05, 0.047, 0.062, 0.062, "heart");
    text_left("" + this.hearts, 0.13, 0.08, 0.06, "ink");
    rect(0.34, 0.03, 0.32, 0.095, 0.047, "panel");
    text("Wave " + this.wave + "/" + setting("waves"), 0.5, 0.08, 0.05, "ink");
    rect(0.7, 0.03, 0.27, 0.095, 0.047, "panel");
    picture("gem", 0.72, 0.046, 0.06, 0.064, "crystal");
    text_left("" + this.crystals, 0.79, 0.08, 0.06, "ink");
    if this.coming.len() == 0 && this.wave < setting("waves") && !this.lost {
        rect(0.27, 0.14, 0.46, 0.065, 0.032, "dark");
        text("Next wave in " + this.rest.to_int(), 0.5, 0.174, 0.036, "light");
    }

    rect(0.015, 1.385, 0.97, 0.2, 0.05, "dark");
    if this.chosen >= 0 {
        let t = this.towers[this.chosen];
        if t.level < 3 {
            rect(0.04, 1.405, 0.36, 0.16, 0.03, if this.crystals >= up_cost(t) { "button" } else { "off" });
            text("Upgrade", 0.22, 1.455, 0.056, "ink");
            picture("gem", 0.14, 1.495, 0.045, 0.048, "cannon");
            text_left("" + up_cost(t), 0.195, 1.522, 0.05, "ink");
        } else { text("Best level", 0.22, 1.485, 0.056, "light"); }
        rect(0.42, 1.405, 0.26, 0.16, 0.03, "panel");
        text("Sell", 0.55, 1.455, 0.056, "ink");
        picture("gem", 0.475, 1.495, 0.045, 0.048, "crystal");
        text_left("" + sell_for(t), 0.53, 1.522, 0.05, "ink");
    } else {
        let i = 0;
        for kind in ["cannon", "slimer", "wizard"] {
            let x = 0.04 + i * 0.217;
            let can = this.crystals >= about(kind).cost;
            rect(x, 1.405, 0.205, 0.16, 0.03, if can { "panel" } else { "off" });
            if this.picked == kind { frame(x, 1.405, 0.205, 0.16, 0.03, 0.012, "button"); }
            goo(#{ x: x + 0.058, y: 1.415, size: 0.09, color: kind, mood: if can { "happy" } else { "sleepy" } });
            if kind == "wizard" { triangle(x + 0.075, 1.4, 0.056, 0.045, "gloom"); }
            if kind == "slimer" { oval(x + 0.095, 1.405, 0.04, 0.02, "good"); }
            if kind == "cannon" { rect(x + 0.13, 1.462, 0.05, 0.03, 0.006, "steel"); }
            picture("gem", x + 0.035, 1.515, 0.038, 0.04, "crystal");
            text_left("" + about(kind).cost, x + 0.08, 1.537, 0.044, "ink");
            i += 1;
        }
    }
    rect(0.71, 1.405, 0.12, 0.16, 0.03, if this.fast { "button" } else { "panel" });
    picture("fast", 0.735, 1.45, 0.07, 0.07, "ink");
    if this.coming.len() == 0 && this.wave < setting("waves") {
        rect(0.845, 1.405, 0.12, 0.16, 0.03, "good");
        picture("next", 0.872, 1.45, 0.068, 0.07, "light");
    }
}
