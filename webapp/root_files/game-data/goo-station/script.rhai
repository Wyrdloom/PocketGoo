// Goo Station: a station in orbit, built from pieces that snap onto each other's docks in any direction.
//
// Places are cells of a box, 7 across, 5 high, and 7 deep, with an edge of cells around it that are never used, so a
// cell's number and its six neighbors (steps) need no checks: number = (x + 4) + 9 * (y + 3) + 63 * (z + 4). Each cell is
// 2 wide in the scene. `grid` has the place in `pieces` of what's in each cell, -1 for nothing, and -2 past the edge.
// A piece is #{ id, k: its kind, c: its cell, d: the way it stands from what holds it (-1 for the heart), paid, shut:
// seconds until the crew has it going again, n: how well its place suits it, why: what it lacks, good: what it likes, arm:
// how many pieces out from the heart or a brace, g: who's in it }. Wings, radiators, and ports hold on by one side only.
// survey() works out all of that again, only when something changes.
//
// Money and earning while away are the shared parts (say_so, spend, welcome_back, take_away).

fn theme() { #{ button: "button", panel: "panel", ink: "ink", star: "gold", shade: "shade" } }

/* ---- Places ---- */

fn steps() { [1, -1, 9, -9, 63, -63] }
fn ways() { [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]] }
fn other_way(d) { if d % 2 == 0 { d + 1 } else { d - 1 } }
fn middle_cell() { 4 + 27 + 252 }
fn at_x(c) { (c % 9 - 4) * 2.0 }
fn at_y(c) { ((c / 9) % 7 - 3) * 2.0 }
fn at_z(c) { (c / 63 - 4) * 2.0 }
fn empty_grid() {
    let all = [];
    for c in 0..567 { let x = c % 9; let y = (c / 9) % 7; let z = c / 63; all.push(if x < 1 || x > 7 || y < 1 || y > 5 || z < 1 || z > 7 { -2 } else { -1 }); }
    all
}
// Whether a kind holds on by one side, so nothing can hang from it
fn is_end(k) { k == "wing" || k == "radiator" || k == "port" }
fn is_loud(k) { k == "workshop" || k == "hall" }
fn is_soft(k) { k == "beam" || k == "garden" || k == "brace" || k == "battery" }
fn is_quiet(k) { k == "pod" || k == "cold" || k == "lookout" }
fn is_hot(k) { k == "workshop" || k == "kitchen" || k == "hall" }

/* ---- The start ---- */

fn a_piece(id, k, c, d) { #{ id: id, k: k, c: c, d: d, paid: 0, shut: 0.0, n: 80.0, why: "", good: "", arm: 0, g: [] } }

fn start(puzzle) {
    let game = #{
        pieces: [], grid: empty_grid(), docks: [], links: [], ids: 3, v: 0, coins: setting("coins"), orbit: 0, goal: 0, served: #{}, all: 0,
        have: 5, need: 0, night: 5, heat: 0, cool: 3, cheer: 80.0, worst: -1,
        yaw: 32.0, pitch: 20.0, spin: 0.0, dip: 0.0, far: 13.0, mid: [0.0, 0.0, 0.0], up: 0.0, from: (), marks: [], stale: true,
        t: 0.0, time: 0.0, beat: 0.0, beats: 0, stopped: 0, day_time: 0.0, size: (), redo: false, rise: 0.0, sun: [0.0, 1.0, 0.0], bright: 1.0, sun_time: 0.0, trouble: 0.0, rest: 0.0,
        sheet: "", pick: (), sel: -1, hand: -1, fits: #{}, cur: -1, keys: false, fast: false, land: (), ships: [], due: 4.0, walk: (), finger: (), fly: 0.0, new_sky: false, fixed: 0,
        earned: 0, last_day: 0, day: 1, avg: 0.0, note: "", note_time: 0.0, away: (), last_seen: (),
        talk: [], said: 0, quiet: 0.0, told: [], stick: (), pull: [0.0, 0.0],
        deal: 1.0, caller: (), met: [], owed: [], call_in: 40.0, last_call: -1
    };
    game.sky_now = orbit_of(0);
    let mid = middle_cell();
    game.pieces = [a_piece(0, "heart", mid, -1), a_piece(1, "port", mid + 1, 0), a_piece(2, "wing", mid - 1, 1)];
    game.survey();
    game.see(1.0);
    game.shine(0.0);
    game.find_marks();
    game.tell("start");
    game
}

fn came_back() { this.sheet = ""; this.hand = -1; this.walk = (); }
fn hush() { this.talk = []; this.said = 0; }

/* ---- What each place is like ---- */

fn kinds() { let all = []; for k in content("kinds") { if content(k).orbit <= this.orbit { all.push(k); } } all }
// (Each world past the last one with a name of its own has room for two more, up to ten)
fn most() { content("most")[min(this.orbit, 4)] + limit(this.orbit - 4, 0, 5) * 2 }
fn heat_counts() { this.orbit >= 1 }
fn sways() { this.orbit >= 2 }
fn has_nights() { this.orbit >= 3 }
// What's odd about a world past the last one with a name of its own: "dim", "hot", "windy", "long", or "" for nothing
fn odd() { this.sky_now.odd ?? "" }
fn wing_power() { if this.odd() == "dim" { 4 } else { 6 } }
fn radiator_cool() { if this.odd() == "hot" { 4 } else { 6 } }
fn battery_power() { if this.odd() == "long" { 4 } else { 6 } }
fn steady() { if this.odd() == "windy" { 2 } else { 3 } }
// What a piece does, which isn't the same everywhere
fn about_of(k) {
    switch k {
        "wing" => "Gives " + this.wing_power() + " power under open sky.",
        "radiator" => "Takes " + this.radiator_cool() + " heat away. Likes room around it.",
        "battery" => "Keeps " + this.battery_power() + " power for the night.",
        _ => content(k).about
    }
}

fn count_of(k) { let n = 0; for i in 0..this.pieces.len() { if this.pieces[i].k == k { n += 1; } } n }
fn index_of(id) { for i in 0..this.pieces.len() { if this.pieces[i].id == id { return i; } } -1 }

// Works out everything that depends on what's where
fn survey() {
    this.v += 1;
    this.stale = true;
    this.grid = empty_grid();
    let n = this.pieces.len();
    for i in 0..n { this.grid[this.pieces[i].c] = i; this.pieces[i].arm = 99; }
    // How far out each piece is, from the heart and from any brace that works
    let front = [];
    for i in 0..n { let k = this.pieces[i].k; if k == "heart" || (k == "brace" && this.pieces[i].shut <= 0.0) { this.pieces[i].arm = 0; front.push(i); } }
    let steps = steps();
    let at = 0;
    while at < front.len() {
        let i = front[at];
        at += 1;
        let c = this.pieces[i].c;
        let next = this.pieces[i].arm + 1;
        for d in 0..6 {
            let j = this.grid[c + steps[d]];
            if j < 0 || this.pieces[j].arm <= next { continue; }
            let k = this.pieces[j].k;
            if is_end(k) { if this.pieces[j].d == d { this.pieces[j].arm = next; } continue; }
            this.pieces[j].arm = next;
            front.push(j);
        }
    }
    // Power and heat are for the station as a whole
    let have = 5;
    let need = 0;
    let stored = 5;
    let heat = 0;
    let cool = 3;
    let stopped = 0;
    for i in 0..n {
        let k = this.pieces[i].k;
        if this.pieces[i].shut > 0.0 { stopped += 1; continue; }
        if k == "wing" { have += if this.open_above(this.pieces[i].c) { this.wing_power() } else { 1 }; }
        else if k == "radiator" { cool += max(this.radiator_cool() - 2 * this.beside(this.pieces[i].c, this.pieces[i].d), 0); }
        else if k == "battery" { stored += this.battery_power(); }
        if k != "heart" { need += content(k).power; heat += content(k).heat; }
    }
    this.have = have;
    this.need = need;
    this.night = stored;
    this.heat = heat;
    this.cool = cool;
    this.stopped = stopped;
    let all = 0.0;
    let worst = -1;
    let least = 56.0;
    for i in 0..n {
        let place = this.score_of(this.pieces[i].k, this.pieces[i].c, this.pieces[i].d, this.pieces[i].arm, i);
        this.pieces[i].n = place[0];
        this.pieces[i].why = place[1];
        this.pieces[i].good = place[2];
        all += place[0];
        if place[0] < least { least = place[0]; worst = this.pieces[i].id; }
        for g in 0..this.pieces[i].g.len() { this.pieces[i].g[g].v = -1; }
    }
    this.cheer = all / n;
    this.worst = worst;
    this.find_docks();
}

// Everything free that a new piece could hold on to, and where pieces are joined
fn find_docks() {
    let steps = steps();
    let ways = ways();
    let docks = [];
    let links = [];
    for i in 0..this.pieces.len() {
        let k = this.pieces[i].k;
        let c = this.pieces[i].c;
        if is_end(k) { links.push([c, this.pieces[i].d, 2]); continue; }
        for d in 0..6 {
            let j = this.grid[c + steps[d]];
            if j == -1 { let w = ways[d]; docks.push([c + steps[d], c, d, w[0], w[1], w[2], at_x(c) + w[0] * 1.02, at_y(c) + w[1] * 1.02, at_z(c) + w[2] * 1.02]); }
            else if j >= 0 && d % 2 == 0 && !is_end(this.pieces[j].k) { links.push([c + steps[d], d, if k == "beam" || this.pieces[j].k == "beam" { 1 } else { 0 }]); }
        }
    }
    this.docks = docks;
    this.links = links;
}

fn open_above(c) { let at = c + 9; while this.grid[at] != -2 { if this.grid[at] >= 0 { return false; } at += 9; } true }
fn open_below(c) { let at = c - 9; while this.grid[at] != -2 { if this.grid[at] >= 0 { return false; } at -= 9; } true }
fn open_ahead(c, d) { let step = steps()[d]; let at = c + step; while this.grid[at] != -2 { if this.grid[at] >= 0 { return false; } at += step; } true }
// How many of its sides have something by them, but for the one it holds on by
fn beside(c, d) {
    let n = 0;
    let steps = steps();
    let held = if d < 0 { -1 } else { other_way(d) };
    for w in 0..6 { if w != held && this.grid[c + steps[w]] >= 0 { n += 1; } }
    n
}
// How loud it is in a cell: 2 beside something loud, and 1 two pieces away, but not through a beam or a garden
fn noise_at(c, me) {
    let steps = steps();
    let n = 0;
    for d in 0..6 {
        let j = this.grid[c + steps[d]];
        if j < 0 || j == me { continue; }
        let k = this.pieces[j].k;
        if is_loud(k) { if this.pieces[j].shut <= 0.0 { n += 2; } continue; }
        if is_soft(k) || is_end(k) { continue; }
        for e in 0..6 {
            let far = this.grid[c + steps[d] + steps[e]];
            if far >= 0 && far != me && is_loud(this.pieces[far].k) && this.pieces[far].shut <= 0.0 { n += 1; }
        }
    }
    min(n, 3)
}
fn next_to(c, kind, me) { let n = 0; for s in steps() { let j = this.grid[c + s]; if j >= 0 && j != me && this.pieces[j].k == kind { n += 1; } } n }
fn hot_beside(c, me) { let n = 0; for s in steps() { let j = this.grid[c + s]; if j >= 0 && j != me && is_hot(this.pieces[j].k) { n += 1; } } n }

// How well a kind of piece does in a cell, from 0 to 100, what bothers it most, and what it likes. `me` is its place in
// the list, or -1 for one that isn't there yet
fn score_of(k, c, d, arm, me) {
    let n = 78.0;
    let why = "";
    let most = 0.0;
    let good = "";
    let bad = [];
    switch k {
        "wing" => { if this.open_above(c) { good = "Plenty of sun"; n = 88.0; } else { bad.push([55.0, "It needs open sky above it"]); } }
        "radiator" => { let b = this.beside(c, d); if b == 0 { good = "Heat gets away nicely"; n = 88.0; } else { bad.push([18.0 * b + 8.0, "It needs room all around it"]); } }
        "port" => { if this.open_ahead(c, d) { good = "A clear way in"; n = 86.0; } else { bad.push([66.0, "Something is in the ships' way"]); } }
        "garden" => { if this.open_above(c) { good = "Lovely light"; n = 86.0; } else { bad.push([46.0, "It needs open sky above it"]); } }
        "lookout" => { if this.open_below(c) { good = "What a view!"; n = 84.0; } else { bad.push([46.0, "Something below blocks the view"]); } }
        "float" => {
            if arm >= 3 { good = "Floats beautifully out here"; n = 88.0; } else { bad.push([18.0 * (3 - arm) + 8.0, "Too close in to float well"]); }
        }
        "cold" => {
            n = 70.0;
            if this.open_above(c) { bad.push([26.0, "The sun warms it. Put something above it"]); } else { good = "Nice and shady"; n = 86.0; }
            let hot = this.hot_beside(c, me);
            if hot > 0 { bad.push([30.0 * hot, "Something warm is next to it"]); }
        }
        "pod" => { n = 74.0; if this.next_to(c, "garden", me) > 0 { good = "Loves the garden next to it"; n = 90.0; } else { good = "Cozy and quiet"; } }
        "kitchen" => { if this.next_to(c, "garden", me) > 0 { good = "Fresh from the garden"; n = 92.0; } else { good = "Smells good"; } }
        "workshop" => { good = "Busy and happy"; }
        "hall" => { good = "In good voice"; n = 84.0; }
        _ => { n = 86.0; good = "Doing its part"; }
    }
    if is_quiet(k) || k == "float" {
        let noise = this.noise_at(c, me);
        if noise > 0 { bad.push([noise * if k == "float" { 6.0 } else { 19.0 }, "Too loud here"]); }
    }
    if this.sways() && arm > this.steady() && (is_quiet(k) && k != "lookout" || k == "kitchen" || k == "hall") { bad.push([13.0 * min(arm - this.steady(), 4) + 6.0, "Sways too much this far out"]); }
    if k != "heart" && k != "beam" {
        let about = content(k);
        if about.power > 0 {
            let short = this.need - this.have;
            let dark = if this.has_nights() { this.need - this.night } else { 0 };
            if short > 0 { bad.push([min(16.0 + short * 5.0, 44.0), "Not enough power. Add a sun wing"]); }
            else if dark > 0 { bad.push([min(14.0 + dark * 2.0, 40.0), "Dark at night. Add a battery"]); }
        }
        if about.heat > 0 && this.heat_counts() && this.heat > this.cool { bad.push([min(16.0 + (this.heat - this.cool) * 5.0, 44.0), "Too hot. Add a radiator"]); }
    }
    for b in bad { n -= b[0]; if b[0] > most { most = b[0]; why = b[1]; } }
    [limit(n, 0.0, 100.0), if n < 56.0 { why } else { "" }, good]
}

// The same for one that isn't there yet, and whether it would bother somebody who's there
fn try_out(k, c, d) {
    let from = this.grid[c - steps()[d]];
    let arm = if from >= 0 { this.pieces[from].arm + 1 } else { 1 };
    let place = this.score_of(k, c, d, arm, -1);
    let short = content(k).power;
    if short > 0 && this.need <= this.have && this.need + short > this.have { place[0] -= 30.0; }
    if is_loud(k) { for s in steps() { let j = this.grid[c + s]; if j >= 0 && is_quiet(this.pieces[j].k) { place[0] -= 34.0; } } }
    if is_hot(k) { for s in steps() { let j = this.grid[c + s]; if j >= 0 && this.pieces[j].k == "cold" { place[0] -= 30.0; } } }
    // (Whatever is under it loses the sky)
    let at = c - 9;
    while this.grid[at] != -2 { let j = this.grid[at]; if j >= 0 { let under = this.pieces[j].k; if under == "wing" || under == "garden" { place[0] -= 40.0; } } at -= 9; }
    limit(place[0], 0.0, 100.0)
}

/* ---- Building ---- */

// (Everything costs more in a farther orbit, where visitors pay more)
fn far_away() { [1.0, 1.4, 2.4, 3.6][min(this.orbit, 3)] + max(this.orbit - 3, 0) * 1.2 }
// (`deal` is 0.5 when somebody showed how to build the next one for less)
fn cost_of(k) { let about = content(k); let cost = about.cost * (1.0 + this.count_of(k) * setting("dearer")) * this.far_away() * (this.deal ?? 1.0); (cost / 5.0).round().to_int() * 5 }

fn build(k) {
    let at = this.pick;
    if at == () || this.grid[at[0]] != -1 { return; }
    if this.pieces.len() >= this.most() { sound("no"); this.say_so("No room for more here. Take a piece off first"); return; }
    let cost = this.cost_of(k);
    if !this.spend(cost) { return; }
    this.deal = 1.0;
    this.ids += 1;
    let piece = a_piece(this.ids, k, at[0], at[2]);
    piece.paid = cost;
    this.pieces.push(piece);
    this.survey();
    this.land = #{ id: this.ids, t: 0.0 };
    this.sheet = "";
    this.pick = ();
    sound("slide");
}

// Whether every piece still holds on, all the way to the heart. Wings and the like take hold of something else when they can
fn holds() {
    let grid = empty_grid();
    let steps = steps();
    let n = this.pieces.len();
    for i in 0..n { grid[this.pieces[i].c] = i; }
    for i in 0..n {
        if !is_end(this.pieces[i].k) { continue; }
        let c = this.pieces[i].c;
        let d = this.pieces[i].d;
        let j = grid[c - steps[d]];
        if j >= 0 && !is_end(this.pieces[j].k) { continue; }
        let found = -1;
        for w in 0..6 { let j = grid[c - steps[w]]; if j >= 0 && !is_end(this.pieces[j].k) { found = w; } }
        if found < 0 { return false; }
        this.pieces[i].d = found;
    }
    let seen = [];
    seen.pad(n, false);
    let front = [this.grid_of_heart()];
    seen[front[0]] = true;
    let at = 0;
    while at < front.len() {
        let c = this.pieces[front[at]].c;
        at += 1;
        for d in 0..6 {
            let j = grid[c + steps[d]];
            if j < 0 || seen[j] { continue; }
            if is_end(this.pieces[j].k) { if this.pieces[j].d == d { seen[j] = true; } continue; }
            seen[j] = true;
            front.push(j);
        }
    }
    !seen.contains(false)
}
fn grid_of_heart() { for i in 0..this.pieces.len() { if this.pieces[i].k == "heart" { return i; } } 0 }

// Takes a piece off, for all it cost
fn take_off(id) {
    let i = this.index_of(id);
    if i < 0 || this.pieces[i].k == "heart" { return false; }
    let was = this.pieces;
    let piece = this.pieces.remove(i);
    if !this.holds() { this.pieces = was; sound("no"); this.say_so("Others hang on to it. Take those off first"); return false; }
    this.coins += piece.paid;
    this.sheet = "";
    this.sel = -1;
    this.survey();
    sound("off");
    true
}
// Puts the piece in hand on a free dock, or changes places with another
fn move_to(c, d) {
    let i = this.index_of(this.hand);
    if i < 0 { this.hand = -1; return; }
    let was = this.pieces;
    let j = this.grid[c];
    if j == i { this.hand = -1; return; }
    let old = this.pieces[i].c;
    let old_way = this.pieces[i].d;
    if j >= 0 { this.pieces[j].c = old; this.pieces[j].d = old_way; if this.pieces[j].k != "heart" { this.pieces[i].d = was[j].d; } }
    else { this.pieces[i].d = d; }
    this.pieces[i].c = c;
    if (j >= 0 && was[j].k == "heart") || !this.holds() { this.pieces = was; sound("no"); this.say_so("That would leave a piece floating off"); return; }
    let id = this.hand;
    this.hand = -1;
    this.survey();
    this.land = #{ id: id, t: 0.0 };
    sound("slide");
}

/* ---- Visitors ---- */

fn bed_of(folk) { content("folk")[folk].room }
// A piece with a free bed for somebody, best first, or -1
fn free_room(folk) {
    let k = this.bed_of(folk);
    let best = -1;
    let most = -1.0;
    for i in 0..this.pieces.len() {
        if this.pieces[i].k != k || this.pieces[i].shut > 0.0 || this.pieces[i].g.len() >= 2 || this.pieces[i].n < most { continue; }
        if this.land != () && this.land.id == this.pieces[i].id { continue; }
        most = this.pieces[i].n;
        best = i;
    }
    best
}
fn beds() { let n = 0; for i in 0..this.pieces.len() { switch this.pieces[i].k { "pod" | "cold" | "float" | "hall" => n += 2, _ => {} } } n }
fn guests() { let n = 0; for i in 0..this.pieces.len() { n += this.pieces[i].g.len(); } n }

fn call_ship() {
    // Whoever has a bed waiting comes, to a port that's free
    let folk = [];
    let all = content("folk");
    for f in 0..all.len() { if all[f].orbit <= this.orbit && this.free_room(f) >= 0 { folk.push(f); if this.sky_now.fans == all[f].id { folk.push(f); folk.push(f); } } }
    if folk.len() == 0 { return false; }
    for i in 0..this.pieces.len() {
        if this.pieces[i].k != "port" || this.pieces[i].shut > 0.0 || this.pieces[i].n < 40.0 { continue; }
        let id = this.pieces[i].id;
        let busy = false;
        for s in this.ships { if s.p == id { busy = true; } }
        if busy { continue; }
        this.ships.push(#{ p: id, f: folk[random(folk.len())], t: 0.0, done: false });
        return true;
    }
    false
}

fn run_ships(seconds) {
    this.due -= seconds;
    if this.due <= 0.0 { this.due = if this.call_ship() { 3.5 } else { 1.0 }; }
    let i = this.ships.len() - 1;
    while i >= 0 {
        this.ships[i].t += seconds;
        if !this.ships[i].done && this.ships[i].t > 3.2 {
            this.ships[i].done = true;
            let f = this.ships[i].f;
            let came = 0;
            for n in 0..2 {
                let room = this.free_room(f);
                if room < 0 { break; }
                came += 1;
                this.ids += 1;
                this.pieces[room].g.push(#{ f: f, n: this.ids, t: 0.0, s: 20.0 + random() * 8.0, w: this.a_wish(f), v: -1 });
            }
            if came > 0 { sound("ding"); }
        }
        if this.ships[i].t > 7.0 { this.ships.remove(i); }
        i -= 1;
    }
}
fn a_wish(f) { let all = []; for k in content("folk")[f].wishes { if content(k).orbit <= this.orbit { all.push(k); } } all[random(all.len())] }

fn pay(i, coins) {
    this.coins += coins;
    this.earned += coins;
    if this.sheet == "" && this.walk == () { let c = this.pieces[i].c; rise_at("+" + coins, at_x(c), at_y(c) + 0.9, at_z(c), 0.042, "gold"); }
}

// Once a second: who leaves, what the workshops made, and what stops
fn tick() {
    let working = #{};
    for i in 0..this.pieces.len() { let k = this.pieces[i].k; if this.pieces[i].shut <= 0.0 && this.pieces[i].n > 30.0 && (working[k] == () || this.pieces[working[k]].n < this.pieces[i].n) { working[k] = i; } }
    for i in 0..this.pieces.len() {
        if this.pieces[i].shut > 0.0 { continue; }
        let k = this.pieces[i].k;
        if k == "workshop" && (this.beat_count() + this.pieces[i].id) % 6 == 0 { this.pay(i, (1.0 + 3.0 * this.pieces[i].n / 80.0).to_int()); }
        let j = this.pieces[i].g.len() - 1;
        while j >= 0 {
            this.pieces[i].g[j].t += 1.0;
            let g = this.pieces[i].g[j];
            // (In the middle of the stay they go to see what they came for, when it's there and works)
            if this.pieces[i].g[j].v < 0 && g.t < g.s * 0.7 { let place = working[g.w]; if place != () { this.pieces[i].g[j].v = this.pieces[place].id; } }
            if g.t >= g.s {
                let folk = content("folk")[g.f];
                let n = this.pieces[i].n;
                let coins = folk.pays * (0.25 + n * n / 7000.0);
                if this.pieces[i].g[j].v >= 0 { coins += folk.pays * 0.4; }
                if this.sky_now.fans == folk.id { coins *= 1.5; }
                this.pieces[i].g.remove(j);
                this.served[folk.id] = (this.served[folk.id] ?? 0) + 1;
                this.all += 1;
                this.pay(i, max(coins.to_int(), 1));
            }
            j -= 1;
        }
    }
    // The heart always brings in a little, so there's a way on from anywhere
    if this.beat_count() % 5 == 0 { this.coins += 2; }
    // Something stops now and then, and what sits badly much sooner
    let bad = [];
    let any = [];
    let shut = 0;
    for i in 1..this.pieces.len() { if this.pieces[i].shut > 0.0 { shut += 1; } else { any.push(i); if this.pieces[i].why != "" { bad.push(i); } } }
    if this.pieces.len() > 5 && this.land == () { this.trouble += 1.0 + min(bad.len(), 6) * 0.6; }
    if this.trouble > setting("trouble") && shut < 3 && any.len() > 0 {
        this.trouble = 0.0;
        let i = if bad.len() > 0 { pick(bad) } else { pick(any) };
        this.pieces[i].shut = setting("crew_seconds");
        sound("sad");
        this.survey();
    }
}

fn mend(i, coins) {
    this.pieces[i].shut = 0.0;
    this.survey();
    if coins > 0 { this.fixed += 1; this.pay(i, coins); sound("goal"); }
}

/* ---- Callers (see callers.rhai) ---- */

fn can_call() { this.sheet == "" && this.walk == () && this.hand < 0 && this.fly <= 0.0 }
fn caller_ready() { this.goal > 1 || this.orbit > 0 }
fn caller_words(what, n) { if what == "calm" { ["check", "No repairs"] } else { ["star", "Half-price piece"] } }
fn caller_gives(what, n) {
    if what != "calm" { this.deal = 0.5; return; }
    // Whatever stopped goes again, and nothing else does for a good while
    for i in 0..this.pieces.len() { this.pieces[i].shut = 0.0; }
    this.trouble = -1.0 * n;
    this.survey();
}

/* ---- Goals and orbits ---- */

fn orbit_of(n) {
    let all = content("orbits");
    if n < all.len() { return all[n]; }
    // Past the last one, every orbit is another world, made from its number: each has something odd about it, and is
    // loved by one sort of visitor. (What it asks for stops growing where a full station can still do it)
    let looks = content("far_looks");
    let look = looks[(n * 5 + 2) % looks.len()];
    let names = content("far_names");
    look.name = names[0][(n * 7) % names[0].len()] + names[1][(n * 3 + n / 5) % names[1].len()];
    look.seed = n * 3 + 1;
    let m = n - all.len();
    let odd = content("odd")[m % content("odd").len()];
    let fans = content("folk")[(m * 2 + 3) % content("folk").len()];
    look.odd = odd.id;
    look.fans = fans.id;
    let first = #{ what: odd.what, n: odd.n, says: odd.says, pay: 500 + m * 80 };
    let many = min(12 + m * 2, 30);
    look.goals = [
        first,
        #{ what: "folk", k: fans.id, n: many, says: "Welcome " + many + " " + fans.name + ", who love it here", pay: 500 + m * 80 },
        if m % 2 == 0 { #{ what: "all", n: min(90 + m * 10, 240), says: "Welcome " + min(90 + m * 10, 240) + " visitors here", pay: 600 + m * 100 } } else { #{ what: "guests", n: min(12 + m, 15), says: "Have " + min(12 + m, 15) + " visitors at once", pay: 600 + m * 100 } },
        #{ what: "cheer", n: 72, says: "Get the station's cheer to 72", pay: 700 + m * 100 }
    ];
    look
}
fn goal_now() { let all = this.sky_now.goals; if this.goal < all.len() { all[this.goal] } else { () } }
fn goal_at(goal) {
    switch goal.what {
        "have" => this.count_of(goal.k),
        "all" => this.all,
        "folk" => this.served[goal.k] ?? 0,
        "size" => this.pieces.len(),
        "guests" => this.guests(),
        "cheer" => this.cheer.to_int(),
        "power" => this.have - this.need,
        "cool" => this.cool - this.heat,
        "night" => this.night - this.need,
        "well" => { let n = 0; for i in 0..this.pieces.len() { if this.pieces[i].why == "" && this.pieces[i].shut <= 0.0 { n += 1; } } n }
        _ => 0
    }
}
fn check_goal() {
    let goal = this.goal_now();
    if goal == () || this.land != () || this.goal_at(goal) < goal.n { return; }
    this.goal += 1;
    this.coins += goal.pay;
    rise("+" + goal.pay, 0.5, 0.3, 0.07, "gold");
    burst(0.5, 0.17, "gold", 20);
    if this.goal_now() == () { sound("star"); fireworks(["gold", "hero", "f1", "f2"], 0.5); this.sheet = ""; this.hand = -1; this.tell("ready" + (this.orbit + 1)); } else { sound("goal"); }
}
fn begin_flight() { if this.fly > 0.0 || this.goal_now() != () { return; } this.fly = 0.001; this.sheet = ""; this.hand = -1; this.walk = (); this.ships = []; this.new_sky = false; sound("fly"); }
fn new_orbit() {
    this.orbit += 1;
    this.goal = 0;
    this.all = 0;
    this.served = #{};
    this.sky_now = orbit_of(this.orbit);
    this.t = 0.0;
    this.rise = 0.0;
    this.sun_time = 0.0;
    this.trouble = 0.0;
    this.new_sky = true;
    this.survey();
}

/* ---- Looking ---- */

// How much of the scene is seen across, one away from the camera
fn spread() { 0.728 }
fn sheet_top() { switch this.sheet { "build" => 1.575 - 0.115 - ((kinds_rows(this.kinds().len())) * 0.2), "piece" => 1.1, _ => 1.44 } }
fn kinds_rows(n) { let per = in_row(n); (n + per - 1) / per }
fn in_row(n) { if n > 12 { 5 } else { 4 } }

// Moves the camera on toward what it should show: the whole station, or the piece or dock a sheet is about
fn see(part) {
    let to = [0.0, 0.0, 0.0];
    let far = 0.0;
    let c = -1;
    if this.sheet == "build" && this.pick != () { c = this.pick[0]; } else if this.sheet == "piece" { let i = this.index_of(this.sel); if i >= 0 { c = this.pieces[i].c; } }
    if c >= 0 { to = [at_x(c), at_y(c), at_z(c)]; far = if this.sheet == "piece" { 9.0 } else { 11.0 }; }
    else {
        if this.stale || this.size == () {
            // The middle of it all, and how far out it reaches from there
            let low = [99.0, 99.0, 99.0];
            let high = [-99.0, -99.0, -99.0];
            for i in 0..this.pieces.len() {
                let p = this.pieces[i].c;
                let at = [at_x(p), at_y(p), at_z(p)];
                for n in 0..3 { low[n] = min(low[n], at[n]); high[n] = max(high[n], at[n]); }
            }
            let mid = [(low[0] + high[0]) / 2.0, (low[1] + high[1]) / 2.0, (low[2] + high[2]) / 2.0];
            let reach = 0.0;
            for i in 0..this.pieces.len() { let p = this.pieces[i].c; reach = max(reach, (at_x(p) - mid[0]) ** 2 + (at_y(p) - mid[1]) ** 2 + (at_z(p) - mid[2]) ** 2); }
            this.size = [mid, reach.sqrt()];
        }
        to = this.size[0];
        far = max((this.size[1] + 1.7) * 1.8 / spread(), 12.5);
    }
    let up = (0.8 - (0.21 + this.sheet_top()) / 2.0) * spread() * far;
    for n in 0..3 { this.mid[n] += (to[n] - this.mid[n]) * part; }
    this.far += (far - this.far) * part;
    this.up += (up - this.up) * part;
    abs(this.far - far) + abs(this.up - up) + abs(this.mid[0] - to[0]) + abs(this.mid[1] - to[1]) + abs(this.mid[2] - to[2]) > 0.01
}

// Sets the camera. `up` is how far the station is moved up the view, to leave room for a sheet
fn aim() {
    let y = this.yaw / 57.2958;
    let p = this.pitch / 57.2958;
    let back = [y.sin() * p.cos(), p.sin(), y.cos() * p.cos()];
    let top = [-y.sin() * p.sin() * this.up, p.cos() * this.up, -y.cos() * p.sin() * this.up];
    let x = this.mid[0] - top[0];
    let h = this.mid[1] - top[1];
    let z = this.mid[2] - top[2];
    camera(x + back[0] * this.far, h + back[1] * this.far, z + back[2] * this.far, x, h, z, 40);
    back
}

// Which docks and pieces can be seen, and where: [cell, x, y, how near, the piece it's on (or -1 for a piece), way, how well the piece in hand would do]
fn find_marks() {
    let back = this.aim();
    let steps = steps();
    let marks = [];
    let total = this.far;
    let fx = this.mid[0] + back[0] * total;
    let fy = this.mid[1] + back[1] * total;
    let fz = this.mid[2] + back[2] * total;
    // (The nearest side of the cells between a dock and the player)
    let side = if abs(back[0]) > abs(back[2]) { if back[0] > 0.0 { 0 } else { 1 } } else if back[2] > 0.0 { 4 } else { 5 };
    let slant = if abs(back[0]) > abs(back[2]) { if back[2] > 0.0 { 4 } else { 5 } } else if back[0] > 0.0 { 0 } else { 1 };
    let held = if this.hand >= 0 { let i = this.index_of(this.hand); if i >= 0 { this.pieces[i].k } else { "" } } else { "" };
    let used = #{};
    for dock in this.docks {
        let x = dock[6];
        let y = dock[7];
        let z = dock[8];
        let facing = (dock[3] * (fx - x) + dock[4] * (fy - y) + dock[5] * (fz - z)) / total;
        if facing < 0.12 { continue; }
        let to = dock[0];
        // (Hidden behind what's nearer)
        if this.grid[to + steps[side]] >= 0 && this.grid[to + steps[slant]] >= 0 { continue; }
        if this.grid[to + steps[side]] >= 0 && facing < 0.5 { continue; }
        let key = "" + to;
        let old = used[key];
        if old != () { if marks[old][6] >= facing { continue; } }
        let at = on_screen(x, y, z);
        if at == () || at.x < 0.03 || at.x > 0.97 || at.y < 0.23 { continue; }
        let mark = [to, at.x, at.y, total / at.far, dock[1], dock[2], facing, -1.0];
        if old != () { marks[old] = mark; } else { used[key] = marks.len(); marks.push(mark); }
    }
    if held != "" { for i in 0..marks.len() { marks[i][7] = this.try_out(held, marks[i][0], marks[i][5]); } }
    this.marks = marks;
    this.stale = false;
}
// Where a piece is seen
fn seen_at(i) { let c = this.pieces[i].c; on_screen(at_x(c), at_y(c), at_z(c)) }

/* ---- What can be pressed ---- */

// Docks and pieces are pressed anywhere (on_press), and dragging turns the station, so only buttons are spots.
fn bar_y() { 1.452 }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.away != () { return card_spots([["take", "Collect"]]); }
    if this.asking() { return this.caller_spots(); }
    if this.fly > 0.0 { return []; }
    if this.walk != () { return [#{ id: "crew", x: 0.2, y: bar_y(), w: 0.6, h: 0.115, label: "Leave it to the crew" }]; }
    if this.hand >= 0 { return [#{ id: "back", x: 0.3, y: bar_y(), w: 0.4, h: 0.115, label: "Put it back" }]; }
    let all = [];
    if this.sheet == "" {
        let what = this.first_thing();
        if what[0] == "fly" { all.push(#{ id: "fly", x: 0.03, y: bar_y(), w: 0.72, h: 0.125, label: "Fly on to the next orbit" }); }
        else if what[0] != "" { all.push(#{ id: what[0], x: 0.03, y: bar_y(), w: 0.72, h: 0.125, label: what[2] + ": " + what[3] }); }
        all.push(#{ id: "fast", x: 0.77, y: bar_y(), w: 0.2, h: 0.125, label: if this.fast { "Normal speed" } else { "Go faster" } });
        let caller = this.caller_button(0.864, 0.24); if caller != () { all.push(caller); }
        return all;
    }
    let top = this.sheet_top();
    if this.sheet == "build" {
        let list = this.kinds();
        let per = in_row(list.len());
        let w = 0.938 / per;
        for i in 0..list.len() {
            let about = content(list[i]);
            all.push(#{ id: "make " + list[i], x: 0.035 + (i % per) * w, y: top + 0.105 + (i / per) * 0.2, w: w - 0.009, h: 0.19, label: about.name + ", " + counted(this.cost_of(list[i]), "coin") + ". " + this.about_of(list[i]) });
        }
    } else if this.sheet == "piece" {
        let i = this.index_of(this.sel);
        if i >= 0 && this.pieces[i].k != "heart" {
            all.push(#{ id: "move", x: 0.05, y: 1.45, w: 0.28, h: 0.11, label: "Move it" });
            all.push(#{ id: "off", x: 0.345, y: 1.45, w: 0.32, h: 0.11, label: "Take it off, for " + counted(this.pieces[i].paid, "coin") + " back" });
            if this.pieces[i].shut > 0.0 { all.push(#{ id: "fix", x: 0.68, y: 1.45, w: 0.27, h: 0.11, label: "Send a goo out to fix it" }); }
        }
    }
    all.push(#{ id: "close", x: 0.85, y: top + 0.012, w: 0.12, h: 0.09, label: "Close" });
    all
}
// The one thing that matters most now: ["fly", "fix", "why", or "", the piece, its name, what's the matter]
fn first_thing() {
    if this.goal_now() == () { return ["fly", -1, "", ""]; }
    for i in 0..this.pieces.len() { if this.pieces[i].shut > 0.0 { return ["fix", this.pieces[i].id, content(this.pieces[i].k).name, "Send a goo out to fix it"]; } }
    let i = if this.worst < 0 { -1 } else { this.index_of(this.worst) };
    if i >= 0 { return ["why", this.worst, content(this.pieces[i].k).name, this.pieces[i].why]; }
    ["", -1, "", ""]
}

fn on_spot(id) {
    this.keys = false;
    this.rest = 0.0;
    if this.talk_spot(id) { return "keep"; }
    if this.caller_spot(id) { return "keep"; }
    let at = id.split(" ");
    switch at[0] {
        "take" => { this.take_away(); }
        "fast" => { this.fast = !this.fast; sound("tap"); }
        "make" => this.build(at[1]),
        "close" => { this.sheet = ""; this.pick = (); this.sel = -1; sound("tap"); }
        "why" => { let what = this.first_thing(); if what[1] < 0 { return false; } this.open_piece(what[1]); }
        "fix" => { let what = this.first_thing(); let one = if this.sheet == "piece" { this.sel } else { what[1] }; if one < 0 { return false; } this.go_out(one); }
        "fly" => { this.begin_flight(); }
        "move" => { this.hand = this.sel; this.sheet = ""; this.sel = -1; this.stale = true; sound("tap"); }
        "back" => { this.hand = -1; this.stale = true; sound("tap"); }
        "off" => { this.take_off(this.sel); }
        "crew" => { this.walk = (); sound("tap"); }
        _ => return false
    }
    "keep"
}
fn open_piece(id) { this.sel = id; this.sheet = "piece"; this.pick = (); sound("tap"); }
fn open_dock(c, d) {
    this.pick = [c, 0, d];
    this.sheet = "build";
    this.sel = -1;
    this.fits = #{};
    for k in this.kinds() { this.fits[k] = this.try_out(k, c, d); }
    sound("tap");
}

// A dock or a piece was chosen
fn choose(c, d) {
    let j = this.grid[c];
    if this.hand >= 0 { this.move_to(c, d); this.stale = true; return; }
    if j >= 0 { this.open_piece(this.pieces[j].id); } else if j == -1 { this.open_dock(c, d); }
}

fn on_press(x, y) {
    if this.away != () || this.asking() || this.fly > 0.0 { this.from = (); return false; }
    this.rest = 0.0;
    if this.walk != () { this.finger = [x, y]; return "keep"; }
    if y < 0.21 || y > this.sheet_top() { this.from = (); return false; }
    this.from = [x, y, this.yaw, this.pitch, false, x, y];
    this.spin = 0.0;
    this.dip = 0.0;
    "keep"
}
fn on_move(x, y) {
    if this.walk != () { this.finger = [x, y]; return "keep"; }
    if this.from == () { return false; }
    let dx = x - this.from[0];
    let dy = y - this.from[1];
    if !this.from[4] && abs(dx) + abs(dy) < 0.024 { return false; }
    this.from[4] = true;
    this.yaw = this.from[2] - dx * 190.0;
    this.pitch = limit(this.from[3] + dy * 120.0, -38.0, 72.0);
    this.spin = this.spin * 0.6 - (x - this.from[5]) * 190.0 * 12.0;
    this.dip = this.dip * 0.6 + (y - this.from[6]) * 120.0 * 12.0;
    this.from[5] = x;
    this.from[6] = y;
    this.stale = true;
    "keep"
}
fn on_release(x, y) {
    if this.walk != () { this.finger = (); return "keep"; }
    if this.from == () { return false; }
    let moved = this.from[4];
    this.from = ();
    if moved { return "keep"; }
    this.spin = 0.0;
    this.dip = 0.0;
    this.keys = false;
    // The closest dock, or else the piece under the finger
    if this.stale { this.find_marks(); }
    let best = ();
    let near = 0.05;
    for m in this.marks { let far = distance(x, y, m[1], m[2]); if far < near { near = far; best = m; } }
    if best != () { this.choose(best[0], best[5]); return "keep"; }
    this.aim();
    let found = -1;
    let front = 999.0;
    for i in 0..this.pieces.len() {
        let at = this.seen_at(i);
        if at == () { continue; }
        if distance(x, y, at.x, at.y) < 0.95 / (spread() * at.far) && at.far < front { front = at.far; found = i; }
    }
    if found >= 0 { this.choose(this.pieces[found].c, 0); }
    else if this.sheet != "" { this.sheet = ""; this.pick = (); this.sel = -1; sound("tap"); }
    "keep"
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() || this.fly > 0.0 { return false; }
    if this.away != () { if key == "Enter" || key == " " { this.take_away(); return true; } return false; }
    if this.can_call() && this.caller_key(key) { return true; }
    if this.asking() { return false; }
    this.rest = 0.0;
    if this.walk != () { if key == "Backspace" || key == "Escape" { this.walk = (); return true; } return key == "ArrowUp" || key == "ArrowDown" || key == "ArrowLeft" || key == "ArrowRight"; }
    switch key {
        "Backspace" | "Escape" => {
            if this.hand >= 0 { this.hand = -1; this.stale = true; sound("tap"); return true; }
            if this.sheet == "" { return false; }
            this.sheet = ""; this.pick = (); this.sel = -1; sound("tap");
            return true;
        }
        "q" => { this.spin = -190.0; return true; }
        "e" => { this.spin = 190.0; return true; }
        "f" => { this.fast = !this.fast; sound("tap"); return true; }
        _ => {}
    }
    if this.sheet != "" { return false; }
    if key == "Enter" || key == " " {
        if !this.keys || this.cur < 0 { this.keys = true; this.point(0.0, 0.0); return true; }
        for m in this.marks { if m[0] == this.cur { this.choose(m[0], m[5]); return true; } }
        if this.grid[this.cur] >= 0 { this.choose(this.cur, 0); }
        return true;
    }
    let way = switch key { "ArrowLeft" => [-1.0, 0.0], "ArrowRight" => [1.0, 0.0], "ArrowUp" => [0.0, -1.0], "ArrowDown" => [0.0, 1.0], _ => return false };
    this.keys = true;
    this.point(way[0], way[1]);
    true
}
// Goes on to the next dock or piece that way on the screen, and turns the station when there's none
fn point(dx, dy) {
    if this.stale { this.find_marks(); }
    this.aim();
    let all = [];
    for m in this.marks { all.push([m[0], m[1], m[2]]); }
    for i in 0..this.pieces.len() { let at = this.seen_at(i); if at != () { all.push([this.pieces[i].c, at.x, at.y]); } }
    let here = [0.5, 0.75];
    for a in all { if a[0] == this.cur { here = [a[1], a[2]]; } }
    let best = -1;
    let least = 9.0;
    for a in all {
        if a[0] == this.cur || a[2] < 0.23 || a[2] > 1.43 || a[1] < 0.0 || a[1] > 1.0 { continue; }
        let x = a[1] - here[0];
        let y = a[2] - here[1];
        let along = x * dx + y * dy;
        if (dx != 0.0 || dy != 0.0) && along < 0.012 { continue; }
        let far = if dx == 0.0 && dy == 0.0 { distance(x, y, 0, 0) } else { along + abs(x * dy - y * dx) * 2.2 };
        if far < least { least = far; best = a[0]; }
    }
    if best >= 0 && least < 0.6 { this.cur = best; }
    else if dx != 0.0 { this.spin = dx * 150.0; } else { this.dip = -dy * 90.0; }
}

/* ---- Out on a line ---- */

// Somebody floats out to fix a piece. The crew does it too, only later
fn go_out(id) {
    let i = this.index_of(id);
    if i < 0 || this.pieces[i].shut <= 0.0 { return; }
    this.sheet = "";
    this.sel = -1;
    this.pick = ();
    this.keys = false;
    this.finger = ();
    let bits = [];
    for n in 0..5 { bits.push([0.14 + random() * 0.72, 0.36 + random() * 0.92, n]); }
    this.walk = #{ id: id, x: -1.0, y: 0.0, vx: 0.0, vy: 0.0, bits: bits, got: 0, time: 0.0 };
    sound("whoosh");
}
fn float_on(seconds) {
    this.aim();
    let i = this.index_of(this.walk.id);
    if i < 0 || this.pieces[i].shut <= 0.0 { this.walk = (); return; }
    let home = this.seen_at(this.grid_of_heart());
    let goal = this.seen_at(i);
    if home == () || goal == () { return; }
    let w = this.walk;
    w.time += seconds;
    if w.x < 0.0 { w.x = home.x; w.y = home.y; w.vy = -0.12; }
    let push = [0.0, 0.0];
    if this.finger != () {
        let x = this.finger[0] - w.x;
        let y = this.finger[1] - w.y;
        let far = max(distance(x, y, 0, 0), 0.05);
        push = [x / far, y / far];
    }
    if held("ArrowLeft") { push[0] -= 1.0; }
    if held("ArrowRight") { push[0] += 1.0; }
    if held("ArrowUp") { push[1] -= 1.0; }
    if held("ArrowDown") { push[1] += 1.0; }
    w.vx = (w.vx + push[0] * 0.75 * seconds) * (1.0 - 0.7 * seconds);
    w.vy = (w.vy + push[1] * 0.75 * seconds) * (1.0 - 0.7 * seconds);
    w.x += w.vx * seconds;
    w.y += w.vy * seconds;
    if w.x < 0.06 { w.x = 0.06; w.vx = abs(w.vx) * 0.6; }
    if w.x > 0.94 { w.x = 0.94; w.vx = -abs(w.vx) * 0.6; }
    if w.y < 0.28 { w.y = 0.28; w.vy = abs(w.vy) * 0.6; }
    if w.y > 1.4 { w.y = 1.4; w.vy = -abs(w.vy) * 0.6; }
    let n = w.bits.len() - 1;
    while n >= 0 {
        if distance(w.x, w.y, w.bits[n][0], w.bits[n][1]) < 0.075 { burst(w.bits[n][0], w.bits[n][1], "gold", 10); sound("bit"); w.got += 1; w.bits.remove(n); }
        n -= 1;
    }
    if distance(w.x, w.y, goal.x, goal.y) < 0.085 && w.time > 0.4 {
        let coins = 8 + this.orbit * 6 + w.got * (2 + this.orbit);
        burst(goal.x, goal.y, "good", 24);
        this.walk = ();
        this.finger = ();
        this.mend(i, coins);
        this.say_so(if w.got > 0 { "Fixed! " + counted(coins, "coin") + ", with " + w.got + if w.got == 1 { " star" } else { " stars" } } else { "Fixed! " + counted(coins, "coin") });
        return;
    }
    this.walk = w;
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if (this.finger != () || this.from != ()) && fingers().len() == 0 { this.finger = (); this.from = (); }
    // (Pieces set down by a guide or a test, all at once)
    if this.redo { this.redo = false; this.survey(); }
    this.time += seconds;
    this.note_frame(seconds);
    // The station goes on turning a little after a drag
    if this.from == () && (this.spin != 0.0 || this.dip != 0.0) {
        this.yaw += this.spin * seconds;
        this.pitch = limit(this.pitch + this.dip * seconds, -38.0, 72.0);
        let slow = max(1.0 - seconds * 4.5, 0.0);
        this.spin *= slow;
        this.dip *= slow;
        if abs(this.spin) + abs(this.dip) < 1.5 { this.spin = 0.0; this.dip = 0.0; }
        this.stale = true;
    }
    if this.fly > 0.0 { this.flying(seconds); }
    this.shine(seconds);
    this.welcome_back();
    let talking = this.talk_frame(seconds);
    if this.see(min(seconds * 6.0, 1.0)) || this.stale { this.find_marks(); }
    if talking || this.away != () || this.fly > 0.0 || (this.can_call() && this.callers_frame(seconds)) { return true; }
    this.rest += seconds;
    if this.land != () {
        this.land.t += seconds;
        if this.land.t >= 0.6 {
            let i = this.index_of(this.land.id);
            this.land = ();
            this.v += 1;
            if i >= 0 {
                sound("clunk");
                shake(0.22);
                this.aim();
                let at = this.seen_at(i);
                if at != () { burst(at.x, at.y, kind_color(this.pieces[i].k), 16); }
            }
        }
    }
    if this.walk != () { this.float_on(seconds); }
    let times = if this.fast && this.walk == () { 3 } else { 1 };
    this.go_on_by(seconds * times);
    true
}

fn go_on_by(seconds) {
    this.run_ships(seconds);
    let mended = false;
    // (Counted by survey, so a station that all works costs nothing to look over)
    if this.stopped > 0 { for i in 0..this.pieces.len() {
        if this.pieces[i].shut > 0.0 { this.pieces[i].shut -= seconds; if this.pieces[i].shut <= 0.0 { mended = true; } }
    } }
    if mended { this.survey(); this.say_so("The crew got it going again"); }
    this.t += seconds;
    this.beat += seconds;
    while this.beat >= 1.0 { this.beat -= 1.0; this.beats = this.beats + 1; this.tick(); this.check_goal(); }
    this.clock_day(seconds);
}
fn beat_count() { this.beats }
fn clock_day(seconds) {
    this.day_time = this.day_time + seconds;
    if this.day_time < setting("day_seconds") { return; }
    this.day_time -= setting("day_seconds");
    this.day += 1;
    this.last_day = this.earned;
    this.earned = 0;
    this.avg = if this.avg == 0.0 { this.last_day * 1.0 } else { this.avg * 0.5 + this.last_day * 0.5 };
}

fn flying(seconds) {
    this.fly += seconds;
    if this.fly > 1.7 && !this.new_sky { this.new_orbit(); }
    if this.fly > 3.4 { this.fly = 0.0; this.tell("orbit" + (this.orbit + 1)); this.tell_odd(); }
}

// The first time a world is dim, hot, windy, or long in the dark, Tock says what that means
fn tell_odd() {
    let part = "odd " + this.odd();
    if this.odd() == "" || this.told.contains(part) { return; }
    if this.talking() { this.told.push(part); this.talk += content("tale")[part]; } else { this.tell(part); }
}

// Where the sun is: it comes up over the planet's edge when an orbit begins, and then goes around. From the fourth
// orbit on it goes down again, for the night
fn shine(seconds) {
    if this.fly <= 0.0 || this.new_sky { this.rise = min(this.rise + seconds / 26.0, 1.0); }
    this.sun_time -= seconds;
    if this.sun_time > 0.0 { return; }
    // (In small steps once it's up, so what stands still can be kept as a picture on slow devices)
    this.sun_time = if this.rise < 1.0 { 0.0 } else { 0.8 };
    let up = 1.0 - (1.0 - this.rise) ** 2;
    let part = this.t / setting("day_seconds");
    let high = 46.0 + 8.0 * (part * 6.283).sin();
    if this.has_nights() { high = 12.0 + 48.0 * (part * 6.283 + 0.8).sin(); }
    let e = (-25.0 + (high + 25.0) * up) / 57.2958;
    let a = (196.0 + 10.0 + 170.0 * up + part * 90.0) / 57.2958;
    this.sun = [a.sin() * e.cos(), e.sin(), a.cos() * e.cos()];
    this.bright = limit((e * 57.2958 + 31.0) / 14.0, 0.0, 1.0);
}

fn finished() { false }
fn status() { this.sky_now.name + ", " + counted(this.pieces.len(), "piece") + ", " + this.guests() + if this.guests() == 1 { " visitor" } else { " visitors" } }

/* ---- Pieces, each made once ---- */

fn kind_color(k) { if k == "heart" { "hero" } else { content(k).color } }
// A can on its side, along X
fn pipe(x, y, z, w, long, color, top) { solid_can(#{ x: x, y: y, z: z, w: w, h: long, top: top, roll: 90, color: color }); }

// A round room with glass all the way around, and light coming up from its floor
fn room(c, how) {
    let on = how > 0;
    solid_can(#{ x: 0, y: -0.64, z: 0, w: 1.5, h: 0.3, round: 0.09, color: "hull" });
    put_can(0, -0.47, 0, 1.6, 0.11, c);
    if on { solid_can(#{ x: 0, y: -0.405, z: 0, w: 1.4, h: 0.03, color: "lampglow", look: "glow" }); } else { put_can(0, -0.405, 0, 1.4, 0.03, "off"); }
    solid_can(#{ x: 0, y: 0.02, z: 0, w: 1.5, h: 0.9, color: glass_color(how), look: if how == 2 { "glow" } else { "plain" } });
    for i in 0..4 { let a = i * 1.5708 + 0.785; put_can(a.sin() * 0.73, 0.02, a.cos() * 0.73, 0.075, 0.9, "hull"); }
    put_can(0, 0.5, 0, 1.6, 0.11, c);
    solid_can(#{ x: 0, y: 0.66, z: 0, w: 1.5, h: 0.28, round: 0.09, top: 0.84, color: "hull" });
}

// How: 0 for stopped, 1 for on, and 2 for on at night, with light in the windows
fn glass_color(how) { ["glassoff", "glass", "glassnight"][how] }
fn piece_model(k, how) {
    let name = k + how;
    if !model(name) { return name; }
    let on = how > 0;
    switch k {
        "heart" => {
            room("hero", how);
            solid_can(#{ x: 0.36, y: 0.98, z: -0.3, w: 0.05, h: 0.5, color: "steel" }); put_lamp(0.36, 1.26, -0.3, 0.13, "gold");
            solid_can(#{ x: -0.36, y: 0.9, z: 0.24, w: 0.16, h: 0.2, top: 3.4, tilt: 24, roll: -20, color: "light" });
            put_box(0, -0.24, -0.5, 0.9, 0.3, 0.22, "hero2", 0.05); solid_block(#{ x: 0, y: -0.02, z: -0.56, w: 0.7, h: 0.28, d: 0.06, color: "screen", look: "glow" });
        }
        "pod" => {
            room("podc", how);
            solid_block(#{ x: 0, y: -0.28, z: -0.3, w: 1.0, h: 0.16, d: 0.5, round: 0.07, color: "quilt" }); put_box(-0.3, -0.17, -0.34, 0.3, 0.1, 0.34, "light", 0.05);
            put_lamp(0.4, 0.86, 0.32, 0.2, "moon"); put_ball(0.47, 0.9, 0.38, 0.13, "podc");
        }
        "cold" => {
            room("coldc", how);
            solid_can(#{ x: 0, y: -0.36, z: 0, w: 1.36, h: 0.08, round: 0.03, color: "snow" });
            for i in 0..7 { let a = i * 0.9; let h = 0.2 + (i % 3) * 0.1; solid_can(#{ x: a.sin() * 0.56, y: 0.45 - h / 2.0, z: a.cos() * 0.56, w: 0.13, h: h, roll: 180, top: 0.05, color: "ice" }); }
            for i in 0..5 { let a = i * 1.257 + 0.4; solid_ball(#{ x: a.sin() * 0.5, y: 0.8, z: a.cos() * 0.5, w: 0.42, h: 0.18, d: 0.42, color: "snow" }); }
            solid_block(#{ x: -0.36, y: -0.2, z: -0.36, w: 0.28, h: 0.28, d: 0.28, turn: 20, round: 0.03, color: "ice", look: "jelly" });
        }
        "float" => {
            solid_ball(#{ x: 0, y: 0, z: 0, size: 1.68, color: glass_color(how) });
            put_can(0, -0.8, 0, 0.8, 0.16, "hull"); put_can(0, 0.8, 0, 0.8, 0.16, "hull"); put_can(0, 0.72, 0, 0.94, 0.1, "floatc"); put_can(0, -0.72, 0, 0.94, 0.1, "floatc");
            if on { solid_can(#{ x: 0, y: -0.66, z: 0, w: 0.76, h: 0.03, color: "lampglow", look: "glow" }); }
            for i in 0..12 { let a = i * 0.5236; solid_block(#{ x: a.sin() * 0.71, y: -0.48, z: a.cos() * 0.71, w: 0.39, h: 0.13, d: 0.07, turn: i * 30, round: 0.03, color: if i % 2 == 0 { "floatc" } else { "light" } }); }
            put_ball(0.3, 0.3, -0.3, 0.16, "gold"); put_ball(-0.4, -0.3, -0.25, 0.12, "coldc");
        }
        "hall" => {
            room("hallc", how);
            solid_can(#{ x: 0, y: -0.33, z: 0, w: 1.1, h: 0.14, color: "gold" });
            for i in 0..4 { let a = i * 90; let r = a / 57.2958; solid_can(#{ x: r.sin() * 0.62, y: 0.93, z: r.cos() * 0.62, w: 0.16, h: 0.42, top: 2.8, turn: a, tilt: 62, color: "gold" }); }
            put_can(0, 0.86, 0, 0.7, 0.14, "hallc");
            solid_star(#{ x: 0, y: 0.08, z: -0.62, w: 0.5, h: 0.5, d: 0.08, color: "gold" });
        }
        "garden" => {
            solid_can(#{ x: 0, y: -0.64, z: 0, w: 1.5, h: 0.3, round: 0.09, color: "hull" });
            put_can(0, -0.47, 0, 1.62, 0.12, "gardenc");
            solid_can(#{ x: 0, y: -0.38, z: 0, w: 1.46, h: 0.12, color: "grass", look: "grass" });
            solid_tree(#{ x: -0.16, y: -0.36, z: -0.2, w: 0.74, h: 0.98, color: "leaves", trunk: "trunk", seed: 4 });
            for i in 0..6 { let a = i * 1.05 + 0.3; let x = a.sin() * 0.52; let z = a.cos() * 0.52; put_can(x, -0.22, z, 0.03, 0.2, "leaves"); put_ball(x, -0.1, z, 0.14, ["rose", "gold", "light", "f2", "rose", "podc"][i]); }
            solid_ball(#{ x: 0, y: -0.42, z: 0, w: 1.56, h: 2.5, d: 1.56, color: glass_color(how) });
            if on { put_lamp(0.42, -0.3, 0.1, 0.12, "lampglow"); }
        }
        "kitchen" => {
            room("kitchenc", how);
            for i in 0..12 { let a = i * 0.5236; solid_ball(#{ x: a.sin() * 0.76, y: 0.44, z: a.cos() * 0.76, w: 0.38, h: 0.26, d: 0.38, color: if i % 2 == 0 { "light" } else { "kitchenc" } }); }
            solid_can(#{ x: 0, y: -0.24, z: -0.2, w: 0.86, h: 0.3, color: "kitchen2" }); put_can(0, -0.07, -0.2, 0.96, 0.06, "light");
            put_can(-0.2, 0.06, -0.26, 0.28, 0.2, "steel"); put_can(0.2, -0.01, -0.16, 0.3, 0.05, "light"); put_ball(0.2, 0.05, -0.16, 0.17, "gold"); put_ball(0.24, 0.14, -0.16, 0.08, "rose");
            solid_can(#{ x: 0.36, y: 0.94, z: -0.26, w: 0.24, h: 0.36, color: "steel" }); put_can(0.36, 1.14, -0.26, 0.34, 0.07, "kitchenc");
        }
        "workshop" => {
            room("workc", how);
            for i in 0..10 { let a = i * 0.6283; solid_block(#{ x: a.sin() * 0.82, y: 0.5, z: a.cos() * 0.82, w: 0.24, h: 0.2, d: 0.26, turn: i * 36, round: 0.03, color: "workc" }); }
            put_box(0, -0.24, -0.3, 0.96, 0.32, 0.4, "work2", 0.05); put_box(0.2, -0.02, -0.3, 0.4, 0.14, 0.24, "steel", 0.03); solid_block(#{ x: -0.26, y: 0.04, z: -0.3, w: 0.1, h: 0.34, d: 0.1, roll: 24, color: "trunk" }); put_box(-0.2, 0.2, -0.3, 0.26, 0.13, 0.14, "steel", 0.03);
            for s in [-1, 1] { put_can(s * 0.34, 0.96, -0.1, 0.2, 0.42, "steel"); put_can(s * 0.34, 1.18, -0.1, 0.27, 0.08, "f1"); }
        }
        "lookout" => {
            solid_can(#{ x: 0, y: 0.64, z: 0, w: 1.4, h: 0.32, round: 0.09, color: "hull" }); put_can(0, 0.46, 0, 1.6, 0.12, "lookc");
            solid_can(#{ x: 0, y: 0.37, z: 0, w: 1.4, h: 0.06, color: "hull" });
            solid_ball(#{ x: 0, y: 0.3, z: 0, w: 1.52, h: 2.14, d: 1.52, color: glass_color(how) });
            solid_can(#{ x: 0, y: -0.36, z: 0, w: 1.16, h: 0.06, color: "lookc" });
            solid_can(#{ x: 0.3, y: 0.02, z: 0.1, w: 0.2, h: 0.62, top: 1.5, roll: 152, color: "gold" }); solid_can(#{ x: 0.17, y: -0.23, z: 0.1, w: 0.36, h: 0.08, roll: 152, color: "light" });
            if on { solid_can(#{ x: 0, y: 0.32, z: 0, w: 1.0, h: 0.03, color: "lampglow", look: "glow" }); }
        }
        "beam" => {
            put_ball(0, 0, 0, 0.66, "hull"); put_can(0, 0, 0, 0.74, 0.14, "beamc"); if on { put_lamp(0, 0.34, 0, 0.12, "gold"); put_lamp(0, -0.34, 0, 0.12, "gold"); }
        }
        "brace" => {
            put_ball(0, 0, 0, 0.84, "hull"); put_can(0, 0, 0, 0.92, 0.12, "bracec");
            for i in 0..14 {
                let a = i * 0.4488;
                solid_block(#{ x: a.sin() * 0.86, y: a.cos() * 0.34, z: a.cos() * 0.79, w: 0.42, h: 0.13, d: 0.1, turn: i * 25.7, color: if i % 2 == 0 { "bracec" } else { "gold" } });
            }
            if on { put_lamp(0, 0.45, 0, 0.16, "bracec"); }
        }
        "battery" => {
            solid_can(#{ x: 0, y: -0.64, z: 0, w: 1.4, h: 0.3, round: 0.09, color: "hull" }); solid_can(#{ x: 0, y: 0.64, z: 0, w: 1.4, h: 0.3, round: 0.09, color: "hull" });
            put_can(0, 0, 0, 0.5, 1.1, "steel");
            for i in 0..5 { let a = i * 1.2566; let x = a.sin() * 0.46; let z = a.cos() * 0.46; if on { solid_can(#{ x: x, y: 0, z: z, w: 0.36, h: 0.8, color: "battc", look: "glow" }); } else { put_can(x, 0, z, 0.36, 0.8, "off"); } put_can(x, 0.44, z, 0.4, 0.09, "gold"); put_can(x, -0.44, z, 0.4, 0.09, "gold"); }
        }
        "wing" => {
            // Two long panels, tipped toward the sun
            for s in [-1, 1] {
                solid_block(#{ x: 0, y: 0.1 + s * 0.09, z: -s * 0.5, w: 1.94, h: 0.07, d: 0.86, tilt: 10, color: "steel" });
                for i in 0..4 { for j in 0..2 { solid_block(#{ x: -0.7 + i * 0.467, y: 0.15 + s * 0.09 - (j - 0.5) * 0.071, z: -s * 0.5 + (j - 0.5) * 0.4, w: 0.43, h: 0.05, d: 0.36, tilt: 10, color: if on { "wingc" } else { "off" } }); } }
            }
            pipe(0, 0.08, 0, 0.14, 1.96, "gold", 1.0);
            put_ball(0, 0, 0, 0.36, "hull");
        }
        "radiator" => {
            put_ball(0, 0, 0, 0.5, "hull");
            for i in 0..5 { let z = -0.64 + i * 0.32; solid_block(#{ x: 0, y: 0, z: z, w: 1.44, h: 1.44, d: 0.07, round: 0.03, color: if i % 2 == 0 { "light" } else { "radc" } }); }
            for s in [-1, 1] { for t in [-1, 1] { solid_can(#{ x: s * 0.44, y: t * 0.44, z: 0, w: 0.13, h: 1.5, tilt: 90, color: if on { "hot" } else { "off" }, look: if on { "glow" } else { "plain" } }); } }
        }
        "port" => {
            pipe(-0.3, 0, 0, 1.0, 1.0, "hull", 1.0); pipe(0.3, 0, 0, 1.24, 0.3, "portc", 0.8); pipe(0.58, 0, 0, 1.24, 0.28, "hull", 1.12); pipe(0.735, 0, 0, 1.0, 0.03, "dark", 1.0);
            for i in 0..8 { let a = i * 0.7854; if on { put_lamp(0.72, a.sin() * 0.6, a.cos() * 0.6, 0.12, if i % 2 == 0 { "gold" } else { "portc" }); } else { put_ball(0.72, a.sin() * 0.6, a.cos() * 0.6, 0.12, "off"); } }
            pipe(-0.55, 0, 0, 1.08, 0.12, "portc", 1.0);
        }
    }
    end_model();
    name
}

fn link_models() {
    if model("collar") { pipe(0, 0, 0, 0.72, 0.62, "steel", 1.0); pipe(-0.2, 0, 0, 0.84, 0.1, "hull", 1.0); pipe(0.2, 0, 0, 0.84, 0.1, "hull", 1.0); end_model(); }
    if model("boom") {
        for s in [-1, 1] { for t in [-1, 1] { pipe(0, s * 0.16, t * 0.16, 0.07, 1.9, "steel", 1.0); } }
        for i in 0..5 { put_box(-0.76 + i * 0.38, 0, 0, 0.07, 0.42, 0.42, "beamc", 0.03); }
        end_model();
    }
    if model("arm") { pipe(0, 0, 0, 0.2, 1.3, "steel", 1.0); pipe(-0.3, 0, 0, 0.5, 0.2, "hull", 1.0); end_model(); }
}
fn turned(d) { switch d { 0 => [0, 0], 1 => [180, 0], 2 => [0, -90], 3 => [0, 90], 4 => [-90, 0], _ => [90, 0] } }

fn ship_model(f) {
    let name = "ship" + f;
    if !model(name) { return name; }
    // (Each comes in along X, nose first at the left)
    switch f {
        0 => {
            solid_ball(#{ x: 0, y: 0, z: 0, w: 1.5, h: 1.1, d: 1.1, color: "f0" }); solid_ball(#{ x: -0.05, y: 0.3, z: 0, w: 0.9, h: 1.0, d: 0.86, color: "glass" });
            for s in [-1, 1] { solid_ball(#{ x: 0.55, y: 0.1, z: s * 0.6, w: 0.8, h: 0.14, d: 0.5, turn: s * 30, roll: -14, color: "gardenc" }); }
            pipe(-0.7, 0, 0, 0.6, 0.16, "steel", 1.0); pipe(0.78, 0, 0, 0.4, 0.2, "steel", 0.7);
        }
        1 => {
            pipe(0.1, 0, 0, 0.9, 1.3, "f1", 0.75); solid_ball(#{ x: -0.5, y: 0.05, z: 0, size: 0.96, color: "glass" }); pipe(-0.45, -0.1, 0, 0.94, 0.2, "steel", 1.0);
            for i in 0..3 { let a = i * 120; solid_block(#{ x: 0.62, y: (a / 57.2958).cos() * 0.5, z: (a / 57.2958).sin() * 0.5, w: 0.5, h: 0.5, d: 0.08, tilt: a, color: "gold", round: 0.03 }); }
            pipe(0.84, 0, 0, 0.5, 0.26, "steel", 1.3);
        }
        2 => {
            pipe(0.1, 0, 0, 0.8, 1.1, "ice", 0.7); for i in 0..5 { let a = i * 1.2566; solid_can(#{ x: 0.5, y: a.cos() * 0.36, z: a.sin() * 0.36, w: 0.22, h: 0.9, top: 0.05, roll: 90, color: "coldc" }); }
            solid_ball(#{ x: -0.4, y: 0.08, z: 0, size: 0.94, color: "glass" }); pipe(-0.4, -0.12, 0, 0.9, 0.16, "snow", 1.0);
        }
        3 => {
            solid_can(#{ x: 0, y: 0.18, z: 0, w: 1.8, h: 0.2, round: 0.08, color: "floatc" }); solid_can(#{ x: 0, y: 0.36, z: 0, w: 0.9, h: 0.22, top: 0.6, color: "light" });
            solid_ball(#{ x: 0, y: -0.02, z: 0, w: 1.06, h: 1.2, d: 1.06, color: "glass" }); for i in 0..6 { let a = i * 1.047; put_lamp(a.sin() * 0.8, 0.06, a.cos() * 0.8, 0.13, "gold"); }
        }
        _ => {
            solid_ball(#{ x: -0.3, y: 0, z: 0, size: 1.0, color: "glass" }); pipe(-0.3, -0.12, 0, 1.0, 0.16, "hallc", 1.0); pipe(0.3, 0, 0, 0.5, 0.8, "hallc", 0.7); pipe(0.86, 0, 0, 0.34, 0.5, "gold", 3.0);
            for i in 0..3 { put_can(0.1 + i * 0.22, 0.34, 0, 0.1, 0.24, "gold"); }
        }
    }
    end_model();
    name
}

/* ---- Drawing ---- */

fn sways_at(i) { this.sways() && this.pieces[i].arm > this.steady() }
fn sway_of(i) { let arm = this.pieces[i].arm; let far = arm - this.steady(); if far > 0 { wave(1.1, arm * 0.6) * 0.035 * min(far, 4) } else { 0.0 } }

fn put(i, on, off) {
    let k = this.pieces[i].k;
    let c = this.pieces[i].c;
    let turn = if k == "port" { turned(this.pieces[i].d) } else { [0, 0] };
    // (Made already by draw_station, since one model can't be made inside another)
    solid_model(k + if !on { 0 } else if this.bright < 0.4 { 2 } else { 1 }, #{ x: at_x(c) + off[0], y: at_y(c) + off[1], z: at_z(c) + off[2], turn: turn[0], roll: turn[1] });
}
fn draw_station() {
    let late = this.bright < 0.4;
    let dark = this.has_nights() && late && this.night < this.need;
    let landing = if this.land == () { -1 } else { this.land.id };
    let n = this.pieces.len();
    // (All that keeps still is one model, made again when something changes)
    link_models();
    for i in 0..n { let k = this.pieces[i].k; piece_model(k, if late { 2 } else { 1 }); if dark || this.pieces[i].shut > 0.0 { piece_model(k, 0); } }
    if model("station", this.v * 3 + if dark { 2 } else if late { 1 } else { 0 }) {
        for i in 0..n { if this.pieces[i].id != landing && !this.sways_at(i) { this.put(i, this.pieces[i].shut <= 0.0 && (!dark || this.pieces[i].k == "heart"), [0.0, 0.0, 0.0]); } }
        let ways = ways();
        for l in this.links {
            let w = ways[l[1]];
            let c = l[0];
            let turn = turned(l[1]);
            if l[2] == 2 {
                let j = this.grid[c];
                if this.pieces[j].id == landing { continue; }
                let port = this.pieces[j].k == "port";
                let back = if port { 1.0 } else { 0.72 };
                solid_model(if port { "collar" } else { "arm" }, #{ x: at_x(c) - w[0] * back, y: at_y(c) - w[1] * back, z: at_z(c) - w[2] * back, turn: turn[0], roll: turn[1] });
                continue;
            }
            // (Its cell is the far one, so the middle is one back from it)
            if landing >= 0 { let j = this.grid[c]; let h = this.grid[c - steps()[l[1]]]; if this.pieces[j].id == landing || this.pieces[h].id == landing { continue; } }
            solid_model(if l[2] == 1 { "boom" } else { "collar" }, #{ x: at_x(c) - w[0], y: at_y(c) - w[1], z: at_z(c) - w[2], turn: turn[0], roll: turn[1] });
        }
        end_model();
    }
    solid_model("station", #{ x: 0, y: 0, z: 0 });
    for i in 0..n {
        if this.pieces[i].id == landing {
            let part = 1.0 - min(this.land.t / 0.6, 1.0);
            let d = max(this.pieces[i].d, 0);
            let w = ways()[d];
            let far = part * part * 6.0;
            this.put(i, true, [w[0] * far, w[1] * far, w[2] * far]);
        } else if this.sways_at(i) { this.put(i, this.pieces[i].shut <= 0.0 && !dark, [0.0, this.sway_of(i), 0.0]); }
    }
}

fn one_goo(name, folk, n, x, y, z, turn, mood, size) {
    let about = content("folk")[folk];
    let g = #{ name: name, x: x, y: y, z: z, w: size, h: size * 0.94, turn: turn, color: about.color, clear: 0, mood: mood, wears: about.wears };
    if about.eyes != () { g.eyes = about.eyes; }
    if about.marks != () { g.marks = about.marks; g.mark = "light"; }
    solid_goo(g);
}
fn draw_goos() {
    // They sit side by side as the player sees them, whichever way the station is turned
    let a = this.yaw / 57.2958;
    let side = [a.cos(), -a.sin()];
    let front = [a.sin(), a.cos()];
    let n = this.pieces.len();
    let seats = #{};
    let night = this.has_nights() && this.bright < 0.4;
    for i in 0..n {
        let k = this.pieces[i].k;
        let c = this.pieces[i].c;
        let x = at_x(c);
        let y = at_y(c);
        let z = at_z(c);
        if k == "heart" { solid_goo(#{ name: "keeper", x: x + front[0] * 0.12, y: y - 0.4, z: z + front[1] * 0.12, w: 0.74, h: 0.72, turn: this.yaw, color: "hero", clear: 0, mood: if this.cheer > 70.0 { "joy" } else { "happy" } }); continue; }
        if k == "workshop" && this.pieces[i].shut <= 0.0 && (this.land == () || this.land.id != this.pieces[i].id) {
            solid_goo(#{ name: "smith" + this.pieces[i].id, x: x + front[0] * 0.14, y: y - 0.4 + abs(wave(5.0, i)) * 0.07, z: z + front[1] * 0.14, w: 0.66, h: 0.62, turn: this.yaw, color: "gold", clear: 0, mood: "happy", wears: ["helmet"] });
        }
        for g in 0..this.pieces[i].g.len() {
            let who = this.pieces[i].g[g];
            // Where they are now: in their room, or at what they came to see
            let at = i;
            let part = who.t / who.s;
            if who.v >= 0 && part > 0.3 && part < 0.75 { let j = this.index_of(who.v); if j >= 0 { at = j; } }
            let shut = this.pieces[at].shut > 0.0;
            let key = "s" + at;
            let seat = seats[key] ?? 0;
            seats[key] = seat + 1;
            if seat > 2 { continue; }
            let p = this.pieces[at].c;
            let there = this.pieces[at].k;
            let off = [-0.33, 0.33, 0.0][seat];
            let near = if seat == 2 { 0.42 } else { 0.16 };
            let mood = if shut { "asleep" } else if at != i { "joy" } else if this.pieces[i].n < 45.0 { "sad" } else if night && there == "pod" { "asleep" } else if there == "hall" { "surprised" } else { "happy" };
            let gx = at_x(p) + side[0] * off + front[0] * near;
            let gz = at_z(p) + side[1] * off + front[1] * near;
            let gy = at_y(p) - 0.4;
            let size = 0.58;
            if there == "float" { gy = at_y(p) - 0.2 + wave(0.9, who.n) * 0.12; } else if there == "lookout" { gy = at_y(p) - 0.34; } else if there == "garden" { gy = at_y(p) - 0.32; } else if there == "hall" { gy += abs(wave(3.0, who.n)) * 0.08; }
            let about = content("folk")[who.f];
            if about.id == "topsy" { let look = #{ name: "g" + who.n, x: gx, y: gy, z: gz, w: size, h: size * 0.94, turn: this.yaw, roll: 180, foot: 0, clear: 0, color: about.color, mood: mood, wears: about.wears }; solid_goo(look); }
            else { one_goo("g" + who.n, who.f, who.n, gx, gy, gz, this.yaw, mood, size); }
        }
    }
}

fn draw_ships() {
    for s in this.ships {
        let i = this.index_of(s.p);
        if i < 0 { continue; }
        let c = this.pieces[i].c;
        let d = this.pieces[i].d;
        let w = ways()[d];
        // In along the port's way, a rest while they step over, and off again to one side
        let far = if s.t < 2.8 { let p = 1.0 - s.t / 2.8; p * p * 15.0 } else if s.t < 4.4 { 0.0 } else { let p = (s.t - 4.4) / 2.6; p * p * 17.0 };
        let aside = if s.t > 4.4 { let p = (s.t - 4.4) / 2.6; p * p * 7.0 } else { 0.0 };
        let turn = turned(d);
        let x = at_x(c) + w[0] * (1.75 + far);
        let y = at_y(c) + w[1] * (1.75 + far) + if d < 2 || d > 3 { aside + if s.t < 2.8 { (1.0 - s.t / 2.8) ** 2 * 3.0 } else { 0.0 } } else { 0.0 };
        let z = at_z(c) + w[2] * (1.75 + far) + if d == 2 || d == 3 { aside } else { 0.0 };
        solid_model(ship_model(s.f), #{ x: x, y: y, z: z, turn: turn[0], roll: turn[1] });
        if s.t < 3.2 || s.t > 4.3 { let about = content("folk")[s.f]; solid_goo(#{ name: "pilot" + s.p, x: x - w[0] * (if s.f == 0 || s.f == 3 { 0.0 } else { 0.4 }), y: y - 0.12, z: z - w[2] * (if s.f == 0 || s.f == 3 { 0.0 } else { 0.4 }), w: 0.5, h: 0.48, turn: this.yaw, color: about.color, clear: 0, mood: "joy", wears: about.wears }); }
        if s.t < 2.6 || s.t > 4.4 { let l = 0.5 + wave(9.0, 0) * 0.12; solid_ball(#{ x: x + w[0] * 1.15, y: y + w[1] * 1.15, z: z + w[2] * 1.15, w: if d < 2 { l * 1.7 } else { 0.32 }, h: if d == 2 || d == 3 { l * 1.7 } else { 0.32 }, d: if d > 3 { l * 1.7 } else { 0.32 }, color: "flame", look: "glow" }); }
    }
}

fn draw_world() {
    let look = this.sky_now;
    space(look.dark, look.dust);
    sunlight(this.sun[0], this.sun[1], this.sun[2], this.bright);
    haze(look.dark, 900, 1000);
    // (The planet falls away behind when the station flies on, and the next one comes up)
    let drop = 0.0;
    if this.fly > 0.0 { let p = if this.fly < 1.7 { this.fly / 1.7 } else { max(1.0 - (this.fly - 1.7) / 1.5, 0.0) }; drop = p * p * 130.0; }
    solid_planet(#{ x: 0, y: -161.0 - drop, z: 0, size: 300, sea: look.sea, land: look.land, air: look.air, clouds: look.clouds, bands: look.bands == true, lights: look.lights == true, fine: look.fine ?? 7, seed: look.seed, turn: 24, roll: 90, tilt: this.time * 0.35 + look.seed * 40.0 });
    if look.moon != () {
        let a = (250.0 + this.t * 0.12) / 57.2958;
        let x = a.sin() * 60.0;
        let z = a.cos() * 60.0;
        solid_planet(#{ x: x, y: 6.0, z: z, size: 9, sea: look.moon, land: look.moon2, clouds: 0.0, bands: look.ring == true, seed: 5, roll: 20, tilt: 14, turn: this.time });
        if look.ring == true { solid_can(#{ x: x, y: 6.0, z: z, w: 20, h: 0.12, roll: 20, tilt: 14, color: fade(look.moon2, 0.55) }); }
    }
}

fn draw_marks() {
    if this.sheet == "piece" || this.talking() || this.walk != () || this.fly > 0.0 || this.land != () { return; }
    let many = this.marks.len();
    let calm = this.rest > 8.0 && this.hand < 0 && this.pieces.len() > 3;
    let base = (if this.hand >= 0 { 0.058 } else if many < 9 { 0.066 } else if many < 20 { 0.05 } else { 0.042 }) * limit(13.0 / this.far, 0.66, 1.0);
    let n = 0;
    for m in this.marks {
        n += 1;
        let x = m[1];
        let y = m[2];
        if y > this.sheet_top() - 0.02 { continue; }
        let picked = this.sheet == "build" && this.pick != () && this.pick[0] == m[0];
        if this.sheet == "build" && !picked { continue; }
        let size = base * limit(m[3], 0.7, 1.3) * if calm { 0.5 } else { 1.0 + wave(2.4, n * 0.8) * 0.06 };
        if picked { size = 0.075 * (1.0 + wave(4.0, 0) * 0.08); }
        let h = size / 2.0;
        if this.hand >= 0 {
            let fits = m[7];
            plain_oval(x - h - 0.005, y - h - 0.005, size + 0.01, size + 0.01, "light");
            oval(x - h, y - h, size, size, if fits > 68.0 { "good" } else if fits > 50.0 { "build" } else { "bad" });
            sign(if fits > 68.0 { "check" } else if fits > 50.0 { "petal" } else { "cross" }, x - h * 0.6, y - h * 0.6, h * 1.2, h * 1.2, "light");
            continue;
        }
        if calm { ring(x - h, y - h, size, size, 0.005, fade("light", 0.6)); continue; }
        plain_oval(x - h - 0.005, y - h - 0.005, size + 0.01, size + 0.01, fade("light", 0.95));
        oval(x - h, y - h, size, size, "build");
        plain_rect(x - size * 0.28, y - size * 0.075, size * 0.56, size * 0.15, "light");
        plain_rect(x - size * 0.075, y - size * 0.28, size * 0.15, size * 0.56, "light");
    }
    if this.keys && this.cur >= 0 && this.sheet == "" {
        let at = ();
        for m in this.marks { if m[0] == this.cur { at = [m[1], m[2], 0.09]; } }
        if at == () && this.grid[this.cur] >= 0 { let p = this.seen_at(this.grid[this.cur]); if p != () { at = [p.x, p.y, 2.0 / (spread() * p.far)]; } }
        if at != () { let s = at[2]; ring(at[0] - s / 2.0, at[1] - s / 2.0, s, s, 0.012, "light"); ring(at[0] - s / 2.0 + 0.003, at[1] - s / 2.0 + 0.003, s - 0.006, s - 0.006, 0.007, "gold"); }
    }
}
// What's stopped, and the piece that lacks something most, or all of them while a goal is about that
fn draw_troubles() {
    if this.talking() || this.fly > 0.0 || this.hand >= 0 || this.sheet == "build" { return; }
    let goal = this.goal_now();
    let every = goal != () && (goal.what == "well" || goal.what == "cheer");
    for i in 0..this.pieces.len() {
        let shut = this.pieces[i].shut > 0.0;
        if !shut && this.pieces[i].id != this.worst && !(every && this.pieces[i].why != "") { continue; }
        let at = this.seen_at(i);
        if at == () || at.y < 0.25 || at.y > this.sheet_top() - 0.05 { continue; }
        let y = at.y - 0.55 / (spread() * at.far);
        if shut {
            let b = 0.07 + wave(5.0, 0) * 0.006;
            plain_oval(at.x - b / 2.0 - 0.005, y - b / 2.0 - 0.005, b + 0.01, b + 0.01, "light"); oval(at.x - b / 2.0, y - b / 2.0, b, b, "bad"); text("!", at.x, y + 0.002, 0.056, "light");
            if this.walk == () { bar(1.0 - this.pieces[i].shut / setting("crew_seconds"), at.x - 0.06, y + 0.044, 0.12, 0.022, "good"); }
        } else if this.walk == () {
            plain_oval(at.x - 0.037, y - 0.037, 0.074, 0.074, "light"); goo(#{ name: "lacks", x: at.x - 0.028, y: y - 0.029, size: 0.056, color: "f1", mood: "worried", loose: 0 });
        }
    }
}

fn draw_walk() {
    let home = this.seen_at(this.grid_of_heart());
    let i = this.index_of(this.walk.id);
    if home == () || i < 0 { return; }
    let goal = this.seen_at(i);
    let w = this.walk;
    if w.x < 0.0 { w.x = home.x; w.y = home.y; }
    // The line hangs a little behind
    let far = distance(home.x, home.y, w.x, w.y);
    let loose = max(0.34 - far, 0.03) * 0.6;
    let mx = (home.x + w.x) / 2.0 - w.vy * 0.25;
    let my = (home.y + w.y) / 2.0 + loose + w.vx * 0.12;
    tube([[home.x, home.y], [mx, my], [w.x, w.y + 0.03]], 0.014, "line");
    for b in w.bits { let s = 0.062 * (1.0 + wave(2.6, b[2]) * 0.1); sign("star", b[0] - s / 2.0, b[1] - s / 2.0, s, s, "gold", wave(1.3, b[2]) * 14.0); }
    if goal != () { let s = 0.15 + wave(3.0, 0) * 0.012; ring(goal.x - s / 2.0, goal.y - s / 2.0, s, s, 0.01, "good"); }
    let tip = limit(w.vx * 60.0, -30.0, 30.0);
    goo(#{ name: "walker", x: w.x - 0.055, y: w.y - 0.055, size: 0.11, color: "hero", mood: "joy", foot: 0, turn: tip });
    // (Its helmet is a bubble)
    oval(w.x - 0.075, w.y - 0.075, 0.15, 0.15, fade("light", 0.16)); ring(w.x - 0.075, w.y - 0.075, 0.15, 0.15, 0.008, fade("light", 0.85)); plain_oval(w.x - 0.045, w.y - 0.052, 0.03, 0.02, fade("light", 0.8));
    hint(if w.time < 6.0 { "Hold where you want to float" } else { "Touch the piece in the ring" }, 1.385);
}

fn meter(name, color, have, need, x) {
    let short = need > have;
    rect(x, 0.216, 0.2, 0.058, 0.029, if short { "badpill" } else { "shade" });
    sign(name, x + 0.012, 0.225, 0.04, 0.04, color);
    text("" + need + " of " + have, x + 0.122, 0.246, 0.034, "light");
}
fn draw_top() {
    rect(0.03, 0.025, 0.27, 0.085, 0.042, "shade");
    coins_text(this.coins, 0.048, 0.069, 0.05, "light");
    rect(0.317, 0.03, 0.4, 0.075, 0.037, fade("shade", 0.8));
    text(this.sky_now.name, 0.517, 0.069, fits(this.sky_now.name, 0.36, 0.044), "light");
    rect(0.735, 0.025, 0.235, 0.085, 0.042, "shade");
    let c = this.cheer;
    goo(#{ name: "cheer", x: 0.75, y: 0.034, size: 0.066, color: if c > 68.0 { "good" } else if c > 55.0 { "gold" } else { "bad" }, mood: if c > 74.0 { "joy" } else if c > 62.0 { "happy" } else if c > 48.0 { "worried" } else { "sad" } });
    text("" + c.to_int(), 0.895, 0.069, 0.046, "light");
    // What to do next
    let goal = this.goal_now() ?? #{ says: "All done here. Ready to fly on!", n: 0 };
    draw_goal_card(goal, if goal.n > 0 { this.goal_at(goal) } else { 0 }, this.goal, 0.122, "star");
    // Power, heat, and what's stored for the night
    let x = 0.03;
    meter("bolt", "gold", this.have, this.need, x);
    if this.heat_counts() { x += 0.215; meter("drop", "hot", this.cool, this.heat, x); }
    if this.has_nights() { x += 0.215; meter("moon", "moon", this.night, this.need, x); }
    // What's odd about this world
    let odd = this.odd();
    if odd != "" { for o in content("odd") { if o.id == odd {
        rect(0.675, 0.216, 0.18, 0.058, 0.029, fade("shade", 0.8));
        sign(o.sign, 0.687, 0.225, 0.04, 0.04, "gold");
        text(o.name, 0.79, 0.246, fits(o.name, 0.115, 0.034), "light");
    } } }
    this.draw_note(0.29);
}

fn draw_bar() {
    let what = this.first_thing();
    for b in this.spots() {
        let down = if pressing(b.id) { 0.004 } else { 0.0 };
        let mid = b.y + b.h / 2.0;
        switch b.id {
            "fast" => { rect(b.x + down, b.y + down, b.w - down * 2.0, b.h - down * 2.0, 0.036, if this.fast { "good" } else { "button" }); for i in 0..if this.fast { 3 } else { 2 } { sign("arrow", b.x + 0.036 + i * 0.036 + if this.fast { 0.0 } else { 0.018 }, mid - 0.023, 0.046, 0.046, "light"); } }
            "fly" => { let g = 0.005 + wave(3.0, 0) * 0.005; rect(b.x - g, b.y - g, b.w + g * 2.0, b.h + g * 2.0, 0.045, "light"); rect(b.x + down, b.y + down, b.w - down * 2.0, b.h - down * 2.0, 0.04, "good"); text("Fly On", b.x + b.w / 2.0 - 0.03, mid + 0.002, 0.066, "light"); sign("arrow", b.x + b.w / 2.0 + 0.1, mid - 0.032, 0.064, 0.064, "light"); }
            "why" | "fix" => {
                let fix = b.id == "fix";
                rect(b.x + down, b.y + down, b.w - down * 2.0, b.h - down * 2.0, 0.036, if fix { "bad" } else { "panel" });
                goo(#{ name: "why", x: b.x + 0.018, y: b.y + 0.02, size: 0.086, color: if fix { "hero" } else { "f1" }, mood: if fix { "surprised" } else { "worried" } });
                let ink = if fix { "light" } else { "ink" };
                text_left(what[2] + if fix { " stopped" } else { "" }, b.x + 0.125, mid - 0.025, 0.036, ink);
                text_left(what[3], b.x + 0.125, mid + 0.024, fits(what[3], b.w - 0.15, 0.042), ink);
            }
            "crew" => draw_button(b, "Leave it to the crew", "off", true),
            "back" => draw_button(b, "Put it back", "off", true),
            _ => {}
        }
    }
    if what[0] == "" && this.sheet == "" && this.hand < 0 && this.walk == () {
        rect(0.03, bar_y(), 0.72, 0.125, 0.036, "shade");
        let well = this.pieces.len() < 4;
        goo(#{ name: "why", x: 0.048, y: bar_y() + 0.02, size: 0.086, color: "hero", mood: "joy" });
        text_left(if well { "Tap a plus to add a piece" } else { "Everyone is happy" }, 0.155, bar_y() + 0.039, 0.042, "light");
        text_left("" + this.guests() + " of " + this.beds() + " beds taken", 0.155, bar_y() + 0.087, 0.036, fade("light", 0.85));
    }
    if this.hand >= 0 { hint("Tap a new place, or a piece to swap with", 1.4); }
}

fn draw_icon(k, x, y, size) {
    let c = kind_color(k);
    switch k {
        "pod" => sign("moon", x, y, size, size, c), "garden" => sign("leaf", x, y, size, size, c), "battery" => sign("bolt", x, y, size, size, "battd"), "cold" => sign("gem", x, y, size, size, "coldd"),
        "heart" => sign("heart", x, y, size, size, c),
        "float" => { ring(x, y, size, size, size * 0.09, c); goo(#{ x: x + size * 0.22, y: y + size * 0.2, size: size * 0.56, color: c, turn: 180, foot: 0 }); }
        _ => picture(k, x, y, size, size, "light", 0)
    }
}

fn draw_sheet() {
    let top = this.sheet_top();
    let spots = this.spots();
    rect(0.012, top, 0.976, 1.594 - top, 0.05, "trim");
    rect(0.022, top + 0.01, 0.956, 1.574 - top, 0.042, "panel");
    let close = spot_named(spots, "close");
    rect(close.x + 0.015, close.y + 0.008, 0.09, 0.074, 0.03, "faint"); sign("cross", close.x + 0.04, close.y + 0.025, 0.04, 0.04, "ink");
    if this.sheet == "build" {
        text_left("Add a piece here", 0.055, top + 0.058, 0.052, "ink");
        let goal = this.goal_now();
        for b in spots {
            if b.id == "close" { continue; }
            let k = b.id.sub_string(5);
            let about = content(k);
            let price = this.cost_of(k);
            if goal != () && goal.k == k && goal.what == "have" { rect(b.x - 0.004, b.y - 0.004, b.w + 0.008, b.h + 0.008, 0.029, "gold"); }
            rect(b.x, b.y, b.w, b.h, 0.026, "light");
            draw_icon(k, b.x + 0.018, b.y + 0.016, 0.074);
            let n = this.fits[k] ?? 60.0;
            goo(#{ name: "fit " + k, x: b.x + b.w - 0.08, y: b.y + 0.022, size: 0.062, color: if n > 68.0 { "good" } else if n > 50.0 { "gold" } else { "bad" }, mood: if n > 68.0 { "joy" } else if n > 50.0 { "happy" } else { "sad" } });
            text(about.name, b.x + b.w / 2.0, b.y + 0.118, fits(about.name, b.w - 0.012, 0.037), "ink");
            coins_text(price, b.x + b.w / 2.0 - coins_wide(price, 0.036) / 2.0, b.y + 0.157, 0.036, if price <= this.coins { "good" } else { "bad" });
        }
        return;
    }
    let i = this.index_of(this.sel);
    if i < 0 { return; }
    let k = this.pieces[i].k;
    let about = if k == "heart" { #{ name: "Heart", about: "Where you live. Gives 5 power." } } else { #{ name: content(k).name, about: this.about_of(k) } };
    draw_icon(k, 0.055, top + 0.024, 0.08);
    text_left(about.name, 0.16, top + 0.062, 0.052, "ink");
    text_left(about.about, 0.055, top + 0.135, fits(about.about, 0.89, 0.038), "ink");
    let n = this.pieces[i].n;
    let shut = this.pieces[i].shut > 0.0;
    goo(#{ name: "how", x: 0.055, y: top + 0.175, size: 0.12, color: if n > 68.0 { "good" } else if n > 55.0 { "gold" } else { "bad" }, mood: if shut { "asleep" } else if n > 74.0 { "joy" } else if n > 55.0 { "happy" } else if n > 35.0 { "worried" } else { "sad" } });
    bar(n / 100.0, 0.21, top + 0.18, 0.6, 0.042, if n > 68.0 { "good" } else if n > 55.0 { "gold" } else { "bad" });
    text_left("" + n.to_int(), 0.84, top + 0.203, 0.042, "ink");
    let why = this.pieces[i].why;
    let says = if shut { "It stopped. The crew will have it going in " + max(this.pieces[i].shut.to_int(), 1) + " s" } else if why != "" { why } else { this.pieces[i].good };
    text_left(says, 0.21, top + 0.262, fits(says, 0.72, 0.042), if why != "" || shut { "bad" } else { "good" });
    for b in spots {
        switch b.id {
            "move" => { rect(b.x, b.y, b.w, b.h, 0.034, "button"); text("Move", b.x + b.w / 2.0, b.y + 0.057, 0.045, "light"); }
            "off" => { rect(b.x, b.y, b.w, b.h, 0.034, "off"); text("Take off", b.x + b.w / 2.0, b.y + 0.036, 0.04, "light"); let c = this.pieces[i].paid; coins_text(c, b.x + b.w / 2.0 - coins_wide(c, 0.036) / 2.0, b.y + 0.081, 0.036, "light"); }
            "fix" => { rect(b.x, b.y, b.w, b.h, 0.034, "bad"); text("Fix", b.x + b.w / 2.0, b.y + 0.057, 0.045, "light"); }
            _ => {}
        }
    }
}

fn draw() {
    this.draw_world();
    this.aim();
    this.draw_station();
    this.draw_goos();
    if this.fly <= 0.0 { this.draw_ships(); }
    this.draw_marks();
    this.draw_troubles();
    if this.fly > 0.0 {
        let part = 1.0 - min(abs(this.fly - 1.7) / 0.6, 1.0);
        if part > 0.0 { plain_rect(-1.5, -1.5, 4.0, 5.0, fade("flash", part)); }
        let name = if this.new_sky { this.sky_now.name } else { "Here we go!" };
        text(name, 0.5, 0.3, fits(name, 0.9, 0.09), "light");
        return;
    }
    this.draw_top();
    if this.talking() { this.draw_talk(); return; }
    if this.away != () { this.draw_welcome("hero"); return; }
    if this.walk != () { this.draw_walk(); }
    if this.asking() { this.draw_caller(); return; }
    if this.can_call() { this.draw_caller_button(0.864, 0.24); }
    if this.sheet == "" { this.draw_bar(); } else { this.draw_sheet(); }
}

/* ---- A demo ---- */

// A station that's well under way gets a few more pieces, each where it fits best, and then flies on to the next orbit

fn watch_start() { this.watch_set(0); this.told = content("tale").keys(); this.coins = 5000; this.fast = true; this.rest = 0.0; this.yaw = random(360) * 1.0; this.stale = true; }
fn next_press() {
    if this.asking() { return this.watch_answer(); }
    if this.fly > 0.0 || this.land != () { return (); }
    if this.walk != () { return #{ act: ["spot", "crew"], aim: 2.5 }; }
    if this.hand >= 0 { return ["spot", "back"]; }
    if this.sheet == "build" {
        let best = "close"; let most = 0.0;
        for k in this.kinds() { let n = this.fits[k] - this.count_of(k) * 6.0; if this.cost_of(k) <= this.coins && n > most { most = n; best = "make " + k; } }
        return #{ act: ["spot", best], aim: 1.1, rest: 1.2 };
    }
    if this.sheet != "" { return #{ act: ["spot", "close"], aim: 1.6 }; }
    if this.caller != () { return ["spot", "caller"]; }
    this.acts += 1;
    // (Somebody watching sees one orbit after another)
    if this.acts % 9 == 0 {
        if this.acts > 9 { return "next"; }
        this.goal = this.sky_now.goals.len();
        return #{ act: ["spot", "fly"], aim: 1.2, rest: 3.5 };
    }
    if this.stopped > 0 && this.acts % 2 == 0 { return ["spot", "fix"]; }
    if this.acts % 3 == 0 || this.pieces.len() >= this.most() { return ["pull", 0.25, 0.9, 0.75, 0.86]; }
    let best = (); let least = 9.0;
    for m in this.marks { let far = abs(m[1] - 0.5) + abs(m[2] - 0.7) + luck(m[0] + this.acts) * 0.25; if m[2] < 1.35 && far < least { least = far; best = m; } }
    if best == () { ["pull", 0.3, 0.9, 0.7, 0.8] } else { ["press", best[1], best[2]] }
}
