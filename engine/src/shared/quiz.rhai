/* ---- Ten questions, one after the other, with answers to choose from ---- */
// The game has ask(hard, at), which makes a question: its `options`, which of them is the `answer`, `why`, and a `key` no
// other question has. It also has quiz_boxes(), a place [x, y, w, h] for each option, quiz_name(option, i) and
// quiz_says(q) in words, and host(x, y, size, mood), the goo that asks. The view is 1.5 high. draw() ends with quiz_outs().
// A question can also have its `kind`, which never comes twice in a row, a `nudge` in words, and how many seconds its answer
// takes to `show`: this.quiz_shown() is how long it has, for the game to draw.
// The first question is a warm-up, and the last is from the next level. A wrong answer is crossed out and gives another
// look, and three times in a round one can be ruled out.

fn quiz_start() {
    let game = #{ at: 0, right: 0, second: 0, run: 0, clues: 3, outs: [], gone: [], says: "", since: 0.0, picked: -1, wait: 0.0, marks: [], hard: level().hard, done: false, seen: [], q: #{} };
    game.quiz_next();
    game
}
fn quiz_next() {
    let hard = this.hard; let at = this.at;
    if at == 0 && hard > 0 { hard -= 1; at = 9; } else if at == 9 && hard < 2 { hard += 1; at = 0; }
    let last = this.q.kind;
    // No question comes twice in a round
    for tries in 0..12 { this.q = ask(hard, at); if !this.seen.contains(this.q.key) && (last == () || this.q.kind != last) { break; } }
    this.seen.push(this.q.key);
    this.picked = -1; this.wait = 0.0; this.since = 0.0; this.outs = []; this.gone = []; this.says = "";
}
fn quiz_on() { this.at += 1; if this.at >= 10 { this.done = true; sound("win"); } else { this.quiz_next(); } }
fn quiz_right() { this.picked == this.q.answer }
// How many seconds the answer has been shown, and how many it takes
fn quiz_shown() { if this.picked < 0 { 0.0 } else { this.since ?? 9.0 } }
fn quiz_takes() { this.q.show ?? 1.3 }
fn quiz_is_out(i) { (this.outs != () && this.outs.contains(i)) || (this.gone != () && this.gone.contains(i)) }
fn quiz_can_rule() {
    let left = 0; for i in 0..this.q.options.len() { if !this.quiz_is_out(i) { left += 1; } }
    left > 2 && (this.clues ?? 3) > 0
}

fn quiz_spots() {
    if this.done { return []; }
    if this.picked >= 0 { return if this.quiz_right() { [] } else { [#{ id: "next", x: 0.28, y: 1.363, w: 0.44, h: 0.105, label: if this.at > 8 { "See how you did" } else { "Next question" } }] }; }
    let all = [];
    let b = quiz_boxes();
    for i in 0..this.q.options.len() { if !this.quiz_is_out(i) { all.push(#{ id: "" + i, x: b[i][0], y: b[i][1], w: b[i][2], h: b[i][3], label: quiz_name(this.q.options[i], i) }); } }
    if this.quiz_can_rule() { all.push(#{ id: "rule", x: 0.735, y: 1.335, w: 0.235, h: 0.12, label: "Rule one out. " + (this.clues ?? 3) + " left" }); }
    all
}
fn quiz_key(key) {
    if this.done { return false; }
    if this.picked >= 0 { return if !this.quiz_right() && key == "n" { this.quiz_spot("next") } else { false }; }
    if key == "h" { return if this.quiz_can_rule() { this.quiz_spot("rule") } else { false }; }
    let i = ["1", "2", "3", "4", "5", "6"].index_of(key);
    if i >= 0 && i < this.q.options.len() && !this.quiz_is_out(i) { this.quiz_spot("" + i) } else { false }
}
fn quiz_spot(id) {
    if id == "next" { sound("tap"); this.quiz_on(); return true; }
    // (A round saved before there were second looks has none of these yet)
    if this.outs == () { this.outs = []; this.gone = []; this.second = 0; this.run = 0; this.clues = 3; }
    if id == "rule" {
        let wrong = [];
        for i in 0..this.q.options.len() { if i != this.q.answer && !this.quiz_is_out(i) { wrong.push(i); } }
        this.gone.push(pick(wrong)); this.clues -= 1;
        this.says = this.q.nudge ?? "One less to think about."; sound("idea");
        return "keep";
    }
    let i = parse_int(id);
    let b = quiz_boxes()[i];
    if i != this.q.answer && this.outs.is_empty() {
        this.outs.push(i); this.run = 0; this.says = "Not that one. Have another look!";
        sound("no"); shake(0.2);
        return true;
    }
    this.picked = i; this.since = 0.0;
    let first = this.outs.is_empty();
    this.marks.push(if !this.quiz_right() { false } else if first { true } else { "second" });
    if this.quiz_right() {
        if first { this.right += 1; this.run += 1; } else { this.second += 1; }
        this.wait = this.quiz_takes();
        sound("right"); burst(b[0] + b[2] / 2, b[1] + b[3] / 2, paint("right"), if first { min(16 + this.run * 4, 40) } else { 10 });
        if this.run > 2 { rise(this.run + " in a row!", 0.5, b[1], 0.075, paint("star")); }
    } else { sound("wrong"); shake(0.3); }
    true
}
// The next question comes by itself after a right answer
fn quiz_frame(seconds) {
    if this.picked < 0 || this.done { return false; }
    this.since = (this.since ?? 9.0) + seconds;
    if this.wait <= 0.0 { return this.since < this.quiz_takes(); }
    this.wait -= seconds;
    if this.wait <= 0.0 { this.quiz_on(); return "keep"; }
    true
}
fn quiz_tells() { (if demo() { "" } else { "You got " }) + this.right + " of 10" + if (this.second ?? 0) > 0 { ", and " + this.second + " more on a second look" } else { "" } }
fn quiz_end() { if this.done { #{ won: true, text: this.quiz_tells() + "." } } else { false } }
fn quiz_status() {
    if this.done { return this.quiz_tells(); }
    "Question " + (this.at + 1) + " of 10. " + quiz_says(this.q) + if this.picked < 0 { if (this.says ?? "") == "" { "" } else { " " + this.says } } else if this.quiz_right() { " Right!" } else { " The answer was " + quiz_name(this.q.options[this.q.answer], this.q.answer) + ". " + this.q.why }
}

// The first thing to draw: a mark for each question so far, and how it went at the end, when it answers true
fn quiz_top() {
    rect(0.03, 0.025, 0.94, 0.075, 0.037, paint("shade"));
    for i in 0..10 {
        let x = 0.075 + i * 0.0855;
        if i < this.marks.len() { let m = this.marks[i]; plain_oval(x, 0.036, 0.053, 0.053, paint(if m == true { "right" } else if m == false { "wrong" } else { "button" })); if m == "second" { text("2", x + 0.0265, 0.064, 0.038, paint("light")); } else { sign(if m { "check" } else { "cross" }, x + 0.009, 0.045, 0.035, 0.035, paint("light")); } }
        else if i == 9 { sign("star", x - 0.001, 0.034, 0.056, 0.056, paint(if i == this.at { "star" } else { "todo" })); }
        else { plain_oval(x + 0.011, 0.047, 0.031, 0.031, paint(if i == this.at { "star" } else { "todo" })); }
    }
    if !this.done { return false; }
    glow(0.12, 0.3, 0.76, 0.76, 0.3, fade(paint("star"), 0.35));
    this.host(0.27, 0.46, 0.46, if this.right > 6 { "joy" } else { "happy" });
    let stars = if this.right > 8 { 3 } else if this.right > 5 { 2 } else { 1 };
    for i in 0..3 { let s = 0.17 * grow("star" + i); sign("star", 0.3 + i * 0.2 - s / 2, 0.27 - (i % 2) * 0.03 - s / 2, s, s, if i < stars { paint("star") } else { paint("todo") }, (i - 1) * 12.0); }
    text(this.right + " of 10", 0.5, 1.09, 0.13, paint("light"));
    if (this.second ?? 0) > 0 { text("and " + this.second + " on a second look", 0.5, 1.2, 0.055, paint("light")); }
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
        rect(0.205, 1.335, 0.515, 0.12, 0.045, paint("shade"));
        text_box(if (this.says ?? "") == "" { if this.at == 9 { "The last one's a big one! " + words } else { words } } else { this.says }, 0.225, 1.343, 0.475, 0.104, 0.04, paint("light"));
        let can = this.quiz_can_rule();
        rect(0.735, 1.335, 0.235, 0.12, 0.045, if can { paint("button") } else { paint("shade") });
        let ink = fade(paint("light"), if can { 1.0 } else { 0.4 });
        text("Rule one out", 0.8525, 1.372, 0.034, ink);
        for i in 0..3 { plain_oval(0.8 + i * 0.041, 1.405, 0.024, 0.024, if i < (this.clues ?? 3) { fade(paint("star"), if can { 1.0 } else { 0.4 }) } else { paint("todo") }); }
    } else if this.quiz_right() { let words = if !(this.outs ?? []).is_empty() { "That's it!" } else if (this.run ?? 0) > 2 { "" + this.run + " in a row!" } else { "Right!" }; rect(0.3, 1.33, 0.4, 0.1, 0.05, paint("right")); text(words, 0.5, 1.383, 0.056, paint("light")); }
    else {
        lines_in_pill(this.q.why, 1.303);
        rect(0.28, 1.363, 0.44, 0.105, 0.045, paint("button"));
        text(if this.at > 8 { "Finish" } else { "Next" }, 0.5, 1.417, 0.052, paint("light"));
    }
}
// For sideways(): the board, then the marks, the options, and the host beside it
fn quiz_sideways(board) {
    if this.done { return (); }
    let b = quiz_boxes(); let top = b[0][1]; let last = b[b.len() - 1];
    [board, [0.02, 0.02, 0.96, 0.085], [0.03, top - 0.01, 0.94, last[1] + last[3] - top + 0.02], [0.02, 1.255, 0.96, 0.225]]
}
// The last thing to draw: a cross through each answer that's out
fn quiz_outs() {
    let b = quiz_boxes();
    for i in 0..this.q.options.len() {
        if !this.quiz_is_out(i) || i == this.picked { continue; }
        let c = b[i];
        rect(c[0], c[1], c[2], c[3], 0.035, fade(paint("panel"), 0.72));
        let s = min(c[2], c[3]) * 0.55;
        sign("cross", c[0] + (c[2] - s) / 2, c[1] + (c[3] - s) / 2, s, s, paint(if this.gone.contains(i) { "soft" } else { "wrong" }));
    }
}
// From 0 to 1, starting and ending gently
fn quiz_ease(p) { p * p * (3.0 - 2.0 * p) }

// What a demo does next, for the game's next_press(): it looks at a question, and picks the right answer. It rules one out once
fn quiz_demo() {
    if this.done || this.picked >= 0 { return (); }
    if this.looked != this.at { this.looked = this.at; return ["wait", 2.2]; }
    if this.at == 2 && this.gone.is_empty() && this.quiz_can_rule() { return ["spot", "rule"]; }
    #{ act: ["spot", "" + this.q.answer], aim: 0.9, rest: 0.2 }
}
