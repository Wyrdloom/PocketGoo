// Five Letters: find the hidden word in six tries. Each letter is a goo that says how close it is.
// `screen` is "home" or "play", and `mode` which of the two games is on: "today" or "more" (practice). Both keep their own
// `tries`, so either can be left and gone back to. `shown` counts up as the last try's goos turn over, one by one.
// A practice word's `shows` are the places a hint has shown, up to two.
// Don't change the order of content's `pool`: the day decides which word is next in it.

fn theme() { #{ button: "go", star: "gold", panel: "milk" } }

fn start(puzzle) {
    #{ screen: "home", mode: "today", today: #{ day: -1, word: "", tries: [] }, more: #{ word: "", tries: [] }, typed: "", says: "", shown: 9.0,
       diary: new_diary(), turn: random(pool_size()), number: 0, played: 0, found: 0, counts: [0, 0, 0, 0, 0, 0] }
}

/* ---- Words ---- */

fn pool_size() { let n = 0; for row in content("pool") { n += (row.len() + 1) / 6; } n }
fn pool_word(n) {
    for row in content("pool") { let has = (row.len() + 1) / 6; if n < has { return row.sub_string(n * 6, 5).to_upper(); } n -= has; }
    "GOOSE"
}
fn words_day(day) { pool_word(day % pool_size()) }
// The next word to practice with, which is never one of the days close to today
fn next_word() {
    let size = pool_size();
    let now = today() % size;
    for tries in 0..200 {
        this.turn = (this.turn + 211) % size;
        let apart = abs(this.turn - now);
        if min(apart, size - apart) > 30 { break; }
    }
    this.number += 1;
    this.more = #{ word: pool_word(this.turn), tries: [], shows: [] };
}
fn is_guess(word) { is_word(word) && !content("never").contains(word.to_lower()) }

// How close each letter of a try is: 2 in the right place, 1 somewhere else in the word, 0 not in it.
// A letter the word has once is only pointed out once.
fn marks(guess, word) {
    let all = [0, 0, 0, 0, 0];
    let left = [];
    for i in 0..5 { if guess.sub_string(i, 1) == word.sub_string(i, 1) { all[i] = 2; } else { left.push(word.sub_string(i, 1)); } }
    for i in 0..5 {
        if all[i] == 2 { continue; }
        let at = left.index_of(guess.sub_string(i, 1));
        if at >= 0 { all[i] = 1; left.remove(at); }
    }
    all
}
// What's known of each letter from the tries whose goos have turned over
fn known() {
    let all = #{};
    let g = this[this.mode];
    let n = g.tries.len() - if this.turning() { 1 } else { 0 };
    for i in 0..n {
        let m = marks(g.tries[i], g.word);
        for k in 0..5 { let c = g.tries[i].sub_string(k, 1); all[c] = max(all[c] ?? 0, m[k]); }
    }
    for i in g.shows ?? [] { all[g.word.sub_string(i, 1)] = 2; }
    all
}
fn solved(g) { g.tries.len() > 0 && g.tries[g.tries.len() - 1] == g.word }
fn over(g) { solved(g) || g.tries.len() == 6 }
fn turning() { this.shown < 5.0 }

/* ---- Hints, for practice only: each shows a letter in its place ---- */

// The places that aren't known yet
fn hidden(g) {
    let all = [];
    for i in 0..5 {
        let c = g.word.sub_string(i, 1); let seen = (g.shows ?? []).contains(i);
        for t in g.tries { if t.sub_string(i, 1) == c { seen = true; } }
        if !seen { all.push(i); }
    }
    all
}
fn can_hint() { this.screen == "play" && this.mode == "more" && !demo() && !over(this.more) && (this.more.shows ?? []).len() < 2 && this.hidden(this.more).len() > 1 }
fn hint_spot() { #{ id: "hint", x: 0.71, y: 0.0225, w: 0.27, h: 0.085, label: "Hint: show a letter in its place. " + (2 - (this.more.shows ?? []).len()) + " left" } }
fn hint_now() {
    let all = this.hidden(this.more); let i = all[random(all.len())];
    let shows = this.more.shows ?? []; shows.push(i); this.more.shows = shows;
    if this.turning() { this.turned(); }
    this.says = "Letter " + (i + 1) + " is " + this.more.word.sub_string(i, 1);
    sound("near");
    let x = 0.18 + (i + 0.5) * 0.128; burst(x, 0.135 + (this.more.tries.len() + 0.5) * 0.128, "gold", 12);
    "keep"
}

/* ---- Playing ---- */

fn open_today() {
    this.mode = "today";
    if this.today.day != today() { this.today = #{ day: today(), word: words_day(today()), tries: [] }; }
}
fn open_more() { this.mode = "more"; if this.more.word == "" || over(this.more) { this.next_word(); } }

fn no(words) { this.says = words; rise(words, 0.5, 0.125 + this[this.mode].tries.len() * 0.128 + 0.02, 0.05, "ink"); shake(0.35); sound("no"); }

// The last try has turned over, or needn't any more, since the next is being entered
fn turned() {
    this.shown = 9.0;
    let g = this[this.mode];
    if over(g) { this.finish(); } else if marks(g.tries[g.tries.len() - 1], g.word).some(|m| m == 2) { sound("near"); }
}

fn enter() {
    let word = this.typed;
    if word.len() < 5 { this.no("Five letters, please"); return; }
    if this[this.mode].tries.contains(word) { this.no("You've tried " + word); return; }
    if !is_guess(word) { this.no(word + " isn't in the word list"); return; }
    if this.turning() { this.turned(); }
    this.typed = "";
    this.says = "";
    this[this.mode].tries.push(word);
    this.shown = 0.0;
    sound("turn");
}

// A game's last try has turned over
fn finish() {
    let g = this[this.mode];
    let won = solved(g);
    // (A word that a hint helped with stays out of the tally)
    let own = (g.shows ?? []).is_empty();
    if own { this.played += 1; }
    if won { if own { this.found += 1; this.counts[g.tries.len() - 1] += 1; } fireworks(["right", "near", "gold", "wait"], 0.35); sound("won"); } else { sound("lost"); }
    if this.mode == "today" { this.keep_day(g.day, if won { 2 } else { 1 }); }
}

fn on_frame(seconds) {
    if this.screen != "play" || !this.turning() { return false; }
    let was = this.shown.floor();
    this.shown += seconds * 4.2;
    if this.shown.floor() > was && this.shown < 5.0 { sound("turn"); }
    if this.shown >= 5.0 {
        this.turned();
        return false;
    }
    true
}

fn keys_at() {
    let all = [];
    let rows = ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"];
    for r in 0..3 {
        let n = rows[r].len();
        let left = 0.5 - n * 0.0485;
        for i in 0..n { let c = rows[r].sub_string(i, 1); all.push(#{ id: c, x: left + i * 0.097 + 0.003, y: 0.965 + r * 0.148, w: 0.091, h: 0.138, label: c }); }
    }
    all.push(#{ id: "enter", x: 0.015, y: 1.261, w: 0.139, h: 0.138, label: "Enter" });
    all.push(#{ id: "back", x: 0.846, y: 1.261, w: 0.139, h: 0.138, label: "Delete" });
    all
}
fn end_buttons() { [#{ id: "again", x: 0.48, y: 1.235, w: 0.44, h: 0.13, label: if this.mode == "today" { "Practice" } else { "Another word" } }, #{ id: "home", x: 0.08, y: 1.235, w: 0.37, h: 0.13, label: "Done" }] }
fn home_buttons() { [#{ id: "today", x: 0.06, y: 0.61, w: 0.88, h: 0.15, label: "Today's word" }, #{ id: "more", x: 0.06, y: 0.785, w: 0.88, h: 0.125, label: "Practice words" }] }

fn spots() {
    if this.screen == "home" { return home_buttons(); }
    let list = if over(this[this.mode]) { if this.turning() { [] } else { this.end_buttons() } } else {
        let know = this.known();
        let keys = keys_at();
        if !over(this[this.mode]) { for i in 0..this.typed.len() { keys.push(#{ id: "typed" + i, x: 0.18 + i * 0.128, y: 0.135 + this[this.mode].tries.len() * 0.128, w: 0.128, h: 0.128, label: "Take back " + this.typed.sub_string(i, 1) }); } }
        for i in 0..keys.len() { let k = know[keys[i].id]; if k != () { keys[i].label += [", not in the word", ", somewhere else in the word", ", in the right place"][k]; } }
        keys
    };
    if this.can_hint() { list.push(this.hint_spot()); }
    list.push(#{ id: "leave", x: 0.02, y: 0.02, w: 0.13, h: 0.09, label: "Back" });
    list
}

fn on_spot(id) {
    this.says = "";
    // (A letter of the word that's tapped goes back)
    if id.starts_with("typed") { let i = parse_int(id.sub_string(5)); if i >= this.typed.len() { return false; } this.typed = this.typed.sub_string(0, i) + this.typed.sub_string(i + 1); sound("tap"); return "keep"; }
    switch id {
        "today" => { this.open_today(); this.screen = "play"; this.typed = ""; sound("tap"); }
        "more" => { this.open_more(); this.screen = "play"; this.typed = ""; sound("tap"); }
        "again" => { this.mode = "more"; this.open_more(); sound("tap"); }
        "home" | "leave" => { if this.screen == "play" && this.turning() { this.turned(); } this.screen = "home"; this.typed = ""; this.shown = 9.0; sound("tap"); }
        "hint" => { if !this.can_hint() { return false; } return this.hint_now(); }
        "enter" => this.enter(),
        "back" => { if this.typed == "" { return false; } this.typed = this.typed.sub_string(0, this.typed.len() - 1); sound("tap"); }
        _ => { if this.typed.len() == 5 { return false; } this.typed += id; sound("key"); }
    }
    "keep"
}

fn on_key(key) {
    if this.screen != "play" || over(this[this.mode]) { return false; }
    if key == "Enter" { return this.on_spot("enter"); }
    if key == "?" || key == "/" { return if this.can_hint() { this.on_spot("hint") } else { false }; }
    if key == "Backspace" { return this.on_spot("back"); }
    if key.len() == 1 && "abcdefghijklmnopqrstuvwxyz".contains(key) { return this.on_spot(key.to_upper()); }
    false
}

fn finished() { false }

fn status() {
    if this.screen == "home" { return if this.streak_now() > 0 { "Your streak is " + this.streak_words() } else { "Find a word in six tries" }; }
    if this.says != "" { return this.says; }
    let g = this[this.mode];
    if this.turning() { return ""; }
    if over(g) { return if solved(g) { (if demo() { "Found: " } else { "You found it: " }) + g.word } else { "The word was " + g.word }; }
    let words = "Try " + (g.tries.len() + 1) + " of 6";
    if g.tries.len() == 0 { return words; }
    let last = g.tries[g.tries.len() - 1];
    let m = marks(last, g.word);
    let right = "";
    let near = "";
    for i in 0..5 { if m[i] == 2 { right += " " + last.sub_string(i, 1); } else if m[i] == 1 { near += " " + last.sub_string(i, 1); } }
    words + (if right != "" { ". In place:" + right } else { "" }) + (if near != "" { ". Elsewhere:" + near } else { "" })
}

fn today_over() { this.mode == "today" && this.screen == "play" && this.today.day == today() && !this.turning() && over(this.today) }

// What the Share buttons say: how it went, and never the word
fn share() {
    let g = this[this.mode];
    if g.word == "" || this.turning() || !over(g) { return ""; }
    let words = "Five Letters" + (if this.mode == "today" { ", " + date_of(g.day).name } else { "" }) + ": " + (if solved(g) { "" + g.tries.len() } else { "X" }) + " of 6";
    if this.mode == "today" && this.streak_now() > 1 { words += ", " + this.streak_words() + " in a row"; }
    for guess in g.tries { words += "\n"; for m in marks(guess, g.word) { words += ["·", "◆", "★"][m]; } }
    words
}

/* ---- The demo ---- */

// The practice word that's open, or else the next one
fn watch_key() { if this.more.word == "" || over(this.more) { this.next_word(); } this.more.word }
fn watch_start() { this.mode = "more"; this.screen = "play"; this.typed = ""; this.plan = ""; }
// The word that fits everything known so far and has the letters most such words have
fn best_guess() {
    let g = this.more; let can = []; let many = #{};
    if g.tries.len() == 0 { let first = ["CRANE", "SLATE", "ROAST", "STARE", "TRAIL"].filter(|w| w != g.word); return first[random(first.len())]; }
    let seen = []; for t in g.tries { seen.push(marks(t, g.word)); }
    for row in content("pool") { for w in row.split(" ") {
        w = w.to_upper(); let fits = true;
        for i in 0..g.tries.len() { if marks(g.tries[i], w) != seen[i] { fits = false; break; } }
        if fits { can.push(w); for c in w { many["" + c] = (many["" + c] ?? 0) + 1; } }
    } }
    let best = g.word; let most = -1;
    for w in can { let n = 0; let had = ""; for c in w { if !had.contains(c) { n += many["" + c]; had += c; } } if n > most { most = n; best = w; } }
    best
}
fn next_press() {
    if this.turning() { return (); }
    if over(this.more) { if this.end_seen != true { this.end_seen = true; return ["wait", 3.5]; } return "next"; }
    if this.plan == "" { this.plan = this.best_guess(); return ["wait", 1.3]; }
    if this.typed.len() < 5 { return #{ act: ["spot", this.plan.sub_string(this.typed.len(), 1)], aim: 0.3, rest: 0.1 }; }
    this.plan = "";
    #{ act: ["spot", "enter"], aim: 0.4, rest: 0.4 }
}

/* ---- Drawing ---- */

// A letter's goo, in a square. `mark` is how close it is, 3 for one just typed, and 4 for a letter with nothing to say
fn letter_goo(name, letter, x, y, size, mark) {
    let color = switch mark { 2 => "right", 1 => "near", 0 => "none", _ => "wait" };
    let sway = if mark == 1 { wave(2.2, x * 9.0) } else { 0.0 };
    goo(#{ name: name, x: x + size * 0.03, y: y + size * 0.02, w: size * 0.94, h: size * 0.96, color: color, mood: switch mark { 2 => "joy", 1 => "worried", 0 => "asleep", _ => "happy" }, face: 0.52, look_x: sway, clear: if mark == 0 { 0.6 } else { 0.25 }, loose: 0.6 });
    text(letter, x + size / 2.0, y + size * 0.665, size * 0.5, if mark == 0 { "faint" } else if mark == 2 || mark == 1 { "light" } else { "ink" });
    let b = size * 0.36;
    if mark == 2 { sign("star", x + size - b * 0.92, y - b * 0.12, b, b, "gold", 12); }
    if mark == 1 { badge_arrows(x + size - b * 1.05, y - b * 0.02, b * 1.1); }
}
// Two arrows, for a letter that belongs somewhere else
fn badge_arrows(x, y, w) {
    rect(x, y, w, w * 0.72, w * 0.3, "ink");
    plain_sign("arrow", x + w * 0.5, y + w * 0.17, w * 0.4, w * 0.4, "light");
    plain_sign("arrow", x + w * 0.1, y + w * 0.17, w * 0.4, w * 0.4, "light", 180);
}

fn draw() { if this.screen == "home" { this.draw_home(); } else { this.draw_play(); } }

fn draw_home() {
    // Five goos wearing the game's name for itself
    for i in 0..5 { letter_goo("title" + i, "GOOEY".sub_string(i, 1), 0.085 + i * 0.168, 0.045 + wave(1.3, i * 0.9) * 0.008, 0.158, [2, 3, 1, 3, 2][i]); }
    this.draw_streak(0.255, "right");

    let b = home_buttons();
    let now = this.today.day == today();
    let done = now && over(this.today);
    let words = if done { "See Today's Word" } else if now && this.today.tries.len() > 0 { "Go On with Today's" } else { "Today's Word" };
    draw_today(b[0], words, done);
    draw_button(b[1], if this.more.word != "" && !over(this.more) { "Go On Practicing" } else { "Practice" }, "calm", true);

    rect(0.04, 0.94, 0.92, 0.445, 0.05, "deep");
    if this.played == 0 {
        // What the goos mean
        let rows = [[2, "This letter is in the right place"], [1, "It's in the word, somewhere else"], [0, "It isn't in the word"]];
        for i in 0..3 {
            letter_goo("shows" + i, "ABC".sub_string(i, 1), 0.085, 0.965 + i * 0.137, 0.118, rows[i][0]);
            text_left(rows[i][1], 0.235, 1.027 + i * 0.137, 0.039, "light");
        }
    } else {
        text_left("Found " + this.found + " of " + this.played, 0.085, 0.99, 0.046, "light");
        text_right("Tries it took", 0.915, 0.99, 0.036, "light");
        let most = 1;
        for n in this.counts { most = max(most, n); }
        for i in 0..6 {
            let y = 1.035 + i * 0.056;
            text("" + (i + 1), 0.11, y + 0.023, 0.04, "light");
            let n = this.counts[i];
            rect(0.15, y, 0.07 + 0.695 * n / most, 0.045, 0.02, if n > 0 { "right" } else { "empty" });
            text("" + n, 0.185, y + 0.0245, 0.034, "light");
        }
    }
}

fn draw_play() {
    let g = this[this.mode];
    let ended = over(g) && !this.turning();
    rect(0.02, 0.02, 0.13, 0.09, 0.045, "deep");
    sign("arrow", 0.055, 0.035, 0.06, 0.06, "light", 180);
    badge(if this.mode == "today" { date_of(g.day).name } else { "Practice " + this.number }, 0.18, 0.0225, 0.5);
    if this.mode == "today" { badge("sun", paint("gold"), "" + this.streak_now(), 0.71, 0.0225, 0.27); } else if this.can_hint() { draw_button(this.hint_spot(), "Hint", "calm", true); }

    let size = 0.128;
    let left = 0.5 - size * 2.5;
    let n = g.tries.len();
    for r in 0..6 {
        let y = 0.135 + r * size;
        let m = if r < n { marks(g.tries[r], g.word) } else { [] };
        for i in 0..5 {
            let x = left + i * size;
            if r < n {
                let turned = r < n - 1 || this.shown > i * 1.0;
                let pop = if r == n - 1 && turned && this.turning() { limit((this.shown - i) * 1.6, 0.0, 1.0) } else { 1.0 };
                let squash = if pop < 1.0 { 0.55 + 0.45 * pop } else { 1.0 };
                letter_goo("g" + r + i, g.tries[r].sub_string(i, 1), x + size * (1.0 - squash) / 2.0, y + size * (1.0 - squash) / 2.0, size * squash, if turned { m[i] } else { 3 });
            } else {
                dent(x + 0.007, y + 0.007, size - 0.014, size - 0.014, 0.03, "empty");
                if r == n && i >= this.typed.len() && !over(g) && (g.shows ?? []).contains(i) { text(g.word.sub_string(i, 1), x + size / 2.0, y + size * 0.52, size * 0.56, "gold"); sign("star", x + size * 0.62, y + size * 0.08, size * 0.3, size * 0.3, "gold", 12); }
                if r == n && !over(g) && i < this.typed.len() { let s = size * grow("typed" + r + i + this.typed.sub_string(i, 1)); letter_goo("g" + r + i, this.typed.sub_string(i, 1), x + (size - s) / 2.0, y + (size - s) / 2.0, s, 3); }
            }
        }
    }
    // Our goo keeps an eye on the row being filled in
    let row = if ended || over(g) || (this.turning() && this.typed == "") { n - 1 } else { n };
    let feel = if ended { if solved(g) { "joy" } else { "surprised" } } else if this.turning() { "surprised" } else { "happy" };
    goo(#{ name: "host", x: 0.018, y: glide("host", 0.135 + max(row, 0) * size - 0.01), size: 0.145, color: "host", mood: feel, look_x: 0.9, look_y: 0 });

    if ended { this.draw_end(g); return; }
    let know = this.known();
    for k in keys_at() {
        let words = switch k.id { "enter" => "Enter", "back" => "Del", _ => k.id };
        if words.len() > 1 { draw_button(k, "", if k.id == "enter" && this.typed.len() == 5 { "go" } else { "tool" }, true); text(words, k.x + k.w / 2.0, k.y + k.h / 2.0, 0.044, "light"); continue; }
        let m = know[k.id];
        if m == 0 { dent(k.x, k.y, k.w, k.h, 0.024, "spent"); text(k.id, k.x + k.w / 2.0, k.y + k.h / 2.0, 0.05, fade("none", 0.75)); continue; }
        rect(k.x, k.y, k.w, k.h, 0.024, if m == 2 { "right" } else if m == 1 { "near" } else { "key" });
        text(k.id, k.x + k.w / 2.0, k.y + k.h * if m == () { 0.5 } else { 0.62 }, 0.056, if m == () { "ink" } else { "light" });
        if m == 2 { sign("star", k.x + k.w / 2.0 - 0.019, k.y + 0.01, 0.038, 0.038, "gold"); }
        if m == 1 { badge_arrows(k.x + k.w / 2.0 - 0.026, k.y + 0.01, 0.052); }
    }
}

fn draw_end(g) {
    let won = solved(g);
    rect(0.04, 0.94, 0.92, 0.455, 0.06, "deep");
    rect(0.055, 0.955, 0.89, 0.425, 0.048, "milk");
    let found = if demo() { "Found it!" } else { "You found it!" };
    text(if won { ["In one? Wow!", "Two tries! Amazing!", found, found, found, "Just in time!"][g.tries.len() - 1] } else { "The word was" }, 0.5, 1.01, 0.058, if won { "good" } else { "ink" });
    if won { text(if this.mode == "today" { "Your streak: " + this.streak_words() } else { "In " + g.tries.len() + (if g.tries.len() == 1 { " try" } else { " tries" }) + if (g.shows ?? []).is_empty() { "" } else { ", with " + counted(g.shows.len(), "hint") } }, 0.5, 1.115, 0.056, "ink"); }
    else { for i in 0..5 { letter_goo("was" + i, g.word.sub_string(i, 1), 0.245 + i * 0.102, 1.05, 0.1, 4); } }
    text(if this.mode == "today" { if won { "A new word comes at midnight" } else { "Playing counts too. Your streak: " + this.streak_words() } } else if won { "There's always another" } else { "A tricky one. The next is yours." }, 0.5, 1.187, 0.038, "ink");
    let b = this.end_buttons();
    draw_button(b[0], b[0].label, "go", true);
    draw_button(b[1], b[1].label, "tool", true);
}

// On a phone held sideways: the tries, then the top row and the letters beside them
fn sideways() {
    if this.screen == "home" || (over(this[this.mode]) && !this.turning()) { return (); }
    [[0.015, 0.12, 0.835, 0.81], [0.01, 0.01, 0.98, 0.11], [0.005, 0.95, 0.99, 0.46]]
}
