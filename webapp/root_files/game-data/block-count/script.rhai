// Block Count. `q.pile` has how many blocks each stack has, from the back to the front.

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

fn boxes() { [[0.04, 1.06, 0.215, 0.16], [0.275, 1.06, 0.215, 0.16], [0.51, 1.06, 0.215, 0.16], [0.745, 1.06, 0.215, 0.16]] }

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

// The goo that asks, with a hard hat. It watches the question, and minds how you do
fn host(x, y, s, mood) {
    goo(#{ name: "host", x: x, y: y, size: s, color: "#4fb8e8", mood: mood, look_x: 0.5, look_y: 0.5, loose: 0.5 });
    // Its hard hat
    oval(x + s * 0.17, y - s * 0.17, s * 0.66, s * 0.5, "#ffc62e");
    rect(x + s * 0.43, y - s * 0.2, s * 0.14, s * 0.3, s * 0.06, "#ffe08a");
    rect(x + s * 0.08, y + s * 0.07, s * 0.84, s * 0.1, s * 0.05, "#f0a818");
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
        text("How many blocks are there?", 0.5875, 1.387, 0.04, "light");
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

// Seen from above one corner. `across` and `up` are how far from the middle of the view, with the whole view 10 wide
fn look() { camera_flat(20.0, 17.0, 20.0, 0.0, 0.0, 0.0, 10.0); }
fn place(across, up) {
    let r = 0.7071068;
    let h = 28.2842712;
    let l = 33.0;
    // The view's own right and up, as directions in the scene
    [across * r - up * r * 17.0 / l, up * h / l, -across * r - up * r * 17.0 / l]
}

/* ---- Piles are rows of how high each stack is. Larger rows and columns are closer ---- */

fn ask(hard, at) {
    let wide = [2, 3, 3][hard] + (if at > 4 && hard != 1 { 1 } else { 0 });
    let high = [3, 3, 5][hard];
    for tries in 0..400 {
        let pile = [];
        let sum = 0;
        for r in 0..wide { let row = []; for c in 0..wide {
            // Lower toward the front, so that every top can be seen
            let most = high;
            if r > 0 { most = min(most, pile[r - 1][c] + (if random(5) == 0 { 1 } else { 0 })); }
            if c > 0 { most = min(most, row[c - 1] + (if random(5) == 0 { 1 } else { 0 })); }
            let h = max(most - random(if hard == 2 { 3 } else { 2 }), 0);
            row.push(h); sum += h;
        } pile.push(row); }
        if sum < [4, 9, 14][hard] + at / 3 || !seen_tops(pile) { continue; }
        let options = [sum];
        for n in shuffled([sum - 1, sum + 1, sum - 2, sum + 2, sum + 3]) { if options.len() < 4 && n > 1 { options.push(n); } }
        options.sort();
        return #{ pile: pile, high: high, options: options, answer: options.index_of(sum), why: "There are " + sum + ". The numbers show each stack.", key: "" + pile };
    }
    throw "No pile could be made";
}

// Whether every stack's top shows, or at least half of it
fn seen_tops(pile) {
    let n = pile.len();
    for r in 0..n { for c in 0..n {
        let h = pile[r][c];
        let left = 2;
        for a in 0..n - r { for b in 0..n - c {
            if a + b == 0 { continue; }
            let over = pile[r + a][c + b] - h - min(a, b);
            if over <= 0 { continue; }
            // One step taller, right beside it, covers half
            if a + b == 1 && over == 1 { left -= 1; } else { left = 0; }
        } }
        if left < 1 { return false; }
    } }
    true
}

fn name_of(n, i) { n + " blocks" }
fn tell(q) { let said = "How many blocks? From the back, "; let first = true; for row in q.pile { said += (if first { "" } else { "; " }); first = false; for c in 0..row.len() { said += (if c > 0 { ", " } else { "" }) + row[c]; } } said + " high." }

fn draw() {
    this.frame_of();
    if this.done {
        glow(0.12, 0.3, 0.76, 0.76, 0.3, fade("star", 0.35));
        this.host(0.27, 0.46, 0.46, if this.right > 6 { "joy" } else { "happy" });
        text(this.right + " of 10", 0.5, 1.09, 0.13, "light");
        return;
    }
    look();
    let q = this.q;
    let n = q.pile.len();
    let size = min(6.6 / (n * 1.42), 7.4 / (n * 0.86 + q.high * 0.86));
    let at = place(0.0, 1.55 - q.high * size * 0.3);
    solid_block(#{ x: at[0], y: at[1] - 0.12, z: at[2], w: n * size + 0.5, h: 0.24, d: n * size + 0.5, round: 0.08, color: fade("board", 0.6), look: "jelly" });
    let tops = [];
    for r in 0..n { for c in 0..n {
        let x = at[0] + (c - (n - 1) / 2.0) * size;
        let z = at[2] + (r - (n - 1) / 2.0) * size;
        for k in 0..q.pile[r][c] { solid_block(#{ x: x, y: at[1] + (k + 0.5) * size, z: z, w: size * 0.975, h: size * 0.975, d: size * 0.975, round: size * 0.06, color: ["block", "block2", "block3"][k % 3] }); }
        if this.picked >= 0 { let p = on_screen(x, at[1] + q.pile[r][c] * size, z); tops.push([p.x, p.y, q.pile[r][c]]); }
    } }
    for t in tops { plain_oval(t[0] - 0.032, t[1] - 0.032, 0.064, 0.064, "shade"); text("" + t[2], t[0], t[1] + 0.002, 0.046, "light"); }
    this.cards();
    let b = boxes();
    for i in 0..4 { text("" + q.options[i], b[i][0] + b[i][2] / 2, b[i][1] + b[i][3] / 2 + 0.004, 0.095, "ink"); }
}
