// Klondike: build each suit from ace to king. Columns go down in alternating colors.
// `down` and `up` are each column's covered and open cards, last on top. `home` is how many cards each suit has built.

fn start(puzzle) {
    let cards = deck();
    let down = [];
    let up = [];
    for i in 0..7 {
        let column = [];
        for j in 0..i { column.push(cards.pop()); }
        down.push(column);
        up.push([cards.pop()]);
    }
    #{ stock: cards, waste: [], home: [0, 0, 0, 0], down: down, up: up, finishing: false, wait: 0.0 }
}

fn left(i) { 0.011 + i * 0.1405 }

fn wide() { 0.134 }

fn home_spot(suit) { [left(3 + suit), 0.015, wide(), high()] }
fn high() { 0.187 }

// How far apart a column's open cards are, so a long one still fits.
fn gap(i) {
    let count = this.up[i].len();
    if count < 2 { return 0.06; }
    min(0.06, (1.12 - high() - this.down[i].len() * 0.026) / (count - 1))
}

fn top(i, n) { 0.225 + this.down[i].len() * 0.026 + n * this.gap(i) }

fn spots() {
    let list = [];
    list.push(#{ id: "s", x: left(0), y: 0.015, w: wide(), h: high(), label: if this.stock.len() > 0 { "Pile, " + this.stock.len() + " cards" } else { "Turn the pile over" } });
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
    this.dealt = false;
    if over.starts_with("h") { return this.go_home(id); }
    let to = column_of(over);
    to >= 0 && this.go_column(id, to)
}

fn all_open() {
    for column in this.down { if column.len() > 0 { return false; } }
    this.stock.len() == 0 && this.waste.len() < 2
}

fn shows(id) { this.all_open() && !this.finishing }

fn on_button(id) { this.finishing = true; true }

fn on_frame(seconds) {
    let ids = if this.waste.len() > 0 { ["w"] } else { [] };
    for i in 0..7 { if this.up[i].len() > 0 { ids.push("c" + i + "-" + (this.up[i].len() - 1)); } }
    this.finish_cards(seconds, ids)
}

fn finished() { this.home == [13, 13, 13, 13] }

fn status() { "Pile: " + this.stock.len() + ". Home: " + this.cards_home() + " of 52" }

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
    if moving != "" {
        let x = if moving == "w" { this.waste_place() } else if from >= 0 { left(from) } else { left(3 + parse_int(moving.sub_string(1))) };
        let y = if from >= 0 { this.top(from, parse_int(moving.sub_string(3))) } else { 0.015 };
        let n = 0;
        for card in this.cards_at(moving) {
            hold_card(card, x + held.dx, y + held.dy + n * 0.06, w, h);
            n += 1;
        }
    }
}
