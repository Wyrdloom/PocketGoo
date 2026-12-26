// Goo Outpost. The lighthouse is at 0, 0. `sites` are where things are built, each with its `kind` (the lighthouse is "keep"),
// `level`, and what's been `paid`. `nodes` are the trees and rocks with how much is `left` in them. By day `clock` runs down, and
// by night `coming` are the red goos still to land and `foes` those that are here.
// The ten nights are in `content`: `foes` in the order they land (foe*3 for three, | for a pause), the `sides` they land on in
// degrees (0 is nearest to you, 90 the right), a `twist` (flood, fog, dark, or ship), and `post`, a fair outpost for that day,
// for whoever gets there without one of their own. After those, nights are put together from `later` and never end.
// Every day a `crate` has washed up somewhere, and from the second on a `lost` goo waits to be found, who then follows with a
// lantern, gathers, and throws. `saved` are the days whose lost goo has been found: they stay by the lighthouse.
// `marks` are places where a stomp or a lump of goo comes down once `left` runs out: #{ x, z, r, left, long, by, site }, with -1 for
// `site` when it's a stomp. A tower hit by a lump is `stuck` for that long, or until you've stood beside it and wiped it.
// `dawns` keeps the best outpost you've had on each morning, to go back to when the light goes out or from the map.

fn start(puzzle) {
    let game = #{ stars: [], reached: 1, dawns: [], talk: [], said: 0, told: [], quiet: 0.0, before: "day", won: 0, saved: [], beaten: 0, time: 0.0, pan: 0.0 };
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

/* ---- Days and nights ---- */

fn new_day(n) {
    this.day = n; this.relit = false; this.phase = "day"; this.wait = 0.0; this.night = 0.0; this.pan = 0.0;
    this.stick_up(); this.dizzy = 0.0; this.work = 0.0; this.fire = 0.0; this.stood = 0.0; this.way = 0.0;
    this.foes = []; this.shots = []; this.coming = []; this.marks = [];
    this.x = 0.0; this.z = 5.4;
    // The outpost as it was that morning. Whatever was cut has come back.
    let d = this.dawn_of(n);
    for i in 0..this.sites.len() { this.sites[i].level = d.levels[i]; this.sites[i].paid = [0, 0]; this.sites[i].load = 0.0; this.sites[i].stuck = 0.0; }
    for i in 0..this.nodes.len() { this.nodes[i].left = 8; this.nodes[i].back = 0.0; }
    this.wood = d.wood; this.stone = d.stone;
    this.tonight = a_night(n);
    this.clock = this.tonight.day;
    this.hp = this.full();
    let a = luck(n * 7 + 3) * 6.283;
    this.crate = #{ x: round2(sin(a) * 8.8), z: round2(cos(a) * 8.8) };
    let b = a + 2.0 + luck(n * 5 + 1) * 2.2;
    let found = (this.saved ?? []).contains(n);
    this.lost = if n < 2 { () } else { #{ who: n % content("strays").len(), found: found, fire: 0.0, x: if found { 0.9 } else { round2(sin(b) * 8.6) }, z: if found { 5.9 } else { round2(cos(b) * 8.6) } } };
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

fn on_press(x, y) { if this.talking() { this.go_on(); return true; } if !this.playing() { return false; } this.stick_down(x, y); true }
fn on_move(x, y) {
    this.stick_move(x, y);
    true
}
fn on_release(x, y) { this.stick_up(); true }

fn stops() { map_places(10, 0.2, 0.42, 0.6, 0.8) }

fn map_button() { #{ id: "map", x: 0.03, y: 0.215, w: 0.12, h: 0.12, label: "Map of nights" } }
fn map() { let names = []; for n in content("nights") { names.push(n.name); } #{ each: "Night", places: stops(), names: names, stars: this.stars, reached: this.reached, now: this.day, far: "Night " + this.reached, far_color: "flag", far_says: "Night " + this.reached + ", after the ship", back_says: "Back to night " + this.day } }
fn buttons() { if this.phase == "won" { [["on", "Day " + (this.day + 1)]] } else { [["light", "Light it again", "Light it again, and hold the rest of the night for one star"], ["on", "Try day " + this.day, "Try day " + this.day + " again"]] } }

// The lamp flares up: whoever is there is blown back to the shore, and the night goes on from where it was. It's worth one star then
fn light_again() {
    this.relit = true;
    this.hp = max(this.full() / 2, 1);
    this.phase = "night"; this.wait = 0.0; this.shots = []; this.marks = []; this.dizzy = 0.0;
    for i in 0..this.foes.len() {
        let f = this.foes[i]; let out = max(distance(f.x, f.z, 0.0, 0.0), 0.1);
        if out < 9.0 { this.foes[i].x = f.x / out * 9.0; this.foes[i].z = f.z / out * 9.0; this.foes[i].hurt = 0.4; }
        this.foes[i].hp = f.hp * 0.7;
    }
    this.look();
    let at = on_screen(0.0, 3.0, 0.0);
    if at != () { burst(at.x, at.y, "gold", 40); }
    rise("The light is back!", 0.5, 0.42, 0.08, "gold");
    sound("dawn");
}
fn spots() {
    this.catch_up();
    if this.talking() { return [#{ id: "skip", x: 0.75, y: 1.43, w: 0.21, h: 0.09, label: "Skip this part of the story" }]; }
    if this.phase == "map" { return map_spots(this.map()); }
    if this.phase == "day" { return [#{ id: "defend", x: 0.32, y: 1.4, w: 0.36, h: 0.115, label: "Defend now" }, this.map_button()]; }
    if this.phase == "night" || this.wait > 0.0 { return []; }
    card_spots(this.buttons()) + [this.map_button()]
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
    if key == " " && this.phase != "night" && this.wait <= 0.0 { return this.on_spot(this.buttons()[0][0]); }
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
    if id == "light" { if this.phase != "lost" { return false; } this.light_again(); return true; }
    if id == "map" { this.before = this.phase; this.phase = "map"; this.stick_up(); return true; }
    if this.phase == "map" {
        if id == "close" { this.phase = this.before; return true; }
        let n = map_choice(this.map(), id);
        if n < 1 { return false; }
        this.morning_comes(n);
        return "fresh";
    }
    this.morning_comes(if this.phase == "won" { this.day + 1 } else { this.day });
    "fresh"
}

fn dusk() { this.phase = "night"; this.coming = this.tonight.wave; this.night = 0.0; sound("night"); rise(this.tonight.name, 0.5, 0.42, 0.085, "light"); }

/* ---- What the day brings: a crate from the sea, and a goo who's lost ---- */

fn finds(seconds) {
    if this.crate != () && this.dizzy <= 0.0 && distance(this.crate.x, this.crate.z, this.x, this.z) < 1.1 {
        let more = 8 + min(this.day, 10) * 2;
        let c = this.crate; this.crate = ();
        switch this.day % 3 {
            1 => { this.wood += more; this.say_at(c, "+" + more + " wood!", "gold"); }
            2 => { this.stone += more; this.say_at(c, "+" + more + " stone!", "gold"); }
            _ => { this.wood += more / 2; this.stone += more / 2; this.say_at(c, "+" + more / 2 + " of both!", "gold"); }
        }
        let at = on_screen(c.x, 0.5, c.z); if at != () { burst(at.x, at.y, "gold", 30); }
        sound("build");
    }
    if this.lost == () { return; }
    let l = this.lost;
    let far = distance(l.x, l.z, this.x, this.z);
    if l.found != true {
        if far > 1.3 { return; }
        this.lost.found = true;
        if this.saved == () { this.saved = []; }
        if !this.saved.contains(this.day) { this.saved.push(this.day); }
        this.say_at(l, content("strays")[l.who].says, "light"); sound("dawn");
        return;
    }
    if far > 1.25 { let by = min(4.4 * seconds, far - 1.2) / far; this.lost.x += (this.x - l.x) * by; this.lost.z += (this.z - l.z) * by; }
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    seconds = min(seconds, 0.05);
    this.catch_up();
    this.time += seconds;
    // (The view goes out to sea for the ship)
    let sea = this.phase == "won" && this.day == 10;
    this.pan = limit(this.pan + (if sea { seconds } else { -seconds }) * 0.8, 0.0, 1.0);
    if this.talk_frame(seconds) { return true; }
    this.wait = max(this.wait - seconds, 0.0);
    if !this.playing() { return true; }
    this.walk(seconds);
    this.gather(seconds);
    this.finds(seconds);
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
        if this.phase == "night" { this.land(seconds); }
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
    this.foes = []; this.shots = []; this.coming = []; this.marks = [];
    this.phase = "won"; this.wait = 0.8; this.stick_up();
    let part = this.hp * 1.0 / this.full();
    this.won = if this.relit == true { 1 } else if part >= 0.8 { 3 } else if part >= 0.4 { 2 } else { 1 };
    if this.day <= 10 {
        while this.stars.len() < this.day { this.stars.push(0); }
        this.stars[this.day - 1] = max(this.stars[this.day - 1], this.won);
    }
    this.reached = max(this.reached, this.day + 1);
    this.keep_dawn(this.day + 1);
    this.tell("held" + this.day);
    sound("win");
    fireworks(["hero", "gold", "flag", "good"], 0.4);
}

fn walk(seconds) {
    this.dizzy = max(this.dizzy - seconds, 0.0);
    this.stood += seconds;
    if this.dizzy > 0.0 { return; }
    let push = this.steer();
    let dx = push[0];
    let dz = push[1];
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
        // (With somebody along to carry, there's twice as much)
        let much = if this.lost != () && this.lost.found == true { 2 } else { 1 };
        if n.kind == "tree" { this.wood += much; sound("chop"); } else { this.stone += much; sound("mine"); }
        this.look();
        let at = on_screen(n.x, 1.0, n.z);
        if at != () { burst(at.x, at.y, if n.kind == "tree" { "leaves" } else { "rock2" }, 6); rise("+" + much, at.x, at.y - 0.05, 0.045, "light"); }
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
    // (A night that was lost comes back a little weaker each time)
    if this.eased_day == this.day { hp *= 1.0 - (this.eased ?? 0) * 0.08; }
    this.foes.push(#{ id: this.next_id, kind: c.kind, x: sin(a) * 13.0, z: cos(a) * 13.0, hp: hp, most: hp, hurt: 0.0, hit: 0.6, shield: if c.kind == "shell" { 2 } else { 0 }, called: false, act: 3.0, still: 0.0, hunt: 0.0, threw: false });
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

fn say_at(f, words, color) { this.look(); rise_at(words, f.x, 1.0, f.z, 0.06, color); }

/* ---- What foes do besides walking, always shown on the ground first ---- */

fn mark(x, z, r, long, by, site) { if this.marks == () { this.marks = []; } this.marks.push(#{ x: x, z: z, r: r, left: long, long: long, by: by, site: site }); sound("warn"); }
// The nearest tower that works, for a lump of goo, or -1
fn tower_near(f, reach) {
    let best = reach; let found = -1;
    for i in 1..7 { let s = this.sites[i]; if s.level == 0 || (s.stuck ?? 0.0) > 0.0 { continue; } let far = distance(s.x, s.z, f.x, f.z); if far < best { best = far; found = i; } }
    found
}
// What the captain and the big ones are up to. Gives whether that keeps them where they are
fn busy(i, seconds) {
    let f = this.foes[i];
    if (f.still ?? 0.0) > 0.0 { this.foes[i].still = f.still - seconds; return true; }
    if f.kind == "big" {
        // From the ninth night on, a big one brings a lump of goo to throw
        // (They take turns, so there's never more than one tower to wipe)
        if this.day < 9 || f.threw != false || (this.marks ?? []).len() > 0 || this.sites.some(|s| (s.stuck ?? 0.0) > 0.0) { return false; }
        let to = this.tower_near(f, 5.0); if to < 0 { return false; }
        let s = this.sites[to]; this.foes[i].threw = true; this.foes[i].still = 1.4; this.mark(s.x, s.z, 1.1, 1.4, f.id, to);
        return true;
    }
    if f.kind != "snuff" { return false; }
    this.foes[i].act = max((f.act ?? 3.0) - seconds, 0.0);
    if this.foes[i].act > 0.0 { return false; }
    // Stand close, and he stomps. Else a tower gets a lump of goo
    let cross = f.hp < f.most / 2.0;
    if distance(f.x, f.z, this.x, this.z) < 3.0 { this.foes[i].still = 2.2; this.foes[i].act = if cross { 1.6 } else { 2.6 }; this.mark(f.x, f.z, 2.3, 1.0, f.id, -1); return true; }
    let to = this.tower_near(f, 7.0); if to < 0 { return false; }
    let s = this.sites[to]; this.foes[i].still = 1.5; this.foes[i].act = if cross { 3.0 } else { 4.5 }; this.mark(s.x, s.z, 1.1, 1.5, f.id, to);
    true
}
fn bumped(x, z, much) { if this.dizzy > 0.0 { return; } this.dizzy = 1.3; sound("hurt"); let d = max(distance(this.x, this.z, x, z), 0.1); this.x += (this.x - x) / d * much; this.z += (this.z - z) / d * much; }
fn land(seconds) {
    if this.marks == () { this.marks = []; }
    let i = 0;
    while i < this.marks.len() {
        let m = this.marks[i];
        // (Popped before it was thrown, nothing comes)
        if !this.foes.some(|f| f.id == m.by) { this.marks.remove(i); continue; }
        this.marks[i].left -= seconds;
        if m.left - seconds > 0.0 { i += 1; continue; }
        this.marks.remove(i);
        this.look(); let at = on_screen(m.x, 0.4, m.z); if at != () { burst(at.x, at.y, if m.site < 0 { "rock2" } else { "snuff" }, 18); }
        shake(0.35); sound("hurt");
        if m.site < 0 { if distance(m.x, m.z, this.x, this.z) < m.r + 0.15 { this.bumped(m.x, m.z, 1.4); } }
        else { this.sites[m.site].stuck = 9.0; this.say_at(m, "Stuck!", "bad"); }
    }
    for i in 1..7 {
        let s = this.sites[i]; let left = s.stuck ?? 0.0; if left <= 0.0 { continue; }
        let here = this.dizzy <= 0.0 && distance(s.x, s.z, this.x, this.z) < 1.7;
        this.sites[i].stuck = max(left - seconds * if here { 7.0 } else { 1.0 }, 0.0);
        if this.sites[i].stuck <= 0.0 { sound("build"); this.say_at(s, if here { "Wiped clean!" } else { "It works again" }, "gold"); }
    }
}
// A quick one goes after you when you're close, though never for long, and has to catch its breath after
fn hunts(i, out, seconds) {
    let f = this.foes[i]; let time = f.hunt ?? 0.0;
    if time < 0.0 { this.foes[i].hunt = min(time + seconds, 0.0); return false; }
    let far = distance(f.x, f.z, this.x, this.z);
    if this.dizzy > 0.0 || far > (if time > 0.0 { 3.6 } else { 2.6 }) || time > 2.5 || out < 2.2 { this.foes[i].hunt = if time > 0.0 { -4.0 } else { 0.0 }; return false; }
    if time == 0.0 { this.say_at(f, "!", "bad"); }
    this.foes[i].hunt = time + seconds;
    // (It crouches for a moment before it's off)
    if time < 0.45 { return true; }
    let by = 2.5 * seconds / max(far, 0.1); this.foes[i].x += (this.x - f.x) * by; this.foes[i].z += (this.z - f.z) * by;
    true
}

fn march(seconds) {
    let i = 0;
    while i < this.foes.len() {
        let f = this.foes[i];
        let out = distance(f.x, f.z, 0.0, 0.0);
        this.foes[i].hurt = max(f.hurt - seconds, 0.0);
        let stop = 1.45 + wide(f.kind) * 0.4;
        if f.kind == "thief" {
            if this.steal(i, seconds) { this.foes.remove(i); continue; }
        } else if this.busy(i, seconds) || (f.kind == "quick" && this.hunts(i, out, seconds)) {
        } else if out > stop {
            let by = pace(f.kind) * (if f.kind == "snuff" && f.hp < f.most / 2.0 { 1.35 } else { 1.0 }) * seconds / out;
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
                if this.hp <= 0 { this.hp = 0; this.phase = "lost"; this.eased = min((if this.eased_day == this.day { this.eased ?? 0 } else { 0 }) + 1, 5); this.eased_day = this.day; this.wait = 1.0; this.stick_up(); sound("lose"); return; }
            }
        }
        if distance(f.x, f.z, this.x, this.z) < 0.4 + wide(f.kind) * 0.45 { this.bumped(f.x, f.z, 1.1); }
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
    if this.lost != () && this.lost.found == true {
        this.lost.fire = max(this.lost.fire - seconds, 0.0);
        if this.lost.fire <= 0.0 { let f = this.closest(this.lost.x, this.lost.z, 4.2); if f != () { this.lost.fire = 1.1; this.shoot(this.lost.x, 0.5, this.lost.z, f, 0.7, true); } }
    }
    for i in 1..7 {
        let s = this.sites[i];
        if s.level == 0 { continue; }
        if (s.stuck ?? 0.0) > 0.0 { continue; }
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
            // Your own shots knock a small one off its swing
            if s.mine && f.hit < 0.45 && f.kind != "big" && f.kind != "snuff" { this.foes[k].hit = 0.8; }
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

/* ---- A demo ---- */

// A night well into the story, with the outpost its data gives for that day, which still has room to build
fn watch_start() {
    this.first = [3, 5, 6, 7, 9][random(5)];
    this.stars = [];
    for i in 1..this.first { this.stars.push(3); }
    this.reached = this.first;
    this.told = []; this.talk = []; this.said = 0; this.dawns = [];
    this.new_day(this.first);
    this.ended = 0; this.mapped = false; this.second = false;
}

// Where to walk by day: to whatever the next thing to build needs, and then to its ring
fn demo_build() {
    // A hut, a tower, a quarry, another tower, and then whatever has the lowest level
    let next = -1;
    for i in [7, 1, 4, 8] { if this.sites[i].level == 0 { next = i; break; } }
    if next < 0 {
        let least = 99;
        for i in 0..this.sites.len() {
            let s = this.sites[i];
            let rank = s.level * 2 + if i == 0 || i > 6 { 1 } else { 0 };
            if cost(s) != () && rank < least { least = rank; next = i; }
        }
    }
    if next < 0 { return (); }
    let s = this.sites[next];
    let c = cost(s);
    let kind = if c[0] - s.paid[0] > this.wood { "tree" } else if c[1] - s.paid[1] > this.stone && this.tonight.twist != "flood" { "rock" } else { "" };
    if kind == "" { return ring_of(s); }
    let best = 999.0; let at = ();
    for n in this.nodes {
        let far = distance(n.x, n.z, this.x, this.z);
        if n.kind == kind && n.left > 0 && far < best { best = far; at = [n.x, n.z]; }
    }
    // (Beside it is near enough)
    if at == () || best <= 1.3 { [this.x, this.z] } else { at }
}

// By night, a step back from whoever's too close, and else between the lighthouse and the nearest
fn demo_guard() {
    for m in this.marks ?? [] { if m.site < 0 && distance(m.x, m.z, this.x, this.z) < m.r + 0.6 { return [this.x * 2.0 - m.x, this.z * 2.0 - m.z]; } }
    // (A tower full of goo is wiped, when nobody's in the way)
    for s in this.sites { if (s.stuck ?? 0.0) > 0.0 && !this.foes.some(|f| distance(f.x, f.z, s.x, s.z) < 2.4) { return [s.x * 0.76, s.z * 0.76]; } }
    let f = this.closest(this.x, this.z, 99.0);
    let near = (); let least = 999.0;
    for o in this.foes { let out = distance(o.x, o.z, 0.0, 0.0); if out < least { least = out; near = o; } }
    if f != () && distance(f.x, f.z, this.x, this.z) < 1.6 { return [this.x * 2.0 - f.x, this.z * 2.0 - f.z]; }
    if near == () { return [this.x, this.z]; }
    let far = max(distance(near.x, near.z, 0.0, 0.0), 0.1);
    [near.x / far * 2.6, near.z / far * 2.6]
}

// It's asked at every moment, and walks with a thumb on the stick
fn next_press() {
    if this.talking() { this.pull = [0.0, 0.0]; this.go_on(); return ["wait", 0.1]; }
    if this.phase == "map" {
        let n = min(this.reached, 11);
        return #{ act: ["spot", if n > 10 { "far" } else { "stop" + n }], aim: 1.2, rest: 0.8 };
    }
    if this.phase == "won" || this.phase == "lost" {
        this.pull = [0.0, 0.0];
        if this.wait > 0.0 { return (); }
        if this.ended == 0 { this.ended = 1; return ["wait", 1.5]; }
        // (Two nights, and then another game begins. The map is looked at between them)
        if this.second == true { return "next"; }
        if !this.mapped && this.phase == "won" { this.mapped = true; return #{ act: ["spot", "map"], aim: 1.2, rest: 1.5 }; }
    }
    if this.phase == "won" || this.phase == "lost" { return #{ act: ["spot", "on"], aim: 1.2, rest: 0.8 }; }
    // (A new day or night is counted once it begins)
    if this.ended == 1 { this.ended = 0; this.second = true; }
    let to = ();
    if this.phase == "day" {
        to = this.demo_build();
        // (It doesn't wait for dark: there's a fight to get on with)
        if to == () || this.tonight.day - this.clock > 24.0 { this.pull = [0.0, 0.0]; return #{ act: ["spot", "defend"], aim: 0.8, rest: 0.5 }; }
    } else {
        to = this.demo_guard();
    }
    let dx = to[0] - this.x; let dz = to[1] - this.z;
    // Around the lighthouse
    if distance(this.x, this.z, 0.0, 0.0) < 1.7 && dx * this.x + dz * this.z < 0.0 { let turn = dx; dx = -this.z; dz = this.x; }
    let long = distance(0, 0, dx, dz);
    if long < 0.45 { this.demo_steer(0.0, 0.0); } else { this.demo_steer(dx / long, dz / long); }
    ["wait", 0.06]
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
    this.draw_finds(dark);
    for f in this.foes {
        let s = wide(f.kind);
        let away = f.loot != ();
        // Up on its toes before it hits the light, throws, or stomps, and low before it runs at you
        let lift = 0.0; let tall = 0.95;
        if (f.still ?? 0.0) > 0.0 { let m = (this.marks ?? []).filter(|m| m.by == f.id); if m.len() > 0 { lift = min(m[0].long - m[0].left, 0.7) * 0.8; tall = 1.12; } else { tall = 0.75; } }
        else if (f.hunt ?? 0.0) > 0.0 && f.hunt < 0.45 { tall = 0.65; }
        else if f.kind != "thief" && f.hit < 0.45 { lift = (0.45 - f.hit) * 0.9; tall = 1.1; }
        solid_goo(#{ name: "f" + f.id, x: f.x, y: lift, z: f.z, w: s, h: s * tall, color: if f.hurt > 0.0 { mix(f.kind, "light", 0.6) } else { f.kind }, turn: (if (f.hunt ?? 0.0) > 0.0 { atan(this.x - f.x, this.z - f.z) } else { atan(-f.x, -f.z) }).to_degrees() + (if away { 180 } else { 0 }), mood: if away || this.phase == "lost" { "joy" } else { "angry" }, eyes: if f.kind == "quick" { "one" } else { "slits" }, wears: switch f.kind { "big" => ["horns"], "snuff" => ["horns", "moustache", "cape"], "thief" => ["beanie", "sunglasses"], "shell" => if f.shield > 0 { ["shield"] } else { [] }, _ => [] } });
        if away && f.loot[0] + f.loot[1] > 0 { solid_ball(#{ x: f.x, y: s + 0.2, z: f.z, w: 0.62, h: 0.56, color: "sack" }); solid_can(#{ x: f.x, y: s + 0.52, z: f.z, w: 0.2, h: 0.16, top: 1.5, color: "sack" }); }
        if f.shield > 0 { let a = atan(-f.x, -f.z); solid_block(#{ x: f.x + sin(a) * 0.55, y: 0.5, z: f.z + cos(a) * 0.55, w: 0.8, h: 0.8, d: 0.1, round: 0.1, turn: a.to_degrees(), color: "wall2", look: "stone", seed: 1 }); solid_ball(#{ x: f.x + sin(a) * 0.6, y: 0.5, z: f.z + cos(a) * 0.6, size: 0.26, color: "gold" }); }
        if f.hp < f.most && f.kind != "foe" { solid_block(#{ x: f.x, y: s + 0.35 + (if away { 0.5 } else { 0.0 }), z: f.z, w: 0.9 * f.hp / f.most, h: 0.1, d: 0.06, color: "bad", look: "glow" }); }
    }
    for s in this.shots { solid_ball(#{ x: s.x, y: s.y, z: s.z, size: 0.26, color: if s.mine { "gold" } else { "shot" }, look: "glow" }); }
    // Where something is about to come down: a rim, and a plate that grows to meet it. A lump of goo flies there meanwhile
    for m in this.marks ?? [] {
        let full = limit(1.0 - m.left / m.long, 0.05, 1.0); let y = 0.1;
        solid_can(#{ x: m.x, y: y, z: m.z, w: m.r * 2.0, h: 0.03, color: "#e8434b55" });
        solid_can(#{ x: m.x, y: y + 0.03, z: m.z, w: m.r * 2.0 * full, h: 0.03, color: "#e8434ba0" });
        for k in 0..10 { let a = k * 0.6283; solid_ball(#{ x: m.x + sin(a) * m.r, y: y + 0.05, z: m.z + cos(a) * m.r, w: 0.2, h: 0.12, color: "light", look: "glow" }); }
        if m.site >= 0 { for f in this.foes { if f.id == m.by { solid_ball(#{ x: f.x + (m.x - f.x) * full, y: 1.2 + sin(full * 3.14159) * 2.4 + full * 0.5, z: f.z + (m.z - f.z) * full, size: 0.6, color: "snuff" }); } } }
    }
    for s in this.sites { if (s.stuck ?? 0.0) > 0.0 { let part = min(s.stuck / 3.0, 1.0); for k in 0..4 { let a = k * 1.571 + 0.4; solid_ball(#{ x: s.x + sin(a) * 0.42, y: 1.5 - k % 2 * 0.5, z: s.z + cos(a) * 0.42, w: 0.75 * part, h: 0.62 * part, color: "snuff" }); } } }
    if this.pan < 0.5 { solid_goo(#{ name: "hero", x: this.x, y: 0, z: this.z, w: 0.9, h: 0.9, color: "hero", turn: this.way, mood: if this.dizzy > 0.0 { "dizzy" } else if this.phase == "won" { "joy" } else if this.phase == "lost" { "sad" } else if dark { "angry" } else { "happy" }, wears: ["helmet"] + (if this.phase == "day" { ["pickaxe"] } else { [] }) }); }
    if twist == "fog" && dark { solid_ball(#{ x: this.x + 0.62, y: 0.5 + wave(2.0, 0.0) * 0.04, z: this.z + 0.1, size: 0.3, color: "lamp", look: "glow" }); solid_can(#{ x: this.x, y: 0.06, z: this.z, w: 6.8, h: 0.03, color: fade("lamp", 0.16) }); }
    // The ship: nearer all night, and then at the beach for good
    if this.day > 10 || (this.day == 10 && this.phase != "lost") { this.ship(if this.day > 10 || this.phase == "won" { 1.0 } else if this.phase == "night" { this.night / this.tonight.lasts } else { 0.0 }); }
    this.over();
}

// The crate, whoever is lost or follows along, and those who were found before, around the lighthouse
fn draw_finds(dark) {
    if this.crate != () {
        let c = this.crate;
        solid_block(#{ x: c.x, y: 0.36, z: c.z, w: 0.8, h: 0.62, d: 0.7, turn: 24, round: 0.05, color: "wood", look: "wood" });
        solid_block(#{ x: c.x, y: 0.7, z: c.z, w: 0.86, h: 0.12, d: 0.76, turn: 24, round: 0.03, color: "dark", look: "wood" });
        solid_star(#{ x: c.x, y: 1.35 + wave(2.4, 0.0) * 0.08, z: c.z, size: 0.42, d: 0.12, tilt: -30, turn: this.time * 60.0, color: "gold", look: "glow" });
    }
    let all = content("strays");
    if this.lost != () && this.pan < 0.5 {
        let l = this.lost; let who = all[l.who]; let found = l.found == true;
        solid_goo(#{ name: "lost", x: l.x, y: if found { 0.0 } else { abs(wave(4.0, 1.0)) * 0.16 }, z: l.z, w: 0.68, h: 0.68, color: who.color, turn: if found { atan(this.x - l.x, this.z - l.z).to_degrees() } else { 0 }, mood: if !found { "worried" } else if this.phase == "night" { "angry" } else { "joy" }, wears: who.wears });
        solid_ball(#{ x: l.x + 0.42, y: 0.42, z: l.z + 0.12, size: 0.2, color: "lamp", look: "glow" });
    }
    let k = 0;
    for day in this.saved ?? [] {
        if day == this.day || k > 7 { continue; }
        let a = -0.5 - k * 0.27; let who = all[day % all.len()];
        solid_goo(#{ name: "saved" + k, x: sin(a) * 2.35, y: if this.phase == "won" { abs(wave(6.0, k)) * 0.2 } else { 0.05 }, z: cos(a) * 2.35, w: 0.46, h: 0.46, color: who.color, turn: a.to_degrees() + 25, mood: if this.phase == "won" { "joy" } else if dark { "worried" } else { "happy" }, wears: who.wears });
        k += 1;
    }
}

// Where to look for them, at the edge of the view when they're outside it
fn point_out(it, picture, color) {
    let at = on_screen(it.x, 1.2, it.z);
    let x = if at == () { 0.5 } else { limit(at.x, 0.075, 0.925) };
    let y = if at == () { 1.32 } else { limit(at.y - 0.06, 0.3, 1.32) };
    let s = 0.066 + wave(3.0, x) * 0.004;
    oval(x - s / 2.0, y - s / 2.0, s, s, "light");
    sign(picture, x - 0.021, y - 0.021, 0.042, 0.042, color);
}

fn raft(x, z, way) {
    let bob = wave(1.6, x) * 0.05 - 0.2;
    for k in 0..4 { let side = (k - 1.5) * 0.42; let a = way * 0.0174533; solid_can(#{ x: x + cos(a) * side, y: bob, z: z - sin(a) * side, w: 0.4, h: 1.9, tilt: 90, turn: way, color: "dark", look: "wood", seed: k + 1 }); }
    solid_can(#{ x: x, y: bob + 0.8, z: z, w: 0.1, h: 1.6, color: "trunk", look: "wood" });
    solid_block(#{ x: x, y: bob + 1.1, z: z + 0.06, w: 0.95, h: 0.75, d: 0.06, color: "gloom" });
}

// How far along it is goes from 0 to 1
fn ship(along) {
    let x = 2.4 + (1.0 - along) * 5.0;
    let z = -17.0 - (1.0 - along) * 22.0;
    let y = wave(1.3, 0.0) * 0.08 - 0.3;
    solid_block(#{ x: x, y: y + 0.35, z: z, w: 5.0, h: 1.0, d: 1.9, round: 0.3, color: "wood", look: "wood", seed: 1 });
    solid_block(#{ x: x, y: y + 0.9, z: z, w: 5.5, h: 0.2, d: 2.1, round: 0.1, color: "flag" });
    solid_can(#{ x: x - 0.2, y: y + 2.6, z: z, w: 0.18, h: 3.8, color: "trunk", look: "wood", seed: 2 });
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
    let map = this.map();
    draw_map_stars(map, 0.34, 0.14);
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
    draw_map_path(map);
}

fn draw_node(n) {
    if n.kind == "rock" && this.tonight.twist == "flood" { solid_can(#{ x: n.x, y: 0.09, z: n.z, w: 2.3, h: 0.14, color: "sea", look: "water", flow: this.time * 0.3 }); solid_ball(#{ x: n.x, y: 0.05, z: n.z, w: 1.1, h: 0.6, d: 0.9, turn: n.look * 60, color: "rock", look: "stone" }); return; }
    if abs(n.x - this.x * 0.62) > 11.0 { return; }
    let part = n.left / 8.0;
    if n.kind == "tree" {
        if n.left == 0 { solid_can(#{ x: n.x, y: 0.15, z: n.z, w: 0.5, h: 0.32, color: "trunk", look: "wood" }); return; }
        let s = 0.7 + part * 0.3;
        solid_tree(#{ x: n.x, y: 0, z: n.z, w: 2.1 * s, h: 0.8 + 2.1 * s, color: if n.look == 0 { "leaves" } else { "leaves2" }, trunk: "trunk", seed: n.x * 3.1 + n.z });
    } else {
        let s = 0.45 + part * 0.55;
        solid_ball(#{ x: n.x, y: 0.25 * s, z: n.z, w: 1.7 * s, h: 1.5 * s, d: 1.4 * s, turn: n.look * 60, color: "rock", look: "stone" });
        if n.left > 3 { solid_ball(#{ x: n.x + 0.62, y: 0.12, z: n.z + 0.35, w: 0.85, h: 0.75, d: 0.75, color: "rock2", look: "stone" }); }
    }
}

// A log cabin around 0, 0, 0: a chimney comes with its second level, a saw with its third, and its pile grows each time
fn build_hut(level) {
    let bark = mix("wood", "dark", 0.45);
    stand_box(0, 0, 0, 1.46, 0.1, 1.2, "wall2", "stone"); put_box(0, 0.42, 0, 1.16, 0.7, 0.92, "dark");
    for r in 0..5 {
        let y = 0.18 + r * 0.15; let c = if r % 2 == 0 { "wood" } else { mix("wood", "light", 0.16) };
        put_rod(0, y, 0.5, 0.17, 1.52, c, 0, 90); for q in [-1, 1] { put_rod(q * 0.62, y + 0.03, 0, 0.17, 1.28, c, 90, 0); put_rod(q * 0.62, y + 0.03, 0.645, 0.11, 0.015, "ring", 90, 0); }
    }
    for i in 0..4 { put_box(0, 0.98 + i * 0.12, 0, 1.18 - i * 0.32, 0.13, 0.98, bark); }
    // Boards that lie over each other, and a beam along the top
    for q in [-1, 1] { for i in 0..3 { let o = 0.16 + i * 0.28; for k in 0..2 { solid_block(#{ x: q * o, y: 1.47 - o * 0.7, z: (k - 0.5) * 0.69, w: 0.38, h: 0.07, d: 0.68, roll: q * 32, round: 0.02, color: mix("good", if (i + k) % 2 == 0 { "light" } else { "ink" }, 0.12) }); } } }
    put_rod(0, 1.5, 0, 0.15, 1.5, "dark", 90, 0);
    // A door with a handle, a window with a cross, and a saw over the door
    put_box(-0.2, 0.42, 0.6, 0.44, 0.68, 0.07, bark, 0.02); for k in 0..3 { put_box(-0.2 + (k - 1) * 0.12, 0.41, 0.63, 0.11, 0.62, 0.05, "dark", 0.015); } put_ball(-0.08, 0.4, 0.67, 0.06, "gold");
    put_box(0.32, 0.5, 0.6, 0.34, 0.32, 0.06, "light", 0.02); solid_block(#{ x: 0.32, y: 0.5, z: 0.62, w: 0.26, h: 0.24, d: 0.05, color: "lamp", look: "glow" }); put_box(0.32, 0.5, 0.65, 0.03, 0.26, 0.02, "light"); put_box(0.32, 0.5, 0.65, 0.28, 0.03, 0.02, "light");
    // Cut logs in a pile, with pale ends and rings, and a block with an axe in it
    for k in 0..level + 2 { let y = 0.14 + (k / 2) * 0.23; let z = 0.2 - (k % 2) * 0.28; put_rod(-1.05, y, z + (k / 2) * 0.05, 0.26, 0.66, "trunk", 0, 90); for q in [-1, 1] { put_rod(-1.05 + q * 0.335, y, z + (k / 2) * 0.05, 0.2, 0.015, "ring", 0, 90); } }
    solid_can(#{ x: 0.98, y: 0.15, z: 0.62, w: 0.4, h: 0.3, color: "trunk", look: "wood" }); put_can(0.98, 0.31, 0.62, 0.34, 0.03, "ring"); solid_can(#{ x: 1.1, y: 0.52, z: 0.62, w: 0.07, h: 0.52, roll: 26, color: "dark" }); solid_block(#{ x: 0.99, y: 0.37, z: 0.62, w: 0.24, h: 0.17, d: 0.08, roll: 26, round: 0.03, color: "stripe" }); solid_block(#{ x: 0.94, y: 0.34, z: 0.62, w: 0.09, h: 0.23, d: 0.05, roll: 26, round: 0.015, color: "rock2" });
    if level > 1 { solid_block(#{ x: 0.42, y: 1.4, z: -0.24, w: 0.27, h: 0.56, d: 0.27, round: 0.03, color: "wall2", look: "stone" }); put_box(0.42, 1.7, -0.24, 0.36, 0.09, 0.36, "wall", 0.03); put_can(0.42, 1.76, -0.24, 0.16, 0.06, "ink"); }
    if level > 2 { put_box(0.95, 0.26, -0.15, 0.22, 0.1, 0.8, bark, 0.02); for z in [-0.45, 0.15] { put_box(0.95, 0.12, z, 0.2, 0.22, 0.07, bark); } solid_can(#{ x: 0.95, y: 0.42, z: -0.15, w: 0.62, h: 0.035, roll: 90, color: "rock2" }); for i in 0..6 { let a = i * 1.047; solid_block(#{ x: 0.95, y: 0.42 + cos(a) * 0.3, z: -0.15 + sin(a) * 0.3, w: 0.035, h: 0.1, d: 0.1, tilt: i * 60 + 45, color: "rock2" }); } solid_can(#{ x: 0.95, y: 0.42, z: -0.15, w: 0.14, h: 0.08, roll: 90, color: "gold" }); }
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
            if model("lumber hut", s.level) { build_hut(s.level); end_model(); }
            solid_model("lumber hut", #{ x: x, z: z });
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
        solid_tree(#{ x: x, y: 0, z: z, w: 2.2, h: 2.65 + i % 3 * 0.25, color: if i % 2 == 0 { "leaves" } else { "leaves2" }, trunk: "trunk", seed: i });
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
    badge((if this.phase == "night" { "Night " } else { "Day " }) + this.day, 0.75, 0.03, 0.22);
    if this.talking() {
        this.draw_talk();
        return;
    }
    if this.phase != "night" && this.wait <= 0.0 {
        draw_map_button(this.map_button());
    }
    if this.phase == "day" {
        rect(0.75, 0.12, 0.22, 0.08, 0.04, "shade");
        sign("sun", 0.77, 0.135, 0.052, 0.052, "gold"); text("" + max(this.clock.ceiling().to_int(), 0), 0.89, 0.162, 0.046, if this.clock < 6.0 { "gold" } else { "light" });
        this.look();
        if this.crate != () { point_out(this.crate, "star", "gold"); }
        if this.lost != () && this.lost.found != true { point_out(this.lost, "heart", "bad"); }
        // (Only the closest one says what it costs, or they'd cover one another. A plus is over the others there's enough for)
        let here = this.beside();
        let near = here; let best = 1000.0;
        if here < 0 { for i in 0..this.sites.len() { let s = this.sites[i]; if cost(s) == () { continue; } let p = ring_of(s); let far = distance(p[0], p[1], this.x, this.z); if far < best { best = far; near = i; } } }
        for i in 0..this.sites.len() {
            let s = this.sites[i];
            let c = cost(s);
            if c == () { continue; }
            let p = ring_of(s);
            let at = on_screen(p[0], 0.1, p[1]);
            if at == () || at.y < 0.25 || at.y > 1.36 { continue; }
            let big = i == here;
            if i != near {
                if this.wood >= c[0] - s.paid[0] && this.stone >= c[1] - s.paid[1] { oval(at.x - 0.024, at.y - 0.024, 0.048, 0.048, "shade"); rect(at.x - 0.014, at.y - 0.003, 0.028, 0.006, 0.003, "gold"); rect(at.x - 0.003, at.y - 0.014, 0.006, 0.028, 0.003, "gold"); }
                continue;
            }
            price_tag(at.x, at.y + 0.055, if big { 0.062 } else { 0.044 }, c[0] - s.paid[0], c[1] - s.paid[1]);
            if big { let words = (if s.level == 0 { "Build " } else { "Upgrade " }) + named(s.kind).to_lower(); rect(at.x - 0.23, at.y - 0.17, 0.46, 0.066, 0.033, "shade"); text(words, at.x, at.y - 0.135, 0.038, "light"); }
        }
        rect(0.32, 1.4, 0.36, 0.115, 0.045, "bad");
        sign("shield", 0.35, 1.425, 0.056, 0.062, "light"); text("Defend", 0.53, 1.46, 0.05, "light");
        if this.day == 1 && this.clock > setting("day") && this.stick == () { hint("Walk to a tree to gather wood", 1.312); }
    } else if this.phase == "night" {
        let n = this.coming.len() + this.foes.len();
        rect(0.75, 0.12, 0.22, 0.08, 0.04, "shade");
        // (On the ship's night they never stop, so it's how long until the sun and the ship)
        if this.tonight.lasts > 0.0 { sign("sun", 0.77, 0.135, 0.052, 0.052, "gold"); text("" + max((this.tonight.lasts - this.night).ceiling().to_int(), 0), 0.89, 0.162, 0.046, "light"); } else {
        goo(#{ name: "left", x: 0.768, y: 0.132, size: 0.056, color: "foe", mood: "angry", eyes: "slits" }); text("" + n, 0.89, 0.162, 0.046, "light"); }
    }
    if this.playing() && this.stick != () {
        this.draw_stick();
    }
    if !this.playing() && this.wait <= 0.0 {
        let won = this.phase == "won";
        let title = if !won { "The light went out" } else if this.day == 10 { "The ship is here!" } else { "The light still shines!" };
        draw_card(#{ title: title, good: won, stars: if won { this.won }, goo: "hero", says: this.beaten + " red goos beaten" }, this.buttons());
    }
}
