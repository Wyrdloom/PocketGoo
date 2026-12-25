// Pattern Grid. `q.cells` are the nine figures, and `q.rules` how each part of them changes.

/* ---- Ten questions, as every quiz has them. ask() makes `q`, with its `options`, the `answer` among them, and `why` ---- */

fn start(puzzle) { quiz_start() }
fn spots() { this.quiz_spots() }
fn on_key(key) { this.quiz_key(key) }
fn on_spot(id) { this.quiz_spot(id) }
fn on_frame(seconds) { this.quiz_frame(seconds) }
fn next_press() { this.quiz_demo() }
fn finished() { this.quiz_end() }
fn status() { this.quiz_status() }

fn quiz_boxes() { [[0.05, 0.86, 0.29, 0.185], [0.355, 0.86, 0.29, 0.185], [0.66, 0.86, 0.29, 0.185], [0.05, 1.06, 0.29, 0.185], [0.355, 1.06, 0.29, 0.185], [0.66, 1.06, 0.29, 0.185]] }

// The goo that asks, with glasses. It watches the question, and minds how you do
fn host(x, y, s, mood) {
    goo(#{ name: "host", x: x, y: y, size: s, color: "#ffa04d", mood: mood, look_x: 0.5, look_y: 0.5, loose: 0.5 });
    // Its glasses
    for e in [0.33, 0.67] { ring(x + s * (e - 0.17), y + s * 0.22, s * 0.34, s * 0.34, s * 0.035, "#4a2d7a"); }
    line(x + s * 0.485, y + s * 0.37, x + s * 0.515, y + s * 0.37, s * 0.035, "#4a2d7a");
}

/* ---- The patterns. A figure is #{ shape, shade, n, size }, each from 0 to 2 or, for n, from 1 to 5 ---- */

fn rules(hard, at) {
    // Each part changes along the rows, down the columns, or has one of each in every row and column
    let parts = shuffled(["shape", "shade", "n", "size"]);
    let many = 1 + hard + (if at > [4, 4, 7][hard] { 1 } else { 0 });
    let all = [];
    for i in 0..many { all.push(#{ part: parts[i], kind: if parts[i] == "n" && hard > 0 && random(2) == 0 { "add" } else if hard == 0 { pick(["row", "row", "column"]) } else { pick(["row", "column", "each"]) }, up: random(2) == 0, turn: 1 + random(2), first: random(3) }); }
    all
}

fn ask(hard, at) {
    let rules = rules(hard, at);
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
    #{ cells: cells, shapes: shapes, options: options, answer: answer, why: why, nudge: if rules.len() > 1 { "One rule of " + rules.len() + ": " + told(rules[0]) } else if rules[0].kind == "column" { "Look down the columns." } else { "Look along the rows." }, show: 0.9 + 0.9 * rules.len(), key: key, rules: rules }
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

fn quiz_name(f, i) { "Picture " + (i + 1) + ": " + f.n + " " + ["small", "medium", "large"][f.size] + " " + ["pale", "medium blue", "dark"][f.shade] + ", shape " + (f.shape + 1) }
fn quiz_says(q) { "Which picture belongs in the last square?" }

fn figure(f, shapes, x, y, w) {
    let places = switch f.n { 1 => [[0.0, 0.0]], 2 => [[-0.23, 0.0], [0.23, 0.0]], 3 => [[0.0, -0.21], [-0.23, 0.2], [0.23, 0.2]], _ => [[-0.23, -0.22], [0.23, -0.22], [-0.23, 0.22], [0.23, 0.22]] };
    let s = w * (if f.n == 1 { [0.32, 0.5, 0.76][f.size] } else { [0.2, 0.3, 0.42][f.size] });
    for p in places { sign(shapes[f.shape], x + p[0] * w - s / 2, y + p[1] * w - s / 2, s, s, ["pale", "mid", "deep"][f.shade]); }
}

fn draw() {
    if this.quiz_top() { return; }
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
    // Once it's answered, each rule is followed along the rows or down the columns
    if this.picked >= 0 {
        let step = (this.quiz_shown() / 0.3).to_int();
        if step < q.rules.len() * 3 {
            let k = step % 3; let down = q.rules[step / 3].kind == "column";
            if down { frame(0.153 + k * 0.2295, 0.128, 0.235, 0.694, 0.03, 0.014, "star"); } else { frame(0.153, 0.128 + k * 0.2295, 0.694, 0.235, 0.03, 0.014, "star"); }
        }
    }
    this.quiz_cards();
    this.quiz_host("Which one belongs in the last square?");
    let b = quiz_boxes();
    for i in 0..q.options.len() { figure(q.options[i], q.shapes, b[i][0] + b[i][2] / 2, b[i][1] + b[i][3] / 2, 0.158); }
    this.quiz_outs();
}

// On a phone held sideways: the board, then the rest beside it
fn sideways() { this.quiz_sideways([0.135, 0.11, 0.73, 0.73]) }
