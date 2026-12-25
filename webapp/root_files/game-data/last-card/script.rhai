// Last Card: match the family or the number of the card on the heap, and be the first to empty your hand.
// A card is a number: its family (0 sun, 1 leaf, 2 drop, 3 moon) times 20, and its kind: 0 to 8 for the numbers 1 to 9, then nap,
// turn, splash, and gift. 80 is Any Goo and 81 the Rainbow, which go on everything. 100 more is another of the same card.
// `hands` has everybody's cards, yours first. `heap` is what was played and `pile` what's left, both with the next card last.
// `family` is what the next card has to match, `way` which way around the table play goes, and `phase` what's going on:
// play, drawn (you took a card that fits), family (you choose one), gift (you choose a card to give), call (somebody has one card
// left), and round (it's won). The goos choose with pick_card(), which is only given what everybody can see and their own hand.

fn families() { ["Sun", "Leaf", "Drop", "Moon"] }
fn kind_of(card) { let k = card % 100; if k >= 80 { k - 80 + 13 } else { k % 20 } }
fn family_of(card) { let k = card % 100; if k >= 80 { -1 } else { k / 20 } }
fn kind_name(kind) { if kind < 9 { "" + (kind + 1) } else { ["Nap", "Turnabout", "Splash", "Gift", "Any Goo", "Rainbow"][kind - 9] } }
fn name_of(card) { let f = family_of(card); if f < 0 { kind_name(kind_of(card)) } else { families()[f] + " " + kind_name(kind_of(card)) } }
// How many sit down at a new match (a demo has the whole table, the hardest one)
fn sides() { if demo() { 4 } else { level().goos + 1 } }
// (A demo plays your cards as The King would)
fn goo_of(side) { content("goos")[if side == 0 { 2 } else { side - 1 }] }
fn you(side) { side == 0 && !demo() }
fn who(side) { if side == 0 { if demo() { "Blue" } else { "You" } } else { goo_of(side).who } }

fn start(puzzle) {
    let game = #{ hands: [], heap: [], pile: [], family: 0, way: 1, turn: 0, phase: "play", wait: 1.2, to_say: 0.0, called: true, crowns: [], first: 0, round: 0, card: -1, last_taken: -1, dry: [], quip: "", quip_of: 0, quip_left: 0.0, says: "", winner: -1, over: false, turns: 0 };
    game.crowns.pad(sides(), 0);
    game.deal_round();
    game
}
fn new_deck() {
    let all = [];
    for f in 0..4 { for k in 0..13 { all.push(f * 20 + k); if k < 12 { all.push(100 + f * 20 + k); } } }
    for n in 0..4 { all.push(n * 100 + 80); }
    all + [81, 181]
}
fn deal_round() {
    this.pile = shuffled(new_deck()); this.hands = []; this.dry = [];
    for side in 0..sides() { this.hands.push([]); this.dry.push(-1); }
    for n in 0..7 { for side in 0..sides() { this.hands[side].push(this.pile.pop()); } }
    this.hands[0].sort(|a, b| order_of(a) - order_of(b));
    // (The first card is a number)
    let at = this.pile.len() - 1;
    while kind_of(this.pile[at]) > 8 { at -= 1; }
    let first = this.pile.remove(at);
    this.heap = [first]; this.family = family_of(first); this.way = 1; this.turn = this.first; this.phase = "play"; this.wait = 1.4; this.called = true; this.winner = -1; this.round += 1; this.says = ""; this.turns = 0;
}
fn order_of(card) { (card % 100) * 10 + card / 100 }

/* ---- Rules ---- */
fn top() { this.heap[this.heap.len() - 1] }
fn matches(card, top, family) { let f = family_of(card); f < 0 || f == family || (family_of(top) >= 0 && kind_of(card) == kind_of(top)) }
fn can_play(card) { matches(card, this.top(), this.family) }
fn after(side) { (side + this.way + this.hands.len()) % this.hands.len() }
fn any_fits(side) { for card in this.hands[side] { if this.can_play(card) { return true; } } false }

// Takes cards from the pile, which is made again from the heap when it runs out
fn take_cards(side, count) {
    let got = 0;
    for n in 0..count {
        if this.pile.len() == 0 {
            if this.heap.len() < 2 { break; }
            let last = this.heap.pop(); this.pile = shuffled(this.heap); this.heap = [last];
        }
        this.last_taken = this.pile.pop(); this.hands[side].push(this.last_taken); got += 1;
    }
    if side == 0 { this.hands[0].sort(|a, b| order_of(a) - order_of(b)); }
    if got > 0 { sound("draw"); }
    got
}
// Plays a card. `family` is the one chosen for a card that goes on everything
fn play_card(side, card, family) {
    let at = this.hands[side].index_of(card);
    this.hands[side].remove(at);
    this.heap.push(card); this.dry[side] = -1; this.turns += 1;
    this.family = if family_of(card) < 0 { family } else { family_of(card) };
    this.card = -1; this.says = "";
    let kind = kind_of(card);
    sound(if kind < 9 { "play" } else if kind > 12 { "wild" } else { "act" });
    burst(0.62, 0.68, family_color(this.family), if kind < 9 { 6 } else { 18 });
    if this.hands[side].len() == 0 { this.win_round(side); return; }
    if kind == 12 && this.hands[side].len() > 1 {
        if side == 0 { this.phase = "gift"; return; }
        this.give(side, this.pick_gift(this.hands[side]));
        return;
    }
    this.act(side, kind);
}
fn act(side, kind) {
    let next = this.after(side);
    let skip = false;
    switch kind {
        9 => { this.says = who(next) + if you(next) { " nap for a turn" } else { " naps for a turn" }; skip = true; }
        10 => { this.way = 0 - this.way; next = this.after(side); this.says = "The other way around!"; if this.hands.len() == 2 { skip = true; this.says = "Around, and back to " + if you(side) { "you" } else { who(side) }; } }
        11 => { this.take_cards(next, 2); this.says = who(next) + if you(next) { " get splashed. Two more cards" } else { " gets splashed. Two more cards" }; skip = true; if next > 0 { this.quip_from(next, "ouch"); } }
        14 => { for other in 0..this.hands.len() { if other != side { this.take_cards(other, 1); } } this.says = "Rainbow! A card for everybody else"; }
        _ => {}
    }
    if kind > 8 && side > 0 && kind != 12 { this.quip_from(side, "act"); }
    this.turn = next;
    if skip { this.turn = this.after(next); }
    this.check_last(side);
}
fn give(side, card) {
    let to = this.after(side);
    this.hands[side].remove(this.hands[side].index_of(card)); this.hands[to].push(card);
    this.hands[0].sort(|a, b| order_of(a) - order_of(b));
    this.says = who(side) + (if you(side) { " give " } else { " gives " }) + (if you(to) { "you" } else { who(to) }) + " a card";
    sound("gift");
    this.turn = to;
    this.check_last(side);
}
// Whoever comes down to one card has to say so, and pays with a card for forgetting
fn check_last(side) {
    this.phase = "play"; this.wait = 1.0;
    if this.hands[side].len() != 1 { return; }
    this.phase = "call"; this.card = side;
    if side == 0 { this.called = false; this.to_say = 4.0; }
    else { this.called = random() * 100.0 >= goo_of(side).forgets; this.to_say = if this.called { 1.3 } else { 3.2 }; if this.called { this.quip_from(side, "last"); sound("last"); } }
}
fn end_call(caught) {
    let side = this.card;
    if caught {
        this.take_cards(side, 1);
        this.says = who(side) + " forgot to say it! One more card";
        if side > 0 { this.quip_from(side, "ouch"); } else { this.quip_from(1 + random(this.hands.len() - 1), "caught"); }
        sound("oh");
    }
    this.card = -1; this.phase = "play"; this.wait = 0.9;
}
fn draw_one() {
    this.dry[this.turn] = this.family;
    if this.take_cards(this.turn, 1) == 0 { this.says = "The pile is empty"; this.turn = this.after(this.turn); this.wait = 0.8; return; }
    this.turns += 1;
    this.card = this.last_taken;
    if this.can_play(this.card) { this.phase = "drawn"; this.wait = 0.7; } else { this.card = -1; this.turn = this.after(this.turn); this.wait = 0.8; }
}
fn win_round(side) {
    this.winner = side; this.phase = "round"; this.wait = 1.0; this.crowns[side] += 1; this.first = side;
    this.over = this.crowns[side] == 2;
    if side == 0 { fireworks(["c0", "c1", "c2", "c3"], 0.4); sound("won"); this.quip_from(1 + random(this.hands.len() - 1), "lose"); } else { sound("oh"); this.quip_from(side, "win"); }
}

/* ---- The goos ---- */
fn quip_from(side, part) { let all = goo_of(side).lines[part]; if all != () { this.quip = pick(all); this.quip_of = side; this.quip_left = 2.2; } }
// What everybody at the table can see
fn table_of(me) {
    let counts = this.hands.map(|h| h.len());
    #{ me: me, top: this.top(), family: this.family, next: this.after(me), counts: counts, dry: this.dry, goo: goo_of(me) }
}
// The card a goo plays from its hand, or -1 to take one
fn pick_card(hand, table) {
    let best = -1; let most = -1000.0; let goo = table.goo;
    let many = [0, 0, 0, 0]; for card in hand { if family_of(card) >= 0 { many[family_of(card)] += 1; } }
    let near = 99; for side in 0..table.counts.len() { if side != table.me { near = min(near, table.counts[side]); } }
    for card in hand {
        if !matches(card, table.top, table.family) { continue; }
        let kind = kind_of(card); let f = family_of(card);
        let worth = random() * goo.whims;
        if f >= 0 { worth += many[f] * 3.0; if table.dry[table.next] == f { worth += goo.notices; } }
        if kind > 8 && kind < 12 { worth += goo.sly + if table.counts[table.next] < 3 { 24 } else { 0 }; }
        if kind == 12 { worth += if hand.len() > 2 { 12 } else { 0 }; }
        if kind == 13 { worth -= goo.saves; }
        if kind == 14 { worth += if near < 3 { 22 } else { -6 }; }
        // (Getting rid of what's hard to place later)
        if hand.len() < 3 && f < 0 { worth += 14; }
        if worth > most { most = worth; best = card; }
    }
    best
}
fn pick_family(hand) { let many = [0, 0, 0, 0]; for card in hand { if family_of(card) >= 0 { many[family_of(card)] += 1; } } let best = 0; for f in 0..4 { if many[f] > many[best] { best = f; } } best }
// It gives away a card of the family it has the least of
fn pick_gift(hand) {
    let many = [0, 0, 0, 0]; for card in hand { if family_of(card) >= 0 { many[family_of(card)] += 1; } }
    let best = hand[0]; let least = 99;
    for card in hand { let f = family_of(card); let n = if f < 0 { 50 } else { many[f] }; if n < least { least = n; best = card; } }
    best
}
fn goo_plays() {
    let side = this.turn; let hand = this.hands[side];
    if this.phase == "drawn" { this.play_card(side, this.card, this.pick_family(hand)); return; }
    let card = pick_card(hand, this.table_of(side));
    if card < 0 { this.draw_one(); } else { let rest = hand.filter(|c| c != card); this.play_card(side, card, pick_family(rest)); }
}

/* ---- Playing ---- */
fn yours() { this.turn == 0 && this.wait <= 0.0 && !this.over }
/* ---- A demo: it plays by itself, for every side, at the full table ---- */
// What it's about to press is marked for a second first. It says "Last card!" in time, catches goos that forget, keeps a
// card that goes on everything when it draws one, and deals match after match for ever.

fn demo_begin() {
    let games = if this.auto == () { 0 } else { this.auto.games + 1 };
    let next = start(());
    for key in next.keys() { this[key] = next[key]; }
    this.auto = #{ games: games, t: 0.0, pick: "", on: "" };
}
// Marks what's next, and presses it a second later
fn demo_choose(id) {
    if this.auto.pick != id { this.auto.pick = id; this.auto.t = 0.0; sound("tap"); }
    else if this.auto.t >= 1.0 { this.auto.pick = ""; this.auto.t = 0.0; this.on_spot(id); }
}
fn demo_turn() {
    let hand = this.hands[0];
    if this.phase == "family" {
        let chosen = this.card;
        this.demo_choose("f" + pick_family(hand.filter(|c| c != chosen)));
    } else if this.phase == "gift" { this.demo_choose("c" + hand.index_of(pick_gift(hand))); }
    else if this.phase == "drawn" {
        this.demo_choose(if family_of(this.card) < 0 && hand.len() > 2 { "keep" } else { "c" + hand.index_of(this.card) });
    } else {
        // (Chosen once, so it doesn't change its mind while it's marked)
        if this.auto.pick == "" {
            let card = pick_card(hand, this.table_of(0));
            this.demo_choose(if card < 0 { "pile" } else { "c" + hand.index_of(card) });
        } else { this.demo_choose(this.auto.pick); }
    }
}
fn demo_frame(seconds) {
    if this.auto == () { this.demo_begin(); }
    this.auto.t += seconds;
    if this.quip_left > 0.0 { this.quip_left -= seconds; }
    if this.round == 1 && this.turns == 0 && this.quip == "" { this.quip_from(1, "start"); }
    // (How long what's on the table has been there)
    let now = this.phase + this.turn + "." + this.turns;
    if this.auto.on != now { this.auto.on = now; this.auto.t = 0.0; this.auto.pick = ""; }
    if this.wait > 0.0 { this.wait -= seconds; return true; }
    if this.phase == "round" {
        if this.over { if this.auto.t > 6.0 { this.demo_begin(); } }
        else if this.auto.t > 4.0 { this.on_spot("on"); }
        return true;
    }
    if this.phase == "call" {
        this.to_say -= seconds;
        if this.card == 0 && !this.called { if this.auto.t > 1.0 { this.on_spot("call"); } }
        else if !this.called && this.auto.t > 1.3 { this.on_spot("catch"); }
        else if this.to_say <= 0.0 { this.end_call(false); }
        return true;
    }
    if this.turn > 0 { this.goo_plays(); return true; }
    // (A moment to look at the table first)
    if this.auto.pick != "" || this.auto.t > 0.6 { this.demo_turn(); }
    true
}
// Around whatever a demo is about to press
fn demo_mark(x, y, w, h) { frame(x - 0.012, y - 0.012, w + 0.024, h + 0.024, 0.03, 0.01 + abs(wave(5.0, 0)) * 0.004, "gold"); }

fn on_frame(seconds) {
    if demo() { return this.demo_frame(seconds); }
    if this.quip_left > 0.0 { this.quip_left -= seconds; }
    if this.round == 1 && this.turns == 0 && this.quip == "" { this.quip_from(1, "start"); }
    if this.wait > 0.0 { this.wait -= seconds; return true; }
    if this.phase == "round" { return this.quip_left > 0.0; }
    if this.phase == "call" {
        this.to_say -= seconds;
        if this.to_say <= 0.0 {
            // (The others only notice when it's you. A goo that nobody caught gets away with it)
            this.end_call(this.card == 0 && !this.called);
        }
        return true;
    }
    if this.turn > 0 { this.goo_plays(); return true; }
    this.quip_left > 0.0
}
fn call_button() { #{ id: "call", x: 0.2, y: 0.885, w: 0.6, h: 0.12, label: "Last card!", key: "l" } }
fn seat(side, n) { #{ x: [[0.5], [0.27, 0.73], [0.18, 0.5, 0.82]][n - 1][side - 1], y: if n == 3 && side != 2 { 0.27 } else { 0.21 } } }
fn row_sizes() {
    let n = this.hands[0].len();
    if n < 8 { [n] } else if n < 21 { [n - n / 2, n / 2] } else { [n - n / 3 * 2, n / 3, n / 3] }
}
// Each card of your hand: where it lies, and how much of it shows
fn hand_places() {
    let rows = this.row_sizes(); let all = []; let w = if rows.len() == 1 { 0.19 } else if rows.len() == 2 { 0.152 } else { 0.12 };
    for r in 0..rows.len() {
        let n = rows[r]; let step = if n < 2 { 0.0 } else { min(w + 0.012, (0.95 - w) / (n - 1)) };
        let left = 0.5 - (step * (n - 1) + w) / 2.0;
        let y = if rows.len() == 1 { 1.1 } else if rows.len() == 2 { 1.03 + r * 0.226 } else { 1.03 + r * 0.152 };
        for i in 0..n { all.push(#{ x: left + i * step, y: y, w: w, show: if i + 1 == n { w } else { step } }); }
    }
    all
}
// On a phone held sideways: the table and your hand, and beside them the others
fn sideways() { [[0.02, 0.5, 0.96, 1.0], [0.0, 0.0, 1.0, 0.49]] }
fn spots() {
    let all = [];
    if this.phase == "round" { if !this.over && this.wait <= 0.0 { all.push(#{ id: "on", x: 0.25, y: 0.86, w: 0.5, h: 0.125, label: "Next round", key: "n" }); } return all; }
    if this.phase == "call" {
        if this.card == 0 { all.push(call_button()); }
        else if !this.called { let s = seat(this.card, this.hands.len() - 1); all.push(#{ id: "catch", x: s.x - 0.14, y: s.y - 0.13, w: 0.28, h: 0.3, label: "Catch " + who(this.card) + ", who forgot to say last card", key: "l" }); }
        return all;
    }
    if !this.yours() { return all; }
    if this.phase == "family" {
        for f in 0..4 { all.push(#{ id: "f" + f, x: 0.055 + f * 0.2275, y: 0.59, w: 0.2075, h: 0.23, label: families()[f] }); }
        all.push(#{ id: "back", x: 0.34, y: 0.9, w: 0.32, h: 0.1, label: "Not yet", key: "d" });
        return all;
    }
    let places = this.hand_places();
    for i in 0..places.len() {
        let p = places[i]; let card = this.hands[0][i];
        if this.phase == "drawn" && card != this.card { continue; }
        all.push(#{ id: "c" + i, x: p.x, y: p.y - 0.02, w: p.show, h: p.w * 1.45 + 0.02, label: name_of(card) + if this.phase == "gift" { ", give it away" } else if this.can_play(card) { ", fits" } else { "" } });
    }
    if this.phase == "drawn" { all.push(#{ id: "keep", x: 0.3, y: 0.9, w: 0.4, h: 0.1, label: "Keep it", key: "d" }); }
    if this.phase == "play" { all.push(#{ id: "pile", x: 0.2, y: 0.555, w: 0.23, h: 0.3, label: "Take a card", key: "d" }); }
    all
}
fn on_spot(id) {
    if id == "on" { this.deal_round(); sound("shuffle"); return "keep"; }
    if id == "call" { this.called = true; sound("last"); rise("Last card!", 0.5, 0.86, 0.09, "gold"); this.end_call(false); return "keep"; }
    if id == "catch" { this.end_call(true); return "keep"; }
    if !this.yours() { return false; }
    if id == "pile" { this.draw_one(); if this.phase == "play" && this.says == "" { this.says = "It doesn't fit. Next!"; } return "keep"; }
    if id == "back" { this.phase = "play"; this.card = -1; sound("tap"); return "keep"; }
    if id == "keep" { this.phase = "play"; this.card = -1; this.turn = this.after(0); this.wait = 0.4; sound("tap"); return "keep"; }
    if id.starts_with("f") { let card = this.card; this.phase = "play"; this.play_card(0, card, parse_int(id.sub_string(1))); return "keep"; }
    if !id.starts_with("c") { return false; }
    let card = this.hands[0][parse_int(id.sub_string(1))];
    if this.phase == "gift" { this.give(0, card); return "keep"; }
    if !this.can_play(card) { sound("no"); this.says = "Needs a " + families()[this.family] + if family_of(this.top()) >= 0 { " or a " + kind_name(kind_of(this.top())) } else { "" }; return "keep"; }
    if family_of(card) < 0 && this.hands[0].len() > 1 { this.card = card; this.phase = "family"; sound("tap"); return "keep"; }
    this.play_card(0, card, this.family);
    "keep"
}

/* ---- Telling ---- */
fn finished() {
    if demo() || !this.over || this.wait > 0.0 { return false; }
    #{ won: this.winner == 0, text: if this.winner == 0 { "Two crowns! You win the match." } else { who(this.winner) + " wins the match. Another game?" } }
}
fn told() {
    if this.phase == "round" { return who(this.winner) + if demo() && this.over { " wins the match!" } else if you(this.winner) { " win the round!" } else { " wins the round" }; }
    if this.phase == "call" { return if you(this.card) { "Quick, say it!" } else if this.called { who(this.card) + " has one card left" } else { who(this.card) + " forgot to say it. Tap them!" }; }
    if this.says != "" && (this.wait > 0.0 || this.turn > 0 || this.says.starts_with("Needs")) { return this.says; }
    if this.turn > 0 || demo() { return who(this.turn) + " is thinking"; }
    if this.phase == "family" { return "Which family is next?"; }
    if this.phase == "gift" { return "Pick a card to give to " + who(this.after(0)); }
    if this.phase == "drawn" { return "It fits! Play it, or keep it"; }
    if this.any_fits(0) { "Your turn" } else { "Nothing fits. Take a card" }
}
fn status() { let words = this.told(); words + (if "!?".contains(words.sub_string(words.len() - 1)) { "" } else { "." }) + " On the heap: " + name_of(this.top()) + if family_of(this.top()) < 0 { ", now " + families()[this.family] } else { "" } }

/* ---- Drawing the cards ---- */
fn family_color(f) { ["c0", "c1", "c2", "c3"][f] }
fn family_sign(f) { ["sun", "leaf", "drop", "moon"][f] }
// A card is a pocket with a goo looking out of it
fn face(card, x, y, w, live) {
    let h = w * 1.45; let f = family_of(card); let kind = kind_of(card); let round = w * 0.13;
    let base = if f < 0 { "night" } else { family_color(f) };
    rect(x, y, w, h, round, "paper");
    rect(x + w * 0.045, y + w * 0.045, w * 0.91, h - w * 0.09, round * 0.75, base);
    let mid = x + w * 0.57; let low = y + h * 0.63;
    plain_oval(x + w * 0.13, y + h * 0.17, w * 0.86, h * 0.56, fade("#ffffff", 0.2));
    if f < 0 {
        if kind == 13 { for k in 0..4 { plain_sign(family_sign(k), x + w * [0.3, 0.68, 0.26, 0.72][k], y + h * [0.06, 0.08, 0.29, 0.31][k], w * 0.2, w * 0.2, family_color(k)); } }
        else { for k in 0..4 { let far = w * (0.37 - k * 0.065); let arc = []; for a in 0..7 { let t = (a * 30 - 90) * 0.01745; arc.push([mid + sin(t) * far, y + h * 0.5 - cos(t) * far]); } tube(arc, w * 0.075, family_color(k)); } }
    }
    // The goo in the pocket
    let mood = if kind == 9 { "asleep" } else if kind == 11 { "surprised" } else if kind == 10 { "dizzy" } else if kind > 11 { "joy" } else { "happy" };
    let look = if f < 0 { "gold" } else { mix(family_color(f), "#ffffff", 0.35) };
    let map = #{ name: "on " + card, x: mid - w * 0.29, y: y + h * 0.27, size: w * 0.58, color: look, clear: 0.25, loose: 0.6 };
    if mood != "happy" { map.mood = mood; }
    goo(map);
    let cloth = if f < 0 { mix("night", "#ffffff", 0.16) } else { mix(family_color(f), "#1a1440", 0.28) };
    rect(x + w * 0.045, low, w * 0.91, h * 0.37 - w * 0.045, round * 0.75, cloth);
    for k in 0..6 { plain_rect(x + w * (0.115 + k * 0.137), low + w * 0.055, w * 0.085, w * 0.022, fade("#ffffff", 0.65)); }
    // What it does, on the pocket
    let at = low + h * 0.205;
    if kind < 9 { text(kind + 1, mid - w * 0.05, at, w * 0.42, "#ffffff"); }
    else if kind == 9 { text("Zzz", mid - w * 0.05, at, w * 0.32, "#ffffff"); }
    else if kind == 10 { sign("arrow", x + w * 0.18, at - w * 0.17, w * 0.32, w * 0.28, "#ffffff"); sign("arrow", x + w * 0.52, at - w * 0.09, w * 0.32, w * 0.28, "#ffffff", 180); }
    else if kind == 11 { text("+2", mid - w * 0.05, at, w * 0.42, "#ffffff"); }
    else if kind == 12 { draw_gift(mid - w * 0.22, at - w * 0.15, w * 0.34); }
    else if kind == 13 { text("Any", mid - w * 0.05, at, w * 0.33, "#ffffff"); }
    else { text("All +1", mid - w * 0.05, at, w * 0.26, "#ffffff"); }
    // The corner says all of it when other cards lie on the rest
    if kind < 9 { text(kind + 1, x + w * 0.2, y + w * 0.22, w * 0.36, "#ffffff"); }
    else if kind == 9 { text("Zz", x + w * 0.21, y + w * 0.2, w * 0.25, "#ffffff"); }
    else if kind == 10 { plain_sign("arrow", x + w * 0.09, y + w * 0.1, w * 0.22, w * 0.12, "#ffffff"); plain_sign("arrow", x + w * 0.09, y + w * 0.21, w * 0.22, w * 0.12, "#ffffff", 180); }
    else if kind == 11 { text("+2", x + w * 0.21, y + w * 0.21, w * 0.27, "#ffffff"); }
    else if kind == 12 { draw_gift(x + w * 0.09, y + w * 0.12, w * 0.22); }
    else if kind == 13 { sign("star", x + w * 0.08, y + w * 0.09, w * 0.25, w * 0.25, "gold"); }
    else { text("+1", x + w * 0.21, y + w * 0.21, w * 0.26, "#ffffff"); }
    if f >= 0 { sign(family_sign(f), x + w * 0.085, y + w * 0.42, w * 0.24, w * 0.24, "paper"); }
    if !live { plain_rect(x, y, w, h, round, "dim"); }
}
fn draw_gift(x, y, s) {
    rect(x, y + s * 0.25, s, s * 0.7, s * 0.1, "#ffffff"); plain_rect(x + s * 0.4, y + s * 0.25, s * 0.2, s * 0.7, "bow"); plain_rect(x, y + s * 0.5, s, s * 0.16, "bow");
    plain_oval(x + s * 0.12, y, s * 0.38, s * 0.3, "bow"); plain_oval(x + s * 0.5, y, s * 0.38, s * 0.3, "bow");
}
fn back(x, y, w, tilt) {
    let h = w * 1.45;
    rect(x, y, w, h, w * 0.13, "paper", tilt);
    rect(x + w * 0.05, y + w * 0.05, w * 0.9, h - w * 0.1, w * 0.1, "night", tilt);
    if tilt == 0 && w > 0.1 {
        goo(#{ x: x + w * 0.24, y: y + h * 0.27, size: w * 0.52, color: "red", mood: "sleepy", clear: 0.3 });
        rect(x + w * 0.05, y + h * 0.58, w * 0.9, h * 0.42 - w * 0.05, w * 0.1, "cloth");
        for k in 0..6 { plain_rect(x + w * (0.115 + k * 0.137), y + h * 0.62, w * 0.085, w * 0.022, fade("#ffffff", 0.55)); }
        sign("heart", x + w * 0.38, y + h * 0.7, w * 0.24, w * 0.24, "red");
    }
}

/* ---- Drawing the table ---- */
fn draw_table() {
    glow(0.02, 0.4, 0.96, 0.62, 0.2, fade("#000000", 0.35));
    // (On a phone held sideways the table is at the top of the screen, so it's a little flatter)
    let y = if is_sideways() { 0.512 } else { 0.43 }; let h = 0.98 - y; let mid = y + h / 2.0 - 0.005;
    oval(0.045, y, 0.91, h, "rim"); oval(0.07, y + 0.02, 0.86, h - 0.05, "glass");
    // Which way play goes: arrows that drift around the edge
    for k in 0..3 {
        let a = (k * 120 + 30) * 0.01745 + wave(0.5, 0) * 0.25 * this.way; let x = 0.5 + sin(a) * 0.405; let at = mid - cos(a) * (h / 2.0 - 0.05);
        plain_sign("arrow", x - 0.024, at - 0.024, 0.048, 0.048, fade("#ffffff", 0.4), a * 57.3 + if this.way > 0 { 0 } else { 180 });
    }
}
fn draw_seat(side) {
    let s = seat(side, this.hands.len() - 1); let goo_it = goo_of(side); let n = this.hands[side].len(); let on = this.turn == side && this.phase != "round" && this.phase != "call";
    let size = 0.2 + if on { abs(wave(3.0, 0)) * 0.008 } else { 0.0 };
    let forgot = this.phase == "call" && this.card == side && !this.called;
    if on || forgot { glow(s.x - 0.17, s.y - 0.16, 0.34, 0.34, 0.12, fade(if forgot { "gold" } else { "#ffffff" }, 0.45)); }
    let mood = if this.phase == "round" { if this.winner == side { "joy" } else { "sad" } } else if forgot { "surprised" } else if this.quip_of == side && this.quip_left > 0.0 { "joy" } else if n == 1 { "joy" } else { "happy" };
    side_goo(goo_it, "seat " + side, s.x - size / 2.0, s.y + 0.08 - size, size, #{ mood: mood, look_x: if s.x < 0.4 { 0.6 } else if s.x > 0.6 { -0.6 } else { 0.0 }, look_y: 0.5, clear: 0.4 });
    // Its cards, from behind
    let show = min(n, 9); let w = 0.066; let step = min(0.028, 0.15 / max(show, 1));
    for i in 0..show { let t = i - (show - 1) / 2.0; back(s.x + t * step - w / 2.0, s.y + 0.065 + abs(t) * 0.004, w, t * 6.0 + 0.01); }
    rect(s.x - 0.125, s.y + 0.15, 0.25, 0.056, 0.028, if on { goo_it.color } else { "shade" });
    text(goo_it.who, s.x - 0.028, s.y + 0.18, fits(goo_it.who, 0.17, 0.034), "light");
    plain_oval(s.x + 0.07, s.y + 0.153, 0.05, 0.05, "paper"); text(n, s.x + 0.095, s.y + 0.18, 0.034, "ink");
    for c in 0..this.crowns[side] { sign("crown", s.x - 0.13 + c * 0.055, s.y - 0.02, 0.055, 0.045, "gold"); }
    if forgot { ring(s.x - 0.14, s.y - 0.13, 0.28, 0.28, 0.012 + abs(wave(5.0, 0)) * 0.006, "gold"); }
}
fn draw_family_mark() {
    // What the next card has to match, always in sight
    let f = this.family; let pop = changed("family", this.round + " " + f) * 0.02;
    rect(0.755 - pop, 0.615 - pop, 0.15 + pop * 2, 0.17 + pop * 2, 0.035, family_color(f));
    sign(family_sign(f), 0.785 - pop, 0.63 - pop, 0.09 + pop * 2, 0.09 + pop * 2, "paper");
    text(families()[f], 0.83, 0.753, 0.04, "light");
}
fn draw() {
    this.draw_table();
    for side in 1..this.hands.len() { this.draw_seat(side); }
    // Every card has a place, also in the pile and in the others' hands, so it glides from there to the next
    for side in 1..this.hands.len() { let s = seat(side, this.hands.len() - 1); for card in this.hands[side] { glide(card + "x", if is_sideways() { 0.86 } else { s.x - 0.08 }); glide(card + "y", if is_sideways() { 0.52 } else { s.y }); } }
    let px = 0.225; let py = 0.59; let w = 0.162;
    let n = this.pile.len();
    for i in max(n - 6, 0)..n { glide(this.pile[i] + "x", px); glide(this.pile[i] + "y", py); }
    for k in 0..min(n, 4) { back(px - k * 0.006, py - k * 0.006, w, 0); }
    let mine = this.yours() && this.phase != "call" && this.phase != "round";
    if mine && this.phase == "play" && !this.any_fits(0) { frame(px - 0.03, py - 0.03, w + 0.026, w * 1.45 + 0.026, 0.025, 0.01 + abs(wave(3.0, 0)) * 0.006, "gold"); }
    let count = this.heap.len();
    for i in max(count - 3, 0)..count { let card = this.heap[i]; let x = glide(card + "x", 0.505 + luck(card) * 0.03); let y = glide(card + "y", 0.585 + luck(card + 9) * 0.02); if i == count - 1 { lift(0.012 * min(abs(x - 0.52) * 10.0, 1.0)); } face(card, x, y, w, true); lift(0); }
    this.draw_family_mark();

    // Your hand
    let places = this.hand_places();
    for i in 0..places.len() {
        let p = places[i]; let card = this.hands[0][i];
        let live = !mine || this.phase == "gift" || (this.phase == "drawn" && card == this.card) || (this.phase == "play" && this.can_play(card));
        if this.phase == "family" { live = card == this.card; }
        let x = glide(card + "x", p.x); let y = glide(card + "y", p.y - if mine && live && this.phase != "gift" { 0.024 } else { 0.0 });
        face(card, x, y, p.w, live);
    }
    let marked = if this.auto == () { "" } else { this.auto.pick };
    if marked.starts_with("c") { let p = places[parse_int(marked.sub_string(1))]; demo_mark(p.x, p.y - 0.024, p.show, p.w * 1.45); }
    else if marked == "pile" { demo_mark(px - 0.025, py - 0.025, w + 0.03, w * 1.45 + 0.03); }
    for c in 0..this.crowns[0] { sign("crown", 0.03 + c * 0.075, 0.915, 0.07, 0.058, "gold"); }

    if this.quip_left > 0.0 && this.quip != "" { this.draw_quip(); }
    if this.phase == "family" {
        rect(0.03, 0.51, 0.94, 0.34, 0.05, "shade"); text("Which family is next?", 0.5, 0.55, 0.046, "light");
        for f in 0..4 { let x = 0.055 + f * 0.2275; rect(x, 0.59, 0.2075, 0.23, 0.04, family_color(f)); sign(family_sign(f), x + 0.045, 0.612, 0.118, 0.118, "paper"); text(families()[f], x + 0.104, 0.778, 0.044, "light"); }
        draw_button(#{ x: 0.34, y: 0.9, w: 0.32, h: 0.1 }, "Not yet", "soft", true);
        if marked.starts_with("f") { demo_mark(0.055 + parse_int(marked.sub_string(1)) * 0.2275, 0.59, 0.2075, 0.23); }
        return;
    }
    if this.phase == "call" && this.card == 0 {
        let b = call_button(); let g = abs(wave(5.0, 0)) * 0.008;
        rect(b.x - g, b.y - g, b.w + g * 2, b.h + g * 2, 0.06, "red"); text("Last card!", 0.5, b.y + 0.06, 0.068, "light");
        bar(this.to_say / 4.0, 0.2, 1.02, 0.6, 0.03, "gold");
        return;
    }
    if this.phase == "round" && !this.over && this.wait <= 0.0 { draw_button(#{ x: 0.25, y: 0.86, w: 0.5, h: 0.125 }, "Next round", "good", true); return; }
    if this.phase == "drawn" && mine { draw_button(#{ x: 0.3, y: 0.9, w: 0.4, h: 0.1 }, "Keep it", "blue", true); if marked == "keep" { demo_mark(0.3, 0.9, 0.4, 0.1); } return; }
    let words = this.told(); let size = fits(words, 0.66, 0.042); let wide = min(words.len() * size * 0.55 + 0.08, 0.76);
    rect(0.5 - wide / 2.0, 0.925, wide, 0.07, 0.035, if mine { "good" } else { "shade" }); text(words, 0.5, 0.962, size, "light");
}
fn draw_quip() {
    let s = seat(this.quip_of, this.hands.len() - 1); let size = fits(this.quip, 0.86, 0.04); let wide = this.quip.len() * size * 0.54 + 0.07;
    let x = limit(s.x - wide / 2.0, 0.02, 0.98 - wide);
    let top = if this.hands.len() == 4 && this.quip_of != 2 { 0.055 } else { 0.0 };
    rect(x, 0.012, wide, 0.07, 0.034, "paper"); plain_rect(s.x - 0.014, 0.066, 0.028, 0.028, 0.004, "paper", 45); text(this.quip, x + wide / 2.0, 0.049, size, "ink");
}
