// Rhyme Time: a board of words that falls into chains. Sliding through touching words that rhyme links them, and a whole chain
// gives back the verse that ends in its rhyme.
// A rhyme in `content` is #{ ends, words, lines, clash }: how most of it is spelled, its words, its verse, and the other rhymes
// that are too near to it to share a board. A level is [name, rows of words, rhymes ([] picks them), an ending two of the rhymes
// share without rhyming, whether one word rhymes with none].
// `rows` is the board, "" where it has none. `sets` are #{ key, at: a way through its words, done: the turn it was linked in or 0 }.
// `chain` is what's linked now, and only its first `sure` words are known to rhyme while it's being slid.

fn theme() { #{ button: "#d8578a", panel: "#fffaf2", path: "#ffe2c2", closed: "#7f7aa8", good: "#1f8a5b", shade: "#2a1f55e0", off: "#7d74a6" } }
fn journey() {
    let names = []; for l in content("levels") { names.push(l[0]); }
    #{ pages: ["Daisy Green", "Echo Canyon", "Lookalike Lake", "Moonlit Stage"], each: 8, names: names, wild: "Encore", more: "More encores", low: 0.16 }
}
fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, tries: 0, luck: 1, time: 0.0,
        phase: "play", wait: 0.0, plan: #{}, rows: [], sets: [], chain: [], sure: 0, done: 0, hints: 0, wrong: 0, tip: (),
        verse: "", verse_time: 0.0, says: "", says_time: 0.0, book: [], book_at: -1
    };
    game.trek_play(1);
    game.tell("start");
    game
}

/* ---- Making a board ---- */

fn make(plan) { [plan.look, plan.rows.to_int(), [], if plan.twins { "any" } else { "" }, plan.loner] }
fn begin(n) {
    let l = if n == 0 { make_level(9, today()) } else if n > trek_last() { make_level(n - trek_last()) } else { content("levels")[n - 1] };
    this.tries += 1;
    this.luck = if n == 0 { (today() * 7919 + 113) % 2000000011 } else { (n * 104729 + this.tries * 15485863 + 53) % 2000000011 };
    this.plan = #{ name: l[0], loner: l[4] };
    this.chain = []; this.sure = 0; this.done = 0; this.hints = 0; this.wrong = 0; this.tip = (); this.verse = ""; this.says_time = 0.0;
    this.phase = "play"; this.wait = 0.0; this.book_at = -1;
    let keys = l[2]; let ending = l[3];
    if keys.len() == 0 {
        if ending != "" { let twins = content("twins"); let t = twins[this.dice(twins.len())]; keys = [t[0], t[1]]; ending = t[2]; }
        keys = this.pick_rhymes(keys, max(min(l[1], 5), 3));
    }
    this.lay_out(l[1], keys, ending, l[4]);
    if n > 8 && n <= 32 && n % 8 == 1 { this.tell("land" + (n - 1) / 8); }
}
fn mixed(list) { for i in 0..list.len() { let j = i + this.dice(list.len() - i); let was = list[i]; list[i] = list[j]; list[j] = was; } list }
fn pick_rhymes(keys, n) {
    let rhymes = content("rhymes"); let shut = " "; for k in keys { shut += k + " " + rhymes[k].clash; }
    // (Those whose verse isn't in the book yet come first, but not today, when everybody gets the same)
    for fresh in [true, false] {
        for key in this.mixed(content("order")) {
            if keys.len() >= n { break; }
            if shut.contains(" " + key + " ") || (fresh && this.trek.level > 0 && this.book.contains(key)) { continue; }
            keys.push(key); shut += key + " " + rhymes[key].clash;
        }
    }
    keys
}
fn lay_out(rows, keys, ending, loner) {
    let rhymes = content("rhymes"); let all = rows * 4; let left = all - if loner { 1 } else { 0 };
    // How many words each chain gets
    let sizes = []; for k in keys { sizes.push(0); }
    while left > 0 { let gave = false; for i in 0..keys.len() { if left > 0 && sizes[i] < rhymes[keys[i]].words.len() { sizes[i] += 1; left -= 1; gave = true; } } if !gave { break; } }
    // One way through the whole board, turned about at its ends many times, and then cut into chains
    let way = []; for r in 0..rows { for c in 0..4 { way.push([r, if r % 2 == 0 { c } else { 3 - c }]); } }
    for i in 0..70 {
        if i % 2 == 0 { way.reverse(); }
        let e = way[0]; let near = [];
        for k in 2..way.len() { if touching(e, way[k]) { near.push(k); } }
        if near.len() == 0 { continue; }
        let k = near[this.dice(near.len())]; let head = way.extract(0, k); head.reverse(); way = head + way.extract(k);
    }
    let up = (6 - rows) / 2;
    this.rows = []; for r in 0..6 { this.rows.push(["", "", "", ""]); }
    this.sets = []; let from = 0; let alone = if loner { this.dice(keys.len() + 1) } else { -1 };
    for i in 0..keys.len() + 1 {
        if i == alone { let at = way[from]; from += 1; let words = content("loners"); this.rows[at[0] + up][at[1]] = words[this.dice(words.len())]; }
        if i == keys.len() { break; }
        // Words that look like another rhyme's go first
        let first = []; let then = [];
        for w in this.mixed(rhymes[keys[i]].words) { if ending != "" && w.ends_with(ending) && first.len() < 3 { first.push(w); } else { then.push(w); } }
        let words = this.mixed((first + then).extract(0, sizes[i])); let at = [];
        for w in words { let p = way[from]; from += 1; this.rows[p[0] + up][p[1]] = w; at.push([p[0] + up, p[1]]); }
        this.sets.push(#{ key: keys[i], at: at, done: 0 });
    }
}
fn touching(a, b) { a != b && abs(a[0] - b[0]) < 2 && abs(a[1] - b[1]) < 2 }

/* ---- Linking ---- */

fn say(words) { this.says = words; this.says_time = 3.2; }
fn word_at(at) { this.rows[at[0]][at[1]] }
fn is_word(row, col) { row >= 0 && row < 6 && col >= 0 && col < 4 && this.rows[row][col] != "" }
fn set_of(at) { for i in 0..this.sets.len() { if this.sets[i].at.contains(at) { return i; } } -1 }
fn is_done(at) { let i = this.set_of(at); i >= 0 && this.sets[i].done > 0 }
fn let_go() { this.chain = []; this.sure = 0; }

// Looks at the words added since the last look. Those that rhyme stay
fn check() {
    if this.chain.len() == 0 { return; }
    let i = this.set_of(this.chain[0]);
    if this.sure == 0 { this.sure = 1; }
    while this.sure < this.chain.len() {
        let at = this.chain[this.sure];
        if i >= 0 && this.sets[i].at.contains(at) { this.sure += 1; continue; }
        let a = this.word_at(this.chain[this.sure - 1]); let b = this.word_at(at);
        this.chain.truncate(this.sure); this.wrong += 1; sound("no"); shake(0.2);
        this.say(a + " and " + b + " don't rhyme");
        return;
    }
    if this.chain.len() < 2 { return; }
    let more = this.sets[i].at.len() - this.chain.len();
    if more > 0 { sound("so_far"); this.say("They rhyme! " + more + if more == 1 { " more word does too" } else { " more words do too" }); return; }
    this.done += 1; this.sets[i].done = this.done;
    let key = this.sets[i].key; this.verse = key; this.verse_time = 0.0; this.says_time = 0.0;
    if !this.book.contains(key) { this.book.push(key); }
    if this.tip != () && this.tip[0] == i { this.tip = (); }
    this.sets[i].at = this.chain;
    for at in this.chain { let b = cell(at[0], at[1]); burst(b.x + b.w / 2.0, b.y + b.h / 2.0, set_color(i), 5); }
    this.let_go();
    sound("chain");
    // (Kept at once, so leaving while the verse is read doesn't lose it)
    if this.done == this.sets.len() { this.trek_won(this.stars_now()); this.phase = "read"; this.wait = 0.0; }
}
fn slips() { this.hints + max(this.wrong - 1, 0) }
fn stars_now() { let n = this.slips(); if n == 0 { 3 } else if n < 4 { 2 } else { 1 } }
fn set_color(i) { ["f0", "f1", "f2", "f3", "f4", "f5"][i % 6] }

// First two words that go together, and then the whole chain
fn give_hint() {
    if this.phase != "play" { return false; }
    if this.tip != () && this.tip[1] > 1 { return false; }
    if this.tip != () { this.tip[1] = 2; } else {
        // (Of the chain that's begun, or of the shortest one left)
        let best = if this.chain.len() > 0 { this.set_of(this.chain[0]) } else { -1 };
        if best < 0 { for i in 0..this.sets.len() { if this.sets[i].done == 0 && (best < 0 || this.sets[i].at.len() < this.sets[best].at.len()) { best = i; } } }
        this.tip = [best, 1];
    }
    this.hints += 1; this.let_go(); sound("hint");
    let at = this.sets[this.tip[0]].at;
    this.say(if this.tip[1] == 1 { this.word_at(at[0]) + " goes with " + this.word_at(at[1]) } else { "Follow the numbers" });
    true
}

/* ---- Time ---- */

fn on_frame(seconds) {
    this.time += seconds;
    if this.talk_frame(seconds) { return true; }
    if this.on_map() { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    this.verse_time += seconds;
    if this.phase == "read" { this.wait += seconds; if this.wait > 6.5 { this.show_end(); } }
    true
}
fn show_end() {
    this.phase = "won"; this.wait = 0.0;
    sound("won"); fireworks(["star", "f0", "f2", "f4"], 0.3);
    if this.trek.level == trek_last() { this.tell("end"); }
}

/* ---- Pressing ---- */

fn has_grid() { !this.on_map() && !this.talking() && this.phase == "play" }
fn book_pages() { max((this.book.len() + 1) / 2, 1) }
// On a phone held sideways: the words, and beside them the buttons, the verse, and what was said last
fn sideways() {
    if !this.has_grid() { return (); }
    // (Only the rows with words, so a small level's are larger)
    let first = 0; while first < 5 && this.rows[first].all(|w| w == "") { first += 1; }
    let last = 5; while last > first && this.rows[last].all(|w| w == "") { last -= 1; }
    [[0.02, 0.498 + first * 0.16, 0.96, (last - first + 1) * 0.16 + 0.015], [0.03, 0.03, 0.94, 0.12], [0.27, 0.165, 0.71, 0.33], [0.02, 1.475, 0.96, 0.09]]
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() {
        if this.book_at < 0 { return this.trek_spots() + [#{ id: "book", x: 0.05, y: view_height() - 0.315, w: 0.9, h: 0.115, label: "Your book: " + this.book.len() + " of " + content("order").len() + " verses" }]; }
        let all = [#{ id: "shut", x: 0.3, y: 1.42, w: 0.4, h: 0.13, label: "Close the book" }];
        if this.book_at > 0 { all.push(#{ id: "back", x: 0.06, y: 1.42, w: 0.2, h: 0.13, label: "Page before" }); }
        if this.book_at + 1 < this.book_pages() { all.push(#{ id: "on", x: 0.74, y: 1.42, w: 0.2, h: 0.13, label: "Next page" }); }
        return all;
    }
    if this.phase == "won" { return this.trek_end_spots(); }
    if this.phase == "read" { return [#{ id: "read", x: 0.0, y: 0.0, w: 1.0, h: view_height(), label: "Go on" }]; }
    [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }, #{ id: "hint", x: 0.79, y: 0.03, w: 0.18, h: 0.12, label: "Hint" }]
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    // (The end card has an "on" too, which goes to the next level)
    if this.on_map() || id == "read" || id == "hint" { switch id {
        "book" => { this.book_at = 0; sound("tap"); return "keep"; }
        "shut" => { this.book_at = -1; sound("tap"); return "keep"; }
        "back" => { this.book_at = max(this.book_at - 1, 0); sound("tap"); return "keep"; }
        "on" => { this.book_at = min(this.book_at + 1, this.book_pages() - 1); sound("tap"); return "keep"; }
        "read" => { this.show_end(); return "keep"; }
        "hint" => { return if this.give_hint() { "keep" } else { false }; }
        _ => {}
    } }
    this.trek_spot(id)
}
fn on_drag(row, col, first) {
    if this.phase != "play" { return false; }
    let at = [row, col];
    if !this.is_word(row, col) || this.is_done(at) { if first { this.let_go(); } return first; }
    let k = this.chain.index_of(at);
    if first {
        // From a word of the chain it goes on, and anywhere else a new one begins
        if k >= 0 { this.chain.truncate(k + 1); this.sure = min(this.sure, k + 1); } else { this.chain = [at]; this.sure = 1; }
        sound("step"); return true;
    }
    if k >= 0 { if k == this.chain.len() - 1 { return false; } this.chain.truncate(k + 1); this.sure = min(this.sure, k + 1); sound("step"); return true; }
    if this.chain.len() == 0 { this.chain = [at]; this.sure = 1; sound("step"); return true; }
    if !touching(this.chain[this.chain.len() - 1], at) { return false; }
    this.chain.push(at); sound("step");
    true
}
fn on_drag_end() { if this.phase != "play" || this.chain.len() == 0 { return false; } if this.chain.len() > this.sure { this.check(); } "keep" }
fn on_tap(row, col) {
    if this.phase != "play" || !this.is_word(row, col) { return false; }
    let at = [row, col];
    // (A chain that's done says its verse again)
    if this.is_done(at) { this.verse = this.sets[this.set_of(at)].key; this.verse_time = 0.0; this.says_time = 0.0; sound("tap"); return "keep"; }
    let k = this.chain.index_of(at);
    if k >= 0 { let n = if k == this.chain.len() - 1 { k } else { k + 1 }; this.chain.truncate(n); this.sure = n; sound("step"); return "keep"; }
    if this.chain.len() > 0 && touching(this.chain[this.chain.len() - 1], at) { this.chain.push(at); this.check(); return "keep"; }
    this.chain = [at]; this.sure = 1; sound("step");
    "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if key == "Escape" || key == "Backspace" {
        if this.on_map() { if this.book_at >= 0 { this.book_at = -1; } else { this.trek.screen = "play"; } return "keep"; }
        if this.phase == "read" { this.show_end(); return "keep"; }
        if this.chain.len() > 0 { if key == "Escape" { this.let_go(); } else { this.chain.pop(); this.sure = this.chain.len(); } sound("step"); return "keep"; }
        if key == "Backspace" { return false; }
        this.open_trek(); return "keep";
    }
    if this.on_map() && this.book_at >= 0 { return false; }
    if this.on_map() { return if key == "t" { this.on_spot("today") } else if key == "b" { this.on_spot("book") } else { false }; }
    if this.phase == "won" { return if key == "r" { this.on_spot("again") } else if key == "m" { this.on_spot("map") } else { false }; }
    if this.phase == "read" { if key == " " || key == "Enter" { this.show_end(); return "keep"; } return false; }
    if key == "1" || key == "h" { return if this.give_hint() { "keep" } else { true }; }
    false
}
fn describe(row, col) {
    if !this.is_word(row, col) { return "Nothing here"; }
    let at = [row, col]; let out = this.word_at(at); let k = this.chain.index_of(at);
    if this.is_done(at) { return out + ", linked"; }
    if k >= 0 { out += ", word " + (k + 1) + " of your chain"; }
    if this.tip != () { let n = this.sets[this.tip[0]].at.index_of(at); if n >= 0 && (n < 2 || this.tip[1] > 1) { out += ", number " + (n + 1) + " of the hint"; } }
    out
}
fn status() { "" }
fn finished() { false }
fn share() {
    if this.trek.level == 0 && this.phase == "won" { return "Today's Rhyme Time: " + counted(this.sets.len(), "verse") + " and " + this.stars_now() + " of 3 stars" + if this.hints == 0 { ", without a hint." } else { "." }; }
    if this.trek.reached < 2 { return ""; }
    "I found " + this.book.len() + " little verses in Rhyme Time and won " + counted(this.trek_total(), "star") + "."
}

/* ---- The demo ---- */

fn watch_start() { this.trek_away(); }
fn next_press() {
    if this.phase == "won" { if this.end_seen != true { this.end_seen = true; return ["wait", 2.5]; } return #{ act: ["spot", "on"], aim: 0.6, rest: 1.0 }; }
    if this.phase != "play" { return (); }
    if this.end_seen != false { this.end_seen = false; return ["wait", 1.6]; }
    // The longest chain first, which leaves the fewest words to choose from
    let best = -1; for i in 0..this.sets.len() { if this.sets[i].done == 0 && (best < 0 || this.sets[i].at.len() > this.sets[best].at.len()) { best = i; } }
    if this.looked != best + this.done * 10 { this.looked = best + this.done * 10; return ["wait", if this.done == 0 { 0.4 } else { 2.6 }]; }
    let act = ["drag"]; for at in this.sets[best].at { act += at; }
    #{ act: act, aim: 1.0, rest: 0.4 }
}

/* ---- Drawing ---- */

fn see(up) { camera(0, 1.55 - up * 0.5, 9.6, 0, -2.0 - up * 1.35, 0, 45); }
fn land_now() { let n = this.trek.level; if this.on_map() { this.trek.page } else if n == 0 || n > trek_last() { (n + if n == 0 { today() } else { 0 }) % 4 } else { trek_page(n) } }
fn lawn(color, look) { solid_block(#{ y: -0.5, z: 1, w: 46, h: 1, d: 32, color: color, look: look }); }
fn draw_place(land) {
    switch land {
        0 => { sky("#46a6ee", "#fff4d8"); sunlight(-0.5, 0.75, 0.55, 1.0); }
        1 => { sky("#e8845a", "#ffe9b8"); sunlight(-0.6, 0.6, 0.55, 1.0); }
        2 => { sky("#2f9ac0", "#ffe0ec"); sunlight(-0.45, 0.75, 0.55, 1.0); }
        _ => { sky("#171448", "#6a3f96"); sunlight(-0.4, 0.8, 0.7, 0.8); }
    }
    if model("rhyme land" + land) {
        switch land {
            0 => {
                lawn("#6cc04e", "grass");
                for i in 0..5 { put_bush((i - 2) * 5.0, -0.6, -11.0 - luck(i) * 2.0, 7.5, 4.8 + luck(i + 3) * 1.4, ["#86d062", "#64b956"][i % 2]); }
                for i in 0..6 { let s = if i % 2 == 0 { -1.0 } else { 1.0 }; solid_tree(#{ x: s * (1.6 + (i / 2) * 2.0), y: 0, z: -6.0 - luck(i) * 2.0, w: 2.2, h: 2.8 + luck(i + 4), color: ["#ff9fc4", "#74bd4c", "#ffc0d8"][i % 3], seed: i + 3 }); }
                for i in 0..22 {
                    let x = (i - 10.5) * 0.6 + luck(i * 3) * 0.4; let z = -1.8 - luck(i + 20) * 2.6; let h = 0.3 + luck(i + 5) * 0.2;
                    solid_stalk(#{ x: x, y: 0, z: z, w: 0.05, h: h, color: "#3f9a3a" });
                    for k in 0..5 { let a = k * 1.2566; put_egg(x + sin(a) * 0.1, h + 0.03 + cos(a) * 0.1, z, 0.12, 0.12, "#ffffff"); } put_ball(x, h + 0.03, z + 0.05, 0.12, "#ffcf3a");
                }
            }
            1 => {
                lawn("#e0a468", "sand");
                for i in 0..6 { let s = if i % 2 == 0 { -1.0 } else { 1.0 }; let x = s * (2.9 + (i / 2) * 2.3); for k in 0..3 { put_rock(x + luck(i + k) * 0.3, 0.6 + k * 1.15, -7.0 - (i / 2) * 1.8, 2.7 - k * 0.45, 1.35, 2.2 - k * 0.3, ["#c9653f", "#e08850", "#b8573f"][k], i * 40 + k * 25); } }
                put_rock(0, 0.4, -15.0, 7.0, 3.0, 3.0, "#d98a62", 20);
                for i in 0..5 { let x = [-4.4, -2.5, 2.4, 3.7, 5.0][i]; let z = -2.6 - luck(i) * 1.5; let h = 0.8 + luck(i + 2) * 0.6; solid_can(#{ x: x, y: h / 2.0, z: z, w: 0.34, h: h, color: "#4f9f5a" }); put_ball(x, h, z, 0.34, "#4f9f5a"); put_egg(x + 0.27, h * 0.65, z, 0.2, 0.42, "#5db068"); put_ball(x, h + 0.18, z, 0.16, "#ff7fa8"); }
            }
            2 => {
                solid_block(#{ y: -0.62, z: -12, w: 60, h: 1, d: 21, color: "#3aa8c8", look: "water" }); solid_block(#{ y: -0.5, z: 6, w: 46, h: 1, d: 15.6, color: "#7cc86a", look: "grass" });
                for i in 0..5 { let x = (i - 2) * 4.6; let h = 4.2 + luck(i) * 2.0; put_bush(x, -1.0, -21.0, 8.0, h + 2.0, ["#6fae9a", "#8ac0a0"][i % 2]); }
                for i in 0..8 { let x = (i - 3.5) * 1.35 + luck(i) * 0.5; let z = -3.6 - luck(i + 9) * 4.0; solid_can(#{ x: x, y: -0.06, z: z, w: 0.95, h: 0.08, color: "#4fae5a" }); if i % 2 == 0 { for k in 0..5 { let a = k * 1.2566; put_egg(x + sin(a) * 0.16, 0.12, z + cos(a) * 0.16, 0.2, 0.26, "#ffb3d6"); } put_ball(x, 0.2, z, 0.16, "#ffe08a"); } }
                for i in 0..8 { let s = if i % 2 == 0 { -1.0 } else { 1.0 }; let x = s * (2.6 + (i / 2) * 0.55); let h = 1.1 + luck(i) * 0.7; solid_stalk(#{ x: x, y: 0, z: -1.7 - luck(i + 3) * 0.5, w: 0.06, h: h, color: "#4f8f3a" }); put_egg(x, h, -1.7 - luck(i + 3) * 0.5, 0.17, 0.46, "#8a5a3c"); }
            }
            _ => {
                lawn("#3a3a7a", "grass");
                for i in 0..34 { put_lamp((luck(i) - 0.5) * 24.0, 2.6 + luck(i + 50) * 5.0, -15.0, 0.07 + luck(i + 7) * 0.09, "#fff8dc"); }
                stand_box(0, 0, -3.6, 8.4, 0.35, 4.0, "#a8608a", "wood");
                // Curtains, and lamps along the edge
                for i in 0..5 { for s in [-1, 1] { solid_can(#{ x: s * (4.1 - i * 0.36), y: 2.2, z: -4.9 + (i % 2) * 0.15, w: 0.46, h: 3.8, color: ["#d8456a", "#b8345a"][i % 2] }); } }
                for i in 0..12 { solid_ball(#{ x: (i - 5.5) * 0.75, y: 4.0, z: -4.8, w: 0.9, h: 0.9, d: 0.4, color: ["#d8456a", "#b8345a"][i % 2] }); }
                for i in 0..9 { put_lamp((i - 4) * 0.95, 0.42, -1.65, 0.2, "#ffe08a"); }
                for s in [-1, 1] { solid_tree(#{ x: s * 6.2, y: 0, z: -6.0, w: 2.2, h: 4.0, color: "#3f6f9a", kind: "pine", seed: 5 + s }); }
            }
        }
        end_model();
    }
    solid_model("rhyme land" + land, #{});
}
fn sonnet(x, y, z, turn, mood) { solid_goo(#{ name: "host", x: x, y: y, z: z, w: 1.2, h: 1.15, turn: turn, color: "sonnet", wears: #{ flowers: "" }, mood: mood }); }

fn draw() {
    let map = this.on_map();
    see(if map { 0.0 } else { glide("up", if this.phase == "won" { 1.0 } else { 0.0 }) });
    draw_place(this.land_now());
    if map {
        rect(-1.6, -0.5, 4.2, 2.8, 0.0, "#1c17405c");
        if this.book_at >= 0 { this.draw_book(); return; }
        this.draw_trek();
        let s = this.spots(); if !this.talking() { draw_button(s[s.len() - 1], "Your verses: " + this.book.len(), "#7a5fd0", true); }
        this.draw_talk(); return;
    }
    let glad = this.phase != "play" || (this.verse != "" && this.verse_time < 3.0);
    let hop = if glad { abs(sin(this.time * 6.0)) * 0.16 } else { 0.0 };
    sonnet(if this.phase == "won" { -1.5 } else { -2.9 }, hop, if this.phase == "won" { 0.2 } else { -1.4 }, 22, if glad { "joy" } else if this.says_time > 0.0 && this.wrong > 0 && this.chain.len() < 2 { "surprised" } else { "happy" });
    if this.phase == "won" {
        solid_goo(#{ name: "hero", x: 1.5, y: abs(sin(this.time * 6.0 + 1.2)) * 0.16, z: 0.2, w: 1.3, h: 1.2, turn: -22, color: "hero", mood: "joy" });
        this.draw_trek_end(#{ title: "Every verse is back!", good: true, stars: this.stars_now(), goo: "hero", says: this.book.len() + " of " + content("order").len() + " verses in your book" });
        this.draw_talk(); return;
    }
    draw_map_button(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 });
    let name = if this.trek.level == 0 { "Today: " + this.plan.name } else if this.trek.level > trek_last() { this.trek_name() + ": " + this.plan.name } else { "" + this.trek.level + ". " + this.plan.name };
    badge(name, 0.17, 0.047, 0.6);
    if this.phase == "play" { draw_button(this.spots()[1], "Hint", "#7a5fd0", this.tip == () || this.tip[1] == 1); }
    this.draw_verse();
    this.draw_board();
    this.draw_said();
    this.draw_talk();
}

// A verse as four short lines
fn short_lines(key) {
    let all = [];
    for line in content("rhymes")[key].lines {
        let words = line.split(" "); let a = ""; let b = "";
        for w in words { if b == "" && a.len() + w.len() / 2 < line.len() * 0.52 { a += (if a == "" { "" } else { " " }) + w; } else { b += (if b == "" { "" } else { " " }) + w; } }
        all.push(a); all.push(b);
    }
    all
}
fn draw_verse() {
    rect(0.29, 0.168, 0.685, 0.325, 0.045, "#fffaf2");
    rect(0.273, 0.255, 0.036, 0.036, 0.006, "#fffaf2", 45);
    if this.verse != "" {
        let lines = short_lines(this.verse); let i = 0;
        for l in lines { let t = limit(this.verse_time * 2.2 - i * 0.8, 0.0, 1.0); if t > 0.0 { text_left(l, 0.315 + (i % 2) * 0.03, 0.208 + i * 0.054, min(0.043, 1.1 / l.len()), fade("ink", t)); } i += 1; }
    } else { for i in 0..4 { plain_rect(0.32 + (i % 2) * 0.03, 0.202 + i * 0.054, [0.5, 0.42, 0.54, 0.38][i], 0.014, 0.007, "#e4dbea"); } }
    // Each chain's words: asleep until they're linked
    let n = 0; for s in this.sets { n += s.at.len(); }
    let gap = 0.018; let size = min((0.655 - gap * (this.sets.len() - 1)) / n, 0.046); let x = 0.6325 - (size * n + gap * (this.sets.len() - 1)) / 2.0;
    for i in 0..this.sets.len() {
        let s = this.sets[i]; let on = s.done > 0;
        plain_rect(x - 0.004, 0.476, s.at.len() * size + 0.008, 0.006, 0.003, if on { "#2f9a62" } else { "#c9bfd8" });
        for k in 0..s.at.len() { goo(#{ name: "slot" + i + " " + k, x: x + 0.001, y: 0.446 - size / 2.0, size: size - 0.002, color: if on { set_color(i) } else { "#b3abd0" }, mood: if on { "joy" } else { "asleep" } }); x += size; }
        x += gap;
    }
}
fn draw_said() {
    if this.phase != "play" || this.says_time <= 0.0 { return; }
    let size = min(0.047, 1.6 / this.says.len()); let w = this.says.len() * size * 0.56 + 0.09; let y = 1.475;
    rect(0.5 - w / 2.0, y, w, 0.085, 0.042, "ink"); text(this.says, 0.5, y + 0.045, size, "#ffe3a8");
}
fn middle(at) { let b = cell(at[0], at[1]); [b.x + b.w / 2.0, b.y + b.h / 2.0] }
fn draw_links(list, wide, color) { for i in 1..list.len() { let a = middle(list[i - 1]); let b = middle(list[i]); line(a[0], a[1], b[0], b[1], wide, color); } }

fn draw_board() {
    // The links lie under the words
    for i in 0..this.sets.len() { let s = this.sets[i]; if s.done > 0 { draw_links(s.at, 0.062, "ink"); draw_links(s.at, 0.046, set_color(i)); } }
    if this.tip != () { let s = this.sets[this.tip[0]]; draw_links(if this.tip[1] == 1 { s.at.extract(0, 2) } else { s.at }, 0.03, "tip"); }
    if this.chain.len() > 1 { draw_links(this.chain, 0.07, "light"); draw_links(this.chain, 0.05, "hero"); }
    for r in 0..6 { for c in 0..4 { if this.rows[r][c] != "" { this.draw_word(r, c); } } }
}
fn draw_word(r, c) {
    let at = [r, c]; let word = this.rows[r][c]; let b = cell(r, c); let i = this.set_of(at); let k = this.chain.index_of(at);
    let done = i >= 0 && this.sets[i].done > 0; let up = if done { 0.0 } else if k >= 0 { 0.005 } else { 0.0 };
    let x = b.x + 0.014; let y = b.y + 0.014 - up; let w = b.w - 0.028; let h = b.h - 0.028;
    let tip = if this.tip != () && this.tip[0] == i { this.sets[i].at.index_of(at) } else { -1 }; if this.tip != () && this.tip[1] == 1 && tip > 1 { tip = -1; }
    if k >= 0 { rect(x - 0.008, y - 0.008, w + 0.016, h + 0.016, 0.048, "hero"); } else if tip >= 0 { rect(x - 0.008, y - 0.008, w + 0.016, h + 0.016, 0.048, "tip"); }
    let color = if done { set_color(i) } else if k >= 0 { "linked" } else { "word" };
    rect(x, y, w, h, 0.042, color);
    let s = 0.082; let last = k >= 0 && k == this.chain.len() - 1;
    goo(#{ name: "w" + r + " " + c, x: x + w / 2.0 - s / 2.0, y: y - 0.022 - if done && this.verse_time < 2.5 && this.verse == this.sets[i].key { abs(wave(6.0, c + r * 0.7)) * 0.02 } else { 0.0 }, size: s, color: if done { mix(set_color(i), "#4a2f7a", 0.22) } else if k >= 0 { "hero" } else { "#a294dd" }, mood: if done || last { "joy" } else if k >= 0 || tip >= 0 { "happy" } else { "asleep" } });
    text(word, x + w / 2.0, y + h * 0.71, min(0.056, 0.285 / word.len()), "ink");
    if tip >= 0 && this.tip[1] > 1 { plain_oval(x - 0.004, y - 0.006, 0.046, 0.046, "ink"); text("" + (tip + 1), x + 0.019, y + 0.018, 0.034, "tip"); }
}

fn draw_book() {
    let n = this.book.len();
    badge("Your verses", 0.17, 0.05, 0.66);
    rect(0.05, 0.18, 0.9, 1.19, 0.05, "#7a4fa0"); rect(0.07, 0.2, 0.86, 1.15, 0.04, "#fffaf2");
    if n == 0 { text("Link a whole chain,", 0.5, 0.72, 0.056, "ink"); text("and its verse goes in here.", 0.5, 0.8, 0.056, "ink"); goo_wearing(#{ name: "reader", x: 0.41, y: 0.45, size: 0.18, color: "sonnet", mood: "worried" }, ["flowers"]); }
    for i in 0..2 {
        let k = this.book_at * 2 + i; if k >= n { break; }
        // (The newest is on the first page)
        let key = this.book[n - 1 - k]; let y = 0.25 + i * 0.55; let rhyme = content("rhymes")[key];
        let j = 0; for l in short_lines(key) { text_left(l, 0.115 + (j % 2) * 0.035, y + 0.04 + j * 0.074, min(0.053, 1.33 / l.len()), "ink"); j += 1; }
        let words = ""; for w in rhyme.words { words += (if words == "" { "" } else { "  " }) + w; }
        rect(0.1, y + 0.33, 0.8, 0.085, 0.04, set_color(k)); text(words, 0.5, y + 0.374, min(0.04, 1.32 / words.len()), "ink");
        if i == 0 { plain_rect(0.14, y + 0.485, 0.72, 0.005, 0.002, "#d9cde6"); }
    }
    for s in this.spots() { draw_button(s, switch s.id { "shut" => "Close", "back" => "<", _ => ">" }, if s.id == "shut" { "#d8578a" } else { "#7a5fd0" }, true); }
    if n > 0 { text("" + (this.book_at + 1) + " / " + this.book_pages(), 0.5, 1.325, 0.034, "#6a5f8a"); }
}
