// Color Sort: pour goo between jars until each holds one color. Each of `jars` is its goo from the bottom, four at most.

fn start(puzzle) { #{ jars: puzzle.jars, picked: -1, pours: 0 } }

fn box(i) {
    let count = this.jars.len();
    let across = if count > 6 { (count + 1) / 2 } else { count };
    let row = i / across;
    let here = if row == 0 { across } else { count - across };
    let w = min(0.96 / across, 0.22);
    #{ x: 0.5 - here * w / 2 + (i % across) * w + w * 0.12, y: (if count > 6 { 0.1 } else { 0.35 }) + row * 0.58, w: w * 0.76, h: 0.46 }
}

fn spots() {
    let list = [];
    for i in 0..this.jars.len() { let b = this.box(i); list.push(#{ id: "" + i, x: b.x - b.w * 0.12, y: b.y - 0.04, w: b.w * 1.24, h: b.h + 0.06, label: "Jar " + (i + 1) + ": " + this.says(i), drag: this.jars[i].len() > 0 }); }
    list
}

fn says(i) {
    if this.jars[i].len() == 0 { return "empty"; }
    let says = "";
    for n in 0..this.jars[i].len() { says += (if n == 0 { "" } else { ", " }) + color_name(this.jars[i][this.jars[i].len() - 1 - n]); }
    says + (if this.picked == i { ", chosen" } else { "" })
}

fn color_name(color) { setting("names").split(" ")[color] }

fn pour(from, to) {
    let a = this.jars[from];
    let b = this.jars[to];
    if from == to || a.len() == 0 { return false; }
    let color = a[a.len() - 1];
    if b.len() > 0 && b[b.len() - 1] != color { return false; }
    let moved = 0;
    while a.len() > 0 && a[a.len() - 1] == color && b.len() < 4 { b.push(a.pop()); moved += 1; }
    if moved == 0 { return false; }
    this.jars[from] = a;
    this.jars[to] = b;
    this.pours += 1;
    this.picked = -1;
    if this.is_done(to) { let box = this.box(to); burst(box.x + box.w / 2, box.y + 0.04, "goo" + (color + 1), 18); }
    sound(if this.is_done(to) { "done" } else { "pour" });
    true
}

fn is_done(i) { let jar = this.jars[i]; jar.len() == 4 && jar[0] == jar[1] && jar[1] == jar[2] && jar[2] == jar[3] }

fn on_spot(id) {
    let i = parse_int(id);
    if this.picked >= 0 && this.pour(this.picked, i) { return true; }
    this.picked = if this.picked == i || this.jars[i].len() == 0 { -1 } else { i };
    if this.picked >= 0 { sound("pick"); }
    "keep"
}

fn on_drop(id, over) { over != "" && this.pour(parse_int(id), parse_int(over)) }

fn finished() {
    for i in 0..this.jars.len() { if this.jars[i].len() > 0 && !this.is_done(i) { return false; } }
    true
}

fn status() { "Pours: " + this.pours }

fn rect_light(x, y, w, h) {
    frame(x + w * 0.13, y + 0.03, w * 0.07, h * 0.72, w * 0.035, 0, "#ffffff80");
    frame(x + w * 0.13, y + 0.045 + h * 0.72, w * 0.07, h * 0.06, w * 0.035, 0, "#ffffff80");
}

fn draw() {
    let held = drag();
    for i in 0..this.jars.len() {
        let b = this.box(i);
        let x = b.x;
        let y = b.y - glide("jar" + i, if this.picked == i { 0.035 } else { 0.0 });
        if held != () && held.id == "" + i { x += held.dx; y += held.dy; }
        rect(x - 0.008, y, b.w + 0.016, b.h + 0.008, b.w * 0.3, "glass");
        let h = (b.h - 0.05) / 4;
        let filled = this.jars[i].len();
        // Goo of one color runs together. The lowest goes on last, so each lies on the one below.
        let runs = [];
        let up = 0.0;
        for n in 0..filled {
            let color = this.jars[i][n];
            let g = min(grow("" + i + "-" + n + "-" + color), 1.0) * h;
            if runs.len() > 0 && runs[runs.len() - 1].color == color { runs[runs.len() - 1].high += g; } else { runs.push(#{ color: color, from: up, high: g }); }
            up += g;
        }
        for n in 0..runs.len() {
            let run = runs[n];
            let under = if n == 0 { 0.0 } else { h * 0.16 };
            if run.high > 0.01 { pool(x + 0.004, y + b.h - 0.004 - run.from - run.high, b.w - 0.008, run.high + under, b.w * (if n == 0 { 0.26 } else { 0.12 }), "goo" + (run.color + 1)); }
        }
        for n in 0..filled {
            let color = this.jars[i][n];
            let g = min(grow("" + i + "-" + n + "-" + color), 1.0);
            // A letter, for telling colors apart without seeing them
            text(color_name(color).sub_string(0, 1), x + b.w / 2, y + b.h - (n + g * 0.5) * h, min(h * 0.5, b.w * 0.6) * g, "#00000099");
        }
        frame(x - 0.008, y, b.w + 0.016, b.h + 0.008, b.w * 0.3, 0.012, if this.is_done(i) { "good" } else if this.picked == i { "pickd" } else { "#ffffffd0" });
        // Light on the glass
        rect_light(x, y, b.w, b.h);
    }
}
