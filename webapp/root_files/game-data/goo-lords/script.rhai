// Goo Lords. Missions are in `content`: `rows` is the map (. grass, s path, t tree, c crystals, r rock, w water, and , a stump),
// `you` and `foe` what each side starts with, as [kind, row, column], and `goals` what to do, one after another.
// `b` is the battle: `all` has every goo and building of both sides ("you" and "foe"), `land` the map as it is now, `open`
// where goos can walk, and `seen` what you've uncovered. `point` is the battle at the last checkpoint.
// Everything on the map is thought about in turn, about 4 times a second each, and moves in between.

fn start(puzzle) {
    let game = #{ phase: "play", mission: 1, reached: 1, stars: [], talk: [], said: 0, told: [], quiet: 0.0, wait: 0.0, b: (), point: (), helped: 0, cx: 0.0, cz: 0.0, sel: [], groups: [[], [], []], press: (), loop_line: (), looping: false, placing: "", still: false, cur: (), ring: 0.0, mark: (), says: "", says_for: 0.0, mini: [], dots: [], holding: 0.0, held_group: 0, won_stars: 0 };
    game.begin(1);
    game
}

fn theme() { #{ button: "button", shade: "shade", good: "good", bad: "bad" } }
fn round2(n) { (n * 100.0).round() / 100.0 }

/* ---- Goos and buildings ---- */

fn stats(kind) {
    switch kind {
        "worker" => #{ hp: 36, pace: 2.3, size: 0.62, sees: 5.0, reach: 0.0, range: 0.3, hit: 3, rate: 1.0, shy: 1.5 },
        "guard" => #{ hp: 90, pace: 2.0, size: 0.76, sees: 5.5, reach: 5.0, range: 0.3, hit: 9, rate: 1.0, shy: 0.0 },
        "slinger" => #{ hp: 48, pace: 2.1, size: 0.68, sees: 6.5, reach: 5.6, range: 4.2, hit: 8, rate: 1.2, shy: 0.0 },
        "mender" => #{ hp: 45, pace: 2.1, size: 0.68, sees: 5.5, reach: 0.0, range: 3.2, hit: 8, rate: 1.0, shy: 0.5 },
        "big" => #{ hp: 260, pace: 1.4, size: 1.12, sees: 5.5, reach: 5.0, range: 0.4, hit: 24, rate: 1.7, shy: 0.0 },
        "hearth" => #{ hp: 900, size: 3.0, sees: 7.0, shy: 4.0 },
        "burrow" => #{ hp: 280, size: 2.0, sees: 4.0, shy: 5.0 },
        "yard" => #{ hp: 480, size: 3.0, sees: 5.0, shy: 4.0 },
        "tower" => #{ hp: 320, size: 2.0, sees: 7.5, reach: 6.0, range: 6.0, hit: 11, rate: 1.0, shy: 1.0 },
        "shop" => #{ hp: 480, size: 3.0, sees: 5.0, shy: 4.0 },
        "hut" => #{ hp: 340, size: 2.0, sees: 5.0, shy: 4.0 },
        "cage" => #{ hp: 100, size: 1.4, sees: 0.0, shy: 0.0 },
        _ => #{ hp: 10, size: 0.8, sees: 0.0, shy: 0.0 }
    }
}
// Crystals, wood, and seconds
fn cost(kind) {
    switch kind {
        "worker" => [50, 0, 9.0], "guard" => [60, 10, 10.0], "slinger" => [50, 30, 11.0], "mender" => [80, 20, 13.0], "big" => [140, 60, 19.0],
        "burrow" => [20, 60, 13.0], "yard" => [70, 80, 18.0], "tower" => [50, 70, 15.0], "shop" => [100, 110, 22.0], "hut" => [90, 80, 18.0], "hearth" => [300, 200, 40.0],
        _ => [120, 120, 25.0]
    }
}
fn is_site(kind) { ["hearth", "burrow", "yard", "tower", "shop", "hut"].contains(kind) }
fn fights(kind) { ["guard", "slinger", "big", "mender"].contains(kind) }
fn trains(kind) { switch kind { "hearth" => ["worker"], "yard" => ["guard", "slinger"], "hut" => ["mender"], "shop" => ["big", "better"], _ => [] } }
fn title(kind, gloom) {
    if gloom { switch kind { "worker" => return "Grabber", "guard" => return "Grump", "slinger" => return "Spitter", "mender" => return "Hexer", "big" => return "Lump", "hearth" => return "Gloom Hall", "burrow" => return "Den", "yard" => return "Pit", "tower" => return "Lookout", "shop" => return "Works", "hut" => return "Hex Hut" } }
    switch kind { "worker" => "Helper", "guard" => "Shield Goo", "slinger" => "Slinger", "mender" => "Mender", "big" => "Boulder", "hearth" => "Hearth", "burrow" => "Burrow", "yard" => "Yard", "tower" => "Tower", "shop" => "Workshop", "hut" => "Mage's Hut", "better" => "Stronger", _ => "" }
}
fn about(kind) { switch kind { "burrow" => "Room for 5 more goos", "yard" => "Trains fighters", "tower" => "Keeps watch and shoots", "shop" => "Trains the biggest goos, and makes all stronger", "hut" => "Trains goos who mend others", _ => "" } }
fn is_gloom(side) { (side == "you") == (this.b.side == "gloom") }

// Everything a new goo or building has, but its number, its place, and the time
fn fresh(side, kind) {
    let t = stats(kind);
    t.side = side; t.kind = kind; t.most = t.hp; t.foe = (); t.struck = -99.0; t.ready = 0.0; t.turn = if side == "you" { 0.0 } else { 20.0 };
    if is_site(kind) { t.site = true; t.known = false; t.again = false; t.done = 1.0; t.queue = []; t.made = 0.0; t.rally = (); t.thin = true; t.firm = true; }
    else if kind == "cage" { t.side = "none"; t.thin = true; t.firm = true; t.site = false; t.known = false; t.hp = 0; }
    else { t.site = false; t.known = false; t.job = ""; t.post = false; t.to = (); t.near = 0.15; t.goal = (); t.home = (); t.chasing = false; t.brave = true; t.target = 0; t.load = 0.0; t.what = ""; t.node = (); t.tries = 0; t.held_up = 0.0; t.idle = 0.0; }
    t
}
fn add_thing(side, kind, x, z) {
    let t = fresh(side, kind);
    let id = this.b.next_id;
    this.b.next_id += 1;
    t.id = id; t.x = x; t.z = z; t.last = this.b.time;
    this.b.all.push(t);
    id
}
// For the checkpoint, so that a save stays small: only what's different from a new one, and what it takes to have it all back
fn packed(t) {
    let plain = fresh(t.side, t.kind); let small = #{};
    for key in t.keys() {
        let v = t[key];
        if key != "side" && key != "kind" && key in plain && type_of(v) == type_of(plain[key]) && v == plain[key] { continue; }
        small[key] = v;
    }
    small
}
fn unpacked(small) { fresh(small.side, small.kind) + small }
// Puts a building's squares on the map, or takes them away. `r` and `c` are its top left
fn ground_of(r, c, n, ch) { for i in r..r + n { for j in c..c + n { this.b.open[i][j] = ch; } } }
fn add_site(side, kind, r, c) {
    let n = stats(kind).size.to_int();
    let id = this.add_thing(side, kind, c + n / 2.0, r + n / 2.0);
    this.ground_of(r, c, n, '#');
    id
}

/* ---- Missions ---- */

fn missions() { content("missions") }

fn begin(n) {
    let m = missions()[n - 1];
    this.mission = n; this.phase = "play"; this.wait = 0.0; this.helped = 0;
    this.fresh_view();
    this.groups = [[], [], []];
    let open = [];
    let seen = [];
    let dark = "";
    dark.pad(m.rows[0].len(), '0');
    for row in m.rows { let o = ""; for ch in row { o += if ch == '.' || ch == 's' || ch == ',' { '.' } else { '#' }; } open.push(o); seen.push(dark); }
    this.b = #{ side: m.side, all: [], land: m.rows, open: open, seen: seen, lit: [], look: [], left: #{}, next_id: 1, time: 0.0, turn: 0, soon: 0.0, second: 0.0, store: #{ you: [m.you.crystals, m.you.wood], foe: [m.foe.crystals, m.foe.wood] }, better: #{ you: 0, foe: 0 }, shots: [], goal: 0, goal_at: 0.0, ai: m.foe.ai, raids: m.raids ?? [], chest: m.chest, found: false, struck_at: -99.0, warned: -99.0, freed: 0, ease: 1.0, home: (), kept_at: 0.0, tally: (), saved: 0 };
    for side in ["you", "foe"] {
        for one in m[side].things {
            if is_site(one[0]) { this.add_site(side, one[0], one[1], one[2]); }
            else { this.add_thing(side, one[0], one[2] + 0.5, one[1] + 0.5); if side == "foe" { let i = this.b.all.len() - 1; this.b.all[i].home = [one[2] + 0.5, one[1] + 0.5]; } }
            if side == "you" && this.b.home == () { this.b.home = [this.b.all[0].x, this.b.all[0].z]; }
        }
    }
    // (Helpers begin with something to do)
    for i in 0..this.b.all.len() { if this.b.all[i].kind == "worker" { this.gather(i, if i % 3 == 2 { "t" } else { "c" }, this.b.all[i].x, this.b.all[i].z); } }
    this.uncover_now();
    this.count();
    this.make_mini();
    this.go_to(this.b.home[0], this.b.home[1] + 1.0);
    this.point = (); this.keep_point();
    this.tell("mission" + n);
}
fn fresh_view() { this.sel = []; this.press = (); this.loop_line = (); this.looping = false; this.placing = ""; this.still = false; this.cur = (); this.ring = 0.0; this.mark = (); this.says = ""; this.says_for = 0.0; }

// A checkpoint is kept when nobody has been hurt for a while, unless you had much more at the last one
fn keep_point() {
    let much = this.b.tally.you.fighters * 2 + this.b.tally.you.workers + this.b.store.you[0] / 80 + this.b.store.you[1] / 100;
    if this.point != () && much * 10 < this.point.much * 7 { return false; }
    this.b.kept_at = this.b.time;
    this.b.much = much;
    let point = this.b;
    point.all = point.all.map(|t| packed(t));
    this.point = point;
    true
}
// Back to the checkpoint, with more help each time
fn go_back() {
    this.helped += 1;
    this.b = this.point;
    this.b.all = this.b.all.map(|t| unpacked(t));
    this.fresh_view();
    this.phase = "play"; this.wait = 0.0;
    this.b.ease = max(1.0 - this.helped * 0.14, 0.3);
    this.b.store.you[0] += 90 * this.helped; this.b.store.you[1] += 60 * this.helped;
    let at = this.b.home;
    for t in this.b.all { if t.side == "you" && fights(t.kind) { at = [t.x, t.z]; break; } }
    for i in 0..min(this.helped * 2, 8) { let to = places_near(this.b.open, at[0], at[1], i + 1, 0.8); if to.len() > i { this.add_thing("you", if i % 2 == 0 { "guard" } else { "slinger" }, to[i][0], to[i][1]); } }
    if this.b.ai != () && this.b.ai.next != () { this.b.ai.next = max(this.b.ai.next, this.b.time + 45.0); }
    this.count(); this.uncover_now(); this.make_mini();
    this.go_to(at[0], at[1]);
    this.say("Some friends came to help!");
}

fn say(words) { this.says = words; this.says_for = 3.6; }
fn hush() {
    this.talk = []; this.said = 0;
    if this.phase == "told" { this.phase = "won"; this.wait = 0.4; }
}

/* ---- Counting, seeing, and goals ---- */

fn count() {
    let all = #{ you: #{ goos: 0, workers: 0, fighters: 0, idle: 0, room: 0, hearths: 0, has: #{} }, foe: #{ goos: 0, workers: 0, fighters: 0, idle: 0, room: 0, hearths: 0, has: #{} } };
    let ids = [];
    // (The small map shows them from here too, since going through everyone takes a moment)
    this.dots = [];
    let k = -1;
    for t in this.b.all {
        k += 1;
        if t.side == "none" { continue; }
        // (A building is remembered once it's been seen)
        if t.site && !t.known && this.is_seen(t.x, t.z) { this.b.all[k].known = true; }
        let a = all[t.side];
        if t.site {
            if t.done >= 1.0 { if t.kind == "hearth" { a.room += 8; a.hearths += 1; } else if t.kind == "burrow" { a.room += 5; } a.has[t.kind] = (a.has[t.kind] ?? 0) + 1; }
            for q in t.queue { if q != "better" { a.goos += 1; } }
        } else {
            a.goos += 1; a.has[t.kind] = (a.has[t.kind] ?? 0) + 1;
            if t.kind == "worker" { a.workers += 1; if t.job == "" { a.idle += 1; } } else { a.fighters += 1; }
        }
        all[t.side] = a;
        if t.side == "you" || t.known || this.is_seen(t.x, t.z) { this.dots.push([t.x, t.z, t.side == "foe", if t.site { 0.017 } else { 0.0095 }]); }
        if t.side == "you" { ids.push(t.id); }
    }
    for side in ["you", "foe"] { all[side].room = min(all[side].room, 28); }
    this.b.tally = all;
    if this.sel.len() > 0 { this.sel = this.sel.filter(|id| ids.contains(id)); }
}
fn uncover_now() { this.b.seen = uncover(this.b.seen, this.b.all, "you"); }
fn is_seen(x, z) { let r = z.to_int(); let c = x.to_int(); r >= 0 && c >= 0 && r < this.b.seen.len() && c < this.b.seen[0].len() && this.b.seen[r][c] == '2' }

fn goal_now() { let all = missions()[this.mission - 1].goals; if this.b.goal < all.len() { all[this.b.goal] } else { () } }
// How far along a goal is, and how much it needs
fn along(g) {
    switch g.kind {
        "have" => [min(this.b.tally.you.has[g.what] ?? 0, g.n), g.n],
        "fighters" => [min(this.b.tally.you.fighters, g.n), g.n],
        "pop" => { let left = 0; for t in this.b.all { if t.side == "foe" && (g.what == "all" || t.kind == g.what || (g.what == "sites" && t.site)) { left += 1; } } [if left == 0 { 1 } else { 0 }, 1] },
        "free" => [min(this.b.freed, g.n), g.n],
        "save" => [min(this.b.saved, g.n), g.n],
        "hold" => [min((this.b.time - this.b.goal_at).to_int(), g.n), g.n],
        "until" => [min(this.b.time.to_int(), g.n), g.n],
        "reach" => { let n = 0; for t in this.b.all { if t.side == "you" && !t.site && distance(t.x, t.z, g.at[1] + 0.5, g.at[0] + 0.5) < 3.5 { n += 1; } } let need = limit(this.b.tally.you.goos, 1, g.n); [min(n, need), need] },
        _ => [0, 1]
    }
}
// What to do about the goal next, in the first two missions: words, a place in the land to point at, or a button
fn next_step() {
    let g = this.goal_now();
    if demo() || g == () || this.mission > 2 || this.placing != "" || this.phase != "play" { return (); }
    let all = this.b.all;
    let first = if this.sel.len() > 0 { all.place_of("id", this.sel[0]) } else { -1 };
    let one = if first >= 0 { all[first].kind } else { "" };
    if g.kind == "have" {
        let helper = ();
        for t in all {
            if t.side != "you" { continue; }
            if t.kind == g.what && t.done != () && t.done < 1.0 { return #{ says: "The " + g.what + " is on its way. Your other helpers go on gathering." }; }
            if helper == () && t.kind == "worker" { helper = t; }
        }
        if one == "worker" { return #{ button: "o" + g.what }; }
        if helper == () || one != "" { return (); }
        return #{ says: "Tap a helper. Then pick the " + g.what + " here, and tap the grass.", at: [helper.x, helper.size + 0.5, helper.z] };
    }
    if g.kind == "fighters" {
        let you = this.b.tally.you;
        for t in all {
            if t.side != "you" || t.kind != "yard" || t.done < 1.0 { continue; }
            if t.queue.len() > 0 { return if one == "" { #{ says: "Somebody is learning to fight in your yard. You can call for more." } } else { () }; }
            if you.goos >= you.room { return if one == "" { #{ says: "There's no room for more goos. Tap a helper, and build another burrow." } } else { () }; }
            if one == "yard" { return #{ button: "oguard" }; }
            if one != "" { return (); }
            return #{ says: "Tap your yard, and call for fighters.", at: [t.x, 2.6, t.z] };
        }
        return ();
    }
    if g.kind == "pop" && one == "" { return #{ says: "Press the button with the shield to choose every fighter. Then lead them there.", button: "fighters" }; }
    ()
}
fn check_goal() {
    let g = this.goal_now();
    if g == () { return; }
    let a = this.along(g);
    if a[0] < a[1] { return; }
    this.b.goal += 1; this.b.goal_at = this.b.time;
    sound("goal");
    if this.goal_now() == () {
        this.phase = "win"; this.wait = 1.6; this.sel = []; this.placing = "";
        return;
    }
    this.say("Well done!");
    if g.tale != () { this.tell(g.tale); }
    if g.gift != () { for one in g.gift { let to = places_near(this.b.open, this.b.home[0], this.b.home[1] + 2.4, 1, 0.8)[0]; this.add_thing("you", one, to[0], to[1]); } }
    this.keep_point();
}

/* ---- Time ---- */

fn on_frame(seconds) {
    if this.talk_frame(seconds) { return true; }
    if this.says_for > 0.0 { this.says_for -= seconds; }
    if this.mark != () { this.mark.age += seconds; if this.mark.age > 0.6 { this.mark = (); } }
    if this.wait > 0.0 {
        this.wait -= seconds;
        if this.wait <= 0.0 && this.phase == "win" { this.win(); }
        if this.wait <= 0.0 && this.phase == "lose" { this.phase = "lost"; }
        if this.phase == "win" || this.phase == "lose" { this.b.all.walk(this.b.open, seconds * 0.4); }
        return true;
    }
    if this.phase != "play" { return true; }
    this.move_view(seconds);
    if this.still { return true; }
    this.pass(seconds);
    true
}

fn pass(seconds) {
    this.b.time += seconds;
    this.b.all.walk(this.b.open, seconds);
    // Each takes its turn to think, all of them about 4 times a second
    let n = this.b.all.len();
    let some = min(n, 1 + (n * seconds * 4.0).to_int());
    for k in 0..some {
        if this.b.turn >= this.b.all.len() { this.b.turn = 0; }
        let i = this.b.turn;
        let since = min(this.b.time - this.b.all[i].last, 1.0);
        this.b.all[i].last = this.b.time;
        this.think(i, since);
        this.b.turn += 1;
    }
    this.fly(seconds);
    this.b.soon += seconds;
    if this.b.soon >= 0.25 {
        this.b.soon = 0.0;
        this.b.all.find_foes();
        this.uncover_now();
        this.clear_away();
        this.count();
        this.look_about();
    }
    this.b.second += seconds;
    if this.b.second >= 1.0 {
        this.b.second = 0.0;
        this.foe_turn();
        this.make_mini();
        this.check_goal();
        this.check_loss();
        this.friends();
        if this.phase == "play" && this.b.time - this.b.kept_at > 50.0 && this.b.time - this.b.struck_at > 9.0 { this.keep_point(); }
    }
}

// A goal that takes very long brings friends, more of them each time, and foes who hit a little less hard
fn friends() {
    if this.phase != "play" || this.b.ai == () || this.b.tally.you.hearths == 0 || this.goal_now() == () { return; }
    let came = if this.b.came_for == this.b.goal { this.b.came } else { 0 };
    if came > 5 || this.b.time - this.b.goal_at < 270.0 + came * 100.0 { return; }
    this.b.came_for = this.b.goal; this.b.came = came + 1;
    this.b.ease = max(this.b.ease - 0.1, 0.3);
    for i in 0..min(3 + came, 7) { let to = places_near(this.b.open, this.b.home[0], this.b.home[1] + 2.4, i + 1, 0.8); if to.len() > i { this.add_thing("you", if i % 3 == 2 { "slinger" } else { "guard" }, to[i][0], to[i][1]); } }
    this.count();
    this.say("Friends came to lend a hand!"); sound("win");
}

fn check_loss() {
    if this.phase != "play" { return; }
    let you = this.b.tally.you;
    // With nobody to gather and nothing to pay a helper with, one comes by itself
    if you.hearths > 0 && you.workers == 0 && this.b.store.you[0] < 50 {
        let j = this.hearth_of("you", this.b.home[0], this.b.home[1]);
        let out = places_near(this.b.open, this.b.all[j].x, this.b.all[j].z + 2.4, 1, 0.8);
        if out.len() > 0 && !this.b.all[j].queue.contains("worker") { this.add_thing("you", "worker", out[0][0], out[0][1]); this.gather(this.b.all.len() - 1, "c", out[0][0], out[0][1]); this.say("Somebody came to help you gather"); }
    }
    let based = missions()[this.mission - 1].you.things[0][0] == "hearth";
    if (based && you.hearths == 0) || you.goos == 0 { this.phase = "lose"; this.wait = 1.4; this.sel = []; this.placing = ""; this.looping = false; this.loop_line = (); sound("lose"); }
}

fn win() {
    this.won_stars = 1 + (if this.helped == 0 { 1 } else { 0 }) + (if this.b.found { 1 } else { 0 });
    while this.stars.len() < this.mission { this.stars.push(0); }
    this.stars[this.mission - 1] = max(this.stars[this.mission - 1], this.won_stars);
    this.reached = max(this.reached, min(this.mission + 1, missions().len()));
    sound("win");
    this.phase = "won"; this.wait = 0.4;
    let was = this.told.len();
    this.tell("win" + this.mission);
    if this.told.len() > was { this.phase = "told"; this.wait = 0.0; }
}

// The chest, and friends in cages
fn look_about() {
    for t in this.b.all {
        if t.side != "you" || t.site { continue; }
        if !this.b.found && distance(t.x, t.z, this.b.chest[1] + 0.5, this.b.chest[0] + 0.5) < 1.3 { this.b.found = true; this.b.store.you[0] += 100; this.b.store.you[1] += 60; sound("goal"); this.say("A hidden chest! You get a star, and more to build with."); this.pop_at(this.b.chest[1] + 0.5, this.b.chest[0] + 0.5, "gold", 16); }
    }
    let i = 0;
    while i < this.b.all.len() {
        let t = this.b.all[i];
        if t.kind == "cage" {
            for u in this.b.all {
                if u.side == "you" && !u.site && distance(u.x, u.z, t.x, t.z) < 2.0 {
                    this.b.all.remove(i); i -= 1;
                    this.b.freed += 1;
                    let kinds = ["mender", "slinger", "big", "guard"];
                    for k in 0..2 { let to = places_near(this.b.open, t.x, t.z + 0.4, 2, 0.8); this.add_thing("you", kinds[(this.b.freed - 1 + k * 2) % 4], to[k % to.len()][0], to[k % to.len()][1]); }
                    sound("goal"); this.pop_at(t.x, t.z, "good", 14); this.say("They're free, and they're coming along!");
                    break;
                }
            }
        }
        i += 1;
    }
}

fn clear_away() {
    let i = 0;
    while i < this.b.all.len() {
        if this.b.all[i].hp > 0 || this.b.all[i].kind == "cage" { i += 1; continue; }
        let t = this.b.all.remove(i);
        if t.site {
            let n = t.size.to_int();
            this.ground_of((t.z - t.size / 2.0).round().to_int(), (t.x - t.size / 2.0).round().to_int(), n, '.');
            if this.is_seen(t.x, t.z) || t.side == "you" { this.pop_at(t.x, t.z, "stone", 24); sound("crash"); }
            // (The other side builds what it lost again, once)
            if t.side == "foe" && this.b.ai != () && t.kind != "hearth" && !t.again { this.b.ai.plan.push([t.kind, (t.z - t.size / 2.0).round().to_int(), (t.x - t.size / 2.0).round().to_int(), true]); }
        } else if this.is_seen(t.x, t.z) { this.pop_at(t.x, t.z, this.color_of(t.side, t.kind), 14); sound("pop"); }
    }
}
fn pop_at(x, z, color, n) { let s = this.seen_at(x, 0.4, z); if s[0] > -0.1 && s[0] < 1.1 && s[1] > -0.1 && s[1] < view_height() + 0.1 { burst(s[0], s[1], color, n); } }

/* ---- What each does ---- */

fn think(i, since) {
    let t = this.b.all[i];
    if t.hp <= 0 || t.side == "none" { return; }
    // Your goos feel better after a rest
    if t.side == "you" && !t.site && t.hp < t.most && this.b.time - t.struck > 7.0 { this.b.all[i].hp = min(t.hp + since * t.most * 0.035, t.most); }
    if t.site { this.think_site(i, t, since); }
    else if t.kind == "worker" { this.think_worker(i, t, since); }
    else if t.kind == "mender" { this.think_mender(i, t); }
    else { this.think_fighter(i, t); }
}

fn think_site(i, t, since) {
    if t.done < 1.0 {
        // When nobody is building it, the closest helper who isn't building something else comes
        if t.side != "you" { return; }
        let best = 99.0; let who = 0;
        for f in this.b.all {
            if f.side != "you" || f.kind != "worker" { continue; }
            if f.job == "build" { if f.target == t.id { return; } continue; }
            let d = distance(f.x, f.z, t.x, t.z);
            if f.job != "go" && d < best { best = d; who = f.id; }
        }
        if who > 0 { this.set_building(who, t.id); }
        return;
    }
    if t.kind == "tower" && t.foe != () && t.ready <= this.b.time { let j = this.b.all.place_of("id", t.foe); if j >= 0 { this.b.all[i].ready = this.b.time + t.rate; this.shoot(t, j, 2.1); } }
    if t.queue.len() == 0 { return; }
    let what = t.queue[0];
    // (The other side takes longer, so an attack that went well counts for something)
    let need = cost(what)[2] * if t.side == "foe" { 2.0 } else { 1.0 };
    this.b.all[i].made = t.made + since;
    if t.made + since < need { return; }
    this.b.all[i].made = 0.0;
    this.b.all[i].queue.remove(0);
    if what == "better" { this.b.better[t.side] += 1; if t.side == "you" { sound("goal"); this.say("All your goos are stronger now!"); } return; }
    let out = places_near(this.b.open, t.x, t.z + t.size / 2.0 + 0.7, 1, 0.8);
    if out.len() == 0 { return; }
    this.add_thing(t.side, what, out[0][0], out[0][1]);
    let k = this.b.all.len() - 1;
    if t.side == "you" { sound("ready"); }
    if what == "worker" {
        let node = if t.rally != () { this.node_at(t.rally[0], t.rally[1]) } else { () };
        if node != () { this.gather(k, node[2], t.rally[0], t.rally[1]); }
        else if t.rally != () { this.send([this.b.all[k].id], t.rally[0], t.rally[1]); }
        else { this.gather(k, this.short_of(t.side), t.x, t.z); }
    } else if t.rally != () { this.send([this.b.all[k].id], t.rally[0], t.rally[1]); }
    else { let to = places_near(this.b.open, t.x, t.z + t.size / 2.0 + 1.8, 9, 0.85); this.b.all[k].to = to[random(to.len())]; this.b.all[k].home = this.b.all[k].to; }
}

fn think_fighter(i, t) {
    let j = -1;
    if t.job == "fight" { j = this.b.all.place_of("id", t.target); if j < 0 || this.b.all[j].hp <= 0 { j = -1; t.job = ""; this.b.all[i].job = ""; } }
    else if t.foe != () && t.brave { j = this.b.all.place_of("id", t.foe); }
    if j >= 0 { this.go_for(i, t, j); return; }
    if t.chasing {
        // Back to what it was doing
        this.b.all[i].chasing = false;
        this.b.all[i].near = 0.15;
        this.b.all[i].to = if t.job == "go" { t.goal } else { t.home };
        return;
    }
    if t.to == () { if t.job == "go" { this.b.all[i].job = ""; this.b.all[i].home = [t.x, t.z]; } if !t.brave { this.b.all[i].brave = true; } }
}
// Closer to a foe, or a strike when it's near enough
fn go_for(i, t, j) {
    let f = this.b.all[j];
    let room = t.range + (t.size + f.size) / 2.0 + if f.site { 0.5 } else { 0.0 };
    let d = distance(t.x, t.z, f.x, f.z);
    if t.home == () { this.b.all[i].home = [t.x, t.z]; }
    if !t.chasing { this.b.all[i].pace = stats(t.kind).pace; }
    // (Where something is in the way, as near as it can get will do)
    if d > room + if t.to == () && t.chasing { 1.05 } else { 0.12 } { this.b.all[i].to = [f.x, f.z]; this.b.all[i].near = room; this.b.all[i].chasing = true; return; }
    this.b.all[i].to = ();
    this.b.all[i].chasing = true;
    this.b.all[i].turn = atan(f.x - t.x, f.z - t.z) * 57.296;
    if t.ready > this.b.time { return; }
    this.b.all[i].ready = this.b.time + t.rate;
    this.b.all[i].hits = this.b.time;
    if t.range > 1.0 { this.shoot(t, j, 0.5); return; }
    let much = this.power(t) * if f.site && t.kind == "big" { 2.0 } else { 1.0 };
    this.hurt(j, much, t);
    if t.kind == "big" { for k in 0..this.b.all.len() { let o = this.b.all[k]; if k != j && o.side == f.side && !o.site && distance(o.x, o.z, f.x, f.z) < 1.1 { this.hurt(k, much * 0.4, t); } } }
    if this.is_seen(t.x, t.z) { sound(if t.kind == "big" { "thump" } else { "hit" }); }
}
fn power(t) { t.hit * (1.0 + this.b.better[t.side] * 0.18) * if t.side == "foe" { this.b.ease } else { 1.0 } }
fn shoot(t, j, y) { this.b.shots.push(#{ x: t.x, z: t.z, y: y, id: this.b.all[j].id, hit: this.power(t), side: t.side, from: t.id, age: 0.0, far: max(distance(t.x, t.z, this.b.all[j].x, this.b.all[j].z), 0.5) }); if this.is_seen(t.x, t.z) { sound("sling"); } }
fn fly(seconds) {
    let i = 0;
    while i < this.b.shots.len() {
        let s = this.b.shots[i];
        this.b.shots[i].age += seconds * 9.0 / s.far;
        if s.age < 1.0 { i += 1; continue; }
        let j = this.b.all.place_of("id", s.id);
        if j >= 0 { this.hurt(j, s.hit, #{ id: s.from, side: s.side }); }
        this.b.shots.remove(i);
    }
}
fn hurt(j, much, from) {
    let f = this.b.all[j];
    if f.hp <= 0 { return; }
    let much = much / (1.0 + this.b.better[f.side] * 0.18);
    this.b.all[j].hp = f.hp - much;
    this.b.all[j].struck = this.b.time;
    if f.side == "you" {
        this.b.struck_at = this.b.time;
        // Told once in a while, unless you're looking already
        if this.b.time - this.b.warned > 14.0 { this.b.warned = this.b.time; let s = this.seen_at(f.x, 0.0, f.z); if s[0] < 0.0 || s[0] > 1.0 || s[1] < 0.1 || s[1] > 1.2 { sound("alarm"); this.say(if demo() { if f.site { "They're at the buildings!" } else { "Goos are being bumped!" } } else if f.site { "They're at your buildings!" } else { "Your goos are being bumped!" }); this.b.trouble = [f.x, f.z, this.b.time]; } }
    } else if this.b.ai != () && (f.site || f.kind == "worker") { this.b.ai.alarm = [f.x, f.z, this.b.time]; }
    if f.site { return; }
    // Whoever stands about goes after somebody shooting from afar
    if fights(f.kind) && f.kind != "mender" && f.job == "" && f.foe == () { this.b.all[j].job = "fight"; this.b.all[j].target = from.id; }
}

fn think_mender(i, t) {
    // Whoever nearby is hurt the most, as a part of all it has, and whether friends are in a fight
    let best = 0.97;
    let who = -1;
    let fight = false;
    for j in 0..this.b.all.len() {
        let f = this.b.all[j];
        if f.side != t.side || f.site || j == i || f.hp <= 0 || distance(f.x, f.z, t.x, t.z) > 5.5 { continue; }
        if f.foe != () && f.kind != "worker" { fight = true; }
        let part = f.hp / (f.most * 1.0);
        if part < best { best = part; who = j; }
    }
    if who >= 0 {
        let f = this.b.all[who];
        if distance(f.x, f.z, t.x, t.z) <= t.range {
            if t.ready <= this.b.time {
                this.b.all[who].hp = min(f.hp + t.hit * (1.0 + this.b.better[t.side] * 0.18), f.most);
                this.b.all[who].mended = this.b.time;
                this.b.all[i].ready = this.b.time + t.rate; this.b.all[i].hits = this.b.time;
            }
            if fight || t.job != "go" { this.b.all[i].to = (); }
        } else if t.job != "go" || fight {
            if t.home == () { this.b.all[i].home = [t.x, t.z]; }
            this.b.all[i].to = [f.x, f.z]; this.b.all[i].near = t.range - 0.3; this.b.all[i].chasing = true;
        }
        if fight || t.job != "go" { return; }
    } else if fight && t.brave { this.b.all[i].to = (); this.b.all[i].chasing = true; return; }
    // On its way again
    if t.job == "go" {
        if t.chasing || (t.to == () && distance(t.x, t.z, t.goal[0], t.goal[1]) > 3.0 && t.tries < 3) { this.b.all[i].chasing = false; this.b.all[i].tries += 1; this.b.all[i].to = t.goal; this.b.all[i].near = 1.6; }
        else if t.to == () { this.b.all[i].job = ""; this.b.all[i].home = [t.x, t.z]; }
        return;
    }
    if t.chasing && t.to == () { this.b.all[i].chasing = false; this.b.all[i].near = 0.15; if t.home != () { this.b.all[i].to = t.home; } }
}

/* ---- Helpers ---- */

// Which square with crystals or a tree is at a place, as [row, column, letter]
fn node_at(x, z) {
    let r = z.to_int(); let c = x.to_int();
    if r < 0 || c < 0 || r >= this.b.land.len() || c >= this.b.land[0].len() { return (); }
    let ch = this.b.land[r][c];
    if ch == 'c' || ch == 't' { [r, c, "" + ch] } else { () }
}
fn gather(i, what, x, z) {
    let at = closest_square(this.b.land, what, x, z);
    this.b.all[i].thin = false;
    if at == () || distance(at[1], at[0], x, z) > 16.0 { this.b.all[i].job = ""; this.b.all[i].to = (); return; }
    this.b.all[i].pace = stats("worker").pace; this.b.all[i].job = "gather"; this.b.all[i].what = what; this.b.all[i].node = at; this.b.all[i].tries = 0; this.b.all[i].thin = true; this.b.all[i].home = ();
    this.walk_to_node(i);
}
// What you have too little of. More crystals than wood are needed, and the other side only ever wants crystals
fn short_of(side) { if side == "you" && this.b.store[side][1] * 2 < this.b.store[side][0] { "t" } else { "c" } }
fn walk_to_node(i) { let t = this.b.all[i]; this.b.all[i].to = [t.node[1] + 0.5, t.node[0] + 0.5]; this.b.all[i].near = 1.2; }
fn hearth_of(side, x, z) {
    let best = 999.0;
    let found = -1;
    for j in 0..this.b.all.len() { let s = this.b.all[j]; if s.kind == "hearth" && s.side == side && s.done >= 1.0 { let d = distance(s.x, s.z, x, z); if d < best { best = d; found = j; } } }
    found
}

fn think_worker(i, t, since) {
    if t.job == "gather" {
        if t.load < 10.0 {
            let n = t.node;
            if ("" + this.b.land[n[0]][n[1]]) != t.what { this.gather(i, t.what, n[1] + 0.5, n[0] + 0.5); return; }
            if distance(t.x, t.z, n[1] + 0.5, n[0] + 0.5) < if t.to == () { 2.25 } else { 1.45 } {
                this.b.all[i].to = ();
                this.b.all[i].turn = atan(n[1] + 0.5 - t.x, n[0] + 0.5 - t.z) * 57.296;
                this.b.all[i].load = t.load + since * 4.0;
                this.b.all[i].hits = this.b.time;
                if t.load + since * 4.0 < 10.0 { return; }
                this.b.all[i].load = 10.0;
                this.use_up(n);
                let j = this.hearth_of(t.side, t.x, t.z);
                if j < 0 { this.b.all[i].job = ""; return; }
                this.b.all[i].to = [this.b.all[j].x, this.b.all[j].z]; this.b.all[i].near = 2.3;
            } else if t.to == () {
                // (It couldn't get there)
                this.b.all[i].tries += 1;
                if t.tries > 3 { this.gather(i, t.what, t.x, t.z); this.b.all[i].tries = t.tries + 1; if t.tries > 7 { this.b.all[i].job = ""; this.b.all[i].thin = false; } return; }
                this.walk_to_node(i);
            }
            return;
        }
        let j = this.hearth_of(t.side, t.x, t.z);
        if j < 0 { this.b.all[i].job = ""; return; }
        let h = this.b.all[j];
        if distance(t.x, t.z, h.x, h.z) < if t.to == () { 3.4 } else { 2.6 } {
            let k = if t.what == "c" { 0 } else { 1 };
            this.b.store[t.side][k] += 10;
            if t.side == "you" { if k == 0 { this.b.saved += 10; } sound("store"); }
            this.b.all[i].load = 0.0; this.b.all[i].tries = 0;
            this.walk_to_node(i);
        } else if t.to == () { this.b.all[i].to = [h.x, h.z]; this.b.all[i].near = 2.3; }
        return;
    }
    if t.job == "build" {
        let j = this.b.all.place_of("id", t.target);
        if j < 0 { this.back_to_work(i); return; }
        let s = this.b.all[j];
        if s.done >= 1.0 && s.hp >= s.most { this.back_to_work(i); return; }
        if distance(t.x, t.z, s.x, s.z) > s.size / 2.0 + if t.to == () { 2.1 } else { 1.35 } {
            if t.to == () { this.b.all[i].to = [s.x, s.z]; this.b.all[i].near = s.size / 2.0 + 1.0; this.b.all[i].tries += 1; if t.tries > 8 { this.back_to_work(i); } }
            return;
        }
        this.b.all[i].to = (); this.b.all[i].hits = this.b.time;
        this.b.all[i].turn = atan(s.x - t.x, s.z - t.z) * 57.296;
        if s.done < 1.0 {
            let part = since / cost(s.kind)[2];
            this.b.all[j].done = min(s.done + part, 1.0);
            this.b.all[j].hp = min(s.hp + s.most * 0.85 * part, s.most);
            if s.done + part >= 1.0 && t.side == "you" { sound("built"); this.pop_at(s.x, s.z, "gold", 14); if s.kind == "burrow" { this.say("Room for 5 more goos"); } }
        } else { this.b.all[j].hp = min(s.hp + since * 14.0, s.most); }
        return;
    }
    if t.job == "fight" { this.think_fighter(i, t); return; }
    if t.job == "go" && t.to == () { this.b.all[i].job = ""; }
}
// After building: the next unfinished one close by, or what it carried before
fn back_to_work(i) {
    let t = this.b.all[i];
    this.b.all[i].tries = 0;
    for s in this.b.all { if s.site && s.side == t.side && s.done < 1.0 && distance(s.x, s.z, t.x, t.z) < 9.0 { this.b.all[i].job = "build"; this.b.all[i].target = s.id; this.b.all[i].to = (); return; } }
    this.gather(i, if t.what == "" || (t.side == "you" && this.b.store.you[0] + this.b.store.you[1] > 400) { this.short_of(t.side) } else { t.what }, t.x, t.z);
}
// Takes a load from a square. A tree is 4 of them, and crystals are 40
fn use_up(n) {
    let key = n[0] + "_" + n[1];
    let ch = this.b.land[n[0]][n[1]];
    let left = (this.b.left[key] ?? if ch == 't' { 4 } else { 40 }) - 1;
    this.b.left[key] = left;
    if left > 0 { return; }
    this.b.land[n[0]][n[1]] = if ch == 't' { ',' } else { '.' };
    this.b.open[n[0]][n[1]] = '.';
    let k = n[0] / 8 * 20 + n[1] / 8;
    while this.b.look.len() <= k { this.b.look.push(0); }
    this.b.look[k] += 1;
}

/* ---- Building and training ---- */

fn can_pay(side, price) { this.b.store[side][0] >= price[0] && this.b.store[side][1] >= price[1] }
fn pay(side, price) { this.b.store[side][0] -= price[0]; this.b.store[side][1] -= price[1]; }

// Whether something n by n fits, with a way to walk around it
fn fits_at(n, r, c, side) {
    let rows = this.b.open.len(); let cols = this.b.open[0].len();
    if r < 1 || c < 1 || r + n >= rows || c + n >= cols { return false; }
    for i in r - 1..r + n + 1 { for j in c - 1..c + n + 1 {
        let inside = i >= r && j >= c && i < r + n && j < c + n;
        let open = this.b.open[i][j] == '.';
        if inside { if !open || (side == "you" && this.b.seen[i][j] == '0') { return false; } }
        else if !open { let l = this.b.land[i][j]; if l == '.' || l == 's' || l == ',' || l == 'c' { return false; } }
    } }
    true
}
// The closest good place to one, as [row, column] of its top left, or ()
fn best_place(n, x, z, side, reach) {
    let r0 = (z - n / 2.0).round().to_int(); let c0 = (x - n / 2.0).round().to_int();
    let best = 99.0;
    let found = ();
    for i in -reach..reach + 1 { for j in -reach..reach + 1 { let d = distance(0, 0, i, j); if d < best && this.fits_at(n, r0 + i, c0 + j, side) { best = d; found = [r0 + i, c0 + j]; } } }
    found
}
fn start_site(side, kind, r, c, builders) {
    this.pay(side, cost(kind));
    let id = this.add_site(side, kind, r, c);
    let k = this.b.all.len() - 1;
    this.b.all[k].done = 0.02; this.b.all[k].hp = this.b.all[k].most * 0.15;
    for b in builders { this.set_building(b, id); }
    id
}
fn set_building(who, id) { let i = this.b.all.place_of("id", who); if i < 0 || this.b.all[i].kind != "worker" { return; } this.b.all[i].job = "build"; this.b.all[i].target = id; this.b.all[i].to = (); this.b.all[i].tries = 0; this.b.all[i].thin = true; }

fn train(id, what) {
    let i = this.b.all.place_of("id", id);
    if i < 0 { return false; }
    let t = this.b.all[i];
    let mine = t.side == "you";
    if t.done < 1.0 || t.queue.len() >= 4 { return false; }
    if what == "better" && (this.b.better[t.side] >= 3 || t.queue.contains("better")) { return false; }
    let price = this.price(what, t.side);
    if !this.can_pay(t.side, price) { if mine { this.say(if this.b.store.you[0] < price[0] { "You need more crystals" } else { "You need more wood" }); sound("no"); } return false; }
    if what != "better" && this.b.tally[t.side].goos >= this.b.tally[t.side].room { if mine { this.say(if this.b.tally.you.room >= 28 { "That's all the goos you can lead" } else { "No room! Build a burrow" }); sound("no"); } return false; }
    this.pay(t.side, price);
    this.b.all[i].queue.push(what);
    if what != "better" { this.b.tally[t.side].goos += 1; }
    true
}
fn price(what, side) { let p = cost(what); if what == "better" { let n = this.b.better[side]; [p[0] + n * 80, p[1] + n * 80] } else { p } }

/* ---- The other side ---- */

fn foe_turn() {
    // Those who come from the map's edge
    while this.b.raids.len() > 0 && this.b.raids[0][0] <= this.b.time {
        let raid = this.b.raids.remove(0);
        let at = places_near(this.b.open, raid[2] + 0.5, raid[1] + 0.5, raid[3].len(), 0.9);
        for k in 0..raid[3].len() { this.add_thing("foe", raid[3][k], at[k % at.len()][0], at[k % at.len()][1]); let i = this.b.all.len() - 1; this.b.all[i].job = "go"; this.b.all[i].goal = this.b.home; this.b.all[i].to = this.b.home; this.b.all[i].near = 2.4; this.b.all[i].home = this.b.home; }
        this.say(raid[4] ?? "Here they come!"); sound("alarm");
        this.b.trouble = [raid[2] + 0.5, raid[1] + 0.5, this.b.time];
    }
    let a = this.b.ai;
    if a == () { return; }
    let mine = this.b.tally.foe;
    let hearth = -1;
    let ready = [];
    let crew = [];
    let unbuilt = ();
    let built = [];
    for i in 0..this.b.all.len() {
        let t = this.b.all[i];
        if t.side != "foe" { continue; }
        if t.site {
            if t.done < 1.0 { unbuilt = t.id; continue; }
            if t.kind == "hearth" { hearth = i; } else if t.queue.len() == 0 { built.push([t.kind, t.id]); }
        } else if t.kind == "worker" { crew.push(i); if t.job == "" { this.gather(i, if t.id % 3 == 0 { "t" } else { "c" }, t.x, t.z); } if t.job == "build" { unbuilt = 0; } }
        else if t.job == "" && !t.post { ready.push(i); }
    }
    if hearth >= 0 && mine.workers < a.workers && this.b.all[hearth].queue.len() == 0 { this.train(this.b.all[hearth].id, "worker"); }
    if crew.len() > 0 {
        if unbuilt != () && unbuilt != 0 { this.set_building(this.b.all[crew[0]].id, unbuilt); }
        else if unbuilt == () && a.plan.len() > 0 && this.can_pay("foe", cost(a.plan[0][0])) {
            let p = this.b.ai.plan.remove(0);
            let n = stats(p[0]).size.to_int();
            let at = this.best_place(n, p[2] + n / 2.0, p[1] + n / 2.0, "foe", 3);
            if at != () { this.start_site("foe", p[0], at[0], at[1], [this.b.all[crew[0]].id]); this.b.all[this.b.all.len() - 1].again = p.len() > 3; }
        }
    }
    if mine.fighters < a.most && (a.plan.len() == 0 || this.b.store.foe[0] > 160) {
        for s in built { let can = trains(s[0]).filter(|k| k != "better"); if can.len() > 0 { let what = can[if s[0] == "yard" && a.count % 5 > 2 { 1 } else { 0 }]; if this.train(s[1], what) { this.b.ai.count += 1; } } }
    }
    // Someone at home needs help
    if a.alarm != () && this.b.time - a.alarm[2] < 3.0 { for i in ready { let t = this.b.all[i]; if t.foe == () && distance(t.x, t.z, a.alarm[0], a.alarm[1]) < 18.0 { this.b.all[i].job = "go"; this.b.all[i].goal = [a.alarm[0], a.alarm[1]]; this.b.all[i].to = this.b.all[i].goal; this.b.all[i].near = 2.0; } } return; }
    if a.next != () && this.b.time >= a.next && ready.len() >= min(a.size, a.most) {
        let to = this.b.home;
        for i in ready { if this.b.all[i].foe != () { continue; } this.b.all[i].job = "go"; this.b.all[i].goal = to; this.b.all[i].to = to; this.b.all[i].near = 2.4; }
        this.b.ai.next = this.b.time + a.every; this.b.ai.size = min(a.size + a.more, a.most - 1);
    }
}

/* ---- The view ---- */

fn wide() { 10.4 }
fn seen_at(x, y, z) { [0.5 + (x - this.cx) / wide(), 0.72 + ((z - this.cz) * 0.841 - y * 0.541) / wide()] }
fn place_at(x, y) { [this.cx + (x - 0.5) * wide(), this.cz + (y - 0.72) * wide() / 0.841] }
fn go_to(x, z) {
    let cols = this.b.land[0].len(); let rows = this.b.land.len();
    this.cx = limit(x * 1.0, wide() * 0.5 - 0.8, cols - wide() * 0.5 + 0.8);
    this.cz = limit(z * 1.0, wide() * 0.5 / 0.841, rows - wide() * 0.42 / 0.841);
}
fn mini_box() { [0.755, 0.17, 0.225, 0.225] }
fn in_mini(x, y) { let m = mini_box(); x > m[0] && y > m[1] && x < m[0] + m[2] && y < m[1] + m[3] }
fn jump_mini(x, y) { let m = mini_box(); this.go_to((x - m[0]) / m[2] * this.b.land[0].len(), (y - m[1]) / m[3] * this.b.land.len()); }

fn move_view(seconds) {
    let dx = (if held("d") { 1.0 } else { 0.0 }) - (if held("a") { 1.0 } else { 0.0 });
    let dz = (if held("s") { 1.0 } else { 0.0 }) - (if held("w") { 1.0 } else { 0.0 });
    if dx != 0.0 || dz != 0.0 { this.go_to(this.cx + dx * seconds * 13.0, this.cz + dz * seconds * 13.0); }
    dx = (if held("ArrowRight") { 1.0 } else { 0.0 }) - (if held("ArrowLeft") { 1.0 } else { 0.0 });
    dz = (if held("ArrowDown") { 1.0 } else { 0.0 }) - (if held("ArrowUp") { 1.0 } else { 0.0 });
    if this.cur != () {
        if dx != 0.0 || dz != 0.0 {
            let x = limit(this.cur[0] + dx * seconds * 9.0, 0.5, this.b.land[0].len() - 0.5); let z = limit(this.cur[1] + dz * seconds * 9.0, 0.5, this.b.land.len() - 0.5);
            this.cur = [x, z];
            // The view follows it past the middle
            this.go_to(limit(this.cx, x - 3.4, x + 3.4), limit(this.cz, z - 3.4, z + 3.6));
        }
        if held("l") { this.ring = min(this.ring + seconds * 4.0, 5.0); }
        else if this.ring > 0.0 { let c = this.cur; let r = this.ring; this.ring = 0.0; this.choose(|t| distance(t.x, t.z, c[0], c[1]) < r); }
    }
    // A group's button, held down, keeps who's chosen now
    let on = 0;
    for g in 1..4 { if pressing("g" + g) || held("" + g) { on = g; } }
    if on > 0 && on == this.held_group { let was = this.holding; this.holding += seconds; if was < 0.5 && this.holding >= 0.5 { this.keep_group(on); } } else { this.holding = 0.0; this.held_group = on; }
}
fn keep_group(g) { let all = []; for id in this.sel { let i = this.b.all.place_of("id", id); if i >= 0 && !this.b.all[i].site { all.push(id); } } if all.len() == 0 { return; } this.groups[g - 1] = all; sound("built"); this.say("They're group " + g + " now"); }
fn choose_group(g) {
    if this.holding >= 0.5 { return; }
    let all = [];
    for id in this.groups[g - 1] { if this.b.all.place_of("id", id) >= 0 { all.push(id); } }
    if all.len() == 0 { if this.sel.len() > 0 { this.keep_group(g); } else { this.say("Choose some goos, then press " + g); } return; }
    let same = this.sel.len() == all.len();
    for id in all { if !this.sel.contains(id) { same = false; } }
    this.sel = all; this.placing = ""; sound("tap");
    // (Chosen already, so take me there)
    if same { let i = this.b.all.place_of("id", all[0]); this.go_to(this.b.all[i].x, this.b.all[i].z); }
}

// Chooses your goos a test says yes to: fighters when there are any, and helpers otherwise
fn choose(test) {
    let some = [];
    let crew = [];
    for t in this.b.all { if t.side == "you" && !t.site && test.call(t) { if t.kind == "worker" { crew.push(t.id); } else { some.push(t.id); } } }
    let all = if some.len() > 0 { some } else { crew };
    this.placing = "";
    if all.len() > 0 { this.sel = all; sound("tap"); }
}
fn all_fighters() { this.choose(|t| t.kind != "worker"); if this.b.tally.you.fighters == 0 { this.sel = []; this.say("You have no fighters yet"); } }
fn idle_helper() {
    // One after another, so each press shows the next
    let first = (); let next = ();
    let now = if this.sel.len() == 1 { this.sel[0] } else { 0 };
    for t in this.b.all { if t.side == "you" && t.kind == "worker" && t.job == "" { if first == () { first = t; } if next == () && t.id > now { next = t; } } }
    let one = next ?? first;
    // (Nobody idle: any helper will do, since you want something built)
    if one == () { for t in this.b.all { if t.side == "you" && t.kind == "worker" && (t.job != "build" || this.b.tally.you.workers < 2) { if t.id > now && t.id != now { one = t; break; } if one == () { one = t; } } } }
    if one == () { return; }
    this.sel = [one.id]; this.placing = ""; sound("tap");
    this.go_to(one.x, one.z);
}

/* ---- Orders ---- */

fn send(ids, x, z) {
    let to = places_near(this.b.open, x, z, ids.len(), 0.85);
    if to.len() == 0 { return; }
    // A group goes as fast as its slowest, so it gets there together
    let slow = 9.0;
    for id in ids { let i = this.b.all.place_of("id", id); if i >= 0 && !this.b.all[i].site { slow = min(slow, stats(this.b.all[i].kind).pace); } }
    for k in 0..ids.len() {
        let i = this.b.all.place_of("id", ids[k]);
        if i < 0 || this.b.all[i].site { continue; }
        let t = this.b.all[i];
        let at = to[k % to.len()];
        // Sent away from a fight, it goes without stopping
        this.b.all[i].brave = !(t.foe != () && t.chasing && distance(at[0], at[1], t.x, t.z) > 3.5);
        this.b.all[i].job = "go"; this.b.all[i].goal = at; this.b.all[i].to = at; this.b.all[i].pace = slow; this.b.all[i].tries = 0;
        // (Those who mend or shoot stay a little behind)
        this.b.all[i].near = if ids.len() < 4 { 0.15 } else { switch t.kind { "mender" => 1.6, "slinger" => 0.9, _ => 0.15 } };
        this.b.all[i].chasing = false; this.b.all[i].thin = false; this.b.all[i].home = at;
    }
}
fn mark_at(x, z, color) { this.mark = #{ x: x, z: z, age: 0.0, color: color }; }

// The closest thing to a place that a test says yes to, within reach of its edge
fn thing_at(x, z, extra, test) {
    let best = 99.0;
    let found = -1;
    for i in 0..this.b.all.len() { let t = this.b.all[i]; if t.hp <= 0 { continue; } let d = max(distance(t.x, t.z, x, z) - t.size / 2.0, 0.0); if d < extra && d < best && test.call(t) { best = d; found = i; } }
    found
}

// A tap on the map. With `only_send`, it never chooses anyone, as with the right mouse button
fn tap(x, z, only_send) {
    if this.placing != "" { this.place(x, z); return; }
    let chosen = if this.sel.len() > 0 { this.b.all.place_of("id", this.sel[0]) } else { -1 };
    let of_site = chosen >= 0 && this.b.all[chosen].site;
    let own = if only_send { -1 } else { this.thing_at(x, z, 0.3, |t| t.side == "you" && !t.site) };
    if own >= 0 {
        let t = this.b.all[own];
        if this.sel.len() == 1 && this.sel[0] == t.id {
            // Again: all like it in view
            let all = [];
            for o in this.b.all { if o.side == "you" && o.kind == t.kind { let s = this.seen_at(o.x, 0.0, o.z); if s[0] > 0.0 && s[0] < 1.0 && s[1] > 0.1 && s[1] < 1.22 { all.push(o.id); } } }
            this.sel = all;
        } else { this.sel = [t.id]; }
        sound("tap");
        return;
    }
    let site = this.thing_at(x, z, 0.2, |t| t.side == "you" && t.site);
    let crew = [];
    if !of_site { for id in this.sel { let i = this.b.all.place_of("id", id); if i >= 0 && this.b.all[i].kind == "worker" { crew.push(id); } } }
    if site >= 0 && !of_site {
        let s = this.b.all[site];
        if crew.len() > 0 && (s.done < 1.0 || s.hp < s.most) { for id in crew { this.set_building(id, s.id); } this.mark_at(s.x, s.z, "good"); sound("order"); return; }
    }
    if site >= 0 && !only_send { this.sel = [this.b.all[site].id]; sound("tap"); return; }
    if this.sel.len() == 0 { return; }
    if of_site {
        if trains(this.b.all[chosen].kind).len() > 0 && this.b.open[limit(z.to_int(), 0, this.b.open.len() - 1)][limit(x.to_int(), 0, this.b.open[0].len() - 1)] == '.' || this.node_at(x, z) != () { this.b.all[chosen].rally = [x, z]; this.mark_at(x, z, "gold"); sound("order"); this.say("New goos will go there"); } else { this.sel = []; }
        return;
    }
    let foe = -1;
    let best = 99.0;
    for i in 0..this.b.all.len() { let t = this.b.all[i]; if t.side != "foe" { continue; } let d = max(distance(t.x, t.z, x, z) - t.size / 2.0, 0.0); if d < 0.45 && d < best && (this.is_seen(t.x, t.z) || t.known) { best = d; foe = i; } }
    if foe >= 0 {
        let id = this.b.all[foe].id;
        for s in this.sel { let i = this.b.all.place_of("id", s); if i < 0 { continue; } if this.b.all[i].kind == "mender" { continue; } this.b.all[i].job = "fight"; this.b.all[i].target = id; this.b.all[i].brave = true; this.b.all[i].thin = false; this.b.all[i].home = (); }
        let menders = []; for s in this.sel { let i = this.b.all.place_of("id", s); if i >= 0 && this.b.all[i].kind == "mender" { menders.push(s); } }
        if menders.len() > 0 { this.send(menders, (x + this.b.all[chosen].x) / 2.0, (z + this.b.all[chosen].z) / 2.0); }
        this.mark_at(this.b.all[foe].x, this.b.all[foe].z, "bad"); sound("order");
        return;
    }
    let node = this.node_at(x, z);
    if node != () && crew.len() > 0 {
        for id in crew { let i = this.b.all.place_of("id", id); let r = random(3) - 1; this.gather(i, node[2], x + r, z); }
        if crew.len() == this.sel.len() { this.mark_at(x, z, "good"); sound("order"); return; }
        this.send(this.sel.filter(|id| !crew.contains(id)), x, z);
    } else { this.send(this.sel, x, z); }
    this.mark_at(x, z, "good"); sound("order");
}
fn place(x, z) {
    let n = stats(this.placing).size.to_int();
    let price = cost(this.placing);
    let at = this.best_place(n, x, z, "you", 3);
    if at == () { this.say("There's no room there"); sound("no"); return; }
    if !this.can_pay("you", price) { this.say("You can't afford that yet"); sound("no"); this.placing = ""; return; }
    this.start_site("you", this.placing, at[0], at[1], this.sel);
    this.placing = "";
    sound("order");
}

/* ---- Touch, mouse, keys, and controllers ---- */

fn on_press(x, y) {
    if this.phase != "play" { return false; }
    this.cur = ();
    this.press = #{ x: x, y: y, cx: this.cx, cz: this.cz, moved: false, mini: in_mini(x, y) };
    if this.press.mini { this.jump_mini(x, y); return true; }
    if this.looping || pressing("loop") || held("l") { this.loop_line = [[x, y]]; }
    true
}
fn on_move(x, y) {
    let p = this.press;
    if p == () || this.phase != "play" { return false; }
    if p.mini { this.jump_mini(x, y); return true; }
    if this.loop_line != () {
        let last = this.loop_line[this.loop_line.len() - 1];
        if distance(last[0], last[1], x, y) > 0.014 && this.loop_line.len() < 160 { this.loop_line.push([x, y]); }
        return true;
    }
    if !p.moved && distance(p.x, p.y, x, y) < 0.03 { return false; }
    this.press.moved = true;
    this.go_to(p.cx - (x - p.x) * wide(), p.cz - (y - p.y) * wide() / 0.841);
    true
}
fn on_hold(x, y) {
    if this.phase != "play" { return false; }
    if this.press == () { let at = this.place_at(x, y); if in_mini(x, y) { let m = mini_box(); at = [(x - m[0]) / m[2] * this.b.land[0].len(), (y - m[1]) / m[3] * this.b.land.len()]; } this.tap(at[0], at[1], true); return true; }
    if this.press.moved || this.press.mini || this.loop_line != () || this.placing != "" { return false; }
    this.loop_line = [[x, y]]; sound("tap");
    true
}
fn on_release(x, y) {
    let p = this.press;
    let line = this.loop_line;
    this.press = (); this.loop_line = ();
    if p == () || p.mini || this.phase != "play" { return true; }
    if line != () {
        let left = 9.0; let right = 0.0; let top = 9.0; let low = 0.0;
        for q in line { left = min(left, q[0]); right = max(right, q[0]); top = min(top, q[1]); low = max(low, q[1]); }
        if right - left > 0.05 || low - top > 0.05 {
            this.looping = false;
            // (A stroke that's nearly straight chooses whoever is along it)
            let me = [this.cx, this.cz];
            let thin = min(right - left, low - top) < 0.05;
            this.choose(|t| { let s = [0.5 + (t.x - me[0]) / wide(), 0.72 + ((t.z - me[1]) * 0.841 - 0.16) / wide()]; if thin { s[0] > left - 0.04 && s[0] < right + 0.04 && s[1] > top - 0.05 && s[1] < low + 0.05 } else { in_loop(line, s[0], s[1]) } });
            return true;
        }
    }
    if !p.moved { let at = this.place_at(x, y); this.tap(at[0], at[1], false); }
    true
}

// What the lower part of the screen offers: a list of [id, words]
fn offers() {
    if this.placing != "" || this.sel.len() == 0 { return []; }
    let i = this.b.all.place_of("id", this.sel[0]);
    if i < 0 { return []; }
    let t = this.b.all[i];
    if t.site { return if t.done < 1.0 { [] } else { trains(t.kind) }; }
    for id in this.sel { let k = this.b.all.place_of("id", id); if k < 0 || this.b.all[k].kind != "worker" { return []; } }
    missions()[this.mission - 1].builds
}

fn end_buttons() {
    if this.phase == "won" { if this.mission < missions().len() { [["on", "Next mission"], ["map", "Map"]] } else { [["map", "To the map"]] } }
    else { [["back", "Try again"], ["again", "From the start"]] }
}
// (A save from when there were only six missions goes on to the seventh)
fn furthest() { max(this.reached, min(this.stars.len() + 1, missions().len())) }
fn the_map() { let m = missions(); #{ title: "The Way North", places: content("stops"), names: m.map(|one| one.name), stars: this.stars, reached: this.furthest(), now: this.mission } }

fn strip() {
    let w = 0.153;
    let all = [];
    let names = [["loop", "Draw a loop around goos to choose them"], ["fighters", "Choose all fighters"], ["idle", "Choose a helper"], ["g1", "Group 1"], ["g2", "Group 2"], ["g3", "Group 3"]];
    for i in 0..6 { all.push(#{ id: names[i][0], x: 0.018 + i * (w + 0.0092), y: 1.2, w: w, h: 0.115, label: names[i][1] }); }
    all
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.phase == "map" { return map_spots(this.the_map()); }
    if this.phase == "won" || this.phase == "lost" { return card_spots(this.end_buttons()); }
    if this.phase != "play" { return []; }
    let all = strip();
    all.push(#{ id: "still", x: 0.745, y: 0.02, w: 0.112, h: 0.105, label: if this.still { "Go on" } else { "Pause, and still give orders" } });
    all.push(#{ id: "map", x: 0.87, y: 0.02, w: 0.112, h: 0.105, label: "Missions" });
    let offers = this.offers();
    for i in 0..offers.len() { all.push(#{ id: "o" + offers[i], x: 0.02 + i * 0.163, y: 1.335, w: 0.154, h: 0.245, label: title(offers[i], this.b.side == "gloom") }); }
    if this.sel.len() > 0 { all.push(#{ id: "none", x: 0.872, y: 1.335, w: 0.11, h: 0.245, label: if this.placing != "" { "Don't build" } else { "Choose nobody" } }); }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.phase == "map" {
        if id == "close" { this.phase = this.before ?? "play"; sound("tap"); return "keep"; }
        let n = map_choice(this.the_map(), id);
        if n > 0 { sound("tap"); this.told = this.told.filter(|p| p != "mission" + n); this.begin(n); return "fresh"; }
        return "keep";
    }
    if this.wait > 0.0 { return false; }
    switch id {
        "on" => { sound("tap"); this.begin(this.mission + 1); return "fresh"; }
        "back" => { sound("tap"); this.go_back(); return "fresh"; }
        "again" => { sound("tap"); let helped = this.helped; this.begin(this.mission); this.helped = helped; if helped > 0 { this.go_back(); } return "fresh"; }
        "map" => { sound("tap"); this.before = this.phase; this.phase = "map"; this.press = (); }
        "still" => { sound("tap"); this.still = !this.still; }
        "loop" => { sound("tap"); this.looping = !this.looping; this.placing = ""; if this.looping { this.say("Draw a loop around some goos"); } }
        "fighters" => { this.all_fighters(); }
        "idle" => { this.idle_helper(); }
        "none" => { sound("tap"); if this.placing != "" { this.placing = ""; } else { this.sel = []; } }
        _ => {
            if id.len() == 2 && id[0] == 'g' { this.choose_group(parse_int(id.sub_string(1))); }
            else if id[0] == 'o' { this.offer(id.sub_string(1)); }
        }
    }
    "keep"
}
fn offer(what) {
    if this.sel.len() == 0 { return; }
    if is_site(what) {
        if !this.can_pay("you", cost(what)) { this.say(if this.b.store.you[0] < cost(what)[0] { "You need more crystals" } else { "You need more wood" }); sound("no"); return; }
        this.placing = what; sound("tap"); this.say("Tap where to build it");
    } else if this.train(this.sel[0], what) { sound("tap"); }
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.phase == "map" { if key == "m" || key == "Backspace" { this.phase = this.before ?? "play"; return true; } return false; }
    if this.phase == "won" || this.phase == "lost" { if (key == "Enter" || key == " ") && this.wait <= 0.0 { this.on_spot(this.end_buttons()[0][0]); return true; } return false; }
    if this.phase != "play" { return false; }
    if key.starts_with("Arrow") || key == "l" { if this.cur == () { this.cur = [this.cx, this.cz]; } return true; }
    switch key {
        "Enter" | " " => { if this.cur == () { this.cur = [this.cx, this.cz]; } else { this.tap(this.cur[0], this.cur[1], false); } }
        "Backspace" => { if this.placing != "" { this.placing = ""; } else { this.sel = []; this.looping = false; } }
        "f" => { this.all_fighters(); }
        "h" => { this.idle_helper(); if this.cur != () && this.sel.len() > 0 { this.cur = [this.cx, this.cz]; } }
        "p" => { this.still = !this.still; sound("tap"); }
        "m" => { this.on_spot("map"); }
        "1" | "2" | "3" => { if !(this.held_group == parse_int(key) && this.holding > 0.1) { this.holding = 0.0; this.choose_group(parse_int(key)); } }
        "z" | "x" | "c" | "v" | "b" => { let k = switch key { "z" => 0, "x" => 1, "c" => 2, "v" => 3, _ => 4 }; let all = this.offers(); if k < all.len() { this.offer(all[k]); if this.placing != "" && this.cur == () { this.cur = [this.cx, this.cz]; } } else { return false; } }
        "w" | "a" | "s" | "d" => {}
        _ => return false
    }
    true
}
fn finished() { false }

/* ---- A demo: a battle that's well under way ---- */

fn watch_start() {
    let n = [4, 4, 2, 6][random(4)];
    this.begin(n);
    this.talk = []; this.said = 0; this.wait = 0.0;
    // (The night's first raid is nearly here)
    if n == 4 { this.b.time = 48.0; this.b.kept_at = 48.0; this.b.goal_at = 48.0; }
    this.b.store.you = [700, 600];
    let at = this.b.home;
    let troops = ["guard", "guard", "guard", "guard", "guard", "slinger", "slinger", "slinger", "slinger", "mender", "big"];
    let room = places_near(this.b.open, at[0], at[1] + if n == 6 { -3.0 } else { 3.0 }, troops.len(), 0.85);
    for i in 0..min(troops.len(), room.len()) { this.add_thing("you", troops[i], room[i][0], room[i][1]); }
    // Beds enough for all of them, and a yard where there's none yet
    this.uncover_now(); this.count();
    for kind in ["yard", "burrow", "burrow"] {
        if kind == "yard" && this.b.tally.you.has.yard != () { continue; }
        let size = stats(kind).size.to_int();
        let spot = this.best_place(size, at[0] - 3.0, at[1], "you", 8);
        if spot != () { this.add_site("you", kind, spot[0], spot[1]); }
    }
    this.b.all.find_foes();
    this.uncover_now(); this.count(); this.make_mini();
    this.go_to(at[0], at[1] + 1.0);
    this.tip = #{ start: this.b.time, job: 0, look: 0.0, tries: 0, built: 0 };
}
// The middle of the fighters, or of those who are at it
fn army() {
    let x = 0.0; let z = 0.0; let n = 0; let busy = [0.0, 0.0, 0];
    for t in this.b.all {
        if t.side != "you" || t.site || !fights(t.kind) { continue; }
        x += t.x; z += t.z; n += 1;
        if t.foe != () { busy[0] += t.x; busy[1] += t.z; busy[2] += 1; }
    }
    if busy[2] > 0 { return [busy[0] / busy[2], busy[1] / busy[2]]; }
    if n == 0 { this.b.home } else { [x / n, z / n] }
}
// A press on a place in the land, moving the view to it first when it can't be pressed
fn press_land(x, z, aim) {
    let s = this.seen_at(x, 0.0, z);
    if s[0] < 0.05 || s[0] > 0.93 || s[1] < 0.27 || s[1] > 1.15 || (s[0] > 0.72 && s[1] < 0.43) {
        this.tip.tries += 1;
        if this.tip.tries > 2 { this.tip.tries = 0; this.tip.job += 1; return ["wait", 0.2]; }
        this.go_to(x, z);
        return ["wait", 0.5];
    }
    this.tip.tries = 0;
    #{ act: ["press", s[0], s[1]], aim: aim, rest: 0.7 }
}
fn next_press() {
    if this.phase == "won" || this.phase == "lost" { if this.tip.job < 0 { return "next"; } this.tip.job = -1; return ["wait", 4.0]; }
    if this.phase == "map" { return ["spot", "close"]; }
    if this.phase != "play" { return (); }
    if this.b.time - this.tip.start > 70.0 { return "next"; }
    // Between orders, the view stays with the fighters
    if this.b.time < this.tip.look { let at = this.army(); this.go_to(this.cx + (at[0] - this.cx) * 0.6, this.cz + (at[1] - this.cz) * 0.6); return ["wait", 0.7]; }
    let you = this.b.tally.you;
    let builds = missions()[this.mission - 1].builds;
    let first = if this.sel.len() > 0 { this.b.all.place_of("id", this.sel[0]) } else { -1 };
    let chosen = if first >= 0 { this.b.all[first].kind } else { "" };
    switch this.tip.job % 4 {
        1 => {
            let kind = if this.tip.built % 2 == 0 { "tower" } else { "burrow" };
            if !builds.contains(kind) || !this.can_pay("you", cost(kind)) || you.workers == 0 { this.tip.job += 1; return ["wait", 0.2]; }
            if chosen != "worker" { return ["spot", "idle"]; }
            if this.placing == "" { return ["spot", "o" + kind]; }
            let n = stats(kind).size.to_int();
            let spot = this.best_place(n, this.b.home[0] + 3.0, this.b.home[1] - 2.0, "you", 6);
            if spot == () { this.tip.job += 1; return ["spot", "none"]; }
            let press = this.press_land(spot[1] + n / 2.0, spot[0] + n / 2.0, 1.0);
            if press.type_of() == "map" { this.tip.job += 1; this.tip.built += 1; this.tip.look = this.b.time + 3.0; }
            return press;
        }
        3 => {
            let yard = ();
            for t in this.b.all { if t.side == "you" && t.kind == "yard" && t.done >= 1.0 { yard = t; break; } }
            if yard == () || you.goos >= you.room || !this.can_pay("you", cost("guard")) { this.tip.job += 1; return ["wait", 0.2]; }
            if first < 0 || this.sel[0] != yard.id { return this.press_land(yard.x, yard.z, 0.8); }
            this.tip.job += 1; this.tip.look = this.b.time + 2.0;
            return #{ act: ["spot", "o" + if this.can_pay("you", cost("slinger")) { "slinger" } else { "guard" }], aim: 1.0, rest: 0.8 };
        }
        _ => {
            if you.fighters == 0 { this.tip.job += 1; return ["wait", 0.5]; }
            if chosen == "" || !fights(chosen) || this.sel.len() < 2 { this.go_to(this.army()[0], this.army()[1]); return ["spot", "fighters"]; }
            // At whoever is nearest, or else toward the other side's home
            let at = this.army();
            let to = (); let near = 999.0;
            let base = ();
            for t in this.b.all {
                if t.side != "foe" { continue; }
                let far = distance(t.x, t.z, at[0], at[1]);
                if !t.site && this.is_seen(t.x, t.z) && far < near { near = far; to = t; }
                if t.site && (base == () || t.kind == "hearth") { base = t; }
            }
            if to == () { to = base; }
            let x = if to == () { this.b.home[0] } else { to.x }; let z = if to == () { this.b.home[1] + 2.0 } else { to.z };
            // (One order gets them part of the way when it's far)
            let far = distance(x, z, at[0], at[1]);
            if far > 12.0 { x = at[0] + (x - at[0]) * 12.0 / far; z = at[1] + (z - at[1]) * 12.0 / far; }
            let press = this.press_land(x, z, 0.8);
            if press.type_of() == "map" { this.tip.job += 1; this.tip.look = this.b.time + 4.0; }
            return press;
        }
    }
}

/* ---- Drawing ---- */

fn color_of(side, kind) { if this.is_gloom(side) { switch kind { "worker" => "grab", "slinger" => "spit", "mender" => "hex", "big" => "lump", _ => "grump" } } else { switch kind { "worker" => "helper", "slinger" => "sling", "mender" => "mend", "big" => "boulder", _ => "hero" } } }

fn draw() {
    if this.phase == "map" { this.draw_missions(); return; }
    this.draw_land();
    let hurt = this.draw_things();
    veil(this.b.seen, 1, "dark");
    this.draw_marks(hurt);
    this.draw_hud();
    if this.phase == "won" { let gloom = this.b.side == "gloom"; draw_card(#{ title: missions()[this.mission - 1].name + " is done!", good: true, stars: this.won_stars, goo: if gloom { "grump" } else { "hero" }, says: if this.won_stars == 3 { "Not one star missed!" } else if !this.b.found { "There's a chest hidden here, too" } else { "Do it without help for a third star" } }, this.end_buttons()); }
    if this.phase == "lost" { draw_card(#{ title: "Back we go", good: false, goo: if this.b.side == "gloom" { "grump" } else { "hero" }, mood: "dizzy", says: "Try again, with more friends" }, this.end_buttons()); }
    this.draw_talk();
}

fn draw_land() {
    camera_flat(this.cx, 14, this.cz + 9, this.cx, 0, this.cz, wide());
    // (The view's middle is above the canvas's, since buttons cover its lower part)
    camera_flat(this.cx, 14, this.cz + 9 + 0.08 * wide() / 0.841, this.cx, 0, this.cz + 0.08 * wide() / 0.841, wide());
    let cols = this.b.land[0].len(); let rows = this.b.land.len();
    sky("dark", "dark");
    let gray = missions()[this.mission - 1].gray ?? 0.0;
    solid_block(#{ x: cols / 2.0, y: -0.5, z: rows / 2.0, w: cols + 6, h: 1, d: rows + 6, color: mix("grass", "ash", gray), look: "grass" });
    let left = max(((this.cx - wide() / 2.0 - 1.0) / 8.0).to_int(), 0); let right = min(((this.cx + wide() / 2.0 + 1.0) / 8.0).to_int(), (cols - 1) / 8);
    let top = max(((this.cz - 11.0) / 8.0).to_int(), 0); let low = min(((this.cz + 13.0) / 8.0).to_int(), (rows - 1) / 8);
    for r in top..low + 1 { for c in left..right + 1 {
        let k = r * 20 + c;
        let name = "m" + this.mission + " " + k + " " + if k < this.b.look.len() { this.b.look[k] } else { 0 };
        if model(name) { this.make_part(r * 8, c * 8, gray); end_model(); }
        solid_model(name, #{ x: 0, y: 0, z: 0 });
    } }
}
fn luck(r, c, n) { let v = sin(r * 127.1 + c * 311.7 + n * 74.7) * 43758.547; v - v.floor() }
fn make_part(r0, c0, gray) {
    // Round pieces on every other square, so shores and paths bend instead of going in steps
    for r in r0..min(r0 + 8, this.b.land.len()) { for c in c0..min(c0 + 8, this.b.land[0].len()) {
        if (r + c) % 2 == 1 { continue; }
        let ch = this.b.land[r][c];
        let wide = 2.1 + luck(r, c, 4) * 0.25;
        if ch == 's' { solid_can(#{ x: c + 0.5, y: 0.0, z: r + 0.5, w: wide, h: 0.06, color: mix("path", "ash", gray), look: "road" }); }
        if ch == 'w' {
            solid_can(#{ x: c + 0.5, y: 0.0, z: r + 0.5, w: wide + 0.5, h: 0.1, color: mix("sand", "ash", gray), look: "rock" });
            solid_can(#{ x: c + 0.5, y: 0.02, z: r + 0.5, w: wide, h: 0.12, color: mix("water", "ash", gray * 0.7), look: "water" });
        }
    } }
    let rows = min(r0 + 8, this.b.land.len()); let cols = min(c0 + 8, this.b.land[0].len());
    for r in r0..rows { for c in c0..cols {
        let ch = this.b.land[r][c];
        if ch == '.' || ch == 's' || ch == 'w' {
            if ch == '.' && luck(r, c, 9) > 0.93 { let k = luck(r, c, 8); solid_ball(#{ x: c + 0.3 + k * 0.4, y: 0.1, z: r + 0.5, size: 0.2, color: if k < 0.5 { "petal" } else { "gold" } }); solid_ball(#{ x: c + 0.55, y: 0.07, z: r + 0.2 + k * 0.4, size: 0.14, color: "light" }); }
            continue;
        }
        let a = luck(r, c, 1); let e = luck(r, c, 2);
        let x = c + 0.5; let z = r + 0.5;
        if ch == 't' { solid_tree(#{ x: x + (a - 0.5) * 0.3, y: 0, z: z + (e - 0.5) * 0.3, w: 1.25 + a * 0.3, h: 1.55 + e * 0.6, color: mix(if a < 0.5 { "leaves" } else { "leaves2" }, "ash", gray), trunk: "trunk", seed: r * 50 + c, kind: if e > 0.62 { "pine" } else { "leafy" } }); }
        else if ch == ',' { solid_can(#{ x: x, y: 0.1, z: z, w: 0.36, h: 0.24, top: 0.85, color: "trunk", look: "wood" }); }
        else if ch == 'r' { let h = 0.75 + a * 0.75; solid_block(#{ x: x, y: h / 2.0 - 0.05, z: z, w: 1.12, h: h, d: 1.12, round: 0.24, turn: (e - 0.5) * 26, color: mix(if e < 0.5 { "stone" } else { "stone2" }, "ash", gray * 0.5), look: "rock" }); }
        else if ch == 'c' {
            solid_block(#{ x: x, y: 0.08, z: z, w: 0.95, h: 0.3, d: 0.95, round: 0.14, turn: a * 60, color: "stone2", look: "rock" });
            for k in 0..3 { let q = k * 2.1 + a * 6.0; solid_can(#{ x: x + sin(q) * 0.22, y: 0.42 + (k % 2) * 0.12, z: z + cos(q) * 0.2, w: 0.34 - k * 0.05, h: 0.85 - k * 0.14, top: 0.12, roll: sin(q) * 20, tilt: cos(q) * 18, color: ["gem", "gem2", "gem"][k], look: "jelly" }); }
        }
    } }
}

/* What each building looks like, made once for each side */
fn site_model(kind, gloom) {
    let name = kind + if gloom { " gloom" } else { " land" };
    if model(name) { build_look(kind, gloom); end_model(); }
    name
}
fn build_look(kind, gloom) {
    let wall = if gloom { "gstone" } else { "wall" };
    let roof = if gloom { "groof" } else { "roof" };
    let trim = if gloom { "gtrim" } else { "gold" };
    let wood = if gloom { "gwood" } else { "wood" };
    switch kind {
        "hearth" => {
            solid_can(#{ y: 0.12, w: 3.0, h: 0.26, round: 0.06, color: wall, look: "stone" });
            solid_can(#{ y: 0.75, z: -0.1, w: 2.3, h: 1.1, top: 0.92, color: wall, look: "stone" });
            solid_can(#{ y: 1.75, z: -0.1, w: 2.7, h: 1.1, top: 0.22, round: 0.08, color: roof });
            solid_ball(#{ y: 2.4, z: -0.1, size: 0.55, color: if gloom { "glowbad" } else { "glow" }, look: "glow" });
            solid_block(#{ y: 0.55, z: 1.02, w: 0.7, h: 0.85, d: 0.3, round: 0.18, color: "door", look: "wood" });
            for k in 0..4 { let a = 0.8 + k * 1.571; solid_can(#{ x: sin(a) * 1.28, y: 0.7, z: cos(a) * 1.28, w: 0.34, h: 1.3, color: wall, look: "stone" }); solid_can(#{ x: sin(a) * 1.28, y: 1.5, z: cos(a) * 1.28, w: if gloom { 0.3 } else { 0.46 }, h: if gloom { 0.75 } else { 0.4 }, top: 0.05, color: trim }); }
        }
        "burrow" => {
            solid_ball(#{ y: 0.15, w: 1.9, h: 1.7, d: 1.8, color: if gloom { "groof" } else { "mound" }, look: if gloom { "rock" } else { "grass" } });
            solid_can(#{ y: 0.42, z: 0.78, w: 0.72, h: 0.22, tilt: 90, color: "door", look: "wood" });
            solid_can(#{ y: 0.42, z: 0.72, w: 0.92, h: 0.22, tilt: 90, color: wall, look: "stone" });
            solid_can(#{ x: 0.45, y: 1.05, z: -0.2, w: 0.26, h: 0.6, color: wall, look: "stone" });
            for s in [-0.62, 0.62] { solid_ball(#{ x: s, y: 0.55, z: 0.55, size: 0.24, color: if gloom { "glowbad" } else { "glow" }, look: "glow" }); }
        }
        "yard" => {
            solid_block(#{ y: 0.06, w: 2.9, h: 0.14, d: 2.9, round: 0.05, color: "path", look: "road" });
            for s in [-1.36, 1.36] { solid_block(#{ x: s, y: 0.42, w: 0.16, h: 0.6, d: 2.8, round: 0.05, color: wood, look: "wood" }); }
            solid_block(#{ y: 0.42, z: -1.36, w: 2.8, h: 0.6, d: 0.16, round: 0.05, color: wood, look: "wood" });
            // A tent, and somebody made of straw to practice on
            solid_can(#{ x: -0.5, y: 0.7, z: -0.5, w: 1.5, h: 1.2, top: 0.1, color: roof });
            solid_ball(#{ x: -0.5, y: 1.35, z: -0.5, size: 0.24, color: trim });
            solid_block(#{ x: -0.5, y: 0.36, z: 0.18, w: 0.4, h: 0.55, d: 0.16, round: 0.08, tilt: -24, color: "door" });
            solid_can(#{ x: 0.8, y: 0.45, z: 0.3, w: 0.12, h: 0.8, color: wood, look: "wood" }); solid_ball(#{ x: 0.8, y: 0.85, z: 0.3, w: 0.5, h: 0.6, d: 0.42, color: "straw" }); solid_can(#{ x: 0.8, y: 0.85, z: 0.52, w: 0.26, h: 0.05, tilt: 90, color: "bad" });
            for s in [-1.36, 1.36] { solid_can(#{ x: s, y: 0.75, z: 1.3, w: 0.2, h: 1.4, color: wood, look: "wood" }); solid_block(#{ x: s + 0.26, y: 1.25, z: 1.3, w: 0.44, h: 0.3, d: 0.05, color: roof }); }
        }
        "tower" => {
            solid_can(#{ y: 0.12, w: 1.8, h: 0.3, round: 0.06, color: wall, look: "stone" });
            solid_can(#{ y: 1.0, w: 1.15, h: 1.7, top: 0.86, color: wall, look: "stone" });
            solid_can(#{ y: 1.95, w: 1.5, h: 0.3, round: 0.05, color: wood, look: "wood" });
            for k in 0..4 { let a = 0.785 + k * 1.571; solid_can(#{ x: sin(a) * 0.58, y: 2.35, z: cos(a) * 0.58, w: 0.12, h: 0.65, color: wood, look: "wood" }); }
            solid_can(#{ y: 3.0, w: 1.75, h: 0.8, top: 0.06, color: roof });
            solid_ball(#{ y: 3.45, size: 0.22, color: trim });
        }
        "shop" => {
            solid_block(#{ y: 0.1, w: 2.8, h: 0.22, d: 2.6, round: 0.06, color: wall, look: "stone" });
            solid_block(#{ x: -0.3, y: 0.75, z: -0.2, w: 1.9, h: 1.2, d: 1.8, round: 0.08, color: wood, look: "wood" });
            for s in [-1, 1] { solid_block(#{ x: -0.3, y: 1.6, z: -0.2 + s * 0.52, w: 2.2, h: 0.16, d: 1.35, tilt: s * 38, round: 0.05, color: roof }); }
            solid_can(#{ x: 0.95, y: 1.0, z: -0.6, w: 0.62, h: 2.0, top: 0.8, color: wall, look: "stone" }); solid_can(#{ x: 0.95, y: 2.02, z: -0.6, w: 0.58, h: 0.12, color: "door" });
            solid_block(#{ x: -0.3, y: 0.55, z: 0.72, w: 0.75, h: 0.85, d: 0.12, round: 0.1, color: "door", look: "wood" });
            solid_can(#{ x: 0.95, y: 0.62, z: 0.75, w: 0.95, h: 0.2, tilt: 78, color: trim }); solid_can(#{ x: 0.95, y: 0.64, z: 0.84, w: 0.4, h: 0.2, tilt: 78, color: "door" });
            for k in 0..8 { let a = k * 0.785; solid_block(#{ x: 0.95 + sin(a) * 0.5, y: 0.62 + cos(a) * 0.49, z: 0.75 - cos(a) * 0.1, w: 0.2, h: 0.2, d: 0.18, round: 0.04, roll: a * 57.3, color: trim }); }
        }
        _ => {
            solid_can(#{ y: 0.08, w: 1.9, h: 0.18, round: 0.05, color: wall, look: "stone" });
            solid_can(#{ y: 0.62, w: 1.15, h: 1.0, top: 0.84, color: if gloom { "gstone" } else { "cream" } });
            solid_ball(#{ y: 1.15, w: 1.9, h: 1.3, d: 1.9, color: if gloom { "hex" } else { "cap" } });
            for k in 0..5 { let a = k * 1.257 + 0.3; solid_ball(#{ x: sin(a) * 0.68, y: 1.45, z: cos(a) * 0.68, size: 0.3, color: if gloom { "glowbad" } else { "light" } }); }
            solid_star(#{ y: 2.05, w: 0.6, h: 0.6, d: 0.18, color: trim, look: "glow" });
            solid_block(#{ y: 0.42, z: 0.55, w: 0.45, h: 0.65, d: 0.14, round: 0.14, color: "door", look: "wood" });
        }
    }
}

fn draw_things() {
    let now = this.b.time;
    let hurt = [];
    let over = this.phase == "win" || this.phase == "won" || this.phase == "told";
    for i in 0..this.b.all.len() {
        let s = this.seen_at(this.b.all[i].x, 0.0, this.b.all[i].z);
        if s[0] < -0.2 || s[0] > 1.2 || s[1] < -0.1 || s[1] > 1.75 { continue; }
        let t = this.b.all[i];
        let seen = t.side == "you" || this.is_seen(t.x, t.z);
        if seen && t.kind != "cage" && (t.hp < t.most * 0.98 || (t.site && (t.done < 1.0 || t.queue.len() > 0))) { hurt.push(t); }
        let chosen = t.side == "you" && this.sel.len() > 0 && this.sel.contains(t.id);
        if t.site {
            if !seen && !t.known { continue; }
            let gloom = this.is_gloom(t.side);
            if chosen { solid_can(#{ x: t.x, y: 0.06, z: t.z, w: t.size + 0.9, h: 0.05, color: fade("gold", 0.6), look: "glow" }); }
            let jolt = if now - t.struck < 0.18 { 0.04 } else { 0.0 };
            solid_model(site_model(t.kind, gloom), #{ x: t.x + jolt, y: if t.done < 1.0 { -1.6 * (1.0 - t.done) } else { 0.0 }, z: t.z, size: 1.0 });
            if t.done < 1.0 { for k in 0..4 { solid_can(#{ x: t.x + (k % 2 - 0.5) * t.size * 0.95, y: 0.7, z: t.z + (k / 2 - 0.5) * t.size * 0.95, w: 0.13, h: 1.5, color: "wood", look: "wood" }); } solid_block(#{ x: t.x, y: 1.35, z: t.z + t.size * 0.475, w: t.size, h: 0.11, d: 0.11, color: "wood", look: "wood" }); }
            else if t.kind == "tower" { solid_goo(#{ name: "w" + t.id, x: t.x, y: 2.08, z: t.z + 0.1, size: 0.72, color: this.color_of(t.side, "slinger"), eyes: if gloom { "slits" } else { "round" }, mood: if t.foe != () { "angry" } else { "happy" }, turn: 0 }); }
            continue;
        }
        if t.kind == "cage" {
            if this.b.seen[t.z.to_int()][t.x.to_int()] == '0' { continue; }
            solid_goo(#{ name: "c" + t.id, x: t.x, y: 0.1, z: t.z, size: 0.75, color: "mend", mood: "sad", wears: ["flowers"] });
            for k in 0..8 { let a = k * 0.785; solid_can(#{ x: t.x + sin(a) * 0.62, y: 0.6, z: t.z + cos(a) * 0.62, w: 0.09, h: 1.1, color: "gstone" }); }
            for y in [0.08, 1.15] { solid_can(#{ x: t.x, y: y, z: t.z, w: 1.5, h: 0.1, color: fade("gstone", if y > 1.0 { 0.55 } else { 1.0 }) }); }
            continue;
        }
        if !seen { continue; }
        this.draw_goo(t, chosen, now, over);
    }
    if !this.b.found && this.b.seen[this.b.chest[0]][this.b.chest[1]] != '0' {
        let x = this.b.chest[1] + 0.5; let z = this.b.chest[0] + 0.5;
        solid_block(#{ x: x, y: 0.22, z: z, w: 0.75, h: 0.44, d: 0.5, round: 0.05, color: "wood", look: "wood" }); solid_can(#{ x: x, y: 0.45, z: z, w: 0.5, h: 0.75, roll: 90, color: "wood", look: "wood" }); solid_block(#{ x: x, y: 0.4, z: z + 0.25, w: 0.16, h: 0.2, d: 0.08, round: 0.03, color: "gold", look: "glow" });
    }
    for s in this.b.shots {
        let j = this.b.all.place_of("id", s.id);
        if j < 0 { continue; }
        let f = this.b.all[j];
        solid_ball(#{ x: s.x + (f.x - s.x) * s.age, y: s.y + (0.5 - s.y) * s.age + sin(s.age * 3.14) * 0.6, z: s.z + (f.z - s.z) * s.age, size: 0.24, color: if this.is_gloom(s.side) { "glowbad" } else { "shot" }, look: "glow" });
    }
    let g = this.goal_now();
    if g != () && g.kind == "reach" { for k in 0..2 { solid_can(#{ x: g.at[1] + 0.5, y: 0.05 + k * 0.02, z: g.at[0] + 0.5, w: 6.0 - k * 2.4 + wave(2.5, 0) * 0.2, h: 0.04, color: fade("gold", 0.35), look: "glow" }); } }
    if this.sel.len() == 1 { let i = this.b.all.place_of("id", this.sel[0]); if i >= 0 && this.b.all[i].site && this.b.all[i].rally != () { let r = this.b.all[i].rally; solid_can(#{ x: r[0], y: 0.5, z: r[1], w: 0.09, h: 1.0, color: "wood" }); solid_block(#{ x: r[0] + 0.24, y: 0.85, z: r[1], w: 0.45, h: 0.3, d: 0.05, color: "gold" }); } }
    hurt
}

fn draw_goo(t, chosen, now, over) {
    let gloom = this.is_gloom(t.side);
    if chosen { solid_can(#{ x: t.x, y: 0.05, z: t.z, w: t.size + 0.42, h: 0.05, color: fade("gold", 0.75), look: "glow" }); }
    let busy = t.hits != () && now - t.hits < 0.35;
    // A little jump forward with each strike
    let step = if busy && t.kind != "worker" { sin((now - t.hits) / 0.35 * 3.14) * 0.22 } else { 0.0 };
    let bob = if t.kind == "worker" && busy { wave(9.0, t.id * 1.0) * 0.06 + 0.06 } else { 0.0 };
    let a = t.turn / 57.296;
    let mood = if over { if t.side == "you" { "joy" } else { "sad" } } else if now - t.struck < 0.4 { "surprised" } else if t.chasing && t.kind != "mender" { "angry" } else if t.kind == "worker" && t.job == "" { "asleep" } else { "happy" };
    let wears = if gloom { switch t.kind { "worker" => ["backpack", "pickaxe"], "guard" => ["horns", "sword"], "slinger" => ["bat_wings"], "mender" => ["wizard_hat", "wand"], _ => ["horns", "cape"] } }
        else { switch t.kind { "worker" => if t.job == "gather" || t.job == "build" { ["sprout", "pickaxe"] } else { ["sprout"] }, "guard" => ["helmet", "shield"], "slinger" => ["scarf", "headphones"], "mender" => ["flowers", "wand"], _ => ["helmet", "bow_tie"] } };
    solid_goo(#{ name: "g" + t.id, x: t.x + sin(a) * step, y: bob, z: t.z + cos(a) * step, w: t.size, h: t.size, color: if now - t.struck < 0.14 { "light" } else { this.color_of(t.side, t.kind) }, mood: mood, eyes: if gloom { if t.kind == "slinger" { "one" } else { "slits" } } else { "round" }, turn: t.turn, wears: wears });
    if t.load >= 10.0 { if t.what == "c" { solid_can(#{ x: t.x, y: t.size + 0.42, z: t.z, w: 0.3, h: 0.5, top: 0.15, color: "gem", look: "jelly" }); } else { solid_can(#{ x: t.x, y: t.size + 0.32, z: t.z, w: 0.24, h: 0.7, roll: 90, color: "trunk", look: "wood", seed: 1 }); } }
    if t.mended != () && now - t.mended < 0.5 { solid_star(#{ x: t.x, y: t.size + 0.5 + (now - t.mended), z: t.z, w: 0.3, h: 0.3, d: 0.1, color: "good", look: "glow" }); }
}

// A bar over what's hurt, with the number of goos in training
fn draw_marks(list) {
    for t in list {
        let hurt = t.hp < t.most * 0.98;
        let up = if t.site { switch t.kind { "tower" => 3.6, "hearth" => 2.9, "burrow" => 1.5, _ => 2.2 } } else { t.size + 0.35 };
        let s = this.seen_at(t.x, up, t.z);
        if s[0] < -0.1 || s[0] > 1.1 || s[1] < 0.12 || s[1] > 1.19 { continue; }
        let w = if t.site { 0.15 } else { 0.062 };
        if hurt && t.hp > 0 && t.done != () && t.done < 1.0 { hurt = false; }
        if hurt { plain_rect(s[0] - w / 2.0 - 0.004, s[1] - 0.004, w + 0.008, 0.02, 0.01, "shade"); plain_rect(s[0] - w / 2.0, s[1], max(w * t.hp / t.most, 0.008), 0.012, 0.006, if t.side == "you" { "good" } else { "bad" }); }
        if t.site && t.side == "you" {
            let part = if t.done < 1.0 { t.done } else if t.queue.len() > 0 { t.made / cost(t.queue[0])[2] } else { () };
            if part != () { plain_rect(s[0] - w / 2.0 - 0.004, s[1] + 0.02, w + 0.008, 0.024, 0.012, "shade"); plain_rect(s[0] - w / 2.0, s[1] + 0.024, max(w * min(part, 1.0), 0.01), 0.016, 0.008, "gold"); }
        }
    }
    if this.mark != () { let s = this.seen_at(this.mark.x, 0.0, this.mark.z); let k = this.mark.age / 0.6; let r = 0.14 - k * 0.1; ring(s[0] - r / 2.0, s[1] - r * 0.42, r, r * 0.84, 0.009, fade(this.mark.color, 1.0 - k * 0.7)); }
    if this.cur != () {
        let s = this.seen_at(this.cur[0], 0.0, this.cur[1]);
        let r = if this.ring > 0.0 { this.ring * 2.0 / wide() } else { 0.085 + wave(4.0, 0.0) * 0.005 };
        ring(s[0] - r / 2.0, s[1] - r * 0.42, r, r * 0.84, 0.01, "light"); plain_oval(s[0] - 0.008, s[1] - 0.008, 0.016, 0.016, "gold");
        if this.placing != "" { let n = stats(this.placing).size; let w = n / wide(); frame(s[0] - w / 2.0, s[1] - w * 0.42, w, w * 0.84, 0.01, 0.008, "gold"); }
    }
    if this.loop_line != () && this.loop_line.len() > 1 { let l = this.loop_line; for i in 1..l.len() { line(l[i - 1][0], l[i - 1][1], l[i][0], l[i][1], 0.012, "gold"); } let e = l[l.len() - 1]; line(e[0], e[1], l[0][0], l[0][1], 0.006, fade("gold", 0.5)); }
}

fn draw_hud() {
    let you = this.b.tally.you;
    if missions()[this.mission - 1].builds.len() == 0 { badge("heart", "hero", counted(you.goos, "goo"), 0.018, 0.02, 0.3); }
    else {
        badge("gem", "gem", this.b.store.you[0], 0.018, 0.02, 0.235);
        badge("leaf", "leaves2", this.b.store.you[1], 0.262, 0.02, 0.225);
        badge("heart", if you.goos >= you.room { "bad" } else { "hero" }, you.goos + "/" + you.room, 0.496, 0.02, 0.24);
    }
    let gloom = this.b.side == "gloom";
    let g = this.goal_now();
    if g != () && this.phase == "play" {
        let a = this.along(g);
        let words = g.says + if g.kind == "hold" || g.kind == "until" { let left = max(a[1] - a[0], 0); " " + minutes(left) } else if a[1] > 1 { " " + a[0] + "/" + a[1] } else { "" };
        badge("star", "gold", words, 0.018, 0.115, 0.72);
    }
    if this.phase != "play" { return; }
    let all = this.spots();
    for b in all {
        if this.talking() { break; }
        if b.id == "still" { rect(b.x, b.y, b.w, b.h, 0.035, if this.still { "good" } else { "button" }); if this.still { tube([[b.x + 0.044, b.y + 0.032], [b.x + 0.044, b.y + 0.074], [b.x + 0.078, b.y + 0.053], [b.x + 0.044, b.y + 0.032]], 0.012, "light"); } else { for k in 0..2 { rect(b.x + 0.034 + k * 0.028, b.y + 0.03, 0.017, 0.046, 0.005, "light"); } } }
        else if b.id == "map" { draw_map_button(#{ x: b.x, y: b.y - 0.003, w: 0.112, h: 0.108 }); }
        else if b.y < 1.3 { this.draw_strip(b); }
        else if b.id == "none" { rect(b.x, b.y, b.w, b.h, 0.03, "off"); plain_sign("cross", b.x + 0.025, b.y + 0.09, 0.06, 0.06, "light"); }
        else { this.draw_offer(b, b.id.sub_string(1), gloom); }
    }
    this.draw_mini();
    if this.talking() { return; }
    this.draw_panel(gloom);
    let step = this.next_step();
    if step != () {
        let bob = wave(4.0, 0.0);
        for b in all { if b.id == step.button { frame(b.x - 0.004, b.y - 0.004, b.w + 0.008, b.h + 0.008, 0.034, 0.011 + bob * 0.003, "gold"); } }
        if step.at != () { let s = this.seen_at(step.at[0], step.at[1], step.at[2]); if s[0] > 0.03 && s[0] < 0.97 && s[1] > 0.3 && s[1] < 1.15 { sign("arrow", s[0] - 0.045, s[1] - 0.1 + bob * 0.01, 0.09, 0.09, "gold", 90); } }
    }
    if this.still { rect(0.15, 0.44, 0.7, 0.1, 0.05, "shade"); text("Paused. You can still give orders", 0.5, 0.49, 0.036, "light"); }
    if this.says_for > 0.0 { let w = min(this.says.len() * 0.0225 + 0.1, 0.94); rect(0.5 - w / 2.0, 1.095, w, 0.085, 0.042, "shade"); text(this.says, 0.5, 1.139, fits(this.says, w - 0.06, 0.042), "light"); }
}
fn draw_strip(b) {
    let n = ["loop", "fighters", "idle", "g1", "g2", "g3"].index_of(b.id);
    let you = this.b.tally.you;
    let lit = switch n { 0 => this.looping || this.loop_line != (), _ => false };
    rect(b.x, b.y, b.w, b.h, 0.035, if lit { "gold" } else { "panelblue" });
    let mid = b.x + b.w / 2.0;
    let gloom = this.b.side == "gloom";
    switch n {
        0 => { ring(mid - 0.045, b.y + 0.025, 0.09, 0.058, 0.009, "light"); plain_oval(mid + 0.022, b.y + 0.07, 0.022, 0.022, "light"); }
        1 => { goo(#{ x: b.x + 0.012, y: b.y + 0.022, size: 0.07, color: if gloom { "grump" } else { "hero" }, eyes: if gloom { "slits" } else { "round" }, mood: "angry", loose: 0 }); sign("shield", b.x + 0.05, b.y + 0.055, 0.042, 0.046, "gold"); text(you.fighters, b.x + 0.119, b.y + 0.058, 0.046, "light"); }
        2 => { goo(#{ x: b.x + 0.012, y: b.y + 0.022, size: 0.07, color: if gloom { "grab" } else { "helper" }, eyes: if gloom { "slits" } else { "round" }, mood: if you.idle > 0 { "asleep" } else { "happy" }, loose: 0 }); text(if you.idle > 0 { "z" + you.idle } else { "" + you.workers }, b.x + 0.116, b.y + 0.058, 0.044, if you.idle > 0 { "gold" } else { "light" }); }
        _ => { let full = this.groups[n - 3].len(); text(n - 2, if full > 0 { mid - 0.03 } else { mid }, b.y + 0.058, 0.062, if full > 0 { "light" } else { fade("light", 0.45) }); if full > 0 { goo(#{ x: mid + 0.002, y: b.y + 0.03, size: 0.052, color: if gloom { "grump" } else { "hero" }, loose: 0 }); } }
    }
}
fn draw_icon(kind, x, y, size, gloom) {
    if is_site(kind) {
        let c = if gloom { "groof" } else { "roof" }; let w = if gloom { "gstone" } else { "wall" };
        switch kind {
            "burrow" => { rect(x, y + size * 0.22, size, size * 0.68, size * 0.32, if gloom { "groof" } else { "mound" }); oval(x + size * 0.31, y + size * 0.42, size * 0.38, size * 0.42, "door"); }
            "tower" => { rect(x + size * 0.3, y + size * 0.3, size * 0.4, size * 0.6, 0.006, w); triangle(x + size * 0.17, y, size * 0.66, size * 0.38, c); }
            "yard" => { triangle(x + size * 0.1, y + size * 0.1, size * 0.8, size * 0.76, c); triangle(x + size * 0.38, y + size * 0.45, size * 0.24, size * 0.41, "door"); }
            "shop" => { rect(x + size * 0.12, y + size * 0.42, size * 0.76, size * 0.46, 0.006, if gloom { "gwood" } else { "wood" }); triangle(x, y + size * 0.08, size, size * 0.38, c); sign("sun", x + size * 0.32, y + size * 0.48, size * 0.36, size * 0.36, "gold"); }
            _ => { rect(x + size * 0.3, y + size * 0.45, size * 0.4, size * 0.45, 0.008, "cream"); oval(x + size * 0.05, y + size * 0.08, size * 0.9, size * 0.56, if gloom { "hex" } else { "cap" }); sign("star", x + size * 0.34, y + size * 0.18, size * 0.32, size * 0.32, "gold"); }
        }
        return;
    }
    if kind == "better" { sign("arrow", x + size * 0.12, y + size * 0.1, size * 0.76, size * 0.76, "good", -90); return; }
    let look = switch kind { "worker" => if gloom { "grab" } else { "helper" }, "slinger" => if gloom { "spit" } else { "sling" }, "mender" => if gloom { "hex" } else { "mend" }, "big" => if gloom { "lump" } else { "boulder" }, _ => if gloom { "grump" } else { "hero" } };
    let big = if kind == "big" { 1.0 } else { 0.84 };
    goo(#{ x: x + size * (1.0 - big) / 2.0, y: y + size * (1.0 - big), size: size * big, color: look, eyes: if gloom { if kind == "slinger" { "one" } else { "slits" } } else { "round" }, loose: 0 });
    let mark = switch kind { "guard" => "shield", "slinger" => "drop", "mender" => "heart", "worker" => "gem", _ => "bolt" };
    sign(mark, x + size * 0.62, y + size * 0.58, size * 0.42, size * 0.42, "gold");
}
fn draw_offer(b, what, gloom) {
    let price = this.price(what, "you");
    let most = what == "better" && this.b.better.you >= 3;
    let on = this.can_pay("you", price) && !most;
    rect(b.x, b.y, b.w, b.h, 0.03, if on { "card" } else { "cardlow" });
    draw_icon(what, b.x + 0.037, b.y + 0.014, 0.08, gloom);
    let name = if what == "hut" { "Hut" } else { title(what, gloom) };
    text(name, b.x + b.w / 2.0, b.y + 0.122, fits(name, b.w - 0.012, 0.032), "light");
    if most { text("Done", b.x + b.w / 2.0, b.y + 0.185, 0.036, "gold"); return; }
    for k in 0..2 { if price[k] == 0 { continue; } let y = b.y + if price[1] == 0 { 0.165 } else { 0.148 + k * 0.044 }; sign(["gem", "leaf"][k], b.x + 0.022, y, 0.036, 0.036, ["gem", "leaves2"][k]); text_left(price[k], b.x + 0.068, y + 0.019, 0.037, if this.b.store.you[k] >= price[k] { "light" } else { "warn" }); }
}
// Who's chosen, beside what they can do
fn draw_panel(gloom) {
    let box_it = |x, w| { rect(x, 1.335, w, 0.245, 0.03, "shade"); };
    if this.sel.len() == 0 {
        rect(0.018, 1.335, 0.964, 0.245, 0.03, "shade");
        let step = this.next_step();
        text_box(if step != () && step.says != () { step.says } else { "Tap a goo or a building. Hold a finger down, then draw a loop, to choose many." }, 0.07, 1.35, 0.86, 0.215, 0.043, "light");
        return;
    }
    if this.placing != "" {
        rect(0.018, 1.335, 0.84, 0.245, 0.03, "shade");
        draw_icon(this.placing, 0.05, 1.39, 0.12, gloom);
        text_box("Tap where to build the " + title(this.placing, gloom) + ". " + about(this.placing), 0.2, 1.35, 0.63, 0.215, 0.042, "light");
        return;
    }
    let offers = this.offers();
    let x = 0.02 + offers.len() * 0.163;
    let w = 0.862 - x;
    if w < 0.1 { return; }
    rect(x, 1.335, w, 0.245, 0.03, "shade");
    let i = this.b.all.place_of("id", this.sel[0]);
    if i < 0 { return; }
    let t = this.b.all[i];
    if t.site {
        let name = title(t.kind, gloom);
        text(name, x + w / 2.0, 1.372, fits(name, w - 0.04, 0.046), "light");
        plain_rect(x + 0.03, 1.405, w - 0.06, 0.018, 0.009, "cardlow"); plain_rect(x + 0.03, 1.405, (w - 0.06) * limit(t.hp / (t.most * 1.0), 0.02, 1.0), 0.018, 0.009, "good");
        if t.done < 1.0 { text("Being built", x + w / 2.0, 1.5, 0.04, "light"); return; }
        if trains(t.kind).len() == 0 { text_box(if t.kind == "burrow" { "Room for 5 goos" } else { "It shoots at whoever comes close" }, x + 0.03, 1.43, w - 0.06, 0.14, 0.042, "light"); return; }
        if t.queue.len() == 0 { text_box("Tap the ground to say where new goos go", x + 0.02, 1.43, w - 0.04, 0.145, 0.036, "light"); return; }
        for k in 0..t.queue.len() { let size = if k == 0 { 0.1 } else { 0.068 }; draw_icon(t.queue[k], x + 0.03 + (if k == 0 { 0.0 } else { 0.05 + k * 0.077 }), 1.55 - size, size, gloom); }
        return;
    }
    if this.sel.len() == 1 || offers.len() > 0 {
        if w < 0.2 { return; }
        let name = if this.sel.len() > 1 { this.sel.len() + " " + title(t.kind, gloom) + "s" } else { title(t.kind, gloom) };
        draw_icon(t.kind, x + 0.03, 1.4, 0.12, gloom);
        text_left(name, x + 0.18, 1.41, fits(name, w - 0.2, 0.05), "light");
        text_box(switch t.kind { "guard" => "Strong up close. Keep some in front", "slinger" => "Hits from afar. Keep behind others", "mender" => "Mends whoever is hurt close by", "big" => "Slow, and very good against buildings", _ => "Tap crystals or trees to gather" }, x + 0.17, 1.44, w - 0.19, 0.125, 0.038, "light");
        return;
    }
    let kinds = #{};
    for id in this.sel { let k = this.b.all.place_of("id", id); if k >= 0 { let kind = this.b.all[k].kind; kinds[kind] = (kinds[kind] ?? 0) + 1; } }
    let n = 0;
    for kind in ["guard", "slinger", "big", "mender", "worker"] { if kinds[kind] == () { continue; } draw_icon(kind, x + 0.03 + n * 0.165, 1.365, 0.1, gloom); text(kinds[kind], x + 0.082 + n * 0.165, 1.515, 0.056, "light"); n += 1; }
}
fn draw_mini() {
    let m = mini_box();
    let rows = this.b.land.len(); let cols = this.b.land[0].len();
    rect(m[0] - 0.01, m[1] - 0.01, m[2] + 0.02, m[3] + 0.02, 0.02, "shade");
    plain_rect(m[0], m[1], m[2], m[3], "minigrass");
    let w = m[2] / cols; let h = m[3] / rows;
    for p in this.mini { plain_rect(m[0] + p[1] * w, m[1] + p[0] * h, min(p[2], cols - p[1]) * w, min(2, rows - p[0]) * h + 0.0012, ["dark", "stone2", "water", "leaves", "gem"][p[3]]); }
    for d in this.dots { let s = d[3]; let x = m[0] + d[0] * w - s / 2.0; let y = m[1] + d[1] * h - s / 2.0; if d[2] { plain_triangle(x - 0.002, y - 0.002, s + 0.004, s + 0.004, "bad"); } else { plain_rect(x, y, s, s, "light"); } }
    let g = this.goal_now();
    if g != () && g.at != () { sign("star", m[0] + g.at[1] * w - 0.016, m[1] + g.at[0] * h - 0.016, 0.032, 0.032, "gold"); }
    let bad = this.b.trouble;
    if bad != () && this.b.time - bad[2] < 6.0 { let r = 0.05 + wave(8.0, 0.0) * 0.012; ring(m[0] + bad[0] * w - r / 2.0, m[1] + bad[1] * h - r / 2.0, r, r, 0.006, "bad"); }
    let a = this.place_at(0.0, 0.18); let e = this.place_at(1.0, 1.2);
    let x0 = max(a[0], 0.0); let z0 = max(a[1], 0.0);
    frame(m[0] + x0 * w, m[1] + z0 * h, (min(e[0], cols * 1.0) - x0) * w, (min(e[1], rows * 1.0) - z0) * h, 0.003, 0.004, "light");
}
// The small map, every other square, with those alike side by side put together
fn make_mini() {
    this.mini = [];
    let cols = this.b.land[0].len();
    for r in range(0, this.b.land.len(), 2) {
        let land = this.b.land[r]; let seen = this.b.seen[r];
        let from = 0; let was = -1;
        for c in range(0, cols, 2) {
            let k = if seen[c] == '0' { 0 } else { switch land[c] { 'r' => 1, 'w' => 2, 't' => 3, 'c' => 4, _ => -1 } };
            if k != was { if was >= 0 { this.mini.push([r, from, c - from, was]); } was = k; from = c; }
        }
        if was >= 0 { this.mini.push([r, from, cols - from, was]); }
    }
}

fn draw_missions() {
    camera_flat(0, 10, 10, 0, 0, 0, 9);
    sky("mapsky", "maplow");
    solid_block(#{ x: 0, y: -0.5, z: 0, w: 40, h: 1, d: 40, color: "grass", look: "grass" });
    // Greener below, where the Goo Lands are, and gray above
    for k in 0..6 { solid_block(#{ x: 0, y: -0.49 + k * 0.004, z: -11.2 - k * 1.1, w: 40, h: 1, d: 20, color: mix("grass", "ash", (k + 1) / 6.0), look: "grass" }); }
    for k in 0..16 { let a = luck(k, 3, 1); let e = luck(k, 5, 2); let side = if k % 2 == 0 { -1.0 } else { 1.0 }; let z = -8.5 + k * 1.15; solid_tree(#{ x: side * (3.7 + a * 1.6), y: 0, z: z, w: 1.5 + e * 0.5, h: 2.0 + a, color: if z < -4.0 { "ash" } else if a < 0.5 { "leaves" } else { "leaves2" }, trunk: "trunk", seed: k + 1, kind: if e > 0.5 { "pine" } else { "leafy" } }); }
    solid_model(site_model("hearth", false), #{ x: 2.9, y: 0, z: 6.0, size: 0.8 });
    solid_model(site_model("hearth", true), #{ x: -3.0, y: 0, z: -4.4, size: 0.8 });
    draw_map_of(this.the_map());
}
