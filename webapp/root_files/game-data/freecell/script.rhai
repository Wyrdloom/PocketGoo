// FreeCell: every card is face up, and four free cells hold one each.
// `columns` has the cards, last on top. `cells` is what each free cell holds, or -1. `home` is how many each suit has built.

fn start(puzzle) {
    let columns = [[], [], [], [], [], [], [], []];
    let i = 0;
    // (A demo's deals are ones the hints were seen to win)
    let deal = if demo() { pick(watch_deals()) } else { () };
    let cards = [];
    if deal == () { cards = deck(); } else { for c in 0..52 { cards.push(c); } cards = shuffled(cards, deal); }
    for card in cards { columns[i % 8].push(card); i += 1; }
    #{ columns: columns, cells: [-1, -1, -1, -1], home: [0, 0, 0, 0], finishing: false, wait: 0.0, tip: (), hints: 0, way: [], way_home: 0, way_worth: 0, think: (), deal: deal }
}

/* ---- A demo: it thinks as a hint does, shows the move, and makes it. Now and then it tries another, and takes it back ---- */
fn watch_deals() { [64, 28, 32, 31, 35, 73, 74, 40] }
fn watch_key() { "" + this.deal }
fn next_press() {
    // (A deal that goes on far too long is given up, so the demo never goes around for good)
    this.turns = (this.turns ?? 0) + 1;
    if this.turns > 600 { return "next"; }
    if this.finishing || this.think != () { return (); }
    // A move that wasn't a good idea, after a look at it, goes back
    if this.wrong != () {
        let was = this.wrong;
        this.wrong = ();
        this.columns = was.columns; this.cells = was.cells; this.home = was.home;
        this.tip = ();
        sound("undo");
        return ["wait", this.demo_ponder(0.8)];
    }
    if this.in_order() { return ["spot", "finish"]; }
    if this.tip == () { this.begin_thinking(); return (); }
    let from = this.tip.from; let to = this.tip.to;
    if from == "" { return "next"; }
    this.tip.more = true;
    if this.turns > 4 && this.demo_slips(0.1) {
        let other = this.other_move(from, to);
        if other != () {
            this.wrong = this.board();
            return #{ act: ["carry", other[0], other[1]], aim: this.demo_ponder(0.7), rest: this.demo_ponder(1.2) };
        }
    }
    if to.starts_with("h") { return #{ act: ["spot", from], aim: this.demo_ponder(0.6), rest: 0.25 }; }
    if to.starts_with("c") { let i = column_of(to); let n = this.columns[i].len(); if n > 0 { to += "-" + (n - 1); } }
    #{ act: ["carry", from, to], aim: this.demo_ponder(0.6), rest: 0.25 }
}
// Another move that a person might well try: cards onto another column, or a card put aside, but not the hint's
fn other_move(from, to) {
    let onto = []; let aside = [];
    for m in this.every_move() {
        if m[0] == 3 {
            let id = "c" + m[1] + "-" + m[2]; let n = this.columns[m[3]].len();
            // (A whole column to an empty one would change nothing)
            if (id != from || "c" + m[3] != to) && (n > 0 || m[2] > 0) { onto.push([id, "c" + m[3] + if n > 0 { "-" + (n - 1) } else { "" }]); }
        } else if m[0] == 4 {
            let id = "c" + m[1] + "-" + m[2];
            if id != from || !to.starts_with("f") { aside.push([id, "f" + m[3]]); }
        }
    }
    let some = if onto.len() > 0 && (aside.len() == 0 || random() < 0.7) { onto } else { aside };
    if some.len() == 0 { () } else { some[random(some.len())] }
}

/* ---- Hints: first the card to look at, then the move ---- */
// A hint thinks on a board of its own, `b`: columns, cells, and home. rule() is a simple way to play: home first, then dig for the
// card home needs that's the least trouble to reach. A hint tries every move there is with the rule played to its end after it,
// and takes what leaves the best board, one move a frame (`think`), so nothing stops for it. `way` is what it found, as
// [board number, move], and stays until something better is found, so following hints always gets somewhere. A move is [what, from, card, to]: 0 a cell's card goes home, 1 a column's
// does, 2 a cell's goes on a column, 3 a column's cards from one on go on another column, 4 a column's last goes in a cell.

fn number_of(b) { let n = 7; for column in b.columns { n = (n * 31 + 60) % 1000000007; for card in column { n = (n * 61 + card + 1) % 1000000007; } } for card in b.cells { n = (n * 61 + card + 2) % 1000000007; } n }
fn cards_in(home) { home[0] + home[1] + home[2] + home[3] }
fn run_of(column) { let n = column.len() - 1; while n > 0 && goes_down_on(column[n], column[n - 1]) { n -= 1; } n }
fn last_cards(b) { let all = []; for column in b.columns { all.push(if column.len() == 0 { -1 } else { column[column.len() - 1] }); } all }
fn open_cells() { let n = 0; for card in this.cells { if card < 0 { n += 1; } } n }
fn empty_columns() { let n = 0; for column in this.columns { if column.len() == 0 { n += 1; } } n }
fn room_for(to, last, open, empty) { let most = open + 1; for k in 0..(empty - if last[to] < 0 { 1 } else { 0 }) { most *= 2; } most }

fn goes_home(card, safe) {
    let suit = card / 13; let n = card % 13;
    this.home[suit] == n && (!safe || n < 2 || (this.home[(suit + 1) % 4] >= n - 1 && this.home[(suit + 3) % 4] >= n - 1))
}
fn rule() {
    let last = last_cards(this);
    for safe in [true, false] {
        for k in 0..4 { if this.cells[k] >= 0 && this.goes_home(this.cells[k], safe) { return [0, k, 0, 0]; } }
        for i in 0..8 { if last[i] >= 0 && this.goes_home(last[i], safe) { return [1, i, 0, 0]; } }
    }
    // What digging out each card costs in free cells, and how deep it is
    let least = 9999; let i = -1; let at = 0;
    for c in 0..8 {
        let column = this.columns[c]; let count = column.len();
        for n in 0..count {
            let card = column[n]; if card % 13 != this.home[card / 13] { continue; }
            let ends = []; for k in 0..8 { if k != c && last[k] >= 0 { ends.push(last[k]); } }
            let cost = 0; let q = count - 1;
            while q > n {
                let x = column[q]; let fits = false; for e in ends { if goes_down_on(x, e) { fits = true; break; } }
                if q > n + 1 && goes_down_on(x, column[q - 1]) { let on = false; for e in ends { if goes_down_on(column[q - 1], e) { on = true; break; } } if on { q -= 1; continue; } }
                if fits { ends.push(x); } else { cost += 1; }
                q -= 1;
            }
            let much = cost * 100 + count - 1 - n; if much < least { least = much; i = c; at = n; }
        }
    }
    if i < 0 { return (); }
    for k in 0..4 { let card = this.cells[k]; if card >= 0 { for to in 0..8 { if to != i && last[to] >= 0 && goes_down_on(card, last[to]) { return [2, k, 0, to]; } } } }
    let column = this.columns[i]; let count = column.len(); let first = max(run_of(column), at + 1); let open = this.open_cells(); let empty = this.empty_columns();
    for n in first..count { for to in 0..8 { if to != i && last[to] >= 0 && goes_down_on(column[n], last[to]) && count - n <= room_for(to, last, open, empty) { return [3, i, n, to]; } } }
    let to = last.index_of(-1);
    if to >= 0 && count - first > 1 && count - first <= room_for(to, last, open, empty) { return [3, i, first, to]; }
    let k = this.cells.index_of(-1); if k >= 0 { return [4, i, count - 1, k]; }
    if to >= 0 { return [3, i, count - 1, to]; }
    ()
}
fn do_move(m) {
    switch m[0] {
        0 => { this.home[this.cells[m[1]] / 13] += 1; this.cells[m[1]] = -1; }
        1 => { let card = this.columns[m[1]].pop(); this.home[card / 13] += 1; }
        2 => { this.columns[m[3]].push(this.cells[m[1]]); this.cells[m[1]] = -1; }
        3 => { let some = this.columns[m[1]].extract(m[2]); this.columns[m[1]].truncate(m[2]); this.columns[m[3]] += some; }
        _ => { this.cells[m[3]] = this.columns[m[1]].pop(); }
    }
}
fn every_move() {
    let all = []; let last = last_cards(this); let open = this.open_cells(); let empty = this.empty_columns();
    for i in 0..8 {
        let column = this.columns[i]; let count = column.len(); if count == 0 { continue; }
        for n in run_of(column)..count { let bare = n == 0; for to in 0..8 {
            if to == i || (last[to] < 0 && bare) || (last[to] >= 0 && !goes_down_on(column[n], last[to])) || count - n > room_for(to, last, open, empty) { continue; }
            if last[to] < 0 { bare = true; }
            all.push([3, i, n, to]);
        } }
        let k = this.cells.index_of(-1); if k >= 0 { all.push([4, i, count - 1, k]); }
    }
    for k in 0..4 { let card = this.cells[k]; if card >= 0 { let bare = false; for to in 0..8 { if last[to] >= 0 && !goes_down_on(card, last[to]) || (last[to] < 0 && bare) { continue; } if last[to] < 0 { bare = true; } all.push([2, k, 0, to]); } } }
    all
}
// How good a board is: cards at home, then free cells and empty columns, and how little lies on the cards home needs
fn worth() {
    let n = cards_in(this.home) * 10 + this.open_cells() * 5;
    for column in this.columns { let count = column.len(); if count == 0 { n += 10; } for k in 0..count { let card = column[k]; if card % 13 == this.home[card / 13] { n -= count - 1 - k; } } }
    n
}
// Does a move and then plays by the rule. Gives the moves up to the best board on the way, how good it is, and the cards at home
fn play_out(b, m) {
    let way = []; let keep = 0; let most = -9999; let home = 0;
    while m != () && way.len() < 150 {
        way.push(m); b.do_move(m);
        let worth = b.worth(); if worth > most { most = worth; keep = way.len(); home = cards_in(b.home); }
        m = b.rule();
    }
    way.truncate(keep); #{ way: way, worth: most, home: home }
}
fn board() { #{ columns: this.columns, cells: this.cells, home: this.home } }
fn begin_thinking() {
    let b = this.board(); let now = number_of(b); let old = this.way ?? [];
    let best = #{ way: [], worth: b.worth(), home: cards_in(b.home) };
    for i in 0..old.len() { if old[i][0] == now { best = #{ way: old.extract(i).map(|s| s[1]), worth: this.way_worth, home: this.way_home }; break; } }
    let moves = [];
    if best.home < 52 { let first = b.rule(); if first != () { moves.push(first); } if first == () || first[0] > 1 { moves += b.every_move(); } }
    this.think = #{ moves: moves, best: best };
    this.tip = #{ look: "", from: "", to: "", more: true, says: "Let me think..." };
}
// One more move to look at. After the last, the hint is there
fn think_on() {
    let t = this.think;
    if t.moves.len() > 0 {
        let then = play_out(this.board(), t.moves[0]); this.think.moves.remove(0);
        if then.home == 52 { this.think.moves = []; }
        if then.worth > t.best.worth || then.home == 52 { this.think.best = then; }
        return;
    }
    this.think = (); let best = t.best;
    let b = this.board(); this.way = []; this.way_home = best.home; this.way_worth = best.worth;
    for m in best.way { this.way.push([number_of(b), m]); b.do_move(m); }
    let tip = this.best_move();
    this.tip = if tip == () { #{ look: "", from: "", to: "", more: true, says: "I see nothing good from here. Undo a few and try another way." } } else { tip + #{ more: false } };
    sound("idea");
}
// What helps now, as #{ look, from, to, says }, or nothing
fn best_move() {
    if this.way.len() == 0 { return (); }
    let m = this.way[0][1]; let i = m[1];
    let from = if m[0] == 0 || m[0] == 2 { "f" + i } else { "c" + i + "-" + if m[0] == 3 { m[2] } else { this.columns[i].len() - 1 } };
    if m[0] < 2 { return #{ look: from, from: from, to: "h" + this.cards_at(from)[0] / 13, says: "This one can go home." }; }
    // It leads to the next card that goes home from a column
    let look = from; let says = if m[0] == 2 { "This would free a cell." } else { "Moving this one helps." };
    let b = this.board();
    for step in this.way { let does = step[1]; if does[0] < 2 { let card = if does[0] == 0 { b.cells[does[1]] } else { b.columns[does[1]][b.columns[does[1]].len() - 1] }; for c in 0..8 { let n = this.columns[c].index_of(card); if n >= 0 && n < this.columns[c].len() - 1 && c == i && m[0] > 2 { look = "c" + c + "-" + n; says = "Home needs this one. Dig it out."; } } break; } b.do_move(does); }
    if this.way_home == 52 { says += " This way wins!"; }
    #{ look: look, from: from, to: if m[0] == 4 { "f" + m[3] } else { "c" + m[3] }, says: says }
}
// The cards that can go home from where they are: those in the free cells, and each column's last
fn ends() {
    let ids = []; for i in 0..4 { if this.cells[i] >= 0 { ids.push("f" + i); } }
    for i in 0..8 { if this.columns[i].len() > 0 { ids.push("c" + i + "-" + (this.columns[i].len() - 1)); } }
    ids
}

fn left(i) { 0.01 + i * 0.1235 }

fn wide() { 0.118 }

fn home_spot(suit) { [left(4 + suit), 0.015, wide(), high()] }
fn high() { 0.165 }

fn gap(i) { let count = this.columns[i].len(); if count < 2 { 0.07 } else { min(0.07, (tall() - high()) / (count - 1)) } }

fn spots() {
    let list = [];
    for i in 0..4 {
        let card = this.cells[i];
        list.push(#{ id: "f" + i, x: left(i), y: 0.015, w: wide(), h: high(), label: if card < 0 { "Free cell " + (i + 1) } else { card_name(card) + ", free cell " + (i + 1) }, drag: card >= 0 });
    }
    for suit in 0..4 { list.push(#{ id: "h" + suit, x: left(4 + suit), y: 0.015, w: wide(), h: high(), label: this.home_label(suit) }); }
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

// Where the run at the end of a column begins.
fn run_from(i) {
    let column = this.columns[i];
    let n = column.len() - 1;
    while n > 0 && goes_down_on(column[n], column[n - 1]) { n -= 1; }
    n
}

fn cards_at(id) {
    if id.starts_with("f") {
        let card = this.cells[parse_int(id.sub_string(1))];
        return if card < 0 { [] } else { [card] };
    }
    if !id.contains("-") { return []; }
    let i = column_of(id);
    let n = parse_int(id.sub_string(3));
    if n < this.run_from(i) { return []; }
    this.columns[i].extract(n)
}

fn take(id, count) {
    if id.starts_with("f") { this.cells[parse_int(id.sub_string(1))] = -1; return; }
    let i = column_of(id);
    for n in 0..count { this.columns[i].pop(); }
}

fn can_go(id, to) {
    let cards = this.cards_at(id);
    if cards.len() == 0 || column_of(id) == to { return false; }
    // As many cards can move together as could one at a time, through the free cells and empty columns.
    let most = 1;
    for card in this.cells { if card < 0 { most += 1; } }
    for i in 0..8 { if i != to && this.columns[i].len() == 0 { most *= 2; } }
    if cards.len() > most { return false; }
    let count = this.columns[to].len();
    if count > 0 && !goes_down_on(cards[0], this.columns[to][count - 1]) { return false; }
    true
}
fn go_column(id, to) {
    if !this.can_go(id, to) { return false; }
    let cards = this.cards_at(id);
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
    this.tip = (); this.think = ();
    if this.go_home(id) { return true; }
    for i in 0..8 { if this.columns[i].len() > 0 && this.go_column(id, i) { return true; } }
    let from = column_of(id);
    let whole = from >= 0 && id.ends_with("-0");
    if !whole { for i in 0..8 { if this.columns[i].len() == 0 && this.go_column(id, i) { return true; } } }
    if from >= 0 { for i in 0..4 { if this.go_cell(id, i) { return true; } } }
    false
}

fn on_drop(id, over) {
    this.tip = (); this.think = ();
    if over.starts_with("h") { return this.go_home(id); }
    if over.starts_with("f") { return this.go_cell(id, parse_int(over.sub_string(1))); }
    let to = column_of(over);
    to >= 0 && this.go_column(id, to)
}

// The place dragged cards would go to if they were let go now, or ()
fn landing(held) {
    let cards = this.cards_at(held.id); let over = held.over ?? "";
    if cards.is_empty() { return (); }
    if over.starts_with("h") { let suit = cards[0] / 13; return if cards.len() == 1 && this.home[suit] == cards[0] % 13 { [left(4 + suit), 0.015] } else { () }; }
    if over.starts_with("f") { let i = parse_int(over.sub_string(1)); return if cards.len() == 1 && this.cells[i] < 0 { [left(i), 0.015] } else { () }; }
    let to = column_of(over);
    if to < 0 || !this.can_go(held.id, to) { return (); }
    [left(to), 0.205 + max(this.columns[to].len() - 1, 0) * this.gap(to)]
}

// Every column in order means the rest can go home by itself.
fn in_order() {
    for column in this.columns { for n in 1..column.len() { if column[n] % 13 > column[n - 1] % 13 { return false; } } }
    true
}

fn shows(id) { if id == "hint" { !this.in_order() } else { this.in_order() && !this.finishing && this.home != [13, 13, 13, 13] } }

fn on_button(id) {
    if id == "hint" {
        if this.tip != () { if this.tip.more { return false; } this.tip.more = true; sound("idea"); return "keep"; }
        this.hints = (this.hints ?? 0) + 1;
        this.begin_thinking();
        return "keep";
    }
    this.tip = (); this.think = (); this.finishing = true;
    true
}

fn on_frame(seconds) {
    if this.think != () { this.think_on(); return true; }
    this.finish_cards(seconds, this.ends())
}

fn finished() { if this.home == [13, 13, 13, 13] { #{ won: true, text: "Every card is home!" + with_hints(this.hints) } } else { false } }

fn status() { if this.tip != () { return this.tip.says; } "Home: " + this.cards_home() + " of 52" }

fn draw() {
    let w = wide();
    let h = high();
    this.card_fans(1.32);
    let held = drag();
    let moving = if held == () { "" } else { held.id };
    for i in 0..4 {
        if this.cells[i] >= 0 && moving != "f" + i { move_card(this.cells[i], left(i), 0.015, w, h); } else { dent(left(i), 0.015, w, h, 0.012, "slot"); }
    }
    for suit in 0..4 { this.draw_home(suit, this.home[suit]); }
    let from = column_of(moving);
    for i in 0..8 {
        let count = if i == from { parse_int(moving.sub_string(3)) } else { this.columns[i].len() };
        if count == 0 { dent(left(i), 0.205, w, h, 0.012, "slot"); }
        let gap = this.gap(i);
        for n in 0..count { move_card(this.columns[i][n], left(i), 0.205 + n * gap, w, h); }
    }
    // Where letting go now would put them
    if moving != "" { let to = this.landing(held); if to != () { let by = 0.002 + 0.003 * wave(2.0, 0); frame(to[0] - by, to[1] - by, wide() + by * 2.0, high() + by * 2.0, 0.02, 0.012, "hint2"); } }
    if moving != "" {
        let x = if from >= 0 { left(from) } else { left(parse_int(moving.sub_string(1))) };
        let y = if from >= 0 { 0.205 + parse_int(moving.sub_string(3)) * this.gap(from) } else { 0.015 };
        let n = 0;
        for card in this.cards_at(moving) {
            hold_card(card, x + held.dx, y + held.dy + n * 0.07, w, h);
            n += 1;
        }
    }
    if !this.in_order() {
        draw_nudge(if this.tip != () { this.tip.says } else { "" + this.cards_home() + " of 52 home" });
        if this.tip != () {
            for s in this.spots() {
                let from = s.id == if this.tip.more { this.tip.from } else { this.tip.look };
                // (A column's place to go is its last card)
                let to = this.tip.more && (s.id == this.tip.to || (this.tip.to.starts_with("c") && column_of(s.id) == column_of(this.tip.to) && s.id.ends_with("-" + (this.columns[column_of(s.id)].len() - 1))));
                if from || to { let by = 0.003 + 0.004 * wave(1.6, 0); frame(s.x - by, s.y - by, s.w + by * 2.0, s.h + by * 2.0, 0.02, 0.012, if from { "hint" } else { "hint2" }); }
            }
        }
    }
}

// On a phone held sideways: the columns, a little shorter so that they're larger, then the cells, the piles, and the hint beside them
fn tall() { if is_sideways() { 0.85 } else { 1.08 } }
fn sideways() { [[0.0, 0.195, 1.0, 0.87], [0.0, 0.0, 1.0, 0.19], [0.0, 1.1, 1.0, 0.35]] }
