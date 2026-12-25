// Pairs: turn over two cards at a time and remember where they are. `cards` is what's on each, and `matched` those found.
// A level can ask for three `alike`, or have the `rule` "move", where two cards trade places after a miss. `ids` says which
// card is where, `seen` the cards that were turned over before, and `run` the matches in a row.

fn start(puzzle) {
    let count = level().rows * level().cols;
    let faces = [];
    for name in setting("pictures").split(" ") { faces.push(name); }
    faces = shuffled(faces);
    faces.truncate(count / alike());
    let ids = [];
    for i in 0..count { ids.push(i); }
    #{ cards: shuffled(if alike() == 3 { faces + faces + faces } else { faces + faces }), matched: [], open: [], turns: 0, wait: 0.0, turning: #{}, ids: ids, seen: [], run: 0 }
}

fn alike() { level().alike ?? 2 }
// Which card is at a place. (A game begun before cards could move has no ids)
fn card_at(i) { if this.ids == () { i } else { this.ids[i] } }

fn flip(i, to) { this.turning["" + i] = #{ part: 0.0, to: to }; }

fn on_tap(row, col) {
    let i = row * level().cols + col;
    if this.matched.contains(i) || this.open.contains(i) { return false; }
    // One card more turns the last ones back at once.
    if this.wait > 0.0 { this.close(); }
    let known = this.seen != () && this.seen.contains(this.card_at(i));
    this.open.push(i);
    this.flip(i, true);
    sound("turn");
    let same = true;
    for n in this.open { if this.cards[n] != this.cards[i] { same = false; } }
    if !same {
        this.turns += 1;
        this.run = 0;
        this.wait = 1.1;
    } else if this.open.len() == alike() {
        this.turns += 1;
        this.run = (this.run ?? 0) + 1;
        for n in this.open { let c = cell(n / level().cols, n % level().cols); burst(c.x + c.w / 2, c.y + c.h / 2, "gold", 10 + this.run * 4); }
        let c = cell(row, col);
        rise(if this.run > 1 { "" + this.run + " in a row!" } else if known { "Got it!" } else { "Lucky!" }, limit(c.x + c.w / 2, 0.22, 0.78), max(c.y, 0.08), 0.07 + min(this.run, 6) * 0.004, "#ffffff");
        this.matched += this.open;
        this.open = [];
        sound("pair");
    }
    if this.seen != () && !known { this.seen.push(this.card_at(i)); }
    true
}

fn close() {
    for i in this.open { this.flip(i, false); }
    let last = this.open;
    this.open = [];
    this.wait = 0.0;
    if level().rule == "move" { this.trade(pick(last)); }
}

// A card that was just seen trades places with another that's face down
fn trade(from) {
    let others = [];
    for i in 0..this.cards.len() { if i != from && !this.matched.contains(i) { others.push(i); } }
    let to = pick(others);
    let card = this.cards[from]; let id = this.ids[from];
    this.cards[from] = this.cards[to]; this.ids[from] = this.ids[to];
    this.cards[to] = card; this.ids[to] = id;
    // (One that's still turning goes on turning where it went)
    let a = this.turning["" + from]; let b = this.turning["" + to];
    this.turning.remove("" + from); this.turning.remove("" + to);
    if a != () { this.turning["" + to] = a; }
    if b != () { this.turning["" + from] = b; }
    sound("trade");
}

fn on_frame(seconds) {
    if demo() { this.demo_frame(seconds); }
    for key in this.turning.keys() {
        this.turning[key].part += seconds * 5.0;
        if this.turning[key].part >= 1.0 { this.turning.remove(key); }
    }
    if this.wait > 0.0 {
        this.wait -= seconds;
        if this.wait <= 0.0 { this.close(); }
    }
    this.wait > 0.0 || this.turning.len() > 0 || demo()
}

// Good memory takes about 1.7 turns for each pair
fn most(stars) { let sets = this.cards.len() / alike(); if alike() == 3 { sets * (if stars == 3 { 26 } else { 36 }) / 10 } else { sets * (if stars == 3 { 18 } else { 24 }) / 10 } }

fn finished() {
    if this.matched.len() < this.cards.len() || demo() { return false; }
    let stars = if this.turns <= this.most(3) { 3 } else if this.turns <= this.most(2) { 2 } else { 1 };
    #{ won: true, text: "All matched in " + counted(this.turns, "turn") + ", for " + (if stars == 3 { "all 3 stars!" } else { "" + stars + (if stars == 1 { " star. " } else { " stars. " }) + counted((stars + 1), "star") + " take " + this.most(stars + 1) + "." }) }
}

fn status() { "Turns: " + this.turns + (if alike() == 3 { ". Threes: " } else { ". Pairs: " }) + this.matched.len() / alike() + " of " + this.cards.len() / alike() }

fn describe(row, col) {
    let i = row * level().cols + col;
    if this.matched.contains(i) { this.cards[i] + ", matched" } else if this.open.contains(i) { this.cards[i] } else { "Face down" }
}

fn draw() {
    for i in 0..this.cards.len() {
        let c = cell(i / level().cols, i % level().cols);
        let id = this.card_at(i);
        c.x = glide("x" + id, c.x);
        c.y = glide("y" + id, c.y);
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
            goo(#{ name: "goo" + id, x: x, y: y, w: w, h: side, color: if up { "green" } else { "front" }, mood: if this.matched.contains(i) { "joy" } else { "" }, loose: 0.5 });
        } else { picture(this.cards[i], x, y, w, side); }
    }
    if demo() { this.demo_marks(); }
}

/* ---- A demo: it remembers every card it saw ---- */
fn demo_tour() { [0, 4, 5, 3, 2] }
fn demo_frame(seconds) {
    if this.demo_waits(seconds) || this.wait > 0.0 { return; }
    if this.auto.aim != () { this.on_tap(this.auto.aim / level().cols, this.auto.aim % level().cols); this.demo_aims((), 0.45); return; }
    if this.matched.len() == this.cards.len() { this.demo_ends("All matched in " + counted(this.turns, "turn") + "!"); return; }
    // Where each picture was seen, and the cards that weren't yet
    let known = #{}; let unseen = [];
    for i in 0..this.cards.len() {
        if this.matched.contains(i) || this.open.contains(i) { continue; }
        if this.seen.contains(this.card_at(i)) { let face = this.cards[i]; if face in known { known[face].push(i); } else { known[face] = [i]; } } else { unseen.push(i); }
    }
    let choice = ();
    if this.open.len() > 0 {
        let face = this.cards[this.open[0]];
        if face in known { choice = known[face][0]; }
    } else { for face in known.keys() { if known[face].len() == alike() { choice = known[face][0]; } } }
    this.demo_aims(choice ?? pick(unseen), 0.55);
}
// What it's about to press, and how it went
fn demo_marks() {
    let i = if this.auto == () { () } else { this.auto.aim };
    if i != () { let c = cell(i / level().cols, i % level().cols); this.demo_ring(c.x + c.w * 0.04, c.y + c.h * 0.04, c.w * 0.92, c.h * 0.92, c.w * 0.1); }
    this.demo_banner(0.56);
}
