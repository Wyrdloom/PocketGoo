// Close Enough: a number to guess, on a line you slide along, and three goos who guess too.
// The first screen, the rounds, today's seven, and what's known are shared with True or Goo (`topic_...`). A question in
// `content` is [what's asked, the answer, the line's low and high end, its step, the unit, why]. A step of 0 is a line where
// every so far is ten times more, for numbers nobody could place otherwise.
// A place on the line is 0 to 1. `place` is yours, `others` the three rivals', `got` what each won this time, you first, and
// `sums` what each has. `t` is the time since you guessed: the others come one by one, and then the light runs to the answer.

fn theme() { #{ button: "#d9537a", panel: "#fff9f2", good: "#23925a", shade: "#10294ce0", off: "#6f86a8" } }
fn start(puzzle) {
    let game = #{ v: 1, tops: new_topics(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, time: 0.0, q: #{}, phase: "ask", t: 0.0, place: 0.5, others: [], got: [], sums: [0, 0, 0, 0], marks: [], sliding: false, held: 0.0, long: 0.0, quip: "" };
    game.tell("start");
    game
}
fn topic_round() { 7 }
fn topic_ask(question) {
    let q = question_of(question);
    if this.tops.at == 0 { this.sums = [0, 0, 0, 0]; this.marks = []; }
    this.q = #{ at: question, says: q[0], answer: q[1], low: q[2], high: q[3], step: q[4], unit: q[5], why: q[6] };
    this.phase = "ask"; this.t = 0.0; this.sliding = false; this.got = []; this.quip = "";
    this.place = this.snap(0.5);
    // (Today's guesses are the same for everybody, too)
    let at = this.place_of(this.q.answer); let day = if this.tops.topic == -2 { this.tops.day * 97 + this.tops.at * 13 } else { random(1000000) };
    let off = [(luck(day) + luck(day + 1) - 1.0) * 0.3, (luck(day + 2) * 2.0 - 1.0) * 0.42, -0.03 - luck(day + 3) * 0.25];
    this.others = [];
    for i in 0..3 {
        // (One that would go past an end goes the other way, so the ends give nothing away)
        let p = at + off[i];
        if p < 0.0 || p > 1.0 { p = at - off[i] * if i == 2 { 0.0 } else { 1.0 }; }
        this.others.push(this.snap(limit(p, 0.0, 1.0)));
    }
    sound("tap");
}
fn my_rank() { let rank = 1; for i in 1..4 { if this.sums[i] > this.sums[0] { rank += 1; } } rank }
fn stars_now() { max(4 - this.my_rank(), 1) }
fn topic_done() {
    sound("won"); fireworks(["star", "hero"], 0.3);
    if this.topics_have() == topics_count() { this.tell("all"); }
    this.stars_now()
}

/* ---- The line ---- */

fn value_at(place) {
    let q = this.q;
    if q.step == 0 {
        let v = (q.low * 1.0) * ((q.high * 1.0 / q.low) ** (place * 1.0));
        // (Two figures are enough)
        let m = 1; while v / m >= 100.0 { m *= 10; }
        return round(v / m).to_int() * m;
    }
    tidy(q.low + round((q.high - q.low) * place / (q.step * 1.0)) * q.step)
}
// Without the crumbs that counting in tenths leaves, and whole when it's whole
fn tidy(v) { let n = round(v * 100.0) / 100.0; if n == floor(n) { n.to_int() } else { n } }
fn place_of(value) {
    let q = this.q;
    if q.step != 0 { return limit((value - q.low) * 1.0 / (q.high - q.low), 0.0, 1.0); }
    // (Halving finds it without a logarithm)
    let a = 0.0; let b = 1.0;
    for i in 0..30 { let m = (a + b) / 2.0; if (q.low * 1.0) * ((q.high * 1.0 / q.low) ** m) < value * 1.0 { a = m; } else { b = m; } }
    (a + b) / 2.0
}
fn snap(place) { this.place_of(this.value_at(limit(place, 0.0, 1.0))) }
fn steps() { if this.q.step == 0 { 200.0 } else { (this.q.high - this.q.low) * 1.0 / this.q.step } }
fn nudge(steps) {
    let was = this.place; let n = this.steps();
    this.place = limit(this.place + steps / n, 0.0, 1.0);
    // (On a line of tens, a step may round back to where it was)
    if this.q.step != 0 { this.place = this.snap(this.place); }
    if this.place != was { sound("step"); }
}
fn big_step() { max(round(this.steps() / 60.0), 1.0) }

// How a number is written: with commas, but never in a year
fn written(v, unit) {
    let words = "" + v;
    if unit == "year" { return words; }
    let whole = words; let rest = "";
    let dot = words.index_of("."); if dot >= 0 { whole = words.sub_string(0, dot); rest = words.sub_string(dot); }
    let out = ""; let n = whole.len();
    for i in 0..n { let c = whole.sub_string(i, 1); if i > 0 && (n - i) % 3 == 0 && n > 3 && out != "-" { out += ","; } out += c; }
    out + rest
}
fn with_unit(v, unit) { written(v, unit) + if unit == "" || unit == "year" { "" } else if unit == "percent" { "%" } else if unit.starts_with("°") { unit } else { " " + if v == 1 && unit.ends_with("s") && unit != "°C" { unit.sub_string(0, unit.len() - 1) } else { unit } } }

/* ---- Guessing ---- */

fn points_for(place, value) {
    if value == this.q.answer { return 100; }
    let far = abs(place - this.place_of(this.q.answer));
    limit(round(99.0 - far * 240.0).to_int(), 0, 99)
}
fn lock_in() {
    this.phase = "show"; this.t = 0.0; this.sliding = false;
    this.got = [this.points_for(this.place, this.value_at(this.place))];
    for p in this.others { this.got.push(this.points_for(p, this.value_at(p))); }
    for i in 0..4 { this.sums[i] += this.got[i]; }
    this.marks.push(this.got[0]);
    this.topic_learn(this.q.at, this.got[0] >= 80);
    // Whoever came nearest among the others has something to say, or whoever was farthest off
    let best = 1; let worst = 1;
    for i in 2..4 { if this.got[i] > this.got[best] { best = i; } if this.got[i] < this.got[worst] { worst = i; } }
    let glad = this.got[best] >= this.got[0];
    let who = content("rivals")[(if glad { best } else { worst }) - 1];
    this.quip = who.who + ": " + pick(if glad { who.wins } else { who.far });
    sound("lock");
}
// The times when each comes, and when the light has landed
fn comes_at(i) { 0.35 + i * 0.4 }
fn runs_at() { 1.75 }
fn lands_at() { 3.0 }

fn on_frame(seconds) {
    this.time += seconds;
    if this.talk_frame(seconds) { return true; }
    if this.tops.screen != "play" { return true; }
    if this.phase == "ask" {
        let way = this.held_way(seconds, 0.05);
        this.long = if held("ArrowLeft") || held("ArrowRight") { this.long + seconds } else { 0.0 };
        if way == 1 || way == 3 { if this.long > 0.35 { this.nudge((if way == 1 { 1.0 } else { -1.0 }) * if this.long > 0.9 { this.big_step() } else { max(round(this.big_step() / 3.0), 1.0) }); } }
        return true;
    }
    if this.phase == "show" {
        let was = this.t; this.t += seconds;
        for i in 0..3 { if was < comes_at(i) && this.t >= comes_at(i) { sound("pop"); } }
        if was < runs_at() && this.t >= runs_at() { sound("run"); }
        if this.t >= lands_at() { this.land(); return "keep"; }
        return true;
    }
    this.t += seconds;
    true
}
fn land() {
    this.phase = "told"; this.t = lands_at();
    let x = 0.0835 + this.place_of(this.q.answer) * 0.833;
    burst(x, 0.75, "star", 24);
    sound(if this.got[0] >= 50 { "land" } else { "far" });
    if this.got[0] == 100 { fireworks(["star", "hero"], 0.6); }
}

/* ---- Pressing ---- */

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.topics_home() { return this.topic_spots(); }
    if this.tops.screen == "end" { return this.topic_end_spots(); }
    let all = [#{ id: "home", x: 0.03, y: 0.03, w: 0.11, h: 0.11, label: "The topics" }];
    if this.phase == "ask" {
        all.push(#{ id: "guess", x: 0.215, y: 1.315, w: 0.57, h: 0.145, label: "Guess " + with_unit(this.value_at(this.place), this.q.unit) });
        all.push(#{ id: "less", x: 0.04, y: 1.315, w: 0.155, h: 0.145, label: "One step less" });
        all.push(#{ id: "more1", x: 0.805, y: 1.315, w: 0.155, h: 0.145, label: "One step more" });
    } else { all.push(#{ id: "next", x: 0.215, y: 1.315, w: 0.57, h: 0.145, label: if this.phase == "show" { "Show the answer" } else if this.tops.at > 5 { "See who won" } else { "Next" } }); }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.tops.screen == "play" {
        switch id {
            "guess" => { this.lock_in(); return "keep"; }
            "less" => { this.nudge(-1.0); return true; }
            "more1" => { this.nudge(1.0); return true; }
            "next" => { if this.phase == "show" { this.land(); } else { this.topic_on(); } return "keep"; }
            _ => {}
        }
    }
    if this.topic_spot(id) { "keep" } else { false }
}
fn slide(x) { let was = this.place; this.place = this.snap(limit((x - 0.0835) / 0.833, 0.0, 1.0)); if this.place != was { sound("step"); } }
fn on_press(x, y) {
    if this.talking() || this.tops.screen != "play" || this.phase != "ask" || y < 0.45 || y > 1.29 { return false; }
    this.sliding = true; this.slide(x);
    true
}
fn on_move(x, y) { if !this.sliding { return false; } this.slide(x); true }
fn on_release(x, y) { if !this.sliding { return false; } this.sliding = false; "keep" }
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() || this.topics_home() { return false; }
    if key == "Escape" { return this.on_spot("home"); }
    if this.tops.screen != "play" { return false; }
    if key == "Enter" || key == " " { return this.on_spot(if this.phase == "ask" { "guess" } else { "next" }); }
    if this.phase != "ask" { return false; }
    switch key { "ArrowLeft" => this.nudge(-1.0), "ArrowRight" => this.nudge(1.0), "ArrowDown" => this.nudge(0.0 - this.big_step()), "ArrowUp" => this.nudge(this.big_step()), _ => { return false; } }
    true
}
fn status() {
    if this.tops.screen != "play" || this.talking() { return ""; }
    if this.phase == "ask" { return if demo() { "Question: " } else { "" } + this.q.says + if demo() { " The guess: " } else { " Your guess: " } + with_unit(this.value_at(this.place), this.q.unit); }
    if this.phase == "show" { return ""; }
    "It's " + with_unit(this.q.answer, this.q.unit) + ". " + this.q.why + if demo() { " That's " } else { " You get " } + counted(this.got[0], "point") + "."
}
fn finished() { false }
fn place_words() { ["first", "second", "third", "last"][this.my_rank() - 1] }
fn share() {
    if this.tops.screen != "end" || this.tops.topic != -2 { return ""; }
    let row = ""; for m in this.marks { row += if m == 100 { "🎯" } else if m >= 80 { "🟢" } else if m >= 40 { "🟡" } else { "⚪" }; }
    "Today's Close Enough: " + this.sums[0] + " of 700, " + this.place_words() + " of four\n" + row
}

/* ---- A demo ---- */
// It reads a question, slides to its guess, which is right or nearly, and sees how close everybody came
fn watch_key() { this.topic_key() }
fn next_press() {
    if this.talking() { return (); }
    let next = this.topic_demo(); if next != () { return next; }
    if this.phase == "show" { return (); }
    let now = "" + this.tops.at + this.phase;
    if this.seen != now {
        this.seen = now;
        return ["wait", if this.phase == "ask" { 0.8 + this.q.says.len() * 0.035 } else { 1.0 + this.q.why.len() * 0.035 }];
    }
    if this.phase == "told" { return ["spot", "next"]; }
    if this.slid == this.tops.at { return ["spot", "guess"]; }
    this.slid = this.tops.at;
    let to = limit(this.place_of(this.q.answer) + [0.0, 0.025, 0.0, -0.02, 0.012, 0.0, -0.015][this.tops.at], 0.0, 1.0);
    ["pull", 0.0835 + this.place * 0.833, 0.9, 0.0835 + to * 0.833, 0.9]
}

/* ---- Drawing ---- */

fn side(i) { if i == 0 { #{ who: if demo() { "Blue" } else { "You" }, color: "hero", wears: [], eyes: "round" } } else { content("rivals")[i - 1] } }
fn lane(i) { [1.35, 0.35, -0.65, -1.65][i] }
fn along(place) { (place - 0.5) * 4.998 }

fn draw() {
    let home = this.topics_home(); let over = this.tops.screen == "end";
    this.draw_scene(over);
    if home {
        rect(-1.6, -0.5, 4.2, 2.6, 0.0, "#10294c66");
        this.draw_topics_title("Close Enough", "#ff9f43", "beanie");
        this.draw_topics("Today's seven", "Done for today", "hero");
        this.draw_talk(); return;
    }
    if over {
        let rank = this.my_rank();
        this.draw_day_card(#{ title: [if demo() { "First place!" } else { "You came first!" }, "Second place!", "Third place", "Close, but last"][rank - 1], good: true, stars: this.stars_now(), goo: "hero", mood: if rank < 3 { "joy" } else { "happy" }, says: counted(this.sums[0], "point") + " of 700" }, this.topic_end_buttons(), this.tops.topic == -2);
        this.draw_talk(); return;
    }
    draw_topics_button();
    rect(0.16, 0.045, 0.81, 0.08, 0.04, paint("shade"));
    for i in 0..7 {
        let x = 0.215 + i * 0.117;
        if i < this.marks.len() && (i < this.tops.at || this.phase == "told") { text("" + this.marks[i], x, 0.087, 0.045 * grow("m" + i + "-" + this.marks[i]), if this.marks[i] >= 80 { "star" } else { "light" }); }
        else { let g = if i == this.tops.at { 0.036 } else { 0.026 }; plain_oval(x - g / 2.0, 0.085 - g / 2.0, g, g, if i == this.tops.at { "star" } else { fade("light", 0.3) }); }
    }
    this.draw_question();
    this.draw_line_words();
    this.draw_scores();
    for s in this.spots() {
        switch s.id {
            "guess" => draw_button(s, "Guess"),
            "next" => draw_button(s, if this.phase == "show" { "Show it" } else if this.tops.at > 5 { "Who won?" } else { "Next" }),
            "less" | "more1" => { rect(s.x, s.y, s.w, s.h, 0.05, "#3f78c0"); rect(s.x + 0.045, s.y + 0.064, 0.065, 0.017, 0.008, "light"); if s.id == "more1" { rect(s.x + 0.069, s.y + 0.04, 0.017, 0.065, 0.008, "light"); } }
            _ => {}
        }
    }
}

fn draw_question() {
    let told = this.phase == "told";
    rect(0.03, 0.155, 0.94, 0.3, 0.055, if told { "good" } else { paint("shade") });
    rect(0.044, 0.169, 0.912, 0.272, 0.045, "paper");
    if !told { text_box(this.q.says, 0.075, 0.18, 0.85, 0.25, 0.072, "ink"); return; }
    let answer = with_unit(this.q.answer, this.q.unit);
    text_box(this.q.says, 0.075, 0.18, 0.85, 0.05, 0.034, fade("ink", 0.65));
    text(answer, 0.5, 0.282, fits(answer, 0.85, 0.1) * (0.6 + 0.4 * grow("answer" + this.tops.at)), "good");
    text_box(this.q.why, 0.075, 0.335, 0.85, 0.1, 0.046, "ink");
}

// Four lanes over still water, one for each goo, and the light that shows the answer
fn draw_scene(over) {
    sky("#3f8fe0", "#ffd9b8"); sunlight(-0.4, 0.85, 0.5, 0.95);
    camera_flat(0, 6.6, 8.4, 0, 0.4, 0.0, 6);
    if model("pond") {
        solid_block(#{ y: -1.0, z: -4, w: 30, h: 0.3, d: 60, color: "#2f86c8", look: "water" });
        for i in 0..9 { let x = (luck(i) - 0.5) * 8.0; let z = -3.4 - luck(i + 9) * 5.0; solid_can(#{ x: x, y: -0.82, z: z, w: 0.7 + luck(i + 3) * 0.4, h: 0.05, color: "#58c46a" }); if i % 2 == 0 { solid_ball(#{ x: x + 0.1, y: -0.7, z: z, w: 0.26, h: 0.2, d: 0.26, color: "#ff9fc0" }); } }
        for i in 0..7 { let x = (luck(i + 30) - 0.5) * 7.0; let z = 2.7 + luck(i + 40) * 3.2; solid_can(#{ x: x, y: -0.82, z: z, w: 0.6 + luck(i + 3) * 0.4, h: 0.05, color: "#58c46a" }); }
        end_model();
    }
    solid_model("pond", #{});
    if over { this.draw_podium(); return; }
    if model("lanes") {
        for i in 0..4 {
            let z = lane(i);
            solid_block(#{ y: -0.12, z: z, w: 5.7, h: 0.24, d: 0.84, round: 0.12, color: ["#7fc4ff", "#ffc48c", "#9be8bd", "#d6bdfa"][i] });
            for k in 0..11 { solid_block(#{ x: along(k / 10.0), y: 0.01, z: z + 0.3, w: 0.035, h: 0.03, d: if k % 5 == 0 { 0.24 } else { 0.13 }, color: "#51658f" }); }
            for x in [-2.6, 2.6] { solid_can(#{ x: x, y: -0.6, z: z, w: 0.2, h: 1.0, color: "#ffffff" }); }
        }
        end_model();
    }
    solid_model("lanes", #{});
    if this.topics_home() { return; }
    let shown = this.phase != "ask"; let told = this.phase == "told";
    let best = 0; for g in this.got { best = max(best, g); }
    // You first, then each of the others once it has come down
    for i in 0..4 {
        let look = this.side(i);
        let there = i == 0 || told || (shown && this.t > comes_at(i - 1));
        let place = if i == 0 { this.place } else { this.others[i - 1] };
        let x = along(place); let y = 0.0;
        if !there { continue; }
        if i > 0 && !told { let k = limit((this.t - comes_at(i - 1)) / 0.3, 0.0, 1.0); y = (1.0 - k) * (1.0 - k) * 1.6; }
        let glad = told && this.got[i] == best;
        if glad { y = abs(sin(this.t * 7.0)) * 0.22; }
        solid_goo(#{ name: "g" + i, x: x, y: y, z: lane(i) - 0.05, w: 0.86, h: 0.84, color: look.color, wears: look.wears, eyes: look.eyes, turn: 0, mood: if glad { "joy" } else if told && this.got[i] < 30 { "dizzy" } else if told && this.got[i] < 60 { "worried" } else if shown && !told { "surprised" } else { "happy" } });
    }
    if told || (shown && this.t > runs_at()) {
        let k = limit((this.t - runs_at()) / (lands_at() - runs_at()), 0.0, 1.0); k = 1.0 - (1.0 - k) * (1.0 - k) * (1.0 - k);
        let x = along(this.place_of(this.q.answer) * if told { 1.0 } else { k });
        solid_block(#{ x: x, y: 0.03, z: -0.15, w: 0.09, h: 0.06, d: 4.1, round: 0.03, color: "#ffe14d", look: "glow" });
        solid_can(#{ x: x, y: 0.35, z: -2.2, w: 0.09, h: 0.76, color: "#fff3df" });
        solid_block(#{ x: x + 0.27, y: 0.58, z: -2.2, w: 0.5, h: 0.34, d: 0.05, round: 0.04, color: "#ff5a7a", turn: 14 * wave(2.0, 0.0) });
    }
}

// Where everybody ended up
fn draw_podium() {
    let y = if this.tops.topic == -2 { 4.2 } else { 2.9 }; let taken = [];
    for i in 0..4 {
        let rank = 0; for k in 0..4 { if this.sums[k] > this.sums[i] || (this.sums[k] == this.sums[i] && k < i) { rank += 1; } }
        let look = this.side(i); let x = [-0.52, -1.56, 0.52, 1.56][rank]; let high = [0.75, 0.5, 0.3, 0.12][rank] * if this.tops.topic == -2 { 0.45 } else { 1.0 }; let big = if this.tops.topic == -2 { 0.72 } else { 0.95 };
        x *= if this.tops.topic == -2 { 0.86 } else { 1.0 };
        solid_block(#{ x: x, y: y + high / 2.0 - 1.0, z: 0, w: 1.0, h: high + 2.0, d: 0.9, round: 0.08, color: ["#ffd34d", "#d5deee", "#e79a5c", "#8fb4dc"][rank] });
        solid_goo(#{ name: "end" + i, x: x, y: y + high + if rank == 0 { max(wave(5.0, 0.0), 0.0) * 0.18 } else { 0.0 }, z: 0, w: big, h: big, color: look.color, eyes: look.eyes, wears: if rank == 0 { ["crown"] } else { look.wears }, mood: if rank == 0 { "joy" } else { "happy" } });
    }
}

// The number over your goo, and the ends of the line
fn draw_line_words() {
    let ends = [this.q.low, this.q.high];
    for i in 0..2 { let words = with_unit(ends[i], this.q.unit); let size = 0.036; let w = words.len() * size * 0.56 + 0.05; let x = if i == 0 { 0.03 } else { 0.97 - w }; rect(x, 1.046, w, 0.06, 0.03, paint("shade")); text(words, x + w / 2.0, 1.078, size, "light"); }
    if this.phase == "ask" {
        let words = with_unit(this.value_at(this.place), this.q.unit);
        let size = min(0.085, 1.0 / max(words.len(), 1)); let w = max(words.len() * size * 0.58 + 0.07, 0.17); let x = 0.0835 + this.place * 0.833;
        let left = limit(x - w / 2.0, 0.03, 0.97 - w);
        let at = on_screen(along(this.place), 0.9, lane(0));
        plain_rect(x - 0.02, at.y - 0.055, 0.04, 0.04, 0.005, "paper", 45);
        rect(left, at.y - 0.16, w, 0.125, 0.05, "paper");
        text(words, left + w / 2.0, at.y - 0.095, size, "ink");
        if this.tops.at == 0 && this.marks.len() == 0 && this.place == this.snap(0.5) && !demo() { hint("Slide to your best guess", 0.52); }
    } else if this.phase == "told" && this.quip != "" {
        let size = 0.04; let w = this.quip.len() * size * 0.54 + 0.07;
        rect(0.5 - w / 2.0, 0.478, w, 0.066, 0.033, "paper"); text(this.quip, 0.5, 0.513, size, "ink");
    }
}

// Everybody's guess, what it won, and what they have so far
fn draw_scores() {
    let told = this.phase == "told"; let shown = this.phase != "ask";
    for i in 0..4 {
        let look = this.side(i); let x = 0.03 + i * 0.2375; let w = 0.2275;
        rect(x, 1.13, w, 0.16, 0.035, paint("shade"));
        if i == 0 { frame(x, 1.13, w, 0.16, 0.035, 0.006, "star"); }
        goo(#{ name: "s" + i, x: x + 0.008, y: 1.138, size: 0.078, color: look.color, eyes: look.eyes, mood: "happy" });
        let sum = this.sums[i] - if shown && !told { this.got[i] } else { 0 };
        text("" + sum, x + 0.153, 1.178, 0.056 + 0.01 * changed("sum" + i, sum), "light");
        let there = shown && (i == 0 || told || this.t > comes_at(i - 1));
        if there {
            let place = if i == 0 { this.place } else { this.others[i - 1] };
            let words = written(this.value_at(place), this.q.unit);
            if told { text("+" + this.got[i], x + 0.175, 1.255, 0.042 * grow("got" + i + "-" + this.tops.at), "star"); text(words, x + 0.066, 1.255, fits(words, 0.105, 0.036), "light"); }
            else { text(words, x + w / 2.0, 1.255, fits(words, 0.19, 0.04), "light"); }
        } else { text(look.who, x + w / 2.0, 1.255, 0.034, fade("light", 0.75)); }
    }
}
