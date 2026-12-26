// Goo Sky Guard. Places are on the board, 1 wide, and the ground is at 1.27. `houses` says which of the six stand. `slings` are how
// many splats the three slingshots have. `falls` come down from `fx` to `tx`, and `part` is how far each has got. `shots` fly
// to where they burst. The last house has an umbrella over it, which holds once a wave: `held` says that it has. `bursts` grow and fade. `chains` counts what each splat has popped, with the bursts it set off.

fn start(puzzle) {
    let game = #{ wave: 1, score: 0, best: 0, from: 0, houses: whole(), trek: new_trek(), main: #{ score: 0, houses: whole() } };
    game.build();
    game
}

fn journey() { let pages = []; for i in 0..5 { pages.push("Waves " + (i * 8 + 1) + " to " + (i * 8 + 8)); } #{ pages: pages, each: 8, called: "Wave", daily: false, back: "Back" } }
fn whole() { [true, true, true, true, true, true] }
// `main` is the score and the village that the furthest wave begins with. A wave played again for stars has its own, and leaves those alone
fn catch_up() {
    if this.trek == () { this.trek = trek_from(this.wave, this.phase == "won", 0); }
    if this.main == () { this.main = #{ score: if this.phase == "won" { this.score } else { this.from ?? this.score }, houses: if this.phase == "lost" { whole() } else { this.houses } }; }
}
fn is_main() { this.wave >= this.trek.reached }
fn begin(n) { this.wave = n; this.score = if this.is_main() { this.main.score } else { 0 }; this.houses = if this.is_main() { this.main.houses } else { whole() }; this.build(); }
// (Small, and out of the way of a thumb)
fn map_button() { #{ id: "map", x: 0.575, y: 0.022, w: 0.1, h: 0.1, label: "Map of the waves" } }

fn floor_y() { 1.27 }
fn house_x(i) { [0.17, 0.28, 0.39, 0.61, 0.72, 0.83][i] }
fn sling_x(i) { [0.06, 0.5, 0.94][i] }
fn big() { 0.105 }

// How far along the later waves are, from 0 on the twelfth to 1 on the twenty-fourth and after it
fn late() { limit((this.wave - 12) / 12.0, 0.0, 1.0) }

fn build() {
    this.phase = "play"; this.time = 0.0; this.wait = 0.0; this.slings = [10, 10, 10]; this.falls = []; this.shots = []; this.bursts = []; this.sight = [0.5, 0.6]; this.keys = false; this.popped = 0; this.slow = 0.0; this.sum = 0; this.back = -1; this.last = 1;
    this.from = this.score; this.chains = #{}; this.fired = 0; this.held = false; this.hit = false; this.fallen = 0; this.stars = 0; this.why = "";
    // Who falls, and when
    let n = min(7 + this.wave * 2, 27) + (this.late() * 4.0).to_int();
    this.coming = [];
    for i in 0..n {
        let kind = "spike";
        let luck = random();
        if this.wave > 1 && luck < 0.16 { kind = "split"; } else if this.wave > 3 && luck < 0.3 { kind = "tough"; } else if this.wave > 2 && luck < 0.42 { kind = "quick"; }
        // They come in small groups, with a rest between
        this.coming.push(#{ kind: kind, at: 1.0 + (i / 4) * max(4.2 - this.wave * 0.14, 2.2) + (i % 4) * max(0.7 - this.wave * 0.03, 0.25) });
    }
    // Every fifth wave ends with a giant, and a friend may float down in the others, who mustn't be popped
    if this.wave % 5 == 0 { this.coming.push(#{ kind: "boss", at: 2.5 }); } else if this.wave > 2 { this.coming.push(#{ kind: "friend", at: 3.0 + random() * 6.0 }); }
    if this.wave % 2 == 0 { this.coming.push(#{ kind: "gift", at: 5.0 + random() * 4.0 }); }
    this.coming.sort(|a, b| if a.at < b.at { -1 } else if a.at > b.at { 1 } else { 0 });
}

fn sheltered() { this.held != true && this.standing() == 1 }
fn standing() { let n = 0; for h in this.houses { if h { n += 1; } } n }
fn splats() { this.slings[0] + this.slings[1] + this.slings[2] }

/* ---- Launching ---- */

fn on_press(x, y) {
    if this.phase != "play" || this.on_map() || y > floor_y() - 0.06 { return false; }
    this.keys = false; this.sight = [x, y];
    this.launch(x, y);
    true
}

fn launch(x, y) {
    let best = 9.0;
    let from = -1;
    for i in 0..3 { let far = distance(sling_x(i), floor_y(), x, y); if this.slings[i] > 0 && far < best { best = far; from = i; } }
    if from < 0 { sound("none"); rise("Out of splats", 0.5, 1.12, 0.05, "light"); return; }
    this.slings[from] -= 1;
    let sx = sling_x(from);
    this.shots.push(#{ x: sx, y: floor_y() - 0.09, fx: sx, tx: x, ty: y, id: this.fired ?? 0 });
    this.fired = (this.fired ?? 0) + 1;
    this.last = from;
    sound("go");
}

fn on_key(key) {
    this.catch_up();
    if this.on_map() { return this.trek_key(key); }
    if key == "m" && this.spots().some(|s| s.id == "map") { return this.on_spot("map"); }
    if this.phase == "play" && key == "Enter" { return true; }
    if this.phase != "play" { return false; }
    if key == " " { this.keys = true; this.launch(this.sight[0], this.sight[1]); return true; }
    if ["ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight"].contains(key) { this.keys = true; return true; }
    false
}

fn spots() {
    this.catch_up();
    if this.on_map() { return this.trek_spots(); }
    if this.phase == "play" { return [map_button()]; }
    if this.wait > 0.0 { return []; }
    let won = this.phase == "won"; let all = [#{ id: "on", x: 0.2, y: 0.88, w: 0.6, h: 0.13, label: if won { "Wave " + (this.wave + 1) } else { "Try wave " + this.wave + " again" } }];
    if won { all.push(#{ id: "again", x: 0.2, y: 1.03, w: 0.29, h: 0.1, label: "Again" }); }
    all.push(#{ id: "map", x: if won { 0.51 } else { 0.35 }, y: 1.03, w: if won { 0.29 } else { 0.3 }, h: 0.1, label: "Map" });
    all
}

fn on_spot(id) {
    this.catch_up();
    if this.on_map() { return this.trek_spot(id); }
    sound("tap");
    this.trek.level = this.wave;
    if this.phase == "lost" && this.is_main() { this.main = #{ score: this.from ?? 0, houses: whole() }; }
    if id == "map" { this.open_trek(); return "keep"; }
    this.trek_play(if id == "on" && this.phase == "won" { this.wave + 1 } else { this.wave })
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    if demo() {
        if this.auto == () { this.main = #{ score: 0, houses: whole() }; this.best = 0; }
        if this.demo_trek(seconds, 5, this.phase != "play") { return true; }
        if this.phase == "play" { this.demo_guard(min(seconds, 0.05)); }
    }
    this.catch_up(); if this.on_map() { return false; }
    seconds = min(seconds, 0.05);
    this.wait = max(this.wait - seconds, 0.0);
    if this.phase != "play" { this.fade(seconds); return true; }
    if this.keys {
        let by = seconds * 0.75;
        if held("ArrowLeft") { this.sight[0] = max(this.sight[0] - by, 0.02); }
        if held("ArrowRight") { this.sight[0] = min(this.sight[0] + by, 0.98); }
        if held("ArrowUp") { this.sight[1] = max(this.sight[1] - by, 0.14); }
        if held("ArrowDown") { this.sight[1] = min(this.sight[1] + by, floor_y() - 0.08); }
    }
    this.time += seconds;
    this.slow = max(this.slow - seconds, 0.0);
    while this.coming.len() > 0 && this.coming[0].at <= this.time { this.drop(this.coming[0].kind); this.coming.remove(0); }
    this.shoot(seconds);
    this.fade(seconds);
    this.fall(seconds * (if this.slow > 0.0 { 0.35 } else { 1.0 }));
    if this.phase == "play" && this.coming.len() == 0 && this.falls.len() == 0 && this.shots.len() == 0 && this.bursts.len() == 0 { this.count_up(); }
    true
}

fn drop(kind) {
    let to = [];
    for i in 0..6 { to.push(house_x(i)); if this.houses[i] { to.push(house_x(i)); } }
    let tx = if kind == "boss" { house_x(2 + random(2)) } else if kind == "gift" { 0.2 + random() * 0.6 } else { to[random(to.len())] };
    let speed = (0.088 + min(this.wave, 20) * 0.0055 + this.late() * 0.02) * (switch kind { "quick" => 1.6, "tough" => 0.8, "gift" => 1.25, "boss" => 0.4, "friend" => 0.75, _ => 1.0 }) * (0.9 + random() * 0.2);
    let fx = limit(tx + (random() - 0.5) * 0.9, 0.05, 0.95);
    this.falls.push(#{ kind: kind, fx: fx, fy: -0.04, tx: tx, part: 0.0, speed: speed / 1.31, hp: if kind == "boss" { min(4 + this.wave / 5, 8) } else if kind == "tough" { 2 } else { 1 }, safe: 0.0, turn: random(360) });
}

fn at(f) { [f.fx + (f.tx - f.fx) * f.part, f.fy + (floor_y() - 0.02 - f.fy) * f.part] }

fn fall(seconds) {
    let i = 0;
    while i < this.falls.len() {
        let f = this.falls[i];
        f.part += f.speed * seconds;
        f.safe = max(f.safe - seconds, 0.0);
        this.falls[i].part = f.part;
        this.falls[i].safe = f.safe;
        let p = at(f);
        // Caught in a burst?
        let caught = false;
        let id = -1;
        let wide = if f.kind == "boss" { 0.055 } else { 0.018 };
        if f.kind == "boss" {
            f = this.giant(f, p, seconds); this.falls[i] = f; p = at(f);
        }
        if f.safe <= 0.0 { for b in this.bursts { let r = b.most * size_of(b.age / b.long) + wide; if abs(p[0] - b.x) < r && distance(p[0], p[1], b.x, b.y) < r { caught = true; id = b.id ?? -1; break; } } }
        if caught {
            // A giant caught as it winds up loses two, forgets what it was up to, and bobs back up
            if f.kind == "boss" && (f.act ?? "") != "" && f.hp > 2 {
                this.falls[i].hp -= 2; this.falls[i].safe = 0.9; this.falls[i].act = ""; this.falls[i].next = 2.6; this.falls[i].part = max(f.part - 0.07, 0.05);
                sound("tough"); shake(0.4); burst(p[0], p[1], "star", 24); rise("Caught it out!", limit(p[0], 0.25, 0.75), p[1] - 0.12, 0.06, "star"); i += 1; continue;
            }
            if f.hp > 1 { this.falls[i].hp -= 1; this.falls[i].safe = if f.kind == "boss" { 0.9 } else { 1.2 }; sound("tough"); burst(p[0], p[1], f.kind, if f.kind == "boss" { 18 } else { 8 }); if f.kind == "boss" { shake(0.25); } i += 1; continue; }
            this.falls.remove(i);
            if f.kind == "gift" { this.gift(p); continue; }
            if f.kind == "friend" { burst(p[0], p[1], "light", 12); sound("none"); rise("Oops, a friend!", limit(p[0], 0.2, 0.8), p[1], 0.05, "light"); continue; }
            this.popped += 1;
            let worth = switch f.kind { "split" => 40, "tough" => 50, "quick" => 35, "boss" => 300, _ => 25 };
            this.score += worth;
            sound("pop"); burst(p[0], p[1], f.kind, 14); rise("" + worth, p[0], p[1], 0.036, "light");
            this.bursts.push(#{ x: p[0], y: p[1], age: 0.0, long: 0.65, most: if f.kind == "boss" { 0.2 } else { 0.06 }, id: id });
            if f.kind == "boss" { shake(0.7); sound("win"); rise("The giant is gone!", 0.5, p[1] - 0.1, 0.07, "star"); fireworks(["boss", "star", "burst", "star"], 0.4); }
            this.chain(id, p);
            continue;
        }
        if f.kind == "split" && f.part > 0.42 {
            // Three smaller ones go on from here
            this.falls.remove(i);
            sound("split"); burst(p[0], p[1], "split", 12);
            for k in 0..3 { let tx = house_x(random(6)); this.falls.push(#{ kind: "spike", fx: p[0], fy: p[1], tx: tx, part: 0.0, speed: f.speed * 1.31 / (floor_y() - p[1]) , hp: 1, safe: 0.0, turn: k * 40 }); }
            continue;
        }
        if f.part >= 1.0 {
            this.falls.remove(i);
            if f.kind == "gift" { continue; }
            if f.kind == "friend" { this.landed(p); continue; }
            burst(p[0], p[1], "glow", 26); sound("land"); shake(0.6);
            // The last one has everybody's umbrella over it
            if this.sheltered() && this.houses.index_of(true) == [0, 1, 2, 3, 4, 5].index_of(|h| abs(house_x(h) - f.tx) < 0.03) {
                this.held = true; this.hit = true; this.slow = 3.0;
                burst(p[0], p[1] - 0.12, "roof", 30); rise("The umbrella held!", 0.5, 0.95, 0.065, "star"); sound("gift");
                continue;
            }
            for h in 0..6 { if this.houses[h] && abs(house_x(h) - f.tx) < 0.03 { this.houses[h] = false; this.hit = true; this.fallen = (this.fallen ?? 0) + 1; burst(p[0], p[1] - 0.03, "wall", 20); rise("Oh no!", limit(p[0], 0.15, 0.85), p[1] - 0.12, 0.05, "light"); } }
            if this.standing() == 1 && this.held != true && this.hit { this.slow = max(this.slow, 2.5); rise("Umbrella up!", 0.5, 0.92, 0.065, "star"); }
            if this.standing() == 0 { this.phase = "lost"; this.wait = 1.4; this.catch_up(); if this.is_main() { this.best = max(this.best, this.score); } sound("lose"); return; }
            continue;
        }
        i += 1;
    }
}

// A giant winds up for a moment, and shows where: a handful of small ones for the houses with dots under them, or, once it's lost
// half its hearts, a rush at the ground
fn giant(f, p, seconds) {
    f.act = f.act ?? ""; f.most = f.most ?? f.hp;
    if f.act == "rush" {
        f.left -= seconds; f.part += f.speed * seconds * 5.0;
        if f.left <= 0.0 { f.act = ""; f.next = 2.2; }
        return f;
    }
    if f.act != "" {
        // (It hangs still meanwhile)
        f.left -= seconds; f.part -= f.speed * seconds;
        if f.left > 0.0 { return f; }
        if f.act == "low" { f.act = "rush"; f.left = 0.7; sound("go"); return f; }
        for to in f.aims { this.falls.push(#{ kind: "spike", fx: p[0], fy: p[1], tx: house_x(to), part: 0.0, speed: (0.13 + min(this.wave, 20) * 0.003) / max(floor_y() - p[1], 0.2), hp: 1, safe: 0.4, turn: to * 40 }); }
        f.act = ""; f.next = if f.hp * 2 <= f.most { 2.0 } else { 3.0 }; sound("split"); burst(p[0], p[1], "boss", 12);
        return f;
    }
    f.next = (f.next ?? 2.0) - seconds;
    if f.next > 0.0 || f.part > 0.72 { return f; }
    f.turns = (f.turns ?? 0) + 1; f.left = 1.0; sound("warn");
    if f.hp * 2 <= f.most && f.turns % 2 == 0 && f.part < 0.55 { f.act = "low"; return f; }
    let up = [0, 1, 2, 3, 4, 5]; up = shuffled(up); let homes = this.houses; up.sort(|a, b| if homes[a] == homes[b] { 0 } else if homes[a] { -1 } else { 1 });
    f.act = "drop"; f.aims = up.extract(0, if this.wave < 10 { 2 } else { 3 });
    f
}

// One splat that pops several is worth more, and five give a splat back to every slingshot
fn chain(id, p) {
    if id < 0 { return; }
    if this.chains == () { this.chains = #{}; }
    let key = "" + id;
    let n = (this.chains[key] ?? 0) + 1;
    this.chains[key] = n;
    if n < 3 { return; }
    this.score += n * 10;
    if n == 5 { for i in 0..3 { this.slings[i] += 1; } }
    rise(if n == 5 { "5 at once! +3 splats" } else { "" + n + " at once!" }, 0.5, max(p[1] - 0.09, 0.22), 0.05 + min(n, 8) * 0.003, "star");
    sound("gift");
}

fn landed(p) {
    this.score += 100; sound("gift"); burst(p[0], p[1], "star", 20);
    let gone = this.gone();
    if gone >= 0 { this.houses[gone] = true; rise("Safe, and a house is back!", 0.5, 1.06, 0.05, "star"); burst(house_x(gone), floor_y() - 0.05, "star", 20); }
    else { rise("Safe! +100", limit(p[0], 0.2, 0.8), 1.08, 0.055, "star"); }
}
fn gone() { for h in 0..6 { if !this.houses[h] { return h; } } -1 }

fn gift(p) {
    sound("gift"); burst(p[0], p[1], "star", 30);
    let gone = -1;
    for h in 0..6 { if !this.houses[h] { gone = h; } }
    if gone >= 0 && random(2) == 0 { this.houses[gone] = true; rise("A house is back!", 0.5, p[1], 0.06, "star"); burst(house_x(gone), floor_y() - 0.05, "star", 20); }
    else if random(2) == 0 { this.slow = 6.0; rise("Slow time!", 0.5, p[1], 0.065, "star"); }
    else { for i in 0..3 { this.slings[i] += 3; } rise("+9 splats", 0.5, p[1], 0.065, "star"); }
}

fn shoot(seconds) {
    let i = 0;
    while i < this.shots.len() {
        let s = this.shots[i];
        let far = distance(s.x, s.y, s.tx, s.ty);
        let by = 1.5 * seconds;
        if far <= by { this.shots.remove(i); this.bursts.push(#{ x: s.tx, y: s.ty, age: 0.0, long: 1.15, most: big(), id: s.id ?? -1 }); sound("burst"); continue; }
        this.shots[i].x += (s.tx - s.x) / far * by;
        this.shots[i].y += (s.ty - s.y) / far * by;
        i += 1;
    }
}

// How large a burst is, at a part of its time
fn size_of(t) { if t < 0.3 { let u = 1.0 - t / 0.3; 1.0 - u * u } else if t < 0.65 { 1.0 } else { max(1.0 - (t - 0.65) / 0.35, 0.0) } }

fn fade(seconds) { let i = 0; while i < this.bursts.len() { this.bursts[i].age += seconds; if this.bursts[i].age >= this.bursts[i].long { this.bursts.remove(i); } else { i += 1; } } }

fn count_up() {
    this.sum = this.standing() * 100 + this.splats() * 5;
    this.score += this.sum;
    this.catch_up(); let main = this.is_main();
    if main { this.best = max(this.best, this.score); }
    // A house is built again after every third wave (every second one from the fifteenth on), and after any in which nothing was hit
    this.back = -1;
    let gone = this.gone();
    if gone >= 0 && (this.wave % (if this.wave > 14 { 2 } else { 3 }) == 0 || this.hit == false) { this.houses[gone] = true; this.back = gone; burst(house_x(gone), floor_y() - 0.05, "star", 20); }
    this.why = if this.hit == false { "Not one house hit!" + (if this.back >= 0 { " One is built again" } else { "" }) } else if this.back >= 0 { "A house was built again" } else { "" };
    this.stars = if this.hit == false { 3 } else if (this.fallen ?? 1) < 3 { 2 } else { 1 };
    this.trek.level = this.wave; this.trek_won(this.stars);
    if main { this.main = #{ score: this.score, houses: this.houses }; }
    this.phase = "won"; this.wait = 0.9;
    sound("win");
}

fn finished() { false }
fn status() { "Wave " + this.wave + ". " + counted(this.score, "point") + ", " + counted(this.standing(), "house") + ", " + counted(this.splats(), "splat") + " left" }

/* ---- A demo ---- */

// The sight goes to where the lowest one will be, which no burst will catch, and launches there. A friend is left alone
fn demo_guard(seconds) {
    this.keys = true;
    let glide = 0.32;
    if this.aim == () {
        if this.splats() == 0 { return; }
        let all = this.falls.filter(|f| f.kind != "friend" && at(f)[1] > 0.12);
        all.sort(|a, b| { let p = at(a)[1] - if a.kind == "gift" { 0.4 } else { 0.0 }; let q = at(b)[1] - if b.kind == "gift" { 0.4 } else { 0.0 }; if p > q { -1 } else if p < q { 1 } else { 0 } });
        for f in all {
            let p = at(f); let later = 0.0;
            for n in 0..3 {
                let near = 9.0;
                for i in 0..3 { if this.slings[i] > 0 { near = min(near, distance(sling_x(i), floor_y() - 0.09, p[0], p[1])); } }
                later = glide + near / 1.5 + 0.15;
                let then = f; then.part = min(f.part + f.speed * later, 1.0); p = at(then);
            }
            if p[1] > 1.19 { continue; }
            if this.shots.some(|s| distance(s.tx, s.ty, p[0], p[1]) < 0.09) || this.bursts.some(|b| b.age < 0.4 && distance(b.x, b.y, p[0], p[1]) < 0.08) { continue; }
            if this.falls.some(|o| { if o.kind != "friend" { false } else { o.part += o.speed * (later + 0.4); let q = at(o); distance(q[0], q[1], p[0], p[1]) < 0.17 } }) { continue; }
            this.aim = #{ x: p[0], y: p[1], from: this.sight, t: 0.0 };
            break;
        }
        return;
    }
    this.aim.t += seconds;
    let part = min(this.aim.t / glide, 1.0); part = part * part * (3.0 - 2.0 * part);
    this.sight = [this.aim.from[0] + (this.aim.x - this.aim.from[0]) * part, this.aim.from[1] + (this.aim.y - this.aim.from[1]) * part];
    if part >= 1.0 { this.launch(this.aim.x, this.aim.y); this.aim = (); }
}

/* ---- Drawing ---- */

// Every five waves the night looks different
fn tint(name) { let p = (this.wave - 1) / 5 % 4; if p == 0 { name } else { name + "_" + p } }

fn draw() {
    this.catch_up();
    let night = this.tint("night");
    let night2 = this.tint("night2");
    let dusk = this.tint("dusk");
    // The sky, in bands from night to dusk
    for i in 0..48 { let t = i / 47.0; plain_rect(-1.6, i * 0.0284 - 0.1, 4.2, 0.0295, if t < 0.6 { mix(night, night2, t / 0.6) } else { mix(night2, dusk, (t - 0.6) / 0.4 * 0.75) }); }
    for i in 0..46 { let x = (i * 0.7548777) % 1.0 * 1.3 - 0.15; let y = (i * 0.5698403) % 1.0 * 0.95; let s = 0.004 + (i % 4) * 0.0016; plain_oval(x, y, s, s, fade("light", 0.45 + wave(1.0 + i % 3, i) * 0.35)); }
    glow(0.76, 0.17, 0.13, 0.13, 0.1, fade("moon", 0.5));
    oval(0.76, 0.17, 0.13, 0.13, "moon");
    for c in [[0.79, 0.2, 0.03], [0.835, 0.245, 0.022], [0.8, 0.255, 0.015]] { plain_oval(c[0], c[1], c[2], c[2], mix("moon", "soft", 0.22)); }
    for i in -3..10 { plain_oval(i * 0.3 - 0.55, 1.04 + ((i + 3) % 3) * 0.045, 0.62, 0.62, this.tint("hill")); }
    // (Pines along the ridges, and mist that lies between them)
    let pine = this.tint("hill");
    for i in 1..6 { for k in 0..4 { let x = i * 0.3 - 0.24 + [-0.12, -0.045, 0.04, 0.115][k]; let h = [0.06, 0.075, 0.055, 0.07][(i + k * 3) % 4]; let y = 1.05 + (i % 3) * 0.045 + [0.024, 0.003, 0.003, 0.022][k]; triangle(x - h * 0.2, y - h, h * 0.4, h * 0.6, pine); triangle(x - h * 0.3, y - h * 0.62, h * 0.6, h * 0.66, pine); } }
    for i in 0..4 { plain_oval(i * 0.42 - 0.5 + 0.03 * wave(0.12, i * 1.7), 1.105 + (i % 2) * 0.02, 0.6, 0.075, fade("light", 0.05)); }
    for i in -4..12 { plain_oval(i * 0.26 - 0.55, 1.13 + ((i + 4) % 2) * 0.03, 0.48, 0.5, this.tint("hill2")); }
    // The ground
    plain_rect(-1.6, floor_y(), 4.2, 0.5, "soil");
    rect(-1.6, floor_y() - 0.012, 4.2, 0.05, 0.02, "ground");
    line(-1.6, floor_y() - 0.01, 2.6, floor_y() - 0.01, 0.008, "ground2");
    for i in -3..12 { plain_oval(i * 0.28 - 0.6, floor_y() + 0.13 + ((i + 3) % 3) * 0.02, 0.42, 0.4, mix("soil", "ink", 0.28)); }
    for i in 0..14 { let x = (i * 0.37) % 1.3 - 0.15; let y = floor_y() + 0.11 + (i * 0.23) % 0.14; let s = 0.02 + (i % 3) * 0.009; if i % 3 == 0 { oval(x, y, s * 1.4, s, "rubble"); } else { plain_oval(x, y, s * 1.6, s, mix("soil", "ink", 0.45)); } }
    for i in 0..114 { let x = i * 0.037 - 1.6; line(x, floor_y() - 0.004, x + wave(1.4, i * 0.6) * 0.007, floor_y() - 0.022 - (i % 4) * 0.004, 0.006, if i % 2 == 0 { "ground" } else { "ground2" }); }
    for i in 0..6 { this.house(i); }
    if this.phase == "play" && this.sheltered() { this.umbrella(house_x(this.houses.index_of(true))); }
    for i in 0..3 { this.sling(i); }
    // Trails first, so everything else is over them
    for f in this.falls {
        if f.kind == "gift" || f.kind == "friend" { continue; }
        let p = at(f);
        for k in 0..7 { let a = max(f.part - k * 0.028, 0.0); let b = max(f.part - (k + 1) * 0.028, 0.0); if a == b { break; } let q = f; q.part = a; let q2 = f; q2.part = b; let u = at(q); let v = at(q2); line(u[0], u[1], v[0], v[1], 0.015 - k * 0.0018, fade(f.kind, 0.55 - k * 0.07)); }
    }
    for s in this.shots {
        line(s.x, s.y, s.fx + (s.x - s.fx) * 0.72, floor_y() - 0.09 + (s.y - floor_y() + 0.09) * 0.72, 0.012, fade("shot", 0.4));
        glow(s.x - 0.016, s.y - 0.016, 0.032, 0.032, 0.03, fade("shot", 0.6));
        oval(s.x - 0.016, s.y - 0.016, 0.032, 0.032, "shot");
        let c = 0.018;
        line(s.tx - c, s.ty - c, s.tx + c, s.ty + c, 0.005, fade("light", 0.75)); line(s.tx - c, s.ty + c, s.tx + c, s.ty - c, 0.005, fade("light", 0.75));
    }
    for b in this.bursts {
        let r = b.most * size_of(b.age / b.long);
        if r < 0.004 { continue; }
        glow(b.x - r, b.y - r, r * 2, r * 2, r * 0.7, fade("burst", 0.5));
        // A splat of goo: a round middle, with drops at its edge
        for k in 0..9 { let a = k * 0.698 + b.x * 9.0; let far = r * (0.72 + (k * 5 % 3) * 0.1); let d = r * (0.5 - (k * 7 % 4) * 0.06); plain_oval(b.x + sin(a) * far - d / 2, b.y + cos(a) * far - d / 2, d, d, fade("burst", 0.85)); }
        plain_oval(b.x - r * 0.82, b.y - r * 0.82, r * 1.64, r * 1.64, fade("burst", 0.9));
        plain_oval(b.x - r * 0.5, b.y - r * 0.5, r, r, fade("burst2", 0.8));
    }
    for f in this.falls {
        let p = at(f);
        if f.kind == "gift" { let s = 0.075 + wave(4.0, 0.0) * 0.006; glow(p[0] - 0.03, p[1] - 0.03, 0.06, 0.06, 0.05, fade("star", 0.6)); sign("star", p[0] - s / 2, p[1] - s / 2, s, s, "star"); continue; }
        if f.kind == "friend" {
            // On a parachute, and swinging a little
            let x = p[0] + wave(1.5, f.turn) * 0.008;
            for k in [-1, 0, 1] { line(x + k * 0.043, p[1] - 0.068, x, p[1] - 0.004, 0.003, "light"); }
            oval(x - 0.052, p[1] - 0.112, 0.104, 0.075, "light"); plain_oval(x - 0.028, p[1] - 0.109, 0.056, 0.069, "roof"); plain_oval(x - 0.011, p[1] - 0.108, 0.022, 0.067, "light");
            goo(#{ x: x - 0.025, y: p[1] - 0.018, size: 0.05, color: "ground2", mood: "joy" });
            continue;
        }
        let act = f.act ?? ""; let wind = if act == "low" || act == "drop" { 1.0 - f.left } else { 0.0 };
        if act == "drop" { for to in f.aims { let x = house_x(to); let y = floor_y() - 0.12; for k in 1..11 { let u = k / 11.0; plain_oval(p[0] + (x - p[0]) * u - 0.006, p[1] + (y - p[1]) * u - 0.006, 0.012, 0.012, fade("light", 0.8)); } sign("cross", x - 0.022, y - 0.022, 0.044, 0.044, "light"); } }
        if act == "low" { for k in 0..3 { let y = p[1] + 0.12 + k * 0.045 + wind * 0.02; line(p[0] - 0.035, y, p[0], y + 0.03, 0.01, "light"); line(p[0] + 0.035, y, p[0], y + 0.03, 0.01, "light"); } }
        let s = switch f.kind { "boss" => 0.15 * (1.0 + wind * 0.25), "tough" => 0.062, "split" => 0.058, "quick" => 0.04, _ => 0.046 };
        for k in 0..8 { let a = (k * 45 + f.turn + this.time * 90.0) * 0.0174533; line(p[0], p[1], p[0] + sin(a) * s * 0.78, p[1] + cos(a) * s * 0.78, s * 0.2, mix(f.kind, "ink", 0.35)); }
        goo(#{ x: p[0] - s / 2, y: p[1] - s / 2, size: s, color: f.kind, mood: if f.safe > 0.0 || wind > 0.0 { "surprised" } else { "angry" }, eyes: if f.kind == "quick" { "one" } else { "slits" } });
        if f.kind == "boss" { for k in 0..f.hp { oval(p[0] + (k - f.hp / 2.0) * 0.026 + 0.004, p[1] - 0.115, 0.018, 0.018, "star"); } continue; }
        if f.hp > 1 { ring(p[0] - s * 0.62, p[1] - s * 0.62, s * 1.24, s * 1.24, 0.005, fade("light", 0.6)); }
    }
    if this.keys && this.phase == "play" {
        let x = this.sight[0];
        let y = this.sight[1];
        ring(x - 0.035, y - 0.035, 0.07, 0.07, 0.007, "sight");
        for w in [[-1, 0], [1, 0], [0, -1], [0, 1]] { line(x + w[0] * 0.022, y + w[1] * 0.022, x + w[0] * 0.052, y + w[1] * 0.052, 0.006, "sight"); }
    }
    if this.on_map() { this.draw_trek(); } else { this.over(); }
}

fn house(i) {
    let x = house_x(i);
    let y = floor_y();
    if !this.houses[i] {
        for k in 0..3 { rect(x - 0.035 + k * 0.024, y - 0.018 - (k % 2) * 0.01, 0.026, 0.024, 0.004, "rubble", k * 25 - 20); }
        for k in 0..2 { let u = (this.time * 0.3 + k * 0.5 + i * 0.2) % 1.0; plain_oval(x - 0.01 + sin(u * 6.0) * 0.01, y - 0.03 - u * 0.09, 0.02 + u * 0.025, 0.02 + u * 0.025, fade("tough", 0.45 * (1.0 - u))); }
        return;
    }
    let w = [0.076, 0.07, 0.08, 0.08, 0.07, 0.076][i];
    let h = [0.062, 0.078, 0.058, 0.066, 0.056, 0.076][i];
    rect(x - w / 2, y - h, w, h + 0.004, 0.006, ["wall", "wall2", "wall3"][i % 3]);
    triangle(x - w * 0.66, y - h - 0.045, w * 1.32, 0.05, ["roof", "roof2", "roof3"][(i + i / 3) % 3]);
    rect(x - w * 0.38, y - 0.036, w * 0.28, 0.038, 0.005, "door");
    glow(x + w * 0.06, y - h * 0.72, w * 0.28, 0.022, 0.012, fade("window", 0.5));
    rect(x + w * 0.06, y - h * 0.72, w * 0.28, 0.022, 0.004, "window");
    // Whoever lives there looks out while it's quiet
    goo(#{ name: "home" + i, x: x + w * 0.1, y: y - 0.031, size: 0.03, color: ["hero", "star", "split", "ground2", "quick", "spike"][i], mood: if this.falls.len() > 4 { "worried" } else { "happy" } });
}

// A large umbrella on a pole, with whoever lost their house holding on to it
fn umbrella(x) {
    let y = floor_y(); let g = grow("umbrella"); let top = y - 0.2 * g; let w = 0.21 * g;
    line(x, y - 0.1, x, top + 0.03, 0.008, "wood");
    // A round top made of thin upright strips, with a scalloped edge
    for i in 0..48 { let u = (i + 0.5) / 24.0 - 1.0; let h = 0.082 * sqrt(1.0 - u * u) * g; plain_rect(x + (u - 0.0208) * w / 2.0, top + 0.082 - h, w / 48.0 + 0.001, h, if i / 8 % 2 == 0 { "roof" } else { "light" }); }
    for i in 0..6 { plain_oval(x - w / 2 + i * w / 6.0, top + 0.071, w / 6.0, 0.022, if i % 2 == 0 { "roof" } else { "light" }); }
    oval(x - 0.009, top - 0.012, 0.018, 0.02, "star");
    for k in [-1, 1] { goo(#{ name: "holds" + k, x: x + k * 0.062 - 0.019, y: y - 0.045, size: 0.038, color: if k < 0 { "split" } else { "quick" }, mood: "joy" }); }
}

fn sling(i) {
    let x = sling_x(i);
    let y = floor_y();
    oval(x - 0.058, y - 0.03, 0.116, 0.06, "ground");
    line(x, y - 0.015, x, y - 0.06, 0.016, "wood");
    for s in [-1, 1] { line(x, y - 0.055, x + s * 0.028, y - 0.105, 0.013, "wood"); }
    line(x - 0.027, y - 0.1, x + 0.027, y - 0.1, 0.006, "band");
    if this.slings[i] > 0 { goo(#{ name: "sling" + i, x: x - 0.024, y: y - 0.135, size: 0.048, color: "hero", mood: "happy" }); }
    rect(x - 0.047, y + 0.045, 0.094, 0.052, 0.024, "shade");
    text("" + this.slings[i], x, y + 0.073, 0.04, if this.slings[i] < 3 { "quick" } else { "light" });
}

fn over() {
    badge("Wave " + this.wave, 0.03, 0.03, 0.27);
    badge("" + this.score, 0.33, 0.03, 0.22);
    if this.phase == "play" { draw_map_button(map_button()); }
    rect(0.7, 0.03, 0.27, 0.08, 0.04, "shade");
    goo(#{ name: "left", x: 0.722, y: 0.042, size: 0.055, color: "spike", mood: "angry", eyes: "slits" });
    text("" + (this.coming.len() + this.falls.len()), 0.87, 0.071, 0.046, "light");
    if this.phase == "play" && this.time < 3.5 && this.shots.len() == 0 {
        if this.wave == 1 { hint("Tap ahead of the falling blobs", 0.665); }
        else if this.wave == 3 { hint("Let friends on parachutes land", 0.665); }
        else if this.wave % 5 == 0 { hint("A giant is coming", 0.665); }
    }
    if this.phase != "play" && this.wait <= 0.0 {
        let won = this.phase == "won";
        rect(0.09, 0.34, 0.82, 0.83, 0.06, "shade");
        rect(0.11, 0.36, 0.78, 0.79, 0.05, "panel");
        text(if won { "Wave " + this.wave + " is over" } else { "The village has fallen" }, 0.5, 0.445, 0.062, if won { "button" } else { "bad" });
        if won {
            for h in 0..6 { goo(#{ name: "safe" + h, x: 0.18 + h * 0.108, y: 0.5, size: 0.095, color: if this.houses[h] { ["hero", "star", "split", "ground2", "quick", "spike"][h] } else { "tough" }, mood: if this.houses[h] { "joy" } else { "sad" } }); }
            for k in 0..3 { sign("star", 0.36 + k * 0.1, 0.615, 0.08, 0.08, if k < (this.stars ?? 1) { "star" } else { "tough" }); }
            text("Houses and splats left: +" + this.sum, 0.5, 0.745, 0.042, "ink");
            text(if (this.why ?? "") != "" { this.why } else if this.stars == 2 { "No house hit makes 3 stars" } else { "Best score " + this.best }, 0.5, 0.82, 0.04, "soft");
        } else {
            goo(#{ name: "cheer", x: 0.41, y: 0.49, size: 0.18, color: "hero", mood: "sad" });
            text((if demo() { "Got to wave " } else { "You reached wave " }) + this.wave, 0.5, 0.735, 0.056, "ink");
            text("Everyone builds the houses again", 0.5, 0.81, 0.04, "soft");
        }
        for b in this.spots() { draw_button(b, b.label, paint(if b.id == "on" { "button" } else { "off" }), true); }
    }
}
