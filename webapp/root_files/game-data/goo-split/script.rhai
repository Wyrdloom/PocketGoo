// Goo Split. A room is rows of letters: # wall, @ a goo, X the way out, 1 to 3 cracks for that size, a to c buttons and A to C
// their doors, o and O stones of 2 and 3, ^ < > wind, * strong wind, s moss, ( and ) the pans of a scale, and U R Y V G N
// curtains of a color. `way` is a way out of it, worked out beforehand: steps of two letters, the goo (counted by its square)
// and r, l, u, d, or how much of it stays on the left of a cut. `par` is how many moves a person needs for that.
//
// `hall` is the room as the rules at the end of this script have it, `at` the position in it, and `ids` which goo is which.
// `now` is the same to draw, and `film` what's still to be shown of the last move. `past` has every move, for undo without end.
// `left` is how many steps there are to the way out: -1 when there's none, and -2 while it's worked out.

fn start(puzzle) {
    let game = #{ v: 1, phase: "play", trek: new_trek(), plan: (), hall: (), at: [], ids: [], now: (), quick: 4, frame: 0.02, film: [], past: [], moves: 0, walker: -1, pick: 0, left: -2, tip: (), wants: false, all: false, cam_x: 0.0, cam_y: (), cam_wide: (), peek: 0.0, cam_free: false, press: (), time: 0.0, wait: 0.0, talk: [], said: 0, told: [] };
    game.open_room(first_level());
    game.open_trek();
    if first_level() == 1 { game.tell("l1"); }
    game
}

fn theme() { #{ button: "button", panel: "panel" } }
fn journey() { let pages = []; for l in content("lands") { pages.push(l.name); } #{ pages: pages, each: 10, called: "Room", wild: "Spare room", more: "More rooms", daily: false, back: "Back" } }
fn trek_names(page) { let all = []; for l in content("levels").extract(page * 10, 10) { all.push(l.name); } all }
// The four lands take turns after the last one
fn land_of(n) { if n <= trek_last() { trek_page(n) } else { this.plan.land ?? 0 } }
fn high() { this.plan.rows.len() }
fn wide() { this.plan.rows[0].len() }

/* ---- Rooms from the level maker ---- */

fn mirrored(rows) {
    let all = [];
    for row in rows {
        let line = "";
        for letter in row { line = switch letter { '<' => ">", '>' => "<", '(' => ")", ')' => "(", _ => "" + letter } + line; }
        all.push(line);
    }
    all
}
fn side_by_side(parts) { let all = parts[0]; for i in 1..parts.len() { for r in 0..all.len() { all[r] += parts[i][r]; } } all }
fn column(letters, low) { let all = []; for i in 0..7 { all.push(if i < 5 { letters } else { low }); } all }

// Puts a room together from its recipe in `mill`: chambers in a row, or on two floors with a way down or up between them.
// (Every recipe has its way out worked out, so nobody waits for that, and none is a dead end)
fn make(plan) {
    let mill = content("mill");
    let one = mill[(plan.number - trek_last() - 1) % mill.len()];
    let chambers = content("chambers");
    let next = 0; let floors = [];
    for names in [one.top, one.low] {
        let parts = [];
        for name in names {
            let rows = chambers[name];
            let holds = false;
            for row in rows { if row.contains("a") || row.contains("A") { holds = true; } }
            if holds {
                for r in 0..rows.len() { let row = rows[r]; row.replace("a", ["a", "b", "c"][next]); row.replace("A", ["A", "B", "C"][next]); rows[r] = row; }
                next += 1;
            }
            parts.push(rows);
        }
        floors.push(parts);
    }
    let first = chambers[if one.sizes.len() == 1 { "start" } else { "start2" }];
    let last = chambers["end"];
    let rows = [];
    if one.link == "flat" { rows = side_by_side([first] + floors[0] + [last]); } else {
        let top = (); let low = ();
        if one.link == "drop" {
            top = side_by_side([first] + floors[0] + [column("...", "#..")]);
            low = mirrored(side_by_side([column("....", "####")] + floors[1] + [last]));
        } else {
            let up = switch one.link { "wind" => "^", "gust" => "*", _ => "s" };
            top = mirrored(side_by_side([column("." + up + ".", "#" + up + "#")] + floors[1] + [last]));
            low = side_by_side([first] + floors[0] + [column("." + up + "#", "###")]);
        }
        let w = max(top[0].len(), low[0].len());
        for part in [top, low] { for row in part { while row.len() < w { row = "#" + row; } rows.push(row); } }
    }
    if one.flip == true { rows = mirrored(rows); }
    rows.pop();
    let edge = "##"; for letter in rows[0] { edge += "#"; }
    let all = [edge];
    for row in rows { all.push("#" + row + "#"); }
    all.push(edge);
    let level = #{ name: ["Cellar", "Tower", "Weighing", "Paint"][one.land] + " Room", rows: all, sizes: one.sizes, needs: one.needs, land: one.land, par: one.par, way: one.way };
    if one.colors != () { level.colors = one.colors; }
    level
}

/* ---- Playing ---- */

fn open_room(n) {
    this.trek.level = n;
    this.plan = make_level(n);
    this.hall = ready(this.plan);
    this.at = this.hall.start; this.ids = [0, 1, 2];
    this.now = this.look_at(this.at, this.ids);
    this.film = []; this.past = []; this.moves = 0; this.walker = -1; this.pick = 0; this.left = -2; this.tip = (); this.wants = false; this.all = false; this.press = (); this.cam_free = false; this.wait = 0.0;
    // (The whole room first, for a moment, and then closer)
    this.peek = 1.8; this.cam_wide = this.whole(); this.cam_y = this.aim_y(); this.cam_x = this.aim_x();
}
fn begin(n) {
    this.open_room(n);
    this.phase = "play";
    this.tell("l" + n);
}

fn goo_with(id) { for g in this.now.goos { if g.id == id { return g; } } () }
fn picked() { let g = this.goo_with(this.pick); if g == () { this.pick = this.now.goos[0].id; g = this.now.goos[0]; } g }
fn next_goo() {
    let goos = this.now.goos;
    let i = 0;
    for k in 0..goos.len() { if goos[k].id == this.pick { i = k; } }
    this.pick = goos[(i + 1) % goos.len()].id;
    this.cam_free = false;
    sound(if goos.len() > 1 { "tap" } else { "no" });
}

fn look_at(at, ids) { this.hall.p = at; this.hall.ids = ids; let now = this.hall.shown(); this.hall.ids = (); now }

// Does some steps, and takes up what came of them. `walker` is who walked, so that walking on counts as one move, or -1 for a cut
fn take(steps, walker) {
    let at = this.at; let film = [];
    this.hall.ids = this.ids; this.hall.film = [];
    for step in steps {
        let to = this.hall.after(at, parse_int(step.sub_string(0, 1)), step.sub_string(1));
        if to == () { break; }
        at = to;
    }
    let ids = this.hall.ids; film = this.hall.film;
    this.hall.ids = (); this.hall.film = [];
    if at == this.at { sound("no"); return false; }
    this.past.push([this.at, this.ids, this.moves, this.walker]);
    if walker < 0 || walker != this.walker { this.moves += 1; }
    this.walker = walker;
    this.at = at; this.ids = ids; this.film = film;
    let last = this.look_at(at, ids);
    this.film.push(last);
    // (Kept at once, so leaving before the end card doesn't lose it)
    if last.won { this.trek_won(this.earned()); }
    this.left = -2; this.tip = (); this.wants = false; this.cam_free = false; this.wait = 0.0;
    true
}
// Skips to the end of what's being shown
fn show_all() { if this.film.len() > 0 { this.now = this.film[this.film.len() - 1]; this.film = []; } this.wait = 0.0; }

fn go_to(id, x, y) {
    this.show_all();
    if this.goo_with(id) == () { return false; }
    this.pick = id;
    let ok = this.take(this.hall.way_to(this.at, this.ids.index_of(id), x, y), id);
    if ok { sound("step"); }
    ok
}
fn step_by(way) { this.show_all(); let id = this.picked().id; let ok = this.take([this.ids.index_of(id) + way], id); if ok { sound("step"); } ok }
fn cut_goo(id, left) {
    this.show_all();
    let g = this.goo_with(id);
    if g == () { return false; }
    this.phase = "play";
    let at = this.seen(g.x + 0.5, this.high() - g.y - 0.5);
    if this.now.goos.len() == 3 { rise("Three goos are the most", 0.5, at[1] - 0.1, 0.045, "light"); sound("no"); return false; }
    let ok = this.take([this.ids.index_of(id) + ("" + left)], -1);
    if ok { this.pick = id; sound("cut"); burst(at[0], at[1], "goo" + g.color, 14); } else { rise("No room to cut here", 0.5, at[1] - 0.1, 0.045, "light"); }
    ok
}
fn open_cut() {
    this.show_all();
    let g = this.picked();
    if g.size < 2 { let at = this.seen(g.x + 0.5, this.high() - g.y - 0.5); rise("Too small to cut", limit(at[0], 0.25, 0.75), at[1] - 0.1, 0.045, "light"); sound("no"); return; }
    if this.now.goos.len() == 3 || g.size > 2 { if this.now.goos.len() < 3 { this.phase = "cut"; sound("tap"); return; } }
    this.cut_goo(g.id, 1);
}
fn undo_move() {
    if this.past.len() == 0 { sound("no"); return; }
    let was = this.past.pop();
    this.at = was[0]; this.ids = was[1]; this.moves = was[2]; this.walker = was[3];
    this.film = []; this.now = this.look_at(this.at, this.ids); this.wait = 0.0;
    this.left = -2; this.tip = (); this.wants = false; this.cam_free = false; this.phase = "play";
    this.picked();
    sound("undo");
}
fn ask_hint() {
    this.show_all();
    if this.tip != () { let t = this.tip; if t.cut > 0 { this.cut_goo(t.id, t.cut); } else { this.pick = t.id; if this.take(t.steps, t.id) { sound("step"); } } return; }
    sound("tap");
    this.wants = true;
    if this.left != -2 { this.give_hint(); }
}
// The next cut, or one goo as far as it goes at a stretch
fn give_hint() {
    this.wants = false;
    if this.left < 1 { return; }
    let at = this.at; let ids = this.ids; let id = -1; let steps = [];
    while steps.len() < 60 {
        let found = this.hall.search(this.search_name(), "steps_from", at, 300);
        if !found.done || found.steps.len() == 0 { break; }
        let step = found.steps[0][0];
        // (The same goo goes on when that's as good)
        let who = if id < 0 { this.pick } else { id };
        for s in found.steps { let way = s[0].sub_string(1); if ids[parse_int(s[0].sub_string(0, 1))] == who && "lrud".contains(way) { step = s[0]; break; } }
        let i = parse_int(step.sub_string(0, 1)); let way = step.sub_string(1);
        let cuts = !"lrud".contains(way);
        if steps.len() == 0 {
            id = ids[i];
            if cuts { this.tip = #{ id: id, x: at[i * 3] % this.wide(), y: at[i * 3] / this.wide(), cut: parse_int(way), steps: [step] }; break; }
        } else if cuts || ids[i] != id { break; }
        this.hall.ids = ids;
        at = this.hall.after(at, i, way);
        ids = this.hall.ids;
        steps.push(step);
        let now = ids.index_of(id);
        if now < 0 || at[now * 3 + 1] == 0 { break; }
        this.tip = #{ id: id, x: at[now * 3] % this.wide(), y: at[now * 3] / this.wide(), cut: 0, steps: steps };
    }
    this.hall.ids = (); this.hall.film = [];
    if this.tip != () { this.pick = this.tip.id; this.cam_free = false; }
}
fn search_name() { "room " + this.trek.level }
// Looks a little further for a way out from here. The way that was worked out beforehand is close to most places
fn think() {
    let name = this.search_name();
    let way = this.plan.way; let steps = [];
    for i in 0..way.len() / 2 { steps.push(way.sub_string(i * 2, 2)); }
    this.hall.search_learn(name, "steps_from", this.hall.start, steps);
    let found = this.hall.search(name, "steps_from", this.at, this.quick);
    if !found.done { return; }
    this.left = found.left;
    if this.left == -1 { sound("stuck"); }
    if this.wants { this.give_hint(); }
}

fn earned() { if this.moves <= this.plan.par + 1 { 3 } else if this.moves <= this.plan.par * 8 / 5 + 2 { 2 } else { 1 } }
fn win() {
    this.phase = "won"; this.tip = (); this.wants = false;
    sound("win");
    fireworks(["goo1", "star", "goo2", "good"], 0.45);
    if this.trek.level == 40 { this.tell("end"); }
}

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.press != () && fingers().len() == 0 { this.press = (); }
    if this.talk_frame(seconds) { return true; }
    this.time += seconds;
    if this.on_map() { return true; }
    if this.film.len() > 0 {
        this.wait += seconds;
        while this.film.len() > 0 && this.wait >= pace() {
            this.wait -= pace();
            let was = this.now;
            this.now = this.film.remove(0);
            this.heard(was, this.now);
        }
        if this.film.len() == 0 { this.wait = 0.0; this.picked(); }
    }
    // (Never while a finger is down, or what's under it would slip away)
    if this.phase == "play" && !this.talking() { this.peek = max((this.peek ?? 0.0) - seconds, 0.0); }
    if this.press == () {
        this.cam_wide = this.across() + (this.aim_wide() - this.across()) * min(seconds * 5.0, 1.0);
        let to = [this.aim_x(), this.aim_y()]; let part = min(seconds * 6.0, 1.0);
        this.cam_x += (to[0] - this.cam_x) * part; this.cam_y = this.cam_y() + (to[1] - this.cam_y()) * part;
    }
    if this.phase == "play" && this.film.len() == 0 && this.now.won { this.win(); return true; }
    // (As much at a time as the device does without a stutter)
    this.frame += (seconds - this.frame) * 0.1;
    if this.phase == "play" && this.left == -2 && this.film.len() == 0 {
        this.quick = limit(this.quick + if this.frame < 0.021 { 1 } else { -1 }, 2, 14);
        this.think();
    }
    true
}
fn pace() { 0.085 }
fn heard(was, now) {
    if now.goos.len() < was.goos.len() {
        sound("join");
        for g in was.goos { let still = false; for h in now.goos { if h.id == g.id { still = true; } } if !still { let at = this.seen(g.x + 0.5, this.high() - g.y - 0.5); burst(at[0], at[1], "goo" + g.color, 10); } }
    }
    for i in 0..now.doors.len() { if now.doors[i] != was.doors[i] { sound(if now.doors[i] { "door" } else { "shut" }); break; } }
    for i in 0..now.stones.len() { if now.stones[i][0] != was.stones[i][0] { sound("push"); break; } if now.stones[i][1] > was.stones[i][1] { sound("land"); break; } }
    if now.pans != was.pans { sound("tip"); }
}

/* ---- The view ---- */

// How many squares fit across when the whole room is seen, and now
fn whole() { max(this.wide() * 1.0, (this.high() + 0.6) / (view_height() - 0.31)) }
fn across() { this.cam_wide ?? this.whole() }
fn down() { this.across() * (view_height() - 0.31) }
// What has to be in sight, [left, right, top, bottom]: the chosen goo, the others when they aren't far off, and where a hint goes
fn in_sight() {
    let g = this.picked(); let box = [g.x, g.x, g.y, g.y];
    let more = []; for o in this.now.goos { more.push([o.x, o.y]); }
    if this.tip != () && this.tip.cut == 0 { more.insert(0, [this.tip.x, this.tip.y]); }
    for i in 0..more.len() {
        let m = more[i]; let to = [min(box[0], m[0]), max(box[1], m[0]), min(box[2], m[1]), max(box[3], m[1])];
        if to[1] - to[0] < 8 && to[3] - to[2] < 8 || i == 0 && this.tip != () && this.tip.cut == 0 { box = to; }
    }
    box
}
// How near the view comes: near enough for a finger, unless the whole room is small
fn aim_wide() {
    let whole = this.whole();
    if this.all || this.peek > 0.0 || whole <= 13.3 { return whole; }
    let box = this.in_sight();
    min(max(max(9.2, box[1] - box[0] + 4.0), (box[3] - box[2] + 4.0) / (view_height() - 0.31)), whole)
}
fn can_pan() { this.across() < this.whole() - 0.2 }
fn can_come_closer() { this.whole() > 13.3 }
fn cam_limit(x) { let half = this.across() / 2.0; if this.wide() <= half * 2.0 { this.wide() / 2.0 } else { limit(x, half - 0.2, this.wide() - half + 0.2) } }
fn cam_limit_y(y) { let half = this.down() / 2.0; if this.high() + 0.6 <= half * 2.0 { this.high() / 2.0 } else { limit(y, half - 0.4, this.high() - half + 0.4) } }
fn aim_x() {
    if this.cam_free { return this.cam_limit(this.cam_x); }
    let box = this.in_sight();
    this.cam_limit((box[0] + box[1] + 1.0) / 2.0)
}
fn aim_y() {
    if this.cam_free { return this.cam_limit_y(this.cam_y()); }
    let box = this.in_sight();
    this.cam_limit_y(this.high() - (box[2] + box[3] + 1.0) / 2.0 + 0.6)
}
fn cam_y() { this.cam_y ?? this.high() / 2.0 }
// Where the middle of the room is on the view, between the bars
fn mid_y() { 0.13 + (view_height() - 0.13 - 0.18) / 2.0 }
fn tilt() { 0.9701425 }
// From the scene (y up) to the view, and back
fn seen(x, y) { [0.5 + (x - this.cam_x) / this.across(), this.mid_y() - (y - this.cam_y()) * tilt() / this.across()] }
fn place_at(x, y) { #{ x: this.cam_x + (x - 0.5) * this.across(), y: this.cam_y() + (this.mid_y() - y) * this.across() / tilt() } }
fn square_at(x, y) { let p = this.place_at(x, y); [p.x.floor().to_int(), (this.high() - p.y).floor().to_int()] }
fn goo_wide(size) { 0.6 + min(size, 5) * 0.09 }
fn goo_tall(size) { 0.56 + min(size, 4) * 0.1 }

/* ---- A demo ---- */

// Shows the hint's next move, and then does it by hand: a drag for one goo's way, and a swipe for a cut
fn watch_start() { this.trek_away(); }
fn next_press() {
    if this.phase == "won" { if this.demo_seen == this.trek.level { return #{ act: ["spot", "on"], aim: 0.6, rest: 1.0 }; } this.demo_seen = this.trek.level; return ["wait", 2.5]; }
    if this.on_map() || this.phase != "play" || this.film.len() > 0 || this.left == -2 { return (); }
    // (A goo that was dragged may have gone another way than the hint's. Then it goes back, and does just what the hint says)
    if this.left < 0 { this.demo_sure = true; return #{ act: ["spot", "undo"], aim: 1.2 }; }
    if this.tip == () { this.give_hint(); if this.at == this.demo_at { this.demo_sure = true; } this.demo_at = this.at; return ["wait", 0.7]; }
    let t = this.tip; let g = this.goo_with(t.id);
    if this.demo_sure == true || g == () { this.demo_sure = false; this.ask_hint(); return ["wait", 0.6]; }
    let from = this.seen(g.x + 0.5, this.high() - g.y - 1.0 + goo_tall(g.size) / 2.0); let one = 1.0 / this.across();
    if t.cut > 0 { let x = from[0] + (t.cut * 1.0 / g.size - 0.5) * goo_wide(g.size) * one; return #{ act: ["pull", x, from[1] - one * 0.95, x, from[1] + one * 0.95], aim: 0.8 }; }
    let to = this.seen(t.x + 0.5, this.high() - t.y - 0.5);
    #{ act: ["pull", from[0], from[1], to[0], to[1]], aim: 0.6 }
}

/* ---- Pressing ---- */

fn cut_choices() {
    let g = this.picked(); let all = [];
    let n = g.size - 1; let w = min(0.27, 0.86 / n - 0.02);
    let top = view_height() - 0.52;
    for i in 0..n { all.push(#{ id: "cut" + (i + 1), x: 0.5 - (n * (w + 0.02) - 0.02) / 2.0 + i * (w + 0.02), y: top + 0.1, w: w, h: 0.17, label: "Cut into " + (i + 1) + " and " + (g.size - i - 1) }); }
    all.push(#{ id: "keep", x: 0.33, y: top + 0.29, w: 0.34, h: 0.09, label: "Don't cut" });
    all
}
fn bar_spots() {
    let y = view_height() - 0.125; let all = [];
    let says = [["undo", "Undo"], ["cut", "Cut"], ["hint", if this.tip == () { "Hint" } else { "Do it" }], ["again", "Again"]];
    for i in 0..4 { all.push(#{ id: says[i][0], x: 0.03 + i * 0.2375, y: y, w: 0.2275, h: 0.105, label: ["Undo a move", "Cut the chosen goo", if this.tip == () { "Show the next move" } else { "Make the move that's shown" }, "Start this room again"][i], says: says[i][1] }); }
    all.push(#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.1, label: "Map of rooms" });
    if this.can_come_closer() { all.push(#{ id: "view", x: 0.77, y: 0.135, w: 0.2, h: 0.075, label: if this.all { "Look closer" } else { "See the whole room" } }); }
    all
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.phase == "won" { return this.trek_end_spots(); }
    if this.phase == "cut" { return this.cut_choices(); }
    this.bar_spots()
}

fn on_spot(id) {
    if this.talk_spot(id) { return true; }
    // (Play goes on with a room that's been begun)
    if this.on_map() && id == "play" && this.trek.level == this.trek.reached && this.past.len() > 0 { id = "shut"; }
    if this.on_map() || this.phase == "won" { return this.trek_spot(id); }
    if id.starts_with("cut") && id.len() > 3 { this.cut_goo(this.picked().id, parse_int(id.sub_string(3))); return true; }
    switch id {
        "undo" => this.undo_move(),
        "cut" => this.open_cut(),
        "hint" => this.ask_hint(),
        "keep" => { this.phase = "play"; sound("tap"); }
        "view" => { this.all = !this.all; this.peek = 0.0; this.cam_free = false; sound("tap"); }
        "map" => { this.show_all(); return this.trek_spot(id); }
        _ => { return this.trek_spot(id); }
    }
    true
}

// A press on a goo carries it, one beside a goo cuts, and one elsewhere moves the view. A short one sends the chosen goo
fn on_press(x, y) {
    if this.talking() || this.on_map() || this.phase != "play" { return false; }
    this.show_all();
    let p = this.place_at(x, y);
    let id = -1; let near = 99.0;
    for g in this.now.goos { let d = distance(p.x, p.y, g.x + 0.5, this.high() - g.y - 0.55); if d < near { near = d; id = g.id; } }
    let reach = max(0.55, 0.045 * this.across());
    let kind = if near < reach { "carry" } else if near < reach + 1.5 { "slash" } else { "look" };
    this.press = #{ kind: kind, id: id, from: [x, y], to: [x, y], moved: false, cam: this.cam_x, cam_y: this.cam_y() };
    this.peek = 0.0;
    true
}
fn on_move(x, y) {
    if this.press == () { return false; }
    this.press.to = [x, y];
    if distance(x, y, this.press.from[0], this.press.from[1]) > 0.035 { this.press.moved = true; }
    if this.press.kind == "look" && this.press.moved { this.cam_free = true; this.cam_x = this.cam_limit(this.press.cam - (x - this.press.from[0]) * this.across()); this.cam_y = this.cam_limit_y((this.press.cam_y ?? this.cam_y()) + (y - this.press.from[1]) * this.across() / tilt()); }
    true
}
// Which goo a swipe goes through, and how much of it is on the left: [id, left], or () for none
fn slashed(from, to) {
    let a = this.place_at(from[0], from[1]); let b = this.place_at(to[0], to[1]);
    for g in this.now.goos {
        let x = g.x + 0.5; let y = this.high() - g.y - 1.0 + goo_tall(g.size) / 2.0;
        let long = distance(a.x, a.y, b.x, b.y);
        if long < 0.3 { continue; }
        let t = limit(((x - a.x) * (b.x - a.x) + (y - a.y) * (b.y - a.y)) / (long * long), 0.0, 1.0);
        let w = goo_wide(g.size);
        let px = a.x + (b.x - a.x) * t;
        // (Where it crosses the goo's middle, when it goes down through it)
        if abs(b.y - a.y) > 0.2 { let u = (y - a.y) / (b.y - a.y); if u >= 0.0 && u <= 1.0 { px = a.x + (b.x - a.x) * u; t = u; } }
        let py = a.y + (b.y - a.y) * t;
        if abs(px - x) < w / 2.0 + 0.12 && abs(py - y) < goo_tall(g.size) / 2.0 + 0.1 { return [g.id, limit(((px - x + w / 2.0) / w * g.size).round().to_int(), 1, max(g.size - 1, 1)), g.size]; }
    }
    ()
}
fn on_release(x, y) {
    let press = this.press;
    if press == () { return false; }
    this.press = ();
    if press.kind == "look" && press.moved { return true; }
    let at = this.square_at(x, y);
    if press.kind == "carry" {
        if press.moved && this.goo_with(press.id) != () { let g = this.goo_with(press.id); if at[0] != g.x || at[1] != g.y { this.go_to(press.id, at[0], at[1]); return true; } }
        this.pick = press.id; this.cam_free = false; sound("tap");
        return true;
    }
    if press.moved {
        let cut = this.slashed(press.from, [x, y]);
        if cut == () { return true; }
        this.pick = cut[0];
        if cut[2] < 2 { this.open_cut(); } else { this.cut_goo(cut[0], cut[1]); }
        return true;
    }
    this.go_to(this.picked().id, at[0], at[1]);
    true
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    // (Y on a controller skips the story)
    if this.talking() { if key == "c" { this.hush(); return true; } return false; }
    if this.on_map() { return false; }
    if key == "m" { return this.on_spot("map"); }
    if key == "r" { return this.on_spot("again"); }
    if this.phase == "won" { return false; }
    if key == "u" || key == "Backspace" { if this.phase == "cut" { this.phase = "play"; sound("tap"); } else { this.undo_move(); } return true; }
    if this.phase == "cut" { for i in 1..this.picked().size { if key == "" + i { return this.on_spot("cut" + i); } } return false; }
    switch key {
        "ArrowLeft" => this.step_by("l"),
        "ArrowRight" => this.step_by("r"),
        "ArrowUp" => this.step_by("u"),
        "ArrowDown" => this.step_by("d"),
        " " | "Enter" | "n" => this.next_goo(),
        "c" => this.open_cut(),
        "h" => this.ask_hint(),
        "v" => if this.can_come_closer() { this.on_spot("view"); },
        _ => { return false; }
    }
    true
}

fn finished() { false }
fn status() {
    if this.on_map() { return "The old mill"; }
    let n = this.now.goos.len();
    this.trek_name() + ". " + this.moves + if this.moves == 1 { " move" } else { " moves" } + if n > 1 { ", " + counted(n, "goo") } else { "" } + if this.left == -1 { ". No way out from here: undo a move" } else { "" }
}
fn share() { let n = this.trek.reached - 1; if n == 0 { "" } else { "Goo Split: " + counted(n, "room") + ", " + counted(this.trek_total(), "star") } }

/* ---- Drawing ---- */

fn draw() {
    this.draw_scene();
    let high = view_height();
    if this.on_map() { this.draw_rooms_map(); this.draw_talk(); return; }
    this.draw_signs();
    this.draw_press();
    let quiet = this.phase != "won" && !this.talking();
    for b in this.bar_spots() {
        switch b.id {
            "map" => draw_map_button(b),
            "view" => { rect(b.x, b.y, b.w, b.h, 0.037, "shade"); text(if this.all { "Closer" } else { "Whole" }, b.x + b.w / 2.0, b.y + b.h / 2.0 + 0.002, 0.038, "light"); }
            _ => if quiet && this.phase == "play" {
                let on = switch b.id { "undo" | "again" => this.past.len() > 0, "cut" => this.picked().size > 1 && this.now.goos.len() < 3, _ => true };
                let stuck = b.id == "undo" && this.left == -1;
                if stuck { let by = 0.008 + 0.006 * wave(1.2, 0); rect(b.x - by, b.y - by, b.w + by * 2, b.h + by * 2, 0.05, "star"); }
                draw_button(b, b.says, if b.id == "hint" { paint("good") } else { paint("button") }, on);
            }
        }
    }
    badge(if this.trek.level > trek_last() { this.trek_name() } else { this.trek.level + ". " + this.plan.name }, 0.17, 0.037, 0.53);
    badge(this.moves + " of " + this.plan.par, 0.72, 0.037, 0.25);
    if quiet && this.phase == "play" {
        let y = high - 0.2;
        if this.left == -1 && this.film.len() == 0 { rect(0.04, y - 0.045, 0.92, 0.09, 0.04, "bad"); text("No way out from here. Undo a move.", 0.5, y + 0.002, 0.045, "light"); }
        else if this.wants { lines_in_pill("Thinking...", y); }
        else if this.tip != () {
            let g = this.goo_with(this.tip.id);
            lines_in_pill(if g == () { "" } else if this.tip.cut > 0 { "Cut the goo of " + g.size + " into " + this.tip.cut + " and " + (g.size - this.tip.cut) + "." } else { "Send the goo of " + g.size + " to the star." }, y);
        }
        else if this.plan.says != () && (this.moves < 3 || this.plan.says.len() > 60) { lines_in_pill(this.plan.says, y); }
    }
    if this.phase == "cut" {
        let g = this.picked(); let top = high - 0.52;
        rect(0.03, top, 0.94, 0.4, 0.06, "shade"); rect(0.045, top + 0.015, 0.91, 0.37, 0.05, "panel");
        text("Cut it into...", 0.5, top + 0.057, 0.05, "ink");
        for b in this.cut_choices() {
            if b.id == "keep" { draw_button(b, "Don't cut", paint("off"), true); continue; }
            rect(b.x, b.y, b.w, b.h, 0.035, "button");
            let n = parse_int(b.id.sub_string(3)); let two = [n, g.size - n];
            for i in 0..2 { let s = min(b.w * 0.44, 0.05 + two[i] * 0.013); let x = b.x + b.w * [0.27, 0.73][i]; goo(#{ name: "cut" + n + i, x: x - s / 2.0, y: b.y + 0.105 - s, size: s, color: "goo" + g.color, mood: "happy", loose: 0 }); text("" + two[i], x, b.y + 0.138, 0.046, "light"); }
        }
    }
    if this.phase == "won" && !this.talking() { this.draw_trek_end(#{ title: if this.moves <= this.plan.par { "All in one piece!" } else if demo() { "Out at last!" } else { "You're out!" }, good: true, stars: this.earned(), goo: "goo" + this.now.goos[0].color, says: this.moves + if this.moves == 1 { " move" } else { " moves" } + if this.earned() < 3 { ". " + (this.plan.par + 1) + " or fewer give 3 stars" } else { "" } }); }
    this.draw_talk();
}

fn draw_rooms_map() {
    rect(-1.6, -0.6, 4.2, view_height() + 1.2, 0.0, "#1d1538a8");
    this.draw_trek();
}


fn draw_scene() {
    let high = this.high(); let wide = this.wide();
    let n = if this.on_map() { this.trek.page } else { this.land_of(this.trek.level) }; let land = content("lands")[n];
    let across = this.across();
    // (The view is moved so the room is between the bars)
    let cy = this.cam_y() - (view_height() / 2.0 - this.mid_y()) * across / tilt();
    camera_flat(this.cam_x, cy + 10.0, 40.0, this.cam_x, cy, 0.0, across);
    sky("sky", land.low);
    sunlight(-0.45, 0.75, 0.6, 1);
    this.draw_around(n, land, wide, high);
    let rows = this.plan.rows;
    if model("room " + n + " " + this.trek.level + " " + rows[1] + rows[rows.len() - 2]) {
        solid_block(#{ x: wide / 2.0, y: high / 2.0, z: -0.95, w: wide - 0.4, h: high - 0.4, d: 0.5, color: land.back, look: "stone" });
        for b in big_boxes(rows, "#") { solid_block(#{ x: b[0] + b[2] / 2.0, y: high - b[1] - b[3] / 2.0, z: -0.1, w: b[2], h: b[3], d: 1.3, round: 0.07, color: land.wall, look: "stone" }); }
        for y in 1..high { let x = 0; while x < wide {
            let w = 0;
            while x + w < wide && rows[y].sub_string(x + w, 1) == "#" && rows[y - 1].sub_string(x + w, 1) != "#" { w += 1; }
            if w > 0 { solid_block(#{ x: x + w / 2.0, y: high - y - 0.03, z: -0.08, w: w + 0.04, h: 0.13, d: 1.38, round: 0.05, color: land.cap, look: if n == 0 { "grass" } else { "plain" } }); }
            x += max(w, 1);
        } }
        this.fixtures(rows, high);
        end_model();
    }
    solid_model("room " + n + " " + this.trek.level + " " + rows[1] + rows[rows.len() - 2], #{ x: 0, y: 0, z: 0 });
    this.draw_moving(rows, high);
}

// What keeps still: moss, cracks, the frames of doors, and the way out
fn fixtures(rows, high) {
    for y in 0..high { for x in 0..rows[y].len() {
        let k = rows[y].sub_string(x, 1); let mx = x + 0.5; let my = high - y - 0.5;
        switch k {
            "s" => solid_block(#{ x: mx, y: my, z: -0.62, w: 1.0, h: 1.0, d: 0.22, round: 0.1, color: "moss", look: "grass" }),
            "1" | "2" | "3" => {
                let open = goo_tall(parse_int(k)) + 0.07;
                solid_block(#{ x: mx, y: my + open / 2.0, z: -0.1, w: 0.86, h: 1.0 - open, d: 1.2, round: 0.05, color: "stone", look: "stone" });
                for s in [-1, 1] { solid_block(#{ x: mx + s * 0.45, y: my, z: -0.5, w: 0.1, h: 1.0, d: 0.5, round: 0.03, color: "stone", look: "stone" }); }
            }
            "X" => {
                // An arch of gold stones around a shining way out, a star over it, and a step
                for s in [-1, 1] { put_box(mx + s * 0.43, my - 0.44, -0.35, 0.22, 0.12, 0.42, "star", 0.03); solid_can(#{ x: mx + s * 0.43, y: my - 0.13, z: -0.38, w: 0.15, h: 0.56, color: "#ffe08a" }); put_box(mx + s * 0.43, my + 0.16, -0.36, 0.21, 0.08, 0.4, "star", 0.03); }
                for i in 0..7 { let q = (i - 3) * 0.5236; solid_block(#{ x: mx + sin(q) * 0.43, y: my + 0.18 + cos(q) * 0.36, z: -0.4, w: 0.23, h: 0.17, d: 0.36, round: 0.03, roll: (i - 3) * 30, color: if i % 2 == 0 { "star" } else { "#ffe08a" } }); }
                solid_block(#{ x: mx, y: my - 0.12, z: -0.6, w: 0.76, h: 0.74, d: 0.1, color: "good", look: "jelly" }); solid_can(#{ x: mx, y: my + 0.2, z: -0.6, w: 0.76, h: 0.1, tilt: 90, color: "good", look: "jelly" });
                solid_can(#{ x: mx, y: my + 0.02, z: -0.58, w: 0.56, h: 0.1, tilt: 90, color: "#c9ffd0", look: "glow" }); solid_star(#{ x: mx, y: my + 0.02, z: -0.45, w: 0.46, h: 0.46, d: 0.16, color: "star" });
                solid_star(#{ x: mx, y: my + 0.56, z: -0.16, w: 0.3, h: 0.3, d: 0.14, color: "#ffe08a" });
            }
            _ => ()
        }
    } }
}

fn draw_moving(rows, high) {
    let now = this.now;
    let door = 0;
    for y in 0..high { for x in 0..rows[y].len() {
        let k = rows[y].sub_string(x, 1);
        if k == "#" || k == "." { continue; }
        let mx = x + 0.5; let my = high - y - 0.5;
        switch k {
            "^" | "*" | "<" | ">" => {
                let lines = if k == "*" { [-0.28, 0.28] } else { [0.05] };
                let i = 0;
                for off in lines {
                    let part = (this.time * if k == "*" { 1.7 } else { 1.2 } + luck(x * 3 + y * 7 + i) + y * 0.37) % 1.0;
                    let seen = 0.75 * sin(part * 3.14159);
                    if k == "^" || k == "*" { solid_block(#{ x: mx + off + 0.05 * sin(part * 6.28), y: my - 0.5 + part, z: 0.5, w: 0.1, h: 0.55, d: 0.09, round: 0.045, color: fade("wind", seen), look: "glow" }); }
                    else { let way = if k == ">" { part } else { 1.0 - part }; for r in [-0.25, 0.2] { solid_block(#{ x: mx - 0.5 + way, y: my + r + 0.05 * sin(part * 6.28), z: 0.5, w: 0.55, h: 0.1, d: 0.09, round: 0.045, color: fade("wind", seen), look: "glow" }); } }
                    i += 1;
                }
            }
            "A" | "B" | "C" => {
                let open = glide("door" + this.trek.level + " " + door, if now.doors[door] { 1.0 } else { 0.0 });
                let c = "door" + ["A", "B", "C"].index_of(k);
                // A door in a floor slides back, and one in a wall slides up
                let floor = rows[y].sub_string(x - 1, 1) == "#" && rows[y].sub_string(x + 1, 1) == "#" || (rows[y].sub_string(x - 1, 1) == "#" && rows[y].sub_string(x + 1, 1) == k) || (rows[y].sub_string(x + 1, 1) == "#" && rows[y].sub_string(x - 1, 1) == k);
                if floor && rows[y - 1].sub_string(x, 1) != "#" { hatch(c, #{ x: mx, y: my + 0.32, z: -0.1 - open * 1.1 }); }
                else { let tall = 1.0 - open * 0.75; let up = my + open * 0.86;
                    // Slats that slide up into each other, between bands, with a grip near the foot
                    solid_block(#{ x: mx, y: up, z: -0.12, w: 0.34, h: tall, d: 1.0, round: 0.04, color: mix(c, "ink", 0.35) });
                    for i in 0..4 { solid_block(#{ x: mx, y: up + (i - 1.5) * tall * 0.25, z: -0.1, w: 0.44, h: tall * 0.22, d: 1.06, round: min(0.05, tall * 0.1), color: if i % 2 == 0 { c } else { mix(c, "light", 0.22) } }); }
                    for q in [-1, 1] { solid_ball(#{ x: mx + q * 0.12, y: up + tall * 0.375, z: 0.43, size: 0.07, color: "brass" }); }
                    solid_block(#{ x: mx, y: up - tall * 0.375, z: 0.45, w: 0.26, h: 0.07, d: 0.09, round: 0.03, color: "brass" }); }
                door += 1;
            }
            "U" | "R" | "Y" | "V" | "G" | "N" => {
                let c = "goo" + curtain(k);
                for i in 0..4 { solid_block(#{ x: mx + 0.05 * sin(this.time * 1.6 + i), y: my, z: -0.55 + i * 0.3, w: 0.5, h: 1.0, d: 0.29, round: 0.09, color: fade(c, 0.72), look: "jelly", flow: this.time * 0.3 }); }
                solid_block(#{ x: mx, y: my + 0.47, z: -0.1, w: 0.62, h: 0.12, d: 1.2, round: 0.05, color: "stone" });
            }
            _ => ()
        }
    } }
    for p in now.plates {
        let c = "door" + p[4]; let down = p[2] >= p[3];
        let up = glide("plate" + this.trek.level + " " + p[0] + " " + p[1], if down { 0.03 } else { 0.12 });
let px = p[0] + 0.5; let py = high - p[1] - 1.0;
        // A steel tray with a bolt at each corner, and a cap in the door's color that sinks into it
        put_box(px, py + 0.03, -0.05, 0.94, 0.07, 1.06, "stone", 0.025); for q in [-1, 1] { put_ball(px + q * 0.42, py + 0.065, 0.43, 0.06, "light"); }
        solid_block(#{ x: px, y: py + up / 2.0 + 0.04, z: -0.05, w: 0.74, h: up + 0.04, d: 0.88, round: 0.04, color: if down { mix(c, "#ffffff", 0.35) } else { c }, look: if down { "glow" } else { "plain" } }); put_box(px, py + up + 0.06, -0.05, 0.5, 0.03, 0.6, mix(c, "light", if down { 0.7 } else { 0.35 }), 0.012);
    }
    for i in 0..now.stones.len() {
        let s = this.between(i, now.stones[i][0], now.stones[i][1], "stones");
        let big = if now.stones[i][2] == 3 { 0.96 } else { 0.84 };
let heavy = big > 0.9; if model("weight" + heavy) { build_weight(heavy); end_model(); }
        solid_model("weight" + heavy, #{ x: s[0] + 0.5, y: high - s[1] - 1.0, z: -0.05, size: big });
    }
    for i in 0..now.pans.len() {
        let p = now.pans[i];
        let a = glide("pan" + this.trek.level + " " + i, high - p[1]); let b = glide("pbn" + this.trek.level + " " + i, high - p[3]);
        let xa = p[0] + 0.5; let xb = p[2] + 0.5;
        for at in [[xa, a], [xb, b]] {
            // A dish with a rim, and a rod down to the beam with a collar at each end
            put_box(at[0], at[1] - 0.14, 0.0, 0.88, 0.2, 1.25, mix("brass", "ink", 0.3), 0.08); put_box(at[0], at[1] - 0.05, 0.0, 0.99, 0.1, 1.35, "brass", 0.05); put_box(at[0], at[1] - 0.012, 0.0, 0.8, 0.03, 1.1, "#ffdc8a", 0.01);
            solid_can(#{ x: at[0], y: at[1] - 0.8, z: 0.68, w: 0.1, h: 1.2, color: "#ffdc8a" }); put_can(at[0], at[1] - 0.25, 0.68, 0.18, 0.1, "brass"); solid_can(#{ x: at[0], y: at[1] - 1.35, z: 0.74, w: 0.27, h: 0.16, tilt: 90, round: 0.04, color: "brass" }); solid_ball(#{ x: at[0], y: at[1] - 1.35, z: 0.84, size: 0.12, color: "light" });
        }
        // The beam between them, over the front of the floor
        let ya = a - 1.35; let yb = b - 1.35; let long = distance(xa, ya, xb, yb);
        solid_block(#{ x: (xa + xb) / 2.0, y: (ya + yb) / 2.0, z: 0.72, w: long, h: 0.16, d: 0.14, round: 0.06, roll: atan((yb - ya) / (xb - xa)).to_degrees(), color: "brass" });
gear(0.62, #{ x: (xa + xb) / 2.0, y: (ya + yb) / 2.0, z: 0.8, roll: (a - b) * 60.0 }, "brass"); solid_ball(#{ x: (xa + xb) / 2.0, y: (ya + yb) / 2.0, z: 0.88, size: 0.2, color: "star" });
    }
    for g in now.goos {
        let at = this.between(g.id, g.x, g.y, "goos");
        let chosen = g.id == this.pick && !this.on_map() && this.phase != "won" && now.goos.len() > 1;
        let hangs = rows[g.y].sub_string(g.x, 1) == "s" && !["#", "A", "B", "C"].contains(rows[g.y + 1].sub_string(g.x, 1));
        let foot = high - at[1] - 1.0 + if hangs { 0.15 } else { 0.0 };
        if chosen { solid_can(#{ x: at[0] + 0.5, y: foot + 0.05, z: 0.05, w: goo_wide(g.size) + 0.3, h: 0.05, color: "#ffffff", look: "glow" }); }
        solid_goo(#{ name: "goo" + this.trek.level + " " + g.id, x: at[0] + 0.5, y: foot + 0.02, z: 0.1, w: goo_wide(g.size) * (0.85 + 0.15 * grow("size" + this.trek.level + " " + g.id + " " + g.size)), h: goo_tall(g.size), turn: if at[2] > 0.0 { 32 } else if at[2] < 0.0 { -32 } else { 8 }, color: "goo" + g.color, mood: if this.phase == "won" { "joy" } else if this.left == -1 && this.film.len() == 0 { "worried" } else if now.goos.len() > 1 && !chosen { "sleepy" } else { "happy" } });
    }
}
// Where something is on its way from this moment of the film to the next: [x, y, which way it goes]
fn between(id, x, y, kind) {
    if this.film.len() == 0 { return [x * 1.0, y * 1.0, 0.0]; }
    let part = this.wait / pace();
    let next = this.film[0];
    if kind == "stones" { return [x + (next.stones[id][0] - x) * part, y + (next.stones[id][1] - y) * part, 0.0]; }
    for g in next.goos { if g.id == id { return [x + (g.x - x) * part, y + (g.y - y) * part, g.x - x]; } }
    [x * 1.0, y * 1.0, 0.0]
}
fn curtain(k) { switch k { "U" => 1, "R" => 2, "V" => 3, "Y" => 4, "G" => 5, _ => 6 } }

// The mill outside the room, of its own kind in each land
fn draw_around(n, land, wide, high) {
    let name = "around " + n + " " + wide + " " + high;
    let mid = wide / 2.0;
    if model(name) {
        switch n {
            0 => {
                solid_block(#{ x: mid, y: high - 20.0, z: -2.2, w: 60, h: 40, d: 2, color: land.soil, look: "rock" });
                solid_block(#{ x: mid, y: high + 0.1, z: -1.6, w: 60, h: 0.7, d: 3.6, round: 0.2, color: "leaves2", look: "grass" });
                for i in 0..9 { solid_ball(#{ x: mid - 14 + i * 3.6 + luck(i), y: -1.2 - luck(i + 5) * 5.0, z: -1.1, w: 0.8 + luck(i + 2), h: 0.6 + luck(i + 3) * 0.5, d: 0.5, color: mix(land.soil, "#ffffff", 0.22), look: "stone" }); }
                for i in 0..6 { let x = mid - 9.0 + i * 3.7; solid_block(#{ x: x, y: -2.4 - luck(i * 3 + 1) * 4.0, z: -1.1, w: 0.4, h: 0.4, d: 0.3, round: 0.05, roll: 45, color: ["gem", "door1", "star"][i % 3], look: "glow" }); }
                // The mill's foot, and its garden
                solid_block(#{ x: mid + 1.5, y: high + 2.3, z: -2.4, w: 3.4, h: 4.4, d: 2, round: 0.1, color: "#f0b6a0", look: "stone" });
                solid_block(#{ x: mid + 1.5, y: high + 1.2, z: -1.35, w: 0.9, h: 1.6, d: 0.2, round: 0.1, color: "#5a3a78" });
                solid_ball(#{ x: mid + 1.5, y: high + 3.2, z: -1.4, w: 0.9, h: 0.9, d: 0.2, color: "#fff2b0", look: "glow" });
                solid_tree(#{ x: mid - 4.2, y: high + 0.3, z: -1.8, w: 2.4, h: 3.2, color: "leaves", trunk: "#7a5a78", seed: 2 });
                solid_tree(#{ x: mid + 5.2, y: high + 0.3, z: -2.2, w: 2.0, h: 2.6, color: "leaves2", trunk: "#7a5a78", seed: 5 });
            }
            1 => {
                solid_block(#{ x: mid, y: -15.0, z: -0.6, w: wide - 1.6, h: 30, d: 1.6, color: land.soil, look: "stone" });
                for i in 0..(wide + 1) / 2 { solid_block(#{ x: 0.5 + i * 2.0 + if wide % 2 == 0 { 0.5 } else { 0.0 }, y: high + 0.4, z: -0.1, w: 1.0, h: 0.9, d: 1.3, round: 0.07, color: land.wall, look: "stone" }); }
                for i in 0..(wide - 2) / 4 { solid_block(#{ x: 2.6 + i * 4.0, y: -2.2, z: 0.25, w: 0.9, h: 1.5, d: 0.2, round: 0.2, color: "#ffe9a0", look: "glow" }); }
            }
            2 => {
                solid_block(#{ x: mid, y: high / 2.0, z: -3.5, w: 70, h: 60, d: 1, color: land.soil, look: "stone" });
                for i in 0..8 { solid_can(#{ x: mid - 14.0 + i * 4.0, y: high / 2.0, z: -2.8, w: 0.35, h: 60, color: mix("brass", land.soil, 0.35) }); }
            }
            _ => {
                solid_block(#{ x: mid, y: -20.0, z: -2.0, w: 70, h: 40, d: 5, round: 0.2, color: "leaves2", look: "grass" });
                solid_block(#{ x: mid, y: high + 0.35, z: 0.1, w: wide + 0.8, h: 0.7, d: 1.9, round: 0.25, color: "goo3" });
                // Paint that ran over the edge of the roof
                for i in 0..wide { let long = 0.3 + luck(i + wide) * 0.9; solid_block(#{ x: i + 0.5, y: high + 0.35 - long / 2.0, z: 0.98, w: 0.6, h: long, d: 0.25, round: 0.12, color: ["goo1", "goo2", "goo4", "goo5"][(i * 3 + i / 4) % 4] }); }
                solid_tree(#{ x: mid - wide / 2.0 - 1.8, y: 0, z: -1.5, w: 2.4, h: 3.4, color: "#e573a8", trunk: "#7a5a78", seed: 3 });
                solid_tree(#{ x: mid + wide / 2.0 + 1.6, y: 0, z: -1.5, w: 2.2, h: 3.0, color: "#f08abb", trunk: "#7a5a78", seed: 7 });
                for i in 0..6 { solid_can(#{ x: mid - 6.0 + i * 2.4, y: -1.9 - luck(i) * 1.6, z: 0.6, w: 0.9, h: 0.8, color: ["goo1", "goo4", "goo2", "goo5", "goo3", "goo6"][i], round: 0.08 }); }
            }
        }
        end_model();
    }
    solid_model(name, #{ x: 0, y: 0, z: 0 });
    if n == 1 { for i in 0..7 { let x = mid - 13.0 + (luck(i) * 26.0 + this.time * (0.12 + luck(i + 9) * 0.15)) % 26.0; let y = [high + 2.6, -3.4, high + 4.2, -5.6, high / 2.0, -1.6, high + 6.4][i]; for k in 0..3 { solid_ball(#{ x: x + (k - 1) * 0.9, y: y + if k == 1 { 0.25 } else { 0.0 }, z: -3.0, w: 1.7, h: 1.1, d: 0.8, color: "#ffffff" }); } } }
    if n == 2 { for i in 0..8 { let size = 2.2 + luck(i + 3) * 2.2; gear(size, #{ x: mid - 9.0 + (i % 4) * 5.6 + luck(i) * 1.5, y: if i < 4 { high + 2.0 + luck(i + 1) * 3.0 } else { -2.4 - luck(i + 2) * 3.0 }, z: -2.4, roll: this.time * 24.0 / size * if i % 2 == 0 { 1.0 } else { -1.0 } }, if i % 3 == 0 { "brass" } else { "#3fb0a6" }); } }
}
fn gear(size, at, color) {
    let name = "gear" + color;
    if model(name) {
        solid_can(#{ x: 0, y: 0, z: 0, w: 0.8, h: 0.16, tilt: 90, round: 0.02, color: color });
        for i in 0..8 { let a = i * 0.7854; solid_block(#{ x: cos(a) * 0.42, y: sin(a) * 0.42, z: 0, w: 0.18, h: 0.15, d: 0.15, round: 0.02, roll: a.to_degrees(), color: color }); }
        solid_can(#{ x: 0, y: 0, z: 0.02, w: 0.62, h: 0.15, tilt: 90, round: 0.02, color: mix(color, "ink", 0.35) });
        for i in 0..3 { solid_block(#{ z: 0.04, w: 0.62, h: 0.1, d: 0.15, round: 0.03, roll: i * 60, color: color }); }
        solid_can(#{ x: 0, y: 0, z: 0.07, w: 0.26, h: 0.15, tilt: 90, round: 0.02, color: mix(color, "light", 0.4) }); solid_can(#{ x: 0, y: 0, z: 0.1, w: 0.12, h: 0.12, tilt: 90, color: "ink" });
        end_model();
    }
    at.size = size;
    solid_model(name, at);
}

fn chip(words, x, y, size, back) { let w = size * (0.75 + words.len() * 0.45); rect(x - w / 2.0, y - size * 0.6, w, size * 1.2, size * 0.5, back); text(words, x, y + size * 0.04, size, "light"); }

// Numbers and signs on what's in the room: sizes, weights, and what each door and curtain wants
fn draw_signs() {
    let rows = this.plan.rows; let high = this.high();
    let one = 1.0 / this.across();
    let size = limit(one * 0.44, 0.026, 0.046);
    for y in 0..high { for x in 0..rows[y].len() {
        let k = rows[y].sub_string(x, 1);
        if k == "#" || k == "." { continue; }
        let at = this.seen(x + 0.5, high - y - 0.5);
        if at[0] < -0.05 || at[0] > 1.05 { continue; }
        switch k {
            "1" | "2" | "3" => chip(k, at[0], at[1] - one * 0.62, size * 1.15, "shade"),
            "A" | "B" | "C" => { let s = one * 0.42; door_sign(["A", "B", "C"].index_of(k), at[0], at[1] - one * if rows[y].sub_string(x - 1, 1) == "#" { 0.1 } else { 0.72 }, s); }
            "U" | "R" | "Y" | "V" | "G" | "N" => color_signs(curtain(k), at[0], at[1] - one * 0.78, one * 0.4),
            _ => ()
        }
    } }
    for p in this.now.plates {
        let at = this.seen(p[0] + 0.5, high - p[1] - 1.0);
        let done = p[2] >= p[3];
        let w = size * 3.4;
        rect(at[0] - w / 2.0, at[1] + one * 0.3, w, size * 1.3, size * 0.5, if done { "good" } else { "shade" });
        door_sign(p[4], at[0] - w * 0.27, at[1] + one * 0.3 + size * 0.65, size * 0.95);
        text(p[2] + "/" + p[3], at[0] + w * 0.17, at[1] + one * 0.3 + size * 0.69, size * 0.9, "light");
    }
    for i in 0..this.now.stones.len() { let s = this.between(i, this.now.stones[i][0], this.now.stones[i][1], "stones"); let at = this.seen(s[0] + 0.5, high - s[1] - 0.55); text("" + this.now.stones[i][2], at[0], at[1] + one * 0.08, one * 0.5, "light"); }
    let many = this.now.goos.len() > 1 || this.now.goos[0].size > 1;
    if this.phase == "won" { return; }
    let colors = this.plan.colors != ();
    for g in this.now.goos {
        let p = this.between(g.id, g.x, g.y, "goos");
        let at = this.seen(p[0] + 0.5, high - p[1] - 1.0 + goo_tall(g.size) + 0.3);
        if colors { color_signs(g.color, at[0], at[1] - one * 0.42, one * 0.32); }
        if many { chip("" + g.size, at[0], at[1], size, if g.id == this.pick { "button" } else { "shade" }); }
    }
    if this.tip != () && this.film.len() == 0 { this.draw_tip(one); }
}
fn door_sign(i, x, y, s) { sign(["moon", "bolt", "gem"][i], x - s / 2.0, y - s / 2.0, s, s, "door" + i); }
// The plain colors in one: a drop for blue, a heart for red, and a sun for yellow
fn color_signs(color, x, y, s) {
    let all = [];
    if color % 2 == 1 { all.push(["drop", "goo1"]); }
    if color / 2 % 2 == 1 { all.push(["heart", "goo2"]); }
    if color / 4 % 2 == 1 { all.push(["sun", "goo4"]); }
    let w = all.len() * s;
    rect(x - w / 2.0 - s * 0.2, y - s * 0.65, w + s * 0.4, s * 1.3, s * 0.5, "panel");
    for i in 0..all.len() { sign(all[i][0], x - w / 2.0 + i * s + s * 0.08, y - s * 0.42, s * 0.84, s * 0.84, all[i][1]); }
}
fn draw_tip(one) {
    let g = this.goo_with(this.tip.id);
    if g == () { return; }
    let from = this.seen(g.x + 0.5, this.high() - g.y - 1.0 + goo_tall(g.size) / 2.0);
    if this.tip.cut > 0 {
        let x = from[0] + (this.tip.cut * 1.0 / g.size - 0.5) * goo_wide(g.size) * one;
        for i in 0..5 { line(x, from[1] - one * 0.75 + i * one * 0.32, x, from[1] - one * 0.6 + i * one * 0.32, 0.01, "star"); }
        return;
    }
    let to = this.seen(this.tip.x + 0.5, this.high() - this.tip.y - 0.5);
    let far = distance(from[0], from[1], to[0], to[1]);
    let n = max((far / 0.035).to_int(), 1);
    for i in 1..n { let t = i * 1.0 / n; plain_oval(from[0] + (to[0] - from[0]) * t - 0.006, from[1] + (to[1] - from[1]) * t - sin(t * 3.14159) * min(far * 0.25, 0.1) - 0.006, 0.012, 0.012, "star"); }
    let s = one * (0.8 + 0.1 * wave(1.0, 0));
    ring(to[0] - s / 2.0, to[1] - s / 2.0, s, s, 0.008, "star");
    sign("star", to[0] - s * 0.3, to[1] - s * 0.3, s * 0.6, s * 0.6, "star");
}
fn draw_press() {
    let p = this.press;
    if p == () || !p.moved { return; }
    let one = 1.0 / this.across();
    if p.kind == "carry" {
        let at = this.square_at(p.to[0], p.to[1]); let to = this.seen(at[0] + 0.5, this.high() - at[1] - 0.5);
        frame(to[0] - one / 2.0, to[1] - one / 2.0, one, one, one * 0.2, 0.008, "star");
    }
    if p.kind == "slash" {
        line(p.from[0], p.from[1], p.to[0], p.to[1], 0.009, "light");
        let cut = this.slashed(p.from, p.to);
        if cut != () && cut[2] > 1 { chip(cut[1] + " | " + (cut[2] - cut[1]), limit(p.from[0], 0.12, 0.88), max(p.from[1] - 0.05, 0.16), 0.05, "good"); }
    }
}

/* ---- What there is in a room, and how things go in it ---- */
// These have a room from ready() as `this`. Squares are counted along the rows, so the one below is `wide` further on. A
// position is a list of whole numbers: the square, size, and color of three goos (size 0 for none, the others sorted by their
// squares), the square of each stone, and how far down the first pan of each scale is, from -1 to 1.
// `p` is the position being worked on, and `ids` which goo is which while it's shown, or ().
// Letters of the map as numbers: 0 open, 1 wall, 2 to 4 cracks, 5 to 7 doors, 8 and 9 wind up, 10 and 11 wind to the left and
// right, 12 moss, 13 the way out, and 14 to 19 curtains.

fn ready(plan) {
    let room = #{ wide: plan.rows[0].len(), high: plan.rows.len(), cells: [], weights: [], plates: [], scales: [], needs: plan.needs ?? [1, 1, 1], doors: [false, false, false], p: [0, 0, 0, 0, 0, 0, 0, 0, 0], ids: (), film: [], start: [] };
    let letters = "123ABC^*<>sXURVYGN";
    let goos = 0; let left = []; let right = []; let stones = [];
    let at = 0;
    for row in plan.rows { for k in row {
        let cell = 0;
        if k == '#' { cell = 1; } else if k != '.' {
            switch k {
                '@' => { room.p[goos * 3] = at; room.p[goos * 3 + 1] = plan.sizes[goos]; room.p[goos * 3 + 2] = if plan.colors == () { 1 } else { plan.colors[goos] }; goos += 1; }
                'o' => { stones.push(at); room.weights.push(2); }
                'O' => { stones.push(at); room.weights.push(3); }
                'a' => room.plates.push([at, 0]),
                'b' => room.plates.push([at, 1]),
                'c' => room.plates.push([at, 2]),
                '(' => left.push(at),
                ')' => right.push(at),
                _ => { cell = letters.index_of(k) + 2; }
            }
        }
        room.cells.push(cell);
        at += 1;
    } }
    room.p += stones;
    for i in 0..left.len() { room.scales.push([left[i], right[i]]); room.p.push(0); }
    room.settle();
    room.in_order();
    room.start = room.p;
    room
}

fn goo_on(at) { let p = this.p; if p[0] == at && p[1] > 0 { 0 } else if p[3] == at && p[4] > 0 { 3 } else if p[6] == at && p[7] > 0 { 6 } else { -1 } }
fn stone_on(at) { for i in 0..this.weights.len() { if this.p[9 + i] == at { return i; } } -1 }
fn pan_on(at) {
    for k in 0..this.scales.len() { let s = this.scales[k]; let by = this.p[9 + this.weights.len() + k] * this.wide; if s[0] + by == at || s[1] - by == at { return true; } }
    false
}
// How heavy all that's stacked up from a square is
fn load_on(at) {
    let sum = 0;
    loop {
        let g = this.goo_on(at);
        if g >= 0 { sum += this.p[g + 1]; } else { let s = this.stone_on(at); if s < 0 { return sum; } sum += this.weights[s]; }
        at -= this.wide;
    }
}
// Any one button of a letter opens its doors
fn see_doors() {
    if this.plates.len() == 0 { return; }
    this.doors = [false, false, false];
    for b in this.plates { if this.load_on(b[0]) >= this.needs[b[1]] { this.doors[b[1]] = true; } }
}
// Whether something fits into a square, whatever else is there. A stone's size is 9
fn fits_in(at, size, color) {
    let cell = this.cells[at];
    if cell != 0 {
        if cell == 1 { return false; }
        if cell < 5 { if size > cell - 1 { return false; } }
        // (A door never shuts on somebody)
        else if cell < 8 { if !this.doors[cell - 5] && this.goo_on(at) < 0 && this.stone_on(at) < 0 { return false; } }
        else if cell > 13 && (size == 9 || color != cell - 13) { return false; }
    }
    this.scales.len() == 0 || !this.pan_on(at)
}
// Moves a goo to a square, or into the goo there, which it joins. False when it can't be there
fn enter(g, at) {
    if this.cells[at] == 1 || this.stone_on(at) >= 0 { return false; }
    let other = this.goo_on(at);
    let size = this.p[g + 1]; let color = this.p[g + 2];
    if other < 0 {
        if !this.fits_in(at, size, color) { return false; }
        this.p[g] = at;
        return true;
    }
    size += this.p[other + 1]; color = color | this.p[other + 2];
    if !this.fits_in(at, size, color) { return false; }
    this.p[g] = at; this.p[g + 1] = size; this.p[g + 2] = color;
    this.take_out(other);
    true
}
fn take_out(g) {
    while g < 6 { for i in 0..3 { this.p[g + i] = this.p[g + 3 + i]; } if this.ids != () { this.ids[g / 3] = this.ids[g / 3 + 1]; } g += 3; }
    this.p[6] = 0; this.p[7] = 0; this.p[8] = 0;
    if this.ids != () { this.ids[2] = -1; }
}
fn in_order() {
    for n in [0, 3, 0] {
        if this.p[n + 4] == 0 || this.p[n] < this.p[n + 3] { continue; }
        for i in n..n + 3 { let was = this.p[i]; this.p[i] = this.p[i + 3]; this.p[i + 3] = was; }
        if this.ids != () { let was = this.ids[n / 3]; this.ids[n / 3] = this.ids[n / 3 + 1]; this.ids[n / 3 + 1] = was; }
    }
}

// Lets everything fall, blow, and tip until it's still
fn settle() {
    let wide = this.wide;
    // (Two winds against each other would go on for good)
    for again in 0..90 {
        let moved = false;
        this.see_doors();
        for k in 0..this.scales.len() { if this.tip_scale(k) { moved = true; } }
        for i in 0..this.weights.len() {
            let to = this.p[9 + i] + wide;
            if this.cells[to] != 1 && this.goo_on(to) < 0 && this.stone_on(to) < 0 && this.fits_in(to, 9, 0) { this.p[9 + i] = to; moved = true; }
        }
        let g = 0;
        while g < 9 {
            let size = this.p[g + 1];
            if size == 0 { break; }
            let at = this.p[g]; let cell = this.cells[at];
            let to = at + wide;
            if cell > 7 && cell < 13 {
                if (cell == 8 && size == 1) || (cell == 9 && size < 3) { to = if this.cells[at - wide] == cell { at - wide } else { at }; }
                else if cell == 10 && size == 1 { to = at - 1; }
                else if cell == 11 && size == 1 { to = at + 1; }
                else if cell == 12 && size < 3 { to = at; }
            }
            if to != at && this.enter(g, to) {
                moved = true;
                // (One that joined took another's place in the list)
                if this.p[g] != to || this.p[g + 1] != size { g = 0; continue; }
            }
            g += 3;
        }
        if !moved { return; }
        if this.ids != () { this.film.push(this.shown()); }
    }
}

// Tips a scale a square toward its heavier side, with all that's on it
fn tip_scale(k) {
    let wide = this.wide; let slot = 9 + this.weights.len() + k;
    let off = this.p[slot];
    let tops = [this.scales[k][0] + off * wide, this.scales[k][1] - off * wide];
    let more = this.load_on(tops[0] - wide) - this.load_on(tops[1] - wide);
    let want = if more > 0 { 1 } else if more < 0 { -1 } else { 0 };
    if want == off { return false; }
    let by = if want > off { 1 } else { -1 };
    let low = if by > 0 { tops[0] } else { tops[1] }; let up = if by > 0 { tops[1] } else { tops[0] };
    if this.cells[low + wide] == 1 || this.goo_on(low + wide) >= 0 || this.stone_on(low + wide) >= 0 { return false; }
    let size = 9; let color = 0; let top = up - wide;
    loop {
        let g = this.goo_on(top);
        if g >= 0 { size = this.p[g + 1]; color = this.p[g + 2]; } else if this.stone_on(top) >= 0 { size = 9; color = 0; } else { break; }
        top -= wide;
    }
    if this.cells[up - wide] == 1 || (top < up - wide && !this.fits_in(top, size, color)) { return false; }
    for one in [[low, wide], [up, -wide]] {
        let riders = [];
        let top = one[0] - wide;
        loop {
            let g = this.goo_on(top);
            if g < 0 { let s = this.stone_on(top); if s < 0 { break; } g = 9 + s; }
            riders.push(g);
            top -= wide;
        }
        for r in riders { this.p[r] += one[1]; }
    }
    this.p[slot] = off + by;
    true
}

// What one step does to `p`, before all is still again: which goo (0 to 2), and r, l, u, d, or how much of it stays left of a
// cut. Gives 0 when nothing comes of it, 1, or 2 when it pushed or joined
fn move_goo(i, way) {
    let g = i * 3; let wide = this.wide;
    let at = this.p[g]; let size = this.p[g + 1]; let color = this.p[g + 2];
    if way == "u" || way == "d" {
        let to = if way == "u" { at - wide } else { at + wide };
        if size > 2 || this.cells[at] != 12 || (way == "u" && this.cells[to] != 12) { return 0; }
        let many = this.p[4] + this.p[7];
        return if !this.enter(g, to) { 0 } else if this.p[4] + this.p[7] != many { 2 } else { 1 };
    }
    if way == "r" || way == "l" {
        let by = if way == "r" { 1 } else { -1 };
        let to = at + by; let free = this.cells[to] != 1;
        if free {
            let joins = this.goo_on(to) >= 0;
            if this.enter(g, to) { return if joins { 2 } else { 1 }; }
            let s = this.stone_on(to); let next = to + by;
            // (Not from under something)
            if s >= 0 && size >= this.weights[s] && this.cells[next] != 1 && this.stone_on(to - wide) < 0 && this.goo_on(to - wide) < 0 && this.goo_on(next) < 0 && this.stone_on(next) < 0 && this.fits_in(next, 9, 0) {
                this.p[9 + s] = next;
                return if this.enter(g, to) { 2 } else { 0 };
            }
        }
        // Small ones climb a step
        if size > 2 || this.cells[to - wide] == 1 || this.cells[at - wide] == 1 || this.goo_on(at - wide) >= 0 || this.stone_on(at - wide) >= 0 || !this.fits_in(at - wide, size, color) { return 0; }
        let joins = this.goo_on(to - wide) >= 0;
        return if !this.enter(g, to - wide) { 0 } else if joins { 2 } else { 1 };
    }
    let left = parse_int(way);
    if this.p[7] > 0 || left < 1 || left >= size { return 0; }
    // One part stays, and the other goes to the right of it, or to the left when there's no room
    let stays = left; let goes = size - left; let to = at + 1;
    if !this.has_room(to, goes, color) { stays = goes; goes = left; to = at - 1; if !this.has_room(to, goes, color) { return 0; } }
    let n = if this.p[4] == 0 { 3 } else { 6 };
    this.p[g + 1] = stays;
    this.p[n] = to; this.p[n + 1] = goes; this.p[n + 2] = color;
    if this.ids != () { let fresh = 0; while this.ids.contains(fresh) { fresh += 1; } if stays >= goes { this.ids[n / 3] = fresh; } else { this.ids[n / 3] = this.ids[i]; this.ids[i] = fresh; } }
    1
}
fn has_room(at, size, color) { this.cells[at] != 1 && this.goo_on(at) < 0 && this.stone_on(at) < 0 && this.fits_in(at, size, color) }

fn is_out(p) { p[4] == 0 && this.cells[p[0]] == 13 }

// The position after a step, or () when nothing comes of it. `did` says what the step did besides
fn after(p, i, way) {
    this.p = p;
    this.see_doors();
    this.did = this.move_goo(i, way);
    if this.did == 0 { return (); }
    if this.ids != () { this.film.push(this.shown()); }
    this.settle();
    this.in_order();
    if this.p == p { () } else { this.p }
}

// For search(): every step from a position and where it leads, or true at the way out
fn steps_from(p) {
    if this.is_out(p) { return true; }
    let all = [];
    for i in 0..3 {
        let size = p[i * 3 + 1];
        if size == 0 { break; }
        for way in if this.cells[p[i * 3]] == 12 { ["r", "l", "u", "d"] } else { ["r", "l"] } { let to = this.after(p, i, way); if to != () { all.push([i + way, to]); } }
        if p[7] == 0 { for n in 1..size { let to = this.after(p, i, "" + n); if to != () { all.push([i + ("" + n), to]); } } }
    }
    all
}

// How it looks at `p`, to draw
fn shown() {
    let wide = this.wide; let p = this.p; let n = this.weights.len();
    this.see_doors();
    let now = #{ goos: [], stones: [], pans: [], doors: [], plates: [], won: this.is_out(p) };
    for i in 0..3 { let g = i * 3; if p[g + 1] > 0 { now.goos.push(#{ id: this.ids[i], x: p[g] % wide, y: p[g] / wide, size: p[g + 1], color: p[g + 2] }); } }
    for i in 0..n { now.stones.push([p[9 + i] % wide, p[9 + i] / wide, this.weights[i]]); }
    for k in 0..this.scales.len() { let s = this.scales[k]; let off = p[9 + n + k]; now.pans.push([s[0] % wide, s[0] / wide + off, s[1] % wide, s[1] / wide - off]); }
    for at in 0..this.cells.len() { let cell = this.cells[at]; if cell > 4 && cell < 8 { now.doors.push(this.doors[cell - 5] || this.goo_on(at) >= 0 || this.stone_on(at) >= 0); } }
    for b in this.plates { now.plates.push([b[0] % wide, b[0] / wide, this.load_on(b[0]), this.needs[b[1]], b[1]]); }
    now
}

// The steps that take one goo to a square, or as near as it gets: by itself when it can, or else joining others and pushing
// stones on its way
fn way_to(p, i, x, y) {
    let wide = this.wide; let best_far = 99.0; let best = [];
    this.ids = [0, 1, 2]; for k in 0..3 { if k != i { this.ids[k] = -2 - k; } else { this.ids[k] = 7; } }
    let first = this.ids; let keep = this.film;
    for most in [1, 2] {
        let line = [[p, first, -1, "", 0]]; let seen = #{}; seen["" + p] = true;
        let k = 0;
        while k < line.len() && line.len() < 260 && best_far > 0.0 {
            let one = line[k];
            let who = one[1].index_of(7);
            let at = one[0][who * 3];
            let far = abs(at % wide - x) + abs(at / wide - y) * 1.4;
            if far < best_far - 0.01 {
                best_far = far; best = [];
                let j = k; while line[j][2] >= 0 { best.insert(0, line[line[j][2]][1].index_of(7) + line[j][3]); j = line[j][2]; }
                if far < 0.5 { break; }
            }
            if !this.is_out(one[0]) { for way in if this.cells[at] == 12 { ["r", "l", "u", "d"] } else { ["r", "l"] } {
                this.ids = one[1]; this.film = [];
                let to = this.after(one[0], who, way);
                if to == () || this.did > most || this.ids.index_of(7) < 0 { continue; }
                let name = "" + to + this.ids.index_of(7);
                if name in seen { continue; }
                seen[name] = true;
                line.push([to, this.ids, k, way, 0]);
            } }
            k += 1;
        }
        if best_far < 0.5 { break; }
    }
    this.film = keep; this.ids = ();
    best
}

// A shutter over a hole in the floor: boards in a frame, with a ring to lift it by
fn hatch(c, at) {
    if model("hatch" + c) {
        put_box(0, -0.03, 0, 0.98, 0.22, 1.15, mix(c, "ink", 0.35), 0.04); for i in 0..4 { put_box((i - 1.5) * 0.23, 0.02, 0, 0.215, 0.24, 1.08, if i % 2 == 0 { c } else { mix(c, "light", 0.22) }, 0.03); }
        for q in [-1, 1] { put_box(0, 0.04, q * 0.42, 0.99, 0.25, 0.12, "brass", 0.03); } solid_can(#{ y: 0, z: 0.57, w: 0.2, h: 0.05, tilt: 90, round: 0.02, color: "brass" }); solid_can(#{ y: 0, z: 0.58, w: 0.11, h: 0.05, tilt: 90, color: "ink" });
        end_model();
    }
    solid_model("hatch" + c, at);
}
// A weight, 1 tall, with its foot at 0: the heavy one is iron with rivets, bands, and a handle; the light one is a round-shouldered stone
fn build_weight(heavy) {
    if heavy {
        put_box(0, 0.41, 0, 1.0, 0.82, 0.98, "#4c5478", 0.09); for y in [0.12, 0.7] { put_box(0, y, 0, 1.03, 0.13, 1.01, "#7d88b4", 0.04); for q in 0..4 { put_ball((q - 1.5) * 0.27, y, 0.51, 0.075, "#c3cce8"); } }
        for s in [-1, 1] { put_box(s * 0.24, 0.87, 0, 0.12, 0.18, 0.2, "#7d88b4", 0.03); } put_rod(0, 0.94, 0, 0.12, 0.56, "#c3cce8", 0, 90);
        solid_can(#{ y: 0.41, z: 0.49, w: 0.36, h: 0.07, tilt: 90, round: 0.02, color: "#7d88b4" });
    } else {
        solid_block(#{ y: 0.3, w: 1.0, h: 0.6, d: 1.0, round: 0.16, color: "#6d76a0", look: "rock", seed: 4 }); solid_block(#{ x: 0.02, y: 0.68, w: 0.84, h: 0.62, d: 0.88, round: 0.2, color: "#7f89b4", look: "rock", seed: 9 });
        for q in 0..3 { put_egg([-0.3, 0.26, -0.02][q], [0.94, 0.9, 0.97][q], [0.2, 0.26, 0.05][q], 0.34, 0.1, 0.4, "moss"); }
    }
}
