// Goo Outpost. The lighthouse is at 0, 0. `sites` are where things are built, each with its `kind` (the lighthouse is "keep"),
// `level`, and what's been `paid`. `nodes` are the trees and rocks with how much is `left` in them. By day `clock` runs down, and
// by night `coming` are the red goos still to land and `foes` those that are here.
// The ten nights are in `content`: `foes` in the order they land (foe*3 for three, | for a pause), the `sides` they land on in
// degrees (0 is nearest to you, 90 the right), a `twist` (flood, fog, dark, or ship), and `post`, a fair outpost for that day,
// for whoever gets there without one of their own. After those, nights are put together from `later` and never end.
// `dawns` keeps the best outpost you've had on each morning, to go back to when the light goes out or from the map.

fn start(puzzle) {
    let game = #{ stars: [], reached: 1, dawns: [], talk: [], said: 0, told: [], quiet: 0.0, before: "day", won: 0, beaten: 0, time: 0.0, pan: 0.0 };
    game.build();
    game.new_day(1);
    game
}

fn build() {
    this.x = 0.0; this.z = 5.4; this.next_id = 1;
    this.sites = [#{ kind: "keep", x: 0.0, z: 1.9, level: 1, paid: [0, 0], load: 0.0 }];
    for i in 0..6 { let a = (i * 60 + 30) * 0.0174533; this.sites.push(#{ kind: "tower", x: round2(sin(a) * 4.3), z: round2(cos(a) * 4.3), level: 0, paid: [0, 0], load: 0.0 }); }
    this.sites.push(#{ kind: "hut", x: -2.7, z: 0.0, level: 0, paid: [0, 0], load: 0.0 });
    this.sites.push(#{ kind: "quarry", x: 2.7, z: 0.0, level: 0, paid: [0, 0], load: 0.0 });
    // Trees on two sides and rocks on the others
    this.nodes = [];
    for g in 0..4 {
        for k in 0..4 {
            let a = 0.6 + g * 1.5708 + (k % 2) * 0.24 + random() * 0.1;
            let out = 6.9 + (k / 2) * 1.35 + random() * 0.4;
            this.nodes.push(#{ kind: if g % 2 == 0 { "tree" } else { "rock" }, x: round2(sin(a) * out), z: round2(cos(a) * out), left: 8, back: 0.0, look: random(3) });
        }
    }
}

// A game kept from before the lighthouse: its day is where it's got to, and what was built stays
fn catch_up() {
    if this.stars != () { return; }
    let all = this.post > 1 || this.phase == "won";
    let day = if this.phase == "won" { 11 } else { this.day };
    this.stars = []; this.dawns = []; this.told = []; this.talk = []; this.said = 0; this.quiet = 0.0; this.before = "day"; this.won = 0; this.pan = 0.0;
    for i in 1..11 { if all || i < day { this.stars.push(1); } }
    this.reached = if all { 11 } else { day };
    this.keep_dawn(day);
    this.new_day(day);
    this.talk = content("tale").back + this.talk;
}

/* ---- The tale ---- */

fn tell(part) {
    let lines = content("tale")[part];
    // (Nobody says it again when you try a night again)
    if lines == () || this.told.contains(part) { return; }
    this.told.push(part);
    this.talk = lines; this.said = 0; this.quiet = 0.0;
}
fn talking() { this.talk != () && this.talk.len() > 0 }
// (A moment has to pass first, so that somebody busy playing doesn't tap the first line away)
fn go_on() { if this.said == 0 && this.quiet < 0.4 { return; } this.said += 1; sound("tap"); if this.said >= this.talk.len() { this.talk = []; } }

/* ---- Days and nights ---- */

fn new_day(n) {
    this.day = n; this.phase = "day"; this.wait = 0.0; this.night = 0.0; this.pan = 0.0;
    this.stick = (); this.pull = [0.0, 0.0]; this.dizzy = 0.0; this.work = 0.0; this.fire = 0.0; this.stood = 0.0; this.way = 0.0;
    this.foes = []; this.shots = []; this.coming = [];
    this.x = 0.0; this.z = 5.4;
    // The outpost as it was that morning. Whatever was cut has come back.
    let d = this.dawn_of(n);
    for i in 0..this.sites.len() { this.sites[i].level = d.levels[i]; this.sites[i].paid = [0, 0]; this.sites[i].load = 0.0; }
    for i in 0..this.nodes.len() { this.nodes[i].left = 8; this.nodes[i].back = 0.0; }
    this.wood = d.wood; this.stone = d.stone;
    this.tonight = a_night(n);
    this.clock = this.tonight.day;
    this.hp = this.full();
    this.tell("night" + n);
}

fn dawn_of(n) {
    if this.dawns.len() >= n && this.dawns[n - 1] != () { return this.dawns[n - 1]; }
    let made = content("nights");
    #{ levels: if n <= made.len() { made[n - 1].post } else { [5, 3, 3, 3, 3, 3, 3, 3, 3] }, wood: 0, stone: 0 }
}

// What an outpost has cost in all, to tell the better of two
fn worth(d) {
    let all = d.wood + d.stone;
    let kinds = ["keep", "tower", "tower", "tower", "tower", "tower", "tower", "hut", "quarry"];
    for i in 0..9 { for l in (if i == 0 { 1 } else { 0 })..d.levels[i] { let c = cost(#{ kind: kinds[i], level: l }); all += c[0] + c[1]; } }
    all
}

// Keeps what's built now for a morning, unless you've had a better outpost there. What's half paid goes back to the store.
fn keep_dawn(n) {
    let d = #{ levels: [], wood: this.wood, stone: this.stone };
    for s in this.sites { d.levels.push(s.level); d.wood += s.paid[0]; d.stone += s.paid[1]; }
    while this.dawns.len() < n { this.dawns.push(()); }
    let was = this.dawns[n - 1];
    if was == () || worth(d) > worth(was) { this.dawns[n - 1] = d; }
}

// Who comes, when, and on which side
fn wave_of(words, gap, sides, long) {
    let wave = [];
    let at = 0.4;
    let i = 0;
    loop {
        for word in words.split(" ") {
            if word == "|" { at += 4.0; continue; }
            let parts = word.split("*");
            for k in 0..if parts.len() > 1 { parse_int(parts[1]) } else { 1 } { wave.push(#{ kind: parts[0], at: at, side: sides[i % sides.len()] }); at += gap; i += 1; }
        }
        if at >= long { break; }
    }
    wave
}

fn a_night(n) {
    let made = content("nights");
    if n <= made.len() {
        let one = made[n - 1];
        let long = if one.lasts == () { 0.0 } else { one.lasts * 1.0 };
        return #{ name: one.name, twist: if one.twist == () { "" } else { one.twist }, sides: one.sides, lasts: long, day: if one.day == () { setting("day") * 1.0 } else { one.day * 1.0 }, wave: wave_of(one.foes, one.gap * 1.0, one.sides, long) };
    }
    let far = n - made.len();
    let kinds = content("later");
    let one = kinds[(far - 1) % kinds.len()];
    let sides = [];
    let first = random(8);
    for i in 0..min(2 + far / 5, 4) { sides.push((first + i * 3) % 8 * 45); }
    let words = one.foes.split(" ");
    let some = "";
    for i in 0..min(18 + far * 2, 44) { some += (if i > 0 { " " } else { "" }) + words[i % words.len()]; }
    if far % 5 == 0 { some += " snuff"; }
    #{ name: one.name, twist: if one.twist == () { "" } else { one.twist }, sides: sides, lasts: 0.0, day: if one.twist == "dark" { 18.0 } else { setting("day") * 1.0 }, wave: wave_of(some, max(1.0 - far * 0.03, 0.55), sides, 0.0) }
}

fn round2(n) { (n * 100.0).round() / 100.0 }

fn cost(site) {
    let l = site.level;
    if l >= most(site.kind) { return (); }
    switch site.kind {
        "keep" => [10 + l * 12, 14 + l * 16],
        "tower" => [[10, 0], [12, 10], [20, 22], [32, 38]][l],
        "hut" => [[14, 0], [18, 10], [26, 22]][l],
        _ => [[16, 4], [22, 12], [30, 26]][l]
    }
}
fn most(kind) { switch kind { "keep" => 5, "tower" => 4, _ => 3 } }
fn full() { 14 + this.sites[0].level * 8 }
fn named(kind) { switch kind { "keep" => "Lighthouse", "tower" => "Tower", "hut" => "Lumber hut", _ => "Quarry" } }

/* ---- Steering ---- */

fn playing() { (this.phase == "day" || this.phase == "night") && !this.talking() }

fn on_press(x, y) { if this.talking() { this.go_on(); return true; } if !this.playing() { return false; } this.stick = [x, y]; this.pull = [0.0, 0.0]; true }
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

fn stops() { map_places(10, 0.2, 0.42, 0.6, 0.8) }

fn spots() {
    this.catch_up();
    if this.talking() { return [#{ id: "skip", x: 0.75, y: 1.43, w: 0.21, h: 0.09, label: "Skip this part of the story" }]; }
    if this.phase == "map" {
        let all = [];
        let places = stops();
        for i in 0..min(this.reached, 10) { all.push(#{ id: "stop" + (i + 1), x: places[i][0] - 0.07, y: places[i][1] - 0.07, w: 0.14, h: 0.14, label: "Night " + (i + 1) + ", " + content("nights")[i].name + (if i < this.stars.len() { ", " + this.stars[i] + " of 3 stars" } else { "" }) }); }
        if this.reached > 10 { all.push(#{ id: "far", x: 0.51, y: 1.38, w: 0.45, h: 0.12, label: "Night " + this.reached + ", after the ship" }); }
        all.push(#{ id: "close", x: 0.04, y: 1.38, w: 0.43, h: 0.12, label: "Back to night " + this.day });
        return all;
    }
    let map = #{ id: "map", x: 0.03, y: 0.215, w: 0.12, h: 0.12, label: "Map of nights" };
    if this.phase == "day" { return [#{ id: "defend", x: 0.32, y: 1.4, w: 0.36, h: 0.115, label: "Defend now" }, map]; }
    if this.phase == "night" || this.wait > 0.0 { return []; }
    [#{ id: "on", x: 0.2, y: 0.96, w: 0.6, h: 0.13, label: if this.phase == "won" { "Day " + (this.day + 1) } else { "Try this day again" } }, map]
}

fn on_key(key) {
    if this.talking() {
        if key == " " || key == "Enter" { this.go_on(); return true; }
        if key == "r" || key == "Escape" { return this.on_spot("skip"); }
        return false;
    }
    if this.phase == "map" { if key == "m" || key == "Escape" { return this.on_spot("close"); } return false; }
    if key == "m" && this.phase != "night" && this.wait <= 0.0 { return this.on_spot("map"); }
    if key == " " && this.phase == "day" { return this.on_spot("defend"); }
    if key == " " && this.phase != "night" && this.wait <= 0.0 { return this.on_spot("on"); }
    false
}

fn morning_comes(n) { this.new_day(n); sound("dawn"); if !this.talking() { this.say_day(); } }
fn say_day() { rise("Day " + this.day, 0.5, 0.42, 0.11, "light"); }

fn on_spot(id) {
    if id == "skip" { this.talk = []; sound("tap"); return true; }
    if this.talking() { return false; }
    if id == "defend" {
        let more = (this.clock / 3.0).floor().to_int();
        if more > 0 { this.wood += more; if this.tonight.twist != "flood" { this.stone += more / 2; } rise("+" + more + " wood", 0.5, 1.3, 0.06, "light"); }
        this.dusk();
        return true;
    }
    sound("tap");
    if id == "map" { this.before = this.phase; this.phase = "map"; this.stick = (); this.pull = [0.0, 0.0]; return true; }
    if this.phase == "map" {
        if id == "close" { this.phase = this.before; return true; }
        let n = if id == "far" { this.reached } else if id.starts_with("stop") { parse_int(id.sub_string(4)) } else { 0 };
        if n < 1 || n > this.reached { return false; }
        this.morning_comes(n);
        return "fresh";
    }
    this.morning_comes(if this.phase == "won" { this.day + 1 } else { this.day });
    "fresh"
}

fn dusk() { this.phase = "night"; this.coming = this.tonight.wave; this.night = 0.0; sound("night"); rise(this.tonight.name, 0.5, 0.42, 0.085, "light"); }

/* ---- Each moment ---- */

fn on_frame(seconds) {
    seconds = min(seconds, 0.05);
    this.catch_up();
    this.time += seconds;
    // (The view goes out to sea for the ship)
    let sea = this.phase == "won" && this.day == 10;
    this.pan = limit(this.pan + (if sea { seconds } else { -seconds }) * 0.8, 0.0, 1.0);
    if this.talking() { this.quiet += seconds; return true; }
    this.wait = max(this.wait - seconds, 0.0);
    if !this.playing() { return true; }
    this.walk(seconds);
    this.gather(seconds);
    this.pay(seconds);
    this.huts(seconds);
    this.fly(seconds);
    if this.phase == "day" {
        this.clock -= seconds;
        if this.clock <= 0.0 { this.dusk(); }
    } else {
        this.night += seconds;
        while this.coming.len() > 0 && this.coming[0].at <= this.night && this.foes.len() < 40 { this.arrive(this.coming[0]); this.coming.remove(0); }
        this.march(seconds);
        this.guard(seconds);
        let long = this.tonight.lasts;
        if this.phase == "night" && if long > 0.0 { this.night >= long } else { this.coming.len() == 0 && this.foes.len() == 0 } { this.held(); }
    }
    true
}

// The night's over and the light still shines
fn held() {
    this.look();
    for f in this.foes { let at = on_screen(f.x, 0.5, f.z); if at != () { burst(at.x, at.y, f.kind, 10); } }
    this.foes = []; this.shots = []; this.coming = [];
    this.phase = "won"; this.wait = 0.8; this.stick = (); this.pull = [0.0, 0.0];
    let part = this.hp * 1.0 / this.full();
    this.won = if part >= 0.8 { 3 } else if part >= 0.4 { 2 } else { 1 };
    if this.day <= 10 {
        while this.stars.len() < this.day { this.stars.push(0); }
        this.stars[this.day - 1] = max(this.stars[this.day - 1], this.won);
    }
    this.reached = max(this.reached, this.day + 1);
    this.keep_dawn(this.day + 1);
    this.tell("held" + this.day);
    sound("win");
    for k in 0..4 { burst(0.2 + k * 0.2, 0.4, ["hero", "gold", "flag", "good"][k], 24); }
}

fn walk(seconds) {
    this.dizzy = max(this.dizzy - seconds, 0.0);
    this.stood += seconds;
    if this.dizzy > 0.0 { return; }
    let dx = this.pull[0];
    let dz = this.pull[1];
    if held("ArrowLeft") || held("a") { dx -= 1.0; }
    if held("ArrowRight") || held("d") { dx += 1.0; }
    if held("ArrowUp") || held("w") { dz -= 1.0; }
    if held("ArrowDown") || held("s") { dz += 1.0; }
    let far = distance(0, 0, dx, dz);
    if far < 0.15 { return; }
    if far > 1.0 { dx /= far; dz /= far; }
    this.stood = 0.0;
    this.way = atan(dx, dz).to_degrees();
    let x = this.x + dx * 4.0 * seconds;
    let z = this.z + dz * 4.0 * seconds;
    let out = distance(x, z, 0.0, 0.0);
    if out > 9.6 { x *= 9.6 / out; z *= 9.6 / out; }
    // Around the keep and the towers
    if distance(x, z, 0.0, 0.0) < 1.3 { let d = max(distance(x, z, 0.0, 0.0), 0.05); x *= 1.3 / d; z *= 1.3 / d; }
    this.x = x; this.z = z;
}

fn gather(seconds) {
    this.work = max(this.work - seconds, 0.0);
    for i in 0..this.nodes.len() {
        let n = this.nodes[i];
        if n.left == 0 { if n.back < this.time { this.nodes[i].left = 8; } continue; }
        if (n.kind == "rock" && this.tonight.twist == "flood") || this.work > 0.0 || this.dizzy > 0.0 || abs(n.x - this.x) > 1.5 || distance(n.x, n.z, this.x, this.z) > 1.45 { continue; }
        this.work = 0.3;
        this.nodes[i].left -= 1;
        if n.left == 1 { this.nodes[i].back = this.time + 16.0; }
        if n.kind == "tree" { this.wood += 1; sound("chop"); } else { this.stone += 1; sound("mine"); }
        this.look();
        let at = on_screen(n.x, 1.0, n.z);
        if at != () { burst(at.x, at.y, if n.kind == "tree" { "leaves" } else { "rock2" }, 6); rise("+1", at.x, at.y - 0.05, 0.045, "light"); }
    }
}

// The site you stand by, or -1
fn beside() { for i in 0..this.sites.len() { let s = this.sites[i]; let p = ring_of(s); if distance(p[0], p[1], this.x, this.z) < 0.85 { return i; } } -1 }

// The ring to stand on is on the outer side of a tower, and in front of the others
fn ring_of(s) { switch s.kind { "keep" => [0.0, 2.3], "tower" => [s.x * 0.76, s.z * 0.76], _ => [s.x, s.z + 1.15] } }

fn pay(seconds) {
    let i = this.beside();
    if i < 0 || this.stood < 0.2 || this.dizzy > 0.0 { return; }
    let s = this.sites[i];
    let c = cost(s);
    if c == () { return; }
    let a = c[0] - s.paid[0];
    let b = c[1] - s.paid[1];
    if a > 0 && this.wood > 0 { this.wood -= 1; this.sites[i].paid[0] += 1; a -= 1; sound("pay"); }
    if b > 0 && this.stone > 0 { this.stone -= 1; this.sites[i].paid[1] += 1; b -= 1; sound("pay"); }
    if a > 0 || b > 0 { return; }
    this.sites[i].level += 1;
    this.sites[i].paid = [0, 0];
    this.stood = -0.6;
    if s.kind == "keep" { this.hp += 8; }
    sound("build");
    this.look();
    let at = on_screen(s.x, 1.0, if s.kind == "keep" { 0.0 } else { s.z });
    if at != () { burst(at.x, at.y, "gold", 26); rise(if s.level == 0 { "Built!" } else { "Level " + (s.level + 1) }, limit(at.x, 0.2, 0.8), at.y - 0.12, 0.07, "gold"); }
}

fn huts(seconds) {
    for i in 7..9 {
        let s = this.sites[i];
        if s.level == 0 || (i == 8 && this.tonight.twist == "flood") { continue; }
        this.sites[i].load += seconds * (0.14 + s.level * 0.16);
        if this.sites[i].load >= 1.0 { this.sites[i].load -= 1.0; if s.kind == "hut" { this.wood += 1; } else { this.stone += 1; } }
    }
}

fn arrive(c) {
    let a = (c.side + random() * 24.0 - 12.0) * 0.0174533;
    let hp = (2.0 + min(this.day, 10) * 0.75 + max(this.day - 10, 0) * 0.35) * (switch c.kind { "quick" => 0.7, "thief" => 1.3, "big" => 3.0, "snuff" => 11.0, _ => 1.0 });
    this.foes.push(#{ id: this.next_id, kind: c.kind, x: sin(a) * 13.0, z: cos(a) * 13.0, hp: hp, most: hp, hurt: 0.0, hit: 0.6, shield: if c.kind == "shell" { 2 } else { 0 }, called: false });
    this.next_id += 1;
}

fn pace(kind) { switch kind { "quick" => 1.75, "thief" => 1.6, "big" => 0.85, "shell" => 0.95, "snuff" => 0.7, _ => 1.15 } }
fn wide(kind) { switch kind { "quick" => 0.62, "thief" => 0.74, "big" => 1.15, "shell" => 0.95, "snuff" => 1.75, _ => 0.8 } }

// A thief goes to the nearer of the two stores, fills a sack, and runs back to the boats. Gives whether it got away.
fn steal(i, seconds) {
    let f = this.foes[i];
    let by = pace(f.kind) * seconds;
    if f.loot == () {
        let to = if f.x < 0.0 { -2.7 } else { 2.7 };
        let far = distance(f.x, f.z, to, 0.0);
        if far > 1.2 { this.foes[i].x += (to - f.x) / far * by; this.foes[i].z -= f.z / far * by; return false; }
        let took = [min(this.wood, 12), min(this.stone, 8)];
        this.wood -= took[0]; this.stone -= took[1];
        this.foes[i].loot = took;
        sound("hurt");
        this.say_at(f, "Stolen!", "bad");
        return false;
    }
    let out = max(distance(f.x, f.z, 0.0, 0.0), 0.1);
    this.foes[i].x += f.x / out * by; this.foes[i].z += f.z / out * by;
    out > 13.0
}

fn say_at(f, words, color) { this.look(); let at = on_screen(f.x, 1.0, f.z); if at != () { rise(words, limit(at.x, 0.2, 0.8), limit(at.y, 0.3, 1.3), 0.06, color); } }

fn march(seconds) {
    let i = 0;
    while i < this.foes.len() {
        let f = this.foes[i];
        let out = distance(f.x, f.z, 0.0, 0.0);
        this.foes[i].hurt = max(f.hurt - seconds, 0.0);
        let stop = 1.45 + wide(f.kind) * 0.4;
        if f.kind == "thief" {
            if this.steal(i, seconds) { this.foes.remove(i); continue; }
        } else if out > stop {
            let by = pace(f.kind) * seconds / out;
            // They spread out around the keep as they get close
            let turn = if out < 4.0 { (if f.id % 2 == 0 { 0.35 } else { -0.35 }) * seconds } else { 0.0 };
            this.foes[i].x += -f.x * by + f.z * turn;
            this.foes[i].z += -f.z * by - f.x * turn;
        } else {
            this.foes[i].hit -= seconds;
            if this.foes[i].hit <= 0.0 {
                this.foes[i].hit = 1.1;
                this.hp -= switch f.kind { "big" => 3, "snuff" => 6, _ => 1 };
                sound("hurt"); shake(0.35);
                if this.hp <= 0 { this.hp = 0; this.phase = "lost"; this.wait = 1.0; this.stick = (); this.pull = [0.0, 0.0]; sound("lose"); return; }
            }
        }
        if this.dizzy <= 0.0 && distance(f.x, f.z, this.x, this.z) < 0.4 + wide(f.kind) * 0.45 { this.dizzy = 1.3; sound("hurt"); let d = max(distance(this.x, this.z, f.x, f.z), 0.1); this.x += (this.x - f.x) / d * 1.1; this.z += (this.z - f.z) / d * 1.1; }
        i += 1;
    }
}

fn closest(x, z, reach) {
    let best = reach;
    let found = ();
    for f in this.foes { if abs(f.x - x) > best { continue; } let far = distance(f.x, f.z, x, z); if far < best { best = far; found = f; } }
    found
}

fn shoot(x, y, z, f, power, mine) { if this.shots.len() > 40 { return; } let far = max(distance(x, z, f.x, f.z), 0.1); this.shots.push(#{ x: x, y: y, z: z, to: f.id, power: power, mine: mine }); sound("shoot"); }

// In fog a tower sees far only while your lantern is near it
fn sees(s) { this.tonight.twist != "fog" || distance(s.x, s.z, this.x, this.z) < 3.4 }

fn guard(seconds) {
    this.fire = max(this.fire - seconds, 0.0);
    if this.fire <= 0.0 && this.dizzy <= 0.0 { let f = this.closest(this.x, this.z, 4.6); if f != () { this.fire = 0.6; this.way = atan(f.x - this.x, f.z - this.z).to_degrees(); this.shoot(this.x, 0.5, this.z, f, 0.8 + this.sites[0].level * 0.4, true); } }
    for i in 1..7 {
        let s = this.sites[i];
        if s.level == 0 { continue; }
        this.sites[i].load = max(s.load - seconds, 0.0);
        if this.sites[i].load > 0.0 { continue; }
        let f = this.closest(s.x, s.z, if this.sees(s) { 4.6 + s.level * 0.5 } else { 2.4 });
        if f != () { this.sites[i].load = 1.05 - s.level * 0.11; this.shoot(s.x, 1.6 + s.level * 0.12, s.z, f, 0.5 + s.level * 0.7, false); }
    }
}

// Shots follow whoever they were meant for
fn fly(seconds) {
    let i = 0;
    while i < this.shots.len() {
        let s = this.shots[i];
        let k = -1;
        for j in 0..this.foes.len() { if this.foes[j].id == s.to { k = j; break; } }
        if k < 0 { this.shots.remove(i); continue; }
        let f = this.foes[k];
        let far = distance(s.x, s.z, f.x, f.z);
        let by = 13.0 * seconds;
        if far <= by + 0.25 {
            this.shots.remove(i);
            let power = s.power;
            // Only your own shots break a shield. A tower's hardly scratch who's behind it.
            if f.shield > 0 {
                if s.mine { power = 0.0; this.foes[k].shield -= 1; sound("clang"); if f.shield == 1 { this.say_at(f, "Broken!", "gold"); } } else { power *= 0.12; }
            }
            this.foes[k].hp -= power;
            this.foes[k].hurt = 0.14;
            // The captain calls for help once he's half beaten
            if f.kind == "snuff" && !f.called && this.foes[k].hp < f.most / 2.0 {
                this.foes[k].called = true;
                for q in 0..3 { this.coming.insert(0, #{ kind: "quick", at: 0.0, side: this.tonight.sides[0] + q * 120 }); }
                sound("night"); this.say_at(f, "Help me!", "light");
            }
            if this.foes[k].hp <= 0.0 {
                this.foes.remove(k);
                this.beaten += 1;
                sound("pop");
                if f.loot != () && f.loot[0] + f.loot[1] > 0 { this.wood += f.loot[0]; this.stone += f.loot[1]; this.say_at(f, "Got it back!", "gold"); }
                if f.kind == "snuff" { this.say_at(f, "He ran off!", "gold"); }
                this.look();
                let at = on_screen(f.x, 0.5, f.z);
                if at != () { burst(at.x, at.y, f.kind, if f.kind == "snuff" { 50 } else { 14 }); }
            }
            continue;
        }
        this.shots[i].x += (f.x - s.x) / far * by;
        this.shots[i].z += (f.z - s.z) / far * by;
        this.shots[i].y += (0.45 - s.y) * min(by / far, 1.0);
        i += 1;
    }
}

fn finished() { false }
fn status() { if this.phase == "map" { return "Map of nights"; } (if this.phase == "night" { "Night " } else { "Day " }) + this.day + ", " + this.tonight.name + ". " + this.wood + " wood, " + this.stone + " stone, lighthouse " + this.hp + " of " + this.full() }

/* ---- Drawing ---- */

fn look() { let p = this.pan * this.pan * (3.0 - 2.0 * this.pan); let x = this.x * 0.62 * (1.0 - p); let z = this.z * 0.75 * (1.0 - p); camera(x, 11.2 - p * 4.4, z + 9.2 - p * 7.2, x, p * 0.6, z - 0.2 - p * 15.0, 47); }

fn draw() {
    this.catch_up();
    if this.phase == "map" { this.draw_map(); return; }
    this.look();
    let dark = this.phase == "night" || this.phase == "lost";
    let twist = this.tonight.twist;
    let top = if dark { "dusk" } else if twist == "dark" { mix("sky", "dusk", 0.7) } else if twist == "fog" { mix("sky", "fog", 0.6) } else { "sky" };
    let low = if twist == "fog" { if dark { mix("dusklow", "fog", 0.35) } else { "fog" } } else if dark { "dusklow" } else if twist == "dark" { mix("low", "dusklow", 0.7) } else { "low" };
    sky(top, low);
    if twist == "fog" { haze(low, if dark { 9.0 } else { 12.0 }, if dark { 23.0 } else { 34.0 }); } else { haze(low, 24.0, 52.0); }
    let grass = if dark { "nightgrass" } else if twist == "dark" { mix("grass", "nightgrass", 0.85) } else { "grass" };
    // The island, its beach, and the sea
    solid_block(#{ x: 0, y: -0.9, z: 0, w: 120, h: 1, d: 120, color: if dark { "nightsea" } else { "sea" }, look: "water", flow: this.time * 0.25 });
    solid_can(#{ x: 0, y: -0.36, z: 0, w: 28.4, h: 0.5, color: if dark { mix("sand", "dusk", 0.5) } else { "sand" } });
    solid_can(#{ x: 0, y: -0.25, z: 0, w: 26.0, h: 0.5, color: grass, look: "grass" });
    solid_can(#{ x: 0, y: 0.0, z: 0, w: 11.6, h: 0.06, color: mix("path", grass, if dark || twist == "dark" { 0.75 } else { 0.55 }), look: "grass" });
    solid_can(#{ x: 0, y: 0.02, z: 0, w: 5.4, h: 0.06, color: mix("path", "wall2", if dark { 0.5 } else { 0.1 }), look: "stone" });
    this.scenery();
    for s in this.tonight.sides { let a = s * 0.0174533; raft(sin(a) * 14.6, cos(a) * 14.6, s); }
    for n in this.nodes { this.draw_node(n); }
    for i in 0..this.sites.len() { this.draw_site(i); }
    for f in this.foes {
        let s = wide(f.kind);
        let away = f.loot != ();
        solid_goo(#{ name: "f" + f.id, x: f.x, y: 0, z: f.z, w: s, h: s * 0.95, color: if f.hurt > 0.0 { mix(f.kind, "light", 0.6) } else { f.kind }, turn: atan(-f.x, -f.z).to_degrees() + (if away { 180 } else { 0 }), mood: if away || this.phase == "lost" { "joy" } else { "angry" }, eyes: if f.kind == "quick" { "one" } else { "slits" }, wears: switch f.kind { "big" => ["horns"], "snuff" => ["horns", "moustache", "cape"], "thief" => ["beanie", "sunglasses"], "shell" => if f.shield > 0 { ["shield"] } else { [] }, _ => [] } });
        if away && f.loot[0] + f.loot[1] > 0 { solid_ball(#{ x: f.x, y: s + 0.2, z: f.z, w: 0.62, h: 0.56, color: "sack" }); solid_can(#{ x: f.x, y: s + 0.52, z: f.z, w: 0.2, h: 0.16, top: 1.5, color: "sack" }); }
        if f.shield > 0 { let a = atan(-f.x, -f.z); solid_block(#{ x: f.x + sin(a) * 0.55, y: 0.5, z: f.z + cos(a) * 0.55, w: 0.8, h: 0.8, d: 0.1, round: 0.1, turn: a.to_degrees(), color: "wall2", look: "stone" }); solid_ball(#{ x: f.x + sin(a) * 0.6, y: 0.5, z: f.z + cos(a) * 0.6, size: 0.26, color: "gold" }); }
        if f.hp < f.most && f.kind != "foe" { solid_block(#{ x: f.x, y: s + 0.35 + (if away { 0.5 } else { 0.0 }), z: f.z, w: 0.9 * f.hp / f.most, h: 0.1, d: 0.06, color: "bad", look: "glow" }); }
    }
    for s in this.shots { solid_ball(#{ x: s.x, y: s.y, z: s.z, size: 0.26, color: if s.mine { "gold" } else { "shot" }, look: "glow" }); }
    if this.pan < 0.5 { solid_goo(#{ name: "hero", x: this.x, y: 0, z: this.z, w: 0.9, h: 0.9, color: "hero", turn: this.way, mood: if this.dizzy > 0.0 { "dizzy" } else if this.phase == "won" { "joy" } else if this.phase == "lost" { "sad" } else if dark { "angry" } else { "happy" }, wears: ["helmet"] + (if this.phase == "day" { ["pickaxe"] } else { [] }) }); }
    if twist == "fog" && dark { solid_ball(#{ x: this.x + 0.62, y: 0.5 + wave(2.0, 0.0) * 0.04, z: this.z + 0.1, size: 0.3, color: "lamp", look: "glow" }); solid_can(#{ x: this.x, y: 0.06, z: this.z, w: 6.8, h: 0.03, color: fade("lamp", 0.16) }); }
    // The ship: nearer all night, and then at the beach for good
    if this.day > 10 || (this.day == 10 && this.phase != "lost") { this.ship(if this.day > 10 || this.phase == "won" { 1.0 } else if this.phase == "night" { this.night / this.tonight.lasts } else { 0.0 }); }
    this.over();
}

fn raft(x, z, way) {
    let bob = wave(1.6, x) * 0.05 - 0.2;
    for k in 0..4 { let side = (k - 1.5) * 0.42; let a = way * 0.0174533; solid_can(#{ x: x + cos(a) * side, y: bob, z: z - sin(a) * side, w: 0.4, h: 1.9, tilt: 90, turn: way, color: "dark", look: "wood" }); }
    solid_can(#{ x: x, y: bob + 0.8, z: z, w: 0.1, h: 1.6, color: "trunk", look: "wood" });
    solid_block(#{ x: x, y: bob + 1.1, z: z + 0.06, w: 0.95, h: 0.75, d: 0.06, color: "gloom" });
}

// How far along it is goes from 0 to 1
fn ship(along) {
    let x = 2.4 + (1.0 - along) * 5.0;
    let z = -17.0 - (1.0 - along) * 22.0;
    let y = wave(1.3, 0.0) * 0.08 - 0.3;
    solid_block(#{ x: x, y: y + 0.35, z: z, w: 5.0, h: 1.0, d: 1.9, round: 0.3, color: "wood", look: "wood" });
    solid_block(#{ x: x, y: y + 0.9, z: z, w: 5.5, h: 0.2, d: 2.1, round: 0.1, color: "flag" });
    solid_can(#{ x: x - 0.2, y: y + 2.6, z: z, w: 0.18, h: 3.8, color: "trunk", look: "wood" });
    for k in 0..3 { solid_block(#{ x: x - 0.2, y: y + 1.9 + k * 0.72, z: z + 0.14 + sin(k * 1.57) * 0.1, w: 2.7 - k * 0.5, h: 0.7, d: 0.08, color: if k % 2 == 0 { "light" } else { "hero" } }); }
    solid_ball(#{ x: x + 2.3, y: y + 1.5, z: z, size: 0.36, color: "lamp", look: "glow" });
    if along < 1.0 { return; }
    let p = content("people");
    solid_goo(#{ name: "skipper", x: x + 1.5, y: y + 1.0, z: z + 0.5, w: 0.85, h: 0.85, color: p.tansy.color, mood: "joy", wears: ["top_hat", "scarf"] });
    for k in 0..2 { solid_goo(#{ name: "crew" + k, x: x - 1.9 + k * 0.85, y: y + 1.0, z: z + 0.6, w: 0.62, h: 0.62, color: ["good", "gold"][k], mood: "joy", wears: [["sprout"], ["beanie"]][k] }); }
    // Whoever came for the light goes home without it
    if this.day == 10 && this.phase == "won" { raft(-4.4, -17.5, 90); solid_goo(#{ name: "snuff off", x: -4.4, y: 0.05, z: -17.2, w: 1.3, h: 1.25, turn: -50, color: "snuff", mood: "sad", eyes: "slits", wears: ["horns", "moustache", "cape"] }); }
}

// It's taller with each level, and its lamp turns all night
fn lighthouse(level) {
    let high = 1.9 + level * 0.16;
    let lit = this.phase != "lost";
    solid_can(#{ x: 0, y: 0.14, z: 0, w: 2.5, h: 0.3, top: 0.94, color: "wall2", look: "stone" });
    for k in 0..4 { let low = 1.9 - k * 0.2; solid_can(#{ x: 0, y: 0.28 + high * (k + 0.5) / 4.0, z: 0, w: low, h: high / 4.0 + 0.02, top: (low - 0.2) / low, color: if k % 2 == 0 { "light" } else { "stripe" } }); }
    let up = 0.28 + high;
    solid_can(#{ x: 0, y: up + 0.05, z: 0, w: 1.55, h: 0.14, color: "wall2", look: "stone" });
    for k in 0..8 { let a = k * 0.7854; solid_can(#{ x: sin(a) * 0.7, y: up + 0.22, z: cos(a) * 0.7, w: 0.06, h: 0.26, color: "ink" }); }
    solid_can(#{ x: 0, y: up + 0.42, z: 0, w: 0.82, h: 0.62, color: if lit { "lamp" } else { "ink" }, look: if lit { "glow" } else { "plain" } });
    for k in 0..4 { let a = k * 1.5708 + 0.785; solid_can(#{ x: sin(a) * 0.44, y: up + 0.42, z: cos(a) * 0.44, w: 0.07, h: 0.64, color: "ink" }); }
    solid_can(#{ x: 0, y: up + 0.98, z: 0, w: 1.2, h: 0.52, top: 0.1, color: "stripe" });
    solid_ball(#{ x: 0, y: up + 1.28, z: 0, size: 0.2, color: "gold" });
    solid_block(#{ x: 0, y: 0.6, z: 0.9, w: 0.56, h: 0.82, d: 0.16, round: 0.1, color: "dark", look: "wood" });
    if this.phase == "night" || this.phase == "won" {
        let turn = this.time * 34.0;
        for q in 0..2 { let a = (turn + q * 180.0) * 0.0174533; solid_can(#{ x: sin(a) * 4.4, y: up + 0.42, z: cos(a) * 4.4, w: 1.7, h: 8.0, top: 0.25, tilt: -90, turn: turn + q * 180.0, color: fade("lamp", 0.32), look: "glow" }); }
    }
    // Wick keeps the lamp
    let p = content("people").wick;
    solid_goo(#{ name: "wick", x: 1.15, y: 0.03, z: 1.35, w: 0.62, h: 0.62, color: p.color, mood: if this.phase == "lost" { "sad" } else if this.phase == "won" { "joy" } else if this.phase == "night" { "worried" } else { "happy" }, turn: 15, wears: ["beanie", "scarf"] });
}

fn draw_map() {
    plain_rect(-2.0, -1.0, 5.0, 4.0, "nightsea");
    // Waves, the island at the top, and the moon
    for i in 0..14 { plain_oval([0.02, 0.8, 0.45, 0.9, 0.1, 0.62, 0.02, 0.84, 0.4, 0.14, 0.72, 0.46, 0.0, 0.88][i] + wave(1.0, i) * 0.01, 0.42 + i * 0.068, 0.12, 0.012, fade("shot", 0.35)); }
    text("The Last Lighthouse", 0.5, 0.09, 0.066, "light");
    let got = 0;
    for n in this.stars { got += n; }
    rect(0.36, 0.14, 0.28, 0.085, 0.042, "shade");
    sign("star", 0.385, 0.153, 0.058, 0.058, "gold");
    text_left(got + " of 30", 0.46, 0.184, 0.042, "light");
    let places = stops();
    let last = places[9];
    // The lighthouse past the last night, and the ship once it's come
    let lx = 0.13;
    plain_oval(lx - 0.1, 0.33, 0.24, 0.07, "leaves");
    for k in 0..4 { rect(lx - 0.012 + k * 0.004, 0.32 - k * 0.034, 0.064 - k * 0.008, 0.036, 0.004, if k % 2 == 0 { "light" } else { "stripe" }); }
    glow(lx - 0.05, 0.12, 0.14, 0.14, 0.04, fade("lamp", 0.7));
    rect(lx + 0.002, 0.186, 0.036, 0.034, 0.006, "lamp");
    triangle(lx - 0.008, 0.156, 0.056, 0.03, "stripe");
    if this.reached > 10 { rect(0.76, 0.3, 0.16, 0.035, 0.016, "wood"); plain_rect(0.835, 0.18, 0.008, 0.12, "trunk"); triangle(0.765, 0.19, 0.07, 0.1, "light"); triangle(0.847, 0.2, 0.06, 0.09, "hero"); }
    level_map(#{ places: places, first: 1, stars: this.stars, open: min(this.reached, 10), now: this.day - 1, size: 0.13, path: "path", paint: "button", closed: "closed", star: "gold", ink: "light" });
    rect(0.04, 1.38, 0.43, 0.12, 0.05, "button"); text("Back", 0.255, 1.44, 0.05, "light");
    if this.reached > 10 { rect(0.51, 1.38, 0.45, 0.12, 0.05, "flag"); text("Night " + this.reached, 0.735, 1.44, 0.05, "light"); }
}

fn draw_node(n) {
    if n.kind == "rock" && this.tonight.twist == "flood" { solid_can(#{ x: n.x, y: 0.09, z: n.z, w: 2.3, h: 0.14, color: "sea", look: "water", flow: this.time * 0.3 }); solid_ball(#{ x: n.x, y: 0.05, z: n.z, w: 1.1, h: 0.6, d: 0.9, turn: n.look * 60, color: "rock", look: "stone" }); return; }
    if abs(n.x - this.x * 0.62) > 11.0 { return; }
    let part = n.left / 8.0;
    if n.kind == "tree" {
        if n.left == 0 { solid_can(#{ x: n.x, y: 0.15, z: n.z, w: 0.5, h: 0.32, color: "trunk", look: "wood" }); return; }
        let s = 0.7 + part * 0.3;
        solid_can(#{ x: n.x, y: 0.55, z: n.z, w: 0.42, h: 1.2, color: "trunk", look: "wood" });
        solid_ball(#{ x: n.x, y: 1.75, z: n.z, w: 1.9 * s, h: 1.7 * s, color: if n.look == 0 { "leaves" } else { "leaves2" }, look: "grass" });
        solid_ball(#{ x: n.x + 0.3, y: 2.3, z: n.z + 0.1, w: 1.2 * s, h: 1.1 * s, color: "leaves2", look: "grass" });
    } else {
        let s = 0.45 + part * 0.55;
        solid_ball(#{ x: n.x, y: 0.25 * s, z: n.z, w: 1.7 * s, h: 1.5 * s, d: 1.4 * s, turn: n.look * 60, color: "rock", look: "stone" });
        if n.left > 3 { solid_ball(#{ x: n.x + 0.62, y: 0.12, z: n.z + 0.35, w: 0.85, h: 0.75, d: 0.75, color: "rock2", look: "stone" }); }
    }
}

fn draw_site(i) {
    let s = this.sites[i];
    let x = s.x;
    let z = s.z;
    switch s.kind {
        "keep" => this.lighthouse(s.level),
        "tower" => if s.level > 0 {
            let h = 1.0 + s.level * 0.14;
            solid_can(#{ x: x, y: h / 2, z: z, w: 1.25, h: h, top: 0.86, color: "wall", look: "stone" });
            solid_can(#{ x: x, y: h + 0.05, z: z, w: 1.32, h: 0.2, color: if s.level > 2 { "roof" } else { "wall2" }, look: "stone" });
            for k in 0..6 { let a = k * 1.0472; solid_block(#{ x: x + sin(a) * 0.56, y: h + 0.26, z: z + cos(a) * 0.56, w: 0.28, h: 0.24, d: 0.16, turn: k * 60, color: "wall", look: "stone" }); }
            if this.tonight.twist == "fog" && this.phase == "night" && this.sees(s) { solid_can(#{ x: x, y: h + 0.2, z: z, w: 1.5, h: 0.08, color: "lamp", look: "glow" }); }
            solid_goo(#{ name: "guard" + i, x: x, y: h + 0.14, z: z, w: 0.72, h: 0.72, color: "hero", turn: atan(x, z).to_degrees(), mood: if this.phase == "night" { "angry" } else { "happy" }, wears: [["helmet"], ["helmet"], ["helmet", "scarf"], ["crown", "scarf"]][s.level - 1] });
        },
        "hut" => if s.level > 0 {
            solid_block(#{ x: x, y: 0.4, z: z, w: 1.35, h: 0.8, d: 1.1, color: "wood", look: "wood" });
            for q in [-1, 1] { solid_block(#{ x: x + q * 0.4, y: 1.02, z: z, w: 1.02, h: 0.12, d: 1.35, roll: q * 36, color: "good", look: "wood" }); }
            solid_block(#{ x: x, y: 0.35, z: z + 0.56, w: 0.4, h: 0.62, d: 0.06, color: "dark", look: "wood" });
            for k in 0..s.level + 1 { solid_can(#{ x: x - 0.95, y: 0.14 + (k / 2) * 0.24, z: z + 0.2 - (k % 2) * 0.27, w: 0.26, h: 0.9, tilt: 90, color: "trunk", look: "wood" }); }
        },
        _ => if s.level > 0 {
            if this.tonight.twist == "flood" { solid_can(#{ x: x, y: 0.1, z: z + 0.35, w: 2.3, h: 0.16, color: "sea", look: "water", flow: this.time * 0.3 }); }
            solid_ball(#{ x: x, y: 0.3, z: z - 0.1, w: 1.7, h: 1.6, d: 1.3, color: "rock", look: "stone" });
            solid_block(#{ x: x, y: 0.42, z: z + 0.5, w: 0.62, h: 0.8, d: 0.16, round: 0.05, color: "ink" });
            for q in [-1, 1] { solid_block(#{ x: x + q * 0.37, y: 0.44, z: z + 0.56, w: 0.12, h: 0.88, d: 0.14, color: "dark", look: "wood" }); }
            solid_block(#{ x: x, y: 0.92, z: z + 0.56, w: 0.95, h: 0.14, d: 0.16, color: "dark", look: "wood" });
            for k in 0..s.level + 1 { solid_ball(#{ x: x + 0.8 + (k % 2) * 0.24, y: 0.14 + (k / 2) * 0.24, z: z + 0.6, size: 0.36, color: "rock2", look: "stone" }); }
        }
    }
    if cost(s) == () { return; }
    // The ring to stand on
    let p = ring_of(s);
    let here = distance(p[0], p[1], this.x, this.z) < 0.85;
    solid_can(#{ x: p[0], y: 0.05, z: p[1], w: 1.15, h: 0.05, color: if here { "gold" } else { "ring" }, look: if here { "glow" } else { "plain" } });
    solid_can(#{ x: p[0], y: 0.07, z: p[1], w: 0.88, h: 0.05, color: mix("path", "wall2", 0.3), look: "stone" });
}

fn scenery() {
    for i in 0..30 {
        let a = i * 0.2094 + 0.1;
        let x = sin(a) * (11.2 + i * 7 % 5 * 0.35);
        let z = cos(a) * (11.2 + i * 7 % 5 * 0.35);
        // (Where they land stays open)
        let open = i % 3 > 0;
        for s in this.tonight.sides { if abs((a * 57.29578 - s + 540.0) % 360.0 - 180.0) < 18.0 { open = false; } }
        if !open || z - this.z * 0.75 > 6.0 || abs(x - this.x * 0.62) > 14.0 { continue; }
        solid_can(#{ x: x, y: 0.5, z: z, w: 0.36, h: 1.1, color: "trunk", look: "wood" });
        solid_ball(#{ x: x, y: 1.7, z: z, w: 2.0, h: 1.9 + i % 3 * 0.25, color: if i % 2 == 0 { "leaves" } else { "leaves2" }, look: "grass" });
    }
    for i in 0..26 { let a = i * 2.399; let out = 6.0 + (i * 37 % 50) * 0.1; let x = sin(a) * out; let z = cos(a) * out; solid_ball(#{ x: x, y: 0.06, z: z, w: 0.17, h: 0.11, color: if i % 2 == 0 { "petal" } else { "gold" } }); }
    if this.phase == "day" { for s in this.tonight.sides { let a = s * 0.0174533; for k in 0..3 { let out = 11.4 - k * 0.8 - (this.time * 0.8) % 0.8; for q in [-1, 1] { solid_block(#{ x: sin(a) * out + cos(a) * q * 0.2, y: 0.06, z: cos(a) * out - sin(a) * q * 0.2, w: 0.62, h: 0.05, d: 0.17, turn: s + q * 40, color: "bad", look: "glow" }); } } } }
}

fn price_tag(x, y, size, a, b) {
    let n = (if a > 0 { 1 } else { 0 }) + (if b > 0 { 1 } else { 0 });
    let w = size * (0.5 + n * 1.75);
    rect(x - w / 2, y - size * 0.6, w, size * 1.2, size * 0.45, "shade");
    let at = x - w / 2 + size * 0.25;
    if a > 0 { log_icon(at + size * 0.35, y, size * 0.7); text("" + a, at + size * 1.17, y + size * 0.03, size * 0.72, "light"); at += size * 1.75; }
    if b > 0 { stone_icon(at + size * 0.35, y, size * 0.7); text("" + b, at + size * 1.17, y + size * 0.03, size * 0.72, "light"); }
}

fn log_icon(x, y, s) { rect(x - s * 0.5, y - s * 0.24, s, s * 0.48, s * 0.2, "trunk", -20); oval(x + s * 0.2, y - s * 0.4, s * 0.36, s * 0.5, "wood"); }
fn stone_icon(x, y, s) { oval(x - s * 0.5, y - s * 0.36, s, s * 0.76, "rock"); oval(x - s * 0.28, y - s * 0.26, s * 0.4, s * 0.26, "rock2"); }

fn over() {
    rect(0.03, 0.03, 0.22, 0.08, 0.04, "shade");
    log_icon(0.075, 0.07, 0.05); text("" + this.wood, 0.165, 0.072, 0.046, "light");
    rect(0.03, 0.12, 0.22, 0.08, 0.04, "shade");
    stone_icon(0.075, 0.16, 0.046); text("" + this.stone, 0.165, 0.162, 0.046, "light");
    // How much of the lighthouse is left
    let part = limit(this.hp * 1.0 / this.full(), 0.0, 1.0);
    rect(0.28, 0.03, 0.44, 0.08, 0.04, "shade");
    sign("shield", 0.295, 0.044, 0.05, 0.053, "light");
    rect(0.355, 0.053, 0.345, 0.034, 0.017, "ink");
    if part > 0.05 { rect(0.359, 0.057, 0.337 * part, 0.026, 0.013, if part > 0.35 { "good" } else { "bad" }); }
    rect(0.28, 0.12, 0.44, 0.066, 0.033, "shade");
    text(this.tonight.name, 0.5, 0.154, 0.038, "light");
    rect(0.75, 0.03, 0.22, 0.08, 0.04, "shade");
    text((if this.phase == "night" { "Night " } else { "Day " }) + this.day, 0.86, 0.072, 0.042, "light");
    if this.talking() {
        let line = this.talk[this.said];
        let who = content("people")[line[0]];
        who.name = "talk " + line[0]; who.says = line[1]; who.y = 1.09; who.h = 0.31; who.right = line[0] == "snuff"; who.box = "light"; who.ink = "ink";
        speech(who);
        rect(0.75, 1.43, 0.21, 0.09, 0.045, "shade");
        text("Skip", 0.855, 1.477, 0.043, "light");
        for i in 0..this.talk.len() { plain_oval(0.07 + i * 0.045, 1.462, 0.025, 0.025, if i == this.said { "light" } else { "shade" }); }
        return;
    }
    if this.phase != "night" && this.wait <= 0.0 {
        rect(0.03, 0.215, 0.12, 0.12, 0.04, "button");
        tube([[0.06, 0.305], [0.095, 0.283], [0.077, 0.262], [0.12, 0.245]], 0.012, "path");
        for i in 0..2 { plain_oval([0.047, 0.107][i], [0.292, 0.232][i], 0.026, 0.026, "gold"); }
    }
    if this.phase == "day" {
        rect(0.75, 0.12, 0.22, 0.08, 0.04, "shade");
        sign("sun", 0.77, 0.135, 0.052, 0.052, "gold"); text("" + max(this.clock.ceiling().to_int(), 0), 0.89, 0.162, 0.046, if this.clock < 6.0 { "gold" } else { "light" });
        this.look();
        let here = this.beside();
        for i in 0..this.sites.len() {
            let s = this.sites[i];
            let c = cost(s);
            if c == () { continue; }
            let p = ring_of(s);
            let at = on_screen(p[0], 0.1, p[1]);
            if at == () || at.y < 0.25 || at.y > 1.36 { continue; }
            let big = i == here;
            price_tag(at.x, at.y + 0.055, if big { 0.062 } else { 0.044 }, c[0] - s.paid[0], c[1] - s.paid[1]);
            if big { let words = (if s.level == 0 { "Build " } else { "Upgrade " }) + named(s.kind).to_lower(); rect(at.x - 0.23, at.y - 0.17, 0.46, 0.066, 0.033, "shade"); text(words, at.x, at.y - 0.135, 0.038, "light"); }
        }
        rect(0.32, 1.4, 0.36, 0.115, 0.045, "bad");
        sign("shield", 0.35, 1.425, 0.056, 0.062, "light"); text("Defend", 0.53, 1.46, 0.05, "light");
        if this.day == 1 && this.clock > setting("day") && this.stick == () { rect(0.12, 1.27, 0.76, 0.085, 0.042, "shade"); text("Walk to a tree to gather wood", 0.5, 1.313, 0.041, "light"); }
    } else if this.phase == "night" {
        let n = this.coming.len() + this.foes.len();
        rect(0.75, 0.12, 0.22, 0.08, 0.04, "shade");
        // (On the ship's night they never stop, so it's how long until the sun and the ship)
        if this.tonight.lasts > 0.0 { sign("sun", 0.77, 0.135, 0.052, 0.052, "gold"); text("" + max((this.tonight.lasts - this.night).ceiling().to_int(), 0), 0.89, 0.162, 0.046, "light"); } else {
        goo(#{ name: "left", x: 0.768, y: 0.132, size: 0.056, color: "foe", mood: "angry", eyes: "slits" }); text("" + n, 0.89, 0.162, 0.046, "light"); }
    }
    if this.playing() && this.stick != () {
        ring(this.stick[0] - 0.12, this.stick[1] - 0.12, 0.24, 0.24, 0.012, "stick");
        plain_oval(this.stick[0] + this.pull[0] * 0.07 - 0.05, this.stick[1] + this.pull[1] * 0.07 - 0.05, 0.1, 0.1, "stick");
    }
    if !this.playing() && this.wait <= 0.0 {
        let won = this.phase == "won";
        rect(0.09, 0.44, 0.82, 0.68, 0.06, "shade");
        rect(0.11, 0.46, 0.78, 0.64, 0.05, "panel");
        text(if !won { "The light went out" } else if this.day == 10 { "The ship is here!" } else { "The light still shines!" }, 0.5, 0.535, 0.062, if won { "button" } else { "bad" });
        if won { for i in 0..3 { let big = if i == 1 { 0.12 } else { 0.1 }; sign("star", 0.5 + (i - 1) * 0.13 - big / 2, 0.645 - big / 2, big, big, if i < this.won { "gold" } else { "closed" }); } }
        goo(#{ name: "cheer", x: if won { 0.425 } else { 0.4 }, y: if won { 0.72 } else { 0.62 }, size: if won { 0.15 } else { 0.2 }, color: "hero", mood: if won { "joy" } else { "sad" } });
        text(this.beaten + " red goos beaten", 0.5, 0.915, 0.042, "soft");
        rect(0.2, 0.96, 0.6, 0.13, 0.05, "button");
        text(if won { "Day " + (this.day + 1) } else { "Try day " + this.day + " again" }, 0.5, 1.026, 0.052, "light");
    }
}
