// Goo Workshop: one floor that grows. Everything on it is in `floor`, whose goods the engine moves (run_belts): first the
// springs, counters, and machines (`many` of them), then the belts. A thing's `id` is its row times 100 and its column, and
// its ways are 0 up, 1 right, 2 down, and 3 left. The land is 3 by 4 plots of 8 by 8 squares, and `plots` has those that are
// yours. What a good is made of, and by which machine, is in the content, as `good blue`, and what a machine is, as `machine mixer`.

fn start(puzzle) {
    let game = #{
        floor: [], many: 0, stuck: [], plots: [], lands: [], coins: setting("coins"), n: first_level(), order: (), served: 0, stock: #{}, up: #{ belts: 0, makes: 0, gives: 0, keeps: 0 },
        cx: 12.0, cz: 12.2, far: false, tool: "", hand: (), sel: -1, sheet: "", cur: [13, 11], keys: false, draft: (), down: (), pan: (), finger: (),
        moved: 0.0, time: 0.0, joy: 0.0, note: "", note_time: 0.0, avg: 0.0, away: (), last_seen: (),
        talk: [], said: 0, quiet: 0.0, told: [], stick: (), pull: [0.0, 0.0]
    };
    game.add_plot(4);
    game.put(#{ r: 14, c: 11, k: "counter", does: "takes", any: true, to: 0, paid: 0, first: true });
    game.new_order();
    game
}
fn theme() { #{ button: "button", panel: "panel", ink: "ink", star: "gold", shade: "shade", off: "off" } }

/* ---- The floor ---- */

fn at(r, c) { if r < 0 || c < 0 || c > 99 { -1 } else { this.floor.place_of("id", r * 100 + c) } }
fn plot_of(r, c) { r / 8 * 3 + c / 8 }
fn mine(r, c) { r >= 0 && c >= 0 && r < 32 && c < 24 && this.plots.contains(plot_of(r, c)) }
fn is_belt(t) { t.does == "belt" || t.does == "cross" }
fn step(way) { switch way { 0 => [-1, 0], 1 => [0, 1], 2 => [1, 0], _ => [0, -1] } }
fn back(way) { (way + 2) % 4 }
fn way_to(a, b) { if b[0] < a[0] { 0 } else if b[1] > a[1] { 1 } else if b[0] > a[0] { 2 } else { 3 } }
fn sign_of(n) { if n > 0 { 1 } else if n < 0 { -1 } else { 0 } }

// Machines go before the belts, so a drawing only looks through them
fn put(t) {
    t.id = t.r * 100 + t.c;
    t.held = 0.0; t.lacks = "";
    if is_belt(t) { this.floor.push(t); } else { this.floor.insert(this.many, t); this.many += 1; }
}
fn take_out(i) { if i < this.many { this.many -= 1; } this.floor.remove(i) }
fn add_plot(p) {
    if this.plots.contains(p) { return; }
    this.plots.push(p);
    for s in content("springs") {
        if plot_of(s[0], s[1]) == p { this.put(#{ r: s[0], c: s[1], k: "spring", does: "gives", good: s[2], every: 0.9, work: 0.5, to: 0, paid: 0 }); }
    }
    this.lands = [];
    for q in 0..12 { if this.next_to_mine(q) { this.lands.push(q); } }
}
// Plots beside yours can be bought, and each costs more than the last
fn next_to_mine(p) {
    if p < 0 || this.plots.contains(p) { return false; }
    for q in this.plots { if abs(q / 3 - p / 3) + abs(q % 3 - p % 3) == 1 { return true; } }
    false
}
fn plot_price() { price_at(300, 1.5, max(this.plots.len() - 1, 0)) }

/* ---- Goods, machines, and orders ---- */

fn good(id) { content("good " + id) }
fn is_open(kind) { this.n >= content("machine " + kind).from }
fn tools() { let all = []; for k in content("shelf") { if this.is_open(k) { all.push(k); } } all }
fn price_of(kind) { content("machine " + kind).price }
// What a machine can be set to make, once somebody has asked for it
fn makes_of(kind) {
    let all = [];
    for id in content("in_order") { let g = good(id); if g.by == kind && this.n >= g.from { all.push(id); } }
    all
}
// Every good on the way to one, itself last
fn way_of(id) {
    let all = [];
    let g = good(id);
    if g.needs != () { for part in g.needs.keys() { for more in way_of(part) { if !all.contains(more) { all.push(more); } } } }
    all.push(id);
    all
}
fn is_made(id) { for i in 0..this.many { if this.floor[i].good == id { return true; } } false }
// The most useful thing for a new machine: what the order needs and nothing makes yet
fn guess(kind) {
    let all = this.makes_of(kind);
    for wanted in this.order.goods { for id in way_of(wanted[0]) { if all.contains(id) && !this.is_made(id) { return id; } } }
    for wanted in this.order.goods { for id in way_of(wanted[0]) { if all.contains(id) { return id; } } }
    all[0]
}

fn new_order() {
    let l = make_level(this.n);
    let goods = [];
    let much = 0;
    let quick = 50.0;
    for id in l.goods.keys() {
        let many = l.goods[id];
        goods.push([id, many, 0]);
        much += good(id).worth * many;
        quick += way_of(id).len() * 16.0 + many * 2.5;
    }
    this.order = #{ who: l.who, goods: goods, bonus: (much * 0.6).to_int() + 14, t: 0.0, quick: quick };
    let gift = content("gifts")["" + this.n];
    if gift != () { this.add_plot(gift); }
    this.tell("" + this.n);
    let chapter = content("chapters")["" + this.n];
    if chapter != () { this.say_so(chapter); }
    this.tell_stores();
}
fn hearts() { let t = this.order.t / this.order.quick; if t < 1.0 { 3 } else if t < 2.0 { 2 } else if t < 3.0 { 1 } else { 0 } }
fn left(id) { for g in this.order.goods { if g[0] == id { return g[1] - g[2]; } } 0 }
// Stores give out only what's still asked for
fn tell_stores() {
    let only = [];
    for g in this.order.goods { if g[1] > g[2] { only.push(g[0]); } }
    for i in 0..this.many { if this.floor[i].k == "store" { this.floor[i].only = only; } }
}

fn earn(coins) { this.coins += coins; this.avg += coins * 60.0 / 90.0; }
fn took(i, id) {
    let g = good(id);
    let t = this.floor[i];
    this.floor[i].pop = 1.0;
    for k in 0..this.order.goods.len() {
        let w = this.order.goods[k];
        if w[0] != id || w[2] >= w[1] { continue; }
        this.order.goods[k][2] += 1;
        this.earn(g.worth);
        sound("coin");
        if this.seen(t.r, t.c) { look_at(this.cx, this.cz, this.wide()); rise_at("+" + g.worth, t.c + 0.5, 1.2, t.r + 0.5, 0.05, "gold"); }
        if w[2] + 1 == w[1] { this.tell_stores(); this.look_done(); }
        return;
    }
    // Kits nobody asked for are yours to use, and the rest is sold
    if g.kit != () && (this.stock[g.kit] ?? 0) < 9 {
        this.stock[g.kit] = (this.stock[g.kit] ?? 0) + 1;
        sound("build");
        this.say_so("A free " + content("machine " + g.kit).name + " for you!");
        return;
    }
    this.earn(max(g.worth / 2, 1));
}
fn look_done() {
    for g in this.order.goods { if g[2] < g[1] { return; } }
    let tip = this.order.bonus * this.hearts() / 6;
    this.coins += this.order.bonus + tip;
    this.served += 1;
    this.joy = 2.2;
    sound("win");
    this.say_so("Thank you! +" + counted((this.order.bonus + tip), "coin"));
    fireworks(["blue", "yellow", "pink", "green"], 0.42);
}

/* ---- Placing, turning, and lifting ---- */

fn put_down(r, c) {
    let i = this.at(r, c);
    if !this.mine(r, c) { this.no("That isn't your floor yet"); return; }
    if i >= 0 && this.floor[i].does != "belt" { this.no("Something is there already"); return; }
    let t = this.hand;
    if t == () {
        let k = this.tool;
        let free = (this.stock[k] ?? 0) > 0;
        if !free && !this.spend(price_of(k)) { return; }
        if free { this.stock[k] -= 1; }
        t = #{ k: k, does: content("machine " + k).does, paid: price_of(k), to: 2 };
        if makes_something(k) { t.good = this.guess(k); }
        if k == "store" { t.most = 20 + this.up.keeps * 10; t.bag = #{}; t.only = []; }
        if k == "counter" { t.any = true; }
        if k == "splitter" { t.has = ""; t.at = 0.0; }
    }
    t.r = r; t.c = c;
    // On a belt, it goes in the line. Otherwise it faces a belt that begins beside it
    if i >= 0 { t.to = this.floor[i].to; this.sell(this.floor[i]); this.take_out(i); }
    else if this.hand == () { for way in [2, 1, 3, 0] { let s = step(way); let j = this.at(r + s[0], c + s[1]); if j >= 0 && this.floor[j].does == "belt" && this.floor[j].from == way { t.to = way; break; } } }
    if makes_something(t.k) { t = set_to(t, t.good); }
    t.pop = 1.0;
    this.put(t);
    this.tell_stores();
    this.tool = ""; this.hand = (); this.sel = r * 100 + c;
    if t.k == "splitter" || t.k == "counter" { this.sel = -1; }
    sound("build");
    look_at(this.cx, this.cz, this.wide());
    let p = on_screen(c + 0.5, 0.4, r + 0.5);
    burst(p.x, p.y, "gold", 12);
}
fn no(words) { sound("no"); this.say_so(words); }
fn makes_something(k) { ["mixer", "press", "painter", "builder", "maker"].contains(k) }
fn set_to(t, id) { let g = good(id); t.good = id; t.needs = g.needs; t.every = g.time; t.bag = #{}; t.work = 0.0; t.on = false; t.out = ""; t.lacks = ""; t.held = 0.0; t }
// What was on or in something is sold, so nothing is ever lost
fn sell(t) {
    let coins = 0;
    for name in ["has", "has2", "out"] { let id = t[name]; if id != () && id != "" { coins += good(id).worth; } }
    if t.does == "makes" || t.does == "keeps" { for id in t.bag.keys() { coins += good(id).worth * t.bag[id]; } if t.on == true { coins += good(t.good).worth; } }
    this.coins += coins;
    coins
}
fn choose(i, id) { this.sell(this.floor[i]); this.floor[i] = set_to(this.floor[i], id); this.floor[i].pop = 1.0; }
fn pick_up(i) {
    let t = this.floor[i];
    this.sell(t);
    if t.does == "keeps" { t.bag = #{}; }
    if t.has != () { t.has = ""; }
    this.take_out(i);
    this.hand = t; this.tool = t.k; this.sel = -1;
    sound("lift");
}
fn put_away() {
    let t = this.hand;
    this.hand = (); this.tool = "";
    if t == () { return; }
    this.coins += t.paid;
    sound("coin");
    this.say_so("+" + counted(t.paid, "coin") + " back");
}
// (The first counter has somebody waiting at it, so it can be moved and never put away)
fn drop_hand() {
    if this.hand == () { this.tool = ""; return; }
    if this.hand.first != true { this.put_away(); return; }
    let t = this.hand;
    for far in 0..12 { for r in t.r - far..=t.r + far { for c in t.c - far..=t.c + far { if this.mine(r, c) && this.at(r, c) < 0 { this.put_down(r, c); this.sel = -1; return; } } } }
}
fn turn(i) { this.floor[i].to = (this.floor[i].to + 1) % 4; this.floor[i].pop = 1.0; sound("tap"); }

/* ---- Laying belts ---- */
// `draft` is the belt being laid, from its first square to its last

fn begins(i) { i >= 0 && this.floor[i].does != "cross" }
fn lay_toward(r, c) {
    let changed = false;
    for tries in 0..30 {
        let last = this.draft[this.draft.len() - 1];
        let dr = r - last[0];
        let dc = c - last[1];
        if dr == 0 && dc == 0 { break; }
        let ways = if abs(dr) > abs(dc) { [[sign_of(dr), 0], [0, sign_of(dc)]] } else { [[0, sign_of(dc)], [sign_of(dr), 0]] };
        let went = false;
        for s in ways { if (s[0] != 0 || s[1] != 0) && this.lay(last[0] + s[0], last[1] + s[1]) { went = true; break; } }
        if !went { break; }
        changed = true;
    }
    changed
}
fn lay(r, c) {
    let n = this.draft.len();
    for k in 0..n { if this.draft[k][0] == r && this.draft[k][1] == c { this.draft.truncate(k + 1); return true; } }
    if !this.mine(r, c) || n > 90 { return false; }
    let last = this.draft[n - 1];
    let way = way_to(last, [r, c]);
    let on = this.at(last[0], last[1]);
    if n > 1 && on >= 0 {
        // Over another belt it goes straight on, by a bridge, or along the belt it's on already
        let t = this.floor[on];
        if t.does != "belt" { return false; }
        let came = way_to(this.draft[n - 2], last);
        let over = t.from == t.to && came % 2 != t.to % 2 && way == came;
        if !over && t.from != came { return false; }
    }
    if n == 1 && on >= 0 && this.floor[on].does == "belt" && way == back(this.floor[on].from) { return false; }
    let i = this.at(r, c);
    if i >= 0 {
        let t = this.floor[i];
        if t.does == "cross" || t.does == "gives" && this.floor[this.at(this.draft[0][0], this.draft[0][1])].does != "takes" { return false; }
    }
    this.draft.push([r, c]);
    sound("lay");
    true
}
fn lay_down() {
    let cells = this.draft;
    this.draft = ();
    if cells.len() < 2 { return; }
    // (From a counter back to what gives it something)
    let first = this.at(cells[0][0], cells[0][1]);
    if this.floor[first].does == "takes" {
        let last = this.at(cells[cells.len() - 1][0], cells[cells.len() - 1][1]);
        if last < 0 || this.floor[last].does == "takes" { return; }
        cells.reverse();
        first = last;
    }
    let way = way_to(cells[0], cells[1]);
    if this.floor[first].does != "gives" && this.floor[first].does != "splits" { this.floor[first].to = way; }
    for i in 1..cells.len() {
        let came = way_to(cells[i - 1], cells[i]);
        let end = i == cells.len() - 1;
        let on = if end { came } else { way_to(cells[i], cells[i + 1]) };
        let j = this.at(cells[i][0], cells[i][1]);
        if j < 0 { this.put(#{ r: cells[i][0], c: cells[i][1], k: "belt", does: "belt", from: came, to: on, has: "", at: 0.0, came: came }); continue; }
        let t = this.floor[j];
        if end {
            // (A machine that would give this way turns, so what comes can go in)
            if (t.does == "makes" || t.does == "keeps" || t.does == "belt") && t.to == back(came) {
                if t.does == "belt" { this.no("Those belts run into each other"); } else { this.floor[j].to = came; }
            }
        } else if t.from == came { this.floor[j].to = on; }
        else {
            let up = came % 2 == 0;
            this.floor[j] = #{ r: t.r, c: t.c, id: t.id, k: "belt", does: "cross", to: if up { came } else { t.to }, to2: if up { t.to } else { came }, has: if up { "" } else { t.has }, at: if up { 0.0 } else { t.at }, came: if up { came } else { t.came }, has2: if up { t.has } else { "" }, at2: if up { t.at } else { 0.0 }, came2: if up { t.came } else { came }, held: 0.0, lacks: "" };
        }
    }
    sound("join");
    let last = cells[cells.len() - 1];
    look_at(this.cx, this.cz, this.wide());
    let p = on_screen(last[1] + 0.5, 0.3, last[0] + 0.5);
    burst(p.x, p.y, "light", 10);
}
// The squares of the line a belt is part of, up to where it begins, ends, or meets another, as [id, way over it]
fn line_of(i) {
    let t = this.floor[i];
    if t.does == "cross" { return [[t.id, t.to], [t.id, t.to2]]; }
    let all = [[t.id, t.to]];
    let r = t.r; let c = t.c; let way = t.to;
    for tries in 0..300 {
        let s = step(way); r += s[0]; c += s[1];
        let j = this.at(r, c);
        if j < 0 || j < this.many { break; }
        let n = this.floor[j];
        if n.does == "belt" { if n.from != way || n.id == t.id { break; } way = n.to; }
        all.push([n.id, way]);
    }
    r = t.r; c = t.c; way = t.from;
    for tries in 0..300 {
        let s = step(way); r -= s[0]; c -= s[1];
        let j = this.at(r, c);
        if j < 0 || j < this.many { break; }
        let n = this.floor[j];
        if n.does == "belt" { if n.to != way || n.id == t.id { break; } all.push([n.id, way]); way = n.from; }
        else if way == n.to || way == n.to2 { all.push([n.id, way]); } else { break; }
    }
    all
}
fn sweep(i) {
    let coins = 0;
    for at in this.line_of(i) {
        let j = this.floor.place_of("id", at[0]);
        let t = this.floor[j];
        let name = if t.does == "cross" && at[1] % 2 == 1 { "has2" } else { "has" };
        if t[name] != "" { coins += good(t[name]).worth; this.floor[j][name] = ""; }
        this.floor[j].held = 0.0; this.floor[j].lacks = "";
    }
    this.coins += coins;
    sound("sweep");
    this.say_so(if coins > 0 { "Swept clean, and sold for " + coins } else { "It's clean already" });
}
fn take_up(i) {
    for at in this.line_of(i) {
        let j = this.floor.place_of("id", at[0]);
        if j < 0 { continue; }
        let t = this.floor[j];
        if t.does == "belt" { this.sell(t); this.take_out(j); continue; }
        // The other belt over a bridge stays
        let up = at[1] % 2 == 0;
        let gone = if up { t.has } else { t.has2 };
        if gone != "" { this.coins += good(gone).worth; }
        let to = if up { t.to2 } else { t.to };
        this.floor[j] = #{ r: t.r, c: t.c, id: t.id, k: "belt", does: "belt", from: to, to: to, has: if up { t.has2 } else { t.has }, at: if up { t.at2 } else { t.at }, came: to, held: 0.0, lacks: "" };
    }
    this.sel = -1;
    sound("lift");
}

/* ---- Playing ---- */

fn wide() { if this.far { 15.0 } else { 8.8 } }
fn seen(r, c) { let w = this.wide(); abs(c + 0.5 - this.cx) < w * 0.5 + 0.8 && abs(r + 0.5 - this.cz) < w * 0.95 + 1.6 }
fn keep_near() {
    let low = [99, 99]; let high = [0, 0];
    for p in this.plots { low[0] = min(low[0], p / 3 * 8); low[1] = min(low[1], p % 3 * 8); high[0] = max(high[0], p / 3 * 8 + 8); high[1] = max(high[1], p % 3 * 8 + 8); }
    this.cx = limit(this.cx, low[1] + 1.0, high[1] - 1.0);
    this.cz = limit(this.cz, low[0] + 1.0, high[0] - 1.0);
}
fn pace() { #{ belts: 1.7 + this.up.belts * 0.3, makes: 1.0 + this.up.makes * 0.2, gives: 1.0 + this.up.gives * 0.25 } }

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.down != () && fingers().len() == 0 { if !this.keys { this.draft = (); } this.down = (); this.finger = (); this.pan = (); }
    this.time += seconds;
    this.welcome_back();
    if this.talk_frame(seconds) { return true; }
    this.note_frame(seconds);
    let how = this.pace();
    this.moved = (this.moved + how.belts * seconds) % 1.0;
    let now = this.floor.run_belts(seconds, how);
    this.stuck = now.stuck;
    for t in now.took { this.took(t[0], t[1]); }
    for m in now.made { this.floor[m[0]].pop = 1.0; if this.seen(this.floor[m[0]].r, this.floor[m[0]].c) { sound("made"); } }
    for i in 0..this.many { let p = this.floor[i].pop; if p != () && p > 0.0 { this.floor[i].pop = max(p - seconds * 3.0, 0.0); } }
    this.avg = max(this.avg * (1.0 - seconds / 90.0), 0.0);
    if this.joy > 0.0 {
        this.joy -= seconds;
        if this.joy <= 0.0 { this.n += 1; this.new_order(); }
    } else { this.order.t += seconds; }
    // A belt laid to the edge of the view takes the view along
    if this.draft != () && !this.keys && this.finger != () {
        let x = this.finger[0]; let y = this.finger[1];
        let go_x = if x < 0.09 { x - 0.09 } else if x > 0.91 { x - 0.91 } else { 0.0 };
        let go_y = if y < 0.26 { y - 0.26 } else if y > 1.22 { y - 1.22 } else { 0.0 };
        if this.draft.len() > 1 && (go_x != 0.0 || go_y != 0.0) {
            this.cx += limit(go_x * 12.0, -1.0, 1.0) * seconds * 6.0; this.cz += limit(go_y * 12.0, -1.0, 1.0) * seconds * 6.0;
            this.keep_near();
            let p = this.square_at(x, y);
            if p != () { this.lay_toward(p[0], p[1]); }
        }
    }
    if this.draft != () && this.keys && !held(" ") { this.let_go(); }
    true
}
fn came_back() { this.draft = (); this.sheet = ""; }
// What came in lately, at a tenth of the pace
fn away_pay(seconds) { (this.avg / 60.0 * seconds * setting("away_part")).to_int() }

fn square_at(x, y) {
    look_at(this.cx, this.cz, this.wide());
    let g = on_ground(x, y, 0.1);
    if g == () { () } else { [g.z.floor().to_int(), g.x.floor().to_int()] }
}
fn on_press(x, y) {
    if this.talking() || this.away != () { return false; }
    this.keys = false; this.draft = (); this.pan = ();
    if this.sheet != "" { this.sheet = ""; sound("tap"); this.down = (); return "keep"; }
    this.down = [x, y, this.cx, this.cz]; this.finger = [x, y];
    let p = this.square_at(x, y);
    if p != () && this.tool == "" && this.begins(this.at(p[0], p[1])) { this.draft = [p]; }
    "keep"
}
fn on_move(x, y) {
    if this.down == () { return false; }
    this.finger = [x, y];
    if this.draft != () {
        let p = this.square_at(x, y);
        if p != () { this.lay_toward(p[0], p[1]); }
        return "keep";
    }
    if this.pan == () && distance(x, y, this.down[0], this.down[1]) > 0.025 { this.pan = true; }
    if this.pan == () { return false; }
    this.cx = this.down[2] - (x - this.down[0]) * this.wide();
    this.cz = this.down[3] - (y - this.down[1]) * this.wide() / 0.7878;
    this.keep_near();
    "keep"
}
fn on_release(x, y) {
    if this.down == () { return false; }
    let p = this.square_at(this.down[0], this.down[1]);
    let tapped = this.pan == ();
    this.down = (); this.finger = (); this.pan = ();
    if this.draft != () { this.let_go(); } else if tapped && p != () { this.tap(p[0], p[1]); }
    "keep"
}
fn let_go() { if this.draft.len() > 1 { this.lay_down(); this.sel = -1; } else { let p = this.draft[0]; this.draft = (); this.tap(p[0], p[1]); } }
fn tap(r, c) {
    if this.tool != "" { this.put_down(r, c); return; }
    let i = this.at(r, c);
    if i < 0 {
        this.sel = -1;
        if r >= 0 && c >= 0 && r < 32 && c < 24 && this.n >= setting("land_from") && this.next_to_mine(plot_of(r, c)) { this.sheet = "land " + plot_of(r, c); sound("tap"); }
        return;
    }
    let id = this.floor[i].id;
    this.sel = if this.sel == id { -1 } else { id };
    sound("tap");
}
fn on_key(key) {
    if this.talk_key(key) { return "keep"; }
    if this.talking() || this.away != () { return false; }
    if key == "Escape" || key == "b" { if this.sheet != "" { this.sheet = ""; } else if this.tool != "" { this.drop_hand(); } else { this.sel = -1; this.draft = (); } return "keep"; }
    if key == "z" { this.far = !this.far; return "keep"; }
    if key == " " {
        this.keys = true;
        if this.sheet != "" { this.sheet = ""; return "keep"; }
        if this.draft != () { return false; }
        if this.tool == "" && this.begins(this.at(this.cur[0], this.cur[1])) { this.draft = [this.cur]; } else { this.tap(this.cur[0], this.cur[1]); }
        return "keep";
    }
    let way = switch key { "ArrowUp" => [-1, 0], "ArrowDown" => [1, 0], "ArrowLeft" => [0, -1], "ArrowRight" => [0, 1], _ => () };
    if way == () { return false; }
    this.keys = true;
    let r = limit(this.cur[0] + way[0], 0, 31);
    let c = limit(this.cur[1] + way[1], 0, 23);
    if this.draft != () { let was = this.draft.len(); if !this.lay(r, c) { return false; } } else if !this.mine(r, c) && !this.next_to_mine(plot_of(r, c)) { return false; }
    this.cur = [r, c];
    this.cx = limit(this.cx, c - this.wide() * 0.32, c + 1.0 + this.wide() * 0.32); this.cz = limit(this.cz, r - this.wide() * 0.4, r + 1.0 + this.wide() * 0.36);
    "keep"
}

/* ---- The demo ---- */

// An order for a toy in a workshop with four floors, with a line for it that was worked out before
fn watch_start() {
    this.hush(); this.told = ["1", "2", "3"]; this.n = 30 + random(40);
    for p in [7, 5, 8] { this.add_plot(p); }
    this.new_order(); this.hush(); this.coins = 520 + random(200); this.up.belts = 1 + random(2); this.up.gives = 1; this.served = this.n; this.note = "";
    let all = shown_lines(); this.line = all[random(all.len())];
    let made = this.line[0]; this.order.goods = [[made, 8, 0]]; this.order.bonus = good(made).worth * 5; this.order.quick = 110.0; this.order.t = 0.0;
    let low = [99, 99]; let high = [0, 0];
    for b in this.line[2] { for k in 0..b.len() { low[k % 2] = min(low[k % 2], b[k]); high[k % 2] = max(high[k % 2], b[k]); } }
    this.far = high[0] - low[0] > 7 || high[1] - low[1] > 5;
    this.cx = (low[1] + high[1] + 1) / 2.0; this.cz = (low[0] + high[0] + 1) / 2.0 + if this.far { 1.1 } else { 0.7 }; this.keep_near();
    this.steps = [["sheet"]];
    for m in this.line[1] { this.steps.push(["machine", m]); }
    let belts = this.line[2]; belts.reverse(); for b in belts { this.steps.push(["belt", b]); }
    this.steps += [["see"], ["faster"], ["wait"]]; this.part = 0;
}
fn spot_on(r, c) { look_at(this.cx, this.cz, this.wide()); let p = on_screen(c + 0.5, 0.1, r + 0.5); [p.x, p.y] }
fn next_part(act, aim, rest) { this.part += 1; #{ act: act, aim: aim, rest: rest } }
fn next_press() {
    if this.joy > 0.0 { if this.over == true { return "next"; } this.over = true; return ["wait", 1.9]; }
    if this.steps.len() == 0 { return "next"; }
    let now = this.steps[0]; let p = this.part; let act = ();
    switch now[0] {
        "sheet" => { act = switch p { 0 => this.next_part(["spot", "how " + this.line[0]], 1.2, 0.4), 1 => this.next_part(["spot", "close"], 2.8, 0.4), _ => () }; }
        "machine" => {
            // Out of the shelf, onto the floor, and set to what the line needs there
            let m = now[1]; let kind = good(m[2]).by;
            switch p {
                0 => { act = this.next_part(["spot", "tool " + kind], 0.6, 0.2); }
                1 => { let at = this.spot_on(m[0], m[1]); act = this.next_part(["press", at[0], at[1]], 0.7, 0.4); }
                2 => { let i = this.at(m[0], m[1]); if i < 0 { return "next"; } act = if this.floor[i].good != m[2] { this.next_part(["spot", "make " + m[2]], 0.8, 0.3) } else { this.next_part(["wait", 0.2], 0.0, 0.0) }; }
                3 => { act = this.next_part(["spot", "done"], 0.4, 0.2); }
                _ => {}
            }
        }
        "belt" => {
            if p == 0 { let way = ["pull"]; let b = now[1]; for k in 0..b.len() / 2 { let at = this.spot_on(b[k * 2], b[k * 2 + 1]); way.push(at[0]); way.push(at[1]); } act = this.next_part(way, 0.5, 0.35); }
        }
        "see" => { if p == 0 { act = this.next_part(["wait", 3.0], 0.0, 0.0); } }
        "faster" => {
            act = switch p { 0 => this.next_part(["spot", "up"], 0.8, 0.4), 1 => this.next_part(["spot", if this.spare_for("makes") { "up makes" } else { "close" }], 1.4, 0.7), 2 => if this.sheet == "" { () } else { this.next_part(["spot", "close"], 0.8, 0.4) }, _ => () };
        }
        // (An order that never comes in would only be a mistake in a line, and another begins then)
        _ => { if this.order.t > 260.0 { return "next"; } return (); }
    }
    if act == () { this.steps.remove(0); this.part = 0; return ["wait", 0.1]; }
    act
}
fn spare_for(id) { for u in this.upgrades() { if u.id == "up " + id { return u.price != () && u.price <= this.coins; } } false }
// Lines that work on the first four floors: the toy, its machines, and the corners of each belt from what gives to what takes
fn shown_lines() {
    [
        ["ball", [[12, 11, "ball"], [11, 10, "drop"]], [[12, 11, 14, 11], [11, 10, 11, 11, 12, 11], [10, 9, 10, 10, 11, 10], [10, 18, 12, 18, 12, 11]]],
        ["boat", [[10, 13, "boat"], [9, 9, "drop"], [10, 15, "heart"]], [[10, 13, 14, 13, 14, 11], [9, 9, 9, 12, 10, 12, 10, 13], [10, 9, 9, 9], [10, 15, 10, 13], [10, 18, 10, 15]]],
        ["planet", [[18, 11, "planet"], [22, 11, "moon"], [21, 13, "purple"]], [[18, 11, 14, 11], [22, 11, 18, 11], [21, 13, 22, 13, 22, 11], [18, 19, 21, 19, 21, 13], [20, 14, 20, 13, 21, 13], [18, 10, 18, 11]]],
        ["bug", [[11, 13, "bug"], [10, 14, "heart"], [10, 11, "green"]], [[11, 13, 14, 13, 14, 11], [10, 14, 11, 14, 11, 13], [10, 18, 10, 14], [10, 11, 10, 13, 11, 13], [10, 9, 10, 11], [9, 13, 9, 11, 10, 11]]],
        ["fish", [[13, 10, "fish"], [12, 11, "leaf"], [9, 12, "green"], [15, 11, "orange"]], [[13, 10, 13, 11, 14, 11], [12, 11, 12, 10, 13, 10], [9, 12, 12, 12, 12, 11], [10, 9, 9, 9, 9, 12], [9, 13, 9, 12], [15, 11, 15, 10, 13, 10], [20, 14, 15, 14, 15, 11], [18, 10, 16, 10, 16, 11, 15, 11]]],
        ["flower", [[14, 9, "flower"], [17, 9, "sun"], [19, 12, "orange"], [12, 11, "leaf"], [9, 11, "green"]], [[14, 9, 14, 11], [17, 9, 14, 9], [19, 12, 17, 12, 17, 9], [20, 14, 19, 14, 19, 12], [18, 10, 18, 11, 19, 11, 19, 12], [12, 11, 13, 11, 13, 9, 14, 9], [9, 11, 12, 11], [10, 9, 9, 9, 9, 11], [9, 13, 9, 11]]],
        ["ball", [[11, 11, "ball"], [11, 9, "drop"]], [[11, 11, 14, 11], [11, 9, 11, 11], [10, 9, 11, 9], [10, 18, 11, 18, 11, 11]]],
        ["boat", [[13, 12, "boat"], [12, 9, "drop"], [11, 14, "heart"]], [[13, 12, 14, 12, 14, 11], [12, 9, 12, 12, 13, 12], [10, 9, 12, 9], [11, 14, 13, 14, 13, 12], [10, 18, 11, 18, 11, 14]]],
        ["planet", [[18, 11, "planet"], [16, 14, "moon"], [18, 16, "purple"]], [[18, 11, 14, 11], [16, 14, 18, 14, 18, 11], [18, 16, 16, 16, 16, 14], [18, 19, 18, 16], [20, 14, 19, 14, 19, 15, 18, 15, 18, 16], [18, 10, 18, 11]]],
        ["bug", [[12, 11, "bug"], [13, 13, "heart"], [10, 11, "green"]], [[12, 11, 14, 11], [13, 13, 12, 13, 12, 11], [10, 18, 13, 18, 13, 13], [10, 11, 12, 11], [10, 9, 10, 11], [9, 13, 10, 13, 10, 11]]]
    ]
}

/* ---- Buttons ---- */

fn high() { view_height() }
fn upgrades() {
    let all = [];
    for u in content("upgrades") { let has = this.up[u.id]; all.push(#{ id: "up " + u.id, name: u.name, sign: u.sign, color: u.color, level: has, most: u.most, price: if has >= u.most { () } else { price_at(u.price, 1.75, has) } }); }
    all
}
fn chosen() { if this.sel < 0 { -1 } else { this.floor.place_of("id", this.sel) } }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.away != () { return card_spots([["take", "Collect"]]); }
    let h = this.high();
    let all = [];
    if this.sheet != "" {
        all.push(#{ id: "close", x: 0.83, y: 0.265, w: 0.11, h: 0.1, label: "Close" });
        if this.sheet == "up" { for s in shop_spots(this.upgrades(), 0.62, 0.4) { all.push(s); } }
        if this.sheet.starts_with("land") { all.push(#{ id: "buy", x: 0.2, y: 0.8, w: 0.6, h: 0.13, label: "Open this floor for " + counted(this.plot_price(), "coin") }); }
        return all;
    }
    let goods = this.order.goods;
    for k in 0..goods.len() { all.push(#{ id: "how " + goods[k][0], x: 0.215 + k * 0.15, y: 0.03, w: 0.145, h: 0.165, label: "" + goods[k][2] + " of " + goods[k][1] + " " + good(goods[k][0]).name + ". How it's made" }); }
    let rise = if this.tools().len() > 6 { 0.115 } else { 0.0 };
    if this.n > 1 { all.push(#{ id: "up", x: 0.87, y: h - 0.42 - rise, w: 0.11, h: 0.11, label: "Make things faster" });
    all.push(#{ id: "zoom", x: 0.87, y: h - 0.3 - rise, w: 0.11, h: 0.11, label: if this.far { "Closer" } else { "Further away" } }); }
    if this.tool != "" { all.push(#{ id: "away", x: 0.6, y: h - 0.155, w: 0.36, h: 0.115, label: if this.hand == () { "Stop" } else if this.hand.first == true { "Put it back" } else { "Sell it for " + counted(this.hand.paid, "coin") } }); return all; }
    let i = this.chosen();
    if i < 0 {
        let tools = this.tools();
        let w = min(0.94 / max(tools.len(), 1), 0.19);
        let x = 0.5 - w * tools.len() / 2.0;
        // (More than six stand in two rows, so their names can still be read)
        let two = tools.len() > 6; let row = (tools.len() + 1) / 2; if two { w = 0.96 / row; x = 0.02; }
        for k in 0..tools.len() { let m = content("machine " + tools[k]); let free = this.stock[tools[k]] ?? 0; all.push(#{ id: "tool " + tools[k], x: x + if two { k % row } else { k } * w, y: if two { h - 0.272 + (k / row) * 0.127 } else { h - 0.175 }, w: w - 0.008, h: if two { 0.12 } else { 0.155 }, label: m.name + ", " + if free > 0 { "" + free + " for free" } else { counted(m.price, "coin") } }); }
        return all;
    }
    let t = this.floor[i];
    if makes_something(t.k) {
        let list = this.makes_of(t.k);
        let w = min(0.9 / list.len(), 0.15);
        for k in 0..list.len() { all.push(#{ id: "make " + list[k], x: 0.5 - w * list.len() / 2.0 + k * w, y: h - 0.42 + 0.115, w: w - 0.008, h: 0.12, label: "Make " + good(list[k]).name }); }
    }
    let list = this.panel_buttons(t);
    let w = 0.92 / max(list.len(), 1);
    for k in 0..list.len() { all.push(#{ id: list[k][0], x: 0.04 + k * w, y: h - 0.155, w: w - 0.012, h: 0.115, label: list[k][1] }); }
    // (The buttons at the side make room for the panel)
    all.retain(|s| s.id != "up" && s.id != "zoom");
    all
}
fn panel_buttons(t) {
    switch t.k {
        "belt" => [["sweep", "Sweep clean"], ["take_up", "Take away"], ["done", "Done"]],
        "spring" => [["done", "Done"]],
        "splitter" | "counter" => [["lift", "Pick up"], ["done", "Done"]],
        _ => [["turn", "Turn"], ["lift", "Pick up"], ["done", "Done"]]
    }
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    let i = this.chosen();
    let word = id.split(" ");
    switch word[0] {
        "take" => this.take_away(),
        "close" => { this.sheet = ""; sound("tap"); }
        "how" => { this.sheet = id; sound("tap"); }
        "up" => {
            if word.len() == 1 { this.sheet = "up"; sound("tap"); return "keep"; }
            for u in this.upgrades() { if u.id == id && u.price != () && this.spend(u.price) {
                this.up[word[1]] += 1; sound("build");
                if word[1] == "keeps" { for k in 0..this.many { if this.floor[k].k == "store" { this.floor[k].most = 20 + this.up.keeps * 10; } } }
            } }
        }
        "buy" => {
            let p = parse_int(this.sheet.sub_string(5));
            if this.next_to_mine(p) && this.spend(this.plot_price()) { this.add_plot(p); sound("win"); this.sheet = ""; this.say_so("More floor!"); fireworks(["gold", "light"], 0.6); }
        }
        "zoom" => { this.far = !this.far; sound("tap"); }
        "away" => this.drop_hand(),
        "tool" => { this.tool = word[1]; this.hand = (); this.sel = -1; sound("tap"); }
        "make" => { this.choose(i, word[1]); sound("tap"); }
        "sweep" => { this.sweep(i); this.sel = -1; }
        "take_up" => this.take_up(i),
        "turn" => this.turn(i),
        "lift" => this.pick_up(i),
        "done" => { this.sel = -1; sound("tap"); }
        _ => return false
    }
    "keep"
}
fn finished() { false }
fn status() {
    let words = "Order " + this.n + ": ";
    let list = [];
    for g in this.order.goods { list.push("" + g[2] + " of " + g[1] + " " + good(g[0]).name); }
    for k in 0..list.len() { words += (if k > 0 { ", " } else { "" }) + list[k]; }
    if this.keys { words += ". Row " + (this.cur[0] + 1) + ", column " + (this.cur[1] + 1) + this.says_at(this.cur[0], this.cur[1]); }
    words
}
fn says_at(r, c) {
    let i = this.at(r, c);
    if i < 0 { return if this.mine(r, c) { ", empty" } else { ", not yours yet" }; }
    let t = this.floor[i];
    ", " + switch t.k { "belt" => "a belt going " + ["up", "right", "down", "left"][t.to], "spring" => "a spring of " + good(t.good).name, _ => content("machine " + t.k).name + if t.good != () { " for " + good(t.good).name } else { "" } } + if t.held > 3.0 { ", waiting" } else { "" }
}

/* ---- Levels without end ---- */
// After the orders written by hand, new ones ask for a few of what can be made, more of them each time

fn make(plan) {
    let goods = #{};
    let all = [];
    for id in content("in_order") { let g = good(id); if g.by != () && g.worth >= 4 + plan.hard * 6.0 { all.push(id); } }
    for i in 0..plan.kinds { let id = pick(all); goods[id] = max((plan.many * (1.0 - i * 0.2) * if good(id).kit == () { 1.0 } else { 0.25 }).to_int(), 2); }
    #{ who: random(content("folk").len()), goods: goods }
}

/* ---- Shapes ---- */
// Every color of goo has a sign too, so nothing is told by color alone. Each is made facing the player, 1 high.

fn sign_model(name, color, look) {
    let id = "sign " + name + " " + color;
    if !model(id) { return id; }
    switch name {
        "drop" => { solid_ball(#{ y: -0.17, w: 0.7, h: 0.66, d: 0.5, color: color, look: look }); solid_can(#{ y: 0.24, w: 0.58, d: 0.42, h: 0.56, top: 0.06, color: color, look: look }); }
        "star" => solid_star(#{ w: 1.04, h: 1.04, d: 0.36, color: color, look: look }),
        "heart" => { for s in [-1, 1] { solid_ball(#{ x: s * 0.22, y: 0.15, w: 0.54, h: 0.54, d: 0.4, color: color, look: look }); } solid_block(#{ y: -0.05, w: 0.52, h: 0.52, d: 0.32, roll: 45, round: 0.12, color: color, look: look }); }
        "leaf" => { solid_ball(#{ w: 0.52, h: 1.02, d: 0.34, roll: 38, color: color, look: look }); solid_block(#{ x: -0.02, y: -0.03, z: 0.14, w: 0.06, h: 0.94, d: 0.08, roll: 38, color: mix(color, "ink", 0.35) }); }
        "moon" => { for k in 0..9 { let a = 0.35 + k * 0.305 * 1.0; let big = [0.16, 0.26, 0.36, 0.44, 0.48, 0.44, 0.36, 0.26, 0.16][k]; solid_ball(#{ x: 0.2 - sin(a) * 0.42, y: cos(a) * 0.44, w: big, h: big, d: big * 0.8, color: color, look: look }); } }
        _ => { for r in [0, 30, 60] { solid_block(#{ w: 0.7, h: 0.7, d: 0.2, roll: r, round: 0.04, color: color, look: look }); } solid_ball(#{ w: 0.62, h: 0.62, d: 0.44, color: mix(color, "light", 0.35), look: look }); }
    }
    end_model();
    id
}
fn cog_at(x, y, z, size, color, tilt, roll) {
    solid_model("cog " + color, #{ x: x, y: y, z: z, size: size, tilt: tilt, roll: roll });
}
fn cog_model(color) {
    if model("cog " + color) {
        for r in [0, 45, 90, 135] { solid_block(#{ w: 1.0, h: 0.2, d: 0.22, turn: r, round: 0.03, color: color }); }
        solid_can(#{ w: 0.72, h: 0.24, color: color });
        solid_can(#{ y: 0.03, w: 0.3, h: 0.24, color: mix(color, "ink", 0.45) });
        end_model();
    }
}
fn eyes_at(y, z, s) { for k in [-1, 1] { solid_ball(#{ x: k * s, y: y, z: z, size: s * 1.1, color: "light" }); solid_ball(#{ x: k * s, y: y + s * 0.1, z: z + s * 0.4, size: s * 0.6, color: "ink" }); } }

fn make_models() {
    if !model("belt") { return; }
    solid_block(#{ y: -0.07, w: 0.78, h: 0.14, d: 1.0, color: "belt" });
    for s in [-1, 1] { solid_block(#{ x: s * 0.43, y: -0.04, w: 0.09, h: 0.2, d: 1.0, color: "rail" }); }
    end_model();
    for side in [["belt right", 1], ["belt left", -1]] {
        let s = side[1];
        model(side[0]);
        solid_block(#{ z: 0.055, y: -0.07, w: 0.78, h: 0.14, d: 0.89, color: "belt" });
        solid_block(#{ x: s * 0.255, y: -0.07, w: 0.49, h: 0.139, d: 0.78, color: "belt" });
        solid_block(#{ x: s * -0.43, y: -0.04, z: 0.05, w: 0.09, h: 0.2, d: 0.9, color: "rail" });
        solid_block(#{ x: s * 0.05, y: -0.04, z: -0.43, w: 0.9, h: 0.2, d: 0.09, color: "rail" });
        solid_can(#{ x: s * -0.41, y: -0.04, z: -0.41, w: 0.13, h: 0.21, color: "rail" });
        solid_can(#{ x: s * 0.44, y: -0.04, z: 0.44, w: 0.13, h: 0.2, color: "rail" });
        end_model();
    }
    model("belt cross");
    solid_block(#{ y: -0.07, w: 0.74, h: 0.14, d: 1.0, color: "belt" });
    for s in [-1, 1] {
        solid_block(#{ x: s * 0.36, y: 0.12, w: 0.4, h: 0.08, d: 0.68, roll: s * -44, color: "bridge" });
        for k in [-1, 1] { solid_block(#{ x: s * 0.36, y: 0.17, z: k * 0.36, w: 0.42, h: 0.12, d: 0.07, roll: s * -44, color: "gold" }); }
    }
    solid_block(#{ y: 0.27, w: 0.5, h: 0.08, d: 0.68, color: "bridge" });
    for k in [-1, 1] { solid_block(#{ y: 0.32, z: k * 0.36, w: 0.52, h: 0.13, d: 0.07, color: "gold" }); }
    end_model();
    model("belt mark");
    for s in [-1, 1] { solid_block(#{ x: s * 0.085, y: 0.0, w: 0.27, h: 0.022, d: 0.075, turn: s * -42, color: "mark" }); }
    end_model();
    for color in ["cog", "gold", "steel2"] { cog_model(color); }
    for id in content("in_order") { let g = good(id); good_model(id, g); }
    for k in content("shelf") { machine_model(k, content("machine " + k).color); }
}
// What goes along the belts, standing at 0
fn good_model(id, g) {
    let c = g.color;
    let marks = if g.sign != () { sign_model(g.sign, if g.sort == "goo" { "light" } else { c }, if g.sort == "goo" { "plain" } else { "jelly" }) } else { "" };
    let mark2 = if g.of != () { sign_model(good(g.of).sign, "light", "plain") } else { "" };
    model("good " + id);
    switch id {
        "ball" => { solid_ball(#{ y: 0.29, size: 0.58, color: "blue" }); solid_can(#{ y: 0.29, w: 0.6, h: 0.17, tilt: 32, roll: 18, color: "pink" }); solid_ball(#{ x: -0.12, y: 0.47, z: 0.13, size: 0.12, color: "light" }); }
        "planet" => { solid_ball(#{ y: 0.29, size: 0.46, color: "purple" }); solid_can(#{ y: 0.29, w: 0.8, h: 0.06, tilt: 52, roll: 20, color: "yellow" }); }
        "bug" => { solid_ball(#{ y: 0.17, w: 0.56, h: 0.42, d: 0.6, color: "pink" }); solid_ball(#{ y: 0.17, z: 0.29, size: 0.27, color: "ink" }); for p in [[-0.14, -0.02], [0.14, -0.02], [0.0, -0.17], [-0.1, 0.15], [0.12, 0.14]] { solid_ball(#{ x: p[0], y: 0.33, z: p[1], w: 0.12, h: 0.1, d: 0.12, color: "green" }); } }
        "fish" => { solid_ball(#{ y: 0.26, w: 0.6, h: 0.4, d: 0.26, color: "green" }); solid_block(#{ x: 0.32, y: 0.27, w: 0.24, h: 0.24, d: 0.09, roll: 45, color: "orange" }); solid_block(#{ y: 0.46, x: -0.02, w: 0.2, h: 0.2, d: 0.08, roll: 45, color: "orange" }); solid_ball(#{ x: -0.17, y: 0.32, z: 0.12, size: 0.13, color: "light" }); solid_ball(#{ x: -0.18, y: 0.33, z: 0.17, size: 0.07, color: "ink" }); }
        "cog" => solid_model("cog cog", #{ y: 0.17, size: 0.62, tilt: 24 }),
        "boat" => { solid_block(#{ y: 0.12, w: 0.62, h: 0.2, d: 0.34, round: 0.09, color: "blue" }); solid_can(#{ y: 0.38, w: 0.05, h: 0.42, color: "light" }); solid_block(#{ x: 0.12, y: 0.4, w: 0.24, h: 0.24, d: 0.04, roll: 45, color: "pink" }); }
        "flower" => { for k in 0..5 { let a = k * 1.2566; solid_ball(#{ x: sin(a) * 0.2, y: 0.36 + cos(a) * 0.17, z: 0.0 - cos(a) * 0.1, size: 0.24, color: "orange" }); } solid_ball(#{ y: 0.37, z: 0.06, size: 0.2, color: "yellow" }); solid_can(#{ y: 0.1, w: 0.06, h: 0.24, color: "green" }); solid_ball(#{ x: 0.14, y: 0.09, w: 0.26, h: 0.1, d: 0.14, roll: 24, color: "green" }); }
        "robot" => { solid_block(#{ y: 0.17, w: 0.36, h: 0.28, d: 0.28, round: 0.05, color: "blue" }); solid_block(#{ y: 0.45, w: 0.44, h: 0.28, d: 0.3, round: 0.06, color: "cog" }); for k in [-1, 1] { solid_ball(#{ x: k * 0.1, y: 0.47, z: 0.15, size: 0.12, color: "light" }); solid_can(#{ x: k * 0.13, y: 0.03, w: 0.12, h: 0.08, color: "ink" }); } solid_ball(#{ y: 0.65, size: 0.12, color: "pink", look: "glow" }); }
        "rocket" => { solid_can(#{ y: 0.3, w: 0.3, h: 0.36, color: "light" }); solid_can(#{ y: 0.6, w: 0.3, h: 0.24, top: 0.05, color: "yellow" }); solid_ball(#{ y: 0.33, z: 0.14, size: 0.15, color: "purple" }); for k in [-1, 1] { solid_block(#{ x: k * 0.17, y: 0.13, w: 0.17, h: 0.17, d: 0.06, roll: 45, color: "purple" }); } solid_can(#{ y: 0.07, w: 0.18, h: 0.12, top: 1.5, color: "orange", look: "glow" }); }
        _ => {
            if g.sort == "goo" { solid_ball(#{ y: 0.27, w: 0.6, h: 0.54, d: 0.58, color: c, look: "jelly" }); solid_model(marks, #{ y: 0.46, z: 0.2, size: 0.3, tilt: -48 }); }
            else if g.sort == "kit" { let m = content("machine " + g.kit); solid_block(#{ y: 0.24, w: 0.56, h: 0.46, d: 0.5, round: 0.07, color: m.color }); solid_block(#{ y: 0.24, w: 0.58, h: 0.12, d: 0.52, color: "light" }); solid_model("cog gold", #{ y: 0.49, size: 0.34 }); }
            else { solid_model(marks, #{ y: 0.33, size: 0.62, tilt: -26 }); }
        }
    }
    end_model();
}
fn base_of(color) {
    solid_block(#{ y: 0.05, w: 0.98, h: 0.1, d: 0.98, round: 0.05, color: "steel" });
    solid_block(#{ y: 0.22, w: 0.9, h: 0.32, d: 0.9, round: 0.09, color: "shell" });
    solid_block(#{ y: 0.24, w: 0.94, h: 0.1, d: 0.94, round: 0.05, color: color });
    // The spout that shows which way it gives
    solid_block(#{ y: 0.2, z: -0.47, w: 0.5, h: 0.22, d: 0.14, round: 0.04, color: color });
    for s in [-1, 1] { solid_block(#{ x: s * 0.1, y: 0.4, z: -0.36, w: 0.24, h: 0.03, d: 0.08, turn: s * -42, color: color }); }
}
fn machine_model(k, color) {
    model("machine " + k);
    switch k {
        "mixer" => { base_of(color); solid_can(#{ y: 0.42, w: 0.74, h: 0.1, color: "steel2" }); }
        "press" => { base_of(color); solid_can(#{ y: 0.42, w: 0.6, h: 0.08, color: "steel2" }); for s in [-1, 1] { solid_can(#{ x: s * 0.36, y: 0.72, w: 0.12, h: 0.7, color: "steel2" }); } solid_block(#{ y: 1.1, w: 0.92, h: 0.18, d: 0.4, round: 0.07, color: color }); }
        "painter" => { base_of(color); for s in [-1, 1] { solid_block(#{ x: s * 0.36, y: 0.64, w: 0.12, h: 0.54, d: 0.3, round: 0.05, color: "shell" }); } solid_block(#{ y: 0.94, w: 0.86, h: 0.14, d: 0.36, round: 0.06, color: color }); }
        "builder" => { base_of(color); solid_block(#{ y: 0.42, w: 0.6, h: 0.08, d: 0.6, round: 0.03, color: "steel2" }); solid_can(#{ x: 0.34, y: 0.72, z: 0.1, w: 0.14, h: 0.66, color: "shell" }); solid_ball(#{ x: 0.34, y: 1.06, z: 0.1, size: 0.22, color: color }); }
        "maker" => {
            base_of(color);
            solid_block(#{ y: 0.62, z: 0.02, w: 0.8, h: 0.5, d: 0.66, round: 0.12, color: color });
            solid_block(#{ y: 0.64, z: 0.33, w: 0.5, h: 0.3, d: 0.08, round: 0.05, color: "ink" });
            for s in [-1, 1] { solid_can(#{ x: s * 0.27, y: 0.98, z: -0.14, w: 0.17, h: 0.34, color: "steel2" }); solid_can(#{ x: s * 0.27, y: 1.15, z: -0.14, w: 0.22, h: 0.06, color: "shell" }); }
        }
        "splitter" => { solid_block(#{ y: 0.05, w: 0.98, h: 0.14, d: 0.98, round: 0.05, color: "steel" }); solid_can(#{ y: 0.1, w: 0.86, h: 0.1, color: color }); }
        "store" => { base_of(color); solid_can(#{ y: 0.42, w: 0.82, h: 0.08, color: "steel2" }); }
        "counter" => { solid_can(#{ y: 0.07, w: 1.0, h: 0.14, color: "steel" }); solid_can(#{ y: 0.17, w: 0.94, h: 0.1, color: color }); solid_can(#{ y: 0.23, w: 0.8, h: 0.04, color: "light" }); }
    }
    end_model();
}

/* ---- Drawing ---- */

fn look_at(x, z, wide) { camera_flat(x, 11.0, z + 8.6, x, 0.0, z, wide); }

fn draw() {
    make_models();
    look_at(this.cx, this.cz, this.wide());
    sky("sky", "sky");
    this.draw_floor();
    this.floor.show_belts(#{ y: 0.17, over: 0.33, moved: this.moved, time: if this.talking() { 0.0 } else { this.time } });
    for i in 0..this.many { let t = this.floor[i]; if this.seen(t.r, t.c) { this.draw_thing(t); } }
    this.draw_hands();
    this.draw_bubbles();
    this.over();
}
fn draw_floor() {
    if model("plot") {
        solid_block(#{ y: -0.5, w: 8.0, h: 0.92, d: 8.0, color: "edge" });
        for r in 0..8 { for c in 0..8 { solid_block(#{ x: c - 3.5, y: -0.06, z: r - 3.5, w: 0.965, h: 0.12, d: 0.965, round: 0.04, color: if (r + c) % 2 == 0 { "tile" } else { "tile2" } }); solid_block(#{ x: c - 3.5, y: -0.05, z: r - 3.5, w: 0.8, h: 0.115, d: 0.8, round: 0.03, color: mix(if (r + c) % 2 == 0 { "tile" } else { "tile2" }, "light", 0.1) }); } }
        // (A brass rim, with bolts, and pipes along its foot)
        for s in [-1, 1] { for w in 0..2 { let long = if w == 0 { 8.0 } else { 0.06 }; let deep = if w == 0 { 0.06 } else { 8.0 }; let x = if w == 0 { 0.0 } else { s * 3.98 }; let z = if w == 0 { s * 3.98 } else { 0.0 }; solid_block(#{ x: x, y: -0.03, z: z, w: long, h: 0.12, d: deep, round: 0.03, color: "gold" }); solid_can(#{ x: x * 1.01, y: -0.62, z: z * 1.01, w: 0.2, h: 7.9, tilt: if w == 0 { 0 } else { 90 }, roll: if w == 0 { 90 } else { 0 }, color: "steel" }); } }
        for k in 0..4 { let x = if k % 2 == 0 { -3.84 } else { 3.84 }; let z = if k < 2 { -3.84 } else { 3.84 }; solid_can(#{ x: x, y: 0.0, z: z, w: 0.26, h: 0.08, round: 0.03, color: "gold" }); solid_ball(#{ x: x, y: 0.05, z: z, w: 0.12, h: 0.06, d: 0.12, color: "light" }); }
        end_model();
    }
    // What isn't yours yet is under a sea of goo
    solid_block(#{ x: 12, y: -1.6, z: 16, w: 90, h: 1, d: 90, color: "sea", look: "water" });
    this.draw_swimmers();
    let half = this.wide() / 2.0 + 4.6;
    let gap = this.wide() * 0.95 + 5.2;
    for p in this.plots { let x = p % 3 * 8 + 4.0; let z = p / 3 * 8 + 4.0; if abs(x - this.cx) < half && abs(z - this.cz) < gap { solid_model("plot", #{ x: x, z: z }); } }
    if this.n < setting("land_from") { return; }
    for p in this.lands {
        let x = p % 3 * 8 + 4.0; let z = p / 3 * 8 + 4.0;
        if abs(x - this.cx) > half || abs(z - this.cz) > gap { continue; }
        solid_block(#{ x: x, y: -0.72, z: z, w: 7.3, h: 0.5, d: 7.3, round: 0.2, color: fade("land", 0.5), look: "jelly" });
    }
}
// Goos on swim rings float around the floor, wherever there's sea
fn draw_swimmers() {
    for s in content("swimmers") {
        let x = s[0] + wave(0.31, s[0]) * 0.9; let z = s[1] + wave(0.23, s[1]) * 0.7;
        if this.plots.contains(plot_of(z.floor().to_int(), x.floor().to_int())) && x > 0.0 && x < 24.0 && z > 0.0 && z < 32.0 { continue; }
        if !this.seen(z, x) || (this.n >= setting("land_from") && x > 0.0 && x < 24.0 && z > 0.0 && z < 32.0 && this.next_to_mine(plot_of(z.to_int(), x.to_int()))) { continue; }
        let up = -1.12 + wave(1.1, s[0]) * 0.05;
        for k in 0..12 { let a = k * 0.5236; solid_ball(#{ x: x + sin(a) * 0.5, y: up + 0.12, z: z + cos(a) * 0.5, w: 0.36, h: 0.3, d: 0.36, color: if k % 2 == 0 { s[2] } else { "light" } }); }
        solid_goo(#{ name: "swims " + s[0], x: x, y: up - 0.1, z: z, w: 0.8, h: 0.9, color: s[3], wears: [s[4]], turn: wave(0.2, s[1]) * 40.0 });
    }
}
fn squash(t) { let p = t.pop ?? 0.0; if p <= 0.0 { 0.0 } else { sin(p * 9.4) * p * 0.16 } }

fn draw_thing(t) {
    let x = t.c + 0.5; let z = t.r + 0.5;
    let pop = squash(t);
    switch t.k {
        "spring" => {
            let beat = wave(2.6, x) * 0.05 + pop;
            let c = good(t.good).color;
            solid_can(#{ x: x, y: 0.06, z: z, w: 0.98, h: 0.12, color: "steel" });
            solid_can(#{ x: x, y: 0.14, z: z, w: 0.9, h: 0.16, top: 0.86, color: mix(c, "ink", 0.18) });
            solid_ball(#{ x: x, y: 0.3, z: z, w: 0.72 - beat * 0.6, h: 0.56 + beat * 2.0, d: 0.72 - beat * 0.6, color: c, look: "jelly" });
            solid_model(sign_model(good(t.good).sign, "light", "plain"), #{ x: x, y: 0.5 + beat, z: z + 0.2, size: 0.4, tilt: -50 });
            for k in 0..3 { let a = k * 2.09 + 0.5; let up = (this.time * 0.6 + k * 0.33) % 1.0; solid_ball(#{ x: x + sin(a) * 0.36, y: 0.14 + up * 0.34, z: z + cos(a) * 0.36, size: 0.15 * (1.0 - up), color: c, look: "jelly" }); }
        }
        "counter" => {
            solid_model("machine counter", #{ x: x, z: z });
            if t.first == true {
                let who = content("folk")[this.order.who];
                solid_goo(#{ name: "guest " + this.n, x: x, y: 0.24 + (if this.joy > 0.0 { abs(wave(9.0, 0.0)) * 0.25 } else { 0.0 }), z: z, w: 0.92, h: 1.0 + pop, color: who.color, eyes: who.eyes, wears: who.wears, mood: if this.joy > 0.0 { "joy" } else if this.hearts() == 0 { "sleepy" } else { "happy" } });
            } else { solid_goo(#{ name: "keeper " + t.id, x: x, y: 0.24, z: z, w: 0.74, h: 0.74 + pop, color: "gold", wears: ["bow_tie"] }); }
        }
        "splitter" => {
            solid_model("machine splitter", #{ x: x, z: z });
            let a = glide("split " + t.id, t.next ?? 0) * 90.0;
            solid_can(#{ x: x, y: 0.19, z: z, w: 0.5, h: 0.1, color: "light" });
            for k in [0, 90] { solid_block(#{ x: x, y: 0.26, z: z, w: 0.74, h: 0.08, d: 0.12, round: 0.03, turn: k - a, color: "steel2" }); }
        }
        "store" => {
            solid_model("machine store", #{ x: x, z: z, turn: t.to * -90 });
            let n = 0;
            let most = ();
            for id in t.bag.keys() { n += t.bag[id]; if most == () { most = id; } }
            let full = min(n * 1.0 / t.most, 1.0);
            if n > 0 { let h = 0.1 + full * 0.58; solid_can(#{ x: x, y: 0.46 + h / 2.0, z: z, w: 0.62, h: h, color: good(most).color ?? "cog", look: "jelly" }); }
            solid_can(#{ x: x, y: 0.84, z: z, w: 0.74, h: 0.76, color: fade("glass", 0.26), look: "jelly" });
            solid_can(#{ x: x, y: 1.25 + pop, z: z, w: 0.8, h: 0.1, color: "store" });
            solid_ball(#{ x: x, y: 1.33 + pop, z: z, size: 0.16, color: "light" });
        }
        _ => this.draw_machine(t, x, z, pop)
    }
}
fn draw_machine(t, x, z, pop) {
    solid_model("machine " + t.k, #{ x: x, z: z, turn: t.to * -90 });
    let g = good(t.good);
    let c = g.color ?? "cog";
    let work = if t.on == true { t.work } else { 0.0 };
    let busy = t.on == true && t.held < 1.0;
    let shake = if busy { sin(this.time * 24.0 + x) * 0.012 } else { 0.0 };
    switch t.k {
        "mixer" => {
            // What came in swirls until it's one color
            let ids = t.needs.keys();
            let had = 0; for id in t.bag.keys() { had += t.bag[id]; }
            let tall = if busy { 0.42 } else if had > 0 { 0.24 } else { 0.08 };
            tall = glide("mix " + t.id, tall) + pop;
            let a = this.time * 5.0;
            if tall > 0.1 {
                solid_can(#{ x: x, y: 0.45 + tall / 2.0, z: z, w: 0.6 - pop, h: tall, color: if busy { mix(good(ids[0]).color, c, work) } else { mix(c, "ink", 0.12) }, look: "jelly" });
                if busy { for k in 0..2 { solid_ball(#{ x: x + sin(a + k * 3.14) * 0.16, y: 0.47 + tall, z: z + cos(a + k * 3.14) * 0.16, w: 0.24, h: 0.14, d: 0.24, color: mix(good(ids[k % ids.len()]).color, c, work * 0.8), look: "jelly" }); } }
            }
            solid_can(#{ x: x, y: 0.76, z: z, w: 0.7, h: 0.62, color: fade("glass", 0.24), look: "jelly" });
            solid_can(#{ x: x + shake, y: 1.1, z: z, w: 0.76, h: 0.1, color: "mixer" });
            solid_can(#{ x: x + shake, y: 1.2, z: z, w: 0.3, h: 0.14, color: "steel2" });
        }
        "press" => {
            let down = if busy { let w = work; if w < 0.55 { w / 0.55 } else if w < 0.75 { 1.0 } else { (1.0 - w) * 4.0 } } else { 0.0 };
            down = down * down;
            if busy { let h = 0.36 - down * 0.24; solid_ball(#{ x: x, y: 0.46 + h / 2.0, z: z, w: 0.4 + down * 0.2, h: h, d: 0.4 + down * 0.2, color: c, look: "jelly" }); }
            solid_can(#{ x: x, y: 1.0 - down * 0.18, z: z, w: 0.16, h: 0.3 + down * 0.3, color: "steel2" });
            solid_can(#{ x: x, y: 0.9 - down * 0.3 + pop, z: z, w: 0.56, h: 0.14, color: "press" });
        }
        "painter" => {
            let ink = if t.needs.keys().len() > 1 { good(t.needs.keys()[if good(t.needs.keys()[0]).sort == "goo" { 0 } else { 1 }]).color } else { c };
            solid_can(#{ x: x, y: 1.14 + pop, z: z, w: 0.44, h: 0.3, color: ink, look: "jelly" });
            solid_can(#{ x: x, y: 1.31 + pop, z: z, w: 0.24, h: 0.08, color: "shell" });
            let swing = if busy { sin(this.time * 9.0) * 0.2 } else { 0.0 };
            solid_can(#{ x: x + swing, y: 0.79, z: z, w: 0.13, h: 0.2, top: 2.0, tilt: 180, color: "steel2" });
            if busy { solid_can(#{ x: x + swing, y: 0.6, z: z, w: 0.34, h: 0.3, top: 0.3, color: fade(ink, 0.45), look: "jelly" }); solid_model("good " + t.good, #{ x: x, y: 0.4, z: z, size: 0.62 }); }
        }
        "builder" => {
            let hit = if busy { let w = (work * 3.0) % 1.0; if w < 0.7 { w / 0.7 } else { (1.0 - w) / 0.3 } } else { 0.2 };
            if busy { solid_model("good " + t.good, #{ x: x - 0.05, y: 0.45, z: z, size: 0.45 + work * 0.35 }); }
            let s = [[0.0, 1.0], [1.0, 0.0], [0.0, -1.0], [-1.0, 0.0]][t.to];
            let px = x + 0.34 * s[1] - 0.1 * s[0]; let pz = z + 0.34 * s[0] + 0.1 * s[1];
            solid_block(#{ x: (px + x) / 2.0, y: 1.04 + hit * 0.18, z: (pz + z) / 2.0, w: 0.52, h: 0.12, d: 0.12, turn: t.to * -90, roll: -14.0 + hit * 30.0, round: 0.04, color: "steel2" });
            solid_can(#{ x: x, y: 0.94 + hit * 0.24 + pop, z: z, w: 0.26, h: 0.22, round: 0.03, color: "builder" });
        }
        _ => {
            let a = if busy { this.time * 120.0 } else { 0.0 };
            solid_model("cog gold", #{ x: x - 0.1, y: 1.0 + shake + pop, z: z + 0.12, size: 0.5, turn: a });
            solid_model("cog steel2", #{ x: x + 0.24, y: 0.98 + pop, z: z + 0.24, size: 0.32, turn: -a * 1.5 });
            solid_ball(#{ x: x, y: 0.42, z: z + 0.44, size: 0.13, color: if busy { "good" } else { "mark" }, look: "glow" });
            if busy { for s in [-1, 1] { let up = (this.time * 0.8 + s * 0.25 + 0.25) % 1.0; solid_ball(#{ x: x + s * 0.27, y: 1.2 + up * 0.6, z: z - 0.14, size: 0.1 + up * 0.18, color: fade("light", 0.5 * (1.0 - up)), look: "jelly" }); } }
        }
    }
}
fn outline(r, c, color) {
    for s in [[-1, 0], [1, 0], [0, -1], [0, 1]] { solid_block(#{ x: c + 0.5 + s[1] * 0.48, y: 0.1, z: r + 0.5 + s[0] * 0.48, w: if s[1] == 0 { 1.04 } else { 0.08 }, h: 0.12, d: if s[1] == 0 { 0.08 } else { 1.04 }, color: color, look: "glow" }); }
}
fn draw_hands() {
    let i = this.chosen();
    if i >= 0 {
        let t = this.floor[i];
        if is_belt(t) { for at in this.line_of(i) { outline(at[0] / 100, at[0] % 100, "light"); } } else { outline(t.r, t.c, "light"); }
    }
    if this.keys { outline(this.cur[0], this.cur[1], "gold"); }
    if this.draft != () && this.draft.len() > 1 {
        let n = this.draft.len();
        for k in 0..n {
            let a = this.draft[k];
            solid_block(#{ x: a[1] + 0.5, y: 0.26, z: a[0] + 0.5, w: 0.34, h: 0.1, d: 0.34, round: 0.04, color: "mark", look: "glow" });
            if k + 1 < n { let b = this.draft[k + 1]; solid_block(#{ x: (a[1] + b[1]) / 2.0 + 0.5, y: 0.26, z: (a[0] + b[0]) / 2.0 + 0.5, w: if a[0] == b[0] { 0.8 } else { 0.18 }, h: 0.08, d: if a[0] == b[0] { 0.18 } else { 0.8 }, color: "mark", look: "glow" }); }
        }
        let e = this.draft[n - 1];
        solid_ball(#{ x: e[1] + 0.5, y: 0.4, z: e[0] + 0.5, size: 0.42 + wave(4.0, 0.0) * 0.04, color: "mark", look: "glow" });
    }
}
// What something that's stuck is waiting for
fn draw_bubbles() {
    let w = this.wide();
    let shown = 0;
    for i in this.stuck {
        if i >= this.floor.len() || shown > 11 { continue; }
        let t = this.floor[i];
        if t.held < 5.0 || !this.seen(t.r, t.c) { continue; }
        let why = t.lacks;
        let good_id = if is_belt(t) { if t.has != "" { t.has } else { t.has2 ?? "" } } else if t.k == "splitter" { t.has } else { why };
        // (A machine that waits for room is fine, unless what it made has nowhere to go)
        if why == "room" { let s = step(t.to); if this.at(t.r + s[0], t.c + s[1]) >= 0 { continue; } why = "end"; good_id = t.good; }
        if why == "" || good_id == () { continue; }
        shown += 1;
        let p = on_screen(t.c + 0.5, if is_belt(t) || t.k == "splitter" { 0.75 } else { 1.45 }, t.r + 0.5);
        if p.y < 0.24 || p.y > this.high() - 0.2 { continue; }
        let s = 0.82 / w + 0.012 + wave(3.0, t.id) * 0.0025;
        oval(p.x - s / 2.0, p.y - s, s, s, "light");
        oval(p.x - s * 0.1, p.y + s * 0.02, s * 0.2, s * 0.2, "light");
        icon(good_id, p.x, p.y - s / 2.0, s * 0.62);
        if why == "refused" || why == "end" { ring(p.x - s / 2.0, p.y - s, s, s, s * 0.1, "bad"); line(p.x - s * 0.33, p.y - s * 0.83, p.x + s * 0.33, p.y - s * 0.17, s * 0.09, "bad"); }
        else { plain_oval(p.x + s * 0.2, p.y - s * 1.08, s * 0.44, s * 0.44, "ask"); text("?", p.x + s * 0.42, p.y - s * 0.855, s * 0.4, "light"); }
    }
}

/* ---- Pictures of goods, for words and buttons ---- */

fn icon(id, x, y, s) {
    let g = good(id);
    let c = g.color;
    let h = s / 2.0;
    switch id {
        "ball" => { oval(x - h, y - h, s, s, "blue"); tube([[x - h * 0.8, y + h * 0.3], [x + h * 0.8, y - h * 0.3]], s * 0.26, "pink"); }
        "planet" => { oval(x - h * 0.72, y - h * 0.72, s * 0.72, s * 0.72, "purple"); tube([[x - h, y + h * 0.32], [x + h, y - h * 0.32]], s * 0.2, "yellow"); }
        "bug" => { oval(x - h * 0.4, y - h, s * 0.4, s * 0.4, "ink"); oval(x - h * 0.8, y - h * 0.68, s * 0.8, s * 0.84, "pink"); for p in [[-0.35, -0.2], [0.35, -0.2], [0.0, 0.18], [-0.3, 0.5], [0.3, 0.5]] { plain_oval(x + p[0] * h - s * 0.08, y + p[1] * h - s * 0.08, s * 0.16, s * 0.16, "green"); } }
        "fish" => { rect(x + h * 0.42, y - h * 0.36, s * 0.34, s * 0.34, s * 0.05, "orange", 45); oval(x - h, y - h * 0.62, s * 0.8, s * 0.62, "green"); plain_oval(x - h * 0.7, y - h * 0.32, s * 0.16, s * 0.16, "light"); plain_oval(x - h * 0.66, y - h * 0.26, s * 0.09, s * 0.09, "ink"); }
        "cog" => { for d in [0, 45, 90, 135] { rect(x - h, y - s * 0.12, s, s * 0.24, s * 0.05, c ?? "cog", d); } oval(x - h * 0.74, y - h * 0.74, s * 0.74, s * 0.74, "cog"); plain_oval(x - h * 0.3, y - h * 0.3, s * 0.3, s * 0.3, "ink"); }
        "boat" => { rect(x - h * 0.06, y - h, s * 0.07, s * 0.7, 0.0, "ink"); triangle(x, y - h * 0.9, s * 0.42, s * 0.52, "pink"); rect(x - h, y + h * 0.3, s, s * 0.32, s * 0.13, "blue"); }
        "flower" => { rect(x - s * 0.04, y, s * 0.08, h, 0.0, "green"); sign("flower", x - h * 0.8, y - h, s * 0.8, s * 0.8, "orange"); plain_oval(x - s * 0.1, y - h * 0.44, s * 0.2, s * 0.2, "yellow"); sign("leaf", x, y + h * 0.4, s * 0.34, s * 0.3, "green"); }
        "robot" => { rect(x - h * 0.6, y + h * 0.15, s * 0.6, s * 0.4, s * 0.08, "blue"); rect(x - h * 0.8, y - h * 0.8, s * 0.8, s * 0.5, s * 0.1, "cog"); for k in [-1, 1] { plain_oval(x + k * h * 0.38 - s * 0.08, y - h * 0.48, s * 0.16, s * 0.16, "light"); } plain_oval(x - s * 0.07, y - h * 1.06, s * 0.14, s * 0.14, "pink"); }
        "rocket" => { triangle(x - h * 0.4, y - h, s * 0.4, s * 0.34, "yellow"); rect(x - h * 0.4, y - h * 0.4, s * 0.4, s * 0.5, s * 0.06, "light"); triangle(x - h * 0.9, y + h * 0.2, s * 0.3, s * 0.32, "purple"); triangle(x + h * 0.3, y + h * 0.2, s * 0.3, s * 0.32, "purple"); plain_oval(x - s * 0.09, y - h * 0.2, s * 0.18, s * 0.18, "purple"); sign("drop", x - s * 0.12, y + h * 0.6, s * 0.24, s * 0.24, "orange", 180); }
        _ => {
            if g.sort == "goo" { oval(x - h, y - h, s, s, c); plain_sign(g.sign, x - s * 0.27, y - s * 0.27, s * 0.54, s * 0.54, "light"); }
            else if g.sort == "kit" { rect(x - h, y - h * 0.84, s, s * 0.88, s * 0.14, content("machine " + g.kit).color); machine_icon(g.kit, x, y, s * 0.6, "light"); }
            else { sign(g.sign, x - h, y - h, s, s, c); }
        }
    }
}
// Machines are told apart by a sign of their own
fn machine_icon(k, x, y, s, color) {
    let h = s / 2.0;
    switch k {
        "mixer" => { plain_rect(x - h * 0.7, y - h * 0.5, s * 0.7, s * 0.72, color); for d in [0, 1] { plain_oval(x - h * 0.45 + d * h * 0.42, y - h * 0.2 + d * h * 0.42, s * 0.26, s * 0.26, "ink"); } plain_rect(x - h * 0.9, y - h * 0.86, s * 0.9, s * 0.14, color); }
        "press" => { plain_rect(x - h * 0.9, y - h * 0.95, s * 0.9, s * 0.16, color); plain_rect(x - s * 0.07, y - h * 0.8, s * 0.14, s * 0.32, color); plain_rect(x - h * 0.66, y - h * 0.2, s * 0.66, s * 0.17, color); plain_oval(x - h * 0.6, y + h * 0.34, s * 0.6, s * 0.26, color); }
        "painter" => { plain_rect(x - h * 0.8, y - h * 0.9, s * 0.74, s * 0.34, color); line(x + h * 0.7, y - h * 0.56, x + h * 0.7, y - h * 0.02, s * 0.09, color); line(x + h * 0.7, y - h * 0.02, x, y - h * 0.02, s * 0.09, color); line(x, y - h * 0.02, x, y + h * 0.8, s * 0.17, color); }
        "builder" => { line(x - h * 0.6, y + h * 0.8, x + h * 0.2, y - h * 0.3, s * 0.15, color); plain_rect(x - h * 0.42, y - h * 0.88, s * 0.64, s * 0.36, 0.0, color, 38); }
        "maker" => { for d in [0, 45, 90, 135] { plain_rect(x - h, y - s * 0.11, s, s * 0.22, 0.0, color, d); } plain_oval(x - h * 0.7, y - h * 0.7, s * 0.7, s * 0.7, color); plain_oval(x - h * 0.3, y - h * 0.3, s * 0.3, s * 0.3, "ink"); }
        "splitter" => { line(x, y + h * 0.9, x, y, s * 0.15, color); for d in [-1, 1] { line(x, y, x + d * h * 0.6, y - h * 0.5, s * 0.15, color); plain_triangle(x + d * h * 0.66 - s * 0.17, y - h * 0.98, s * 0.34, s * 0.3, color); } }
        "store" => { plain_oval(x - h * 0.8, y - h * 0.95, s * 0.8, s * 0.36, color); plain_rect(x - h * 0.8, y - h * 0.5, s * 0.8, s * 0.6, color); plain_oval(x - h * 0.8, y + h * 0.35, s * 0.8, s * 0.36, color); for d in [0, 1] { plain_rect(x - h * 0.8, y - h * 0.28 + d * h * 0.5, s * 0.8, s * 0.06, "ink"); } }
        _ => { plain_oval(x - h * 0.55, y - h * 0.9, s * 0.55, s * 0.55, color); plain_rect(x - h * 0.95, y + h * 0.3, s * 0.95, s * 0.3, color); }
    }
}

/* ---- Words and buttons over the floor ---- */

fn over() {
    let h = this.high();
    this.draw_order();
    coin_badge(short(this.coins), 0.7, 0.03, 0.27);
    if this.talking() { this.draw_talk(); return; }
    if this.away != () { this.draw_welcome("blue"); return; }
    if this.sheet == "" && this.n >= setting("land_from") {
        for p in this.lands {
            let at = on_screen(p % 3 * 8 + 4.0, -0.5, p / 3 * 8 + 4.0);
            if at.x < 0.08 || at.x > 0.92 || at.y < 0.27 || at.y > h - 0.26 { continue; }
            rect(at.x - 0.13, at.y - 0.042, 0.26, 0.084, 0.042, "shade");
            text("+", at.x - 0.095, at.y, 0.07, "light");
            coins_text(this.plot_price(), at.x - 0.065, at.y, 0.044, "light");
        }
    }
    this.draw_note(0.245);
    if this.sheet != "" { this.draw_sheet(); return; }
    let all = this.spots();
    let i = this.chosen();
    if this.tool != "" {
        let m = content("machine " + this.tool);
        rect(0.02, h - 0.175, 0.96, 0.155, 0.05, "shade");
        plain_oval(0.045, h - 0.15, 0.105, 0.105, m.color);
        machine_icon(this.tool, 0.0975, h - 0.0975, 0.062, "light");
        text_box("Tap the floor to put it down", 0.165, h - 0.155, 0.41, 0.115, 0.042, "light");
        let b = spot_named(all, "away");
        draw_button(b, if this.hand == () { "Never mind" } else if this.hand.first == true { "Put it back" } else { "Sell for " + this.hand.paid }, "button", true);
    } else if i >= 0 { this.draw_panel(this.floor[i], all); }
    else { this.draw_tools(all); }
    for b in all { if b.id == "up" || b.id == "zoom" {
        rect(b.x, b.y, b.w, b.h, 0.035, "shade");
        let mx = b.x + b.w / 2.0; let my = b.y + b.h / 2.0;
        if b.id == "up" { sign("bolt", mx - 0.034, my - 0.034, 0.068, 0.068, "gold"); }
        else { ring(mx - 0.032, my - 0.034, 0.052, 0.052, 0.009, "light"); line(mx + 0.014, my + 0.012, mx + 0.032, my + 0.03, 0.012, "light"); line(mx - 0.017, my - 0.008, mx + 0.005, my - 0.008, 0.007, "light"); if this.far { line(mx - 0.006, my - 0.019, mx - 0.006, my + 0.003, 0.007, "light"); } }
    } }
    if this.n == 1 && this.draft == () {
        let any = false;
        for t in this.floor { if t.does == "belt" { any = true; break; } }
        if !any {
            hint("Slide from the blue spring to the goo", 1.3);
            // A finger shows the way
            let a = on_screen(9.5, 0.4, 10.5); let b = on_screen(11.5, 0.4, 14.5);
            let part = (this.time * 0.45) % 1.3;
            let p = min(part * 1.25, 1.0);
            let x = if p < 0.6 { a.x } else { a.x + (b.x - a.x) * (p - 0.6) / 0.4 }; let y = if p < 0.6 { a.y + (b.y - a.y) * p / 0.6 } else { b.y };
            glow(x - 0.07, y - 0.07, 0.14, 0.14, 0.04, "#ffd34dd0"); oval(x - 0.034, y - 0.034, 0.068, 0.068, "ask"); ring(x - 0.034, y - 0.034, 0.068, 0.068, 0.01, "light");
        }
    }
}
fn draw_order() {
    let who = content("folk")[this.order.who];
    rect(0.02, 0.02, 0.66, 0.185, 0.05, "shade");
    goo(#{ name: "asks " + this.n, x: 0.035, y: 0.028, size: 0.125, color: who.color, eyes: who.eyes, mood: if this.joy > 0.0 { "joy" } else if this.hearts() == 0 { "sleepy" } else { "happy" } });
    let hearts = this.hearts();
    for k in 0..3 { sign("heart", 0.044 + k * 0.038, 0.158, 0.034, 0.034, if k < hearts { "pink" } else { fade("light", 0.25) }); }
    for k in 0..this.order.goods.len() {
        let g = this.order.goods[k];
        let x = 0.2875 + k * 0.15;
        rect(x - 0.068, 0.033, 0.136, 0.158, 0.035, fade("light", 0.14));
        icon(g[0], x, 0.086, 0.076 * (1.0 + changed("got " + k, g[2]) * 0.3));
        if g[2] >= g[1] { sign("check", x - 0.024, 0.135, 0.048, 0.048, "good"); } else { text("" + g[2] + "/" + g[1], x, 0.162, 0.044, "light"); }
    }
    if this.order.goods.len() == 1 { text_box(who.name + " asks for " + good(this.order.goods[0][0]).name, 0.375, 0.03, 0.29, 0.16, 0.042, "light"); }
    badge("Order " + this.n, 0.7, 0.122, 0.27);
}
fn draw_tools(all) {
    for b in all {
        if !b.id.starts_with("tool ") { continue; }
        let k = b.id.sub_string(5);
        let m = content("machine " + k);
        let free = this.stock[k] ?? 0;
        let on = free > 0 || this.coins >= m.price;
        let mid = b.x + b.w / 2.0;
        rect(b.x, b.y, b.w, b.h, 0.032, "shade");
        if b.h < 0.13 {
            let s = 0.066; let left = b.x + s + 0.016; let room = b.x + b.w - left - 0.01; let words = m.name.split(" ");
            oval(b.x + 0.009, b.y + 0.012, s, s, if on { m.color } else { "off" }); machine_icon(k, b.x + 0.009 + s / 2.0, b.y + 0.012 + s / 2.0, s * 0.56, "light");
            text(if free > 0 { "" + free + " free" } else { "" + m.price }, left + room / 2.0, b.y + 0.045, fits("8 free", room, 0.046), if on { "gold" } else { fade("light", 0.6) });
            text(m.name, mid, b.y + 0.097, fits(m.name, b.w * 0.92, 0.036), "light");
            continue;
        }
        let s = min(b.w * 0.74, 0.082);
        oval(mid - s / 2.0, b.y + 0.012, s, s, if on { m.color } else { "off" });
        machine_icon(k, mid, b.y + 0.012 + s / 2.0, s * 0.56, "light");
        text(m.name, mid, b.y + 0.106, fits(m.name, b.w * 0.94, 0.029), "light");
        if free > 0 { text("" + free + " free", mid, b.y + 0.136, fits("8 free", b.w, 0.032), "gold"); } else { text("" + m.price, mid, b.y + 0.136, 0.032, if on { "gold" } else { fade("light", 0.6) }); }
    }
}
fn draw_formula(id, x, y, s) {
    // Everything it takes, an arrow, and what comes out, around a middle
    let g = good(id);
    let parts = [];
    for part in g.needs.keys() { for k in 0..g.needs[part] { parts.push(part); } }
    let w = (parts.len() + 1) * s * 1.35 + s * 0.4;
    let at = x - w / 2.0 + s * 0.6;
    for k in 0..parts.len() { icon(parts[k], at, y, s); at += s * 1.35; if k + 1 < parts.len() { text("+", at - s * 0.675, y, s * 0.6, "ink"); } }
    sign("arrow", at - s * 0.55, y - s * 0.3, s * 0.6, s * 0.6, "soft");
    icon(id, at + s * 0.75, y, s * 1.1);
}
fn draw_panel(t, all) {
    let h = this.high();
    let makes = makes_something(t.k);
    let top = if makes { h - 0.42 } else { h - 0.27 };
    rect(0.02, top, 0.96, h - top - 0.02, 0.05, "panel");
    let words = if t.k == "belt" { if t.lacks == "refused" { "Nothing at its end takes this" } else if t.lacks == "end" { "This belt leads nowhere yet" } else { "A belt" } } else if t.k == "spring" { "A spring of " + good(t.good).name + ". Slide from it to lay a belt" } else if t.k == "store" { let n = 0; for id in t.bag.keys() { n += t.bag[id]; } "Keeps goods for later orders: " + n + " of " + t.most } else if t.k == "counter" { "Takes orders, and sells the rest" } else if t.k == "splitter" { "Shares between the belts from it" } else { "" };
    if makes { draw_formula(t.good, 0.5, top + 0.056, 0.062); } else { text(words, 0.5, top + 0.057, fits(words, 0.9, 0.044), "ink"); }
    for b in all {
        if b.id.starts_with("make ") {
            let id = b.id.sub_string(5);
            rect(b.x, b.y, b.w, b.h, 0.03, if id == t.good { "button" } else { "slot" });
            icon(id, b.x + b.w / 2.0, b.y + b.h / 2.0, min(b.w * 0.66, 0.08));
        } else if b.y > h - 0.2 { let words = b.label; draw_button(b, words, if b.id == "done" { "off" } else { "button" }, true); }
    }
}
fn draw_sheet() {
    let steps = [];
    if this.sheet.starts_with("how") { for one in way_of(this.sheet.sub_string(4)) { if good(one).by != () { steps.push(one); } } }
    let tall = if this.sheet.starts_with("how") { if steps.len() == 0 { 0.62 } else { 0.17 + min(0.86, steps.len() * 0.15) } } else if this.sheet == "up" { 0.84 } else { 0.74 };
    rect(if this.sheet == "up" { 0.01 } else { 0.04 }, 0.245, if this.sheet == "up" { 0.98 } else { 0.92 }, tall, 0.06, "panel");
    let b = #{ x: 0.83, y: 0.265, w: 0.11, h: 0.1 };
    sign("cross", b.x + 0.025, b.y + 0.02, 0.06, 0.06, "off");
    if this.sheet == "up" {
        text("Make things faster", 0.45, 0.33, 0.055, "ink");
        text("For the whole floor, for good", 0.5, 0.42, 0.042, "soft");
        coins_text(this.coins, 0.5 - coins_wide(this.coins, 0.06) / 2.0, 0.52, 0.06, "ink");
        draw_shop(this.upgrades(), this.coins, 0.62, 0.4);
        return;
    }
    if this.sheet.starts_with("land") {
        text("More floor", 0.45, 0.33, 0.06, "ink");
        text("8 by 8 squares, with two more springs", 0.5, 0.43, 0.042, "soft");
        let p = parse_int(this.sheet.sub_string(5));
        let x = 0.37;
        for s in content("springs") { if plot_of(s[0], s[1]) == p { icon(s[2], x, 0.59, 0.15); x += 0.26; } }
        let price = this.plot_price();
        draw_button(#{ x: 0.2, y: 0.8, w: 0.6, h: 0.13 }, "Open it for " + short(price), "button", this.coins >= price);
        return;
    }
    let id = this.sheet.sub_string(4);
    let name = good(id).name;
    name = "How to make " + name;
    text(name, 0.45, 0.315, fits(name, 0.66, 0.058), "ink");
    if steps.len() == 0 { text("It comes right out of its spring", 0.5, 0.75, 0.045, "soft"); icon(id, 0.5, 0.56, 0.2); return; }
    let each = min(0.86 / steps.len(), 0.15);
    for k in 0..steps.len() {
        let g = good(steps[k]);
        let y = 0.375 + each * (k + 0.5);
        let m = content("machine " + g.by);
        if k % 2 == 0 { plain_rect(0.055, y - each / 2.0, 0.89, each, fade("button", 0.09)); }
        let s = min(each * 0.62, 0.072);
        plain_oval(0.075, y - s * 0.62, s * 1.24, s * 1.24, m.color); machine_icon(g.by, 0.075 + s * 0.62, y, s * 0.72, "light");
        draw_formula(steps[k], 0.46, y, s);
        if this.is_made(steps[k]) { sign("check", 0.86, y - s * 0.4, s * 0.8, s * 0.8, "good"); }
    }
}
