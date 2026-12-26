// Goo Defense. The field is 9 squares wide (x from 0) and 11 deep (z from 0, towards the player). Foes are
// #{ id, kind, hp, most, far, slow }, where far is how much of the path they've gone, in squares. A tower at level 3 with `other`
// went the second of its two ways. `rain` is how full the goo rain is, from 0 to 1, and `drops` where it's falling.

// `gift` is what was taken along to a map past the eighth, one of the content's `gifts`, and `offer` the two to choose from for the next.

fn wide() { 9 }
fn deep() { 11 }

fn start(puzzle) {
    let game = #{ stage: 1, stars: [], reached: 1, won: 0, phase: "play", before: "play", talk: [], said: 0, told: [], quiet: 0.0, fast: false, picked: "cannon", gift: "", offer: [] };
    game.lay_out();
    game.tell("map1");
    game
}

// The maps are in `content`: `ways` are the corners of each path, `rows` has an "o" where nothing can be built, and `from` says
// in which wave each kind of foe first comes. Two maps to a land. After those eight come the ones `make` makes, without end.
fn spot_on() { make_level(this.stage) }
fn ground() { let m = this.spot_on(); content("lands")[m.land ?? (this.stage - 1) / 2] }
fn waves() { this.spot_on().waves }

/* ---- Maps without end. `recipe` in the game's data says what each is to have. ---- */

// Across and back on the way down, between two columns
fn winding(left, right, last) {
    let x = left + random(right - left + 1);
    let z = 1 + random(2);
    let way = [[x, -1], [x, z]];
    loop {
        let open = [];
        for to in left..right + 1 { if abs(to - x) >= min(3, right - left - 1) { open.push(to); } }
        x = open[random(open.len())];
        way.push([x, z]);
        z += 2 + random(2);
        if z > last { break; }
        way.push([x, z]);
    }
    way
}

// Down, up again, and down, from one side to the other, then back under it all to anywhere
fn climbing() {
    let x = random(2);
    let low = 5 + random(3);
    let high = 1 + random(3);
    let way = [[x, -1], [x, low]];
    x += 2 + random(3);
    way += [[x, low], [x, high]];
    x += 2 + random(3);
    way.push([min(x, 8), high]);
    way.push([min(x, 8), low + 2]);
    way.push([1 + random(7), low + 2]);
    if random(2) == 0 { return way.map(|at| [8 - at[0], at[1]]); }
    way
}

fn make(plan) {
    let ways = switch plan.shape {
        "gates" => {
            // (Two that meet in the last rows)
            let one = winding(0, 3, 7);
            let two = winding(0, 3, 7).map(|at| [8 - at[0], at[1]]);
            [one, two].map(|way| { let x = way[way.len() - 1][0]; way + [[x, 9], [4, 9], [4, 10]] })
        }
        "climb" => { let way = climbing(); way.push([way[way.len() - 1][0], 10]); [way] }
        _ => { let way = winding(0, 8, 8); way.push([way[way.len() - 1][0], 10]); [way] }
    };
    // (A crystal in a corner would be past the edge of the screen)
    let home = ways[0][ways[0].len() - 1][0];
    if home < 1 || home > 7 { return (); }
    let road = [];
    for way in ways { for at in squares_of(way) { if !road.contains(at) { road.push(at); } } }

    // Where nothing can be built: here and there, and in the swamp also far from the path
    let land = parse_int(plan.land);
    let taken = [];
    for i in 0..plan.blocks { taken.push([random(9), random(11)]); }
    let rows = [];
    let sees = [];
    for z in 0..deep() {
        let row = "";
        for x in 0..wide() {
            let near = 9;
            let seen = 0;
            for at in road {
                near = min(near, abs(at[0] - x) + abs(at[1] - z));
                if distance(at[0], at[1], x, z) < 2.3 { seen += 1; }
            }
            let shut = near > 0 && (taken.contains([x, z]) || land == 2 && near > 2);
            row += if shut { "o" } else { "." };
            if near > 0 && !shut { sees.push(seen); }
        }
        rows.push(row);
    }
    sees.sort(|a, b| b - a);
    if sees.len() < 24 || sees[11] < 4 { return (); }

    // How strong its goos are: 1 for `press` is about the most that eight good towers can stop. That goes by how much of the path
    // the eight best squares see, and by what comes. It was measured by having a bot play 24 maps.
    let best = 0;
    for i in 0..8 { best += sees[i]; }
    let from = #{ quick: 2 };
    if plan.shields { from.shell = 3; }
    if plan.bows { from.split = 2 + random(3); }
    if plan.big { from.tank = 4 + random(2); }
    let map = #{ name: "Map " + plan.number, land: land, waves: plan.waves, crystals: 420, from: from, rows: rows, ways: ways };
    map.hard = 0.03 * best * plan.press * (if ways.len() > 1 { 0.64 } else { 1.0 }) * (if plan.shields { 0.8 } else { 1.0 }) * (if plan.bows { 0.87 } else { 1.0 });
    for n in 8..plan.waves { map.hard *= 0.905; }
    // (Better towers, the rain, and what's taken along stop half as much again, which the maps from the sixteenth on ask for,
    // but less where two paths share the towers between them. A bot won maps 16 to 60 with each thing to take along.)
    map.hard *= 1.0 + limit(plan.number - 9, 0, 7) * (if ways.len() > 1 { 0.02 } else { 0.0714 });
    if plan.captain { map.boss = plan.boss; map.tough = 11.0; }
    map
}

// Every square of a path, from its corners
fn squares_of(way) {
    let path = [];
    let x = way[0][0];
    let z = way[0][1];
    path.push([x, z]);
    for at in way {
        while x != at[0] || z != at[1] {
            x += sign_of(at[0] - x);
            z += sign_of(at[1] - z);
            path.push([x, z]);
        }
    }
    path
}

fn lay_out() {
    let m = this.spot_on();
    this.paths = [];
    this.road = [];
    this.blocks = [];
    for way in m.ways {
        let path = squares_of(way);
        for at in path { if !this.road.contains(at) { this.road.push(at); } }
        this.paths.push(path);
    }
    for z in 0..deep() { for x in 0..wide() { if m.rows != () && m.rows[z].sub_string(x, 1) == "o" && !this.road.contains([x, z]) { this.blocks.push([x, z]); } } }
    this.towers = []; this.foes = []; this.shots = []; this.coming = []; this.squares = [];
    this.hearts = setting("hearts"); this.crystals = m.crystals + if this.took("rich") { 150 } else { 0 };
    this.wave = 0; this.gap = 0.0; this.rest = 20.0; this.chosen = -1; this.next_id = 1; this.time = 0.0;
    this.lost = false; this.sway = 1.0; this.more = content("stronger")["" + this.stage] ?? 1.0; this.had = this.hearts; this.phase = "play"; this.rain = 0.4; this.drops = []; this.kept = (); this.eased = 0;
    if !this.kinds().contains(this.picked) { this.picked = "cannon"; }
}

// A game kept from before the story: its three maps are still here, so it goes on where it was
fn catch_up() {
    if this.stage != () {
        // (Or from before there were more maps than the eight)
        if this.reached == 8 && this.stars.len() > 7 { this.reached = 9; }
        return;
    }
    let was = this.path;
    this.stage = 1; this.stars = []; this.won = 0; this.before = "play"; this.talk = []; this.said = 0; this.told = []; this.quiet = 0.0;
    let maps = content("maps");
    for n in 0..maps.len() { if squares_of(maps[n].ways[0]) == was { this.stage = n + 1; } }
    this.reached = this.stage;
    for n in 1..this.stage { this.stars.push(1); }
    let had = #{ towers: this.towers, foes: this.foes, coming: this.coming, hearts: this.hearts, crystals: this.crystals, wave: this.wave, rest: this.rest, next_id: this.next_id, lost: this.lost };
    this.lay_out();
    for part in had.keys() { this[part] = had[part]; }
    this.phase = if this.lost { "lost" } else { "play" };
}

/* ---- The tale ---- */

fn took(id) { (this.gift ?? "") == id }
fn gift_of(id) { for g in content("gifts") { if g.id == id { return g; } } () }
// Two presents for the next map, but not the one that just was
fn offers() { this.offer = []; if this.stage < 8 { return; } for g in shuffled(content("gifts")) { if g.id != this.gift && this.offer.len() < 2 { this.offer.push(g.id); } } }
fn play_map(n) { this.stage = n; if n < 9 { this.gift = ""; } this.lay_out(); this.tell("map" + n); }

fn sign_of(v) { if v > 0 { 1 } else if v < 0 { -1 } else { 0 } }

/* ---- Towers ---- */

fn about(kind) {
    switch kind {
        "cannon" => #{ cost: 100, hit: 11.0, wait: 0.9, reach: 2.3, name: "Cannon" },
        "slimer" => #{ cost: 150, hit: 5.0, wait: 1.5, reach: 2.0, name: "Slimer" },
        "lamp" => #{ cost: 120, hit: 0.0, wait: 1.0, reach: 1.5, name: "Lamp" },
        _ => #{ cost: 200, hit: 42.0, wait: 2.1, reach: 3.5, name: "Wizard" }
    }
}

// The two ways to the third level: what each is called, and what it does
fn ways_of(kind) {
    switch kind {
        "cannon" => [["Heavy", "Hits much harder"], ["Twins", "Hits two at once"]],
        "slimer" => [["Bubbly", "Hits much harder"], ["Sticky", "Slows them far more"]],
        "lamp" => [["Bright", "Speeds towers up most"], ["Golden", "More crystals nearby"]],
        _ => [["Mighty", "Hits much harder"], ["Forked", "Jumps to two more"]]
    }
}
fn hit_of(t) { (if this.took("strong") { 1.2 } else { 1.0 }) * about(t.kind).hit * (if t.other == true { switch t.kind { "cannon" => 2.5, "slimer" => 2.2, _ => 2.5 } } else { [1.0, 1.9, 3.4][t.level - 1] }) }
fn reach_of(t) { about(t.kind).reach + if t.kind == "lamp" { 0.0 } else { (t.level - 1) * 0.3 + if this.took("reach") { 0.4 } else { 0.0 } } }
// How much faster a tower shoots beside a lamp
fn bright(t, lamps) {
    let best = 1.0;
    for l in lamps { if abs(l.x - t.x) <= 1 && abs(l.z - t.z) <= 1 { best = max(best, if l.other == true { 1.5 } else { [1.3, 1.5, 1.8][l.level - 1] }); } }
    best
}
// The towers that have joined by this map
fn kinds() { ["cannon", "slimer", "wizard", "lamp"].extract(0, if this.stage < 3 { this.stage } else if this.stage < 5 { 3 } else { 4 }) }
fn button_at(i) {
    let n = this.kinds().len();
    let w = if n == 4 { 0.155 } else { 0.205 };
    #{ x: 0.04 + i * (w + 0.0085), w: w }
}
fn up_cost(t) { (about(t.kind).cost * [0.9, 1.6][t.level - 1]).to_int() }
fn sell_for(t) { (about(t.kind).cost * [0.7, 1.3, 2.4][t.level - 1]).to_int() }

fn is_free(x, z) {
    if x < 0 || z < 0 || x >= wide() || z >= deep() || this.road.contains([x, z]) || this.blocks.contains([x, z]) { return false; }
    for t in this.towers { if t.x == x && t.z == z { return false; } }
    true
}

/* ---- What can be pressed ---- */

fn stops() { map_stops() }
fn map_stops() {
    let all = [];
    for n in 0..8 { let land = n / 2; let first = n % 2 == 0; all.push([if (land % 2 == 0) == first { 0.2 } else { 0.52 }, 1.225 - land * 0.285 - if first { 0.0 } else { 0.035 }]); }
    all
}

fn theme() { #{ button: "go", path: "mappath", star: "gold", shade: "dark", panel: "card" } }
fn map_button() { #{ id: "map", x: 0.855, y: 0.145, w: 0.115, h: 0.115, label: "Map of the lands" } }
fn map() { let names = []; for m in content("maps") { names.push(m.name); } #{ each: "Map", places: map_stops(), names: names, stars: this.stars, reached: this.reached, now: this.stage, size: 0.12, far: "Map " + this.reached, far_color: "king", far_says: "Map " + this.reached + ", further on", back_says: "Back to " + this.spot_on().name } }
fn buttons() {
    if this.phase == "won" && (this.offer ?? []).len() == 2 { return [["go", gift_of(this.offer[0]).name], ["other", gift_of(this.offer[1]).name]]; }
    if this.phase == "lost" && this.can_go_back() { return [["go", "Try wave " + (this.kept.wave + 1) + " again"], ["other", "Begin the map again"]]; }
    [["go", if this.phase == "lost" { "Try this map again" } else { "Next map" }]]
}
fn spots() {
    this.catch_up();
    if this.talking() { return talk_spots(); }
    if this.phase == "map" { return map_spots(this.map()); }
    if this.phase != "play" { return [this.map_button()] + card_spots(this.buttons()); }
    let all = this.squares;
    for t in this.towers {
        for i in 0..all.len() { if all[i].at == t.z * wide() + t.x { all[i].label = about(t.kind).name + ", level " + t.level; break; } }
    }
    if this.chosen >= 0 {
        let t = this.towers[this.chosen];
        if t.level == 1 { all.push(#{ id: "upgrade", x: 0.04, y: 1.405, w: 0.36, h: 0.16, label: "Upgrade for " + counted(up_cost(t), "crystal") }); }
        if t.level == 2 { let ways = ways_of(t.kind); for i in 0..2 { all.push(#{ id: ["upgrade", "other"][i], x: 0.04 + i * 0.183, y: 1.405, w: 0.177, h: 0.16, label: ways[i][0] + ": " + ways[i][1].to_lower() + ", for " + counted(up_cost(t), "crystal") }); } }
        all.push(#{ id: "sell", x: 0.42, y: 1.405, w: 0.26, h: 0.16, label: "Sell for " + counted(sell_for(t), "crystal") });
    } else {
        let i = 0;
        for kind in this.kinds() {
            let b = this.button_at(i);
            all.push(#{ id: kind, x: b.x, y: 1.405, w: b.w, h: 0.16, label: about(kind).name + ", " + counted(about(kind).cost, "crystal") });
            i += 1;
        }
    }
    all.push(#{ id: "fast", x: 0.71, y: 1.405, w: 0.12, h: 0.16, label: if this.fast { "Slower" } else { "Faster" } });
    if this.coming.len() == 0 && this.wave < this.waves() { all.push(#{ id: "next", x: 0.845, y: 1.405, w: 0.12, h: 0.16, label: "Next wave now" }); }
    all.push(this.map_button());
    all.push(#{ id: "rain", x: 0.03, y: 0.145, w: 0.115, h: 0.115, label: if (this.rain ?? 0.0) >= 1.0 { "Goo rain" } else { "Goo rain, " + ((this.rain ?? 0.0) * 100.0).to_int() + " percent full" } });
    all
}

// Where every free square is on the screen. The camera never moves, so once is enough.
fn find_squares() {
    look();
    for z in 0..deep() { for x in 0..wide() {
        if this.road.contains([x, z]) || this.blocks.contains([x, z]) { continue; }
        let a = on_screen(x - 4.5, 0, z - 6.0);
        let b = on_screen(x - 3.5, 0, z - 5.0);
        this.squares.push(#{ id: "at " + x + " " + z, aim: true, at: z * wide() + x, x: a.x, y: a.y, w: b.x - a.x, h: b.y - a.y, label: "Grass, row " + (z + 1) + ", column " + (x + 1) });
    } }
}

fn open_map() { this.before = this.phase; this.phase = "map"; }

fn on_spot(id) {
    this.catch_up();
    if this.talk_spot(id) { return true; }
    if id == "map" { sound("tap"); this.open_map(); return true; }
    if this.phase == "map" {
        sound("tap");
        if id == "close" { this.phase = this.before; }
        else { let n = map_choice(this.map(), id); if n > 0 { this.play_map(n); } }
        return true;
    }
    if this.phase != "play" {
        if id == "other" && this.phase != "won" && !this.can_go_back() { return false; }
        if id != "go" && id != "other" { return false; }
        sound("tap");
        if this.phase == "lost" { if id == "go" && this.can_go_back() { this.go_back(); } else { this.lay_out(); } } else {
            if (this.offer ?? []).len() == 2 { this.gift = this.offer[if id == "go" { 0 } else { 1 }]; } else { this.gift = ""; }
            this.play_map(this.stage + 1);
            if this.gift != "" { rise(gift_of(this.gift).says, 0.5, 0.6, 0.07, "light"); sound("full"); }
        }
        return true;
    }
    switch id {
        "cannon" | "slimer" | "wizard" | "lamp" => { this.picked = id; sound("place"); }
        "fast" => { this.fast = !this.fast; }
        "next" => this.call_wave(),
        "rain" => this.let_it_rain(),
        "upgrade" | "other" => {
            let t = this.towers[this.chosen];
            if this.crystals < up_cost(t) { sound("no"); return true; }
            this.crystals -= up_cost(t);
            this.towers[this.chosen].level += 1;
            if id == "other" { this.towers[this.chosen].other = true; }
            sound("up");
        }
        "sell" => {
            this.crystals += sell_for(this.towers[this.chosen]);
            this.towers.remove(this.chosen);
            this.chosen = -1;
            sound("sell");
        }
        _ => {
            let at = id.split(" ");
            let x = parse_int(at[1]);
            let z = parse_int(at[2]);
            for i in 0..this.towers.len() {
                if this.towers[i].x == x && this.towers[i].z == z && (this.towers[i].goo ?? 0.0) > 0.0 { this.towers[i].goo = 0.0; sound("up"); look(); let q = on_screen(x - 4.0, 1.0, z - 5.5); burst(q.x, q.y, "light", 14); return true; }
                if this.towers[i].x == x && this.towers[i].z == z { this.chosen = if this.chosen == i { -1 } else { i }; return true; }
            }
            // (A press beside a chosen tower only lets go of it)
            if this.chosen >= 0 { this.chosen = -1; return true; }
            let cost = about(this.picked).cost;
            if !this.is_free(x, z) || this.crystals < cost {
                sound("no");
                rise("Need " + cost, 0.5, 1.3, 0.07, "bad");
                return true;
            }
            this.crystals -= cost;
            this.towers.push(#{ kind: this.picked, x: x, z: z, level: 1, wait: 0.2, turn: 180.0, kick: 0.0 });
            sound("place");
        }
    }
    true
}

fn on_key(key) {
    this.catch_up();
    if this.talking() { return this.talk_key(key); }
    if key == "m" && this.phase != "map" { this.open_map(); return true; }
    if this.phase != "play" { return false; }
    let n = switch key { "1" => 0, "2" => 1, "3" => 2, "4" => 3, _ => -1 };
    if n >= this.kinds().len() { return false; }
    if n >= 0 { this.picked = this.kinds()[n]; this.chosen = -1; return true; }
    switch key {
        "n" => { if this.coming.len() == 0 && this.wave < this.waves() { this.call_wave(); } }
        "f" => { this.fast = !this.fast; }
        "r" => this.let_it_rain(),
        _ => return false
    }
    true
}

/* ---- Waves ---- */

// What a wave begins with is kept, so a lost map goes on from there, with half its hearts at least and goos a little weaker each time
fn keep_wave() { this.kept = #{ stage: this.stage, wave: this.wave, towers: this.towers, hearts: this.hearts, crystals: this.crystals, rain: this.rain, sway: this.sway }; }
fn can_go_back() { this.kept != () && this.kept.stage == this.stage && this.kept.wave > 0 }
fn go_back() {
    let k = this.kept;
    this.towers = k.towers; this.crystals = k.crystals; this.rain = max(k.rain ?? 0.0, 0.5); this.sway = k.sway; this.wave = k.wave;
    for i in 0..this.towers.len() { this.towers[i].goo = 0.0; }
    this.hearts = max(k.hearts, setting("hearts") / 2); this.had = this.hearts;
    this.foes = []; this.shots = []; this.coming = []; this.drops = []; this.gap = 0.0; this.rest = 12.0; this.lost = false; this.chosen = -1; this.phase = "play";
    this.eased = min((this.eased ?? 0) + 1, 5);
}

fn call_wave() {
    this.keep_wave();
    if this.wave > 0 && this.rest > 1.0 && this.rest < 19.0 { let more = this.rest.to_int() * 2; this.crystals += more; rise("+" + more, 0.9, 1.36, 0.06, "crystal"); }
    // On the maps without end, goos who got through make the next waves weaker, until a few waves are held again. (Stronger than
    // planned they never are: a bot with good towers lost maps 22 and 60 that way. The maps it held without losing a heart have
    // stronger goos from the start: `stronger` in game.json)
    if this.stage > 8 {
        let lost = (this.had ?? this.hearts) - this.hearts;
        this.sway = limit((this.sway ?? 1.0) + if this.wave == 0 { 0.0 } else if lost > 2 { -0.12 } else if lost > 0 { -0.05 } else { 0.02 }, 0.65, 1.0);
        this.had = this.hearts;
    }
    this.wave += 1;
    let n = this.wave;
    let list = this.who_comes(n);
    // Now and then somebody made of gold tries to slip by with a sack of crystals
    if n > 2 && (n % 3 == 0 || this.took("gold")) { list.insert(list.len() / 2, "golden"); }
    if n == this.waves() && this.spot_on().boss != () { list.push("boss"); }
    this.coming = list;
    this.gap = 0.0;
    this.rest = 20.0;
    sound("wave");
    rise(if n == this.waves() { "Last wave!" } else { "Wave " + n }, 0.5, 0.6, 0.13, "light");
}

fn who_comes(n) {
    let from = this.spot_on().from;
    let since = |kind| from[kind] != () && n >= from[kind];
    let list = [];
    for i in 0..5 + n * 4 / 3 {
        list.push(if since.call("shell") && i % 4 == 2 { "shell" } else if since.call("split") && i % 4 == 1 { "split" } else if since.call("quick") && i % 4 == 3 { "quick" } else if since.call("tank") && i % 5 == 4 { "tank" } else { "gloom" });
    }
    list
}

// A cloud over whoever is furthest along, and everybody close to them. It fills up again as goos pop.
fn let_it_rain() {
    if (this.rain ?? 0.0) < 1.0 || this.foes.len() == 0 { sound("no"); return; }
    let first = this.foes[0];
    for f in this.foes { if f.far > first.far { first = f; } }
    let p = this.on_path(first);
    this.rain = 0.0;
    this.drops = [#{ x: p[0], z: p[1], left: 1.6 }];
    sound("rain");
}

// The rain hits everybody under it a few times, by a part of what they had, and leaves them slow
fn raining(seconds) {
    if (this.drops ?? []).len() == 0 { return; }
    let d = this.drops[0];
    let was = (d.left * 5.0).to_int();
    d.left -= seconds;
    this.drops = if d.left > 0.0 { [d] } else { [] };
    if (d.left * 5.0).to_int() == was { return; }
    let i = 0;
    while i < this.foes.len() {
        let f = this.foes[i];
        let p = this.on_path(f);
        if distance(p[0], p[1], d.x, d.z) < 1.9 {
            this.foes[i].slow = 2.6;
            if (f.aim ?? 0.0) > 0.0 { this.foes[i].aim = 0.0; this.foes[i].next = 6.0; rise("Rained off!", 0.5, 0.9, 0.08, "light"); }
            this.foes[i].hp -= f.most * (if f.kind == "boss" { 0.012 } else { 0.05 });
            if this.foes[i].hp <= 0.0 { this.land(#{ kind: "rain", to: f.id, tx: p[0], tz: p[1], hit: 1.0 }); continue; }
        }
        i += 1;
    }
}

fn send(kind) {
    let hp = 24.0 * this.spot_on().hard * (this.sway ?? 1.0) * (this.more ?? 1.0) * (1.0 - (this.eased ?? 0) * 0.1);
    for i in 1..this.wave { hp *= 1.19; }
    hp *= switch kind { "quick" => 0.6, "tank" => 2.6, "split" => 1.3, "shell" => 1.2, "golden" => 0.9, "boss" => this.spot_on().tough, _ => 1.0 };
    this.foes.push(#{ id: this.next_id, kind: kind, hp: hp, most: hp, far: 0.0, slow: 0.0, way: this.next_id % this.paths.len() });
    this.next_id += 1;
}

fn pace(kind) { switch kind { "quick" => 1.75, "golden" => 1.35, "tank" => 0.7, "shell" => 0.85, "boss" => 0.55, _ => 1.0 } }

// Where something that far along the path is, in the scene
fn on_path(f) {
    let path = this.paths[f.way ?? 0];
    let i = limit(f.far.to_int(), 0, path.len() - 2);
    let a = path[i];
    let b = path[i + 1];
    let part = f.far - i;
    [a[0] + (b[0] - a[0]) * part - 4.0, a[1] + (b[1] - a[1]) * part - 5.5, (b[0] - a[0]) * 1.0, (b[1] - a[1]) * 1.0]
}

fn on_frame(seconds) {
    this.catch_up();
    if this.squares.len() == 0 { this.find_squares(); }
    seconds = min(seconds, 0.05);
    if this.talk_frame(seconds) { return true; }
    if this.phase != "play" { return false; }
    for i in 0..if this.fast { 3 } else { 1 } { if this.phase == "play" { this.move_on(seconds); } }
    true
}

fn win() {
    this.phase = "won"; this.offers();
    // (A wave that was tried again leaves one star)
    this.won = if (this.eased ?? 0) > 0 { 1 } else if this.hearts >= setting("hearts") * 9 / 10 { 3 } else if this.hearts >= setting("hearts") / 2 { 2 } else { 1 };
    // (Only the eight on the map keep their stars)
    if this.stage < 9 {
        while this.stars.len() < this.stage { this.stars.push(0); }
        this.stars[this.stage - 1] = max(this.stars[this.stage - 1], this.won);
    }
    this.reached = max(this.reached, this.stage + 1);
    this.chosen = -1;
    sound("win");
    this.tell("win" + this.stage);
}

fn is_won() { this.wave >= this.waves() && this.coming.len() == 0 && this.foes.len() == 0 && !this.lost }

// A boss stops now and then, swells, and throws goo at the closest tower, which can't shoot until it dries or you tap it. Rain on a
// boss who's swelling stops that
fn throw_long() { 1.2 }
fn boss_turn(f, seconds) {
    if (f.aim ?? 0.0) > 0.0 {
        f.aim -= seconds;
        if f.aim > 0.0 { return f; }
        for i in 0..this.towers.len() {
            let t = this.towers[i];
            if t.x == f.at[0] && t.z == f.at[1] {
                this.towers[i].goo = if this.stage < 5 { 6.0 } else { 25.0 }; sound("ouch"); shake(0.3); look();
                let q = on_screen(t.x - 4.0, 1.2, t.z - 5.5); burst(q.x, q.y, "bad", 20); rise("Tap it clean!", limit(q.x, 0.25, 0.75), q.y - 0.06, 0.06, "light");
            }
        }
        f.next = if this.stage < 5 { 5.0 } else { 2.6 };
        return f;
    }
    f.next = (f.next ?? 3.0) - seconds;
    if f.next > 0.0 { return f; }
    let p = this.on_path(f); let near = 3.6;
    for t in this.towers { let far = distance(p[0], p[1], t.x - 4.0, t.z - 5.5); if far < near && (t.goo ?? 0.0) <= 0.0 { near = far; f.at = [t.x, t.z]; f.aim = throw_long(); } }
    if (f.aim ?? 0.0) > 0.0 { sound("warn"); } else { f.next = 0.5; }
    f
}

fn move_on(seconds) {
    this.time += seconds;
    this.raining(seconds);
    if this.coming.len() > 0 {
        this.gap -= seconds;
        if this.gap <= 0.0 { this.send(this.coming.remove(0)); this.gap = 1.1; }
    } else if this.wave < this.waves() {
        this.rest -= seconds;
        if this.rest <= 0.0 { this.call_wave(); }
    }

    let i = 0;
    while i < this.foes.len() {
        let f = this.foes[i];
        f.slow = max(f.slow - seconds, 0.0);
        if f.slow <= 0.0 && f.stuck == true { f.stuck = false; }
        if f.kind == "boss" { f = this.boss_turn(f, seconds); if (f.aim ?? 0.0) > 0.0 { this.foes[i] = f; i += 1; continue; } }
        f.far += pace(f.kind) * (if f.stuck == true { 0.3 } else if f.slow > 0.0 { 0.5 } else { 1.0 }) * seconds;
        if f.far >= this.paths[f.way ?? 0].len() - 1.0 {
            this.foes.remove(i);
            // (The golden one only gets away with its sack)
            if f.kind == "golden" { rise("It got away!", 0.5, 1.2, 0.07, "gold"); sound("no"); continue; }
            this.hearts -= switch f.kind { "boss" => if this.stage < 7 { 10 } else { 20 }, "tank" => 2, _ => 1 };
            shake(0.5);
            sound("ouch");
            if this.hearts <= 0 { this.hearts = 0; this.lost = true; this.phase = "lost"; this.chosen = -1; sound("lose"); }
            continue;
        }
        this.foes[i] = f;
        i += 1;
    }

    let lamps = this.towers.filter(|t| t.kind == "lamp");
    for i in 0..this.towers.len() {
        let t = this.towers[i];
        if (t.goo ?? 0.0) > 0.0 { this.towers[i].goo = t.goo - seconds; continue; }
        if t.kind == "lamp" { continue; }
        t.wait -= seconds * bright(t, lamps);
        t.kick = max(t.kick - seconds * 4.0, 0.0);
        let reach = this.reach_of(t);
        // The foe in reach that's closest to the crystal
        let best = (); let next = ();
        for f in this.foes {
            if best != () && f.far < best.far && (t.other != true || t.kind != "cannon") { continue; }
            let p = this.on_path(f);
            if distance(p[0], p[1], t.x - 4.0, t.z - 5.5) > reach { continue; }
            if best == () || f.far >= best.far { next = best; best = f; } else if next == () || f.far > next.far { next = f; }
        }
        if best != () {
            let p = this.on_path(best);
            t.turn = atan(p[0] - (t.x - 4.0), p[1] - (t.z - 5.5)) * 57.29578;
            if t.wait <= 0.0 {
                t.wait = about(t.kind).wait;
                t.kick = 1.0;
                this.shots.push(#{ kind: t.kind, x: t.x - 4.0, y: 1.0, z: t.z - 5.5, to: best.id, tx: p[0], tz: p[1], hit: this.hit_of(t), other: t.other == true });
                if t.other == true && t.kind == "cannon" && next != () { let q = this.on_path(next); this.shots.push(#{ kind: t.kind, x: t.x - 4.0, y: 1.3, z: t.z - 5.5, to: next.id, tx: q[0], tz: q[1], hit: this.hit_of(t), other: false }); }
                sound("shoot");
            }
        }
        this.towers[i] = t;
    }

    let i = 0;
    while i < this.shots.len() {
        let s = this.shots[i];
        for f in this.foes { if f.id == s.to { let p = this.on_path(f); s.tx = p[0]; s.tz = p[1]; } }
        let far = distance(s.x, s.z, s.tx, s.tz);
        let step = (if s.kind == "wizard" { 13.0 } else { 8.0 }) * seconds;
        if far <= step {
            this.shots.remove(i);
            this.land(s);
            continue;
        }
        s.x += (s.tx - s.x) / far * step;
        s.z += (s.tz - s.z) / far * step;
        s.y += (0.35 - s.y) * step / far;
        this.shots[i] = s;
        i += 1;
    }
    if this.is_won() { this.win(); }
}

fn land(s) {
    // A forked bolt goes on to the two closest around whoever it hit
    if s.kind == "wizard" && s.other == true {
        let more = [];
        for f in this.foes { if f.id == s.to { continue; } let p = this.on_path(f); let far = distance(p[0], p[1], s.tx, s.tz); if far < 2.2 { more.push([far, f.id, p[0], p[1]]); } }
        more.sort(|a, b| sign_of(a[0] - b[0]));
        for i in 0..min(more.len(), 2) { let m = more[i]; this.shots.push(#{ kind: "wizard", x: s.tx, y: 0.5, z: s.tz, to: m[1], tx: m[2], tz: m[3], hit: s.hit * 0.6, other: false }); }
    }
    let born = [];
    let i = 0;
    while i < this.foes.len() {
        let f = this.foes[i];
        let p = this.on_path(f);
        let near = if s.kind == "slimer" { distance(p[0], p[1], s.tx, s.tz) < 1.25 } else { f.id == s.to };
        if near {
            // (A shield takes the same from every hit, so a few hard ones beat many small ones)
            f.hp -= if f.kind == "shell" { max(s.hit - 8.0, 1.0) } else { s.hit };
            if s.kind == "slimer" { f.slow = 2.2; if s.other == true { f.slow = 3.4; f.stuck = true; } }
            if f.hp <= 0.0 {
                let gives = switch f.kind { "quick" => 7, "tank" => 14, "shell" => 11, "split" => 5, "drip" => 3, "boss" => 80, "golden" => 60, _ => 8 };
                for t in this.towers { if t.kind == "lamp" && t.other == true && distance(p[0], p[1], t.x - 4.0, t.z - 5.5) < 2.4 { gives += gives / 2 + 1; break; } }
                if s.kind != "rain" { let was = this.rain ?? 0.0; this.rain = min(was + (if f.kind == "boss" { 1.0 } else if this.took("rain") { 0.1 } else { 0.05 }), 1.0); if was < 1.0 && this.rain >= 1.0 { sound("full"); } }
                if f.kind == "golden" { sound("up"); shake(0.2); }
                this.crystals += gives;
                this.foes.remove(i);
                if f.kind == "split" { for n in 0..2 { born.push(#{ kind: "drip", hp: f.most * 0.35, most: f.most * 0.35, far: max(f.far - n * 0.6, 0.0), slow: f.slow, way: f.way ?? 0 }); } }
                look();
                let at = on_screen(p[0], 0.5, p[1]);
                burst(at.x, at.y, if f.kind == "golden" { "gold" } else { f.kind }, if f.kind == "golden" { 34 } else { 10 });
                rise("+" + gives, at.x, at.y - 0.03, 0.045, "crystal");
                sound("pop");
                continue;
            }
            this.foes[i] = f;
        }
        i += 1;
    }
    for f in born { f.id = this.next_id; this.next_id += 1; this.foes.push(f); }
}

fn finished() { false }

fn status() {
    if this.phase == "map" { return "Map of the lands"; }
    this.spot_on().name + ", wave " + this.wave + " of " + this.waves() + ". Hearts: " + this.hearts + ". Crystals: " + this.crystals
}

/* ---- Drawing. Square x, z is around x - 4, z - 5.5 in the scene. ---- */

fn look() { camera(0, 13.6, 8.6, 0, 0, 0.5, 43); }

fn tree(x, z, size, color) {
    solid_tree(#{ x: x, y: 0, z: z, w: size * 1.25, h: size * 1.7, color: color, trunk: "wood", seed: x * 3.1 + z * 1.7 });
}

fn draw_tower(t, x, z, name) {
    let s = sin(t.turn / 57.29578);
    let c = cos(t.turn / 57.29578);
    let big = 0.62 + t.level * 0.07;
    solid_can(#{ x: x, y: 0.17, z: z, w: 0.86, h: 0.36, top: 0.86, round: 0.05, color: "rock", look: "stone" });
    if t.level > 1 { solid_can(#{ x: x, y: 0.35, z: z, w: 0.8, h: 0.08, round: 0.02, color: if t.level == 3 { "gold" } else { "steel" } }); }
    let foot = 0.36;
    solid_goo(#{ name: name, x: x - s * t.kick * 0.1, y: foot, z: z - c * t.kick * 0.1, w: big, h: big * 0.95, turn: t.turn, color: t.kind, mood: if t.kick > 0.3 { "angry" } else { "happy" }, wears: switch t.kind { "wizard" => ["wizard_hat", "wand"], "slimer" => ["sprout"], "lamp" => ["halo"], _ => [] }, loose: 0.6 });
    if t.kind == "lamp" {
        // A lantern held up on each side, brighter with each level
        for side in [-1, 1] {
            let lx = x + side * 0.4;
            solid_can(#{ x: lx, y: foot + 0.24, z: z + 0.12, w: 0.06, h: 0.5, color: "wood" });
            solid_ball(#{ x: lx, y: foot + 0.56 + wave(1.6, side) * 0.02, z: z + 0.12, size: 0.2 + t.level * 0.035, color: "lampglow", look: "glow" });
        }
    }
    if t.kind == "cannon" {
        let far = 0.42 - t.kick * 0.14;
        solid_can(#{ x: x + s * far, y: foot + big * 0.3, z: z + c * far, w: 0.26 + t.level * 0.03, h: 0.5, top: 1.15, round: 0.03, turn: t.turn, tilt: 90, color: "steel" });
        solid_can(#{ x: x + s * (far + 0.25), y: foot + big * 0.3, z: z + c * (far + 0.25), w: 0.36 + t.level * 0.03, h: 0.1, round: 0.03, turn: t.turn, tilt: 90, color: if t.level == 3 { "gold" } else { "steel" } });
    }
    if t.kind == "slimer" {
        solid_ball(#{ x: x + s * 0.4, y: foot + big * 0.32 + (1.0 - t.kick) * 0.05, z: z + c * 0.4, size: 0.34 * (1.0 - t.kick * 0.6), color: "slime", look: "jelly" });
    }
}

fn draw_map() {
    let lands = content("lands");
    for i in 0..4 {
        let top = 1.31 - (i + 1) * 0.285;
        plain_rect(-2.0, if i == 3 { -1.0 } else { top }, 5.0, if i == 3 { top + 1.285 } else if i == 0 { 2.0 } else { 0.285 }, lands[i].map);
        for k in 0..6 { plain_oval([-0.1, 0.3, 0.68, 0.94, -0.5, 1.2][k], top + 0.05 + (k * 5 % 4) * 0.05, 0.3, 0.09, fade(lands[i].ground2, 0.5)); }
        text(lands[i].name, 0.84, top + 0.045, 0.037, "light");
        // Its crystal, gray until somebody has kept it safe
        let safe = this.stars.len() >= i * 2 + 2;
        sign("gem", 0.77, top + 0.085 + (if safe { wave(1.4, i * 1.0) * 0.006 } else { 0.0 }), 0.15, 0.15, if safe { lands[i].crystal } else { "closed" });
        if safe { sign("check", 0.875, top + 0.175, 0.07, 0.07, "light"); }
    }
    text("The Goo Lands", 0.5, 0.075, 0.07, "light");
    let map = this.map();
    draw_map_stars(map, 0.34, 0.112);
    draw_map_path(map);
}

// What stands on a square where nothing can be built
fn draw_block(x, z, n, l) {
    switch l.block {
        "water" => solid_block(#{ x: x, y: 0.0, z: z, w: 1.0, h: 0.06, d: 1.0, color: "water", look: "water", flow: 0.2 }),
        "wall" => {
            let h = 0.45 + luck(n + 3) * 0.6;
            solid_can(#{ x: x, y: h / 2.0, z: z, w: 0.5, h: h, color: "pillar", look: "stone" });
            solid_block(#{ x: x + 0.05, y: 0.08, z: z + 0.08, w: 0.8, h: 0.18, d: 0.7, turn: luck(n) * 50.0, round: 0.04, color: "pillar", look: "stone" });
        }
        "spike" => for k in 0..3 { solid_can(#{ x: x + (k - 1) * 0.24, y: 0.3 + (k % 2) * 0.12, z: z + (k % 2) * 0.16 - 0.05, w: 0.34, h: 0.7 + (k % 2) * 0.25, top: 0, color: "gloom", look: "jelly" }); },
        _ => { solid_ball(#{ x: x, y: 0.16, z: z, w: 0.8, h: 0.6, color: "rock", look: "stone" }); solid_ball(#{ x: x + 0.28, y: 0.08, z: z + 0.22, w: 0.4, h: 0.3, color: "rock", look: "stone" }); }
    }
}

fn draw() {
    this.catch_up();
    if this.phase == "map" { this.draw_map(); return; }
    let l = this.ground();
    look();
    // (All one lawn: pieces laid side by side show their edges in the grass)
    solid_block(#{ x: 0, y: -0.47, z: 0, w: 140, h: 0.9, d: 140, color: mix(l.ground, l.ground2, 0.5), look: "grass" });
    for n in 0..this.blocks.len() { let at = this.blocks[n]; draw_block(at[0] - 4.0, at[1] - 5.5, at[1] * 9 + at[0], l); }
    for at in this.road { solid_block(#{ x: at[0] - 4.0, y: 0.0, z: at[1] - 5.5, w: 1.02, h: 0.07, d: 1.02, color: l.path, look: "stone" }); }
    for n in 0..34 {
        let side = if n % 2 == 0 { -1 } else { 1 };
        let z = -8.5 + n * 0.47;
        let x = side * (5.5 + luck(n) * 1.6);
        if luck(n + 60) < 0.72 { tree(x, z, 0.8 + luck(n + 30) * 0.6, l.leaves); } else { solid_ball(#{ x: x, y: 0.1, z: z, w: 1.0, h: 0.7, color: "rock", look: "stone" }); }
    }
    // (Fewer further out, for full screen)
    for n in 0..16 { tree((if n % 2 == 0 { -1 } else { 1 }) * (8.5 + luck(n + 90) * 7.0), -8.0 + n * 0.9, 0.9 + luck(n + 110) * 0.6, l.leaves); }
    for n in 0..9 { tree(-5.0 + n * 1.25, -7.4 - luck(n + 7), 1.0 + luck(n) * 0.5, l.leaves); }

    // Flowers and tufts of grass around the lawn, bending in the wind
    for n in 0..22 {
        let side = if n % 2 == 0 { -1 } else { 1 };
        let x = side * (4.72 + luck(n + 210) * 0.5);
        let z = -5.6 + n * 0.55;
        let lean = wave(1.3, n * 0.7) * 9.0;
        if n % 3 == 0 {
            solid_can(#{ x: x, y: 0.2, z: z, w: 0.05, h: 0.34, roll: lean * 0.5, color: "good" });
            solid_ball(#{ x: x - lean * 0.002, y: 0.4, z: z, w: 0.26, h: 0.16, color: ["heart", "light", "gold", "bolt"][n % 4] });
        } else {
            for b in -1..2 { solid_can(#{ x: x + b * 0.09, y: 0.14, z: z, w: 0.1, h: if b == 0 { 0.4 } else { 0.3 }, top: 0.02, roll: lean - b * 20.0, color: l.leaves }); }
        }
    }

    // Where they come from, and the crystal
    for path in this.paths {
        let first = path[1];
        for s in [-1, 1] { solid_can(#{ x: first[0] - 4.0 + s * 0.62, y: 0.7, z: -5.9, w: 0.4, h: 1.5, color: "rock", look: "stone" }); }
        solid_block(#{ x: first[0] - 4.0, y: 1.5, z: -5.9, w: 1.8, h: 0.36, d: 0.5, round: 0.08, color: "rock", look: "stone" });
        solid_block(#{ x: first[0] - 4.0, y: 0.65, z: -6.05, w: 0.9, h: 1.4, d: 0.1, color: "gloom", look: "glow" });
    }
    let last = this.paths[0][this.paths[0].len() - 1];
    let bob = 0.85 + sin(this.time * 2.0) * 0.08;
    solid_can(#{ x: last[0] - 4.0, y: 0.15, z: last[1] - 5.5, w: 1.1, h: 0.3, top: 0.8, round: 0.05, color: "rock", look: "stone" });
    let home = [last[0] - 4.0, last[1] - 5.5];
    solid_can(#{ x: home[0], y: 0.32, z: home[1], w: 0.74, h: 0.06, round: 0.02, color: "gold" });
    // (Once it's lost it lies there gray, in pieces)
    if this.lost {
        for i in 0..5 { let a = i * 1.3; solid_block(#{ x: home[0] + sin(a) * 0.34, y: 0.42, z: home[1] + cos(a) * 0.3, w: 0.24, h: 0.24, d: 0.12, tilt: -60, roll: i * 53.0, round: 0.03, color: "steel" }); }
    } else {
        // A cut gem that faces you, since you look down on it, with stars around it
        let sway = wave(0.8, 0.0) * 7.0;
        solid_block(#{ x: home[0], y: bob + 0.1, z: home[1], w: 0.56, h: 0.56, d: 0.2, tilt: -52, roll: 45 + sway, round: 0.09, color: l.crystal, look: "jelly" });
        solid_block(#{ x: home[0], y: bob + 0.2, z: home[1] + 0.08, w: 0.3, h: 0.3, d: 0.1, tilt: -52, roll: 45 + sway, round: 0.04, color: "crystal2", look: "glow" });
        for i in 0..3 {
            let a = (this.time * 50.0 + i * 120.0) / 57.29578;
            solid_star(#{ x: home[0] + sin(a) * 0.6, y: 0.6 + 0.06 * wave(1.6, i * 2.0), z: home[1] + cos(a) * 0.6, size: 0.2, d: 0.08, tilt: -52, roll: sway * 3.0, color: "crystal2", look: "glow" });
        }
    }

    for i in 0..this.towers.len() {
        let t = this.towers[i];
        draw_tower(t, t.x - 4.0, t.z - 5.5, "tower " + t.x + " " + t.z);
        if (t.goo ?? 0.0) > 0.0 { let part = min(t.goo / 1.5, 1.0); for k in 0..4 { let a = k * 1.571 + 0.4; solid_ball(#{ x: t.x - 4.0 + sin(a) * 0.28, y: 0.95 - k % 2 * 0.3, z: t.z - 5.5 + cos(a) * 0.28, w: 0.5 * part, h: 0.42 * part, color: content("people")[this.spot_on().boss ?? "murk"].color }); } }
        if i == this.chosen { solid_can(#{ x: t.x - 4.0, y: 0.07, z: t.z - 5.5, w: this.reach_of(t) * 2.0, h: 0.04, color: "reach" }); }
    }
    // Under a finger: the square it's on, and how far a tower there would reach
    let aim = if this.phase == "play" && !this.talking() { aimed() } else { () };
    if aim != () && "id" in aim && aim.id.starts_with("at ") {
        let at = aim.id.split(" "); let x = parse_int(at[1]); let z = parse_int(at[2]); let free = this.is_free(x, z);
        if free { solid_can(#{ x: x - 4.0, y: 0.07, z: z - 5.5, w: this.reach_of(#{ kind: this.picked, level: 1 }) * 2.0, h: 0.04, color: "reach" }); }
        solid_block(#{ x: x - 4.0, y: 0.09, z: z - 5.5, w: 0.96, h: 0.08, d: 0.96, round: 0.03, color: if !free || this.crystals >= about(this.picked).cost { "gold" } else { "heart" }, look: "glow" });
    }
    // (A game kept from before the story can have a boss on a map without one)
    let boss = content("people")[this.spot_on().boss ?? "murk"];
    for f in this.foes {
        let p = this.on_path(f);
        let size = switch f.kind { "quick" => 0.58, "drip" => 0.46, "split" => 0.86, "tank" => 0.92, "boss" => 1.35, _ => 0.72 };
        let hop = abs(sin(f.far * 5.0)) * 0.12;
        if (f.aim ?? 0.0) > 0.0 {
            // It swells, and its goo flies over to the tower, which has a ring of lights around it
            let part = limit(1.0 - f.aim / throw_long(), 0.0, 1.0); size *= 1.0 + part * 0.25;
            let tx = f.at[0] - 4.0; let tz = f.at[1] - 5.5;
            for k in 0..10 { let a = k * 0.6283 + this.time * 2.0; solid_ball(#{ x: tx + sin(a) * 0.62, y: 0.25, z: tz + cos(a) * 0.62, size: 0.13, color: "light", look: "glow" }); }
            solid_ball(#{ x: p[0] + (tx - p[0]) * part, y: 1.5 + sin(part * 3.14159) * 1.4, z: p[1] + (tz - p[1]) * part, size: 0.45, color: boss.color });
        }
        solid_goo(#{ name: "foe" + f.id, x: p[0], y: 0.04 + hop, z: p[1], w: size * (1.12 - hop), h: size * (0.9 + hop), turn: atan(p[2], p[3]) * 57.29578, color: if f.kind == "boss" { boss.color } else if f.kind == "drip" { "split" } else if f.kind == "golden" { "gold" } else { f.kind }, mood: if this.lost { "joy" } else if f.slow > 0.0 { "worried" } else { "angry" }, eyes: if f.kind == "quick" { "slits" } else if f.kind == "tank" { "one" } else { "round" }, wears: switch f.kind { "boss" => boss.wears, "tank" => ["horns"], "shell" => ["shield"], "split" => ["bow"], _ => [] } });
        if f.kind == "golden" { solid_ball(#{ x: p[0], y: 0.95 + hop, z: p[1], w: 0.42, h: 0.36, color: "crystal", look: "jelly" }); for q in 0..2 { let a = this.time * 5.0 + q * 3.14; solid_star(#{ x: p[0] + sin(a) * 0.5, y: 0.7, z: p[1] + cos(a) * 0.5, size: 0.18, d: 0.06, tilt: -50, color: "lampglow", look: "glow" }); } }
        if f.slow > 0.0 { solid_ball(#{ x: p[0], y: 0.06, z: p[1], w: size * 1.7, h: 0.08, color: "slime", look: "jelly" }); }
    }
    for s in this.shots {
        switch s.kind {
            "wizard" => solid_star(#{ x: s.x, y: s.y, z: s.z, size: 0.42, d: 0.16, tilt: -50, roll: this.time * 700.0, color: "bolt", look: "glow" }),
            "slimer" => solid_ball(#{ x: s.x, y: s.y, z: s.z, size: 0.34, color: "slime", look: "jelly" }),
            _ => solid_ball(#{ x: s.x, y: s.y, z: s.z, size: 0.24, color: "shot", look: "jelly" })
        }
    }

    for d in this.drops ?? [] {
        solid_ball(#{ x: d.x, y: 0.05, z: d.z, w: 3.7, h: 0.08, color: "slime", look: "jelly" });
        for k in 0..3 { solid_ball(#{ x: d.x + (k - 1) * 0.75, y: 3.0 + (k % 2) * 0.25, z: d.z, w: 1.5, h: 0.9, color: "slimer", look: "jelly" }); }
        for k in 0..14 { let y = 2.7 - (this.time * 4.5 + luck(k) * 2.6) % 2.6; let a = k * 2.4; let out = 0.3 + luck(k + 20) * 1.2; solid_ball(#{ x: d.x + sin(a) * out, y: y, z: d.z + cos(a) * out, w: 0.13, h: 0.3, color: "slime", look: "jelly" }); }
    }

    /* Over the scene */
    for f in this.foes {
        if f.hp >= f.most { continue; }
        let p = this.on_path(f);
        let at = on_screen(p[0], (switch f.kind { "boss" => 2.0, "tank" => 1.4, _ => 0.95 }), p[1]);
        let w = if f.kind == "boss" { 0.12 } else { 0.07 };
        plain_rect(at.x - w / 2.0, at.y, w, 0.013, "dark");
        plain_rect(at.x - w / 2.0, at.y, w * f.hp / f.most, 0.013, "good");
    }
    rect(0.03, 0.03, 0.27, 0.095, 0.047, "panel");
    picture("heart", 0.05, 0.047, 0.062, 0.062, "heart");
    text_left("" + this.hearts, 0.13, 0.08, 0.06, "ink");
    rect(0.34, 0.03, 0.32, 0.095, 0.047, "panel");
    text("Wave " + this.wave + "/" + this.waves(), 0.5, 0.08, 0.05, "ink");
    rect(0.7, 0.03, 0.27, 0.095, 0.047, "panel");
    picture("gem", 0.72, 0.046, 0.06, 0.064, "crystal");
    text_left("" + this.crystals, 0.79, 0.08, 0.06, "ink");
    if this.coming.len() == 0 && this.wave < this.waves() && this.phase == "play" && !this.talking() {
        // Who comes next, to build for them in time
        let kinds = []; for kind in this.who_comes(this.wave + 1) { if !kinds.contains(kind) { kinds.push(kind); } }
        if this.wave + 1 == this.waves() && this.spot_on().boss != () { kinds.push("boss"); }
        let w = 0.4 + kinds.len() * 0.06; let x = 0.5 - w / 2.0;
        rect(x, 0.14, w, 0.078, 0.039, "dark");
        text("Next wave in " + this.rest.to_int(), x + 0.195, 0.181, 0.036, "light");
        for i in 0..kinds.len() { let kind = kinds[i]; goo(#{ name: "next" + kind, x: x + 0.378 + i * 0.06, y: 0.15, size: 0.056, color: if kind == "boss" { content("people")[this.spot_on().boss].color } else { kind }, mood: "angry", eyes: if kind == "quick" { "slits" } else if kind == "tank" { "one" } else { "round" } }); }
    }

    draw_map_button(this.map_button());
    if this.talking() {
        this.draw_talk();
        return;
    }
    if this.phase != "play" {
        let won = this.phase == "won";
        draw_card(#{ title: if won { "The crystal is safe!" } else { "The crystal is lost" }, good: won, stars: if won { this.won }, goo: "cannon", says: if !won { "You reached wave " + this.wave + " of " + this.waves() } else if (this.offer ?? []).len() == 2 { "What will you take to the next map?" } }, this.buttons());
        return;
    }

    if (this.gift ?? "") != "" { oval(0.045, 0.275, 0.085, 0.085, "dark"); sign(gift_of(this.gift).sign, 0.0625, 0.2925, 0.05, 0.05, "crystal"); }
    // The goo rain: a cloud that fills up, and jumps about once it's full
    let full = this.rain ?? 0.0;
    let ready = full >= 1.0;
    let up = if ready { abs(wave(3.0, 0.0)) * 0.008 } else { 0.0 };
    oval(0.03, 0.145 - up, 0.115, 0.115, if ready { "slimer" } else { "dark" });
    if !ready && full > 0.02 { let r = 0.103 * full; plain_oval(0.0875 - r / 2.0, 0.2025 - r / 2.0, r, r, fade("slimer", 0.8)); }
    sign("cloud", 0.05, 0.166 - up, 0.075, 0.045, "light");
    for i in 0..3 { sign("drop", 0.056 + i * 0.024, 0.213 - up + (if ready { (this.time * 0.05 + i * 0.01) % 0.02 } else { 0.004 }), 0.016, 0.022, "light"); }

    if this.chosen >= 0 && this.towers[this.chosen].level == 2 {
        let ways = ways_of(this.towers[this.chosen].kind);
        rect(0.03, 1.27, 0.66, 0.105, 0.035, "dark");
        for i in 0..2 { text_left(ways[i][0] + ": " + ways[i][1].to_lower(), 0.06, 1.302 + i * 0.043, 0.035, if i == 0 { "light" } else { "crystal2" }); }
    }
    rect(0.015, 1.385, 0.97, 0.2, 0.05, "dark");
    if this.chosen >= 0 {
        let t = this.towers[this.chosen];
        if t.level == 2 {
            let ways = ways_of(t.kind);
            for i in 0..2 {
                let x = 0.04 + i * 0.183;
                rect(x, 1.405, 0.177, 0.16, 0.03, if this.crystals < up_cost(t) { "off" } else { "button" });
                text(ways[i][0], x + 0.0885, 1.455, fits(ways[i][0], 0.16, 0.046), "ink");
                picture("gem", x + 0.026, 1.495, 0.04, 0.043, "cannon");
                text_left("" + up_cost(t), x + 0.074, 1.52, 0.044, "ink");
            }
        } else if t.level < 3 {
            rect(0.04, 1.405, 0.36, 0.16, 0.03, if this.crystals >= up_cost(t) { "button" } else { "off" });
            text("Upgrade", 0.22, 1.455, 0.056, "ink");
            picture("gem", 0.14, 1.495, 0.045, 0.048, "cannon");
            text_left("" + up_cost(t), 0.195, 1.522, 0.05, "ink");
        } else { text(ways_of(t.kind)[if t.other == true { 1 } else { 0 }][0], 0.22, 1.465, 0.052, "light"); text("Best level", 0.22, 1.52, 0.034, "light"); }
        rect(0.42, 1.405, 0.26, 0.16, 0.03, "panel");
        text("Sell", 0.55, 1.455, 0.056, "ink");
        picture("gem", 0.475, 1.495, 0.045, 0.048, "crystal");
        text_left("" + sell_for(t), 0.53, 1.522, 0.05, "ink");
    } else {
        let i = 0;
        for kind in this.kinds() {
            let b = this.button_at(i);
            let mid = b.x + b.w / 2.0;
            let can = this.crystals >= about(kind).cost;
            rect(b.x, 1.405, b.w, 0.16, 0.03, if can { "panel" } else { "off" });
            if this.picked == kind { frame(b.x, 1.405, b.w, 0.16, 0.03, 0.012, "button"); }
            goo(#{ x: mid - 0.045, y: 1.415, size: 0.09, color: kind, mood: if can { "happy" } else { "sleepy" } });
            if kind == "wizard" { triangle(mid - 0.028, 1.4, 0.056, 0.045, "gloom"); }
            if kind == "slimer" { oval(mid - 0.008, 1.405, 0.04, 0.02, "good"); }
            if kind == "cannon" { rect(mid + 0.027, 1.462, 0.05, 0.03, 0.006, "steel"); }
            if kind == "lamp" { sign("sun", mid + 0.022, 1.412, 0.048, 0.048, "gold"); }
            picture("gem", mid - 0.062, 1.515, 0.036, 0.038, "crystal");
            text_left("" + about(kind).cost, mid - 0.02, 1.537, 0.042, "ink");
            i += 1;
        }
    }
    rect(0.71, 1.405, 0.12, 0.16, 0.03, if this.fast { "button" } else { "panel" });
    picture("fast", 0.735, 1.45, 0.07, 0.07, "ink");
    if this.coming.len() == 0 && this.wave < this.waves() {
        rect(0.845, 1.405, 0.12, 0.16, 0.03, "good");
        picture("next", 0.872, 1.45, 0.068, 0.07, "light");
    }
}

/* ---- A demo ---- */
// The last waves of a map are held: towers stand where most of the road is in reach, and get better when there are crystals for it

fn watch_start() {
    this.told = content("tale").keys(); this.talk = []; this.stage = 3 + random(8); this.lay_out(); this.fast = true;
    this.crystals += 700;
    for i in 0..6 { let kind = ["cannon", "wizard", "slimer"][i % 3]; let at = this.watch_place(kind); if at != () { this.towers.push(#{ kind: kind, x: at[0], z: at[1], level: 1 + i % 2, wait: 0.2, turn: 180.0, kick: 0.0 }); } }
    this.wave = max(this.waves() - 4, 0); this.rest = 4.0;
}
fn next_press() {
    if this.phase != "play" { this.acts = (this.acts ?? 0) + 1; return if this.acts == 1 { ["wait", 4.0] } else { "next" }; }
    if (this.rain ?? 0.0) >= 1.0 && this.foes.len() > 3 { return ["spot", "rain"]; }
    for t in this.towers { if (t.goo ?? 0.0) > 0.0 { return #{ act: ["spot", "at " + t.x + " " + t.z], aim: 0.5 }; } }
    if this.chosen >= 0 {
        let t = this.towers[this.chosen];
        if t.level < 3 && this.crystals >= up_cost(t) { return #{ act: ["spot", if t.level == 2 && t.x % 2 == 0 { "other" } else { "upgrade" }], aim: 1.2 }; }
        return ["spot", "at " + t.x + " " + t.z];
    }
    // More towers first, and then better ones
    let kind = ["wizard", "cannon", "slimer"][this.towers.len() % 3];
    if this.towers.len() < 10 && this.crystals >= about(kind).cost {
        if this.picked != kind { return ["spot", kind]; }
        let at = this.watch_place(kind);
        if at != () { return ["spot", "at " + at[0] + " " + at[1]]; }
    }
    for t in this.towers { if t.level < 3 && t.kind != "lamp" && this.towers.len() > 9 && this.crystals >= up_cost(t) { return ["spot", "at " + t.x + " " + t.z]; } }
    if this.foes.len() == 0 && this.coming.len() == 0 && this.wave < this.waves() { return ["spot", "next"]; }
    ()
}
// The free square with most of the road in reach of a tower
fn watch_place(kind) {
    let best = (); let most = 0; let reach = about(kind).reach;
    for z in 1..deep() - 1 { for x in 0..wide() {
        if !this.is_free(x, z) { continue; }
        let n = 0; for r in this.road { if distance(r[0], r[1], x, z) <= reach { n += 1; } }
        if n > most { most = n; best = [x, z]; }
    } }
    best
}
