// Goo Keep. Lairs are in `content.lairs`: `rows` is the map (# hard rock, e soft rock, g shinies in the rock, x a hidden chest,
// c crystals, w water, . floor, D a door that heroes come in by, b the back burrow that goos move in by, h the treasure heap,
// T the big chair, and Z somebody asleep), `visits` who comes in turn (a letter for each hero), and `goals` what to do.
// `b` is the lair now: `land` the map, `open` where one can walk, `room` a letter for each square with a room on it, `all`
// everybody in it (nubs dig, goos live there, and heroes visit), `traps`, and `marks`, the rock to be dug.
// Each of them thinks a few times a second, and moves in between. After the last lair, `make` lays out more.

fn start(puzzle) {
    let game = #{ phase: "play", lair: 1, reached: 1, stars: [], talk: [], said: 0, told: [], quiet: 0.0, wait: 0.0, b: (), cx: 0.0, cz: 0.0, tool: "", tray: "", press: (), painted: "", held: 0, still: false, quick: false, cur: (), note: "", note_time: 0.0, loud: (), mini: [], won_stars: 0, missed: "", before: "play" };
    game.begin(1);
    game
}
fn theme() { #{ button: "button", panel: "panel" } }

/* ---- Who's who ---- */

// Goos: how big they are, how fast, how well they scare, and how much bopping they take
fn stats(kind) {
    switch kind {
        "nub" => #{ size: 0.52, pace: 2.7, scare: 0, grit: 10 },
        "grumbler" => #{ size: 0.72, pace: 1.9, scare: 7, grit: 34 },
        "snicker" => #{ size: 0.58, pace: 2.6, scare: 6, grit: 18 },
        "lump" => #{ size: 0.96, pace: 1.3, scare: 14, grit: 70 },
        "fidget" => #{ size: 0.62, pace: 2.2, scare: 4, grit: 20 },
        "tut" => #{ size: 0.66, pace: 1.7, scare: 5, grit: 20 },
        _ => #{ size: 0.68, pace: 1.5, scare: 6, grit: 28 }
    }
}
fn kinds() { ["grumbler", "snicker", "fidget", "mope", "tut", "lump"] }
fn title(kind) { switch kind { "grumbler" => "Grumbler", "snicker" => "Snicker", "lump" => "Lump", "fidget" => "Fidget", "tut" => "Tut", "mope" => "Mope", _ => "Nub" } }
fn likes(kind) { switch kind { "grumbler" => "A nest, and that's all", "snicker" => "2 traps to giggle at", "fidget" => "3 squares of Workshop", "mope" => "3 squares of Grumbling Room", "tut" => "3 squares of Library", _ => "4 of Snack Hall, and 150 shinies" } }
fn does(kind) { switch kind { "grumbler" => "Shouts at heroes", "snicker" => "Gets there first", "fidget" => "Resets traps", "mope" => "So sad that heroes slow down", "tut" => "Makes traps better", _ => "Slow, but scary" } }
fn rival(kind) { switch kind { "fidget" => "tut", "tut" => "fidget", "lump" => "snicker", "snicker" => "lump", _ => "" } }
fn color_of(kind) { switch kind { "nub" => "nub", _ => kind } }
fn eyes_of(kind) { switch kind { "snicker" => "one", "nub" | "tut" | "mope" => "round", _ => "slits" } }
fn wears_of(kind) { switch kind { "nub" => ["helmet", "pickaxe"], "grumbler" => ["horns"], "snicker" => ["bat_wings"], "lump" => ["horns", "bow_tie"], "fidget" => ["antennae", "scarf"], "tut" => ["glasses"], _ => ["beanie"] } }

fn hero_stats(k) {
    switch k {
        "s" => #{ name: "squire", pluck: 38, pace: 1.7, size: 0.7, bop: 7, loot: 25, pays: 14 },
        "t" => #{ name: "scout", pluck: 46, pace: 2.3, size: 0.62, bop: 6, loot: 25, pays: 18 },
        "k" => #{ name: "knight", pluck: 105, pace: 1.25, size: 0.84, bop: 12, loot: 45, pays: 30 },
        "w" => #{ name: "wizard", pluck: 70, pace: 1.5, size: 0.7, bop: 8, loot: 40, pays: 26 },
        "b" => #{ name: "bard", pluck: 58, pace: 1.6, size: 0.68, bop: 5, loot: 25, pays: 22 },
        "d" => #{ name: "digger", pluck: 66, pace: 1.6, size: 0.7, bop: 9, loot: 35, pays: 24 },
        _ => #{ name: "baron", pluck: 270, pace: 1.15, size: 0.98, bop: 14, loot: 90, pays: 90 }
    }
}
fn hero_color(k) { switch k { "s" => "squire", "t" => "scout", "k" => "knight", "w" => "wizard", "b" => "bard", "d" => "digger", _ => "baron" } }
fn hero_wears(k) { switch k { "s" => ["helmet", "sword"], "t" => ["scarf", "cape"], "k" => ["helmet", "shield", "cape"], "w" => ["wizard_hat", "wand"], "b" => ["top_hat", "flower"], "d" => ["helmet", "pickaxe"], _ => ["crown", "cape", "sword"] } }
fn hero_kind(k) { switch k { "s" => "Squire", "t" => "Scout", "k" => "Knight", "w" => "Wizard", "b" => "Bard", "d" => "Digger", _ => "Baron" } }

/* ---- Rooms and traps ---- */

fn rooms() { ["n", "s", "g", "w", "l", "h"] }
fn room_name(k) { switch k { "n" => "Nest", "s" => "Snack Hall", "g" => "Grumbling Room", "w" => "Workshop", "l" => "Library", "h" => "Treasure Heap", _ => "" } }
fn room_short(k) { switch k { "n" => "Nest", "s" => "Snacks", "g" => "Grumbles", "w" => "Workshop", "l" => "Library", _ => "Heap" } }
fn room_says(k) { switch k { "n" => "Each square is a bed for one goo", "s" => "Snacks grow here, for hungry goos", "g" => "Goos cheer up by grumbling, and learn to scare", "w" => "Fidgets reset your traps from here", "l" => "Tuts read, and all traps work better", _ => "Each square holds 60 more shinies" } }
fn room_price(k) { switch k { "n" => 8, "s" => 10, "g" => 10, "w" => 14, "l" => 16, _ => 8 } }
fn trap_name(k) { switch k { "slime" => "Slime Floor", "tickle" => "Tickler", "spring" => "Spring", "gust" => "Gust", _ => "Fake Chest" } }
fn trap_says(k) { switch k { "slime" => "Heroes slip. Scouts hop over it", "tickle" => "A feather. Armor keeps it out", "spring" => "Throws a hero back up the hall", "gust" => "Blows everyone near back to the door", _ => "Pie in the face. Wizards aren't fooled" } }
fn trap_price(k) { switch k { "slime" => 15, "spring" => 25, "tickle" => 30, "gust" => 45, _ => 50 } }
fn trap_rest(k) { switch k { "slime" => 7.0, "spring" => 10.0, "tickle" => 11.0, "gust" => 17.0, _ => 19.0 } }
// (Each one costs a little more than the last)
fn price_of(k) { (trap_price(k) * (1.0 + this.b.traps.len() * 0.12)).round().to_int() }

/* ---- A lair begins ---- */

fn lairs() { content("lairs") }
fn begin(n) {
    let m = make_level(n);
    let cols = m.rows[0].len();
    let open = []; let room = []; let land = [];
    let doors = []; let burrow = (); let chair = (); let snorer = ();
    for r in 0..m.rows.len() {
        let o = ""; let q = ""; let l = "";
        for c in 0..cols {
            let ch = m.rows[r][c];
            let on = ch == '.' || ch == 'D' || ch == 'b' || ch == 'h';
            o += if on { '.' } else { '#' }; q += if ch == 'h' { 'h' } else { '.' }; l += if ch == 'h' { '.' } else { ch };
            if ch == 'D' { doors.push([r, c]); }
            if ch == 'b' { burrow = [r, c]; }
            if ch == 'T' { chair = [r, c]; }
            if ch == 'Z' && snorer == () { snorer = [r, c]; }
        }
        open.push(o); room.push(q); land.push(l);
    }
    this.lair = n; this.phase = "play"; this.wait = 0.0;
    this.tool = ""; this.tray = ""; this.press = (); this.held = 0; this.still = false; this.cur = (); this.loud = (); this.note = ""; this.note_time = 0.0;
    this.b = #{ m: m, land: land, open: open, room: room, near: [], look: [], all: [], traps: [], marks: [], torches: [], lamps: [], doors: doors, burrow: burrow, chair: chair, snorer: snorer, noise: 0.0, awake: 0.0,
        coins: m.coins, snacks: 4.0, wit: 0.0, smart: 0, count: #{ n: 0, s: 0, g: 0, w: 0, l: 0, h: 0 }, next_id: 1, time: 0.0, soon: 0.0, second: 0.0, come: 2.0, next: m.first, visit: 0, here: 0,
        goal: 0, goal_at: 0.0, dug: 0, home: 0, robbed: 0, cocky: 0, sent: 0, boss: 0, woke: 0, found: false, mood: 70.0, quakes: 0.0, tip: 0.0 };
    this.recount();
    for i in 0..m.nubs { let at = places_near(open, chair[1] + 0.5, chair[0] + 1.6, m.nubs, 0.7); this.add("nub", "nub", at[i][0], at[i][1]); }
    this.survey(); this.light_up(); this.make_mini();
    this.go_to(chair[1] + 0.5, chair[0] + 0.5);
    this.tell("lair" + if n > lairs().len() { "more" } else { "" + n });
}
fn add(who, kind, x, z) {
    let id = this.b.next_id; this.b.next_id += 1;
    let t = #{ id: id, who: who, kind: kind, x: x, z: z, turn: 0.0, to: (), near: 0.25, held_up: 0.0, thin: who == "hero", does: "", till: 0.0, next: this.b.time + id * 0.07, struck: -9.0, says: "", says_till: 0.0, foe: 0 };
    let s = if who == "hero" { hero_stats(kind) } else { stats(kind) };
    t.size = s.size; t.pace = s.pace;
    if who == "nub" { t.at = (); t.much = 0.0; }
    if who == "goo" { t.food = 75.0; t.rest = 85.0; t.mood = 65.0; t.grit = s.grit * 1.0; t.lv = 0.0; t.quick = 0.0; t.pokes = 0.0; t.rowed = -30.0; let n = 0; for g in this.b.all { if g.who == "goo" && g.kind == kind { n += 1; } } t.name = content("names")[kind][n % 4]; }
    if who == "hero" { t.pluck = s.pluck * max(this.b.m.brave * (1.0 - this.b.cocky * 0.16), 0.5); t.most = t.pluck; t.loot = 0; t.sq = -1; t.stop = 0.0; t.trick = ""; t.fly = (); t.way = (); t.fooled = 0; t.slow = 0.0; t.said = false; }
    this.b.all.push(t);
    id
}
fn find(id) { this.b.all.place_of("id", id) }

/* ---- The ground ---- */

fn inside(r, c) { r >= 0 && c >= 0 && r < this.b.land.len() && c < this.b.land[0].len() }
fn is_open(r, c) { this.inside(r, c) && this.b.open[r][c] == '.' }
fn is_soft(r, c) { if !this.inside(r, c) { return false; } let ch = this.b.land[r][c]; ch == 'e' || ch == 'g' || ch == 'x' }
fn changed_at(r, c) { for dr in -1..2 { for dc in -1..2 { let i = limit(r + dr, 0, this.b.land.len() - 1) / 8 * 10 + limit(c + dc, 0, this.b.land[0].len() - 1) / 8; while this.b.look.len() <= i { this.b.look.push(0); } if dr * dc == 0 { this.b.look[i] += 1; } } } }

// How many steps every open square is from the chair, or -1, so nobody is sent where there's no way
fn survey() {
    let near = [];
    for row in this.b.open { let line = []; line.pad(row.len(), -1); near.push(line); }
    let open = this.b.open;
    let todo = [[this.b.chair[0] + 1, this.b.chair[1]]];
    near[this.b.chair[0] + 1][this.b.chair[1]] = 0;
    let i = 0;
    let rows = open.len(); let cols = open[0].len();
    while i < todo.len() {
        let r = todo[i][0]; let c = todo[i][1]; let d = near[r][c] + 1; i += 1;
        if r > 0 && open[r - 1][c] == '.' && near[r - 1][c] < 0 { near[r - 1][c] = d; todo.push([r - 1, c]); }
        if r + 1 < rows && open[r + 1][c] == '.' && near[r + 1][c] < 0 { near[r + 1][c] = d; todo.push([r + 1, c]); }
        if c > 0 && open[r][c - 1] == '.' && near[r][c - 1] < 0 { near[r][c - 1] = d; todo.push([r, c - 1]); }
        if c + 1 < cols && open[r][c + 1] == '.' && near[r][c + 1] < 0 { near[r][c + 1] = d; todo.push([r, c + 1]); }
    }
    this.b.near = near;
}
fn steps(r, c) { if this.inside(r, c) { this.b.near[r][c] } else { -1 } }

fn open_square(r, c, by_you) {
    let ch = this.b.land[r][c];
    this.b.land[r][c] = '.'; this.b.open[r][c] = '.';
    this.changed_at(r, c);
    this.b.torches = this.b.torches.filter(|t| !(t[0] == r + 1 && t[1] == c));
    this.survey(); this.light_up(); this.make_mini();
    let s = this.seen_at(c + 0.5, 0.6, r + 0.5);
    if s != () { burst(s.x, s.y, if ch == 'e' { "crumb" } else { "gold" }, 9); }
    if !by_you { return; }
    this.b.dug += 1;
    this.noise(r, c, 9.0);
    if ch == 'g' { this.earn(20, c + 0.5, r + 0.5); }
    if ch == 'x' { this.b.found = true; this.earn(60, c + 0.5, r + 0.5); this.say_so("A lost chest! " + content("chests")[this.lair % content("chests").len()]); sound("win"); }
    else { sound("dug"); }
}
fn room_for_coins() { 120 + this.b.count.h * 60 }
fn earn(n, x, z) {
    let left = max(this.room_for_coins() - this.b.coins, 0);
    if left <= 0 { this.warn("The heap is full. Make it bigger!"); return; }
    let got = min(n, left);
    this.b.coins += got;
    if x != () { this.words_at("+" + got, x, 1.0, z, "gold"); sound("coin"); }
}
// (A warning that isn't said again and again)
fn warn(words) { if this.b.time < this.b.tip { return; } this.b.tip = this.b.time + 14.0; this.say_so(words); }
fn words_at(words, x, y, z, color) { let s = this.seen_at(x, y, z); if s != () && s.y > 0.2 && s.y < 1.3 { rise(words, limit(s.x, 0.12, 0.88), s.y, 0.05, color); } }

fn recount() {
    let all = #{ n: 0, s: 0, g: 0, w: 0, l: 0, h: 0 };
    for row in this.b.room { for ch in row { if ch != '.' { all["" + ch] += 1; } } }
    this.b.count = all;
}
// Torches hang on walls that face you, never close together. The rest shines by itself
fn light_up() {
    let open = this.b.open; let land = this.b.land; let room = this.b.room;
    let lamps = [];
    let torches = this.b.torches; let rooms = [];
    for r in 1..open.len() { for c in 0..open[0].len() {
        let ch = land[r][c];
        if ch == 'c' { if (r + c) % 2 == 0 { lamps.push([c + 0.5, r + 0.5, 3.4, if (r * 3 + c) % 4 < 2 { "crystal" } else { "crystal2" }]); } continue; }
        if open[r][c] != '.' { continue; }
        if ch == 'D' { lamps.push([c + 0.5, r + 0.6, 5.5, "daylight"]); continue; }
        if ch == 'b' { lamps.push([c + 0.5, r + 0.5, 2.6, "burrow"]); continue; }
        let k = room[r][c];
        if k != '.' { let alone = true; for l in rooms { let far = (l[0] - c).abs() + (l[1] - r).abs(); if far < (if l[2] == k { 4 } else { 2 }) { alone = false; break; } } if alone { rooms.push([c, r, k]); lamps.push([c + 0.5, r + 0.5, if k == 'h' { 2.0 } else { 2.7 }, "lamp " + k]); } }
        if open[r - 1][c] == '.' || land[r - 1][c] == 'w' || land[r - 1][c] == 'c' || land[r - 1][c] == 'T' { continue; }
        let free = true;
        for t in torches { if (t[0] - r).abs() + (t[1] - c).abs() < 4 { free = false; break; } }
        if free { torches.push([r, c]); }
    } }
    for t in torches { lamps.push([t[1] + 0.5, t[0] + 0.1, 5.2, "torch"]); }
    lamps.push([this.b.chair[1] + 0.5, this.b.chair[0] + 0.9, 4.6, "chairlight"]);
    if lamps.len() > 118 { lamps = lamps.extract(lamps.len() - 118, 118); }
    this.b.torches = torches; this.b.lamps = lamps;
}

/* ---- What you do ---- */

fn mark(r, c, on) {
    if !this.is_soft(r, c) { return false; }
    let i = -1;
    for k in 0..this.b.marks.len() { if this.b.marks[k][0] == r && this.b.marks[k][1] == c { i = k; break; } }
    if i >= 0 { if on { return false; } this.b.marks.remove(i); sound("tap"); return true; }
    if this.b.marks.len() >= 60 { this.warn("That's plenty to dig for now"); return false; }
    this.b.marks.push([r, c, 0]);
    sound("mark");
    true
}
fn is_marked(r, c) { for m in this.b.marks { if m[0] == r && m[1] == c { return true; } } false }
fn pay(n) { if this.b.coins < n { sound("no"); this.say_so("You need " + (n - this.b.coins) + if n - this.b.coins == 1 { " more shiny" } else { " more shinies" }); return false; } this.b.coins -= n; true }

fn lay_room(r, c, k) {
    if !this.is_open(r, c) { if this.is_soft(r, c) { this.warn("Dig there first"); } return false; }
    let ch = this.b.land[r][c];
    if ch != '.' || this.trap_on(r, c) >= 0 { return false; }
    let was = "" + this.b.room[r][c];
    if k == "x" { if was == "." || (was == "h" && this.b.count.h <= 2) { return false; } this.b.coins = min(this.b.coins + room_price(was) / 2, this.room_for_coins()); this.b.room[r][c] = '.'; }
    else { if was != "." { return false; } if !this.pay(room_price(k)) { return false; } this.b.room[r][c] = k[0]; }
    this.recount(); this.changed_at(r, c); this.light_up(); this.make_mini();
    let s = this.seen_at(c + 0.5, 0.3, r + 0.5); if s != () { burst(s.x, s.y, "lamp " + if k == "x" { was } else { k }, 8); }
    sound("build");
    if k == "n" && this.b.count.n <= 2 { this.b.come = min(this.b.come, 1.2); }
    true
}
fn trap_on(r, c) { let traps = this.b.traps; for i in 0..traps.len() { if traps[i].r == r && traps[i].c == c { return i; } } -1 }
fn lay_trap(r, c, k) {
    if !this.is_open(r, c) || this.b.land[r][c] != '.' || this.b.room[r][c] != '.' { this.say_so("Traps go on bare floor"); sound("no"); return false; }
    if this.trap_on(r, c) >= 0 { return false; }
    for d in this.b.doors { if distance(d[0], d[1], r, c) < 2.5 { this.say_so("Too close to the door. They'd see it!"); sound("no"); return false; } }
    for t in this.b.traps { if (t.r - r).abs() + (t.c - c).abs() < 2 { this.say_so("Traps need a bare square between them"); sound("no"); return false; } }
    if this.b.traps.len() >= 14 { this.say_so("That's all the traps a lair can take"); sound("no"); return false; }
    if !this.pay(this.price_of(k)) { return false; }
    this.b.traps.push(#{ r: r, c: c, kind: k, rest: 0.0, hit: -9.0 });
    let s = this.seen_at(c + 0.5, 0.2, r + 0.5); if s != () { burst(s.x, s.y, "trap " + k, 10); }
    sound("build");
    true
}

// A goo is lifted by its scruff, and put down anywhere there's floor
fn lift_goo(i) { let t = this.b.all[i]; this.held = t.id; this.b.all[i].does = "held"; this.b.all[i].to = (); this.b.all[i].thin = true; this.b.all[i].says_till = 0.0; this.tool = ""; this.tray = ""; sound("lift"); this.mutter(i, "held"); }
fn put_down(x, z) {
    let i = this.find(this.held);
    if i < 0 { this.held = 0; return false; }
    let r = z.floor().to_int(); let c = x.floor().to_int();
    if !this.is_open(r, c) || this.steps(r, c) < 0 { this.say_so("Put them down on the floor"); sound("no"); return false; }
    this.b.all[i].x = c + 0.5; this.b.all[i].z = r + 0.5; this.b.all[i].thin = false; this.b.all[i].does = ""; this.b.all[i].next = this.b.time + 0.3; this.b.all[i].till = 0.0;
    // Dropped in a room, it does what the room is for
    let k = this.b.room[r][c]; let t = this.b.all[i];
    let what = switch k { 'n' => "sleep", 's' => "eat", 'g' => "grumble", 'w' => if t.kind == "fidget" { "work" } else { "" }, 'l' => if t.kind == "tut" { "work" } else { "" }, _ => "" };
    if what == "eat" && this.b.snacks < 1.0 { what = ""; }
    if what != "" { this.b.all[i].does = what; this.b.all[i].till = this.b.time + if what == "sleep" { 9.0 } else if what == "eat" { 3.0 } else { 12.0 }; if what == "eat" { this.b.snacks -= 1.0; } }
    this.held = 0; sound("drop");
    true
}
fn put_back() { let i = this.find(this.held); if i >= 0 { this.b.all[i].thin = false; this.b.all[i].does = ""; this.b.all[i].next = this.b.time + 0.5; } this.held = 0; }
fn poke(i) {
    let t = this.b.all[i];
    sound("poke");
    this.b.all[i].pokes += 1.0; this.b.all[i].struck = this.b.time;
    if t.does == "sulk" { this.mutter(i, "sulk"); return; }
    if t.pokes >= 2.0 { this.b.all[i].does = "sulk"; this.b.all[i].till = this.b.time + 14.0; this.b.all[i].mood = max(t.mood - 18.0, 0.0); this.b.all[i].to = (); this.b.all[i].quick = 0.0; this.mutter(i, "sulk"); return; }
    this.b.all[i].quick = this.b.time + 20.0; this.b.all[i].mood = max(t.mood - 3.0, 0.0);
    this.mutter(i, "poke");
}
fn mutter(i, about) { let all = content("mutters")[about]; if all == () { return; } this.b.all[i].says = all[random(all.len())]; this.b.all[i].says_till = this.b.time + 2.8; }

fn ring_bell() {
    if this.b.here > 0 { for t in this.b.all { if t.who == "hero" { this.go_to(t.x, t.z); break; } } sound("tap"); this.say_so("There they are!"); return; }
    if this.b.next <= 6.0 { return; }
    this.b.next = 5.0; sound("bell"); this.say_so("Dinner bell! Somebody's coming");
}

/* ---- Goals ---- */

fn goal_now() { let all = this.b.m.goals; if this.b.goal < all.len() { all[this.b.goal] } else { () } }
fn along(g) {
    let b = this.b;
    let have = switch g.kind {
        "dig" => b.dug, "room" => b.count[g.what], "coins" => b.coins, "home" => b.home, "boss" => b.boss, "woke" => b.woke, "smart" => b.smart,
        "traps" => { let n = 0; for t in b.traps { if g.what == () || t.kind == g.what { n += 1; } } n }
        "goos" => { let n = 0; for t in b.all { if t.who == "goo" && t.does != "arrive" && (g.what == () || t.kind == g.what) { n += 1; } } n }
        "kinds" => { let seen = []; for t in b.all { if t.who == "goo" && !seen.contains(t.kind) { seen.push(t.kind); } } seen.len() }
        _ => 0
    };
    [min(have, g.n), g.n]
}
fn check_goal() {
    let g = this.goal_now();
    if g == () || this.b.time - this.b.goal_at < 0.6 { return; }
    let a = this.along(g);
    if a[0] < a[1] { return; }
    this.b.goal += 1; this.b.goal_at = this.b.time;
    if this.goal_now() != () { sound("goal"); this.tell("lair" + this.lair + " goal" + this.b.goal); if this.b.goal == this.b.m.after { this.b.next = max(this.b.next, 22.0); } return; }
    this.win();
}
fn win() {
    let robbed = this.b.robbed <= this.b.m.spare; let glad = this.b.mood >= 58.0;
    this.won_stars = 1 + (if robbed { 1 } else { 0 }) + (if glad { 1 } else { 0 });
    this.missed = if this.won_stars == 3 { "Nothing missed, nothing robbed" } else if !robbed { "Heroes took treasure " + counted(this.b.robbed, "time") + ". " + (if this.b.m.spare == 0 { "None" } else { "" + this.b.m.spare }) + " is best" } else { "Goos in better moods earn a star" };
    while this.stars.len() < this.lair { this.stars.push(0); }
    this.stars[this.lair - 1] = max(this.stars[this.lair - 1], this.won_stars);
    this.reached = max(this.reached, this.lair + 1);
    this.phase = "won"; this.wait = 1.0; this.tool = ""; this.tray = ""; this.put_back(); this.cur = ();
    sound("win"); fireworks(["gold", "grumbler", "torch"], 0.5);
    this.tell("done" + this.lair);
}

/* ---- Time ---- */

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.press != () && fingers().len() == 0 { this.press = (); }
    if this.talk_frame(seconds) { return true; }
    if this.wait > 0.0 { this.wait -= seconds; }
    this.note_frame(seconds);
    if this.phase == "map" { return true; }
    this.move_view(seconds);
    if this.phase == "won" || this.still { return true; }
    if this.loud != () { this.loud.age += seconds; if this.loud.age > 4.6 { this.loud = (); } }
    this.pass(seconds);
    if this.quick && this.phase == "play" && !this.talking() { this.pass(seconds); }
    true
}
fn pass(seconds) {
    seconds = min(seconds, 0.1);
    this.b.time += seconds;
    let now = this.b.time;
    this.b.all.walk(this.b.open, seconds);
    for i in 0..this.b.all.len() {
        if i >= this.b.all.len() { break; }
        let t = this.b.all[i];
        if t.who == "hero" { this.hero_moves(i, t, seconds); if i < this.b.all.len() && this.b.all[i].id == t.id && now >= t.next { this.b.all[i].next = now + 0.25; this.hero_thinks(i); } continue; }
        if now < t.next { continue; }
        this.b.all[i].next = now + if t.who == "nub" { 0.2 } else { 0.4 };
        if t.who == "nub" { this.nub_thinks(i, t); } else { this.goo_thinks(i, t); }
    }
    if this.b.awake > 0.0 { this.b.awake -= seconds; }
    this.b.soon += seconds;
    if this.b.soon < 0.5 { return; }
    let since = this.b.soon; this.b.soon = 0.0;
    this.each_moment(since);
}
fn each_moment(since) {
    // Snacks grow, traps get ready, and the King sends a little pocket money to whoever has none
    this.b.snacks = min(this.b.snacks + this.b.count.s * since / 11.0, this.b.count.s * 2.0 + 2.0);
    this.b.noise = max(this.b.noise - since * 3.0, 0.0);
    this.b.second += since;
    if this.b.second >= 3.0 { this.b.second = 0.0; if this.b.coins < 100 { this.b.coins += if this.b.coins < 50 { 2 } else { 1 }; } }
    let help = 1.0; let mood = 0.0; let goos = 0;
    for t in this.b.all { if t.who == "goo" { goos += 1; mood += t.mood; if t.kind == "fidget" && t.does == "work" { help += if t.quick > this.b.time { 1.9 } else { 1.2 }; } if t.kind == "tut" && t.does == "work" && this.b.smart < 5 { this.b.wit += since * if t.quick > this.b.time { 1.6 } else { 1.0 }; } } }
    if goos > 0 { this.b.mood = mood / goos; }
    for i in 0..this.b.traps.len() { let t = this.b.traps[i]; if t.rest > 0.0 { this.b.traps[i].rest = max(t.rest - since * help, 0.0); } }
    if this.b.wit >= 25.0 + this.b.smart * 15.0 && this.b.smart < 5 { this.b.wit = 0.0; this.b.smart += 1; this.say_so(content("ideas")[(this.b.smart - 1) % content("ideas").len()]); sound("goal"); }
    this.arrivals(since, goos);
    this.visits(since);
    this.check_goal();
}

/* ---- Goos move in ---- */

fn count_kind(kind) { let n = 0; for t in this.b.all { if t.who == "goo" && t.kind == kind { n += 1; } } n }
fn pleased(kind) {
    let c = this.b.count;
    switch kind { "grumbler" => c.n >= 1, "snicker" => this.b.traps.len() >= 2, "fidget" => c.w >= 3, "mope" => c.g >= 3, "tut" => c.l >= 3, _ => c.s >= 4 && this.b.coins >= 150 }
}
fn asked_for() {
    let g = this.goal_now(); if g == () { return []; }
    if g.kind == "goos" && g.what != () { return if this.count_kind(g.what) < g.n { [g.what] } else { [] }; }
    if g.kind == "smart" { return if this.count_kind("tut") == 0 { ["tut"] } else { [] }; }
    if g.kind != "kinds" { return []; }
    let none = []; for k in this.b.m.kinds { if this.count_kind(k) == 0 { none.push(k); } } none
}
fn arrivals(since, goos) {
    this.b.come -= since;
    if this.b.come > 0.0 { return; }
    this.b.come = 9.0;
    // Whoever the goal asks for comes first, and always has a place, however full the lair is
    let asked = []; for k in this.asked_for() { if this.pleased(k) { asked.push(k); } }
    if goos >= this.b.m.most && asked.len() == 0 { return; }
    if goos >= this.b.count.n { let left = asked.len() > 0; if !left && goos > 0 { for k in this.b.m.kinds { if this.count_kind(k) == 0 && this.pleased(k) { left = true; break; } } } if left && this.b.time > 40.0 { this.warn("Somebody would move in, but there's no bed"); } return; }
    let best = ""; let least = 99;
    if asked.len() > 0 { best = asked[0]; }
    else { for k in this.b.m.kinds { let n = this.count_kind(k); if n < (if k == "grumbler" { 4 } else { 3 }) && n < least && this.pleased(k) { least = n; best = k; } } }
    if best == "" { return; }
    let id = this.add("goo", best, this.b.burrow[1] + 0.5, this.b.burrow[0] + 0.5);
    let i = this.find(id);
    this.b.all[i].does = "arrive"; this.b.all[i].till = this.b.time + 1.6;
    this.mutter(i, "arrive"); sound("hello");
    this.say_so((if best == "grumbler" { "A " } else if best == "snicker" || best == "fidget" || best == "mope" || best == "tut" || best == "lump" { "A " } else { "" }) + title(best) + " named " + this.b.all[i].name + " moves in");
}

/* ---- Nubs dig ---- */

fn beside(r, c) {
    let best = (); let least = 9999;
    for d in [[1, 0], [0, -1], [0, 1], [-1, 0]] { let s = this.steps(r + d[0], c + d[1]); if s >= 0 && s < least { least = s; best = [r + d[0], c + d[1]]; } }
    best
}
fn nub_thinks(i, t) {
    if t.does == "dig" {
        let r = t.at[0]; let c = t.at[1];
        if !this.is_soft(r, c) || !this.is_marked(r, c) { this.b.all[i].does = ""; this.b.all[i].to = (); return; }
        if distance(t.x, t.z, c + 0.5, r + 0.5) > 1.38 { if t.to == () { let by = this.beside(r, c); if by == () { this.b.all[i].does = ""; } else { this.b.all[i].to = [by[1] + 0.5, by[0] + 0.5]; } } return; }
        this.b.all[i].to = ();
        this.b.all[i].turn = atan(c + 0.5 - t.x, r + 0.5 - t.z) * 57.3;
        this.b.all[i].much += 0.2;
        this.b.all[i].struck = this.b.time;
        if t.much < (if this.b.land[r][c] == 'e' { 1.0 } else { 1.6 }) { if random(3) == 0 { let s = this.seen_at(c + 0.5, 0.8, r + 0.5); if s != () { burst(s.x, s.y, "crumb", 3); } } return; }
        this.open_square(r, c, true);
        this.b.marks = this.b.marks.filter(|m| !(m[0] == r && m[1] == c));
        this.b.all[i].does = "";
        return;
    }
    // The closest marked square that nobody else is on
    let best = -1; let least = 9999.0; let marks = this.b.marks;
    for k in 0..marks.len() {
        let m = marks[k];
        let d = distance(t.x, t.z, m[1] + 0.5, m[0] + 0.5);
        if d >= least { continue; }
        if this.beside(m[0], m[1]) == () { continue; }
        let taken = false;
        for o in this.b.all { if o.who == "nub" && o.id != t.id && o.does == "dig" && o.at[0] == m[0] && o.at[1] == m[1] { taken = true; break; } }
        if taken { continue; }
        least = d; best = k;
    }
    if best >= 0 {
        let m = marks[best]; let by = this.beside(m[0], m[1]);
        this.b.all[i].does = "dig"; this.b.all[i].at = [m[0], m[1]]; this.b.all[i].much = 0.0; this.b.all[i].near = 0.3; this.b.all[i].to = [by[1] + 0.5, by[0] + 0.5];
    } else if t.to == () && random(12) == 0 { let at = places_near(this.b.open, this.b.chair[1] + 0.5, this.b.chair[0] + 2.0, 9, 0.9); if at.len() > 0 { this.b.all[i].to = at[random(at.len())]; } }
}

/* ---- Goos have needs, moods, and quarrels ---- */

// A square of a room to go to, one after another so they spread out
fn room_square(k, id) {
    let all = []; let ch = k[0]; let room = this.b.room;
    for r in 0..room.len() { if !room[r].contains(ch) { continue; } for c in 0..room[r].len() { if room[r][c] == ch && this.b.near[r][c] >= 0 { all.push([c + 0.5, r + 0.5]); } } }
    if all.len() == 0 { () } else { all[id * 7 % all.len()] }
}
fn send(i, does, k, how_long) {
    let to = this.room_square(k, this.b.all[i].id + if does == "sleep" { 0 } else { random(6) });
    if to == () { return false; }
    this.b.all[i].does = does; this.b.all[i].to = to; this.b.all[i].near = 0.3; this.b.all[i].till = -how_long;
    true
}
fn pace_now(t) { stats(t.kind).pace * (if t.quick > this.b.time { 1.55 } else { 1.0 }) * if t.mood < 25.0 { 0.7 } else { 1.0 } }
fn goo_thinks(i, t) {
    let now = this.b.time;
    let since = 0.4;
    if t.does == "held" { return; }
    let kind = t.kind;
    this.b.all[i].food = max(t.food - since * (if kind == "lump" { 1.5 } else { 0.9 }), 0.0);
    this.b.all[i].rest = max(t.rest - since * 0.62, 0.0);
    this.b.all[i].pokes = max(t.pokes - since / 14.0, 0.0);
    this.b.all[i].pace = this.pace_now(t);
    // Its mood goes to what its life here is like
    let fav = switch kind { "snicker" => this.b.traps.len() >= 3, "lump" => this.b.count.h >= 6, "fidget" => this.b.count.w >= 4, "tut" => this.b.count.l >= 4, _ => this.b.count.g >= 3 };
    let want = 52.0 + (if fav { 18.0 } else { 0.0 }) + (if t.food < 25.0 { -34.0 } else { 6.0 }) + (if t.rest < 18.0 { -22.0 } else { 4.0 });
    if t.mood < want { this.b.all[i].mood = min(t.mood + since * 0.9, want); } else { this.b.all[i].mood = max(t.mood - since * 0.9, want); }
    if t.does == "dizzy" || t.does == "sulk" || t.does == "quarrel" || t.does == "arrive" {
        if now < t.till { return; }
        if t.does == "dizzy" { this.b.all[i].grit = stats(kind).grit * 1.0; }
        this.b.all[i].does = ""; t.does = "";
    }
    // Heroes first. Tuts and those who are fed up only bother with ones that come close
    if this.b.here > 0 {
        let far = if kind == "tut" || kind == "fidget" || t.mood < 20.0 { 4.0 } else { 13.0 };
        let foe = -1;
        for k in 0..this.b.all.len() { let h = this.b.all[k]; if h.who != "hero" || h.does == "flee" || h.does == "enter" || h.does == "announce" { continue; } let d = distance(h.x, h.z, t.x, t.z); if d < far { far = d; foe = k; } }
        if foe >= 0 {
            let h = this.b.all[foe];
            this.b.all[i].does = "scare";
            if far > 1.35 { this.b.all[i].to = [h.x, h.z]; this.b.all[i].near = 0.9; if t.quick < now { this.b.all[i].pace = this.pace_now(t) * 1.2; } return; }
            this.b.all[i].to = (); this.b.all[i].turn = atan(h.x - t.x, h.z - t.z) * 57.3;
            if now - t.struck > (if t.quick > now { 0.75 } else { 1.15 }) { this.b.all[i].struck = now; this.boo(i, foe); }
            return;
        }
    }
    if t.does == "scare" { this.b.all[i].does = ""; t.does = ""; }
    if t.does == "sleep" || t.does == "eat" || t.does == "grumble" || t.does == "work" {
        // On the way there, and then as long as it takes
        if t.till < 0.0 { if t.to == () { this.b.all[i].till = now - t.till; } return; }
        switch t.does {
            "sleep" => { this.b.all[i].rest = min(t.rest + since * 11.0, 100.0); this.b.all[i].mood = min(t.mood + since * 1.5, 100.0); }
            "grumble" => { this.b.all[i].mood = min(t.mood + since * 5.0, 100.0); if t.lv < 3.0 { let was = t.lv.floor(); this.b.all[i].lv = t.lv + since / 26.0; if this.b.all[i].lv.floor() > was { this.words_at("Scarier!", t.x, 1.2, t.z, "gold"); sound("goal"); } } if random(9) == 0 { this.mutter(i, "grumble"); } }
            "work" => { if random(16) == 0 { this.mutter(i, kind); } if this.row_near(i, t) { return; } }
            _ => {}
        }
        if now < t.till { return; }
        if t.does == "eat" { this.b.all[i].food = min(t.food + 72.0, 100.0); this.b.all[i].mood = min(t.mood + 6.0, 100.0); }
        this.b.all[i].does = ""; return;
    }
    if this.row_near(i, t) { return; }
    if t.food < 38.0 { if this.b.snacks >= 1.0 && this.send(i, "eat", "s", 3.0) { this.b.snacks -= 1.0; return; } if t.food < 25.0 && random(14) == 0 { this.mutter(i, "hungry"); if this.b.count.s == 0 && this.b.m.rooms.contains("s") { this.warn("They're hungry. Make a Snack Hall"); } } }
    if t.rest < 30.0 && this.send(i, "sleep", "n", 7.0) { return; }
    if (t.mood < 60.0 || (t.lv < 2.0 && random(8) == 0)) && this.send(i, "grumble", "g", 9.0) { return; }
    if kind == "fidget" && this.send(i, "work", "w", 14.0) { return; }
    if kind == "tut" && this.send(i, "work", "l", 14.0) { return; }
    if t.to == () && random(5) == 0 {
        // Nothing to do, so it hangs about by a trap or the chair
        let x = this.b.chair[1] + 0.5; let z = this.b.chair[0] + 2.5;
        if this.b.traps.len() > 0 && random(3) > 0 { let p = this.b.traps[random(this.b.traps.len())]; if this.steps(p.r, p.c) >= 0 && this.steps(p.r, p.c) < 22 { x = p.c + 0.5; z = p.r + 0.5; } }
        let at = places_near(this.b.open, x, z, 7, 0.8);
        if at.len() > 0 { this.b.all[i].to = at[random(at.len())]; this.b.all[i].near = 0.3; }
    }
}
// Two who can't stand each other, side by side, have a row about it
fn row_near(i, t) {
    let foe = rival(t.kind);
    if foe == "" || this.b.time - t.rowed < 28.0 { return false; }
    for k in 0..this.b.all.len() {
        let o = this.b.all[k];
        if o.who != "goo" || o.kind != foe || distance(o.x, o.z, t.x, t.z) > 2.2 || this.b.time - o.rowed < 12.0 || !["", "work", "eat"].contains(o.does) { continue; }
        for j in [i, k] { let p = this.b.all[if j == i { k } else { i }]; let me = this.b.all[j]; this.b.all[j].does = "quarrel"; this.b.all[j].till = this.b.time + 4.0; this.b.all[j].rowed = this.b.time; this.b.all[j].to = (); this.b.all[j].mood = max(me.mood - 13.0, 0.0); this.b.all[j].turn = atan(p.x - me.x, p.z - me.z) * 57.3; }
        this.mutter(i, "quarrel"); sound("row");
        this.warn(title(t.kind) + "s and " + title(foe) + "s don't get on. Keep them apart");
        return true;
    }
    false
}
fn boo(i, k) {
    let t = this.b.all[i]; let h = this.b.all[k];
    let much = stats(t.kind).scare * (1.0 + t.lv.floor() * 0.35) * if t.mood < 25.0 { 0.6 } else { 1.0 };
    if t.kind == "mope" { this.b.all[k].slow = this.b.time + 2.0; }
    if random(4) == 0 { this.words_at(content("boos")[random(content("boos").len())], t.x, t.size + 0.7, t.z, "light"); }
    sound("boo");
    this.dent(k, much);
    if k >= this.b.all.len() || this.b.all[k].id != h.id || this.b.all[k].does == "flee" || h.trick != "" { return; }
    // It bops back
    if this.b.time - (h.bopped ?? -9.0) > 1.5 {
        this.b.all[k].bopped = this.b.time;
        this.b.all[i].grit -= hero_stats(h.kind).bop;
        if this.b.all[i].grit <= 0.0 { this.b.all[i].does = "dizzy"; this.b.all[i].till = this.b.time + 8.0; this.b.all[i].to = (); sound("bonk"); this.words_at("Bonk!", t.x, 1.1, t.z, "bad"); }
    }
}

/* ---- Heroes ---- */

fn visits(since) {
    if this.b.here > 0 || this.b.goal < this.b.m.after { return; }
    this.b.next -= since;
    if this.b.next > 0.0 { return; }
    let all = this.b.m.visits;
    let party = all[min(this.b.visit, all.len() - 1)];
    if this.b.visit >= all.len() { party = all[all.len() - 1 - (this.b.visit % min(2, all.len()))]; }
    this.b.visit += 1; this.b.next = this.b.m.every;
    let door = this.b.doors[random(this.b.doors.len())];
    for n in 0..party.len() {
        let id = this.add("hero", "" + party[n], door[1] + 0.5, door[0] + 0.5);
        let i = this.find(id);
        this.b.all[i].does = "enter"; this.b.all[i].till = this.b.time + n * 1.5; this.b.all[i].door = door;
        this.b.all[i].lead = n == 0;
    }
    this.b.here = party.len();
    sound("horn");
}
fn hero_name(k) { let all = content("heroes")[hero_stats(k).name]; all[(this.b.visit + this.lair) % all.len()] }
fn near_hero(i, x, z, far) { let t = this.b.all[i]; distance(t.x, t.z, x, z) < far }

// Takes some of a hero's pluck. With none left it runs for the door, and drops what it carries
fn dent(i, much) {
    let t = this.b.all[i];
    if t.does == "flee" || t.does == "gone" { return; }
    this.b.all[i].pluck = t.pluck - much; this.b.all[i].struck = this.b.time;
    if this.b.all[i].pluck > 0.0 { return; }
    this.b.all[i].does = "flee"; this.b.all[i].pace = 3.9; this.b.all[i].to = [t.door[1] + 0.5, t.door[0] + 0.5]; this.b.all[i].near = 0.4; this.b.all[i].trick = ""; this.b.all[i].stop = 0.0; this.b.all[i].fly = ();
    let pays = hero_stats(t.kind).pays;
    if t.loot > 0 { this.b.coins = min(this.b.coins + t.loot, this.room_for_coins()); this.b.all[i].loot = 0; }
    this.earn(pays, t.x, t.z);
    let all = content("flees"); this.b.all[i].says = all[random(all.len())]; this.b.all[i].says_till = this.b.time + 2.6;
    sound("flee");
    // (Three sent home in a row, and word gets round)
    this.b.home += 1; this.b.sent += 1; if this.b.sent >= 3 { this.b.sent = 0; this.b.cocky = max(this.b.cocky - 1, 0); }
    if t.kind == "B" { this.b.boss += 1; }
}
fn send_home(i) { this.b.all.remove(i); this.b.here -= 1; if this.b.here <= 0 { this.b.here = 0; this.b.next = max(this.b.next, 14.0); } }

// Where it's off to: a chest that looks real, or the heap
fn hero_aims(i) {
    let t = this.b.all[i];
    let heap = (); let least = 999.0;
    for r in 0..this.b.room.len() { if !this.b.room[r].contains('h') { continue; } for c in 0..this.b.room[r].len() { if this.b.room[r][c] == 'h' { let d = distance(t.x, t.z, c + 0.5, r + 0.5); if d < least { least = d; heap = [r, c]; } } } }
    if heap == () { heap = [this.b.chair[0] + 1, this.b.chair[1]]; }
    this.b.all[i].heap = heap;
    this.b.all[i].to = [heap[1] + 0.5, heap[0] + 0.5]; this.b.all[i].near = 0.7;
    if t.kind == "d" {
        // It goes straight through the rock
        let soft = [];
        for row in this.b.land { let line = ""; for ch in row { line += if ch == '#' || ch == 'c' || ch == 'w' || ch == 'T' || ch == 'Z' { '#' } else { '.' }; } soft.push(line); }
        let way = route(soft, [t.z.floor().to_int(), t.x.floor().to_int()], heap);
        if way.len() > 1 { this.b.all[i].way = way; this.b.all[i].step = 1; this.b.all[i].to = (); }
    }
}
fn hero_moves(i, t, seconds) {
    let now = this.b.time;
    if t.fly != () {
        // Through the air, or along the floor with the wind
        let f = t.fly; f.age += seconds / f.long;
        let k = min(f.age, 1.0);
        this.b.all[i].x = f.x + (f.to[0] - f.x) * k; this.b.all[i].z = f.z + (f.to[1] - f.z) * k;
        this.b.all[i].fly = if k >= 1.0 { () } else { f };
        if k >= 1.0 { this.b.all[i].stop = max(this.b.all[i].stop, now + 0.9); sound("bonk"); if this.b.all[i].does == "walk" { this.hero_aims(i); } }
        return;
    }
    if t.does == "flee" || t.does == "leave" {
        if t.does == "leave" && now < t.stop { this.b.all[i].to = (); }
        else if t.to == () { this.b.all[i].to = [t.door[1] + 0.5, t.door[0] + 0.5]; this.b.all[i].near = 0.4; }
        if distance(t.x, t.z, t.door[1] + 0.5, t.door[0] + 0.5) < 0.75 {
            if t.loot > 0 { this.b.robbed += 1; this.b.cocky = min(this.b.cocky + 1, 5); this.b.visit = max(this.b.visit - 2, 0); this.say_so("They got away with " + t.loot + (if t.loot == 1 { " shiny" } else { " shinies" }) + ". Bother!"); sound("lose"); }
            this.send_home(i); return;
        }
        if t.does == "flee" { return; }
    }
    if t.does == "enter" || t.does == "announce" || t.does == "grab" { return; }
    if t.stop > now { this.b.all[i].to = (); return; }
    if t.trick != "" { this.b.all[i].trick = ""; if t.does == "walk" { this.hero_aims(i); } return; }
    let r = t.z.floor().to_int(); let c = t.x.floor().to_int();
    let sq = r * 100 + c;
    if sq == t.sq { return; }
    this.b.all[i].sq = sq;
    let k = this.trap_on(r, c);
    if k >= 0 && this.b.traps[k].rest <= 0.0 { this.spring_trap(i, k); }
}
// How well traps work, after what the Tuts have read
fn clever() { 1.0 + this.b.smart * 0.12 }
fn spring_trap(i, k) {
    let t = this.b.all[i]; let trap = this.b.traps[k]; let now = this.b.time;
    let much = 0.0; let stop = 0.0;
    switch trap.kind {
        "slime" => {
            if t.kind == "t" { if !t.said { this.b.all[i].said = true; this.words_at("Hop!", t.x, 1.0, t.z, "light"); } return; }
            much = if t.kind == "k" || t.kind == "B" { 24.0 } else { 14.0 }; stop = 1.7; sound("slip"); this.words_at("Whoops!", t.x, 1.0, t.z, "light");
        }
        "tickle" => { much = if t.kind == "k" { 9.0 } else if t.kind == "t" { 44.0 } else { 25.0 }; stop = 2.6; sound("giggle"); this.words_at("Hee hee!", t.x, 1.0, t.z, "light"); }
        "spring" => {
            much = if t.kind == "w" { 26.0 } else { 13.0 }; stop = 0.4; sound("boing"); this.noise(trap.r, trap.c, 34.0);
            this.blown(i, if t.kind == "k" || t.kind == "B" { 3 } else { 5 }, 0.9, true);
        }
        "gust" => {
            sound("whoosh"); this.noise(trap.r, trap.c, 34.0);
            for j in 0..this.b.all.len() { let h = this.b.all[j]; if h.who != "hero" || h.does == "flee" || h.does == "enter" || h.does == "announce" || h.fly != () || distance(h.x, h.z, t.x, t.z) > 4.0 { continue; } let heavy = h.kind == "k" || h.kind == "B"; this.blown(j, if heavy { 3 } else { 11 }, if heavy { 0.7 } else { 1.5 }, false); this.b.all[j].trick = "gust"; this.b.all[j].stop = now + 0.4; if j != i { this.b.all[j].struck = now; this.b.all[j].pluck = max(this.b.all[j].pluck - 12.0 * this.clever(), 1.0); } }
            much = 15.0; stop = 0.4;
        }
        _ => {
            if t.kind == "w" || t.does == "leave" { return; }
            much = if t.kind == "k" { 34.0 } else { 46.0 }; stop = 2.4; sound("splat"); this.words_at("Splat!", t.x, 1.0, t.z, "gold"); this.b.all[i].fooled = 9;
        }
    }
    this.b.traps[k].rest = trap_rest(trap.kind); this.b.traps[k].hit = now;
    this.b.all[i].trick = trap.kind; this.b.all[i].stop = max(this.b.all[i].stop, now + stop); this.b.all[i].to = ();
    if this.b.all[i].way != () && this.b.all[i].fly != () { this.b.all[i].way = (); }
    this.dent(i, much * this.clever());
}
// Sent back toward the door, so many squares along the hall
fn blown(i, far, long, high) {
    let t = this.b.all[i];
    let way = route(this.b.open, [t.z.floor().to_int(), t.x.floor().to_int()], t.door);
    if way.len() < 2 { return; }
    let at = way[min(far, max(way.len() - 3, 0))];
    this.b.all[i].fly = #{ x: t.x, z: t.z, to: [at[1] + 0.5, at[0] + 0.5], age: 0.0, long: long, high: high }; this.b.all[i].to = ();
}
fn hero_thinks(i) {
    let t = this.b.all[i]; let now = this.b.time;
    let s = hero_stats(t.kind);
    if t.does != "flee" { this.b.all[i].pace = s.pace * if t.slow > now { 0.55 } else { 1.0 }; }
    if t.kind == "b" && t.does == "walk" && t.trick == "" { for k in 0..this.b.all.len() { let h = this.b.all[k]; if h.who == "hero" && h.does != "flee" && h.pluck < h.most && distance(h.x, h.z, t.x, t.z) < 4.0 { this.b.all[k].pluck = min(h.pluck + 0.8, h.most); } } if random(24) == 0 { this.words_at("La la la!", t.x, 1.1, t.z, "gold"); } }
    switch t.does {
        "enter" => {
            if now < t.till { return; }
            // Everybody steps in, and the first one tells the whole lair who it is
            let by = places_near(this.b.open, t.door[1] + 0.5, t.door[0] + 1.6, 6, 0.8);
            this.b.all[i].to = by[(t.id % by.len())]; this.b.all[i].near = 0.3; this.b.all[i].does = "announce"; this.b.all[i].till = now + if t.lead { 4.0 } else { 2.5 };
            if t.lead { let name = this.hero_name(t.kind); this.loud = #{ kind: t.kind, name: name[0], words: name[1], age: 0.0 }; }
        }
        "announce" => { if now >= t.till { this.b.all[i].does = "walk"; this.hero_aims(i); } }
        "walk" => {
            if t.trick != "" || t.fly != () { return; }
            if t.way != () { this.dig_on(i, t); return; }
            // A chest, just lying there!
            if t.kind != "w" && t.fooled == 0 { for p in this.b.traps { if p.kind == "chest" && p.rest <= 0.0 && distance(p.c + 0.5, p.r + 0.5, t.x, t.z) < 6.0 && this.steps(p.r, p.c) >= 0 { this.b.all[i].fooled = 1; this.b.all[i].to = [p.c + 0.5, p.r + 0.5]; this.b.all[i].near = 0.2; this.b.all[i].says = "Ooh, a chest!"; this.b.all[i].says_till = now + 1.8; break; } } }
            if distance(t.x, t.z, t.heap[1] + 0.5, t.heap[0] + 0.5) < 1.1 { this.b.all[i].does = "grab"; this.b.all[i].till = now + 2.6; this.b.all[i].to = (); this.b.all[i].says = "Mine, I think!"; this.b.all[i].says_till = now + 2.0; return; }
            if t.to == () { this.hero_aims(i); }
        }
        "grab" => {
            if now < t.till { return; }
            let got = min(s.loot, this.b.coins);
            this.b.coins -= got; this.b.all[i].loot = got; this.b.all[i].does = "leave"; this.b.all[i].sq = -1; this.b.all[i].way = ();
            this.b.all[i].says = if got > 0 { "This will make a fine song!" } else { "Empty? How rude!" }; this.b.all[i].says_till = now + 2.6;
            if got > 0 { this.words_at("-" + got, t.x, 1.3, t.z, "bad"); sound("lose"); }
        }
        _ => {}
    }
}
fn dig_on(i, t) {
    if t.to != () { return; }
    if t.step >= t.way.len() { this.b.all[i].way = (); return; }
    let r = t.way[t.step][0]; let c = t.way[t.step][1];
    if !this.is_open(r, c) {
        this.b.all[i].turn = atan(c + 0.5 - t.x, r + 0.5 - t.z) * 57.3;
        this.b.all[i].much = (t.much ?? 0.0) + 0.25;
        if this.b.all[i].much < 1.2 { return; }
        this.b.all[i].much = 0.0; this.open_square(r, c, false); this.b.marks = this.b.marks.filter(|m| !(m[0] == r && m[1] == c)); sound("dug");
    }
    this.b.all[i].step += 1; this.b.all[i].to = [c + 0.5, r + 0.5]; this.b.all[i].near = 0.25;
}

/* ---- Old Snorer, who was here first ---- */

fn noise(r, c, much) {
    let z = this.b.snorer;
    if z == () || this.b.awake > 0.0 || distance(z[0] + 1, z[1] + 1, r + 0.5, c + 0.5) > 5.5 { return; }
    this.b.noise += much;
    if this.b.noise < 60.0 { return; }
    this.b.noise = 0.0; this.b.awake = 4.0; this.b.woke += 1;
    let x = z[1] + 1.0; let y = z[0] + 1.0;
    sound("roar"); shake(0.8); this.say_so("WHO. IS. MAKING. THAT. NOISE?");
    for i in 0..this.b.all.len() {
        let t = this.b.all[i];
        if distance(t.x, t.z, x, y) > 8.5 || t.does == "held" { continue; }
        if t.who == "goo" { this.b.all[i].does = "dizzy"; this.b.all[i].till = this.b.time + 5.0; this.b.all[i].to = (); this.b.all[i].mood = max(t.mood - 9.0, 0.0); }
    }
    for t in this.b.all.filter(|t| t.who == "hero" && t.does != "enter" && distance(t.x, t.z, x, y) < 8.5) { let i = this.find(t.id); if i >= 0 { this.dent(i, 85.0); } }
}

/* ---- The view ---- */

// (The view's middle is above the canvas's, since buttons cover its lower part)
fn look_there() { camera(this.cx, 12.6, this.cz + 7.0, this.cx, 0, this.cz + 0.55, 38); }
fn seen_at(x, y, z) { this.look_there(); let s = on_screen(x, y, z); if s != () && s.x > -0.15 && s.x < 1.15 && s.y > -0.1 && s.y < 1.75 { s } else { () } }
fn go_to(x, z) { this.cx = limit(x * 1.0, 3.6, this.b.land[0].len() - 3.6); this.cz = limit(z * 1.0, 4.6, this.b.land.len() - 3.4); }
// The square under a finger: the top of the rock there, or the floor
fn square_at(x, y) {
    this.look_there();
    let p = on_ground(x, y, 0.75);
    // (Rooms, traps, and goos go on the floor, even where a wall in front half hides it)
    let low = on_ground(x, y, 0.0);
    if low != () && (this.held > 0 || this.tool.starts_with("room") || this.tool.starts_with("trap") || (this.press != () && this.press.goo > 0)) { let r = low.z.floor().to_int(); let c = low.x.floor().to_int(); if this.is_open(r, c) { return [r, c, low.x, low.z]; } }
    if p != () { let r = p.z.floor().to_int(); let c = p.x.floor().to_int(); if this.inside(r, c) && this.b.open[r][c] != '.' { return [r, c, p.x, p.z]; } }
    p = low;
    if p == () { return (); }
    let r = p.z.floor().to_int(); let c = p.x.floor().to_int();
    // (The front of a wall counts as that wall)
    if this.inside(r, c) && this.b.open[r][c] != '.' { if this.inside(r + 1, c) && this.b.open[r + 1][c] == '.' { return [r, c, p.x, p.z]; } }
    if this.inside(r, c) { [r, c, p.x, p.z] } else { () }
}
fn mini_box() { [0.775, 0.205, 0.205, 0.235] }
fn in_mini(x, y) { let m = mini_box(); x > m[0] && y > m[1] && x < m[0] + m[2] && y < m[1] + m[3] }
fn jump_mini(x, y) { let m = mini_box(); this.go_to((x - m[0]) / m[2] * this.b.land[0].len(), (y - m[1]) / m[3] * this.b.land.len()); }
fn move_view(seconds) {
    let dx = (if held("d") { 1.0 } else { 0.0 }) - (if held("a") { 1.0 } else { 0.0 });
    let dz = (if held("s") { 1.0 } else { 0.0 }) - (if held("w") { 1.0 } else { 0.0 });
    if dx != 0.0 || dz != 0.0 { this.go_to(this.cx + dx * seconds * 11.0, this.cz + dz * seconds * 11.0); }
    // Painting near an edge moves the view along
    let p = this.press;
    if p != () && this.tool != "" && !p.mini { let ex = if p.nx < 0.07 { -1.0 } else if p.nx > 0.93 { 1.0 } else { 0.0 }; let ez = if p.ny < 0.24 && p.ny > 0.0 { -1.0 } else if p.ny > 1.08 { 1.0 } else { 0.0 }; if p.moved && (ex != 0.0 || ez != 0.0) { this.go_to(this.cx + ex * seconds * 5.0, this.cz + ez * seconds * 5.0); } }
    if this.cur == () { return; }
    dx = (if held("ArrowRight") { 1.0 } else { 0.0 }) - (if held("ArrowLeft") { 1.0 } else { 0.0 });
    dz = (if held("ArrowDown") { 1.0 } else { 0.0 }) - (if held("ArrowUp") { 1.0 } else { 0.0 });
    if dx == 0.0 && dz == 0.0 { return; }
    let x = limit(this.cur[0] + dx * seconds * 7.0, 0.5, this.b.land[0].len() - 0.5); let z = limit(this.cur[1] + dz * seconds * 7.0, 0.5, this.b.land.len() - 0.5);
    this.cur = [x, z];
    this.go_to(limit(this.cx, x - 2.6, x + 2.6), limit(this.cz, z - 2.8, z + 3.0));
    if held("Enter") || held(" ") { let r = z.floor().to_int(); let c = x.floor().to_int(); this.paint_at(r, c); }
}

/* ---- Fingers, mouse, and keys ---- */

// With something chosen below, pressing uses it on a square, and sliding goes on to the next ones
fn paint_at(r, c) {
    let key = this.tool + " " + r + " " + c;
    if key == this.painted || this.tool == "" { return false; }
    this.painted = key;
    if this.tool == "dig" { return this.mark(r, c, true); }
    let k = this.tool.sub_string(5);
    if this.tool.starts_with("room ") { this.lay_room(r, c, k) } else { this.lay_trap(r, c, k) }
}
fn goo_at(x, y, far) {
    this.look_there();
    let best = -1; let least = far;
    for i in 0..this.b.all.len() { let t = this.b.all[i]; if t.who != "goo" { continue; } let s = on_screen(t.x, t.size * 0.5, t.z); if s == () { continue; } let d = distance(s.x, s.y, x, y); if d < least { least = d; best = i; } }
    best
}
fn on_press(x, y) {
    if this.phase != "play" { return false; }
    this.cur = (); this.painted = "";
    this.press = #{ x: x, y: y, nx: x, ny: y, cx: this.cx, cz: this.cz, moved: false, mini: in_mini(x, y), goo: 0 };
    if this.press.mini { this.jump_mini(x, y); return true; }
    if this.tool == "" && this.held == 0 { let i = this.goo_at(x, y, 0.06); if i >= 0 { this.press.goo = this.b.all[i].id; } }
    true
}
fn on_move(x, y) {
    let p = this.press;
    if p == () || this.phase != "play" { return false; }
    if p.mini { this.jump_mini(x, y); return true; }
    this.press.nx = x; this.press.ny = y;
    if !p.moved && distance(p.x, p.y, x, y) < 0.03 { return true; }
    if !p.moved {
        this.press.moved = true;
        if p.goo > 0 { let i = this.find(p.goo); if i >= 0 && this.b.all[i].does != "held" { this.lift_goo(i); } }
        else if this.tool != "" { let q = this.square_at(p.x, p.y); if q != () { this.paint_at(q[0], q[1]); } }
    }
    if this.tool != "" { let q = this.square_at(x, y); if q != () { this.paint_at(q[0], q[1]); } return true; }
    if this.press.goo > 0 { return true; }
    this.go_to(p.cx - (x - p.x) * 9.6, p.cz - (y - p.y) * 11.6);
    true
}
fn on_release(x, y) {
    let p = this.press;
    this.press = ();
    if p == () || p.mini || this.phase != "play" { return true; }
    if p.goo > 0 && p.moved { let q = this.square_at(x, y); if q == () || y > 1.3 || !this.put_down(q[2], q[3]) { this.put_back(); } return true; }
    if p.moved { return true; }
    let q = this.square_at(x, y);
    if this.held == 0 && this.tool == "" { let i = this.goo_at(x, y, 0.06); if i >= 0 { this.lift_goo(i); return true; } }
    if q != () { this.tap(q[0], q[1]); }
    true
}
fn on_hold(x, y) {
    if this.phase != "play" || (this.press != () && (this.press.moved || this.press.mini)) { return false; }
    let i = this.goo_at(x, y, 0.07);
    if i >= 0 { this.poke(i); this.press = (); return true; }
    if this.press == () { this.tool = ""; this.tray = ""; this.put_back(); return true; }
    false
}
fn tap(r, c) {
    if this.held > 0 { this.put_down(c + 0.5, r + 0.5); return; }
    if this.tool != "" { this.painted = ""; if this.tool == "dig" { this.mark(r, c, false); } else { this.paint_at(r, c); } return; }
    if this.is_soft(r, c) { this.mark(r, c, false); return; }
    let k = this.trap_on(r, c);
    if k >= 0 { let t = this.b.traps[k]; this.say_so(trap_name(t.kind) + if t.rest > 0.0 { ": being reset" } else { ": ready" }); return; }
    let ch = this.b.land[r][c]; let k = "" + this.b.room[r][c];
    if k == "h" { this.say_so(this.b.coins + " of " + this.room_for_coins() + " shinies"); }
    else if k == "s" { this.say_so("Snack Hall: " + counted(this.b.snacks.floor().to_int(), "snack") + " ready"); }
    else if k != "." { this.say_so(room_name(k) + ": " + counted(this.b.count[k], "square")); }
    else if ch == '#' { this.say_so("Too hard, even for Nubs"); sound("no"); }
    else if ch == 'c' { this.say_so("Crystals. They only shine"); }
    else if ch == 'Z' { this.say_so("Old Snorer. Shhh!"); }
    else if ch == 'D' { this.say_so("The front door. Heroes come in here"); }
    else if ch == 'b' { this.say_so("The burrow. Goos move in here"); }
    else if ch == 'T' { this.say_so("Your chair. It's a bit big"); }
}

fn bar() {
    let all = [];
    let names = [["dig", "Dig"], ["rooms", "Rooms"], ["traps", "Traps"], ["who", "Goos, and what they like"], ["bell", "Ring for heroes now"]];
    for i in 0..5 { all.push(#{ id: names[i][0], x: 0.02 + i * 0.194, y: 1.405, w: 0.184, h: 0.165, label: names[i][1] }); }
    all
}
fn cards() {
    let all = [];
    if this.held > 0 { return [#{ id: "poke", x: 0.55, y: 1.235, w: 0.2, h: 0.13, label: "Poke" }, #{ id: "back", x: 0.77, y: 1.235, w: 0.21, h: 0.13, label: "Put back" }]; }
    let list = if this.tray == "rooms" { this.b.m.rooms.map(|k| "room " + k) + ["room x"] } else if this.tray == "traps" { this.b.m.traps.map(|k| "trap " + k) } else { [] };
    let w = min((0.965 - list.len() * 0.008) / max(list.len(), 1), 0.19);
    for i in 0..list.len() { let k = list[i].sub_string(5); all.push(#{ id: list[i], x: 0.02 + i * (w + 0.008), y: 1.2, w: w, h: 0.19, label: if k == "x" { "Take up a room's square" } else if this.tray == "rooms" { room_name(k) + ", " + room_price(k) + " a square" } else { trap_name(k) + ", " + this.price_of(k) } }); }
    all
}
fn end_buttons() { [["on", if this.lair == lairs().len() { "More lairs" } else { "Next lair" }], ["map", "Map"], ["again", "Again"]] }
fn stops() { map_places(lairs().len(), 0.18, 0.34, 0.64, 0.98) }
fn the_map() { #{ title: "Lairs of Gloom", each: "Lair", places: this.stops(), names: lairs().map(|l| l.name), stars: this.stars, reached: this.reached, now: this.lair, far: if this.reached > lairs().len() { "Lair " + this.reached } else { () }, size: 0.14 } }

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.phase == "map" { return map_spots(this.the_map()); }
    if this.phase == "won" { return if this.wait > 0.0 { [] } else { card_spots(this.end_buttons()) }; }
    if this.tray == "who" { return [#{ id: "shut", x: 0.0, y: 0.0, w: 1.0, h: 1.6, label: "Close" }]; }
    let all = this.bar() + this.cards();
    all.push(#{ id: "still", x: 0.625, y: 0.02, w: 0.112, h: 0.1, label: if this.still { "Go on" } else { "Pause, and still give orders" } });
    all.push(#{ id: "quick", x: 0.747, y: 0.02, w: 0.112, h: 0.1, label: if this.quick { "Usual speed" } else { "Twice as fast" } });
    all.push(#{ id: "map", x: 0.869, y: 0.02, w: 0.112, h: 0.1, label: "Lairs" });
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.phase == "map" {
        if id == "close" { this.phase = this.before; sound("tap"); return "keep"; }
        let n = map_choice(this.the_map(), id);
        if n > 0 { sound("tap"); this.told = this.told.filter(|p| p != "lair" + n && p != "done" + n); this.begin(n); return "fresh"; }
        return "keep";
    }
    if this.wait > 0.0 && this.phase == "won" { return false; }
    this.press = ();
    if id == "shut" { this.tray = ""; sound("tap"); return "keep"; }
    if id.starts_with("room ") || id.starts_with("trap ") {
        this.tool = if this.tool == id { "" } else { id }; sound("tap");
        let k = id.sub_string(5);
        if this.tool != "" { this.say_so(if k == "x" { "Slide over a room to take it up" } else if id[0] == 'r' { room_says(k) } else { trap_says(k) }); }
        return "keep";
    }
    switch id {
        "on" => { sound("tap"); this.begin(this.lair + 1); return "fresh"; }
        "again" => { sound("tap"); this.begin(this.lair); return "fresh"; }
        "map" => { sound("tap"); this.before = this.phase; this.phase = "map"; this.put_back(); }
        "still" => { sound("tap"); this.still = !this.still; }
        "quick" => { sound("tap"); this.quick = !this.quick; }
        "dig" => { sound("tap"); this.put_back(); this.tray = ""; this.tool = if this.tool == "dig" { "" } else { "dig" }; if this.tool == "dig" { this.say_so("Slide over rock to have it dug"); } }
        "rooms" | "traps" => { sound("tap"); this.put_back(); if id == "traps" && this.b.m.traps.len() == 0 { this.say_so("No traps yet"); return "keep"; } this.tool = ""; this.tray = if this.tray == id { "" } else { id }; }
        "who" => { sound("tap"); this.put_back(); this.tool = ""; this.tray = "who"; }
        "bell" => { if this.b.goal < this.b.m.after { this.say_so("Nobody knows we're here yet"); sound("no"); } else { this.ring_bell(); } }
        "poke" => { let i = this.find(this.held); if i >= 0 { this.put_back(); this.poke(i); } }
        "back" => { sound("drop"); this.put_back(); }
        _ => return false
    }
    "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.phase == "map" { if key == "m" || key == "Backspace" { this.phase = this.before; return true; } return false; }
    if this.phase == "won" { if (key == "Enter" || key == " ") && this.wait <= 0.0 { this.on_spot("on"); return true; } return false; }
    if this.tray == "who" { if key == "Enter" || key == " " || key == "Backspace" || key == "4" { this.tray = ""; return true; } return false; }
    if key.starts_with("Arrow") { if this.cur == () { this.cur = [this.cx, this.cz]; } return true; }
    switch key {
        "Enter" | " " => {
            if this.cur == () { this.cur = [this.cx, this.cz]; return true; }
            let c = this.cur;
            if this.held == 0 && this.tool == "" { let best = -1; let least = 0.7; for i in 0..this.b.all.len() { let t = this.b.all[i]; if t.who == "goo" { let d = distance(t.x, t.z, c[0], c[1]); if d < least { least = d; best = i; } } } if best >= 0 { this.lift_goo(best); return true; } }
            this.tap(c[1].floor().to_int(), c[0].floor().to_int());
        }
        "Backspace" => { if this.held > 0 { this.put_back(); } else { this.tool = ""; this.tray = ""; } }
        "1" => { this.on_spot("dig"); } "2" => { this.on_spot("rooms"); } "3" => { this.on_spot("traps"); } "4" => { this.on_spot("who"); } "5" | "b" => { this.on_spot("bell"); }
        "p" => { this.on_spot("still"); } "f" => { this.on_spot("quick"); } "m" => { this.on_spot("map"); }
        "k" => { let i = this.find(this.held); if i >= 0 { this.on_spot("poke"); } else { return false; } }
        "g" => { this.next_goo(); }
        // One after another, for a controller
        "e" => { let all = this.cards(); if this.held > 0 || all.len() == 0 { return false; } let at = -1; for n in 0..all.len() { if all[n].id == this.tool { at = n; } } this.on_spot(all[(at + 1) % all.len()].id); }
        "z" | "x" | "c" | "v" | "n" | "j" | "l" => { let k = ["z", "x", "c", "v", "n", "j", "l"].index_of(key); let all = this.cards(); if k < all.len() { this.on_spot(all[k].id); } else { return false; } }
        "w" | "a" | "s" | "d" => {}
        _ => return false
    }
    true
}
fn next_goo() {
    let last = this.held; this.put_back();
    let first = -1; let after = -1;
    for i in 0..this.b.all.len() { let t = this.b.all[i]; if t.who != "goo" { continue; } if first < 0 { first = i; } if after < 0 && t.id > last { after = i; } }
    let i = if after >= 0 { after } else { first };
    if i < 0 { this.say_so("Nobody lives here yet"); return; }
    this.go_to(this.b.all[i].x, this.b.all[i].z); this.lift_goo(i);
}
fn finished() { false }

/* ---- A demo: a lair that's well under way, with heroes on the way ---- */

fn watch_start() {
    let n = [3, 5, 7][random(3)];
    this.begin(n);
    this.talk = []; this.said = 0; this.wait = 0.0;
    // A wide cave dug out around the chair, with rooms, traps, and goos in it
    let at = this.b.chair;
    for r in at[0] - 3..at[0] + 6 { for c in at[1] - 5..at[1] + 6 { if this.is_soft(r, c) && this.b.land[r][c] == 'e' { this.b.land[r][c] = '.'; this.b.open[r][c] = '.'; this.changed_at(r, c); } } }
    this.b.torches = [];
    this.survey();
    for want in [["n", 4], ["s", 4], ["h", 2]] { let left = want[1]; for spot in this.bare_floor() { if left > 0 { this.b.room[spot[0]][spot[1]] = want[0][0]; left -= 1; this.changed_at(spot[0], spot[1]); } } }
    this.recount(); this.light_up(); this.make_mini();
    this.b.coins = 500; this.b.snacks = 6.0;
    let kinds = this.b.m.kinds;
    for k in 0..4 { let kind = kinds[k % kinds.len()]; let spot = places_near(this.b.open, at[1] - 0.5 + k, at[0] + 2.5, 4, 0.7); this.add("goo", kind, spot[k][0], spot[k][1]); }
    let laid = 0;
    for spot in this.trap_places() { if laid < 3 { if this.lay_trap(spot[0], spot[1], this.b.m.traps[laid % this.b.m.traps.len()]) { laid += 1; } } }
    this.b.coins = min(320, this.room_for_coins()); this.b.come = 14.0; this.b.next = 40.0; this.b.tip = 40.0;
    this.note = ""; this.note_time = 0.0;
    this.go_to(at[1] + 0.5, at[0] + 1.0);
    this.tip = #{ step: 0, start: 0.0, left: 0, raids: 0, goo: false };
}
// Open floor with nothing on it, nearest the chair first
fn bare_floor() {
    let all = [];
    let at = this.b.chair;
    for far in 2..12 { for r in at[0] - far..at[0] + far + 1 { for c in at[1] - far..at[1] + far + 1 {
        if max((r - at[0]).abs(), (c - at[1]).abs()) == far && this.is_open(r, c) && this.b.land[r][c] == '.' && this.b.room[r][c] == '.' && this.trap_on(r, c) < 0 { all.push([r, c]); }
    } } }
    all
}
// Where a trap may go, the way heroes come
fn trap_places() {
    let all = [];
    for spot in this.bare_floor() {
        let free = true;
        for d in this.b.doors { if distance(d[0], d[1], spot[0], spot[1]) < 3.0 { free = false; } }
        for t in this.b.traps { if (t.r - spot[0]).abs() + (t.c - spot[1]).abs() < 2 { free = false; } }
        if free { all.push(spot); }
    }
    all
}
// A press on a square, moving the view to it first when a button or the edge is in the way
fn press_square(r, c, up, aim) {
    let at = this.seen_at(c + 0.5, up, r + 0.5);
    if at == () || at.x < 0.08 || at.x > 0.72 || at.y < 0.3 || at.y > 1.1 { this.go_to(c + 0.8, r + 0.5); this.tip.left += 1; return ["wait", 0.5]; }
    if this.tool == "" && this.goo_at(at.x, at.y, 0.065) >= 0 { return ["wait", 0.4]; }
    #{ act: ["press", at.x, at.y], aim: aim, rest: 0.6 }
}
fn next_press() {
    if this.phase == "won" { if this.tip.step < 0 { return "next"; } this.tip.step = -1; return ["wait", 5.0]; }
    if this.phase == "map" { return ["spot", "close"]; }
    if this.b.time > 85.0 { return "next"; }
    let step = this.tip.step;
    this.tip.step += 1;
    switch step {
        0 => return ["spot", "traps"],
        1 => return ["spot", "trap " + this.b.m.traps[this.b.m.traps.len() - 1]],
        2 => { let all = this.trap_places(); return if all.len() == 0 { () } else { this.press_square(all[0][0], all[0][1], 0.0, 1.0) }; }
        3 => return ["spot", "traps"],
        4 => return ["spot", "bell"],
        5 => return ["spot", "rooms"],
        6 => { let g = this.goal_now(); return ["spot", "room " + if g != () && g.kind == "room" { g.what } else if this.b.m.rooms.contains("w") { "w" } else { "n" }]; }
        7 | 8 | 9 => { let all = this.bare_floor(); return if all.len() == 0 { () } else { this.press_square(all[0][0], all[0][1], 0.0, 0.5) }; }
        10 => return ["spot", "rooms"],
        _ => {}
    }
    // Heroes are followed, and one of the goos is carried to meet them
    for t in this.b.all {
        if t.who != "hero" || t.does == "flee" || t.does == "gone" { continue; }
        this.go_to(t.x, t.z);
        if !this.tip.goo {
            for i in 0..this.b.all.len() {
                let g = this.b.all[i];
                if g.who != "goo" || g.does == "arrive" { continue; }
                let from = this.seen_at(g.x, g.size * 0.5, g.z); let to = this.seen_at(t.x, 0.0, t.z + 1.0);
                if from == () || to == () || from.y < 0.25 || from.y > 1.1 || to.y < 0.25 || to.y > 1.1 { continue; }
                this.tip.goo = true;
                return #{ act: ["pull", from.x, from.y, to.x, to.y], aim: 0.3, rest: 1.0 };
            }
        }
        return ["wait", 0.6];
    }
    this.tip.goo = false;
    if this.held > 0 { return ["spot", "back"]; }
    if step % 9 == 3 && this.tray != "who" { return ["spot", "who"]; }
    if this.tray == "who" { return #{ act: ["spot", "shut"], aim: 2.0 }; }
    // Meanwhile the lair is dug further
    if this.b.marks.len() < 5 {
        let at = this.b.chair;
        for far in 3..10 { for r in at[0] - far..at[0] + far + 1 { for c in at[1] - far..at[1] + far + 1 {
            if this.is_soft(r, c) && !this.is_marked(r, c) && this.beside(r, c) != () { this.go_to(c + 0.8, r + 0.5); return this.press_square(r, c, 0.75, 0.6); }
        } } }
    }
    this.go_to(this.b.chair[1] + 0.5, this.b.chair[0] + 1.0);
    ["wait", 1.0]
}

/* ---- More lairs, without end ---- */

// A hall that winds down from the door to a cave with the chair and the heap, and rock with things in it all around
fn make(plan) {
    let cols = 24; let high = 28 + plan.long / 3;
    let rows = [];
    for r in 0..high { let line = []; line.pad(cols, "e"); rows.push(line); }
    for r in 0..high { for c in 0..cols { if r == 0 || c == 0 || r == high - 1 || c == cols - 1 { rows[r][c] = "#"; } } }
    let c = 4 + random(cols - 8);
    rows[0][c] = "D"; rows[1][c] = "."; rows[2][c] = ".";
    let r = 2;
    let room = high - 11;
    // Down, across, down, across
    while r < room {
        let to = if c < cols / 2 { cols - 5 - random(6) } else { 4 + random(6) };
        while c != to { c += if to > c { 1 } else { -1 }; rows[r][c] = "."; }
        let down = min(3 + random(3), max(room - r, 1));
        for k in 0..down { r += 1; rows[r][c] = "."; }
    }
    // The cave at the end
    let mid = limit(c, 6, cols - 7);
    rows = fill(rows, mid - 3, r, 7, 6, ".");
    rows[r + 1][mid] = "T"; rows[r + 3][mid + 1] = "h"; rows[r + 3][mid + 2] = "h"; rows[r + 4][mid + 1] = "h"; rows[r + 4][mid + 2] = "h";
    for k in 0..7 { rows[r][mid - 3 + k] = if k == c - mid + 3 { "." } else { "e" }; }
    let side = if mid < cols / 2 { 1 } else { -1 };
    rows[r + 4][mid + side * 4] = "."; rows[r + 4][mid + side * 5] = "b";
    // What the land has: pockets of water, crystals, and hard rock, never where one walks
    let put = |rows, letter, most, wide| { let x = 1 + random(cols - 2 - wide); let y = 3 + random(high - 7); for a in 0..wide { for b in 0..wide { if rows[y + a][x + b] == "e" { rows[y + a][x + b] = letter; } } } rows };
    for k in 0..plan.shinies { let x = 1 + random(cols - 2); let y = 2 + random(high - 4); for q in 0..3 { let a = limit(y + random(2), 1, high - 2); let e = limit(x + random(3) - 1, 1, cols - 2); if rows[a][e] == "e" { rows[a][e] = "g"; } } }
    for k in 0..plan.crystals { rows = put.call(rows, "c", 1, 1); }
    if plan.land == "caves" || plan.land == "holes" { for k in 0..2 { rows = put.call(rows, "w", 1, 2); } }
    for k in 0..4 { rows = put.call(rows, "#", 1, 1 + random(2)); }
    let x = if mid < cols / 2 { cols - 3 } else { 2 }; if rows[high - 4][x] != "e" && rows[high - 4][x] != "g" { return (); } rows[high - 4][x] = "x";
    // (Room to build beside the cave: enough soft rock that Nubs can get at)
    let soft = 0; for a in r - 1..r + 7 { for e in max(mid - 8, 1)..min(mid + 9, cols - 1) { if a < high && (rows[a][e] == "e" || rows[a][e] == "g") { soft += 1; } } }
    if soft < 34 { return (); }
    let way = as_text(rows);
    if route(way.map(|row| { let o = ""; for ch in row { o += if ch == '.' || ch == 'D' || ch == 'h' || ch == 'b' { '.' } else { '#' }; } o }), [0, way[0].index_of('D')], [r + 3, mid + 1]).len() < 18 { return (); }
    let cast = switch plan.cast { "armor" => ["s", "ss", "k", "ks", "kk", "kb"], "tricky" => ["t", "tt", "wt", "tw", "wtt", "ww"], "band" => ["s", "sb", "tb", "kb", "sbt", "kwb"], _ => ["d", "ds", "dt", "dk", "dd", "dks"] };
    let visits = []; for k in 0..plan.visits { visits.push(cast[limit((k * cast.len() * 1.0 / plan.visits + plan.hard * 1.4).to_int(), 0, cast.len() - 1)]); }
    let special = switch plan.wish { "smart" => #{ kind: "smart", n: 2, says: "Read up 2 bright ideas" }, "kinds" => #{ kind: "kinds", n: 4, says: "4 kinds of goo living here" }, "coins" => #{ kind: "coins", n: 300, says: "Save up 300 shinies" }, _ => #{ kind: "traps", n: 6, says: "Lay 6 traps" } };
    #{ name: "Lair " + plan.number, land: plan.land, rows: way, coins: 110, first: 45.0, every: 40.0, nubs: 3, most: 10, spare: 1, brave: 1.8 + plan.hard * 1.1, after: 1, rooms: ["n", "s", "g", "w", "l", "h"], traps: ["slime", "spring", "tickle", "gust", "chest"], kinds: ["grumbler", "snicker", "fidget", "mope", "tut", "lump"], visits: visits,
        goals: [#{ kind: "goos", n: 3, says: "3 goos living here" }, special, #{ kind: "home", n: plan.heroes, says: "Send heroes home" }] }
}

/* ---- Drawing ---- */

fn draw() {
    if this.phase == "map" { this.draw_lairs(); return; }
    this.draw_ground();
    this.draw_traps();
    this.draw_all();
    this.draw_marks();
    this.draw_hud();
    if this.phase == "won" && !this.talking() { draw_card(#{ title: if this.lair > lairs().len() { "Lair " + this.lair + " is yours!" } else { this.b.m.name + " is yours!" }, good: true, stars: this.won_stars, goo: "scowl", mood: "joy", says: this.missed }, this.end_buttons()); }
    this.draw_talk();
}
fn lucky(r, c, n) { let v = sin(r * 127.1 + c * 311.7 + n * 74.7) * 43758.547; v - v.floor() }

fn draw_ground() {
    this.look_there();
    let rows = this.b.land.len(); let cols = this.b.land[0].len();
    let look = content("looks")[this.b.m.land];
    sky("night", "night");
    dark(#{ color: look.dark, much: 1.0, wet: 1.0, rows: this.b.open, lamps: this.b.lamps });
    solid_block(#{ x: cols / 2.0, y: -0.5, z: rows / 2.0, w: cols + 14, h: 1, d: rows + 14, color: look.floor, look: "rock" });
    let left = max(((this.cx - 6.0) / 8.0).to_int(), 0); let right = min(((this.cx + 6.0) / 8.0).to_int(), (cols - 1) / 8);
    let top = max(((this.cz - 9.5) / 8.0).to_int(), 0); let low = min(((this.cz + 6.5) / 8.0).to_int(), (rows - 1) / 8);
    for r in top..low + 1 { for c in left..right + 1 {
        let k = r * 10 + c;
        let name = "l" + this.lair + " " + k;
        if model(name, if k < this.b.look.len() { this.b.look[k] } else { 0 }) { this.make_part(r * 8, c * 8, look); end_model(); }
        solid_model(name, #{ x: 0, y: 0, z: 0 });
    } }
    // Rock past the edge of the map
    if this.cz < 9.0 {
        // (It leaves room for the stairs behind each front door)
        let from = -7.0; let ends = this.b.doors.map(|d| d[1] + 0.5); ends.push(cols + 7.7);
        for x in ends { let to = x - 0.7; solid_block(#{ x: (from + to) / 2.0, y: 0.36, z: -3.5, w: to - from, h: 0.9, d: 7, color: look.hard, look: "rock" }); if x < cols { solid_block(#{ x: x, y: 0.36, z: -5.3, w: 1.4, h: 0.9, d: 3.4, color: look.hard, look: "rock" }); } from = x + 0.7; }
    }
    if this.cz > rows - 9.0 { solid_block(#{ x: cols / 2.0, y: 0.36, z: rows + 3.5, w: cols + 14, h: 0.9, d: 7, color: look.hard, look: "rock" }); }
    if this.cx < 6.0 { solid_block(#{ x: -3.5, y: 0.36, z: rows / 2.0, w: 7, h: 0.9, d: rows, color: look.hard, look: "rock" }); }
    if this.cx > cols - 6.0 { solid_block(#{ x: cols + 3.5, y: 0.36, z: rows / 2.0, w: 7, h: 0.9, d: rows, color: look.hard, look: "rock" }); }
    // Flames, and what lies in the heap
    for t in this.b.torches {
        if (t[1] - this.cx).abs() > 6.0 || t[0] - this.cz > 6.0 || this.cz - t[0] > 9.0 { continue; }
        let f = wave(9.0, t[0] * 1.7 + t[1]);
        solid_can(#{ x: t[1] + 0.5 + f * 0.012, y: 0.8, z: t[0] + 0.2, w: 0.2 + f * 0.015, h: 0.36 + f * 0.05, top: 0.1, color: "flame", look: "glow" });
        solid_can(#{ x: t[1] + 0.5, y: 0.74, z: t[0] + 0.24, w: 0.1, h: 0.2 + f * 0.03, top: 0.2, color: "flame2", look: "glow" });
    }
    let left_over = this.b.coins;
    for r in 0..rows { let row = this.b.room[r]; if !row.contains('h') { continue; } for c in 0..cols { if row[c] != 'h' { continue; }
        let part = limit((left_over + 0) / 60.0, 0.0, 1.0); left_over = max(left_over - 60, 0);
        if part <= 0.0 { continue; }
        let size = if part > 0.7 { 3 } else if part > 0.3 { 2 } else { 1 };
        let name = "pile " + size + " " + (r + c) % 2;
        if model(name) { make_pile(size, (r + c) % 2); end_model(); }
        solid_model(name, #{ x: c + 0.5, y: 0.08, z: r + 0.5 });
    } }
}
fn make_pile(size, kind) {
    let n = [5, 9, 14][size - 1];
    solid_ball(#{ y: 0.02, w: 0.45 + size * 0.17, h: 0.12 + size * 0.2, d: 0.42 + size * 0.16, color: "gold" });
    for k in 0..n { let a = k * 2.4 + kind; let far = 0.1 + (k % 5) * 0.065 + size * 0.02; solid_can(#{ x: sin(a) * far, y: (0.09 + size * 0.09) * (1.0 - far * 1.6) + 0.04, z: cos(a) * far, w: 0.17, h: 0.05, tilt: sin(a * 3.0) * 34, roll: cos(a * 2.0) * 34, color: if k % 3 == 0 { "gold2" } else { "gold" } }); }
    if size > 1 { solid_can(#{ x: 0.12 - kind * 0.24, y: 0.16 + size * 0.07, z: 0.14, w: 0.2, h: 0.26, top: 0.2, roll: 24, color: if kind == 0 { "ruby" } else { "crystal" }, look: "jelly" }); }
}

fn make_part(r0, c0, look) {
    let rows = this.b.land.len(); let cols = this.b.land[0].len();
    for r in r0..min(r0 + 8, rows) { for c in c0..min(c0 + 8, cols) {
        let ch = this.b.land[r][c]; let x = c + 0.5; let z = r + 0.5;
        let a = lucky(r, c, 1); let e = lucky(r, c, 2);
        if this.b.open[r][c] == '.' {
            if ch == 'D' { make_door(x, z, look); continue; }
            if ch == 'b' { solid_can(#{ x: x, y: 0.03, z: z, w: 1.0, h: 0.1, color: "straw" }); solid_can(#{ x: x, y: 0.06, z: z, w: 0.72, h: 0.08, color: "hole" }); for k in 0..7 { let q = k * 0.9; solid_ball(#{ x: x + sin(q) * 0.47, y: 0.08, z: z + cos(q) * 0.47, size: 0.2, color: if k % 2 == 0 { look.earth } else { look.hard }, look: "rock" }); } continue; }
            let k = "" + this.b.room[r][c];
            if k != "." { make_room(k, r, c, x, z); continue; }
            // Worn flagstones, a pebble here and there, and puddles
            if a > 0.3 { solid_block(#{ x: x + (e - 0.5) * 0.1, y: 0.005, z: z, w: 0.8 + a * 0.14, h: 0.05, d: 0.78 + e * 0.14, round: 0.02, turn: (a - 0.5) * 9, color: look.flag, look: "rock" }); }
            if e > 0.88 { for q in 0..2 { solid_can(#{ x: x + q * 0.2 - 0.1, y: 0.022, z: z + 0.1 - q * 0.12, w: 0.5 + a * 0.26 - q * 0.12, h: 0.03, d: 0.36 + e * 0.1, color: look.puddle, look: "water" }); } }
            if e < 0.18 { solid_ball(#{ x: c + 0.2 + a * 0.6, y: 0.05, z: r + 0.25, size: 0.12 + a * 0.08, color: look.earth, look: "rock" }); }
            if r > 0 && this.has_torch(r, c) { solid_can(#{ x: x, y: 0.5, z: r + 0.14, w: 0.09, h: 0.34, tilt: 18, color: "iron" }); solid_can(#{ x: x, y: 0.64, z: r + 0.2, w: 0.2, h: 0.12, top: 1.3, color: "iron" }); }
            continue;
        }
        if ch == 'w' { solid_block(#{ x: x, y: -0.02, z: z, w: 1.02, h: 0.06, d: 1.02, color: "deepwater", look: "water" }); if a > 0.7 { solid_can(#{ x: x, y: 0.03, z: z, w: 0.34, h: 0.03, color: "lily" }); } continue; }
        if ch == 'T' { make_chair(x, z); continue; }
        if ch == 'Z' { solid_can(#{ x: x, y: 0.02, z: z, w: 1.3, h: 0.07, color: "straw" }); continue; }
        // Rock. What nobody can see the sides of is only a plain top
        let seen = false;
        for d in [[1, 0], [0, 1], [0, -1], [-1, 0], [1, 1], [1, -1]] { let rr = r + d[0]; let cc = c + d[1]; if rr >= 0 && cc >= 0 && rr < rows && cc < cols { let o = this.b.land[rr][cc]; if this.b.open[rr][cc] == '.' || o == 'w' || o == 'c' || o == 'T' || o == 'Z' { seen = true; } } }
        if ch == 'c' {
            solid_block(#{ x: x, y: 0.12, z: z, w: 1.02, h: 0.36, d: 1.02, round: 0.12, color: look.hard, look: "rock" });
            for k in 0..4 { let q = k * 1.7 + a * 6.0; let tall = 1.0 - k * 0.16 + e * 0.3; solid_can(#{ x: x + sin(q) * 0.2, y: 0.2 + tall / 2.0, z: z + cos(q) * 0.2, w: 0.3 - k * 0.035, h: tall, top: 0.14, roll: sin(q) * 19, tilt: cos(q) * 17, color: if (r * 3 + c) % 4 < 2 { if k == 1 { "crystal2" } else { "crystal" } } else { if k == 1 { "crystal" } else { "crystal2" } }, look: if k == 0 { "glow" } else { "jelly" } }); }
            continue;
        }
        let hard = ch == '#';
        let h = 0.75 + (a - 0.5) * (if hard { 0.16 } else { 0.1 }) + if hard { 0.08 } else { 0.0 };
        let color = if hard { mix(look.hard, "#000000", e * 0.12) } else { mix(look.earth, look.earth2, e) };
        if !seen { solid_block(#{ x: x, y: h / 2.0 - 0.02, z: z, w: 1.0, h: h, d: 1.0, color: color, look: if hard { "stone" } else { "rock" } }); }
        else { solid_block(#{ x: x, y: h / 2.0 - 0.02, z: z, w: 1.04, h: h, d: 1.04, round: if hard { 0.07 } else { 0.15 }, turn: if hard { 0 } else { (e - 0.5) * 7 }, color: color, look: if hard { "stone" } else { "rock" } }); }
        if ch == 'g' { for k in 0..6 { let q = k * 2.2 + a * 5.0; solid_ball(#{ x: x + sin(q) * (0.12 + k * 0.05), y: h - 0.02, z: z + cos(q) * (0.12 + k * 0.045), size: 0.19 - (k % 3) * 0.035, color: if k % 2 == 0 { "gold" } else { "gold2" }, look: "glow" }); } if seen { for k in 0..3 { solid_ball(#{ x: x - 0.26 + k * 0.25, y: 0.35 + ((k * 7) % 3) * 0.18, z: z + 0.5, size: 0.17, color: "gold", look: "glow" }); } } }
        if ch == 'x' { solid_block(#{ x: x, y: h + 0.03, z: z, w: 0.52, h: 0.2, d: 0.36, round: 0.05, turn: 24, color: "wood", look: "wood" }); solid_block(#{ x: x, y: h + 0.05, z: z, w: 0.12, h: 0.2, d: 0.4, turn: 24, color: "gold", look: "glow" }); }
        if !hard && ch == 'e' && seen && e > 0.72 { let g = look.grows; if g == "mushroom" { for k in 0..2 { solid_can(#{ x: x + k * 0.26 - 0.1, y: h + 0.08, z: z + 0.12 - k * 0.2, w: 0.07, h: 0.2, color: "stem" }); solid_ball(#{ x: x + k * 0.26 - 0.1, y: h + 0.19, z: z + 0.12 - k * 0.2, w: 0.25 - k * 0.06, h: 0.15, d: 0.25 - k * 0.06, color: "capglow", look: "glow" }); } } else if g == "moss" { solid_ball(#{ x: x, y: h - 0.03, z: z + 0.1, w: 0.7, h: 0.16, d: 0.56, color: "moss", look: "grass" }); } else if g == "bones" { solid_can(#{ x: x, y: h + 0.03, z: z, w: 0.08, h: 0.5, roll: 90, turn: a * 180, color: "bone" }); } else { solid_can(#{ x: x, y: h + 0.1, z: z, w: 0.2, h: 0.34, top: 0.1, color: "crystal2", look: "jelly", roll: 14 }); } }
    } }
}
fn has_torch(r, c) { for t in this.b.torches { if t[0] == r && t[1] == c { return true; } } false }
fn make_door(x, z, look) {
    solid_block(#{ x: x, y: 0.02, z: z, w: 1.0, h: 0.1, d: 1.1, color: "step", look: "stone" });
    for s in [-0.62, 0.62] { solid_can(#{ x: x + s, y: 0.8, z: z + 0.35, w: 0.36, h: 1.7, color: look.hard, look: "stone" }); solid_can(#{ x: x + s, y: 1.72, z: z + 0.35, w: 0.44, h: 0.16, color: "iron" }); solid_ball(#{ x: x + s, y: 1.9, z: z + 0.35, size: 0.26, color: "daylight", look: "glow" }); }
    // Stairs through the rock, up to the grass and the day outside
    for k in 0..5 { solid_block(#{ x: x, y: 0.06 + k * 0.08, z: z - 0.72 - k * 0.36, w: 1.38, h: 0.16 + k * 0.16, d: 0.38, round: 0.03, color: mix("step", "daylight", k * 0.17), look: "stone" }); }
    solid_block(#{ x: x, y: 0.42, z: z - 3.1, w: 1.44, h: 0.92, d: 1.5, round: 0.05, color: "#4a8c36", look: "glow" });
    for k in 0..3 { solid_can(#{ x: x + [0.0, 0.1, -0.06][k], y: 0.89, z: z - 2.55 - k * 0.42, w: 0.42, h: 0.05, d: 0.32, color: "#d8cfa0", look: "glow" }); }
    for k in 0..6 { let s = if k % 2 == 0 { 1 } else { -1 }; solid_ball(#{ x: x + s * (0.42 + (k % 3) * 0.08), y: 0.95, z: z - 2.6 - k * 0.2, size: 0.15, color: ["#ff8fb8", "#ffffff", "#ffd84a"][k % 3], look: "glow" }); }
    for s in [-1, 1] { solid_ball(#{ x: x + s * 0.62, y: 1.0, z: z - 3.6, w: 0.7, h: 0.6, d: 0.6, color: "#2f6b2c", look: "glow" }); }
}
fn make_chair(x, z) {
    solid_block(#{ x: x, y: 0.07, z: z + 0.1, w: 1.25, h: 0.16, d: 1.25, round: 0.05, color: "rug" });
    solid_block(#{ x: x, y: 0.34, z: z, w: 0.86, h: 0.42, d: 0.8, round: 0.08, color: "throne", look: "stone" });
    solid_block(#{ x: x, y: 0.95, z: z - 0.34, w: 0.9, h: 1.3, d: 0.2, round: 0.08, color: "throne", look: "stone" });
    solid_block(#{ x: x, y: 0.95, z: z - 0.23, w: 0.64, h: 0.95, d: 0.08, round: 0.06, color: "velvet" });
    solid_block(#{ x: x, y: 0.57, z: z + 0.05, w: 0.68, h: 0.1, d: 0.6, round: 0.05, color: "velvet" });
    for s in [-0.44, 0.44] { solid_block(#{ x: x + s, y: 0.64, z: z + 0.04, w: 0.14, h: 0.22, d: 0.7, round: 0.05, color: "throne", look: "stone" }); solid_can(#{ x: x + s * 0.9, y: 1.76, z: z - 0.34, w: 0.2, h: 0.42, top: 0.05, color: "gold" }); }
    solid_ball(#{ x: x, y: 1.6, z: z - 0.24, size: 0.2, color: "ruby", look: "glow" });
}
// One square of a room. Its floor says which, and what stands there differs from square to square
fn make_room(k, r, c, x, z) {
    let v = (r * 2 + c) % 4;
    solid_block(#{ x: x, y: 0.03, z: z, w: 1.0, h: 0.1, d: 1.0, round: 0.02, color: if (r + c) % 2 == 0 { "floor " + k } else { mix("floor " + k, "#000000", 0.16) }, look: if k == "w" || k == "l" { "wood" } else { "stone" } });
    switch k {
        "n" => {
            solid_can(#{ x: x, y: 0.1, z: z, w: 0.92, h: 0.14, color: "straw" });
            for q in 0..7 { let a = q * 0.9 + v; solid_ball(#{ x: x + sin(a) * 0.38, y: 0.16, z: z + cos(a) * 0.38, w: 0.3, h: 0.17, d: 0.2, turn: a * 57.3, color: if q % 2 == 0 { "straw" } else { "straw2" } }); }
            solid_ball(#{ x: x, y: 0.17, z: z + 0.09, w: 0.62, h: 0.2, d: 0.5, color: "bed" + v % 2 });
            solid_block(#{ x: x, y: 0.24, z: z - 0.2, w: 0.36, h: 0.12, d: 0.2, round: 0.05, color: "pillow" });
        }
        "s" => {
            if v < 2 { solid_can(#{ x: x, y: 0.2, z: z, w: 0.16, h: 0.3, color: "stem" }); solid_ball(#{ x: x, y: 0.4, z: z, w: 0.74, h: 0.32, d: 0.74, color: "cap" + v }); for q in 0..4 { let a = q * 1.6; solid_ball(#{ x: x + sin(a) * 0.2, y: 0.52, z: z + cos(a) * 0.2, size: 0.1, color: "light" }); } }
            else if v == 2 { solid_can(#{ x: x, y: 0.26, z: z, w: 0.66, h: 0.4, round: 0.1, color: "iron" }); solid_can(#{ x: x, y: 0.45, z: z, w: 0.54, h: 0.05, color: "soup", look: "glow" }); solid_ball(#{ x: x + 0.1, y: 0.48, z: z, size: 0.12, color: "soup2", look: "glow" }); }
            else { solid_can(#{ x: x, y: 0.28, z: z, w: 0.8, h: 0.08, color: "wood", look: "wood" }); solid_can(#{ x: x, y: 0.15, z: z, w: 0.16, h: 0.24, color: "wood", look: "wood" }); solid_can(#{ x: x + 0.14, y: 0.35, z: z, w: 0.3, h: 0.07, top: 1.3, color: "light" }); solid_ball(#{ x: x + 0.14, y: 0.42, z: z, size: 0.18, color: "cap0" }); solid_can(#{ x: x - 0.2, y: 0.41, z: z + 0.08, w: 0.13, h: 0.2, color: "gold" }); }
        }
        "g" => {
            if v == 0 { solid_can(#{ x: x, y: 0.12, z: z, w: 0.78, h: 0.12, color: "velvet" }); solid_ball(#{ x: x, y: 0.2, z: z, w: 0.6, h: 0.2, d: 0.6, color: "cushion" }); }
            else if v == 1 { solid_can(#{ x: x, y: 0.42, z: z, w: 0.12, h: 0.7, color: "wood", look: "wood" }); solid_ball(#{ x: x, y: 0.7, z: z, w: 0.5, h: 0.62, d: 0.46, color: "sack" }); solid_block(#{ x: x, y: 0.72, z: z + 0.24, w: 0.24, h: 0.05, d: 0.04, roll: 14, color: "bad" }); for s in [-0.09, 0.09] { solid_ball(#{ x: x + s, y: 0.82, z: z + 0.2, size: 0.07, color: "ink" }); } }
            else if v == 2 { solid_can(#{ x: x, y: 0.12, z: z, w: 0.7, h: 0.12, color: "velvet" }); solid_ball(#{ x: x, y: 0.2, z: z, w: 0.54, h: 0.2, d: 0.54, color: "cushion2" }); }
            else { for s in [-0.3, 0.3] { solid_can(#{ x: x + s, y: 0.5, z: z, w: 0.09, h: 0.9, color: "wood", look: "wood" }); } solid_can(#{ x: x, y: 0.92, z: z, w: 0.09, h: 0.72, roll: 90, color: "wood", look: "wood" }); solid_can(#{ x: x, y: 0.55, z: z, w: 0.46, h: 0.07, tilt: 90, color: "gold" }); solid_can(#{ x: x, y: 0.55, z: z + 0.04, w: 0.16, h: 0.07, tilt: 90, color: "gold2" }); }
        }
        "w" => {
            if v % 2 == 0 { solid_block(#{ x: x, y: 0.36, z: z, w: 0.86, h: 0.1, d: 0.56, round: 0.03, color: "wood", look: "wood" }); for s in [-0.34, 0.34] { solid_block(#{ x: x + s, y: 0.2, z: z, w: 0.1, h: 0.28, d: 0.46, color: "wood", look: "wood" }); } solid_can(#{ x: x - 0.18, y: 0.45, z: z, w: 0.3, h: 0.07, color: "brass" }); solid_can(#{ x: x - 0.18, y: 0.48, z: z, w: 0.12, h: 0.07, color: "iron" }); solid_can(#{ x: x + 0.22, y: 0.52, z: z, w: 0.07, h: 0.26, color: "bad" }); }
            else { solid_can(#{ x: x, y: 0.42, z: z - 0.05, w: 0.66, h: 0.13, tilt: 72, color: "brass" }); for q in 0..8 { let a = q * 0.785; solid_block(#{ x: x + sin(a) * 0.35, y: 0.42 + cos(a) * 0.33, z: z - 0.05 - cos(a) * 0.1, w: 0.14, h: 0.14, d: 0.12, roll: a * 57.3, round: 0.02, color: "brass" }); } solid_can(#{ x: x, y: 0.44, z: z + 0.02, w: 0.22, h: 0.13, tilt: 72, color: "iron" }); solid_can(#{ x: x + 0.28, y: 0.13, z: z + 0.28, w: 0.26, h: 0.1, color: "iron" }); }
        }
        "l" => {
            if v % 2 == 0 { solid_block(#{ x: x, y: 0.55, z: z - 0.18, w: 0.92, h: 1.0, d: 0.36, round: 0.03, color: "wood", look: "wood" }); for s in 0..3 { for q in 0..5 { solid_block(#{ x: x - 0.32 + q * 0.16, y: 0.25 + s * 0.3, z: z + 0.0, w: 0.11, h: 0.2 + ((q + s) % 3) * 0.025, d: 0.14, color: ["book0", "book1", "book2", "gold"][(q * 3 + s + v) % 4] }); } } }
            else { solid_can(#{ x: x, y: 0.26, z: z, w: 0.14, h: 0.4, color: "wood", look: "wood" }); solid_block(#{ x: x, y: 0.5, z: z, w: 0.6, h: 0.07, d: 0.44, tilt: 24, round: 0.02, color: "wood", look: "wood" }); for s in [-0.14, 0.14] { solid_block(#{ x: x + s, y: 0.56, z: z, w: 0.26, h: 0.04, d: 0.34, tilt: 24, roll: s * -50, color: "light" }); } solid_can(#{ x: x + 0.36, y: 0.24, z: z + 0.3, w: 0.09, h: 0.3, color: "light" }); solid_can(#{ x: x + 0.36, y: 0.45, z: z + 0.3, w: 0.08, h: 0.16, top: 0.1, color: "flame", look: "glow" }); }
        }
        _ => { for q in 0..3 { let a = q * 2.1 + v; solid_can(#{ x: x + sin(a) * 0.36, y: 0.09, z: z + cos(a) * 0.36, w: 0.15, h: 0.04, color: "gold" }); } }
    }
}

fn draw_traps() {
    let now = this.b.time;
    for t in this.b.traps {
        if (t.c - this.cx).abs() > 5.6 || t.r - this.cz > 5.5 || this.cz - t.r > 9.0 { continue; }
        let x = t.c + 0.5; let z = t.r + 0.5;
        let since = now - t.hit; let ready = t.rest <= 0.0;
        switch t.kind {
            "slime" => { let g = if ready { 1.0 } else { 0.62 }; solid_can(#{ x: x, y: 0.05, z: z, w: 0.92 * g, h: 0.07, color: if ready { "slime" } else { "slime2" }, look: "jelly" }); for k in 0..3 { let a = k * 2.1 + t.c; solid_can(#{ x: x + sin(a) * 0.36 * g, y: 0.05, z: z + cos(a) * 0.36 * g, w: 0.34 * g, h: 0.08, color: if ready { "slime" } else { "slime2" }, look: "jelly" }); } if ready { solid_ball(#{ x: x - 0.12, y: 0.09, z: z + 0.1, size: 0.13 + wave(2.0, t.c) * 0.02, color: "slime", look: "glow" }); } }
            "tickle" => {
                solid_can(#{ x: x, y: 0.05, z: z, w: 0.56, h: 0.08, color: "brass" });
                let swing = if since < 2.6 { sin(since * 16.0) * 34.0 } else if ready { wave(1.6, t.r) * 7.0 } else { 0.0 };
                let a = swing / 57.3; let up = if ready || since < 2.6 { 1.0 } else { 0.35 };
                solid_can(#{ x: x, y: 0.24, z: z, w: 0.07, h: 0.36, color: "brass" });
                solid_ball(#{ x: x + sin(a) * 0.55 * up, y: 0.4 + cos(a) * 0.42 * up, z: z, w: 0.27, h: 0.8 * up, d: 0.09, roll: swing, color: "trap tickle" });
                solid_ball(#{ x: x + sin(a) * 0.72 * up, y: 0.4 + cos(a) * 0.6 * up, z: z + 0.03, w: 0.15, h: 0.4 * up, d: 0.07, roll: swing, color: "light" });
            }
            "spring" => {
                let up = if since < 0.35 { 0.75 } else if ready { 0.03 } else { 0.42 * limit(t.rest / 10.0, 0.0, 1.0) + 0.03 };
                if up > 0.1 { for k in 0..4 { solid_can(#{ x: x, y: up * (k + 0.5) / 4.0, z: z, w: 0.4, h: 0.05, tilt: 10, color: "iron" }); } }
                solid_block(#{ x: x, y: up + 0.03, z: z, w: 0.84, h: 0.08, d: 0.84, round: 0.03, color: "trap spring" });
                for k in [-1, 1] { solid_block(#{ x: x + k * 0.13, y: up + 0.075, z: z - 0.08, w: 0.4, h: 0.02, d: 0.1, turn: k * -45, color: "light" }); } solid_block(#{ x: x, y: up + 0.075, z: z + 0.14, w: 0.1, h: 0.02, d: 0.4, color: "light" });
            }
            "gust" => {
                solid_can(#{ x: x, y: 0.04, z: z, w: 0.84, h: 0.08, color: "iron" }); solid_can(#{ x: x, y: 0.07, z: z, w: 0.68, h: 0.06, color: "hole" });
                let spin = if ready { this.b.time * 70.0 } else if since < 1.5 { since * 900.0 } else { 0.0 };
                for k in 0..2 { solid_block(#{ x: x, y: 0.11, z: z, w: 0.62, h: 0.04, d: 0.15, turn: spin + k * 90, round: 0.02, color: "trap gust" }); }
                if since < 1.2 { for k in 0..5 { let a = k * 1.26 + since * 5.0; solid_ball(#{ x: x + sin(a) * (0.4 + since * 1.6), y: 0.4 + k * 0.1, z: z + cos(a) * (0.4 + since * 1.6), size: 0.3 * (1.3 - since), color: fade("light", 0.4) }); } }
            }
            _ => {
                let name = if ready { "fake chest" } else { "sprung chest" }; if model(name) { draw_chest(0, 0, 0, 0.74, if ready { 0.0 } else { 0.9 }, "wood", "gold"); end_model(); }
                solid_model(name, #{ x: x, y: 0.02, z: z });
                if ready { solid_block(#{ x: x, y: 0.36, z: z + 0.25, w: 0.14, h: 0.17, d: 0.06, color: "gold2", look: "glow" }); for s in [-0.13, 0.13] { solid_ball(#{ x: x + s, y: 0.5, z: z + 0.2, size: 0.07, color: "ink" }); } }
                else if since < 2.0 { solid_ball(#{ x: x, y: 0.62 + since * 0.1, z: z + 0.1, w: 0.5, h: 0.34, d: 0.4, color: "cream" }); }
            }
        }
    }
}

fn mood_of(t) {
    switch t.does {
        "sleep" => if t.till > 0.0 { "asleep" } else { "sleepy" }, "dizzy" => "dizzy", "sulk" | "quarrel" | "scare" => "angry", "eat" => "joy", "held" => "surprised", "grumble" => if t.till > 0.0 { "joy" } else { "happy" },
        _ => if t.kind == "mope" { "sad" } else if t.mood < 25.0 { "sad" } else if t.mood > 74.0 { "happy" } else if t.kind == "grumbler" { "angry" } else if t.food < 25.0 { "worried" } else { "happy" }
    }
}
fn draw_all() {
    let now = this.b.time;
    let won = this.phase == "won";
    // You, on the chair
    let chair = this.b.chair;
    solid_goo(#{ name: "scowl", x: chair[1] + 0.5, y: 0.62, z: chair[0] + 0.56, size: 0.56, color: "scowl", eyes: "slits", mood: if won { "joy" } else if this.b.here > 0 { "angry" } else { "happy" }, wears: ["horns", "cape"] });
    if this.b.snorer != () {
        let z = this.b.snorer; let up = this.b.awake > 0.0;
        solid_goo(#{ name: "snorer", x: z[1] + 1.0, y: 0.04, z: z[0] + 1.2, w: 2.0, h: 1.7 + wave(0.9, 0) * 0.07, color: "snorer", mood: if up { "angry" } else { "asleep" }, wears: ["horns", "beanie"], marks: "spots", mark: "straw", loose: if up { 2.0 } else { 0.6 } });
    }
    for i in 0..this.b.all.len() {
        let t = this.b.all[i];
        if (t.x - this.cx).abs() > 5.8 || t.z - this.cz > 5.8 || this.cz - t.z > 9.4 { if t.does != "held" { continue; } }
        if t.who == "hero" { this.draw_hero(t, now); continue; }
        if t.who == "nub" {
            let dig = t.does == "dig" && t.to == () && now - t.struck < 0.35;
            solid_goo(#{ name: "g" + t.id, x: t.x, y: if dig { wave(13.0, t.id) * 0.05 + 0.05 } else { 0.0 }, z: t.z, size: t.size, color: "nub", turn: t.turn + if dig { wave(13.0, t.id) * 14.0 } else { 0.0 }, mood: if this.b.awake > 0.0 { "worried" } else { "happy" }, wears: if t.does == "dig" { ["helmet", "pickaxe"] } else { ["helmet"] } });
            continue;
        }
        let x = t.x; let y = 0.0; let z = t.z; let turn = t.turn; let roll = 0.0;
        switch t.does {
            "held" => {
                y = 1.5 + wave(3.0, 0) * 0.06; roll = wave(5.0, 0) * 12.0; turn = 0.0;
                if this.press != () && this.press.moved && this.press.goo == t.id { let p = on_ground(this.press.nx, this.press.ny, 0.0); if p != () { x = p.x; z = p.z; solid_can(#{ x: x, y: 0.06, z: z, w: 0.8, h: 0.04, color: fade("gold", 0.6), look: "glow" }); } } else if this.cur != () { x = this.cur[0]; z = this.cur[1]; }
            }
            "arrive" => { y = -0.6 * limit((t.till - now) / 1.6, 0.0, 1.0); turn = 0.0; }
            "sleep" => { if t.till > 0.0 { y = 0.16; turn = 0.0; } }
            "scare" => { let k = (now - t.struck) / 0.35; if k < 1.0 && t.to == () { let a = t.turn / 57.296; let s = sin(k * 3.14); x += sin(a) * s * 0.3; z += cos(a) * s * 0.3; y = s * 0.24; } }
            "quarrel" => { y = max(wave(9.0, t.id), 0.0) * 0.12; }
            "grumble" => { if t.till > 0.0 { y = 0.2; turn = wave(1.4, t.id) * 40.0; } }
            "work" => { if t.till > 0.0 { turn = if t.kind == "tut" { 170.0 } else { wave(2.0, t.id) * 60.0 }; if t.kind == "tut" { turn = wave(0.6, t.id) * 30.0; } } }
            "sulk" => { turn = 150.0; }
            _ => {}
        }
        let size = t.size * (1.0 + t.lv.floor() * 0.06);
        solid_goo(#{ name: "g" + t.id, x: x, y: y, z: z, w: size, h: size * if t.kind == "mope" { 0.86 } else if t.kind == "snicker" { 1.12 } else { 1.0 }, color: color_of(t.kind), eyes: eyes_of(t.kind), mood: if won { "joy" } else { mood_of(t) }, turn: turn, roll: roll, wears: wears_of(t.kind) });
        if t.does == "dizzy" { for k in 0..3 { let a = now * 4.0 + k * 2.1; solid_star(#{ x: x + sin(a) * 0.34, y: size + 0.3, z: z + cos(a) * 0.34, w: 0.2, h: 0.2, d: 0.07, color: "gold", look: "glow" }); } }
        if t.does == "quarrel" { solid_ball(#{ x: x, y: size + 0.42, z: z, w: 0.5, h: 0.3, d: 0.3, color: "cloud" }); solid_ball(#{ x: x + 0.16, y: size + 0.5, z: z, size: 0.3, color: "cloud" }); }
    }
}
fn draw_hero(t, now) {
    let x = t.x; let y = 0.0; let z = t.z; let roll = 0.0; let tilt = 0.0; let turn = t.turn; let mood = "happy";
    switch t.does { "enter" => { if now < t.till - 0.4 { return; } } "flee" => { mood = "worried"; y = wave(14.0, t.id).abs() * 0.16; } "leave" => { mood = "joy"; } "grab" => { mood = "joy"; y = wave(8.0, t.id).abs() * 0.1; } "announce" => { turn = 0.0; mood = "joy"; } _ => { if now - t.struck < 0.4 { mood = "surprised"; } } }
    if t.trick == "slime" && t.stop > now { let k = limit((t.stop - now) / 1.7, 0.0, 1.0); roll = if k > 0.75 { (1.0 - k) * 4.0 * 90.0 } else if k < 0.2 { k * 5.0 * 90.0 } else { 90.0 }; turn += (k * 700.0); y = 0.12; mood = "dizzy"; }
    if t.trick == "tickle" && t.stop > now { mood = "joy"; roll = wave(16.0, t.id) * 14.0; y = wave(12.0, 1.0).abs() * 0.12; }
    if t.trick == "chest" && t.stop > now { mood = "none"; }
    if t.fly != () { mood = "surprised"; if t.fly.high { y = sin(min(t.fly.age, 1.0) * 3.14) * 2.3; tilt = t.fly.age * 360.0; } else { y = 0.25 + sin(min(t.fly.age, 1.0) * 3.14) * 0.5; turn = t.fly.age * 900.0; } }
    solid_goo(#{ name: "g" + t.id, x: x, y: y, z: z, size: t.size, color: if now - t.struck < 0.12 { "light" } else { hero_color(t.kind) }, eyes: "round", mood: mood, turn: turn, roll: roll, tilt: tilt, wears: hero_wears(t.kind) });
    if mood == "none" { solid_ball(#{ x: x, y: y + t.size * 0.55, z: z + t.size * 0.42, w: t.size * 0.85, h: t.size * 0.7, d: 0.3, color: "cream" }); solid_ball(#{ x: x + 0.06, y: y + t.size * 0.62, z: z + t.size * 0.62, size: 0.13, color: "ruby" }); }
    if t.loot > 0 { solid_ball(#{ x: x, y: t.size + 0.42, z: z, w: 0.42, h: 0.4, d: 0.38, color: "sack" }); solid_ball(#{ x: x, y: t.size + 0.63, z: z, size: 0.16, color: "gold", look: "glow" }); }
}

fn draw_marks() {
    this.look_there();
    for m in this.b.marks { if (m[1] - this.cx).abs() < 5.6 { let s = on_screen(m[1] + 0.5, 0.8, m[0] + 0.5); if s != () && s.y > 0.1 && s.y < 1.45 { let w = 0.088 + s.y * 0.012; frame(s.x - w / 2.0, s.y - w * 0.4, w, w * 0.8, 0.02, 0.008, "mark"); picture("pick", s.x - 0.026, s.y - 0.026, 0.052, 0.052, "light", wave(3.0, m[1]) * 8.0); } } }
    let now = this.b.time; let said = [];
    for t in this.b.all {
        if (t.x - this.cx).abs() > 5.4 || t.who == "nub" { continue; }
        let s = on_screen(t.x, t.size + 0.36 + (if t.loot != () && t.loot > 0 { 0.4 } else { 0.0 }) + if t.does == "held" { 1.5 } else { 0.0 }, t.z);
        if s == () || s.y < 0.2 || s.y > 1.36 || s.x < 0.0 || s.x > 1.0 { continue; }
        if t.who == "hero" && t.does != "enter" && t.does != "flee" {
            let w = 0.085; plain_rect(s.x - w / 2.0 - 0.004, s.y - 0.004, w + 0.008, 0.021, 0.01, "shade"); plain_rect(s.x - w / 2.0, s.y, max(w * t.pluck / t.most, 0.008), 0.013, 0.006, "hero bar");
        }
        if t.who == "goo" && t.says_till <= now {
            if t.does == "sleep" && t.till > 0.0 { text("z", s.x + 0.02, s.y - 0.01 + wave(2.0, t.id) * 0.008, 0.045, "light"); }
            else if t.food < 25.0 && t.does != "eat" { picture("snack", s.x - 0.022, s.y - 0.03, 0.044, 0.044, "light", 0); }
            else if t.does == "quarrel" { text("#!?*", s.x, s.y - 0.02, 0.04, "bad"); }
            if t.quick > now { sign("bolt", s.x + 0.028, s.y - 0.012, 0.032, 0.036, "gold"); }
        }
        if t.says_till > now { let w = min(t.says.len() * 0.0165 + 0.04, 0.62); let left = limit(s.x - w / 2.0, 0.015, 0.985 - w); let clear = true; for q in said { if (q[2] - s.y).abs() < 0.062 && left < q[0] + q[1] && q[0] < left + w { clear = false; break; } } if !clear { continue; } said.push([left, w, s.y]); rect(left, s.y - 0.066, w, 0.054, 0.024, "bubble"); picture("tail", s.x - 0.012, s.y - 0.018, 0.024, 0.018, "light", 0); text(t.says, left + w / 2.0, s.y - 0.038, fits(t.says, w - 0.012, 0.031), "ink"); }
    }
    if this.b.snorer != () { let z = this.b.snorer; let s = on_screen(z[1] + 1.4, 2.5, z[0] + 0.8); if s != () && s.y > 0.2 && s.y < 1.36 { if this.b.awake > 0.0 { text("GRRR!", s.x, s.y, 0.07, "bad"); } else { text("Zzz", s.x + 0.03, s.y + wave(0.9, 0) * 0.012, 0.055, "light"); let w = 0.12; if this.b.noise > 2.0 { plain_rect(s.x - w / 2.0, s.y + 0.035, w, 0.018, 0.009, "shade"); plain_rect(s.x - w / 2.0 + 0.003, s.y + 0.038, max((w - 0.006) * min(this.b.noise / 60.0, 1.0), 0.008), 0.012, 0.006, "torch"); } } } }
    if this.cur != () {
        let r = this.cur[1].floor(); let c = this.cur[0].floor(); let up = if this.inside(r.to_int(), c.to_int()) && this.b.open[r.to_int()][c.to_int()] != '.' { 0.78 } else { 0.05 };
        let s = on_screen(c + 0.5, up, r + 0.5); if s != () { let w = 0.112 + wave(4.0, 0) * 0.004; frame(s.x - w / 2.0, s.y - w * 0.42, w, w * 0.84, 0.022, 0.011, "light"); }
    }
}

/* ---- What's around the view ---- */

fn draw_hud() {
    let b = this.b; let goos = 0; for t in b.all { if t.who == "goo" { goos += 1; } }
    let most = this.room_for_coins();
    rect(0.018, 0.02, 0.32, 0.085, 0.042, "shade"); picture("coin", 0.03, 0.032, 0.06, 0.06, "light", 0); let words = b.coins + "/" + most; text(words, 0.215, 0.064, fits(words, 0.22, 0.046), if b.coins >= most { "gold" } else { "light" });
    rect(0.35, 0.02, 0.215, 0.085, 0.042, "shade"); goo(#{ x: 0.36, y: 0.033, size: 0.055, color: "grumbler", eyes: "slits", mood: if b.mood < 40.0 { "sad" } else if b.mood < 58.0 { "worried" } else { "joy" }, loose: 0 }); text(goos + "/" + min(b.count.n, max(b.m.most, goos)), 0.49, 0.064, 0.046, "light");
    let g = this.goal_now();
    if g != () && this.phase == "play" { let a = this.along(g); let words = g.says + if a[1] > 1 { "  " + a[0] + "/" + a[1] } else { "" }; rect(0.018, 0.12, 0.73, 0.075, 0.037, "shade"); sign("star", 0.03, 0.131, 0.052, 0.052, "gold"); text_left(words, 0.095, 0.159, fits(words, 0.63, 0.042), "light"); }
    if this.phase != "play" { return; }
    this.draw_mini();
    if this.talking() { return; }
    if this.loud != () && this.tray != "who" { this.draw_loud(); }
    if this.tray == "who" { this.draw_who(); return; }
    for q in this.spots() {
        let mid = q.x + q.w / 2.0;
        switch q.id {
            "still" => { rect(q.x, q.y, q.w, q.h, 0.035, if this.still { "good" } else { "button" }); if this.still { picture("play", mid - 0.02, q.y + 0.028, 0.044, 0.044, "light", 0); } else { for k in 0..2 { rect(mid - 0.024 + k * 0.029, q.y + 0.027, 0.018, 0.046, 0.005, "light"); } } }
            "quick" => { rect(q.x, q.y, q.w, q.h, 0.035, if this.quick { "good" } else { "button" }); for k in 0..2 { picture("play", mid - 0.034 + k * 0.03, q.y + 0.031, 0.036, 0.038, "light", 0); } }
            "map" => { draw_map_button(#{ x: q.x, y: q.y - 0.006, w: 0.112, h: 0.106 }); }
            "dig" | "rooms" | "traps" | "who" | "bell" => { this.draw_tab(q, mid); }
            "poke" | "back" => {}
            _ => { this.draw_choice(q, mid); }
        }
    }
    if this.held > 0 { this.draw_held(); }
    if this.still { rect(0.15, 0.46, 0.6, 0.085, 0.042, "shade"); text("Paused. Orders still work", 0.45, 0.503, 0.038, "light"); }
    this.draw_note(if this.cards().len() > 0 { 1.115 } else { 1.315 });
}
fn draw_tab(q, mid) {
    let on = switch q.id { "dig" => this.tool == "dig", "bell" => false, "who" => false, _ => this.tray == q.id };
    rect(q.x, q.y, q.w, q.h, 0.034, if on { "gold" } else { "tab" });
    let y = q.y + 0.012;
    switch q.id {
        "dig" => { picture("pick", mid - 0.047, y, 0.094, 0.094, "light", 0); }
        "rooms" => { picture("nest", mid - 0.046, y, 0.092, 0.092, "light", 0); }
        "traps" => { picture("spring", mid - 0.046, y, 0.092, 0.092, "light", 0); }
        "who" => { goo(#{ x: mid - 0.05, y: y + 0.008, size: 0.076, color: "grumbler", eyes: "slits", mood: "angry", loose: 0 }); goo(#{ x: mid - 0.002, y: y + 0.034, size: 0.052, color: "snicker", eyes: "one", loose: 0 }); }
        _ => { picture("bell", mid - 0.043, y + 0.002, 0.086, 0.086, "light", if this.b.here > 0 { wave(9.0, 0) * 14.0 } else { 0.0 }); }
    }
    let words = switch q.id { "dig" => "Dig", "rooms" => "Rooms", "traps" => "Traps", "who" => "Goos", _ => if this.b.goal < this.b.m.after { "Quiet" } else if this.b.here > 0 { this.b.here + " here" } else { minutes(this.b.next + 0.9) } };
    text(words, mid, q.y + 0.136, 0.036, if on { "ink" } else { "light" });
}
fn draw_choice(q, mid) {
    let k = q.id.sub_string(5); let on = this.tool == q.id;
    let price = if k == "x" { 0 } else if q.id[0] == 'r' { room_price(k) } else { this.price_of(k) };
    let can = this.b.coins >= price;
    rect(q.x, q.y, q.w, q.h, 0.028, if on { "gold" } else if can { "card" } else { "cardlow" });
    let size = min(q.w * 0.66, 0.088);
    picture(if q.id[0] == 'r' { switch k { "n" => "nest", "s" => "snack", "g" => "grumble", "w" => "gear", "l" => "book", "h" => "heap", _ => "broom" } } else { k }, mid - size / 2.0, q.y + 0.008 + (0.088 - size) / 2.0, size, size, "light", 0);
    let words = if k == "x" { "Take up" } else if q.id[0] == 'r' { room_short(k) } else { switch k { "chest" => "Fake Chest", _ => trap_name(k) } };
    text(words, mid, q.y + 0.116, fits(words, q.w - 0.018, 0.031), if on { "ink" } else { "light" });
    if k == "x" { text("half back", mid, q.y + 0.157, fits("half back", q.w - 0.01, 0.03), if on { "ink" } else { "light" }); return; }
    picture("coin", mid - 0.04, q.y + 0.14, 0.034, 0.034, "light", 0); text_left(price, mid + 0.002, q.y + 0.158, 0.037, if on { "ink" } else if can { "light" } else { "warn" });
}
fn doing(t) {
    switch t.does { "sleep" => "Off to bed", "eat" => "Off for a snack", "grumble" => "Off to grumble", "work" => if t.kind == "tut" { "Reading" } else { "Fixing traps" }, "scare" => "Scaring somebody", "dizzy" => "Seeing stars", "sulk" => "Sulking", "quarrel" => "Having a row",
        _ => if t.food < 38.0 { "Hungry" } else if t.rest < 30.0 { "Tired" } else if t.mood < 40.0 { "Fed up" } else { "Dangling" } }
}
fn draw_held() {
    let i = this.find(this.held); if i < 0 { return; }
    let t = this.b.all[i];
    rect(0.02, 1.2, 0.962, 0.19, 0.035, "shade");
    goo(#{ name: "held", x: 0.035, y: 1.235, size: 0.11, color: color_of(t.kind), eyes: eyes_of(t.kind), mood: if t.mood < 35.0 { "sad" } else { "surprised" } });
    text_left(t.name, 0.165, 1.237, fits(t.name, 0.2, 0.05), "light"); text_left(title(t.kind) + if t.lv >= 1.0 { ", scary " + t.lv.floor().to_int() } else { "" }, 0.165, 1.28, 0.032, "soft");
    let names = ["Mood", "Fed", "Rested"]; let part = [t.mood, t.food, t.rest];
    for k in 0..3 { text_left(names[k], 0.165 + k * 0.125, 1.32, 0.028, "light"); bar(part[k] / 100.0, 0.165 + k * 0.125, 1.338, 0.112, 0.024, if part[k] < 30.0 { "bad" } else { "good" }); }
    for q in this.cards() { draw_button(q, q.label, if q.id == "poke" { "button" } else { "off" }, true); }
}
fn draw_loud() {
    let l = this.loud; let up = min(l.age * 5.0, 1.0) * min((4.6 - l.age) * 4.0, 1.0);
    let y = 0.215 - (1.0 - up) * 0.05;
    rect(0.018, y, 0.735, 0.19, 0.035, fade("bubble", up));
    if up < 0.6 { return; }
    goo(#{ name: "loud", x: 0.035, y: y + 0.035, size: 0.12, color: hero_color(l.kind), mood: "joy" });
    text_left(l.name, 0.175, y + 0.038, fits(l.name, 0.56, 0.042), "ink");
    text_box(l.words, 0.175, y + 0.06, 0.56, 0.12, 0.036, "ink");
}
// Everybody there is, what they like, and what they do
fn draw_who() {
    rect(0.03, 0.12, 0.94, 1.36, 0.06, "shade"); rect(0.045, 0.135, 0.91, 1.33, 0.05, "panel");
    text("Who would live here?", 0.5, 0.195, 0.058, "ink");
    for i in 0..6 {
        let k = kinds()[i]; let y = 0.25 + i * 0.185; let here = this.count_kind(k); let knows = this.b.m.kinds.contains(k);
        rect(0.065, y, 0.87, 0.175, 0.035, if here > 0 { "here" } else { "nothere" });
        goo(#{ x: 0.085, y: y + 0.035, size: 0.11, color: if knows { color_of(k) } else { "off" }, eyes: eyes_of(k), mood: if !knows { "asleep" } else if k == "mope" { "sad" } else if here > 0 { "joy" } else { "angry" } });
        text_left(title(k) + if here > 0 { "  x" + here } else { "" }, 0.22, y + 0.038, 0.046, "ink");
        let likes = "Likes: " + likes(k); let does = does(k) + if rival(k) != "" { ". Not near " + title(rival(k)) + "s" } else { "" };
        if !knows { text_left("Lives in other lairs", 0.22, y + 0.09, 0.036, "ink2"); continue; }
        text_left(likes, 0.22, y + 0.085, fits(likes, 0.62, 0.036), "ink"); text_left(does, 0.22, y + 0.132, fits(does, 0.68, 0.034), "ink2");
        if this.pleased(k) { sign("check", 0.865, y + 0.05, 0.05, 0.05, "good"); }
    }
    text("They come by themselves to a free bed", 0.5, 1.4, 0.038, "ink");
}
fn draw_mini() {
    let m = mini_box(); let rows = this.b.land.len(); let cols = this.b.land[0].len();
    rect(m[0] - 0.01, m[1] - 0.01, m[2] + 0.02, m[3] + 0.02, 0.02, "shade");
    let w = m[2] / cols; let h = m[3] / rows;
    for p in this.mini { plain_rect(m[0] + p[1] * w, m[1] + p[0] * h, p[2] * w + 0.0006, p[4] * h + 0.0008, p[3]); }
    for t in this.b.all { if t.who == "nub" { continue; } let s = if t.who == "hero" { 0.018 } else { 0.012 }; let x = m[0] + t.x * w - s / 2.0; let y = m[1] + t.z * h - s / 2.0; if t.who == "hero" { plain_triangle(x, y, s, s, "hero bar"); } else { plain_rect(x, y, s, s, 0.003, "light"); } }
    let x = limit(m[0] + (this.cx - 4.4) * w, m[0], m[0] + m[2]); let y = limit(m[1] + (this.cz - 5.4) * h, m[1], m[1] + m[3]);
    frame(x, y, min(8.8 * w, m[0] + m[2] - x), min(9.6 * h, m[1] + m[3] - y), 0.004, 0.004, "light");
}
fn make_mini() {
    this.mini = []; let last = 0;
    for r in 0..this.b.land.len() {
        let land = this.b.land[r]; let room = this.b.room[r]; let from = 0; let was = "";
        for c in 0..land.len() + 1 {
            let k = if c == land.len() { "" } else if room[c] != '.' { "lamp " + room[c] } else { switch land[c] { '.' | 'D' | 'b' => "minifloor", 'g' => "gold2", 'x' => "ruby", 'c' => "crystal", 'w' => "deepwater", 'T' => "ruby", 'Z' => "snorer", _ => "" } };
            if k != was {
                if was != "" { let same = -1; for i in last..this.mini.len() { let p = this.mini[i]; if p[0] + p[4] == r && p[1] == from && p[2] == c - from && p[3] == was { same = i; break; } } if same >= 0 { this.mini[same][4] += 1; } else { this.mini.push([r, from, c - from, was, 1]); } }
                was = k; from = c;
            }
        }
    }
}

fn draw_lairs() {
    camera(0, 9, 11, 0, 0.4, -1, 39);
    sky("night", "night");
    dark(#{ color: "#4a4478", much: 1.0, wet: 1.0, x: 0, z: -3, wide: 26, deep: 34, lamps: [[-3.6, 4.0, 6, "torch"], [3.4, 1.2, 6, "torch"], [-3.4, -3.0, 6, "crystal"], [3.8, -6.0, 6, "crystal2"], [-3.5, -10.0, 6, "torch"], [0, -14, 8, "lamp g"], [0, 5, 5, "chairlight"], [0, -2, 5, "chairlight"], [0, -8, 6, "lamp g"]] });
    solid_block(#{ x: 0, y: -0.5, z: -4, w: 34, h: 1, d: 44, color: "#5c4a68", look: "rock" });
    if model("lair map") {
        for k in 0..22 { for s in [-1, 1] { let a = lucky(k, s + 2, 3); let e = lucky(k, s + 5, 4); let z = 7.0 - k * 1.25; for q in 0..3 { solid_block(#{ x: s * (4.0 + a * 0.6 + q * 1.35), y: 0.5 + q * 0.5, z: z, w: 1.5, h: 1.4 + e * 0.7 + q * 0.7, d: 1.45, round: 0.2, turn: (e - 0.5) * 20, color: if e < 0.5 { "#6b4f6a" } else { "#57496f" }, look: "rock" }); } } }
        for p in [[-3.0, 2.6], [3.1, -0.4]] { solid_can(#{ x: p[0], y: 0.5, z: p[1], w: 0.14, h: 1.0, color: "iron" }); solid_can(#{ x: p[0], y: 1.05, z: p[1], w: 0.34, h: 0.18, top: 1.3, color: "iron" }); solid_can(#{ x: p[0], y: 1.38, z: p[1], w: 0.3, h: 0.55, top: 0.1, color: "flame", look: "glow" }); }
        for p in [[-3.1, -4.2, 0], [3.3, -6.6, 1], [-3.3, -8.4, 1]] { for k in 0..4 { let q = k * 1.7 + p[0]; solid_can(#{ x: p[0] + sin(q) * 0.3, y: 0.7 - k * 0.08, z: p[1] + cos(q) * 0.3, w: 0.42 - k * 0.05, h: 1.5 - k * 0.2, top: 0.12, roll: sin(q) * 20, tilt: cos(q) * 18, color: if (k + p[2]) % 2 == 0 { "crystal" } else { "crystal2" }, look: if k == 0 { "glow" } else { "jelly" } }); } }
        end_model();
    }
    solid_model("lair map", #{ x: 0, y: 0, z: 0 });
    solid_goo(#{ name: "map scowl", x: -1.2, y: 0, z: 2.6, size: 1.0, color: "scowl", eyes: "slits", mood: "happy", wears: ["horns", "cape"], turn: -14 });
    draw_map_of(this.the_map());
}
