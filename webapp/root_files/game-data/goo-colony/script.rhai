// Goo Colony: a home under a hill, cut open from the side, for a dozen goos with names.
//
// The hill is 4 spaces wide and 11 deep. Space i is in row i / 4, and 44 stands for the grass outside. `t` has one for each:
// #{ d: dug out, p: how much of it is dug (0 to 1), from: which way it was dug (1 or -1), lad: a ladder goes down from it,
// mark: somebody should dig it, f: what's hidden or found there, met: what's found there has been dealt with, k: its room,
// lv: the room's level, wet: a leak's water stands in it, src: the space that water comes from }.
// `ground` is the same hill in small squares, for earth(): 12 rows of hilltop, then 8 rows and 10 columns to a space.
// `air`, `warm`, and `near` (who's beside whom) are worked out by survey() whenever something is dug, built, or changes.
//
// `goos` are #{ id: its place in content("goos"), at: the space it's in, x, y (counted in spaces), way: the points it walks
// through, to: where it's going, does: "work", "sleep", "play", "call", "stroll", or "", post: a room it was given (-1 to choose
// by itself, 44 for outside), e: energy, h: how full it is, m: its cheer, w: seconds left of what it does, bad: why it's
// unhappy, z: asleep }. Nothing that goes wrong takes anything away: a goo with too little of something only tires sooner.

/* ---- Where things are ---- */

fn sq() { 1.0 / 42.0 }
fn out() { 44 }
fn foot_of(i) { if i == 44 { -0.32 } else { i / 4 + 0.77 } }
fn sx(x) { (1.0 + x * 10.0) / 42.0 }
fn sy(y) { (12.0 + y * 8.0) / 42.0 - this.look }
fn space_name(i) { content("depths")[depth_of(i)] }
fn depth_of(i) { if i == 44 { 0 } else { min(i / 12, 3) } }
fn hill(x) { 9 + (if x < 6 || x > 35 { -1 } else { 0 }) + (if x > 24 && x < 31 { -1 } else { 0 }) }

/* ---- The start ---- */

fn a_space() { #{ d: false, p: 0.0, from: 1, nb: -1, lad: false, mark: false, f: "", met: false, k: "", lv: 0, wet: false, src: -1 } }
fn a_goo(id, at, x) { #{ id: id, at: at, x: x, y: foot_of(at), way: [], to: at, does: "", post: -1, e: 80.0, h: 90.0, m: 70.0, w: 0.5, bad: "", z: false, like: 0, mind: "", bed: 0 } }

fn start(puzzle) {
    let game = #{
        t: [], ground: [], near: [], air: [], warm: [], breath: 4, goos: [], food: setting("food"), pebbles: setting("pebbles"), gems: 0,
        got: 0, dug: 0, day: 1, clock: 0.12, stage: 0, goal: 0, base: 0, stars: 0, friends: [], ruins: 0, songs: 0.0, awake: false, sung: 0.0, dropped: 0.0, pick_goo: -1,
        event: "", event_time: 0.0, next_event: 150.0, coming: 0.0, naps: 0, tired: 0.0,
        look: -0.2, aim: (), speed: 0.0, from: (), hand: (), sheet: "", pick: -1, send: -1, cur: 0, keys: false, fast: false, show: "", time: 0.0, tick: 0.0,
        note: "", note_time: 0.0, away: (), stale: false,
        talk: [], said: 0, quiet: 0.0, told: [], stick: (), pull: [0.0, 0.0], last_seen: ()
    };
    for i in 0..44 { game.t.push(a_space()); }
    // What's hidden, somewhere else in every new game. What's right beside the first space is always plain soil.
    let plans = [[[3, 4, 6, 7, 8, 9, 10, 11], ["seep", "nest", "basket", "snail"]], [[12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23], ["crystal", "crystal", "seep", "glow", "sleeper", "basket"]],
        [[24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35], ["ruin", "ruin", "ruin", "crystal", "mole", "sleeper", "nest", "seep"]], [[36, 37, 38, 39, 40, 43], ["crystal", "newt", "nest"]]];
    for plan in plans {
        let places = shuffled(plan[0]);
        for n in 0..plan[1].len() { game.t[places[n]].f = plan[1][n]; }
    }
    game.t[41].f = "heart";
    game.t[1].d = true;
    game.t[1].p = 1.0;
    game.lay_ground();
    game.survey();
    for n in 0..3 { let g = a_goo(n, if n == 2 { 44 } else { 1 }, [1.5, 1.8, 2.1][n]); g.w = 0.5 + n; game.goos.push(g); }
    game.tell("start");
    game
}

fn theme() { #{ panel: "#fffaf0" } }

/* ---- The hill in small squares ---- */

fn lay_ground() {
    this.ground = table(100, 42, 1);
    for x in 0..42 { for y in 0..hill(x) { this.ground[y][x] = 0; } }
    // The way in
    for y in hill(13)..12 { for x in 12..15 { this.ground[y][x] = -1; } }
    for i in 0..44 { this.carve(i); }
}
// Cuts a space out as far as it's been dug, and the way down from it
fn carve(i) {
    let s = this.t[i];
    let many = if s.d { 10 } else { (s.p * 10.0).to_int() };
    let left = 1 + (i % 4) * 10;
    let top = 12 + (i / 4) * 8;
    for n in 0..many { let x = if s.from > 0 { left + n } else { left + 9 - n }; for y in top..top + 6 { this.ground[y][x] = -1; } }
    if s.lad { for y in top + 6..top + 8 { for x in left + 1..left + 4 { this.ground[y][x] = -1; } } }
}

/* ---- What reaches where ---- */

fn season() { ((this.day - 1) / setting("season_days")) % 4 }
fn season_name() { ["Spring", "Summer", "Autumn", "Winter"][this.season()] }

fn count_of(k) { let n = 0; for s in this.t { if s.k == k { n += 1; } } n }
fn beds() { let n = 0; for s in this.t { if s.k == "beds" { n += 2 + s.lv * 2; } } n }
fn most_food() { let n = 40; for s in this.t { if s.k == "pantry" { n += 30 * s.lv; } } if this.friends.contains("snail") { n += 20; } n }

// How many steps it is from a space to every other, through open ones, and which way back
fn steps_from(i) {
    let far = [];
    far.pad(45, 99);
    let back = [];
    back.pad(45, -1);
    far[i] = 0;
    let todo = [i];
    let n = 0;
    while n < todo.len() {
        let at = todo[n];
        n += 1;
        for to in this.near[at] { if far[to] == 99 { far[to] = far[at] + 1; back[to] = at; todo.push(to); } }
    }
    #{ far: far, back: back }
}

fn find_near() {
    this.near = [];
    for i in 0..44 {
        let all = [];
        if this.t[i].d {
            if i % 4 > 0 && this.t[i - 1].d { all.push(i - 1); }
            if i % 4 < 3 && this.t[i + 1].d { all.push(i + 1); }
            if i > 3 && this.t[i - 4].d && this.t[i - 4].lad { all.push(i - 4); }
            if i < 40 && this.t[i].lad && this.t[i + 4].d { all.push(i + 4); }
            if i == 1 { all.push(44); }
        }
        this.near.push(all);
    }
    this.near.push([1]);
}

fn survey() {
    this.stale = false;
    this.find_near();
    // Air comes in at the door and from moss, less with each open space it goes through
    let air = [];
    air.pad(45, 0);
    this.breath = 4;
    let from = [[1, 4]];
    for i in 0..44 { if this.t[i].k == "moss" { from.push([i, 3 + this.t[i].lv]); this.breath += 2 + this.t[i].lv * 2; } }
    for s in from { let far = this.steps_from(s[0]).far; for i in 0..44 { if far[i] < 99 { air[i] = max(air[i], s[1] - far[i]); } } }
    let more = if this.friends.contains("glow") { 1 } else { 0 };
    if this.goos.len() > this.breath { more -= 1; }
    for i in 0..44 { air[i] = limit(air[i] + more, 0, 6); }
    air[44] = 5;
    this.air = air;
    // Warmth goes through soil too, and fades with depth and in winter
    let base = [3, 4, 3, 0][this.season()] + if this.awake { 2 } else { 0 } + if this.friends.contains("newt") { 1 } else { 0 } - if this.event == "draft" { 1 } else { 0 };
    let warm = [];
    for i in 0..44 { warm.push(base - depth_of(i) - if this.t[i].wet { 1 } else { 0 }); }
    for j in 0..44 {
        if this.t[j].k != "spring" { continue; }
        let much = 2 + this.t[j].lv;
        for r in max(j / 4 - much + 1, 0)..min(j / 4 + much, 11) { for c in 0..4 { let i = r * 4 + c; let gives = much - abs(r - j / 4) - abs(c - j % 4); if gives > 0 { warm[i] += gives; } } }
    }
    for i in 0..44 { warm[i] = limit(warm[i], -2, 8); }
    warm.push(3);
    this.warm = warm;
}
fn has_water(i) {
    if this.t[i].wet { return true; }
    for j in 0..44 { if this.t[j].k == "well" && abs(j / 4 - i / 4) + abs(j % 4 - i % 4) <= 1 + this.t[j].lv { return true; } }
    false
}

/* ---- Digging ---- */

fn is_open(i) { depth_of(i) <= this.stage }
fn can_dig(i) {
    if i < 0 || i > 43 || this.t[i].d || !this.is_open(i) { return false; }
    (i % 4 > 0 && this.t[i - 1].d) || (i % 4 < 3 && this.t[i + 1].d) || (i > 3 && this.t[i - 4].d) || (i < 40 && this.t[i + 4].d)
}
// Where to stand to dig a space: beside it when that's possible, or else above or below it
fn stand_by(i) {
    if this.t[i].nb >= 0 { return this.t[i].nb; }
    if i % 4 > 0 && this.t[i - 1].d { return i - 1; }
    if i % 4 < 3 && this.t[i + 1].d { return i + 1; }
    if i > 3 && this.t[i - 4].d { return i - 4; }
    if i < 40 && this.t[i + 4].d { return i + 4; }
    -1
}
fn dig_time(i) { if this.dug == 0 { 3.0 } else if this.dug == 1 { 8.0 } else { [12.0, 19.0, 27.0, 35.0][depth_of(i)] } }

fn dig_on(i, much) {
    let nb = this.stand_by(i);
    if this.t[i].nb < 0 {
        this.t[i].nb = nb;
        this.t[i].from = if nb == i + 1 { -1 } else { 1 };
        // (Through the floor first, when it's from above or below)
        if nb == i - 4 { this.t[i - 4].lad = true; this.carve(i - 4); }
        if nb == i + 4 { this.t[i].lad = true; }
    }
    let was = (this.t[i].p * 10.0).to_int();
    this.t[i].p = min(this.t[i].p + much / this.dig_time(i), 1.0);
    if (this.t[i].p * 10.0).to_int() != was {
        this.carve(i);
        let part = if this.t[i].from > 0 { this.t[i].p } else { 1.0 - this.t[i].p };
        let y = this.sy(i / 4 + 0.6);
        if y > 0.25 && y < 1.4 { burst(sx(i % 4 + part), y, "pebble", 4); sound("dig"); }
    }
    if this.t[i].p >= 1.0 { this.open_up(i); }
}

fn open_up(i) {
    this.t[i].d = true;
    this.t[i].mark = false;
    this.dug += 1;
    let pays = 5 + depth_of(i) * 2;
    this.pebbles += pays;
    // A ladder too when it's a long way around to what's above or below
    this.find_near();
    for up in [i - 4, i] {
        if up < 0 || up > 39 || !this.t[up].d || !this.t[up + 4].d || this.t[up].lad { continue; }
        if this.steps_from(up).far[up + 4] > 3 { this.t[up].lad = true; this.carve(up); this.find_near(); }
    }
    this.carve(i);
    this.tell_at(i, "+" + pays, "light");
    sound("open");
    this.find(i);
    this.survey();
}
fn tell_at(i, words, color) { let y = this.sy(i / 4 + 0.35); if y > 0.24 && y < 1.4 { rise(words, limit(sx(i % 4 + 0.5), 0.2, 0.8), y, 0.05, color); } }

fn find(i) {
    let f = this.t[i].f;
    if f == "" { return; }
    if f == "seep" { this.t[i].wet = true; this.t[i].src = i; this.tell("leak"); return; }
    sound("find");
    burst(sx(i % 4 + 0.5), this.sy(i / 4 + 0.4), "star", 16);
    switch f {
        "nest" => { this.pebbles += 15; this.t[i].met = true; this.say_so("An old nest, with 15 pebbles in it"); }
        "basket" => { this.food = min(this.food + 12, this.most_food()); this.t[i].met = true; this.say_so("Mushrooms! That's 12 food"); }
        "crystal" => { this.add_gems(6); this.say_so("Crystals! A Crystal Bed can grow more"); }
        "sleeper" => {
            this.t[i].met = true;
            let id = if this.is_here(10) { 11 } else { 10 };
            let g = a_goo(id, i, i % 4 + 0.6);
            g.e = 60.0;
            this.goos.push(g);
            this.tell(if id == 10 { "soot" } else { "wisp" });
        }
        "ruin" => { this.ruins += 1; this.add_gems(3); this.tell("ruin" + this.ruins); }
        "heart" => { this.tell("heart"); }
        _ => { this.sheet = "friend"; this.pick = i; }
    }
}
fn add_gems(n) { this.gems += n; this.got += n; }
fn is_here(id) { for g in this.goos { if g.id == id { return true; } } false }

/* ---- Rooms ---- */

fn cost_now(k) { let n = this.count_of(k); (content(k).cost * (1.0 + n * 0.25)).round().to_int() }
fn better_cost(i) { let lv = this.t[i].lv; [content(this.t[i].k).cost + [0, 12, 32][lv], [0, 4, 10][lv]] }

// What can be made in a space, what suits it best first
fn choices(i) {
    let all = [];
    for k in content("kinds") {
        if content(k).stage > this.stage { continue; }
        if k == "well" { if this.t[i].f == "seep" { all.insert(0, k); } continue; }
        if k == "crystal" { if this.t[i].f == "crystal" { all.insert(0, k); } continue; }
        if k == "song" && this.ruins < 3 { continue; }
        all.push(k);
    }
    all
}
fn can_pay(k) { this.pebbles >= this.cost_now(k) && this.gems >= (content(k).gems ?? 0) }
fn build(i, k) {
    let gems = content(k).gems ?? 0;
    if !this.can_pay(k) { this.too_little(this.cost_now(k), gems); return; }
    this.pebbles -= this.cost_now(k);
    this.gems -= gems;
    this.t[i].k = k;
    this.t[i].lv = 1;
    if k == "well" { for j in 0..44 { if this.t[j].src == i { this.t[j].wet = false; this.t[j].src = -1; } } }
    sound("build");
    burst(sx(i % 4 + 0.5), this.sy(i / 4 + 0.4), content(k).wall, 14);
    this.sheet = "";
    this.survey();
    this.wake_up(content(k).job != ());
}
fn too_little(pebbles, gems) {
    sound("no");
    this.say_so(if this.pebbles < pebbles { "You need " + (pebbles - this.pebbles).to_int() + if (pebbles - this.pebbles).to_int() == 1 { " more pebble" } else { " more pebbles" } + ". Digging gives some" } else { "You need " + (gems - this.gems) + if gems - this.gems == 1 { " more crystal" } else { " more crystals" } + ". Look further down" });
}
fn improve(i) {
    if this.t[i].lv >= 3 { return; }
    let cost = this.better_cost(i);
    if this.pebbles < cost[0] || this.gems < cost[1] { this.too_little(cost[0], cost[1]); return; }
    this.pebbles -= cost[0];
    this.gems -= cost[1];
    this.t[i].lv += 1;
    sound("star");
    burst(sx(i % 4 + 0.5), this.sy(i / 4 + 0.4), "star", 18);
    this.survey();
}
// Half of what it cost comes back
fn clear_out(i) {
    let back = 0.0 + content(this.t[i].k).cost * 0.5;
    this.pebbles += back.to_int();
    this.t[i].k = "";
    this.t[i].lv = 0;
    if this.t[i].f == "seep" { this.t[i].wet = true; this.t[i].src = i; }
    for n in 0..this.goos.len() { if this.goos[n].post == i { this.goos[n].post = -1; } if this.goos[n].to == i && this.goos[n].does != "" { this.goos[n].does = ""; this.goos[n].w = 0.0; this.goos[n].z = false; } }
    this.sheet = "";
    sound("open");
    this.survey();
}
// Whoever isn't busy looks for something to do at once
fn wake_up(work) { if work { for n in 0..this.goos.len() { if !this.goos[n].z && (this.goos[n].does == "" || this.goos[n].does == "call") { this.goos[n].w = min(this.goos[n].w, 0.2); } } } }

/* ---- What each goo does ---- */

fn skill(id, job) { let who = content("goos")[id]; if who.good == job { 1.6 } else if who.not == job { 0.6 } else { 1.0 } }
fn pace_of(n) {
    let g = this.goos[n];
    let at = g.at;
    (0.5 + g.m * 0.006) * (if this.air[at] < 1 { 0.6 } else { 1.0 }) * (if g.h < 1.0 { 0.6 } else { 1.0 })
}
fn on_it(i, but) { let c = 0; for n in 0..this.goos.len() { if n != but && this.goos[n].to == i && this.goos[n].does == "work" { c += 1; } } c }

fn walk_to(n, i, x, does, w) {
    let g = this.goos[n];
    let way = [];
    // (Out of a hole it was digging, by the ladder)
    if abs(g.y - foot_of(g.at)) > 0.05 { let l = g.at % 4 + 0.25; if g.at == 44 { l = 1.25; } way.push([l, g.y, g.at]); way.push([l, foot_of(g.at), g.at]); }
    if i != g.at {
        let back = this.steps_from(i).back;
        let at = g.at;
        let turns = 0;
        while at != i && turns < 50 {
            let to = back[at];
            if to < 0 { return false; }
            if at == 44 || to == 44 || at / 4 != to / 4 {
                let l = (if at == 44 { to } else { at }) % 4 + 0.25;
                way.push([l, foot_of(at), at]);
                way.push([l, foot_of(to), to]);
            } else { way.push([to % 4 + if to > at { 0.1 } else { 0.9 }, foot_of(to), to]); }
            at = to;
            turns += 1;
        }
    }
    way.push([x, foot_of(i), i]);
    this.goos[n].way = way;
    this.goos[n].to = i;
    this.goos[n].does = does;
    this.goos[n].w = w;
    this.goos[n].z = false;
    true
}
fn dig_x(i) { let nb = this.stand_by(i); if nb == i - 1 { nb % 4 + 0.92 } else if nb == i + 1 { nb % 4 + 0.08 } else { nb % 4 + 0.25 } }
fn go_dig(n, i) {
    let nb = this.stand_by(i);
    if nb < 0 || !this.walk_to(n, nb, this.dig_x(i), "work", 0.0) { return false; }
    this.goos[n].to = i;
    true
}
fn go_work(n, i) { this.walk_to(n, i, if i == 44 { pick([2.22, 2.66, 3.08, 3.52]) } else { i % 4 + 0.62 + this.on_it(i, n) * 0.22 }, "work", 9.0) }

// What to do next
fn think(n) {
    let g = this.goos[n];
    this.goos[n].does = "";
    this.goos[n].w = 1.0;
    if g.e < 18.0 { this.go_sleep(n); return; }
    if g.m < 48.0 && random(3) > 0 { if this.go_play(n) { return; } }
    let who = content("goos")[g.id];
    // Its own place first, when it was given one
    if g.post == 44 && this.on_it(44, n) < 2 { this.go_work(n, 44); return; }
    if g.post >= 0 { let k = this.t[g.post].k; if k != "" && content(k).job != () && this.on_it(g.post, n) < content(k).places && this.go_work(n, g.post) { return; } }
    let far = this.steps_from(g.at).far;
    let hungry = this.food < this.goos.len() * 1.5 + 4.0;
    let best = -1;
    let most = 0.0;
    for i in 0..44 {
        let s = this.t[i];
        let likes = 0.0;
        let away = 0;
        if s.mark && !s.d {
            let nb = this.stand_by(i);
            if nb < 0 || far[nb] == 99 || this.on_it(i, n) >= 2 { continue; }
            likes = (if this.on_it(i, n) > 0 { 2.2 } else { 3.6 }) * skill(g.id, "dig");
            away = far[nb];
        } else if s.k != "" && content(s.k).job != () {
            if far[i] == 99 || this.on_it(i, n) >= content(s.k).places { continue; }
            // (Somebody was given this place, and will be back)
            let kept = false;
            for o in this.goos { if o.post == i && o.id != g.id && !o.z { kept = true; } }
            if kept && content(s.k).places < 2 { continue; }
            likes = switch s.k { "garden" => if hungry { 7.0 } else if this.food >= this.most_food() - 1.0 { 0.5 } else { 3.4 }, "crystal" => 2.8, "song" => if this.awake || !this.t[41].d { 1.9 } else { 3.2 }, _ => 2.4 } * skill(g.id, content(s.k).job);
            away = far[i];
        } else { continue; }
        likes -= away * 0.12;
        if likes > most { most = likes; best = i; }
    }
    let room = this.on_it(44, n) < 2;
    let gather = (if hungry { 1.9 } else { 1.1 }) * skill(g.id, "forage");
    if best >= 0 && (most >= gather || !room) { if this.t[best].d { this.go_work(n, best); } else { this.go_dig(n, best); } return; }
    // Nothing wants doing, so it plays, has a stroll, or looks for things outside
    if g.m < 75.0 && random(3) == 0 && this.go_play(n) { return; }
    if room && (this.food < this.most_food() - 1.0 || this.pebbles < 40) { this.go_work(n, 44); return; }
    let open = [];
    for i in 0..44 { if far[i] < 4 { open.push(i); } }
    if open.len() > 0 { let i = pick(open); this.walk_to(n, i, i % 4 + 0.35 + random() * 0.5, "stroll", 3.0 + random() * 3.0); }
}
fn go_sleep(n) {
    let g = this.goos[n];
    let far = this.steps_from(g.at).far;
    let best = -1;
    for i in 0..44 {
        if this.t[i].k != "beds" || far[i] == 99 { continue; }
        let c = 0;
        for m in 0..this.goos.len() { if m != n && this.goos[m].does == "sleep" && this.goos[m].to == i { c += 1; } }
        if c < 2 + this.t[i].lv * 2 && (best < 0 || far[i] < far[best]) { best = i; }
    }
    if best < 0 { this.goos[n].does = "sleep"; this.goos[n].to = g.at; this.goos[n].way = []; this.nap(n); return; }
    // (A bed of its own, where nobody else lies)
    let taken = [];
    for m in 0..this.goos.len() { if m != n && this.goos[m].does == "sleep" && this.goos[m].to == best { taken.push(this.goos[m].bed); } }
    let bed = 0;
    while taken.contains(bed) { bed += 1; }
    this.walk_to(n, best, best % 4 + bed_x(bed), "sleep", 0.0);
    this.goos[n].bed = bed;
}
fn bed_x(bed) { [0.42, 0.62, 0.82, 0.52, 0.72, 0.92, 0.36, 0.6][bed % 8] }
fn nap(n) { if !this.goos[n].z { this.goos[n].z = true; if this.goos[n].bad != "" { this.naps += 1; } } }
fn go_play(n) {
    let far = this.steps_from(this.goos[n].at).far;
    for i in 0..44 {
        if this.t[i].k != "playroom" || far[i] == 99 { continue; }
        let c = 0;
        for g in this.goos { if g.does == "play" && g.to == i { c += 1; } }
        if c < 1 + this.t[i].lv * 2 { return this.walk_to(n, i, i % 4 + 0.4 + c * 0.13, "play", 8.0); }
    }
    false
}

fn walk(n, seconds) {
    let go_far = seconds * 0.85;
    while go_far > 0.0 && this.goos[n].way.len() > 0 {
        let p = this.goos[n].way[0];
        let dx = p[0] - this.goos[n].x;
        let dy = p[1] - this.goos[n].y;
        let far = distance(0.0, 0.0, dx, dy);
        if far <= go_far { this.goos[n].x = p[0]; this.goos[n].y = p[1]; this.goos[n].at = p[2]; this.goos[n].way.remove(0); go_far -= far; }
        else { this.goos[n].x += dx / far * go_far; this.goos[n].y += dy / far * go_far; go_far = 0.0; }
    }
}

// What one goo does for a moment
fn act(n, seconds) {
    let g = this.goos[n];
    if g.way.len() > 0 { this.walk(n, seconds); this.goos[n].like = 0; if g.e < 1.0 { this.goos[n].e = 1.0; } return; }
    switch g.does {
        "sleep" => {
            if !g.z { this.nap(n); }
            let i = g.at;
            let rest = if this.t[min(i, 43)].k == "beds" && i < 44 { 5.0 + this.t[i].lv } else { 3.2 };
            if g.bad != "" { rest *= 0.5; }
            this.goos[n].e = min(g.e + rest * seconds, 100.0);
            if this.goos[n].e >= 96.0 { this.goos[n].z = false; this.goos[n].does = ""; this.goos[n].w = 0.3; }
        }
        "work" => this.work(n, seconds),
        "play" => { this.goos[n].m = min(g.m + 4.0 * seconds, 100.0); this.goos[n].w -= seconds; if this.goos[n].w <= 0.0 { this.think(n); } }
        _ => { this.goos[n].w -= seconds; if this.goos[n].w <= 0.0 { this.think(n); } }
    }
}

fn work(n, seconds) {
    let g = this.goos[n];
    let i = g.to;
    let pace = this.pace_of(n) * seconds;
    this.goos[n].e -= seconds * 1.15;
    this.goos[n].w -= seconds;
    if this.goos[n].e <= 0.0 { this.goos[n].e = 0.0; this.think(n); return; }
    if i != 44 && !this.t[i].d {
        if !this.t[i].mark { this.think(n); return; }
        this.goos[n].like = liking(g.id, "dig");
        this.dig_on(i, pace * skill(g.id, "dig") * if this.friends.contains("mole") { 1.4 } else { 1.0 });
        // It goes in as the hole gets deeper
        let p = this.t[i].p;
        let side = if this.t[i].nb == i - 1 || this.t[i].nb == i + 1 { true } else { false };
        let on = this.on_it(i, n);
        if side || p > 0.2 { this.goos[n].y = foot_of(i); this.goos[n].x = i % 4 + if this.t[i].from > 0 { max(p - 0.1, if side { -0.08 } else { 0.25 }) } else { min(1.1 - p, 1.08) }; }
        if this.t[i].d { this.goos[n].at = i; this.goos[n].w = 0.4; this.goos[n].does = ""; for m in 0..this.goos.len() { if m != n && this.goos[m].to == i && this.goos[m].does == "work" { this.goos[m].does = ""; this.goos[m].w = 0.6; if this.goos[m].way.len() == 0 { this.goos[m].at = i; this.goos[m].y = foot_of(i); } } } }
        return;
    }
    if i == 44 {
        this.goos[n].like = liking(g.id, "forage");
        let much = pace * skill(g.id, "forage");
        this.food = min(this.food + much * if this.season() == 3 { 0.06 } else { 0.12 }, max(this.most_food(), this.food));
        this.pebbles += much * 0.06;
        if this.goos[n].w <= 0.0 { this.think(n); }
        return;
    }
    let s = this.t[i];
    let job = if s.k == "" { () } else { content(s.k).job };
    if job == () { this.think(n); return; }
    this.goos[n].like = liking(g.id, job);
    let much = pace * skill(g.id, job) * (0.6 + s.lv * 0.4) * (if s.wet && s.k != "garden" { 0.7 } else { 1.0 });
    switch s.k {
        "garden" => { this.food = min(this.food + much * 0.21 * (if this.has_water(i) { 1.4 } else { 1.0 }) * (if this.warm[i] < 2 { 0.5 } else { 1.0 }) * (if this.event == "rain" { 1.5 } else { 1.0 }), max(this.most_food(), this.food)); }
        "workshop" => { this.pebbles += much * 0.2; }
        "crystal" => { let was = this.dropped.to_int(); this.dropped += much * 0.055; if this.dropped.to_int() > was { this.add_gems(1); this.tell_at(i, "+1", "crystal"); } }
        "song" => { this.sung = 20.0; if this.t[41].d { this.songs += much * 0.17; } }
        _ => {}
    }
    if this.goos[n].w <= 0.0 { this.think(n); }
}
fn liking(id, job) { let who = content("goos")[id]; if who.good == job { 1 } else if who.not == job { -1 } else { 0 } }

// Every so often, how each one feels and why
fn feel(n, seconds) {
    let g = this.goos[n];
    let who = content("goos")[g.id];
    let slow = if g.z { 0.5 } else { 1.0 };
    let h = g.h - seconds * 2.6 * slow;
    if h < 40.0 && this.food >= 1.0 { this.food -= 1.0; h += 60.0; }
    this.goos[n].h = max(h, 0.0);
    let at = g.at;
    let air = this.air[at];
    let warm = this.warm[at];
    let wet = at < 44 && this.t[at].wet;
    // (What troubles it goes on troubling it for as long as it's there)
    let bad = "";
    let feels = 62.0 + g.like * (if g.like > 0 { 14.0 } else { 24.0 }) + this.friends.len() * 3.0 + (if this.sung > 0.0 { 6.0 } else { 0.0 }) + (if this.awake { 5.0 } else { 0.0 });
    if g.like < 0 { bad = "job"; }
    if who.not == "deep" && at < 44 && at >= 24 { feels -= 14.0; bad = "deep"; }
    if who.not == "damp" && wet { feels -= 16.0; bad = "damp"; }
    if who.not == "cold" && warm < 3 { feels -= 12.0; bad = "chill"; }
    let tires = 0.0;
    if warm < 2 { feels -= 14.0 + (1 - warm) * 5.0; tires += 0.9; bad = "cold"; }
    if air < 1 { feels -= 22.0; tires += 1.6; bad = "air"; }
    if this.goos[n].h <= 0.0 { feels -= 32.0; tires += 1.8; bad = "food"; }
    this.goos[n].bad = if bad == "job" || bad == "deep" || bad == "damp" || bad == "chill" { "" } else { bad };
    this.goos[n].mind = bad;
    if !g.z && tires > 0.0 { this.goos[n].e = max(g.e - tires * seconds, 0.0); if this.goos[n].e <= 0.0 && g.way.len() == 0 && g.does != "sleep" { this.think(n); } }
    this.goos[n].m = limit(g.m + limit(limit(feels, 5.0, 100.0) - g.m, -1.6 * seconds, 1.6 * seconds), 0.0, 100.0);
}
fn cheer() { let all = 0.0; for g in this.goos { all += g.m; } (all / this.goos.len()).round().to_int() }

/* ---- Days, visitors, and small surprises ---- */

fn morning() {
    let was = this.season();
    this.day += 1;
    if this.season() != was { this.say_so(this.season_name() + " is here"); if this.season() == 3 && !this.awake { this.tell("winter"); } }
    else if this.season() == 2 && (this.day - 1) % setting("season_days") == setting("season_days") - 1 { this.say_so("Winter comes tomorrow"); }
    // Neighbors never let anybody go hungry for long
    if this.food < 1.0 { this.food += 4 + this.goos.len(); this.say_so("Somebody left a basket of food at the door"); }
    if this.friends.contains("snail") { this.food = min(this.food + 5, max(this.most_food(), this.food)); }
    // Water goes on from a leak to one space more, up to two
    for i in 0..44 {
        if this.t[i].f != "seep" || !this.t[i].wet { continue; }
        let many = 0;
        for s in this.t { if s.src == i { many += 1; } }
        if many > 2 { continue; }
        for j in this.near[i] { if j < 44 && j >= i - 1 && !this.t[j].wet && this.t[j].k != "well" { this.t[j].wet = true; this.t[j].src = i; break; } }
    }
    this.survey();
}

// Somebody new, when there's a bed, food, and good cheer for them
fn why_nobody() {
    if this.goos.len() >= 12 { return "Everyone's here"; }
    if this.beds() <= this.goos.len() { return "Needs a free bed"; }
    if this.food < this.goos.len() { return "Needs more food"; }
    if this.cheer() < 45 { return "Needs more cheer"; }
    ""
}
fn visitors(seconds) {
    if this.why_nobody() != "" { this.coming = 0.0; return; }
    this.coming += seconds;
    if this.coming < (if this.goos.len() < 5 { 14.0 } else { 30.0 }) { return; }
    this.coming = 0.0;
    let id = -1;
    for n in 0..12 { if id < 0 && !this.is_here(n) { id = n; } }
    // (Soot and Wisp are asleep somewhere below until they're found)
    if id == 10 || id == 11 { for s in this.t { if s.f == "sleeper" && !s.met { return; } } }
    let g = a_goo(id, 44, 3.9);
    g.w = 0.0;
    this.goos.push(g);
    this.walk_to(this.goos.len() - 1, 44, 2.0, "call", 1.5);
    sound("hello");
    this.say_so(content("goos")[id].name + " moves in!");
    this.survey();
}

fn surprise(seconds) {
    if this.event != "" {
        this.event_time -= seconds;
        if this.event_time <= 0.0 { let was = this.event; this.event = ""; if was == "draft" { this.survey(); } if was == "trader" && this.sheet == "trade" { this.sheet = ""; } }
        return;
    }
    this.next_event -= seconds;
    if this.next_event > 0.0 || this.stage < 1 { return; }
    this.next_event = 90.0 + random() * 60.0;
    let all = ["rain", "berries", "trader", "rumble"];
    if this.season() == 3 { all = ["draft", "trader", "stars", "rumble"]; } else if this.season() == 1 { all.push("stars"); }
    this.event_time = 45.0;
    let e = pick(all);
    switch e {
        "rain" => { this.event = e; this.say_so("Soft rain. The gardens love it"); }
        "draft" => { this.event = e; this.say_so("A cold draft! It's chillier for a while"); this.survey(); }
        "trader" => { this.event = e; this.event_time = 60.0; this.say_so("A beetle with a bag of crystals is at the door"); }
        "berries" => { this.food = min(this.food + 10, max(this.most_food(), this.food)); this.say_so("A bush by the door is full of berries. +10 food"); }
        "stars" => { this.event = e; for n in 0..this.goos.len() { this.goos[n].m = min(this.goos[n].m + 14.0, 100.0); } this.say_so("Falling stars! Everyone made a wish"); }
        _ => { this.pebbles += 10; shake(0.3); this.say_so("A little rumble shook 10 pebbles loose"); }
    }
}
fn trade_cost() { 10 + this.stage * 4 }
fn trade() {
    if this.event != "trader" { this.sheet = ""; return; }
    if this.food < this.trade_cost() { sound("no"); this.say_so("You need more food for that"); return; }
    this.food -= this.trade_cost();
    this.add_gems(5);
    this.event = "";
    this.sheet = "";
    sound("coins");
    burst(0.5, 0.6, "crystal", 20);
}
fn befriend(i) {
    let f = this.t[i].f;
    let about = content("friends")[f];
    if this.food < about.likes { sound("no"); this.say_so("You need " + (about.likes - this.food).ceiling().to_int() + " more food for that"); return; }
    this.food -= about.likes;
    this.t[i].met = true;
    this.friends.push(f);
    this.sheet = "";
    sound("star");
    burst(sx(i % 4 + 0.5), this.sy(i / 4 + 0.4), "berry", 22);
    this.say_so(about.name + " is your friend now");
    this.survey();
}

/* ---- Goals ---- */

fn goal_now() { let all = content("goals"); if this.goal < all.len() { all[this.goal] } else { this.wish() } }
// After the story there's always another wish, in turn
fn wish() {
    let n = this.goal - content("goals").len();
    let big = n / 6;
    let left = 0;
    for s in this.t { if !s.d { left += 1; } }
    let pay = 40 + n * 5;
    switch n % 6 {
        0 => #{ d: 3, what: "goos", n: 12, says: "Have all 12 goos living here", pay: pay },
        1 => #{ d: 3, what: "songs", n: 60 + big * 30, says: "Sing " + counted((60 + big * 30), "song") + " for the heart", pay: pay },
        2 => #{ d: 3, what: "levels", n: min(6 + big * 4, 20), says: "Have " + counted(min(6 + big * 4, 20), "room") + " at level 2 or more", pay: pay },
        3 => #{ d: 3, what: "gems", n: 25 + big * 10, says: "Find " + (25 + big * 10) + " more crystals", pay: pay },
        4 => if left > 0 { #{ d: 3, what: "more", n: min(3, left), says: "Dig out " + min(3, left) + " more spaces", pay: pay } } else { #{ d: 3, what: "stock", n: 60, says: "Store 60 food", pay: pay } },
        _ => #{ d: 3, what: "cheer", n: min(70 + big * 2, 76), says: "Bring everyone's cheer up to " + min(70 + big * 2, 76), pay: pay }
    }
}
fn goal_at(goal) {
    switch goal.what {
        "dug" => this.dug,
        "more" => this.dug - this.base,
        "have" => this.count_of(goal.k),
        "goos" => this.goos.len(),
        "deep" => { let n = 0; for i in 0..44 { if this.t[i].d { n = max(n, depth_of(i) + 1); } } n }
        "gems" => this.got - this.base,
        "friends" => this.friends.len(),
        "ruins" => this.ruins,
        "levels" => { let n = 0; for s in this.t { if s.lv > 1 { n += 1; } } n }
        "heart" => if this.t[41].d { 1 } else { 0 },
        "songs" => (this.songs - this.base).to_int(),
        "stock" => this.food.to_int(),
        "cheer" => this.cheer(),
        _ => 0
    }
}
fn check_goal() {
    let goal = this.goal_now();
    if this.goal_at(goal) < goal.n { return; }
    this.pebbles += goal.pay;
    if this.stage > 0 { this.add_gems(if this.goal >= content("goals").len() { 4 } else { 1 }); }
    this.goal += 1;
    sound("goal");
    fireworks(["star", "good", "crystal", "berry"], 0.32);
    let done = this.goal >= content("goals").len();
    if done { this.stars += 1; }
    if !this.awake && done { this.awake = true; sound("star"); shake(0.6); this.tell("awake"); this.survey(); this.show_space(41); }
    let next = this.goal_now();
    this.base = switch next.what { "gems" => if done { this.got } else { 0 }, "songs" => if done { this.songs } else { 0 }, "more" => this.dug, _ => 0 };
    if next.d > this.stage {
        this.stage = next.d;
        sound("star");
        this.tell("d" + this.stage);
        this.say_so(content("depths")[this.stage] + " can be dug now");
        this.show_space(this.stage * 12);
    }
}

/* ---- While nobody plays ---- */

// Going away never makes anything worse: everyone rests, the stores fill a little, and what was marked gets dug
fn while_away() {
    let gone = this.time_away(24 * 3600);
    if gone < 60.0 { return; }
    let hours = gone / 3600.0;
    let rate = 0.0;
    let makes = 0.0;
    let grows = 0.0;
    for s in this.t { switch s.k { "garden" => rate += s.lv, "workshop" => makes += s.lv, "crystal" => grows += s.lv, _ => {} } }
    let hands = min(1.0, this.goos.len() * 1.0 / max(rate + makes + grows, 1.0));
    let food = min(rate * 12.0 * hours * hands, max(this.most_food() - this.food, 0.0)).to_int();
    let pebbles = ((4.0 + makes * 14.0 * hands) * min(hours, 8.0) + (makes * 4.0 + 1.0) * max(hours - 8.0, 0.0)).to_int();
    let gems = (grows * 1.5 * min(hours, 12.0) * hands).to_int();
    this.food += food;
    this.pebbles += pebbles;
    if gems > 0 { this.add_gems(gems); }
    let dug = 0;
    let left = gone;
    for turn in 0..6 { for i in 0..44 { if this.t[i].mark && !this.t[i].d && this.can_dig(i) && left > this.dig_time(i) * 3.0 && !["snail", "glow", "mole", "newt", "sleeper", "ruin", "heart"].contains(this.t[i].f) { left -= this.dig_time(i) * 3.0; this.dig_on(i, 999.0); dug += 1; } } }
    for n in 0..this.goos.len() { let g = this.goos[n]; if gone > 600.0 { this.goos[n].e = max(g.e, 90.0); this.goos[n].h = max(g.h, 80.0); this.goos[n].m = max(g.m, 65.0); this.goos[n].z = false; if g.does == "sleep" { this.goos[n].does = ""; this.goos[n].w = 0.5; } } }
    if this.food < this.goos.len() { this.food = max(this.food, this.goos.len() * 1.0); }
    this.event = "";
    this.survey();
    if gone < 600.0 { return; }
    this.sheet = "";
    this.hand = ();
    this.from = ();
    this.send = -1;
    let was = this.away ?? #{ gone: 0.0, food: 0, pebbles: 0, gems: 0, dug: 0 };
    this.away = #{ gone: min(gone + was.gone, 86400.0), food: food + was.food, pebbles: pebbles + was.pebbles, gems: gems + was.gems, dug: dug + was.dug };
}
fn away_card() { [["home", "Good to Be Back"]] }

/* ---- Buttons and presses ---- */

fn bar_y() { 1.475 }
fn bar_spots() {
    let names = [["air", "Show where air reaches"], ["warm", "Show where it's warm"], ["who", "Next goo"], ["home top", if this.look > 0.35 { "Go up to the door" } else { "Go down to the deepest space" }], ["fast", "Make time go faster"]];
    let all = [];
    for n in 0..5 { all.push(#{ id: names[n][0], x: 0.02 + n * 0.194, y: this.bar_y(), w: 0.184, h: 0.105, label: names[n][1] }); }
    all
}
fn sheet_top() { switch this.sheet { "" => if this.send >= 0 { 1.33 } else { 1.46 }, "build" => if this.choices(this.pick).len() > 5 { 0.92 } else { 1.15 }, "room" => 1.02, "goo" => 0.9, _ => 1.08 } }

fn sheet_spots() {
    let y = this.sheet_top();
    let all = [#{ id: "close", x: 0.87, y: y + 0.018, w: 0.105, h: 0.085, label: "Close" }];
    switch this.sheet {
        "build" => { let list = this.choices(this.pick); for n in 0..list.len() { all.push(#{ id: "make " + list[n], x: 0.025 + (n % 5) * 0.191, y: y + 0.125 + (n / 5) * 0.232, w: 0.183, h: 0.222, label: content(list[n]).name + ", " + counted(this.cost_now(list[n]), "pebble") + ". " + content(list[n]).about }); } }
        "room" => {
            let s = this.t[this.pick];
            if s.lv < 3 { all.push(#{ id: "better", x: 0.05, y: y + 0.42, w: 0.56, h: 0.115, label: "Make it better" }); }
            all.push(#{ id: "clear", x: 0.64, y: y + 0.42, w: 0.31, h: 0.115, label: "Clear it out" });
        }
        "goo" => {
            let g = this.goos[this.pick];
            all.push(#{ id: "send", x: 0.05, y: y + 0.55, w: if g.post >= 0 { 0.44 } else { 0.9 }, h: 0.115, label: "Give a job" });
            if g.post >= 0 { all.push(#{ id: "free", x: 0.51, y: y + 0.55, w: 0.44, h: 0.115, label: "Let it choose" }); }
        }
        "friend" => all.push(#{ id: "feed", x: 0.05, y: y + 0.36, w: 0.9, h: 0.12, label: "Share some food" }),
        "trade" => all.push(#{ id: "swap", x: 0.05, y: y + 0.36, w: 0.9, h: 0.12, label: "Trade" }),
        _ => {}
    }
    all
}

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.away != () { return card_spots(away_card()); }
    if this.sheet != "" { return this.sheet_spots(); }
    if this.send >= 0 { return [#{ id: "never mind", x: 0.7, y: 1.355, w: 0.27, h: 0.085, label: "Never mind" }]; }
    let all = this.bar_spots();
    let y = this.sy(-0.75);
    if this.event == "trader" && y > 0.18 { all.push(#{ id: "trader", x: 0.72, y: this.sy(-0.85), w: 0.24, h: 0.2, label: "The beetle at the door" }); }
    all
}

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    sound("tap");
    switch id {
        "home" => { this.away = (); this.sheet = ""; }
        "close" => { this.shut(); }
        "never mind" => { this.send = -1; }
        "air" | "warm" => { this.show = if this.show == id { "" } else { id }; }
        "fast" => { this.fast = !this.fast; }
        "who" => { this.next_goo(); }
        "home top" => { if this.look > 0.35 { this.aim = -0.2; } else { let low = 1; for i in 0..44 { if this.t[i].d { low = i; } } this.show_space(low); } }
        "trader" => { this.sheet = "trade"; }
        "swap" => { this.trade(); }
        "feed" => { this.befriend(this.pick); }
        "better" => { this.improve(this.pick); }
        "clear" => { this.clear_out(this.pick); }
        "send" => { this.send = this.pick; this.sheet = ""; }
        "free" => { this.goos[this.pick].post = -1; this.sheet = ""; }
        _ => if id.starts_with("make ") { this.build(this.pick, id.sub_string(5)); }
    }
    "keep"
}
fn shut() { this.sheet = ""; this.aim = this.near_look(this.look); }
fn next_goo() {
    let n = if this.sheet == "goo" { this.pick + 1 } else { max(this.pick_goo, -1) + 1 };
    this.open_goo(n % this.goos.len());
}
fn open_goo(n) { this.sheet = "goo"; this.pick = n; this.pick_goo = n; this.show_space(this.goos[n].at); }

fn near_look(y) { limit(y, -0.2, 100.0 / 42.0 - this.sheet_top()) }
// Brings a space into view, above whatever is open
fn show_space(i) {
    let y = if i == 44 { 0.1 } else { (12.0 + (i / 4) * 8.0 + 4.0) / 42.0 };
    this.aim = this.near_look(y - (0.24 + this.sheet_top()) / 2.0);
}
// The space at a place on the screen: 44 for outside
fn space_at(x, y) {
    let r = ((y + this.look) * 42.0 - 12.0) / 8.0;
    if r < 0.0 { return 44; }
    let c = limit(((x * 42.0 - 1.0) / 10.0).floor().to_int(), 0, 3);
    min(r.to_int(), 10) * 4 + c
}
fn goo_at(x, y) {
    let best = -1;
    let least = 0.058;
    for n in 0..this.goos.len() { let g = this.goos[n]; let d = distance(sx(g.x), this.sy(g.y) - 0.04, x, y); if d < least { least = d; best = n; } }
    best
}

fn choose(i) {
    if this.send >= 0 { let n = this.send; this.send = -1; this.give(n, i); return; }
    if i == 44 { if this.event == "trader" { this.sheet = "trade"; } else { this.sheet = ""; } return; }
    this.cur = i;
    let s = this.t[i];
    if !s.d {
        this.sheet = "";
        if !this.is_open(i) { sound("no"); this.say_so("Too hard yet. Reach your goals to dig there"); return; }
        if !this.can_dig(i) { sound("no"); this.say_so("Dig next to a space you have"); return; }
        this.t[i].mark = !s.mark;
        sound("tap");
        this.wake_up(this.t[i].mark);
        return;
    }
    sound("tap");
    this.pick = i;
    if s.f == "heart" { this.sheet = ""; this.say_so(if this.awake { "The Heart hums, wide awake" } else { "Fast asleep. Song Halls could wake it" }); return; }
    this.sheet = if content("friends")[s.f] != () && !s.met { "friend" } else if s.k == "" { "build" } else { "room" };
    this.show_space(i);
}
// Gives a goo something to do somewhere
fn give(n, i) {
    let who = content("goos")[this.goos[n].id];
    let done = this.drop_says(n, i);
    if !done.fine { sound("no"); this.say_so(done.says); return; }
    sound("hello");
    if i == 44 { this.goos[n].post = 44; this.go_work(n, 44); }
    else if !this.t[i].d { this.t[i].mark = true; this.goos[n].post = -1; this.go_dig(n, i); }
    else {
        let k = this.t[i].k;
        if k == "beds" { this.walk_to(n, i, i % 4 + bed_x(random(3)), "sleep", 0.0); }
        else if k == "playroom" { this.walk_to(n, i, i % 4 + 0.5, "play", 10.0); }
        else {
            // (Whoever was there finds something else)
            if content(k).places < 2 { for m in 0..this.goos.len() { if m != n { if this.goos[m].post == i { this.goos[m].post = -1; } if this.goos[m].to == i && this.goos[m].does == "work" { this.goos[m].does = ""; this.goos[m].w = 0.3; } } } }
            this.goos[n].post = i;
            this.go_work(n, i);
        }
    }
    this.say_so(who.name + ": " + done.says);
}
// What would come of dropping a goo on a space
fn drop_says(n, i) {
    let who = content("goos")[this.goos[n].id];
    let job = "";
    let says = "";
    if i == 44 { job = "forage"; says = "Look for berries"; }
    else if !this.t[i].d {
        if !this.is_open(i) { return #{ fine: false, says: "Too hard yet" }; }
        if !this.can_dig(i) { return #{ fine: false, says: "Dig next to a space you have" }; }
        job = "dig"; says = "Dig here";
    } else {
        let k = this.t[i].k;
        if k == "" { return #{ fine: false, says: "Make a room here first" }; }
        if k == "beds" { return #{ fine: true, says: "Have a rest", like: 0 }; }
        if k == "playroom" { return #{ fine: true, says: "Go and play", like: 0 }; }
        if content(k).job == () { return #{ fine: false, says: "This looks after itself" }; }
        job = content(k).job;
        says = job_name(job);
    }
    #{ fine: true, says: says, like: liking(this.goos[n].id, job) }
}
fn job_name(job) { switch job { "garden" => "Grow food", "dig" => "Dig", "craft" => "Make pebbles", "crystal" => "Grow crystals", "sing" => "Sing", "forage" => "Look for berries", _ => job } }
fn trait_name(what) { switch what { "garden" => "Gardening", "dig" => "Digging", "craft" => "The workshop", "crystal" => "Crystals", "sing" => "Singing", "forage" => "Berry picking", "cold" => "The cold", "deep" => "Being deep down", "damp" => "Wet feet", _ => what } }

fn on_press(x, y) {
    if this.talking() || this.away != () || y < 0.2 || y > this.sheet_top() { this.from = (); return false; }
    this.keys = false;
    this.speed = 0.0;
    let n = if this.send >= 0 { -1 } else { this.goo_at(x, y) };
    this.from = [x, y, this.look, false, y, n];
    "keep"
}
fn on_move(x, y) {
    if this.from == () { return false; }
    if !this.from[3] && distance(x, y, this.from[0], this.from[1]) < 0.024 { return false; }
    this.from[3] = true;
    this.aim = ();
    if this.from[5] >= 0 { this.hand = [this.from[5], x, y]; this.sheet = ""; return "keep"; }
    this.look = this.near_look(this.from[2] - (y - this.from[1]));
    this.speed = this.speed * 0.5 - (y - this.from[4]) * 15.0;
    this.from[4] = y;
    "keep"
}
fn on_release(x, y) {
    if this.from == () { return false; }
    let from = this.from;
    this.from = ();
    let hand = this.hand;
    this.hand = ();
    if hand != () { if y > 0.2 && y < 1.46 { this.give(hand[0], this.space_at(x, y)); } return "keep"; }
    if from[3] { return "keep"; }
    if from[5] >= 0 { sound("tap"); this.open_goo(from[5]); return "keep"; }
    this.choose(this.space_at(x, y));
    "keep"
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if this.away != () { if key == "Enter" || key == " " { this.away = (); return true; } return false; }
    if key == "g" { sound("tap"); this.next_goo(); return true; }
    if key == "Backspace" || key == "Escape" { if this.sheet == "" && this.send < 0 { return false; } this.send = -1; this.shut(); sound("tap"); return true; }
    if this.sheet != "" { return false; }
    switch key {
        "a" => { this.show = if this.show == "air" { "" } else { "air" }; sound("tap"); return true; }
        "w" => { this.show = if this.show == "warm" { "" } else { "warm" }; sound("tap"); return true; }
        "v" => { this.show = switch this.show { "" => "air", "air" => "warm", _ => "" }; sound("tap"); return true; }
        "f" => { this.fast = !this.fast; sound("tap"); return true; }
        "Enter" | " " => { this.keys = true; this.choose(this.cur); return true; }
        "ArrowUp" => { if this.cur < 4 { this.cur = 44; } else if this.cur < 44 { this.cur -= 4; } }
        "ArrowDown" => { if this.cur == 44 { this.cur = 1; } else if this.cur < 40 { this.cur += 4; } }
        "ArrowLeft" => { if this.cur < 44 && this.cur % 4 > 0 { this.cur -= 1; } }
        "ArrowRight" => { if this.cur < 44 && this.cur % 4 < 3 { this.cur += 1; } }
        _ => return false
    }
    this.keys = true;
    this.show_space(this.cur);
    true
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.from != () && fingers().len() == 0 { this.from = (); this.hand = (); }
    this.time += seconds;
    this.note_frame(seconds);
    if this.stale { this.lay_ground(); this.survey(); }
    if this.aim != () {
        this.look += (this.aim - this.look) * min(seconds * 7.0, 1.0);
        if abs(this.aim - this.look) < 0.002 { this.aim = (); }
    } else if this.from == () && this.speed != 0.0 {
        this.look = this.near_look(this.look + this.speed * seconds);
        this.speed *= max(1.0 - seconds * 4.0, 0.0);
        if abs(this.speed) < 0.01 { this.speed = 0.0; }
    }
    this.while_away();
    if this.talk_frame(seconds) || this.away != () { return true; }
    this.live(seconds * if this.fast { 3.0 } else { 1.0 });
    true
}
fn live(seconds) {
    // (Whoever is in somebody's hand waits)
    let held = if this.hand == () { -1 } else { this.hand[0] };
    for n in 0..this.goos.len() { if n != held { this.act(n, seconds); } }
    this.tick += seconds;
    if this.tick < 0.4 { return; }
    let part = this.tick;
    this.tick = 0.0;
    if this.sung > 0.0 { this.sung -= part; }
    for n in 0..this.goos.len() { if n != held { this.feel(n, part); if this.goos[n].bad != "" && this.goos[n].z { this.tired += part; } } }
    this.clock += part / setting("day_seconds");
    if this.clock >= 1.0 { this.clock -= 1.0; this.morning(); }
    this.visitors(part);
    this.surprise(part);
    this.check_goal();
}

fn finished() { false }
fn status() { "Day " + this.day + ", " + this.season_name().to_lower() + ", " + counted(this.goos.len(), "goo") }

/* ---- A demo: a colony well under way, dug and furnished further ---- */

fn watch_start() {
    this.stage = 1;
    this.pebbles = 400; this.gems = 30; this.food = 60;
    // Twelve spaces dug already, and most of them made into rooms
    for n in 0..12 { let at = -1; for i in 0..24 { if at < 0 && this.can_dig(i) { at = i; } } if at >= 0 { this.open_up(at); } }
    let rooms = ["garden", "beds", "moss", "spring", "garden", "pantry", "workshop"];
    for i in 0..24 {
        if rooms.len() == 0 { break; }
        let s = this.t[i];
        if s.d && s.k == "" && i != 1 && !(content("friends")[s.f] != () && !s.met) { this.build(i, rooms[0]); rooms.remove(0); }
    }
    for n in 3..6 { let g = a_goo(n, 1, 1.3 + n * 0.1); g.w = 0.2 * n; this.goos.push(g); }
    this.pebbles = 130; this.gems = 8; this.food = 45; this.goal = 10; this.dropped = 0.0;
    this.talk = []; this.said = 0; this.sheet = ""; this.pick = -1; this.note = ""; this.note_time = 0.0;
    this.survey();
    this.base = 0;
    this.look = 0.05;
    this.tip = #{ start: this.time, did: 0, room: 0.0, job: -1, seen: 0.0 };
}
// What a new space had best be made into
fn want_room(i) {
    let all = this.choices(i);
    let n = this.goos.len();
    let wants = ["well", "crystal"];
    if this.beds() <= n { wants.push("beds"); }
    if this.count_of("playroom") == 0 { wants.push("playroom"); }
    if this.count_of("moss") * 4 < n { wants.push("moss"); }
    if this.count_of("garden") * 3 < n { wants.push("garden"); }
    wants += ["song", "spring", "workshop", "garden", "moss", "pantry"];
    for k in wants { if all.contains(k) && this.can_pay(k) { return k; } }
    ""
}
// A press on a space where no goo is in the way, scrolling to it first when it's out of view
fn press_space(i, aim) {
    let y = this.sy(i / 4 + 0.5);
    if y < 0.3 || y > 1.36 { this.show_space(i); return ["wait", 0.7]; }
    for part in [0.5, 0.22, 0.8, 0.36, 0.66] {
        let x = sx(i % 4 + part);
        if this.goo_at(x, y - 0.02) < 0 { return #{ act: ["press", x, y - 0.02], aim: aim, rest: 0.7 }; }
    }
    ["wait", 0.4]
}
fn next_press() {
    switch this.sheet {
        "friend" => return if this.food >= content("friends")[this.t[this.pick].f].likes { #{ act: ["spot", "feed"], aim: 1.4, rest: 1.2 } } else { ["spot", "close"] },
        "trade" => return if this.event == "trader" && this.food >= this.trade_cost() { #{ act: ["spot", "swap"], aim: 1.4 } } else { ["spot", "close"] },
        "build" => { let k = this.want_room(this.pick); return if k == "" { ["spot", "close"] } else { #{ act: ["spot", "make " + k], aim: 1.3, rest: 1.0 } }; }
        "room" => {
            let room = this.t[this.pick];
            let cost = this.better_cost(this.pick);
            if room.lv == 1 && this.pebbles >= cost[0] && this.gems >= cost[1] { return #{ act: ["spot", "better"], aim: 1.4, rest: 1.2 }; }
            return #{ act: ["spot", "close"], aim: 1.2 };
        }
        "goo" => return if this.tip.job >= 0 { #{ act: ["spot", "send"], aim: 2.0 } } else { ["spot", "close"] },
        _ => {}
    }
    if this.send >= 0 { let press = this.press_space(this.tip.job, 1.0); if this.send >= 0 && press.type_of() == "map" { this.tip.job = -1; } return press; }
    if this.time - this.tip.start > 70.0 { return "next"; }
    if this.event == "trader" && this.food >= this.trade_cost() && this.sy(-0.75) > 0.2 { return ["spot", "trader"]; }
    for i in 0..44 {
        let s = this.t[i];
        if s.d && !s.met && content("friends")[s.f] != () && this.food >= content("friends")[s.f].likes { return this.press_space(i, 0.9); }
    }
    for i in 0..44 {
        let s = this.t[i];
        if s.d && s.k == "" && i != 1 && s.f != "heart" && !(content("friends")[s.f] != () && !s.met) && this.want_room(i) != "" { return this.press_space(i, 1.0); }
    }
    let marked = 0;
    for s in this.t { if s.mark && !s.d { marked += 1; } }
    if marked < 2 { for i in 0..44 { if this.can_dig(i) && !this.t[i].mark { return this.press_space(i, 0.9); } } }
    // While they dig: a look at where air and warmth reach, a goo given a job, a room made better, and time sped up
    this.tip.did += 1;
    switch this.tip.did {
        1 => return ["spot", "air"],
        2 => return ["wait", 2.0],
        3 => return ["spot", "air"],
        4 => { for i in 0..44 { if this.t[i].k == "garden" { this.tip.job = i; } } return ["spot", "who"]; }
        5 => return ["spot", "fast"],
        6 => return ["wait", 3.0],
        7 => return ["spot", "warm"],
        8 => return ["wait", 2.0],
        9 => return ["spot", "warm"],
        10 => { for i in 0..44 { let s = this.t[i]; if s.k != "" && s.lv == 1 && this.pebbles >= this.better_cost(i)[0] && this.gems >= this.better_cost(i)[1] { return this.press_space(i, 1.0); } } return (); }
        _ => { if this.tip.did > 14 { this.tip.did = 0; } return ["wait", 1.5]; }
    }
}

/* ---- Drawing: the hill ---- */

// How dark it is outside, from 0 to 1
fn night() { let c = this.clock; if c < 0.08 { 1.0 - c / 0.08 } else if c < 0.66 { 0.0 } else if c < 0.76 { (c - 0.66) / 0.1 } else { 1.0 } }

fn draw_sky() {
    if this.look > 0.3 { return; }
    let dark = this.night();
    let now = this.season();
    let gray = this.event == "rain";
    let high = mix(mix(["#4aa6f2", "#2f96f5", "#6b8fd8", "#8fb0d8"][now], "#7f93ad", if gray { 0.6 } else { 0.0 }), "#141a4a", dark);
    let low = mix(mix(["#ffe3ee", "#d8f4ff", "#ffd9a8", "#f2f7ff"][now], "#c4ced9", if gray { 0.6 } else { 0.0 }), "#5a4a9c", dark);
    let top = this.sy(-1.5);
    for i in 0..24 { plain_rect(-1.0, top - 0.16 + i * 0.022, 3.0, 0.024, mix(high, low, min(i / 18.0, 1.0))); }
    plain_rect(-1.0, top - 2.0, 3.0, 1.85, high);
    let c = this.clock;
    if dark < 1.0 { let p = (c - 0.02) / 0.72; let y = this.sy(-0.62) - sin(p * 3.1416) * 0.12; glow(p - 0.14, y - 0.14, 0.28, 0.28, 0.14, fade("star", 0.55 * (1.0 - dark))); oval(p - 0.045, y - 0.045, 0.09, 0.09, "star"); }
    if dark > 0.0 {
        for i in 0..14 { let s = 0.004 + luck(i + 3) * 0.004; plain_oval(luck(i) * 1.6 - 0.3, this.sy(-1.4 + luck(i + 40) * 0.9), s, s, fade("light", dark * (0.6 + 0.4 * wave(1.0 + luck(i), i)))); }
        sign("moon", 0.78, this.sy(-1.05), 0.085, 0.085, fade("lamp", dark));
        if this.event == "stars" { for i in 0..3 { let p = (this.time * 0.35 + i * 0.37) % 1.0; let x = 1.1 - p * 1.3 + i * 0.2; let y = this.sy(-1.5) + p * 0.2 + i * 0.03; line(x, y, x + 0.09, y - 0.018, 0.005, fade("light", 0.8 * (1.0 - p))); } }
    }
    for i in 0..3 {
        let x = (luck(i + 7) * 1.8 + this.time * (0.004 + i * 0.002)) % 1.8 - 0.4;
        let y = this.sy(-1.12 + i * 0.16);
        let color = fade(mix("light", "#57609c", dark), 0.75);
        rect(x, y + 0.018, 0.19, 0.04, 0.02, color); oval(x + 0.03, y - 0.012, 0.075, 0.066, color); oval(x + 0.085, y, 0.068, 0.052, color);
    }
    this.draw_tree(0.045, -0.44, 0.2, 3);
    this.draw_tree(0.945, -0.44, 0.17, 5);
    this.draw_tree(0.7, -0.55, 0.13, 8);
    // (For a view wider than the hill)
    for x in [-0.55, -0.24, 1.27, 1.6] { this.draw_tree(x, -0.44, 0.16 + luck((x * 10.0).to_int()) * 0.06, (x * 10.0).to_int() + 20); }
}
fn draw_tree(x, y, tall, n) {
    let now = this.season();
    let foot = this.sy(y) + 0.02;
    let sway = wave(0.7, n) * 0.004;
    let color = mix(["#8fd15a", "#3f9f4a", "#f08a3a", "#e8f2ff"][now], "#2a2f66", this.night() * 0.6);
    tube([[x, foot], [x + sway, foot - tall * 0.6]], tall * 0.1, "wood");
    line(x, foot - tall * 0.35, x + tall * 0.16, foot - tall * 0.56, tall * 0.05, "wood");
    let s = tall * if now == 3 { 0.34 } else { 0.5 };
    oval(x - s * 0.95 + sway, foot - tall * 0.78, s, s * 0.9, color); oval(x + sway, foot - tall * 0.8, s, s * 0.9, color); oval(x - s * 0.5 + sway * 1.5, foot - tall * 1.02, s * 1.05, s, color);
    if now == 0 { for i in 0..5 { plain_oval(x + (luck(i + n) - 0.5) * tall * 0.7, foot - tall * (0.55 + luck(i * 3 + n) * 0.4), 0.012, 0.012, "berry2"); } }
}

fn draw_outside() {
    if this.look > 0.35 { return; }
    // The door to the ladder, with a lantern over it
    let x = sx(1.25);
    let y = this.sy(-0.5) + 0.004;
    rect(x - 0.062, y - 0.082, 0.124, 0.1, 0.045, "wood"); rect(x - 0.046, y - 0.066, 0.092, 0.09, 0.04, "dark");
    rect(x - 0.08, y - 0.1, 0.16, 0.026, 0.013, "wood2");
    glow(x + 0.02, y - 0.1, 0.12, 0.12, 0.06, fade("lamp", 0.3 + 0.4 * this.night())); line(x + 0.076, y - 0.09, x + 0.076, y - 0.066, 0.005, "wood"); oval(x + 0.062, y - 0.068, 0.028, 0.032, "lamp");
    // Berry bushes, where somebody without another job gathers food
    for i in 0..3 {
        let bx = sx(2.45 + i * 0.42);
        let by = this.sy(-0.32) + 0.014;
        let color = mix(["leaf", "leaf2", "#b8863a", "#dfeaf5"][this.season()], "#2a2f66", this.night() * 0.5);
        oval(bx - 0.045, by - 0.05, 0.06, 0.056, color); oval(bx - 0.01, by - 0.058, 0.06, 0.064, color);
        if this.season() < 3 { for k in 0..4 { oval(bx - 0.032 + k * 0.018, by - 0.03 - (k % 2) * 0.016, 0.012, 0.012, "berry"); } }
    }
    if this.event == "trader" { draw_beetle(0.84, this.sy(-0.36) + 0.01, 0.13); }
    if this.event == "rain" || this.season() == 3 {
        let snow = this.season() == 3;
        for i in 0..22 {
            let p = (this.time * (if snow { 0.12 } else { 0.8 }) + luck(i)) % 1.0;
            let fx = luck(i + 50) * 1.3 - 0.15 + if snow { wave(0.8, i) * 0.02 } else { 0.0 };
            let fy = this.sy(-1.5) + p * 0.3;
            if snow { plain_oval(fx, fy, 0.009, 0.009, fade("light", 0.9)); } else { line(fx, fy, fx - 0.004, fy + 0.02, 0.003, fade("cold", 0.8)); }
        }
    }
}

fn draw_ground(part) {
    let lamps = [];
    let low = (this.look * 42.0 - 12.0) / 8.0;
    for i in 0..44 { if lamps.len() < 8 && this.t[i].d && i / 4 > low - 0.5 && i / 4 < low + 8.0 && (this.t[i].k != "" || this.t[i].f == "heart") { lamps.push([sx(i % 4 + 0.5), this.sy(i / 4 + 0.35), 0.24]); } }
    if lamps.len() < 8 { lamps.push([sx(1.5), this.sy(0.2), 0.34]); }
    let now = this.season();
    let warm = this.awake;
    this.ground.earth(#{ x: 0.0, y: 0.0 - this.look, size: sq(), part: part, soil: "#8a5a3c", top: ["#86d048", "#5fb53c", "#d9a43a", "#eaf4ff"][now], stone: "steel", wall: "#5a3a34", grows: "grass", dark: 0.36, light: "lamp", lamps: lamps,
        layers: [[11, "#94603d", "#5f3f35", "#7dbb4a"], [36, "#2f7083", "#1f4658", "#5fd8c0"], [60, "#6b5690", "#3e3264", "#c79bf0"], [84, if warm { "#b0503a" } else { "#6b3344" }, if warm { "#7a3030" } else { "#3f2030" }, if warm { "#ffb347" } else { "#b06a6a" }]] });
}

/* ---- Drawing: rooms ---- */

// A ladder of rope between a space and the one below it
fn draw_ladder(x, y1, y2) { picture("ladder", x - 0.022, y1, 0.044, y2 - y1, "light", 0); }

// What stands in a room, on a floor whose left end is x, y. `s` is how wide the room is, so the same drawing does for its
// card. Whatever keeps still is one of the game's pictures, which costs a script much less than its shapes one by one.
fn draw_inside(k, x, y, s, lv, busy, n) {
    if k == "moss" { for i in 0..3 + lv { let mx = x + s * (0.14 + i * 0.78 / (2 + lv)); let end = y - s * (0.47 - luck(n + i * 3) * 0.16); let sway = wave(0.8, i + n) * s * 0.015; line(mx, y - s * 0.6, mx + sway, end, s * 0.03, "leaf2"); oval(mx - s * 0.035 + sway, end - s * 0.02, s * 0.07, s * 0.07, "airy"); } }
    if k == "spring" { glow(x + s * 0.12, y - s * 0.52, s * 0.95, s * 0.6, s * 0.2, fade("warm", 0.5)); }
    if k == "crystal" { glow(x + s * 0.25, y - s * 0.5, s * 0.75, s * 0.55, s * 0.2, fade("crystal", 0.4)); }
    picture("in " + k, x, y - s, s, s, "light", 0);
    switch k {
        "garden" => {
            let plant = if lv > 1 { "plant 2" } else { "plant" };
            for i in 0..3 { picture(plant, x + s * (i * 0.2 - 0.08), y - s * 0.62, s, s, "light", wave(1.2, n + i) * 4.0); }
            glow(x + s * 0.4, y - s * 0.56, s * 0.44, s * 0.3, s * 0.12, fade("lamp", 0.45));
        }
        "moss" => { let p = (wave(0.35, n) + 1.0) / 2.0; plain_oval(x + s * 0.5, y - s * (0.26 + p * 0.24), s * 0.035, s * 0.035, fade("light", 0.75 - p * 0.4)); plain_oval(x + s * 0.72, y - s * (0.5 - p * 0.22), s * 0.03, s * 0.03, fade("light", 0.4 + p * 0.3)); }
        "spring" => { for i in 0..2 + lv { let p = (wave(0.5, i * 1.7 + n) + 1.0) / 2.0; let z = s * (0.05 + p * 0.06); oval(x + s * (0.45 + i * 0.12) - z / 2.0, y - s * (0.2 + p * 0.25), z, z, fade("light", 0.75 * (1.0 - p * 0.7))); } }
        "workshop" => { picture("hammer", x + s * 0.315, y - s * 0.75, s, s, "light", if busy { wave(5.0, n) * 35.0 } else { -20.0 }); picture("wheel", x - s * 0.055, y - s * 0.975, s, s, "light", if busy { this.time * 60.0 % 360.0 } else { 0.0 }); }
        "playroom" => { let b = if busy { abs(wave(3.4, n)) } else { 0.0 }; oval(x + s * 0.74, y - s * (0.16 + b * 0.24), s * 0.16, s * 0.16, "berry"); plain_rect(x + s * 0.745, y - s * (0.092 + b * 0.24), s * 0.15, s * 0.02, "light"); }
        "song" => if busy { for i in 0..3 { let p = (wave(0.6, i * 2.1) + 1.0) / 2.0; picture("note", x + s * (i * 0.22 - 0.07), y - s * (0.86 + p * 0.2), s, s, "light", 0); } },
        _ => {}
    }
    // A star in the roof for each time it was made better
    for i in 1..lv { sign("star", x + s * (0.98 - i * 0.12), y - s * 0.6, s * 0.1, s * 0.1, "star"); }
}

fn draw_spaces(first, last) {
    for i in first..last {
        let s = this.t[i];
        if !s.d { continue; }
        let x = sx(i % 4);
        let y = this.sy(i / 4 + 0.75);
        let w = 10.0 / 42.0;
        if s.k != "" {
            // (The back wall goes on behind the soil's edge, so the room is as round as its cave)
            picture("shell", x, y - w, w, w, fade(content(s.k).wall, 0.72), 0);
            glow(x + w * 0.14, y - 0.165, w * 0.72, 0.15, 0.06, fade("lamp", 0.24));
        }
        this.draw_found(i, x, y, w);
        if s.k != "" { this.draw_inside(s.k, x, y, w, s.lv, this.on_it(i, -1) > 0 || s.k == "playroom", i); }
    }
    if first == 0 { let x = sx(1.25); draw_ladder(x, this.sy(-0.42), this.sy(0.75)); }
    for i in first..last { if this.t[i].lad && this.t[i].d || (this.t[i].lad && this.t[i].p > 0.3) { let x = sx(i % 4 + 0.25); draw_ladder(x, this.sy(i / 4 + 0.6), this.sy(i / 4 + 1.0 + if i < 40 && this.t[i + 4].p > 0.2 { 0.75 } else { 0.0 })); } }
}

// What was hidden in a space, and is there to see now
fn draw_found(i, x, y, w) {
    let s = this.t[i];
    switch s.f {
        "crystal" => { if s.k == "" { glow(x + 0.05, y - 0.13, 0.17, 0.14, 0.06, fade("crystal", 0.4)); for n in 0..4 { let h = 0.035 + luck(n * 3 + i) * 0.05; sign("gem", x + 0.08 + n * 0.035, y - h, h * 0.55, h, if n % 2 == 0 { "crystal" } else { "crystal2" }); } } }
        "ruin" => {
            picture("ruin", x, y - w, w, w, "light", 0);
            if s.k == "" { picture("ruin sign", x, y - w, w, w, "light", 0); }
        }
        "nest" => { if s.k == "" { oval(x + w * 0.45, y - 0.022, 0.08, 0.026, "wood2"); for n in 0..3 { oval(x + w * 0.5 + n * 0.018, y - 0.034, 0.02, 0.017, "pebble"); } } }
        "basket" => { if s.k == "" { for n in 0..3 { let h = 0.03 + n % 2 * 0.018; let px = x + w * (0.45 + n * 0.17); rect(px + 0.009, y - h, 0.012, h, 0.004, "light"); oval(px - 0.004, y - h - 0.014, 0.038, 0.026, "mush"); } } }
        "heart" => this.draw_heart(x, y, w),
        "snail" | "glow" | "mole" | "newt" => { let met = s.met; draw_friend(s.f, x + w * (if s.k == "" { 0.62 } else { 0.5 }) + if met { wave(0.25, i) * 0.03 } else { 0.0 }, y + 0.002, if s.k == "" { 0.105 } else { 0.07 }, !met); }
        _ => {}
    }
    if s.wet {
        let deep = if s.f == "seep" { 0.034 } else { 0.02 };
        plain_rect(x + 0.002, y - deep, w - 0.004, deep + 0.008, fade("water", 0.62)); plain_rect(x + 0.002, y - deep, w - 0.004, 0.0035, fade("light", 0.75));
        for n in 0..3 { let p = (this.time * 0.6 + n * 0.33) % 1.0; if s.f == "seep" { plain_oval(x + w * (0.5 + n * 0.15), y - 0.14 + p * 0.105, 0.007, 0.01, fade("water", 0.9)); } else { plain_rect(x + w * (0.3 + n * 0.2) + wave(0.5, n + i) * 0.01, y - deep + 0.008, 0.03, 0.002, fade("light", 0.5)); } }
    }
}

// The Heart of the Hill: huge, and asleep until it's sung to
fn draw_heart(x, y, w) {
    let part = if this.awake { 1.0 } else { limit(this.songs / 100.0, 0.0, 1.0) };
    let beat = 1.0 + max(wave(if this.awake { 2.6 } else { 0.9 }, 0), 0.0) * 0.05;
    let color = mix("#7a5566", "ember", part);
    glow(x - 0.05, y - 0.22, w + 0.1, 0.28, 0.1, fade("ember", 0.15 + part * 0.55));
    let z = 0.128 * beat;
    sign("heart", x + w / 2.0 - z / 2.0, y - 0.005 - z, z, z, color);
    goo(#{ name: "heart", x: x + w / 2.0 - 0.045, y: y - 0.105, size: 0.09, color: color, mood: if this.awake { "joy" } else if part > 0.6 { "sleepy" } else { "asleep" }, body: false, loose: 0.0 });
}

// The four who live below, each in a box `s` wide that stands on y
fn draw_friend(f, x, y, s, shy) {
    let face = #{ name: "friend " + f, body: false, loose: 0.0, mood: if shy { "worried" } else { "happy" } };
    switch f {
        "snail" => { tube([[x - s * 0.45, y - s * 0.09], [x + s * 0.4, y - s * 0.09]], s * 0.18, "#f2c69a"); tube([[x + s * 0.32, y - s * 0.12], [x + s * 0.4, y - s * 0.45]], s * 0.2, "#f2c69a"); oval(x - s * 0.36, y - s * 0.66, s * 0.62, s * 0.6, "#c9714f"); ring(x - s * 0.24, y - s * 0.54, s * 0.38, s * 0.36, s * 0.05, "#8a4432"); oval(x - s * 0.12, y - s * 0.42, s * 0.14, s * 0.13, "#8a4432"); face.x = x + s * 0.18; face.y = y - s * 0.68; face.size = s * 0.42; oval(x + s * 0.2, y - s * 0.66, s * 0.38, s * 0.36, "#f2c69a"); }
        "glow" => { glow(x - s * 1.1, y - s * 1.0, s * 2.2, s * 1.3, s * 0.5, fade("lamp", 0.5)); tube([[x - s * 0.5, y - s * 0.14], [x - s * 0.2, y - s * (0.3 + wave(1.5, 1) * 0.05)], [x + s * 0.1, y - s * 0.16], [x + s * 0.34, y - s * 0.36]], s * 0.26, "#b8f060", "#ffe36a"); oval(x + s * 0.12, y - s * 0.72, s * 0.46, s * 0.46, "#ffe36a"); face.x = x + s * 0.12; face.y = y - s * 0.74; face.size = s * 0.46; }
        "mole" => { oval(x - s * 0.42, y - s * 0.72, s * 0.84, s * 0.74, "#6b5a78"); oval(x - s * 0.54, y - s * 0.22, s * 0.26, s * 0.18, "#e8a0a8"); oval(x + s * 0.28, y - s * 0.22, s * 0.26, s * 0.18, "#e8a0a8"); face.x = x - s * 0.3; face.y = y - s * 0.74; face.size = s * 0.6; oval(x - s * 0.08, y - s * 0.4, s * 0.17, s * 0.13, "#ff8aa0"); }
        _ => { glow(x - s, y - s * 0.9, s * 2.0, s * 1.1, s * 0.4, fade("ember", 0.4)); tube([[x - s * 0.62, y - s * 0.3], [x - s * 0.4, y - s * 0.12], [x + s * 0.2, y - s * 0.16]], s * 0.2, "star", "ember"); for n in 0..2 { line(x - s * (0.2 - n * 0.35), y - s * 0.12, x - s * (0.26 - n * 0.35), y, s * 0.07, "ember"); } oval(x + s * 0.06, y - s * 0.58, s * 0.5, s * 0.46, "ember"); face.x = x + s * 0.08; face.y = y - s * 0.6; face.size = s * 0.46; }
    }
    goo(face);
}
fn draw_beetle(x, y, s) {
    for n in 0..3 { line(x - s * (0.25 - n * 0.22), y - s * 0.15, x - s * (0.32 - n * 0.24), y, s * 0.05, "ink"); }
    oval(x - s * 0.42, y - s * 0.6, s * 0.72, s * 0.52, "#3f8f86"); line(x - s * 0.06, y - s * 0.59, x - s * 0.06, y - s * 0.1, s * 0.02, "ink");
    oval(x - s * 0.36, y - s * 0.95, s * 0.46, s * 0.42, "#b08a5a"); for n in 0..3 { sign("gem", x - s * (0.3 - n * 0.12), y - s * 1.08, s * 0.13, s * 0.2, if n == 1 { "crystal2" } else { "crystal" }); }
    oval(x + s * 0.14, y - s * 0.52, s * 0.38, s * 0.38, "#57b3a6"); goo(#{ name: "beetle", x: x + s * 0.14, y: y - s * 0.54, size: s * 0.38, color: "#57b3a6", body: false, loose: 0.0 });
}

/* ---- Drawing: the goos ---- */

// What each one wears, so nobody is told apart by color alone. The top of its head is at x, y, and `s` is its size.
fn draw_dress(what, x, y, s) { picture("wear " + what, x - s * 0.5, y - s * 0.3, s, s, "light", 0); }
fn draw_one(id, x, y, s, mood, look, name) {
    let who = content("goos")[id];
    let it = #{ name: name, x: x - s / 2.0, y: y - s, size: s, color: who.color, mood: mood, clear: 0.45 };
    if look != 0 { it.look_x = look; }
    if id % 4 == 3 { it.eyes = "slits"; }
    goo(it);
    let up = if who.dress == "glasses" || who.dress == "monocle" { 0.0 } else { wave(1.6, id) * s * 0.012 };
    draw_dress(who.dress, x, y - s * 0.97 + up, s);
}
fn mood_of(g) {
    if g.z { return "asleep"; }
    if g.bad == "food" || g.bad == "air" { return "dizzy"; }
    if g.bad != "" { return "worried"; }
    if g.like < 0 { return "sad"; }
    if g.does == "play" || g.m > 82.0 { return "joy"; }
    if g.e < 25.0 { return "sleepy"; }
    if g.m < 40.0 { "sad" } else { "happy" }
}
fn draw_goos(low, high) {
    let held = if this.hand == () { -1 } else { this.hand[0] };
    for n in 0..this.goos.len() {
        let g = this.goos[n];
        if n == held || g.y < low - 1.0 || g.y > high + 1.0 { continue; }
        let x = sx(g.x);
        let y = this.sy(g.y) + 0.004;
        let s = 0.079;
        let still = g.way.len() == 0;
        if still && g.does == "work" && !g.z {
            // It bobs along with its work
            y -= abs(wave(5.0, g.id)) * 0.007;
            if g.to < 44 && !this.t[g.to].d { let d = if this.t[g.to].from > 0 { 1.0 } else { -1.0 }; let a = wave(9.0, g.id) * 0.02; line(x + d * 0.02, y - 0.02, x + d * 0.05, y - 0.045 + a, 0.008, "wood2"); sign("moon", x + d * 0.05 - 0.018, y - 0.066 + a, 0.036, 0.036, "steel", if d > 0.0 { 130 } else { -40 }); }
        }
        if still && g.z && g.at < 44 && this.t[g.at].k == "beds" { y -= 0.022; }
        draw_one(g.id, x, y, s, mood_of(g), if still && g.does == "work" && g.to < 44 && !this.t[g.to].d { this.t[g.to].from } else { 0 }, "c" + g.id);
        if g.z { for k in 0..2 { let p = (this.time * 0.4 + k * 0.5 + g.id * 0.13) % 1.0; text("z", x + 0.035 + p * 0.02, y - 0.085 - p * 0.045, 0.026 + p * 0.016, fade("light", 1.0 - p)); } }
        // Why it's unhappy
        if g.bad != "" { rect(x - 0.026, y - 0.158, 0.052, 0.052, 0.026, "light"); draw_need(g.bad, x, y - 0.132, 0.04); }
    }
}
// A small picture of what's missing
fn draw_need(what, x, y, s) {
    switch what {
        "food" => { oval(x - s * 0.36, y - s * 0.3, s * 0.72, s * 0.72, "berry"); sign("leaf", x - s * 0.05, y - s * 0.55, s * 0.4, s * 0.4, "leaf"); }
        "air" => { for r in 0..3 { line(x - s * 0.36, y - s * 0.26 + r * s * 0.26, x + s * (0.38 - r * 0.16), y - s * 0.26 + r * s * 0.26, s * 0.12, "#3fbf92"); } }
        "warm" => { sign("drop", x - s * 0.36, y - s * 0.52, s * 0.72, s * 0.98, "ember"); sign("drop", x - s * 0.17, y - s * 0.08, s * 0.34, s * 0.48, "star"); }
        _ => { for k in 0..3 { let a = k * 1.0472; line(x - cos(a) * s * 0.42, y - sin(a) * s * 0.42, x + cos(a) * s * 0.42, y + sin(a) * s * 0.42, s * 0.12, "#4d8fd8"); } }
    }
}

/* ---- Drawing: over the hill ---- */

fn draw_marks(low, high) {
    let show = this.show;
    let mine = this.hand != () || this.send >= 0;
    for i in max(low * 4, 0)..min(high * 4 + 4, 44) {
        let s = this.t[i];
        let x = sx(i % 4);
        let y = this.sy(i / 4);
        let w = 10.0 / 42.0;
        if s.d {
            // Where air or warmth reaches: a tint, a number, and a sign
            if show != "" {
                let n = if show == "air" { this.air[i] } else { this.warm[i] };
                let least = if show == "air" { 1 } else { 2 };
                let good = n >= least;
                rect(x + 0.006, y + 0.004, w - 0.012, 0.142, 0.02, fade(if show == "air" { if good { "airy" } else { "#8a5fb0" } } else if good { "warm" } else { "cold" }, if good { 0.2 + min(n, 5) * 0.075 } else { 0.55 }));
                rect(x + w / 2.0 - 0.058, y + 0.036, 0.116, 0.066, 0.033, "shade");
                draw_need(if show == "air" { "air" } else if good { "warm" } else { "cold" }, x + w / 2.0 - 0.028, y + 0.069, 0.04);
                text(n + if good { "" } else { "!" }, x + w / 2.0 + 0.022, y + 0.07, 0.05, "light");
            } else if s.k != "" && content(s.k).job != () && (this.warm[i] < 2 || this.air[i] < 1) && this.on_it(i, -1) == 0 {
                rect(x + w - 0.062, y + 0.008, 0.052, 0.052, 0.026, "light"); draw_need(if this.air[i] < 1 { "air" } else { "cold" }, x + w - 0.036, y + 0.034, 0.038);
            }
            continue;
        }
        // Something hidden sparkles once there's a space beside it
        if s.f != "" && this.can_dig(i) { for k in 0..3 { let on = wave(1.3, i + k * 2); if on > 0.0 { let z = 0.018 + on * 0.018; sign("star", x + w * (0.3 + k * 0.2) - z / 2.0, y + 0.05 + (k % 2) * 0.05 - z / 2.0, z, z, "lamp"); } } }
        if s.mark {
            frame(x + 0.014, y + 0.006, w - 0.028, 0.136, 0.03, 0.007, "star");
            if s.p <= 0.0 { let z = 0.05 + wave(2.0, i) * 0.003; line(x + w / 2.0 - z * 0.45, y + 0.074 + z * 0.5, x + w / 2.0 + z * 0.3, y + 0.074 - z * 0.3, 0.011, "wood2"); sign("moon", x + w / 2.0 - z * 0.2, y + 0.074 - z * 0.95, z * 1.1, z * 1.1, "steel", 135); }
            else { bar(s.p, x + 0.05, y + 0.12, w - 0.1, 0.018, "star"); }
        } else if this.dug == 0 && this.can_dig(i) && !this.talking() { let z = 0.9 + wave(3.0, 0) * 0.1; frame(x + 0.02, y + 0.012, w - 0.04, 0.126, 0.03, 0.007, fade("light", 0.55 + wave(3.0, 0) * 0.35)); plain_sign("arrow", x + w / 2.0 - 0.024 * z, y + 0.074 - 0.024 * z, 0.048 * z, 0.048 * z, "light", if i == 0 { 180 } else if i == 2 { 0 } else { 90 }); }
    }
    this.draw_locked();
    // Drops of warmth and motes of air on their way from where they come from
    if show != "" {
        for i in max(low * 4, 0)..min(high * 4 + 4, 44) {
            if this.t[i].k != (if show == "air" { "moss" } else { "spring" }) { continue; }
            for k in 0..4 { let p = (this.time * 0.35 + k * 0.25) % 1.0; let a = k * 1.57 + 0.6; let to = if show == "air" { let near = this.near[i]; if near.len() == 0 { [0.0, 0.0] } else { let j = near[k % near.len()]; if j == 44 { [0.0, -0.19] } else { [(j % 4 - i % 4) * 0.238, (j / 4 - i / 4) * 0.19] } } } else { [cos(a) * 0.26, sin(a) * 0.2] }; plain_oval(sx(i % 4 + 0.5) + to[0] * p - 0.008, this.sy(i / 4 + 0.36) + to[1] * p - 0.008, 0.016, 0.016, fade("light", 1.0 - p)); }
        }
    }
    if this.keys && this.sheet == "" { if this.cur == 44 { frame(0.3, this.sy(-0.95), 0.66, 0.15, 0.03, 0.009, "light"); } else { frame(sx(this.cur % 4) + 0.004, this.sy(this.cur / 4) - 0.004, 0.23, 0.156, 0.03, 0.009, "light"); } }
    else if this.sheet == "build" || this.sheet == "room" || this.sheet == "friend" { frame(sx(this.pick % 4) + 0.004, this.sy(this.pick / 4) - 0.004, 0.23, 0.156, 0.03, 0.009, "star"); }
}

fn draw_locked() {
    // Whatever can't be dug yet lies in the dark
    let next = (this.stage + 1) * 3;
    if next < 11 {
        let y = this.sy(next - 0.08);
        if y < 1.5 {
            for k in 0..4 { plain_rect(-1.0, y + k * 0.02, 3.0, if k == 3 { 2.0 } else { 0.021 }, fade("dark", 0.2 + k * 0.17)); }
            let ty = y + 0.17;
            if ty > 1.36 || this.sheet != "" { return; }
            rect(0.12, ty - 0.055, 0.76, 0.15, 0.05, "shade");
            text(content("depths")[this.stage + 1], 0.5, ty, 0.052, "lamp");
            text("Opens when you reach your goals here", 0.5, ty + 0.053, 0.034, "light");
        }
    }
}

fn draw_hand() {
    if this.hand == () { return; }
    let at = [this.hand[1], this.hand[2]];
    let n = this.hand[0];
    let i = this.space_at(at[0], at[1]);
    let on = this.drop_says(n, i);
    if i == 44 { frame(0.3, this.sy(-0.95), 0.66, 0.15, 0.03, 0.009, "star"); } else { frame(sx(i % 4) + 0.004, this.sy(i / 4) - 0.004, 0.23, 0.156, 0.03, 0.009, if on.fine { "star" } else { "bad" }); }
    draw_one(this.goos[n].id, at[0], at[1] - 0.02, 0.12, if on.fine { ["sad", "happy", "joy"][on.like + 1] } else { "worried" }, 0, "c" + this.goos[n].id);
    let says = on.says + if on.fine { [", oh dear", "", ", hooray!"][on.like + 1] } else { "" };
    let w = says.len() * 0.0225 + 0.07;
    let x = limit(at[0] - w / 2.0, 0.02, 0.98 - w);
    let y = max(at[1] - 0.27, 0.22);
    rect(x, y, w, 0.074, 0.037, if on.fine { "good" } else { "bad" });
    text(says, x + w / 2.0, y + 0.039, 0.041, "light");
}

/* ---- Drawing: counters, buttons, and sheets ---- */

fn draw_top() {
    let w = 0.232;
    let low = this.food < this.goos.len() * 1.0;
    let all = [[short(this.food) + "/" + this.most_food(), "food"], [short(this.pebbles), "pebble"], [short(this.gems), "gem"], [this.cheer() + "%", "cheer"]];
    for n in 0..4 {
        let x = 0.015 + n * 0.2445;
        rect(x, 0.016, w + 0.004, 0.082, 0.04, if n == 0 && low { mix("bad", "dark", 0.2 + wave(4.0, 0) * 0.15) } else { "shade" });
        switch n {
            0 => draw_need("food", x + 0.043, 0.059, 0.052),
            1 => { oval(x + 0.017, 0.048, 0.034, 0.028, "pebble"); oval(x + 0.036, 0.036, 0.032, 0.026, "pebble"); oval(x + 0.04, 0.055, 0.03, 0.024, "#8f89a3"); }
            2 => { sign("gem", x + 0.02, 0.03, 0.046, 0.054, "crystal"); }
            _ => { let c = this.cheer(); goo(#{ name: "cheer", x: x + 0.013, y: 0.028, size: 0.056, color: "star", mood: if c > 72 { "joy" } else if c > 48 { "happy" } else { "sad" }, loose: 0.0 }); }
        }
        text(all[n][0], x + 0.075 + (w - 0.09) / 2.0, 0.059, fits(all[n][0], w - 0.095, 0.046), "light");
    }
    // What to do next, and the time of the year
    let goal = this.goal_now();
    let at = min(max(this.goal_at(goal), 0), goal.n);
    rect(0.015, 0.108, 0.745, 0.082, 0.036, "shade");
    let many = goal.n > 1;
    sign(if this.goal >= content("goals").len() { "heart" } else { "star" }, 0.03, 0.124, 0.05, 0.05, "star");
    text_left(goal.says, 0.092, if many { 0.138 } else { 0.151 }, fits(goal.says, if many { 0.65 } else { 0.66 }, 0.038), "light");
    if many { bar(at * 1.0 / goal.n, 0.092, 0.161, 0.52, 0.018, "star"); text_right(at + "/" + goal.n, 0.742, 0.17, 0.031, "star"); }
    rect(0.77, 0.108, 0.217, 0.082, 0.036, "shade");
    let now = this.season();
    let left = setting("season_days") - (this.day - 1) % setting("season_days");
    switch now { 0 => { sign("flower", 0.783, 0.124, 0.05, 0.05, "berry2"); oval(0.8, 0.141, 0.016, 0.016, "star"); } 1 => sign("sun", 0.781, 0.122, 0.054, 0.054, "star"), 2 => sign("leaf", 0.783, 0.124, 0.05, 0.05, "warm"), _ => draw_need("cold", 0.808, 0.149, 0.05) }
    text(this.season_name(), 0.911, 0.137, fits(this.season_name(), 0.112, 0.035), "light");
    text(left + (if left == 1 { " day" } else { " days" }), 0.908, 0.17, 0.028, fade("light", 0.75));
}

fn draw_bar() {
    for b in this.bar_spots() {
        let on = this.show == b.id || (b.id == "fast" && this.fast);
        rect(b.x, b.y, b.w, b.h, 0.036, if on { "star" } else { "tile" });
        let ink = if on { "ink" } else { "light" };
        let x = b.x + b.w / 2.0;
        let y = b.y + 0.04;
        let words = "";
        switch b.id {
            "air" => { draw_need("air", x, y, 0.05); words = "Air"; }
            "warm" => { draw_need("warm", x, y, 0.05); words = "Warm"; }
            "who" => { let id = this.goos[(this.pick_goo + 1) % this.goos.len()].id; draw_one(id, x, y + 0.026, 0.056, "happy", 0, "next"); words = "Goos"; }
            "home top" => { plain_sign("arrow", x - 0.024, y - 0.026, 0.048, 0.048, ink, if this.look > 0.35 { -90 } else { 90 }); words = if this.look > 0.35 { "Up" } else { "Down" }; }
            _ => { for k in 0..2 { plain_sign("arrow", x - 0.036 + k * 0.03, y - 0.022, 0.04, 0.044, ink); } words = "Fast"; }
        }
        text(words, x, b.y + 0.086, 0.031, ink);
    }
}

fn panel(y) {
    rect(-1.0, y, 3.0, 1.2, 0.05, "#2f2454"); plain_rect(-1.0, y + 0.012, 3.0, 0.004, fade("light", 0.22));
    rect(0.87, y + 0.018, 0.105, 0.085, 0.034, "tile2"); plain_sign("cross", 0.9, y + 0.038, 0.045, 0.045, "light");
}
fn draw_price(pebbles, gems, x, y, size, on) {
    let words = "" + pebbles;
    let w = size * (0.95 + words.len() * 0.56) + if gems > 0 { size * (1.1 + ("" + gems).len() * 0.56) } else { 0.0 };
    let at = x - w / 2.0;
    oval(at, y - size * 0.4, size * 0.85, size * 0.72, "pebble");
    text_left(words, at + size * 0.98, y + 0.001, size, if on { "light" } else { "berry2" });
    if gems > 0 { let gx = at + size * (1.15 + words.len() * 0.56); sign("gem", gx, y - size * 0.48, size * 0.72, size * 0.9, "crystal"); text_left("" + gems, gx + size * 0.85, y + 0.001, size, if on { "light" } else { "berry2" }); }
}
// How the air and warmth are here, in signs, numbers, and words
fn draw_here(i, y) {
    let air = this.air[i];
    let warm = this.warm[i];
    let words = [["Air ", air, air >= 1, "air"], [if warm < 2 { "Cold " } else { "Warmth " }, warm, warm >= 2, if warm < 2 { "cold" } else { "warm" }]];
    for n in 0..2 { let x = 0.4 + n * 0.225; rect(x, y, 0.215, 0.066, 0.033, if words[n][2] { "tile" } else { "bad" }); draw_need(words[n][3], x + 0.036, y + 0.033, 0.036); text(words[n][0] + words[n][1], x + 0.134, y + 0.035, fits(words[n][0] + words[n][1], 0.15, 0.035), "light"); }
}

fn draw_sheet() {
    if this.sheet == "" { return; }
    let y = this.sheet_top();
    panel(y);
    let i = this.pick;
    switch this.sheet {
        "build" => {
            text_left("Make a room", 0.035, y + 0.062, 0.05, "lamp");
            this.draw_here(i, y + 0.028);
            for s in this.sheet_spots() {
                if s.id == "close" { continue; }
                let k = s.id.sub_string(5);
                let on = this.can_pay(k);
                let about = content(k);
                let hot = this.goal_now().k == k;
                if hot { rect(s.x - 0.006, s.y - 0.006, s.w + 0.012, s.h + 0.012, 0.034, "star"); }
                rect(s.x, s.y, s.w, s.h, 0.028, if on { "tile2" } else { "tile" });
                rect(s.x + 0.008, s.y + 0.008, s.w - 0.016, 0.092, 0.02, about.wall);
                this.draw_inside(k, s.x + 0.012, s.y + 0.097, s.w * 0.8, 1, false, 1);
                text(about.short, s.x + s.w / 2.0, s.y + 0.123, fits(about.short, s.w - 0.032, 0.036), "light");
                text(about.does, s.x + s.w / 2.0, s.y + 0.155, 0.029, "lamp");
                draw_price(this.cost_now(k), about.gems ?? 0, s.x + s.w / 2.0, s.y + 0.193, 0.036, on);
            }
        }
        "room" => {
            let s = this.t[i];
            let about = content(s.k);
            text_left(about.name, 0.035, y + 0.062, fits(about.name, 0.34, 0.05), "lamp");
            this.draw_here(i, y + 0.028);
            rect(0.05, y + 0.125, 0.33, 0.2, 0.03, about.wall); this.draw_inside(s.k, 0.055, y + 0.312, 0.3, s.lv, true, 1);
            for n in 0..3 { sign("star", 0.41 + n * 0.055, y + 0.122, 0.05, 0.05, if n < s.lv { "star" } else { fade("light", 0.2) }); }
            text_box(about.about, 0.4, y + 0.175, 0.56, 0.125, 0.039, "light");
            // Who works here, or what this room is short of
            let names = [];
            for g in this.goos { if g.post == i || (g.to == i && g.does == "work") { names.push(g.id); } }
            let says = if s.k == "garden" && this.warm[i] < 2 { "Too cold to grow well" } else if s.k == "garden" && this.has_water(i) { "Well watered: grows faster" } else if s.k == "moss" { "Air for " + counted((2 + s.lv * 2), "goo") + ". You have air for " + this.breath + ", and " + counted(this.goos.len(), "goo") } else if s.k == "beds" { counted((2 + s.lv * 2), "bed") + " here. " + counted(this.beds(), "bed") + " for " + counted(this.goos.len(), "goo") } else if s.k == "spring" { "Warms up to " + counted((1 + s.lv), "space") + " away. Close by is best" } else if s.k == "well" { "Waters gardens up to " + counted((1 + s.lv), "space") + " away" } else if s.k == "pantry" { "The colony can hold " + this.most_food() + " food" } else if s.k == "playroom" { "Room for " + (1 + s.lv * 2) + " to play at a time" } else if about.job != () && names.len() == 0 { "Nobody works here right now. Drag a goo here" } else { "" };
            for n in 0..names.len() { draw_one(names[n], 0.09 + n * 0.09, y + 0.408, 0.066, "happy", 0, "at work " + names[n]); }
            if names.len() > 0 && says == "" { says = content("goos")[names[0]].name + (if names.len() > 1 { " and " + content("goos")[names[1]].name + " work here" } else { " works here" }); }
            if says != "" { let left = 0.06 + min(names.len(), 3) * 0.09; text_left(says, left, y + 0.378, fits(says, 0.95 - left, 0.037), "lamp"); }
            for b in this.sheet_spots() {
                if b.id == "better" { let cost = this.better_cost(i); let on = this.pebbles >= cost[0] && this.gems >= cost[1]; rect(b.x, b.y, b.w, b.h, 0.045, if on { "good" } else { "off" }); text("Make better", b.x + 0.175, b.y + b.h / 2.0 + 0.002, 0.045, "light"); draw_price(cost[0], cost[1], b.x + 0.445, b.y + b.h / 2.0, 0.045, true); }
                if b.id == "clear" { draw_button(b, "Clear", "tile2", true); }
            }
        }
        "goo" => this.draw_goo_sheet(y),
        "friend" => {
            let f = this.t[i].f;
            let about = content("friends")[f];
            text_left(about.name, 0.035, y + 0.062, 0.052, "lamp");
            rect(0.05, y + 0.12, 0.27, 0.21, 0.03, "#5a3f5c"); draw_friend(f, 0.18, y + 0.305, 0.18, true);
            text_box("It's shy, but it looks hungry. As a friend, it gives:", 0.35, y + 0.115, 0.61, 0.1, 0.038, "light");
            text_box(about.gives, 0.35, y + 0.22, 0.61, 0.11, 0.045, "star");
            let on = this.food >= about.likes;
            for b in this.sheet_spots() { if b.id == "feed" { draw_button(b, "Share " + about.likes + " food" + if on { "" } else { " (you have " + this.food.to_int() + ")" }, "good", on); } }
        }
        "trade" => {
            text_left("A traveling beetle", 0.035, y + 0.062, 0.052, "lamp");
            rect(0.05, y + 0.12, 0.27, 0.21, 0.03, "#33557a"); draw_beetle(0.18, y + 0.32, 0.17);
            text_box("Crunchy stones for something nice to eat? I've walked so far!", 0.35, y + 0.13, 0.61, 0.18, 0.045, "light");
            for b in this.sheet_spots() { if b.id == "swap" { draw_button(b, this.trade_cost() + " food for 5 crystals", "good", this.food >= this.trade_cost()); } }
        }
        _ => {}
    }
}
fn thought(g) {
    if g.z { return if g.bad != "" { "Napping until things are better..." } else { "Zzz..." }; }
    switch g.mind {
        "food" => "I'm so hungry. Is there anything to eat?", "air" => "It's hard to breathe here. More Air Moss?", "cold" => "Brrr! It's too cold here.",
        "chill" => "I like it a bit warmer than this.", "damp" => "My feet are wet. I don't like wet feet.", "deep" => "I don't like being this deep down.", "job" => "This isn't really my thing.",
        _ => if g.like > 0 { "This is my favorite thing to do!" } else { content("goos")[g.id].line }
    }
}
fn doing(g) {
    if g.does == "work" { return if g.to == 44 { "picking berries" } else if !this.t[g.to].d { "digging" } else { "in the " + content(this.t[g.to].k).name }; }
    switch g.does { "sleep" => "resting", "play" => "playing", "stroll" => "having a stroll", "call" => "just moved in", _ => "looking around" }
}
fn draw_goo_sheet(y) {
    let g = this.goos[this.pick];
    let who = content("goos")[g.id];
    text_left(who.name, 0.035, y + 0.062, 0.058, "lamp");
    let now = this.doing(g);
    let from = 0.06 + who.name.len() * 0.036;
    text_left(now, from, y + 0.065, fits(now, 0.85 - from, 0.038), fade("light", 0.8));
    rect(0.05, y + 0.115, 0.27, 0.26, 0.035, mix(who.color, "dark", 0.62)); draw_one(g.id, 0.185, y + 0.355, 0.18, mood_of(g), 0, "portrait " + g.id);
    // What it's good at and what it dislikes
    rect(0.345, y + 0.115, 0.615, 0.072, 0.03, "tile"); sign("heart", 0.36, y + 0.128, 0.046, 0.046, "berry2"); text_left("Good at", 0.417, y + 0.153, 0.033, fade("light", 0.75)); text_right(trait_name(who.good), 0.945, y + 0.153, 0.041, "light");
    rect(0.345, y + 0.195, 0.615, 0.072, 0.03, "tile"); sign("cross", 0.363, y + 0.211, 0.04, 0.04, "berry2"); text_left("Dislikes", 0.417, y + 0.233, 0.033, fade("light", 0.75)); text_right(trait_name(who.not), 0.945, y + 0.233, 0.041, "light");
    let bars = [["Fed", g.h, "berry"], ["Rested", g.e, "crystal"], ["Cheer", g.m, "star"]];
    for n in 0..3 { let x = 0.345 + n * 0.209; text(bars[n][0], x + 0.098, y + 0.3, 0.034, "light"); bar(bars[n][1] / 100.0, x, y + 0.325, 0.196, 0.04, bars[n][2]); }
    rect(0.05, y + 0.4, 0.91, 0.12, 0.045, "light");
    triangle(0.15, y + 0.376, 0.05, 0.03, "light");
    text_box(thought(g), 0.08, y + 0.41, 0.85, 0.1, 0.043, "ink");
    for b in this.sheet_spots() { if b.id == "send" { draw_button(b, "Give a job", "button", true); } if b.id == "free" { draw_button(b, "Let it choose", "tile2", true); } }
}

fn draw_away() {
    let a = this.away;
    let all = [[a.food, "food"], [a.pebbles, "pebble"], [a.gems, "gem"]];
    draw_card(#{ title: "Welcome back!", good: true, says: if a.dug > 0 { "Everyone's rested, and dug " + a.dug + (if a.dug == 1 { " space" } else { " spaces" }) } else { "Everyone's well rested" } }, away_card());
    draw_one(this.goos[0].id, 0.24, card_top() + 0.4, 0.2, "joy", 0, "greeter");
    text("In " + how_long(a.gone), 0.63, card_top() + 0.19, 0.04, "ink");
    for n in 0..3 {
        let y = card_top() + 0.25 + n * 0.062;
        switch n { 0 => draw_need("food", 0.52, y, 0.046), 1 => oval(0.498, y - 0.018, 0.044, 0.037, "pebble"), _ => sign("gem", 0.499, y - 0.024, 0.042, 0.048, "crystal") }
        text_left("+" + all[n][0], 0.57, y + 0.002, 0.05, "ink");
    }
}

fn draw() {
    let low = max(((this.look * 42.0 - 12.0) / 8.0).to_int() - 1, 0);
    let high = min(((this.look * 42.0 + 1.46 * 42.0 - 12.0) / 8.0).to_int() + 1, 10);
    this.draw_sky();
    this.draw_ground("back");
    this.draw_spaces(low * 4, high * 4 + 4);
    this.draw_goos(low - 1, high);
    this.draw_ground("front");
    this.draw_outside();
    this.draw_marks(low, high);
    // (Whoever is outside, or on the ladder up, stands in front of the grass)
    this.draw_hand();
    this.draw_top();
    if this.send >= 0 && this.sheet == "" { rect(0.03, 1.355, 0.65, 0.085, 0.042, "shade"); let says = "Where should " + content("goos")[this.goos[this.send].id].name + " go?"; text(says, 0.355, 1.4, fits(says, 0.6, 0.044), "light"); draw_button(this.spots()[0], "Never mind", "tile2", true); }
    if this.sheet == "" && !this.talking() { this.draw_bar(); }
    this.draw_sheet();
    this.draw_note(0.205);
    if this.away != () { this.draw_away(); }
    this.draw_talk();
}
