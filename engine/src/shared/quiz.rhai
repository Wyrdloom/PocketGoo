/* ---- Ten questions, one after the other, with answers to choose from ---- */
// The game has ask(hard, at), which makes a question: its `options`, which of them is the `answer`, `why`, and a `key` no
// other question has. It also has quiz_boxes(), a place [x, y, w, h] for each option, quiz_name(option, i) and
// quiz_says(q) in words, and host(x, y, size, mood), the goo that asks. The view is 1.5 high.

fn quiz_start() {
    let game = #{ at: 0, right: 0, picked: -1, wait: 0.0, marks: [], hard: level().hard, done: false, seen: [] };
    game.quiz_next();
    game
}
fn quiz_next() {
    // No question comes twice in a round
    for tries in 0..12 { this.q = ask(this.hard, this.at); if !this.seen.contains(this.q.key) { break; } }
    this.seen.push(this.q.key);
    this.picked = -1; this.wait = 0.0;
}
fn quiz_on() { this.at += 1; if this.at >= 10 { this.done = true; } else { this.quiz_next(); } }
fn quiz_right() { this.picked == this.q.answer }

fn quiz_spots() {
    if this.done { return []; }
    if this.picked >= 0 { return if this.quiz_right() { [] } else { [#{ id: "next", x: 0.28, y: 1.363, w: 0.44, h: 0.105, label: if this.at > 8 { "See how you did" } else { "Next question" } }] }; }
    let all = [];
    let b = quiz_boxes();
    for i in 0..this.q.options.len() { all.push(#{ id: "" + i, x: b[i][0], y: b[i][1], w: b[i][2], h: b[i][3], label: quiz_name(this.q.options[i], i) }); }
    all
}
fn quiz_key(key) {
    if this.done { return false; }
    if this.picked >= 0 { return if !this.quiz_right() && key == "n" { this.quiz_spot("next") } else { false }; }
    let i = ["1", "2", "3", "4", "5", "6"].index_of(key);
    if i >= 0 && i < this.q.options.len() { this.quiz_spot("" + i) } else { false }
}
fn quiz_spot(id) {
    if id == "next" { sound("tap"); this.quiz_on(); return true; }
    this.picked = parse_int(id);
    let b = quiz_boxes()[this.picked];
    let ok = this.quiz_right();
    this.marks.push(ok);
    if ok { this.right += 1; this.wait = 1.3; sound("right"); burst(b[0] + b[2] / 2, b[1] + b[3] / 2, paint("right"), 20); }
    else { sound("wrong"); shake(0.4); }
    true
}
// The next question comes by itself after a right answer
fn quiz_frame(seconds) {
    if this.wait <= 0.0 { return false; }
    this.wait -= seconds;
    if this.wait <= 0.0 { this.quiz_on(); return "keep"; }
    true
}
fn quiz_end() { if this.done { #{ won: true, text: "You got " + this.right + " of 10." } } else { false } }
fn quiz_status() {
    if this.done { return "You got " + this.right + " of 10"; }
    "Question " + (this.at + 1) + " of 10. " + quiz_says(this.q) + if this.picked < 0 { "" } else if this.quiz_right() { " Right!" } else { " The answer was " + quiz_name(this.q.options[this.q.answer], this.q.answer) + ". " + this.q.why }
}

// The first thing to draw: a mark for each question so far, and how it went at the end, when it answers true
fn quiz_top() {
    rect(0.03, 0.025, 0.94, 0.075, 0.037, paint("shade"));
    for i in 0..10 {
        let x = 0.075 + i * 0.0855;
        if i < this.marks.len() { plain_oval(x, 0.036, 0.053, 0.053, paint(if this.marks[i] { "right" } else { "wrong" })); sign(if this.marks[i] { "check" } else { "cross" }, x + 0.009, 0.045, 0.035, 0.035, paint("light")); }
        else { plain_oval(x + 0.011, 0.047, 0.031, 0.031, paint(if i == this.at { "star" } else { "todo" })); }
    }
    if !this.done { return false; }
    glow(0.12, 0.3, 0.76, 0.76, 0.3, fade(paint("star"), 0.35));
    this.host(0.27, 0.46, 0.46, if this.right > 6 { "joy" } else { "happy" });
    text(this.right + " of 10", 0.5, 1.09, 0.13, paint("light"));
    true
}
// How an option's box looks now: right, wrong, or edge
fn quiz_mark(i) { if this.picked >= 0 && i == this.q.answer { "right" } else if i == this.picked { "wrong" } else { "edge" } }
// A box for each option, to draw the options in
fn quiz_cards() {
    let b = quiz_boxes();
    for i in 0..this.q.options.len() {
        let c = b[i];
        rect(c[0], c[1], c[2], c[3], 0.035, paint(this.quiz_mark(i)));
        rect(c[0] + 0.01, c[1] + 0.01, c[2] - 0.02, c[3] - 0.02, 0.027, paint("panel"));
    }
}
// The host at the bottom, asking `words`, and how it went
fn quiz_host(words) {
    this.host(0.045, 1.355, 0.12, if this.picked < 0 { "" } else if this.quiz_right() { "joy" } else { "sad" });
    if this.picked < 0 {
        sign("petal", 0.168, 1.35, 0.05, 0.07, paint("shade"), -90);
        rect(0.205, 1.335, 0.765, 0.1, 0.045, paint("shade"));
        text(words, 0.5875, 1.387, fits(words, 0.776, 0.04), paint("light"));
    } else if this.quiz_right() { rect(0.3, 1.33, 0.4, 0.1, 0.05, paint("right")); text("Right!", 0.5, 1.383, 0.056, paint("light")); }
    else {
        lines_in_pill(this.q.why, 1.303);
        rect(0.28, 1.363, 0.44, 0.105, 0.045, paint("button"));
        text(if this.at > 8 { "Finish" } else { "Next" }, 0.5, 1.417, 0.052, paint("light"));
    }
}
