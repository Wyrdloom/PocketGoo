// Goo Elevator. A house in `content.houses` has floors (each with a color), how many lifts, and which floor has the garden.
// A day in `content.days` is [house, how many goos, seconds between them, how long one waits, wishes out of ten as [together,
// sleepy, flowers], a wish the third goo surely has]. Goos wait on the left of the lifts, and step out on the right. Floors count from 0 here, and from 1 on
// the screen.

fn theme() { #{ star: "gold", good: "good", button: "button", path: "path" } }
fn journey() { let names = []; for h in content("houses") { names.push(h.name); } #{ pages: names, each: 5, called: "Day", back: "Back", wild: "Extra Day", more: "Extra Days" } }
fn seats() { 4 }
fn pace() { 2.1 }
fn tall() { 13.4 }

fn start(puzzle) {
    let game = #{ v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, time: 0.0, house: #{}, look: 0, plan: [], lifts: [], goos: [], sent: 0, home: 0, stairs: 0, wished: 0, granted: 0, after: 0.0, mine: 0, won: 0, wait: 0.0, line: "", line_left: 0.0, luck: 7, touched: false, tapped: [-1, -1, 0.0] };
    game.trek.screen = "map";
    game.set_day(#{ house: content("houses")[0], look: 0, plan: content("days")[0] }, 1);
    game.tell("start");
    game
}

/* ---- Days ---- */

fn set_day(day, seed) {
    this.house = day.house; this.look = day.look; this.plan = day.plan; this.luck = seed * 6151 + 29; this.time = 0.0;
    this.lifts = []; for i in 0..day.house.lifts { this.lifts.push(#{ y: 0.0, to: [], open: 0.0, at: 0 }); }
    this.goos = []; this.sent = 0; this.home = 0; this.stairs = 0; this.wished = 0; this.granted = 0; this.after = 0.5; this.mine = 0; this.won = 0; this.party = false; this.wait = 0.0; this.line = ""; this.line_left = 0.0; this.touched = false; this.tapped = [-1, -1, 0.0];
}
fn begin(n) {
    let last = trek_last();
    if n >= 1 && n <= last { let plan = content("days")[n - 1]; this.set_day(#{ house: content("houses")[plan[0]], look: plan[0], plan: plan }, n); if n > 1 { this.tell("day" + n); } }
    else { this.set_day(if n == 0 { make_level(9, today()) } else { make_level(n) }, if n == 0 { today() } else { n }); }
}
fn make(plan) {
    let look = random(3); let house = content("houses")[look]; house.garden = 1 + random(house.floors.len() - 1);
    #{ house: house, look: look, plan: [look, (15 + plan.hard * 13).round().to_int(), [4.6, 4.8, 3.5][look] - plan.hard * 0.6, 25, [2, if look == 0 { 0 } else { 2 }, if random(2) == 0 { 2 } else { 1 }]] }
}

fn floors() { this.house.floors.len() }
fn step_up() { tall() / this.house.floors.len() }
fn shaft(i) { if this.lifts.len() == 1 { 0.0 } else { -1.2 + i * 2.4 } }

/* ---- Goos ---- */

// Halfway through a busy day, three goos come at once for the same floor, which fills a lift nicely
fn party_comes() {
    this.party = true; let n = this.floors(); let from = this.dice(n);
    for k in 0..n { let there = 0; for g in this.goos { if g.at == "wait" && g.from == from { there += 1; } } if there < 2 { break; } from = (from + 1) % n; }
    let to = (from + 1 + this.dice(n - 1)) % n;
    for k in 0..3 { this.join(from, to, ""); }
    this.tells("A party for floor " + (to + 1) + " waits on floor " + (from + 1) + "!"); sound("come");
}
fn arrive() {
    if this.party != true && this.plan[1] >= 15 && this.sent >= this.plan[1] / 2 && this.plan[1] - this.sent > 3 { this.party_comes(); return; }
    let n = this.floors(); let shares = this.plan[4]; let roll = this.dice(10); let left = this.plan[1] - this.sent;
    let wish = if this.sent < 2 { "" } else if roll < shares[0] && left >= 2 { "pal" } else if roll >= shares[0] && roll < shares[0] + shares[1] { "quiet" } else if roll >= 10 - shares[2] { "garden" } else { "" };
    // The front door is on the ground floor, so many come from there or go there
    let from = if this.dice(10) < 4 { 0 } else { this.dice(n) }; let to = if from > 0 && this.dice(10) < 4 { 0 } else { this.dice(n) };
    let garden = this.house.garden;
    // (A day that tells of a new wish has one early on)
    if this.sent == 2 && this.plan.len() > 5 { wish = this.plan[5]; }
    for k in 0..12 { if to != from && !(wish == "garden" && (to == garden || from == garden)) && !(wish == "quiet" && abs(to - from) < 2) { break; } to = this.dice(n); from = this.dice(n); }
    if to == from { to = (from + 1) % n; }
    if wish == "garden" && (to == garden || from == garden) || wish == "quiet" && abs(to - from) < 2 { wish = ""; }
    // (No more than five wait on one floor)
    let there = 0; for g in this.goos { if g.at == "wait" && g.from == from { there += 1; } } if there >= 4 { for f in 0..n { let k = 0; for g in this.goos { if g.at == "wait" && g.from == f { k += 1; } } if k < 2 && f != to { from = f; break; } } }
    this.join(from, to, wish);
    if wish == "pal" { let other = this.dice(n); for k in 0..9 { if other != to && other != from { break; } other = this.dice(n); } if other == to { other = from; } this.join(other, to, wish); let a = this.goos.len() - 1; this.goos[a].pal = this.goos[a - 1].id; this.goos[a - 1].pal = this.goos[a].id; }
    sound("come");
}
fn join(from, to, wish) {
    this.sent += 1; if wish != "" { this.wished += 1; }
    this.goos.push(#{ id: this.sent, from: from, to: to, wish: wish, had: false, pal: -1, at: "wait", x: -6.2, y: from * 1.0, lift: 0, seat: 0, left: this.plan[3] * 1.0, stops: 0, t: 0.0, kind: this.dice(12) });
}
fn mark_wish(i) { if !this.goos[i].had { this.goos[i].had = true; this.granted += 1; this.goos[i].t = 1.2; let at = this.view(this.out(this.goos[i].x), this.goos[i].y * this.step_up() + 1.0); burst(at[0], at[1], "pink", 10); sound("wish"); } }

/* ---- Riding ---- */

fn on_frame(seconds) {
    if demo() { if this.demo_trek(seconds, 9, this.trek.screen == "end") { this.time += seconds; return true; } if this.trek.screen == "play" { this.demo_ride(seconds); } }
    if this.trek.screen != "play" { this.time += seconds; return true; }
    if this.talk_frame(seconds) { this.time += seconds; return true; }
    let step = min(seconds, 0.05); this.time += step; this.line_left = max(this.line_left - step, 0.0); this.tapped[2] = max(this.tapped[2] - step, 0.0);
    this.walk(step);
    if this.won > 0 { this.wait -= step; if this.wait <= 0.0 { this.trek.screen = "end"; if this.trek.level == trek_last() { this.tell("end"); } } return true; }
    this.after -= step;
    if this.sent < this.plan[1] { if this.goos.len() == 0 { this.after = min(this.after, 0.5); } if this.after <= 0.0 { this.arrive(); this.after = this.plan[2] * 1.0; } }
    for i in 0..this.lifts.len() { this.lift_on(i, step); }
    this.finish();
    true
}
fn lift_on(i, step) {
    let l = this.lifts[i];
    if l.open > 0.0 { this.board(i); this.lifts[i].open = max(this.lifts[i].open - step, 0.0); return; }
    if l.to.len() == 0 {
        // Somebody here? Then the doors open by themselves
        for g in this.goos { if g.at == "wait" && g.from == l.at && this.riders(i) < seats() { this.lifts[i].open = 0.5; return; } }
        return;
    }
    let to = l.to[0]; let d = to - l.y; let far = pace() * step;
    if abs(d) <= far { this.lifts[i].y = to * 1.0; this.lifts[i].at = to; this.lifts[i].to.remove(0); this.stop_at(i, to); } else { this.lifts[i].y += if d > 0 { far } else { -far }; }
}
fn riders(i) { let n = 0; for g in this.goos { if g.at == "ride" && g.lift == i { n += 1; } } n }
fn stop_at(i, f) {
    this.lifts[i].open = 0.75; sound("ding"); let was = this.home;
    for k in 0..this.goos.len() {
        let g = this.goos[k]; if g.at != "ride" || g.lift != i { continue; }
        if g.wish == "garden" && f == this.house.garden { this.mark_wish(k); }
        if g.to == f { if g.wish == "quiet" && g.stops == 0 { this.mark_wish(k); } this.goos[k].at = "out"; this.goos[k].t = max(this.goos[k].t, 1.0); this.home += 1; this.lifts[i].open += 0.12; sound("home"); }
        else { this.goos[k].stops += 1; }
    }
    if this.home - was > 2 { let at = this.view(this.shaft(i), f * this.step_up() + 1.0); rise(if this.home - was == 3 { "Three at once!" } else { "All four at once!" }, limit(at[0], 0.3, 0.7), at[1], 0.06, "#4a2a90"); burst(at[0], at[1], "gold", 14); sound("wish"); }
}
fn board(i) {
    let f = this.lifts[i].at; let taken = []; for g in this.goos { if g.at == "ride" && g.lift == i { taken.push(g.seat); } }
    for k in 0..this.goos.len() {
        let g = this.goos[k]; if g.at != "wait" || g.from != f || taken.len() >= seats() { continue; }
        let seat = 0; while taken.contains(seat) { seat += 1; } taken.push(seat);
        if g.left < 5.0 { let at = this.view(this.out(g.x), f * this.step_up() + 1.0); rise("Just in time!", limit(at[0], 0.25 - beside(), 0.75 + beside()), at[1], 0.055, "#4a2a90"); }
        this.goos[k].at = "ride"; this.goos[k].lift = i; this.goos[k].seat = seat; this.lifts[i].open = max(this.lifts[i].open, 0.4); sound("hop");
        if g.pal >= 0 { for m in 0..this.goos.len() { if this.goos[m].id == g.pal && this.goos[m].at == "ride" && this.goos[m].lift == i { this.mark_wish(k); this.mark_wish(m); } } }
    }
}
fn walk(step) {
    let queue = []; queue.pad(this.floors(), 0); let i = 0; let first = this.shaft(0) - 1.75;
    while i < this.goos.len() {
        let g = this.goos[i]; let to = g.x;
        switch g.at {
            "wait" => { to = first - queue[g.from] * 0.72; queue[g.from] += 1; g.y = g.from * 1.0; if this.won == 0 { g.left -= step; if g.left <= 0.0 { g.at = "stairs"; g.t = 1.6; this.stairs += 1; sound("sigh"); this.tells(["\"My legs could do with a walk\"", "\"I'll take the stairs, then\"", "\"Stairs. How modern\""][g.id % 3]); } } }
            "ride" => { let l = this.lifts[g.lift]; to = this.shaft(g.lift) - 0.66 + g.seat * 0.44; g.y = l.y; }
            "out" => { to = 4.3; g.y = g.to * 1.0; g.t -= step * 0.6; }
            _ => { to = -6.4; g.t -= step; }
        }
        let far = (if g.at == "wait" { 3.4 } else { 4.2 }) * step; g.x += limit(to - g.x, -far, far);
        if g.at == "ride" && abs(g.x - to) > 1.6 { g.x = to; }
        if g.at == "out" && g.x >= 4.2 && g.t <= 0.0 || g.at == "stairs" && g.t <= 0.0 { this.goos.remove(i); continue; }
        if g.at != "out" && g.at != "stairs" { g.t = max(g.t - step, 0.0); }
        this.goos[i] = g; i += 1;
    }
}
fn stars_now() { let bad = this.stairs * 2 + this.lost_wishes(); if bad <= 1 { 3 } else if bad <= 5 { 2 } else { 1 } }
// Wishes that can't come true any more
fn lost_wishes() { let open = 0; for g in this.goos { if (g.at == "wait" || g.at == "ride") && g.wish != "" && !g.had { open += 1; } } this.wished - this.granted - open }
// What the next star takes
fn how_done() {
    if this.won == 3 { return if this.wished == 0 { "Nobody had to take the stairs" } else { "" + this.granted + " of " + this.wished + " wishes came true" }; }
    let missed = this.wished - this.granted;
    if this.stairs > 0 { "" + this.stairs + (if this.stairs == 1 { " goo" } else { " goos" }) + " took the stairs. None, for 3 stars" } else { "" + missed + " wishes missed. Miss 1 at most, for 3 stars" }
}
fn finish() {
    if this.home + this.stairs < this.plan[1] { return; }
    this.won = this.stars_now(); this.trek_won(this.won); this.wait = 1.7; sound("win"); fireworks(["gold", "hero", "good", "pink"], 0.4);
}
fn tells(words) { this.line = words; this.line_left = 2.6; }

/* ---- Touch and keys ---- */

fn send(i, f) {
    f = limit(f, 0, this.floors() - 1).to_int(); this.mine = i; this.touched = true; let l = this.lifts[i];
    if this.tapped[0] == i && this.tapped[1] == f && this.tapped[2] > 0.0 { return; }
    this.tapped = [i, f, 0.35];
    if l.to.contains(f) { this.lifts[i].to = l.to.filter(|a| a != f); sound("tap"); return; }
    if l.to.len() == 0 && l.at == f && l.y == f { if l.open <= 0.0 { this.lifts[i].open = 0.5; } return; }
    if l.to.len() >= 4 { sound("no"); return; }
    this.lifts[i].to.push(f); sound("tap");
}
fn on_press(x, y) {
    if this.trek.screen != "play" || this.talking() || this.won > 0 { return false; }
    let low = this.view(0.0, 0.0)[1]; let high = this.view(0.0, tall())[1]; let f = (low - y) / (low - high) * this.floors();
    if f < -0.3 || f > this.floors() + 0.2 { return false; }
    this.send(if this.lifts.len() > 1 && x >= 0.5 { 1 } else { 0 }, limit(f, 0.0, this.floors() - 0.01).floor().to_int()); "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.trek.screen != "play" { return false; }
    if this.won > 0 { return key == " " || key == "Enter"; }
    let i = this.mine; let two = this.lifts.len() > 1;
    if key == "ArrowUp" || key == "w" || key == "ArrowDown" || key == "s" {
        let l = this.lifts[i]; let from = if l.to.len() > 0 { l.to[l.to.len() - 1] } else { l.at }; let to = limit(from + if key == "ArrowUp" || key == "w" { 1 } else { -1 }, 0, this.floors() - 1).to_int();
        this.touched = true; if to != from { this.lifts[i].to = [to]; sound("tap"); } return true;
    }
    if key == "ArrowLeft" || key == "a" { this.mine = 0; return true; }
    if key == "ArrowRight" || key == "d" { if two { this.mine = 1; } return true; }
    if key == " " || key == "Enter" { if two { this.mine = 1 - i; sound("tap"); } return true; }
    if key == "m" { this.open_trek(); return true; }
    if "12345678".contains(key) { let f = parse_int(key) - 1; if f < this.floors() { this.send(i, f); } return true; }
    false
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    if this.won > 0 { return []; }
    [#{ id: "map", x: if beside() > 0.0 { 0.02 - beside() } else { 0.03 }, y: 0.03, w: 0.12, h: 0.1, label: "Open the map" }]
}
fn on_spot(id) { if this.talk_spot(id) { return "keep"; } if this.trek.screen == "play" && id == "map" { sound("tap"); this.open_trek(); return "keep"; } this.trek_spot(id) }
fn status() { "" }
fn finished() { false }
fn share() { if this.trek.screen != "end" { return ""; } let line = ""; for i in 0..3 { line += if i < this.won { "⭐" } else { "▫️" }; } "Goo Elevator, " + this.trek_name() + "\n" + line + " " + counted(this.home, "ride") + ", " + this.granted + " of " + this.wished + " wishes" }

/* ---- A demo ---- */

// Each lift that stands still goes where it's worth the most: a wish first, then whoever has waited longest
fn demo_ride(seconds) {
    if this.won > 0 { return; }
    if this.auto.rest == () { this.auto.rest = [0.0, 0.0]; }
    for i in 0..this.lifts.len() {
        let l = this.lifts[i];
        if l.to.len() > 0 || l.open > 0.0 { this.auto.rest[i] = 0.0; continue; }
        this.auto.rest[i] += seconds;
        if this.auto.rest[i] < 0.3 { continue; }
        this.auto.rest[i] = 0.0;
        let to = this.demo_next(i); if to >= 0 { this.send(i, to); }
    }
}
fn demo_next(i) {
    let at = this.lifts[i].at; let aboard = []; let taken = []; let best = -99.0; let to = -1; let by_id = #{};
    for g in this.goos { by_id["" + g.id] = g; if g.at == "ride" && g.lift == i { aboard.push(g); } }
    for k in 0..this.lifts.len() { if k != i { taken += this.lifts[k].to; } }
    for g in aboard { if g.wish == "quiet" && !g.had && g.stops == 0 { return g.to; } }
    let ways = [];
    for g in aboard {
        let friend = by_id["" + g.pal];
        if g.wish == "garden" && !g.had { ways.push([this.house.garden, 1.6]); }
        else if g.wish == "pal" && !g.had && aboard.len() < 4 && friend != () && friend.at == "wait" { ways.push([friend.from, 3.0]); }
        else { let same = 0; for o in aboard { if o.to == g.to { same += 1; } } ways.push([g.to, 1.5 + same * 0.3]); }
    }
    if aboard.len() < 4 { for g in this.goos {
        if g.at != "wait" || taken.contains(g.from) { continue; }
        let tired = 1.0 - g.left / this.plan[3]; let friend = by_id["" + g.pal];
        // (A heart whose friend is in the other lift can wait for that one)
        if !g.had && friend != () && friend.at == "ride" && friend.lift != i && tired < 0.7 { continue; }
        ways.push([g.from, 1.0 + tired * 3.0 - if g.wish == "quiet" && aboard.len() > 0 { 1.0 } else { 0.0 }]);
    } }
    for w in ways { let worth = w[1] - abs(w[0] - at) * 0.32; if w[0] != at && worth > best { best = worth; to = w[0]; } }
    to
}

/* ---- Drawing ---- */

// On a wide screen the halls are longer, so the house fills it, and what's over it goes to its sides. How far the screen
// goes on beside the view, or 0 when there's too little for that
fn beside() { let b = spare()[0]; if b < 0.5 { 0.0 } else { min(b, 1.3) } }
fn seen_wide() { if beside() > 0.0 { 9.3 } else { 10.9 } }
// How many times as long the halls are
fn long() { let b = beside(); if b == 0.0 { 1.0 } else { limit(((0.5 + b - 0.36) * seen_wide() - 1.2) / 4.0, 1.0, 2.6) } }
// Where a place in the hall is seen: what's at the lifts stays, and the rest lies farther out
fn out(x) { this.out_by(x, long()) }
fn out_by(x, k) { let edge = this.shaft(this.lifts.len() - 1) + 1.1; if abs(x) <= edge { x } else if x > 0 { edge + (x - edge) * k } else { -edge + (x + edge) * k } }
fn set_view() { let w = seen_wide(); let up = if w < 10.0 { 6.75 } else { 7.35 }; camera_flat(0.0, up + 3.85, 20.0, 0.0, up, 0.0, w); }
// Goos are as large as their floor has room for
fn goo_size() { limit(this.step_up() * 0.54, 0.9, 1.15) }
fn view(x, y) { set_view(); let at = on_screen(x, y, 0.6); if at == () { [0.5, 0.5] } else { [at.x, at.y] } }
fn floor_color(f) { this.house.floors[f] }

fn draw_house() {
    let n = this.floors(); let h = this.step_up(); let night = this.look == 2; let garden = this.house.garden;
    sunlight(-0.28, 0.3, 0.9, if night { 0.86 } else { 1.0 });
    if !night { sky(["#4aa6f0", "#ff9f7a"][this.look], ["#e4f5ff", "#fff0cf"][this.look]); }
    let k = long(); let half = this.out_by(5.15, k); let named = "house " + this.look + " " + garden + " " + (k * 20.0).round().to_int();
    if model(named) {
        let edge = ["#f7f1ff", "#fff3e0", "#dfe6ff"][this.look]; let trim = ["#7a5cc8", "#e0564e", "#3a56b0"][this.look];
        let fx = this.out_by(if this.lifts.len() > 1 { 3.08 } else { 2.7 }, k); let door = half - 0.8; let glass = this.out_by(-3.6, k); let lamps = if k > 1.3 { [this.out_by(-1.95, k), this.out_by(3.7, k), this.out_by(-4.7, k)] } else { [-1.95] };
        for f in 0..n {
            let y = f * h; let c = this.floor_color(f); let wall = mix(c, "#ffffff", 0.3); let low = mix(c, "#1d2a50", 0.22);
            // (The wall stops at both sides of the door, and goes on over it)
            let l = -half; let r = door - 0.52; let e = door + 0.52; let top = h * 0.72;
            put_box((l + r) / 2.0, y + h / 2.0, -1.15, r - l, h, 0.3, wall); put_box((e + half) / 2.0, y + h / 2.0, -1.15, half - e, h, 0.3, wall); put_box(door, y + (top + h) / 2.0, -1.15, 1.06, h - top, 0.3, wall);
            put_box(0, y - 0.03, 0.1, half * 2.0, 0.16, 2.6, edge); put_box(0, y - 0.03, 1.4, half * 2.0, 0.07, 0.04, "#ffc83d");
            // (Striped paper over a paneled foot, and a carpet along the hall)
            for k in 0..((half * 2.0 - 0.7) / 0.6).to_int() + 1 { let x = -half + 0.35 + k * 0.6; if abs(x - door) > 0.7 { put_box(x, y + h * 0.66, -0.995, 0.26, h * 0.64, 0.02, mix(wall, "#ffffff", 0.22)); } }
            put_box((l + r) / 2.0, y + h * 0.18, -0.97, r - l, h * 0.32, 0.06, low); for k in 0..((half * 2.0 - 0.7) / 0.96).to_int() + 1 { let x = -half + 0.35 + k * 0.96; if x < r - 0.35 { put_box(x, y + h * 0.18, -0.93, 0.8, h * 0.2, 0.05, mix(c, "#1d2a50", 0.1), 0.02); } } put_box((l + r) / 2.0, y + h * 0.35, -0.94, r - l, 0.07, 0.12, edge, 0.02);
            put_box(0, y + 0.055, 0.35, half * 2.0 - 0.1, 0.03, 1.5, mix(trim, c, 0.35)); for z in [-0.33, 1.03] { put_box(0, y + 0.06, z, half * 2.0 - 0.1, 0.035, 0.09, "#ffd98a"); }
            // A picture, and a lamp that hangs over the hall
            let px = if this.lifts.len() > 1 { 0.0 } else { this.out_by(1.78, min(k, 1.5)) }; put_box(px, y + h * 0.58, -0.95, 0.56, h * 0.32, 0.08, "#ffc83d", 0.03); put_box(px, y + h * 0.58, -0.91, 0.42, h * 0.32 - 0.14, 0.06, ["#5fc8ff", "#ffe0a0", "#c8b4ff", "#a8ecc0"][f % 4]); // (A sun over hills, a sailing boat, or a goo's portrait)
            let my = y + h * 0.58; let ph = h * 0.32 - 0.14; switch f % 3 {
                0 => { put_egg(px + 0.1, my + ph * 0.22, -0.885, 0.12, 0.12, 0.03, "#ffd84a"); put_egg(px - 0.09, my - ph * 0.32, -0.885, 0.24, ph * 0.4, 0.03, "#4fb84a"); put_egg(px + 0.09, my - ph * 0.36, -0.88, 0.22, ph * 0.3, 0.03, "#8fe08a"); }
                1 => { put_box(px, my - ph * 0.34, -0.885, 0.42, ph * 0.3, 0.03, "#3a7fd8"); solid_can(#{ x: px + 0.02, y: my + ph * 0.06, z: -0.885, w: 0.2, h: ph * 0.5, d: 0.03, top: 0, color: "#ffffff" }); put_egg(px, my - ph * 0.22, -0.875, 0.25, 0.08, 0.03, "#ff6f6f"); }
                _ => { put_egg(px, my - ph * 0.08, -0.885, 0.25, ph * 0.72, 0.04, "#ff8a5a"); for s in [-1, 1] { put_egg(px + s * 0.05, my, -0.865, 0.05, 0.07, 0.02, "#2b2340"); } }
            }
            for lx in lamps { put_rod(lx, y + h - 0.25, 0.0, 0.03, 0.46, "#5a6088", 0, 0); solid_can(#{ x: lx, y: y + h - 0.48, z: 0.0, w: 0.46, h: 0.16, top: 0.4, round: 0.03, color: trim }); put_lamp(lx, y + h - 0.57, 0.0, 0.2, "#fff0b0"); }
            // A door to step out at, a window, and what makes each floor its own
            for s in [-1, 1] { put_box(door + s * 0.52, y + top / 2.0, -1.06, 0.1, top, 0.42, edge, 0.03); } put_box(door, y + top, -1.06, 1.14, 0.1, 0.42, edge, 0.03);
            // (The room behind the door: its floor, its walls, and a shelf under a lit lamp)
            put_box(door, y + 0.02, -1.75, 1.3, 0.06, 0.95, mix(trim, "#ffffff", 0.35)); put_box(door, y + h * 0.42, -2.2, 1.4, h * 0.84, 0.08, mix(c, "#ffe9b0", 0.55)); for s in [-1, 1] { put_box(door + s * 0.64, y + h * 0.42, -1.75, 0.08, h * 0.84, 0.95, mix(c, "#1d2a50", 0.16)); }
            put_box(door + 0.05, y + h * 0.3, -2.06, 0.7, 0.07, 0.22, edge, 0.02); put_lamp(door + 0.24, y + h * 0.42, -2.04, 0.2, "#fff0b0"); put_box(door - 0.14, y + h * 0.36, -2.06, 0.16, 0.2, 0.14, trim, 0.03);
            if f == garden { for k in 0..5 {
                // Pots with a rim, a bush of leaves, and a flower with petals
                let x = fx - 0.7 + k * 0.36; let c = ["#ff7ab0", "#ffd84a", "#ffffff"][k % 3]; stand_can(x, y + 0.05, -0.55, 0.28, 0.22, 1.2, "#d86a4a"); put_can(x, y + 0.27, -0.55, 0.36, 0.07, "#ee8a66"); for q in 0..5 { let a = (q - 2) * 0.62; solid_ball(#{ x: x + sin(a) * 0.14, y: y + 0.36 + cos(a) * 0.13, z: -0.52, w: 0.11, h: 0.34, d: 0.08, roll: a.to_degrees(), color: if q % 2 == 0 { "#4fb84a" } else { "#6fd06a" } }); }
                for q in 0..5 { let a = q * 1.2566; put_egg(x + sin(a) * 0.08, y + 0.72 + cos(a) * 0.08, -0.45, 0.12, 0.12, 0.06, c); } put_ball(x, y + 0.72, -0.42, 0.09, "#ff9a3a"); } }
            else if f == 0 {
                // The front desk: panels, a wide top, a bell, a lamp, and keys on hooks behind it
                put_box(fx, y + 0.35, -0.55, 1.5, 0.6, 0.5, trim, 0.05); put_box(fx, y + 0.09, -0.53, 1.58, 0.1, 0.56, edge, 0.03); for q in -1..2 { put_box(fx + q * 0.48, y + 0.38, -0.29, 0.4, 0.36, 0.05, mix(trim, "#ffffff", 0.25), 0.03); } put_box(fx, y + 0.68, -0.52, 1.65, 0.1, 0.62, edge, 0.04);
                put_can(fx + 0.4, y + 0.75, -0.42, 0.26, 0.05, "#5a6088"); solid_ball(#{ x: fx + 0.4, y: y + 0.77, z: -0.42, w: 0.23, h: 0.2, color: "#ffd84a" }); put_ball(fx + 0.4, y + 0.89, -0.42, 0.06, "#ffffff"); put_can(fx - 0.5, y + 0.76, -0.5, 0.2, 0.05, "#ffc83d"); put_can(fx - 0.5, y + 0.9, -0.5, 0.05, 0.26, "#ffc83d"); solid_can(#{ x: fx - 0.5, y: y + 1.07, z: -0.5, w: 0.36, h: 0.2, top: 0.55, color: "#3fae8a" });
                put_box(fx - 0.02, y + 0.75, -0.4, 0.34, 0.05, 0.24, "#fff7e6", 0.015); }
            else if f % 3 == 1 {
                // A sofa: two plump cushions to sit on, two to lean on, rolled arms, feet, and pillows
                let soft = mix(trim, "#ffffff", 0.2); put_box(fx, y + 0.27, -0.6, 1.5, 0.24, 0.66, trim, 0.06); put_box(fx, y + 0.68, -0.88, 1.52, 0.66, 0.24, trim, 0.11);
                for s in [-1, 1] { put_box(fx + s * 0.33, y + 0.45, -0.5, 0.65, 0.2, 0.62, soft, 0.08); put_box(fx + s * 0.33, y + 0.76, -0.74, 0.62, 0.44, 0.18, soft, 0.08); put_ball(fx + s * 0.33, y + 0.78, -0.64, 0.06, "#ffd98a"); put_box(fx + s * 0.76, y + 0.42, -0.52, 0.2, 0.46, 0.72, trim, 0.06); solid_can(#{ x: fx + s * 0.77, y: y + 0.66, z: -0.5, w: 0.27, h: 0.76, tilt: 90, round: 0.05, color: soft }); solid_can(#{ x: fx + s * 0.77, y: y + 0.66, z: -0.12, w: 0.14, h: 0.03, tilt: 90, color: "#ffd98a" }); put_can(fx + s * 0.66, y + 0.1, -0.32, 0.09, 0.12, "#ffc83d");
                    solid_block(#{ x: fx + s * 0.46, y: y + 0.68, z: -0.44, w: 0.32, h: 0.32, d: 0.14, round: 0.07, roll: s * 38, color: if s > 0 { "#ffd84a" } else { "#ff8ab0" } }); } }
            else if f % 3 == 2 {
                // A bookcase: open shelves, books of many heights with bands, one that leans, a globe, and a small plant on top
                let wood = mix(trim, "#ffffff", 0.35); put_box(fx, y + 0.64, -0.92, 1.4, 1.14, 0.12, mix(wood, "#1d2a50", 0.45)); for s in [-1, 1] { put_box(fx + s * 0.69, y + 0.64, -0.76, 0.09, 1.18, 0.44, wood, 0.02); } for r in 0..3 { put_box(fx, y + 0.1 + r * 0.55, -0.75, 1.46, 0.09, 0.46, wood, 0.02); }
                for r in 0..2 { for k in 0..7 { if r == 1 && k > 4 { continue; } let tall = 0.3 + luck(k * 3 + r * 5 + f) * 0.12; let c = ["#ff6f6f", "#ffd84a", "#5fc8ff", "#8fe08a", "#c8a0ff"][(k + r * 2 + f) % 5]; let x = fx - 0.56 + k * 0.155; let lean = if k == 6 || r == 1 && k == 4 { 12 } else { 0 }; solid_block(#{ x: x + lean * 0.002, y: y + 0.15 + r * 0.55 + tall / 2.0, z: -0.72, w: 0.135, h: tall, d: 0.32, round: 0.015, roll: -lean, color: c }); put_box(x, y + 0.24 + r * 0.55, -0.555, 0.12, 0.04, 0.02, "#fff7e6"); } }
                put_can(fx + 0.42, y + 0.72, -0.7, 0.2, 0.05, "#ffc83d"); put_ball(fx + 0.42, y + 0.89, -0.7, 0.27, "#4fa8e8"); put_egg(fx + 0.38, y + 0.92, -0.58, 0.13, 0.12, 0.06, "#6fd06a"); }
            else {
                // A tall plant: long leaves that hang over the rim of a striped pot
                stand_can(fx, y + 0.05, -0.6, 0.44, 0.38, 1.25, edge); put_can(fx, y + 0.43, -0.6, 0.62, 0.09, mix(edge, "#ffffff", 0.35)); put_can(fx, y + 0.24, -0.6, 0.53, 0.06, "#ffd98a");
                for q in 0..9 { let a = (q - 4) * 0.33; let far = 0.36 + (q % 2) * 0.12; solid_ball(#{ x: fx + sin(a) * far * 1.1, y: y + 0.5 + cos(a) * far, z: -0.6 + (if q % 2 == 0 { 0.1 } else { -0.05 }), w: 0.2, h: 0.72, d: 0.09, roll: a.to_degrees() * 1.15, color: if q % 2 == 0 { "#4fb84a" } else { "#6fd06a" } }); solid_ball(#{ x: fx + sin(a) * far * 1.1, y: y + 0.5 + cos(a) * far, z: -0.57 + (if q % 2 == 0 { 0.1 } else { -0.05 }), w: 0.03, h: 0.62, d: 0.06, roll: a.to_degrees() * 1.15, color: "#c4f2a4" }); } }
            for gx in if k > 1.6 { [glass - 1.9, glass + 1.5, fx + 2.6] } else { [glass] } {
            put_box(gx, y + h * 0.5, -0.94, 1.3, h * 0.5, 0.1, edge, 0.04); put_box(gx, y + h * 0.5, -0.9, 1.1, h * 0.5 - 0.2, 0.08, if night { "#2f438f" } else { "#8fd8ff" }, 0.02); put_box(gx, y + h * 0.5, -0.86, 0.06, h * 0.5 - 0.2, 0.05, edge); put_box(gx, y + h * 0.5, -0.86, 1.1, 0.05, 0.05, edge);
            for s in [-1, 1] { put_box(gx + s * 0.68, y + h * 0.49, -0.82, 0.3, h * 0.5, 0.14, trim, 0.06); put_box(gx + s * 0.7, y + h * 0.42, -0.76, 0.34, 0.06, 0.12, "#ffd98a", 0.02); } put_rod(gx, y + h * 0.77, -0.78, 0.07, 1.9, "#ffc83d", 0, 90);
            }
        }
        for i in 0..this.lifts.len() { let x = this.shaft(i); put_box(x, tall() / 2.0, -0.92, 2.1, tall(), 0.12, "#2c3560"); for s in [-1, 1] { put_box(x + s * 1.06, tall() / 2.0, -0.5, 0.12, tall(), 0.9, trim, 0.03); put_can(x + s * 0.8, tall() / 2.0, -0.8, 0.07, tall(), "#8a94b8"); } for f in 0..n { put_box(x, f * h + h - 0.16, 0.0, 2.24, 0.22, 0.24, trim, 0.04); put_box(x, f * h + h - 0.27, 0.08, 1.98, 0.05, 0.14, "#ffc83d", 0.02); put_lamp(x, f * h + h - 0.16, 0.14, 0.13, "#ffe9a0"); } }
        for s in [-1, 1] { put_box(s * (half + 0.05), tall() / 2.0, 0.1, 0.24, tall(), 2.6, trim); }
        put_box(0, tall() + 0.12, 0.1, half * 2.0 + 0.5, 0.3, 2.9, trim, 0.08); for k in 0..((half * 2.0 - 0.7) / 1.2).to_int() + 1 { put_ball(-half + 0.35 + k * 1.2, tall() + 0.34, 1.2, 0.34, edge); }
        end_model();
    }
    solid_model(named, #{ x: 0, y: 0, z: 0 });
    if night {
        if model("night") { put_box(0, 8, -4.2, 40, 60, 0.2, "#1f2a66"); for k in 0..60 { put_lamp((luck(k * 3 + 1) - 0.5) * 24.0, 8.0 + luck(k * 5 + 2) * 16.0, -4.0, 0.05 + luck(k) * 0.07, "#fff6d0"); }  end_model(); }
        solid_model("night", #{ x: 0, y: 0, z: 0 });
        // The moon, where nothing hides it
        if long() > 1.2 { put_lamp(half + 2.4, 12.4, -4.0, 1.3, "#ffe9a0"); } else { put_lamp(4.2, 13.6, -4.0, 0.9, "#ffe9a0"); }
    }
    solid_block(#{ x: 0, y: -3.1, z: 0, w: 64, h: 6.0, d: 8, color: if night { "#3f6a7a" } else { "#79c653" }, look: "grass" });
}
// Each floor's door, which swings open while somebody goes in
fn draw_floor_doors() {
    let h = this.step_up(); let x = this.out_by(5.15, long()) - 0.8; let goes = []; goes.pad(this.floors(), 0.0); for g in this.goos { if g.at == "out" && g.x > 2.6 { goes[g.to] = 1.0; } }
    for f in 0..this.floors() {
        let c = this.floor_color(f); let name = "floor door " + f + " " + this.look + " " + c + " " + h;
        if model(name) { let wood = mix(c, "#1d2a50", 0.38); let tall = h * 0.72 - 0.08; put_box(0.46, tall / 2.0, 0, 0.92, tall, 0.09, wood, 0.03); for q in 0..2 { put_box(0.46, tall * (0.27 + q * 0.46), 0.045, 0.66, tall * 0.34, 0.04, mix(wood, "#ffffff", 0.16), 0.02); } put_ball(0.8, tall * 0.48, 0.09, 0.1, "#ffd84a"); end_model(); }
        solid_model(name, #{ x: x - 0.46, y: f * h + 0.05, z: -0.93, turn: glide("floor door" + f, goes[f] * -104.0) });
    }
}
fn draw_lift(i) {
    let l = this.lifts[i]; let h = this.step_up(); let x = this.shaft(i); let y = l.y * h; let c = if this.lifts.len() > 1 && this.mine == i { "#ffd84a" } else { "#ffe9a0" };
    solid_block(#{ x: x, y: y + 0.07, z: 0.0, w: 1.94, h: 0.14, d: 1.5, round: 0.04, color: c }); solid_block(#{ x: x, y: y + h * 0.8, z: 0.0, w: 1.94, h: 0.14, d: 1.5, round: 0.04, color: c });
    solid_block(#{ x: x, y: y + h * 0.43, z: -0.72, w: 1.86, h: h * 0.74, d: 0.06, color: "#d8536a" });
    solid_block(#{ x: x, y: y + h * 0.27, z: -0.67, w: 1.86, h: h * 0.38, d: 0.05, color: "#a83a56" }); solid_block(#{ x: x, y: y + h * 0.47, z: -0.64, w: 1.86, h: 0.07, d: 0.08, round: 0.02, color: c }); solid_block(#{ x: x, y: y + h * 0.62, z: -0.66, w: 0.8, h: h * 0.22, d: 0.05, round: 0.03, color: "#cfeaff" });
    solid_can(#{ x: x, y: y + h * 0.74, z: 0.1, w: 0.5, h: 0.05, color: "#fff3c0", look: "glow" });
    for s in [-1, 1] { solid_block(#{ x: x + s * 0.93, y: y + h * 0.43, z: 0.68, w: 0.09, h: h * 0.74, d: 0.09, color: c }); }
    solid_can(#{ x: x, y: (y + h * 0.8 + tall()) / 2.0, z: -0.3, w: 0.06, h: max(tall() - y - h * 0.8, 0.02), color: "#aab2cc" });
    // A gate that slides aside
    let open = glide("gate" + i, if l.open > 0.0 { 1.0 } else { 0.0 });
    for k in 0..5 { let far = x - 0.8 + k * 0.4 * (1.0 - open * 0.9); solid_block(#{ x: far, y: y + h * 0.27, z: 0.72, w: 0.05, h: h * 0.4, d: 0.05, color: "#c89a3a" }); }
}
fn goo_colors() { ["#ff8fb8", "#ffc04a", "#8fe08a", "#b48cff", "#ff8a5a", "#5fd8d0", "#f0e060", "#ff9ae0", "#9ab8ff", "#c8e06a", "#e8a07a", "#d0d8f0"] }
fn draw_goo(g) {
    let h = this.step_up(); let size = this.goo_size(); let looks = [["bow"], ["top_hat", "monocle"], ["sprout"], ["glasses"], ["fox_ears", "fox_tail"], ["beanie"], ["party_hat"], ["bunny_ears"], ["scarf"], ["straw_hat"], ["moustache"], ["headphones"]];
    let mood = if g.at == "out" { "joy" } else if g.at == "stairs" { "angry" } else if g.wish == "quiet" { "sleepy" } else if g.at == "wait" && g.left < 9.0 { "worried" } else if g.t > 0.0 { "joy" } else { "happy" };
    let turn = if g.at == "out" { if g.x > 4.1 { 180 } else { 60 } } else if g.at == "stairs" { -70 } else if g.at == "wait" { 25 } else { 0 };
    solid_goo(#{ name: "rider" + g.id, x: if g.at == "ride" { this.shaft(g.lift) + (g.x - this.shaft(g.lift)) * size } else { this.out(g.x) }, y: g.y * h + if g.at == "ride" { 0.14 } else { 0.05 } + if g.at == "wait" && g.left < 9.0 { max(wave(9.0, g.id), 0.0) * 0.1 } else { 0.0 }, z: if g.at == "ride" { [-0.2, 0.3][g.seat % 2] } else { 0.55 + (g.id % 2) * 0.25 - if g.at == "out" { glide("in" + g.id, if g.x > 3.7 { 2.3 } else { 0.0 }) } else { 0.0 } }, size: size, color: goo_colors()[g.kind], mood: mood, wears: looks[g.kind], turn: turn });
}
fn wish_sign(w) { switch w { "pal" => "heart", "quiet" => "moon", _ => "flower" } }
fn wish_color(w) { switch w { "pal" => "#ff6f9f", "quiet" => "#8fa8ff", _ => "#ff9f3a" } }
// Where somebody's going, over their head: the floor's number in its color, with a wish beside it
fn draw_bubble(g) {
    if g.at != "wait" && g.at != "ride" { return; }
    let h = this.step_up(); let up = this.goo_size() * 1.12 + 0.36 + if g.at == "ride" { g.seat % 2 * 0.3 } else { 0.0 }; let at = this.view(if g.at == "ride" { g.x } else { this.out(g.x) }, g.y * h + min(up, h - 0.12)); let x = at[0]; let y = at[1]; let s = (if g.at == "ride" { 0.046 } else { 0.056 }) * if beside() > 0.0 { 1.25 } else { 1.0 };
    if x < 0.02 - beside() { return; }
    let c = this.floor_color(g.to);
    rect(x - s / 2.0 - 0.004, y - s / 2.0 - 0.004, s + 0.008, s + 0.008, 0.016, "light"); rect(x - s / 2.0, y - s / 2.0, s, s, 0.013, mix(c, "#1d2a50", 0.3)); text("" + (g.to + 1), x, y, s * 0.8, "light");
    if g.wish != "" && !g.had { let w = s * 0.72; plain_oval(x + s * 0.2, y - s * 0.95, w, w, "light"); sign(wish_sign(g.wish), x + s * 0.2 + w * 0.17, y - s * 0.95 + w * 0.17, w * 0.66, w * 0.66, wish_color(g.wish)); }
    if g.at == "wait" { let k = limit(g.left / this.plan[3], 0.0, 1.0); if k < 0.75 { let w = 0.056; plain_rect(x - w / 2.0, y + s / 2.0 + 0.007, w, 0.009, "#1d2a50"); plain_rect(x - w / 2.0, y + s / 2.0 + 0.007, w * k, 0.009, if k < 0.3 { "bad" } else { "gold" }); } if g.left < 9.0 { let r = 0.045 + wave(8.0, g.id) * 0.004; ring(x - r, y - r, r * 2.0, r * 2.0, 0.007, "bad"); } }
}
fn draw_plates() {
    let h = this.step_up(); let wanted = []; wanted.pad(this.floors(), false); for g in this.goos { if g.at == "ride" { wanted[g.to] = true; } }
    for f in 0..this.floors() {
        let at = this.view(5.05, f * h + h * 0.62); let r = 0.034; let x = if beside() > 0.0 { this.view(this.out(5.15) + 0.2, 0.0)[0] + 0.05 } else { 0.955 }; let y = at[1]; let c = this.floor_color(f);
        if wanted[f] { glow(x - r * 1.5, y - r * 1.5, r * 3.0, r * 3.0, r, "gold"); }
        plain_oval(x - r - 0.005, y - r - 0.005, r * 2.0 + 0.01, r * 2.0 + 0.01, if wanted[f] { "gold" } else { "light" }); plain_oval(x - r, y - r, r * 2.0, r * 2.0, mix(c, "#1d2a50", 0.3)); text("" + (f + 1), x, y, 0.045, "light");
        if f == this.house.garden { sign("flower", x - 0.02, y + r + 0.004, 0.04, 0.04, "#ff9f3a"); }
    }
    for i in 0..this.lifts.len() {
        let l = this.lifts[i]; let k = 0; let x = this.view(this.shaft(i), 0.0)[0]; let was = this.view(0.0, l.y * h + h * 0.4)[1];
        for f in l.to { k += 1; let y = this.view(0.0, f * h + h * 0.4)[1]; let r = 0.028; line(x, was, x, y, 0.006, fade("gold", 0.7)); was = y; if abs(l.y - f) > 0.45 { plain_oval(x - r, y - r, r * 2.0, r * 2.0, "gold"); text("" + k, x, y, 0.038, "ink"); } }
    }
}
fn draw_top() {
    // (At the left end of a wide screen, one under the other)
    let b = beside(); let a = if b > 0.0 { 0.02 - b } else { 0.03 };
    rect(a, 0.03, 0.12, 0.1, 0.035, paint("shade")); for i in 0..3 { rect(a + 0.03, 0.056 + i * 0.019, 0.06, 0.01, 0.005, "light"); }
    if b > 0.0 { badge(this.trek_name(), a, 0.15, 0.3); badge("check", "good", "" + this.home + "/" + this.plan[1], a, 0.255, 0.225); star_badge(this.stars_now(), a, 0.36, 0.245); }
    else { badge(this.trek_name(), 0.17, 0.037, 0.3); badge("check", "good", "" + this.home + "/" + this.plan[1], 0.485, 0.037, 0.225); star_badge(this.stars_now(), 0.725, 0.037, 0.245); }
    if this.line_left > 0.0 { lines_in_pill(this.line, 0.185); }
    else if this.trek.level == 1 && !this.touched && this.goos.len() > 0 { let g = this.goos[0]; hint(if g.at == "wait" { "Tap floor " + (g.from + 1) + " to pick somebody up" } else { "Now tap floor " + (g.to + 1) }, 0.185); }
    else if this.trek.level == 1 && this.home == 0 && this.goos.len() > 0 && this.goos[0].at == "ride" { hint("Now tap floor " + (this.goos[0].to + 1), 0.185); }
}
fn draw() {
    set_view(); this.draw_house();
    this.draw_floor_doors(); for i in 0..this.lifts.len() { this.draw_lift(i); }
    if this.on_map() { plain_rect(-1.6, -0.6, 4.2, 2.8, "#12204a90"); if this.talking() { this.draw_talk(); return; } this.draw_trek(); return; }
    for g in this.goos { this.draw_goo(g); }
    if this.trek.screen == "end" { this.draw_trek_end(#{ title: ["Everybody's Home!", "A Good Day!", "Top Floor Service!"][this.won - 1], good: true, stars: this.won, goo: "hero", wears: ["bow_tie"], says: this.how_done() }); this.draw_talk(); return; }
    if this.talking() { this.draw_talk(); return; }
    for g in this.goos { this.draw_bubble(g); }
    this.draw_plates(); this.draw_top();
}
