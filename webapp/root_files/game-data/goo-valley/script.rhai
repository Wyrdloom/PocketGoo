// Goo Valley. The land is 7 squares each way. `things` are what stands on it:
// #{ kind, c, r } with `crop` and `at` (when it was planted, by the clock) for a field, or `job` and `at` for a building at work.

fn size() { 7 }

fn start(puzzle) {
    let game = #{
        things: [], stock: #{}, coins: setting("coins"), level: 1, points: 0, tab: "farm", seed: "wheat", build: "field", moving: -1, orders: [], squares: [],
        me: [3.0, 5.2], to: [3.0, 5.2], turn: 0.0, last: 0, time: 0.0, note: "", note_time: 0.0, filled: 0
    };
    for i in 0..setting("fields") { game.things.push(#{ kind: "field", c: 2 + i % 2, r: 3 + i / 2, crop: if i < 2 { "wheat" } else { "" }, at: 0 }); }
    game.things.push(#{ kind: "tree", c: 6, r: 1 });
    game.things.push(#{ kind: "flowers", c: 5, r: 3 });
    for i in 0..3 { game.orders.push(game.new_order(i)); }
    game.orders[0] = #{ who: 0, needs: #{ wheat: 3 }, pays: 14 };
    game
}

fn one_of(list, id) { for x in content(list) { if x.id == id { return x; } } () }
fn about_item(id) { let x = one_of("crops", id); if x == () { one_of("recipes", id) } else { x } }
fn have(id) { let n = this.stock[id]; if n == () { 0 } else { n } }
fn add(id, n) { this.stock[id] = this.have(id) + n; }
fn thing_at(c, r) { for i in 0..this.things.len() { if this.things[i].c == c && this.things[i].r == r { return i; } } -1 }
fn count_of(kind) { let n = 0; for t in this.things { if t.kind == kind { n += 1; } } n }
fn say(words) { this.note = words; this.note_time = 2.4; }

// Each new field costs a little more than the last.
fn cost_of(b) { b.cost + (if b.id == "field" { max(this.count_of("field") - setting("fields"), 0) * 5 } else { 0 }) }
fn next_level() { 12 + this.level * this.level * 9 }

// How far along a field or a building's work is, from 0 to 1. Things picked by the clock go on while you're away.
fn part_done(t) {
    let id = if t.kind == "field" { t.crop } else { t.job };
    if id == () || id == "" { return 0.0; }
    if t.at == 0 { return 1.0; }
    limit((clock() - t.at) * 1.0 / about_item(id).time, 0.0, 1.0)
}

fn new_order(who) {
    // What you can grow or make now
    let can = [];
    for c in content("crops") { if c.level <= this.level { can.push(c); } }
    for r in content("recipes") { if this.count_of(r.at) > 0 && (r.needs.pumpkin == () || this.level > 3) && (r.needs.berry == () || this.level > 2) { can.push(r); can.push(r); } }
    can = shuffled(can);
    let needs = #{};
    let pays = 3.0;
    for i in 0..min(can.len(), 1 + random(2)) {
        let made = can[i].needs != ();
        let n = if made { 1 + random(2) } else { 2 + random(3 + min(this.level, 4)) };
        needs[can[i].id] = n;
        pays += can[i].worth * n * 1.25;
    }
    #{ who: who % content("neighbors").len(), needs: needs, pays: pays.to_int() }
}

fn can_fill(o) { for id in o.needs.keys() { if this.have(id) < o.needs[id] { return false; } } true }

fn earn(points) {
    this.points += points;
    while this.points >= this.next_level() {
        this.points -= this.next_level();
        this.level += 1;
        let news = "";
        for c in content("crops") { if c.level == this.level { news = c.name + " seeds"; } }
        for b in content("builds") { if b.level == this.level { news += (if news == "" { "" } else { " and " }) + b.name; } }
        this.say("Level " + this.level + if news == "" { "!" } else { ": " + news });
        this.note_time = 4.0;
        sound("level");
        for i in 0..5 { burst(0.15 + i * 0.17, 0.4, ["berry", "gold", "green", "blue", "violet"][i], 14); }
    }
}

/* ---- What can be pressed ---- */

fn look() { camera(0, 10.2, 9.4, 0, 0, 1.75, 41); }

// Where every square is on the screen. The camera never moves, so once is enough.
fn find_squares() {
    look();
    this.squares = [];
    for r in 0..size() { for c in 0..size() {
        let a = on_screen(c - 3.5, 0, r - 3.5);
        let b = on_screen(c - 2.5, 0, r - 2.5);
        this.squares.push([a.x, a.y, b.x - a.x, b.y - a.y]);
    } }
}

fn cards() {
    // What the open tab shows: ids of its cards
    let all = [];
    switch this.tab {
        "farm" => { for c in content("crops") { all.push(c.id); } }
        "build" => { for b in content("builds") { all.push(b.id); } }
        "craft" => { for r in content("recipes") { all.push(r.id); } }
        _ => { for i in 0..3 { all.push("" + i); } }
    }
    all
}

fn card_box(i, count) {
    let cols = if count > 5 { 4 } else { count };
    let w = 0.96 / cols;
    let h = if count > 5 { 0.142 } else { 0.284 };
    [0.02 + (i % cols) * w, 1.165 + (i / cols) * h, w - 0.012, h - 0.012]
}

fn spots() {
    let all = [];
    for i in 0..this.squares.len() {
        let s = this.squares[i];
        all.push(#{ id: "at " + i % size() + " " + i / size(), x: s[0], y: s[1], w: s[2], h: s[3], label: "Grass, row " + (i / size() + 1) + ", column " + (i % size() + 1) });
    }
    if all.len() > 0 {
        for t in this.things {
            let label = one_of("builds", t.kind).name;
            if t.kind == "field" && t.crop != "" { label = about_item(t.crop).name + (if this.part_done(t) >= 1.0 { ", ripe" } else { ", growing" }); }
            all[t.r * size() + t.c].label = label;
        }
    }
    let i = 0;
    for tab in [["farm", "Farm"], ["build", "Build"], ["craft", "Craft"], ["orders", "Orders"]] {
        all.push(#{ id: "tab " + tab[0], x: 0.02 + i * 0.241, y: 1.46, w: 0.232, h: 0.12, label: tab[1] });
        i += 1;
    }
    let cards = this.cards();
    for i in 0..cards.len() {
        let b = card_box(i, cards.len());
        let label = switch this.tab {
            "farm" => about_item(cards[i]).name + " seeds",
            "build" => one_of("builds", cards[i]).name + ", " + this.cost_of(one_of("builds", cards[i])) + " coins",
            "craft" => "Make " + about_item(cards[i]).name,
            _ => "Order from " + content("neighbors")[this.orders[i].who][0] + ", pays " + this.orders[i].pays + " coins"
        };
        all.push(#{ id: "card " + cards[i], x: b[0], y: b[1], w: b[2], h: b[3], label: label });
        if this.tab == "orders" { all.push(#{ id: "swap " + i, x: b[0] + b[2] - 0.07, y: b[1], w: 0.07, h: 0.07, label: "Another order in place of this" }); }
    }
    all
}

fn on_key(key) {
    let i = ["1", "2", "3", "4"].index_of(key);
    if i < 0 { return false; }
    this.open_tab(["farm", "build", "craft", "orders"][i]);
    true
}

fn open_tab(tab) { this.tab = tab; this.moving = -1; sound("tap"); }

fn on_spot(id) {
    let at = id.split(" ");
    switch at[0] {
        "tab" => this.open_tab(at[1]),
        "card" => this.press_card(at[1]),
        "swap" => { let i = parse_int(at[1]); this.orders[i] = this.new_order(this.orders[i].who + 1); sound("tap"); }
        "at" => this.press_square(parse_int(at[1]), parse_int(at[2])),
        _ => return false
    }
    true
}

fn press_card(id) {
    switch this.tab {
        "farm" => { if about_item(id).level <= this.level { this.seed = id; sound("tap"); } else { sound("no"); } }
        "build" => {
            let b = one_of("builds", id);
            this.moving = -1;
            if b.level > this.level { sound("no"); this.say(b.name + " comes at level " + b.level); return; }
            this.build = id;
            sound("tap");
        }
        "craft" => this.make(id),
        _ => this.fill_order(parse_int(id))
    }
}

fn fill_order(i) {
    let o = this.orders[i];
    if !this.can_fill(o) { sound("no"); this.say("You don't have all of that yet"); return; }
    for id in o.needs.keys() { this.stock[id] -= o.needs[id]; }
    this.coins += o.pays;
    this.filled += 1;
    let b = card_box(i, 3);
    rise("+" + o.pays, b[0] + b[2] / 2.0, 1.1, 0.07, "coin");
    burst(b[0] + b[2] / 2.0, 1.25, "coin", 16);
    sound("coins");
    this.earn(4 + o.pays / 4);
    this.orders[i] = this.new_order(o.who + 1 + random(3));
}

fn make(id) {
    let recipe = about_item(id);
    for i in 0..this.things.len() {
        let t = this.things[i];
        if t.kind != recipe.at { continue; }
        if t.job != "" { if this.part_done(t) >= 1.0 { this.collect(i); } else { sound("no"); this.say("The " + one_of("builds", t.kind).name.to_lower() + " is busy"); return; } }
        for need in recipe.needs.keys() { if this.have(need) < recipe.needs[need] { sound("no"); this.say("You need more " + about_item(need).name.to_lower()); return; } }
        for need in recipe.needs.keys() { this.stock[need] -= recipe.needs[need]; }
        this.things[i].job = id;
        this.things[i].at = clock();
        this.walk_to(t.c, t.r);
        sound("build");
        return;
    }
    sound("no");
    this.say("Build a " + one_of("builds", recipe.at).name.to_lower() + " first");
}

fn walk_to(c, r) { this.to = [c * 1.0, r + 0.75]; }

fn pop_at(c, r, id) {
    let s = this.squares[r * size() + c];
    burst(s[0] + s[2] / 2.0, s[1] + s[3] / 2.0, "gold", 8);
    rise("+1 " + about_item(id).name, s[0] + s[2] / 2.0, s[1], 0.045, "light");
}

fn collect(i) {
    let t = this.things[i];
    this.add(t.job, 1);
    this.pop_at(t.c, t.r, t.job);
    this.earn(2);
    this.things[i].job = "";
    sound("pick");
}

fn press_square(c, r) {
    let i = this.thing_at(c, r);
    if this.moving >= 0 {
        if i < 0 { this.things[this.moving].c = c; this.things[this.moving].r = r; sound("build"); }
        this.moving = -1;
        return;
    }
    this.walk_to(c, r);
    if i >= 0 {
        let t = this.things[i];
        let done = this.part_done(t) >= 1.0;
        if t.kind == "field" && t.crop != "" && done {
            // A field gives two of what grew on it.
            this.add(t.crop, 2);
            let s = this.squares[r * size() + c];
            burst(s[0] + s[2] / 2.0, s[1] + s[3] / 2.0, crop_color(t.crop), 10);
            rise("+2", s[0] + s[2] / 2.0, s[1], 0.055, "light");
            this.things[i].crop = "";
            this.earn(1);
            sound("pick");
            return;
        }
        if t.job != () && t.job != "" && done { this.collect(i); return; }
        if this.tab == "build" { this.moving = i; sound("tap"); return; }
        if t.kind == "field" {
            if t.crop != "" { this.tell_time(t, t.crop); return; }
            let seed = about_item(this.seed);
            if this.coins < seed.cost { sound("no"); this.say("Seeds cost " + seed.cost + " coins"); return; }
            this.coins -= seed.cost;
            this.things[i].crop = this.seed;
            this.things[i].at = clock();
            sound("plant");
            return;
        }
        if t.job != () { if t.job != "" { this.tell_time(t, t.job); } else { this.tab = "craft"; sound("tap"); } }
        return;
    }
    if this.tab != "build" { return; }
    let b = one_of("builds", this.build);
    let cost = this.cost_of(b);
    if b.one == true && this.count_of(b.id) > 0 { sound("no"); this.say("You have one already"); return; }
    if this.coins < cost { sound("no"); this.say("You need " + (cost - this.coins) + " more coins"); return; }
    this.coins -= cost;
    let t = #{ kind: b.id, c: c, r: r };
    if b.id == "field" { t.crop = ""; t.at = 0; }
    if b.one == true { t.job = ""; t.at = 0; }
    this.things.push(t);
    this.earn(2);
    sound("build");
}

fn crop_color(crop) { if crop == "wheat" { "gold" } else { crop } }

fn tell_time(t, id) {
    let item = about_item(id);
    let left = max(item.time - (clock() - t.at), 0);
    this.say(item.name + ": " + (if left >= 90 { "" + (left + 30) / 60 + " minutes" } else { "" + left + " seconds" }) + " to go");
    sound("tap");
}

fn on_frame(seconds) {
    seconds = min(seconds, 0.05);
    if this.squares.len() == 0 { this.find_squares(); }
    let now = clock();
    if this.last > 0 && now - this.last > 300 { this.say("Welcome back!"); }
    if now < this.last {
        // The clock was set back, so what's growing starts from now rather than waiting for the old time.
        for i in 0..this.things.len() { if this.things[i].at != () && this.things[i].at > now { this.things[i].at = now; } }
    }
    this.last = now;
    this.time += seconds;
    this.note_time = max(this.note_time - seconds, 0.0);
    let far = distance(this.me[0], this.me[1], this.to[0], this.to[1]);
    if far > 0.03 {
        let step = min(seconds * 4.0, far);
        this.turn = atan((this.to[0] - this.me[0]) * 1.0, (this.to[1] - this.me[1]) * 1.0) * 57.29578;
        this.me = [this.me[0] + (this.to[0] - this.me[0]) * step / far, this.me[1] + (this.to[1] - this.me[1]) * step / far];
    } else { this.turn *= 1.0 - min(seconds * 5.0, 1.0); }
    true
}

fn finished() { false }

fn status() {
    let ripe = 0;
    for t in this.things { if t.kind == "field" && t.crop != "" && this.part_done(t) >= 1.0 { ripe += 1; } }
    "Level " + this.level + ". " + this.coins + " coins. " + ripe + " ripe"
}

/* ---- Drawing. Square c, r is around x = c - 3, z = r - 3. ---- */

fn draw_tree(x, z, size) {
    solid_can(#{ x: x, y: size * 0.4, z: z, w: size * 0.24, h: size * 0.8, top: 0.7, color: "trunk", look: "wood" });
    solid_ball(#{ x: x, y: size * 1.1, z: z, w: size * 1.15, h: size, color: "leaves", look: "grass" });
}

fn draw_crop(id, x, z, part) {
    let s = 0.25 + part * 0.75;
    for i in 0..4 {
        let px = x + (i % 2) * 0.42 - 0.21;
        let pz = z + (i / 2) * 0.42 - 0.21;
        if part < 0.35 { solid_ball(#{ x: px, y: 0.12, z: pz, w: 0.12, h: 0.1 + part * 0.4, color: "stem" }); continue; }
        switch id {
            "wheat" => {
                solid_can(#{ x: px, y: 0.1 + s * 0.18, z: pz, w: 0.05, h: s * 0.4, color: if part >= 1.0 { "gold" } else { "stem" } });
                solid_ball(#{ x: px, y: 0.12 + s * 0.42, z: pz, w: 0.16 * s, h: 0.34 * s, color: if part >= 1.0 { "gold" } else { "green" } });
            }
            "carrot" => {
                solid_can(#{ x: px, y: 0.12, z: pz, w: 0.2 * s, h: 0.14, top: 0.8, color: "carrot" });
                for a in 0..3 { solid_ball(#{ x: px + (a - 1) * 0.07 * s, y: 0.17 + 0.16 * s, z: pz, w: 0.09 * s, h: 0.32 * s, roll: (1 - a) * 22, color: "stem" }); }
            }
            "berry" => {
                solid_ball(#{ x: px, y: 0.1 + s * 0.13, z: pz, w: 0.38 * s, h: 0.34 * s, color: "leaves", look: "grass" });
                if part >= 1.0 { for a in 0..3 { solid_ball(#{ x: px + (a - 1) * 0.11, y: 0.28 + (a % 2) * 0.07, z: pz + 0.12, size: 0.11, color: "berry" }); } }
            }
            "pumpkin" => {
                if i == 0 || i == 3 {
                    solid_ball(#{ x: px, y: 0.1 + s * 0.13, z: pz, w: 0.42 * s, h: 0.32 * s, color: if part >= 1.0 { "pumpkin" } else { "green" } });
                    solid_can(#{ x: px, y: 0.12 + s * 0.3, z: pz, w: 0.06, h: 0.12, color: "stem" });
                } else { solid_ball(#{ x: px, y: 0.12, z: pz, w: 0.34 * s, h: 0.1, color: "stem" }); }
            }
            _ => {
                solid_can(#{ x: px, y: 0.1 + s * 0.16, z: pz, w: 0.05, h: s * 0.34, color: "stem" });
                if part >= 1.0 { solid_star(#{ x: px, y: 0.52, z: pz, size: 0.34, d: 0.12, color: "star" }); } else { solid_ball(#{ x: px, y: 0.12 + s * 0.36, z: pz, size: 0.14 * s, color: "green" }); }
            }
        }
    }
}

fn draw_thing(t, part, time) {
    let x = t.c - 3.0;
    let z = t.r - 3.0;
    let busy = t.job != () && t.job != "" && part < 1.0;
    switch t.kind {
        "field" => {
            solid_block(#{ x: x, y: 0.04, z: z, w: 0.94, h: 0.14, d: 0.94, round: 0.05, color: "soil" });
            for i in 0..3 { solid_block(#{ x: x, y: 0.115, z: z - 0.28 + i * 0.28, w: 0.8, h: 0.03, d: 0.1, color: "soil2" }); }
            if t.crop != "" { draw_crop(t.crop, x, z, part); }
        }
        "tree" => draw_tree(x, z, 1.0),
        "flowers" => { for i in 0..7 { let a = i * 0.9; let far = if i == 0 { 0.0 } else { 0.3 }; solid_can(#{ x: x + cos(a) * far, y: 0.1, z: z + sin(a) * far, w: 0.04, h: 0.22, color: "stem" }); solid_ball(#{ x: x + cos(a) * far, y: 0.25, z: z + sin(a) * far, w: 0.2, h: 0.14, color: ["berry", "gold", "violet", "light"][i % 4] }); } }
        "lamp" => { solid_can(#{ x: x, y: 0.5, z: z, w: 0.09, h: 1.0, color: "iron" }); solid_ball(#{ x: x, y: 1.1, z: z, size: 0.34, color: "window", look: "glow" }); solid_can(#{ x: x, y: 1.31, z: z, w: 0.36, h: 0.12, top: 0.2, color: "iron" }); }
        "pond" => { solid_can(#{ x: x, y: 0.03, z: z, w: 0.98, h: 0.12, color: "rock", look: "stone" }); solid_can(#{ x: x, y: 0.06, z: z, w: 0.8, h: 0.1, color: "water", look: "water", flow: time * 0.15 }); solid_ball(#{ x: x + 0.16, y: 0.13, z: z - 0.1, w: 0.22, h: 0.04, color: "stem" }); }
        "mill" => {
            solid_can(#{ x: x, y: 0.55, z: z, w: 0.8, h: 1.1, top: 0.74, color: "wall" });
            solid_ball(#{ x: x, y: 1.14, z: z, w: 0.72, h: 0.56, color: "roof", look: "jelly" });
            solid_block(#{ x: x, y: 0.22, z: z + 0.36, w: 0.26, h: 0.42, d: 0.08, color: "door", look: "wood" });
            let spin = time * (if busy { 120.0 } else { 14.0 });
            for i in 0..2 { solid_block(#{ x: x, y: 1.05, z: z + 0.44, w: 1.36, h: 0.15, d: 0.04, roll: spin + i * 90, color: "sail" }); }
            solid_ball(#{ x: x, y: 1.05, z: z + 0.46, size: 0.16, color: "wood" });
        }
        "pot" => {
            for i in 0..4 { solid_ball(#{ x: x + (i % 2) * 0.5 - 0.25, y: 0.06, z: z + (i / 2) * 0.5 - 0.25, size: 0.24, color: "rock", look: "stone" }); }
            if busy { solid_ball(#{ x: x, y: 0.12, z: z, w: 0.5, h: 0.24 + sin(time * 12.0) * 0.05, color: "fire", look: "glow" }); }
            solid_ball(#{ x: x, y: 0.46, z: z, w: 0.86, h: 0.66, color: "iron" });
            solid_can(#{ x: x, y: 0.72, z: z, w: 0.72, h: 0.1, color: "iron" });
            solid_can(#{ x: x, y: 0.75, z: z, w: 0.62, h: 0.08, color: if busy { "berry" } else { "jar" }, look: "jelly" });
            if busy { for i in 0..3 { let up = (time * 0.7 + i * 0.33) % 1.0; solid_ball(#{ x: x + sin(i * 2.1) * 0.16, y: 0.85 + up * 0.7, z: z, size: 0.24 * (1.0 - up), color: "light" }); } }
        }
        "oven" => {
            solid_block(#{ x: x, y: 0.12, z: z, w: 0.94, h: 0.26, d: 0.94, round: 0.05, color: "rock", look: "stone" });
            solid_ball(#{ x: x, y: 0.36, z: z, w: 0.88, h: 0.9, color: "crust", look: "stone" });
            solid_ball(#{ x: x, y: 0.4, z: z + 0.36, w: 0.42, h: 0.36, d: 0.2, color: if busy { "fire" } else { "iron" }, look: if busy { "glow" } else { "plain" } });
            solid_can(#{ x: x + 0.2, y: 0.9, z: z - 0.16, w: 0.2, h: 0.4, color: "rock", look: "stone" });
            if busy { for i in 0..3 { let up = (time * 0.5 + i * 0.33) % 1.0; solid_ball(#{ x: x + 0.2, y: 1.15 + up * 0.8, z: z - 0.16, size: 0.12 + 0.2 * up, color: "light" }); } }
        }
        _ => {}
    }
}

fn draw_scenery(time) {
    sky("sky", "haze");
    haze("haze", 24.0, 46.0);
    solid_block(#{ x: 0, y: -0.6, z: -4, w: 70, h: 1.0, d: 60, color: "far", look: "grass" });
    solid_block(#{ x: 0, y: -0.2, z: 0, w: 7.3, h: 0.36, d: 7.3, round: 0.12, color: "grass", look: "grass" });
    for r in 0..7 { for c in 0..7 { if (r + c) % 2 == 0 { solid_block(#{ x: c - 3.0, y: -0.015, z: r - 3.0, w: 0.99, h: 0.04, d: 0.99, color: "grass2", look: "grass" }); } } }
    // Home, with a roof of goo
    solid_block(#{ x: -1.6, y: 0.5, z: -5.1, w: 2.0, h: 1.3, d: 1.5, round: 0.08, color: "wall" });
    solid_ball(#{ x: -1.6, y: 1.25, z: -5.1, w: 2.7, h: 1.5, d: 2.2, color: "roof", look: "jelly" });
    for i in 0..5 { solid_ball(#{ x: -2.6 + i * 0.5, y: 0.95 - (i % 2) * 0.12, z: -4.22, w: 0.28, h: 0.5, d: 0.24, color: "roof", look: "jelly" }); }
    solid_block(#{ x: -1.6, y: 0.3, z: -4.34, w: 0.42, h: 0.8, d: 0.08, round: 0.03, color: "door", look: "wood" });
    for side in [-0.65, 0.65] { solid_block(#{ x: -1.6 + side, y: 0.42, z: -4.34, w: 0.34, h: 0.34, d: 0.06, color: "window", look: "glow" }); }
    // The stream and its waterwheel
    solid_block(#{ x: 1.9, y: -0.06, z: -8, w: 1.2, h: 0.1, d: 9, color: "water", look: "water", flow: time * 0.4 });
    solid_block(#{ x: 9.5, y: -0.06, z: -4.1, w: 16.4, h: 0.1, d: 1.1, turn: 0, color: "water", look: "water", flow: time * 0.4 });
    for i in 0..4 { solid_block(#{ x: 1.0, y: 0.55, z: -5.2, w: 0.3, h: 1.7, d: 0.16, tilt: time * 40.0 + i * 45, color: "wood", look: "wood" }); }
    solid_can(#{ x: 1.0, y: 0.55, z: -5.2, w: 1.35, h: 0.1, roll: 90, color: "wood", look: "wood" });
    solid_block(#{ x: 0.35, y: 0.4, z: -5.2, w: 0.9, h: 1.1, d: 1.0, round: 0.05, color: "rock", look: "stone" });
    solid_block(#{ x: 0.35, y: 1.02, z: -5.2, w: 1.1, h: 0.2, d: 1.2, round: 0.05, color: "wood", look: "wood" });
    for i in 0..11 { draw_tree(-7.0 + i * 1.45, -8.2 - (i * 5 % 3) * 0.7, 1.3 + (i % 3) * 0.25); }
    for i in 0..7 { draw_tree(-4.8 - (i % 2) * 0.8, -4.2 + i * 1.3, 0.9 + (i % 3) * 0.15); draw_tree(4.8 + (i % 2) * 0.8, -2.6 + i * 1.3, 0.9 + ((i + 1) % 3) * 0.15); }
    // A fence along the front
    for i in 0..8 { solid_block(#{ x: -3.5 + i, y: 0.14, z: 3.85, w: 0.14, h: 0.5, d: 0.14, round: 0.03, color: "wood", look: "wood" }); }
    solid_block(#{ x: 0, y: 0.24, z: 3.85, w: 7.0, h: 0.09, d: 0.06, color: "wood", look: "wood" });
}

fn draw() {
    look();
    draw_scenery(this.time);
    for i in 0..this.things.len() {
        let t = this.things[i];
        draw_thing(t, this.part_done(t), this.time);
    }
    let walks = distance(this.me[0], this.me[1], this.to[0], this.to[1]) > 0.03;
    solid_goo(#{ name: "farmer", x: this.me[0] - 3.0, y: 0.02 + if walks { abs(sin(this.time * 11.0)) * 0.16 } else { 0.0 }, z: this.me[1] - 3.0, w: 0.66, h: 0.7, turn: this.turn, color: "farmer", mood: if walks { "joy" } else { "happy" }, wears: ["straw_hat", "scarf"] });

    /* Over the scene */
    if this.squares.len() > 0 {
        if this.tab == "build" {
            for i in 0..this.squares.len() { let s = this.squares[i]; if this.thing_at(i % size(), i / size()) < 0 { plain_oval(s[0] + s[2] / 2.0 - 0.012, s[1] + s[3] / 2.0 - 0.009, 0.024, 0.018, "mark"); } }
            if this.moving >= 0 { let t = this.things[this.moving]; let s = this.squares[t.r * size() + t.c]; ring(s[0] - 0.01, s[1] - 0.01, s[2] + 0.02, s[3] + 0.02, 0.01, "button"); }
        }
        for t in this.things {
            let id = if t.kind == "field" { t.crop } else { t.job };
            if id == () || id == "" { continue; }
            let s = this.squares[t.r * size() + t.c];
            let part = this.part_done(t);
            let x = s[0] + s[2] / 2.0;
            if part >= 1.0 {
                if t.kind != "field" { let y = s[1] - 0.11 + sin(this.time * 4.0) * 0.006; oval(x - 0.04, y, 0.08, 0.08, "panel"); picture(id, x - 0.027, y + 0.013, 0.054, 0.054, "ink", 0); }
            } else {
                plain_rect(x - 0.035, s[1] + s[3] - 0.014, 0.07, 0.012, "shade");
                plain_rect(x - 0.035, s[1] + s[3] - 0.014, 0.07 * part, 0.012, "good");
            }
        }
    }
    rect(0.03, 0.03, 0.44, 0.1, 0.05, "panel");
    oval(0.036, 0.036, 0.088, 0.088, "good");
    text("" + this.level, 0.08, 0.082, 0.058, "light");
    rect(0.14, 0.062, 0.31, 0.036, 0.018, "faint");
    rect(0.14, 0.062, max(0.31 * this.points / this.next_level(), 0.036), 0.036, 0.018, "good");
    rect(0.67, 0.03, 0.3, 0.1, 0.05, "panel");
    picture("coin", 0.685, 0.043, 0.074, 0.074, "ink", 0);
    text_left("" + this.coins, 0.775, 0.082, 0.056, "ink");
    if this.note_time > 0.0 { rect(0.1, 0.16, 0.8, 0.085, 0.042, "shade"); text(this.note, 0.5, 0.205, 0.042, "light"); }

    rect(0.005, 1.15, 0.99, 0.445, 0.045, "shade");
    let i = 0;
    let ready = 0;
    for o in this.orders { if this.can_fill(o) { ready += 1; } }
    for tab in [["farm", "Farm", "wheat"], ["build", "Build", "mill"], ["craft", "Craft", "jam"], ["orders", "Orders", "coin"]] {
        let x = 0.02 + i * 0.241;
        rect(x, 1.46, 0.232, 0.12, 0.035, if this.tab == tab[0] { "button" } else { "panel" });
        picture(tab[2], x + 0.014, 1.492, 0.052, 0.052, "ink", 0);
        text(tab[1], x + 0.147, 1.521, 0.039, "ink");
        if tab[0] == "orders" && ready > 0 { oval(x + 0.19, 1.445, 0.05, 0.05, "bad"); text("" + ready, x + 0.215, 1.471, 0.034, "light"); }
        i += 1;
    }
    let cards = this.cards();
    for i in 0..cards.len() {
        let b = card_box(i, cards.len());
        switch this.tab { "farm" => this.draw_seed(cards[i], b), "build" => this.draw_build(cards[i], b), "craft" => this.draw_recipe(cards[i], b), _ => this.draw_order(i, b) }
    }
}

fn time_words(s) { if s < 120 { "" + s + " s" } else { "" + s / 60 + " min" } }

fn draw_seed(id, b) {
    let c = about_item(id);
    let open = c.level <= this.level;
    let x = b[0] + b[2] / 2.0;
    rect(b[0], b[1], b[2], b[3], 0.03, if this.seed == id { "button" } else if open { "panel" } else { "faint" });
    text(c.name, x, b[1] + 0.035, min(0.034, b[2] * 1.55 / c.name.len()), "ink");
    picture(id, x - 0.045, b[1] + 0.058, 0.09, 0.09, "ink", 0);
    if !open { text("Level " + c.level, x, b[1] + 0.2, 0.038, "ink"); return; }
    text(time_words(c.time), x, b[1] + 0.165, 0.033, "ink");
    if c.cost > 0 { picture("coin", x - 0.045, b[1] + 0.182, 0.032, 0.032, "ink", 0); text_left("" + c.cost, x - 0.005, b[1] + 0.199, 0.033, "ink"); } else { text("Free", x, b[1] + 0.199, 0.033, "ink"); }
    text("Have " + this.have(id), x, b[1] + 0.233, 0.033, "ink");
}

fn draw_build(id, b) {
    let d = one_of("builds", id);
    let open = d.level <= this.level;
    let owned = d.one == true && this.count_of(id) > 0;
    rect(b[0], b[1], b[2], b[3], 0.028, if this.build == id && !owned { "button" } else if open && !owned { "panel" } else { "faint" });
    picture(id, b[0] + 0.012, b[1] + 0.03, 0.074, 0.074, "ink", 0);
    text(d.name, b[0] + 0.156, b[1] + 0.045, min(0.035, 0.2 / d.name.len()), "ink");
    if !open { text("Level " + d.level, b[0] + 0.158, b[1] + 0.09, 0.033, "ink"); }
    else if owned { picture("tick", b[0] + 0.138, b[1] + 0.07, 0.04, 0.036, "good", 0); }
    else { picture("coin", b[0] + 0.105, b[1] + 0.07, 0.036, 0.036, "ink", 0); text_left("" + this.cost_of(d), b[0] + 0.148, b[1] + 0.09, 0.038, "ink"); }
}

fn draw_recipe(id, b) {
    let r = about_item(id);
    let x = b[0] + b[2] / 2.0;
    let there = this.count_of(r.at) > 0;
    let can = there;
    for n in r.needs.keys() { if this.have(n) < r.needs[n] { can = false; } }
    rect(b[0], b[1], b[2], b[3], 0.03, if can { "panel" } else { "faint" });
    text(r.name, x, b[1] + 0.035, 0.038, "ink");
    picture(id, x - 0.04, b[1] + 0.055, 0.08, 0.08, "ink", 0);
    if !there { text("Needs", x, b[1] + 0.175, 0.034, "ink"); text(one_of("builds", r.at).name, x, b[1] + 0.215, 0.036, "ink"); return; }
    let i = 0;
    for n in r.needs.keys() {
        picture(n, x - 0.075, b[1] + 0.138 + i * 0.04, 0.038, 0.038, "ink", 0);
        text_left("" + this.have(n) + "/" + r.needs[n], x - 0.028, b[1] + 0.159 + i * 0.04, 0.036, if this.have(n) >= r.needs[n] { "ink" } else { "bad" });
        i += 1;
    }
    text(time_words(r.time), x, b[1] + 0.244, 0.032, "ink");
}

fn draw_order(i, b) {
    let o = this.orders[i];
    let who = content("neighbors")[o.who];
    rect(b[0], b[1], b[2], b[3], 0.03, if this.can_fill(o) { "button" } else { "panel" });
    goo(#{ name: "n" + i, x: b[0] + 0.012, y: b[1] + 0.012, size: 0.085, color: who[1], eyes: who[2], mood: if this.can_fill(o) { "joy" } else { "happy" } });
    text(who[0], b[0] + 0.168, b[1] + 0.055, 0.038, "ink");
    picture("cross", b[0] + b[2] - 0.04, b[1] + 0.012, 0.026, 0.026, "ink", 0);
    let j = 0;
    for id in o.needs.keys() {
        picture(id, b[0] + 0.03, b[1] + 0.106 + j * 0.056, 0.05, 0.05, "ink", 0);
        let enough = this.have(id) >= o.needs[id];
        text_left("" + min(this.have(id), 99) + "/" + o.needs[id], b[0] + 0.095, b[1] + 0.133 + j * 0.056, 0.046, "ink");
        if enough { picture("tick", b[0] + 0.21, b[1] + 0.112 + j * 0.056, 0.042, 0.038, "tick", 0); }
        j += 1;
    }
    picture("coin", b[0] + 0.08, b[1] + 0.21, 0.042, 0.042, "ink", 0);
    text_left("" + o.pays, b[0] + 0.13, b[1] + 0.233, 0.046, "ink");
}
