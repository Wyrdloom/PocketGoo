// Goo Pusher. A level is rows of letters: # a wall, ^ a gold post that splits a twin, x a bed, ~ ice, o a hole, . floor, @ the
// player, * the player on a bed, and a crate as p plain, s slick, k sticky, or t twin. The engine's push_crate says what a push does, crates_way finds
// the way home (for hints, and to say when there is none), and hard_marks puts the beds in made levels.
//
// `rows` keeps the level without its crates, and each of `crates` is [row, column, kind, its own number]. `past` has what was
// before each push. Ways are 0 up, 1 right, 2 down, 3 left.

fn theme() { #{ button: "#2f7de0", good: "#2f9e55", star: "#ffc83d", path: "#f3dfae", gold: "#ffc83d" } }
fn journey() { let pages = []; for l in content("lands") { pages.push(l.name); } #{ pages: pages, each: 10, names: "levels", called: "Level", wild: "Extra", more: "More levels", daily: false } }
fn dirs() { [[-1, 0], [0, 1], [1, 0], [0, -1]] }
fn kinds() { #{ p: "plain", s: "slick", k: "sticky", t: "twin" } }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), best: [], told: [], talk: [], said: 0, quiet: 0.0, time: 0.0,
        name: "", land: 0, least: 1, rows: [], crates: [], you: [1, 1], face: 180.0, pushes: 0, hints: 0, past: [], made: 0, setup: 0,
        walk: [], pace: 0.0, then: (), act: (), wait: 0.0, won: 0, held: 0.0, bump: (),
        known: false, way: (), lost: false, good: 0, seek: -1, asked: false, shown: false, grab: (), far: false, says: "", says_time: 0.0
    };
    game.trek.screen = "map";
    game.load(1);
    game.tell("start");
    game
}

/* ---- Levels ---- */

fn load(n) {
    let plan = if n <= trek_last() { content("levels")[n - 1] } else { make_level(n - trek_last()) };
    this.name = plan.name; this.least = plan.pushes;
    this.land = plan.land ?? trek_page(n);
    this.rows = []; this.crates = []; this.made = 0;
    let kinds = kinds();
    for r in 0..plan.rows.len() {
        let line = ""; let c = 0;
        for letter in plan.rows[r].split("") {
            if letter == "" { continue; }
            if letter == "@" || letter == "*" { this.you = [r, c]; line += if letter == "*" { "x" } else { "." }; }
            else if letter in kinds { this.made += 1; this.crates.push([r, c, kinds[letter], this.made]); line += "."; }
            else { line += letter; }
            c += 1;
        }
        this.rows.push(line);
    }
    this.face = 0.0; this.pushes = 0; this.hints = 0; this.past = []; this.setup += 1; this.good = 0; this.won = 0;
    this.far = false;
    this.settle();
}
// After anything moves: nothing is on its way, and nothing is known yet
fn settle() {
    this.walk = []; this.then = (); this.act = (); this.wait = 0.0; this.grab = (); this.bump = ();
    this.unsure_yet();
}
fn unsure_yet() { this.known = false; this.way = (); this.lost = false; this.seek = -1; this.asked = false; this.shown = false; }

// A made level: a room with some lumps in its walls, crates, and beds as far off as can be
fn make(plan) {
    let land = switch plan.land { "meadow" => 0, "desert" => 1, "snow" => 2, _ => 3 };
    let w = plan.wide.round().to_int(); let d = plan.deep.round().to_int();
    let cells = [];
    for r in 0..d { let row = []; for c in 0..w { row.push(if r == 0 || c == 0 || r == d - 1 || c == w - 1 { "#" } else { "." }); } cells.push(row); }
    for i in 0..(w * d / 13) {
        let r = 1 + random(d - 2); let c = 1 + random(w - 2);
        cells[r][c] = "#";
        if random(3) == 0 && c + 1 < w - 1 { cells[r][c + 1] = "#"; }
    }
    // A wall right across, with a hole for the way through
    let split = 0;
    if plan.hole && d >= 9 {
        split = d - 4 - random(2);
        for c in 1..w - 1 { cells[split][c] = "#"; }
        let c = 2 + random(w - 4);
        cells[split][c] = "o"; cells[split - 1][c] = "."; cells[split + 1][c] = "."; if split > 2 { cells[split - 2][c] = "."; }
    }
    if plan.ice || land == 2 { let r0 = 1 + random(3); let c0 = 1 + random(w - 4); for r in r0..r0 + 3 { for c in c0..min(c0 + 3 + random(2), w - 1) { if r < d - 1 && cells[r][c] == "." { cells[r][c] = "~"; } } } }
    let above = if split > 0 { split } else { d - 1 };
    let posts = 0;
    if plan.kind == "twin" {
        // (Room on both sides of the square before it, and a way in from below)
        for i in 0..2 { let r = 1 + random(max(above - 4, 1)); let c = 2 + random(w - 4); if cells[r][c] != "o" { cells[r][c] = "^"; for at in [[r + 1, c - 1], [r + 1, c], [r + 1, c + 1], [r + 2, c]] { if cells[at[0]][at[1]] == "#" { cells[at[0]][at[1]] = "."; } } posts += 1; } }
    }
    // All of it hangs together: what can't be reached from the middle is wall
    let first = ();
    for i in 0..30 { let r = 1 + random(above - 1); let c = 1 + random(w - 2); if cells[r][c] != "#" && cells[r][c] != "^" { first = [r, c]; break; } }
    if first == () { return (); }
    let seen = flood(cells, first);
    if seen.len() < 18 || (split > 0 && !seen.some(|at| at[0] > split)) { return (); }
    let kept = []; for r in 0..d { let row = []; for c in 0..w { row.push(if cells[r][c] == "^" { "^" } else { "#" }); } kept.push(row); }
    for at in seen { kept[at[0]][at[1]] = cells[at[0]][at[1]]; }
    cells = kept;
    // Crates where they can be pushed, and somewhere to stand
    let free = [];
    for at in seen { let r = at[0]; let c = at[1]; if r < above && (cells[r][c] == "." || cells[r][c] == "~") { free.push(at); } }
    let count = limit(plan.crates.round().to_int(), 1, 4);
    // (A twin has to split before anything's home, which takes much of the looking)
    if plan.kind == "twin" { count = min(count, 2 + random(2)); }
    if count > 2 && random(4) == 0 { count -= 1; }
    if plan.hole && split > 0 { count = max(count, 2); }
    if free.len() < count + 8 { return (); }
    let crates = [];
    let twins = 0;
    for i in 0..60 {
        if crates.len() >= count { break; }
        let at = free[random(free.len())]; let r = at[0]; let c = at[1];
        if "#^".contains(cells[r - 1][c]) || "#^".contains(cells[r + 1][c]) { if "#^".contains(cells[r][c - 1]) || "#^".contains(cells[r][c + 1]) { continue; } }
        if crates.some(|k| k[0] == r && k[1] == c) { continue; }
        let kind = switch plan.kind {
            "twin" => if twins < 1 && posts > 0 { twins += 1; "twin" } else { pick(["plain", "plain", "slick"]) },
            "sticky" => if crates.len() < 2 || random(2) == 0 { "sticky" } else { pick(["plain", "slick"]) },
            "slick" => if crates.len() == 0 || random(2) == 0 { "slick" } else { "plain" },
            _ => "plain"
        };
        crates.push([r, c, kind]);
    }
    if crates.len() < count { return (); }
    let you = ();
    for i in 0..40 { let at = free[random(free.len())]; if !crates.some(|k| k[0] == at[0] && k[1] == at[1]) { you = at; break; } }
    if you == () { return (); }
    let rows = as_text(cells);
    let least = if plan.kind == "twin" { (plan.least * 0.75).round().to_int() } else { plan.least.round().to_int() };
    let got = hard_marks(rows, crates, you, least + 8, 5000);
    // (Now and then a shorter one will do, so there's always a level in the end)
    if got == () || got.pushes < (if random(8) == 0 { 4 } else { least }) { return (); }
    for at in got.marks { cells[at[0]][at[1]] = "x"; }
    for k in crates { cells[k[0]][k[1]] = switch k[2] { "plain" => "p", "slick" => "s", "sticky" => "k", _ => "t" }; }
    cells[you[0]][you[1]] = if cells[you[0]][you[1]] == "x" { "*" } else { "@" };
    let words = content("words");
    #{ name: "The " + pick(words[0]) + " " + pick(words[1]), rows: as_text(cells), pushes: got.pushes, land: land }
}
fn flood(cells, from) {
    let seen = [from]; let i = 0;
    let was = []; for row in cells { let line = []; for letter in row { line.push(letter == "#" || letter == "^"); } was.push(line); }
    was[from[0]][from[1]] = true;
    while i < seen.len() {
        let at = seen[i]; i += 1;
        for d in [[-1, 0], [0, 1], [1, 0], [0, -1]] { let r = at[0] + d[0]; let c = at[1] + d[1]; if !was[r][c] { was[r][c] = true; seen.push([r, c]); } }
    }
    seen
}

/* ---- What's where ---- */

fn letter(r, c) { if r < 0 || c < 0 || r >= this.rows.len() || c >= this.rows[r].len() { "#" } else { this.rows[r].sub_string(c, 1) } }
fn crate_at(r, c) { for i in 0..this.crates.len() { if this.crates[i][0] == r && this.crates[i][1] == c { return i; } } -1 }
fn is_open(r, c) { ".,x~".contains(this.letter(r, c)) && this.crate_at(r, c) < 0 }
fn beds() { let all = []; for r in 0..this.rows.len() { for c in 0..this.rows[r].len() { if this.letter(r, c) == "x" { all.push([r, c]); } } } all }
fn wide() { let w = 1; for row in this.rows { w = max(w, row.len()); } w }

// The squares to walk over to get there, or () when there's no way
fn route(to) {
    if to == this.you { return []; }
    if !this.is_open(to[0], to[1]) { return (); }
    // (From there to here, so each square knows the next one)
    let from = [];
    for r in 0..this.rows.len() { let line = []; let row = this.rows[r]; for c in 0..row.len() { line.push(if ".,x~".contains(row.sub_string(c, 1)) { -1 } else { 9 }); } from.push(line); }
    for k in this.crates { from[k[0]][k[1]] = 9; }
    let list = [to]; let i = 0;
    from[to[0]][to[1]] = 8;
    let ways = dirs();
    while i < list.len() {
        let at = list[i]; i += 1;
        if at == this.you {
            let all = [];
            while at != to { let d = ways[from[at[0]][at[1]]]; at = [at[0] + d[0], at[1] + d[1]]; all.push(at); }
            return all;
        }
        for w in 0..4 { let r = at[0] + ways[w][0]; let c = at[1] + ways[w][1]; if from[r][c] == -1 { from[r][c] = (w + 2) % 4; list.push([r, c]); } }
    }
    ()
}

/* ---- Moving ---- */

fn turn_to(way) { this.face = [180.0, 90.0, 0.0, -90.0][way]; }

// One step, or a push when there's a crate in the way
fn step(way) {
    this.finish_act();
    if this.won > 0 { return false; }
    this.turn_to(way);
    let d = dirs()[way]; let r = this.you[0] + d[0]; let c = this.you[1] + d[1];
    if this.crate_at(r, c) >= 0 { return this.push(r, c, way); }
    if !this.is_open(r, c) { this.bump = [way, 0.16]; sound("no"); return true; }
    this.you = [r, c];
    sound("step");
    true
}

fn push(r, c, way) {
    let before = this.crates;
    let got = push_crate(this.rows, before, [r, c], way);
    this.turn_to(way);
    if got == () { this.bump = [way, 0.16]; sound("no"); return true; }
    this.past.push([before, this.you, if got.rows == this.rows { () } else { this.rows }]);
    let right = this.way != () && this.way.len() > 0 && this.way[0] == [r, c, way];
    this.rows = got.rows;
    this.crates = [];
    for k in got.crates { if k.len() < 4 { this.made += 1; k.push(this.made); } this.crates.push(k); }
    this.you = [r, c];
    this.pushes += 1;
    this.shown = false; this.asked = false;
    if right { let rest = this.way; rest.remove(0); this.way = rest; this.good = this.past.len(); } else { let was = this.lost; this.unsure_yet(); if was { this.lost = true; this.known = true; this.seek = -2; } }
    // (Kept at once, so leaving before the end card doesn't lose it)
    if crates_home(this.rows, this.crates) { this.keep_win(); }
    // What to show while it happens
    let long = 1;
    for m in got.moves { long = max(long, m[1].len()); }
    this.act = #{ before: before, moves: got.moves, fell: got.fell, split: got.split, t: 0.0, long: 0.13 + (long - 1) * 0.07, way: way };
    sound(if long > 1 { "slide" } else { "push" });
    true
}

// Whatever was still moving is there now
fn finish_act() {
    if this.act == () { return; }
    let act = this.act;
    this.act = ();
    for f in act.fell { this.pop(f[1], "splash", "fill"); }
    if act.split != () { this.pop(act.split[1], "twin", "split"); this.pop(act.split[2], "twin2", "split"); }
    for k in this.crates {
        if this.letter(k[0], k[1]) == "x" && !act.before.some(|b| b[3] == k[3] && b[0] == k[0] && b[1] == k[1]) { this.pop([k[0], k[1]], "gold", "bed"); }
    }
    if k_touch(this.crates) > k_touch(act.before) { sound("stick"); }
    if this.won == 0 && crates_home(this.rows, this.crates) {
        this.won = this.stars_now();
        this.wait = 0.9;
        this.walk = []; this.then = ();
    }
}
fn k_touch(crates) { let n = 0; for a in crates { if a[2] == "sticky" { for b in crates { if b[2] == "sticky" && abs(a[0] - b[0]) + abs(a[1] - b[1]) == 1 { n += 1; } } } } n }
fn pop(at, color, name) { sound(name); this.look_at_it(); let p = on_screen(at[1], 0.6, at[0]); if p != () { burst(p.x, p.y, color, 12); } }

fn stars_now() { let used = this.pushes + this.hints; if used <= this.least + max(this.least / 8, 1) { 3 } else if used <= this.least * 3 / 2 + 2 { 2 } else { 1 } }
fn keep_win() {
    let i = this.trek.level - 1;
    while this.best.len() <= i { this.best.push(0); }
    if this.best[i] == 0 || this.pushes < this.best[i] { this.best[i] = this.pushes; }
    this.trek_won(this.stars_now());
}
fn finish_level() {
    this.trek.screen = "end";
    sound("win");
    if this.trek.level == trek_last() { this.tell("end"); }
}

// The rows as they were before a push (only pushes that changed them kept them)
fn rows_at(i) { for j in i..this.past.len() { if this.past[j][2] != () { return this.past[j][2]; } } this.rows }
fn go_back_to(i) {
    if i < 0 || i >= this.past.len() { return false; }
    let rows = this.rows_at(i); let was = this.past[i];
    this.rows = rows; this.crates = was[0]; this.you = was[1]; this.pushes = i;
    this.past.truncate(i);
    this.good = min(this.good, i);
    this.settle();
    sound("back");
    true
}

/* ---- Whether it can still come right ---- */
// Looked into a little at a time while the player thinks. When there's no way home, it looks back for the last push before
// which there was one.

fn find_out() {
    if this.trek.screen != "play" || this.won > 0 { return; }
    let much = if this.asked { 120 } else { 16 };
    if !this.known {
        let got = crates_way(this.rows, this.crates, this.you, much);
        if got == "looking" { return; }
        this.known = true;
        if got == "never" { this.lost = true; this.asked = false; this.seek = this.past.len() - 1; sound("oh"); }
        else if got != "unsure" { this.way = got; this.good = this.past.len(); }
        else if this.asked { this.asked = false; this.say("That's a tricky one. Try a push!"); }
    }
    if this.lost && this.seek == -2 { this.seek = max(this.past.len() - 1, 0); }
    if this.lost && this.seek >= 0 {
        if this.seek <= this.good { this.seek = -1; }
        else {
            let was = this.past[this.seek];
            let got = crates_way(this.rows_at(this.seek), was[0], was[1], much * 2);
            if got == "never" { this.seek -= 1; } else if got != "looking" { this.good = this.seek; this.seek = -1; }
        }
    }
    if this.asked && this.way != () && this.way.len() > 0 { this.asked = false; this.shown = true; this.hints += 1; sound("idea"); }
}
fn say(words) { this.says = words; this.says_time = 2.2; }

fn hint() {
    if this.won > 0 { return false; }
    this.finish_act();
    if this.lost { return this.back_to_good(); }
    // (A second press makes the push)
    if this.shown { let p = this.way[0]; this.shove(p[0], p[1], p[2], 1); return true; }
    this.asked = true;
    this.find_out();
    true
}
fn back_to_good() { if this.lost && this.seek < 0 { this.go_back_to(this.good) } else { false } }

// Walks around behind a crate and pushes it, so many squares
fn shove(r, c, way, times) {
    let d = dirs()[way];
    let from = [r - d[0], c - d[1]];
    let route = this.route(from);
    if route == () { sound("no"); this.say("There's no way to get behind it."); return; }
    this.walk = route; this.pace = 0.0;
    this.then = [way, times];
    if route.len() == 0 { this.walk_on(0.0); }
}
fn walk_on(seconds) {
    if this.walk.len() > 0 {
        this.pace += seconds;
        while this.pace > 0.075 && this.walk.len() > 0 {
            this.pace -= 0.075;
            let to = this.walk.remove(0);
            for w in 0..4 { let d = dirs()[w]; if this.you[0] + d[0] == to[0] && this.you[1] + d[1] == to[1] { this.turn_to(w); } }
            this.you = to;
            if this.walk.len() % 2 == 0 { sound("step"); }
        }
    }
    if this.walk.len() == 0 && this.then != () && this.act == () && this.won == 0 {
        let t = this.then;
        this.then = if t[1] > 1 { [t[0], t[1] - 1] } else { () };
        let d = dirs()[t[0]];
        let before = this.pushes;
        if this.crate_at(this.you[0] + d[0], this.you[1] + d[1]) >= 0 { this.push(this.you[0] + d[0], this.you[1] + d[1], t[0]); }
        if this.pushes == before { this.then = (); }
    }
}

fn on_frame(seconds) {
    this.time += seconds;
    if demo() { if this.demo_trek(seconds, 14, this.trek.screen == "end") { return true; } if this.trek.screen == "play" { this.demo_push(seconds); } }
    if this.trek.screen == "map" { return true; }
    if this.talk_frame(seconds) { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    if this.bump != () { this.bump[1] -= seconds; if this.bump[1] <= 0.0 { this.bump = (); } }
    if this.act != () { this.act.t += seconds; if this.act.t >= this.act.long { this.finish_act(); } }
    if this.trek.screen == "end" { return true; }
    if this.won > 0 { if this.act == () { this.wait -= seconds; if this.wait <= 0.0 { this.finish_level(); } } return true; }
    this.walk_on(seconds);
    // A key that's held goes on stepping
    let way = -1;
    for w in 0..4 { if held(["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft"][w]) { way = w; } }
    if way < 0 { this.held = 0.0; } else { this.held += seconds; if this.held > 0.34 && this.act == () { this.held -= 0.11; this.step(way); } }
    if this.act == () { this.find_out(); }
    true
}

/* ---- A demo ---- */

// Makes the pushes of the way home, showing where a crate goes before the first push of each run
fn demo_push(seconds) {
    if this.auto.setup != this.setup { this.auto.setup = this.setup; this.auto.rest = -1.0; this.auto.last = (); }
    if this.won > 0 || this.act != () || this.walk.len() > 0 { this.auto.rest = max(this.auto.rest, 0.0); return; }
    if this.way == () || this.way.len() == 0 { this.asked = !this.known; if this.known { this.auto.rest += seconds; if this.auto.rest > 3.0 { this.begin(this.trek.level + 1); this.trek.level += 1; } } return; }
    this.auto.rest += seconds;
    let p = this.way[0]; let d = dirs()[p[2]]; let same = this.auto.last == [p[0], p[1], p[2]];
    if !same { this.shown = true; }
    if this.auto.rest > if same { 0.04 } else { 0.9 } { this.auto.last = [p[0] + d[0], p[1] + d[1], p[2]]; this.auto.rest = 0.0; this.shown = false; this.shove(p[0], p[1], p[2], 1); }
}

/* ---- What the player does ---- */

fn begin(n) {
    this.load(n);
    if n > trek_last() { this.tell("wild"); }
    else { if n % 10 == 1 && n > 1 { this.tell("land" + this.land); } this.tell("level" + n); }
}

fn spots() {
    let h = view_height();
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }];
    if this.won > 0 { return all; }
    all.push(#{ id: "undo", x: 0.05, y: h - 0.17, w: 0.27, h: 0.14, label: "Take back a push", off: this.past.len() == 0 });
    all.push(#{ id: "again", x: 0.365, y: h - 0.17, w: 0.27, h: 0.14, label: "Start the level again" });
    all.push(#{ id: "hint", x: 0.68, y: h - 0.17, w: 0.27, h: 0.14, label: if this.shown { "Make the push that's shown" } else { "Show a good push" } });
    if this.too_big() { all.push(#{ id: "view", x: 0.85, y: 0.14, w: 0.12, h: 0.12, label: if this.far { "Come closer" } else { "See the whole board" } }); }
    if this.lost && this.seek < 0 { all.push(#{ id: "good", x: 0.14, y: h - 0.29, w: 0.72, h: 0.105, label: "Go back to when it could be done" }); }
    all
}

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.trek.screen != "play" { return this.trek_spot(id); }
    switch id {
        "again" => { return if this.again() { "keep" } else { false }; }
        "map" => { this.finish_act(); this.walk = []; this.then = (); return this.trek_spot(id); }
        "undo" => { return if this.undo_one() { "keep" } else { false }; }
        "hint" => { return if this.hint() { "keep" } else { false }; }
        "good" => { return if this.back_to_good() { "keep" } else { false }; }
        "view" => { this.far = !this.far; sound("tap"); }
        _ => { return false; }
    }
    "keep"
}
fn undo_one() { this.finish_act(); if this.won > 0 { return false; } this.go_back_to(this.past.len() - 1) }
fn again() {
    this.finish_act();
    if this.won > 0 { return false; }
    if this.past.len() > 0 { return this.go_back_to(0); }
    false
}

// The square, or the crate, under a finger: the one whose middle is closest
fn square_at(x, y) {
    this.look_at_it();
    let best = (); let least = 0.075;
    for k in this.crates { let p = on_screen(k[1], 0.35, k[0]); if p != () { let d = distance(p.x, p.y, x, y); if d < least { least = d; best = [k[0], k[1], true]; } } }
    // (A crate stands up in front of the square behind it, so it counts for a little more)
    least -= 0.012;
    for r in 0..this.rows.len() { for c in 0..this.rows[r].len() { if !".,x~o".contains(this.letter(r, c)) || this.crate_at(r, c) >= 0 { continue; } let p = on_screen(c, 0.0, r); if p == () { continue; } let d = distance(p.x, p.y, x, y); if d < least { least = d; best = [r, c, false]; } } }
    best
}
fn square_size() { this.look_at_it(); let a = on_screen(this.you[1], 0.0, this.you[0]); let b = on_screen(this.you[1] + 1, 0.0, this.you[0]); if a == () || b == () { 0.1 } else { max(abs(b.x - a.x), 0.03) } }

fn on_press(x, y) {
    if this.trek.screen != "play" || this.talking() || this.won > 0 { return false; }
    this.finish_act();
    if this.won > 0 { return true; }
    let at = this.square_at(x, y);
    if at == () { return false; }
    this.grab = [at[0], at[1], at[2], x, y, x, y];
    true
}
fn on_move(x, y) { if this.grab == () { return false; } let g = this.grab; g[5] = x; g[6] = y; this.grab = g; true }
// Which way a finger slid, and how many squares, or () for a tap
fn slid() {
    let g = this.grab;
    let dx = g[5] - g[3]; let dy = g[6] - g[4];
    if max(abs(dx), abs(dy)) < 0.035 { return (); }
    let way = if abs(dx) > abs(dy) { if dx > 0 { 1 } else { 3 } } else if dy > 0 { 2 } else { 0 };
    [way, limit((max(abs(dx), abs(dy)) / this.square_size()).round().to_int(), 1, 12)]
}
fn on_release(x, y) {
    if this.grab == () { return false; }
    this.on_move(x, y);
    let g = this.grab; let slid = this.slid();
    this.grab = ();
    this.walk = []; this.then = ();
    if g[2] {
        if slid != () { this.shove(g[0], g[1], slid[0], slid[1]); return true; }
        // A tap on the crate right in front pushes it
        for w in 0..4 { let d = dirs()[w]; if this.you[0] + d[0] == g[0] && this.you[1] + d[1] == g[1] { return this.push(g[0], g[1], w); } }
        this.say("Slide a finger over it to push.");
        return true;
    }
    let route = this.route([g[0], g[1]]);
    if route == () { sound("no"); this.say(if this.letter(g[0], g[1]) == "o" { "Push a crate in to fill the hole." } else { "There's no way there yet." }); return true; }
    this.walk = route; this.pace = 0.08;
    true
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    let act = key == " " || key == "Enter";
    if this.trek.screen != "play" { return this.trek_key(if key == "z" { "r" } else { key }); }
    if this.talking() { return false; }
    if key_way(key) >= 0 { this.walk = []; this.then = (); this.held = 0.0; return this.step(key_way(key)); }
    switch key {
        "z" | "Backspace" => this.on_spot("undo"),
        "r" => this.on_spot("again"),
        "h" => this.on_spot("hint"),
        "b" => this.on_spot("good"),
        "m" => this.on_spot("map"),
        "v" => if this.too_big() { this.on_spot("view") } else { false },
        _ => if act { this.on_spot(if this.lost { "good" } else { "hint" }) } else { false }
    }
}

/* ---- What's said ---- */

fn status() {
    if this.trek.screen == "map" { return ""; }
    let home = 0; let beds = this.beds();
    for b in beds { if this.crate_at(b[0], b[1]) >= 0 { home += 1; } }
    this.trek_name() + ", " + this.name + ". " + home + " of " + beds.len() + " beds full. Pushes: " + this.pushes + if this.lost { ". It can't be done from here" } else { "" }
}
fn finished() { false }
fn share() {
    if this.trek.level <= this.best.len() && this.best[this.trek.level - 1] > 0 { "I tidied " + this.name + " in " + this.best[this.trek.level - 1] + " pushes in Goo Pusher!" } else { counted(this.trek_total(), "star") + " in Goo Pusher!" }
}

/* ---- Drawing ---- */

// How many squares fit across, from close by
fn across() { limit(max(this.wide() - 0.4, this.rows.len() * 0.76), 6.4, 9.6) }
fn whole() { max(this.wide() - 0.4, this.rows.len() * 0.76) }
fn too_big() { this.whole() > 9.7 }
fn look_at_it() {
    let across = if this.far { this.whole() } else { this.across() };
    let mid = (this.wide() - 1) / 2.0; let deep = (this.rows.len() - 1) / 2.0;
    let x = mid; let z = deep;
    if this.too_big() && !this.far {
        // It comes along with the player, but stays over the board
        let side = max(this.wide() / 2.0 - across / 2.0 + 0.2, 0.0); let end = max(this.rows.len() / 2.0 - across * 0.6, 0.0);
        x = glide("cam x", limit(this.you[1] * 1.0, mid - side, mid + side)); z = glide("cam z", limit(this.you[0] * 1.0, deep - end, deep + end + 1.3));
    }
    let far = glide("cam far", across) * 1.72;
    camera(x, far * 0.81, z + 0.3 + far * 0.6, x, 0, z + 0.3, 34);
}

fn draw() {
    if this.on_map() { this.draw_map(); this.draw_talk(); return; }
    let look = content("lands")[this.land];
    this.look_at_it();
    sky(look.sky[0], look.sky[1]);
    haze(look.sky[1], 40, 90);
    sunlight(look.sun[0], look.sun[1], look.sun[2], look.sun[3]);
    // (The yard is made anew for each level, and when a hole is filled)
    let filled = 0; for row in this.rows { filled += row.split(",").len() - 1; }
    if model("yard", this.setup * 50 + filled) { this.draw_yard(look); end_model(); }
    solid_model("yard", #{ x: 0, y: 0, z: 0 });
    this.draw_beds();
    this.draw_crates();
    this.draw_you();
    this.draw_arrow();
    this.draw_words();
    this.draw_talk();
}

fn draw_yard(look) {
    let deep = this.rows.len(); let wide = this.wide();
    solid_block(#{ x: wide / 2.0, y: -0.62, z: deep / 2.0, w: 80, h: 1, d: 80, color: look.ground, look: look.ground_look });
    for r in 0..deep { for c in 0..wide {
        let letter = this.letter(r, c);
        let k = r * 17 + c * 5 + this.trek.level * 3;
        switch letter {
            "#" | " " | "^" => {
                let near = false;
                for y in -1..=1 { for x in -1..=1 { if !"# ".contains(this.letter(r + y, c + x)) { near = true; } } }
                if letter == "^" {
                    solid_block(#{ x: c, y: -0.06, z: r, w: 1, h: 0.2, d: 1, color: look.edge });
                    solid_block(#{ x: c, y: 0.4, z: r, w: 0.68, h: 0.9, d: 0.68, turn: 45, round: 0.02, color: "gold" });
                    solid_block(#{ x: c, y: 0.62, z: r, w: 0.7, h: 0.12, d: 0.7, turn: 45, round: 0.02, color: "light" });
                    solid_block(#{ x: c, y: 0.28, z: r, w: 0.7, h: 0.12, d: 0.7, turn: 45, round: 0.02, color: "light" });
                } else if near {
                    let h = 0.56 + luck(k) * 0.12;
                    solid_block(#{ x: c, y: h / 2.0 - 0.1, z: r, w: 1.0, h: h, d: 1.0, round: 0.13, color: look.wall[(r + c) % 2], look: look.wall_look });
                    wall_top(this.land, c, h - 0.1, r, k);
                } else if luck(k + 3) > 0.55 { stand(this.land, c, -0.12, r, 0.5 + luck(k) * 0.2, k, look); }
            }
            "o" => {
                solid_block(#{ x: c, y: -0.6, z: r, w: 1, h: 0.5, d: 1, color: "#1f2a55" });
                for e in [[0.0, -0.47, 1.0, 0.08], [0.0, 0.47, 1.0, 0.08], [-0.47, 0.0, 0.08, 1.0], [0.47, 0.0, 0.08, 1.0]] { solid_block(#{ x: c + e[0], y: -0.02, z: r + e[1], w: e[2], h: 0.1, d: e[3], round: 0.02, color: look.edge }); }
                solid_block(#{ x: c, y: -0.13, z: r, w: 0.88, h: 0.06, d: 0.88, color: "#24407f", look: "water" });
            }
            "~" => { solid_block(#{ x: c, y: -0.1, z: r, w: 1.0, h: 0.2, d: 1.0, color: if (r + c) % 2 == 0 { "#c9f1ff" } else { "#b2e6fb" } }); solid_block(#{ x: c - 0.12, y: 0.002, z: r - 0.1, w: 0.42, h: 0.006, d: 0.05, turn: 45, color: "light" }); solid_block(#{ x: c + 0.12, y: 0.002, z: r + 0.12, w: 0.26, h: 0.006, d: 0.04, turn: 45, color: "light" }); }
            "," => { solid_block(#{ x: c, y: -0.1, z: r, w: 1.0, h: 0.18, d: 1.0, color: look.floor[(r + c) % 2] }); solid_block(#{ x: c, y: -0.05, z: r, w: 0.8, h: 0.12, d: 0.8, round: 0.05, color: "plain", look: "jelly" }); }
            _ => solid_block(#{ x: c, y: -0.1, z: r, w: 0.98, h: 0.2, d: 0.98, round: 0.04, color: look.floor[(r + c) % 2] })
        }
    } }
    // What grows around it
    for i in 0..46 {
        let a = i * 2.39996; let r = 0.8 + luck(i * 3 + this.trek.level) * 5.0;
        let x = wide / 2.0 - 0.5 + sin(a) * (wide / 2.0 + r); let z = deep / 2.0 - 0.5 + cos(a) * (deep / 2.0 + r);
        if x > -1.1 && x < wide + 0.1 && z > -1.1 && z < deep + 0.1 { continue; }
        stand(this.land, x, -0.12, z, 0.55 + luck(i + this.trek.level) * 0.35, i * 5 + 1 + this.trek.level, look);
    }
}
fn wall_top(land, x, y, z, k) {
    if luck(k + 9) < 0.62 { return; }
    switch land {
        0 => for i in 0..2 { let a = luck(k + i) * 0.5 - 0.25; let b = luck(k + i + 5) * 0.5 - 0.25; solid_ball(#{ x: x + a, y: y + 0.03, z: z + b, size: 0.16, color: ["#ffffff", "#ffd23f", "#ff8fb8"][(k + i) % 3] }); },
        1 => solid_can(#{ x: x, y: y + 0.08, z: z, w: 0.42, h: 0.2, round: 0.06, color: "#ffd9a0", look: "stone" }),
        2 => solid_ball(#{ x: x, y: y, z: z, w: 0.7, h: 0.3, d: 0.6, color: "#ffffff" }),
        _ => solid_can(#{ x: x, y: y + 0.16, z: z, w: 0.22, h: 0.42, top: 0.1, sides: 6, roll: luck(k) * 30 - 15, color: ["#c05ae8", "#5fd0ff", "#ff6fb0"][k % 3], look: "glow" })
    }
}
fn stand(land, x, y, z, size, k, look) {
    let l = luck(k);
    switch land {
        0 => if k % 4 == 0 { grow_toadstool(x, y, z, 0.9 * size, "#ff5f6d"); } else { solid_tree(#{ x: x, y: y, z: z, w: 1.7 * size, h: (1.8 + l) * size, color: if k % 3 == 0 { "#8fcf4a" } else { look.leaf }, trunk: "#8a5a3c", seed: k }); },
        1 => if k % 3 == 0 { for i in 0..2 { solid_can(#{ x: x, y: y + 0.28 * size + i * 0.55 * size, z: z, w: (0.8 - i * 0.04) * size, h: 0.56 * size, round: 0.05, turn: i * 25.0, color: look.post, look: "stone" }); } } else { grow_cactus(x, y, z, size, (1.1 + l) * size, look.leaf, k); },
        2 => if k % 4 == 0 { grow_crystals(x, y, z, 1.1, "#a8dcff", "jelly"); } else { solid_tree(#{ x: x, y: y, z: z, w: 1.5 * size, h: (2.0 + l) * size, color: look.leaf, trunk: "#7a5a4c", seed: k, kind: "pine" }); },
        _ => if k % 2 == 0 { grow_crystals(x, y, z, 1.2, ["#c05ae8", "#5fd0ff", "#ff6fb0"][k % 3], "glow"); } else { grow_glowcap(x, y, z, 1.4 * size, (1.3 + l * 0.6) * size, (l - 0.5) * 0.5, "#6a4f8f", look.leaf, "jelly"); }
    }
}

fn draw_beds() {
    let glow = 0.75 + wave(1.2, 0) * 0.25;
    for b in this.beds() {
        let full = this.crate_at(b[0], b[1]) >= 0;
        // A round cushion in a glowing ring
        solid_can(#{ x: b[1], y: 0.02, z: b[0], w: 0.9, h: 0.07, round: 0.03, color: mix("gold", "#ffffff", if full { 0.5 } else { glow * 0.35 }), look: "glow" });
        solid_can(#{ x: b[1], y: 0.05, z: b[0], w: 0.68, h: 0.06, round: 0.03, color: "#ff7fae" });
        solid_can(#{ x: b[1], y: 0.085, z: b[0], w: 0.3, h: 0.02, color: "#ffc2d8" });
    }
}

// Where each crate is seen now: [row, column, kind, number, how far it has sunk]
fn crates_now() {
    let act = this.act;
    if act == () { let all = []; for k in this.crates { all.push([k[0] * 1.0, k[1] * 1.0, k[2], k[3], 0.0]); } return all; }
    let all = [];
    let t = limit(act.t / act.long, 0.0, 1.0);
    for i in 0..act.before.len() {
        let k = act.before[i];
        let r = k[0] * 1.0; let c = k[1] * 1.0;
        for m in act.moves { if m[0] == i {
            // (All go at the same pace, so shorter ways are done sooner)
            let far = m[1].len(); let most = 1; for o in act.moves { most = max(most, o[1].len()); }
            let on = min(t * most, far * 1.0); let n = min(on.to_int(), far - 1);
            let a = if n == 0 { [k[0], k[1]] } else { m[1][n - 1] }; let b = m[1][n];
            r = a[0] + (b[0] - a[0]) * (on - n); c = a[1] + (b[1] - a[1]) * (on - n);
        } }
        all.push([r, c, k[2], k[3], 0.0]);
    }
    all
}
fn draw_crates() {
    let all = this.crates_now();
    let done = this.won > 0;
    for k in all {
        let r = k[0]; let c = k[1];
        let home = this.act == () && this.letter(k[0].to_int(), k[1].to_int()) == "x";
        let y = if home { 0.08 + if done { abs(wave(3.0, k[3])) * 0.18 } else { 0.0 } } else { 0.0 };
        let mood = if done { "joy" } else if home { "asleep" } else if this.lost { "worried" } else { "sleepy" };
        let grabbed = this.grab != () && this.grab[2] && this.grab[0] == k[0] && this.grab[1] == k[1];
        if grabbed { y += 0.06; mood = "surprised"; }
        switch k[2] {
            "plain" => {
                solid_block(#{ x: c, y: y + 0.37, z: r, w: 0.84, h: 0.72, d: 0.84, round: 0.17, color: "plain", look: "jelly" });
                for e in [0.14, 0.6] { solid_block(#{ x: c, y: y + e, z: r, w: 0.87, h: 0.09, d: 0.87, round: 0.04, color: "#ffc48a" }); }
                face(c, y + 0.4, r + 0.42, 0.17, 0.085, mood, k[3], "plain");
            }
            "slick" => {
                solid_can(#{ x: c, y: y + 0.27, z: r, w: 0.88, h: 0.52, round: 0.2, color: "slick", look: "jelly" });
                solid_can(#{ x: c, y: y + 0.535, z: r, w: 0.56, h: 0.03, round: 0.01, color: "light" });
                solid_can(#{ x: c, y: y + 0.545, z: r, w: 0.4, h: 0.03, round: 0.01, color: "slick" });
                solid_can(#{ x: c, y: y + 0.06, z: r, w: 0.92, h: 0.06, round: 0.03, color: "#d8f3ff" });
                face(c, y + 0.31, r + 0.43, 0.15, 0.08, mood, k[3], "slick");
            }
            "sticky" => {
                solid_block(#{ x: c, y: y + 0.36, z: r, w: 0.86, h: 0.7, d: 0.86, round: 0.24, color: "sticky", look: "jelly" });
                for i in 0..5 { let a = i * 1.0 + 1.15; solid_ball(#{ x: c + sin(a) * 0.4, y: y + 0.52 - (i % 3) * 0.12, z: r + cos(a) * 0.4, w: 0.24, h: 0.36, d: 0.24, color: "#cf7ff5", look: "jelly" }); }
                solid_ball(#{ x: c, y: y + 0.72, z: r, w: 0.46, h: 0.16, color: "#cf7ff5", look: "jelly" });
                face(c, y + 0.38, r + 0.44, 0.17, 0.085, mood, k[3], "sticky");
            }
            "twin" => {
                for s in [-1, 1] { solid_block(#{ x: c + s * 0.215, y: y + 0.36, z: r, w: 0.41, h: 0.7, d: 0.84, round: 0.12, color: if s < 0 { "twin" } else { "twin2" }, look: "jelly" }); }
                for s in [-1, 1] { face(c + s * 0.215, y + 0.42, r + 0.42, 0.0, 0.1, mood, k[3] + s, if s < 0 { "twin" } else { "twin2" }); }
            }
            _ => {
                let color = if k[3] % 2 == 0 { "twin" } else { "twin2" };
                solid_block(#{ x: c, y: y + 0.27, z: r, w: 0.58, h: 0.52, d: 0.6, round: 0.14, color: color, look: "jelly" });
                face(c, y + 0.3, r + 0.3, 0.0, 0.1, mood, k[3], color);
            }
        }
    }
    // Sticky ones that touch hold on to each other
    for i in 0..all.len() { for j in i + 1..all.len() { let a = all[i]; let b = all[j]; if a[2] == "sticky" && b[2] == "sticky" && abs(abs(a[0] - b[0]) + abs(a[1] - b[1]) - 1.0) < 0.05 && min(abs(a[0] - b[0]), abs(a[1] - b[1])) < 0.05 { solid_ball(#{ x: (a[1] + b[1]) / 2.0, y: 0.4, z: (a[0] + b[0]) / 2.0, w: 0.42, h: 0.42, d: 0.42, color: "#cf7ff5", look: "jelly" }); } } }
}

// The face on the front of a crate: two eyes so far to each side, or one in the middle. Asleep, they're closed.
fn face(x, y, z, apart, size, mood, k, lid) {
    let shut = mood == "asleep" || (mood == "sleepy" && wave(0.35, k * 1.3) > 0.93);
    for s in if apart > 0.0 { [-1, 1] } else { [0] } {
        let at = x + s * apart;
        if shut || mood == "joy" {
            // A curved line, down for sleep and up for joy
            let up = if mood == "joy" { -1.0 } else { 1.0 };
            for i in -2..=2 { solid_ball(#{ x: at + i * size * 0.42, y: y + (i * i - 2) * size * 0.13 * up, z: z + 0.01, size: size * 0.55, color: "ink" }); }
            continue;
        }
        let wide = if mood == "surprised" { 1.25 } else { 1.0 };
        solid_ball(#{ x: at, y: y, z: z, w: size * 1.9 * wide, h: size * 2.1 * wide, d: size * 0.9, color: "light" });
        solid_ball(#{ x: at, y: y - size * 0.2, z: z + size * 0.32, w: size * 1.0, h: size * 1.15, d: size * 0.5, color: "ink" });
        solid_ball(#{ x: at + size * 0.2, y: y + size * 0.12, z: z + size * 0.55, size: size * 0.32, color: "light" });
        // Heavy lids, or a worried brow
        if mood == "sleepy" { solid_block(#{ x: at, y: y + size * 0.72, z: z + size * 0.25, w: size * 2.1, h: size * 1.0, d: size * 0.9, round: size * 0.35, color: mix(lid, "ink", 0.12) }); }
        if mood == "worried" { solid_block(#{ x: at, y: y + size * 1.35, z: z + size * 0.2, w: size * 1.8, h: size * 0.4, d: size * 0.4, round: size * 0.18, roll: s * -18, color: "ink" }); }
    }
    let low = y - size * 1.7;
    if mood == "worried" || mood == "surprised" { solid_ball(#{ x: x, y: low, z: z + 0.01, w: size * 0.8, h: size * (if mood == "surprised" { 1.0 } else { 0.5 }), d: size * 0.4, color: "ink" }); }
    else if apart > 0.0 { for i in -1..=1 { solid_ball(#{ x: x + i * size * 0.4, y: low + i * i * size * 0.14, z: z + 0.01, size: size * 0.42, color: "ink" }); } }
}

fn draw_you() {
    let r = this.you[0] * 1.0; let c = this.you[1] * 1.0;
    if this.act != () { let t = min(this.act.t / 0.13, 1.0); let d = dirs()[this.act.way]; r -= d[0] * (1.0 - t); c -= d[1] * (1.0 - t); glide_from("you r", r); glide_from("you c", c); }
    else { r = glide("you r", r); c = glide("you c", c); }
    if this.bump != () { let d = dirs()[this.bump[0]]; let much = sin(this.bump[1] / 0.16 * 3.14159) * 0.13; r += d[0] * much; c += d[1] * much; }
    solid_goo(#{ name: "you", x: c, y: 0.0, z: r, size: 0.8, color: "hero", turn: glide("you turn", this.face), mood: if this.won > 0 { "joy" } else if this.lost { "worried" } else { "happy" }, wears: ["scarf"] });
}

// The push that's shown, or the one a finger is about to make
fn draw_arrow() {
    let at = ();
    if this.grab != () && this.grab[2] { let s = this.slid(); if s != () { at = [this.grab[0], this.grab[1], s[0]]; } }
    else if this.shown && this.act == () && this.walk.len() == 0 { at = this.way[0]; }
    if at == () { return; }
    let d = dirs()[at[2]];
    let on = 0.12 + wave(2.0, 0) * 0.08;
    for i in 0..2 {
        let r = at[0] + d[0] * (0.86 + i * 0.4 + on); let c = at[1] + d[1] * (0.86 + i * 0.4 + on);
        for n in -3..=3 { let back = abs(n) * 0.075; solid_ball(#{ x: c - d[1] * back + d[0] * n * 0.085, y: 0.85, z: r - d[0] * back + d[1] * n * 0.085, size: 0.17, color: "gold", look: "glow" }); }
    }
    solid_can(#{ x: at[1], y: 0.03, z: at[0], w: 1.12, h: 0.05, color: "light", look: "glow" });
}

fn draw_words() {
    let h = view_height();
    if this.trek.screen == "end" { if !this.talking() { this.draw_end(); } return; }
    if this.talking() { return; }
    badge(this.trek_name(), 0.18, 0.03, 0.27);
    let used = this.pushes + this.hints;
    badge("Pushes " + used, 0.47, 0.03, 0.27);
    star_badge(if used < this.least + max(this.least / 8, 1) { 3 } else if used < this.least * 3 / 2 + 2 { 2 } else { 1 }, 0.76, 0.03, 0.21);
    for s in this.spots() {
        switch s.id {
            "map" => draw_map_button(s),
            "view" => { rect(s.x, s.y, s.w, s.h, s.w * 0.36, if this.far { paint("button") } else { paint("shade") }); ring(s.x + 0.025, s.y + 0.025, 0.055, 0.055, 0.011, "light"); line(s.x + 0.074, s.y + 0.074, s.x + 0.094, s.y + 0.094, 0.014, "light"); }
            "undo" | "again" | "hint" => {
                let off = s.id != "hint" && this.past.len() == 0;
                rect(s.x, s.y, s.w, s.h, 0.05, if s.id == "hint" { paint("button") } else { paint("shade") });
                let ink = if off { fade("light", 0.4) } else { "light" };
                let x = s.x + s.w / 2.0; let y = s.y + 0.048;
                if s.id == "hint" { goo(#{ name: "nudge", x: x - 0.04, y: s.y + 0.008, size: 0.08, color: "nudge", mood: if this.asked { "surprised" } else { "happy" } }); } else { riddle_sign(s.id, x, y, ink); }
                text(if s.id == "undo" { "Undo" } else if s.id == "again" { "Again" } else if this.asked { "Looking" } else if this.shown { "Push it" } else { "Hint" }, s.x + s.w / 2.0, s.y + 0.111, 0.04, if off { fade("light", 0.5) } else { "light" });
            }
            "good" => { let n = this.past.len() - this.good; draw_button(s, if n == 1 { "Take back the last push" } else { "Go back " + n + " pushes" }, paint("good"), true); }
            _ => {}
        }
    }
    if this.lost && this.won == 0 { hint("The crates can't all get home from here", h - 0.36); }
    else if this.says_time > 0.0 { hint(this.says, h - 0.25); }
    else if this.trek.level == 1 && this.pushes == 0 && this.walk.len() == 0 { hint("Slide a finger over the crate to push it", h - 0.25); }
}
fn draw_end() {
    let says = "In " + this.pushes + (if this.pushes == 1 { " push" } else { " pushes" }) + if this.hints > 0 { " and " + this.hints + if this.hints == 1 { " hint." } else { " hints." } } else { "." };
    if this.won < 3 { let n = if this.won == 2 { this.least + max(this.least / 8, 1) } else { this.least * 3 / 2 + 2 }; says += " " + (if this.won == 2 { "Three" } else { "Two" }) + " stars take " + n + "."; }
    this.draw_trek_end(#{ title: ["Tucked in!", "Nicely done!", "Sweet dreams!"][this.won - 1], good: true, stars: this.won, goo: "hero", says: says });
}

fn draw_map() {
    let look = content("lands")[this.trek.page];
    let h = view_height();
    let sea = ["#2c8fd0", "#1fa9b8", "#2f76b8", "#4a2a8a"][this.trek.page];
    camera(12, 14.5, 25.5, 12, 0, 12.6, 43);
    sky(look.sky[0], look.sky[1]);
    haze(look.sky[1], 22, 50);
    sunlight(look.sun[0], look.sun[1], look.sun[2], max(look.sun[3], 0.75));
    let name = "map" + this.trek.page;
    if new_land(name, 1) { land(name, 1, #{ wide: 24, deep: 24, step: 0.25, base: -1.5, seed: this.trek.page * 5 + 4, ragged: 0.4, shore: #{ kind: "sand", over: "rough", to: 0.1 }, kinds: [#{ name: "rough", color: look.ground, cliff: look.edge, look: look.ground_look }, #{ name: "sand", color: "#f3dc9c", cliff: look.edge, look: "sand" }],
        parts: [#{ x: 12, z: 12, w: 14, d: 21, h: 0.5, soft: 0.3 }, #{ x: 15, z: 5, w: 6, d: 5, h: 1.4, soft: 0.8 }, #{ x: 8.5, z: 11, w: 5, d: 5, h: 1.1, soft: 0.8 }] }); }
    solid_land(name);
    solid_block(#{ x: 12, y: -3.1, z: 12, w: 200, h: 6, d: 200, color: sea, look: "water", flow: this.time * 0.5 });
    if model(name) {
        for i in 0..30 { let a = i * 2.4; let r = 2.6 + luck(i * 3 + this.trek.page) * 4.6; let x = 12.0 + sin(a) * r * 0.8; let z = 11.5 + cos(a) * r * 1.3; if land_high(name, x, z) > 0.25 { stand(this.trek.page, x, land_high(name, x, z) - 0.05, z, 0.5 + luck(i) * 0.25, i * 5 + 1, look); } }
        // A storehouse on the hill
        let y = land_high(name, 15.0, 5.6);
        solid_block(#{ x: 15, y: y + 0.6, z: 5.6, w: 2.4, h: 1.5, d: 1.8, round: 0.1, color: look.wall[0], look: look.wall_look });
        solid_can(#{ x: 15, y: y + 1.8, z: 5.6, w: 3.7, h: 1.1, top: 0.05, sides: 6, color: "plain" });
        solid_block(#{ x: 15, y: y + 0.4, z: 6.52, w: 0.8, h: 1.0, d: 0.1, round: 0.05, color: "#fff1d8" });
        end_model();
    }
    solid_model(name, #{ x: 0, y: 0, z: 0 });
    this.draw_trek();
}
