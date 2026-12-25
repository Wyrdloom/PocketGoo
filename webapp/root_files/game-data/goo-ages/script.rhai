// Goo Ages. The map is one list of hexagons, `wide` to a row (see the engine's hexes.rs). `land` has a letter for each: `~` water,
// `g` meadow, `f` forest, `h` hills, `M` mountains, `s` sand, `n` snow, and `V` the mountain that rumbles. `treat` is what's
// special about each: 1 to 4 give more, and from 10 on it's a wonder of nature. What a hexagon gives is always [berries, blocks,
// ideas, shinies].
//
// `folk` are the tribes, with the player first. Everybody plays by the same rules: `begin(n)` is the start of a tribe's turn,
// and `run(job)` does one piece of a rival's. `needs()` finds what the player should look at next, which is what the big
// button goes to.

fn start(puzzle) {
    let game = #{ stage: 1, best: [0, 0, 0, 0], made: 0, made_won: 0, told: [], talk: [], said: 0, quiet: 0.0, note: "", note_time: 0.0, size: 0, level: 0, choice: 1, phase: "play", sheet: "", zoom: 1, cx: 0.0, cz: 0.0, gx: 0.0, gz: 0.0, press: (), cur: (), time: 0.0, queue: [] };
    game.set_out(1);
    game
}

fn theme() { #{ button: "button", panel: "panel", ink: "ink" } }
fn ways() { ["stars", "love", "museum"] }
fn museum_size() { 18 }

/* ---- Setting out ---- */

fn map_of(stage) { make_level(stage) }

fn set_out(stage) {
    let m = map_of(stage);
    this.stage = stage;
    this.wide = m.rows[0].len(); this.high = m.rows.len(); this.count = this.wide * this.high;
    this.title = m.name; this.twist = m.twist ?? ""; this.par = m.par ?? 70;
    this.land = []; this.treat = []; this.river = []; this.owner = []; this.huts = []; this.work_at = [];
    this.towns = []; this.units = []; this.next_id = 1; this.folk = []; this.wonders = #{}; this.news = []; this.firsts = []; this.fx = [];
    this.turn = 1; this.sel = (); this.sheet = ""; this.phase = "play"; this.won = 0; this.won_by = ""; this.queue = []; this.skip = []; this.look = 0; this.tab = 0; this.over = false; this.lines = 0; this.swap = (); this.wonder_at = #{}; this.seat = random(9000) + 1; this.fresh = []; this.fresh.pad(((this.wide + 3) / 4) * ((this.high + 3) / 4), this.seat * 10000); this.lines = this.seat * 10000; this.pops = (); this.due = #{ kind: "end" }; this.sums = [0, 0, 0, 1]; this.out = []; this.lit_gives = []; this.lit = []; this.aims = []; this.stars_at = []; this.aim = -1; this.who = 1; this.said_now = ""; this.hearts_up = 0; this.sites_left = true; this.blast = 0.0; this.press = (); this.cur = ();
    let starts = [-1, -1, -1, -1];
    for r in 0..this.high { for k in 0..this.wide {
        let l = m.rows[r].sub_string(k, 1);
        let land = l; let treat = 0; let river = 0;
        switch l {
            "." => { land = "g"; }
            "b" => { land = "g"; treat = 1; }
            "q" => { land = "h"; treat = 2; }
            "l" => { land = "s"; treat = 3; }
            "c" => { land = "s"; treat = 4; }
            "F" => { land = "~"; treat = 1; }
            "r" => { land = "g"; river = 1; }
            "u" => { land = "g"; this.huts.push(this.land.len()); }
            "Y" | "A" | "B" | "C" => { land = "g"; starts[switch l { "Y" => 0, "A" => 1, "B" => 2, _ => 3 }] = this.land.len(); }
            "1" | "2" | "3" | "4" | "5" | "6" => { land = "g"; treat = 9 + parse_int(l); }
            _ => {}
        }
        this.land.push(land); this.treat.push(treat); this.river.push(river); this.owner.push(-1); this.work_at.push(0);
    } }
    let cast = m.folk ?? [0, 1, 2];
    let who = 0;
    for i in 0..4 { if starts[i] >= 0 { this.add_folk(if i == 0 { 0 } else { cast[i - 1] + 1 }, starts[i], m); } }
    for n in 0..this.folk.len() { this.folk[n].met[n] = true; }
    let home = hex_place(starts[0], this.wide);
    this.cx = home[0]; this.cz = home[1]; this.gx = home[0]; this.gz = home[1];
    for n in 0..this.folk.len() { this.tell_gains(n); this.begin(n); }
    this.tell("map" + stage);
    if stage > 4 { this.tell("made"); }
}

fn add_folk(who, c, m) {
    let n = this.folk.len();
    let c0 = content("folk " + who);
    let seen = []; seen.pad(this.count, 0);
    let met = []; met.pad(4, false);
    let bond = []; bond.pad(4, 4.0);
    let zeros = []; zeros.pad(4, 0);
    for k in 0..4 { let other = if k < n { content("folk " + this.folk[k].who) } else { () }; if k < n { let start = min(c0.warm, other.warm) * 1.0; bond[k] = start; this.folk[k].bond[n] = start; } }
    this.folk.push(#{ who: who, seen: seen, met: met, bond: bond, fight: zeros, rest: zeros, warn: zeros, visit: zeros, gave: ["", "", "", ""], ideas: 0, shinies: 5, known: m.known ?? [], age: 1, cards: [], shelf: [], museum: false, parts: 0, won: "", met_at: 0, aim: c0.aim, gain: #{}, fx: #{}, painted: 0, hello: false, splashes: 0 });
    this.settle(n, c);
    this.add_unit(n, "scout", c);
    this.add_unit(n, "pillow", c);
}

/* ---- Small helps ---- */

fn around(c, far) { hex_around(c, far, this.wide, this.high) }
fn apart(a, b) { hex_apart(a, b, this.wide) }
fn mine(n) { let all = []; for i in 0..this.towns.len() { if this.towns[i].by == n { all.push(i); } } all }
fn town_at(c) { for i in 0..this.towns.len() { if this.towns[i].c == c { return i; } } -1 }
fn unit_at(c) { for i in 0..this.units.len() { if this.units[i].c == c && this.units[i].dizzy == 0 { return i; } } -1 }
fn unit_no(id) { for i in 0..this.units.len() { if this.units[i].id == id { return i; } } -1 }
fn kind_of(k) { content("unit " + k) }
fn item(id) { content("item " + id) }
fn fx(n, what) { this.folk[n].fx[what] ?? 0 }
fn sees(c) { this.folk[0].seen[c] == 1 }
fn whose(c) { let t = this.owner[c]; if t < 0 { -1 } else { this.towns[t].by } }
fn is_water(c) { this.land[c] == "~" }
fn by_water(c) { for k in this.around(c, 1) { if this.land[k] == "~" { return true; } } false }
fn winter() { this.twist == "winter" && this.turn % 12 >= 9 }
fn name_of(n) { if n == 0 { me_name() } else { content("folk " + this.folk[n].who).name } }
// In a demo nobody is playing, so the player's tribe goes by its color
fn me_name() { if demo() { "Blue" } else { "You" } }

// How far along a tribe is, to see who's ahead
fn standing(n) {
    let f = this.folk[n];
    let all = f.known.len() * 3 + f.shelf.len() * 2 + f.parts * 6;
    for t in this.towns { if t.by == n { all += t.size * 2 + 2; } }
    for w in this.wonders.keys() { if this.wonders[w] == n { all += 5; } }
    all
}
// How far it is on each way to win, from 0 to 1
fn along(n, way) {
    let f = this.folk[n];
    switch way {
        "stars" => (f.known.len() * 1.0 / 21.0 * 0.7 + f.parts * 0.1),
        "museum" => min(f.shelf.len() * 1.0 / museum_size(), 1.0) * 0.85 + if f.museum { 0.15 } else { 0.0 },
        _ => { let sum = 0.0; let k = 0; for m in 0..this.folk.len() { if m != n { k += 1; if f.met[m] { sum += min(f.bond[m] / 9.0, 1.0); } } } sum / max(k, 1) * 0.9 }
    }
}

/* ---- What everything gives ---- */

// What a tribe's discoveries and wonders do for it, added up, and what each kind of land gives it
fn tell_gains(n) {
    let fx = #{};
    let gain = content("gives");
    let from = this.folk[n].known.map(|id| ["learn", id]);
    for w in this.wonders.keys() { if this.wonders[w] == n { from.push(["item", w]); } }
    for f in from {
        let does = if f[0] == "learn" { content("learn " + f[1]).does } else { item(f[1]).does };
        for d in does { if d.len() == 3 && gain[d[0]] != () { gain[d[0]][d[1]] += d[2]; } else if d.len() == 3 { let k = d[0] + d[1]; fx[k] = (fx[k] ?? 0) + d[2]; } else { fx[d[0]] = (fx[d[0]] ?? 0) + d[1]; } }
    }
    this.folk[n].fx = fx;
    this.folk[n].gain = gain;
    for i in 0..this.towns.len() { if this.towns[i].by == n { this.weigh(i); } }
}

// What one hexagon gives a tribe that works it
fn gives(n, c) {
    let g = this.folk[n].gain[this.land[c]];
    let t = this.treat[c];
    if t > 0 { let more = content("treat " + "t" + t).gives; for k in 0..4 { g[k] += more[k]; } }
    if this.river[c] > 0 { g[0] += 1; }
    if this.twist == "winter" && this.land[c] == "g" && this.winter() { g[0] = max(g[0] - 1, 0); }
    g
}
// What a town makes in a turn
fn weigh(i) {
    let t = this.towns[i];
    let n = t.by;
    let sum = [4, 3, if t.first { 2 } else { 1 }, 1];
    for k in 0..4 { sum[k] += this.fx(n, "town" + k); }
    for c in t.tiles { let g = this.gives(n, c); for k in 0..4 { sum[k] += g[k]; } }
    for b in t.built { let d = item(b).gives; if d != () { for k in 0..4 { sum[k] += d[k]; } } }
    this.towns[i].gain = sum;
}
fn surplus(t) { t.gain[0] - t.size * 2 }
fn food_for(n, size) { max(6 + size * 5 - this.fx(n, "pots") * size, 4) }
fn town_most(n) { 5 + this.folk[n].age + this.fx(n, "big") }
fn towns_most(n) { 3 + (this.folk[n].age + 1) / 2 }

/* ---- Towns ---- */

fn settle(n, c) {
    let names = content("folk " + this.folk[n].who).towns;
    let i = this.towns.len();
    let first = true;
    let k = 0;
    for t in this.towns { if t.home == n { first = false; k += 1; } }
    this.towns.push(#{ home: n, by: n, left: 0, safe: 0, c: c, name: names[k % names.len()], size: 1, food: 0, blocks: if first { 8 } else { 0 }, make: "", built: [], tiles: [], hp: 8, first: first, spare: 1, gain: [0, 0, 0, 0], hurt: 0 });
    this.owner[c] = i;
    if this.land[c] != "~" { this.land[c] = "g"; }
    for k in this.around(c, 1) { if this.owner[k] < 0 { this.owner[k] = i; } }
    this.see(n, c, 3);
    this.weigh(i);
    this.lines += 1;
    this.touch(c);
    i
}
// Where a town may still work
fn free_tiles(i) {
    let t = this.towns[i];
    let all = [];
    for c in this.around(t.c, 2) {
        if c == t.c || t.tiles.contains(c) || this.town_at(c) >= 0 || this.work_at[c] == 1 { continue; }
        let o = this.owner[c];
        if o < 0 || o == i || this.towns[o].by == t.by { all.push(c); }
    }
    all
}
fn take_tile(i, c) {
    this.towns[i].tiles.push(c);
    this.towns[i].spare -= 1;
    this.owner[c] = i;
    this.work_at[c] = 1;
    this.touch(c);
    this.lines += 1;
    this.weigh(i);
}
fn tile_worth(i, c) {
    let t = this.towns[i];
    let g = this.gives(t.by, c);
    let more = this.surplus(t);
    g[0] * (if more < 2 { 2.2 } else if more < 5 { 1.2 } else { 0.45 }) + g[1] * 1.2 + g[2] * 1.3 + g[3] * 0.9
}
fn best_tile(i) {
    let best = -1; let most = -1.0;
    for c in this.free_tiles(i) { let w = this.tile_worth(i, c); if w > most { most = w; best = c; } }
    best
}

// Everything a town could make now, in three lists: for the town, goos, and great works
fn offers(i) {
    let t = this.towns[i];
    let n = t.by;
    let f = this.folk[n];
    let all = [[], [], []];
    for id in content("order").town { if item(id).age <= f.age && !t.built.contains(id) { all[0].push(id); } }
    for id in content("order").units {
        let u = item(id);
        if u.age > f.age || id == "boat" && !this.by_water(t.c) { continue; }
        if id == "wagon" && this.towns_and_wagons(n) >= this.towns_most(n) { continue; }
        all[1].push(id);
    }
    all[0].push("fair");
    if f.known.contains("rockets") && f.parts < 3 { all[2].push("part"); }
    if f.known.contains("parties") && f.won == "" && this.friends(n) { all[2].push("party"); }
    if f.known.contains("museums") { if f.museum { if f.shelf.len() < museum_size() { all[2].push("paint"); } } else if !this.making(n, "museum") || t.make == "museum" { all[2].push("museum"); } }
    for id in content("order").works { if item(id).age <= f.age && this.wonders[id] == () && (!(item(id).wet ?? false) || this.by_water(t.c)) { all[2].push(id); } }
    all
}
fn making(n, id) { for t in this.towns { if t.by == n && t.make == id { return true; } } false }
fn towns_and_wagons(n) { let k = 0; for t in this.towns { if t.home == n { k += 1; if t.make == "wagon" { k += 1; } } } for u in this.units { if u.n == n && u.kind == "wagon" { k += 1; } } k }
fn goos_most(n) { 2 + this.mine(n).len() * 2 }
fn goos(n) { let k = 0; for u in this.units { if u.n == n && u.kind != "wagon" { k += 1; } } k }
fn friends(n) { for m in 0..this.folk.len() { if m != n && !(this.folk[n].met[m] && this.folk[n].bond[m] >= 9.0) { return false; } } true }
fn cost_of(n, id) {
    let it = item(id);
    let cost = it.cost * 1.0;
    if id == "wagon" { let k = 0; for t in this.towns { if t.home == n { k += 1; } } cost += 8.0 * (k - 1); }
    if id == "paint" { cost += 20.0 * this.folk[n].painted; }
    // (Only sharp rivals hurry to fill a museum, which is the quickest way to win for whoever knows how)
    if n > 0 && this.level < 2 && (id == "paint" || id == "museum") { cost *= 1.35; }
    if it.kind == "unit" && id != "wagon" { cost += 5.0 * (this.folk[n].age - 1); }
    if this.fx(n, "cheap") > 0 { cost *= 1.0 - this.fx(n, "cheap") * 0.1; }
    cost.round().to_int()
}
fn turns_for(i, id) { let t = this.towns[i]; let left = this.cost_of(t.by, id) - t.blocks; if left <= 0 { 1 } else { (left + t.gain[1] - 1) / max(t.gain[1], 1) } }

// Something is finished
fn made(i, id) {
    let t = this.towns[i];
    let n = t.by;
    let it = item(id);
    switch it.kind {
        "unit" => {
            if id != "wagon" && this.goos(n) >= this.goos_most(n) { this.towns[i].make = ""; return false; }
            this.add_unit(n, id, t.c);
        }
        "town" => { this.towns[i].built.push(id); }
        "work" => {
            this.wonders[id] = n;
            // (It stands beside the town, where nobody works if there's such a place)
            let best = -1; let most = -1;
            for c in this.around(t.c, 1) { if c != t.c && this.treat[c] == 0 && !this.huts.contains(c) && !this.wonder_at.values().contains(c) { let l = this.land[c]; let v = if l == "~" { if id == "duck" { 9 } else { -1 } } else if l == "M" || l == "V" { 0 } else if this.work_at[c] == 0 { 5 } else { 3 }; if v > most { most = v; best = c; } } }
            if best >= 0 { this.wonder_at[id] = best; this.touch(best); }
            this.towns[i].built.push(id);
            this.shelve(n, "work " + id);
            this.once(n, it.does);
            if n == 0 { this.news.push(#{ kind: "wonder", id: id }); } else if this.folk[0].met[n] { this.say_so(this.name_of(n) + " built " + it.name); }
            for j in 0..this.towns.len() { if j != i && this.towns[j].make == id { this.towns[j].make = ""; } }
        }
        _ => switch id {
            "museum" => { this.folk[n].museum = true; this.towns[i].built.push("museum"); }
            "paint" => { this.folk[n].painted += 1; this.shelve(n, "paint " + this.folk[n].painted); }
            "part" => { this.folk[n].parts += 1; if this.folk[n].parts >= 3 { this.wins(n, "stars"); } }
            "party" => { this.wins(n, "love"); }
        }
    }
    this.towns[i].blocks -= this.cost_of(n, id);
    if this.towns[i].blocks < 0 { this.towns[i].blocks = 0; }
    this.towns[i].make = "";
    if n == 0 { sound("built"); if it.kind != "work" { this.say_so(t.name + ": " + it.name + if it.kind == "unit" { " is ready" } else { " is done" }); } }
    if id == "part" && this.folk[n].parts < 3 { this.towns[i].make = "part"; }
    this.tell_gains(n);
    if this.folk[n].museum && this.folk[n].shelf.len() >= museum_size() { this.wins(n, "museum"); }
    true
}

// Something for the museum's shelves
fn shelve(n, what) {
    if this.folk[n].shelf.contains(what) { return false; }
    this.folk[n].shelf.push(what);
    if this.folk[n].museum && this.folk[n].shelf.len() >= museum_size() { this.wins(n, "museum"); }
    true
}

fn wins(n, way) {
    if this.folk[n].won != "" { return; }
    this.folk[n].won = way;
    if n == 0 { this.won_by = way; this.phase = "won"; this.count_stars(); return; }
    this.firsts.push([n, way, this.turn]);
    this.news.push(#{ kind: "first", n: n, way: way });
}
fn count_stars() {
    let s = 1;
    if this.firsts.len() == 0 { s += 1; }
    if this.turn <= this.par { s += 1; }
    this.won = s;
    if this.stage < 5 { this.best[this.stage - 1] = max(this.best[this.stage - 1], s); } else { this.made_won += 1; }
    sound("win");
}

/* ---- Discoveries ---- */

fn learn_cost(n) {
    let k = this.folk[n].known.len();
    let cost = 9.0 + 5.0 * k + 0.5 * k * k;
    // (Following somebody's footprints is easier than going first)
    let ahead = 0;
    for m in 0..this.folk.len() { if m != n && this.folk[n].met[m] && this.folk[m].known.len() > k { ahead += 1; } }
    cost *= 1.0 - 0.1 * ahead - 0.1 * this.fx(n, "socks");
    cost.round().to_int()
}
fn draw_cards(n) {
    let f = this.folk[n];
    let all = [];
    let keys = [];
    for id in content("learn_order") {
        let l = content("learn " + id);
        if f.known.contains(id) || l.age > f.age { continue; }
        if l.key == true { keys.push(id); } else if l.age == f.age { all.push(id); }
    }
    all = shuffled(all);
    // (What opens the newest way to win is always there, and an older one now and then)
    let cards = [];
    if keys.len() > 0 { cards.push(keys[keys.len() - 1]); }
    if keys.len() > 1 && random(2) == 0 { cards.push(keys[random(keys.len() - 1)]); }
    for id in all { if cards.len() < 3 { cards.push(id); } }
    if cards.len() < 3 { for id in content("learn_order") { let l = content("learn " + id); if cards.len() < 3 && !f.known.contains(id) && l.age <= f.age && !cards.contains(id) { cards.push(id); } } }
    this.folk[n].cards = cards;
}
fn learn(n, id) {
    this.folk[n].ideas = max(this.folk[n].ideas - this.learn_cost(n), 0);
    this.folk[n].known.push(id);
    this.folk[n].cards = [];
    this.once(n, content("learn " + id).does);
    if content("learn " + id).key == true { this.end_fairs(n); }
    let own = 0;
    for k in this.folk[n].known { if content("learn " + k).age == this.folk[n].age { own += 1; } }
    if own >= 4 && this.folk[n].age < 6 {
        this.folk[n].age += 1;
        this.end_fairs(n);
        if n == 0 { this.news.push(#{ kind: "age", age: this.folk[0].age }); } else if this.folk[0].met[n] && this.folk[n].age > this.folk[0].age { this.news.push(#{ kind: "ahead", n: n, age: this.folk[n].age }); }
    }
    this.tell_gains(n);
}
// A street fair goes on until there's something new to make
fn end_fairs(n) { for i in 0..this.towns.len() { if this.towns[i].by == n && this.towns[i].make == "fair" { this.towns[i].make = ""; } } }
// What happens once, when something is learned or built
fn once(n, does) {
    for d in does { switch d[0] {
        "hearts" => for m in 0..this.folk.len() { if m != n && this.folk[n].met[m] { this.warm(n, m, d[1]); } },
        "find" => { this.shelve(n, "map " + this.folk[n].known.len()); },
        "meet" => for m in 0..this.folk.len() { if m != n { this.meet(n, m); } },
        "gift" => { this.folk[n].shinies += d[1]; },
        _ => {}
    } }
}

/* ---- Friends ---- */

fn warm(a, b, by) { let v = limit(this.folk[a].bond[b] + by, 0.0, 10.0); this.folk[a].bond[b] = v; this.folk[b].bond[a] = v; }
fn meet(a, b) {
    if this.folk[a].met[b] { return; }
    this.folk[a].met[b] = true; this.folk[b].met[a] = true;
    if a == 0 || b == 0 { this.news.push(#{ kind: "meet", n: max(a, b) }); }
}
fn gift_cost(n, what) {
    switch what { "pie" => 8 + 3 * this.folk[n].age, "shiny" => 8 + 5 * this.folk[n].age, "idea" => 4 + 5 * this.folk[n].age, _ => 0 }
}
fn can_give(n, what) {
    switch what { "pie" => { for t in this.towns { if t.by == n && t.food >= this.gift_cost(n, what) { return true; } } false } "shiny" => this.folk[n].shinies >= this.gift_cost(n, what), "idea" => this.folk[n].ideas >= this.gift_cost(n, what), _ => true }
}
fn give(n, m, what) {
    let cost = this.gift_cost(n, what);
    switch what {
        "pie" => { for i in 0..this.towns.len() { if this.towns[i].by == n && this.towns[i].food >= cost { this.towns[i].food -= cost; break; } } }
        "shiny" => { this.folk[n].shinies -= cost; this.folk[m].shinies += cost / 2; }
        "idea" => { this.folk[n].ideas -= cost; this.folk[m].ideas += cost / 2; }
        _ => {}
    }
    let likes = content("folk " + this.folk[m].who).likes[what] ?? 1;
    if this.folk[n].gave[m] == what { likes -= 1; }
    this.folk[n].gave[m] = what;
    this.folk[n].visit[m] = this.turn + 5 - min(this.fx(n, "post"), 2);
    this.warm(n, m, likes * 0.5);
    if this.folk[n].bond[m] >= 8.0 && this.shelve(n, "friend " + m) && n == 0 { this.say_so(this.name_of(m) + " gave you something for a museum"); }
    if this.folk[m].bond[n] >= 8.0 { this.shelve(m, "friend " + n); }
    likes
}
fn may_visit(n, m) { this.folk[n].met[m] && this.folk[n].fight[m] == 0 && this.turn >= this.folk[n].visit[m] }

fn begin_fight(a, b) {
    this.folk[a].fight[b] = 9; this.folk[b].fight[a] = 9; this.folk[a].warn[b] = 0; this.folk[b].warn[a] = 0;
    this.warm(a, b, -3.0);
    // (Somebody who loves quiet minds every fight)
    for m in 0..this.folk.len() { if m != a && m != b && content("folk " + this.folk[m].who).quiet == true && this.folk[m].met[a] { this.warm(m, a, -1.0); } }
}
fn make_up(a, b) { this.folk[a].fight[b] = 0; this.folk[b].fight[a] = 0; this.folk[a].rest[b] = 12; this.folk[b].rest[a] = 12; this.warm(a, b, 1.0); }
fn may_fight(a, b) { this.folk[a].met[b] && this.folk[a].fight[b] == 0 && this.folk[a].rest[b] == 0 && this.folk[a].warn[b] == 0 && this.folk[b].warn[a] == 0 && this.turn > 12 }

/* ---- Goos on the map ---- */

fn add_unit(n, kind, c) {
    let u = #{ id: this.next_id, n: n, kind: kind, c: c, hp: 4, left: this.steps(n, kind), dizzy: 0, stay: false, wander: false, to: -1, tired: false, way: [], turn: 0.0 };
    this.next_id += 1;
    this.units.push(u);
}
fn steps(n, kind) { let k = kind_of(kind); k.steps + if k.way == "sea" { this.fx(n, "sea") } else { this.fx(n, "steps") } }
fn rows_over(n) { this.folk[n].age >= 3 || this.fx(n, "row") > 0 }

// What it takes to go onto each hexagon, and 0 where somebody can't
fn costs(n, kind) {
    let way = kind_of(kind).way;
    let all = [];
    let row = this.rows_over(n);
    let ice = this.winter();
    let seen = this.folk[n].seen;
    let k = 0;
    for l in this.land {
        all.push(if seen[k] == 0 { if way == "land" && !row { 2 } else { 1 } } else if way == "air" { 1 } else if way == "sea" { if l == "~" { 1 } else { 0 } } else { switch l { "~" => if row || ice { 1 } else { 0 }, "M" | "V" => 0, "f" | "h" => 2, _ => 1 } });
        k += 1;
    }
    for t in this.towns { if t.by != n { all[t.c] = 0; } else if way == "sea" { all[t.c] = 1; } }
    for u in this.units { if u.n != n && u.dizzy == 0 { all[u.c] = 0; } }
    all
}
fn can_stop(u, c) { for o in this.units { if o.c == c && o.id != u.id && o.dizzy == 0 { let t = this.town_at(c); return t >= 0 && this.towns[t].by == u.n && o.n == u.n; } } true }

fn see(n, c, far) {
    for k in this.around(c, far) {
        if this.folk[n].seen[k] == 0 { this.folk[n].seen[k] = 1; if n == 0 { this.touch(k); this.lines += 1; } }
        let o = this.owner[k];
        if o >= 0 && this.towns[o].home != n { this.meet(n, this.towns[o].home); }
    }
}

// Goes along a way as far as it can this turn
fn walk(i, way) {
    let u = this.units[i];
    let costs = this.costs(u.n, u.kind);
    let left = u.left;
    let steps = [];
    let at = u.c;
    for c in way { if left <= 0 || costs[c] == 0 { break; } left -= costs[c]; steps.push(c); }
    while steps.len() > 0 && !this.can_stop(u, steps[steps.len() - 1]) { steps.pop(); }
    if steps.len() == 0 { this.units[i].left = 0; this.units[i].to = -1; return false; }
    let far = kind_of(u.kind).sees + this.fx(u.n, "sight");
    let shown = [u.c];
    for c in steps {
        this.units[i].c = c;
        this.units[i].left = max(this.units[i].left - costs[c], 0);
        shown.push(c);
        this.see(u.n, c, far);
        this.come_to(i, c);
    }
    this.units[i].way = shown;
    this.units[i].tired = true;
    for o in this.units { if o.n != u.n && o.dizzy == 0 && !this.folk[u.n].met[o.n] && this.apart(o.c, steps[steps.len() - 1]) <= 3 { this.meet(u.n, o.n); } }
    if this.units[i].to == this.units[i].c { this.units[i].to = -1; }
    if u.n == 0 { sound("step"); }
    true
}
fn send(i, c) {
    let u = this.units[i];
    let way = hex_route(this.costs(u.n, u.kind), this.wide, u.c, c);
    if way.len() == 0 { this.units[i].to = -1; return false; }
    this.units[i].to = c;
    this.walk(i, way)
}

// What's found on the way: old huts, and wonders of nature beside it
fn come_to(i, c) {
    let n = this.units[i].n;
    if this.huts.contains(c) { this.huts.retain(|h| h != c); this.open_hut(n, c); this.touch(c); }
    for k in this.around(c, 1) { if this.treat[k] >= 10 && this.shelve(n, "sight " + this.treat[k]) && n == 0 { this.news.push(#{ kind: "sight", c: k }); } }
}
fn open_hut(n, c) {
    let r = random(4);
    let age = this.folk[n].age;
    let words = "";
    if r == 0 { this.shelve(n, "old " + c); words = "Something old for a museum!"; }
    else if r < 3 { let k = 12 + 8 * age; this.folk[n].shinies += k; words = "+" + k + (if k == 1 { " shiny" } else { " shinies" }); }
    else { let k = (this.learn_cost(n) / 2); this.folk[n].ideas += k; words = "+" + k + " ideas"; }
    if n == 0 { this.say_so("An old hut! " + words); sound("find"); }
}

/* ---- Clashes: nothing is left to luck ---- */

fn kind_edge(a, b) { kind_of(a).beats == b }
fn beside(n, c, but) { let k = 0; for u in this.units { if u.n == n && u.id != but && u.dizzy == 0 && kind_of(u.kind).fights && this.apart(u.c, c) == 1 { k += 1; } } min(k, 2) }

// What a clash with whoever is on a hexagon would do: how many puffs each side loses, and why
fn clash(i, c) {
    let u = this.units[i];
    let k = kind_of(u.kind);
    let t = this.town_at(c);
    let a = 5 + this.folk[u.n].age + this.fx(u.n, "hit");
    let why = [];
    let far = k.far;
    let friends = this.beside(u.n, c, u.id);
    if friends > 0 { a += friends; why.push([friends, "friends beside you"]); }
    if this.is_water(u.c) && k.way == "land" { a -= 2; why.push([-2, "in the water"]); }
    if u.hp < 3 { a -= 1; why.push([-1, "out of puff"]); }
    let out = #{ town: t, why: why, unit: -1 };
    if t >= 0 {
        let them = this.towns[t];
        let d = 6 + this.folk[them.by].age;
        if them.built.contains("fort") { d += 3; why.push([-3, "pillow fort"]); }
        if this.fx(them.by, "tickle") > 0 { d += 2; why.push([-2, "the Great Tickler"]); }
        let g = this.unit_at(c);
        if g >= 0 && kind_of(this.units[g].kind).fights { d += 1; why.push([-1, "somebody at home"]); }
        if u.kind == "splash" { a += 2; why.push([2, "splashing a town"]); }
        out.they = limit(2 + (a - d) / 2, 1, 5); out.you = if far > 1 { 0 } else { limit(2 - (a - d) / 2, 0, 4) }; out.had = them.hp; out.d = d;
    } else {
        let e = this.unit_at(c);
        let o = this.units[e];
        let d = 5 + this.folk[o.n].age + this.fx(o.n, "hit");
        if !kind_of(o.kind).fights { d -= 3; }
        if this.land[c] == "h" { d += 2; why.push([-2, "they're uphill"]); }
        if this.land[c] == "f" { d += 1; why.push([-1, "they're in the trees"]); }
        if this.is_water(c) && kind_of(o.kind).way == "land" { d -= 2; why.push([2, "they're in the water"]); }
        let help = this.beside(o.n, c, o.id);
        if help > 0 { d += help; why.push([-help, "their friends"]); }
        if kind_edge(u.kind, o.kind) { a += 3; why.push([3, kind_of(u.kind).edge]); }
        if kind_edge(o.kind, u.kind) { d += 3; why.push([-3, kind_of(o.kind).edge]); }
        out.unit = e; out.had = o.hp; out.d = d;
        out.they = limit(2 + (a - d) / 2, 0, 4);
        out.you = if far > 1 && o.kind != "splash" { 0 } else { limit(2 - (a - d) / 2, 0, 4) };
    }
    out.why = why; out.a = a;
    out.wins = out.they >= out.had;
    out
}
// Everybody a goo could have a clash with from where it is
fn targets(i) {
    let u = this.units[i];
    let k = kind_of(u.kind);
    if !k.fights || u.left <= 0 || u.dizzy > 0 { return []; }
    let all = [];
    let fights = this.folk[u.n].fight;
    for o in this.units { if o.dizzy == 0 && o.n != u.n && fights[o.n] > 0 && this.apart(u.c, o.c) <= k.far && this.town_at(o.c) < 0 && (u.n != 0 || this.sees(o.c)) { all.push(o.c); } }
    for t in this.towns { if t.by != u.n && fights[t.by] > 0 && t.safe == 0 && this.apart(u.c, t.c) <= k.far { all.push(t.c); } }
    all
}
fn do_clash(i, c) {
    let u = this.units[i];
    let r = this.clash(i, c);
    let foe = if r.town >= 0 { this.towns[r.town].by } else { this.units[r.unit].n };
    this.units[i].left = 0; this.units[i].tired = true; this.units[i].to = -1; this.units[i].stay = false;
    this.units[i].hp -= r.you;
    let shown = u.n == 0 || foe == 0;
    if shown { this.puff(c, "-" + r.they); if r.you > 0 { this.puff(u.c, "-" + r.you); } sound("pillow"); }
    if r.town >= 0 {
        this.towns[r.town].hp -= r.they; this.towns[r.town].hurt = this.turn;
        if this.towns[r.town].hp <= 0 {
            if kind_of(u.kind).far > 1 || this.units[i].hp <= 0 { this.towns[r.town].hp = 1; }
            else { this.borrow(u.n, r.town); }
        }
    } else {
        this.units[r.unit].hp -= r.they;
        if this.units[r.unit].hp <= 0 {
            this.go_dizzy(r.unit);
            if kind_of(u.kind).far == 1 && this.units[i].hp > 0 && this.costs(u.n, u.kind)[c] > 0 { this.units[i].way = [u.c, c]; this.units[i].c = c; this.see(u.n, c, 2); this.come_to(i, c); }
        }
    }
    if this.units[i].hp <= 0 { this.go_dizzy(i); }
   
    r
}
fn puff(c, words) { this.pops = this.pops ?? []; this.pops.push([c, words]); }
// Too dizzy to go on, a goo sits at home for three turns
fn go_dizzy(i) {
    this.units[i].hp = 0; this.units[i].dizzy = 4; this.units[i].to = -1; this.units[i].stay = false; this.units[i].way = [];
    if this.units[i].n == 0 { this.say_so("Your " + kind_of(this.units[i].kind).name + " is dizzy, and goes home for 3 turns"); }
}
// A town is only ever borrowed, and a tribe's first one never is
fn borrow(n, i) {
    let t = this.towns[i];
    let had = t.by;
    this.towns[i].hurt = 0;
    if t.first {
        this.towns[i].hp = 4; this.towns[i].safe = 12;
        let k = min(this.folk[had].shinies, 15 + 5 * this.folk[n].age);
        this.folk[had].shinies -= k; this.folk[n].shinies += k + 10;
        this.make_up(n, had);
        this.news.push(#{ kind: "raid", n: n, had: had, i: i, k: k });
    } else if t.home == n {
        this.give_back(i);
        this.make_up(n, had);
    } else {
        this.towns[i].by = n; this.towns[i].left = 7; this.towns[i].hp = 5; this.towns[i].make = ""; this.towns[i].safe = 8;
        this.make_up(n, had);
        this.news.push(#{ kind: "borrow", n: n, had: had, i: i });
    }
    this.lines += 1;
    this.tell_gains(n); this.tell_gains(had);
    this.move_out(i);
}
fn give_back(i) {
    let had = this.towns[i].by;
    let t = this.towns[i];
    this.towns[i].by = t.home; this.towns[i].left = 0; this.towns[i].safe = 12; this.towns[i].hp = 8; this.towns[i].blocks += 30 + 10 * this.folk[t.home].age; this.towns[i].make = "";
    if t.home == 0 { this.news.push(#{ kind: "back", n: had, i: i }); } else if had == 0 { this.say_so("You gave " + t.name + " back, with a pie"); }
    this.lines += 1;
    this.tell_gains(t.home); this.tell_gains(had);
    this.move_out(i);
}
// Goos who aren't at home any more step outside
fn move_out(i) {
    let t = this.towns[i];
    for k in 0..this.units.len() { let u = this.units[k]; if u.c == t.c && u.n != t.by && u.dizzy == 0 { this.go_home(k); } }
}
fn go_home(k) { let u = this.units[k]; for t in this.towns { if t.by == u.n { this.units[k].c = t.c; this.units[k].way = []; return; } } }

/* ---- Turns ---- */

fn begin(n) {
    for i in 0..this.units.len() {
        let u = this.units[i];
        if u.n != n { continue; }
        if u.dizzy > 0 { this.units[i].dizzy -= 1; if this.units[i].dizzy == 0 { this.units[i].hp = 4; this.go_home(i); if n == 0 { this.say_so("Your " + kind_of(u.kind).name + " feels better"); } } }
        else if !u.tired { this.units[i].hp = min(u.hp + if this.whose(u.c) == n { 2 } else { 1 }, 4); }
        this.units[i].left = this.steps(n, u.kind); this.units[i].tired = false; this.units[i].way = [];
    }
    let got = [0, 0]; let pace = this.pace_of(n);
    for i in 0..this.towns.len() {
        if this.towns[i].by != n { continue; }
        this.weigh(i);
        let t = this.towns[i];
        if t.safe > 0 { this.towns[i].safe -= 1; }
        if t.hurt < this.turn - 1 { this.towns[i].hp = min(t.hp + 2, 8); }
        got[0] += t.gain[2]; got[1] += t.gain[3];
        if t.by != t.home { got[1] += t.gain[1] / 2; this.towns[i].left -= 1; if this.towns[i].left <= 0 { this.give_back(i); } continue; }
        let food = t.food + this.surplus(t);
        let need = this.food_for(n, t.size);
        if food >= need && t.size < this.town_most(n) {
            this.towns[i].size += 1; this.towns[i].spare += 1; food -= need;
            if n == 0 { sound("grow"); }
        }
        this.towns[i].food = limit(food, 0, need);
        this.towns[i].blocks += (t.gain[1] * pace).round().to_int();
        if t.make == "fair" { this.folk[n].shinies += this.towns[i].blocks / 2; this.towns[i].blocks = 0; }
        else if t.make != "" {
            let cost = this.cost_of(n, t.make);
            if this.towns[i].blocks >= cost { this.made(i, t.make); }
        } else { this.towns[i].blocks = min(this.towns[i].blocks, 40 + 20 * this.folk[n].age); }
    }
    if this.turn > 1 { this.folk[n].ideas += (got[0] * pace).round().to_int(); this.folk[n].shinies += got[1]; }
    if this.folk[n].cards.len() == 0 && this.folk[n].known.len() < 36 && this.folk[n].ideas >= this.learn_cost(n) { this.draw_cards(n); }
}
fn income(n) { let got = [0, 0]; for t in this.towns { if t.by == n { got[0] += t.gain[2]; got[1] += t.gain[3]; } } got }

// Once everybody has had a turn
fn round_ends() {
    this.turn += 1;
    let all = this.folk.len();
    for a in 0..all { for b in 0..all {
        if a == b { continue; }
        if this.folk[a].rest[b] > 0 { this.folk[a].rest[b] -= 1; }
        if this.folk[a].fight[b] > 0 { this.folk[a].fight[b] -= 1; if this.folk[a].fight[b] == 0 && a < b { this.make_up(a, b); if a == 0 { this.news.push(#{ kind: "over", n: b }); } } }
        if this.folk[a].warn[b] > 0 { this.folk[a].warn[b] -= 1; if this.folk[a].warn[b] == 0 { this.begin_fight(a, b); if b == 0 { this.news.push(#{ kind: "fight", n: a }); } } }
        // (Nobody stays cross for ever)
        // (And friends who aren't looked after drift apart a little)
        if a < b && this.turn % 4 == 0 && this.folk[a].bond[b] > 5.0 { this.warm(a, b, -0.5); }
        if a < b && this.turn % 6 == 0 && this.folk[a].bond[b] < 4.0 && this.folk[a].fight[b] == 0 { this.warm(a, b, 1.0); }
    } }
    // The boaster can't stand it when somebody is well ahead of him
    if this.turn % 9 == 0 { for m in 0..all { if content("folk " + this.folk[m].who).boasts == true { for n in 0..all { if n != m && this.folk[m].met[n] && this.standing(n) > this.standing(m) * 1.3 { this.warm(m, n, -1.0); if n == 0 { this.say_so(this.name_of(m) + " sulks. You're ahead"); } } } } } }
    if this.twist == "winter" && (this.turn % 12 == 9 || this.turn % 12 == 0) {
        for n in 0..all { this.tell_gains(n); }
        this.touch_all();
        if !this.winter() { for i in 0..this.units.len() { let u = this.units[i]; if this.land[u.c] == "~" && kind_of(u.kind).way == "land" && !this.rows_over(u.n) { this.go_home(i); } } }
        this.say_so(if this.winter() { "Winter! Walk on the ice for 3 turns" } else { "The ice melts. It's spring" });
    }
    if this.twist == "rumble" { this.rumble(); }
}
// A mountain that rumbles two turns before, and then makes the land around it rich
fn rumble() {
    let when = this.turn % 14;
    if when == 10 && this.folk[0].seen[this.volcano()] == 1 { this.say_so("The mountain rumbles! Move away from it"); sound("rumble"); }
    if when != 12 { return; }
    let v = this.volcano();
    if v < 0 { return; }
    for i in 0..this.units.len() { let u = this.units[i]; if u.dizzy == 0 && this.town_at(u.c) < 0 && this.apart(u.c, v) <= 2 { this.go_dizzy(i); } }
    let near = shuffled(this.around(v, 4));
    let left = 3;
    for c in near { if left > 0 && this.treat[c] == 0 && this.land[c] != "V" && this.land[c] != "M" && this.town_at(c) < 0 && !this.huts.contains(c) { this.treat[c] = if this.land[c] == "~" || this.land[c] == "g" { 1 } else { 1 + random(4) }; this.touch(c); left -= 1; } }
    for n in 0..this.folk.len() { this.tell_gains(n); }
    this.blast = 1.0;
    if this.folk[0].seen[v] == 1 { this.say_so("Whoosh! Warm goo made three places rich"); sound("rumble"); }
}
fn volcano() { this.land.index_of("V") }

/* ---- What rivals do ---- */

fn keen(n) { this.level }
// How fast rivals get on after the opening: gentle and fair ones take their time, so somebody who plays well can be first
fn pace_of(n) { if n == 0 || this.turn < 12 { 1.0 } else { [0.66, 0.72, 1.0][this.level] } }

fn learn_worth(n, id) {
    let l = content("learn " + id);
    let f = this.folk[n];
    let w = [1.1, 1.2, 1.4, 0.8];
    if f.aim == "stars" { w[2] = 1.8; } else if f.aim == "love" { w[3] = 1.2; } else { w[1] = 1.5; }
    let mine = this.mine(n);
    let v = 0.0;
    for d in l.does {
        if d.len() == 3 && d[0] == "town" { v += d[2] * w[d[1]] * mine.len(); }
        else if d.len() == 3 { let k = 0; for i in mine { for c in this.towns[i].tiles { if this.land[c] == d[0] { k += 1; } } } v += d[2] * w[d[1]] * (k + 1); }
        else { v += switch d[0] { "hearts" => if f.aim == "love" { 6.0 } else { 2.5 }, "steps" => 2.5, "hit" => 3.0, "pots" => mine.len() * 1.5, _ => 2.0 }; }
    }
    if l.key == true { v += if l.way == f.aim { 40.0 } else if l.way == "stars" { 30.0 } else { 5.0 }; }
    v
}
fn choose_card(n) {
    let best = this.folk[n].cards[0]; let most = -1.0;
    for id in this.folk[n].cards { let w = this.learn_worth(n, id) * (if this.keen(n) == 0 { 0.2 + random() } else { 1.0 }); if w > most { most = w; best = id; } }
    best
}

// Where a wagon had best go, as [hexagon, how good it is], or () when there's nowhere
fn closed_sites(n) {
    let shut = [];
    let k = 0;
    for l in this.land { let o = this.owner[k]; shut.push(l == "~" || l == "M" || l == "V" || o >= 0 && this.towns[o].by != n); k += 1; }
    for t in this.towns { for c in this.around(t.c, 2) { shut[c] = true; } }
    shut
}
fn can_settle(n, c) { !this.closed_sites(n)[c] }
fn best_sites(n, from, many) {
    let shut = this.closed_sites(n);
    for u in this.units { if u.c != from && u.dizzy == 0 { shut[u.c] = true; } }
    let seen = this.folk[n].seen;
    let worth = content("site_worth");
    let values = [];
    let k = 0;
    for l in this.land { values.push(if seen[k] == 0 || this.work_at[k] == 1 || this.owner[k] >= 0 && this.towns[this.owner[k]].by != n { 0.0 } else { worth[l] + if this.treat[k] > 0 { 2.0 } else { 0.0 } + this.river[k] }); k += 1; }
    let best = hex_best(values, this.wide, 2, 6);
    let far = hex_reach(this.costs(n, "wagon"), this.wide, from, 30);
    let all = [];
    for c in 0..this.count { if !shut[c] && seen[c] == 1 && far[c] >= 0.0 { all.push([c, best[c] - far[c] * 0.45]); } }
    let out = [];
    for i in 0..many {
        let at = -1; let most = 0.0;
        for j in 0..all.len() { if all[j][1] > most { let near = false; for o in out { if this.apart(o[0], all[j][0]) < 3 { near = true; } } if !near { most = all[j][1]; at = j; } } }
        if at < 0 { break; }
        out.push(all[at]);
    }
    out
}

fn item_worth(i, id) {
    let t = this.towns[i];
    let n = t.by;
    let f = this.folk[n];
    let it = item(id);
    let fights = 0;
    let cold = 0;
    for m in 0..this.folk.len() { if f.fight[m] > 0 || this.folk[m].warn[n] > 0 { fights += 1; } if m != n && f.met[m] && f.bond[m] < 4.0 { cold += 1; } }
    switch it.kind {
        "unit" => {
            if id == "wagon" { return if this.sites_left == false { 0.0 } else { 55.0 }; }
            if this.goos(n) >= this.goos_most(n) { return 0.0; }
            let scouts = 0; let fighters = 0; let boats = 0;
            for u in this.units { if u.n == n { if u.kind == "scout" { scouts += 1; } else if u.kind == "boat" { boats += 1; } else if u.kind != "wagon" { fighters += 1; } } }
            if id == "scout" { return if scouts == 0 && this.turn < 30 { 16.0 } else { 0.0 }; }
            if id == "boat" { return if boats == 0 && this.twist != "winter" { 9.0 } else { 0.0 }; }
            let want = 1 + this.mine(n).len() / 2 + fights * 2 + cold;
            if fighters >= want { 0.0 } else { (if fights > 0 { 45.0 } else { 16.0 }) + it.age + random() * 4.0 }
        }
        "town" => {
            if id == "fair" { return 0.5; }
            if id == "fort" { return if fights > 0 { 25.0 } else { 7.0 }; }
            let w = [9.0, 12.0, 13.0, 8.0];
            if f.aim == "stars" { w[2] = 16.0; }
            let v = 0.0;
            for k in 0..4 { v += it.gives[k] * w[k]; }
            v
        }
        "work" => if this.turns_for(i, id) > 14 { 0.0 } else { 52.0 + if f.aim == "museum" { 25.0 } else { 0.0 } },
        _ => switch id {
            "part" => 400.0,
            "party" => 900.0,
            "museum" => if f.aim == "museum" { 160.0 } else if f.shelf.len() >= 6 { 90.0 } else { 15.0 },
            _ => if f.aim == "museum" || f.shelf.len() >= 7 { 120.0 } else { 25.0 }
        }
    }
}
fn choose_item(i) {
    let n = this.towns[i].by;
    let best = ""; let most = 0.0;
    for list in this.offers(i) { for id in list {
        let v = this.item_worth(i, id) / (this.turns_for(i, id) + 2.0);
        if this.keen(n) == 0 { v *= 0.1 + random(); } else if this.keen(n) == 1 { v *= 0.5 + random() * 0.7; }
        if v > most { most = v; best = id; }
    } }
    best
}

fn talk_round(n) {
    let f = this.folk[n];
    for m in 0..this.folk.len() {
        if m == n || !f.met[m] { continue; }
        let p = [0.5, 0.75, 1.0][this.keen(n)];
        if this.may_visit(n, m) && f.bond[m] < 9.5 && random() < p * (if f.aim == "love" { 0.7 } else if f.bond[m] < 6.0 { 0.3 } else { 0.12 }) {
            let best = "praise"; let most = -1.0;
            let likes = content("folk " + this.folk[m].who).likes;
            for what in ["praise", "pie", "shiny", "idea"] { let v = (likes[what] ?? 1) - if f.gave[m] == what { 1 } else { 0 }; if this.can_give(n, what) && v > most { most = v * 1.0; best = what; } }
            if most > 0.0 {
                if m == 0 { this.say_so(this.name_of(n) + switch best { "praise" => " says you're doing well", "pie" => " brought you a pie", "shiny" => " gave you " + this.gift_cost(n, best) / 2 + " shinies", _ => " told you a good idea" }); }
                this.give(n, m, best);
            }
        }
        if m == 0 && f.fight[0] == 0 && this.swap == () && this.turn > 5 && random() < 0.09 { this.think_swap(n); }
        // A pillow fight, told three turns before
        let c = content("folk " + f.who);
        let busy = false;
        for k in 0..this.folk.len() { if this.folk[m].fight[k] > 0 || this.folk[k].warn[m] > 0 || this.folk[k].fight[n] > 0 { busy = true; } }
        if !busy && this.turn > 20 && this.may_fight(n, m) && f.bond[m] < 5.0 && this.fx(m, "calm") == 0 && this.might(n) > this.might(m) * 0.8 && random() < [0.03, 0.08, 0.13][this.keen(n)] * c.cross * (6.0 - f.bond[m]) / 3.0 {
            this.folk[n].warn[m] = 3;
            if m == 0 { this.news.push(#{ kind: "warn", n: n }); }
        }
    }
}
fn might(n) { let all = 2.0 + this.folk[n].age; for u in this.units { if u.n == n && u.dizzy == 0 && kind_of(u.kind).fights { all += 3.0 + u.hp; } } all }

fn think_swap(n) {
    let age = this.folk[n].age;
    let things = shuffled(["shiny", "idea", "blocks"]);
    let k = 6 + age * 5;
    let more = if this.folk[n].bond[0] >= 7.0 { 1.4 } else { 1.0 };
    this.swap = #{ n: n, want: things[0], many: k, gives: things[1], much: (k * more).round().to_int() };
    if !this.can_pay(n, things[1], this.swap.much) { this.swap = (); return; }
    this.news.push(#{ kind: "swap", n: n });
}
fn biggest(n) { let best = -1; for i in 0..this.towns.len() { if this.towns[i].by == n && (best < 0 || this.towns[i].blocks > this.towns[best].blocks) { best = i; } } best }
fn can_pay(n, what, k) { switch what { "shiny" => this.folk[n].shinies >= k, "idea" => this.folk[n].ideas >= k, _ => { let b = this.biggest(n); b >= 0 && this.towns[b].blocks >= k } } }
fn pay(n, what, k) { switch what { "shiny" => { this.folk[n].shinies += k; } "idea" => { this.folk[n].ideas += k; } _ => { let b = this.biggest(n); if b >= 0 { this.towns[b].blocks += k; } } } }

fn unseen(n) { let all = []; let k = 0; for s in this.folk[n].seen { if s == 0 { all.push(k); } k += 1; } all }
// Goes and looks: old huts and wonders of nature first, then wherever nobody has been
fn explore(i) {
    let u = this.units[i];
    let seen = this.folk[u.n].seen;
    let costs = this.costs(u.n, u.kind);
    let find = [];
    for h in this.huts { if seen[h] == 1 && this.apart(h, u.c) < 9 && costs[h] > 0 { find.push(h); } }
    if kind_of(u.kind).way != "sea" { for c in 0..this.count { if this.treat[c] >= 10 && seen[c] == 1 && !this.folk[u.n].shelf.contains("sight " + this.treat[c]) { find.push(c); } } }
    for list in [find, this.unseen(u.n)] {
        if list.len() == 0 { continue; }
        let way = hex_route(costs, this.wide, u.c, list);
        if way.len() > 0 && this.walk(i, way) { return true; }
    }
    this.units[i].wander = false; this.units[i].stay = true;
    false
}

fn move_rival(i) {
    let u = this.units[i];
    let n = u.n;
    if u.dizzy > 0 { return; }
    if u.kind == "wagon" {
        if u.to < 0 || !this.can_settle(n, u.to) { let s = this.best_sites(n, u.c, 1); this.units[i].to = if s.len() > 0 { s[0][0] } else { -1 }; }
        let to = this.units[i].to;
        if to < 0 { this.units.remove(i); this.folk[n].shinies += 15; return; }
        if to != u.c && !this.send(i, to) { return; }
        if this.units[i].c == to && this.can_settle(n, to) { this.units.remove(i); this.settle(n, to); }
        return;
    }
    if u.kind == "scout" || u.kind == "boat" { this.explore(i); return; }
    let f = this.folk[n];
    // Clashes that go well
    for k in 0..2 {
        let best = -1; let most = 0.0;
        for c in this.targets(i) { let r = this.clash(i, c); let v = r.they * 1.0 + (if r.wins { 4.0 } else { 0.0 }) - r.you * 1.1 - if r.you >= this.units[i].hp { 3.0 } else { 0.0 }; if v > most { most = v; best = c; } }
        if best >= 0 && (this.keen(n) > 0 || random(3) > 0) { this.do_clash(i, best); return; }
        if k == 1 || this.units[i].left <= 0 { return; }
        // Nearer to whoever it's about, unless it needs a rest
        let to = [];
        let fighting = false;
        for m in 0..this.folk.len() { if f.fight[m] > 0 { fighting = true; for t in this.towns { if t.by == m && t.safe == 0 && (!t.first || random(3) == 0) && f.seen[t.c] == 1 { to.push(t.c); } } for o in this.units { if o.n == m && o.dizzy == 0 && this.whose(o.c) == n { to.push(o.c); } } } }
        if fighting && u.hp > 1 && to.len() > 0 { let way = hex_route(this.costs(n, u.kind), this.wide, u.c, to); if way.len() > 0 && way.len() < 14 { this.walk(i, way); continue; } }
        break;
    }
    if u.hp > 1 && this.huts.len() > 0 && random(2) == 0 { this.explore(i); return; }
    let t = this.town_at(u.c);
    if t >= 0 && this.towns[t].by == n { return; }
    let homes = [];
    for t in this.towns { if t.by == n && this.unit_at(t.c) < 0 { homes.push(t.c); } }
    if homes.len() == 0 { return; }
    let way = hex_route(this.costs(n, u.kind), this.wide, u.c, homes);
    if way.len() > 0 { this.walk(i, way); }
}

// One piece of what happens between two of the player's turns
fn run(job) {
    let n = job[1];
    switch job[0] {
        "begin" => { this.begin(n); }
        "learn" => { if this.folk[n].cards.len() > 0 && random() < [0.4, 0.7, 1.0][this.keen(n)] { this.learn(n, this.choose_card(n)); } }
        "talk" => { this.talk_round(n); }
        "sites" => { this.sites_left = this.towns_and_wagons(n) < this.towns_most(n) && this.best_sites(n, this.towns[this.mine(n)[0]].c, 1).len() > 0; }
        "town" => {
            let i = job[2];
            if this.towns[i].by != n || this.towns[i].home != n { return; }
            for k in 0..3 { if this.towns[i].spare > 0 { let c = if random(6) < 2 - this.keen(n) { let free = this.free_tiles(i); if free.len() > 0 { free[random(free.len())] } else { -1 } } else { this.best_tile(i) }; if c >= 0 { this.take_tile(i, c); } } }
            // (Not everybody thinks of everything at once)
            if this.towns[i].make == "" && random() < [0.3, 0.5, 1.0][this.keen(n)] { this.towns[i].make = this.choose_item(i); }
            let cost = this.hurry_cost(i);
            if cost > 0 && this.folk[n].shinies > cost + 10 + 10 * this.folk[n].age && this.turns_for(i, this.towns[i].make) > 2 && this.keen(n) > random(2) { this.folk[n].shinies -= cost; this.towns[i].blocks = this.cost_of(n, this.towns[i].make); }
        }
        "unit" => { let i = this.unit_no(job[2]); if i >= 0 { this.move_rival(i); } }
        "go" => {
            let i = this.unit_no(job[2]);
            if i < 0 || this.units[i].dizzy > 0 { return; }
            // (Somebody unfriendly nearby is worth stopping for)
            for f in 1..this.folk.len() { if this.folk[0].fight[f] > 0 { for o in this.units { if o.n == f && o.dizzy == 0 && this.sees(o.c) && this.apart(o.c, this.units[i].c) <= 2 { this.units[i].to = -1; this.units[i].wander = false; return; } } } }
            if this.units[i].to >= 0 { this.send(i, this.units[i].to); } else if this.units[i].wander { this.explore(i); }
        }
        "round" => { this.round_ends(); }
        "yours" => { this.sheet = ""; this.sel = (); this.skip = []; this.advance(); }
    }
}
fn line_up(n) {
    let all = [["begin", n], ["learn", n], ["sites", n]];
    for i in this.mine(n) { all.push(["town", n, i]); }
    for u in this.units { if u.n == n { all.push(["unit", n, u.id]); } }
    all.push(["talk", n]);
    all
}
fn end_turn() {
    this.sheet = ""; this.sel = (); this.cur = ();
    let all = [];
    for n in 1..this.folk.len() { all += this.line_up(n); }
    all.push(["round", 0]);
    all.push(["begin", 0]);
    for u in this.units { if u.n == 0 { all.push(["go", 0, u.id]); } }
    all.push(["yours", 0]);
    this.queue = all;
    sound("turn");
}

/* ---- What needs the player ---- */

fn needs() {
    if this.queue.len() > 0 { return #{ kind: "wait" }; }
    if this.news.len() > 0 { return #{ kind: "news" }; }
    if this.folk[0].cards.len() > 0 { return #{ kind: "learn" }; }
    for i in 0..this.towns.len() { let t = this.towns[i]; if t.by == 0 && t.home == 0 && t.spare > 0 && this.free_tiles(i).len() > 0 { return #{ kind: "tile", id: i }; } }
    for i in 0..this.towns.len() { let t = this.towns[i]; if t.by == 0 && t.home == 0 && t.make == "" { return #{ kind: "town", id: i }; } }
    for u in this.units { if u.n == 0 && u.dizzy == 0 && u.left > 0 && !u.stay && !u.wander && u.to < 0 && !this.skip.contains(u.id) { return #{ kind: "unit", id: u.id }; } }
    #{ kind: "end" }
}
// Goes to whatever is next, and opens it
fn advance() {
    let need = this.needs();
    this.sheet = "";
    this.sel = ();
    this.aim = -1;
    switch need.kind {
        "news" | "learn" => { this.sheet = need.kind; }
        "tile" => { this.sel = need; this.look_at(this.towns[need.id].c); }
        "town" => { this.sel = need; this.sheet = "town"; this.tab = 0; this.look_at(this.towns[need.id].c); }
        "unit" => { this.choose_unit(need.id); }
        _ => {}
    }
    this.lights();
}
fn look_at(c) { let p = hex_place(c, this.wide); this.cx = p[0]; this.cz = p[1]; }
fn choose_unit(id) {
    let i = this.unit_no(id);
    if i < 0 { return; }
    this.sel = #{ kind: "unit", id: id };
    this.sheet = "";
    this.aim = -1;
    this.look_at(this.units[i].c);
    this.lights();
}
// Which hexagons light up for what's chosen
fn lights() {
    this.lit = []; this.aims = []; this.stars_at = []; this.lit_gives = [];
    this.light_up();
    if this.sel != () && this.sel.kind == "tile" { for c in this.lit { this.lit_gives.push(this.gives(0, c)); } }
    this.look_out();
}
// What the drawing needs that takes a while to find: what's next, and which goos are in sight, as [which, in a town, how many
// stand there already]
fn look_out() {
    this.due = this.needs();
    let food = 0;
    for t in this.towns { if t.by == 0 { food += surplus(t); } }
    this.sums = this.income(0) + [food, this.learn_cost(0)];
    this.out = [];
    let ours = [];
    for t in this.towns { if t.by == 0 { ours.push(t.c); } }
    for u in this.units { if u.n == 0 && u.dizzy == 0 { ours.push(u.c); } }
    let first = [];
    let i = -1;
    for u in this.units {
        i += 1;
        if u.dizzy > 0 || !this.sees(u.c) { continue; }
        if u.n != 0 { let near = false; for c in ours { if hex_apart(u.c, c, this.wide) <= 3 { near = true; break; } } if !near { continue; } }
        this.out.push([i, this.town_at(u.c) >= 0, if first.contains(u.c) { 1 } else { 0 }]);
        first.push(u.c);
    }
}
fn light_up() {
    if this.sel == () { return; }
    switch this.sel.kind {
        "tile" => { this.lit = this.free_tiles(this.sel.id); let b = this.best_tile(this.sel.id); if b >= 0 { this.stars_at = [b]; } }
        "unit" => {
            let i = this.unit_no(this.sel.id);
            if i < 0 { return; }
            let u = this.units[i];
            if u.dizzy > 0 { return; }
            if u.left > 0 {
                let far = hex_reach(this.costs(0, u.kind), this.wide, u.c, u.left);
                let full = [];
                for o in this.units { if o.dizzy == 0 { full.push(o.c); } }
                for c in 0..this.count { if far[c] > 0.0 && (!full.contains(c) || this.can_stop(u, c)) && this.sees(c) { this.lit.push(c); } }
            }
            this.aims = this.targets(i);
            if u.kind == "wagon" { for s in this.best_sites(0, u.c, 3) { this.stars_at.push(s[0]); } }
        }
    }
}
// What the big button says now
fn next_words() {
    if this.phase != "play" { return ""; }
    let need = this.due;
    if this.sel != () && this.sel.kind == "tile" && need.kind == "tile" { return "Best One"; }
    if this.sel != () && this.sel.kind == "unit" && need.kind == "unit" && this.sel.id == need.id { return "Rest"; }
    switch need.kind { "wait" => "Rivals...", "news" => "News!", "learn" => "Discover!", "tile" => "Town Grew", "town" => "Build", "unit" => "Next Goo", _ => "End Turn" }
}
fn press_next() {
    let need = this.needs();
    if need.kind == "wait" { return; }
    let on = this.sel != () && this.sel.kind == need.kind && this.sel.id == need.id;
    if need.kind == "end" { this.end_turn(); return; }
    sound("tap");
    if on && need.kind == "tile" { this.take_tile(need.id, this.best_tile(need.id)); }
    if on && need.kind == "unit" { this.skip.push(need.id); }
    this.advance();
}

/* ---- Pressing things ---- */

fn people_top() { 0.62 - (this.folk.len() - 1) * 0.12 }
fn sheet_open() { this.sheet != "" }

// A press on the map
fn tap(c) {
    if c < 0 || this.queue.len() > 0 { return; }
    if this.sel != () && this.sel.kind == "tile" && this.lit.contains(c) { this.take_tile(this.sel.id, c); sound("grow"); this.advance(); return; }
    let mine = -1;
    for u in this.units { if u.n == 0 && u.c == c && u.dizzy == 0 { mine = u.id; } }
    if this.sel != () && this.sel.kind == "unit" {
        let i = this.unit_no(this.sel.id);
        if i >= 0 && this.units[i].dizzy == 0 && this.units[i].c != c {
            if this.aims.contains(c) { this.aim = c; sound("tap"); return; }
            let t = this.town_at(c);
            if (mine < 0 && (t < 0 || this.towns[t].by == 0)) || this.lit.contains(c) {
                this.units[i].stay = false; this.units[i].wander = false;
                if this.send(i, c) { this.after_move(i); return; }
                this.say_so("It can't get there"); sound("no");
                return;
            }
        }
    }
    this.aim = -1;
    let t = this.town_at(c);
    if mine >= 0 && !(this.sel != () && this.sel.kind == "unit" && this.sel.id == mine) { sound("tap"); this.choose_unit(mine); return; }
    if t >= 0 && this.sees(c) {
        sound("tap");
        if this.towns[t].by == 0 { this.sel = #{ kind: "town", id: t }; this.sheet = "town"; this.lights(); }
        else { this.sel = #{ kind: "hex", id: c }; this.who = this.towns[t].home; this.sheet = "visit"; this.said_now = ""; this.lights(); }
        return;
    }
    if this.sees(c) { this.sel = #{ kind: "hex", id: c }; } else { this.sel = (); }
    this.lights();
}
fn after_move(i) {
    let u = this.units[i];
    if this.news.len() > 0 || this.folk[0].cards.len() > 0 { this.advance(); return; }
    this.lights();
    if u.left <= 0 && this.aims.len() == 0 || u.to >= 0 { this.advance(); }
}

fn draw_next() { #{ id: "next", x: 0.655, y: 1.44, w: 0.325, h: 0.135, label: this.next_words() } }
fn learn_box(i) { #{ x: 0.045 + i * 0.307, y: 0.5, w: 0.296, h: 0.62 } }
fn item_box(k) { #{ x: 0.045 + (k % 3) * 0.307, y: 0.83 + (k / 3) * 0.235, w: 0.296, h: 0.225 } }
fn world_box(i) { #{ x: 0.045 + (i % 2) * 0.46, y: 0.2 + (i / 2) * 0.32, w: 0.45, h: 0.305 } }
fn item_page() { let list = this.offers(this.sel.id)[this.tab]; let first = limit(this.look, 0, max(list.len() - 1, 0) / 6 * 6); list.extract(first, 6) }

fn spots() {
    if this.phase == "won" { return card_spots(this.end_buttons()); }
    if this.talking() { return talk_spots(); }
    let all = [];
    let close = #{ id: "close", x: 0.86, y: 0.0, w: 0.105, h: 0.1, label: "Close" };
    switch this.sheet {
        "worlds" => {
            for i in 0..4 { let b = world_box(i); if i == 0 || this.best[i - 1] > 0 { b.id = "world" + (i + 1); b.label = map_of(i + 1).name + ", " + this.best[i] + " of 3 stars"; all.push(b); } }
            all.push(#{ id: "world5", x: 0.045, y: 0.84, w: 0.91, h: 0.155, label: "A new world" });
            for i in 0..3 { all.push(#{ id: "size" + i, x: 0.26 + i * 0.235, y: 1.02, w: 0.225, h: 0.095, label: ["Small", "Medium", "Large"][i] + " new world" }); }
            for i in 0..3 { all.push(#{ id: "level" + i, x: 0.26 + i * 0.235, y: 1.13, w: 0.225, h: 0.095, label: ["Gentle", "Fair", "Sharp"][i] + " rivals" }); }
            all.push(#{ id: "start", x: 0.38, y: 1.36, w: 0.575, h: 0.14, label: "Start" });
            all.push(#{ id: "close", x: 0.045, y: 1.36, w: 0.31, h: 0.14, label: "Back" });
            return all;
        }
        "news" => { let n = this.news[0]; if n.kind == "swap" { all.push(#{ id: "yes", x: 0.5, y: 1.22, w: 0.42, h: 0.13, label: "Swap" }); all.push(#{ id: "no", x: 0.08, y: 1.22, w: 0.38, h: 0.13, label: "No, thank you" }); } else { all.push(#{ id: "yes", x: 0.2, y: 1.22, w: 0.6, h: 0.13, label: "Go on" }); } return all; }
        "learn" => { for i in 0..this.folk[0].cards.len() { let b = learn_box(i); let l = content("learn " + this.folk[0].cards[i]); b.id = "card" + i; b.label = l.name + ". " + l.says; all.push(b); } return all; }
        "town" => {
            let page = this.item_page();
            let t = this.towns[this.sel.id];
            for i in 0..page.len() { let b = item_box(i); b.id = "make" + i; b.label = item(page[i]).name + ", " + counted(this.turns_for(this.sel.id, page[i]), "turn") + ". " + item(page[i]).says; all.push(b); }
            let lists = this.offers(this.sel.id);
            for i in 0..3 { if lists[i].len() > 0 { all.push(#{ id: "tab" + i, x: 0.045 + i * 0.307, y: 0.725, w: 0.296, h: 0.09, label: ["Town", "Goos", "Great works"][i] }); } }
            if lists[this.tab].len() > 6 { all.push(#{ id: "more", x: 0.045, y: 1.32, w: 0.91, h: 0.085, label: "More" }); }
            if t.make != "" && this.hurry_cost(this.sel.id) > 0 { all.push(#{ id: "hurry", x: 0.045, y: 1.44, w: 0.59, h: 0.135, label: "Hurry it along for " + this.hurry_cost(this.sel.id) + (if this.hurry_cost(this.sel.id) == 1 { " shiny" } else { " shinies" }) }); }
            close.y = 0.545; all.push(close);
        }
        "people" => { for m in 1..this.folk.len() { if this.folk[0].met[m] { all.push(#{ id: "who" + m, x: 0.07, y: this.people_top() + 0.13 + (m - 1) * 0.27, w: 0.86, h: 0.25, label: this.name_of(m) + ", " + this.folk[0].bond[m] + " of 10 hearts" }); } } close.y = this.people_top() - 0.015; all.push(close); }
        "visit" => {
            let m = this.who;
            if this.may_visit(0, m) { for i in 0..4 { let what = ["praise", "pie", "shiny", "idea"][i]; if this.can_give(0, what) { all.push(#{ id: "give " + what, x: 0.07 + (i % 2) * 0.435, y: 0.83 + (i / 2) * 0.165, w: 0.425, h: 0.15, label: ["Say something nice", "Bring a pie", "Give shinies", "Share an idea"][i] }); } } }
            if this.folk[0].fight[m] > 0 && this.folk[0].shinies >= 20 { all.push(#{ id: "peace", x: 0.07, y: 1.17, w: 0.86, h: 0.12, label: "Make up, for 20 shinies" }); }
            if this.may_fight(0, m) { all.push(#{ id: "fight", x: 0.07, y: 1.17, w: 0.86, h: 0.12, label: "Start a pillow fight" }); }
            close.y = 0.335; all.push(close);
        }
        "ways" => { close.y = 0.125; all.push(close); }
        _ => {
            all.push(#{ id: "people", x: 0.86, y: 0.275, w: 0.12, h: 0.12, label: "Rivals" });
            all.push(#{ id: "ways", x: 0.86, y: 0.405, w: 0.12, h: 0.12, label: "Three ways to win" });
            all.push(#{ id: "worlds", x: 0.86, y: 0.535, w: 0.12, h: 0.12, label: "Worlds" });
            all.push(#{ id: "zoom", x: 0.86, y: 0.665, w: 0.12, h: 0.12, label: "Nearer or further" });
            if this.sel != () && this.sel.kind == "unit" && this.unit_no(this.sel.id) >= 0 {
                let i = this.unit_no(this.sel.id);
                let u = this.units[i];
                if this.aim >= 0 { all.push(#{ id: "clash", x: 0.02, y: 1.44, w: 0.3, h: 0.135, label: "Go!" }); all.push(#{ id: "not", x: 0.335, y: 1.44, w: 0.305, h: 0.135, label: "Not now" }); }
                else if u.dizzy == 0 {
                    if u.kind == "wagon" { if u.left > 0 && this.can_settle(0, u.c) { all.push(#{ id: "settle", x: 0.02, y: 1.44, w: 0.62, h: 0.135, label: "Settle here" }); } }
                    else { all.push(#{ id: "wander", x: 0.02, y: 1.44, w: 0.3, h: 0.135, label: "Explore by itself" }); all.push(#{ id: "stay", x: 0.335, y: 1.44, w: 0.305, h: 0.135, label: "Stay here until woken" }); }
                }
            }
        }
    }
    if this.queue.len() == 0 { all.push(this.draw_next()); }
    all
}
fn hurry_cost(i) { let t = this.towns[i]; if t.make == "" || ["part", "party", "fair"].contains(t.make) { return 0; } let left = this.cost_of(t.by, t.make) - t.blocks; if left <= 0 { 0 } else { left * 3 / 2 + 4 } }
fn end_buttons() { [["on", "Next World"], ["map", "Worlds"], ["look", "Look"]] }

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.phase == "won" {
        sound("tap");
        switch id { "on" => { this.go_world(if this.stage < 4 { this.stage + 1 } else { this.new_world() }); } "map" => { this.phase = "play"; this.over = true; this.open_worlds(); } _ => { this.phase = "play"; this.over = true; this.advance(); } }
        return "keep";
    }
    if this.queue.len() > 0 { return false; }
    let last = if id.len() > 0 { id.sub_string(id.len() - 1) } else { "" };
    let k = if "0123456789".contains(last) { parse_int(last) } else { 0 };
    switch id {
        "next" => { this.press_next(); }
        "close" => { sound("tap"); this.sheet = ""; if this.sel != () && this.sel.kind != "unit" { this.sel = (); } this.lights(); }
        "yes" | "no" => { this.answer(id == "yes"); }
        "people" | "ways" => { sound("tap"); this.sheet = id; }
        "worlds" => { this.open_worlds(); }
        "zoom" => { sound("tap"); this.zoom = (this.zoom + 1) % 3; }
        "wander" => { let i = this.unit_no(this.sel.id); this.units[i].wander = true; this.units[i].stay = false; this.units[i].to = -1; if this.units[i].left > 0 { this.explore(i); } sound("tap"); this.advance(); }
        "stay" => { this.units[this.unit_no(this.sel.id)].stay = true; sound("tap"); this.advance(); }
        "settle" => { let i = this.unit_no(this.sel.id); let c = this.units[i].c; this.units.remove(i); this.settle(0, c); this.near_home(c); sound("built"); this.advance(); }
        "clash" => { let i = this.unit_no(this.sel.id); this.do_clash(i, this.aim); this.aim = -1; this.advance(); }
        "not" => { this.aim = -1; sound("tap"); }
        "more" => { sound("tap"); this.look = if this.look + 6 >= this.offers(this.sel.id)[this.tab].len() { 0 } else { this.look + 6 }; }
        "hurry" => { let cost = this.hurry_cost(this.sel.id); if this.folk[0].shinies < cost { this.say_so("That takes " + (cost - this.folk[0].shinies) + " more shinies"); sound("no"); } else { this.folk[0].shinies -= cost; this.towns[this.sel.id].blocks = this.cost_of(0, this.towns[this.sel.id].make); sound("coin"); this.say_so("It will be done next turn"); } }
        "peace" => { this.folk[0].shinies -= 20; this.make_up(0, this.who); sound("heart"); this.said_now = "Fine. My arms were getting tired."; }
        "fight" => { this.begin_fight(0, this.who); sound("pillow"); this.said_now = "You want a pillow fight? You'll get one!"; }
        "start" => { this.go_world(if this.choice < 5 { this.choice } else { this.new_world() }); }
        _ => if id.starts_with("card") { let c = this.folk[0].cards[k]; this.learn(0, c); sound("learn"); this.say_so("Discovered: " + content("learn " + c).name); this.advance(); }
            else if id.starts_with("make") { this.towns[this.sel.id].make = this.item_page()[k]; sound("tap"); this.advance(); }
            else if id.starts_with("tab") { this.tab = k; this.look = 0; sound("tap"); }
            else if id.starts_with("who") { this.who = k; this.sheet = "visit"; this.said_now = ""; sound("tap"); }
            else if id.starts_with("give ") { let what = id.sub_string(5); let got = this.give(0, this.who, what); this.said_now = content("folk " + this.folk[this.who].who).thanks[if got > 1 { 2 } else if got > 0 { 1 } else { 0 }]; sound(if got > 0 { "heart" } else { "no" }); this.hearts_up = got; }
            else if id.starts_with("world") { this.choice = k; sound("tap"); }
            else if id.starts_with("size") { this.size = k; this.choice = 5; sound("tap"); }
            else if id.starts_with("level") { this.level = k; sound("tap"); }
            else { return false; }
    }
    "keep"
}
fn near_home(c) { for m in 1..this.folk.len() { for t in this.towns { if t.home == m && this.folk[0].met[m] && this.apart(t.c, c) <= 4 { this.warm(0, m, -1.0); this.say_so(this.name_of(m) + " thinks that's rather close"); return; } } } }
fn open_worlds() { sound("tap"); this.sheet = "worlds"; this.choice = min(this.stage, 5); }
// Made worlds are numbered so that every third is of the same size
fn new_world() { this.made += 1; 4 + this.made * 3 - 2 + this.size }
fn go_world(stage) { sound("built"); this.set_out(stage); this.begin_play(); }
fn begin_play() { this.advance(); }

fn answer(yes) {
    let n = this.news[0];
    this.news.remove(0);
    if n.kind == "swap" && this.swap != () {
        let s = this.swap;
        this.swap = ();
        if yes {
            if !this.can_pay(0, s.want, s.many) { this.say_so("You don't have that many"); sound("no"); }
            else if this.can_pay(s.n, s.gives, s.much) { this.pay(0, s.want, -s.many); this.pay(s.n, s.want, s.many); this.pay(s.n, s.gives, -s.much); this.pay(0, s.gives, s.much); this.warm(0, s.n, 1.0); sound("coin"); }
        } else { sound("tap"); }
    } else { sound("tap"); }
    if this.phase == "play" { this.advance(); }
}

/* ---- The map under a finger, and keys ---- */

fn spread() { [6.2, 8.6, 13.0][this.zoom] }
fn on_press(x, y) {
    if this.phase != "play" || this.sheet != "" || this.talking() { return false; }
    this.press = #{ x: x, y: y, cx: this.cx, cz: this.cz, moved: false };
    true
}
fn on_move(x, y) {
    let p = this.press;
    if p == () { return false; }
    if !p.moved && distance(p.x, p.y, x, y) < 0.03 { return false; }
    this.press.moved = true;
    this.cx = limit(p.cx - (x - p.x) * this.spread(), 0.0, this.wide * 1.0);
    this.cz = limit(p.cz - (y - p.y) * this.spread() * 1.25, 0.0, this.high * 0.866);
    glide_from("view x", this.cx); glide_from("view z", this.cz);
    true
}
fn on_release(x, y) {
    let p = this.press;
    this.press = ();
    if p == () || p.moved { return true; }
    if this.sheet != "" { return true; }
    this.cur = ();
    this.aim_camera();
    let at = on_ground(x, y, 0.12);
    if at != () { this.tap(hex_at(at.x, at.z, this.wide, this.high)); }
    "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.phase == "won" { if key == "Enter" || key == " " { return this.on_spot("on"); } return false; }
    if this.queue.len() > 0 { return false; }
    if this.sheet != "" {
        if key == "Backspace" || key == "Escape" { for s in this.spots() { if s.id == "close" { return this.on_spot("close"); } } return false; }
        if key == "n" { if this.sheet == "news" { return this.on_spot("yes"); } for s in this.spots() { if s.id == "next" { return this.on_spot("next"); } } return false; }
        if "123456".contains(key) && key.len() == 1 { let k = parse_int(key) - 1; let id = switch this.sheet { "learn" => "card" + k, "town" => "make" + k, _ => "" }; for s in this.spots() { if s.id == id { return this.on_spot(id); } } }
        return false;
    }
    if key.starts_with("Arrow") {
        if this.cur == () { this.cur = hex_at(limit(this.cx, 0.0, this.wide - 1.0), limit(this.cz, 0.0, (this.high - 1) * 0.866), this.wide, this.high); if this.cur < 0 { this.cur = 0; } }
        else {
            let r = this.cur / this.wide; let k = this.cur % this.wide;
            switch key { "ArrowLeft" => { k = max(k - 1, 0); } "ArrowRight" => { k = min(k + 1, this.wide - 1); } "ArrowUp" => { r = max(r - 1, 0); } _ => { r = min(r + 1, this.high - 1); } }
            this.cur = r * this.wide + k;
        }
        this.look_at(this.cur);
        return true;
    }
    switch key {
        "Enter" => { if this.cur != () { this.tap(this.cur); } else { this.press_next(); } }
        "n" | " " => { this.press_next(); }
        "z" => { return this.on_spot("zoom"); }
        "m" => { this.open_worlds(); }
        "p" => { return this.on_spot("people"); }
        "g" => { return this.on_spot("ways"); }
        "e" | "r" | "t" | "f" => { let id = switch key { "e" => "wander", "r" => "stay", "t" => "settle", _ => "clash" }; for s in this.spots() { if s.id == id { return this.on_spot(id); } } return false; }
        "Backspace" => { this.sel = (); this.aim = -1; this.cur = (); this.lights(); }
        _ => return false
    }
    "keep"
}

fn on_frame(seconds) {
    if this.pops != () { this.pops = (); }
    if this.talk_frame(seconds) { return true; }
    let moving = false;
    if this.note_time > 0.0 { this.note_frame(seconds); moving = true; }
    if (this.blast ?? 0.0) > 0.0 { this.blast -= seconds * 0.6; moving = true; }
    if this.queue.len() > 0 {
        // A rival's turn is spread over several moments, so none of them takes long
        this.time += seconds;
        for k in 0..3 { if this.queue.len() > 0 { let job = this.queue[0]; this.queue.remove(0); this.run(job); if ["town", "unit", "go", "begin"].contains(job[0]) { break; } } }
        if this.queue.len() > 0 { this.look_out(); }
        return true;
    }
    moving
}
fn hush() { this.talk = []; this.said = 0; if this.sheet == "" && this.sel == () && this.phase == "play" { this.advance(); } }
fn finished() { false }
fn status() { "" }

/* ---- A demo: a land well under way, played from there ---- */

fn watch_start() {
    this.level = 2;
    this.set_out(1 + random(4));
    this.talk = []; this.said = 0;
    // The first ages have gone by: everybody has more towns, more land, and some discoveries (playing those turns out
    // here would be too long at a go)
    this.turn = 22;
    for n in 0..this.folk.len() {
        let home = this.towns[this.mine(n)[0]].c;
        this.see(n, home, 7);
        let site = this.best_sites(n, home, 1);
        if site.len() > 0 { this.settle(n, site[0][0]); }
        for k in 0..6 { this.draw_cards(n); if this.folk[n].cards.len() > 0 { this.learn(n, this.choose_card(n)); } }
        for i in this.mine(n) {
            this.towns[i].size = 3; this.towns[i].spare = 0; this.towns[i].blocks = 14;
            for k in 0..3 { let c = this.best_tile(i); if c >= 0 { this.towns[i].spare += 1; this.take_tile(i, c); } }
            this.towns[i].built.push("garden");
        }
        // (The player's tribe has a little to choose straight away)
        if n == 0 { let i = this.mine(n)[0]; this.towns[i].spare = 1; this.towns[i].size = 4; }
        else { for i in this.mine(n) { this.towns[i].make = this.choose_item(i); } }
        this.folk[n].shinies = 40; this.folk[n].ideas = if n == 0 { this.learn_cost(n) } else { 10 };
        this.tell_gains(n);
        if n == 0 { this.draw_cards(n); }
    }
    this.news = [];
    this.swap = (); this.pops = (); this.note_time = 0.0; this.zoom = 1;
    this.tip = #{ turn: this.turn, stop: 0, tried: [], make: "" };
    this.advance();
}
// Somewhere on the map that no button covers
fn clear_at(at) { at != () && at.x > 0.03 && at.x < 0.83 && at.y > 0.22 && at.y < 1.27 }
fn press_hex(c, aim) {
    this.aim_camera();
    let at = this.seen_at(c, 0.12);
    if this.clear_at(at) { #{ act: ["press", at.x, at.y], aim: aim, rest: 0.9 } } else { () }
}
fn next_press() {
    if this.queue.len() > 0 { return (); }
    if this.phase == "won" { if this.tip.stop == 9 { return "next"; } this.tip.stop = 9; return ["wait", 4.0]; }
    let next = ["spot", "next"];
    switch this.sheet {
        "news" => { let n = this.news[0]; let no = n.kind == "swap" && this.swap != () && !this.can_pay(0, this.swap.want, this.swap.many); return #{ act: ["spot", if no { "no" } else { "yes" }], aim: 1.8 }; }
        "learn" => return #{ act: ["spot", "card" + this.folk[0].cards.index_of(this.choose_card(0))], aim: 1.6 },
        "town" => {
            let i = this.sel.id;
            if this.towns[i].make != "" { return ["spot", "close"]; }
            if this.tip.make == "" { this.tip.make = this.choose_item(i); if this.tip.make == "" { this.tip.make = "fair"; } return ["wait", 0.6]; }
            let lists = this.offers(i);
            for k in 0..3 {
                let at = lists[k].index_of(this.tip.make);
                if at < 0 { continue; }
                if this.tab != k { return ["spot", "tab" + k]; }
                if at / 6 != this.look / 6 { return ["spot", "more"]; }
                this.tip.make = "";
                return #{ act: ["spot", "make" + (at % 6)], aim: 1.2 };
            }
            this.tip.make = "";
            return ["spot", "close"];
        }
        "people" => {
            if this.tip.stop == 1 { for m in 1..this.folk.len() { if this.folk[0].met[m] { this.tip.stop = 2; return ["spot", "who" + m]; } } }
            return ["spot", "close"];
        }
        "visit" => {
            if this.tip.stop == 2 { this.tip.stop = 3; if this.may_visit(0, this.who) { return #{ act: ["spot", "give praise"], aim: 1.2, rest: 2.0 }; } }
            return #{ act: ["spot", "close"], aim: 0.8 };
        }
        "ways" => { if this.tip.stop == 4 { this.tip.stop = 5; return ["wait", 3.0]; } return ["spot", "close"]; }
        "worlds" => return ["spot", "close"],
        _ => {}
    }
    let need = this.needs();
    let chosen = this.sel != () && this.sel.kind == need.kind && this.sel.id == need.id;
    switch need.kind {
        "tile" => {
            if !chosen { return next; }
            let c = this.best_tile(need.id);
            let press = this.press_hex(c, 1.3);
            return if press == () { next } else { press };
        }
        "unit" => {
            if !chosen { return next; }
            if this.aim >= 0 { return #{ act: ["spot", "clash"], aim: 1.6, rest: 1.2 }; }
            let i = this.unit_no(need.id);
            let u = this.units[i];
            let tried = "" + need.id + " " + this.turn;
            if u.left <= 0 || this.tip.tried.contains(tried) { return next; }
            this.tip.tried.push(tried);
            if u.kind == "scout" || u.kind == "boat" { return ["spot", "wander"]; }
            let to = -1;
            if u.kind == "wagon" {
                let s = this.best_sites(0, u.c, 1);
                if this.can_settle(0, u.c) && (s.len() == 0 || s[0][0] == u.c) { return #{ act: ["spot", "settle"], aim: 1.2, rest: 1.5 }; }
                if s.len() > 0 { to = s[0][0]; }
            } else {
                let most = 0;
                for c in this.targets(i) { let r = this.clash(i, c); let v = r.they * 2 - r.you; if v > most { most = v; to = c; } }
                // (Otherwise it goes to stand at a town with nobody at home)
                if to < 0 { let homes = []; for t in this.towns { if t.by == 0 && this.unit_at(t.c) < 0 { homes.push(t.c); } } if homes.len() > 0 { let way = hex_route(this.costs(0, u.kind), this.wide, u.c, homes); if way.len() > 0 { to = way[way.len() - 1]; } } }
            }
            if to >= 0 { let press = this.press_hex(to, 1.0); if press != () { return press; } }
            return if u.kind == "wagon" { next } else { ["spot", "stay"] };
        }
        "end" => {
            // Between turns it calls on a neighbor, looks at the ways to win, and sees the whole land
            if this.tip.stop == 0 { this.tip.stop = 1; return ["spot", "people"]; }
            if this.tip.stop == 3 { this.tip.stop = 4; return ["spot", "ways"]; }
            if this.tip.stop == 5 { this.tip.stop = 6; return ["spot", "zoom"]; }
            if this.tip.stop == 6 { this.tip.stop = 7; return #{ act: ["spot", "zoom"], aim: 2.5 }; }
            if this.turn >= this.tip.turn + 5 { return "next"; }
            this.tip.tried = [];
            return next;
        }
        _ => return next,
    }
}

/* ---- The land, in pieces of 4 by 4 hexagons that are only made again when something in them changes ---- */

fn touch(c) { let k = (c / this.wide / 4) * ((this.wide + 3) / 4) + (c % this.wide) / 4; this.fresh[k] += 1; }
fn touch_all() { for k in 0..this.fresh.len() { this.fresh[k] += 1; } }

fn aim_camera() {
    let x = glide("view x", this.cx * 1.0); let z = glide("view z", this.cz * 1.0); let far = glide("view far", this.spread() / 0.536);
    // (Above a sheet, so the town it's about stays in view)
    z += far * glide("view up", if this.sheet == "town" { 0.25 } else { 0.045 });
    camera(x, far * 0.77, z + far * 0.64, x, 0, z, 30);
    [x, z, far * 0.536]
}
// Whether a piece of the ground, so far across, can be seen. The view is wider the farther off it is.
fn in_view(v, x, z, far) { z > v[1] - v[2] * 1.65 - far && z < v[1] + v[2] * 0.78 + far && abs(x - v[0]) < v[2] * 0.52 + max(v[1] - z + far, 0.0) * 0.22 + far }
fn rope(n) { "roof" + this.folk[n].who }
fn skin(n) { content("folk " + this.folk[n].who).color }

fn hex(c, p, y, h, w, color, look) { solid_can(#{ x: p[0], y: y, z: p[1], w: w * 1.1547, h: h, round: 0.03, sides: 6, color: color, look: look }); }

// (Seen from far off, everything is made of fewer things)
fn far_off() { this.zoom == 2 }
fn draw_piece(k) {
    let across = (this.wide + 3) / 4;
    let r0 = k / across * 4; let k0 = k % across * 4;
    let seen = this.folk[0].seen;
    let cold = this.winter();
    for r in r0..min(r0 + 4, this.high) { for q in k0..min(k0 + 4, this.wide) {
        let c = r * this.wide + q;
        let p = hex_place(c, this.wide);
        if seen[c] == 0 {
            let s = 1.25 + luck(c) * 0.35;
            solid_ball(#{ x: p[0], y: 0.16 + luck(c + 7) * 0.12, z: p[1], w: s, h: 0.62, d: s, color: "mist" });
            continue;
        }
        let l = this.land[c];
        if l == "~" { this.draw_wet(c, p, cold); continue; }
        this.draw_dry(c, p, l, cold);
    } }
}

fn draw_wet(c, p, cold) {
    let t = this.treat[c];
    let near = false;
    if cold { for k in this.around(c, 1) { if this.land[k] != "~" { near = true; } } if near { hex(c, p, -0.03, 0.12, 0.97, "ice", "plain"); } }
    if t == 1 && !near { for i in 0..if this.far_off() { 1 } else { 2 } { solid_ball(#{ x: p[0] - 0.16 + i * 0.3, y: 0.0, z: p[1] + 0.1 - i * 0.16, w: 0.16, h: 0.13, d: 0.09, color: ["blorp", "berry"][i] }); solid_can(#{ x: p[0] - 0.16 + i * 0.3, y: 0.012, z: p[1] + 0.1 - i * 0.16, w: 0.34, h: 0.012, color: "foam" }); } }
    if this.work_at[c] == 1 && this.town_at(c) < 0 { solid_model(if luck(c) < 0.5 { "buoy" } else { "raft" }, #{ x: p[0] + 0.08, z: p[1] - 0.05, y: 0.02, turn: luck(c) * 360.0 }); }
}

fn draw_dry(c, p, l, cold) {
    let x = p[0]; let z = p[1];
    let near = false;
    for k in this.around(c, 1) { if this.land[k] == "~" { near = true; } }
    if near { if !this.far_off() { hex(c, p, -0.06, 0.16, 1.42, "foam", "plain"); } hex(c, p, -0.05, 0.2, 1.26, "sand", "sand"); }
    let white = cold && (l == "g" || l == "f" || l == "h");
    let tone = switch l { "f" => "forest", "h" => "hill", "M" | "V" => "rock", "s" => "desert", "n" => "snow", _ => "meadow" };
    let look = switch l { "M" | "V" => "rock", "s" => "sand", "n" => "plain", _ => "grass" };
    if white { tone = "snow"; look = "plain"; }
    else if look == "grass" { tone = mix(tone, if luck(c + 3) < 0.5 { "#ffffff" } else { "#1f6a30" }, luck(c) * 0.09); }
    hex(c, p, -0.09, 0.5, 1.0, tone, look);
    let top = 0.16;
    if this.river[c] == 1 {
        for k in this.around(c, 1) { if k != c && (this.river[k] == 1 || this.land[k] == "~") {
            let o = hex_place(k, this.wide);
            let dx = o[0] - x; let dz = o[1] - z;
            let turn = atan(dx, dz) * 57.29578;
            solid_block(#{ x: x + dx * 0.26, y: top - 0.005, z: z + dz * 0.26, w: 0.38, h: 0.04, d: 0.56, round: 0.02, turn: turn, color: "sand", look: "sand" });
            solid_block(#{ x: x + dx * 0.26, y: top + 0.012, z: z + dz * 0.26, w: 0.27, h: 0.04, d: 0.56, turn: turn, color: if cold { "ice" } else { "river" }, look: if cold { "plain" } else { "water" }, flow: 0.4 });
        } }
        solid_can(#{ x: x, y: top + 0.013, z: z, w: 0.27, h: 0.042, color: if cold { "ice" } else { "river" }, look: if cold { "plain" } else { "water" } });
    }
    if this.town_at(c) >= 0 { return; }
    for w in this.wonder_at.keys() { if this.wonder_at[w] == c { solid_model("work " + w, #{ x: x, y: top, z: z }); return; } }
    let t = this.treat[c];
    if t >= 10 { solid_model("sight " + t, #{ x: x, y: top, z: z }); return; }
    if this.huts.contains(c) { solid_model("old hut", #{ x: x, y: top, z: z, turn: luck(c) * 90.0 }); return; }
    let work = this.work_at[c] == 1;
    if work { solid_model(if l == "g" && this.far_off() { "far on g" } else { "work on " + l }, #{ x: x, y: top, z: z, turn: if l == "g" { 30.0 } else { luck(c) * 40.0 - 20.0 } }); }
    switch t {
        1 => { solid_ball(#{ x: x - 0.12, y: top + 0.1, z: z - 0.16, w: 0.4, h: 0.32, d: 0.36, color: "leaves", look: "grass" }); for i in 0..4 { solid_ball(#{ x: x - 0.24 + i * 0.085, y: top + 0.14 + luck(i) * 0.1, z: z + 0.0 - (i % 2) * 0.03, size: 0.075, color: "berry" }); } }
        2 => for i in 0..3 { solid_ball(#{ x: x - 0.2 + i * 0.17, y: top + 0.05, z: z + 0.12 + (i % 2) * 0.12, w: 0.24, h: 0.2, d: 0.2, color: "cap" }); },
        3 => for i in 0..3 { solid_can(#{ x: x - 0.2 + i * 0.18, y: top + 0.08, z: z + 0.1 - (i % 2) * 0.2, w: 0.17, h: 0.2, top: 0.1, tilt: 20.0, roll: -20.0 + i * 25.0, color: ["#ff9fc0", "#ffd0a0", "#c9a8ff"][i] }); },
        4 => for i in 0..4 { solid_can(#{ x: x - 0.18 + (i % 2) * 0.2 + i * 0.03, y: top + 0.12, z: z - 0.1 + (i / 2) * 0.2, w: 0.13, h: 0.34 + (i % 2) * 0.12, top: 0.2, sides: 6, roll: (i - 1.5) * 9.0, color: ["#5fe0f0", "#ff9ae0", "#ffe27a", "#8fb4ff"][i], look: "jelly" }); },
        _ => {}
    }
    if t > 0 && !work && l != "h" { return; }
    switch l {
        "f" => { let n = if work { 1 } else if this.far_off() { 1 + c % 2 } else { 2 + (c % 3) / 2 }; for i in 0..n { let a = luck(c) * 6.28 + i * 6.28 / n; let s = 0.95 + luck(c * 3 + i) * 0.4; if this.far_off() { solid_ball(#{ x: x + a.cos() * 0.2, y: top + 0.2, z: z + a.sin() * 0.2, w: 0.44 * s, h: 0.58 * s, d: 0.44 * s, color: if cold { "#dfeef2" } else if luck(c + i) < 0.5 { "leaves" } else { "leaves2" }, look: "grass" }); continue; } solid_tree(#{ x: x + a.cos() * 0.27, y: top - 0.02, z: z + a.sin() * 0.25 - 0.03, w: 0.42 * s, h: 0.66 * s, color: if cold { "#dfeef2" } else if luck(c + i) < 0.5 { "leaves" } else { "leaves2" }, trunk: "wood", seed: c * 3 + i, kind: if c / this.wide < this.high / 3 { "pine" } else { "leafy" } }); } }
        "h" => if !work { solid_model("hill " + c % 3, #{ x: x, y: top, z: z, turn: luck(c) * 360.0 }); },
        "M" => solid_model("mountain " + c % 3, #{ x: x, y: top - 0.05, z: z, turn: luck(c) * 360.0 }),
        "V" => solid_model("volcano", #{ x: x, y: top - 0.05, z: z }),
        "g" => if !work && !this.far_off() && this.river[c] == 0 && luck(c + 11) < 0.4 { for i in 0..2 { solid_ball(#{ x: x - 0.3 + luck(c + i * 5) * 0.6, y: top + 0.02, z: z - 0.28 + luck(c + i * 9) * 0.56, size: 0.07, color: ["cap", "#ffd84a", "#ff9ac8"][(c + i) % 3] }); } },
        "s" => if !work && luck(c + 5) < 0.4 { solid_model("cactus", #{ x: x - 0.1, y: top, z: z, turn: luck(c) * 360.0 }); },
        "n" => if !work && luck(c + 5) < 0.6 { solid_tree(#{ x: x + 0.1, y: top - 0.02, z: z - 0.1, w: 0.34, h: 0.55, color: "#cfe6ea", trunk: "wood", seed: c, kind: "pine" }); },
        _ => {}
    }
}

/* ---- Things that are made once ---- */

fn make_models() {
    if !model("ready") { return; }
    solid_ball(#{ size: 0.01, color: "cap" });
    end_model();
    if model("buoy") { solid_can(#{ y: 0.05, w: 0.2, h: 0.12, round: 0.04, color: "berry" }); solid_can(#{ y: 0.18, w: 0.12, h: 0.18, top: 0.2, color: "cap" }); end_model(); }
    if model("raft") { for i in 0..3 { solid_block(#{ x: -0.13 + i * 0.13, y: 0.04, w: 0.12, h: 0.09, d: 0.46, round: 0.04, color: "wood", look: "wood" }); } solid_can(#{ y: 0.3, w: 0.03, h: 0.45, color: "wood" }); solid_block(#{ x: 0.1, y: 0.33, w: 0.2, h: 0.24, d: 0.02, round: 0.01, color: "cap" }); end_model(); }
    if model("old hut") {
        solid_can(#{ y: 0.02, w: 0.72, h: 0.08, round: 0.03, color: "#8d93a8", look: "stone" });
        for i in 0..5 { let a = i * 1.257; let h = [0.5, 0.22, 0.42, 0.14, 0.46][i]; solid_can(#{ x: a.cos() * 0.26, y: h / 2.0 + 0.04, z: a.sin() * 0.26, w: 0.13, h: h, round: 0.02, color: "#b9bdcf", look: "rock" }); }
        solid_block(#{ x: 0.24, y: 0.51, z: -0.12, w: 0.14, h: 0.09, d: 0.5, round: 0.02, turn: 28, color: "#a3a8bd", look: "rock" });
        solid_ball(#{ y: 0.17, w: 0.2, h: 0.2, d: 0.2, color: "glowy", look: "glow" });
        end_model();
    }
    for k in 0..3 {
        if model("hill " + k) { for i in 0..3 { let a = i * 2.1 + k; solid_ball(#{ x: a.cos() * 0.2, y: 0.02, z: a.sin() * 0.2, w: 0.6 - i * 0.09, h: 0.46 - i * 0.07 + k * 0.04, d: 0.56 - i * 0.08, color: mix("hill", "meadow", 0.2 + i * 0.22), look: "grass" }); } solid_ball(#{ x: 0.24, y: 0.12, z: 0.26, w: 0.17, h: 0.15, d: 0.16, color: "rock", look: "rock" }); end_model(); }
        if model("mountain " + k) {
            for i in 0..3 {
                let a = i * 2.2 + k * 0.7; let h = [1.0, 0.68, 0.55][i] + k * 0.06; let w = [0.78, 0.55, 0.5][i]; let off = [0.05, 0.25, 0.27][i];
                solid_can(#{ x: a.cos() * off, y: h / 2.0, z: a.sin() * off, w: w, h: h, top: 0.16, sides: 6, round: 0.03, turn: i * 25.0 + k * 11, color: mix("rock", "#6f7fae", i * 0.2), look: "rock" });
                solid_can(#{ x: a.cos() * off, y: h * 0.86, z: a.sin() * off, w: w * 0.47, h: h * 0.34, top: 0.3, sides: 6, round: 0.03, turn: i * 25.0 + k * 11, color: "cap" });
            }
            end_model();
        }
    }
    if model("volcano") {
        solid_can(#{ y: 0.5, w: 1.05, h: 1.0, top: 0.42, round: 0.04, color: "#75587c", look: "rock" });
        solid_can(#{ y: 0.985, w: 0.36, h: 0.06, color: "lava", look: "glow" });
        for i in 0..4 { let a = i * 1.6 + 0.4; solid_block(#{ x: a.sin() * 0.34, y: 0.55, z: a.cos() * 0.34, w: 0.09, h: 0.75, d: 0.07, round: 0.035, turn: a * 57.3, tilt: -17.5, color: "lava", look: "glow" }); }
        end_model();
    }
    if model("cactus") { solid_can(#{ y: 0.18, w: 0.13, h: 0.4, round: 0.06, color: "leaves" }); solid_ball(#{ x: 0.12, y: 0.24, w: 0.1, h: 0.18, d: 0.1, color: "leaves" }); solid_ball(#{ y: 0.4, size: 0.08, color: "berry" }); solid_ball(#{ x: -0.28, y: 0.04, z: 0.15, w: 0.2, h: 0.14, d: 0.18, color: "rock", look: "rock" }); end_model(); }
    // Land that somebody works
    if model("work on g") { for i in 0..3 { solid_block(#{ x: -0.25 + i * 0.25, y: 0.045, w: 0.17, h: 0.12, d: 0.66 - abs(i - 1) * 0.12, round: 0.06, color: ["#f4c542", "#7fc24a", "#f4c542"][i], look: "grass" }); } end_model(); }
    if model("far on g") { solid_block(#{ y: 0.045, w: 0.5, h: 0.12, d: 0.62, round: 0.06, color: "#d9bf45", look: "grass" }); end_model(); }
    if model("work on f") { for i in 0..3 { solid_can(#{ x: [-0.08, 0.08, 0.0][i], y: [0.07, 0.07, 0.19][i], z: 0.26, w: 0.14, h: 0.4, roll: 90, round: 0.02, turn: 0, color: "wood", look: "wood" }); } end_model(); }
    if model("work on h") { solid_ball(#{ y: 0.02, w: 0.8, h: 0.72, d: 0.7, color: mix("hill", "meadow", 0.3), look: "grass" }); solid_can(#{ y: 0.12, z: 0.3, w: 0.32, h: 0.12, tilt: 90, color: "wood" }); solid_can(#{ y: 0.12, z: 0.33, w: 0.24, h: 0.12, tilt: 90, color: "ink" }); solid_block(#{ x: 0.3, y: 0.08, z: 0.32, w: 0.2, h: 0.12, d: 0.16, round: 0.03, color: "steel" }); solid_ball(#{ x: 0.3, y: 0.15, z: 0.32, w: 0.16, h: 0.12, d: 0.12, color: "gold" }); end_model(); }
    for l in ["M", "V"] { if model("work on " + l) { solid_can(#{ x: 0.3, y: 0.3, z: 0.34, w: 0.04, h: 0.6, color: "wood" }); solid_block(#{ x: 0.41, y: 0.5, z: 0.34, w: 0.22, h: 0.15, d: 0.02, round: 0.01, color: "berry" }); solid_block(#{ x: 0.05, y: 0.12, z: 0.42, w: 0.24, h: 0.2, d: 0.2, round: 0.03, color: "cream" }); end_model(); } }
    if model("work on s") { solid_can(#{ y: 0.2, w: 0.035, h: 0.42, color: "cap" }); for i in 0..3 { solid_can(#{ y: 0.4 + i * 0.022, w: 0.56 - i * 0.17, h: 0.09, top: 0.3, color: ["berry", "cap", "berry"][i] }); } solid_block(#{ x: 0.25, y: 0.03, z: 0.25, w: 0.18, h: 0.03, d: 0.34, round: 0.015, turn: 25, color: "sea2" }); end_model(); }
    if model("work on n") { solid_ball(#{ y: 0.02, w: 0.6, h: 0.56, d: 0.56, color: "cap" }); solid_can(#{ y: 0.08, z: 0.27, w: 0.26, h: 0.2, tilt: 90, color: "#cfe2f4" }); solid_can(#{ y: 0.08, z: 0.33, w: 0.17, h: 0.12, tilt: 90, color: "ink" }); end_model(); }
    this.make_sights();
    this.make_goos();
    this.make_works();
}

fn make_sights() {
    if model("sight 10") { solid_can(#{ y: 0.04, w: 0.8, h: 0.12, round: 0.04, color: "#e9c9a0", look: "rock" }); solid_can(#{ y: 0.1, w: 0.55, h: 0.03, color: "sea2", look: "glow" }); for i in 0..4 { solid_ball(#{ y: 0.25 + i * 0.22, w: 0.16 + i * 0.09, h: 0.3, d: 0.16 + i * 0.09, color: fade("cap", 0.75) }); } end_model(); }
    if model("sight 11") { for i in 0..5 { solid_can(#{ y: 0.09 + i * 0.17, x: i * 0.02, w: 0.82 - i * 0.12, h: 0.18, top: 0.86, sides: 6, round: 0.03, turn: i * 9, color: ["#e8553f", "#ff9f40", "#ffd84a", "#58c06a", "#4f8ff0"][i], look: "rock" }); } solid_can(#{ x: 0.1, y: 0.95, w: 0.2, h: 0.18, top: 0.3, sides: 6, color: "#a767e8", look: "rock" }); end_model(); }
    if model("sight 12") { for i in 0..7 { let a = i * 0.5236; solid_ball(#{ x: a.cos() * 0.34, y: 0.08 + a.sin() * 0.62, w: 0.26, h: 0.27, d: 0.24, color: "#d9a07a", look: "rock" }); } solid_ball(#{ x: 0.2, y: 0.05, z: 0.3, w: 0.18, h: 0.12, d: 0.15, color: "#c98d68", look: "rock" }); end_model(); }
    if model("sight 13") { solid_tree(#{ y: -0.02, w: 1.15, h: 1.5, color: "#e58fb8", trunk: "wood", seed: 5 }); end_model(); }
    if model("sight 14") { for i in 0..6 { let a = i * 1.0472; solid_can(#{ x: a.cos() * 0.27, y: 0.3, z: a.sin() * 0.27, w: 0.17, h: 0.6 + (i % 2) * 0.24, top: 0.12, sides: 6, roll: a.cos() * -12.0, tilt: a.sin() * 12.0, color: ["#66d9ff", "#b48cff"][i % 2], look: "jelly" }); } solid_ball(#{ y: 0.12, w: 0.4, h: 0.3, d: 0.4, color: "glowy", look: "glow" }); end_model(); }
    if model("sight 15") { solid_ball(#{ y: 0.3, w: 0.78, h: 0.9, d: 0.7, color: "#a3a2b8", look: "rock" }); for i in 0..2 { solid_ball(#{ x: -0.14 + i * 0.28, y: 0.48, z: 0.29, w: 0.15, h: 0.17, d: 0.12, color: "cap" }); solid_ball(#{ x: -0.13 + i * 0.27, y: 0.47, z: 0.345, w: 0.08, h: if i == 1 { 0.03 } else { 0.1 }, d: 0.06, color: "ink" }); } solid_ball(#{ x: -0.2, y: 0.73, w: 0.3, h: 0.14, d: 0.3, color: "leaves2", look: "grass" }); end_model(); }
}

fn make_goos() {
    if model("cart") { solid_block(#{ y: 0.17, z: -0.05, w: 0.3, h: 0.1, d: 0.46, round: 0.02, color: "wood", look: "wood" }); for i in 0..4 { solid_can(#{ x: if i < 2 { -0.17 } else { 0.17 }, y: 0.1, z: if i % 2 == 0 { -0.18 } else { 0.1 }, w: 0.19, h: 0.05, roll: 90, round: 0.01, color: "wood" }); } solid_can(#{ y: 0.36, z: -0.12, w: 0.34, h: 0.32, roll: 90, turn: 90, round: 0.08, color: "cap" }); end_model(); }
    if model("cushion") { solid_block(#{ y: 0.18, z: 0.17, w: 0.34, h: 0.24, d: 0.12, round: 0.06, color: "cap" }); for i in 0..2 { solid_block(#{ x: -0.07 + i * 0.14, y: 0.18, z: 0.17, w: 0.035, h: 0.243, d: 0.125, round: 0.05, color: "sea2" }); } end_model(); }
    if model("cannon") { solid_can(#{ y: 0.2, z: 0.2, w: 0.2, h: 0.36, top: 1.25, tilt: 65, round: 0.03, color: "sea", look: "plain" }); solid_can(#{ y: 0.28, z: 0.365, w: 0.19, h: 0.03, tilt: 65, color: "ink" }); for i in 0..2 { solid_can(#{ x: -0.14 + i * 0.28, y: 0.09, z: 0.14, w: 0.18, h: 0.05, roll: 90, color: "wood" }); } end_model(); }
    if model("spring") { for i in 0..5 { solid_can(#{ y: 0.03 + i * 0.045, w: 0.27 - (i % 2) * 0.05, h: 0.03, round: 0.014, tilt: if i % 2 == 0 { 9.0 } else { -9.0 }, color: "steel" }); } end_model(); }
    if model("hull") { solid_ball(#{ y: 0.05, w: 0.38, h: 0.26, d: 0.78, color: "wood", look: "wood" }); solid_block(#{ y: 0.14, w: 0.28, h: 0.05, d: 0.5, round: 0.02, color: "cream" }); solid_can(#{ y: 0.46, z: -0.08, w: 0.035, h: 0.7, color: "wood" }); solid_block(#{ y: 0.56, z: -0.05, w: 0.44, h: 0.38, d: 0.03, round: 0.015, tilt: -6, color: "cap" }); solid_block(#{ y: 0.56, z: -0.04, w: 0.445, h: 0.1, d: 0.034, round: 0.015, tilt: -6, color: "berry" }); end_model(); }
    if model("float") { solid_ball(#{ y: 1.02, w: 0.62, h: 0.7, d: 0.62, color: "berry" }); solid_ball(#{ y: 1.02, w: 0.3, h: 0.704, d: 0.63, color: "cap" }); solid_can(#{ y: 0.63, w: 0.26, h: 0.14, top: 1.5, color: "gold" }); for i in 0..4 { solid_can(#{ x: if i < 2 { -0.12 } else { 0.12 }, z: if i % 2 == 0 { -0.12 } else { 0.12 }, y: 0.48, w: 0.015, h: 0.36, color: "wood" }); } solid_block(#{ y: 0.26, w: 0.3, h: 0.16, d: 0.3, round: 0.04, color: "wood", look: "wood" }); end_model(); }
}

fn make_works() {
    if model("work drum") { solid_can(#{ y: 0.24, w: 0.76, h: 0.46, round: 0.04, color: "berry" }); solid_can(#{ y: 0.48, w: 0.7, h: 0.04, round: 0.02, color: "cream" }); for i in 0..8 { let a = i * 0.785; solid_ball(#{ x: a.cos() * 0.385, z: a.sin() * 0.385, y: 0.26, w: 0.06, h: 0.36, d: 0.06, color: "gold" }); } for i in 0..2 { solid_can(#{ x: -0.1 + i * 0.22, y: 0.64, z: 0.05, w: 0.045, h: 0.44, roll: 50 - i * 95, color: "wood" }); } end_model(); }
    if model("work pie") { solid_can(#{ y: 0.12, w: 0.84, h: 0.22, top: 1.12, round: 0.04, color: "steel" }); solid_can(#{ y: 0.25, w: 0.84, h: 0.1, round: 0.05, color: "berry" }); for i in 0..3 { solid_block(#{ x: -0.22 + i * 0.22, y: 0.32, w: 0.09, h: 0.05, d: 0.82 - abs(i - 1) * 0.12, round: 0.02, color: "#e2a758" }); solid_block(#{ z: -0.22 + i * 0.22, y: 0.335, d: 0.09, h: 0.05, w: 0.82 - abs(i - 1) * 0.12, round: 0.02, color: "#edb868" }); } for i in 0..12 { let a = i * 0.5236; solid_ball(#{ x: a.cos() * 0.43, z: a.sin() * 0.43, y: 0.28, w: 0.2, h: 0.13, d: 0.2, color: "#e2a758" }); } end_model(); }
    if model("work duck") { solid_ball(#{ y: 0.2, w: 0.74, h: 0.5, d: 0.84, color: "gold" }); solid_ball(#{ y: 0.62, z: 0.18, size: 0.5, color: "gold" }); solid_ball(#{ y: 0.58, z: 0.45, w: 0.28, h: 0.1, d: 0.2, color: "blorp" }); for i in 0..2 { solid_ball(#{ x: -0.12 + i * 0.24, y: 0.7, z: 0.39, size: 0.09, color: "ink" }); solid_ball(#{ x: -0.36 + i * 0.72, y: 0.25, z: -0.05, w: 0.12, h: 0.26, d: 0.46, color: "#ffb52e" }); } solid_ball(#{ y: 0.34, z: -0.4, w: 0.2, h: 0.24, d: 0.24, tilt: 30, color: "gold" }); end_model(); }
    if model("work pyramid") { solid_can(#{ y: 0.46, w: 0.16, h: 0.86, top: 4.0, sides: 6, round: 0.0, color: "#e9c878", look: "stone" }); solid_can(#{ y: 0.91, w: 0.66, h: 0.05, sides: 6, round: 0.02, color: "gold" }); solid_can(#{ y: 0.02, w: 0.36, h: 0.06, color: "#cfa95a", look: "rock" }); end_model(); }
    if model("work socks") { solid_block(#{ y: 0.26, w: 0.72, h: 0.5, d: 0.46, round: 0.03, color: "cream" }); solid_block(#{ y: 0.54, w: 0.82, h: 0.08, d: 0.56, round: 0.03, color: "idea" }); for i in 0..4 { solid_can(#{ x: -0.27 + i * 0.18, y: 0.26, z: 0.27, w: 0.07, h: 0.48, color: "cap" }); } for i in 0..4 { let x = -0.3 + i * 0.2; let tone = ["berry", "sea2", "gold", "leafy"][i]; solid_block(#{ x: x, y: 0.74, w: 0.09, h: 0.24, d: 0.08, round: 0.035, color: tone }); solid_block(#{ x: x + 0.03, y: 0.64, w: 0.16, h: 0.09, d: 0.08, round: 0.04, color: tone }); } end_model(); }
    if model("work pancakes") { for i in 0..8 { solid_can(#{ x: i * i * 0.0042, y: 0.06 + i * 0.12, w: 0.6 - (i % 3) * 0.04, h: 0.11, round: 0.05, roll: -i * 1.2, color: if i % 2 == 0 { "#e9b466" } else { "#d99a4b" } }); } solid_can(#{ x: 0.24, y: 1.0, w: 0.5, h: 0.04, round: 0.02, roll: -9, color: "#a85a22" }); solid_block(#{ x: 0.25, y: 1.06, w: 0.16, h: 0.08, d: 0.16, round: 0.03, roll: -9, turn: 20, color: "glowy" }); end_model(); }
    if model("work giant") { solid_ball(#{ y: 0.14, w: 0.94, h: 0.6, d: 0.6, color: "leafy", look: "grass" }); solid_ball(#{ x: -0.36, y: 0.24, z: 0.12, w: 0.42, h: 0.4, d: 0.4, color: "#a9cf8a" }); for i in 0..2 { solid_block(#{ x: -0.44 + i * 0.15, y: 0.3, z: 0.31, w: 0.09, h: 0.02, d: 0.02, round: 0.01, color: "ink" }); } solid_ball(#{ x: -0.36, y: 0.22, z: 0.33, w: 0.09, h: 0.08, d: 0.09, color: "#8fb873" }); solid_ball(#{ x: 0.36, y: 0.14, z: 0.2, w: 0.24, h: 0.3, d: 0.2, color: "wood" }); for i in 0..3 { solid_ball(#{ x: -0.3 + i * 0.12, y: 0.62 + i * 0.17, size: 0.08 + i * 0.05, color: fade("cap", 0.7) }); } end_model(); }
    if model("work tickler") { solid_can(#{ y: 0.35, w: 0.18, h: 0.7, round: 0.03, color: "idea" }); solid_ball(#{ y: 0.74, size: 0.24, color: "gold" }); for i in 0..8 { let a = i * 0.785; solid_ball(#{ x: a.cos() * 0.3, y: 0.62, z: a.sin() * 0.3, w: 0.5, h: 0.05, d: 0.14, turn: -a * 57.3, roll: 18, color: ["berry", "cap", "sea2", "gold"][i % 4] }); } end_model(); }
    if model("work mirrors") { solid_can(#{ y: 0.2, w: 0.8, h: 0.4, round: 0.03, sides: 6, color: "#cfeaff", look: "jelly" }); for i in 0..6 { let a = i * 1.0472; solid_can(#{ x: a.cos() * 0.36, z: a.sin() * 0.36, y: 0.35, w: 0.17, h: 0.66, round: 0.02, color: "cap" }); solid_can(#{ x: a.cos() * 0.36, z: a.sin() * 0.36, y: 0.78, w: 0.21, h: 0.24, top: 0.0, color: "sea2", look: "jelly" }); } solid_ball(#{ y: 0.55, w: 0.46, h: 0.56, d: 0.46, color: "#a8dcff", look: "jelly" }); solid_ball(#{ y: 0.88, size: 0.1, color: "gold" }); end_model(); }
    if model("work teapot") { solid_ball(#{ y: 0.36, w: 0.72, h: 0.62, d: 0.66, color: "sea2" }); solid_can(#{ y: 0.68, w: 0.32, h: 0.07, round: 0.03, color: "cap" }); solid_ball(#{ y: 0.76, size: 0.12, color: "gold" }); solid_can(#{ x: 0.42, y: 0.46, w: 0.15, h: 0.36, top: 0.6, roll: 38, color: "sea2" }); for i in 0..5 { let a = 1.9 + i * 0.6; solid_ball(#{ x: -0.36 + a.cos() * 0.17, y: 0.38 + a.sin() * 0.19, size: 0.1, color: "sea2" }); } for i in 0..5 { let a = i * 1.257; solid_ball(#{ x: a.cos() * 0.34, y: 0.36, z: a.sin() * 0.31, size: 0.11, color: "berry" }); } end_model(); }
}

// A town of so many houses in an age's style
fn town_model(roof, age, houses, fort) {
    let far = this.far_off();
    let name = "town " + roof + age + houses + fort + if far { "far" } else { "" };
    if !model(name) { return name; }
    solid_can(#{ y: 0.01, w: 1.0 * 1.12, h: 0.06, sides: 6, round: 0.02, color: ["#c9a676", "#b9b7c6", "#e2cfa4", "#c7c2d6", "#aab4cc", "#dfe8f6"][age - 1], look: if age == 2 || age == 4 { "stone" } else { "plain" } });
    let at = [[0.0, -0.05], [-0.3, 0.12], [0.29, 0.16], [0.02, 0.33], [-0.24, -0.28], [0.26, -0.26], [0.0, -0.4]];
    for i in 0..houses { this.house(roof, age, at[i][0], at[i][1], if i == 0 { 1.0 + houses * 0.05 } else { 0.62 + luck(i * 7 + age) * 0.2 }, i); }
    if fort > 0 { for i in 0..12 { let a = i * 0.5236; solid_block(#{ x: a.cos() * 0.5, y: 0.08, z: a.sin() * 0.5, w: 0.24, h: 0.15, d: 0.11, round: 0.055, turn: 90.0 - a * 57.3, color: ["cap", "#cfe0ff", "#ffd6e2"][i % 3] }); } }
    end_model();
    name
}
fn house(roof, age, x, z, s, i) {
    if this.far_off() && i > 0 {
        let h = [0.2, 0.3, 0.34, 0.42, 0.6, 0.66][age - 1] * s;
        solid_can(#{ x: x, y: h / 2.0 + 0.02, z: z, w: 0.32 * s, h: h, sides: if age > 3 { 6 } else { 0 }, color: ["#c08a58", "#c9c4d8", "cream", "#e6b79a", "#7488b8", "cap"][age - 1] });
        solid_can(#{ x: x, y: h + 0.1 * s, z: z, w: 0.42 * s, h: 0.22 * s, top: 0.1, color: if age == 1 { "#e8c25a" } else { roof } });
        return;
    }
    switch age {
        1 => { solid_ball(#{ x: x, y: 0.05, z: z, w: 0.36 * s, h: 0.42 * s, d: 0.36 * s, color: "#c08a58" }); solid_can(#{ x: x, y: 0.27 * s, z: z, w: 0.46 * s, h: 0.26 * s, top: 0.12, round: 0.03, color: "#e8c25a", look: "wood" }); solid_ball(#{ x: x, y: 0.42 * s, z: z, size: 0.09 * s, color: roof }); solid_ball(#{ x: x, y: 0.07 * s, z: z + 0.16 * s, w: 0.13 * s, h: 0.2 * s, d: 0.08 * s, color: "ink" }); }
        2 => { solid_can(#{ x: x, y: 0.17 * s, z: z, w: 0.34 * s, h: 0.32 * s, round: 0.03, color: "#c9c4d8", look: "rock" }); solid_can(#{ x: x, y: 0.43 * s, z: z, w: 0.46 * s, h: 0.27 * s, top: 0.05, round: 0.02, color: roof }); solid_block(#{ x: x, y: 0.1 * s, z: z + 0.16 * s, w: 0.1 * s, h: 0.17 * s, d: 0.05, round: 0.02, color: "wood" }); }
        3 => {
            let h = 0.36 * s;
            solid_block(#{ x: x, y: h / 2.0 + 0.02, z: z, w: 0.32 * s, h: h, d: 0.3 * s, round: 0.02, color: "cream" });
            solid_block(#{ x: x, y: h + 0.02, z: z, w: 0.27 * s, h: 0.27 * s, d: 0.35 * s, round: 0.02, roll: 45, color: roof });
            for k in 0..2 { solid_block(#{ x: x - 0.07 * s + k * 0.14 * s, y: 0.2 * s, z: z + 0.152 * s, w: 0.07 * s, h: 0.09 * s, d: 0.01, color: "#5f8fd0" }); }
            if i == 0 { solid_can(#{ x: x, y: 0.72 * s, z: z, w: 0.025, h: 0.4 * s, color: "wood" }); solid_block(#{ x: x + 0.09, y: 0.83 * s, z: z, w: 0.18, h: 0.12, d: 0.015, round: 0.007, color: roof }); }
        }
        4 => {
            let h = if i == 0 { 0.8 * s } else { 0.4 * s };
            solid_can(#{ x: x, y: h / 2.0 + 0.02, z: z, w: 0.28 * s, h: h, sides: 6, round: 0.02, color: if i % 2 == 0 { "cream" } else { "#e6b79a" } });
            solid_can(#{ x: x, y: h + 0.15 * s, z: z, w: 0.36 * s, h: 0.28 * s, top: 0.04, sides: 6, round: 0.01, color: roof });
            if i == 0 { solid_can(#{ x: x, y: h * 0.82, z: z + 0.122 * s, w: 0.17 * s, h: 0.03, tilt: 90, color: "gold" }); solid_can(#{ x: x, y: h * 0.82, z: z + 0.135 * s, w: 0.13 * s, h: 0.03, tilt: 90, color: "cap" }); solid_block(#{ x: x, y: h * 0.86, z: z + 0.155 * s, w: 0.015, h: 0.055 * s, d: 0.01, color: "ink" }); } else { solid_block(#{ x: x, y: h * 0.6, z: z + 0.122 * s, w: 0.07 * s, h: 0.1 * s, d: 0.02, round: 0.01, color: "glowy", look: "glow" }); }
        }
        5 => {
            let h = (if i == 0 { 0.92 } else { 0.5 + luck(i * 5) * 0.2 }) * s;
            solid_block(#{ x: x, y: h / 2.0 + 0.02, z: z, w: 0.27 * s, h: h, d: 0.27 * s, round: 0.03, color: if i % 2 == 0 { "#7488b8" } else { "#e9dfd0" } });
            solid_can(#{ x: x, y: h + 0.05, z: z, w: 0.24 * s, h: 0.09, top: 0.6, round: 0.02, color: roof });
            for k in 0..if i == 0 { 4 } else { 2 } { solid_block(#{ x: x, y: 0.13 + k * 0.17 * s, z: z + 0.135 * s, w: 0.19 * s, h: 0.06 * s, d: 0.012, round: 0.005, color: "glowy", look: "glow" }); }
            if i == 0 { solid_can(#{ x: x, y: h + 0.2, z: z, w: 0.02, h: 0.24, color: "steel" }); solid_ball(#{ x: x, y: h + 0.33, z: z, size: 0.07, color: "berry", look: "glow" }); }
        }
        _ => {
            let h = (if i == 0 { 1.12 } else { 0.55 + luck(i * 5) * 0.35 }) * s;
            solid_can(#{ x: x, y: h / 2.0 + 0.02, z: z, w: 0.27 * s, h: h, top: 0.72, round: 0.1 * s, color: "cap" });
            solid_can(#{ x: x, y: h * 0.72, z: z, w: 0.3 * s, h: 0.05, round: 0.02, color: "sea2", look: "glow" });
            solid_ball(#{ x: x, y: h, z: z, w: 0.2 * s, h: 0.24 * s, d: 0.2 * s, color: roof });
            if i == 0 { solid_can(#{ x: x, y: h * 0.45, z: z, w: 0.5 * s, h: 0.05, round: 0.02, color: "#c9d8f0" }); solid_ball(#{ x: x, y: h + 0.2, z: z, size: 0.06, color: "gold", look: "glow" }); }
        }
    }
}

/* ---- The world ---- */

fn draw_world() {
    let v = this.aim_camera();
    this.make_models();
    let wide = v[2];
    sky("sky", "sky2");
    haze("sky2", wide * 2.9, wide * 4.6);
    let mid = hex_place(this.count - 1, this.wide);
    solid_block(#{ x: mid[0] / 2.0, y: -0.5, z: mid[1] / 2.0, w: mid[0] + 60.0, h: 1.0, d: mid[1] + 60.0, color: "sea", look: "water" });
    let across = (this.wide + 3) / 4;
    for k in 0..this.fresh.len() {
        let x = (k % across) * 4 + 1.75; let z = ((k / across) * 4 + 1.5) * 0.866;
        if !in_view(v, x, z, 2.2) { continue; }
        let name = if this.far_off() { "far " } else { "land " } + k;
        if model(name, this.fresh[k]) { this.draw_piece(k); end_model(); }
        solid_model(name, #{});
    }
    this.draw_borders(v);
    for i in 0..this.towns.len() {
        let t = this.towns[i];
        if !this.sees(t.c) { continue; }
        let p = hex_place(t.c, this.wide);
        if !in_view(v, p[0], p[1], 1.0) { continue; }
        let houses = min(1 + t.size / 2, if this.far_off() { 3 } else { 6 });
        let name = this.town_model("roof" + this.folk[t.home].who, this.folk[t.home].age, houses, if t.built.contains("fort") { 1 } else { 0 });
        solid_model(name, #{ x: p[0], y: 0.16, z: p[1], size: grow("town " + this.seat + " " + i + " " + this.folk[t.home].age + " " + houses) });
        if t.by != t.home { solid_can(#{ x: p[0] + 0.36, y: 0.75, z: p[1], w: 0.035, h: 1.2, color: "wood" }); solid_block(#{ x: p[0] + 0.55, y: 1.2, z: p[1], w: 0.36, h: 0.24, d: 0.03, round: 0.015, color: this.skin(t.by) }); }
    }
    this.draw_lights();
    for o in this.out { let u = this.units[o[0]]; if u != () { this.draw_unit(u, o[1], o[2]); } }
    let boom = this.blast ?? 0.0;
    if boom > 0.0 { let v = this.volcano(); if v >= 0 { let p = hex_place(v, this.wide); for i in 0..14 { let a = i * 0.9; let t = 1.0 - boom; solid_ball(#{ x: p[0] + a.cos() * t * 2.2, y: 1.1 + t * 3.4 - t * t * 4.2 + luck(i) * 0.4, z: p[1] + a.sin() * t * 2.2, size: 0.22 + luck(i) * 0.14, color: "lava", look: "glow" }); } } }
}

fn draw_borders(v) {
    // (In nine parts, so those out of view aren't drawn)
    let far = this.far_off();
    for part in 0..9 {
    let w3 = this.wide / 3.0; let h3 = this.high / 3.0;
    let mx = (part % 3 + 0.5) * w3; let mz = (part / 3 + 0.5) * h3 * 0.866;
    if !in_view(v, mx, mz, w3 / 2.0 + 0.5) { continue; }
    let name = if far { "far lines " } else { "lines " } + part;
    if model(name, this.lines) {
        let all = [];
        for o in this.owner { all.push(if o < 0 { -1 } else { this.towns[o].by }); }
        let seen = this.folk[0].seen;
        for e in hex_borders(all, this.wide) {
            if seen[e[0]] == 0 || (e[0] % this.wide / w3).to_int() != part % 3 || (e[0] / this.wide / h3).to_int() != part / 3 { continue; }
            let p = hex_place(e[0], this.wide);
            solid_block(#{ x: e[2] + (p[0] - e[2]) * 0.09, y: if this.land[e[0]] == "~" { 0.05 } else { 0.185 }, z: e[3] + (p[1] - e[3]) * 0.09, w: 0.055, h: 0.045, d: 0.56, round: 0.02, turn: e[4], color: this.skin(e[1]), look: "glow" });
        }
        end_model();
    }
    solid_model(name, #{});
    }
}

fn draw_lights() {
    if this.queue.len() > 0 { return; }
    let beat = wave(3.0, 0.0);
    let kind = if this.sel == () { "" } else { this.sel.kind };
    for c in this.lit {
        let p = hex_place(c, this.wide);
        solid_can(#{ x: p[0], y: if this.land[c] == "~" { 0.06 } else { 0.2 }, z: p[1], w: 1.02, h: 0.04, sides: 6, round: 0.015, color: fade(if kind == "tile" { "lit" } else { "#7fe3ff" }, 0.5) });
    }
    for c in this.aims { let p = hex_place(c, this.wide); solid_can(#{ x: p[0], y: 0.24, z: p[1], w: 1.08, h: 0.05, sides: 6, round: 0.02, color: fade("bad", 0.62) }); }
    let spot = -1;
    if this.sel != () { spot = switch this.sel.kind { "unit" => { let i = this.unit_no(this.sel.id); if i >= 0 { this.units[i].c } else { -1 } } "hex" => this.sel.id, _ => this.towns[this.sel.id].c }; }
    if this.aim >= 0 { spot = this.aim; }
    if spot >= 0 { this.draw_ring(spot, "cap", 1.0 + beat * 0.03); }
    if this.cur != () && this.cur >= 0 { this.draw_ring(this.cur, "gold", 1.08); }
}
fn draw_ring(c, color, size) {
    let p = hex_place(c, this.wide);
    let y = if this.land[c] == "~" { 0.09 } else { 0.225 };
    for i in 0..6 { let a = i * 1.0471976; solid_block(#{ x: p[0] + a.cos() * 0.5 * size, y: y, z: p[1] + a.sin() * 0.5 * size, w: 0.06, h: 0.05, d: 0.6 * size, round: 0.025, turn: -i * 60.0, color: color, look: "glow" }); }
}

fn draw_unit(u, home, k) {
    let p = hex_place(u.c, this.wide);
    let id = "goo " + u.id;
    // (Somebody at home stands in front of it)
    let x = glide(id + "x", p[0] + if home { 0.3 - k * 0.6 } else { 0.0 });
    let z = glide(id + "z", p[1] + if home { 0.5 } else { 0.05 });
    let wet = this.is_water(u.c);
    let y = glide(id + "y", if u.kind == "balloon" { 0.4 } else if wet { 0.0 } else { 0.17 });
    let turn = 0.0;
    if u.way.len() > 1 { let a = hex_place(u.way[0], this.wide); let b = hex_place(u.way[u.way.len() - 1], this.wide); turn = limit(atan(b[0] - a[0], b[1] - a[1]) * 57.29578, -70.0, 70.0); }
    let s = if home { 0.36 } else { 0.46 };
    let folk = content("folk " + this.folk[u.n].who);
    let wears = folk.wears;
    solid_can(#{ x: x, y: y + 0.012, z: z, w: s * 1.45, h: 0.03, round: 0.012, color: this.rope(u.n) });
    let mood = if u.hp <= 1 { "worried" } else if u.stay && u.n == 0 { "sleepy" } else if this.folk[u.n].fight[0] > 0 { "angry" } else { "happy" };
    let lift = 0.0; let gx = 0.0; let gz = 0.0;
    let prop = "";
    switch u.kind {
        "scout" => { wears.push("backpack"); }
        "wagon" => { prop = "cart"; gz = 0.18; s *= 0.82; }
        "pillow" => { prop = "cushion"; }
        "splash" => { prop = "cannon"; gz = -0.08; }
        "bounce" => { prop = "spring"; lift = 0.23 * s / 0.46 + abs(wave(4.0, u.id)) * 0.07; }
        "boat" => { prop = "hull"; lift = 0.12; gz = 0.17; s *= 0.62; }
        "balloon" => { prop = "float"; lift = 0.28 + wave(1.0, u.id) * 0.03; s *= 0.62; }
    }
    if wet && u.kind != "boat" && u.kind != "balloon" { solid_can(#{ x: x, y: 0.05, z: z, w: s * 1.5, h: 0.12, round: 0.05, color: "wood", look: "wood", seed: u.id }); lift += 0.06; }
    let q = s / 0.46;
    if u.kind == "boat" || u.kind == "balloon" { q = 1.0; }
    if prop != "" { solid_model(prop, #{ x: x, y: y + (if u.kind == "balloon" { wave(1.0, u.id) * 0.03 } else { 0.02 }), z: z, turn: turn, size: q }); }
    let r = turn / 57.29578;
    solid_goo(#{ name: id, x: x + r.sin() * gz, y: y + lift, z: z + r.cos() * gz, size: s, color: folk.color, mood: mood, turn: turn, wears: wears });
}

/* ---- Words over the map ---- */

// One of the four things land and towns give, each with a shape of its own
fn draw_good(k, x, y, s) {
    switch k {
        0 => { oval(x - s * 0.42, y - s * 0.32, s * 0.84, s * 0.8, "berry"); sign("leaf", x - s * 0.1, y - s * 0.55, s * 0.42, s * 0.42, "leafy"); }
        1 => { rect(x - s * 0.44, y - s * 0.36, s * 0.88, s * 0.76, s * 0.14, "block"); plain_rect(x - s * 0.44, y - s * 0.02, s * 0.88, s * 0.07, "#8a5528"); plain_rect(x - s * 0.04, y - s * 0.34, s * 0.07, s * 0.34, "#8a5528"); }
        2 => { oval(x - s * 0.36, y - s * 0.48, s * 0.72, s * 0.72, "idea"); rect(x - s * 0.17, y + s * 0.2, s * 0.34, s * 0.26, s * 0.06, "steel"); plain_oval(x - s * 0.2, y - s * 0.34, s * 0.2, s * 0.2, "#ffffffb0"); }
        _ => sign("star", x - s * 0.5, y - s * 0.5, s, s, "gold")
    }
}
fn draw_goods(g, x, y, s, color) {
    let n = 0;
    for k in 0..4 { if g[k] != 0 { n += 1; } }
    let step = s * (if max(max(g[0], g[1]), max(g[2], g[3])) > 9 { 2.35 } else { 2.0 });
    let at = x - step * (n - 1) / 2.0;
    for k in 0..4 { if g[k] != 0 { draw_good(k, at - s * 0.36, y, s); text("" + g[k], at + s * 0.5, y + 0.001, s * 1.05, color); at += step; } }
}

fn seen_at(c, up) { let p = hex_place(c, this.wide); on_screen(p[0], up, p[1]) }
fn on_view(at) { at != () && at.x > 0.02 && at.x < 0.98 && at.y > 0.18 && at.y < 1.42 }

fn draw_labels() {
    let quiet = this.sel != () && this.sel.kind == "tile";
    let small = [1.0, 0.86, 0.68][this.zoom];
    if quiet { let i = -1; for c in this.lit { i += 1; let at = this.seen_at(c, 0.2); if this.on_view(at) {
        let g = this.lit_gives[i];
        let n = 0; for k in 0..4 { if g[k] > 0 { n += 1; } }
        let w = 0.05 + n * 0.05;
        if this.stars_at.contains(c) { sign("star", at.x - 0.036, at.y - 0.087, 0.072, 0.072, "gold"); }
        rect(at.x - w * small / 2.0, at.y - 0.026 * small, w * small, 0.052 * small, 0.026 * small, "shade");
        let x = at.x - (n - 1) * 0.026 * small;
        for k in 0..4 { if g[k] > 0 { draw_good(k, x - 0.011 * small, at.y, 0.03 * small); text("" + g[k], x + 0.0145 * small, at.y + 0.001, 0.033 * small, "light"); x += 0.052 * small; } }
    } } }
    else if this.queue.len() == 0 { for c in this.stars_at { let at = this.seen_at(c, 0.3); if this.on_view(at) { sign("star", at.x - 0.035, at.y - 0.035 + wave(2.5, c) * 0.006, 0.07, 0.07, "gold"); } } }
    for i in 0..this.towns.len() {
        let t = this.towns[i];
        if !this.sees(t.c) { continue; }
        let at = this.seen_at(t.c, 0.1);
        if at == () { continue; }
        let y = at.y + 0.075 * small;
        let mine = t.by == 0;
        let s = 0.036 * small;
        let w = t.name.len() * s * 0.52 + 0.085 * small;
        if at.x < -0.1 || at.x > 1.1 || y < 0.19 || y > 1.41 { continue; }
        rect(at.x - w / 2.0, y - 0.027 * small, w, 0.054 * small, 0.027 * small, "shade");
        oval(at.x - w / 2.0 + 0.004, y - 0.023 * small, 0.046 * small, 0.046 * small, this.rope(t.home));
        text("" + t.size, at.x - w / 2.0 + 0.004 + 0.023 * small, y + 0.001, 0.034 * small, "light");
        text(t.name, at.x + 0.023 * small, y + 0.001, s, "light");
        if t.hp < 8 { bar(t.hp / 8.0, at.x - 0.07, y + 0.03 * small, 0.14, 0.02, "berry"); }
        if mine && t.home == 0 && this.queue.len() == 0 && !quiet {
            if t.make != "" && this.zoom < 2 {
                let it = item(t.make); let words = if t.make == "fair" { "" } else { "" + this.turns_for(i, t.make) };
                rect(at.x - 0.055 * small, y + 0.032 * small, 0.11 * small, 0.045 * small, 0.022 * small, "panel");
                sign(it.sign, at.x - (if words == "" { 0.0185 } else { 0.046 }) * small, y + 0.036 * small, 0.037 * small, 0.037 * small, if it.color == "light" { "sea2" } else { it.color }); text(words, at.x + 0.022 * small, y + 0.056 * small, 0.034 * small, "ink");
            }
        }
        if t.by != t.home { text(if mine { (if demo() { "Blue's for " } else { "Yours for " }) + t.left } else { "Borrowed, back in " + t.left }, at.x, y + 0.055, 0.032, "light"); }
    }
    for o in this.out {
        if o[1] { continue; }
        let u = this.units[o[0]];
        if u == () || u.hp > 3 && this.folk[0].fight[u.n] == 0 { continue; }
        let at = this.seen_at(u.c, 0.75);
        if this.on_view(at) { for k in 0..4 { plain_oval(at.x - 0.044 + k * 0.022, at.y, 0.02, 0.02, "shade"); plain_oval(at.x - 0.042 + k * 0.022, at.y + 0.002, 0.016, 0.016, if k < u.hp { "berry" } else { "#ffffff50" }); } }
    }
    for c in this.aims { let at = this.seen_at(c, 0.95); if this.on_view(at) { sign("bolt", at.x - 0.035, at.y - 0.05, 0.07, 0.07, "bad"); } }
}

// Feathers and numbers after a clash, once each
fn draw_pops() {
    if this.pops == () { return; }
    for p in this.pops { let at = this.seen_at(p[0], 0.7); if at != () { burst(at.x, at.y, "cap", 18); rise(p[1], at.x, at.y - 0.03, 0.07, "bad"); } }
}

/* ---- The top and bottom of the view ---- */

fn draw_top() {
    // (A copy of all a tribe knows would take longer than drawing this)
    let f = #{ age: this.folk[0].age, shinies: this.folk[0].shinies, ideas: this.folk[0].ideas, known: this.folk[0].known, cards: this.folk[0].cards };
    rect(0.018, 0.018, 0.53, 0.088, 0.044, "shade");
    sign(["leaf", "diamond", "cloud", "sun", "bolt", "moon"][f.age - 1], 0.034, 0.03, 0.064, 0.064, ["leafy", "steel", "sea2", "gold", "blorp", "idea"][f.age - 1]);
    text_left(content("ages")[f.age - 1].name, 0.108, 0.063, 0.045, "light");
    text("Turn " + this.turn, 0.46, 0.063, 0.036, "#cfe0ff");
    let got = this.sums;
    rect(0.56, 0.018, 0.422, 0.088, 0.044, "shade");
    sign("star", 0.572, 0.032, 0.06, 0.06, "gold"); text(short(f.shinies), 0.692, 0.063, 0.045, "light"); text("+" + got[1], 0.8, 0.064, 0.033, "gold");
    let season = if this.twist == "winter" { let k = this.turn % 12; if k >= 9 { "Ice " + (12 - k) } else { "Ice in " + (9 - k) } } else if this.twist == "rumble" { let k = (this.turn + 2) % 14; if k == 0 { "Boom!" } else { "Boom " + (14 - k) } } else { "" };
    if season != "" { text(season, 0.905, 0.063, 0.031, "light"); } else { draw_good(0, 0.875, 0.063, 0.03); text("+" + got[2], 0.93, 0.064, 0.033, "light"); }
    // How near the next discovery is
    let cost = got[3];
    let part = limit(f.ideas * 1.0 / cost, 0.0, 1.0);
    bar(glide("ideas", part), 0.018, 0.118, 0.964, 0.062, "idea");
    draw_good(2, 0.055, 0.149, 0.044);
    let left = if got[0] > 0 { max((cost - f.ideas + got[0] - 1) / got[0], 0) } else { 99 };
    text(if f.known.len() >= 36 { "You know everything!" } else if f.cards.len() > 0 { "A discovery!" } else if left > 60 { "End the turn to start discovering" } else { "Next discovery in " + left + if left == 1 { " turn" } else { " turns" } }, 0.5, 0.15, 0.036, "light");
}

fn draw_side(b) {
    rect(b.x, b.y, b.w, b.h, 0.04, "button");
    let x = b.x + b.w / 2.0; let y = b.y + b.h / 2.0;
    switch b.id {
        "people" => { sign("heart", x - 0.04, y - 0.04, 0.08, 0.08, "berry"); let cross = false; for m in 1..this.folk.len() { if this.folk[0].fight[m] > 0 { cross = true; } } if cross { plain_sign("bolt", x - 0.022, y - 0.024, 0.044, 0.044, "light"); } }
        "ways" => sign("crown", x - 0.04, y - 0.04, 0.08, 0.08, "gold"),
        "worlds" => { solid_free(); draw_map_button(#{ x: b.x, y: b.y, w: 0.12, h: 0.12 }); }
        _ => { ring(x - 0.036, y - 0.038, 0.056, 0.056, 0.011, "light"); line(x + 0.012, y + 0.01, x + 0.034, y + 0.032, 0.014, "light"); }
    }
}
fn solid_free() { }

fn draw_bottom() {
    let all = this.spots();
    for b in all {
        switch b.id {
            "next" => {
                let need = this.due;
                let end = need.kind == "end";
                let glad = changed("next " + need.kind + this.turn, 1);
                rect(b.x, b.y, b.w, b.h, 0.06, if end { "go" } else { "blorp" });
                text(this.next_words(), b.x + b.w / 2.0, b.y + b.h / 2.0 + 0.002, fits(this.next_words(), b.w - 0.075, 0.056), "light");
            }
            "people" | "ways" | "worlds" | "zoom" => this.draw_side(b),
            "wander" => draw_button(b, "Explore", "button", true),
            "stay" => { let on = this.units[this.unit_no(this.sel.id)].stay; draw_button(b, if on { "Resting" } else { "Stay" }, "button", !on); }
            "settle" => draw_button(b, "Start a Town Here", "go", true),
            "clash" => draw_button(b, "Go!", "bad", true),
            "not" => draw_button(b, "Not Now", "off", true),
            _ => {}
        }
    }
    if this.queue.len() > 0 { hint(if this.queue[0][1] > 0 { this.name_of(this.queue[0][1]) + (if this.folk[0].met[this.queue[0][1]] { " is thinking" } else { "" }) } else { "A new turn" }, 1.5); return; }
    if this.sel == () { return; }
    if this.aim >= 0 && this.sel.kind == "unit" { this.draw_forecast(); return; }
    switch this.sel.kind {
        "unit" => {
            let i = this.unit_no(this.sel.id);
            if i < 0 { return; }
            let u = this.units[i];
            let it = item(u.kind);
            rect(0.02, 1.305, 0.96, 0.12, 0.045, "panel");
            goo(#{ name: "chosen", x: 0.035, y: 1.312, size: 0.1, color: this.skin(0), mood: "happy" });
            text_left(kind_of(u.kind).name, 0.155, 1.343, 0.044, "ink");
            text_left(if u.kind == "wagon" { "Stars mark good places for a town" } else if u.to >= 0 { "On its way" } else if u.left <= 0 { "Done for this turn" } else { it.says }, 0.155, 1.392, fits(it.says, 0.6, 0.034), "#5b5478");
            for k in 0..4 { sign("heart", 0.76 + k * 0.05, 1.322, 0.044, 0.044, if k < u.hp { "berry" } else { "#c9c6d8" }); }
            text_right(u.left + " of " + this.steps(0, u.kind) + " steps", 0.955, 1.394, 0.032, "#5b5478");
        }
        "tile" => {
            let t = this.towns[this.sel.id];
            rect(0.02, 1.44, 0.62, 0.135, 0.045, "panel");
            let words = t.name + if t.size == 1 { " can work" } else { " grew to " + t.size };
            text(words, 0.33, 1.482, fits(words, 0.56, 0.044), "ink");
            text("Tap a piece of land", 0.33, 1.535, 0.038, "#5b5478");
        }
        "hex" => {
            let c = this.sel.id;
            rect(0.02, 1.44, 0.62, 0.135, 0.045, "panel");
            let t = this.treat[c];
            let name = if this.huts.contains(c) { "An old hut" } else if t > 0 { content("treat " + "t" + t).name } else { content("land_names")[this.land[c]] + if this.river[c] == 1 { " by a river" } else { "" } };
            text(name, 0.33, 1.478, fits(name, 0.56, 0.042), "ink");
            draw_goods(this.gives(0, c), 0.33, 1.533, 0.042, "ink");
        }
        _ => {}
    }
}

fn draw_forecast() {
    let i = this.unit_no(this.sel.id);
    let r = this.clash(i, this.aim);
    let u = this.units[i];
    rect(0.02, 1.0, 0.96, 0.425, 0.05, "shade");
    rect(0.035, 1.015, 0.93, 0.395, 0.04, "panel");
    let foe = if r.town >= 0 { this.towns[r.town].by } else { this.units[r.unit].n };
    let them = if r.town >= 0 { this.towns[r.town].name } else { kind_of(this.units[r.unit].kind).name };
    let good = r.they > r.you || r.wins;
    text(if r.wins { if r.town >= 0 { "The town is yours for a while!" } else { "They'll go home dizzy!" } } else if good { "This looks good" } else if r.they == r.you { "Nobody comes out ahead" } else { "This looks bad" }, 0.5, 1.055, 0.05, if good { "good" } else { "bad" });
    goo(#{ name: "us", x: 0.06, y: 1.085, size: 0.14, color: this.skin(0), mood: if good { "joy" } else { "worried" } });
    goo(#{ name: "them", x: 0.8, y: 1.085, size: 0.14, color: this.skin(foe), mood: if good { "worried" } else { "joy" } });
    dress(this.folk[foe].who, 0.8, 1.085, 0.14);
    text(me_name(), 0.31, 1.108, 0.036, "ink"); text(them, 0.675, 1.108, fits(them, 0.22, 0.036), "ink");
    for k in 0..4 { let left = u.hp - r.you; sign("heart", 0.215 + k * 0.047, 1.135, 0.042, 0.042, if k < left { "berry" } else if k < u.hp { "#ffb3c0" } else { "#d5d2e2" }); }
    let most = if r.town >= 0 { 8 } else { 4 };
    for k in 0..most { let left = r.had - r.they; let s = if most == 8 { 0.027 } else { 0.047 }; sign("heart", 0.675 - most * s / 2.0 + k * s, 1.135, s - 0.004, s - 0.004, if k < left { "berry" } else if k < r.had { "#ffb3c0" } else { "#d5d2e2" }); }
    text("lose " + r.you, 0.31, 1.207, 0.042, "ink"); text("lose " + min(r.they, r.had), 0.675, 1.207, 0.042, "ink");
    let y = 1.262;
    for w in r.why.extract(0, 4) { text((if w[0] > 0 { "+" } else { "" }) + w[0] + "  " + w[1], 0.5, y, 0.034, if w[0] > 0 { "good" } else { "bad" }); y += 0.038; }
    if r.why.len() == 0 { text("An even match", 0.5, 1.28, 0.036, "#5b5478"); }
}

/* ---- Cards and lists that open over the map ---- */

fn draw_box(x, y, w, h) { rect(0.0, 0.0, 0.001, 0.001, 0.0, "shade"); rect(x - 0.015, y - 0.015, w + 0.03, h + 0.03, 0.07, "shade"); rect(x, y, w, h, 0.055, "panel"); }
fn draw_close(b) { oval(b.x + 0.01, b.y + 0.008, 0.085, 0.085, "off"); plain_sign("cross", b.x + 0.031, b.y + 0.029, 0.043, 0.043, "light"); }
fn turns(k) { k + if k == 1 { " turn" } else { " turns" } }
// What a neighbor wears, over a flat goo of that size, so they're told apart by more than color
fn dress(who, x, y, s) {
    let m = x + s / 2.0;
    switch who {
        1 => { rect(m - s * 0.15, y - s * 0.23, s * 0.3, s * 0.32, s * 0.04, "ink"); plain_rect(m - s * 0.15, y - s * 0.02, s * 0.3, s * 0.055, "berry"); rect(m - s * 0.26, y + s * 0.03, s * 0.52, s * 0.06, s * 0.03, "ink"); for i in 0..2 { oval(m - s * 0.17 + i * s * 0.15, y + s * 0.535, s * 0.19, s * 0.065, "ink"); } }
        2 => { for i in 0..2 { ring(m - s * 0.295 + i * s * 0.315, y + s * 0.285, s * 0.275, s * 0.275, s * 0.022, "gold"); oval(m - s * 0.17 + i * s * 0.17, y - s * 0.04, s * 0.17, s * 0.13, "berry"); } line(m - s * 0.02, y + s * 0.42, m + s * 0.02, y + s * 0.42, s * 0.022, "gold"); oval(m - s * 0.04, y - s * 0.015, s * 0.08, s * 0.08, "#ff9fb0"); }
        3 => { oval(m - s * 0.36, y + s * 0.01, s * 0.72, s * 0.14, "#e8c25a"); oval(m - s * 0.2, y - s * 0.13, s * 0.4, s * 0.24, "#f0cf6e"); rect(m - s * 0.2, y + s * 0.02, s * 0.4, s * 0.05, s * 0.02, "good"); }
    }
}
fn dim() { plain_rect(-2.0, -1.0, 5.0, 4.0, "#0c163599"); }

fn draw_learn() {
    dim();
    text("A Discovery!", 0.5, 0.33, 0.085, "light");
    text("Pick one of these", 0.5, 0.41, 0.044, "#cfe0ff");
    let own = 0;
    for k in this.folk[0].known { if content("learn " + k).age == this.folk[0].age { own += 1; } }
    for i in 0..this.folk[0].cards.len() {
        let b = learn_box(i);
        let l = content("learn " + this.folk[0].cards[i]);
        let up = (1.0 - grow("card " + this.folk[0].known.len() + " " + i)) * 0.2;
        let y = b.y + up;
        rect(b.x, y, b.w, b.h, 0.045, "panel");
        rect(b.x + 0.014, y + 0.014, b.w - 0.028, 0.255, 0.035, mix(l.color, "#ffffff", 0.45));
        sign(l.sign, b.x + b.w / 2.0 - 0.085, y + 0.055, 0.17, 0.17, l.color);
        text_box(l.name, b.x + 0.015, y + 0.28, b.w - 0.03, 0.09, 0.046, "ink");
        text_box(l.says, b.x + 0.02, y + 0.375, b.w - 0.04, 0.18, 0.036, "#5b5478");
        if l.key == true { rect(b.x + 0.03, y + 0.555, b.w - 0.06, 0.048, 0.024, "gold"); text("A way to win", b.x + b.w / 2.0, y + 0.58, 0.033, "ink"); }
    }
    if this.folk[0].age < 6 { let left = 4 - own; hint(if left <= 1 { "This one brings the " + content("ages")[this.folk[0].age].name + "!" } else { left + " more from this age bring the next" }, 1.24); }
}

fn draw_town() {
    let i = this.sel.id;
    let t = this.towns[i];
    draw_box(0.02, 0.56, 0.96, 1.025);
    oval(0.045, 0.578, 0.075, 0.075, this.rope(0)); text("" + t.size, 0.0825, 0.617, 0.05, "light");
    text_left(t.name, 0.135, 0.604, 0.05, "ink");
    draw_goods([surplus(t), t.gain[1], t.gain[2], t.gain[3]], 0.655, 0.604, 0.038, "ink");
    let need = this.food_for(0, t.size);
    let words = if t.size >= this.town_most(0) { "As big as it gets in this age" } else if surplus(t) <= 0 { "Needs more berries to grow" } else { "Grows in " + turns(max((need - t.food + surplus(t) - 1) / surplus(t), 1)) };
    bar(t.food * 1.0 / need, 0.045, 0.662, 0.36, 0.036, "berry");
    text_left(words + if t.make != "" { ". Making: " + item(t.make).name } else { "" }, 0.42, 0.681, fits(words + if t.make != "" { ". Making: " + item(t.make).name } else { "" }, 0.54, 0.034), "#5b5478");
    let page = this.item_page();
    for b in this.spots() {
        if b.id == "close" { draw_close(b); }
        else if b.id.starts_with("tab") { let k = parse_int(b.id.sub_string(3)); let on = k == this.tab; rect(b.x, b.y, b.w, b.h, 0.03, if on { "button" } else { "#ccd6ea" }); text(["Town", "Goos", "Great Works"][k], b.x + b.w / 2.0, b.y + b.h / 2.0, 0.041, if on { "light" } else { "ink" }); }
        else if b.id.starts_with("make") {
            let id = page[parse_int(b.id.sub_string(4))];
            let it = item(id);
            let now = t.make == id;
            rect(b.x, b.y, b.w, b.h, 0.03, if now { "#c9efd0" } else { "card" });
            let color = if it.color == "light" { "sea2" } else { it.color };
            sign(it.sign, b.x + 0.014, b.y + 0.014, 0.07, 0.07, color);
            text_right(if id == "fair" { "" } else { turns(this.turns_for(i, id)) }, b.x + b.w - 0.018, b.y + 0.05, 0.034, "good");
            text_box(it.name, b.x + 0.01, b.y + 0.08, b.w - 0.02, 0.046, 0.035, "ink");
            text_box(it.says, b.x + 0.012, b.y + 0.122, b.w - 0.024, 0.09, 0.03, "#5b5478");
        }
        else if b.id == "more" { draw_button(b, "More", "off", true); }
        else if b.id == "hurry" { let cost = this.hurry_cost(i); draw_button(b, "Hurry:  " + cost + (if cost == 1 { " shiny" } else { " shinies" }), "gold", this.folk[0].shinies >= cost); }
        else if b.id == "next" { let ready = t.make != ""; rect(b.x, b.y, b.w, b.h, 0.06, if ready { "go" } else { "off" }); text(if ready { "Done" } else { "Pick One" }, b.x + b.w / 2.0, b.y + b.h / 2.0, 0.05, "light"); }
    }
}

fn draw_somebody(who, says, mood) {
    let f = content("folk " + who);
    dim();
    goo(#{ name: "caller " + who, x: 0.3, y: 0.37, size: 0.4, color: f.color, mood: mood });
    dress(who, 0.3, 0.37, 0.4);
    draw_box(0.07, 0.74, 0.86, 0.64);
    if who > 0 { text(f.name, 0.5, 0.8, 0.055, f.color); }
    text_box(says, 0.11, 0.84, 0.78, 0.2, 0.05, "ink");
}
fn draw_news() {
    let n = this.news[0];
    let title = ""; let more = "";
    let button = "Go On";
    switch n.kind {
        "meet" => { let f = content("folk " + this.folk[n.n].who); this.draw_somebody(this.folk[n.n].who, f.hello, f.mood); more = f.loves; }
        "warn" | "fight" | "over" | "swap" => { let w = this.folk[n.n].who; this.draw_somebody(w, content("folk " + w)[n.kind], switch n.kind { "warn" | "fight" => "angry", _ => "happy" }); more = switch n.kind { "warn" => "Bring something nice, and it may not come to that.", "fight" => "A pillow fight, for 8 turns. Tap a foe to see how it would go.", "over" => "The pillow fight is over.", _ => "" }; }
        "borrow" => { let me = n.had == 0; let w = this.folk[if me { n.n } else { n.had }].who; let f = content("folk " + w); if me { this.draw_somebody(w, f.borrow, "joy"); more = this.towns[n.i].name + " comes back in 7 turns, with a present."; } else if n.n == 0 { this.draw_somebody(0, "We borrowed " + this.towns[n.i].name + "!", "joy"); more = "What it makes is yours for 7 turns. The pillow fight is over."; } else { this.draw_somebody(this.folk[n.n].who, content("folk " + this.folk[n.n].who).borrow, "joy"); more = this.name_of(n.n) + " borrowed " + this.towns[n.i].name + " from " + this.name_of(n.had) + "."; } }
        "raid" => { let w = this.folk[n.n].who; if n.had == 0 { this.draw_somebody(w, "Ha! Nice shinies you had there.", "joy"); more = "They ran off with " + n.k + (if n.k == 1 { " shiny" } else { " shinies" }) + ". Your first town can't ever be borrowed."; } else { let v = this.folk[n.had].who; this.draw_somebody(v, content("folk " + v).raid ?? "Hey!", "surprised"); more = this.name_of(n.n) + (if n.n == 0 { " take " } else { " takes " }) + (n.k + 10) + (if (n.k + 10) == 1 { " shiny" } else { " shinies" }) + " home, and the pillow fight is over."; } }
        "back" => { let w = this.folk[n.n].who; this.draw_somebody(w, content("folk " + w).back ?? "Here you go.", "happy"); more = this.towns[n.i].name + " is yours again."; }
        "first" => { let w = this.folk[n.n].who; this.draw_somebody(w, content("folk " + w).first, "joy"); more = switch n.way { "stars" => "Their rocket reached the stars.", "love" => "They threw the Great Party.", _ => "They filled a great museum." } + " You can still win, any way you like."; }
        "ahead" => { let w = this.folk[n.n].who; this.draw_somebody(w, content("folk " + w).ahead, "joy"); more = "Discoveries cost you less now, since you can follow in their footprints."; }
        "age" => {
            dim();
            let a = content("ages")[n.age - 1];
            let g = grow("age " + n.age);
            plain_sign("sun", 0.5 - 0.36 * g, 0.2, 0.72 * g, 0.72 * g, fade("gold", 0.3), wave(0.3, 0.0) * 40.0);
            sign(["leaf", "diamond", "cloud", "sun", "bolt", "moon"][n.age - 1], 0.5 - 0.17 * g, 0.39, 0.34 * g, 0.34 * g, ["leafy", "steel", "sea2", "gold", "blorp", "idea"][n.age - 1]);
            draw_box(0.07, 0.9, 0.86, 0.48);
            text("The " + a.name + "!", 0.5, 0.985, 0.08, "good");
            text_box(a.says, 0.12, 1.03, 0.76, 0.16, 0.046, "ink");
            button = "Hooray!";
        }
        "wonder" | "sight" => {
            dim();
            let it = if n.kind == "wonder" { item(n.id) } else { content("treat " + "t" + this.treat[n.c]) };
            draw_box(0.07, 0.86, 0.86, 0.52);
            plain_sign("sun", 0.14, 0.12, 0.72, 0.72, fade("gold", 0.3), wave(0.3, 0.0) * 40.0);
            let g = grow("shown " + it.name);
            sign(if n.kind == "wonder" { it.sign } else { "gem" }, 0.5 - 0.17 * g, 0.31, 0.34 * g, 0.34 * g, if n.kind == "wonder" { it.color } else { "sea2" });
            text(it.name, 0.5, 0.94, fits(it.name, 0.78, 0.065), "ink");
            text_box(it.says, 0.12, 0.98, 0.76, 0.14, 0.044, "#5b5478");
            more = if n.kind == "wonder" { "" } else { "A postcard of it goes on a museum shelf." };
            button = "Lovely!";
        }
        _ => {}
    }
    if n.kind == "swap" && this.swap != () {
        let s = this.swap; let kinds = #{ blocks: 1, idea: 2, shiny: 3 };
        rect(0.12, 1.05, 0.34, 0.13, 0.04, "card"); rect(0.54, 1.05, 0.34, 0.13, 0.04, "card");
        text("You give", 0.29, 1.083, 0.034, "#5b5478"); text("You get", 0.71, 1.083, 0.034, "#5b5478");
        draw_good(kinds[s.want], 0.235, 1.138, 0.055); text("" + s.many, 0.325, 1.14, 0.055, "bad");
        draw_good(kinds[s.gives], 0.655, 1.138, 0.055); text("" + s.much, 0.745, 1.14, 0.055, "good");
    } else if more != "" { text_box(more, 0.12, if n.kind == "sight" { 1.12 } else { 1.05 }, 0.76, if n.kind == "sight" { 0.08 } else { 0.15 }, 0.041, "#5b5478"); }
    for b in this.spots() { if b.id == "no" { draw_button(b, "No, Thanks", "off", true); } else { draw_button(b, if n.kind == "swap" { "Swap" } else { button }, "button", true); } }
}

fn draw_hearts(v, x, y, s) { for k in 0..10 { let part = limit(v - k, 0.0, 1.0); sign("heart", x + k * s, y, s * 0.92, s * 0.92, if part >= 0.9 { "berry" } else if part >= 0.4 { "#ffa3b4" } else { "#d5d2e2" }); } }
fn mood_of(m) { let v = this.folk[0].bond[m]; if this.folk[0].fight[m] > 0 { "angry" } else if v < 3.0 { "sad" } else if v >= 7.0 { "joy" } else { "happy" } }

fn draw_people() {
    dim();
    let top = this.people_top();
    draw_box(0.05, top, 0.9, 0.16 + (this.folk.len() - 1) * 0.27);
    text("The Neighbors", 0.46, top + 0.065, 0.06, "ink");
    let met = 0;
    for b in this.spots() {
        if b.id == "close" { draw_close(b); continue; }
        if b.id == "next" { continue; }
        met += 1;
        let m = parse_int(b.id.sub_string(3));
        let f = content("folk " + this.folk[m].who);
        rect(b.x, b.y, b.w, b.h, 0.04, "card");
        goo(#{ name: "neighbor " + m, x: b.x + 0.015, y: b.y + 0.055, size: 0.18, color: f.color, mood: this.mood_of(m) });
        dress(this.folk[m].who, b.x + 0.015, b.y + 0.055, 0.18);
        text_left(f.name, b.x + 0.225, b.y + 0.045, 0.046, "ink");
        text_right(content("ages")[this.folk[m].age - 1].name, b.x + b.w - 0.03, b.y + 0.047, 0.032, "#5b5478");
        draw_hearts(this.folk[0].bond[m], b.x + 0.22, b.y + 0.083, 0.059);
        let words = if this.folk[0].fight[m] > 0 { "Pillow fight! " + counted(this.folk[0].fight[m], "turn") } else if this.folk[m].warn[0] > 0 { "Cross! A fight in " + this.folk[m].warn[0] } else if this.folk[m].won != "" { "Won already. Happy for you, too" } else if this.may_visit(0, m) { "Ready for a visit" } else { "Next visit in " + max(this.folk[0].visit[m] - this.turn, 1) };
        text_left(words, b.x + 0.225, b.y + 0.185, 0.037, if this.folk[0].fight[m] > 0 || this.folk[m].warn[0] > 0 { "bad" } else { "#5b5478" });
    }
    if met < this.folk.len() - 1 { text((this.folk.len() - 1 - met) + " more out there somewhere", 0.5, top + 0.24 + met * 0.27, 0.04, "#5b5478"); }
}

fn draw_visit() {
    let m = this.who;
    let f = content("folk " + this.folk[m].who);
    dim();
    draw_box(0.05, 0.35, 0.9, 0.96);
    goo(#{ name: "host " + m, x: 0.08, y: 0.41, size: 0.25, color: f.color, mood: if this.said_now != "" && this.hearts_up == 2 { "joy" } else { this.mood_of(m) } });
    dress(this.folk[m].who, 0.08, 0.41, 0.25);
    text_left(f.name, 0.36, 0.415, 0.05, "ink");
    draw_hearts(this.folk[0].bond[m], 0.355, 0.45, 0.057);
    let v = this.folk[0].bond[m];
    text_box(if this.said_now != "" { this.said_now } else { f.moods[if v < 3.0 { 0 } else if v < 6.0 { 1 } else if v < 8.5 { 2 } else { 3 }] }, 0.355, 0.515, 0.57, 0.13, 0.042, "ink");
    text_box(f.loves, 0.09, 0.685, 0.82, 0.05, 0.036, "#5b5478");
    let have = this.spots();
    if this.may_visit(0, m) {
        text("Bring something", 0.5, 0.785, 0.044, "ink");
        for i in 0..4 {
            let what = ["praise", "pie", "shiny", "idea"][i];
            let b = #{ x: 0.07 + (i % 2) * 0.435, y: 0.83 + (i / 2) * 0.165, w: 0.425, h: 0.15 };
            let on = this.can_give(0, what);
            rect(b.x, b.y, b.w, b.h, 0.035, if on { "card" } else { "#d9dce6" });
            sign(["cloud", "heart", "star", "moon"][i], b.x + 0.015, b.y + 0.035, 0.08, 0.08, if on { ["sea2", "berry", "gold", "idea"][i] } else { "off" });
            text_left(["A nice word", "A pie", "Shinies", "An idea"][i], b.x + 0.11, b.y + 0.05, 0.039, "ink");
            let cost = this.gift_cost(0, what);
            let again = this.folk[0].gave[m] == what;
            text_left(if again { "The same again?" } else if i == 0 { "Free" } else { cost + [" ", " berries", " shinies", " ideas"][i] }, b.x + 0.11, b.y + 0.1, 0.033, if on { "#5b5478" } else { "bad" });
        }
    } else { text(if this.folk[0].fight[m] > 0 { "Not during a pillow fight" } else { "Come back in " + counted(max(this.folk[0].visit[m] - this.turn, 1), "turn") }, 0.5, 0.95, 0.045, "#5b5478"); }
    for b in have { switch b.id { "close" => draw_close(b), "peace" => draw_button(b, "Make Up: 20 Shinies", "go", true), "fight" => draw_button(b, "Start a Pillow Fight", "off", true), _ => {} } }
}

fn draw_ways() {
    dim();
    draw_box(0.05, 0.14, 0.9, 1.24);
    text("Three Ways to Win", 0.46, 0.205, 0.06, "ink");
    let f = this.folk[0];
    let names = ["Reach the Stars", "Be Loved by All", "Fill the Museum"];
    let sad = 0;
    for m in 1..this.folk.len() { if f.met[m] && f.bond[m] >= 9.0 { sad += 1; } }
    let says = ["Get to the Star Age, discover Rockets, and build 3 parts. " + f.parts + " of 3 so far.", "Have 9 hearts with every neighbor, then throw the Great Party. " + sad + " of " + (this.folk.len() - 1) + " so far.", "Build the Great Museum, and find " + counted(museum_size(), "thing") + " for it. " + f.shelf.len() + " so far."];
    for i in 0..3 {
        let y = 0.26 + i * 0.367;
        rect(0.08, y, 0.84, 0.355, 0.04, "card");
        sign(["bolt", "heart", "crown"][i], 0.1, y + 0.03, 0.12, 0.12, ["blorp", "berry", "gold"][i]);
        text_left(names[i], 0.25, y + 0.045, 0.046, "ink");
        text_box(says[i], 0.245, y + 0.072, 0.655, 0.095, 0.035, "#5b5478");
        // Everybody's own line, so it's plain who's ahead
        for n in 0..this.folk.len() { let hy = y + 0.187 + n * 0.039; if n > 0 && !f.met[n] { continue; } text_left(this.name_of(n), 0.1, hy + 0.012, 0.032, "ink"); let part = if this.folk[n].won == ways()[i] { 1.0 } else { this.along(n, ways()[i]) }; bar(part, 0.39, hy, 0.5, 0.024, this.skin(n)); }
    }
    for b in this.spots() { if b.id == "close" { draw_close(b); } }
}

fn draw_worlds() {
    plain_rect(-2.0, -1.0, 5.0, 4.0, "#16305ef0");
    text("Worlds", 0.5, 0.1, 0.09, "light");
    for i in 0..4 {
        let b = world_box(i);
        let m = map_of(i + 1);
        let open = i == 0 || this.best[i - 1] > 0;
        let on = this.choice == i + 1;
        if on { rect(b.x - 0.01, b.y - 0.01, b.w + 0.02, b.h + 0.02, 0.055, "gold"); }
        rect(b.x, b.y, b.w, b.h, 0.045, if open { "panel" } else { "#7d8db5" });
        // The world itself, seen from far above
        let s = 0.0125; let w = m.rows[0].len();
        rect(b.x + 0.015, b.y + 0.015, b.w - 0.03, 0.18, 0.03, "sea");
        let h = m.rows.len(); s = min(0.0125, 0.158 / (h * 0.866)); let x0 = b.x + b.w / 2.0 - w * s / 2.0; let y0 = b.y + 0.105 - h * s * 0.433;
        for r in 0..h {
            let from = -1; let x = x0 + (r % 2) * s / 2.0; let row = m.rows[r];
            for k in 0..w + 1 {
                let l = if k < w { row.sub_string(k, 1) } else { "~" };
                let dry = l != "~" && l != "F";
                if dry && from < 0 { from = k; }
                if !dry && from >= 0 { plain_rect(x + from * s, y0 + r * s * 0.866, (k - from) * s, s * 0.95, if !open { "#9aa6c4" } else if i == 2 { "#dbe9f2" } else if i == 3 { "#a58ab0" } else { "meadow" }); from = -1; }
                if l == "M" || l == "V" { plain_oval(x + k * s, y0 + r * s * 0.866 - s * 0.2, s * 1.1, s * 1.1, if l == "V" { "lava" } else if open { "rock" } else { "#8290b2" }); }
            }
        }
        text(m.name, b.x + b.w / 2.0, b.y + 0.222, fits(m.name, b.w - 0.04, 0.042), "ink");
        if open { for k in 0..3 { sign("star", b.x + b.w / 2.0 - 0.09 + k * 0.062, b.y + 0.242, 0.056, 0.056, if k < this.best[i] { "gold" } else { "#c5cbdc" }); } } else { text("Win the one before", b.x + b.w / 2.0, b.y + 0.27, 0.032, "ink"); }
    }
    let on = this.choice == 5;
    if on { rect(0.035, 0.83, 0.93, 0.175, 0.055, "gold"); }
    rect(0.045, 0.84, 0.91, 0.155, 0.045, "panel");
    solid_free();
    oval(0.07, 0.86, 0.115, 0.115, "sea"); plain_oval(0.095, 0.875, 0.05, 0.04, "meadow"); plain_oval(0.125, 0.92, 0.045, 0.035, "meadow");
    text_left("A New World", 0.21, 0.895, 0.052, "ink"); text_left(if this.made_won > 0 { "Never the same twice. Won: " + this.made_won } else { "Never the same twice" }, 0.21, 0.95, 0.037, "#5b5478");
    text_left("Size", 0.05, 1.07, 0.042, "light"); text_left("Rivals", 0.05, 1.18, 0.042, "light");
    for b in this.spots() {
        if b.id.starts_with("size") { let k = parse_int(b.id.sub_string(4)); draw_button(b, ["Small", "Medium", "Large"][k], if k == this.size && on { "button" } else { "#3d5a94" }, true); if k == this.size && on { frame(b.x, b.y, b.w, b.h, 0.04, 0.007, "gold"); } }
        if b.id.starts_with("level") { let k = parse_int(b.id.sub_string(5)); draw_button(b, ["Gentle", "Fair", "Sharp"][k], if k == this.level { "button" } else { "#3d5a94" }, true); if k == this.level { frame(b.x, b.y, b.w, b.h, 0.04, 0.007, "gold"); } }
        if b.id == "start" { draw_button(b, "Start", "go", true); }
        if b.id == "close" { draw_button(b, "Back", "off", true); }
    }
    text("Start leaves the world you're in now", 0.5, 1.3, 0.036, "#b9cbee");
}

fn draw() {
    if this.sheet == "worlds" { this.draw_worlds(); return; }
    this.draw_world();
    if this.talking() { this.draw_talk(); return; }
    this.draw_labels();
    this.draw_pops();
    if this.phase == "won" {
        let title = switch this.won_by { "stars" => me_name() + " reached the stars!", "love" => "Everybody loves " + if demo() { "Blue!" } else { "you!" }, _ => "What a museum!" };
        fireworks(["gold", "hero", "berry", "leafy"], 0.5);
        draw_card(#{ title: title, good: true, stars: this.won, goo: "hero", wears: ["party_hat"], says: if this.won == 3 { "Before anyone else, in " + counted(this.turn, "turn") + "!" } else if this.firsts.len() > 0 { "Be first next time for another star" } else { "In " + counted(this.par, "turn") + " or fewer, that's a star" } }, this.end_buttons());
        return;
    }
    switch this.sheet {
        "learn" => { this.draw_learn(); return; }
        "news" => { this.draw_news(); return; }
        "people" => { this.draw_people(); return; }
        "visit" => { this.draw_visit(); return; }
        "ways" => { this.draw_ways(); return; }
        _ => {}
    }
    this.draw_top();
    if this.sheet == "town" { this.draw_town(); } else { this.draw_bottom(); }
    this.draw_note(0.2);
}

/* ---- Worlds without end. `recipe` in the game's data says what each is to have. ---- */

fn make(plan) {
    // (Every third number is of the same size)
    let big = (plan.number - 5) % 3;
    if big < 0 { big = 0; }
    let wide = [16, 20, 25][big];
    let high = [15, 18, 22][big];
    let count = wide * high;
    // How high the ground is: hills of a few sizes, more of them where the shape of the world wants land
    let up = []; up.pad(count, 0.0);
    let spots = [];
    let mid = [wide / 2.0, high * 0.433];
    switch plan.shape {
        "one" => { for i in 0..9 + big * 4 { spots.push([mid[0] + (random() - 0.5) * wide * 0.62, mid[1] + (random() - 0.5) * high * 0.56, 3.0 + random() * 1.7]); } }
        "two" => { for i in 0..10 + big * 4 { let side = if i % 2 == 0 { 0.24 } else { 0.76 }; spots.push([wide * side + (random() - 0.5) * wide * 0.2, mid[1] + (random() - 0.5) * high * 0.66, 2.7 + random() * 1.3]); } }
        "ring" => { let n = 11 + big * 4; for i in 0..n { let a = i * 6.2831 / n; spots.push([mid[0] + a.cos() * wide * 0.31, mid[1] + a.sin() * high * 0.29, 2.5 + random() * 1.3]); } }
        _ => { for i in 0..13 + big * 6 { spots.push([1.5 + random() * (wide - 3), 1.5 + random() * (high * 0.866 - 3.0), 1.8 + random() * 1.4]); } }
    }
    for c in 0..count { let p = hex_place(c, wide); let most = 0.0; for s in spots { let d = distance(p[0], p[1], s[0], s[1]) / s[2]; if d < 1.4 { most += 1.0 - d * d * 0.51; } } up[c] = most + (random() - 0.5) * 0.35; }
    let land = [];
    let ground = 0;
    for c in 0..count {
        let r = c / wide; let k = c % wide;
        let edge = r == 0 || k == 0 || r == high - 1 || k == wide - 1;
        let on = !edge && up[c] > 0.42;
        if on { ground += 1; }
        land.push(if on { "." } else { "~" });
    }
    if ground < count * 36 / 100 { return (); }
    // Woods, hills, and mountains in patches, sand where it's warm, and snow at the top and bottom
    let patches = [["f", 5, 6], ["h", 4, 4], ["M", 3, 3]];
    for p in patches { for i in 0..p[1] * (big + 2) * 2 / 3 + 1 {
        let c = random(count);
        for k in 0..p[2] + random(3) { if land[c] == "." { land[c] = p[0]; } let next = hex_around(c, 1, wide, high); c = next[random(next.len())]; }
    } }
    for c in 0..count {
        let cold = abs(c / wide - high / 2.0) / (high / 2.0) + (random() - 0.5) * 0.2;
        if land[c] == "." && cold > 0.78 { land[c] = "n"; }
        if land[c] == "." && cold < 0.3 && random(3) == 0 { land[c] = "s"; }
    }
    // Rivers run from mountains to the sea
    for i in 0..2 + big {
        let from = []; let sea = [];
        for c in 0..count { if land[c] == "M" { from.push(c); } if land[c] == "~" { sea.push(c); } }
        if from.len() == 0 { break; }
        let costs = land.map(|l| if l == "M" { 6.0 } else { 1.0 + random() * 1.6 });
        let way = hex_route(costs, wide, from[random(from.len())], sea);
        if way.len() > 3 { for c in way { if land[c] != "~" && land[c] != "M" { land[c] = "r"; } } }
    }
    // Where each tribe begins: far apart, with good land around
    let folk = 1 + min(plan.rivals.round().to_int(), 3);
    let worth = content("site_worth");
    let values = land.map(|l| worth[switch l { "." | "r" => "g", _ => l }]);
    let best = hex_best(values, wide, 2, 7);
    let dry = land.map(|l| if l == "~" || l == "M" { 0 } else { 1 });
    let homes = [];
    let near = 5 + big;
    for tries in 0..200 {
        if homes.len() == folk { break; }
        let c = random(count);
        let l = land[c];
        if !(l == "." || l == "f" || l == "s" || l == "r") || best[c] < 13.0 { continue; }
        // (Room for a second town without a boat)
        if tries < 120 { let room = 0; for d in hex_reach(dry, wide, c, 7) { if d >= 0.0 { room += 1; } } if room < 24 { continue; } }
        let ok = true;
        for h in homes { if hex_apart(h, c, wide) < near { ok = false; } }
        if ok { homes.push(c); }
    }
    if homes.len() < folk { return (); }
    for i in 0..folk { land[homes[i]] = ["Y", "A", "B", "C"][i]; for c in hex_around(homes[i], 1, wide, high) { if land[c] == "M" { land[c] = "h"; } } }
    // Things to find
    let free = [];
    for c in 0..count { if land[c] == "." || land[c] == "h" || land[c] == "s" || land[c] == "~" || land[c] == "f" { free.push(c); } }
    free = shuffled(free);
    let far = |c, homes, wide, least| { for h in homes { if hex_apart(h, c, wide) < least { return false; } } true };
    let huts = 7 + big * 4; let sights = shuffled(["1", "2", "3", "4", "5", "6"]); let shown = 0; let kinds = #{}; kinds["~"] = 0; kinds["treat"] = 0;
    for c in free {
        let l = land[c];
        let beach = false;
        for k in hex_around(c, 1, wide, high) { if land[k] == "~" { beach = true; } }
        if l == "." && shown < 4 + big && far.call(c, homes, wide, 3) { let ok = true; for k in hex_around(c, 3, wide, high) { if "123456".contains(land[k]) { ok = false; } } if ok { land[c] = sights[shown % 6]; if shown < 6 { shown += 1; } continue; } }
        if l == "." && huts > 0 && far.call(c, homes, wide, 3) { land[c] = "u"; huts -= 1; continue; }
        if kinds["treat"] < 10 + big * 6 && l != "f" && l != "~" { land[c] = switch l { "." => "b", "h" => "q", _ => if random(2) == 0 { "l" } else { "c" } }; kinds["treat"] += 1; continue; }
        if l == "~" && kinds["~"] < 8 + big * 4 { let coast = false; for k in hex_around(c, 1, wide, high) { if land[k] != "~" { coast = true; } } if coast { land[c] = "F"; kinds["~"] += 1; } }
    }
    if shown < 4 { return (); }
    if plan.twist == "rumble" {
        let at = -1; let most = 99;
        for c in 0..count { if land[c] == "M" { let d = abs(c % wide - wide / 2) + abs(c / wide - high / 2); if d < most && far.call(c, homes, wide, 3) { most = d; at = c; } } }
        if at < 0 { return (); }
        land[at] = "V";
    }
    let rows = [];
    for r in 0..high { let row = ""; for k in 0..wide { row += land[r * wide + k]; } rows.push(row); }
    let cast = shuffled([0, 1, 2]);
    let out = #{ name: plan.word + " " + plan.place, rows: rows, folk: cast, twist: plan.twist, par: [68, 72, 76][big] };
    if plan.shape == "two" || plan.shape == "isles" { out.known = ["rowing"]; }
    out
}
