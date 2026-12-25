// Goo City: mark out homes, shops, and workshops along roads, and a town of goos grows there by itself.
//
// The land is a map of squares, `cols` wide, and square i is in row i / cols. Its letters are in `land`: . grass, ~ river,
// ^ hill, t trees, r a road that was there from the start. What stands on each square is in lists with one value for each:
// `k` is what it is ("" for nothing, "road", "wide", "home", "shop", "work", something from content("kinds"), or "+" for the
// rest of something two squares wide), `lv` how far it has grown (0 is an empty lot), `joy` from 0 to 100, `why` what bothers
// it most, and `out` is 1 while its goos have moved away. Nothing a player built is ever taken from them.
//
// The town is worked out a little at a time (`go_round`): power, water, work, shopping, then each lot in turn, and then
// money, goals, and advice. `lots` are the squares goos live and work on, and `has` is one list for each thing the rounds
// find out about them, in the same order. What people see of it all is drawn from pieces made once for each part of the map.

/* ---- Where things are ---- */

// The camera looks from the south and a little from the east. These are the same sums, so a square is found without it
fn sx(x, z) { 0.5 + ((x - this.cx) * 0.866 - (z - this.cz) * 0.5) / this.wide }
fn sy(x, y, z) { 0.8 + ((x - this.cx) * 0.3716 + (z - this.cz) * 0.6436 - y * 0.669) / this.wide }
fn high_of(i) { if this.land[i] == "^" { 0.5 } else { 0.0 } }
fn at_place(x, y, high) {
    let dx = (x - 0.5) * this.wide;
    let w = ((y - 0.8) * this.wide + high * 0.669) / 0.7431;
    [this.cx + dx * 0.866 + w * 0.5, this.cz - dx * 0.5 + w * 0.866]
}
// The square at a place on the screen, or -1. Hills stand in front of what's behind them
fn square_at(x, y) {
    let p = this.at_place(x, y, 0.5);
    let i = this.square(p);
    if i >= 0 && this.land[i] == "^" { return i; }
    let j = this.square(this.at_place(x, y, 0.0));
    if j >= 0 && this.land[j] == "^" { return i; }
    j
}
fn square(p) { if p[0] < 0.0 || p[1] < 0.0 || p[0] >= this.cols || p[1] >= this.rows { -1 } else { p[1].to_int() * this.cols + p[0].to_int() } }
fn zoom_wide(n) { [8.6, 13.5, 25.0][n] }
fn hold_view() { this.cx = limit(this.cx, 1.0, this.cols - 1.0); this.cz = limit(this.cz, 1.0, this.rows - 1.0); }
fn look_at(i) { this.aim = [i % this.cols + 0.5, i / this.cols + 0.5]; }

/* ---- Beginning a town ---- */

fn start(puzzle) {
    let game = #{
        city: 1, cities: #{}, far_city: 4, sheet: "", tool: "", view: "", strokes: [], stroke: [], from: (), tap: -1, keys: false, cur: 0, pen: false, pen_from: 0, minis: (),
        cx: 0.0, cz: 0.0, wide: 8.6, zoom: 0, aim: (), fast: false, time: 0.0, page: 0,
        talk: [], said: 0, quiet: 0.0, told: [], stick: (), pull: [0.0, 0.0], note: "", note_time: 0.0,
        caller: (), met: [], owed: [], call_in: 40.0, last_call: -1
    };
    game.new_town(1);
    game.tell("start");
    game
}
// What a town is, when it's put away while another is open. The rest is worked out again from these
fn own_names() { ["coins", "earned", "last_day", "avg", "t", "day", "star", "goal", "people", "cheer", "popped", "king_done", "flood_seen", "last_seen"] }
// One letter for each thing a square can be: nothing, land that was cleared, roads, lots by how far they've grown and whether
// they're lived in, and the buildings. Many squares with nothing on them are said as how many. It's short, since a state can
// hold so many letters and there may be a lot of towns
fn letters() {
    let all = ["", ".", "road", "wide", "+"];
    for k in ["home", "shop", "work"] { for lv in 0..6 { all.push(k + lv); } for lv in 1..6 { all.push(k + lv + "-"); } }
    for k in content("kinds") { if k != "wide" { all.push(k); } }
    all
}
fn alphabet() { "_.rw+abcdefghijklmnopqstuvxyzABCDEFGHIJKLMNOPQRSTUVWXYZ!$%&*" }
fn packed() {
    let codes = #{};
    let all = letters();
    for n in 0..all.len() { codes[all[n]] = alphabet().sub_string(n, 1); }
    let first = make_level(this.city).rows;
    let out = "";
    let bare = 0;
    for i in 0..this.k.len() {
        let k = this.k[i];
        if is_lot(k) { k = k + this.lv[i] + if this.out[i] == 1 { "-" } else { "" }; }
        if k == "" && this.land[i] == "." && first[i / this.cols].sub_string(i % this.cols, 1) == "t" { k = "."; }
        if k == "" { bare += 1; continue; }
        if bare > 0 { out += bare; bare = 0; }
        out += codes[k];
    }
    out
}
fn unpack(all) {
    let names = #{};
    let list = letters();
    for n in 0..list.len() { names[alphabet().sub_string(n, 1)] = list[n]; }
    this.k = this.k.map(|k| "");
    let i = 0;
    let bare = 0;
    for ch in all {
        let at = "" + ch;
        if "0123456789".contains(at) { bare = bare * 10 + parse_int(at); continue; }
        i += bare;
        bare = 0;
        let k = names[at];
        this.joy[i] = this.cheer * 1.0;
        if k.len() > 4 && ["home", "shop", "work"].contains(k.sub_string(0, 4)) {
            this.lv[i] = parse_int(k.sub_string(4, 1));
            if k.ends_with("-") { this.out[i] = 1; this.joy[i] = 20.0; }
            k = k.sub_string(0, 4);
        }
        if this.land[i] == "t" { this.land[i] = "."; }
        this.k[i] = if k == "." { "" } else { k };
        i += 1;
    }
}

fn new_town(n) {
    let map = make_level(n);
    let land = [];
    let k = [];
    let zero = [];
    let blank = [];
    for row in map.rows { for ch in row { let at = "" + ch; land.push(at); k.push(if at == "r" { "road" } else { "" }); zero.push(0); blank.push(""); if at == "r" { this.cur = land.len() - 1; } } }
    this.land = land; this.k = k; this.lv = zero; this.out = zero; this.why = blank;
    this.joy = []; this.joy.pad(land.len(), 60.0);
    this.rows = map.rows.len(); this.cols = map.rows[0].len(); this.name = map.name;
    this.lots = []; this.doors = []; this.spares = []; this.roads = []; this.field = table(this.rows, this.cols, 0.0); this.busy = table(this.rows, this.cols, 0.0);
    this.has = #{ power: [], water: [], work: [], far: [], shops: [], staff: [], sales: [] };
    this.step = 0; this.tick = 0.0; this.dirty = true;
    this.coins = setting("coins"); this.purse = 0.0; this.earned = 0; this.last_day = 0; this.avg = 0.0; this.income = 0.0; this.upkeep = 0; this.tax = 0.0;
    this.t = 9.0; this.day = 1; this.star = 0; this.goal = 0; this.people = 0; this.jobs = 0; this.sales = 0; this.cheer = 60;
    this.wants = [1.0, 0.0, 0.0]; this.power = [0, 0]; this.water = [0, 0]; this.advice = (); this.bubbles = []; this.tally = #{}; this.worst = #{};
    this.slimes = []; this.ooze = 0; this.party = (); this.king = (); this.cars = []; this.ids = 0; this.away = (); this.last_seen = ();
    this.grown = []; this.wait = 0.0; this.grow_left = 6; this.vers = []; this.vers.pad(((this.rows + 5) / 6) * ((this.cols + 5) / 6), 0); this.popped = 0; this.calm = 0.0; this.king_done = 0; this.flood_seen = false;
    this.cx = (this.cur % this.cols) * 1.0; this.cz = (this.cur / this.cols) * 1.0 + 0.5;
    if this.cx < 3.0 { this.cx = 3.0; }
    this.hold_view();
    this.gather();
}

// Opens another town, and puts this one away as it is
fn go_to_town(n) {
    this.sheet = ""; this.tool = ""; this.view = ""; this.strokes = []; this.stroke = []; this.from = ();
    if n == this.city { return; }
    if n > 3 && this.cities.len() >= 40 && !(("" + n) in this.cities) { this.say_so("That's 40 towns! Go on with one of those"); return; }
    let kept = #{};
    for name in own_names() { kept[name] = this[name]; }
    kept.map = this.packed();
    // (One with nothing built yet isn't worth keeping)
    if this.goal > 0 || this.strange() { this.cities["" + this.city] = kept; }
    this.city = n;
    if n > 3 { this.far_city = n; }
    let saved = this.cities["" + n];
    this.new_town(n);
    if saved != () {
        this.cities.remove("" + n);
        for name in own_names() { this[name] = saved[name]; }
        this.unpack(saved.map);
        this.dirty = true;
        this.gather();
        this.cx = this.cols / 2.0; this.cz = this.rows / 2.0;
        for i in 0..this.k.len() { if this.k[i] == "road" { this.look_at(i); break; } }
    }
}
// Whether anything was built, or cleared
fn strange() { for i in 0..this.k.len() { if this.k[i] != "" && this.land[i] != "r" { return true; } } this.coins != setting("coins") }
// A town's rank and goos, for the page of lands: the open one's, or one that's put away
fn town_says(n) {
    if n == this.city { return [this.star, this.people]; }
    let town = this.cities["" + n];
    if town == () { () } else { [town.star, town.people] }
}

fn theme() { #{ button: "button", panel: "panel", ink: "ink", star: "gold", shade: "shade" } }

/* ---- Lands without end ---- */

fn make(plan) {
    let rows = 26;
    let cols = 22;
    let g = table(rows, cols, ".");
    let bend = random() * 6.0;
    let sway = 0.7 + random() * 1.3;
    let long = 3.0 + random() * 1.8;
    let wide = 1.9 + random() * 0.6;
    if plan.river != "across" {
        let from = switch plan.river { "left" => 3.5 + random() * 2.0, "right" => 15.5 + random() * 2.0, _ => 9.0 + random() * 3.0 };
        for r in 0..rows { let m = from + sway * sin((r + bend) / long); for c in 0..cols { if c + 0.5 >= m && c + 0.5 < m + wide { g[r][c] = "~"; } } }
    } else {
        let from = 9.0 + random() * 7.0;
        for c in 0..cols { let m = from + sway * sin((c + bend) / long); for r in 0..rows { if r + 0.5 >= m && r + 0.5 < m + wide { g[r][c] = "~"; } } }
    }
    for n in 0..plan.hills.round().to_int() {
        let h = 4 + random(4);
        let w = 4 + random(4);
        let r = 1 + random(rows - h - 1);
        let c = 1 + random(cols - w - 1);
        // (Only where there's nothing else, so each hill keeps its shape)
        let free = true;
        for a in r - 1..r + h + 1 { for b in c - 1..c + w + 1 { if a >= 0 && b >= 0 && a < rows && b < cols && g[a][b] != "." { free = false; } } }
        if free { for a in r..r + h { for b in c..c + w { g[a][b] = "^"; } } }
    }
    // The road comes in from a side, across open land
    let best = ();
    for t in 0..30 {
        let r = 7 + random(12);
        let left = random(2) == 0;
        let good = true;
        for c in 0..7 { for a in r - 2..r + 3 { if g[a][if left { c } else { cols - 1 - c }] != "." { good = false; } } }
        if good { best = [r, left]; break; }
    }
    if best == () { return (); }
    for c in 0..6 { g[best[0]][if best[1] { c } else { cols - 1 - c }] = "r"; }
    let woods = [];
    for n in 0..plan.woods.round().to_int() { woods.push([random(rows), random(cols), 1.6 + random() * 1.8]); }
    let open = 0;
    for r in 0..rows {
        for c in 0..cols {
            if g[r][c] != "." { if g[r][c] == "^" { open += 1; } continue; }
            open += 1;
            if abs(r - best[0]) < 2 && (if best[1] { c < 8 } else { c > 13 }) { continue; }
            let near = random() < 0.03;
            for w in woods { if distance(r, c, w[0], w[1]) < w[2] && random() < 0.6 { near = true; } }
            if near { g[r][c] = "t"; }
        }
    }
    if open < 430 { return (); }
    #{ name: ["Dew", "Fern", "Bubble", "Moon", "Pebble", "Clover", "Honey", "Willow"][random(8)] + " " + ["Hollow", "Bend", "Meadow", "Landing", "Heights", "Fields"][random(6)], rows: as_text(g) }
}

/* ---- What can stand where ---- */

fn about(k) { content("things")[k] }
fn is_lot(k) { k == "home" || k == "shop" || k == "work" }
fn is_road(k) { k == "road" || k == "wide" }
fn is_big(k) { k == "fizz" || k == "sun" || k == "stage" || k == "spire" }
// The first square of what covers this one
fn first_of(i) {
    if this.k[i] != "+" { return i; }
    for j in [i - 1, i - this.cols, i - this.cols - 1] { if j >= 0 && is_big(this.k[j]) && this.cells_of(this.k[j], j).contains(i) { return j; } }
    i
}
fn cells_of(k, i) { if is_big(k) { [i, i + 1, i + this.cols, i + this.cols + 1] } else { [i] } }
fn beside_river(i) {
    let c = i % this.cols;
    (c > 0 && this.land[i - 1] == "~") || (c + 1 < this.cols && this.land[i + 1] == "~") || (i >= this.cols && this.land[i - this.cols] == "~") || (i + this.cols < this.land.len() && this.land[i + this.cols] == "~")
}
// "" when the tool can be used on a square, or why not
fn cannot(tool, i) {
    let k = this.k[i];
    let land = this.land[i];
    switch tool {
        "road" => if is_road(k) { "same" } else if k != "" && !(is_lot(k) && this.lv[i] == 0) { "Something stands there" } else { "" },
        "wide" => if k == "road" { "" } else { "Wide roads go over roads" },
        "clear" => if k == "" && land != "t" { "same" } else { "" },
        "home" | "shop" | "work" => if land == "~" { "That's the river" } else if k == tool { "same" } else if k == "" || (is_lot(k) && this.lv[i] == 0) { "" } else { "Something stands there" },
        _ => {
            if is_big(tool) && (i % this.cols + 1 >= this.cols || i + this.cols >= this.land.len()) { return "It needs more room"; }
            let high = this.land[i] == "^";
            for j in this.cells_of(tool, i) {
                if this.land[j] == "~" { return "That's the river"; }
                if this.k[j] != "" && !(is_lot(this.k[j]) && this.lv[j] == 0) { return "It needs " + if is_big(tool) { "2 by 2 empty squares" } else { "an empty square" }; }
                if (this.land[j] == "^") != high { return "The ground isn't level there"; }
            }
            if (tool == "wheel" || tool == "pump") && !this.beside_river(i) { return "It has to be beside the river"; }
            ""
        }
    }
}
fn cost_at(tool, i) {
    switch tool {
        "road" => if this.land[i] == "~" { 24 } else { 5 },
        "wide" => 15,
        "home" | "shop" | "work" => 6,
        "clear" => 0,
        _ => about(tool).cost
    }
}
fn count_of(k) { let n = 0; for other in this.k { if other == k { n += 1; } } n }

/* ---- Marking things out ---- */

// The squares from one to another: a way with one corner for roads, all between them for lots, and one place for the rest
fn between(tool, a, b) {
    let cols = this.cols;
    let r1 = a / cols; let c1 = a % cols; let r2 = b / cols; let c2 = b % cols;
    let all = [];
    switch tool {
        "road" | "wide" => {
            let c = c1; let r = r1;
            all.push(a);
            let across = abs(c2 - c1) >= abs(r2 - r1);
            for turn in 0..2 {
                if across { while c != c2 { c += if c2 > c { 1 } else { -1 }; all.push(r * cols + c); } }
                else { while r != r2 { r += if r2 > r { 1 } else { -1 }; all.push(r * cols + c); } }
                across = !across;
            }
        }
        "home" | "shop" | "work" | "clear" => { for r in min(r1, r2)..max(r1, r2) + 1 { for c in min(c1, c2)..max(c1, c2) + 1 { if all.len() < 80 { all.push(r * cols + c); } } } }
        _ => all.push(b)
    }
    all
}
fn draw_stroke(a, b) {
    this.stroke = [];
    for i in this.between(this.tool, a, b) { if this.cannot(this.tool, i) == "" { this.stroke.push(i); } }
}
// Everything marked and not paid for yet, each square once
fn planned() { let all = []; for s in this.strokes { for i in s { if !all.contains(i) { all.push(i); } } } all }
fn plan_cost() { let n = 0; for i in this.planned() { n += this.cost_at(this.tool, i); } n }
fn end_stroke(i) {
    if this.stroke.len() == 0 {
        if i >= 0 { let why = this.cannot(this.tool, i); if why != "" && why != "same" { this.say_so(why); sound("no"); } }
        return;
    }
    // (There's only ever one of a building in a plan, so another tap moves it)
    if !["road", "wide", "home", "shop", "work", "clear"].contains(this.tool) { this.strokes = []; }
    this.strokes.push(this.stroke);
    this.stroke = [];
    sound("tap");
}
fn undo_stroke() { if this.strokes.len() > 0 { this.strokes.pop(); sound("tap"); } }

fn pay_plan() {
    let all = this.planned();
    if all.len() == 0 { return; }
    let tool = this.tool;
    if tool == "clear" { this.clear_away(all); this.strokes = []; return; }
    if !this.spend(this.plan_cost()) { return; }
    for i in all {
        switch tool {
            "road" => this.k[i] = "road",
            "wide" => this.k[i] = "wide",
            _ => {
                for j in this.cells_of(tool, i) { this.k[j] = "+"; this.lv[j] = 0; this.why[j] = ""; if this.land[j] == "t" { this.land[j] = "."; } }
                this.k[i] = tool;
                this.joy[i] = 60.0; this.out[i] = 0;
            }
        }
        if this.land[i] == "t" { this.land[i] = "."; }
    }
    for i in all { this.touch(i); }
    this.strokes = [];
    this.dirty = true;
    sound("build");
    let i = all[all.len() / 2];
    let x = this.sx(i % this.cols + 0.5, i / this.cols + 0.5);
    let y = this.sy(i % this.cols + 0.5, 0.3, i / this.cols + 0.5);
    for n in 0..3 { burst(x + (n - 1) * 0.05, y, ["gold", "homes", "shops"][n], 9); }
    // Buildings are placed one at a time. Roads and lots are often drawn several times running
    if about(tool) != () { this.tool = ""; this.grown.push([i, this.time]); this.touch(i); }
    this.gather();
}
// Clearing is free, and gives half of what a building cost
fn clear_away(all) {
    let back = 0;
    for i in all {
        if this.k[i] == "" { if this.land[i] == "t" { this.land[i] = "."; } continue; }
        let first = this.first_of(i);
        let k = this.k[first];
        if about(k) != () { back += about(k).cost / 2; } else if is_road(k) { back += 2; }
        for j in this.cells_of(k, first) { this.k[j] = ""; this.lv[j] = 0; this.out[j] = 0; this.why[j] = ""; this.touch(j); }
    }
    if back > 0 { this.coins += back; this.say_so("Cleared, with " + counted(back, "coin") + " back"); }
    this.dirty = true;
    sound("clear");
    this.gather();
}

/* ---- The town, a little at a time ---- */

fn people_at(lv) { [0, 4, 10, 20, 38, 70][lv] }
fn jobs_at(k, lv) { if k == "shop" { [0, 3, 7, 14, 26, 46][lv] } else { [0, 5, 11, 22, 40, 72][lv] } }
fn power_at(lv) { [0, 0, 1, 2, 4, 7][lv] }
fn water_at(lv) { [0, 0, 0, 2, 4, 7][lv] }
fn most_level() { [1, 2, 3, 4, 5, 5][this.star] }
fn round_seconds() { 0.17 }

// What the rounds need to know of the map, whenever it changes
fn gather() {
    if !this.dirty { return; }
    this.dirty = false;
    this.step = 0;
    let cols = this.cols;
    let lots = [];
    let spares = [];
    let roads = [];
    let line = "";
    let upkeep = 0;
    for i in 0..this.k.len() {
        let k = this.k[i];
        switch k {
            "road" | "wide" => line += ".",
            "home" | "shop" | "work" => { line += "#"; lots.push(i); }
            "" | "+" => line += "#",
            _ => { line += "#"; spares.push(i); upkeep += about(k).upkeep; }
        }
        if i % cols == cols - 1 { roads.push(line); line = ""; }
    }
    // The road each lot is closest to
    let doors = [];
    for i in lots {
        let r = i / cols;
        let c = i % cols;
        let door = -1;
        for d in [[0, 1], [0, -1], [1, 0], [-1, 0], [0, 2], [0, -2], [2, 0], [-2, 0], [1, 1], [1, -1], [-1, 1], [-1, -1]] {
            let a = r + d[0];
            let b = c + d[1];
            if a >= 0 && b >= 0 && a < this.rows && b < cols && is_road(this.k[a * cols + b]) { door = a * cols + b; break; }
        }
        doors.push(door);
    }
    let old = this.lots;
    this.lots = lots; this.spares = spares; this.roads = roads; this.doors = doors; this.upkeep = upkeep;
    if old != lots { for name in ["power", "water", "work", "far", "shops", "staff", "sales"] { let list = []; list.pad(lots.len(), 1.0); this.has[name] = list; } this.has.known = false; }
    // Parks and schools cheer up what's around them, and smoke does the opposite
    let from = [];
    for i in spares { let a = about(this.k[i]); if a.cheers != () { from.push([i / cols, i % cols, a.far, a.cheers]); } }
    for i in lots { if this.k[i] == "work" { from.push([i / cols, i % cols, 3, -7 - this.lv[i] * 2]); } }
    if this.party != () { from.push([this.party.i / cols, this.party.i % cols, 6, 16]); }
    this.field = around(this.rows, cols, from);
}

// A part of the map 6 squares wide is drawn as one piece, which is made again when something on it changes
fn touch(i) {
    let across = (this.cols + 5) / 6;
    for j in [i, i - 1, i + 1, i - this.cols, i + this.cols] { if j >= 0 && j < this.k.len() { this.vers[j / this.cols / 6 * across + j % this.cols / 6] += 1; } }
}

// Everyone's needs of a sort, as places on the map
fn needing(what) {
    let all = [];
    let cols = this.cols;
    for i in this.lots {
        let lv = this.lv[i];
        all.push([i / cols, i % cols, switch what { "power" => max(power_at(lv), 1), _ => max(water_at(lv), 1) }]);
    }
    all
}
fn giving(what) { let all = []; for i in this.spares { let a = about(this.k[i]); if a[what] != () { all.push([i / this.cols, i % this.cols, a[what], if is_big(this.k[i]) { 3 } else { 2 }]); } } all }

fn go_round() {
    let step = this.step;
    this.step += 1;
    let cols = this.cols;
    switch step {
        0 => { this.gather(); this.step = 1; this.tax = 0.0; this.tally = #{ people: 0, workers: 0, jobs: 0, shop: 0, work: 0, joy: 0.0, homes: 0 }; this.worst = #{}; this.calm += 1.0; }
        1 | 2 => {
            let what = if step == 1 { "power" } else { "water" };
            let ends = this.giving(what);
            let t = trips(this.roads, this.needing(what), ends, #{ reach: 2, whole: true });
            this.has[what] = t.got;
            let used = 0.0;
            let most = 0;
            for e in ends { most += e[2]; }
            for n in t.used { used += n; }
            this[what] = [used.to_int(), most];
        }
        3 | 4 => {
            // To work and back, and then to the shops. Whoever finds no shop stays home
            let homes = [];
            let places = [];
            let at = [];
            for n in 0..this.lots.len() {
                let i = this.lots[n];
                let lv = this.lv[i];
                if lv == 0 || this.out[i] == 1 { continue; }
                if this.k[i] == "home" { homes.push([i / cols, i % cols, people_at(lv) * if step == 3 { 0.5 } else { 0.4 }]); }
                else if step == 3 { places.push([i / cols, i % cols, jobs_at(this.k[i], lv)]); }
                else if this.k[i] == "shop" { places.push([i / cols, i % cols, jobs_at("shop", lv) * 2.4]); }
            }
            let slow = [];
            for r in this.busy { slow.push(r.map(|v| v * 0.012)); }
            let t = trips(this.roads, homes, places, #{ reach: 2, slow: slow });
            let h = 0;
            let p = 0;
            for n in 0..this.lots.len() {
                let i = this.lots[n];
                if this.lv[i] == 0 || this.out[i] == 1 { continue; }
                if this.k[i] == "home" {
                    let share = t.got[h] / max(homes[h][2], 0.1);
                    if step == 3 { this.has.work[n] = share; this.has.far[n] = t.far[h]; } else { this.has.shops[n] = share; }
                    h += 1;
                } else if step == 3 || this.k[i] == "shop" {
                    let share = t.used[p] / max(places[p][2], 0.1);
                    if step == 3 { this.has.staff[n] = share; } else { this.has.sales[n] = share; }
                    p += 1;
                }
            }
            // (How busy it was lately counts too, so cars don't all change their way at once)
            if step == 3 { this.has.busy = t.busy; }
            else {
                let by = this.has.busy;
                for r in 0..this.rows { for c in 0..cols { if by[r][c] + t.busy[r][c] + this.busy[r][c] > 0.0 { this.busy[r][c] = this.busy[r][c] * 0.5 + (by[r][c] + t.busy[r][c]) * 0.5; } } }
                this.has.known = true;
            }
        }
        _ => {
            let from = (step - 5) * 36;
            if from < this.lots.len() { for n in from..min(from + 36, this.lots.len()) { this.mind_lot(n); } }
            else { this.settle(); this.step = 0; }
        }
    }
}

// How a lot is doing, which way it changes, and what it pays
fn mind_lot(n) {
    let i = this.lots[n];
    let k = this.k[i];
    let lv = this.lv[i];
    if !is_lot(k) { return; }
    let r = i / this.cols;
    let c = i % this.cols;
    let door = this.doors[n];
    let power = this.has.power[n] > 0.0;
    let water = this.has.water[n] > 0.0;
    let t = 64.0;
    let why = "";
    let worst = 7.0;
    if door < 0 { t = 5.0; why = "road"; }
    else {
        if lv > 1 && !power { t -= 48.0; why = "power"; worst = 48.0; }
        if lv > 2 && !water { t -= 40.0; if worst < 40.0 { why = "water"; worst = 40.0; } }
        let near = this.field[r][c];
        if k == "home" {
            t += min(near, 26.0);
            if -near > worst { why = "smoke"; worst = -near; }
            if this.beside_river(i) { t += 5.0; }
            if this.land[i] == "^" { t += 6.0; }
        } else if near > 0.0 { t += min(near, 26.0) * 0.5; }
        let jam = (this.busy[door / this.cols][door % this.cols] / (if this.k[door] == "wide" { 340.0 } else { 90.0 }) - 1.0) * 22.0;
        if jam > 0.0 { jam = min(jam, 26.0); t -= jam; if jam > worst { why = "traffic"; worst = jam; } }
        // (The first few goos find their own way, before there's much of a town)
        if lv > 0 && this.has.known == true && this.people > 30 {
            if k == "home" {
                let less = (1.0 - this.has.work[n]) * 26.0;
                t -= less; if less > worst { why = "work"; worst = less; }
                less = (1.0 - this.has.shops[n]) * 14.0;
                t -= less; if less > worst { why = "shops"; worst = less; }
                less = limit((this.has.far[n] - 17.0) * 1.1, 0.0, 16.0);
                t -= less; if less > worst { why = "far"; worst = less; }
            } else {
                let less = (1.0 - this.has.staff[n]) * 24.0;
                t -= less; if less > worst { why = "staff"; worst = less; }
                if k == "shop" { less = (1.0 - this.has.sales[n]) * 20.0; t -= less; if less > worst { why = "sales"; worst = less; } }
            }
        }
    }
    if this.slimes.len() > 0 && this.slimes.place_of("i", i) >= 0 { t -= 36.0; why = "slime"; }
    t = limit(t, 0.0, 100.0);
    let joy = this.joy[i];
    joy += limit((t - joy) * 0.28, -5.5, 5.5);
    this.joy[i] = joy;
    this.why[i] = why;
    if this.out[i] == 1 {
        // They come back as soon as it's better, to the same building
        if joy > 36.0 { this.out[i] = 0; this.touch(i); this.pop_up(i, "Back home!", "good"); }
    } else if lv > 0 {
        if joy < 17.0 { this.out[i] = 1; this.touch(i); this.pop_up(i, "Moved out", "bad"); }
    }
    if this.out[i] == 0 && lv > 0 {
        if k == "home" { let p = people_at(lv); this.tally.people += p; this.tax += p * (0.08 + joy * 0.0024); this.tally.joy += joy * p; this.tally.homes += p; }
        else { let j = jobs_at(k, lv); this.tally.jobs += j; this.tally[k] += j; this.tax += j * this.has.staff[n] * 0.34; }
    }
    if why != "" && (joy < 45.0 || (lv == 0 && why == "road")) { let w = this.worst[why]; if w == () { this.worst[why] = [1, i, joy]; } else { this.worst[why] = if joy < w[2] { [w[0] + 1, i, joy] } else { [w[0] + 1, w[1], w[2]] }; } }
    // It grows when more of its kind is wanted, and it has what the next size needs
    let want = this.wants[switch k { "home" => 0, "shop" => 1, _ => 2 }];
    if want > 0.02 && this.out[i] == 0 && door >= 0 && lv < this.most_level() && joy >= [0.0, 44.0, 52.0, 58.0, 65.0][lv] && (lv < 1 || power) && (lv < 2 || water) && this.grow_left > 0 && random() < (0.4 + want * 0.6) * [0.5, 0.09, 0.036, 0.02, 0.013][lv] {
        this.grow_left -= 1;
        this.lv[i] = lv + 1;
        this.grown.push([i, this.time]);
        this.touch(i);
        this.wants[switch k { "home" => 0, "shop" => 1, _ => 2 }] -= 0.05;
        if k == "work" { this.dirty = true; }
        if lv == 0 && this.people < 60 { this.pop_up(i, if k == "home" { "Moved in!" } else { "Open!" }, "good"); }
    }
}
// Words over a square, when it can be seen
fn pop_up(i, words, color) {
    let x = this.sx(i % this.cols + 0.5, i / this.cols + 0.5);
    let y = this.sy(i % this.cols + 0.5, 1.2, i / this.cols + 0.5);
    if x > 0.1 && x < 0.9 && y > 0.3 && y < 1.2 && this.sheet == "" { rise(words, limit(x, 0.18, 0.82), y, 0.042, color); }
}

// The end of a round: what's wanted, what came in, goals, and advice
fn settle() {
    let t = this.tally;
    this.people = t.people; this.jobs = t.jobs; this.sales = t.shop;
    this.cheer = if t.homes > 0 { (t.joy / t.homes).round().to_int() } else { 60 };
    let room = 10.0 + t.people * 0.08;
    this.wants = [limit((24.0 + t.jobs * 2.15 - t.people) / room, 0.0, 1.0), limit((t.people * 0.21 + 2.0 - t.shop) / (room * 0.4), 0.0, 1.0), if this.star < 1 { 0.0 } else { limit((t.people * 0.3 + 5.0 - t.work) / (room * 0.4), 0.0, 1.0) }];
    this.grow_left = 1 + this.lots.len() / 30;
    this.income = this.tax;
    // A round's share of the day's coins. A town that's nearly out of coins pays no bills, so it can always save up for what mends it
    let share = (6 + (this.lots.len() + 35) / 36) * round_seconds() / setting("day_seconds");
    let net = this.tax - this.upkeep;
    this.purse += if this.coins < 330 { max(net, 0.0) } else { net } * share;
    let whole = if this.purse > 0.0 { this.purse.floor().to_int() } else { this.purse.ceiling().to_int() };
    if whole != 0 { this.purse -= whole; this.coins = max(this.coins + whole, 0); this.earned += whole; }
    this.mind_guests();
    this.advise();
    this.check_goal();
}

/* ---- Goals and ranks ---- */

fn goal_now() { let all = content("goals"); if this.goal < all.len() { all[this.goal] } else { let n = this.goal - all.len(); if n % 2 == 0 { let want = min(2500 + n * 125, 5000); #{ star: 5, what: "people", n: want, says: "Grow to " + counted(want, "goo"), pay: 1500 + n * 200 } } else { #{ star: 5, what: "joy", n: min(66 + n, 85), says: "Bring the city's joy up to " + min(66 + n, 85), pay: 2000 + n * 200 } } } }
fn goal_at(goal) {
    switch goal.what {
        "road" => { let n = 0; for i in 0..this.k.len() { if is_road(this.k[i]) && this.land[i] != "r" { n += 1; } } n }
        "lots" => this.count_of(goal.k),
        "have" => { let n = 0; for k in goal.k.split(" ") { n += this.count_of(k); } n }
        "people" => this.people,
        "joy" => if this.people > 0 { this.cheer } else { 0 },
        "earn" => max((this.income - this.upkeep).to_int(), 0),
        "slime" => this.popped,
        "king" => this.king_done,
        "size" => { let n = 0; for i in this.lots { if this.lv[i] >= goal.lv && this.out[i] == 0 { n += 1; } } n }
        _ => 0
    }
}
fn check_goal() {
    let goal = this.goal_now();
    if this.goal_at(goal) < goal.n { return; }
    this.goal += 1;
    this.coins += goal.pay;
    rise("+" + goal.pay, 0.5, 0.3, 0.07, "gold");
    burst(0.5, 0.19, "gold", 20);
    if this.goal_now().star > this.star {
        this.star += 1;
        sound("star");
        fireworks(["homes", "gold", "shops", "works"], 0.45);
        this.say_so("Your town is now a " + content("ranks")[this.star] + "!");
        this.sheet = "";
        this.tell("star" + this.star);
        if this.star == 2 { this.has.flood = this.day + 1; }
    } else { sound("goal"); }
}

/* ---- Advice, in one line ---- */

// The worst thing first: somebody says what's wrong, where, and what mends it
fn advise() {
    let says = content("advice");
    let best = ();
    let most = 0.0;
    for why in this.worst.keys() { let w = this.worst[why]; let much = w[0] * (110.0 - w[2]); if much > most { most = much; best = why; } }
    let list = [];
    if this.slimes.len() > 2 { list.push(["slime", this.slimes[0].i]); }
    if best != () && best != "slime" { list.push([best, this.worst[best][1]]); }
    if this.king != () && this.joy[this.king.i] < 56.0 { list.push(["king", this.king.i]); }
    if list.len() == 0 {
        // Nothing's wrong, so what's worth doing next
        let empty = [0, 0, 0];
        for i in this.lots { if this.lv[i] == 0 { empty[switch this.k[i] { "home" => 0, "shop" => 1, _ => 2 }] += 1; } }
        if this.star > 0 && this.power[1] - this.power[0] < 3 && this.lots.len() > 8 { list.push(["morepower", -1]); }
        else if this.star > 1 && this.water[1] - this.water[0] < 3 { list.push(["morewater", -1]); }
        else {
            let top = 0;
            for n in 1..3 { if this.wants[n] > this.wants[top] { top = n; } }
            if this.wants[top] > 0.25 && empty[top] < 2 { list.push([["morehomes", "moreshops", "morework"][top], -1]); }
        }
    }
    if this.goal == 0 { list = [["first", -1]]; }
    if list.len() == 0 { list.push(["fine", -1]); }
    let a = says[list[0][0]];
    this.advice = #{ id: list[0][0], who: a[0], says: a[1], tool: a[2], i: list[0][1] };
    // Bubbles over the worst places, never two side by side
    let all = [];
    if this.lots.len() > 0 {
        for n in 0..this.lots.len() {
            let i = this.lots[n];
            if this.why[i] == "" || (this.joy[i] > 38.0 && this.out[i] == 0 && !(this.lv[i] == 0 && this.why[i] == "road")) { continue; }
            let free = true;
            for b in all { if abs(b[0] / this.cols - i / this.cols) < 3 && abs(b[0] % this.cols - i % this.cols) < 3 { free = false; break; } }
            if free { all.push([i, this.why[i]]); if all.len() >= 14 { break; } }
        }
    }
    this.bubbles = all;
}
// Takes the player to what was said, with the right tool in hand
fn take_advice() {
    let a = this.advice;
    if a == () { return; }
    if a.i >= 0 { this.look_at(a.i); if this.zoom == 2 { this.zoom = 1; } }
    if a.id == "traffic" { this.view = "traffic"; }
    if a.tool == "" { return; }
    if a.tool == "sheet" { this.sheet = "build"; } else { this.pick_tool(a.tool); }
}
// For a town's first goals, squares that are good for what's in hand: on from the end of the road, or beside it
fn good_places(tool) {
    if this.star > 0 || this.city != 1 || (tool != "road" && tool != "home" && tool != "shop") || (tool == "road" && this.goal > 0) { return []; }
    let all = [];
    for i in 0..this.k.len() {
        let c = i % this.cols;
        let by = [];
        if c > 0 { by.push(i - 1); } if c + 1 < this.cols { by.push(i + 1); } if i >= this.cols { by.push(i - this.cols); } if i + this.cols < this.k.len() { by.push(i + this.cols); }
        let roads = []; for j in by { if is_road(this.k[j]) { roads.push(j); } }
        if tool == "road" {
            if !is_road(this.k[i]) || roads.len() != 1 || by.len() < 4 { continue; }
            let on = i;
            for n in 0..6 { on += i - roads[0]; if on >= 0 && on < this.k.len() && this.land[on] != "~" && this.cannot(tool, on) == "" { all.push(on); } else { break; } }
            return all;
        }
        if roads.len() > 0 && this.land[i] == "." && this.cannot(tool, i) == "" { all.push(i); if all.len() >= 12 { return all; } }
    }
    all
}
fn draw_places() {
    if this.tool == "" || this.strokes.len() > 0 || this.stroke.len() > 0 { return; }
    let all = this.places ?? [];
    for n in 0..all.len() {
        let i = all[n]; let size = (0.022 + 0.008 * wave(1.2, n * -0.7)) * 8.6 / this.wide;
        let x = this.sx(i % this.cols + 0.5, i / this.cols + 0.5); let y = this.sy(i % this.cols + 0.5, this.high_of(i), i / this.cols + 0.5);
        if y > 0.3 && y < 1.26 { oval(x - size, y - size, size * 2.0, size * 2.0, "white2"); }
    }
}
fn pick_tool(tool) {
    if this.tool == tool { tool = ""; }
    this.places = this.good_places(tool);
    this.tool = tool; this.strokes = []; this.stroke = []; this.sheet = ""; this.pen = false;
}

/* ---- Guests, good and bad ---- */

fn dawn() {
    this.day += 1;
    this.last_day = max(this.earned, 0);
    this.earned = 0;
    this.avg = if this.avg == 0.0 { this.last_day * 1.0 } else { this.avg * 0.6 + this.last_day * 0.4 };
    // Always a way to go on, even with nothing at all
    if this.coins < 330 && this.income - this.upkeep < 15.0 { this.coins += 80; this.say_so("The neighbors chipped in 80 coins"); sound("coins"); }
    if this.party != () { this.party = (); this.dirty = true; }
    if this.king != () { this.king.days -= 1; if this.king.days <= 0 { this.king = (); this.say_so("The King went home. He'll be back"); } }
    let first = this.has.flood ?? 0;
    if this.star > 1 && this.day >= first && this.slimes.len() == 0 && (this.day - first) % 4 == 0 { this.flood(); }
    else if this.star > 0 && this.day % 4 == 1 { this.festival(); }
    else if this.star > 2 && this.king == () && (this.day % 5 == 0 || this.king_done == 0) { this.king_comes(); }
}
fn flood() {
    this.ooze = 6 + this.star * 4;
    if !this.flood_seen { this.flood_seen = true; this.tell("flood"); }
    this.say_so("Slime is coming up from the river!");
    sound("slime");
}
fn festival() {
    let all = [];
    for i in this.spares { let k = this.k[i]; if k == "park" || k == "stage" { all.push(i); } }
    if all.len() == 0 { this.say_so("A festival is looking for a town with a park"); return; }
    // (Where it's easiest to see: tall buildings to the south and east stand in front)
    let best = -1; let least = 999;
    let first = random(all.len());
    for n in 0..all.len() {
        let i = all[(first + n) % all.len()];
        let hidden = 0;
        for d in [[1, 0], [0, 1], [1, 1], [2, 0], [2, 1]] {
            let c = i % this.cols + d[1]; let j = i + d[0] * this.cols + d[1];
            if c < this.cols && j < this.k.len() && is_lot(this.k[j]) { hidden += max(this.lv[j] - d[0], 0); }
        }
        if hidden < least { least = hidden; best = i; }
    }
    this.party = #{ i: best };
    this.dirty = true;
    let gift = 20 + this.people / 5;
    this.coins += gift;
    this.say_so("A festival came to town! +" + gift);
    sound("goal");
}
// He asks about the gloomiest home there is
fn king_comes() {
    let worst = 101.0;
    let i = -1;
    for j in this.lots { if this.k[j] == "home" && this.lv[j] > 0 && this.joy[j] < worst { worst = this.joy[j]; i = j; } }
    if i < 0 { return; }
    this.king = #{ i: i, days: 4 };
    this.tell("king");
    this.say_so("The King of Gloom is looking at a home");
}
fn mind_guests() {
    if this.king != () && this.joy[this.king.i] >= 56.0 && this.lv[this.king.i] > 0 && this.out[this.king.i] == 0 {
        let gift = 120 * this.star;
        this.coins += gift;
        this.king_done += 1;
        this.pop_up(this.king.i, "+" + gift, "gold");
        this.say_so("The King smiled! Then he hid it. +" + gift);
        this.king = ();
        sound("star");
        if this.king_done == 1 { this.tell("glad"); }
    } else if this.king != () && !is_lot(this.k[this.king.i]) { this.king = (); }
}
// Slime creeps from the river over low ground, and dries out by itself. Sponges drink it, and a tap shoos it off
fn mind_slime(seconds) {
    let i = this.slimes.len() - 1;
    while i >= 0 { this.slimes[i].left -= seconds; if this.slimes[i].left <= 0.0 { this.slimes.remove(i); } i -= 1; }
    if this.ooze <= 0 { return; }
    this.ooze -= 1;
    let cols = this.cols;
    for t in 0..24 {
        let from = -1;
        if this.slimes.len() > 0 && t < 14 { from = this.slimes[random(this.slimes.len())].i; }
        else { let j = random(this.land.len()); if this.land[j] == "~" { from = j; } }
        if from < 0 { continue; }
        let r = from / cols + [0, 0, 1, -1][t % 4];
        let c = from % cols + [1, -1, 0, 0][t % 4];
        if r < 0 || c < 0 || r >= this.rows || c >= cols { continue; }
        let j = r * cols + c;
        if this.land[j] == "~" || this.land[j] == "^" || this.slimes.place_of("i", j) >= 0 { continue; }
        // (It goes where goos are, not off into the wild)
        if this.k[j] == "" && random(3) > 0 && t < 20 { continue; }
        for s in this.spares { if this.k[s] == "sponge" && distance(s / cols, s % cols, r, c) < 5.2 { this.pop_up(s, "Slurp!", "good"); return; } }
        this.ids += 1;
        this.slimes.push(#{ i: j, id: this.ids, left: 50.0 + random() * 25.0 });
        return;
    }
}
fn shoo(at) {
    let i = this.slimes[at].i;
    this.slimes.remove(at);
    this.popped += 1;
    this.coins += 3;
    let x = this.sx(i % this.cols + 0.5, i / this.cols + 0.5);
    let y = this.sy(i % this.cols + 0.5, 0.4, i / this.cols + 0.5);
    burst(x, y, "slime", 16);
    rise("+3", x, y - 0.03, 0.045, "gold");
    sound("pop");
}

/* ---- Callers (see callers.rhai) ---- */

// Lots beside a road that nobody has built on yet
fn waiting_lots() {
    let all = [];
    for n in 0..this.lots.len() { let i = this.lots[n]; if (this.k[i] == "home" || this.k[i] == "shop") && this.lv[i] == 0 && this.out[i] == 0 && this.doors[n] >= 0 { all.push(i); } }
    all
}
fn caller_fits(caller) {
    if caller.has != () && this.count_of(caller.has) == 0 && this.count_of("stage") == 0 { return false; }
    // (Whoever brings goos to live here comes when there's a lot for them)
    caller.picks[0].gives != "movers" || this.waiting_lots().len() > 0
}
fn caller_words(what, n) { if what == "movers" { let lots = this.waiting_lots().len(); if lots == 0 { return ["", "+" + short(this.caller_coins(n * 12))]; } let n = min(n, lots); ["heart", if n == 1 { "1 lot built" } else { n + " lots built" }] } else { ["flower", "A festival"] } }
fn caller_gives(what, n) {
    if what != "movers" { this.festival(); return; }
    let lots = this.waiting_lots();
    // (When every lot was built on before they were answered, they bring coins)
    if lots.len() == 0 { this.coins += this.caller_coins(n * 12); return; }
    for j in 0..min(n, lots.len()) { let i = lots[j]; this.lv[i] = 1; this.grown.push([i, this.time]); this.touch(i); this.pop_up(i, if this.k[i] == "home" { "Moved in!" } else { "Open!" }, "good"); }
    if lots.len() > 0 { this.look_at(lots[0]); }
}

/* ---- Cars, and goos out for a walk ---- */

fn mind_cars() {
    let i = this.cars.len() - 1;
    while i >= 0 { if this.cars[i].to == () { this.cars.remove(i); } i -= 1; }
    if this.lots.len() < 2 || this.cars.len() >= min(3 + this.people / 14, setting("crowd")) { return; }
    let a = random(this.lots.len());
    let b = random(this.lots.len());
    let from = this.doors[a];
    let to = this.doors[b];
    if from < 0 || to < 0 || from == to || this.lv[this.lots[a]] == 0 || this.lv[this.lots[b]] == 0 { return; }
    this.ids += 1;
    let foot = this.ids % 5 < 2;
    let late = this.t < 6.0 || this.t > 21.5;
    if late && random(3) > 0 { return; }
    this.cars.push(#{ id: this.ids, foot: foot, look: random(5), x: from % this.cols + 0.5, z: from / this.cols + 0.5, to: [to % this.cols + 0.5, to / this.cols + 0.5], pace: if foot { 0.75 } else { 1.7 + random() * 0.5 }, size: 0.1, thin: true, near: 0.3, turn: 0.0 });
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.from != () && fingers().len() == 0 { if this.from.on { this.stroke = []; } this.from = (); }
    this.time += seconds;
    this.note_frame(seconds);
    let w = zoom_wide(this.zoom);
    if this.wide != w { this.wide += (w - this.wide) * min(seconds * 8.0, 1.0); if abs(this.wide - w) < 0.02 { this.wide = w; } }
    if this.aim != () {
        this.cx += (this.aim[0] - this.cx) * min(seconds * 6.0, 1.0); this.cz += (this.aim[1] - this.cz) * min(seconds * 6.0, 1.0);
        if abs(this.aim[0] - this.cx) + abs(this.aim[1] - this.cz) < 0.02 { this.aim = (); }
        this.hold_view();
    }
    // Marking something out near an edge brings more of the land into view
    if this.from != () && this.tool != "" && this.from.on {
        let dx = if this.from.x < 0.07 { -1.0 } else if this.from.x > 0.93 { 1.0 } else { 0.0 };
        let dy = if this.from.y < 0.29 { -1.0 } else if this.from.y > 1.16 { 1.0 } else { 0.0 };
        if dx != 0.0 || dy != 0.0 {
            let s = seconds * this.wide * 0.4;
            this.cx += (dx * 0.866 + dy * 0.5) * s; this.cz += (dy * 0.866 - dx * 0.5) * s;
            this.hold_view();
            this.stroke_to(this.from.x, this.from.y);
        }
    }
    // (What has just been built is drawn by itself while it pops up, and then with the rest)
    while this.grown.len() > 0 && this.time - this.grown[0][1] > 0.8 { let i = this.grown.remove(0)[0]; this.touch(i); }
    this.welcome_back();
    if this.talk_frame(seconds) || this.away != () || (this.sheet == "" && this.callers_frame(seconds)) { return true; }
    for n in 0..if this.fast { 3 } else { 1 } { this.go_on_by(seconds); }
    true
}
// Whatever was open closes when somebody comes back to coins to collect
fn came_back() { this.sheet = ""; }

fn go_on_by(seconds) {
    let was_t = this.t;
    this.t += seconds * 24.0 / setting("day_seconds");
    if this.t >= 24.0 { this.t -= 24.0; }
    if was_t < 6.0 && this.t >= 6.0 { this.dawn(); }
    if this.cars.len() > 0 { this.cars.walk(this.roads, seconds); }
    let was = (this.tick / 1.1).to_int();
    this.tick += seconds;
    if (this.tick / 1.1).to_int() != was { this.mind_cars(); if this.ooze > 0 || this.slimes.len() > 0 { this.mind_slime(1.1); } }
    this.wait += seconds;
    if this.wait >= round_seconds() { this.wait -= round_seconds(); this.go_round(); }
}

fn finished() { false }
fn status() { content("ranks")[this.star] + ", day " + this.day + ", " + counted(this.people, "goo") }

/* ---- What can be pressed ---- */

fn bar_y() { 1.43 }
fn strip_y() { 1.322 }
fn tools() { ["road", "home", "shop", "work", "build", "clear"] }
fn tool_name(id) { switch id { "road" => "Road", "home" => "Homes", "shop" => "Shops", "work" => "Works", "build" => "Build", "clear" => "Clear", "wide" => "Wide road", _ => about(id).name } }
fn cards() { let all = []; for k in content("kinds") { if content("things")[k].star <= this.star + 1 { all.push(k); } } all }
fn sheet_top() { switch this.sheet { "build" => 1.575 - 0.115 - ((this.cards().len() + 3) / 4) * 0.205, "lot" => 1.17, "town" => 0.8, "lands" => 0.1, _ => 1.6 } }
fn views() { ["", "joy", "power", "water", "traffic"] }

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.away != () { return card_spots([["take", "Collect"]]); }
    if this.asking() { return this.caller_spots(); }
    let all = [];
    let top = this.sheet_top();
    switch this.sheet {
        "" => {
            for n in 0..6 { let id = tools()[n]; all.push(#{ id: "tool " + id, x: 0.026 + n * 0.1592, y: bar_y(), w: 0.152, h: 0.147, label: switch id { "road" => "Lay a road", "home" => "Mark out homes", "shop" => "Mark out shops", "work" => "Mark out workshops", "build" => "Buildings", _ => "Clear away" } }); }
            if this.strokes.len() > 0 {
                all.push(#{ id: "undo", x: 0.026, y: strip_y() - 0.012, w: 0.2, h: 0.108, label: "Take back the last part" });
                all.push(#{ id: "pay", x: 0.236, y: strip_y() - 0.012, w: 0.53, h: 0.108, label: (if this.tool == "clear" { "Clear it" } else { "Build it, " + counted(this.plan_cost(), "coin") }) });
                all.push(#{ id: "drop", x: 0.776, y: strip_y() - 0.012, w: 0.2, h: 0.108, label: "Leave it" });
            } else if this.tool != "" { all.push(#{ id: "drop", x: 0.776, y: strip_y() - 0.012, w: 0.2, h: 0.108, label: "Put it away" }); }
            else if this.advice != () { all.push(#{ id: "advice", x: 0.026, y: strip_y() - 0.012, w: 0.948, h: 0.108, label: this.advice.says }); }
            all.push(#{ id: "town", x: 0.305, y: 0.02, w: 0.335, h: 0.092, label: "About your town" });
            all.push(#{ id: "fast", x: 0.872, y: 0.222, w: 0.106, h: 0.1, label: if this.fast { "Normal speed" } else { "Go faster" } });
            all.push(#{ id: "view", x: 0.872, y: 0.33, w: 0.106, h: 0.1, label: "Another view" });
            all.push(#{ id: "zoom", x: 0.872, y: 0.438, w: 0.106, h: 0.1, label: if this.zoom < 2 { "See more" } else { "Go closer" } });
            if this.tool == "" { let caller = this.caller_button(0.872, 0.57); if caller != () { all.push(caller); } }
            return all;
        }
        "build" => {
            let list = this.cards();
            for i in 0..list.len() { let a = about(list[i]); all.push(#{ id: "make " + list[i], x: 0.035 + (i % 4) * 0.2345, y: top + 0.105 + (i / 4) * 0.205, w: 0.226, h: 0.195, label: a.name + ", " + if a.star > this.star { "with your next rank" } else { counted(a.cost, "coin") + ". " + a.about } }); }
        }
        "lot" => {
            all.push(#{ id: "remove", x: 0.05, y: 1.455, w: 0.4, h: 0.1, label: "Clear it away" });
            let fix = this.fix_for(this.tap);
            if fix != "" { all.push(#{ id: "fix", x: 0.47, y: 1.455, w: 0.48, h: 0.1, label: "Fix it" }); }
        }
        "town" => all.push(#{ id: "lands", x: 0.05, y: 1.45, w: 0.9, h: 0.11, label: "Other lands" }),
        "lands" => {
            for n in 0..4 { all.push(#{ id: "land " + n, x: 0.05 + (n % 2) * 0.46, y: top + 0.13 + (n / 2) * 0.63, w: 0.44, h: 0.6, label: "Go to " + if n < 3 { content("maps")[n].name } else { "land " + this.far_city } }); }
            if this.far_city > 4 { all.push(#{ id: "less", x: 0.52, y: top + 1.375, w: 0.2, h: 0.1, label: "The land before" }); }
            all.push(#{ id: "more", x: 0.74, y: top + 1.375, w: 0.2, h: 0.1, label: "The next land" });
        }
        _ => {}
    }
    all.push(#{ id: "close", x: 0.85, y: top + 0.012, w: 0.12, h: 0.09, label: "Close" });
    all
}

fn on_spot(id) {
    this.keys = false;
    if this.talk_spot(id) { return "keep"; }
    if this.caller_spot(id) { return "keep"; }
    let at = id.split(" ");
    switch at[0] {
        "take" => this.take_away(),
        "tool" => { sound("tap"); if at[1] == "build" { this.pick_tool(""); this.sheet = "build"; } else { this.pick_tool(at[1]); } }
        "undo" => this.undo_stroke(),
        "pay" => this.pay_plan(),
        "drop" => { this.strokes = []; this.stroke = []; this.tool = ""; this.pen = false; sound("tap"); }
        "advice" => { sound("tap"); this.take_advice(); }
        "town" => { this.sheet = "town"; sound("tap"); }
        "fast" => { this.fast = !this.fast; sound("tap"); }
        "view" => this.next_view(),
        "zoom" => { this.zoom = (this.zoom + 1) % 3; sound("tap"); }
        "close" => { this.sheet = if this.sheet == "lands" { "town" } else { "" }; sound("tap"); }
        "make" => {
            let a = about(at[1]);
            if a.star > this.star { sound("no"); this.say_so("The " + a.name + " comes with your next rank"); return "keep"; }
            if a.one == true && this.count_of(at[1]) > 0 { sound("no"); this.say_so("There's only one " + a.name); return "keep"; }
            sound("tap");
            this.pick_tool(at[1]);
        }
        "remove" => { this.sheet = ""; this.clear_away([this.tap]); }
        "fix" => { let fix = this.fix_for(this.tap); this.sheet = ""; sound("tap"); if this.why[this.tap] == "traffic" { this.view = "traffic"; } if fix == "sheet" { this.sheet = "build"; } else { this.pick_tool(fix); } }
        "lands" => { this.sheet = "lands"; this.draw_lands(); sound("tap"); }
        "less" => { this.far_city = max(this.far_city - 1, 4); this.draw_lands(); sound("tap"); }
        "more" => { this.far_city += 1; this.draw_lands(); sound("tap"); }
        "land" => { let n = parse_int(at[1]); sound("goal"); this.go_to_town(if n < 3 { n + 1 } else { this.far_city }); }
        _ => return false
    }
    "keep"
}
fn next_view() { let all = views(); this.view = all[(all.index_of(this.view) + 1) % if this.star < 1 { 2 } else { all.len() }]; sound("tap"); }
// The tool that mends what bothers a lot
fn fix_for(i) { if i < 0 || this.why[i] == "" { "" } else { content("advice")[this.why[i]][2] } }
// Each land as strips of the same letter, worked out once when the page opens
fn draw_lands() {
    this.minis = [];
    for n in [1, 2, 3, this.far_city] {
        let map = make_level(n);
        let strips = [];
        for r in 0..map.rows.len() {
            let was = "";
            let c = 0;
            for ch in map.rows[r] { let at = "" + ch; if at == was { strips[strips.len() - 1][2] += 1; } else { strips.push([r, c, 1, at]); was = at; } c += 1; }
        }
        let some = [];
        for s in strips { if s[3] != "." { some.push(s); } }
        this.minis.push([map.name, some]);
    }
}

fn on_press(x, y) {
    if this.talking() || this.away != () || this.asking() || this.sheet != "" && y >= this.sheet_top() || this.sheet == "lands" { this.from = (); return false; }
    if this.sheet != "" { this.sheet = ""; this.from = (); return "keep"; }
    if y < 0.21 || y > strip_y() - 0.014 { this.from = (); return false; }
    this.keys = false;
    this.pen = false;
    this.aim = ();
    let i = this.square_at(x, y);
    this.from = #{ x: x, y: y, x0: x, y0: y, cx: this.cx, cz: this.cz, i: i, moved: false, on: false };
    // Slime comes off at a touch, whatever is in hand
    let at = this.slimes.place_of("i", i);
    if at < 0 && i >= this.cols { at = this.slimes.place_of("i", i - this.cols); if at >= 0 && y > this.sy(0.5 + i % this.cols, 0.0, i / this.cols - 0.2) { at = -1; } }
    if at >= 0 { this.shoo(at); this.from = (); return "keep"; }
    if this.tool != "" && i >= 0 { this.from.on = true; this.draw_stroke(i, i); }
    "keep"
}
fn stroke_to(x, y) { let i = this.square_at(x, y); if i >= 0 && i != this.from.last { this.from.last = i; this.draw_stroke(this.from.i, i); } }
fn on_move(x, y) {
    if this.from == () { return false; }
    let dx = x - this.from.x0;
    let dy = y - this.from.y0;
    this.from.x = x; this.from.y = y;
    if !this.from.moved && abs(dx) + abs(dy) < 0.022 { return false; }
    this.from.moved = true;
    if this.from.on { this.stroke_to(x, y); return "keep"; }
    let w = dy * this.wide / 0.7431;
    this.cx = this.from.cx - dx * this.wide * 0.866 - w * 0.5;
    this.cz = this.from.cz + dx * this.wide * 0.5 - w * 0.866;
    this.hold_view();
    "keep"
}
fn on_release(x, y) {
    if this.from == () { return false; }
    let from = this.from;
    this.from = ();
    if from.on { this.end_stroke(this.square_at(x, y)); return "keep"; }
    if !from.moved && from.i >= 0 { this.choose(from.i); }
    "keep"
}
// Looks at what stands on a square
fn choose(i) {
    i = this.first_of(i);
    // (A bubble hangs over a square, so a press on it lands on the one behind)
    if this.k[i] == "" || is_road(this.k[i]) { for b in this.bubbles { if b[0] == i + this.cols || b[0] == i + this.cols + 1 { i = b[0]; } } }
    if this.k[i] == "" || is_road(this.k[i]) { if this.land[i] == "r" || is_road(this.k[i]) { let n = this.busy[i / this.cols][i % this.cols].to_int(); this.say_so(if n > 0 { counted(n, "goo") + " go by here a day" } else { "A quiet road" }); } return; }
    this.tap = i;
    this.sheet = "lot";
    this.look_at(i);
    sound("tap");
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if this.away != () { if key == "Enter" || key == " " { this.take_away(); return true; } return false; }
    if this.sheet == "" && this.tool == "" && this.caller_key(key) { return true; }
    if this.asking() { return false; }
    if key == "Backspace" || key == "Escape" {
        if this.sheet != "" { this.sheet = if this.sheet == "lands" { "town" } else { "" }; }
        else if this.pen { this.pen = false; this.stroke = []; }
        else if this.strokes.len() > 0 { this.undo_stroke(); }
        else if this.tool != "" { this.tool = ""; }
        else { return false; }
        sound("tap");
        return true;
    }
    if this.sheet != "" { return false; }
    let row = this.cur / this.cols;
    let col = this.cur % this.cols;
    switch key {
        "1" | "2" | "3" | "4" | "6" => { this.pick_tool(tools()[parse_int(key) - 1]); sound("tap"); return true; }
        "5" | "b" => { this.pick_tool(""); this.sheet = "build"; sound("tap"); return true; }
        "p" => { if this.strokes.len() > 0 { this.pay_plan(); } else if this.advice != () { this.take_advice(); } return true; }
        "f" => { this.fast = !this.fast; sound("tap"); return true; }
        "v" => { this.next_view(); return true; }
        "x" => { this.zoom = (this.zoom + 1) % 3; sound("tap"); return true; }
        "Enter" | " " => {
            this.keys = true;
            let at = this.slimes.place_of("i", this.cur);
            if at >= 0 { this.shoo(at); return true; }
            if this.tool == "" { this.choose(this.cur); return true; }
            // The first press begins a part, the arrows draw it, and another ends it
            if this.pen { this.pen = false; this.end_stroke(this.cur); }
            else if about(this.tool) != () { this.draw_stroke(this.cur, this.cur); this.end_stroke(this.cur); }
            else { this.pen = true; this.pen_from = this.cur; this.draw_stroke(this.cur, this.cur); }
            return true;
        }
        "ArrowUp" => row = max(row - 1, 0),
        "ArrowDown" => row = min(row + 1, this.rows - 1),
        "ArrowLeft" => col = max(col - 1, 0),
        "ArrowRight" => col = min(col + 1, this.cols - 1),
        _ => return false
    }
    this.keys = true;
    this.cur = row * this.cols + col;
    this.look_at(this.cur);
    if this.pen { this.draw_stroke(this.pen_from, this.cur); }
    true
}

/* ---- Building blocks ---- */

fn lb(x, y, z, w, h, d, color, look) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, color: color, look: look, round: 0.02 }); }
fn cn(x, y, z, w, h, color) { solid_can(#{ x: x, y: y, z: z, w: w, h: h, color: color, round: 0.03 }); }
// A row of windows all the way around, lit at night
fn win(y, w, h, d, night) { solid_block(#{ y: y, w: w, h: h, d: d, round: 0.02, color: if night { "lamp" } else { "glass" }, look: if night { "glow" } else { "plain" } }); }
fn win(x, y, z, w, h, d, night) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, round: 0.02, color: if night { "lamp" } else { "glass" }, look: if night { "glow" } else { "plain" } }); }

// How dark it is, from 0 to 1
fn dark_now() { let t = this.t; if t < 4.6 { 1.0 } else if t < 6.4 { (6.4 - t) / 1.8 } else if t < 18.4 { 0.0 } else if t < 20.6 { (t - 18.4) / 2.2 } else { 1.0 } }

// Homes: huts of goo, then houses, then towers that ooze a little
fn home_model(lv, look, far, night) {
    let wall = ["cream", "pink", "sky1"][look];
    let roof = ["homes", "violet", "coral"][look];
    let roof2 = mix(roof, "#ffffff", 0.25);
    switch lv {
        1 => {
            cn(0, 0.13, 0, 0.6, 0.26, wall); put_egg(0, 0.27, 0, 0.74, 0.46, roof);
            if !far { put_box(0.08, 0.12, 0.29, 0.16, 0.24, 0.06, "door", 0.03); win(0.29, 0.16, 0.06, 0.05, 0.11, 0.13, night); put_egg(-0.14, 0.44, -0.08, 0.16, 0.24, roof2); put_bush(-0.36, 0.06, 0.32, 0.2, 0.2, "leaves"); }
        }
        2 => {
            put_box(0, 0.2, 0, 0.7, 0.4, 0.62, wall, 0.06); solid_block(#{ y: 0.47, w: 0.82, h: 0.24, d: 0.74, round: 0.12, color: roof });
            if !far { win(0.24, 0.72, 0.13, 0.42, night); win(0.24, 0.45, 0.13, 0.64, night); put_box(0.2, 0.14, 0.31, 0.15, 0.28, 0.05, "door", 0.03); put_egg(-0.3, 0.38, 0.32, 0.17, 0.26, roof); put_box(-0.18, 0.64, -0.12, 0.12, 0.22, 0.12, wall, 0.02); put_bush(0.4, 0.07, 0.34, 0.18, 0.22, "leaves"); }
        }
        3 => {
            put_box(-0.06, 0.4, 0, 0.72, 0.8, 0.66, wall, 0.07); put_box(0.27, 0.24, 0.06, 0.3, 0.48, 0.6, roof2, 0.06); solid_block(#{ x: -0.06, y: 0.84, w: 0.8, h: 0.18, d: 0.74, round: 0.09, color: roof });
            if !far { win(-0.06, 0.28, 0, 0.735, 0.12, 0.5, night); win(-0.06, 0.6, 0, 0.735, 0.12, 0.5, night); win(-0.06, 0.6, 0, 0.5, 0.12, 0.675, night); put_box(-0.1, 0.13, 0.33, 0.16, 0.26, 0.06, "door", 0.03); put_egg(0.27, 0.5, 0.06, 0.28, 0.16, "leaves"); put_egg(-0.36, 0.74, 0.32, 0.16, 0.3, roof); }
        }
        4 => {
            put_box(0, 0.55, 0, 0.74, 1.1, 0.7, wall, 0.14); solid_block(#{ y: 1.14, w: 0.8, h: 0.2, d: 0.76, round: 0.1, color: roof });
            win(0.3, 0.76, 0.13, 0.5, night); win(0.62, 0.76, 0.13, 0.5, night);
            if !far { win(0.93, 0.76, 0.11, 0.5, night); win(0.3, 0.5, 0.13, 0.72, night); win(0.62, 0.5, 0.13, 0.72, night); win(0.93, 0.5, 0.11, 0.72, night); put_egg(0.3, 1.02, 0.34, 0.17, 0.34, roof); put_egg(-0.2, 1.0, 0.36, 0.14, 0.26, roof); put_bush(-0.1, 1.27, -0.05, 0.4, 0.2, "leaves"); }
        }
        _ => {
            // A goo tower: great soft drops, one on another
            solid_ball(#{ y: 0.42, w: 0.96, h: 0.96, d: 0.92, color: roof }); solid_ball(#{ y: 1.0, w: 0.8, h: 0.86, d: 0.78, color: roof2 }); solid_ball(#{ y: 1.5, w: 0.62, h: 0.7, d: 0.6, color: roof });
            solid_can(#{ y: 0.44, w: 0.965, h: 0.14, round: 0.04, color: if night { "lamp" } else { "glass" }, look: if night { "glow" } else { "plain" } }); solid_can(#{ y: 1.0, w: 0.815, h: 0.13, round: 0.04, color: if night { "lamp" } else { "glass" }, look: if night { "glow" } else { "plain" } });
            if !far { solid_can(#{ y: 1.5, w: 0.635, h: 0.1, round: 0.04, color: if night { "lamp" } else { "glass" }, look: if night { "glow" } else { "plain" } }); put_box(0.1, 0.14, 0.42, 0.2, 0.28, 0.08, "door", 0.04); cn(0, 1.92, 0, 0.03, 0.26, "steel"); put_lamp(0, 2.06, 0, 0.1, "gold"); }
        }
    }
}
// Shops: stripes, signs, and large windows
fn shop_model(lv, look, far, night) {
    let c = ["shops", "berry", "mint"][look];
    let wall = ["cream", "lilac", "white2"][look];
    let h = [0.0, 0.3, 0.42, 0.72, 1.05, 1.45][lv];
    let w = if lv == 1 { 0.62 } else { 0.8 };
    put_box(0, h / 2.0, -0.04, w, h, w * 0.84, wall, 0.05);
    if lv > 3 { put_box(-0.12, h + 0.18, -0.08, 0.5, 0.36, 0.5, c, 0.09); }
    solid_block(#{ y: h + 0.03, z: -0.04, w: w + 0.06, h: 0.1, d: w * 0.84 + 0.06, round: 0.04, color: c });
    if lv > 2 { win(h - 0.2, w + 0.02, 0.14, w * 0.6, night); }
    if far { return; }
    win(0, 0.16, w * 0.38, w * 0.8, 0.18, 0.05, night);
    for n in 0..4 { solid_block(#{ x: (n - 1.5) * w * 0.24, y: 0.33, z: w * 0.42 + 0.04, w: w * 0.235, h: 0.05, d: 0.24, tilt: 24, round: 0.02, color: if n % 2 == 0 { c } else { "white2" } }); }
    if lv > 3 { win(h - 0.5, w + 0.02, 0.14, w * 0.6, night); win(0, h - 0.2, 0, w * 0.6, 0.14, w * 0.84 - 0.02, night); }
    // What it sells, large, on its roof
    let y = h + if lv > 3 { 0.5 } else { 0.2 };
    let x = if lv > 3 { -0.12 } else { 0.12 };
    switch look {
        0 => { put_can(x, y - 0.05, 0, 0.2, 0.2, "cone", 1.7); put_ball(x, y + 0.13, 0, 0.3, "berry"); put_ball(x + 0.05, y + 0.28, 0, 0.09, "coral"); }
        1 => { cn(x, y - 0.06, 0, 0.42, 0.05, "violet"); cn(x, y + 0.1, 0, 0.25, 0.28, "violet"); cn(x, y + 0.02, 0, 0.27, 0.07, "gold"); }
        _ => { put_can(x, y + 0.05, 0, 0.25, 0.26, "white2", 1.15); cn(x, y + 0.18, 0, 0.25, 0.03, "homes"); solid_can(#{ x: x + 0.17, y: y + 0.05, w: 0.15, h: 0.05, tilt: 90, color: "white2" }); }
    }
    if lv == 5 { solid_star(#{ x: 0.24, y: h + 0.32, z: 0.1, w: 0.36, h: 0.36, d: 0.1, color: "gold", look: "glow" }); }
}
// Workshops: vats, pipes, and roofs like teeth
fn work_model(lv, look, far, night) {
    let c = ["works", "teal", "plum"][look];
    let h = [0.0, 0.3, 0.42, 0.52, 0.66, 0.8][lv];
    let w = if lv == 1 { 0.6 } else { 0.86 };
    put_box(-0.02, h / 2.0, 0, w, h, w * 0.86, ["brick", "white2", "lilac"][look], 0.04);
    if lv == 1 { solid_block(#{ x: -0.02, y: h + 0.06, w: 0.7, h: 0.14, d: 0.62, round: 0.07, color: c }); }
    else { for n in 0..3 { solid_block(#{ x: -0.3 + n * 0.28, y: h + 0.02, w: 0.24, h: 0.24, d: w * 0.84, roll: 45, round: 0.02, color: c }); } }
    let tall = [0, 0.34, 0.5, 0.7, 0.95, 1.2][lv];
    put_can(0.26, h + tall / 2.0, -0.24, 0.17, tall, "steel", 0.8);
    if lv > 2 { put_egg(-0.22, h + 0.28, 0.12, 0.36, 0.34 + lv * 0.05, "ooze"); }
    if far { return; }
    cn(0.26, h + tall, -0.24, 0.17, 0.05, c);
    put_box(-0.12, 0.12, w * 0.43, 0.26, 0.24, 0.05, "door", 0.02); win(0.24, 0.2, w * 0.43, 0.2, 0.12, 0.03, night); win(-0.02, h * 0.62, 0, w + 0.015, 0.1, w * 0.6, night);
    if lv > 2 { cn(-0.22, h + 0.16, 0.12, 0.4, 0.06, "steel"); }
    if lv > 3 { put_can(0.02, h + tall * 0.4, -0.24, 0.15, tall * 0.8, "steel", 0.8); put_egg(0.16, h + 0.22, 0.16, 0.26, 0.4, "ooze"); }
}

// Everything else, in the middle of its own squares
fn thing_model(k, far, night) {
    switch k {
        "wheel" => { put_box(0.14, 0.26, 0, 0.5, 0.52, 0.6, "cream", 0.05); solid_block(#{ x: 0.14, y: 0.58, w: 0.62, h: 0.2, d: 0.72, round: 0.09, color: "homes" }); win(0.4, 0.3, 0, 0.02, 0.16, 0.3, night); }
        "fizz" => {
            put_box(0, 0.04, 0, 1.8, 0.1, 1.8, "stone", 0.03); put_box(0.4, 0.4, 0.3, 0.8, 0.8, 0.9, "steel", 0.06); solid_block(#{ x: 0.4, y: 0.84, z: 0.3, w: 0.88, h: 0.14, d: 0.98, round: 0.06, color: "works" });
            for n in 0..2 { cn(-0.45, 0.42, -0.4 + n * 0.85, 0.62, 0.8, "steel"); solid_ball(#{ x: -0.45, y: 0.84, z: -0.4 + n * 0.85, w: 0.6, h: 0.66, d: 0.6, color: "ooze", look: "glow" }); }
            put_can(0.5, 0.85, -0.5, 0.3, 1.7, "stone", 0.7); cn(0.5, 1.62, -0.5, 0.26, 0.1, "coral");
            win(0.4, 0.45, 0.3, 0.82, 0.16, 0.6, night);
        }
        "sun" => {
            put_box(0, 0.03, 0, 1.8, 0.08, 1.8, "stone", 0.03);
            for n in 0..4 { let x = (n % 2 - 0.5) * 0.86; let z = (n / 2 - 0.5) * 0.86; cn(x, 0.2, z, 0.09, 0.36, "steel"); solid_block(#{ x: x, y: 0.44, z: z, w: 0.78, h: 0.07, d: 0.66, tilt: 30, round: 0.02, color: "gold" }); solid_block(#{ x: x, y: 0.47, z: z + 0.02, w: 0.68, h: 0.06, d: 0.56, tilt: 30, round: 0.01, color: "panel2" }); }
        }
        "pump" => { cn(0, 0.05, 0, 0.8, 0.1, "stone"); cn(0, 0.32, 0, 0.42, 0.5, "water"); put_egg(0, 0.6, 0, 0.46, 0.36, "homes"); solid_can(#{ x: 0.26, y: 0.36, w: 0.14, h: 0.36, roll: 90, color: "steel" }); cn(0.4, 0.27, 0, 0.14, 0.16, "steel"); put_ball(0, 0.82, 0, 0.12, "gold"); }
        "tank" => { for n in 0..4 { cn((n % 2 - 0.5) * 0.5, 0.36, (n / 2 - 0.5) * 0.5, 0.07, 0.72, "steel"); } solid_ball(#{ y: 1.0, w: 0.86, h: 0.8, d: 0.86, color: "water" }); cn(0, 0.98, 0, 0.885, 0.1, "white2"); cn(0, 1.42, 0, 0.3, 0.1, "homes"); }
        "park" => {
            solid_block(#{ y: 0.05, w: 0.94, h: 0.12, d: 0.94, round: 0.05, color: "lawn2", look: "grass" });
            if far { put_bush(-0.2, 0.4, -0.16, 0.5, 0.6, "leaves"); put_ball(0.2, 0.18, 0.2, 0.22, "berry"); }
            else {
                solid_tree(#{ x: -0.22, y: 0.08, z: -0.2, w: 0.56, h: 0.95, color: "leaves", trunk: "trunk", seed: 5 });
                cn(0.2, 0.14, 0.14, 0.4, 0.09, "stone"); cn(0.2, 0.18, 0.14, 0.32, 0.03, "water"); put_egg(0.2, 0.27, 0.14, 0.08, 0.22, "sky1");
                for n in 0..5 { put_ball([-0.34, -0.2, -0.05, 0.34, 0.1][n], 0.17, [0.3, 0.36, 0.3, -0.3, -0.34][n], 0.12, ["berry", "gold", "violet", "coral", "white2"][n]); }
            }
        }
        "school" => { put_box(0, 0.26, 0, 0.88, 0.52, 0.6, "brick", 0.05); put_box(0, 0.44, 0.06, 0.32, 0.88, 0.62, "cream", 0.05); solid_block(#{ y: 0.94, z: 0.06, w: 0.3, h: 0.3, d: 0.6, roll: 45, round: 0.02, color: "homes" }); win(0.3, 0.9, 0.14, 0.4, night); win(0, 0.7, 0.38, 0.17, 0.17, 0.03, night); cn(-0.36, 0.8, 0.1, 0.03, 0.6, "steel"); put_box(-0.24, 1.0, 0.1, 0.24, 0.15, 0.03, "gold", 0.01); }
        "stage" => {
            cn(0, 0.06, 0, 1.86, 0.14, "stone"); cn(0, 0.14, 0.1, 1.5, 0.1, "violet"); solid_ball(#{ y: 0.2, z: -0.25, w: 1.5, h: 1.7, d: 1.0, color: "berry" }); solid_ball(#{ y: 0.2, z: 0.0, w: 1.22, h: 1.36, d: 0.9, color: "plum" });
            solid_star(#{ y: 1.16, z: -0.1, w: 0.44, h: 0.44, d: 0.12, color: "gold", look: "glow" });
            for n in 0..5 { put_lamp(-0.7 + n * 0.35, 0.24, 0.62 + (if n == 2 { 0.12 } else if n % 2 == 1 { 0.08 } else { 0.0 }), 0.1, "lamp"); }
        }
        "sponge" => { cn(0, 0.05, 0, 0.84, 0.1, "stone"); put_box(0, 0.36, 0, 0.6, 0.56, 0.44, "sponge", 0.12); for n in 0..6 { put_ball([-0.18, 0.12, 0.2, -0.08, 0.02, -0.2][n], [0.5, 0.54, 0.3, 0.34, 0.2, 0.22][n], 0.2, 0.09, "sponge2"); } }
        "spire" => {
            cn(0, 0.08, 0, 1.86, 0.18, "stone"); solid_ball(#{ y: 0.6, w: 1.5, h: 1.5, d: 1.5, color: "homes" }); solid_ball(#{ y: 1.5, w: 1.12, h: 1.3, d: 1.12, color: "violet" }); solid_ball(#{ y: 2.25, w: 0.8, h: 1.0, d: 0.8, color: "berry" });
            for n in 0..3 { solid_can(#{ y: [0.62, 1.5, 2.25][n], w: [1.51, 1.135, 0.815][n], h: 0.15, round: 0.04, color: if night { "lamp" } else { "glass" }, look: if night { "glow" } else { "plain" } }); }
            solid_star(#{ y: 3.05, w: 0.7, h: 0.7, d: 0.2, color: "gold", look: "glow" });
        }
        _ => {}
    }
}

// Every building there can be, made again when evening comes or the view goes far away
fn make_models(far, night) {
    let v = (if far { 2 } else { 0 }) + (if night { 1 } else { 0 });
    if !model("all", v) { return; }
    end_model();
    for lv in 1..6 { for look in 0..3 {
        if model("home" + lv + look, v) { home_model(lv, look, far, night); end_model(); }
        if model("shop" + lv + look, v) { shop_model(lv, look, far, night); end_model(); }
        if model("work" + lv + look, v) { work_model(lv, look, far, night); end_model(); }
    } }
    for k in content("kinds") { if k != "wide" && model(k, v) { thing_model(k, far, night); end_model(); } }
    // Empty lots, with a small sign that says what for
    for k in ["home", "shop", "work"] {
        if model("lot " + k, v) {
            let c = k + "s";
            solid_block(#{ y: 0.03, w: 0.9, h: 0.07, d: 0.9, round: 0.03, color: mix(c, "lot", 0.72) });
            if !far {
                cn(0, 0.2, 0, 0.05, 0.34, "steel"); put_box(0, 0.42, 0, 0.36, 0.28, 0.07, c, 0.05);
                switch k { "home" => { put_box(0, 0.4, 0.05, 0.14, 0.1, 0.03, "white2", 0.01); solid_can(#{ y: 0.48, z: 0.05, w: 0.24, h: 0.09, top: 0.0, color: "white2" }); } "shop" => solid_star(#{ y: 0.42, z: 0.05, w: 0.22, h: 0.22, d: 0.03, color: "white2" }), _ => solid_can(#{ y: 0.42, z: 0.05, w: 0.18, h: 0.03, tilt: 90, color: "white2" }) }
            }
            end_model();
        }
    }
    // Cars, a wheel for the mill, and the King's carriage
    for n in 0..5 {
        if model("car" + n, v) {
            let c = ["coral", "homes", "gold", "mint", "violet"][n];
            put_box(0, 0.12, 0, 0.21, 0.12, 0.4, c, 0.05);
            if n == 3 { put_egg(0, 0.23, -0.05, 0.2, 0.22, "ooze"); } else { put_box(0, 0.21, -0.03, 0.18, 0.11, 0.21, if n == 2 { "white2" } else { "glass" }, 0.04); }
            for s in [-0.12, 0.12] { solid_can(#{ y: 0.06, z: s, w: 0.11, h: 0.23, roll: 90, color: "tire" }); }
            if night { put_lamp(0.06, 0.12, 0.2, 0.06, "lamp"); put_lamp(-0.06, 0.12, 0.2, 0.06, "lamp"); }
            end_model();
        }
    }
    if model("mill", v) { solid_can(#{ w: 0.78, h: 0.05, tilt: 90, color: "steel" }); solid_can(#{ w: 0.2, h: 0.2, tilt: 90, color: "gold" }); for n in 0..6 { let a = n * 1.0472; solid_block(#{ x: sin(a) * 0.36, y: cos(a) * 0.36, w: 0.05, h: 0.2, d: 0.24, roll: a * 57.3, color: "homes", round: 0.01 }); } end_model(); }
}

fn look_of(i) { (i * 7 + i / 5 * 3) % 3 }
// What stands on a square, as a model's name, or ""
fn model_at(i) {
    let k = this.k[i];
    if is_lot(k) { if this.lv[i] == 0 { "lot " + k } else { k + this.lv[i] + look_of(i) } } else if k == "" || k == "+" || is_road(k) { "" } else { k }
}
fn road_at(i, c, dc, dr) { let b = c + dc; let j = i + dc + dr * this.cols; b >= 0 && b < this.cols && j >= 0 && j < this.k.len() && is_road(this.k[j]) }

// One part of the map, 6 squares wide, with all that stands there
fn part_model(n, far, night) {
    let across = (this.cols + 5) / 6;
    if !model("part" + n, (this.city * 100000 + this.vers[n]) * 4 + (if far { 2 } else { 0 }) + if night { 1 } else { 0 }) { return; }
    let cols = this.cols;
    let r0 = n / across * 6;
    let c0 = n % across * 6;
    for r in r0..min(r0 + 6, this.rows) {
        for c in c0..min(c0 + 6, cols) {
            let i = r * cols + c;
            let x = c + 0.5;
            let z = r + 0.5;
            let y = this.high_of(i);
            let land = this.land[i];
            let k = this.k[i];
            if land == "t" && k == "" {
                let a = luck(i);
                if far { put_bush(x, 0.42, z, 0.8, 0.95, if i % 3 == 0 { "leaves2" } else { "leaves" }); }
                else { solid_tree(#{ x: x + a * 0.2 - 0.1, y: 0.0, z: z, w: 0.85 + a * 0.2, h: 1.15 + a * 0.45, color: if i % 3 == 0 { "leaves2" } else { "leaves" }, trunk: "trunk", seed: i }); }
            } else if is_road(k) { this.road_piece(i, r, c, y, far, night); }
            else if k != "" && k != "+" {
                let fresh = false;
                for g in this.grown { if g[0] == i { fresh = true; } }
                if fresh { continue; }
                let half = if is_big(k) { 1.0 } else { 0.5 };
                if is_lot(k) && this.lv[i] > 0 && !far { solid_block(#{ x: x, y: y + 0.02, z: z, w: 0.96, h: 0.06, d: 0.96, round: 0.02, color: "yard" }); }
                solid_model(this.model_at(i), #{ x: c + half, y: y + 0.03, z: r + half });
                // (Boards over the door while they're away)
                if this.out[i] == 1 { for s in [-1, 1] { solid_block(#{ x: x, y: y + 0.3, z: z + 0.42, w: 0.6, h: 0.1, d: 0.05, roll: s * 28, color: "lot", look: "wood" }); } }
            }
        }
    }
    end_model();
}
fn road_piece(i, r, c, y, far, night) {
    let x = c + 0.5;
    let z = r + 0.5;
    let wide = this.k[i] == "wide";
    let e = this.road_at(i, c, 1, 0); let w = this.road_at(i, c, -1, 0); let s = this.road_at(i, c, 0, 1); let n = this.road_at(i, c, 0, -1);
    let water = this.land[i] == "~";
    if water { y = 0.06; }
    // Up onto a hill, from the square below it
    if y == 0.0 {
        for d in [[1, 0, e], [-1, 0, w], [0, 1, s], [0, -1, n]] {
            if d[2] && this.land[i + d[0] + d[1] * this.cols] == "^" {
                solid_block(#{ x: x, y: 0.3, z: z, w: 1.0, h: 0.12, d: 1.12, turn: switch [d[0], d[1]] { [1, 0] => 90, [-1, 0] => -90, [0, 1] => 0, _ => 180 }, tilt: -26, color: "walk" });
                solid_block(#{ x: x, y: 0.32, z: z, w: if wide { 0.86 } else { 0.64 }, h: 0.12, d: 1.12, turn: switch [d[0], d[1]] { [1, 0] => 90, [-1, 0] => -90, [0, 1] => 0, _ => 180 }, tilt: -26, color: "road", look: "road" });
                return;
            }
        }
    }
    let t = if wide { 0.86 } else { 0.62 };
    solid_block(#{ x: x, y: y + 0.045, z: z, w: 1.0, h: 0.09, d: 1.0, color: if water { "stone" } else { "walk" } });
    // The way across, and the way down
    let left = if w { 0.5 } else { t / 2.0 }; let right = if e { 0.5 } else { t / 2.0 };
    let up = if n { 0.5 } else { t / 2.0 }; let down = if s { 0.5 } else { t / 2.0 };
    if e || w || !(n || s) { solid_block(#{ x: x + (right - left) / 2.0, y: y + 0.056, z: z, w: left + right, h: 0.09, d: t, color: "road", look: "road" }); }
    if n || s { solid_block(#{ x: x, y: y + 0.057, z: z + (down - up) / 2.0, w: t, h: 0.09, d: up + down, color: "road", look: "road" }); }
    // (A square of four roads is all road)
    if e && s && this.road_at(i, c, 1, 1) { solid_block(#{ x: x + 0.5, y: y + 0.055, z: z + 0.5, w: 0.6, h: 0.09, d: 0.6, color: "road", look: "road" }); }
    if far { return; }
    let line = if wide { "gold" } else { "white2" };
    if (e || w) && !(n || s) { solid_block(#{ x: x, y: y + 0.08, z: z, w: 0.4, h: 0.052, d: 0.045, color: line }); }
    if (n || s) && !(e || w) { solid_block(#{ x: x, y: y + 0.08, z: z, w: 0.045, h: 0.052, d: 0.4, color: line }); }
    if water {
        for side in [-1, 1] { if n || s { put_box(x + side * 0.46, 0.2, z, 0.08, 0.16, 1.0, "white2", 0.02); } else { put_box(x, 0.2, z + side * 0.46, 1.0, 0.16, 0.08, "white2", 0.02); } }
    } else if (r + c) % 3 == 0 && (!n || !w) {
        // A lamp on the corner
        let lx = if !w { x - 0.44 } else { x - 0.42 }; let lz = z - 0.44;
        cn(lx, y + 0.28, lz, 0.035, 0.46, "steel"); solid_ball(#{ x: lx, y: y + 0.53, z: lz, size: 0.11, color: "lamp", look: if night { "glow" } else { "plain" } });
    }
}

// The middle of each river from end to end, as [x, z] points: down the map where it runs down, and across where it runs across
fn rivers() {
    let all = [];
    for way in 0..2 {
        let long = if way == 0 { this.rows } else { this.cols };
        let wide = if way == 0 { this.cols } else { this.rows };
        let open = [];
        for a in 0..=long {
            let runs = [];
            if a < long {
                let from = -1;
                for b in 0..=wide {
                    let wet = b < wide && this.land[if way == 0 { a * this.cols + b } else { b * this.cols + a }] == "~";
                    if wet && from < 0 { from = b; }
                    if !wet && from >= 0 { if b - from <= 3 { runs.push((from + b) / 2.0); } from = -1; }
                }
            }
            let next = [];
            for path in open {
                let best = -1;
                for n in 0..runs.len() { if abs(runs[n] - path[path.len() - 1][1]) <= 1.6 { best = n; } }
                if best >= 0 { path.push([a + 0.5, runs.remove(best)]); next.push(path); } else if path.len() > 5 { all.push([way, path]); }
            }
            for run in runs { next.push([[a + 0.5, run]]); }
            open = next;
        }
    }
    let smooth = [];
    for one in all {
        let path = one[1];
        let long = if one[0] == 0 { this.rows } else { this.cols };
        let points = [];
        for n in 0..path.len() {
            let from = max(n - 1, 0);
            let to = min(n + 1, path.len() - 1);
            let b = (path[from][1] + path[n][1] + path[to][1]) / 3.0;
            points.push([path[n][0], b]);
        }
        // On past the edge of the land
        let first = points[0]; let last = points[points.len() - 1];
        if first[0] < 1.0 { for n in 1..12 { points.insert(0, [first[0] - n * 2.0, first[1] + sin(n * 0.9) * 0.9]); } }
        if last[0] > long - 1.0 { for n in 1..12 { points.push([last[0] + n * 2.0, last[1] + sin(n * 0.9) * 0.9]); } }
        for n in 0..points.len() { if one[0] == 0 { points[n] = [points[n][1], points[n][0]]; } }
        smooth.push(points);
    }
    smooth
}

// The land itself, which only changes when another town is opened
fn land_model() {
    if !model("land", this.city) { return; }
    let cols = this.cols;
    let rows = this.rows;
    // Wild land all around, and the town's own a little higher
    solid_block(#{ x: cols / 2.0, y: -0.54, z: rows / 2.0, w: cols + 90, h: 1.0, d: rows + 90, color: "wild", look: "grass" });
    solid_block(#{ x: cols / 2.0, y: -0.5, z: rows / 2.0, w: cols + 0.5, h: 1.0, d: rows + 0.5, round: 0.12, color: "lawn", look: "grass" });
    // Hills, as few blocks as there can be
    let land = []; for r in 0..rows { land.push(this.land.extract(r * cols, cols)); }
    for b in big_boxes(land, "^") { solid_block(#{ x: b[0] + b[2] / 2.0, y: 0.0, z: b[1] + b[3] / 2.0, w: b[2] + 0.04, h: 1.0, d: b[3] + 0.04, round: 0.2, color: "hill", look: "grass" }); }
    // The river, smooth from bend to bend, between banks a little higher than its water
    let n = 0;
    for path in this.rivers() {
        // (Named for its course too: a demo's next town can have the same number, and was given the last one's river)
        let course = 0.0; for p in path { course = (course * 1.7 + p[0] + p[1] * 3.1) % 9973.0; }
        let name = "river " + this.city + " " + n + " " + course;
        if track(name) { for p in path { track_point(p[0], 0.05, p[1]); } end_track(); }
        solid_track(name, #{ wide: 2.36, rail: 0.2, color: "sand", floor: "water", look: "water" });
        for p in path { solid_can(#{ x: p[0], y: 0.0, z: p[1], w: 2.04, h: 0.09, color: "water", look: "water" }); }
        // Stones along its banks
        for m in 0..(track_long(name) / 1.7).to_int() {
            let at = track_at(name, m * 1.7 + luck(m) * 1.2);
            let side = if luck(m * 7 + n) < 0.5 { -1.34 } else { 1.34 };
            solid_ball(#{ x: at.x + at.right[0] * side, y: 0.03, z: at.z + at.right[2] * side, w: 0.2 + luck(m * 3) * 0.26, h: 0.22, d: 0.24, turn: m * 70, color: "stone", look: "rock" });
        }
        n += 1;
    }
    // Woods and hills beyond
    for n in 0..46 {
        let a = luck(n * 3 + this.city); let b = luck(n * 5 + 2);
        let side = n % 4;
        let x = if side == 0 { -1.6 - a * 6.0 } else if side == 1 { cols + 1.6 + a * 6.0 } else { b * (cols + 10.0) - 5.0 };
        let z = if side < 2 { b * (rows + 8.0) - 4.0 } else if side == 2 { -1.6 - a * 7.0 } else { rows + 1.6 + a * 6.0 };
        put_bush(x, 0.1, z, 0.9 + a * 0.8, 1.2 + b * 0.9, if n % 3 == 0 { "leaves2" } else { "leaves" });
    }
    end_model();
}

/* ---- Drawing ---- */

fn draw_scene() {
    let far = this.wide > 18.0;
    let dark = this.dark_now();
    let night = dark > 0.5;
    camera_flat(this.cx + 13.38, 29.7 + 0.0, this.cz + 23.18, this.cx, 0.0, this.cz, this.wide);
    sky("sky1", "wild");
    make_models(far, night);
    this.land_model();
    solid_model("land", #{ x: 0 });
    // Only the parts of the map that can be seen
    let across = (this.cols + 5) / 6;
    let reach = 4.8 / this.wide;
    for n in 0..this.vers.len() {
        let x = n % across * 6 + 3.0;
        let z = n / across * 6 + 3.0;
        let a = this.sx(x, z);
        let b = this.sy(x, 0.0, z);
        if a < -0.3 - reach || a > 1.3 + reach || b < -0.2 - reach || b > 1.8 + reach { continue; }
        this.part_model(n, far, night);
        solid_model("part" + n, #{ x: 0 });
    }
    for g in this.grown {
        let i = g[0];
        let name = this.model_at(i);
        if name == "" { continue; }
        let half = if is_big(this.k[i]) { 1.0 } else { 0.5 };
        let a = limit((this.time - g[1]) / 0.7, 0.0, 1.0);
        solid_model(name, #{ x: i % this.cols + half, y: this.high_of(i) + 0.03, z: i / this.cols + half, size: 0.55 + 0.45 * a + sin(a * 9.4) * (1.0 - a) * 0.22 });
    }
    if !far { for i in this.spares {
        let x = i % this.cols + 0.5; let z = i / this.cols + 0.5;
        switch this.k[i] {
            "wheel" => solid_model("mill", #{ x: x - 0.2, y: this.high_of(i) + 0.42, z: z + 0.36, roll: this.time * 40.0 }),
            "fizz" => { for n in 0..3 { let a = (this.time * 0.4 + n * 0.333) % 1.0; solid_ball(#{ x: x + 1.0 + a * 0.4, y: this.high_of(i) + 1.8 + a * 1.1, z: z, size: 0.25 + a * 0.4, color: fade("white2", 0.75 * (1.0 - a)) }); } }
            "sponge" => solid_goo(#{ name: "sponge" + i, x: x, y: this.high_of(i) + 0.63, z: z, size: 0.34, color: "gold", mood: if this.ooze > 0 { "joy" } else { "happy" } }),
            _ => {}
        }
    } }
    for c in this.cars {
        if !this.in_view(c.x, c.z) { continue; }
        // (On the right side of the road, and on foot by the edge)
        let a = c.turn / 57.3;
        let off = if c.foot { 0.41 } else { 0.15 };
        let x = c.x - cos(a) * off; let z = c.z + sin(a) * off;
        let y = this.high_at(c.x, c.z);
        if c.foot { solid_goo(#{ name: "walker" + c.id, x: x, y: y + 0.09, z: z, size: if far { 0.5 } else { 0.3 }, turn: c.turn, color: ["homes", "coral", "leaves2", "violet", "gold"][c.look], mood: if this.cheer > 60 { "joy" } else if this.cheer > 40 { "happy" } else { "sad" } }); }
        else { solid_model("car" + c.look, #{ x: x, y: y + 0.09, z: z, turn: c.turn, size: if far { 1.5 } else { 1.0 } }); }
    }
    for s in this.slimes {
        let x = s.i % this.cols + 0.5; let z = s.i / this.cols + 0.5;
        if !this.in_view(x, z) { continue; }
        solid_goo(#{ name: "slime" + s.id, x: x, y: 0.05 + if this.lv[s.i] > 0 { 0.1 } else { 0.0 }, z: z + if this.lv[s.i] > 0 { 0.3 } else { 0.0 }, w: 0.86, h: 0.62, size: 0.7, color: "slime", eyes: "one", mood: "sleepy", loose: 1.4 });
    }
    if this.party != () {
        let i = this.party.i;
        let y = this.high_of(i);
        for n in 0..6 { let a = n * 1.047 + this.time * 0.6; solid_goo(#{ name: "party" + n, x: i % this.cols + 0.5 + sin(a) * 0.62, y: y + 0.12 + abs(wave(5.0, n * 1.3)) * 0.16, z: i / this.cols + 0.5 + cos(a) * 0.62, size: 0.3, turn: a * 57.3 + 90.0, color: ["homes", "coral", "gold", "violet", "mint", "berry"][n], mood: "joy", wears: if far { [] } else { ["party_hat"] } }); }
        // A balloon high over the roofs shows where it is from anywhere, with bangs of light around it
        if model("festival") {
            solid_ball(#{ y: 3.95, w: 1.5, h: 1.7, d: 1.5, color: "coral" });
            for k in 0..4 { solid_ball(#{ y: 3.95, w: 0.46, h: 1.74, d: 1.54, turn: k * 45, color: "white2" }); }
            solid_can(#{ y: 2.98, w: 0.36, h: 0.24, top: 1.3, color: "gold" });
            for k in 0..4 { let a = k * 1.571 + 0.785; solid_can(#{ x: sin(a) * 0.17, y: 2.78, z: cos(a) * 0.17, w: 0.03, h: 0.4, color: "gold" }); }
            solid_can(#{ y: 2.5, w: 0.52, h: 0.3, top: 1.12, round: 0.04, color: "violet" });
            solid_can(#{ y: 2.66, w: 0.62, h: 0.06, color: "gold" });
            for k in 0..4 { let a = k * 1.571 + 0.4; for n in 1..9 { let p = n / 9.0; let out = 0.3 + p * 0.75; solid_can(#{ x: sin(a) * out, y: 2.5 - p * 2.2 - sin(p * 3.14) * 0.2, z: cos(a) * out, w: 0.17, h: 0.21, top: 0, roll: 180, color: ["gold", "homes", "coral", "mint", "violet"][(n + k) % 5] }); } }
            end_model();
        }
        let x = i % this.cols + 0.5; let z = i / this.cols + 0.5;
        solid_model("festival", #{ x: x, y: y + wave(1.1, 0) * 0.06, z: z, turn: wave(0.5, 0) * 10.0 });
        solid_goo(#{ name: "flyer", x: x, y: y + 2.62 + wave(1.1, 0) * 0.06, z: z, size: 0.4, turn: 25, color: "homes", mood: "joy", wears: if far { [] } else { ["party_hat"] } });
        for b in 0..2 {
            let a = (this.time * 0.55 + b * 0.5) % 1.0;
            let from = (this.time * 0.55 + b * 0.5).to_int() + b * 7;
            for n in 0..9 { let r = n * 0.698 + from; let out = sqrt(a) * 0.95; solid_ball(#{ x: x + (luck(from) - 0.5) * 2.6 + sin(r) * out, y: y + 4.5 + luck(from + 3) * 0.9 + cos(r) * out - a * a * 0.3, z: z, size: 0.26 * (1.0 - a), color: ["gold", "coral", "mint", "violet"][from % 4], look: "glow" }); }
        }
    }
    if this.king != () {
        let i = this.king.i;
        solid_goo(#{ name: "king", x: i % this.cols + 0.5, y: this.high_of(i) + [0.1, 0.55, 0.65, 0.95, 1.28, 2.1][this.lv[i]], z: i / this.cols + 0.5, size: if far { 1.0 } else { 0.72 }, turn: 20, color: "king", eyes: "slits", mood: if this.joy[i] > 48.0 { "happy" } else { "angry" }, wears: ["crown"] });
    }
    // What's marked out and not paid for yet, and where the keys are
    for i in this.planned() { this.draw_mark(i); }
    for i in this.stroke { this.draw_mark(i); }
    if this.keys && this.sheet == "" {
        let x = this.cur % this.cols + 0.5; let z = this.cur / this.cols + 0.5; let y = this.high_of(this.cur) + 0.14;
        for s in [-1, 1] { lb(x + s * 0.5, y, z, 0.08, 0.1, 1.08, "white2", "glow"); lb(x, y, z + s * 0.5, 1.08, 0.1, 0.08, "white2", "glow"); }
    }
    if dark > 0.02 { this.draw_night(dark, far); }
}
fn in_view(x, z) { let a = this.sx(x, z); if a < -0.25 || a > 1.25 { return false; } let b = this.sy(x, 0.0, z); b > -0.1 && b < 1.75 }
// How high a car is, which goes up a slope little by little
fn high_at(x, z) {
    let i = z.to_int() * this.cols + x.to_int();
    if this.land[i] == "^" { return 0.5; }
    if this.land[i] == "~" { return 0.06; }
    let a = x - x.to_int(); let b = z - z.to_int();
    let up = 0.0;
    if i + 1 < this.land.len() && this.land[i + 1] == "^" && this.k[i + 1] == "road" { up = a; }
    if i > 0 && this.land[i - 1] == "^" && this.k[i - 1] == "road" { up = 1.0 - a; }
    if i + this.cols < this.land.len() && this.land[i + this.cols] == "^" && this.k[i + this.cols] == "road" { up = b; }
    if i >= this.cols && this.land[i - this.cols] == "^" && this.k[i - this.cols] == "road" { up = 1.0 - b; }
    up * 0.5
}
fn draw_mark(i) {
    let big = is_big(this.tool);
    let half = if big { 1.0 } else { 0.5 };
    let color = switch this.tool { "road" | "wide" => "road", "home" => "homes", "shop" => "shops", "work" => "works", "clear" => "coral", _ => "gold" };
    let x = i % this.cols + half; let z = i / this.cols + half; let y = this.high_of(i);
    let up = if this.k[i] == "" || this.tool != "clear" { 0.14 } else { 0.2 };
    solid_block(#{ x: x, y: y + up, z: z, w: half * 2.0 - 0.08, h: 0.12, d: half * 2.0 - 0.08, round: 0.06, color: mix(color, "white2", 0.18 + wave(3.0, 0) * 0.14), look: "glow" });
    if about(this.tool) != () && this.tool != "wide" { solid_model(this.tool, #{ x: x, y: y + 0.12, z: z }); }
}

// Evening: the town goes dark, and its windows and lamps light up
fn draw_night(dark, far) {
    plain_rect(-2.0, -1.0, 5.0, 4.0, fade("dark", dark * 0.52));
    let size = 1.5 / this.wide;
    let w = 0.066 / this.wide;
    let glass = fade("lamp", dark * 0.95);
    for n in 0..this.lots.len() {
        let i = this.lots[n];
        let lv = this.lv[i];
        if lv == 0 || this.out[i] == 1 || (lv > 1 && this.has.power[n] <= 0.0) { continue; }
        let x = this.sx(i % this.cols + 0.5, i / this.cols + 0.92);
        if x < -0.1 || x > 1.1 { continue; }
        let y = this.sy(i % this.cols + 0.5, this.high_of(i), i / this.cols + 0.92);
        if y < -0.1 || y > 1.9 { continue; }
        // Windows, some of them dark, near the top where nothing stands in front of them
        let high = [0.0, 0.2, 0.32, 0.62, 0.95, 1.5][lv] * if this.k[i] == "work" { 0.55 } else { 1.0 };
        if lv == 5 && this.k[i] == "home" && !far {
            // (A tower has rings of light already)
            if i % 3 == 0 { glow(x - size * 0.35, y - size * 0.85, size * 0.7, size * 0.7, size * 0.3, fade("lamp", dark * 0.22)); }
            continue;
        }
        let some = if far { 1 } else if lv > 3 { 3 } else { 2 };
        for m in 0..some {
            let up = (high - m / 2 * 0.3) * 0.669 / this.wide;
            let side = if far { 0.0 } else { (m % 2 * 0.3 - 0.15) / this.wide };
            if luck(i * 5 + m) < 0.8 { plain_rect(x + side * 0.866 - w, y + side * 0.3716 - up - w * 0.8, w * 2.0, w * 1.6, w * 0.4, glass); }
        }
        if i % 3 == 0 { glow(x - size * 0.35, y - high * 0.669 / this.wide - size * 0.35, size * 0.7, size * 0.7, size * 0.3, fade("lamp", dark * 0.22)); }
    }
    if !far { for i in 0..this.k.len() {
        if (i / this.cols + i % this.cols) % 3 != 0 || !is_road(this.k[i]) { continue; }
        let x = this.sx(i % this.cols + 0.1, i / this.cols + 0.1); let y = this.sy(i % this.cols + 0.1, 0.4, i / this.cols + 0.1);
        if x > -0.1 && x < 1.1 && y > 0.0 && y < 1.6 { glow(x - size * 0.35, y - size * 0.35, size * 0.7, size * 0.7, size * 0.3, fade("lamp", dark * 0.4)); }
    } }
}

/* ---- What's drawn over the town ---- */

fn why_sign(why, x, y, size) {
    switch why {
        "power" => sign("bolt", x, y, size, size, "gold"),
        "water" => sign("drop", x, y, size, size, "water"),
        "smoke" => sign("cloud", x, y, size, size, "soft"),
        "slime" => goo(#{ x: x, y: y, size: size, color: "slime", eyes: "one", mood: "sleepy" }),
        "work" => picture("gear", x, y, size, size, "works", 0),
        "shops" | "sales" => picture("bag", x, y, size, size, "shops", 0),
        "staff" => goo(#{ x: x, y: y, size: size, color: "homes" }),
        "traffic" | "far" => picture("car", x, y, size, size, "coral", 0),
        "road" => picture("road", x, y, size, size, "road", 0),
        "home" => picture("house", x, y, size, size, "homes", 0),
        _ => sign("heart", x, y, size, size, "coral")
    }
}
fn draw_bubbles() {
    let size = limit(0.62 / this.wide, 0.05, 0.078);
    for b in this.bubbles {
        let i = b[0];
        let x = this.sx(i % this.cols + 0.5, i / this.cols + 0.5);
        let y = this.sy(i % this.cols + 0.5, this.high_of(i) + [0.75, 0.9, 1.0, 1.25, 1.6, 2.2][this.lv[i]], i / this.cols + 0.5) - size * 0.9 + wave(2.4, i * 0.7) * 0.004;
        if x < 0.02 || x > 0.98 || y < 0.24 || y > 1.27 { continue; }
        plain_rect(x - size * 0.16, y + size * 0.28, size * 0.32, size * 0.32, size * 0.05, "white2", 45);
        oval(x - size / 2.0, y - size / 2.0, size, size, "white2");
        why_sign(b[1], x - size * 0.31, y - size * 0.31, size * 0.62);
    }
}
// Each view colors every lot, and says the same with a sign or a number
fn draw_view() {
    if this.view == "" { return; }
    plain_rect(-2.0, -1.0, 5.0, 4.0, fade("dark", 0.34));
    let size = limit(0.7 / this.wide, 0.034, 0.082);
    let numbers = this.wide < 18.0;
    if this.view == "traffic" {
        for r in 0..this.rows { for c in 0..this.cols {
            let i = r * this.cols + c;
            if !is_road(this.k[i]) { continue; }
            let x = this.sx(c + 0.5, r + 0.5); let y = this.sy(c + 0.5, 0.1, r + 0.5);
            if x < 0.0 || x > 1.0 || y < 0.2 || y > 1.3 { continue; }
            let much = this.busy[r][c] / if this.k[i] == "wide" { 340.0 } else { 90.0 };
            // One dot for a quiet road, up to three for a jam
            let n = if much < 0.6 { 1 } else if much < 1.1 { 2 } else { 3 };
            let s = size * 0.36;
            rect(x - s * n * 0.6 - s * 0.2, y - s * 0.75, s * (n * 1.2 + 0.4), s * 1.5, s * 0.7, ["good", "gold", "bad"][n - 1]);
            for d in 0..n { plain_oval(x - s * n * 0.6 + d * s * 1.2 + s * 0.15, y - s * 0.4, s * 0.8, s * 0.8, "white2"); }
        } }
    } else {
        for n in 0..this.lots.len() {
            let i = this.lots[n];
            let x = this.sx(i % this.cols + 0.5, i / this.cols + 0.5);
            if x < 0.0 || x > 1.0 { continue; }
            let y = this.sy(i % this.cols + 0.5, this.high_of(i) + 0.3, i / this.cols + 0.5);
            if y < 0.2 || y > 1.3 { continue; }
            if this.view == "joy" {
                if this.lv[i] == 0 { continue; }
                let joy = this.joy[i];
                let color = if joy > 58.0 { "good" } else if joy > 38.0 { "gold" } else { "bad" };
                rect(x - size / 2.0, y - size * 0.4, size, size * 0.8, size * 0.3, color);
                if numbers { text("" + joy.to_int(), x, y + 0.001, size * 0.56, if color == "gold" { "ink" } else { "white2" }); }
                else { goo(#{ x: x - size * 0.42, y: y - size * 0.42, size: size * 0.84, color: color, body: false, loose: 0, mood: if joy > 58.0 { "joy" } else if joy > 38.0 { "happy" } else { "sad" } }); }
            } else {
                let on = this.has[this.view][n] > 0.0;
                rect(x - size * 0.42, y - size * 0.42, size * 0.84, size * 0.84, size * 0.3, if on { "good" } else { "bad" });
                sign(if !on { "cross" } else if this.view == "power" { "bolt" } else { "drop" }, x - size * 0.28, y - size * 0.28, size * 0.56, size * 0.56, "white2");
            }
        }
        if this.view != "joy" { for i in this.spares { if about(this.k[i])[this.view] != () {
            let half = if is_big(this.k[i]) { 1.0 } else { 0.5 };
            let x = this.sx(i % this.cols + half, i / this.cols + half); let y = this.sy(i % this.cols + half, 0.6, i / this.cols + half);
            if y > 0.2 && y < 1.3 { let s = size * 1.5; oval(x - s / 2.0, y - s / 2.0, s, s, "white2"); sign(if this.view == "power" { "bolt" } else { "drop" }, x - s * 0.34, y - s * 0.34, s * 0.68, s * 0.68, if this.view == "power" { "gold" } else { "water" }); }
        } } }
    }
    let says = switch this.view { "joy" => "Joy: " + this.cheer + " of 100", "power" => "Power: " + this.power[0] + " of " + this.power[1] + " used", "water" => "Water: " + this.water[0] + " of " + this.water[1] + " used", _ => "Traffic: more dots, more cars" };
    let w = min(says.len() * 0.0215 + 0.09, 0.8);
    rect(0.03, 0.225, w, 0.075, 0.037, "shade"); text(says, 0.03 + w / 2.0, 0.264, 0.04, "light");
}

fn draw_top() {
    rect(0.026, 0.022, 0.265, 0.088, 0.044, "shade");
    coins_text(this.coins, 0.045, 0.067, 0.048, "light");
    rect(0.305, 0.022, 0.335, 0.088, 0.044, "shade");
    goo(#{ name: "cheer", x: 0.318, y: 0.034, size: 0.064, color: if this.cheer > 56 { "slime" } else if this.cheer > 38 { "gold" } else { "coral" }, mood: if this.cheer > 68 { "joy" } else if this.cheer > 50 { "happy" } else if this.cheer > 35 { "worried" } else { "sad" } });
    text_left(short(this.people), 0.392, 0.051, 0.044, "light");
    draw_rank(this.star, 5, 0.405, 0.088, 0.031);
    sign("arrow", 0.585, 0.046, 0.04, 0.04, "light", 90);
    rect(0.655, 0.022, 0.32, 0.088, 0.044, "shade");
    let day = this.t > 6.0 && this.t < 19.0;
    sign(if day { "sun" } else { "moon" }, 0.67, 0.039, 0.055, 0.055, if day { "gold" } else { "lamp" });
    text("Day " + this.day, 0.852, 0.067, fits("Day " + this.day, 0.2, 0.046), "light");
    let goal = this.goal_now();
    draw_goal_card(goal, this.goal_at(goal), this.goal, 0.122, "star");
    this.draw_note(0.232);
}

fn side_button(b, on) { let down = if pressing(b.id) { 0.004 } else { 0.0 }; rect(b.x + down, b.y + down, b.w - down * 2.0, b.h - down * 2.0, 0.034, if on { "good" } else { "button" }); }
fn tool_icon(id, x, y, size) {
    switch id { "home" => picture("house", x, y, size, size, "white2", 0), "shop" => picture("bag", x, y, size, size, "white2", 0), "work" => picture("gear", x, y, size, size, "white2", 0), "road" | "wide" => picture("road", x, y, size, size, "white2", 0), "clear" => sign("cross", x + size * 0.1, y + size * 0.1, size * 0.8, size * 0.8, "white2"), "build" => picture("crane", x, y, size, size, "white2", 0), _ => thing_icon(id, x, y, size) }
}
fn thing_icon(id, x, y, size) {
    let icon = about(id).icon;
    if icon[1] == "" { picture(icon[0], x, y, size, size, "light", 0); } else { sign(icon[0], x, y, size, size, icon[1]); }
}
fn draw_bar() {
    let spots = this.spots();
    for b in spots {
        let at = b.id.split(" ");
        let down = if pressing(b.id) { 0.004 } else { 0.0 };
        let mid = b.x + b.w / 2.0;
        switch at[0] {
            "tool" => {
                let id = at[1];
                let on = this.tool == id || (id == "build" && this.tool != "" && about(this.tool) != ());
                if on { rect(b.x - 0.008, b.y - 0.012, b.w + 0.016, b.h + 0.02, 0.042, "light"); }
                rect(b.x + down, b.y + down, b.w - down * 2.0, b.h - down * 2.0, 0.034, switch id { "road" => "road", "home" => "homes", "shop" => "shops", "work" => "works", "build" => "violet", _ => "coral" });
                tool_icon(id, mid - 0.038, b.y + 0.014, 0.076);
                text(tool_name(id), mid, b.y + 0.113, 0.037, "white2");
                // How much more of it the town wants, as a small tank that fills
                let n = ["home", "shop", "work"].index_of(id);
                if n >= 0 { let w = this.wants[n]; rect(b.x + b.w - 0.027, b.y + 0.016, 0.017, 0.074, 0.008, "#00000050"); if w > 0.05 { plain_rect(b.x + b.w - 0.024, b.y + 0.087 - 0.068 * w, 0.011, 0.068 * w, 0.005, "lamp"); } }
            }
            "advice" => {
                rect(b.x, b.y + 0.004, b.w, b.h - 0.012, 0.045, "panel");
                let who = content("people")[this.advice.who];
                goo(#{ name: "advisor", x: 0.04, y: b.y + 0.014, size: 0.074, color: who.color, mood: if this.advice.id == "fine" { "joy" } else if this.advice.tool == "" { "happy" } else { "worried" } });
                let more = this.advice.i >= 0 || this.advice.tool != "";
                text_box(this.advice.says, 0.128, b.y + 0.01, if more { 0.755 } else { 0.83 }, b.h - 0.024, 0.04, "ink");
                if more { oval(0.893, b.y + 0.018, 0.066, 0.066, "good"); sign("arrow", 0.907, b.y + 0.032, 0.038, 0.038, "light"); }
            }
            "undo" => { rect(b.x + down, b.y + down, b.w - down * 2.0, b.h - 0.008, 0.045, "button"); text("Undo", mid, b.y + 0.052, 0.045, "white2"); }
            "pay" => {
                let cost = this.plan_cost();
                rect(b.x + down, b.y + down, b.w - down * 2.0, b.h - 0.008, 0.045, if cost <= this.coins { "good" } else { "off" });
                if this.tool == "clear" { text("Clear", mid, b.y + 0.052, 0.052, "white2"); }
                else { sign("check", b.x + 0.04, b.y + 0.024, 0.052, 0.052, "white2"); text_left("Build", b.x + 0.108, b.y + 0.052, 0.05, "white2"); coins_text(cost, b.x + 0.265, b.y + 0.053, 0.048, "white2"); }
            }
            "drop" => {
                if this.strokes.len() == 0 {
                    // What the tool in hand is for
                    rect(0.026, b.y + 0.004, 0.735, b.h - 0.012, 0.045, "shade");
                    let says = if this.pen { "Move, and press again to end it" } else { switch this.tool { "road" => "Drag to lay a road", "wide" => "Drag along a busy road", "clear" => "Drag over what to clear", "home" | "shop" | "work" => "Drag beside a road", "wheel" | "pump" => "Tap a place by the river", _ => "Tap where it goes" } };
                    text(says, 0.394, b.y + 0.052, fits(says, 0.68, 0.045), "light");
                }
                rect(b.x + down, b.y + down, b.w - down * 2.0, b.h - 0.008, 0.045, "coral"); sign("cross", mid - 0.026, b.y + 0.026, 0.052, 0.052, "white2");
            }
            "fast" => { side_button(b, this.fast); for n in 0..if this.fast { 3 } else { 2 } { sign("arrow", mid - 0.038 + n * 0.023 - if this.fast { 0.005 } else { 0.0 }, b.y + 0.028, 0.042, 0.042, "white2"); } }
            "view" => { side_button(b, this.view != ""); picture("eye", mid - 0.033, b.y + 0.017, 0.066, 0.066, "white2", 0); }
            "zoom" => { side_button(b, false); picture("glass", mid - 0.033, b.y + 0.017, 0.066, 0.066, "white2", 0); text(if this.zoom < 2 { "-" } else { "+" }, mid - 0.007, b.y + 0.044, 0.05, "button"); }
            _ => {}
        }
    }
}

fn draw_sheet() {
    let top = this.sheet_top();
    let bottom = 1.594;
    rect(0.012, top, 0.976, bottom - top, 0.05, "violet");
    rect(0.022, top + 0.01, 0.956, bottom - top - 0.02, 0.042, "panel");
    let title = switch this.sheet { "build" => "What to build", "lands" => "Pick a land", "town" => this.name, _ => { let k = this.k[this.tap]; if is_lot(k) { if this.lv[this.tap] == 0 { "Empty lot" } else { content("lots")[k][this.lv[this.tap] - 1] } } else if about(k) != () { about(k).name } else { "" } } };
    text_left(title, 0.055, top + 0.058, 0.052, "ink");
    for b in this.spots() {
        let at = b.id.split(" ");
        let mid = b.x + b.w / 2.0;
        switch at[0] {
            "close" => { rect(b.x + 0.015, b.y + 0.008, 0.09, 0.074, 0.03, "faint"); sign("cross", b.x + 0.04, b.y + 0.025, 0.04, 0.04, "ink"); }
            "make" => {
                let a = about(at[1]);
                let open = a.star <= this.star;
                rect(b.x, b.y, b.w, b.h, 0.026, if open { "light" } else { "faint" });
                thing_icon(at[1], mid - 0.042, b.y + 0.012, 0.084);
                text(a.name, mid, b.y + 0.12, fits(a.name, b.w - 0.02, 0.036), if open { "ink" } else { "soft" });
                if open { coins_text(a.cost, mid - coins_wide(a.cost, 0.036) / 2.0, b.y + 0.16, 0.036, if a.cost <= this.coins { "good" } else { "bad" }); }
                else { text(content("ranks")[a.star], mid, b.y + 0.16, 0.032, "soft"); }
            }
            "remove" => draw_button(b, "Clear", "coral", true),
            "fix" => { let fix = this.fix_for(this.tap); draw_button(b, if fix == "sheet" { "Pick a building" } else { tool_name(fix) }, "good", true); }
            "lands" => draw_button(b, "Other lands", "button", true),
            "less" | "more" => { rect(b.x, b.y, b.w, b.h, 0.04, "button"); sign("arrow", mid - 0.03, b.y + 0.02, 0.06, 0.06, "white2", if at[0] == "less" { 180 } else { 0 }); }
            "land" => {
                let n = parse_int(at[1]);
                let number = if n < 3 { n + 1 } else { this.far_city };
                if this.minis == () || this.minis.len() < 4 { continue; }
                let mini = this.minis[n];
                rect(b.x, b.y, b.w, b.h, 0.03, if number == this.city { "good" } else { "light" });
                let s = 0.0168;
                let x = mid - s * 11.0; let y = b.y + 0.022;
                rect(x - 0.008, y - 0.006, s * 22.0 + 0.016, s * 26.0 + 0.012, 0.02, "lawn");
                for m in mini[1] { plain_rect(x + m[1] * s, y + m[0] * s, m[2] * s + 0.0008, s + 0.0008, switch m[3] { "~" => "water", "^" => "hill", "t" => "leaves", _ => "road" }); }
                let ink = if number == this.city { "white2" } else { "ink" };
                text(mini[0], mid, b.y + 0.496, fits(mini[0], b.w - 0.04, 0.044), ink);
                let says = this.town_says(number);
                text(if says == () { if n < 3 { "New land" } else { "Land " + number } } else { content("ranks")[says[0]] + ", " + counted(short(says[1]), "goo") }, mid, b.y + 0.55, 0.034, ink);
            }
            _ => {}
        }
    }
    if this.sheet == "lands" { text("More lands, without end", 0.27, top + 1.425, 0.036, "ink"); }
    if this.sheet == "town" {
        let net = (this.income - this.upkeep).to_int();
        text_left(content("ranks")[this.star], 0.055, top + 0.115, 0.044, "violet");
        for i in 0..5 { sign("star", 0.5 + i * 0.06, top + 0.09, 0.05, 0.05, if i < this.star { "gold" } else { "line" }); }
        let lines = [["Goos", "" + this.people, this.people * 1.0 / max(this.goal_now().n, 1), "homes"], ["Joy", "" + this.cheer + " of 100", this.cheer / 100.0, "good"], ["Jobs", "" + this.jobs + " for " + this.people / 2, this.jobs / max(this.people / 2.0, 1.0), "works"], ["Power", "" + this.power[0] + " of " + this.power[1], this.power[0] / max(this.power[1] * 1.0, 1.0), "gold"], ["Water", "" + this.water[0] + " of " + this.water[1], this.water[0] / max(this.water[1] * 1.0, 1.0), "water"]];
        for n in 0..lines.len() {
            let y = top + 0.19 + n * 0.074;
            text_left(lines[n][0], 0.055, y, 0.042, "ink"); dent(0.23, y - 0.018, 0.42, 0.034, 0.017, "line");
            if lines[n][2] > 0.0 { rect(0.23, y - 0.018, max(0.42 * limit(lines[n][2], 0.0, 1.0), 0.034), 0.034, 0.017, lines[n][3]); }
            text_right(lines[n][1], 0.945, y, 0.038, "ink");
        }
        text_left("Coins a day", 0.055, top + 0.575, 0.042, "ink");
        text_right((if net >= 0 { "+" } else { "" }) + net, 0.945, top + 0.575, 0.048, if net >= 0 { "good" } else { "bad" });
    }
    if this.sheet == "lot" {
        let i = this.tap;
        let k = this.k[i];
        if is_lot(k) {
            let joy = this.joy[i];
            goo(#{ name: "tenant", x: 0.05, y: top + 0.105, size: 0.135, color: k + "s", mood: if this.out[i] == 1 { "asleep" } else if joy > 64.0 { "joy" } else if joy > 44.0 { "happy" } else if joy > 28.0 { "worried" } else { "sad" } });
            dent(0.21, top + 0.115, 0.5, 0.04, 0.02, "line"); rect(0.21, top + 0.115, max(0.5 * joy / 100.0, 0.04), 0.04, 0.02, if joy > 55.0 { "good" } else if joy > 35.0 { "gold" } else { "bad" });
            text_left("Joy " + joy.to_int(), 0.73, top + 0.137, 0.038, "ink");
            let lv = this.lv[i];
            let says = if this.why[i] != "" { content("reasons")[this.why[i]] } else if lv == 0 { if this.wants[["home", "shop", "work"].index_of(k)] > 0.1 { "Somebody will build here soon" } else { "Nobody needs this one yet" } } else if lv < this.most_level() { "Doing well, and may grow" } else { "As large as it can be for now" };
            if this.out[i] == 1 { says = "They moved out. " + says; }
            text_box(says, 0.21, top + 0.165, 0.74, 0.085, 0.041, if this.why[i] != "" { "bad" } else { "good" });
        } else if about(k) != () {
            thing_icon(k, 0.06, top + 0.11, 0.12);
            text_box(about(k).about, 0.21, top + 0.1, 0.74, 0.14, 0.041, "ink");
        }
    }
}

fn draw() {
    this.draw_scene();
    lift(0);
    if this.view != "" { this.draw_view(); } else { this.draw_places(); this.draw_bubbles(); }
    this.draw_top();
    if this.talking() { this.draw_talk(); return; }
    if this.away != () { this.draw_welcome("moss"); return; }
    if this.sheet == "" { this.draw_bar(); if this.tool == "" { this.draw_caller_button(0.872, 0.57); } this.draw_caller(); } else { this.draw_sheet(); }
}

/* ---- A demo ---- */
// A town that's well under way gets what it needs, then a new land is begun, and so on in turn. `auto` is how far it is

fn watch_start() {
    this.new_town(1);
    this.watch_set(0);
    // (Now and then a new land's beginning is shown)
    if random(3) == 0 { this.new_town(2 + random(3)); }
    this.told = content("tale").keys(); this.talk = [];
    this.auto = #{ city: this.city, begun: 0, turn: 0, left: 0, want: "" };
}
fn watch_at(i, up) { ["press", this.sx(i % this.cols + 0.5, i / this.cols + 0.5), this.sy(i % this.cols + 0.5, up, i / this.cols + 0.5)] }
fn next_press() {
    if this.asking() { return this.watch_answer(); }
    switch this.sheet {
        "build" => { let a = about(this.auto.want); this.auto.left = 1; return ["spot", if a.star > this.star || a.cost > this.coins || (a.one == true && this.count_of(this.auto.want) > 0) { "close" } else { "make " + this.auto.want }]; }
        "lot" => return ["spot", "close"],
        _ => {}
    }
    // (Somebody who comes to a new land in a demo has saved up for it)
    if this.auto.begun == 0 {
        this.auto.begun = 1;
        if this.star < 2 { this.star = 2; this.goal = 8; this.coins = 2500; }
        return ["wait", 1.6];
    }
    if this.tool != "" {
        this.auto.left -= 1;
        let to = if this.auto.left >= 0 { this.watch_place(this.tool) } else { () };
        if to != () { return if to.len() == 1 { this.watch_at(to[0], this.high_of(to[0])) } else { let a = this.watch_at(to[0], this.high_of(to[0])); let b = this.watch_at(to[1], this.high_of(to[1])); ["pull", a[1], a[2], b[1], b[2]] }; }
        return ["spot", if this.strokes.len() > 0 { "pay" } else { "drop" }];
    }
    for s in this.slimes { let at = this.watch_at(s.i, 0.3); if at[1] > 0.05 && at[1] < 0.85 && at[2] > 0.25 && at[2] < 1.25 { return at; } }
    if this.caller != () { return ["spot", "caller"]; }
    this.auto.turn += 1;
    // A new land begins with its streets
    let jobs = if this.city == 1 { ["zoom", "home", "park", "shop", "view", "road", "home", "work", "zoom", "park"] } else { ["road", "home", "road", "wheel", "shop", "home", "work", "zoom", "park"] };
    if this.auto.turn > jobs.len() { return "next"; }
    let job = jobs[this.auto.turn - 1];
    this.auto.want = job; this.auto.left = if job == "road" { 1 } else { 3 };
    if job != "view" { this.view = ""; }
    if job == "view" || job == "zoom" { return #{ act: ["spot", job], rest: 2.0 }; }
    ["spot", if tools().contains(job) { "tool " + job } else { "tool build" }]
}
// Squares to press for a tool: the one nearest to the middle of the view that's beside a road, or for a road, where it begins and ends
fn watch_place(tool) {
    let best = (); let least = 99.0; let plan = this.planned();
    for i in 0..this.k.len() {
        let c = i % this.cols; let r = i / this.cols;
        let x = this.sx(c + 0.5, r + 0.5); let y = this.sy(c + 0.5, 0.0, r + 0.5);
        if x < 0.06 || x > 0.85 || y < 0.3 || y > 1.2 { continue; }
        let far = abs(x - 0.45) + abs(y - 0.75);
        if far >= least { continue; }
        if tool == "road" {
            if !is_road(this.k[i]) { continue; }
            for d in [[1, 0], [0, 1], [-1, 0], [0, -1]] {
                let end = i + (d[1] * this.cols + d[0]) * 5; let side = if d[0] == 0 { 1 } else { this.cols };
                let at = this.watch_at(end, 0.0);
                let free = at[1] > 0.08 && at[1] < 0.84 && at[2] > 0.31 && at[2] < 1.15;
                for n in 1..6 {
                    let a = c + d[0] * n; let b = r + d[1] * n;
                    if !free || a < 1 || b < 1 || a >= this.cols - 1 || b >= this.rows - 1 { free = false; break; }
                    let j = b * this.cols + a;
                    // (A street isn't laid beside another)
                    if this.land[j] == "~" || this.cannot("road", j) != "" || (n > 1 && (is_road(this.k[j - side]) || is_road(this.k[j + side]))) { free = false; }
                }
                if free { best = [i, end]; least = far; break; }
            }
            continue;
        }
        if this.k[i] != "" || plan.contains(i) || this.cannot(tool, i) != "" { continue; }
        let near = tool == "wheel" || tool == "pump";
        for j in [i - 1, i + 1, i - this.cols, i + this.cols] { if j >= 0 && j < this.k.len() && is_road(this.k[j]) { near = true; } }
        if near { best = [i]; least = far; }
    }
    best
}
