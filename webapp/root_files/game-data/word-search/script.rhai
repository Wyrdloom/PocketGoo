// Word Search: slide over the words of a theme. The letters that are left spell a note from the goo whose puzzle it is.
// A level in `content` is [theme, how words may run (1 across and down, 2 slanted too, 3 backward too), shape, and whether some
// words are shy]. A theme is [who, color, wears, words, notes], and a shape is rows of 8, with # where there's a letter.
// `rows` is the board, "" where it has none. `words` are #{ w, at: [row, col], way: [down, right], got: the turn it was found in or
// 0, shy }. `from` and `to` are the ends of what's being slid over. `luck` makes a board the same again (this.dice).

fn theme() { #{ button: "#d8578a", panel: "#fffaf2", path: "#ffe6bd", closed: "#7f7aa8", good: "#1f8a5b", shade: "#241d49e0", off: "#7f78a4" } }
fn journey() {
    let names = []; for l in content("levels") { names.push(l[0]); }
    #{ pages: ["Crumb Street", "Clover Field", "Far Harbor", "Starlight Hill"], each: 8, names: names, called: "Note", wild: "Mailbag", more: "More mailbags" }
}
fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, tries: 0, luck: 1, time: 0.0,
        phase: "play", wait: 0.0, plan: #{}, rows: [], words: [], note: "", left: [], from: (), to: (), found: 0, hints: 0, misses: 0,
        tip: (), says: "", says_time: 0.0, made_in: 0
    };
    game.trek_play(1);
    game.tell("start");
    game
}

/* ---- Making a board ---- */

fn make(plan) { [plan.theme, plan.ways.to_int(), plan.shape, plan.shy] }
fn begin(n) {
    let l = if n == 0 { make_level(9, today()) } else if n > trek_last() { make_level(n - trek_last()) } else { content("levels")[n - 1] };
    this.tries += 1;
    this.luck = if n == 0 { (today() * 7919 + 71) % 2000000011 } else { (n * 104729 + this.tries * 15485863 + 31) % 2000000011 };
    this.plan = #{ theme: l[0], ways: l[1], shape: l[2], shy: l[3] };
    this.from = (); this.to = (); this.found = 0; this.hints = 0; this.misses = 0; this.tip = (); this.says = ""; this.says_time = 0.0;
    this.phase = "play"; this.wait = 0.0;
    this.made_in = 0;
    for tries in 0..24 { this.made_in += 1; if this.lay_out(tries) { break; } }
    if n > 8 && n <= 32 && n % 8 == 1 { this.tell("land" + (n - 1) / 8); }
}
fn ways_of(ways) {
    let all = [[0, 1], [1, 0]];
    if ways > 1 { all += [[1, 1], [-1, 1]]; }
    if ways > 2 { all += [[0, -1], [-1, 0], [1, -1], [-1, -1]]; }
    all
}
fn letters_of(text) { let all = []; for c in text { if c != ' ' { all.push("" + c); } } all }
fn mixed(list) { for i in 0..list.len() { let j = i + this.dice(list.len() - i); let was = list[i]; list[i] = list[j]; list[j] = was; } list }

// Lays the theme's words over each other until what's left is as long as one of its notes, then writes the note there. False
// when it doesn't come out, or when a word is there twice or something rude is
fn lay_out(tries) {
    let t = content("themes")[this.plan.theme];
    let board = [];
    for row in content("shapes")[this.plan.shape] { for c in row { board.push(if c == '#' { "" } else { "." }); } }
    let open = []; for i in 0..72 { if board[i] == "" { open.push(i); } }
    let empty = open.len();
    let least = min(empty / if tries > 7 { 8 } else { 7 }, 9);
    let notes = this.mixed(t.notes);
    // (What a goo would say itself is best, and then there are notes for anybody)
    if tries > if this.trek.level > 0 && this.trek.level <= trek_last() { 8 } else { 4 } { notes += this.mixed(content("notes")); }
    let long = #{}; for note in notes { let n = "" + letters_of(note).len(); if long[n] == () { long[n] = note; } }
    let ways = ways_of(this.plan.ways);
    let words = []; let note = (); let where_is = #{};
    for word in this.mixed(t.words) {
        if words.len() == 12 { break; }
        let ls = letters_of(word); let n = ls.len();
        let best = (); let over = -1; let seen = 0;
        // Places where it crosses a word that's there already, by the letters they share, and then some by chance
        let spin = this.dice(97); let looks = [];
        if words.len() > 1 { for k in 0..n { let j = (k + spin) % n; for at in (where_is[ls[j]] ?? []) { looks.push([at, j]); } } }
        for look in 0..looks.len() + 30 {
            let crosses = look < looks.len();
            if !crosses && best != () { break; }
            for w in 0..if crosses { ways.len() } else { 1 } {
                let way = ways[(w + spin + look) % ways.len()]; let step = way[0] * 8 + way[1];
                let at = if crosses { looks[look][0] } else { open[this.dice(open.len())] }; let j = if crosses { looks[look][1] } else { 0 };
                let r = at / 8 - way[0] * j; let c = at % 8 - way[1] * j; let end_r = r + way[0] * (n - 1); let end_c = c + way[1] * (n - 1);
                if min(r, end_r) < 0 || max(r, end_r) > 8 || min(c, end_c) < 0 || max(c, end_c) > 7 { continue; }
                let same = 0; let i = r * 8 + c; let fits = true;
                for ch in ls { let b = board[i]; if b == ch { same += 1; } else if b != "" { fits = false; break; } i += step; }
                if !fits || same >= n - 1 { continue; }
                // (One that leaves as many letters as a note has ends it)
                if words.len() + 1 >= least && long["" + (empty - n + same)] != () { best = [r, c, way, step]; seen = 99; break; }
                if same > over { best = [r, c, way, step]; over = same; }
                seen += 1;
            }
            if seen > 7 { break; }
        }
        if best == () { continue; }
        let i = best[0] * 8 + best[1];
        for ch in ls { if board[i] == "" { empty -= 1; board[i] = ch; if where_is[ch] == () { where_is[ch] = []; } where_is[ch].push(i); } i += best[3]; }
        words.push(#{ w: word, at: [best[0], best[1]], way: best[2], got: 0, shy: false });
        if words.len() >= least { note = long["" + empty]; if note != () { break; } }
    }
    if note == () { return false; }
    let left = []; let ls = letters_of(note); let k = 0;
    for i in 0..72 { if board[i] == "" { board[i] = ls[k]; k += 1; left.push([i / 8, i % 8]); } }
    this.rows = []; for r in 0..9 { let row = board.extract(r * 8, 8); for c in 0..8 { if row[c] == "." { row[c] = ""; } } this.rows.push(row); }
    let lines = this.every_line();
    for word in words { if lines.split(word.w).len() != 2 { return false; } }
    if has_hushed(lines) { return false; }
    // (Shy words show only how they begin)
    if this.plan.shy { for i in 0..words.len() { words[i].shy = i % 2 == 1; } }
    this.words = words; this.note = note; this.left = left;
    true
}
// All that can be read on the board, in every direction, with a dot between lines
fn every_line() {
    let lines = "."; let back = ".";
    for way in [[0, 1], [1, 0], [1, 1], [-1, 1]] {
        for r in 0..9 { for c in 0..8 {
            let r0 = r - way[0]; let c0 = c - way[1];
            if r0 >= 0 && r0 < 9 && c0 >= 0 { continue; }
            let y = r; let x = c;
            while y >= 0 && y < 9 && x < 8 { let l = this.rows[y][x]; if l == "" { l = "."; } lines += l; back = l + back; y += way[0]; x += way[1]; }
            lines += "."; back = "." + back;
        } }
    }
    lines + back
}
/* ---- Finding words ---- */

fn say(words) { this.says = words; this.says_time = 2.6; }
fn is_open(row, col) { row >= 0 && row < 9 && col >= 0 && col < 8 && this.rows[row][col] != "" }
// The end of the straight line from a letter that comes nearest to another place
fn line_to(from, row, col) {
    let down = row - from[0]; let right = col - from[1]; let a = abs(down); let b = abs(right);
    let way = if a > b * 2 { [sign_of(down), 0] } else if b > a * 2 { [0, sign_of(right)] } else { [sign_of(down), sign_of(right)] };
    let to = from;
    for i in 0..max(a, b) { let next = [to[0] + way[0], to[1] + way[1]]; if !this.is_open(next[0], next[1]) { break; } to = next; }
    to
}
fn sign_of(n) { if n > 0 { 1 } else if n < 0 { -1 } else { 0 } }
fn long_of(from, to) { max(abs(to[0] - from[0]), abs(to[1] - from[1])) + 1 }
fn places_of(from, to) { let n = long_of(from, to); let all = []; for i in 0..n { all.push([from[0] + sign_of(to[0] - from[0]) * i, from[1] + sign_of(to[1] - from[1]) * i]); } all }
fn end_of(word) { let n = word.w.len() - 1; [word.at[0] + word.way[0] * n, word.at[1] + word.way[1] * n] }
fn slid() { if this.from == () { return ""; } let out = ""; for at in places_of(this.from, this.to) { out += this.rows[at[0]][at[1]]; } out }
fn let_go() { this.from = (); this.to = (); }

fn check() {
    let word = this.slid(); let from = this.from; let to = this.to;
    this.let_go();
    if word.len() < 3 { return; }
    for i in 0..this.words.len() {
        let w = this.words[i]; let end = end_of(w);
        if !((w.at == from && end == to) || (w.at == to && end == from)) { continue; }
        if w.got > 0 { this.say("You have " + w.w + " already"); return; }
        this.found += 1;
        this.words[i].got = this.found;
        if this.tip != () && this.tip[0] == i { this.tip = (); }
        for at in places_of(from, to) { let b = cell(at[0], at[1]); burst(b.x + b.w / 2.0, b.y + b.h / 2.0, word_color(this.found), 3); }
        // (Kept at once, so leaving before the note is read doesn't lose it)
        if this.found == this.words.len() { this.trek_won(this.stars_now()); this.phase = "read"; this.wait = -0.7; this.says_time = 0.0; sound("last"); } else { sound("found"); }
        return;
    }
    this.misses += 1;
    this.say(word + " isn't on the list"); sound("no"); shake(0.2);
}
fn slips() { this.hints + max(this.misses - 1, 0) / 3 }
fn stars_now() { let n = this.slips(); if n == 0 { 3 } else if n < 4 { 2 } else { 1 } }
fn word_color(n) { ["w1", "w2", "w3", "w4", "w5", "w6"][n % 6] }

// First where a word begins, and then all of it
fn give_hint() {
    if this.tip != () && this.tip[1] == 1 { this.tip[1] = 2; } else if this.tip == () {
        // (The longest one left)
        let best = -1; for i in 0..this.words.len() { if this.words[i].got == 0 && (best < 0 || this.words[i].w.len() > this.words[best].w.len()) { best = i; } }
        if best < 0 { return false; }
        this.tip = [best, 1];
    } else { return false; }
    this.hints += 1; this.let_go(); sound("hint");
    let w = this.words[this.tip[0]].w;
    this.say(if this.tip[1] == 1 { w + " begins here" } else { "There it is: " + w });
    true
}

/* ---- Time ---- */

fn note_time() { this.left.len() * 0.09 + 0.6 }
fn on_frame(seconds) {
    this.time += seconds;
    if this.talk_frame(seconds) { return true; }
    if this.on_map() { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    if this.phase == "read" {
        let was = this.wait; this.wait += seconds;
        for i in 0..this.left.len() { let t = i * 0.09; if was < t && this.wait >= t && i % 2 == 0 { sound("letter"); } }
        if this.wait > this.note_time() + 1.6 { this.show_end(); }
    }
    true
}
fn show_end() {
    this.phase = "won"; this.wait = 0.0;
    sound("won"); fireworks(["star", "w1", "w2", "w3"], 0.3);
    if this.trek.level == trek_last() { this.tell("end"); }
}

/* ---- Pressing ---- */

fn has_grid() { !this.on_map() && !this.talking() && this.phase == "play" }
// On a phone held sideways: the letters, and beside them the buttons and the list
fn sideways() { if this.has_grid() { [[0.03, 0.534, 0.94, 1.034], [0.03, 0.03, 0.94, 0.12], [0.02, 0.16, 0.96, 0.372]] } else { () } }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.phase == "won" { return this.trek_end_spots(); }
    if this.phase == "read" { return [#{ id: "read", x: 0.0, y: 0.0, w: 1.0, h: view_height(), label: "Go on" }]; }
    [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }, #{ id: "hint", x: 0.79, y: 0.03, w: 0.18, h: 0.12, label: "Hint" }]
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if !this.on_map() {
        if id == "read" { this.show_end(); return "keep"; }
        if id == "hint" { return if this.give_hint() { "keep" } else { false }; }
        if id == "map" { this.let_go(); }
    }
    this.trek_spot(id)
}
fn on_drag(row, col, first) {
    if this.phase != "play" { return false; }
    if first { this.let_go(); if this.is_open(row, col) { this.from = [row, col]; this.to = [row, col]; sound("step"); } return true; }
    if this.from == () { if !this.is_open(row, col) { return false; } this.from = [row, col]; }
    let was = this.to; this.to = this.line_to(this.from, row, col);
    if this.to != was { sound("step"); }
    true
}
fn on_drag_end() { if this.phase != "play" || this.from == () { return false; } this.check(); "keep" }
// The first letter of a word, and then its last
fn on_tap(row, col) {
    if this.phase != "play" || !this.is_open(row, col) { return false; }
    if this.from == [row, col] { this.let_go(); return "keep"; }
    if this.from != () && this.line_to(this.from, row, col) == [row, col] {
        this.to = [row, col];
        if long_of(this.from, this.to) > 2 { this.check(); return "keep"; }
    }
    this.from = [row, col]; this.to = [row, col]; sound("step");
    "keep"
}
fn on_focus(row, col) { if this.from == () { return false; } this.to = this.line_to(this.from, row, col); "keep" }
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if key == "Escape" || key == "Backspace" {
        if this.on_map() { this.trek.screen = "play"; return "keep"; }
        if this.phase == "read" { this.show_end(); return "keep"; }
        if this.from != () { this.let_go(); return "keep"; }
        if key == "Backspace" { return false; }
        this.open_trek(); return "keep";
    }
    if this.on_map() || this.phase == "won" { return this.key_of_trek(key); }
    if this.phase == "read" { if key == " " || key == "Enter" { this.show_end(); return "keep"; } return false; }
    if key == "1" || key == "h" { return if this.give_hint() { "keep" } else { true }; }
    false
}
// (On the map and the end card the arrows and Enter choose a button, and the letters are quicker)
fn key_of_trek(key) {
    let id = if this.on_map() { if key == "t" { "today" } else { "" } } else if key == "r" { "again" } else if key == "m" { "map" } else { "" };
    if id == "" { false } else { this.on_spot(id) }
}
fn describe(row, col) {
    if !this.is_open(row, col) { return "No letter"; }
    let out = this.rows[row][col];
    for w in this.words { if w.got > 0 && places_of(w.at, end_of(w)).contains([row, col]) { out += ", in " + w.w; } }
    if this.tip != () { let w = this.words[this.tip[0]]; if w.at == [row, col] { out += ", where " + w.w + " begins"; } }
    if this.from == [row, col] { out += ", chosen as the first letter"; } else if this.from != () && this.to == [row, col] { out += ", you have " + this.slid(); }
    out
}
fn status() { "" }
fn finished() { false }
fn share() {
    if this.trek.level == 0 && this.phase == "won" { return "Today's Word Search: " + this.stars_now() + " of 3 stars, and I read the hidden note" + if this.hints == 0 { " without a hint." } else { "." }; }
    if this.trek.reached < 2 { return ""; }
    "I found " + min(this.trek.reached - 1, trek_last()) + " hidden notes and won " + counted(this.trek_total(), "star") + "."
}

/* ---- The demo ---- */

fn watch_start() { this.trek_away(); }
fn next_press() {
    if this.phase == "won" { if this.end_seen != true { this.end_seen = true; return ["wait", 2.5]; } return #{ act: ["spot", "on"], aim: 0.6, rest: 1.0 }; }
    if this.phase != "play" { return (); }
    if this.end_seen != false { this.end_seen = false; return ["wait", 1.6]; }
    for i in 0..this.words.len() {
        let w = this.words[i]; if w.got > 0 { continue; }
        if this.looked != i { this.looked = i; this.say("Looking for " + w.w); return ["wait", 1.1]; }
        return #{ act: ["drag"] + w.at + end_of(w), aim: 0.8, rest: 0.4 };
    }
}

/* ---- Drawing ---- */

fn see(up) { camera(0, 1.55 - up * 0.5, 9.6, 0, -2.0 - up * 1.35, 0, 45); }
fn land_now() { let n = this.trek.level; if this.on_map() { this.trek.page } else if n == 0 || n > trek_last() { content("themes")[this.plan.theme].land } else { trek_page(n) } }
fn lawn(color) { solid_block(#{ y: -0.5, z: 1, w: 46, h: 1, d: 32, color: color, look: "grass" }); }
fn draw_place(land) {
    switch land {
        0 => { sky("#f39a7a", "#fff0cf"); sunlight(-0.5, 0.75, 0.55, 1.0); }
        1 => { sky("#3f9ee8", "#e9f7ff"); sunlight(-0.45, 0.8, 0.5, 1.0); }
        2 => { sky("#2f86c9", "#ffe3bd"); sunlight(-0.5, 0.65, 0.6, 1.0); }
        _ => { sky("#141a4e", "#7a5ab8"); sunlight(-0.4, 0.8, 0.6, 0.7); }
    }
    if model("search land" + land) {
        switch land {
            0 => {
                // A row of little shops
                solid_block(#{ y: -0.5, z: 1, w: 46, h: 1, d: 32, color: "#e9d3bd", look: "stone" });
                for i in 0..7 {
                    let x = (i - 3) * 2.5; let h = 2.5 + luck(i + 2) * 1.3; let c = ["#ff9f8a", "#ffd27a", "#9fd9c0", "#c3a6f0", "#8fc6f5", "#ffb3cf", "#b9dd84"][i];
                    stand_box(x, 0, -5.4, 2.3, h, 2.0, c);
                    solid_can(#{ x: x, y: h + 0.45, z: -5.4, w: 3.3, h: 0.95, top: 0.1, sides: 6, color: mix(c, "#6a3a5a", 0.45) });
                    put_box(x - 0.5, 0.75, -4.38, 0.6, 1.4, 0.1, "#7a4a5e", 0.04); put_box(x + 0.5, 1.0, -4.38, 0.75, 0.75, 0.08, "#fff3b8", 0.04);
                    for k in 0..5 { put_box(x - 0.92 + k * 0.46, 1.72, -4.1, 0.46, 0.1, 0.75, if k % 2 == 0 { "#ffffff" } else { mix(c, "#d8456a", 0.6) }, 0.03); }
                    put_box(x, h - 0.45, -4.38, 0.55, 0.55, 0.08, "#cfeaff", 0.04);
                }
                for i in 0..4 { let x = [-4.6, -2.7, 2.7, 4.6][i]; stand_can(x, 0, -2.9, 0.55, 0.45, 1.25, "#c96f4a"); put_bush(x, 0.72, -2.9, 0.75, 0.75, "#5fae4a"); }
            }
            1 => {
                lawn("#62b84a");
                for i in 0..5 { let x = (i - 2) * 5.0; put_bush(x, -0.6, -11.0 - luck(i) * 2.0, 7.5, 4.6 + luck(i + 3) * 1.4, ["#7cc85a", "#5fb452"][i % 2]); }
                for i in 0..8 { solid_tree(#{ x: (i - 3.5) * 2.4 + luck(i) * 0.8, y: 0, z: -6.4 - luck(i + 9) * 2.4, w: 2.2, h: 2.8 + luck(i + 4), color: ["#58ab42", "#74bd4c", "#4b9f58"][i % 3], seed: i + 1 }); }
                for i in 0..16 { let x = (i - 7.5) * 0.85 + luck(i * 3) * 0.4; let z = -2.4 - luck(i + 20) * 1.6; solid_stalk(#{ x: x, y: 0, z: z, w: 0.05, h: 0.42, color: "#3f9a3a" }); solid_ball(#{ x: x, y: 0.46, z: z, w: 0.26, h: 0.16, d: 0.26, color: ["#ff8fb0", "#ffd34d", "#ffffff", "#b68cf0"][i % 4] }); }
                for i in 0..2 { let x = [-4.5, 4.4][i]; stand_box(x, 0, -4.2, 0.95, 0.9, 0.9, ["#ffe08a", "#ffc3d6"][i], "wood"); solid_can(#{ x: x, y: 1.05, z: -4.2, w: 1.5, h: 0.5, top: 0.2, sides: 6, color: "#b8674a" }); }
            }
            2 => {
                solid_block(#{ y: -0.62, z: -14, w: 60, h: 1, d: 26, color: "#2f9fd0", look: "water" });
                solid_block(#{ y: -0.5, z: 5.5, w: 46, h: 1, d: 15.5, color: "#f0d59a", look: "sand" });
                for i in 0..3 { let x = [-6.5, 0.8, 7.0][i]; put_rock(x, 0.2, -17.0 - i, 5.5, 3.2 + i % 2, 3.0, "#7d8fae", i * 30); }
                for i in 0..3 {
                    let x = [-3.6, 0.7, 4.2][i]; let z = -5.6 - i % 2 * 1.4; let c = ["#e2574c", "#3a9a8a", "#f0a03c"][i];
                    solid_ball(#{ x: x, y: 0.12, z: z, w: 2.1, h: 0.85, d: 0.9, color: c }); solid_can(#{ x: x, y: 1.3, z: z, w: 0.09, h: 2.2, color: "#8a5a3c" });
                    solid_can(#{ x: x + 0.42, y: 1.45, z: z, w: 0.85, h: 1.6, top: 0.02, color: "#fffaf0" }); solid_can(#{ x: x - 0.3, y: 1.3, z: z, w: 0.6, h: 1.2, top: 0.02, color: mix(c, "#ffffff", 0.55) });
                }
                for i in 0..3 { let y = i * 0.8; solid_can(#{ x: -5.6, y: 0.4 + y, z: -7.5, w: 1.2 - i * 0.12, h: 0.8, color: if i % 2 == 0 { "#ffffff" } else { "#e2574c" } }); }
                put_lamp(-5.6, 2.75, -7.5, 0.6, "#ffe08a"); solid_can(#{ x: -5.6, y: 3.15, z: -7.5, w: 0.95, h: 0.4, top: 0.1, color: "#c23a4a" });
                grow_palm(5.0, 0, -2.8, 1.2, 2.9, -0.5); grow_palm(-4.9, 0, -2.6, 1.0, 2.3, 0.4);
                for i in 0..7 { put_egg((i - 3) * 1.25 + luck(i) * 0.6, 0.05, -1.8 - luck(i + 4), 0.3, 0.18, ["#ffb3a0", "#fff0dc", "#c9a6f0"][i % 3]); }
            }
            _ => {
                lawn("#3c5fa0");
                for i in 0..5 { let x = (i - 2) * 5.2; put_bush(x, -0.8, -11.0 - luck(i) * 2.0, 8.0, 5.0 + luck(i + 3) * 1.6, ["#3a4f9a", "#4a4a9f"][i % 2]); }
                put_lamp(3.3, 4.5, -13.0, 1.7, "#fff3c4");
                for i in 0..34 { let x = (luck(i) - 0.5) * 24.0; let y = 2.3 + luck(i + 50) * 5.0; put_lamp(x, y, -15.0, 0.07 + luck(i + 7) * 0.09, "#fff8dc"); }
                for i in 0..7 { solid_tree(#{ x: (i - 3) * 2.6 + luck(i + 5) * 0.8, y: 0, z: -6.2 - luck(i) * 2.2, w: 1.8, h: 2.8 + luck(i + 2), color: "#3f7f9a", kind: "pine", seed: i + 30 }); }
                for i in 0..7 { grow_glowcap((i - 3) * 1.5 + luck(i) * 0.4, 0, -2.9 - (i % 2) * 0.9, 0.55 + luck(i + 6) * 0.3, 0.6 + luck(i + 3) * 0.5, 0.05, "#d8d0ff", ["#ff9fd0", "#8fe8ff", "#ffe08a"][i % 3], "glow"); }
            }
        }
        end_model();
    }
    solid_model("search land" + land, #{});
}

fn draw() {
    let map = this.on_map();
    see(if map { 0.0 } else { glide("up", if this.phase == "won" { 1.0 } else { 0.0 }) });
    draw_place(this.land_now());
    if map { rect(-1.6, -0.5, 4.2, 2.8, 0.0, "#1c17405c"); this.draw_trek(); this.draw_talk(); return; }
    let t = content("themes")[this.plan.theme];
    let glad = this.phase != "play"; let wears = #{}; wears[t.wears] = "";
    let hop = if glad { abs(sin(this.time * 6.0)) * 0.16 } else { 0.0 };
    solid_goo(#{ name: "host" + this.plan.theme, x: if this.phase == "won" { -1.5 } else { -1.8 }, y: hop, z: 0.2, w: 1.2, h: 1.15, turn: 22, color: t.color, wears: wears, mood: if glad { "joy" } else if this.says_time > 0.0 && this.tip == () { "surprised" } else { "happy" } });
    if this.phase == "won" {
        solid_goo(#{ name: "hero", x: 1.5, y: abs(sin(this.time * 6.0 + 1.2)) * 0.16, z: 0.2, w: 1.3, h: 1.2, turn: -22, color: "hero", mood: "joy" });
        this.draw_trek_end(#{ title: t.who + "'s note", good: true, stars: this.stars_now(), goo: t.color, wears: [t.wears], says: "\"" + this.note + "\"" });
        this.draw_talk(); return;
    }
    draw_map_button(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 });
    let name = if this.trek.level == 0 { "Today: " + this.plan.theme } else if this.trek.level > trek_last() { this.trek_name() + ": " + this.plan.theme } else { "" + this.trek.level + ". " + this.plan.theme };
    badge(name, 0.17, 0.047, 0.6);
    if this.phase == "play" { draw_button(this.spots()[1], "Hint", "#7a5fd0", this.tip == () || this.tip[1] == 1); }
    this.draw_board();
    if this.phase == "read" { this.draw_note(); } else { this.draw_list(); }
    this.draw_talk();
}

// The words to find: asleep until they're found
fn draw_list() {
    rect(0.315, 0.166, 0.655, 0.282, 0.045, paint("shade"));
    let n = this.words.len(); let lines = (n + 1) / 2; let high = min(0.264 / lines, 0.06);
    let top = 0.307 - high * lines / 2.0;
    for i in 0..n {
        let w = this.words[i]; let x = 0.335 + (i % 2) * 0.318; let y = top + (i / 2) * high; let s = min(high * 0.98, 0.055);
        let on = w.got > 0; let mid = y + high / 2.0;
        goo(#{ name: "list" + i, x: x, y: mid - s / 2.0, size: s, color: if on { word_color(w.got) } else { "#a79fcb" }, mood: if on { "joy" } else { "asleep" }, clear: 0.3 });
        let size = 0.04; let left = x + s + 0.01;
        if w.shy && !on {
            text_left(w.w.sub_string(0, 1), left, mid + 0.002, size, "light");
            for k in 1..w.w.len() { plain_oval(left + 0.014 + k * 0.021, mid - 0.005, 0.011, 0.011, "#cfc8ee"); }
        } else {
            text_left(w.w, left, mid + 0.002, size, if on { "#a9e6c4" } else { "light" });
            if on { plain_rect(left - 0.004, mid - 0.002, w.w.len() * size * 0.66 + 0.008, 0.005, "#a9e6c4"); }
        }
    }
    let word = this.slid();
    // What's being slid over, or what was said last, over the edge of the board
    if word.len() > 1 { let w = max(word.len() * 0.043 + 0.08, 0.2); rect(0.5 - w / 2.0, 0.452, w, 0.078, 0.039, "tip"); text(word, 0.5, 0.493, 0.056, "ink"); }
    else if this.says_time > 0.0 { let size = min(0.046, 1.5 / this.says.len()); let w = this.says.len() * size * 0.56 + 0.09; rect(0.5 - w / 2.0, 0.452, w, 0.078, 0.039, "ink"); text(this.says, 0.5, 0.493, size, "#ffe3a8"); }
}

// The note's words in lines, and where each of its letters goes
fn note_places() {
    let lines = [""]; for w in this.note.split(" ") { let k = lines.len() - 1; if lines[k] != "" && lines[k].len() + 1 + w.len() > 13 { lines.push(w); } else { lines[k] += (if lines[k] == "" { "" } else { " " }) + w; } }
    let step = 0.046; let high = min(0.085, 0.25 / lines.len()); let all = []; let y = 0.319 - high * (lines.len() - 1) / 2.0;
    for line in lines { let x = 0.6425 - (line.len() - 1) * step / 2.0; for c in line { if c != ' ' { all.push([x, y]); } x += step; } y += high; }
    all
}
fn draw_note() {
    rect(0.315, 0.168, 0.655, 0.302, 0.05, "paper");
    rect(0.298, 0.3, 0.036, 0.036, 0.006, "paper", 45);
    let to = this.note_places(); let size = cell(0, 0).w;
    for i in 0..this.left.len() {
        let at = this.left[i]; let b = cell(at[0], at[1]);
        let t = limit((this.wait - i * 0.09) / 0.6, 0.0, 1.0); let s = t * t * (3.0 - 2.0 * t);
        if t <= 0.0 { continue; }
        let x = b.x + size / 2.0 + (to[i][0] - b.x - size / 2.0) * s; let y = b.y + size / 2.0 + (to[i][1] - b.y - size / 2.0) * s - sin(t * 3.14159) * 0.05;
        if t < 1.0 { oval(x - 0.04, y - 0.042, 0.08, 0.08, "tip"); }
        text(this.rows[at[0]][at[1]], x, y, 0.066 - 0.006 * s, "ink");
    }
}

fn draw_board() {
    let size = cell(0, 0).w;
    for edge in [[0.026, 0.05, paint("shade")], [0.014, 0.04, "paper"]] {
        for r in 0..9 { for c in 0..8 {
            if this.rows[r][c] == "" || (c > 0 && this.rows[r][c - 1] != "") { continue; }
            let n = 1; while c + n < 8 && this.rows[r][c + n] != "" { n += 1; }
            let b = cell(r, c); plain_rect(b.x - edge[0], b.y - edge[0], size * n + edge[0] * 2.0, size + edge[0] * 2.0, edge[1], edge[2]);
        } }
        // (Down too, so its sides are straight)
        for c in 0..8 { for r in 0..9 {
            if this.rows[r][c] == "" || (r > 0 && this.rows[r - 1][c] != "") { continue; }
            let n = 1; while r + n < 9 && this.rows[r + n][c] != "" { n += 1; }
            let b = cell(r, c); if n > 1 { plain_rect(b.x - edge[0], b.y - edge[0], size + edge[0] * 2.0, size * n + edge[0] * 2.0, edge[1], edge[2]); }
        } }
    }
    // Found words are goos stretched over their letters
    for i in 0..this.words.len() {
        let w = this.words[i]; if w.got == 0 { continue; }
        let a = cell(w.at[0], w.at[1]); let e = end_of(w); let b = cell(e[0], e[1]); let k = grow("word" + this.tries + " " + i);
        let x = a.x + size / 2.0; let y = a.y + size / 2.0;
        line(x, y, x + (b.x - a.x) * k, y + (b.y - a.y) * k, size * 0.66, fade(word_color(w.got), 0.62));
    }
    for i in 0..this.words.len() {
        let w = this.words[i]; if w.got == 0 { continue; }
        let a = cell(w.at[0], w.at[1]);
        goo(#{ name: "head" + i, x: a.x + size * 0.05, y: a.y + size * 0.02, size: size * 0.9, color: word_color(w.got), mood: if this.phase == "play" { "happy" } else { "joy" }, face: 0.5, clear: 0.3 });
    }
    if this.tip != () {
        let w = this.words[this.tip[0]]; let a = cell(w.at[0], w.at[1]); let e = end_of(w); let b = cell(e[0], e[1]); let by = wave(4.0, 0.0) * 0.004;
        if this.tip[1] > 1 { line(a.x + size / 2.0, a.y + size / 2.0, b.x + size / 2.0, b.y + size / 2.0, size * 0.8, fade("tip", 0.75)); }
        plain_oval(a.x + 0.006 - by, a.y + 0.006 - by, size - 0.012 + by * 2.0, size - 0.012 + by * 2.0, "tip"); ring(a.x + 0.004 - by, a.y + 0.004 - by, size - 0.008 + by * 2.0, size - 0.008 + by * 2.0, 0.009, "#d8871a");
    }
    if this.from != () {
        let a = cell(this.from[0], this.from[1]); let b = cell(this.to[0], this.to[1]);
        tube([[a.x + size / 2.0, a.y + size / 2.0], [b.x + size / 2.0 + 0.0001, b.y + size / 2.0]], size * 0.84, "hero");
        goo(#{ name: "slider", x: a.x, y: a.y, size: size, color: "hero", mood: "joy", face: 0.5, clear: 0.2 });
    }
    let heads = []; for w in this.words { if w.got > 0 { heads.push(w.at); } } if this.from != () { heads.push(this.from); }
    let on = if this.from != () { places_of(this.from, this.to) } else { [] };
    for r in 0..9 { for c in 0..8 {
        let l = this.rows[r][c]; if l == "" { continue; }
        let b = cell(r, c); let at = [r, c]; let head = heads.contains(at);
        let ink = "ink"; let up = 0.0;
        if this.phase == "read" {
            let i = this.left.index_of(at);
            if i < 0 { ink = fade("ink", 0.4); } else if this.wait > i * 0.09 { continue; } else { let g = size * 0.8; oval(b.x + (size - g) / 2.0, b.y + (size - g) / 2.0, g, g, "tip"); up = wave(5.0, i * 0.5) * 0.004; }
        }
        text(l, b.x + size / 2.0, b.y + size * if head { 0.68 } else { 0.53 } + up, size * if head { 0.46 } else { 0.62 }, if on.contains(at) { "light" } else { ink });
    } }
}
