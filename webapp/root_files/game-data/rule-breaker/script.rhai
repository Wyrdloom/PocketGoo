// Rule Breaker. The rules are blocks on the board: a picture of a thing, then what it does, read to the right or down.
// Rows have a cell for each square: # a cliff, . nothing, and else a letter, with ! when it's bolted down, or > < ^ v for
// the way it walks. Small letters are things: g goo, r rock, t thorns, w pool, l lamp, m mushroom, s snail. Large ones are
// their pictures, and the numbers what they do: 1 you move it, 2 the star, 3 solid, 4 stings, 5 swallows, 6 walks,
// 7 can be pushed, and 0 is "not". Two pictures side by side turn the first thing into the second.
//
// `all` has what can move: [kind, square, way], with -1 for one that's gone. `shut` are squares nothing gets into, `does`
// what each thing does now, `turns` what it turns into, and `linked` the blocks that work together, two by two.
// Ways are 0 up, 1 right, 2 down, 3 left. `way` is the shortest way to the end: u, r, d, l, and w to wait.

fn theme() { #{ button: "#e0503f", good: "#2f9e55", star: "#ffc83d", path: "#ffe9b0", shade: "#1a1034d0" } }
fn journey() { let pages = []; let each = []; for l in content("lands") { pages.push(l.name); each.push(l.many); } #{ pages: pages, each: each, names: "levels", called: "Level", wild: "Remix", more: "Remixes" } }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, time: 0.0, setup: 0,
        name: "", land: 0, wide: 1, deep: 1, rock: [], shut: [], fixed: [], all: [], does: #{}, turns: #{}, linked: [],
        past: [], way: "", track: [], tip: -1, back: -1, hints: 0, won: 0, end: 0.0, held: 0.0, grab: (), says: "", says_time: 0.0, book: false
    };
    game.trek.screen = "map";
    game.load(1);
    game.tell("start");
    game
}

/* ---- Levels ---- */

fn load(n) {
    let plan = if n > 0 && n <= trek_last() { content("levels")[n - 1] } else { remix(if n == 0 { today() + 7 } else { n - trek_last() - 1 }) };
    this.name = plan.name; this.way = plan.way;
    this.land = plan.land ?? trek_page(max(n, 1));
    this.deep = plan.rows.len(); this.wide = plan.rows[0].split(" ").len();
    this.rock = []; this.shut = []; this.fixed = []; this.all = [];
    for row in plan.rows { for cell in row.split(" ") {
        let at = this.shut.len();
        let kind = cell.sub_string(0, 1); let how = cell.sub_string(1);
        this.rock.push(kind == "#"); this.shut.push(kind == "#" || how == "!");
        if kind == "#" || kind == "." { continue; }
        if how == "!" { this.fixed.push([kind, at]); } else { this.all.push([kind, at, switch how { "^" => 0, "v" => 2, "<" => 3, _ => 1 }]); }
    } }
    this.past = []; this.track = []; this.hints = 0; this.won = 0; this.end = 0.0; this.setup += 1; this.grab = (); this.says_time = 0.0; this.book = false;
    this.read_rules();
    this.settle();
}
fn settle() { this.tip = -1; this.back = -1; }

// A level from the bank with its things changed for others, and turned over: what went right goes down
fn remix(n) {
    let bank = content("bank"); let plan = bank[n % bank.len()]; let round = n / bank.len();
    let from = ["r", "t", "w", "l", "m", "s"]; let to = shuffled(from, n * 31 + 5);
    let swap = #{}; for i in 0..6 { swap[from[i]] = to[i]; swap[from[i].to_upper()] = to[i].to_upper(); }
    let over = plan.over && round % 2 == 1;
    let cells = []; for row in plan.rows { let line = []; for cell in row.split(" ") { let k = cell.sub_string(0, 1); line.push((swap[k] ?? k) + cell.sub_string(1)); } cells.push(line); }
    if over { let was = cells; cells = []; for c in 0..was[0].len() { let line = []; for r in 0..was.len() { line.push(was[r][c]); } cells.push(line); } }
    let rows = []; for line in cells { let row = ""; for cell in line { row += if row == "" { cell } else { " " + cell }; } rows.push(row); }
    let way = plan.way;
    if over { let was = way; way = ""; for step in was.split("") { way += #{ u: "l", l: "u", r: "d", d: "r" }[step] ?? step; } }
    let words = content("words");
    #{ name: words[0][(n * 5 + round) % words[0].len()] + " " + words[1][(n * 3 + round) % words[1].len()], rows: rows, way: way, land: n % content("lands").len() }
}

/* ---- The rules ---- */

fn is_block(kind) { kind < "a" }

// Reads every row to the right and every column down
fn read_rules() {
    let w = this.wide; let d = this.deep;
    let grid = []; for i in 0..w * d { grid.push(""); }
    for f in this.fixed { grid[f[1]] = f[0]; }
    for k in this.all { if k[1] >= 0 && k[0] < "a" { grid[k[1]] = k[0]; } }
    let on = #{}; let off = #{}; let turns = #{}; let linked = [];
    for line in 0..d + w {
        let many = if line < d { w } else { d };
        let who = ""; let last = ""; let not = false; let first = 0; let run = [];
        for i in 0..many {
            let at = if line < d { line * w + i } else { i * w + line - d };
            let kind = grid[at];
            if kind == "" { who = ""; not = false; run = []; last = ""; continue; }
            run.push(at);
            if kind == "0" { not = !not; }
            else if kind < "A" {
                if who != "" {
                    if not { off[who] = (off[who] ?? "") + kind; } else { on[who] = (on[who] ?? "") + kind; }
                    for n in first..run.len() - 1 { linked.push([run[n], run[n + 1]]); }
                    first = run.len() - 1;
                }
                not = false;
            } else {
                let next = kind.to_lower();
                if last > "@" && who != next { if !(who in turns) { turns[who] = next; } linked.push([run[run.len() - 2], at]); }
                who = next; not = false; first = run.len() - 1;
            }
            last = kind;
        }
    }
    for who in off.keys() { let left = ""; for p in (on[who] ?? "").split("") { if p != "" && !off[who].contains(p) { left += p; } } on[who] = left; }
    this.does = on; this.turns = turns; this.linked = linked;
}
fn can(kind, what) { (this.does[kind] ?? "").contains(what) }
// The rules in words, for the panel and for people who listen to them
fn rule_words() {
    let all = []; let names = content("names"); let acts = content("acts");
    for who in ["g", "r", "t", "w", "l", "m", "s"] {
        for p in (this.does[who] ?? "").split("") { if p != "" { let words = names[who] + " " + acts[p]; if !all.some(|a| a[2] == words) { all.push([who, p, words]); } } }
        if who in this.turns { all.push([who, this.turns[who].to_upper(), names[who] + " turn into " + names[this.turns[who]].to_lower()]); }
    }
    all
}

/* ---- A turn ---- */

fn next_to(at, way) {
    let w = this.wide;
    let to = switch way { 0 => at - w, 1 => if at % w == w - 1 { -1 } else { at + 1 }, 2 => at + w, _ => if at % w == 0 { -1 } else { at - 1 } };
    if to < 0 || to >= w * this.deep || this.shut[to] { -1 } else { to }
}
// Moves something one square with all it pushes, or nothing at all
fn shift(i, way) {
    let moving = [i]; let to = []; let n = 0;
    while n < moving.len() {
        let next = this.next_to(this.all[moving[n]][1], way);
        if next < 0 { return false; }
        to.push(next);
        for j in 0..this.all.len() {
            let k = this.all[j];
            if k[1] != next || moving.contains(j) { continue; }
            let does = if k[0] < "a" { "7" } else { this.does[k[0]] ?? "" };
            if does.contains("7") { moving.push(j); } else if does.contains("3") { return false; }
        }
        n += 1;
    }
    for n in 0..moving.len() { this.all[moving[n]][1] = to[n]; }
    if moving.len() > 1 { this.pushed = true; }
    true
}
fn those(what) { let all = []; for i in 0..this.all.len() { let k = this.all[i]; if k[1] >= 0 && k[0] > "Z" && this.can(k[0], what) { all.push(i); } } all }
// How it all stands, as text with four letters for each: what it is, its square and 10 or --, and its way
fn stand() { let all = ""; for k in this.all { all += k[0] + (if k[1] < 0 { "--" } else { "" + (k[1] + 10) }) + k[2]; } all }
fn stand_as(text) { let list = []; for i in 0..text.len() / 4 { let at = text.sub_string(i * 4 + 1, 2); list.push([text.sub_string(i * 4, 1), if at == "--" { -1 } else { at.parse_int() - 10 }, text.sub_string(i * 4 + 3, 1).parse_int()]); } this.all = list; this.read_rules(); }

// What happens in one turn, without any show: 0 to 3 for a way, 4 to wait. true when it's won
fn turn(act) {
    this.pushed = false;
    if act < 4 {
        let who = this.those("1");
        // (Those in front go first, so nobody stands in the way of their own)
        let all = this.all;
        who.sort(|a, b| if act == 1 || act == 2 { all[b][1] - all[a][1] } else { all[a][1] - all[b][1] });
        for i in who { if this.shift(i, act) { this.all[i][2] = act; } }
    }
    let who = this.those("6");
    if who.len() > 0 {
        let all = this.all;
        who.sort(|a, b| if all[a][1] != all[b][1] { all[a][1] - all[b][1] } else if all[a][0] < all[b][0] { -1 } else if all[a][0] > all[b][0] { 1 } else { 0 });
        for i in who { let way = this.all[i][2]; if !this.shift(i, way) { let back = (way + 2) % 4; if this.shift(i, back) { this.all[i][2] = back; } } }
    }
    this.read_rules();
    if this.turns.len() > 0 { for i in 0..this.all.len() { let k = this.all[i]; if k[1] >= 0 && k[0] > "Z" && k[0] in this.turns { this.all[i][0] = this.turns[k[0]]; } } }
    let gone = [];
    for i in this.those("5") {
        let at = this.all[i][1];
        if at < 0 { continue; }
        for j in 0..this.all.len() { if j != i && this.all[j][1] == at { gone.push([at, "gulp"]); this.all[i][1] = -1; this.all[j][1] = -1; break; } }
    }
    if gone.len() > 0 { this.read_rules(); }
    let stings = []; for i in this.those("4") { stings.push([i, this.all[i][1]]); }
    if stings.len() > 0 { for i in this.those("1") { let at = this.all[i][1]; if stings.some(|s| s[0] != i && s[1] == at) { gone.push([at, "sting"]); this.all[i][1] = -1; } } }
    this.gone = gone;
    let stars = this.those("2");
    for i in this.those("1") { for j in stars { if j != i && this.all[j][1] == this.all[i][1] { this.star_at = this.all[i][1]; return true; } } }
    false
}

// A turn the player makes
fn step(act) {
    if this.won > 0 || this.trek.screen != "play" { return false; }
    let before = this.stand(); let rules = this.rule_words(); let links = this.linked.len();
    let was = this.does; let won = this.turn(act);
    let after = this.stand();
    if after == before { if act < 4 { sound("no"); this.bump = [act, 0.14]; } return true; }
    this.past.push(before);
    if this.past.len() > 400 { this.past.remove(0); }
    this.settle();
    if this.pushed { sound("push"); } else { sound("step"); }
    // What the turn changed, for eyes and ears
    let now = this.rule_words();
    for g in this.gone { let p = this.middle(g[0]); burst(p[0], p[1], if g[1] == "gulp" { "pool" } else { "thorn" }, 16); sound(g[1]); }
    let fresh = now.filter(|a| !rules.some(|b| b[2] == a[2])); let lost = rules.filter(|a| !now.some(|b| b[2] == a[2]));
    if fresh.len() > 0 { this.say(fresh[0][2] + "!"); sound("click"); for l in this.linked { let p = this.middle(l[1]); burst(p[0], p[1], "gold", 5); } }
    else if lost.len() > 0 { this.say(content("names")[lost[0][0]] + if lost[0][1] > "9" { " stay as they are." } else { content("undone")[lost[0][1]] }); sound("snap"); shake(0.16); }
    if won { let used = this.past.len() + this.hints; this.won = riddle_stars(used, this.way.len()); this.trek_won(this.won); this.end = 1.0; let p = this.middle(this.star_at); burst(p[0], p[1], "gold", 30); sound("win"); }
    else if this.nobody() { sound("oh"); }
    true
}
fn nobody() { this.those("1").len() == 0 }
fn say(words) { this.says = words; this.says_time = 2.6; }

fn go_back_to(n) {
    if this.won > 0 || n < 0 || n >= this.past.len() { return false; }
    let was = this.past[n]; this.past.truncate(n); this.stand_as(was); this.settle(); this.says_time = 0.0;
    sound("back");
    true
}

// A hint shows the next turn on the shortest way, and a second press makes it. Off that way, it goes back to where it was left
fn hint_now() {
    if this.won > 0 { return false; }
    if this.back >= 0 { return this.go_back_to(this.back); }
    if this.tip >= 0 { return this.step(this.tip); }
    if this.track.len() == 0 { this.find_track(); }
    let at = this.track.index_of(this.stand());
    if at >= 0 { this.tip = "urdlw".index_of(this.way.sub_string(at, 1)); this.hints += 1; sound("idea"); return true; }
    let n = this.past.len() - 1;
    while n > 0 && !this.track.contains(this.past[n]) { n -= 1; }
    this.back = max(n, 0); sound("idea");
    true
}
fn find_track() {
    let was = this.stand(); let n = this.setup;
    this.all = this.first(); this.read_rules();
    let all = [this.stand()];
    for step in this.way.split("") { if step != "" { this.turn("urdlw".index_of(step)); all.push(this.stand()); } }
    all.pop();
    this.track = all; this.stand_as(was);
}
fn first() { if this.past.len() == 0 { return this.all; } let now = this.stand(); this.stand_as(this.past[0]); let all = this.all; this.stand_as(now); all }

/* ---- Time ---- */

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.grab != () && fingers().len() == 0 { this.grab = (); }
    this.time += seconds;
    if this.on_map() { return true; }
    if this.talk_frame(seconds) { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    if this.bump != () { this.bump[1] -= seconds; if this.bump[1] <= 0.0 { this.bump = (); } }
    if this.won > 0 && this.trek.screen == "play" {
        this.end -= seconds;
        if this.end <= 0.0 { this.trek.screen = "end"; if this.trek.level == trek_last() { this.tell("end"); } }
        return true;
    }
    if this.trek.screen != "play" || this.book { return true; }
    let way = this.held_way(seconds, 0.15);
    if way >= 0 { this.step(way); return true; }
    if this.grab != () && this.grab[2] >= 0 { this.grab[3] += seconds; if this.grab[3] > 0.42 { this.grab[3] -= 0.17; this.step(this.grab[2]); } }
    true
}

/* ---- What the player does ---- */

fn begin(n) {
    this.load(n);
    if n > trek_last() { this.tell("wild"); }
    else if n > 1 && trek_first(trek_page(n)) == n { this.tell("land" + trek_page(n)); }
}
fn walks() { this.fixed.some(|f| f[0] == "6") || this.all.some(|k| k[0] == "6") }
fn row() {
    let all = [["undo", 1, "Undo", "Take back a turn", this.past.len() == 0], ["again", 1, "Again", "Start the level again", this.past.len() == 0]];
    if this.walks() { all.push(["wait", 1, "Wait", "Stand still for a turn"]); }
    all.push(["book", 1, "Rules", "Read the rules as they are now"]);
    all.push(["hint", 1, if this.back >= 0 { "Back " + (this.past.len() - this.back) } else if this.tip >= 0 { "Do it" } else { "Hint" }, if this.back >= 0 { "Go back to where the way out was left" } else if this.tip >= 0 { "Make the turn that's shown" } else { "Show a good turn" }]);
    riddle_row(all)
}
// On a phone held sideways: the board, and beside it the name over the buttons
fn sideways() {
    if this.trek.screen != "play" || this.talking() || this.book { return (); }
    let s = this.size(); let o = this.corner(); let w = this.wide * s + 0.05; let h = this.deep * s + 0.05;
    [[o[0] - 0.025, o[1] - 0.025, w, h], [0.02, 0.02, 0.96, 0.14], [0.02, 1.24, 0.96, 0.24]]
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    if this.book { let words = ""; for w in this.rule_words() { words += w[2] + ". "; } return [#{ id: "shut", x: 0.0, y: 0.0, w: 1.0, h: view_height(), label: words + "Close the rules" }]; }
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }];
    if this.won == 0 { all += this.row(); }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.trek.screen != "play" { return this.trek_spot(id); }
    switch id {
        "map" => return this.trek_spot(id),
        "undo" => return if this.go_back_to(this.past.len() - 1) { "keep" } else { false },
        "again" => return if this.go_back_to(0) { "keep" } else { false },
        "hint" => return if this.hint_now() { "keep" } else { false },
        "wait" => return if this.step(4) { "keep" } else { false },
        "book" => { this.book = true; sound("tap"); }
        "shut" => { this.book = false; sound("tap"); }
        _ => return false
    }
    "keep"
}
fn playing() { this.trek.screen == "play" && !this.talking() && this.won == 0 && !this.book }

// A finger slides anywhere to walk, and goes on walking while it stays out there
fn on_press(x, y) { if !this.playing() { return false; } this.grab = [x, y, -1, 0.0]; true }
fn on_move(x, y) {
    if this.grab == () || !this.playing() { return false; }
    let dx = x - this.grab[0]; let dy = y - this.grab[1];
    if max(abs(dx), abs(dy)) < 0.06 { return false; }
    let way = if abs(dx) > abs(dy) { if dx > 0 { 1 } else { 3 } } else if dy > 0 { 2 } else { 0 };
    this.grab = [x, y, way, 0.0];
    this.step(way);
    true
}
fn on_release(x, y) {
    if this.grab == () { return false; }
    let g = this.grab; this.grab = ();
    if !this.playing() || g[2] >= 0 { return true; }
    // A tap is one step toward it
    let who = this.those("1"); if who.len() == 0 { return true; }
    let p = this.middle(this.all[who[0]][1]); let dx = x - p[0]; let dy = y - p[1];
    if max(abs(dx), abs(dy)) < this.size() * 0.5 { return true; }
    this.step(if abs(dx) > abs(dy) { if dx > 0 { 1 } else { 3 } } else if dy > 0 { 2 } else { 0 });
    true
}
// Held on something, it says what that is
fn on_hold(x, y) {
    if !this.playing() { return false; }
    this.grab = ();
    let s = this.size(); let o = this.corner();
    let c = ((x - o[0]) / s).floor().to_int(); let r = ((y - o[1]) / s).floor().to_int();
    if c < 0 || r < 0 || c >= this.wide || r >= this.deep { return false; }
    let at = r * this.wide + c; let kind = "";
    for k in this.all { if k[1] == at { kind = k[0]; } } for f in this.fixed { if f[1] == at { kind = f[0]; } }
    if kind == "" { return false; }
    let names = content("names");
    if kind > "Z" { let words = ""; for a in this.rule_words() { if a[0] == kind { words += if words == "" { a[2] } else { ", and " + a[2].sub_string(names[kind].len() + 1) }; } } this.say(if words == "" { "No rule for " + names[kind].to_lower() + ": walk right over" } else { words }); }
    else if kind > "9" { this.say("The word for " + names[kind.to_lower()].to_lower()); }
    else { this.say(content("means")[kind]); }
    sound("tap");
    true
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    let act = key == " " || key == "Enter";
    if this.trek.screen != "play" { return this.trek_key(if key == "z" { "r" } else { key }); }
    if this.talking() { return false; }
    if this.book { return this.on_spot("shut"); }
    if key_way(key) >= 0 { this.held = 0.0; return this.step(key_way(key)); }
    switch key {
        "z" | "Backspace" => this.on_spot("undo"),
        "r" => this.on_spot("again"),
        "h" => this.on_spot("hint"),
        "b" => this.on_spot("book"),
        "m" => this.on_spot("map"),
        "w" => this.step(4),
        _ => if act { if this.nobody() { this.on_spot("undo") } else if this.walks() { this.step(4) } else { this.on_spot("book") } } else { false }
    }
}

/* ---- What's said ---- */

fn status() { if this.on_map() { "" } else { this.trek_name() + ", " + this.name + ". Turns: " + this.past.len() + if this.nobody() { ". Nobody's left to move" } else { "" } } }
fn finished() { false }
fn share() { let stars = this.trek_total(); if this.trek.screen == "end" && this.won > 0 { "I broke the rules of " + this.name + " in " + counted(this.past.len(), "turn") + " in Rule Breaker!" } else { counted(stars, "star") + " in Rule Breaker!" } }

/* ---- The demo ---- */

fn watch_start() { this.trek_away(); }
fn next_press() {
    let next = this.trek_demo();
    if next != () { return next; }
    if this.won > 0 || this.book { return (); }
    let first = this.past.len() == 0 && this.tip < 0;
    this.tip = "urdlw".index_of(this.way.sub_string(this.past.len(), 1));
    if first { return ["wait", 2.4]; }
    if this.tip == 4 { return #{ act: ["spot", "wait"], aim: 0.4, rest: 0.2 }; }
    let p = this.middle(this.all[this.those("1")[0]][1]); let s = this.size();
    #{ act: ["press", p[0] + [0.0, s, 0.0, -s][this.tip], p[1] + [-s, 0.0, s, 0.0][this.tip]], aim: 0.35, rest: 0.2 }
}

/* ---- Drawing ---- */

fn size() { min(0.94 / this.wide, 1.1 / this.deep) }
fn corner() { let s = this.size(); [0.5 - this.wide * s / 2.0, 0.745 - this.deep * s / 2.0] }
fn middle(at) { let s = this.size(); let o = this.corner(); [o[0] + (at % this.wide + 0.5) * s, o[1] + (at / this.wide + 0.5) * s] }

fn draw() {
    let look = content("lands")[if this.on_map() { this.trek.page } else { this.land }];
    this.draw_back(look);
    if this.on_map() { this.draw_trek(); this.draw_talk(); return; }
    this.draw_board(look);
    if this.trek.screen == "end" { if !this.talking() { this.draw_end(); } this.draw_talk(); return; }
    if this.talking() { this.draw_talk(); return; }
    draw_riddle_top(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 }, if this.trek.level > 0 && this.trek.level <= trek_last() && this.name.len() > 12 { this.name } else { this.trek_title(this.name) }, "Turns " + (this.past.len() + this.hints), riddle_stars(this.past.len() + this.hints, this.way.len()));
    if this.won > 0 { return; }
    let row = this.row(); let h = view_height();
    draw_riddle_row(row, #{ hint: "good", book: paint("button") }, if this.nobody() { "undo" } else if this.back >= 0 || this.tip >= 0 { "hint" } else { "" });
    let b = spot_named(row, "book"); let x = b.x + b.w / 2.0; let y = b.y + 0.05;
    for i in 0..2 { let l = x - 0.052 + i * 0.054; rect(l, y - 0.026, 0.05, 0.05, 0.012, if i == 0 { "light" } else { "gold" }); }
    goo(#{ name: "book", x: x - 0.047, y: y - 0.022, size: 0.04, color: "hero", body: false, loose: 0 }); plain_sign("star", x + 0.009, y - 0.018, 0.036, 0.036, "light");
    if this.nobody() { hint("Nobody's left to move! Take it back.", h - 0.215); }
    else if this.back >= 0 { hint("Go back to where the way out was", h - 0.215); }
    else if this.says_time > 0.0 { hint(this.says, h - 0.215); }
    else if this.trek.level == 1 && this.past.len() == 0 { hint("Slide anywhere to walk", h - 0.215); }
    else if this.trek.level == 1 && this.past.len() > 7 && this.can("r", "3") { hint("Push the wall block out of its rule", h - 0.215); }
    if this.book { this.draw_book(); }
}

// Each land is a place of its own, seen past the board. All that keeps still is one model, made once
fn draw_back(look) {
    let land = if this.on_map() { this.trek.page } else { this.land };
    camera(0, 4.4, 14.0, 0, 1.2, 0, 22);
    sky(look.back, look.glow); sunlight(-0.45, 0.8, 0.5, [1.0, 0.9, 0.95, 0.9, 0.62, 1.0, 1.0, 0.85][land]);
    haze(look.glow, 24.0, 70.0);
    draw_land(land);
    solid_model("land" + land, #{ x: 0, y: 0, z: 0 });
    // What moves there
    let t = this.time;
    switch land {
        0 => { for i in 0..3 { let x = ((t * 0.12 + i * 3.1) % 9.0) - 4.5; box(x, 4.7 + i * 0.5 + wave(0.5, i) * 0.12, -5.0 - i, 0.62, 0.62, 0.62, ["#ff7a59", "#ffd24a", "#a77bf0"][i], "plain", t * 14.0 + i * 40.0); } }
        2 => { for i in 0..2 { let x = -1.5 + i * 3.3; let y = wave(0.7, i * 2.0) * 0.07; solid_model("boat", #{ x: x, y: y, z: -8.0 - i * 3.0, roll: wave(0.6, i) * 3.0, turn: 20 - i * 50 }); } }
        3 => { for i in 0..7 { let up = (t * 0.25 + luck(i + 3)) % 1.0; ball(-2.6 + luck(i) * 5.2, 0.1 + up * 2.6, -1.0 - luck(i + 20) * 4.0, 0.12 + luck(i + 8) * 0.12, "#c8ffe470", "jelly"); } }
        5 => { solid_star(#{ x: 0.0, y: 4.75, z: -4.2, w: 0.95, h: 0.95, d: 0.3, turn: t * 24.0, color: "#ffd24a" }); }
        6 => { let x = 3.6 - (t * 0.05) % 7.2; solid_model("snail", #{ x: x, y: 0.02, z: -4.6, size: 1.0 }); }
        7 => { for x in [-2.35, 2.35] { ball(x, 3.62 + wave(3.0, x) * 0.02, -3.0, 0.3, "#ffd86a", "glow"); } }
        _ => {}
    }
    // (A little of the land's color over it all, so the board and its blocks stand out)
    plain_rect(-2.0, -1.0, 5.0, 4.0, 0.0, fade(look.back, 0.16));
}
fn box(x, y, z, w, h, d, color, look, turn) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, round: min(min(w, h), d) * 0.14, color: color, look: look, turn: turn }); }
fn post(x, y, z, w, h, top, color) { solid_can(#{ x: x, y: y, z: z, w: w, h: h, top: top, round: min(w, h) * 0.12, color: color }); }
fn ball(x, y, z, size, color, look) { solid_ball(#{ x: x, y: y, z: z, size: size, color: color, look: look }); }
fn ground(color, look) { solid_block(#{ x: 0, y: -0.5, z: -10, w: 90, h: 1, d: 70, color: color, look: look }); }
fn bush(x, z, s, color) { for i in 0..5 { let a = i * 1.257; ball(x + sin(a) * s * 0.42, s * (0.36 + (i % 2) * 0.2), z + cos(a) * s * 0.3, s * 0.8, color, "grass"); } }
fn draw_land(land) {
    if land == 2 && model("boat") {
        solid_ball(#{ y: 0.2, w: 1.7, h: 0.8, d: 0.8, color: "#e2503f" }); box(0, 0.5, 0, 1.5, 0.14, 0.62, "#fff3dc", "plain", 0); post(0, 1.35, 0, 0.09, 1.7, 1.0, "#7a4a86");
        for i in 0..5 { let w = 0.95 * (1.0 - i / 5.6); box(0.08 + w / 2.0, 0.85 + i * 0.26, 0, w, 0.25, 0.06, if i % 2 == 0 { "#ffffff" } else { "#ffc24a" }, "plain", 0); }
        end_model();
    }
    if land == 6 && model("snail") {
        box(0, 0.16, 0, 1.7, 0.3, 0.5, "#ffd3a0", "plain", 0); solid_ball(#{ x: -0.72, y: 0.5, w: 0.42, h: 0.8, d: 0.42, color: "#ffd3a0" });
        for i in 0..4 { let w = 1.25 - i * 0.3; solid_can(#{ x: 0.2, y: 0.78, z: i * 0.05, w: w, h: 0.6, tilt: 90, round: 0.12, color: if i % 2 == 0 { "#d65f9f" } else { "#ffc2e2" } }); }
        for k in [-1, 1] { solid_stalk(#{ x: -0.78, y: 0.8, z: k * 0.1, w: 0.08, h: 0.4, lean_x: -0.12, lean_z: k * 0.1, color: "#ffd3a0" }); ball(-0.9, 1.22, k * 0.2, 0.17, "#ffffff", "plain"); }
        end_model();
    }
    if !model("land" + land) { return; }
    switch land {
        0 => {
            // A sunny meadow, where the King's blocks lie about
            ground("#62b64c", "grass");
            for i in 0..5 { solid_ball(#{ x: -11.0 + i * 5.6, y: -0.8, z: -17.0 - (i % 2) * 4.0, w: 9.0, h: 6.0 + (i % 3), d: 6.0, color: ["#7cc95c", "#69b956", "#8ad468"][i % 3], look: "grass" }); }
            for i in 0..4 { solid_tree(#{ x: [-3.4, 3.5, -4.6, 4.9][i], y: 0, z: [-3.4, -4.4, -8.0, -9.0][i], w: 2.0, h: 3.2 + i * 0.3, color: ["#4fae4a", "#66bf50"][i % 2], trunk: "#8b6fa8", seed: i + 3 }); }
            for i in 0..6 { let x = [-2.0, -1.2, 1.7, 2.5, -2.4, 2.3][i]; let z = [-2.6, -3.2, -3.0, -2.2, 3.2, 3.6][i]; box(x, 0.42, z, 0.84, 0.84, 0.84, ["#ff7a59", "#ffd24a", "#4aa8f0", "#a77bf0", "#ff8ec2", "#4aa8f0"][i], "plain", i * 31.0); solid_star(#{ x: x, y: 0.88, z: z, w: 0.5, h: 0.5, d: 0.08, tilt: -90, turn: i * 31.0, color: "#fff8e4" }); }
            box(-1.6, 1.24, -2.9, 0.8, 0.8, 0.8, "#5fd08a", "plain", 14.0);
        }
        1 => {
            // An alley between two brick walls, with thorny vines
            ground("#7d5a9a", "stone");
            box(0, 4.0, -11.0, 26.0, 14.0, 1.0, "#a4579f", "stone", 0);
            for k in [-1, 1] {
                box(k * 4.4, 3.0, -3.0, 2.4, 9.0, 13.0, "#b468ac", "stone", 0);
                for i in 0..3 { let z = -7.4 + i * 3.4; box(k * 3.16, 3.5, z, 0.16, 1.7, 1.3, "#5b2f74", "plain", 0); box(k * 3.1, 3.5, z, 0.12, 1.4, 1.0, "#ffd98a", "glow", 0); }
                for i in 0..5 { let z = -8.0 + i * 2.6; solid_stalk(#{ x: k * 3.05, y: 0, z: z, w: 0.3, h: 3.4 + luck(i) * 2.0, top: 0.4, lean_x: -k * (0.5 + luck(i + 5) * 0.6), color: "#3f8f5a" }); for j in 0..5 { let y = 0.5 + j * 0.65; let x = k * (3.05 - (y / 4.4) * (y / 4.4) * 0.7); solid_can(#{ x: x - k * 0.2, y: y, z: z + 0.1, w: 0.2, h: 0.42, top: 0.0, roll: k * 80, color: "#d8f0a0" }); } ball(k * 2.5, 3.5 + luck(i) * 0.6, z + 0.2, 0.5, "#ff6fae", "plain"); }
            }
            for x in [-1.5, 1.5] { post(x, 1.9, -9.6, 0.14, 3.8, 1.0, "#4a2a62"); ball(x, 4.0, -9.6, 0.7, "#ffe6a0", "glow"); }
            box(0, 1.6, -10.4, 1.9, 3.2, 0.3, "#5b2f74", "plain", 0); box(0, 1.5, -10.2, 1.5, 2.8, 0.2, "#e85f9c", "plain", 0); ball(0.5, 1.5, -10.0, 0.2, "#ffd24a", "plain");
        }
        2 => {
            // A harbor at sunset, with a crane and heaps of boxes
            solid_block(#{ x: 0, y: -0.62, z: -30, w: 100, h: 1, d: 60, color: "#e0885a", look: "water" });
            solid_block(#{ x: 0, y: -0.5, z: 3.0, w: 40, h: 1.2, d: 12, round: 0.1, color: "#c9a0a0", look: "stone" });
            ball(1.4, 2.4, -34.0, 7.0, "#fff0b0", "glow");
            for i in 0..5 { let x = -4.6 + i * 2.3; post(x, 0.45, -2.4, 0.42, 0.8, 1.15, "#8a4a78"); }
            for i in 0..9 { let x = [-3.2, -2.2, -2.7, 2.6, 3.5, 3.1, -3.6, 3.4, -2.9][i]; let y = [0.6, 0.6, 1.5, 0.6, 0.6, 1.5, 0.6, 0.6, 2.4][i]; let z = [-1.4, -1.2, -1.3, -1.3, -1.1, -1.2, 2.6, 3.0, -1.3][i]; box(x, y, z, 0.92, 0.9, 0.92, ["#e2503f", "#3f9fd0", "#ffc24a", "#4fb38a", "#e2503f", "#a470d8"][i % 6], "plain", i * 17.0 - 30.0); }
            post(-3.9, 3.2, -4.0, 0.5, 6.6, 0.8, "#e2503f"); box(-2.2, 6.0, -4.0, 5.0, 0.36, 0.4, "#e2503f", "plain", 0); post(0.0, 5.0, -4.0, 0.06, 1.7, 1.0, "#5a3350"); box(0.0, 3.9, -4.0, 0.95, 0.8, 0.95, "#3f9fd0", "plain", 24.0);
        }
        3 => {
            // A marsh of round pools, reeds, and mushrooms as tall as trees
            ground("#3fa06c", "grass");
            for i in 0..8 { let x = [-2.4, 1.6, 0.1, -3.4, 3.3, -0.8, 2.5, -2.2][i]; let z = [-3.0, -2.0, -6.0, -8.0, -7.0, 1.2, 3.2, 4.4][i]; let w = 2.2 + luck(i) * 1.3; solid_can(#{ x: x, y: 0.01, z: z, w: w + 0.3, h: 0.08, round: 0.03, color: "#2b7a5c" }); solid_can(#{ x: x, y: 0.04, z: z, w: w, h: 0.08, round: 0.02, color: "#39c7bd", look: "water" }); solid_can(#{ x: x + 0.4, y: 0.1, z: z + 0.2, w: 0.6, h: 0.05, round: 0.02, color: "#8fe06a" }); }
            for i in 0..5 { let x = [-3.3, 3.2, -1.7, 1.9, 4.6][i]; let z = [-4.6, -5.0, -10.0, -10.5, -9.0][i]; let h = [3.6, 4.2, 4.6, 3.6, 5.6][i]; post(x, h / 2.0, z, 0.6, h, 0.7, "#eafbe0"); solid_ball(#{ x: x, y: h, z: z, w: 2.6, h: 1.5, d: 2.6, color: ["#ff7fa6", "#ffb84a", "#9a7cf0", "#ff7fa6", "#4fd0c0"][i] }); for j in 0..4 { let a = j * 1.4 - 1.2; ball(x + sin(a) * 0.8, h + 0.42, z + cos(a) * 0.8, 0.34, "#fffbe8", "plain"); } }
            for i in 0..16 { let k = if i % 2 == 0 { -1 } else { 1 }; let x = k * (2.2 + luck(i) * 1.6); let z = -3.6 + luck(i + 30) * 8.0; let h = 1.0 + luck(i + 7) * 1.0; solid_stalk(#{ x: x, y: 0, z: z, w: 0.09, h: h, lean_x: k * 0.15, color: "#8fe06a" }); post(x + k * 0.15, h, z, 0.17, 0.46, 1.0, "#a0567a"); }
        }
        4 => {
            // A street at night, where the houses look back
            ground("#5b8f8a", "grass"); for k in [-1, 1] { for i in 0..4 { let z = 3.0 - i * 2.6; post(k * 2.15, 1.1, z, 0.12, 2.2, 1.0, "#2c3478"); ball(k * 2.15, 2.4, z, 0.5, "#ffe9a8", "glow"); } } solid_block(#{ x: 0, y: 0.02, z: -4, w: 3.4, h: 0.06, d: 40, color: "#93a5ee", look: "stone" });
            ball(0.4, 5.2, -26.0, 3.4, "#fff6d0", "glow");
            for i in 0..8 { let k = if i % 2 == 0 { -1 } else { 1 }; let r = i / 2; let x = k * (2.75 + r * 0.12); let z = -5.2 - r * 3.6; let h = 3.5 + luck(i) * 1.3 + r * 0.5; let c = ["#7d6be0", "#4f8fe0", "#c06ad0", "#4fb0c8", "#6f7af0", "#a05fd8", "#5a9af0", "#8f6fe0"][i];
                box(x, h / 2.0, z, 2.5, h, 2.6, c, "plain", 0); solid_can(#{ x: x, y: h + 0.62, z: z, w: 3.9, h: 1.3, top: 0.12, round: 0.05, sides: 6, color: mix(c, "#1c2060", 0.45) });
                let fx = x - k * 0.25;
                for e in [-0.42, 0.42] { solid_can(#{ x: fx + e, y: h * 0.7, z: z + 1.32, w: 0.76, h: 0.1, tilt: 90, round: 0.03, color: "#fffbe8", look: "glow" }); ball(fx + e - k * 0.09, h * 0.7 - 0.03, z + 1.38, 0.32, "#1c2050", "plain"); }
                box(fx, 0.7, z + 1.32, 0.7, 1.4, 0.12, "#ffc24a", "plain", 0); }
        }
        5 => {
            // A shop, with shelves of shapes to the ceiling
            solid_block(#{ x: 0, y: -0.5, z: 0, w: 40, h: 1, d: 30, color: "#d9809a" });
            for r in 0..9 { for c in 0..9 { if (r + c) % 2 == 0 { solid_block(#{ x: (c - 4) * 1.3, y: 0.01, z: -3.6 + r * 1.3, w: 1.3, h: 0.04, d: 1.3, color: "#f6b8c4" }); } } }
            box(0, 5.0, -5.6, 26.0, 13.0, 0.5, "#c8526c", "plain", 0);
            for i in 0..14 { box(-6.5 + i, 5.0, -5.34, 0.4, 13.0, 0.06, "#d4667e", "plain", 0); }
            for r in 0..4 { let y = 0.9 + r * 1.35; box(0, y, -4.7, 7.6, 0.16, 1.2, "#fff0e4", "plain", 0);
                for i in 0..6 { let x = -2.75 + i * 1.1; let c = ["#4aa8f0", "#ffd24a", "#5fd08a", "#a77bf0", "#ff8a4a"][(i * 3 + r) % 5]; let up = y + 0.5;
                    switch (i + r * 2) % 5 { 0 => ball(x, up, -4.6, 0.8, c, "plain"), 1 => box(x, up - 0.05, -4.6, 0.7, 0.7, 0.7, c, "plain", 20.0), 2 => solid_can(#{ x: x, y: up, z: -4.6, w: 0.86, h: 0.84, top: 0.04, round: 0.04, color: c }), 3 => solid_star(#{ x: x, y: up, z: -4.6, w: 0.86, h: 0.86, d: 0.3, color: c }), _ => solid_can(#{ x: x, y: up, z: -4.6, w: 0.76, h: 0.8, round: 0.08, sides: 6, color: c }) } } }
            for k in [-1, 1] { box(k * 2.5, 0.42, 3.4, 0.84, 0.84, 0.84, if k < 0 { "#4aa8f0" } else { "#ffd24a" }, "plain", k * 25.0); ball(k * 2.0, 0.36, 4.4, 0.72, if k < 0 { "#ff8a4a" } else { "#a77bf0" }, "plain"); }
        }
        6 => {
            // A country road that only snails cross
            ground("#8fc748", "grass");
            solid_block(#{ x: 0, y: 0.0, z: -4.6, w: 60, h: 0.06, d: 2.6, color: "#8a86a8", look: "road" }); for i in 0..12 { solid_block(#{ x: -8.8 + i * 1.6, y: 0.04, z: -4.6, w: 0.7, h: 0.03, d: 0.14, color: "#fff8dc" }); }
            for i in 0..6 { solid_block(#{ x: (i - 2.5) * 0.52, y: 0.045, z: -4.6, w: 0.3, h: 0.03, d: 2.4, color: "#ffffff" }); }
            for i in 0..5 { solid_ball(#{ x: -11.0 + i * 5.4, y: -0.6, z: -20.0, w: 9.0, h: 5.0 + (i % 2) * 2.0, d: 6.0, color: ["#a6d85a", "#8cc64c"][i % 2], look: "grass" }); }
            for k in [-1, 1] { post(k * 2.5, 1.5, -2.9, 0.12, 3.0, 1.0, "#f4f0ff"); solid_can(#{ x: k * 2.5, y: 3.2, z: -2.85, w: 1.4, h: 0.14, tilt: 90, round: 0.04, color: "#e2503f" }); solid_can(#{ x: k * 2.5, y: 3.2, z: -2.78, w: 1.1, h: 0.14, tilt: 90, round: 0.04, color: "#ffffff" }); for i in 0..3 { solid_can(#{ x: k * 2.5 + 0.06, y: 3.24, z: -2.72 + i * 0.03, w: 0.66 - i * 0.2, h: 0.14, tilt: 90, round: 0.03, color: if i % 2 == 0 { "#d65f9f" } else { "#ffc2e2" } }); } box(k * 2.5 - 0.1, 2.88, -2.7, 0.8, 0.14, 0.14, "#d65f9f", "plain", 0); }
            for i in 0..3 { solid_tree(#{ x: [-3.6, 3.9, 0.4][i], y: 0, z: [-8.0, -8.6, -11.0][i], w: 2.3, h: 3.4, color: ["#5fae3a", "#79c24a"][i % 2], trunk: "#8b6fa8", seed: i + 21 }); }
            for i in 0..10 { let k = if i % 2 == 0 { -1 } else { 1 }; let x = k * (1.9 + luck(i) * 1.2); let z = -1.8 + luck(i + 12) * 7.0; solid_stalk(#{ x: x, y: 0, z: z, w: 0.06, h: 0.55, color: "#4f9a34" }); ball(x, 0.62, z, 0.3, ["#ffffff", "#ff8ec2", "#ffd24a"][i % 3], "plain"); }
        }
        _ => {
            // The King of Gloom's desk, as large as a square: books, ink, a quill, and candles
            solid_block(#{ x: 0, y: -0.5, z: 0, w: 60, h: 1, d: 24, round: 0.1, color: "#5b3d9c" }); solid_block(#{ x: 0, y: 0.02, z: 1.0, w: 5.6, h: 0.06, d: 9.0, round: 0.02, color: "#7a56c4" });
            box(0, 6.0, -9.0, 40.0, 16.0, 0.5, "#48308a", "stone", 0);
            for k in [-1, 0, 1] { box(k * 3.4, 5.6, -8.6, 1.5, 4.4, 0.2, "#2a1a5c", "plain", 0); box(k * 3.4, 5.6, -8.5, 1.2, 4.1, 0.2, "#8f9cff", "glow", 0); box(k * 3.4, 5.6, -8.36, 0.1, 4.1, 0.1, "#2a1a5c", "plain", 0); box(k * 3.4, 5.6, -8.36, 1.2, 0.1, 0.1, "#2a1a5c", "plain", 0); }
            for i in 0..5 { box(-2.6 + sin(i * 2.0) * 0.1, 0.24 + i * 0.42, -5.0, 2.1 - i * 0.12, 0.38, 1.5, ["#d0485f", "#3f8fd0", "#e0a63a", "#4fa880", "#a05fd8"][i], "plain", sin(i * 1.7) * 12.0); box(-2.6 + sin(i * 2.0) * 0.1, 0.24 + i * 0.42, -4.93, 2.0 - i * 0.12, 0.28, 1.5, "#fff6e0", "plain", sin(i * 1.7) * 12.0); }
            for x in [-2.35, 2.35] { post(x, 0.1, -3.0, 1.1, 0.18, 0.9, "#e8b53a"); post(x, 1.8 , -3.0, 0.44, 3.2, 0.95, "#fff3dc"); }
            solid_can(#{ x: 2.3, y: 0.6, z: -5.2, w: 1.5, h: 1.2, top: 0.8, round: 0.12, color: "#2c2f8f", look: "jelly" }); solid_can(#{ x: 2.3, y: 1.28, z: -5.2, w: 0.9, h: 0.24, round: 0.06, color: "#e8b53a" });
            for i in 0..8 { solid_ball(#{ x: 2.45 + i * 0.13, y: 1.7 + i * 0.44, z: -5.2, w: 0.62 - abs(i - 4) * 0.07, h: 0.8, d: 0.12, roll: 16, color: if i % 2 == 0 { "#ff8ec2" } else { "#ffa9d2" } }); }
            solid_can(#{ x: 0.0, y: 0.55, z: -5.4, w: 1.9, h: 0.5, top: 1.12, round: 0.06, color: "#ffc83d" }); for i in 0..7 { let a = i * 0.8976; solid_can(#{ x: sin(a) * 0.93, y: 1.05, z: -5.4 + cos(a) * 0.93, w: 0.46, h: 0.7, top: 0.05, color: "#ffc83d" }); ball(sin(a) * 0.95, 1.45, -5.4 + cos(a) * 0.95, 0.24, "#ff5f7e", "plain"); }
        }
    }
    end_model();
}

fn draw_board(look) {
    let s = this.size(); let o = this.corner(); let w = this.wide; let n = "" + this.setup + " ";
    // (Dense enough that nothing of the place behind is taken for a block)
    plain_rect(o[0], o[1], w * s, this.deep * s, 0.02, fade(mix(look.back, look.cliff, 0.5), 0.82));
    tray(o[0] - 0.006, o[1] - 0.006, w * s + 0.012, this.deep * s + 0.012, look.floor, look.edge);
    for at in 0..w * this.deep {
        let x = o[0] + (at % w) * s; let y = o[1] + (at / w) * s;
        if this.rock[at] { continue; }
        plain_rect(x + s * 0.02, y + s * 0.02, s * 0.96, s * 0.96, fade("light", if (at % w + at / w) % 2 == 0 { 0.10 } else { 0.05 }));
    }
    for at in 0..w * this.deep { if this.rock[at] {
        let x = o[0] + (at % w) * s; let y = o[1] + (at / w) * s;
        rect(x + s * 0.01, y + s * 0.01, s * 0.98, s * 0.98, s * 0.17, look.cliff);
        let l = luck(at + this.land * 7);
        if l < 0.6 { sign(look.signs[at % look.signs.len()], x + s * (0.22 + l * 0.2), y + s * 0.26, s * 0.42, s * 0.42, look.tuft, l * 60.0 - 18.0); } else { oval(x + s * 0.24, y + s * 0.34, s * 0.3, s * 0.24, mix(look.cliff, "#ffffff", 0.16)); oval(x + s * 0.54, y + s * 0.52, s * 0.2, s * 0.16, mix(look.cliff, "#ffffff", 0.1)); }
    } }
    // Pools lie lowest, then other things, then blocks, and whoever you move is on top
    let low = []; let mid = []; let high = [];
    for i in 0..this.all.len() { let k = this.all[i]; if k[1] < 0 || k[0] < "a" { continue; } if this.can(k[0], "1") { high.push(i); } else if k[0] == "w" { low.push(i); } else { mid.push(i); } }
    for i in low + mid { this.draw_one(i, n, s, o); }
    lift(0.006);
    for f in this.fixed { let p = this.middle(f[1]); draw_block(f[0], p[0], p[1], s, true, this.is_linked(f[1]), look); }
    for i in 0..this.all.len() { let k = this.all[i]; if k[1] >= 0 && k[0] < "a" { let p = this.place(i, n, s, o); draw_block(k[0], p[0], p[1], s, false, this.is_linked(k[1]), look); } }
    for l in this.linked { let a = this.middle(l[0]); let b = this.middle(l[1]); let x = (a[0] + b[0]) / 2.0; let y = (a[1] + b[1]) / 2.0; let g = s * (0.2 + 0.02 * wave(2.0, 0)); oval(x - g / 2.0, y - g / 2.0, g, g, "gold"); plain_oval(x - g * 0.22, y - g * 0.26, g * 0.3, g * 0.3, "#fff6cf"); }
    lift(0);
    for i in high { this.draw_one(i, n, s, o); }
    if this.tip >= 0 {
        for i in high { let p = this.middle(this.all[i][1]); let g = s * (0.62 + 0.05 * wave(2.2, 0)); if this.tip == 4 { ring(p[0] - g, p[1] - g, g * 2.0, g * 2.0, 0.012, "gold"); } else { let d = [[0, -1], [1, 0], [0, 1], [-1, 0]][this.tip]; sign("arrow", p[0] + d[0] * s * 0.85 - g / 2.0, p[1] + d[1] * s * 0.85 - g / 2.0, g, g, "gold", this.tip * 90 - 90); } }
    }
}
fn is_linked(at) { this.linked.some(|l| l[0] == at || l[1] == at) }
fn place(i, n, s, o) {
    let at = this.all[i][1]; let name = n + i;
    let c = glide("c" + name, at % this.wide * 1.0); let r = glide("r" + name, at / this.wide * 1.0);
    [o[0] + (c + 0.5) * s, o[1] + (r + 0.5) * s]
}
fn draw_one(i, n, s, o) {
    let k = this.all[i]; let p = this.place(i, n, s, o); let does = this.does[k[0]] ?? "";
    if this.bump != () && does.contains("1") { let d = [[0, -1], [1, 0], [0, 1], [-1, 0]][this.bump[0]]; let much = sin(this.bump[1] / 0.14 * 3.14159) * s * 0.13; p[0] += d[0] * much; p[1] += d[1] * much; }
    let mood = if this.won > 0 { "joy" } else if this.nobody() { "worried" } else { "happy" };
    draw_thing(k[0], p[0], p[1], s, does, k[2], n + i, mood);
}

// A thing around a point. Without any rule it's faint, since it does nothing and anyone walks over it
fn draw_thing(kind, x, y, s, does, way, name, mood) {
    let you = does.contains("1"); let idle = does == "";
    if does.contains("2") { let g = s * (1.5 + 0.12 * wave(1.6, 0)); glow(x - g / 2.0, y - g / 2.0, g, g, 0.5, fade("gold", 0.75)); for i in 0..3 { let a = i * 2.094 + wave(0.5, i) * 0.5; let q = s * 0.17; sign("star", x + sin(a) * s * 0.44 - q / 2.0, y - cos(a) * s * 0.44 - q / 2.0, q, q, "gold"); } }
    if does.contains("4") { let g = s * (1.24 + 0.1 * wave(3.0, 0)); glow(x - g / 2.0, y - g / 2.0, g, g, 0.45, fade("bad", 0.6)); }
    if does.contains("5") && kind != "w" { for i in 0..2 { let g = s * (0.98 - i * 0.16 + 0.03 * wave(1.6, i)); ring(x - g / 2.0, y - g / 2.0, g, g, s * 0.05, "#2a1548"); } }
    if does.contains("3") && kind != "r" { rect(x - s * 0.46, y - s * 0.46, s * 0.92, s * 0.92, s * 0.16, "#8d86a6"); }
    if does.contains("6") { let up = wave(5.0, 0) * s * 0.04; for e in [-1, 1] { oval(x + e * s * 0.19 - s * 0.11, y + s * 0.34 + up * e, s * 0.22, s * 0.15, "#ff9d3c"); } }
    if does.contains("7") { for e in [-1, 1] { plain_sign("arrow", x + e * s * 0.43 - s * 0.1, y - s * 0.1, s * 0.2, s * 0.2, "#ffffffc0", if e < 0 { 180 } else { 0 }); } }
    let see = if idle { 0.45 } else { 1.0 };
    switch kind {
        "g" => { goo(#{ name: "goo " + name, x: x - s * 0.44, y: y - s * 0.48, size: s * 0.88, color: "hero", mood: if you { mood } else { "asleep" }, clear: if you { 0.55 } else { 0.8 } }); return; }
        "r" => { rect(x - s * 0.42, y - s * 0.4, s * 0.84, s * 0.8, s * 0.24, dim("rock", idle)); rect(x - s * 0.32, y - s * 0.34, s * 0.5, s * 0.34, s * 0.15, dim("rock2", idle)); oval(x + s * 0.12, y + s * 0.06, s * 0.2, s * 0.16, dim("rock2", idle)); if !you { oval(x - s * 0.24, y + s * 0.14, s * 0.2, s * 0.13, dim("#8fcf6a", idle)); } }
        "t" => { let g = s * 0.98; sign("sun", x - g / 2.0, y - g / 2.0, g, g, dim("thorn", idle), 11); sign("sun", x - g * 0.4, y - g * 0.4, g * 0.8, g * 0.8, dim("thorn2", idle), 34); oval(x - s * 0.17, y - s * 0.17, s * 0.34, s * 0.34, dim("#ff8fc0", idle)); }
        "w" => { let b = wave(1.0, x * 9.0) * s * 0.015; pool(x - s * 0.47 - b, y - s * 0.45 + b, s * 0.94 + b * 2.0, s * 0.9 - b * 2.0, s * 0.3, dim("pool", idle)); if does.contains("5") { oval(x - s * 0.24, y - s * 0.17, s * 0.48, s * 0.34, "#0c2a4e"); oval(x - s * 0.16, y - s * 0.1, s * 0.32, s * 0.2, "#061633"); } }
        "l" => { let lit = !idle; if lit { glow(x - s * 0.55, y - s * 0.6, s * 1.1, s * 1.1, 0.5, "#ffd86a90"); } oval(x - s * 0.28, y - s * 0.36, s * 0.56, s * 0.58, dim("#ffcf4a", idle)); oval(x - s * 0.15, y - s * 0.24, s * 0.3, s * 0.34, dim("#fff3c0", idle)); rect(x - s * 0.2, y + s * 0.17, s * 0.4, s * 0.2, s * 0.06, dim("#7a4fd0", idle)); rect(x - s * 0.13, y - s * 0.45, s * 0.26, s * 0.12, s * 0.05, dim("#7a4fd0", idle)); }
        "m" => { rect(x - s * 0.15, y - s * 0.02, s * 0.3, s * 0.42, s * 0.13, dim("#fff0dc", idle)); oval(x - s * 0.44, y - s * 0.42, s * 0.88, s * 0.58, dim("cap", idle)); for d in [[-0.24, -0.2, 0.15], [0.02, -0.33, 0.18], [0.2, -0.13, 0.14]] { oval(x + d[0] * s, y + d[1] * s, d[2] * s, d[2] * s, dim("light", idle)); } }
        "s" => {
            let f = if way == 3 { -1.0 } else { 1.0 };
            rect(x - s * 0.42, y + s * 0.12, s * 0.84, s * 0.22, s * 0.11, dim("#ffd3a0", idle)); rect(x + f * s * 0.3 - s * 0.1, y - s * 0.16, s * 0.2, s * 0.44, s * 0.1, dim("#ffd3a0", idle));
            for i in 0..3 { let g = s * (0.6 - i * 0.19); oval(x - f * s * 0.09 - g / 2.0, y - s * 0.07 - g / 2.0, g, g, dim(["shell", "#ffc2e2", "shell"][i], idle)); }
            for e in [0.23, 0.38] { oval(x + f * s * e - s * 0.055, y - s * 0.27, s * 0.11, s * 0.11, dim("light", idle)); plain_oval(x + f * s * (e + 0.015) - s * 0.028, y - s * 0.245, s * 0.056, s * 0.056, dim("ink", idle)); }
        }
        _ => {}
    }
    // Whatever you move wakes up, with eyes of its own
    if you { let q = s * 0.7; goo(#{ name: "eyes " + name, x: x - q / 2.0, y: y - q * 0.56, size: q, color: "hero", body: false, mood: mood }); }
}

fn dim(color, idle) { if idle { fade(color, 0.45) } else { color } }

// A block of a rule: a thing's picture on a pale one, or what it does on a colored one
fn draw_block(kind, x, y, s, fixed, lit, look) {
    let q = s * 0.88; let l = x - q / 2.0; let t = y - q / 2.0;
    let who = kind > "9";
    if lit { let g = q + s * 0.1; rect(x - g / 2.0, y - g / 2.0, g, g, s * 0.24, "gold"); }
    else if fixed { let g = q + s * 0.06; rect(x - g / 2.0, y - g / 2.0, g, g, s * 0.2, "#5b5478"); }
    let color = if who { "#e9e4ff" } else { content("tints")[kind] };
    rect(l, t, q, q, s * 0.19, if lit { color } else { mix(color, "#4a4468", 0.35) });
    if fixed { for c in [[0.03, 0.03], [0.81, 0.03], [0.03, 0.81], [0.81, 0.81]] { oval(l + c[0] * q, t + c[1] * q, q * 0.15, q * 0.15, if lit { "#ffe9a0" } else { "#a49dc0" }); } }
    if who { draw_thing(kind.to_lower(), x, y, s * 0.6, "picture", 1, "", "happy"); return; }
    let ink = "light";
    switch kind {
        "1" => { oval(x - s * 0.27, y - s * 0.24, s * 0.54, s * 0.48, "#ffffff30"); goo(#{ name: "sees" + (x * 100.0).to_int() + " " + (y * 100.0).to_int(), x: x - s * 0.36, y: y - s * 0.4, size: s * 0.72, color: "hero", body: false, loose: 0 }); }
        "2" => sign("star", x - s * 0.3, y - s * 0.31, s * 0.6, s * 0.6, "gold"),
        "3" => { for r in 0..3 { for i in 0..2 { let w = if r == 1 { [0.14, 0.34][i] } else { [0.34, 0.14][i] }; let left = if i == 0 { -0.26 } else { if r == 1 { -0.08 } else { 0.12 } }; rect(x + left * s, y + (r * 0.17 - 0.25) * s, w * s, s * 0.14, s * 0.03, ink); } } }
        "4" => sign("bolt", x - s * 0.28, y - s * 0.3, s * 0.56, s * 0.6, "#ffe14a"),
        "5" => { for i in 0..3 { let g = s * (0.6 - i * 0.2); oval(x - g / 2.0, y - g / 2.0, g, g, ["#8fe6ff", "#1f5f96", "#071a38"][i]); } }
        "6" => { for i in 0..2 { let fx = x + (i * 2 - 1) * s * 0.13; let fy = y + (1 - i * 2) * s * 0.1; oval(fx - s * 0.09, fy - s * 0.02, s * 0.18, s * 0.2, ink); for k in -1..=1 { oval(fx + k * s * 0.07 - s * 0.032, fy - s * 0.1 + abs(k) * s * 0.025, s * 0.064, s * 0.075, ink); } } }
        "7" => { rect(x - s * 0.3, y - s * 0.22, s * 0.1, s * 0.44, s * 0.04, ink); plain_rect(x - s * 0.17, y - s * 0.055, s * 0.2, s * 0.11, ink); plain_sign("arrow", x - s * 0.1, y - s * 0.21, s * 0.42, s * 0.42, ink); }
        _ => sign("cross", x - s * 0.28, y - s * 0.28, s * 0.56, s * 0.56, "bad")
    }
}

// The rules as they are now, in pictures and words
fn draw_book() {
    let rules = this.rule_words(); let n = max(rules.len(), 1); let high = n * 0.118 + 0.23; let y = view_height() / 2.0 - high / 2.0;
    plain_rect(-2.0, -1.0, 5.0, 4.0, "#120a2690");
    rect(0.05, y, 0.9, high, 0.06, paint("shade")); rect(0.065, y + 0.015, 0.87, high - 0.03, 0.05, paint("panel"));
    text("The rules right now", 0.5, y + 0.08, 0.06, "ink");
    for i in 0..rules.len() {
        let a = rules[i]; let top = y + 0.19 + i * 0.118;
        draw_block(a[0].to_upper(), 0.14, top, 0.1, false, true, ()); draw_block(a[1], 0.245, top, 0.1, false, true, ()); oval(0.182, top - 0.011, 0.022, 0.022, "gold");
        text_left(a[2], 0.32, top + 0.002, fits(a[2], 0.56, 0.046), "ink");
    }
    if rules.len() == 0 { text("There are none!", 0.5, y + 0.19, 0.05, "ink"); }
}

fn draw_end() {
    this.draw_trek_end(#{ title: ["Rule broken!", "Nicely broken!", "Shattered!"][this.won - 1], good: true, stars: this.won, goo: "hero", says: riddle_tells(this.past.len(), "turn", this.hints, this.way.len()) });
}
