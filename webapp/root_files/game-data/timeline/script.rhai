// Timeline: put each event where it belongs among the ones before it.
// `placed` is in order, and `next` is still to come.

fn start(puzzle) {
    let list = shuffled(content("events"));
    list.truncate(setting("cards"));
    let first = list.pop();
    #{ placed: [#{ name: first.name, year: first.year, right: true }], next: list, right: 0, wrong: 0, says: "" }
}

// How far apart the cards are, and where the first gap is: roomy with a few, and closer together as they fill the board
fn step() { min(0.25, 1.13 / this.placed.len()) }
fn top() { 0.275 + (1.2 - this.step() * (this.placed.len() + 0.4)) * 0.3 }

fn spots() {
    let list = [];
    if this.next.len() == 0 { return list; }
    for i in 0..this.placed.len() + 1 {
        let label = if i == 0 { "Before " + this.placed[0].name } else if i == this.placed.len() { "After " + this.placed[i - 1].name } else { "Between " + this.placed[i - 1].name + " and " + this.placed[i].name };
        list.push(#{ id: "" + i, x: 0.02, y: this.top() + i * this.step(), w: 0.96, h: this.step() * 0.38, label: label });
    }
    list
}

fn on_spot(id) {
    let i = parse_int(id);
    let card = this.next.pop();
    let right = (i == 0 || this.placed[i - 1].year <= card.year) && (i == this.placed.len() || this.placed[i].year >= card.year);
    if right {
        this.right += 1;
        this.says = "Right! It was " + card.year + ".";
        burst(0.5, this.top() + (i + 0.7) * this.step(), "next", 22);
        sound("right");
    } else {
        this.wrong += 1;
        this.says = "Not quite. It was " + card.year + ".";
        shake(0.4);
        sound("wrong");
        i = 0;
        while i < this.placed.len() && this.placed[i].year < card.year { i += 1; }
    }
    this.placed.insert(i, #{ name: card.name, year: card.year, right: right });
    true
}

fn score() { this.right }

fn finished() {
    if this.next.len() > 0 { return false; }
    #{ won: true, text: if this.wrong == 0 { "Perfect! All " + this.right + " in order." } else { "You placed " + this.right + " of " + (this.right + this.wrong) + "." } }
}

fn status() { this.says }

fn draw() {
    if this.next.len() > 0 {
        let card = this.next[this.next.len() - 1];
        rect(0.02, 0.02, 0.96, 0.17, 0.03, "next");
        goo(#{ name: "keeper", x: 0.045, y: 0.032, size: 0.14, color: "keeper", mood: if this.says == "" { "" } else if this.says.starts_with("Right") { "happy" } else { "worried" } });
        text_box(card.name, 0.2, 0.03, 0.76, 0.15, 0.062, "ink");
        text("Where does it go? " + this.next.len() + " left", 0.5, 0.23, 0.04, "ink");
    } else {
        rect(0.02, 0.05, 0.96, 0.17, 0.03, "next");
        goo(#{ name: "keeper", x: 0.045, y: 0.062, size: 0.14, color: "keeper", mood: "joy" });
        text("" + this.right + " of " + (this.right + this.wrong), 0.56, 0.135, 0.085, "ink");
        for s in [0.31, 0.81] { sign("star", s - 0.04, 0.09, 0.08, 0.08, "keeper", 12 * wave(1.4, s * 5.0)); }
    }
    // Time runs down through every year
    let count = this.placed.len();
    // (Faint past its ends, where the years go on)
    let step = glide("step", this.step());
    let top = glide("top", this.top());
    let high = step * 0.56;
    let end = top + step * (count + 0.38);
    tube([[0.15, 0.27], [0.15, 1.46]], 0.018, fade("keeper", 0.3));
    tube([[0.15, top], [0.15, end]], 0.03, "keeper");
    // Drops of goo that run down it
    for i in 0..3 { let along = (wave(0.35, i * 2.1) + 1.0) / 2.0; oval(0.135, top + (end - top - 0.03) * along, 0.03, 0.03, fade("#ffffff", 0.55)); }
    for i in 0..count {
        let card = this.placed[i];
        let y = glide("y" + card.name, top + step * (i + 0.41));
        rect(0.06, y, 0.9, high, 0.03, if card.right { "card" } else { "missed" });
        let w = 0.21 + (high - 0.085) * 0.6;
        rect(0.04, y - 0.006, w, high + 0.012, (high + 0.012) / 2.0, "year");
        text(card.year, 0.04 + w / 2.0, y + high / 2.0, 0.056 + (high - 0.085) * 0.35, "#ffffff");
        text_box(card.name, 0.06 + w, y + 0.004, 0.87 - w, high - 0.008, 0.044 + (high - 0.085) * 0.22, "ink");
        if !card.right { sign("cross", 0.94, y - 0.014, 0.045, 0.045, "wrong"); }
    }
    if this.next.len() > 0 {
        let tall = step * 0.34;
        for i in 0..count + 1 {
            let y = top + step * (i + 0.02);
            plain_rect(0.3, y, 0.42, tall, tall / 2.0, "slot");
            frame(0.3, y, 0.42, tall, tall / 2.0, 0.005, "gap");
            text("Here", 0.54, y + tall / 2.0, tall * 0.72, "gap");
            sign("arrow", 0.36 + 0.008 * wave(2.6, i * 0.6), y + tall * 0.2, tall * 0.6, tall * 0.6, "gap", 180);
        }
    }
}
