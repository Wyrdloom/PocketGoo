// Timeline: put each event where it belongs among the ones before it.
// `placed` is in order, and `next` is still to come, last one first. `run` is how many in a row went right, `helps` the
// nudges left, and `shut` the places a nudge has closed off.

fn start(puzzle) {
    let list = shuffled(content(if demo() { "demo" } else { "events" }));
    // Far apart at first, and then closer and closer to what's there already
    let years = list.map(|e| e.year);
    years.sort();
    let places = [years.len() * (4 + random(3)) / 10];
    for apart in [16, 9, 6, 4, 3, 2, 1] {
        let best = -1; let off = 999;
        for i in 0..list.len() {
            let at = years.index_of(list[i].year); let near = 999;
            for p in places { near = min(near, abs(p - at)); }
            if near > 0 && abs(near - apart) < off { off = abs(near - apart); best = at; }
        }
        places.push(best);
    }
    let cards = [];
    for at in places { for e in list { if e.year == years[at] { cards.insert(0, e); break; } } }
    let first = cards.pop();
    #{ placed: [#{ name: first.name, year: first.year, right: true }], next: cards, right: 0, wrong: 0, says: "", run: 0, helps: 2, shut: [] }
}

// How far apart the cards are, and where the first gap is: roomy with a few, and closer together as they fill the board
fn step() { min(0.25, 1.13 / this.placed.len()) }
fn top() { 0.275 + (1.2 - this.step() * (this.placed.len() + 0.4)) * 0.3 }

// On a phone held sideways: the years, and beside them the card to place
fn sideways() { [[0.02, 0.272, 0.96, 1.2], [0.02, 0.0, 0.96, 0.268]] }
fn spots() {
    let list = [];
    if this.next.len() == 0 { return list; }
    for i in 0..this.placed.len() + 1 {
        if this.shut.contains(i) { continue; }
        let label = if i == 0 { "Before " + this.placed[0].name } else if i == this.placed.len() { "After " + this.placed[i - 1].name } else { "Between " + this.placed[i - 1].name + " and " + this.placed[i].name };
        list.push(#{ id: "" + i, x: 0.02, y: this.top() + i * this.step(), w: 0.96, h: this.step() * 0.38, label: label });
    }
    if this.can_help() { list.push(#{ id: "help", x: 0.72, y: 0.197, w: 0.26, h: 0.07, label: "Nudge: close off some places. " + this.helps + " left" }); }
    list
}

// A nudge closes off half the places, or as many as leaves two
fn can_help() { this.helps > 0 && this.shut.is_empty() && this.placed.len() > 2 && this.next.len() > 0 }
fn right_place() { let year = this.next[this.next.len() - 1].year; let i = 0; while i < this.placed.len() && this.placed[i].year < year { i += 1; } i }
fn help() {
    let right = this.right_place(); let many = this.placed.len() + 1; let keep = max(many / 2, 2);
    // (Some places on each side of the right one, by chance, so it's never always in the middle)
    let from = limit(right - random(keep), 0, many - keep);
    for i in 0..many { if i < from || i >= from + keep { this.shut.push(i); } }
    this.helps -= 1;
    this.says = "It's one of these.";
    sound("nudge");
}

fn on_key(key) { if key == "h" && this.can_help() { this.help(); true } else { false } }

fn on_spot(id) {
    if id == "help" { this.help(); return true; }
    let i = parse_int(id);
    let near = abs(i - this.right_place()) == 1;
    this.shut = [];
    let card = this.next.pop();
    let right = (i == 0 || this.placed[i - 1].year <= card.year) && (i == this.placed.len() || this.placed[i].year >= card.year);
    if right {
        this.right += 1;
        this.run += 1;
        this.says = "Right! It was " + card.year + "." + if this.run > 2 { " " + this.run + " in a row!" } else { "" };
        burst(0.5, this.top() + (i + 0.7) * this.step(), "next", 14 + this.run * 6);
        sound("right");
    } else {
        this.wrong += 1;
        this.run = 0;
        this.says = (if near { "So close! One place off. It was " } else { "Not quite. It was " }) + card.year + ".";
        shake(0.4);
        sound("wrong");
        i = 0;
        while i < this.placed.len() && this.placed[i].year < card.year { i += 1; }
    }
    this.placed.insert(i, #{ name: card.name, year: card.year, right: right });
    true
}

fn score() { this.right }

// The demo: it reads the event, asks for a nudge for the close ones at the end, and taps where it belongs
fn on_frame(seconds) {
    if !demo() { return false; }
    if !(this.demoing ?? false) { this.demo_new(); return true; }
    this.demo_wait -= seconds;
    if this.demo_wait > 0.0 { return true; }
    if this.next.len() > 0 {
        if this.demo_aim == "" { this.demo_aim = if this.next.len() <= 3 && this.can_help() { "help" } else { "" + this.right_place() }; this.demo_wait = 1.0; }
        else {
            let aim = this.demo_aim; this.demo_aim = "";
            this.on_spot(aim);
            this.demo_wait = if aim == "help" { 0.9 } else { 1.5 + random() * 0.5 };
        }
    } else if this.demo_aim == "" {
        this.demo_aim = "end"; this.demo_wait = 4.5;
        fireworks(["next", "keeper", "year", "gap"], 0.25); sound("right");
    } else { this.demo_new(); }
    true
}

// A new game for the demo, from the start, wherever the last one had got to
fn demo_new() {
    let fresh = start(());
    for k in fresh.keys() { this[k] = fresh[k]; }
    this.demoing = true; this.demo_aim = ""; this.demo_wait = 1.0;
}

fn finished() {
    if demo() { return false; }
    if this.next.len() > 0 { return false; }
    #{ won: true, text: if this.wrong == 0 { "Perfect! All " + this.right + " in order." } else { "You placed " + this.right + " of " + (this.right + this.wrong) + "." } }
}

fn status() { this.says }

fn draw() {
    if this.next.len() > 0 {
        let card = this.next[this.next.len() - 1];
        rect(0.02, 0.02, 0.96, 0.17, 0.03, "next");
        goo(#{ name: "keeper", x: 0.045, y: 0.032, size: 0.14, color: "keeper", mood: if this.says == "" { "" } else if this.says.starts_with("Right") { if this.run > 2 { "joy" } else { "happy" } } else if this.says.starts_with("It's") { "happy" } else { "worried" } });
        text_box(card.name, 0.2, 0.03, 0.76, 0.15, 0.062, "ink");
        let help = this.can_help();
        text("Where does it go? " + this.next.len() + " left", if help { 0.35 } else { 0.5 }, 0.232, 0.04, "ink");
        if help { rect(0.72, 0.197, 0.26, 0.07, 0.033, "gap"); text("Nudge " + this.helps, 0.85, 0.234, 0.038, "#ffffff"); }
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
    // (On a phone held sideways it's in halves, each nearest the years, so it goes along with them)
    let half = (top + end) / 2.0; let halves = is_sideways();
    for part in if halves { [[0.28, 0.87], [0.87, 1.46]] } else { [[0.27, 1.46]] } { tube([[0.15, part[0]], [0.15, part[1]]], 0.018, fade("keeper", 0.3)); }
    for part in if halves { [[top, half], [half, end]] } else { [[top, end]] } { tube([[0.15, part[0]], [0.15, part[1]]], 0.03, "keeper"); }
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
            if this.shut.contains(i) { continue; }
            let y = top + step * (i + 0.02);
            plain_rect(0.3, y, 0.42, tall, tall / 2.0, "slot");
            frame(0.3, y, 0.42, tall, tall / 2.0, 0.005, "gap");
            text("Here", 0.54, y + tall / 2.0, tall * 0.72, "gap");
            sign("arrow", 0.36 + 0.008 * wave(2.6, i * 0.6), y + tall * 0.2, tall * 0.6, tall * 0.6, "gap", 180);
        }
    }
    // What the demo is about to tap, ringed
    let aim = if demo() { this.demo_aim ?? "" } else { "" };
    if aim == "help" { frame(0.71, 0.187, 0.28, 0.09, 0.043, 0.01, "year"); }
    else if aim != "" && aim != "end" {
        let tall = step * 0.34;
        frame(0.285, top + step * (parse_int(aim) + 0.02) - 0.01, 0.45, tall + 0.02, tall / 2.0 + 0.01, 0.01, "year");
    }
}
