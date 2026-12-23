// Timeline: put each event where it belongs among the ones before it.
// `placed` is in order, and `next` is still to come.

fn start(puzzle) {
    let list = shuffled(content("events"));
    list.truncate(setting("cards"));
    let first = list.pop();
    #{ placed: [#{ name: first.name, year: first.year, right: true }], next: list, right: 0, wrong: 0, says: "" }
}

fn spots() {
    let list = [];
    if this.next.len() == 0 { return list; }
    for i in 0..this.placed.len() + 1 {
        let label = if i == 0 { "Before " + this.placed[0].name } else if i == this.placed.len() { "After " + this.placed[i - 1].name } else { "Between " + this.placed[i - 1].name + " and " + this.placed[i].name };
        list.push(#{ id: "" + i, x: 0.02, y: 0.27 + i * 0.145, w: 0.96, h: 0.055, label: label });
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
        burst(0.5, 0.36 + i * 0.145, "next", 22);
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
        text_box(card.name, 0.06, 0.03, 0.88, 0.15, 0.062, "ink");
        text("Where does it go? " + this.next.len() + " left", 0.5, 0.23, 0.04, "ink");
    }
    for i in 0..this.placed.len() {
        let card = this.placed[i];
        let y = glide("y" + card.name, 0.325 + i * 0.145);
        rect(0.06, y, 0.88, 0.085, 0.02, if card.right { "card" } else { "missed" });
        text(card.year, 0.15, y + 0.044, 0.05, "year");
        text_box(card.name, 0.25, y + 0.004, 0.67, 0.077, 0.042, "ink");
    }
    if this.next.len() > 0 {
        for s in this.spots() {
            rect(s.x + 0.38, s.y + 0.004, 0.2, 0.047, 0.02, "gap");
            text("Here", 0.5, s.y + 0.028, 0.034, "#ffffff");
        }
    }
}
