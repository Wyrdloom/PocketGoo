// Goo Harvest. A farm has four fields around a yard with the barn. Each of `fields` is #{ x, z, crop, open, cost, paid, ripe },
// where `ripe` has, for each plant in 6 rows of 7, when it's ripe again. `sold` counts each crop toward the farm's `order`.
// `asks` is a visitor in the yard with a wish, #{ who, crop, n, pay }, `golden` a plant that shines, [field, plant], and `helped` how
// many visitors have had theirs. `land` is what kind of farm it is, one of the content's, and `offer` the two to choose from for the next.
// `slide` is how fast it's sliding on a frosty one, `bunnies` who's running off with a bite, and `next_rain` when it rains. Every farm and every three visitors bring a chick, who follows along and pecks up a few coins.

fn start(puzzle) {
    let game = #{ farm: 1, coins: 0, cut: 0, basket: 0, feet: 0, helped: 0, land: "meadow", offer: [] };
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

fn land() { let l = this.land ?? "meadow"; content("lands")[l] }
// A color of the land's own, or the game's
fn hue(name) { this.land().c[name] ?? name }
// Two kinds of farm to choose from, never the one that's just been: new ones first, and later any
fn offers() {
    let been = this.land ?? "meadow";
    let all = content("order").filter(|l| l != been);
    let to = this.farm % 5;
    let one = content("order")[to];
    if !all.contains(one) { one = all[0]; }
    let rest = all.filter(|l| l != one);
    this.offer = [one, pick(rest)];
}
fn build() {
    this.slide = [0.0, 0.0]; this.bunnies = []; this.next_rain = 16.0; this.wet = 0.0; this.next_bunny = 5.0; this.offer = [];
    this.phase = "play"; this.time = 0.0; this.wait = 0.0; this.x = 0.0; this.z = 1.6; this.way = 0.0; this.held = [0, 0, 0, 0]; this.stick_up(); this.swing = 0.0; this.told = 0.0; this.sold = [0, 0, 0, 0]; this.spent = 0.0;
    this.asks = (); this.next_ask = 14.0; this.golden = (); this.next_gold = 22.0; this.glad = 0.0;
    this.fields = [];
    // The first field is always open. The others cost more on later farms
    let kinds = [0, 1, 2, 3];
    if this.farm > 1 { kinds = shuffled(kinds); kinds.remove(kinds.index_of(0)); kinds.insert(0, 0); }
    // (Where it rains, more grows, so more is asked for, and land costs more)
    let costs = if this.land == "rain" { [0, 110, 530, 1650] } else { [0, 90, 420, 1300] };
    for i in 0..4 {
        let c = kinds[i];
        let ripe = [];
        for k in 0..across() * down() { ripe.push(0.0); }
        this.fields.push(#{ x: [-4.0, 4.0, -4.0, 4.0][i], z: [-4.6, -4.6, 5.0, 5.0][i], crop: c, open: i == 0, cost: costs[c] * (1 + this.farm) / 2, paid: 0, ripe: ripe });
    }
    let more = min(this.farm, 8);
    this.order = [120 + more * 50, 90 + more * 45, 60 + more * 40, 40 + more * 30];
    if this.land == "rain" { this.order = this.order.map(|n| n * 6 / 5); }
}

/* ---- Surprises: visitors, golden plants, and chicks ---- */

fn chicks() { min(this.farm - 1 + (this.helped ?? 0) / 3, 6) }
fn yard() { [3.3, 0.35] }

// What each kind of farm does by itself
fn land_step(seconds) {
    switch this.land ?? "meadow" {
        "rain" => {
            if this.wet > 0.0 {
                this.wet -= seconds;
                // Up it all comes, a few plants at a time
                for f in 0..4 { for k in 0..across() * down() { if this.fields[f].open && this.fields[f].ripe[k] > this.time && random(18) == 0 { this.fields[f].ripe[k] = this.time; } } }
                if this.wet <= 0.0 {
                    // (And whatever is left with the last drops)
                    for f in 0..4 { for k in 0..across() * down() { if this.fields[f].open { this.fields[f].ripe[k] = min(this.fields[f].ripe[k], this.time); } } }
                    this.next_rain = this.time + 26.0 + random() * 6.0;
                }
            } else if this.time >= this.next_rain { this.wet = 3.0; sound("shower"); this.say("Rain!", "light"); }
        }
        "bunny" => {
            if this.time >= this.next_bunny && this.bunnies.len() < 3 {
                let open = this.fields.filter(|f| f.open);
                let f = pick(open);
                let side = if f.x < 0.0 { 1.0 } else { -1.0 };
                // Out of a field, across the farm, and through the fence on the other side
                this.bunnies.push(#{ x: f.x, z: f.z + random() * 3.0 - 1.5, way: side, crop: f.crop, id: random(1000), t: 0.0 });
                this.next_bunny = this.time + 6.0 + random() * 5.0;
                sound("hello");
            }
            let i = this.bunnies.len() - 1;
            while i >= 0 {
                let b = this.bunnies[i];
                b.t += seconds;
                // (It sits up and looks around before it runs)
                if b.t > 0.9 { b.x += b.way * seconds * 2.7; }
                this.bunnies[i] = b;
                if distance(b.x, b.z, this.x, this.z) < 0.85 {
                    let pay = (4 + min(this.farm, 6)) * worth(b.crop);
                    this.coins += pay; sound("caught"); this.say("Caught! +" + pay, "gold"); this.bunnies.remove(i);
                    this.look(); let at = on_screen(b.x, 0.5, b.z);
                    if at != () { burst(at.x, at.y, crops()[b.crop], 26); }
                } else if abs(b.x) > 9.0 { this.bunnies.remove(i); }
                i -= 1;
            }
        }
        _ => {}
    }
}

fn surprises(seconds) {
    // (A farm from before there were any)
    if this.next_ask == () { this.next_ask = this.time + 6.0; this.next_gold = this.time + 15.0; this.glad = 0.0; this.helped = this.helped ?? 0; }
    this.glad = max(this.glad - seconds, 0.0);
    if this.glad > 0.0 { return; }
    if this.asks == () && this.time >= this.next_ask {
        let open = this.fields.filter(|f| f.open);
        let crop = pick(open).crop;
        let n = 6 + random(5) + min(this.farm, 5) * 2;
        // (Three times what the barn pays)
        this.asks = #{ who: random(content("visitors").len()), crop: crop, n: n, pay: n * worth(crop) * 3 };
        sound("hello");
    }
    if this.golden == () && this.time >= this.next_gold {
        let i = random(4);
        let k = random(across() * down());
        if this.fields[i].open && this.fields[i].ripe[k] <= this.time { this.golden = [i, k]; sound("shine"); }
    }
    if this.asks != () {
        let y = yard();
        if distance(this.x, this.z, y[0], y[1]) < 1.5 {
            let a = this.asks;
            if this.held[a.crop] >= a.n {
                this.held[a.crop] -= a.n; this.sold[a.crop] += a.n;
                this.coins += a.pay; this.helped += 1; this.glad = 2.2;
                this.asks_last = a; this.asks = (); this.next_ask = this.time + 24.0 + random() * 14.0;
                sound("win"); this.say("+" + a.pay, "gold"); this.look();
                let at = on_screen(y[0], 1.0, y[1]);
                if at != () { burst(at.x, at.y, "gold", 30); burst(at.x, at.y, crops()[a.crop], 20); }
                if this.farm < 7 && this.helped % 3 == 0 && this.chicks() <= 6 { this.say("A chick joins you!", "light"); sound("cheep"); }
                this.check();
            } else if this.told <= 0.0 && this.held[a.crop] > 0 { this.told = 2.0; this.say((a.n - this.held[a.crop]) + " more, please", "light"); }
        }
    }
}

/* ---- Steering ---- */

fn on_press(x, y) { if this.phase != "play" { return false; } this.stick_down(x, y); true }
fn on_move(x, y) {
    this.stick_move(x, y);
    true
}
fn on_release(x, y) { this.stick_up(); true }

fn upgrades() { ["cut", "basket", "feet"] }
fn named(id) { switch id { "cut" => "Wider cut", "basket" => "Basket", _ => "Faster feet" } }
fn price(id) { if this[id] >= 8 { 0 } else { let first = switch id { "cut" => 45, "basket" => 30, _ => 40 }; price_by_steps(first, this[id]) } }

fn buttons() {
    if (this.offer ?? []).len() < 2 { return [["on", "Farm " + (this.farm + 1)]]; }
    let lands = content("lands");
    [["on", lands[this.offer[0]].name], ["other", lands[this.offer[1]].name]]
}
fn spots() {
    if this.phase == "won" { return if this.wait > 0.0 { [] } else { card_spots(this.buttons()) }; }
    let all = [];
    for i in 0..3 { let id = upgrades()[i]; all.push(#{ id: id, x: 0.05 + i * 0.31, y: 1.31, w: 0.28, h: 0.2, label: named(id) + ", " + counted(this.price(id), "coin") }); }
    all
}

fn on_key(key) { if ["1", "2", "3"].contains(key) && this.phase == "play" { this.on_spot(upgrades()[parse_int(key) - 1]) } else { false } }

fn on_spot(id) {
    if id == "on" || id == "other" {
        sound("tap");
        if (this.offer ?? []).len() > 1 { this.land = this.offer[if id == "on" { 0 } else { 1 }]; }
        this.farm += 1; this.build();
        return true;
    }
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
    let push = this.steer();
    let dx = push[0];
    let dz = push[1];
    let far = distance(0, 0, dx, dz);
    // On frost it keeps going the way it was going for a while
    if this.land == "snow" {
        if far > 1.0 { dx /= far; dz /= far; }
        let part = min(seconds * 2.6, 1.0);
        this.slide = [this.slide[0] + (dx * 1.35 - this.slide[0]) * part, this.slide[1] + (dz * 1.35 - this.slide[1]) * part];
        dx = this.slide[0]; dz = this.slide[1]; far = distance(0, 0, dx, dz);
    }
    if far > 0.15 {
        if far > 1.0 && this.land != "snow" { dx /= far; dz /= far; }
        this.way = atan(dx, dz).to_degrees();
        let by = this.pace() * seconds;
        // Around the barn, and inside the fence
        let x = limit(this.x + dx * by, -7.2, 7.2);
        let z = limit(this.z + dz * by, -7.6, 8.0);
        if !in_barn(x, z) { this.x = x; this.z = z; } else if !in_barn(x, this.z) { this.x = x; } else if !in_barn(this.x, z) { this.z = z; }
        this.spent = 0.0;
    }
    this.surprises(seconds);
    this.land_step(seconds);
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
            if this.golden == [i, k] {
                // Worth more the more there is to buy
                let pay = 30 + this.farm * 20 + this.chicks() * 10;
                this.golden = (); this.next_gold = this.time + if this.land == "moon" { 5.0 + random() * 4.0 } else { 26.0 + random() * 20.0 };
                this.coins += pay; sound("golden"); this.say("Golden! +" + pay, "gold");
                if at != () { burst(at.x, at.y, "gold", 40); }
            }
        }
    }
}

fn say(words, color) { this.look(); rise_at(words, this.x, 1.5, this.z, 0.065, color); }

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
    this.phase = "won"; this.wait = 1.0; this.stick_up(); this.coins += 200 * this.farm; this.offers();
    sound("win");
    fireworks(crops(), 0.45);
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
fn status() { "Farm " + this.farm + ". " + counted(this.coins, "coin") + ", " + this.carried() + " of " + this.room() + " in the basket" }

/* ---- Drawing ---- */

fn look() { let x = limit(this.x, -4.6, 4.6) * 0.8; camera(x, 8.6, this.z + 7.6, x, 0.0, this.z - 0.6, 46); }

fn draw() {
    this.look();
    let grass = this.hue("grass"); let soil = this.hue("soil");
    sky(this.hue("sky"), this.hue("low"));
    haze(this.hue("low"), 20.0, 40.0);
    if this.land == "moon" { sunlight(-0.5, 0.9, 0.35, 0.68); } else if (this.wet ?? 0.0) > 0.0 { sunlight(-0.4, 0.8, 0.4, 0.75); }
    solid_block(#{ x: 0, y: -0.5, z: 0, w: 90, h: 1, d: 90, color: grass, look: "grass" });
    this.around();
    this.barn();
    for f in this.fields {
        if abs(f.z - this.z) > 13.0 { continue; }
        solid_block(#{ x: f.x, y: 0.0, z: f.z, w: 5.9, h: 0.12, d: 5.1, round: 0.05, color: if f.open { soil } else { mix(soil, grass, 0.6) }, look: if f.open { "plain" } else { "grass" } });
        if f.open {
            for r in 0..down() { solid_block(#{ x: f.x, y: 0.06, z: f.z + (r - 2.5) * gap(), w: 5.6, h: 0.1, d: 0.42, round: 0.05, color: this.hue("soil2") }); }
            for k in 0..across() * down() { let p = plant_at(f, k); this.plant(f.crop, p[0], p[1], f.ripe[k] - this.time, k); }
        } else {
            for k in 0..5 { solid_ball(#{ x: f.x - 2.0 + k, y: 0.05, z: f.z + sin(k * 2.7) * 1.6, w: 0.8, h: 0.5, color: this.hue("leaves2"), look: "grass" }); }
            let s = sign_at(f);
            solid_can(#{ x: s[0], y: 0.03, z: s[1], w: 2.0, h: 0.08, color: mix("gold", this.hue("grass"), 0.35) });
            solid_can(#{ x: s[0], y: 0.45, z: s[1], w: 0.13, h: 0.9, color: "trunk", look: "wood" });
            solid_block(#{ x: s[0], y: 1.15, z: s[1], w: 1.25, h: 0.75, d: 0.12, round: 0.05, color: "fence", look: "wood" });
        }
    }
    this.draw_surprises();
    let busy = this.swing > 0.0;
    solid_goo(#{ name: "hero", x: this.x, y: 0, z: this.z, w: 0.95, h: 0.95, color: "hero", turn: this.way, mood: if this.phase == "won" { "joy" } else if this.carried() >= this.room() { "worried" } else { "happy" }, wears: ["sprout"] });
    if busy {
        // The scythe's sweep
        for k in 0..9 { let a = this.time * 14.0 + k * 0.22; solid_ball(#{ x: this.x + sin(a) * this.reach() * 0.85, y: 0.35, z: this.z + cos(a) * this.reach() * 0.85, size: 0.08 + k * 0.016, color: "light", look: "glow" }); }
    }
    this.basket_on();
    this.over();
}

fn draw_surprises() {
    if this.golden != () {
        let p = plant_at(this.fields[this.golden[0]], this.golden[1]);
        let up = 1.35 + 0.12 * wave(1.6, 0.0);
        solid_star(#{ x: p[0], y: up, z: p[1], size: 0.62, d: 0.16, turn: (this.time * 70.0) % 360.0, color: "gold", look: "glow" });
        solid_can(#{ x: p[0], y: 0.13, z: p[1], w: 1.0 + 0.1 * wave(1.6, 1.0), h: 0.04, color: "gold", look: "glow" });
    }
    let y = yard();
    let a = this.asks ?? if (this.glad ?? 0.0) > 0.0 { this.asks_last } else { () };
    if a != () {
        let who = content("visitors")[a.who];
        let glad = this.asks == ();
        // They walk in from the gate
        let come = 1.0 - grow("ask" + a.who + this.helped);
        solid_goo(#{ name: "visitor" + a.who, x: y[0] + come * 4.0, y: if glad { abs(sin(this.time * 9.0)) * 0.3 } else { 0.0 }, z: y[1], w: 0.95, h: 0.95, turn: atan(this.x - y[0], this.z - y[1]).to_degrees(), color: who.color, mood: if glad { "joy" } else { "happy" }, wears: who.wears });
        solid_can(#{ x: y[0], y: 0.03, z: y[1], w: 1.7, h: 0.06, color: mix("petal", this.hue("grass"), 0.4) });
    }
    for b in this.bunnies ?? [] {
        let sits = b.t < 0.9;
        solid_goo(#{ name: "bunny" + b.id, x: b.x, y: if sits { 0.0 } else { abs(sin(b.t * 9.0)) * 0.42 }, z: b.z, w: 0.6, h: 0.62, turn: if sits { 0 } else { b.way * 90 }, color: "light", mood: if sits { "surprised" } else { "joy" }, wears: ["bunny_ears", "puff_tail"] });
        solid_ball(#{ x: b.x + b.way * 0.1, y: 0.75 + if sits { 0.0 } else { abs(sin(b.t * 9.0)) * 0.42 }, z: b.z, size: 0.3, color: crops()[b.crop] });
    }
    // Chicks in a row behind, each a little slower to turn
    let far = this.way * 0.0174533;
    for i in 0..this.chicks() {
        let by = 1.05 + i * 0.55;
        let x = glide("chick x" + i, this.x - sin(far) * by); let z = glide("chick z" + i, this.z - cos(far) * by);
        solid_goo(#{ name: "chick" + i, x: x, y: abs(sin(this.time * 7.0 + i)) * 0.07, z: z, w: 0.42, h: 0.42, turn: this.way, color: if i % 2 == 0 { "gold" } else { "wheat" }, mood: "happy" });
        solid_can(#{ x: x + sin(far) * 0.23, y: 0.2, z: z + cos(far) * 0.23, w: 0.1, h: 0.12, top: 0.1, turn: this.way, tilt: 90, color: "pumpkin" });
    }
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
    solid_can(#{ x: x, y: 0.42, z: z, w: 0.52, h: 0.42, top: 1.25, color: "basket", look: "wood", seed: 1 });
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
    solid_can(#{ x: 0, y: 0.03, z: 1.5, w: 2.2, h: 0.08, color: mix("gold", this.hue("grass"), 0.25) });
    solid_can(#{ x: 0, y: 0.05, z: 1.5, w: 1.8, h: 0.08, color: mix(this.hue("grass"), "light", 0.2), look: "grass" });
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
        solid_tree(#{ x: x, y: 0, z: z, w: 2.4, h: 3.1 + (i % 3) * 0.3, color: this.hue(if i % 2 == 0 { "leaves" } else { "leaves2" }), trunk: "trunk", seed: i });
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
    if (this.wet ?? 0.0) > 0.0 {
        for i in 0..26 { let x = (i * 0.137 + this.time * 0.12) % 1.0; let y = 0.2 + (i * 0.271 + this.time * (1.5 + i % 3 * 0.2)) % 1.1; line(x, y, x - 0.012, y + 0.07, 0.005, "#d8ecff90"); }
    }
    // What this kind of farm is like, at its beginning
    if this.phase == "play" && this.farm > 1 && this.time < 5.0 {
        let l = this.land(); let up = grow("land" + this.farm);
        rect(0.07, 0.23, 0.86, 0.15, 0.05, "panel");
        sign(l.sign, 0.1, 0.262, 0.085, 0.085, "button");
        text_left(l.name, 0.215, 0.275, 0.05 * limit(up, 0.5, 1.1), "ink");
        text_left(l.says, 0.215, 0.33, fits(l.says, 0.69, 0.038), "soft");
    }
    coin_badge("" + this.coins, 0.03, 0.03, 0.27);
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
        if this.asks != () {
            // What the visitor would like, over their head, or at the edge when they're out of sight
            let y = yard();
            let at = on_screen(y[0], 1.5, y[1]);
            let x = if at == () { 0.86 } else { limit(at.x, 0.14, 0.86) }; let up = if at == () { 1.18 } else { limit(at.y, 0.3, 1.18) };
            let have = this.held[this.asks.crop] >= this.asks.n;
            rect(x - 0.12, up - 0.055, 0.24, 0.1, 0.045, if have { "good" } else { "panel" });
            this.crop_icon(this.asks.crop, x - 0.055, up - 0.005, 0.056);
            text("" + this.asks.n, x + 0.045, up - 0.003, 0.055, if have { "light" } else { "ink" });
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
            this.draw_stick();
        } else if this.time < 6.0 && this.farm == 1 { hint("Slide to walk into the wheat", 1.222); }
    } else if this.wait <= 0.0 {
        draw_card(#{ title: "The order is ready!", good: true, goo: "hero", wears: ["sprout"], says: "+" + 200 * this.farm + " coins." + if (this.offer ?? []).len() > 1 { " Where to next?" } else { "" } }, this.buttons());
    }
}

/* ---- A demo ---- */
// The end of a farm's order is cut, carried, and sold. A visitor's wish and a new field come first

fn watch_start() {
    this.farm = 3 + random(5); this.cut = 3 + random(3); this.basket = 1 + random(2); this.feet = 3; this.helped = random(9); this.land = pick(content("order")); this.build();
    for i in 1..3 { this.fields[i].open = true; }
    for c in 0..4 { this.sold[c] = this.order[c] - 30 - random(20); }
    this.fields[3].paid = this.fields[3].cost - 300; this.coins = 500; this.next_ask = 3.0; this.next_gold = 9.0; this.acts = 0;
}
fn next_press() {
    if this.phase == "won" { this.acts += 1; return if this.acts > 1 { "next" } else { ["wait", 3.5] }; }
    let whole = true; for f in this.fields { if !f.open { whole = false; } }
    if whole { for id in upgrades() { if this[id] < 8 && this.coins >= this.price(id) { return ["spot", id]; } } }
    if this.stick == () { return #{ act: ["keep", 0.5, 1.12], aim: 0.0, rest: 0.0 }; }
    let to = this.watch_way(); let dx = to[0] - this.x; let dz = to[1] - this.z;
    // (On frost it steers from where it's sliding to, or it would go around and around a place)
    if this.land == "snow" { dx -= this.slide[0] * this.pace() * 0.36; dz -= this.slide[1] * this.pace() * 0.36; }
    let far = distance(0, 0, dx, dz);
    // (Slower on arriving, so nobody runs past, and still beside a sign, which only takes coins from who stands there)
    let near = false; for f in this.fields { if !f.open { let s = sign_at(f); if s[0] == to[0] && s[1] == to[1] { near = distance(to[0], to[1], this.x, this.z) < 0.8; } } }
    if near || far < 0.2 { dx = 0.0; dz = 0.0; } else { let most = max(far, 1.0); dx /= most; dz /= most; }
    #{ act: ["keep", this.stick[0] + dx * 0.1, this.stick[1] + dz * 0.1], aim: 0.0, rest: 0.12 }
}
// Where to walk: to whoever asks, to the barn with a full basket, to a field that can be bought, or to the nearest that's ripe
fn watch_way() {
    let to = ();
    if this.asks != () && this.held[this.asks.crop] >= this.asks.n { to = yard(); }
    else if this.carried() >= this.room() * 9 / 10 { to = [0.0, 1.5]; }
    else { for f in this.fields { if !f.open && this.coins >= f.cost - f.paid { to = sign_at(f); } } }
    if to == () {
        let least = 99.0;
        for f in this.fields {
            if !f.open { continue; }
            // (What the order lacks is worth a longer walk)
            let more = if this.asks != () && this.asks.crop == f.crop { -9.0 } else if this.sold[f.crop] + this.held[f.crop] >= this.order[f.crop] { 9.0 } else { 0.0 };
            for k in 0..across() * down() { if f.ripe[k] <= this.time { let p = plant_at(f, k); let d = distance(p[0], p[1], this.x, this.z) + more; if p == this.demo_at { d -= 2.5; } if d < least { least = d; to = p; } } }
        }
        // (It stays with the one it chose, or on frost it would slide to and fro between two)
        this.demo_at = to;
        if to == () { to = [0.0, 1.5]; }
    }
    if is_clear(this.x, this.z, to[0], to[1]) { return to; }
    // Around the barn, by whichever of its corners is the shortest way
    let best = to; let least = 99.0;
    for c in [[-3.2, 1.1], [2.3, 1.1], [-3.2, -2.4], [2.3, -2.4]] {
        let far = distance(c[0], c[1], this.x, this.z);
        if far < if this.land == "snow" { 0.8 } else { 0.35 } || !is_clear(this.x, this.z, c[0], c[1]) { continue; }
        let all = far + distance(c[0], c[1], to[0], to[1]) + if is_clear(c[0], c[1], to[0], to[1]) { 0.0 } else { 5.0 };
        if all < least { least = all; best = c; }
    }
    best
}
fn is_clear(x, z, to_x, to_z) { for i in 1..20 { let k = i / 20.0; if in_barn(x + (to_x - x) * k, z + (to_z - z) * k) { return false; } } true }
