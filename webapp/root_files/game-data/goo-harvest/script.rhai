// Goo Harvest. A farm has four fields around a yard with the barn. Each of `fields` is #{ x, z, crop, open, cost, paid, ripe },
// where `ripe` has, for each plant in 6 rows of 7, when it's ripe again. `sold` counts each crop toward the farm's `order`.

fn start(puzzle) {
    let game = #{ farm: 1, coins: 0, cut: 0, basket: 0, feet: 0 };
    game.build();
    game
}

fn crops() { ["wheat", "corn", "pumpkin", "berry"] }
fn worth(crop) { [2, 5, 9, 16][crop] }
fn across() { 7 }
fn down() { 6 }
fn gap() { 0.78 }
fn room() { 20 + this.basket * 15 }
fn reach() { 0.85 + this.cut * 0.17 }
fn pace() { 3.3 + this.feet * 0.4 }

fn build() {
    this.phase = "play"; this.time = 0.0; this.wait = 0.0; this.x = 0.0; this.z = 1.6; this.way = 0.0; this.held = [0, 0, 0, 0]; this.stick = (); this.pull = [0.0, 0.0]; this.swing = 0.0; this.told = 0.0; this.sold = [0, 0, 0, 0]; this.spent = 0.0;
    this.fields = [];
    // The first field is always open. The others cost more on later farms
    let kinds = [0, 1, 2, 3];
    if this.farm > 1 { kinds = shuffled(kinds); kinds.remove(kinds.index_of(0)); kinds.insert(0, 0); }
    let costs = [0, 90, 420, 1300];
    for i in 0..4 {
        let c = kinds[i];
        let ripe = [];
        for k in 0..across() * down() { ripe.push(0.0); }
        this.fields.push(#{ x: [-4.0, 4.0, -4.0, 4.0][i], z: [-4.6, -4.6, 5.0, 5.0][i], crop: c, open: i == 0, cost: costs[c] * (1 + this.farm) / 2, paid: 0, ripe: ripe });
    }
    let more = min(this.farm, 8);
    this.order = [120 + more * 50, 90 + more * 45, 60 + more * 40, 40 + more * 30];
}

/* ---- Steering ---- */

fn on_press(x, y) { if this.phase != "play" { return false; } this.stick = [x, y]; this.pull = [0.0, 0.0]; true }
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

fn upgrades() { ["cut", "basket", "feet"] }
fn named(id) { switch id { "cut" => "Wider cut", "basket" => "Basket", _ => "Faster feet" } }
fn price(id) { if this[id] >= 8 { 0 } else { let first = switch id { "cut" => 45, "basket" => 30, _ => 40 }; first * (this[id] + 1) * (this[id] + 2) / 2 } }

fn spots() {
    if this.phase == "won" { return if this.wait > 0.0 { [] } else { [#{ id: "on", x: 0.2, y: 0.9, w: 0.6, h: 0.13, label: "Farm " + (this.farm + 1) }] }; }
    let all = [];
    for i in 0..3 { let id = upgrades()[i]; all.push(#{ id: id, x: 0.05 + i * 0.31, y: 1.31, w: 0.28, h: 0.2, label: named(id) + ", " + this.price(id) + " coins" }); }
    all
}

fn on_key(key) { if ["1", "2", "3"].contains(key) && this.phase == "play" { this.on_spot(upgrades()[parse_int(key) - 1]) } else { false } }

fn on_spot(id) {
    if id == "on" { sound("tap"); this.farm += 1; this.build(); return true; }
    let cost = this.price(id);
    let x = 0.19 + upgrades().index_of(id) * 0.31;
    if this[id] >= 8 { sound("no"); return false; }
    if this.coins < cost { sound("no"); rise("Need " + (cost - this.coins) + " more", x, 1.27, 0.045, "light"); return "keep"; }
    this.coins -= cost;
    this[id] += 1;
    sound("buy"); burst(x, 1.4, "gold", 14);
    true
}

/* ---- Each moment ---- */

fn carried() { this.held[0] + this.held[1] + this.held[2] + this.held[3] }

fn on_frame(seconds) {
    this.wait = max(this.wait - seconds, 0.0);
    seconds = min(seconds, 0.05);
    this.time += seconds;
    if this.phase != "play" { return true; }
    this.swing = max(this.swing - seconds * 3.0, 0.0);
    this.told = max(this.told - seconds, 0.0);
    let dx = this.pull[0];
    let dz = this.pull[1];
    if held("ArrowLeft") || held("a") { dx -= 1.0; }
    if held("ArrowRight") || held("d") { dx += 1.0; }
    if held("ArrowUp") || held("w") { dz -= 1.0; }
    if held("ArrowDown") || held("s") { dz += 1.0; }
    let far = distance(0, 0, dx, dz);
    if far > 0.15 {
        if far > 1.0 { dx /= far; dz /= far; }
        this.way = atan(dx, dz).to_degrees();
        let by = this.pace() * seconds;
        // Around the barn, and inside the fence
        let x = limit(this.x + dx * by, -7.2, 7.2);
        let z = limit(this.z + dz * by, -7.6, 8.0);
        if !in_barn(x, z) { this.x = x; this.z = z; } else if !in_barn(x, this.z) { this.x = x; } else if !in_barn(this.x, z) { this.z = z; }
        this.spent = 0.0;
    }
    this.harvest();
    this.sell();
    this.pay(seconds, far > 0.15);
    true
}

fn in_barn(x, z) { x < 1.75 && x > -2.65 && z > -1.9 && z < 0.55 }

fn plant_at(f, k) { [f.x + (k % across() - 3) * gap(), f.z + (k / across() - 2.5) * gap()] }

fn harvest() {
    let room = this.room() - this.carried();
    let near = this.reach();
    for i in 0..4 {
        let f = this.fields[i];
        if !f.open || abs(f.x - this.x) > 2.9 + near || abs(f.z - this.z) > 2.6 + near { continue; }
        for k in 0..across() * down() {
            if f.ripe[k] > this.time { continue; }
            let p = plant_at(f, k);
            if abs(p[0] - this.x) > near || distance(p[0], p[1], this.x, this.z) > near { continue; }
            if room <= 0 { if this.told <= 0.0 { this.told = 2.0; sound("full"); this.say("Basket is full", "light"); } return; }
            room -= 1;
            this.held[f.crop] += 1;
            this.fields[i].ripe[k] = this.time + 11.0 + f.crop * 2.5 + random() * 3.0;
            this.swing = 1.0;
            sound("cut");
            this.look();
            let at = on_screen(p[0], 0.4, p[1]);
            if at != () { burst(at.x, at.y, crops()[f.crop], 4); }
        }
    }
}

fn say(words, color) { this.look(); let at = on_screen(this.x, 1.5, this.z); if at != () { rise(words, limit(at.x, 0.25, 0.75), at.y, 0.065, color); } }

fn sell() {
    if this.carried() == 0 || distance(this.x, this.z, 0.0, 1.5) > 1.15 { return; }
    let sum = 0;
    for c in 0..4 { sum += this.held[c] * worth(c); this.sold[c] += this.held[c]; this.held[c] = 0; }
    this.coins += sum;
    sound("sell"); this.say("+" + sum, "gold");
    this.look();
    let at = on_screen(0.0, 1.0, 0.6);
    if at != () { burst(at.x, at.y, "gold", 24); }
    this.check();
}

fn check() {
    for f in this.fields { if !f.open { return; } }
    for c in 0..4 { if this.sold[c] < this.order[c] { return; } }
    this.phase = "won"; this.wait = 1.0; this.stick = (); this.pull = [0.0, 0.0]; this.coins += 200 * this.farm;
    sound("win");
    for k in 0..4 { burst(0.2 + k * 0.2, 0.45, crops()[k], 24); }
}

fn sign_at(f) { [f.x - (if f.x > 0.0 { 2.0 } else { -2.0 }), f.z - (if f.z > 0.0 { 2.6 } else { -2.6 })] }

// Coins go into a field's sign while you stand by it
fn pay(seconds, walking) {
    for i in 0..4 {
        let f = this.fields[i];
        if f.open { continue; }
        let s = sign_at(f);
        if distance(s[0], s[1], this.x, this.z) > 1.05 { continue; }
        if walking || this.coins == 0 { return; }
        this.spent += seconds;
        if this.spent < 0.25 { return; }
        let n = min(min(max((f.cost * seconds * 0.9).ceiling().to_int(), 1), this.coins), f.cost - f.paid);
        this.coins -= n;
        this.fields[i].paid += n;
        sound("pay");
        if this.fields[i].paid >= f.cost {
            this.fields[i].open = true;
            sound("open"); this.say("New field!", "gold"); this.look();
            let at = on_screen(f.x, 0.4, f.z);
            if at != () { burst(at.x, at.y, crops()[f.crop], 34); }
            this.check();
        }
        return;
    }
}

fn finished() { false }
fn status() { "Farm " + this.farm + ". " + this.coins + " coins, " + this.carried() + " of " + this.room() + " in the basket" }

/* ---- Drawing ---- */

fn look() { let x = limit(this.x, -4.6, 4.6) * 0.8; camera(x, 8.6, this.z + 7.6, x, 0.0, this.z - 0.6, 46); }

fn draw() {
    this.look();
    sky("sky", "low");
    haze("low", 20.0, 40.0);
    solid_block(#{ x: 0, y: -0.5, z: 0, w: 90, h: 1, d: 90, color: "grass", look: "grass" });
    this.around();
    this.barn();
    for f in this.fields {
        if abs(f.z - this.z) > 13.0 { continue; }
        solid_block(#{ x: f.x, y: 0.0, z: f.z, w: 5.9, h: 0.12, d: 5.1, round: 0.05, color: if f.open { "soil" } else { mix("soil", "grass", 0.6) }, look: if f.open { "plain" } else { "grass" } });
        if f.open {
            for r in 0..down() { solid_block(#{ x: f.x, y: 0.06, z: f.z + (r - 2.5) * gap(), w: 5.6, h: 0.1, d: 0.42, round: 0.05, color: "soil2" }); }
            for k in 0..across() * down() { let p = plant_at(f, k); this.plant(f.crop, p[0], p[1], f.ripe[k] - this.time, k); }
        } else {
            for k in 0..5 { solid_ball(#{ x: f.x - 2.0 + k, y: 0.05, z: f.z + sin(k * 2.7) * 1.6, w: 0.8, h: 0.5, color: "leaves2", look: "grass" }); }
            let s = sign_at(f);
            solid_can(#{ x: s[0], y: 0.03, z: s[1], w: 2.0, h: 0.08, color: mix("gold", "grass", 0.35) });
            solid_can(#{ x: s[0], y: 0.45, z: s[1], w: 0.13, h: 0.9, color: "trunk", look: "wood" });
            solid_block(#{ x: s[0], y: 1.15, z: s[1], w: 1.25, h: 0.75, d: 0.12, round: 0.05, color: "fence", look: "wood" });
        }
    }
    let busy = this.swing > 0.0;
    solid_goo(#{ name: "hero", x: this.x, y: 0, z: this.z, w: 0.95, h: 0.95, color: "hero", turn: this.way, mood: if this.phase == "won" { "joy" } else if this.carried() >= this.room() { "worried" } else { "happy" }, wears: ["sprout"] });
    if busy {
        // The scythe's sweep
        for k in 0..9 { let a = this.time * 14.0 + k * 0.22; solid_ball(#{ x: this.x + sin(a) * this.reach() * 0.85, y: 0.35, z: this.z + cos(a) * this.reach() * 0.85, size: 0.08 + k * 0.016, color: "light", look: "glow" }); }
    }
    this.basket_on();
    this.over();
}

fn plant(crop, x, z, left, k) {
    if left > 0.0 {
        // It comes up again little by little
        let g = limit(1.0 - left / 14.0, 0.1, 1.0);
        solid_can(#{ x: x, y: 0.1 + g * 0.16, z: z, w: 0.18, h: 0.12 + g * 0.3, top: 0, color: "sprout" });
        return;
    }
    let sway = wave(1.6, x * 0.7 + z) * 5.0;
    let turn = k * 67 % 360;
    switch crop {
        0 => {
            solid_can(#{ x: x, y: 0.32, z: z, w: 0.3, h: 0.6, top: 1.3, roll: sway, color: "stalk", look: "grass" });
            for i in 0..3 { let a = turn + i * 2.1; solid_ball(#{ x: x + sin(a) * 0.17 - sway * 0.008, y: 0.75 + (i % 2) * 0.1, z: z + cos(a) * 0.17, w: 0.2, h: 0.42, roll: sway - sin(a) * 14.0, color: "wheat", look: "grass" }); }
        }
        1 => {
            solid_can(#{ x: x, y: 0.5, z: z, w: 0.13, h: 1.0, roll: sway * 0.5, color: "husk" });
            for i in 0..2 { let s = if i == 0 { 1 } else { -1 }; solid_ball(#{ x: x + s * 0.17, y: 0.48, z: z, w: 0.42, h: 0.13, d: 0.18, roll: s * -35, color: "husk", look: "grass" }); }
            solid_ball(#{ x: x + 0.1, y: 0.8, z: z + 0.1, w: 0.24, h: 0.5, roll: -12, color: "corn" });
        }
        2 => {
            solid_ball(#{ x: x, y: 0.28, z: z, w: 0.62, h: 0.48, turn: turn, color: "pumpkin" });
            for s in [-1, 1] { solid_ball(#{ x: x + s * 0.13, y: 0.28, z: z + 0.05, w: 0.34, h: 0.46, d: 0.52, color: mix("pumpkin", "warn", 0.15) }); }
            solid_can(#{ x: x, y: 0.55, z: z, w: 0.1, h: 0.16, roll: 12, color: "bush" });
        }
        _ => {
            solid_ball(#{ x: x, y: 0.34, z: z, w: 0.68, h: 0.62, color: "bush", look: "grass" });
            for i in 0..4 { let a = turn + i * 1.6; solid_ball(#{ x: x + sin(a) * 0.26, y: 0.4 + (i % 2) * 0.16, z: z + abs(cos(a)) * 0.26 + 0.05, size: 0.19, color: "berry" }); }
        }
    }
}

// What's carried, heaped up in a basket on its back
fn basket_on() {
    let a = this.way * 0.0174533;
    let x = this.x - sin(a) * 0.58;
    let z = this.z - cos(a) * 0.58;
    solid_can(#{ x: x, y: 0.42, z: z, w: 0.52, h: 0.42, top: 1.25, color: "basket", look: "wood" });
    let part = this.carried() * 1.0 / this.room();
    let shown = (part * 12.0).ceiling().to_int();
    let k = 0;
    for c in 0..4 {
        let n = if this.carried() > 0 { (this.held[c] * 1.0 / this.carried() * shown).round().to_int() } else { 0 };
        for j in 0..n { let t = k * 2.4; solid_ball(#{ x: x + sin(t) * 0.17, y: 0.66 + k * 0.035, z: z + cos(t) * 0.17, size: 0.24, color: crops()[c] }); k += 1; }
    }
}

fn barn() {
    let z = -0.9;
    solid_block(#{ x: 0, y: 0.85, z: z, w: 2.7, h: 1.7, d: 1.9, color: "barn", look: "wood" });
    for s in [-1, 1] { solid_block(#{ x: s * 0.78, y: 2.02, z: z, w: 1.95, h: 0.2, d: 2.3, round: 0.04, roll: s * 38, color: "roof", look: "wood" }); }
    solid_block(#{ x: 0, y: 1.85, z: z, w: 1.5, h: 0.7, d: 1.7, color: "barn", look: "wood" });
    solid_block(#{ x: 0, y: 0.62, z: z + 0.96, w: 1.15, h: 1.24, d: 0.08, color: "trim" });
    solid_block(#{ x: 0, y: 0.58, z: z + 1.0, w: 0.98, h: 1.14, d: 0.08, color: "door", look: "wood" });
    for s in [-1, 1] { solid_block(#{ x: 0, y: 0.6, z: z + 1.05, w: 0.1, h: 1.4, d: 0.05, roll: s * 40, color: "trim" }); }
    solid_can(#{ x: -1.95, y: 1.4, z: z - 0.4, w: 1.0, h: 2.8, color: "silo", look: "stone" });
    solid_ball(#{ x: -1.95, y: 2.8, z: z - 0.4, size: 1.0, color: "roof" });
    // Where everything is sold
    solid_can(#{ x: 0, y: 0.03, z: 1.5, w: 2.2, h: 0.08, color: mix("gold", "grass", 0.25) });
    solid_can(#{ x: 0, y: 0.05, z: 1.5, w: 1.8, h: 0.08, color: mix("grass", "light", 0.2), look: "grass" });
}

fn around() {
    for i in 0..13 {
        for z in [-8.2, 8.7] { let x = -7.8 + i * 1.3; solid_block(#{ x: x, y: 0.35, z: z, w: 0.16, h: 0.75, d: 0.16, color: "fence", look: "wood" }); if i < 12 { solid_block(#{ x: x + 0.65, y: 0.45, z: z, w: 1.3, h: 0.12, d: 0.07, color: "fence", look: "wood" }); } }
        for x in [-7.8, 7.8] { let z = -8.2 + i * 1.4; if abs(z - this.z) < 11.0 { solid_block(#{ x: x, y: 0.35, z: z, w: 0.16, h: 0.75, d: 0.16, color: "fence", look: "wood" }); if i < 12 { solid_block(#{ x: x, y: 0.45, z: z + 0.7, w: 0.07, h: 0.12, d: 1.4, color: "fence", look: "wood" }); } } }
    }
    for i in 0..26 {
        let a = i * 0.2417;
        let x = sin(a) * (11.0 + i % 3);
        let z = cos(a) * (11.6 + i % 4);
        if z - this.z > 5.5 { continue; }
        solid_can(#{ x: x, y: 0.6, z: z, w: 0.42, h: 1.3, color: "trunk", look: "wood" });
        solid_ball(#{ x: x, y: 2.0, z: z, w: 2.2, h: 2.0 + (i % 3) * 0.3, color: if i % 2 == 0 { "leaves" } else { "leaves2" }, look: "grass" });
    }
    for i in 0..18 { let x = sin(i * 4.7) * 7.0; let z = cos(i * 3.1) * 1.3 + 0.8; if !in_barn(x, z) { solid_ball(#{ x: x, y: 0.07, z: z, w: 0.17, h: 0.1, color: if i % 2 == 0 { "petal" } else { "gold" } }); } }
}

fn crop_icon(c, x, y, s) {
    switch c {
        0 => for k in 0..3 { oval(x - s * 0.16 + (k - 1) * s * 0.26, y - s * 0.45 + abs(k - 1) * s * 0.14, s * 0.32, s * 0.8, "wheat"); },
        1 => { oval(x - s * 0.24, y - s * 0.48, s * 0.48, s * 0.96, "corn"); oval(x - s * 0.36, y - s * 0.02, s * 0.36, s * 0.52, "husk"); oval(x, y - s * 0.02, s * 0.36, s * 0.52, "husk"); }
        2 => { oval(x - s * 0.48, y - s * 0.32, s * 0.96, s * 0.76, "pumpkin"); oval(x - s * 0.2, y - s * 0.32, s * 0.4, s * 0.76, mix("pumpkin", "light", 0.2)); rect(x - s * 0.06, y - s * 0.48, s * 0.12, s * 0.2, s * 0.04, "bush"); }
        _ => { for p in [[-0.4, -0.05], [0.02, -0.08], [-0.2, 0.18], [-0.2, -0.36]] { oval(x + p[0] * s, y + p[1] * s, s * 0.42, s * 0.42, "berry"); } }
    }
}

fn over() {
    rect(0.03, 0.03, 0.27, 0.085, 0.042, "shade");
    oval(0.046, 0.046, 0.054, 0.054, "gold");
    text("" + this.coins, 0.19, 0.073, 0.05, "light");
    let full = this.carried() >= this.room();
    rect(0.03, 0.13, 0.27, 0.065, 0.032, if full { "warn" } else { "shade" });
    text(this.carried() + " / " + this.room(), 0.165, 0.164, 0.04, "light");
    // The order
    rect(0.4, 0.03, 0.57, 0.165, 0.04, "shade");
    text("Farm " + this.farm + " order", 0.685, 0.058, 0.034, "light");
    for i in 0..4 {
        let c = i;
        let x = 0.47 + i * 0.142;
        let done = this.sold[c] >= this.order[c];
        this.crop_icon(c, x, 0.107, 0.05);
        if done { sign("check", x - 0.024, 0.142, 0.05, 0.045, "sprout"); } else { text("" + (this.order[c] - this.sold[c]), x, 0.167, 0.036, "light"); }
    }
    if this.phase == "play" {
        for f in this.fields {
            if f.open { continue; }
            let s = sign_at(f);
            let at = on_screen(s[0], 1.15, s[1] + 0.07);
            if at == () || at.y > 1.25 || at.y < 0.22 { continue; }
            let k = 11.0 / at.far;
            this.crop_icon(f.crop, at.x - 0.038 * k, at.y, 0.038 * k);
            text("" + (f.cost - f.paid), at.x + 0.022 * k, at.y + 0.003, 0.035 * k, "ink");
        }
        for i in 0..3 {
            let id = upgrades()[i];
            let x = 0.05 + i * 0.31;
            let cost = this.price(id);
            let can = cost > 0 && this.coins >= cost;
            rect(x, 1.31, 0.28, 0.2, 0.04, "panel");
            text(named(id), x + 0.14, 1.345, 0.041, "ink");
            for k in 0..8 { plain_oval(x + 0.036 + k * 0.0265, 1.374, 0.02, 0.02, if k < this[id] { "button" } else { "off" }); }
            rect(x + 0.03, 1.413, 0.22, 0.075, 0.032, if can { "good" } else { "off" });
            if cost == 0 { text("Full", x + 0.14, 1.452, 0.042, "light"); } else { oval(x + 0.05, 1.432, 0.038, 0.038, "gold"); text("" + cost, x + 0.155, 1.452, 0.044, "light"); }
        }
        if this.stick != () {
            ring(this.stick[0] - 0.12, this.stick[1] - 0.12, 0.24, 0.24, 0.012, "stick");
            plain_oval(this.stick[0] + this.pull[0] * 0.07 - 0.05, this.stick[1] + this.pull[1] * 0.07 - 0.05, 0.1, 0.1, "stick");
        } else if this.time < 6.0 && this.farm == 1 { rect(0.13, 1.18, 0.74, 0.085, 0.042, "shade"); text("Slide to walk into the wheat", 0.5, 1.223, 0.042, "light"); }
    } else if this.wait <= 0.0 {
        rect(0.09, 0.44, 0.82, 0.62, 0.06, "shade");
        rect(0.11, 0.46, 0.78, 0.58, 0.05, "panel");
        text("The order is ready!", 0.5, 0.54, 0.068, "good");
        goo(#{ name: "cheer", x: 0.39, y: 0.595, size: 0.22, color: "hero", mood: "joy", wears: ["sprout"] });
        text("+" + 200 * this.farm + " coins", 0.5, 0.86, 0.048, "soft");
        rect(0.2, 0.9, 0.6, 0.12, 0.05, "button");
        text("Farm " + (this.farm + 1), 0.5, 0.962, 0.056, "light");
    }
}
