// Pairs: turn over two cards at a time and remember where they are. `cards` is what's on each, and `matched` those found.

fn start(puzzle) {
    let count = level().rows * level().cols;
    let faces = [];
    for name in setting("pictures").split(" ") { faces.push(name); }
    faces = shuffled(faces);
    faces.truncate(count / 2);
    #{ cards: shuffled(faces + faces), matched: [], open: [], turns: 0, wait: 0.0, turning: #{} }
}

fn flip(i, to) { this.turning["" + i] = #{ part: 0.0, to: to }; }

fn on_tap(row, col) {
    let i = row * level().cols + col;
    if this.matched.contains(i) || this.open.contains(i) { return false; }
    // A third card turns the last two back at once.
    if this.open.len() == 2 { this.close(); }
    this.open.push(i);
    this.flip(i, true);
    sound("turn");
    if this.open.len() == 2 {
        this.turns += 1;
        if this.cards[this.open[0]] == this.cards[this.open[1]] {
            this.matched += this.open;
            this.open = [];
            for n in [this.matched[this.matched.len() - 1], this.matched[this.matched.len() - 2]] { let c = cell(n / level().cols, n % level().cols); burst(c.x + c.w / 2, c.y + c.h / 2, "gold", 12); }
            sound("pair");
        } else { this.wait = 1.1; }
    }
    true
}

fn close() {
    for i in this.open { this.flip(i, false); }
    this.open = [];
    this.wait = 0.0;
}

fn on_frame(seconds) {
    for key in this.turning.keys() {
        this.turning[key].part += seconds * 5.0;
        if this.turning[key].part >= 1.0 { this.turning.remove(key); }
    }
    if this.wait > 0.0 {
        this.wait -= seconds;
        if this.wait <= 0.0 { this.close(); }
    }
    this.wait > 0.0 || this.turning.len() > 0
}

fn finished() { if this.matched.len() < this.cards.len() { false } else { #{ won: true, text: "All matched in " + this.turns + " turns!" } } }

fn status() { "Turns: " + this.turns + ". Pairs: " + this.matched.len() / 2 + " of " + this.cards.len() / 2 }

fn describe(row, col) {
    let i = row * level().cols + col;
    if this.matched.contains(i) { this.cards[i] + ", matched" } else if this.open.contains(i) { this.cards[i] } else { "Face down" }
}

fn draw() {
    for i in 0..this.cards.len() {
        let c = cell(i / level().cols, i % level().cols);
        let up = this.matched.contains(i) || this.open.contains(i);
        let wide = 0.92;
        let key = "" + i;
        if key in this.turning {
            let part = this.turning[key].part;
            if part < 0.5 { up = !this.turning[key].to; } else { up = this.turning[key].to; }
            wide = max(0.92 * abs(1.0 - 2.0 * part), 0.04);
        }
        let x = c.x + c.w * (1.0 - wide) / 2;
        let round = min(c.w * 0.1, c.w * wide / 2);
        rect(x, c.y + c.h * 0.04, c.w * wide, c.h * 0.92, round, if !up { "back" } else if this.matched.contains(i) { "done" } else { "card" });
        let side = min(c.w, c.h) * 0.62;
        let w = side * wide / 0.92;
        let x = c.x + (c.w - w) / 2;
        let y = c.y + (c.h - side) / 2;
        // Every card has a goo on its back, and one of the pairs is goo too.
        if !up || this.cards[i] == "goo" {
            goo(#{ name: "goo" + i, x: x, y: y, w: w, h: side, color: if up { "green" } else { "front" }, mood: if this.matched.contains(i) { "joy" } else { "" }, loose: 0.5 });
        } else { picture(this.cards[i], x, y, w, side); }
    }
}
