// Quick Tap: tap the numbers in order. `next` is the one wanted now.

fn start(puzzle) {
    let list = [];
    for n in 1..level().rows * level().cols + 1 { list.push(n); }
    #{ numbers: shuffled(list), next: 1, wrong: 0, miss: (), flash: 0.0 }
}

fn on_tap(row, col) {
    let i = row * level().cols + col;
    if this.numbers[i] == this.next {
        this.next += 1;
        let c = cell(row, col);
        burst(c.x + c.w / 2, c.y + c.h / 2, "goo" + ((this.numbers[i] * 7) % 5 + 1), 9);
        sound("tap");
        return true;
    }
    if this.numbers[i] < this.next { return false; }
    this.wrong += 1;
    this.miss = i;
    this.flash = 0.35;
    shake(0.4);
    sound("wrong");
    true
}

fn on_frame(seconds) {
    if this.flash <= 0.0 { return false; }
    this.flash -= seconds;
    if this.flash <= 0.0 { this.miss = (); }
    true
}

fn finished() { this.next > this.numbers.len() }

fn status() { if this.finished() { "" } else { "Next: " + this.next + (if this.wrong > 0 { ". Wrong taps: " + this.wrong } else { "" }) } }

fn describe(row, col) { let n = this.numbers[row * level().cols + col]; if n < this.next { "" + n + ", done" } else { "" + n } }

fn draw() {
    let colors = ["goo1", "goo2", "goo3", "goo4", "goo5"];
    for i in 0..this.numbers.len() {
        let c = cell(i / level().cols, i % level().cols);
        let n = this.numbers[i];
        let done = n < this.next;
        // A drop of goo for each number, which is squashed flat once it's found.
        let flat = glide("flat" + n, if done { 1.0 } else { 0.0 });
        dent(c.x + c.w * 0.05, c.y + c.h * 0.05, c.w * 0.9, c.h * 0.9, c.w * 0.2, "slot");
        if flat > 0.5 { pool(c.x + c.w * 0.14, c.y + c.h * 0.16, c.w * 0.72, c.h * 0.68, c.w * 0.3, "done"); } else {
            goo(#{ name: "n" + n, x: c.x + c.w * 0.04, y: c.y + c.h * (0.04 + flat * 0.4), w: c.w * 0.92, h: c.h * (0.92 - flat * 0.8), color: if this.miss == i { "wrong" } else { colors[(n * 7) % 5] }, mood: "none", foot: 0, loose: 0.6, clear: 0.4 });
        }
        text(n, c.x + c.w / 2, c.y + c.h * 0.52, c.h * 0.46, if done { "faint" } else { "ink" });
    }
}
