// Five a Day: five questions, four answers each. The first answer in the content is the right one.
// Once in a game two wrong ones can go away (`gone`), and once a question can count double (`double` is which, from 0).

fn start(puzzle) {
    let list = shuffled(content(if demo() { "demo" } else { "questions" }));
    list.truncate(setting("rounds"));
    let asked = [];
    for item in list { asked.push(#{ question: item.name, right: item.answers[0], answers: shuffled(item.answers) }); }
    #{ asked: asked, round: 0, picked: "", right: 0, points: 0, gone: [], halved: false, double: -1 }
}

fn now() { this.asked[this.round] }

// On a phone held sideways: the answers, and beside them the question over the buttons
fn sideways() { [[0.04, 0.31, 0.92, 0.665], [0.04, 0.03, 0.93, 0.26], [0.04, 0.985, 0.92, 0.3]] }
fn spots() {
    let list = [];
    if this.picked != "" { return list; }
    let answers = this.now().answers;
    for i in 0..answers.len() { if (this.gone ?? []).contains(answers[i]) { continue; } list.push(#{ id: answers[i], x: 0.05, y: 0.32 + i * 0.165, w: 0.9, h: 0.145, label: answers[i] }); }
    list
}

fn on_spot(id) {
    this.picked = id;
    let twice = this.double == this.round;
    if id == this.now().right { this.right += 1; this.points = (this.points ?? this.right - 1) + if twice { 2 } else { 1 }; if twice { rise("Double!", 0.5, 0.36, 0.1, "tool"); } burst(0.5, 0.39 + this.now().answers.index_of(id) * 0.165, "good", 24); sound("right"); } else { shake(0.4); sound("wrong"); }
    true
}

fn on_key(key) {
    if this.picked != "" || !["1", "2", "3", "4"].contains(key) { return false; }
    let answer = this.now().answers[parse_int(key) - 1];
    if (this.gone ?? []).contains(answer) { return false; }
    this.on_spot(answer)
}

fn shows(id) {
    if id == "half" { return !demo() && this.picked == "" && this.halved != true; }
    if id == "double" { return !demo() && this.picked == "" && ((this.double ?? -1) < 0 || this.double == this.round); }
    this.picked != "" && this.round + 1 < this.asked.len()
}
fn lit(id) { id == "double" && this.double == this.round }

fn on_button(id) {
    if id == "half" {
        let right = this.now().right; let wrong = shuffled(this.now().answers.filter(|a| a != right)); wrong.truncate(2);
        this.gone = wrong; this.halved = true; sound("half");
        return true;
    }
    if id == "double" { this.double = if this.double == this.round { -1 } else { this.round }; sound("half"); return "keep"; }
    this.gone = [];
    this.round += 1; this.picked = ""; true }

fn score() { this.points ?? this.right }

// The demo: it reads the question, settles on an answer, and taps it
fn on_frame(seconds) {
    if !demo() { return false; }
    if !(this.demoing ?? false) { this.demo_new(); return true; }
    this.demo_wait -= seconds;
    if this.demo_wait > 0.0 { return true; }
    let last = this.round + 1 >= this.asked.len();
    if this.picked == "" {
        if this.demo_aim == "" { this.demo_aim = this.now().right; this.demo_wait = 1.0; }
        else { this.demo_aim = ""; this.on_spot(this.now().right); this.demo_wait = 1.7; }
    } else if !last {
        if this.demo_aim == "" { this.demo_aim = "next"; this.demo_wait = 0.5; }
        else { this.demo_aim = ""; this.on_button("next"); this.demo_wait = 0.9 + random() * 0.5; }
    } else if this.demo_aim == "" {
        this.demo_aim = "end"; this.demo_wait = 4.0;
        fireworks(["goo1", "goo2", "goo3", "goo4"], 0.2); sound("right");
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
    if this.demo_aim == "end" { draw_card(#{ title: "All done!", good: true, goo: "host", says: "" + this.right + " of " + this.asked.len() + " right." }, []); return; }
    if this.demo_aim == "next" { frame(0.285, 1.135, 0.43, 0.16, 0.05, 0.012, "ink"); return; }
    let i = this.now().answers.index_of(this.demo_aim);
    frame(0.04, 0.31 + i * 0.165, 0.92, 0.165, 0.04, 0.012, "tool");
}

fn finished() {
    if demo() { return false; }
    if this.picked == "" || this.round + 1 < this.asked.len() { return false; }
    #{ won: true, text: "You got " + this.right + " of " + this.asked.len() + ", for " + counted(this.points ?? this.right, "point") + "." }
}

fn status() { "Question " + (this.round + 1) + " of " + this.asked.len() + (if this.picked == "" { "" } else if this.picked == this.now().right { ". Right!" } else { ". It's " + this.now().right }) }

fn draw() {
    let now = this.now();
    // Who's asking: it watches the answers, and minds how it goes
    let said = this.picked != "";
    // A small stage for a quiz: lights from above, a floor with bulbs along it, and a stand for the host
    for s in [0, 1] { let x = 0.12 + s * 0.76 + wave(0.3, s * 2.0) * 0.03; for k in 0..3 { line(x, -0.7, 0.5 + (x - 0.5) * 0.35, 1.18, 0.12 + k * 0.09, "#ffffff16"); } }
    plain_oval(-0.9, 1.0, 2.8, 0.5, mix("backdrop", "tool", 0.34)); plain_rect(-1.6, 1.25, 4.2, 1.6, mix("backdrop", "tool", 0.34)); plain_oval(-0.84, 1.025, 2.68, 0.44, mix("backdrop", "tool", 0.18));
    // (The bulbs would go along with the answers on a phone held sideways)
    if !is_sideways() { for i in -5..16 { let a = i * 0.1; let out = (a - 0.5) / 1.4; if abs(out) > 0.97 { continue; } let y = 1.25 - sqrt(1.0 - out * out) * 0.236; let on = wave(1.4, i * 2.1) > 0.2; plain_oval(a - 0.011, y - 0.011, 0.022, 0.022, if on { "#fff2a8" } else { "#ffffffa0" }); } }
    rect(0.775, 0.235, 0.18, 0.05, 0.018, "tool"); plain_rect(0.785, 0.243, 0.16, 0.008, 0.004, "#ffffff70");
    goo(#{ name: "host", x: 0.76, y: 0.045, size: 0.21, color: "host", mood: if !said { "" } else if this.picked == now.right { "joy" } else { "sad" } });
    rect(0.04, 0.03, 0.68, 0.25, 0.05, "paper");
    sign("arrow", 0.685, 0.13, 0.07, 0.07, "paper");
    text_box(now.question, 0.065, 0.045, 0.63, 0.22, 0.068, "ink");
    for i in 0..now.answers.len() {
        let y = 0.32 + i * 0.165;
        let answer = now.answers[i];
        let fill = if this.picked == "" { "card" } else if answer == now.right { "good" } else if answer == this.picked { "missed" } else { "card" };
        if !said && (this.gone ?? []).contains(answer) { rect(0.05, y, 0.9, 0.145, 0.03, "#ffffff40"); continue; }
        let x = glide("a" + i, if this.picked == "" || answer == now.right || answer == this.picked { 0.0 } else { 0.03 });
        rect(0.05 + x, y, 0.9 - x * 2, 0.145, 0.03, fill);
        oval(0.07 + x, y + 0.024, 0.094, 0.094, "goo" + (i + 1));
        if said && answer == now.right { sign("check", 0.088 + x, y + 0.042, 0.058, 0.058, "#ffffff"); } else if said && answer == this.picked { sign("cross", 0.09 + x, y + 0.044, 0.054, 0.054, "#ffffff"); } else { text(["A", "B", "C", "D"][i], 0.117 + x, y + 0.073, 0.06, "#ffffff"); }
        text_box(answer, 0.185, y + 0.01, 0.73, 0.125, 0.065, "ink");
    }
    if said && !demo() { rect(0.3, 1.015, 0.4, 0.09, 0.045, "paper"); text(counted(this.points ?? this.right, "point"), 0.5, 1.062, 0.055, "ink"); }
    this.demo_marks();
}
