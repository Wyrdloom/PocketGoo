// Goo Survivor. Places are x across and z down the field, with the middle at 0. `powers` counts how often each upgrade was
// taken, and while `choice` has the names of three, everything waits.
// `marks` are places on the ground where something lands once `left` runs out, by the foe `by`: #{ x, z, r, left, long, by, kind }.
// A foe's `act` is what it's in the middle of, and `left` for how long. A king goes through `moves_of`, and is dizzy after each.
// `owed` upgrades are chosen before a later night begins.
// `gifts` lie about for whoever goes to get them: #{ kind, x, z, left }. `spits` are what some goos throw: #{ x, z, dx, dz, left }.

fn start(puzzle) {
    let game = #{ night: 1, trek: new_trek() };
    game.begin();
    game
}

fn journey() { let pages = []; for i in 0..5 { pages.push("Nights " + (i * 8 + 1) + " to " + (i * 8 + 8)); } #{ pages: pages, each: 8, called: "Night", daily: false, back: "Back" } }
// A game kept from before there was a map
fn catch_up() { if this.trek == () { this.trek = trek_from(this.night, this.phase == "won", this.sum ?? 0); } }
fn begin(n) { this.night = n; this.begin(); }
// (Small, and out of the way of a thumb)
fn map_button() { #{ id: "map", x: 0.87, y: 0.022, w: 0.1, h: 0.1, label: "Map of the nights" } }

fn begin() {
    this.phase = "play"; this.time = 0.0; this.x = 0.0; this.z = 0.0; this.way = [0.3, 1.0];
    this.hearts = setting("hearts"); this.most = setting("hearts"); this.safe = 0.0; this.calm = 1.5;
    this.foes = []; this.shots = []; this.drops = []; this.next_id = 1; this.beaten = 0; this.gap = 0.0; this.fire = 0.0; this.turn = 0; this.wait = 0.0;
    this.level = 1; this.points = 0; this.choice = []; this.king = false;
    this.gifts = []; this.spits = []; this.marks = []; this.vx = 0.0; this.vz = 0.0; this.next_gift = 22.0; this.fell = 0; this.stars = 0;
    this.powers = #{ rate: 0, many: 0, power: 0, pierce: 0, orbit: 0, swift: 0, reach: 0, heart: 0 };
    // (Whoever comes this far has learned a thing or two)
    this.owed = min(this.night - 1, 6);
    if this.owed > 0 { this.offer(); }
    this.stick_up();
}

fn edge() { 15.0 }

// Every night is somewhere else, with its own king
fn tint(name) { let p = max(this.night - 1, 0) % 4; if p == 0 { name } else { name + p } }
fn king_name() { ["King of Dusk", "King of Embers", "King of Frost", "King of Dreams"][(this.night - 1) % 4] }
fn needed() { 3 + this.level * 3 }

/* ---- Steering ---- */

fn on_press(x, y) {
    if this.on_map() || this.phase != "play" || this.choice.len() > 0 { return false; }
    this.stick_down(x, y);
    true
}

fn on_move(x, y) {
    this.stick_move(x, y);
    true
}

fn on_release(x, y) { this.stick_up(); true }

fn buttons() { if this.phase == "won" { [["go", "Night " + (this.night + 1)], ["again", "Again", "Play this night again"], ["map", "Map"]] } else { [["up", "Get Up Again"], ["go", "Restart", "Start this night again"], ["map", "Map"]] } }
fn spots() {
    this.catch_up();
    if this.on_map() { return this.trek_spots(); }
    if this.phase != "play" { return if this.wait > 0.0 { [] } else { card_spots(this.buttons()) }; }
    let all = [];
    for i in 0..this.choice.len() { let p = about(this.choice[i]); all.push(#{ id: "pick" + i, x: 0.09, y: 0.48 + i * 0.25, w: 0.82, h: 0.22, label: p.name + ". " + p.says }); }
    if all.len() == 0 { all.push(map_button()); }
    all
}

fn about(id) { for p in content("powers") { if p.id == id { return p; } } }

fn on_key(key) {
    this.catch_up();
    if this.on_map() { return this.trek_key(key); }
    if key == "m" && this.spots().some(|s| s.id == "map") { return this.on_spot("map"); }
    if this.phase == "play" && this.choice.len() == 0 && (key == " " || key == "Enter") { return true; }
    if this.choice.len() > 0 && ["1", "2", "3"].contains(key) { return this.take(parse_int(key) - 1); }
    false
}

fn on_spot(id) {
    this.catch_up();
    if this.on_map() { return this.trek_spot(id); }
    if id == "map" { sound("tap"); this.trek.level = this.night; this.stick_up(); this.open_trek(); return "keep"; }
    if id == "up" {
        // Everything stays as it was, but nobody is close
        sound("level");
        this.fell = (this.fell ?? 0) + 1;
        this.phase = "play"; this.hearts = this.most; this.safe = 3.0; this.spits = []; this.marks = [];
        for i in 0..this.foes.len() {
            let f = this.foes[i];
            let a = random() * 6.2832;
            if distance(f.x, f.z, this.x, this.z) < 7.5 { this.foes[i].x = this.x + sin(a) * 9.0; this.foes[i].z = this.z + cos(a) * 9.0; this.foes[i].think = 4.0; this.foes[i].act = ""; }
        }
        return true;
    }
    if id == "go" || id == "again" {
        sound("tap");
        return this.trek_play(if id == "go" && this.phase == "won" { this.night + 1 } else { this.night });
    }
    this.take(parse_int(id.sub_string(4)))
}

fn take(i) {
    let id = this.choice[i];
    this.powers[id] += 1;
    if id == "heart" { this.most += 1; this.hearts = min(this.hearts + 3, this.most); }
    this.choice = [];
    this.safe = max(this.safe, 0.8);
    sound("tap");
    if (this.owed ?? 0) > 0 { this.owed -= 1; if this.owed > 0 { this.offer(); } }
    true
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    if demo() {
        if this.demo_trek(seconds, 3, this.phase != "play") { return true; }
        if this.phase == "play" { this.demo_walk(min(seconds, 0.05)); }
    }
    this.catch_up(); if this.on_map() { return false; }
    this.wait = max(this.wait - seconds, 0.0);
    if this.phase != "play" { return this.wait > 0.0; }
    if this.choice.len() > 0 { return false; }
    seconds = min(seconds, 0.05);
    this.time += seconds;
    this.turn += 1;
    this.safe = max(this.safe - seconds, 0.0);
    this.walk(seconds);
    this.come(seconds);
    this.move_foes(seconds);
    this.land(seconds);
    this.shoot(seconds);
    this.gather(seconds);
    if this.gifts == () { this.gifts = []; this.spits = []; this.next_gift = this.time + 5.0; }
    this.give(seconds);
    this.spit(seconds);
    true
}

fn walk(seconds) {
    let push = this.steer();
    let dx = push[0];
    let dz = push[1];
    let much = distance(0, 0, dx, dz);
    this.vx = 0.0; this.vz = 0.0;
    if much < 0.05 { return; }
    let was = [this.x, this.z];
    this.way = [dx / much, dz / much];
    let pace = setting("pace") * (1.0 + this.powers.swift * 0.12) * min(much, 1.0) * seconds;
    this.x += this.way[0] * pace;
    this.z += this.way[1] * pace;
    let out = distance(0, 0, this.x, this.z);
    if out > edge() { this.x *= edge() / out; this.z *= edge() / out; }
    this.vx = (this.x - was[0]) / seconds; this.vz = (this.z - was[1]) / seconds;
}

// Now and then a gift lands a little way off, and doesn't stay long
fn give(seconds) {
    if this.phase != "play" { return; }
    if this.time >= this.next_gift {
        this.next_gift = this.time + 26.0;
        let a = random() * 6.2832;
        let x = this.x + sin(a) * 3.6;
        let z = this.z + cos(a) * 3.6;
        if distance(0, 0, x, z) > edge() - 1.0 { x = this.x - sin(a) * 3.6; z = this.z - cos(a) * 3.6; }
        let kind = if this.hearts < 3 && random(2) == 0 { "heart" } else { ["bomb", "magnet", "bomb", "heart"][random(4)] };
        this.gifts.push(#{ kind: kind, x: x, z: z, left: 14.0 });
        sound("find");
    }
    let i = 0;
    while i < this.gifts.len() {
        let g = this.gifts[i];
        this.gifts[i].left -= seconds;
        if distance(g.x, g.z, this.x, this.z) < 0.85 { this.gifts.remove(i); this.open_gift(g); continue; }
        if g.left <= 0.0 { this.gifts.remove(i); continue; }
        i += 1;
    }
}

fn open_gift(g) {
    sound("level");
    switch g.kind {
        "heart" => { this.hearts = min(this.hearts + 2, this.most); rise("+2 hearts", 0.5, 0.42, 0.08, "light"); burst(0.5, 0.75, "heart", 24); }
        "magnet" => { for i in 0..this.drops.len() { this.drops[i].x = this.x + sin(i * 1.0) * 1.1; this.drops[i].z = this.z + cos(i * 1.0) * 1.1; } rise("All the crystals!", 0.5, 0.42, 0.08, "crystal"); }
        _ => {
            for i in 0..this.foes.len() { let f = this.foes[i]; if distance(f.x, f.z, this.x, this.z) < 6.0 { this.foes[i].hp -= if f.kind == "K" { 60 } else { 40 }; this.foes[i].hurt = 0.3; } }
            this.spits = [];
            rise("Boom!", 0.5, 0.42, 0.12, "gold"); fireworks(["gold", "warn", "star", "gold"], 0.6); shake(0.7); sound("boom");
            this.clear();
        }
    }
}

fn spit(seconds) {
    if this.phase != "play" { return; }
    let i = 0;
    while i < this.spits.len() {
        let s = this.spits[i];
        s.x += s.dx * seconds; s.z += s.dz * seconds; s.left -= seconds;
        this.spits[i] = s;
        if s.left <= 0.0 { this.spits.remove(i); continue; }
        if this.safe <= 0.0 && distance(s.x, s.z, this.x, this.z) < 0.5 { this.spits.remove(i); this.hit(); if this.phase != "play" { return; } continue; }
        i += 1;
    }
}

fn throw_at(x, z, a, pace) { if this.spits.len() < 40 { this.spits.push(#{ x: x, z: z, dx: sin(a) * pace, dz: cos(a) * pace, left: 4.0 }); } }

// More come as the night goes on, from every side and out of reach.
fn come(seconds) {
    this.calm = max(this.calm - seconds, 0.0);
    if this.calm > 0.0 { return; }
    let night = setting("night");
    if this.time > night && !this.king {
        this.king = true;
        let hp = 350 + min(this.night, 20) * 200;
        this.add("K", hp);
        sound("boom");
        shake(0.6);
    }
    this.gap -= seconds;
    if this.gap > 0.0 || this.foes.len() >= 45 { return; }
    let late = min(this.time / night, 1.0);
    this.gap = (if this.king { 0.75 } else { 0.85 - late * 0.63 }) / (0.85 + min(this.night - 1, 12) * 0.12);
    let kind = random();
    let tough = 1.0 + late * (1.6 + min(this.night - 1, 10) * 1.4) + min(this.night - 1, 15) * 0.15;
    // Other nights have other goos: from the second some break in two, and from the third some spit, and from the fourth some blow up
    let odd = random();
    if this.night > 2 && odd < 0.1 && late > 0.2 { this.add("spitter", (3 * tough).to_int()); }
    else if this.night > 3 && odd > 0.92 && late > 0.15 { this.add("fizz", (2 * tough).to_int()); }
    else if this.night > 1 && odd < 0.24 && late > 0.1 { this.add("split", (2 * tough).to_int()); }
    else if kind < 0.12 && late > 0.35 { this.add("big", (7 * tough).to_int()); }
    else if kind < 0.4 && late > 0.15 { this.add("quick", max((1 * tough).to_int(), 1)); }
    else { this.add("walker", max((1.4 * tough).to_int(), 1)); }
}

fn add(kind, hp) {
    let a = random() * 6.2832;
    this.foes.push(#{ id: this.next_id, kind: kind, x: this.x + sin(a) * 9.5, z: this.z + cos(a) * 9.5, hp: hp, most: hp, hurt: 0.0, star: 0.0, think: 4.0, dx: 0.0, dz: 0.0, act: "", left: if kind == "K" { 1.6 } else { 0.0 }, step: 0 });
    this.next_id += 1;
}

fn wide(kind) { switch kind { "quick" => 0.55, "bit" => 0.45, "split" => 1.0, "spitter" | "fizz" => 0.9, "big" => 1.25, "K" => 2.3, _ => 0.8 } }

fn move_foes(seconds) {
    let n = this.foes.len();
    let orbit = this.powers.orbit;
    let around = [];
    for s in 0..orbit { let a = this.time * 3.0 + s * 6.2832 / orbit; around.push([this.x + sin(a) * 1.7, this.z + cos(a) * 1.7]); }
    for i in 0..n {
        let f = this.foes[i];
        let dx = this.x - f.x;
        let dz = this.z - f.z;
        let far = max(sqrt(dx * dx + dz * dz), 0.01);
        let half = wide(f.kind) / 2.0;
        f.hurt = max(f.hurt - seconds, 0.0);
        f.star = max(f.star - seconds, 0.0);
        let pace = switch f.kind { "quick" => 2.5, "bit" => 2.1, "spitter" => if far > 5.2 { 1.7 } else if far < 4.2 { -1.0 } else { 0.0 }, "big" => 1.25, "K" => 1.5, "fizz" => 2.0, _ => 1.7 };
        if f.hurt > 0.0 && f.kind != "K" { pace *= 0.3; }
        if f.act == () { f.act = ""; f.left = 1.0; f.step = 0; }
        f.left = max(f.left - seconds, 0.0);
        let tx = dx / far; let tz = dz / far;
        switch f.kind {
            "K" => { f = this.king_turn(f, dx, dz, far, seconds); if f.act != "" { pace = 0.0; } }
            // A quick one runs to where you're going, and so cuts you off
            "quick" => if far > 2.0 { let ax = dx + this.vx * 0.7; let az = dz + this.vz * 0.7; let long = max(sqrt(ax * ax + az * az), 0.1); tx = ax / long; tz = az / long; },
            // A big one stops, lifts a foot, and stomps. Two at once at most
            "big" => {
                if f.act == "" && f.left <= 0.0 && far < 1.9 && this.marked("stomp") < 2 { f.act = "lift"; f.left = 0.8; this.mark(f.x, f.z, 1.7, 0.8, f.id, "stomp"); }
                else if f.act == "lift" && f.left <= 0.0 { f.act = "dizzy"; f.left = 1.2; }
                else if f.act == "dizzy" && f.left <= 0.0 { f.act = ""; f.left = 1.6; }
                if f.act != "" { pace = 0.0; }
            }
            // One with a fuse lights it beside you
            "fizz" => {
                if f.act == "" && far < 1.5 { f.act = "lit"; f.left = 0.9; this.mark(f.x, f.z, 1.9, 0.9, f.id, "fizz"); }
                if f.act == "lit" { pace = 0.0; if f.left <= 0.0 { f.hp = 0; } }
            }
            // It stops, puffs up, and spits to where you'll be if you keep going
            "spitter" => {
                f.think -= seconds;
                if f.act == "puff" {
                    pace = 0.0;
                    if f.left <= 0.0 { f.act = ""; f.think = 2.8; this.throw_at(f.x, f.z, atan(f.dx, f.dz), 3.4); sound("shot"); }
                } else if f.think <= 0.0 && far < 7.0 && this.puffing() < 3 {
                    let t = far / 3.4 * 0.7; let ax = dx + this.vx * t; let az = dz + this.vz * t; let long = max(sqrt(ax * ax + az * az), 0.1);
                    f.act = "puff"; f.left = 0.7; f.dx = ax / long; f.dz = az / long;
                    this.foes[i].act = "puff";
                }
            }
            _ => {}
        }
        // (Later nights' goos are quicker)
        pace *= 1.0 + min(max(this.night - 2, 0), 8) * 0.05;
        f.x += tx * pace * seconds;
        f.z += tz * pace * seconds;
        // Pushed apart from a few others each moment, which is enough and stays quick
        for k in 1..4 {
            let j = (i + k * (1 + this.turn % 7)) % n;
            if j == i { continue; }
            let o = this.foes[j];
            let ox = f.x - o.x;
            let oz = f.z - o.z;
            let room = half + wide(o.kind) / 2.0;
            if abs(ox) < room && abs(oz) < room {
                let gap = max(sqrt(ox * ox + oz * oz), 0.05);
                if gap < room { f.x += ox / gap * min(room - gap, 0.08); f.z += oz / gap * min(room - gap, 0.08); }
            }
        }
        if f.star <= 0.0 { for s in around { if distance(f.x, f.z, s[0], s[1]) < half + 0.3 { f.star = 0.5; f.hurt = 0.18; f.hp -= (1 + orbit + this.powers.power) * if f.kind == "K" && f.act == "dizzy" { 2 } else { 1 }; } } }
        this.foes[i] = f;
        // (Nobody dizzy, or up in the air, hurts by a touch)
        if far < half + 0.3 && this.safe <= 0.0 && f.act != "dizzy" && f.act != "air" { this.hit(); if this.phase != "play" { return; } }
    }
    this.clear();
}

/* ---- What foes do, and the marks that show it first ---- */

fn mark(x, z, r, long, by, kind) { this.marks.push(#{ x: x, z: z, r: r, left: long, long: long, by: by, kind: kind }); sound("warn"); }
fn marked(kind) { let n = 0; for m in this.marks { if m.kind == kind { n += 1; } } n }
fn puffing() { let n = 0; for f in this.foes { if f.act == "puff" { n += 1; } } n }

// Things come down on their marks. Whoever made one takes it along when it's beaten
fn land(seconds) {
    if this.marks == () { this.marks = []; }
    if this.phase != "play" { return; }
    let i = 0;
    while i < this.marks.len() {
        let m = this.marks[i];
        if !this.foes.some(|f| f.id == m.by) && m.kind != "fizz" { this.marks.remove(i); continue; }
        this.marks[i].left -= seconds;
        if m.left - seconds > 0.0 { i += 1; continue; }
        this.marks.remove(i);
        let at = on_screen_at(m.x, m.z, this); burst(at.x, at.y, if m.kind == "fizz" { "gold" } else { "rock" }, 16);
        sound("boom"); shake(0.3);
        // (A fuse is no friend of theirs, either)
        if m.kind == "fizz" { for k in 0..this.foes.len() { let f = this.foes[k]; if f.kind != "K" && distance(f.x, f.z, m.x, m.z) < m.r { this.foes[k].hp -= 6 + this.night; this.foes[k].hurt = 0.3; } } }
        if this.safe <= 0.0 && distance(m.x, m.z, this.x, this.z) < m.r + 0.15 { this.hit(); if this.phase != "play" { return; } }
    }
    this.clear();
}

// Each king has moves of his own, one after another, and one more once half his hearts are gone
fn moves_of(f) {
    let all = [["charge", "leap"], ["charge", "call", "leap"], ["charge", "ring", "leap"], ["ring", "charge", "call", "leap"]][(this.night - 1) % 4];
    if f.hp * 2 < f.most { all.push(["ring", "ring", "charge", "ring"][(this.night - 1) % 4]); }
    all
}
fn king_turn(f, dx, dz, far, seconds) {
    if f.cross != true && f.hp * 2 < f.most { f.cross = true; sound("boom"); shake(0.5); rise("Now he's cross!", 0.5, 0.36, 0.08, "light"); }
    switch f.act {
        // Straight on, the way the marks pointed
        "dash" => { f.x += f.dx * 8.0 * seconds; f.z += f.dz * 8.0 * seconds; }
        // Up, and down on the mark
        "air" => { let part = min(seconds / max(f.left + seconds, 0.01), 1.0); f.x += (f.dx - f.x) * part; f.z += (f.dz - f.z) * part; }
        _ => {}
    }
    if f.left > 0.0 { return f; }
    let next = ["", 1.0];
    switch f.act {
        "" => {
            let all = this.moves_of(f); let what = all[f.step % all.len()]; f.step += 1;
            switch what {
                "charge" => { f.dx = dx / far; f.dz = dz / far; next = ["aim", 0.8]; sound("warn"); }
                "leap" => { f.dx = this.x; f.dz = this.z; next = ["air", 1.1]; this.mark(f.dx, f.dz, 2.0, 1.1, f.id, "leap"); }
                "call" => { next = ["call", 0.7]; sound("warn"); }
                _ => { next = ["swell", 0.9]; f.spin = random() * 0.7; sound("warn"); }
            }
        }
        "aim" => { next = ["dash", 0.7]; }
        "call" => {
            for k in 0..3 { this.add("bit", 2 + this.night / 2); let last = this.foes.len() - 1; this.foes[last].x = f.x + sin(k * 2.1) * 1.9; this.foes[last].z = f.z + cos(k * 2.1) * 1.9; }
            next = ["dizzy", 0.8];
        }
        "swell" => { for k in 0..8 { this.throw_at(f.x, f.z, k * 0.7854 + (f.spin ?? 0.0), 2.8); } sound("shot"); next = ["dizzy", 1.2]; }
        // (Worn out for a moment, which is the time to stay close)
        "dash" | "air" => { next = ["dizzy", 1.5]; }
        _ => { next = ["", if f.cross == true { 1.1 } else { 1.9 }]; }
    }
    f.act = next[0]; f.left = next[1];
    f
}

fn hit() {
    this.hearts -= 1;
    this.safe = 1.6;
    let at = on_screen_at(this.x, this.z, this);
    burst(at.x, at.y, "hero", 16);
    rise("-1", at.x, at.y - 0.05, 0.09, "warn");
    shake(0.5);
    if this.hearts > 0 { sound("ouch"); return; }
    this.phase = "lost"; this.wait = 0.7; this.stick_up();
    sound("lose");
}

// Takes away the beaten, which leave crystals.
fn clear() {
    let i = 0;
    while i < this.foes.len() {
        let f = this.foes[i];
        if f.hp > 0 {
            // The ones left far behind come round again
            if f.kind != "K" && distance(f.x, f.z, this.x, this.z) > 13.0 { let a = random() * 6.2832; this.foes[i].x = this.x + sin(a) * 9.5; this.foes[i].z = this.z + cos(a) * 9.5; }
            i += 1;
            continue;
        }
        this.foes.remove(i);
        this.beaten += 1;
        // (Popped before its fuse was out, it only hurts its own)
        if f.kind == "fizz" && f.act != "lit" { for k in 0..this.foes.len() { let o = this.foes[k]; if o.kind != "K" && distance(o.x, o.z, f.x, f.z) < 1.7 { this.foes[k].hp -= 4 + this.night / 2; this.foes[k].hurt = 0.3; } } sound("boom"); i = 0; }
        if f.kind == "split" { for k in [-1, 1] { this.add("bit", 1 + this.night / 2); let last = this.foes.len() - 1; this.foes[last].x = f.x + k * 0.4; this.foes[last].z = f.z; } }
        let at = on_screen_at(f.x, f.z, this);
        if at.x > -0.1 && at.x < 1.1 { burst(at.x, at.y, color_of(f.kind), if f.kind == "K" { 60 } else { 9 }); }
        sound("pop");
        if f.kind == "K" {
            this.stars = max(3 - (this.fell ?? 0), 1); this.catch_up(); this.trek.level = this.night; this.trek_won(this.stars); this.spits = []; this.marks = [];
            this.phase = "won"; this.wait = 0.9; this.stick_up();
            sound("win"); shake(0.8);
            return;
        }
        // (Only so many lie around. More make the last one worth more)
        let worth = if f.kind == "big" { 4 } else if f.kind == "spitter" || f.kind == "fizz" { 3 } else { 1 };
        if this.drops.len() < 40 { this.drops.push(#{ x: f.x, z: f.z, n: worth }); } else { this.drops[39].n += worth; }
    }
}

fn color_of(kind) { switch kind { "K" => "king", "bit" => "split", _ => kind } }

fn shoot(seconds) {
    if this.phase != "play" { return; }
    let i = 0;
    let hurts = 1 + this.powers.power;
    while i < this.shots.len() {
        let s = this.shots[i];
        s.x += s.dx * 9.0 * seconds;
        s.z += s.dz * 9.0 * seconds;
        s.left -= seconds;
        for j in 0..this.foes.len() {
            let f = this.foes[j];
            let near = wide(f.kind) / 2.0 + 0.2;
            if abs(f.x - s.x) > near || abs(f.z - s.z) > near || f.hp <= 0 || s.hit.contains(f.id) { continue; }
            if f.act == "air" { continue; }
            this.foes[j].hp -= hurts * if f.kind == "K" && f.act == "dizzy" { 2 } else { 1 };
            this.foes[j].hurt = 0.14;
            sound("hit");
            s.hit.push(f.id);
            if s.hit.len() > this.powers.pierce { s.left = 0.0; break; }
        }
        if s.left <= 0.0 { this.shots.remove(i); continue; }
        this.shots[i] = s;
        i += 1;
    }
    this.clear();
    this.fire -= seconds;
    if this.fire > 0.0 || this.phase != "play" { return; }
    let best = 7.5;
    let at = ();
    for f in this.foes { let d = distance(f.x, f.z, this.x, this.z); if d < best { best = d; at = f; } }
    if at == () { return; }
    this.fire = 0.62 / (1.0 + this.powers.rate * 0.4);
    let way = atan(at.x - this.x, at.z - this.z);
    let n = 1 + this.powers.many;
    for k in 0..n {
        let a = way + (k - (n - 1) / 2.0) * 0.2;
        if this.shots.len() < 36 { this.shots.push(#{ x: this.x + sin(a) * 0.4, z: this.z + cos(a) * 0.4, dx: sin(a), dz: cos(a), left: 0.95, hit: [] }); }
    }
    sound("shot");
}

fn gather(seconds) {
    if this.phase != "play" { return; }
    let reach = 1.2 + this.powers.reach * 0.9;
    let i = 0;
    while i < this.drops.len() {
        let d = this.drops[i];
        let far = distance(d.x, d.z, this.x, this.z);
        if far < 0.5 { this.points += d.n; this.drops.remove(i); sound("find"); continue; }
        if far < reach { let go_by = min(9.0 * seconds / far, 1.0); this.drops[i].x += (this.x - d.x) * go_by; this.drops[i].z += (this.z - d.z) * go_by; }
        i += 1;
    }
    if this.points < this.needed() { return; }
    this.points -= this.needed();
    this.level += 1;
    this.offer();
    this.stick_up();
    sound("level");
}

// Three upgrades to choose from
fn offer() {
    let open = [];
    for p in content("powers") { if this.powers[p.id] < 5 { open.push(p.id); } }
    open = shuffled(open);
    this.choice = [];
    for i in 0..min(3, open.len()) { this.choice.push(open[i]); }
}

fn finished() { false }

fn status() {
    let left = max(setting("night") - this.time, 0.0).ceiling().to_int();
    "Night " + this.night + ". " + this.hearts + (if this.hearts == 1 { " heart" } else { " hearts" }) + ". " + (if this.phase == "won" { "The king is beaten" } else if this.phase == "lost" { "Out of hearts" } else if this.king { "The king is here" } else { minutes(left) + " until the king" })
}

/* ---- A demo ---- */

// Every night is well under way when it opens, with some upgrades, so the king is never far off. It keeps away from whoever is close, partly
// to the side so that it circles, and goes for crystals and gifts
fn demo_walk(seconds) {
    if this.time < 1.0 && !this.king {
        this.time = setting("night") - 38.0; this.next_gift = this.time + 8.0;
        this.powers.many = 2; this.powers.rate = 3; this.powers.orbit = 2; this.powers.power = 2; this.powers.heart = 2; this.most += 2; this.hearts = this.most; this.level = 10;
    }
    if this.choice.len() > 0 {
        this.auto.pick = (this.auto.pick ?? 0.0) + seconds;
        if this.auto.pick > 1.8 { this.take(this.demo_choice()); this.auto.pick = 0.0; }
        return;
    }
    let dx = -this.x * 0.012; let dz = -this.z * 0.012;
    for f in this.foes {
        let fx = this.x - f.x; let fz = this.z - f.z;
        let near = if f.kind == "K" { 5.0 } else { 3.2 };
        if abs(fx) > near || abs(fz) > near { continue; }
        let far = max(sqrt(fx * fx + fz * fz), 0.1);
        if far < near { let push = (near - far) / far / far; dx += (fx - fz * 0.5) * push; dz += (fz + fx * 0.5) * push; }
    }
    for m in this.marks ?? [] { let fx = this.x - m.x; let fz = this.z - m.z; let far = max(distance(0, 0, fx, fz), 0.1); if far < m.r + 0.7 { dx += fx / far * 2.4 + 0.05; dz += fz / far * 2.4; } }
    // (Out of the way of a charge, to the side it's on already)
    for f in this.foes { if f.kind == "K" && (f.act == "aim" || f.act == "dash") { let fx = this.x - f.x; let fz = this.z - f.z; let side = fz * f.dx - fx * f.dz; let on = fx * f.dx + fz * f.dz; if on > -1.0 && abs(side) < 2.2 { let s = if side < 0.0 { -2.0 } else { 2.0 }; dx += -f.dz * s; dz += f.dx * s; } } }
    for s in this.spits { let fx = this.x - s.x; let fz = this.z - s.z; let far = max(distance(0, 0, fx, fz), 0.1); if far < 1.8 { dx += (fx - s.dz * 0.4) / far * 0.6; dz += (fz + s.dx * 0.4) / far * 0.6; } }
    let to = (); let best = 99.0;
    for d in this.drops { let far = distance(d.x, d.z, this.x, this.z); if far < best { best = far; to = d; } }
    for g in this.gifts { if distance(g.x, g.z, this.x, this.z) < 6.0 { to = g; best = distance(g.x, g.z, this.x, this.z); } }
    if to != () { dx += (to.x - this.x) / max(best, 0.1) * 0.5; dz += (to.z - this.z) / max(best, 0.1) * 0.5; }
    let much = distance(0, 0, dx, dz);
    if much > 0.02 { this.demo_steer(dx / much, dz / much); } else { this.demo_steer(0.0, 0.0); }
}
fn demo_choice() { for good in ["many", "rate", "power", "orbit", "pierce", "heart", "swift", "reach"] { let i = this.choice.index_of(good); if i >= 0 { return i; } } 0 }

/* ---- Drawing ---- */

fn look() {
    let x = this.x * 1.0;
    let z = this.z * 1.0;
    camera(x, 10.5, z + 7.4, x, 0.0, z - 0.2, 40);
}

fn on_screen_at(x, z, game) {
    game.look();
    let at = on_screen(x, 0.4, z);
    if at == () { #{ x: -1.0, y: -1.0 } } else { at }
}

fn draw() {
    this.catch_up();
    this.look();
    sky(this.tint("sky"), this.tint("low"));
    haze(this.tint("low"), 15.0, 27.0);
    solid_block(#{ x: 0, y: -0.5, z: 0, w: 70, h: 1, d: 70, color: this.tint("grass"), look: "grass" });
    this.field();
    let t = this.time;
    for d in this.drops {
        if abs(d.x - this.x) > 7.0 { continue; }
        solid_can(#{ x: d.x, y: 0.42 + sin(t * 4.0 + d.x) * 0.06, z: d.z, w: 0.26, h: 0.24, top: 0, turn: t * 120.0, color: "crystal", look: "glow" });
        solid_can(#{ x: d.x, y: 0.2 + sin(t * 4.0 + d.x) * 0.06, z: d.z, w: 0.26, h: 0.2, top: 0, tilt: 180, turn: t * 120.0, color: "crystal", look: "glow" });
    }
    for f in this.foes {
        if abs(f.x - this.x) > 8.0 { continue; }
        let size = wide(f.kind) * 1.05;
        let turn = atan(this.x - f.x, this.z - f.z) * 57.29578;
        let shiver = 0.0; let up = 0.0; let act = f.act ?? ""; let tall = 0.94;
        switch act {
            "aim" => {
                shiver = sin(t * 60.0) * 0.07; turn = atan(f.dx, f.dz) * 57.29578;
                // Where he's about to charge
                for k in 1..8 { solid_can(#{ x: f.x + f.dx * k * 0.85, y: 0.03, z: f.z + f.dz * k * 0.85, w: 0.4, h: 0.04, color: "warn", look: "glow" }); }
            }
            "air" => { up = sin(limit((1.1 - f.left) / 1.1, 0.0, 1.0) * 3.14159) * 3.2; }
            "swell" => {
                size *= 1.0 + (0.9 - f.left) * 0.22; shiver = sin(t * 50.0) * 0.05;
                for k in 0..8 { let a = k * 0.7854 + (f.spin ?? 0.0); for j in 2..5 { solid_can(#{ x: f.x + sin(a) * j * 0.8, y: 0.03, z: f.z + cos(a) * j * 0.8, w: 0.3, h: 0.04, color: "warn", look: "glow" }); } }
            }
            "call" => { up = abs(sin(t * 14.0)) * 0.3; }
            "lift" => { up = (0.8 - f.left) * 0.7; tall = 1.1; }
            "lit" => { size *= 1.0 + (0.9 - f.left) * 0.35; shiver = sin(t * 70.0) * 0.05; }
            "puff" => {
                size *= 1.0 + (0.7 - f.left) * 0.5; turn = atan(f.dx, f.dz) * 57.29578;
                for k in 1..6 { solid_can(#{ x: f.x + f.dx * k * 0.75, y: 0.03, z: f.z + f.dz * k * 0.75, w: 0.2, h: 0.03, color: "warn", look: "glow" }); }
            }
            "dizzy" => { tall = 0.78; for k in 0..3 { let a = t * 5.0 + k * 2.094; solid_star(#{ x: f.x + sin(a) * size * 0.45, y: size * 0.98, z: f.z + cos(a) * size * 0.45, w: 0.26, h: 0.26, d: 0.08, turn: t * 200.0, color: "star", look: "glow" }); } }
            _ => {}
        }
        solid_goo(#{ name: "f" + f.id, x: f.x + shiver, y: up, z: f.z, w: size, h: size * tall, turn: turn, color: if f.hurt > 0.0 { mix(color_of(f.kind), "light", 0.6) } else if act == "lit" && (t * 12.0).to_int() % 2 == 0 { "warn" } else { color_of(f.kind) },
            mood: if act == "dizzy" { "dizzy" } else if f.hurt > 0.0 || act == "lit" { "surprised" } else { "angry" }, eyes: switch f.kind { "quick" | "bit" => "one", "K" | "spitter" => "slits", _ => "round" },
            wears: switch f.kind { "big" => ["horns"], "K" => ["crown", "cape"], "quick" => ["sprout"], "spitter" => ["wizard_hat"], _ => [] } });
        if f.kind == "fizz" { solid_can(#{ x: f.x + shiver, y: up + size * 1.02, z: f.z, w: 0.09, h: 0.3, roll: -18, color: "trunk" }); solid_ball(#{ x: f.x + shiver + 0.06, y: up + size * 1.02 + 0.2, z: f.z, size: if act == "lit" { 0.3 + sin(t * 40.0) * 0.08 } else { 0.13 }, color: "gold", look: "glow" }); }
    }
    // Where something is about to land: a rim, and a plate that grows to meet it
    for m in this.marks ?? [] {
        let full = limit(1.0 - m.left / m.long, 0.05, 1.0);
        solid_can(#{ x: m.x, y: 0.02, z: m.z, w: m.r * 2.0, h: 0.03, color: "#ff5a5a55" });
        solid_can(#{ x: m.x, y: 0.05, z: m.z, w: m.r * 2.0 * full, h: 0.03, color: "#ff5a5a99" });
        for k in 0..12 { let a = k * 0.5236 + 0.2; solid_ball(#{ x: m.x + sin(a) * m.r, y: 0.08, z: m.z + cos(a) * m.r, w: 0.2, h: 0.12, color: "light", look: "glow" }); }
    }
    for g in this.gifts ?? [] {
        // (It blinks before it goes)
        if g.left < 3.0 && (g.left * 6.0).to_int() % 2 == 0 { continue; }
        let y = 0.42 + sin(t * 3.0) * 0.07;
        for k in 0..8 { let a = k * 0.785 + t; solid_ball(#{ x: g.x + sin(a) * 0.72, y: 0.05, z: g.z + cos(a) * 0.72, w: 0.13, h: 0.06, color: "gold", look: "glow" }); }
        switch g.kind {
            "bomb" => { solid_ball(#{ x: g.x, y: y, z: g.z, size: 0.66, color: "ink" }); solid_can(#{ x: g.x + 0.12, y: y + 0.36, z: g.z, w: 0.09, h: 0.24, roll: -25, color: "trunk" }); solid_ball(#{ x: g.x + 0.18, y: y + 0.52, z: g.z, size: 0.17 + sin(t * 20.0) * 0.04, color: "gold", look: "glow" }); }
            "magnet" => { for k in [-1, 1] { solid_block(#{ x: g.x + k * 0.2, y: y + 0.08, z: g.z, w: 0.18, h: 0.36, d: 0.2, color: "warn" }); solid_block(#{ x: g.x + k * 0.2, y: y + 0.33, z: g.z, w: 0.18, h: 0.16, d: 0.2, color: "light" }); } solid_block(#{ x: g.x, y: y - 0.13, z: g.z, w: 0.58, h: 0.2, d: 0.2, round: 0.08, color: "warn" }); }
            _ => { for k in [-1, 1] { solid_ball(#{ x: g.x + k * 0.15, y: y + 0.12, z: g.z, w: 0.38, h: 0.38, d: 0.28, color: "heart", look: "glow" }); } solid_can(#{ x: g.x, y: y - 0.12, z: g.z, w: 0.6, h: 0.4, d: 0.28, top: 0, tilt: 180, color: "heart", look: "glow" }); }
        }
    }
    for s in this.spits ?? [] { solid_ball(#{ x: s.x, y: 0.42, z: s.z, size: 0.36, color: "warn", look: "glow" }); solid_can(#{ x: s.x, y: 0.03, z: s.z, w: 0.36, h: 0.03, color: "ink" }); }
    for s in this.shots {
        solid_ball(#{ x: s.x, y: 0.42, z: s.z, size: 0.3, color: "shot", look: "glow" });
        solid_ball(#{ x: s.x - s.dx * 0.24, y: 0.42, z: s.z - s.dz * 0.24, size: 0.18, color: "shot", look: "glow" });
    }
    let stars = this.powers.orbit;
    for s in 0..stars { let a = t * 3.0 + s * 6.2832 / stars; solid_star(#{ x: this.x + sin(a) * 1.7, y: 0.5, z: this.z + cos(a) * 1.7, w: 0.6, h: 0.6, d: 0.2, turn: t * 240.0, color: "star", look: "glow" }); }
    // (Blinks while nothing can hurt it)
    if this.safe <= 0.0 || this.phase != "play" || this.choice.len() > 0 || (this.time * 9.0).to_int() % 3 != 0 {
        solid_goo(#{ name: "hero", x: this.x, y: 0, z: this.z, w: 0.95, h: 0.95, turn: atan(this.way[0], this.way[1]) * 57.29578, color: "hero", mood: if this.phase == "lost" { "dizzy" } else if this.phase == "won" { "joy" } else if this.safe > 0.8 { "worried" } else { "happy" }, wears: ["cape", "wand"] });
    }
    if this.on_map() { this.draw_trek(); } else { this.over(); }
}

// Trees around the field, with rocks and flowers in it, always in the same places
fn field() {
    for i in 0..44 {
        let a = i * 0.1428;
        let out = edge() + 1.6 + (i * 7 % 5) * 0.5;
        let x = sin(a) * out;
        let z = cos(a) * out;
        if abs(x - this.x) > 11.0 || z - this.z > 7.0 { continue; }
        solid_tree(#{ x: x, y: -0.05, z: z, w: 2.1, h: 2.7 + (i % 3) * 0.3, color: if i % 3 == 0 { this.tint("leaves2") } else { this.tint("leaves") }, trunk: "trunk", seed: i });
    }
    // An old stone circle in the middle, half grown over, with paths of flagstones that wind out from it
    if model("stones" + this.tint("rock")) {
        let rock = this.tint("rock"); let light = mix(rock, "light", 0.22);
        solid_can(#{ x: 0, y: 0.0, z: 0, w: 1.7, h: 0.09, round: 0.03, color: light, look: "stone" });
        for ring in 0..3 { let many = 8 + ring * 6; let r = 1.4 + ring * 0.92; for k in 0..many {
            if luck(k * 5 + ring * 31) < 0.12 + ring * 0.14 { continue; }
            let a = k * 6.2832 / many + ring * 0.2;
            solid_block(#{ x: sin(a) * r, y: 0.0, z: cos(a) * r, w: 6.2832 * r / many - 0.12, h: 0.07 + luck(k + ring * 9) * 0.04, d: 0.78, round: 0.035, turn: a * 57.29578, color: if (k + ring) % 3 == 0 { light } else { rock }, look: "stone" });
        } }
        for way in 0..5 { for k in 0..13 {
            if luck(way * 17 + k * 3) < 0.2 { continue; }
            let r = 4.4 + k * 0.82; let a = way * 1.2566 + 0.4 + sin(k * 0.55 + way) * 0.16;
            solid_can(#{ x: sin(a) * r, y: 0.0, z: cos(a) * r, w: 0.6 + luck(way + k * 7) * 0.32, h: 0.08, round: 0.03, color: if k % 3 == 0 { light } else { rock }, look: "stone" });
        } }
        end_model();
    }
    solid_model("stones" + this.tint("rock"), #{ x: 0, y: 0, z: 0 });
    for i in 1..130 {
        let x = sin(i * 12.9) * 14.6;
        let z = cos(i * 7.7) * 14.6;
        if abs(x - this.x) > 7.5 || z - this.z > 5.5 || z - this.z < -14.0 { continue; }
        switch i % 9 {
            0 => { solid_ball(#{ x: x, y: 0.08, z: z, w: 0.95, h: 0.7, d: 0.75, turn: i * 40, color: this.tint("rock"), look: "stone" }); solid_ball(#{ x: x + 0.5, y: 0.03, z: z + 0.15, w: 0.45, h: 0.32, d: 0.4, color: this.tint("rock"), look: "stone" }); }
            3 => { solid_ball(#{ x: x, y: 0.2, z: z, w: 0.9, h: 0.75, color: this.tint("leaves"), look: "grass" }); solid_ball(#{ x: x + 0.42, y: 0.12, z: z + 0.1, size: 0.55, color: this.tint("leaves2"), look: "grass" }); }
            // Mushrooms that glow in the dusk
            6 => for k in 0..3 {
                let mx = x + sin(k * 2.1) * 0.28;
                let mz = z + cos(k * 2.1) * 0.24;
                let tall = 0.24 + k * 0.09;
                solid_can(#{ x: mx, y: tall / 2, z: mz, w: 0.1, h: tall, color: "light" });
                solid_ball(#{ x: mx, y: tall, z: mz, w: 0.3 + k * 0.05, h: 0.2, color: "cap", look: "glow" });
            },
            _ => for k in 0..4 { solid_ball(#{ x: x + sin(k * 1.6 + i) * 0.22, y: 0.1, z: z + cos(k * 1.6 + i) * 0.22, w: 0.15, h: 0.1, color: if i % 2 == 0 { "petal" } else { "star" } }); }
        }
    }
}

fn over() {
    rect(0.03, 0.03, 0.81, 0.05, 0.025, "shade");
    if this.phase == "play" && this.choice.len() == 0 { draw_map_button(map_button()); }
    let full = min(this.points * 1.0 / this.needed(), 1.0);
    if full > 0.03 { rect(0.036, 0.036, 0.798 * full, 0.038, 0.019, "crystal"); }
    text("Level " + this.level, 0.435, 0.056, 0.036, "light");
    rect(0.03, 0.095, 0.03 + this.most * 0.062, 0.078, 0.036, "shade");
    for i in 0..this.most { picture("heart", 0.045 + i * 0.062, 0.106, 0.056, 0.056, if i < this.hearts { "heart" } else { "faint" }, 0); }
    let left = max(setting("night") - this.time, 0.0).ceiling().to_int();
    rect(0.76, 0.135, 0.21, 0.078, 0.036, "shade");
    text(if this.king { "King!" } else { minutes(left) }, 0.865, 0.175, 0.05, "light");
    for f in this.foes {
        if f.kind == "K" {
            rect(0.27, 0.178, 0.46, 0.066, 0.033, "shade"); text(this.king_name(), 0.5, 0.213, 0.048, "light");
            rect(0.15, 0.245, 0.7, 0.04, 0.02, "shade");
            rect(0.157, 0.252, max(0.686 * f.hp / f.most, 0.03), 0.026, 0.012, "warn");
        }
    }
    if this.time < 5.0 && this.phase == "play" && this.choice.len() == 0 { rect(0.3, 0.3, 0.4, 0.1, 0.05, "shade"); text("Night " + this.night, 0.5, 0.352, 0.06, "light"); }
    if this.stick != () {
        this.draw_stick();
    } else if this.time < 6.0 && this.phase == "play" {
        draw_stick_hint(0.5, 1.38);
    }
    if this.choice.len() > 0 {
        rect(0.04, 0.33, 0.92, 0.92, 0.06, "shade");
        text(if (this.owed ?? 0) > 1 { "Choose, and " + (this.owed - 1) + " more" } else { "Choose an upgrade" }, 0.5, 0.405, 0.068, "light");
        for i in 0..this.choice.len() {
            let p = about(this.choice[i]);
            let y = 0.48 + i * 0.25;
            let g = grow("card" + this.level + "-" + i);
            rect(0.5 - 0.41 * g, y, 0.82 * g, 0.22, 0.045, "panel");
            if g < 0.85 { continue; }
            if demo() && (this.auto.pick ?? 0.0) > 0.8 && i == this.demo_choice() { frame(0.085, y - 0.005, 0.83, 0.23, 0.05, 0.014, "star"); }
            icon(p.id, 0.205, y + 0.11, p.color);
            text_left(p.name, 0.33, y + 0.075, 0.056, "ink");
            text_left(p.says, 0.33, y + 0.128, 0.034, "soft");
            for k in 0..5 { plain_oval(0.33 + k * 0.045, y + 0.165, 0.028, 0.028, if k < this.powers[p.id] { p.color } else if k == this.powers[p.id] { mix(p.color, "light", 0.5) } else { "card" }); }
        }
    }
    if this.phase != "play" && this.wait <= 0.0 {
        let won = this.phase == "won";
        draw_card(if won { #{ title: "The king is beaten!", good: true, goo: "hero", stars: this.stars ?? 1, says: counted(this.beaten, "goo") + " beaten. Stars so far: " + this.trek_total() } } else { #{ title: "Out of hearts", good: false, goo: "hero", mood: "dizzy", says: "Get up with all you have, for a star less" } }, this.buttons());
    }
}

fn icon(id, x, y, color) {
    oval(x - 0.075, y - 0.075, 0.15, 0.15, color);
    switch id {
        "rate" => for k in 0..3 { oval(x - 0.055 + k * 0.036, y - 0.018, 0.036, 0.036, "light"); },
        "many" => for k in 0..3 { oval(x - 0.018 + (k - 1) * 0.038, y - 0.02 - (if k == 1 { 0.022 } else { -0.008 }), 0.038, 0.038, "light"); },
        "power" => oval(x - 0.04, y - 0.04, 0.08, 0.08, "light"),
        "pierce" => { line(x - 0.05, y, x + 0.03, y, 0.014, "light"); line(x + 0.015, y - 0.025, x + 0.045, y, 0.014, "light"); line(x + 0.015, y + 0.025, x + 0.045, y, 0.014, "light"); }
        "orbit" => { ring(x - 0.05, y - 0.05, 0.1, 0.1, 0.009, "light"); oval(x + 0.022, y - 0.055, 0.04, 0.04, "light"); oval(x - 0.017, y - 0.017, 0.034, 0.034, "light"); }
        "swift" => for k in 0..2 { line(x - 0.035 + k * 0.034, y - 0.032, x - 0.004 + k * 0.034, y, 0.014, "light"); line(x - 0.035 + k * 0.034, y + 0.032, x - 0.004 + k * 0.034, y, 0.014, "light"); },
        "reach" => { ring(x - 0.055, y - 0.055, 0.11, 0.11, 0.008, "light"); ring(x - 0.033, y - 0.033, 0.066, 0.066, 0.008, "light"); oval(x - 0.013, y - 0.013, 0.026, 0.026, "light"); }
        _ => picture("heart", x - 0.045, y - 0.04, 0.09, 0.09, "light", 0)
    }
}
