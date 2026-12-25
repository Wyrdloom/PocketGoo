// Quick Tap: tap the numbers in order. `numbers` is when each goo's turn comes, from 1, and `next` whose turn it is now.
// What a goo shows depends on the level's `rule`: "down" counts down, "teams" has two teams that take turns, and in "move"
// two goos trade places after every tap. `flow` is how many quick taps in a row, and `hot` the time left to go on with it.
// `idle` is how long the next one has been looked for.

fn start(puzzle) {
    let list = [];
    for n in 1..level().rows * level().cols + 1 { list.push(n); }
    #{ numbers: shuffled(list), next: 1, wrong: 0, miss: (), flash: 0.0, flow: 0, best: 0, hot: 0.0, idle: 0.0 }
}

// How soon the next tap has to come to keep a flow going: longer where there's more to look through
fn flow_time() { 0.7 + level().rows * level().cols * 0.05 }
// After a while, the one to find gives a hop every few seconds
fn hop() { let t = (this.idle ?? 0.0) - 8.0; if t < 0.0 || t % 3.0 > 0.8 { 0.0 } else { sin(t % 3.0 / 0.8 * 3.14159) } }

fn rule() { level().rule ?? "" }
fn shown(n) { switch rule() { "down" => level().rows * level().cols + 1 - n, "teams" => (n + 1) / 2, _ => n } }

fn on_tap(row, col) {
    let i = row * level().cols + col;
    let n = this.numbers[i];
    if n == this.next {
        this.next += 1;
        this.flow = if (this.hot ?? 0.0) > 0.0 { this.flow + 1 } else { 1 };
        this.best = max(this.best ?? 0, this.flow);
        this.hot = flow_time(); this.idle = 0.0;
        let c = cell(row, col);
        burst(c.x + c.w / 2, c.y + c.h / 2, "goo" + ((n * 7) % 5 + 1), 7 + min(this.flow, 12) * 2);
        // (The notes climb as long as it flows)
        sound("tap" + min(this.flow, 8));
        if this.flow % 5 == 0 { rise("" + this.flow + " in a flow!", limit(c.x + c.w / 2, 0.25, 0.75), max(c.y, 0.1), 0.075, "#ffffff"); }
        if rule() == "move" { this.trade(); }
        return true;
    }
    if n < this.next { return false; }
    this.wrong += 1;
    this.flow = 0;
    this.hot = 0.0;
    this.miss = i;
    this.flash = 0.35;
    shake(0.4);
    sound("wrong");
    true
}

// Two that are still to come trade places, but never the next one, so your eyes can rest on it
fn trade() {
    let left = [];
    for i in 0..this.numbers.len() { if this.numbers[i] > this.next { left.push(i); } }
    if left.len() < 2 { return; }
    left = shuffled(left);
    let was = this.numbers[left[0]];
    this.numbers[left[0]] = this.numbers[left[1]];
    this.numbers[left[1]] = was;
}

fn on_frame(seconds) {
    if demo() { this.demo_frame(seconds); }
    if this.hot > 0.0 { this.hot -= seconds; }
    if this.flash > 0.0 { this.flash -= seconds; if this.flash <= 0.0 { this.miss = (); } }
    this.idle = (this.idle ?? 0.0) + seconds;
    this.next <= this.numbers.len() || this.hot > 0.0 || this.flash > 0.0 || demo()
}

fn finished() {
    if this.next <= this.numbers.len() || demo() { return false; }
    #{ won: true, text: "Done! Your longest flow was " + this.best + (if this.wrong == 0 { ", with no wrong taps." } else { "." }) }
}

fn status() {
    if this.next > this.numbers.len() { return ""; }
    "Next: " + shown(this.next) + (if rule() == "teams" { if this.next % 2 == 1 { " with two eyes" } else { " with one eye" } } else { "" }) + (if this.wrong > 0 { ". Wrong taps: " + this.wrong } else { "" })
}

fn describe(row, col) {
    let n = this.numbers[row * level().cols + col];
    "" + shown(n) + (if rule() == "teams" { if n % 2 == 1 { ", two eyes" } else { ", one eye" } } else { "" }) + if n < this.next { ", done" } else { "" }
}

fn draw() {
    let colors = ["goo1", "goo2", "goo3", "goo4", "goo5"];
    let teams = rule() == "teams";
    // A cushioned place for each, so found ones leave a gap in the rows
    for i in 0..this.numbers.len() { let c = cell(i / level().cols, i % level().cols); dent(c.x + c.w * 0.03, c.y + c.h * 0.03, c.w * 0.94, c.h * 0.94, c.w * 0.24, "place"); }
    for i in 0..this.numbers.len() {
        let c = cell(i / level().cols, i % level().cols);
        let n = this.numbers[i];
        let x = glide("x" + n, c.x);
        let y = glide("y" + n, c.y) - if n == this.next && !demo() { this.hop() * c.h * 0.14 } else { 0.0 };
        let done = n < this.next;
        // A goo wearing each number, squashed flat into a puddle once it's found.
        let flat = glide("flat" + n, if done { 1.0 } else { 0.0 });
        if flat > 0.5 { pool(x + c.w * 0.14, y + c.h * 0.16, c.w * 0.72, c.h * 0.68, c.w * 0.3, "done"); } else {
            goo(#{ name: "n" + n, x: x + c.w * 0.04, y: y + c.h * (0.04 + flat * 0.4), w: c.w * 0.92, h: c.h * (0.92 - flat * 0.8), color: if this.miss == i { "wrong" } else if teams { colors[if n % 2 == 1 { 1 } else { 4 }] } else { colors[(n * 7) % 5] }, eyes: if teams && n % 2 == 0 { "one" } else { "round" }, mood: if this.miss == i { "surprised" } else { "happy" }, face: 0.58, loose: 0.6, clear: 0.3 });
        }
        let low = 0.14 * (1.0 - min(flat, 1.0));
        text(shown(n), x + c.w / 2, y + c.h * (0.52 + low), c.h * (0.46 - low * 0.3), if done { "faint" } else { "ink" });
    }
    if demo() { this.demo_marks(); }
}

/* ---- A demo ---- */
fn demo_tour() { [0, 5, 4, 3, 2] }
fn demo_frame(seconds) {
    if this.demo_waits(seconds) { return; }
    if this.next > this.numbers.len() { this.demo_ends("Done! A flow of " + this.best); return; }
    let i = this.numbers.index_of(this.next);
    if this.auto.aim != i { this.demo_aims(i, 0.35 + random() * 0.3); return; }
    this.on_tap(i / level().cols, i % level().cols);
    this.demo_aims((), 0.15);
}
// What it's about to press, and how it went
fn demo_marks() {
    let i = if this.auto == () { () } else { this.auto.aim };
    if i != () { let c = cell(i / level().cols, i % level().cols); this.demo_ring(c.x + c.w * 0.04, c.y + c.h * 0.04, c.w * 0.92, c.h * 0.92, c.w * 0.24); }
    this.demo_banner(0.44);
}
