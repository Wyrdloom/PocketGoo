// Turned Around. Figures are lists of blocks. `q.top` is the one to look for among `q.options`.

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

fn boxes() { [[0.05, 0.62, 0.44, 0.305], [0.51, 0.62, 0.44, 0.305], [0.05, 0.94, 0.44, 0.305], [0.51, 0.94, 0.44, 0.305]] }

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

// The goo that asks, with a head that turns. It watches the question, and minds how you do
fn host(x, y, s, mood) {
    goo(#{ name: "host", x: x, y: y, size: s, color: "#5fce8e", turn: 16.0 * wave(0.8, 0.0), mood: mood, look_x: 0.5, look_y: 0.5, loose: 0.5 });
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
        text("Which one is the same, only turned?", 0.5875, 1.387, 0.0388, "light");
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

/* ---- Figures are lists of blocks [x, y, z] ---- */

fn grown(many) {
    let list = [[0, 0, 0]];
    let ways = [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]];
    for tries in 0..200 {
        if list.len() >= many { break; }
        // Mostly on from the end, which makes arms rather than lumps
        let from = if random(5) == 0 { pick(list) } else { list[list.len() - 1] };
        let w = pick(ways);
        let to = [from[0] + w[0], from[1] + w[1], from[2] + w[2]];
        if list.contains(to) { continue; }
        // It touches only the block it grew from
        let touching = 0;
        for o in ways { if list.contains([to[0] + o[0], to[1] + o[1], to[2] + o[2]]) { touching += 1; } }
        if touching == 1 { list.push(to); }
    }
    list
}

// One of the 24 ways to turn it
fn turned(list, way) {
    let out = [];
    for p in list {
        let q = switch way / 4 { 0 => p, 1 => [p[0], -p[2], p[1]], 2 => [p[0], -p[1], -p[2]], 3 => [p[0], p[2], -p[1]], 4 => [-p[1], p[0], p[2]], _ => [p[1], -p[0], p[2]] };
        for k in 0..way % 4 { q = [q[2], q[1], -q[0]]; }
        out.push(q);
    }
    out
}

// Moved so that it starts at 0, and put in order, as one number for each block
fn settled(list) {
    let low = [99, 99, 99];
    for p in list { for k in 0..3 { if p[k] < low[k] { low[k] = p[k]; } } }
    let out = [];
    for p in list { out.push((p[0] - low[0]) * 100 + (p[1] - low[1]) * 10 + p[2] - low[2]); }
    out.sort();
    out
}

// The same for every way it's turned
fn form_of(list) {
    let best = ();
    for way in 0..24 {
        let s = settled(turned(list, way));
        if best == () { best = s; continue; }
        for i in 0..s.len() { if s[i] != best[i] { if s[i] < best[i] { best = s; } break; } }
    }
    best
}

fn mirrored(list) { let out = []; for p in list { out.push([-p[0], p[1], p[2]]); } out }

// How well its blocks can be seen from the corner: 0 when one of them can't
fn clear(list) {
    let sum = 0;
    for p in list {
        let open = 0;
        for w in [[1, 0, 0], [0, 1, 0], [0, 0, 1]] { if !list.contains([p[0] + w[0], p[1] + w[1], p[2] + w[2]]) { open += 1; } }
        for k in 1..5 { if list.contains([p[0] + k, p[1] + k, p[2] + k]) { open = 0; } }
        // (Blocks a step nearer cover parts of it)
        for w in [[1, 1, 0], [1, 0, 1], [0, 1, 1]] { if list.contains([p[0] + w[0], p[1] + w[1], p[2] + w[2]]) { open -= 1; } }
        if open <= 0 { return 0; }
        sum += open;
    }
    sum
}

// A way to turn it so everything shows, other than the ways already used
fn shown(list, not) {
    let best = ();
    let most = 0;
    for w in shuffled([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23]) {
        let t = turned(list, w);
        if not != () && settled(t) == not { continue; }
        let c = clear(t);
        if c > most { most = c; best = t; if c >= list.len() * 2 - 1 { break; } }
    }
    best
}

fn ask(hard, at) {
    let many = [4, 5, 6][hard] + (if at > [1, 4, 5][hard] { 1 } else { 0 });
    for tries in 0..60 {
        let first = grown(many);
        let form = form_of(first);
        let other = mirrored(first);
        // (A figure that is its own mirror image would have two right answers)
        if form_of(other) == form { continue; }
        let top = shown(first, ());
        if top == () { continue; }
        let same = shown(first, settled(top));
        let flip = shown(other, ());
        if same == () || flip == () { continue; }
        let options = [same, flip];
        let forms = [form, form_of(flip)];
        // Two more with a block somewhere else, or on medium and hard, another mirror image
        for more in 0..40 {
            if options.len() == 4 { break; }
            let l = first;
            l.remove(random(l.len()));
            let from = pick(l);
            let w = pick([[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]]);
            let to = [from[0] + w[0], from[1] + w[1], from[2] + w[2]];
            if l.contains(to) { continue; }
            l.push(to);
            if !joined(l) { continue; }
            let f = form_of(l);
            if forms.contains(f) { continue; }
            let s = shown(l, ());
            if s == () { continue; }
            forms.push(f); options.push(s);
        }
        if options.len() < 4 { continue; }
        let order = shuffled([0, 1, 2, 3]);
        let list = [];
        for i in order { list.push(options[i]); }
        let mirror = order.index_of(1);
        return #{ top: top, options: list, answer: order.index_of(0), mirror: mirror, why: "Picture " + (mirror + 1) + " is its mirror image. The other two have a block out of place.", key: "" + settled(top) };
    }
    throw "No figure could be made";
}

fn joined(list) {
    let seen = [list[0]];
    let i = 0;
    while i < seen.len() { let p = seen[i]; for w in [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]] { let q = [p[0] + w[0], p[1] + w[1], p[2] + w[2]]; if list.contains(q) && !seen.contains(q) { seen.push(q); } } i += 1; }
    seen.len() == list.len()
}

fn name_of(list, i) { "Figure " + (i + 1) }
fn tell(q) { "Which figure is the same as the one at the top, only turned?" }

// Draws a figure with its middle at a place on the board
fn figure(list, x, y, size, color) {
    let mid = [0.0, 0.0, 0.0];
    for p in list { for k in 0..3 { mid[k] += p[k] * 1.0 / list.len(); } }
    // (Its middle on the screen, rather than in space)
    let at = place((x - 0.5) * 10.0, (0.75 - y) * 10.0);
    for p in list { solid_block(#{ x: at[0] + (p[0] - mid[0]) * size, y: at[1] + (p[1] - mid[1]) * size, z: at[2] + (p[2] - mid[2]) * size, w: size * 0.97, h: size * 0.97, d: size * 0.97, round: size * 0.07, color: color }); }
}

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
    figure(q.top, 0.5, 0.355, 0.86, "block");
    let b = boxes();
    this.cards3();
    for i in 0..4 { figure(q.options[i], b[i][0] + b[i][2] / 2, b[i][1] + b[i][3] / 2, 0.6, if this.picked < 0 { "block2" } else if i == q.answer { "right" } else if i == this.picked { "wrong" } else { "block2" }); }
}

// The boxes are only outlines here, since flat things are drawn over the blocks
fn cards3() {
    let b = boxes();
    rect(0.2, 0.125, 0.6, 0.46, 0.05, "glassy");
    for i in 0..4 { let c = b[i]; ring_box(c, if this.picked >= 0 && i == this.q.answer { "right" } else if i == this.picked { "wrong" } else { "edge" }); text("" + (i + 1), c[0] + 0.04, c[1] + 0.045, 0.045, "light"); }
    this.host(0.045, 1.355, 0.12, if this.picked < 0 { "" } else if this.picked == this.q.answer { "joy" } else { "sad" });
    if this.picked >= 0 && this.picked != this.q.answer { this.lines(this.q.why, 1.303); rect(0.28, 1.363, 0.44, 0.105, 0.045, "button"); text(if this.at > 8 { "Finish" } else { "Next" }, 0.5, 1.417, 0.052, "light"); }
    else if this.picked >= 0 { rect(0.3, 1.33, 0.4, 0.1, 0.05, "right"); text("Right!", 0.5, 1.383, 0.056, "light"); }
    else {
        sign("petal", 0.168, 1.35, 0.05, 0.07, "shade", -90);
        rect(0.205, 1.335, 0.765, 0.1, 0.045, "shade");
        text("Which one is the same, only turned?", 0.5875, 1.387, 0.0388, "light");
    }
}

fn ring_box(c, color) { line(c[0] + 0.03, c[1], c[0] + c[2] - 0.03, c[1], 0.01, color); line(c[0] + 0.03, c[1] + c[3], c[0] + c[2] - 0.03, c[1] + c[3], 0.01, color); line(c[0], c[1] + 0.03, c[0], c[1] + c[3] - 0.03, 0.01, color); line(c[0] + c[2], c[1] + 0.03, c[0] + c[2], c[1] + c[3] - 0.03, 0.01, color); line(c[0], c[1] + 0.03, c[0] + 0.03, c[1], 0.01, color); line(c[0] + c[2] - 0.03, c[1], c[0] + c[2], c[1] + 0.03, 0.01, color); line(c[0], c[1] + c[3] - 0.03, c[0] + 0.03, c[1] + c[3], 0.01, color); line(c[0] + c[2] - 0.03, c[1] + c[3], c[0] + c[2], c[1] + c[3] - 0.03, 0.01, color); }
