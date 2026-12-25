// Goo Shuffle: goos hide under cups, the cups move, and the player says where the goos are.
// A show in `content` is [name, cups, how they stand (row, ring, or block), goos, moves in a round, seconds for a move,
// tricks]. Which cups move is worked out anew each time from this.luck, so nobody learns a show by heart, and today's is the
// same for everybody. A move is #{ ways: [[from place, to place, to the side, up], ...], feint, leap, spin, name }.

fn theme() { #{ button: "#e0457b", panel: "#fffdf8", path: "#ffe2a6", closed: "#8d80b8", good: "#24965a", shade: "#1a1238d8" } }
fn journey() {
    let names = []; for p in 0..3 { for s in content("shows" + p) { names.push(s[0]); } }
    #{ pages: ["The Back Yard", "The Village Green", "The Moon Fair"], each: 10, names: names, wild: "Encore" }
}
fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, tries: 0, luck: 1, seen: [],
        time: 0.0, phase: "show", wait: 0.0, show: #{}, round: 0, slots: [], goos: [], found: [], moves: [], at: 0, slow: 1.0, misses: 0, picked: -1, first: [], right: false, disc: 0.0, look: [], trick: ""
    };
    game.trek_play(1);
    game.tell("start");
    game
}
fn goo_names() { ["Bean", "Pea"] }

/* ---- Shows ---- */

fn begin(n) {
    let show = if n == 0 { make_level(12, today()) } else if n > trek_last() { make_level(n - trek_last()) } else { let s = content("shows" + (n - 1) / 10)[(n - 1) % 10]; #{ name: s[0], cups: s[1], shape: s[2], goos: s[3], moves: s[4], pace: s[5], tricks: words_of(s[6]) } };
    show.rounds = if n == 0 { 5 } else if n > 0 && n < 4 { 2 } else { 3 };
    this.tries += 1;
    this.luck = if n == 0 { (today() * 7919 + 11) % 2000000011 } else { (n * 104729 + this.tries * 15485863 + 77) % 2000000011 };
    this.show = show;
    this.round = 0; this.misses = 0; this.slow = 1.0; this.disc = 0.0;
    this.look = look_for(show);
    if n > 10 && n <= 30 && n % 10 == 1 { this.tell("land" + (n - 1) / 10); }
    let slots = []; for i in 0..show.cups { slots.push(i); }
    this.slots = slots;
    this.goos = [];
    for i in 0..show.goos { let c = this.dice(show.cups); while this.goos.contains(c) { c = this.dice(show.cups); } this.goos.push(c); }
    // A trick nobody has shown this player yet is shown first, with glass cups
    let fresh = ();
    for t in show.tricks { if fresh == () && !this.seen.contains(t) { fresh = t; } }
    if fresh != () { this.show_trick(fresh); } else { this.new_round(); }
}
fn words_of(text) { let all = []; for w in text.split(" ") { if w != "" { all.push(w); } } all }
fn make(plan) {
    let shape = words_of(plan.shape);
    let tricks = []; for t in ["circle", "hop", "pair", "feint", "leap", "turn"] { if plan[t] { tricks.push(t); } }
    let cups = parse_int(shape[0]);
    #{ name: "Encore", cups: cups, shape: shape[1], goos: if plan.two { 2 } else { 1 }, moves: plan.moves - if plan.two { 1 } else { 0 }, pace: plan.pace + if plan.two { 0.07 } else { 0.0 }, tricks: tricks }
}

/* ---- Where cups stand, and how they get about ---- */

fn places_of(show) {
    let n = show.cups;
    let all = [];
    for i in 0..n {
        all.push(switch show.shape {
            "ring" => { let a = i * 6.28318 / n + if n == 5 { 3.14159 } else { 0.5236 }; let r = if n == 5 { 1.5 } else { 1.72 }; [sin(a) * r * 1.08, cos(a) * r] }
            "block" => [(i % 3 - 1) * 1.75, (i / 3) * 1.8 - 0.9],
            _ => [(i - (n - 1) / 2.0) * 1.3, 0.45]
        });
    }
    all
}
fn swap(a, b) { #{ name: "swap", ways: [[a, b, 1.0, 0.0], [b, a, 1.0, 0.0]] } }
// Where something is on its way from one place to another, `t` from 0 to 1
fn on_way(places, g, t, feint) {
    let a = places[g[0]]; let b = places[g[1]];
    let e = t * t * (3.0 - 2.0 * t);
    let arc = sin(t * 3.14159);
    if feint { e = arc * 0.42; arc = sin(t * 6.28318) * 0.5; }
    let dx = b[0] - a[0]; let dz = b[1] - a[1];
    let far = max(sqrt(dx * dx + dz * dz), 0.01);
    let side = min(far * 0.45, 1.6) * g[2] * arc;
    [a[0] + dx * e - dz / far * side, g[3] * abs(arc), a[1] + dz * e + dx / far * side]
}
// Every place's cup in the middle of a move, as [x, y, z] by the place it left
fn all_on_way(places, move, t) {
    let all = [];
    let n = places.len();
    if move.spin != () {
        let e = t * t * (3.0 - 2.0 * t) * move.spin / 57.29578;
        let c = cos(e); let s = sin(e);
        for p in places { all.push([p[0] * c + p[1] * s, 0.0, p[1] * c - p[0] * s]); }
        return all;
    }
    for p in places { all.push([p[0], 0.0, p[1]]); }
    for g in move.ways { all[g[0]] = on_way(places, g, t, move.feint ?? false); }
    all
}
// Whether no cup goes through another
fn clear(places, move) {
    for step in 1..10 {
        let all = all_on_way(places, move, step / 10.0);
        for i in 0..all.len() { for j in i + 1..all.len() {
            let dx = all[i][0] - all[j][0]; let dz = all[i][2] - all[j][2];
            if dx * dx + dz * dz < 1.02 && abs(all[i][1] - all[j][1]) < 1.12 { return false; }
        } }
    }
    true
}
// Which place each place's cup ends at
fn ends_of(places, move) {
    let to = []; for i in 0..places.len() { to.push(i); }
    if move.feint ?? false { return to; }
    if move.spin != () {
        let all = all_on_way(places, move, 1.0);
        for i in 0..places.len() { let best = 0; let far = 99.0; for j in 0..places.len() { let d = distance(all[i][0], all[i][2], places[j][0], places[j][1]); if d < far { far = d; best = j; } } to[i] = best; }
        return to;
    }
    for g in move.ways { to[g[0]] = g[1]; }
    to
}
fn circle_move(show, back) {
    let n = show.cups;
    if show.shape == "ring" { return #{ name: "circle", ways: [], spin: if back { -360.0 / n } else { 360.0 / n } }; }
    let way = if show.shape == "block" { [0, 1, 2, 5, 4, 3] } else { let w = []; for i in 0..n { w.push(i); } w };
    if back { way.reverse(); }
    let go_all = [];
    for i in 0..n { let last = show.shape == "row" && i == n - 1; go_all.push([way[i], way[(i + 1) % n], if last { if back { 1.0 } else { -1.0 } } else { 0.0 }, 0.0]); }
    #{ name: "circle", ways: go_all }
}
fn hop_move(show, a, b) {
    let all = [[a, b, 0.0, 1.95]];
    if show.shape == "row" { let step = if b > a { 1 } else { -1 }; let i = a; while i != b { all.push([i + step, i, 0.0, 0.0]); i += step; } }
    else { all.push([b, a, 0.0, 0.0]); }
    #{ name: "hop", ways: all }
}
// A move of some kind, from the place of a cup that matters more often than not
fn think_of(trick, places, slots, goos) {
    let show = this.show;
    let n = show.cups;
    let a = if this.dice(10) < 7 { slots[goos[this.dice(goos.len())]] } else { this.dice(n) };
    let b = this.dice(n); while b == a { b = this.dice(n); }
    switch trick {
        "circle" => circle_move(show, this.dice(2) == 0),
        "hop" => { if show.shape != "row" || abs(a - b) > 2 { b = -1; for tries in 0..20 { let k = this.dice(n); if k != a && distance(places[a][0], places[a][1], places[k][0], places[k][1]) < 2.7 { b = k; break; } } if b < 0 { return (); } } hop_move(show, a, b) }
        "pair" => {
            if n < 4 { return (); }
            let c = this.dice(n); let d = this.dice(n);
            if c == d || c == a || c == b || d == a || d == b { return (); }
            #{ name: "pair", ways: swap(a, b).ways + swap(c, d).ways }
        }
        "feint" => { let m = swap(a, b); m.feint = true; m.name = "feint"; m }
        "turn" => { let by = switch show.shape { "ring" => 720.0 / n, _ => 180.0 }; #{ name: "turn", ways: [], spin: if this.dice(2) == 0 { by } else { -by }, disc: true } }
        "leap" => {
            let who = this.dice(goos.len());
            let from = slots[goos[who]]; let to = this.dice(n);
            for g in goos { if slots[g] == to { return (); } }
            if distance(places[from][0], places[from][1], places[to][0], places[to][1]) > 2.8 { return (); }
            #{ name: "leap", ways: [], leap: [who, from, to] }
        }
        _ => { let m = swap(a, b); if this.dice(2) == 0 { for i in 0..2 { m.ways[i][2] = -1.0; } } m }
    }
}
fn a_move(trick, places, slots, goos) {
    for i in 0..40 { let m = this.think_of(trick, places, slots, goos); if m != () && clear(places, m) { return m; } }
    for i in 0..60 { let m = this.think_of("swap", places, slots, goos); if clear(places, m) { return m; } }
    swap(0, 1)
}
// After a move: where every cup stands, and which one each goo is in
fn after(places, move, slots, goos) {
    let to = ends_of(places, move);
    for i in 0..slots.len() { slots[i] = to[slots[i]]; }
    if move.leap != () { goos[move.leap[0]] = slots.index_of(move.leap[2]); }
    #{ slots: slots, goos: goos }
}
fn plan_round() {
    let show = this.show;
    let places = places_of(show);
    let slots = this.slots; let goos = this.goos;
    let all = [];
    let last = "";
    for i in 0..show.moves {
        // (No more than half of the moves are tricks, and never the same trick twice running)
        let trick = "swap";
        if show.tricks.len() > 0 && this.dice(100) < 55 { let t = show.tricks[this.dice(show.tricks.len())]; if t != last { trick = t; } }
        if i == 0 && show.tricks.len() > 0 && this.round == 0 { trick = show.tricks[show.tricks.len() - 1]; }
        let m = this.a_move(trick, places, slots, goos);
        all.push(m); last = m.name;
        let now = after(places, m, slots, goos);
        slots = now.slots; goos = now.goos;
    }
    this.moves = all;
}

/* ---- Rounds ---- */

fn new_round() {
    this.plan_round();
    this.first = [this.slots, this.goos, this.disc];
    this.found = []; for g in this.goos { this.found.push(false); }
    this.phase = "show"; this.wait = 0.0; this.at = 0; this.picked = -1;
}
fn show_trick(trick) {
    this.seen.push(trick);
    let places = places_of(this.show);
    this.first = [this.slots, this.goos, this.disc];
    this.moves = [this.a_move(trick, places, this.slots, this.goos)];
    let now = after(places, this.moves[0], this.slots, this.goos);
    this.moves.push(this.a_move(trick, places, now.slots, now.goos));
    this.found = []; for g in this.goos { this.found.push(false); }
    this.phase = "trick"; this.wait = 0.0; this.at = 0; this.picked = -1; this.trick = trick;
    sound("trick");
}
fn once_more() {
    // The same moves again, slower
    this.misses += 1; this.slow = min(this.slow * 1.3, 2.2);
    this.slots = this.first[0]; this.goos = this.first[1]; this.disc = this.first[2];
    for i in 0..this.found.len() { this.found[i] = false; }
    this.phase = "show"; this.wait = 0.0; this.at = 0; this.picked = -1;
    sound("tap");
}
fn time_of(move) {
    let pace = this.show.pace * this.slow * if this.phase == "trick" { 1.4 } else { 1.0 };
    let far = 1.3;
    if move.leap != () { return pace * 1.5; }
    if move.spin != () { return pace * if abs(move.spin) > 100.0 { 1.7 } else { 1.1 }; }
    let places = places_of(this.show);
    for g in move.ways { far = max(far, distance(places[g[0]][0], places[g[0]][1], places[g[1]][0], places[g[1]][1])); }
    pace * (0.72 + far * 0.215)
}
fn stars_now() { max(3 - this.misses, 1) }

fn on_frame(seconds) {
    let seconds = min(seconds, 0.05);
    this.time += seconds;
    if this.talk_frame(seconds) { return true; }
    if this.on_map() { return true; }
    this.wait += seconds;
    switch this.phase {
        // The goos wave, and the cups come down
        "show" => { if this.wait > show_time() { sound("down"); this.phase = "move"; this.wait = -0.25; } }
        "trick" | "move" => {
            let first = if this.phase == "trick" { 1.6 } else { 0.0 };
            if this.at >= this.moves.len() {
                if this.phase == "trick" { if this.wait > first + 0.5 { this.new_round(); } } else if this.wait > 0.2 { this.phase = "ask"; this.wait = 0.0; }
                return true;
            }
            let m = this.moves[this.at];
            if this.wait >= first && this.wait - seconds < first { sound(switch m.name { "hop" | "leap" => "hop", "turn" => "turn", _ => "slide" }); }
            if this.wait >= first + this.time_of(m) + 0.05 {
                let now = after(places_of(this.show), m, this.slots, this.goos);
                this.slots = now.slots; this.goos = now.goos;
                if m.disc ?? false { this.disc += m.spin; }
                this.at += 1; this.wait = first - 0.0001;
            }
        }
        "lift" => {
            if this.wait > if this.right { 0.9 } else { 2.0 } {
                if !this.right { this.misses += 1; this.slow = min(this.slow * 1.15, 2.2); this.new_round(); return true; }
                if this.found.contains(false) { this.phase = "ask"; this.wait = 0.0; return true; }
                this.round += 1;
                if this.round < this.show.rounds { this.new_round(); return true; }
                this.phase = "won"; this.wait = 0.0;
                fireworks(["bean", "pea", "star", "cup"], 0.45);
                if this.trek.level == trek_last() { this.tell("end"); }
            }
        }
        _ => {}
    }
    true
}
fn show_time() { 1.9 }
fn choose(cup) {
    if this.phase != "ask" || cup < 0 || cup >= this.slots.len() { return false; }
    for i in 0..this.goos.len() { if this.goos[i] == cup && this.found[i] { return false; } }
    this.picked = cup; this.wait = 0.0; this.phase = "lift"; this.right = false;
    for i in 0..this.goos.len() { if this.goos[i] == cup { this.found[i] = true; this.right = true; } }
    // (Kept at once, so leaving before the end card doesn't lose it)
    if this.right && !this.found.contains(false) && this.round + 1 >= this.show.rounds { this.trek_won(this.stars_now()); }
    sound(if this.right { "found" } else { "empty" }); if this.right && !this.found.contains(false) { sound("cheer"); }
    true
}

/* ---- Pressing ---- */

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if key == "m" || key == "Escape" { if this.on_map() { return this.trek_play(this.trek.level); } this.open_trek(); return "keep"; }
    if this.on_map() { return false; }
    if key == "s" && this.phase == "ask" { this.once_more(); return "keep"; }
    if ["1", "2", "3", "4", "5", "6"].contains(key) { return if this.choose(this.from_left(parse_int(key))) { "keep" } else { false }; }
    false
}
// The cup that stands at a number from the left, and the farther one first where two stand in line
fn from_left(n) {
    let order = this.left_order();
    if n < 1 || n > order.len() { return -1; }
    this.slots.index_of(order[n - 1])
}
fn left_order() {
    let places = places_of(this.show);
    let left = []; for i in 0..places.len() { left.push(i); }
    left.sort(|a, b| { let d = places[a][0] * 10.0 + places[a][1] - places[b][0] * 10.0 - places[b][1]; if d < 0.0 { -1 } else if d > 0.0 { 1 } else { 0 } });
    left
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.phase == "won" { return this.trek_end_spots(); }
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }];
    if this.phase == "ask" {
        all.push(#{ id: "once", x: 0.85, y: 0.03, w: 0.12, h: 0.12, label: "Show the same moves again, slower, for a star" });
        let order = this.left_order();
        for n in 0..order.len() {
            let cup = this.slots.index_of(order[n]);
            let done = false; for i in 0..this.goos.len() { if this.goos[i] == cup && this.found[i] { done = true; } }
            if done { continue; }
            let b = this.look[order[n]];
            all.push(#{ id: "cup" + cup, x: b[0], y: b[1], w: b[2], h: b[3], label: "Cup " + (n + 1) + " from the left" });
        }
    }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if !this.on_map() {
        if id == "once" { this.once_more(); return "keep"; }
        if id.starts_with("cup") { return if this.choose(parse_int(id.sub_string(3))) { "keep" } else { false }; }
    }
    this.trek_spot(id)
}
fn status() { "" }
fn finished() { false }
fn share() {
    if this.trek.level == 0 && this.phase == "won" { return "Today's Goo Shuffle: " + this.stars_now() + " of 3 stars."; }
    if this.trek.reached < 2 { return ""; }
    let got = 0; for s in this.trek.stars { got += s; }
    "I kept my eye on the goo through " + counted(min(this.trek.reached - 1, 30), "show") + " and won " + counted(got, "star") + "."
}

/* ---- Drawing ---- */

fn width_of(show) { switch show.shape { "row" => max(show.cups * 1.3 + 0.4, 4.6), "block" => 5.0, _ => 5.0 } }
fn see(wide) { let k = wide / 5.8; camera(0, 1.0 + 4.7 * k, 0.1 + 7.4 * k, 0, 0.75, -0.55 * k, 36); }
// Where each place's cup is on the screen, worked out once
fn look_for(show) {
    see(width_of(show));
    let all = [];
    for p in places_of(show) {
        let mid = on_screen(p[0], 0.55, p[1]); let side = on_screen(p[0] + 0.62, 0.55, p[1]);
        let top = on_screen(p[0], 1.2, p[1]); let low = on_screen(p[0], -0.1, p[1] + 0.4);
        let w = min((side.x - mid.x) * 2.0, 0.3);
        all.push([mid.x - w / 2.0, top.y, w, low.y - top.y]);
    }
    all
}

fn make_cups() {
    for glass in [false, true] {
        if model(if glass { "glass cup" } else { "cup" }) {
            let c = if glass { "glass" } else { "cup" }; let b = if glass { "#ffffff70" } else { "band" };
            solid_can(#{ y: 0.55, w: 0.98, h: 1.06, top: 0.76, round: 0.1, color: c });
            solid_can(#{ y: 0.07, w: 1.05, h: 0.13, round: 0.05, color: b });
            solid_can(#{ y: 0.78, w: 0.85, h: 0.1, top: 0.98, color: b });
            if !glass { for i in 0..8 { let a = i * 0.7854; solid_star(#{ x: sin(a) * 0.46, y: 0.42, z: cos(a) * 0.46, w: 0.25, h: 0.25, d: 0.06, turn: a * 57.29578, tilt: -6, color: "star" }); } }
            end_model();
        }
    }
}
fn bulb(x, y, z, i) { solid_ball(#{ x: x, y: y, z: z, size: 0.2, color: ["#ffd34d", "#ff8fb0", "#7fe0ff", "#a5f08a"][i % 4], look: "glow" }); }
fn draw_place(land) {
    if model("place" + land) {
        switch land {
            0 => {
                solid_block(#{ y: -2.6, z: -4, w: 44, h: 1, d: 26, color: "#5fae4e", look: "grass" });
                for i in 0..17 { solid_block(#{ x: (i - 8) * 0.95, y: -0.9, z: -6.2, w: 0.8, h: 2.9 + (i % 2) * 0.14, d: 0.16, round: 0.07, color: if i % 2 == 0 { "#8f7ad6" } else { "#7f69ca" } }); }
                for y in [-1.4, -0.1] { solid_block(#{ y: y, z: -6.33, w: 17, h: 0.2, d: 0.14, color: "#6a55b4" }); }
                for i in 0..6 { solid_can(#{ x: -7.5 + i * 3.0, y: -1.9, z: -5.4, w: 0.5, h: 0.5, top: 1.3, color: "#ff8a5c" }); for k in 0..4 { solid_ball(#{ x: -7.5 + i * 3.0 + sin(k * 1.57) * 0.18, y: -1.45 + (k % 2) * 0.12, z: -5.4 + cos(k * 1.57) * 0.18, size: 0.26, color: ["#ffd34d", "#ff7fae", "#ffffff"][i % 3] }); } }
                for i in 0..7 { solid_tree(#{ x: (i - 3) * 2.9 + luck(i) * 0.8, y: -2.1, z: -9.5 - luck(i + 9) * 2.0, w: 3.0, h: 4.4 + luck(i + 4) * 1.2, color: ["#5aa844", "#6fb84c", "#4a9a55"][i % 3], trunk: "#7a5a9c", seed: i + 1 }); }
            }
            1 => {
                solid_block(#{ y: -2.6, z: -4, w: 44, h: 1, d: 26, color: "#4f9a5c", look: "grass" });
                for i in 0..5 {
                    let x = (i - 2) * 3.3; let c = ["#ff9a6b", "#6fc4e8", "#ffd074", "#c79cf0", "#8fd694"][i];
                    solid_block(#{ x: x, y: -0.9, z: -8, w: 2.5, h: 2.6, d: 2, round: 0.06, color: c });
                    solid_can(#{ x: x, y: 1.15, z: -8, w: 3.2, h: 1.7, top: 0.04, round: 0.03, color: "#4d4a96" });
                    for k in [-0.6, 0.6] { solid_block(#{ x: x + k, y: -0.6, z: -6.98, w: 0.5, h: 0.62, d: 0.08, round: 0.04, color: "#ffe9a8", look: "glow" }); }
                }
            }
            _ => {
                solid_block(#{ y: -2.6, z: -4, w: 44, h: 1, d: 26, color: "#4a3a8c" });
                // Curtains, tied with gold
                for s in [-1, 1] { for i in 0..8 { solid_can(#{ x: s * (2.7 + i * 0.52), y: 1.2, z: -5.4 + (i % 2) * 0.24, w: 0.68, h: 9, color: if i % 2 == 0 { "#b83a78" } else { "#9c2c68" } }); } solid_can(#{ x: s * 3.1, y: -0.2, z: -5.0, w: 1.4, h: 0.16, round: 0.07, color: "#ffd34d" }); }
                solid_ball(#{ x: 0, y: 1.3, z: -11, w: 5.2, h: 5.2, d: 0.6, color: "#fff2c2", look: "glow" });
            }
        }
        // A string of lights over it all
        for i in 0..15 { let x = (i - 7) * 0.85; let y = 3.0 + x * x * 0.018 - abs(sin(i * 0.9)) * 0.1; bulb(x, y, -3.6, i); }
        solid_track_line();
        end_model();
    }
    solid_model("place" + land, #{ x: 0 });
}
fn solid_track_line() { for i in 0..14 { let x = (i - 6.5) * 0.85; let y = 3.1 + x * x * 0.018; solid_can(#{ x: x, y: y, z: -3.6, w: 0.03, h: 0.9, roll: 90, color: "#2b2150" }); } }

fn draw() {
    let map = this.on_map();
    let show = this.show;
    let land = if map { this.trek.page } else if this.trek.level == 0 { 1 } else { trek_page(this.trek.level) };
    see(if map { 5.6 } else { width_of(show) });
    switch land { 0 => { sky("#5a62c8", "#ffb48a"); sunlight(-0.5, 0.75, 0.5, 0.95); } 1 => { sky("#3a3f96", "#f08fa0"); sunlight(-0.4, 0.8, 0.5, 0.85); } _ => { sky("#191544", "#5a3f9c"); sunlight(-0.3, 0.8, 0.5, 0.8); } }
    make_cups();
    draw_place(land);
    // The table: a drum with a cloth over it, and a disc that can turn
    if model("table") {
        solid_can(#{ y: -1.2, w: 7.0, h: 2.2, top: 1.0, color: "#4a3a9c" });
        for i in 0..28 { let a = i * 0.2244; solid_ball(#{ x: sin(a) * 3.5, y: -0.28, z: cos(a) * 3.5, w: 0.74, h: 0.62, d: 0.3, turn: a * 57.29578, color: if i % 2 == 0 { "#ffd34d" } else { "#fff1d6" } }); }
        solid_can(#{ y: -0.12, w: 7.2, h: 0.2, round: 0.09, color: "#6b56cc" });
        end_model();
    }
    if model("disc") {
        solid_can(#{ y: -0.005, w: 6.5, h: 0.05, round: 0.02, color: "#8570e0" });
        solid_can(#{ y: 0.01, w: 5.9, h: 0.05, round: 0.02, color: "#5f4bc0" });
        for i in 0..10 { let a = i * 0.62832; solid_ball(#{ x: sin(a) * 3.09, y: 0.03, z: cos(a) * 3.09, w: 0.16, h: 0.05, d: 0.16, color: if i % 5 == 0 { "#ff8fb0" } else { "#ffd34d" } }); }
        end_model();
    }
    let k = if map { 1.0 } else { max(1.0, width_of(show) / 6.0) };
    solid_model("table", #{ size: k, y: 0 });
    let disc = this.disc;
    let move = if !map && (this.phase == "move" || this.phase == "trick") && this.at < this.moves.len() { this.moves[this.at] } else { () };
    let t = 0.0;
    if move != () { t = limit((this.wait - if this.phase == "trick" { 1.6 } else { 0.0 }) / this.time_of(move), 0.0, 1.0); if move.disc ?? false { disc += move.spin * t * t * (3.0 - 2.0 * t); } }
    solid_model("disc", #{ size: k, turn: disc, y: 0 });
    this.draw_fumble(move, map);
    if !map { this.draw_crowd(k); }
    if map { this.draw_trek(); this.draw_talk(); return; }
    this.draw_cups(places_of(show), move, t);
    this.draw_words();
    this.draw_talk();
}
// Those who watch, beside Fumble. They keep still while the cups move, and none looks like Bean or Pea
fn draw_crowd(k) {
    let glad = if this.phase == "won" || this.phase == "lift" && this.right { 1.0 } else { 0.0 };
    let places = []; for i in 0..6 { let s = if i % 2 == 0 { -1.0 } else { 1.0 }; places.push([s * (1.75 + (i / 2) * 0.85), -0.75, -4.1 * k + (i / 2) * 0.25, -s * 12.0]); }
    draw_fans(places, #{ size: 1.0, flags: false, colors: ["#8f7ae8", "#ff8ab0", "#58b8f0"], glad: glad, sad: this.phase == "lift" && !this.right, key: 4 });
}
fn draw_fumble(move, map) {
    let busy = move != ();
    let x = if busy { sin(this.time * 5.0) * 0.12 } else { 0.0 };
    let mood = if map { "happy" } else { switch this.phase { "won" => "joy", "lift" => if this.right { "joy" } else { "surprised" }, "ask" => "happy", _ => "happy" } };
    let k = if map { 1.0 } else { max(1.0, width_of(this.show) / 6.0) };
    solid_goo(#{ name: "fumble", x: x, y: -0.9, z: -3.7 * k - 0.35, w: 2.1, h: 2.3, color: "fumble", mood: mood, look_y: if busy { 0.7 } else { 0.2 }, wears: #{ top_hat: "#3b2c78", cape: "#e0457b", bow_tie: "#ffd34d" } });
}
// How far up a place's cup is held, to show what's under it
fn lifted(cup) {
    let up = 1.35;
    // (Where cups stand behind each other, only those with a goo go up, and they turn to glass, so they hide nothing)
    if this.phase == "show" && this.show.shape != "row" && !this.goos.contains(cup) { return 0.0; }
    switch this.phase {
        "show" => { if this.at == 0 && this.wait < show_time() - 0.35 { min(this.wait * 5.0, 1.0) * up } else { limit((show_time() - this.wait) / 0.35, 0.0, 1.0) * up } }
        "ask" | "lift" | "won" => {
            let mine = -1; for i in 0..this.goos.len() { if this.goos[i] == cup { mine = i; } }
            if mine >= 0 && this.found[mine] { if this.phase == "lift" && this.picked == cup { min(this.wait * 5.0, 1.0) * up } else { up } }
            else if this.phase == "lift" && !this.right { if cup == this.picked { min(this.wait * 5.0, 1.0) * up } else if mine >= 0 { limit((this.wait - 0.45) * 4.0, 0.0, 1.0) * up } else { 0.0 } }
            else { 0.0 }
        }
        _ => 0.0
    }
}
fn draw_cups(places, move, t) {
    let now = if move == () { () } else { all_on_way(places, move, t) };
    let glass = this.phase == "trick";
    let leap = if move == () { () } else { move.leap };
    for cup in 0..this.slots.len() {
        let p = this.slots[cup];
        let at = if now == () { [places[p][0], 0.0, places[p][1]] } else { now[p] };
        let up = this.lifted(cup);
        let tip = 0.0;
        // (For a leap both cups tip up, so it's seen from beginning to end)
        if leap != () && (p == leap[1] || p == leap[2]) { let o = limit(min(t * 5.0, (1.0 - t) * 5.0), 0.0, 1.0); up = max(up, o * 1.25); }
        let model_at = #{ x: at[0], y: at[1] + up, z: at[2] - up * 0.12, tilt: -up * 9.0 };
        for i in 0..this.goos.len() {
            if this.goos[i] != cup { continue; }
            let own = leap != () && leap[0] == i;
            if up < 0.05 && !glass && !own { continue; }
            let x = at[0]; let y = at[1]; let z = at[2];
            if own { let e = limit((t - 0.2) / 0.6, 0.0, 1.0); let b = places[leap[2]]; x += (b[0] - x) * e; z += (b[1] - z) * e; y = sin(e * 3.14159) * 0.75; if t <= 0.0 || t >= 1.0 { if !glass { continue; } } }
            this.draw_goo(i, x, y + 0.02, z);
        }
        solid_model(if glass || (up > 0.05 && this.show.shape != "row" && leap == ()) { "glass cup" } else { "cup" }, model_at);
    }
}
fn draw_goo(i, x, y, z) {
    let mood = if this.phase == "lift" && !this.right && !this.found[i] { "happy" } else { "joy" };
    let hop = if this.phase == "show" || this.phase == "lift" || this.phase == "won" { abs(sin(this.time * 7.0 + i)) * 0.1 } else { 0.0 };
    solid_goo(#{ name: goo_names()[i], x: x, y: y + hop, z: z, w: 0.66, h: 0.62, color: ["bean", "pea"][i], eyes: ["round", "one"][i], mood: mood, clear: 0.35, wears: [["sprout"], ["bow"]][i] });
}
fn draw_words() {
    let h = view_height();
    if this.phase == "won" {
        if this.talking() { return; }
        let m = this.misses;
        this.draw_trek_end(#{ title: if m == 0 { "Bravo!" } else { "Well watched!" }, good: true, stars: this.stars_now(), goo: "bean", says: if m == 0 { if demo() { "Never lost sight of it." } else { "You never lost sight of it." } } else if m == 1 { "Only one slip." } else { "The goo got away " + counted(m, "time") + "." } });
        return;
    }
    draw_map_button(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 });
    let name = if this.trek.level > 0 && this.trek.level <= trek_last() { this.trek.level + ". " + this.show.name } else { this.trek_name() };
    rect(0.19, 0.045, 0.62, 0.09, 0.045, paint("shade"));
    text(name, 0.5, 0.092, fits(name, 0.56, 0.05), paint("light"));
    // The rounds, as small stars that fill
    let n = this.show.rounds;
    for i in 0..n { let x = 0.5 + (i - (n - 1) / 2.0) * 0.065; plain_oval(x - 0.025, 0.157, 0.05, 0.05, paint("shade")); sign("star", x - 0.018, 0.163, 0.036, 0.036, if i < this.round { "star" } else { "#ffffff50" }); }
    if this.phase == "ask" {
        rect(0.85, 0.03, 0.12, 0.12, 0.04, paint("button")); draw_round_arrow(0.91, 0.09);
    }
    let words = switch this.phase {
        "trick" => "", "show" => if this.goos.len() > 1 { "Watch Bean and Pea" } else { "Watch Bean" },
        "move" => "",
        "ask" => { let left = []; for i in 0..this.goos.len() { if !this.found[i] { left.push(goo_names()[i]); } } if left.len() > 1 { "Where are Bean and Pea?" } else { "Where is " + left[0] + "?" } }
        "lift" => if this.right { "There you are!" } else { "Not there. Another round!" },
        _ => ""
    };
    if words != "" { hint(words, h - 0.1); }
    if this.phase == "trick" {
        let what = content("tricks")[this.trick];
        rect(0.08, h - 0.27, 0.84, 0.2, 0.05, paint("shade"));
        text("New trick: " + what[0], 0.5, h - 0.205, 0.055, paint("star"));
        text(what[1], 0.5, h - 0.125, fits(what[1], 0.76, 0.044), paint("light"));
    }
}
fn draw_round_arrow(x, y) {
    let points = []; for i in 0..9 { let a = (i * 34.0 + 40.0) / 57.29578; points.push([x + sin(a) * 0.03, y - cos(a) * 0.03]); }
    tube(points, 0.011, "#ffffff");
    sign("arrow", x - 0.022, y - 0.05, 0.036, 0.036, "#ffffff", 10);
}

/* ---- A demo ---- */

// (A try of its own, so it's never what the player sees next, and no story)
fn watch_start() { this.tries = 1000 + random(90000); this.told = content("tale").keys(); this.hush(); this.trek_play(pick([9, 19, 24])); }

fn next_press() {
    let next = this.trek_demo(this.phase == "won"); if next != () { return next; }
    if this.phase != "ask" { return (); }
    #{ act: ["spot", "cup" + this.goos[this.found.index_of(false)]], aim: 1.0, rest: 0.3 }
}
