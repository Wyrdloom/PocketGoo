// Goo Trader. X goes east and Z goes south. A land has `towns` with roads between them, and `day` goes on only on the road
// (or by resting). `load` is what's on the cart: each piece has its good `g`, how it's turned `t`, its place `x`, `y` in
// squares from the back and from the floor, and its squares `c`. A town sells only what it `makes` and buys only what it
// `wants`, so there's nothing to earn by standing still, and every reason a price moves is in `tag`, in words.
// `mode` is town, road, book (the map with the notebook), haggle, or lands.

fn tau() { 6.2831853 }
fn theme() { #{ button_ink: "light", star: "gold", button: "button" } }
fn good_of(g) { content("goods")[g] }
fn lower(words) { words.to_lower() }
fn day_long() { setting("day") }

fn start(puzzle) {
    let game = #{
        mode: "town", sheet: "", time: 0.0, land: 1, reached: 1, stars: [], coins: 0, note: "", note_time: 0.0, away: (), avg: 0.0, last_seen: (),
        parts: [0, 0, 0, 0, 0], treats: 2, flags: #{}, met: [], tries: 0, learnt: [], trips: 0, sold_ever: 0, gain: 0,
        l: #{}, towns: [], roads: [], day: 0.0, here: 0, apart: [], goals: [], seen: [], letters: 0, riders: 0, done: false, visit: 0,
        load: [], marks: [], version: 0, lean: 0.0, pick: (), turn: 0, tags: [], bag: [], deal: (), dealt: false, talks: (), slip: [],
        trip: (), meet: (), spirits: 0.5, orbit: 0.0, tip: 0.0, grab: (), cam: [0.0, 0.0], look_at: -1, page: 0, box: (),
        talk: [], said: 0, quiet: 0.0, told: [], stick: (), pull: [0.0, 0.0]
    };
    game.open_land(1);
    game.tell("start");
    game
}
fn finished() { false }

/* ---- Lands ---- */

fn open_land(n) {
    this.land = n;
    // (What's still on the cart is bought back)
    for p in this.load { this.coins += p.paid; }
    let l = make_level(n);
    this.towns = [];
    for t in l.towns { this.towns.push(#{ name: t.name, x: t.x * 1.0, z: t.z * 1.0, look: t.look, who: t.who, makes: t.makes, wants: t.wants, turns: t.turns ?? #{}, stock: #{}, sold: #{}, took: #{}, rival: "", hearts: 0, brought: 0, jobs: [], jobs_day: -9.0 }); }
    this.roads = [];
    let i = 0;
    for r in l.roads { this.roads.push(#{ a: r.a, b: r.b, rough: r.rough ?? [], toll: r.toll == true, pass: r["pass"] == true, gate: r.gate ?? 0, way: road_way(l, r, i) }); i += 1; }
    l.remove("towns"); l.remove("roads");
    this.l = l;
    this.day = 0.0; this.here = 0; this.goals = []; for g in l.goals { this.goals.push(0); }
    this.seen = []; for t in this.towns { this.seen.push(#{}); }
    this.letters = 0; this.riders = 0; this.gain = 0; this.done = false; this.bag = []; this.slip = []; this.meet = (); this.trip = (); this.load = [];
    this.coins = max(this.coins, l.purse); this.treats = max(this.treats, 2);
    this.repack(); this.measure();
    // Travelers told what they saw close by, a few days ago
    this.day = 0.0; for k in this.links() { this.hear(k[1], -3.0 - k[0] % 3); }
    this.arrive(true);
}
// Writes a town's prices in the notebook, as somebody saw them that day
fn hear(i, day) { let page = this.seen[i]; for g in this.towns[i].makes + this.towns[i].wants { page[g] = [this.tag(i, g).price, day]; } this.seen[i] = page; }

// How high the land is at a place: the tops of its wide, low hills
fn hill_high(hills, x, z) {
    let best = 0.0;
    for h in hills {
        let dx = (x - h[0]) / h[2]; let dz = (z - h[1]) / h[2]; let d = dx * dx + dz * dz;
        if d < 1.0 { let y = h[3] * (4.0 * sqrt(1.0 - d) - 2.8) / 1.2; if y > best { best = y; } }
    }
    best
}
// The points a road goes through, [x, y, z], with a bend in it and an arch where it crosses the river
fn road_way(l, r, seed) {
    let a = l.towns[r.a]; let b = l.towns[r.b];
    let dx = (b.x - a.x) * 1.0; let dz = (b.z - a.z) * 1.0; let long = distance(0, 0, dx, dz);
    let n = max((long / 2.6).to_int(), 4); let way = [];
    for k in 0..n + 1 {
        let t = k * 1.0 / n;
        let off = sin(t * 3.14159) * r.bend + sin(t * tau()) * (luck(seed * 7 + 3) - 0.5) * 3.0;
        let x = a.x + dx * t - dz / long * off; let z = a.z + dz * t + dx / long * off;
        let y = hill_high(l.hills, x, z) + 0.1;
        if l.river != () { let d = abs(z - l.river); if d < 4.4 { y = max(y, 0.12 + 0.75 * (1.0 + cos(d / 4.4 * 3.14159)) / 2.0); } }
        way.push([x, y, z]);
    }
    way
}
fn lay(r) {
    let name = "way " + this.land + " " + r;
    if track(name) { for p in this.roads[r].way { track_point(p[0], p[1], p[2]); } end_track(); }
    name
}
fn season_at(day) { (this.l.season + (day / this.l.turn).floor().to_int()) % 4 }
fn season() { this.season_at(this.day) }
fn season_name(s) { ["Spring", "Summer", "Autumn", "Winter"][s] }
// (Never on the very first trip)
fn is_wet(day) { let k = (day * 1.6).floor().to_int(); k > if this.land == 1 { 3 } else { 1 } && luck(k * 11 + this.land * 5) < this.l.wet }
fn shut(r) { let road = this.roads[r]; if road.pass && this.season() == 3 { "snow" } else if road.gate > 0 && max(this.towns[road.a].hearts, this.towns[road.b].hearts) < road.gate { "gate" } else { "" } }
fn days_of(r) { track_long(this.lay(r)) / (setting("pace") * day_long()) }

// How many days it is from each town to every other by the roads that are open
fn measure() {
    let n = this.towns.len(); let far = [];
    for i in 0..n { let row = []; for j in 0..n { row.push(if i == j { 0.0 } else { 99.0 }); } far.push(row); }
    for r in 0..this.roads.len() { if this.shut(r) != "" { continue; } let d = this.days_of(r); let a = this.roads[r].a; let b = this.roads[r].b; far[a][b] = d; far[b][a] = d; }
    for k in 0..n { for i in 0..n { if far[i][k] > 90.0 { continue; } for j in 0..n { let d = far[i][k] + far[k][j]; if d < far[i][j] { far[i][j] = d; } } } }
    this.apart = far;
}

// A land from the level maker: towns in three bands, roads to the closest ones, and goods so that each is made in one
// place and wanted in others
fn make(plan) {
    let n = limit(plan.towns.round().to_int(), 5, 7);
    let places = shuffled([[-15, 24], [13, 21], [-17, 2], [1, 7], [18, -2], [-12, -19], [7, -14], [17, -27]]);
    let chain = ["flour", "eggs", "honey", "berries", "cheese", "wool", "pots", "cake", "logs", "coal", "cloth", "tea", "lamp", "ice", "toys", "bell"];
    let homes = #{ flour: "mill", eggs: "farm", honey: "hives", berries: "berry fields", cheese: "dairy", wool: "sheep", pots: "kiln", cake: "bakery", logs: "sawmill", coal: "mine", cloth: "loom", tea: "tea garden", lamp: "lamp works", ice: "ice cave", toys: "toy workshop", bell: "forge" };
    let deck = shuffled(chain); let who = shuffled(["grindle", "plume", "pip", "moth", "quill", "bramwell", "tam"]);
    let names = shuffled(content("names")); let ends = shuffled(content("ends"));
    let towns = [];
    for i in 0..n {
        let p = places[i]; let makes = [deck[i], deck[(i + n) % 16]]; if makes[0] == makes[1] || i == n - 1 { makes = [deck[i]]; }
        towns.push(#{ name: names[i] + ends[i], x: p[0] + random(5) - 2, z: p[1] + random(5) - 2, look: homes[makes[0]], who: who[i], makes: makes, wants: [] });
    }
    let made = []; for t in towns { for g in t.makes { if made.contains(g) { return (); } made.push(g); } }
    // (Everything made is wanted in two places or more)
    for g in shuffled(made) { let left = 2; for i in shuffled([0, 1, 2, 3, 4, 5, 6]) { if left > 0 && i < n && !towns[i].makes.contains(g) && towns[i].wants.len() < 5 { towns[i].wants.push(g); left -= 1; } } if left > 0 { return (); } }
    for i in 0..n { for g in shuffled(made) { if towns[i].wants.len() < 4 && !towns[i].wants.contains(g) && !towns[i].makes.contains(g) { towns[i].wants.push(g); } } if towns[i].wants.len() < 3 { return (); } }
    if plan.works { let turns = #{ flour: "cake", wool: "cloth", logs: "toys", coal: "bell" }; for i in 0..n { for g in towns[i].wants { let to = turns[g]; if to != () && towns[i].makes.contains(to) { let one = #{}; one[g] = to; towns[i].turns = one; } } } }
    // Roads: the shortest that join them all, then the shortest others that keep clear of towns and of each other
    let pairs = [];
    for a in 0..n { for b in a + 1..n { pairs.push([distance(towns[a].x, towns[a].z, towns[b].x, towns[b].z), a, b]); } }
    pairs.sort(|p, q| if p[0] < q[0] { -1 } else { 1 });
    let joined = []; for i in 0..n { joined.push(i); }
    let roads = [];
    for turn in 0..2 { for p in pairs {
        let a = towns[p[1]]; let b = towns[p[2]];
        if turn == 0 { if joined[p[1]] == joined[p[2]] { continue; } } else if roads.len() >= n + 1 || p[0] > 36.0 { continue; }
        let fine = p[0] > 11.0;
        for r in roads { if (r.a == p[1] && r.b == p[2]) || crossing(a, b, towns[r.a], towns[r.b]) { fine = false; } }
        for t in towns { if t.name != a.name && t.name != b.name && off_line(a, b, t) < 7.5 { fine = false; } }
        if !fine { continue; }
        let rough = []; if random(4) > 0 { rough.push(0.32 + random() * 0.14); } if p[0] > 24.0 { rough.push(0.62 + random() * 0.14); }
        roads.push(#{ a: p[1], b: p[2], bend: (random() - 0.5) * 4.0, rough: rough });
        if turn == 0 { let old = joined[p[2]]; let now = joined[p[1]]; for i in 0..n { if joined[i] == old { joined[i] = now; } } }
    } }
    for i in 0..n { if joined[i] != joined[0] { return (); } }
    if roads.len() < n { return (); }
    if plan.toll { roads[random(roads.len())].toll = true; }
    // (The last road made only shortens a way there is, so friends can be asked for first)
    if plan.gate { roads[roads.len() - 1].gate = 2; }
    // (A river, where one fits between the towns)
    let river = (); if plan.look != "dunes" { for z in shuffled([-8, -5, -2, 9, 12, 15]) { let free = river == (); for t in towns { if abs(t.z - z) < 7 { free = false; } } if free { river = z; } } }
    let hills = [];
    for k in 0..16 { let x = random(56) - 28; let z = random(66) - 34; let size = 9 + random(4); let free = hills.len() < 6; for t in towns { if distance(t.x, t.z, x, z) < size + 4.0 { free = false; } } if river != () && abs(z - river) < size + 3 { free = false; } if free { hills.push([x, z, size, 1.5 + random() * 0.9]); } }
    let fairs = [];
    for i in shuffled([0, 1, 2, 3, 4, 5, 6]) {
        if i >= n || fairs.len() > 2 { continue; }
        let name = pick(["Pudding", "Kite", "Lantern", "Whistling", "Button", "Moonlight", "Bubble", "Big Hat"]) + " " + pick(["Fair", "Week", "Festival"]);
        fairs.push(#{ name: name, t: i, g: towns[i].wants.extract(0, 2), at: 3 + fairs.len() * 4 + random(3), every: 13 + random(4), lasts: 4, up: 1.4 + random() * 0.15, why: "Everybody is getting ready for the " + name });
    }
    let far = shuffled([1, 2, 3, 4, 5, 6]); let ask = [];
    for i in far { if i < n && ask.len() < 2 { let g = towns[i].wants[random(towns[i].wants.len())]; let fine = true; for q in ask { if q.g == g { fine = false; } } if fine { ask.push(#{ k: "bring", g: g, t: i, n: max(plan.many.to_int() - if good_of(g).shape.len() > 1 { 1 } else { 0 }, 2) }); } } }
    if ask.len() < 2 { return (); }
    ask.push(pick([#{ k: "heart", n: 4 }, #{ k: "letters", n: 4 }, #{ k: "riders", n: 2 }]));
    let coins = plan.coins.to_int() / 20 * 20; ask.push(#{ k: "coins", n: coins });
    #{ name: names[n] + " " + pick(["Vale", "Downs", "Reach", "Country", "Wilds"]), look: plan.look, towns: towns, roads: roads, hills: hills, river: river, season: parse_int(plan.start), turn: 8, wet: if plan.look == "dunes" { 0.0 } else { 0.28 }, hot: plan.look == "dunes", rival: true, purse: 100, fairs: fairs, goals: ask, stars: [16 + coins / 110, 24 + coins / 75] }
}
fn side_of(ax, az, bx, bz, x, z) { (bx - ax) * (z - az) - (bz - az) * (x - ax) }
fn crossing(a, b, c, d) {
    if (a.x == c.x && a.z == c.z) || (a.x == d.x && a.z == d.z) || (b.x == c.x && b.z == c.z) || (b.x == d.x && b.z == d.z) { return false; }
    side_of(a.x, a.z, b.x, b.z, c.x, c.z) * 1.0 * side_of(a.x, a.z, b.x, b.z, d.x, d.z) < 0.0 && side_of(c.x, c.z, d.x, d.z, a.x, a.z) * 1.0 * side_of(c.x, c.z, d.x, d.z, b.x, b.z) < 0.0
}
fn off_line(a, b, t) {
    let dx = b.x - a.x; let dz = b.z - a.z;
    let along = limit(((t.x - a.x) * dx + (t.z - a.z) * dz) * 1.0 / (dx * dx + dz * dz), 0.0, 1.0);
    distance(t.x, t.z, a.x + dx * along, a.z + dz * along)
}

/* ---- Prices, and why they are what they are ---- */

// Fairs, harvests, and feasts come around again and again. Which part of one it is: -2 to 0 days before, then it's on
fn fair_on(f) { let d = (this.day - f.at) % f.every; if this.day < f.at { this.day - f.at } else if d < f.lasts { d } else { d - f.every } }
fn how_much(n) { let k = n.round().to_int(); if k < 1 { "a little" } else { "" + k } }

// Days to the closest town that makes a good, on open roads
fn far_from(i, g) { let best = 9.0; for j in 0..this.towns.len() { if this.towns[j].makes.contains(g) && this.apart[i][j] < best { best = this.apart[i][j]; } } best }

// What a good costs or fetches in a town now, with each reason as [sign, words, whether it makes it dearer]
fn tag(i, g) {
    let t = this.towns[i]; let a = good_of(g); let makes = t.makes.contains(g); let m = 1.0; let why = [];
    for f in this.l.fairs {
        if f.t != i || !f.g.contains(g) { continue; }
        let d = this.fair_on(f);
        if d > -2.5 { m *= f.up; why.push(["star", f.why, f.up > 1.0]); }
    }
    if makes {
        m *= 0.72;
        let from = (); for w in t.turns.keys() { if t.turns[w] == g { from = w; } }
        if from != () { m *= 0.82; why.push(["leaf", "Made from the " + lower(good_of(from).name) + if demo() { " brought here" } else { " you brought" }, false]); }
        else { why.push(["leaf", "They make it right here", false]); }
        let k = t.took[g] ?? 0.0;
        if k > 0.4 { m *= 1.0 + 0.07 * k; why.push(["arrow", (if demo() { "Bought " } else { "You've bought " }) + how_much(k) + " here lately", true]); }
    } else {
        m *= 1.18;
        let far = this.far_from(i, g);
        m *= 1.0 + 0.1 * limit(far - 1.0, 0.0, 4.0);
        if far > 2.4 { why.push(["arrow", if far > 8.0 { "No open road from anybody who makes it" } else if this.season() == 3 && this.l.look == "heights" { "Snow makes it a long way to bring" } else { "It comes from far away" }, true]); }
        let k = t.sold[g] ?? 0.0;
        if k > 0.4 { m *= max(1.0 - 0.085 * k, 0.4); why.insert(0, ["drop", if t.rival == g { "Sable sold a cartload here" } else { (if demo() { "Sold " } else { "You've sold " }) + how_much(k) + " here lately" }, false]); }
        if t.hearts > 1 { m *= 1.0 + 0.02 * t.hearts; if t.hearts > 2 { why.push(["heart", if demo() { "They like the trader here" } else { "They like you here" }, true]); } }
    }
    let s = this.season();
    if a.dear == s { m *= 1.18; why.push([["flower", "sun", "leaf", "cloud"][s], season_name(s) + " makes it dear", true]); }
    if a.cheap == s { m *= 0.85; why.push([["flower", "sun", "leaf", "cloud"][s], "Plenty of it in " + lower(season_name(s)), false]); }
    if why.len() == 0 { why.push(["check", "The usual price", false]); }
    #{ g: g, price: max((a.price * m).round().to_int(), 1), m: m, why: why, makes: makes }
}
// This town's prices, kept until something changes them, and written in the notebook
fn retag() {
    this.tags = [];
    let t = this.towns[this.here]; let page = this.seen[this.here];
    for g in t.makes + t.wants {
        let one = this.tag(this.here, g);
        page[g] = [one.price, this.day];
        if this.deal != () && this.deal.g == g { let m = 1.0 + if one.makes { -this.deal.part } else { this.deal.part }; one.price = (one.price * m).round().to_int(); one.why.insert(0, ["heart", "The price you shook hands on", !one.makes]); }
        one.left = if this.is_made(t, g) { (t.stock[g] ?? 0.0).to_int() } else { 99 };
        this.tags.push(one);
    }
    this.seen[this.here] = page;
}
// Whether a town only has this when it was brought what it's made from
fn is_made(t, g) { for w in t.turns.keys() { if t.turns[w] == g { return true; } } false }
fn tag_here(g) { for t in this.tags { if t.g == g { return t; } } () }

// How fresh something still is: 1 is fresh, and less is worth less
fn fresh(p) {
    let keeps = good_of(p.g).keeps; if keeps == () { return 1.0; }
    if this.parts[4] > 0 { keeps *= 1.8; } if this.l.hot == true { keeps *= 0.8; } if this.season() == 3 { keeps *= 1.5; }
    max(1.0 - max(this.day - p.day - 0.6, 0.0) / keeps, 0.15)
}
fn worth(i) {
    let p = this.load[i]; let t = this.tag_here(p.g);
    if p.visit == this.visit && t != () && t.makes { return p.paid; }
    let price = if t != () && !t.makes { t.price * 1.0 } else { good_of(p.g).price * 0.3 };
    max((price * this.fresh(p)).round().to_int(), 1)
}

/* ---- Packing ---- */

fn wide() { 5 + this.parts[0] }
fn high() { 3 + this.parts[1] }
fn turned(shape, t) {
    let c = shape;
    for k in 0..t { let out = []; for p in c { out.push([-p[1], p[0]]); } c = out; }
    let x = 9; let y = 9; for p in c { x = min(x, p[0]); y = min(y, p[1]); }
    let out = []; for p in c { out.push([p[0] - x, p[1] - y]); } out
}
fn turns_of(g) { switch good_of(g).shape.len() { 1 | 4 => 1, 2 => 2, _ => if g == "toys" { 4 } else { 2 } } }
fn size_of(c) { let w = 0; let h = 0; for p in c { w = max(w, p[0] + 1); h = max(h, p[1] + 1); } [w, h] }
// Lets something down from above: where it comes to rest, or -1 when it doesn't fit
fn rest_at(load, c, x, wide, high) {
    let s = size_of(c);
    if x < 0 || x + s[0] > wide { return -1; }
    let top = []; for k in 0..wide { top.push(0); }
    for p in load { for q in p.c { let at = p.x + q[0]; top[at] = max(top[at], p.y + q[1] + 1); } }
    let y = 0; for q in c { y = max(y, top[x + q[0]] - q[1]); }
    if y + s[1] > high { -1 } else { y }
}
// What would go wrong with each thing as it's packed: crush, eat, fall, wet, or nothing
fn risks(load, wide, high, springs, rain) {
    let rows = []; for y in 0..high + 1 { let row = []; for x in 0..wide { row.push(-1); } rows.push(row); }
    let all = content("goods"); let out = []; let heavy = 0.0; let cx = 0.0; let cy = 0.0;
    for i in 0..load.len() { let p = load[i]; let kg = all[p.g].heavy * 1.0; out.push(""); heavy += kg; for q in p.c { rows[p.y + q[1]][p.x + q[0]] = i; cx += kg / p.c.len() * (p.x + q[0] + 0.5); cy += kg / p.c.len() * (p.y + q[1] + 0.5); } }
    if load.len() == 0 { return #{ marks: out, wobble: 0.0, lean: 0.0 }; }
    let lean = (cx / heavy - wide / 2.0) / (wide / 2.0) * min(heavy / 9.0, 1.0);
    let wobble = abs(lean) + max(cy / heavy - 1.15, 0.0) * 0.42;
    for i in 0..load.len() {
        let p = load[i]; let a = all[p.g]; let left = 99; let right = -1; let mid = 0.0; let floor = 99;
        for q in p.c {
            let x = p.x + q[0]; let y = p.y + q[1]; mid += x * 1.0 / p.c.len();
            let above = if y + 1 < high { rows[y + 1][x] } else { -1 };
            if a.frail == true && above >= 0 && above != i && all[load[above].g].heavy > 1 { out[i] = "crush"; }
            if a.sweet == true && x == wide - 1 { if out[i] == "" { out[i] = "eat"; } }
            if a.dry == true && rain { let open = true; for k in y + 1..high { if rows[k][x] >= 0 { open = false; } } if open && out[i] == "" { out[i] = "wet"; } }
            if y == 0 || (rows[y - 1][x] >= 0 && rows[y - 1][x] != i) { left = min(left, x); right = max(right, x); }
        }
        if (mid < left - 0.01 || mid > right + 0.01) && out[i] == "" { out[i] = "fall"; }
    }
    // (A cart that leans or is too tall drops what's highest on its heavy side)
    if wobble > 0.4 + springs * 0.16 {
        let worst = -1; let most = -1.0;
        for i in 0..load.len() { let p = load[i]; if p.y == 0 && load.len() > 2 { continue; } let v = p.y * 2.0 + (if lean > 0.0 { p.x } else { wide - p.x }) * 0.2; if v > most { most = v; worst = i; } }
        if worst >= 0 && out[worst] == "" { out[worst] = "fall"; }
    }
    #{ marks: out, wobble: wobble, lean: lean }
}
fn rain_soon() { this.parts[4] == 0 && this.season() != 3 && (this.is_wet(this.day) || this.is_wet(this.day + 0.9)) }
fn repack() {
    let r = risks(this.load, this.wide(), this.high(), this.parts[2], this.rain_soon());
    this.marks = r.marks; this.tip = r.wobble; this.lean = r.lean; this.version += 1; this.box = ();
}
// Everything comes to rest again after something was taken from under it
fn settle() {
    let old = this.load; old.sort(|a, b| if a.y != b.y { a.y - b.y } else { a.x - b.x });
    let now = [];
    for p in old { let y = rest_at(now, p.c, p.x, this.wide(), 99); p.y = y; now.push(p); }
    this.load = now; this.repack();
}
fn piece_at(x, y) { for i in 0..this.load.len() { let p = this.load[i]; for q in p.c { if p.x + q[0] == x && p.y + q[1] == y { return i; } } } -1 }
fn count_of(g) { let n = 0; for p in this.load { if p.g == g { n += 1; } } n }

fn buy(g, t, x) {
    let one = this.tag_here(g);
    if one == () || !one.makes { return false; }
    if one.left < 1 { sound("no"); let t = this.towns[this.here]; for w in t.turns.keys() { if t.turns[w] == g { this.say_so("Bring " + lower(good_of(w).name) + ", and they'll make some"); } } return false; }
    let c = turned(good_of(g).shape, t); let y = rest_at(this.load, c, x, this.wide(), this.high());
    if y < 0 { sound("no"); this.say_so("It doesn't fit there"); return false; }
    if !this.spend(one.price) { return false; }
    this.gain -= one.price;
    this.load.push(#{ g: g, t: t, x: x, y: y, c: c, paid: one.price, day: this.day, visit: this.visit });
    this.towns[this.here].took[g] = (this.towns[this.here].took[g] ?? 0.0) + 1.0;
    if one.left < 90 { this.towns[this.here].stock[g] -= 1; }
    sound("load"); this.repack(); this.retag(); true
}
// Somewhere it fits, as low as it goes. (Packing it well is up to the player)
fn any_place(g, t) {
    let c = turned(good_of(g).shape, t); let best = -1; let low = 99;
    for x in 0..this.wide() { let y = rest_at(this.load, c, x, this.wide(), this.high()); if y >= 0 && y < low { low = y; best = x; } }
    best
}
fn shift(i, t, x) {
    let p = this.load[i]; let rest = this.load; rest.remove(i); let c = turned(good_of(p.g).shape, t);
    // (What lay on top of it comes down first)
    let was = this.load; this.load = rest; this.settle();
    let y = rest_at(this.load, c, x, this.wide(), this.high());
    if y < 0 { this.load = was; this.repack(); sound("no"); this.say_so("It doesn't fit there"); return false; }
    p.t = t; p.x = x; p.y = y; p.c = c; this.load.push(p);
    sound("load"); this.repack(); true
}
fn sell(i) {
    let p = this.load[i]; let t = this.tag_here(p.g); let pay = this.worth(i);
    let back = p.visit == this.visit && t != () && t.makes;
    this.load.remove(i); this.settle(); this.coins += pay; this.gain += pay;
    if back { sound("load"); this.towns[this.here].took[p.g] = max((this.towns[this.here].took[p.g] ?? 1.0) - 1.0, 0.0); if t.left < 90 { this.towns[this.here].stock[p.g] += 1; } this.retag(); return; }
    sound("coins"); rise("+" + pay, 0.5, 0.86, 0.075, "gold");
    if t == () || t.makes { this.say_so("Nobody needs it here, so it went cheap"); return; }
    let k = this.here;
    this.sold_ever += 1;
    this.towns[k].sold[p.g] = (this.towns[k].sold[p.g] ?? 0.0) + 1.0;
    if this.towns[k].rival == p.g { this.towns[k].rival = ""; }
    let made = this.towns[k].turns[p.g];
    if made != () { this.towns[k].stock[made] = (this.towns[k].stock[made] ?? 0) + 1; this.say_so("They'll turn it into " + lower(good_of(made).name)); }
    this.towns[k].brought += 1;
    if this.towns[k].brought % 6 == 0 { this.befriend(k, 1); }
    for q in 0..this.goals.len() { let g = this.l.goals[q]; if g.k == "bring" && g.g == p.g && g.t == k { this.goals[q] += 1; } }
    this.check_goals(); this.retag();
}
fn befriend(i, n) {
    let was = this.towns[i].hearts; if was >= 5 { return; }
    this.towns[i].hearts = min(was + n, 5);
    rise(this.towns[i].name + if demo() { " is glad" } else { " likes you" }, 0.5, 0.5, 0.05, "rose"); sound("glad");
    for r in this.roads { if r.gate > 0 && (r.a == i || r.b == i) && was < r.gate && was + n >= r.gate { this.say_so("Friends in " + this.towns[i].name + " open a road" + if demo() { "" } else { " for you" }); } }
    this.measure(); this.check_goals();
}

/* ---- Goals ---- */

fn goal_now(q) { let g = this.l.goals[q]; let most = 0; for t in this.towns { most = max(most, t.hearts); } min(switch g.k { "bring" => this.goals[q], "heart" => most, "letters" => this.letters, "riders" => this.riders, _ => this.goals[q] }, g.n) }
fn goal_says(g, towns) { switch g.k { "bring" => "Sell " + g.n + " " + lower(good_of(g.g).name) + " in " + towns[g.t].name, "heart" => "Win " + counted(g.n, "heart") + " in one town", "letters" => "Deliver " + counted(g.n, "letter"), "riders" => "Take " + g.n + " riders home", _ => "Earn " + counted(g.n, "coin") + " from trading" } }
fn first_goal() { for q in 0..this.goals.len() { if this.goal_now(q) < this.l.goals[q].n { return q; } } -1 }
fn check_goals() {
    let left = 0;
    for q in 0..this.goals.len() { let g = this.l.goals[q]; if g.k == "coins" { this.goals[q] = max(this.goals[q], this.gain); } if this.goal_now(q) < g.n { left += 1; } }
    if left > 0 || this.done { return; }
    this.done = true;
    let got = if this.day <= this.l.stars[0] { 3 } else if this.day <= this.l.stars[1] { 2 } else { 1 };
    while this.stars.len() < this.land { this.stars.push(0); }
    this.stars[this.land - 1] = max(this.stars[this.land - 1], got);
    this.reached = max(this.reached, this.land + 1);
    this.sheet = "won"; this.pick = (); this.tries = got;
    sound("star"); fireworks(["gold", "rose", "blue", "good"], 0.45);
    this.tell("end" + this.land);
}

/* ---- Time ---- */

fn new_day() {
    for i in 0..this.towns.len() {
        for g in this.towns[i].sold.keys() { this.towns[i].sold[g] *= 0.8; if this.towns[i].sold[g] < 0.4 { this.towns[i].sold.remove(g); if this.towns[i].rival == g { this.towns[i].rival = ""; } } }
        for g in this.towns[i].took.keys() { this.towns[i].took[g] *= 0.7; if this.towns[i].took[g] < 0.3 { this.towns[i].took.remove(g); } }
    }
    // Sable trades too, every fourth day: a friend leaves you the best, and a slighted one takes it
    let d = this.day.floor().to_int();
    if this.l.rival == true && d % 4 == 2 {
        let kind = this.flags.sable_yes != (); let spite = this.flags.sable_no != () && !kind;
        let i = (luck(d * 3 + this.land) * this.towns.len()).to_int() % this.towns.len(); let wants = this.towns[i].wants; let g = wants[d % wants.len()];
        if spite && this.load.len() > 0 { let mine = this.load[0].g; for j in 0..this.towns.len() { if j != this.here && this.towns[j].wants.contains(mine) { i = j; g = mine; } } }
        if i != this.here || this.mode == "road" { this.towns[i].sold[g] = (this.towns[i].sold[g] ?? 0.0) + if kind { 1.0 } else { 3.0 }; this.towns[i].rival = g; }
    }
    this.measure();
}
fn pass_time(days) { let was = this.day.floor(); this.day += days; if this.day.floor() > was { this.new_day(); } }

/* ---- Letters and riders ---- */

fn find_jobs() {
    let i = this.here;
    if this.day - this.towns[i].jobs_day < 2.5 { return; }
    this.towns[i].jobs_day = this.day; this.towns[i].jobs = [];
    let n = this.towns.len(); let at = this.visit * 13 + this.land;
    for k in 0..2 {
        let to = (i + 1 + (luck(at + k * 5) * (n - 1)).to_int() % (n - 1)) % n;
        let far = this.apart[i][to]; if far > 20.0 { to = this.roads[0].a; if to == i { to = this.roads[0].b; } far = min(this.apart[i][to], 4.0); }
        let rider = k == 1 && luck(at + 77) < 0.65;
        let who = if rider { ["bramwell", "fiddle", "moth", "cook", "gust"][(luck(at + 3) * 5.0).to_int() % 5] } else { "" };
        this.towns[i].jobs.push(#{ kind: if rider { "rider" } else { "letter" }, to: to, pay: ((if rider { 12.0 } else { 7.0 }) + far * if rider { 5.0 } else { 4.0 }).to_int(), who: who, by: this.day + far * 1.5 + 1.5 });
    }
}
fn riders_now() { let n = 0; for j in this.bag { if j.kind == "rider" { n += 1; } } n }
fn take_job(k) {
    let j = this.towns[this.here].jobs[k];
    if j.kind == "rider" && this.riders_now() > 0 { sound("no"); this.say_so("There's only one seat"); return; }
    if j.kind == "letter" && this.bag.len() > 4 { sound("no"); this.say_so("Your letter bag is full"); return; }
    this.bag.push(j); this.towns[this.here].jobs.remove(k); sound("news");
    this.say_so(if j.kind == "rider" { "All aboard for " + this.towns[j.to].name } else { "A letter for " + this.towns[j.to].name });
}

fn arrive(first) {
    this.mode = "town"; this.sheet = ""; this.pick = (); this.turn = 0; this.trip = (); this.meet = (); this.slip = []; this.visit += 1; this.deal = (); this.dealt = false; this.talks = (); this.orbit = 0.0;
    this.box = (); this.spirits = min(this.spirits + 0.15, 1.0);
    let pay = 0; let k = 0; let says = "";
    while k < this.bag.len() {
        let j = this.bag[k];
        if j.to != this.here { k += 1; continue; }
        this.bag.remove(k);
        let got = if this.day <= j.by { j.pay } else { max(j.pay / 2, 3) }; pay += got;
        if j.kind == "letter" { this.letters += 1; says = "The letter is delivered: +" + got; } else { this.riders += 1; says = (if demo() { "The rider is home: +" } else { "Your rider is home: +" }) + got; if j.dot == true { this.flags.dot_home = this.trips; says = "Dot is home! Everybody cheers"; } }
        this.befriend(this.here, 1);
    }
    if pay > 0 { this.coins += pay; this.gain += pay; sound("coins"); }
    if says != "" { this.say_so(says); }
    this.repack(); this.find_jobs(); this.retag(); this.check_goals();
    let l = this.land; if first && l > 1 { this.tell("land" + l); }
}

/* ---- Haggling ---- */

fn replies() { [#{ id: "joke", sign: "sun", says: "Tell a Joke" }, #{ id: "praise", sign: "flower", says: "Say Something Nice" }, #{ id: "firm", sign: "shield", says: "Stand Firm" }, #{ id: "kind", sign: "heart", says: "Ask How They Are" }] }
fn answer_for(feels) { switch feels { "silly" => "joke", "proud" => "praise", "testy" => "firm", _ => "kind" } }
fn begin_haggle(g) {
    if this.dealt { sound("no"); this.say_so("One handshake a visit is enough"); return; }
    this.dealt = true; this.mode = "haggle"; this.sheet = ""; sound("tap");
    let who = content("traders")[this.towns[this.here].who];
    let at = this.visit * 7 + this.here;
    this.talks = #{ g: g, turn: 0, part: 0.0, sour: 0, feels: who.feels[(luck(at) * 4.0).to_int() % 4], line: "", said: "", good: (), wait: 0.0, over: false };
    let lines = who.lines[this.talks.feels] ?? ["Well?"]; this.talks.line = lines[at % lines.len()];
}
fn haggle(id) {
    if this.talks.wait > 0.0 { return; }
    if this.talks.over || id == "shake" { this.shake_hands(); return; }
    let who = content("traders")[this.towns[this.here].who]; let t = this.talks;
    let at = this.visit * 7 + this.here + t.turn * 5 + 5;
    let right = id == answer_for(t.feels);
    if right { t.part += 0.09; } else if id == who.loves { t.part += 0.03; } else { t.part -= 0.04; t.sour += 1; }
    t.good = right || id == who.loves;
    if id == who.loves && !this.learnt.contains(this.towns[this.here].who) { this.learnt.push(this.towns[this.here].who); }
    t.said = if t.good { who.yes[at % who.yes.len()] } else { who.no[at % who.no.len()] };
    t.turn += 1; t.wait = 1.1;
    if t.turn >= 3 || t.sour >= 2 { t.over = true; if t.sour >= 2 { t.part = max(t.part, 0.0) / 2.0; } }
    else { let next = who.feels[(luck(at + 9) * 4.0).to_int() % 4]; t.feels = next; let lines = who.lines[next] ?? ["Well?"]; t.line = lines[(at / 2) % lines.len()]; }
    sound(if t.good { "glad" } else { "sour" });
    this.talks = t;
}
fn shake_hands() {
    let t = this.talks; this.deal = #{ g: t.g, part: max(t.part, 0.0) };
    if t.part >= 0.17 { this.befriend(this.here, 1); }
    this.talks = (); this.mode = "town"; this.turn = 0;
    // (Right back to what was talked about, to buy it or to sell it)
    let i = -1; for k in 0..this.load.len() { if this.load[k].g == t.g { i = k; } }
    if this.towns[this.here].makes.contains(t.g) { this.pick = #{ from: "shop", g: t.g }; } else if i >= 0 { this.pick = #{ from: "cart", i: i }; this.turn = this.load[i].t; }
    this.retag(); sound("goal");
    this.say_so(if t.part > 0.005 { "Deal! " + (t.part * 100.0).round().to_int() + if demo() { "% better" } else { "% better for you" } } else { if demo() { "A handshake on the usual price" } else { "You shake hands on the usual price" } });
}

/* ---- On the road ---- */

fn links() { let all = []; for r in 0..this.roads.len() { let q = this.roads[r]; if q.a == this.here { all.push([r, q.b]); } else if q.b == this.here { all.push([r, q.a]); } } all }
fn road_to(i) { for l in this.links() { if l[1] == i { return l[0]; } } -1 }
fn set_off(to) {
    let r = this.road_to(to);
    if r < 0 { sound("no"); this.say_so("No road goes straight there from here"); return; }
    let why = this.shut(r);
    if why != "" { sound("no"); this.say_so(if why == "snow" { "Snow has shut the pass until spring" } else { "Win " + counted(this.roads[r].gate, "heart") + " at either end to use this road" }); return; }
    let q = this.roads[r]; let long = track_long(this.lay(r)); let stops = [];
    // What happens on the way: one thing at most, besides a toll
    let v = luck(this.trips * 17 + this.land * 3 + 1);
    if q.toll && (this.flags.songs ?? 0) < 4 { stops.push(#{ at: 0.42, kind: "toll", id: "toll", over: false }); }
    else if this.trips == 1 || (this.trips > 1 && this.spirits < 0.75 && v < 0.34) { stops.push(#{ at: 0.45, kind: "sit", id: ["hungry", "itchy", "gloomy"][this.trips % 3], over: false }); }
    else if this.trips > 1 && v < 0.88 { let id = this.who_comes(to); if id != "" { stops.push(#{ at: 0.5, kind: "meet", id: id, over: false }); } }
    this.trip = #{ r: r, to: to, back: q.b != to, far: 0.6, long: long, pace: 0.0, stops: stops, hit: [], cracked: false, eaten: false, soaked: false, from: this.here };
    this.trips += 1; this.mode = "road"; this.sheet = ""; this.pick = (); this.meet = (); this.orbit = 0.0; this.repack();
    sound("roll");
}
// Somebody to meet who has a reason to come along now
fn who_comes(to) {
    let can = []; let all = content("meets");
    for m in all {
        let last = -99; for k in this.met { if k[0] == m.id { last = k[1]; } }
        if this.trips - last < (if ["gust", "fiddle", "bush", "walker"].contains(m.id) { 9 } else { 999 }) { continue; }
        if m.after != () && (this.flags[m.after] == () || this.trips - this.flags[m.after] < m.wait) { continue; }
        if m.rival == true && this.l.rival != true { continue; }
        if m.need == "goods" && this.load.len() < 2 { continue; }
        if m.need == "treat" && this.treats < 1 { continue; }
        if m.id == "dot" && this.riders_now() > 0 { continue; }
        if m.after != () { return m.id; }
        can.push(m.id);
    }
    if can.len() == 0 { "" } else { can[(luck(this.trips * 29 + 7) * can.len()).to_int() % can.len()] }
}
fn meet_of(id) { for m in content("meets") { if m.id == id { return m; } } () }
fn cheapest() { let best = -1; for i in 0..this.load.len() { if best < 0 || good_of(this.load[i].g).price < good_of(this.load[best].g).price { best = i; } } best }
fn next_fair() {
    let best = (); let near = 99.0;
    for f in this.l.fairs { let d = this.fair_on(f); if d < 0.0 && -d < near && f.up > 1.0 { near = -d; best = f; } }
    if best == () { return "The roads look clear."; }
    let g = ""; for k in 0..best.g.len() { g += (if k == 0 { "" } else if k == best.g.len() - 1 { " and " } else { ", " }) + lower(good_of(best.g[k]).name); }
    best.name + " is in " + counted(max(near.round().to_int(), 1), "day") + ". " + this.towns[best.t].name + " will want " + g + "."
}
// Begins whatever is at this place on the road
fn halt(s) {
    this.trip.pace = 0.0;
    switch s.kind {
        "toll" => {
            let k = (this.flags.songs ?? 0) + this.trips; let all = content("rhymes"); let r = all[k % all.len()];
            this.meet = #{ kind: "toll", id: "toll", who: "toll", says: r[0] + " " + r[1], right: r[2][0], picks: shuffled(r[2]) };
            sound("sing");
        }
        "sit" => { this.meet = #{ kind: "sit", id: s.id, says: content("moods")[s.id].says, right: content("moods")[s.id].right }; sound("hmph"); }
        _ => {
            let m = meet_of(s.id); let says = m.says; let good = ""; let town = this.trip.to;
            if this.load.len() > 0 { good = lower(good_of(this.load[this.cheapest()].g).name); }
            else if m.need == "goods" { return; }
            if s.id == "dot" { let n = this.towns.len(); town = (this.trip.to + 1 + this.trips % (n - 1)) % n; if town == this.trip.from { town = this.trip.to; } }
            if s.id == "smug" { town = (this.trip.to + 1) % this.towns.len(); }
            says.replace("{town}", this.towns[town].name); says.replace("{tip}", this.next_fair());
            let a = m.a[0]; a.replace("{good}", if good == "" { "" } else { good_of(this.load[this.cheapest()].g).name });
            this.meet = #{ kind: "meet", id: s.id, who: m.who, says: says, a: a, b: if m.b == () { "" } else { m.b[0] }, town: town };
            this.met.push([s.id, this.trips]); if this.met.len() > 30 { this.met.remove(0); }
            sound("news");
        }
    }
}
fn cheer(n) { this.spirits = limit(this.spirits + n, 0.1, 1.0); }
fn answer(id) {
    let m = this.meet;
    if m == () || !this.meet_buttons().some(|b| b.id == id) { return; }
    this.meet = ();
    if m.kind == "toll" {
        if m.picks[parse_int(id.sub_string(4))] == m.right { this.flags.songs = (this.flags.songs ?? 0) + 1; this.cheer(0.2); sound("sing"); this.say_so(if this.flags.songs == 4 { "He'll never ask you for a toll again" } else { "What a voice! Over you go, for free" }); }
        else { let pay = min(this.coins, 6); this.coins -= pay; sound("coins"); this.say_so(if pay == 0 { "He laughs so hard that he lets you over" } else { "That didn't rhyme. The toll is " + counted(pay, "coin") }); }
        return;
    }
    if m.kind == "sit" {
        if id == "treat" { if this.treats < 1 { this.meet = m; sound("no"); this.say_so("No treats left"); return; } this.treats -= 1; }
        if id == m.right || id == "treat" { this.cheer(if id == m.right { 0.45 } else { 0.2 }); sound("glad"); this.say_so(if id == m.right { "Just what he wanted. Off he trots!" } else { "He'll always get up for a treat" }); }
        else { this.pass_time(0.25); this.cheer(-0.05); sound("hmph"); this.say_so("Not that. He gets up in his own time"); }
        return;
    }
    let all = meet_of(m.id); let does = if id == "yes" { all.a[1] } else { all.b[1] };
    sound("tap");
    if does.flag != () { this.flags[does.flag] = this.trips; }
    if does.ride != () { this.bag.push(#{ kind: "rider", to: m.town, pay: 10, who: "child", by: this.day + 9.0, dot: true }); this.say_so("Dot climbs up beside you"); }
    if does.give != () { let i = this.cheapest(); if i >= 0 { this.load.remove(i); this.settle(); this.cheer(0.2); this.say_so("Thank you! I won't forget it"); } }
    if does.coins != () { this.coins += does.coins; this.gain += does.coins; sound("coins"); this.say_so("+" + counted(does.coins, "coin")); }
    if does.treat != () { this.treats = limit(this.treats + does.treat, 0, 6); if does.treat > 0 { sound("glad"); } }
    if does.cheer != () { this.spirits = 1.0; sound("sing"); }
    if does.late != () { this.pass_time(does.late); }
    if does.news != () { for i in 0..this.towns.len() { let t = this.towns[i]; let page = this.seen[i]; for g in t.makes + t.wants { page[g] = [this.tag(i, g).price, this.day]; } this.seen[i] = page; } sound("news"); this.say_so(if demo() { "Today's prices are in the notebook" } else { "Today's prices are in your notebook" }); }
    if does.flood != () { let w = this.towns[m.town].wants; let g = w[this.trips % w.len()]; this.towns[m.town].sold[g] = (this.towns[m.town].sold[g] ?? 0.0) + 3.0; this.towns[m.town].rival = g; }
}
fn meet_buttons() {
    let m = this.meet; let y = 1.42; let h = 0.135;
    if m == () { return []; }
    if m.kind == "toll" { let all = []; for k in 0..3 { all.push(#{ id: "word" + k, x: 0.04 + k * 0.313, y: y, w: 0.295, h: h, label: m.picks[k] }); } return all; }
    if m.kind == "sit" { return [#{ id: "treat", x: 0.04, y: y, w: 0.295, h: h, label: "Treat (" + this.treats + ")" }, #{ id: "scratch", x: 0.353, y: y, w: 0.295, h: h, label: "Scratch" }, #{ id: "sing", x: 0.666, y: y, w: 0.295, h: h, label: "Sing" }]; }
    if m.b == "" { [#{ id: "yes", x: 0.2, y: y, w: 0.6, h: h, label: m.a }] } else { [#{ id: "yes", x: 0.515, y: y, w: 0.445, h: h, label: m.a }, #{ id: "no", x: 0.04, y: y, w: 0.445, h: h, label: m.b }] }
}
// Where on the road something `far` along the trip is, looking the way it goes
fn road_place(far) {
    let t = this.trip; let name = this.lay(t.r); let p = track_at(name, if t.back { t.long - far } else { far });
    if t.back { #{ x: p.x, y: p.y, z: p.z, turn: p.turn + 180.0, tilt: -p.tilt, ax: -p.ahead[0], az: -p.ahead[2] } } else { #{ x: p.x, y: p.y, z: p.z, turn: p.turn, tilt: p.tilt, ax: p.ahead[0], az: p.ahead[2] } }
}
fn rough_at(far) { let t = this.trip; let k = 0; for part in this.roads[t.r].rough { let at = (if t.back { 1.0 - part } else { part }) * t.long; if abs(far - at) < 2.3 { return k; } k += 1; } -1 }
fn rough_ahead(far) { for k in 1..8 { if this.rough_at(far + k * 0.9) >= 0 { return true; } } false }
fn lose(i, kind) {
    let p = this.load[i]; let name = good_of(p.g).name;
    let at = this.road_place(this.trip.far - 1.2);
    this.load.remove(i); this.settle();
    if kind == "fall" || kind == "crush" { this.slip.push(#{ g: p.g, t: 0.0, x: at.x, y: at.y + 1.6 + p.y * 0.62, z: at.z, sx: at.az * 1.7, sz: -at.ax * 1.7, broken: kind == "crush" }); }
    sound(switch kind { "crush" => "crack", "eat" => "munch", "wet" => "sour", _ => "fall" });
    let one = switch p.g { "eggs" | "pots" | "berries" | "logs" => "Some " + lower(name), "cloth" | "honey" | "flour" | "cheese" | "wool" | "coal" | "tea" | "ice" => "Some " + lower(name), "lamp" => "A lamp", "toys" => "Some toys", "bell" => "A bell", _ => "A cake" };
    this.say_so(switch kind { "crush" => one + " broke under the weight", "eat" => "Hodge ate it! " + one + ", gone", "wet" => one + " got soaked in the rain", _ => one + " fell off the cart" });
    if kind == "eat" { this.cheer(0.35); }
}
fn first_marked(kind) { this.marks.index_of(kind) }
fn roll_on(dt) {
    let t = this.trip;
    let easy = pressing("easy") || held(" ");
    let top = setting("pace") * (1.0 + this.parts[3] * 0.14) * (0.92 + this.spirits * 0.2) * if this.is_wet(this.day) && this.season() != 3 { 0.88 } else { 1.0 } * if easy { 0.45 } else { 1.0 };
    this.trip.pace += (top - this.trip.pace) * min(dt * 3.0, 1.0);
    this.trip.far += this.trip.pace * dt;
    this.pass_time(dt / day_long());
    this.cheer(-0.012 * dt);
    let far = this.trip.far; let part = far / t.long;
    let at = this.rough_at(far);
    if at >= 0 && !t.hit.contains(at) && this.trip.pace > setting("pace") * 0.62 {
        this.trip.hit.push(at); shake(0.25);
        let i = this.first_marked("fall"); if i >= 0 { this.lose(i, "fall"); }
    }
    if !t.cracked && (part > 0.4 || at >= 0) { this.trip.cracked = true; let i = this.first_marked("crush"); if i >= 0 { this.lose(i, "crush"); } }
    if !t.eaten && part > 0.3 { this.trip.eaten = true; let i = this.first_marked("eat"); if i >= 0 { this.lose(i, "eat"); } }
    if !t.soaked && part > 0.25 && this.season() != 3 && this.is_wet(this.day) && this.parts[4] == 0 { this.trip.soaked = true; this.repack(); let i = this.first_marked("wet"); if i >= 0 { this.lose(i, "wet"); } }
    for k in 0..t.stops.len() { if !t.stops[k].over && part >= t.stops[k].at { this.trip.stops[k].over = true; this.halt(t.stops[k]); } }
    if this.trip.far >= t.long - 0.6 { this.here = t.to; this.arrive(false); sound("goal"); }
}

fn on_frame(seconds) {
    let dt = min(seconds, 0.1);
    this.time += dt;
    if this.time > 4000.0 { this.time -= 4000.0; }
    this.note_frame(dt);
    if this.talk_frame(dt) { return true; }
    if this.talks != () && this.talks.wait > 0.0 { this.talks.wait -= dt; }
    let k = 0; while k < this.slip.len() { this.slip[k].t += dt; if this.slip[k].t > 1.6 { this.slip.remove(k); } else { k += 1; } }
    if this.mode == "road" && this.meet == () { this.roll_on(dt); }
    true
}

/* ---- What can be pressed ---- */

// The cart's squares as they're seen: the left and the bottom of the first, and how large one is
fn cart_box() {
    if this.box == () {
        this.look_town(); let t = this.towns[this.here]; let w = this.wide() * 0.62;
        let a = on_screen(t.x + cart_off() - w / 2.0, 1.02, t.z + 0.5); let b = on_screen(t.x + cart_off() + w / 2.0, 1.02 + this.high() * 0.62, t.z + 0.5);
        this.box = [a.x, a.y, (b.x - a.x) / this.wide(), (a.y - b.y) / this.high()];
    }
    this.box
}
fn part_price(k) { let at = this.parts[k]; if at >= [2, 1, 2, 2, 1][k] { return (); } [price_at(110, 2.0, at), 150, price_at(70, 2.0, at), price_at(90, 2.0, at), 120][k] }
fn part_items() {
    let names = ["Bed", "Rails", "Springs", "Wheels", "Canopy"]; let signs = ["arrow", "arrow", "shield", "sun", "cloud"]; let all = [];
    for k in 0..5 { let one = #{ id: "part" + k, name: names[k], sign: signs[k], color: "#00000000", level: this.parts[k], most: [2, 1, 2, 2, 1][k] }; let p = this.part_price(k); if p != () { one.price = p; } all.push(one); }
    all
}
fn town_spot(i) { let t = this.towns[i]; let s = on_screen(t.x, 0.0, t.z); if s == () { [9.0, 9.0] } else { [s.x, s.y] } }

// Where a town's name is on the map: [the middle of the name, a town's height below it, half its width, how much hangs under it].
// One out of sight waits at the edge, so it can always be chosen, and no name covers another
fn book_places() {
    let all = [];
    for i in 0..this.towns.len() {
        let s = this.town_spot(i); let t = this.towns[i]; let half = t.name.len() * 0.0101 + 0.025;
        let under = 0.0; for p in this.load { if t.wants.contains(p.g) { under = 0.066; break; } }
        all.push([limit(s[0], half + 0.02, 0.98 - half), limit(s[1], 0.36, 1.03 - under), half, under]);
    }
    for round in 0..14 {
        let clear = true;
        for i in 1..all.len() { for j in 0..i {
            let a = all[i]; let b = all[j];
            if abs(a[0] - b[0]) >= a[2] + b[2] + 0.012 { continue; }
            // (The one that's higher up goes up, and the other down, as far as there's room)
            let up = if a[1] < b[1] { i } else { j }; let low = if up == i { j } else { i };
            let need = 0.072 + all[up][3] - (all[low][1] - all[up][1]);
            if need <= 0.001 { continue; }
            clear = false;
            let was = all[up][1]; all[up][1] = max(was - need / 2.0, 0.36);
            all[low][1] = min(all[low][1] + need - (was - all[up][1]), 1.03 - all[low][3]);
        } }
        if clear { break; }
    }
    all
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.sheet == "won" { return card_spots(this.won_buttons()); }
    if this.sheet == "goals" { return [#{ id: "shut", x: 0.3, y: 1.38, w: 0.4, h: 0.12, label: "Close" }, #{ id: "lands", x: 0.72, y: 1.38, w: 0.22, h: 0.12, label: "Lands" }]; }
    if this.mode == "lands" { return map_spots(this.way_map()); }
    if this.mode == "road" {
        if this.meet != () { return this.meet_buttons(); }
        return [#{ id: "easy", x: 0.29, y: 1.4, w: 0.42, h: 0.15, label: "Easy: hold to go slowly", hold: true }];
    }
    if this.mode == "haggle" {
        let all = [];
        if !this.talks.over { let k = 0; for r in replies() { all.push(#{ id: r.id, x: 0.04 + (k % 2) * 0.47, y: 1.17 + (k / 2) * 0.135, w: 0.45, h: 0.12, label: r.says }); k += 1; } }
        all.push(#{ id: "shake", x: 0.22, y: 1.455, w: 0.56, h: 0.115, label: "Shake on it" });
        return all;
    }
    if this.mode == "book" {
        this.look_book(); let all = []; let at = this.book_places();
        for i in 0..this.towns.len() {
            // (The name and the town under it, as far down as the next name)
            let s = at[i]; let top = s[1] - 0.136; let tall = 0.15 + s[3];
            for j in 0..at.len() { let o = at[j]; if j != i && o[1] > s[1] && abs(o[0] - s[0]) < o[2] + s[2] { tall = min(tall, max(o[1] - 0.136 - top, 0.07)); } }
            all.push(#{ id: "town" + i, x: s[0] - s[2], y: top, w: s[2] * 2.0, h: tall, label: this.towns[i].name });
        }
        all.push(#{ id: "shut", x: 0.04, y: 1.455, w: 0.3, h: 0.115, label: "Back" });
        if this.look_at >= 0 && this.look_at != this.here && this.road_to(this.look_at) >= 0 { all.push(#{ id: "leave", x: 0.37, y: 1.455, w: 0.59, h: 0.115, label: "Go to " + this.towns[this.look_at].name }); }
        return all;
    }
    // In town
    let all = [#{ id: "goals", x: 0.03, y: 0.13, w: 0.94, h: 0.09, label: "Goals" }];
    if this.sheet == "board" {
        let jobs = this.towns[this.here].jobs;
        for k in 0..jobs.len() { all.push(#{ id: "job" + k, x: 0.05, y: 1.1 + k * 0.155, w: 0.9, h: 0.14, label: "Take the " + jobs[k].kind + " to " + this.towns[jobs[k].to].name + " for " + counted(jobs[k].pay, "coin") }); }
        all.push(#{ id: "shut", x: 0.05, y: 1.455, w: 0.42, h: 0.115, label: "Back" }); all.push(#{ id: "rest", x: 0.53, y: 1.455, w: 0.42, h: 0.115, label: "Rest until tomorrow" });
        return all;
    }
    if this.sheet == "parts" { for s in shop_spots(this.part_items(), 1.12, 0.3) { all.push(s); } all.push(#{ id: "shut", x: 0.3, y: 1.455, w: 0.4, h: 0.115, label: "Close" }); return all; }
    let b = this.cart_box(); let busy = this.pick != ();
    for x in 0..this.wide() { for y in 0..this.high() {
        let i = this.piece_at(x, y);
        let one = #{ id: "sq" + x + " " + y, x: b[0] + x * b[2], y: b[1] - (y + 1) * b[3], w: b[2], h: b[3], drag: i >= 0, label: if i >= 0 { good_of(this.load[i].g).name + if this.marks[i] == "" { "" } else { ", " + mark_says(this.marks[i]) } } else { "Empty place " + (x + 1) + ", " + (y + 1) } };
        all.push(one);
    } }
    if busy {
        let g = this.pick_good(); let shop = this.pick.from == "shop";
        all.push(#{ id: "back", x: 0.03, y: 1.46, w: 0.2, h: 0.11, label: "Back" });
        if turns_of(g) > 1 { all.push(#{ id: "turn", x: 0.25, y: 1.46, w: 0.2, h: 0.11, label: "Turn it" }); }
        if !this.dealt && (if shop { true } else { this.towns[this.here].wants.contains(g) }) { all.push(#{ id: "haggle", x: 0.47, y: 1.46, w: 0.22, h: 0.11, label: "Haggle over " + lower(good_of(g).name) }); }
        all.push(#{ id: "deal", x: 0.71, y: 1.46, w: 0.26, h: 0.11, label: if shop { "Buy one" } else { "Sell it for " + this.worth(this.pick.i) } });
        return all;
    }
    let makes = this.towns[this.here].makes; let wants = this.towns[this.here].wants;
    for k in 0..makes.len() { let q = make_tile(k); all.push(#{ id: "make " + makes[k], x: q[0], y: q[1], w: q[2], h: q[3], drag: true, label: "Buy " + lower(good_of(makes[k]).name) + " for " + this.tag_here(makes[k]).price }); }
    for k in 0..wants.len() { let q = want_tile(k, wants.len()); all.push(#{ id: "want " + wants[k], x: q[0], y: q[1], w: q[2], h: q[3], label: "They want " + lower(good_of(wants[k]).name) + " for " + this.tag_here(wants[k]).price }); }
    all.push(#{ id: "board", x: 0.03, y: 1.46, w: 0.2, h: 0.115, label: "Letters and riders" });
    all.push(#{ id: "parts", x: 0.25, y: 1.46, w: 0.2, h: 0.115, label: "Make the cart better" });
    all.push(#{ id: "book", x: 0.47, y: 1.46, w: 0.5, h: 0.115, label: "Set off" });
    all
}
fn make_tile(k) { [0.265 + k * 0.355, 1.1, 0.34, 0.135] }
fn want_tile(k, n) { let w = (0.94 - (n - 1) * 0.015) / n; [0.03 + k * (w + 0.015), 1.29, w, 0.15] }
fn pick_good() { if this.pick.from == "shop" { this.pick.g } else { this.load[this.pick.i].g } }
fn mark_says(m) { switch m { "crush" => "too heavy a thing is on it", "eat" => "Hodge can reach it", "fall" => "it may fall off", "wet" => "rain can reach it", _ => "" } }
fn won_buttons() { [["on", "Next Land"], ["again", "Again"], ["stay", "Stay"]] }
fn way_map() {
    let names = content("lands").map(|l| l.name);
    #{ title: "The Long Road", places: [[0.25, 1.22], [0.72, 1.0], [0.27, 0.72], [0.7, 0.42]], names: names, stars: this.stars, reached: this.reached, now: this.land, size: 0.17, far: "Road Without End", far_says: "Lands without end, now at land " + max(this.reached, 5) }
}

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.sheet == "won" {
        sound("tap"); this.sheet = "";
        if id == "on" { this.open_land(this.land + 1); } else if id == "again" { this.open_land(this.land); }
        return "keep";
    }
    if this.mode == "lands" {
        let n = map_choice(this.way_map(), id); sound("tap");
        if n == 0 { this.mode = "town"; } else if n == this.land { this.mode = "town"; } else { this.open_land(n); }
        return "keep";
    }
    if id == "shut" { sound("tap"); this.sheet = ""; if this.mode == "book" { this.mode = "town"; } return "keep"; }
    if id == "goals" { sound("tap"); this.sheet = "goals"; this.pick = (); return "keep"; }
    if id == "lands" { sound("tap"); this.sheet = ""; this.mode = "lands"; return "keep"; }
    if this.mode == "road" { if id != "easy" { this.answer(id); } return "keep"; }
    if this.mode == "haggle" { this.haggle(id); return "keep"; }
    if this.mode == "book" {
        if id == "leave" { this.set_off(this.look_at); return "keep"; }
        if id.starts_with("town") { let i = parse_int(id.sub_string(4)); sound("tap"); if this.look_at == i && i != this.here && this.road_to(i) >= 0 { this.set_off(i); } else { this.look_at = i; this.look_book(); let s = this.town_spot(i); if s[0] < 0.1 || s[0] > 0.9 || s[1] < 0.25 || s[1] > 0.99 { let t = this.towns[i]; this.cam = [limit(t.x * 0.8, -16.0, 16.0), t.z - 3.5]; } } }
        return "keep";
    }
    switch id {
        "board" => { sound("tap"); this.sheet = "board"; }
        "parts" => { sound("tap"); this.sheet = "parts"; }
        "book" => { sound("tap"); this.open_book(); }
        "rest" => { this.pass_time(1.0 - (this.day - this.day.floor()) + 0.02); this.spirits = min(this.spirits + 0.3, 1.0); this.find_jobs(); this.repack(); this.retag(); sound("glad"); this.say_so("A good night's sleep. Hodge snored"); }
        "back" => { sound("tap"); this.pick = (); }
        "turn" => this.spin(),
        "haggle" => { let g = this.pick_good(); this.pick = (); this.begin_haggle(g); }
        "deal" => this.quick_deal(),
        _ => {
            if id.starts_with("job") { this.take_job(parse_int(id.sub_string(3))); }
            else if id.starts_with("part") { let k = parse_int(id.sub_string(4)); let p = this.part_price(k); if p == () { sound("no"); this.say_so("That's as good as it gets"); } else if this.spend(p) { this.parts[k] += 1; this.settle(); sound("build"); burst(0.45, 0.72, "gold", 24); this.say_so(["A longer bed: room for more", "Higher rails: stack higher", "Springs: a wobbly load holds on", "Better wheels: a faster road", "A canopy: dry goods stay dry"][k]); } }
            else if id.starts_with("make ") { sound("tap"); this.pick = #{ from: "shop", g: id.sub_string(5) }; this.turn = 0; }
            else if id.starts_with("want ") { let g = id.sub_string(5); let i = -1; for k in 0..this.load.len() { if this.load[k].g == g { i = k; } } sound("tap"); if i >= 0 { this.pick = #{ from: "cart", i: i }; this.turn = this.load[i].t; } else { this.pick = #{ from: "look", g: g }; this.pick = (); this.tell_want(g); } }
            else if id.starts_with("sq") { this.tap_square(square_of(id)); }
        }
    }
    "keep"
}
// Why a town pays what it pays, for something you haven't got
fn tell_want(g) { let t = this.tag_here(g); this.say_so(t.why[0][1] + ": " + t.price + " each"); }
fn square_of(id) { let p = id.sub_string(2).split(" "); [parse_int(p[0]), parse_int(p[1])] }
fn spin() { sound("tap"); let g = this.pick_good(); this.turn = (this.turn + 1) % turns_of(g); if this.pick.from == "cart" { let i = this.pick.i; let x = this.load[i].x; let s = size_of(turned(good_of(g).shape, this.turn)); x = limit(x, 0, this.wide() - s[0]); if this.shift(i, this.turn, x) { this.pick.i = this.load.len() - 1; } else { this.turn = this.load[i].t; } } }
fn quick_deal() {
    if this.pick.from == "shop" { let g = this.pick.g; let x = this.any_place(g, this.turn); if x < 0 { sound("no"); this.say_so("No room for that. Move things, or turn it"); } else { this.buy(g, this.turn, x); } }
    else { let g = this.pick_good(); this.sell(this.pick.i); this.pick = (); for k in 0..this.load.len() { if this.load[k].g == g { this.pick = #{ from: "cart", i: k }; this.turn = this.load[k].t; } } }
}
fn middle_x(c, x) { x - (size_of(c)[0] - 1) / 2 }
fn tap_square(q) {
    if this.pick == () { let i = this.piece_at(q[0], q[1]); if i < 0 { sound("tap"); this.say_so("Tap something for sale to put it here"); return; } sound("tap"); this.pick = #{ from: "cart", i: i }; this.turn = this.load[i].t; return; }
    let c = turned(good_of(this.pick_good()).shape, this.turn); let x = limit(middle_x(c, q[0]), 0, this.wide() - size_of(c)[0]);
    if this.pick.from == "shop" { this.buy(this.pick.g, this.turn, x); }
    else if this.shift(this.pick.i, this.turn, x) { this.pick = (); }
}
fn on_drop(id, over) {
    if this.mode != "town" || this.sheet != "" { return false; }
    if id.starts_with("make ") {
        if !over.starts_with("sq") { return false; }
        let g = id.sub_string(5); let c = turned(good_of(g).shape, 0); let q = square_of(over);
        this.buy(g, 0, limit(middle_x(c, q[0]), 0, this.wide() - size_of(c)[0])); return "keep";
    }
    if !id.starts_with("sq") { return false; }
    let q = square_of(id); let i = this.piece_at(q[0], q[1]);
    if i < 0 { return false; }
    this.pick = ();
    if over.starts_with("sq") { let p = this.load[i]; let to = square_of(over); this.shift(i, p.t, limit(p.x + to[0] - q[0], 0, this.wide() - size_of(p.c)[0])); }
    else if over != "" && over != "goals" { this.sell(i); }
    else { return false; }
    "keep"
}
fn open_book() { this.mode = "book"; this.sheet = ""; this.pick = (); let t = this.towns[this.here]; this.look_at = this.best_next(); let to = this.towns[this.look_at]; this.cam = [(t.x + to.x) / 2.0 * 0.5, (t.z + to.z) / 2.0 - 3.5]; }
// The neighbor that wants the most of what's on the cart, to show first
fn best_next() { let best = this.here; let most = -1; for l in this.links() { if this.shut(l[0]) != "" { continue; } let n = 0; for p in this.load { if this.towns[l[1]].wants.contains(p.g) { n += 1; } } if n > most { most = n; best = l[1]; } } best }

fn on_press(x, y) { this.grab = [x, y, this.cam[0], this.cam[1], this.orbit]; true }
fn on_move(x, y) {
    if this.grab == () { return false; }
    if this.mode == "book" { this.cam = [limit(this.grab[2] - (x - this.grab[0]) * 48.0, -16.0, 16.0), limit(this.grab[3] - (y - this.grab[1]) * 60.0, -26.0, 24.0)]; return true; }
    if this.mode == "road" { this.orbit = limit(this.grab[4] + (x - this.grab[0]) * 200.0, -150.0, 150.0); return true; }
    false
}
fn on_release(x, y) { this.grab = (); true }
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if key == "r" && this.mode == "town" && this.pick != () && this.sheet == "" && turns_of(this.pick_good()) > 1 { this.spin(); return true; }
    if key == "m" && this.mode == "town" && this.sheet == "" { sound("tap"); this.open_book(); return true; }
    if key == "Backspace" || key == "Escape" {
        if this.sheet == "won" { return false; }
        if this.sheet != "" { this.sheet = ""; } else if this.pick != () { this.pick = (); } else if this.mode == "book" || this.mode == "lands" { this.mode = "town"; } else { return false; }
        sound("tap"); return true;
    }
    if this.mode == "road" && this.meet == () && key == " " { return true; }
    false
}
fn status() { "" }

/* ---- The demo ---- */

// A land from the level maker, some days in, with the most of what was asked for done
fn watch_start() {
    this.trips = 3 + random(20); this.parts = [1, 1, random(2), 1, 0]; this.treats = 4; this.stars = [3, 3, 2, 3];
    this.flags = #{}; this.met = []; this.open_land(6 + random(40)); this.hush(); this.reached = this.land;
    this.pass_time(4.0 + random() * 3.0);
    this.coins = 170 + random(80);
    for i in 0..this.towns.len() { this.towns[i].hearts = 1 + random(2); this.hear(i, this.day - 1.0 - random() * 3.0); }
    this.l.goals.sort(|a, b| if a.k == "bring" && b.k != "bring" { -1 } else if a.k != "bring" && b.k == "bring" { 1 } else { 0 });
    for q in 0..this.goals.len() { let g = this.l.goals[q]; switch g.k { "bring" => { this.goals[q] = g.n - if q == 0 { 2 } else { 0 }; } "letters" => { this.letters = g.n; } "riders" => { this.riders = g.n; } "heart" => { this.towns[1].hearts = g.n; } "coins" => { this.gain = g.n - 20; this.goals[q] = this.gain; } _ => {} } }
    this.measure(); this.repack(); this.retag();
    // (Something on the cart already, that this town wants)
    let wants = this.towns[0].wants;
    for k in 0..5 { let g = wants[k % 2]; let at = this.safe_place(g); if at != () { this.load.push(#{ g: g, t: at.t, x: at.x, y: at.y, c: at.c, paid: good_of(g).price, day: this.day - 1.0, visit: 0 }); this.repack(); } }
    this.trade = #{ visit: -1 }; this.visits = 0;
}
// Where something can go so that nothing on the cart would come to harm: low, and toward the middle
fn safe_place(g) {
    let best = (); let least = 99.0; let wide = this.wide(); let high = this.high();
    let was = 0; for m in this.marks { if m != "" { was += 1; } }
    for t in 0..turns_of(g) {
        let c = turned(good_of(g).shape, t); let s = size_of(c);
        for x in 0..wide - s[0] + 1 {
            let y = rest_at(this.load, c, x, wide, high); if y < 0 { continue; }
            let cost = y * 1.0 + s[1] * 0.4 + t * 0.2 + abs(x + s[0] / 2.0 - wide / 2.0) * 0.1; if cost >= least { continue; }
            let load = this.load; load.push(#{ g: g, x: x, y: y, c: c });
            let bad = 0; for m in risks(load, wide, high, this.parts[2], this.rain_soon()).marks { if m != "" { bad += 1; } }
            if bad <= was { least = cost; best = #{ x: x, y: y, t: t, c: c, tap: "sq" + (x + (s[0] - 1) / 2) + " 0" }; }
        }
    }
    best
}
fn tap_on(id, aim) { #{ act: ["spot", id], aim: aim, rest: 0.45 } }
// How many more of a good somebody in a town asked for
fn asked(i, g) { for q in 0..this.goals.len() { let one = this.l.goals[q]; if one.k == "bring" && one.t == i && one.g == g { return max(one.n - this.goals[q], 0); } } 0 }
fn told_price(i, g) { let p = this.seen[i][g]; if p == () { good_of(g).price * 1.1 } else { p[0] * 1.0 } }
// What's asked for next: which good, where it's made, and where it goes
fn errand() {
    for q in 0..this.goals.len() {
        let one = this.l.goals[q]; if one.k != "bring" || this.goals[q] >= one.n { continue; }
        for i in 0..this.towns.len() {
            if !this.towns[i].makes.contains(one.g) { continue; }
            if this.is_made(this.towns[i], one.g) && this.count_of(one.g) == 0 && (this.towns[i].stock[one.g] ?? 0) < 1 {
                // (It's made from something else, which comes first)
                for from in this.towns[i].turns.keys() { for j in 0..this.towns.len() { if this.towns[j].makes.contains(from) { return #{ g: from, from: j, to: i }; } } }
            }
            return #{ g: one.g, from: i, to: one.t };
        }
    }
    ()
}
// Where to go next and what to buy for it, by the prices in the notebook
fn plan_trip() {
    let job = this.errand(); let toward = -1;
    if job != () { toward = if this.count_of(job.g) > 0 || this.here == job.from { job.to } else { job.from }; }
    let best = #{ v: -999.0, to: -1, buy: [] };
    for l in this.links() {
        if this.shut(l[0]) != "" { continue; }
        let to = l[1]; let days = max(this.days_of(l[0]), 0.6); let wants = this.towns[to].wants; let v = 0.0; let room = this.wide() * this.high() * 0.75; let coins = this.coins * 1.0; let buy = [];
        for p in this.load { room -= p.c.len(); if wants.contains(p.g) { v += this.told_price(to, p.g); } }
        if job != () && job.from == this.here && this.count_of(job.g) == 0 { for k in 0..limit(this.asked(job.to, job.g), 1, 3) { buy.push(job.g); room -= good_of(job.g).shape.len(); coins -= this.tag_here(job.g).price; } }
        let n = #{};
        while buy.len() < 6 {
            let most = 0.0; let pick = ();
            for g in this.towns[this.here].makes {
                let have = n[g] ?? 0; let tag = this.tag_here(g); let size = good_of(g).shape.len(); let cost = tag.price * (1.0 + 0.06 * have);
                if !wants.contains(g) || tag.left <= have || cost > coins || size > room { continue; }
                let gain = this.told_price(to, g) * (1.0 - 0.085 * have) - cost + if this.asked(to, g) > have { 30.0 } else { 0.0 };
                if gain > 2.0 && gain / size > most { most = gain / size; pick = [g, gain, cost, size]; }
            }
            if pick == () { break; }
            n[pick[0]] = (n[pick[0]] ?? 0) + 1; buy.push(pick[0]); v += pick[1]; coins -= pick[2]; room -= pick[3];
        }
        for j in this.bag { if j.to == to { v += j.pay + 25.0; } }
        if toward >= 0 && to != toward && this.apart[this.here][toward] > days + this.apart[to][toward] - 0.01 || to == toward { v += 220.0; }
        v /= days;
        if v > best.v { best.v = v; best.to = to; best.buy = buy; }
    }
    best
}
fn next_press() {
    if this.sheet == "won" { if this.trade.over == true { return "next"; } this.trade.over = true; return ["wait", 3.5]; }
    if this.mode == "road" {
        if this.meet != () {
            let m = this.meet;
            return tap_on(switch m.kind { "toll" => "word" + m.picks.index_of(m.right), "sit" => if m.right == "treat" && this.treats < 1 { "sing" } else { m.right }, _ => "yes" }, 2.6);
        }
        // Slowly over the first rough ground, and wherever something may fall off
        if this.load.len() > 0 && this.trip.eased != true && this.rough_ahead(this.trip.far - 1.0) { this.trip.easy = true; return if pressing("easy") { () } else { ["keep", 0.5, 1.475] }; }
        if this.trip.easy == true { this.trip.easy = (); if this.first_marked("fall") < 0 { this.trip.eased = true; } return ["lift", 0.1]; }
        return ();
    }
    if this.mode == "haggle" {
        if this.talks.wait > 0.0 { return (); }
        return if this.talks.over { tap_on("shake", 0.9) } else { tap_on(answer_for(this.talks.feels), 1.7) };
    }
    if this.trade.visit != this.visit { this.visits += 1; this.trade = #{ visit: this.visit, last: "", plan: (), board: false, parts: false, haggled: false }; }
    if this.visits > 4 { return "next"; }
    let t = this.trade; let town = this.towns[this.here];
    if this.sheet == "board" {
        for k in 0..town.jobs.len() { let j = town.jobs[k]; if (if j.kind == "rider" { this.riders_now() == 0 } else { this.bag.len() < 5 }) && this.apart[this.here][j.to] < 20.0 { return tap_on("job" + k, 1.0); } }
        return tap_on("shut", 0.5);
    }
    if this.sheet == "parts" {
        for k in [2, 4, 3, 0, 1] { let p = this.part_price(k); if t.part != true && p != () && this.coins > p + 90 { this.trade.part = true; return tap_on("part" + k, 1.2); } }
        return tap_on("shut", 1.0);
    }
    if this.mode == "book" {
        if this.look_at != t.plan.to { return tap_on("town" + t.plan.to, 1.2); }
        return tap_on("leave", 1.3);
    }
    if this.mode != "town" || this.sheet != "" { return "next"; }
    // What's wanted here is sold while it fetches a fair price, and what was asked for elsewhere is kept
    let job = this.errand();
    if t.plan == () {
        for i in 0..this.load.len() {
            let p = this.load[i]; let tag = this.tag_here(p.g);
            if tag == () || tag.makes || (job != () && job.g == p.g && job.to != this.here && this.count_of(p.g) <= 2) { continue; }
            if this.asked(this.here, p.g) == 0 && tag.price < good_of(p.g).price * if this.coins < 40 { 0.5 } else { 0.8 } { continue; }
            this.trade.last = p.g;
            return #{ act: ["carry", "sq" + (p.x + p.c[0][0]) + " " + (p.y + p.c[0][1]), "want " + p.g], aim: if t.last == p.g { 0.3 } else { 1.1 }, rest: 0.35 };
        }
        if !t.board && town.jobs.len() > 0 { this.trade.board = true; return tap_on("board", 0.7); }
        this.trade.plan = this.plan_trip();
        if this.trade.plan.to < 0 { return "next"; }
        return ["wait", 0.4];
    }
    let buy = t.plan.buy;
    if buy.len() > 0 {
        let g = buy[0]; let tag = this.tag_here(g); let picked = this.pick != () && this.pick.from == "shop" && this.pick.g == g;
        if this.pick != () && !picked { return tap_on("back", 0.4); }
        if !t.haggled && !this.dealt { if picked { this.trade.haggled = true; return tap_on("haggle", 0.8); } return tap_on("make " + g, 0.9); }
        let at = if tag.left < 1 || tag.price > this.coins { () } else { this.safe_place(g) };
        if at == () { while this.trade.plan.buy.len() > 0 && this.trade.plan.buy[0] == g { this.trade.plan.buy.remove(0); } return if this.pick != () { tap_on("back", 0.4) } else { ["wait", 0.1] }; }
        if at.t > 0 && !picked { return tap_on("make " + g, 0.6); }
        if picked && this.turn != at.t { return tap_on("turn", 0.5); }
        this.trade.plan.buy.remove(0); this.trade.last = g;
        return if picked { tap_on(at.tap, 0.6) } else { #{ act: ["carry", "make " + g, at.tap], aim: if t.last == g { 0.3 } else { 0.8 }, rest: 0.35 } };
    }
    if this.pick != () { return tap_on("back", 0.4); }
    if !t.parts { this.trade.parts = true; for k in 0..5 { let p = this.part_price(k); if p != () && this.coins > p + 90 { return tap_on("parts", 0.8); } } }
    tap_on("book", 0.7)
}

/* ---- Small helpers for solid things ---- */

fn bl(x, y, z, w, h, d, c) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, round: 0.05, color: c }); }
fn cn(x, y, z, w, h, c) { solid_can(#{ x: x, y: y, z: z, w: w, h: h, round: 0.03, color: c }); }
fn log3(x, y, z, w, long, c) { solid_can(#{ x: x, y: y, z: z, w: w, h: long, tilt: 90, round: 0.04, color: c, look: "wood" }); }

/* ---- Goods, around their middle, with the cart's front toward +Z. A square of the cart is 0.62 ---- */

fn goods_model(g) {
    let name = "good " + g;
    if !model(name) { return name; }
    let c = 0.62;
    switch g {
        "flour" => { solid_ball(#{ x: 0, y: -0.02, z: 0, w: 0.56, h: 0.56, d: 1.02, color: "sack" }); solid_block(#{ x: 0, y: -0.1, z: 0, w: 0.54, h: 0.4, d: 0.94, round: 0.18, color: "sack" }); solid_can(#{ x: 0, y: -0.04, z: 0, w: 0.585, h: 0.34, tilt: 90, round: 0.04, color: "paint2" }); solid_can(#{ x: 0, y: -0.04, z: 0, w: 0.6, h: 0.16, tilt: 90, round: 0.02, color: "light" }); for e in [-1, 1] { solid_can(#{ x: 0, y: -0.02, z: e * 0.49, w: 0.2, h: 0.07, tilt: 90, color: "logc" }); solid_can(#{ x: 0, y: -0.02, z: e * 0.55, w: 0.28, h: 0.1, tilt: 90, round: 0.04, color: "sack" }); } }
        "eggs" => { put_wood(0, -0.2, 0, 0.96, 0.2, 1.18, "straw"); for x in 0..3 { for z in 0..4 { put_egg(-0.29 + x * 0.29, 0.0, -0.42 + z * 0.28, 0.24, 0.34, 0.24, if (x + z) % 3 == 0 { "#e9b98a" } else { "eggc" }); } } }
        "honey" => { cn(0, -0.04, 0, 0.54, 0.46, "honeyc"); cn(0, 0.2, 0, 0.46, 0.1, "honeyc"); cn(0, 0.26, 0, 0.52, 0.09, "paint"); solid_can(#{ x: 0, y: -0.05, z: 0, w: 0.56, h: 0.2, color: "cream" }); solid_can(#{ x: -0.27, y: -0.05, z: 0, w: 0.15, h: 0.06, roll: 90, sides: 6, color: "honeyc" }); }
        "berries" => { solid_can(#{ x: 0, y: -0.12, z: 0, w: 0.44, h: 0.34, top: 1.32, round: 0.03, color: "oak", look: "wood" }); cn(0, 0.05, 0, 0.6, 0.06, "oak2"); for k in 0..9 { let a = k * 0.7; let far = if k == 0 { 0.0 } else { 0.17 }; put_egg(sin(a) * far, 0.12 + if k == 0 { 0.08 } else { 0.0 }, cos(a) * far, 0.19, 0.19, if k % 3 == 1 { "berry2" } else { "berry" }); } put_egg(0.05, 0.25, 0.05, 0.14, 0.05, 0.08, "leafy"); }
        "cheese" => { solid_can(#{ x: 0, y: 0, z: 0, w: 0.58, h: 0.58, round: 0.06, color: "cheesec" }); solid_can(#{ x: 0, y: 0, z: 0, w: 0.595, h: 0.18, color: "paint" }); for k in 0..4 { put_egg(sin(k * 1.7) * 0.15, 0.285, cos(k * 1.7) * 0.15, 0.11, 0.04, "#d99a22"); } put_egg(-0.27, 0.18, 0.1, 0.09, 0.09, "#d99a22"); put_egg(-0.26, -0.2, -0.1, 0.1, 0.1, "#d99a22"); }
        "wool" => { for p in [[0, 0, 0, 0.98], [0.1, 0.27, 0.27, 0.66], [-0.1, 0.27, -0.27, 0.66], [-0.1, -0.27, 0.27, 0.66], [0.1, -0.27, -0.27, 0.66], [0.1, 0.0, 0.32, 0.6], [0.1, 0.0, -0.32, 0.6], [0.18, 0.3, 0.0, 0.6], [0.18, -0.3, 0.0, 0.6]] { put_egg(p[0], p[1], p[2], p[3], p[3], "woolc"); } bl(0, 0, 0, 1.06, 1.22, 0.1, "rose"); bl(0, 0, 0, 1.06, 0.1, 1.22, "rose"); put_egg(-0.52, 0, 0, 0.2, 0.2, "paint"); }
        "pots" => { put_egg(0, -0.16, 0, 0.58, 0.82, 0.58, "potc"); solid_can(#{ x: 0, y: 0.3, z: 0, w: 0.3, h: 0.36, color: "potc" }); cn(0, 0.5, 0, 0.46, 0.12, "potc"); cn(0, -0.55, 0, 0.36, 0.1, "potc"); cn(0, -0.1, 0, 0.6, 0.12, "pot2"); for k in 0..6 { let a = k * 1.047; put_egg(sin(a) * 0.25, 0.1, cos(a) * 0.25, 0.1, 0.1, "cream"); } for s in [-1, 1] { solid_can(#{ x: 0, y: 0.2, z: s * 0.23, w: 0.08, h: 0.42, tilt: s * -24, color: "potc" }); } }
        "cake" => { solid_block(#{ x: 0, y: -0.27, z: 0, w: 0.96, h: 0.07, d: 1.2, round: 0.03, color: "light" }); solid_block(#{ x: 0, y: -0.1, z: 0, w: 0.84, h: 0.3, d: 1.06, round: 0.1, color: "cake2" }); solid_block(#{ x: 0, y: 0.08, z: 0, w: 0.88, h: 0.18, d: 1.1, round: 0.08, color: "cakec" }); for k in 0..5 { put_egg(-0.42, -0.0, -0.44 + k * 0.22, 0.12, 0.2, "cakec"); } for k in 0..3 { put_egg(0.08, 0.2, -0.34 + k * 0.34, 0.18, 0.18, "berry"); } }
        "logs" => { for p in [[-0.25, -0.16], [0.25, -0.16], [0.0, 0.15]] { log3(p[0], p[1], 0, 0.36, 1.8, "logc"); for s in [-0.9, 0.9] { solid_can(#{ x: p[0], y: p[1], z: s, w: 0.29, h: 0.03, tilt: 90, color: "log2" }); } } for s in [-0.5, 0.5] { bl(0, 0, s, 0.9, 0.05, 0.08, "rope"); } }
        "coal" => { put_wood(0, -0.14, 0, 0.58, 0.32, 0.58, "oak2"); for s in [-0.27, 0.27] { bl(0.0, -0.14, s, 0.6, 0.08, 0.05, "iron"); } for k in 0..8 { let a = k * 0.8; let far = if k == 0 { 0.0 } else { 0.16 }; solid_block(#{ x: sin(a) * far, y: 0.08 + (k % 2) * 0.07, z: cos(a) * far, w: 0.23, h: 0.2, d: 0.23, turn: k * 37, roll: k * 23, round: 0.05, color: "coalc" }); } }
        "cloth" => { for p in [[-0.25, -0.15, "clothc"], [0.25, -0.15, "rose"], [0.0, 0.14, "cloth2"]] { solid_can(#{ x: p[0], y: p[1], z: 0, w: 0.36, h: 1.12, tilt: 90, round: 0.04, color: p[2] }); solid_can(#{ x: p[0], y: p[1], z: 0, w: 0.12, h: 1.2, tilt: 90, color: "cream" }); solid_can(#{ x: p[0], y: p[1], z: 0.0, w: 0.365, h: 0.1, tilt: 90, color: "light" }); } }
        "tea" => { solid_block(#{ x: 0, y: -0.05, z: 0, w: 0.54, h: 0.5, d: 0.54, round: 0.07, color: "teac" }); solid_block(#{ x: 0, y: 0.22, z: 0, w: 0.57, h: 0.12, d: 0.57, round: 0.04, color: "gold" }); put_egg(0, 0.3, 0, 0.12, 0.1, "gold"); put_egg(-0.27, -0.05, 0.05, 0.05, 0.3, 0.17, "#c9f0a8"); put_egg(-0.27, -0.05, -0.08, 0.05, 0.2, 0.12, "#c9f0a8"); }
        "lamp" => { cn(0, -0.25, 0, 0.46, 0.1, "iron"); put_egg(0, 0.0, 0, 0.42, 0.46, 0.42, "glowy"); put_lamp(0, 0, 0, 0.36, "glowy"); for k in 0..4 { let a = k * 1.571 + 0.78; bl(sin(a) * 0.2, 0, cos(a) * 0.2, 0.05, 0.44, 0.05, "iron"); } put_can(0, 0.23, 0, 0.46, 0.12, "iron", 0.5); put_egg(0, 0.3, 0, 0.1, 0.1, "gold"); }
        "ice" => { for s in [-0.3, 0.3] { solid_block(#{ x: 0, y: 0, z: s, w: 0.86, h: 0.56, d: 0.56, round: 0.07, color: "ice", turn: s * 8 }); solid_block(#{ x: -0.38, y: 0.12, z: s - 0.08, w: 0.1, h: 0.1, d: 0.26, round: 0.03, color: "light" }); put_egg(0.1, 0.27, s, 0.5, 0.08, 0.36, "light"); } }
        "toys" => { solid_block(#{ x: 0, y: -0.31, z: 0, w: 0.86, h: 0.58, d: 1.18, round: 0.05, color: "toy2" }); solid_block(#{ x: 0, y: -0.31, z: 0, w: 0.9, h: 0.14, d: 1.22, round: 0.04, color: "toy3" }); solid_star(#{ x: -0.45, y: -0.31, z: 0.3, w: 0.34, h: 0.34, d: 0.06, turn: 90, color: "light" }); put_egg(0, 0.22, -0.31, 0.5, 0.46, "toy1"); solid_ball(#{ x: 0, y: 0.5, z: -0.31, w: 0.34, h: 0.3, d: 0.34, color: "toy3" }); for s in [-0.09, 0.09] { put_egg(-0.15, 0.54, -0.31 + s, 0.07, 0.08, "ink"); } cn(0, 0.02, 0.31, 0.3, 0.1, "toy1"); put_egg(0, 0.08, 0.31, 0.26, 0.1, "light"); }
        _ => { solid_can(#{ x: 0, y: -0.06, z: 0, w: 1.0, h: 0.78, top: 0.5, round: 0.05, color: "bellc" }); put_egg(0, 0.3, 0, 0.56, 0.4, 0.56, "bellc"); cn(0, -0.46, 0, 1.16, 0.16, "bellc"); put_egg(0, -0.55, 0, 0.26, 0.14, "iron"); solid_can(#{ x: 0, y: -0.2, z: 0, w: 0.93, h: 0.08, color: "#ffe9a0" }); put_wood(0, 0.54, 0, 0.18, 0.14, 0.9, "oak2"); }
    }
    end_model(); name
}
fn goods_middle(p) { let s = size_of(p.c); [(p.x + s[0] / 2.0 - 0.0) * 0.62, (p.y + s[1] / 2.0) * 0.62] }

/* ---- The cart, with its floor at 1.0 and its front toward +Z ---- */

fn cart_model() {
    let w = this.wide(); let h = this.high(); let p = this.parts; let c = 0.62; let long = w * c;
    let name = "cart " + w + h + p[2] + p[3] + p[4];
    if !model(name) { return name; }
    for k in 0..w { put_wood(0, 0.95, -long / 2.0 + (k + 0.5) * c, 1.24, 0.1, c - 0.03, if k % 2 == 0 { "oak" } else { "oak2" }); }
    for x in [-0.42, 0.42] { put_wood(x, 0.84, 0.2, 0.13, 0.14, long + 0.9, "oak2"); }
    // The far side is high, and the near one low, so what's packed shows
    let tall = h * c;
    for z in [-long / 2.0 - 0.03, long / 2.0 + 0.03] { put_wood(0, 1.0 + tall * 0.42, z, 1.26, tall * 0.84, 0.08, "paint"); put_wood(0, 1.0 + tall * 0.86, z, 1.34, 0.09, 0.13, "gold"); }
    let n = w + 1; for k in 0..n { let z = -long / 2.0 + k * c; put_wood(0.6, 1.0 + tall * 0.44, z, 0.09, tall * 0.88, 0.1, "oak2"); }
    for k in 0..h { put_wood(0.6, 1.2 + k * c, 0, 0.06, 0.26, long, if k % 2 == 0 { "paint" } else { "oak" }); }
    put_wood(-0.61, 0.99, 0, 0.09, 0.2, long + 0.1, "paint"); bl(-0.665, 1.0, 0, 0.02, 0.05, long, "gold");
    for k in 0..w { put_egg(-0.67, 1.0, -long / 2.0 + (k + 0.5) * c, 0.1, 0.1, "gold"); }
    // The driver's seat, low in front, and the shafts
    put_wood(0, 1.12, long / 2.0 + 0.42, 1.1, 0.1, 0.5, "oak"); put_wood(0, 0.92, long / 2.0 + 0.5, 1.0, 0.36, 0.1, "paint"); 
    for x in [-0.5, 0.5] { put_wood(x, 0.74, long / 2.0 + 1.55, 0.09, 0.09, 2.0, "oak2"); put_egg(x, 0.74, long / 2.0 + 2.55, 0.16, 0.16, "gold"); }
    solid_can(#{ x: -0.72, y: 1.62, z: long / 2.0 + 0.1, w: 0.05, h: 0.8, color: "iron" }); put_lamp(-0.72, 1.98, long / 2.0 + 0.1, 0.24, "glowy"); put_can(-0.72, 2.13, long / 2.0 + 0.1, 0.28, 0.1, "iron", 0.4);
    // What was made better can be seen
    if p[2] > 0 { for z in [-long * 0.28, long * 0.28] { for x in [-0.5, 0.5] { for k in 0..2 + p[2] { solid_can(#{ x: x, y: 0.6 + k * 0.075, z: z, w: 0.26, h: 0.04, color: "metal" }); } } } }
    if p[4] > 0 {
        let top = 1.0 + tall + 0.42;
        for z in [-long / 2.0, 0.0, long / 2.0] { solid_can(#{ x: 0.62, y: (1.0 + top) / 2.0, z: z, w: 0.08, h: top - 1.0, color: "oak2" }); }
        for k in 0..w * 2 { let z = -long / 2.0 + (k + 0.5) * c / 2.0; let q = if k % 2 == 0 { "paint2" } else { "light" }; solid_block(#{ x: 0.2, y: top + 0.05, z: z, w: 1.0, h: 0.07, d: c / 2.0 + 0.01, roll: -14, round: 0.02, color: q }); solid_ball(#{ x: -0.29, y: top - 0.1, z: z, w: 0.08, h: 0.24, d: c / 2.0, color: q }); }
    }
    end_model(); name
}
fn wheel_model() {
    let v = this.parts[3]; let name = "wheel " + v;
    if !model(name) { return name; }
    solid_can(#{ x: 0, y: 0, z: 0, w: 1.0, h: 0.13, roll: 90, round: 0.03, color: if v > 0 { "iron" } else { "oak2" }, look: if v > 0 { "plain" } else { "wood" } });
    for s in [-1, 1] { solid_can(#{ x: s * 0.05, y: 0, z: 0, w: 0.8, h: 0.06, roll: 90, color: if v > 1 { "metal" } else { "cream" } }); }
    for k in 0..4 { for s in [-1, 1] { solid_block(#{ x: s * 0.075, y: 0, z: 0, w: 0.06, h: 0.86, d: 0.09, tilt: k * 45, round: 0.02, color: if v > 0 { "paint" } else { "oak" } }); } }
    solid_can(#{ x: 0, y: 0, z: 0, w: 0.26, h: 0.28, roll: 90, round: 0.05, color: "gold" });
    end_model(); name
}
// All that's on the cart as one, made again when it changes
fn load_model(load, wide) {
    let key = 7; let all = content("goods").keys();
    for p in load { key = (key * 37 + all.index_of(p.g) * 1009 + p.t * 211 + p.x * 41 + p.y * 7 + wide) % 1000003; }
    for p in load { goods_model(p.g); }
    if model("load", key) {
        for p in load { let m = goods_middle(p); solid_model("good " + p.g, #{ x: 0, y: m[1], z: m[0] - wide * 0.31, tilt: p.t * -90 }); }
        end_model();
    }
    "load"
}
// The cart, its load, you, and Hodge, at a place, looking the way `turn` says
fn draw_rig(x, y, z, turn, tilt, rolling, skip) {
    let a = turn / 57.29578; let sx = sin(a); let sz = cos(a); let long = this.wide() * 0.62;
    let rock = if rolling { wave(3.2, 0) * (0.7 + this.tip * 3.0) } else { 0.0 };
    solid_model(this.cart_model(), #{ x: x, y: y, z: z, turn: turn, tilt: tilt, roll: rock * 0.5 });
    let wheel = this.wheel_model(); let spin = this.trip_far() / 0.5 * 57.29578;
    let up = -sin(tilt / 57.29578);
    for f in [-long * 0.28, long * 0.28] { for s in [-0.74, 0.74] { solid_model(wheel, #{ x: x + sx * f + sz * s, y: y + 0.5 + up * f, z: z + sz * f - sx * s, turn: turn, tilt: spin }); } }
    let load = this.load; if skip >= 0 { load.remove(skip); }
    if load.len() > 0 { solid_model(load_model(load, this.wide()), #{ x: x - sx * 0.0, y: y + 1.0, z: z, turn: turn, tilt: tilt, roll: rock }); }
    let f = long / 2.0 + 0.42; let bob = if rolling { abs(wave(6.4, 0)) * 0.04 } else { 0.0 };
    let rider = (); for j in this.bag { if j.kind == "rider" { rider = j; } }
    let side = if rider == () { 0.0 } else { 0.27 };
    solid_goo(#{ name: "you", x: x + sx * f + sz * side, y: y + 1.17 + bob + up * f, z: z + sz * f - sx * side, size: 0.62, color: "hero", turn: turn + if rolling { 0.0 } else { -48.0 }, mood: "happy", wears: ["straw_hat"] });
    if rider != () { let who = content("people")[rider.who]; solid_goo(#{ name: "rider", x: x + sx * f - sz * 0.29, y: y + 1.17 + bob + up * f, z: z + sz * f + sx * 0.29, size: if rider.dot == true { 0.42 } else { 0.56 }, color: who.color, eyes: who.eyes ?? "round", turn: turn + if rolling { 20.0 } else { -40.0 }, mood: "joy" }); }
    // Hodge
    let h = long / 2.0 + 1.72; let step = if rolling { abs(wave(6.0, 1)) * 0.12 } else { 0.0 };
    let sits = this.meet != () && this.meet.kind == "sit";
    let mood = if sits { "sad" } else if this.trip != () && this.trip.eaten && this.marks.contains("eat") { "joy" } else if this.spirits > 0.75 { "joy" } else if this.spirits > 0.4 { "happy" } else { "sleepy" };
    let tall = if sits { 1.05 } else { 1.34 };
    solid_goo(#{ name: "hodge", x: x + sx * h, y: y + step + up * h + 0.02, z: z + sz * h, w: 1.42, h: tall, d: 1.42, size: 1.38, color: "hodge", turn: turn + if rolling { 0.0 } else { -38.0 }, mood: mood, clear: 0.25, wears: ["bear_ears", "puff_tail"], marks: "belly", mark: "sack" });
    solid_can(#{ x: x + sx * (h - 0.1), y: y + step + 0.52 + up * h, z: z + sz * (h - 0.1), w: 1.42, h: 0.12, tilt: 14, turn: turn, color: "paint" });
    put_lamp(x + sx * (h + 0.72), y + step + 0.42 + up * h, z + sz * (h + 0.72), 0.16, "gold");
}
fn trip_far() { if this.trip == () { 0.0 } else { this.trip.far } }

/* ---- The land ---- */

fn look_now() { content("looks")[this.l.look] }
fn made_at() { this.land * 10 + this.season() }
fn near_road(x, z, far) { for r in this.roads { for p in r.way { if abs(p[0] - x) < far && abs(p[2] - z) < far && distance(p[0], p[2], x, z) < far { return true; } } } false }
fn near_town(x, z, far) { for t in this.towns { if distance(t.x, t.z, x, z) < far { return true; } } false }

// (Nothing tall stands between a town and whoever looks at it)
fn in_front(x, z) { for t in this.towns { if abs(t.x - x) < 8.0 && z > t.z && z < t.z + 16.0 { return true; } } false }
fn ground_model() {
    let k = this.look_now(); let s = this.season(); let cold = s == 3 && k.sand != true;
    if !model("ground", this.made_at()) { return "ground"; }
    let c = k.ground[s]; let look = if k.sand == true { "sand" } else { "grass" };
    if this.l.river == () { solid_block(#{ x: 0, y: -1.0, z: -4, w: 170, h: 2.0, d: 170, color: c, look: look }); }
    else {
        let r = this.l.river;
        solid_block(#{ x: 0, y: -1.0, z: r - 2.6 - 45.0, w: 170, h: 2.0, d: 90.0, color: c, look: look });
        solid_block(#{ x: 0, y: -1.0, z: r + 2.6 + 35.0, w: 170, h: 2.0, d: 70.0, color: c, look: look });
        solid_block(#{ x: 0, y: -1.6, z: r, w: 170, h: 1.0, d: 6.0, color: "deep", look: "rock" });
        for i in 0..46 { let x = -40.0 + i * 1.8; let side = if i % 2 == 0 { -1.0 } else { 1.0 }; if !this.near_road(x, r, 3.2) { put_egg(x + luck(i) * 1.5, -0.15, r + side * (2.45 + luck(i + 4) * 0.4), 0.7 + luck(i + 9) * 0.8, 0.6, k.rock); } }
    }
    for h in this.l.hills { solid_ball(#{ x: h[0], y: -h[3] * 2.8 / 1.2, z: h[1], w: h[2] * 2.0, h: h[3] * 8.0 / 1.2, d: h[2] * 2.0, color: c, look: look }); }
    // Roads, with bridges over the river and stones where they're rough
    for i in 0..this.roads.len() {
        let name = this.lay(i); let long = track_long(name); let q = this.roads[i];
        solid_track(name, #{ wide: 2.3, rail: 0, floor: k.path, look: "sand" });
        let n = (long / 1.1).to_int();
        for j in 3..n - 2 {
            let p = track_at(name, j * 1.1); let v = luck(i * 53 + j); let side = if j % 2 == 0 { 1.12 } else { -1.12 };
            let over = this.l.river != () && abs(p.z - this.l.river) < 3.4;
            if over {
                for e in [-1.05, 1.05] { solid_can(#{ x: p.x + p.right[0] * e, y: p.y + 0.35, z: p.z + p.right[2] * e, w: 0.16, h: 0.9, color: "paint" }); put_egg(p.x + p.right[0] * e, p.y + 0.86, p.z + p.right[2] * e, 0.24, 0.24, "gold"); solid_block(#{ x: p.x + p.right[0] * e, y: p.y + 0.62, z: p.z + p.right[2] * e, w: 0.1, h: 0.1, d: 1.2, turn: p.turn, tilt: p.tilt, color: "cream" }); }
                solid_block(#{ x: p.x, y: p.y - 0.02, z: p.z, w: 2.2, h: 0.12, d: 1.06, turn: p.turn, tilt: p.tilt, round: 0.03, color: if j % 2 == 0 { "oak" } else { "oak2" }, look: "wood" });
                solid_block(#{ x: p.x, y: p.y - 0.9, z: p.z, w: 1.5, h: 1.5, d: 0.35, turn: p.turn, color: k.rock, look: "rock" });
            } else if v < 0.55 { put_egg(p.x + p.right[0] * side * (1.0 + v * 0.3), p.y - 0.02, p.z + p.right[2] * side * (1.0 + v * 0.3), 0.28 + v * 0.4, 0.24 + v * 0.2, if cold { "snow" } else { k.rock }); }
        }
        for part in q.rough {
            let at = part * long;
            for j in 0..13 { let p = track_at(name, at - 2.2 + j * 0.36); let off = (luck(i * 31 + j * 7) - 0.5) * 1.7; solid_ball(#{ x: p.x + p.right[0] * off, y: p.y - 0.03, z: p.z + p.right[2] * off, w: 0.42 + luck(j) * 0.25, h: 0.26, d: 0.4, turn: j * 40, color: mix(k.rock, k.path, 0.3), look: "rock" }); }
            for e in [-3.4, 3.4] { let p = track_at(name, at + e); let b = if e < 0.0 { 1.0 } else { -1.0 }; let x = p.x + p.right[0] * 1.6 * b; let z = p.z + p.right[2] * 1.6 * b; put_wood(x, p.y + 0.6, z, 0.12, 1.3, 0.12, "oak2"); solid_block(#{ x: x, y: p.y + 1.35, z: z, w: 0.72, h: 0.72, d: 0.08, turn: p.turn + if e < 0.0 { 180 } else { 0 }, roll: 45, round: 0.05, color: "gold" }); for m in [-0.13, 0.13] { put_egg(x + p.right[0] * m, p.y + 1.3, z + p.right[2] * m, 0.24, 0.2, "ink"); } }
        }
        if q["pass"] { for e in [0.4, 0.6] { let p = track_at(name, long * e); for b in [-1.0, 1.0] { put_rock(p.x + p.right[0] * 3.2 * b, 1.6, p.z + p.right[2] * 3.2 * b, 2.6, 3.8, 3.4, k.rock, p.turn + b * 12); put_egg(p.x + p.right[0] * 3.3 * b, 3.5, p.z + p.right[2] * 3.3 * b, 2.4, 0.9, "snow"); } } }
        if q.gate > 0 { let p = track_at(name, long * 0.5); for b in [-1.0, 1.0] { put_rock(p.x + p.right[0] * 1.6 * b, p.y + 0.9, p.z + p.right[2] * 1.6 * b, 0.6, 1.9, 0.6, k.rock, p.turn); put_lamp(p.x + p.right[0] * 1.6 * b, p.y + 2.05, p.z + p.right[2] * 1.6 * b, 0.36, "rose"); } }
    }
    // What stands far off, all around
    for i in 0..26 { let a = i * 0.2417; let far = 56.0 + luck(i) * 9.0; let x = sin(a) * far * 0.95; let z = cos(a) * far - 2.0;
        if k.peaks == true { let h = 11.0 + luck(i + 5) * 13.0; solid_can(#{ x: x, y: h / 2.0 - 1.0, z: z, w: h * 1.35, h: h, top: 0.06, color: k.rock, look: "rock" }); solid_can(#{ x: x, y: h * 0.83 - 1.0, z: z, w: h * 0.5, h: h * 0.36, top: 0.05, color: "snow" }); }
        else if k.mesas == true { let h = 5.0 + luck(i + 5) * 8.0; for m in 0..3 { put_rock(x, h / 3.0 * (m + 0.5), z, 9.0 - m * 1.2, h / 3.0 + 0.1, 8.0 - m, if m % 2 == 0 { k.rock } else { mix(k.rock, "cream", 0.25) }, i * 29 + m * 9); } }
        else { solid_ball(#{ x: x, y: -2.0, z: z, w: 24.0, h: 12.0 + luck(i + 5) * 9.0, d: 18.0, color: mix(c, k.leaf[s], 0.4), look: look }); }
    }
    end_model(); "ground"
}
// Woods and flowers, in squares of 18, so only what's close is drawn
fn chunk_model(cx, cz, far) {
    // (From high above, a tree is one round crown)
    let name = if far { "high " } else { "wild " } + cx + " " + cz;
    let k = this.look_now(); let s = this.season();
    if !model(name, this.made_at()) { return name; }
    for i in 0..if far { 15 } else { 27 } {
        let n = (cx + 9) * 1301 + (cz + 9) * 373 + i * 17 + this.land * 97;
        let x = (cx + luck(n)) * 18.0; let z = (cz + luck(n + 5)) * 18.0; let v = luck(n + 11);
        if this.near_road(x, z, if i < 15 { 6.2 } else { 2.7 }) || this.near_town(x, z, 7.6) || this.in_front(x, z) || (this.l.river != () && abs(z - this.l.river) < 4.0) { continue; }
        let y = hill_high(this.l.hills, x, z);
        if k.sand == true {
            if i < 7 { cactus(x, y, z, 0.7 + v * 0.7, n); } else if i < 11 { put_rock(x, y + 0.3, z, 1.0 + v, 0.8 + v, 1.0, k.rock, n % 90); } else if i < 15 { solid_ball(#{ x: x, y: y, z: z, w: 0.9, h: 0.6, d: 0.9, color: k.leaf[s] }); }
            continue;
        }
        if far { let w = 2.1 + v * 1.2; solid_ball(#{ x: x, y: y + 1.5, z: z, w: w, h: w * 1.2, d: w, color: if n % 3 == 0 { mix(k.leaf[s], "#ffffff", 0.14) } else { k.leaf[s] } }); continue; }
        if i < 15 { solid_tree(#{ x: x, y: y - 0.05, z: z, w: 1.9 + v * 1.1, h: 2.8 + luck(n + 2) * 1.6, color: if n % 3 == 0 { mix(k.leaf[s], "#ffffff", 0.14) } else { k.leaf[s] }, trunk: "trunk", seed: n, kind: if k.pine == true && n % 4 > 0 { "pine" } else { "leafy" } }); }
        else if i < 18 { put_rock(x, y + 0.15, z, 0.6 + v * 0.7, 0.5 + v * 0.3, 0.6, k.rock, n % 90); }
        else if s != 3 { let c = ["rose", "gold", "light", "berry2", "#5cb8f5"][n % 5]; for q in 0..3 { let fx = x + sin(q * 2.1) * 0.35; let fz = z + cos(q * 2.1) * 0.35; cn(fx, y + 0.2, fz, 0.07, 0.4, "leafy"); put_egg(fx, y + 0.42, fz, 0.3, 0.2, 0.3, c); put_egg(fx, y + 0.5, fz, 0.12, 0.1, "gold"); } }
        else if i < 25 { solid_ball(#{ x: x, y: y, z: z, w: 1.4 + v, h: 0.5, d: 1.2, color: "snow" }); }
    }
    end_model(); name
}
fn cactus(x, y, z, h, n) {
    let c = if n % 2 == 0 { "#4fae72" } else { "#5fb85e" };
    solid_can(#{ x: x, y: y + h, z: z, w: 0.55, h: h * 2.0, round: 0.27, color: c });
    for s in [-1, 1] { let up = 0.75 + luck(n + s) * 0.5; solid_can(#{ x: x + s * 0.42, y: y + h * up, z: z, w: 0.3, h: 0.6, roll: 90, round: 0.14, color: c }); solid_can(#{ x: x + s * 0.68, y: y + h * up + 0.34, z: z, w: 0.32, h: 0.85, round: 0.15, color: c }); }
    put_egg(x, y + h * 2.0 + 0.05, z, 0.34, 0.26, "rose");
}
fn house(x, z, turn, size, wall, roof, n) {
    let a = turn / 57.29578; let o = |px, pz| [x + px * cos(a) + pz * sin(a), z - px * sin(a) + pz * cos(a)];
    let h = 1.5 * size; let w = (1.7 + (n % 3) * 0.2) * size;
    solid_block(#{ x: x, y: h / 2.0, z: z, w: w, h: h, d: 1.6 * size, turn: turn, round: 0.08, color: wall });
    if n % 3 == 1 { solid_can(#{ x: x, y: h + 0.62 * size, z: z, w: w * 1.62, h: 1.3 * size, top: 0.04, round: 0.05, turn: turn, color: roof }); }
    else { for s in [-1, 1] { let p = o.call(s * w * 0.27, 0.0); solid_block(#{ x: p[0], y: h + 0.42 * size, z: p[1], w: w * 0.86, h: 0.16, d: 1.95 * size, turn: turn, roll: s * 44, round: 0.05, color: roof }); } let p = o.call(0.0, 0.0); solid_block(#{ x: p[0], y: h + 0.1, z: p[1], w: w * 0.74, h: w * 0.74, d: 1.5 * size, turn: turn, roll: 45, round: 0.02, color: wall }); }
    let p = o.call(-0.05 * size, 0.81 * size); solid_block(#{ x: p[0], y: 0.45 * size, z: p[1], w: 0.5 * size, h: 0.9 * size, d: 0.08, turn: turn, round: 0.04, color: "oak2" });
    for s in [-1, 1] { let p = o.call(s * 0.56 * size, 0.81 * size); solid_block(#{ x: p[0], y: 0.86 * size, z: p[1], w: 0.36 * size, h: 0.42 * size, d: 0.07, turn: turn, round: 0.03, color: "glowy", look: "glow" }); }
    let p = o.call(w * 0.3, -0.3); bl(p[0], h + 0.9 * size, p[1], 0.26, 0.8 * size, 0.26, "potc");
}
// Which ways around a town no road leaves by, as a list of angles from the toward-the-player side
fn free_ways(i) {
    let t = this.towns[i]; let all = [];
    for k in 0..13 {
        let a = 0.95 + k * 0.365; let free = true;
        for r in this.roads { let n = r.way.len(); let p = if r.a == i { r.way[2] } else if r.b == i { r.way[n - 3] } else { () }; if p != () { let d = (atan(p[0] - t.x, p[2] - t.z) - a) % tau(); if d > 3.14159 { d -= tau(); } if d < -3.14159 { d += tau(); } if abs(d) < 0.36 { free = false; } } }
        if free { all.push(a); }
    }
    all
}
fn town_model(i) {
    let name = "town " + i; let k = this.look_now(); let t = this.towns[i]; let s = this.season();
    let fair = (); for f in this.l.fairs { if f.t == i && f.up > 1.0 && this.fair_on(f) > -2.5 { fair = f; } }
    if !model(name, this.made_at() * 2 + if fair != () { 1 } else { 0 }) { return name; }
    let x = t.x; let z = t.z;
    solid_can(#{ x: x, y: 0.09, z: z, w: 9.6, h: 0.12, round: 0.05, color: mix(k.path, "light", 0.25), look: "stone" });
    let ways = this.free_ways(i); let best = 0; for q in 0..ways.len() { if abs(ways[q] - 3.5) < abs(ways[best] - 3.5) { best = q; } }
    for q in 0..ways.len() {
        let a = ways[q]; if q == best { continue; }
        let far = if (q + i) % 2 == 0 { 5.7 } else { 6.9 }; if abs(a - ways[best]) < 0.4 { far = 8.2; }
        // (None right beside a road that bends, where it would hide the cart)
        if this.near_road(x + sin(a) * far, z + cos(a) * far, 2.9) { continue; }
        house(x + sin(a) * far, z + cos(a) * far, a * 57.29578 + 180.0, 1.0 + luck(q + i * 5) * 0.25, if s == 3 && k.sand != true { mix(k.wall, "light", 0.4) } else { k.wall }, if s == 3 && k.sand != true && q % 2 == 0 { "snow" } else { k.roofs[(q + i) % 3] }, q + i);
    }
    let a = ways[best]; landmark(t.look, x + sin(a) * 5.6, z + cos(a) * 5.4);
    // The market: stalls, a well of flowers, and lamps on a string
    stall(x - 2.6, z - 2.35, k.roofs[i % 3], t.makes); stall(x + 0.2, z - 3.0, k.roofs[(i + 1) % 3], t.wants);
    for e in [[-4.3, 1.6], [4.3, 1.5], [-3.9, 3.0], [3.9, 3.0]] { solid_can(#{ x: x + e[0], y: 0.3, z: z + e[1], w: 0.8, h: 0.5, round: 0.08, color: "potc" }); for q in 0..5 { put_egg(x + e[0] + sin(q * 1.3) * 0.24, 0.66, z + e[1] + cos(q * 1.3) * 0.24, 0.32, 0.28, ["rose", "gold", "light", "berry2"][(q + i) % 4]); } put_egg(x + e[0], 0.6, z + e[1], 0.55, 0.3, "leafy"); }
    for e in [-4.5, 4.5] { solid_can(#{ x: x + e, y: 1.7, z: z - 1.8, w: 0.12, h: 3.3, color: "oak2" }); put_egg(x + e, 3.4, z - 1.8, 0.24, 0.24, "gold"); }
    for q in 1..12 { let p = q / 12.0; let y = 3.3 - sin(p * 3.14159) * 0.75; let c = ["paint", "gold", "paint2", "rose", "leafy"][q % 5]; if fair != () { solid_block(#{ x: x - 4.5 + p * 9.0, y: y - 0.18, z: z - 1.8, w: 0.42, h: 0.5, d: 0.04, roll: (p - 0.5) * 24.0, round: 0.02, color: c }); } else { put_lamp(x - 4.5 + p * 9.0, y - 0.1, z - 1.8, 0.16, "glowy"); } }
    if fair != () { for q in 0..2 { let fx = x + [-6.8, 6.6][q]; let fz = z + [3.4, 3.8][q]; for up in 0..5 { if !this.near_road(fx, fz, 3.4) { break; } fz -= 1.7; } if this.near_road(fx, fz, 3.4) { continue; } for m in 0..8 { let b = m * 0.785; solid_block(#{ x: fx + sin(b) * 0.95, y: 0.8, z: fz + cos(b) * 0.95, w: 0.82, h: 1.6, d: 0.08, turn: m * 45, color: if m % 2 == 0 { ["paint", "paint2"][q] } else { "light" } }); } solid_can(#{ x: fx, y: 2.15, z: fz, w: 2.7, h: 1.2, top: 0.03, color: ["paint", "paint2"][q] }); put_egg(fx, 2.8, fz, 0.26, 0.26, "gold"); } }
    end_model(); name
}
fn stall(x, z, c, goods) {
    put_wood(x, 0.55, z, 2.1, 0.9, 0.8, "oak"); put_wood(x, 1.03, z, 2.3, 0.1, 1.0, "oak2");
    for e in [-1.0, 1.0] { solid_can(#{ x: x + e, y: 1.3, z: z - 0.45, w: 0.1, h: 2.6, color: "oak2" }); }
    for k in 0..6 { solid_block(#{ x: x - 1.0 + k * 0.4, y: 2.5, z: z + 0.1, w: 0.4, h: 0.08, d: 1.5, tilt: 16, round: 0.02, color: if k % 2 == 0 { c } else { "light" } }); put_egg(x - 1.0 + k * 0.4, 2.26, z + 0.82, 0.4, 0.26, 0.08, if k % 2 == 0 { c } else { "light" }); }
    for k in 0..4 { put_egg(x - 0.75 + k * 0.5, 1.2, z + 0.15, 0.36, 0.3, ["gold", "berry", "leafy", "honeyc"][(k + goods.len()) % 4]); }
}
// What a town is known for, seen from far away
fn landmark(kind, x, z) {
    let c = "cream"; let round = |r, y, h, col| solid_can(#{ x: x, y: y, z: z, w: r, h: h, round: 0.08, color: col });
    switch kind {
        "mill" => { put_can(x, 2.0, z, 2.7, 4.0, c, 0.68); solid_can(#{ x: x, y: 4.5, z: z, w: 2.3, h: 1.2, top: 0.08, color: "paint" }); put_egg(x, 0.8, z + 1.2, 0.8, 1.5, 0.3, "oak2"); put_lamp(x, 2.5, z + 1.06, 0.5, "glowy"); }
        "bakery" => { bl(x, 1.3, z, 3.4, 2.6, 2.6, c); solid_ball(#{ x: x, y: 3.1, z: z, w: 3.9, h: 1.9, d: 2.8, color: "cake2" }); for k in 0..3 { solid_block(#{ x: x - 0.9 + k * 0.9, y: 3.75, z: z + 0.5, w: 0.2, h: 0.3, d: 1.5, turn: 24, tilt: 24, round: 0.08, color: "sack" }); } put_egg(x, 0.7, z + 1.3, 0.9, 1.4, 0.2, "oak2"); for e in [-1.1, 1.1] { solid_block(#{ x: x + e, y: 1.4, z: z + 1.32, w: 0.7, h: 0.7, d: 0.08, round: 0.05, color: "glowy", look: "glow" }); } cn(x + 1.3, 3.9, z - 0.7, 0.5, 1.8, "potc"); }
        "hives" => { for p in [[0, 0, 1.4], [-2.0, 0.9, 0.9], [1.9, 0.8, 1.0]] { for k in 0..5 { let w = (1.7 + sin(k * 0.75 + 0.4) * 0.8) * p[2]; solid_ball(#{ x: x + p[0], y: (0.45 + k * 0.55) * p[2], z: z + p[1], w: w, h: 0.85 * p[2], d: w, color: if k % 2 == 0 { "honeyc" } else { "gold" } }); } put_egg(x + p[0], 0.7 * p[2], z + p[1] + 1.05 * p[2], 0.6 * p[2], 0.7 * p[2], 0.25, "dark"); } }
        "dairy" => { bl(x, 1.2, z, 3.6, 2.4, 2.6, "paint"); for e in [-1, 1] { solid_block(#{ x: x + e * 0.95, y: 3.0, z: z, w: 2.5, h: 0.2, d: 3.0, roll: e * 36, round: 0.05, color: c }); } solid_can(#{ x: x, y: 1.9, z: z + 1.36, w: 1.5, h: 0.22, tilt: 90, color: "cheesec" }); for k in 0..4 { put_egg(x - 0.4 + (k % 2) * 0.7, 1.6 + (k / 2) * 0.6, z + 1.47, 0.25, 0.25, "#d99a22"); } cn(x + 2.5, 1.7, z, 1.5, 3.4, "light"); put_egg(x + 2.5, 3.4, z, 1.5, 1.2, "paint2"); }
        "kiln" => { for k in 0..4 { solid_can(#{ x: x, y: 0.5 + k * 0.85, z: z, w: 3.2 - k * 0.55, h: 0.9, round: 0.12, color: "potc", look: "stone" }); } cn(x, 4.1, z, 1.0, 1.4, "potc"); put_egg(x, 0.7, z + 1.5, 1.1, 1.4, 0.5, "dark"); put_lamp(x, 0.5, z + 1.62, 0.7, "fire"); for e in [-2.1, 2.1] { put_egg(x + e, 0.75, z + 0.7, 1.1, 1.4, 1.1, "pot2"); cn(x + e, 1.6, z + 0.7, 0.8, 0.3, "pot2"); } }
        "sawmill" => { put_wood(x, 1.2, z, 3.4, 2.4, 2.2, "oak"); for e in [-1, 1] { solid_block(#{ x: x + e * 0.9, y: 2.9, z: z, w: 2.3, h: 0.18, d: 2.7, roll: e * 34, color: "leafy" }); } solid_can(#{ x: x, y: 1.4, z: z + 1.25, w: 1.7, h: 0.1, tilt: 90, color: "metal" }); for k in 0..10 { let b = k * 0.628; solid_block(#{ x: x + sin(b) * 0.88, y: 1.4 + cos(b) * 0.88, z: z + 1.25, w: 0.26, h: 0.26, d: 0.08, roll: b * 57.3 + 45, color: "metal" }); } for k in 0..5 { log3(x + 2.6 + (k % 3) * 0.6 - (k / 3) * 0.9, 0.35 + (k / 3) * 0.5, z + 0.4, 0.55, 2.4, "logc"); } }
        "sheep" | "sheep hills" => { bl(x, 1.1, z, 2.6, 2.2, 2.2, c); solid_can(#{ x: x, y: 2.9, z: z, w: 3.6, h: 1.5, top: 0.06, color: "paint2" }); for k in 0..5 { let px = x + [-2.4, 2.2, -1.5, 2.9, -3.2][k]; let pz = z + [0.6, 0.9, 1.9, -0.2, 1.7][k]; put_egg(px, 0.6, pz, 0.8, 0.7, 1.0, "woolc"); put_egg(px, 0.75, pz + 0.5, 0.4, 0.4, 0.36, "dark"); for m in [-0.2, 0.2] { bl(px + m, 0.2, pz, 0.1, 0.4, 0.5, "dark"); } } }
        "mine" => { put_rock(x, 1.5, z - 0.6, 5.0, 3.0, 3.0, "#8286a6", 5); put_rock(x + 0.3, 3.2, z - 0.8, 3.2, 1.8, 2.2, "#9a9ab8", 20); put_egg(x, 0.8, z + 0.95, 1.7, 2.0, 0.4, "dark"); for e in [-0.95, 0.95] { put_wood(x + e, 1.0, z + 1.15, 0.24, 2.0, 0.24, "oak"); } put_wood(x, 2.05, z + 1.15, 2.4, 0.26, 0.28, "oak"); put_lamp(x, 1.7, z + 1.2, 0.3, "glowy"); put_wood(x + 1.9, 0.6, z + 1.7, 0.9, 0.6, 1.1, "oak2"); for k in 0..5 { solid_block(#{ x: x + 1.9 + sin(k * 1.3) * 0.25, y: 1.0, z: z + 1.7 + cos(k * 1.3) * 0.3, w: 0.4, h: 0.35, d: 0.4, turn: k * 40, color: "coalc" }); } }
        "loom" => { bl(x, 1.4, z, 3.0, 2.8, 2.2, c); solid_can(#{ x: x, y: 3.6, z: z, w: 4.0, h: 1.7, top: 0.05, color: "berry2" }); for e in [-2.3, 2.3] { solid_can(#{ x: x + e, y: 1.5, z: z + 0.6, w: 0.14, h: 3.0, color: "oak2" }); } for k in 0..5 { solid_block(#{ x: x - 1.8 + k * 0.9, y: 2.2 - abs(k - 2) * 0.05, z: z + 1.3, w: 0.8, h: 1.5, d: 0.05, round: 0.02, color: ["rose", "clothc", "cloth2", "teac", "paint"][k] }); } }
        "tea garden" => { solid_ball(#{ x: x, y: 1.5, z: z, w: 3.4, h: 2.9, d: 3.2, color: "teac" }); cn(x, 2.95, z, 1.5, 0.24, "gold"); put_egg(x, 3.25, z, 0.5, 0.5, "gold"); solid_can(#{ x: x + 2.0, y: 2.0, z: z, w: 0.55, h: 1.9, roll: 42, top: 0.7, color: "teac" }); for k in 0..6 { let b = k * 0.52 - 1.3; put_egg(x - 1.7 - cos(b) * 0.6, 1.7 + sin(b) * 0.9, z, 0.36, 0.36, "gold"); } put_egg(x, 0.7, z + 1.5, 0.8, 1.3, 0.3, "oak2"); for e in [-0.9, 0.9] { put_lamp(x + e, 1.6, z + 1.4, 0.4, "glowy"); } }
        "lamp works" => { round.call(2.4, 1.5, 3.0, c); round.call(2.9, 3.05, 0.2, "iron"); solid_ball(#{ x: x, y: 4.0, z: z, w: 1.9, h: 1.9, d: 1.9, color: "glowy", look: "glow" }); for k in 0..6 { let b = k * 1.047; bl(x + sin(b) * 1.0, 4.0, z + cos(b) * 1.0, 0.1, 1.8, 0.1, "iron"); } solid_can(#{ x: x, y: 5.3, z: z, w: 2.6, h: 0.9, top: 0.08, color: "iron" }); put_egg(x, 0.7, z + 1.15, 0.8, 1.3, 0.24, "oak2"); }
        "berry fields" => { for k in 0..9 { let px = x + (k % 3 - 1) * 1.7; let pz = z + (k / 3 - 1) * 1.5; put_egg(px, 0.5, pz, 1.4, 1.2, "leafy"); for m in 0..5 { put_egg(px + sin(m * 1.3) * 0.5, 0.7 + (m % 2) * 0.2, pz + cos(m * 1.3) * 0.5, 0.24, 0.24, if k % 2 == 0 { "berry" } else { "berry2" }); } } }
        "ice cave" => { put_rock(x, 1.4, z - 0.5, 4.6, 2.8, 3.0, "#a9b7d8", 8); put_egg(x, 0.8, z + 1.0, 1.8, 2.0, 0.4, "#2a5a9a"); for k in 0..7 { solid_can(#{ x: x - 1.8 + k * 0.6, y: 2.9 + (k % 2) * 0.5, z: z + 0.4, w: 0.5, h: 1.5 + (k % 3) * 0.5, top: 0.05, color: "ice" }); } for e in [-1.6, 1.7] { solid_block(#{ x: x + e, y: 0.5, z: z + 1.7, w: 0.9, h: 0.9, d: 0.9, turn: e * 12, round: 0.06, color: "ice" }); } }
        "farm" => { bl(x, 1.2, z, 3.2, 2.4, 2.4, "paint"); for e in [-1, 1] { solid_block(#{ x: x + e * 0.85, y: 3.0, z: z, w: 2.3, h: 0.2, d: 2.8, roll: e * 42, color: c }); } solid_block(#{ x: x, y: 0.9, z: z + 1.24, w: 1.4, h: 1.7, d: 0.1, color: c }); for k in 0..4 { let px = x + [-2.3, 2.2, -1.7, 2.8][k]; let pz = z + 1.6 - (k % 2) * 0.5; put_egg(px, 0.4, pz, 0.45, 0.45, 0.6, "light"); put_egg(px, 0.75, pz + 0.2, 0.28, 0.3, "light"); put_egg(px, 0.93, pz + 0.18, 0.12, 0.14, "paint"); } }
        "toy workshop" => { for k in 0..3 { solid_block(#{ x: x + (k % 2) * 0.3, y: 0.85 + k * 1.6, z: z, w: 2.7 - k * 0.5, h: 1.6, d: 2.3 - k * 0.4, turn: k * 9 - 8, round: 0.12, color: ["toy1", "toy2", "toy3"][k] }); } solid_star(#{ x: x, y: 5.6, z: z, w: 1.5, h: 1.5, d: 0.3, color: "gold" }); put_egg(x, 0.7, z + 1.15, 0.8, 1.3, 0.3, "oak2"); put_egg(x + 2.2, 0.7, z + 1.0, 1.4, 1.4, "rose"); }
        "forge" => { solid_block(#{ x: x, y: 1.3, z: z, w: 3.4, h: 2.6, d: 2.4, round: 0.1, color: "#7d7896", look: "stone" }); put_can(x - 0.9, 3.7, z - 0.3, 1.0, 2.6, "#7d7896", 0.75); put_egg(x + 0.3, 0.8, z + 1.2, 1.4, 1.6, 0.4, "dark"); put_lamp(x + 0.3, 0.6, z + 1.32, 0.8, "fire"); solid_can(#{ x: x + 0.9, y: 3.2, z: z + 0.3, w: 1.5, h: 1.2, top: 0.5, color: "bellc" }); cn(x + 0.9, 2.65, z + 0.3, 1.7, 0.2, "bellc"); }
        _ => { for p in [[0, 0, 1.0, "paint"], [-2.5, 0.8, 0.7, "paint2"], [2.5, 0.8, 0.7, "honeyc"]] { let px = x + p[0]; let pz = z + p[1]; let q = p[2]; for k in 0..10 { let b = k * 0.628; solid_block(#{ x: px + sin(b) * 1.4 * q, y: 1.1 * q, z: pz + cos(b) * 1.4 * q, w: 0.95 * q, h: 2.2 * q, d: 0.1, turn: k * 36, color: if k % 2 == 0 { p[3] } else { "light" } }); } solid_can(#{ x: px, y: 3.1 * q, z: pz, w: 3.8 * q, h: 1.9 * q, top: 0.03, color: p[3] }); solid_can(#{ x: px, y: 4.4 * q, z: pz, w: 0.08, h: 0.9, color: "oak2" }); solid_block(#{ x: px + 0.35, y: 4.6 * q, z: pz, w: 0.7, h: 0.4, d: 0.04, color: "gold" }); } }
    }
}

/* ---- The sky and the weather ---- */

fn light_up(near, far) {
    let k = this.look_now(); let d = this.day - this.day.floor(); let s = this.season();
    // Each day goes from morning gold to evening rose. Nobody travels in the dark
    let warm = max(cos(d * tau()), 0.0); let top = k.sky[0]; let low = k.sky[1];
    if this.is_wet(this.day) { top = mix(top, "#7f8ba6", 0.6); low = mix(low, "#b9c3d4", 0.6); }
    if s == 3 { top = mix(top, "#8fa6cf", 0.35); low = mix(low, "#eef4ff", 0.4); }
    top = mix(top, if d > 0.5 { "#6a58b8" } else { "#6f8fe0" }, warm * 0.5); low = mix(low, "#ffc49a", warm * 0.55);
    sky(top, low); haze(mix(low, k.ground[s], 0.18), near, far);
    sunlight(-0.62 + d * 1.1, 0.95 - warm * 0.35, 0.5, if this.is_wet(this.day) { 0.72 } else { 1.0 });
}
fn draw_land(x, z, reach) {
    solid_model(this.ground_model(), #{ x: 0, y: 0, z: 0 });
    if this.l.river != () { solid_block(#{ x: 0, y: -0.75, z: this.l.river, w: 170, h: 0.9, d: 5.8, color: "water", look: "water", flow: this.time * 0.25 }); }
    let cx = (x / 18.0).floor().to_int(); let cz = (z / 18.0).floor().to_int();
    for a in cx - reach..cx + reach + 1 { for b in cz - reach..cz + reach + 1 { if a >= -3 && a < 3 && b >= -3 && b < 3 { solid_model(this.chunk_model(a, b, reach > 2), #{ x: 0, y: 0, z: 0 }); } } }
    for i in 0..this.towns.len() {
        let t = this.towns[i]; if reach < 3 && distance(t.x, t.z, x, z) > 34.0 { continue; }
        solid_model(this.town_model(i), #{ x: 0, y: 0, z: 0 });
        if t.look == "mill" { let ways = this.free_ways(i); let a = 3.5; let near = 9.0; for w in ways { if abs(w - 3.5) < near { near = abs(w - 3.5); a = w; } } let mx = t.x + sin(a) * 5.6; let mz = t.z + cos(a) * 5.4 + 1.25; for k in 0..4 { let q = k * 1.5708 + this.time * 0.7; solid_block(#{ x: mx + sin(q) * 1.25, y: 3.9 + cos(q) * 1.25, z: mz, w: 0.6, h: 2.2, d: 0.08, roll: q * 57.29578, round: 0.03, color: if k % 2 == 0 { "light" } else { "sack" } }); } put_egg(mx, 3.9, mz + 0.05, 0.4, 0.4, "gold"); }
    }
}
fn draw_weather() {
    let s = this.season();
    if s == 3 && this.l.look != "dunes" { for k in 0..26 { let t = (this.time * (0.12 + luck(k) * 0.08) + luck(k * 3)) % 1.0; let x = luck(k * 7 + 1) + wave(0.7, k) * 0.03; let q = 0.008 + luck(k + 5) * 0.012; plain_oval(x, t * 1.7 - 0.05, q, q, "#ffffffd0"); } }
    else if this.is_wet(this.day) { for k in 0..26 { let t = (this.time * 1.5 + luck(k * 3)) % 1.0; let x = (luck(k * 7 + 1) * 1.2 - t * 0.12) % 1.0; line(x, t * 1.6, x - 0.012, t * 1.6 + 0.06, 0.0035, "#dff0ff80"); } }
    else if s == 2 && this.l.look != "dunes" { for k in 0..7 { let t = (this.time * 0.09 + luck(k * 3)) % 1.0; plain_sign("leaf", luck(k * 7 + 1) + sin(t * 9.0 + k) * 0.06, t * 1.7 - 0.05, 0.026, 0.026, ["fire", "gold", "paint"][k % 3], t * 500.0); } }
}
fn draw_slips() {
    for p in this.slip {
        let t = p.t; let y = max(p.y + 1.2 * t - 6.0 * t * t, 0.35);
        goods_model(p.g);
        solid_model("good " + p.g, #{ x: p.x + p.sx * min(t, 0.8), y: y, z: p.z + p.sz * min(t, 0.8), turn: t * 260.0, tilt: min(t, 0.8) * 220.0, size: if t > 1.2 { max((1.6 - t) / 0.4, 0.01) } else { 1.0 } });
    }
}

/* ---- Pictures of goods, in a box from its top left ---- */

fn draw_good(g, x, y, s) {
    let o = |a, b, w, h, c| oval(x + a * s, y + b * s, w * s, h * s, c);
    let r = |a, b, w, h, q, c| rect(x + a * s, y + b * s, w * s, h * s, q * s, c);
    switch g {
        "flour" => { r.call(0.12, 0.2, 0.76, 0.74, 0.22, "sack"); r.call(0.3, 0.05, 0.4, 0.2, 0.08, "sack"); r.call(0.26, 0.2, 0.48, 0.07, 0.03, "logc"); r.call(0.12, 0.48, 0.76, 0.2, 0.02, "paint2"); }
        "eggs" => { o.call(0.08, 0.2, 0.34, 0.46, "eggc"); o.call(0.33, 0.12, 0.34, 0.5, "#e9b98a"); o.call(0.58, 0.2, 0.34, 0.46, "eggc"); r.call(0.04, 0.52, 0.92, 0.34, 0.1, "straw"); r.call(0.04, 0.62, 0.92, 0.06, 0.02, "#b98f34"); }
        "honey" => { r.call(0.16, 0.26, 0.68, 0.66, 0.2, "honeyc"); r.call(0.2, 0.08, 0.6, 0.2, 0.07, "paint"); r.call(0.24, 0.46, 0.52, 0.26, 0.06, "cream"); }
        "berries" => { for p in [[0.18, 0.18], [0.42, 0.1], [0.58, 0.24], [0.3, 0.3]] { o.call(p[0], p[1], 0.3, 0.3, if p[0] == 0.42 { "berry2" } else { "berry" }); } r.call(0.1, 0.48, 0.8, 0.42, 0.14, "logc"); r.call(0.06, 0.44, 0.88, 0.12, 0.05, "log2"); }
        "cheese" => { o.call(0.06, 0.16, 0.88, 0.74, "cheesec"); o.call(0.24, 0.3, 0.2, 0.18, "#d99a22"); o.call(0.56, 0.48, 0.24, 0.2, "#d99a22"); o.call(0.32, 0.62, 0.15, 0.13, "#d99a22"); }
        "wool" => { for p in [[0.06, 0.34], [0.46, 0.32], [0.26, 0.12], [0.26, 0.5]] { o.call(p[0], p[1], 0.48, 0.44, "#f6e6da"); } r.call(0.45, 0.13, 0.1, 0.8, 0.03, "rose"); }
        "pots" => { o.call(0.16, 0.32, 0.68, 0.62, "potc"); r.call(0.34, 0.1, 0.32, 0.34, 0.04, "potc"); r.call(0.25, 0.04, 0.5, 0.12, 0.05, "potc"); r.call(0.18, 0.54, 0.64, 0.12, 0.04, "pot2"); }
        "cake" => { r.call(0.08, 0.42, 0.84, 0.46, 0.1, "cake2"); r.call(0.08, 0.32, 0.84, 0.26, 0.1, "cakec"); o.call(0.16, 0.16, 0.2, 0.2, "berry"); o.call(0.4, 0.12, 0.2, 0.2, "berry"); o.call(0.64, 0.16, 0.2, 0.2, "berry"); }
        "logs" => { for p in [[0.04, 0.44], [0.5, 0.44], [0.27, 0.08]] { o.call(p[0], p[1], 0.46, 0.46, "logc"); o.call(p[0] + 0.08, p[1] + 0.08, 0.3, 0.3, "log2"); } }
        "coal" => { for p in [[0.06, 0.42], [0.46, 0.4], [0.26, 0.12]] { rect(x + p[0] * s, y + p[1] * s, 0.46 * s, 0.44 * s, 0.13 * s, "coalc", p[0] * 70.0 + 12.0); } }
        "cloth" => { r.call(0.1, 0.16, 0.8, 0.26, 0.1, "clothc"); r.call(0.1, 0.4, 0.8, 0.26, 0.1, "rose"); r.call(0.1, 0.64, 0.8, 0.26, 0.1, "cloth2"); }
        "tea" => { r.call(0.16, 0.26, 0.68, 0.66, 0.1, "teac"); r.call(0.12, 0.12, 0.76, 0.2, 0.06, "gold"); sign("leaf", x + 0.3 * s, y + 0.4 * s, 0.4 * s, 0.4 * s, "#c9f0a8", 20); }
        "lamp" => { r.call(0.3, 0.06, 0.4, 0.16, 0.06, "iron"); o.call(0.18, 0.18, 0.64, 0.62, "glowy"); o.call(0.36, 0.34, 0.28, 0.32, "fire"); r.call(0.28, 0.76, 0.44, 0.16, 0.06, "iron"); }
        "ice" => { r.call(0.12, 0.14, 0.76, 0.74, 0.14, "ice"); r.call(0.22, 0.24, 0.24, 0.12, 0.05, "light"); r.call(0.52, 0.56, 0.24, 0.2, 0.05, "#6fc3f0"); }
        "toys" => { r.call(0.08, 0.5, 0.84, 0.42, 0.08, "toy2"); sign("star", x + 0.52 * s, y + 0.54 * s, 0.32 * s, 0.32 * s, "light"); o.call(0.12, 0.08, 0.46, 0.46, "toy1"); r.call(0.6, 0.24, 0.28, 0.28, 0.05, "toy3"); }
        _ => { o.call(0.24, 0.08, 0.52, 0.5, "bellc"); r.call(0.2, 0.32, 0.6, 0.4, 0.05, "bellc"); r.call(0.08, 0.68, 0.84, 0.14, 0.06, "bellc"); o.call(0.4, 0.78, 0.2, 0.18, "iron"); }
    }
}

/* ---- Over the scene ---- */

fn season_sign(s) { ["flower", "sun", "leaf", "cloud"][s] }
fn season_color(s) { ["rose", "gold", "fire", "#cfe6ff"][s] }
fn draw_top() {
    let w = coins_wide(this.coins, 0.05) + 0.05; rect(0.03, 0.03, w, 0.085, 0.042, paint("shade")); coins_text(this.coins, 0.052, 0.074, 0.05, "light");
    // The day, the season, and what falls from the sky, now and tomorrow
    let s = this.season(); let x = 0.4;
    rect(x, 0.03, 0.34, 0.085, 0.042, paint("shade")); sign(season_sign(s), x + 0.02, 0.045, 0.055, 0.055, season_color(s));
    text_left("Day " + (this.day.floor().to_int() + 1), x + 0.09, 0.074, 0.044, "light");
    let wet = this.is_wet(this.day) && s != 3;
    if wet || (this.is_wet(this.day + 1.0) && s != 3) { sign("drop", x + 0.272, 0.05, 0.045, 0.045, if wet { "#6cc4ff" } else { "#6cc4ff80" }); }
    // Treats for Hodge
    rect(0.77, 0.03, 0.2, 0.085, 0.042, paint("shade")); draw_treat(0.79, 0.043, 0.06); text("" + this.treats, 0.905, 0.074, 0.046, "light");
}
fn draw_treat(x, y, s) { oval(x + s * 0.08, y + s * 0.22, s * 0.62, s * 0.7, "berry2"); oval(x + s * 0.36, y + s * 0.3, s * 0.56, s * 0.62, "#a45be0"); sign("leaf", x + s * 0.4, y, s * 0.4, s * 0.36, "leafy", 25); }
fn draw_goal() {
    rect(0.03, 0.13, 0.94, 0.09, 0.044, paint("shade"));
    let q = this.first_goal();
    if q < 0 { sign("star", 0.05, 0.142, 0.064, 0.064, "gold"); text_left("Every goal is reached", 0.13, 0.177, 0.043, "light"); sign("arrow", 0.89, 0.15, 0.05, 0.05, "light"); return; }
    let g = this.l.goals[q]; let says = goal_says(g, this.towns); let n = this.goal_now(q) + "/" + g.n;
    if g.k == "bring" { rect(0.045, 0.138, 0.074, 0.074, 0.022, "tile"); draw_good(g.g, 0.052, 0.145, 0.06); } else { sign(switch g.k { "heart" => "heart", "coins" => "star", _ => "leaf" }, 0.05, 0.142, 0.064, 0.064, if g.k == "heart" { "rose" } else { "gold" }); }
    text_left(says, 0.135, 0.177, fits(says, 0.62, 0.043), "light"); text_right(n, 0.94, 0.177, 0.043, "gold");
}
fn hearts_row(n, x, y, s) { for k in 0..5 { sign("heart", x + k * s * 1.08, y, s, s, if k < n { "rose" } else { "#2b234028" }); } }

fn look_town() {
    let t = this.towns[this.here]; let more = (this.wide() - 5) * 0.55 + (this.high() - 3) * 0.25;
    camera(t.x + 0.2, 4.6 + more * 0.3, t.z + 11.2 + more, t.x + 0.2, -0.05 - more * 0.12, t.z - 0.6, 31);
}
fn cart_off() { -1.05 }
fn look_book() { camera(this.cam[0], 66.0, this.cam[1] + 37.0, this.cam[0], 0.0, this.cam[1] + 5.0, 43); }

// Folks of the town, each busy with something
fn draw_folk(i, talks) {
    let t = this.towns[i]; let who = content("traders")[t.who];
    if !talks { solid_goo(#{ name: "keeper", x: t.x - 2.6, y: 0.5, z: t.z - 2.9, size: 1.15, color: who.color, eyes: who.eyes ?? "round", wears: who.wears, turn: 10, mood: if t.hearts > 2 { "joy" } else { "happy" } }); }
    for k in 0..5 {
        let a = [2.7, 3.6, 4.4, 2.1, 5.0][k]; let far = 4.0 + (k % 2) * 0.5; let hop = abs(wave(2.4 + k * 0.3, k * 2)) * if k % 3 == 1 { 0.18 } else { 0.03 };
        let stroll = wave(0.25, k * 3) * 0.7;
        solid_goo(#{ name: "folk" + k, x: t.x + sin(a) * far + stroll, y: 0.15 + hop, z: t.z + cos(a) * far * 0.85, size: 0.6 + luck(i * 7 + k) * 0.25, color: ["#ff8fb0", "#7ccf6a", "#ffc24a", "#8fa8ff", "#5fd0c4", "#c78af0"][(k + i) % 6], turn: wave(0.3, k) * 60.0, mood: if k % 3 == 1 { "joy" } else { "happy" }, eyes: ["round", "one", "slits"][(k + i) % 3] });
    }
}
fn draw_town() {
    this.look_town(); this.light_up(24.0, 62.0);
    let t = this.towns[this.here];
    this.draw_land(t.x, t.z - 8.0, 1);
    this.draw_folk(this.here, false);
    // What's being carried is drawn where the finger is, over a shadow of where it will land
    let d = drag(); let skip = -1; let b = this.cart_box(); let ghost = ();
    if d != () && this.sheet == "" {
        if d.id.starts_with("sq") { let q = square_of(d.id); let i = this.piece_at(q[0], q[1]); if i >= 0 { skip = i; let p = this.load[i]; ghost = #{ g: p.g, c: p.c, t: p.t, cx: q[0] - p.x, sx: b[0] + (q[0] + 0.5) * b[2] + d.dx, sy: b[1] - (q[1] + 0.5) * b[3] + d.dy, cy: q[1] - p.y }; } }
        else if d.id.starts_with("make ") { let g = d.id.sub_string(5); let c = turned(good_of(g).shape, 0); let k = t.makes.index_of(g); let q = make_tile(k); ghost = #{ g: g, c: c, t: 0, cx: (size_of(c)[0] - 1) / 2, cy: 0, sx: q[0] + q[2] / 2.0 + d.dx, sy: q[1] + q[3] / 2.0 + d.dy }; }
    }
    this.draw_rig(t.x + cart_off(), 0.15, t.z, 90.0, 0.0, false, skip);
    let left = t.x + cart_off() - this.wide() * 0.31;
    let ghosts = [];
    if ghost != () {
        let x = ((ghost.sx - b[0]) / b[2]).floor().to_int(); let s = size_of(ghost.c); let lift = (b[1] - ghost.sy) / b[3];
        if x >= 0 && x < this.wide() && lift > -0.6 && lift < this.high() + 1.0 {
            x = limit(x - ghost.cx, 0, this.wide() - s[0]); let rest = this.load; if skip >= 0 { rest.remove(skip); }
            let y = rest_at(rest, ghost.c, x, this.wide(), this.high());
            if y >= 0 { ghosts.push([ghost.c, x, y]); }
        }
        goods_model(ghost.g);
        solid_model("good " + ghost.g, #{ x: left + ((ghost.sx - b[0]) / b[2] - 0.5 - ghost.cx + s[0] / 2.0) * 0.62, y: 1.15 + (lift - 0.5 - ghost.cy + s[1] / 2.0) * 0.62, z: t.z + 1.1, turn: 90, tilt: ghost.t * -90 });
    } else if this.pick != () && this.pick.from == "shop" && this.sheet == "" {
        // Everywhere it could go shows as soft light
        let c = turned(good_of(this.pick.g).shape, this.turn); let x = this.any_place(this.pick.g, this.turn);
        if x >= 0 { ghosts.push([c, x, rest_at(this.load, c, x, this.wide(), this.high())]); }
    }
    for q in ghosts { for e in q[0] { solid_block(#{ x: left + (q[1] + e[0] + 0.5) * 0.62, y: 1.15 + (q[2] + e[1] + 0.5) * 0.62, z: t.z, w: 0.6, h: 0.6, d: 0.9, round: 0.06, color: fade("light", 0.42 + wave(3.0, 0) * 0.12) }); } }
    this.draw_weather();
}
fn draw_mark(kind, x, y, s) {
    oval(x - s / 2.0, y - s / 2.0, s, s, "light"); oval(x - s * 0.43, y - s * 0.43, s * 0.86, s * 0.86, "bad");
    switch kind { "crush" => sign("bolt", x - s * 0.27, y - s * 0.3, s * 0.54, s * 0.6, "light"), "eat" => { rect(x - s * 0.26, y - s * 0.12, s * 0.52, s * 0.26, s * 0.12, "light"); for k in 0..3 { plain_rect(x - s * 0.15 + k * s * 0.11, y - s * 0.12, s * 0.07, s * 0.12, "bad"); } }, "wet" => sign("drop", x - s * 0.24, y - s * 0.3, s * 0.48, s * 0.58, "light"), _ => sign("arrow", x - s * 0.28, y - s * 0.28, s * 0.56, s * 0.56, "light", 90) }
}
fn price_words(p, x, y, size, color) { oval(x, y - size * 0.46, size * 0.9, size * 0.9, "gold"); text_left("" + p, x + size * 1.05, y + 0.001, size, color); }
fn price_arrow(m, x, y, s) { if m > 1.32 { sign("arrow", x, y, s, s, "good", -90); } else if m < 0.95 { sign("arrow", x, y, s, s, "bad", 90); } }

fn draw_town_ui() {
    this.draw_top(); this.draw_goal();
    let t = this.towns[this.here]; let who = content("traders")[t.who]; let b = this.cart_box();
    // What would go wrong, on each thing it would go wrong with
    if drag() == () { for i in 0..this.load.len() { if this.marks[i] != "" { let m = goods_middle(this.load[i]); draw_mark(this.marks[i], b[0] + m[1 - 1] / 0.62 * b[2], b[1] - m[1] / 0.62 * b[3], 0.062 + wave(3.0, i) * 0.003); } } }
    if this.pick != () && this.pick.from == "cart" { let p = this.load[this.pick.i]; let s = size_of(p.c); frame(b[0] + p.x * b[2], b[1] - (p.y + s[1]) * b[3], s[0] * b[2], s[1] * b[3], 0.02, 0.008, "gold"); }
    rect(0.0, 0.985, 1.0, 0.65, 0.06, paint("panel"));
    goo(#{ name: "face", x: 0.03, y: 0.99, size: 0.1, color: who.color, eyes: who.eyes ?? "round", mood: "happy" });
    text_left(t.name, 0.15, 1.04, fits(t.name, 0.44, 0.056), "ink"); hearts_row(t.hearts, 0.7, 1.013, 0.05);
    if this.sheet == "board" { this.draw_board(); return; }
    if this.sheet == "parts" { this.draw_parts(); return; }
    if this.pick != () { this.draw_pick(); return; }
    text_left("For sale", 0.035, 1.152, 0.043, "soft"); sign("arrow", 0.16, 1.18, 0.05, 0.05, "soft", -90);
    for k in 0..t.makes.len() {
        let g = t.makes[k]; let q = make_tile(k); let a = this.tag_here(g); let d = drag(); if d != () && d.id == "make " + g { continue; }
        rect(q[0], q[1], q[2], q[3], 0.032, if a.left > 0 { "warm" } else { "tile" }); draw_good(g, q[0] + 0.014, q[1] + 0.02, 0.094);
        text_left(good_of(g).name, q[0] + 0.122, q[1] + 0.043, 0.043, "ink");
        if a.left > 0 { price_words(a.price, q[0] + 0.122, q[1] + 0.096, 0.047, "ink"); if a.left < 90 { text_right("" + a.left + " left", q[0] + q[2] - 0.014, q[1] + 0.097, 0.032, "soft"); } else { price_arrow_buy(a.m, q[0] + q[2] - 0.055, q[1] + 0.074, 0.042); } } else { text_left("None yet", q[0] + 0.122, q[1] + 0.096, 0.038, "soft"); }
    }
    text_left("Wanted", 0.035, 1.268, 0.038, "soft");
    for k in 0..t.wants.len() {
        let g = t.wants[k]; let q = want_tile(k, t.wants.len()); let a = this.tag_here(g); let have = this.count_of(g);
        rect(q[0], q[1], q[2], q[3], 0.03, if have > 0 { "#cfeed6" } else { "tile" }); draw_good(g, q[0] + q[2] / 2.0 - 0.045, q[1] + 0.01, 0.088);
        price_words(a.price, q[0] + q[2] / 2.0 - 0.055, q[1] + 0.124, 0.04, "ink"); price_arrow(a.m, q[0] + q[2] - 0.045, q[1] + 0.006, 0.036);
        if have > 0 { oval(q[0] - 0.008, q[1] - 0.012, 0.048, 0.048, "good"); text("" + have, q[0] + 0.016, q[1] + 0.013, 0.034, "light"); }
    }
    for s in this.spots() {
        if s.id == "board" { rect(s.x, s.y, s.w, s.h, 0.04, "blue"); rect(s.x + 0.055, s.y + 0.028, 0.09, 0.062, 0.01, "light"); line(s.x + 0.06, s.y + 0.034, s.x + 0.1, s.y + 0.064, 0.005, "off"); line(s.x + 0.14, s.y + 0.034, s.x + 0.1, s.y + 0.064, 0.005, "off"); let n = t.jobs.len(); if n > 0 { oval(s.x + 0.15, s.y - 0.012, 0.05, 0.05, "bad"); text("" + n, s.x + 0.175, s.y + 0.014, 0.035, "light"); } }
        if s.id == "parts" { rect(s.x, s.y, s.w, s.h, 0.04, "blue"); let c = s.x + s.w / 2.0; ring(c - 0.038, s.y + 0.02, 0.076, 0.076, 0.013, "light"); plain_rect(c - 0.003, s.y + 0.024, 0.007, 0.068, "light"); plain_rect(c - 0.034, s.y + 0.054, 0.068, 0.007, "light"); if this.can_improve() { oval(s.x + 0.15, s.y - 0.012, 0.05, 0.05, "good"); plain_rect(s.x + 0.163, s.y + 0.0095, 0.024, 0.006, "light"); plain_rect(s.x + 0.172, s.y + 0.0005, 0.006, 0.024, "light"); } }
        if s.id == "book" { draw_button(s, "Set Off"); }
    }
    if this.land > 1 { }
    else if this.trips == 0 && this.load.len() == 0 && drag() == () { hint("Drag the flour onto the cart", 0.94); }
    else if this.trips == 0 && this.coins < 18 { hint("Now set off for Crumbly", 0.94); }
    else if this.trips == 1 && this.sold_ever == 0 { hint("Drag the flour down to the market", 0.94); }
}
fn price_arrow_buy(m, x, y, s) { if m < 0.68 { sign("arrow", x, y, s, s, "good", 90); } else if m > 0.9 { sign("arrow", x, y, s, s, "bad", -90); } }
fn can_improve() { for k in 0..5 { let p = this.part_price(k); if p != () && p <= this.coins { return true; } } false }

fn draw_pick() {
    let g = this.pick_good(); let shop = this.pick.from == "shop"; let a = this.tag_here(g); let about = good_of(g);
    rect(0.035, 1.09, 0.17, 0.17, 0.04, if shop { "warm" } else { "tile" }); draw_good(g, 0.055, 1.11, 0.13);
    text_left(about.name, 0.23, 1.118, 0.054, "ink");
    let price = if shop { a.price } else { this.worth(this.pick.i) }; price_words(price, 0.23 + about.name.len() * 0.031 + 0.03, 1.12, 0.05, "ink");
    // Why the price is what it is
    let why = if a == () { [["cross", "Nobody here needs it", false]] } else { a.why };
    if !shop { let p = this.load[this.pick.i]; let f = this.fresh(p); if this.marks[this.pick.i] != "" { why.insert(0, ["cross", if this.marks[this.pick.i] == "eat" { "Hodge can reach it there" } else if this.marks[this.pick.i] == "crush" { "Too heavy a thing is on it" } else if this.marks[this.pick.i] == "wet" { "The rain can reach it" } else { "It may fall off on rough ground" }, false]); } else if f < 0.95 { why.insert(0, ["drop", (if g == "ice" { "Melting: worth " } else { "Not so fresh: worth " }) + (f * 100.0).round().to_int() + "%", false]); } }
    for k in 0..min(why.len(), 2) { let w = why[k]; let good = if shop { !w[2] } else { w[2] }; let c = if good { "good" } else { "bad" }; sign(w[0], 0.232, 1.158 + k * 0.05, 0.036, 0.036, c, if w[0] == "arrow" { if w[2] { -90 } else { 90 } } else { 0 }); text_left(w[1], 0.28, 1.177 + k * 0.05, fits(w[1], 0.68, 0.036), c); }
    // From the notebook: who wants it, what they paid, and how old that is
    text_left(if shop { "Wanted in" } else { "Also wanted in" }, 0.04, 1.29, 0.034, "soft");
    let n = 0; let any = false;
    for i in 0..this.towns.len() {
        if i == this.here || !this.towns[i].wants.contains(g) || n > 2 { continue; }
        let x = 0.035 + n * 0.313; let saw = this.seen[i][g]; let name = this.towns[i].name;
        rect(x, 1.315, 0.3, 0.12, 0.03, "tile"); text(name, x + 0.15, 1.346, fits(name, 0.28, 0.034), "ink");
        if saw == () { text("Not seen yet", x + 0.15, 1.4, 0.034, "soft"); } else { price_words(saw[0], x + 0.02, 1.4, 0.043, "ink"); text_right(age_says(this.day - saw[1]), x + 0.285, 1.4, 0.03, "soft"); }
        n += 1; any = true;
    }
    if !any { text_left("Nobody else on this map", 0.24, 1.29, 0.034, "soft"); }
    for s in this.spots() {
        if s.id == "back" { draw_button(s, "Back", paint("off"), true); }
        if s.id == "turn" { rect(s.x, s.y, s.w, s.h, 0.045, "blue"); ring(s.x + 0.065, s.y + 0.02, 0.07, 0.07, 0.012, "light"); sign("arrow", s.x + 0.112, s.y + 0.03, 0.04, 0.04, "light", 90); }
        if s.id == "haggle" { draw_button(s, "Haggle", "#8a4fd8", true); }
        if s.id == "deal" { draw_button(s, if shop { "Buy" } else { "Sell" }, "good", if shop { a.left > 0 && a.price <= this.coins } else { true }); }
    }
    if shop && this.trips < 2 { hint("Tap the cart to put it there", 0.94); }
}
fn age_says(d) { if d < 1.0 { "today" } else if d < 2.0 { "a day old" } else { counted(d.to_int(), "day") + " old" } }

fn draw_board() {
    let t = this.towns[this.here];
    if t.jobs.len() == 0 { text("Nothing on the board. Look again in a few days", 0.5, 1.16, 0.038, "soft"); }
    for k in 0..t.jobs.len() {
        let j = t.jobs[k]; let y = 1.1 + k * 0.155; let name = this.towns[j.to].name;
        rect(0.05, y, 0.9, 0.14, 0.035, "warm");
        if j.kind == "letter" { rect(0.08, y + 0.035, 0.11, 0.075, 0.012, "light"); line(0.086, y + 0.042, 0.135, y + 0.078, 0.005, "off"); line(0.184, y + 0.042, 0.135, y + 0.078, 0.005, "off"); oval(0.122, y + 0.066, 0.026, 0.026, "paint"); }
        else { let who = content("people")[j.who]; goo(#{ name: "job" + k, x: 0.075, y: y + 0.012, size: 0.115, color: who.color, eyes: who.eyes ?? "round", mood: "happy" }); }
        text_left(if j.kind == "letter" { "A letter for " + name } else { "A lift to " + name }, 0.215, y + 0.048, fits("A letter for " + name, 0.5, 0.042), "ink");
        text_left(if j.kind == "letter" { "Costs nothing to carry" } else { "Pays best by day " + (j.by.floor().to_int() + 1) }, 0.215, y + 0.099, 0.034, "soft");
        price_words(j.pay, 0.8, y + 0.07, 0.052, "ink");
    }
    if this.bag.len() > 0 { let x = 0.05; text_left("With you:", x, 1.427, 0.034, "soft"); x += 0.17; for j in this.bag { let name = this.towns[j.to].name; let w = name.len() * 0.0165 + 0.03; if x + w < 0.96 { rect(x, 1.406, w, 0.042, 0.02, "tile2"); text(name, x + w / 2.0, 1.428, 0.03, "ink"); x += w + 0.01; } } }
    draw_button(#{ x: 0.05, y: 1.462, w: 0.42, h: 0.108 }, "Back", paint("off"), true); draw_button(#{ x: 0.53, y: 1.462, w: 0.42, h: 0.108 }, "Rest a Night", "blue", true);
}
fn draw_parts() {
    let items = this.part_items(); draw_shop(items, this.coins, 1.12, 0.3);
    let at = shop_spots(items, 1.12, 0.3);
    for k in 0..5 {
        let x = at[k].x + at[k].w / 2.0 - 0.05; let y = 1.137; let s = 0.1;
        switch k {
            0 => { rect(x - 0.012, y + 0.034, 0.124, 0.032, 0.008, "oak"); rect(x - 0.012, y + 0.034, 0.124, 0.009, 0.003, "log2"); for e in [0.012, 0.064] { oval(x + e, y + 0.058, 0.032, 0.032, "gold"); } }
            1 => { for e in [0.01, 0.045, 0.08] { rect(x + e, y + 0.004, 0.014, 0.092, 0.004, "oak"); } for e in [0.016, 0.048] { rect(x, y + e, 0.104, 0.018, 0.005, "paint"); } }
            2 => { for e in 0..5 { ring(x + 0.02, y + 0.008 + e * 0.016, 0.06, 0.024, 0.006, "metal"); } }
            3 => { ring(x + 0.004, y, 0.092, 0.092, 0.014, "metal"); for e in 0..2 { rect(x + 0.045, y + 0.012, 0.01, 0.07, 0.003, "paint", e * 90); } oval(x + 0.036, y + 0.032, 0.028, 0.028, "gold"); }
            _ => { for e in 0..5 { rect(x - 0.002 + e * 0.021, y + 0.014, 0.021, 0.04, 0.004, if e % 2 == 0 { "paint2" } else { "light" }); } rect(x + 0.002, y + 0.05, 0.007, 0.046, 0.002, "oak"); rect(x + 0.092, y + 0.05, 0.007, 0.046, 0.002, "oak"); }
        }
    }
    draw_button(#{ x: 0.3, y: 1.462, w: 0.4, h: 0.108 }, "Close", paint("off"), true);
}

fn draw_goals() {
    rect(0.05, 0.36, 0.9, 1.18, 0.07, paint("shade")); rect(0.07, 0.38, 0.86, 1.14, 0.055, paint("panel"));
    let l = this.l; text(l.name, 0.5, 0.46, fits(l.name, 0.76, 0.07), "ink");
    for q in 0..this.goals.len() {
        let g = l.goals[q]; let y = 0.53 + q * 0.13; let got = this.goal_now(q) >= g.n; let says = goal_says(g, this.towns);
        rect(0.1, y, 0.8, 0.115, 0.03, if got { "#cfeed6" } else { "tile" });
        if g.k == "bring" { draw_good(g.g, 0.118, y + 0.02, 0.076); } else { sign(switch g.k { "heart" => "heart", "coins" => "star", "riders" => "sun", _ => "leaf" }, 0.12, y + 0.022, 0.07, 0.07, if g.k == "heart" { "rose" } else { "gold" }); }
        text_left(says, 0.215, y + 0.06, fits(says, 0.5, 0.04), "ink");
        if got { sign("check", 0.82, y + 0.028, 0.06, 0.06, "good"); } else { text_right(this.goal_now(q) + "/" + g.n, 0.88, y + 0.06, 0.04, "soft"); }
    }
    let y = 1.085;
    for k in 0..2 { for m in 0..3 { sign("star", 0.13 + m * 0.052, y + k * 0.058, 0.048, 0.048, if m < 3 - k { "gold" } else { "#2b234022" }); } text_left("by the end of day " + l.stars[k], 0.31, y + 0.026 + k * 0.058, 0.04, "soft"); }
    // What's coming, as the towns tell it
    let news = this.next_fair(); text_box(news, 0.1, 1.215, 0.8, 0.13, 0.04, "ink");
    draw_button(#{ x: 0.3, y: 1.38, w: 0.4, h: 0.11 }, "Close"); let m = #{ x: 0.75, y: 1.375, w: 0.12, h: 0.12 }; draw_map_button(m);
}

/* ---- Haggling, face to face ---- */

fn draw_haggle() {
    let t = this.towns[this.here]; let who = content("traders")[t.who]; let q = this.talks;
    camera(t.x + 0.5, 2.7, t.z + 6.2, t.x + 0.2, 0.6, t.z - 1.0, 36); this.light_up(24.0, 60.0);
    this.draw_land(t.x, t.z - 8.0, 1);
    let jolt = if q.wait > 0.0 { abs(sin(q.wait * 9.0)) * if q.good == true { 0.22 } else { 0.05 } } else { 0.0 };
    let mood = if q.wait > 0.0 { if q.good == true { "joy" } else { "angry" } } else { switch q.feels { "silly" => "joy", "proud" => "happy", "testy" => "angry", "worried" => "worried", _ => "sleepy" } };
    solid_goo(#{ name: "trader", x: t.x - 0.75, y: 0.15 + jolt, z: t.z + 0.4, size: 2.15, color: who.color, eyes: who.eyes ?? "round", wears: who.wears, turn: 22, mood: mood });
    solid_goo(#{ name: "you", x: t.x + 1.3, y: 0.15, z: t.z + 1.0, size: 1.0, color: "hero", wears: ["straw_hat"], turn: 208, mood: "happy" });
    goods_model(q.g); solid_model("good " + q.g, #{ x: t.x + 0.5, y: 0.75, z: t.z + 1.3, turn: 90, size: 0.7 });
    this.draw_weather();
    // What's said, and where the price stands
    let says = if q.wait > 0.0 || q.over { q.said } else { q.line };
    rect(0.05, 0.1, 0.9, 0.2, 0.06, "light"); triangle(0.3, 0.285, 0.08, 0.06, "light", ); 
    text_left(who.who, 0.09, 0.143, 0.038, who_ink(who.color)); text_box(says, 0.09, 0.165, 0.82, 0.12, 0.047, "ink");
    rect(0.0, 1.0, 1.0, 0.64, 0.06, paint("panel"));
    let one = this.tag_here(q.g); let now = (one.price * (1.0 + if one.makes { -q.part } else { q.part })).round().to_int();
    draw_good(q.g, 0.06, 1.032, 0.1); text_left("" + one.price, 0.19, 1.085, 0.05, "soft"); sign("arrow", 0.28, 1.06, 0.05, 0.05, "soft"); price_words(now, 0.36, 1.085, 0.07, if q.part > 0.005 { "good" } else if q.part < -0.005 { "bad" } else { "ink" });
    for k in 0..3 { let y = 1.062; let x = 0.74 + k * 0.075; oval(x, y, 0.05, 0.05, if k < q.turn { "off" } else { "gold" }); }
    let known = this.learnt.contains(t.who);
    for s in this.spots() {
        if s.id == "shake" { draw_button(s, "Shake on It", "good", true); continue; }
        for r in replies() { if r.id == s.id { rect(s.x, s.y, s.w, s.h, 0.04, if q.wait > 0.0 { "off" } else { "blue" }); sign(r.sign, s.x + 0.02, s.y + 0.03, 0.058, 0.058, ["gold", "rose", "metal", "rose"][replies().index_of(r)]); text_left(r.says, s.x + 0.09, s.y + 0.062, fits(r.says, 0.33, 0.038), "light"); if known && who.loves == r.id { sign("heart", s.x + s.w - 0.05, s.y - 0.008, 0.05, 0.05, "rose"); } } }
    }
}
fn who_ink(c) { mix(c, "#1d1538", 0.45) }

/* ---- The notebook ---- */

fn draw_book() {
    this.look_book(); this.light_up(200.0, 400.0);
    this.draw_land(0.0, 0.0, 3);
    let here = this.towns[this.here];
    // The roads from here, bright where they're open
    for l in this.links() { let open = this.shut(l[0]) == ""; for p in this.roads[l[0]].way { solid_can(#{ x: p[0], y: p[1] + 0.35, z: p[2], w: if this.look_at == l[1] { 1.3 } else { 0.8 }, h: 0.3, color: if !open { "bad" } else if this.look_at == l[1] { "gold" } else { "light" } }); } }
    this.look_book(); let places = this.book_places();
    for i in 0..this.towns.len() {
        let t = this.towns[i]; let s = places[i];
        let size = 0.036; let w = s[2] * 2.0; let x = s[0] - s[2]; let y = s[1] - 0.1;
        // (A thread to a town whose name had to make room, and an arrow towards one out of sight)
        let spot = this.town_spot(i);
        if spot[0] > 0.0 && spot[0] < 1.0 && spot[1] > 0.24 && spot[1] < 1.05 { if abs(spot[1] - s[1]) + abs(spot[0] - s[0]) > 0.04 { line(spot[0], spot[1] - 0.02, s[0], y, 0.007, paint("shade")); oval(spot[0] - 0.014, spot[1] - 0.034, 0.028, 0.028, paint("shade")); } }
        else { let to = atan(spot[1] - s[1], spot[0] - s[0]) * 57.29578; let edge = if abs(spot[0] - 0.5) > 0.5 { if spot[0] > 0.5 { x + w - 0.012 } else { x - 0.032 } } else { x + w / 2.0 - 0.022 }; sign("arrow", limit(edge, 0.004, 0.952), if abs(spot[0] - 0.5) > 0.5 { y - 0.022 } else if spot[1] < 0.5 { y - 0.062 } else { y + 0.022 }, 0.044, 0.044, "gold", to.to_int()); }
        if i == this.look_at { frame(x - 0.008, y - 0.036, w + 0.016, 0.072, 0.036, 0.008, "gold"); }
        rect(x, y - 0.029, w, 0.058, 0.029, paint("shade")); text(t.name, x + w / 2.0, y + 0.001, size, "light");
        // What's on the cart that they want here, and a flag for a fair
        let have = []; for p in this.load { if t.wants.contains(p.g) && !have.contains(p.g) && have.len() < 3 { have.push(p.g); } }
        for k in 0..have.len() { let gx = s[0] - have.len() * 0.032 + k * 0.064; rect(gx, y + 0.032, 0.06, 0.06, 0.018, "#cfeed6"); draw_good(have[k], gx + 0.007, y + 0.039, 0.046); }
        for f in this.l.fairs { if f.t == i && f.up > 1.0 { let d = this.fair_on(f); if d > -4.5 { let q = if d >= 0.0 { "Now" } else { "" + max((-d).round().to_int(), 1) + "d" }; let fx = min(x + w, 0.955); sign("star", fx - 0.036, y - 0.082, 0.072, 0.072, "gold"); text(q, fx, y - 0.043, if q == "Now" { 0.022 } else { 0.028 }, "ink"); } } }
        if i == this.here { goo(#{ name: "me", x: limit(spot[0], 0.04, 0.96) - 0.035, y: limit(spot[1], 0.27, 1.0) - 0.02, size: 0.07, color: "hero", mood: "happy" }); }
        // The letters and riders for there
        for j in this.bag { if j.to == i { rect(x - 0.02, y - 0.06, 0.055, 0.04, 0.008, "light"); line(x - 0.017, y - 0.056, x + 0.0075, y - 0.036, 0.004, "bad"); line(x + 0.032, y - 0.056, x + 0.0075, y - 0.036, 0.004, "bad"); } }
    }
    this.draw_top();
    rect(0.0, 1.06, 1.0, 0.58, 0.06, paint("panel"));
    let i = this.look_at; let t = this.towns[i]; let r = this.road_to(i);
    text_left(t.name, 0.04, 1.112, 0.054, "ink");
    let says = if i == this.here { if demo() { "The cart is here" } else { "You are here" } } else if r < 0 { "No road straight there" } else { let q = this.shut(r); if q == "snow" { "Snow has shut the pass" } else if q == "gate" { "Friends only: " + counted(this.roads[r].gate, "heart") } else { let d = this.days_of(r) / (1.0 + this.parts[3] * 0.14); let bumps = this.roads[r].rough.len(); ((d * 10.0).round() / 10.0) + " days" + if bumps == 0 { ", smooth" } else if bumps == 1 { ", a rough part" } else { ", " + bumps + " rough parts" } } };
    text_right(says, 0.96, 1.114, fits(says, 0.42, 0.037), if r >= 0 && this.shut(r) != "" { "bad" } else { "soft" });
    text_left("Wants", 0.04, 1.2, 0.034, "soft"); text_left("Sells", 0.04, 1.36, 0.034, "soft");
    let page = this.seen[i];
    for k in 0..t.wants.len() { this.book_tile(t.wants[k], 0.17 + k * 0.161, 1.15, page); }
    for k in 0..t.makes.len() { this.book_tile(t.makes[k], 0.17 + k * 0.161, 1.303, page); }
    if t.turns.len() > 0 { let from = t.turns.keys()[0]; rect(0.56, 1.31, 0.4, 0.1, 0.03, "warm"); draw_good(from, 0.59, 1.325, 0.07); sign("arrow", 0.69, 1.335, 0.05, 0.05, "soft"); draw_good(t.turns[from], 0.77, 1.325, 0.07); }
    else { hearts_row(t.hearts, 0.68, 1.335, 0.05); }
    draw_button(#{ x: 0.04, y: 1.462, w: 0.3, h: 0.108 }, "Back", paint("off"), true);
    if i != this.here && r >= 0 { draw_button(#{ x: 0.37, y: 1.462, w: 0.59, h: 0.108 }, "Go There", "button", this.shut(r) == ""); }
}
fn book_tile(g, x, y, page) {
    let have = this.count_of(g) > 0; rect(x, y, 0.153, 0.142, 0.026, if have { "#cfeed6" } else { "tile" }); draw_good(g, x + 0.014, y + 0.012, 0.062);
    let saw = page[g]; if saw == () { text("?", x + 0.115, y + 0.045, 0.05, "soft"); text("not seen", x + 0.079, y + 0.112, 0.027, "soft"); return; }
    let d = this.day - saw[1]; text("" + saw[0], x + 0.115, y + 0.045, 0.046, if d < 5.0 { "ink" } else { "soft" }); text(age_says(d), x + 0.077, y + 0.112, fits(age_says(d), 0.14, 0.027), "soft");
}

/* ---- The road ---- */

fn draw_road() {
    let t = this.trip; let p = this.road_place(t.far); let q = this.road_place(min(t.far + 4.0, t.long - 0.05));
    let a = atan(q.x - p.x, q.z - p.z); if t.far > t.long - 4.5 { a = atan(p.ax, p.az); }
    let near = if this.meet != () { 0.86 } else { 1.0 };
    // (Close to a town it looks along the road, where no roof is in the way)
    // (Straight behind until the last house is behind the camera too, and again before the first one of the next town)
    let open = limit(min((t.far - 13.0) / 6.0, (t.long - t.far - 5.5) / 6.0), 0.0, 1.0); open = open * open * (3.0 - 2.0 * open);
    let b = a + (this.orbit + 5.0 + 43.0 * open) / 57.29578; let more = (this.wide() - 5) * 0.4;
    let tx = p.x + sin(a) * 1.7; let tz = p.z + cos(a) * 1.7;
    camera(tx - sin(b) * (8.6 + more) * near, p.y + (5.0 + (1.0 - open) * 1.6 + more * 0.4) * near, tz - cos(b) * (8.6 + more) * near, tx, p.y + if this.meet != () { 0.3 } else { 1.0 }, tz, 44);
    this.light_up(26.0, 58.0);
    this.draw_land(p.x + sin(a) * 9.0, p.z + cos(a) * 9.0, 1);
    this.draw_rig(p.x, p.y, p.z, p.turn, p.tilt, this.meet == (), -1);
    this.draw_slips();
    // Whoever waits by the road ahead
    for s in t.stops {
        let at = this.road_place(min(s.at * t.long + 3.4, t.long - 0.1)); let away = distance(at.x, at.z, p.x, p.z);
        if away > 26.0 || s.kind == "sit" { continue; }
        let who = if s.kind == "toll" { "toll" } else { meet_of(s.id).who };
        let x = at.x + at.az * 2.0; let z = at.z - at.ax * 2.0; let c = content("people")[who];
        if s.id == "bush" { for k in 0..3 { put_egg(x + k * 0.6 - 0.6, 0.6, z, 1.3, 1.2, "leafy"); for m in 0..4 { put_egg(x + k * 0.6 - 0.6 + sin(m * 1.6) * 0.5, 0.75 + (m % 2) * 0.3, z + cos(m * 1.6) * 0.5, 0.26, 0.28, "berry2"); } } continue; }
        let look = atan(p.x - x, p.z - z) * 57.29578;
        solid_goo(#{ name: "met", x: x, y: at.y, z: z, size: if who == "child" { 0.8 } else { 1.25 }, color: c.color, eyes: c.eyes ?? "round", turn: look, mood: c.mood ?? "happy", wears: switch who { "toll" => ["top_hat", "bow_tie"], "sable" => ["fox_ears", "top_hat"], "child" => ["bow"], "gust" => ["wings"], "fiddle" => ["beanie", "scarf"], "cook" => ["backpack"], _ => ["antennae"] } });
        if who == "sable" { this.rival_cart(x + at.az * 1.5, at.y, z - at.ax * 1.5, at.turn); }
        if s.kind == "toll" { solid_can(#{ x: at.x - at.az * 1.5, y: at.y + 0.8, z: at.z + at.ax * 1.5, w: 0.3, h: 1.6, color: "paint" }); if !s.over || this.meet != () { let c = [at.x, at.z]; for k in 0..5 { let f = -1.2 + k * 0.6; solid_block(#{ x: c[0] + at.az * f, y: at.y + 1.2, z: c[1] - at.ax * f, w: 0.6, h: 0.2, d: 0.16, turn: at.turn, color: if k % 2 == 0 { "paint" } else { "light" } }); } } }
    }
    this.draw_weather();
    this.draw_top();
    // How far it is, with the rough parts marked
    rect(0.03, 0.13, 0.94, 0.09, 0.044, paint("shade"));
    let name = this.towns[t.to].name; let w = min(name.len() * 0.022 + 0.02, 0.4); text_right(name, 0.95, 0.176, fits(name, w, 0.04), "light");
    let left = 0.07; let long = 0.84 - w; plain_rect(left, 0.172, long, 0.008, "#ffffff50");
    let k = 0; for part in this.roads[t.r].rough { let x = left + long * if t.back { 1.0 - part } else { part }; plain_rect(x - 0.018, 0.168, 0.036, 0.016, "gold"); for m in 0..2 { oval(x - 0.016 + m * 0.016, 0.156, 0.016, 0.016, "gold"); } k += 1; }
    goo(#{ name: "me", x: left + long * t.far / t.long - 0.03, y: 0.143, size: 0.06, color: "hodge", mood: "happy", wears: [] });
    if this.meet != () { this.draw_meet(); return; }
    let s = #{ x: 0.29, y: 1.4, w: 0.42, h: 0.15 }; let on = pressing("easy") || held(" ");
    let risk = this.marks.contains("fall"); let soon = this.rough_ahead(t.far) || this.rough_at(t.far) >= 0;
    draw_button(s, "Easy", if on { "good" } else if risk && soon { "bad" } else { "blue" }, true);
    if risk && soon && !on { hint("Rough ground! Hold Easy, or something falls", 1.33); }
    else if this.trips == 1 { hint("Drag to look around", 1.33); }
}
fn rival_cart(x, y, z, turn) {
    if model("rival") { put_wood(0, 0.9, 0, 1.3, 0.14, 2.4, "berry2"); for e in [-0.62, 0.62] { put_wood(e, 1.2, 0, 0.08, 0.6, 2.4, "sable"); } solid_can(#{ x: 0, y: 1.9, z: 0, w: 1.7, h: 2.3, tilt: 90, round: 0.1, color: "gold" }); for e in [-0.75, 0.75] { for f in [-0.8, 0.8] { solid_can(#{ x: e, y: 0.5, z: f, w: 1.0, h: 0.14, roll: 90, color: "iron" }); solid_can(#{ x: e, y: 0.5, z: f, w: 0.3, h: 0.24, roll: 90, color: "gold" }); } } end_model(); }
    solid_model("rival", #{ x: x, y: y, z: z, turn: turn, roll: 5 });
}
fn draw_meet() {
    let m = this.meet;
    if m.kind == "sit" { speech(#{ who: "Hodge won't budge", says: m.says, y: 1.09, h: 0.29, color: "hodge", mood: "sad", box: "light", ink: "ink", more: false, name: "sitter" }); }
    else { let c = content("people")[m.who]; if demo() && m.who == "you" { c.who = "Blue"; } c.name = "meeter"; c.says = m.says; c.y = 1.07; c.h = 0.32; c.box = "light"; c.ink = "ink"; c.right = m.who != "you"; c.more = false; if c.mood == () { c.mood = "happy"; } speech(c); }
    for b in this.meet_buttons() { let c = if b.id == "no" { "off" } else { "button" }; if m.kind == "sit" && b.id == "treat" { rect(b.x, b.y, b.w, b.h, 0.05, if this.treats > 0 { "button" } else { "off" }); draw_treat(b.x + 0.02, b.y + 0.036, 0.062); text("Treat", b.x + 0.175, b.y + 0.068, 0.043, "light"); } else { draw_button(b, b.label, c, true); } }
}

fn draw_lands() {
    let map = this.way_map(); let high = view_height();
    rect(-2.0, -0.5, 5.0, high + 1.0, 0.0, "#3b2f73"); glow(-0.1, 0.1, 1.2, 1.0, 0.5, "#8a6fe060");
    let tops = ["#6cc24a", "#8fb6d8", "#eccb86", "#d08a3a"];
    for k in 0..4 { let p = map.places[k]; oval(p[0] - 0.19, p[1] - 0.08, 0.38, 0.24, mix(tops[k], "#1d1538", 0.45)); oval(p[0] - 0.19, p[1] - 0.105, 0.38, 0.22, tops[k]); }
    draw_map_of(map);
    for k in 0..4 { let p = map.places[k]; let name = map.names[k]; let w = name.len() * 0.021 + 0.05; rect(p[0] - w / 2.0, p[1] + 0.118, w, 0.055, 0.027, paint("shade")); text(name, p[0], p[1] + 0.146, 0.036, "light"); }
}

fn draw() {
    switch this.mode {
        "road" => this.draw_road(),
        "haggle" => this.draw_haggle(),
        "book" => this.draw_book(),
        "lands" => this.draw_lands(),
        _ => { this.draw_town(); if !this.talking() && this.sheet != "goals" && this.sheet != "won" { this.draw_town_ui(); } }
    }
    if this.sheet == "goals" { this.draw_goals(); }
    if this.sheet == "won" && !this.talking() { draw_card(#{ title: this.l.name + " is done!", good: true, stars: this.tries, says: "In " + (this.day.floor().to_int() + 1) + (if this.day < 1.0 { " day" } else { " days" }), goo: "hero", wears: ["straw_hat"] }, this.won_buttons()); }
    this.draw_note(if this.mode == "road" || this.mode == "town" { 0.24 } else if this.mode == "haggle" { 0.33 } else { 0.13 });
    this.draw_talk();
}
