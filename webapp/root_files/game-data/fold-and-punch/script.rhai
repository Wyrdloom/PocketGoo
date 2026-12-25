// Fold and Punch. `q.steps` has where each of the 16 squares lies before and after each of `q.folds`, and `q.spots` the punches.

/* ---- Ten questions, as every quiz has them. ask() makes `q`, with its `options`, the `answer` among them, and `why` ---- */

fn start(puzzle) { quiz_start() }
fn spots() { this.quiz_spots() }
fn on_key(key) { this.quiz_key(key) }
fn on_spot(id) { this.quiz_spot(id) }
fn on_frame(seconds) { this.quiz_frame(seconds) }
fn next_press() { this.quiz_demo() }
fn finished() { this.quiz_end() }
fn status() { this.quiz_status() }

fn quiz_boxes() { [[0.095, 0.62, 0.375, 0.3], [0.53, 0.62, 0.375, 0.3], [0.095, 0.94, 0.375, 0.3], [0.53, 0.94, 0.375, 0.3]] }

// The goo that asks, with a paper hat. It watches the question, and minds how you do
fn host(x, y, s, mood) {
    goo(#{ name: "host", x: x, y: y, size: s, color: "#f58ab0", mood: mood, look_x: 0.5, look_y: 0.5, loose: 0.5 });
    // Its hat is folded from paper
    triangle(x + s * 0.2, y - s * 0.24, s * 0.6, s * 0.36, "paper");
    line(x + s * 0.5, y - s * 0.2, x + s * 0.5, y + s * 0.1, s * 0.02, "crease");
    rect(x + s * 0.12, y + s * 0.06, s * 0.76, s * 0.11, s * 0.03, "paper");
}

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
        return #{ steps: steps, folds: folds, spots: spots, options: options, answer: answer, why: "The punch went through " + counted(right.len(), "layer") + (if spots.len() > 1 { " in all" } else { "" }) + ". Open the last fold first.", nudge: "It went through " + counted(right.len(), "layer") + ". Open the last fold first.", show: 1.2 + 0.6 * many, key: "" + folds + spots };
    }
    throw "No sheet could be made";
}

fn has_twins(l) { for i in 0..l.len() { for k in 0..i { if l[i] == l[k] { return true; } } } false }
fn holes_of(lies, spots) { let out = []; for i in 0..16 { if spots.contains(lies[i]) { out.push([i / 4, i % 4]); } } out }
fn holes_key(l) { let n = []; for p in l { n.push(p[0] * 4 + p[1]); } n.sort(); "" + n }

fn quiz_name(l, i) { let said = "Sheet " + (i + 1) + ", holes at"; for p in l { said += " row " + (p[0] + 1) + " column " + (p[1] + 1) + ","; } said.sub_string(0, said.len() - 1) }
fn quiz_says(q) { let said = "The paper is folded "; for i in 0..q.folds.len() { said += (if i > 0 { ", then " } else { "" }) + q.folds[i].way; } said + ", and punched. What does it look like opened?" }

fn sheet(x, y, s) { rect(x, y, s, s, s * 0.03, "paper"); for k in 1..4 { line(x + s * k / 4, y + s * 0.02, x + s * k / 4, y + s * 0.98, s * 0.008, "crease"); line(x + s * 0.02, y + s * k / 4, x + s * 0.98, y + s * k / 4, s * 0.008, "crease"); } }
fn hole(x, y, u) { plain_oval(x - u * 0.29, y - u * 0.29, u * 0.58, u * 0.58, "rim"); plain_oval(x - u * 0.24, y - u * 0.24, u * 0.48, u * 0.48, "hole"); }

fn draw() {
    if this.quiz_top() { return; }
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
        // Once it's answered, the paper opens again fold by fold, and every hole gets its twin
        let open = this.picked >= 0 && this.quiz_shown() >= (many - i) * 0.6;
        if i == many || open { for k in 0..16 { if q.spots.contains(q.steps[many][k]) { let p = lies[k]; hole(x + (p[1] + 0.5) * u, y + (p[0] + 0.5) * u, u * (if i == many { 1.0 } else { grow("hole" + this.at + "-" + i) })); } } }
        if i < many && !open {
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
        }
    }
    this.quiz_cards();
    this.quiz_host("What does it look like opened?");
    let b = quiz_boxes();
    for i in 0..4 {
        let w = 0.255;
        let x = b[i][0] + (b[i][2] - w) / 2;
        let y = b[i][1] + (b[i][3] - w) / 2;
        sheet(x, y, w);
        for p in q.options[i] { hole(x + (p[1] + 0.5) * w / 4, y + (p[0] + 0.5) * w / 4, w / 4); }
    }
    this.quiz_outs();
}

// On a phone held sideways: the board, then the rest beside it
fn sideways() { this.quiz_sideways([0.03, 0.17, 0.94, 0.36]) }
