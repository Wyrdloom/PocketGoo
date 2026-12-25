// Turned Around. Figures are lists of blocks. `q.top` is the one to look for among `q.options`, or its mirror image when
// `q.flips` says so. `q.spin` is how it turns to be the answer: around which way, and how far.

/* ---- Ten questions, as every quiz has them. ask() makes `q`, with its `options`, the `answer` among them, and `why` ---- */

fn start(puzzle) { quiz_start() }
// On a phone held sideways: the four to choose from, and beside them how it goes, the one to look for, and the question
fn beside() { [[0.04, 0.61, 0.92, 0.645], [0.02, 0.02, 0.96, 0.085], [0.02, 0.112, 0.96, 0.48], [0.02, 1.258, 0.96, 0.225]] }
fn sideways() { if this.done { () } else { beside() } }
fn spots() { this.quiz_spots() }
fn on_key(key) { this.quiz_key(key) }
fn on_spot(id) { this.quiz_spot(id) }
fn on_frame(seconds) { this.quiz_frame(seconds) }
fn next_press() { this.quiz_demo() }
fn finished() { this.quiz_end() }
fn status() { this.quiz_status() }

fn quiz_boxes() { [[0.05, 0.62, 0.44, 0.305], [0.51, 0.62, 0.44, 0.305], [0.05, 0.94, 0.44, 0.305], [0.51, 0.94, 0.44, 0.305]] }

// The goo that asks, with a head that turns. It watches the question, and minds how you do
fn host(x, y, s, mood) {
    goo(#{ name: "host", x: x, y: y, size: s, color: "#5fce8e", turn: 16.0 * wave(0.8, 0.0), mood: mood, look_x: 0.5, look_y: 0.5, loose: 0.5 });
}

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

// Every way it can lie. Two figures are the same when one is among the other's
fn forms_of(list) { let all = #{}; for way in 0..24 { all["" + settled(turned(list, way))] = true; } all }
fn is_one_of(list, forms) { forms.contains("" + settled(list)) }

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
        if c > most { most = c; best = [t, w]; if c >= list.len() * 2 - 1 { break; } }
    }
    best
}

fn ask(hard, at) {
    let many = [4, 5, 6][hard] + (if at > [1, 4, 5][hard] { 1 } else { 0 });
    for tries in 0..60 {
        let first = grown(many);
        let form = forms_of(first);
        let other = mirrored(first);
        // (A figure that is its own mirror image would have two right answers)
        if is_one_of(other, form) { continue; }
        let top = shown(first, ());
        if top == () { continue; }
        let same = shown(first, settled(top[0]));
        let flip = shown(other, ());
        if same == () || flip == () { continue; }
        let options = [same[0], flip[0]];
        let forms = [form, forms_of(other)];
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
            let known = false;
            for f in forms { if is_one_of(l, f) { known = true; break; } }
            if known { continue; }
            let s = shown(l, ());
            if s == () { continue; }
            forms.push(forms_of(l)); options.push(s[0]);
        }
        if options.len() < 4 { continue; }
        let order = shuffled([0, 1, 2, 3]);
        let list = [];
        for i in order { list.push(options[i]); }
        // Every third one on medium and hard asks for the mirror image instead
        let flips = hard > 0 && at % 3 == 1;
        let one = order.index_of(0); let two = order.index_of(1);
        let from = turned([[1, 0, 0], [0, 1, 0], [0, 0, 1]], top[1]);
        let to = turned([[1, 0, 0], [0, 1, 0], [0, 0, 1]], if flips { flip[1] } else { same[1] });
        return #{
            top: top[0], options: list, answer: if flips { two } else { one }, flips: flips, spin: spin(from, to), over: from[0], show: if flips { 3.0 } else { 2.4 },
            why: if flips { "Picture " + (one + 1) + " is the same one, only turned." } else { "Picture " + (two + 1) + " is its mirror image." } + " The other two have a block out of place.",
            nudge: "Follow it from one end. At which bend do they part?", key: "" + flips + settled(top[0])
        };
    }
    throw "No figure could be made";
}

// The one turn that takes three directions to three others: [x, y, z] to turn around, and how far
fn spin(from, to) {
    let same = 0; let way = [0.0, 0.0, 0.0];
    for i in 0..3 {
        let a = from[i]; let b = to[i];
        same += a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
        way[0] += a[1] * b[2] - a[2] * b[1]; way[1] += a[2] * b[0] - a[0] * b[2]; way[2] += a[0] * b[1] - a[1] * b[0];
    }
    if same == 3 { return [0.0, 1.0, 0.0, 0.0]; }
    // (Half a turn has no side it goes to, so it's between any of them and where it ends)
    if same == -1 { for i in 0..3 { let sum = [0.0, 0.0, 0.0]; let any = false; for k in 0..3 { sum[k] += from[i][k] + to[i][k]; if sum[k] != 0.0 { any = true; } } if any { way = sum; break; } } }
    let long = sqrt(way[0] * way[0] + way[1] * way[1] + way[2] * way[2]);
    [way[0] / long, way[1] / long, way[2] / long, acos((same - 1) / 2.0)]
}

// The figure at the top on its way to being the answer, from 0 to 1. A mirror image goes through itself first
fn moving(q, part) {
    let s = q.spin; let out = [];
    let over = if q.flips { quiz_ease(min(part * 2.0, 1.0)) } else { 0.0 };
    let a = s[3] * quiz_ease(if q.flips { max(part * 2.0 - 1.0, 0.0) } else { part });
    for p in q.top {
        let v = [p[0] * 1.0, p[1] * 1.0, p[2] * 1.0];
        let m = q.over; let d = (v[0] * m[0] + v[1] * m[1] + v[2] * m[2]) * 2.0 * over;
        for k in 0..3 { v[k] -= d * m[k]; }
        let d = (v[0] * s[0] + v[1] * s[1] + v[2] * s[2]) * (1.0 - cos(a));
        out.push([
            v[0] * cos(a) + (s[1] * v[2] - s[2] * v[1]) * sin(a) + s[0] * d,
            v[1] * cos(a) + (s[2] * v[0] - s[0] * v[2]) * sin(a) + s[1] * d,
            v[2] * cos(a) + (s[0] * v[1] - s[1] * v[0]) * sin(a) + s[2] * d
        ]);
    }
    out
}

fn joined(list) {
    let seen = [list[0]];
    let i = 0;
    while i < seen.len() { let p = seen[i]; for w in [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]] { let q = [p[0] + w[0], p[1] + w[1], p[2] + w[2]]; if list.contains(q) && !seen.contains(q) { seen.push(q); } } i += 1; }
    seen.len() == list.len()
}

fn quiz_name(list, i) { "Figure " + (i + 1) }
fn quiz_says(q) { if q.flips == true { "Which figure is the mirror image of the one at the top?" } else { "Which figure is the same as the one at the top, only turned?" } }

// Draws a figure with its middle at a place on the board
fn figure(list, x, y, size, color) { figure(list, x, y, size, color, 0.07); }
fn figure(list, x, y, size, color, round) {
    let mid = [0.0, 0.0, 0.0];
    for p in list { for k in 0..3 { mid[k] += p[k] * 1.0 / list.len(); } }
    // (Its middle on the screen, rather than in space)
    // (With the parts side by side, where that part shows, and as large)
    let n = if y > 0.6 { 0 } else { 2 }; let part = shown_part(n);
    if part != () { let from = beside()[n]; let s = part[2] / from[2]; x = part[0] + (x - from[0]) * s; y = part[1] + (y - from[1]) * s; size *= s; }
    let at = place((x - 0.5) * 10.0, (0.75 - y) * 10.0);
    for p in list { solid_block(#{ x: at[0] + (p[0] - mid[0]) * size, y: at[1] + (p[1] - mid[1]) * size, z: at[2] + (p[2] - mid[2]) * size, w: size * 0.97, h: size * 0.97, d: size * 0.97, round: size * round, color: color }); }
}

fn draw() {
    if this.quiz_top() { return; }
    look();
    let q = this.q;
    // Once it's answered, it turns until it looks like the answer. (Its blocks are round on the way, since they can't lean)
    let part = if this.picked < 0 || q.spin == () { 0.0 } else { limit((this.quiz_shown() - 0.2) / (q.show - 1.0), 0.0, 1.0) };
    if part > 0.0 { figure(moving(q, part), 0.5, 0.355, 0.86, "block", if part < 1.0 { 0.07 + min(min(part, 1.0 - part) * 4.0, 1.0) * 0.36 } else { 0.07 }); } else { figure(q.top, 0.5, 0.355, 0.86, "block"); }
    let b = quiz_boxes();
    this.outlines();
    this.quiz_host(if q.flips == true { "Which one is its mirror image?" } else { "Which one is the same, only turned?" });
    for i in 0..4 { figure(q.options[i], b[i][0] + b[i][2] / 2, b[i][1] + b[i][3] / 2, 0.6, if this.picked < 0 { "block2" } else if i == q.answer { "right" } else if i == this.picked { "wrong" } else if this.quiz_is_out(i) { "soft" } else { "block2" }); }
}

// The boxes are only outlines here, since flat things are drawn over the blocks
fn outlines() {
    let b = quiz_boxes();
    rect(0.2, 0.125, 0.6, 0.46, 0.05, "glassy");
    if this.q.flips == true { badge("Mirror image", 0.3, 0.12, 0.4); }
    for i in 0..4 { let c = b[i]; ring_box(c, this.quiz_mark(i)); if this.quiz_is_out(i) && i != this.picked { sign("cross", c[0] + c[2] - 0.085, c[1] + 0.02, 0.065, 0.065, "wrong"); } text("" + (i + 1), c[0] + 0.04, c[1] + 0.045, 0.045, "light"); }
}

fn ring_box(c, color) { line(c[0] + 0.03, c[1], c[0] + c[2] - 0.03, c[1], 0.01, color); line(c[0] + 0.03, c[1] + c[3], c[0] + c[2] - 0.03, c[1] + c[3], 0.01, color); line(c[0], c[1] + 0.03, c[0], c[1] + c[3] - 0.03, 0.01, color); line(c[0] + c[2], c[1] + 0.03, c[0] + c[2], c[1] + c[3] - 0.03, 0.01, color); line(c[0], c[1] + 0.03, c[0] + 0.03, c[1], 0.01, color); line(c[0] + c[2] - 0.03, c[1], c[0] + c[2], c[1] + 0.03, 0.01, color); line(c[0], c[1] + c[3] - 0.03, c[0] + 0.03, c[1] + c[3], 0.01, color); line(c[0] + c[2] - 0.03, c[1] + c[3], c[0] + c[2], c[1] + c[3] - 0.03, 0.01, color); }
