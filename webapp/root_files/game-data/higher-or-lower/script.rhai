// Higher or Lower: two things, one question. `pair` is the two being compared, and `picked` the answer given. The two are far
// apart at first and close together by the end, when a right answer is worth more. `stars` are the doubles left, and
// `bold` whether this answer is doubled.

fn start(puzzle) {
    let game = #{ round: 0, right: 0, points: 0, stars: 3, bold: false, won: 0, wait: 0.0, pair: [], set: #{}, picked: -1, asked: [], used: [] };
    game.ask();
    game
}

fn ask() {
    let sets = content(if demo() { "demo_sets" } else { "sets" });
    // Each round takes the next kind of question, so they don't repeat too soon.
    if this.round == 0 { this.asked = shuffled(sets); }
    this.set = this.asked[this.round % this.asked.len()];
    let kind = this.set.name;
    let list = content(if demo() { "demo_items" } else { "items" }).filter(|item| item.set == kind);
    list.sort(|a, b| if a.value < b.value { -1 } else { 1 });
    this.round += 1;
    // How far apart they are in order: half the list at first, and neighbors at the end
    let apart = max((list.len() * (9 - this.round)) / 16, 1);
    let pairs = [];
    // (A game saved before there were points has none of these yet)
    if this.used == () { this.used = []; this.stars = 3; this.points = this.right; }
    for i in 0..list.len() - apart { if !this.used.contains(list[i].name) && !this.used.contains(list[i + apart].name) { pairs.push([list[i], list[i + apart]]); } }
    if pairs.is_empty() { for i in 0..list.len() - apart { pairs.push([list[i], list[i + apart]]); } }
    this.pair = shuffled(pick(pairs));
    for one in this.pair { this.used.push(one.name); }
    this.picked = -1;
    this.bold = false;
    this.won = 0;
    this.wait = 0.0;
}

fn right() { if this.pair[0].value > this.pair[1].value { 0 } else { 1 } }

// What a right answer is worth
fn worth() { (if this.round < 5 { 1 } else if this.round < 8 { 2 } else { 3 }) * if this.bold == true { 2 } else { 1 } }

// On a phone held sideways: the two to choose from, and beside them the question over the button
fn sideways() { [[0.03, 0.19, 0.94, 0.725], [0.04, 0.015, 0.93, 0.172], [0.18, 0.94, 0.64, 0.17]] }
fn spots() {
    if this.picked >= 0 { return []; }
    let list = [];
    for i in 0..2 { list.push(#{ id: "" + i, x: 0.05, y: 0.22 + i * 0.36, w: 0.9, h: 0.32, label: this.pair[i].name }); }
    if this.stars > 0 { list.push(#{ id: "double", x: 0.2, y: 0.96, w: 0.6, h: 0.13, label: "Double this one" + (if this.bold { ", on" } else { ", off" }) + ". " + this.stars + " left" }); }
    list
}

fn on_spot(id) {
    if id == "double" { this.bold = !this.bold; sound("pick"); return "keep"; }
    this.picked = parse_int(id);
    if this.bold == true { this.stars -= 1; }
    if this.picked == this.right() {
        this.right += 1;
        this.won = this.worth();
        this.points = (this.points ?? this.right - 1) + this.won;
        burst(0.5, 0.38 + this.picked * 0.36, "good", 16 + this.won * 8);
        rise("+" + this.won, 0.85, 0.3 + this.picked * 0.36, 0.08 + this.won * 0.008, "ink");
        sound("right");
        this.wait = 2.6;
    } else { shake(0.4); sound("wrong"); }
    true
}

fn on_key(key) { if key == "d" && this.picked < 0 && this.stars > 0 { this.on_spot("double") } else { false } }

// The next question comes by itself after a right answer, and waits for you after a wrong one
fn on_frame(seconds) {
    if demo() { return this.demo_play(seconds); }
    if this.picked < 0 || (this.wait ?? 0.0) <= 0.0 || this.round >= setting("rounds") { return false; }
    this.wait -= seconds;
    if this.wait <= 0.0 { this.ask(); }
    true
}

// The demo: it weighs the two up, doubles the close calls at the end, and taps the right one
fn demo_play(seconds) {
    if !(this.demoing ?? false) { this.demo_new(); return true; }
    this.demo_wait -= seconds;
    if this.demo_wait > 0.0 { return true; }
    if this.picked < 0 {
        let double = !this.bold && this.stars > 0 && this.round > setting("rounds") - 3;
        if this.demo_aim == "" { this.demo_aim = if double { "double" } else { "" + this.right() }; this.demo_wait = 0.9; }
        else if this.demo_aim == "double" { this.demo_aim = ""; this.on_spot("double"); this.demo_wait = 0.5; }
        else { this.demo_aim = ""; this.on_spot("" + this.right()); this.demo_wait = 2.5; }
    } else if this.round < setting("rounds") {
        this.ask(); this.demo_wait = 0.9 + random() * 0.5;
    } else if this.demo_aim == "" {
        this.demo_aim = "end"; this.demo_wait = 4.0;
        fireworks(["star", "planet", "planet2", "hill"], 0.2); sound("right");
    } else { this.demo_new(); }
    true
}

// A new game for the demo, from the start, wherever the last one had got to
fn demo_new() {
    let fresh = start(());
    for k in fresh.keys() { this[k] = fresh[k]; }
    this.demoing = true; this.demo_aim = ""; this.demo_wait = 1.0;
}

// What the demo is about to tap, ringed, and its end card
fn demo_marks() {
    if !demo() || (this.demo_aim ?? "") == "" { return; }
    if this.demo_aim == "end" { draw_card(#{ title: "All done!", good: true, goo: "host", says: "" + this.right + " of " + this.round + " right, for " + counted(this.score(), "point") + "." }, []); return; }
    if this.demo_aim == "double" { frame(0.185, 0.945, 0.63, 0.16, 0.06, 0.012, "ink"); return; }
    frame(0.04, 0.21 + parse_int(this.demo_aim) * 0.36, 0.92, 0.34, 0.05, 0.012, "tool");
}

fn shows(id) { this.picked >= 0 && this.round < setting("rounds") }

fn on_button(id) { this.ask(); true }

fn score() { this.points ?? this.right }

fn finished() {
    if demo() { return false; }
    if this.picked < 0 || this.round < setting("rounds") { return false; }
    #{ won: true, text: "You got " + this.right + " of " + this.round + ", for " + this.score() + if this.score() == 1 { " point." } else { " points." } }
}

fn status() { "Question " + this.round + " of " + setting("rounds") + (if this.picked < 0 { ", worth " + this.worth() } else if this.picked == this.right() { ". Right!" } else { ". Not this time" }) }

// What a card is about: a mountain, a planet, a tower, an atom, or a globe, in a box of its own
fn about(set, x, y, s, i) {
    switch set {
        "mountains" => {
            sign("arrow", x + s * 0.36, y + s * 0.22, s * 0.6, s * 0.6, "hill2", -90);
            sign("arrow", x, y + s * 0.06, s * 0.78, s * 0.78, "hill", -90);
            plain_sign("arrow", x + s * 0.28, y + s * 0.08, s * 0.22, s * 0.22, "#ffffff", -90);
            sign("cloud", x + s * (0.5 + 0.06 * wave(0.6, i)), y + s * 0.02, s * 0.4, s * 0.26, "#ffffffd0");
        }
        "planets" => {
            let bob = wave(0.9, i * 1.5) * s * 0.03;
            oval(x + s * 0.17, y + s * 0.17 + bob, s * 0.66, s * 0.66, if i == 0 { "planet" } else { "planet2" });
            ring(x - s * 0.02, y + s * 0.38 + bob, s * 1.04, s * 0.26, s * 0.045, "band");
            sign("star", x + s * 0.82, y + s * 0.04, s * 0.18, s * 0.18, "star", wave(1.2, i) * 14.0);
        }
        "buildings" => {
            rect(x + s * 0.06, y + s * 0.4, s * 0.34, s * 0.54, s * 0.03, "tower2");
            rect(x + s * 0.34, y + s * 0.12, s * 0.38, s * 0.82, s * 0.03, "tower");
            rect(x + s * 0.68, y + s * 0.52, s * 0.28, s * 0.42, s * 0.03, "tower2");
            for r in 0..5 { for c in 0..2 { plain_rect(x + s * (0.41 + c * 0.14), y + s * (0.2 + r * 0.14), s * 0.09, s * 0.08, if wave(0.5, r * 2.3 + c * 1.7 + i) > -0.4 { "window" } else { "dark" }); } }
        }
        "elements" => {
            ring(x + s * 0.02, y + s * 0.3, s * 0.96, s * 0.4, s * 0.03, "orbit");
            ring(x + s * 0.3, y + s * 0.02, s * 0.4, s * 0.96, s * 0.03, "orbit");
            oval(x + s * 0.34, y + s * 0.34, s * 0.32, s * 0.32, "core");
            let a = wave(0.5, i) * 3.1;
            oval(x + s * (0.44 + 0.48 * cos(a)), y + s * (0.44 + 0.2 * sin(a)), s * 0.12, s * 0.12, "planet");
            oval(x + s * (0.44 + 0.2 * sin(a)), y + s * (0.44 + 0.48 * cos(a)), s * 0.12, s * 0.12, "planet");
        }
        _ => {
            oval(x + s * 0.08, y + s * 0.08, s * 0.84, s * 0.84, "planet");
            plain_sign("cloud", x + s * 0.2, y + s * 0.2, s * 0.4, s * 0.26, "land", 12);
            plain_sign("leaf", x + s * 0.5, y + s * 0.44, s * 0.26, s * 0.38, "land", 24);
            plain_oval(x + s * 0.24, y + s * 0.62, s * 0.16, s * 0.1, "land");
        }
    }
}

fn draw() {
    let said = this.picked >= 0;
    goo(#{ name: "host", x: 0.79, y: 0.02, size: 0.17, color: "host", mood: if !said { "" } else if this.picked == this.right() { "joy" } else { "sad" } });
    rect(0.05, 0.02, 0.69, 0.165, 0.045, "paper");
    sign("arrow", 0.71, 0.075, 0.06, 0.06, "paper");
    text_box(this.set.question, 0.085, 0.032, 0.61, 0.135, 0.056, "ink");
    // (The bars show how the two compare)
    let most = max(max(this.pair[0].value, this.pair[1].value), 1) * 1.0;
    for i in 0..2 {
        let y = 0.22 + i * 0.36;
        let done = this.picked >= 0;
        rect(0.05, y, 0.9, 0.32, 0.04, if !done { "card" } else if i == this.right() { "good" } else if i == this.picked { "missed" } else { "card" });
        if done && i == this.right() { sign("crown", 0.04, y - 0.03, 0.12, 0.1, "#f7b916", -14); }
        let long = glide("bar" + this.round + "-" + i, if done { max(this.pair[i].value / most, 0.02) } else { 0.0 });
        if done && long > 0.01 { plain_rect(0.09, y + 0.285, 0.82, 0.016, 0.008, "band"); plain_rect(0.09, y + 0.285, 0.82 * long, 0.016, 0.008, "tool"); }
        about(this.set.name, 0.085, y + 0.075, 0.17, i);
        text_box(this.pair[i].name, 0.29, y + 0.03, 0.62, if done { 0.15 } else { 0.26 }, 0.085, "ink");
        if done { text("" + this.pair[i].value + " " + this.set.unit, 0.6, y + 0.225, 0.066 * grow("v" + i + this.pair[i].name), "ink"); }
    }
    if said { this.demo_marks(); return; }
    oval(0.45, 0.5, 0.1, 0.1, "host");
    text("or", 0.5, 0.551, 0.052, "ink");
    // What it's worth, and a star to double it with
    if this.stars > 0 {
        rect(0.2, 0.96, 0.6, 0.13, 0.05, if this.bold { "star" } else { "tool" });
        for i in 0..this.stars { sign("star", 0.225 + i * 0.052, 1.0, 0.05, 0.05, if this.bold { if i == this.stars - 1 { "#ffffff" } else { "tool" } } else { "star" }); }
        text(if this.bold { "Doubled: " + this.worth() } else { "Double it?" }, 0.59, 1.026, 0.052, if this.bold { "ink" } else { "tooltext" });
    }
    rect(0.03, 0.198, 0.2, 0.062, 0.03, "key");
    text("Worth " + this.worth(), 0.13, 0.23, 0.036, "keytext");
    this.demo_marks();
}
