// Goo Valley. The land is 7 squares each way. `things` are what stands on it:
// #{ kind, c, r } with `crop` and `at` (when it was planted, by the clock) for a field, or `job` and `at` for a building at work.
// `goal` is the place in the content's goals of what to do next, `did` counts what was done toward it, and `caller` is somebody
// passing along the fence with a present, #{ who, x, gave }. `bond` counts the orders filled for each neighbor: at 1, 3, and 6 they
// have something to say, and from 3 a helper of theirs lives here. `filled` counts every order, and the seasons go by it. `fairs` counts the fairs, and `wishes` what was wished for at them. `skill` counts how often each crop was picked: it comes up sooner for it.

fn size() { 7 }

/* ---- Seasons. One goes by with every eight orders filled. (The first spring is a plain one, while the game is new) ---- */

fn season_long() { 8 }
fn season_no() { this.filled / season_long() % 4 }
fn season() { if this.filled < season_long() { () } else { content("seasons")[this.season_no()] } }
fn in_season(crop) { let s = this.season(); s != () && s.crops.contains(crop) }
fn season_brings(what) { let s = this.season(); s != () && s.brings == what }
fn tell_season() {
    let left = season_long() - this.filled % season_long(); let s = this.season();
    this.say(if s == () { "Summer comes after " + counted(left, "more order") } else { s.says });
    this.note_time = 6.0;
}
fn turn_season() {
    if this.filled % season_long() != 0 { return; }
    this.tell_season(); sound("level");
    let tone = this.season().tone;
    for i in 0..5 { burst(0.12 + i * 0.19, 0.45 + (i % 2) * 0.12, tone, 16); }
}

fn start(puzzle) {
    let game = #{
        things: [], stock: #{}, coins: setting("coins"), level: 1, points: 0, tab: "farm", seed: "wheat", build: "field", moving: -1, orders: [], squares: [],
        me: [3.0, 5.2], to: [3.0, 5.2], turn: 0.0, last: 0, time: 0.0, note: "", note_time: 0.0, filled: 0, goal: 0, did: #{}, caller: (), next_call: 35.0, skill: #{},
        bond: [0, 0, 0, 0, 0, 0], help: [0.0, 0.0], drip: (), fairs: 0, fair_from: 0, wishes: #{}, wishing: false, began: false, talk: [], said: 0, told: []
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
fn hearts(who) { let n = if this.bond == () { 0 } else { this.bond[who] }; if n >= 6 { 3 } else if n >= 3 { 2 } else if n > 0 { 1 } else { 0 } }
fn helped(who) { this.hearts(who) > 1 }
fn wished(what) { (this.wishes ?? #{})[what] ?? 0 }
fn count_of(kind) { let n = 0; for t in this.things { if t.kind == kind { n += 1; } } n }
fn say(words) { this.note = words; this.note_time = 2.4; }

// Each new field costs a little more than the last.
fn cost_of(b) { b.cost + (if b.id == "field" { max(this.count_of("field") - setting("fields"), 0) * 5 } else { 0 }) }
fn next_level() { 12 + this.level * this.level * 9 }

// A crop picked often grows better: up to three stars, and each takes a sixth off the time it needs
fn skill_steps() { [5, 15, 30] }
fn skill_of(id) { let n = (this.skill ?? #{})[id] ?? 0; let stars = 0; for step in skill_steps() { if n >= step { stars += 1; } } stars }
fn time_of(id) { let item = about_item(id); let time = if item.needs != () { if this.helped(3) { item.time * 3 / 4 } else { item.time } } else { item.time * (6 - this.skill_of(id)) / 6 }; time * 8 / (8 + this.wished("grow")) }
fn practice(id) {
    if this.skill == () { this.skill = #{}; }
    let had = this.skill_of(id);
    this.skill[id] = (this.skill[id] ?? 0) + 1;
    let has = this.skill_of(id);
    if has == had { return; }
    this.say(about_item(id).name + if has == 3 { " master! It grows in half the time" } else { " star " + has + "! It grows sooner now" });
    this.note_time = 3.6;
    sound("level"); burst(0.5, 0.3, "gold", 24);
}

// How far along a field or a building's work is, from 0 to 1. Things picked by the clock go on while you're away.
fn part_done(t) {
    let id = if t.kind == "field" { t.crop } else { t.job };
    if id == () || id == "" { return 0.0; }
    if t.at == 0 { return 1.0; }
    limit((clock() - t.at) * 1.0 / this.time_of(id), 0.0, 1.0)
}

// Somebody who isn't already asking for something in another order
fn next_who(i, who) {
    let there = [];
    for n in 0..3 { if n != i { there.push(this.orders[n].who); } }
    while there.contains(who % 6) { who += 1; }
    who % 6
}
fn new_order(who) {
    // What you can grow or make now
    let can = [];
    for c in content("crops") { if c.level <= this.level { can.push(c); } }
    for r in content("recipes") { if this.count_of(r.at) > 0 && (r.needs.pumpkin == () || this.level > 3) && (r.needs.berry == () || this.level > 2) { can.push(r); can.push(r); } }
    can = shuffled(can);
    // What they like best comes up more often, and they pay more for it
    who = who % content("neighbors").len();
    let likes = content("friends")[who].likes;
    if random(2) == 0 { for i in 1..can.len() { if can[i].id == likes { let first = can[0]; can[0] = can[i]; can[i] = first; } } }
    let needs = #{};
    let pays = 3.0;
    for i in 0..min(can.len(), 1 + random(2)) {
        let made = can[i].needs != ();
        let n = if made { 1 + random(2) } else { 2 + random(3 + min(this.level, 4)) };
        needs[can[i].id] = n;
        pays += can[i].worth * n * if can[i].id == likes { 1.9 } else { 1.25 };
    }
    pays *= 1.0 + this.wished("pay") * 0.1 + if this.helped(5) { 0.15 } else { 0.0 };
    #{ who: who, needs: needs, pays: pays.to_int() }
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

/* ---- What to do next ---- */

fn did(what, n) { if this.did == () { this.did = #{}; } this.did[what] = (this.did[what] ?? 0) + n; }
fn goal() { let all = content("goals"); if (this.goal ?? 0) < all.len() { all[this.goal ?? 0] } else if (this.fairs ?? 0) > 0 { #{ kind: "fair", n: 24, says: "Fill orders for the next fair", sign: "heart" } } else { () } }
// How much of a goal is done: what's there already counts for levels, buildings, and orders
fn goal_now(g) {
    switch g.kind {
        "level" => this.level,
        "own" => this.count_of(g.of),
        "filled" => this.filled,
        "friends" => { let n = 0; for i in 0..6 { if this.hearts(i) == 3 { n += 1; } } n }
        "fair" => this.filled - (this.fair_from ?? 0),
        _ => (this.did ?? #{})[g.kind + (g.of ?? "")] ?? 0
    }
}
fn check_goal() {
    let g = this.goal();
    // (A valley that has come further skips what it's long past)
    while g != () && (g.past ?? 99) < this.level { this.goal = (this.goal ?? 0) + 1; g = this.goal(); }
    if g == () || g.kind == "fair" || this.goal_now(g) < g.n { return; }
    this.goal = (this.goal ?? 0) + 1;
    this.did = #{};
    this.coins += g.pays;
    rise("+" + counted(g.pays, "coin"), 0.5, 0.33, 0.065, "coin"); burst(0.5, 0.2, "coin", 20);
    sound("coins");
}

/* ---- Friends ---- */

// One more order filled for them. A heart fills at the 1st, 3rd, and 6th
fn befriend(who) {
    let had = this.hearts(who);
    this.bond[who] += 1;
    let has = this.hearts(who);
    if has > had {
        this.tell("n" + who + " " + has);
        for i in 0..3 { burst(0.3 + i * 0.2, 0.5, "bad", 12); }
        if has == 2 { let f = content("friends")[who]; this.say(f.helper + " " + f.does); this.note_time = 6.0; }
        sound("level");
        return;
    }
    this.fair_due();
}
// The first fair comes with the sixth lantern, and then one every so many orders
fn fair_due() {
    if this.wishing == true || this.talking() { return; }
    for i in 0..6 { if this.hearts(i) < 3 { return; } }
    if this.fairs > 0 && this.filled - this.fair_from < 24 { return; }
    this.fairs += 1; this.fair_from = this.filled; this.wishing = true;
    this.say_lines(content("tale")[if this.fairs == 1 { "fair" } else { "again" }]);
    fireworks(["gold", "berry", "violet", "mint"], 0.4);
    sound("level");
}
fn wish_box(i) { [0.06, 0.5 + i * 0.2, 0.88, 0.18] }
fn wish(id) {
    this.wishes[id] = this.wished(id) + 1;
    this.wishing = false;
    fireworks(["gold", "berry", "violet", "mint"], 0.35);
    sound("level");
    for w in content("wishes") { if w.id == id { this.say(w.name + "! " + w.says); } }
    this.note_time = 5.0;
}
// A farm from before there were friends knows its neighbors already
fn know_them() {
    if this.bond != () { return; }
    let n = min(this.filled / 6, 2);
    this.bond = [n, n, n, n, n, n];
    this.help = [0.0, 0.0]; this.fairs = 0; this.fair_from = 0; this.wishes = #{}; this.wishing = false;
}
fn helpers_step(seconds) {
    if this.helped(0) {
        this.help[0] += seconds;
        if this.help[0] > 9.0 {
            this.help[0] = 0.0; this.drip = ();
            for i in 0..this.things.len() {
                let t = this.things[i];
                if t.kind == "field" && t.crop != "" && t.wet != true && this.part_done(t) < 1.0 { this.water(i); this.drip = [t.c, t.r]; break; }
            }
        }
    }
    if this.helped(1) {
        this.help[1] += seconds;
        if this.help[1] > 40.0 {
            this.help[1] = 0.0;
            let can = [];
            for c in content("crops") { if c.level <= this.level && c.id != "star" { can.push(c.id); } }
            let id = pick(can);
            this.add(id, 1);
            let at = this.helper_at(1);
            let p = on_screen(at[0], 0.6, at[1]);
            if p != () { rise("+1 " + about_item(id).name, limit(p.x, 0.16, 0.84), p.y - 0.03, 0.045, "light"); burst(p.x, p.y, "soil", 10); }
            sound("pick");
        }
    }
}
// Helpers stroll along the sides of the land, and Drip stands by what it's watering
fn helper_at(i) {
    if i == 0 && this.drip != () && this.help[0] < 3.0 { return [this.drip[0] - 3.0, this.drip[1] - 2.42, 0]; }
    let t = this.time * (0.22 + i * 0.02) + i * 1.7;
    [if i % 2 == 0 { -3.72 } else { 3.72 }, -2.4 + (i / 2) * 2.1 + sin(t) * 0.8, if cos(t) > 0.0 { 0 } else { 180 }]
}

/* ---- Somebody passing by ---- */

fn callers(seconds) {
    if this.caller == () {
        this.next_call = (this.next_call ?? 20.0) - seconds;
        if this.next_call <= 0.0 { this.caller = #{ who: random(content("callers").len()), x: -4.6, gave: 0.0 }; sound("tap"); }
        return;
    }
    if this.caller.gave > 0.0 { this.caller.gave -= seconds; if this.caller.gave > 0.0 { return; } }
    this.caller.x += seconds * 0.42;
    if this.caller.x > 4.8 { this.caller = (); this.next_call = 60.0 + random(40); }
}
fn caller_box() {
    look();
    let at = on_screen(this.caller.x, 0.45, 3.35);
    if at == () || at.x < 0.05 || at.x > 0.95 { () } else { #{ id: "caller", x: at.x - 0.08, y: at.y - 0.09, w: 0.16, h: 0.15, label: content("callers")[this.caller.who].name + ", passing by" } }
}
fn meet_caller() {
    if this.caller.gave != 0.0 { return; }
    let who = content("callers")[this.caller.who];
    this.caller.gave = 2.6;
    let b = this.caller_box();
    // Seeds that come up right away, or coins
    let bare = [];
    for i in 0..this.things.len() { if this.things[i].kind == "field" && this.things[i].crop != "" && this.part_done(this.things[i]) < 1.0 { bare.push(i); } }
    if who.gift == "rain" && bare.len() > 0 {
        for i in bare { this.things[i].at = 0; }
        for i in 0..5 { burst(0.15 + i * 0.17, 0.7, "water", 12); }
        this.say(who.name + ": " + who.says); sound("level");
    } else {
        let coins = 6 + this.level * 4;
        this.coins += coins;
        this.say(who.name + ": " + (if who.gift == "rain" { "No crops to rain on? Have a coin." } else { who.says })); sound("coins");
        if b != () { rise("+" + coins, limit(b.x + 0.08, 0.15, 0.85), b.y - 0.02, 0.06, "coin"); burst(b.x + 0.08, b.y + 0.05, "coin", 16); }
    }
    this.note_time = 3.2;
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
    if this.talking() { return talk_spots(); }
    let all = [];
    if this.wishing == true {
        for i in 0..3 { let b = wish_box(i); let w = content("wishes")[i]; all.push(#{ id: "wish " + w.id, x: b[0], y: b[1], w: b[2], h: b[3], label: w.name + ". " + w.says }); }
        return all;
    }
    for i in 0..this.squares.len() {
        let s = this.squares[i];
        all.push(#{ id: "at " + i % size() + " " + i / size(), aim: true, x: s[0], y: s[1], w: s[2], h: s[3], label: "Grass, row " + (i / size() + 1) + ", column " + (i % size() + 1) });
    }
    if all.len() > 0 {
        for t in this.things {
            let label = one_of("builds", t.kind).name;
            if t.kind == "field" && t.crop != "" { label = about_item(t.crop).name + (if this.part_done(t) >= 1.0 { ", ripe" } else { ", growing" }); }
            all[t.r * size() + t.c].label = label;
        }
    }
    if this.caller != () { let b = this.caller_box(); if b != () { all.push(b); } }
    all.push(#{ id: "season", x: 0.485, y: 0.03, w: 0.17, h: 0.1, label: content("seasons")[this.season_no()].name + ". " + counted(season_long() - this.filled % season_long(), "order") + " to the next season" });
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
            "build" => one_of("builds", cards[i]).name + ", " + counted(this.cost_of(one_of("builds", cards[i])), "coin"),
            "craft" => "Make " + about_item(cards[i]).name,
            _ => "Order from " + content("neighbors")[this.orders[i].who][0] + ", pays " + counted(this.orders[i].pays, "coin")
        };
        all.push(#{ id: "card " + cards[i], x: b[0], y: b[1], w: b[2], h: b[3], label: label });
        if this.tab == "orders" { all.push(#{ id: "swap " + i, x: b[0] + b[2] - 0.07, y: b[1], w: 0.07, h: 0.07, label: "Another order in place of this" }); }
    }
    all
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() || this.wishing == true { return false; }
    let i = ["1", "2", "3", "4"].index_of(key);
    if i < 0 { return false; }
    this.open_tab(["farm", "build", "craft", "orders"][i]);
    true
}

fn open_tab(tab) { this.tab = tab; this.moving = -1; sound("tap"); }

fn on_spot(id) {
    if this.talk_spot(id) { return true; }
    let at = id.split(" ");
    switch at[0] {
        "tab" => this.open_tab(at[1]),
        "card" => this.press_card(at[1]),
        "swap" => { let i = parse_int(at[1]); this.orders[i] = this.new_order(this.next_who(i, this.orders[i].who + 1)); sound("tap"); }
        "caller" => this.meet_caller(),
        "season" => { sound("tap"); this.tell_season(); }
        "wish" => this.wish(at[1]),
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
    this.orders[i] = this.new_order(this.next_who(i, o.who + 1 + random(3)));
    this.befriend(o.who);
    this.turn_season();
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
        this.things[i].at = clock() - if this.season_brings("warm") { this.time_of(id) / 3 } else { 0 };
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
    this.did("make" + t.job, 1);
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
            // A field gives two of what grew on it, and now and then something enormous
            let rare = max(if this.helped(2) { 8 } else { 14 } - this.wished("giant"), 4);
            let giant = random(if this.season_brings("giant") { rare / 2 } else { rare }) == 0;
            let n = if giant { 6 } else { 2 } + if this.in_season(t.crop) { 1 } else { 0 };
            this.add(t.crop, n);
            this.did("pick", n);
            this.did("pick" + t.crop, n);
            let s = this.squares[r * size() + c];
            if giant { burst(s[0] + s[2] / 2.0, s[1], "gold", 40); shake(0.25); this.say("A giant " + about_item(t.crop).name.to_lower() + "! That's worth " + n); sound("level"); }
            burst(s[0] + s[2] / 2.0, s[1] + s[3] / 2.0, crop_color(t.crop), 10);
            rise("+" + n, s[0] + s[2] / 2.0, s[1], 0.055, "light");
            this.things[i].crop = "";
            this.earn(1);
            sound("pick");
            this.practice(t.crop);
            // Sprig can't leave a field bare
            if this.helped(4) && random(3) == 0 { this.things[i].crop = t.crop; this.things[i].at = clock(); this.things[i].wet = false; rise("Planted again", s[0] + s[2] / 2.0, s[1] + 0.05, 0.036, "light"); }
            return;
        }
        if t.job != () && t.job != "" && done { this.collect(i); return; }
        if this.tab == "build" { this.moving = i; sound("tap"); return; }
        if t.kind == "field" {
            if t.crop != "" {
                // Water does each planting good, once
                if t.wet != true {
                    this.water(i);
                    this.did("water", 1);
                    sound("water");
                    return;
                }
                this.tell_time(t, t.crop);
                return;
            }
            let seed = about_item(this.seed);
            if this.coins < seed.cost { sound("no"); this.say("Seeds cost " + counted(seed.cost, "coin")); return; }
            this.coins -= seed.cost;
            this.things[i].crop = this.seed;
            this.things[i].at = clock();
            this.things[i].wet = false;
            this.did("plant", 1);
            sound("plant");
            // Spring rains on it at once, and summer's long days give it a start
            if this.season_brings("rain") { this.water(i); }
            if this.season_brings("sun") { this.things[i].at -= this.time_of(this.seed) / 4; }
            return;
        }
        if t.job != () { if t.job != "" { this.tell_time(t, t.job); } else { this.tab = "craft"; sound("tap"); } }
        return;
    }
    if this.tab != "build" { return; }
    let b = one_of("builds", this.build);
    let cost = this.cost_of(b);
    if b.one == true && this.count_of(b.id) > 0 { sound("no"); this.say("You have one already"); return; }
    if this.coins < cost { sound("no"); this.say("You need " + (cost - this.coins) + if cost - this.coins == 1 { " more coin" } else { " more coins" }); return; }
    this.coins -= cost;
    let t = #{ kind: b.id, c: c, r: r };
    if b.id == "field" { t.crop = ""; t.at = 0; }
    if b.one == true { t.job = ""; t.at = 0; }
    this.things.push(t);
    this.earn(2);
    sound("build");
}

fn water(i) {
    let t = this.things[i];
    let left = this.time_of(t.crop) - (clock() - t.at);
    this.things[i].wet = true;
    if t.at > 0 && left > 3 { this.things[i].at -= left * 3 / 10; }
    let s = this.squares[t.r * size() + t.c];
    burst(s[0] + s[2] / 2.0, s[1] + s[3] * 0.3, "water", 14);
}

fn crop_color(crop) { if crop == "wheat" { "gold" } else { crop } }

fn tell_time(t, id) {
    let item = about_item(id);
    let left = max(this.time_of(id) - (clock() - t.at), 0);
    this.say(item.name + ": " + (if left >= 90 { "" + (left + 30) / 60 + " minutes" } else { counted(left, "second") }) + " to go");
    sound("tap");
}

fn on_frame(seconds) {
    seconds = min(seconds, 0.05);
    if this.squares.len() == 0 { this.find_squares(); }
    this.know_them();
    if this.began == false { this.began = true; this.tell("start"); }
    let now = clock();
    if this.last > 0 && now - this.last > 300 { this.say("Welcome back!"); }
    if now < this.last {
        // The clock was set back, so what's growing starts from now rather than waiting for the old time.
        for i in 0..this.things.len() { if this.things[i].at != () && this.things[i].at > now { this.things[i].at = now; } }
    }
    this.last = now;
    this.time += seconds;
    if this.talk_frame(seconds) || this.wishing == true { return true; }
    this.fair_due();
    if this.wishing == true { return true; }
    this.check_goal();
    this.callers(seconds);
    this.helpers_step(seconds);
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
    "Level " + this.level + ". " + counted(this.coins, "coin") + ". " + ripe + " ripe"
}

/* ---- Drawing. Square c, r is around x = c - 3, z = r - 3. ---- */

fn draw_tree(x, z, size, tones) {
    solid_tree(#{ x: x, y: 0, z: z, w: size * 1.25, h: size * 1.7, color: tones[abs((x * 7.0 + z * 3.0).to_int()) % tones.len()], trunk: "trunk", seed: x * 3.1 + z * 1.7 });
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

fn draw_thing(t, part, time, tones) {
    let x = t.c - 3.0;
    let z = t.r - 3.0;
    let busy = t.job != () && t.job != "" && part < 1.0;
    switch t.kind {
        "field" => {
            solid_block(#{ x: x, y: 0.04, z: z, w: 0.94, h: 0.14, d: 0.94, round: 0.05, color: "soil" });
            for i in 0..3 { solid_block(#{ x: x, y: 0.115, z: z - 0.28 + i * 0.28, w: 0.8, h: 0.03, d: 0.1, color: "soil2" }); }
            if t.crop != "" { draw_crop(t.crop, x, z, part); }
            if t.wet == true && part < 1.0 { for i in 0..3 { solid_block(#{ x: x, y: 0.12, z: z - 0.14 + (i - 0.5) * 0.28, w: 0.8, h: 0.025, d: 0.07, color: "water", look: "jelly" }); } }
        }
        "tree" => draw_tree(x, z, 1.0, tones),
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

fn draw_scenery(time, land) {
    sky("sky", "haze");
    haze("haze", 24.0, 46.0);
    // (All one meadow: pieces laid side by side show their edges in the grass)
    solid_block(#{ x: 0, y: -0.52, z: -4, w: 70, h: 1.0, d: 60, color: land.grass, look: "grass" });
    // Home, with a roof of goo
    solid_block(#{ x: -1.6, y: 0.5, z: -5.1, w: 2.0, h: 1.3, d: 1.5, round: 0.08, color: "wall" });
    solid_ball(#{ x: -1.6, y: 1.25, z: -5.1, w: 2.7, h: 1.5, d: 2.2, color: "roof", look: "jelly" });
    for i in 0..5 { solid_ball(#{ x: -2.6 + i * 0.5, y: 0.95 - (i % 2) * 0.12, z: -4.22, w: 0.28, h: 0.5, d: 0.24, color: "roof", look: "jelly" }); }
    solid_block(#{ x: -1.6, y: 0.3, z: -4.34, w: 0.42, h: 0.8, d: 0.08, round: 0.03, color: "door", look: "wood" });
    for side in [-0.65, 0.65] { solid_block(#{ x: -1.6 + side, y: 0.42, z: -4.34, w: 0.34, h: 0.34, d: 0.06, color: "window", look: "glow" }); }
    // The stream and its waterwheel
    solid_block(#{ x: 1.9, y: -0.06, z: -8, w: 1.2, h: 0.1, d: 9, color: "water", look: "water", flow: time * 0.4 });
    solid_block(#{ x: 9.5, y: -0.06, z: -4.1, w: 16.4, h: 0.1, d: 1.1, turn: 0, color: "water", look: "water", flow: time * 0.4 });
    for i in 0..4 { solid_block(#{ x: 1.0, y: 0.55, z: -5.2, w: 0.3, h: 1.7, d: 0.16, tilt: time * 40.0 + i * 45, color: "wood", look: "wood", seed: i + 1 }); }
    solid_can(#{ x: 1.0, y: 0.55, z: -5.2, w: 1.35, h: 0.1, roll: 90, color: "wood", look: "wood" });
    solid_block(#{ x: 0.35, y: 0.4, z: -5.2, w: 0.9, h: 1.1, d: 1.0, round: 0.05, color: "rock", look: "stone" });
    solid_block(#{ x: 0.35, y: 1.02, z: -5.2, w: 1.1, h: 0.2, d: 1.2, round: 0.05, color: "wood", look: "wood" });
    for i in 0..11 { draw_tree(-7.0 + i * 1.45, -8.2 - (i * 5 % 3) * 0.7, 1.3 + (i % 3) * 0.25, land.trees); }
    for i in 0..7 { draw_tree(-4.8 - (i % 2) * 0.8, -4.2 + i * 1.3, 0.9 + (i % 3) * 0.15, land.trees); draw_tree(4.8 + (i % 2) * 0.8, -2.6 + i * 1.3, 0.9 + ((i + 1) % 3) * 0.15, land.trees); }
    // A fence along the front
    for i in 0..8 { solid_block(#{ x: -3.5 + i, y: 0.14, z: 3.85, w: 0.14, h: 0.5, d: 0.14, round: 0.03, color: "wood", look: "wood" }); }
    solid_block(#{ x: 0, y: 0.24, z: 3.85, w: 7.0, h: 0.09, d: 0.06, color: "wood", look: "wood" });
}

fn draw() {
    look();
    let land = if this.season() == () { #{ grass: "grass", trees: ["leaves"] } } else { this.season() };
    draw_scenery(this.time, land);
    for i in 0..this.things.len() {
        let t = this.things[i];
        draw_thing(t, this.part_done(t), this.time, land.trees);
    }
    let walks = distance(this.me[0], this.me[1], this.to[0], this.to[1]) > 0.03;
    solid_goo(#{ name: "farmer", x: this.me[0] - 3.0, y: 0.02 + if walks { abs(sin(this.time * 11.0)) * 0.16 } else { 0.0 }, z: this.me[1] - 3.0, w: 0.66, h: 0.7, turn: this.turn, color: "farmer", mood: if walks { "joy" } else { "happy" }, wears: ["straw_hat", "scarf"] });

    if this.bond != () {
        let friends = content("friends");
        for i in 0..6 {
            if !this.helped(i) { continue; }
            let at = this.helper_at(i);
            solid_goo(#{ name: "helper" + i, x: at[0], y: 0.02 + abs(sin(this.time * 5.0 + i)) * 0.07, z: at[1], w: 0.4, h: 0.42, turn: at[2], color: friends[i].tint, mood: "happy", wears: friends[i].has });
            // Best friends have a lantern on the fence
            if this.hearts(i) == 3 { solid_ball(#{ x: -2.5 + i, y: 0.52 + sin(this.time * 1.4 + i) * 0.015, z: 3.85, size: 0.32, color: content("neighbors")[i][1], look: "glow" }); solid_can(#{ x: -2.5 + i, y: 0.67, z: 3.85, w: 0.16, h: 0.05, color: "iron" }); }
        }
        // On fair day they're all here
        if this.wishing == true { for i in 0..6 { let n = content("neighbors")[i]; solid_goo(#{ name: "fair" + i, x: -2.6 + i * 1.04, y: 0.02 + abs(sin(this.time * 6.0 + i * 1.1)) * 0.2, z: 3.3, w: 0.62, h: 0.64, turn: 0 - (i - 2.5) * 6, color: n[1], eyes: n[2], mood: "joy", wears: friends[i].wears }); } }
    }
    if this.caller != () && this.wishing != true {
        let who = content("callers")[this.caller.who];
        let still = this.caller.gave > 0.0;
        solid_goo(#{ name: "caller", x: this.caller.x, y: 0.02 + abs(sin(this.time * (if still { 9.0 } else { 6.0 }))) * (if still { 0.22 } else { 0.07 }), z: 3.35, w: 0.62, h: 0.64, turn: if this.caller.gave == 0.0 { 50 } else if still { 0 } else { 90 }, color: who.color, eyes: who.eyes, mood: if this.caller.gave != 0.0 { "joy" } else { "happy" }, wears: who.wears });
    }

    /* Over the scene */
    // Petals, leaves, or snow on the air
    if land.falls ?? "" != "" {
        for i in 0..16 {
            let y = (luck(i) + this.time * (0.05 + luck(i + 20) * 0.04)) % 1.0; let x = (luck(i + 40) * 1.2 + sin(this.time * 0.8 + i) * 0.03 + y * 0.12) % 1.1 - 0.05; let s = 0.012 + luck(i + 60) * 0.009;
            let tone = fade(land.falls, min(min(y, 1.0 - y) * 6.0, 0.85));
            if this.season_no() == 3 { plain_oval(x, 0.14 + y, s, s, tone); } else { plain_rect(x, 0.14 + y, s * 1.5, s, s * 0.45, tone, this.time * 60.0 + i * 50.0); }
        }
    }
    if this.squares.len() > 0 {
        // The square under a finger
        let aim = aimed();
        if aim != () && "id" in aim && aim.id.starts_with("at ") { let at = aim.id.split(" "); let s = this.squares[parse_int(at[2]) * size() + parse_int(at[1])]; plain_rect(s[0], s[1], s[2], s[3], 0.012, fade("light", 0.55)); }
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
    // The season, and how many orders have gone by in it
    rect(0.485, 0.03, 0.17, 0.1, 0.05, "panel");
    let no = this.season_no(); let tone = content("seasons")[no].tone;
    if no == 3 { for k in 0..3 { let a = k * 1.0472; line(0.57 - sin(a) * 0.026, 0.07 - cos(a) * 0.026, 0.57 + sin(a) * 0.026, 0.07 + cos(a) * 0.026, 0.008, tone); } }
    else { sign(["flower", "sun", "leaf"][no], 0.54, 0.04, 0.06, 0.06, tone); }
    for k in 0..season_long() { plain_oval(0.507 + k * 0.0165, 0.108, 0.011, 0.011, if k < this.filled % season_long() { "good" } else { "faint" }); }
    rect(0.67, 0.03, 0.3, 0.1, 0.05, "panel");
    picture("coin", 0.685, 0.043, 0.074, 0.074, "ink", 0);
    text_left("" + this.coins, 0.775, 0.082, 0.056, "ink");
    let g = this.goal();
    if g != () { draw_goal_card(g, this.goal_now(g), this.goal ?? 0, 0.15, g.sign ?? "star"); }
    // A present is waiting with whoever passes by
    if this.caller != () && this.caller.gave == 0.0 { let b = this.caller_box(); if b != () { let y = b.y - 0.045 + wave(3.0, 0.0) * 0.006; oval(b.x + 0.045, y, 0.07, 0.07, "panel"); sign("heart", b.x + 0.061, y + 0.018, 0.038, 0.036, "bad"); } }
    if this.note_time > 0.0 { let y = if g == () { 0.16 } else { 0.25 }; rect(0.04, y, 0.92, 0.085, 0.042, "shade"); text(this.note, 0.5, y + 0.045, fits(this.note, 0.88, 0.042), "light"); }

    if this.talking() { this.draw_talk(); return; }
    if this.wishing == true {
        rect(0.14, 0.36, 0.72, 0.11, 0.055, "shade");
        text("Make a wish for the farm", 0.5, 0.417, 0.048, "light");
        for i in 0..3 {
            let b = wish_box(i); let w = content("wishes")[i]; let n = this.wished(w.id);
            rect(b[0], b[1], b[2], b[3], 0.05, "panel");
            sign(w.sign, b[0] + 0.045, b[1] + 0.045, 0.09, 0.09, ["good", "gold", "bad"][i]);
            text_left(w.name, b[0] + 0.18, b[1] + 0.065, 0.054, "ink");
            text_left(w.says, b[0] + 0.18, b[1] + 0.123, 0.041, "ink");
            if n > 0 { text_right("x" + n, b[0] + b[2] - 0.04, b[1] + 0.065, 0.042, "tick"); }
        }
        return;
    }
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
    // (Its stars, once there's one)
    let stars = this.skill_of(id);
    if stars > 0 { for n in 0..3 { sign("star", b[0] + b[2] - 0.036, b[1] + 0.056 + n * 0.031, 0.03, 0.03, if n < stars { "gold" } else { "faint" }); } }
    if open && this.in_season(id) { oval(b[0] + 0.006, b[1] + 0.056, 0.056, 0.05, "good"); text("+1", b[0] + 0.034, b[1] + 0.082, 0.032, "light"); }
    if !open { text("Level " + c.level, x, b[1] + 0.2, 0.038, "ink"); return; }
    text(time_words(this.time_of(id)), x, b[1] + 0.165, 0.033, "ink");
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
    text(who[0], b[0] + 0.168, b[1] + 0.04, 0.038, "ink");
    let hearts = this.hearts(o.who);
    for n in 0..3 { sign("heart", b[0] + 0.115 + n * 0.036, b[1] + 0.063, 0.032, 0.03, if n < hearts { "bad" } else { "faint" }); }
    picture("cross", b[0] + b[2] - 0.04, b[1] + 0.012, 0.026, 0.026, "ink", 0);
    let j = 0;
    for id in o.needs.keys() {
        picture(id, b[0] + 0.03, b[1] + 0.098 + j * 0.052, 0.05, 0.05, "ink", 0);
        let enough = this.have(id) >= o.needs[id];
        text_left("" + min(this.have(id), 99) + "/" + o.needs[id], b[0] + 0.095, b[1] + 0.125 + j * 0.052, 0.046, "ink");
        if enough { picture("tick", b[0] + 0.21, b[1] + 0.104 + j * 0.052, 0.042, 0.038, "tick", 0); }
        j += 1;
    }
    picture("coin", b[0] + 0.08, b[1] + 0.214, 0.042, 0.042, "ink", 0);
    text_left("" + o.pays, b[0] + 0.13, b[1] + 0.237, 0.046, "ink");
}

/* ---- A demo ---- */

// A village is worked by somebody who knows how: crops picked and planted, orders filled, bread and jam made, and flowers planted

fn watch_start() { this.watch_set(0); this.goal = 14; this.filled = 6 + random(4) * 8; this.coins = 400 + random(300); this.skill = #{ wheat: 31, carrot: 16, berry: 6 }; this.next_call = 12.0; this.talk = []; this.began = true; }
fn next_press() {
    if this.talking() { return #{ act: ["spot", "next"], aim: 2.6 }; }
    if this.wishing == true { return #{ act: ["spot", "wish " + pick(["grow", "giant", "pay"])], aim: 1.6 }; }
    let next = this.from_plan();
    if next != () { return next; }
    if this.squares.len() == 0 { return ["wait", 0.2]; }
    if this.caller != () && this.caller.gave == 0.0 && this.caller.x > -2.0 && this.caller.x < 2.5 { return #{ act: ["spot", "caller"], aim: 0.5 }; }
    this.acts += 1;
    if this.acts > 26 { return "next"; }
    let at = |t| "at " + t.c + " " + t.r;
    // An order that can be filled comes first, then what's done, then what the orders need
    for i in 0..3 { if this.can_fill(this.orders[i]) { this.plan = ["tab orders", #{ act: ["spot", "card " + i], aim: 1.2, rest: 1.0 }]; return this.from_plan(); } }
    for t in this.things { if t.job != () && t.job != "" && this.part_done(t) >= 1.0 { return ["spot", at.call(t)]; } }
    for t in this.things { if t.kind == "field" && t.crop != "" && this.part_done(t) >= 1.0 { return ["spot", at.call(t)]; } }
    for r in content("recipes") {
        let can = true; for id in r.needs.keys() { if this.have(id) < r.needs[id] { can = false; } }
        for t in this.things { if can && t.kind == r.at && t.job == "" { this.plan = ["tab craft", #{ act: ["spot", "card " + r.id], aim: 1.2 }]; return this.from_plan(); } }
    }
    for t in this.things {
        if t.kind != "field" || t.crop != "" { continue; }
        let crop = ["wheat", "carrot", "berry"][t.r % 3];
        if this.seed != crop { this.plan = ["tab farm", "card " + crop]; }
        this.plan.push(at.call(t));
        return this.from_plan();
    }
    if this.acts % 3 == 0 {
        for i in 0..49 { let c = i * 5 % 7; let r = 1 + i / 7 % 6; if this.thing_at(c, r) < 0 { this.plan = ["tab build", "card " + ["flowers", "field", "tree", "lamp"][this.acts / 3 % 4], "at " + c + " " + r]; return this.from_plan(); } }
    }
    for t in this.things { if t.kind == "field" && t.crop != "" && t.wet != true { if this.tab != "farm" { this.plan = ["tab farm"]; } this.plan.push(at.call(t)); return this.from_plan(); } }
    ["wait", 1.0]
}
