// Klondike: build each suit from ace to king. Columns go down in alternating colors.
// `down` and `up` are each column's covered and open cards, last on top. `home` is how many cards each suit has built.

fn start(puzzle) {
    let cards = deck();
    // (A demo's deals are ones the hints were seen to win. Cards are taken from the end)
    let deal = if demo() { pick(watch_deals(level().draw)) } else { () };
    if deal != () { cards = []; for c in 0..52 { cards.push(c); } cards = shuffled(cards, deal); }
    let down = [];
    let up = [];
    for i in 0..7 {
        let column = [];
        for j in 0..i { column.push(cards.pop()); }
        down.push(column);
        up.push([cards.pop()]);
    }
    #{ stock: cards, waste: [], home: [0, 0, 0, 0], down: down, up: up, finishing: false, wait: 0.0, tip: (), hints: 0, deal: deal }
}

/* ---- A demo: it shows what the hint would, and does it ---- */
fn watch_deals(draw) { if draw == 1 { [227, 41, 212, 216, 206, 265, 282, 91] } else { [272, 15, 53, 41, 123, 176, 133, 54] } }
fn watch_key() { "" + this.deal }
fn next_press() {
    // (A deal that goes on far too long is given up, so the demo never goes around for good)
    this.turns = (this.turns ?? 0) + 1;
    if this.turns > 600 { return "next"; }
    if this.finishing { return (); }
    if this.all_open() { return ["spot", "finish"]; }
    let best = this.best_move();
    if best == () { return if this.stock.len() + this.waste.len() > 0 { ["spot", "s"] } else { "next" }; }
    let from = best[0]; let to = best[1];
    if from == "s" { return #{ act: ["spot", "s"], aim: 0.3, rest: 0.25 }; }
    this.tip = #{ from: from, to: to, more: true, says: best[2] };
    if to.starts_with("h") { return #{ act: ["spot", from], aim: 0.6, rest: 0.25 }; }
    let i = column_of(to); let n = this.up[i].len();
    #{ act: ["carry", from, if n == 0 { to } else { to + "-" + (n - 1) }], aim: 0.6, rest: 0.25 }
}

/* ---- Hints: first the card, then where it goes ---- */

// The best thing to do now, as [the spot to take from, the spot it goes to, words], or nothing
fn best_move() {
    let ends = [];
    if this.waste.len() > 0 { ends.push("w"); }
    for i in 0..7 { if this.up[i].len() > 0 { ends.push("c" + i + "-" + (this.up[i].len() - 1)); } }
    // Home first, unless a lower card of the other color may still need it
    for id in ends {
        let card = this.cards_at(id)[0]; let suit = card / 13; let n = card % 13;
        if this.home[suit] == n && (n < 2 || (this.home[(suit + 1) % 4] >= n - 1 && this.home[(suit + 3) % 4] >= n - 1)) { return [id, "h" + suit, "This one can go home."]; }
    }
    // Then what turns over a covered card, from the fullest column
    let best = (); let most = 0;
    for i in 0..7 {
        if this.up[i].len() == 0 || this.down[i].len() <= most { continue; }
        for to in 0..7 { if to != i && this.fits_column(this.up[i][0], to) { most = this.down[i].len(); best = ["c" + i + "-0", "c" + to, "This would turn a card over."]; break; } }
    }
    if best != () { return best; }
    // A column that a king could use
    if this.waste.len() > 0 { let card = this.waste[this.waste.len() - 1]; for to in 0..7 { if this.fits_column(card, to) { return ["w", "c" + to, "This one fits in a column."]; } } }
    for id in ends { let card = this.cards_at(id)[0]; if this.home[card / 13] == card % 13 { return [id, "h" + card / 13, "This one can go home."]; } }
    // Part of a column, when what's under it then goes home
    for i in 0..7 { for n in 1..this.up[i].len() {
        let under = this.up[i][n - 1];
        if this.home[under / 13] != under % 13 { continue; }
        for to in 0..7 { if to != i && this.fits_column(this.up[i][n], to) { return ["c" + i + "-" + n, "c" + to, "What's under this one could go home."]; } }
    } }
    // A card further down the pile
    for card in this.pile_shows() {
        let fits = this.home[card / 13] == card % 13;
        for to in 0..7 { if this.fits_column(card, to) { fits = true; } }
        if fits { return ["s", "s", "There's still one for you in the pile."]; }
    }
    ()
}

// The cards that come to the top when the pile is gone through, and once more from its start
fn pile_shows() {
    let order = this.waste; let i = this.stock.len() - 1; while i >= 0 { order.push(this.stock[i]); i -= 1; }
    let all = []; let n = order.len(); if n == 0 { return all; }
    for first in [this.waste.len(), 0] { let at = first; while at < n { at = min(n, at + level().draw); all.push(order[at - 1]); } }
    all
}

fn left(i) { 0.011 + i * 0.1405 }

fn wide() { 0.134 }

fn home_spot(suit) { [left(3 + suit), 0.015, wide(), high()] }
fn high() { 0.187 }

// How far apart a column's open cards are, so a long one still fits.
fn gap(i) {
    let count = this.up[i].len();
    if count < 2 { return 0.06; }
    min(0.06, (tall() - high() - this.down[i].len() * 0.026) / (count - 1))
}

fn top(i, n) { 0.225 + this.down[i].len() * 0.026 + n * this.gap(i) }

fn spots() {
    let list = [];
    list.push(#{ id: "s", x: left(0), y: 0.015, w: wide(), h: high(), label: if this.stock.len() > 0 { "Pile, " + counted(this.stock.len(), "card") } else { "Turn the pile over" } });
    if this.waste.len() > 0 {
        let place = this.waste_place();
        list.push(#{ id: "w", x: place, y: 0.015, w: wide(), h: high(), label: card_name(this.waste[this.waste.len() - 1]), drag: true });
    }
    for suit in 0..4 {
        let label = this.home_label(suit);
        list.push(#{ id: "h" + suit, x: left(3 + suit), y: 0.015, w: wide(), h: high(), label: label, drag: this.home[suit] > 0 });
    }
    for i in 0..7 {
        let count = this.up[i].len();
        if count == 0 { list.push(#{ id: "c" + i, x: left(i), y: 0.225, w: wide(), h: high(), label: "Empty column " + (i + 1) }); }
        for n in 0..count {
            list.push(#{ id: "c" + i + "-" + n, x: left(i), y: this.top(i, n), w: wide(), h: if n + 1 == count { high() } else { this.gap(i) }, label: card_name(this.up[i][n]) + ", column " + (i + 1), drag: true });
        }
    }
    list
}

fn waste_place() { left(1) + min(this.waste.len() - 1, level().draw - 1) * 0.045 }

// The cards a spot picks up.
fn cards_at(id) {
    if id == "w" { return [this.waste[this.waste.len() - 1]]; }
    if id.starts_with("h") {
        let suit = parse_int(id.sub_string(1));
        return if this.home[suit] > 0 { [suit * 13 + this.home[suit] - 1] } else { [] };
    }
    if !id.contains("-") { return []; }
    this.up[column_of(id)].extract(parse_int(id.sub_string(3)))
}

fn take(id, count) {
    if id == "w" { this.waste.pop(); return; }
    if id.starts_with("h") { this.home[parse_int(id.sub_string(1))] -= 1; return; }
    let i = column_of(id);
    for n in 0..count { this.up[i].pop(); }
    if this.up[i].len() == 0 && this.down[i].len() > 0 { this.up[i].push(this.down[i].pop()); }
}

fn fits_column(card, i) {
    let count = this.up[i].len();
    if count == 0 { return card % 13 == 12; }
    let on = this.up[i][count - 1];
    goes_down_on(card, on)
}

fn go_column(id, i) {
    let cards = this.cards_at(id);
    if cards.len() == 0 || column_of(id) == i || !this.fits_column(cards[0], i) { return false; }
    this.take(id, cards.len());
    this.up[i] += cards;
    sound("move");
    true
}

fn on_spot(id) {
    this.tip = ();
    this.dealt = id == "s";
    if id == "s" {
        if this.stock.len() == 0 {
            if this.waste.len() == 0 { return false; }
            while this.waste.len() > 0 { this.stock.push(this.waste.pop()); }
        } else {
            for n in 0..level().draw { if this.stock.len() > 0 { this.waste.push(this.stock.pop()); } }
        }
        sound("deal");
        return true;
    }
    // A tapped card goes wherever it fits: home first, then a column.
    if this.go_home(id) { return true; }
    let from = column_of(id);
    for i in 0..7 { if this.up[i].len() > 0 && this.go_column(id, i) { return true; } }
    // (A king moves to an empty column only when that uncovers something)
    if from >= 0 && this.down[from].len() == 0 && id.ends_with("-0") { return false; }
    for i in 0..7 { if this.up[i].len() == 0 && this.go_column(id, i) { return true; } }
    false
}

fn on_drop(id, over) {
    this.tip = ();
    this.dealt = false;
    if over.starts_with("h") { return this.go_home(id); }
    let to = column_of(over);
    to >= 0 && this.go_column(id, to)
}

// The place dragged cards would go to if they were let go now, or ()
fn landing(held) {
    let cards = this.cards_at(held.id); let over = held.over ?? "";
    if cards.is_empty() { return (); }
    if over.starts_with("h") { let suit = cards[0] / 13; return if cards.len() == 1 && !held.id.starts_with("h") && this.home[suit] == cards[0] % 13 { home_spot(suit) } else { () }; }
    let to = column_of(over);
    if to < 0 || to == column_of(held.id) || !this.fits_column(cards[0], to) { return (); }
    [left(to), if this.up[to].is_empty() { 0.225 } else { this.top(to, this.up[to].len() - 1) }]
}

fn all_open() {
    for column in this.down { if column.len() > 0 { return false; } }
    this.stock.len() == 0 && this.waste.len() < 2
}

fn shows(id) { if id == "hint" { return !this.all_open(); } this.all_open() && !this.finishing && this.home != [13, 13, 13, 13] }

fn on_button(id) {
    if id == "hint" {
        if this.tip != () { if this.tip.more { return false; } this.tip.more = true; sound("idea"); return "keep"; }
        let best = this.best_move();
        this.hints = (this.hints ?? 0) + 1;
        this.tip = if best == () { #{ from: "", to: "", more: true, says: "I see nothing good from here. Undo a few and try another way." } } else { #{ from: best[0], to: best[1], more: best[0] == "s", says: best[2] } };
        sound("idea");
        return "keep";
    }
    this.finishing = true;
    true
}

fn on_frame(seconds) {
    let ids = if this.waste.len() > 0 { ["w"] } else { [] };
    for i in 0..7 { if this.up[i].len() > 0 { ids.push("c" + i + "-" + (this.up[i].len() - 1)); } }
    this.finish_cards(seconds, ids)
}

fn finished() { if this.home == [13, 13, 13, 13] { #{ won: true, text: "Every card is home!" + with_hints(this.hints) } } else { false } }

fn status() { if this.tip != () { return this.tip.says; } "Pile: " + this.stock.len() + ". Home: " + this.cards_home() + " of 52" }

fn draw() {
    let w = wide();
    let h = high();
    this.card_fans(1.36);
    if this.stock.len() > 0 { card_back(left(0), 0.015, w, h); } else {
        dent(left(0), 0.015, w, h, 0.014, "slot");
        ring(left(0) + w * 0.25, 0.015 + h * 0.32, w * 0.5, w * 0.5, 0.01, "ink");
    }
    let held = drag();
    let moving = if held == () { "" } else { held.id };
    let count = this.waste.len() - (if moving == "w" { 1 } else { 0 });
    let shown = min(this.waste.len(), level().draw);
    // The one under what shows is there too, for when the top one leaves.
    if this.waste.len() > shown { playing_card(this.waste[this.waste.len() - shown - 1], left(1), 0.015, w, h); }
    for n in 0..shown {
        let at = this.waste.len() - shown + n;
        if at < count { move_card(this.waste[at], left(1) + n * 0.045, 0.015, w, h, if this.dealt == true { left(0) } else { left(1) + n * 0.045 }, 0.015); }
    }
    for suit in 0..4 { this.draw_home(suit, this.home[suit] - (if moving == "h" + suit { 1 } else { 0 })); }
    let from = column_of(moving);
    for i in 0..7 {
        let x = left(i);
        if this.down[i].len() + this.up[i].len() == 0 { dent(x, 0.225, w, h, 0.014, "slot"); }
        for n in 0..this.down[i].len() { card_back(x, 0.225 + n * 0.026, w, h); }
        let open = if i == from { parse_int(moving.sub_string(3)) } else { this.up[i].len() };
        for n in 0..open { move_card(this.up[i][n], x, this.top(i, n), w, h); }
    }
    // Where letting go now would put them
    if moving != "" { let to = this.landing(held); if to != () { let by = 0.002 + 0.003 * wave(2.0, 0); frame(to[0] - by, to[1] - by, wide() + by * 2.0, high() + by * 2.0, 0.02, 0.012, "hint2"); } }
    if moving != "" {
        let x = if moving == "w" { this.waste_place() } else if from >= 0 { left(from) } else { left(3 + parse_int(moving.sub_string(1))) };
        let y = if from >= 0 { this.top(from, parse_int(moving.sub_string(3))) } else { 0.015 };
        let n = 0;
        for card in this.cards_at(moving) {
            hold_card(card, x + held.dx, y + held.dy + n * 0.06, w, h);
            n += 1;
        }
    }
    if !this.all_open() {
        draw_nudge(if this.tip != () { this.tip.says } else { "" + this.cards_home() + " of 52 home" });
        if this.tip != () {
            for s in this.spots() {
                // (A column's place to go is its last card)
                let here = s.id == this.tip.from || (this.tip.more && (s.id == this.tip.to || (this.tip.to.starts_with("c") && column_of(s.id) == column_of(this.tip.to) && s.id.ends_with("-" + (this.up[column_of(s.id)].len() - 1)))));
                if here { let by = 0.003 + 0.004 * wave(1.6, 0); frame(s.x - by, s.y - by, s.w + by * 2.0, s.h + by * 2.0, 0.02, 0.012, if s.id == this.tip.from { "hint" } else { "hint2" }); }
            }
        }
    }
}

// On a phone held sideways: the columns, a little shorter so that they're larger, then the piles and the hint beside them
fn tall() { if is_sideways() { 0.88 } else { 1.12 } }
fn sideways() { [[0.0, 0.215, 1.0, 0.9], [0.0, 0.0, 1.0, 0.21], [0.0, 1.14, 1.0, 0.35]] }
