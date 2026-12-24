// Bridges. A level is how wide and how high it is, then for each island its column, its row, and how many bridges it wants,
// and after `-` how many bridges the answer has along each way. Ways go from each island to the next one on its right, and
// then to the next one below it. `set` is how many bridges the player has along each, 0 to 2. `ways` has the two islands of
// each way, `crossed` the ways that cross it, and `beside` the ways at each island.

fn theme() { #{ button: "#f0643c", good: "#2f9e55", star: "#ffd23f", path: "#d8fbff", panel: "#fffffff4", shade: "#083c52d8" } }
fn journey() { #{ pages: content("lagoons").map(|s| s.name), each: 10, wild: "Far isles", more: "To the far isles" } }
fn lagoon_now() { let all = content("lagoons"); if this.on_map() { all[this.trek.page] } else { let n = this.trek.level; all[if n > trek_last() || n == 0 { this.setup % 4 } else { trek_page(n) }] } }

fn start(puzzle) {
    let game = new_board();
    game.w = 1; game.h = 1; game.isles = []; game.ways = []; game.crossed = []; game.beside = []; game.set = []; game.right = []; game.press = (); game.holds = false;
    game.begin(1); game.trek.screen = "map"; game.talk = []; game.told = []; game.tell("start");
    game
}

/* ---- The board ---- */

fn set_up(text, way) {
    let w = parse_int(text.sub_string(0, 1)); let h = parse_int(text.sub_string(1, 1)); let two = text.sub_string(2).split("-");
    let isles = []; let ways = []; let right = []; let set = [];
    for i in 0..two[0].len() / 3 { isles.push([parse_int(two[0].sub_string(i * 3, 1)), parse_int(two[0].sub_string(i * 3 + 1, 1)), parse_int(two[0].sub_string(i * 3 + 2, 1))]); }
    let beside = []; for i in isles { beside.push([]); }
    for i in 0..isles.len() {
        let a = isles[i];
        if i + 1 < isles.len() && isles[i + 1][1] == a[1] { ways.push([i, i + 1]); }
        for j in i + 1..isles.len() { if isles[j][0] == a[0] { ways.push([i, j]); break; } }
    }
    for c in two[1].to_chars() { right.push(parse_int("" + c)); set.push(0); }
    let crossed = [];
    for k in 0..ways.len() {
        for i in ways[k] { beside[i].push(k); }
        let a = isles[ways[k][0]]; let b = isles[ways[k][1]]; let over = [];
        for j in 0..ways.len() {
            let c = isles[ways[j][0]]; let d = isles[ways[j][1]];
            if a[1] == b[1] && c[0] == d[0] && a[0] < c[0] && c[0] < b[0] && c[1] < a[1] && a[1] < d[1] || a[0] == b[0] && c[1] == d[1] && c[0] < a[0] && a[0] < d[0] && a[1] < c[1] && c[1] < b[1] { over.push(j); }
        }
        crossed.push(over);
    }
    for i in 0..isles.len() { let at = turned(isles[i][0], isles[i][1], w, h, way); isles[i][0] = at[0]; isles[i][1] = at[1]; }
    this.w = if way >= 4 { h } else { w }; this.h = if way >= 4 { w } else { h };
    this.isles = isles; this.ways = ways; this.crossed = crossed; this.beside = beside; this.right = right; this.set = set; this.press = (); this.holds = false;
}
fn need(i) { let n = this.isles[i][2]; for k in this.beside[i] { n -= this.set[k]; } n }
fn far_end(k, i) { let two = this.ways[k]; if two[0] == i { two[1] } else { two[0] } }
// Every island that can be walked to from one
fn group(from) {
    let seen = [from]; let at = 0;
    while at < seen.len() { let i = seen[at]; at += 1; for k in this.beside[i] { if this.set[k] > 0 { let to = this.far_end(k, i); if !seen.contains(to) { seen.push(to); } } } }
    seen
}
fn is_done() { for i in 0..this.isles.len() { if this.need(i) != 0 { return false; } } this.group(0).len() == this.isles.len() }

fn take_back(step) { this.set[step[0]] = step[1]; }
// One more bridge along a way, and none again after two
fn build(k) {
    let n = (this.set[k] + 1) % 3;
    if n == 1 { for j in this.crossed[k] { if this.set[j] > 0 { this.say("Bridges can't cross each other."); sound("no"); shake(0.15); return true; } } }
    this.past.push([k, this.set[k]]); this.set[k] = n; this.says_time = 0.0;
    sound(if n == 0 { "back" } else { "plank" }); if n > 0 { this.cheer(k); }
    this.after_step();
    true
}
// Islands that now have all they want are glad
fn cheer(k) { let at = this.place(); for i in this.ways[k] { if this.need(i) == 0 { let p = this.isle_at(i, at); burst(p[0], p[1], "star", 9); sound("glad"); } } }
fn do_step(tip) { let k = tip.set[0][0]; this.past.push([k, this.set[k]]); this.set[k] = tip.set[0][1]; sound(if tip.why == "mistake" { "back" } else { "plank" }); if tip.why != "mistake" { this.cheer(k); } this.after_step(); }

/* ---- Hints: the easiest step there is, and why ---- */

// How many more bridges there's room for along a way: none across another one, two at most, and no more than its ends want
fn room(k) {
    for j in this.crossed[k] { if this.set[j] > 0 { return 0; } }
    max(min(2 - this.set[k], min(this.need(this.ways[k][0]), this.need(this.ways[k][1]))), 0)
}
// The same when no islands may be cut off: as many as finish everyone they join, with others left out there, are one too many
fn room_together(k) {
    let room = this.room(k); if room == 0 { return 0; }
    this.set[k] += room; let all = this.group(this.ways[k][0]); let shut = all.len() < this.isles.len();
    if shut { for i in all { if this.need(i) > 0 { shut = false; break; } } }
    this.set[k] -= room;
    if shut { room - 1 } else { room }
}
// Whether one more bridge along a way leaves some island with too little room
fn is_too_many(k) {
    this.set[k] += 1; let short = false; let rooms = []; for j in 0..this.ways.len() { rooms.push(-1); }
    for i in 0..this.isles.len() {
        let left = this.need(i);
        for j in this.beside[i] { if left <= 0 { break; } if rooms[j] < 0 { rooms[j] = this.room_together(j); } left -= rooms[j]; }
        if left > 0 { short = true; break; }
    }
    this.set[k] -= 1;
    short
}
// The first island that must have a bridge somewhere, given how much room its ways have: [island, way, how many then, room elsewhere]
fn must(rooms) {
    for i in 0..this.isles.len() {
        let need = this.need(i); if need <= 0 { continue; }
        let all = 0; for k in this.beside[i] { all += rooms[k]; }
        for k in this.beside[i] { let least = need - (all - rooms[k]); if least > 0 && rooms[k] > 0 { return [i, k, this.set[k] + min(least, rooms[k]), all - rooms[k]]; } }
    }
    ()
}
fn some_bridges(n) { if n == 0 { "none" } else { "only " + n } }
fn find_step() {
    for k in 0..this.set.len() { if this.set[k] > this.right[k] { return #{ why: "mistake", says: if this.right[k] == 0 { "There can't be a bridge here, or the rest won't work out. Take it away?" } else { "One bridge is enough here, or the rest won't work out. Take one away?" }, set: [[k, this.right[k]]], look: [], no: [] }; } }
    let rooms = []; for k in 0..this.ways.len() { rooms.push(this.room(k)); }
    for i in 0..this.isles.len() {
        let need = this.need(i); if need <= 0 { continue; }
        let all = 0; let first = -1; for k in this.beside[i] { all += rooms[k]; if first < 0 && rooms[k] > 0 { first = k; } }
        if need == all { return #{ why: "all", says: "This " + this.isles[i][2] + " still wants " + need + ", and that's all the room there is around it.", set: [[first, this.set[first] + rooms[first]]], look: [i], no: [] }; }
    }
    let one = this.must(rooms);
    if one != () { return #{ why: "rest", says: "This " + this.isles[one[0]][2] + " still wants " + this.need(one[0]) + ", and its other ways have room for " + some_bridges(one[3]) + ". The rest goes here.", set: [[one[1], one[2]]], look: [one[0]], no: [] }; }
    let less = []; for k in 0..rooms.len() { less.push(if rooms[k] == 0 { 0 } else { this.room_together(k) }); }
    one = this.must(less);
    if one != () { return #{ why: "alone", says: "At the cross, " + (if this.fewer(one, rooms, less) == 1 { "a bridge" } else { "two bridges" }) + " would cut islands off from the rest. So this " + this.isles[one[0]][2] + " needs one here.", set: [[one[1], one[2]]], look: [one[0]], no: this.beside[one[0]].filter(|k| less[k] < rooms[k]) }; }
    let last = []; for k in 0..rooms.len() { last.push(if less[k] > 0 && this.is_too_many(k) { 0 } else { less[k] }); }
    one = this.must(last);
    if one != () { return #{ why: "short", says: "One more at the cross would leave an island short. So this " + this.isles[one[0]][2] + " needs one here.", set: [[one[1], one[2]]], look: [one[0]], no: this.beside[one[0]].filter(|k| last[k] < rooms[k]) }; }
    ()
}
// How many bridges it would take to cut islands off, for the words of a hint
fn fewer(one, rooms, less) { for k in this.beside[one[0]] { if less[k] < rooms[k] { return rooms[k]; } } 1 }

fn words_now() {
    let n = this.trek.level;
    if this.past.len() == 0 && n > 0 && n < 5 { return content("first")[n - 1]; }
    let left = 0; for i in 0..this.isles.len() { let need = this.need(i); if need < 0 { return "An island has more bridges than it wants."; } if need > 0 { left += 1; } }
    if left > 0 { "" + left + if left == 1 { " island still wants" } else { " islands still want" } + " bridges." } else { "Every island has its bridges, but they don't all hang together yet." }
}
fn host_joy() { "Now everybody can visit everybody!" }

/* ---- What the player does ---- */

fn more_spots() { [] }
fn other_spot(id) { false }
// The middle of the first square, and how large a square is
fn place() { let s = min(min(0.94 / this.w, 0.97 / this.h), 0.19); [0.5 - (this.w - 1) * s / 2.0, 0.8 - (this.h - 1) * s / 2.0, s] }
fn isle_at(i, at) { let one = this.isles[i]; [at[0] + one[0] * at[2], at[1] + one[1] * at[2]] }
fn isle_near(x, y) { let at = this.place(); let best = -1; let near = at[2] * 0.52; for i in 0..this.isles.len() { let p = this.isle_at(i, at); let far = distance(x, y, p[0], p[1]); if far < near { near = far; best = i; } } best }
fn way_near(x, y) {
    let at = this.place(); let best = -1; let near = at[2] * 0.5;
    for k in 0..this.ways.len() {
        let a = this.isle_at(this.ways[k][0], at); let b = this.isle_at(this.ways[k][1], at);
        let far = distance(x, y, limit(x, min(a[0], b[0]), max(a[0], b[0])), limit(y, min(a[1], b[1]), max(a[1], b[1])));
        if far < near { near = far; best = k; }
    }
    best
}
// The way from an island up, right, down, or left (0 to 3), or -1
fn way_from(i, way) {
    let a = this.isles[i];
    for k in this.beside[i] { let b = this.isles[this.far_end(k, i)]; let to = if b[0] == a[0] { if b[1] < a[1] { 0 } else { 2 } } else if b[0] > a[0] { 1 } else { 3 }; if to == way { return k; } }
    -1
}
// `press` is the island a finger came down on, or -1, where that was, and where it is now
fn on_press(x, y) {
    if this.trek.screen != "play" || this.talking() || this.won > 0 { return false; }
    let i = this.isle_near(x, y); if i < 0 && this.way_near(x, y) < 0 { return false; }
    this.press = [i, x, y, x, y]; this.holds = false;
    true
}
fn on_move(x, y) { if this.press == () { return false; } this.press[3] = x; this.press[4] = y; true }
fn pulled() { let p = this.press; let dx = p[3] - p[1]; let dy = p[4] - p[2]; if p[0] < 0 || distance(0, 0, dx, dy) < this.place()[2] * 0.4 { -1 } else { this.way_from(p[0], if abs(dx) > abs(dy) { if dx > 0.0 { 1 } else { 3 } } else if dy > 0.0 { 2 } else { 0 }) } }
fn on_release(x, y) {
    if this.press == () { return false; }
    this.press[3] = x; this.press[4] = y; let p = this.press; let k = this.pulled(); this.press = ();
    if k >= 0 { this.pick = -1; return this.build(k); }
    if distance(x, y, p[1], p[2]) > this.place()[2] * 0.4 { return true; }
    if p[0] < 0 { this.pick = -1; return this.build(this.way_near(x, y)); }
    // An island, and then one beside it, are joined
    if this.pick >= 0 && this.pick != p[0] { for k in this.beside[this.pick] { if this.far_end(k, this.pick) == p[0] { this.pick = -1; return this.build(k); } } }
    this.pick = if this.pick == p[0] { -1 } else { p[0] }; sound("tap");
    true
}
// The arrows go from island to island, and build bridges while one is held
fn board_key(key) {
    let way = key_way(key); let act = key == " " || key == "Enter";
    if way < 0 && !act { return false; }
    if this.pick < 0 { this.pick = 0; this.holds = false; return true; }
    if act { this.holds = !this.holds; sound("tap"); return true; }
    let k = this.way_from(this.pick, way);
    if this.holds { if k >= 0 { return this.build(k); } sound("no"); return true; }
    if k >= 0 { this.pick = this.far_end(k, this.pick); sound("tap"); return true; }
    // With none straight ahead, the nearest that lies that way
    let d = [[0, -1], [1, 0], [0, 1], [-1, 0]][way]; let me = this.isles[this.pick]; let best = -1; let least = 0;
    for i in 0..this.isles.len() { let t = this.isles[i]; let on = (t[0] - me[0]) * d[0] + (t[1] - me[1]) * d[1]; if on <= 0 { continue; } let cost = on + 2 * (abs((t[0] - me[0]) * d[1]) + abs((t[1] - me[1]) * d[0])); if best < 0 || cost < least { best = i; least = cost; } }
    if best >= 0 { this.pick = best; sound("tap"); }
    true
}
fn status() {
    if this.trek.screen != "play" { return ""; }
    let words = this.trek_name(); if this.pick < 0 { return words; }
    let one = this.isles[this.pick]; let need = this.need(this.pick);
    words + ". Island at row " + (one[1] + 1) + ", column " + (one[0] + 1) + " wants " + one[2] + " and has " + (one[2] - need) + if this.holds { ". Holding on: the arrows build" } else { "" }
}
fn share() { let n = this.trek.reached - 1; if n < 1 { "" } else { "Bridges: joined up " + n + if n == 1 { " lagoon" } else { " lagoons" } + ", " + this.trek_total() + " stars" } }

/* ---- Drawing ---- */

fn draw() {
    let lagoon = this.lagoon_now();
    if this.on_map() {
        for i in 0..6 { let x = [0.1, 0.52, 0.86, 0.3, 0.64, 0.1][i]; let y = [0.42, 0.51, 0.74, 0.79, 1.06, 1.12][i]; draw_isle(x, y, 0.13, lagoon, i); goo(#{ name: "local" + i, x: x - 0.045, y: y - 0.075, size: 0.09, color: lagoon.goos[i % lagoon.goos.len()], mood: if i % 3 == 1 { "asleep" } else { "happy" } }); }
        this.draw_trek(); this.draw_talk(); return;
    }
    this.draw_board(lagoon);
    this.draw_top("host");
    this.draw_bottom();
}
// Foam, a shore, and grass with a flower or two
fn draw_isle(x, y, size, lagoon, seed) {
    let foam = size * (1.2 + wave(0.5, seed) * 0.04);
    plain_oval(x - foam / 2.0, y - foam / 2.0, foam, foam, "#ffffff40");
    oval(x - size / 2.0, y - size / 2.0 + size * 0.06, size, size, lagoon.shore);
    oval(x - size * 0.46, y - size * 0.48, size * 0.92, size * 0.92, lagoon.grass);
    for i in 0..3 { let a = seed * 1.7 + i * 2.1; let s = size * 0.13; plain_sign("flower", x + sin(a) * size * 0.36 - s / 2.0, y + cos(a) * size * 0.34 - s / 2.0, s, s, ["#ffffff", "#ffe27a", "#ffc0dc"][(seed + i) % 3]); }
}
// One bridge, or two side by side, with railings and planks across
fn draw_way(k, at, n, color, plank, part) {
    let a = this.isle_at(this.ways[k][0], at); let b = this.isle_at(this.ways[k][1], at); let s = at[2]; let flat = this.isles[this.ways[k][0]][1] == this.isles[this.ways[k][1]][1];
    let long = distance(a[0], a[1], b[0], b[1]) * part; let thick = min(s * 0.17, 0.027); let mx = (a[0] + b[0]) / 2.0; let my = (a[1] + b[1]) / 2.0;
    for i in 0..n {
        let off = if n == 1 { 0.0 } else { (i - 0.5) * thick * 1.5 };
        if flat { rect(mx - long / 2.0, my + off - thick / 2.0, long, thick, thick * 0.3, color); } else { rect(mx + off - thick / 2.0, my - long / 2.0, thick, long, thick * 0.3, color); }
        let many = (long / (s * 0.17)).to_int();
        for j in 1..many { let d = (j * 1.0 / many - 0.5) * long; if flat { plain_rect(mx + d - 0.0022, my + off - thick * 0.42, 0.0044, thick * 0.84, plank); } else { plain_rect(mx + off - thick * 0.42, my + d - 0.0022, thick * 0.84, 0.0044, plank); } }
    }
}
fn draw_board(lagoon) {
    let at = this.place(); let s = at[2]; let tip = this.tip; let won = this.won > 0; let size = min(s * 1.12, 0.17);
    // Where bridges can go, as faint dots
    for k in 0..this.ways.len() {
        if this.set[k] > 0 { continue; }
        let a = this.isle_at(this.ways[k][0], at); let b = this.isle_at(this.ways[k][1], at); let many = (distance(a[0], a[1], b[0], b[1]) / (s * 0.25)).round().to_int();
        for j in 2..many - 1 { let p = j * 1.0 / many; plain_oval(a[0] + (b[0] - a[0]) * p - 0.004, a[1] + (b[1] - a[1]) * p - 0.004, 0.008, 0.008, "#ffffff58"); }
    }
    for k in 0..this.set.len() { if this.set[k] > 0 { this.draw_way(k, at, this.set[k], lagoon.bridge, lagoon.plank, grow("way" + this.setup + "-" + k + "-" + this.set[k])); } }
    if tip != () {
        let k = tip.set[0][0]; this.draw_way(k, at, max(tip.set[0][1], 1), if tip.why == "mistake" { "bad" } else { "star" }, "#00000030", 0.96 + wave(2.0, 0) * 0.04);
        for j in tip.no { let a = this.isle_at(this.ways[j][0], at); let b = this.isle_at(this.ways[j][1], at); let g = s * 0.4; plain_oval((a[0] + b[0] - g) / 2.0, (a[1] + b[1] - g) / 2.0, g, g, "light"); plain_sign("cross", (a[0] + b[0]) / 2.0 - g * 0.32, (a[1] + b[1]) / 2.0 - g * 0.32, g * 0.64, g * 0.64, "bad"); }
    }
    // A bridge on its way out of an island, while it's pulled
    if this.press != () && this.press[0] >= 0 {
        let k = this.pulled();
        if k >= 0 { this.draw_way(k, at, 1, fade("star", 0.6), "#00000020", 1.0); }
        else { let p = this.isle_at(this.press[0], at); line(p[0], p[1], this.press[3], this.press[4], 0.016, fade("star", 0.6)); }
    }
    for i in 0..this.isles.len() {
        let p = this.isle_at(i, at); let need = this.need(i); let n = this.isles[i][2];
        if tip != () && tip.look.contains(i) { let g = size * 1.3 + wave(2.0, 0) * 0.008; ring(p[0] - g / 2.0, p[1] - g / 2.0, g, g, 0.012, "star"); }
        if this.pick == i || this.press != () && this.press[0] == i { let g = size * 1.32; ring(p[0] - g / 2.0, p[1] - g / 2.0, g, g, 0.014, "light"); }
        draw_isle(p[0], p[1], size, lagoon, i);
        let g = size * 0.84; let hop = if won { max(wave(3.4, (this.isles[i][0] + this.isles[i][1]) * -0.6), 0.0) * size * 0.12 } else { 0.0 };
        goo(#{ name: "isle" + this.setup + "-" + i, x: p[0] - g / 2.0, y: p[1] - g * 0.6 - hop, size: g, color: lagoon.goos[i * 5 % lagoon.goos.len()], mood: if need < 0 { "worried" } else if need == 0 { "joy" } else if need == n { "asleep" } else { "happy" }, face: 0.52, clear: 0.12 });
        text("" + n, p[0], p[1] + g * 0.17 - hop, g * 0.58, "ink");
        if need <= 0 { let k = size * 0.36 * grow("mark" + this.setup + "-" + i + (need < 0)); let x = p[0] + size * 0.4; let y = p[1] - size * 0.38; plain_oval(x - k / 2.0, y - k / 2.0, k, k, if need == 0 { "good" } else { "bad" }); plain_sign(if need == 0 { "check" } else { "cross" }, x - k * 0.34, y - k * 0.34, k * 0.68, k * 0.68, "light"); }
        if this.pick == i && this.holds { for w in 0..4 { if this.way_from(i, w) >= 0 { let d = [[0, -1], [1, 0], [0, 1], [-1, 0]][w]; let far = size * 0.72 + wave(2.0, 0) * 0.006; let a = s * 0.3; sign("arrow", p[0] + d[0] * far - a / 2.0, p[1] + d[1] * far - a / 2.0, a, a, "star", [-90, 0, 90, 180][w]); } } }
    }
}
/* ---- Levels, the clock, hints, and the end: what every board of this kind has ---- */
// The board itself writes set_up(text, way), which reads a level's letters, turned or seen from the other side by `way`
// (0 to 7), is_done(), find_step(), which gives a hint as #{ why, says, set, look }, do_step(tip), take_back(step), and
// words_now(). `past` is every step so far, `tip` the hint that shows, and `spent` the seconds it has taken.

fn new_board() {
    #{ v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, setup: 0, past: [], hints: 0, tip: (), says: "", says_time: 0.0, spent: 0.0, times: [], fastest: false, won: 0, end: 0.0, pick: -1 }
}
// A board past the last level: one that was worked out beforehand, and later on seen from its other sides
fn make(plan) { let n = plan.number - trek_last() - 1; if n < 0 { n = plan.number; } board_at(n) }
fn board_at(n) { let all = content("more"); let k = all.len(); #{ text: all[n % k], way: (n / k) % 8 } }
fn begin(n) {
    let one = if n == 0 { board_at(this.trek.day * 83 + 7) } else if n <= trek_last() { #{ text: content("levels")[n - 1], way: 0 } } else { make_level(n) };
    if n == 0 { one.way = (this.trek.day / content("more").len() + 5) % 8; }
    this.setup += 1; this.past = []; this.hints = 0; this.tip = (); this.says = ""; this.says_time = 0.0; this.spent = 0.0; this.won = 0; this.end = 0.0; this.pick = -1;
    this.set_up(one.text, one.way);
    if n > trek_last() { this.tell("wild"); } else if n > 0 { this.tell("level" + n); }
}
// Where a square goes when a board is seen from its other side: [column, row] of one that's w by h
fn turned(x, y, w, h, way) { if way % 2 == 1 { x = w - 1 - x; } if way / 2 % 2 == 1 { y = h - 1 - y; } if way >= 4 { [y, x] } else { [x, y] } }

fn say(words) { this.says = words; this.says_time = 3.2; }
fn stars_now() { if this.hints == 0 { 3 } else if this.hints <= 3 { 2 } else { 1 } }
// After every step. The win is kept here at once, and its card comes a moment later
fn after_step() {
    this.tip = ();
    if this.won > 0 || !this.is_done() { return; }
    this.won = this.stars_now(); this.end = 1.7; this.pick = -1; this.says_time = 0.0;
    let n = this.trek.level; let took = max(this.spent.to_int(), 1);
    this.fastest = false;
    if n > 0 {
        while this.times.len() < n { this.times.push(0); }
        if this.times[n - 1] == 0 || took < this.times[n - 1] { this.fastest = this.times[n - 1] > 0; this.times[n - 1] = took; }
    }
    this.trek_won(this.won);
    sound("all"); fireworks(["star", "hero", "light", "star"], 0.62);
}
fn undo_one() {
    if this.won > 0 || this.past.len() == 0 { return false; }
    this.take_back(this.past.pop()); this.tip = (); this.says_time = 0.0; sound("back");
    true
}
fn all_back() {
    if this.won > 0 || this.past.len() == 0 { return false; }
    while this.past.len() > 0 { this.take_back(this.past.pop()); }
    this.tip = (); this.says_time = 0.0; sound("back");
    true
}
// The first press shows where to look and why, and the second does it
fn hint() {
    if this.won > 0 { return false; }
    if this.tip != () { let tip = this.tip; this.do_step(tip); return true; }
    let tip = this.find_step(); if tip == () { return false; }
    this.tip = tip; this.hints += 1; this.says_time = 0.0; sound("idea");
    true
}

fn on_frame(seconds) {
    if this.talk_frame(seconds) || this.trek.screen != "play" { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    if this.won == 0 { this.spent += seconds; return true; }
    this.end -= seconds;
    if this.end <= 0.0 { this.trek.screen = "end"; sound("win"); if this.trek.level == trek_last() { this.tell("end"); } }
    true
}

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    if this.won > 0 { return []; }
    let none = this.past.len() == 0;
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }];
    for s in riddle_row([["undo", 1, "Undo", "Take back a step", none], ["again", 1, "Again", "Take back every step", none], ["hint", 1.2, if this.tip != () { "Do it" } else { "Hint" }, if this.tip != () { "Do what the hint says" } else { "Show where to look, and why" }]]) { all.push(s); }
    all + this.more_spots()
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.trek.screen != "play" { return this.trek_spot(id); }
    if this.won > 0 { return false; }
    let done = switch id { "map" => { return this.trek_spot(id); } "undo" => this.undo_one(), "again" => this.all_back(), "hint" => this.hint(), _ => this.other_spot(id) };
    if done { "keep" } else { false }
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.trek.screen != "play" { return this.trek_key(key); }
    if this.talking() { return false; }
    if this.won > 0 { return true; }
    switch key { "z" => this.on_spot("undo"), "r" => this.on_spot("again"), "h" => this.on_spot("hint"), "m" => this.on_spot("map"), _ => this.board_key(key) }
}
fn finished() { false }

// The top: the map, the level, the clock, and the stars it would give. Below it the host, who says what a hint is about
fn draw_top(color) {
    draw_riddle_top(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 }, this.trek_name(), minutes(this.spent), this.stars_now());
    let tip = this.tip; let words = if this.won > 0 { host_joy() } else if tip != () { tip.says } else if this.says_time > 0.0 { this.says } else { this.words_now() };
    goo(#{ name: "host", x: 0.03, y: 0.165, size: 0.125, color: color, mood: if this.won > 0 { "joy" } else if tip != () && tip.why == "mistake" { "worried" } else { "happy" }, look_x: 0.5, look_y: if tip != () { 1.0 } else { 0.3 } });
    plain_rect(0.166, 0.205, 0.03, 0.03, 0.005, paint("panel"), 45);
    rect(0.176, 0.163, 0.794, 0.125, 0.035, paint("panel"));
    text_box(words, 0.196, 0.168, 0.754, 0.115, 0.041, paint("ink"));
}
fn draw_bottom() {
    if this.trek.screen == "end" {
        if this.talking() { this.draw_talk(); return; }
        let n = this.trek.level;
        let says = "It took " + minutes(this.spent) + (if this.fastest { ", your fastest yet" } else if n > 0 && n <= this.times.len() && this.times[n - 1] < this.spent.to_int() { ". Your fastest is " + minutes(this.times[n - 1]) } else { "" }) + ".";
        if this.won < 3 { says += if this.won == 2 { " 3 stars take no hints." } else { " 2 stars take 3 hints at most." }; }
        this.draw_trek_end(#{ title: ["Well done!", "Lovely work!", "All by yourself!"][this.won - 1], good: true, stars: this.won, goo: "hero", says: says });
        return;
    }
    if this.won == 0 && !this.talking() { draw_riddle_row(this.spots().filter(|s| ["undo", "again", "hint"].contains(s.id)), #{ hint: paint("good") }, if this.tip != () { "hint" } else { "" }); }
    this.draw_talk();
}
