// Spider: ten columns, two decks, and runs of one suit from king to ace that go home by themselves.
// `up` and `down` are each column's open and covered cards, last on top. `rows` are the rows of ten still to be dealt, the next
// one last, and `home` has the king of each run that's done. Cards from 52 on are more of the same, so every one has its own number.
// `content` has deals that were all played to their end beforehand, each as [number, way]: its order is shuffled(cards, number),
// and its way is three letters for every step (from which column, how many cards, to which column) or --- for a new row. The hint
// follows that way. `at` is how much of it was played, and `off` how many steps were taken since leaving it.

fn start(puzzle) {
    let suits = level().suits;
    let deals = content("deals" + suits);
    let deal = random(deals.len());
    // The same deal looks new each time: its suits change, and its columns change places with others as tall
    let signs = switch suits { 1 => [random(4)], 2 => [random(2) * 2, random(2) * 2 + 1], _ => shuffled([0, 1, 2, 3]) };
    let place = shuffled([0, 1, 2, 3]) + shuffled([4, 5, 6, 7, 8, 9]);
    let order = [];
    for c in 0..104 { order.push(c); }
    order = shuffled(order, deals[deal][0]).map(|c| (c / 13 / suits) * 52 + signs[(c / 13) % suits] * 13 + c % 13);
    let columns = [[], [], [], [], [], [], [], [], [], []];
    for i in 0..54 { columns[place[i % 10]].push(order[i]); }
    let up = [];
    for i in 0..10 { up.push([columns[i].pop()]); }
    let rows = [];
    for r in 0..5 {
        let row = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        for i in 0..10 { row[place[i]] = order[54 + (4 - r) * 10 + i]; }
        rows.push(row);
    }
    #{ deal: deal, place: place, up: up, down: columns, rows: rows, home: [], at: 0, off: 0, steps: 0, hint: (), dealt: false, last: "" }
}

/* ---- Places ---- */
fn left(i) { 0.0075 + i * 0.0988 }
fn wide() { 0.0958 }
fn high() { 0.15 }
fn floor_y() { view_height() - 0.166 }
fn home_x(n) { 0.012 + n * 0.029 }
fn pile_x(n) { 0.892 - n * 0.025 }
// Cards lie well apart while there's room, and close up as a column grows
fn gap(i) {
    let count = this.up[i].len();
    if count < 2 { 0.072 } else { min(0.072, (tall() - high() - this.down[i].len() * back_gap()) / (count - 1)) }
}
fn back_gap() { 0.026 }
fn top(i, n) { 0.018 + this.down[i].len() * back_gap() + n * this.gap(i) }

/* ---- Rules ---- */
// Where the run that can move begins: each card one lower than the one it's on, and of its suit
fn run_from(i) {
    let column = this.up[i];
    let n = column.len() - 1;
    while n > 0 && follows(column[n], column[n - 1]) { n -= 1; }
    n
}
fn suit_of(card) { card / 13 % 4 }
fn follows(card, on) { on % 13 == card % 13 + 1 && suit_of(on) == suit_of(card) }

// The cards a spot picks up. (Pressing one that can't move takes the run below it, as thin strips are easy to miss)
fn cards_at(id) {
    if !id.contains("-") { return []; }
    let i = column_of(id);
    this.up[i].extract(max(parse_int(id.sub_string(3)), this.run_from(i)))
}
fn goes(card, to) { let on = this.up[to]; on.len() == 0 || on[on.len() - 1] % 13 == card % 13 + 1 }

// Moves that many cards from the end of a column to another, and minds the way that's known
fn move_run(from, count, to) {
    let at = this.up[from].len() - count;
    let cards = this.up[from].extract(at);
    this.up[from].truncate(at);
    this.up[to] += cards;
    this.last = "" + to + from + count;
    this.count_step(from, count, to);
    sound("move");
    this.tidy(from); this.tidy(to);
}
fn count_step(from, count, to) {
    this.steps += 1; this.hint = ();
    if this.off > 0 { this.off += 1; return; }
    let next = this.known();
    if next != () && next[0] == from && next[1] == count && next[2] == to { this.at += 1; } else { this.off = 1; }
}
// The next step of the way that wins, or [] for a new row
fn known() {
    let way = content("deals" + level().suits)[this.deal][1];
    if this.off > 0 || this.at * 3 >= way.len() { return (); }
    let step = way.sub_string(this.at * 3, 3);
    if step == "---" { return [-1, 0, 0]; }
    [this.place[parse_int(step.sub_string(0, 1))], parse_int(step.sub_string(1, 1), 16), this.place[parse_int(step.sub_string(2, 1))]]
}
// A whole run goes home, and a covered card with nothing on it turns over
fn tidy(i) {
    let n = this.up[i].len();
    if n >= 13 && this.up[i][n - 1] % 13 == 0 && n - this.run_from(i) == 13 {
        this.home.push(this.up[i][n - 13]);
        burst(left(i) + wide() / 2.0, this.top(i, n - 6), "glow", 26);
        rise(["One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight"][this.home.len() - 1] + "!", 0.5, 0.6, 0.1, "glow");
        sound("home");
        this.up[i].truncate(n - 13);
    }
    if this.up[i].len() == 0 && this.down[i].len() > 0 { this.up[i].push(this.down[i].pop()); sound("turn"); }
}
fn deal_row() {
    if this.rows.len() == 0 { return false; }
    let row = this.rows.pop();
    this.count_step(-1, 0, 0);
    for i in 0..10 { this.up[i].push(row[i]); }
    for i in 0..10 { this.tidy(i); }
    this.last = "";
    this.dealt = true;
    sound("deal");
    true
}

/* ---- Playing ---- */
fn spots() {
    let list = [];
    for i in 0..10 {
        let count = this.up[i].len();
        if count == 0 { list.push(#{ id: "c" + i, x: left(i), y: 0.018, w: wide(), h: high(), label: "Empty column " + (i + 1) }); continue; }
        let gap = this.gap(i); let y = this.top(i, 0);
        for n in 0..count { list.push(#{ id: "c" + i + "-" + n, x: left(i), y: y + n * gap, w: wide(), h: if n + 1 == count { high() } else { gap }, label: card_name(this.up[i][n]) + ", column " + (i + 1), drag: true }); }
    }
    let n = this.rows.len();
    if n > 0 { list.push(#{ id: "s", x: pile_x(n - 1) - 0.01, y: floor_y() - 0.01, w: 0.12 + (n - 1) * 0.025, h: high() + 0.02, label: "Deal ten more cards, " + n + if n == 1 { " time left" } else { " times left" }, key: "d" }); }
    list.push(#{ id: "hint", x: 0.505, y: floor_y() + 0.03, w: 0.2, h: 0.09, label: "Hint", key: "h" });
    list
}
fn on_spot(id) {
    this.dealt = false;
    if id == "s" { return this.deal_row(); }
    if id == "hint" { sound("tap"); if this.hint != () && this.hint.from >= 0 && this.hint.more == false { this.hint.more = true; } else { this.hint = this.find_hint(); this.hint.more = false; } return "keep"; }
    if !id.contains("-") { return false; }
    // A tapped card goes where it fits best, and when it doesn't, any other part of its run may
    let from = column_of(id);
    let cards = this.cards_at(id);
    let best = this.best_place(from, cards);
    if best < 0 {
        let run = this.up[from].extract(this.run_from(from));
        for n in 0..run.len() { cards = run.extract(n); best = this.best_place(from, cards); if best >= 0 && this.up[best].len() > 0 { break; } best = -1; }
    }
    if best < 0 { this.hint = (); return false; }
    this.move_run(from, cards.len(), best);
    true
}
// Its own suit first, then any other card, and then an empty column, unless that only moves a whole column over
fn best_place(from, cards) {
    let best = -1; let most = 0;
    for to in 0..10 {
        if to == from || !this.goes(cards[0], to) { continue; }
        let on = this.up[to];
        let worth = if on.len() == 0 { if cards.len() == this.up[from].len() && this.down[from].len() == 0 { 0 } else { 1 } } else if suit_of(on[on.len() - 1]) == suit_of(cards[0]) { 3 } else { 2 };
        if worth > most { most = worth; best = to; }
    }
    best
}
// The place dragged cards would go to if they were let go now, or ()
fn landing(held) {
    let cards = this.cards_at(held.id); let to = column_of(held.over ?? "");
    if cards.is_empty() || to < 0 || to == column_of(held.id) || !this.goes(cards[0], to) { return (); }
    [left(to), if this.up[to].is_empty() { 0.018 } else { this.top(to, 0) + (this.up[to].len() - 1) * this.gap(to) }]
}

fn on_drop(id, over) {
    this.dealt = false;
    let to = column_of(over); let from = column_of(id);
    let cards = this.cards_at(id);
    if to < 0 || to == from || cards.len() == 0 || !this.goes(cards[0], to) { return false; }
    this.move_run(from, cards.len(), to);
    true
}
fn on_key(key) {
    if key == "h" || key == "d" { return this.on_spot(if key == "h" { "hint" } else { "s" }); }
    false
}

/* ---- A demo: every deal has a way that wins, which it follows, asking for a hint now and then ---- */
// (What tells one deal from another, so a demo never deals today's, or the player's)
fn watch_key() { "" + level().suits + " " + this.deal }
fn next_press() {
    let next = this.known();
    if next == () { return "next"; }
    if this.at % 25 == 0 && (this.hint == () || (this.hint.more == false && this.hint.from >= 0)) { return #{ act: ["spot", "hint"], aim: 0.5, rest: 0.9 }; }
    if next[0] < 0 { return #{ act: ["spot", "s"], aim: 0.6, rest: 0.4 }; }
    let from = next[0]; let count = next[1]; let to = next[2]; let n = this.up[to].len();
    #{ act: ["carry", "c" + from + "-" + (this.up[from].len() - count), if n == 0 { "c" + to } else { "c" + to + "-" + (n - 1) }], aim: 0.45, rest: 0.15 }
}

/* ---- Hints ---- */
// While the way that wins is being followed, its next step. After that, what looks best, from the open cards only
fn find_hint() {
    let next = this.known();
    if next != () { return #{ from: next[0], count: next[1], to: next[2], says: if next[0] < 0 { "Deal ten more cards" } else { "This way wins for sure" } }; }
    let best = (); let most = 0;
    for from in 0..10 {
        let column = this.up[from];
        if column.len() == 0 { continue; }
        let run = this.run_from(from);
        for n in run..column.len() {
            let card = column[n]; let count = column.len() - n;
            for to in 0..10 {
                if to == from || !this.goes(card, to) || this.last == "" + from + to + count { continue; }
                let worth = this.worth(from, n, run, to);
                if worth > most { most = worth; best = #{ from: from, count: count, to: to, says: "This looks good" }; }
            }
        }
    }
    let back = "Undo " + this.off + if this.off == 1 { " step" } else { " steps" } + " for a sure way";
    if best == () { return if this.rows.len() > 0 { #{ from: -1, count: 0, to: 0, says: "Nothing better than a new row" } } else { #{ from: -2, count: 0, to: 0, says: back } }; }
    if this.off > 0 && this.off < 10 { best.says += ". " + back; }
    best
}
fn worth(from, n, run, to) {
    let column = this.up[from]; let on = this.up[to]; let card = column[n];
    let uncovers = n == 0 && this.down[from].len() > 0;
    let empties = n == 0 && !uncovers;
    // (What it's lifted off: a card it fits on already is no reason to go)
    let fitted = n > 0 && column[n - 1] % 13 == card % 13 + 1;
    let worth = if uncovers { 40 } else if empties { 30 } else if fitted { -20 } else { 12 };
    if on.len() == 0 { return if empties { 0 } else if uncovers { 18 } else if fitted { 0 } else { 6 }; }
    let same = suit_of(on[on.len() - 1]) == suit_of(card);
    if n > run && !same { return 0; }
    if same {
        let long = column.len() - n + on.len() - this.run_from(to);
        if n > run && long <= column.len() - run { return 0; }
        worth += 30 + long;
        if long >= 13 { worth += 1000; }
        if n > run { worth -= 25; }
    }
    // (Lower cards first, since a higher one can still take them along)
    worth * 14 + 12 - card % 13
}
// Whether anything can be moved at all
fn stuck() {
    if this.rows.len() > 0 { return false; }
    for from in 0..10 { if this.up[from].len() == 0 { continue; } for n in this.run_from(from)..this.up[from].len() { for to in 0..10 { if to != from && this.goes(this.up[from][n], to) { return false; } } } }
    true
}

fn finished() { if this.home.len() < 8 { false } else { #{ won: true, text: "All eight runs are home, in " + counted(this.steps, "step") + "." } } }
fn status() {
    if this.hint != () { return this.hint.says + "."; }
    if this.stuck() { return "Nothing can move. Undo, and try another way."; }
    "Runs home: " + this.home.len() + " of 8. Deals left: " + this.rows.len()
}

/* ---- Drawing ---- */
// Webby, a goo with eight legs, who hangs from a thread and collects the runs
fn draw_spider(x, y, size) {
    let glad = changed("runs", this.home.len());
    let won = this.home.len() == 8;
    y += wave(1.1, 0) * 0.006 - abs(wave(9.0, 0)) * 0.03 * if won { 1.0 } else { glad };
    let mid = x + size / 2.0; let low = y + size * 0.6;
    for side in [-1.0, 1.0] { for k in 0..4 {
        let step = wave(2.0 + k * 0.3, k * 1.7 + side) * 0.006;
        let out = size * [0.62, 0.78, 0.76, 0.58][k]; let knee = size * [0.5, 0.34, 0.1, -0.08][k]; let foot = size * [0.08, 0.24, 0.38, 0.44][k];
        tube([[mid + side * size * 0.28, low], [mid + side * out * 0.72, low - knee * 0.8 + step], [mid + side * out, low + foot - size * 0.06]], size * 0.085, "leg", "legtip");
    } }
    goo(#{ name: "webby", x: x, y: y, size: size, color: "webby", foot: 0, mood: if won || glad > 0.05 { "joy" } else if this.stuck() { "worried" } else { "happy" }, look_x: if this.hint != () && this.hint.from >= 0 { this.hint.from / 5.0 - 1.0 } else { () } ?? 0.0, look_y: -0.4, clear: 0.4 });
}
fn draw_web(x, y, size) {
    let ink = fade("#ffffff", 0.13);
    let ends = [];
    for k in 0..7 { let a = k * 0.2618; ends.push([a.sin(), a.cos()]); }
    for e in ends { line(x, y, x + e[0] * size, y - e[1] * size, 0.0022, ink); }
    for r in 1..=5 { let far = size * r / 5.3; for k in 0..6 {
        let a = ends[k]; let b = ends[k + 1]; let m = [(a[0] + b[0]) * 0.46, (a[1] + b[1]) * 0.46];
        line(x + a[0] * far, y - a[1] * far, x + m[0] * far, y - m[1] * far, 0.002, ink); line(x + m[0] * far, y - m[1] * far, x + b[0] * far, y - b[1] * far, 0.002, ink);
    } }
}

fn draw() {
    let w = wide(); let h = high(); let low = floor_y();
    if !is_sideways() { draw_web(-0.04, view_height() + 0.04, 0.7); }
    // The runs that are home lie fanned over the place for all eight
    dent(home_x(0), low, w + 7 * 0.029, h, 0.01, "slot");
    let n = this.home.len();
    if n < 6 { let from = if n == 0 { home_x(0) } else { home_x(n - 1) + w }; plain_sign("crown", (from + home_x(7) + w) / 2.0 - 0.026, low + h / 2.0 - 0.026, 0.052, 0.052, fade("#ffffff", 0.28)); }
    for i in 0..n { move_card(this.home[i], home_x(i), low, w, h); }
    this.draw_spider(0.352, low + 0.02, 0.105);
    draw_button(#{ x: 0.505, y: low + 0.03, w: 0.2, h: 0.09 }, "Hint");
    if this.rows.len() == 0 { dent(pile_x(0), low, w, h, 0.01, "slot"); }
    for n in 0..this.rows.len() { card_back(pile_x(this.rows.len() - 1 - n), low, w, h); }

    let held = drag();
    let moving = if held == () { "" } else { held.id };
    let from = column_of(moving);
    let part = if from < 0 { 0 } else { max(parse_int(moving.sub_string(3)), this.run_from(from)) };
    for i in 0..10 {
        let x = left(i); let y = this.top(i, 0); let gap = this.gap(i);
        let covered = this.down[i].len(); let count = if i == from { part } else { this.up[i].len() };
        if covered + count == 0 { dent(x, 0.018, w, h, 0.01, "slot"); }
        for n in 0..covered { card_back(x, 0.018 + n * back_gap(), w, h); }
        for n in 0..count {
            if this.dealt == true && n + 1 == count { move_card(this.up[i][n], x, y + n * gap, w, h, pile_x(this.rows.len()), low); } else { move_card(this.up[i][n], x, y + n * gap, w, h); }
        }
    }
    this.draw_hint();
    // Where letting go now would put them
    if from >= 0 { let to = this.landing(held); if to != () { let by = 0.002 + 0.003 * wave(2.0, 0); frame(to[0] - by, to[1] - by, wide() + by * 2.0, high() + by * 2.0, 0.02, 0.012, "glow"); } }
    if from >= 0 {
        let cards = this.up[from].extract(part); let y = this.top(from, part); let gap = max(this.gap(from), 0.045);
        for n in 0..cards.len() { hold_card(cards[n], left(from) + held.dx, y + held.dy + n * gap, w, h); }
    }
}
fn draw_hint() {
    if this.hint == () { return; }
    let it = this.hint; let w = wide(); let h = high(); let pulse = 0.006 + abs(wave(3.0, 0)) * 0.004;
    if it.from == -1 { frame(pile_x(this.rows.len() - 1) - 0.004, floor_y() - 0.004, w + 0.008, h + 0.008, 0.013, pulse, "glow"); }
    if it.from >= 0 && it.count <= this.up[it.from].len() {
        let n = this.up[it.from].len() - it.count;
        let y = this.top(it.from, n);
        frame(left(it.from) - 0.004, y - 0.004, w + 0.008, h + 0.008 + (it.count - 1) * this.gap(it.from), 0.013, pulse, "glow");
        // (Where they go comes with the second press)
        if it.more == false { lines_in_pill(it.says, floor_y() - 0.065); return; }
        let to = this.up[it.to].len();
        let end = if to == 0 { 0.018 } else { this.top(it.to, to - 1) };
        frame(left(it.to) - 0.004, end - 0.004, w + 0.008, h + 0.008, 0.013, pulse, "aim");
        let bob = abs(wave(3.0, 0)) * 0.01;
        sign("arrow", left(it.to) + w / 2.0 - 0.028, end + h + 0.012 + bob, 0.056, 0.056, "aim", -90);
    }
    lines_in_pill(it.says, floor_y() - 0.065);
}

// On a phone held sideways: the columns, a little shorter so that they're larger, then what's below them beside them
fn tall() { if is_sideways() { 0.86 } else { floor_y() - 0.05 } }
fn sideways() { [[0.0, 0.0, 1.0, 0.89], [0.0, floor_y() - 0.015, 1.0, 0.18]] }
