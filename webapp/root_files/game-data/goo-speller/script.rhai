// Goo Speller: words linked from letter to letter are thrown at a grumpy goo, until it has cheered up.
// A level in `content` is [name, which goo, how grumpy, words between what it does, what it does in turn (splat, hop, ice, and
// gloom), and the letter it can't stand, if any]. `letters` is the board, and `kinds` what each one is: "" for a plain one,
// "gold", "ice", or "gloom", with `counts` for how many words that gloom has left. `hops` has the letters that hop next.
// `ids` gives each letter a number of its own, so it falls from its place to the next. What was thrown (`film`) is only for show.

fn theme() { #{ button: "#d9537a", panel: "#fff9f2", path: "#ffe2b0", closed: "#8479b4", good: "#23925a", shade: "#1f1642dc", off: "#7f76a8" } }
fn journey() {
    let names = []; for l in content("levels") { names.push(l[0]); }
    #{ pages: ["Hush Meadow", "Hopscotch Marsh", "Shiver Peak", "Castle Gloom"], each: 8, names: names, called: "Goo", wild: "Grumble", more: "More grumbles" }
}
fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, tries: 0, luck: 1, time: 0.0,
        phase: "play", wait: 0.0, plan: #{}, letters: [], kinds: [], counts: [], ids: [], last_id: 0, hops: [], way: [], typed: false,
        grump: 0, hearts: 5, naps: 0, left: 0, turn: 0, words: 0, best: "", says: "", says_time: 0.0, tip: [], tip_way: [], film: [], golds: 0
    };
    game.trek_play(1);
    game.tell("start");
    game
}

/* ---- Goos to cheer up ---- */

fn words_of(text) { let all = []; for w in text.split(" ") { if w != "" { all.push(w); } } all }
fn make(plan) {
    let does = []; for k in ["hop", "ice", "gloom"] { if plan[k] { does.push(k); } }
    if does.len() > 2 { does.remove(0); }
    does.push("splat");
    let line = ""; for d in does { line += d + " "; }
    [content("foes")[plan.foe].who, plan.foe, plan.grump, if plan.hard > 0.5 { 2 } else { 3 }, line, if plan.hates || does.len() == 1 { plan.letter } else { "" }]
}
fn begin(n) {
    let l = if n == 0 { make_level(8, today()) } else if n > trek_last() { make_level(n - trek_last()) } else { content("levels")[n - 1] };
    this.tries += 1;
    this.luck = if n == 0 { (today() * 7919 + 53) % 2000000011 } else { (n * 104729 + this.tries * 15485863 + 19) % 2000000011 };
    this.plan = #{ name: l[0], foe: l[1], grump: l[2], pace: l[3], does: words_of(l[4]), hates: l[5] };
    this.grump = l[2]; this.hearts = 5; this.naps = 0; this.left = l[3]; this.turn = 0; this.words = 0; this.best = ""; this.golds = 0;
    this.way = []; this.typed = false; this.says = ""; this.says_time = 0.0; this.film = []; this.tip = [];
    this.letters = table(5, 5, ""); this.kinds = table(5, 5, ""); this.counts = table(5, 5, 0); this.ids = table(5, 5, 0); this.hops = [];
    this.refill();
    this.mark_hops();
    this.phase = "play"; this.wait = 0.0;
    if n > 8 && n <= 32 && n % 8 == 1 { this.tell("land" + (n - 1) / 8); }
}

/* ---- Letters ---- */

// A letter to drop in, so there are always vowels enough and never too many of one
fn new_letter(count) {
    let vowels = 0; for v in ["A", "E", "I", "O", "U"] { vowels += count[v] ?? 0; }
    let all = 0; for k in count.keys() { all += count[k]; }
    let need = all * 0.42 - vowels;
    let bag = if need > 1.0 || (need > -1.0 && this.dice(100) < 42) { "EEEEEEEEEEEAAAAAAAAAIIIIIIIOOOOOOOUUU" } else { "RRRRRRRSSSSSSTTTTTTTNNNNNNLLLLLLDDDDDPPPPMMMMCCCCGGGGBBBHHHYYFFWWKKVXZJQ" };
    for i in 0..8 {
        let letter = bag.sub_string(this.dice(bag.len()), 1);
        if letter == "Q" { letter = "QU"; }
        if (count[letter] ?? 0) < if letter == "E" { 4 } else if letter.len() > 1 || "XZJVKWFY".contains(letter) { 1 } else { 3 } { return letter; }
    }
    "E"
}
fn is_kind(word) { !has_hushed(word) && !content("quiet").contains(hidden_word(word)) }
// Whether the letters spell something they shouldn't, by chance, in a row either way or down a column
fn board_is_kind() {
    for i in 0..5 { let across = ""; let back = ""; let down = ""; for k in 0..5 { across += this.letters[i][k]; back += this.letters[i][4 - k]; down += this.letters[k][i]; } if has_hushed(across) || has_hushed(back) || has_hushed(down) { return false; } }
    true
}
fn open_letters() { let rows = this.letters; for r in 0..5 { for c in 0..5 { if this.kinds[r][c] == "ice" { rows[r][c] = ""; } } } rows }

// Fills the empty places, until there are words enough to find, and picks one to show as a hint
fn refill() {
    let empty = [];
    for r in 0..5 { for c in 0..5 { if this.letters[r][c] == "" { empty.push([r, c]); this.last_id += 1; this.ids[r][c] = this.last_id; } } }
    for tries in 0..14 {
        for at in empty { this.letters[at[0]][at[1]] = ""; }
        let count = #{}; for row in this.letters { for l in row { if l != "" { count[l] = (count[l] ?? 0) + 1; } } }
        for at in empty { let l = this.new_letter(count); count[l] = (count[l] ?? 0) + 1; this.letters[at[0]][at[1]] = l; }
        if this.board_is_kind() && this.look_for_words(if tries < 8 { 14 } else { 5 }) { return; }
        // (With the same letters around them, a few new ones may not be enough)
        if tries > 6 { empty = []; for r in 0..5 { for c in 0..5 { if this.kinds[r][c] != "ice" { empty.push([r, c]); } } } }
    }
}
// Whether there are that many words, and a hint of four letters or so. (Looking whether a word is kind takes the longest, so no more
// of them are looked at than it takes)
fn look_for_words(least) {
    let found = find_words(this.open_letters(), 8, 3, 7);
    let four = (); let count = 0;
    for i in 0..found.len() { let f = found[found.len() - 1 - i]; if count >= least && four != () { if f.word.len() > 4 || four.word.len() > 3 { break; } if f.word.len() < 4 { continue; } } if is_kind(f.word) { count += 1; if four == () || (four.word.len() < 4 && f.word.len() < 6) { four = f; } } }
    this.tip = []; this.tip_way = if four == () { [] } else { four.cells };
    count >= least
}
fn mark_hops() {
    this.hops = [];
    let does = this.plan.does[this.turn % this.plan.does.len()];
    if does != "hop" { return; }
    for tries in 0..40 {
        if this.hops.len() >= 6 { break; }
        let r = this.dice(5); let c = this.dice(5);
        if this.kinds[r][c] != "ice" && !this.hops.contains([r, c]) { this.hops.push([r, c]); }
    }
}

/* ---- A big splat ---- */

// From the eighth goo on, every second splat is a big one, and from the twelfth on, all of them are: it costs two hearts, unless a word that hits hard enough gets in first
fn is_big() {
    let n = this.plan.does.len();
    (this.trek.level == 0 || this.trek.level > 7) && this.plan.does[this.turn % n] == "splat" && ((this.turn / n) % 2 == 1 || this.trek.level > 11)
}
fn stopping() { 8 }

/* ---- Words ---- */

fn word() { let word = ""; for at in this.way { word += this.letters[at[0]][at[1]]; } word }
fn hit_of(letters) { [0, 0, 0, 3, 5, 8, 12, 18][min(letters, 7)] }
fn golds_in(way) { let n = 0; for at in way { if this.kinds[at[0]][at[1]] == "gold" { n += 1; } } n }
// How hard the word in the making would hit
fn hit_now(word) {
    let hit = hit_of(word.len());
    for i in 0..this.golds_in(this.way) { hit *= 2; }
    if this.plan.hates != "" && word.contains(this.plan.hates) { hit *= 2; }
    hit
}
fn say(words) { this.says = words; this.says_time = 2.4; }

fn reach(row, col) {
    let at = [row, col];
    let n = this.way.len();
    if n > 1 && this.way[n - 2] == at { this.way.pop(); return true; }
    if this.way.contains(at) { return false; }
    if this.kinds[row][col] == "ice" { if n == 0 { this.say("Frozen! Spell a word beside it"); return true; } return false; }
    if n > 0 { let last = this.way[n - 1]; if max(abs(last[0] - row), abs(last[1] - col)) > 1 { return false; } }
    if this.word().len() + this.letters[row][col].len() > 7 { this.say("Seven letters at most"); return true; }
    this.way.push(at);
    this.says_time = 0.0;
    sound("step");
    true
}
fn drop_way() { this.way = []; this.typed = false; }

fn send() {
    let word = this.word();
    let way = this.way;
    if word.len() < 3 { if way.len() > 0 { this.say("Three letters or more"); sound("no"); } this.drop_way(); return; }
    if !is_word(word) { this.say(word + " isn't a word I know"); sound("no"); shake(0.25); this.drop_way(); return; }
    let hit = this.hit_now(word);
    let gold = word.len() > 4;
    this.grump = max(this.grump - hit, 0);
    this.words += 1;
    if word.len() > this.best.len() { this.best = word; }
    this.film.push(#{ kind: "word", t: 0.0, word: word, hit: hit });
    sound("throw");
    if word.len() > 5 && this.hearts < 5 { this.hearts += 1; this.film.push(#{ kind: "heart", t: 0.0 }); }
    // Ice beside the word melts, and the word's letters are gone
    for at in way {
        for r in max(at[0] - 1, 0)..=min(at[0] + 1, 4) { for c in max(at[1] - 1, 0)..=min(at[1] + 1, 4) { if this.kinds[r][c] == "ice" { this.kinds[r][c] = ""; let b = cell(r, c); burst(b.x + b.w / 2.0, b.y + b.h / 2.0, "ice", 8); } } }
        let b = cell(at[0], at[1]); burst(b.x + b.w / 2.0, b.y + b.h / 2.0, if this.kinds[at[0]][at[1]] == "gold" { "gold" } else { "linked" }, 4);
        this.letters[at[0]][at[1]] = ""; this.kinds[at[0]][at[1]] = ""; this.counts[at[0]][at[1]] = 0;
    }
    this.drop_way();
    // (Kept at once, so leaving before the end card doesn't lose it)
    if this.grump == 0 { this.trek_won(this.stars_now()); this.fall(); this.refill(); this.hops = []; this.phase = "cheer"; this.wait = 0.0; return; }
    this.fall();
    this.refill();
    if gold { this.add_gold(); }
    if hit >= stopping() && this.is_big() {
        this.say("Its big splat went pop!"); shake(0.3);
        this.turn += 1; this.left = this.plan.pace + 1;
    }
    this.pass();
}
// Letters over an empty place come down, and what each one is comes along
fn fall() {
    for c in 0..5 {
        let to = 4;
        for k in 0..5 {
            let r = 4 - k;
            if this.letters[r][c] == "" { continue; }
            if r != to { this.letters[to][c] = this.letters[r][c]; this.kinds[to][c] = this.kinds[r][c]; this.counts[to][c] = this.counts[r][c]; this.ids[to][c] = this.ids[r][c]; this.letters[r][c] = ""; this.kinds[r][c] = ""; this.counts[r][c] = 0; }
            to -= 1;
        }
    }
}
fn plain_place() { for tries in 0..60 { let r = this.dice(5); let c = this.dice(5); if this.kinds[r][c] == "" { return [r, c]; } } () }
fn add_gold() { let at = this.plain_place(); if at != () { this.kinds[at[0]][at[1]] = "gold"; this.golds += 1; } }

// A word (or a mix) went by: gloom counts down, and the goo may do something
fn pass() {
    let hurt = 0;
    for r in 0..5 { for c in 0..5 { if this.kinds[r][c] == "gloom" {
        this.counts[r][c] -= 1;
        if this.counts[r][c] <= 0 { this.kinds[r][c] = ""; hurt += 1; let b = cell(r, c); burst(b.x + b.w / 2.0, b.y + b.h / 2.0, "gloom", 16); }
    } } }
    if hurt > 0 { this.film.push(#{ kind: "burst", t: 0.0 }); sound("gloom"); this.hurt(1); }
    this.left -= 1;
    if this.left <= 0 {
        let does = this.plan.does[this.turn % this.plan.does.len()];
        this.film.push(#{ kind: does, t: -0.55 });
        switch does {
            "hop" => this.hop_all(),
            "ice" => { for i in 0..3 { let at = this.plain_place(); if at != () && this.count_of("ice") < 7 { this.kinds[at[0]][at[1]] = "ice"; } } }
            "gloom" => { for i in 0..if this.trek.level > 28 { 2 } else { 1 } { let at = this.plain_place(); if at != () { this.kinds[at[0]][at[1]] = "gloom"; this.counts[at[0]][at[1]] = 4; } } }
            _ => this.hurt(if this.is_big() { 2 } else { 1 })
        }
        this.turn += 1; this.left = this.plan.pace;
        // (What the goo did may have left too few words)
        if !this.look_for_words(4) || !this.board_is_kind() { this.mix_letters(); }
    }
    this.mark_hops();
}
fn count_of(kind) { let n = 0; for row in this.kinds { for k in row { if k == kind { n += 1; } } } n }
fn hurt(hearts) {
    this.hearts -= hearts;
    if this.hearts <= 0 { this.naps += 1; this.hearts = 5; this.film.push(#{ kind: "nap", t: -0.9 }); }
}
fn swap(a, b) {
    let l = this.letters[a[0]][a[1]]; this.letters[a[0]][a[1]] = this.letters[b[0]][b[1]]; this.letters[b[0]][b[1]] = l;
    let k = this.kinds[a[0]][a[1]]; this.kinds[a[0]][a[1]] = this.kinds[b[0]][b[1]]; this.kinds[b[0]][b[1]] = k;
    let n = this.counts[a[0]][a[1]]; this.counts[a[0]][a[1]] = this.counts[b[0]][b[1]]; this.counts[b[0]][b[1]] = n;
    let i = this.ids[a[0]][a[1]]; this.ids[a[0]][a[1]] = this.ids[b[0]][b[1]]; this.ids[b[0]][b[1]] = i;
}
fn hop_all() {
    // (Each to the place of the next, so every one of them moves)
    let h = this.hops;
    for i in 0..max(h.len() - 1, 0) { this.swap(h[i], h[i + 1]); }
}
fn mix_letters() {
    for tries in 0..12 {
        for i in 0..24 { let j = i + this.dice(25 - i); if i != j { this.swap([i / 5, i % 5], [j / 5, j % 5]); } }
        if this.board_is_kind() && this.look_for_words(8) { return; }
    }
    // (Letters that make nothing in any order go, and new ones come)
    for r in 0..5 { for c in 0..5 { this.letters[r][c] = ""; this.kinds[r][c] = ""; this.counts[r][c] = 0; } }
    this.refill();
}

/* ---- Time ---- */

fn on_frame(seconds) {
    this.time += seconds;
    if demo() { if this.demo_trek(seconds, 12, this.phase == "won") { return true; } if !this.on_map() { this.demo_spell(seconds); } }
    if this.talk_frame(seconds) { return true; }
    if this.on_map() { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    let still = [];
    for f in this.film {
        let was = f.t; f.t += seconds;
        if f.kind == "word" && was < 0.5 && f.t >= 0.5 { sound(if f.hit > 11 { "big" } else { "hit" }); if f.hit > 11 { shake(0.35); } }
        if was < 0.0 && f.t >= 0.0 { sound(switch f.kind { "splat" => "throw", "nap" => "nap", _ => f.kind }); }
        if f.kind == "splat" && was < 0.4 && f.t >= 0.4 { sound("splat"); shake(0.4); }
        if f.t < switch f.kind { "word" => 1.4, "nap" => 2.2, "splat" => 1.6, _ => 1.3 } { still.push(f); }
    }
    this.film = still;
    if this.phase == "cheer" {
        this.wait += seconds;
        if this.wait > 1.7 {
            this.phase = "won"; this.wait = 0.0;
            sound("won"); fireworks(["star", "hero", "dot", "linked"], 0.4);
            if this.trek.level == trek_last() { this.tell("end"); }
        }
    }
    true
}
fn stars_now() { if this.naps > 0 { 1 } else if this.hearts > 3 { 3 } else { 2 } }

/* ---- A demo ---- */

// Finds the word that hits hardest, traces it letter by letter, looks at it, and throws it
fn demo_spell(seconds) {
    let auto = this.auto;
    if this.phase != "play" || this.film.len() > 0 { auto.rest = 0.0; auto.word = (); auto.found = (); this.auto = auto; return; }
    auto.rest = (auto.rest ?? 0.0) + seconds;
    if auto.word == () && auto.rest > 0.7 {
        // (Some of the words at a time, so no moment takes long)
        if auto.found == () { auto.found = find_words(this.open_letters(), 8, 3, 7); auto.best = 0.0; auto.good = (); this.auto = auto; return; }
        let best = auto.best; let some = auto.found.extract(0, 40); auto.found = auto.found.extract(some.len());
        for f in some {
            if !is_kind(f.word) { continue; }
            this.way = f.cells; let hit = this.hit_now(f.word) * 1.0 + if f.word.len() > 5 && this.hearts < 5 { 4.0 } else { 0.0 };
            // (Gloom goes before it bursts, and ice when it's near)
            for at in f.cells { let kind = this.kinds[at[0]][at[1]]; if kind == "gloom" { hit += 9.0; } }
            if hit > best { best = hit; auto.good = f.cells; }
        }
        this.way = []; auto.best = best;
        if auto.found.len() > 0 { this.auto = auto; return; }
        auto.word = auto.good; auto.found = (); auto.rest = 0.0;
        if auto.word == () { this.on_spot("mix"); }
    }
    if auto.word != () && auto.rest > 0.34 {
        if this.way.len() < auto.word.len() { let at = auto.word[this.way.len()]; this.reach(at[0], at[1]); auto.rest = 0.0; }
        else if auto.rest > 0.8 { auto.word = (); auto.rest = 0.0; this.send(); }
    }
    this.auto = auto;
}

/* ---- Pressing ---- */

fn has_grid() { !this.on_map() && !this.talking() && this.phase == "play" }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.phase == "won" { return this.trek_end_spots(); }
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }];
    if this.phase == "play" {
        all.push(#{ id: "mix", x: 0.035, y: 0.61, w: 0.16, h: 0.095, label: "Mix the letters, which counts as a word" });
        all.push(#{ id: "hint", x: 0.805, y: 0.61, w: 0.16, h: 0.095, label: "Hint" });
        if this.way.len() > 0 { all.push(#{ id: "send", x: 0.21, y: 0.61, w: 0.58, h: 0.095, label: "Throw " + this.word() }); }
    }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if !this.on_map() {
        switch id {
            "send" => { this.send(); return "keep"; }
            "mix" => { this.drop_way(); this.mix_letters(); this.pass(); sound("hop"); return "keep"; }
            "hint" => { this.drop_way(); let n = this.tip_way.len(); this.tip = if this.tip.len() == 0 { this.tip_way.extract(0, min(n, 2)) } else { this.tip_way }; sound("tap"); return "keep"; }
            _ => {}
        }
        if id == "map" { this.drop_way(); }
    }
    this.trek_spot(id)
}
fn on_drag(row, col, first) {
    if this.phase != "play" { return false; }
    if first { this.drop_way(); }
    this.reach(row, col)
}
fn on_drag_end() { if this.phase != "play" { return false; } if this.way.len() == 1 { this.drop_way(); return true; } this.send(); true }
fn on_tap(row, col) {
    let n = this.way.len();
    if n > 0 && this.way[n - 1] == [row, col] { this.send(); return true; }
    // Tapping a letter that's in the word already goes back to it
    for i in 0..this.way.len() { if this.way[i] == [row, col] { this.way.truncate(i + 1); sound("step"); return true; } }
    if this.reach(row, col) { return true; }
    this.drop_way();
    this.reach(row, col)
}
fn on_key(key) {
    if key == "2" && this.talking() { key = "r"; }
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if key == "Escape" { if this.on_map() { this.trek.screen = "play"; return "keep"; } if this.phase == "cheer" { return false; } this.drop_way(); this.open_trek(); return "keep"; }
    if this.on_map() || this.phase != "play" { return false; }
    if key == "1" { return this.on_spot("hint"); }
    if key == "2" { return this.on_spot("mix"); }
    if key == "Backspace" { if this.way.len() == 0 { return false; } this.way.pop(); return true; }
    if key == "Enter" && this.typed { this.send(); return true; }
    if key.len() != 1 || !"abcdefghijklmnopqrstuvwxyz".contains(key.to_lower()) { return false; }
    let word = this.word();
    // (The U of QU is there already)
    if key.to_lower() == "u" && word.ends_with("QU") { return true; }
    let way = spell_word(this.open_letters(), 8, word + key.to_upper());
    if way.len() == 0 { sound("no"); return true; }
    this.way = way; this.typed = true;
    if this.word().len() > 7 { this.way.pop(); this.say("Seven letters at most"); return true; }
    sound("step");
    true
}
fn describe(row, col) {
    let kind = this.kinds[row][col];
    this.letters[row][col] + (switch kind { "gold" => ", golden", "ice" => ", frozen", "gloom" => ", gloomy, " + counted(this.counts[row][col], "word") + " left", _ => "" }) + if this.way.contains([row, col]) { ", in your word " + this.word() } else { "" }
}
fn status() { "" }
fn finished() { false }
fn share() {
    if this.trek.level == 0 && this.phase == "won" { return "Today's Goo Speller: " + this.stars_now() + " of 3 stars in " + this.words + if this.words == 1 { " word" } else { " words" } + ". My longest was " + this.best + "."; }
    if this.trek.reached < 2 { return ""; }
    "I cheered up " + min(this.trek.reached - 1, trek_last()) + " grumpy goos with words and won " + counted(this.trek_total(), "star") + "."
}

/* ---- Drawing ---- */

// (The scene comes up at the end, so the card leaves the two in sight)
fn see(up) { camera(0, 1.55 - up * 0.5, 9.6, 0, -2.25 - up * 1.35, 0, 45); }
fn land_now() { if this.on_map() { this.trek.page } else if this.trek.level == 0 || this.trek.level > trek_last() { switch this.plan.foe { "mutter" | "mumble" => 0, "skitter" | "bounder" => 1, "brrt" | "icicle" => 2, _ => 3 } } else { trek_page(this.trek.level) } }
fn draw_place(land) {
    switch land {
        0 => { sky("#4aa3ea", "#fbe3c0"); sunlight(-0.5, 0.75, 0.55, 1.0); }
        1 => { sky("#3f8f9a", "#e6f2b8"); sunlight(-0.4, 0.75, 0.55, 0.95); }
        2 => { sky("#5a8fd8", "#ffe9f2"); sunlight(-0.5, 0.7, 0.5, 0.95); }
        _ => { sky("#241a56", "#a35fb4"); sunlight(-0.4, 0.8, 0.6, 0.72); }
    }
    if model("speller land" + land) {
        switch land {
            0 => {
                put_grass(0, -0.5, 1, 46, 1, 32, "#5cb648");
                for i in 0..9 { let x = (i - 4) * 2.3 + luck(i) * 0.9; solid_tree(#{ x: x, y: 0, z: -6.6 - luck(i + 9) * 3.0, w: 2.5, h: 3.1 + luck(i + 4), color: ["#58ab42", "#74bd4c", "#4b9f58"][i % 3], seed: i + 1 }); }
                for i in 0..16 { let x = (i - 7.5) * 0.92; solid_block(#{ x: x, y: 0.32, z: -3.9, w: 0.2, h: 0.95, d: 0.12, round: 0.06, color: "#fff3df" }); }
                for y in [0.28, 0.58] { solid_block(#{ y: y, z: -3.98, w: 15.5, h: 0.12, d: 0.08, color: "#f1dfc4" }); }
                for i in 0..12 { let x = (i - 5.5) * 1.15 + luck(i * 3) * 0.5; let z = -2.6 + luck(i + 20) * 1.0; solid_stalk(#{ x: x, y: 0, z: z, w: 0.05, h: 0.36, color: "#3f9a3a" }); solid_ball(#{ x: x, y: 0.4, z: z, w: 0.2, h: 0.13, d: 0.2, color: ["#ff8fb0", "#ffd34d", "#ffffff"][i % 3] }); }
            }
            1 => {
                put_grass(0, -0.5, 1, 46, 1, 32, "#6aa84a");
                for i in 0..5 { let x = (i - 2) * 3.0 + luck(i + 2); solid_can(#{ x: x, y: 0.0, z: -3.6 - (i % 2) * 1.6, w: 2.5, h: 0.05, color: "#4ab0b8" }); solid_can(#{ x: x + 0.4, y: 0.05, z: -3.4 - (i % 2) * 1.6, w: 0.75, h: 0.05, round: 0.02, color: "#58c45a" }); solid_ball(#{ x: x + 0.4, y: 0.16, z: -3.4 - (i % 2) * 1.6, w: 0.3, h: 0.2, d: 0.3, color: "#ff9fc8" }); }
                for i in 0..14 { let x = (i - 6.5) * 1.05 + luck(i) * 0.4; let z = -4.9 - luck(i + 7); solid_stalk(#{ x: x, y: 0, z: z, w: 0.09, h: 1.3 + luck(i + 3) * 0.7, lean_x: 0.12, color: "#3f8a4a" }); solid_can(#{ x: x + 0.1, y: 1.35 + luck(i + 3) * 0.6, z: z, w: 0.17, h: 0.5, round: 0.08, color: "#8a5a3c" }); }
                for i in 0..5 { grow_toadstool((i - 2) * 3.4 + 0.9, 0, -7.4 - luck(i) * 1.5, 1.6 + luck(i + 5), ["#e86a5a", "#f0a03c", "#b06ad8"][i % 3]); }
            }
            2 => {
                solid_block(#{ y: -0.5, z: 1, w: 46, h: 1, d: 32, color: "#f2f8ff", look: "sand" });
                for i in 0..6 { let x = (i - 2.5) * 3.4; let h = 4.2 + luck(i + 3) * 2.6; solid_can(#{ x: x, y: h / 2.0 - 0.3, z: -10.5 - luck(i) * 2, w: 5.6, h: h, top: 0.0, color: "#8fa6cf", look: "rock" }); solid_can(#{ x: x, y: h * 0.83 - 0.3, z: -10.5 - luck(i) * 2, w: 2.0, h: h * 0.36, top: 0.0, color: "#ffffff" }); }
                for i in 0..8 { solid_tree(#{ x: (i - 3.5) * 2.1 + luck(i + 5) * 0.8, y: 0, z: -5.4 - luck(i) * 2.2, w: 1.7, h: 2.5 + luck(i + 2), color: "#7fc0b0", kind: "pine", seed: i + 30 }); }
                for i in 0..6 { grow_crystals((i - 2.5) * 1.9 + 0.5, 0, -3.3 - (i % 2) * 0.5, 0.55 + luck(i) * 0.3, "#9fe0ff", "jelly"); }
            }
            _ => {
                solid_block(#{ y: -0.5, z: 1, w: 46, h: 1, d: 32, color: "#6b58a0", look: "stone" });
                solid_block(#{ y: 2.4, z: -7.4, w: 26, h: 5.2, d: 0.8, color: "#54438a", look: "stone" });
                for i in 0..5 { let x = (i - 2) * 2.6; solid_block(#{ x: x, y: 1.9, z: -6.96, w: 0.95, h: 1.7, d: 0.1, round: 0.05, color: "#ffc46a", look: "glow" }); solid_block(#{ x: x, y: 1.9, z: -6.9, w: 0.09, h: 1.8, d: 0.1, color: "#3a2c6a" }); solid_block(#{ x: x, y: 1.9, z: -6.9, w: 1.05, h: 0.09, d: 0.1, color: "#3a2c6a" }); }
                for i in 0..6 { let x = (i - 2.5) * 2.6; solid_can(#{ x: x, y: 1.8, z: -5.7, w: 0.75, h: 3.8, color: "#7b67b4", look: "stone" }); solid_can(#{ x: x, y: 0.2, z: -5.7, w: 1.05, h: 0.4, round: 0.06, color: "#8f7bc8" }); solid_block(#{ x: x + 1.3, y: 2.9, z: -5.9, w: 0.8, h: 1.7, d: 0.06, color: ["#c23a6a", "#d99a2c"][i % 2] }); }
                for i in 0..4 { let x = [-4.4, -2.9, 2.9, 4.4][i]; solid_can(#{ x: x, y: 0.55, z: -3.4, w: 0.12, h: 1.1, color: "#d9a93c" }); solid_can(#{ x: x, y: 1.16, z: -3.4, w: 0.3, h: 0.1, top: 1.3, color: "#d9a93c" }); solid_ball(#{ x: x, y: 1.36, z: -3.4, w: 0.17, h: 0.3, d: 0.17, color: "#ffb03c", look: "glow" }); }
            }
        }
        end_model();
    }
    solid_model("speller land" + land, #{});
}
fn put_grass(x, y, z, w, h, d, color) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, color: color, look: "grass" }); }
fn film_of(kind) { for f in this.film { if f.kind == kind { return f; } } () }

fn hero_at() { [-1.75, 0.0, 0.2] }
fn foe_at() { [1.6, 0.0, -0.4] }
fn draw_goos() {
    let h = hero_at(); let f = foe_at();
    let foe = content("foes")[this.plan.foe];
    let word = this.film_of("word"); let splat = this.film_of("splat"); let nap = this.film_of("nap");
    let does = (); for x in this.film { if ["hop", "ice", "gloom"].contains(x.kind) && x.t > -0.2 && x.t < 0.6 { does = x; } }
    let glad = this.phase == "won" || (this.phase == "cheer" && this.wait > 0.5);
    let napping = nap != () && nap.t > 0.0 && nap.t < 1.8;
    let hop = if glad || (word != () && word.t < 0.3) { abs(sin(this.time * 8.0)) * 0.22 } else { 0.0 };
    solid_goo(#{ name: "hero", x: h[0], y: h[1] + hop, z: h[2], w: 1.35, h: 1.3 * if napping { 0.72 } else { 1.0 }, turn: 24, color: "hero", mood: if napping { "asleep" } else if glad { "joy" } else if splat != () && splat.t > 0.4 && splat.t < 1.3 { "dizzy" } else if this.hearts < 2 { "worried" } else { "happy" } });
    // The splat stays on the hero's face for a moment
    let hit = word != () && word.t > 0.5 && word.t < 0.95;
    let lean = if hit { sin(word.t * 40.0) * 0.1 } else { 0.0 };
    let up = if does != () { sin(limit((does.t + 0.2) / 0.8, 0.0, 1.0) * 3.14159) * 0.6 } else if glad { abs(sin(this.time * 7.0 + 1.0)) * 0.25 } else { 0.0 };
    let size = foe.size * if hit { 0.94 } else { 1.0 };
    solid_goo(#{ name: "foe" + this.plan.foe, x: f[0] + lean, y: f[1] + up, z: f[2], w: size * 1.04, h: size, turn: -20, color: foe.color, eyes: foe.eyes, wears: foe.wears, mood: if glad { "joy" } else if hit { "surprised" } else { "angry" } });
    // What it's gathering for a big splat, larger the sooner it comes
    if this.phase == "play" && splat == () && this.is_big() { let g = 0.5 + 0.35 * (this.plan.pace - this.left + 1) / this.plan.pace + 0.03 * wave(4.0, 0.0); solid_ball(#{ x: (f[0] + h[0]) / 2.0 + 0.15, y: g * 0.5, z: 0.7, size: g, color: foe.color }); }
    // Steam over a grumpy one
    if !glad { for i in 0..2 { let t = (this.time * 0.6 + i * 0.5) % 1.0; solid_ball(#{ x: f[0] + (i * 2 - 1) * size * 0.42, y: size * 0.95 + t * 0.7, z: f[2] - 0.3, size: 0.14 + t * 0.16, color: fade("#ffffff", 0.5 * (1.0 - t)) }); } }
    // What's in the air
    if word != () && word.t < 0.5 {
        let t = word.t / 0.5;
        let x = h[0] + (f[0] - h[0]) * t; let y = 0.8 + sin(t * 3.14159) * 1.1 + (f[1] + 0.1) * t;
        solid_ball(#{ x: x, y: y, z: 0.5, size: 0.42 + min(word.hit, 40) * 0.012, color: if word.hit > 17 { "gold" } else { "linked" } });
    }
    if splat != () && splat.t >= 0.0 && splat.t < 0.4 { let t = splat.t / 0.4; solid_ball(#{ x: f[0] + (h[0] - f[0]) * t, y: 1.1 + sin(t * 3.14159) * 0.9 - t * 0.3, z: 0.6, size: 0.5, color: foe.color }); }
}

fn draw() {
    let map = this.on_map();
    see(if map { 0.0 } else { glide("up", if this.phase == "won" { 1.0 } else { 0.0 }) });
    draw_place(this.land_now());
    if map {
        rect(-1.6, -0.5, 4.2, 2.8, 0.0, "#1f164266");
        this.draw_trek(); this.draw_talk(); return;
    }
    this.draw_goos();
    if this.phase == "won" { this.draw_trek_end(#{ title: content("foes")[this.plan.foe].who + " cheered up!", good: true, stars: this.stars_now(), goo: "hero", says: this.words + if this.words == 1 { " word: " + this.best } else { (if demo() { " words. The longest was " } else { " words. Your longest was " }) + this.best } }); this.draw_talk(); return; }
    this.draw_top();
    this.draw_strip();
    this.draw_board();
    this.draw_talk();
}

fn draw_top() {
    draw_map_button(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 });
    let name = if this.trek.level == 0 { "Today: " + this.plan.name } else if this.trek.level > trek_last() { this.trek_name() + ": " + this.plan.name } else { "" + this.trek.level + ". " + this.plan.name };
    badge(name, 0.17, 0.035, 0.8);
    // Hearts on the hero's side
    rect(0.03, 0.17, 0.36, 0.075, 0.037, paint("shade"));
    for i in 0..5 { let on = i < this.hearts; let g = 0.055 * if on && i == this.hearts - 1 { 1.0 + changed("hearts", this.hearts) * 0.3 } else { 1.0 }; sign("heart", 0.08 + i * 0.065 - g / 2.0, 0.2075 - g / 2.0, g, g, if on { "heart" } else { fade("light", 0.2) }); }
    // How grumpy it still is, and what it does next
    rect(0.45, 0.135, 0.52, 0.13, 0.045, paint("shade"));
    let part = glide("grump", this.grump * 1.0 / this.plan.grump);
    rect(0.47, 0.152, 0.48, 0.04, 0.02, "#00000050");
    if part > 0.02 { rect(0.474, 0.156, max(0.472 * part, 0.034), 0.032, 0.016, mix("#ff5a6a", "#ffb03c", 1.0 - part)); }
    text("" + this.grump, 0.71, 0.1735, 0.036, "light");
    let does = this.plan.does[this.turn % this.plan.does.len()];
    let look = switch does { "splat" => if this.is_big() { ["drop", "#ff5a6e", "BIG splat"] } else { ["drop", "#ff8f9f", "Splat"] }, "hop" => ["arrow", "hop", "Hop"], "ice" => ["diamond", "ice", "Freeze"], _ => ["moon", "#c8a4ff", "Gloom"] };
    sign(look[0], 0.478, 0.205, 0.045, 0.045, look[1], if does == "hop" { -90 } else { 0 });
    text_left(look[2] + " in", 0.535, 0.229, 0.038, "light");
    for i in 0..this.plan.pace { let g = if this.left == 1 && i == 0 { 0.034 + 0.004 * wave(5.0, 0.0) } else { 0.032 }; let x = 0.935 - i * 0.044; plain_oval(x - g / 2.0, 0.229 - g / 2.0, g, g, if i < this.left { look[1] } else { fade("light", 0.18) }); }
    if this.plan.hates != "" { rect(0.415, 0.3, 0.2, 0.075, 0.035, "gold"); plain_rect(0.6, 0.325, 0.026, 0.026, 0.004, "gold", 45); text("No " + this.plan.hates + "!", 0.515, 0.339, 0.05, "ink"); }
    // What rises from the two
    let word = this.film_of("word");
    if word != () && word.t < 0.6 { let t = word.t / 0.5; let wide = word.word.len() * 0.045 + 0.06; let x = 0.24 + 0.36 * t; let y = 0.5 - 0.13 * sin(min(t, 1.0) * 3.14159) - 0.12 * t; rect(x - wide / 2.0, y - 0.045, wide, 0.09, 0.045, fade("#2b2340", 0.8)); text(word.word, x, y + 0.003, 0.064, if word.hit > 11 { "gold" } else { "light" }); }
    if word != () && word.t > 0.6 { let t = word.t - 0.6; rect(0.455, 0.385 - t * 0.09, 0.15, 0.105, 0.05, fade("#2b2340", 0.72)); text("-" + word.hit, 0.53, 0.44 - t * 0.09, (0.09 + min(word.hit, 40) * 0.0012) * min(t * 9.0, 1.0), if word.hit > 11 { "gold" } else { "light" }); }
    let heart = this.film_of("heart");
    if heart != () { let t = heart.t; sign("heart", 0.2, 0.36 - t * 0.09, 0.075, 0.075, "heart"); text_left("+1", 0.285, 0.4 - t * 0.09, 0.06, "light"); }
    let splat = this.film_of("splat");
    if splat != () && splat.t > 0.4 {
        // Goo on the hero that runs down
        let t = splat.t - 0.4; let c = fade(content("foes")[this.plan.foe].color, limit((1.2 - t) * 3.0, 0.0, 0.9)); let s = min(t * 8.0, 1.0);
        for i in 0..3 { let x = 0.19 + i * 0.055; let long = (0.03 + luck(i + 3) * 0.05) * (1.0 + t); tube([[x, 0.43], [x, 0.45 + long]], 0.034 * s, c); }
        pool(0.25 - 0.09 * s, 0.4 - 0.035 * s, 0.18 * s, 0.09 * s, 0.045 * s, c);
        for i in 0..4 { let g = (0.022 + luck(i) * 0.02) * s; sign("drop", 0.25 + (i - 1.5) * 0.075 * s - g / 2.0, 0.35 - sin(i * 1.05) * 0.04 * s, g, g * 1.2, c); }
    }
    let nap = this.film_of("nap");
    if nap != () && nap.t > 0.0 { hint("A quick nap. Good as new!", 0.33); }
}

// The word in the making, between the buttons
fn draw_strip() {
    for s in this.spots() {
        if s.id == "mix" { draw_button(s, "Mix", "#7a5fd0", true); }
        if s.id == "hint" { draw_button(s, "Hint", "#7a5fd0", true); }
    }
    let word = this.word();
    let good = word.len() > 2 && is_word(word);
    rect(0.21, 0.61, 0.58, 0.095, 0.045, if good { "#23925a" } else { paint("shade") });
    if word != "" {
        let hit = if good { this.hit_now(word) } else { 0 };
        text(word, if good { 0.45 } else { 0.5 }, 0.66, fits(word, if good { 0.4 } else { 0.5 }, 0.066), "light");
        if good { rect(0.665, 0.625, 0.11, 0.065, 0.03, if hit > 11 { "gold" } else { "#ffffff38" }); text("" + hit, 0.72, 0.659, 0.05, if hit > 11 { "ink" } else { "light" }); }
    } else if this.says_time > 0.0 { text(this.says, 0.5, 0.659, fits(this.says, 0.54, 0.05), "#ffd9a0"); }
    else if this.is_big() { text("8 or more pops its splat", 0.5, 0.659, fits("8 or more pops its splat", 0.54, 0.045), "light"); }
    else if this.words < 2 { text(if this.trek.level == 1 { "Drag across letters" } else { "Link a word" }, 0.5, 0.659, 0.045, fade("light", 0.85)); }
    else { text("Longest: " + this.best, 0.5, 0.659, 0.042, fade("light", 0.75)); }
}

fn draw_board() {
    rect(0.03, 0.72, 0.94, 0.89, 0.05, "#1f1642d8");
    rect(0.042, 0.732, 0.916, 0.866, 0.042, "#ffffff14");
    let size = cell(0, 0).w;
    // The word's way, under its letters
    if this.way.len() > 1 { let along = []; for at in this.way { let c = cell(at[0], at[1]); along.push([c.x + size / 2.0, c.y + size / 2.0]); } tube(along, size * 0.34, "linked"); }
    let hopping = this.film_of("hop");
    for r in 0..5 { for c in 0..5 {
        let b = cell(r, c); let id = this.ids[r][c]; let kind = this.kinds[r][c]; let letter = this.letters[r][c];
        if letter == "" { continue; }
        let on = this.way.contains([r, c]); let last = on && this.way[this.way.len() - 1] == [r, c];
        let tip = this.tip.contains([r, c]) && this.way.len() == 0;
        let k = grow("tile" + id);
        let x = glide("tx" + id, b.x); let y = glide("ty" + id, b.y);
        // (Letters that hop go over the others)
        if hopping != () && this.time < 0.0 { y -= 0.05; }
        let g = size * (0.88 + if on { 0.06 } else { 0.0 }) * k;
        let left = x + (size - g) / 2.0; let top = y + (size - g) / 2.0;
        let hops = this.hops.contains([r, c]);
        let ink = "ink";
        if on || kind == "gloom" || hops {
            // Awake: it has a face, and its letter goes down to make room
            if hops && !on { top -= abs(wave(5.0, c * 0.8 + r)) * size * if this.left == 1 { 0.07 } else { 0.025 }; }
            let color = if on { if kind == "gold" { "gold" } else { "linked" } } else if kind == "gloom" { "gloom" } else if kind == "gold" { "gold" } else { "hop" };
            goo(#{ name: "tile" + id, x: left, y: top, size: g, color: color, mood: if on { if last { "joy" } else { "happy" } } else if kind == "gloom" { "angry" } else { "happy" }, face: 0.52, clear: 0.15 });
            if kind == "gloom" && !on { ink = "light"; }
            text(letter, left + g / 2.0, top + g * 0.665, fits(letter, g * 0.8, g * 0.5), ink);
            if kind == "gloom" { plain_oval(left + g * 0.68, top - g * 0.02, g * 0.36, g * 0.36, if this.counts[r][c] == 1 { "#ff4f6d" } else { "#2a1c52" }); text("" + this.counts[r][c], left + g * 0.86, top + g * 0.17, g * 0.28, "light"); }
        } else {
            rect(left, top, g, g, g * 0.3, switch kind { "gold" => "gold", "ice" => "#7fb6dc", _ => "tile" });
            text(letter, left + g / 2.0, top + g * 0.53, fits(letter, g * 0.9, g * 0.62), if kind == "ice" { "#2f5f8f" } else { ink });
        }
        if kind == "gold" { sign("star", left + g * 0.7, top - g * 0.06, g * 0.34, g * 0.34, "#fff3b0"); }
        if kind == "ice" {
            rect(left - g * 0.03, top - g * 0.03, g * 1.06, g * 1.06, g * 0.16, fade("#dff5ff", 0.42));
            line(left + g * 0.12, top + g * 0.3, left + g * 0.34, top + g * 0.1, g * 0.05, fade("light", 0.9)); line(left + g * 0.66, top + g * 0.92, left + g * 0.9, top + g * 0.68, g * 0.05, fade("light", 0.8));
        }
        if tip { frame(left - 0.004, top - 0.004, g + 0.008, g + 0.008, g * 0.3, 0.011 + 0.003 * wave(4.0, 0.0), "gold"); }
    } }
}
