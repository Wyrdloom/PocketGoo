// Goo Miner. A mine is `rows` of 7 blocks, each #{ hp, most, kind, gem, bomb, has }, where kind is "dirt", "stone", "hard",
// "deep", or "black", and hp is the swings it still takes, or 0 for open. The goo starts above the middle, and wins by
// digging out the block with the great crystal, at `goal`. A block may hide something it `has`: a "drink" that gives swings, or a
// "friend" who was stuck in the rock. Gems broken one after another, with nothing else between, are worth more each time (`streak`).

fn start(puzzle) {
    let game = #{ mine: 1, gems: 0, pick: 0, arm: 0, lamp: 0, friends: 0, stuck: 0 };
    game.build();
    game
}

// (No more than fit in the view, so everything is always in reach)
fn deep(mine) { min(8 + mine / 3, 10) }
fn toughness(kind) { switch kind { "dirt" => 1, "stone" => 2, "hard" => 4, "deep" => 6, _ => 99 } }

fn build() {
    this.phase = "dig"; this.found = 0; this.row = -1; this.col = 3; this.wait = 0.0; this.time = 0.0; this.swung = 0; this.at = [0, 3]; this.best = 0;
    let high = deep(this.mine);
    for tries in 0..20 {
        this.rows = [];
        for r in 0..high {
            let row = [];
            // Deeper down it's tougher, and later mines more so
            let hard = (r * 1.0 / high) * 0.75 + min(this.mine * 0.035, 0.5);
            for c in 0..7 {
                let n = random() * 0.8 + hard * 0.7;
                let kind = if r > 0 && random() < 0.08 + min(this.mine * 0.006, 0.1) { "black" } else if n < 0.42 { "dirt" } else if n < 0.8 { "stone" } else if n < 1.08 { "hard" } else { "deep" };
                let most = if kind == "black" { 99 } else { max(toughness(kind) - (if kind == "dirt" || kind == "stone" { this.pick / 3 } else { this.pick }), 1) };
                let gem = if kind == "black" || random() > 0.17 + this.lamp * 0.03 { 0 } else if n < 0.5 { 1 } else if n < 1.0 { 2 } else { 3 };
                let bomb = kind != "black" && gem == 0 && r > 1 && random() < 0.05;
                row.push(#{ hp: most, most: most, kind: kind, gem: gem, bomb: bomb });
            }
            this.rows.push(row);
        }
        this.goal = [high - 1, random(7)];
        this.rows[high - 1][this.goal[1]] = #{ hp: 1, most: 1, kind: "stone", gem: 0, bomb: false };
        this.best = this.cheapest();
        if this.best < 90 { break; }
    }
    this.hide_things();
    // Friends help, and so does having run out just before
    this.swings = this.best + setting("spare") + this.arm * 2 + this.helpers() + min(this.stuck ?? 0, 3);
    this.streak = 0; this.short = 0;
}

fn helpers() { min((this.friends ?? 0) / 3, 5) }

/* ---- Where a mine is, and what's hidden in it ---- */

fn land_of(mine) { let all = content("lands"); all[(mine - 1) / 4 % all.len()] }

// By dice of their own, so what's hidden never changes how the rock lies
fn hide_things() {
    this.luck = this.mine * 7919 + this.gems * 31 + 1;
    let land = land_of(this.mine);
    let free = [];
    for r in 1..this.rows.len() { for c in 0..7 { let b = this.rows[r][c]; if [r, c] != this.goal && b.kind != "black" && b.gem == 0 && !b.bomb { free.push([r, c]); } } }
    // The first mine has a friend in it, and so does every other one or so
    let hidden = [];
    if this.mine == 1 || this.dice(2) == 0 { hidden.push("friend"); }
    if this.mine > 1 { hidden.push("drink"); if land.twist == "drinks" { hidden.push("drink"); } }
    if land.twist == "bombs" { hidden += ["bomb", "bomb", "bomb"]; }
    if land.twist == "gems" { hidden += ["gem", "gem", "gem", "gem"]; }
    for what in hidden {
        if free.is_empty() { break; }
        let at = free.remove(this.dice(free.len()));
        switch what { "bomb" => this.rows[at[0]][at[1]].bomb = true, "gem" => this.rows[at[0]][at[1]].gem = 2 + this.dice(2), _ => this.rows[at[0]][at[1]].has = what }
    }
}

// The fewest swings there are to the crystal, without bombs. Looks at the cheapest places first.
fn cheapest() {
    let high = this.rows.len();
    let far = [];
    for i in 0..high * 7 { far.push(9999); }
    let line = [];
    for c in 3..4 { far[c] = this.rows[0][c].hp; line.push(c); }
    while line.len() > 0 {
        let k = 0;
        for i in 1..line.len() { if far[line[i]] < far[line[k]] { k = i; } }
        let at = line.remove(k);
        let r = at / 7;
        let c = at % 7;
        if r == this.goal[0] && c == this.goal[1] { return far[at]; }
        for to in [[r + 1, c], [r - 1, c], [r, c + 1], [r, c - 1]] {
            if to[0] < 0 || to[0] >= high || to[1] < 0 || to[1] > 6 { continue; }
            let next = far[at] + this.rows[to[0]][to[1]].hp;
            let id = to[0] * 7 + to[1];
            if next < far[id] { if !line.contains(id) { line.push(id); } far[id] = next; }
        }
    }
    9999
}

/* ---- Digging ---- */

fn is_open(r, c) { if r < 0 { c == 3 } else { r < this.rows.len() && c >= 0 && c < 7 && this.rows[r][c].hp <= 0 } }
fn beside(r, c) { for to in [[r - 1, c], [r, c - 1], [r, c + 1], [r + 1, c]] { if this.is_open(to[0], to[1]) { return to; } } () }

fn spots() {
    if this.phase == "shop" {
        let all = [];
        for i in 0..3 { let id = ["pick", "arm", "lamp"][i]; all.push(#{ id: id, x: 0.09, y: 0.42 + i * 0.235, w: 0.82, h: 0.21, label: this.named(id) + ", " + counted(this.price(id), "gem") }); }
        all.push(#{ id: "on", x: 0.2, y: 1.15, w: 0.6, h: 0.13, label: "Mine " + this.mine });
        return all;
    }
    if this.phase != "dig" { return if this.wait > 0.0 { [] } else { card_spots([["shop", "Go on"]]) }; }
    look();
    let all = [];
    let wide = 0.127;
    for r in 0..this.rows.len() {
        for c in 0..7 {
            if this.rows[r][c].hp <= 0 || this.beside(r, c) == () { continue; }
            let at = on_screen(c - 3.0, -r, 0.5);
            let b = this.rows[r][c];
            all.push(#{ id: r + "," + c, x: at.x - wide / 2, y: at.y - wide / 2, w: wide, h: wide, label: if [r, c] == this.goal { "The great crystal" } else if b.kind == "black" { "Black rock" } else { "Block, " + b.hp + (if b.hp == 1 { " swing" } else { " swings" }) + (if b.gem > 0 { ", with a gem" } else if b.bomb { ", with a bomb" } else if b.has == "drink" { ", with a drink" } else if b.has == "friend" { ", with somebody in it" } else { "" }) } });
        }
    }
    all
}

fn friend(n) { let all = content("friends"); all[n % all.len()] }
fn worth(gem) { [0, 5, 10, 25][gem] }

fn on_spot(id) {
    if this.phase == "shop" {
        if id == "on" { sound("tap"); this.build(); return true; }
        let cost = this.price(id);
        if this.gems < cost || this[id] >= most(id) { sound("no"); return false; }
        this.gems -= cost;
        this[id] += 1;
        sound("buy");
        burst(0.21, 0.525 + ["pick", "arm", "lamp"].index_of(id) * 0.235, "gold", 14);
        return true;
    }
    if id == "shop" { sound("tap"); this.phase = "shop"; return true; }
    let to = id.split(",");
    let r = parse_int(to[0]);
    let c = parse_int(to[1]);
    let from = this.beside(r, c);
    this.row = from[0]; this.col = from[1];
    this.at = [r, c];
    if this.rows[r][c].kind == "black" { sound("no"); let p = this.seen(r, c); rise("Too hard", p[0], p[1], 0.05, "light"); return true; }
    this.swings -= 1; this.swung += 1;
    this.rows[r][c].hp -= 1;
    let p = this.seen(r, c);
    if this.rows[r][c].hp > 0 { sound("hit"); burst(p[0], p[1], this.rows[r][c].kind, 5); } else { this.broke(r, c); this.row = r; this.col = c; }
    if this.phase == "dig" && this.swings <= 0 {
        this.phase = "lost"; this.wait = 0.8;
        this.short = this.cheapest();
        this.stuck = (this.stuck ?? 0) + 1;
        this.found /= 2;
        this.gems += this.found;
        sound("lose");
    }
    true
}

fn seen(r, c) { look(); let at = on_screen(c - 3.0, -r, 0.5); if at == () { [0.5, 0.8] } else { [at.x, at.y] } }

fn broke(r, c) {
    let b = this.rows[r][c];
    this.rows[r][c].hp = 0;
    let p = this.seen(r, c);
    burst(p[0], p[1], if b.kind == "black" { "stone" } else { b.kind }, 14);
    sound("break");
    if b.gem > 0 {
        this.streak = min((this.streak ?? 0) + 1, 3);
        let pay = worth(b.gem) * this.streak;
        this.found += pay; sound(if this.streak > 1 { "streak" } else { "gem" });
        rise(if this.streak > 1 { "x" + this.streak + "  +" + pay } else { "+" + pay }, limit(p[0], 0.14, 0.86), p[1] - 0.03, 0.06 + this.streak * 0.007, "gem" + b.gem);
    } else if !b.bomb && this.blowing != true { this.streak = 0; }
    if b.has == "drink" { this.swings += 3; sound("drink"); rise("+3 swings", limit(p[0], 0.2, 0.8), p[1] - 0.03, 0.06, "good"); burst(p[0], p[1], "crystal", 16); }
    if b.has == "friend" {
        this.friends = (this.friends ?? 0) + 1;
        this.swings += 2; sound("friend");
        let who = friend(this.friends - 1);
        rise(who[0] + " is free! +2 swings", 0.5, limit(p[1] - 0.05, 0.2, 1.3), 0.055, "light");
        burst(p[0], p[1], who[1], 30);
    }
    if [r, c] == this.goal {
        // Swings that are left are worth a gem each
        this.phase = "won"; this.wait = 1.0; this.found += this.swings + 10 + this.mine * 2; this.gems += this.found; this.mine += 1; this.stuck = 0;
        sound("win");
        fireworks(["crystal", "gem1", "gem2", "gem3"], 0.6);
        return;
    }
    if b.bomb {
        this.rows[r][c].bomb = false;
        sound("boom"); shake(0.6);
        burst(p[0], p[1], "fuse", 30);
        let first = this.blowing != true;
        this.blowing = true;
        for y in max(r - 1, 0)..min(r + 2, this.rows.len()) { for x in max(c - 1, 0)..min(c + 2, 7) { if this.rows[y][x].hp > 0 && this.phase == "dig" { this.broke(y, x); } } }
        if first { this.blowing = false; }
    }
}

/* ---- Upgrades ---- */

fn most(id) { switch id { "pick" => 5, "arm" => 8, _ => 6 } }
fn price(id) { if this[id] >= most(id) { 0 } else { let first = switch id { "pick" => 60, "arm" => 35, _ => 40 }; price_by_steps(first, this[id]) } }
fn named(id) { switch id { "pick" => "Sharper pick", "arm" => "Stronger arm", _ => "Brighter lamp" } }
fn says(id) { switch id { "pick" => "One swing less for hard blocks", "arm" => "2 more swings in every mine", _ => "Finds more gems in the rock" } }

fn on_frame(seconds) {
    this.time += seconds;
    this.wait = max(this.wait - seconds, 0.0);
    this.wait > 0.0
}

fn finished() { false }
fn status() { "Mine " + this.mine + ". " + (if this.phase == "dig" { counted(this.swings, "swing") + " left, " } else { "" }) + counted(this.gems + (if this.phase == "dig" { this.found } else { 0 }), "gem") }

/* ---- Drawing. The rock faces the player: X goes right, Y up, and Z out of it ---- */

fn look() { camera(0.0, -2.1, 13.9, 0.0, -3.6, 0.0, 33); }

fn draw() {
    look();
    sky("sky", "low");
    let high = this.rows.len();
    solid_block(#{ x: 0, y: -high / 2.0, z: -0.95, w: 9.4, h: high + 6.0, d: 0.6, color: land_of(this.at_mine()).color, look: "stone" });
    // (Solid rock goes on to each side, for a wide screen)
    for s in [-1, 1] { solid_block(#{ x: s * 14.6, y: -high / 2.0 - 1.4, z: -0.5, w: 19.0, h: high + 4.2, d: 1.5, color: mix("black", land_of(this.at_mine()).color, 0.35), look: "stone" }); solid_block(#{ x: s * 14.6, y: 0.78, z: -0.4, w: 19.0, h: 0.3, d: 1.8, round: 0.08, color: "dirt", look: "wood" }); }
    // The sides of the mine, and the ground above it with a lamp on each side
    for s in [-1, 1] { solid_block(#{ x: s * 4.35, y: -high / 2.0 + 0.5, z: 0.0, w: 1.6, h: high + 0.4, d: 1.5, color: "black", look: "stone" }); }
    for s in [-1, 1] {
        solid_block(#{ x: s * 2.6, y: 0.62, z: 0.0, w: 4.1, h: 0.24, d: 1.4, round: 0.05, color: "dirt", look: "wood" });
        solid_can(#{ x: s * 2.2, y: 1.35, z: 0.3, w: 0.12, h: 1.3, color: "dirt", look: "wood" });
        solid_ball(#{ x: s * 2.2, y: 2.1, z: 0.3, size: 0.42, color: "lamp", look: "glow" });
    }
    solid_block(#{ x: 0, y: -high + 0.2, z: 0.0, w: 8.0, h: 0.6, d: 1.4, color: "black", look: "stone" });
    for r in 0..high { for c in 0..7 { if this.rows[r][c].hp > 0 { this.block(r, c); } } }
    // Everybody who was freed watches from the top
    for i in 0..min(this.friends ?? 0, 6) { let who = friend(i); solid_goo(#{ name: "friend" + i, x: [1.05, -1.05, 2.9, -2.9, 1.65, -1.65][i], y: 0.74, z: 0.25, w: 0.5, h: 0.5, color: who[1], turn: [-15, 15, -25, 25, -20, 20][i], mood: switch this.phase { "won" => "joy", "lost" => "sad", _ => if this.swings < 4 { "worried" } else { "happy" } } }); }
    let row = glide("row", this.row);
    let col = glide("col", this.col);
    let swing = changed("swing", this.swung);
    solid_goo(#{ name: "hero", x: col - 3.0 + (this.at[1] - this.col) * swing * 0.25, y: -row - 0.46 - (this.at[0] - this.row) * swing * 0.2, z: 0.1, w: 0.84, h: 0.84, turn: (this.at[1] - this.col) * 40, tilt: 0, color: "hero",
        mood: switch this.phase { "won" => "joy", "lost" => "sad", _ => if this.swings < 4 { "worried" } else { "happy" } }, wears: #{ helmet: "", pickaxe: ["", "gem1", "gem2", "gem3", "crystal", "good"][this.pick] } });
    this.over();
}

// The rock of each kind, with a front of its own, so nobody has to go by color: earth with pebbles, cut stone, a plate of ore with
// studs, one with small crystals, and black glass
fn build_block(kind, shade, side) {
    let color = mix(kind, "ink", shade); let pale = mix(color, "light", 0.28); let dark = mix(color, "ink", 0.35); let s = if side == 0 { 1 } else { -1 };
    solid_block(#{ y: 0, w: 0.96, h: 0.96, d: 0.96, round: 0.1, color: color, look: if kind == "dirt" { "road" } else { "stone" } });
    switch kind {
        "dirt" => { for p in [[-0.32, 0.31, 0.19, 0.13], [0.35, 0.24, 0.13, 0.11], [0.3, 0.37, 0.16, 0.1], [-0.37, -0.06, 0.12, 0.14], [0.38, -0.1, 0.13, 0.1]] { solid_ball(#{ x: p[0] * s, y: p[1], z: 0.47, w: p[2], h: p[3], d: 0.09, color: if p[2] > 0.15 { mix("stone", color, 0.3) } else { pale } }); } }
        "stone" => { for p in [[-0.25, 0.3, 0.4, 0.27], [0.24, 0.32, 0.38, 0.24], [-0.33, -0.02, 0.23, 0.26], [0.33, -0.02, 0.23, 0.28]] { put_box(p[0] * s, p[1], 0.47, p[2], p[3], 0.07, if p[2] > 0.3 { pale } else { mix(color, "light", 0.12) }, 0.03); } }
        "hard" => { for q in [-1, 1] { put_box(q * 0.37, 0, 0.47, 0.15, 0.88, 0.08, pale, 0.03); put_box(0, q * 0.38, 0.47, 0.88, 0.14, 0.08, pale, 0.03); for r in [-1, 1] { put_ball(q * 0.37, r * 0.37, 0.52, 0.1, "light"); } } }
        "deep" => { for p in [[-0.34, 0.3, 24], [0.36, 0.32, -24], [-0.38, -0.06, 60], [0.38, -0.04, -58]] { solid_can(#{ x: p[0] * s, y: p[1], z: 0.48, w: 0.13, h: 0.25, top: 0.25, sides: 6, roll: -p[2] * s, tilt: 30, color: mix("gem3", "light", 0.2) }); } }
        _ => { for p in [[-0.2, 0.18, 0.5, 38], [0.22, 0.05, 0.42, -30], [-0.05, -0.25, 0.46, 12]] { solid_block(#{ x: p[0] * s, y: p[1], z: 0.44, w: p[2], h: p[2] * 0.62, d: 0.12, roll: p[3] * s, tilt: -8, round: 0.02, color: mix(mix("black", "deep", 0.35), "light", 0.14) }); } for q in [-1, 1] { put_box(q * 0.43, 0, 0.44, 0.07, 0.9, 0.08, mix("black", "light", 0.22), 0.02); put_box(0, q * 0.43, 0.44, 0.9, 0.07, 0.08, mix("black", "light", 0.22), 0.02); } }
    }
}
// The great crystal: tall ones with six sides that come to a point, small ones at their feet, and the rock they grew from
fn build_crystal() {
    for p in [[0.0, 0.0, 0.36, 0.72, 0.18], [-25.0, -0.15, 0.27, 0.54, 0.05], [25.0, 0.15, 0.27, 0.54, 0.22], [-48.0, -0.24, 0.2, 0.34, 0.26], [48.0, 0.24, 0.2, 0.34, 0.08], [-12.0, -0.14, 0.16, 0.24, 0.42], [16.0, 0.16, 0.15, 0.2, 0.44]] {
        let a = p[0].to_radians(); let tall = p[3]; let tip = p[2] * 0.8; let color = mix("crystal", if p[2] > 0.3 { "light" } else { "gem1" }, 0.3);
        solid_can(#{ x: p[1] + sin(a) * tall / 2.0, y: 0.06 + cos(a) * tall / 2.0, z: p[4], w: p[2] * 0.86, h: tall, top: 1.16, sides: 6, roll: p[0], color: color });
        solid_can(#{ x: p[1] + sin(a) * (tall + tip / 2.0), y: 0.06 + cos(a) * (tall + tip / 2.0), z: p[4], w: p[2], h: tip, top: 0, sides: 6, roll: p[0], color: mix(color, "light", 0.4) });
    }
    for i in 0..5 { solid_ball(#{ x: (i - 2) * 0.19, y: 0.05, z: 0.24 + (i % 2) * 0.14, w: 0.32, h: 0.22, d: 0.3, color: mix("deep", "ink", (i % 2) * 0.25), look: "rock" }); }
}
// A round bomb with a band, a cap, and a rope to light
fn build_bomb() {
    put_ball(0, 0, 0, 0.5, "bomb"); solid_can(#{ y: 0, w: 0.512, h: 0.09, roll: -30, color: "fuse" }); solid_can(#{ x: 0.13, y: 0.22, z: 0.04, w: 0.2, h: 0.11, roll: 30, round: 0.02, color: "stone" }); put_egg(-0.12, 0.13, 0.19, 0.12, 0.08, 0.05, "light");
    for i in 0..5 { put_ball(0.17 + i * 0.024, 0.28 + i * 0.024 - (i - 2) * (i - 2) * 0.004, 0.05 + i * 0.006, 0.065, if i % 2 == 0 { "dust" } else { "lamp" }); }
}

fn block(r, c) {
    let b = this.rows[r][c];
    let x = c - 3.0;
    let y = -r;
    if [r, c] == this.goal {
        // The great crystal
        if model("great crystal") { build_crystal(); end_model(); }
        solid_model("great crystal", #{ x: x, y: y - 0.45 });
        solid_ball(#{ x: x, y: y - 0.12, z: 0.42, size: 0.24 + wave(0.7, 0) * 0.03, color: "crystal", look: "glow" });
        return;
    }
    let bump = if this.at == [r, c] { changed("bump", this.swung) * 0.07 } else { 0.0 };
    let shade = ((r * 5 + c * 3) % 4) * 0.05;
    let name = "block " + b.kind + " " + shade + " " + (c % 2);
    if model(name) { build_block(b.kind, shade, c % 2); end_model(); }
    solid_model(name, #{ x: x, y: y, z: -bump });
    // Cracks grow as it's struck
    let worn = if b.kind == "black" { 0.0 } else { 1.0 - b.hp * 1.0 / b.most };
    if worn > 0.0 { for k in 0..(1 + worn * 5.0).to_int() { let a = k * 2.3 + r; solid_block(#{ x: x + sin(a) * 0.2, y: y + cos(a) * 0.2, z: 0.485 - bump, w: 0.05, h: 0.36, d: 0.02, roll: a * 57.0, color: "ink" }); } }
    if b.gem > 0 {
        // (Cut stones, one more for each step up in worth, so nobody has to go by color)
        let n = b.gem; let wide = [0.0, 0.52, 0.42, 0.38][n];
        for k in 0..n { let a = (k * 360.0 / n + c * 40.0).to_radians(); let far = if n == 1 { 0.0 } else { 0.21 }; let tip = luck(r * 7 + c + k) * 30.0 - 15.0; if model("gem" + n) { draw_gem("gem" + n); end_model(); } solid_model("gem" + n, #{ x: x + sin(a) * far, y: y + 0.06 + cos(a) * far, z: 0.56 - bump, size: wide * 1.12, roll: tip }); }
    }
    if b.bomb { if model("bomb") { build_bomb(); end_model(); } solid_model("bomb", #{ x: x, y: y + 0.03, z: 0.52 - bump }); solid_ball(#{ x: x + 0.27, y: y + 0.4, z: 0.6 - bump, size: 0.13 + wave(3.0, c) * 0.025, color: "fuse", look: "glow" }); }
    if b.has == "friend" { solid_goo(#{ name: "stuck" + r + "-" + c, x: x, y: y - 0.2, z: 0.36 - bump, w: 0.52, h: 0.52, color: friend(this.friends ?? 0)[1], mood: if abs(this.row - r) + abs(this.col - c) < 3 { "joy" } else { "worried" } }); }
    if b.has == "drink" { if model("drink") { draw_potion("crystal"); end_model(); } solid_model("drink", #{ x: x, y: y + 0.1, z: 0.58 - bump, size: 0.62, roll: wave(0.6, c) * 6.0 }); }
    if b.kind == "black" { return; }
    // A pip for each swing it takes
    let wide = min(b.hp * 0.18, 0.84);
    solid_block(#{ x: x, y: y - 0.33, z: 0.52 - bump, w: wide + 0.06, h: 0.2, d: 0.03, round: 0.01, color: "ink" });
    for k in 0..b.hp { solid_ball(#{ x: x + (k - (b.hp - 1) / 2.0) * (wide / b.hp), y: y - 0.33, z: 0.545 - bump, w: 0.13, h: 0.13, d: 0.06, color: "pip" }); }
}

fn at_mine() { if this.phase == "won" || this.phase == "shop" { max(this.mine - (if this.phase == "won" { 1 } else { 0 }), 1) } else { this.mine } }

fn over() {
    rect(0.03, 0.03, 0.27, 0.085, 0.042, "shade");
    text("Mine " + this.at_mine(), 0.165, 0.073, 0.05, "light");
    let shown = this.gems + (if this.phase == "dig" { this.found } else { 0 });
    rect(0.7, 0.03, 0.27, 0.085, 0.042, "shade");
    sign("gem", 0.72, 0.045, 0.058, 0.055, "gem1");
    text("" + shown, 0.865, 0.073, 0.05, "light");
    if this.phase == "dig" {
        rect(0.34, 0.03, 0.32, 0.085, 0.042, if this.swings < 4 { "bad" } else { "shade" });
        text(this.swings + (if this.swings == 1 { " swing" } else { " swings" }), 0.5, 0.073, 0.05, "light");
    }
    if this.phase == "shop" {
        rect(0.03, 0.27, 0.94, 1.06, 0.06, "shade");
        rect(0.05, 0.29, 0.9, 1.02, 0.05, "panel");
        let land = land_of(this.mine);
        text("Mine " + this.mine + ": " + land.name, 0.5, 0.338, 0.055, "ink");
        text(land.says, 0.5, 0.391, 0.036, "soft");
        for i in 0..3 {
            let id = ["pick", "arm", "lamp"][i];
            let y = 0.42 + i * 0.235;
            let cost = this.price(id);
            let full = this[id] >= most(id);
            rect(0.09, y, 0.82, 0.21, 0.04, "card");
            oval(0.115, y + 0.045, 0.12, 0.12, ["button", "good", "gold"][i]);
            switch id { "pick" => { line(0.15, y + 0.135, 0.195, y + 0.085, 0.012, "light"); line(0.165, y + 0.07, 0.21, y + 0.1, 0.014, "light"); } "arm" => sign("bolt", 0.143, y + 0.065, 0.064, 0.08, "light"), _ => sign("sun", 0.14, y + 0.07, 0.07, 0.07, "light") }
            text_left(this.named(id), 0.26, y + 0.055, 0.05, "ink");
            text_left(says(id), 0.26, y + 0.105, 0.032, "soft");
            for k in 0..most(id) { plain_oval(0.26 + k * 0.036, y + 0.145, 0.024, 0.024, if k < this[id] { "button" } else { "off" }); }
            rect(0.68, y + 0.12, 0.21, 0.07, 0.03, if full { "off" } else if this.gems >= cost { "good" } else { "off" });
            if full { text("Full", 0.785, y + 0.156, 0.04, "light"); } else { sign("gem", 0.7, y + 0.135, 0.042, 0.04, "gem1"); text("" + cost, 0.81, y + 0.156, 0.042, "light"); }
        }
        rect(0.2, 1.15, 0.6, 0.12, 0.05, "button");
        text("Dig!", 0.5, 1.212, 0.06, "light");
    } else if this.phase != "dig" && this.wait <= 0.0 {
        let won = this.phase == "won";
        draw_card(#{ title: if won { if demo() { "Found it!" } else { "You found it!" } } else { "Out of swings" }, good: won, goo: "hero", says: if !won && (this.short ?? 0) > 0 && this.short < 5 { "Only " + this.short + (if this.short == 1 { " swing" } else { " swings" }) + " short! +" + counted(this.found, "gem") } else { "+" + counted(this.found, "gem") } }, [["shop", "Go on"]]);
    }
}

/* ---- A demo ---- */
// A few mines are dug: along the way that takes the fewest swings to the great crystal, with the gems beside it picked up

fn watch_start() { this.mine = 3 + random(8); this.pick = 2 + random(3); this.arm = 5; this.lamp = 3; this.friends = random(4); this.gems = 40; this.acts = 0; this.build(); }
fn next_press() {
    if this.phase == "shop" {
        for id in ["pick", "arm", "lamp"] { if this[id] < most(id) && this.gems >= this.price(id) { return #{ act: ["spot", id], aim: 1.0 }; } }
        this.acts += 1;
        return if this.acts > 1 { "next" } else { ["spot", "on"] };
    }
    if this.phase != "dig" { return if this.wait > 0.0 { () } else { #{ act: ["spot", "shop"], aim: 2.5 } }; }
    // Every way from what's open, by its swings. The one to the crystal is followed back to its first block
    let high = this.rows.len(); let far = []; far.pad(high * 7, 9999); let from = []; from.pad(high * 7, -1); let line = [];
    for r in 0..high { for c in 0..7 { let b = this.rows[r][c]; if b.hp > 0 && b.kind != "black" && this.beside(r, c) != () {
        let i = r * 7 + c; far[i] = b.hp; line.push(i);
        if b.gem > 0 && b.hp == 1 && this.swings > this.best { return #{ act: ["spot", r + "," + c], aim: 0.35, rest: 0.3 }; }
    } } }
    while line.len() > 0 {
        let k = 0; for i in 1..line.len() { if far[line[i]] < far[line[k]] { k = i; } }
        let at = line.remove(k); let r = at / 7; let c = at % 7;
        if [r, c] == this.goal { while from[at] >= 0 { at = from[at]; } return #{ act: ["spot", at / 7 + "," + at % 7], aim: 0.35, rest: 0.25 }; }
        for to in [[r + 1, c], [r - 1, c], [r, c + 1], [r, c - 1]] {
            if to[0] < 0 || to[0] >= high || to[1] < 0 || to[1] > 6 || this.rows[to[0]][to[1]].hp <= 0 { continue; }
            let i = to[0] * 7 + to[1]; let n = far[at] + this.rows[to[0]][to[1]].hp;
            if n < far[i] { far[i] = n; from[i] = at; if !line.contains(i) { line.push(i); } }
        }
    }
    "next"
}
