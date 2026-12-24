// FreeCell: every card is face up, and four free cells hold one each.
// `columns` has the cards, last on top. `cells` is what each free cell holds, or -1. `home` is how many each suit has built.

fn start(puzzle) {
    let columns = [[], [], [], [], [], [], [], []];
    let i = 0;
    for card in deck() { columns[i % 8].push(card); i += 1; }
    #{ columns: columns, cells: [-1, -1, -1, -1], home: [0, 0, 0, 0], finishing: false, wait: 0.0 }
}

fn left(i) { 0.01 + i * 0.1235 }

fn wide() { 0.118 }

fn high() { 0.165 }

fn gap(i) { let count = this.columns[i].len(); if count < 2 { 0.07 } else { min(0.07, (1.08 - high()) / (count - 1)) } }

fn spots() {
    let list = [];
    for i in 0..4 {
        let card = this.cells[i];
        list.push(#{ id: "f" + i, x: left(i), y: 0.015, w: wide(), h: high(), label: if card < 0 { "Free cell " + (i + 1) } else { card_name(card) + ", free cell " + (i + 1) }, drag: card >= 0 });
    }
    for suit in 0..4 { list.push(#{ id: "h" + suit, x: left(4 + suit), y: 0.015, w: wide(), h: high(), label: ["Spades", "Hearts", "Clubs", "Diamonds"][suit] + ", " + this.home[suit] + " cards" }); }
    for i in 0..8 {
        let count = this.columns[i].len();
        if count == 0 { list.push(#{ id: "c" + i, x: left(i), y: 0.205, w: wide(), h: high(), label: "Empty column " + (i + 1) }); }
        let gap = this.gap(i);
        let free = this.run_from(i);
        for n in 0..count {
            list.push(#{ id: "c" + i + "-" + n, x: left(i), y: 0.205 + n * gap, w: wide(), h: if n + 1 == count { high() } else { gap }, label: card_name(this.columns[i][n]) + ", column " + (i + 1), drag: n >= free });
        }
    }
    list
}

fn goes_on(card, on) { on % 13 == card % 13 + 1 && (on / 13) % 2 != (card / 13) % 2 }

// Where the run at the end of a column begins.
fn run_from(i) {
    let column = this.columns[i];
    let n = column.len() - 1;
    while n > 0 && goes_on(column[n], column[n - 1]) { n -= 1; }
    n
}

fn column_of(id) { if id.starts_with("c") { parse_int(id.sub_string(1, 1)) } else { -1 } }

fn cards_at(id) {
    if id.starts_with("f") {
        let card = this.cells[parse_int(id.sub_string(1))];
        return if card < 0 { [] } else { [card] };
    }
    if !id.contains("-") { return []; }
    let i = this.column_of(id);
    let n = parse_int(id.sub_string(3));
    if n < this.run_from(i) { return []; }
    this.columns[i].extract(n)
}

fn take(id, count) {
    if id.starts_with("f") { this.cells[parse_int(id.sub_string(1))] = -1; return; }
    let i = this.column_of(id);
    for n in 0..count { this.columns[i].pop(); }
}

fn go_home(id) {
    let cards = this.cards_at(id);
    if cards.len() != 1 || this.home[cards[0] / 13] != cards[0] % 13 { return false; }
    this.take(id, 1);
    this.home[cards[0] / 13] += 1;
    burst(left(4 + cards[0] / 13) + wide() / 2, 0.015 + high() / 2, "glow", 10);
    sound("home");
    true
}

fn go_column(id, to) {
    let cards = this.cards_at(id);
    if cards.len() == 0 || this.column_of(id) == to { return false; }
    // As many cards can move together as could one at a time, through the free cells and empty columns.
    let most = 1;
    for card in this.cells { if card < 0 { most += 1; } }
    for i in 0..8 { if i != to && this.columns[i].len() == 0 { most *= 2; } }
    if cards.len() > most { return false; }
    let count = this.columns[to].len();
    if count > 0 && !goes_on(cards[0], this.columns[to][count - 1]) { return false; }
    this.take(id, cards.len());
    this.columns[to] += cards;
    sound("move");
    true
}

fn go_cell(id, i) {
    let cards = this.cards_at(id);
    if cards.len() != 1 || this.cells[i] >= 0 { return false; }
    this.take(id, 1);
    this.cells[i] = cards[0];
    sound("move");
    true
}

fn on_spot(id) {
    if this.go_home(id) { return true; }
    for i in 0..8 { if this.columns[i].len() > 0 && this.go_column(id, i) { return true; } }
    let from = this.column_of(id);
    let whole = from >= 0 && id.ends_with("-0");
    if !whole { for i in 0..8 { if this.columns[i].len() == 0 && this.go_column(id, i) { return true; } } }
    if from >= 0 { for i in 0..4 { if this.go_cell(id, i) { return true; } } }
    false
}

fn on_drop(id, over) {
    if over.starts_with("h") { return this.go_home(id); }
    if over.starts_with("f") { return this.go_cell(id, parse_int(over.sub_string(1))); }
    let to = this.column_of(over);
    to >= 0 && this.go_column(id, to)
}

// Every column in order means the rest can go home by itself.
fn shows(id) {
    if this.finishing { return false; }
    for column in this.columns { for n in 1..column.len() { if column[n] % 13 > column[n - 1] % 13 { return false; } } }
    true
}

fn on_button(id) { this.finishing = true; true }

fn on_frame(seconds) {
    if !this.finishing { return false; }
    this.wait -= seconds;
    if this.wait > 0.0 { return true; }
    this.wait = 0.07;
    for i in 0..4 { if this.go_home("f" + i) { return true; } }
    for i in 0..8 { if this.columns[i].len() > 0 && this.go_home("c" + i + "-" + (this.columns[i].len() - 1)) { return true; } }
    this.finishing = false;
    true
}

fn finished() { this.home == [13, 13, 13, 13] }

fn status() { "Home: " + (this.home[0] + this.home[1] + this.home[2] + this.home[3]) + " of 52" }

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
    this.audience(1.32);
    let held = drag();
    let moving = if held == () { "" } else { held.id };
    for i in 0..4 {
        if this.cells[i] >= 0 && moving != "f" + i { move_card(this.cells[i], left(i), 0.015, w, h); } else { dent(left(i), 0.015, w, h, 0.012, "slot"); }
    }
    for suit in 0..4 {
        let x = left(4 + suit);
        if this.home[suit] > 0 { if this.home[suit] > 1 { playing_card(suit * 13 + this.home[suit] - 2, x, 0.015, w, h); }
            move_card(suit * 13 + this.home[suit] - 1, x, 0.015, w, h); } else {
            dent(x, 0.015, w, h, 0.012, "slot");
            plain_sign(["spade", "heart", "club", "diamond"][suit], x + w * 0.24, 0.015 + h / 2 - w * 0.26, w * 0.52, w * 0.52, fade("#ffffff", 0.3));
        }
    }
    let from = this.column_of(moving);
    for i in 0..8 {
        let count = if i == from { parse_int(moving.sub_string(3)) } else { this.columns[i].len() };
        if count == 0 { dent(left(i), 0.205, w, h, 0.012, "slot"); }
        let gap = this.gap(i);
        for n in 0..count { move_card(this.columns[i][n], left(i), 0.205 + n * gap, w, h); }
    }
    if moving != "" {
        let x = if from >= 0 { left(from) } else { left(parse_int(moving.sub_string(1))) };
        let y = if from >= 0 { 0.205 + parse_int(moving.sub_string(3)) * this.gap(from) } else { 0.015 };
        let n = 0;
        for card in this.cards_at(moving) {
            hold_card(card, x + held.dx, y + held.dy + n * 0.07, w, h);
            n += 1;
        }
    }
}
