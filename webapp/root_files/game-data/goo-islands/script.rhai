// Goo Islands. X goes east and Z goes south, a unit being about half a boat. `isles` are the islands known so far: the ones
// made by hand, then more from the level maker. `put` is whether somebody has settled there, `stock` what's in the crates by
// the jetty (what it makes), and `pantry` what it was brought. `due` is what it still waits for: to settle, or for its pride.
// `crew` are the boats that sail by themselves, each around its `stops`. `mode` is sea, land, or chart.

fn tau() { 6.2831853 }
fn deg() { 57.29578 }
fn ground() { 0.75 }
fn turn_to(from, to) { let d = (to - from) % tau(); if d > 3.14159265 { d - tau() } else if d < -3.14159265 { d + tau() } else { d } }
fn good_of(g) { content("goods")[g] }
fn theme() { #{ button_ink: "light", star: "gold" } }

fn start(puzzle) {
    let game = #{
        mode: "sea", time: 0.0, day: 0.3, coins: setting("coins"), note: "", note_time: 0.0, avg: 0.0, earned: 0, last_seen: (), away: (),
        x: 1.5, z: 11.5, head: 0.0, pace: 0.0, yaw: 0.0, path: [], bound: -1, wake: [], wake_in: 0.0, bump: 0.0,
        hold: #{}, sails: 0, room: 0, lamp: 0,
        isles: [], known: ["fruit"], crew: [], floats: [], float_in: 6.0, finds: [], last_ring: [],
        here: -1, plot: "", places: [], pick: -1, wide: false, chart_size: 0.0058, cx: 0.0, cz: -62.0, drag: (), tapped: (), swim: (), swim_in: 9.0,
        goal: 0, aim: (), step: 0.0, turn_of: 0, litter: [], litter_at: -1, stick: (), pull: [0.0, 0.0], talk: [], said: 0, quiet: 0.0, told: [], sheet: "",
        caller: (), met: [], owed: [], call_in: 40.0, last_call: -1, waits: false, ride: (), gust: 0.0,
        wish: (), wish_at: 0, last_wish: ""
    };
    let n = content("isles").len();
    for i in 0..n { let l = content("isles")[i]; game.add_isle(l, l.x, l.z); }
    for i in 0..content("finds").len() { let f = content("finds")[i]; game.finds.push(#{ n: i, x: f.x, z: f.z, got: false }); }
    game.isles[0].found = true;
    game.settle(0);
    game.isles[0].stock = #{ fruit: 8.0 };
    game.tell("start");
    game
}

fn add_isle(l, x, z) {
    this.isles.push(#{
        name: l.name, look: l.look, who: l.who, makes: l.makes, wants: l.wants, cost: l.cost, pride_name: l.pride, pdue: l.pdue, x: x * 1.0, z: z * 1.0, r: 5.6,
        found: false, put: false, jetty: 0, huts: [0, 0], shops: [0, 0], pride: 0, stock: #{}, pantry: #{}, due: l.due, joy: 1.0, short: ""
    });
}

/* ---- Islands past the last one made by hand ---- */

fn make(plan) {
    let far = ["kite", "tea", "drum", "cake"];
    let raw = shuffled(["fruit", "rope", "wool", "honey", "mushroom", "pepper", "ice", "pearl"]);
    let fine = shuffled(["cloth", "lantern", "crystal", "glass", "treat", "bell", "soup", "star"]);
    let special = pick(far);
    let first = raw[0];
    if first == good_of(special).needs { return (); }
    let wants = shuffled([raw[1], fine[0], fine[1]]);
    if plan.third == true { let other = pick(far); if other == special { return (); } wants[2] = other; }
    let due = #{};
    let many = plan.many.to_int();
    for g in [raw[2], fine[2], fine[3]] { due[g] = many; }
    let pdue = #{}; for g in [raw[3], fine[4], fine[5]] { pdue[g] = many + 6; }
    let name = pick(["Bobble", "Thimble", "Pickle", "Wobble", "Saffron", "Marble", "Whistle", "Button", "Clover", "Bramble", "Pebble", "Noodle", "Copper", "Velvet", "Ginger", "Tumble"]) + " " + pick(["Cay", "Rock", "Isle", "Point", "Reef", "Haven", "Bay", "Sands", "Key", "Hook"]);
    #{ name: name, look: plan.look, who: "far" + random(6), makes: [first, special], wants: wants, due: due, cost: plan.cost.to_int() / 50 * 50, pride: pick(["Fountain", "Yarn Tower", "Lantern Tree", "Singing Stone", "Shell Stage"]), pdue: pdue }
}

// More islands turn up around the ones there are, two at a time, each next to the last on a slowly growing ring
fn more_isles() {
    if this.isles.len() == 8 && this.isles[7].pride < 2 { return; }
    let open = 0;
    for l in this.isles { if !l.put { open += 1; } }
    while open < 2 {
        let n = this.isles.len();
        let l = make_level(n + 1);
        if this.last_ring.len() == 0 { this.last_ring = [0.95, 124.0]; }
        let a = this.last_ring[0]; let far = this.last_ring[1];
        for old in this.isles { if old.name == l.name { l.name = "New " + l.name; } }
        this.add_isle(l, sin(a) * far, -62.0 - cos(a) * far);
        if n % 3 == 1 { this.finds.push(#{ n: n, x: sin(a - 0.12) * (far + 24.0), z: -62.0 - cos(a - 0.12) * (far + 24.0), got: false }); }
        this.last_ring = [a + 52.0 / far, far + 52.0 * 52.0 / far / tau()];
        open += 1;
    }
}
fn find_about(n) { let all = content("finds"); if n < all.len() { all[n] } else { let f = all[n % all.len()]; f.name = ["Another ", "One More ", "Yet Another "][n % 3] + ["Napping Whale", "Stone Arch", "Giant Duck", "Sunken Tower", "Teapot", "Shipwreck", "Big Shell", "Lonely Door"][n % all.len()]; f.pay = 900 + n * 20; f } }

/* ---- What islands make, want, and are brought ---- */

fn cap_of(l) { 20 + l.jetty * 12 }
fn folks(l) { l.huts[0] + l.huts[1] }
// More goos want more things, but never what nobody has made yet
fn wants_of(l) {
    let all = [];
    if !l.put { return all; }
    let most = 1 + folks(l) / 2;
    for g in l.wants { if all.len() < most && this.known.contains(g) { all.push(g); } }
    all
}
fn needs_of(l) { let all = []; for k in 0..2 { if l.shops[k] > 0 { let g = good_of(l.makes[k]).needs; if g != "" { all.push(g); } } } all }
// Everything it takes, and how much more of one thing it has room for
fn takes_of(l) { let all = l.due.keys(); for g in this.needs_of(l) + this.wants_of(l) { if !all.contains(g) { all.push(g); } } all }
fn room_for(l, g) {
    let n = l.due[g] ?? 0;
    if l.put && (this.needs_of(l).contains(g) || this.wants_of(l).contains(g)) { n += max((cap_of(l) - (l.pantry[g] ?? 0.0)).to_int(), 0); }
    // (What somebody wished for always fits)
    if this.wish != () && this.wish.what == "bring" && this.isles[this.wish.i].name == l.name && this.wish.g == g { n = max(n, this.wish.n); }
    n.to_int()
}
// Brings some of a good to an island. What's due goes first. Gives the coins it pays.
fn bring(i, g, n) {
    let l = this.isles[i];
    let left = l.due[g] ?? 0;
    let put = min(left, n);
    if put > 0 { if put >= left { l.due.remove(g); } else { l.due[g] = left - put; } }
    if this.wish != () && this.wish.what == "bring" && this.wish.i == i && this.wish.g == g { this.wish.n -= n; this.aim = (); }
    if n > put { l.pantry[g] = (l.pantry[g] ?? 0.0) + n - put; }
    this.isles[i] = l;
    let pay = n * good_of(g).price;
    this.coins += pay; this.earned += pay;
    if l.due.len() == 0 { if !l.put { this.settle(i); } else if l.pride == 1 { this.isles[i].pride = 2; this.proud(i); } }
    pay
}
fn learn(g) { if !this.known.contains(g) { this.known.push(g); } }

fn settle(i) {
    this.isles[i].put = true;
    this.isles[i].shops = [1, 0]; this.isles[i].huts = [1, 0];
    this.isles[i].stock[this.isles[i].makes[0]] = 6.0;
    this.learn(this.isles[i].makes[0]);
    if i == 0 { return; }
    sound("star"); fireworks(["gold", "rose", "shallow", "light"], 0.45);
    if i < 8 { this.tell("set" + i); }
    this.more_isles();
}
fn proud(i) {
    sound("star"); fireworks(["gold", "rose", "shallow", "light"], 0.4);
    if i == 7 { this.tell("light"); this.more_isles(); } else { this.say_so("The " + this.isles[i].pride_name + " is done. Everybody works faster!"); }
}

fn rate_of(level) { [0.0, 0.16, 0.27, 0.4, 0.55, 0.72][level] }
fn eats(l) { 0.028 * (1 + folks(l)) }
// Half a second for every island, a few of them each moment. One that's out of something slows down, but never stops.
fn islands_step(seconds) {
    let n = this.isles.len();
    this.step += seconds * n * 2.0;
    while this.step >= 1.0 { this.step -= 1.0; this.turn_of = (this.turn_of + 1) % n; this.island_step(this.turn_of, 0.5); if this.turn_of == 0 { this.goal_step(); } }
}
fn island_step(i, dt) {
    if !this.isles[i].put { return; }
    let l = this.isles[i];
    let wants = this.wants_of(l);
    let glad = 0; let out = "";
    let ate = eats(l) * dt;
    for g in wants { let n = l.pantry[g] ?? 0.0; if n > 0.0 { glad += 1; l.pantry[g] = max(n - ate, 0.0); } else if out == "" { out = g; } }
    let joy = if wants.len() == 0 { 1.0 } else { glad * 1.0 / wants.len() };
    l.joy += (joy - l.joy) * min(dt * 0.12, 1.0);
    let pace = (0.4 + 0.6 * l.joy) * if l.pride == 2 { 1.25 } else { 1.0 };
    for k in 0..2 {
        if l.shops[k] == 0 { continue; }
        let g = l.makes[k];
        let have = l.stock[g] ?? 0.0;
        let n = min(rate_of(l.shops[k]) * pace * dt, cap_of(l) - have);
        if n <= 0.0 { continue; }
        let needs = good_of(g).needs;
        if needs != "" { let store = l.pantry[needs] ?? 0.0; if store > 0.0 { l.pantry[needs] = max(store - n * 0.7, 0.0); } else { n *= 0.2; out = needs; } }
        l.stock[g] = have + n;
    }
    l.short = out;
    this.isles[i] = l;
}

/* ---- Goos met at sea, with something to ask (see callers.rhai) ---- */
// Besides coins they may want a ride (`ride` is #{ to: an island, who, pay }), or bring a wind (`gust`, how long it still blows), a full
// crate for everybody, or a star on the chart where something odd is

fn caller_fits(caller) {
    switch caller.has {
        "ride" => { if this.ride != () { return false; } let n = 0; for l in this.isles { if l.put { n += 1; } } n > 1 }
        "find" => this.hidden_find() >= 0,
        _ => true
    }
}
fn caller_words(what, n) { switch what { "ride" => ["heart", "+" + short(this.caller_coins(n)) + " there"], "wind" => ["arrow", "A fast wind"], "map" => ["star", "On the chart"], _ => ["flower", "Full crates"] } }
fn caller_gives(what, n) {
    switch what {
        "ride" => {
            // Somewhere there's a reason to go anyway, or else any other island
            let to = -1; let goal = this.goal_isle(); let near = this.near_isle();
            let all = []; for i in 0..this.isles.len() { if this.isles[i].put && i != near && distance(this.isles[i].x, this.isles[i].z, this.x, this.z) < 130.0 { all.push(i); } }
            if all.contains(goal) && random(2) == 0 { to = goal; } else if all.len() > 0 { to = pick(all); } else { to = 0; }
            this.ride = #{ to: to, who: this.caller_now().who, pay: this.caller_coins(n) };
            this.say_so("Next stop: " + this.isles[to].name + "!");
        }
        "wind" => { this.gust = n * 1.0; sound("sail"); }
        "map" => { let i = this.hidden_find(); if i >= 0 { this.finds[i].seen = true; } }
        _ => { for i in 0..this.isles.len() { let l = this.isles[i]; if !l.put { continue; } for k in 0..2 { if l.shops[k] > 0 { let g = l.makes[k]; l.stock[g] = max(l.stock[g] ?? 0.0, min((l.stock[g] ?? 0.0) + n, cap_of(l) * 1.0)); } } this.isles[i] = l; } }
    }
}
// The nearest odd thing that nobody has found or marked
fn hidden_find() { let best = -1; let near = 9999.0; for i in 0..this.finds.len() { let f = this.finds[i]; let far = distance(f.x, f.z, this.x, this.z); if !f.got && f.seen != true && far < near { near = far; best = i; } } best }
fn land_rider() {
    let ride = this.ride; this.ride = ();
    this.coins += ride.pay; this.earned += ride.pay;
    sound("coins"); rise("+" + short(ride.pay), 0.5, 0.42, 0.07, "gold");
    burst(0.5, 0.45, "rose", 20);
}

/* ---- Your own hold ---- */

fn hold_size(n) { [8, 14, 20, 28, 38, 50][n] }
fn held_now(load) { let n = 0; for g in load.keys() { n += load[g]; } n }
fn load_up(g) {
    let l = this.isles[this.here];
    let n = min((l.stock[g] ?? 0.0).to_int(), hold_size(this.room) - held_now(this.hold));
    if n < 1 { sound("no"); this.say_so(if held_now(this.hold) >= hold_size(this.room) { "Your hold is full" } else { "Nothing in the crates yet" }); return; }
    // (Half of what fits at a time while something else might come along too)
    n = min(n, max(hold_size(this.room) / 2, 1));
    this.isles[this.here].stock[g] -= n; this.hold[g] = (this.hold[g] ?? 0) + n;
    sound("load"); rise("+" + n, 0.5, 1.02, 0.06, "light");
}
fn who_makes(g) {
    let from = -1; for i in 0..this.isles.len() { if from < 0 && this.isles[i].makes.contains(g) { from = i; } }
    let there = this.maker_of(g); if there >= 0 { from = there; }
    let l = this.isles[from];
    sound("tap"); this.say_so(if !l.found { "Somebody out in the fog makes " + good_of(g).name.to_lower() } else if there < 0 { l.name + " can, with a " + good_of(g).shop } else { l.name + " makes " + good_of(g).name.to_lower() });
}
// What's in the hold can always be left at a jetty, for a third of its price
fn leave_good(g) {
    let n = this.hold[g] ?? 0;
    if n < 1 { return; }
    this.hold.remove(g);
    let l = this.isles[this.here];
    if l.makes.contains(g) { this.isles[this.here].stock[g] = min((l.stock[g] ?? 0.0) + n, cap_of(l) * 1.0); sound("load"); return; }
    let pay = max(n * good_of(g).price / 3, 1);
    this.coins += pay; sound("coins"); this.say_so("Left " + n + " " + good_of(g).name.to_lower() + " for " + counted(pay, "coin"));
}

fn come_ashore(i) {
    this.mode = "land"; this.here = i; this.plot = ""; this.path = []; this.bound = -1; this.pace = 0.0; this.stick = (); this.pull = [0.0, 0.0]; this.sheet = "";
    let l = this.isles[i];
    this.x = l.x + 2.3; this.z = l.z + l.r + 2.3; this.head = -1.2;
    sound("splash");
    let pay = 0; let what = "";
    for g in this.hold.keys() {
        let n = min(this.hold[g], this.room_for(this.isles[i], g));
        if n < 1 { continue; }
        if this.hold[g] <= n { this.hold.remove(g); } else { this.hold[g] -= n; }
        pay += this.bring(i, g, n);
        what += (if what == "" { "" } else { ", " }) + n + " " + good_of(g).name.to_lower();
    }
    if pay > 0 { sound("coins"); this.say_so("+" + counted(pay, "coin") + " for " + what); this.note_time = 4.0; burst(0.5, 0.95, "gold", 16); }
    // (Whoever rode along says so in place of what was sold)
    if this.ride != () && this.ride.to == i { let who = content("people")[this.ride.who].who; this.land_rider(); this.say_so(who + " is home. Thank you!"); this.note_time = 4.0; }
    this.find_plots();
}
fn set_sail() {
    let l = this.isles[this.here];
    this.mode = "sea"; this.here = -1; this.plot = ""; this.x = l.x + 1.4; this.z = l.z + l.r + 4.2;
    let to = this.goal_place();
    this.head = if to == () { 1.6 } else { atan(to[0] - this.x, this.z - to[1]) };
    // (Never straight into the shore it just left)
    let off = turn_to(3.14159, this.head); if abs(off) > 1.9 { this.head = 3.14159 + if off < 0.0 { -1.9 } else { 1.9 }; }
    this.yaw = this.head; this.wake = [];
    sound("sail");
}

/* ---- Building on an island ---- */

fn plots() { ["shop0", "shop1", "hut0", "hut1", "pride", "jetty"] }
// (On some the workshops are at the back, and on others by the shore)
fn plot_at(p, l) {
    let r = l.r; let back = ["wax", "ember", "reef"].contains(l.look);
    switch p { "shop0" => if back { [-2.35, 2.0] } else { [-3.0, -0.7] }, "shop1" => if back { [2.35, 2.0] } else { [3.0, -0.7] }, "hut0" => if back { [-2.9, -0.9] } else { [-2.15, 2.2] }, "hut1" => if back { [2.9, -0.9] } else { [2.15, 2.2] }, "pride" => [0.0, -2.0], _ => [0.0, r + 0.6] }
}
fn level_of(l, p) { switch p { "shop0" => l.shops[0], "shop1" => l.shops[1], "hut0" => l.huts[0], "hut1" => l.huts[1], "pride" => l.pride, _ => l.jetty } }
fn most_of(p) { switch p { "pride" => 1, "hut0" | "hut1" => 4, "jetty" => 4, _ => 5 } }
fn price_of(l, p) {
    let at = level_of(l, p);
    switch p {
        "shop0" => price_at(l.cost * 0.8, 1.9, at - 1),
        "shop1" => price_at(l.cost, 1.9, at),
        "hut0" | "hut1" => price_at(l.cost * 0.6, 1.8, at),
        "pride" => price_at(l.cost * 3.0, 1.0, 0),
        _ => price_at(l.cost * 0.5, 1.9, at)
    }
}
fn plot_name(l, p) { switch p { "shop0" => good_of(l.makes[0]).shop, "shop1" => good_of(l.makes[1]).shop, "hut0" | "hut1" => "Hut", "pride" => l.pride_name, _ => "Jetty" } }
fn build(p) {
    let l = this.isles[this.here];
    if !l.put || level_of(l, p) >= most_of(p) { sound("no"); return; }
    if !this.spend(price_of(l, p)) { return; }
    let i = this.here;
    switch p {
        "shop0" => this.isles[i].shops[0] += 1, "shop1" => { this.isles[i].shops[1] += 1; this.learn(l.makes[1]); }
        "hut0" => this.isles[i].huts[0] += 1, "hut1" => this.isles[i].huts[1] += 1,
        "pride" => { this.isles[i].pride = 1; this.isles[i].due = l.pdue; }
        _ => this.isles[i].jetty += 1
    }
    let at = plot_at(p, l); look_land(l);
    let s = on_screen(l.x + at[0], 1.4, l.z + at[1]);
    if s != () { burst(s.x, s.y, "gold", 18); }
    sound("build");
}

/* ---- Boats that sail by themselves ---- */

fn crew_price() { price_at(60, 1.75, this.crew.len()) }
fn crew_most() { 12 }
fn crew_hold() { 8 + this.room * 4 }
fn upgrades() {
    let all = [
        #{ id: "up sails", name: "Speed", sign: "sun", color: "#00000000", level: this.sails, most: 5 },
        #{ id: "up room", name: "Space", sign: "sun", color: "#00000000", level: this.room, most: 5 },
        #{ id: "up lamp", name: "Lookout", sign: "sun", color: "#00000000", level: this.lamp, most: 4 },
        #{ id: "up crew", name: "Boat " + (this.crew.len() + 1), sign: "sun", color: "#00000000" }
    ];
    if this.sails < 5 { all[0].price = price_at(90, 2.4, this.sails); }
    if this.room < 5 { all[1].price = price_at(110, 2.4, this.room); }
    if this.lamp < 4 { all[2].price = price_at(80, 2.4, this.lamp); }
    if this.crew.len() < crew_most() { all[3].price = this.crew_price(); }
    all
}
fn upgrade(id) {
    let price = (); for u in this.upgrades() { if u.id == id { price = u.price; } }
    if price == () { sound("no"); this.say_so("That's as good as it gets"); return; }
    if !this.spend(price) { return; }
    switch id {
        "up sails" => { this.sails += 1; this.say_so("Every boat is faster now"); }
        "up room" => { this.room += 1; this.say_so("Every boat holds more now"); }
        "up lamp" => { this.lamp += 1; this.say_so("You see further through the fog"); }
        _ => { this.crew.push(#{ stops: [], at: 0, way: [], long: 0.0, gone: 0.0, wait: 0.0, load: #{}, x: this.isles[0].x + 5.0 + this.crew.len() % 4 * 2.0, z: this.isles[0].z + 9.5 + this.crew.len() / 4 * 2.0, turn: 90.0 }); this.say_so("A new boat! Give it a round trip on the chart"); }
    }
    sound("build");
}

// What a boat with these stops carries on each part of its way, as lists of goods
fn legs_of(stops) {
    let n = stops.len();
    let legs = []; for k in 0..n { legs.push([]); }
    if n < 2 { return legs; }
    let takes = []; for s in stops { takes.push(this.takes_of(this.isles[s])); }
    for k in 0..n {
        let l = this.isles[stops[k]];
        for m in 0..2 {
            if l.shops[m] == 0 { continue; }
            let g = l.makes[m]; let last = 0;
            for j in 1..n { if takes[(k + j) % n].contains(g) { last = j; } }
            for j in 0..last { if !legs[(k + j) % n].contains(g) { legs[(k + j) % n].push(g); } }
        }
    }
    legs
}
fn working() { let n = 0; for b in this.crew { if b.stops.len() > 1 { let some = false; for leg in this.legs_of(b.stops) { if leg.len() > 0 { some = true; } } if some { n += 1; } } } n }

// Points to sail through, around any island in between
fn way_from(x, z, tx, tz) {
    let points = [[x, z]];
    let from = [x * 1.0, z * 1.0];
    for tries in 0..6 {
        let dx = tx - from[0]; let dz = tz - from[1]; let long = distance(0, 0, dx, dz);
        if long < 0.5 { break; }
        let first = -1; let near = long;
        for i in 0..this.isles.len() {
            let ix = this.isles[i].x - from[0]; let iz = this.isles[i].z - from[1];
            let along = (ix * dx + iz * dz) / long;
            if along <= 0.4 || along >= long { continue; }
            if abs(ix * dz - iz * dx) / long < 7.2 && along < near { near = along; first = i; }
        }
        if first < 0 { break; }
        let l = this.isles[first];
        let side = ((l.x - from[0]) * dz - (l.z - from[1]) * dx) / long;
        let way = if side > 0.0 { -1.0 } else { 1.0 };
        from = [l.x + dz / long * way * 9.4, l.z - dx / long * way * 9.4];
        points.push(from);
    }
    points.push([tx * 1.0, tz * 1.0]);
    points
}
fn dock_of(l) { [l.x - 1.8, l.z + l.r + 3.2] }
fn way_long(way) { let long = 0.0; for i in 1..way.len() { long += distance(way[i - 1][0], way[i - 1][1], way[i][0], way[i][1]); } long }

fn send_off(b) {
    let next = (b.at + 1) % b.stops.len();
    let to = dock_of(this.isles[b.stops[next]]);
    b.way = this.way_from(b.x, b.z, to[0], to[1]); b.long = way_long(b.way); b.gone = 0.0; b.at = next;
    b
}
// At a jetty: gives what's wanted there, then loads what the stops after it want
fn trade(b) {
    let i = b.stops[b.at];
    let pay = 0;
    for g in b.load.keys() {
        let n = min(b.load[g], this.room_for(this.isles[i], g));
        if n < 1 { continue; }
        if b.load[g] <= n { b.load.remove(g); } else { b.load[g] -= n; }
        pay += this.bring(i, g, n);
    }
    if pay > 0 && this.mode == "sea" && distance(this.isles[i].x, this.isles[i].z, this.x, this.z) < 38.0 { this.look_sea(); rise_at("+" + pay, b.x, 2.6, b.z, 0.05, "gold"); }
    let l = this.isles[i];
    if !l.put { return b; }
    let free = this.crew_hold() - held_now(b.load);
    let can = [];
    for k in 0..2 {
        if l.shops[k] == 0 { continue; }
        let g = l.makes[k];
        let want = 0 - (b.load[g] ?? 0);
        for j in b.stops { if j != i { want += this.room_for(this.isles[j], g); } }
        let n = min(want, (l.stock[g] ?? 0.0).to_int());
        if n > 0 { can.push([g, n]); }
    }
    for k in 0..can.len() {
        // (Shared evenly between what's waiting, and whatever one doesn't use goes to the other)
        let other = if k + 1 < can.len() { can[k + 1][1] } else { 0 };
        let n = min(can[k][1], max(free - other, (free + 1) / (can.len() - k)));
        if n < 1 { continue; }
        this.isles[i].stock[can[k][0]] -= n; b.load[can[k][0]] = (b.load[can[k][0]] ?? 0) + n; free -= n;
    }
    b
}
fn crew_step(dt) {
    let pace = setting("crew_speed") * (1.0 + this.sails * 0.12);
    for k in 0..this.crew.len() {
        if this.crew[k].stops.len() < 2 { continue; }
        let b = this.crew[k];
        if b.wait > 0.0 {
            b.wait -= dt;
            if b.wait <= 0.0 { b = this.send_off(this.trade(b)); }
        } else if b.way.len() < 2 { b = this.send_off(b); }
        else {
            b.gone += pace * dt;
            let left = b.gone; let done = true;
            for i in 1..b.way.len() {
                let p = b.way[i - 1]; let q = b.way[i];
                let long = max(distance(p[0], p[1], q[0], q[1]), 0.01);
                if left < long {
                    b.x = p[0] + (q[0] - p[0]) * left / long; b.z = p[1] + (q[1] - p[1]) * left / long;
                    let turn = atan(q[0] - p[0], q[1] - p[1]);
                    b.turn += turn_to(b.turn / deg(), turn) * deg() * min(dt * 4.0, 1.0);
                    done = false; break;
                }
                left -= long;
            }
            if done { let to = b.way[b.way.len() - 1]; b.x = to[0]; b.z = to[1]; b.way = []; b.wait = max(2.4 - this.isles[b.stops[b.at]].jetty * 0.4, 0.8); }
        }
        this.crew[k] = b;
    }
}
fn set_stop(k, i) {
    if !this.isles[i].put { sound("no"); this.say_so("Nobody lives there yet. Sail there yourself"); return; }
    let b = this.crew[k];
    let at = b.stops.index_of(i);
    if at >= 0 { b.stops.remove(at); sound("tap"); }
    else if b.stops.len() >= 5 { sound("no"); this.say_so("Five stops is as many as a boat takes"); return; }
    else { b.stops.push(i); sound("load"); }
    b.at = max(b.stops.len() - 1, 0); b.way = []; b.gone = 0.0; b.wait = 0.0;
    this.crew[k] = b;
}

/* ---- Goals ---- */

// (Kept, since it's asked for many times each moment)
fn goal_now() {
    if this.aim == () || this.aim.of != this.goal { this.aim = this.find_goal(); this.aim.of = this.goal; }
    this.aim
}
fn find_goal() {
    let all = content("goals");
    if this.goal < all.len() { return all[this.goal]; }
    if this.wish != () { return this.wish; }
    for i in 8..this.isles.len() { if !this.isles[i].put { return #{ what: "settle", i: i, says: if this.isles[i].found { "Settle " + this.isles[i].name } else { "Something is out there in the fog" }, pay: 1500 + i * 60 }; } }
    #{ what: "none", says: "The sea is yours", pay: 0 }
}
fn goal_met(g) {
    switch g.what {
        "hold" => (this.hold[g.g] ?? 0) >= g.n || this.isles[1].put,
        "settle" => this.isles[g.i].put,
        "shop" => this.isles[g.i].shops[g.s] >= g.n,
        "huts" => folks(this.isles[g.i]) >= g.n,
        "boats" => this.crew.len() >= g.n,
        "route" => this.working() >= g.n,
        "finds" => { let n = 0; for f in this.finds { if f.got { n += 1; } } n >= g.n }
        "pride" => this.isles[g.i].pride == 2,
        "bring" => g.n <= 0,
        _ => false
    }
}
fn goal_step() {
    let past = this.goal >= content("goals").len();
    let g = this.goal_now();
    if past {
        // Past the last goal, goos on the islands have wishes: one after each new island that's settled
        this.aim = ();
        let settled = 0; for l in this.isles { if l.put { settled += 1; } }
        if this.wish == () {
            if settled > 8 && settled > (this.wish_at ?? 0) { this.wish = this.make_wish(); if this.wish != () { this.wish_at = settled; sound("star"); this.say_so(this.wish.who + " has a wish!"); } }
        } else if this.goal_met(this.wish) {
            let pay = this.wish.pay; this.coins += pay; sound("goal"); burst(0.5, 0.45, "rose", 20); this.say_so(this.wish.who + " says thank you! +" + counted(pay, "coin")); this.wish = ();
        }
        return;
    }
    if this.goal_met(g) { this.goal += 1; this.coins += g.pay; sound("goal"); this.say_so("Done! +" + counted(g.pay, "coin")); }
}
// Something for an island that isn't far, never the same kind twice in a row
fn make_wish() {
    let near = []; for i in 0..this.isles.len() { let l = this.isles[i]; if l.put && l.who != "you" && distance(l.x, l.z, this.x, this.z) < 140.0 { near.push(i); } }
    if near.len() == 0 { return (); }
    for kind in shuffled(["bring", "bring", "huts", "shop", "pride", "finds", "boats"]) {
        if kind == this.last_wish { continue; }
        for i in shuffled(near) {
            let l = this.isles[i]; let w = #{ what: kind, i: i, who: content("people")[l.who].who, pay: 900 + this.isles.len() * 60 };
            switch kind {
                "bring" => {
                    let all = []; for g in this.wants_of(l) + this.needs_of(l) { if this.maker_of(g) >= 0 && this.maker_of(g) != i { all.push(g); } }
                    if all.len() == 0 { continue; }
                    w.g = pick(all); w.n = 10 + random(4) * 2; w.says = "Bring " + good_of(w.g).name.to_lower() + " to " + l.name;
                }
                "huts" => { if folks(l) > 4 { continue; } w.n = folks(l) + 1; w.says = "Build up a hut on " + l.name; }
                "shop" => { let s = random(2); if l.shops[s] > 2 { continue; } w.s = s; w.n = l.shops[s] + 1; w.says = (if l.shops[s] == 0 { "Build the " } else { "A bigger " }) + plot_name(l, "shop" + s) + " on " + l.name; }
                "pride" => { if l.pride == 2 { continue; } w.says = "Build the " + l.pride_name + " on " + l.name; w.pay *= 2; }
                "finds" => { if this.hidden_find() < 0 { continue; } w.n = 1; for f in this.finds { if f.got { w.n += 1; } } w.says = "Find something odd out at sea"; }
                _ => { if this.crew.len() > 9 { continue; } w.n = this.crew.len() + 1; w.says = "Hire another boat"; }
            }
            this.last_wish = kind;
            return w;
        }
    }
    ()
}
// The island to sail to next for the goal: one that has what's missing, or the one that waits for it
fn goal_isle() {
    let g = this.goal_now();
    if g.what == "finds" || g.what == "none" || g.what == "boats" || g.what == "route" { return -1; }
    if g.what == "bring" { let from = this.maker_of(g.g); return if (this.hold[g.g] ?? 0) > 0 || from < 0 { g.i } else { from }; }
    if g.what == "settle" || (g.what == "pride" && this.isles[g.i].pride == 1) {
        let have = false; let from = -1;
        let l = this.isles[g.i];
        if !l.found { return g.i; }
        for good in l.due.keys() { if (this.hold[good] ?? 0) > 0 { have = true; } else if from < 0 { from = this.maker_of(good); } }
        // (With room to spare, the rest is fetched first)
        if from >= 0 && from != this.here && (!have || held_now(this.hold) < hold_size(this.room) / 2) { return from; }
    }
    g.i
}
fn maker_of(g) { let best = -1; for i in 0..this.isles.len() { let l = this.isles[i]; for k in 0..2 { if l.makes[k] == g && l.shops[k] > 0 && (best < 0 || (l.stock[g] ?? 0.0) > (this.isles[best].stock[g] ?? 0.0) + 4.0) { best = i; } } } best }
fn goal_place() {
    let i = this.goal_isle();
    if i >= 0 { let l = this.isles[i]; return [l.x, l.z]; }
    if this.goal_now().what == "finds" { let best = (); let near = 9999.0; for f in this.finds { let far = distance(f.x, f.z, this.x, this.z); if !f.got && far < near { near = far; best = [f.x, f.z]; } } return best; }
    ()
}

/* ---- Sailing ---- */

fn wind() { sin(this.time * 0.013 + 0.7) * 2.2 + 0.4 }
fn raining() { let n = (this.time / 45.0).to_int(); n > 2 && luck(n * 3 + 1) < 0.24 }
fn sees() { 17.0 + this.lamp * 5.0 }

fn sail_to(i) { let l = this.isles[i]; let to = dock_of(l); this.path = this.way_from(this.x, this.z, to[0] + 2.0, to[1] + 0.3); this.path.remove(0); this.bound = i; this.mode = "sea"; sound("sail"); }
fn sail_place(x, z) { this.path = this.way_from(this.x, this.z, x, z); this.path.remove(0); this.bound = -1; sound("tap"); }
fn near_isle() { for i in 0..this.isles.len() { if abs(this.isles[i].x - this.x) < 12.0 && this.isles[i].found && distance(this.isles[i].x, this.isles[i].z, this.x, this.z) < this.isles[i].r + 6.0 { return i; } } -1 }

fn sail(dt) {
    let s = this.steer();
    let pull = distance(0, 0, s[0], s[1]);
    let top = setting("speed") * (1.0 + this.sails * 0.16);
    let aim = this.head; let want = 0.0; let follow = 0.45;
    if pull > 0.1 {
        this.path = []; this.bound = -1;
        aim = this.yaw + atan(s[0], 0.0 - s[1]);
        want = pull;
    } else if this.path.len() > 0 {
        let to = this.path[0];
        let far = distance(to[0], to[1], this.x, this.z);
        if far < if this.path.len() > 1 { 3.0 } else { 1.6 } {
            this.path.remove(0);
            if this.path.len() == 0 && this.bound >= 0 { if this.isles[this.bound].found { this.come_ashore(this.bound); return; } this.bound = -1; }
        }
        aim = atan(to[0] - this.x, this.z - to[1]);
        want = 1.0; follow = 1.1;
    }
    let off = turn_to(this.head, aim);
    this.head += limit(off, -1.0, 1.0) * min(dt * 3.4, 1.0);
    // (Slower while it turns, so it comes around in little room)
    want *= if abs(off) > 1.2 { 0.45 } else { 1.0 };
    let help = 1.0 + cos(turn_to(this.wind(), this.head)) * 0.18;
    if (this.gust ?? 0.0) > 0.0 { this.gust -= dt; help = 1.5; }
    this.pace += (want * top * help - this.pace) * min(dt * 1.7, 1.0);
    if this.pace < 0.02 { this.pace = 0.0; }
    this.yaw += turn_to(this.yaw, this.head) * min(dt * follow * min(this.pace / 4.0, 1.0), 1.0);
    this.x += sin(this.head) * this.pace * dt; this.z -= cos(this.head) * this.pace * dt;
    this.bump = max(this.bump - dt, 0.0);
    for i in 0..this.isles.len() {
        let dx = this.x - this.isles[i].x; let dz = this.z - this.isles[i].z;
        if abs(dx) > 40.0 || abs(dz) > 40.0 { continue; }
        let far = max(distance(0, 0, dx, dz), 0.1); let r = this.isles[i].r;
        if far < r + 1.5 { this.x = this.isles[i].x + dx / far * (r + 1.5); this.z = this.isles[i].z + dz / far * (r + 1.5); this.pace *= 1.0 - min(dt * 2.0, 1.0); if this.bump <= 0.0 { sound("splash"); } this.bump = 0.6; }
        if !this.isles[i].found && far < r + this.sees() { this.discover(i); }
    }
    for i in 0..this.finds.len() {
        let f = this.finds[i];
        if !f.got && distance(f.x, f.z, this.x, this.z) < 9.0 {
            this.finds[i].got = true; let a = find_about(f.n);
            this.coins += a.pay; this.earned += a.pay / 4; sound("found"); fireworks(["gold", "shallow", "light"], 0.4);
            this.sheet = "find"; this.plot = "" + f.n; this.pull = [0.0, 0.0]; this.stick = (); this.pace *= 0.3;
            return;
        }
    }
    this.wake_in -= dt;
    if this.wake_in <= 0.0 && this.pace > 1.0 { this.wake_in = 0.16; this.wake.push([this.x - sin(this.head) * 1.1, this.z + cos(this.head) * 1.1, 0.0, this.head, (this.time * 6.0).to_int() % 9]); if this.wake.len() > 11 { this.wake.remove(0); } }
    for i in 0..this.wake.len() { this.wake[i][2] += dt; }
    while this.wake.len() > 0 && this.wake[0][2] > 1.9 { this.wake.remove(0); }
}
fn discover(i) {
    this.isles[i].found = true;
    sound("found"); if i < 8 { sound("bell"); }
    if i < 8 { this.tell("isle" + i); } else { this.say_lines([[this.isles[i].who, content("hellos")[i % content("hellos").len()]]]); }
    // (Someone sailing there by a tap still arrives)
}
// Things that drift by: a crate of goods, a bottle, or a barrel of coins
fn drift(dt) {
    this.float_in -= dt;
    if this.float_in <= 0.0 && this.pace > 2.0 && this.floats.len() < 4 {
        this.float_in = 7.0 + random() * 6.0;
        let a = this.head + (random() - 0.5) * 1.1; let far = 26.0 + random() * 8.0;
        let x = this.x + sin(a) * far; let z = this.z - cos(a) * far;
        for l in this.isles { if distance(l.x, l.z, x, z) < 10.0 { return; } }
        this.floats.push(#{ x: x, z: z, kind: random(3), t: 0.0 });
    }
    let i = 0;
    while i < this.floats.len() {
        this.floats[i].t += dt;
        let far = distance(this.floats[i].x, this.floats[i].z, this.x, this.z);
        if far < 2.4 {
            let settled = 0; for l in this.isles { if l.put { settled += 1; } }
            let n = 4 + settled * 4 + random(4);
            this.coins += n; sound("scoop"); this.look_sea(); rise_at("+" + n, this.floats[i].x, 1.6, this.floats[i].z, 0.06, "gold");
            this.floats.remove(i);
        } else if far > 60.0 || this.floats[i].t > 60.0 { this.floats.remove(i); } else { i += 1; }
    }
    // Company: dolphins that are goos, and at night a jelly that glows
    this.swim_in -= dt;
    if this.swim == () { if this.swim_in <= 0.0 && this.pace > 3.0 { this.swim = #{ side: if random(2) == 0 { -1.0 } else { 1.0 }, t: 0.0, n: 1 + random(3) }; } }
    else { this.swim.t += dt; if this.swim.t > 9.0 { this.swim = (); this.swim_in = 16.0 + random() * 14.0; } }
}

fn came_back() { this.sheet = ""; }

fn on_frame(seconds) {
    this.find_litter();
    this.welcome_back();
    this.time += seconds;
    this.note_frame(seconds);
    if this.talk_frame(seconds) { return true; }
    if this.away != () { return true; }
    let before = this.day;
    this.day = (this.day + seconds / setting("day_seconds")) % 1.0;
    if this.day < before { this.avg = if this.avg == 0.0 { this.earned * 1.0 } else { this.avg * 0.5 + this.earned * 0.5 }; this.earned = 0; }
    if this.mode == "sea" && this.sheet == "" { if this.caller == () { this.waits = false; } if this.callers_frame(seconds) { return true; } }
    this.islands_step(seconds);
    this.crew_step(seconds);
    if this.mode == "sea" && this.sheet == "" { this.sail(seconds); this.drift(seconds); }
    true
}
fn finished() { false }
fn status() { "" }

/* ---- A demo: a trade well under way, out to settle the next island ---- */

fn watch_start() {
    this.talk = []; this.said = 0;
    this.known = ["fruit", "rope", "cloth", "wool", "honey", "lantern", "mushroom", "crystal"];
    for i in 0..4 {
        let l = this.isles[i];
        l.found = true; l.put = true; l.huts = [2, 1]; l.shops = [2, 1]; l.jetty = 1; l.due = #{};
        l.stock = #{}; l.stock[l.makes[0]] = 14.0; l.stock[l.makes[1]] = 10.0;
        for g in l.wants { l.pantry[g] = 9.0; }
        this.isles[i] = l;
    }
    this.coins = 2400; this.room = 2; this.sails = 2; this.lamp = 1;
    this.upgrade("up crew"); this.upgrade("up crew");
    this.crew[0].stops = [0, 1];
    this.hold = #{ mushroom: 8 };
    this.goal = 13; this.aim = ();
    this.x = 21.0; this.z = -67.0; this.head = 1.62; this.yaw = 1.62; this.mode = "sea"; this.sheet = ""; this.note = ""; this.note_time = 0.0;
    this.tip = #{ start: this.time, built: [], route: 0, bought: false };
}
fn next_press() {
    if this.away != () { return ["spot", "take"]; }
    if this.sheet == "find" { return #{ act: ["spot", "shut"], aim: 1.8 }; }
    if this.sheet == "boats" { return ["spot", "shut"]; }
    if this.asking() { return #{ act: this.watch_answer(), aim: 2.2 }; }
    if this.mode == "sea" && this.caller != () { return ["spot", "caller"]; }
    if this.mode == "chart" {
        // The second boat gets a round trip of its own
        let stops = this.crew[1].stops;
        if this.pick != 1 && stops.len() < 2 { return ["spot", "who 1"]; }
        for i in [2, 0] { if !stops.contains(i) && this.charted().contains(i) { return ["spot", "isle " + i]; } }
        return #{ act: ["spot", "shut"], aim: 2.0 };
    }
    if this.mode == "sea" {
        if this.tip.route == 0 && this.time - this.tip.start > 16.0 { this.tip.route = 1; return ["spot", "chart"]; }
        if this.path.len() > 0 { return (); }
        let near = this.near_isle();
        if near >= 0 && near == this.goal_isle() { return ["spot", "ashore"]; }
        if this.time - this.tip.start > 100.0 { return "next"; }
        return #{ act: ["spot", "goal"], aim: 0.9 };
    }
    let l = this.isles[this.here];
    if this.plot != "" {
        if !this.tip.bought && this.can_build(l) && this.coins >= price_of(l, this.plot) { this.tip.bought = true; return #{ act: ["spot", "build"], aim: 1.3, rest: 1.8 }; }
        this.tip.bought = false;
        return ["spot", "unplot"];
    }
    if this.time - this.tip.start > 100.0 { return "next"; }
    let goal = this.goal_now();
    if l.put {
        // What the goal's island still waits for, when it's made here
        if goal.what == "settle" || (goal.what == "pride" && this.isles[goal.i].pride == 1) {
            let due = this.isles[goal.i].due;
            for k in 0..2 {
                let g = l.makes[k];
                if l.shops[k] > 0 && due[g] != () && (this.hold[g] ?? 0) < due[g] && (l.stock[g] ?? 0.0) >= 1.0 && held_now(this.hold) < hold_size(this.room) { return ["spot", "load " + g]; }
            }
        }
        if (goal.what == "pride" && goal.i == this.here && l.pride == 0) { return ["spot", "plot pride"]; }
        // Something gets built at each island it calls on
        if !this.tip.built.contains(this.here) {
            this.tip.built.push(this.here);
            for p in ["shop1", "shop0", "hut0", "jetty"] { if level_of(l, p) < most_of(p) && this.coins >= price_of(l, p) { return ["spot", "plot " + p]; } }
        }
    }
    #{ act: ["spot", "sail"], aim: 0.9, rest: 0.8 }
}

/* ---- Pressing things ---- */

fn look_land(l) { camera(l.x, 10.6, l.z + 14.6, l.x, 0.0, l.z + 2.75, 40); }
fn look_sea() { let s = sin(this.yaw); let c = cos(this.yaw); camera(this.x - s * 11.0, 7.0, this.z + c * 11.0, this.x + s * 4.5, 0.4, this.z - c * 4.5, 47); }
fn find_plots() {
    let l = this.isles[this.here];
    look_land(l);
    this.places = [];
    for p in plots() { let at = plot_at(p, l); let s = on_screen(l.x + at[0], if p == "jetty" { 0.5 } else { 1.3 }, l.z + at[1]); this.places.push([s.x, s.y]); }
}

fn chart_scale() { if this.wide { this.chart_size * 0.5 } else { this.chart_size } }
fn on_chart(x, z) { let s = this.chart_scale(); [0.5 + (x - this.cx) * s, 0.635 + (z - this.cz) * s] }
fn open_chart() {
    this.mode = "chart"; this.sheet = ""; this.pick = -1; this.stick = (); this.pull = [0.0, 0.0];
    // As close as shows every island there is until there are many, then those around the boat
    let box = [9999.0, -9999.0, 9999.0, -9999.0]; let far = 0;
    for l in this.isles {
        if !l.found { far += 1; if far > 2 { continue; } }
        if this.isles.len() > 8 && distance(l.x, l.z, this.x, this.z) > 75.0 { continue; }
        box = [min(box[0], l.x), max(box[1], l.x), min(box[2], l.z), max(box[3], l.z)];
    }
    if box[1] < box[0] { box = [this.x - 60.0, this.x + 60.0, this.z - 60.0, this.z + 60.0]; }
    this.cx = (box[0] + box[1]) / 2.0; this.cz = (box[2] + box[3]) / 2.0;
    this.chart_size = limit(min(0.76 / max(box[1] - box[0], 1.0), 0.74 / max(box[3] - box[2], 1.0)), 0.0056, 0.0092);
    sound("tap");
}
// (An island nobody has found shows as a cloud, and only when it's next)
fn charted() { let all = []; let far = 0; for i in 0..this.isles.len() { let l = this.isles[i]; if !l.found { far += 1; if far > 2 { continue; } } let p = this.on_chart(l.x, l.z); if p[0] > 0.02 && p[0] < 0.98 && p[1] > 0.17 && p[1] < 1.13 { all.push(i); } } all }

fn spots() {
    if this.away != () { return card_spots([["take", "Collect"]]); }
    if this.talking() { return talk_spots(); }
    let all = [];
    if this.sheet == "find" { return card_spots([["shut", "Sail On"]]); }
    if this.sheet == "boats" { all = shop_spots(this.upgrades(), 1.1, 0.3); all.push(#{ id: "shut", x: 0.3, y: 1.44, w: 0.4, h: 0.12, label: "Close" }); return all; }
    if this.asking() { return this.caller_spots(); }
    if this.mode == "sea" {
        let near = this.near_isle();
        let caller = this.caller_button(0.862, 0.385); if caller != () { all.push(caller); }
        if this.ride != () { all.push(#{ id: "rider", x: 0.03, y: 0.25, w: 0.5, h: 0.09, label: "Sail " + content("people")[this.ride.who].who + " to " + this.isles[this.ride.to].name }); }
        if near >= 0 { all.push(#{ id: "ashore", x: 0.27, y: 1.285, w: 0.46, h: 0.13, label: "Go ashore on " + this.isles[near].name }); }
        all.push(#{ id: "chart", x: 0.03, y: 1.42, w: 0.15, h: 0.15, label: "Chart" });
        all.push(#{ id: "boats", x: 0.82, y: 1.42, w: 0.15, h: 0.15, label: "Your boats" });
        all.push(#{ id: "goal", x: 0.03, y: 0.13, w: 0.94, h: 0.1, label: "Sail to your goal: " + this.goal_now().says });
        return all;
    }
    if this.mode == "chart" {
        for i in this.charted() { let l = this.isles[i]; let p = this.on_chart(l.x, l.z); all.push(#{ id: "isle " + i, x: p[0] - 0.07, y: p[1] - 0.06, w: 0.14, h: 0.12, label: if l.found { l.name } else { "Something in the fog" } }); }
        let n = this.crew.len();
        all.push(#{ id: "who -1", x: 0.03, y: 1.17, w: 0.125, h: 0.105, label: "Sail yourself" });
        for k in 0..n { all.push(#{ id: "who " + k, x: chip_at(k)[0], y: chip_at(k)[1], w: 0.125, h: 0.105, label: "Boat " + (k + 1) + ", " + counted(this.crew[k].stops.len(), "stop") }); }
        all.push(#{ id: "shut", x: 0.03, y: 0.03, w: 0.24, h: 0.1, label: "Back to the sea" });
        all.push(#{ id: "wide", x: 0.85, y: 0.03, w: 0.12, h: 0.1, label: if this.wide { "Closer" } else { "See more" } });
        if this.pick >= 0 && this.crew[this.pick].stops.len() > 0 { all.push(#{ id: "clear", x: 0.72, y: 1.47, w: 0.25, h: 0.1, label: "Clear this round trip" }); }
        return all;
    }
    let l = this.isles[this.here];
    if this.plot != "" {
        if this.can_build(l) { all.push(#{ id: "build", x: 0.5, y: 1.285, w: 0.46, h: 0.13, label: "Build for " + counted(price_of(l, this.plot), "coin") }); }
        all.push(#{ id: "unplot", x: 0.03, y: 1.445, w: 0.3, h: 0.125, label: "Back to the crates" });
    } else {
        if l.put { for k in 0..2 { if l.shops[k] > 0 { let g = l.makes[k]; all.push(#{ id: "load " + g, x: 0.04 + k * 0.47, y: 1.265, w: 0.45, h: 0.15, label: "Load " + good_of(g).name + ", " + (l.stock[g] ?? 0.0).to_int() + " here" }); } } }
        let k = 0; for g in this.hold.keys() { if k < 4 { all.push(#{ id: "leave " + g, x: 0.03 + k * 0.143, y: 1.445, w: 0.135, h: 0.125, label: "Leave " + this.hold[g] + " " + good_of(g).name + " here" }); } k += 1; }
    }
    if !l.put { let k = 0; for g in l.due.keys() { all.push(#{ id: "due " + g, x: 0.04 + k * 0.313, y: 1.24, w: 0.3, h: 0.175, label: l.due[g] + " " + good_of(g).name + " needed. Who makes it?" }); k += 1; } }
    if l.put { let k = 0; for p in plots() { let at = this.places[k]; all.push(#{ id: "plot " + p, x: at[0] - 0.1, y: at[1] - 0.085, w: 0.2, h: if p == "jetty" { 0.12 } else { 0.18 }, label: plot_name(l, p) + ", level " + level_of(l, p) }); k += 1; } }
    all.push(#{ id: "sail", x: 0.62, y: 1.445, w: 0.35, h: 0.125, label: "Set sail" });
    all
}
fn can_build(l) { l.put && level_of(l, this.plot) < most_of(this.plot) }
fn chip_at(k) { let n = k + 1; [0.03 + (n % 7) * 0.136, 1.17 + (n / 7) * 0.115] }

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id == "caller later" { this.waits = true; }
    if this.caller_spot(id) { return "keep"; }
    let at = id.split(" ");
    switch at[0] {
        "rider" => { if this.ride != () { this.sail_to(this.ride.to); } }
        "take" => this.take_away(),
        "ashore" => this.come_ashore(this.near_isle()),
        "chart" => this.open_chart(),
        "boats" => { this.sheet = "boats"; sound("tap"); }
        "goal" => this.to_goal(),
        "up" => this.upgrade(id),
        "shut" => { if this.sheet != "" { this.sheet = ""; this.plot = ""; } else { this.mode = "sea"; } sound("tap"); }
        "wide" => { this.wide = !this.wide; sound("tap"); }
        "who" => { this.pick = parse_int(at[1]); sound("tap"); }
        "clear" => { this.crew[this.pick].stops = []; this.crew[this.pick].way = []; sound("tap"); }
        "isle" => { let i = parse_int(at[1]); if this.pick >= 0 { this.set_stop(this.pick, i); } else { this.sail_to(i); } }
        "sail" => this.set_sail(),
        "plot" => { this.plot = at[1]; sound("tap"); }
        "unplot" => { this.plot = ""; sound("tap"); }
        "build" => this.build(this.plot),
        "load" => this.load_up(at[1]),
        "leave" => this.leave_good(at[1]),
        "due" => this.who_makes(at[1]),
        _ => return false
    }
    "keep"
}
fn k_of(key) { if key == "C" { "c" } else { key } }
fn to_goal() {
    let g = this.goal_now();
    if g.what == "boats" { this.sheet = "boats"; sound("tap"); return; }
    if g.what == "route" { if this.crew.len() < g.n { this.sheet = "boats"; sound("tap"); } else { this.open_chart(); for k in 0..this.crew.len() { if this.crew[k].stops.len() < 2 { this.pick = k; } } } return; }
    let i = this.goal_isle();
    if i >= 0 { this.sail_to(i); return; }
    let to = this.goal_place();
    if to != () { this.sail_place(to[0], to[1]); }
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    let k = key.to_lower();
    if this.away != () { return false; }
    // (C opens the chart again once somebody was told to wait)
    if this.mode == "sea" && this.sheet == "" && (this.asking() || k != "c" || this.waits != true) && this.caller_key(k_of(key)) { if this.caller != () && !this.asking() { this.waits = true; } return true; }
    if this.asking() { return false; }
    if this.sheet != "" { if key == "Backspace" || key == "Escape" || k == "b" { this.sheet = ""; this.plot = ""; sound("tap"); return true; } return false; }
    if this.mode == "sea" {
        if is_steering(key) { return true; }
        if k == "e" { let i = this.near_isle(); if i >= 0 { this.come_ashore(i); } else { sound("no"); } return true; }
        if k == "c" { this.open_chart(); return true; }
        if k == "b" { this.sheet = "boats"; sound("tap"); return true; }
        if k == "g" { this.to_goal(); return true; }
        return false;
    }
    if key == "Backspace" || key == "Escape" || (this.mode == "chart" && k == "c") || (this.mode == "land" && k == "e") {
        if this.mode == "land" && this.plot != "" && k != "e" { this.plot = ""; sound("tap"); } else if this.mode == "land" { this.set_sail(); } else { this.mode = "sea"; sound("tap"); }
        return true;
    }
    if this.mode == "land" && k == "c" { let i = this.here; this.set_sail(); this.open_chart(); return true; }
    if this.mode == "chart" { let by = 24.0; switch k { "w" => this.cz -= by, "s" => this.cz += by, "a" => this.cx -= by, "d" => this.cx += by, _ => return false } return true; }
    false
}
fn on_press(x, y) {
    if this.talking() || this.away != () || this.sheet != "" { return false; }
    if this.mode == "chart" { this.drag = [x, y, this.cx, this.cz]; return true; }
    if this.mode != "sea" { return false; }
    this.tapped = [x, y, this.time]; this.stick_down(x, y);
    true
}
fn on_move(x, y) {
    if this.mode == "chart" && this.drag != () { let s = this.chart_scale(); this.cx = this.drag[2] - (x - this.drag[0]) / s; this.cz = this.drag[3] - (y - this.drag[1]) / s; return true; }
    if this.mode != "sea" { return false; }
    if this.tapped != () && distance(x, y, this.tapped[0], this.tapped[1]) > 0.03 { this.tapped = (); }
    this.stick_move(x, y);
    true
}
// A short tap sails there. One on an island goes ashore too.
fn on_release(x, y) {
    this.drag = ();
    let tap = this.tapped; this.tapped = ();
    this.stick_up();
    if this.mode != "sea" || tap == () || this.time - tap[2] > 0.5 { return true; }
    this.look_sea();
    let at = on_ground(x, y, 0);
    if at == () { let a = this.yaw + (x - 0.5) * 0.8; at = #{ x: this.x + sin(a) * 40.0, z: this.z - cos(a) * 40.0 }; }
    let far = distance(at.x, at.z, this.x, this.z);
    if far > 60.0 { at.x = this.x + (at.x - this.x) / far * 60.0; at.z = this.z + (at.z - this.z) / far * 60.0; }
    // (What stands up is pressed higher than its foot, so an island counts by where it's seen too)
    for i in 0..this.isles.len() {
        let l = this.isles[i];
        if !l.found || distance(l.x, l.z, this.x, this.z) > 60.0 { continue; }
        let s = on_screen(l.x, 1.5, l.z); let e = on_screen(l.x + cos(this.yaw) * l.r, 0.5, l.z + sin(this.yaw) * l.r);
        if s != () && e != () && distance(s.x, s.y, x, y) < max(abs(e.x - s.x) * 1.05, 0.05) { this.sail_to(i); return true; }
    }
    this.sail_place(at.x, at.z);
    true
}

/* ---- The sky ---- */

// The colors of the hour: sky above, sky below, and the sea. The day has long daylight and a short night.
fn hour_colors() {
    let keys = [[0.0, "dawn1", "dawn2", "sea2"], [0.1, "day1", "day2", "sea1"], [0.55, "day1", "day2", "sea1"], [0.68, "dusk1", "dusk2", "sea3"], [0.76, "dusk1", "dusk2", "sea3"], [0.84, "night1", "night2", "sea4"], [0.95, "night1", "night2", "sea4"], [1.0, "dawn1", "dawn2", "sea2"]];
    let k = 0; while k < 6 && this.day > keys[k + 1][0] { k += 1; }
    let a = keys[k]; let b = keys[k + 1]; let part = limit((this.day - a[0]) / (b[0] - a[0]), 0.0, 1.0);
    part = (part * 20.0).round() / 20.0;
    let all = []; for i in 1..4 { all.push(mix(a[i], b[i], part)); }
    if this.raining() { all[0] = mix(all[0], "#7d8ba6", 0.6); all[1] = mix(all[1], "#aab6c8", 0.6); all[2] = mix(all[2], "#50708c", 0.4); }
    all
}
fn dark() { this.day > 0.72 && this.day < 0.98 }

/* ---- Small helpers for solid things ---- */

fn bl(x, y, z, w, h, d, c) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, round: 0.05, color: c }); }
fn lamp3(x, y, z, s) { solid_ball(#{ x: x, y: y, z: z, w: s, h: s * 1.15, d: s, color: "glowy", look: "glow" }); put_can(x, y + s * 0.62, z, s * 0.62, s * 0.2, "iron", 0.4); put_can(x, y - s * 0.6, z, s * 0.6, s * 0.14, "iron"); }
fn crate3(x, y, z, s, turn) { solid_block(#{ x: x, y: y + s / 2.0, z: z, w: s, h: s, d: s, turn: turn, round: 0.03, color: "crate", look: "wood" }); }

/* ---- What stands on an island. Every model is made around 0, 0, 0, standing at 0. ---- */

// The workshop for each good, larger and busier with each level
fn shop_model(g, lv) {
    let n = min(lv, 3);
    let name = "shop " + g + n;
    if !model(name) { return name; }
    let many = n + 1;
    if ["cloth", "lantern", "glass", "treat", "bell", "star", "tea", "cake", "kite", "drum", "soup"].contains(g) {
        // A workshop indoors: a round house of goo, whose roof and sign tell what's made there
        let c = switch g { "cloth" => "clothc", "lantern" => "orange", "glass" => "glassc", "treat" => "rose", "bell" => "bellc", "star" => "violet", "tea" => "green", "cake" => "cakec", "kite" => "shallow", "drum" => "red", _ => "soupc" };
        put_can(0, 0.06, 0, 2.5, 0.14, "cream");
        put_can(0, 0.65, 0, 1.7, 1.2, "wall", 0.94);
        solid_ball(#{ x: 0, y: 1.2, z: 0, w: 2.25, h: 1.25, d: 2.25, color: c });
        for i in 0..7 { let a = i * 0.9; put_egg(sin(a) * 1.02, 1.08, cos(a) * 1.02, 0.34, 0.5, c); }
        solid_block(#{ x: 0, y: 0.45, z: 0.84, w: 0.46, h: 0.78, d: 0.1, round: 0.05, color: "wood", look: "wood" });
        for k in [-0.55, 0.55] { solid_block(#{ x: k, y: 0.66, z: 0.68, w: 0.3, h: 0.32, d: 0.08, turn: k * 70, round: 0.03, color: "glowy", look: "glow" }); }
        if n > 1 { put_can(0.6, 1.9, -0.35, 0.3, 0.8, "rock"); put_egg(0.6, 2.4, -0.35, 0.3, 0.26, "light"); }
        if n > 2 { put_can(-1.2, 0.5, 0.35, 0.8, 0.9, "wall"); put_egg(-1.2, 0.98, 0.35, 1.05, 0.6, c); }
        thing3(g, 0.0, 1.86, 0.1, 1.0);
        thing3(g, 1.15, 0.12, 0.75, 0.7); if n > 1 { thing3(g, -0.95, 0.12, 1.05, 0.62); }
        end_model(); return name;
    }
    switch g {
        "fruit" => { for i in 0..many { let a = i * 2.2 + 0.5; let far = if many == 1 { 0.0 } else { 0.8 }; let x = sin(a) * far; let z = cos(a) * far * 0.8; solid_tree(#{ x: x, y: 0, z: z, w: 1.35, h: 1.75, color: "leaves", trunk: "trunk", seed: i + 3 }); for k in 0..4 { put_egg(x + sin(k * 1.6 + i) * 0.5, 1.15 + (k % 2) * 0.28, z + 0.42 + (k % 2) * 0.1, 0.24, 0.24, if k % 2 == 0 { "orange" } else { "red" }); } } crate3(0.95, 0, 0.9, 0.5, 14); put_egg(0.88, 0.56, 0.9, 0.24, 0.24, "orange"); put_egg(1.06, 0.56, 0.95, 0.24, 0.24, "red"); }
        "rope" => { for i in 0..many { let x = (i - n * 0.5) * 0.85; put_can(x, 0.35, -0.2, 0.62, 0.6, "ropec"); for k in 0..3 { solid_can(#{ x: x, y: 0.14 + k * 0.2, z: -0.2, w: 0.7, h: 0.13, round: 0.06, color: mix("ropec", "brown", 0.25) }); } put_can(x, 0.78, -0.2, 0.12, 0.4, "wood"); } bl(0, 1.25, -0.6, 2.4, 0.12, 0.12, "wood"); for k in [-1.15, 1.15] { put_can(k, 0.62, -0.6, 0.14, 1.3, "wood"); } for i in 0..5 { put_can(-0.8 + i * 0.4, 1.0, -0.6, 0.07, 0.5, "ropec"); } thing3("rope", 0.7, 0, 0.8, 0.8); }
        "wool" => { for i in 0..many + 1 { let a = i * 1.7; let far = 0.25 + (i % 2) * 0.6; let x = sin(a) * far; let z = cos(a) * far; put_can(x, 0.2, z, 0.1, 0.4, "leaf"); for k in 0..4 { put_egg(x + sin(k * 1.57) * 0.18, 0.52 + (k % 2) * 0.14, z + cos(k * 1.57) * 0.18, 0.4, 0.38, "wooly"); } } thing3("wool", 0.95, 0, 0.85, 0.7); }
        "honey" => { for i in 0..many { let x = (i - n * 0.5) * 0.85; let z = (i % 2) * 0.5 - 0.3; bl(x, 0.16, z, 0.6, 0.12, 0.5, "wood"); for k in 0..4 { put_can(x, 0.32 + k * 0.19, z, 0.72 - abs(k - 0.8) * 0.13, 0.2, if k % 2 == 0 { "honeyc" } else { "gold" }); } put_egg(x, 0.46, z + 0.33, 0.16, 0.18, "dark"); } for i in 0..5 { put_egg(sin(i * 1.3) * 1.05, 0.12, cos(i * 1.3) * 0.95, 0.2, 0.18, ["rose", "light", "violet"][i % 3]); } thing3("honey", 0.85, 0, 0.85, 0.7); }
        "mushroom" => { for i in 0..many + 1 { let a = i * 1.9 + 0.4; let far = if i == 0 { 0.0 } else { 0.85 }; let s = if i == 0 { 1.35 } else { 0.7 + luck(i) * 0.3 }; let x = sin(a) * far; let z = cos(a) * far - 0.1; put_can(x, 0.35 * s, z, 0.38 * s, 0.7 * s, "cream", 0.8); solid_ball(#{ x: x, y: 0.75 * s, z: z, w: 1.0 * s, h: 0.62 * s, d: 1.0 * s, color: ["violet", "rose", "orange"][i % 3] }); for k in 0..4 { put_egg(x + sin(k * 1.6) * 0.3 * s, 0.92 * s, z + cos(k * 1.6) * 0.3 * s, 0.14 * s, 0.12 * s, "light"); } } }
        "crystal" => { solid_ball(#{ x: 0, y: 0.35, z: -0.35, w: 2.5, h: 2.3, d: 1.9, color: "darkrock", look: "rock" }); solid_ball(#{ x: 0, y: 0.45, z: 0.5, w: 1.0, h: 1.15, d: 0.4, color: "dark" }); lamp3(-0.62, 0.75, 0.72, 0.26); for i in 0..many + 2 { let x = -0.9 + i * 0.42; solid_block(#{ x: x, y: 0.28 + (i % 2) * 0.16, z: 0.75 - (i % 2) * 0.25, w: 0.2, h: 0.7 + (i % 3) * 0.24, d: 0.2, roll: (x * -16), turn: 45, color: ["gem", "#c79bff", "#7fd6ff"][i % 3], look: "glow" }); } }
        "pepper" => { for r in 0..2 { bl(0, 0.06, r * 0.8 - 0.4, 2.2, 0.14, 0.5, "brown"); for i in 0..many { let x = (i - n * 0.5) * 0.62; let z = r * 0.8 - 0.4; put_egg(x, 0.36, z, 0.5, 0.52, "leaf"); for k in 0..3 { solid_ball(#{ x: x + (k - 1) * 0.17, y: 0.36 + (k % 2) * 0.12, z: z + 0.22, w: 0.12, h: 0.3, d: 0.12, color: "pepperc" }); } } } }
        "ice" => { put_can(0, 0.08, 0, 2.5, 0.2, "light"); put_can(0, 0.14, 0, 2.1, 0.16, "ice"); for i in 0..many { let a = i * 1.7 + 2.2; solid_block(#{ x: sin(a) * 0.7, y: 0.44, z: cos(a) * 0.6, w: 0.55, h: 0.55, d: 0.55, turn: i * 27, round: 0.06, color: "ice", look: "jelly" }); } put_can(-0.9, 0.7, 0.7, 0.07, 1.0, "wood"); bl(-0.9, 1.2, 0.7, 0.5, 0.12, 0.1, "iron"); }
        _ => { for i in 0..many { let a = i * 1.9 + 0.3; let x = sin(a) * 0.72; let z = cos(a) * 0.6; solid_ball(#{ x: x, y: 0.12, z: z, w: 0.85, h: 0.34, d: 0.7, color: "roof6" }); solid_ball(#{ x: x, y: 0.46, z: z - 0.24, w: 0.85, h: 0.75, d: 0.22, tilt: -18, color: "roof6" }); put_egg(x, 0.34, z + 0.06, 0.3, 0.3, "pearlc"); } }
    }
    end_model(); name
}
// One of a good, to stand on a roof, in a crate, or by a door
fn thing3(g, x, y, z, s) {
    switch g {
        "cloth" => { for k in 0..3 { solid_can(#{ x: x, y: y + (0.14 + k * 0.2) * s, z: z, w: 0.24 * s, h: 0.8 * s, roll: 90, turn: k * 20, color: ["clothc", "rose", "gold"][k] }); } }
        "lantern" | "star" => { if g == "star" { solid_star(#{ x: x, y: y + 0.42 * s, z: z, w: 0.8 * s, h: 0.8 * s, d: 0.26 * s, color: "gold", look: "glow" }); } else { lamp3(x, y + 0.4 * s, z, 0.5 * s); } }
        "glass" => { put_egg(x, y + 0.26 * s, z, 0.52 * s, 0.52 * s, "glassc"); put_can(x, y + 0.62 * s, z, 0.2 * s, 0.34 * s, "glassc"); put_can(x, y + 0.8 * s, z, 0.3 * s, 0.08 * s, "light"); }
        "treat" => { put_can(x, y + 0.24 * s, z, 0.44 * s, 0.5 * s, "ropec", 1.9); put_egg(x, y + 0.62 * s, z, 0.56 * s, 0.5 * s, "rose"); put_egg(x, y + 0.9 * s, z, 0.4 * s, 0.36 * s, "wooly"); put_egg(x, y + 1.1 * s, z, 0.15 * s, 0.15 * s, "red"); }
        "bell" => { put_can(x, y + 0.36 * s, z, 0.66 * s, 0.56 * s, "bellc", 0.55); put_egg(x, y + 0.64 * s, z, 0.38 * s, 0.32 * s, "bellc"); put_can(x, y + 0.1 * s, z, 0.78 * s, 0.1 * s, "bellc"); put_egg(x, y + 0.03 * s, z, 0.18 * s, 0.18 * s, "brown"); }
        "soup" => { put_egg(x, y + 0.3 * s, z, 0.76 * s, 0.6 * s, "iron"); put_can(x, y + 0.54 * s, z, 0.62 * s, 0.08 * s, "soupc"); for k in 0..2 { put_egg(x + (k * 0.3 - 0.15) * s, y + (0.75 + k * 0.2) * s, z, 0.18 * s, 0.18 * s, "light"); } }
        "tea" => { put_egg(x, y + 0.3 * s, z, 0.62 * s, 0.52 * s, "green"); solid_can(#{ x: x + 0.38 * s, y: y + 0.36 * s, z: z, w: 0.13 * s, h: 0.36 * s, roll: -45, color: "green" }); put_egg(x, y + 0.6 * s, z, 0.16 * s, 0.14 * s, "gold"); }
        "cake" => { put_can(x, y + 0.16 * s, z, 0.8 * s, 0.3 * s, "cakec"); put_can(x, y + 0.42 * s, z, 0.55 * s, 0.26 * s, "cream"); put_egg(x, y + 0.63 * s, z, 0.18 * s, 0.18 * s, "red"); }
        "kite" => { solid_block(#{ x: x, y: y + 0.5 * s, z: z, w: 0.56 * s, h: 0.56 * s, d: 0.05, roll: 45, color: "rose" }); solid_block(#{ x: x, y: y + 0.5 * s, z: z + 0.03, w: 0.28 * s, h: 0.28 * s, d: 0.05, roll: 45, color: "gold" }); }
        "drum" => { put_can(x, y + 0.24 * s, z, 0.66 * s, 0.46 * s, "red"); put_can(x, y + 0.49 * s, z, 0.7 * s, 0.07 * s, "cream"); put_can(x, y + 0.03 * s, z, 0.7 * s, 0.07 * s, "gold"); }
        "rope" => { for k in 0..2 { solid_can(#{ x: x, y: y + (0.09 + k * 0.17) * s, z: z, w: (0.72 - k * 0.12) * s, h: 0.18 * s, round: 0.08, color: if k == 0 { "ropec" } else { mix("ropec", "light", 0.25) } }); } }
        "wool" => { for k in 0..4 { put_egg(x + sin(k * 1.57) * 0.16 * s, y + (0.24 + (k % 2) * 0.12) * s, z + cos(k * 1.57) * 0.16 * s, 0.4 * s, 0.38 * s, "wooly"); } }
        "honey" => { put_can(x, y + 0.24 * s, z, 0.5 * s, 0.46 * s, "honeyc"); put_can(x, y + 0.5 * s, z, 0.4 * s, 0.1 * s, "wood"); }
        "crystal" => { for k in 0..3 { solid_block(#{ x: x + (k - 1) * 0.18 * s, y: y + 0.3 * s, z: z, w: 0.16 * s, h: (0.7 - abs(k - 1) * 0.2) * s, d: 0.16 * s, turn: 45, roll: (1 - k) * 18, color: "gem", look: "glow" }); } }
        "mushroom" => { put_can(x, y + 0.18 * s, z, 0.2 * s, 0.36 * s, "cream"); put_egg(x, y + 0.42 * s, z, 0.56 * s, 0.38 * s, "rose"); }
        "pepper" => { for k in 0..3 { solid_ball(#{ x: x + (k - 1) * 0.17 * s, y: y + 0.24 * s, z: z, w: 0.17 * s, h: 0.46 * s, d: 0.17 * s, roll: (1 - k) * 16, color: "pepperc" }); } }
        "ice" => { solid_block(#{ x: x, y: y + 0.24 * s, z: z, w: 0.48 * s, h: 0.48 * s, d: 0.48 * s, turn: 24, round: 0.05, color: "ice", look: "jelly" }); }
        "pearl" => { put_egg(x, y + 0.2 * s, z, 0.38 * s, 0.38 * s, "pearlc"); put_egg(x + 0.24 * s, y + 0.13 * s, z + 0.12 * s, 0.26 * s, 0.26 * s, "pearlc"); }
        _ => { put_egg(x, y + 0.2 * s, z, 0.36 * s, 0.36 * s, "orange"); put_egg(x + 0.24 * s, y + 0.18 * s, z + 0.1 * s, 0.32 * s, 0.32 * s, "red"); }
    }
}
fn hut_model(roof, lv) {
    let name = "hut " + roof + lv;
    if model(name) {
        let s = 0.85 + lv * 0.07;
        put_can(0, 0.05, 0, 1.7 * s, 0.12, "cream");
        put_can(0, 0.45 * s, 0, 1.15 * s, 0.85 * s, "wall", 0.95);
        put_egg(0, 0.88 * s, 0, 1.6 * s, 0.95 * s, "roof" + roof);
        for i in 0..6 { let a = i * 1.047 + 0.3; put_egg(sin(a) * 0.72 * s, 0.78 * s, cos(a) * 0.72 * s, 0.26 * s, 0.4 * s, "roof" + roof); }
        solid_block(#{ x: 0, y: 0.34 * s, z: 0.56 * s, w: 0.34 * s, h: 0.58 * s, d: 0.1, round: 0.05, color: "wood", look: "wood" });
        solid_ball(#{ x: 0.36 * s, y: 0.52 * s, z: 0.46 * s, w: 0.2 * s, h: 0.22 * s, d: 0.12 * s, color: "glowy", look: "glow" });
        if lv > 1 { put_can(0.72, 0.3, -0.42, 0.7, 0.6, "wall"); put_egg(0.72, 0.62, -0.42, 0.95, 0.6, "roof" + roof); }
        if lv > 2 { put_can(0, 1.4 * s, 0, 0.62, 0.5, "wall"); put_egg(0, 1.72 * s, 0, 0.9, 0.62, "roof" + roof); solid_ball(#{ x: 0, y: 1.42 * s, z: 0.3, w: 0.18, h: 0.2, d: 0.1, color: "glowy", look: "glow" }); }
        if lv > 3 { put_can(0, 2.3, 0, 0.05, 0.6, "mastc"); solid_block(#{ x: 0.2, y: 2.5, z: 0, w: 0.38, h: 0.22, d: 0.03, color: "gold" }); for k in 0..4 { put_egg(-0.75 + k * 0.16, 0.14, 0.75 + (k % 2) * 0.1, 0.18, 0.18, ["rose", "gold", "violet", "light"][k]); } }
        end_model();
    }
    name
}
fn pride_model(what, state) {
    let name = "pride " + what + state;
    if !model(name) { return name; }
    if what == "Great Light" && state < 2 {
        put_can(0, 0.2, 0, 2.1, 0.4, "rock"); for i in 0..5 { put_can(0, 0.75 + i * 0.7, 0, 1.45 - i * 0.12, 0.7, if i % 2 == 0 { "#c9cfdd" } else { "#a8707c" }, 0.94); } put_can(0, 4.0, 0, 1.3, 0.14, "iron"); put_egg(0, 4.45, 0, 0.8, 0.8, "#56607c"); put_can(0, 5.0, 0, 1.1, 0.5, "#a8707c", 0.1);
        if state == 1 { for k in [-0.95, 0.95] { put_can(k, 1.8, 0.4, 0.1, 3.6, "wood"); } for k in 0..4 { bl(0, 0.8 + k * 0.85, 0.75, 2.1, 0.09, 0.4, "wood"); } }
        end_model(); return name;
    }
    if state == 0 { put_can(0, 0.05, 0, 1.7, 0.1, "sandy"); for i in 0..6 { put_egg(sin(i * 1.047) * 0.8, 0.1, cos(i * 1.047) * 0.8, 0.24, 0.2, "rock"); } end_model(); return name; }
    if state == 1 { put_can(0, 0.1, 0, 1.8, 0.2, "rock"); for k in [-0.7, 0.7] { put_can(k, 0.9, 0, 0.1, 1.7, "wood"); } for k in 0..3 { bl(0, 0.5 + k * 0.5, 0, 1.6, 0.08, 0.3, "wood"); } crate3(0.5, 0.2, 0.6, 0.4, 20); end_model(); return name; }
    switch what {
        "Fountain" => { put_can(0, 0.16, 0, 2.0, 0.32, "light"); put_can(0, 0.3, 0, 1.7, 0.1, "shallow"); put_can(0, 0.62, 0, 0.3, 0.8, "light"); put_can(0, 1.0, 0, 0.95, 0.12, "light", 1.3); put_can(0, 1.08, 0, 1.0, 0.06, "shallow"); put_egg(0, 1.32, 0, 0.36, 0.5, "shallow"); for i in 0..6 { let a = i * 1.047; solid_ball(#{ x: sin(a) * 0.55, y: 0.75, z: cos(a) * 0.55, w: 0.12, h: 0.7, d: 0.12, color: "shallow" }); } }
        "Yarn Tower" => { for i in 0..4 { let s = 1.35 - i * 0.24; put_egg(0, 0.5 + i * 0.72, 0, s, s * 0.95, ["rose", "clothc", "gold", "green"][i]); for k in 0..2 { solid_can(#{ x: 0, y: 0.5 + i * 0.72, z: 0, w: s * 1.02, h: 0.07, tilt: 30 - k * 60, roll: k * 40, round: 0.03, color: mix(["rose", "clothc", "gold", "green"][i], "light", 0.35) }); } } for k in [-1.0, 1.0] { solid_can(#{ x: k * 0.3, y: 3.1, z: 0, w: 0.09, h: 1.3, roll: k * -28, color: "wood" }); put_egg(k * 0.6, 3.68, 0, 0.2, 0.2, "gold"); } }
        "Lantern Tree" => { solid_can(#{ x: 0, y: 1.0, z: 0, w: 0.34, h: 2.0, top: 0.6, color: "trunk" }); for i in 0..7 { let a = i * 0.9; let far = 0.95 - (i % 2) * 0.3; let y = 1.5 + (i % 3) * 0.42; solid_block(#{ x: sin(a) * far * 0.5, y: y + 0.28, z: cos(a) * far * 0.5, w: 0.08, h: 0.08, d: far, turn: a * 57.3, color: "trunk" }); lamp3(sin(a) * far, y, cos(a) * far, 0.34); } lamp3(0, 2.45, 0, 0.46); }
        "Singing Stone" => { for i in 0..5 { let a = i * 1.256; solid_block(#{ x: sin(a) * 0.95, y: 0.5, z: cos(a) * 0.8, w: 0.4, h: 0.9 + (i % 2) * 0.4, d: 0.3, turn: a * 57.3, round: 0.12, color: "darkrock", look: "rock" }); } solid_block(#{ x: 0, y: 1.15, z: 0, w: 0.7, h: 2.2, d: 0.6, turn: 45, round: 0.1, color: "gem", look: "glow" }); }
        "Hot Springs" => { for i in 0..3 { let x = [-0.6, 0.65, 0.05][i]; let z = [0.2, 0.1, -0.6][i]; put_can(x, 0.12 + i * 0.12, z, 1.25, 0.26, "darkrock"); put_can(x, 0.22 + i * 0.12, z, 1.0, 0.14, "shallow"); } for k in 0..6 { solid_ball(#{ x: [-0.6, 0.65, 0.05][k % 3] + (k / 3) * 0.16, y: 0.6 + (k / 3) * 0.55 + (k % 3) * 0.12, z: [0.2, 0.1, -0.6][k % 3], w: 0.42 + (k / 3) * 0.16, h: 0.5, d: 0.4, color: fade("foam", 0.32 - (k / 3) * 0.12), look: "glow" }); } }
        "Ice Slide" => { put_can(-0.7, 0.9, -0.4, 0.8, 1.8, "ice", 0.8); put_egg(-0.7, 1.95, -0.4, 1.05, 0.7, "roof5"); solid_block(#{ x: 0.25, y: 0.75, z: 0.1, w: 1.9, h: 0.14, d: 0.6, roll: -36, turn: -20, color: "ice", look: "jelly" }); }
        "Shell Stage" => { put_can(0, 0.14, 0.1, 2.1, 0.28, "cream"); for i in 0..7 { let a = (i - 3) * 0.42; solid_ball(#{ x: sin(a) * 0.72, y: 0.75 + cos(a) * 0.62, z: -0.4, w: 0.5, h: 1.5, d: 0.3, roll: a * -57.3, color: if i % 2 == 0 { "roof6" } else { "pearlc" } }); } put_egg(0, 0.4, 0.3, 0.3, 0.3, "gold"); }
        _ => { put_can(0, 0.2, 0, 2.1, 0.4, "rock"); for i in 0..5 { put_can(0, 0.75 + i * 0.7, 0, 1.45 - i * 0.12, 0.7, if i % 2 == 0 { "light" } else { "red" }, 0.94); } put_can(0, 4.0, 0, 1.3, 0.14, "iron"); solid_ball(#{ x: 0, y: 4.45, z: 0, w: 0.85, h: 0.9, d: 0.85, color: "glowy", look: "glow" }); put_can(0, 5.0, 0, 1.1, 0.5, "red", 0.1); }
    }
    end_model(); name
}

fn look_about(look) {
    switch look {
        "wool" => #{ top: "woolg", side: "sand", leaves: "leaves2", roof: 0 },
        "wax" => #{ top: "waxg", side: "sand", leaves: "leaves3", roof: 2 },
        "hollow" => #{ top: "hollowg", side: "rock", leaves: "leaves4", roof: 3 },
        "ember" => #{ top: "emberg", side: "darkrock", leaves: "leaves5", roof: 4 },
        "frost" => #{ top: "frostg", side: "snowsand", leaves: "leaves6", roof: 5 },
        "reef" => #{ top: "reefg", side: "sand", leaves: "leaves7", roof: 6 },
        "light" => #{ top: "lightg", side: "snowsand", leaves: "leaves", roof: 7 },
        _ => #{ top: "meadow", side: "sand", leaves: "leaves", roof: 1 }
    }
}
// The whole island as one thing, made again when something on it is built
fn isle_model(i, l) {
    let a = look_about(l.look);
    let shops = []; let huts = [];
    for k in 0..2 { shops.push(if l.shops[k] > 0 { shop_model(l.makes[k], l.shops[k]) } else { "" }); huts.push(if l.huts[k] > 0 { hut_model(a.roof, l.huts[k]) } else { "" }); }
    let pride = if l.put { pride_model(l.pride_name, l.pride) } else { "" };
    let version = l.shops[0] + l.shops[1] * 6 + l.huts[0] * 36 + l.huts[1] * 180 + l.pride * 900 + l.jetty * 2700 + if l.put { 13500 } else { 0 };
    let name = "isle " + i;
    if !model(name, version) { return name; }
    let r = l.r;
    // Its shore is a few rounds of sand, and its lawn a few rounds of grass
    for k in 0..5 {
        let q = k * 1.2566 + luck(i * 5 + 1) * 3.0; let far = if k == 0 { 0.0 } else { r * 0.24 }; let w = if k == 0 { r * 2.0 } else { r * (1.3 + luck(i * 7 + k) * 0.22) };
        solid_can(#{ x: sin(q) * far, y: -0.05 - k * 0.012, z: cos(q) * far, w: w, h: 1.0, top: 0.93, round: 0.22, color: a.side, look: if l.look == "ember" || l.look == "hollow" { "rock" } else { "plain" } });
        solid_can(#{ x: sin(q) * far, y: 0.42 - k * 0.012, z: cos(q) * far, w: w * 0.86, h: 0.66, round: 0.16, color: a.top, look: if l.look == "ember" { "rock" } else if l.look == "frost" { "plain" } else { "grass" } });
    }
    let g = ground();
    // Its back is higher, with something you know it by from far off
    switch l.look {
        "ember" => { solid_can(#{ x: 0, y: g + 1.3, z: -4.4, w: 4.6, h: 2.9, top: 0.42, round: 0.1, color: "darkrock", look: "rock" }); solid_can(#{ x: 0, y: g + 2.72, z: -4.4, w: 1.7, h: 0.2, color: "lava", look: "glow" }); for k in 0..3 { solid_ball(#{ x: -0.5 + k * 0.5, y: g + 2.0 - (k % 2) * 0.5, z: -3.35 + (k % 2) * 0.35, w: 0.24, h: 1.3, d: 0.24, tilt: -28, color: "lava", look: "glow" }); } }
        "hollow" => { solid_ball(#{ x: -1.8, y: g + 0.3, z: -4.0, w: 3.6, h: 3.8, d: 2.6, color: "darkrock", look: "rock" }); solid_ball(#{ x: 1.7, y: g + 0.2, z: -4.2, w: 3.0, h: 2.8, d: 2.4, color: "rock", look: "rock" }); }
        "frost" => { for k in 0..3 { solid_can(#{ x: [-1.9, 0.6, 2.4][k], y: g + [1.2, 1.7, 0.9][k], z: -4.1 - (k % 2) * 0.4, w: [2.6, 3.0, 2.0][k], h: [2.4, 3.4, 1.8][k], top: 0.05, round: 0.1, color: if k == 1 { "ice" } else { "light" } }); } }
        "reef" => { for k in 0..6 { let x = -3.0 + k * 1.2; for m in 0..3 { solid_can(#{ x: x + (m - 1) * 0.22, y: g + 0.6 + (m % 2) * 0.3, z: -3.9 + abs(x) * 0.25, w: 0.26, h: 1.3 + luck(k + m) * 0.7, roll: (1 - m) * 24, round: 0.12, color: ["rose", "orange", "violet"][k % 3] }); } } }
        "wool" => { for k in 0..4 { let x = -2.4 + k * 1.6; for m in 0..4 { put_egg(x + sin(m * 1.57) * 0.45, g + 0.55 + (m % 2) * 0.4, -4.0 + cos(m * 1.57) * 0.4, 1.15, 1.05, if k % 2 == 0 { "wooly" } else { "#ffe3f0" }); } } }
        "light" => { solid_can(#{ x: 0, y: g + 0.4, z: -2.4, w: 4.4, h: 1.0, top: 0.86, round: 0.2, color: "rock", look: "rock" }); }
        _ => { solid_ball(#{ x: -1.4, y: g - 0.2, z: -3.9, w: 4.4, h: 2.4, d: 2.8, color: a.top, look: "grass" }); solid_ball(#{ x: 2.0, y: g - 0.2, z: -3.8, w: 3.4, h: 1.7, d: 2.4, color: a.top, look: "grass" }); }
    }
    let trees = if l.look == "ember" || l.look == "reef" { 4 } else { 8 };
    for k in 0..trees {
        let q = 1.75 + k * 2.8 / (trees - 1) ; let far = r * (0.72 + luck(i * 3 + k) * 0.1);
        let s = 0.85 + luck(i + k * 2) * 0.4;
        solid_tree(#{ x: sin(q) * far, y: g - 0.05, z: cos(q) * far, w: 1.25 * s, h: 1.9 * s, color: a.leaves, trunk: "trunk", seed: i * 11 + k + 1, kind: if l.look == "frost" { "pine" } else { "leafy" } });
    }
    for k in 0..9 { let q = luck(i * 13 + k) * 6.28; let far = r * (0.3 + luck(k * 5 + i) * 0.45); put_egg(sin(q) * far, g + 0.05, cos(q) * far, 0.2, 0.18, if k % 3 == 2 { "rock" } else { ["rose", "gold", "light"][k % 3] }); }
    // Paths of pale stones between the plots
    let stones = if l.look == "frost" { "#9fc6e6" } else { "cream" };
    if l.put { for k in 0..11 { let z = -0.7 + k * 0.52; solid_can(#{ x: sin(k * 1.9) * 0.12, y: g + 0.02, z: z, w: 0.56, h: 0.09, round: 0.04, color: stones }); } for side in [-1.0, 1.0] { for k in 0..3 { solid_can(#{ x: side * (0.6 + k * 0.55), y: g + 0.02, z: 0.45 + (k % 2) * 0.1, w: 0.44, h: 0.08, round: 0.04, color: stones }); } } }
    for k in 0..2 {
        let p = plot_at("shop" + k, l); if shops[k] != "" { solid_model(shops[k], #{ x: p[0], y: g, z: p[1] }); } else if l.put { empty_plot(p, g); }
        let h = plot_at("hut" + k, l); if huts[k] != "" { solid_model(huts[k], #{ x: h[0], y: g, z: h[1], turn: if k == 0 { 14 } else { -14 } }); } else if l.put { empty_plot(h, g); }
    }
    if pride != "" { let lift = if l.look == "light" { 0.85 } else { 0.0 }; solid_model(pride, #{ x: 0, y: g + lift, z: -2.0 }); }
    // The jetty, or a pole with a flag until there is one
    if l.put {
        let long = 2.4 + l.jetty * 0.2;
        for k in 0..(long / 0.36).to_int() { solid_block(#{ x: 0, y: 0.52, z: r - 0.55 + k * 0.36, w: 1.3 + l.jetty * 0.1, h: 0.12, d: 0.31, round: 0.03, color: if k % 2 == 0 { "plank" } else { "plank2" }, look: "wood" }); }
        for k in 0..3 { for side in [-0.66, 0.66] { solid_can(#{ x: side * (1.0 + l.jetty * 0.08), y: 0.2, z: r - 0.3 + k * 1.05, w: 0.18, h: 1.3, round: 0.03, color: "wood", look: "wood" }); } }
        lamp3(0.66, 1.1, r + 1.8, 0.3);
        for k in 0..2 { if shops[k] != "" { crate3(-0.95 - k * 0.05 + k * 1.95, g - 0.05, r - 1.35, 0.6, 12 - k * 20); thing3(l.makes[k], -0.95 + k * 1.9, g + 0.5, r - 1.35, 0.62); } }
        for k in 0..l.jetty { crate3(1.5 + (k % 2) * 0.55, g - 0.05 + (k / 2) * 0.5, r - 1.9, 0.5, k * 9); }
    } else {
        put_can(0.9, g + 0.9, 2.6, 0.08, 1.8, "wood"); solid_block(#{ x: 1.25, y: g + 1.55, z: 2.6, w: 0.7, h: 0.42, d: 0.04, color: "rose" });
        solid_can(#{ x: -1.3, y: g + 0.62, z: 0.8, w: 1.9, h: 1.3, top: 0.05, round: 0.02, color: "roof" + a.roof }); solid_can(#{ x: 0.5, y: g + 0.1, z: 1.0, w: 0.5, h: 0.12, color: "fire", look: "glow" });
    }
    end_model();
    name
}
fn empty_plot(p, g) { put_can(p[0], g + 0.03, p[1], 1.5, 0.08, "sandy"); for k in 0..4 { put_can(p[0] + sin(k * 1.57 + 0.78) * 0.7, g + 0.2, p[1] + cos(k * 1.57 + 0.78) * 0.7, 0.09, 0.36, "wood"); } }

/* ---- Boats ---- */

fn boat_model(hull, sails, room) {
    let name = "boat " + hull + "-" + sails + "-" + room;
    if model(name) {
        // Its bow points along Z, and the sea is at 0
        solid_ball(#{ x: 0, y: 0.28, z: 0.1, w: 1.5, h: 1.15, d: 3.3, color: hull });
        solid_ball(#{ x: 0, y: 0.52, z: 0.1, w: 1.58, h: 0.5, d: 3.4, color: "sail" });
        solid_ball(#{ x: 0, y: 0.66, z: 0.05, w: 1.28, h: 0.42, d: 2.8, color: "plank", look: "wood" });
        solid_ball(#{ x: 0, y: 0.78, z: 1.62, w: 0.3, h: 0.5, d: 0.44, tilt: -30, color: hull });
        put_can(0, 1.75, 0.45, 0.12, 2.2 + sails * 0.12, "mastc");
        let h = 1.5 + sails * 0.1; let w = 1.45 + sails * 0.13;
        // A sail with a belly: strips that curve forward
        for k in 0..5 { let v = (k - 2) / 2.0; solid_block(#{ x: 0, y: 1.95 + v * h * 0.4, z: 0.62 + (1.0 - v * v) * 0.3, w: w * (1.0 - (k * 0.05)), h: h * 0.27, d: 0.07, tilt: v * -24, round: 0.03, color: if k % 2 == 0 { "sail" } else { mix("sail", hull, 0.55) } }); }
        solid_can(#{ x: 0, y: 1.92 + h * 0.5, z: 0.5, w: 0.09, h: w * 1.05, roll: 90, color: "mastc" }); solid_can(#{ x: 0, y: 1.9 - h * 0.5, z: 0.55, w: 0.09, h: w * 1.1, roll: 90, color: "mastc" });
        for k in 0..min(room, 4) { crate3([-0.3, 0.3, 0.0, 0.0][k], [0.72, 0.72, 1.06, 0.72][k], [-0.95, -0.95, -0.95, -1.3][k], 0.38, k * 12); }
        lamp3(0, 1.15, 1.72, 0.24);
        end_model();
    }
    name
}
// Foam: thin streaks along Z that taper off, and flecks between them, fewer, shorter, and paler with each step of age from 0 to 4
fn foam_model(kind, old) {
    let name = "foam " + kind + old;
    if model(name) {
        let n = [13, 12, 10, 7, 5][old]; let pale = [0.5, 0.42, 0.32, 0.21, 0.11][old];
        let spread = if kind == 3 { 0.85 } else { 0.3 + old * 0.09 };
        for k in 0..n {
            let q = kind * 17 + old * 5 + k * 3;
            solid_ball(#{ x: (luck(q) - 0.5) * spread, y: 0.0, z: (luck(q + 40) - 0.5) * 0.9, w: 0.03 + luck(q + 9) * 0.055, h: 0.03, d: if k % 3 == 2 { 0.1 + luck(q + 21) * 0.14 } else { (0.4 + luck(q + 21) * 0.8) * (1.0 - old * 0.12) }, turn: (luck(q + 5) - 0.5) * 16.0, color: fade("foam", pale) });
        }
        end_model();
    }
    name
}
fn hull_of(k) { ["hull1", "hull2", "hull3", "hull4", "hull5"][k % 5] }
fn flag_of(k) { ["star", "heart", "moon", "leaf", "bolt", "crown", "gem", "flower", "shield", "drop", "sun", "club"][k % 12] }

fn draw_boats() {
    let bob = wave(1.3, 0.0) * 0.07;
    let lean = limit(turn_to(this.yaw, this.head) * 9.0, -12.0, 12.0);
    let turn = 180.0 - this.head * deg();
    solid_model(boat_model("hull", this.sails, max(this.room, if held_now(this.hold) > 0 { 1 } else { 0 })), #{ x: this.x, y: bob - 0.05, z: this.z, turn: turn, tilt: wave(0.9, 1.0) * 2.5 - this.pace * 0.35, roll: lean + wave(1.1, 2.0) * 2.0 });
    solid_goo(#{ name: "sailor", x: this.x - sin(this.head) * 0.5, y: 0.78 + bob, z: this.z + cos(this.head) * 0.5, size: 0.86, turn: turn, color: "hero", mood: if this.swim != () { "joy" } else { "happy" }, wears: ["scarf"] });
    // Whoever rides along sits beside the sailor
    if this.ride != () { let who = content("people")[this.ride.who]; solid_goo(#{ name: "rider", x: this.x + sin(this.head) * 0.35 + cos(this.head) * 0.52, y: 0.74 + bob, z: this.z - cos(this.head) * 0.35 + sin(this.head) * 0.52, size: 0.6, turn: turn, color: who.color, mood: "joy", wears: who.wears }); }
    for k in 0..this.crew.len() {
        let b = this.crew[k];
        if distance(b.x, b.z, this.x, this.z) > 52.0 { continue; }
        this.draw_crew(b, k);
    }
}
fn draw_crew(b, k) {
    let up = wave(1.2, k * 1.7) * 0.07; let t = b.turn / deg();
    solid_model(boat_model(hull_of(k), min(this.sails, 3), 1), #{ x: b.x, y: up - 0.05, z: b.z, turn: b.turn, roll: wave(1.0, k * 2.0) * 3.0, size: 0.84 });
    solid_goo(#{ name: "crew" + k, x: b.x - sin(t) * 0.42, y: 0.66 + up, z: b.z - cos(t) * 0.42, size: 0.7, turn: b.turn, color: ["g_tansy", "g_ember", "g_murmur", "g_coral", "g_shiver"][k % 5], mood: "happy", wears: [["beanie", "straw_hat", "bow", "headphones", "flowers"][k % 5]] });
    if b.stops.len() > 1 && b.wait <= 0.0 { for m in 0..4 { let far = 1.5 + m * 0.95; for side in [-1.0, 1.0] { let out = 0.4 + m * 0.2; solid_model(foam_model((m + if side > 0.0 { 1 } else { 0 }) % 3, m), #{ x: b.x - sin(t) * far + cos(t) * out * side, y: 0.03, z: b.z - cos(t) * far - sin(t) * out * side, turn: b.turn - 11.0 * side }); } } }
}

/* ---- Odd things out at sea ---- */

fn draw_find(f) {
    let kind = find_about(f.n).kind;
    let name = "find " + kind;
    if kind == "whale" {
        solid_goo(#{ name: name, x: f.x, y: -0.5 + wave(0.6, 0) * 0.15, z: f.z, w: 5.4, h: 3.2, turn: 25, color: "#6f9be8", mood: "asleep", foot: 0, clear: 0.2 });
        let up = (this.time * 0.35) % 1.0; for k in 0..3 { solid_ball(#{ x: f.x + 0.4 + k * 0.3 * up, y: 2.6 + up * (1.6 + k * 0.4), z: f.z, size: 0.25 + up * 0.5, color: fade("foam", 0.7 * (1.0 - up)) }); }
        return;
    }
    let hulk = if kind == "wreck" { boat_model("plank2", 1, 0) } else { "" };
    if model(name) {
        switch kind {
            "arch" => { for k in 0..9 { let a = (k - 4) * 0.37; solid_block(#{ x: sin(a) * 3.0, y: cos(a) * 3.6 - 0.1, z: 0, w: 1.75 + (k % 2) * 0.2, h: 1.35, d: 1.7 + (k % 3) * 0.25, roll: a * -57.3, round: 0.24, color: "rock", look: "rock" }); } solid_ball(#{ x: 0.1, y: 4.1, z: 0, w: 2.6, h: 0.8, d: 1.7, color: "leaves", look: "grass" }); solid_ball(#{ x: -1.8, y: 3.3, z: 0.1, w: 1.5, h: 0.7, d: 1.4, color: "leaves", look: "grass" }); for side in [-3.2, 3.2] { solid_ball(#{ x: side, y: 0, z: 0, w: 2.6, h: 1.4, d: 2.4, color: "rock", look: "rock" }); } }
            "duck" => { solid_ball(#{ x: 0, y: 0.9, z: 0, w: 3.6, h: 2.4, d: 4.4, color: "gold" }); put_egg(0, 2.9, 1.1, 2.2, 2.1, "gold"); solid_ball(#{ x: 0, y: 2.7, z: 2.25, w: 1.1, h: 0.4, d: 0.9, color: "orange" }); for k in [-0.55, 0.55] { put_egg(k, 3.25, 1.98, 0.42, 0.5, "light"); put_egg(k, 3.25, 2.16, 0.24, 0.3, "dark"); solid_ball(#{ x: k * 3.2, y: 1.2, z: -0.3, w: 0.7, h: 1.3, d: 2.2, tilt: 15, color: "#ffb520" }); } }
            "tower" => { solid_can(#{ x: 0, y: 1.0, z: 0, w: 2.6, h: 3.4, roll: 8, color: "rock", look: "stone" }); solid_can(#{ x: -0.45, y: 3.6, z: 0, w: 3.4, h: 2.2, top: 0.03, roll: 8, color: "roof3" }); solid_ball(#{ x: 0.0, y: 1.9, z: 1.2, w: 0.7, h: 0.9, d: 0.3, color: "glowy", look: "glow" }); solid_ball(#{ x: 0.9, y: -0.1, z: 1.2, w: 2.2, h: 0.8, d: 1.6, color: "rock", look: "rock" }); }
            "teapot" => { put_egg(0, 1.2, 0, 3.6, 2.9, "rose"); put_can(0, 2.6, 0, 1.6, 0.24, "light"); put_egg(0, 2.95, 0, 0.5, 0.5, "gold"); solid_can(#{ x: 2.15, y: 1.7, z: 0, w: 0.6, h: 1.8, roll: -42, top: 0.7, color: "rose" }); for k in 0..6 { let a = k * 0.52 - 1.3; put_egg(-1.9 - cos(a) * 0.8, 1.35 + sin(a) * 0.9, 0, 0.42, 0.42, "light"); } for k in 0..7 { put_egg(sin(k * 0.45 - 1.35) * 1.72, 1.3, cos(k * 0.45 - 1.35) * 1.72, 0.32, 0.32, "light"); } }
            "wreck" => { solid_model(hulk, #{ x: 0, y: 0.35, z: 0, turn: 62, tilt: -20, roll: 20, size: 1.75 }); solid_ball(#{ x: 1.2, y: -0.05, z: 1.1, w: 4.6, h: 0.9, d: 3.0, color: "sand" }); put_egg(1.9, 0.45, 1.4, 0.5, 0.45, "rock"); crate3(2.3, 0.3, 0.8, 0.6, 25); }
            "shell" => { for k in 0..9 { let a = (k - 4) * 0.3; solid_ball(#{ x: sin(a) * 1.7, y: 0.6 + cos(a) * 1.7, z: 0, w: 0.85, h: 3.4, d: 0.9, roll: a * -57.3, color: if k % 2 == 0 { "roof6" } else { "pearlc" } }); } put_egg(0, 0.3, 0.6, 2.4, 1.0, "roof6"); put_egg(0, 1.0, 1.1, 0.9, 0.9, "pearlc"); }
            _ => { solid_ball(#{ x: 0, y: 0, z: 0, w: 4.2, h: 1.0, d: 3.2, color: "sand" }); solid_block(#{ x: 0, y: 1.9, z: 0, w: 1.7, h: 2.9, d: 0.3, round: 0.06, color: "cream" }); solid_block(#{ x: 0, y: 1.85, z: 0.08, w: 1.3, h: 2.6, d: 0.3, round: 0.05, color: "red" }); put_egg(0.42, 1.8, 0.3, 0.2, 0.2, "gold"); solid_block(#{ x: 0, y: 0.52, z: 0.9, w: 1.3, h: 0.08, d: 0.7, round: 0.03, color: "violet" }); }
        }
        end_model();
    }
    solid_model(name, #{ x: f.x, y: if kind == "duck" || kind == "teapot" { wave(0.7, f.n) * 0.15 } else { 0.0 }, z: f.z, turn: if kind == "duck" { 30.0 + wave(0.2, 0) * 20.0 } else { f.n * 23.0 % 50.0 - 25.0 }, roll: if kind == "duck" { wave(0.8, 2.0) * 4.0 } else { 0.0 } });
}

/* ---- The scene ---- */

fn draw_island(i, near) {
    let l = this.isles[i];
    let cloud = glide("fog " + i, if l.found { 0.0 } else { 1.0 });
    if cloud < 0.9 {
        solid_can(#{ x: l.x, y: 0.0, z: l.z, w: l.r * 2.95 + wave(0.8, i) * 0.2, h: 0.06, color: fade("shallow", 0.5) });
        solid_can(#{ x: l.x, y: 0.01, z: l.z, w: l.r * 2.32 + wave(0.9, i + 1.0) * 0.3, h: 0.08, color: fade("foam", 0.6) });
        solid_model(isle_model(i, l), #{ x: l.x, y: 0, z: l.z });
        if l.put || near {
            let p = content("people")[l.who]; let hop = if l.joy > 0.8 { abs(wave(2.2, i)) * 0.12 } else { 0.0 };
            solid_goo(#{ name: "who " + i, x: l.x + 1.25, y: ground() + hop, z: l.z + 1.1, size: 1.15, turn: if near { -8 } else { atan(this.x - l.x, this.z - l.z) * deg() }, color: p.color, mood: if l.put && l.joy < 0.5 { "worried" } else { p.mood ?? "happy" }, eyes: p.eyes ?? "round", wears: p.wears ?? [] });
        }
        if l.put && near {
            // Everyone else goes about their day, more of them with every hut
            for k in 0..min(folks(l), 5) { let q = this.time * (0.16 + k * 0.02) + k * 1.3; let far = 1.5 + (k % 3) * 0.5; solid_goo(#{ name: "folk " + i + k, x: l.x + sin(q) * far, y: ground() + abs(wave(3.4, k)) * 0.1, z: l.z + 0.9 + cos(q) * far * 0.5, size: 0.58, turn: (q + 1.57) * deg(), color: ["g_tansy", "g_bobbin", "g_ember", "g_shiver", "g_coral"][(k + i) % 5], mood: if l.joy < 0.5 { "worried" } else { "joy" } }); }
        }
        if l.look == "ember" { for k in 0..3 { let up = (this.time * 0.22 + k * 0.33) % 1.0; solid_ball(#{ x: l.x + up * 0.8, y: 3.8 + up * 2.6, z: l.z - 4.4, size: 0.5 + up * 0.9, color: fade("fog", 0.6 * (1.0 - up)) }); } }
        if l.look == "light" && l.pride == 2 && this.dark() { for side in [0.0, 180.0] { let q = this.time * 0.5; solid_can(#{ x: l.x + sin(q) * 5.5 * if side > 0.0 { -1.0 } else { 1.0 }, y: 6.1, z: l.z - 2.0 + cos(q) * 5.5 * if side > 0.0 { -1.0 } else { 1.0 }, w: 0.8, h: 11.0, tilt: 90, turn: q * deg(), color: fade("glowy", 0.3) }); } }
    }
    if cloud > 0.03 {
        // A bank of fog: puffs the color of the air, lower and thinner toward its edge
        let air = this.hour_colors()[1];
        for k in 0..18 {
            let ring = if k < 5 { 0 } else if k < 11 { 1 } else { 2 };
            let q = k * [1.257, 1.047, 0.898][ring] + ring * 0.4; let far = ([2.2, 5.2, 7.8][ring] + luck(k + i) * 0.8) * (1.0 + (1.0 - cloud) * 0.9);
            let s = ([4.6, 4.2, 3.2][ring] + luck(k * 3 + i) * 1.5) * cloud;
            solid_ball(#{ x: l.x + sin(q) * far + wave(0.22, k) * 0.5, y: [3.0, 1.5, 0.5][ring] + luck(k + 4) * 0.7, z: l.z + cos(q) * far, w: s * 1.25, h: s * 0.8, d: s, color: fade(mix(air, "light", 0.25 + luck(k) * 0.35), [0.85, 0.6, 0.34][ring]), look: "glow" });
        }
    }
}

fn draw_world(see) {
    let c = this.hour_colors();
    sky(c[0], c[1]);
    haze(c[1], see * 0.45, see);
    solid_block(#{ x: this.x, y: -1.0, z: this.z, w: 170, h: 2.0, d: 170, color: c[2], look: "water", flow: this.time * 0.22 });
}

fn draw_sea() {
    this.look_sea();
    let see = 62.0 + this.lamp * 5.0;
    this.draw_world(see);
    let fx = sin(this.yaw); let fz = 0.0 - cos(this.yaw);
    for i in 0..this.isles.len() {
        let dx = this.isles[i].x - this.x; let dz = this.isles[i].z - this.z;
        if abs(dx) > see || abs(dz) > see || dx * fx + dz * fz < -12.0 { continue; }
        this.draw_island(i, distance(0, 0, dx, dz) < 15.0);
    }
    for f in this.finds { let dx = f.x - this.x; let dz = f.z - this.z; if abs(dx) < see && abs(dz) < see && dx * fx + dz * fz > -8.0 { draw_find_at(f, this.time); } }
    for t in this.litter { let dx = t[0] - this.x; let dz = t[1] - this.z; let on = dx * fx + dz * fz; if on < -6.0 || on > 46.0 { continue; } solid_model(litter_model(t[2]), #{ x: t[0], y: wave(0.9, t[3]) * 0.07, z: t[1], turn: t[3] % 360, roll: wave(0.8, t[3] + 2) * if t[2] == 2 { 7.0 } else { 0.0 } }); }
    this.draw_boats();
    // The wake spreads into a V of thin streaks that break up as they fade, with churned water between them at the stern
    for w in this.wake {
        let old = w[2] / 1.9; let fine = min((old * 5.0).to_int(), 4); let turn = 180.0 - w[3] * deg();
        for side in [-1.0, 1.0] { let out = 0.45 + w[2] * 1.15; let n = (w[4] + if side > 0.0 { 1 } else { 0 }) % 3; solid_model(foam_model(n, fine), #{ x: w[0] + cos(w[3]) * out * side, y: 0.03, z: w[1] + sin(w[3]) * out * side, turn: turn + 11.0 * side }); }
        if old < 0.5 { solid_model(foam_model(3, fine), #{ x: w[0], y: 0.03, z: w[1], turn: turn }); }
    }
    for f in this.floats {
        let y = wave(1.4, f.x) * 0.1;
        switch f.kind { 0 => { crate3(f.x, y - 0.2, f.z, 0.9, f.x * 20.0); put_egg(f.x, y + 0.75, f.z, 0.36, 0.36, "orange"); } 1 => { solid_can(#{ x: f.x, y: y + 0.2, z: f.z, w: 0.5, h: 0.9, roll: 62, turn: f.x * 30.0, round: 0.1, color: "glassc" }); put_egg(f.x, y + 0.2, f.z, 0.34, 0.34, "cream"); } _ => { solid_can(#{ x: f.x, y: y + 0.2, z: f.z, w: 0.85, h: 1.1, roll: 90, turn: f.x * 30.0, round: 0.12, color: "plank", look: "wood" }); put_egg(f.x, y + 0.72, f.z, 0.4, 0.4, "gold"); } }
        solid_can(#{ x: f.x, y: 0.0, z: f.z, w: 1.7 + wave(1.5, f.z) * 0.3, h: 0.05, color: fade("foam", 0.4) });
    }
    if this.swim != () {
        for k in 0..this.swim.n {
            let t = this.swim.t * 0.8 - k * 0.35; if t < 0.0 || t > 6.4 { continue; }
            let hop = t % 1.6; if hop > 1.1 { continue; }
            let part = hop / 1.1; let y = sin(part * 3.14159) * 2.1 - 0.7;
            let side = this.swim.side * (4.2 + k * 1.3); let on = 3.0 + k * 1.6 + (part - 0.5) * 2.6;
            solid_goo(#{ name: "swim" + k, x: this.x + cos(this.head) * side + sin(this.head) * on, y: y, z: this.z + sin(this.head) * side - cos(this.head) * on, w: 1.6, h: 1.2, turn: 180.0 - this.head * deg() + 120.0 * this.swim.side, tilt: (part - 0.5) * 80.0, foot: 0, color: ["#ff9fd0", "#ffc25a", "#b79bff"][k % 3], mood: "joy" });
            if part < 0.25 || part > 0.75 { solid_can(#{ x: this.x + cos(this.head) * side + sin(this.head) * on, y: 0.02, z: this.z + sin(this.head) * side - cos(this.head) * on, w: 2.6, h: 0.06, color: fade("foam", 0.6) }); }
        }
    }
    // Streaks on the water that run with the wind, brighter as it blows along
    let a = this.wind(); let sa = sin(a); let ca = 0.0 - cos(a);
    for k in 0..7 {
        let t = (this.time * 0.16 + luck(k + 2)) % 1.0; let n = k * 5 + ((this.time * 0.16 + luck(k + 2)).to_int() % 40) * 7;
        let x = this.x + fx * 9.0 + (luck(n) - 0.5) * 34.0 + sa * (t - 0.5) * 9.0; let z = this.z + fz * 9.0 + (luck(n + 3) - 0.5) * 34.0 + ca * (t - 0.5) * 9.0;
        solid_block(#{ x: x, y: 0.03, z: z, w: 0.09, h: 0.03, d: 3.4, turn: 180.0 - a * deg(), color: fade("foam", 0.42 * sin(t * 3.14159)) });
    }
    if this.path.len() > 0 { let p = this.path[this.path.len() - 1]; solid_can(#{ x: p[0], y: 0.02, z: p[1], w: 1.7 + wave(3.0, 0) * 0.3, h: 0.06, color: fade("gold", 0.6) }); }
}
// Lily pads, buoys, and kelp, always in the same places
fn find_litter() {
    let cx = (this.x / 17.0).floor().to_int(); let cz = (this.z / 17.0).floor().to_int();
    let at = cx * 1000 + cz;
    if this.litter_at == at { return; }
    this.litter_at = at; this.litter = [];
    for r in -3..4 { for c in -3..4 {
        let n = (cx + c) * 131 + (cz + r) * 57 + 9001; let v = luck(n);
        if v > 0.42 { continue; }
        let x = (cx + c + 0.2 + luck(n + 7) * 0.6) * 17.0; let z = (cz + r + 0.2 + luck(n + 3) * 0.6) * 17.0;
        let free = true;
        for l in this.isles { if distance(l.x, l.z, x, z) < 11.0 { free = false; break; } }
        if free { this.litter.push([x, z, (v * 1000.0).to_int() % 4, n]); }
    } }
}
fn litter_model(kind) {
    let name = "litter " + kind;
    if model(name) {
        switch kind {
            0 | 1 => { for k in 0..5 { let q = k * 1.3; let far = if k == 0 { 0.0 } else { 1.0 + (k % 2) * 0.35 }; let w = 1.25 - (k % 3) * 0.25; solid_can(#{ x: sin(q) * far, y: 0.03, z: cos(q) * far, w: w, h: 0.08, round: 0.03, color: if k % 2 == 0 { "green" } else { "leaf" } }); } for k in 0..2 { let x = [0.1, 1.0][k]; let z = [0.1, 0.5][k]; for m in 0..6 { solid_ball(#{ x: x + sin(m * 1.047) * 0.2, y: 0.18, z: z + cos(m * 1.047) * 0.2, w: 0.2, h: 0.24, d: 0.2, color: if kind == 0 { "rose" } else { "light" } }); } put_egg(x, 0.25, z, 0.2, 0.2, "gold"); } }
            2 => { put_can(0, 0.15, 0, 1.0, 0.5, "red", 0.9); put_can(0, 0.62, 0, 0.7, 0.5, "light", 0.6); put_can(0, 1.05, 0, 0.42, 0.42, "red", 0.7); lamp3(0, 1.5, 0, 0.3); }
            _ => { for k in 0..5 { let q = k * 1.3; solid_ball(#{ x: sin(q) * 0.5, y: 0.1, z: cos(q) * 0.5, w: 0.2, h: 0.9 + (k % 2) * 0.4, d: 0.34, roll: sin(q) * -30, color: if k % 2 == 0 { "leaf" } else { "leaves3" } }); } }
        }
        end_model();
    }
    name
}
fn draw_find_at(f, time) { let g = #{ time: time }; g.draw_find(f); }

/* ---- Pictures of goods, in a box from its top left ---- */

fn draw_good(g, x, y, s) {
    let o = |a, b, w, h, c| oval(x + a * s, y + b * s, w * s, h * s, c);
    let r = |a, b, w, h, q, c| rect(x + a * s, y + b * s, w * s, h * s, q * s, c);
    switch g {
        "fruit" => { o.call(0.08, 0.3, 0.56, 0.58, "orange"); o.call(0.42, 0.38, 0.5, 0.52, "red"); sign("leaf", x + 0.36 * s, y + 0.06 * s, 0.34 * s, 0.34 * s, "green", 30); }
        "rope" => { ring(x + 0.1 * s, y + 0.12 * s, 0.76 * s, 0.76 * s, 0.17 * s, "ropec"); ring(x + 0.19 * s, y + 0.21 * s, 0.58 * s, 0.58 * s, 0.03 * s, "brown"); tube([[x + 0.7 * s, y + 0.7 * s], [x + 0.92 * s, y + 0.92 * s]], 0.13 * s, "ropec"); }
        "wool" => { for p in [[0.06, 0.34], [0.46, 0.32], [0.26, 0.12], [0.26, 0.5]] { o.call(p[0], p[1], 0.48, 0.44, "#f2b9d8"); } o.call(0.3, 0.34, 0.4, 0.36, "wooly"); }
        "cloth" => { r.call(0.1, 0.16, 0.8, 0.26, 0.1, "clothc"); r.call(0.1, 0.4, 0.8, 0.26, 0.1, "rose"); r.call(0.1, 0.64, 0.8, 0.26, 0.1, "gold"); }
        "honey" => { r.call(0.16, 0.28, 0.68, 0.64, 0.2, "honeyc"); r.call(0.2, 0.1, 0.6, 0.2, 0.07, "brown"); r.call(0.26, 0.48, 0.48, 0.24, 0.06, "cream"); }
        "lantern" => { r.call(0.3, 0.06, 0.4, 0.16, 0.06, "iron"); o.call(0.18, 0.18, 0.64, 0.62, "glowy"); o.call(0.36, 0.34, 0.28, 0.32, "fire"); r.call(0.28, 0.76, 0.44, 0.16, 0.06, "iron"); }
        "mushroom" => { r.call(0.36, 0.44, 0.28, 0.48, 0.1, "cream"); o.call(0.08, 0.1, 0.84, 0.52, "violet"); o.call(0.24, 0.22, 0.17, 0.15, "light"); o.call(0.56, 0.18, 0.2, 0.18, "light"); }
        "crystal" => { sign("gem", x + 0.06 * s, y + 0.08 * s, 0.88 * s, 0.86 * s, "gem"); }
        "pepper" => { sign("drop", x + 0.2 * s, y + 0.16 * s, 0.56 * s, 0.8 * s, "pepperc", 158); sign("leaf", x + 0.44 * s, y + 0.02 * s, 0.34 * s, 0.3 * s, "green", 20); }
        "glass" => { r.call(0.36, 0.06, 0.28, 0.4, 0.06, "glassc"); o.call(0.14, 0.34, 0.72, 0.6, "glassc"); r.call(0.3, 0.02, 0.4, 0.12, 0.05, "light"); o.call(0.28, 0.46, 0.16, 0.2, "light"); }
        "ice" => { r.call(0.12, 0.14, 0.76, 0.74, 0.14, "ice"); r.call(0.22, 0.24, 0.24, 0.12, 0.05, "light"); r.call(0.5, 0.56, 0.26, 0.2, 0.05, mix("ice", "hero", 0.4)); }
        "treat" => { sign("drop", x + 0.24 * s, y + 0.36 * s, 0.52 * s, 0.62 * s, "ropec", 180); o.call(0.18, 0.24, 0.64, 0.42, "rose"); o.call(0.28, 0.06, 0.44, 0.36, "wooly"); o.call(0.42, 0.0, 0.16, 0.16, "red"); }
        "pearl" => { o.call(0.08, 0.4, 0.84, 0.5, "roof6"); o.call(0.27, 0.14, 0.48, 0.48, "pearlc"); }
        "bell" => { o.call(0.24, 0.08, 0.52, 0.5, "bellc"); r.call(0.2, 0.32, 0.6, 0.4, 0.05, "bellc"); r.call(0.08, 0.68, 0.84, 0.14, 0.06, "bellc"); o.call(0.4, 0.78, 0.2, 0.18, "brown"); }
        "soup" => { o.call(0.06, 0.3, 0.88, 0.6, "iron"); o.call(0.13, 0.32, 0.74, 0.24, "soupc"); o.call(0.3, 0.04, 0.12, 0.22, "light"); o.call(0.54, 0.0, 0.12, 0.24, "light"); }
        "star" => { sign("star", x + 0.02 * s, y + 0.02 * s, 0.96 * s, 0.96 * s, "gold"); }
        "kite" => { rect(x + 0.22 * s, y + 0.1 * s, 0.56 * s, 0.56 * s, 0.05 * s, "rose", 45); tube([[x + 0.5 * s, y + 0.76 * s], [x + 0.38 * s, y + 0.86 * s], [x + 0.56 * s, y + 0.97 * s]], 0.06 * s, "gold"); }
        "tea" => { o.call(0.7, 0.36, 0.26, 0.34, "green"); r.call(0.1, 0.3, 0.68, 0.56, 0.2, "green"); o.call(0.16, 0.24, 0.56, 0.2, "teac"); o.call(0.38, 0.02, 0.12, 0.2, "light"); }
        "drum" => { r.call(0.12, 0.28, 0.76, 0.6, 0.12, "red"); o.call(0.1, 0.12, 0.8, 0.36, "cream"); r.call(0.12, 0.76, 0.76, 0.12, 0.05, "gold"); }
        _ => { r.call(0.1, 0.46, 0.8, 0.44, 0.08, "cakec"); r.call(0.24, 0.24, 0.52, 0.28, 0.07, "cream"); o.call(0.4, 0.08, 0.2, 0.2, "red"); }
    }
}
// Goods in a row, each in a pale tile so its color shows on anything
fn goods_row(goods, x, y, s) { for k in 0..goods.len() { rect(x + k * s * 1.12, y, s, s, s * 0.28, "tile"); draw_good(goods[k], x + s * (k * 1.12 + 0.1), y + s * 0.1, s * 0.8); } }

/* ---- Over the scene ---- */

fn draw_coins(x, y) { let w = coins_wide(this.coins, 0.05) + 0.05; rect(x, y, w, 0.085, 0.042, paint("shade")); coins_text(this.coins, x + 0.022, y + 0.044, 0.05, "light"); }
fn draw_goal() {
    let g = this.goal_now();
    rect(0.03, 0.13, 0.94, 0.1, 0.045, paint("shade"));
    let left = 0.13; let to = this.goal_place();
    if to != () && this.mode == "sea" {
        let a = atan(to[0] - this.x, this.z - to[1]) - this.yaw;
        needle(0.078, 0.18, 0.058, a, "gold");
    } else { sign(if this.wish != () { "heart" } else { "star" }, 0.05, 0.147, 0.066, 0.066, "gold"); }
    let due = if g.what == "bring" { let one = #{}; one[g.g] = max(g.n, 0); one } else if g.what == "settle" || (g.what == "pride" && this.isles[g.i].pride == 1) { this.isles[g.i].due } else { #{} };
    let list = if g.what == "settle" && !this.isles[g.i].found { [] } else { due.keys() };
    let w = 0.82 - list.len() * 0.105;
    text_left(g.says, left, 0.182, fits(g.says, w, 0.043), "light");
    for k in 0..list.len() { let x = 0.95 - (list.len() - k) * 0.105; rect(x, 0.14, 0.066, 0.08, 0.02, "tile"); draw_good(list[k], x + 0.005, 0.146, 0.056); text_left("" + due[list[k]], x + 0.069, 0.182, 0.036, "light"); }
}
// An arrow around a point. 0 is straight up
fn needle(x, y, s, a, color) {
    let dx = sin(a) * s * 0.5; let dy = 0.0 - cos(a) * s * 0.5; let wide = s * 0.16;
    line(x - dx, y - dy, x + dx * 0.8, y + dy * 0.8, wide, color);
    for side in [-0.72, 0.72] { let b = a + 3.14159 + side; line(x + dx, y + dy, x + dx + sin(b) * s * 0.5, y + dy - cos(b) * s * 0.5, wide, color); }
}
fn draw_labels() {
    this.look_sea();
    for i in 0..this.isles.len() {
        let far = distance(this.isles[i].x, this.isles[i].z, this.x, this.z);
        if !this.isles[i].found || far > 48.0 || far < 9.0 { continue; }
        let l = this.isles[i];
        let s = on_screen(l.x, 4.6 + if l.look == "light" { 2.4 } else { 0.0 }, l.z);
        if s == () || s.x < 0.12 || s.x > 0.88 { continue; }
        let size = limit(0.9 / far, 0.026, 0.042); let w = l.name.len() * size * 0.56 + 0.05;
        let out = if l.put { l.short } else if l.due.len() > 0 { l.due.keys()[0] } else { "" };
        s.y = max(s.y, 0.26 + size * if out == "" { 1.0 } else { 4.2 });
        rect(s.x - w / 2.0, s.y - size, w, size * 2.0, size, paint("shade")); text(l.name, s.x, s.y + 0.002, size, "light");
        // (What it's out of, in a little cloud)
        if out != "" { let q = size * 2.4; oval(s.x - q * 0.62, s.y - size - q * 1.3, q * 1.24, q * 1.2, "light"); oval(s.x - q * 0.1, s.y - size - q * 0.18, q * 0.2, q * 0.18, "light"); draw_good(out, s.x - q * 0.38, s.y - size - q * 1.1, q * 0.76); }
    }
}
fn draw_hold(x, y) {
    let list = this.hold.keys(); let n = min(list.len(), 3);
    let w = 0.13 + n * 0.1; let left = x - w;
    rect(left, y, w, 0.085, 0.042, paint("shade"));
    text(held_now(this.hold) + "/" + hold_size(this.room), left + 0.065, y + 0.044, 0.04, "light");
    for k in 0..n { draw_good(list[k], left + 0.125 + k * 0.1, y + 0.015, 0.055); text_left("" + this.hold[list[k]], left + 0.182 + k * 0.1, y + 0.045, 0.032, "light"); }
}
// A wind vane: which way it blows, beside which way you're going
fn draw_vane(x, y) {
    oval(x, y, 0.11, 0.11, paint("shade")); ring(x, y, 0.11, 0.11, 0.006, "#ffffff50");
    let a = this.wind() - this.yaw; let good = cos(turn_to(this.wind(), this.head)) > 0.3;
    needle(x + 0.055, y + 0.055, 0.075, a, if good { "gold" } else { "light" });
    if good { sign("check", x + 0.072, y + 0.066, 0.046, 0.046, "good"); }
}

fn draw() {
    if this.mode == "chart" { this.draw_chart(); }
    else if this.mode == "land" { this.draw_land(); }
    else {
        this.draw_sea();
        if this.raining() { for k in 0..22 { let t = (this.time * 1.5 + luck(k * 3)) % 1.0; let x = (luck(k * 7 + 1) * 1.2 - t * 0.12) % 1.0; plain_line(x, t * 1.6); } }
        if this.talking() || this.away != () { } else if this.asking() { this.draw_caller(); } else {
            this.draw_labels();
            this.draw_caller_button(0.862, 0.385);
            if this.ride != () {
                let who = content("people")[this.ride.who]; let to = this.isles[this.ride.to].name;
                rect(0.03, 0.25, 0.5, 0.09, 0.042, paint("shade"));
                goo(#{ name: "rider", x: 0.045, y: 0.26, size: 0.068, color: who.color, mood: "happy" });
                text_left(to, 0.13, 0.297, fits(to, 0.3, 0.04), "light");
                needle(0.485, 0.295, 0.05, atan(this.isles[this.ride.to].x - this.x, this.z - this.isles[this.ride.to].z) - this.yaw, "gold");
            }
            this.draw_coins(0.03, 0.03); this.draw_hold(0.97, 0.03); this.draw_goal(); this.draw_vane(0.86, 0.25);
            if this.sheet == "" {
                for s in this.spots() {
                    if s.id == "ashore" { draw_button(s, "Go Ashore"); }
                    if s.id == "chart" { draw_map_button(s); if this.idle_boats() > 0 { oval(s.x + 0.105, s.y - 0.02, 0.06, 0.06, "bad"); text("" + this.idle_boats(), s.x + 0.135, s.y + 0.011, 0.038, "light"); } }
                    if s.id == "boats" { rect(s.x, s.y, s.w, s.h, 0.05, paint("button")); draw_boat_sign(s.x + 0.025, s.y + 0.022, 0.1, "light", "cream"); }
                }
                if this.goal == 1 && this.pace < 0.3 && this.path.len() == 0 && this.stick == () { draw_stick_hint(0.5, 1.1); hint("Slide to steer, or tap where to go", 0.33); }
                this.draw_stick();
            }
        }
    }
    if this.sheet == "boats" { this.draw_boats_sheet(); }
    if this.sheet == "find" && !this.talking() { let f = find_about(parse_int(this.plot)); draw_card(#{ title: f.name, good: true, says: f.says }, [["shut", "Sail On"]]); goo(#{ name: "finder", x: 0.2, y: card_top() + 0.17, size: 0.22, color: "hero", mood: "surprised" }); coins_text("+" + f.pay, 0.49, card_top() + 0.29, 0.085); }
    if this.sheet == "" || this.sheet == "boats" { this.draw_note(if this.mode == "land" { 0.14 } else if this.ride != () { 0.35 } else { 0.255 }); }
    if this.away != () { this.draw_welcome("g_tansy"); }
    this.draw_talk();
}
fn coins_text(words, x, y, size) { oval(x, y - size / 2.0, size, size, "gold"); text_left(words, x + size * 1.25, y + 0.002, size, "ink"); }
fn plain_line(x, y) { line(x, y, x - 0.012, y + 0.06, 0.0035, "#dff0ff70"); }
fn idle_boats() { let n = 0; for b in this.crew { if b.stops.len() < 2 { n += 1; } } n }
fn draw_boat_sign(x, y, s, hull, sail) {
    triangle(x + s * 0.5, y + s * 0.02, s * 0.4, s * 0.58, sail); triangle(x + s * 0.14, y + s * 0.16, s * 0.3, s * 0.44, sail);
    rect(x + s * 0.02, y + s * 0.66, s * 0.96, s * 0.16, s * 0.07, hull); rect(x + s * 0.16, y + s * 0.72, s * 0.68, s * 0.22, s * 0.1, hull);
}
fn draw_boats_sheet() {
    rect(0.0, 0.99, 1.0, 0.61, 0.06, "#0e2a4ee8");
    text("Your Boats", 0.5, 1.045, 0.056, "light");
    let list = this.upgrades();
    draw_shop(list, this.coins, 1.1, 0.3);
    let at = shop_spots(list, 1.1, 0.3);
    for k in 0..4 {
        let x = at[k].x + at[k].w / 2.0 - 0.054; let y = 1.118; let s = 0.108;
        switch k {
            0 => { rect(x + 0.047, y + 0.004, 0.012, 0.1, 0.005, "mastc"); triangle(x + 0.054, y, 0.05, 0.082, "sail"); triangle(x + 0.004, y + 0.016, 0.044, 0.066, "shallow"); for m in 0..2 { line(x - 0.012 + m * 0.01, y + 0.03 + m * 0.03, x + 0.012, y + 0.03 + m * 0.03, 0.006, "#ffffff90"); } }
            1 => { rect(x + 0.012, y + 0.014, 0.084, 0.084, 0.012, "crate"); rect(x + 0.02, y + 0.022, 0.068, 0.02, 0.005, "plank2"); rect(x + 0.02, y + 0.046, 0.068, 0.02, 0.005, "plank2"); rect(x + 0.02, y + 0.07, 0.068, 0.02, 0.005, "plank2"); }
            2 => { rect(x + 0.006, y + 0.046, 0.05, 0.032, 0.01, "gold", -24); rect(x + 0.038, y + 0.024, 0.06, 0.044, 0.012, "hull", -24); oval(x + 0.077, y + 0.014, 0.022, 0.04, "glassc"); }
            _ => draw_boat_sign(x + 0.004, y + 0.002, 0.1, hull_of(this.crew.len()), "sail")
        }
    }
    draw_button(#{ x: 0.3, y: 1.44, w: 0.4, h: 0.12 }, "Close");
}

/* ---- Ashore ---- */

fn draw_land() {
    let l = this.isles[this.here];
    look_land(l);
    let c = this.hour_colors();
    sky(c[0], c[1]); haze(c[1], 40.0, 90.0);
    solid_block(#{ x: l.x, y: -1.0, z: l.z, w: 120, h: 2.0, d: 120, color: c[2], look: "water", flow: this.time * 0.22 });
    this.draw_island(this.here, true);
    this.yaw = 0.0;
    this.draw_boats();
    if this.talking() { return; }
    this.draw_coins(0.03, 0.03); this.draw_hold(0.97, 0.03);
    if l.put {
        let k = 0;
        for p in plots() {
            let at = this.places[k]; k += 1;
            let lv = level_of(l, p); let most = most_of(p);
            let on = this.plot == p;
            if on { ring(at[0] - 0.105, at[1] - 0.075, 0.21, 0.15, 0.009, "gold"); }
            if lv >= most { continue; }
            // A plus where something can be built now, and a price where nothing stands yet
            let price = price_of(l, p); let can = price <= this.coins;
            let y = at[1] - if p == "jetty" { 0.03 } else { 0.09 }; let x = at[0] + if p == "jetty" { 0.1 } else { 0.075 };
            if can { let s = 0.05 + wave(2.0, k) * 0.003; oval(x - s / 2.0, y - s / 2.0, s, s, "good"); plain_rect(x - 0.014, y - 0.0035, 0.028, 0.007, "light"); plain_rect(x - 0.0035, y - 0.014, 0.007, 0.028, "light"); }
        }
    }
    rect(0.0, 1.075, 1.0, 0.545, 0.06, paint("panel"));
    let who = content("people")[l.who];
    if this.plot != "" { this.draw_plot(l); }
    else {
        goo(#{ name: "face", x: 0.035, y: 1.085, size: 0.11, color: who.color, mood: if l.put && l.joy < 0.5 { "worried" } else { "happy" }, eyes: who.eyes ?? "round" });
        text_left(l.name, 0.165, 1.118, 0.05, "ink");
        if l.put {
            // What they want, with how much is left of it
            let wants = this.wants_of(l); for g in this.needs_of(l) { if !wants.contains(g) { wants.push(g); } } for g in l.due.keys() { if !wants.contains(g) { wants.push(g); } }
            if wants.len() == 0 { text_left("Happy, and in need of nothing", 0.165, 1.175, 0.036, "soft"); }
            else {
                text_left("Needs", 0.165, 1.186, 0.034, "soft");
                for k in 0..min(wants.len(), 5) {
                    let g = wants[k]; let x = 0.285 + k * 0.139;
                    let due = l.due[g] ?? 0;
                    let have = (l.pantry[g] ?? 0.0);
                    rect(x, 1.152, 0.132, 0.068, 0.02, if due > 0 { "#ffe9b0" } else if have > 0.0 { "tile" } else { "#ffd9dc" }); draw_good(g, x + 0.006, 1.158, 0.055);
                    text(if due > 0 { "" + due + "!" } else if have > 0.0 && have < 1.0 { "1" } else { "" + have.to_int() }, x + 0.095, 1.188, 0.036, if due > 0 || have > 0.0 { "ink" } else { "bad" });
                }
            }
            for k in 0..2 {
                let x = 0.04 + k * 0.47;
                let g = l.makes[k]; let there = l.shops[k] > 0;
                rect(x, 1.265, 0.45, 0.15, 0.035, if there { "button" } else { "tile" });
                rect(x + 0.014, 1.28, 0.12, 0.12, 0.03, if there { "light" } else { "panel" }); draw_good(g, x + 0.026, 1.292, 0.096);
                if there {
                    text_left("Load", x + 0.15, 1.312, 0.046, "light"); text_left((l.stock[g] ?? 0.0).to_int() + " of " + cap_of(l), x + 0.15, 1.368, 0.036, "light");
                } else { text_left(good_of(g).shop, x + 0.15, 1.318, fits(good_of(g).shop, 0.29, 0.038), "ink"); text_left("Not built yet", x + 0.15, 1.366, 0.034, "soft"); }
            }
        } else {
            text_left("Would settle here with:", 0.165, 1.178, 0.038, "soft");
            let k = 0;
            for g in l.due.keys() {
                let x = 0.04 + k * 0.313; let from = this.maker_of(g);
                rect(x, 1.24, 0.3, 0.175, 0.035, "tile"); draw_good(g, x + 0.015, 1.258, 0.1);
                text_left("" + l.due[g], x + 0.135, 1.3, 0.07, "ink"); text(good_of(g).name, x + 0.15, 1.388, fits(good_of(g).name, 0.27, 0.036), "soft");
                k += 1;
            }
        }
    }
    let list = this.hold.keys();
    if this.plot == "" {
        for k in 0..min(list.len(), 4) { let x = 0.03 + k * 0.143; rect(x, 1.445, 0.135, 0.125, 0.03, "tile"); draw_good(list[k], x + 0.012, 1.468, 0.064); text("" + this.hold[list[k]], x + 0.104, 1.505, 0.04, "ink"); }
        if list.len() == 0 { text_left("Your hold is empty", 0.05, 1.507, 0.04, "soft"); }
    } else { draw_button(#{ x: 0.03, y: 1.445, w: 0.3, h: 0.125 }, "Back", paint("off"), true); }
    draw_button(#{ x: 0.62, y: 1.445, w: 0.35, h: 0.125 }, "Set Sail", "hero", true);
    if this.goal == 0 && this.plot == "" { hint("Tap the fruit to load some", 1.03); }
}
fn draw_plot(l) {
    let p = this.plot; let lv = level_of(l, p); let most = most_of(p);
    text_left(plot_name(l, p), 0.05, 1.125, 0.056, "ink");
    if p != "pride" { for k in 0..most { sign("star", 0.95 - (most - k) * 0.056, 1.1, 0.05, 0.05, if k < lv { "gold" } else { "#c3cede" }); } }
    let full = lv >= most;
    if p == "shop0" || p == "shop1" {
        let g = l.makes[if p == "shop0" { 0 } else { 1 }]; let needs = good_of(g).needs;
        let x = 0.05;
        if needs != "" { goods_row([needs], x, 1.18, 0.085); sign("arrow", x + 0.105, 1.195, 0.055, 0.055, "soft"); x += 0.18; }
        goods_row([g], x, 1.18, 0.085);
        let now = (rate_of(max(lv, 1)) * 60.0).round().to_int();
        text_left(if lv == 0 || full { "Makes " + now + " a minute" } else { now + " a minute, then " + (rate_of(lv + 1) * 60.0).round().to_int() }, x + 0.11, 1.224, 0.04, "soft");
    } else {
        let says = switch p { "jetty" => if full { "Boats are in and out in no time." } else { "Crates hold 12 more, and boats leave sooner." }, "pride" => if lv == 2 { "Everybody here works a quarter faster." } else if lv == 1 { "Being built. It still needs:" } else { "Everybody here will work a quarter faster." }, _ => if full { "Full of cheerful goos." } else { "More goos: they use more, and pay you for it." } };
        text_left(says, 0.05, 1.2, fits(says, 0.9, 0.042), "soft");
        if p == "pride" && lv < 2 { let due = if lv == 1 { l.due } else { l.pdue }; let k = 0; for g in due.keys() { goods_row([g], 0.05 + k * 0.145, 1.27, 0.08); text_left("" + due[g], 0.137 + k * 0.145, 1.312, 0.04, "ink"); k += 1; } }
    }
    if full { if p != "pride" { text("As good as it gets", 0.73, 1.35, 0.042, "soft"); } else if lv == 2 { sign("check", 0.68, 1.29, 0.1, 0.1, "good"); } return; }
    let price = price_of(l, p); let on = price <= this.coins;
    rect(0.5, 1.285, 0.46, 0.13, 0.05, if on { "good" } else { "off" });
    text_left(if lv == 0 { "Build" } else { "Improve" }, 0.522, 1.352, 0.04, "light");
    coins_text(price, 0.735, 1.352, 0.04, "light");
}

/* ---- The chart ---- */

fn draw_chart() {
    rect(-2.0, -0.5, 5.0, 2.7, 0.0, "chart1");
    glow(0.1, 0.25, 0.8, 0.8, 0.3, "chart2");
    let s = this.chart_scale();
    for k in 0..7 { let x = ((k * 0.17 - this.cx * s) % 1.19 + 1.19) % 1.19 - 0.09; plain_rect(x, 0.15, 0.002, 1.0, "chartline"); let y = ((k * 0.17 - this.cz * s) % 1.02 + 1.02) % 1.02 + 0.14; plain_rect(0.0, y, 1.0, 0.002, "chartline"); }
    // Every boat's round trip, the chosen one's in front with what it carries
    if this.pick < 0 { for k in 0..this.crew.len() { this.draw_route(k, false); } } else { this.draw_route(this.pick, true); }
    let shown = this.charted();
    for f in this.finds { if !f.got && f.seen != true { continue; } let p = this.on_chart(f.x, f.z); if p[0] > 0.03 && p[0] < 0.97 && p[1] > 0.17 && p[1] < 1.12 { if f.got { sign("star", p[0] - 0.02, p[1] - 0.02, 0.04, 0.04, "gold"); } else { let q = 0.07 + wave(2.5, 0) * 0.006; ring(p[0] - q / 2.0, p[1] - q / 2.0, q, q, 0.007, "gold"); text("?", p[0], p[1] + 0.003, 0.05, "gold"); } } }
    let small = this.wide;
    let aim = this.goal_isle();
    for i in shown {
        let l = this.isles[i]; let p = this.on_chart(l.x, l.z);
        let w = if small { 0.055 } else { 0.1 };
        if !l.found { sign("cloud", p[0] - w * 0.6, p[1] - w * 0.5, w * 1.2, w, "fog"); text("?", p[0], p[1] + 0.006, w * 0.5, "ink"); continue; }
        let a = look_about(l.look);
        if aim == i { let q = w * 1.5 + wave(2.5, 0) * 0.006; ring(p[0] - q / 2.0, p[1] - q / 2.0, q, q, 0.007, "gold"); }
        oval(p[0] - w / 2.0, p[1] - w * 0.42, w, w * 0.84, a.side); oval(p[0] - w * 0.41, p[1] - w * 0.35, w * 0.82, w * 0.68, if l.put { a.top } else { "off" });
        if l.put { sign("heart", p[0] - w * 0.15, p[1] - w * 0.16, w * 0.3, w * 0.3, if l.joy > 0.7 { "rose" } else { "#ffffffa0" }); } else { sign("flower", p[0] - w * 0.15, p[1] - w * 0.16, w * 0.3, w * 0.3, "light"); }
        if small { if l.short != "" { draw_good(l.short, p[0] + 0.015, p[1] - 0.045, 0.036); } continue; }
        // What it makes in white, and under that what it wants, with a heart
        let makes = []; if l.put { for k in 0..2 { if l.shops[k] > 0 { makes.push(l.makes[k]); } } }
        let takes = this.takes_of(l);
        let y = p[1] + 0.042;
        if makes.len() > 0 { let full = makes.len() * 0.052 + 0.01; let x = limit(p[0] - full / 2.0, 0.01, 0.99 - full); rect(x, y, full, 0.054, 0.016, "light"); for k in 0..makes.len() { draw_good(makes[k], x + 0.007 + k * 0.052, y + 0.005, 0.044); } y += 0.05; }
        if takes.len() > 0 { let n = min(takes.len(), 5); let full = n * 0.05 + 0.042; let x = limit(p[0] - full / 2.0, 0.01, 0.99 - full); rect(x, y, full, 0.05, 0.016, "#ffd3dc"); sign("heart", x + 0.005, y + 0.01, 0.03, 0.03, "rose"); for k in 0..n { draw_good(takes[k], x + 0.038 + k * 0.05, y + 0.004, 0.042); } }
    }
    let names = []; if !small { for i in shown { if this.isles[i].found { names.push(this.name_box(i)); } } }
    if this.pick >= 0 { this.draw_cargo(this.pick, names, shown); }
    for b in names { rect(b.x, b.y, b.w, b.h, 0.02, paint("shade")); text(b.name, b.x + b.w / 2.0, b.y + 0.021, 0.03, "light"); }
    let me = this.on_chart(this.x, this.z);
    if me[0] > 0.0 && me[0] < 1.0 && me[1] > 0.16 && me[1] < 1.14 { oval(me[0] - 0.034, me[1] - 0.034, 0.068, 0.068, "light"); draw_boat_sign(me[0] - 0.023, me[1] - 0.025, 0.046, "hull", "hero"); }
    // The top and the bottom, over whatever was dragged under them
    rect(-2.0, -0.5, 5.0, 0.655, 0.0, "#0b355f"); rect(-2.0, 1.145, 5.0, 1.0, 0.0, "#0b355f");
    draw_button(#{ x: 0.03, y: 0.03, w: 0.24, h: 0.1 }, "Back");
    text(if this.pick < 0 { "Where to?" } else { "Boat " + (this.pick + 1) }, 0.55, 0.082, 0.06, "light");
    rect(0.85, 0.03, 0.12, 0.1, 0.04, "button"); ring(0.875, 0.047, 0.055, 0.055, 0.01, "light"); line(0.924, 0.096, 0.945, 0.113, 0.011, "light"); plain_rect(0.891, 0.072, 0.023, 0.006, "light"); if this.wide { plain_rect(0.8995, 0.0635, 0.006, 0.023, "light"); }
    for k in -1..this.crew.len() {
        let c = chip_at(k); let on = this.pick == k;
        rect(c[0], c[1], 0.125, 0.105, 0.035, if on { "gold" } else { "#ffffff24" });
        if k < 0 { draw_boat_sign(c[0] + 0.024, c[1] + 0.012, 0.077, "hull", "hero"); continue; }
        draw_boat_sign(c[0] + 0.008, c[1] + 0.02, 0.065, hull_of(k), "sail"); sign(flag_of(k), c[0] + 0.076, c[1] + 0.03, 0.044, 0.044, if on { "ink" } else { "light" });
        if this.crew[k].stops.len() < 2 { oval(c[0] + 0.094, c[1] - 0.012, 0.04, 0.04, "bad"); text("!", c[0] + 0.114, c[1] + 0.009, 0.032, "light"); }
    }
    let y = if this.crew.len() > 6 { 1.42 } else { 1.33 };
    let says = if this.pick < 0 { if this.crew.len() == 0 { "Tap an island to sail there" } else { "Tap an island to sail there, or a boat to plan its trip" } } else if this.crew[this.pick].stops.len() < 2 { "Tap islands in the order to visit them" } else { "Tap an island to add it or take it out" };
    text(says, 0.5, y, fits(says, 0.94, 0.042), "light");
    if this.pick >= 0 { this.draw_plan(this.pick, y + 0.03); if this.crew[this.pick].stops.len() > 0 { draw_button(#{ x: 0.72, y: 1.47, w: 0.25, h: 0.1 }, "Clear", paint("off"), true); } }
}
fn draw_route(k, on) {
    let b = this.crew[k]; let n = b.stops.len();
    let c = hull_of(k);
    if n > 1 {
        for j in 0..n {
            if n == 2 && j == 1 && !on { break; }
            let p = this.isles[b.stops[j]]; let q = this.isles[b.stops[(j + 1) % n]];
            let a = this.on_chart(p.x, p.z); let z = this.on_chart(q.x, q.z);
            let dx = z[0] - a[0]; let dy = z[1] - a[1]; let long = max(distance(0, 0, dx, dy), 0.01);
            // (There and back run side by side)
            let ox = if on { 0.0 - dy / long * 0.02 } else { 0.0 }; let oy = if on { dx / long * 0.02 } else { 0.0 };
            line(a[0] + ox, a[1] + oy, z[0] + ox, z[1] + oy, if on { 0.014 } else { 0.005 }, if on { c } else { fade(c, 0.6) });
            if on { sign("arrow", a[0] + dx * 0.32 + ox - 0.022, a[1] + dy * 0.32 + oy - 0.022, 0.044, 0.044, "light", atan(dx, dy) * -57.29578 + 90.0); }
        }
    }
    let at = this.on_chart(b.x, b.z);
    if n > 1 && at[0] > 0.0 && at[0] < 1.0 && at[1] > 0.16 && at[1] < 1.12 { draw_boat_sign(at[0] - 0.018, at[1] - 0.018, 0.036, c, "sail"); }
}
fn name_box(i) { let l = this.isles[i]; let p = this.on_chart(l.x, l.z); let w = l.name.len() * 0.0165 + 0.03; #{ name: l.name, x: limit(p[0] - w / 2.0, 0.01, 0.99 - w), y: p[1] - 0.088, w: w, h: 0.04 } }
// What the chosen boat carries on each part of its trip, each beside its line where it covers the least: never a name
// or another one when there's room, then no island
fn draw_cargo(k, names, shown) {
    let stops = this.crew[k].stops; let n = stops.len();
    if n < 2 { return; }
    let legs = this.legs_of(stops);
    let isles = []; for t in shown { let c = this.on_chart(this.isles[t].x, this.isles[t].z); isles.push(#{ x: c[0] - 0.05, y: c[1] - 0.045, w: 0.1, h: 0.09 }); }
    let taken = names;
    for j in 0..n {
        let p = this.isles[stops[j]]; let q = this.isles[stops[(j + 1) % n]];
        let a = this.on_chart(p.x, p.z); let z = this.on_chart(q.x, q.z);
        let dx = z[0] - a[0]; let dy = z[1] - a[1]; let long = max(distance(0, 0, dx, dy), 0.01);
        let goods = legs[j]; let w = max(goods.len(), 1) * 0.049 + 0.022; let h = 0.066;
        let best = (); let least = 9999.0;
        for along in [0.5, 0.36, 0.64] { for out in [0.0, 0.045, -0.045, 0.09, -0.09, 0.14, -0.14] {
            if least < 1.0 { break; }
            let box = #{ x: limit(a[0] + dx * along - dy / long * out - w / 2.0, 0.01, 0.99 - w), y: limit(a[1] + dy * along + dx / long * out - h / 2.0, 0.17, 1.13 - h), w: w, h: h };
            let bad = abs(out) + abs(along - 0.5);
            for t in taken { if overlap(box, t) { bad += 10.0; } }
            for t in isles { if overlap(box, t) { bad += 3.0; } }
            if bad < least { least = bad; best = box; }
        } }
        taken.push(best);
        let x = best.x; let y = best.y;
        // (A thin line back to its part of the trip, when it had to move away)
        line(x + w / 2.0, y + h / 2.0, a[0] + dx * 0.5, a[1] + dy * 0.5, 0.005, hull_of(k));
        rect(x, y, w, h, 0.024, hull_of(k)); rect(x + 0.005, y + 0.005, w - 0.01, h - 0.01, 0.02, if goods.len() > 0 { "light" } else { "#ffb3bb" });
        if goods.len() == 0 { sign("cross", x + w / 2.0 - 0.018, y + h / 2.0 - 0.018, 0.036, 0.036, "bad"); }
        for m in 0..goods.len() { draw_good(goods[m], x + 0.013 + m * 0.049, y + 0.011, 0.044); }
    }
}
// The round trip in a line: each stop's name, for whoever would rather read it
fn draw_plan(k, y) {
    let stops = this.crew[k].stops; let n = stops.len();
    if n == 0 { return; }
    let w = min(0.92 / n, 0.3); let h = 0.05;
    for j in 0..n { let x = 0.5 - w * n / 2.0 + j * w; rect(x + 0.004, y, w - 0.008, h, 0.02, fade(hull_of(k), 0.9)); let says = (j + 1) + " " + this.isles[stops[j]].name; text(says, x + w / 2.0, y + 0.027, fits(says, w - 0.02, 0.032), "ink"); }
    let empty = 0; for leg in this.legs_of(stops) { if leg.len() == 0 { empty += 1; } }
    if n > 1 { let says = if empty == 0 { "Always carrying something" } else if empty == n { "Nothing to carry here" } else { "Empty on " + empty + " of " + n + " parts" }; text_left(says, 0.05, 1.522, 0.042, if empty == 0 { "#a9f0c0" } else { "light" }); }
}
