// Goo Vacuum. Things are #{ kind, x, z, s }, where s is how wide they are, and goos are the same with a way they go. Anything
// up to `fits()` of the player's own width is pulled in. Places are x across and z down, with the middle at 0.
// A stage is done when the bar is full. It gives a star for that, one for time left over, and one for the golden goo.

fn start(puzzle) {
    let game = #{ stage: 1, trek: new_trek() };
    game.begin();
    game
}

fn journey() { let pages = []; for i in 0..5 { pages.push("Stages " + (i * 8 + 1) + " to " + (i * 8 + 8)); } #{ pages: pages, each: 8, called: "Stage", daily: false, back: "Back" } }
// A game kept from before there was a map
fn catch_up() { if this.trek == () { this.trek = trek_from(this.stage, this.phase == "won", this.sum ?? 0); } }
fn begin(n) { this.stage = n; this.begin(); }

fn begin() {
    this.phase = "play"; this.time = 0.0; this.newest = -9.0; this.named = -9.0; this.wait = 0.0; this.x = 0.0; this.z = 0.0; this.way = [0.3, 1.0]; this.size = 1.0; this.zoom = 1.0; this.safe = 0.0;
    this.stick_up(); this.got = 0.0; this.things = []; this.goos = []; this.eaten = 0; this.turn = 0; this.more = 0.0; this.late = false; this.golden = false; this.chain = 0; this.last = -9.0; this.strong = 0.0; this.stars = 0;
    let out = this.edge();
    // Gardens of small things, then the larger ones wherever there's room
    for g in 0..9 {
        let a = g * 0.6981 + random() * 0.4;
        let far = if g < 3 { 2.6 + random() * 1.5 } else { 4.0 + random() * (out - 5.0) };
        if g < 3 { a = g * 2.1; }
        for i in 0..8 {
            let kind = ["flower", "flower", "mushroom", "gem", "mushroom", "flower", "rock", "gem"][i];
            this.things.push(#{ kind: kind, x: sin(a) * far + (random() - 0.5) * 3.0, z: cos(a) * far + (random() - 0.5) * 3.0, s: wide(kind) });
        }
    }
    // Each kind of place has its own things
    let own = [["bush", "house"], ["cactus", "tent"], ["pumpkin", "house"], ["snowman", "igloo"]][this.land() - 1];
    for kind in [own[0], "tree", own[1], "tower", "clock", "magnet"] {
        for i in 0..(switch kind { "tree" => 11, "house" | "tent" | "igloo" => 5, "tower" => 3, "clock" | "magnet" => 1 + this.stage % 2, _ => 15 }) {
            for tries in 0..12 {
                let a = random() * 6.2832;
                let far = 3.5 + random() * (out - 4.5);
                let x = sin(a) * far;
                let z = cos(a) * far;
                let room = true;
                for t in this.things { if t.s > 0.8 && distance(t.x, t.z, x, z) < (t.s + wide(kind)) * 0.6 { room = false; break; } }
                if room { this.things.push(#{ kind: kind, x: x, z: z, s: wide(kind), seed: i }); break; }
            }
        }
    }
    for i in 0..6 + min(this.stage, 10) {
        let a = i * 2.4;
        let far = 6.5 + random() * (out - 7.5);
        this.goos.push(#{ id: i, x: sin(a) * far, z: cos(a) * far, s: [0.5, 0.7, 1.2, 0.6, 1.7, 0.8, 1.4, 2.1][i % 8], to: random() * 6.28, think: 0.0 });
    }
    // The golden one keeps its distance
    let a = random() * 6.2832;
    this.goos.push(#{ id: 99, x: sin(a) * out * 0.6, z: cos(a) * out * 0.6, s: 1.2, to: a, think: 0.0, gold: true });
    this.all = 0.0;
    for t in this.things { this.all += t.s * t.s; }
    for g in this.goos { this.all += g.s * g.s; }
}

fn land() { (this.stage - 1) % 4 + 1 }
fn wide(kind) { switch kind { "clock" | "magnet" => 0.5, "cactus" | "pumpkin" | "snowman" => 0.95, "tent" | "igloo" => 2.1, "flower" => 0.3, "mushroom" => 0.4, "gem" => 0.45, "rock" => 0.65, "bush" => 0.95, "tree" => 1.5, "house" => 2.1, _ => 2.5 } }
fn edge() { min(11.0 + this.stage * 0.5, 16.0) }
fn fits() { this.size * 0.88 }
fn goal() { min(0.42 + this.stage * 0.04, 0.8) }
fn reach() { this.size * 0.5 + 0.75 + (if (this.strong ?? 0.0) > 0.0 { 1.5 } else { 0.0 }) }
fn part() { min(this.got / this.all, 1.0) }

/* ---- Steering ---- */

fn on_press(x, y) {
    if this.phase != "play" || this.on_map() { return false; }
    this.stick_down(x, y);
    true
}

fn on_move(x, y) {
    this.stick_move(x, y);
    true
}

fn on_release(x, y) { this.stick_up(); true }

fn buttons() { if this.phase == "won" { [["on", "Stage " + (this.stage + 1)], ["again", "Again", "Play this stage again"], ["map", "Map"]] } else { [["more", "Keep Going"], ["again", "Again", "Start this stage again"], ["map", "Map"]] } }
// (Small, and out of the way of a thumb)
fn map_button() { #{ id: "map", x: 0.6, y: 0.022, w: 0.1, h: 0.1, label: "Map of the stages" } }
fn spots() { this.catch_up(); if this.on_map() { return this.trek_spots(); } if this.phase == "play" { [map_button()] } else if this.wait > 0.0 { [] } else { card_spots(this.buttons()) } }

fn on_spot(id) {
    this.catch_up();
    if this.on_map() { return this.trek_spot(id); }
    sound("tap");
    this.trek.level = this.stage;
    if id == "map" { this.stick_up(); this.open_trek(); return "keep"; }
    if id == "more" { this.more = (this.more ?? 0.0) + 25.0; this.late = true; this.phase = "play"; return true; }
    if id == "on" && this.phase == "won" { return this.trek_play(this.stage + 1); }
    this.begin();
    true
}

fn on_key(key) { this.catch_up(); if this.on_map() { this.trek_key(key) } else if key == "m" && this.spots().some(|s| s.id == "map") { this.on_spot("map") } else { this.phase == "play" && (key == " " || key == "Enter") } }

/* ---- Each moment ---- */

fn on_frame(seconds) {
    if demo() {
        if this.demo_trek(seconds, 3, this.phase != "play") { return true; }
        if this.phase == "play" { this.demo_walk(min(seconds, 0.05)); }
    }
    this.catch_up(); if this.on_map() { return false; }
    this.wait = max(this.wait - seconds, 0.0);
    if this.phase != "play" { return this.wait > 0.0; }
    seconds = min(seconds, 0.05);
    this.time += seconds;
    this.turn += 1;
    this.safe = max(this.safe - seconds, 0.0);
    this.strong = max((this.strong ?? 0.0) - seconds, 0.0);
    this.zoom += (1.0 + (this.size - 0.9) * 0.42 - this.zoom) * min(seconds * 2.0, 1.0);
    this.walk(seconds);
    this.pull_in(seconds);
    this.move_goos(seconds);
    if this.part() >= this.goal() {
        this.stars = 1 + (if this.golden == true { 1 } else { 0 }) + (if this.late != true && this.left() >= 10 { 1 } else { 0 });
        this.catch_up(); this.trek.level = this.stage; this.trek_won(this.stars);
        this.phase = "won"; this.wait = 0.9; this.stick_up();
        sound("win");
        fireworks(["hero", "yellow", "good", "foe"], 0.5);
    } else if this.time >= this.limit() {
        this.phase = "lost"; this.wait = 0.6; this.stick_up();
        sound("lose");
    }
    true
}

fn walk(seconds) {
    let push = this.steer();
    let dx = push[0];
    let dz = push[1];
    let much = distance(0, 0, dx, dz);
    if much < 0.05 { return; }
    this.way = [dx / much, dz / much];
    let pace = (3.4 + this.size * 0.7) * min(much, 1.0) * seconds;
    this.x += this.way[0] * pace;
    this.z += this.way[1] * pace;
    this.stay();
}

fn stay() {
    let out = distance(0, 0, this.x, this.z);
    let edge = this.edge();
    if out > edge { this.x *= edge / out; this.z *= edge / out; }
}

fn pull_in(seconds) {
    let i = 0;
    let fits = this.fits();
    let reach = this.reach();
    let from = this.eaten;
    while i < this.things.len() {
        let t = this.things[i];
        let dx = this.x - t.x;
        let dz = this.z - t.z;
        let near = reach + t.s * 0.5;
        if abs(dx) > near || abs(dz) > near { i += 1; continue; }
        let far = max(sqrt(dx * dx + dz * dz), 0.01);
        if t.s <= fits {
            if far < this.size * 0.4 { this.things.remove(i); this.eat(t); continue; }
            if far < near { let by = min((4.5 + this.size) * seconds / far, 1.0); this.things[i].x += dx * by; this.things[i].z += dz * by; }
        } else if far < (this.size + t.s) * 0.42 {
            // Too large to absorb, so it's in the way
            let out = (this.size + t.s) * 0.42;
            this.x = t.x + dx / far * out;
            this.z = t.z + dz / far * out;
        }
        i += 1;
    }
    this.stay();
}

// Good news, each a line below the last while that's still up, so they can all be read
fn good_news(words, size) {
    this.news_line = if this.time - (this.newest ?? -9.0) < 1.1 { ((this.news_line ?? 0) + 1) % 3 } else { 0 };
    this.newest = this.time;
    rise(words, 0.5, 0.36 + this.news_line * 0.1, size, "yellow");
}
// What just went in, but only when the last one's name is gone
fn name_it(words, x, y, color) {
    if color == "light" && this.time - (this.named ?? -9.0) < 1.1 { return; }
    this.named = this.time; rise(words, x, y, 0.07, color);
}

fn eat(t) {
    // Many things close behind one another win a little time
    this.chain = if this.time - (this.last ?? -9.0) < 0.8 { (this.chain ?? 0) + 1 } else { 1 };
    this.last = this.time;
    this.got += t.s * t.s;
    this.size = sqrt(this.size * this.size + t.s * t.s * 0.14);
    this.eaten += 1;
    this.look();
    let at = on_screen(this.x, this.size * 0.5, this.z);
    if t.gold == true { t.kind = "gold"; }
    burst(at.x, at.y, switch t.kind { "gem" => "gem", "mushroom" => "cap", "bush" | "tree" | "cactus" => "leaves2", "rock" => "rock", "house" | "tent" | "pumpkin" => "roof", "snowman" | "igloo" => "snow", "clock" | "magnet" => "yellow", "tower" => "roof2", "goo" => "foe", "gold" => "yellow", _ => "petal" }, if t.s > 0.9 { 18 } else { 5 });
    switch t.kind {
        "clock" => { this.more = (this.more ?? 0.0) + 8.0; this.good_news("+8 seconds", 0.07); sound("gift"); return; }
        "magnet" => { this.strong = 7.0; this.good_news("Super pull!", 0.075); sound("gift"); return; }
        "gold" => { this.golden = true; this.good_news("The golden goo!", 0.085); fireworks(["yellow", "hero", "yellow", "light"], 0.45); shake(0.4); sound("gift"); return; }
        _ => ()
    }
    if t.s > 0.9 { this.name_it(switch t.kind { "goo" => "Goo!", _ => t.kind.sub_string(0, 1).to_upper() + t.kind.sub_string(1) + "!" }, at.x, at.y - 0.08, "light"); shake(0.15 + t.s * 0.1); sound("big"); } else { sound("eat"); }
    if this.chain % 12 == 0 { this.more = (this.more ?? 0.0) + 2.0; this.good_news("" + this.chain + " in a row! +2 s", 0.06); sound("gift"); }
}

fn move_goos(seconds) {
    let i = 0;
    let edge = this.edge();
    while i < this.goos.len() {
        let g = this.goos[i];
        let dx = this.x - g.x;
        let dz = this.z - g.z;
        let far = max(sqrt(dx * dx + dz * dz), 0.01);
        let small = g.s <= this.fits();
        g.think -= seconds;
        if g.think <= 0.0 { g.think = 1.5 + random() * 2.0; g.to = random() * 6.2832; }
        let mx = sin(g.to) * 0.7;
        let mz = cos(g.to) * 0.7;
        if small && far < this.reach() + g.s * 0.5 { mx = dx / far * 3.2; mz = dz / far * 3.2; }
        else if small && far < 4.0 + this.size { let fast = if g.gold == true { 2.7 } else { 2.0 }; mx = -dx / far * fast; mz = -dz / far * fast; }
        // (Nothing chases at the start, so there's time to look around)
        else if !small && g.gold != true && far < 4.0 + this.stage * 0.15 && this.time > 4.0 && this.safe <= 0.0 { let fast = min(1.9 + this.stage * 0.08, 2.8); mx = dx / far * fast; mz = dz / far * fast; }
        g.x += mx * seconds;
        g.z += mz * seconds;
        let out = distance(0, 0, g.x, g.z);
        if out > edge { g.x *= edge / out; g.z *= edge / out; g.think = 0.0; }
        this.goos[i] = g;
        if small && far < this.size * 0.45 { this.goos.remove(i); this.eat(#{ kind: "goo", s: g.s, gold: g.gold }); continue; }
        if !small && g.gold != true && far < (this.size + g.s) * 0.45 && this.safe <= 0.0 {
            this.safe = 2.0;
            this.size = max(this.size * 0.9, 0.9);
            this.x -= -dx / far * 0.8;
            this.z -= -dz / far * 0.8;
            this.stay();
            this.look();
            let at = on_screen(this.x, 0.5, this.z);
            burst(at.x, at.y, "hero", 20);
            this.name_it("Smaller!", at.x, at.y - 0.06, "warn");
            shake(0.5);
            sound("ouch");
        }
        i += 1;
    }
}

fn finished() { false }
fn limit() { setting("seconds") + (this.more ?? 0.0) }
fn left() { max(this.limit() - this.time, 0.0).ceiling().to_int() }
fn status() { "Stage " + this.stage + ". " + (min(this.part() / this.goal(), 1.0) * 100.0).to_int() + " percent cleaned up, " + counted(this.left(), "second") + " left" }

/* ---- A demo ---- */

// It looks around six times a second for the most that fits and is close by, and goes around whatever is too large
fn demo_walk(seconds) {
    if this.auto.look == () || this.time < 0.1 { this.auto.look = 0.0; this.auto.way = [0.0, 0.0]; this.auto.eaten = 0; this.auto.since = 0.0; }
    if this.eaten > this.auto.eaten { this.auto.eaten = this.eaten; this.auto.since = min(this.auto.since, 0.0); }
    this.auto.since += seconds; this.auto.look -= seconds;
    if this.auto.look <= 0.0 {
        this.auto.look = 0.16;
        let x = this.x; let z = this.z; let size = this.size; let most = size * 0.86;
        let best = 0.0; let dx = 0.0; let dz = 0.0; let ax = 0.0; let az = 0.0;
        let foes = this.goos.filter(|g| g.s > most && g.gold != true && distance(g.x, g.z, x, z) < 9.0);
        for t in this.things + this.goos {
            let tx = t.x - x; let tz = t.z - z; let far = max(sqrt(tx * tx + tz * tz), 0.1);
            if t.s <= most {
                let worth = (if t.gold == true { 6.0 } else if t.kind == "clock" || t.kind == "magnet" { 2.0 } else { t.s * t.s }) / (far + 0.6);
                if worth > best && !foes.some(|g| distance(g.x, g.z, t.x, t.z) < (size + g.s) * 0.5 + 1.2) { best = worth; dx = tx / far; dz = tz / far; }
            } else if far < (size + t.s) * 0.5 + 0.3 { ax += (tz - tx) / far * 1.2; az -= (tz + tx) / far * 1.2; }
        }
        // (With nothing for a while, it goes somewhere else for a moment, as a person would)
        if this.auto.since > 1.6 { this.auto.since = -1.8; let a = random() * 6.2832; let far = random() * this.edge() * 0.8; this.auto.to = [sin(a) * far, cos(a) * far]; }
        if this.auto.since < 0.0 { dx = this.auto.to[0] - x; dz = this.auto.to[1] - z; let far = max(distance(0, 0, dx, dz), 1.0); dx /= far; dz /= far; }
        dx += ax; dz += az;
        // Of sixteen ways to go, the one closest to that which keeps clear of everybody larger for the next moment
        if foes.len() > 0 {
            let top = -99.0; let pace = 3.4 + size * 0.7; let edge = this.edge();
            for i in 0..16 {
                let a = i * 0.3927; let wx = sin(a); let wz = cos(a); let good = wx * dx + wz * dz;
                for later in [0.25, 0.6, 1.0] {
                    let px = x + wx * pace * later; let pz = z + wz * pace * later; let out = distance(0, 0, px, pz); if out > edge { px *= edge / out; pz *= edge / out; }
                    for g in foes { let gap = distance(px, pz, g.x, g.z) - (size + g.s) * 0.45 - 0.3 - later * 1.4; if gap < 0.0 { good += gap * 2.5; } }
                }
                if good > top { top = good; this.auto.way = [wx, wz]; }
            }
        } else { this.auto.way = [dx, dz]; }
    }
    this.demo_steer(this.auto.way[0], this.auto.way[1]);
}

/* ---- Drawing ---- */

fn look() {
    let k = this.zoom * 1.0;
    camera(this.x * 1.0, 9.6 * k, this.z + 6.9 * k, this.x * 1.0, 0.0, this.z - 0.2, 40);
}

fn draw() {
    this.catch_up();
    this.look();
    let theme = this.land();
    let k = this.zoom;
    sky("sky" + theme, "low" + theme);
    haze("low" + theme, 14.0 * k, 25.0 * k);
    solid_block(#{ x: 0, y: -0.5, z: 0, w: 90, h: 1, d: 90, color: "ground" + theme, look: if theme == 2 { "sand" } else { "grass" } });
    let edge = this.edge() + 1.3;
    for i in 0..40 {
        let a = i * 0.15708;
        let x = sin(a) * edge;
        let z = cos(a) * edge;
        if abs(x - this.x) > 9.0 * k || z - this.z > 7.0 * k { continue; }
        solid_ball(#{ x: x, y: 0.25, z: z, w: 1.9, h: 1.3 + i % 3 * 0.3, d: 1.5, turn: i * 50, color: "rock", look: "stone" });
    }
    for t in this.things {
        if abs(t.x - this.x) > 7.0 * k || t.z - this.z > 6.0 * k || t.z - this.z < -13.0 * k { continue; }
        thing(t, this.time);
    }
    for g in this.goos {
        let small = g.s <= this.fits();
        let far = distance(g.x, g.z, this.x, this.z);
        let turn = if far < 5.5 { atan(this.x - g.x, this.z - g.z) * 57.29578 + (if small { 180.0 } else { 0.0 }) } else { g.to * 57.29578 };
        solid_goo(#{ name: "g" + this.stage + "-" + g.id, x: g.x, y: 0, z: g.z, w: g.s, h: g.s * 0.92, turn: if small { 25 } else { turn }, color: if g.gold == true { "yellow" } else { "foe" }, mood: if g.gold == true { "joy" } else if small { "worried" } else { "angry" }, eyes: if small || g.gold == true { "round" } else { "slits" }, wears: if g.gold == true { ["crown"] } else if g.s > 1.3 { ["horns"] } else { [] } });
    }
    if this.safe <= 0.0 || this.phase != "play" || (this.time * 9.0).to_int() % 3 != 0 {
        solid_goo(#{ name: "hero", x: this.x, y: 0, z: this.z, w: this.size * (1.0 + 0.12 * changed("eaten", this.eaten)), h: this.size * 0.88, turn: atan(this.way[0], this.way[1]) * 57.29578, color: "hero", mood: if this.phase == "won" || changed("yum", this.eaten) > 0.2 { "joy" } else if this.phase == "lost" { "sad" } else { "happy" } });
    }
    // How far it pulls
    let reach = this.reach();
    let pull = if (this.strong ?? 0.0) > 0.0 { "yellow" } else { "pull" };
    for i in 0..18 { let a = i * 0.349 - this.time * 2.2; let r = reach - (i % 3) * 0.14; solid_ball(#{ x: this.x + sin(a) * r, y: 0.06, z: this.z + cos(a) * r, w: 0.13 * k, h: 0.06, color: pull, look: "glow" }); }
    if this.on_map() { this.draw_trek(); } else { this.over(); }
}

fn thing(t, time) {
    let x = t.x;
    let z = t.z;
    switch t.kind {
        "flower" => { for i in 0..5 { solid_ball(#{ x: x + sin(i * 1.2566) * 0.1, y: 0.16, z: z + cos(i * 1.2566) * 0.1, w: 0.13, h: 0.07, color: "petal" }); } solid_ball(#{ x: x, y: 0.19, z: z, w: 0.11, h: 0.08, color: "yellow" }); }
        "mushroom" => { solid_can(#{ x: x, y: 0.12, z: z, w: 0.14, h: 0.24, color: "stem" }); solid_ball(#{ x: x, y: 0.27, z: z, w: 0.4, h: 0.28, color: "cap" }); }
        "gem" => { let y = 0.3 + sin(time * 3.0 + x) * 0.05; solid_can(#{ x: x, y: y + 0.12, z: z, w: 0.34, h: 0.24, top: 0, turn: time * 90.0, color: "gem", look: "glow" }); solid_can(#{ x: x, y: y - 0.12, z: z, w: 0.34, h: 0.24, top: 0, tilt: 180, turn: time * 90.0, color: "gem", look: "glow" }); }
        "rock" => { solid_ball(#{ x: x, y: 0.15, z: z, w: 0.65, h: 0.5, d: 0.55, turn: x * 60.0, color: "rock", look: "stone" }); }
        "bush" => { solid_ball(#{ x: x, y: 0.3, z: z, w: 0.95, h: 0.8, color: "bush", look: "grass" }); for i in 0..4 { solid_ball(#{ x: x + sin(i * 1.7) * 0.3, y: 0.5, z: z + cos(i * 1.7) * 0.3, size: 0.13, color: "berry" }); } }
        "clock" => { let y = 0.45 + sin(time * 3.0) * 0.06; solid_can(#{ x: x, y: y, z: z, w: 0.56, h: 0.14, tilt: 70, color: "yellow", look: "glow" }); solid_can(#{ x: x, y: y + 0.03, z: z + 0.05, w: 0.44, h: 0.14, tilt: 70, color: "light" }); solid_block(#{ x: x, y: y + 0.12, z: z + 0.13, w: 0.05, h: 0.17, d: 0.03, tilt: -20, color: "ink" }); solid_block(#{ x: x + 0.06, y: y + 0.05, z: z + 0.15, w: 0.14, h: 0.05, d: 0.03, tilt: -20, color: "ink" }); }
        "magnet" => { let y = 0.12 + sin(time * 3.0) * 0.06; for s in [-1, 1] { solid_block(#{ x: x + s * 0.17, y: y + 0.36, z: z, w: 0.15, h: 0.3, d: 0.18, color: "cap" }); solid_block(#{ x: x + s * 0.17, y: y + 0.56, z: z, w: 0.15, h: 0.14, d: 0.18, color: "light", look: "glow" }); } solid_block(#{ x: x, y: y + 0.18, z: z, w: 0.49, h: 0.17, d: 0.18, round: 0.07, color: "cap" }); }
        "cactus" => { solid_can(#{ x: x, y: 0.6, z: z, w: 0.38, h: 1.2, round: 0.18, color: "leaves" }); for s in [-1, 1] { solid_can(#{ x: x + s * 0.27, y: 0.55 + s * 0.12, z: z, w: 0.2, h: 0.4, roll: 90, round: 0.09, color: "leaves" }); solid_can(#{ x: x + s * 0.4, y: 0.72 + s * 0.12, z: z, w: 0.2, h: 0.46, round: 0.09, color: "leaves" }); } solid_ball(#{ x: x, y: 1.22, z: z, w: 0.24, h: 0.16, color: "berry" }); }
        "pumpkin" => { for i in 0..5 { let a = i * 1.2566; solid_ball(#{ x: x + sin(a) * 0.2, y: 0.34, z: z + cos(a) * 0.2, w: 0.52, h: 0.66, color: "pumpkin" }); } solid_can(#{ x: x, y: 0.72, z: z, w: 0.1, h: 0.2, color: "leaves" }); }
        "snowman" => { solid_ball(#{ x: x, y: 0.32, z: z, w: 0.8, h: 0.68, color: "snow" }); solid_ball(#{ x: x, y: 0.86, z: z, w: 0.5, h: 0.48, color: "snow" }); solid_can(#{ x: x, y: 0.88, z: z + 0.3, w: 0.09, h: 0.24, top: 0, tilt: 90, color: "pumpkin" }); solid_can(#{ x: x, y: 1.18, z: z, w: 0.34, h: 0.24, color: "ink" }); solid_can(#{ x: x, y: 1.07, z: z, w: 0.54, h: 0.04, color: "ink" }); }
        "tent" => { solid_can(#{ x: x, y: 0.95, z: z, w: 2.1, h: 1.9, top: 0, color: "roof" }); solid_can(#{ x: x, y: 0.09, z: z, w: 2.2, h: 0.18, color: "wall" }); solid_can(#{ x: x, y: 0.5, z: z + 0.66, w: 0.7, h: 1.0, top: 0, color: "ink" }); solid_ball(#{ x: x, y: 1.95, z: z, size: 0.2, color: "yellow" }); }
        "igloo" => { solid_ball(#{ x: x, y: 0.1, z: z, w: 2.1, h: 2.3, color: "snow" }); solid_can(#{ x: x, y: 0.4, z: z + 1.0, w: 0.95, h: 0.6, tilt: 90, color: "snow" }); solid_can(#{ x: x, y: 0.36, z: z + 1.04, w: 0.66, h: 0.6, tilt: 90, color: "ink" }); }
        "tree" => { solid_tree(#{ x: x, y: -0.04, z: z, w: 1.65, h: 2.35, color: "leaves", trunk: "trunk", seed: t.seed ?? 0 }); }
        "house" => {
            solid_block(#{ x: x, y: 0.6, z: z, w: 1.7, h: 1.2, d: 1.4, round: 0.04, color: "wall" });
            for s in [-1, 1] { solid_block(#{ x: x + s * 0.46, y: 1.5, z: z, w: 1.25, h: 0.12, d: 1.65, roll: s * 38, color: "roof", look: "wood" }); }
            solid_block(#{ x: x, y: 0.38, z: z + 0.71, w: 0.4, h: 0.75, d: 0.06, round: 0.03, color: "door", look: "wood" });
            for s in [-1, 1] { solid_block(#{ x: x + s * 0.55, y: 0.7, z: z + 0.71, w: 0.32, h: 0.32, d: 0.05, round: 0.03, color: "lamp", look: "glow" }); }
        }
        _ => {
            solid_can(#{ x: x, y: 1.2, z: z, w: 1.6, h: 2.4, top: 0.86, color: "tower", look: "stone" });
            solid_can(#{ x: x, y: 2.5, z: z, w: 1.8, h: 0.3, color: "tower", look: "stone" });
            solid_can(#{ x: x, y: 3.2, z: z, w: 1.9, h: 1.2, top: 0, color: "roof2" });
            solid_block(#{ x: x, y: 1.4, z: z + 0.76, w: 0.3, h: 0.5, d: 0.08, round: 0.05, color: "lamp", look: "glow" });
        }
    }
}

fn over() {
    badge("Stage " + this.stage, 0.03, 0.03, 0.27);
    let left = this.left();
    if this.phase == "play" { draw_map_button(map_button()); }
    // The golden goo, once it's absorbed
    goo_wearing(#{ name: "gold", x: 0.44, y: 0.045, size: 0.07, color: if this.golden == true { "yellow" } else { "soft" }, mood: if this.golden == true { "joy" } else { "none" } }, ["crown"]);
    rect(0.74, 0.03, 0.23, 0.085, 0.042, if left <= 10 && this.phase == "play" { "warn" } else { "shade" });
    text(minutes(left), 0.855, 0.073, 0.05, "light");
    rect(0.1, 0.135, 0.8, 0.066, 0.033, "shade");
    let full = min(this.part() / this.goal(), 1.0);
    if full > 0.05 { rect(0.108, 0.143, 0.784 * full, 0.05, 0.025, "good"); }
    text("" + (full * 100.0).to_int() + "%", 0.5, 0.169, 0.042, "light");
    if this.stick != () {
        this.draw_stick();
    } else if this.time < 6.0 && this.phase == "play" { draw_stick_hint(0.5, 1.38); }
    if this.phase != "play" && this.wait <= 0.0 {
        let won = this.phase == "won";
        draw_card(if won { #{ title: "All cleaned up!", good: true, goo: "hero", stars: this.stars ?? 1, says: counted(this.eaten, "thing") + " absorbed. Stars so far: " + this.trek_total() } } else { #{ title: "Time's up", good: false, goo: "hero", mood: "worried", says: "Take 25 seconds more, for one star" } }, this.buttons());
    }
}
