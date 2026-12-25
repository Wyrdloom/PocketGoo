// Four Groups: sort 16 words into four groups of four. Each word is a goo, and four that belong together become one.
// content's `puzzles` has a list for each puzzle, with four of "What they share: WORD WORD WORD WORD". The day decides
// which is today's, and the days before today are there to play freely. Both keep their own game: `today` and `more`.

fn theme() { #{ button: "go", star: "gold", panel: "milk" } }
fn puzzles() { content("puzzles").len() }
fn group_signs() { ["flower", "moon", "heart", "gem"] }

fn start(puzzle) { #{ screen: "home", mode: "today", today: #{ day: -1 }, more: if demo() { new_game(max(today(), puzzles()) - 1 - random(puzzles() - 1)) } else { #{ day: -1 } }, chosen: [], says: "", feel: "happy", since: 9.0, diary: new_diary(), done: #{} } }

/* ---- Puzzles ---- */

fn groups(n) {
    let all = [];
    for line in content("puzzles")[n] { let at = line.index_of(": "); all.push(#{ title: line.sub_string(0, at), words: line.sub_string(at + 2).split(" ") }); }
    all
}
fn new_game(day) {
    let n = day % puzzles();
    let words = [];
    for g in groups(n) { words += g.words; }
    #{ day: day, n: n, tiles: shuffled(words), found: [], tries: [], misses: 0, hints: [] }
}
fn group_of(g, word) { let all = groups(g.n); for i in 0..4 { if all[i].words.contains(word) { return i; } } -1 }
fn over(g) { g.day >= 0 && g.found.len() == 4 }
// Three stars at first. A hint takes one, and so do the second mistake and the fifth, but one always stays
fn earned(g) { max(1, 3 - g.hints.len() - (if g.misses > 1 { 1 } else { 0 }) - (if g.misses > 4 { 1 } else { 0 })) }

fn open_today() { this.mode = "today"; if this.today.day != today() { this.today = new_game(today()); } }
// The latest day before today whose puzzle isn't done, then one that can still be done better, then any
fn open_more() {
    this.mode = "more";
    if this.more.day >= 0 && !over(this.more) && this.more.day % puzzles() != today() % puzzles() { return; }
    // (The first days there are have none before them)
    let now = max(today(), puzzles());
    for most in [0, 2, 3] {
        for back in 1..puzzles() {
            let day = now - if most == 3 { 1 + random(puzzles() - 1) } else { back };
            if (this.done["" + day % puzzles()] ?? 0) <= most { this.more = new_game(day); return; }
        }
    }
}
fn fresh_look() { this.chosen = []; this.feel = "happy"; this.since = 9.0; this.says = ""; }

/* ---- Playing ---- */

fn say(words, feel) { this.says = words; this.feel = feel; this.since = 0.0; }

fn check() {
    if this.chosen.len() < 4 { this.say("Choose four first", "happy"); return; }
    let g = this[this.mode];
    let four = [];
    for w in this.chosen { four.push(group_of(g, w)); }
    four.sort();
    let key = this.chosen;
    key.sort();
    if g.tries.some(|t| t[1] == key) { this.say("You've tried those four", "happy"); sound("no"); return; }
    this[this.mode].tries.push([four, key]);
    let most = 0;
    for i in 0..4 { most = max(most, four.filter(|v| v == i).len()); }
    if most < 4 {
        this[this.mode].misses += 1;
        this.say(if most == 3 { "So close! Only one is wrong" } else { "Not those four. Try others" }, if most == 3 { "surprised" } else { "sad" });
        shake(0.35);
        sound(if most == 3 { "near" } else { "no" });
        return;
    }
    this[this.mode].found.push(four[0]);
    let rest = [];
    for w in g.tiles { if !this.chosen.contains(w) { rest.push(w); } }
    this[this.mode].tiles = rest;
    // (The last four are chosen already, since nothing's left to sort out)
    this.chosen = if rest.len() == 4 { rest } else { [] };
    this.say(if rest.len() == 4 { "And the last four? Check them!" } else { "Yes, they belong together!" }, "joy");
    burst(0.5, 0.21 + g.found.len() * 0.18, "group" + (four[0] + 1), 26);
    sound("found");
    if over(this[this.mode]) { this.finish(); }
}

fn finish() {
    let g = this[this.mode];
    let stars = earned(g);
    let id = "" + g.n;
    this.done[id] = max(this.done[id] ?? 0, stars);
    if this.mode == "today" { this.keep_day(g.day, if stars == 3 { 2 } else { 1 }); }
    fireworks(["group1", "group2", "group3", "group4"], 0.4);
    sound("won");
}

// First two words that belong together, and asked again, what their group shares. Both are for one star, and it's told again
// for nothing until that group is found. (`told` are the groups whose title was told; older games have only `hints`)
fn hint_now() {
    let g = this[this.mode];
    let at = -1;
    for h in g.hints { if !g.found.contains(h) { at = h; } }
    if at < 0 {
        for i in 0..4 { if !g.found.contains(i) { at = i; break; } }
        this[this.mode].told = g.told ?? g.hints;
        this[this.mode].hints.push(at);
        let two = groups(g.n)[at].words;
        this.say(two[0] + " and " + two[1] + " belong together", "happy");
        sound("near");
        return;
    }
    if g.told != () && !g.told.contains(at) { this[this.mode].told.push(at); }
    this.say("Look for: " + groups(g.n)[at].title, "happy");
    sound("near");
}

fn tile_spots(g) {
    let all = [];
    for i in 0..g.tiles.len() {
        let w = g.tiles[i];
        all.push(#{ id: w, x: 0.025 + (i % 4) * 0.2375 + 0.004, y: 0.135 + (g.found.len() + i / 4) * 0.18, w: 0.2295, h: 0.17, label: w + if this.chosen.contains(w) { ", chosen" } else { "" } });
    }
    all
}
fn play_buttons() {
    let all = [];
    let names = [["mix", "Mix"], ["clear", "Clear"], ["hint", "Hint"], ["check", "Check"]];
    let x = 0.025;
    for i in 0..4 { let w = if i == 3 { 0.32 } else { 0.2 }; all.push(#{ id: names[i][0], x: x, y: 0.885, w: w, h: 0.125, label: names[i][1] }); x += w + 0.01; }
    all
}
fn end_buttons() { [#{ id: "again", x: 0.48, y: 1.235, w: 0.44, h: 0.13, label: "Next puzzle" }, #{ id: "home", x: 0.08, y: 1.235, w: 0.37, h: 0.13, label: "Done" }] }
fn home_buttons() { [#{ id: "today", x: 0.06, y: 0.61, w: 0.88, h: 0.15, label: "Today's puzzle" }, #{ id: "more", x: 0.06, y: 0.785, w: 0.88, h: 0.125, label: "Earlier days" }] }

fn spots() {
    if this.screen == "home" { return home_buttons(); }
    let g = this[this.mode];
    let list = if over(g) { end_buttons() } else { this.tile_spots(g) + play_buttons() };
    list.push(#{ id: "leave", x: 0.02, y: 0.02, w: 0.13, h: 0.09, label: "Back" });
    list
}

fn on_spot(id) {
    switch id {
        "today" => { this.open_today(); this.screen = "play"; this.fresh_look(); sound("tap"); }
        "more" | "again" => { this.open_more(); this.screen = "play"; this.fresh_look(); sound("tap"); }
        "home" | "leave" => { this.screen = "home"; this.fresh_look(); sound("tap"); }
        "mix" => { this[this.mode].tiles = shuffled(this[this.mode].tiles); sound("mix"); }
        "clear" => { if this.chosen.len() == 0 { return false; } this.chosen = []; sound("tap"); }
        "hint" => this.hint_now(),
        "check" => this.check(),
        _ => {
            let at = this.chosen.index_of(id);
            if at >= 0 { this.chosen.remove(at); sound("tap"); }
            else if this.chosen.len() == 4 { this.say("That's four. Check them, or let one go", "happy"); sound("no"); }
            else { this.chosen.push(id); sound("pick"); }
        }
    }
    "keep"
}
fn on_key(key) {
    if this.screen != "play" || over(this[this.mode]) { return false; }
    switch key { "c" => this.on_spot("check"), "m" => this.on_spot("mix"), "h" => this.on_spot("hint"), "Backspace" => this.on_spot("clear"), _ => false }
}
// (A glum or surprised goo cheers up again after a while)
fn on_frame(seconds) {
    if this.screen != "play" || this.since > 2.4 { return false; }
    this.since += seconds;
    if this.since > 2.4 { this.feel = "happy"; }
    true
}

fn finished() { false }
fn status() {
    if this.screen == "home" { return if this.streak_now() > 0 { "Your streak is " + this.streak_words() } else { "Sort 16 words into four groups" }; }
    let g = this[this.mode];
    if over(g) { return "All sorted, with " + earned(g) + if earned(g) == 1 { " star" } else { " stars" }; }
    "Found " + g.found.len() + " of 4. Mistakes: " + g.misses
}
fn today_over() { this.mode == "today" && this.screen == "play" && this.today.day == today() && over(this.today) }

// What the Share buttons say: which groups each try took from, and never a word
fn share() {
    if this.screen != "play" { return ""; }
    let g = this[this.mode];
    if !over(g) { return ""; }
    let stars = earned(g);
    let words = "Four Groups, " + date_of(g.day).name + ": " + stars + if stars == 1 { " star" } else { " stars" };
    if this.mode == "today" && this.streak_now() > 1 { words += ", " + this.streak_words() + " in a row"; }
    for t in g.tries { words += "\n"; for i in t[0] { words += ["▲", "●", "■", "★"][i]; } }
    words
}

/* ---- The demo ---- */

// (start() gives a demo one of the days before today, by chance)
fn watch_key() { if this.more.day < 0 || over(this.more) { this.open_more(); } "" + this.more.n }
fn watch_start() { this.mode = "more"; this.screen = "play"; this.fresh_look(); }
fn next_press() {
    let g = this.more;
    if over(g) { if this.end_seen != true { this.end_seen = true; return ["wait", 3.5]; } return "next"; }
    let at = 0; while g.found.contains(at) { at += 1; }
    // What four of them could share comes first, and then those four
    if this.looks != at { let first = this.looks == (); this.looks = at; if first { return ["wait", 2.0]; } }
    let group = groups(g.n)[at];
    if this.chosen.len() == 0 && this.says != group.title + "?" { this.say(group.title + "?", "happy"); return ["wait", 1.7]; }
    for w in group.words { if !this.chosen.contains(w) { return #{ act: ["spot", w], aim: 0.5, rest: 0.2 }; } }
    #{ act: ["spot", "check"], aim: 0.6, rest: 1.4 }
}

/* ---- Drawing ---- */

fn draw() { if this.screen == "home" { this.draw_home(); } else { this.draw_play(); } }

fn draw_home() {
    for i in 0..4 {
        let y = 0.045 + wave(1.2, i * 1.1) * 0.008;
        goo(#{ name: "title" + i, x: 0.13 + i * 0.19, y: y, size: 0.17, color: "group" + (i + 1), mood: ["happy", "joy", "happy", "joy"][i] });
        sign(group_signs()[i], 0.13 + i * 0.19 + 0.057, y + 0.098, 0.056, 0.056, "light");
    }
    this.draw_streak(0.255, "group3");
    let b = home_buttons();
    let now = this.today.day == today();
    let done = now && over(this.today);
    draw_today(b[0], if done { "See Today's Puzzle" } else if now && this.today.tries.len() > 0 { "Go On with Today's" } else { "Today's Puzzle" }, done);
    draw_button(b[1], "Earlier Days", "calm", true);

    rect(0.04, 0.94, 0.92, 0.445, 0.05, "deep");
    let sorted = this.done.len();
    if sorted == 0 {
        // What to do, in one picture
        let words = ["TEA", "MILK", "JUICE", "WATER"];
        for i in 0..4 { draw_tile("shows" + i, words[i], 0.085 + i * 0.2095, 0.965, 0.2015, 0.15, false, "happy"); }
        sign("arrow", 0.465, 1.127, 0.07, 0.07, "gold", 90);
        draw_found("shows", 1, "Drinks", words, 0.085, 1.21, 0.83, 0.15);
    } else {
        let stars = 0;
        let best = 0;
        for id in this.done.keys() { stars += this.done[id]; if this.done[id] == 3 { best += 1; } }
        let rows = [["check", "Puzzles sorted", "" + sorted + " of " + puzzles()], ["star", "Stars", "" + stars], ["crown", "With three stars", "" + best]];
        for i in 0..3 {
            let y = 0.972 + i * 0.131;
            sign(rows[i][0], 0.09, y, 0.085, 0.085, "gold");
            text_left(rows[i][1], 0.21, y + 0.046, 0.046, "light");
            text_right(rows[i][2], 0.905, y + 0.046, 0.054, "light");
        }
    }
}

// A word's goo. A chosen one stands up out of the rest, in another color and with a check
fn draw_tile(name, word, x, y, w, h, on, mood) {
    let up = glide(name + " up", if on { 1.0 } else { 0.0 });
    y -= up * 0.012;
    goo(#{ name: name, x: x, y: y, w: w, h: h, color: if on { "chosen" } else { "tile" }, mood: mood, face: 0.46, clear: 0.2, loose: 0.5 });
    text(word, x + w / 2.0, y + h * 0.69, min(0.044, (w - 0.022) * 1.42 / word.len()), if on { "light" } else { "ink" });
    if on { let s = 0.052; plain_oval(x + w - s * 0.95, y - s * 0.1, s, s, "light"); sign("check", x + w - s * 0.79, y + s * 0.06, s * 0.68, s * 0.68, "good"); }
}
// Four goos that became one, with what they share
fn draw_found(name, i, title, words, x, y, w, h) {
    let g = grow(name + " found" + i);
    let wide = w * (0.7 + 0.3 * g);
    let left = x + (w - wide) / 2.0;
    pool(left, y, wide, h, 0.06, "group" + (i + 1));
    // (Smooth behind the words, where bubbles would be in the way)
    plain_rect(left + h * 0.86, y + h * 0.1, wide - h * 1.5, h * 0.8, 0.04, "group" + (i + 1));
    goo(#{ name: name + " one" + i, x: left + 0.022, y: y + h * 0.17, size: h * 0.7, color: "group" + (i + 1), mood: "joy", clear: 0.3 });
    sign(group_signs()[i], left + wide - 0.098, y + h * 0.28, 0.072, 0.072, "light");
    let mid = x + w * 0.505;
    let line = "";
    for word in words { line += (if line == "" { "" } else { ", " }) + word; }
    text(title, mid, y + h * 0.33, fits(title, w - 0.29, 0.05), "light");
    text(line, mid, y + h * 0.7, fits(line, w - 0.27, 0.036), "light");
}

fn draw_play() {
    let g = this[this.mode];
    let all = groups(g.n);
    let ended = over(g);
    rect(0.02, 0.02, 0.13, 0.09, 0.045, "deep");
    sign("arrow", 0.055, 0.035, 0.06, 0.06, "light", 180);
    badge(date_of(g.day).name, 0.18, 0.0225, 0.5);
    star_badge(earned(g), 0.71, 0.0225, 0.27);
    let key = "p" + g.n + " ";
    for r in 0..g.found.len() { let i = g.found[r]; draw_found(key, i, all[i].title, all[i].words, 0.025, 0.137 + r * 0.18, 0.95, 0.166); }
    if ended { this.draw_end(g); return; }
    let glum = this.since < 1.4 && (this.feel == "sad" || this.feel == "surprised");
    for s in this.tile_spots(g) {
        let on = this.chosen.contains(s.id);
        draw_tile(key + s.id, s.id, glide(key + s.id + "x", s.x), glide(key + s.id + "y", s.y), s.w, s.h, on, if on { if glum { this.feel } else { "joy" } } else { "happy" });
    }
    for b in play_buttons() { draw_button(b, b.label, if b.id == "check" { if this.chosen.len() == 4 { "go" } else { "off" } } else { "tool" }, true); }
    goo(#{ name: "host", x: 0.045, y: 1.095, size: 0.25, color: "host", mood: this.feel });
    sign("petal", 0.3, 1.165, 0.07, 0.09, "deep", -90);
    rect(0.345, 1.075, 0.625, 0.27, 0.06, "deep");
    text_box(if this.says != "" { this.says } else { "Which four words belong together?" }, 0.375, 1.09, 0.565, 0.24, 0.056, "light");
}

fn draw_end(g) {
    let stars = earned(g);
    rect(0.04, 0.885, 0.92, 0.51, 0.06, "deep");
    rect(0.055, 0.9, 0.89, 0.48, 0.048, "milk");
    text(["Well sorted!", "Well done!", "Sorted like a star!"][stars - 1], 0.5, 0.96, 0.062, "good");
    for i in 0..3 { let s = 0.115 * if i < stars { grow("end" + g.n + this.mode + i) } else { 1.0 }; sign("star", 0.36 + i * 0.14 - s / 2.0, 1.065 - s / 2.0, s, s, if i < stars { "gold" } else { fade("tool", 0.25) }); }
    let words = (if g.misses == 0 { "Not one mistake" } else { "" + g.misses + if g.misses == 1 { " mistake" } else { " mistakes" } }) + (if g.hints.len() == 0 { "" } else { ", " + g.hints.len() + if g.hints.len() == 1 { " hint" } else { " hints" } });
    text(words + if this.mode == "today" { ". Your streak: " + this.streak_words() } else { "" }, 0.5, 1.18, 0.04, "ink");
    let b = end_buttons();
    draw_button(b[0], b[0].label, "go", true);
    draw_button(b[1], b[1].label, "tool", true);
}

// On a phone held sideways: the words, then the top row, the buttons, and the host beside them
fn sideways() {
    if this.screen == "home" || over(this[this.mode]) { return (); }
    [[0.01, 0.125, 0.98, 0.745], [0.01, 0.01, 0.98, 0.11], [0.01, 0.875, 0.98, 0.145], [0.01, 1.06, 0.98, 0.3]]
}
