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
        rect(c.x + c.w * 0.04, c.y + c.h * 0.04, c.w * 0.92, c.h * 0.92, c.w * 0.16, if done { "done" } else if this.miss == i { "wrong" } else { colors[(n * 7) % 5] });
        text(n, c.x + c.w / 2, c.y + c.h * 0.52, c.h * 0.46, if done { "faint" } else { "ink" });
    }
}
