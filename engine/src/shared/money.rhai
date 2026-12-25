/* ---- Coins, and what they pay for ---- */
// These use `coins`, `note` and `note_time` (words that show for a moment), and for earning while away `avg` (coins a day
// lately), `last_seen` (by time_away), and `away`, what's waiting to be collected. Set avg to 0.0 and the others to 0, "",
// 0.0, 0.0, (), and () in start.

fn say_so(words) { this.note = words; this.note_time = 3.2; }
fn note_frame(seconds) { if this.note_time > 0.0 { this.note_time -= seconds; } }
fn draw_note(y) {
    if this.note_time <= 0.0 { return; }
    let part = min(this.note_time * 4.0, 1.0);
    let w = min(this.note.len() * 0.0215 + 0.08, 0.94);
    rect(0.5 - w / 2.0, y, w, 0.066, 0.033, fade(paint("ink"), 0.86 * part)); text(this.note, 0.5, y + 0.034, fits(this.note, w - 0.04, 0.038), fade(paint("light"), part));
}

// True when it could be paid
fn spend(coins) {
    if this.coins < coins { sound("no"); this.say_so("You need " + short(coins - this.coins) + if coins - this.coins == 1 { " more coin" } else { " more coins" }); return false; }
    this.coins -= coins;
    true
}
// A coin and how many, from its left
fn coins_text(n, x, y, size, color) {
    let s = size * 1.06;
    plain_oval(x, y - s / 2.0, s, s, mix(paint("gold"), "#8a4a00", 0.35)); oval(x + s * 0.08, y - s * 0.42, s * 0.84, s * 0.84, paint("gold")); plain_rect(x + s * 0.43, y - s * 0.2, s * 0.14, s * 0.4, mix(paint("gold"), "#8a4a00", 0.35));
    text_left(short(n), x + size * 1.32, y + 0.001, size, color);
}
// How wide that is, to put it in the middle of something
fn coins_wide(n, size) { size * (1.32 + short(n).len() * 0.56) }

/* ---- Earning while nobody plays ---- */
// setting("away_hours_a_day") says how many of the game's days an hour away is worth.

fn away_pay(seconds) { (max(this.avg, 12.0) * seconds / 3600.0 * setting("away_hours_a_day")).to_int() }
// A game's own came_back can do more when somebody has been away, such as closing what was open
fn came_back() { }
fn welcome_back() {
    let gone = this.time_away(24 * 3600);
    if gone < 60.0 { return; }
    let coins = this.away_pay(gone);
    if coins < 1 { return; }
    if gone < 600.0 { this.coins += coins; this.say_so("+" + counted(coins, "coin") + " while you were away"); return; }
    // (Going away again before taking it adds to it, but never past a whole day)
    if this.away != () { gone = min(gone + this.away.gone, 86400.0); coins = max(this.away_pay(gone), this.away.coins); }
    this.away = #{ gone: gone, coins: coins };
    this.came_back();
}
fn how_long(seconds) {
    let hours = (seconds / 3600.0).to_int();
    if hours >= 24 { return "a whole day"; }
    if hours >= 1 { return "" + hours + if hours == 1 { " hour" } else { " hours" }; }
    counted((seconds / 60.0).to_int(), "minute")
}
fn take_away() {
    if this.away == () { return; }
    this.coins += this.away.coins;
    this.away = ();
    sound("coins");
    burst(0.5, 0.7, paint("gold"), 26);
}
// The card that says so, with somebody who's glad about it. Its button is card_spots([["take", "Collect"]])
fn draw_welcome(color) {
    draw_card(#{ title: "Welcome back!", good: true, says: "Earned in " + how_long(this.away.gone) + " away" }, [["take", "Collect"]]);
    goo(#{ name: "keeper", x: 0.14, y: card_top() + 0.17, size: 0.22, color: color, mood: "joy" });
    coins_text(this.away.coins, 0.41, card_top() + 0.3, 0.095, paint("ink"));
}
