// Goo Typist: goos drift down in bubbles, each with a word. Typing it pops the bubble before the goo lands on a flower.
// A level in `content` is [name, the letters its words use, shortest and longest word, how many goos, seconds between them, seconds
// to fall, how many at once, what kinds there are (quick, split, pair, gift), and a sentence for a big goo, or ""].
// `goos` are #{ id, words, n: how many letters of the first word are typed, x, y, pace, kind, look }, and `target` is the id of the
// one that's being typed, or 0. `flowers` says which are standing. A goo that landed is `left` to come down once more.
// `speed` is the player's own choice: 0 calm, 1 steady, 2 quick. `film` is only for show.

fn theme() { #{ button: "#e0557f", panel: "#fffaf2", path: "#fff0c4", closed: "#7f86b4", good: "#1f8a5b", shade: "#1f2350de", off: "#737aa8" } }
fn journey() {
    let names = []; for l in content("levels") { names.push(l[0]); }
    #{ pages: ["Morning Meadow", "Windmill Hills", "Lantern Lake", "North Wind"], each: 8, names: names, wild: "Breeze", more: "More breezes", low: 0.16 }
}
fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, tries: 0, luck: 1, time: 0.0, speed: 1,
        phase: "play", wait: 0.0, plan: #{}, pool: [], goos: [], last_id: 0, left: 0, next: 0.0, target: 0, flowers: [], lost: 0, rests: 0, ease: 1.0,
        breeze: 0, right: 0, wrong: 0, timed: 0, seconds: 0.0, down: [], film: [], says: "", says_time: 0.0
    };
    game.trek_play(1);
    game.tell("start");
    game
}

/* ---- Levels ---- */

fn make(plan) {
    let kinds = ""; for k in ["quick", "split", "pair"] { if plan[k] { kinds += k + " "; } }
    let goos = plan.goos.to_int();
    [plan.look, "abcdefghijklmnopqrstuvwxyz", if plan.hard > 0.6 { 4 } else { 3 }, if plan.hard > 0.3 { 7 } else { 6 }, if plan.big { goos / 2 } else { goos }, if plan.big { plan.every * 1.6 } else { plan.every }, plan.fall, plan.most.to_int(), kinds + "gift", if plan.big { content("bosses")[parse_int(plan.boss)] } else { "" }]
}
fn begin(n) {
    let l = if n == 0 { make_level(9, today()) } else if n > trek_last() { make_level(n - trek_last()) } else { content("levels")[n - 1] };
    this.tries += 1;
    this.luck = if n == 0 { (today() * 7919 + 97) % 2000000011 } else { (n * 104729 + this.tries * 15485863 + 41) % 2000000011 };
    let kinds = []; for k in l[8].split(" ") { if k != "" { kinds.push(k); } }
    this.plan = #{ name: l[0], keys: l[1], short: l[2], long: l[3], goos: l[4], every: l[5] * 1.0, fall: l[6] * 1.0, most: l[7], kinds: kinds, boss: l[9] };
    this.pool = []; this.goos = []; this.left = l[4]; this.next = 1.2; this.target = 0; this.flowers = [true, true, true, true, true, true];
    this.lost = 0; this.rests = 0; this.ease = 1.0; this.breeze = 0; this.right = 0; this.wrong = 0; this.timed = 0; this.seconds = 0.0; this.film = []; this.says_time = 0.0;
    if l[9] != "" { this.last_id += 1; this.goos.push(#{ id: this.last_id, words: l[9].split(" "), n: 0, x: 0.5, y: 0.32, pace: 0.45, kind: "big", look: 0 }); this.next = 3.0; }
    this.phase = "play"; this.wait = 0.0;
    if n > 8 && n <= 32 && n % 8 == 1 { this.tell("land" + (n - 1) / 8); }
}
fn slow() { [2.3, 1.0, 0.52][this.speed] * this.ease }

// Every word the level's keys can spell
fn fill_pool() {
    let keys = this.plan.keys; let all = [];
    for w in content("words") {
        if w.len() < this.plan.short || w.len() > this.plan.long { continue; }
        let fits = true; for c in w { if !keys.contains(c) { fits = false; break; } }
        if fits { all.push(w); }
    }
    this.pool = all;
}
// A word that begins with another letter than all there are, or "" when there's none now. Each comes once until all were used
fn new_word(taken, long) {
    if this.pool.len() < 6 { this.fill_pool(); }
    let from = this.dice(this.pool.len());
    for i in 0..this.pool.len() {
        let k = (from + i) % this.pool.len(); let w = this.pool[k];
        if w.len() <= long && !taken.contains(w.sub_string(0, 1)) { this.pool.remove(k); return w; }
    }
    ""
}
fn taken() { let all = ""; for g in this.goos { for w in g.words { all += w.sub_string(0, 1); } } all }
fn come() {
    let kind = if this.plan.kinds.len() > 0 && this.dice(100) < 42 { this.plan.kinds[this.dice(this.plan.kinds.len())] } else { "" };
    let taken = this.taken(); let word = this.new_word(taken, if kind == "quick" { 4 } else if kind == "pair" { 5 } else { 9 });
    if word == "" { this.next = 0.5; return; }
    let words = [word];
    if kind == "pair" { let more = this.new_word(taken + word.sub_string(0, 1), 5); if more == "" { kind = ""; } else { words.push(more); } }
    // (Down the way that has been free the longest)
    let best = 0; let most = -1.0; let first = this.dice(3);
    for i in 0..3 { let lane = (first + i) % 3; let near = 9.0; for g in this.goos { if abs(g.x - [0.18, 0.5, 0.82][lane]) < 0.2 { near = min(near, g.y); } } if near > most { most = near; best = lane; } }
    this.last_id += 1;
    this.goos.push(#{ id: this.last_id, words: words, n: 0, x: [0.18, 0.5, 0.82][best] + (this.dice(100) - 50) * 0.0004, y: 0.26, pace: if kind == "quick" { 1.5 } else if kind == "pair" { 0.8 } else { 1.0 }, kind: kind, look: this.last_id % 5 });
    this.left -= 1;
    this.next = this.plan.every * this.slow();
}

/* ---- Typing ---- */

fn at_goo(id) { for i in 0..this.goos.len() { if this.goos[i].id == id { return i; } } -1 }
fn letter_type(letter) {
    if this.phase != "play" { return; }
    let i = this.at_goo(this.target);
    if i < 0 {
        // The lowest goo whose word begins with it
        for k in 0..this.goos.len() { let g = this.goos[k]; if g.words[0].sub_string(g.n, 1) == letter && (i < 0 || g.y > this.goos[i].y) { i = k; } }
        if i < 0 { this.miss(); return; }
        this.target = this.goos[i].id;
    } else if this.goos[i].words[0].sub_string(this.goos[i].n, 1) != letter { this.miss(); return; } else { this.timed += 1; }
    this.goos[i].n += 1; this.right += 1; this.breeze += 1;
    let g = this.goos[i];
    this.film.push(#{ kind: "shot", t: 0.0, x: g.x, y: g.y });
    if g.n == g.words[0].len() { this.word_done(i); } else { sound("key"); }
    if this.breeze >= 25 { this.gust(); }
}
fn miss() { this.wrong += 1; this.breeze = 0; sound("no"); shake(0.12); }
fn gust() {
    this.breeze = 0; sound("gust"); this.film.push(#{ kind: "gust", t: 0.0 });
    for i in 0..this.goos.len() { this.goos[i].y = max(this.goos[i].y - 0.24, 0.26); }
}
fn word_done(i) {
    let g = this.goos[i]; this.target = 0;
    if g.words.len() > 1 {
        this.goos[i].words.remove(0); this.goos[i].n = 0;
        this.goos[i].y = max(g.y - if g.kind == "big" { 0.09 } else { 0.05 }, if g.kind == "big" { 0.32 } else { 0.26 });
        sound("pop"); burst(g.x, g.y, look_of(g), 8);
        return;
    }
    this.goos.remove(i);
    sound("pop"); burst(g.x, g.y, look_of(g), 16); burst(g.x, g.y, "light", 8);
    this.film.push(#{ kind: "free", t: 0.0, x: g.x, y: g.y, look: g.look, big: g.kind == "big" });
    if g.kind == "gift" { let k = this.flowers.index_of(false); if k >= 0 { this.flowers[k] = true; } sound("gift"); this.film.push(#{ kind: "grow", t: 0.0, k: k }); }
    if g.kind == "split" {
        let taken = this.taken();
        for s in [-1, 1] {
            let w = this.new_word(taken, 4); if w == "" { continue; }
            taken += w.sub_string(0, 1); this.last_id += 1;
            this.goos.push(#{ id: this.last_id, words: [w], n: 0, x: limit(g.x + s * 0.15, 0.15, 0.85), y: max(g.y - 0.06, 0.26), pace: 0.9, kind: "", look: this.last_id % 5 });
        }
    }
    // (Kept at once, so leaving before the end card doesn't lose it)
    if this.left == 0 && this.goos.len() == 0 { this.trek_won(this.stars_now()); this.phase = "cheer"; this.wait = 0.0; }
}
fn land(i) {
    let g = this.goos[i]; let near = -1;
    for k in 0..6 { if this.flowers[k] && (near < 0 || abs(flower_x(k) - g.x) < abs(flower_x(near) - g.x)) { near = k; } }
    if this.target == g.id { this.target = 0; }
    sound("land"); shake(0.25); this.flowers[near] = false; this.lost += 1;
    this.film.push(#{ kind: "nap", t: 0.0, k: near, x: g.x, y: g.y, look: g.look, big: g.kind == "big" });
    // The big one bounces back up with the words it has left, and any other comes down again later
    if g.kind == "big" { this.goos[i].y = 0.32; this.goos[i].n = 0; } else { this.goos.remove(i); this.left += 1; this.next = max(this.next, 1.0); }
    if !this.flowers.contains(true) {
        this.rests += 1; this.ease = min(this.ease + 0.35, 3.0); this.flowers = [true, true, true, true, true, true];
        for k in 0..this.goos.len() { this.goos[k].y = min(this.goos[k].y, 0.3); }
        sound("rest"); this.says = "The flowers stand up again. Slower now!"; this.says_time = 3.0;
    }
}
fn stars_now() { if this.rests > 0 { 1 } else if this.lost > 1 { 2 } else { 3 } }
fn words_a_minute() { if this.seconds < 1.0 { 0 } else { (this.timed * 12.0 / this.seconds).round().to_int() } }
fn right_part() { let all = this.right + this.wrong; if all == 0 { 100 } else { this.right * 100 / all } }

/* ---- Time ---- */

fn on_frame(seconds) {
    this.time += seconds;
    if demo() { if this.demo_trek(seconds, 12, this.phase == "won") { return true; } if !this.on_map() { this.demo_type(seconds); } }
    if this.talk_frame(seconds) { return true; }
    if this.on_map() { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    let still = []; for f in this.film { f.t += seconds; if f.t < switch f.kind { "shot" => 0.16, "nap" => 2.4, _ => 1.1 } { still.push(f); } } this.film = still;
    if this.phase == "cheer" { this.wait += seconds; if this.wait > 1.3 { this.show_end(); } return true; }
    if this.phase != "play" { return true; }
    // A key on the screen counts as it goes down, as on a keyboard, and not again when it's let go
    let down = if demo() { this.down } else { [] };
    for c in "abcdefghijklmnopqrstuvwxyz" { let id = "k" + c; if pressing(id) { down.push(id); if !this.down.contains(id) { this.letter_type("" + c); } } }
    this.down = down;
    if this.phase != "play" { return true; }
    if this.target != 0 { this.seconds += seconds; }
    this.next -= seconds;
    if this.goos.len() == 0 { this.next = min(this.next, 0.5); }
    if this.left > 0 && this.next <= 0.0 { if this.goos.len() < if this.speed == 0 { min(this.plan.most, 3) } else { this.plan.most } { this.come(); } }
    let fall = 0.725 / (this.plan.fall * this.slow());
    for i in 0..this.goos.len() {
        if i >= this.goos.len() { break; }
        // (On Calm, one waits in the air while it's typed)
        if this.speed == 0 && this.goos[i].id == this.target { continue; }
        this.goos[i].y += fall * this.goos[i].pace * seconds;
        if this.goos[i].y > 0.985 { this.land(i); }
    }
    true
}
fn show_end() {
    this.phase = "won"; this.wait = 0.0; this.film = [];
    sound("won"); fireworks(["star", "g0", "g1", "g3"], 0.35);
    if this.trek.level == trek_last() { this.tell("end"); }
}

/* ---- A demo ---- */

// Types the lowest goo's word a key at a time, as fast as somebody who's good at it
fn demo_type(seconds) {
    if this.auto.rest == () { this.auto.rest = 0.0; }
    this.auto.rest += seconds;
    if this.auto.rest > 0.1 { this.down = []; }
    if this.phase != "play" || this.goos.len() == 0 { return; }
    let i = this.at_goo(this.target);
    if this.auto.rest < if i < 0 { 0.55 } else { 0.19 } { return; }
    if i < 0 { i = 0; for k in 1..this.goos.len() { if this.goos[k].y > this.goos[i].y { i = k; } } }
    let letter = this.goos[i].words[0].sub_string(this.goos[i].n, 1);
    this.letter_type(letter); this.down = ["k" + letter]; this.auto.rest = 0.0;
}

/* ---- Pressing ---- */

fn key_places() {
    let all = []; let rows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"];
    for r in 0..3 { let n = rows[r].len(); for i in 0..n { let c = rows[r].sub_string(i, 1); all.push(#{ id: "k" + c, x: 0.5 - n * 0.0485 + i * 0.097 + 0.002, y: 1.167 + r * 0.142, w: 0.093, h: 0.134, label: c.to_upper(), hold: true }); } }
    all
}
fn speed_spots() { let all = []; for i in 0..3 { all.push(#{ id: "speed" + i, x: 0.05 + i * 0.305, y: view_height() - 0.315, w: 0.29, h: 0.115, label: speed_name(i) + if this.speed == i { " speed, chosen" } else { " speed" } }); } all }
fn speed_name(i) { ["Calm", "Steady", "Quick"][i] }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots() + this.speed_spots(); }
    if this.phase == "won" { return this.trek_end_spots(); }
    if this.phase == "cheer" { return [#{ id: "done", x: 0.0, y: 0.0, w: 1.0, h: view_height(), label: "Go on" }]; }
    let all = [];
    all.push(#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" });
    all.push(#{ id: "speed", x: 0.74, y: 0.03, w: 0.23, h: 0.1, label: "Speed: " + speed_name(this.speed) + ". Press to change it" });
    all + key_places()
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id == "done" { this.show_end(); return "keep"; }
    if id == "speed" { this.speed = (this.speed + 1) % 3; sound("tap"); return "keep"; }
    if this.on_map() && id.starts_with("speed") { this.speed = parse_int(id.sub_string(5)); sound("tap"); return "keep"; }
    if id.len() == 2 && id.starts_with("k") {
        // (One that went down between two frames)
        let k = this.down.index_of(id);
        if k >= 0 { this.down.remove(k); } else { this.letter_type(id.sub_string(1)); }
        return "keep";
    }
    this.trek_spot(id)
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if key == "Escape" { if this.on_map() { this.trek.screen = "play"; } else if this.phase == "cheer" { this.show_end(); } else { this.open_trek(); } return "keep"; }
    if key == "1" && (this.on_map() || this.phase == "play") { return this.on_spot("speed"); }
    if this.on_map() { return if key == "t" { this.on_spot("today") } else { false }; }
    if this.phase == "won" { return false; }
    if this.phase == "cheer" { if key == " " || key == "Enter" { this.show_end(); return "keep"; } return true; }
    if key == " " { return true; }
    if key == "Backspace" { let i = this.at_goo(this.target); if i < 0 { return true; } this.target = 0; sound("tap"); return "keep"; }
    let key = key.to_lower();
    if key.len() != 1 || !"abcdefghijklmnopqrstuvwxyz".contains(key) { return false; }
    this.letter_type(key);
    "keep"
}
fn status() { "" }
fn finished() { false }
fn share() {
    if this.phase == "won" { return (if this.trek.level == 0 { "Today's Goo Typist: " } else { "Goo Typist: " }) + counted(this.words_a_minute(), "word") + " a minute, " + this.right_part() + "% right, and " + this.stars_now() + " of 3 stars."; }
    if this.trek.reached < 2 { return ""; }
    "I typed my way through " + counted(min(this.trek.reached - 1, trek_last()), "level") + " and won " + counted(this.trek_total(), "star") + "."
}

/* ---- Drawing ---- */

fn land_now() { let n = this.trek.level; if this.on_map() { this.trek.page } else if n == 0 || n > trek_last() { (n + if n == 0 { today() } else { 0 }) % 4 } else { trek_page(n) } }
fn lawn(color) { solid_block(#{ y: -0.5, z: -1, w: 60, h: 1, d: 36, color: color, look: "grass" }); }
fn draw_place(land) {
    camera(0, 1.7, 10, 0, 2.05, 0, 45);
    switch land {
        0 => { sky("#3f9be8", "#fff1d6"); sunlight(-0.5, 0.75, 0.55, 1.0); }
        1 => { sky("#3a86d8", "#d8f4ff"); sunlight(-0.45, 0.8, 0.5, 1.0); }
        2 => { sky("#7a4aa8", "#ffc38a"); sunlight(-0.5, 0.55, 0.6, 0.95); }
        _ => { sky("#101a50", "#4a78b8"); sunlight(-0.4, 0.8, 0.6, 0.75); }
    }
    if model("typist land" + land) {
        switch land {
            0 => {
                lawn("#62b84a");
                for i in 0..5 { let x = (i - 2) * 5.0; put_bush(x, -0.6, -13.0 - luck(i) * 2.0, 8.0, 5.0 + luck(i + 3) * 1.4, ["#7cc85a", "#5fb452"][i % 2]); }
                for i in 0..6 { let s = if i % 2 == 0 { -1.0 } else { 1.0 }; solid_tree(#{ x: s * (2.6 + (i / 2) * 1.6 + luck(i) * 0.5), y: 0, z: -3.0 - (i / 2) * 2.4, w: 2.5, h: 3.4 + luck(i + 4), color: ["#58ab42", "#74bd4c", "#4b9f58"][i % 3], seed: i + 1 }); }
                for i in 0..9 { stand_box((i - 4) * 1.5, 0, -5.8, 0.2, 0.8, 0.12, "#fff3df"); } put_box(0, 0.5, -5.85, 13.5, 0.12, 0.08, "#f1dfc4", 0.03);
            }
            1 => {
                lawn("#7cb84a");
                for i in 0..5 { let x = (i - 2) * 4.6; put_bush(x, -1.0, -10.0 - luck(i + 1) * 3.0, 8.5, 6.0 + luck(i) * 2.0, ["#9ccf5a", "#7dbb52", "#b4d86a"][i % 3]); }
                for i in 0..2 {
                    let x = [-3.0, 3.3][i]; let z = [-5.0, -7.5][i];
                    stand_can(x, 0, z, 1.5, 3.0, 0.62, "#fff3e2"); solid_can(#{ x: x, y: 3.35, z: z, w: 1.2, h: 0.8, top: 0.1, color: "#d8605a" }); put_box(x, 0.5, z + 0.74, 0.45, 0.9, 0.1, "#8a5a4a", 0.05);
                    for k in 0..4 { let a = k * 1.5708 + 0.5; solid_block(#{ x: x + sin(a) * 0.95, y: 2.9 + cos(a) * 0.95, z: z + 0.85, w: 0.42, h: 1.7, d: 0.06, round: 0.05, roll: 0.0 - a * 57.3, color: "#fffaf0" }); }
                    put_ball(x, 2.9, z + 0.9, 0.3, "#c9524a");
                }
                for i in 0..10 { let x = (i - 4.5) * 1.1; put_egg(x, 0.3, -3.6 - luck(i) * 1.2, 0.36, 0.36, ["#ffd34d", "#ff9f5a", "#ffffff"][i % 3]); solid_stalk(#{ x: x, y: 0, z: -3.6 - luck(i) * 1.2, w: 0.06, h: 0.3, color: "#4f9a3a" }); }
            }
            2 => {
                lawn("#5f9a5a"); solid_block(#{ y: -0.4, z: -10.5, w: 60, h: 1, d: 13, color: "#7a6ac8", look: "water" });
                for i in 0..5 { put_bush((i - 2) * 5.4, -1.0, -20.0 - luck(i) * 2.0, 9.0, 7.0 + luck(i + 2) * 2.0, ["#6a5a9a", "#7d62a4"][i % 2]); }
                for i in 0..6 { let x = (i - 2.5) * 1.9 + luck(i) * 0.6; let z = -5.6 - luck(i + 5) * 5.0; stand_box(x, 0.1, z, 0.42, 0.1, 0.42, "#c98a5a"); put_lamp(x, 0.42, z, 0.4, ["#ffcf6a", "#ff9f8a", "#fff0a8"][i % 3]); }
                for i in 0..4 { let s = if i % 2 == 0 { -1.0 } else { 1.0 }; solid_tree(#{ x: s * (3.0 + (i / 2) * 1.7), y: 0, z: -3.0 - (i / 2), w: 2.4, h: 3.8 + luck(i), color: ["#e88a5a", "#d8607a"][i / 2], seed: i + 11 }); }
            }
            _ => {
                lawn("#3f68a4");
                for i in 0..5 { put_bush((i - 2) * 5.2, -0.8, -13.0 - luck(i) * 2.0, 8.0, 5.6 + luck(i + 3) * 1.6, ["#33508f", "#3f5a9f"][i % 2]); }
                put_lamp(2.7, 6.4, -13.0, 2.0, "#fff3c4");
                for i in 0..40 { put_lamp((luck(i) - 0.5) * 18.0, 3.4 + luck(i + 50) * 7.0, -15.0, 0.06 + luck(i + 7) * 0.09, "#fff8dc"); }
                for i in 0..6 { let s = if i % 2 == 0 { -1.0 } else { 1.0 }; solid_tree(#{ x: s * (2.5 + (i / 2) * 1.5), y: 0, z: -3.2 - (i / 2) * 2.0, w: 2.0, h: 3.6 + luck(i + 2), color: "#4a8fa8", kind: "pine", seed: i + 30 }); }
                for i in 0..5 { grow_glowcap((i - 2) * 1.7, 0, -3.8, 0.6, 0.5 + luck(i) * 0.3, 0.05, "#d8d0ff", ["#ff9fd0", "#8fe8ff"][i % 2], "glow"); }
            }
        }
        end_model();
    }
    solid_model("typist land" + land, #{});
}

fn flower_x(k) { [0.075, 0.2, 0.325, 0.675, 0.8, 0.925][k] }
fn look_of(g) { if g.kind == "big" { "boss" } else if g.kind == "gift" { "gift" } else { "g" + g.look } }

fn draw() {
    draw_place(this.land_now());
    if this.on_map() {
        rect(-1.6, -0.5, 4.2, 2.8, 0.0, "#151a4650");
        this.draw_trek();
        for s in this.speed_spots() { let i = parse_int(s.id.sub_string(5)); draw_button(s, speed_name(i), if i == this.speed { "#2f7de0" } else { "#4a4f86" }, true); if i == this.speed { sign("check", s.x + 0.012, s.y + 0.008, 0.045, 0.045, "star"); } }
        this.draw_talk(); return;
    }
    if this.phase == "won" {
        this.draw_garden();
        for i in 0..5 { goo(#{ name: "glad" + i, x: 0.07 + i * 0.176, y: 0.17 - abs(wave(3.0, i * 1.3)) * 0.05, size: 0.155, color: "g" + i, mood: "joy" }); }
        this.draw_trek_end(#{ title: "The garden is safe!", good: true, stars: this.stars_now(), goo: "hero", says: counted(this.words_a_minute(), "word") + " a minute, " + this.right_part() + "% right" });
        this.draw_talk(); return;
    }
    this.draw_garden();
    this.draw_goos();
    this.draw_top();
    this.draw_keys();
    this.draw_talk();
}

fn draw_garden() {
    let naps = [(), (), (), (), (), ()]; for f in this.film { if f.kind == "nap" { naps[f.k] = f; } }
    for k in 0..6 {
        let x = flower_x(k); let nap = naps[k]; let up = this.flowers[k] && nap == ();
        let sway = wave(1.2, k * 0.9) * 0.006; let high = glide("stem" + k, if up { 0.1 } else { 0.022 });
        tube([[x, 1.125], [x + sway * 0.5, 1.125 - high * 0.5], [x + sway, 1.125 - high]], 0.012, "stem");
        sign("leaf", x + 0.002, 1.075, 0.04, 0.04, "stem", 30);
        let s = if up { 0.092 } else { 0.07 };
        sign("flower", x + sway - s / 2.0, 1.125 - high - if up { s / 2.0 } else { s * 0.3 }, s, if up { s } else { s * 0.5 }, if up { ["#ff7fa8", "#ffd34d", "#c08cff", "#ff9f5a", "#ffffff", "#ff7fa8"][k] } else { "#a58fa0" });
    }
    for f in this.film {
        if f.kind != "nap" { continue; }
        // It drops the last bit, naps a while, and is blown off again
        let s = if f.big { 0.24 } else { 0.13 }; let x = flower_x(f.k); let t = min(f.t / 0.25, 1.0); let away = max(f.t - 1.8, 0.0);
        goo(#{ name: "nap" + f.k, x: f.x + (x - f.x) * t - s / 2.0, y: f.y + (1.125 - s * 0.95 - f.y) * t - away * away * 3.0, size: s, color: if f.big { "boss" } else { "g" + f.look }, mood: if f.t < 0.35 { "surprised" } else { "asleep" } });
        if f.t > 0.7 { text("z", x + 0.06, 1.0 - (f.t % 0.8) * 0.06, 0.05, fade("light", 0.9)); }
    }
    let busy = this.phase == "play" && this.target != 0;
    goo(#{ name: "hero", x: 0.415, y: 0.965, size: 0.17, color: "hero", mood: if this.phase != "play" { "joy" } else if this.says_time > 0.0 { "worried" } else { "happy" }, look_x: if busy { let i = this.at_goo(this.target); limit((this.goos[i].x - 0.5) * 3.0, -1.0, 1.0) } else { 0.0 }, look_y: -0.8 });
}

fn draw_goos() {
    for f in this.film {
        if f.kind == "free" {
            // Out of its bubble, and off on a leaf of its own
            let s = (if f.big { 0.26 } else { 0.13 }) * (1.0 - f.t * 0.45); let y = f.y - f.t * f.t * 0.75;
            goo(#{ name: "free" + f.x, x: f.x - s / 2.0, y: y - s / 2.0, size: s, color: if f.big { "boss" } else { "g" + f.look }, mood: "joy" });
            sign("leaf", f.x - s * 0.35, y - s * 0.95, s * 0.7, s * 0.55, "#8fe07a", -30);
        }
        if f.kind == "gust" { for i in 0..7 { let y = 0.22 + i * 0.11; let x = -0.35 + f.t * 1.9 - luck(i) * 0.4; line(x, y, x + 0.24, y - 0.02, 0.009, fade("light", 0.7 - f.t * 0.5)); } }
        if f.kind == "grow" && f.k >= 0 { let s = 0.05 + f.t * 0.05; sign("heart", flower_x(f.k) - s / 2.0, 0.95 - f.t * 0.12, s, s, "#ff6f91"); }
    }
    // The one that's typed is on top
    let order = []; let last = ();
    for g in this.goos { if g.id == this.target { last = g; } else { order.push(g); } }
    if last != () { order.push(last); }
    for g in order { this.draw_goo(g, last != () && g.id == last.id); }
    for f in this.film { if f.kind == "shot" { let t = f.t / 0.16; let x = 0.5 + (f.x - 0.5) * t; let y = 0.98 + (f.y - 0.98) * t; plain_oval(x - 0.014, y - 0.014, 0.028, 0.028, "star"); } }
}
fn draw_goo(g, on) {
    let big = g.kind == "big"; let s = if big { 0.25 } else if g.kind == "quick" { 0.12 } else { 0.14 };
    let x = g.x + wave(0.9, g.id * 1.7) * if big { 0.03 } else { 0.012 }; let y = g.y; let color = look_of(g);
    let low = y > 0.78; let mood = if on { "surprised" } else if low { "joy" } else { "happy" };
    if g.kind == "quick" { for i in 0..3 { line(x - 0.035 + i * 0.035, y - 0.16, x - 0.035 + i * 0.035, y - 0.1, 0.007, fade("light", 0.6)); } }
    let wide = s * if g.kind == "split" || g.kind == "pair" { 1.55 } else { 1.22 };
    if g.kind == "split" { for k in [-1, 1] { oval(x + k * s * 0.42 - s * 0.6, y - s * 0.6, s * 1.2, s * 1.2, fade("#dff3ff", 0.34)); } } else { oval(x - wide / 2.0, y - s * 0.64, wide, s * 1.28, fade("#dff3ff", 0.34)); }
    if g.kind == "split" || g.kind == "pair" {
        for k in [-1, 1] { let q = s * 0.72; goo(#{ name: "g" + g.id + k, x: x + k * s * 0.4 - q / 2.0, y: y - q / 2.0, size: q, color: if k < 0 { color } else { "g" + (g.look + 2) % 5 }, mood: mood, eyes: if k > 0 { "one" } else { "round" } }); }
    } else { goo_wearing(#{ name: "g" + g.id, x: x - s * 0.42, y: y - s * 0.4, size: s * 0.84, color: color, mood: if big && !on { "sleepy" } else { mood } }, if big { ["top_hat"] } else { [] }); }
    if g.kind != "split" { ring(x - wide / 2.0, y - s * 0.64, wide, s * 1.28, 0.005, fade("light", 0.75)); }
    oval(x - wide * 0.34, y - s * 0.5, s * 0.22, s * 0.13, fade("light", 0.85));
    if g.kind == "gift" { sign("flower", x + s * 0.3, y - s * 0.72, 0.065, 0.065, "#ff7fa8"); }
    // Its word: letters that are typed light up
    let word = g.words[0]; let step = 0.036; let w = word.len() * step + 0.045; let mid = limit(x, w / 2.0 + 0.012, 0.988 - w / 2.0); let at = y + s * 0.62 + 0.012;
    if g.words.len() > 1 {
        let more = ""; for i in 1..min(g.words.len(), 4) { more += (if i > 1 { " " } else { "" }) + g.words[i]; } if g.words.len() > 4 { more += " ..."; }
        let wide = max(more.len() * 0.0205 + 0.05, 0.12); rect(mid - wide / 2.0, at + 0.045, wide, 0.055, 0.027, "#3a3f78e6"); text(more, mid, at + 0.0745, 0.036, "#cfd6ff");
    }
    rect(mid - w / 2.0 - 0.006, at - 0.035, w + 0.012, 0.082, 0.041, if on { "star" } else { "#1f2350" }); rect(mid - w / 2.0, at - 0.029, w, 0.07, 0.035, if on { "#fffaf0" } else if low { "#a83a5a" } else { "#343a74" });
    for i in 0..word.len() {
        let done = i < g.n; let lx = mid + (i - (word.len() - 1) * 0.5) * step;
        text(word.sub_string(i, 1), lx, at + 0.004 - if on && i == g.n { 0.004 } else { 0.0 }, if on && i == g.n { 0.068 } else { 0.058 }, if done { if on { "#1f9a5a" } else { "#9fe8b8" } } else if on { "ink" } else { "light" });
        if done { plain_rect(lx - 0.013, at + 0.028, 0.026, 0.005, if on { "#1f9a5a" } else { "#9fe8b8" }); }
    }
}

fn draw_top() {
    draw_map_button(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 });
    let name = if this.trek.level == 0 { "Today: " + this.plan.name } else if this.trek.level > trek_last() { this.trek_name() + ": " + this.plan.name } else { "" + this.trek.level + ". " + this.plan.name };
    badge(name, 0.17, 0.035, 0.55);
    draw_button(#{ x: 0.74, y: 0.03, w: 0.23, h: 0.1 }, speed_name(this.speed), "#2f7de0", true);
    // The breeze, and how many goos are still to come
    bar(this.breeze / 25.0, 0.17, 0.13, 0.34, 0.032, "#8fe8ff"); for i in 0..2 { line(0.182, 0.14 + i * 0.012, 0.205 + i * 0.006, 0.14 + i * 0.012, 0.005, "light"); }
    let n = this.left + this.goos.len();
    if n > 0 { goo(#{ name: "count", x: 0.545, y: 0.125, size: 0.046, color: "g2", mood: "happy" }); text_left("" + n, 0.598, 0.149, 0.044, "light"); }
    if this.says_time > 0.0 { hint(this.says, 0.24); }
}

fn draw_keys() {
    rect(-0.02, 1.147, 1.04, 0.5, 0.03, "#1f2350ee");
    // What to press next: of the word begun, or how the lowest goo's word begins
    let i = this.at_goo(this.target); let next = "";
    if i < 0 { for k in 0..this.goos.len() { if i < 0 || this.goos[k].y > this.goos[i].y { i = k; } } }
    if i >= 0 { let g = this.goos[i]; next = g.words[0].sub_string(g.n, 1); }
    let keys = this.plan.keys;
    for b in key_places() {
        let c = b.id.sub_string(1); let down = this.down.contains(b.id); let on = c == next; let used = keys.contains(c);
        let y = b.y + if down { 0.006 } else { 0.0 };
        if !used { rect(b.x, y, b.w, b.h, 0.026, "#4a4f86"); text(b.label, b.x + b.w / 2.0, y + b.h / 2.0, 0.05, "#a9afdc"); continue; }
        rect(b.x, y, b.w, b.h, 0.026, if on { "next" } else if down { "#bfc4ee" } else { "key" });
        text(b.label, b.x + b.w / 2.0, y + b.h / 2.0, if on { 0.066 } else { 0.058 }, "ink");
        if on { plain_oval(b.x + b.w / 2.0 - 0.008, y + 0.012, 0.016, 0.016, "#c23a5a"); }
        // (Where the first fingers rest)
        if c == "f" || c == "j" { plain_rect(b.x + b.w / 2.0 - 0.014, y + b.h - 0.02, 0.028, 0.006, 0.003, "#8a86b0"); }
    }
}
