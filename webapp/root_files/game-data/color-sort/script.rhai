// Color Sort: pour goo between jars until each holds one color. Each of `jars` is its goo from the bottom, four at most.
// Where the goo is asleep, `hidden` is how much at the bottom of each jar hasn't been seen yet. It wakes up once it's on top.

fn start(puzzle) {
    let hidden = [];
    if level().asleep == true { for jar in puzzle.jars { hidden.push(max(jar.len() - 1, 0)); } }
    #{ jars: puzzle.jars, picked: -1, pours: 0, hidden: hidden, past: [], tip: (), seek: (), hints: 0 }
}

// How much of a jar is still asleep
fn asleep(i) { let all = this.hidden ?? []; if i < all.len() { all[i] } else { 0 } }

// Where a jar stands: on two shelves when there are many, or on one long shelf on a phone held sideways
fn box(i) { this.box_in(i, is_sideways()) }
fn box_in(i, long) {
    let count = this.jars.len();
    let two = count > 6 && !long;
    let across = if two { (count + 1) / 2 } else { count };
    let row = i / across;
    let here = if row == 0 { across } else { count - across };
    let w = min((if long { 0.92 } else { 0.96 }) / across, 0.22);
    #{ x: 0.5 - here * w / 2 + (i % across) * w + w * 0.12, y: (if two { 0.1 } else { 0.35 }) + row * 0.58, w: w * 0.76, h: 0.46 }
}

// On a phone held sideways: the shelves, and the buttons beside them
fn sideways() {
    let a = this.box_in(0, true); let top = a.y - 0.055;
    [[0.012, top, 0.976, a.y + a.h + 0.1 - top], [0.27, 1.31, 0.7, 0.08], [0.03, 1.285, 0.22, 0.125]]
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
    // (`past` is how to take pours back, and a game kept from before there were hints has none)
    if this.past != () { this.past.push([from, to, moved]); }
    this.tip = (); this.seek = ();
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
    if !this.sorted() && !demo() && (this.past ?? []).len() > 0 && this.pours_from(this.as_numbers()) == [] { this.tip = #{ says: "No pour gets you further. Undo, or press Hint." }; }
    true
}

/* ---- Hints. For the search, a jar is one number: its goo from the bottom up, as digits below 12 ---- */

fn as_numbers() { let all = []; for jar in this.jars { let v = 0; for goo in jar { v = v * 12 + goo + 1; } all.push(v); } all }
// Every pour that's any use from there, the best ones first, or true once it's all sorted. (Goo that's asleep is counted too)
fn pours_from(at) {
    let done = true;
    let good = []; let fair = []; let last = [];
    for i in 0..at.len() {
        let v = at[i];
        if v == 0 || (v % 1885 == 0 && v < 22621) { continue; }
        done = false;
        let color = v % 12; let run = 0; let rest = v;
        while rest % 12 == color { rest /= 12; run += 1; }
        let tried = rest == 0;
        for j in 0..at.len() {
            let w = at[j];
            if j == i || w >= 1728 || (w > 0 && w % 12 != color) || (w == 0 && tried) { continue; }
            let room = if w == 0 { 4 } else if w < 12 { 3 } else if w < 144 { 2 } else { 1 };
            let many = min(run, room);
            let to = at; to[i] = v; for k in 0..many { to[i] /= 12; w = w * 12 + color; } to[j] = w;
            if at[j] == 0 { tried = true; fair.push([[i, j], to]); } else if many == run { good.push([[i, j], to]); } else { last.push([[i, j], to]); }
        }
    }
    if done { true } else { good + fair + last }
}
// The first press looks for a pour that leads on, and the next one makes it. When there's none, it goes back to where there was
fn on_button(id) {
    if this.sorted() || this.seek != () { return false; }
    let tip = this.tip;
    if tip != () && tip.back != () { this.go_back(tip.back); return true; }
    if tip != () && tip.from != () { this.picked = -1; return this.pour(tip.from, tip.to); }
    this.hints = (this.hints ?? 0) + 1;
    this.tip = (); this.picked = -1;
    this.seek = #{ at: this.as_numbers(), back: 0, asked: 0 };
    "keep"
}
fn go_back(n) {
    for i in 0..n {
        let one = this.past.pop();
        for k in 0..one[2] { let goo = this.jars[one[1]].pop(); this.jars[one[0]].push(goo); }
    }
    this.pours = max(this.pours - n, 0); this.tip = (); this.picked = -1;
    sound("pick");
}
// A little of the looking each moment
fn seek_on() {
    let seek = this.seek;
    let found = this.search_deep("pours", "pours_from", seek.at, 24);
    seek.asked += 1;
    if found.left > 0 {
        this.seek = ();
        this.tip = if seek.back > 0 { #{ back: seek.back, says: "Nothing works from here. Hint again goes back " + counted(seek.back, "pour") + "." } } else { let step = found.steps[0][0]; #{ from: step[0], to: step[1], says: "This one next. Hint again pours it." } };
        sound("idea");
        return;
    }
    if !found.done && seek.asked < 120 { this.seek = seek; return; }
    // Not from here: was there a way a pour ago?
    let past = this.past ?? [];
    if seek.back >= past.len() { this.seek = (); this.tip = #{ says: "I don't see a way on. Try undoing a few pours." }; return; }
    let one = past[past.len() - 1 - seek.back];
    for k in 0..one[2] { let goo = seek.at[one[1]] % 12; seek.at[one[1]] /= 12; seek.at[one[0]] = seek.at[one[0]] * 12 + goo; }
    seek.back += 1; seek.asked = 0;
    this.seek = seek;
}
fn lit(id) { this.seek != () }

fn is_done(i) { let jar = this.jars[i]; jar.len() == 4 && this.asleep(i) == 0 && jar[0] == jar[1] && jar[1] == jar[2] && jar[2] == jar[3] }

fn on_spot(id) {
    let i = parse_int(id);
    if this.picked >= 0 && this.pour(this.picked, i) { return true; }
    this.picked = if this.picked == i || this.jars[i].len() == 0 { -1 } else { i };
    if this.picked >= 0 { sound("pick"); }
    "keep"
}

fn on_drop(id, over) { over != "" && this.pour(parse_int(id), parse_int(over)) }

fn on_frame(seconds) {
    if demo() { this.demo_frame(seconds); return true; }
    if this.seek == () { return false; }
    this.seek_on();
    true
}

fn finished() { if demo() || !this.sorted() { false } else { #{ won: true, text: "All sorted in " + counted(this.pours, "pour") + "!" + with_hints(this.hints) } } }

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
    // (The jar in your hand goes on last, over the rest)
    let order = []; for i in 0..count { if held == () || held.id != "" + i { order.push(i); } }
    if held != () { order.push(parse_int(held.id)); }
    for i in order {
        let b = this.box(i);
        let x = b.x;
        let y = b.y - glide("jar" + i, if this.picked == i { 0.035 } else { 0.0 });
        let lifted = held != () && held.id == "" + i;
        if lifted { x += held.dx; y += held.dy; carried(true); }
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
        if lifted { carried(false); }
    }
    // What a hint says, and the two jars it means
    if this.tip != () && this.tip.from != () {
        for part in [[this.tip.from, -90], [this.tip.to, 90]] {
            let b = this.box(part[0]); let g = 0.012 + 0.005 * wave(1.4, 0);
            frame(b.x - g, b.y - g, b.w + g * 2.0, b.h + g * 2.0, b.w * 0.34, 0.012, "hint");
            let y = b.y + b.h * 0.5 - 0.045 + wave(1.4, 0) * 0.012;
            plain_oval(b.x + b.w / 2 - 0.052, y - 0.007, 0.104, 0.104, "ink");
            sign("arrow", b.x + b.w / 2 - 0.035, y + 0.01, 0.07, 0.07, "hint", part[1]);
        }
    }
    let says = if this.seek != () { "Hm, let me think..." } else if this.tip != () { this.tip.says } else { "" };
    if says != "" { text(says, 0.62, 1.352, fits(says, 0.7, 0.042), "ink"); }
    this.demo_banner(0.57);
}

/* ---- A demo: it pours by the way out that came with the jars, and now and then tries another and takes it back ---- */
fn demo_tour() { [0, 4, 2, 5, 3] }
fn demo_frame(seconds) {
    if this.demo_waits(seconds) { return; }
    if this.sorted() { this.demo_ends("All sorted in " + counted(this.pours, "pour") + "!"); return; }
    // A pour that wasn't a good idea, after a look at it, goes back
    if this.auto.wrong != () {
        let hidden = this.auto.wrong;
        this.auto.wrong = ();
        this.go_back(1);
        this.hidden = hidden;
        this.auto.wait = this.demo_ponder(0.7);
        return;
    }
    let way = puzzle().solution;
    let step = way[this.auto.step ?? 0];
    if this.picked < 0 {
        this.auto.other = ();
        if (this.auto.step ?? 0) > 0 && this.demo_slips(0.2) {
            // Another pour that looks as if it could help
            let some = this.pours_from(this.as_numbers());
            if some != true { some = some.filter(|p| p[0] != step); if some.len() > 0 { this.auto.other = some[random(min(some.len(), 3))][0]; } }
        }
        this.on_spot("" + if this.auto.other != () { this.auto.other[0] } else { step[0] });
        this.auto.wait = this.demo_ponder(0.7);
        return;
    }
    if this.auto.other != () {
        let hidden = this.hidden; let pours = this.pours;
        this.on_spot("" + this.auto.other[1]);
        this.auto.other = ();
        if this.pours > pours { this.auto.wrong = hidden; this.auto.wait = this.demo_ponder(1.3); } else { this.picked = -1; }
        return;
    }
    let color = this.jars[step[0]][this.jars[step[0]].len() - 1];
    this.on_spot("" + step[1]);
    // (Goo of the same color that only now woke up goes along)
    let left = this.jars[step[0]];
    if left.len() == 0 || left[left.len() - 1] != color || this.jars[step[1]].len() == 4 { this.auto.step = (this.auto.step ?? 0) + 1; }
    this.auto.wait = this.demo_ponder(0.6);
}
