// Pattern Grid. `q.cells` are the nine figures, and `q.rules` how each part of them changes.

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

fn boxes() { [[0.05, 0.86, 0.29, 0.185], [0.355, 0.86, 0.29, 0.185], [0.66, 0.86, 0.29, 0.185], [0.05, 1.06, 0.29, 0.185], [0.355, 1.06, 0.29, 0.185], [0.66, 1.06, 0.29, 0.185]] }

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

// The goo that asks, with glasses. It watches the question, and minds how you do
fn host(x, y, s, mood) {
    goo(#{ name: "host", x: x, y: y, size: s, color: "#ffa04d", mood: mood, look_x: 0.5, look_y: 0.5, loose: 0.5 });
    // Its glasses
    for e in [0.33, 0.67] { ring(x + s * (e - 0.17), y + s * 0.22, s * 0.34, s * 0.34, s * 0.035, "#4a2d7a"); }
    line(x + s * 0.485, y + s * 0.37, x + s * 0.515, y + s * 0.37, s * 0.035, "#4a2d7a");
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
        text("Which one belongs in the last square?", 0.5875, 1.387, 0.0367, "light");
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

/* ---- The patterns. A figure is #{ shape, shade, n, size }, each from 0 to 2 or, for n, from 1 to 5 ---- */

fn rules(hard) {
    // Each part changes along the rows, down the columns, or has one of each in every row and column
    let parts = shuffled(["shape", "shade", "n", "size"]);
    let many = 1 + hard + (if hard < 2 { random(2) } else { 0 });
    let all = [];
    for i in 0..many { all.push(#{ part: parts[i], kind: if parts[i] == "n" && hard > 0 && random(2) == 0 { "add" } else if hard == 0 { pick(["row", "row", "column"]) } else { pick(["row", "column", "each"]) }, up: random(2) == 0, turn: 1 + random(2), first: random(3) }); }
    all
}

fn ask(hard, at) {
    let rules = rules(hard);
    let shapes = shuffled(["drop", "star", "heart", "moon", "leaf", "gem", "bolt", "flower"]);
    let same = #{ shape: 0, shade: random(3), n: 1 + random(2), size: 2 };
    let cells = [];
    let adds = [[1, 1], [1, 2], [2, 1], [1, 3], [2, 2], [3, 1]];
    adds = shuffled(adds);
    // (The first two rows never have the same three numbers, or it would look as if every row had them)
    while adds[0][0] + adds[0][1] == adds[1][0] + adds[1][1] { adds = shuffled(adds); }
    for r in 0..3 {
        for c in 0..3 {
            let f = same;
            for rule in rules {
                let k = switch rule.kind { "row" => if rule.up { c } else { 2 - c }, "column" => if rule.up { r } else { 2 - r }, _ => (rule.first + c + r * rule.turn) % 3 };
                if rule.kind == "add" { f.n = if c < 2 { adds[r][c] } else { adds[r][0] + adds[r][1] }; }
                else if rule.part == "n" { f.n = k + 1; }
                else { f[rule.part] = k; }
            }
            cells.push(f);
        }
    }
    let right = cells[8];
    // Wrong ones are off by one or two parts, first those that change
    let options = [right];
    let parts = [];
    for rule in rules { parts.push(rule.part); }
    for tries in 0..200 {
        if options.len() == 6 { break; }
        let f = if tries < 60 { right } else { pick(options) };
        let part = if tries < 40 { pick(parts) } else { pick(["shape", "shade", "n", "size"]) };
        if part == "n" { f.n = limit(f.n + pick([-1, 1, 2]), 1, 4); } else { f[part] = (f[part] + 1 + random(2)) % 3; }
        let there = false;
        for o in options { if key_of(o) == key_of(f) { there = true; } }
        if !there { options.push(f); }
    }
    options = shuffled(options);
    let answer = 0;
    for i in 0..6 { if key_of(options[i]) == key_of(right) { answer = i; } }
    let why = "";
    for rule in rules { why += (if why == "" { "" } else { " " }) + told(rule); }
    let key = "";
    for c in cells { key += key_of(c); }
    #{ cells: cells, shapes: shapes, options: options, answer: answer, why: why, key: key, rules: rules }
}

fn key_of(f) { "" + f.shape + f.shade + f.n + f.size + " " }

fn told(rule) {
    let what = switch rule.part { "shape" => "shape", "shade" => "shade", "n" => "number", _ => "size" };
    switch rule.kind {
        "add" => "The first two add up to the third.",
        "each" => "Every row has each " + what + " once.",
        "row" => switch rule.part { "shape" => "The shape goes by the column.", "shade" => if rule.up { "They get darker to the right." } else { "They get lighter to the right." }, "n" => if rule.up { "One more each step right." } else { "One fewer each step right." }, _ => if rule.up { "They grow to the right." } else { "They shrink to the right." } },
        _ => switch rule.part { "shape" => "The shape goes by the row.", "shade" => if rule.up { "They get darker going down." } else { "They get lighter going down." }, "n" => if rule.up { "One more each row down." } else { "One fewer each row down." }, _ => if rule.up { "They grow going down." } else { "They shrink going down." } }
    }
}

fn name_of(f, i) { "Picture " + (i + 1) + ": " + f.n + " " + ["small", "medium", "large"][f.size] + " " + ["pale", "medium blue", "dark"][f.shade] + ", shape " + (f.shape + 1) }
fn tell(q) { "Which picture belongs in the last square?" }

fn figure(f, shapes, x, y, w) {
    let places = switch f.n { 1 => [[0.0, 0.0]], 2 => [[-0.23, 0.0], [0.23, 0.0]], 3 => [[0.0, -0.21], [-0.23, 0.2], [0.23, 0.2]], _ => [[-0.23, -0.22], [0.23, -0.22], [-0.23, 0.22], [0.23, 0.22]] };
    let s = w * (if f.n == 1 { [0.32, 0.5, 0.76][f.size] } else { [0.2, 0.3, 0.42][f.size] });
    for p in places { sign(shapes[f.shape], x + p[0] * w - s / 2, y + p[1] * w - s / 2, s, s, ["pale", "mid", "deep"][f.shade]); }
}

fn draw() {
    this.frame_of();
    if this.done {
        glow(0.12, 0.3, 0.76, 0.76, 0.3, fade("star", 0.35));
        this.host(0.27, 0.46, 0.46, if this.right > 6 { "joy" } else { "happy" });
        text(this.right + " of 10", 0.5, 1.09, 0.13, "light");
        return;
    }
    rect(0.145, 0.12, 0.71, 0.71, 0.04, "edge");
    let q = this.q;
    for i in 0..9 {
        let x = 0.16 + (i % 3) * 0.2295;
        let y = 0.135 + (i / 3) * 0.2295;
        rect(x, y, 0.221, 0.221, 0.022, if i == 8 { "panel2" } else { "panel" });
        if i < 8 { figure(q.cells[i], q.shapes, x + 0.11, y + 0.11, 0.2); }
        else if this.picked >= 0 { figure(q.options[q.answer], q.shapes, x + 0.11, y + 0.11, 0.2); }
        else { text("?", x + 0.11, y + 0.118, 0.15, "edge"); }
    }
    this.cards();
    let b = boxes();
    for i in 0..q.options.len() { figure(q.options[i], q.shapes, b[i][0] + b[i][2] / 2, b[i][1] + b[i][3] / 2, 0.158); }
}
