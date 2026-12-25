// Goo Realms. Each realm is rows of text, one letter for each square:
// # a tree or wall, ~ water, r a pillar, o a bush, C a chest, K the key, D the door, P the way on, S where you start,
// G a goo that chases, s one that spits, M the realm's guard, B the King, F a caged friend, L a lever, T a lantern (t once
// it's lit), X a gate that opens when all are. The lever swaps w (water at first) and v (dry at first), which are ~ and _ on the map.
// Places are in squares, with x across and z down the map. `talk` is what's being said, from the game's `tale`.

fn start(puzzle) {
    let game = #{
        area: 0, map: [], x: 0.0, z: 0.0, way: [0.0, -1.0], going: (), hearts: setting("hearts"), most: setting("hearts"), level: 1, points: 0, blade: 1, potions: 1, magic: 3.0,
        has_key: false, swing: 0.0, safe: 0.0, guard: 0.0, calm: 0.0, block: false, foes: [], balls: [], rings: [], drops: [], gifts: [], next_id: 1, stick: (), pull: [0.0, 0.0], time: 0.0,
        n_potion: "", n_magic: "", note: "", note_time: 0.0, down: false, won: false, stars: [0, 0, 0, 0], moons: [0, 0, 0, 0], loot: [0, 0, 0, 0], reached: 0, night: false
    };
    game.begin_tale();
    game
}

fn begin_tale() {
    this.talk = []; this.told = []; this.said = 0; this.quiet = 0.0; this.color = 0.0; this.ending = false; this.pools = []; this.beds = []; this.freed = false; this.met = false; this.half = false; this.lever = 0.0; this.king = [7.5, 4.5];
    this.enter_area();
    this.tell("start" + this.area);
}

/* ---- The tale ---- */

fn say_lines(lines) { this.talk = lines; this.said = 0; line_begins(); this.stick_up(); this.note_time = 0.0; }

// (A moment has to pass first, so that somebody busy fighting doesn't tap a line away)

fn hush() {
    this.talk = [];
    if this.ending { this.won = true; this.keep_stars(); sound("find"); for i in 0..5 { burst(0.15 + i * 0.175, 0.5, ["sprig", "pebble", "hero", "glim", "king"][i], 24); } }
    this.feel();
}

fn shows(id) { !this.talking() && !this.busy() }

fn spots() {
    if this.color == () { this.begin_tale(); }
    this.catch_up();
    if this.talking() { return [#{ id: "skip", x: 0.75, y: 1.45, w: 0.21, h: 0.09, label: "Skip this part of the story" }]; }
    if this.atlas == true { let all = map_spots(this.map()); if this.all_done() { all.push(this.night_button()); } return all; }
    if this.busy() { return card_spots(this.card_buttons()); }
    [this.map_button()]
}
fn on_spot(id) {
    if this.talking() { this.hush(); sound("page"); return true; }
    sound("page");
    if this.atlas == true {
        if id == "close" { this.atlas = false; if this.night != this.was_night { this.night = this.was_night; } return "keep"; }
        if id == "night" { this.night = !this.night; return "keep"; }
        let n = map_choice(this.map(), id);
        if n < 1 { return false; }
        this.area = n - 1;
        this.hearts = this.most; this.magic = 3.0;
        this.enter_area();
        if !this.night { this.tell("start" + this.area); }
        return "fresh";
    }
    switch id {
        "map" => { this.atlas = true; this.was_night = this.night; this.stick_up(); return "keep"; }
        "up" => this.get_up(),
        "on" => { this.area += 1; this.enter_area(); this.tell("start" + this.area); return "fresh"; }
        _ => return false
    }
    true
}

fn boss(f) { f.kind == "B" || f.kind == "M" }

fn area() { content("areas")[this.area] }

// A game kept from before the map of the realms: every realm on the way so far is on it, with a star, and nothing found is found twice
fn catch_up() {
    if this.stars != () { return; }
    this.stars = [0, 0, 0, 0]; this.moons = [0, 0, 0, 0]; this.loot = [0, 0, 0, 0]; this.night = false; this.falls = 0;
    this.reached = this.area;
    for i in 0..this.area { this.stars[i] = 1; this.loot[i] = content("areas")[i].gifts.len(); }
    this.loot[this.area] = max(this.area().gifts.len() - (this.gifts ?? []).len(), 0);
    if this.won { this.stars[3] = 1; }
}

fn enter_area() {
    this.catch_up();
    this.reached = max(this.reached, this.area);
    this.falls = 0; this.rest = (); this.card = false; this.atlas = false; this.down = false; this.won = false; this.ending = false; this.combo = 0; this.whirl = false; this.hit_at = -9.0; this.raised = 9.0;
    this.calm = 2.0;
    let a = this.area();
    this.map = [];
    this.foes = [];
    this.balls = [];
    this.rings = [];
    this.drops = [];
    this.has_key = false;
    this.gifts = a.gifts;
    this.color = 0.0; this.freed = false; this.met = false; this.half = false; this.pools = []; this.beds = [];
    let z = 0;
    for row in a.rows {
        let line = row.split("");
        for x in 0..row.len() {
            let c = row.sub_string(x, 1);
            line[x] = c;
            switch c {
                "S" => { this.x = x + 0.5; this.z = z + 0.5; }
                "w" => { this.pools.push([z, x]); line[x] = "~"; }
                "v" => { this.beds.push([z, x]); line[x] = "_"; }
                "G" | "s" | "B" | "M" => {
                    let hp = switch c { "G" => 3 + this.area * 2, "s" => 2 + this.area * 2, "M" => [34, 60, 36][this.area], _ => 120 };
                    // (By night they're as strong as somebody who has been through it all needs)
                    if this.night { hp = (hp * (1.5 + this.level * 0.1)).to_int(); }
                    this.foes.push(#{ id: this.next_id, kind: c, x: x + 0.5, z: z + 0.5, hp: hp, most: hp, think: 1.0 + random(), hurt: 0.0, dx: 0.0, dz: 0.0, hop: 0.0, plan: 0, seen: false, size: 3 });
                    this.next_id += 1;
                    line[x] = ".";
                    // Another of the other kind comes along by night
                    if this.night && (c == "G" || c == "s") { let kind = if c == "G" { "s" } else { "G" }; let side = if x > 1 && !stops(row.sub_string(x - 1, 1)) { -1.0 } else { 0.3 }; this.foes.push(#{ id: this.next_id, kind: kind, x: x + 0.5 + side, z: z + 0.5, hp: hp, most: hp, think: 1.5 + random(), hurt: 0.0, dx: 0.0, dz: 0.0, hop: 0.0, plan: 0, seen: false, size: 3 }); this.next_id += 1; }
                }
                _ => {}
            }
        }
        while line.len() > row.len() { line.pop(); }
        this.map.push(line);
        z += 1;
    }
    this.way = [0.0, -1.0];
    this.stick_up();
    this.say(if this.night { a.name + ", by night" } else { a.name });
}

fn say(words) { this.note = words; this.note_time = 2.6; }

fn at(x, z) {
    let c = (x * 1.0).floor().to_int();
    let r = (z * 1.0).floor().to_int();
    if r < 0 || c < 0 || r >= this.map.len() || c >= this.map[r].len() { "#" } else { this.map[r][c] }
}

fn stops(c) { c == "#" || c == "~" || c == "r" || c == "o" || c == "C" || c == "D" || c == "L" || c == "T" || c == "t" || c == "X" || c == "F" }

fn is_open(x, z, half) {
    !stops(this.at(x - half, z - half)) && !stops(this.at(x + half, z - half)) && !stops(this.at(x - half, z + half)) && !stops(this.at(x + half, z + half))
}

/* ---- Controls ---- */

fn on_press(x, y) {
    if this.talking() { this.go_on(); return true; }
    if this.busy() { return true; }
    this.stick_down(x, y);
    true
}
fn on_move(x, y) {
    this.stick_move(x, y);
    true
}
fn on_release(x, y) { this.stick_up(); true }

fn on_button(id) {
    if this.talking() { this.go_on(); return true; }
    if this.busy() { return true; }
    switch id { "sword" => this.swing_it(), "magic" => this.shoot_magic(), "potion" => this.drink(), _ => {} }
    true
}

fn on_key(key) {
    if this.talking() { if key == " " || key == "Enter" { this.go_on(); return true; } if key == "r" || key == "Escape" { this.hush(); return true; } return false; }
    if this.atlas == true { if key == "Escape" { this.on_spot("close"); return true; } return false; }
    if this.busy() { if key == " " || key == "Enter" { this.on_spot(this.card_buttons()[0][0]); return true; } return false; }
    if key == "m" { this.on_spot("map"); return true; }
    switch key {
        " " => this.swing_it(),
        "e" => this.shoot_magic(),
        "r" => this.drink(),
        _ => return ["ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight", "w", "a", "s", "d", "f"].contains(key)
    }
    true
}

// Whether a card or the map is there, over the realm
fn busy() { this.down || this.won || this.card == true || this.atlas == true }

// Back on your feet at the last quiet place, with everything found, opened, and beaten as it was
fn get_up() {
    this.falls = (this.falls ?? 0) + 1;
    this.hearts = this.most;
    this.potions = max(this.potions, 1);
    this.magic = 3.0;
    this.safe = 2.0;
    this.calm = 1.0;
    this.down = false;
    this.balls = []; this.rings = [];
    for i in 0..this.foes.len() { this.foes[i].seen = false; }
    let to = this.rest;
    if to == () || !this.is_open(to[0], to[1], 0.3) { let z = 0; for row in this.area().rows { let x = row.index_of("S"); if x >= 0 { to = [x + 0.5, z + 0.5]; } z += 1; } }
    this.x = to[0]; this.z = to[1];
    this.stick_up();
}

/* ---- The end of a realm, and the map of them all ---- */

fn shut_chests() { let n = 0; for line in this.map { for c in line { if c == "C" { n += 1; } } } n }
fn earned() { 1 + (if this.shut_chests() == 0 { 1 } else { 0 }) + (if (this.falls ?? 0) == 0 { 1 } else { 0 }) }
fn keep_stars() {
    if demo() { return; }
    if this.night { this.moons[this.area] = max(this.moons[this.area], this.earned()); } else { this.stars[this.area] = max(this.stars[this.area], this.earned()); }
}
// What a third star would take
fn missing() {
    let shut = this.shut_chests();
    if shut > 0 { return "" + shut + (if shut == 1 { " chest is" } else { " chests are" }) + " still shut"; }
    if this.falls > 0 { "Every chest! Next time, stay standing" } else { "Every chest, and never down" }
}
// Every realm has been seen, and the King is beaten
fn all_done() { this.stars[3] > 0 }
fn card_buttons() {
    if this.down { return [["up", "Get up"]]; }
    if this.won || this.area == 3 { return [["map", "Map", "Map of the realms"]]; }
    [["on", "Go on", "On to the next realm"], ["map", "Map", "Map of the realms"]]
}
fn map() {
    let names = []; for a in content("areas") { names.push(a.name); }
    #{ title: if this.night { "The Realms by Night" } else { "The Goo Realms" }, each: "Realm", places: [[0.25, 1.2], [0.7, 0.98], [0.3, 0.72], [0.68, 0.46]], names: names, stars: if this.night { this.moons } else { this.stars }, reached: this.reached + 1, now: this.area + 1, size: 0.16, back_says: "Back to " + this.area().name }
}
fn map_button() { #{ id: "map", x: 0.69, y: 0.03, w: 0.13, h: 0.13, label: "Map of the realms" } }
fn night_button() { #{ id: "night", x: 0.52, y: view_height() - 0.16, w: 0.44, h: 0.12, label: if this.night { "The realms by day" } else { "The realms by night, with stronger goos" } } }

fn drink() {
    if this.potions < 1 || this.hearts >= this.most { return; }
    this.potions -= 1;
    this.hearts = min(this.hearts + 3, this.most);
    sound("find");
    rise("+3", 0.5, 0.7, 0.08, "heart");
}

fn shoot_magic() {
    if this.magic < 1.0 { return; }
    this.magic -= 1.0;
    this.balls.push(#{ mine: true, x: this.x + this.way[0] * 0.5, z: this.z + this.way[1] * 0.5, dx: this.way[0] * 9.0, dz: this.way[1] * 9.0, left: 1.0, hit: [] });
    sound("magic");
}

fn power() { this.blade + (this.level - 1) / 2 }

fn swing_it() {
    if this.swing > 0.08 || this.block { return; }
    this.swing = 0.3;
    // Every third swing, one soon after the other, goes all the way round and hits harder
    this.combo = if this.time - (this.hit_at ?? -9.0) < 0.8 { (this.combo ?? 0) + 1 } else { 1 };
    this.hit_at = this.time;
    let whirl = this.combo == 3;
    this.whirl = whirl;
    if whirl { this.combo = 0; }
    sound(if whirl { "whirl" } else { "swing" });
    if this.going != () { this.way = this.going; }
    // It turns toward a foe that's very close, since aiming with a thumb is hard.
    let best = 1.75;
    for f in this.foes {
        let far = distance(this.x, this.z, f.x, f.z);
        if far < best && far > 0.01 { best = far; this.way = [(f.x - this.x) / far, (f.z - this.z) / far]; }
    }
    let i = 0;
    while i < this.foes.len() {
        let f = this.foes[i];
        let far = distance(this.x, this.z, f.x, f.z);
        let wide = this.girth(f);
        let ahead = (f.x - this.x) * this.way[0] + (f.z - this.z) * this.way[1];
        if whirl && far < 1.8 + wide { let long = max(far, 0.01); if this.hurt_foe(i, this.power() + 1 + this.power() / 2, (f.x - this.x) / long * 1.6, (f.z - this.z) / long * 1.6) { continue; } }
        else if !whirl && far < 1.5 + wide && ahead > far * 0.3 - 0.1 { if this.hurt_foe(i, this.power(), this.way[0], this.way[1]) { continue; } }
        i += 1;
    }
    for side in [-0.5, 0.0, 0.5] {
        let bx = this.x + this.way[0] * 0.95 - this.way[1] * side;
        let bz = this.z + this.way[1] * 0.95 + this.way[0] * side;
        if this.at(bx, bz) == "L" { this.pull_lever(bx, bz); }
        if this.at(bx, bz) == "o" {
            this.map[bz.floor().to_int()][bx.floor().to_int()] = ".";
            sound("pop");
            this.splash(bx, bz, "bush", 8);
            if random(3) == 0 { this.drops.push([bx.floor() + 0.5, bz.floor() + 0.5]); }
        }
    }
}

// How much farther out than a small goo a foe can be hit
fn girth(f) { if f.kind == "B" { 1.1 } else if f.kind == "M" { if this.area == 2 { f.size * 0.26 } else { 0.8 } } else { 0.0 } }

// Every pool the lever drains fills the dry ones, and the other way round
fn pull_lever(x, z) {
    if this.lever > 0.0 { return; }
    this.lever = 0.5;
    sound("boom"); shake(0.25);
    this.splash(x, z, "gold", 10);
    let first = this.pools[0];
    let wet = this.map[first[0]][first[1]] == "~";
    for p in this.pools { this.map[p[0]][p[1]] = if wet { "_" } else { "~" }; }
    for p in this.beds { this.map[p[0]][p[1]] = if wet { "~" } else { "_" }; }
    this.say(if wet { "The pool is empty" } else { "The water is back" });
}

fn light(x, z) {
    this.map[z.floor().to_int()][x.floor().to_int()] = "t";
    sound("find");
    this.splash(x, z, "magic", 24);
    let left = 0;
    for line in this.map { for c in line { if c == "T" { left += 1; } } }
    if left > 0 { this.say(if left == 1 { "One more lantern" } else { left + " more lanterns" }); return; }
    for z in 0..this.map.len() { for x in 0..this.map[z].len() { if this.map[z][x] == "X" { this.map[z][x] = "."; } } }
    this.say("A gate opens somewhere"); sound("boom"); shake(0.3);
}

fn splash(x, z, color, count) {
    this.look();
    let p = on_screen(x, 0.4, z);
    if p != () { burst(p.x, p.y, color, count); }
}

// Hits a foe. True when it's gone.
fn hurt_foe(i, much, dx, dz) {
    let f = this.foes[i];
    // Thorn shrugs most of it off until he's dizzy, and nothing reaches Old Spout under water
    if f.kind == "M" && this.area == 1 && f.hop > 0.0 { return false; }
    if f.kind == "M" && this.area == 0 && f.plan != 2 { much = 1; }
    f.hp -= much;
    f.hurt = 0.25;
    f.seen = true;
    if !boss(f) { f.dx = dx * 6.0; f.dz = dz * 6.0; }
    this.foes[i] = f;
    sound("hit");
    if f.kind == "B" && !this.half && f.hp * 2 < f.most && f.hp > 0 { this.half = true; this.tell("half"); }
    if f.hp > 0 { return false; }
    this.foes.remove(i);
    let color = switch f.kind { "G" => "gloom", "s" => "spitter", "M" => ["thorn", "spout", "bog"][min(this.area, 2)], _ => "king" };
    this.splash(f.x, f.z, color, if boss(f) { 50 } else { 14 });
    sound("pop");
    if f.kind == "B" {
        this.king = [limit(f.x, 3.5, 11.5), limit(f.z, 3.0, 7.5)];
        this.foes = []; this.balls = []; this.rings = []; this.ending = true;
        sound("find"); this.tell("end");
        // (Told before, there's nothing to wait for)
        if !this.talking() { this.hush(); }
        return true;
    }
    if f.kind == "M" {
        if this.area == 2 && f.size > 1 {
            for side in [-0.7, 0.7] {
                let hp = if f.size == 3 { 14 } else { 6 };
                let x = if this.is_open(f.x + side, f.z, 0.4) { f.x + side } else { f.x };
                this.foes.push(#{ id: this.next_id, kind: "M", x: x, z: f.z, hp: hp, most: hp, think: 0.6 + random() * 0.5, hurt: 0.0, dx: 0.0, dz: 0.0, hop: 0.0, plan: 0, seen: true, size: f.size - 1 });
                this.next_id += 1;
            }
            return true;
        }
        for o in this.foes { if boss(o) { return true; } }
        this.balls = []; this.rings = [];
        this.say("The cage can be opened!"); sound("find");
        this.drops.push([f.x, f.z]);
        return true;
    }
    if random(4) == 0 { this.drops.push([f.x, f.z]); }
    this.points += 1;
    if this.points >= 3 + this.level * 2 {
        this.points = 0;
        this.level += 1;
        this.hearts = this.most;
        sound("find");
        rise("Level " + this.level + "!", 0.5, 0.6, 0.12, "gold");
    }
    true
}

// Something hits you, from a place
fn hurt_me(much, x, z, can_block) {
    this.sent = false;
    if this.safe > 0.0 || this.won { return; }
    if this.block && can_block {
        // Raised just before, it sends a ball back, knocks a goo away, and fills a star
        if this.guard <= 0.0 && (this.raised ?? 9.0) < 0.35 {
            this.sent = true; this.raised = 9.0;
            this.guard = 0.35;
            this.magic = min(this.magic + 1.0, 3.0);
            sound("perfect");
            this.splash(this.x, this.z, "gold", 18);
            rise("Perfect!", 0.5, 0.62, 0.085, "gold");
            return;
        }
        // (Said plainly, and with no blinking, which is for being hurt)
        if this.guard <= 0.0 {
            this.guard = 0.35;
            sound("block");
            let far = max(distance(x, z, this.x, this.z), 0.01);
            this.splash(this.x + (x - this.x) / far * 0.7, this.z + (z - this.z) / far * 0.7, "light", 10);
            rise("Blocked!", 0.5, 0.62, 0.07, "light");
        }
        return;
    }
    this.hearts -= much;
    this.safe = 1.3;
    shake(0.4);
    sound("ouch");
    let far = max(distance(x, z, this.x, this.z), 0.01);
    for i in 0..4 {
        let nx = this.x + (this.x - x) / far * 0.15;
        let nz = this.z + (this.z - z) / far * 0.15;
        if this.is_open(nx, nz, 0.3) { this.x = nx; this.z = nz; }
    }
    if this.hearts <= 0 { this.hearts = 0; this.down = true; this.stick_up(); sound("lose"); }
    else if this.hearts == 1 { this.say("Careful, one heart left!"); }
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    if this.color == () { this.begin_tale(); }
    this.catch_up();
    if this.busy() { return false; }
    seconds = min(seconds, 0.05);
    this.time += seconds;
    if this.freed || this.ending { this.color = min(this.color + seconds * 0.45, 1.0); }
    if this.talk_frame(seconds) { this.feel(); return true; }
    this.lever = max(this.lever - seconds, 0.0);
    this.swing = max(this.swing - seconds, 0.0);
    this.safe = max(this.safe - seconds, 0.0);
    this.guard = max(this.guard - seconds, 0.0);
    this.note_time = max(this.note_time - seconds, 0.0);
    this.magic = min(this.magic + seconds / 5.0, 3.0);
    let was = this.block;
    this.block = pressing("shield") || held("f") || demo() && this.guarding == true;
    this.raised = if this.block && !was { 0.0 } else { (this.raised ?? 9.0) + seconds };

    let push = this.steer();
    let dx = push[0];
    let dz = push[1];
    let much = distance(0, 0, dx, dz);
    this.going = if much > 0.05 { [dx / much, dz / much] } else { () };
    if much > 0.05 {
        if this.swing <= 0.0 { this.way = [dx / much, dz / much]; }
        let pace = setting("pace") * min(much, 1.0) / much * (if this.block { 0.45 } else { 1.0 }) * seconds;
        if this.is_open(this.x + dx * pace, this.z, 0.3) { this.x += dx * pace; }
        if this.is_open(this.x, this.z + dz * pace, 0.3) { this.z += dz * pace; }
    }
    // Nothing notices you in a new realm until you've been on your way for a moment.
    if much > 0.05 { this.calm = max(this.calm - seconds, 0.0); }
    this.touch_things();
    if !this.talking() && !this.busy() {
        this.find_rest(seconds);
        this.move_foes(seconds);
        if !this.talking() { this.move_balls(seconds); }
    }
    this.feel();
    true
}

// What the song follows: it's calm while nobody is after you, stirs with each goo that is, and has all its drums for a guard
fn feel() {
    let after = 0; let guard = false;
    if !this.busy() && !this.ending {
        for f in this.foes { if f.seen { if boss(f) { guard = true; } else if distance(f.x, f.z, this.x, this.z) < 7.0 { after += 1; } } }
    }
    music("intensity", if guard { 1.0 } else if after > 0 { min(0.4 + after * 0.15, 0.85) } else { 0.0 });
    music("boss", if guard { 1.0 } else { 0.0 });
}

// The last place where nobody was after you, to get up at
fn find_rest(seconds) {
    this.resting = (this.resting ?? 0.0) + seconds;
    if this.resting < 0.5 || this.calm > 0.0 { return; }
    this.resting = 0.0;
    for f in this.foes { if f.seen || distance(f.x, f.z, this.x, this.z) < 4.5 { return; } }
    this.rest = [this.x, this.z];
}

fn touch_things() {
    let c = this.at(this.x, this.z);
    let row = (this.z * 1.0).floor().to_int();
    let col = (this.x * 1.0).floor().to_int();
    if c == "K" { this.map[row][col] = "."; this.has_key = true; this.say(if demo() { "Blue found the key!" } else { "You found the key!" }); sound("find"); }
    if c == "P" {
        if this.freed { this.keep_stars(); this.reached = max(this.reached, this.area + 1); this.card = true; this.stick_up(); sound("find"); return; }
        if this.note_time <= 0.0 { this.say("Not without our friend!"); }
    }
    // Chests and the door open when you're beside them.
    for at in [[0.0, -0.75], [0.0, 0.75], [-0.75, 0.0], [0.75, 0.0]] {
        let x = this.x + at[0];
        let z = this.z + at[1];
        let c = this.at(x, z);
        if c == "D" {
            if this.has_key { this.has_key = false; this.map[z.floor().to_int()][x.floor().to_int()] = "."; this.say("The door opens"); sound("find"); }
            else if this.note_time <= 0.0 { this.say("It's locked. Find the key"); }
        }
        if (c == "X" || c == "T") && this.note_time <= 0.0 { this.say(if c == "X" { "Light every lantern" } else { "Magic could light it" }); }
        if c == "L" && this.note_time <= 0.0 { this.say("Hit the lever"); }
        if c == "F" {
            let guarded = false;
            for f in this.foes { if boss(f) { guarded = true; } }
            if guarded { if this.note_time <= 0.0 { this.say("It's locked"); } continue; }
            this.map[z.floor().to_int()][x.floor().to_int()] = "f";
            this.freed = true;
            this.splash(x, z, "gold", 40);
            sound("find");
            this.thank(this.area().thanks);
            this.tell("free" + this.area);
            return;
        }
        if c == "C" {
            this.map[z.floor().to_int()][x.floor().to_int()] = "c";
            // (What was found here before isn't found again: there's a potion in its place)
            let n = this.area().gifts.len() - this.gifts.len();
            let gift = this.gifts.remove(0);
            if n < this.loot[this.area] { gift = "potion"; } else { this.loot[this.area] = n + 1; }
            this.thank(gift);
            this.splash(x, z, "gold", 16);
            sound("find");
        }
    }
    let i = 0;
    while i < this.drops.len() {
        let d = this.drops[i];
        if this.hearts < this.most && distance(d[0], d[1], this.x, this.z) < 0.7 { this.hearts += 1; this.drops.remove(i); sound("find"); continue; }
        i += 1;
    }
}

fn thank(gift) {
    switch gift {
        "potion" => { this.potions += 1; this.say("A potion!"); }
        "heart" => { this.most += 1; this.hearts = this.most; this.say("One more heart!"); }
        _ => { this.blade += 1; this.say("A better sword!"); }
    }
}

fn move_foes(seconds) {
    let extra = [];
    for i in 0..this.foes.len() {
        let f = this.foes[i];
        let far = max(distance(f.x, f.z, this.x, this.z), 0.01);
        // (Whoever is asleep far away has nothing to do)
        if !f.seen && far > 7.5 && f.hurt <= 0.0 && abs(f.dx) + abs(f.dz) < 0.01 { continue; }
        f.hurt = max(f.hurt - seconds, 0.0);
        let tx = (this.x - f.x) / far;
        let tz = (this.z - f.z) / far;
        if boss(f) {
            // (The guards wait until you're in their yard, and have their say first)
            if !f.seen && this.calm <= 0.0 && (if f.kind == "B" { far < 7.0 } else { this.z < 8.6 && far < 6.0 }) {
                f.seen = true; this.foes[i] = f;
                if !this.met { this.met = true; this.tell(if f.kind == "B" { "king" } else { "boss" + this.area }); return; }
            }
            if f.seen {
                if f.kind == "B" { extra += this.play_king(f, far, tx, tz, seconds); }
                else { switch this.area { 0 => this.play_thorn(f, far, tx, tz, seconds), 1 => this.play_spout(f, far, tx, tz, seconds), _ => this.play_bog(f, far, tx, tz, seconds) } }
            }
        } else {
            if far < 3.6 && this.calm <= 0.0 { f.seen = true; } else if far > 9.0 { f.seen = false; }
            // Knocked back, then on its way again
            let knocked = distance(0, 0, f.dx, f.dz) > 0.5;
            let pace = if knocked || !f.seen { 0.0 } else if f.kind == "G" { 2.0 + this.area * 0.2 } else if far < 2.5 { -1.0 } else { 0.0 };
            let mx = (f.dx + tx * pace) * seconds;
            let mz = (f.dz + tz * pace) * seconds;
            if abs(mx) > 0.0001 && this.is_open(f.x + mx, f.z, 0.3) { f.x += mx; }
            if abs(mz) > 0.0001 && this.is_open(f.x, f.z + mz, 0.3) { f.z += mz; }
            f.dx *= 1.0 - 7.0 * seconds;
            f.dz *= 1.0 - 7.0 * seconds;
            f.hop += seconds * abs(pace) * 4.0;
            if f.kind == "s" && f.seen {
                f.think -= seconds;
                if f.think <= 0.0 && far < 6.5 {
                    f.think = 2.3;
                    this.balls.push(#{ mine: false, x: f.x, z: f.z, dx: tx * 4.0, dz: tz * 4.0, left: 2.0, hit: [] });
                }
            }
            if far < 0.68 { this.hurt_me(1, f.x, f.z, true); if this.sent == true { this.sent = false; f.dx = -tx * 11.0; f.dz = -tz * 11.0; f.hurt = 0.25; } }
        }
        this.foes[i] = f;
    }
    this.foes += extra;
    let i = 0;
    while i < this.rings.len() {
        let r = this.rings[i];
        r.far += seconds * 4.2;
        let far = distance(r.x, r.z, this.x, this.z);
        if abs(far - r.far) < 0.3 { this.hurt_me(1, r.x, r.z, true); }
        this.rings[i] = r;
        if r.far > 6.0 { this.rings.remove(i); continue; }
        i += 1;
    }
}

// Thorn takes aim, runs until he hits something, and then he's dizzy. `plan` is 0 while he aims, 1 running, 2 dizzy.
fn play_thorn(f, far, tx, tz, seconds) {
    f.think -= seconds;
    if f.plan == 1 {
        let nx = f.x + f.dx * seconds;
        let nz = f.z + f.dz * seconds;
        if this.is_open(nx, nz, 0.62) && f.think > -3.0 { f.x = nx; f.z = nz; f.hop += seconds * 14.0; }
        else { f.plan = 2; f.think = 2.2; f.hop = 0.0; shake(0.5); sound("boom"); this.splash(f.x, f.z, "light", 12); }
        if far < 1.0 { this.hurt_me(1, f.x, f.z, true); }
        return;
    }
    if f.think > 0.0 { if f.plan == 0 && f.think > 0.3 { f.dx = tx; f.dz = tz; } return; }
    if f.plan == 2 { f.plan = 0; f.think = 1.1; f.dx = tx; f.dz = tz; }
    else { f.plan = 1; f.think = 0.0; f.dx *= 7.4; f.dz *= 7.4; sound("swing"); }
}

// Old Spout sprays, and after three sprays he dives and comes up farthest from you. `hop` is how long he's still under.
fn play_spout(f, far, tx, tz, seconds) {
    if f.hop > 0.0 {
        f.hop = max(f.hop - seconds, 0.0);
        if f.hop <= 0.0 { this.rings.push(#{ x: f.x, z: f.z, far: 0.8 }); sound("boom"); shake(0.3); f.think = 1.3; }
        return;
    }
    if far < 1.1 { this.hurt_me(1, f.x, f.z, true); }
    f.think -= seconds;
    if f.think > 0.0 { return; }
    f.plan += 1;
    if f.plan % 4 == 0 {
        f.hop = 1.3;
        let best = 0.0;
        for p in this.area().spots { let d = distance(p[0], p[1], this.x, this.z); if d > best && distance(p[0], p[1], f.x, f.z) > 1.0 { best = d; f.x = p[0]; f.z = p[1]; } }
        sound("pop");
        return;
    }
    let base = atan(tx, tz);
    let wide = if f.hp * 2 < f.most { 3 } else { 2 };
    for k in -wide..wide + 1 { let a = base + k * 0.36; this.balls.push(#{ mine: false, x: f.x, z: f.z, dx: sin(a) * 4.0, dz: cos(a) * 4.0, left: 2.2, hit: [] }); }
    sound("magic");
    f.think = 1.5;
}

// Bog hops after you, and each piece he falls into does too. The largest lands with a splash.
fn play_bog(f, far, tx, tz, seconds) {
    if far < 0.4 + f.size * 0.24 { this.hurt_me(1, f.x, f.z, true); }
    if f.hop > 0.0 {
        f.hop = max(f.hop - seconds, 0.0);
        if this.is_open(f.x + f.dx * seconds, f.z, 0.2 + f.size * 0.13) { f.x += f.dx * seconds; }
        if this.is_open(f.x, f.z + f.dz * seconds, 0.2 + f.size * 0.13) { f.z += f.dz * seconds; }
        if f.hop <= 0.0 { f.think = 0.35 + f.size * 0.25 + random() * 0.3; if f.size == 3 { this.rings.push(#{ x: f.x, z: f.z, far: 0.7 }); shake(0.3); sound("boom"); } }
        return;
    }
    f.think -= seconds;
    if f.think > 0.0 { return; }
    let leap = min(far, 2.6);
    f.hop = 0.6;
    f.dx = tx * leap / 0.6 + (random() - 0.5) * 2.0;
    f.dz = tz * leap / 0.6 + (random() - 0.5) * 2.0;
}

// The King hops at you and lands with a splash, spits all around, and calls for help when he's hurt.
fn play_king(f, far, tx, tz, seconds) {
    let more = [];
    if f.hop > 0.0 {
        // In the air
        f.hop = max(f.hop - seconds, 0.0);
        let nx = f.x + f.dx * seconds;
        let nz = f.z + f.dz * seconds;
        if this.is_open(nx, f.z, 0.9) { f.x = nx; }
        if this.is_open(f.x, nz, 0.9) { f.z = nz; }
        if f.hop <= 0.0 { this.rings.push(#{ x: f.x, z: f.z, far: 0.9 }); shake(0.5); sound("boom"); f.think = if f.hp * 2 < f.most { 1.1 } else { 1.6 }; }
        return more;
    }
    if far < 1.35 { this.hurt_me(1, f.x, f.z, true); }
    f.think -= seconds;
    if f.think > 0.0 { return more; }
    f.plan += 1;
    if f.plan % 3 == 0 {
        let count = if f.hp * 2 < f.most { 12 } else { 8 };
        for i in 0..count {
            let a = i * 6.2832 / count + f.plan;
            this.balls.push(#{ mine: false, x: f.x, z: f.z, dx: sin(a) * 3.6, dz: cos(a) * 3.6, left: 2.4, hit: [] });
        }
        sound("magic");
        f.think = 1.5;
    } else if f.plan % 7 == 5 && this.foes.len() < 4 {
        for side in [-1.5, 1.5] {
            more.push(#{ id: this.next_id, kind: "G", x: limit(f.x + side, 1.6, 13.4), z: f.z, hp: 3, most: 3, think: 1.0, hurt: 0.0, dx: 0.0, dz: 0.0, hop: 0.0, plan: 0, seen: true, size: 1 });
            this.next_id += 1;
        }
        f.think = 1.4;
    } else {
        let leap = min(far, 3.4);
        f.hop = 0.75;
        f.dx = tx * leap / 0.75;
        f.dz = tz * leap / 0.75;
    }
    more
}

fn move_balls(seconds) {
    let i = 0;
    while i < this.balls.len() {
        let b = this.balls[i];
        b.x += b.dx * seconds;
        b.z += b.dz * seconds;
        b.left -= seconds;
        let c = this.at(b.x, b.z);
        if b.mine && c == "T" { this.light(b.x, b.z); this.balls.remove(i); continue; }
        let gone = b.left <= 0.0 || (stops(c) && c != "~");
        if b.mine {
            let j = 0;
            while j < this.foes.len() {
                let f = this.foes[j];
                if !b.hit.contains(f.id) && distance(b.x, b.z, f.x, f.z) < (0.6 + this.girth(f) * 0.55) {
                    b.hit.push(f.id);
                    if this.hurt_foe(j, 2 + this.level / 2, b.dx / 9.0, b.dz / 9.0) { continue; }
                }
                j += 1;
            }
        } else if distance(b.x, b.z, this.x, this.z) < 0.5 {
            this.hurt_me(1, b.x, b.z, true); gone = true;
            if this.sent == true { this.sent = false; gone = false; b.mine = true; b.dx *= -2.2; b.dz *= -2.2; b.left = 2.0; }
        }
        if this.won || this.ending { return; }
        if gone { this.balls.remove(i); continue; }
        this.balls[i] = b;
        i += 1;
    }
}

/* ---- A demo ---- */

// Any of the realms, as a hero who has been at it for a while
fn watch_start() {
    this.night = false;
    this.level = 4; this.most = 8; this.hearts = 8; this.blade = 3; this.potions = 4; this.magic = 3.0;
    this.area = random(4);
    this.enter_area();
    this.talk = []; this.told = [];
    this.tell("start" + this.area);
    this.from = this.area;
    this.guarding = false; this.pause = 0.0;
}

// Where to head for, as the squares to try in turn: chests and the key, the door, lanterns, the friend, the way on, the
// guard, and the lever
fn goals() {
    let lists = [[], [], [], [], [], [], [], []];
    let guarded = false;
    for f in this.foes { if f.kind == "M" { guarded = true; } }
    for r in 0..this.map.len() {
        for c in 0..this.map[r].len() {
            let k = switch this.map[r][c] { "C" => 0, "K" => 1, "D" => if this.has_key { 2 } else { -1 }, "T" => 3, "F" => if guarded { -1 } else { 4 }, "P" => if this.freed { 5 } else { -1 }, "L" => 7, _ => -1 };
            if k >= 0 { lists[k].push([r, c]); }
        }
    }
    for f in this.foes { if boss(f) { lists[6].push([f.z.to_int(), f.x.to_int()]); } }
    lists
}

// The next square on the way, or () when there's none
fn demo_way() {
    let rows = [];
    for line in this.map {
        let row = "";
        for c in line { row += if "#~rCTtLFfX".contains(c) || c == "D" && !this.has_key { "#" } else { "." }; }
        rows.push(row);
    }
    let from = [this.z.to_int(), this.x.to_int()];
    for list in this.goals() {
        let best = [];
        for to in list {
            let way = route(rows, from, to);
            if way.len() > 0 && (best.len() == 0 || way.len() < best.len()) { best = way; }
        }
        // (The way has where it starts)
        if best.len() > 0 { return if best.len() > 1 && best[0] == from { best[1] } else { best[0] }; }
    }
    ()
}

// It's asked at every frame, and plays as a thumb and three fingers would
fn next_press() {
    if this.talking() { this.demo_steer(0.0, 0.0); this.go_on(); return ["wait", 0.1]; }
    // (A realm is done: its card is seen for a moment, and then another game begins)
    if this.won || this.card == true { this.demo_steer(0.0, 0.0); this.pause += 0.1; return if this.pause < 3.5 { ["wait", 0.1] } else { "next" }; }
    if this.down { this.pause += 1.0; if this.pause < 4.0 { return ["wait", 1.0]; } this.pause = 0.0; this.get_up(); return ["wait", 0.5]; }
    if this.hearts <= 3 && this.potions > 0 { this.drink(); }
    let near = (); let far = 99.0;
    for f in this.foes { let d = distance(f.x, f.z, this.x, this.z); if d < far { far = d; near = f; } }
    let shot = false;
    for r in this.rings { if abs(distance(r.x, r.z, this.x, this.z) - r.far) < 0.8 { shot = true; } }
    for b in this.balls { if !b.mine && distance(b.x, b.z, this.x, this.z) < 1.2 { shot = true; } }
    this.guarding = shot;
    let to = this.demo_way();
    let dx = 0.0; let dz = 0.0; let cut = false;
    if to != () {
        dx = to[1] + 0.5 - this.x; dz = to[0] + 0.5 - this.z;
        let c = this.map[to[0]][to[1]];
        cut = c == "o" || c == "L";
        if c == "T" && this.magic >= 1.0 && abs(dx) + abs(dz) < 2.0 { let long = max(distance(0, 0, dx, dz), 0.01); this.way = [dx / long, dz / long]; this.shoot_magic(); }
    }
    if near != () {
        let guard = boss(near);
        if far < (if guard { 2.3 } else { 1.4 }) { this.swing_it(); }
        if far < 0.95 { dx = this.x - near.x; dz = this.z - near.z; }
        if guard && far > 2.0 && far < 5.0 && this.magic >= 1.0 { let d = max(far, 0.01); this.way = [(near.x - this.x) / d, (near.z - this.z) / d]; this.shoot_magic(); }
    }
    if cut { this.swing_it(); }
    let long = max(distance(0, 0, dx, dz), 0.01);
    if long > 0.12 { this.demo_steer(dx / long, dz / long); } else { this.demo_steer(0.0, 0.0); }
    ["wait", 0.06]
}

fn finished() { false }

fn status() {
    if this.atlas == true { return "Map of the realms"; }
    if this.won { return "The color is back in the Goo Lands"; }
    this.area().name + ". Hearts: " + this.hearts + " of " + this.most + ". Level " + this.level + (if this.has_key { ". You have the key" } else { "" })
}

/* ---- Drawing ---- */

fn look() { let z = limit(this.z, 4.0, this.map.len() - 2.0); camera(limit(this.x, 4.4, 10.6), 10.4, z + 4.9, limit(this.x, 4.4, 10.6), 0, z + 0.1, 43); }

// The four lands, each in its own color once its friend is free, and in gray until then
fn draw_atlas() {
    let map = this.map();
    plain_rect(-2.0, -1.0, 5.0, 4.0, if this.night { "#1c2458" } else { "#7fb9dc" });
    for i in 0..4 {
        let p = map.places[i]; let done = this.stars[i] > 0;
        let color = mix(["#6fb257", "#e2c684", "#5c8f63", "#6b5a8c"][i], "gray", if done { 0.0 } else { 0.75 });
        if this.night { color = mix(color, "#18205c", 0.55); }
        plain_oval(p[0] - 0.3, p[1] - 0.08, 0.6, 0.26, mix(color, "#1d1538", 0.35));
        plain_oval(p[0] - 0.3, p[1] - 0.1, 0.6, 0.26, color);
        // What stands in each: trees, pillars, pools, and towers
        for k in 0..4 {
            let x = p[0] + [-0.22, -0.13, 0.14, 0.22][k]; let y = p[1] + [0.0, -0.06, -0.05, 0.02][k];
            let dark = mix(color, "#1d1538", 0.3); let pale = mix(color, "#ffffff", 0.35);
            switch i {
                0 => { plain_rect(x - 0.008, y, 0.016, 0.04, "trunk"); oval(x - 0.035, y - 0.045, 0.07, 0.06, dark); }
                1 => { rect(x - 0.014, y - 0.05, 0.028, 0.08, 0.006, pale); rect(x - 0.02, y - 0.055, 0.04, 0.014, 0.004, pale); }
                2 => { plain_oval(x - 0.04, y - 0.01, 0.08, 0.034, mix("potion", dark, 0.4)); oval(x - 0.012, y - 0.05, 0.03, 0.03, dark); }
                _ => { rect(x - 0.024, y - 0.07, 0.048, 0.1, 0.006, dark); triangle(x - 0.034, y - 0.12, 0.068, 0.055, "king"); }
            }
        }
    }
    draw_map_of(map);
    for i in 0..4 { let p = map.places[i]; let w = 0.03 + map.names[i].len() * 0.0225; plain_rect(p[0] - w / 2.0, p[1] + 0.098, w, 0.05, 0.025, "shade"); text(map.names[i], p[0], p[1] + 0.124, 0.038, if this.reached >= i { "light" } else { "faint" }); }
    if this.all_done() { draw_button(this.night_button(), if this.night { "By day" } else { "By night" }, "king", true); }
}

// The colors a realm loses while its friend is locked up
fn hues() {
    let much = (1.0 - this.color) * 0.5;
    let h = #{};
    for name in ["leaves", "swamp_leaves", "bush", "berry", "trunk", "water", "rock", "wall", "gloom_wall", "carpet", "floor", "bed", "heart", this.area().ground, this.area().sky, this.area().low] { h[name] = if much > 0.01 { mix(name, "drab", much) } else { name }; if this.night == true { h[name] = mix(h[name], "#18205c", 0.55); } }
    h
}

fn draw_guard(f, turn) {
    let color = if f.hurt > 0.12 { "light" } else { ["thorn", "spout", "bog"][min(this.area, 2)] };
    let ready = f.seen && !this.talking();
    if this.area == 0 {
        if f.plan != 2 || !f.seen { turn = if f.dx == 0.0 && f.dz == 0.0 { turn } else { atan(f.dx, f.dz) * 57.29578 }; }
        let shiver = if ready && f.plan == 0 { wave(40.0, 0.0) * 0.04 } else { 0.0 };
        solid_goo(#{ name: "guard", x: f.x + shiver, y: abs(sin(f.hop)) * 0.15, z: f.z, w: 1.6, h: 1.45, turn: turn, color: color, mood: if f.plan == 2 { "dizzy" } else { "angry" }, wears: ["horns"] });
        // Where he's about to run
        if ready && f.plan == 0 { for k in 0..5 { let far = 1.4 + k * 0.7; for q in [-1, 1] { solid_block(#{ x: f.x + f.dx * far + f.dz * q * 0.15, y: 0.03, z: f.z + f.dz * far - f.dx * q * 0.15, w: 0.44, h: 0.04, d: 0.13, turn: turn + q * 40, color: fade("spitter", 0.75) }); } } }
        if f.plan == 2 { for k in 0..3 { let t = this.time * 4.0 + k * 2.094; solid_star(#{ x: f.x + sin(t) * 0.6, y: 1.75, z: f.z + cos(t) * 0.6, size: 0.26, d: 0.08, color: "magic", look: "glow" }); } }
    } else if this.area == 1 {
        let up = if f.hop > 0.0 { -1.5 + max(0.25 - f.hop, 0.0) * 6.0 } else { 0.0 };
        solid_can(#{ x: f.x, y: 0.015, z: f.z, w: 2.3 + wave(3.0, 0.0) * 0.1, h: 0.03, color: "water", look: "water", flow: this.time * 0.5 });
        if up > -1.4 { solid_goo(#{ name: "guard", x: f.x, y: up, z: f.z, w: 1.5, h: 1.6, turn: turn, color: color, eyes: "one", mood: if f.hurt > 0.0 { "worried" } else { "angry" }, wears: ["sprout"] }); }
        else { for k in 0..4 { let t = (this.time * 1.4 + k * 0.25) % 1.0; solid_ball(#{ x: f.x + sin(k * 2.3) * 0.6, y: t * 0.6, z: f.z + cos(k * 2.3) * 0.5, size: 0.2 * (1.0 - t) + 0.04, color: "light", look: "jelly" }); } }
    } else {
        let s = 0.5 + f.size * 0.36;
        let up = if f.hop > 0.0 { sin(f.hop / 0.6 * 3.1416) * 0.9 } else { 0.0 };
        solid_goo(#{ name: "g" + f.id, x: f.x, y: up, z: f.z, w: s, h: s * 0.9, turn: turn, color: color, mood: if f.hurt > 0.0 { "worried" } else { "angry" }, eyes: "slits", wears: if f.size == 3 { ["flowers"] } else { [] } });
    }
}

fn theme() { #{ button_ink: "ink" } }
fn draw() {
    if this.color == () { this.begin_tale(); }
    // (For the numbers on the buttons)
    this.n_potion = if this.talking() || this.busy() { "" } else { "" + this.potions };
    this.n_magic = if this.talking() || this.busy() { "" } else { "" + (this.magic * 1.0).floor().to_int() };
    let a = this.area();
    let h = this.hues();
    this.look();
    sky(h[a.sky], h[a.low]);
    haze(h[a.low], 13.0, 26.0);
    let look = a.look;
    solid_block(#{ x: 7.5, y: -0.55, z: this.map.len() / 2.0, w: 50, h: 1, d: 60, color: if this.area == 3 { h.floor } else { h[a.ground] }, look: if look == "stone" { "stone" } else { "grass" } });
    if this.area == 3 {
        // A carpet from the gate to the king
        solid_block(#{ x: 7.5, y: -0.035, z: 7.6, w: 2.1, h: 0.03, d: 12.6, color: "gold" });
        solid_block(#{ x: 7.5, y: -0.03, z: 7.6, w: 1.8, h: 0.04, d: 12.7, color: h.carpet });
    }
    let top = max((this.z * 1.0).floor().to_int() - 11, 0);
    let end = min((this.z * 1.0).floor().to_int() + 7, this.map.len());
    for z in top..end {
        let line = this.map[z];
        for x in 0..line.len() {
            let c = line[x];
            let mx = x + 0.5;
            let mz = z + 0.5;
            let n = (x * 7 + z * 13) % 5;
            switch c {
                "#" => {
                    // (What stands right in front of you is lower, so it never hides you)
                    let near = limit(1.9 - abs(mx - this.x), 0.0, 1.0) * limit((mz - this.z) * 3.0, 0.0, 1.0) * limit(2.6 - (mz - this.z), 0.0, 1.0);
                    let tall = 1.0 - near * 0.7;
                    if look == "stone" {
                        solid_block(#{ x: mx, y: -0.05 + 0.5 * tall, z: mz, w: 1.0, h: (1.0 + (n % 2) * 0.12) * tall, d: 1.0, color: if this.area == 3 { h.gloom_wall } else { h.wall }, look: "stone" });
                        if near < 0.1 && this.at(mx, mz + 1.0) != "#" {
                            if this.area == 3 && x % 4 == 1 {
                                // A torch, with a flame that flickers
                                let lick = wave(7.0, x * 1.9 + z) * 0.03;
                                solid_can(#{ x: mx, y: 0.62, z: mz + 0.6, w: 0.12, h: 0.4, color: h.trunk, look: "wood" });
                                solid_ball(#{ x: mx, y: 0.94 + lick, z: mz + 0.6, w: 0.26 - lick, h: 0.36 + lick * 2.0, color: "wave", look: "glow" });
                            } else if this.area == 3 && x % 4 == 3 {
                                // A banner, stirring a little
                                let stir = wave(1.2, x * 0.8) * 3.0;
                                solid_block(#{ x: mx, y: 0.98, z: mz + 0.55, w: 0.72, h: 0.08, d: 0.1, color: "gold" });
                                solid_block(#{ x: mx, y: 0.56, z: mz + 0.56, w: 0.58, h: 0.78, d: 0.05, tilt: stir, color: h.carpet });
                                solid_star(#{ x: mx, y: 0.6, z: mz + 0.61, size: 0.32, d: 0.06, color: "gold" });
                            } else if this.area == 1 && n % 2 == 0 {
                                // Vines over the ruins' walls
                                for i in 0..4 { solid_ball(#{ x: mx - 0.33 + i * 0.22 + wave(0.9, x + i) * 0.012, y: 1.02 - (i * i + n) % 4 * 0.17, z: mz + 0.5, w: 0.3, h: 0.24, d: 0.16, color: h.leaves, look: "grass" }); }
                            }
                        }
                    } else {
                        let leaves = if look == "swamp" { h.swamp_leaves } else { h.leaves };
                        let sway = wave(0.9, x * 0.7 + z * 0.4) * 0.035;
                        solid_tree(#{ x: mx + n * 0.03 - 0.06, y: -0.06, z: mz, w: 1.25 - near * 0.3, h: (1.45 + n * 0.07) * tall, color: mix(leaves, h.bush, (n % 3) * 0.14), trunk: h.trunk, seed: x * 3 + z * 7, roll: sway * 40.0 });
                        // Fruit on some of them, or lights in the swamp
                        if n == 1 && near < 0.1 { for f in 0..3 { solid_ball(#{ x: mx - 0.28 + f * 0.27 + sway, y: 0.98 + (f % 2) * 0.2, z: mz + 0.46 - (f % 2) * 0.06, size: 0.15, color: if look == "swamp" { "wave" } else { h.heart }, look: if look == "swamp" { "glow" } else { "plain" } }); } }
                    }
                }
                "~" => {
                    solid_block(#{ x: mx, y: -0.03, z: mz, w: 1.0, h: 0.04, d: 1.0, color: h.water, look: "water", flow: this.time * 0.3 });
                    // Stones along the bank, and a lily pad here and there
                    for side in [[-1, 0], [1, 0], [0, -1], [0, 1]] {
                        if this.at(mx + side[0], mz + side[1]) == "~" { continue; }
                        for i in 0..3 {
                            let along = (i - 1) * 0.34;
                            let big = 0.36 + ((x * 3 + z * 5 + i * 2) % 4) * 0.035;
                            solid_ball(#{ x: mx + side[0] * 0.5 + side[1] * along, y: 0.0, z: mz + side[1] * 0.5 + side[0] * along, w: big, h: big * 0.6, color: h.rock, look: "stone" });
                        }
                    }
                    if n == 2 {
                        let bob = wave(1.1, x + z * 0.5) * 0.012;
                        solid_can(#{ x: mx, y: 0.02 + bob, z: mz, w: 0.46, h: 0.03, color: h.bush });
                        solid_ball(#{ x: mx + 0.06, y: 0.07 + bob, z: mz, w: 0.18, h: 0.13, color: h.berry, look: "jelly" });
                    }
                }
                "_" => {
                    // The bottom of a pool, still wet
                    solid_block(#{ x: mx, y: -0.035, z: mz, w: 1.0, h: 0.04, d: 1.0, color: h.bed, look: "stone" });
                    if n < 2 { solid_can(#{ x: mx + 0.12, y: 0.0, z: mz, w: 0.42, h: 0.02, color: fade(h.water, 0.7), look: "jelly" }); }
                }
                "L" => {
                    solid_block(#{ x: mx, y: 0.16, z: mz, w: 0.62, h: 0.36, d: 0.62, round: 0.05, color: h.rock, look: "stone" });
                    let wet = this.pools.len() > 0 && this.map[this.pools[0][0]][this.pools[0][1]] == "~";
                    let lean = (if wet { -32.0 } else { 32.0 }) * (1.0 - this.lever * 1.6);
                    solid_can(#{ x: mx + sin(lean * 0.01745) * 0.32, y: 0.62, z: mz, w: 0.11, h: 0.72, roll: -lean, color: "steel" });
                    solid_ball(#{ x: mx + sin(lean * 0.01745) * 0.64, y: 0.96, z: mz, size: 0.27, color: "heart" });
                }
                "T" | "t" => {
                    solid_can(#{ x: mx, y: 0.1, z: mz, w: 0.6, h: 0.22, color: h.rock, look: "stone" });
                    solid_can(#{ x: mx, y: 0.5, z: mz, w: 0.16, h: 0.8, color: h.trunk, look: "wood" });
                    solid_block(#{ x: mx, y: 0.9, z: mz, w: 0.44, h: 0.07, d: 0.44, color: "ink" });
                    if c == "t" { let lick = wave(6.0, x * 1.7) * 0.03; solid_ball(#{ x: mx, y: 1.14, z: mz, w: 0.36 - lick, h: 0.46 + lick * 2.0, color: "magic", look: "glow" }); }
                    else { solid_ball(#{ x: mx, y: 1.12, z: mz, w: 0.34, h: 0.4, color: fade("steel", 0.6), look: "jelly" }); }
                    for p in [[-0.18, -0.18], [0.18, -0.18], [-0.18, 0.18], [0.18, 0.18]] { solid_can(#{ x: mx + p[0], y: 1.14, z: mz + p[1], w: 0.05, h: 0.46, color: "ink" }); }
                    solid_can(#{ x: mx, y: 1.45, z: mz, w: 0.6, h: 0.22, top: 0.15, color: "gold" });
                }
                "X" => for i in 0..4 {
                    solid_can(#{ x: mx - 0.375 + i * 0.25, y: 0.6, z: mz, w: 0.1, h: 1.3, color: "steel" });
                    if i == 0 { for up in [0.3, 1.0] { solid_block(#{ x: mx, y: up, z: mz, w: 1.0, h: 0.09, d: 0.12, color: "steel" }); } }
                }
                "F" | "f" => {
                    let p = content("people")[a.friend];
                    solid_can(#{ x: mx, y: 0.03, z: mz, w: 1.06, h: 0.09, color: "ink" });
                    if p != () { solid_goo(#{ name: "friend", x: mx, y: 0.05, z: mz, w: 0.66, h: 0.66, turn: atan(this.x - mx, this.z - mz) * 57.29578, color: p.color, wears: p.wears, mood: if c == "F" { "worried" } else { "joy" } }); }
                    if c == "F" {
                        for i in 0..8 { let t = i * 0.7854 + 0.39; solid_can(#{ x: mx + sin(t) * 0.47, y: 0.6, z: mz + cos(t) * 0.47, w: 0.06, h: 1.15, color: "steel" }); }
                        solid_can(#{ x: mx, y: 1.22, z: mz, w: 1.1, h: 0.14, color: "steel" });
                        solid_ball(#{ x: mx, y: 1.36, z: mz, size: 0.22, color: "gold" });
                    }
                }
                "r" => {
                    solid_can(#{ x: mx, y: 0.8, z: mz, w: 0.7, h: 1.7, color: h.gloom_wall, look: "stone" });
                    solid_ball(#{ x: mx, y: 1.85, z: mz, size: 0.4, color: "wave", look: "glow" });
                }
                "o" => {
                    solid_ball(#{ x: mx, y: 0.28, z: mz, w: 0.85, h: 0.75, color: h.bush, look: "grass" });
                    for b in 0..3 { solid_ball(#{ x: mx - 0.2 + b * 0.2, y: 0.45 + (b % 2) * 0.12, z: mz + 0.28, size: 0.12, color: h.berry }); }
                }
                "C" | "c" => {
                    solid_block(#{ x: mx, y: 0.2, z: mz, w: 0.72, h: 0.42, d: 0.5, round: 0.05, color: "chest", look: "wood" });
                    if c == "C" {
                        solid_block(#{ x: mx, y: 0.46, z: mz, w: 0.78, h: 0.18, d: 0.56, round: 0.07, color: "chest", look: "wood" });
                        solid_block(#{ x: mx, y: 0.38, z: mz + 0.27, w: 0.16, h: 0.2, d: 0.08, color: "gold" });
                    } else { solid_block(#{ x: mx, y: 0.62, z: mz - 0.26, w: 0.78, h: 0.5, d: 0.14, round: 0.05, tilt: -12, color: "chest", look: "wood" }); }
                }
                "K" => {
                    let y = 0.5 + sin(this.time * 3.0) * 0.08;
                    solid_can(#{ x: mx, y: 0.02, z: mz, w: 0.8 + wave(2.0, 0.0) * 0.08, h: 0.03, color: fade("magic", 0.6), look: "jelly" });
                    solid_can(#{ x: mx, y: y + 0.2, z: mz, w: 0.46, h: 0.13, tilt: 90, turn: this.time * 90.0, color: "gold" });
                    solid_block(#{ x: mx, y: y - 0.16, z: mz, w: 0.14, h: 0.5, d: 0.11, turn: this.time * 90.0, color: "gold" });
                }
                "D" => {
                    solid_block(#{ x: mx, y: 0.55, z: mz, w: 0.98, h: 1.3, d: 0.3, round: 0.04, color: "chest", look: "wood" });
                    for band in [0.22, 0.88] { solid_block(#{ x: mx, y: band, z: mz + 0.02, w: 0.99, h: 0.11, d: 0.32, round: 0.02, color: "steel" }); }
                    solid_can(#{ x: mx, y: 0.55, z: mz + 0.17, w: 0.34, h: 0.08, tilt: 90, color: "gold" });
                    solid_can(#{ x: mx, y: 0.58, z: mz + 0.2, w: 0.1, h: 0.08, tilt: 90, color: "ink" });
                    solid_block(#{ x: mx, y: 0.5, z: mz + 0.21, w: 0.05, h: 0.14, d: 0.06, color: "ink" });
                }
                "P" => {
                    // A stone arch with a doorway of goo in it, and sparks going up
                    for side in [-0.42, 0.42] { solid_block(#{ x: mx + side, y: 0.5, z: mz, w: 0.2, h: 1.1, d: 0.3, round: 0.04, color: h.rock, look: "stone" }); }
                    for i in 0..5 {
                        let a = (i - 2) * 0.62;
                        solid_block(#{ x: mx + sin(a) * 0.44, y: 1.04 + cos(a) * 0.42, z: mz, w: 0.3, h: 0.22, d: 0.32, roll: -a * 57.29578, round: 0.04, color: h.rock, look: "stone" });
                    }
                    let pulse = wave(1.6, 0.0) * 0.03;
                    solid_ball(#{ x: mx, y: 0.72, z: mz, w: 0.74 + pulse, h: 1.42 - pulse, d: 0.14, color: fade("wave", 0.65), look: "jelly" });
                    solid_ball(#{ x: mx, y: 0.72, z: mz + 0.05, w: 0.36 - pulse, h: 0.8 + pulse, d: 0.1, color: "magic", look: "glow" });
                    for i in 0..4 {
                        let up = (this.time * 0.4 + i * 0.25) % 1.0;
                        solid_ball(#{ x: mx + sin(this.time + i * 1.7) * 0.36, y: 0.1 + up * 1.5, z: mz + 0.25, size: 0.1 * (1.0 - up) + 0.02, color: "magic", look: "glow" });
                    }
                }
                _ => { if look != "stone" {
                    // Flowers and grass bending in the wind, or small lights in the swamp
                    let bend = wave(1.3, x * 0.9 + z * 0.5) * 9.0;
                    if n == 0 && look == "swamp" { solid_ball(#{ x: mx + 0.2, y: 0.2 + bend * 0.006, z: mz - 0.1, size: 0.1, color: "wave", look: "glow" }); }
                    else if n == 0 {
                        for p in 0..5 { let a = p * 1.2566; solid_ball(#{ x: mx + 0.2 + sin(a) * 0.075 - bend * 0.002, y: 0.13, z: mz - 0.1 + cos(a) * 0.075, w: 0.1, h: 0.05, color: if x % 2 == 0 { "light" } else { h.berry } }); }
                        solid_ball(#{ x: mx + 0.2 - bend * 0.002, y: 0.15, z: mz - 0.1, w: 0.085, h: 0.06, color: "magic" });
                    } else if n == 3 { for b in -1..2 { solid_can(#{ x: mx - 0.15 + b * 0.07, y: 0.09, z: mz + 0.1, w: 0.06, h: 0.24, top: 0.1, roll: bend - b * 18.0, color: h.leaves }); } }
                } }
            }
        }
    }
    for d in this.drops {
        let y = 0.4 + sin(this.time * 4.0) * 0.06;
        for side in [-0.09, 0.09] { solid_ball(#{ x: d[0] + side, y: y + 0.06, z: d[1], size: 0.24, color: "heart" }); }
        solid_can(#{ x: d[0], y: y - 0.09, z: d[1], w: 0.36, h: 0.24, top: 0.02, roll: 180, color: "heart" });
    }

    for f in this.foes {
        let turn = atan(this.x - f.x, this.z - f.z) * 57.29578;
        if f.kind == "B" {
            let up = if f.hop > 0.0 { sin(f.hop / 0.75 * 3.1416) * 1.8 } else { 0.0 };
            solid_goo(#{ name: "king", x: f.x, y: up, z: f.z, w: 2.4, h: 2.0, turn: turn, color: if f.hurt > 0.12 { "light" } else { "king" }, mood: if f.hurt > 0.0 { "worried" } else { "angry" }, wears: ["crown", "cape"] });
        } else if f.kind == "M" {
            this.draw_guard(f, turn);
        } else {
            solid_goo(#{ name: "f" + f.id, x: f.x, y: abs(sin(f.hop)) * 0.16, z: f.z, w: 0.78, h: 0.7, turn: turn, color: if f.hurt > 0.12 { "light" } else if f.kind == "G" { "gloom" } else { "spitter" }, mood: if f.hurt > 0.0 { "worried" } else if f.seen { "angry" } else { "sleepy" }, eyes: if f.kind == "s" { "one" } else { "round" }, wears: if f.kind == "G" { ["horns"] } else { [] } });
        }
    }
    // Old Moss sees you off, and at the end everybody is there
    if this.area == 0 { let p = content("people").moss; solid_goo(#{ name: "moss", x: 9.1, y: 0, z: 27.9, w: 0.86, h: 0.8, turn: atan(this.x - 9.1, this.z - 27.9) * 57.29578, color: p.color, wears: p.wears, mood: "happy" }); }
    if this.ending {
        let k = this.king;
        let glad = this.won || (this.talking() && this.said > 3);
        solid_goo(#{ name: "king", x: k[0], y: 0, z: k[1], w: 0.9, h: 0.78, turn: 0, color: if glad { mix("gray", "king", 0.75) } else { "gray" }, mood: if glad { "joy" } else { "sad" }, wears: ["crown"] });
        let i = 0;
        for who in ["sprig", "pebble", "glim"] { let p = content("people")[who]; let fx = k[0] + [-1.5, 1.5, -0.9][i]; let fz = k[1] + [0.2, 0.2, 1.3][i]; solid_goo(#{ name: who, x: fx, y: 0, z: fz, w: 0.72, h: 0.72, turn: atan(k[0] - fx, k[1] + 1.4 - fz) * 57.29578, color: p.color, wears: p.wears, mood: if glad { "joy" } else { "happy" } }); i += 1; }
    }
    for b in this.balls {
        if b.mine { solid_star(#{ x: b.x, y: 0.5, z: b.z, size: 0.55, d: 0.2, tilt: -50, roll: this.time * 700.0, color: "magic", look: "glow" }); }
        else { solid_ball(#{ x: b.x, y: 0.4, z: b.z, size: 0.36, color: "spit", look: "jelly" }); }
    }
    for r in this.rings {
        for i in 0..24 { let a = i * 0.2618; solid_ball(#{ x: r.x + sin(a) * r.far, y: 0.08, z: r.z + cos(a) * r.far, w: 0.6, h: 0.34, d: 0.6, color: "wave", look: "jelly" }); }
    }

    // You
    if this.safe <= 0.0 || this.down || (this.time * 12.0).to_int() % 2 == 0 {
        let turn = atan(this.way[0], this.way[1]) * 57.29578;
        let cut = if this.swing > 0.0 { (this.swing / 0.3 - 0.5) * 150.0 } else { 0.0 };
        solid_goo(#{ name: "hero", x: this.x, y: 0, z: this.z, w: 0.82, h: 0.84, turn: turn + cut, color: "hero", mood: if this.down { "dizzy" } else if this.won { "joy" } else if this.swing > 0.0 { "angry" } else { "happy" }, wears: if this.block { ["shield", "backpack"] } else { ["sword", "backpack"] } });
        // The shield guards every side, so it shows all around, and flashes as it stops something.
        if this.block { solid_ball(#{ x: this.x, y: 0.42, z: this.z, size: 1.2 + this.guard * 0.5, color: fade(if this.guard > 0.0 { "light" } else { "hero" }, 0.3), look: "jelly" }); }
        if this.swing > 0.05 {
            let base = atan(this.way[0], this.way[1]);
            if this.whirl == true { for i in 0..20 { let a = base + i * 0.31416 + this.swing * 12.0; solid_ball(#{ x: this.x + sin(a) * 1.5, y: 0.42, z: this.z + cos(a) * 1.5, size: 0.1 + i * 0.012, color: "gold", look: "glow" }); } }
            else { for i in 0..9 { let a = base + (i - 4) * 0.24; solid_ball(#{ x: this.x + sin(a) * 1.15, y: 0.42, z: this.z + cos(a) * 1.15, size: 0.08 + i * 0.022, color: "light", look: "glow" }); } }
        }
    }

    // (Where you are shows through whatever's in front of you)
    let seen = on_screen(this.x, 0.45, this.z);
    for x in [0, 1] { for z in [1, 2] { if this.at(this.x - 0.3 + x * 0.6, this.z + z * 0.8) == "r" { ring(seen.x - 0.055, seen.y - 0.055, 0.11, 0.11, 0.006, "stick"); } } }

    /* Over the scene */
    rect(0.03, 0.03, 0.62, 0.135, 0.04, "shade");
    for i in 0..this.most { picture("heart", 0.045 + (i % 9) * 0.064, 0.04, 0.058, 0.058, if i < this.hearts { "heart" } else { "slot" }, 0); }
    text_left("Lv " + this.level, 0.05, 0.133, 0.042, "light");
    rect(0.18, 0.119, 0.42, 0.028, 0.014, "slot");
    let part = this.points * 1.0 / (3 + this.level * 2);
    if part > 0.0 { rect(0.18, 0.119, max(0.42 * min(part, 1.0), 0.028), 0.028, 0.014, "good"); }
    if this.has_key { rect(0.84, 0.03, 0.13, 0.13, 0.04, "shade"); picture("key", 0.86, 0.05, 0.09, 0.09, "gold", 0); }
    if this.met && !this.ending {
        // How much is left of the guard, with all the pieces Bog has yet to fall into
        let left = 0;
        let whole = 0;
        for f in this.foes {
            if !boss(f) { continue; }
            left += f.hp + (if f.kind == "M" && this.area == 2 { [0, 0, 12, 52][f.size] } else { 0 });
            whole = if f.kind == "B" { f.most } else { [34, 60, 88][this.area] };
        }
        if left > 0 {
            text(a.boss, 0.5, 0.21, 0.05, "light");
            rect(0.15, 0.24, 0.7, 0.04, 0.02, "shade");
            rect(0.157, 0.247, max(0.686 * left / whole, 0.026), 0.026, 0.012, if this.area == 3 { "king" } else { ["thorn", "spout", "bog"][min(this.area, 2)] });
        }
    }
    if this.note_time > 0.0 { rect(0.12, 0.34, 0.76, 0.095, 0.045, "shade"); text(this.note, 0.5, 0.389, 0.05, "light"); }
    if this.stick != () {
        this.draw_stick();
    } else if this.area == 0 && this.time < 60.0 && this.z > 27.0 && !this.talking() && !this.busy() {
        draw_stick_hint(0.24, 1.4);
    }
    if !this.talking() && !this.busy() { draw_map_button(this.map_button()); }
    if this.atlas == true { this.draw_atlas(); return; }
    if this.busy() && !this.talking() {
        let buttons = this.card_buttons();
        if this.down { draw_card(#{ title: "Out of hearts", good: false, goo: "hero", mood: "dizzy", says: "All you found and beat stays so" }, buttons); }
        else { draw_card(#{ title: if this.won { "The color is back!" } else { a.name + "!" }, good: true, stars: this.earned(), goo: "hero", mood: "joy", says: this.missing() }, buttons); }
    }
    if this.talking() {
        this.draw_talk();
    }
}
