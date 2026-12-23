// Color Sort: pour goo between jars until each holds one color. Each of `jars` is its goo from the bottom, four at most.

fn start(puzzle) { #{ jars: puzzle.jars, picked: -1, pours: 0 } }

fn box(i) {
    let count = this.jars.len();
    let across = if count > 6 { (count + 1) / 2 } else { count };
    let row = i / across;
    let here = if row == 0 { across } else { count - across };
    let w = min(0.94 / across, 0.17);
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

fn draw() {
    let held = drag();
    for i in 0..this.jars.len() {
        let b = this.box(i);
        let x = b.x;
        let y = b.y - glide("jar" + i, if this.picked == i { 0.035 } else { 0.0 });
        if held != () && held.id == "" + i { x += held.dx; y += held.dy; }
        rect(x - 0.008, y, b.w + 0.016, b.h + 0.008, b.w * 0.3, "glass");
        for n in 0..this.jars[i].len() {
            let color = this.jars[i][n];
            let h = (b.h - 0.05) / 4;
            let g = min(grow("" + i + "-" + n + "-" + color), 1.0);
            let top = y + b.h - (n + g) * h;
            rect(x, top, b.w, h * 1.02 * g, if n == 0 { b.w * 0.24 } else { 0.008 }, "goo" + (color + 1));
            // A letter, for telling colors apart without seeing them
            text(color_name(color).sub_string(0, 1), x + b.w / 2, top + h * 0.52, min(h * 0.5, b.w * 0.6) * g, "#00000088");
        }
        frame(x - 0.008, y, b.w + 0.016, b.h + 0.008, b.w * 0.3, 0.008, if this.is_done(i) { "good" } else if this.picked == i { "pickd" } else { "ink" });
    }
}
