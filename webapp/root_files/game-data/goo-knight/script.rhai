// Goo Knight: a stage is a row of towers, each a list of rooms from the ground up: #{ kind, n, done }. A room has a "foe" or
// the "king" (whoever guards the stage) with a number, a "double" potion (of n times), "poison", a "sword", or a "key". A room
// that's `locked` needs its tower's key, and a foe that can `grow` does so with each room cleared before it.
// The knight is in room `at` of tower `now`, or outside with -1.
// The stages in `content` are three lands of ten, written as words: 12, 8^4 (grows by 4), x2, /2, +15, key, and @ for locked.
// After those, stages are made here and never end. `phase` is "play", "won", "lost", or "map", and `talk` is what's being said.

fn start(puzzle) {
    let game = #{ stage: 1, towers: [], now: 0, at: -1, hero: 0, phase: "play", moves: 0, stars: [], reached: 1, best: 0, won: 0, page: 0, before: "play", talk: [], said: 0, told: [] };
    game.lay_out();
    game.tell("stage1");
    game
}

// A game kept from before the lands: its stage is where it's got to
fn catch_up() {
    if this.stars != () { return; }
    this.stars = []; this.told = []; this.talk = []; this.said = 0; this.page = 0; this.before = "play"; this.won = 0; this.best = 0;
    this.reached = this.stage;
    for i in 1..this.stage { if i <= 30 { this.stars.push(1); } }
    this.lay_out();
    this.tell("stage" + this.stage);
}

/* ---- The tale ---- */

fn tell(part) {
    let lines = content("tale")[part];
    if lines == () || this.told.contains(part) { return; }
    this.told.push(part);
    this.talk = lines;
    this.said = 0;
}
fn talking() { this.talk != () && this.talk.len() > 0 }

/* ---- Stages ---- */

fn land_of(stage) { min((stage - 1) / 10, 3) }
fn land() { content("lands")[land_of(this.stage)] }
fn is_boss() { this.stage <= 30 && this.stage % 10 == 0 }

fn a_room(word) {
    let room = #{ kind: "foe", n: 0, done: false, look: random(4) + 1 };
    if word.ends_with("@") { room.locked = true; word = word.sub_string(0, word.len() - 1); }
    if word == "key" { room.kind = "key"; }
    else if word == "/2" { room.kind = "poison"; }
    else if word.starts_with("x") { room.kind = "double"; room.n = parse_int(word.sub_string(1)); }
    else if word.starts_with("+") { room.kind = "sword"; room.n = parse_int(word.sub_string(1)); }
    else if word.contains("^") { let parts = word.split("^"); room.n = parse_int(parts[0]); room.grow = parse_int(parts[1]); room.look = 1; }
    else { room.n = parse_int(word); }
    room
}

// A foe's number once some rooms have been cleared
fn grown(room, cleared) { if room.grow == () { room.n } else { room.n + room.grow * cleared } }
fn cleared(rooms) { let n = 0; for r in rooms { if r.done { n += 1; } } n }
fn barred(room, rooms) {
    if room.locked != true { return false; }
    for r in rooms { if r.kind == "key" && r.done { return false; } }
    true
}

// What a room makes of a number, or 0 when the room wins.
fn after(count, room, cleared) {
    switch room.kind {
        "double" => count * max(room.n, 2),
        "poison" => (count + 1) / 2,
        "sword" => count + room.n,
        "key" => count,
        _ => { let n = grown(room, cleared); if count > n { count + n } else { 0 } }
    }
}

// The most someone can leave a tower with. More never does harm, so the best way to have cleared some rooms is always part
// of the best way to clear them all.
fn best_of(rooms, count) {
    let all = 1 << rooms.len();
    let best = [];
    for i in 0..all { best.push(0); }
    best[0] = count;
    let key = 0;
    for i in 0..rooms.len() { if rooms[i].kind == "key" { key = 1 << i; } }
    for done in 0..all {
        if best[done] == 0 { continue; }
        let cleared = 0;
        for i in 0..rooms.len() { if (done & (1 << i)) != 0 { cleared += 1; } }
        for i in 0..rooms.len() {
            let bit = 1 << i;
            if (done & bit) != 0 || (rooms[i].locked == true && (done & key) == 0) { continue; }
            best[done | bit] = max(best[done | bit], after(best[done], rooms[i], cleared));
        }
    }
    best[all - 1]
}

fn lay_out() {
    this.towers = [];
    let count = setting("begin");
    let best = count;
    let made = content("stages");
    if this.stage <= made.len() {
        let one = made[this.stage - 1];
        for words in one.towers {
            let rooms = [];
            for word in words.split(" ") { rooms.push(a_room(word)); }
            best = best_of(rooms, best);
            this.towers.push(rooms);
        }
        this.towers.push([#{ kind: "king", n: one.king, done: false }]);
        this.best = best;
        this.again();
        return;
    }
    let stage = this.stage - 24;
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
            count = after(count, room, 0);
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
    this.best = best;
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
    switch room.kind { "double" => "Potion that doubles your number", "poison" => "Poison that halves your number", "king" => "The guard, " + room.n, "sword" => "Sword that adds " + room.n, "key" => "Key to the barred rooms", _ => "Goo with " + room.n + (if room.grow == () { "" } else { ", growing by " + room.grow }) }
}

fn map_button() { #{ id: "map", x: 0.83, y: 0.03, w: 0.14, h: 0.14, label: "Map of stages" } }

fn stops() { map_places(10, 0.18, 0.5, 0.64, 0.7) }

fn spots() {
    this.catch_up();
    if this.talking() { return [#{ id: "next", x: 0.0, y: 0.0, w: 1.0, h: 1.5, label: "Go on" }, #{ id: "skip", x: 0.75, y: 1.38, w: 0.21, h: 0.09, label: "Skip this part of the story" }]; }
    if this.phase == "map" {
        let all = [];
        let places = stops();
        for i in 0..10 {
            let n = this.page * 10 + i + 1;
            if n > this.reached { break; }
            all.push(#{ id: "stop" + n, x: places[i][0] - 0.07, y: places[i][1] - 0.07, w: 0.14, h: 0.14, label: "Stage " + n + (if n <= this.stars.len() { ", " + this.stars[n - 1] + " of 3 stars" } else { "" }) });
        }
        if this.page > 0 { all.push(#{ id: "back", x: 0.03, y: 0.03, w: 0.13, h: 0.13, label: "The land before" }); }
        if this.page < 2 { all.push(#{ id: "on", x: 0.84, y: 0.03, w: 0.13, h: 0.13, label: "The next land" }); }
        if this.page == 2 && this.reached > 30 { all.push(#{ id: "far", x: 0.51, y: 1.34, w: 0.45, h: 0.12, label: "Stage " + this.reached + ", past the clouds" }); }
        all.push(#{ id: "close", x: 0.04, y: 1.34, w: 0.43, h: 0.12, label: "Back to stage " + this.stage });
        return all;
    }
    if this.phase != "play" { return [this.map_button(), #{ id: "go", x: 0.2, y: 0.84, w: 0.6, h: 0.13, label: if this.phase == "won" { "Stage " + (this.stage + 1) } else { "Try this stage again" } }]; }
    look();
    let all = [this.map_button()];
    let rooms = this.towers[this.now];
    for i in 0..rooms.len() {
        if rooms[i].done || barred(rooms[i], rooms) { continue; }
        let high = if rooms[i].kind == "king" { 2.4 } else { tall() };
        let top = on_screen(tower_x() - 1.25, i * tall() + high, 0.0);
        let low = on_screen(tower_x() + 1.25, i * tall() + 0.06, 0.0);
        all.push(#{ id: "room" + i, x: top.x, y: top.y, w: low.x - top.x, h: low.y - top.y, label: "Floor " + (i + 1) + ". " + about(rooms[i]) });
    }
    all
}

fn play_stage(n) { this.stage = n; this.lay_out(); this.tell("stage" + n); }

fn on_spot(id) {
    if this.talking() {
        if id == "next" { this.said += 1; sound("tap"); } else if id == "skip" { this.said = this.talk.len(); sound("tap"); } else { return false; }
        if this.said >= this.talk.len() { this.talk = []; }
        return "keep";
    }
    if id == "map" { sound("tap"); this.before = this.phase; this.phase = "map"; this.page = min(land_of(this.stage), 2); return "keep"; }
    if this.phase == "map" {
        sound("tap");
        switch id {
            "back" => { this.page = max(this.page - 1, 0); return "keep"; }
            "on" => { this.page = min(this.page + 1, 2); return "keep"; }
            "close" => { this.phase = this.before; return "keep"; }
            "far" => { this.play_stage(this.reached); return "fresh"; }
            _ => { let n = if id.starts_with("stop") { parse_int(id.sub_string(4)) } else { 0 }; if n < 1 || n > this.reached { return false; } this.play_stage(n); return "fresh"; }
        }
    }
    if id == "go" {
        sound("tap");
        if this.phase == "won" { this.play_stage(this.stage + 1); return "fresh"; }
        this.again();
        return "keep";
    }
    let i = parse_int(id.sub_string(4));
    let room = this.towers[this.now][i];
    if barred(room, this.towers[this.now]) { return false; }
    let gone = cleared(this.towers[this.now]);
    look();
    let seen = on_screen(tower_x() + 0.5, i * tall() + 0.5, 0.0);
    let was = this.hero;
    this.at = i;
    this.moves += 1;
    this.hero = after(this.hero, room, gone);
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
        "double" => { sound("drink"); burst(seen.x, seen.y, "double", 20); rise("×" + max(room.n, 2), seen.x, seen.y, 0.12, "good"); }
        "poison" => { sound("poison"); burst(seen.x, seen.y, "poison", 20); rise("÷2", seen.x, seen.y, 0.12, "bad"); }
        "sword" => { sound("sword"); burst(seen.x, seen.y, "steel", 20); rise("+" + room.n, seen.x, seen.y, 0.12, "good"); }
        "key" => { sound("key"); burst(seen.x, seen.y, "gold", 20); rise("Open!", seen.x, seen.y, 0.1, "gold"); }
        _ => { sound("beat"); burst(seen.x, seen.y, if room.kind == "king" { "king" } else { "foe" + room.look }, 26); rise("+" + grown(room, gone), seen.x, seen.y, 0.1, "good"); }
    }
    for r in this.towers[this.now] { if !r.done { return true; } }
    if room.kind == "king" {
        this.phase = "won";
        // One star for the win, and more for how close to the most possible you came
        this.won = if was >= this.best { 3 } else if was - room.n >= (this.best - room.n) / 2 { 2 } else { 1 };
        if this.stage <= 30 {
            while this.stars.len() < this.stage { this.stars.push(0); }
            this.stars[this.stage - 1] = max(this.stars[this.stage - 1], this.won);
        }
        this.reached = max(this.reached, this.stage + 1);
        if this.is_boss() { this.tell("free" + this.stage / 10); }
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
    if this.phase == "map" { return "Map of " + content("lands")[this.page].name; }
    let king = this.towers[this.towers.len() - 1][0].n;
    "Stage " + this.stage + ", " + this.land().name + ". You have " + this.hero + ", and the guard has " + king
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

fn blade(x, y) {
    solid_block(#{ x: x, y: y + 0.62, z: 0.1, w: 0.15, h: 0.6, d: 0.05, round: 0.03, roll: 18, color: "steel" });
    solid_block(#{ x: x + 0.09, y: y + 0.32, z: 0.1, w: 0.42, h: 0.09, d: 0.12, round: 0.03, roll: 18, color: "gold" });
    solid_can(#{ x: x + 0.13, y: y + 0.18, z: 0.1, w: 0.1, h: 0.24, roll: 18, color: "cork" });
}

fn gold_key(x, y) {
    let up = y + 0.34 + wave(2.0, 0.0) * 0.03;
    solid_can(#{ x: x, y: up + 0.22, z: 0.1, w: 0.36, h: 0.1, tilt: 90, color: "gold" });
    solid_can(#{ x: x, y: up + 0.22, z: 0.13, w: 0.15, h: 0.1, tilt: 90, color: "cork" });
    solid_block(#{ x: x, y: up - 0.1, z: 0.1, w: 0.1, h: 0.4, d: 0.09, color: "gold" });
    for k in 0..2 { solid_block(#{ x: x + 0.1, y: up - 0.25 + k * 0.13, z: 0.1, w: 0.14, h: 0.07, d: 0.09, color: "gold" }); }
}

fn cage(x, y, who, free) {
    let p = content("people")[who];
    solid_goo(#{ name: "friend" + who, x: x, y: y + (if free { abs(wave(4.0, 0.0)) * 0.16 } else { 0.0 }), z: 0.1, w: 0.74, h: 0.72, turn: -12, color: p.color, mood: if free { "joy" } else { "worried" }, wears: [["sprout"], ["straw_hat"], ["halo"]][["fern", "cobble", "wisp"].index_of(who)] });
    if free { return; }
    for i in 0..7 { solid_can(#{ x: x - 0.51 + i * 0.17, y: y + 0.55, z: 0.52, w: 0.06, h: 1.1, color: "steel" }); }
    solid_block(#{ x: x, y: y + 1.12, z: 0.1, w: 1.2, h: 0.1, d: 1.0, round: 0.03, color: "steel" });
}

// A roof in rows of tiles, each a little over the one below, with a gold ball and a flag that waves
fn roof(x, y, color) {
    for k in 0..5 {
        let wide = 1.98 * (1.0 - k / 5.0) + 0.06;
        solid_can(#{ x: x, y: y + 0.12 + k * 0.235, z: -0.5, w: wide, h: 0.27, top: max(wide - 0.46, 0.0) / wide, color: if k % 2 == 0 { color } else { mix(color, "light", 0.16) } });
    }
    let up = y + 1.2;
    solid_can(#{ x: x, y: up + 0.24, z: -0.5, w: 0.05, h: 0.6, color: "cork", look: "wood" });
    solid_ball(#{ x: x, y: up + 0.56, z: -0.5, size: 0.12, color: "gold" });
    for k in 0..4 {
        let sway = wave(3.2, 0.0 - k * 0.8) * 0.014 * (k + 1);
        solid_block(#{ x: x + 0.085 + k * 0.12, y: up + 0.36 + sway, z: -0.5, w: 0.13, h: 0.28 - k * 0.045, d: 0.03, color: color });
    }
}

fn tower(t, slide) {
    let land = this.land();
    let rooms = this.towers[t];
    let x = tower_x() + slide;
    let king = rooms[0].kind == "king";
    let high = if king { 2.5 } else { rooms.len() * tall() };
    solid_block(#{ x: x, y: high / 2, z: -0.95, w: 2.7, h: high, d: 0.3, color: land.back, look: "stone" });
    for s in [-1, 1] { solid_block(#{ x: x + s * 1.38, y: high / 2, z: -0.25, w: 0.26, h: high, d: 1.7, color: "stone", look: "stone" }); }
    solid_block(#{ x: x, y: high + 0.09, z: -0.2, w: 3.1, h: 0.2, d: 2.0, round: 0.05, color: "stone", look: "stone" });
    for i in 0..5 { solid_block(#{ x: x - 1.36 + i * 0.68, y: high + 0.32, z: 0.6, w: 0.38, h: 0.3, d: 0.3, round: 0.04, color: "stone", look: "stone" }); }
    if king && this.is_boss() { cage(x, high + 0.2, land.friend, this.phase == "won" || (this.phase == "map" && this.before == "won")); }
    else { this.roof(x, high + 0.19, if king { "kingroof" } else { land.roof }); }
    for i in 0..rooms.len() {
        let y = i * tall();
        let room = rooms[i];
        if i > 0 { solid_block(#{ x: x, y: y, z: -0.2, w: 2.55, h: 0.13, d: 1.6, round: 0.02, color: "beam", look: "wood" }); }
        if i % 2 == 0 && (room.kind == "foe" || king) {
            // A window with an arch, a frame, and bars across it
            let wy = y + 0.6;
            solid_block(#{ x: x, y: wy, z: -0.8, w: 0.42, h: 0.4, d: 0.06, round: 0.02, color: "cork", look: "wood" });
            solid_can(#{ x: x, y: wy + 0.19, z: -0.8, w: 0.42, h: 0.06, tilt: 90, color: "cork", look: "wood" });
            solid_block(#{ x: x, y: wy + 0.01, z: -0.76, w: 0.31, h: 0.32, d: 0.06, color: "lamp", look: "glow" });
            solid_can(#{ x: x, y: wy + 0.17, z: -0.76, w: 0.31, h: 0.06, tilt: 90, color: "lamp", look: "glow" });
            solid_block(#{ x: x, y: wy + 0.09, z: -0.71, w: 0.035, h: 0.48, d: 0.04, color: "cork" });
            solid_block(#{ x: x, y: wy + 0.1, z: -0.71, w: 0.31, h: 0.035, d: 0.04, color: "cork" });
        }
        if room.done { continue; }
        let base = y + 0.07;
        switch room.kind {
            "double" => bottle(x + 0.55, base, "double"),
            "sword" => blade(x + 0.5, base),
            "key" => gold_key(x + 0.55, base),
            "poison" => bottle(x + 0.55, base, "poison"),
            "king" => solid_goo(#{ name: "king" + this.stage, x: x + 0.35, y: base, z: 0.0, w: 1.5, h: 1.4, turn: -18, color: if this.is_boss() { land.boss_color } else { "guard" }, mood: if this.phase == "lost" && this.now == t { "joy" } else { "angry" }, eyes: "slits", wears: if this.stage == 30 { ["crown", "cape"] } else if this.stage == 20 { ["top_hat", "cape"] } else { ["horns", "shield"] } }),
            _ => {
                let won = this.phase == "lost" && this.now == t && this.at == i;
                let puff = if room.grow == () || this.now != t { 1.0 } else { 1.0 + min(cleared(rooms) * 0.07, 0.25) };
                solid_goo(#{ name: "f" + this.stage + "-" + t + "-" + i, x: x + 0.6, y: base, z: 0.0, w: 0.72 * puff, h: 0.66 * puff, turn: -20, color: "foe" + room.look, mood: if won { "joy" } else { "angry" }, eyes: if room.look % 2 == 0 { "one" } else { "round" }, wears: [["horns"], ["beanie"], ["horns", "cape"], ["bat_wings"]][room.look - 1] });
            }
        }
        if barred(room, rooms) {
            for b in 0..7 { solid_can(#{ x: x - 1.02 + b * 0.34, y: y + 0.56, z: 0.62, w: 0.07, h: 0.98, color: "steel" }); }
            solid_block(#{ x: x - 0.72, y: y + 0.5, z: 0.7, w: 0.34, h: 0.3, d: 0.12, round: 0.04, color: "gold" });
            solid_can(#{ x: x - 0.72, y: y + 0.51, z: 0.77, w: 0.1, h: 0.04, tilt: 90, color: "ink" });
        }
    }
}

fn draw_map() {
    let land = content("lands")[this.page];
    let shades = [["grass", "leaves"], ["dune", "cactus"], ["peak", "pine"]][this.page];
    plain_rect(-2.0, -1.0, 5.0, 4.0, land.map);
    // Hills and trees beside the path
    for i in 0..9 {
        let hx = [-0.1, 0.62, 0.1, 0.8, -0.14, 0.7, 0.3, 0.72, 0.06][i];
        let hy = [0.26, 0.24, 0.62, 0.62, 0.92, 0.98, 1.24, 1.3, 1.32][i];
        plain_oval(hx, hy, 0.42, 0.16, fade(shades[0], 0.65));
    }
    for i in 0..8 {
        let tx = [0.03, 0.9, 0.36, 0.05, 0.9, 0.6, 0.33, 0.93][i];
        let ty = [0.42, 0.4, 0.55, 0.78, 0.86, 0.79, 1.02, 1.18][i];
        plain_rect(tx + 0.018, ty + 0.05, 0.014, 0.04, "trunk");
        if this.page == 1 { rect(tx + 0.01, ty - 0.02, 0.03, 0.09, 0.015, shades[1]); } else if this.page == 2 { triangle(tx - 0.01, ty - 0.02, 0.07, 0.08, shades[1]); } else { oval(tx - 0.01, ty - 0.01, 0.07, 0.07, shades[1]); }
    }
    text(land.name, 0.5, 0.1, 0.072, "light");
    let got = 0;
    let stars = [];
    for i in this.page * 10..min(this.page * 10 + 10, this.stars.len()) { got += this.stars[i]; stars.push(this.stars[i]); }
    rect(0.36, 0.155, 0.28, 0.085, 0.042, "shade");
    sign("star", 0.385, 0.168, 0.058, 0.058, "gold");
    text_left(got + " of 30", 0.46, 0.199, 0.042, "light");
    let places = stops();
    // The friend waits past the last stop
    let last = places[9];
    let p = content("people")[land.friend];
    let free = this.stars.len() >= this.page * 10 + 10;
    goo(#{ name: "map " + land.friend, x: last[0] - 0.33, y: last[1] - 0.1, size: 0.17, color: p.color, mood: if free { "joy" } else { "worried" } });
    if !free { for i in 0..5 { rect(last[0] - 0.335 + i * 0.042, last[1] - 0.12, 0.013, 0.2, 0.006, "steel"); } rect(last[0] - 0.345, last[1] - 0.13, 0.2, 0.022, 0.01, "steel"); }
    level_map(#{ places: places, first: this.page * 10 + 1, stars: stars, open: limit(this.reached - this.page * 10, 0, 10), now: this.stage - 1 - this.page * 10, size: 0.13, path: "path", paint: "button", closed: "closed", star: "gold", ink: "light" });
    for b in this.spots() {
        switch b.id {
            "back" | "on" => { rect(b.x, b.y, b.w, b.h, 0.05, "button"); sign("arrow", b.x + 0.03, b.y + 0.03, 0.07, 0.07, "light", if b.id == "back" { 180 } else { 0 }); }
            "far" => { rect(b.x, b.y, b.w, b.h, 0.05, "king"); text("Stage " + this.reached, b.x + b.w / 2, b.y + b.h / 2, 0.05, "light"); }
            "close" => { rect(b.x, b.y, b.w, b.h, 0.05, "button"); text("Back", b.x + b.w / 2, b.y + b.h / 2, 0.05, "light"); }
            _ => {}
        }
    }
}

fn draw() {
    this.catch_up();
    if this.phase == "map" { this.draw_map(); return; }
    let land = this.land();
    if land.sky != () { sky(land.sky[0], land.sky[1]); }
    this.look();
    let shown = glide("tower" + this.stage, this.now * 1.0);
    solid_block(#{ x: 2.5, y: -0.17, z: -1.0, w: 9, h: 0.34, d: 5.0, color: land.grass, look: "grass" });
    solid_block(#{ x: 2.5, y: -1.4, z: -1.1, w: 9, h: 2.2, d: 5.0, color: land.dirt, look: "stone" });
    for t in 0..this.towers.len() {
        let slide = (t - shown) * 5.0;
        // A tree between each two towers
        if abs(slide - 2.5) < 6.0 {
            solid_can(#{ x: 1.0 + slide, y: 0.7, z: -2.2, w: 0.26, h: 1.5, color: "trunk", look: "wood" });
            solid_ball(#{ x: 1.0 + slide, y: 1.9, z: -2.2, w: 1.5, h: 1.3, d: 1.4, color: land.leaves, look: "grass" });
            solid_ball(#{ x: 1.5 + slide, y: 1.55, z: -2.0, size: 0.8, color: land.leaves, look: "grass" });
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
                "sword" => tag("+" + room.n, tower_x() + 0.02, base + 0.72, "good", 0.052),
                "key" => {},
                "double" => tag("×" + max(room.n, 2), tower_x() + 0.02, base + 0.62, "good", 0.058),
                "poison" => tag("÷2", tower_x() + 0.02, base + 0.62, "bad", 0.058),
                "king" => tag("" + room.n, tower_x() + 0.35, 2.12, "king", 0.075),
                _ => {
                    let n = grown(room, cleared(rooms));
                    tag("" + n, tower_x() + 0.6, base + 0.93, "foetag", 0.052);
                    // (How much it grows with each room, with an arrow up)
                    if room.grow != () { let s = on_screen(tower_x() - 0.1, base + 0.62, 0.6); rect(s.x - 0.062, s.y - 0.03, 0.124, 0.06, 0.03, "gold"); sign("arrow", s.x - 0.054, s.y - 0.021, 0.042, 0.042, "foetag", -90); text("" + room.grow, s.x + 0.026, s.y, 0.044, "ink"); }
                }
            }
        }
    }
    tag("" + this.hero, x, y + size + 0.24, "tag", 0.052 + 0.02 * changed("hero", this.hero));

    let king = this.towers[this.towers.len() - 1][0];
    rect(0.03, 0.03, 0.27, 0.085, 0.042, "shade");
    text("Stage " + this.stage, 0.165, 0.073, 0.05, "light");
    rect(0.03, 0.125, 0.27, 0.085, 0.042, "king");
    text((if this.stage == 30 { "King " } else { "Guard " }) + king.n, 0.165, 0.168, if king.n > 999 { 0.034 } else { 0.042 }, "light");
    // Which tower this is, of how many
    let n = this.towers.len();
    for t in 0..n { plain_oval(0.165 - (n - 1) * 0.024 + t * 0.048 - 0.014, 0.228, 0.028, 0.028, if t < this.now || this.phase == "won" { "hero" } else if t == this.now { "gold" } else { "shade" }); }

    let b = this.map_button();
    rect(b.x, b.y, b.w, b.h, 0.05, "button");
    tube([[b.x + 0.035, b.y + 0.105], [b.x + 0.075, b.y + 0.08], [b.x + 0.055, b.y + 0.055], [b.x + 0.105, b.y + 0.035]], 0.014, "path");
    for i in 0..2 { plain_oval(b.x + [0.02, 0.09][i], b.y + [0.09, 0.02][i], 0.03, 0.03, "gold"); }
    if this.talking() {
        let line = this.talk[this.said];
        let who = content("people")[line[0]];
        who.name = "talk " + line[0]; who.says = line[1]; who.y = 1.04; who.h = 0.31; who.right = line[0] != "pip"; who.box = "light"; who.ink = "ink";
        speech(who);
        rect(0.75, 1.38, 0.21, 0.09, 0.045, "shade");
        text("Skip", 0.855, 1.427, 0.043, "light");
        for i in 0..this.talk.len() { plain_oval(0.07 + i * 0.045, 1.412, 0.025, 0.025, if i == this.said { "light" } else { "shade" }); }
        return;
    }
    if this.phase != "play" {
        let won = this.phase == "won";
        rect(0.09, 0.4, 0.82, 0.61, 0.06, "shade");
        rect(0.11, 0.42, 0.78, 0.57, 0.05, "panel");
        let head = if !won { "They were stronger" } else if this.is_boss() { content("people")[land.friend].who + " is free!" } else { "The guard is beaten!" };
        text(head, 0.5, 0.49, 0.062, if won { "king" } else { "foetag" });
        if won { for i in 0..3 { let big = if i == 1 { 0.12 } else { 0.1 }; sign("star", 0.5 + (i - 1) * 0.13 - big / 2, 0.6 - big / 2, big, big, if i < this.won { "gold" } else { "closed" }); } }
        goo(#{ name: "cheer", x: if won { 0.425 } else { 0.4 }, y: if won { 0.67 } else { 0.58 }, size: if won { 0.15 } else { 0.2 }, color: "hero", mood: if won { "joy" } else { "sad" } });
        rect(0.2, 0.84, 0.6, 0.13, 0.05, "button");
        text(if won { "Stage " + (this.stage + 1) } else { "Try this stage again" }, 0.5, 0.905, 0.052, "light");
    }
}
