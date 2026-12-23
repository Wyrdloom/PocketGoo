// Fold and Punch. `q.steps` has where each of the 16 squares lies before and after each of `q.folds`, and `q.spots` the punches.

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

fn boxes() { [[0.095, 0.62, 0.375, 0.3], [0.53, 0.62, 0.375, 0.3], [0.095, 0.94, 0.375, 0.3], [0.53, 0.94, 0.375, 0.3]] }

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

// The goo that asks, with a paper hat. It watches the question, and minds how you do
fn host(x, y, s, mood) {
    goo(#{ name: "host", x: x, y: y, size: s, color: "#f58ab0", mood: mood, look_x: 0.5, look_y: 0.5, loose: 0.5 });
    // Its hat is folded from paper
    triangle(x + s * 0.2, y - s * 0.24, s * 0.6, s * 0.36, "paper");
    line(x + s * 0.5, y - s * 0.2, x + s * 0.5, y + s * 0.1, s * 0.02, "crease");
    rect(x + s * 0.12, y + s * 0.06, s * 0.76, s * 0.11, s * 0.03, "paper");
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
        text("What does it look like opened?", 0.5875, 1.387, 0.04, "light");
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

/* ---- The paper is 4 squares by 4. `lies` has where each square is after the folds ---- */

fn folded(lies, fold) {
    let out = [];
    for p in lies {
        let q = p;
        switch fold.way {
            "right" => if q[1] < fold.at { q[1] = fold.at * 2 - 1 - q[1]; },
            "left" => if q[1] >= fold.at { q[1] = fold.at * 2 - 1 - q[1]; },
            "down" => if q[0] < fold.at { q[0] = fold.at * 2 - 1 - q[0]; },
            _ => if q[0] >= fold.at { q[0] = fold.at * 2 - 1 - q[0]; }
        }
        out.push(q);
    }
    out
}

// Where the paper is: [first row, first column, end row, end column]
fn edges(lies) {
    let e = [99, 99, -99, -99];
    for p in lies { e[0] = min(e[0], p[0]); e[1] = min(e[1], p[1]); e[2] = max(e[2], p[0] + 1); e[3] = max(e[3], p[1] + 1); }
    e
}

fn ask(hard, at) {
    let many = [1, 2, 2][hard] + (if at > 5 && hard != 1 { 1 } else { 0 });
    let punches = if hard == 0 { 1 + random(2) } else { 1 + (if random(3) == 0 { 1 } else { 0 }) };
    for tries in 0..200 {
        let lies = [];
        for r in 0..4 { for c in 0..4 { lies.push([r, c]); } }
        let steps = [lies];
        let folds = [];
        for i in 0..many {
            let e = edges(lies);
            let ways = [];
            // The part that's folded over never reaches past the other
            for k in e[1] + 1..e[3] { if k - e[1] <= e[3] - k { ways.push(#{ way: "right", at: k }); } if e[3] - k <= k - e[1] { ways.push(#{ way: "left", at: k }); } }
            for k in e[0] + 1..e[2] { if k - e[0] <= e[2] - k { ways.push(#{ way: "down", at: k }); } if e[2] - k <= k - e[0] { ways.push(#{ way: "up", at: k }); } }
            if ways.len() == 0 { break; }
            let f = pick(ways);
            // (Easy ones fold it right in half)
            if hard == 0 && f.at != (if f.way == "left" || f.way == "right" { e[1] + e[3] } else { e[0] + e[2] }) / 2 { f.at = (if f.way == "left" || f.way == "right" { e[1] + e[3] } else { e[0] + e[2] }) / 2; }
            lies = folded(lies, f);
            folds.push(f); steps.push(lies);
        }
        let spots = [];
        for p in shuffled(lies) { if spots.len() < punches && !spots.contains(p) { spots.push(p); } }
        let right = holes_of(lies, spots);
        if right.len() <= spots.len() { continue; }
        let options = [right];
        // The wrong ones open only some of the folds, slip by a square, or lose a hole
        let near = [];
        if steps.len() > 2 { near.push(holes_of(steps[1], spots)); }
        near.push(holes_of(steps[0], spots));
        for k in 0..24 {
            let l = right;
            let i = random(l.len());
            switch random(4) { 0 => { l.remove(i); } 1 => { let p = l[i]; l[i] = [p[0], (p[1] + pick([1, 3])) % 4]; } 2 => { let p = l[i]; l[i] = [(p[0] + pick([1, 3])) % 4, p[1]]; } _ => { let m = []; for p in l { m.push(if k % 2 == 0 { [p[0], 3 - p[1]] } else { [3 - p[0], p[1]] }); } l = m; } }
            near.push(l);
        }
        let keys = [holes_key(right)];
        for l in near { if options.len() == 4 { break; } let k = holes_key(l); if l.len() == 0 || keys.contains(k) || has_twins(l) { continue; } keys.push(k); options.push(l); }
        if options.len() < 4 { continue; }
        let answer_key = holes_key(right);
        options = shuffled(options);
        let answer = 0;
        for i in 0..4 { if holes_key(options[i]) == answer_key { answer = i; } }
        return #{ steps: steps, folds: folds, spots: spots, options: options, answer: answer, why: "The punch went through " + right.len() + " layers" + (if spots.len() > 1 { " in all" } else { "" }) + ". Open the last fold first.", key: "" + folds + spots };
    }
    throw "No sheet could be made";
}

fn has_twins(l) { for i in 0..l.len() { for k in 0..i { if l[i] == l[k] { return true; } } } false }
fn holes_of(lies, spots) { let out = []; for i in 0..16 { if spots.contains(lies[i]) { out.push([i / 4, i % 4]); } } out }
fn holes_key(l) { let n = []; for p in l { n.push(p[0] * 4 + p[1]); } n.sort(); "" + n }

fn name_of(l, i) { let said = "Sheet " + (i + 1) + ", holes at"; for p in l { said += " row " + (p[0] + 1) + " column " + (p[1] + 1) + ","; } said.sub_string(0, said.len() - 1) }
fn tell(q) { let said = "The paper is folded "; for i in 0..q.folds.len() { said += (if i > 0 { ", then " } else { "" }) + q.folds[i].way; } said + ", and punched. What does it look like opened?" }

fn sheet(x, y, s) { rect(x, y, s, s, s * 0.03, "paper"); for k in 1..4 { line(x + s * k / 4, y + s * 0.02, x + s * k / 4, y + s * 0.98, s * 0.008, "crease"); line(x + s * 0.02, y + s * k / 4, x + s * 0.98, y + s * k / 4, s * 0.008, "crease"); } }
fn hole(x, y, u) { plain_oval(x - u * 0.29, y - u * 0.29, u * 0.58, u * 0.58, "rim"); plain_oval(x - u * 0.24, y - u * 0.24, u * 0.48, u * 0.48, "hole"); }

fn draw() {
    this.frame_of();
    if this.done {
        glow(0.12, 0.3, 0.76, 0.76, 0.3, fade("star", 0.35));
        this.host(0.27, 0.46, 0.46, if this.right > 6 { "joy" } else { "happy" });
        text(this.right + " of 10", 0.5, 1.09, 0.13, "light");
        return;
    }
    let q = this.q;
    let many = q.folds.len();
    let s = min(0.27, 0.86 / (many + 1) - 0.03);
    let gap = 0.035;
    let from = 0.5 - ((many + 1) * s + many * gap) / 2;
    let y = 0.35 - s / 2;
    rect(from - 0.03, y - 0.03, (many + 1) * s + many * gap + 0.06, s + 0.06, 0.03, "shade");
    for i in 0..many + 1 {
        let x = from + i * (s + gap);
        let u = s / 4;
        // Where the whole sheet was
        rect(x, y, s, s, s * 0.03, "ghost");
        let lies = q.steps[i];
        // One picture shows the fold about to be made, and the last one the punch
        for r in 0..4 { for c in 0..4 {
            let layers = 0;
            for p in lies { if p[0] == r && p[1] == c { layers += 1; } }
            if layers > 0 { plain_rect(x + c * u, y + r * u, u + 0.001, u + 0.001, mix("paper", "crease", min((layers - 1) * 0.16, 0.6))); }
        } }
        let e = edges(lies);
        for l in [[e[1], e[0], e[3], e[0]], [e[1], e[2], e[3], e[2]], [e[1], e[0], e[1], e[2]], [e[3], e[0], e[3], e[2]]] { line(x + l[0] * u, y + l[1] * u, x + l[2] * u, y + l[3] * u, 0.006, "line"); }
        if i < many {
            let f = q.folds[i];
            let side = f.way == "left" || f.way == "right";
            for k in 0..5 { let a = (if side { e[0] } else { e[1] }) + (k + 0.15) * (if side { e[2] - e[0] } else { e[3] - e[1] }) / 5.0; let b = a + (if side { e[2] - e[0] } else { e[3] - e[1] }) * 0.14; if side { line(x + f.at * u, y + a * u, x + f.at * u, y + b * u, 0.008, "fold"); } else { line(x + a * u, y + f.at * u, x + b * u, y + f.at * u, 0.008, "fold"); } }
            // The arrow goes over the fold
            let ax = if side { x + f.at * u } else { x + (e[1] + e[3]) * u / 2.0 };
            let ay = if side { y + (e[0] + e[2]) * u / 2.0 } else { y + f.at * u };
            let d = switch f.way { "right" => [1, 0], "left" => [-1, 0], "down" => [0, 1], _ => [0, -1] };
            // (It slides the way the paper goes)
            let slide = u * 0.1 * wave(2.4, i * 0.8);
            let big = u * 1.5;
            sign("arrow", ax - big / 2.0 + d[0] * slide, ay - big / 2.0 + d[1] * slide, big, big, "fold", switch f.way { "right" => 0, "left" => 180, "down" => 90, _ => 270 });
        } else { for p in q.spots { hole(x + (p[1] + 0.5) * u, y + (p[0] + 0.5) * u, u); } }
    }
    this.cards();
    let b = boxes();
    for i in 0..4 {
        let w = 0.255;
        let x = b[i][0] + (b[i][2] - w) / 2;
        let y = b[i][1] + (b[i][3] - w) / 2;
        sheet(x, y, w);
        for p in q.options[i] { hole(x + (p[1] + 0.5) * w / 4, y + (p[0] + 0.5) * w / 4, w / 4); }
    }
}
