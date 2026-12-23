// Goo Knight: a stage is a row of towers, each a list of rooms from the ground up: #{ kind, n, done }. A room has a "foe" or
// the "king" with a number, a "double" potion, or "poison". The knight is in room `at` of tower `now`, or outside with -1.

fn start(puzzle) {
    let game = #{ stage: 1, towers: [], now: 0, at: -1, hero: 0, phase: "play", moves: 0 };
    game.lay_out();
    game
}

// What a room makes of a number, or 0 when the room wins.
fn after(count, room) {
    switch room.kind {
        "double" => count * 2,
        "poison" => (count + 1) / 2,
        _ => if count > room.n { count + room.n } else { 0 }
    }
}

// The most someone can leave a tower with. More never does harm, so the best way to have cleared some rooms is always part
// of the best way to clear them all.
fn best_of(rooms, count) {
    let all = 1 << rooms.len();
    let best = [];
    for i in 0..all { best.push(0); }
    best[0] = count;
    for done in 0..all {
        if best[done] == 0 { continue; }
        for i in 0..rooms.len() {
            let bit = 1 << i;
            if (done & bit) != 0 { continue; }
            best[done | bit] = max(best[done | bit], after(best[done], rooms[i]));
        }
    }
    best[all - 1]
}

fn lay_out() {
    this.towers = [];
    let count = setting("begin");
    let best = count;
    let stage = this.stage;
    for t in 0..2 + min(stage / 4, 2) {
        let rooms = [];
        let doubled = false;
        let poisoned = false;
        for i in 0..min(2 + (stage + t) / 2, 5) {
            // The order these are made in is one that works
            let kind = random();
            let room = if stage > 1 && i > 0 && !doubled && kind < 0.28 { doubled = true; #{ kind: "double", n: 0, done: false } }
                else if stage > 2 && !poisoned && kind > 0.8 { poisoned = true; #{ kind: "poison", n: 0, done: false } }
                else { #{ kind: "foe", n: limit((count * (0.2 + random() * 0.75)).to_int(), 1, count - 1), done: false, look: random(4) + 1 } };
            count = after(count, room);
            rooms.push(room);
        }
        rooms = shuffled(rooms);
        best = best_of(rooms, best);
        this.towers.push(rooms);
    }
    // At first any order that works will do for the king, and later only the better ones.
    let easy = count * 0.85;
    let king = (easy + (best * 0.98 - easy) * min((stage - 1) * 0.08, 0.9)).to_int();
    this.towers.push([#{ kind: "king", n: limit(king, 1, best - 1), done: false }]);
    this.again();
}

fn again() {
    for t in 0..this.towers.len() { for i in 0..this.towers[t].len() { this.towers[t][i].done = false; } }
    this.now = 0;
    this.at = -1;
    this.hero = setting("begin");
    this.phase = "play";
}

/* ---- Playing ---- */

fn tall() { 1.06 }
fn tower_x() { 3.3 }

fn look() { camera_flat(2.5, 3.1 + 1.5, 12.0, 2.5, 3.1, 0.0, 5.0); }

fn about(room) {
    switch room.kind { "double" => "Potion that doubles your number", "poison" => "Poison that halves your number", "king" => "The king, " + room.n, _ => "Goo with " + room.n }
}

fn spots() {
    if this.phase != "play" { return [#{ id: "go", x: 0.2, y: 0.8, w: 0.6, h: 0.13, label: if this.phase == "won" { "Stage " + (this.stage + 1) } else { "Try this stage again" } }]; }
    look();
    let all = [];
    let rooms = this.towers[this.now];
    for i in 0..rooms.len() {
        if rooms[i].done { continue; }
        let high = if rooms[i].kind == "king" { 2.4 } else { tall() };
        let top = on_screen(tower_x() - 1.25, i * tall() + high, 0.0);
        let low = on_screen(tower_x() + 1.25, i * tall() + 0.06, 0.0);
        all.push(#{ id: "room" + i, x: top.x, y: top.y, w: low.x - top.x, h: low.y - top.y, label: "Floor " + (i + 1) + ". " + about(rooms[i]) });
    }
    all
}

fn on_spot(id) {
    if id == "go" {
        sound("tap");
        if this.phase == "won" { this.stage += 1; this.lay_out(); } else { this.again(); }
        return "keep";
    }
    let i = parse_int(id.sub_string(4));
    let room = this.towers[this.now][i];
    look();
    let seen = on_screen(tower_x() + 0.5, i * tall() + 0.5, 0.0);
    let was = this.hero;
    this.at = i;
    this.moves += 1;
    this.hero = after(this.hero, room);
    if this.hero == 0 {
        this.hero = was;
        this.phase = "lost";
        sound("lose");
        shake(0.6);
        burst(on_screen(tower_x() - 0.5, 0.0, 0.0).x, seen.y, "hero", 24);
        return true;
    }
    this.towers[this.now][i].done = true;
    switch room.kind {
        "double" => { sound("drink"); burst(seen.x, seen.y, "double", 20); rise("×2", seen.x, seen.y, 0.12, "good"); }
        "poison" => { sound("poison"); burst(seen.x, seen.y, "poison", 20); rise("÷2", seen.x, seen.y, 0.12, "bad"); }
        _ => { sound("beat"); burst(seen.x, seen.y, if room.kind == "king" { "king" } else { "foe" + room.look }, 26); rise("+" + room.n, seen.x, seen.y, 0.1, "good"); }
    }
    for r in this.towers[this.now] { if !r.done { return true; } }
    if room.kind == "king" {
        this.phase = "won";
        sound("win");
        shake(0.5);
        for k in 0..4 { burst(0.2 + k * 0.2, 0.5, ["hero", "gold", "king", "double"][k], 24); }
    } else {
        this.now += 1;
        this.at = -1;
    }
    true
}

fn finished() { false }

fn status() {
    let king = this.towers[this.towers.len() - 1][0].n;
    "Stage " + this.stage + ". You have " + this.hero + ", and the king has " + king
}

/* ---- Drawing ---- */

fn tag(says, x, y, color, size) {
    let spot = on_screen(x, y, 0.6);
    let w = size * (0.75 + says.len() * 0.6);
    rect(spot.x - w / 2, spot.y - size * 0.65, w, size * 1.3, size * 0.6, color);
    text(says, spot.x, spot.y, size, "light");
}

fn bottle(x, y, color) {
    solid_ball(#{ x: x, y: y + 0.29, z: 0.1, size: 0.52, color: color, look: "jelly" });
    solid_can(#{ x: x, y: y + 0.6, z: 0.1, w: 0.2, h: 0.24, round: 0.03, color: color, look: "jelly" });
    solid_can(#{ x: x, y: y + 0.75, z: 0.1, w: 0.17, h: 0.12, color: "cork", look: "wood" });
}

fn tower(t, slide) {
    let rooms = this.towers[t];
    let x = tower_x() + slide;
    let king = rooms[0].kind == "king";
    let high = if king { 2.5 } else { rooms.len() * tall() };
    solid_block(#{ x: x, y: high / 2, z: -0.95, w: 2.7, h: high, d: 0.3, color: "back", look: "stone" });
    for s in [-1, 1] { solid_block(#{ x: x + s * 1.38, y: high / 2, z: -0.25, w: 0.26, h: high, d: 1.7, color: "stone", look: "stone" }); }
    solid_block(#{ x: x, y: high + 0.09, z: -0.2, w: 3.1, h: 0.2, d: 2.0, round: 0.05, color: "stone", look: "stone" });
    for i in 0..5 { solid_block(#{ x: x - 1.36 + i * 0.68, y: high + 0.32, z: 0.6, w: 0.38, h: 0.3, d: 0.3, round: 0.04, color: "stone", look: "stone" }); }
    solid_can(#{ x: x, y: high + 0.75, z: -0.5, w: 1.9, h: 1.1, top: 0, color: if king { "kingroof" } else { "roof" } });
    for i in 0..rooms.len() {
        let y = i * tall();
        let room = rooms[i];
        if i > 0 { solid_block(#{ x: x, y: y, z: -0.2, w: 2.55, h: 0.13, d: 1.6, round: 0.02, color: "beam", look: "wood" }); }
        if i % 2 == 0 && (room.kind == "foe" || king) { solid_block(#{ x: x, y: y + 0.66, z: -0.78, w: 0.36, h: 0.46, d: 0.06, round: 0.03, color: "lamp", look: "glow" }); }
        if room.done { continue; }
        let base = y + 0.07;
        switch room.kind {
            "double" => bottle(x + 0.55, base, "double"),
            "poison" => bottle(x + 0.55, base, "poison"),
            "king" => solid_goo(#{ name: "king" + this.stage, x: x + 0.35, y: base, z: 0.0, w: 1.5, h: 1.4, turn: -18, color: "king", mood: if this.phase == "lost" && this.now == t { "joy" } else { "angry" }, eyes: "slits", wears: ["crown", "cape"] }),
            _ => {
                let won = this.phase == "lost" && this.now == t && this.at == i;
                solid_goo(#{ name: "f" + this.stage + "-" + t + "-" + i, x: x + 0.6, y: base, z: 0.0, w: 0.72, h: 0.66, turn: -20, color: "foe" + room.look, mood: if won { "joy" } else { "angry" }, eyes: if room.look % 2 == 0 { "one" } else { "round" }, wears: [["horns"], ["beanie"], ["horns", "cape"], ["bat_wings"]][room.look - 1] });
            }
        }
    }
}

fn draw() {
    this.look();
    let shown = glide("tower" + this.stage, this.now * 1.0);
    solid_block(#{ x: 2.5, y: -0.17, z: -1.0, w: 9, h: 0.34, d: 5.0, color: "grass", look: "grass" });
    solid_block(#{ x: 2.5, y: -1.4, z: -1.1, w: 9, h: 2.2, d: 5.0, color: "dirt", look: "stone" });
    for t in 0..this.towers.len() {
        let slide = (t - shown) * 5.0;
        // A tree between each two towers
        if abs(slide - 2.5) < 6.0 {
            solid_can(#{ x: 1.0 + slide, y: 0.7, z: -2.2, w: 0.26, h: 1.5, color: "trunk", look: "wood" });
            solid_ball(#{ x: 1.0 + slide, y: 1.9, z: -2.2, w: 1.5, h: 1.3, d: 1.4, color: "leaves", look: "grass" });
            solid_ball(#{ x: 1.5 + slide, y: 1.55, z: -2.0, size: 0.8, color: "leaves", look: "grass" });
        }
        if abs(slide) < 4.9 { this.tower(t, slide); }
    }
    let inside = this.at >= 0;
    let x = glide("hero-x", if inside { tower_x() - 0.6 } else { 0.95 });
    let y = glide("hero-y", if inside { this.at * tall() + 0.07 } else { 0.0 });
    let lost = this.phase == "lost";
    let size = 0.72 + min(this.now * 0.05, 0.16);
    solid_goo(#{ name: "hero", x: x, y: y, z: 0.25, w: size, h: size * 0.94, turn: 22, color: "hero", mood: if lost { "dizzy" } else if this.phase == "won" || changed("beat", this.moves) > 0.0 { "joy" } else { "happy" }, wears: ["sword", "shield"] });

    let rooms = this.towers[this.now];
    let still = abs(shown - this.now) < 0.04;
    if still {
        for i in 0..rooms.len() {
            let room = rooms[i];
            if room.done { continue; }
            let base = i * tall();
            switch room.kind {
                "double" => tag("×2", tower_x() + 0.02, base + 0.62, "good", 0.058),
                "poison" => tag("÷2", tower_x() + 0.02, base + 0.62, "bad", 0.058),
                "king" => tag("" + room.n, tower_x() + 0.35, 2.12, "king", 0.075),
                _ => tag("" + room.n, tower_x() + 0.6, base + 0.93, "foetag", 0.052)
            }
        }
    }
    tag("" + this.hero, x, y + size + 0.24, "tag", 0.052 + 0.02 * changed("hero", this.hero));

    let king = this.towers[this.towers.len() - 1][0];
    rect(0.03, 0.03, 0.27, 0.085, 0.042, "shade");
    text("Stage " + this.stage, 0.165, 0.073, 0.05, "light");
    rect(0.03, 0.125, 0.27, 0.085, 0.042, "king");
    text("King " + king.n, 0.165, 0.168, if king.n > 999 { 0.036 } else { 0.046 }, "light");
    // Which tower this is, of how many
    let n = this.towers.len();
    for t in 0..n { plain_oval(0.165 - (n - 1) * 0.024 + t * 0.048 - 0.014, 0.228, 0.028, 0.028, if t < this.now || this.phase == "won" { "hero" } else if t == this.now { "gold" } else { "shade" }); }

    if this.phase != "play" {
        let won = this.phase == "won";
        rect(0.09, 0.4, 0.82, 0.57, 0.06, "shade");
        rect(0.11, 0.42, 0.78, 0.53, 0.05, "panel");
        text(if won { "The king is beaten!" } else { "They were stronger" }, 0.5, 0.51, 0.066, if won { "king" } else { "foetag" });
        goo(#{ name: "cheer", x: 0.4, y: 0.57, size: 0.2, color: "hero", mood: if won { "joy" } else { "sad" } });
        rect(0.2, 0.8, 0.6, 0.13, 0.05, "button");
        text(if won { "Stage " + (this.stage + 1) } else { "Try this stage again" }, 0.5, 0.865, 0.052, "light");
    }
}
