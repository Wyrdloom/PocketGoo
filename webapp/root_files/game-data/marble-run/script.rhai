// Marble Run. Pieces of track stand on the squares of a table, and goos roll along them as beads on a wire do: a slope speeds
// them up, a climb slows them down, and past an open end they fly.
//
// A piece is [kind, x, z, level, way, note, fixed]: which kind of `content.kinds`, its square, how high its lower end is in steps
// of half a square, which way it looks (0 away from the player, then clockwise), a bell's note, and 1 when a puzzle put it there.
// Each kind has one way or more through it (`ways_of`), made as a track around 0, 0, 0 that looks away from the player.
//
// Puzzles are written as if walking down the track, piece after piece, in the letters of `content.kinds`. The format is at `lay_chain`.

fn theme() { #{ button: "#2f6fe0", good: "#1f9a5a", star: "#ffc83d", path: "#fff0c8", shade: "#1d1b3ccc" } }

fn step_high() { 0.5 }
fn most_high() { 20 }
fn journey() { let pages = []; for l in content("lands") { pages.push(l.name); } #{ pages: pages, each: 8, called: "Puzzle", wild: "Extra track", more: "More tracks", daily: false, back: "Back" } }
fn trek_names(page) { let all = []; for l in content("land" + page) { all.push(l.name); } all }
fn slots() { 6 }
// How quickly a run goes by: a little slower than real, so there is time to watch
fn pace() { 0.62 }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), mode: "free", tables: ["", "", "", "", "", ""], at: 0, told: [], talk: [], said: 0, quiet: 0.0, note: "", note_time: 0.0,
        pieces: [], tray: (), tray_all: [], fix: [], rival: 0, wide: 9, deep: 9, land: 0, name: "", gems: [], count: 3, chosen: -1, last: -1, cur: [4, 4], shelf: 0, pick: 1, mark: 0,
        yaw: 0.6, tip: 0.72, zoom: 1.0, eye: [4.5, 1.0, 4.5], ride: false, who: 0, press: (), carry: (), pinch: (), run: (), time: 0.0, won: 0, tries: 0, code: "", moved: 0.0, misses: [], span: 8.0, open: (), open_for: [], box: (), box_for: 0, keys: false, waited: 0.0
    };
    game.show_home();
    game.tell("start");
    game
}

/* ---- Kinds of pieces ---- */

fn kind_named(letter) { "SfsdlrhotwjbncyxmuezaCTLP".index_of(letter) }
fn kind_name(k) { ["Start", "Straight", "Slope", "Drop", "Left", "Right", "Hill", "Loop", "Twister", "Swirl", "Jump", "Spring", "Bell", "Chimes", "Splitter", "Crossing", "Joiner", "Lift", "Wheel", "Booster", "See-saw", "Cup", "Tree", "Lamp", "Flag"][k] }
// How much lower it ends than it begins
fn drops(k) { [0, 0, 1, 3, 0, 0, 0, 0, 4, 3, 0, 0, 0, 1, 0, 0, 0, -4, 3, 0, 1, 0, 0, 0, 0][k] }
// How many levels it fills from its lower end up (or, for a lift, from where it's entered)
fn tall(k) { [2, 1, 2, 4, 1, 1, 2, 4, 5, 4, 2, 2, 2, 3, 1, 1, 1, 6, 5, 1, 3, 1, 4, 3, 3][k] }
// Its squares when it looks away from the player, from the one it's entered by
fn squares_of(k) { switch k { 6 | 7 | 18 | 20 => [[0, 0], [0, -1]], 8 | 9 => [[0, 0], [1, 0], [0, -1], [1, -1]], _ => [[0, 0]] } }
// Where the track goes on, as [x, z, way, levels up], for each way out
fn outs_of(k) {
    switch k {
        4 => [[-1, 0, 3, 0]], 5 => [[1, 0, 1, 0]], 6 | 7 | 8 | 9 | 18 | 20 => [[0, -2, 0, 0]], 10 => [[0, -3, 0, -1]], 11 => [[0, -3, 0, 0]], 14 => [[-1, 0, 3, 0], [1, 0, 1, 0]],
        17 => [[0, -1, 0, 4]], 21 | 22 | 23 | 24 => [], _ => [[0, -1, 0, 0]]
    }
}
fn paint_of(k) { ["#ffb52e", "#3fc1f0", "#ff7f6b", "#f0508f", "#8fd14a", "#8fd14a", "#ffd23f", "#a06be8", "#ff9a3c", "#6fd8e8", "#ff5f5f", "#ff6fc0", "#5f8ff0", "#58d0b0", "#c8e04a", "#7fa8ff", "#c8e04a", "#b48cff", "#ff8f4a", "#ff4f7f", "#4fd0a0", "#ffd84a", "#4fae5a", "#ffe07a", "#ff6f8f"][k] }

// Turned by a quarter so many times, clockwise from above
fn turned(x, z, d) { switch d { 0 => [x, z], 1 => [-z, x], 2 => [-x, -z], _ => [z, -x] } }

// The ways through a kind: its track's name, then the ends: [twice x, twice z, levels up, the way that looks out]
fn ways_of(k) {
    let back = [0, 1, 0, 2];
    let front = [0, -1, 0, 0];
    switch k {
        0 => [["w0", (), front]],
        2 | 13 => [["w2", [0, 1, 1, 2], front]],
        3 => [["w3", [0, 1, 3, 2], front]],
        4 => [["w4", back, [-1, 0, 0, 3]]],
        5 => [["w5", back, [1, 0, 0, 1]]],
        6 => [["w6", back, [0, -3, 0, 0]]],
        7 => [["w7", back, [0, -3, 0, 0]]],
        8 => [["w8", [0, 1, 4, 2], [0, -3, 0, 0]]],
        9 => [["w9", [0, 1, 3, 2], [0, -3, 0, 0]]],
        10 => [["w10", back, ()]],
        11 => [["w11", back, ()]],
        14 => [["w4", back, [-1, 0, 0, 3]], ["w5", back, [1, 0, 0, 1]]],
        15 => [["w1", back, front], ["w1b", [-1, 0, 0, 3], [1, 0, 0, 1]]],
        16 => [["w1", back, front], ["w16", [-1, 0, 0, 3], front], ["w16b", [1, 0, 0, 1], front]],
        17 => [["w17", back, [0, -1, 4, 0]]],
        18 => [["w18", [0, 1, 3, 2], [0, -3, 0, 0]]],
        20 => [["w20", [0, 1, 1, 2], [0, -3, 0, 0]]],
        21 => [["w21", back, ()], ["w21b", [1, 0, 0, 1], ()], ["w21c", [0, -1, 0, 0], ()], ["w21d", [-1, 0, 0, 3], ()]],
        22 | 23 | 24 => [],
        _ => [["w1", back, front]]
    }
}

// Lays every track there is, unless they're there
fn points(name, list) { if track(name) { for p in list { track_point(p[0], p[2], p[1]); } end_track(); } }
fn bend(cx, cz, from, by, n, sign_x) { let all = []; for i in 0..n + 1 { let a = (from + by * i / n) * 0.0174533; all.push([cx + sign_x * cos(a) * 0.5, cz + sin(a) * 0.5, 0.0]); } all }
fn lay_all() {
    if !track("w1") { return; }
    track_point(0, 0, 0.5); track_point(0, 0, -0.5); end_track();
    points("w0", [[0.0, 0.26, 0.24], [0.0, 0.05, 0.16], [0.0, -0.22, 0.04], [0.0, -0.5, 0.0]]);
    points("w1b", [[-0.5, 0.0, 0.0], [0.5, 0.0, 0.0]]);
    let slope = []; let steep = [];
    for i in 0..5 { let t = i / 4.0; slope.push([0.0, 0.5 - t, 0.5 * (0.5 + 0.5 * cos(t * 3.14159))]); }
    for i in 0..7 { let t = i / 6.0; steep.push([0.0, 0.5 - t, 1.5 * (0.5 + 0.5 * cos(t * 3.14159))]); }
    points("w2", slope); points("w3", steep);
    points("w4", bend(-0.5, 0.5, 0.0, -90.0, 4, 1.0));
    points("w5", bend(0.5, 0.5, 0.0, -90.0, 4, -1.0));
    points("w16", bend(-0.5, -0.5, 90.0, -90.0, 4, 1.0));
    points("w16b", bend(0.5, -0.5, 90.0, -90.0, 4, -1.0));
    let hill = [];
    for i in 0..11 { let t = i / 10.0; hill.push([0.0, 0.5 - t * 2.0, 0.25 - 0.25 * cos(t * 6.28318)]); }
    points("w6", hill);
    if track("w7") {
        track_point(0, 0, 0.5); track_point(-0.05, 0, 0.1);
        for i in 0..15 { let t = i / 14.0; let a = t * 6.28318; track_point(-0.17 + 0.34 * t, 0.62 - 0.62 * cos(a), -0.5 - 0.62 * sin(a), 0, cos(a), sin(a)); }
        track_point(0.05, 0, -1.1); track_point(0, 0, -1.5);
        end_track();
    }
    let twist = [[0.0, 0.5, 2.0], [0.0, 0.0, 1.94]];
    for i in 0..25 { let a = i / 24.0 * 12.56637; twist.push([0.5 - 0.5 * cos(a), -0.5 - 0.5 * sin(a), 1.86 - 1.72 * i / 24.0]); }
    twist.push([0.0, -1.0, 0.06]); twist.push([0.0, -1.5, 0.0]);
    points("w8", twist);
    let swirl = [[0.0, 0.5, 1.5], [-0.12, 0.05, 1.48]];
    for i in 0..41 { let t = i / 40.0; let a = t * 21.0; let r = 0.8 - 0.66 * t; swirl.push([0.5 - r * cos(a), -0.5 - r * sin(a), 1.44 - 0.42 * t * t - 0.12 * t]); }
    for p in [[0.5, -0.5, 0.62], [0.44, -0.66, 0.34], [0.22, -1.0, 0.14], [0.04, -1.3, 0.03], [0.0, -1.5, 0.0]] { swirl.push(p); }
    points("w9", swirl);
    points("w10", [[0.0, 0.5, 0.0], [0.0, 0.2, 0.02], [0.0, -0.08, 0.12], [0.0, -0.4, 0.33]]);
    points("w11", [[0.0, 0.5, 0.0], [0.0, 0.0, 0.0]]);
    if track("w17") {
        track_point(0, 0, 0.5); track_point(0, 0, 0.16); track_point(0, 0.1, 0.02, 0, 0.7, 0.7);
        for i in 0..4 { track_point(0, 0.3 + i * 0.5, 0, 0, 0, 1); }
        track_point(0, 1.93, -0.03, 0, 0.7, 0.7); track_point(0, 2.0, -0.18); track_point(0, 2, -0.5);
        end_track();
    }
    let wheel = [[0.0, 0.5, 1.5], [0.0, 0.0, 1.5]];
    for i in 0..7 { let a = i / 6.0 * 1.95; wheel.push([0.0, -0.5 - 0.72 * sin(a), 0.78 + 0.72 * cos(a)]); }
    wheel.push([0.0, -1.32, 0.2]); wheel.push([0.0, -1.5, 0.0]);
    // (It ends level, or it would leave the piece going down)
    wheel[wheel.len() - 2] = [0.0, -1.3, 0.12];
    points("w18", wheel);
    points("w20", [[0.0, 0.5, 0.5], [0.0, -0.3, 0.5], [0.0, -0.7, 0.42], [0.0, -1.3, 0.05], [0.0, -1.5, 0.0]]);
    points("w21", [[0.0, 0.5, 0.0], [0.0, 0.24, -0.03], [0.0, 0.02, -0.12]]);
    points("w21b", [[0.5, 0.0, 0.0], [0.24, 0.0, -0.03], [0.02, 0.0, -0.12]]);
    points("w21c", [[0.0, -0.5, 0.0], [0.0, -0.24, -0.03], [0.0, -0.02, -0.12]]);
    points("w21d", [[-0.5, 0.0, 0.0], [-0.24, 0.0, -0.03], [-0.02, 0.0, -0.12]]);
}

/* ---- Where pieces are ---- */

// Where the piece after an open end goes: the end is [x, z, way, level]
fn piece_at(k, end) { [k, end[0], end[1], end[3] - drops(k) + if k == 17 { -4 } else { 0 }, end[2], 0, 0] }
fn ends_of(p) { let all = []; for o in outs_of(p[0]) { let t = turned(o[0], o[1], p[4]); all.push([p[1] + t[0], p[2] + t[1], (p[4] + o[2]) % 4, p[3] + o[3]]); } all }
fn squares(p) { let all = []; for s in squares_of(p[0]) { let t = turned(s[0], s[1], p[4]); all.push([p[1] + t[0], p[2] + t[1]]); } all }

// Why a piece can't be there: "" when it can, "edge", "low", "high", or "busy"
fn trouble(p, list, but) {
    for s in squares(p) { if s[0] < 0 || s[1] < 0 || s[0] >= this.wide || s[1] >= this.deep { return "edge"; } }
    if p[3] < 0 { return "low"; }
    if p[3] + tall(p[0]) > most_high() + 6 { return "high"; }
    let mine = squares(p);
    let top = p[3] + tall(p[0]);
    for i in 0..list.len() {
        if i == but { continue; }
        let q = list[i];
        if abs(q[1] - p[1]) > 3 || abs(q[2] - p[2]) > 3 || q[3] >= top || p[3] >= q[3] + tall(q[0]) { continue; }
        for s in squares(q) { if mine.contains(s) { return "busy"; } }
    }
    ""
}
// Every open end, each with the piece it belongs to. One that leads into another piece isn't open.
fn open_ends(list) {
    let all = [];
    for i in 0..list.len() { for e in ends_of(list[i]) { if this.next_piece(list, e, list[i][0]) < 0 { all.push([e, i]); } } }
    all
}
// Which piece takes a goo in there, or -1
fn next_piece(list, e, from) {
    for j in 0..list.len() {
        let q = list[j];
        if abs(q[1] - e[0]) > 1 || abs(q[2] - e[1]) > 1 || abs(q[3] - e[3]) > 5 { continue; }
        for w in ways_of(q[0]) {
            if w[1] == () { continue; }
            let t = turned(w[1][0], w[1][1], q[4]);
            let back = turned(0, 1, e[2]);
            if q[1] * 2 + t[0] == e[0] * 2 + back[0] && q[2] * 2 + t[1] == e[1] * 2 + back[1] && q[3] + w[1][2] == e[3] && (q[4] + w[1][3]) % 4 == (e[2] + 2) % 4 { return j; }
        }
        // (What lands from the air needn't face the same way)
        if (from == 10 || from == 11) && q[1] == e[0] && q[2] == e[1] && abs(q[3] - e[3]) < 3 { return j; }
    }
    -1
}
// A fast goo flies past where a jump usually ends: the piece further on and lower that would catch it, or -1
fn caught(list, e, from) {
    if from != 10 { return -1; }
    let step = turned(0, -1, e[2]);
    for far in 1..5 { for j in 0..list.len() {
        let q = list[j];
        if q[0] < 22 && q[0] != 0 && q[1] == e[0] + step[0] * far && q[2] == e[1] + step[1] * far && (q[4] == e[2] || q[0] == 21) && q[3] <= e[3] && q[3] + 5 > e[3] { return j; }
    } }
    -1
}
// The first open end down the track from a piece, or ()
fn end_after(list, from) {
    let at = from;
    let seen = [];
    while at >= 0 && !seen.contains(at) && seen.len() < 100 {
        seen.push(at);
        let to = -1;
        for e in ends_of(list[at]) { let n = this.next_piece(list, e, list[at][0]); if n < 0 { n = this.caught(list, e, list[at][0]); } if n < 0 { return [e, at]; } if !seen.contains(n) && to < 0 { to = n; } }
        at = to;
    }
    ()
}
// Where the next piece will go: on from the chosen piece, or the last one, or a start, or anywhere there's an open end
fn next_end() {
    let now = [this.mark, this.chosen, this.last];
    if this.open_for != now { this.open = this.find_end(); this.open_for = now; }
    this.open
}
fn find_end() {
    let list = this.pieces;
    let from = [];
    if this.chosen >= 0 { from.push(this.chosen); }
    if this.mode == "free" && this.last >= 0 && this.last < list.len() { from.push(this.last); }
    for i in 0..list.len() { if list[i][0] == 0 && (this.rival == 0 || list[i][6] != 2) { from.push(i); } }
    for i in from { if list[i][0] < 22 { let e = this.end_after(list, i); if e != () { return e[0]; } } }
    for e in this.open_ends(list) { if list[e[1]][6] != 2 { return e[0]; } }
    ()
}

/* ---- Puzzles, written as a walk ---- */
// `at` is where it begins: [x, z, level, way]. Then come the pieces' letters, one after another. Before a letter,
//   *   this one is missing, and is the player's to put back
//   +   a star floats over it
//   ^4,1   after a jump or a spring, lands four squares on in place of three, and one level further down
// n and c have a note after them, from 0 to 7. In [ ], what comes on the other side of a splitter.
// C is the cup, which ends a walk.
// A level of -1 leaves it to the walk to begin just high enough for its last piece to stand on the table.
fn lay_chain(at, words, fixed) {
    if at[2] < 0 {
        let low = lay_chain([at[0], at[1], 60, at[3]], words, fixed);
        let least = 99; for list in [low.pieces, low.missing] { for p in list { least = min(least, p[3]); } }
        at[2] = 60 - least;
    }
    let all = #{ pieces: [], missing: [], gems: [], open: () };
    let here = [at[0], at[1], at[3], at[2]];
    let other = [];
    let i = 0;
    let gone = false; let star = false;
    while i < words.len() {
        let c = words.sub_string(i, 1);
        i += 1;
        if c == " " { continue; }
        if c == "*" { gone = true; continue; }
        if c == "+" { star = true; continue; }
        if c == "^" {
            let far = parse_int(words.sub_string(i, 1)); let down = parse_int(words.sub_string(i + 2, 1)); i += 3;
            // (The end of a jump is three squares on and one down already)
            let t = turned(0, -(far - 3), here[2]);
            here = [here[0] + t[0], here[1] + t[1], here[2], here[3] - down]; continue;
        }
        if c == "[" { other.push(here); here = other[other.len() - 2]; continue; }
        if c == "]" { here = other.pop(); other.pop(); continue; }
        let k = kind_named(c);
        let p = piece_at(k, here);
        if k == 12 || k == 13 { p[5] = parse_int(words.sub_string(i, 1)); i += 1; }
        p[6] = fixed;
        if gone { p[6] = 0; all.missing.push(p); } else { all.pieces.push(p); }
        if star { all.gems.push(gem_of(p)); }
        gone = false; star = false;
        let e = ends_of(p);
        if k == 14 { other.push(e[1]); }
        if e.len() > 0 { here = e[0]; } else { here = (); }
        all.open = here;
    }
    all
}
// Where a star floats over a piece
fn gem_of(p) {
    let t = turned(0, if squares_of(p[0]).len() > 1 { -0.5 } else { 0 }, p[4]);
    let up = switch p[0] { 2 | 13 | 20 => 0.25, 3 => 0.75, 6 => 0.5, 7 => 1.24, 10 => 0.25, 18 => 1.5, 17 => 1.2, _ => 0.0 };
    [p[1] + 0.5 + t[0], p[3] * step_high() + 0.14 + up + 0.2, p[2] + 0.5 + t[1]]
}

fn level_plan(n) {
    if n > trek_last() { return make_level(n - trek_last()); }
    let list = content("land" + (n - 1) / 8);
    let l = list[(n - 1) % 8];
    l.land = (n - 1) / 8;
    l
}
fn set_level(n) {
    let l = level_plan(n);
    this.name = l.name; this.land = l.land; this.wide = l.size[0]; this.deep = l.size[1]; this.count = l.goos ?? 1;
    let mine = lay_chain(l.at, l.way, 1);
    this.pieces = mine.pieces; this.fix = mine.missing; this.gems = mine.gems; this.rival = 0;
    if l.more != () { for m in l.more { let extra = lay_chain(m[0], m[1], 1); this.pieces.append(extra.pieces); this.fix.append(extra.missing); this.gems.append(extra.gems); } }
    if l.rival != () { let theirs = lay_chain(l.rival[0], l.rival[1], 2); this.pieces.append(theirs.pieces); this.rival = 1; }
    let tray = [];
    for p in this.fix { tray = add_kind(tray, p[0], 1); }
    if l.also != () { for i in 0..l.also.len() { tray = add_kind(tray, kind_named(l.also.sub_string(i, 1)), 1); } }
    // (In the order of the shelf, which gives nothing away)
    tray.sort(|a, b| a[0] - b[0]);
    this.tray = tray; this.tray_all = tray;
    this.mode = "puzzle"; this.trek.screen = "play"; this.won = 0; this.tries = 0;
    this.fresh_table();
    this.yaw = this.best_side();
    this.see_all();
}
fn add_kind(tray, k, n) { for i in 0..tray.len() { if tray[i][0] == k { tray[i][1] += n; return tray; } } tray.push([k, n]); tray }
fn fresh_table() {
    this.chosen = -1; this.last = -1; this.run = (); this.shelf = 0; this.pick = 0; this.ride = false; this.press = (); this.carry = (); this.pinch = (); this.misses = []; this.zoom = 1.0; this.yaw = 0.5; this.tip = 0.72;
    this.cur = [this.wide / 2, this.deep / 2]; this.changed();
}
// The middle of all the pieces, and how far around it they reach
fn middle() {
    // (A puzzle is fitted to the view as it's turned, a free table only loosely)
    let fitted = this.mode == "puzzle" && this.pieces.len() > 0 && this.trek.screen != "home";
    if this.box != () && this.box_for == this.mark && (!fitted || abs(this.yaw - (this.box_yaw ?? 99.0)) < 0.35) { return this.box; }
    if fitted { this.box = this.fit(this.yaw); this.box_yaw = this.yaw; this.box_for = this.mark; return this.box; }
    this.box_yaw = ();
    let a = [99, 99]; let b = [0, 0]; let top = 0;
    for p in this.pieces { top = max(top, p[3] + tall(p[0])); for s in squares(p) { for i in 0..2 { a[i] = min(a[i], s[i]); b[i] = max(b[i], s[i] + 1); } } }
    if this.pieces.len() == 0 { a = [0, 0]; b = [this.wide, this.deep]; }
    this.box = [(a[0] + b[0]) / 2.0, top * step_high() * 0.36, (a[1] + b[1]) / 2.0, max(max(distance(a[0], a[1], b[0], b[1]) / 2.0 + 0.5, if this.mode == "puzzle" { 3.6 } else { 4.6 }), top * 0.3)];
    this.box_for = this.mark;
    this.box
}
// Where to look and from how far, so that a puzzle's whole course fills the view from one side: [x, y, z, span, how well it's seen]
fn fit(yaw) {
    let tip = this.tip; let all = this.pieces; all.append(this.fix);
    let n = 0; let c = [0.0, 0.0, 0.0]; let spots = [];
    for p in all { let low = p[3] * step_high(); let high = low + tall(p[0]) * step_high(); for s in squares(p) { spots.push([s[0] + 0.5, low, s[1] + 0.5, high, p[0]]); c[0] += s[0] + 0.5; c[1] += (low + high) / 2.0; c[2] += s[1] + 0.5; n += 1; } }
    for i in 0..3 { c[i] /= n; }
    let sy = sin(yaw); let cy = cos(yaw); let st = sin(tip); let ct = cos(tip);
    let u0 = 99.0; let u1 = -99.0; let v0 = 99.0; let v1 = -99.0; let hidden = 0.0;
    for q in spots {
        let x = q[0] - c[0]; let z = q[2] - c[2]; let near = x * sy + z * cy;
        for h in [q[1], q[3]] {
            let y = h - c[1]; let big = 1.0 / (1.0 - (near * ct + y * st) / 22.0);
            let u = (x * cy - z * sy) * big; let v = (y * ct - near * st) * big;
            u0 = min(u0, u); u1 = max(u1, u); v0 = min(v0, v); v1 = max(v1, v);
        }
        // (High track belongs at the back, or its posts stand in front of everything)
        hidden += near * (0.35 * q[1] + if q[4] == 0 { 0.35 * n } else { 0.0 });
    }
    let u = (u0 + u1) / 2.0; let v = (v0 + v1) / 2.0;
    let span = max(max((u1 - u0) / 2.0, (v1 - v0) / 2.32) + 0.75, 3.1);
    [c[0] + cy * u - sy * st * v, c[1] + ct * v, c[2] - sy * u - cy * st * v, span, span + hidden / n]
}
fn best_side() {
    let best = 0.5; let least = 999.0;
    for i in 0..8 { let yaw = 0.5 + i * 0.7854; let f = this.fit(yaw); if f[4] < least - 0.01 { least = f[4]; best = yaw; } }
    best
}
fn see_all() { let m = this.middle(); this.span = m[3]; this.eye = [m[0], m[1], m[2]]; }

/* ---- Made levels ---- */

// Each of eight kinds of track in turn has its own pieces, and one it's never without, so no two in a row are alike
fn sorts() { [
    ["dsdsdslrlrfa", "d", ["Staircase", "Cascade", "Ladder", "Tumble"]], ["ffsslrlrhhlrfa", "h", ["Ramble", "Hills", "Trail", "Garden"]],
    ["ncncnnfslrlrs", "n", ["Melody", "Jingle", "Tune", "Chorus"]], ["dsoosflrdho", "o", ["Loops", "Roundabout", "Knots", "Coaster"]],
    ["wtwtefslrlrs", "w", ["Whirl", "Spiral", "Corkscrew", "Swirl"]], ["bjbjsslrlrffd", "b", ["Leap", "Hop", "Skip", "Bounce"]],
    ["ususdtlrlrfsa", "u", ["Tower", "Lift", "Climb", "Summit"]], ["dzszslrfhohaen", "z", ["Rocket", "Dash", "Rush", "Whoosh"]]
] }
fn make(plan) {
    let size = 9 + (plan.hard * 3.0).to_int();
    let sort = sorts()[(plan.number * 3) % 8];
    let long = plan.long.round().to_int() + 2;
    // It comes in from an edge, so there's all the table ahead
    let way = random(4); let side = 2 + random(size - 4);
    let at = switch way { 0 => [side, size - 1, 0, 0], 1 => [0, side, 0, 1], 2 => [side, 0, 0, 2], _ => [size - 1, side, 0, 3] };
    let words = "S"; let list = [["S", 0]];
    let bag = sort[0].split("");
    // Walked first at any height, to learn how high it has to begin
    let table = #{ wide: size, deep: size };
    let laid = [[0, at[0], at[1], 60, at[3], 0, 0]];
    let here = ends_of(laid[0])[0];
    let speed = 0.0; let count = 0; let missed = 0; let own = 0; let least = 60; let turns = [0, 0]; let twice = if "wuz".contains(sort[1]) { 1 } else { 2 };
    while count < long && missed < 70 {
        // (A tired goo gets a slope, and what the track is named for comes often enough)
        let c = if count == 0 || (speed < 1.2 && random() < 0.7) { "s" } else if own < twice && count > 1 + own * long / 3 && random() < 0.6 { sort[1] } else { pick(bag) };
        let k = kind_named(c);
        let need = switch c { "h" => 5.0, "o" => 14.5, "j" => 4.0, _ => 0.0 };
        if speed < need || (c == "z" && plan.hard < 0.2 && own > 0) { missed += 1; continue; }
        // (Not round and round in one place)
        if (c == "l" && turns[0] > 1) || (c == "r" && turns[1] > 1) { missed += 1; continue; }
        let p = piece_at(k, here);
        if p[3] < 43 || table.trouble_wide(p, laid) || (list[list.len() - 1][0] == c && squares_of(k).len() > 1) { missed += 1; continue; }
        // (There has to be a way on from here)
        let e = ends_of(p)[0];
        let laid2 = laid; laid2.push(p);
        let out = false;
        for t in [1, 4, 5] { if !table.trouble_wide(piece_at(t, e), laid2) { out = true; } }
        if !out { missed += 1; continue; }
        laid = laid2; here = e; count += 1; least = min(least, p[3]);
        if c == sort[1] { own += 1; }
        if c == "l" { turns = [turns[0] + 1, 0]; } else if c == "r" { turns = [0, turns[1] + 1]; }
        speed = switch c { "e" | "w" | "u" | "b" => 4.0, "z" => 21.0, "a" | "j" => 4.0, _ => max((speed + drops(k) * 5.0) * 0.93 - 0.5, 0.4) };
        list.push([c, k]);
    }
    if count < long || own < twice { return; }
    let cup = piece_at(21, here);
    if table.trouble_wide(cup, laid) { return; }
    // (It has to be spread out, rather than a heap in a corner)
    let x = [99, 0]; let z = [99, 0];
    for p in laid { x = [min(x[0], p[1]), max(x[1], p[1])]; z = [min(z[0], p[2]), max(z[1], p[2])]; }
    if x[1] - x[0] + z[1] - z[0] < size - 1 || min(x[1] - x[0], z[1] - z[0]) < 3 { return; }
    let start_level = 60 - min(least, cup[3]);
    if start_level > most_high() - 1 || start_level < 3 { return; }
    // Which are missing, with one it's named for among them. Never two stars on one piece
    let n = 2 + (plan.hard * 3.4).to_int();
    let gone = [];
    let mine = []; for i in 1..list.len() { if list[i][0] == sort[1] { mine.push(i); } }
    gone.push(mine[random(mine.len())]);
    while gone.len() < n { let i = 1 + random(count); if !gone.contains(i) { gone.push(i); } }
    let stars = [];
    while stars.len() < 2 { let i = 1 + random(count); if !stars.contains(i) && list[i][0] != "b" && list[i][0] != "j" { stars.push(i); } }
    let note = random(3);
    for i in 1..list.len() {
        words += " " + (if gone.contains(i) { "*" } else { "" }) + (if stars.contains(i) { "+" } else { "" }) + list[i][0];
        if list[i][0] == "n" || list[i][0] == "c" { words += note; note = (note + 2) % 8; }
    }
    words += " C";
    let also = "";
    for i in 0..1 + (plan.hard * 2.0).to_int() { also += pick(["f", "s", "l", "r", "d", sort[1]]); }
    let made = #{ name: pick(["Wobbly", "Dizzy", "Whistling", "Tumbling", "Giggling", "Sleepy", "Roly-Poly", "Hidden", "Bouncy", "Moonlit"]) + " " + pick(sort[2]), land: ["meadow", "beach", "snow", "night"].index_of(plan.land), size: [size, size], at: [at[0], at[1], start_level, at[3]], way: words, also: also, goos: 1 };
    if plan.known { return made; }
    // Rolled down once, to be sure that it gets there with both stars
    let all = lay_chain(made.at, made.way, 1);
    let whole = all.pieces; whole.append(all.missing);
    let r = run_of(whole, 1, all.gems, size, size);
    lay_all();
    for i in 0..60 { r.run_on(1.0); if r.settled() { break; } }
    if r.home < 1 || r.got != 2 { return; }
    made
}
fn trouble_wide(p, list) {
    for s in squares(p) { if s[0] < 0 || s[1] < 0 || s[0] >= this.wide || s[1] >= this.deep { return true; } }
    let mine = squares(p);
    // (Room is left around it, so nobody builds a shorter way by chance)
    for q in list { if q[3] < p[3] + tall(p[0]) && p[3] < q[3] + tall(q[0]) { for s in squares(q) { if mine.contains(s) { return true; } } } }
    false
}

/* ---- A run ---- */
// `ways` has every way through every piece where it stands, and what each of its ends leads to. Everything that happens is
// noted in `heard`, for the game to show and sound. A run can be tried out without anybody seeing it.

fn run_of(list, count, gems, wide, deep) {
    let r = #{ ways: [], goos: [], line: [], cups: [], gems: [], got: 0, home: 0, heard: [], time: 0.0, debt: 0.0, turns: [], tips: [], wide: wide, deep: deep, squares: #{}, order: [], saws: [] };
    lay_all();
    for g in gems { r.gems.push([g[0], g[1], g[2], 0]); }
    let ends = #{};
    let starts = [];
    for i in 0..list.len() {
        let p = list[i];
        r.turns.push(0); r.tips.push(0.0);
        for w in ways_of(p[0]) {
            let n = r.ways.len();
            let way = #{ t: w[0], l: track_long(w[0]), d: p[4], x: p[1] + 0.5, y: p[3] * step_high() + 0.14, z: p[2] + 0.5, k: p[0], i: i, n: p[5], a: [], b: [], team: p[6] };
            // (Both ends by where they are and the way they look out)
            for e in 1..3 {
                if w[e] == () { continue; }
                let t = turned(w[e][0], w[e][1], p[4]);
                let key = "" + (p[1] * 2 + t[0]) + "," + (p[2] * 2 + t[1]) + "," + (p[3] + w[e][2]) + "," + (p[4] + w[e][3]) % 4;
                if e == 1 { way.ka = key; } else { way.kb = key; }
                if ends[key] == () { ends[key] = []; }
                ends[key].push([n, e == 1]);
                let other = "" + (p[1] * 2 + t[0]) + "," + (p[2] * 2 + t[1]) + "," + (p[3] + w[e][2]) + "," + (p[4] + w[e][3] + 2) % 4;
                if e == 1 { way.ka = other; } else { way.kb = other; }
            }
            r.ways.push(way);
            if p[0] == 20 { r.saws.push(n); }
            for s in squares(p) { let key = "" + s[0] + "," + s[1]; if r.squares[key] == () { r.squares[key] = []; } r.squares[key].push(n); }
            if p[0] == 0 { starts.push(n); }
        }
        if p[0] == 21 { r.cups.push([p[1] + 0.5, p[3] * step_high() + 0.14, p[2] + 0.5, i]); }
    }
    for n in 0..r.ways.len() {
        if r.ways[n].ka != () { let to = ends[r.ways[n].ka]; if to != () { r.ways[n].a = to; } }
        if r.ways[n].kb != () { let to = ends[r.ways[n].kb]; if to != () { r.ways[n].b = to; } }
    }
    let who = 0;
    for round in 0..count { for s in starts { r.line.push([0.5 + round * 0.75, s, who]); who += 1; } }
    r.starts = starts;
    r
}

// Moves everything on in small, even steps, so a run goes the same way on every device
fn run_on(seconds) {
    this.debt += seconds;
    while this.debt >= 0.01 { this.debt -= 0.01; this.tick(0.01); }
}

fn tick(dt) {
    this.time += dt;
    if this.line.len() > 0 && this.time >= this.line[0][0] {
        let n = this.line.remove(0);
        let free = true;
        for g in this.goos { if g.w == n[1] && g.at == "roll" && g.s < 0.5 { free = false; } }
        if free {
            this.goos.push(#{ who: n[2], from: n[1], w: n[1], s: 0.0, v: 0.35, x: 0.0, y: 0.0, z: 0.0, ax: 0.0, ay: 0.0, az: -1.0, vx: 0.0, vy: 0.0, vz: 0.0, at: "roll", rest: 0.0, since: 0.0, rolled: 0.0, turn: 0.0, dizzy: 0.0, top: 0.0, team: this.ways[n[1]].team, began: this.time, took: 0.0 });
            this.heard.push(["out", n[2], 0]);
        } else { n[0] = this.time + 0.3; this.line.insert(0, n); }
    }
    let n = this.goos.len();
    for i in 0..n {
        switch this.goos[i].at { "roll" => this.roll_goo(i, dt), "air" => this.fly_goo(i, dt), "floor" => this.floor_goo(i, dt), _ => { this.goos[i].since += dt; } }
        if this.goos[i].dizzy > 0.0 { this.goos[i].dizzy -= dt; }
    }
    // Goos bump each other, and share their speed
    for i in 0..n { for j in i + 1..n { if abs(this.goos[i].x - this.goos[j].x) < 0.34 && abs(this.goos[i].z - this.goos[j].z) < 0.34 { this.bump(i, j); } } }
    // Stars, taken by whoever passes
    for i in 0..this.gems.len() { if this.gems[i][3] == 0 { for g in this.goos { if g.team != 2 && abs(g.x - this.gems[i][0]) < 0.4 && abs(g.z - this.gems[i][2]) < 0.4 && abs(g.y + 0.2 - this.gems[i][1]) < 0.45 && g.at != "cup" { this.gems[i][3] = 1; this.got += 1; this.heard.push(["gem", i, this.got]); break; } } } }
    // A see-saw tips while somebody's on its far half, and comes back slowly
    for i in this.saws { {
        let p = this.ways[i].i; let on = false;
        for g in this.goos { if g.w == i && g.at == "roll" && g.s > 0.85 { on = true; } }
        this.tips[p] = limit(this.tips[p] + if on { dt * 7.0 } else { -dt * 2.2 }, 0.0, 1.0);
    } }
}

fn put(i, w, at) {
    let d = this.ways[w].d;
    let t = turned(at.x, at.z, d); let a = turned(at.ahead[0], at.ahead[2], d);
    this.goos[i].x = this.ways[w].x + t[0]; this.goos[i].y = this.ways[w].y + at.y; this.goos[i].z = this.ways[w].z + t[1];
    this.goos[i].ax = a[0]; this.goos[i].ay = at.ahead[1]; this.goos[i].az = a[1];
}

fn roll_goo(i, dt) {
    let w = this.goos[i].w; let s = this.goos[i].s; let v = this.goos[i].v;
    let k = this.ways[w].k;
    let at = track_at(this.ways[w].t, s);
    let push = -5.0 * at.ahead[1];
    v += push * dt;
    let drag = (0.1 + 0.016 * v * v) * dt;
    if abs(v) <= drag { v = 0.0; } else { v -= if v > 0.0 { drag } else { -drag }; }
    let long = this.ways[w].l;
    switch k {
        // A lift and a wheel carry it at their own pace
        17 => if s > 0.36 && s < long - 0.34 { v += (1.5 - v) * min(dt * 14.0, 1.0); },
        18 => if s > 0.95 && s < 2.36 { v += (1.35 - v) * min(dt * 12.0, 1.0); },
        19 => if v > -1.0 && v < 4.8 { v += 26.0 * dt; },
        _ => {}
    }
    let to = s + v * dt;
    if k == 12 && ((s < 0.5 && to >= 0.5) || (s > 0.5 && to <= 0.5)) { this.heard.push(["ring", this.ways[w].i, this.ways[w].n]); }
    if k == 13 { for q in 0..4 { let m = (q + 0.6) * long / 4.2; if (s < m && to >= m) || (s > m && to <= m) { this.heard.push(["ring", this.ways[w].i, min(this.ways[w].n + 3 - q, 10)]); } } }
    if k == 7 && s < 1.2 && to >= 1.2 && v > 3.0 { this.heard.push(["whee", i, 0]); }
    if (k == 9 || k == 8) && to > long * 0.8 { this.goos[i].dizzy = 1.4; }
    // One that lies still for a while has fallen asleep
    if abs(v) < 0.05 && abs(push) < 0.35 { this.goos[i].rest += dt; if this.goos[i].rest > 1.0 { this.nap(i); } } else { this.goos[i].rest = 0.0; }
    if v > 4.6 && this.goos[i].top <= 4.6 { this.heard.push(["whee", i, 1]); }
    this.goos[i].top = if abs(v) < 2.0 { 0.0 } else { max(this.goos[i].top, abs(v)) };
    this.goos[i].rolled += v * dt;
    this.goos[i].s = to; this.goos[i].v = v;
    this.put(i, w, at);
    if to >= 0.0 && to <= long { return; }
    let way = this.ways[w];
    if to > long {
        if k == 21 { this.cupped(i); return; }
        if k == 11 { this.spring(i, way); return; }
        if way.b.len() == 0 { this.launch(i); return; }
        this.pass_on(i, way.b, to - long, abs(v));
    } else if to < 0.0 {
        if k == 0 { this.goos[i].s = 0.0; this.goos[i].v = 0.3; return; }
        if way.a.len() == 0 { this.launch(i); return; }
        this.pass_on(i, way.a, -to, abs(v));
    }
}
fn pass_on(i, list, over, v) {
    let n = 0;
    if list.len() > 1 { let p = this.ways[list[0][0]].i; n = this.turns[p] % list.len(); this.turns[p] += 1; if this.ways[list[0][0]].k == 14 { this.heard.push(["flip", p, 0]); } }
    let to = list[n];
    this.goos[i].w = to[0];
    if to[1] { this.goos[i].s = over; this.goos[i].v = v; } else { this.goos[i].s = this.ways[to[0]].l - over; this.goos[i].v = -v; }
}
fn launch(i) {
    let g = this.goos[i];
    this.goos[i].vx = g.ax * g.v; this.goos[i].vy = g.ay * g.v; this.goos[i].vz = g.az * g.v;
    this.goos[i].at = "air"; this.goos[i].since = 0.0;
    if abs(g.v) > 2.0 { this.heard.push(["whee", i, 2]); }
}
// A spring always throws just as far: three squares on, at the same height
fn spring(i, w) {
    let t = turned(0.0, -2.5, w.d);
    this.goos[i].vx = t[0]; this.goos[i].vy = 3.6; this.goos[i].vz = t[1];
    this.goos[i].at = "air"; this.goos[i].since = 0.0;
    this.heard.push(["boing", w.i, i]);
}
fn cupped(i) {
    let g = this.goos[i];
    let c = this.ways[g.w];
    this.goos[i].at = "cup"; this.goos[i].since = 0.0; this.goos[i].took = this.time - g.began;
    if g.team != 2 { this.home += 1; }
    this.order.push(g.who);
    this.heard.push(["cup", i, this.order.len()]);
}
fn nap(i) { this.goos[i].at = "nap"; this.goos[i].since = 0.0; this.heard.push(["nap", i, 0]); }

fn fly_goo(i, dt) {
    let g = this.goos[i];
    g.vy -= 6.0 * dt;
    g.x += g.vx * dt; g.y += g.vy * dt; g.z += g.vz * dt;
    g.since += dt; g.rolled += distance(0, 0, g.vx, g.vz) * dt;
    if g.vy < 0.6 && g.since > 0.12 {
        // Into a cup, or onto a piece
        for c in this.cups { if distance(g.x, g.z, c[0], c[2]) < 0.46 && g.y > c[1] - 0.15 && g.y < c[1] + 0.3 {
            for n in 0..this.ways.len() { if this.ways[n].i == c[3] { g.w = n; break; } }
            this.goos[i] = g; this.cupped(i); this.goos[i].x = c[0]; this.goos[i].z = c[2]; this.goos[i].y = c[1] - 0.1; return;
        } }
        let near = this.squares["" + g.x.floor().to_int() + "," + g.z.floor().to_int()];
        if near != () {
            let best = 0.36; let on = ();
            for n in near {
                let w = this.ways[n];
                if w.k == 17 || w.k == 7 { continue; }
                if g.y < w.y - 0.3 { continue; }
                let parts = if w.l > 3.0 { 40 } else { 8 };
                for q in 0..parts + 1 {
                    let at = track_at(w.t, w.l * q / parts);
                    let t = turned(at.x, at.z, w.d);
                    let up = g.y - w.y - at.y;
                    if up > 0.1 || up < -0.26 { continue; }
                    let far = distance(g.x, g.z, w.x + t[0], w.z + t[1]);
                    if far < best { best = far; on = [n, w.l * q / parts, at]; }
                }
            }
            if on != () {
                let w = this.ways[on[0]];
                let a = turned(on[2].ahead[0], on[2].ahead[2], w.d);
                g.v = g.vx * a[0] + g.vy * on[2].ahead[1] + g.vz * a[1];
                if w.k == 11 { on[1] = w.l - 0.01; g.v = max(g.v, 0.5); }
                g.w = on[0]; g.s = limit(on[1], 0.01, w.l - 0.01); g.at = "roll"; g.rest = 0.0;
                this.goos[i] = g; this.heard.push(["land", i, 0]);
                return;
            }
        }
    }
    let over = g.x > -0.3 && g.z > -0.3 && g.x < this.wide + 0.3 && g.z < this.deep + 0.3;
    if over && g.y < 0.0 && g.y > -0.5 && g.vy < 0.0 {
        g.y = 0.0; g.vx *= 0.75; g.vz *= 0.75;
        this.heard.push(["thud", i, 0]);
        if g.vy < -1.2 { g.vy *= -0.42; } else { g.vy = 0.0; g.at = "floor"; g.since = 0.0; }
    }
    if g.y < -3.0 { g.at = "lost"; g.since = 0.0; this.heard.push(["lost", i, 0]); }
    this.goos[i] = g;
}
fn floor_goo(i, dt) {
    let g = this.goos[i];
    let v = distance(0, 0, g.vx, g.vz);
    let slow = max(1.0 - 1.5 * dt / max(v, 0.01), 0.0);
    g.vx *= slow; g.vz *= slow;
    g.x += g.vx * dt; g.z += g.vz * dt; g.rolled += v * dt; g.since += dt;
    if g.x < -0.35 || g.z < -0.35 || g.x > this.wide + 0.35 || g.z > this.deep + 0.35 { g.at = "air"; g.since = 0.0; }
    this.goos[i] = g;
    if v < 0.05 && g.at == "floor" { this.nap(i); }
}

fn bump(i, j) {
    let a = this.goos[i]; let b = this.goos[j];
    if (a.at != "roll" && a.at != "nap") || (b.at != "roll" && b.at != "nap") || (a.at == "nap" && b.at == "nap") { return; }
    let nx = b.x - a.x; let ny = b.y - a.y; let nz = b.z - a.z;
    let far = sqrt(nx * nx + ny * ny + nz * nz);
    if far > 0.33 || far < 0.001 { return; }
    nx /= far; ny /= far; nz /= far;
    let ca = nx * a.ax + ny * a.ay + nz * a.az; let cb = nx * b.ax + ny * b.ay + nz * b.az;
    let va = if a.at == "roll" { a.v } else { 0.0 }; let vb = if b.at == "roll" { b.v } else { 0.0 };
    let closing = va * ca - vb * cb;
    if closing <= 0.0 { return; }
    let push = closing * 0.85;
    // (One that's asleep on the track wakes up when it's bumped)
    if a.at == "nap" && a.y > 0.1 { this.goos[i].at = "roll"; this.goos[i].rest = 0.0; }
    if b.at == "nap" && b.y > 0.1 { this.goos[j].at = "roll"; this.goos[j].rest = 0.0; }
    this.goos[i].v = va - push * ca; this.goos[j].v = vb + push * cb;
    if closing > 0.7 { this.heard.push(["bump", i, j]); }
}

fn settled() {
    if this.line.len() > 0 { return false; }
    for g in this.goos { if g.at == "roll" || g.at == "air" || g.at == "floor" { return false; } }
    true
}

/* ---- Tables as words, for keeping and for sharing ---- */
// Four letters for each piece, after its version, its land, and how many goos roll. Nothing about anybody is in it, and
// nothing in it is ever shown as words.

fn letters() { "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_" }
fn pack(list, land, count) {
    if list.len() == 0 { return ""; }
    let all = letters();
    let code = "B" + all.sub_string(land, 1) + all.sub_string(count, 1);
    for p in list {
        let n = p[0] + p[1] * 32 + p[2] * 512 + p[4] * 8192 + p[3] * 32768 + p[5] * 1048576;
        for i in 0..4 { code += all.sub_string(n % 64, 1); n /= 64; }
    }
    code
}
// What such words stand for, or () when they make no sense
fn unpack(code) {
    if code.len() < 7 || (code.len() - 3) % 4 != 0 || code.len() > 403 || code.sub_string(0, 1) != "B" { return (); }
    let all = letters();
    let at = [];
    for i in 1..code.len() { let n = all.index_of(code.sub_string(i, 1)); if n < 0 { return (); } at.push(n); }
    let table = #{ wide: 10, deep: 10 };
    let list = [];
    for i in 0..(at.len() - 2) / 4 {
        let n = at[2 + i * 4] + at[3 + i * 4] * 64 + at[4 + i * 4] * 4096 + at[5 + i * 4] * 262144;
        let p = [n % 32, n / 32 % 16, n / 512 % 16, n / 32768 % 32, n / 8192 % 4, n / 1048576 % 8, 0];
        if p[0] > 24 || table.trouble(p, list, -1) != "" || !room_for(list, p[0]) { return (); }
        list.push(p);
    }
    #{ pieces: list, land: limit(at[0], 0, 3), count: limit(at[1], 1, 6) }
}
// How many solid things a piece takes to draw, so a table never grows past what a phone can show
fn weight(k) { [14, 5, 14, 18, 14, 14, 30, 48, 90, 75, 14, 8, 10, 22, 26, 12, 34, 18, 26, 10, 12, 12, 6, 6, 6][k] }
fn room_for(list, k) { let sum = weight(k); for p in list { sum += weight(p[0]); } sum < 1900 && list.len() < 100 }

fn link() { if this.trek.screen == "play" && (this.mode == "free" || this.mode == "show") && this.pieces.len() > 1 { this.code } else { "" } }
fn open_link(code) {
    let t = unpack(code);
    if t == () { this.say_so("That track couldn't be read."); return "keep"; }
    this.talk = []; this.show_table(t, "show"); this.roll_out();
    "fresh"
}
fn show_table(t, mode) {
    this.pieces = t.pieces; this.land = t.land; this.count = t.count; this.wide = 10; this.deep = 10; this.mode = mode; this.trek.screen = "play"; this.tray = (); this.gems = []; this.fix = []; this.rival = 0; this.name = "";
    this.fresh_table(); this.see_all();
}
fn show_idea(n) {
    let i = content("ideas")[n];
    let list = [];
    for m in i.ways { list.append(lay_chain(m[0], m[1], 0).pieces); }
    this.show_table(#{ pieces: list, land: i.land, count: i.goos }, "free");
}
fn open_slot(n) {
    this.at = n;
    let t = unpack(this.tables[n]);
    if t == () { t = #{ pieces: [[0, 4, 8, 6, 0, 0, 0]], land: n % 4, count: 3 }; }
    this.show_table(t, "free");
    this.tell("build");
}

// After anything on the table is changed
fn changed() {
    let h = this.land * 7 + this.wide;
    for p in this.pieces { for v in p { h = (h * 31 + v + 1) % 1000000007; } }
    this.mark = h; this.misses = [];
    if this.mode == "free" || this.mode == "show" { this.code = pack(this.pieces, this.land, this.count); }
    if this.mode == "free" { this.tables[this.at] = this.code; }
}

/* ---- Building ---- */

fn shelf_list() {
    if this.tray != () { let all = []; for t in this.tray { all.push(t); } return all; }
    let all = [];
    for k in [1, 2, 3, 4, 5, 21, 6, 7, 9, 8, 12, 13, 10, 11, 14, 16, 15, 17, 18, 19, 20, 0, 22, 23, 24] { all.push([k, 99]); }
    all
}
fn say_trouble(why) {
    sound("no");
    this.say_so(switch why {
        "edge" => "That's past the table's edge.", "low" => "That would go under the table.", "high" => "That's as high as it goes.", "full" => "This table is full.", _ => "Something's already there."
    });
    "keep"
}
// Puts a piece from the shelf at the open end of the track
fn add_piece(n) {
    let list = this.shelf_list();
    if n >= list.len() { return false; }
    this.pick = n;
    let k = list[n][0];
    if list[n][1] < 1 { this.say_so("None of those left."); return "keep"; }
    if !room_for(this.pieces, k) { return this.say_trouble("full"); }
    let e = if k == 0 || k > 21 { () } else { this.next_end() };
    let p = ();
    if e != () {
        p = piece_at(k, e);
        if k == 12 || k == 13 { p[5] = this.next_note(); }
        if p[3] < 0 && this.mode == "free" {
            // Everything goes up, to make room below
            let up = -p[3];
            for q in this.pieces { if q[3] + up + tall(q[0]) > most_high() + 6 { return this.say_trouble("low"); } }
            for i in 0..this.pieces.len() { if this.pieces[i][0] < 22 { this.pieces[i][3] += up; } }
            p[3] = 0;
        }
        let why = this.trouble(p, this.pieces, -1);
        if why != "" { this.pieces = this.pieces; return this.say_trouble(why); }
    } else {
        // Anywhere free, close to where the player last was
        let best = ();
        for x in 0..this.wide { for z in 0..this.deep {
            let q = [k, x, z, if k == 0 { 6 } else { 0 }, 0, 0, 0];
            if this.trouble(q, this.pieces, -1) != "" { continue; }
            let far = distance(x, z, this.cur[0], this.cur[1]);
            if best == () || far < best[1] { best = [q, far]; }
        } }
        if best == () { return this.say_trouble("busy"); }
        p = best[0];
    }
    this.take_kind(k, -1);
    this.pieces.push(p);
    this.chosen = this.pieces.len() - 1; this.last = this.chosen; this.cur = [p[1], p[2]];
    this.changed();
    if k == 12 || k == 13 { ring_note(p[5]); } else { sound("snap"); }
    true
}
// (Bells go up one after another by themselves)
fn next_note() { let n = -1; for p in this.pieces { if p[0] == 12 { n = p[5]; } } (n + 1) % 8 }
fn take_kind(k, by) { if this.tray != () { for i in 0..this.tray.len() { if this.tray[i][0] == k { this.tray[i][1] += by; } } } }
fn is_loose(i) { i >= 0 && i < this.pieces.len() && this.pieces[i][6] == 0 }
fn turn_piece() {
    if !this.is_loose(this.chosen) { return false; }
    let p = this.pieces[this.chosen];
    let k = p[0];
    // Left turns into right, so a puzzle's pieces stay what they are
    for i in 1..4 { let q = p; q[4] = (p[4] + i) % 4; if this.trouble(q, this.pieces, this.chosen) == "" { this.pieces[this.chosen] = q; this.changed(); sound("turn"); return true; } }
    this.say_trouble("busy")
}
fn raise_piece(by) {
    if !this.is_loose(this.chosen) { return false; }
    let p = this.pieces[this.chosen];
    let why = "";
    for i in 0..14 {
        p[3] += by;
        why = this.trouble(p, this.pieces, this.chosen);
        if why == "" { this.pieces[this.chosen] = p; this.changed(); sound(if by > 0 { "up" } else { "down" }); return true; }
        if why != "busy" { break; }
    }
    this.say_trouble(why)
}
fn move_piece(i, x, z) {
    let p = this.pieces[i];
    if p[1] == x && p[2] == z { return false; }
    p[1] = x; p[2] = z;
    // (It hops on top of what's there)
    let why = "";
    for up in 0..16 { why = this.trouble(p, this.pieces, i); if why != "busy" { break; } p[3] += 1; }
    if why != "" { return this.say_trouble(why); }
    this.pieces[i] = p; this.cur = [x, z]; this.last = i; this.changed(); sound("snap");
    true
}
fn remove_piece() {
    if !this.is_loose(this.chosen) { return false; }
    this.take_kind(this.pieces[this.chosen][0], 1);
    this.pieces.remove(this.chosen);
    this.chosen = -1; this.last = -1;
    this.changed(); sound("off");
    true
}
fn change_note() {
    if !this.is_loose(this.chosen) { return false; }
    let k = this.pieces[this.chosen][0];
    if k != 12 && k != 13 { return false; }
    this.pieces[this.chosen][5] = (this.pieces[this.chosen][5] + 1) % 8;
    this.changed(); ring_note(this.pieces[this.chosen][5]);
    true
}
fn ring_note(n) { sound("bell" + min(n, 10)); }

// Puts one of the missing pieces where it belongs
fn give_hint() {
    for f in this.fix {
        let there = false;
        for p in this.pieces { if p[0] == f[0] && p[1] == f[1] && p[2] == f[2] && p[3] == f[3] && p[4] == f[4] { there = true; } }
        if there { continue; }
        // What the player put in its place goes back on the shelf
        let i = 0;
        while i < this.pieces.len() {
            let p = this.pieces[i];
            let same = false;
            if p[6] == 0 && p[3] < f[3] + tall(f[0]) && f[3] < p[3] + tall(p[0]) { let mine = squares(f); for s in squares(p) { if mine.contains(s) { same = true; } } }
            if same { this.take_kind(p[0], 1); this.pieces.remove(i); } else { i += 1; }
        }
        // (All of its kind may be in use somewhere else)
        for t in this.tray { if t[0] == f[0] && t[1] < 1 { for j in 0..this.pieces.len() { let p = this.pieces[j]; if p[0] == f[0] && p[6] == 0 && !this.fix.contains(p) { this.pieces.remove(j); this.take_kind(f[0], 1); break; } } } }
        this.take_kind(f[0], -1);
        this.pieces.push(f);
        this.chosen = this.pieces.len() - 1;
        this.changed(); sound("idea");
        return true;
    }
    this.say_so("All in place. Let it roll!");
    "keep"
}

/* ---- Rolling ---- */

fn roll_out() {
    let any = false;
    for p in this.pieces { if p[0] == 0 { any = true; } }
    if !any { sound("no"); this.say_so("Add a Start first."); return; }
    this.run = run_of(this.pieces, this.count, this.gems, this.wide, this.deep);
    this.chosen = -1; this.misses = []; this.who = 0; this.waited = 0.0; this.carry = (); this.press = ();
    sound("start");
}
fn stop_run() { this.run = (); this.ride = false; sound("tap"); }

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.press != () && fingers().len() == 0 { this.press = (); this.carry = (); }
    if this.talk_frame(seconds) { return true; }
    let moving = this.note_time > 0.0;
    this.note_frame(seconds);
    this.time += seconds;
    if this.trek_ahead() { moving = true; }
    if this.pinch_frame() { moving = true; }
    if this.trek.screen == "home" { this.yaw += seconds * 0.12; if this.run == () { this.roll_out(); } }
    if this.run != () {
        lay_all();
        this.run.run_on(min(seconds, 0.05) * pace());
        this.hear();
        if this.mode == "puzzle" { this.judge(seconds); } else { this.send_back(); }
        moving = true;
    }
    if this.move_eye(seconds) { moving = true; }
    moving || this.press != ()
}

// In free building the goos never tire: each goes back to its start after a rest
fn send_back() {
    let i = 0;
    while i < this.run.goos.len() {
        let g = this.run.goos[i];
        let wait = switch g.at { "cup" => 1.8, "nap" => 1.9, "lost" => 0.4, _ => 9999.0 };
        if g.since > wait || (g.at == "roll" && this.run.time - g.began > 240.0) {
            this.run.goos.remove(i);
            this.run.line.push([this.run.time + 0.4, g.from, g.who]);
            if this.run.order.len() >= this.run.goos.len() + this.run.line.len() { this.run.order = []; }
            if this.who == g.who { this.who = -1; }
        } else { i += 1; }
    }
}

fn judge(seconds) {
    let r = this.run;
    let mine = (); let theirs = ();
    for g in r.goos { if g.at == "cup" { if g.team == 2 { theirs = g; } else if mine == () { mine = g; } } }
    let done = r.settled() || r.time > 30.0 || (mine != () && r.time > mine.began + mine.took + 7.0) || (this.rival == 1 && theirs != () && mine == () && r.time > theirs.began + theirs.took + 5.0);
    if !done { this.waited = 0.0; return; }
    this.waited += seconds;
    let stars = 0;
    if mine != () {
        if this.rival == 1 { if theirs == () || mine.took < theirs.took { let lead = if theirs == () { 9.0 } else { theirs.took - mine.took }; stars = if lead >= 1.2 { 3 } else if lead >= 0.5 { 2 } else { 1 }; } }
        else { stars = 1 + min(r.got, 2); }
    }
    // (Kept at once, so leaving before the end card doesn't lose it)
    if stars > 0 { this.trek_won(stars); }
    if this.waited < 0.9 { return; }
    if stars > 0 { this.win(stars, mine, theirs); return; }
    // Not there yet, which costs nothing. Where they came to rest stays marked.
    let marks = [];
    for g in r.goos { if g.team != 2 && g.at != "cup" && g.at != "lost" { marks.push([g.x, g.y, g.z]); } }
    this.tries += 1;
    this.run = (); this.ride = false; this.misses = marks;
    sound("aw");
    this.say_so(if mine != () { "So close! Zip was faster this time." } else { pick(["Not quite. Change a piece and try again!", "Almost! What if another piece went there?", "The goo had fun anyway. Try another way!"]) });
}
fn win(stars, mine, theirs) {
    this.won = stars; this.trek.screen = "end"; this.ride = false;
    this.lead = if theirs != () { theirs.took - mine.took } else { 0.0 };
    this.run = ();
    fireworks(["star", "hero", "good", "second"], 0.4);
    sound("win");
    if this.trek.level == trek_last() { this.tell("end"); }
}

// What happened, as sounds and small shows
fn hear() {
    let all = this.run.heard;
    if all.len() == 0 { return; }
    this.run.heard = [];
    if this.trek.screen != "home" { this.look_at_it(); }
    let rung = 0;
    for h in all {
        switch h[0] {
            "ring" => if rung < 4 { rung += 1; if this.trek.screen != "home" { ring_note(h[2]); } let p = this.pieces[h[1]]; this.pop_at(p[1] + 0.5, p[3] * 0.5 + 0.9, p[2] + 0.5, paint_of(p[0]), 5); },
            "gem" => { let g = this.run.gems[h[1]]; sound("gem" + min(h[2], 2)); this.pop_at(g[0], g[1], g[2], "star", 18); },
            "cup" => {
                let g = this.run.goos[h[1]];
                if this.trek.screen == "home" { continue; }
                sound("cup"); this.pop_at(g.x, g.y + 0.3, g.z, goo_look(g.who).color, 16);
                if this.run.starts.len() > 1 || this.count > 1 { rise_at(["1st!", "2nd!", "3rd!"][min(h[2], 3) - 1] ?? "", g.x, g.y + 0.9, g.z, 0.07, "star"); }
            },
            "whee" => if this.trek.screen != "home" { sound("whee" + this.run.goos[h[1]].who % 3); },
            "boing" => { if this.trek.screen != "home" { sound("boing"); } },
            "bump" => if this.trek.screen != "home" { sound("bump"); },
            "land" => { if this.trek.screen != "home" { sound("land"); } let g = this.run.goos[h[1]]; this.pop_at(g.x, g.y, g.z, "light", 6); },
            "thud" => if this.trek.screen != "home" { sound("thud"); },
            "nap" => if this.trek.screen != "home" { sound("nap"); },
            _ => {}
        }
    }
}
fn pop_at(x, y, z, color, n) { let at = on_screen(x, y, z); if at != () && at.x > 0.0 && at.x < 1.0 && at.y > 0.0 && at.y < view_height() { burst(at.x, at.y, color, n); } }

/* ---- The view ---- */

fn ridden() {
    if this.run == () { return (); }
    for g in this.run.goos { if g.who == this.who && g.at != "lost" { return g; } }
    // (Whoever is still on the way)
    for g in this.run.goos { if g.at == "roll" || g.at == "air" { this.who = g.who; return g; } }
    ()
}
fn move_eye(seconds) {
    let to = this.middle();
    // (While building, it comes closer to where the next piece goes)
    let end = if this.trek.screen == "play" && this.run == () && this.mode != "show" { this.next_end() } else { () };
    if end != () && this.mode == "puzzle" { to = [to[0] * 0.9 + (end[0] + 0.5) * 0.1, to[1] * 0.9 + end[3] * step_high() * 0.1, to[2] * 0.9 + (end[1] + 0.5) * 0.1, to[3]]; } else if end != () { to[3] *= 0.84; let on = [end[0] + 0.5, end[3] * step_high(), end[1] + 0.5]; for i in 0..3 { to[i] = to[i] * 0.7 + on[i] * 0.3; } }
    let wider = to[3] - this.span;
    this.span += wider * min(seconds * 3.0, 1.0);
    let part = min(seconds * 4.0, 1.0);
    if this.ride {
        let g = this.ridden();
        if g != () {
            let v = distance(0, 0, g.ax, g.az);
            let dx = g.ax; let dz = g.az;
            if g.at == "air" { dx = g.vx; dz = g.vz; v = distance(0, 0, dx, dz); } else if g.v < 0.0 { dx = -dx; dz = -dz; }
            if this.lift == () { this.lift = 0.0; this.lifted = 0.0; this.aside = 0.0; this.heading = this.yaw; }
            if v > 0.3 && g.at != "cup" { this.heading = atan(-dx, -dz); }
            this.find_sight(g, this.heading);
            this.lifted += (this.lift - this.lifted) * min(seconds * 4.0, 1.0);
            if (v > 0.3 && g.at != "cup") || this.aside != 0.0 { let want = this.heading + this.aside; let off = atan(sin(want - this.yaw), cos(want - this.yaw)); this.yaw += off * min(seconds * (if this.aside != 0.0 { 3.6 } else { 2.4 }), 1.0); }
            to = [g.x, g.y + 0.2, g.z]; part = min(seconds * 7.0, 1.0);
        }
    } else if this.chosen >= 0 && this.run == () && end == () {
        // (A little toward what's being worked on)
        let p = this.pieces[this.chosen]; to = [to[0] * 0.75 + (p[1] + 0.5) * 0.25, to[1] * 0.75 + p[3] * 0.5 * 0.25, to[2] * 0.75 + (p[2] + 0.5) * 0.25];
    }
    let far = 0.0;
    for i in 0..3 { let d = to[i] - this.eye[i]; far += abs(d); this.eye[i] += d * part; }
    let want = if this.ride && this.run != () { 1.0 } else { 0.0 };
    let off = want - this.moved;
    this.moved += off * min(seconds * 3.0, 1.0);
    far > 0.01 || abs(off) > 0.01 || abs(wider) > 0.02
}
// What's over each square, as [from, to] in height, for what could come between the camera and whoever it rides with
fn covers() {
    if this.cover != () && this.cover_for == this.mark { return this.cover; }
    let all = #{};
    for i in 0..this.pieces.len() {
        let p = this.pieces[i]; let low = p[3] * step_high(); let high = low + tall(p[0]) * step_high() + 0.12;
        // (Under a bowl it's open)
        low += if p[0] == 9 { 0.8 } else { -0.12 };
        for s in squares(p) { let key = "" + s[0] + "," + s[1]; if !(key in all) { all[key] = []; } all[key].push([low, high, i]); }
    }
    this.cover = all; this.cover_for = this.mark;
    all
}
// How much is in the way of a look at a place, from so far round and so high up. What's there itself doesn't count
fn in_sight(all, x, y, z, yaw, tip) {
    let own = -1; let here = all["" + x.floor().to_int() + "," + z.floor().to_int()];
    if here != () { for c in here { if y > c[0] - 0.1 && y < c[1] { own = c[2]; } } }
    let sx = sin(yaw) * cos(tip); let sy = sin(tip); let sz = cos(yaw) * cos(tip); let far = 4.6 * this.zoom + 1.0; let sum = 0;
    for k in 0..10 {
        let d = 0.5 + (far - 0.5) * k / 9.0; let at = y + sy * d;
        let there = all["" + (x + sx * d).floor().to_int() + "," + (z + sz * d).floor().to_int()];
        if there != () { for c in there { if c[2] != own && at > c[0] && at < c[1] { sum += if k > 6 { 2 } else { 1 }; break; } } }
    }
    sum
}
// Riding along, it goes higher or round to a side where nothing is between them, and stays there until something is
fn find_sight(g, way) {
    let all = this.covers(); let x = g.x + sin(way) * -0.3; let z = g.z + cos(way) * -0.3; let y = g.y + 0.2;
    let best = this.in_sight(all, x, y, z, way + this.aside, 0.5 + this.lift);
    if best == 0 { return; }
    // (First from where it already is, so it needn't swing round behind something)
    let now = atan(sin(this.yaw - way), cos(this.yaw - way));
    for c in [[0.0, 0.0], [this.lifted, now], [0.0, now], [-0.4, now], [0.35, 0.0], [0.7, 0.0], [0.0, 0.8], [0.0, -0.8], [0.35, 0.8], [0.35, -0.8], [0.7, 1.5], [0.7, -1.5], [0.0, 1.6], [0.0, -1.6], [-0.4, 0.0], [-0.4, 0.8], [-0.4, -0.8], [-0.4, 1.6], [-0.4, -1.6], [0.0, 2.5], [0.0, -2.5], [-0.4, 2.5], [-0.4, -2.5]] {
        let sum = this.in_sight(all, x, y, z, way + c[1], 0.5 + c[0]);
        if sum < best { best = sum; this.lift = c[0]; this.aside = c[1]; if sum == 0 { return; } }
    }
}
fn look_at_it() {
    let far = this.span * (if this.trek.screen == "home" { 3.0 } else { 3.05 }) * this.zoom + 1.0;
    let tip = this.tip;
    // Riding along is much closer, and lower
    let m = this.moved;
    far = far * (1.0 - m) + 4.6 * this.zoom * m; tip = tip * (1.0 - m) + (0.5 + (this.lifted ?? 0.0)) * m;
    let e = this.eye;
    // (The shelf covers the lower part of the view, so what's looked at goes above its middle)
    let low = if this.trek.screen == "home" { 0.02 } else if this.run != () { 0.03 } else if this.mode == "puzzle" { 0.055 } else { 0.1 } * far;
    let ux = -sin(this.yaw) * sin(tip); let uz = -cos(this.yaw) * sin(tip);
    let tx = e[0] - ux * low; let ty = e[1] - cos(tip) * low; let tz = e[2] - uz * low;
    let cx = tx + sin(this.yaw) * cos(tip) * far; let cy = max(ty + sin(tip) * far, 0.3); let cz = tz + cos(this.yaw) * cos(tip) * far;
    // (Riding along, it goes over the roof of a start and the ball of a twister, never through them)
    if m > 0.0 { for p in this.pieces {
        if p[0] != 0 && p[0] != 8 { continue; }
        let at = if p[0] == 8 { turned(0.5, -0.5, p[4]) } else { [0.0, 0.0] };
        let off = distance(cx, cz, p[1] + 0.5 + at[0], p[2] + 0.5 + at[1]);
        let mid = p[3] * step_high() + if p[0] == 8 { 2.4 } else { 1.4 };
        if off < 1.2 && cy > mid - 1.6 { cy = max(cy, mid + sqrt(1.44 - off * off)); }
    } }
    camera(cx, cy, cz, tx, ty, tz, 40);
}

// Two fingers closer together or further apart
fn pinch_frame() {
    let f = fingers();
    if f.len() < 2 || this.carry != () { let had = this.pinch != (); this.pinch = (); return had; }
    let far = distance(f[0].x, f[0].y, f[1].x, f[1].y);
    if this.pinch == () { this.pinch = [far, this.zoom]; } else { this.zoom = limit(this.pinch[1] * this.pinch[0] / max(far, 0.05), 0.35, 1.5); }
    this.press = ();
    true
}

/* ---- Pressing things ---- */

fn can_build() { this.trek.screen == "play" && this.run == () && this.mode != "show" }

// The piece closest to a place on the view, or -1
fn piece_under(x, y) {
    let best = 0.075; let on = -1;
    for i in 0..this.pieces.len() {
        let p = this.pieces[i];
        for s in squares(p) { let at = on_screen(s[0] + 0.5, p[3] * 0.5 + 0.25, s[1] + 0.5); if at != () { let far = distance(x, y, at.x, at.y); if far < best { best = far; on = i; } } }
    }
    on
}
fn on_press(x, y) {
    if this.trek.screen != "play" || this.talking() { return false; }
    this.press = [x, y, x, y, false];
    if this.can_build() {
        this.look_at_it();
        let i = this.piece_under(x, y);
        if this.is_loose(i) { let p = this.pieces[i]; let at = on_ground(x, y, p[3] * 0.5 + 0.15); if at != () { this.carry = #{ i: i, dx: at.x - p[1], dz: at.z - p[2], x: p[1], z: p[2], on: false }; } }
        else if i >= 0 { this.press.push(i); }
    }
    "keep"
}
fn on_move(x, y) {
    if this.press == () { return false; }
    let p = this.press;
    if !p[4] && distance(p[0], p[1], x, y) > 0.02 { this.press[4] = true; }
    if this.press[4] {
        if this.carry != () {
            this.look_at_it();
            let at = on_ground(x, y, this.pieces[this.carry.i][3] * 0.5 + 0.15);
            if at != () { this.carry.on = true; this.carry.x = limit((at.x - this.carry.dx).round(), 0, this.wide - 1).to_int(); this.carry.z = limit((at.z - this.carry.dz).round(), 0, this.deep - 1).to_int(); }
        } else {
            this.yaw -= (x - p[2]) * 3.4;
            this.tip = limit(this.tip + (y - p[3]) * 2.2, 0.2, 1.45);
        }
    }
    this.press[2] = x; this.press[3] = y;
    "keep"
}
fn on_release(x, y) {
    if this.press == () { return false; }
    let p = this.press; let c = this.carry;
    this.press = (); this.carry = ();
    if p[4] {
        if c != () && c.on { this.chosen = c.i; let did = this.move_piece(c.i, c.x, c.z); return if did == false { "keep" } else { did }; }
        return "keep";
    }
    if !this.can_build() { if this.run != () && this.ride { this.next_rider(); } return "keep"; }
    if c != () {
        // A second tap on the same piece turns it
        if this.chosen == c.i { return this.turn_piece(); }
        this.chosen = c.i; this.last = c.i; this.cur = [this.pieces[c.i][1], this.pieces[c.i][2]]; sound("tap");
        return "keep";
    }
    if p.len() > 5 { sound("no"); this.say_so("That piece belongs to the puzzle."); return "keep"; }
    this.chosen = -1;
    this.look_at_it();
    let at = on_ground(x, y, 0.0);
    if at != () && at.x > 0.0 && at.z > 0.0 && at.x < this.wide && at.z < this.deep { this.cur = [at.x.to_int(), at.z.to_int()]; }
    "keep"
}
fn next_rider() {
    let n = this.run.goos.len();
    if n == 0 { return; }
    let at = 0;
    for i in 0..n { if this.run.goos[i].who == this.who { at = i; } }
    this.who = this.run.goos[(at + 1) % n].who; sound("tap");
}


fn spots() {
    let h = view_height();
    if this.trek.screen == "home" {
        if this.talking() { return talk_spots(); }
        return [#{ id: "build", x: 0.08, y: h - 0.43, w: 0.84, h: 0.16, label: "Build a track" }, #{ id: "map", x: 0.08, y: h - 0.24, w: 0.84, h: 0.14, label: "Puzzles and races" }];
    }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "tables" {
        let all = [];
        for i in 0..slots() { all.push(#{ id: "slot" + i, x: 0.05 + (i % 3) * 0.305, y: 0.2 + (i / 3) * 0.33, w: 0.29, h: 0.31, label: "Table " + (i + 1) + if this.tables[i] == "" { ", empty" } else { ", " + (this.tables[i].len() - 3) / 4 + " pieces" } }); }
        let ideas = content("ideas");
        for i in 0..ideas.len() { all.push(#{ id: "idea" + i, x: 0.05 + (i % 3) * 0.305, y: 0.97 + (i / 3) * 0.18, w: 0.29, h: 0.16, label: "Start from " + ideas[i].name }); }
        all.push(#{ id: "home", x: 0.05, y: h - 0.17, w: 0.9, h: 0.13, label: "Back" });
        return all;
    }
    if this.talking() { return talk_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    let all = [];
    if this.mode == "show" {
        all.push(#{ id: "home", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "Leave this track" });
        all.push(#{ id: "copy", x: 0.05, y: h - 0.18, w: 0.56, h: 0.14, label: "Make a copy to change" });
        all.push(#{ id: "roll", x: 0.64, y: h - 0.18, w: 0.31, h: 0.14, label: if this.run == () { "Roll" } else { "Stop" } });
    } else {
        all.push(#{ id: if this.mode == "free" { "tables" } else { "map" }, x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: if this.mode == "free" { "All tables" } else { "The map" } });
    }
    if this.run != () {
        all.push(#{ id: "ride", x: 0.85, y: 0.03, w: 0.12, h: 0.12, label: if this.ride { "See the whole table" } else { "Follow a goo" } });
        if this.mode != "show" { all.push(#{ id: "roll", x: 0.3, y: h - 0.18, w: 0.4, h: 0.14, label: "Stop" }); }
    } else if this.mode == "puzzle" { all.push(#{ id: "hint", x: 0.85, y: 0.03, w: 0.12, h: 0.12, label: "A hint: one piece goes where it belongs" }); }
    all.push(#{ id: "closer", x: 0.85, y: 0.18, w: 0.12, h: 0.11, label: "Closer" });
    all.push(#{ id: "further", x: 0.85, y: 0.3, w: 0.12, h: 0.11, label: "Further away" });
    if this.can_build() {
        if this.mode == "free" {
            all.push(#{ id: "count", x: 0.03, y: 0.18, w: 0.12, h: 0.12, label: this.count + (if this.count == 1 { " goo rolls" } else { " goos roll" }) + ". Change how many" });
            all.push(#{ id: "land", x: 0.03, y: 0.32, w: 0.12, h: 0.12, label: "Another place" });
        }
        let y = h - 0.4;
        if this.is_loose(this.chosen) {
            let k = this.pieces[this.chosen][0];
            all.push(#{ id: "turn", x: 0.03, y: y, w: 0.13, h: 0.13, label: "Turn the " + kind_name(k) });
            all.push(#{ id: "up", x: 0.175, y: y, w: 0.13, h: 0.13, label: "Raise it" });
            all.push(#{ id: "down", x: 0.32, y: y, w: 0.13, h: 0.13, label: "Lower it" });
            all.push(#{ id: "off", x: 0.465, y: y, w: 0.13, h: 0.13, label: "Take it away" });
            if k == 12 || k == 13 { all.push(#{ id: "note", x: 0.61, y: y, w: 0.13, h: 0.13, label: "Another note" }); }
        }
        all.push(#{ id: "roll", x: 0.76, y: y - 0.01, w: 0.21, h: 0.15, label: "Let them roll" });
        let list = this.shelf_list();
        let n = min(list.len() - this.shelf, 5);
        for i in 0..n { let s = list[this.shelf + i]; all.push(#{ id: "piece" + (this.shelf + i), x: 0.105 + i * 0.158, y: h - 0.235, w: 0.15, h: 0.205, label: kind_name(s[0]) + if this.tray != () { ", " + s[1] + " left" } else { "" } }); }
        if list.len() > 5 {
            all.push(#{ id: "less", x: 0.01, y: h - 0.235, w: 0.085, h: 0.205, label: "Pieces before these" });
            all.push(#{ id: "more", x: 0.905, y: h - 0.235, w: 0.085, h: 0.205, label: "More pieces" });
        }
    }
    all
}

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id == "shut" { id = "home"; } else if this.on_map() || this.trek.screen == "end" { return this.trek_spot(id); }
    if id.starts_with("piece") { return this.add_piece(parse_int(id.sub_string(5))); }
    if id.starts_with("slot") { sound("tap"); this.open_slot(parse_int(id.sub_string(4))); return "fresh"; }
    if id.starts_with("idea") {
        let free = this.free_slot();
        if free < 0 { sound("no"); this.say_so("All six tables are in use. Clear one first."); return "keep"; }
        sound("tap"); this.at = free; this.show_idea(parse_int(id.sub_string(4))); this.tell("build"); return "fresh";
    }
    switch id {
        "build" | "tables" => { sound("tap"); this.run = (); this.trek.screen = "tables"; return "fresh"; }
        "home" => { sound("tap"); let at = this.at; this.at = -1; this.show_home(); this.at = at; return "fresh"; }
        "map" => {
            // From the front it opens where the player has got to, and from a puzzle at that puzzle's land
            let front = this.trek.screen == "home";
            this.run = (); this.trek_spot(id);
            if front { this.trek.page = trek_page(this.trek.reached); }
            return "fresh";
        }
        "copy" => {
            let free = this.free_slot();
            if free < 0 { sound("no"); this.say_so("All six tables are in use. Clear one first."); return "keep"; }
            sound("win"); this.tables[free] = this.code; this.open_slot(free); this.say_so("It's yours now, on table " + (free + 1) + "."); return "fresh";
        }
        "roll" => { if this.run == () { this.roll_out(); } else { this.stop_run(); } }
        "ride" => { this.ride = !this.ride; this.zoom = 1.0; sound("tap"); }
        "hint" => return this.give_hint(),
        "closer" => { this.zoom = max(this.zoom * 0.8, 0.35); sound("tap"); }
        "further" => { this.zoom = min(this.zoom * 1.25, 1.5); sound("tap"); }
        "count" => { this.count = this.count % 6 + 1; this.changed(); sound("tap"); return true; }
        "land" => { this.land = (this.land + 1) % 4; this.changed(); sound("tap"); return true; }
        "turn" => return this.turn_piece(),
        "up" => return this.raise_piece(1),
        "down" => return this.raise_piece(-1),
        "off" => return this.remove_piece(),
        "note" => return this.change_note(),
        "less" => { let n = this.shelf_list().len(); this.shelf = if this.shelf == 0 { (n - 1) / 5 * 5 } else { this.shelf - 5 }; sound("tap"); }
        "more" => { let n = this.shelf_list().len(); this.shelf = if this.shelf + 5 >= n { 0 } else { this.shelf + 5 }; sound("tap"); }
        _ => return false
    }
    "keep"
}
fn free_slot() { for i in 0..slots() { if this.tables[i] == "" || this.tables[i].len() <= 7 { return i; } } -1 }
fn show_home() { let keep = this.tables; this.at = 0; this.show_idea(0); this.tables = keep; this.mode = "home"; this.trek.screen = "home"; }
fn begin(n) {
    this.set_level(n);
    if n <= trek_last() && (n - 1) % 8 == 0 { this.tell("land" + (n - 1) / 8); } else if this.rival == 1 { this.tell("race"); } else if n > trek_last() { this.tell("wild"); } else { this.tell("level" + n); }
}

// Which way a key goes on the table, however it's turned: [x, z]
fn key_way(key) {
    let d = switch key { "ArrowUp" => 0, "ArrowRight" => 1, "ArrowDown" => 2, _ => 3 };
    let quarter = ((-this.yaw / 1.5708).round().to_int() % 4 + 4) % 4;
    turned(0, -1, (d + quarter) % 4)
}
fn on_key(key) {
    if this.talk_key(key) { return "keep"; }
    if this.trek.screen != "play" { return false; }
    this.keys = true;
    if key == " " { return this.on_spot("roll"); }
    if key == "m" { return this.on_spot(if this.mode == "show" { "home" } else if this.mode == "free" { "tables" } else { "map" }); }
    if key == "v" { this.yaw += 0.7854; return "keep"; }
    if key == "+" || key == "=" { return this.on_spot("closer"); }
    if key == "-" { return this.on_spot("further"); }
    if key == "c" && this.run != () { return this.on_spot("ride"); }
    if this.run != () { if key == "Enter" { if this.ride { this.next_rider(); } else { this.ride = true; } return "keep"; } if key == "ArrowLeft" || key == "ArrowRight" { this.yaw += if key == "ArrowLeft" { -0.12 } else { 0.12 }; return "keep"; } return false; }
    if !this.can_build() { return false; }
    if key.starts_with("Arrow") {
        let w = this.key_way(key);
        if this.carry != () { let i = this.carry.i; let p = this.pieces[i]; let x = p[1] + w[0]; let z = p[2] + w[1]; if x < 0 || z < 0 || x >= this.wide || z >= this.deep { return "keep"; } return this.move_piece(i, x, z); }
        this.cur = [limit(this.cur[0] + w[0], 0, this.wide - 1), limit(this.cur[1] + w[1], 0, this.deep - 1)];
        // (The highest piece there is the one chosen)
        this.chosen = -1;
        let top = -1;
        for i in 0..this.pieces.len() { if this.pieces[i][3] > top && squares(this.pieces[i]).contains(this.cur) { top = this.pieces[i][3]; this.chosen = i; } }
        return "keep";
    }
    if this.carry != () && (key == "Enter" || key == "g") { this.carry = (); sound("snap"); return "keep"; }
    switch key {
        "Enter" => return this.add_piece(this.pick),
        "g" => { if this.is_loose(this.chosen) { this.carry = #{ i: this.chosen, x: this.pieces[this.chosen][1], z: this.pieces[this.chosen][2], dx: 0.0, dz: 0.0, on: false }; sound("tap"); return "keep"; } return false; }
        "q" | "e" => { let n = this.shelf_list().len(); if n == 0 { return false; } this.pick = (this.pick + if key == "e" { 1 } else { n - 1 }) % n; this.shelf = this.pick / 5 * 5; sound("tap"); return "keep"; }
        "r" => return this.turn_piece(),
        "w" => return this.raise_piece(1),
        "s" => return this.raise_piece(-1),
        "x" | "Backspace" => return this.remove_piece(),
        "n" => return this.change_note(),
        "h" => return if this.mode == "puzzle" { this.give_hint() } else { false },
        _ => false
    }
}

/* ---- What's said ---- */

fn status() {
    if this.trek.screen != "play" { return ""; }
    if this.mode == "puzzle" { (if this.rival == 1 { "Race " } else { "Puzzle " }) + this.trek.level + ", " + this.name } else if this.mode == "free" { "Table " + (this.at + 1) + ", " + this.pieces.len() + (if this.pieces.len() == 1 { " piece" } else { " pieces" }) } else { "A track somebody sent" }
}
fn finished() { false }
fn share() {
    if this.link() != "" { return "Watch goos roll down a marble run of " + this.pieces.len() + " pieces, then build your own!"; }
    let sum = this.trek_total();
    if sum > 0 { "I have " + counted(sum, "star") + " in Marble Run!" } else { "" }
}

/* ---- Drawing ---- */

fn goo_look(who) {
    let all = [
        #{ color: "hero", wears: [] }, #{ color: "#ff8a2f", wears: ["cat_ears"], eyes: "one" }, #{ color: "#ff6fae", wears: ["bow"] }, #{ color: "#58c04a", wears: ["sprout"], eyes: "slits" }, #{ color: "#ffd23f", wears: ["glasses"] },
        #{ color: "#a56be8", wears: ["horns"], eyes: "one" }, #{ color: "#38c8c0", wears: ["headphones"] }, #{ color: "#ff5f5f", wears: ["crown"], eyes: "slits" }
    ];
    all[(who + 8) % 8]
}

fn draw() {
    lay_all();
    if this.trek.screen == "tables" { this.draw_tables(); return; }
    let look = content("lands")[this.land];
    if this.on_map() { look = content("lands")[this.trek.page]; this.draw_map(look); this.draw_note(0.24); return; }
    this.look_at_it();
    let s = look.sun;
    sky(look.sky[0], look.sky[1]); haze(look.sky[1], 30, 74); sunlight(s[0], s[1], s[2], s[3]);
    this.draw_place(look);
    this.draw_track(look);
    this.draw_goos();
    this.draw_words();
    this.draw_talk();
}

// The table and what's around it
fn draw_place(look) {
    let w = this.wide; let d = this.deep;
    let name = "place" + this.land + "," + w + "," + d;
    if model(name) {
        solid_block(#{ x: w / 2.0, y: -3.6, z: d / 2.0, w: 190, h: 3, d: 190, color: look.ground, look: look.ground_look });
        // A round-cornered table on a thick foot
        solid_block(#{ x: w / 2.0, y: -0.2, z: d / 2.0, w: w + 0.7, h: 0.36, d: d + 0.7, round: 0.17, color: look.edge });
        solid_block(#{ x: w / 2.0, y: -0.06, z: d / 2.0, w: w + 0.2, h: 0.12, d: d + 0.2, round: 0.05, color: look.top });
        for x in 0..w { for z in 0..d { if (x + z) % 2 == 0 { solid_block(#{ x: x + 0.5, y: -0.045, z: z + 0.5, w: 0.96, h: 0.1, d: 0.96, round: 0.04, color: look.square }); } } }
        solid_can(#{ x: w / 2.0, y: -1.2, z: d / 2.0, w: w * 0.4, h: 1.9, top: 1.5, round: 0.2, color: look.edge });
        // Trees or whatever grows there, all around
        for i in 0..22 {
            let a = i * 2.399; let r = max(w, d) * 0.85 + 2.6 + (i % 5) * 1.9 + luck(i) * 1.5;
            stand(this.land, w / 2.0 + sin(a) * r, -2.1, d / 2.0 + cos(a) * r, 1.2 + luck(i + 40) * 0.8, i, look);
        }
        for i in 0..9 { let a = i * 0.698 + 0.2; let r = 38 + luck(i + 7) * 9.0; solid_ball(#{ x: w / 2.0 + sin(a) * r, y: -3.0, z: d / 2.0 + cos(a) * r, w: 22 + luck(i) * 12.0, h: 9 + luck(i + 3) * 9.0, d: 16, color: look.hill, look: look.hill_look }); }
        end_model();
    }
    solid_model(name, #{ x: 0, y: 0, z: 0 });
}
fn stand(land, x, y, z, size, k, look) {
    let l = luck(k + 11);
    switch land {
        0 => if k % 4 == 0 { grow_toadstool(x, y, z, 1.3 * size, "#ff5f6d"); } else { solid_tree(#{ x: x, y: y, z: z, w: 2.4 * size, h: (3.0 + l) * size, color: ["#5fae3f", "#8fcf4a", "#4f9a4f"][k % 3], trunk: "#8a5a3c", seed: k }); },
        1 => if k % 3 == 0 { solid_ball(#{ x: x, y: y, z: z, w: 1.5 * size, h: 1.1 * size, d: 1.2 * size, color: "#c9b49a", look: "rock" }); } else { grow_palm(x, y, z, size, (2.6 + l * 1.4) * size, (l - 0.5) * 1.6); },
        2 => if k % 4 == 0 { grow_crystals(x, y, z, 2.4, "#a8dcff", "jelly"); } else { solid_tree(#{ x: x, y: y, z: z, w: 2.1 * size, h: (3.4 + l) * size, color: ["#3f8a7c", "#5fa89a"][k % 2], trunk: "#7a5a4c", seed: k, kind: "pine" }); },
        _ => grow_glowcap(x, y, z, 2.1 * size, (2.0 + l * 1.6) * size, l - 0.5, "#c8b8ff", ["#ff6fc8", "#5fd8ff", "#b88cff"][k % 3], "glow")
    }
}

// Where posts hold a piece up, as [x, z, how far over its lower end]
fn posts_of(k) { switch k { 2 | 13 => [[0, 0, 0.22]], 3 => [[0, 0, 0.7]], 4 => [[-0.146, 0.146, 0]], 5 => [[0.146, 0.146, 0]], 6 => [[0, 0, 0.22], [0, -1, 0.22]], 7 => [[0, 0.2, 0], [0, -1.2, 0]], 8 => [[0.5, -0.5, 1.6]], 9 => [[0.5, -0.5, 0.2], [1.15, -1.15, 1.2], [1.15, 0.15, 1.2]], 10 => [[0, 0, 0.06]], 17 => [[0, 0, -0.1]], 18 => [[0, -0.5, 0]], 20 => [[0, -0.5, 0.3]], _ => [[0, 0, 0]] } }

// One piece around 0, 0, 0, without what moves
fn draw_kind(k) {
    let c = paint_of(k);
    let pale = "#f4f6ff";
    let dark = mix(c, "#1a1440", 0.35);
    for w in ways_of(k) { if k != 11 && k != 21 && k != 17 { solid_track(w[0], #{ wide: 0.4, rail: 0.075, color: pale, floor: c }); } }
    switch k {
        0 => {
            for x in [-1, 1] { solid_can(#{ x: x * 0.3, y: 0.4, z: 0.12, w: 0.09, h: 0.85, round: 0.03, color: pale }); }
            solid_can(#{ x: 0, y: 1.02, z: 0.12, w: 1.02, h: 0.42, top: 0.05, sides: 6, turn: 30, color: c });
            solid_ball(#{ x: 0, y: 1.25, z: 0.12, size: 0.15, color: "#ff5f8f" });
            solid_block(#{ x: 0, y: 0.17, z: 0.4, w: 0.52, h: 0.5, d: 0.1, round: 0.05, color: dark });
        }
        8 => { solid_can(#{ x: 0.5, y: 0.95, z: -0.5, w: 0.16, h: 2.3, round: 0.05, color: pale }); solid_ball(#{ x: 0.5, y: 2.2, z: -0.5, size: 0.34, color: c }); }
        9 => {
            // A glass bowl that narrows to the hole
            solid_can(#{ x: 0.5, y: 1.13, z: -0.5, w: 0.5, h: 0.66, top: 3.9, color: fade("#bdf0ff", 0.3) });
            for i in 0..16 { let a = i * 0.3927; solid_block(#{ x: 0.5 + sin(a) * 0.97, y: 1.5, z: -0.5 + cos(a) * 0.97, w: 0.4, h: 0.09, d: 0.09, round: 0.04, turn: a * 57.2958, color: c }); }
        }
        10 => for i in 0..2 { solid_block(#{ x: 0, y: 0.1 + i * 0.13, z: -0.14 - i * 0.18, w: 0.3, h: 0.02, d: 0.07, tilt: 38, color: "#ffffff" }); },
        11 => {
            solid_can(#{ x: 0, y: -0.05, z: 0, w: 0.86, h: 0.12, round: 0.05, color: pale });
            solid_can(#{ x: 0, y: 0.0, z: 0, w: 0.7, h: 0.1, round: 0.05, color: c, look: "jelly" });
            for i in 0..3 { solid_can(#{ x: 0, y: -0.16 - i * 0.08, z: 0, w: 0.5 - i * 0.05, h: 0.04, round: 0.02, color: "#c9d0e8" }); }
        }
        12 => { for x in [-1, 1] { solid_can(#{ x: x * 0.34, y: 0.42, z: 0, w: 0.07, h: 1.0, round: 0.03, color: pale }); } solid_can(#{ x: 0, y: 0.92, z: 0, w: 0.07, h: 0.76, roll: 90, round: 0.03, color: pale }); }
        13 => { solid_block(#{ x: 0.36, y: 0.98, z: 0, w: 0.09, h: 0.08, d: 1.0, tilt: -20, round: 0.03, color: pale }); solid_can(#{ x: 0.36, y: 0.4, z: 0.42, w: 0.07, h: 1.3, color: pale }); solid_can(#{ x: 0.36, y: 0.3, z: -0.42, w: 0.07, h: 1.0, color: pale }); }
        14 => solid_can(#{ x: 0, y: 0.06, z: -0.36, w: 0.3, h: 0.24, round: 0.08, color: dark }),
        17 => {
            solid_track("w17", #{ wide: 0.4, rail: 0.075, color: pale, floor: c, from: 0, to: 0.4 });
            solid_track("w17", #{ wide: 0.4, rail: 0.075, color: pale, floor: c, from: track_long("w17") - 0.4 });
            solid_can(#{ x: 0, y: 1.1, z: 0, w: 0.6, h: 2.3, color: fade("#d8c8ff", 0.24) });
            for y in [0.02, 1.1, 2.3] { solid_can(#{ x: 0, y: y, z: 0, w: 0.68, h: 0.08, round: 0.03, color: if y == 1.1 { fade(c, 0.8) } else { c } }); }
            solid_can(#{ x: 0, y: 2.48, z: 0, w: 0.7, h: 0.3, top: 0.1, color: c });
        }
        18 => { for x in [-1, 1] { solid_block(#{ x: x * 0.36, y: 0.32, z: -0.5, w: 0.08, h: 0.95, d: 0.22, round: 0.03, color: pale }); } }
        19 => for i in 0..3 { for s in [-1, 1] { solid_block(#{ x: s * 0.07, y: 0.005, z: 0.3 - i * 0.28, w: 0.2, h: 0.03, d: 0.07, turn: s * -38, color: "#fff6a0", look: "glow" }); } },
        20 => { solid_can(#{ x: 0, y: 0.28, z: -0.5, w: 0.62, h: 0.12, roll: 90, round: 0.04, color: pale }); }
        21 => {
            solid_can(#{ x: 0, y: -0.02, z: 0, w: 0.7, h: 0.22, top: 1.3, round: 0.06, color: c });
            solid_can(#{ x: 0, y: 0.045, z: 0, w: 0.76, h: 0.1, color: "#5a2f9a" });
            for i in 0..4 { let t = turned(0.32, 0.32, i); solid_can(#{ x: t[0], y: 0.12, z: t[1], w: 0.1, h: 0.42, round: 0.04, color: pale }); solid_ball(#{ x: t[0], y: 0.35, z: t[1], size: 0.13, color: "#ff5f8f" }); }
        }
        22 => solid_tree(#{ x: 0, y: -0.14, z: 0, w: 1.0, h: 1.6, color: "#6fc04a", trunk: "#8a5a3c", seed: 5 }),
        23 => { solid_can(#{ x: 0, y: 0.4, z: 0, w: 0.1, h: 1.1, color: pale }); solid_can(#{ x: 0, y: -0.1, z: 0, w: 0.4, h: 0.1, round: 0.04, color: pale }); solid_ball(#{ x: 0, y: 1.05, z: 0, size: 0.42, color: "#ffe9a0", look: "glow" }); }
        24 => { solid_can(#{ x: 0, y: 0.5, z: 0, w: 0.07, h: 1.3, color: pale }); solid_can(#{ x: 0, y: -0.1, z: 0, w: 0.4, h: 0.1, round: 0.04, color: pale }); }
        _ => {}
    }
}

fn draw_track(look) {
    let list = this.pieces;
    let used = [];
    for p in list { if !used.contains(p[0]) { used.push(p[0]); } }
    for k in used { if model("kind" + k) { draw_kind(k); end_model(); } }
    // What's carried is drawn where the finger is, and everything else as one
    let up = if this.carry != () && this.carry.on { this.carry.i } else { -1 };
    let mark = this.mark * 100 + up + 1;
    if model("track", mark) {
        for i in 0..list.len() { if i != up { draw_piece(list[i], list, i); } }
        // (Something has to be in it)
        solid_block(#{ x: 0.5, y: -0.4, z: 0.5, w: 0.1, h: 0.1, d: 0.1, color: "#ffffff" });
        end_model();
    }
    solid_model("track", #{ x: 0, y: 0, z: 0 });
    for i in 0..list.len() {
        let p = list[i];
        if i == up {
            let c = this.carry; let q = p; q[1] = c.x; q[2] = c.z;
            let fine = this.trouble(q, list, i);
            for s in squares(q) { solid_block(#{ x: s[0] + 0.5, y: 0.03, z: s[1] + 0.5, w: 0.9, h: 0.04, d: 0.9, round: 0.02, color: if fine == "edge" { "#ff4f5f" } else { "#fff27a" }, look: "glow" }); }
            p = q;
            solid_model("kind" + p[0], #{ x: p[1] + 0.5, y: p[3] * 0.5 + 0.3, z: p[2] + 0.5, turn: p[4] * -90 });
        }
        if [11, 12, 13, 14, 17, 18, 20, 21, 24].contains(p[0]) { this.draw_moving(i, p, look); }
    }
    this.draw_marks(look);
}
fn draw_piece(p, list, me) {
    let k = p[0]; let y = p[3] * 0.5 + 0.14;
    solid_model("kind" + k, #{ x: p[1] + 0.5, y: y, z: p[2] + 0.5, turn: p[4] * -90 });
    if p[3] == 0 && ![3, 8, 9, 6].contains(k) { let s = posts_of(k)[0]; let t = turned(s[0], s[1], p[4]); solid_can(#{ x: p[1] + 0.5 + t[0], y: 0.03, z: p[2] + 0.5 + t[1], w: 0.3, h: 0.1, round: 0.03, color: "#e6eaf8" }); return; }
    if k > 21 && p[3] == 0 { return; }
    for s in posts_of(k) {
        let t = turned(s[0], s[1], p[4]);
        let x = p[1] + 0.5 + t[0]; let z = p[2] + 0.5 + t[1];
        // (A post stands on nothing but the table, so it's left out over another piece)
        let clear = true;
        let sq = [x.floor().to_int(), z.floor().to_int()];
        for i in 0..list.len() { if i != me && list[i][3] < p[3] && squares(list[i]).contains(sq) { clear = false; break; } }
        if !clear { continue; }
        let h = y + s[2] - 0.06;
        solid_can(#{ x: x, y: h / 2.0, z: z, w: 0.13, h: h, round: 0.03, color: "#e6eaf8" });
        solid_can(#{ x: x, y: 0.03, z: z, w: 0.36, h: 0.08, round: 0.03, color: "#c8d0ea" });
        if h > 1.4 { solid_can(#{ x: x, y: h * 0.55, z: z, w: 0.2, h: 0.09, round: 0.03, color: paint_of(k) }); }
    }
}

// What turns, tips, swings, or stands on a piece
fn draw_moving(i, p, look) {
    let x = p[1] + 0.5; let y = p[3] * 0.5 + 0.14; let z = p[2] + 0.5; let turn = p[4] * -90;
    let r = this.run;
    let c = paint_of(p[0]);
    switch p[0] {
        12 => {
            let on = changed("ring" + i, if r == () { 0 } else { r.goos.len() * 0 + this.rung_at(i) });
            let sway = on * wave(9.0, i) * 26.0;
            solid_can(#{ x: x, y: y + 0.66, z: z, w: 0.4, h: 0.34, top: 0.45, round: 0.06, turn: turn, tilt: sway, color: note_color(p[5]) });
            solid_can(#{ x: x, y: y + 0.52, z: z, w: 0.46, h: 0.07, round: 0.03, turn: turn, tilt: sway, color: "#fff3c0" });
        }
        13 => for q in 0..4 {
            let t = turned(0.36, 0.33 - q * 0.22, p[4]);
            let high = 0.42 + q * 0.07;
            solid_can(#{ x: x + t[0], y: y + 0.98 - q * 0.075 - high / 2.0, z: z + t[1], w: 0.09, h: high, round: 0.03, color: note_color(p[5] + 3 - q) });
        },
        14 => { let side = if r == () { 1 } else if r.turns[i] % 2 == 0 { 1 } else { -1 }; let t = turned(0.0, -0.18, p[4]); solid_block(#{ x: x + t[0], y: y + 0.12, z: z + t[1], w: 0.06, h: 0.24, d: 0.5, round: 0.03, turn: turn + glide("flap" + i, side * 38.0), color: "#ffffff" }); }
        17 => {
            // Little cups that go round and round
            let time = if r == () { 0.0 } else { r.time * 1.5 };
            for q in 0..4 { let h = ((time + q * 0.5) % 2.0); let t = turned(0.0, 0.0, p[4]); solid_can(#{ x: x, y: y + h - 0.02, z: z, w: 0.44, h: 0.06, round: 0.02, color: "#ffffff" }); }
        }
        18 => {
            let a = if r == () { 0.0 } else { r.time * 1.35 / 0.72 * 57.2958 };
            let t = turned(0.0, -0.5, p[4]);
            for s in [-1, 1] { let o = turned(s * 0.26, -0.5, p[4]); solid_can(#{ x: x + o[0], y: y + 0.78, z: z + o[1], w: 1.36, h: 0.05, roll: 90, turn: turn, round: 0.02, color: fade(c, 0.55) }); }
            for q in 0..8 { let b = (a + q * 45.0) * 0.0174533; let o = turned(0.0, -0.5 - sin(b) * 0.6, p[4]); solid_block(#{ x: x + o[0], y: y + 0.78 + cos(b) * 0.6, z: z + o[1], w: 0.5, h: 0.05, d: 0.26, round: 0.02, turn: turn, tilt: b * -57.2958 + 90.0, color: "#ffffff" }); }
            solid_can(#{ x: x + t[0], y: y + 0.78, z: z + t[1], w: 0.24, h: 0.76, roll: 90, turn: turn, round: 0.05, color: "#ffffff" });
        }
        20 => { let tip = if r == () { 0.0 } else { r.tips[i] }; let t = turned(0.0, -0.5, p[4]); solid_block(#{ x: x + t[0], y: y + 0.4, z: z + t[1], w: 0.36, h: 0.08, d: 1.86, round: 0.04, turn: turn, tilt: tip * -27.0, color: c }); }
        21 | 24 => {
            // A flag, which waves
            let t = if p[0] == 21 { turned(0.42, 0.42, p[4]) } else { [0.0, 0.0] };
            let high = if p[0] == 21 { 1.15 } else { 1.12 };
            if p[0] == 21 { solid_can(#{ x: x + t[0], y: y + 0.55, z: z + t[1], w: 0.055, h: 1.4, color: "#ffffff" }); }
            for q in 0..3 { solid_block(#{ x: x + t[0] + 0.12 + q * 0.15, y: y + high - 0.08 + wave(3.0, q * 0.9 + i) * 0.03 * q, z: z + t[1] + wave(3.0, q * 0.9 + 1.0 + i) * 0.03 * q, w: 0.17, h: 0.3 - q * 0.05, d: 0.04, round: 0.01, color: if p[6] == 2 { "#ff5f5f" } else if p[0] == 21 { "#ff5f8f" } else { c } }); }
        }
        _ => {}
    }
}
// Goes up each time somebody passes a bell, which sets it swinging
fn rung_at(i) { let n = 0; for g in this.run.goos { let w = this.run.ways[g.w]; if w.i == i && g.at == "roll" && g.s > 0.5 { n += 1 + g.who; } } n }
fn note_color(n) { ["#ff6f6f", "#ff9f4a", "#ffd23f", "#9fdc4a", "#4fd0a0", "#4fb8f0", "#7f8cff", "#d07ff0", "#ff7fc0", "#ff9f9f", "#ffd9a0"][min(n, 10)] }

// What helps while building: which piece is chosen, and where the next one goes
fn draw_marks(look) {
    for i in 0..this.gems.len() {
        let g = this.gems[i];
        let got = this.run != () && this.run.gems.len() > i && this.run.gems[i][3] == 1;
        if !got { solid_star(#{ x: g[0], y: g[1] + 0.05 + wave(2.0, i * 2.0) * 0.05, z: g[2], w: 0.44, h: 0.44, d: 0.15, turn: this.time * 60.0 % 360.0 + i * 50.0, color: "star", look: "glow" }); }
    }
    if this.run != () || !this.can_build() { return; }
    for m in this.misses { solid_goo(#{ name: "miss" + m[0], x: m[0], y: m[1], z: m[2], size: 0.34, foot: 0.4, color: "#ffffff", clear: 1.0, mood: "asleep", turn: this.yaw * 57.2958 }); }
    if this.chosen >= 0 && this.carry == () {
        let p = this.pieces[this.chosen];
        let color = if p[6] == 0 { "#fff27a" } else { "#c8c4dc" };
        let y = p[3] * 0.5 + tall(p[0]) * 0.5 + 0.55 + wave(3.0, 0.0) * 0.06;
        let all = squares(p); let mx = 0.0; let mz = 0.0;
        for s in all { mx += (s[0] + 0.5) / all.len(); mz += (s[1] + 0.5) / all.len(); solid_block(#{ x: s[0] + 0.5, y: 0.035, z: s[1] + 0.5, w: 0.98, h: 0.05, d: 0.98, round: 0.02, color: color, look: "glow" }); }
        solid_can(#{ x: mx, y: y, z: mz, w: 0.34, h: 0.34, top: 0.0, roll: 180, color: color, look: "glow" });
    }
    if this.keys && this.chosen < 0 { solid_block(#{ x: this.cur[0] + 0.5, y: 0.035, z: this.cur[1] + 0.5, w: 0.98, h: 0.05, d: 0.98, round: 0.02, color: "#ffffff", look: "glow" }); }
    let e = this.next_end();
    if e != () && e[0] >= 0 && e[1] >= 0 && e[0] < this.wide && e[1] < this.deep {
        // Arrows that run on from the open end
        let y = e[3] * 0.5 + 0.2;
        for q in 0..2 {
            let far = (wave(1.6, 0.0) + 1.0) * 0.07 + q * 0.26;
            for s in [-1, 1] { let t = turned(s * 0.09, 0.3 - far, e[2]); solid_block(#{ x: e[0] + 0.5 + t[0], y: y, z: e[1] + 0.5 + t[1], w: 0.27, h: 0.07, d: 0.09, round: 0.02, turn: e[2] * -90 + s * -42, color: "#ffffff", look: "glow" }); }
        }
    }
}

fn draw_goos() {
    if this.run == () {
        // Whoever waits at the start
        for i in 0..this.pieces.len() { let p = this.pieces[i]; if p[0] == 0 { let t = turned(0.0, 0.16, p[4]); let l = goo_look(if p[6] == 2 { 7 } else { 0 }); solid_goo(#{ name: "wait" + i, x: p[1] + 0.5 + t[0], y: p[3] * 0.5 + 0.36, z: p[2] + 0.5 + t[1], size: 0.36, foot: 0.2, color: l.color, eyes: l.eyes ?? "round", wears: l.wears, turn: p[4] * -90 + 180, mood: "happy" }); } }
        return;
    }
    for g in this.run.goos {
        if g.at == "lost" { continue; }
        let l = goo_look(if g.team == 2 { 7 } else { g.who });
        let v = if g.at == "roll" { g.v } else { distance(0, 0, g.vx, g.vz) };
        let map = #{ name: "goo" + g.who, x: g.x, y: g.y, z: g.z, size: 0.36, foot: 0.0, loose: 0.5, color: l.color, eyes: l.eyes ?? "round", turn: this.yaw * 57.2958 };
        if g.at == "cup" { map.mood = "joy"; map.foot = 0.4; map.wears = l.wears; map.y = g.y + abs(sin(g.since * 6.0)) * 0.22 * max(1.0 - g.since * 0.4, 0.0); }
        else if g.at == "nap" { map.mood = if g.since < 0.6 { "dizzy" } else { "asleep" }; map.foot = 0.5; map.wears = l.wears; }
        else {
            // It rolls the way it goes
            let dx = if g.at == "roll" { g.ax } else { g.vx }; let dz = if g.at == "roll" { g.az } else { g.vz };
            map.turn = atan(dx, dz) * 57.2958;
            map.tilt = g.rolled / 0.18 * 57.2958 % 360.0;
            map.mood = if g.at == "air" { "surprised" } else if g.dizzy > 0.0 { "dizzy" } else if abs(v) > 3.0 { "joy" } else { "happy" };
            map.marks = "stripes"; map.mark = mix(l.color, "#ffffff", 0.45);
        }
        solid_goo(map);
    }
}

/* ---- Words and buttons ---- */

fn round_box(s, on) { rect(s.x, s.y, s.w, s.h, min(s.w, s.h) * 0.34, if on { paint("button") } else { paint("shade") }); }
fn draw_words() {
    let h = view_height();
    if this.trek.screen == "home" { this.draw_home(); this.draw_note(0.2); return; }
    if this.trek.screen == "end" {
        let race = this.rival == 1;
        let title = if race { "You won the race!" } else if this.won == 3 { "Perfect roll!" } else { "Into the cup!" };
        let says = if race { let t = (this.lead * 10.0).round().to_int(); "Faster than Zip by " + t / 10 + "." + t % 10 + " s" } else if this.won < 3 { "Roll through both stars for all three." } else { "Both stars, and home." };
        this.draw_trek_end(#{ title: title, good: true, stars: this.won, goo: "hero", says: says });
        return;
    }
    if this.talking() { return; }
    let title = if this.mode == "puzzle" { this.name } else if this.mode == "free" { "Table " + (this.at + 1) } else { "Sent to you" };
    badge(title, 0.18, 0.045, if this.mode == "puzzle" || this.run != () { 0.64 } else { 0.64 });
    let list = this.shelf_list();
    for s in this.spots() {
        let mx = s.x + s.w / 2.0; let my = s.y + s.h / 2.0;
        switch s.id {
            "tables" => { round_box(s, false); for i in 0..4 { rect(s.x + 0.027 + (i % 2) * 0.036, s.y + 0.027 + (i / 2) * 0.036, 0.03, 0.03, 0.007, "light"); } }
            "map" => draw_map_button(s),
            "home" => { round_box(s, false); sign("arrow", s.x + 0.028, s.y + 0.028, 0.064, 0.064, "light", 180); }
            "ride" => { round_box(s, this.ride); goo(#{ name: "ride", x: s.x + 0.022, y: s.y + 0.02, size: 0.076, color: goo_look(max(this.who, 0)).color, mood: "joy" }); }
            "hint" => { round_box(s, false); oval(s.x + 0.032, s.y + 0.022, 0.056, 0.056, "#ffe45c"); rect(s.x + 0.047, s.y + 0.078, 0.026, 0.02, 0.005, "light"); }
            "closer" | "further" => { round_box(s, false); let r = 0.052; ring(mx - r / 2.0 - 0.006, my - r / 2.0 - 0.006, r, r, 0.009, "light"); line(mx + 0.018, my + 0.018, mx + 0.034, my + 0.034, 0.012, "light"); line(mx - 0.017, my - 0.006, mx + 0.005, my - 0.006, 0.007, "light"); if s.id == "closer" { line(mx - 0.006, my - 0.017, mx - 0.006, my + 0.005, 0.007, "light"); } }
            "count" => { round_box(s, false); goo(#{ name: "count", x: s.x + 0.012, y: s.y + 0.028, size: 0.06, color: "hero", mood: "happy" }); text("" + this.count, s.x + 0.09, my + 0.002, 0.056, "light"); }
            "land" => { round_box(s, false); sign(["leaf", "sun", "gem", "moon"][this.land], s.x + 0.028, s.y + 0.028, 0.064, 0.064, ["#8fdc5a", "#ffc83d", "#a8e0ff", "#d8c8ff"][this.land]); }
            "copy" => draw_button(s, "Make a copy"),
            "roll" => {
                let stop = this.run != ();
                rect(s.x, s.y, s.w, s.h, 0.055, if stop { paint("bad") } else { paint("good") });
                if stop { rect(mx - 0.026, my - 0.026, 0.052, 0.052, 0.01, "light"); } else { sign("arrow", mx - 0.045, my - 0.045, 0.09, 0.09, "light"); }
            }
            "turn" => { round_box(s, true); tube([[mx - 0.032, my + 0.018], [mx - 0.03, my - 0.024], [mx + 0.012, my - 0.034], [mx + 0.032, my - 0.006]], 0.013, "light"); sign("arrow", mx + 0.006, my - 0.012, 0.05, 0.05, "light", 100); }
            "up" => { round_box(s, true); sign("arrow", mx - 0.036, my - 0.036, 0.072, 0.072, "light", -90); }
            "down" => { round_box(s, true); sign("arrow", mx - 0.036, my - 0.036, 0.072, 0.072, "light", 90); }
            "off" => { round_box(s, true); rect(mx - 0.027, my - 0.016, 0.054, 0.054, 0.012, "light"); rect(mx - 0.034, my - 0.034, 0.068, 0.013, 0.006, "light"); for q in 0..3 { line(mx - 0.013 + q * 0.013, my - 0.004, mx - 0.013 + q * 0.013, my + 0.026, 0.005, paint("button")); } }
            "note" => { round_box(s, true); rect(mx - 0.03, my - 0.03, 0.06, 0.06, 0.02, note_color(this.pieces[this.chosen][5])); text(["C", "D", "E", "F", "G", "A", "B", "C"][this.pieces[this.chosen][5]], mx, my + 0.002, 0.048, "ink"); }
            "less" | "more" => { rect(s.x, s.y, s.w, s.h, 0.03, paint("shade")); sign("arrow", mx - 0.027, my - 0.027, 0.054, 0.054, "light", if s.id == "more" { 0 } else { 180 }); }
            _ => if s.id.starts_with("piece") {
                let n = parse_int(s.id.sub_string(5));
                let one = list[n];
                let left = one[1] > 0;
                rect(s.x, s.y, s.w, s.h, 0.032, if this.keys && this.pick == n { "#fff6c8f2" } else { paint("panel") });
                let c = if left { paint_of(one[0]) } else { "#b8b4c8" };
                icon(one[0], s.x + 0.02, s.y + 0.012, s.w - 0.04, c);
                text(kind_name(one[0]), mx, s.y + 0.151, fits(kind_name(one[0]), s.w - 0.01, 0.034), "ink");
                if this.tray != () { for q in 0..min(one[1], 5) { plain_oval(mx - min(one[1], 5) * 0.011 + q * 0.022 + 0.002, s.y + 0.176, 0.018, 0.018, paint("button")); } if !left { text("used", mx, s.y + 0.186, 0.026, "#6d6286"); } }
            }
        }
    }
    if this.run == () && this.mode == "puzzle" { let left = 0; for t in this.tray { left += t[1]; } if this.rival == 1 && this.tries == 0 { hint("Beat Zip to the cup", 0.2); } }
    if this.run != () && this.run.starts.len() > 0 && this.mode == "puzzle" && this.gems.len() > 0 { star_badge(min(this.run.got, 2) + if this.run.home > 0 { 1 } else { 0 }, 0.37, 0.15, 0.26); }
    // (Under the buttons for coming closer)
    this.draw_note(0.42);
}

// A piece as a small picture
fn icon(k, x, y, s, c) {
    let at = |a, b| [x + a * s, y + b * s];
    let w = s * 0.13;
    let dark = mix(c, "#1a1440", 0.4);
    let path = switch k {
        1 => [[0.05, 0.55], [0.95, 0.55]], 2 => [[0.05, 0.36], [0.35, 0.4], [0.65, 0.66], [0.95, 0.7]], 3 => [[0.05, 0.16], [0.38, 0.2], [0.62, 0.82], [0.95, 0.86]],
        4 => [[0.68, 0.95], [0.68, 0.42], [0.18, 0.42]], 5 => [[0.32, 0.95], [0.32, 0.42], [0.82, 0.42]], 6 => [[0.03, 0.76], [0.28, 0.7], [0.5, 0.3], [0.72, 0.7], [0.97, 0.76]],
        10 => [[0.03, 0.8], [0.4, 0.78], [0.66, 0.46]], 20 => [[0.05, 0.3], [0.95, 0.66]], 14 => [[0.5, 0.95], [0.5, 0.5]], 16 => [[0.5, 0.5], [0.5, 0.08]], _ => ()
    };
    if path != () { let line = []; for p in path { line.push([x + p[0] * s, y + p[1] * s]); } tube(line, w, c); }
    switch k {
        0 => { triangle(x + 0.12 * s, y + 0.05 * s, 0.76 * s, 0.34 * s, c); for q in [0.24, 0.7] { rect(x + q * s, y + 0.38 * s, 0.07 * s, 0.56 * s, 0.004, dark); } goo(#{ name: "icon start", x: x + 0.32 * s, y: y + 0.5 * s, size: 0.38 * s, color: "hero" }); }
        4 => sign("arrow", x + 0.0 * s, y + 0.25 * s, 0.34 * s, 0.34 * s, dark, 180),
        5 => sign("arrow", x + 0.66 * s, y + 0.25 * s, 0.34 * s, 0.34 * s, dark),
        7 => { tube([[x, y + 0.86 * s], [x + s, y + 0.86 * s]], w, c); ring(x + 0.18 * s, y + 0.14 * s, 0.64 * s, 0.76 * s, w, c); }
        8 => for q in 0..3 { ring(x + 0.12 * s, y + (0.1 + q * 0.24) * s, 0.76 * s, 0.32 * s, w * 0.8, if q % 2 == 0 { c } else { dark }); },
        9 => { oval(x + 0.04 * s, y + 0.1 * s, 0.92 * s, 0.5 * s, c); ring(x + 0.2 * s, y + 0.2 * s, 0.6 * s, 0.3 * s, w * 0.5, "light"); oval(x + 0.4 * s, y + 0.3 * s, 0.2 * s, 0.12 * s, dark); tube([[x + 0.5 * s, y + 0.62 * s], [x + 0.5 * s, y + 0.9 * s]], w, c); }
        10 => for q in 0..3 { oval(x + (0.72 + q * 0.1) * s, y + (0.3 - q * 0.06 + q * q * 0.04) * s, 0.07 * s, 0.07 * s, dark); },
        11 => { oval(x + 0.1 * s, y + 0.36 * s, 0.8 * s, 0.26 * s, c); for q in 0..3 { ring(x + 0.26 * s, y + (0.56 + q * 0.1) * s, 0.48 * s, 0.14 * s, w * 0.4, dark); } sign("arrow", x + 0.34 * s, y + 0.02 * s, 0.32 * s, 0.32 * s, dark, -90); }
        12 => { rect(x + 0.3 * s, y + 0.14 * s, 0.4 * s, 0.5 * s, 0.18 * s, c); rect(x + 0.18 * s, y + 0.56 * s, 0.64 * s, 0.16 * s, 0.07 * s, c); oval(x + 0.41 * s, y + 0.7 * s, 0.18 * s, 0.18 * s, dark); }
        13 => { rect(x + 0.06 * s, y + 0.12 * s, 0.88 * s, 0.1 * s, 0.01, dark); for q in 0..4 { rect(x + (0.12 + q * 0.21) * s, y + 0.24 * s, 0.13 * s, (0.62 - q * 0.1) * s, 0.01, note_color(q * 2)); } }
        14 => { tube([[x + 0.5 * s, y + 0.6 * s], [x + 0.46 * s, y + 0.4 * s], [x + 0.1 * s, y + 0.36 * s]], w, c); tube([[x + 0.5 * s, y + 0.6 * s], [x + 0.54 * s, y + 0.4 * s], [x + 0.9 * s, y + 0.36 * s]], w, c); }
        15 => { tube([[x + 0.03 * s, y + 0.5 * s], [x + 0.97 * s, y + 0.5 * s]], w, c); tube([[x + 0.5 * s, y + 0.03 * s], [x + 0.5 * s, y + 0.97 * s]], w, dark); }
        16 => { tube([[x + 0.1 * s, y + 0.72 * s], [x + 0.46 * s, y + 0.68 * s], [x + 0.5 * s, y + 0.4 * s]], w, c); tube([[x + 0.9 * s, y + 0.72 * s], [x + 0.54 * s, y + 0.68 * s], [x + 0.5 * s, y + 0.4 * s]], w, c); }
        17 => { rect(x + 0.3 * s, y + 0.08 * s, 0.4 * s, 0.86 * s, 0.06 * s, fade(c, 0.55)); sign("arrow", x + 0.28 * s, y + 0.26 * s, 0.44 * s, 0.44 * s, dark, -90); }
        18 => { ring(x + 0.1 * s, y + 0.1 * s, 0.8 * s, 0.8 * s, w * 0.8, c); for q in 0..4 { let a = q * 0.785; line(x + (0.5 - sin(a) * 0.36) * s, y + (0.5 - cos(a) * 0.36) * s, x + (0.5 + sin(a) * 0.36) * s, y + (0.5 + cos(a) * 0.36) * s, w * 0.4, dark); } }
        19 => { sign("arrow", x + 0.02 * s, y + 0.24 * s, 0.54 * s, 0.54 * s, c); sign("arrow", x + 0.42 * s, y + 0.24 * s, 0.54 * s, 0.54 * s, dark); }
        20 => triangle(x + 0.32 * s, y + 0.5 * s, 0.36 * s, 0.4 * s, dark),
        21 => { rect(x + 0.14 * s, y + 0.5 * s, 0.72 * s, 0.38 * s, 0.14 * s, c); oval(x + 0.14 * s, y + 0.42 * s, 0.72 * s, 0.2 * s, dark); line(x + 0.72 * s, y + 0.5 * s, x + 0.72 * s, y + 0.08 * s, w * 0.35, "#8a86a0"); rect(x + 0.74 * s, y + 0.06 * s, 0.24 * s, 0.18 * s, 0.03 * s, "#ff5f8f"); }
        22 => { rect(x + 0.42 * s, y + 0.55 * s, 0.16 * s, 0.38 * s, 0.01, "#8a5a3c"); oval(x + 0.12 * s, y + 0.06 * s, 0.76 * s, 0.6 * s, c); }
        23 => { rect(x + 0.45 * s, y + 0.4 * s, 0.1 * s, 0.52 * s, 0.01, "#8a86a0"); oval(x + 0.25 * s, y + 0.04 * s, 0.5 * s, 0.5 * s, c); }
        24 => { rect(x + 0.2 * s, y + 0.08 * s, 0.08 * s, 0.86 * s, 0.01, "#8a86a0"); rect(x + 0.28 * s, y + 0.12 * s, 0.58 * s, 0.36 * s, 0.02, c); }
        _ => {}
    }
}

fn draw_home() {
    if this.talking() { return; }
    text("Marble Run", 0.505, 0.125, 0.135, fade("#1a1440", 0.5));
    text("Marble Run", 0.5, 0.118, 0.135, "light");
    for s in this.spots() {
        if s.id == "build" { draw_button(s, "Build a track", paint("button"), true); }
        if s.id == "map" { draw_button(s, "Puzzles and races", paint("good"), true); }
    }
}

// Every table, as a small plan seen from above
fn draw_tables() {
    let h = view_height();
    camera(0, 6, 9, 0, 0, 0, 45);
    let look = content("lands")[0];
    sky("#7f6fe8", "#ffc8e8"); sunlight(-0.4, 0.8, 0.4, 1);
    solid_block(#{ x: 0, y: -4.0, z: 0, w: 160, h: 1, d: 160, color: "#a99cf0" });
    text("Your tables", 0.5, 0.11, 0.085, "light");
    let ideas = content("ideas");
    for s in this.spots() {
        if s.id.starts_with("slot") {
            let i = parse_int(s.id.sub_string(4));
            let code = this.tables[i];
            rect(s.x, s.y, s.w, s.h, 0.04, paint("panel"));
            text("" + (i + 1), s.x + 0.035, s.y + 0.036, 0.042, paint("soft"));
            if code == "" { sign("cross", s.x + 0.105, s.y + 0.1, 0.08, 0.08, "#b8b0d8", 45); text("Empty", s.x + s.w / 2.0, s.y + 0.24, 0.042, paint("soft")); continue; }
            let t = unpack(code);
            if t == () { continue; }
            let one = 0.0215;
            rect(s.x + 0.0375, s.y + 0.062, one * 10, one * 10, 0.012, content("lands")[t.land].edge);
            for p in t.pieces { for q in squares(p) { plain_rect(s.x + 0.0375 + q[0] * one + 0.0015, s.y + 0.062 + q[1] * one + 0.0015, one - 0.003, one - 0.003, paint_of(p[0])); } }
            text(t.pieces.len() + if t.pieces.len() == 1 { " piece" } else { " pieces" }, s.x + 0.175, s.y + 0.036, 0.032, paint("ink"));
        } else if s.id.starts_with("idea") {
            let i = ideas[parse_int(s.id.sub_string(4))];
            rect(s.x, s.y, s.w, s.h, 0.035, paint("shade"));
            icon(kind_named(i.sign), s.x + 0.1, s.y + 0.012, 0.09, paint_of(kind_named(i.sign)));
            text(i.name, s.x + s.w / 2.0, s.y + 0.13, fits(i.name, s.w - 0.02, 0.036), "light");
        } else { draw_button(s, "Back"); }
    }
    text("Or start from one of these", 0.5, 0.925, 0.045, "light");
    this.draw_note(0.16);
}

fn draw_map(look) {
    let h = view_height();
    camera(0, 13, 13, 0, 0, 0.6, 43);
    sky(look.sky[0], look.sky[1]); haze(look.sky[1], 24, 60); sunlight(look.sun[0], look.sun[1], look.sun[2], look.sun[3]);
    if model("map" + this.trek.page) {
        solid_block(#{ x: 0, y: -1.5, z: 0, w: 160, h: 3, d: 160, color: look.ground, look: look.ground_look });
        for i in 0..46 { let a = i * 2.4; let r = 3.4 + (i % 9) * 1.35; let x = sin(a) * r; let z = cos(a) * r * 1.1; if abs(x) > 3.2 || z < -5.5 { stand(this.trek.page, x, 0.0, z, 0.55 + luck(i) * 0.4, i, look); } }
        end_model();
    }
    solid_model("map" + this.trek.page, #{ x: 0, y: 0, z: 0 });
    this.draw_trek();
    // Zip waits at the races
    let places = this.trek_map().places;
    for q in [3, 7] { let p = places[q]; goo_wearing(#{ name: "zip" + q, x: p[0] + 0.045, y: p[1] - 0.115, size: 0.08, color: goo_look(7).color, eyes: "slits", mood: "happy" }, ["crown"]); }
}

/* ---- A demo: it puts every missing piece back, one after another down the track, and rides along ---- */

fn watch_start() { this.trek_away(); }
fn next_press() {
    let next = this.trek_demo(); if next != () { return next; }
    if this.run != () { return if this.ride { () } else { #{ act: ["spot", "ride"], aim: 0.5 } }; }
    if this.tries > 0 { return "next"; }
    let there = this.pieces.map(|p| p.extract(0, 5));
    for f in this.fix {
        if there.contains(f.extract(0, 5)) { continue; }
        let list = this.shelf_list(); let i = 0; while list[i][0] != f[0] { i += 1; }
        if i < this.shelf || i > this.shelf + 4 { return #{ act: ["spot", "more"], aim: 0.4, rest: 0.3 }; }
        return #{ act: ["spot", "piece" + i], aim: 1.0, rest: 0.7 };
    }
    #{ act: ["spot", "roll"], aim: 0.9 }
}
