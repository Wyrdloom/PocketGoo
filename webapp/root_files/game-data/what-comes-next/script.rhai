// What Comes Next. `q.list` has the six numbers in line, and `q.kind` the rule they follow.

/* ---- Ten questions, one after the other. ask() makes `q`, with its `options`, the `answer` among them, and `why` ---- */

fn start(puzzle) {
    let game = #{ at: 0, right: 0, picked: -1, wait: 0.0, marks: [], hard: level().hard, done: false, seen: [] };
    game.next();
    game
}

fn next() {
    // No question comes twice in a round
    for tries in 0..12 { this.q = ask(this.hard, this.at); if !this.seen.contains(this.q.key) { break; } }
    this.seen.push(this.q.key);
    this.picked = -1; this.wait = 0.0;
}

fn boxes() { [[0.05, 0.86, 0.44, 0.17], [0.51, 0.86, 0.44, 0.17], [0.05, 1.05, 0.44, 0.17], [0.51, 1.05, 0.44, 0.17]] }

fn spots() {
    if this.done { return []; }
    if this.picked >= 0 { return if this.picked == this.q.answer { [] } else { [#{ id: "next", x: 0.28, y: 1.363, w: 0.44, h: 0.105, label: if this.at > 8 { "See how you did" } else { "Next question" } }] }; }
    let all = [];
    let b = boxes();
    for i in 0..this.q.options.len() { all.push(#{ id: "" + i, x: b[i][0], y: b[i][1], w: b[i][2], h: b[i][3], label: name_of(this.q.options[i], i) }); }
    all
}

fn on_key(key) {
    if this.done { return false; }
    if this.picked >= 0 { return if this.picked != this.q.answer && key == "n" { this.on_spot("next") } else { false }; }
    let i = ["1", "2", "3", "4", "5", "6"].index_of(key);
    if i >= 0 && i < this.q.options.len() { this.on_spot("" + i) } else { false }
}

fn on_spot(id) {
    if id == "next" { sound("tap"); this.go_on(); return true; }
    this.picked = parse_int(id);
    let b = boxes()[this.picked];
    let ok = this.picked == this.q.answer;
    this.marks.push(ok);
    if ok { this.right += 1; this.wait = 1.3; sound("right"); burst(b[0] + b[2] / 2, b[1] + b[3] / 2, "right", 20); }
    else { sound("wrong"); shake(0.4); }
    true
}

fn go_on() { this.at += 1; if this.at >= 10 { this.done = true; } else { this.next(); } }

// The next question comes by itself after a right answer
fn on_frame(seconds) {
    if this.wait <= 0.0 { return false; }
    this.wait -= seconds;
    if this.wait <= 0.0 { this.go_on(); return "keep"; }
    true
}

fn finished() { if this.done { #{ won: true, text: "You got " + this.right + " of 10." } } else { false } }
fn status() { if this.done { "You got " + this.right + " of 10" } else { "Question " + (this.at + 1) + " of 10. " + tell(this.q) + (if this.picked >= 0 { if this.picked == this.q.answer { " Right!" } else { " The answer was " + name_of(this.q.options[this.q.answer], this.q.answer) + ". " + this.q.why } } else { "" }) } }

// The goo that asks, with nothing on its head. It watches the question, and minds how you do
fn host(x, y, s, mood) {
    goo(#{ name: "host", x: x, y: y, size: s, color: "#e8574c", mood: mood, look_x: 0.5, look_y: 0.5, loose: 0.5 });
}

fn frame_of() {
    rect(0.03, 0.025, 0.94, 0.075, 0.037, "shade");
    for i in 0..10 {
        let x = 0.075 + i * 0.0855;
        if i < this.marks.len() { plain_oval(x, 0.036, 0.053, 0.053, if this.marks[i] { "right" } else { "wrong" }); sign(if this.marks[i] { "check" } else { "cross" }, x + 0.009, 0.045, 0.035, 0.035, "light"); }
        else { plain_oval(x + 0.011, 0.047, 0.031, 0.031, if i == this.at { "star" } else { "todo" }); }
    }
}

fn cards() {
    let b = boxes();
    let shown = this.picked >= 0;
    for i in 0..this.q.options.len() {
        let c = b[i];
        let g = grow("q" + this.at + "-" + i);
        let color = if shown && i == this.q.answer { "right" } else if shown && i == this.picked { "wrong" } else { "edge" };
        rect(c[0], c[1], c[2], c[3], 0.035, color);
        rect(c[0] + 0.01, c[1] + 0.01, c[2] - 0.02, c[3] - 0.02, 0.027, "panel");
    }
    this.host(0.045, 1.355, 0.12, if !shown { "" } else if this.picked == this.q.answer { "joy" } else { "sad" });
    if shown && this.picked != this.q.answer {
        this.lines(this.q.why, 1.303);
        rect(0.28, 1.363, 0.44, 0.105, 0.045, "button");
        text(if this.at > 8 { "Finish" } else { "Next" }, 0.5, 1.417, 0.052, "light");
    } else if shown { rect(0.3, 1.33, 0.4, 0.1, 0.05, "right"); text("Right!", 0.5, 1.383, 0.056, "light"); }
    else {
        sign("petal", 0.168, 1.35, 0.05, 0.07, "shade", -90);
        rect(0.205, 1.335, 0.765, 0.1, 0.045, "shade");
        text("Which number comes next?", 0.5875, 1.387, 0.04, "light");
    }
}

fn lines(words, y) {
    // On two lines when it's long
    let cut = -1;
    if words.len() > 46 { for i in 0..words.len() { if words.sub_string(i, 1) == " " && (cut < 0 || abs(i - words.len() / 2) < abs(cut - words.len() / 2)) { cut = i; } } }
    if cut < 0 { rect(0.04, y - 0.035, 0.92, 0.07, 0.03, "shade"); text(words, 0.5, y + 0.003, 0.037, "light"); }
    else { rect(0.04, y - 0.055, 0.92, 0.105, 0.03, "shade"); text(words.sub_string(0, cut), 0.5, y - 0.025, 0.035, "light"); text(words.sub_string(cut + 1), 0.5, y + 0.022, 0.035, "light"); }
}

fn pick(list) { list[random(list.len())] }

/* ---- The rules for a line of numbers ---- */

fn ask(hard, at) {
    let kinds = [["add", "less", "add", "double"], ["add", "less", "double", "growing", "turns", "sum", "squares"], ["growing", "turns", "sum", "squares", "pairs", "twice", "triple", "shrinking", "cubes"]][hard];
    let kind = pick(kinds);
    let list = [];
    let why = "";
    let a = 1 + random(9);
    switch kind {
        "add" => { let k = 2 + random(if hard == 0 { 5 } else { 11 }); for i in 0..7 { list.push(a + i * k); } why = "Add " + k + " each time."; }
        "less" => { let k = 2 + random(if hard == 0 { 4 } else { 9 }); let from = a + k * 7; for i in 0..7 { list.push(from - i * k); } why = "Take away " + k + " each time."; }
        "double" => { a = 1 + random(if hard == 0 { 3 } else { 6 }); for i in 0..7 { list.push(a); a *= 2; } why = "Each number is twice the one before."; }
        "triple" => { a = 1 + random(4); for i in 0..7 { list.push(a); a *= 3; } why = "Each number is three times the one before."; }
        "growing" => { let k = 1 + random(4); let more = 1 + random(3); let step = k; for i in 0..7 { list.push(a); a += step; step += more; } why = "First add " + k + ", and then " + more + " more each time."; }
        "shrinking" => { let step = 13 + random(6); a = 60 + random(30); let k = step; for i in 0..7 { list.push(a); a -= step; step -= 2; } why = "Take away " + k + ", and then 2 less each time."; }
        "turns" => { let k = 4 + random(7); let l = 1 + random(k - 2); a += 4; for i in 0..7 { list.push(a); a += if i % 2 == 0 { k } else { -l }; } why = "Add " + k + ", then take away " + l + ", in turn."; }
        "sum" => { let b = a + 1 + random(4); a = 1 + random(5); for i in 0..7 { list.push(a); let c = a + b; a = b; b = c; } why = "Each number is the two before it added up."; }
        "squares" => { let k = random(4); let more = if hard == 2 { random(4) } else { 0 }; for i in 0..7 { let n = i + 1 + k; list.push(n * n + more); } why = "Each is a number times itself" + (if more > 0 { ", plus " + more } else { "" }) + ": " + (k + 1) + "×" + (k + 1) + ", " + (k + 2) + "×" + (k + 2) + "…"; }
        "cubes" => { let more = random(3); for i in 0..7 { let n = i + 1; list.push(n * n * n + more); } why = "1×1×1, 2×2×2, 3×3×3, and so on" + (if more > 0 { ", plus " + more } else { "" }) + "."; }
        "pairs" => { let k = 2 + random(5); let l = 2 + random(5); let b = 20 + random(20); for i in 0..7 { list.push(if i % 2 == 0 { a + i / 2 * k } else { b - i / 2 * l }); } why = "Two lines in turn: one adds " + k + ", the other takes " + l + "."; }
        _ => { let more = 1 + random(3); for i in 0..7 { list.push(a); a = a * 2 + more; } why = "Twice the one before, plus " + more + "."; }
    }
    let right = list.pop();
    // Wrong ones come from close by, and from mistakes people make
    let last = list[5];
    let near = shuffled([right + 1, right - 1, right + 2, right - 2, last + (last - list[4]), right + 10, right - 10, last + (list[1] - list[0]), right + (right - last)]);
    let options = [right];
    for n in near { if options.len() < 4 && !options.contains(n) && (n > 0 || right < 0) { options.push(n); } }
    options = shuffled(options);
    let key = "";
    for n in list { key += n + " "; }
    #{ list: list, options: options, answer: options.index_of(right), why: why, key: key, kind: kind }
}

fn name_of(n, i) { "" + n }
fn tell(q) { let said = ""; for n in q.list { said += n + ", "; } said + "and then?" }

fn draw() {
    this.frame_of();
    if this.done {
        glow(0.12, 0.3, 0.76, 0.76, 0.3, fade("star", 0.35));
        this.host(0.27, 0.46, 0.46, if this.right > 6 { "joy" } else { "happy" });
        text(this.right + " of 10", 0.5, 1.09, 0.13, "light");
        return;
    }
    let q = this.q;
    let colors = ["goo1", "goo2", "goo3", "goo4", "goo5", "goo6"];
    for i in 0..7 {
        let row = if i < 4 { 0 } else { 1 };
        let x = if row == 0 { 0.045 + i * 0.234 } else { 0.115 + (i - 4) * 0.265 };
        let y = 0.17 + row * 0.33;
        let s = if row == 0 { 0.208 } else { 0.225 };
        let g = grow("goo" + this.at + "-" + i);
        if i == 6 {
            goo(#{ name: "last", x: x, y: y, size: s, color: if this.picked < 0 { "edge" } else if this.picked == q.answer { "right" } else { "wrong" }, face: 0.6, mood: if this.picked < 0 { "worried" } else if this.picked == q.answer { "joy" } else { "sad" } });
            let words = if this.picked < 0 { "?" } else { "" + q.options[q.answer] };
            text(words, x + s / 2, y + s * 0.72, size_for(words, s), "light");
        } else {
            goo(#{ name: "goo" + i, x: x + s * (1.0 - g) / 2, y: y + s * (1.0 - g), size: s * g, color: colors[i], face: 0.6, mood: "happy" });
            text("" + q.list[i], x + s / 2, y + s * 0.72, size_for("" + q.list[i], s), "light");
        }
    }
    this.cards();
    let b = boxes();
    for i in 0..q.options.len() { text("" + q.options[i], b[i][0] + b[i][2] / 2, b[i][1] + b[i][3] / 2 + 0.004, 0.095, "ink"); }
}

fn size_for(words, s) { s * (if words.len() < 3 { 0.36 } else if words.len() == 3 { 0.31 } else { 0.25 }) }
