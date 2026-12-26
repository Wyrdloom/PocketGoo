// Goo Post. Each morning some houses of a village have mail, and you choose the order to bring it round, before dark. The way
// from one to the next is always the shortest there is, so all that counts is the order. A `village` is a map of 7 by 9: roads
// (#), bridges (=), slides that only go one way (^ > v <), water (~), trees (t), grass (.), the post office (P), and twelve houses
// (A to L), whose doors are at a road beside them.
//
// `plan` is a round: village, mail (the houses), pairs ([from, to]: what's fetched at one is for the other), asleep ([house,
// minute] it goes to bed), shut (a place where the road is dug up that day, or -1), and best, the shortest round there is, which `shortest` proves by looking at every set of houses.

fn theme() { #{ button: "#e8553f", good: "#2f9e55", star: "#ffc83d", path: "#fff0c4", shade: "#22204ae0" } }
fn journey() { let pages = []; for v in content("villages") { pages.push(v.name); } #{ pages: pages, each: 10, called: "Round", wild: "Extra round", more: "Extra rounds" } }
fn home() { 12 }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, time: 0.0, setup: 0,
        plan: #{}, village: 0, far: [], order: [], legs: [], minutes: 0, hints: 0, tip: (), says: "", says_time: 0.0,
        known: [], walking: false, trip: [], stops: [], gone: 0.0, rest: 0.0, next: 0, lines: [], hurry: false, won: 0, end: 0.0, dark: 0
    };
    for v in 0..4 { let all = []; for i in 0..12 { all.push([0, 0, 0]); } game.known.push(all); }
    game.trek.screen = "map";
    game.load(1);
    game.tell("start");
    game
}

/* ---- The village ---- */

fn tile(rows, at) { rows[at / 7].sub_string(at % 7, 1) }
fn beside(at, way) { let r = at / 7; let c = at % 7; switch way { 0 => if r > 0 { at - 7 } else { -1 }, 1 => if c < 6 { at + 1 } else { -1 }, 2 => if r < 8 { at + 7 } else { -1 }, _ => if c > 0 { at - 1 } else { -1 } } }
fn slide_way(t) { ["^", ">", "v", "<"].index_of(t) }
fn is_road(t) { t == "#" || t == "=" || slide_way(t) >= 0 }
// A village's map with one place of its roads dug up, or none
fn open_rows(village, shut) {
    let rows = content("villages")[village].rows;
    if shut != () && shut >= 0 { let row = rows[shut / 7]; let c = shut % 7; rows[shut / 7] = row.sub_string(0, c) + "x" + row.sub_string(c + 1); }
    rows
}
// Where each house stands, with the post office last
fn houses(rows) { let all = []; all.pad(13, -1); for at in 0..63 { let i = "ABCDEFGHIJKLP".index_of(tile(rows, at)); if i >= 0 { all[i] = at; } } all }
// The way a house's door looks: toward the player if there's a road, or else to a side
fn door_way(rows, at) { for w in [2, 1, 3, 0] { let n = beside(at, w); if n >= 0 && tile(rows, n) == "#" { return w; } } -1 }
fn doorstep(rows, at) { beside(at, door_way(rows, at)) }
// Where one can go from a place, for each place: a list of the places beside it
fn ways(rows) {
    let all = [];
    for at in 0..63 {
        let to = []; let t = tile(rows, at);
        if is_road(t) { let only = slide_way(t); for w in 0..4 { let n = beside(at, w); if n < 0 || (only >= 0 && only != w) { continue; } let u = tile(rows, n); if is_road(u) && (slide_way(u) < 0 || slide_way(u) == w) { to.push(n); } } }
        all.push(to);
    }
    all
}
// How far every place is from one, and where one comes from on the way
fn spread(ways, from) {
    let far = []; far.pad(63, -1); let back = []; back.pad(63, -1); far[from] = 0; let line = [from]; let i = 0;
    while i < line.len() { let at = line[i]; let d = far[at] + 1; for n in ways[at] { if far[n] < 0 { far[n] = d; back[n] = at; line.push(n); } } i += 1; }
    [far, back]
}
// The minutes from every house to every other, with the post office last
fn distances(rows) {
    let w = ways(rows); let steps = []; for at in houses(rows) { steps.push(doorstep(rows, at)); }
    let all = []; for s in steps { let far = spread(w, s)[0]; let line = []; for to in steps { line.push(far[to]); } all.push(line); }
    all
}

// The shortest round from somewhere, at some minute, to the houses that are left, and back to the post office: for every set of
// them and each as the last one, the earliest one can be there. That's all of them, so nothing is shorter. () when it can't be done
fn shortest(plan, far, from, minute, left, done) {
    let n = left.len(); if n == 0 { return #{ total: minute + far[from][12], order: [] }; }
    let last = []; let needs = [];
    for h in left { let bed = 9999; for a in plan.asleep { if a[0] == h { bed = a[1]; } } last.push(bed); let first = 0; for p in plan.pairs { if p[1] == h { let i = left.index_of(p[0]); if i >= 0 { first |= 1 << i; } else if !done.contains(p[0]) { return (); } } } needs.push(first); }
    let most = 1 << n; let best = []; best.pad(most * n, 9999); let back = []; back.pad(most * n, -1);
    for i in 0..n { let t = minute + far[from][left[i]]; if needs[i] == 0 && t <= last[i] { best[(1 << i) * n + i] = t; } }
    for been in 1..most { for i in 0..n {
        let t = best[been * n + i]; if t == 9999 { continue; }
        let line = far[left[i]];
        for k in 0..n { let bit = 1 << k; if (been & bit) != 0 || (been & needs[k]) != needs[k] { continue; } let u = t + line[left[k]]; let s = (been | bit) * n + k; if u <= last[k] && u < best[s] { best[s] = u; back[s] = i; } }
    } }
    let total = 9999; let end = -1; for i in 0..n { let t = best[(most - 1) * n + i]; if t < 9999 && t + far[left[i]][12] < total { total = t + far[left[i]][12]; end = i; } }
    if end < 0 { return (); }
    let order = []; let been = most - 1; while end >= 0 { order.push(left[end]); let b = back[been * n + end]; been ^= 1 << end; end = b; }
    order.reverse(); #{ total: total, order: order }
}
// Somebody who always goes to the nearest house next
fn nearest(plan, far) {
    let left = plan.mail; let at = 12; let t = 0; let done = [];
    while left.len() > 0 {
        let best = -1; let least = 9999;
        for i in 0..left.len() { let wait = false; for p in plan.pairs { if p[1] == left[i] && !done.contains(p[0]) { wait = true; } } if !wait && far[at][left[i]] < least { least = far[at][left[i]]; best = i; } }
        t += least; at = left.remove(best); done.push(at);
        for a in plan.asleep { if a[0] == at && t > a[1] { return 9999; } }
    }
    t + far[at][12]
}

fn make(plan) {
    let n = plan.number; let page = if n > 40 { (n - 1) % 4 } else { (n - 1) / 10 }; let late = (n - 1) % 10;
    let g = #{ village: page, mail: [], pairs: [], asleep: [], shut: -1, best: 0, by_near: 0 };
    let far = distances(content("villages")[page].rows);
    let many = if n > 40 { 8 + random(2) } else { [3, 5, 5, 6][page] + late * [4, 3, 3, 3][page] / 9 }; if n == 1 { many = 3; }
    let all = shuffled([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]); g.mail = all.extract(0, many);
    let pairs = if page == 2 || (n > 40 && page == 3) { 1 + (if late > 3 { 1 } else { 0 }) + (if late > 7 { 1 } else { 0 }) } else { 0 };
    for i in 0..pairs { g.pairs.push([g.mail[i * 2], g.mail[i * 2 + 1]]); }
    let first = shortest(g, far, 12, 0, g.mail, []); if first == () { return (); }
    if is_dug(n) {
        // Somewhere on what would have been the shortest round, but not at a door. Every house can still be reached
        let rows = open_rows(page, -1); let w = ways(rows); let doors = []; for at in houses(rows) { doors.push(doorstep(rows, at)); }
        let can = []; let at = 12;
        for h in first.order + [12] { for t in way_between(w, rows, at, h) { if !doors.contains(t) && !can.contains(t) { can.push(t); } } at = h; }
        if can.is_empty() { return (); }
        for at in shuffled(can) {
            let then = distances(open_rows(page, at)); let cut = false; for line in then { if line.contains(-1) { cut = true; break; } }
            if !cut { g.shut = at; far = then; break; }
        }
        if g.shut < 0 { return (); }
        let round = shortest(g, far, 12, 0, g.mail, []); if round == () || round.total <= first.total { return (); }
        first = round;
    }
    if page == 3 {
        // Those in the middle of the shortest round go to bed before it gets there, whichever way around it goes
        for i in 0..1 + (if late > 3 { 1 } else { 0 }) + (if late > 7 { 1 } else { 0 }) { let h = first.order[many / 2 + [0, -1, 1][i]]; let t = far[12][h] + random(4) + i * 2; g.asleep.push([h, t]); }
        let then = shortest(g, far, 12, 0, g.mail, []); if then == () || then.total <= first.total { return (); }
        first = then;
    }
    g.best = first.total; g.by_near = nearest(g, far);
    // A round where the nearest house next is just as good has nothing to think about, but for the very first
    if n > 1 && g.by_near < g.best + (if n < 4 { 1 } else { 2 }) { return (); }
    if n == 1 && g.by_near > g.best { return (); }
    g
}

/* ---- Playing ---- */

// Two rounds in each village after the first have a road dug up, and so do some of the extra ones
fn is_dug(n) { n > 10 && if n > trek_last() { n % 5 == 4 } else { n % 10 == 5 || n % 10 == 9 } }

fn load(n) {
    this.plan = if n == 0 { make_level(41 + today() % 4, today()) } else { make_level(n) };
    this.village = this.plan.village; this.far = distances(this.rows());
    this.order = []; this.hints = 0; this.tip = (); this.walking = false; this.won = 0; this.end = 0.0; this.gone = 0.0; this.rest = 0.0; this.next = 0; this.hurry = false; this.says_time = 0.0; this.setup += 1;
    this.dark = this.plan.best + max(3, this.plan.best * 3 / 10); this.work_out();
}
fn begin(n) {
    this.load(n);
    if n > trek_last() { this.tell("wild"); } else if n > 1 && n % 10 == 1 { this.tell("land" + this.village); }
    if (this.plan.shut ?? -1) >= 0 { this.tell("dug"); }
}
fn who(i) { content("villages")[this.village].people[i] }
fn say(words) { this.says = words; this.says_time = 3.5; }
fn way_between(w, rows, a, b) { let all = houses(rows); let from = doorstep(rows, all[a]); let at = doorstep(rows, all[b]); let back = spread(w, from)[1]; let line = [at]; while at != from { at = back[at]; line.push(at); } line.reverse(); line }
// The minutes and the way of what's planned so far
fn work_out() {
    this.legs = []; let t = 0; let at = 12; let rows = this.rows(); let w = ways(rows);
    for h in this.order { t += this.far[at][h]; this.legs.push(#{ way: way_between(w, rows, at, h), at: t }); at = h; }
    if this.order.len() == this.plan.mail.len() { t += this.far[at][12]; this.legs.push(#{ way: way_between(w, rows, at, 12), at: t }); }
    this.minutes = t;
}
fn bed_time(h) { for a in this.plan.asleep { if a[0] == h { return a[1]; } } 9999 }
fn is_late(i) { this.legs[i].at > this.bed_time(this.order[i]) }
fn any_late() { for i in 0..this.order.len() { if this.is_late(i) { return true; } } false }
fn is_whole() { this.order.len() == this.plan.mail.len() }
fn stars_now() {
    let n = if this.minutes <= this.plan.best { 3 } else if this.minutes <= this.dark { 2 } else { 1 };
    if this.any_late() { n = 1; }
    min(n, if this.hints < 2 { 3 } else if this.hints < 4 { 2 } else { 1 })
}
// The most stars that can still be had, without telling how good the round is
fn stars_left() {
    let n = if this.minutes <= this.dark { 3 } else { 1 }; if this.any_late() { n = 1; }
    min(n, if this.hints < 2 { 3 } else if this.hints < 4 { 2 } else { 1 })
}

fn visit(h) {
    if this.walking { return false; }
    this.tip = ();
    let i = this.order.index_of(h);
    if i >= 0 {
        this.order.remove(i); for p in this.plan.pairs { if p[0] == h { let k = this.order.index_of(p[1]); if k >= 0 { this.order.remove(k); } } }
        sound("back"); this.work_out(); return true;
    }
    if !this.plan.mail.contains(h) { this.say(this.who(h).name + " has no mail today"); sound("tap"); return true; }
    for p in this.plan.pairs { if p[1] == h && !this.order.contains(p[0]) { this.say("Fetch it from " + this.who(p[0]).name + " first"); sound("no"); return true; } }
    this.order.push(h); this.work_out(); sound("stop" + min(this.order.len(), 9));
    if this.is_late(this.order.len() - 1) { this.say(this.who(h).name + " is asleep by then"); } else if this.is_whole() { this.say("Then home. Set off, or try another order"); }
    true
}
fn undo_one() { if this.walking || this.order.len() == 0 { return false; } this.tip = (); this.order.pop(); this.work_out(); sound("back"); true }

fn hint_now() {
    if this.walking { return false; }
    if this.tip != () { let t = this.tip; this.tip = (); if t.house < 0 { this.order.truncate(t.keep); this.work_out(); sound("back"); } else { this.visit(t.house); } return true; }
    // How much of the plan so far can be the start of a best round
    let keep = this.order.len(); let found = ();
    while keep >= 0 {
        let head = this.order.extract(0, keep); let left = []; for h in this.plan.mail { if !head.contains(h) { left.push(h); } }
        let fine = true; for i in 0..keep { if this.is_late(i) { fine = false; } }
        if fine { let at = if keep == 0 { 12 } else { head[keep - 1] }; found = shortest(this.plan, this.far, at, if keep == 0 { 0 } else { this.legs[keep - 1].at }, left, head); if found != () && found.total == this.plan.best { break; } }
        keep -= 1;
    }
    if keep == this.plan.mail.len() { this.say("No round is shorter. Set off!"); sound("star"); return true; }
    this.hints += 1; sound("star");
    this.tip = if keep < this.order.len() { #{ house: -1, keep: keep, says: if keep == 0 { "A shorter round starts at another house" } else { "Up to stop " + keep + " it's fine. Then go elsewhere" } } }
        else { #{ house: found.order[0], keep: keep, says: this.who(found.order[0]).name + if keep == 0 { " is a good first stop" } else { " is a good next stop" } } };
    true
}

// What somebody says at the door, from what they remember of the rounds before
fn greeting(h, place, many, late) {
    let m = this.known[this.village][h]; let lines = content("lines"); let was = m[0]; let kind = "again";
    if late { kind = "late"; } else if was == 0 { kind = "new"; } else if was + 1 == 3 { kind = "flowers"; } else if was + 1 == 6 { kind = "lamp"; } else if was + 1 == 10 { kind = "flag"; }
    else if m[1] == m[2] && place == 1 { kind = "last_first"; } else if m[1] == m[2] && place < many { kind = "last_sooner"; } else if m[1] == m[2] { kind = "last_last"; } else if m[1] == 1 && place == 1 { kind = "first_first"; } else if m[1] == 1 && place == many { kind = "first_last"; }
    let some = lines[kind]; some[(was + h) % some.len()]
}
fn set_off() {
    if this.walking || !this.is_whole() { return false; }
    let many = this.order.len(); this.lines = []; this.trip = []; this.stops = [];
    for i in 0..this.legs.len() { let way = this.legs[i].way; for k in (if i == 0 { 0 } else { 1 })..way.len() { this.trip.push(way[k]); } this.stops.push(this.trip.len() - 1); }
    for i in 0..many { let h = this.order[i]; this.lines.push(this.greeting(h, i + 1, many, this.is_late(i))); }
    // The village remembers it, and the stars are safe, before the first step
    for i in 0..many { let h = this.order[i]; let m = this.known[this.village][h]; this.known[this.village][h] = [m[0] + 1, i + 1, many]; }
    this.won = this.stars_now(); this.trek_won(this.won);
    this.walking = true; this.gone = 0.0; this.rest = 0.0; this.next = 0; this.hurry = false; this.tip = (); this.says_time = 0.0; sound("go");
    true
}

fn on_frame(seconds) {
    this.time += seconds;
    if this.on_map() { return true; }
    if this.talk_frame(seconds) { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    if !this.walking || this.trek.screen != "play" { return true; }
    let fast = if this.hurry { 3.0 } else { 1.0 };
    if this.rest > 0.0 { this.rest -= seconds * fast; return true; }
    if this.next >= this.stops.len() { this.trek.screen = "end"; this.walking = false; sound("win"); fireworks(["star", "button", "good"], 0.3); if this.trek.level == trek_last() { this.tell("end"); } return true; }
    this.gone += seconds * 4.2 * fast;
    if this.gone >= this.stops[this.next] * 1.0 {
        this.gone = this.stops[this.next] * 1.0;
        if this.next < this.order.len() { this.rest = 1.5; sound(if this.is_late(this.next) { "no" } else { "door" }); let p = this.on_tile(houses(this.rows())[this.order[this.next]], 0.9); burst(p.x, p.y, this.who(this.order[this.next]).color, 12); } else { this.rest = 0.5; }
        this.next += 1;
    }
    true
}

fn row() {
    let hint = if this.tip == () { "Hint" } else if this.tip.house < 0 { "Take back" } else { "Do it" }; let none = this.order.len() == 0;
    riddle_row([["undo", 1, "Undo", "Take the last stop back", none], ["again", 1, "Clear", "Plan the whole round again", none], ["hint", 1.1, hint, if this.tip == () { "Show the next good stop" } else { "Do what the hint says" }], ["go", 1.5, "Set off", "Walk the round", !this.is_whole()]])
}
// On a phone held sideways: the village, and beside it the name, the day, and the buttons
fn sideways() { if this.trek.screen != "play" || this.talking() { () } else { [[0.0, 0.12, 1.0, 1.06], [0.02, 0.025, 0.96, 0.09], [0.02, 1.2, 0.96, 0.225], [0.02, 1.43, 0.96, 0.155]] } }
fn look() {
    let part = shown_part(0);
    if part == () { camera_flat(0, 22.29, 1.15 + 20.07, 0, 0, 1.15, wide()); return; }
    let across = wide() / part[2]; let x = (0.5 - part[0] - part[2] / 2.0) * across; let up = (part[1] + (0.8 - 0.12) * part[2] - 0.8) * across;
    camera_flat(x, 22.29 + up * 0.669, 21.22 - up * 0.743, x, up * 0.669, 1.15 - up * 0.743, across);
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    let all = [];
    if !this.walking {
        let places = houses(this.rows());
        for h in 0..12 {
            let p = this.on_tile(places[h], 0.4); let i = this.order.index_of(h); let words = this.who(h).name;
            if i >= 0 { words += ", stop " + (i + 1) + " at " + counted(this.legs[i].at, "minute"); } else if this.plan.mail.contains(h) { words += ", has mail"; } else { words += ", no mail"; }
            for q in this.plan.pairs { if q[0] == h { words += ", something to fetch for " + this.who(q[1]).name; } if q[1] == h { words += ", waits for something from " + this.who(q[0]).name; } }
            if this.bed_time(h) < 9999 { words += ", goes to bed at " + counted(this.bed_time(h), "minute"); }
            all.push(#{ id: "h" + h, x: p.x - 0.07, y: p.y - 0.06, w: 0.14, h: 0.115, label: words });
        }
        all += this.row();
    }
    all.push(#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" });
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.trek.screen != "play" || id == "map" { return this.trek_spot(id); }
    if id.len() < 4 && id.starts_with("h") && id != "hint" { return if this.visit(id.sub_string(1).parse_int()) { "keep" } else { false }; }
    let did = switch id { "undo" => this.undo_one(), "again" => { if this.order.len() == 0 || this.walking { false } else { this.order = []; this.tip = (); this.work_out(); sound("back"); true } }, "hint" => this.hint_now(), "go" => this.set_off(), _ => false };
    if did { "keep" } else { false }
}
fn on_press(x, y) { if this.walking && !this.hurry { this.hurry = true; return true; } false }
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if this.trek.screen != "play" { return this.trek_key(key); }
    if this.walking && (key == " " || key == "Enter") { this.hurry = true; return true; }
    switch key { "z" | "Backspace" => this.on_spot("undo"), "r" => this.on_spot("again"), "h" => this.on_spot("hint"), "g" => this.on_spot("go"), "m" => this.on_spot("map"), _ => false }
}

fn status() { if this.on_map() { "" } else { this.trek_name() + ". " + this.order.len() + " of " + this.plan.mail.len() + " stops, " + counted(this.minutes, "minute") + ". Dark after " + this.dark } }
fn finished() { false }
fn share() { if this.trek.screen == "end" { "I took the mail to " + counted(this.order.len(), "house") + " in " + counted(this.minutes, "minute") + ", in Goo Post! The best is " + this.plan.best + "." } else { counted(this.trek_total(), "star") + " in Goo Post!" } }

/* ---- What a demo does: stop after stop of the shortest round, as hints find them, and off it goes ---- */
fn watch_start() { this.trek_away(); }
fn next_press() {
    let next = this.trek_demo();
    if next != () { return next; }
    if this.walking { return (); }
    if this.is_whole() { return #{ act: ["spot", "go"], aim: 0.8 }; }
    if this.tip == () { this.hint_now(); this.hints = 0; return ["wait", 0.9]; }
    #{ act: ["spot", "h" + this.tip.house], aim: 0.6, rest: 0.4 }
}

/* ---- Drawing ---- */

fn rows() { open_rows(this.village, this.plan.shut) }
fn wide() { 7.5 }
fn tile_x(at) { at % 7 - 3.0 }
fn tile_z(at) { at / 7 - 4.0 }
// Where a point of the scene is on the view: the camera looks down by 48 degrees and never moves
fn on_view(x, y, z) { #{ x: 0.5 + x / 7.5, y: 0.8 + ((z - 1.15) * 0.743 - y * 0.669) / 7.5 } }
fn on_tile(at, up) { on_view(tile_x(at), up, tile_z(at)) }
fn day_gone() { if this.trek.screen == "end" { min(1.15, this.minutes * 1.0 / this.dark) } else if this.walking { min(1.15, this.gone / this.dark) } else { 0.0 } }

fn draw() {
    let page = if this.on_map() { this.trek.page } else { this.village }; let v = content("villages")[page];
    look();
    let gone = this.day_gone(); let dusk = max(0.0, min(1.0, (gone - 0.45) / 0.6));
    sky(mix(v.sky[0], "#1a1a4a", dusk), mix(v.sky[1], "#ff8a5a", dusk * (1.0 - dusk) * 2.0)); sunlight(-0.55 + gone * 0.9, 0.85 - dusk * 0.45, 0.45, 0.95 - dusk * 0.6);
    let lit = dusk > 0.45;
    if model("village" + page) { draw_ground(v); end_model(); }
    solid_model("village" + page, #{ x: 0, y: 0, z: 0 });
    if !this.on_map() && (this.plan.shut ?? -1) >= 0 { this.draw_dug(this.plan.shut); }
    this.draw_houses(page, v, lit);
    if this.on_map() { plain_rect(-2.0, -1.0, 5.0, 4.0, "#1b1a4858"); this.draw_trek(); this.draw_talk(); return; }
    this.draw_round(v);
    if this.trek.screen == "end" { if !this.talking() { this.draw_trek_end(#{ title: if this.minutes > this.dark { "Home by lantern!" } else if this.minutes <= this.plan.best && !this.any_late() { "The best round!" } else { "Home before dark!" }, good: true, stars: this.won, goo: "hero", says: counted(this.minutes, "minute") + (if this.any_late() { ", but somebody was asleep." } else if this.minutes > this.plan.best { ". The best round takes " + this.plan.best + "." } else if this.won < 3 { " with " + counted(this.hints, "hint") + ". Fewer earn more stars." } else { ". Nobody can do it in fewer." }) }); } this.draw_talk(); return; }
    if this.talking() { this.draw_talk(); return; }
    this.draw_words();
}

// Where the road is dug up: a hole, boards across, and somebody at work in it
fn draw_dug(at) {
    let x = tile_x(at); let z = tile_z(at);
    solid_can(#{ x: x, y: 0.09, z: z, w: 0.86, h: 0.07, round: 0.03, color: "#5a3f35" });
    solid_goo(#{ name: "digger", x: x, y: 0.05 + 0.05 * abs(wave(1.4, 0.0)), z: z, size: 0.56, color: "#ffa83a", mood: "happy", wears: ["helmet"] });
    for s in [-1, 1] {
        for i in 0..4 { solid_block(#{ x: x + (i - 1.5) * 0.23, y: 0.34, z: z + s * 0.42, w: 0.23, h: 0.16, d: 0.06, color: if i % 2 == 0 { "#e8402f" } else { "#ffffff" } }); }
        for i in [-1, 1] { put_box(x + i * 0.36, 0.17, z + s * 0.42, 0.06, 0.34, 0.06, "#3a3358"); }
    }
}
fn draw_ground(v) {
    solid_block(#{ x: 0, y: -0.6, z: 0, w: 40, h: 1, d: 40, color: v.sea, look: v.sea_look });
    solid_block(#{ x: 0, y: -0.3, z: 0, w: 7.5, h: 0.5, d: 9.5, round: 0.24, color: v.grass, look: "grass" });
    for at in 0..63 {
        let t = tile(v.rows, at); let x = tile_x(at); let z = tile_z(at);
        if is_road(t) {
            let slide = slide_way(t);
            if t == "=" {
                // Planks over two beams, and a rail on round posts at each side
                for i in 0..6 { solid_block(#{ x: x, y: 0.045 - 0.008 * (i % 2), z: z + (i - 2.5) * 0.178, w: 0.74, h: 0.06, d: 0.165, round: 0.02, color: if i % 2 == 0 { v.bridge } else { mix(v.bridge, "#ffffff", 0.14) } }); }
                for s in [-1, 1] { put_box(x + s * 0.26, 0.0, z, 0.08, 0.07, 1.06, mix(v.bridge, "#22204a", 0.45)); put_rod(x + s * 0.37, 0.27, z, 0.055, 1.06, "#ffffff", 90, 0); put_rod(x + s * 0.37, 0.16, z, 0.035, 1.06, "#e8ecff", 90, 0); for i in [-1, 0, 1] { put_can(x + s * 0.37, 0.16, z + i * 0.42, 0.08, 0.3, "#ffffff"); put_ball(x + s * 0.37, 0.33, z + i * 0.42, 0.1, "#ffd84a"); } }
            }
            else {
                // A middle, and an arm to each road beside it
                let color = if slide >= 0 { v.slide } else { v.road };
                solid_block(#{ x: x, y: -0.03, z: z, w: 0.56, h: 0.12, d: 0.56, round: 0.05, color: color });
                for w in 0..4 { let n = beside(at, w); if n >= 0 && is_road(tile(v.rows, n)) && (slide < 0 || w % 2 == slide % 2) && (slide_way(tile(v.rows, n)) < 0 || slide_way(tile(v.rows, n)) % 2 == w % 2) { let dx = [0, 1, 0, -1][w]; let dz = [-1, 0, 1, 0][w]; solid_block(#{ x: x + dx * 0.36, y: -0.03, z: z + dz * 0.36, w: 0.56 - abs(dx) * 0.2, h: 0.12, d: 0.56 - abs(dz) * 0.2, round: 0.03, color: color }); } }
                if slide >= 0 { let dx = [0, 1, 0, -1][slide]; let dz = [-1, 0, 1, 0][slide]; for k in 0..2 { for s in [-1, 1] { solid_block(#{ x: x + dx * (0.24 - k * 0.32) - dz * s * 0.09, y: 0.05, z: z + dz * (0.24 - k * 0.32) + dx * s * 0.09, w: 0.09, h: 0.04, d: 0.3, turn: [180, 90, 0, 270][slide] + 180 + s * 45, color: "#ffffff" }); } } }
            }
            if t == "=" { solid_block(#{ x: x, y: -0.045, z: z, w: 1.02, h: 0.04, d: 1.02, color: v.water, look: "water" }); }
        }
        if t == "~" { solid_block(#{ x: x, y: -0.045, z: z, w: 1.02, h: 0.04, d: 1.02, color: v.water, look: "water" }); }
        if t == "t" { switch v.trees { "pine" => solid_tree(#{ x: x, y: -0.05, z: z, w: 0.8, h: 1.25, color: v.leaves, trunk: "#6a4a3c", seed: at, kind: "pine" }), "palm" => grow_palm(x, -0.05, z, 0.5, 1.2, 0.2), "lamp" => { solid_can(#{ x: x, y: 0.4, z: z, w: 0.08, h: 0.9, color: "#3a3a6a" }); solid_ball(#{ x: x, y: 0.92, z: z, size: 0.32, color: "#ffe28a", look: "glow" }); put_bush(x + 0.24, 0.08, z + 0.1, 0.4, 0.36, v.leaves); }, _ => solid_tree(#{ x: x, y: -0.05, z: z, w: 0.95, h: 1.1, color: v.leaves, trunk: "#6a4a3c", seed: at }) } }
        if t == "." { for k in 0..2 { let a = luck(at * 3 + k); put_ball(x + (a - 0.5) * 0.7, 0.0, z + (luck(at * 5 + k) - 0.5) * 0.7, 0.1, v.flowers[(at + k) % v.flowers.len()]); } }
    }
}
// A house around 0, 0, 0, whose door looks toward the player. `gifts` is what it has put out for the post, and `kind` its shape:
// a cottage, one with a window in its roof, or a tall one under a pointed roof
fn draw_house(color, wall, gifts, lit, kind) {
    let dark = mix(color, "#1b1a48", 0.35); let trim = mix(wall, "#ffffff", 0.6); let glass = if lit { "#ffe27a" } else { "#bfe6ff" };
    put_box(0, 0.03, 0, 0.8, 0.1, 0.7, mix(wall, "#4a4668", 0.45), 0.03);
    stand_box(0.0, 0.05, 0.0, 0.72, 0.42, 0.62, wall);
    for a in [-1, 1] { for b in [-1, 1] { put_box(a * 0.355, 0.26, b * 0.305, 0.06, 0.42, 0.06, trim, 0.015); } }
    if kind % 3 == 2 {
        // A roof with six sides that comes to a point, and a ball on top
        solid_can(#{ y: 0.52, w: 1.12, h: 0.12, top: 0.86, sides: 6, turn: 30, color: dark }); solid_can(#{ y: 0.65, w: 0.98, h: 0.2, top: 0.62, sides: 6, turn: 30, color: color }); solid_can(#{ y: 0.86, w: 0.66, h: 0.28, top: 0.2, sides: 6, turn: 30, color: mix(color, "#ffffff", 0.16) }); solid_can(#{ y: 1.05, w: 0.16, h: 0.16, top: 0.05, sides: 6, turn: 30, color: color }); put_ball(0, 1.14, 0, 0.09, "#ffd84a");
    } else {
        for i in 0..4 { put_box(0, 0.49 + i * 0.075, 0, 0.66 - i * 0.18, 0.08, 0.6, wall); }
        // Rows of shingles that lie over each other, a cap along the top, and white boards at the ends
        for s in [-1, 1] {
            for i in 0..4 { let o = 0.07 + i * 0.128; solid_block(#{ x: s * (o + 0.02), y: 0.86 - o * 0.78, z: 0, w: 0.19, h: 0.055, d: 0.8, roll: s * 33, round: 0.018, color: [mix(color, "#ffffff", 0.18), color, mix(color, "#ffffff", 0.1), dark][i] }); }
            for e in [-1, 1] { solid_block(#{ x: s * 0.27, y: 0.625, z: e * 0.4, w: 0.66, h: 0.06, d: 0.04, roll: s * 38, round: 0.015, color: trim }); }
        }
        solid_can(#{ y: 0.87, w: 0.09, h: 0.84, tilt: 90, round: 0.02, color: dark });
        if kind % 3 == 0 {
            // A brick chimney with a collar and a pot
            put_box(0.24, 0.84, -0.14, 0.15, 0.34, 0.15, "#c9705a", 0.015); for i in 0..3 { put_box(0.24, 0.78 + i * 0.07, -0.14, 0.158, 0.012, 0.158, "#f0c4a8"); } put_box(0.24, 1.02, -0.14, 0.19, 0.05, 0.19, trim, 0.015); put_can(0.24, 1.08, -0.14, 0.09, 0.09, "#8f4a3f");
        } else {
            // A small window that looks out of the roof, with a roof of its own
            for e in [-1, 1] { put_box(e * 0.32, 0.72, 0, 0.2, 0.18, 0.24, wall, 0.015); solid_block(#{ x: e * 0.425, y: 0.72, z: 0, w: 0.02, h: 0.11, d: 0.14, color: glass, look: if lit { "glow" } else { "plain" } }); for q in [-1, 1] { solid_block(#{ x: e * 0.31, y: 0.835, z: q * 0.075, w: 0.27, h: 0.035, d: 0.19, tilt: q * 33, round: 0.012, color: dark }); } }
        }
        solid_can(#{ y: 0.66, z: 0.31, w: 0.13, h: 0.03, tilt: 90, color: trim }); solid_can(#{ y: 0.66, z: 0.32, w: 0.09, h: 0.03, tilt: 90, color: glass, look: if lit { "glow" } else { "plain" } });
    }
    // A door in a frame with a round top, and windows with a cross, shutters, and a box of flowers
    solid_block(#{ x: 0, y: 0.2, z: 0.31, w: 0.25, h: 0.32, d: 0.05, round: 0.02, color: trim }); solid_can(#{ y: 0.35, z: 0.31, w: 0.25, h: 0.05, tilt: 90, color: trim });
    solid_block(#{ x: 0, y: 0.2, z: 0.33, w: 0.19, h: 0.3, d: 0.05, round: 0.02, color: dark }); solid_can(#{ y: 0.35, z: 0.33, w: 0.19, h: 0.05, tilt: 90, color: dark }); solid_can(#{ y: 0.35, z: 0.345, w: 0.11, h: 0.04, tilt: 90, color: glass, look: if lit { "glow" } else { "plain" } }); solid_ball(#{ x: 0.06, y: 0.2, z: 0.37, size: 0.04, color: "#ffd84a" });
    for s in [-1, 1] {
        let x = s * 0.245; put_box(x, 0.3, 0.31, 0.17, 0.18, 0.04, trim, 0.012); solid_block(#{ x: x, y: 0.3, z: 0.325, w: 0.13, h: 0.14, d: 0.03, color: glass, look: if lit { "glow" } else { "plain" } }); put_box(x, 0.3, 0.342, 0.018, 0.15, 0.015, trim); put_box(x, 0.3, 0.342, 0.14, 0.018, 0.015, trim);
        put_box(x, 0.19, 0.36, 0.18, 0.05, 0.07, dark, 0.012); for k in 0..3 { put_ball(x + (k - 1) * 0.055, 0.225, 0.365, 0.055, ["#ff8fb8", "#ffffff", "#ffd84a"][(k + kind) % 3]); }
        // (A window at each side of the house too)
        put_box(s * 0.36, 0.28, 0, 0.03, 0.18, 0.2, trim, 0.01); solid_block(#{ x: s * 0.37, y: 0.28, z: 0, w: 0.025, h: 0.14, d: 0.16, color: glass, look: if lit { "glow" } else { "plain" } });
    }
    solid_block(#{ x: 0, y: 0.0, z: 0.44, w: 0.28, h: 0.05, d: 0.24, round: 0.02, color: "#f4ead8" });
    // Its mailbox: a round-topped box on a post, with a red flag
    put_can(-0.36, 0.12, 0.45, 0.035, 0.26, "#f4ead8"); solid_block(#{ x: -0.36, y: 0.27, z: 0.45, w: 0.1, h: 0.07, d: 0.17, round: 0.01, color: "#4f7be0" }); solid_can(#{ x: -0.36, y: 0.305, z: 0.45, w: 0.1, h: 0.17, tilt: 90, color: "#4f7be0" }); put_box(-0.302, 0.35, 0.42, 0.015, 0.11, 0.02, "#e8402f"); put_box(-0.302, 0.385, 0.445, 0.015, 0.04, 0.06, "#e8402f");
    if gifts > 2 { for s in [-1, 1] { for k in 0..2 { put_ball(s * (0.2 + k * 0.13), 0.06, 0.42, 0.13, ["#ff6fa8", "#ffd84a"][k]); } } }
    if gifts > 5 { solid_can(#{ x: 0.34, y: 0.3, z: 0.42, w: 0.04, h: 0.6, color: "#3a3a6a" }); put_lamp(0.34, 0.64, 0.42, 0.17, "#ffe28a"); }
    if gifts > 9 { solid_can(#{ x: -0.3, y: 0.95, z: 0, w: 0.035, h: 0.6, color: "#ffffff" }); solid_block(#{ x: -0.15, y: 1.13, z: 0, w: 0.3, h: 0.2, d: 0.03, color: "#e8553f" }); }
}
fn draw_houses(page, v, lit) {
    let places = houses(v.rows);
    for h in 0..12 {
        let gifts = this.known[page][h][0]; let level = if gifts > 9 { 3 } else if gifts > 5 { 2 } else if gifts > 2 { 1 } else { 0 };
        let name = "house" + page + " " + h;
        if model(name, level * 2 + if lit { 1 } else { 0 }) { draw_house(v.people[h].color, v.walls[h % v.walls.len()], gifts, lit, h); end_model(); }
        solid_model(name, #{ x: tile_x(places[h]), y: 0.0, z: tile_z(places[h]), turn: [180, 90, 0, 270][door_way(v.rows, places[h])] });
    }
    if model("office", if lit { 1 } else { 0 }) {
// The post office: pillars and an awning at its front, a red roof in steps, and a large letter on top
        let glass = if lit { "#ffe27a" } else { "#bfe6ff" }; let look = if lit { "glow" } else { "plain" };
        put_box(0, 0.03, 0, 0.94, 0.09, 0.82, "#a9a4c4", 0.03); stand_box(0.0, 0.05, 0.0, 0.84, 0.55, 0.7, "#fff4e0");
        for q in [-1, 1] { put_can(q * 0.41, 0.32, 0.35, 0.09, 0.52, "light"); put_box(q * 0.41, 0.09, 0.35, 0.13, 0.05, 0.13, "#ffd84a", 0.015); put_box(q * 0.41, 0.57, 0.35, 0.13, 0.05, 0.13, "#ffd84a", 0.015); }
        put_box(0, 0.64, 0, 1.0, 0.08, 0.88, "light", 0.03); put_box(0, 0.7, 0, 0.94, 0.09, 0.82, "#e8553f", 0.03); put_box(0, 0.77, 0, 0.76, 0.09, 0.64, "#c8402f", 0.03);
        put_box(0, 0.21, 0.36, 0.28, 0.36, 0.04, "#ffd84a", 0.02); for q in [-1, 1] { put_box(q * 0.062, 0.21, 0.375, 0.115, 0.32, 0.04, "#2f4fae", 0.015); solid_block(#{ x: q * 0.062, y: 0.27, z: 0.39, w: 0.075, h: 0.13, d: 0.025, color: glass, look: look }); put_ball(q * 0.02, 0.18, 0.4, 0.03, "#ffd84a"); }
        for q in [-1, 1] { put_box(q * 0.27, 0.33, 0.355, 0.19, 0.22, 0.03, "#2f4fae", 0.015); solid_block(#{ x: q * 0.27, y: 0.33, z: 0.365, w: 0.15, h: 0.18, d: 0.03, color: glass, look: look }); put_box(q * 0.27, 0.33, 0.38, 0.018, 0.18, 0.015, "light"); }
        for q in 0..7 { solid_block(#{ x: (q - 3) * 0.12, y: 0.49, z: 0.45, w: 0.12, h: 0.035, d: 0.24, tilt: 28, round: 0.012, color: if q % 2 == 0 { "#e8553f" } else { "light" } }); }
        put_box(0, 0.0, 0.5, 0.36, 0.05, 0.26, "#f4ead8", 0.02); end_model();
    }
    solid_model("office", #{ x: tile_x(places[12]), y: 0.0, z: tile_z(places[12]), turn: [180, 90, 0, 270][door_way(v.rows, places[12])] });
    // (Its letter faces the player, whichever way the door does)
    if model("letter") {
        put_box(0, 0.0, 0.1, 0.56, 0.37, 0.1, "#ffffff", 0.04); put_box(0, 0.0, 0.09, 0.62, 0.43, 0.07, "#ffd84a", 0.04); for q in [-1, 1] { solid_block(#{ x: q * 0.13, y: 0.05, z: 0.16, w: 0.31, h: 0.04, d: 0.03, roll: q * 32, round: 0.01, color: "#e8553f" }); solid_block(#{ x: q * 0.16, y: -0.09, z: 0.155, w: 0.2, h: 0.022, d: 0.02, roll: -q * 32, color: "#c9c4e0" }); } put_ball(0, -0.02, 0.17, 0.1, "#e8553f");
        end_model();
    }
    solid_model("letter", #{ x: tile_x(places[12]), y: 0.98, z: tile_z(places[12]), tilt: -20 });
}

fn draw_round(v) {
    let places = houses(v.rows); let playing = this.trek.screen == "play";
    // The way that's planned, a dot for each half minute, with its colors from first to last
    if playing { let n = max(1, this.legs.len() - 1); for i in 0..this.legs.len() {
        if this.walking && i < this.next { continue; }
        let way = this.legs[i].way; let color = mix("#ffe14a", "#ff4f8a", i * 1.0 / n);
        for k in 0..way.len() { for half in 0..2 {
            if half == 1 && k + 1 >= way.len() { break; }
            let a = way[k]; let b = if half == 1 { way[k + 1] } else { a }; let dx = if k + 1 < way.len() { tile_x(way[k + 1]) - tile_x(a) } else if k > 0 { tile_x(a) - tile_x(way[k - 1]) } else { 0.0 }; let dz = if k + 1 < way.len() { tile_z(way[k + 1]) - tile_z(a) } else if k > 0 { tile_z(a) - tile_z(way[k - 1]) } else { 0.0 };
            // (On its right side of the road, so a way there and back shows as two)
            solid_can(#{ x: (tile_x(a) + tile_x(b)) / 2.0 - dz * 0.13, y: 0.07, z: (tile_z(a) + tile_z(b)) / 2.0 + dx * 0.13, w: 0.15, h: 0.04, color: color, look: "glow" });
        } }
    } }
    // You, and whoever opens the door
    let at = [tile_x(doorstep(v.rows, places[12])), tile_z(doorstep(v.rows, places[12]))]; let turn = 0.0;
    if this.walking && this.trip.len() > 0 {
        let k = min(this.gone.to_int(), this.trip.len() - 1); let part = this.gone - k; let a = this.trip[k]; let b = this.trip[min(k + 1, this.trip.len() - 1)];
        at = [tile_x(a) + (tile_x(b) - tile_x(a)) * part, tile_z(a) + (tile_z(b) - tile_z(a)) * part]; if b != a { turn = if tile_x(b) > tile_x(a) { 42.0 } else if tile_x(b) < tile_x(a) { -42.0 } else { 0.0 }; }
    }
    let hop = if this.walking && this.rest <= 0.0 { abs(sin(this.gone * 3.1416)) * 0.14 } else { 0.0 };
    solid_goo(#{ name: "post" + this.setup, x: at[0], y: 0.03 + hop, z: at[1], size: 0.62, turn: glide("turn", turn), tilt: -12, color: "hero", mood: if this.trek.screen == "end" { "joy" } else { "happy" }, wears: #{ backpack: "#e8553f", beanie: "#e8553f" } });
    if this.walking && this.rest > 0.0 && this.next > 0 && this.next <= this.order.len() {
        let h = this.order[this.next - 1]; let p = places[h]; let w = door_way(v.rows, p); let who = v.people[h]; let late = this.is_late(this.next - 1); let up = min(1.0, (1.5 - this.rest) * 5.0);
        solid_goo(#{ name: "door" + h, x: tile_x(p) + [0.3, 0.42, 0.34, -0.42][w], y: 0.05, z: tile_z(p) + [0.3, 0.34, 0.46, 0.34][w], size: 0.5 * up + 0.05, tilt: -12, color: who.color, mood: if late { "sleepy" } else { "joy" } });
    }
    if !playing { return; }
    // Who has mail, in what order, and what they need
    let size = 0.062;
    for h in 0..12 {
        if !this.plan.mail.contains(h) { continue; }
        let i = this.order.index_of(h); if this.walking && i < this.next { continue; }
        let p = this.on_tile(places[h], 0.95); let x = p.x; let y = p.y - 0.012; let bob = if i < 0 { 0.006 * wave(0.7, h) } else { 0.0 };
        if i >= 0 { let late = this.is_late(i); plain_oval(x - 0.037, y - 0.037, 0.074, 0.074, "#22204a"); oval(x - 0.032, y - 0.032, 0.064, 0.064, if late { "bad" } else { mix("#ffe14a", "#ff4f8a", i * 1.0 / max(1, this.plan.mail.len())) }); text("" + (i + 1), x, y + 0.002, 0.046, if late { "#ffffff" } else { "#22204a" }); }
        else { rect(x - 0.043, y - 0.029 + bob, 0.086, 0.058, 0.012, "#ffffff"); line(x - 0.036, y - 0.021 + bob, x, y + 0.006 + bob, 0.006, "#e8553f"); line(x + 0.036, y - 0.021 + bob, x, y + 0.006 + bob, 0.006, "#e8553f"); }
        // (Beside it, on whichever side has room)
        x += if x > 0.8 { -0.128 } else { 0.0 };
        // Pairs share a sign: a parcel to fetch has it on a box, and whoever waits for it on a bubble
        for k in 0..this.plan.pairs.len() { let q = this.plan.pairs[k]; let s = ["heart", "leaf", "bolt"][k]; let c = ["#ff4f8a", "#2fae5a", "#ff9a1f"][k];
            if q[0] == h { rect(x + 0.034, y - 0.03, 0.06, 0.06, 0.012, "#d9a066"); sign(s, x + 0.045, y - 0.019, 0.038, 0.038, c); }
            if q[1] == h { plain_oval(x + 0.034, y - 0.032, 0.064, 0.064, "#ffffff"); sign(s, x + 0.047, y - 0.019, 0.038, 0.038, if this.order.contains(q[0]) { c } else { "#a9a6c0" }); } }
        let bed = this.bed_time(h); if bed < 9999 { if x < 0.7 && p.x > 0.8 { x -= 0.03; } rect(x + 0.03, y - 0.027, 0.098, 0.054, 0.02, "#22204a"); sign("moon", x + 0.036, y - 0.019, 0.036, 0.036, "star"); text("" + bed, x + 0.1, y + 0.002, 0.036, "#ffffff"); }
        let n = this.on_tile(places[h], 0.0); let name = v.people[h].name; let wide = name.len() * 0.0165 + 0.02; rect(n.x - wide / 2.0, n.y + 0.024, wide, 0.03, 0.012, "#22204ac0"); text(name, n.x, n.y + 0.04, 0.026, "#ffffff");
    }
    // What they say, over everything else
    if this.walking && this.rest > 0.0 && this.next > 0 && this.next <= this.order.len() {
        let h = this.order[this.next - 1]; let who = v.people[h]; let q = this.on_tile(places[h], 1.25); let words = this.lines[this.next - 1]; let wide = min(0.9, words.len() * 0.0225 + 0.08); let x = max(0.03, min(0.97 - wide, q.x - wide / 2.0)); let y = max(0.17, q.y - 0.12);
        rect(x, y, wide, 0.115, 0.04, paint("light")); text(who.name, x + wide / 2.0, y + 0.032, 0.032, mix(who.color, "#1b1a48", 0.45)); text(words, x + wide / 2.0, y + 0.076, fits(words, wide - 0.05, 0.042), "ink");
    }
    if this.tip != () && this.tip.house >= 0 { let p = this.on_tile(places[this.tip.house], 0.35); let r = 0.085 + 0.008 * wave(1.6, 0); ring(p.x - r, p.y - r, r * 2.0, r * 2.0, 0.012, "star"); }
}

fn draw_words() {
    draw_map_button(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 });
    badge(this.trek_name(), 0.17, 0.03, 0.3); badge(this.order.len() + " of " + this.plan.mail.len(), 0.485, 0.03, 0.24); star_badge(if this.walking { this.won } else { this.stars_left() }, 0.74, 0.03, 0.23);
    // The day: how much of it the round takes, and where dark comes
    let y = 1.215; let now = if this.walking { this.gone } else { this.minutes * 1.0 }; let whole = this.dark * 1.25;
    rect(0.03, y, 0.94, 0.2, 0.05, paint("shade")); let x = 0.13; let w = 0.7;
    rect(x, y + 0.035, w, 0.036, 0.018, "#4a4a86"); plain_rect(x + w * 0.8, y + 0.035, w * 0.2 - 0.012, 0.036, "#15143a");
    let part = min(1.0, now / whole); if part > 0.03 { rect(x, y + 0.035, w * part, 0.036, 0.018, if now > this.dark { "bad" } else { "star" }); }
    sign("sun", 0.052, y + 0.02, 0.066, 0.066, "star"); sign("moon", x + w * 0.8 - 0.024, y + 0.026, 0.05, 0.05, "#ffffff"); text("" + (now + 0.001).to_int(), 0.9, y + 0.055, 0.056, "#ffffff");
    let words = if this.walking { if this.hurry { "Off you go!" } else { "Tap to hurry" } } else if this.tip != () { this.tip.says } else if this.says_time > 0.0 { this.says } else if this.order.len() == 0 { "Tap the houses in the order you'll go" } else if this.is_whole() { counted(this.minutes, "minute") + ". Set off, or try another order" } else { "Last stop: " + this.who(this.order[this.order.len() - 1]).name + ", minute " + this.minutes };
    text(words, 0.5, y + 0.137, fits(words, 0.86, 0.047), "#ffffff");
    if this.walking { return; }
    let all = this.row(); draw_riddle_row(all, #{ hint: "good", "go": if this.is_whole() { paint("button") } else { paint("shade") } }, if this.tip != () { "hint" } else if this.is_whole() { "go" } else { "" });
    let b = spot_named(all, "go"); let ink = if this.is_whole() { "#ffffff" } else { "#ffffff50" }; let c = b.x + b.w / 2.0; rect(c - 0.036, b.y + 0.022, 0.072, 0.05, 0.01, ink); let red = if this.is_whole() { "#e8553f" } else { "#22204a" }; line(c - 0.03, b.y + 0.029, c, b.y + 0.052, 0.006, red); line(c + 0.03, b.y + 0.029, c, b.y + 0.052, 0.006, red);
}
