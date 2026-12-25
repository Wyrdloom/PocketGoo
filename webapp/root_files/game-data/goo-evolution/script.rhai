// Goo Evolution. The road goes toward smaller z, from x -2.6 to 2.6. `rows` are what's on it, the closest first, each with its
// `kind` ("gates", "drop", "spikes", "ball", "foes", "hole", or "wind"), `z`, and `done` once it's behind. `traits` are how often
// each thing was taken along.
// The first ten roads are in `content`, written as words, one string for each stretch of road, with & between things side by side:
//   drops FROM TO WORTH, foe X N, big X N, spikes X, ball START FAST, hole SIDE LONG (half the road), wind WAY LONG, and gates as
//   +10 | x2, with swap before gates that change places.
// After those, roads are made here and never end. `phase` is "run", "clash", "won", "lost", or "map", and `talk` is what's being said.

fn start(puzzle) {
    let game = #{ road: 1, traits: #{ start: 0, magnet: 0, shell: 0, hungry: 0, lucky: 0 }, stars: [], reached: 1, won: 0, before: "run", told: [], talk: [], said: 0, quiet: 0.0 };
    game.build();
    game.tell("road1");
    game
}

// A game kept from before the ten roads: its road is where it's got to, with a star for each one won
fn catch_up() {
    if this.stars != () { return; }
    this.stars = []; this.reached = this.road; this.won = 0; this.before = "run"; this.told = []; this.talk = []; this.said = 0; this.quiet = 0.0;
    for i in 1..this.road { if i <= 10 { this.stars.push(1); } }
    if this.phase == "won" && this.choice.len() > 0 {
        this.won = 1; this.best = this.king; this.blown = 0.0;
        if this.road <= 10 { this.stars.push(1); }
        return;
    }
    this.build();
    this.tell("road" + this.road);
}

/* ---- The tale ---- */

/* ---- Roads ---- */

// The one in `content` this road is, or looks like
fn land() { content("roads")[(this.road - 1) % 10] }
fn by_hand() { this.road <= content("roads").len() }
fn guard() { if this.by_hand() { this.land().guard } else { "The guard" } }

fn build() {
    this.helped = false; this.phase = "run"; this.time = 0.0; this.wait = 0.0; this.x = 0.0; this.z = 0.0; this.aim = 0.0; this.grab = (); this.choice = []; this.blown = 0.0;
    this.power = 10 + this.traits.start * 8 + this.help(); this.full = 0; this.shell = this.traits.shell; this.form = form_of(this.power); this.hurt = 0.0; this.next = 0;
    this.rows = [];
    if this.by_hand() { this.lay_out(); } else { this.make_up(); }
}

// Every try at a road after a loss begins with more
fn help() { min(this.tries ?? 0, 5) * 6 }

// `best` follows a goo that takes every drop, the better gate, and every goo it can, with nothing taken along
fn lay_out() {
    let land = this.land();
    let best = 10;
    let z = -13.0;
    for words in land.rows {
        let on = 0.0;
        if words.contains("|") && !words.contains("&") { best = this.put_gates(words, z, best); z -= 5.0; continue; }
        for one in words.split(" & ") {
            let w = one.split(" ");
            switch w[0] {
                "drops" => {
                    let from = parse_float(w[1]); let to = parse_float(w[2]); let n = parse_int(w[3]);
                    for k in 0..6 { this.rows.push(#{ kind: "drop", z: z - k * 1.05, x: from + (to - from) * k / 5.0, n: n, done: false }); }
                    best += n * 6; on = max(on, 8.0);
                }
                "foe" | "big" => {
                    let n = parse_int(w[2]);
                    this.rows.push(#{ kind: "foes", z: z, x: parse_float(w[1]), n: n, big: w[0] == "big", done: false });
                    if w[0] == "foe" { best += max((n * 0.34).round().to_int(), 1); }
                    on = max(on, 6.5);
                }
                "spikes" => { this.rows.push(#{ kind: "spikes", z: z, x: parse_float(w[1]), done: false }); on = max(on, 6.5); }
                "ball" => { this.rows.push(#{ kind: "ball", z: z, x: 0.0, start: parse_float(w[1]), fast: parse_float(w[2]), done: false }); on = max(on, 6.5); }
                // (A hole is a few whole slabs of the road, half as wide)
                "hole" => { let top = ((z - 2.0) / 4.0).floor() * 4.0 + 2.0; let long = parse_float(w[2]); this.rows.push(#{ kind: "hole", z: top, side: parse_int(w[1]), long: long, done: false }); on = max(on, z - top + long + 2.0); }
                "wind" => this.rows.push(#{ kind: "wind", z: z + 3.0, way: parse_int(w[1]), long: parse_float(w[2]), done: false }),
                _ => { best = this.put_gates(one, z, best); on = max(on, 5.0); }
            }
        }
        z -= on;
    }
    this.king = land.king;
    this.best = max(best, this.king);
    this.end = z - 5.0;
}

fn put_gates(words, z, best) {
    let swap = words.starts_with("swap ");
    if swap { words = words.sub_string(5); }
    let pair = [];
    for one in words.split(" | ") { pair.push(#{ op: one.sub_string(0, 1), n: parse_int(one.sub_string(1)) }); }
    this.rows.push(#{ kind: "gates", z: z, gates: pair, swap: swap, done: false });
    max(through(pair[0], best), through(pair[1], best))
}

// What a made road has plenty of: the idea of the one it looks like, and from road 21 another with it
fn ideas() {
    let look = (this.road - 1) % 10; let all = ["", "foes", "spikes", "balls", "times", "wind", "holes", "swap", "fog", "mix"];
    let ideas = [all[look]];
    if this.road > 20 { ideas.push(all[1 + (look + this.road / 10 * 3) % 8]); }
    if ideas.contains("mix") { ideas += ["wind", "holes", "swap"]; }
    ideas
}

fn make_up() {
    let ideas = this.ideas();
    let best = 10.0;
    let z = -13.0;
    let turns = 6 + min(this.road, 5);
    let times = 0;
    for i in 0..turns {
        // A line of drops, that swings from one side to the other
        let side = if random(2) == 0 { -1.0 } else { 1.0 };
        let worth = max((best * 0.03).round().to_int(), 1);
        let bend = random() * 1.4 - 0.7;
        // (Half the road is gone here, and the drops lead over the other half)
        let hole = i % 2 == 1 && ideas.contains("holes");
        if hole { bend = 0.0; this.rows.push(#{ kind: "hole", z: ((z - 2.0) / 4.0).floor() * 4.0 + 2.0, side: if side > 0.0 { -1 } else { 1 }, long: 8.0, done: false }); }
        if i % 2 == 0 && ideas.contains("wind") { this.rows.push(#{ kind: "wind", z: z + 2.0, way: if random(2) == 0 { -1 } else { 1 }, long: 13.0, done: false }); }
        for k in 0..6 { this.rows.push(#{ kind: "drop", z: z - k * 1.05, x: limit(side * 1.4 + bend * (k - 2.5) * 0.4, -2.2, 2.2), n: worth, done: false }); best += worth; }
        // Something in the way, or somebody
        let mid = z - 8.0;
        let what = random(3);
        if i % 3 != 2 { if ideas.contains("foes") { what = 0; } else if ideas.contains("spikes") { what = 1; } else if ideas.contains("balls") { what = 2; } }
        if hole {
            let n = max((best * (0.25 + random() * 0.2)).round().to_int(), 2);
            this.rows.push(#{ kind: "foes", z: mid - 3.0, x: side * 1.3, n: n, big: false, done: false });
            best += n / 3;
        } else if i == 0 || what == 0 {
            let n = max((best * (0.25 + random() * 0.2)).round().to_int(), 2);
            let more = max((best * (1.7 + random())).round().to_int(), 20);
            let s = if random(2) == 0 { -1.3 } else { 1.3 };
            this.rows.push(#{ kind: "foes", z: mid, x: s, n: n, big: false, done: false });
            this.rows.push(#{ kind: "foes", z: mid - 0.1, x: -s, n: more, big: true, done: false });
            best += n / 3;
        } else if what == 1 {
            let at = random(3);
            this.rows.push(#{ kind: "spikes", z: mid, x: (at - 1) * 1.75, done: false });
            if ideas.contains("spikes") { this.rows.push(#{ kind: "spikes", z: mid, x: ((at + 1) % 3 - 1) * 1.75, done: false }); }
        }
        else { this.rows.push(#{ kind: "ball", z: mid, x: 0.0, start: random() * 6.0, fast: 1.2 + min(this.road * 0.08, 1.0), done: false }); }
        // Two gates
        let pair = this.gates(best, i, times);
        this.rows.push(#{ kind: "gates", z: z - 14.5, gates: pair, swap: ideas.contains("swap") && i % 2 == 0, done: false });
        if pair[0].op == "x" || pair[1].op == "x" { times += 1; }
        best = max(through(pair[0], best), through(pair[1], best)) * 1.0;
        z -= 19.0;
    }
    this.king = (best * min(0.48 + this.road * 0.04, 0.8)).round().to_int();
    this.best = best.round().to_int();
    this.end = z - 5.0;
}

fn gates(best, i, times) {
    let add = max((best * (0.25 + random() * 0.25) / 5.0).round().to_int() * 5, 5);
    let less = max((best * (0.05 + random() * 0.1) / 5.0).round().to_int() * 5, 5);
    if less >= add { add = less + 5; }
    let good = if times < 3 && i % 3 == 1 || times < 4 && i % 3 == 2 && this.ideas().contains("times") { #{ op: "x", n: 2 } } else { #{ op: "+", n: add } };
    let other = switch random(4) { 0 => #{ op: "+", n: less }, 1 => if good.op == "x" { #{ op: "+", n: add } } else { #{ op: "+", n: less } }, 2 => #{ op: "-", n: less }, _ => #{ op: "/", n: 2 } };
    if random(2) == 0 { [good, other] } else { [other, good] }
}

fn through(gate, n) {
    switch gate.op { "+" => (n + gate.n).to_int(), "x" => (n * gate.n).to_int(), "-" => max(n - gate.n, 1).to_int(), _ => max(n / gate.n, 1).to_int() }
}

fn forms() { [0, 25, 60, 150, 350, 800] }
fn form_of(n) { let f = 0; for i in 0..6 { if n >= forms()[i] { f = i; } } f }
fn size() { min(0.75 + (this.power / 10.0 + 1.0).ln() * 0.27, 2.1) }

/* ---- Steering: the goo goes as far to the side as the finger does ---- */

fn on_press(x, y) { if this.phase != "run" || this.talking() { return false; } this.grab = [x, this.aim]; true }
fn on_move(x, y) { if this.grab != () { this.aim = limit(this.grab[1] + (x - this.grab[0]) * 7.0, -2.2 - this.blown, 2.2 - this.blown); } true }
fn on_release(x, y) { this.grab = (); true }

fn on_key(key) {
    this.catch_up();
    if this.talking() { return this.talk_key(key); }
    if key == "m" { return this.on_spot(if this.phase == "map" { "close" } else { "map" }); }
    if this.phase == "won" && this.choice.len() > 0 && this.wait <= 0.0 && ["1", "2", "3"].contains(key) { return this.on_spot("t" + (parse_int(key) - 1)); }
    // (Space and Enter would press the only button there is, and leave for the map in the middle of a run)
    this.phase == "clash" || this.phase == "run" && ["ArrowLeft", "ArrowRight", "a", "d", " ", "Enter"].contains(key)
}

fn can_map() { this.phase != "clash" && this.phase != "map" && this.choice.len() == 0 }
fn stops() { map_places(10, 0.18, 0.52, 0.64, 0.74) }

fn map_button() { #{ id: "map", x: 0.85, y: 0.16, w: 0.12, h: 0.12, label: "Map of the roads" } }
fn map() { let names = []; for r in content("roads") { names.push(r.name); } #{ each: "Road", places: stops(), names: names, stars: this.stars, reached: this.reached, now: this.road, far: "Road " + this.reached, far_color: "king", far_says: "Road " + this.reached + ", for practice", back_says: "Back to road " + this.road } }
fn spots() {
    this.catch_up();
    if this.talking() { return talk_spots(); }
    if this.phase == "map" { return map_spots(this.map()); }
    let all = [];
    if this.can_map() { all.push(this.map_button()); }
    if this.wait > 0.0 || this.phase == "run" || this.phase == "clash" { return all; }
    if this.phase == "lost" { return all + card_spots(lost_buttons()); }
    if this.choice.len() == 0 { all.push(#{ id: "go", x: 0.2, y: 0.88, w: 0.6, h: 0.13, label: "Road " + (this.road + 1) }); all.push(#{ id: "again", x: 0.2, y: 1.04, w: 0.6, h: 0.11, label: "Run this road again" }); return all; }
    for i in 0..this.choice.len() { all.push(#{ id: "t" + i, x: 0.09, y: 0.6 + i * 0.235, w: 0.82, h: 0.215, label: about(this.choice[i]).name + ". " + about(this.choice[i]).says }); }
    all
}

fn lost_buttons() { [["on", "Go on, 1 star", "Squeeze past the guard and go on, with one star"], ["again", "Try again", "Try this road again, with more power"]] }

fn go_to(n) { if n != this.road { this.tries = 0; } this.road = n; this.build(); this.tell("road" + n); }

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id == "map" { if !this.can_map() { return false; } sound("tap"); this.before = this.phase; this.phase = "map"; this.grab = (); return "keep"; }
    if this.phase == "map" {
        if id == "close" { sound("tap"); this.phase = this.before; return "keep"; }
        let n = map_choice(this.map(), id);
        if n < 1 { return false; }
        sound("tap");
        this.go_to(n);
        return "fresh";
    }
    if id == "on" { if this.phase != "lost" { return false; } this.helped = true; this.power = this.king; this.settle(); return "fresh"; }
    if id == "again" { sound("tap"); this.build(); return "fresh"; }
    if id == "go" { sound("tap"); this.go_to(this.road + 1); return "fresh"; }
    if !id.starts_with("t") { return false; }
    let trait_id = this.choice[parse_int(id.sub_string(1))];
    this.traits[trait_id] += 1;
    sound("evolve");
    this.go_to(this.road + 1);
    this.reached = max(this.reached, this.road);
    "fresh"
}

fn about(id) {
    switch id {
        "start" => #{ name: "Head start", says: "Begin each road with 8 more power", color: "good2" },
        "magnet" => #{ name: "Magnet", says: "Drops fly to you from afar", color: "big" },
        "shell" => #{ name: "Shell", says: "Shrug off one more hit each road", color: "good" },
        "hungry" => #{ name: "Hungry", says: "Get more from each goo you eat", color: "foe" },
        _ => #{ name: "Lucky drops", says: "Drops are worth a quarter more", color: "star" }
    }
}

/* ---- Each moment ---- */

// How far to the left gates are on their own side: 1, or -1 once they've changed places, and between while they do
fn swapped(r, time) { if r.swap == true { limit(cos(time * 1.35) * 5.0, -1.0, 1.0) } else { 1.0 } }

fn on_frame(seconds) {
    this.catch_up();
    if demo() { this.demo_on(min(seconds, 0.05)); }
    if this.talking() { this.quiet += seconds; this.wait = max(this.wait - seconds, 0.0); return true; }
    if this.phase == "map" { return true; }
    this.wait = max(this.wait - seconds, 0.0);
    this.time += seconds;
    seconds = min(seconds, 0.05);
    this.hurt = max(this.hurt - seconds, 0.0);
    if this.phase == "clash" { if this.wait <= 0.0 { this.settle(); } return true; }
    if this.phase != "run" { return true; }
    if held("ArrowLeft") || held("a") { this.aim -= seconds * 6.0; }
    if held("ArrowRight") || held("d") { this.aim += seconds * 6.0; }
    // Wind carries it off to one side, so it takes steering to stay in the middle
    let push = 0.0;
    for i in this.next..this.rows.len() {
        let r = this.rows[i];
        if r.z < this.z { break; }
        if r.kind == "wind" && this.z > r.z - r.long { push = r.way * 1.5; }
    }
    this.blown += limit(push - this.blown, -seconds * 2.4, seconds * 2.4);
    this.aim = limit(this.aim, -2.2 - this.blown, 2.2 - this.blown);
    this.x += limit(this.aim + this.blown - this.x, -seconds * 10.0, seconds * 10.0);
    // (It starts gently)
    let was = this.z;
    this.z -= setting("pace") * seconds * min(0.35 + this.time * 0.5, 1.0);
    let reach = 0.75 + this.traits.magnet * 0.45;
    for i in this.next..this.rows.len() {
        let r = this.rows[i];
        if r.z < this.z - 9.0 { break; }
        if r.done { if i == this.next { this.next += 1; } continue; }
        if r.kind == "drop" {
            // Drops within reach fly to it
            let far = distance(r.x, r.z, this.x, this.z);
            if far < 0.6 { this.rows[i].done = true; this.gain(max((r.n * (1.0 + this.traits.lucky * 0.25)).round().to_int(), r.n)); sound("drop"); this.in_row(r.n); }
            else if far < reach + 0.35 { let by = min(seconds * 13.0 / far, 1.0); this.rows[i].x += (this.x - r.x) * by; this.rows[i].z += (this.z - r.z) * by; }
            else if r.z > this.z + 1.5 { this.rows[i].done = true; this.full = 0; }
            continue;
        }
        if r.z < this.z { continue; }
        if r.kind == "hole" || r.kind == "wind" {
            if this.z < r.z - r.long { this.rows[i].done = true; }
            else if r.kind == "hole" && this.hurt <= 0.0 && this.x * r.side > 0.35 {
                // It climbs out on the side that's still there, and the finger steers on from there
                this.hit();
                let to = -1.1 * r.side - this.blown;
                if this.grab != () { this.grab[1] += to - this.aim; }
                this.aim = to;
            }
            continue;
        }
        this.rows[i].done = true;
        switch r.kind {
            "gates" => {
                let gate = r.gates[if this.x * swapped(r, this.time) < 0.0 { 0 } else { 1 }];
                let now = through(gate, this.power);
                let more = now > this.power;
                sound(if more { "gate" } else { "poor" });
                let up = now - this.power;
                if up >= 0 { this.gain(up); } else { this.power = now; this.form = min(this.form, form_of(now)); }
                this.say(label_of(gate), if more { "good" } else { "poor" });
            }
            "spikes" => this.pass_by(abs(r.x - this.x), 1.05),
            "ball" => this.pass_by(abs(ball_at(r, this.time) - this.x), 0.95),
            _ => if abs(r.x - this.x) < 1.15 {
                if this.power >= r.n { let got = max((r.n * (0.34 + this.traits.hungry * 0.15)).round().to_int(), 1); this.gain(got); sound("eat"); this.say("+" + got, "light"); this.pop(r.x, r.z, "foe"); }
                else if this.shell > 0 { this.shell -= 1; this.hurt = 0.7; sound("hit"); this.say("Shell!", "good"); }
                else { this.power = max(this.power / 2, 1); this.form = min(this.form, form_of(this.power)); this.hurt = 0.9; shake(0.7); sound("hit"); this.say("Too strong!", "light"); }
            }
        }
    }
    if this.z <= this.end + 2.4 { this.phase = "clash"; this.wait = 1.4; this.grab = (); sound("clash"); }
    true
}

fn ball_at(r, time) { sin(time * r.fast + r.start) * 1.9 }

fn gain(n) {
    this.power += n;
    let f = form_of(this.power);
    if f > this.form { this.form = f; sound("evolve"); this.say("Evolved!", "star"); this.pop(this.x, this.z, "star"); }
}

// Six drops one after the other, with none left out, give half as much again
fn in_row(n) {
    this.full = (this.full ?? 0) + 1;
    if this.full < 6 { return; }
    this.full = 0;
    this.gain(n * 3);
    sound("gate");
    rise("All six! +" + n * 3, 0.5, 0.8, 0.065, "star");
}

// Past something that hurts: right through it, or so close that it's worth a little
fn pass_by(far, wide) {
    if far < wide { this.hit(); return; }
    if far > wide + 0.32 { return; }
    let more = max(this.power / 25, 1);
    this.gain(more);
    sound("gate");
    this.say("Close one! +" + more, "star");
}

fn hit() {
    if this.shell > 0 { this.shell -= 1; this.hurt = 0.7; sound("hit"); this.say("Shell!", "good"); return; }
    let less = max(this.power / 4, 1);
    this.power = max(this.power - less, 1); this.form = min(this.form, form_of(this.power)); this.hurt = 0.9;
    shake(0.6); sound("hit"); this.say("-" + less, "poor");
}

fn pop(x, z, color) { this.look(); let at = on_screen(x, 0.8, z); if at != () { burst(at.x, at.y, color, 22); } }
fn say(words, color) { rise(words, 0.5, 0.72, 0.075, color); }

fn settle() {
    this.wait = 0.9;
    if this.power < this.king { this.phase = "lost"; this.tries = (this.tries ?? 0) + 1; sound("lose"); return; }
    this.phase = "won"; this.tries = 0; sound("win"); this.pop(0.0, this.end, "king"); this.pop(0.0, this.end, "star"); shake(0.8);
    this.won = if this.helped == true { 1 } else if this.power >= this.goal(3) { 3 } else if this.power >= this.goal(2) { 2 } else { 1 };
    if this.by_hand() {
        while this.stars.len() < this.road { this.stars.push(0); }
        this.stars[this.road - 1] = max(this.stars[this.road - 1], this.won);
    }
    this.tell("end" + this.road);
    // (Only a road that's new gives something to take along)
    if this.road < this.reached { return; }
    this.choice = shuffled(["start", "magnet", "shell", "hungry", "lucky"]);
    while this.choice.len() > 3 { this.choice.pop(); }
}

// The power it takes for two stars, or three
fn goal(stars) { this.king + ((this.best - this.king) * (if stars == 3 { 0.75 } else { 0.35 })).round().to_int() }

fn finished() { false }
fn status() { if this.phase == "map" { return "Map of the roads"; } "Road " + this.road + (if this.by_hand() { ", " + this.land().name } else { "" }) + ". Power " + this.power + ", the guard has " + this.king }

/* ---- A demo ---- */

// It begins at the third road with a few things already taken along, and again after the tenth. Every other road, it has a look at the map
fn demo_on(seconds) {
    if this.auto == () || this.road > 10 {
        this.demo_fresh(); this.auto = #{ on: "", t: 0.0, roads: 0 };
        this.stars = [3, 3]; this.reached = 3; this.traits.start = 1; this.traits.magnet = 1; this.talk = []; this.go_to(3);
    }
    let on = if this.talking() { "talk" + this.said } else { this.phase };
    if this.auto.on != on { this.auto.on = on; this.auto.t = 0.0; if on == "won" { this.auto.roads += 1; } }
    this.auto.t += seconds;
    if this.talking() { if this.auto.t > 2.4 { this.go_on(); } return; }
    switch this.phase {
        "run" => this.demo_run(seconds),
        "map" => if this.auto.t > 2.5 { this.on_spot("close"); this.auto.t = 1.0; },
        "won" => if this.wait <= 0.0 && this.auto.t > 3.4 { this.on_spot("t0"); if this.auto.roads % 2 == 1 { this.auto.look = true; } },
        "lost" => if this.auto.t > 3.0 { this.on_spot("again"); },
        _ => {}
    }
}
// To the better gate, to drops and goos it can eat, and around the rest
fn demo_run(seconds) {
    if this.auto.look == true && this.time < 0.5 { this.auto.look = false; this.on_spot("map"); return; }
    let z = this.z; let x = this.x; let power = this.power; let to = 0.0;
    let ahead = this.rows.filter(|r| !r.done && r.z < z + 0.2 && r.z > z - 16.0);
    for r in ahead {
        if r.kind == "hole" || r.kind == "wind" { continue; }
        let then = this.time + (z - r.z) / setting("pace"); let there = r.z;
        let beside = ahead.filter(|o| o.kind == r.kind && abs(o.z - there) < 0.5);
        to = switch r.kind {
            "drop" => r.x,
            "gates" => { let left = through(r.gates[0], power) > through(r.gates[1], power); if left == (swapped(r, then) >= 0.0) { -1.3 } else { 1.3 } }
            "spikes" => { let best = 9.0; let free = 0.0; for at in [0.0, -1.9, 1.9, -1.3, 1.3] { if abs(at - x) < best && !beside.some(|o| abs(o.x - at) < 1.1) { best = abs(at - x); free = at; } } free }
            "ball" => if ball_at(r, then) > 0.0 { -1.9 } else { 1.9 },
            _ => { let most = 0; let prey = if beside.len() > 1 { 0.0 } else { -r.x }; for o in beside { if power >= o.n && o.n > most { most = o.n; prey = o.x; } } prey }
        };
        break;
    }
    for r in this.rows { if r.kind == "hole" && r.z > z - 3.0 && r.z - r.long < z && to * r.side > -0.4 { to = -0.9 * r.side; } }
    this.aim += limit(limit(to - this.blown, -2.2 - this.blown, 2.2 - this.blown) - this.aim, -6.0 * seconds, 6.0 * seconds);
}

/* ---- Drawing ---- */

fn look() { let z = this.z; let s = this.size(); camera(this.x * 0.5, 4.3 + s, z + 6.6 + s, this.x * 0.5, 0.6, z - 6.0, 46); }

// What stands on the rocks beside the road, at the top of one
fn scenery(kind, x, y, z, n, land) {
    let side = if x < 0.0 { -1 } else { 1 };
    switch kind {
        "flowers" => for k in 0..3 {
            let fx = x + (k - 1) * 0.75; let up = y + 0.9 + (n + k) % 3 * 0.25; let fz = z + k % 2 * 0.5;
            solid_can(#{ x: fx, y: up - 0.6, z: fz, w: 0.09, h: 1.3, color: "leaves", look: "grass" });
            for p in 0..5 { let a = p * 1.2566 + n; solid_ball(#{ x: fx + sin(a) * 0.24, y: up + cos(a) * 0.24, z: fz, size: 0.26, color: if (n + k) % 2 == 0 { land.leaves } else { "petal" } }); }
            solid_ball(#{ x: fx, y: up, z: fz + 0.1, size: 0.24, color: "trunk" });
        },
        "brambles" => {
            for k in 0..3 { tangle(x + (k - 1) * 0.9, y + 0.35 + k % 2 * 0.35, z, 1.15 - k % 2 * 0.2, land.leaves); }
        }
        "boulders" => { solid_ball(#{ x: x - 0.3, y: y + 0.5, z: z, w: 1.5, h: 1.25, d: 1.4, turn: n * 40, color: land.edge, look: "stone" }); solid_ball(#{ x: x + 0.7, y: y + 0.25, z: z + 0.6, size: 0.75, color: land.rock, look: "stone" }); if n == 1 { solid_ball(#{ x: x - 0.25, y: y + 1.4, z: z, w: 0.95, h: 0.8, color: land.rock, look: "stone" }); } },
        "falls" => { for k in [-1, 1] { solid_block(#{ x: x + k * 0.8, y: y - 0.4, z: z + 1.5, w: 0.7, h: 4.4, d: 0.5, round: 0.2, color: "drop", look: "water" }); solid_ball(#{ x: x + k * 0.8, y: -3.9, z: z + 1.8, w: 1.4, h: 0.7, color: "light" }); } solid_ball(#{ x: x, y: y + 1.5, z: z, w: 1.6, h: 1.0, color: land.leaves, look: "grass" }); },
        "windmills" => if n == 1 {
            solid_can(#{ x: x, y: y + 1.2, z: z, w: 1.0, h: 2.8, top: 0.6, color: "light", look: "stone" });
            solid_can(#{ x: x, y: y + 2.9, z: z, w: 0.9, h: 0.7, top: 0, color: land.leaves });
            for k in 0..4 { let a = k * 90.0 + this.time * 110.0; let r = a * 0.0174533; solid_block(#{ x: x + sin(r) * 0.75, y: y + 2.4 + cos(r) * 0.75, z: z + 0.6, w: 0.28, h: 1.3, d: 0.05, roll: a, color: "trunk", look: "wood", seed: k + 1 }); }
        } else { solid_can(#{ x: x, y: y + 0.8, z: z, w: 1.4, h: 1.5, top: 0, color: land.leaves }); solid_can(#{ x: x, y: y + 1.6, z: z, w: 1.0, h: 1.2, top: 0, color: "light" }); },
        "ropes" => { solid_block(#{ x: side * 3.25, y: 0.9, z: z, w: 0.24, h: 2.2, d: 0.24, color: "trunk", look: "wood" }); for k in 0..4 { let a = k - 1.5; solid_block(#{ x: side * 3.25, y: 1.35 + a * a * 0.12, z: z + 2.0 + a, w: 0.09, h: 0.09, d: 1.05, color: "spike" }); } },
        "crystals" => for k in 0..3 { solid_can(#{ x: x + (k - 1) * 0.65, y: y + 0.8 + k % 2 * 0.4, z: z + k % 2 * 0.4, w: 0.55, h: 1.9 + (n + k) % 2 * 0.7, top: 0, roll: (k - 1) * -16, color: if (n + k) % 2 == 0 { land.leaves } else { "#d58cff" }, look: "glow" }); },
        "bare" => { solid_can(#{ x: x, y: y + 1.0, z: z, w: 0.36, h: 2.4, top: 0.5, color: "ink", look: "wood" }); for k in 0..3 { let r = [-48, 42, -30][k]; solid_can(#{ x: x - r * 0.013, y: y + 1.3 + k * 0.4, z: z, w: 0.15, h: 1.3, top: 0.4, roll: r * -1, color: "ink", look: "wood" }); } },
        "banners" => {
            solid_block(#{ x: x, y: y + 1.0, z: z, w: 1.3, h: 3.0, d: 1.3, color: land.edge, look: "stone" });
            for k in [-1, 1] { solid_block(#{ x: x + k * 0.45, y: y + 2.7, z: z + 0.45, w: 0.35, h: 0.4, d: 0.35, color: land.edge, look: "stone" }); }
            solid_block(#{ x: x, y: y + 1.5, z: z + 0.7, w: 0.7, h: 1.4, d: 0.06, color: land.leaves }); solid_ball(#{ x: x, y: y + 1.6, z: z + 0.74, w: 0.3, h: 0.3, d: 0.08, color: "star" });
        }
        _ => if n == 1 { solid_tree(#{ x: x, y: y + 0.1, z: z, w: 2.1, h: 3.1, color: "leaves", trunk: "trunk", seed: n + side }); }
    }
}

fn tangle(x, y, z, size, color) {
    solid_ball(#{ x: x, y: y, z: z, size: size, color: color, look: "grass" });
    for k in 0..5 { let r = (k - 2) * 42.0; let a = r * 0.0174533; solid_can(#{ x: x + sin(a) * size * 0.56, y: y + cos(a) * size * 0.56, z: z + 0.15, w: 0.16, h: 0.42, top: 0, roll: r, color: "spike" }); }
}

// Whether there's no road on this side here
fn gone(z, side) {
    for i in this.next..this.rows.len() {
        let r = this.rows[i];
        if r.z < z - 20.0 { break; }
        if r.kind == "hole" && r.side == side && z < r.z && z > r.z - r.long { return true; }
    }
    false
}

fn cage(who, free) {
    let p = content("people")[who];
    let x = 1.95; let z = this.end - 0.3;
    solid_goo(#{ name: "friend", x: x, y: 0.02 + (if free { abs(wave(4.0, 0.0)) * 0.3 } else { 0.0 }), z: z, w: 1.0, h: 0.96, color: p.color, mood: if free { "joy" } else { "worried" }, wears: if who == "tumble" { ["sprout"] } else { ["halo"] } });
    if free { return; }
    for k in 0..5 { solid_can(#{ x: x - 0.62 + k * 0.31, y: 0.8, z: z + 0.62, w: 0.07, h: 1.6, color: "steel" }); }
    solid_block(#{ x: x, y: 1.62, z: z, w: 1.45, h: 0.1, d: 1.4, round: 0.03, color: "steel" });
}

// The King of Gloom's castle, past the end of the last road, with him looking down from it
fn castle() {
    let z = this.end - 13.0;
    solid_block(#{ x: 0, y: 1.5, z: z, w: 11, h: 9, d: 2, color: "#55486b", look: "stone" });
    for s in [-1, 1] { solid_can(#{ x: s * 4.4, y: 3.0, z: z + 0.6, w: 2.6, h: 12, color: "#64557c", look: "stone" }); solid_can(#{ x: s * 4.4, y: 10.2, z: z + 0.6, w: 3.2, h: 2.6, top: 0, color: "#8a3f6b" }); }
    for k in 0..5 { solid_block(#{ x: (k - 2) * 1.5, y: 6.25, z: z + 0.7, w: 0.8, h: 0.7, d: 0.6, color: "#64557c", look: "stone" }); }
    // The gates, which are shut
    solid_block(#{ x: 0, y: 1.2, z: z + 1.05, w: 3.0, h: 3.6, d: 0.2, round: 0.1, color: "trunk", look: "wood" });
    for k in 0..4 { solid_block(#{ x: 0, y: 0.1 + k * 0.8, z: z + 1.2, w: 3.0, h: 0.14, d: 0.1, color: "ink" }); }
    for s in [-1, 1] { solid_block(#{ x: s * 2.6, y: 3.6, z: z + 1.05, w: 0.6, h: 1.0, d: 0.1, round: 0.1, color: "star", look: "glow" }); }
    solid_goo(#{ name: "watching", x: 0, y: 5.9, z: z + 0.2, w: 1.9, h: 1.9, color: "king", mood: if this.phase == "won" { "surprised" } else { "angry" }, eyes: "slits", wears: ["crown", "cape"] });
}

fn draw_map() {
    plain_rect(-2.0, -1.0, 5.0, 4.0, "#5aa35a");
    // From the green valley up to the gloom around the castle
    plain_rect(-2.0, -1.0, 5.0, 1.62, "#6a5a86");
    for i in 0..7 { plain_oval(-0.25 + i * 0.22, 0.5 + i % 2 * 0.03, 0.34, 0.24, "#6a5a86"); }
    for i in 0..8 { plain_oval([-0.1, 0.62, 0.12, 0.72, -0.12, 0.66, 0.24, 0.7][i], [0.84, 0.8, 1.0, 1.06, 1.18, 1.28, 1.36, 1.42][i], 0.42, 0.15, "#4f9350"); }
    for i in 0..6 { let x = [0.04, 0.9, 0.35, 0.06, 0.92, 0.62][i]; let y = [0.92, 0.9, 0.98, 1.16, 1.2, 1.16][i]; plain_rect(x + 0.018, y + 0.05, 0.014, 0.04, "trunk"); plain_oval(x - 0.018, y + 0.012, 0.046, 0.044, "leaves"); plain_oval(x + 0.022, y + 0.006, 0.05, 0.048, "leaves"); oval(x - 0.004, y - 0.022, 0.058, 0.058, "leaves"); }
    // The castle, at the end of the way
    let places = stops();
    let last = places[9];
    let x = 0.36;
    tube([[last[0], last[1]], [0.68, 0.55], [x + 0.11, 0.53]], 0.034, "path");
    rect(x, 0.36, 0.22, 0.18, 0.01, "#453a5c");
    for s in 0..2 { rect(x - 0.045 + s * 0.23, 0.31, 0.08, 0.24, 0.01, "#54476e"); triangle(x - 0.06 + s * 0.23, 0.22, 0.11, 0.1, "#8a3f6b"); }
    rect(x + 0.07, 0.45, 0.08, 0.1, 0.03, "trunk");
    goo(#{ name: "map king", x: x + 0.05, y: 0.255, size: 0.12, color: "king", mood: "angry", eyes: "slits" });
    sign("crown", x + 0.078, 0.222, 0.064, 0.054, "star");
    text("The Way to the Castle", 0.5, 0.08, 0.066, "light");
    let map = this.map();
    draw_map_stars(map, 0.34, 0.13);
    draw_map_path(map);
}

fn draw() {
    this.catch_up();
    if this.phase == "map" { this.draw_map(); return; }
    this.look();
    let land = this.land();
    let fog = if land.fog != () { land.fog } else if !this.by_hand() && this.ideas().contains("fog") { 15.0 } else { 0.0 };
    let clear = this.phase != "run";
    sky(land.sky, land.low);
    if fog > 0.0 { haze(land.low, 12.0, 34.0); } else { haze(land.low, 24.0, 46.0); }
    let z = this.z;
    solid_block(#{ x: 0, y: -4.5, z: z - 20, w: 110, h: 1, d: 110, color: land.sea, look: "water" });
    // The road, in slabs that stay where they are
    let first = ((z + 9.0) / 4.0).floor().to_int();
    for k in 0..14 {
        let at = (first - k) * 4.0;
        if at < this.end - 9.0 { break; }
        let paved = if land.look == () { "stone" } else { land.look };
        let left = this.gone(at, -1);
        let right = this.gone(at, 1);
        if !left && !right { solid_block(#{ x: 0, y: -0.5, z: at, w: 6.0, h: 1, d: 3.94, color: land.road, look: paved }); }
        for side in [-1, 1] {
            if if side < 0 { left } else { right } {
                // A few broken ends stick out over the hole, with a striped board along its edge
                solid_block(#{ x: side * 0.12, y: 0.1, z: at, w: 0.14, h: 0.2, d: 3.94, color: "poor" });
                for k in 0..4 { solid_block(#{ x: side * 0.12, y: 0.11, z: at - 1.5 + k, w: 0.16, h: 0.21, d: 0.45, color: "light" }); }
                for k in 0..3 { solid_block(#{ x: side * (0.3 + k % 2 * 0.12), y: -0.3, z: at - 1.3 + k * 1.3, w: 0.5, h: 0.22, d: 0.5, roll: side * -14, color: land.road, look: "wood" }); }
                continue;
            }
            if left || right { solid_block(#{ x: side * 1.5, y: -0.5, z: at, w: 3.0, h: 1, d: 3.94, color: land.road, look: paved }); }
            solid_block(#{ x: side * 2.95, y: 0.14, z: at, w: 0.34, h: 0.34, d: 3.7, round: 0.08, color: land.edge, look: paved });
            let n = abs((first - k) * 7 + side * 3) % 5;
            if land.beside == "ropes" { this.scenery("ropes", side * 1.0, 0.0, at, n, land); }
            if n < 3 {
                let x = side * (6.2 + n * 1.3);
                let top = -0.9 + n * 0.5;
                solid_ball(#{ x: x, y: -3.4, z: at, w: 4.2, h: 4.4 + n, d: 3.6, turn: n * 50, color: land.rock, look: "stone" });
                solid_ball(#{ x: x, y: top - 0.4, z: at, w: 3.1, h: 1.5, d: 2.8, color: if ["trees", "flowers", "falls"].contains(land.beside) { "leaves" } else { mix(land.rock, "light", if land.beside == "windmills" { 0.6 } else { 0.12 }) }, look: "grass" });
                if land.beside != "ropes" { this.scenery(land.beside, x, top, at, n, land); }
            }
        }
    }
    if this.road == 10 && this.end > z - 34.0 { this.castle(); }
    let labels = [];
    for i in this.next..this.rows.len() {
        let r = this.rows[i];
        if r.z < z - 42.0 { break; }
        if r.z > z + 2.5 && r.kind != "wind" { continue; }
        switch r.kind {
            "drop" => if !r.done { solid_ball(#{ x: r.x, y: 0.42 + wave(3.0, r.z) * 0.08, z: r.z, w: 0.36, h: 0.42, color: "drop", look: "jelly" }); },
            "hole" => {},
            // Arrows that go the way the wind does
            "wind" => for k in 0..(r.long / 3.0).to_int() {
                let az = r.z - 1.5 - k * 3.0;
                if az > z + 2.0 || az < z - 34.0 { continue; }
                let ax = ((this.time * 0.8 + k * 0.37) % 1.0 * 3.6 - 1.8) * r.way;
                for s in [-1, 1] { solid_block(#{ x: ax, y: 0.06, z: az + s * 0.27, w: 0.8, h: 0.06, d: 0.2, turn: s * r.way * 42, color: "button" }); }
                solid_block(#{ x: ax - r.way * 0.9, y: 1.2 + k % 3 * 0.5, z: az, w: 1.5, h: 0.04, d: 0.05, color: fade("light", 0.5) });
            },
            "gates" => for g in 0..2 {
                let gate = r.gates[g];
                let color = switch gate.op { "+" => "good", "x" => "good2", _ => "poor" };
                let to = swapped(r, this.time);
                let x = if g == 0 { -1.36 } else { 1.36 } * to;
                let rz = r.z - g * (1.0 - abs(to)) * 0.4;
                solid_block(#{ x: x, y: 1.25, z: rz, w: 2.5, h: 1.9, d: 0.08, color: fade(color, 0.55), look: "jelly" });
                for s in [-1, 1] { solid_can(#{ x: x + s * 1.27, y: 1.2, z: rz, w: 0.17, h: 2.5, color: color }); }
                solid_block(#{ x: x, y: 2.35, z: rz, w: 2.6, h: 0.24, d: 0.22, round: 0.08, color: color });
                // (Two arrows on top say that these change places)
                if r.swap == true && g == 0 { solid_block(#{ x: 0, y: 2.85, z: r.z, w: 1.5, h: 0.13, d: 0.1, color: "star" }); for s in [-1, 1] { solid_can(#{ x: s * 0.9, y: 2.85, z: r.z, w: 0.5, h: 0.45, top: 0, roll: s * 90, color: "star" }); } }
                labels.push([x, 1.3, rz, if fog > 0.0 && r.z < z - fog { "?" } else { label_of(gate) }, 1.0]);
            },
            "spikes" => for k in 0..6 { let sx = r.x - 0.75 + (k % 3) * 0.75; solid_can(#{ x: sx, y: 0.36, z: r.z - (k / 3) * 0.55, w: 0.5, h: 0.8, top: 0, color: "spike", look: "stone" }); },
            "ball" => {
                let x = ball_at(r, this.time);
                solid_ball(#{ x: x, y: 0.65, z: r.z, size: 1.2, roll: -x * 95.0, color: "ball", look: "stone", seed: 1 });
                for k in 0..8 { let a = (k * 45.0 - x * 95.0) * 0.0174533; solid_can(#{ x: x + sin(a) * 0.66, y: 0.65 + cos(a) * 0.66, z: r.z, w: 0.3, h: 0.36, top: 0, roll: k * 45.0 - x * 95.0, color: "spike" }); }
            }
            _ => if !r.done {
                let s = if r.big { 1.6 } else { 0.85 };
                let c = if r.big { "big" } else { "foe" };
                solid_goo(#{ name: "foe" + i, x: r.x, y: 0, z: r.z, w: s, h: s, color: c, turn: 0, mood: if r.big { "angry" } else { "worried" }, eyes: if r.big { "slits" } else { "one" }, wears: if r.big { ["horns"] } else { [] } });
                if !r.big { for k in [-1, 1] { solid_goo(#{ name: "foe" + i + k, x: r.x + k * 0.62, y: 0, z: r.z - 0.45, w: 0.6, h: 0.6, color: c, mood: "worried", eyes: "one" }); } }
                labels.push([r.x, s + 0.55, r.z, if fog > 0.0 && r.z < z - fog { "?" } else { "" + r.n }, 0.85]);
            }
        }
    }
    // The king, on his step
    if this.end > z - 44.0 {
        solid_can(#{ x: 0, y: 0.12, z: this.end, w: 4.4, h: 0.3, color: land.edge, look: "stone" });
        for s in [-1, 1] { solid_can(#{ x: s * 2.4, y: 1.4, z: this.end - 1.4, w: 0.5, h: 3.0, color: land.edge, look: "stone" }); solid_ball(#{ x: s * 2.4, y: 3.05, z: this.end - 1.4, size: 0.6, color: "star" }); }
        if this.by_hand() && land.friend != () { this.cage(land.friend, this.phase == "won"); }
        if this.phase != "won" || (this.road == 10 && this.talking() && this.talk[this.said][0] == "smudge") {
            let push = if this.phase == "clash" { sin(this.time * 40.0) * 0.05 } else { 0.0 };
            solid_goo(#{ name: "king", x: push, y: 0.27, z: this.end, w: 2.3, h: 2.3, color: land.guard_color, mood: if this.phase == "lost" { "joy" } else if this.phase == "won" { "dizzy" } else { "angry" }, eyes: "slits", wears: land.wears });
            if this.phase != "won" { labels.push([0.0, 3.4, this.end, "" + this.king, 1.0]); }
        }
    }
    let s = this.size();
    let mood = switch this.phase { "won" => "joy", "lost" => "dizzy", "clash" => "angry", _ => if this.hurt > 0.0 { "surprised" } else { "happy" } };
    let wears = [[], ["sprout"], ["horns"], ["horns", "scarf"], ["horns", "wings"], ["crown", "wings"]][this.form];
    if this.hurt <= 0.0 || (this.time * 12.0).to_int() % 3 != 0 {
        solid_goo(#{ name: "hero", x: if this.phase == "run" { this.x } else { this.x * this.wait }, y: if this.phase == "run" && this.gone(z, if this.x < 0.0 { -1 } else { 1 }) && abs(this.x) > 0.35 { -0.6 } else { 0.0 }, z: z, w: s, h: s * 0.92, color: "hero", turn: if this.phase == "won" { 0 } else { 180 - (this.aim - this.x) * 30.0 }, mood: mood, wears: wears });
        // Flicker lights the way through the fog
        if fog > 0.0 { solid_goo(#{ name: "flicker", x: glide("flicker", if this.x > 0.0 { this.x - 1.1 } else { this.x + 1.1 }), y: 1.1 + wave(2.2, 0.0) * 0.12, z: z - 0.6, w: 0.5, h: 0.48, turn: 180, color: content("people").flicker.color, mood: "happy", wears: ["halo", "wings"] }); }
        // Its shells go around it
        for k in 0..this.shell { let a = this.time * 2.4 + k * 6.2832 / this.shell; solid_can(#{ x: this.x + sin(a) * s * 0.75, y: s * 0.45, z: z + cos(a) * s * 0.75, w: 0.4, h: 0.1, tilt: 90, turn: a * 57.29578, color: "good", look: "glow" }); }
    }
    labels.push([this.x, s + 0.5, z, "" + this.power, 0.8]);
    labels.reverse();
    for l in labels {
        if l[2] > z + 1.0 { continue; }
        let at = on_screen(l[0], l[1], l[2]);
        if at == () || at.far < 2.0 || at.y < 0.19 { continue; }
        let size = l[4] * 0.95 / at.far;
        if size < 0.02 { continue; }
        let w = size * (l[3].len() * 0.62 + 0.55);
        rect(at.x - w / 2, at.y - size * 0.62, w, size * 1.24, size * 0.5, "shade");
        text(l[3], at.x, at.y + size * 0.04, size, "light");
    }
    this.over();
    if this.talking() {
        this.draw_talk();
    }
}

fn label_of(gate) { switch gate.op { "x" => "×" + gate.n, "/" => "÷" + gate.n, "-" => "-" + gate.n, _ => "+" + gate.n } }

fn over() {
    badge("Road " + this.road, 0.03, 0.03, 0.26);
    // Its power beside the king's
    rect(0.32, 0.03, 0.65, 0.085, 0.042, "shade");
    let part = limit(this.power * 1.0 / this.king, 0.0, 1.0);
    rect(0.345, 0.053, 0.42, 0.04, 0.02, "ink");
    if part > 0.06 { rect(0.35, 0.058, 0.41 * part, 0.03, 0.015, if part >= 1.0 { "good" } else { "hero" }); }
    sign("crown", 0.785, 0.048, 0.052, 0.045, "star");
    text("" + this.king, 0.9, 0.073, min(0.042, 0.19 / ("" + this.king).len()), "light");
    // How far along the road it is
    let along = limit(this.z / this.end, 0.0, 1.0);
    rect(0.35, 0.128, 0.6, 0.014, 0.007, "shade");
    oval(0.34 + 0.6 * along, 0.122, 0.026, 0.026, "star");
    if this.can_map() {
        draw_map_button(this.map_button());
    }
    if this.talking() { return; }
    // The road's name, as it begins
    if this.phase == "run" && this.time < 3.0 { let name = if this.by_hand() { this.land().name } else { this.land().theme }; rect(0.14, 0.2, 0.68, 0.09, 0.045, "shade"); text(name, 0.48, 0.246, fits(name, 0.62, 0.055), "light"); }
    if this.time < 5.0 && this.phase == "run" && this.road == 1 { hint("Slide left and right", 1.445); }
    if this.phase == "lost" && this.wait <= 0.0 {
        draw_card(#{ title: this.guard() + " was stronger", good: false, goo: "hero", says: this.power + " against " + this.king + ". Next time, begin with " + (10 + this.traits.start * 8 + this.help()) }, lost_buttons());
    } else if this.phase == "won" && this.wait <= 0.0 {
        let new_one = this.choice.len() > 0;
        rect(0.05, 0.33, 0.9, if new_one { 1.0 } else { 0.86 }, 0.06, "#1d1538f2");
        text(this.guard() + (if this.road == 10 { " steps aside!" } else { " is beaten!" }), 0.5, 0.39, 0.054, "light");
        for i in 0..3 { let big = if i == 1 { 0.1 } else { 0.085 }; sign("star", 0.5 + (i - 1) * 0.11 - big / 2, 0.475 - big / 2, big, big, if i < this.won { "star" } else { "closed" }); }
        if !new_one {
            goo(#{ name: "cheer", x: 0.41, y: 0.55, size: 0.18, color: "hero", mood: "joy" });
            text(if this.won < 3 { "Power " + this.power + ". The next star takes " + this.goal(this.won + 1) } else { "Power " + this.power + ". All the stars!" }, 0.5, 0.81, 0.038, "light");
            rect(0.2, 0.88, 0.6, 0.13, 0.05, "button"); text("Road " + (this.road + 1), 0.5, 0.946, 0.056, "light");
            rect(0.2, 1.04, 0.6, 0.11, 0.05, "panel"); text("Run it again", 0.5, 1.096, 0.048, "ink");
            return;
        }
        text("Choose one to take along", 0.5, 0.56, 0.042, "light");
        for i in 0..this.choice.len() {
            let id = this.choice[i];
            let a = about(id);
            let y = 0.6 + i * 0.235;
            rect(0.09, y, 0.82, 0.215, 0.045, "panel");
            if demo() && i == 0 && this.auto.t > 1.2 { frame(0.085, y - 0.005, 0.83, 0.225, 0.05, 0.014, "star"); }
            oval(0.125, y + 0.033, 0.15, 0.15, a.color);
            switch id {
                "start" => sign("arrow", 0.16, y + 0.068, 0.08, 0.08, "light"),
                "magnet" => { tube([[0.172, y + 0.075], [0.172, y + 0.115], [0.2, y + 0.138], [0.228, y + 0.115], [0.228, y + 0.075]], 0.022, "light"); }
                "shell" => sign("shield", 0.16, y + 0.066, 0.08, 0.085, "light"),
                "hungry" => goo(#{ name: "hungry", x: 0.155, y: y + 0.06, size: 0.09, color: "hero", mood: "joy" }),
                _ => sign("drop", 0.163, y + 0.063, 0.074, 0.09, "light")
            }
            text_left(a.name, 0.31, y + 0.07, 0.056, "ink");
            text_left(a.says, 0.31, y + 0.125, 0.031, "soft");
            for k in 0..min(this.traits[id], 6) { plain_oval(0.31 + k * 0.04, y + 0.16, 0.026, 0.026, a.color); }
        }
    }
}
