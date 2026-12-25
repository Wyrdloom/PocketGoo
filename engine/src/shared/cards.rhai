/* ---- Solitaire with columns, and four piles built up from the ace ---- */
// `home` is how many cards each suit has built. Spots are named h0 to h3 for those piles, c2 for an empty column, and
// c2-5 for the sixth open card of the third. The game has cards_at(id), take(id, count), and home_spot(suit), which
// gives its pile's [x, y, w, h].

fn column_of(id) { if id.starts_with("c") { parse_int(id.sub_string(1, 1)) } else { -1 } }
// Whether a card goes on another in a column: one lower, and of the other color
fn goes_down_on(card, on) { on % 13 == card % 13 + 1 && (on / 13) % 2 != (card / 13) % 2 }
fn cards_home() { this.home[0] + this.home[1] + this.home[2] + this.home[3] }
fn home_label(suit) { ["Spades", "Hearts", "Clubs", "Diamonds"][suit] + ", " + counted(this.home[suit], "card") }

// Takes the card at a spot to its suit's pile, if it's next
fn go_home(id) {
    let cards = this.cards_at(id);
    if id.starts_with("h") || cards.len() != 1 || this.home[cards[0] / 13] != cards[0] % 13 { return false; }
    this.take(id, 1);
    this.home[cards[0] / 13] += 1;
    let at = home_spot(cards[0] / 13);
    burst(at[0] + at[2] / 2, at[1] + at[3] / 2, paint("glow"), 10);
    sound("home");
    true
}
// For on_frame: once `finishing`, the cards at these spots go home one after another, until none can
fn finish_cards(seconds, ids) {
    if !this.finishing { return false; }
    this.wait -= seconds;
    if this.wait > 0.0 { return true; }
    this.wait = 0.07;
    for id in ids { if this.go_home(id) { return true; } }
    this.finishing = false;
    true
}
// A suit's pile as it looks with `have` cards, and its sign when there are none
fn draw_home(suit, have) {
    let at = home_spot(suit);
    let x = at[0]; let y = at[1]; let w = at[2]; let h = at[3];
    if have > 0 {
        // (The one under the top card is there too, for when the top one leaves)
        if have > 1 { playing_card(suit * 13 + have - 2, x, y, w, h); }
        move_card(suit * 13 + have - 1, x, y, w, h);
        return;
    }
    dent(x, y, w, h, w * 0.103, paint("slot"));
    plain_sign(["spade", "heart", "club", "diamond"][suit], x + w * 0.24, y + h / 2 - w * 0.26, w * 0.52, w * 0.52, fade("#ffffff", 0.3));
}
// Goos who follow the game from the far side of the table, under any cards that reach that far
fn card_fans(bottom) {
    let up = this.cards_home();
    let glad = changed("up", up);
    for i in 0..3 {
        let s = [0.13, 0.17, 0.12][i];
        let hop = abs(wave(9.0, i * 1.1)) * 0.03 * if up == 52 { 1.0 } else { glad };
        goo(#{ name: "fan" + i, x: [0.27, 0.42, 0.62][i], y: bottom - s * 0.98 - hop, size: s, color: paint("fan" + (i + 1)), mood: if up == 52 || glad > 0.05 { "joy" } else if i == 2 && up < 4 { "sleepy" } else { "happy" }, clear: 0.35 });
    }
}
