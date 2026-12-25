// Color Sort: pour goo between jars until each holds one color. Each of `jars` is its goo from the bottom, four at most.
// Where the goo is asleep, `hidden` is how much at the bottom of each jar hasn't been seen yet. It wakes up once it's on top.

fn start(puzzle) {
    let hidden = [];
    if level().asleep == true { for jar in puzzle.jars { hidden.push(max(jar.len() - 1, 0)); } }
    #{ jars: puzzle.jars, picked: -1, pours: 0, hidden: hidden }
}

// How much of a jar is still asleep
fn asleep(i) { let all = this.hidden ?? []; if i < all.len() { all[i] } else { 0 } }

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
    for n in 0..this.jars[i].len() { let at = this.jars[i].len() - 1 - n; says += (if n == 0 { "" } else { ", " }) + (if at < this.asleep(i) { "asleep" } else { color_name(this.jars[i][at]) }); }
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
    while a.len() > this.asleep(from) && a[a.len() - 1] == color && b.len() < 4 { b.push(a.pop()); moved += 1; }
    if moved == 0 { return false; }
    this.jars[from] = a;
    this.jars[to] = b;
    this.pours += 1;
    this.picked = -1;
    if a.len() > 0 && a.len() <= this.asleep(from) {
        this.hidden[from] = a.len() - 1;
        let box = this.box(from); burst(box.x + box.w / 2, box.y + box.h * (1.0 - a.len() * 0.25), "goo" + (a[a.len() - 1] + 1), 12);
    }
    // (Four alike wake up even if some of them never saw the top)
    if this.asleep(to) > 0 && b.len() == 4 && b.filter(|goo| goo == color).len() == 4 { this.hidden[to] = 0; }
    if this.is_done(to) { let box = this.box(to); burst(box.x + box.w / 2, box.y + 0.04, "goo" + (color + 1), 18); }
    sound(if this.is_done(to) { "done" } else { "pour" });
    true
}

fn is_done(i) { let jar = this.jars[i]; jar.len() == 4 && this.asleep(i) == 0 && jar[0] == jar[1] && jar[1] == jar[2] && jar[2] == jar[3] }

fn on_spot(id) {
    let i = parse_int(id);
    if this.picked >= 0 && this.pour(this.picked, i) { return true; }
    this.picked = if this.picked == i || this.jars[i].len() == 0 { -1 } else { i };
    if this.picked >= 0 { sound("pick"); }
    "keep"
}

fn on_drop(id, over) { over != "" && this.pour(parse_int(id), parse_int(over)) }

fn on_frame(seconds) { if !demo() { return false; } this.demo_frame(seconds); true }

fn finished() { !demo() && this.sorted() }

fn sorted() {
    for i in 0..this.jars.len() { if this.jars[i].len() > 0 && !this.is_done(i) { return false; } }
    true
}

fn status() { "Pours: " + this.pours }

fn rect_light(x, y, w, h) {
    frame(x + w * 0.13, y + 0.03, w * 0.07, h * 0.72, w * 0.035, 0, "#ffffff80");
    frame(x + w * 0.13, y + 0.045 + h * 0.72, w * 0.07, h * 0.06, w * 0.035, 0, "#ffffff80");
}

// A face on a jarful of goo, that blinks and looks about
fn face(x, y, w, i) {
    let shut = max(0.08, min(1.0, (1.0 - abs(wave(0.8, i * 1.9))) * 22.0));
    let look = wave(0.45, i * 2.3) * w * 0.035;
    for side in [-1, 1] {
        let at = x + side * w * 0.2;
        let tall = w * 0.3 * shut;
        plain_oval(at - w * 0.135, y - tall / 2, w * 0.27, tall, "#ffffff");
        if shut > 0.4 {
            plain_oval(at - w * 0.075 + look, y - w * 0.075, w * 0.15, w * 0.15 * shut, "ink");
            plain_oval(at - w * 0.045 + look, y - w * 0.06, w * 0.05, w * 0.05, "#ffffff");
        } else { line(at - w * 0.12, y, at + w * 0.12, y, w * 0.03, "ink"); }
        plain_oval(x + side * w * 0.33 - w * 0.07, y + w * 0.17, w * 0.14, w * 0.09, "#ff8fa366");
    }
    // Its smile
    let from = ();
    for k in 0..7 {
        let a = (k - 3) / 3.0;
        let to = [x + a * w * 0.15, y + w * 0.31 - a * a * w * 0.09];
        if from != () { line(from[0], from[1], to[0], to[1], w * 0.035, "ink"); }
        from = to;
    }
}

fn draw() {
    let held = drag();
    // The shelves the jars stand on
    let count = this.jars.len();
    for i in 0..count {
        let b = this.box(i);
        if i > 0 && this.box(i - 1).y == b.y { continue; }
        let y = b.y + b.h + 0.004;
        // The wall behind them is set back, so the glass stands out from it
        dent(0.03, b.y - 0.05, 0.94, b.h + 0.06, 0.05, "alcove");
        for x in [0.13, 0.82] { rect(x, y + 0.02, 0.05, 0.075, 0.015, "bracket"); }
        rect(0.015, y, 0.97, 0.042, 0.014, "shelf");
        plain_rect(0.03, y + 0.007, 0.94, 0.006, 0.003, "#ffffff40");
    }
    for i in 0..count {
        let b = this.box(i);
        if held == () || held.id != "" + i { plain_oval(b.x - b.w * 0.06, b.y + b.h - 0.002, b.w * 1.12, 0.022, "#3a2d3f38"); }
    }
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
            // (Goo that's asleep is all one gray)
            let color = if n < this.asleep(i) { -1 } else { this.jars[i][n] };
            let g = (if color < 0 { 1.0 } else { min(grow("" + i + "-" + n + "-" + color), 1.0) }) * h;
            if runs.len() > 0 && runs[runs.len() - 1].color == color { runs[runs.len() - 1].high += g; } else { runs.push(#{ color: color, from: up, high: g }); }
            up += g;
        }
        // The top of the goo never quite settles, and slops about as you lift the jar
        if runs.len() > 0 { runs[runs.len() - 1].high += h * (0.03 * wave(1.5, i * 1.3) + 0.12 * changed("lift" + i, this.picked == i) * wave(9.0, i)); }
        for n in 0..runs.len() {
            let run = runs[n];
            let under = if n == 0 { 0.0 } else { h * 0.16 };
            if run.high > 0.01 { pool(x + 0.004, y + b.h - 0.004 - run.from - run.high, b.w - 0.008, run.high + under, b.w * (if n == 0 { 0.26 } else { 0.12 }), if run.color < 0 { "asleep" } else { "goo" + (run.color + 1) }); }
        }
        // A bubble or two wandering up and down in it
        for n in 0..runs.len() {
            let run = runs[n];
            let s = b.w * 0.09;
            let k = 0.5 + 0.36 * wave(0.7, i * 1.7 + n * 2.3);
            if run.high > s * 2.0 { ring(x + b.w * (0.76 + 0.04 * wave(1.9, i + n)), y + b.h - run.from - run.high * k - s / 2, s, s, s * 0.16, "#ffffffb0"); }
        }
        // A sorted jar's goo wakes up, happy, under a cork
        let done = this.is_done(i);
        if done {
            let pop = min(grow("cork" + i), 1.0);
            face(x + b.w / 2, y + b.h * 0.36, b.w * pop, i);
            rect(x + b.w * 0.2, y - 0.03 - (1.0 - pop) * 0.09, b.w * 0.6, 0.046, 0.012, "cork");
            plain_rect(x + b.w * 0.27, y - 0.02 - (1.0 - pop) * 0.09, b.w * 0.46, 0.005, 0.002, "#ffffff50");
        }
        for n in 0..filled {
            let color = this.jars[i][n];
            let g = min(grow("" + i + "-" + n + "-" + color), 1.0);
            if n < this.asleep(i) { text("?", x + b.w / 2, y + b.h - (n + 0.5) * h, min(h * 0.5, b.w * 0.6), "#ffffffd0"); continue; }
            // (A sorted jar's goo has a face, so it wears one letter)
            if done && n > 1 { continue; }
            // A letter, for telling colors apart without seeing them
            text(color_name(color).sub_string(0, 1), x + b.w / 2, y + b.h - (n + g * 0.5) * h, min(h * 0.5, b.w * 0.6) * g, "#00000099");
        }
        // The goo on top peeks out over itself, and looks at whatever jar you pick up
        if runs.len() > 0 && !done {
            let top = runs[runs.len() - 1];
            let y = y + b.h - top.from - top.high + b.w * 0.02;
            let shut = max(0.1, min(1.0, (1.0 - abs(wave(0.7, i * 1.9))) * 22.0));
            let look = if this.picked >= 0 && this.picked != i { let far = this.box(this.picked).x - b.x; if abs(far) < 0.01 { 0.0 } else if far > 0.0 { 1.0 } else { -1.0 } } else { wave(0.4, i * 2.3) * 0.8 };
            for side in [-1, 1] {
                let at = x + b.w / 2 + side * b.w * 0.17;
                let r = b.w * 0.145;
                plain_oval(at - r * 1.14, y - r * 1.14, r * 2.28, r * 2.28, mix("goo" + (top.color + 1), "#ffffff", 0.18));
                if shut < 0.4 { line(at - r * 0.7, y, at + r * 0.7, y, r * 0.24, "ink"); continue; }
                plain_oval(at - r * 0.86, y - r * 0.86 * shut, r * 1.72, r * 1.72 * shut, "#ffffff");
                plain_oval(at - r * 0.45 + look * r * 0.34, y - r * 0.45 * shut, r * 0.9, r * 0.9 * shut, "ink");
                plain_oval(at - r * 0.28 + look * r * 0.34, y - r * 0.36 * shut, r * 0.32, r * 0.32, "#ffffff");
            }
        }
        frame(x - 0.008, y, b.w + 0.016, b.h + 0.008, b.w * 0.3, 0.012, if this.is_done(i) { "good" } else if this.picked == i { "pickd" } else { "#ffffffd0" });
        // Light on the glass
        rect_light(x, y, b.w, b.h);
    }
    this.demo_banner(0.57);
}

/* ---- A demo: it pours by the way out that came with the jars ---- */
fn demo_tour() { [0, 4, 2, 5, 3] }
fn demo_frame(seconds) {
    if this.demo_waits(seconds) { return; }
    if this.sorted() { this.demo_ends("All sorted in " + this.pours + " pours!"); return; }
    let way = puzzle().solution;
    let step = way[this.auto.step ?? 0];
    if this.picked < 0 { this.on_spot("" + step[0]); this.auto.wait = 0.6; return; }
    let color = this.jars[step[0]][this.jars[step[0]].len() - 1];
    this.on_spot("" + step[1]);
    // (Goo of the same color that only now woke up goes along)
    let left = this.jars[step[0]];
    if left.len() == 0 || left[left.len() - 1] != color || this.jars[step[1]].len() == 4 { this.auto.step = (this.auto.step ?? 0) + 1; }
    this.auto.wait = 0.5;
}
