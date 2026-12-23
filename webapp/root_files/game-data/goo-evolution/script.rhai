// Goo Evolution. The road goes toward smaller z, from x -2.6 to 2.6. `rows` are what's on it, the closest first, each with its
// `kind` ("gates", "drop", "spikes", "ball", or "foes"), `z`, and `done` once it's behind. `traits` are how often each thing was taken along.

fn start(puzzle) {
    let game = #{ road: 1, traits: #{ start: 0, magnet: 0, shell: 0, hungry: 0, lucky: 0 } };
    game.build();
    game
}

fn build() {
    this.phase = "run"; this.time = 0.0; this.wait = 0.0; this.x = 0.0; this.z = 0.0; this.aim = 0.0; this.grab = (); this.choice = [];
    this.power = 10 + this.traits.start * 8; this.shell = this.traits.shell; this.form = form_of(this.power); this.hurt = 0.0; this.next = 0;
    // `best` follows a goo that takes every drop and the better gate, so the king is always within reach
    let best = 10.0;
    this.rows = [];
    let z = -13.0;
    let turns = 6 + min(this.road, 5);
    let times = 0;
    for i in 0..turns {
        // A line of drops, that swings from one side to the other
        let side = if random(2) == 0 { -1.0 } else { 1.0 };
        let worth = max((best * 0.03).round().to_int(), 1);
        let bend = random() * 1.4 - 0.7;
        for k in 0..6 { this.rows.push(#{ kind: "drop", z: z - k * 1.05, x: limit(side * 1.4 + bend * (k - 2.5) * 0.4, -2.2, 2.2), n: worth, done: false }); best += worth; }
        // Something in the way, or somebody
        let mid = z - 8.0;
        let what = random(3);
        if i == 0 || what == 0 {
            let n = max((best * (0.25 + random() * 0.2)).round().to_int(), 2);
            let more = max((best * (1.7 + random())).round().to_int(), 20);
            let s = if random(2) == 0 { -1.3 } else { 1.3 };
            this.rows.push(#{ kind: "foes", z: mid, x: s, n: n, big: false, done: false });
            if this.road > 1 || i > 1 { this.rows.push(#{ kind: "foes", z: mid - 0.1, x: -s, n: more, big: true, done: false }); }
            best += n / 3;
        } else if what == 1 { this.rows.push(#{ kind: "spikes", z: mid, x: (random(3) - 1) * 1.75, done: false }); }
        else { this.rows.push(#{ kind: "ball", z: mid, x: 0.0, start: random() * 6.0, fast: 1.2 + min(this.road * 0.08, 1.0), done: false }); }
        // Two gates
        let pair = this.gates(best, i, times);
        this.rows.push(#{ kind: "gates", z: z - 14.5, gates: pair, done: false });
        if pair[0].op == "x" || pair[1].op == "x" { times += 1; }
        best = max(through(pair[0], best), through(pair[1], best)) * 1.0;
        z -= 19.0;
    }
    this.king = (best * min(0.48 + this.road * 0.04, 0.8)).round().to_int();
    this.end = z - 5.0;
}

fn gates(best, i, times) {
    let add = max((best * (0.25 + random() * 0.25) / 5.0).round().to_int() * 5, 5);
    let less = max((best * (0.05 + random() * 0.1) / 5.0).round().to_int() * 5, 5);
    if less >= add { add = less + 5; }
    let good = if times < 3 && i % 3 == 1 { #{ op: "x", n: 2 } } else { #{ op: "+", n: add } };
    let other = switch random(if this.road == 1 { 2 } else { 4 }) { 0 => #{ op: "+", n: less }, 1 => if good.op == "x" { #{ op: "+", n: add } } else { #{ op: "+", n: less } }, 2 => #{ op: "-", n: less }, _ => #{ op: "/", n: 2 } };
    if random(2) == 0 { [good, other] } else { [other, good] }
}

fn through(gate, n) {
    switch gate.op { "+" => (n + gate.n).to_int(), "x" => (n * gate.n).to_int(), "-" => max(n - gate.n, 1).to_int(), _ => max(n / gate.n, 1).to_int() }
}

fn forms() { [0, 25, 60, 150, 350, 800] }
fn form_of(n) { let f = 0; for i in 0..6 { if n >= forms()[i] { f = i; } } f }
fn size() { min(0.75 + (this.power / 10.0 + 1.0).ln() * 0.27, 2.1) }

/* ---- Steering: the goo goes as far to the side as the finger does ---- */

fn on_press(x, y) { if this.phase != "run" { return false; } this.grab = [x, this.aim]; true }
fn on_move(x, y) { if this.grab != () { this.aim = limit(this.grab[1] + (x - this.grab[0]) * 7.0, -2.2, 2.2); } true }
fn on_release(x, y) { this.grab = (); true }

fn on_key(key) {
    if this.phase == "won" && this.choice.len() > 0 && this.wait <= 0.0 && ["1", "2", "3"].contains(key) { return this.on_spot("t" + (parse_int(key) - 1)); }
    this.phase == "run" && ["ArrowLeft", "ArrowRight", "a", "d"].contains(key)
}

fn spots() {
    if this.wait > 0.0 || this.phase == "run" || this.phase == "clash" { return []; }
    if this.phase == "lost" { return [#{ id: "again", x: 0.2, y: 0.9, w: 0.6, h: 0.13, label: "Try this road again" }]; }
    let all = [];
    for i in 0..this.choice.len() { all.push(#{ id: "t" + i, x: 0.09, y: 0.6 + i * 0.235, w: 0.82, h: 0.215, label: about(this.choice[i]).name + ". " + about(this.choice[i]).says }); }
    all
}

fn on_spot(id) {
    if id == "again" { sound("tap"); this.build(); return true; }
    let trait_id = this.choice[parse_int(id.sub_string(1))];
    this.traits[trait_id] += 1;
    this.road += 1;
    sound("evolve");
    this.build();
    true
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

fn on_frame(seconds) {
    this.wait = max(this.wait - seconds, 0.0);
    this.time += seconds;
    seconds = min(seconds, 0.05);
    this.hurt = max(this.hurt - seconds, 0.0);
    if this.phase == "clash" { if this.wait <= 0.0 { this.settle(); } return true; }
    if this.phase != "run" { return true; }
    if held("ArrowLeft") || held("a") { this.aim -= seconds * 6.0; }
    if held("ArrowRight") || held("d") { this.aim += seconds * 6.0; }
    this.aim = limit(this.aim, -2.2, 2.2);
    this.x += limit(this.aim - this.x, -seconds * 10.0, seconds * 10.0);
    // (It starts gently)
    let was = this.z;
    this.z -= setting("pace") * seconds * min(0.35 + this.time * 0.5, 1.0);
    let reach = 0.75 + this.traits.magnet * 0.45;
    for i in this.next..this.rows.len() {
        let r = this.rows[i];
        if r.z < this.z - 4.0 { break; }
        if r.done { if i == this.next { this.next += 1; } continue; }
        if r.kind == "drop" {
            // Drops within reach fly to it
            let far = distance(r.x, r.z, this.x, this.z);
            if far < 0.6 { this.rows[i].done = true; this.gain(max((r.n * (1.0 + this.traits.lucky * 0.25)).round().to_int(), r.n)); sound("drop"); }
            else if far < reach + 0.35 { let by = min(seconds * 13.0 / far, 1.0); this.rows[i].x += (this.x - r.x) * by; this.rows[i].z += (this.z - r.z) * by; }
            else if r.z > this.z + 1.5 { this.rows[i].done = true; }
            continue;
        }
        if r.z < this.z { continue; }
        this.rows[i].done = true;
        switch r.kind {
            "gates" => {
                let gate = r.gates[if this.x < 0.0 { 0 } else { 1 }];
                let now = through(gate, this.power);
                let more = now > this.power;
                sound(if more { "gate" } else { "poor" });
                let up = now - this.power;
                if up >= 0 { this.gain(up); } else { this.power = now; this.form = min(this.form, form_of(now)); }
                this.say(label_of(gate), if more { "good" } else { "poor" });
            }
            "spikes" => if abs(r.x - this.x) < 1.05 { this.hit(); },
            "ball" => if abs(ball_at(r, this.time) - this.x) < 0.95 { this.hit(); },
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
    if this.power >= this.king {
        this.phase = "won"; sound("win"); this.pop(0.0, this.end, "king"); this.pop(0.0, this.end, "star"); shake(0.8);
        this.choice = shuffled(["start", "magnet", "shell", "hungry", "lucky"]);
        while this.choice.len() > 3 { this.choice.pop(); }
    } else { this.phase = "lost"; sound("lose"); }
}

fn finished() { false }
fn status() { "Road " + this.road + ". Power " + this.power + ", the king has " + this.king }

/* ---- Drawing ---- */

fn look() { let z = this.z; let s = this.size(); camera(this.x * 0.5, 4.3 + s, z + 6.6 + s, this.x * 0.5, 0.6, z - 6.0, 46); }

fn draw() {
    this.look();
    sky("sky", "low");
    haze("low", 24.0, 46.0);
    let z = this.z;
    solid_block(#{ x: 0, y: -4.5, z: z - 20, w: 110, h: 1, d: 110, color: "sea", look: "water" });
    // The road, in slabs that stay where they are
    let first = ((z + 9.0) / 4.0).floor().to_int();
    for k in 0..14 {
        let at = (first - k) * 4.0;
        if at < this.end - 9.0 { break; }
        solid_block(#{ x: 0, y: -0.5, z: at, w: 6.0, h: 1, d: 3.94, color: "road", look: "stone" });
        for side in [-1, 1] {
            solid_block(#{ x: side * 2.95, y: 0.14, z: at, w: 0.34, h: 0.34, d: 3.7, round: 0.08, color: "edge", look: "stone" });
            let n = abs((first - k) * 7 + side * 3) % 5;
            if n < 3 { let x = side * (6.2 + n * 1.3); solid_ball(#{ x: x, y: -3.4, z: at, w: 4.2, h: 4.4 + n, d: 3.6, turn: n * 50, color: "rock", look: "stone" }); solid_ball(#{ x: x, y: -1.3 + n * 0.5, z: at, w: 3.1, h: 1.5, d: 2.8, color: "leaves", look: "grass" }); if n == 1 { solid_can(#{ x: x, y: 0.4, z: at, w: 0.35, h: 1.6, color: "trunk", look: "wood" }); solid_ball(#{ x: x, y: 1.7, z: at, w: 1.9, h: 1.9, color: "leaves", look: "grass" }); } }
        }
    }
    let labels = [];
    for i in this.next..this.rows.len() {
        let r = this.rows[i];
        if r.z < z - 42.0 { break; }
        if r.z > z + 2.5 { continue; }
        switch r.kind {
            "drop" => if !r.done { solid_ball(#{ x: r.x, y: 0.42 + wave(3.0, r.z) * 0.08, z: r.z, w: 0.36, h: 0.42, color: "drop", look: "jelly" }); },
            "gates" => for g in 0..2 {
                let gate = r.gates[g];
                let color = switch gate.op { "+" => "good", "x" => "good2", _ => "poor" };
                let x = if g == 0 { -1.36 } else { 1.36 };
                solid_block(#{ x: x, y: 1.25, z: r.z, w: 2.5, h: 1.9, d: 0.08, color: fade(color, 0.55), look: "jelly" });
                for s in [-1, 1] { solid_can(#{ x: x + s * 1.27, y: 1.2, z: r.z, w: 0.17, h: 2.5, color: color }); }
                solid_block(#{ x: x, y: 2.35, z: r.z, w: 2.6, h: 0.24, d: 0.22, round: 0.08, color: color });
                labels.push([x, 1.3, r.z, label_of(gate), 1.0]);
            },
            "spikes" => for k in 0..6 { let sx = r.x - 0.75 + (k % 3) * 0.75; solid_can(#{ x: sx, y: 0.36, z: r.z - (k / 3) * 0.55, w: 0.5, h: 0.8, top: 0, color: "spike", look: "stone" }); },
            "ball" => {
                let x = ball_at(r, this.time);
                solid_ball(#{ x: x, y: 0.65, z: r.z, size: 1.2, roll: -x * 95.0, color: "ball", look: "stone" });
                for k in 0..8 { let a = (k * 45.0 - x * 95.0) * 0.0174533; solid_can(#{ x: x + sin(a) * 0.66, y: 0.65 + cos(a) * 0.66, z: r.z, w: 0.3, h: 0.36, top: 0, roll: k * 45.0 - x * 95.0, color: "spike" }); }
            }
            _ => if !r.done {
                let s = if r.big { 1.6 } else { 0.85 };
                let c = if r.big { "big" } else { "foe" };
                solid_goo(#{ name: "foe" + i, x: r.x, y: 0, z: r.z, w: s, h: s, color: c, turn: 0, mood: if r.big { "angry" } else { "worried" }, eyes: if r.big { "slits" } else { "one" }, wears: if r.big { ["horns"] } else { [] } });
                if !r.big { for k in [-1, 1] { solid_goo(#{ name: "foe" + i + k, x: r.x + k * 0.62, y: 0, z: r.z - 0.45, w: 0.6, h: 0.6, color: c, mood: "worried", eyes: "one" }); } }
                labels.push([r.x, s + 0.55, r.z, "" + r.n, 0.85]);
            }
        }
    }
    // The king, on his step
    if this.end > z - 44.0 {
        solid_can(#{ x: 0, y: 0.12, z: this.end, w: 4.4, h: 0.3, color: "edge", look: "stone" });
        for s in [-1, 1] { solid_can(#{ x: s * 2.4, y: 1.4, z: this.end - 1.4, w: 0.5, h: 3.0, color: "edge", look: "stone" }); solid_ball(#{ x: s * 2.4, y: 3.05, z: this.end - 1.4, size: 0.6, color: "star" }); }
        if this.phase != "won" {
            let push = if this.phase == "clash" { sin(this.time * 40.0) * 0.05 } else { 0.0 };
            solid_goo(#{ name: "king", x: push, y: 0.27, z: this.end, w: 2.3, h: 2.3, color: "king", mood: if this.phase == "lost" { "joy" } else { "angry" }, eyes: "slits", wears: ["crown", "cape"] });
            labels.push([0.0, 3.4, this.end, "" + this.king, 1.0]);
        }
    }
    let s = this.size();
    let mood = switch this.phase { "won" => "joy", "lost" => "dizzy", "clash" => "angry", _ => if this.hurt > 0.0 { "surprised" } else { "happy" } };
    let wears = [[], ["sprout"], ["horns"], ["horns", "scarf"], ["horns", "wings"], ["crown", "wings"]][this.form];
    if this.hurt <= 0.0 || (this.time * 12.0).to_int() % 3 != 0 {
        solid_goo(#{ name: "hero", x: if this.phase == "run" { this.x } else { this.x * this.wait }, y: 0, z: z, w: s, h: s * 0.92, color: "hero", turn: if this.phase == "won" { 0 } else { 180 - (this.aim - this.x) * 30.0 }, mood: mood, wears: wears });
        // Its shells go around it
        for k in 0..this.shell { let a = this.time * 2.4 + k * 6.2832 / this.shell; solid_can(#{ x: this.x + sin(a) * s * 0.75, y: s * 0.45, z: z + cos(a) * s * 0.75, w: 0.4, h: 0.1, tilt: 90, turn: a * 57.29578, color: "good", look: "glow" }); }
    }
    labels.push([this.x, s + 0.5, z, "" + this.power, 0.8]);
    labels.reverse();
    for l in labels {
        if l[2] > z + 1.0 { continue; }
        let at = on_screen(l[0], l[1], l[2]);
        if at == () || at.far < 2.0 || at.y < 0.17 { continue; }
        let size = l[4] * 0.95 / at.far;
        if size < 0.02 { continue; }
        let w = size * (l[3].len() * 0.62 + 0.55);
        rect(at.x - w / 2, at.y - size * 0.62, w, size * 1.24, size * 0.5, "shade");
        text(l[3], at.x, at.y + size * 0.04, size, "light");
    }
    this.over();
}

fn label_of(gate) { switch gate.op { "x" => "×" + gate.n, "/" => "÷" + gate.n, "-" => "-" + gate.n, _ => "+" + gate.n } }

fn over() {
    rect(0.03, 0.03, 0.26, 0.085, 0.042, "shade");
    text("Road " + this.road, 0.16, 0.073, 0.05, "light");
    // Its power beside the king's
    rect(0.32, 0.03, 0.65, 0.085, 0.042, "shade");
    let part = limit(this.power * 1.0 / this.king, 0.0, 1.0);
    rect(0.345, 0.053, 0.42, 0.04, 0.02, "ink");
    if part > 0.06 { rect(0.35, 0.058, 0.41 * part, 0.03, 0.015, if part >= 1.0 { "good" } else { "hero" }); }
    sign("crown", 0.785, 0.048, 0.052, 0.045, "star");
    text("" + this.king, 0.9, 0.073, 0.042, "light");
    // How far along the road it is
    let along = limit(this.z / this.end, 0.0, 1.0);
    rect(0.35, 0.128, 0.6, 0.014, 0.007, "shade");
    oval(0.34 + 0.6 * along, 0.122, 0.026, 0.026, "star");
    if this.time < 5.0 && this.phase == "run" && this.road == 1 { rect(0.16, 1.4, 0.68, 0.09, 0.045, "shade"); text("Slide left and right", 0.5, 1.446, 0.05, "light"); }
    if this.phase == "lost" && this.wait <= 0.0 {
        rect(0.09, 0.44, 0.82, 0.62, 0.06, "shade");
        rect(0.11, 0.46, 0.78, 0.58, 0.05, "panel");
        text("The king was stronger", 0.5, 0.54, 0.062, "bad");
        goo(#{ name: "cheer", x: 0.4, y: 0.595, size: 0.2, color: "hero", mood: "sad" });
        text(this.power + " against " + this.king, 0.5, 0.85, 0.046, "soft");
        rect(0.2, 0.9, 0.6, 0.12, 0.05, "button");
        text("Try again", 0.5, 0.962, 0.056, "light");
    } else if this.phase == "won" && this.wait <= 0.0 {
        rect(0.05, 0.4, 0.9, 0.94, 0.06, "shade");
        text("You beat the king!", 0.5, 0.47, 0.066, "light");
        text("Choose one to take along", 0.5, 0.545, 0.044, "light");
        for i in 0..this.choice.len() {
            let id = this.choice[i];
            let a = about(id);
            let y = 0.6 + i * 0.235;
            rect(0.09, y, 0.82, 0.215, 0.045, "panel");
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
