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
        let label = ["Spades", "Hearts", "Clubs", "Diamonds"][suit] + ", " + this.home[suit] + " cards";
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

// The column a spot's id is in, or -1.
fn column_of(id) { if id.starts_with("c") { parse_int(id.sub_string(1, 1)) } else { -1 } }

// The cards a spot picks up.
fn cards_at(id) {
    if id == "w" { return [this.waste[this.waste.len() - 1]]; }
    if id.starts_with("h") {
        let suit = parse_int(id.sub_string(1));
        return if this.home[suit] > 0 { [suit * 13 + this.home[suit] - 1] } else { [] };
    }
    if !id.contains("-") { return []; }
    this.up[this.column_of(id)].extract(parse_int(id.sub_string(3)))
}

fn take(id, count) {
    if id == "w" { this.waste.pop(); return; }
    if id.starts_with("h") { this.home[parse_int(id.sub_string(1))] -= 1; return; }
    let i = this.column_of(id);
    for n in 0..count { this.up[i].pop(); }
    if this.up[i].len() == 0 && this.down[i].len() > 0 { this.up[i].push(this.down[i].pop()); }
}

fn fits_home(card) { this.home[card / 13] == card % 13 }

fn fits_column(card, i) {
    let count = this.up[i].len();
    if count == 0 { return card % 13 == 12; }
    let on = this.up[i][count - 1];
    on % 13 == card % 13 + 1 && (on / 13) % 2 != (card / 13) % 2
}

fn go_home(id) {
    let cards = this.cards_at(id);
    if id.starts_with("h") || cards.len() != 1 || !this.fits_home(cards[0]) { return false; }
    this.take(id, 1);
    this.home[cards[0] / 13] += 1;
    burst(left(3 + cards[0] / 13) + wide() / 2, 0.015 + high() / 2, "glow", 10);
    sound("home");
    true
}

fn go_column(id, i) {
    let cards = this.cards_at(id);
    if cards.len() == 0 || this.column_of(id) == i || !this.fits_column(cards[0], i) { return false; }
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
    let from = this.column_of(id);
    for i in 0..7 { if this.up[i].len() > 0 && this.go_column(id, i) { return true; } }
    // (A king moves to an empty column only when that uncovers something)
    if from >= 0 && this.down[from].len() == 0 && id.ends_with("-0") { return false; }
    for i in 0..7 { if this.up[i].len() == 0 && this.go_column(id, i) { return true; } }
    false
}

fn on_drop(id, over) {
    this.dealt = false;
    if over.starts_with("h") { return this.go_home(id); }
    let to = this.column_of(over);
    to >= 0 && this.go_column(id, to)
}

fn all_open() {
    for column in this.down { if column.len() > 0 { return false; } }
    this.stock.len() == 0 && this.waste.len() < 2
}

fn shows(id) { this.all_open() && !this.finishing }

fn on_button(id) { this.finishing = true; true }

fn on_frame(seconds) {
    if !this.finishing { return false; }
    this.wait -= seconds;
    if this.wait > 0.0 { return true; }
    this.wait = 0.07;
    if this.waste.len() > 0 && this.go_home("w") { return true; }
    for i in 0..7 { if this.up[i].len() > 0 && this.go_home("c" + i + "-" + (this.up[i].len() - 1)) { return true; } }
    this.finishing = false;
    true
}

fn finished() { this.home == [13, 13, 13, 13] }

fn status() { "Pile: " + this.stock.len() + ". Home: " + (this.home[0] + this.home[1] + this.home[2] + this.home[3]) + " of 52" }

// Goos who follow the game from the far side of the table, under any cards that reach that far
fn audience(bottom) {
    let up = 0;
    for n in this.home { up += n; }
    let glad = changed("up", up);
    for i in 0..3 {
        let s = [0.13, 0.17, 0.12][i];
        let hop = abs(wave(9.0, i * 1.1)) * 0.03 * if up == 52 { 1.0 } else { glad };
        goo(#{ name: "fan" + i, x: [0.27, 0.42, 0.62][i], y: bottom - s * 0.98 - hop, size: s, color: ["fan1", "fan2", "fan3"][i], mood: if up == 52 || glad > 0.05 { "joy" } else if i == 2 && up < 4 { "sleepy" } else { "happy" }, clear: 0.35 });
    }
}

fn draw() {
    let w = wide();
    let h = high();
    this.audience(1.36);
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
    for suit in 0..4 {
        let x = left(3 + suit);
        let have = this.home[suit] - (if moving == "h" + suit { 1 } else { 0 });
        if have > 0 { if have > 1 { playing_card(suit * 13 + have - 2, x, 0.015, w, h); }
            move_card(suit * 13 + have - 1, x, 0.015, w, h); } else {
            dent(x, 0.015, w, h, 0.014, "slot");
            plain_sign(["spade", "heart", "club", "diamond"][suit], x + w * 0.24, 0.015 + h / 2 - w * 0.26, w * 0.52, w * 0.52, fade("#ffffff", 0.3));
        }
    }
    let from = this.column_of(moving);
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
