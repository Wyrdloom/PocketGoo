// What Comes Next. `q.list` has the six numbers in line, and `q.kind` the rule they follow.

/* ---- Ten questions, as every quiz has them. ask() makes `q`, with its `options`, the `answer` among them, and `why` ---- */

fn start(puzzle) { quiz_start() }
fn spots() { this.quiz_spots() }
fn on_key(key) { this.quiz_key(key) }
fn on_spot(id) { this.quiz_spot(id) }
fn on_frame(seconds) { this.quiz_frame(seconds) }
fn finished() { this.quiz_end() }
fn status() { this.quiz_status() }

fn quiz_boxes() { [[0.05, 0.86, 0.44, 0.17], [0.51, 0.86, 0.44, 0.17], [0.05, 1.05, 0.44, 0.17], [0.51, 1.05, 0.44, 0.17]] }

// The goo that asks, with nothing on its head. It watches the question, and minds how you do
fn host(x, y, s, mood) {
    goo(#{ name: "host", x: x, y: y, size: s, color: "#e8574c", mood: mood, look_x: 0.5, look_y: 0.5, loose: 0.5 });
}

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

fn quiz_name(n, i) { "" + n }
fn quiz_says(q) { let said = ""; for n in q.list { said += n + ", "; } said + "and then?" }

fn draw() {
    if this.quiz_top() { return; }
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
    this.quiz_cards();
    this.quiz_host("Which number comes next?");
    let b = quiz_boxes();
    for i in 0..q.options.len() { text("" + q.options[i], b[i][0] + b[i][2] / 2, b[i][1] + b[i][3] / 2 + 0.004, 0.095, "ink"); }
}

fn size_for(words, s) { s * (if words.len() < 3 { 0.36 } else if words.len() == 3 { 0.31 } else { 0.25 }) }
