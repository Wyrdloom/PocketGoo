// Goo Café. A day is a few groups of one or two guests. Each says what they'd like (`want`: a cup, a drink, up to two
// things on top, and maybe a treat), the player makes it from memory on the `tray`, and nobody is ever cross about it.
//
// From the 24th guest on, each morning has a `special`, shown once on the board (phase "board"). Guests ask for it by name
// (`ask`), later with something changed, and later still for yesterday's (`before`).
//
// `phase` is where the visit is: in (walking up), tell (the order is shown), make, happy (it was just served), leave (going to
// a table), close (the day's over), or shop. Regulars (content.regulars) tell the next part of their story at each visit
// and leave a present after the fifth. `own` has each thing for the café, with which of its three colors it has.

fn theme() { #{ button: "button", panel: "panel", shade: "shade" } }

fn start(puzzle) {
    let game = #{
        day: 1, served: 0, coins: 0, own: #{}, visits: #{}, had: #{}, gifts: [], row: 0, best: 0, hearts: 0,
        phase: "in", t: 0.0, groups: [], who: [], at: 0, tray: (), asked: false, peek: false, seated: [], says: "", gain: 0,
        earned: 0, by_heart: 0, came: 0, all: 0, page: 0, last: "", shelf: [], version: 1, special: (), before: (),
        note: "", note_time: 0.0, talk: [], told: [], said: 0, quiet: 0.0
    };
    game.tray = no_order();
    game.set_shelf();
    game.open_day();
    game.tell("start");
    game
}

fn no_order() { #{ cup: "", drink: "", tops: [], treat: "" } }
fn part_of(kind, id) { for p in content(kind) { if p.id == id { return p; } } () }
fn regular(id) { for r in content("regulars") { if r.id == id { return r; } } () }
fn tables() { let n = 1; for k in ["table2", "table3", "table4"] { if k in this.own { n += 1; } } n }

/* ---- What's asked for ---- */

fn choose_of(kind) { let all = []; for p in content(kind) { if p.from <= this.served { all.push(p.id); } } if all.is_empty() { "" } else { pick(all) } }
fn new_order() {
    let w = no_order();
    w.cup = this.choose_of("cups"); w.drink = this.choose_of("drinks");
    let n = if this.served < 2 { 0 } else if this.served < 18 { [0, 1, 1][random(3)] } else if this.served < 40 { [0, 1, 1, 2][random(4)] } else { [1, 1, 2, 2][random(4)] };
    for i in 0..n { let id = this.choose_of("tops"); if id != "" && !w.tops.contains(id) { w.tops.push(id); } }
    if this.served >= 4 && random(4) > 0 { w.treat = this.choose_of("treats"); }
    w
}
// An order in words, such as "Cocoa in a mug, with cream and a cookie"
fn order_words(w) {
    let all = [];
    for id in w.tops { all.push(part_of("tops", id).words); }
    if w.treat != "" { all.push(part_of("treats", w.treat).words); }
    let out = part_of("drinks", w.drink).words + " in " + part_of("cups", w.cup).words;
    for i in 0..all.len() { out += (if i == 0 { ", with " } else if i == all.len() - 1 { " and " } else { ", " }) + all[i]; }
    out
}

fn open_day() {
    let n = 2 + this.tables();
    let folk = [];
    // Regulars first: whoever has told the least of their story
    let wanted = if this.tables() > 2 { 2 } else { 1 };
    let left = [];
    for r in content("regulars") { if r.since <= this.served && r.id != this.last { left.push(r); } }
    for i in 0..wanted {
        if left.is_empty() { break; }
        let best = 0;
        for k in 1..left.len() { if (this.visits[left[k].id] ?? 0) < (this.visits[left[best].id] ?? 0) { best = k; } }
        if (this.visits[left[best].id] ?? 0) >= 5 { best = random(left.len()); }
        let r = left.remove(best);
        // (What isn't on the shelf yet is left out. "The usual" is only what they had the last two times)
        let want = r.usual;
        let served = this.served;
        want.tops = want.tops.filter(|id| part_of("tops", id).from <= served);
        if want.treat != "" && part_of("treats", want.treat).from > this.served { want.treat = ""; }
        let had = this.had[r.id] ?? #{ words: "", n: 0 };
        let words = order_words(want);
        this.had[r.id] = #{ words: words, n: if had.words == words { had.n + 1 } else { 1 } };
        folk.push(#{ name: r.name, color: r.color, eyes: r.eyes ?? "round", wears: r.wears, id: r.id, want: want, usual: this.had[r.id].n > 2 });
        this.last = r.id;
    }
    let others = shuffled(content("guests"));
    while folk.len() < n { let g = others[folk.len()]; folk.push(#{ name: g[0], color: g[1], eyes: g[2], wears: [g[3]], id: "", want: (), usual: false }); }
    folk = shuffled(folk);
    this.groups = [];
    // From the fourth day on, two sometimes come in together
    while !folk.is_empty() {
        let two = this.day > 3 && folk.len() > 1 && random(10) < min(3 + this.day / 6, 5);
        this.groups.push(if two { [folk.pop(), folk.pop()] } else { [folk.pop()] });
    }
    this.seated = []; this.earned = 0; this.by_heart = 0; this.came = 0; this.all = n;
    this.new_special();
    if this.special != () { this.who = []; this.t = 1.0; this.says = ""; this.phase = "board"; sound("new"); this.tell("special"); return; }
    this.next_group();
}

/* ---- The special ---- */

fn new_special() {
    if this.served < 24 { return; }
    this.before = this.special;
    let w = this.new_order();
    if w.tops.is_empty() { w.tops.push(this.choose_of("tops")); }
    if w.treat == "" { w.treat = this.choose_of("treats"); }
    let names = content("specials");
    this.special = #{ name: names[(this.day * 3) % names.len()], want: w };
}
// Another of a kind than those there are already
fn another(kind, not) { let all = []; for p in content(kind) { if p.from <= this.served && !not.contains(p.id) { all.push(p.id); } } pick(all) }
// The special as somebody asks for it: [what they'd like, how they say it]
fn ask_special() {
    if this.before != () && this.served >= 60 && random(6) == 0 { return [this.before.want, this.before.name + ", like yesterday!"]; }
    let name = this.special.name;
    let w = this.special.want;
    if this.served < 36 || random(2) == 0 { return [w, name + ", please!"]; }
    switch random(4) {
        0 => { w.cup = this.another("cups", [w.cup]); [w, name + ", but in " + part_of("cups", w.cup).words + "."] }
        1 => { w.drink = this.another("drinks", [w.drink]); [w, name + ", but make it " + low(part_of("drinks", w.drink).words) + "."] }
        2 => { let old = w.tops[0]; w.tops[0] = this.another("tops", w.tops); [w, name + ", but with " + part_of("tops", w.tops[0]).words + ", not " + part_of("tops", old).words + "."] }
        _ => { let old = w.treat; w.treat = this.another("treats", [old]); [w, name + ", but with " + part_of("treats", w.treat).words + ", not " + part_of("treats", old).words + "."] }
    }
}
fn next_group() {
    this.at = 0; this.says = ""; this.t = 0.0;
    if this.groups.is_empty() { this.who = []; this.phase = "close"; sound("new"); return; }
    this.who = this.groups.remove(0);
    // (An order is made up only now, so what's new on the shelves is asked for at once)
    for i in 0..this.who.len() { if this.who[i].want == () {
        if this.special != () && random(2) == 0 { let one = this.ask_special(); this.who[i].want = one[0]; this.who[i].ask = one[1]; } else { this.who[i].want = this.new_order(); }
    } }
    this.asked = false; this.peek = false; this.tray = no_order();
    this.phase = "in";
    sound("door");
}

/* ---- Serving ---- */

fn missed(want, got) {
    let all = [];
    if got.drink != want.drink { all.push(["drinks", want.drink, got.drink]); }
    if got.cup != want.cup { all.push(["cups", want.cup, got.cup]); }
    for id in want.tops { if !got.tops.contains(id) { all.push(["tops", id, ""]); } }
    for id in got.tops { if !want.tops.contains(id) { all.push(["tops", "", id]); } }
    if got.treat != want.treat { all.push(["treats", want.treat, got.treat]); }
    all
}
fn low(words) { words.sub_string(0, 1).to_lower() + words.sub_string(1) }
fn wrong_words(m) {
    let wanted = if m[1] == "" { "" } else { low(part_of(m[0], m[1]).words) };
    let got = if m[2] == "" { "" } else { low(part_of(m[0], m[2]).words) };
    if wanted == "" { return "Oh, " + got + " too? How kind of you!"; }
    if got == "" { return "I did say " + wanted + ", but it's lovely like this."; }
    "I said " + wanted + ", but " + got + " is nice too!"
}

fn serve() {
    if this.tray.cup == "" || this.tray.drink == "" { sound("no"); this.say_so(if this.tray.cup == "" { "Pick a cup first." } else { "There's nothing in it yet!" }); return; }
    let guest = this.who[this.at];
    let want = guest.want;
    let bad = missed(want, this.tray);
    let parts = 2 + want.tops.len() + if want.treat != "" { 1 } else { 0 };
    let right = max(parts - bad.len(), 0);
    let coins = max(right * setting("part"), 2);
    let whole = bad.is_empty();
    this.who[this.at].got = this.tray;
    this.who[this.at].glad = whole;
    if whole {
        this.says = pick(content("right"));
        if !this.asked { coins += setting("tip") * if (guest.ask ?? "") != "" { 2 } else { 1 }; this.by_heart += 1; this.row += 1; this.best = max(this.best, this.row); this.hearts += 1; }
        sound("yum");
        fireworks_at(this.stand_x(this.at));
    } else {
        this.says = if random(3) == 0 { pick(content("close")) } else { wrong_words(bad[0]) };
        this.row = 0;
        sound("hm");
    }
    this.coins += coins; this.earned += coins; this.gain = coins;
    this.served += 1; this.came += 1;
    this.tray = no_order();
    this.phase = "happy"; this.t = 0.0;
    sound("coins");
    // Something new on the shelves
    for kind in ["cups", "drinks", "tops", "treats"] { for p in content(kind) { if p.from == this.served { this.say_so("New on the shelf: " + p.name + "!"); this.set_shelf(); } } }
}
fn fireworks_at(x) { burst(0.5 + x / 6.0, 0.76, "gold", 20); burst(0.5 + x / 6.0, 0.72, "band", 14); }

// After one guest was served: the other one's order, or the story, and off to a table
fn go_ahead() {
    if this.at + 1 < this.who.len() { this.at += 1; this.phase = "make"; this.t = 0.0; this.says = ""; return; }
    this.phase = "leave"; this.t = 0.0; this.says = "";
    for w in this.who {
        if w.id == "" { continue; }
        let n = this.visits[w.id] ?? 0;
        this.visits[w.id] = n + 1;
        let r = regular(w.id);
        if n < r.story.len() { this.say_lines(r.story[n]); if n == r.story.len() - 1 { this.gifts.push(w.id); this.version += 1; } }
    }
    this.look_done();
}
fn hush() {
    this.talk = []; this.said = 0;
    for w in this.who { if this.phase == "leave" && w.id != "" && (this.visits[w.id] ?? 0) == 5 { this.say_so(w.name + " left a present: " + low(regular(w.id).gift) + "!"); sound("new"); } }
}
fn look_done() { if this.own.len() == content("things").len() && this.gifts.len() == content("regulars").len() && this.talk.is_empty() { this.tell("all"); } }

fn sit_down() {
    let seats = this.tables() * 2;
    for w in this.who {
        let seat = this.seated.len() % 8;
        if this.seated.len() >= seats { let old = this.seated.remove(0); seat = old.seat; } else { for s in 0..seats { let free = true; for o in this.seated { if o.seat == s { free = false; } } if free { seat = s; break; } } }
        this.seated.push(#{ name: w.name, color: w.color, eyes: w.eyes, wears: w.wears, want: w.got, seat: seat });
    }
}

/* ---- What can be pressed ---- */

// What's on the four shelves now, each [kind, part]
fn set_shelf() {
    this.shelf = [];
    for kind in ["cups", "drinks", "tops", "treats"] { let row = []; for p in content(kind) { if p.from <= this.served { row.push(#{ kind: kind, id: p.id, name: p.name, color: p.color ?? "light" }); } } this.shelf.push(row); }
}
fn item_box(r, i, n) { let row = item_row(r, n); [row[0] + i * row[1], row[2], row[1], row[3]] }
// Where the first of so many things on a shelf begins, how wide each is, and where the shelf is on the view
fn item_row(r, n) {
    let b = beside();
    if b > 0.0 { let w = min((0.42 + b) / max(n, 1), 0.34); return [shelf_mid(r) - w * n / 2.0, w, 1.01 + r / 2 * 0.235, 0.233]; }
    let w = min(0.94 / max(n, 1), 0.22); [0.5 - w * n / 2.0, w, 1.022 + r * 0.14, 0.139]
}
fn is_on(kind, id) { switch kind { "cups" => this.tray.cup == id, "drinks" => this.tray.drink == id, "tops" => this.tray.tops.contains(id), _ => this.tray.treat == id } }

// How many things stand on one of the shop's two shelves, how many pages of them there are, and what's on this one
fn in_row() { if beside() == 0.0 { 4 } else { limit(((0.94 + beside() * 2.0) / 0.235).floor().to_int(), 4, 12) } }
fn pages() { let n = in_row() * 2; (content("things").len() + n - 1) / n }
fn first_thing() { this.page % pages() * in_row() * 2 }
fn things_page() { let all = content("things"); all.extract(this.first_thing(), in_row() * 2) }
fn thing_box(i) { let n = in_row(); let w = (0.94 + beside() * 2.0) / n; [0.03 - beside() + (i % n) * w, 1.01 + (i / n) * 0.235, w, 0.233] }
fn page_box() { #{ x: 0.05, y: 1.48, w: 0.36, h: 0.095 } }
fn next_box() { if pages() > 1 { #{ x: 0.5, y: 1.48, w: 0.45, h: 0.095 } } else { #{ x: 0.25, y: 1.48, w: 0.5, h: 0.095 } } }

// (A screen on its side is low, so they're larger there)
fn got_box() { if beside() > 0.0 { #{ x: 0.24, y: 0.862, w: 0.52, h: 0.145 } } else { #{ x: 0.27, y: 0.895, w: 0.46, h: 0.105 } } }
fn ask_box() { if beside() > 0.0 { #{ x: -0.2, y: 0.862, w: 0.42, h: 0.145 } } else { #{ x: 0.025, y: 0.895, w: 0.24, h: 0.09 } } }
fn serve_box() { if beside() > 0.0 { #{ x: 0.78, y: 0.862, w: 0.42, h: 0.145 } } else { #{ x: 0.725, y: 0.895, w: 0.25, h: 0.09 } } }
fn end_buttons() { [["next", "Next day"], ["shop", "Shop"]] }

fn spots() {
    if this.talking() { return talk_spots(); }
    let all = [];
    if this.phase == "close" { return card_spots(end_buttons()); }
    if this.phase == "shop" {
        let list = this.things_page();
        for i in 0..list.len() { let b = thing_box(i); let g = list[i]; all.push(#{ id: "thing" + (this.first_thing() + i), x: b[0], y: b[1], w: b[2], h: b[3], label: g.name + if g.id in this.own { ", change its color" } else { ", " + counted(g.price, "coin") } }); }
        if pages() > 1 { all.push(page_box() + #{ id: "page", label: "More things" }); }
        all.push(next_box() + #{ id: "next", label: "Next day" });
        return all;
    }
    if this.phase == "tell" || this.phase == "board" || this.peek { return [got_box() + #{ id: "got", label: "Got it" }]; }
    if this.phase == "make" {
        all.push(ask_box() + #{ id: "ask", label: "Ask again" });
        all.push(serve_box() + #{ id: "serve", label: "Serve" });
        for r in 0..4 { let row = this.shelf[r]; for i in 0..row.len() { let b = item_box(r, i, row.len()); all.push(#{ id: "put " + row[i].kind + " " + row[i].id, x: b[0], y: b[1], w: b[2], h: b[3], label: row[i].name }); } }
    }
    all
}

fn lit(id) { let at = id.split(" "); at[0] == "put" && this.is_on(at[1], at[2]) }

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    let at = id.split(" ");
    if at[0] == "put" { this.put(at[1], at[2]); return "keep"; }
    if id.starts_with("thing") { this.buy(parse_int(id.sub_string(5))); return "keep"; }
    switch id {
        "got" => { sound("tap"); if this.phase == "board" { this.next_group(); return "keep"; } if this.phase == "tell" { this.phase = "make"; } this.peek = false; }
        "ask" => { sound("tap"); this.asked = true; this.peek = true; }
        "serve" => this.serve(),
        "next" => { sound("tap"); this.day += 1; this.open_day(); }
        "shop" => { sound("tap"); this.phase = "shop"; this.page = 0; this.tell("shop"); }
        "page" => { sound("tap"); this.page = (this.page + 1) % pages(); }
        _ => return false
    }
    "keep"
}
fn put(kind, id) {
    if this.phase != "make" || this.peek { return; }
    let on = this.is_on(kind, id);
    switch kind {
        "cups" => { this.tray.cup = if on { "" } else { id }; }
        "drinks" => { this.tray.drink = if on { "" } else { id }; }
        "treats" => { this.tray.treat = if on { "" } else { id }; }
        _ => {
            if on { this.tray.tops = this.tray.tops.filter(|t| t != id); }
            else { if this.tray.tops.len() > 1 { this.tray.tops.remove(0); } this.tray.tops.push(id); }
        }
    }
    sound(if on { "off" } else if kind == "cups" { "clink" } else if kind == "drinks" { "pour" } else { "plop" });
}

fn buy(i) {
    let g = content("things")[i];
    if g.id in this.own { this.own[g.id] = (this.own[g.id] + 1) % 3; this.version += 1; sound("tap"); return; }
    if !this.spend(g.price) { return; }
    this.own[g.id] = 0; this.version += 1;
    this.say_so(g.name + "! Tap it again for other colors.");
    sound("new");
    fireworks(["gold", "band", "light"], 0.45);
    this.look_done();
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if key == " " {
        if this.phase == "tell" || this.phase == "board" || this.peek { this.on_spot("got"); } else if this.phase == "make" { this.serve(); } else if this.phase == "close" || this.phase == "shop" { this.on_spot("next"); } else { return false; }
        return true;
    }
    if key == "h" && this.phase == "make" { this.on_spot("ask"); return true; }
    if key == "Backspace" && this.phase == "make" { this.tray = no_order(); sound("off"); return true; }
    false
}

fn on_frame(seconds) {
    if this.talk_frame(seconds) { return true; }
    let busy = this.note_time > 0.0;
    this.note_frame(seconds);
    switch this.phase {
        "in" => { this.t += seconds * 1.1; if this.t >= 1.0 { this.t = 1.0; this.phase = "tell"; } busy = true; }
        "happy" => { this.t += seconds / 1.9; if this.t >= 1.0 { this.go_ahead(); } busy = true; }
        "leave" => { this.t += seconds * 1.2; if this.t >= 1.0 { this.sit_down(); this.next_group(); } busy = true; }
        _ => {}
    }
    busy
}

fn finished() { false }
fn status() {
    switch this.phase {
        "tell" => "What would they like?",
        "board" => "Today's special is " + this.special.name,
        "make" => "Make " + this.who[this.at].name + "'s order",
        "close" => "Closed for today",
        "shop" => "Fit out the café",
        _ => "Day " + this.day
    }
}
fn share() { if this.served == 0 { "" } else { "My Goo Café is open for day " + this.day + ". I've served " + counted(this.served, "guest") + ", " + this.best + " in a row by heart!" } }

/* ---- Places: the scene is seen from above at 28 degrees, 6 wide ---- */

fn look() { camera_flat(0, 10.776, 16.92, 0, 1.386, -0.736, 6); }
// How much there is on each side of the view, in views, when it's enough to use, as on a phone held sideways. Then the café is
// wider, with everything farther apart, and the four shelves stand two and two on the shop's two, with everything on them larger
fn beside() { let b = spare()[0]; if b < 0.5 { 0.0 } else { min(b, 1.3) } }
fn long() { min(1.0 + beside() * 1.3, 2.3) }
fn out(x) { x * long() }
fn shelf_mid(r) { let b = beside(); if b == 0.0 { 0.5 } else { 0.5 + (0.235 + b / 2.0) * if r % 2 == 0 { -1 } else { 1 } } }
// How far to the front one of the four shelves is, and how far down the view
fn shelf_z(r) { if beside() == 0.0 { step_z(r) } else { step_z(r / 2 * 2) } }
fn shelf_at(r) { if beside() == 0.0 { row_at(r) } else { shop_row(r / 2) } }
// How high something must be to be seen at a height on the view, when it's this far to the front
fn high_at(v, z) { (1.57 - (v - 0.8) * 6.0 + z * 0.469) / 0.883 }
fn step_z(r) { 0.98 + r * 0.86 }
// How far down the view a shelf is: four of them, or two for the shop
fn row_at(r) { 1.093 + r * 0.14 }
fn shop_row(r) { 1.135 + r * 0.235 }
fn stand_x(i) { if this.who.len() == 1 { 0.0 } else { [-1.25, 1.25][i] * if beside() > 0.0 { 1.7 } else { 1.0 } } }
fn bubble_x(i) { if this.who.len() == 1 { 0.0 } else { [-1.47, 1.47][i] * if beside() > 0.0 { 1.45 } else { 1.0 } } }
fn table_at(i) { [out(if i % 2 == 0 { -1.6 } else { 1.6 }), if i < 2 { -2.45 } else { -4.55 }] }
fn seat_at(s) { let t = table_at(s / 2); [t[0] + if s % 2 == 0 { -0.68 } else { 0.68 }, t[1] - 0.05] }

/* ---- Cups, drinks, and treats, for a cup about 1 wide ---- */

fn ring_handle(x, y, size, c) { for i in 0..15 { let a = 0.1 + i * 0.21; put_ball(x + sin(a) * size, y + cos(a) * size, 0, size * 0.42, c); } }
// Gives how high the rim is, and how wide
fn build_cup(kind, x, drink) {
    let c = if drink == "" { "#e4d6d8" } else { part_of("drinks", drink).color };
    switch kind {
        "glass" => {
            solid_can(#{ x: x, y: 0.62, z: 0, w: 0.56, h: 1.2, top: 1.3, round: 0.05, color: fade("#e4f6ff", 0.45), look: "jelly" });
            if drink != "" { solid_can(#{ x: x, y: 0.57, z: 0, w: 0.48, h: 0.98, top: 1.24, round: 0.04, color: c }); }
            solid_can(#{ x: x, y: 0.05, z: 0, w: 0.62, h: 0.1, color: "#d8eef8" });
            if drink == "soda" { for i in 0..4 { solid_star(#{ x: x + (i % 2) * 0.2 - 0.12, y: 0.32 + i * 0.2, z: 0.29 + i * 0.015, size: 0.14, d: 0.04, color: "#ffffff" }); } }
            [1.12, 0.66]
        }
        "teacup" => {
            solid_can(#{ x: x, y: 0.04, z: 0, w: 1.16, h: 0.07, round: 0.03, color: "china" });
            solid_can(#{ x: x, y: 0.32, z: 0, w: 0.5, h: 0.5, top: 1.65, round: 0.1, color: "china" });
            solid_can(#{ x: x, y: 0.47, z: 0, w: 0.79, h: 0.07, color: "#ffc4d2" });
            solid_can(#{ x: x, y: 0.565, z: 0, w: 0.7, h: 0.03, color: c });
            ring_handle(x + 0.38, 0.35, 0.16, "china");
            [0.6, 0.72]
        }
        "bowl" => {
            solid_can(#{ x: x, y: 0.07, z: 0, w: 0.5, h: 0.14, color: "#5fa8c8" });
            solid_ball(#{ x: x, y: 0.42, z: 0, w: 1.12, h: 0.78, d: 1.12, color: "#6fbcd8" });
            solid_can(#{ x: x, y: 0.63, z: 0, w: 1.12, h: 0.42, round: 0.05, color: "#6fbcd8" });
            for i in 0..3 { put_ball(x - 0.3 + i * 0.3, 0.5, 0.52 - abs(i - 1) * 0.06, 0.14, "#ffffff"); }
            solid_can(#{ x: x, y: 0.835, z: 0, w: 0.96, h: 0.03, color: c });
            [0.86, 0.9]
        }
        _ => {
            solid_can(#{ x: x, y: 0.42, z: 0, w: 0.78, h: 0.84, round: 0.07, color: "china" });
            solid_can(#{ x: x, y: 0.36, z: 0, w: 0.8, h: 0.2, color: "band" });
            solid_can(#{ x: x, y: 0.835, z: 0, w: 0.64, h: 0.03, color: c });
            ring_handle(x + 0.4, 0.44, 0.21, "china");
            [0.86, 0.66]
        }
    }
}
// `side` is -1 or 1 when two share the top, else 0
fn build_top(kind, x, y, w, side) {
    let o = side * w * 0.2;
    switch kind {
        "cream" => { for i in 0..3 { solid_can(#{ x: x + o * 0.5, y: y + 0.04 + i * 0.13, z: 0, w: w * (0.98 - i * 0.28), h: 0.17, round: 0.08, color: "#fffdf6" }); } put_ball(x + o * 0.5, y + 0.42, 0, 0.13, "#fffdf6"); }
        "mallow" => { for i in 0..4 { solid_can(#{ x: x + o + [-0.15, 0.14, 0.0, 0.02][i], y: y + [0.03, 0.05, 0.03, 0.17][i], z: [0.02, 0.05, -0.16, 0.0][i], w: 0.21, h: 0.17, round: 0.06, roll: [10, -14, 4, 20][i], color: ["#ffffff", "#ffc4dc", "#ffffff", "#ffffff"][i] }); } }
        "cherry" => { let up = if side == 0 { 0.08 } else { 0.18 }; put_ball(x + o, y + up, 0.08, 0.27, "#e0243f"); solid_stalk(#{ x: x + o, y: y + up + 0.1, z: 0.08, w: 0.04, h: 0.28, top: 0.8, lean_x: 0.12, color: "#4f8a3a" }); }
        "straw" => { for i in 0..5 { put_rod(x + 0.1 + o * 0.6 + i * 0.045, y - 0.04 + i * 0.15, -0.08, 0.09, 0.16, if i % 2 == 0 { "#ff4f6a" } else { "#ffffff" }, 0, 17); } }
        "mint" => { for s in [-1, 0, 1] { solid_ball(#{ x: x + o + s * 0.15, y: y + 0.12 + (1 - abs(s)) * 0.1, z: 0.12, w: 0.17, h: 0.34, d: 0.07, roll: s * 52, color: if s == 0 { "#5fce7a" } else { "#3fae62" } }); } }
        "cinnamon" => { for i in 0..2 { put_rod(x + 0.14 + o * 0.6 + i * 0.09, y + 0.2, -0.05 + i * 0.05, 0.1, 0.6, ["#a85a2c", "#c4753c"][i], 0, 20 + i * 8); } }
        _ => {}
    }
}
fn build_treat(kind, x, z, plate) {
    if plate { solid_can(#{ x: x, y: 0.03, z: z, w: 0.86, h: 0.06, round: 0.03, color: "china" }); }
    let y = if plate { 0.06 } else { 0.0 };
    switch kind {
        "cookie" => { solid_can(#{ x: x, y: y + 0.09, z: z, w: 0.66, h: 0.17, round: 0.08, color: "#d8984f" }); for i in 0..6 { let a = i * 2.4; put_ball(x + sin(a) * 0.05 * (i + 0.6), y + 0.17, z + cos(a) * 0.05 * (i + 0.6), 0.1, "#5a3320"); } }
        "donut" => { for i in 0..12 { let a = i * 0.5236; put_ball(x + sin(a) * 0.23, y + 0.13, z + cos(a) * 0.23, 0.27, "#e0a45c"); solid_ball(#{ x: x + sin(a) * 0.23, y: y + 0.18, z: z + cos(a) * 0.23, w: 0.26, h: 0.2, d: 0.26, color: "#ff86b8" }); if i % 2 == 0 { put_ball(x + sin(a) * 0.23, y + 0.285, z + cos(a) * 0.23, 0.055, ["#ffffff", "#ffe23d", "#6fd0ff"][i / 2 % 3]); } } }
        "croissant" => { for i in 0..7 { let a = -1.25 + i * 0.417; let s = 0.32 - abs(i - 3) * 0.055; solid_ball(#{ x: x + sin(a) * 0.34, y: y + s * 0.42, z: z - 0.14 + cos(a) * 0.26, w: s * 0.8, h: s, d: s * 1.15, turn: a * 57.3, color: if i % 2 == 0 { "#e09a45" } else { "#c97c30" } }); } }
        "cake" => { for i in 0..3 { solid_block(#{ x: x, y: y + 0.1 + i * 0.15, z: z, w: 0.6, h: 0.14, d: 0.44, round: 0.03, turn: -14, color: ["#ffe2b0", "#ff7f9f", "#ffe2b0"][i] }); } solid_block(#{ x: x, y: y + 0.51, z: z, w: 0.62, h: 0.09, d: 0.46, round: 0.04, turn: -14, color: "#fffaf4" }); put_ball(x, y + 0.62, z, 0.18, "#e0243f"); }
        "cupcake" => { solid_can(#{ x: x, y: y + 0.17, z: z, w: 0.38, h: 0.34, top: 1.4, color: "#6fc8d8" }); solid_ball(#{ x: x, y: y + 0.38, z: z, w: 0.6, h: 0.3, d: 0.6, color: "#fff0a0" }); solid_ball(#{ x: x, y: y + 0.52, z: z, w: 0.4, h: 0.26, d: 0.4, color: "#fff0a0" }); solid_star(#{ x: x, y: y + 0.72, z: z, size: 0.24, d: 0.07, color: "#ff8a3d" }); }
        "macaron" => { for k in 0..2 { let mx = x + k * 0.26 - 0.14; let mz = z + k * 0.14 - 0.06; let c = ["#b88cf0", "#8fdcae"][k]; solid_ball(#{ x: mx, y: y + 0.12, z: mz, w: 0.46, h: 0.2, d: 0.46, color: c }); solid_can(#{ x: mx, y: y + 0.19, z: mz, w: 0.4, h: 0.09, color: "#fffaf0" }); solid_ball(#{ x: mx, y: y + 0.26, z: mz, w: 0.46, h: 0.2, d: 0.46, color: c }); } }
        _ => {}
    }
}
// The bottles and tins drinks are kept in
fn build_jar(id, c) {
    if id == "cocoa" || id == "tea" {
        solid_can(#{ x: 0, y: 0.38, z: 0, w: 0.72, h: 0.76, round: 0.05, color: c }); solid_can(#{ x: 0, y: 0.8, z: 0, w: 0.76, h: 0.12, color: "gold" }); put_ball(0, 0.9, 0, 0.14, "gold");
        if id == "tea" { solid_ball(#{ x: 0, y: 0.4, z: 0.36, w: 0.2, h: 0.36, d: 0.06, roll: 30, color: "#3f9a5a" }); } else { solid_ball(#{ x: 0, y: 0.4, z: 0.35, w: 0.36, h: 0.36, d: 0.08, color: "#fff3e4" }); solid_ball(#{ x: 0, y: 0.4, z: 0.39, w: 0.2, h: 0.24, d: 0.07, color: "#5a3020" }); }
        return;
    }
    solid_can(#{ x: 0, y: 0.38, z: 0, w: 0.62, h: 0.76, round: 0.08, color: c });
    solid_can(#{ x: 0, y: 0.86, z: 0, w: 0.5, h: 0.24, top: 0.5, color: c });
    solid_can(#{ x: 0, y: 1.02, z: 0, w: 0.32, h: 0.14, color: ["#6fb4f0", "#ffffff"][if id == "milk" { 0 } else { 1 }] });
    solid_can(#{ x: 0, y: 0.38, z: 0, w: 0.64, h: 0.36, color: "#ffffff" });
    switch id {
        "milk" => { for d in [[-0.1, 0.44, 0.17], [0.12, 0.34, 0.14]] { solid_ball(#{ x: d[0], y: d[1], z: 0.3, w: d[2], h: d[2] * 0.9, d: 0.06, color: "#4a3a44" }); } }
        "berry" => { for i in 0..3 { put_ball([-0.09, 0.09, 0.0][i], [0.42, 0.42, 0.3][i], 0.31, 0.15, c); } }
        "lemon" => solid_ball(#{ x: 0, y: 0.38, z: 0.31, w: 0.32, h: 0.22, d: 0.08, color: "#ffd21f" }),
        _ => solid_star(#{ x: 0, y: 0.38, z: 0.33, size: 0.28, d: 0.06, color: c })
    }
}

fn number_of(words) { let n = 7; for l in words { n = (n * 31 + l.to_int()) % 1000003; } n }

// A whole order, standing at a place. `slot` is a model of its own, made again when what's on it changes
fn draw_order(slot, w, x, y, z, size, more) {
    if w.cup == "" && w.drink == "" && w.tops.is_empty() && w.treat == "" { return; }
    let words = w.cup + "|" + w.drink + "|" + w.treat; for t in w.tops { words += "|" + t; }
    if model(slot, number_of(words)) {
        let left = if w.treat != "" { -0.36 } else { 0.0 };
        if w.cup != "" {
            let rim = build_cup(w.cup, left, w.drink);
            for i in 0..w.tops.len() { build_top(w.tops[i], left, rim[0], rim[1], if w.tops.len() == 1 { 0 } else { i * 2 - 1 }); }
        } else {
            // (With no cup yet, what was picked waits beside its place)
            if w.drink != "" { solid_can(#{ x: left, y: 0.02, z: 0, w: 0.7, h: 0.04, color: part_of("drinks", w.drink).color }); }
            for i in 0..w.tops.len() { build_top(w.tops[i], left, 0.05, 0.6, if w.tops.len() == 1 { 0 } else { i * 2 - 1 }); }
        }
        if w.treat != "" { build_treat(w.treat, 0.58, 0.12, true); }
        end_model();
    }
    let how = #{ x: x, y: y, z: z, size: size }; how += more;
    solid_model(slot, how);
}

/* ---- The café ---- */

// A cloth over a table, hanging down a little all around
fn lay_cloth(x, y, z, c) {
    solid_can(#{ x: x, y: y + 0.67, z: z, w: 1.12, h: 0.16, top: 0.93, color: c }); solid_can(#{ x: x, y: y + 0.742, z: z, w: 1.02, h: 0.02, color: mix(c, "#ffffff", 0.45) });
    for i in 0..12 { let a = i * 0.5236; put_ball(x + sin(a) * 0.55, y + 0.59, z + cos(a) * 0.55, 0.1, "#ffffff"); }
}
fn build_thing(kind, c) {
    switch kind {
        "table" | "table2" | "table3" | "table4" => {
            solid_can(#{ x: 0, y: 0.7, z: 0, w: 1.0, h: 0.09, round: 0.04, color: "#fff6ea" }); solid_can(#{ x: 0, y: 0.655, z: 0, w: 1.02, h: 0.05, color: c }); put_can(0, 0.34, 0, 0.13, 0.66, c); solid_can(#{ x: 0, y: 0.04, z: 0, w: 0.52, h: 0.08, color: c });
            for s in [-1, 1] { solid_can(#{ x: s * 0.68, y: 0.33, z: -0.05, w: 0.52, h: 0.12, round: 0.05, color: c }); for k in 0..3 { put_rod(s * 0.68 + sin(k * 2.1) * 0.15, 0.15, -0.05 + cos(k * 2.1) * 0.15, 0.06, 0.32, "#6a4450", 0, 0); } }
        }
        "lamps" => { put_can(0, 1.2, 0, 0.035, 2.2, "#4a3a44"); solid_can(#{ x: 0, y: 0.13, z: 0, w: 0.62, h: 0.32, top: 0.35, round: 0.05, color: c }); solid_ball(#{ x: 0, y: -0.04, z: 0, size: 0.24, color: "#fff2c0", look: "glow" }); }
        "rug" => { for i in 0..4 { solid_can(#{ x: 0, y: 0.015 + i * 0.006, z: 0, w: 2.7 - i * 0.62, h: 0.03, color: if i % 2 == 0 { c } else { mix(c, "#ffffff", 0.6) } }); } }
        "plant" => { stand_can(0, 0, 0, 0.42, 0.42, 1.3, c); solid_can(#{ x: 0, y: 0.41, z: 0, w: 0.48, h: 0.03, color: "#5a3a2c" }); for i in 0..8 { let a = i * 0.7854; solid_stalk(#{ x: 0, y: 0.38, z: 0, w: 0.24, h: 0.86 + (i % 3) * 0.17, d: 0.05, top: 0.35, lean_x: sin(a) * 0.42, lean_z: cos(a) * 0.4, color: ["#3f9a5a", "#5fc074", "#2f7f4a"][i % 3] }); } }
        "curtains" => { for s in [-1, 1] { for i in 0..3 { solid_can(#{ x: s * (0.84 - i * 0.14), y: 0.02, z: 0.05 - (i % 2) * 0.05, w: 0.19, h: 1.66, color: if i % 2 == 0 { c } else { mix(c, "#ffffff", 0.25) } }); } put_ball(s * 0.72, -0.2, 0.16, 0.15, "gold"); } put_rod(0, 0.88, 0.05, 0.07, 2.1, "gold", 0, 90); for i in 0..7 { solid_ball(#{ x: (i - 3) * 0.26, y: 0.77, z: 0.08, w: 0.3, h: 0.26, d: 0.12, color: c }); } }
        "machine" => { stand_box(0, 0, 0, 0.95, 0.16, 0.6, c); stand_box(0, 0.16, -0.14, 0.95, 0.62, 0.32, c); stand_box(0, 0.62, 0, 0.98, 0.26, 0.62, c); for i in 0..3 { put_lamp(-0.28 + i * 0.28, 0.76, 0.32, 0.1, ["#ffe27a", "#8ff0a8", "#ffffff"][i]); } for s in [-1, 1] { put_can(s * 0.2, 0.55, 0.14, 0.11, 0.18, "#5a5a6a"); put_rod(s * 0.2, 0.52, 0.32, 0.05, 0.3, "#2f2a35", 90, 0); } for i in 0..3 { put_can(-0.27 + i * 0.27, 0.96, 0, 0.2, 0.16, "china"); } }
        "clock" => { solid_can(#{ x: 0, y: 0, z: 0, w: 0.74, h: 0.1, tilt: 90, color: "#6a4450" }); solid_can(#{ x: 0, y: 0, z: 0.05, w: 0.62, h: 0.06, tilt: 90, color: c }); solid_block(#{ x: 0, y: 0.1, z: 0.1, w: 0.05, h: 0.22, d: 0.02, color: "ink" }); solid_block(#{ x: 0.07, y: 0.0, z: 0.1, w: 0.18, h: 0.05, d: 0.02, color: "ink" }); }
        "books" => { put_box(0, 0.9, -0.15, 0.95, 1.8, 0.08, mix(c, "#000000", 0.2)); for s in [-1, 1] { put_box(s * 0.47, 0.9, 0, 0.07, 1.8, 0.36, c); } for r in 0..4 { put_box(0, 0.05 + r * 0.56, 0, 0.95, 0.07, 0.36, c); } for r in 0..3 { for i in 0..6 { let h = 0.3 + luck(r * 7 + i) * 0.12; put_box(-0.35 + i * 0.13, 0.09 + r * 0.56 + h / 2.0, 0.02, 0.1, h, 0.24, ["#e8566a", "#4fa8c8", "#ffc83d", "#6fbf7a", "#a87ff0"][(r * 2 + i) % 5]); } } }
        "flowers" => { stand_can(0, 0, 0, 0.13, 0.2, 1.3, "#dff2ff"); for i in 0..3 { let a = i * 2.1; solid_stalk(#{ x: 0, y: 0.16, z: 0, w: 0.03, h: 0.2, lean_x: sin(a) * 0.1, lean_z: cos(a) * 0.08, color: "#4f9a4a" }); solid_ball(#{ x: sin(a) * 0.1, y: 0.38, z: cos(a) * 0.08, w: 0.17, h: 0.12, d: 0.17, color: c }); put_ball(sin(a) * 0.1, 0.43, cos(a) * 0.08, 0.06, "#fff2a0"); } }
        "fire" => { for s in [-1, 1] { stand_box(s * 0.6, 0, 0, 0.32, 1.1, 0.5, c); } stand_box(0, 1.08, 0.04, 1.75, 0.16, 0.62, mix(c, "#ffffff", 0.5)); stand_box(0, 0.84, 0, 1.2, 0.26, 0.5, c); put_box(0, 0.45, -0.2, 0.95, 0.9, 0.1, "#3a2530"); put_box(0, 0.03, 0.12, 1.7, 0.06, 0.8, mix(c, "#000000", 0.3)); for s in [-1, 1] { put_rod(s * 0.09, 0.14, 0.05, 0.14, 0.62, "#7a4a30", 0, 90 + s * 14); } }
        "tank" => { stand_box(0, 0, 0, 0.62, 0.5, 1.0, "#8a5a5a"); put_box(0, 0.56, 0, 0.6, 0.1, 0.96, "#ffe2a8"); for i in 0..3 { solid_stalk(#{ x: [-0.14, 0.16, 0.0][i], y: 0.6, z: [-0.3, 0.1, 0.34][i], w: 0.07, h: 0.42, top: 0.4, flow: i, color: ["#3fae7a", "#ff8fb0", "#5fc86a"][i] }); } solid_block(#{ x: 0, y: 0.85, z: 0, w: 0.62, h: 0.66, d: 1.0, round: 0.04, color: fade(c, 0.42), look: "jelly" }); put_box(0, 1.2, 0, 0.66, 0.07, 1.04, "#8a5a5a"); }
        "piano" => { stand_box(0, 0, -0.12, 1.2, 1.15, 0.4, c); stand_box(0, 0.52, 0.18, 1.2, 0.14, 0.4, c); for s in [-1, 1] { put_can(s * 0.52, 0.26, 0.3, 0.09, 0.52, c); } put_box(0, 0.67, 0.22, 1.06, 0.03, 0.26, "#ffffff"); for i in 0..9 { if i % 4 != 3 { put_box(-0.46 + i * 0.115, 0.7, 0.17, 0.05, 0.04, 0.14, "#2a2230"); } } put_box(0.05, 0.92, 0.1, 0.44, 0.28, 0.03, "#fffaf0"); stand_can(0, 0, 0.75, 0.4, 0.36, 1.0, "#c8506a"); }
        "tree" => { stand_can(0, 0, 0, 0.44, 0.4, 1.25, "#f4f0ff"); put_can(0, 0.7, 0, 0.09, 0.7, "#8a5a3c"); for b in [[0, 1.25, 0, 0.74], [-0.24, 1.08, 0.08, 0.46], [0.25, 1.1, 0.05, 0.48]] { solid_ball(#{ x: b[0], y: b[1], z: b[2], size: b[3], color: "#4aa85a", look: "grass" }); } for i in 0..6 { let a = i * 1.05; solid_ball(#{ x: sin(a) * 0.32, y: 1.12 + (i % 3) * 0.15, z: 0.24 + cos(a) * 0.16, w: 0.15, h: 0.18, d: 0.15, color: c }); } }
        "cakes" => { stand_can(0, 0, 0, 0.4, 0.07, 1.0, c); put_can(0, 0.24, 0, 0.09, 0.42, c); solid_can(#{ x: 0, y: 0.46, z: 0, w: 0.86, h: 0.06, color: c }); solid_can(#{ x: 0, y: 0.6, z: 0, w: 0.62, h: 0.24, round: 0.04, color: "#c8804f" }); solid_can(#{ x: 0, y: 0.74, z: 0, w: 0.64, h: 0.08, round: 0.04, color: "#ff9ab8" }); for i in 0..6 { put_ball(sin(i * 1.05) * 0.24, 0.82, cos(i * 1.05) * 0.24, 0.1, "#e0243f"); } solid_ball(#{ x: 0, y: 0.72, z: 0, w: 0.86, h: 0.8, d: 0.86, color: fade("#e8f8ff", 0.25), look: "jelly" }); put_ball(0, 1.14, 0, 0.12, c); }
        "tray" => { solid_can(#{ x: 0, y: 0.42, z: 0, w: 1.0, h: 0.07, round: 0.03, tilt: 65, color: c }); solid_can(#{ x: 0, y: 0.44, z: 0.03, w: 0.84, h: 0.05, tilt: 65, color: "#fffaf4" }); }
        "counter" => { stand_box(0, 0, 0, 1.3, 0.66, 0.5, c); stand_box(0, 0.66, 0, 1.44, 0.1, 0.64, "#fff6ea"); for i in 0..4 { put_box(-0.48 + i * 0.32, 0.34, 0.26, 0.05, 0.5, 0.03, mix(c, "#ffffff", 0.25)); } }
        "cloths" => { put_can(0, 0.3, 0, 0.13, 0.6, "#8a5a5a"); solid_can(#{ x: 0, y: 0.03, z: 0, w: 0.5, h: 0.06, color: "#8a5a5a" }); lay_cloth(0, 0, 0, c); }
        "garden" => { solid_ball(#{ x: 0, y: 0.02, z: 0, w: 1.2, h: 0.24, d: 0.7, color: "#6fc06a", look: "grass" }); put_can(0, 0.4, 0, 0.12, 0.6, "#7a5238"); for b in [[0, 0.92, 0.6], [-0.27, 0.74, 0.42], [0.27, 0.74, 0.42]] { put_ball(b[0], b[1], 0, b[2], c); } }
        "lights" => { for i in 0..13 { let x = (i - 6) * 0.47; let y = -abs(sin(i * 0.785)) * 0.24; solid_star(#{ x: x, y: y, z: 0, size: 0.19, d: 0.06, color: c, look: "glow" }); } }
        _ => {}
    }
}
// Where each one goes, as places [x, y, z, turn]
fn places_of(kind) {
    switch kind {
        "table2" => [[1.6, 0, -2.45, 0]], "table3" => [[-1.6, 0, -4.55, 0]], "table4" => [[1.6, 0, -4.55, 0]],
        "lamps" => [[-1.6, 2.5, -3.2, 0], [1.6, 2.5, -3.2, 0]],
        "rug" => [[0, 0, -3.5, 0]], "plant" => [[-2.68, 0, -1.35, 0]], "curtains" => [[-1.62, 2.2, -6.05, 0], [1.62, 2.2, -6.05, 0]],
        "machine" => [[-2.3, 0.94, -0.12, 0]], "cakes" => [[2.35, 0.94, -0.12, 0]], "clock" => [[0, 2.33, -6.05, 0]],
        "books" => [[-2.75, 0, -5.9, 0]], "fire" => [[0, 0, -5.9, 0]], "tank" => [[2.72, 0, -3.5, 0]], "piano" => [[2.62, 0, -5.75, 0]], "tree" => [[-2.7, 0, -3.5, 0]],
        "lights" => if beside() == 0.0 { [[0, 3.62, -5.95, 0]] } else { [[-2.9, 3.62, -5.95, 0], [0, 3.62, -5.95, 0], [2.9, 3.62, -5.95, 0]] }, _ => []
    }
}
// How large one is drawn on the shop's shelves
fn small(kind) { switch kind { "piano" | "fire" => 0.45, "rug" => 0.3, "lights" => 0.27, "curtains" => 0.38, "books" | "plant" | "tree" => 0.42, "lamps" => 0.55, "flowers" => 1.35, "table2" | "table3" | "table4" => 0.46, "clock" => 0.85, "tank" => 0.55, "machine" | "cakes" => 0.62, "counter" => 0.42, _ => 0.5 } }
fn thing_color(id) { for g in content("things") { if g.id == id { return g.colors[this.own[id] ?? 0]; } } "#ffffff" }

fn build_gift(id) {
    switch id {
        "posy" => { solid_can(#{ x: 0, y: 0.3, z: 0, w: 0.5, h: 0.6, round: 0.08, color: fade("#e8f8ff", 0.45), look: "jelly" }); for i in 0..3 { solid_block(#{ x: (i - 1) * 0.1, y: 0.3, z: 0, w: 0.26, h: 0.4, d: 0.04, roll: (i - 1) * 16, color: ["#fff4d8", "#ffd0e0", "#ffffff"][i] }); } solid_can(#{ x: 0, y: 0.63, z: 0, w: 0.4, h: 0.1, color: "#c98a50" }); }
        "tock" => { solid_can(#{ x: 0, y: 0.34, z: 0, w: 0.6, h: 0.12, tilt: 90, color: "gold" }); solid_can(#{ x: 0, y: 0.34, z: 0.06, w: 0.48, h: 0.04, tilt: 90, color: "#ffffff" }); solid_block(#{ x: 0, y: 0.42, z: 0.09, w: 0.04, h: 0.18, d: 0.02, color: "ink" }); put_ball(0, 0.7, 0, 0.13, "gold"); }
        "biscuit" => { stand_box(0, 0, 0, 0.44, 0.6, 0.4, "#e0483c"); solid_ball(#{ x: 0, y: 0.6, z: 0, w: 0.44, h: 0.24, d: 0.4, color: "#e0483c" }); put_box(0, 0.44, 0.2, 0.26, 0.05, 0.03, "#3a2030"); }
        "barnacle" => { solid_ball(#{ x: 0, y: 0.32, z: 0, w: 0.9, h: 0.6, d: 0.6, color: fade("#bfeaff", 0.4), look: "jelly" }); put_box(0, 0.2, 0, 0.4, 0.12, 0.16, "#8a5030"); put_box(0.02, 0.42, 0, 0.24, 0.26, 0.03, "#ffffff"); solid_can(#{ x: 0.5, y: 0.32, z: 0, w: 0.2, h: 0.16, roll: 90, color: "#c98a50" }); }
        "hum" => { stand_box(0, 0, 0, 0.6, 0.34, 0.44, "#a873f0"); solid_block(#{ x: 0, y: 0.5, z: -0.2, w: 0.6, h: 0.36, d: 0.05, color: "#c9a4ff" }); put_ball(0, 0.44, 0, 0.18, "#ffe27a"); put_rod(0.38, 0.2, 0, 0.05, 0.2, "gold", 0, 90); }
        "knot" => { put_rod(0, 0.72, 0, 0.06, 0.7, "gold", 0, 90); for i in 0..6 { put_box(-0.1, 0.66 - i * 0.15, 0.06, 0.24, 0.15, 0.07, ["#ff8a5c", "#4fd6b8", "#ffd23d"][i % 3], 0.02); put_box(0.16, 0.66 - i * 0.12, 0.06, 0.22, 0.12, 0.07, ["#ffd23d", "#ff8a5c", "#4fd6b8"][i % 3], 0.02); } }
        "wren" => { solid_can(#{ x: 0, y: 0.09, z: 0, w: 0.5, h: 0.18, color: "#7a4a58" }); solid_ball(#{ x: 0, y: 0.42, z: 0, size: 0.58, color: fade("#dff4ff", 0.4), look: "jelly" }); solid_can(#{ x: 0, y: 0.36, z: 0, w: 0.28, h: 0.3, top: 0, color: "#3f9a5a" }); for i in 0..4 { put_ball(-0.15 + i * 0.1, 0.48 + (i % 2) * 0.1, 0.12, 0.05, "#ffffff"); } }
        _ => { put_can(0, 0.36, -0.1, 0.05, 0.1, "gold"); solid_can(#{ x: 0, y: 0.28, z: 0, w: 0.56, h: 0.22, color: "gold" }); for i in 0..5 { let a = -1.3 + i * 0.65; solid_can(#{ x: sin(a) * 0.24, y: 0.5, z: cos(a) * 0.24, w: 0.16, h: 0.24, top: 0, color: "gold" }); put_ball(sin(a) * 0.24, 0.63, cos(a) * 0.24, 0.08, "#ff6f9a"); } }
    }
}

fn draw_cafe() {
    let part = if this.phase == "close" || this.phase == "shop" { 1.0 } else { limit(this.came * 1.0 / max(this.all, 1), 0.0, 1.0) };
    // (While an order's shown, light comes from the player, so its card throws no shadow over the room)
    let front = glide("front", if this.phase == "tell" || this.peek { 1.0 } else { 0.0 });
    sunlight(-0.45 + front * 0.4, 0.85 - front * 0.35, 0.75 + front * 0.17, 1.0 - part * 0.22);
    let room = "room " + (long() * 20.0).round().to_int();
    if model(room, this.version) {
        let paint_on = "paint" in this.own;
        let wall = if paint_on { this.thing_color("paint") } else { "wall" };
        put_box(0, 5, -6.4, 34, 14, 0.4, wall);
        // Panels up to the windows
        put_box(0, 0.55, -6.15, 34, 1.1, 0.12, mix(wall, "#6a3048", 0.35)); put_box(0, 1.12, -6.1, 34, 0.09, 0.2, "#fff3e4");
        // (No more of them than are seen)
        let far = if beside() == 0.0 { 7.2 } else { (0.5 + beside()) * 6.0 + 1.2 }; let n = (far / 0.6).ceiling().to_int();
        for i in -n..n + 1 { put_box(i * 0.6 + 0.3, 0.55, -6.07, 0.05, 1.0, 0.04, mix(wall, "#6a3048", 0.5)); }
        put_box(0, -0.2, -3, 34, 0.4, 7, "floor");
        if "tiles" in this.own { let c = this.thing_color("tiles"); put_box(0, -0.195, -3, 34, 0.41, 7, c); for r in 0..7 { for i in -8..8 { put_box(i * 1.6 + (r % 2) * 0.8 + 0.4, 0.0, -5.6 + r * 0.8, 0.79, 0.04, 0.79, mix(c, "#8a4a60", 0.3)); } } }
        else { for r in 0..8 { put_box(0, 0.0, -5.7 + r * 0.8, 34, 0.02, 0.05, "floor2"); } }
        // Window frames
        for s in [-1, 1] { let x = out(s * 1.62); for k in [-1, 1] { put_box(x + k * 0.62, 2.2, -6.12, 0.1, 1.4, 0.16, "#fffaf2"); put_box(x, 2.2 + k * 0.68, -6.12, 1.34, 0.1, 0.16, "#fffaf2"); } put_box(x, 2.2, -6.12, 0.06, 1.3, 0.1, "#fffaf2"); put_box(x, 1.46, -6.0, 1.5, 0.08, 0.34, "#fffaf2", 0.02); }
        // The counter, and the four shelves before it
        let front = if "counter" in this.own { this.thing_color("counter") } else { "counter" }; put_box(0, 0.42, -0.05, 34, 0.86, 0.95, front, 0.04); put_box(0, 0.9, -0.05, 34, 0.09, 1.12, "top", 0.03);
        let n = (far / 0.5).floor().to_int(); for i in -n..n + 1 { put_box(i * 0.5, 0.5, 0.44, 0.06, 0.7, 0.03, mix(front, "#ffffff", 0.12)); }
        put_box(0, -6, 5.0, 34, 6, 1.5, "counter");
        // The tray's place
        solid_can(#{ x: 0, y: 0.95, z: -0.05, w: 1.5, h: 0.05, round: 0.02, color: if "tray" in this.own { this.thing_color("tray") } else { "#e8a0b0" } }); solid_can(#{ x: 0, y: 0.975, z: -0.05, w: 1.32, h: 0.02, color: if "tray" in this.own { "#fffaf4" } else { "#ffd0da" } });
        if "tray" in this.own { let c = this.thing_color("tray"); for i in 0..16 { let a = i * 0.3927; put_ball(sin(a) * 0.72, 0.985, cos(a) * 0.72 - 0.05, 0.09, c); } }
        // A garden to look out on
        if "garden" in this.own { let c = this.thing_color("garden"); for s in [-1, 1] { let x = out(s * 1.62); put_box(x + s * 0.26, 1.84, -6.13, 0.07, 0.6, 0.02, "#7a5238"); for b in [[0.26, 2.3, 0.44], [0.08, 2.14, 0.32], [0.44, 2.12, 0.3]] { solid_ball(#{ x: x + s * b[0], y: b[1], z: -6.12, w: b[2], h: b[2], d: 0.05, color: c }); } for i in 0..5 { solid_ball(#{ x: x - 0.5 + i * 0.25, y: 1.6 + (i % 2) * 0.08, z: -6.1, w: 0.14, h: 0.14, d: 0.05, color: if i % 2 == 0 { "#ffffff" } else { c } }); } } }
        // Everything that was bought, and what regulars left
        build_all(this.own, this.gifts);
        end_model();
    }
    solid_model(room, #{});
    let shop = this.phase == "shop" || beside() > 0.0;
    let name = if shop { "shop steps" } else { "steps" };
    if model(name) {
        for r in 0..(if shop { 2 } else { 4 }) { let z = step_z(r * if shop { 2 } else { 1 }); let y = high_at(if shop { shop_row(r) } else { row_at(r) }, z); put_box(0, y - 1.5, z - 0.6, 34, 3.0, 1.72, "step", 0.04); put_box(0, y - 0.03, z + 0.26, 34, 0.06, 0.03, "band"); }
        end_model();
    }
    solid_model(name, #{});
    let day = mix("#8fd6ff", if part > 0.6 { "#ff9f6a" } else { "#ffe2a8" }, max(part - 0.25, 0.0) * 1.3);
    for s in [-1, 1] { let x = out(s * 1.62); put_box(x, 2.2, -6.2, 1.2, 1.3, 0.05, day); put_ball(x + 0.3 - part * 0.5, 2.62 - part * 0.55, -6.2, 0.26, "#fff6d0"); solid_ball(#{ x: x - 0.2, y: 1.56, z: -6.16, w: 1.0, h: 0.5, d: 0.06, color: mix("#7cc86a", "#5a4a80", part * 0.55) }); solid_ball(#{ x: x + 0.36, y: 1.54, z: -6.13, w: 0.6, h: 0.36, d: 0.06, color: mix("#5fb05a", "#4a3a70", part * 0.55) }); }
    if "fire" in this.own { draw_flames(0.0, 0.2, -5.85, 0.56); }
    if "cat" in this.own { solid_goo(#{ name: "cat", x: 0.0, y: 0.04, z: -3.0, w: 0.62, h: 0.4, turn: -20, color: this.thing_color("cat"), mood: "asleep", wears: ["cat_ears", "curly_tail"] }); }
    if "tank" in this.own { for i in 0..2 { let a = wave(0.7, i * 2.5); solid_fish(#{ x: out(2.72), y: 0.75 + i * 0.22, z: -3.5 + a * 0.26, size: 0.24, turn: if wave(0.7, i * 2.5 + 1.57) > 0.0 { 0 } else { 180 }, color: ["#ff8a3d", "#ffe14a"][i], swim: wave(6.0, i) }); } }
}
// (Its own function, so each thing's model is made of what it's made of here)
fn build_all(own, gifts) {
    for g in content("things") {
        let which = own[g.id];
        if which == () { continue; }
        for p in places_of(g.id) { lay_out(g.id, g.colors[which], out(p[0]), p[1], p[2]); }
        if g.id == "cloths" { for i in 0..4 { if i == 0 || own[["", "table2", "table3", "table4"][i]] != () { let t = table_at(i); lay_cloth(t[0], 0, t[1], g.colors[which]); } } }
        if g.id == "flowers" { let n = 1; for k in ["table2", "table3", "table4"] { if k in own { n += 1; } } for i in 0..n { let t = table_at(i); if own[["", "table2", "table3", "table4"][i]] != () || i == 0 { lay_out("flowers", g.colors[which], t[0], 0.745, t[1] - 0.2); } } }
    }
    lay_out("table", "#ff9a5a", out(-1.6), 0, -2.45);
    if !gifts.is_empty() { put_box(0, 1.62, -6.0, 1.95, 0.07, 0.4, "#fff3e4", 0.02); let i = 0; for id in gifts { solid_model("gift " + id, #{ x: -0.84 + i * 0.24, y: 1.66, z: -5.95, size: 0.36 }); i += 1; } }
}
fn lay_out(kind, c, x, y, z) { solid_model("thing " + kind, #{ x: x, y: y, z: z }); }
// The models of single things, made before the room they're put in
fn make_things() {
    for g in content("things") { if g.id in this.own || this.phase == "shop" { let which = this.own[g.id] ?? 0; if model("thing " + g.id, which) { build_thing(g.id, g.colors[which]); end_model(); } } }
    if model("thing table") { build_thing("table", "#ff9a5a"); end_model(); }
    for id in this.gifts { if model("gift " + id) { build_gift(id); end_model(); } }
}

/* ---- People ---- */

fn draw_guest(w, x, y, z, size, turn, more) {
    let how = #{ name: "guest " + w.name, x: x, y: y, z: z, size: size, color: w.color, eyes: w.eyes, turn: turn, wears: w.wears, loose: 0.7 };
    how += more;
    solid_goo(how);
}
fn draw_people() {
    let i = 0;
    for s in this.seated {
        let at = seat_at(s.seat);
        let t = table_at(s.seat / 2);
        draw_guest(s, at[0], 0.4, at[1], 0.82, if s.seat % 2 == 0 { 38 } else { -38 }, #{ mood: if (s.seat + this.came) % 3 == 0 { "joy" } else { "happy" }, look_x: 0.0 });
        draw_order("seat" + s.seat, s.want, t[0] + if s.seat % 2 == 0 { -0.24 } else { 0.24 }, 0.745, t[1] + 0.14, 0.3, #{});
        i += 1;
    }
    for i in 0..this.who.len() {
        let w = this.who[i];
        let x = this.stand_x(i);
        let more = #{ mood: "happy" };
        if this.phase == "in" {
            // Up the middle from the door, one after the other
            let p = limit(this.t * 1.25 - i * 0.25, 0.0, 1.0); p = p * p * (3.0 - 2.0 * p);
            let from = if beside() > 0.0 { 9.5 } else { 4.2 }; draw_guest(w, from + (x - from) * p, abs(sin(p * 15.7)) * 0.2 * (1.0 - p * 0.6) + 0.4 * p, -1.6 + p * 0.55, 1.62, -50.0 * (1.0 - p), more);
            continue;
        }
        if this.phase == "leave" {
            let p = this.t * this.t * (3.0 - 2.0 * this.t);
            draw_guest(w, x + (if x < 0.0 { -1.0 } else { 1.0 }) * p * 1.2, abs(sin(p * 12.6)) * 0.18 + 0.4 * (1.0 - p), -1.05 - p * 0.9, 1.62 - p * 0.75, 0.0, #{ mood: "joy" });
            continue;
        }
        let served = w.got != ();
        if this.phase == "happy" && i == this.at { more.mood = if w.glad == true { "joy" } else { "surprised" }; }
        else if served { more.mood = "joy"; }
        else if this.phase == "make" && i == this.at { more.look_x = 0.0; more.look_y = 0.7; }
        let hop = if this.phase == "happy" && i == this.at && w.glad == true { abs(sin(this.t * 12.6)) * 0.22 * (1.0 - this.t) } else { 0.0 };
        draw_guest(w, x, hop + 0.4, -1.05, 1.62, 0, more);
        // Their cup, right before them on the counter
        if served { let p = if this.phase == "happy" && i == this.at { min(this.t * 4.0, 1.0) } else { 1.0 }; draw_order("got" + i, w.got, (if this.who.len() == 1 { 1.15 } else { x * 0.45 }) * p, 0.95 + sin(p * 3.1416) * 0.3, -0.15 - p * 0.18, 0.62 - p * 0.1, #{}); }
    }
}

// The order over a guest's head
fn draw_bubble(i) {
    let w = this.who[i];
    let two = this.who.len() > 1;
    let mid = this.bubble_x(i);
    let wide = if two { 2.75 } else { 3.5 };
    let g = grow("bubble" + this.day + "-" + this.came + "-" + i + this.peek);
    let z = 1.4;
    let v = 0.405;
    solid_block(#{ x: mid, y: high_at(v, z), z: z, w: wide * g, h: 2.15 * g, d: 0.12, round: 0.05, tilt: -28, color: fade("#fff9f0", 0.97), look: "glow" });
    for k in 0..2 { solid_ball(#{ x: this.stand_x(i) + (mid - this.stand_x(i)) * (0.3 + k * 0.4), y: high_at(0.685 - k * 0.047, z), z: z, w: 0.2 + k * 0.14, h: 0.2 + k * 0.12, d: 0.1, color: fade("#fff9f0", 0.97), look: "glow" }); }
    if (w.usual || (w.ask ?? "") != "") && !this.peek { return; }
    draw_order("want" + i, w.want, mid + if w.want.treat != "" { -0.06 } else { 0.0 }, high_at(0.475, z + 1.3), z + 1.3, (if two { 1.12 } else { 1.3 }) * g * if w.want.cup == "glass" { 0.8 } else if !w.want.tops.is_empty() { 0.84 } else { 1.0 }, #{});
}

// The morning's board, with the special on it
fn draw_board() {
    let z = 1.4;
    let g = grow("board" + this.day);
    solid_block(#{ x: 0, y: high_at(0.44, z), z: z, w: 4.5 * g, h: 3.25 * g, d: 0.16, round: 0.08, tilt: -28, color: "top" });
    solid_block(#{ x: 0, y: high_at(0.44, z + 0.12), z: z + 0.12, w: 4.2 * g, h: 2.95 * g, d: 0.1, round: 0.05, tilt: -28, color: "#2c4a48" });
    let w = this.special.want;
    draw_order("special", w, -0.06, high_at(0.545, z + 1.5), z + 1.5, 1.1 * g * if w.cup == "glass" { 0.8 } else if w.cup == "mug" { 0.84 } else { 1.0 }, #{});
}
fn draw_board_words() {
    text("Today's special", 0.5, 0.252, 0.04, "light");
    let name = this.special.name;
    text(name, 0.5, 0.306, fits(name, 0.6, 0.06), "gold");
    text_box(order_words(this.special.want), 0.2, 0.575, 0.6, 0.085, 0.038, "light");
}

/* ---- Drawing ---- */

fn draw_shelves() {
    let more = if beside() > 0.0 { 1.5 } else { 1.0 };
    for r in 0..4 {
        let z = shelf_z(r); let y = high_at(shelf_at(r), z);
        let row = this.shelf[r]; let at = item_row(r, row.len());
        for i in 0..row.len() {
            let p = row[i];
            let name = "shelf " + p.id;
            if model(name) { switch p.kind { "cups" => { build_cup(p.id, 0, ""); } "drinks" => build_jar(p.id, p.color), "tops" => build_top(p.id, 0, 0.02, 0.66, 0), _ => build_treat(p.id, 0, 0, false) } end_model(); }
            let on = this.is_on(p.kind, p.id);
            let size = switch p.kind { "cups" => if p.id == "glass" { 0.44 } else { 0.56 }, "drinks" => 0.5, "tops" => 0.78, _ => 0.72 };
            solid_model(name, #{ x: (at[0] + (i + 0.5) * at[1] - 0.5) * 6.0, y: y + if on { 0.08 + abs(wave(4.0, 0.0)) * 0.05 } else { 0.0 }, z: z, size: size * more * if on { 1.1 } else { 1.0 } });
        }
    }
}
fn draw_shelf_names() {
    // A shelf with nothing on it yet says what's coming
    for r in 2..4 { if this.shelf[r].is_empty() { let p = content(["cups", "drinks", "tops", "treats"][r])[0]; let n = p.from - this.served; text(p.name + " after " + n + (if n == 1 { " more guest" } else { " more guests" }), shelf_mid(r), shelf_at(r) - 0.012, 0.034, "off"); } }
    let wide = beside() > 0.0; let high = if wide { 0.044 } else { 0.034 };
    for r in 0..4 { let row = this.shelf[r]; let at = item_row(r, row.len()); let w = at[1]; let v = shelf_at(r) + if wide { 0.06 } else { 0.047 }; for i in 0..row.len() {
        let p = row[i]; let x = at[0] + i * w;
        let on = this.is_on(p.kind, p.id);
        if on { rect(x + 0.004, v - high * 0.56, w - 0.008, high * 1.12, high / 2.0, "button"); }
        text(p.name, x + w / 2.0, v + 0.001, min(high, (w - 0.012) * 1.75 / p.name.len()), if on { "light" } else { "ink" });
    } }
}

fn draw_shop_shelves() {
    let list = this.things_page();
    for i in 0..list.len() {
        let g = list[i]; let b = thing_box(i); let r = i / in_row();
        let z = step_z(r * 2); let y = high_at(shop_row(r), z);
        let x = (b[0] + b[2] / 2.0 - 0.5) * 6.0;
        let s = small(g.id);
        switch g.id {
            "paint" | "tiles" => { for k in 0..2 { solid_can(#{ x: x - 0.17 + k * 0.34, y: y + 0.17, z: z, w: 0.3, h: 0.34, round: 0.03, color: if g.id == "paint" { "#c8d0dc" } else { "#ffffff" } }); solid_can(#{ x: x - 0.17 + k * 0.34, y: y + 0.345, z: z, w: 0.26, h: 0.03, color: this.thing_color(g.id) }); } }
            "lights" => { put_box(x, y + 0.36, z - 0.1, 1.2, 0.5, 0.06, "counter", 0.03); solid_model("thing lights", #{ x: x, y: y + 0.45, z: z, size: 0.2 }); }
            "cat" => solid_goo(#{ name: "shop cat", x: x, y: y, z: z, w: 0.85, h: 0.56, color: this.thing_color("cat"), mood: "asleep", wears: ["cat_ears"] }),
            _ => solid_model("thing " + g.id, #{ x: x, y: y + switch g.id { "clock" => 0.5, "curtains" => 0.46, "lights" => 0.45, "rug" => 0.3, "lamps" => 0.16, _ => 0.0 }, z: z, size: s * 1.35, tilt: if g.id == "rug" { 25 } else { 0 } })
        }
    }
}
fn draw_shop_words() {
    let list = this.things_page();
    for i in 0..list.len() {
        let g = list[i]; let b = thing_box(i); let v = shop_row(i / in_row()) + 0.082; let mid = b[0] + b[2] / 2.0;
        let has = g.id in this.own;
        let words = if has { g.name } else { "" + g.price };
        let can = this.coins >= g.price;
        if has { text(words, mid, v - 0.036, min(0.031, (b[2] - 0.02) * 1.75 / words.len()), "ink"); sign("check", mid - 0.015, v - 0.016, 0.03, 0.03, "good"); for k in 0..3 { plain_oval(b[0] + b[2] - 0.034, v - 0.19 + k * 0.03, 0.022, 0.022, if this.own[g.id] == k { "ink" } else { g.colors[k] }); } }
        else { let w = coins_wide(g.price, 0.034); rect(mid - w / 2.0 - 0.02, v - 0.021, w + 0.04, 0.042, 0.02, if can { "good" } else { "off" }); coins_text(g.price, mid - w / 2.0, v, 0.034, "light"); text(g.name, mid, v - 0.036, min(0.031, (b[2] - 0.02) * 1.75 / g.name.len()), "ink"); }
    }
    if pages() > 1 { draw_button(page_box(), "More things", "off", true); }
    draw_button(next_box(), "Next day", "button", true);
}

// What to want next: something for the shelves that's close, something for the café, or a longer row of orders by heart
fn draw_goal() {
    let new_part = ();
    for kind in ["cups", "drinks", "tops", "treats"] { for p in content(kind) { if p.from > this.served && (new_part == () || p.from < new_part.from) { new_part = p; } } }
    let thing = (); for g in content("things") { if thing == () && !(g.id in this.own) { thing = g; } }
    if new_part != () && new_part.from - this.served <= 3 { draw_goal_card(#{ says: "New on the shelf: " + new_part.name, n: new_part.from }, this.served, new_part.from, 0.108, "gem"); }
    else if thing != () { draw_goal_card(#{ says: thing.name + " for the café", n: thing.price }, this.coins, thing.price, 0.108, "star"); }
    else { draw_goal_card(#{ says: "Orders by heart in a row", n: max(this.best + 1, 10) }, this.row, this.best, 0.108, "heart"); }
}

fn draw() {
    look();
    this.make_things();
    this.draw_cafe();
    this.draw_people();
    let asks = this.phase == "tell" || this.peek;
    if this.phase == "shop" { this.draw_shop_shelves(); } else { this.draw_shelves(); }
    if this.phase == "make" && !this.peek { draw_order("tray", this.tray, 0, 0.98, -0.02, 0.62, #{}); }
    if this.phase == "board" { this.draw_board(); }
    if asks { for i in 0..this.who.len() { if this.who[i].got == () { this.draw_bubble(i); } } }

    badge("Day " + this.day, 0.02 - beside(), 0.014, 0.23);
    coin_badge(short(this.coins), 0.72 + beside(), 0.014, 0.26);
    // Who's still to come today
    for i in 0..this.all { let x = 0.5 + (i - (this.all - 1) / 2.0) * 0.052; plain_oval(x - 0.018, 0.038, 0.036, 0.036, "shade"); if i < this.came { sign("check", x - 0.013, 0.044, 0.026, 0.026, "gold"); } }
    this.draw_goal();

    if this.phase == "shop" { this.draw_shop_words(); } else { this.draw_shelf_names(); }
    if this.phase == "board" { this.draw_board_words(); draw_button(got_box(), "Got it!", "button", true); }
    if asks {
        for i in 0..this.who.len() {
            let w = this.who[i]; if w.got != () { continue; }
            let two = this.who.len() > 1;
            let mid = 0.5 + this.bubble_x(i) / 6.0; let wide = if two { 0.4 } else { 0.55 };
            if (w.usual || (w.ask ?? "") != "") && !this.peek { text_box(if w.usual { "The usual, please!" } else { w.ask }, mid - wide / 2.0, 0.28, wide, 0.2, 0.06, "ink"); sign(if w.usual { "heart" } else { "star" }, mid - 0.03, 0.47, 0.06, 0.06, if w.usual { "button" } else { "gold" }); }
            else { text(if this.peek { "I said..." } else if w.id != "" { "Hello! It's " + (if w.name.starts_with("A ") { "only me" } else { w.name }) + "." } else { content("hello")[(this.day + this.came + i) % 5] }, mid, 0.252, if two { 0.026 } else { 0.036 }, "off"); text_box(order_words(w.want), mid - wide / 2.0, 0.507, wide, 0.082, if two { 0.034 } else { 0.041 }, "ink"); }
        }
        draw_button(got_box(), "Got it!", "button", true);
    } else if this.phase == "make" {
        draw_button(ask_box(), "Ask again", "off", true);
        let ready = this.tray.cup != "" && this.tray.drink != "";
        draw_button(serve_box(), "Serve", "button", ready);
        // Whose it is, when there are two
        if this.who.len() > 1 { let x = 0.5 + this.stand_x(this.at) / 6.0; let b = wave(3.0, 0.0) * 0.006; sign("arrow", x - 0.032, 0.545 + b, 0.064, 0.064, "gold", 90); }
    }
    if this.phase == "happy" {
        rect(0.08, 0.5, 0.84, 0.085, 0.04, "panel"); text(this.says, 0.5, 0.544, min(0.045, 1.4 / max(this.says.len(), 1)), "ink");
        let g = grow("gain" + this.served); let up = this.t * 0.05;
        rect(0.4, 0.41 - up, 0.2, 0.07, 0.034, "shade"); coins_text(this.gain, 0.445, 0.446 - up, 0.05 * g, "light");
    }
    if this.phase == "close" {
        let says = counted(this.earned, "coin") + " today" + if this.by_heart > 0 { ", and " + this.by_heart + " by heart" } else { "" };
        draw_card(#{ title: "Closing time", good: true, says: says, goo: "hero", mood: "joy", stars: () }, end_buttons());
    }
    this.draw_note(0.2);
    this.draw_talk();
}

/* ---- A demo ---- */
// A day at a café that has nearly everything: each order is told, made from memory, and served, and something is bought at the end

fn watch_start() { this.watch_set(0); this.talk = []; this.coins = 60 + random(200); this.day = 20 + random(30); this.set_shelf(); this.open_day(); }
fn next_press() {
    switch this.phase {
        // (As long as it takes to read)
        "tell" | "board" => #{ act: ["spot", "got"], aim: 2.6 },
        "make" => {
            let want = this.who[this.at].want; let has = this.tray;
            if has.cup != want.cup { return ["spot", "put cups " + want.cup]; }
            if has.drink != want.drink { return ["spot", "put drinks " + want.drink]; }
            for id in want.tops { if !has.tops.contains(id) { return ["spot", "put tops " + id]; } }
            if has.treat != want.treat { return ["spot", "put treats " + want.treat]; }
            ["spot", "serve"]
        }
        "close" => { this.acts += 1; if this.acts > 1 { "next" } else { #{ act: ["spot", "shop"], aim: 3.0 } } }
        "shop" => {
            this.acts += 1;
            if this.acts > 4 { return "next"; }
            let list = this.things_page();
            for i in 0..list.len() { if !(list[i].id in this.own) && list[i].price <= this.coins { return #{ act: ["spot", "thing" + (this.first_thing() + i)], aim: 1.2, rest: 2.0 }; } }
            #{ act: ["spot", if this.acts == 4 || pages() == 1 { "thing" + (this.first_thing() + this.acts) } else { "page" }], rest: 1.6 }
        }
        _ => ()
    }
}
