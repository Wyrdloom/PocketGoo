// Goo Realms. Each realm is rows of text, one letter for each square:
// # a tree or wall, ~ water, r a pillar, o a bush, C a chest, K the key, D the door, P the way on, S where you start,
// G a goo that leaps at you, s one that spits, H one with a shield, z one that bursts, i a wisp, M the realm's guard, B the King, F a caged friend, L a lever, T a lantern (t once
// it's lit), X a gate that opens when all are. The lever swaps w (water at first) and v (dry at first), which are ~ and _ on the map.
// Places are in squares, with x across and z down the map. `talk` is what's being said, from the game's `tale`.

fn start(puzzle) {
    let game = #{
        area: 0, map: [], x: 0.0, z: 0.0, way: [0.0, -1.0], going: (), hearts: setting("hearts"), most: setting("hearts"), level: 1, points: 0, blade: 1, potions: 1, magic: 3.0,
        has_key: false, swing: 0.0, safe: 0.0, guard: 0.0, calm: 0.0, block: false, foes: [], balls: [], rings: [], drops: [], gifts: [], next_id: 1, marks: [], pace: [0.0, 0.0], wall: 5.0, shut: false, opened: (), n_shield: "", stick: (), pull: [0.0, 0.0], time: 0.0,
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
    if this.marks == () {
        this.marks = []; this.pace = [0.0, 0.0]; this.wall = 5.0; this.shut = false; this.n_shield = ""; this.told = this.told ?? [];
        // (The guards are stronger than they were, and what was done to them stays done)
        for i in 0..this.foes.len() { let f = this.foes[i]; if boss(f) { let most = this.strength(f.kind); let size = f.size ?? 3; if this.area == 2 && f.kind == "M" { most = [0, 12, 32, 84][size]; } f.hp = max(f.hp * most / max(f.most, 1), 1); f.most = most; this.foes[i] = f; } }
    }
    if this.stars != () { return; }
    this.stars = [0, 0, 0, 0]; this.moons = [0, 0, 0, 0]; this.loot = [0, 0, 0, 0]; this.night = false; this.falls = 0;
    this.reached = this.area;
    for i in 0..this.area { this.stars[i] = 1; this.loot[i] = content("areas")[i].gifts.len(); }
    this.loot[this.area] = max(this.area().gifts.len() - (this.gifts ?? []).len(), 0);
    if this.won { this.stars[3] = 1; }
}

// How much a new foe can take
fn strength(kind) { switch kind { "G" => 3 + this.area * 2, "s" => 2 + this.area * 2, "H" => 4 + this.area * 2, "i" => 2 + this.area * 2, "z" => 1, "M" => [60, 100, 84][min(this.area, 2)], _ => 220 } }

fn enter_area() {
    this.catch_up();
    this.reached = max(this.reached, this.area);
    this.falls = 0; this.rest = (); this.card = false; this.atlas = false; this.down = false; this.won = false; this.ending = false; this.combo = 0; this.whirl = false; this.hit_at = -9.0; this.raised = 9.0;
    this.calm = 2.0;
    let a = this.area();
    this.map = [];
    this.foes = [];
    this.balls = [];
    this.rings = []; this.marks = []; this.opened = (); this.wall = 5.0; this.shut = false;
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
                "G" | "s" | "B" | "M" | "H" | "z" | "i" => {
                    let hp = this.strength(c);
                    // (By night they're as strong as somebody who has been through it all needs)
                    if this.night { hp = (hp * (1.5 + this.level * 0.1)).to_int(); }
                    this.foes.push(this.new_foe(c, x + 0.5, z + 0.5, hp));
                    line[x] = ".";
                    // Another of another kind comes along by night
                    if this.night && c != "B" && c != "M" { let side = if x > 1 && !stops(row.sub_string(x - 1, 1)) { -1.0 } else { 0.3 }; this.foes.push(this.new_foe(if c == "G" { "s" } else { "G" }, x + 0.5 + side, z + 0.5, hp)); }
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

fn stops(c) { c == "#" || c == "~" || c == "r" || c == "o" || c == "C" || c == "D" || c == "L" || c == "T" || c == "t" || c == "X" || c == "F" || c == "Y" }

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
    let g = this.area().gate; if this.map[g[0]][g[1]] == "Y" { this.map[g[0]][g[1]] = "."; }
    this.balls = []; this.rings = []; this.marks = []; this.wall = 5.0; this.shut = false;
    for i in 0..this.foes.len() { let f = foe_with(this.foes[i]); f.seen = false; f.close = 0.0; f.plan = 0; f.think = 1.2; this.foes[i] = act(f, "", 0.0); }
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
    // Every third swing, one soon after the other, goes all the way round and hits harder
    this.combo = if this.time - (this.hit_at ?? -9.0) < 0.8 { (this.combo ?? 0) + 1 } else { 1 };
    this.hit_at = this.time;
    let whirl = this.combo == 3;
    this.whirl = whirl;
    // (After a whirl it takes a moment longer to swing again)
    this.swing = if whirl { 0.46 } else { 0.3 };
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
        if whirl && far < 1.8 + wide { let long = max(far, 0.01); if this.hurt_foe(i, this.power() + 1 + this.power() / 2, (f.x - this.x) / long * 1.6, (f.z - this.z) / long * 1.6, true) { continue; } }
        else if !whirl && far < 1.5 + wide && ahead > far * 0.3 - 0.1 { if this.hurt_foe(i, this.power(), this.way[0], this.way[1]) { continue; } }
        i += 1;
    }
    // It cuts what flies at you, too
    let k = 0;
    while k < this.balls.len() {
        let b = this.balls[k]; let bx = b.x - this.x; let bz = b.z - this.z; let far = distance(0, 0, bx, bz);
        if !b.mine && far < 1.45 && (whirl || bx * this.way[0] + bz * this.way[1] > far * 0.3) { this.balls.remove(k); this.splash(b.x, b.z, "spit", 8); sound("pop"); continue; }
        k += 1;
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

// Hits a foe from a way. True when it's gone. A strong hit is a whirl or a burst, which gets past a shield and stops a leap
fn hurt_foe(i, much, dx, dz) { this.hurt_foe(i, much, dx, dz, false) }
fn hurt_foe(i, much, dx, dz, strong) {
    let f = foe_with(this.foes[i]);
    if is_away(f) { return false; }
    f.seen = true;
    if f.act == "roar" { this.clank(f, dx, dz); return false; }
    // Thorn shrugs most of it off until he's dizzy
    let shrug = f.kind == "M" && this.area == 0 && f.act != "tired";
    // The King and the big Bogs take half of it, but for the moment after they land
    let tough = f.act != "tired" && (f.kind == "B" || f.kind == "M" && this.area == 2 && f.size > 1);
    if shrug { much = 1; this.clank(f, dx, dz); } else if tough { much = max(much / 2, 1); this.clank(f, dx, dz); }
    if f.kind == "H" && f.act != "tired" && abs(turn_between(f.face, atan(-dx, -dz))) < 1.2 {
        if !strong { this.clank(f, dx, dz); this.foes[i] = f; return false; }
        f = act(f, "tired", 1.4);
    }
    if f.kind == "z" {
        // Batted away, it bursts where it lands
        this.marks = this.marks.filter(|m| m.kind != "burst" || distance(m.x, m.z, f.x, f.z) > 0.5);
        f.dx = dx * 13.0; f.dz = dz * 13.0; f.hurt = 0.25; f.flung = true; this.foes[i] = act(f, "wind", 0.55); sound("hit"); return false;
    }
    let old = this.stage(f);
    f.hp -= much;
    f.hurt = 0.25;
    if !boss(f) { f.dx = dx * 6.0; f.dz = dz * 6.0; if f.act == "see" || strong && f.act == "wind" { f.act = ""; f.think = 0.5; } }
    else if this.area != 2 && old < 2 && f.hp * 3 <= f.most * (2 - old) {
        // A third of him is gone. He shakes you off, and it gets harder
        f.hp = f.most * (2 - old) / 3; f = act(f, "roar", 0.95); this.mark(f.x, f.z, this.body(f) + 1.5, 0.95, "stomp"); sound("roar"); shake(0.4);
    }
    this.foes[i] = f;
    if !shrug && !tough { sound("hit"); }
    if f.kind == "B" && !this.half && f.hp * 2 < f.most && f.hp > 0 { this.half = true; this.tell("half"); }
    if f.hp > 0 { return false; }
    this.foes.remove(i);
    let color = switch f.kind { "G" => "gloom", "s" => "spitter", "H" => "guard", "z" => "fizz", "i" => "glim", "M" => ["thorn", "spout", "bog"][min(this.area, 2)], _ => "king" };
    this.splash(f.x, f.z, color, if boss(f) { 50 } else { 14 });
    sound("pop");
    if f.kind == "B" {
        this.king = [limit(f.x, 3.5, 11.5), limit(f.z, 3.0, 7.5)];
        this.foes = []; this.balls = []; this.rings = []; this.marks = []; this.ending = true;
        sound("find"); this.tell("end");
        // (Told before, there's nothing to wait for)
        if !this.talking() { this.hush(); }
        return true;
    }
    if f.kind == "M" {
        if this.area == 2 && f.size > 1 {
            for side in [-0.7, 0.7] {
                let o = this.new_foe("M", if this.is_open(f.x + side, f.z, 0.4) { f.x + side } else { f.x }, f.z, (if f.size == 3 { 32 } else { 12 }) * (if this.night { 2 } else { 1 }));
                o.think = 0.6 + random() * 0.5 + (if side > 0.0 { 0.7 } else { 0.0 }); o.seen = true; o.size = f.size - 1;
                this.foes.push(o);
            }
            return true;
        }
        for o in this.foes { if boss(o) { return true; } }
        this.balls = []; this.rings = []; this.marks = [];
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

// A hit that does little or nothing sounds and looks like it
fn clank(f, dx, dz) { sound("block"); this.splash(f.x - dx * this.body(f), f.z - dz * this.body(f), "light", 7); }

// Something hits you, from a place. True when it reached you, whether or not the shield stopped it
fn hurt_me(much, x, z, can_block) {
    this.sent = false;
    if this.safe > 0.0 || this.won { return false; }
    if this.block && can_block {
        // Raised just before, it sends a ball back, knocks a goo away, and fills a star
        if this.guard <= 0.0 && (this.raised ?? 9.0) < 0.35 {
            this.sent = true; this.raised = 9.0;
            this.guard = 0.35;
            this.magic = min(this.magic + 1.0, 3.0);
            sound("perfect");
            this.splash(this.x, this.z, "gold", 18);
            rise("Perfect!", 0.5, 0.62, 0.085, "gold");
            return true;
        }
        // (Said plainly, and with no blinking, which is for being hurt)
        if this.guard <= 0.0 {
            this.guard = 0.35;
            sound("block");
            let far = max(distance(x, z, this.x, this.z), 0.01);
            this.splash(this.x + (x - this.x) / far * 0.7, this.z + (z - this.z) / far * 0.7, "light", 10);
            // It takes five hits, and then needs a rest
            this.wall = max(this.wall - 1.0, 0.0);
            if this.wall < 0.9 { this.shut = true; this.block = false; sound("crack"); rise("Shield worn out!", 0.5, 0.62, 0.07, "heart"); }
            else { rise("Blocked!", 0.5, 0.62, 0.07, "light"); }
        }
        return true;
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
    true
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
    this.block = !this.shut && (pressing("shield") || held("f") || demo() && this.guarding == true);
    if !this.block { this.wall = min(this.wall + seconds * 0.8, 5.0); if this.wall >= 2.0 { this.shut = false; } }
    if this.opened != () { this.opened[2] += seconds; if this.opened[2] > 2.2 { this.opened = (); } }
    this.raised = if this.block && !was { 0.0 } else { (this.raised ?? 9.0) + seconds };

    let push = this.steer();
    let dx = push[0];
    let dz = push[1];
    let much = distance(0, 0, dx, dz);
    let was_x = this.x; let was_z = this.z;
    this.going = if much > 0.05 { [dx / much, dz / much] } else { () };
    if much > 0.05 {
        if this.swing <= 0.0 { this.way = [dx / much, dz / much]; }
        let pace = setting("pace") * min(much, 1.0) / much * (if this.block { 0.45 } else { 1.0 }) * seconds;
        if this.is_open(this.x + dx * pace, this.z, 0.3) { this.x += dx * pace; }
        if this.is_open(this.x, this.z + dz * pace, 0.3) { this.z += dz * pace; }
    }
    // (How fast you're going, for those who aim at where you'll be)
    let k = min(seconds * 9.0, 1.0); this.pace = [this.pace[0] + ((this.x - was_x) / seconds - this.pace[0]) * k, this.pace[1] + ((this.z - was_z) / seconds - this.pace[1]) * k];
    // Nothing notices you in a new realm until you've been on your way for a moment.
    if much > 0.05 { this.calm = max(this.calm - seconds, 0.0); }
    this.touch_things();
    if !this.talking() && !this.busy() {
        this.find_rest(seconds);
        this.keep_gate();
        this.move_foes(seconds);
        if !this.talking() { this.move_marks(seconds); }
        if !this.talking() && !this.busy() { this.move_balls(seconds); }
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
            this.thank(gift); this.opened = [col_of(x), col_of(z), 0.0, gift];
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

fn col_of(x) { x.floor().to_int() }
fn thank(gift) {
    switch gift {
        "potion" => { this.potions += 1; this.say("A potion!"); }
        "heart" => { this.most += 1; this.hearts = this.most; this.say("One more heart!"); }
        _ => { this.blade += 1; this.say("A better sword!"); }
    }
}

/* ---- The foes ---- */

// What each does shows in `act`: "" on its way, "see" (it just noticed you), "wind" (about to strike), "go" (striking),
// "tired" (open to you), "dive", or "roar" (a guard's next trick begins). `t` is how long that lasts, and `aim` where to.
// A change to a foe here is made to a copy, so every one of these gives it back.

fn new_foe(kind, x, z, hp) {
    let id = this.next_id; this.next_id += 1;
    foe_with(#{ id: id, kind: kind, x: x, z: z, hp: hp, most: hp, seen: false, size: 3 })
}
// (Kept games and guides have foes from before some of this. A blow gives one an `act` before it has the rest, so that says nothing)
fn foe_with(f) {
    if f.close != () && f.act != () { return f; }
    let all = #{ hurt: 0.0, dx: 0.0, dz: 0.0, hop: 0.0, plan: 0, size: 3, act: "", t: 0.0, long: 1.0, think: 0.6 + random() * 0.8, aim: [0.0, 1.0], home: [f.x, f.z], close: 0.0, lost: 0.0, look: 0.0, step: (), face: 0.0, stun: 0.0, bounce: 0 };
    all += f; all
}
fn act(f, what, seconds) { f.act = what; f.t = seconds; f.long = seconds; f }

// Whether one can see the other, with no wall between them
fn sees(x, z, tx, tz) {
    let steps = (distance(x, z, tx, tz) / 0.45).ceiling().to_int();
    for i in 1..steps { let k = i * 1.0 / steps; let c = this.at(x + (tx - x) * k, z + (tz - z) * k); if c == "#" || c == "X" || c == "D" || c == "r" { return false; } }
    true
}

// How far a foe reaches out from its middle
fn body(f) { switch f.kind { "B" => 1.12, "M" => if this.area == 2 { 0.3 + f.size * 0.2 } else { 0.78 }, _ => 0.36 } }
// (Under water or in the air, nobody can be touched)
fn is_away(f) { f.act == "dive" || f.act == "air" }

// Somewhere on the ground that's about to be hit. It fills up while it can still be left
fn mark(x, z, size, seconds, kind) { this.marks.push(#{ x: x, z: z, size: size, t: 0.0, long: seconds, kind: kind }); }

fn move_foes(seconds) {
    let extra = []; let busy = 0;
    for f in this.foes { if !boss(f) && (f.act == "wind" || f.act == "go") { busy += 1; } }
    // How many may strike at the same time
    let most = 1 + (if this.area >= 2 { 1 } else { 0 }) + (if this.night { 1 } else { 0 });
    let i = 0;
    while i < this.foes.len() {
        let f = foe_with(this.foes[i]);
        let far = max(distance(f.x, f.z, this.x, this.z), 0.01);
        // (Whoever is asleep far away has nothing to do)
        if !f.seen && far > 9.5 && f.hurt <= 0.0 && abs(f.dx) + abs(f.dz) < 0.01 { this.foes[i] = f; i += 1; continue; }
        f.hurt = max(f.hurt - seconds, 0.0); f.t = max(f.t - seconds, 0.0); f.think -= seconds;
        let tx = (this.x - f.x) / far;
        let tz = (this.z - f.z) / far;
        if boss(f) {
            // (The guards wait until you're in their yard, and have their say first)
            if !f.seen && this.calm <= 0.0 && (if f.kind == "B" { this.z < 9.4 } else { this.z < 8.6 && far < 6.0 }) {
                f.seen = true; this.foes[i] = f;
                if !this.met { this.met = true; this.tell(if f.kind == "B" { "king" } else { "boss" + this.area }); return; }
            }
            if f.seen { let done = this.play_guard(f, far, tx, tz, seconds); f = done[0]; extra += done[1]; }
        } else {
            let was = f.act;
            f = this.play_small(f, far, tx, tz, seconds, busy < most);
            if was != "wind" && f.act == "wind" { busy += 1; }
            if f.gone == true { this.foes.remove(i); continue; }
        }
        this.foes[i] = f;
        i += 1;
    }
    this.foes += extra;
    this.keep_apart();
    this.move_rings(seconds);
}

// Nobody stands inside anybody: small goos make room for each other, and a guard pushes you out of his way
fn keep_apart() {
    for i in 0..this.foes.len() {
        let f = this.foes[i];
        if is_away(f) { continue; }
        if boss(f) {
            let far = max(distance(f.x, f.z, this.x, this.z), 0.01); let room = this.body(f) + 0.3;
            if far < room { let nx = f.x + (this.x - f.x) / far * room; let nz = f.z + (this.z - f.z) / far * room; if this.is_open(nx, this.z, 0.3) { this.x = nx; } if this.is_open(this.x, nz, 0.3) { this.z = nz; } }
        }
        for j in i + 1..this.foes.len() {
            let o = this.foes[j]; if is_away(o) { continue; }
            let far = distance(f.x, f.z, o.x, o.z); let room = this.body(f) + this.body(o);
            if far >= room || far < 0.01 { continue; }
            let px = (o.x - f.x) / far * (room - far) * 0.5; let pz = (o.z - f.z) / far * (room - far) * 0.5;
            if this.is_open(o.x + px, o.z + pz, 0.3) { o.x += px; o.z += pz; this.foes[j] = o; }
            if !boss(f) && this.is_open(f.x - px, f.z - pz, 0.3) { f.x -= px; f.z -= pz; this.foes[i] = f; }
        }
    }
}

// Moves a foe as far as it can walk, and tells whether anything stopped it
fn shift(f, dx, dz, half) {
    let hit = false;
    if abs(dx) > 0.00001 { if this.is_open(f.x + dx, f.z, half) { f.x += dx; } else { hit = true; } }
    if abs(dz) > 0.00001 { if this.is_open(f.x, f.z + dz, half) { f.z += dz; } else { hit = true; } }
    [f, hit]
}

// Which way to walk to a place: straight there, or from square to square around what's between
fn way_to(f, x, z, seconds) {
    let far = max(distance(f.x, f.z, x, z), 0.01);
    f.look -= seconds;
    if f.look <= 0.0 {
        f.look = 0.35 + random() * 0.15; f.step = ();
        if !this.sees(f.x, f.z, x, z) || !this.is_open(f.x + (x - f.x) / far * 0.7, f.z + (z - f.z) / far * 0.7, 0.3) {
            let rows = []; for line in this.map { let row = ""; for c in line { row += if stops(c) { "#" } else { "." }; } rows.push(row); }
            let from = [f.z.to_int(), f.x.to_int()];
            let way = route(rows, from, [z.to_int(), x.to_int()]);
            if way.len() > 0 { f.step = if way.len() > 1 && way[0] == from { way[1] } else { way[0] }; }
        }
    }
    if f.step != () { let sx = f.step[1] + 0.5 - f.x; let sz = f.step[0] + 0.5 - f.z; let long = distance(0, 0, sx, sz); if long > 0.12 { return [f, sx / long, sz / long]; } f.look = 0.0; }
    [f, (x - f.x) / far, (z - f.z) / far]
}

// The small ones. G circles you and leaps, s keeps away and spits where you're going, H hides behind a shield, z is about to
// burst, and i is a wisp that's never where it was
fn play_small(f, far, tx, tz, seconds, may) {
    // Knocked back, it can do nothing else
    let thrown = distance(0, 0, f.dx, f.dz);
    if thrown > 0.4 && f.act != "go" {
        let done = this.shift(f, f.dx * seconds, f.dz * seconds, 0.3); f = done[0];
        let slow = max(1.0 - 7.0 * seconds, 0.0); f.dx *= slow; f.dz *= slow;
        if f.act != "wind" && f.act != "tired" { return f; }
    }
    if !f.seen {
        // It strolls about its own corner until it sees you
        if far < 4.6 && this.calm <= 0.0 && this.sees(f.x, f.z, this.x, this.z) { return this.notice(f, 0.5); }
        if f.think <= 0.0 { f.think = 1.4 + random() * 2.0; let a = random() * 6.2832; f.aim = if random(3) == 0 { [0.0, 0.0] } else if distance(f.x, f.z, f.home[0], f.home[1]) > 1.4 { let d = distance(f.x, f.z, f.home[0], f.home[1]); [(f.home[0] - f.x) / d, (f.home[1] - f.z) / d] } else { [sin(a), cos(a)] }; }
        let slowly = 0.7 * seconds; let done = this.shift(f, f.aim[0] * slowly, f.aim[1] * slowly, 0.3); f = done[0];
        if f.aim != [0.0, 0.0] { f.hop += seconds * 3.0; }
        return f;
    }
    // Out of sight for long enough, you're forgotten
    let clear = far < 1.0 || this.sees(f.x, f.z, this.x, this.z);
    f.lost = if clear { 0.0 } else { f.lost + seconds };
    if far > 10.0 || f.lost > 5.0 { f.seen = false; f.lost = 0.0; f.act = ""; f.think = 0.5; return f; }
    if f.act == "see" { if f.t <= 0.0 { f.act = ""; } return f; }
    if f.act == "tired" {
        if f.t <= 0.0 { f.act = ""; f.think = max(f.think, 0.5); }
        return f;
    }
    let quick = 1.0 + this.area * 0.07 + (if this.night { 0.15 } else { 0.0 });
    let walk = [0.0, 0.0]; let side = if f.id % 2 == 0 { 1.0 } else { -1.0 };
    switch f.kind {
        "s" => {
            if f.act == "wind" {
                if f.t > 0.0 { return f; }
                // Where you'll be by the time it gets there
                let fly = 4.6 * quick; let lead = min(far / fly, 1.0) * 0.75;
                let x = this.x + this.pace[0] * lead - f.x; let z = this.z + this.pace[1] * lead - f.z; let base = atan(x, z);
                let wide = if this.night || this.area >= 3 { 1 } else { 0 };
                for k in -wide..wide + 1 { this.spit(f.x, f.z, base + k * 0.3, fly, 2.2); }
                sound("spit"); f = act(f, "tired", 0.55); f.think = 1.5 / quick; return f;
            }
            if f.think <= 0.0 && may && clear && far < 7.0 { return act(f, "wind", 0.5); }
            let run = if far < 3.0 { -2.1 } else if far > 5.4 { 1.8 } else { 0.0 };
            if run > 0.0 { let to = this.way_to(f, this.x, this.z, seconds); f = to[0]; walk = [to[1] * run, to[2] * run]; }
            else { walk = [tx * run - tz * side * 1.1, tz * run + tx * side * 1.1]; }
        }
        "z" => {
            if f.act == "wind" { if f.t <= 0.0 { f.gone = true; if f.flung == true { this.mark(f.x, f.z, 1.55, 0.0, "burst"); } } return f; }
            if far < 1.25 && clear { f = act(f, "wind", 0.85); this.mark(f.x, f.z, 1.55, 0.85, "burst"); sound("fuse"); return f; }
            let to = this.way_to(f, this.x, this.z, seconds); f = to[0]; walk = [to[1] * 2.9 * quick, to[2] * 2.9 * quick];
        }
        "i" => {
            if f.act == "dive" {
                if f.t > 0.0 { return f; }
                // It comes back at another side of you
                let best = ();
                for k in 0..8 { let a = random() * 6.2832; let x = this.x + sin(a) * 3.8; let z = this.z + cos(a) * 3.8; if this.is_open(x, z, 0.35) && this.sees(x, z, this.x, this.z) { best = [x, z]; break; } }
                if best != () { f.x = best[0]; f.z = best[1]; }
                f = act(f, "wind", 0.7); return f;
            }
            if f.act == "wind" {
                if f.t > 0.0 { return f; }
                this.balls.push(#{ mine: false, x: f.x, z: f.z, dx: tx * 2.7, dz: tz * 2.7, left: 3.4, hit: [], seeks: true });
                sound("magic"); f = act(f, "tired", 1.3); f.think = 0.5; return f;
            }
            if f.think <= 0.0 && may && far < 8.0 { sound("vanish"); return act(f, "dive", 0.5); }
            walk = [-tz * side * 0.8, tx * side * 0.8];
        }
        "H" => {
            if f.act == "wind" { if f.t <= 0.0 { f = act(f, "go", 0.34); sound("swing"); } return f; }
            if f.act == "go" {
                let done = this.shift(f, f.aim[0] * 6.6 * seconds, f.aim[1] * 6.6 * seconds, 0.3); f = done[0];
                if far < 0.95 && this.hurt_me(1, f.x, f.z, true) { f = act(f, "tired", 1.5); }
                if f.t <= 0.0 && f.act == "go" { f = act(f, "tired", 1.25); f.think = 1.0; }
                return f;
            }
            // It turns slowly, so somebody quick gets around it
            let want = atan(this.x - f.x, this.z - f.z); let off = turn_between(f.face, want); let much = 1.7 * quick * seconds;
            f.face += limit(off, -much, much);
            if far < 1.9 && abs(off) < 0.5 && f.think <= 0.0 && may { f.aim = [tx, tz]; return act(f, "wind", 0.6); }
            if far > 1.3 { let to = this.way_to(f, this.x, this.z, seconds); f = to[0]; walk = [to[1] * 1.5 * quick, to[2] * 1.5 * quick]; }
        }
        _ => {
            if f.act == "wind" {
                // (It has made up its mind a moment before it leaps, so a step to the side is enough)
                if f.t > 0.16 { f.aim = [tx, tz]; }
                if f.t <= 0.0 { f = act(f, "go", 0.36); sound("swing"); }
                return f;
            }
            if f.act == "go" {
                let done = this.shift(f, f.aim[0] * 8.4 * seconds, f.aim[1] * 8.4 * seconds, 0.3); f = done[0];
                if far < 0.78 && this.hurt_me(1, f.x, f.z, true) { f = act(f, "tired", 1.0); f.think = 1.4; if this.sent == true { this.sent = false; f.dx = -tx * 11.0; f.dz = -tz * 11.0; f.hurt = 0.25; } return f; }
                if done[1] { f = act(f, "tired", 1.2); f.think = 1.4; }
                else if f.t <= 0.0 { f = act(f, "tired", 0.75); f.think = 0.9 + random() * 0.6; }
                return f;
            }
            if far < 2.7 && clear && f.think <= 0.0 && may { f.aim = [tx, tz]; return act(f, "wind", 0.48 / quick); }
            if far > 2.4 || !clear { let to = this.way_to(f, this.x, this.z, seconds); f = to[0]; walk = [to[1] * 2.35 * quick, to[2] * 2.35 * quick]; }
            else { let back = if far < 1.7 { -1.2 } else { 0.0 }; walk = [tx * back - tz * side * 1.4, tz * back + tx * side * 1.4]; }
        }
    }
    let done = this.shift(f, walk[0] * seconds, walk[1] * seconds, 0.3); f = done[0];
    f.hop += seconds * distance(0, 0, walk[0], walk[1]) * 4.0;
    // Whoever is awake hurts to walk into
    if far < 0.62 && f.kind != "z" && f.hurt <= 0.0 { if this.hurt_me(1, f.x, f.z, true) { f = act(f, "tired", 0.8); if this.sent == true { this.sent = false; f.dx = -tx * 11.0; f.dz = -tz * 11.0; f.hurt = 0.25; } } }
    f
}
fn turn_between(from, to) { let d = (to - from) % 6.283185; if d > 3.141593 { d - 6.283185 } else if d < -3.141593 { d + 6.283185 } else { d } }

// One that sees you tells whoever is near it
fn notice(f, seconds) {
    f.seen = true; f.think = 0.3 + random() * 0.5;
    f.face = atan(this.x - f.x, this.z - f.z);
    sound("notice");
    if f.kind == "H" && this.told.contains("shield") == false { this.told.push("shield"); this.say("Get behind it, or whirl!"); }
    if f.kind == "z" && this.told.contains("fizz") == false { this.told.push("fizz"); this.say("It's about to burst. Bat it away!"); }
    if f.kind == "i" && this.told.contains("wisp") == false { this.told.push("wisp"); this.say("Your sword can cut its lights"); }
    for i in 0..this.foes.len() { let o = this.foes[i]; if o.id != f.id && !boss(o) && !o.seen && distance(o.x, o.z, f.x, f.z) < 3.2 { o = foe_with(o); o.seen = true; o.think = 0.8 + random() * 0.6; this.foes[i] = act(o, "see", 0.8); } }
    act(f, "see", seconds)
}

fn spit(x, z, angle, fast, left) { this.balls.push(#{ mine: false, x: x, z: z, dx: sin(angle) * fast, dz: cos(angle) * fast, left: left, hit: [] }); }

/* ---- The guards and the King ---- */

// How far along a guard is: 0 at first, 1 when a third of him is gone, and 2 for the last third
fn stage(f) { if f.hp * 3 > f.most * 2 { 0 } else if f.hp * 3 > f.most { 1 } else { 2 } }

fn play_guard(f, far, tx, tz, seconds) {
    if f.act == "roar" {
        // He shakes you off, and then something new begins
        if f.t <= 0.0 { f.act = ""; f.think = 0.5; f.plan = 0; f.close = 0.0; }
        return [f, []];
    }
    if f.act == "stomp" { if f.t <= 0.0 { f = act(f, "tired", 0.7); f.think = 0.7; } return [f, []]; }
    // Nobody stands beside a guard for nothing
    f.close = if far < this.body(f) + 1.25 && f.act == "" { f.close + seconds } else { max(f.close - seconds * 0.5, 0.0) };
    let small = f.kind == "M" && this.area == 2 && f.size < 3;
    if f.close > 0.7 && f.act == "" && !small { f.close = 0.0; f = act(f, "stomp", 0.62); this.mark(f.x, f.z, this.body(f) + 1.35, 0.62, "stomp"); sound("windup"); return [f, []]; }
    if f.act != "tired" && !is_away(f) && far < this.body(f) + 0.42 { if this.hurt_me(1, f.x, f.z, true) && this.sent == true { this.sent = false; f = act(f, "tired", 1.6); f.plan = 0; } }
    if f.kind == "B" { return this.play_king(f, far, tx, tz, seconds); }
    [switch this.area { 0 => this.play_thorn(f, far, tx, tz, seconds), 1 => this.play_spout(f, far, tx, tz, seconds), _ => this.play_bog(f, far, tx, tz, seconds) }, []]
}

// Thorn takes aim, runs until he hits something, and then he's dizzy. Later he runs again right away, once and then twice,
// and shakes branches out of the trees
fn play_thorn(f, far, tx, tz, seconds) {
    if f.act == "tired" { if f.t <= 0.0 { f.act = ""; f.think = 0.35; } return f; }
    if f.act == "go" {
        f.hop += seconds * 14.0;
        let nx = f.x + f.aim[0] * seconds * 7.9; let nz = f.z + f.aim[1] * seconds * 7.9;
        if this.is_open(nx, nz, 0.62) && f.t > 0.0 { f.x = nx; f.z = nz; return f; }
        shake(0.5); sound("boom"); this.splash(f.x, f.z, "light", 12); f.hop = 0.0;
        if this.stage(f) == 2 { for k in 0..4 { let a = random() * 6.2832; let out = if k == 0 { 0.0 } else { 1.0 + random() * 1.6 }; this.mark(limit(this.x + sin(a) * out, 1.6, 13.4), limit(this.z + cos(a) * out, 1.6, 8.4), 0.75, 0.9 + k * 0.12, "fall"); } }
        if f.bounce > 0 { f.bounce -= 1; f = act(f, "wind", 0.5); return f; }
        return act(f, "tired", 2.3);
    }
    if f.act == "wind" { if f.t > 0.22 { f.aim = [tx, tz]; } if f.t <= 0.0 { f = act(f, "go", 2.2); sound("swing"); } return f; }
    // He walks up to you for a moment before he aims
    f.aim = [tx, tz];
    if f.think <= 0.0 { f.bounce = this.stage(f); sound("windup"); return act(f, "wind", 1.0); }
    let done = this.shift(f, tx * 1.5 * seconds, tz * 1.5 * seconds, 0.62); f = done[0]; f.hop += seconds * 6.0;
    f
}

// Old Spout sprays, and after a few he dives and comes up near you with a wave. Later the pool spouts up under your feet, and
// he turns as he sprays. He's out of breath whenever he comes up
fn play_spout(f, far, tx, tz, seconds) {
    let stage = this.stage(f);
    if f.act == "tired" { if f.t <= 0.0 { f.act = ""; f.think = 0.3; } return f; }
    if f.act == "dive" {
        if stage > 0 && f.bounce > 0 && f.t < f.bounce * 0.42 { f.bounce -= 1; this.mark(this.x + this.pace[0] * 0.35, this.z + this.pace[1] * 0.35, 0.95, 0.75, "geyser"); }
        if f.t <= 0.0 { this.rings.push(#{ x: f.x, z: f.z, far: 0.8 }); sound("boom"); shake(0.3); f = act(f, "tired", 1.7); }
        return f;
    }
    if f.act == "wind" {
        if f.t > 0.0 { return f; }
        let base = atan(this.x + this.pace[0] * 0.5 - f.x, this.z + this.pace[1] * 0.5 - f.z);
        if stage == 2 { f.aim = [base - 1.4, base]; f.bounce = 9; return act(f, "go", 1.1); }
        let wide = 2 + stage; for k in -wide..wide + 1 { this.spit(f.x, f.z, base + k * 0.36, 4.4, 2.4); }
        sound("spit"); f.think = 0.8; f.act = ""; return f;
    }
    if f.act == "go" {
        // All the way round, one after the other
        if f.t < f.bounce * 0.12 { f.bounce -= 1; for k in 0..3 { this.spit(f.x, f.z, f.aim[0] + k * 2.0944 + f.bounce * 0.24, 4.2, 2.4); } sound("spit"); }
        if f.t <= 0.0 { f.act = ""; f.think = 0.8; }
        return f;
    }
    if f.think > 0.0 { return f; }
    f.plan += 1;
    if f.plan % 3 == 0 {
        f = act(f, "dive", 1.5); f.bounce = 1 + stage; sound("pop");
        // (Where he comes up is near you, but never under you)
        let best = 99.0; let from = [f.x, f.z];
        for p in this.area().spots { let d = distance(p[0], p[1], this.x, this.z); if d > 1.8 && d < best && distance(p[0], p[1], from[0], from[1]) > 1.0 { best = d; f.x = p[0]; f.z = p[1]; } }
        return f;
    }
    sound("windup"); act(f, "wind", 0.55)
}

// Bog hops to where you're going, and each piece he falls into does too, one after the other. The largest lands with a wave
fn play_bog(f, far, tx, tz, seconds) {
    if f.act == "tired" { if f.t <= 0.0 { f.act = ""; f.think = 0.15 + random() * 0.4; } return f; }
    if f.act == "air" {
        f.x += (f.aim[0] - f.x) * min(seconds / max(f.t, seconds), 1.0); f.z += (f.aim[1] - f.z) * min(seconds / max(f.t, seconds), 1.0);
        if f.t <= 0.0 { if f.size == 3 { this.rings.push(#{ x: f.x, z: f.z, far: 0.7 }); shake(0.3); sound("boom"); } else { sound("pop"); } f = act(f, "tired", 0.55 + f.size * 0.25); }
        return f;
    }
    if f.act == "wind" { if f.t <= 0.0 { f = act(f, "air", 0.6); sound("swing"); } return f; }
    if f.think > 0.0 { return f; }
    // (Two of them at most are up at once)
    let up = 0; for o in this.foes { if o.act == "air" || o.act == "wind" { up += 1; } }
    if up >= 2 { return f; }
    let to = this.landing(f, far, 3.2, 0.2 + f.size * 0.13); f.aim = to;
    this.mark(to[0], to[1], 0.35 + f.size * 0.27, 0.95, "land");
    act(f, "wind", 0.35)
}
// Where a leap at you ends, `most` away at the farthest, on open ground
fn landing(f, far, most, half) {
    let x = this.x + this.pace[0] * 0.45 - f.x; let z = this.z + this.pace[1] * 0.45 - f.z; let long = max(distance(0, 0, x, z), 0.01); let walk = min(long, most);
    for k in 0..5 { let part = walk * (1.0 - k * 0.22); let nx = f.x + x / long * part; let nz = f.z + z / long * part; if this.is_open(nx, nz, half) { return [nx, nz]; } }
    [f.x, f.z]
}

// The King's tricks, in turn: hop, spit, call for help, and rain, and then he's out of breath
fn play_king(f, far, tx, tz, seconds) {
    let more = []; let stage = this.stage(f);
    if f.act == "tired" { if f.t <= 0.0 { f.act = ""; f.think = 0.3; } return [f, more]; }
    if f.act == "air" {
        f.x += (f.aim[0] - f.x) * min(seconds / max(f.t, seconds), 1.0); f.z += (f.aim[1] - f.z) * min(seconds / max(f.t, seconds), 1.0);
        if f.t <= 0.0 { this.rings.push(#{ x: f.x, z: f.z, far: 0.9 }); shake(0.5); sound("boom"); f = act(f, "tired", 0.95 - stage * 0.1); }
        return [f, more];
    }
    if f.act == "wind" {
        if f.t > 0.0 { return [f, more]; }
        if f.next == "hop" { f = act(f, "air", 0.7); sound("swing"); return [f, more]; }
        // Two waves of them, the second through the gaps of the first
        let count = 8 + stage * 2; let half = 3.1416 / count;
        for i in 0..count { this.spit(f.x, f.z, i * 6.2832 / count + (if f.bounce % 2 == 0 { 0.0 } else { half }), 3.8, 2.6); }
        sound("spit"); f.bounce -= 1;
        if f.bounce > 0 { f = act(f, "wind", 0.55); } else { f.act = ""; f.think = 0.7; }
        return [f, more];
    }
    if f.think > 0.0 { return [f, more]; }
    let order = [["hop", "spit", "hop", "rest"], ["hop", "hop", "rain", "call", "spit", "rest"], ["hop", "hop", "hop", "rain", "spit", "hop", "call", "rest"]][stage];
    let what = order[f.plan % order.len()]; f.plan += 1;
    switch what {
        "hop" => { f.next = "hop"; let to = this.landing(f, far, 4.2, 0.9); f.aim = to; this.mark(to[0], to[1], 1.5, 1.08, "land"); f = act(f, "wind", 0.38); sound("windup"); }
        "spit" => { f.next = "spit"; f.bounce = 1 + min(stage, 1); f = act(f, "wind", 0.55); sound("windup"); }
        "rain" => { for k in 0..5 + stage * 2 { let a = k * 2.4; let out = if k == 0 { 0.0 } else { 0.9 + k * 0.42 }; this.mark(limit(this.x + sin(a) * out, 1.6, 13.4), limit(this.z + cos(a) * out, 1.6, 9.4), 0.8, 0.95 + k * 0.13, "fall"); } sound("windup"); f.think = 1.5; }
        "call" => {
            if this.foes.len() < 3 { for side in [-1.7, 1.7] { let o = this.new_foe(if side < 0.0 || stage < 2 { "G" } else { "z" }, limit(f.x + side, 1.6, 13.4), f.z, if side < 0.0 || stage < 2 { 4 } else { 1 }); o.seen = true; o.act = "see"; o.t = 0.8; if this.is_open(o.x, o.z, 0.3) { more.push(o); } } sound("notice"); }
            f.think = 0.9;
        }
        _ => { f = act(f, "tired", 2.0 - stage * 0.2); }
    }
    [f, more]
}

/* ---- What comes down, spreads, and flies ---- */

fn move_marks(seconds) {
    let i = 0;
    while i < this.marks.len() {
        let m = this.marks[i]; m.t += seconds;
        if m.t < m.long { this.marks[i] = m; i += 1; continue; }
        this.marks.remove(i);
        let color = switch m.kind { "burst" => "fizz", "geyser" => "water", "fall" => if this.area == 0 { "leaves" } else { "wave" }, _ => "light" };
        this.splash(m.x, m.z, color, if m.kind == "burst" { 26 } else { 14 });
        sound(if m.kind == "burst" { "pop" } else { "boom" });
        if m.kind != "fall" { shake(0.25); }
        if distance(m.x, m.z, this.x, this.z) < m.size + 0.12 { this.hurt_me(1, m.x, m.z, true); }
        // A fizzing goo that was batted away takes whoever it lands beside with it
        if m.kind == "burst" { let j = 0; while j < this.foes.len() { let o = this.foes[j]; if o.kind != "z" && distance(o.x, o.z, m.x, m.z) < m.size + this.body(o) && !is_away(o) { let far = max(distance(o.x, o.z, m.x, m.z), 0.01); if this.hurt_foe(j, 6, (o.x - m.x) / far * 1.5, (o.z - m.z) / far * 1.5, true) { continue; } } j += 1; } }
        if this.ending || this.down { return; }
    }
}

fn move_rings(seconds) {
    let i = 0;
    while i < this.rings.len() {
        let r = this.rings[i];
        r.far += seconds * 4.2;
        let far = distance(r.x, r.z, this.x, this.z);
        if abs(far - r.far) < 0.3 { this.hurt_me(1, r.x, r.z, true); }
        this.rings[i] = r;
        if r.far > 4.6 { this.rings.remove(i); continue; }
        i += 1;
    }
}

fn move_balls(seconds) {
    let i = 0;
    while i < this.balls.len() {
        let b = this.balls[i];
        if b.seeks == true {
            let long = max(distance(b.x, b.z, this.x, this.z), 0.01); let fast = distance(0, 0, b.dx, b.dz); let k = seconds * 1.7;
            b.dx += ((this.x - b.x) / long * fast - b.dx) * k; b.dz += ((this.z - b.z) / long * fast - b.dz) * k;
        }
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
                if !is_away(f) && !b.hit.contains(f.id) && distance(b.x, b.z, f.x, f.z) < (0.6 + this.girth(f) * 0.55) {
                    b.hit.push(f.id);
                    if this.hurt_foe(j, 2 + this.level / 2, b.dx / 9.0, b.dz / 9.0) { continue; }
                }
                j += 1;
            }
        } else if distance(b.x, b.z, this.x, this.z) < 0.5 {
            this.hurt_me(1, b.x, b.z, true); gone = true;
            if this.sent == true { this.sent = false; gone = false; b.mine = true; b.seeks = false; b.dx *= -2.2; b.dz *= -2.2; b.left = 2.0; }
        }
        if this.won || this.ending { return; }
        // (Whoever's beaten may have taken every ball along)
        if i >= this.balls.len() { return; }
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
    this.guarding = false; this.pause = 0.0; this.slow = 0.06;
}

// While a guard fights, the gate behind you is shut, so nobody can be beaten from outside his yard
fn keep_gate() {
    let g = this.area().gate; let fights = false;
    for f in this.foes { if boss(f) && f.seen { fights = true; } }
    let there = this.map[g[0]][g[1]]; let inside = this.z < g[0] - 0.45;
    if fights && inside && !this.down { if there == "." { this.map[g[0]][g[1]] = "Y"; sound("boom"); shake(0.2); } } else if there == "Y" { this.map[g[0]][g[1]] = "."; sound("find"); }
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
        for c in line { row += if "#~rCTtLFfXY".contains(c) || c == "D" && !this.has_key { "#" } else { "." }; }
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

// How bad a place is to stand: about to be hit, in somebody's way, or too close to one who's ready
fn risk(x, z) {
    let bad = 0.0;
    for m in this.marks { let near = m.size + 0.4 - distance(m.x, m.z, x, z); if near > 0.0 { bad += 7.0 + near * 3.0; } }
    for b in this.balls {
        if b.mine { continue; }
        for t in [0.15, 0.35, 0.6] { if distance(b.x + b.dx * t, b.z + b.dz * t, x, z) < 0.75 { bad += 4.0; break; } }
    }
    for f in this.foes {
        if !f.seen || f.act == () { continue; }
        let far = distance(f.x, f.z, x, z); let ax = x - f.x; let az = z - f.z;
        let runs = f.act == "wind" || f.act == "go" || f.act == "see" || f.act == "";
        if boss(f) {
            if f.act == "tired" || is_away(f) { continue; }
            if far < this.body(f) + 1.5 { bad += 5.0; }
            if this.area == 0 && f.act != "roar" { let ahead = ax * f.aim[0] + az * f.aim[1]; let off = abs(ax * f.aim[1] - az * f.aim[0]); if ahead > 0.0 && off < 1.25 { bad += if f.act == "go" { 9.0 } else { 5.0 }; } }
        } else if f.kind == "z" { if far < 1.9 { bad += 6.0; } }
        else if (f.act == "wind" || f.act == "go") && f.kind != "s" && f.kind != "i" { let ahead = ax * f.aim[0] + az * f.aim[1]; let off = abs(ax * f.aim[1] - az * f.aim[0]); if ahead > 0.0 && ahead < 3.6 && off < 0.95 { bad += 5.0; } }
        else if runs && far < 1.0 { bad += 3.0; }
    }
    bad
}

// It's asked at every frame, and plays as a thumb and three fingers would: out of harm's way first, then at whoever is open
fn next_press() {
    if this.talking() { this.demo_steer(0.0, 0.0); this.go_on(); return ["wait", 0.1]; }
    // (A realm is done: its card is seen for a moment, and then another game begins)
    if this.won || this.card == true { this.demo_steer(0.0, 0.0); this.pause += 0.1; return if this.pause < 3.5 { ["wait", 0.1] } else { "next" }; }
    if this.down { this.pause += 1.0; if this.pause < 4.0 { return ["wait", 1.0]; } this.pause = 0.0; this.get_up(); return ["wait", 0.5]; }
    if this.hearts <= 2 && this.potions > 0 { this.drink(); }
    let near = (); let far = 99.0;
    for f in this.foes { if f.act != () && !is_away(f) { let d = distance(f.x, f.z, this.x, this.z) - this.body(f); if d < far && (boss(f) || this.sees(this.x, this.z, f.x, f.z)) { far = d; near = f; } } }
    let to = this.demo_way(); let dx = 0.0; let dz = 0.0; let cut = false;
    if to != () {
        dx = to[1] + 0.5 - this.x; dz = to[0] + 0.5 - this.z;
        let c = this.map[to[0]][to[1]];
        cut = c == "o" || c == "L";
        if c == "T" && this.magic >= 1.0 && abs(dx) + abs(dz) < 2.0 { let long = max(distance(0, 0, dx, dz), 0.01); this.way = [dx / long, dz / long]; this.shoot_magic(); }
    }
    let strike = false; let fights = near != () && near.seen && (boss(near) || far < 4.5);
    if fights {
        let guard = boss(near); let ax = near.x - this.x; let az = near.z - this.z; let d = max(distance(0, 0, ax, az), 0.01);
        let open_now = near.act == "tired" || !guard && near.kind != "z" && near.act != "wind" && near.act != "go" || guard && this.area != 0 && near.act == "";
        // Up to one who's open, and a few steps away from one who isn't
        let want = if near.kind == "z" { 1.0 } else if open_now { 0.75 } else if guard { 3.0 } else { 2.0 };
        let step = far - want; dx = ax / d * step; dz = az / d * step;
        if near.kind == "H" && near.act != "tired" { dx += -az / d * 1.6; dz += ax / d * 1.6; }
        strike = far < 1.1 && (open_now || near.kind == "z");
        if guard && far > 1.2 && far < 5.0 && this.magic >= 1.0 && (this.area != 0 || near.act == "tired") { this.way = [ax / d, az / d]; this.shoot_magic(); }
        else if !guard && far > 1.3 && this.magic >= 2.0 { this.way = [ax / d, az / d]; this.shoot_magic(); }
    }
    // The best of nine ways to step
    let long = max(distance(0, 0, dx, dz), 0.01); let best = -this.risk(this.x, this.z) * 1.0; let on = [0.0, 0.0]; let pull = min(long, 1.0);
    let here = this.risk(this.x, this.z);
    if here < 0.1 && long > 0.12 && this.risk(this.x + dx / long * 0.7, this.z + dz / long * 0.7) < 0.1 { on = [dx / long * pull, dz / long * pull]; }
    else {
        for k in 0..8 {
            let a = k * 0.7854; let wx = sin(a); let wz = cos(a);
            if !this.is_open(this.x + wx * 0.45, this.z + wz * 0.45, 0.3) { continue; }
            let more = if this.is_open(this.x + wx * 1.1, this.z + wz * 1.1, 0.3) { 0.0 } else { 1.5 };
            let good = -this.risk(this.x + wx * 0.8, this.z + wz * 0.8) * 0.6 - this.risk(this.x + wx * 1.5, this.z + wz * 1.5) * 0.5 - more + (wx * dx + wz * dz) / long * 0.8;
            if good > best { best = good; on = [wx, wz]; }
        }
    }
    // The shield, for what can't be left in time
    let hit = false;
    for r in this.rings { let off = distance(r.x, r.z, this.x, this.z) - r.far; if off > -0.35 && off < 0.7 { hit = true; } }
    for b in this.balls { if !b.mine && distance(b.x + b.dx * 0.12, b.z + b.dz * 0.12, this.x, this.z) < 0.8 { hit = true; } }
    for m in this.marks { if m.long - m.t < 0.22 && distance(m.x, m.z, this.x, this.z) < m.size + 0.2 { hit = true; } }
    for f in this.foes { if f.act == "go" && distance(f.x, f.z, this.x, this.z) < this.body(f) + 1.1 { hit = true; } }
    this.guarding = hit;
    if !hit && (strike || cut) { this.swing_it(); }
    this.demo_steer(on[0], on[1]);
    ["wait", this.slow ?? 0.06]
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

// What a treasure or a drop looks like, made once each, leaning back to face the player. They're in shared/things.rhai
fn make_thing(what) {
    let name = "a " + what;
    if model(name) { switch what { "potion" => draw_potion("potion"), "heart" => draw_heart("heart"), "key" => draw_key("gold"), "sword 1" => draw_sword(1), "sword 3" => draw_sword(3), _ => draw_sword(2) } end_model(); }
    name
}
fn draw_thing(what, x, y, z, size, turn) { solid_model(this.make_thing(if what == "sword" { this.my_sword() } else { what }), #{ x: x, y: y, z: z, size: size, turn: turn, tilt: -48 }); }
fn my_sword() { "sword " + (if this.blade < 2 { 1 } else if this.blade < 4 { 2 } else { 3 }) }

// Your sword: at your side, or laid flat and sweeping through whatever's in front of you
fn draw_blade(turn, cut) {
    let swings = this.swing > 0.0; let a = (turn + (if swings { -cut * 0.95 } else { 78.0 })).to_radians(); let out = if swings { 0.86 } else { 0.52 };
    solid_model(this.make_thing(this.my_sword()), #{ x: this.x + sin(a) * out, y: if swings { 0.46 } else { 0.6 }, z: this.z + cos(a) * out, size: 0.98, turn: a * 57.29578, tilt: if swings { 84.0 } else { -16.0 } });
}

// A chest, and what comes up out of it
fn draw_loot(x, z, shut) {
    let mx = x + 0.5; let mz = z + 0.5; let o = this.opened; let now = o != () && o[0] == x && o[1] == z;
    if model("chest shut") { draw_chest(0, 0, 0, 0.92, 0.0, "chest", "gold"); draw_lock(0, 0.36, 0.33, 0.24); end_model(); }
    if model("chest open") { draw_chest(0, 0, 0, 0.92, 0.95, "chest", "gold"); draw_hoard(0, 0.3, 0, 0.72); end_model(); }
    if now && o[2] < 0.3 { draw_chest(mx, 0, mz, 0.92, o[2] / 0.3 * 0.95, "chest", "gold"); draw_hoard(mx, 0.3, mz, 0.72); }
    else { solid_model(if shut { "chest shut" } else { "chest open" }, #{ x: mx, y: 0, z: mz }); }
    if shut { let t = (this.time * 0.5 + x * 0.37) % 1.0; if t < 0.3 { solid_star(#{ x: mx + 0.26, y: 0.72, z: mz + 0.2, size: 0.24 * sin(t / 0.3 * 3.1416), d: 0.04, tilt: -40, roll: t * 200.0, color: "light", look: "glow" }); } }
    if now {
        let up = min(o[2] * 2.2, 1.0); up = 1.0 - (1.0 - up) * (1.0 - up); let small = limit((2.2 - o[2]) * 4.0, 0.0, 1.0);
        for k in 0..8 { let a = k * 0.7854 + this.time; solid_ball(#{ x: mx + sin(a) * 0.52, y: 0.7 + up * 0.62 + cos(a * 2.0) * 0.1, z: mz + cos(a) * 0.3, size: 0.09 * small, color: "gold", look: "glow" }); }
        this.draw_thing(o[3], mx, 0.62 + up * 0.75, mz + 0.1, 0.95 * small + 0.01, sin(o[2] * 3.0) * 30.0);
    }
}

// Where something is about to land: a ring, and a disc in it that grows until it fills the ring
fn draw_marks() {
    if model("rim") { for k in 0..28 { let a = k * 0.2244; solid_block(#{ x: sin(a), y: 0, z: cos(a), w: 0.17, h: 0.05, d: 0.07, turn: a * 57.29578, color: "danger", look: "glow" }); } end_model(); }
    for m in this.marks {
        let part = min(m.t / max(m.long, 0.01), 1.0);
        solid_model("rim", #{ x: m.x, y: 0.045, z: m.z, size: m.size });
        solid_can(#{ x: m.x, y: 0.03, z: m.z, w: m.size * 2.0 * part + 0.01, h: 0.03, color: fade("danger", 0.6) });
        if m.kind == "fall" && part > 0.35 {
            let y = (1.0 - (part - 0.35) / 0.65) * 7.0 + 0.4;
            if this.area == 0 { solid_ball(#{ x: m.x, y: y, z: m.z, w: 0.62, h: 0.8, color: "trunk" }); solid_can(#{ x: m.x, y: y + 0.26, z: m.z, w: 0.72, h: 0.26, top: 0.5, round: 0.08, color: "wall" }); }
            else { solid_ball(#{ x: m.x, y: y, z: m.z, size: 0.66, color: "wave", look: "jelly" }); solid_can(#{ x: m.x, y: y + 0.42, z: m.z, w: 0.44, h: 0.5, top: 0.02, color: "wave", look: "jelly" }); }
        }
        if m.kind == "geyser" { for k in 0..5 { let t = (this.time * 1.8 + k * 0.2) % 1.0; solid_ball(#{ x: m.x + sin(k * 2.3) * m.size * 0.55, y: t * 0.5 * part, z: m.z + cos(k * 2.3) * m.size * 0.55, size: 0.24 * (1.0 - t) * part + 0.02, color: "water", look: "jelly" }); } }
    }
}

// Stars around the head of one who's open to a hit
fn draw_dizzy(x, y, z, wide) { for k in 0..3 { let t = this.time * 4.0 + k * 2.094; solid_star(#{ x: x + sin(t) * wide, y: y, z: z + cos(t) * wide, size: 0.26, d: 0.08, color: "magic", look: "glow" }); } }

// The way somebody is about to run
fn draw_lane(x, z, aim, from, count, color) { let turn = atan(aim[0], aim[1]) * 57.29578; for k in 0..count { let far = from + k * 0.55; if !this.is_open(x + aim[0] * far, z + aim[1] * far, 0.05) { return; } for q in [-1, 1] { solid_block(#{ x: x + aim[0] * far + aim[1] * q * 0.14, y: 0.04, z: z + aim[1] * far - aim[0] * q * 0.14, w: 0.42, h: 0.04, d: 0.12, turn: turn + q * 40, color: fade(color, 0.85) }); } } }

fn draw_foe(f, turn) {
    let light = f.hurt > 0.12; let part = if f.act == "wind" { 1.0 - f.t / max(f.long, 0.01) } else { 0.0 };
    let mood = if f.act == "tired" { "dizzy" } else if f.hurt > 0.0 { "worried" } else if f.seen { "angry" } else { "sleepy" };
    if !f.seen { turn = atan(f.aim[0], f.aim[1]) * 57.29578; } else if f.act == "go" || f.act == "wind" && f.kind == "G" { turn = atan(f.aim[0], f.aim[1]) * 57.29578; }
    let y = abs(sin(f.hop)) * 0.16; let name = "f" + f.id;
    if f.kind == "G" {
        // It crouches, and leaps
        if f.act == "wind" { this.draw_lane(f.x, f.z, f.aim, 0.75, 4, "danger"); }
        let air = if f.act == "go" { sin(f.t / max(f.long, 0.01) * 3.1416) * 0.45 } else { y };
        solid_goo(#{ name: name, x: f.x, y: air, z: f.z, w: 0.78 + part * 0.2, h: 0.72 - part * 0.24, turn: turn, color: if light { "light" } else { "gloom" }, mood: mood, wears: ["horns", "spikes"] });
    } else if f.kind == "s" {
        // Its cheeks fill up
        solid_goo(#{ name: name, x: f.x, y: y, z: f.z, w: 0.76 + part * 0.32, h: 0.74 + part * 0.12, turn: turn, color: if light { "light" } else { "spitter" }, mood: if part > 0.0 { "surprised" } else { mood }, eyes: "one", wears: ["antennae"], marks: "spots", mark: "spit" });
        if part > 0.0 { solid_ball(#{ x: f.x + sin(turn.to_radians()) * 0.5, y: 0.42, z: f.z + cos(turn.to_radians()) * 0.5, size: 0.34 * part, color: "spit", look: "jelly" }); }
    } else if f.kind == "H" {
        let face = f.face * 57.29578; if !f.seen { face = turn; }
        if f.act == "wind" { this.draw_lane(f.x, f.z, f.aim, 0.9, 3, "danger"); }
        solid_goo(#{ name: name, x: f.x - sin(face.to_radians()) * part * 0.16, y: y * 0.5, z: f.z - cos(face.to_radians()) * part * 0.16, w: 0.86, h: 0.8, turn: face, color: if light { "light" } else { "guard" }, mood: mood, wears: ["helmet"] });
        if model("foe shield") {
            solid_can(#{ y: 0, w: 0.8, h: 0.09, tilt: 90, round: 0.03, color: "steel" }); solid_can(#{ z: 0.035, w: 0.66, h: 0.09, tilt: 90, round: 0.03, color: "king" });
            for q in [0, 90] { solid_block(#{ z: 0.09, w: 0.64, h: 0.09, d: 0.04, roll: q, round: 0.02, color: "steel" }); }
            solid_ball(#{ z: 0.1, w: 0.24, h: 0.24, d: 0.16, color: "gold" });
            for k in 0..8 { let a = k * 0.7854 + 0.39; solid_ball(#{ x: sin(a) * 0.35, y: cos(a) * 0.35, z: 0.05, size: 0.07, color: "gold" }); }
            end_model();
        }
        let r = (if f.act == "tired" { face + 80.0 } else { face }).to_radians(); let out = if f.act == "go" { 0.68 } else { 0.5 - part * 0.12 };
        solid_model("foe shield", #{ x: f.x + sin(r) * out, y: if f.act == "tired" { 0.24 } else { 0.42 }, z: f.z + cos(r) * out, turn: r * 57.29578, tilt: if f.act == "tired" { -35.0 } else { 0.0 } });
    } else if f.kind == "z" {
        // It swells, blinks faster and faster, and its fuse spits
        let beat = part > 0.0 && ((part * part * 9.0) % 1.0) > 0.5; let big = 0.6 + part * 0.36;
        solid_goo(#{ name: name, x: f.x, y: y + (if f.flung == true { sin(part * 3.1416) * 0.7 } else { 0.0 }), z: f.z, w: big, h: big, turn: turn, color: if light || beat { "light" } else { "fizz" }, mood: if part > 0.0 { "surprised" } else { mood } });
        solid_stalk(#{ x: f.x, y: y + big * 0.9, z: f.z, w: 0.07, h: 0.24, top: 0.7, lean_x: 0.08, color: "ink" });
        if f.seen { solid_star(#{ x: f.x + 0.08, y: y + big * 0.9 + 0.27, z: f.z, size: 0.24 + wave(17.0, f.id) * 0.07, d: 0.08, tilt: -40, roll: this.time * 400.0, color: "magic", look: "glow" }); }
    } else {
        // A wisp, which goes out like a candle
        let big = if f.act == "dive" { max(f.t / max(f.long, 0.01), 0.02) } else { 1.0 };
        solid_goo(#{ name: name, x: f.x, y: 0.22 + wave(2.2, f.id) * 0.06, z: f.z, w: 0.68 * big, h: 0.82 * big, foot: 0.3, turn: turn, color: if light { "light" } else { "wisp" }, clear: 0.55, glow: 0.7, mood: mood, eyes: "slits" });
        if part > 0.0 { solid_ball(#{ x: f.x, y: 1.25, z: f.z, size: 0.36 * part, color: "light", look: "glow" }); }
    }
    if f.act == "tired" && f.t > 0.2 { this.draw_dizzy(f.x, 0.98, f.z, 0.34); }
    if f.act == "see" { solid_stalk(#{ x: f.x, y: 1.16, z: f.z, w: 0.1, h: 0.34, top: 1.9, color: "magic", look: "glow" }); solid_ball(#{ x: f.x, y: 1.04, z: f.z, size: 0.13, color: "magic", look: "glow" }); }
}

fn draw_guard(f, turn) {
    let light = f.hurt > 0.12; let part = if f.act == "wind" || f.act == "stomp" || f.act == "roar" { 1.0 - f.t / max(f.long, 0.01) } else { 0.0 };
    let angry = if f.act == "tired" { "dizzy" } else if f.act == "roar" { "surprised" } else { "angry" };
    // Up on his toes before he stamps, and shaking as he roars
    let up = if f.act == "stomp" { sin(part * 3.1416) * 0.55 } else { 0.0 }; let shiver = if f.act == "roar" || f.act == "wind" { wave(40.0, 0.0) * 0.05 } else { 0.0 };
    let wide = if f.act == "wind" { 1.0 + part * 0.14 } else { 1.0 }; let high = if f.act == "wind" { 1.0 - part * 0.16 } else if f.act == "roar" { 1.12 } else { 1.0 };
    let lost = if f.act == "tired" && f.t > 0.25 { 1.0 } else { 0.0 };
    if f.kind == "B" {
        if f.act == "air" { up = sin(f.t / max(f.long, 0.01) * 3.1416) * 2.1; }
        solid_goo(#{ name: "king", x: f.x + shiver, y: up, z: f.z, w: 2.4 * wide, h: 2.0 * high, turn: turn, color: if light { "light" } else { "king" }, mood: angry, wears: ["crown", "cape"] });
        if lost > 0.0 { this.draw_dizzy(f.x, 2.5, f.z, 0.8); }
        return;
    }
    let color = if light { "light" } else { ["thorn", "spout", "bog"][min(this.area, 2)] };
    if this.area == 0 {
        if f.seen && (f.act == "go" || f.act == "wind") { turn = atan(f.aim[0], f.aim[1]) * 57.29578; }
        if f.act == "wind" { this.draw_lane(f.x, f.z, f.aim, 1.2, 12, "danger"); }
        solid_goo(#{ name: "guard", x: f.x + shiver, y: up + abs(sin(f.hop)) * 0.15, z: f.z, w: 1.6 * wide, h: 1.45 * high, turn: turn, color: color, mood: angry, wears: ["horns", "spikes"] });
        if lost > 0.0 { this.draw_dizzy(f.x, 1.75, f.z, 0.6); }
    } else if this.area == 1 {
        solid_can(#{ x: f.x, y: 0.015, z: f.z, w: 2.3 + wave(3.0, 0.0) * 0.1, h: 0.03, color: "water", look: "water", flow: this.time * 0.5 });
        if f.act == "dive" {
            if f.t > 1.25 { solid_goo(#{ name: "guard", x: f.x, y: -1.5 * (1.5 - f.t) * 4.0, z: f.z, w: 1.5, h: 1.6, turn: turn, color: color, eyes: "one", mood: "angry", wears: ["sprout"] }); }
            for k in 0..4 { let t = (this.time * 1.4 + k * 0.25) % 1.0; solid_ball(#{ x: f.x + sin(k * 2.3) * 0.6, y: t * 0.6, z: f.z + cos(k * 2.3) * 0.5, size: 0.2 * (1.0 - t) + 0.04, color: "light", look: "jelly" }); }
        } else {
            solid_goo(#{ name: "guard", x: f.x + shiver, y: up, z: f.z, w: 1.5 * wide, h: 1.6 * high, turn: if f.act == "go" { this.time * 420.0 } else { turn }, color: color, eyes: "one", mood: if f.act == "wind" { "surprised" } else { angry }, wears: ["sprout"], marks: "belly", mark: "light" });
            if f.act == "wind" { solid_ball(#{ x: f.x + sin(turn.to_radians()) * 0.9, y: 0.7, z: f.z + cos(turn.to_radians()) * 0.9, size: 0.6 * part, color: "spit", look: "jelly" }); }
        }
        if lost > 0.0 { this.draw_dizzy(f.x, 1.9, f.z, 0.6); }
    } else {
        let s = 0.5 + f.size * 0.36;
        if f.act == "air" { up = sin(f.t / max(f.long, 0.01) * 3.1416) * (0.7 + f.size * 0.25); }
        solid_goo(#{ name: "g" + f.id, x: f.x + shiver, y: up, z: f.z, w: s * wide, h: s * 0.9 * high, turn: turn, color: color, mood: angry, eyes: "slits", marks: "spots", mark: "moss", wears: if f.size == 3 { ["flowers"] } else { [] } });
        if lost > 0.0 { this.draw_dizzy(f.x, s + 0.3, f.z, s * 0.4); }
    }
}

fn theme() { #{ button_ink: "ink" } }
fn draw() {
    if this.color == () { this.begin_tale(); }
    this.catch_up();
    // (For the numbers on the buttons)
    this.n_potion = if this.talking() || this.busy() { "" } else { "" + this.potions };
    this.n_shield = if this.talking() || this.busy() { "" } else if this.shut { "-" } else { "" + (this.wall + 0.1).floor().to_int() };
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
                "X" | "Y" => for i in 0..4 {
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
                "C" | "c" => this.draw_loot(x, z, c == "C"),
                "K" => {
                    let y = 0.62 + sin(this.time * 3.0) * 0.08;
                    solid_can(#{ x: mx, y: 0.02, z: mz, w: 0.9 + wave(2.0, 0.0) * 0.08, h: 0.03, color: fade("magic", 0.6), look: "jelly" });
                    this.draw_thing("key", mx, y, mz, 0.95, this.time * 90.0);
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
    for d in this.drops { this.draw_thing("heart", d[0], 0.46 + sin(this.time * 4.0) * 0.06, d[1], 0.62, sin(this.time * 2.0) * 28.0); }
    this.draw_marks();

    for f in this.foes {
        let turn = atan(this.x - f.x, this.z - f.z) * 57.29578;
        if boss(f) { this.draw_guard(foe_with(f), turn); } else { this.draw_foe(foe_with(f), turn); }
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
        else if b.seeks == true { let p = wave(9.0, b.x) * 0.04; solid_ball(#{ x: b.x, y: 0.5, z: b.z, size: 0.3 + p, color: "light", look: "glow" }); solid_ball(#{ x: b.x, y: 0.5, z: b.z, size: 0.56 - p, color: fade("glim", 0.45), look: "jelly" }); }
        else { let fast = max(distance(0, 0, b.dx, b.dz), 0.1); solid_ball(#{ x: b.x, y: 0.42, z: b.z, w: 0.34, h: 0.34, d: 0.46, turn: atan(b.dx, b.dz) * 57.29578, color: "spit", look: "jelly" }); for k in 1..3 { solid_ball(#{ x: b.x - b.dx / fast * k * 0.3, y: 0.42, z: b.z - b.dz / fast * k * 0.3, size: 0.24 - k * 0.07, color: "spit", look: "jelly" }); } }
    }
    for r in this.rings {
        for i in 0..24 { let a = i * 0.2618; solid_ball(#{ x: r.x + sin(a) * r.far, y: 0.08, z: r.z + cos(a) * r.far, w: 0.6, h: 0.34, d: 0.6, color: "wave", look: "jelly" }); }
    }

    // You
    if this.safe <= 0.0 || this.down || (this.time * 12.0).to_int() % 2 == 0 {
        let turn = atan(this.way[0], this.way[1]) * 57.29578;
        let cut = if this.swing > 0.0 { (this.swing / 0.3 - 0.5) * 150.0 } else { 0.0 };
        solid_goo(#{ name: "hero", x: this.x, y: 0, z: this.z, w: 0.82, h: 0.84, turn: turn + cut, color: "hero", mood: if this.down { "dizzy" } else if this.won { "joy" } else if this.swing > 0.0 { "angry" } else { "happy" }, wears: if this.block { ["shield", "backpack"] } else { ["backpack"] } });
        if !this.block { this.draw_blade(turn, cut); }
        // The shield guards every side, so it shows all around, flashes as it stops something, and shrinks as it wears out
        if this.block { solid_ball(#{ x: this.x, y: 0.42, z: this.z, size: 0.95 + this.wall * 0.06 + this.guard * 0.5, color: fade(if this.guard > 0.0 { "light" } else { "hero" }, 0.3), look: "jelly" }); }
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
            let bog = f.kind == "M" && this.area == 2; let more = if this.night { 2 } else { 1 };
            left += f.hp + (if bog { [0, 0, 24, 112][f.size ?? 3] * more } else { 0 });
            whole = if !bog { f.most } else if this.night { (84 * (1.5 + this.level * 0.1)).to_int() + 224 } else { 196 };
        }
        if left > 0 {
            text(a.boss, 0.5, 0.21, 0.05, "light");
            rect(0.15, 0.24, 0.7, 0.04, 0.02, "shade");
            rect(0.157, 0.247, max(0.686 * left / whole, 0.026), 0.026, 0.012, if this.area == 3 { "king" } else { ["thorn", "spout", "bog"][min(this.area, 2)] });
            // Where he changes his tricks
            if this.area != 2 { for k in 1..3 { rect(0.157 + 0.686 * k / 3.0 - 0.003, 0.243, 0.006, 0.034, 0.003, "light"); } }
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
