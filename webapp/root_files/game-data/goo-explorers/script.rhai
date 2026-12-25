// Goo Explorers. `mode` is the screen: camp, map, plan, team (a postcard), home (unpacking), walk, cook, gear, shelf, or
// goos. The four skills are always in the order climbing, light, warmth, nerve. Places 0 to 29 are made by hand, and those
// past them come from the level maker, a few at a time, in `beyond`. A team keeps how many seconds it has been `gone`, never
// a time of day, so a clock that's set back only means that no time went by.

fn theme() { #{ button_ink: "light", star: "gold", closed: "off" } }
// (index_of takes a word that's also a function's name, such as "hush", for that function)
fn where_in(list, one) { for i in 0..list.len() { if list[i] == one { return i; } } -1 }
fn skill_name(s) { ["Climbing", "Light", "Warmth", "Nerve"][s] }
fn story_places() { 30 }

fn start(puzzle) {
    let game = #{
        mode: "camp", time: 0.0, last_seen: (), goos: [], bonds: #{}, mats: #{ twine: 4, berry: 4 }, meals: #{ buns: 1 }, gear: #{}, wins: [], known: [], beyond: [], made: 30,
        teams: [], land: 0, here: (), picked: [], packed: [], meal: "", fc: (), open: 0, card: 0, unpack: [], at: 0, after: "", sel: "", page: 0, curios: [], keeps: [],
        walk: (), walks: 0, cook: (), stitch: -1, deco: [], deco_of: -1, places: [], fin: false, step: 0.0,
        talk: [], said: 0, quiet: 0.0, told: [], note: "", note_time: 0.0, coins: 0
    };
    for i in 0..story_places() { game.wins.push(0); game.known.push(0); }
    game.gear.rope = #{ n: 1, out: 0, wear: 0 };
    game.join("nib"); game.join("dumpling");
    game.tell("start");
    game
}

/* ---- Goos: what they're good at, and who's friends with whom ---- */

fn join(k) { if this.place_in(k) < 0 { this.goos.push(#{ k: k, xp: 0, trips: 0, out: false }); } }
fn place_in(k) { for i in 0..this.goos.len() { if this.goos[i].k == k { return i; } } -1 }
fn level_of(xp) { let n = 1; for need in [3, 7, 13, 21, 32] { if xp >= need { n += 1; } } n }
// Each level adds one, to what a goo does best and then to what it does next best
fn skills_of(about, xp) {
    let all = about.base; let lv = level_of(xp);
    all[about.first] += lv / 2; all[about.second] += (lv - 1) / 2;
    all
}
fn pair_name(a, b) { if a < b { a + " " + b } else { b + " " + a } }
// 0, 1 for friends, or 2 for best friends
fn bond(a, b) { let n = this.bonds[pair_name(a, b)] ?? 0; if n >= 10 { 2 } else if n >= 4 { 1 } else { 0 } }
fn traits_in(who, goos, name) { let n = 0; for k in who { if goos[k].traits.contains(name) { n += 1; } } n }
fn pack_room() { this.picked.len() + traits_in(this.picked, content("goos"), "packer") }

/* ---- Places ---- */

fn won() { let n = 0; for w in this.wins { if w > 0 { n += 1; } } n }
fn story_done() { this.wins[story_places() - 1] > 0 }
// Three new places are open at any time, and the last waits until every other was reached
fn is_open(n) { if n >= story_places() { return true; } let won = this.won(); if n == story_places() - 1 { won >= n } else { n < won + 3 || this.wins[n] > 0 } }
fn place_of(n) {
    if n < story_places() { let p = content("places")[n]; p.n = n; return p; }
    for p in this.beyond { if p.n == n { return p; } }
    ()
}
fn known_at(n) { if n < story_places() { this.known[n] } else { let p = this.place_of(n); if p == () { 0 } else { p.knew } } }
fn is_new(n) { n >= story_places() || this.wins[n] == 0 }
fn is_busy(n) { for t in this.teams { if t.p.n == n { return true; } } false }
fn tents() { let won = this.won(); if won < 3 { 1 } else if won < 11 { 2 } else { 3 } }
fn look_now(p) { if p.look == () { p.land } else { p.look } }
fn land_open(l) { if l == 4 { return this.story_done(); } this.is_open([0, 8, 16, 23][l]) }

fn make(plan) {
    let look = parse_int(plan.look);
    let mins = parse_int(plan.mins);
    let asks = [0, 0, 0, 0];
    let best = [3, 0, 1, 2][look];
    let other = (best + 1 + random(3)) % 4;
    asks[best] = plan.main.round().to_int();
    asks[other] = plan.other.round().to_int();
    if plan.third == true { let k = random(4); if asks[k] > 0 { return (); } asks[k] = 2 + random(4); }
    let first = pick(["Whispering", "Upside-Down", "Lost", "Second", "Giggling", "Velvet", "Forgotten", "Marmalade", "Almost", "Sideways", "Tuesday", "Hiccup", "Lemon", "Drowsy", "Borrowed", "Wobbly"]);
    let last = switch plan.prop { "gate" => "Gate", "pond" => "Pond", "hut" => "Hut", "caps" => "Mushrooms", "nest" => "Nest", "mill" => "Mill", "arch" => "Arch", "bridge" => "Bridge", "teapot" => "Teapot", "stairs" => "Stairs", "flags" => "Pass", "ladder" => "Ladder", "boat" => "Harbor", "door" => "Door", "clock" => "Clock", "books" => "Bookshop", "wheel" => "Wheel", "whale" => "Whale", _ => "Lamp" };
    let goods = [["twine", "berry"], ["copper", "honey"], ["crystal", "glowcap"], ["wool", "mint"]][look];
    let many = 3.0 + sqrt(mins * 1.0) * 0.75;
    let mats = #{}; mats[goods[0]] = many.round().to_int(); mats[goods[1]] = (many * 0.7).round().to_int();
    let thing = switch plan.shape { "book" => "Book", "acorn" => "Acorn", "globe" => "Snow Globe", _ => plan.shape.sub_string(0, 1).to_upper() + plan.shape.sub_string(1) };
    let how = pick(["Spare", "Very Old", "Brand-New", "Unlucky", "Royal", "Pocket", "Ticklish", "Polite", "Moon", "Holiday", "Secret", "Honest"]);
    #{ name: first + " " + last, land: 4, look: look, mins: mins, asks: asks, mats: mats, prop: plan.prop, find: [how + " " + thing, plan.shape, pick(["red", "orange", "gold", "mint", "sky", "violet", "rose", "copper"]), "From " + first + " " + last + "."], story: "" }
}
fn more_places() {
    if !this.story_done() { return; }
    while this.beyond.len() < 4 {
        let p = make_level(this.made + 1);
        p.n = this.made; p.knew = 0;
        // (Four places on the page, so a new one takes the free one)
        let free = 0;
        for slot in 0..4 { let used = false; for o in this.beyond { if o.slot == slot { used = true; } } if !used { free = slot; break; } }
        p.slot = free; p.x = [0.27, 0.72, 0.3, 0.7][free]; p.y = [1.04, 0.88, 0.64, 0.42][free];
        this.beyond.push(p); this.made += 1;
    }
}

/* ---- The forecast, which is worked out the same way when it matters ---- */

fn gear_adds(kind, about) { let g = this.gear[kind]; about.adds - if g != () && g.wear >= 3 { 1 } else { 0 } }
fn forecast(p, who, packed, meal) {
    let goos = content("goos"); let kinds = content("gear");
    let have = [0, 0, 0, 0];
    for k in who { let s = skills_of(goos[k], this.goos[this.place_in(k)].xp); for i in 0..4 { have[i] += s[i]; } }
    if who.len() == 3 { have[2] += traits_in(who, goos, "cosy"); }
    if p.mins >= 60 { have[1] += traits_in(who, goos, "owl"); }
    if this.is_new(p.n) { have[3] += traits_in(who, goos, "brave"); }
    for g in packed { have[kinds[g].skill] += this.gear_adds(g, kinds[g]); }
    if meal != "" { have[content("meals")[meal].skill] += 2 + traits_in(who, goos, "foodie"); }
    // Friends, and having learned the way, count for whatever is short
    let pals = 0;
    for a in 0..who.len() { for b in a + 1..who.len() { pals += this.bond(who[a], who[b]); } }
    let known = this.known_at(p.n);
    let short = 0; let over = 0;
    for i in 0..4 { if p.asks[i] > 0 { let d = p.asks[i] - have[i]; if d > 0 { short += d; } else { over -= d; } } }
    let left = max(short - pals - known, 0);
    let sure = limit(10 - left * 2, 1, 10);
    if sure < 10 { sure = min(sure + traits_in(who, goos, "lucky"), 10); }
    let extra = limit(1 + (over + max(pals + known - short, 0)) / 2 + traits_in(who, goos, "nosy") * 2, 1, 9);
    let long = p.mins * 60.0; for i in 0..traits_in(who, goos, "brisk") { long *= 0.9; }
    #{ have: have, pals: pals, known: known, left: left, sure: sure, extra: extra, long: long }
}
fn count_up() { this.fc = this.forecast(this.here, this.picked, this.packed, this.meal); }

/* ---- Sending a team, and time going by ---- */

fn open_plan(n) {
    this.here = this.place_of(n); this.mode = "plan"; this.meal = ""; this.packed = [];
    let old = this.picked; this.picked = [];
    for k in old { let i = this.place_in(k); if i >= 0 && !this.goos[i].out { this.picked.push(k); } }
    this.count_up(); sound("pick");
}
fn free_goos() { let n = 0; for g in this.goos { if !g.out { n += 1; } } n }
fn toggle_goo(k) {
    let at = where_in(this.picked, k);
    if at >= 0 { this.picked.remove(at); sound("unpick"); while this.packed.len() > this.pack_room() { this.packed.pop(); } }
    else if this.goos[this.place_in(k)].out { sound("no"); this.say_so(content("goos")[k].name + " is out on a trip"); return; }
    else if this.picked.len() >= 3 { this.picked.remove(0); this.picked.push(k); sound("pick"); while this.packed.len() > this.pack_room() { this.packed.pop(); } }
    else { this.picked.push(k); sound("pick"); }
    this.count_up();
}
fn spare(kind) { let g = this.gear[kind]; if g == () { 0 } else { g.n - g.out } }
fn toggle_gear(kind) {
    let at = where_in(this.packed, kind);
    if at >= 0 { this.packed.remove(at); sound("unpick"); }
    else if this.spare(kind) < 1 { sound("no"); this.say_so("Another team has it"); return; }
    else if this.packed.len() >= this.pack_room() { sound("no"); this.say_so(if this.picked.len() == 0 { "Pick who's going first" } else { "Their hands are full" }); return; }
    else { this.packed.push(kind); sound("pick"); }
    this.count_up();
}
fn toggle_meal(m) { if this.meal == m { this.meal = ""; sound("unpick"); } else { this.meal = m; sound("pick"); } this.count_up(); }

fn why_not() {
    if this.is_busy(this.here.n) { return "A team is on its way there"; }
    if this.teams.len() >= this.tents() { return if this.tents() == 1 { "Your team is still out" } else { "Every team is out" }; }
    if this.picked.len() < 2 { return if this.free_goos() < 2 { "Two goos have to be home" } else { "Pick two or three goos" }; }
    ""
}
fn send() {
    let no = this.why_not();
    if no != "" { sound("no"); this.say_so(no); return; }
    this.count_up();
    let fc = this.fc; let p = this.here;
    for k in this.picked { this.goos[this.place_in(k)].out = true; }
    for g in this.packed { this.gear[g].out += 1; }
    if this.meal != "" { this.meals[this.meal] -= 1; }
    let t = #{ p: p, who: this.picked, gear: this.packed, meal: this.meal, sure: fc.sure, extra: fc.extra, long: fc.long, gone: 0.0, roll: random(10), roll2: random(10), more: 0, cards: [], told: false, slow: random(100) };
    t.cards = this.write_cards(t);
    this.teams.push(t);
    this.picked = []; this.packed = []; this.meal = "";
    this.mode = "camp"; sound("depart");
    this.say_so(names_of(t.who) + " set off!");
}
fn names_of(who) {
    let goos = content("goos"); let line = "";
    for i in 0..who.len() { line += (if i == 0 { "" } else if i == who.len() - 1 { " and " } else { ", " }) + goos[who[i]].name; }
    line
}
// Postcards come a fifth, two fifths, and three fifths of the way. The later ones may ask something
fn write_cards(t) {
    let all = []; let goos = content("goos"); let asks = content("choices");
    let n = if t.long < 400.0 { 1 } else if t.long < 9000.0 { 2 } else { 3 };
    let asked = if this.won() == 0 { 9 } else { random(n) };
    let last = -1;
    for i in 0..n {
        let k = t.who[(t.slow + i) % t.who.len()];
        let card = #{ at: t.long * (0.2 + i * 0.2), who: k, says: goos[k].lines[random(4)], ask: -1, picked: -1, read: false };
        if i == asked {
            for tries in 0..6 {
                let c = random(asks.len());
                // (Only a question that makes a difference)
                if ((asks[c].sure ?? 0) > 0 && t.sure >= 10) || ((asks[c].sure ?? 0) < 0 && t.sure <= 1) { continue; }
                card.ask = c; card.says = asks[c].says; break;
            }
        }
        all.push(card);
    }
    all
}
fn went_well(t) { t.roll < t.sure }
fn home_at(t) { if went_well(t) { t.long } else { t.long * setting("early_part") } }
fn is_home(t) { t.gone >= home_at(t) }
fn cards_in(t) { let n = 0; for c in t.cards { if t.gone >= c.at { n += 1; } } n }
fn unread(t) { let n = 0; for c in t.cards { if t.gone >= c.at && !c.read { n += 1; } } n }

fn answer(which) {
    let t = this.teams[this.open]; let card = t.cards[this.card];
    if card.ask < 0 || card.picked >= 0 || is_home(t) { return; }
    t.cards[this.card].picked = which;
    if which == 1 {
        let c = content("choices")[card.ask];
        t.sure = limit(t.sure + (c.sure ?? 0), 1, 10); t.extra = limit(t.extra + (c.extra ?? 0), 0, 10); t.more += c.mats ?? 0;
        t.long = t.gone + (t.long - t.gone) * (1.0 - (c.quick ?? 0.0));
    }
    this.teams[this.open] = t;
    sound("post"); this.say_so(if demo() { "The answer is on its way" } else { "Your answer is on its way" });
}
// What an answer changes, in words
fn effect_of(c) {
    let all = [];
    let s = c.sure ?? 0; if s != 0 { all.push("all the way " + if s > 0 { "+" } else { "-" } + abs(s) + " in 10"); }
    let e = c.extra ?? 0; if e != 0 { all.push("extra find " + if e > 0 { "+" } else { "-" } + abs(e) + " in 10"); }
    if (c.mats ?? 0) > 0 { all.push(c.mats + " more of each thing"); }
    let q = c.quick ?? 0.0; if q > 0.0 { all.push("home sooner"); } else if q < 0.0 { all.push("home later"); }
    let line = ""; for a in all { line += (if line == "" { "" } else { ", " }) + a; }
    if line == "" { "" } else { line.sub_string(0, 1).to_upper() + line.sub_string(1) }
}

fn pass_time(seconds) {
    let away = if clock() == 0 || demo() { seconds } else { this.time_away(60 * 86400) };
    if away <= 0.0 { return; }
    for i in 0..this.teams.len() {
        let was = cards_in(this.teams[i]); let out = !is_home(this.teams[i]);
        if !out { continue; }
        this.teams[i].gone += away;
        if is_home(this.teams[i]) { sound("home"); this.say_so(names_of(this.teams[i].who) + if this.teams[i].who.len() > 1 { " are home!" } else { " is home!" }); }
        else if cards_in(this.teams[i]) > was { sound("post"); this.say_so("A postcard from " + this.teams[i].p.name); }
    }
}

/* ---- Home again ---- */

fn add_mat(m, n) { this.mats[m] = (this.mats[m] ?? 0) + n; }
fn fill_names(line, who) { let goos = content("goos"); line.replace("{a}", goos[who[0]].name); line.replace("{b}", goos[who[1 % who.len()]].name); line }
// Everything is theirs at once, and `unpack` only shows it one thing at a time
fn open_home(i) {
    let t = this.teams[i];
    this.teams.remove(i);
    let goos = content("goos"); let p = t.p; let n = p.n; let ok = went_well(t);
    let bag = []; let fresh = this.is_new(n);
    let tents = this.tents(); let lands = []; for l in 0..4 { lands.push(this.land_open(l)); }
    let line = if !ok { let e = content("early"); e[t.slow % e.len()] } else if n >= story_places() { let f = content("far"); f[t.slow % f.len()] } else if fresh { p.story } else { let a = content("again"); a[t.slow % a.len()] };
    bag.push(#{ what: "story", title: if ok { "Home from " + p.name } else { "Home early" }, says: fill_names(line, t.who), good: ok });
    let half = !ok && traits_in(t.who, goos, "stubborn") == 0;
    let mats = #{}; for m in p.mats.keys() { mats[m] = (if half { (p.mats[m] + 1) / 2 } else { p.mats[m] }) + t.more; this.add_mat(m, mats[m]); }
    bag.push(#{ what: "mats", mats: mats, title: "In their bags", says: if half { "Half of what they went for" } else { "Good for cooking and making gear" } });
    if ok && fresh {
        bag.push(#{ what: "find", find: p.find, title: p.find[0], says: p.find[3] });
        if n < story_places() { this.wins[n] = 1; }
        else { this.keeps.push(p.find); if this.keeps.len() > 42 { this.keeps.remove(0); } for k in 0..this.beyond.len() { if this.beyond[k].n == n { this.beyond.remove(k); break; } } }
    } else if ok { this.wins[n] += 1; }
    if !ok {
        let by = 1 + traits_in(t.who, goos, "mapper");
        if n < story_places() { this.known[n] += by; } else { for k in 0..this.beyond.len() { if this.beyond[k].n == n { this.beyond[k].knew += by; } } }
        bag.push(#{ what: "way", title: "They learned the way", says: p.name + " asks for " + by + " less from now on" });
    }
    if t.roll2 < t.extra {
        let land = look_now(p); let left = [];
        for c in 0..3 { if !this.curios.contains(land * 3 + c) { left.push(c); } }
        if left.len() > 0 { let c = pick(left); this.curios.push(land * 3 + c); let f = content("curios")[land][c]; bag.push(#{ what: "find", find: f, title: f[0], says: f[3], extra: true }); }
        else { let more = #{}; for m in p.mats.keys() { more[m] = 3; this.add_mat(m, 3); } bag.push(#{ what: "mats", mats: more, title: "Something extra", says: "It was just lying there" }); }
    }
    if n < story_places() && ok && fresh && p.meets != () && this.place_in(p.meets) < 0 { this.join(p.meets); bag.push(#{ what: "meet", k: p.meets, title: goos[p.meets].name + " joins the camp!", says: goos[p.meets].hello }); }
    // Friends
    let by = 1 + traits_in(t.who, goos, "chatty");
    for a in 0..t.who.len() { for b in a + 1..t.who.len() {
        let was = this.bond(t.who[a], t.who[b]);
        this.befriend(t.who[a], t.who[b], by);
        let now = this.bond(t.who[a], t.who[b]);
        if now > was { bag.push(#{ what: "friends", a: t.who[a], b: t.who[b], title: if now == 2 { "Best friends!" } else { "New friends!" }, says: names_of([t.who[a], t.who[b]]) + if now == 2 { " finish each other's soup" } else { " look out for each other" } }); }
    } }
    let xp = 1 + if p.mins >= 15 { 1 } else { 0 } + if p.mins >= 60 { 1 } else { 0 } + if p.mins >= 180 { 1 } else { 0 };
    for k in t.who {
        let g = this.place_in(k); this.goos[g].out = false; this.goos[g].trips += 1;
        let was = level_of(this.goos[g].xp); let before = skills_of(goos[k], this.goos[g].xp);
        this.goos[g].xp += xp;
        if level_of(this.goos[g].xp) > was {
            let after = skills_of(goos[k], this.goos[g].xp); let line = "";
            for s in 0..4 { if after[s] > before[s] { line += (if line == "" { "" } else { " and " }) + (after[s] - before[s]) + " more " + skill_name(s).to_lower(); } }
            bag.push(#{ what: "level", k: k, title: goos[k].name + " has grown", says: line });
        }
    }
    let tidy = traits_in(t.who, goos, "tidy") > 0;
    for g in t.gear { this.gear[g].out -= 1; if !tidy && this.gear[g].wear < 3 { this.gear[g].wear += 1; if this.gear[g].wear == 3 { bag.push(#{ what: "worn", kind: g, title: content("gear")[g].name + " needs mending", says: "It works, but helps 1 less until then" }); } } }
    if this.tents() > tents { bag.push(#{ what: "tent", title: "A new tent!", says: "Now " + this.tents() + " teams can be out at once" }); }
    for l in 1..4 { if this.land_open(l) && !lands[l] { bag.push(#{ what: "land", land: l, title: content("lands")[l].name, says: content("lands")[l].says }); this.after = "land" + l; } }
    if ok && fresh && p.tale != () { this.after = p.tale; }
    this.more_places();
    this.unpack = bag; this.at = 0; this.here = p; this.picked = t.who; this.mode = "home";
    sound("home"); this.shown();
}
fn befriend(a, b, by) { let n = pair_name(a, b); this.bonds[n] = (this.bonds[n] ?? 0) + by; }
fn shown() {
    let u = this.unpack[this.at];
    if u.what == "find" || u.what == "meet" || u.what == "tent" || u.what == "land" { sound("star"); fireworks(["gold", "rose", "mint", "sky"], 0.42); } else if this.at > 0 { sound("unpack"); burst(0.5, 0.45, "gold", 10); }
}
fn next_item() {
    this.at += 1;
    if this.at < this.unpack.len() { this.shown(); return; }
    this.unpack = []; this.at = 0; this.mode = "camp"; sound("tap");
    let part = this.after; this.after = "";
    if part != "" { this.tell(part); }
    if part == "end" { this.fin = true; }
}

/* ---- Gear and meals ---- */

fn can_pay(cost) { for m in cost.keys() { if (this.mats[m] ?? 0) < cost[m] { return false; } } true }
fn cost_of(kind) { let c = content("gear")[kind].cost; let n = if this.gear[kind] == () { 0 } else { this.gear[kind].n }; for m in c.keys() { c[m] += c[m] * n / 2; } c }
fn build_gear(kind) {
    if this.gear[kind] != () && this.gear[kind].n >= 3 { sound("no"); this.say_so("Three is plenty"); return; }
    let cost = this.cost_of(kind);
    if !this.can_pay(cost) { sound("no"); this.say_so("Something for it is still missing"); return; }
    for m in cost.keys() { this.mats[m] -= cost[m]; }
    if this.gear[kind] == () { this.gear[kind] = #{ n: 1, out: 0, wear: 0 }; } else { this.gear[kind].n += 1; }
    sound("build"); burst(0.5, 1.2, "gold", 20); this.say_so(content("gear")[kind].name + " is ready!");
}
// Mending is six stitches, one after another
fn stitch_at(i) { [0.2 + i * 0.12, 1.18 + (i % 2) * 0.12] }
fn sew(i) {
    if i != this.stitch { sound("no"); return; }
    this.stitch += 1; sound("stitch"); let at = stitch_at(i); burst(at[0], at[1], "gold", 5);
    if this.stitch >= 6 { this.stitch = -1; this.gear[this.sel].wear = 0; sound("star"); this.say_so("Good as new!"); }
}

fn meal_need() { 3 }
fn begin_cook(m) {
    let food = content("meals")[m].cost;
    if (this.mats[food] ?? 0) < meal_need() { sound("no"); this.say_so("That takes " + meal_need() + " " + content("mats")[food].to_lower()); return; }
    this.mats[food] -= meal_need();
    this.cook = #{ kind: m, t: 0.0, tries: 0, hits: 0, zone: 0.3 + random() * 0.4, last: "", done: false };
    sound("stir");
}
fn needle_at() { 0.5 - cos(this.cook.t * (1.9 + this.cook.tries * 0.45)) * 0.5 }
fn zone_wide() { 0.15 - this.cook.tries * 0.02 }
fn stir() {
    if this.cook.done || this.cook.t < 0.35 { return; }
    let hit = abs(this.needle_at() - this.cook.zone) < this.zone_wide() + 0.015;
    if hit { this.cook.hits += 1; this.cook.last = "Lovely!"; sound("stir"); burst(0.5, 0.62, "gold", 14); } else { this.cook.last = "A bit lumpy"; sound("no"); }
    rise(this.cook.last, 0.5, 0.5, 0.07, "light");
    this.cook.tries += 1; this.cook.t = 0.0; this.cook.zone = 0.2 + random() * 0.6;
    if this.cook.tries >= 3 {
        let n = max(this.cook.hits, 1);
        this.meals[this.cook.kind] = (this.meals[this.cook.kind] ?? 0) + n;
        this.cook.done = true; if this.cook.hits == 3 { sound("star"); }
        this.cook.made = n;
    }
}

/* ---- A walk of your own ---- */
// Six rows of three stops, from the camp at the bottom to the flag at the top. A road's cost is in daylight, and every
// stop is worth something: goods, a rest that gives daylight back, a surprise, or somebody who asks for a little time.

fn kinds_for(land) { [["twine", "berry"], ["copper", "honey"], ["crystal", "glowcap"], ["wool", "mint"]][land] }
fn stop_worth(s) { switch s.kind { "good" => s.n, "gift" => 3, _ => 0 } }
fn begin_walk(land) {
    let look = if land == 4 { random(4) } else { land };
    let goods = kinds_for(look);
    let stops = [];
    for r in 0..6 {
        let row = [];
        for c in 0..3 {
            let v = random(100);
            let s = #{ x: 0.2 + c * 0.3 + (random() - 0.5) * 0.09, y: 1.2 - r * 0.152 + (random() - 0.5) * 0.04, kind: if v < 52 { "good" } else if v < 66 { "rest" } else if v < 80 { "gift" } else if v < 92 { "ask" } else { "view" }, n: 0, g: "", roads: [], ask: random(6) };
            if s.kind == "good" { s.g = goods[random(2)]; s.n = 1 + random(4); }
            row.push(s);
        }
        stops.push(row);
    }
    for r in 0..5 {
        for c in 0..3 { for to in max(c - 1, 0)..min(c + 2, 3) { if to == c || random(100) < 62 { stops[r][c].roads.push([to, 1 + random(3)]); } } }
        // (Two roads never cross)
        for c in 0..2 {
            let a = -1; let b = -1;
            for i in 0..stops[r][c].roads.len() { if stops[r][c].roads[i][0] == c + 1 { a = i; } }
            for i in 0..stops[r][c + 1].roads.len() { if stops[r][c + 1].roads[i][0] == c { b = i; } }
            if a >= 0 && b >= 0 { if random(2) == 0 { stops[r][c].roads.remove(a); } else { stops[r][c + 1].roads.remove(b); } }
        }
    }
    let first = []; for c in 0..3 { first.push([c, 1 + random(2)]); stops[5][c].roads = [[0, 1 + random(2)]]; }
    let w = #{ land: look, stops: stops, first: first, r: -1, c: 0, light: 0, need: [], got: #{}, worth: 0, best: 0, pals: [], move: (), t: 0.0, end: "", stars: 0, trail: [], asks: false, says: "" };
    // How much daylight the flag takes from each stop, without any rests
    let need = [];
    for r in 0..6 { need.push([0, 0, 0]); }
    for i in 0..6 { let r = 5 - i; for c in 0..3 { let low = 99; for road in stops[r][c].roads { low = min(low, road[1] + if r == 5 { 0 } else { need[r + 1][road[0]] }); } need[r][c] = low; } }
    w.need = need;
    let low = 99; for road in first { low = min(low, road[1] + need[0][road[0]]); }
    w.light = low + 3;
    w.best = best_walk(w);
    let free = []; for g in this.goos { if !g.out { free.push(g.k); } }
    free = shuffled(free); w.pals = free.extract(0, min(2, free.len()));
    this.walk = w; this.mode = "walk"; this.deco_of = -1;
    sound("depart");
}
// The most a walk can bring home, for its stars
fn best_walk(w) {
    let after = walk_table(w)[0];
    let best = 0; for road in w.first { if w.light >= road[1] { best = max(best, after[road[0]][w.light - road[1]]); } }
    best
}
// The most still to be had from each stop on, by the daylight there's left on getting there
fn walk_table(w) {
    let most = w.light + 13;
    let after = []; let all = [];
    for i in 0..6 {
        let r = 5 - i; let now = [];
        for c in 0..3 {
            let s = w.stops[r][c]; let list = [];
            for l in 0..most {
                let light = l + if s.kind == "rest" { 2 } else { 0 };
                let best = -99;
                for deal in 0..if s.kind == "ask" && l > 0 { 2 } else { 1 } {
                    for road in s.roads {
                        let left = light - deal - road[1];
                        if left < 0 { continue; }
                        best = max(best, stop_worth(s) + deal * 4 + if r == 5 { 0 } else { after[road[0]][min(left, most - 1)] });
                    }
                }
                list.push(best);
            }
            now.push(list);
        }
        after = now; all.insert(0, now);
    }
    all
}
fn walk_roads() { let w = this.walk; if w.r < 0 { w.first } else { w.stops[w.r][w.c].roads } }
fn walk_place(r, c) { if r < 0 { [0.5, 1.345] } else if r > 5 { [0.5, 0.265] } else { let s = this.walk.stops[r][c]; [s.x, s.y] } }
fn step_to(c) {
    if this.walk.move != () || this.walk.end != "" || this.walk.asks { return; }
    for road in this.walk_roads() {
        if road[0] != c { continue; }
        if road[1] > this.walk.light { sound("no"); this.say_so("Not enough daylight for that road"); return; }
        this.walk.light -= road[1];
        this.walk.move = [this.walk.r, this.walk.c, this.walk.r + 1, c]; this.walk.t = 0.0; sound("step");
    }
}
fn walk_got(g, n) { this.walk.got[g] = (this.walk.got[g] ?? 0) + n; this.walk.worth += n; let at = this.walk_place(this.walk.r, this.walk.c); burst(at[0], at[1], "gold", 10); rise("+" + n, at[0], at[1] - 0.08, 0.06, "light"); sound("unpack"); }
fn walk_frame(seconds) {
    let w = this.walk;
    if w == () || w.move == () { return; }
    this.walk.t += seconds * 1.5;
    if this.walk.t < 1.0 { return; }
    let m = w.move;
    this.walk.move = (); this.walk.r = m[2]; this.walk.c = m[3]; this.walk.trail.push([m[1], m[3]]);
    if m[2] > 5 { this.end_walk(true); return; }
    let s = this.walk.stops[m[2]][m[3]]; let goods = kinds_for(w.land);
    switch s.kind {
        "good" => this.walk_got(s.g, s.n),
        "gift" => this.walk_got(goods[s.ask % 2], 3),
        "rest" => { this.walk.light += 2; rise("+2", s.x, s.y - 0.08, 0.06, "gold"); sound("stir"); }
        "ask" => { if this.walk.light > 0 { this.walk.asks = true; sound("post"); return; } }
        _ => { }
    }
    this.check_dark();
}
fn check_dark() {
    for road in this.walk_roads() { if road[1] <= this.walk.light { return; } }
    this.end_walk(false);
}
fn answer_walk(yes) {
    let s = this.walk.stops[this.walk.r][this.walk.c];
    this.walk.asks = false;
    if yes { this.walk.light -= 1; this.walk_got(kinds_for(this.walk.land)[s.ask % 2], 4); this.say_so(content("snags")[s.ask].thanks); } else { sound("tap"); }
    this.check_dark();
}
fn end_walk(ok) {
    let w = this.walk;
    let stars = if !ok { 0 } else if w.worth * 10 >= w.best * 9 { 3 } else if w.worth * 10 >= w.best * 6 { 2 } else { 1 };
    let goods = kinds_for(w.land);
    if !ok { for g in w.got.keys() { w.got[g] = (w.got[g] + 1) / 2; } }
    if stars == 3 { for g in goods { w.got[g] = (w.got[g] ?? 0) + 1; } }
    for g in w.got.keys() { this.add_mat(g, w.got[g]); }
    if ok && w.pals.len() == 2 { this.befriend(w.pals[0], w.pals[1], 1); }
    w.stars = stars; w.end = if ok { "flag" } else { "dark" }; w.move = ();
    this.walk = w; this.walks += 1;
    if ok { sound("star"); fireworks(["gold", "rose", "mint", "sky"], 0.4); } else { sound("dusk"); }
}

/* ---- Moments ---- */

fn on_frame(seconds) {
    this.time += seconds;
    this.pass_time(seconds);
    this.note_frame(seconds);
    if this.talk_frame(seconds) { return true; }
    if this.mode == "walk" { this.walk_frame(seconds); }
    if this.mode == "cook" && this.cook != () && !this.cook.done { this.cook.t += seconds; }
    true
}
fn finished() { false }
fn status() { "" }

/* ---- Pressing things ---- */

fn camp_view() { camera(0, 9.2, 12.6, 0, -0.75, 0.6, 37); }
fn camp_place(id) { switch id { "cook" => [0.0, 1.5, 0.0], "gear" => [2.75, 0.9, 1.9], "shelf" => [2.7, 1.6, -1.7], "goos" => [-2.7, 1.5, -1.7], _ => [-2.75, 0.9, 1.9] } }
fn camp_names() { [["cook", "Cook"], ["gear", "Gear"], ["shelf", "Shelf"], ["goos", "Goos"], ["map", "Map"]] }
fn camp_boxes() {
    camp_view();
    let all = [];
    for one in camp_names() { let p = camp_place(one[0]); let s = on_screen(p[0], p[1], p[2]); all.push(#{ id: one[0], x: s.x - 0.12, y: s.y - 0.1, w: 0.24, h: 0.2, label: one[1] }); }
    all
}
fn slot_box(i) { #{ x: 0.03 + i * 0.316, y: 1.125, w: 0.308, h: 0.25 } }
fn back_spot() { #{ id: "back", x: 0.03, y: 0.03, w: 0.15, h: 0.1, label: "Back" } }

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.fin { return card_spots([["fin", "Open Her Maps", "Close"]]); }
    let all = [];
    switch this.mode {
        "camp" => {
            all.push(#{ id: "trip", x: 0.03, y: 1.41, w: 0.56, h: 0.15, label: "Plan a trip" });
            all.push(#{ id: "walk", x: 0.61, y: 1.41, w: 0.36, h: 0.15, label: "Go for a walk yourself" });
            for i in 0..this.teams.len() { let b = slot_box(i); let t = this.teams[i]; b.id = "team " + i; b.label = if is_home(t) { "Welcome " + names_of(t.who) + " home" } else { names_of(t.who) + ", " + unread(t) + " new postcards, home in " + span(home_guess(t)) }; all.push(b); }
            all += camp_boxes();
        }
        "map" => {
            all.push(back_spot());
            for p in this.places { if p.open { all.push(#{ id: "place " + p.n, x: p.x - 0.085, y: p.y - 0.075, w: 0.17, h: 0.16, label: p.name + ", " + span(p.mins * 60.0) + if p.won { ", reached" } else { ", new" } }); } }
            for l in 0..5 { if this.land_open(l) { all.push(#{ id: "land " + l, x: 0.03 + l * 0.19, y: 1.42, w: 0.18, h: 0.14, label: content("lands")[l].name }); } }
        }
        "plan" => {
            all.push(back_spot());
            for i in 0..this.goos.len() { let b = goo_box(i, this.goos.len()); b.id = "goo " + this.goos[i].k; b.label = this.goo_label(this.goos[i].k); all.push(b); }
            let list = this.things();
            for i in 0..list.len() { let b = thing_box(i, list.len()); b.id = list[i][0] + " " + list[i][1]; b.label = content(if list[i][0] == "pack" { "gear" } else { "meals" })[list[i][1]].name + if this.packed.contains(list[i][1]) || this.meal == list[i][1] { ", packed" } else { "" }; all.push(b); }
            all.push(#{ id: "send", x: 0.03, y: 1.455, w: 0.94, h: 0.115, label: "Send them off" });
        }
        "team" => {
            all.push(back_spot());
            let t = this.teams[this.open]; let n = cards_in(t);
            if this.card > 0 { all.push(#{ id: "older", x: 0.03, y: 1.45, w: 0.2, h: 0.11, label: "Older postcard" }); }
            if this.card < n - 1 { all.push(#{ id: "newer", x: 0.77, y: 1.45, w: 0.2, h: 0.11, label: "Newer postcard" }); }
            if n > 0 && t.cards[this.card].ask >= 0 && t.cards[this.card].picked < 0 && !is_home(t) {
                let c = content("choices")[t.cards[this.card].ask];
                all.push(#{ id: "say 0", x: 0.06, y: 1.27, w: 0.4, h: 0.15, label: c.stay });
                all.push(#{ id: "say 1", x: 0.48, y: 1.27, w: 0.46, h: 0.15, label: c.other + ": " + effect_of(c) });
            }
        }
        "home" => all.push(#{ id: "next", x: 0.2, y: 1.43, w: 0.6, h: 0.13, label: if this.at < this.unpack.len() - 1 { "Next" } else { "Back to camp" } }),
        "lands" => { all.push(back_spot()); for l in 0..5 { if this.land_open(l) { all.push(#{ id: "stroll " + l, x: 0.08, y: 0.33 + l * 0.22, w: 0.84, h: 0.19, label: "Walk in " + content("lands")[l].name }); } } }
        "walk" => {
            let w = this.walk;
            if w.end != "" { return card_spots([["done", "Back to Camp"], ["more", "Another Walk"]]); }
            all.push(back_spot());
            if w.asks { all.push(#{ id: "yes", x: 0.5, y: 1.43, w: 0.45, h: 0.13, label: content("snags")[w.stops[w.r][w.c].ask].other + ", for 1 daylight" }); all.push(#{ id: "nope", x: 0.05, y: 1.43, w: 0.42, h: 0.13, label: "Walk on" }); return all; }
            if w.move == () { for road in this.walk_roads() { let p = this.walk_place(w.r + 1, road[0]); all.push(#{ id: "step " + road[0], x: p[0] - 0.085, y: p[1] - 0.07, w: 0.17, h: 0.14, label: stop_label(w, road) }); } }
        }
        "cook" => {
            all.push(back_spot());
            if this.cook == () { let k = 0; for m in ["buns", "cakes", "soup", "cocoa"] { let b = meal_box(k); b.id = "make " + m; b.label = "Cook " + content("meals")[m].name; all.push(b); k += 1; } }
            else if this.cook.done { all.push(#{ id: "served", x: 0.2, y: 1.4, w: 0.6, h: 0.14, label: "Put it in the basket" }); }
            else { all.push(#{ id: "stir", x: 0.12, y: 1.36, w: 0.76, h: 0.18, label: "Stir" }); }
        }
        "gear" => {
            if this.stitch >= 0 { all.push(back_spot()); for i in this.stitch..6 { let at = stitch_at(i); all.push(#{ id: "sew " + i, x: at[0] - 0.06, y: at[1] - 0.06, w: 0.12, h: 0.12, label: "Stitch " + (i + 1) }); } return all; }
            all.push(back_spot());
            let i = 0; for k in gear_order() { let b = gear_box(i); b.id = "kind " + k; b.label = content("gear")[k].name; all.push(b); i += 1; }
            if this.sel != "" {
                if this.gear[this.sel] == () || this.gear[this.sel].n < 3 { all.push(#{ id: "build", x: 0.5, y: 1.43, w: 0.46, h: 0.13, label: "Make " + content("gear")[this.sel].name }); }
                if this.gear[this.sel] != () && this.gear[this.sel].wear > 0 { all.push(#{ id: "mend", x: 0.04, y: 1.43, w: 0.43, h: 0.13, label: "Mend " + content("gear")[this.sel].name }); }
            }
        }
        "shelf" => { all.push(back_spot()); let list = this.shelf_list(); for i in 0..list.len() { if list[i] != () { let b = shelf_box(i); b.id = "find " + i; b.label = list[i][0]; all.push(b); } } if this.keeps.len() > 0 { all.push(#{ id: "page", x: 0.66, y: 0.03, w: 0.31, h: 0.1, label: if this.page == 0 { "From beyond the map" } else { "The first shelf" } }); } }
        _ => { all.push(back_spot()); for i in 0..this.goos.len() { let b = face_box(i); b.id = "who " + this.goos[i].k; b.label = this.goo_label(this.goos[i].k); all.push(b); } }
    }
    all
}
fn stop_label(w, road) {
    let what = if w.r >= 5 { "The flag" } else { let s = w.stops[w.r + 1][road[0]]; switch s.kind { "good" => s.n + " " + content("mats")[s.g], "rest" => "A rest, 2 more daylight", "gift" => "A surprise", "ask" => "Somebody who needs a hand", _ => "A nice view" } };
    what + ", " + road[1] + " daylight"
}
fn goo_label(k) { let a = content("goos")[k]; let g = this.goos[this.place_in(k)]; let s = skills_of(a, g.xp); let line = a.name + if g.out { ", out on a trip" } else { "" } + if this.mode == "plan" && this.picked.contains(k) { ", picked" } else { "" }; for i in 0..4 { if s[i] > 0 { line += ", " + skill_name(i).to_lower() + " " + s[i]; } } line }
// (Larger while there are only a few)
fn goo_box(i, n) { if n <= 4 { #{ x: 0.5 - n * 0.1175 + i * 0.235, y: 0.7, w: 0.225, h: 0.3 } } else { let tall = if n > 8 { 0.121 } else { 0.183 }; #{ x: 0.03 + (i % 4) * 0.2365, y: 0.682 + (i / 4) * (tall + 0.007), w: 0.2305, h: tall } } }
fn face_box(i) { #{ x: 0.04 + (i % 4) * 0.235, y: 0.17 + (i / 4) * 0.235, w: 0.215, h: 0.22 } }
fn thing_box(i, n) { let per = 7; #{ x: 0.03 + (i % per) * 0.135, y: 1.075 + (i / per) * 0.115, w: 0.128, h: 0.108 } }
fn gear_order() { ["rope", "boots", "hooks", "candle", "lantern", "beam", "scarf", "quilt", "stove", "whistle", "drum", "banner"] }
fn gear_box(i) { #{ x: 0.21 + (i % 3) * 0.255, y: 0.29 + (i / 3) * 0.195, w: 0.245, h: 0.185 } }
fn meal_box(i) { #{ x: 0.05 + (i % 2) * 0.46, y: 0.95 + (i / 2) * 0.28, w: 0.44, h: 0.265 } }
fn shelf_box(i) { #{ x: 0.045 + (i % 6) * 0.153, y: 0.175 + (i / 6) * 0.163, w: 0.145, h: 0.15 } }
fn mats_order() { ["twine", "berry", "copper", "honey", "crystal", "glowcap", "wool", "mint"] }
// What there is to pack for this place, the most helpful first: gear nobody else has, then meals
fn things() {
    let all = []; let p = this.here;
    for k in gear_order() { if this.gear[k] != () && p.asks[where_in(gear_order(), k) / 3] > 0 && this.gear[k].n > this.gear[k].out { all.push(["pack", k]); } }
    let i = 0; for m in ["cakes", "soup", "cocoa", "buns"] { if (this.meals[m] ?? 0) > 0 && p.asks[i] > 0 { all.push(["eat", m]); } i += 1; }
    all
}
fn shelf_list() {
    if this.page == 1 { return this.keeps; }
    let all = []; let places = content("places"); let curios = content("curios");
    for i in 0..story_places() { all.push(if this.wins[i] > 0 { places[i].find } else { () }); }
    for i in 0..12 { all.push(if this.curios.contains(i) { curios[i / 3][i % 3] } else { () }); }
    all
}

fn open_map(l) {
    this.mode = "map"; this.land = l; this.deco_of = -1; sound("tap");
    this.places = []; if l == 4 { this.more_places(); }
    let all = if l == 4 { this.beyond } else { content("places") };
    for i in 0..all.len() { let p = all[i]; if p.land != l { continue; } let n = if l == 4 { p.n } else { i }; this.places.push(#{ n: n, x: p.x, y: p.y, name: p.name, mins: p.mins, open: this.is_open(n), won: !this.is_new(n), prop: p.prop, look: look_now(p) }); }
    // Painted trees and hills, wherever no place is
    this.deco = []; let look = l;
    for i in 0..46 {
        let x = 0.05 + luck(i * 3 + l * 50) * 0.9; let y = 0.27 + (i + luck(i * 7 + l)) / 46.0 * 1.04;
        let free = true; for p in this.places { if abs(p.x - x) < 0.135 && y > p.y - 0.09 && y < p.y + 0.17 { free = false; break; } }
        if free { this.deco.push([(luck(i * 11 + 2) * 10.0).to_int(), x, y, 0.06 + luck(i + 60) * 0.035]); }
    }
}
// The land with something new to do
fn next_land() {
    if this.story_done() { return 4; }
    for i in 0..story_places() { if this.wins[i] == 0 && this.is_open(i) && !this.is_busy(i) { return content("places")[i].land; } }
    this.land
}
fn open_team(i) {
    if is_home(this.teams[i]) { this.open_home(i); return; }
    this.open = i; this.mode = "team"; this.card = max(cards_in(this.teams[i]) - 1, 0); this.see_card(); sound("tap");
}
fn see_card() { if cards_in(this.teams[this.open]) > this.card { this.teams[this.open].cards[this.card].read = true; } }

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    let at = id.split(" ");
    switch at[0] {
        "back" => this.go_back(),
        "fin" => { this.fin = false; this.open_map(4); }
        "trip" | "map" => this.open_map(this.next_land()),
        "walk" => { if this.land_open(1) { this.mode = "lands"; sound("tap"); } else { this.begin_walk(0); } }
        "stroll" => this.begin_walk(parse_int(at[1])),
        "team" => this.open_team(parse_int(at[1])),
        "cook" | "gear" | "shelf" | "goos" => { this.mode = at[0]; this.sel = ""; this.page = 0; this.cook = (); this.stitch = -1; sound("tap"); }
        "land" => this.open_map(parse_int(at[1])),
        "place" => this.open_plan(parse_int(at[1])),
        "goo" => this.toggle_goo(at[1]),
        "pack" => this.toggle_gear(at[1]),
        "eat" => this.toggle_meal(at[1]),
        "send" => this.send(),
        "older" => { this.card -= 1; this.see_card(); sound("tap"); }
        "newer" => { this.card += 1; this.see_card(); sound("tap"); }
        "say" => this.answer(parse_int(at[1])),
        "next" => this.next_item(),
        "step" => this.step_to(parse_int(at[1])),
        "yes" => this.answer_walk(true),
        "nope" => this.answer_walk(false),
        "done" => { this.walk = (); this.mode = "camp"; sound("tap"); }
        "more" => this.begin_walk(this.walk.land),
        "make" => this.begin_cook(at[1]),
        "stir" => this.stir(),
        "served" => { this.cook = (); sound("tap"); }
        "kind" => { this.sel = at[1]; sound("tap"); }
        "build" => this.build_gear(this.sel),
        "mend" => { this.stitch = 0; sound("tap"); }
        "sew" => this.sew(parse_int(at[1])),
        "find" => { this.sel = at[1]; sound("tap"); }
        "page" => { this.page = 1 - this.page; this.sel = ""; sound("tap"); }
        "who" => { this.sel = at[1]; sound("tap"); }
        _ => return false
    }
    "keep"
}
fn go_back() {
    sound("tap");
    switch this.mode {
        "plan" => this.open_map(this.here.land),
        "gear" => if this.stitch >= 0 { this.stitch = -1; } else { this.mode = "camp"; },
        "cook" => { // (What's in the pot is served as it is)
            if this.cook != () && !this.cook.done { this.meals[this.cook.kind] = (this.meals[this.cook.kind] ?? 0) + max(this.cook.hits, 1); }
            this.cook = (); this.mode = "camp";
        }
        "walk" => { if this.walk.end == "" { this.end_walk(false); } else { this.walk = (); this.mode = "camp"; } }
        "home" => this.next_item(),
        _ => this.mode = "camp"
    }
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.fin { if key == "Backspace" || key == "Escape" { this.fin = false; return true; } return false; }
    if key == "Backspace" || key == "Escape" { if this.mode == "camp" { return false; } this.go_back(); return true; }
    if this.mode != "camp" { return false; }
    let id = switch key.to_lower() { "m" => "map", "w" => "walk", "c" => "cook", "g" => "gear", "f" => "shelf", "t" => "goos", _ => return false };
    this.on_spot(id);
    true
}

/* ---- The demo ---- */

// An evening at a camp that knows the whole map and draws its own beyond it, so no part of the story is given away: one team
// is just home, and another has written
fn watch_start() {
    this.hush(); this.told = ["start"];
    for i in 0..story_places() { this.wins[i] = 1; }
    let all = shuffled(content("goos").keys());
    for k in all { this.join(k); }
    for i in 0..this.goos.len() { this.goos[i].xp = 24 + random(20); this.goos[i].trips = 5 + random(12); }
    for i in 0..14 { let a = all[random(all.len())]; let b = all[random(all.len())]; if a != b { this.bonds[pair_name(a, b)] = 3 + random(9); } }
    for k in shuffled(gear_order()).extract(0, 10) { this.gear[k] = #{ n: 1, out: 0, wear: random(3) }; }
    this.gear.rope = #{ n: 1, out: 0, wear: 3 };
    for m in mats_order() { this.mats[m] = 5 + random(9); }
    this.meals = #{ buns: 1, cakes: 1, soup: 1, cocoa: 1 }; this.curios = shuffled([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]).extract(0, 6);
    this.made = 31 + random(12); this.more_places();
    // (Somebody has been most of the way to each of them already)
    for i in 0..this.beyond.len() { this.beyond[i].knew = 1 + random(4); }
    for i in 0..2 {
        this.here = this.place_of(this.beyond[i].n); this.picked = all.extract(i * 3, 3); this.packed = []; this.meal = "";
        this.send(); this.teams[i].sure = max(this.teams[i].sure, 8);
        this.teams[i].roll = if i == 0 { 0 } else { random(10) };
    }
    this.teams[0].gone = this.teams[0].long - 1.5;
    let last = this.teams[1].cards.len() - 1; this.teams[1].gone = this.teams[1].cards[last].at + 1.0;
    for i in 0..last { this.teams[1].cards[i].read = true; }
    if this.teams[1].cards[last].ask < 0 { let c = random(content("choices").len()); this.teams[1].cards[last].ask = c; this.teams[1].cards[last].says = content("choices")[c].says; }
    this.picked = []; this.note = ""; this.mode = "camp";
    // (What the evening brings, in some order)
    this.evening = ["home", "post", "trip"] + shuffled(["walk", "cook", "gear"]); this.table = []; this.chosen = ""; this.pages = 0;
}
fn watched_tap(id, aim) { #{ act: ["spot", id], aim: aim, rest: 0.5 } }
fn next_press() {
    switch this.mode {
        "camp" => {
            if this.evening.len() == 0 { return "next"; }
            let what = this.evening[0];
            if what == "home" { if !is_home(this.teams[0]) { return (); } this.evening.remove(0); return watched_tap("team 0", 1.4); }
            this.evening.remove(0); this.chosen = "";
            return watched_tap(switch what { "post" => "team 0", _ => what }, 1.2);
        }
        "home" => return watched_tap("next", 2.4),
        "team" => {
            for s in this.spots() { if s.id == "say 1" { return watched_tap("say " + this.better_answer(), 3.4); } }
            this.pages += 1;
            return if this.pages == 1 { ["wait", 1.6] } else { watched_tap("back", 0.6) };
        }
        "map" => {
            if this.chosen == "sent" { return watched_tap("back", 0.8); }
            let best = (); let least = 99;
            for p in this.beyond { if this.is_busy(p.n) { continue; } let n = 0; for a in p.asks { n += a; } if n < least { least = n; best = p; } }
            if best == () { return watched_tap("back", 0.8); }
            this.picked = [];
            return watched_tap("place " + best.n, 1.6);
        }
        "plan" => return this.next_pick(),
        "lands" => return watched_tap("stroll " + random(5), 1.2),
        "walk" => return this.next_step(),
        "cook" => {
            if this.cook == () {
                if this.chosen == "cooked" { return watched_tap("back", 0.8); }
                let best = "buns"; let most = -99; for m in ["buns", "cakes", "soup", "cocoa"] { let v = (this.mats[content("meals")[m].cost] ?? 0) - (this.meals[m] ?? 0) * 6; if v > most { most = v; best = m; } }
                this.chosen = "cooked"; return watched_tap("make " + best, 1.4);
            }
            if this.cook.done { return watched_tap("served", 1.6); }
            // The spoon is stirred as it comes over the green
            if this.cook.t < 0.5 { return (); }
            let then = this.cook; let now = this.cook; now.t += 0.3; this.cook = now; let at = this.needle_at(); this.cook = then;
            return if abs(at - then.zone) < 0.075 { #{ act: ["spot", "stir"], aim: 0.25, rest: 0.1 } } else { () };
        }
        "gear" => {
            if this.stitch >= 0 { return #{ act: ["spot", "sew " + this.stitch], aim: 0.25, rest: 0.15 }; }
            if this.chosen == "made" { return watched_tap("back", 1.2); }
            if this.chosen == "" { for k in gear_order() { if this.gear[k] != () && this.gear[k].wear >= 3 && this.gear[k].out == 0 { this.chosen = "mend"; return watched_tap("kind " + k, 1.0); } } this.chosen = "mended"; }
            if this.chosen == "mend" { this.chosen = "mended"; return watched_tap("mend", 1.2); }
            if this.chosen == "mended" { for k in gear_order() { if this.gear[k] == () && this.can_pay(this.cost_of(k)) { this.chosen = "make"; return watched_tap("kind " + k, 1.2); } } this.chosen = "made"; return ["wait", 0.6]; }
            this.chosen = "made"; return watched_tap("build", 1.4);
        }
    }
    "next"
}
// What makes it surer that they get there, and otherwise what brings home more
fn better_answer() {
    let t = this.teams[this.open]; let c = content("choices")[t.cards[this.card].ask];
    let v = min(t.sure + (c.sure ?? 0), 10) - t.sure + (c.extra ?? 0) * 0.5 + (c.mats ?? 0) * 0.5 + (c.quick ?? 0.0);
    if v > 0.0 { 1 } else { 0 }
}
fn how_good(who, packed, meal) { let f = this.forecast(this.here, who, packed, meal); f.sure * 10.0 - f.left * 4.0 + f.extra * 0.5 }
// One goo after another, then a thing at a time, each the one that helps the forecast the most
fn next_pick() {
    let now = this.how_good(this.picked, this.packed, this.meal);
    if this.picked.len() < 3 && (this.fc.sure < 10 || this.picked.len() < 2) {
        let best = ""; let most = if this.picked.len() < 2 { -9999.0 } else { now + 0.6 };
        for g in this.goos { if g.out || this.picked.contains(g.k) { continue; } let v = this.how_good(this.picked + [g.k], this.packed, this.meal); if v > most { most = v; best = g.k; } }
        if best != "" { return watched_tap("goo " + best, 1.1); }
    }
    if this.fc.sure < 10 {
        let best = (); let most = now + 0.6;
        for t in this.things() {
            let v = if t[0] == "eat" { if this.meal != "" { continue; } this.how_good(this.picked, this.packed, t[1]) } else { if this.packed.contains(t[1]) || this.packed.len() >= this.pack_room() { continue; } this.how_good(this.picked, this.packed + [t[1]], this.meal) };
            if v > most { most = v; best = t; }
        }
        if best != () { return watched_tap(best[0] + " " + best[1], 1.0); }
    }
    this.chosen = "sent";
    if this.why_not() != "" { return watched_tap("back", 0.8); }
    watched_tap("send", 1.8)
}
// The way that brings home the most, while the daylight lasts
fn next_step() {
    let w = this.walk;
    if w.end != "" { return watched_tap("done", 3.0); }
    if w.move != () { return (); }
    if this.table.len() == 0 || w.r < 0 { this.table = walk_table(w); }
    let roads = this.walk_roads();
    if w.asks {
        let most = [-99, -99];
        for deal in 0..2 { for road in roads { let left = w.light - deal - road[1]; if left >= 0 { most[deal] = max(most[deal], deal * 4 + if w.r == 5 { 0 } else { this.table[w.r + 1][road[0]][left] }); } } }
        return watched_tap(if most[1] > most[0] { "yes" } else { "nope" }, 2.4);
    }
    let best = -1; let most = -999;
    for road in roads { let left = w.light - road[1]; if left < 0 { continue; } let v = if w.r == 5 { 0 } else { this.table[w.r + 1][road[0]][left] }; if v > most { most = v; best = road[0]; } }
    if best < 0 { return (); }
    watched_tap("step " + best, 1.1)
}

/* ---- Words ---- */

fn span(seconds) {
    let s = max(seconds, 0.0).ceiling().to_int();
    if s < 60 { return s + " s"; }
    let m = (s + 59) / 60;
    if m < 60 { return m + " min"; }
    if m % 60 == 0 { (m / 60) + " h" } else { (m / 60) + " h " + (m % 60) + " min" }
}
// Nobody knows yet that a team will be home early, so this says when they planned to be
fn home_guess(t) { t.long - t.gone }

/* ---- Small helpers for solid things ---- */

fn bl(x, y, z, w, h, d, c) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, round: 0.05, color: c }); }
fn lamp3(x, y, z, s) { put_lamp(x, y, z, s, "glowy"); put_can(x, y + s * 0.62, z, s * 0.7, s * 0.22, "iron", 0.4); put_can(x, y - s * 0.6, z, s * 0.66, s * 0.16, "iron"); }
fn tree(x, z, w, h, n) { solid_tree(#{ x: x, y: 0, z: z, w: w, h: h, color: if n % 2 == 0 { "leaves" } else { "leaves2" }, trunk: "trunk", seed: n }); }
fn dusk_tree(x, z, w, h, n) { solid_tree(#{ x: x, y: 0, z: z, w: w, h: h, color: if n % 2 == 0 { "campleaf" } else { mix("campleaf", "night2", 0.22) }, trunk: mix("trunk", "night1", 0.45), seed: n }); }
fn pine(x, z, w, h, n) { solid_tree(#{ x: x, y: 0, z: z, w: w, h: h, color: mix("leaves2", "snow", 0.45), trunk: "trunk", seed: n, kind: "pine" }); }

/* ---- The camp ---- */

fn tent_at(i) { [[-1.75, -3.7, 14], [1.0, -4.5, -6], [-3.9, -1.9, 38]][i] }
fn tent_model(i) {
    let name = "tent " + i; let c = ["canvas0", "canvas1", "canvas2"][i];
    if !model(name) { return name; }
    for side in [-1, 1] { solid_block(#{ x: side * 0.56, y: 0.78, z: 0, w: 0.09, h: 1.95, d: 2.1, roll: side * -35.0, round: 0.04, color: c }); solid_block(#{ x: side * 0.565, y: 0.785, z: 0.72, w: 0.1, h: 1.95, d: 0.2, roll: side * -35.0, round: 0.04, color: mix(c, "light", 0.5) }); }
    for k in 0..6 { bl(0, 0.13 + k * 0.24, -0.95, 1.9 - k * 0.34, 0.25, 0.06, mix(c, "dark", 0.25)); }
    for k in 0..6 { bl(0, 0.13 + k * 0.24, 0.35, 1.9 - k * 0.34, 0.25, 0.04, "dark"); }
    solid_ball(#{ x: 0, y: 0.4, z: 0.42, w: 0.6, h: 0.75, d: 0.1, color: "glowy", look: "glow" });
    for z in [-1.0, 1.0] { put_wood(0, 0.85, z, 0.08, 1.75, 0.08, "wood"); }
    put_wood(0, 1.6, 0, 0.09, 0.09, 2.3, "wood");
    for side in [-1, 1] { for z in [-0.9, 0.9] { solid_block(#{ x: side * 1.3, y: 0.08, z: z, w: 0.07, h: 0.3, d: 0.07, roll: side * -25.0, color: "wood2" }); } }
    bl(0.0, 1.86, 1.0, 0.03, 0.3, 0.03, "iron"); solid_block(#{ x: 0.19, y: 1.92, z: 1.0, w: 0.36, h: 0.2, d: 0.03, round: 0.02, color: "gold" });
    end_model(); name
}
fn camp_ground() {
    if model("camp ground") {
        solid_block(#{ x: 0, y: -0.5, z: 0, w: 46, h: 1.0, d: 46, color: "campgrass", look: "grass" });
        solid_can(#{ x: 0, y: 0.005, z: 0.1, w: 4.9, h: 0.06, round: 0.02, color: mix("path", "night2", 0.25) });
        for k in 0..9 { let a = k * 0.7; solid_can(#{ x: sin(a) * 0.72, y: 0.12, z: cos(a) * 0.72, w: 0.4, h: 0.3, round: 0.12, color: "rock" }); }
        for k in 0..13 { let t = k / 12.0; solid_can(#{ x: 0.2 + sin(k * 0.9) * 0.35 + t * 1.2, y: 0.02, z: 2.6 + k * 0.62, w: 0.85 + luck(k) * 0.3, h: 0.07, round: 0.03, color: mix("path", "night2", 0.32) }); }
        for s in [[-1.75, 0.95, 62], [1.75, 0.95, -62], [-1.3, -1.35, -40], [1.3, -1.35, 40]] { solid_can(#{ x: s[0], y: 0.2, z: s[1], w: 0.42, h: 1.25, tilt: 90, turn: s[2], round: 0.06, color: "wood", look: "wood" }); }
        // The woods all around
        for k in 0..15 { let a = -1.75 + k * 0.25; let far = 8.2 + (k % 3) * 1.5; dusk_tree(sin(a) * far * 0.86, -cos(a) * far + 0.6, 2.7 + luck(k) * 0.9, 3.9 + luck(k + 9) * 1.6, k + 1); }
        for k in 0..8 { let side = if k % 2 == 0 { -1.0 } else { 1.0 }; dusk_tree(side * (5.6 + luck(k + 20) * 1.8), -3.4 + (k / 2) * 2.7, 2.4, 3.6 + luck(k + 3), k + 30); }
        for k in 0..16 { let a = k * 0.83 + 0.3; let far = 3.9 + luck(k + 40) * 1.6; let x = sin(a) * far; let z = cos(a) * far * 0.9; if abs(x) < 3.5 && abs(z) < 3.4 { continue; } put_can(x, 0.12, z, 0.07, 0.28, "leaves"); put_egg(x, 0.32, z, 0.26, 0.2, ["rose", "gold", "violet", "sky"][k % 4]); }
        end_model();
    }
    solid_model("camp ground", #{ x: 0, y: 0, z: 0 });
}
// The camp's own things: a map on a table, a bench for gear, a shelf, and lamps on a string
fn camp_things(found) {
    if model("camp things", found) {
        // The map table
        let x = -2.75; let z = 1.9;
        put_wood(x, 0.62, z, 1.75, 0.1, 1.25, "wood");
        for a in [-0.72, 0.72] { for b in [-0.48, 0.48] { put_wood(x + a, 0.3, z + b, 0.12, 0.6, 0.12, "wood2"); } }
        bl(x, 0.69, z, 1.45, 0.035, 0.98, "#cfeee6");
        solid_can(#{ x: x - 0.32, y: 0.71, z: z - 0.12, w: 0.62, h: 0.03, color: "mint" }); solid_can(#{ x: x - 0.02, y: 0.712, z: z + 0.2, w: 0.5, h: 0.03, color: "leaves" }); solid_can(#{ x: x + 0.35, y: 0.71, z: z - 0.1, w: 0.52, h: 0.03, color: "rose" }); solid_can(#{ x: x + 0.12, y: 0.712, z: z - 0.3, w: 0.3, h: 0.03, color: "sky" });
        for k in 0..5 { solid_can(#{ x: x - 0.45 + k * 0.2, y: 0.735, z: z + 0.16 - sin(k * 0.9) * 0.22, w: 0.06, h: 0.03, color: "red" }); }
        for k in [-0.72, 0.72] { solid_can(#{ x: x + k, y: 0.74, z: z, w: 0.12, h: 1.05, tilt: 90, round: 0.04, color: "gold" }); }
        put_can(x + 0.52, 0.76, z + 0.28, 0.24, 0.1, "copper"); put_can(x + 0.52, 0.82, z + 0.28, 0.19, 0.03, "light"); lamp3(x - 0.6, 0.86, z - 0.42, 0.24);
        // The bench
        let x = 2.75;
        put_wood(x, 0.62, z, 1.7, 0.14, 0.9, "wood2"); for a in [-0.7, 0.7] { put_wood(x + a, 0.3, z, 0.14, 0.6, 0.75, "wood"); }
        put_wood(x, 1.15, z - 0.45, 1.7, 1.0, 0.08, "wood");
        solid_can(#{ x: x - 0.5, y: 1.2, z: z - 0.36, w: 0.5, h: 0.12, tilt: 90, round: 0.05, color: "orange" }); solid_can(#{ x: x - 0.5, y: 1.2, z: z - 0.33, w: 0.24, h: 0.13, tilt: 90, color: "wood" });
        bl(x + 0.1, 1.2, z - 0.36, 0.08, 0.6, 0.08, "wood2"); bl(x + 0.1, 1.45, z - 0.34, 0.34, 0.16, 0.14, "metal"); lamp3(x + 0.55, 1.3, z - 0.32, 0.26);
        for k in [0.0, 0.32] { bl(x - 0.5 + k, 0.84, z + 0.08, 0.2, 0.3, 0.22, "red"); bl(x - 0.5 + k, 0.76, z + 0.2, 0.2, 0.14, 0.34, "red"); }
        put_can(x + 0.42, 0.78, z + 0.12, 0.3, 0.18, "canvas1"); put_can(x + 0.42, 0.9, z + 0.12, 0.34, 0.06, "gold");
        // The shelf, fuller with every find
        let x = 2.7; let z = -1.9;
        for a in [-0.85, 0.85] { put_wood(x + a, 0.95, z, 0.1, 1.9, 0.5, "canvas2"); }
        for k in 0..4 { put_wood(x, 0.12 + k * 0.58, z, 1.75, 0.08, 0.5, "canvas2"); }
        put_wood(x, 0.95, z - 0.24, 1.75, 1.9, 0.05, "night2"); solid_ball(#{ x: x, y: 2.0, z: z, w: 1.2, h: 0.5, d: 0.3, color: "canvas2" }); put_lamp(x, 2.05, z + 0.16, 0.2, "gold");
        for k in 0..min(found, 15) { let px = x - 0.65 + (k % 5) * 0.325; let py = 0.27 + (k / 5) * 0.58; let c = ["gold", "red", "sky", "mint", "orange", "rose", "violet", "copper"][k * 3 % 8]; switch k % 4 { 0 => put_egg(px, py + 0.03, z + 0.08, 0.24, 0.26, c), 1 => bl(px, py + 0.04, z + 0.08, 0.2, 0.3, 0.16, c), 2 => put_can(px, py + 0.02, z + 0.08, 0.2, 0.26, c, 0.6), _ => solid_star(#{ x: px, y: py + 0.04, z: z + 0.1, w: 0.3, h: 0.3, d: 0.1, color: c }) } }
        // A flower bed, crates, and poles with lamps on a string
        for p in [[-3.75, 0.2], [3.75, 0.2], [-3.4, 4.0], [3.4, 4.0], [0.0, -4.9]] { put_wood(p[0], 1.35, p[1], 0.12, 2.7, 0.12, "wood"); }
        for w in [[-3.75, 0.2, 0.0, -4.9], [0.0, -4.9, 3.75, 0.2], [-3.75, 0.2, -3.4, 4.0], [3.75, 0.2, 3.4, 4.0]] {
            for k in 0..9 { let t = k / 8.0; let drop = 2.72 - sin(t * 3.14159) * 0.55; let px = w[0] + (w[2] - w[0]) * t; let pz = w[1] + (w[3] - w[1]) * t; if k > 0 && k < 8 { put_lamp(px, drop - 0.12, pz, 0.17, ["glowy", "#ffb0c8", "#a8ecff"][k % 3]); } put_egg(px, drop, pz, 0.05, 0.05, "iron"); }
        }
        for c in [[-1.55, 3.35, 0.55, 12], [-1.0, 3.55, 0.42, -20]] { solid_block(#{ x: c[0], y: c[2] / 2.0, z: c[1], w: c[2], h: c[2], d: c[2], turn: c[3], round: 0.03, color: "wood", look: "wood" }); }
        put_egg(-1.0, 0.52, 3.55, 0.24, 0.22, "red"); put_egg(-1.12, 0.5, 3.45, 0.2, 0.2, "orange");
        // The pot hangs over the fire
        for a in [[-0.75, 0.35, -28, 18], [0.75, 0.35, 28, 18], [0.0, -0.85, 0, -32]] { solid_can(#{ x: a[0] * 0.6, y: 0.95, z: a[1] * 0.6, w: 0.08, h: 2.1, roll: a[2] * -0.9, tilt: a[3] * -0.6, color: "iron" }); }
        put_egg(0, 1.0, 0, 0.92, 0.72, "iron"); put_can(0, 1.28, 0, 0.86, 0.1, "iron"); put_can(0, 1.33, 0, 0.72, 0.05, "orange");
        end_model();
    }
    solid_model("camp things", #{ x: 0, y: 0, z: 0 });
}
fn draw_fire(x, z, s) {
    for k in 0..3 { solid_can(#{ x: x, y: 0.12, z: z, w: 0.17 * s, h: 1.0 * s, tilt: 90, turn: k * 60, color: "wood2", look: "wood" }); }
    for k in 0..5 {
        let a = k * 1.26; let up = (this.time * (1.1 + k * 0.13) + k * 0.37) % 1.0; let w = (0.42 - up * 0.32) * s;
        solid_ball(#{ x: x + sin(a) * 0.2 * s + wave(5.0, k) * 0.05, y: 0.22 + up * 0.62 * s, z: z + cos(a) * 0.2 * s, w: w, h: w * 1.5, d: w, color: ["fire1", "fire2", "fire3"][k % 3], look: "glow" });
    }
    solid_can(#{ x: x, y: 0.05, z: z, w: (3.3 + wave(4.0, 1) * 0.12) * s, h: 0.03, color: fade("fire2", 0.16) }); solid_can(#{ x: x, y: 0.06, z: z, w: (2.1 + wave(5.0, 2) * 0.12) * s, h: 0.03, color: fade("fire1", 0.2) });
}
fn dusk_sky() { sky("night1", "dusk"); haze(mix("night2", "dusk", 0.3), 17, 40); }
fn seat(i) { [[-1.55, 1.05], [1.55, 1.05], [-1.15, -1.1], [1.15, -1.1], [-2.15, 0.15], [2.15, 0.15], [-1.0, 1.95], [1.1, 1.95], [0.0, -1.6], [-2.05, -0.95], [2.0, -0.85], [-2.95, 0.3]][i] }
fn person(k, x, y, z, size, turn, mood, about) { solid_goo(#{ name: "p " + k, x: x, y: y, z: z, size: size, turn: turn, color: about.color, mood: mood, eyes: about.eyes, wears: about.wears }); }

fn draw_camp_scene() {
    camp_view(); dusk_sky();
    camp_ground();
    camp_things(this.won() + this.curios.len());
    for i in 0..this.tents() { let at = tent_at(i); solid_model(tent_model(i), #{ x: at[0], y: 0, z: at[1], turn: at[2], size: 1.12 }); }
    this.draw_fire(0.0, 0.0, 1.0);
    for k in 0..7 { let t = (this.time * 0.09 + luck(k)) % 1.0; put_lamp(-3.2 + luck(k + 5) * 6.4 + wave(0.6, k) * 0.5, 0.8 + luck(k + 8) * 1.4 + wave(0.9, k * 2) * 0.25, -2.6 + luck(k + 2) * 6.0, 0.05 + abs(sin(t * 6.283)) * 0.05, "#e8ff9a"); }
}
fn draw_camp() {
    this.draw_camp_scene();
    let goos = content("goos"); let i = 0; let hour = this.time * 0.05;
    for g in this.goos {
        if g.out { continue; }
        let s = seat(i); let a = goos[g.k]; let mind = ((hour + i * 1.7).to_int() + i) % 7;
        let hop = if mind == 3 { abs(wave(4.0, i)) * 0.22 } else { 0.0 };
        person(g.k, s[0], 0.06 + hop, s[1], if g.k == "marrow" { 0.98 } else { 0.8 }, atan(0.0 - s[0], 0.0 - s[1] + 5.0) * 57.3, if mind == 3 { "joy" } else if mind == 5 { "sleepy" } else { "happy" }, a);
        i += 1;
    }
    solid_goo(#{ name: "you", x: 0.1, y: 0.06, z: 2.85, size: 0.95, turn: -6, color: "hero", mood: "happy", wears: ["backpack"] });
    // A team that's home waits by the path with its bags
    let w = 0;
    for t in this.teams { if is_home(t) { let k = 0; for who in t.who { person(who, -0.55 + k * 0.62 + w * 0.3, 0.06 + abs(wave(4.5, k)) * 0.15, 3.65 + w * 0.6, 0.72, 0, "joy", goos[who]); k += 1; } w += 1; } }
}

/* ---- The lands, for postcards and plans ---- */

// The camera for a picture whose skyline and ground are at these heights of the view
fn scene_view(skyline, feet, far) {
    let a = (0.8 - skyline) * 0.728; let b = (0.8 - feet) * 0.728;
    let up = far * (a - b) / (1.0 + a * b);
    camera(0, up, far, 0, up - far * a, 0, 40);
}
fn land_model(l) {
    let name = "land " + l;
    if !model(name) { return name; }
    switch l {
        0 => {
            solid_block(#{ x: 0, y: -0.5, z: -8, w: 60, h: 1.0, d: 40, color: "grass2", look: "grass" });
            for k in 0..17 { let x = -10.5 + k * 1.35; tree(x, -9.0 - (k % 3) * 1.8, 3.2, 4.6 + luck(k) * 2.0, k + 50); }
            for k in 0..6 { let side = if k % 2 == 0 { -1.0 } else { 1.0 }; tree(side * (3.7 + luck(k + 3) * 0.9), -1.6 - (k / 2) * 2.4, 2.1, 3.2 + luck(k + 6), k + 70); }
            for k in 0..14 { let x = -4.0 + luck(k + 12) * 8.0; let z = -4.5 + luck(k + 31) * 6.5; if abs(x) < 1.7 { continue; } put_can(x, 0.16, z, 0.09, 0.34, "cream"); solid_ball(#{ x: x, y: 0.36, z: z, w: 0.4, h: 0.28, d: 0.4, color: ["red", "orange", "violet"][k % 3] }); }
        }
        1 => {
            solid_block(#{ x: 0, y: -0.5, z: -8, w: 60, h: 1.0, d: 40, color: "#c9a06c", look: "grass" });
            for s in [[-3.9, -3.2, 1.7, 4.4], [3.9, -2.6, 1.6, 3.4], [-5.8, -7.5, 2.4, 7.0], [5.4, -7.0, 2.3, 6.2], [-2.4, -9.5, 2.0, 5.0], [2.0, -11.0, 2.6, 7.4], [8.8, -10.0, 3.0, 9.0], [-9.4, -11.0, 3.0, 8.4]] {
                let n = 4; for k in 0..n { let w = s[2] * (1.12 - k * 0.09) * (1.0 + luck(k * 3 + s[3].to_int()) * 0.2); put_rock(s[0] + (luck(k + s[3].to_int()) - 0.5) * 0.25, s[3] / n * (k + 0.5), s[1], w, s[3] / n + 0.06, w, if k % 2 == 0 { "rock2" } else { mix("rock2", "cream", 0.22) }, k * 25); }
                solid_can(#{ x: s[0], y: s[3] + 0.06, z: s[1], w: s[2] * 1.05, h: 0.22, round: 0.1, color: "grass2" }); put_egg(s[0] + 0.2, s[3] + 0.3, s[1], s[2] * 0.4, 0.5, "leaves");
            }
            for k in 0..10 { let x = -4.2 + luck(k + 12) * 8.4; if abs(x) < 1.7 { continue; } put_rock(x, 0.12, -3.4 + luck(k + 31) * 5.4, 0.4 + luck(k) * 0.3, 0.3, 0.4, "rock2", k * 40); }
        }
        2 => {
            solid_block(#{ x: 0, y: -0.5, z: -8, w: 60, h: 1.0, d: 40, color: "#453a78", look: "rock" });
            for k in 0..13 { let x = -9.0 + k * 1.5; put_rock(x, 3.4, -10.0 - (k % 2) * 1.2, 2.0, 7.4 + luck(k) * 2.0, 1.6, if k % 2 == 0 { "rock3" } else { "#4c3f80" }, k * 17); }
            for k in 0..12 { let x = -5.4 + k * 0.98; let long = 1.0 + luck(k + 4) * 1.9; solid_can(#{ x: x, y: 5.4 - long / 2.0, z: -4.0 - (k % 3) * 1.4, w: 0.65, h: long, top: 1.0, roll: 180, color: "rock3" }); }
            for s in [[-3.4, -2.2, 1.2], [3.5, -2.8, 1.5], [-4.6, -5.0, 1.9], [4.7, -5.6, 1.7], [-2.9, -6.8, 1.3], [2.7, -7.2, 1.2]] { put_can(s[0], s[2] * 0.45, s[1], s[2] * 0.3, s[2] * 0.95, "#b8f5e4", 0.8); solid_ball(#{ x: s[0], y: s[2] * 1.0, z: s[1], w: s[2] * 1.15, h: s[2] * 0.7, d: s[2] * 1.15, color: "glowcap", look: "glow" }); }
            for k in 0..9 { let x = -4.6 + luck(k + 2) * 9.2; if abs(x) < 1.8 { continue; } let z = -5.0 + luck(k + 14) * 6.4; for j in 0..3 { solid_block(#{ x: x + (j - 1) * 0.2, y: 0.3 + (j % 2) * 0.12, z: z, w: 0.2, h: 0.9 - abs(j - 1) * 0.25, d: 0.2, turn: 45, roll: (1 - j) * 18, color: ["violet", "rose", "sky"][k % 3], look: "glow" }); } }
        }
        _ => {
            solid_block(#{ x: 0, y: -0.5, z: -8, w: 60, h: 1.0, d: 40, color: "snow" });
            for k in 0..9 { let x = -10.0 + k * 2.5; solid_ball(#{ x: x, y: 0.2, z: -12.0 - (k % 2) * 2.0, w: 5.5, h: 5.0 + luck(k) * 3.4, d: 4.0, color: mix("snow", "ice", 0.25 + (k % 2) * 0.2) }); }
            for k in 0..10 { let side = if k % 2 == 0 { -1.0 } else { 1.0 }; pine(side * (3.1 + luck(k + 3) * 2.9), -1.5 - (k / 2) * 1.7, 1.7, 3.0 + luck(k + 6) * 1.3, k + 90); }
            for k in 0..9 { let x = -4.4 + luck(k + 12) * 8.8; if abs(x) < 1.6 { continue; } solid_ball(#{ x: x, y: 0.0, z: -3.4 + luck(k + 31) * 5.4, w: 1.1 + luck(k), h: 0.5, d: 0.9, color: "light" }); }
            for k in 0..5 { solid_block(#{ x: [-3.7, 3.4, -2.6, 4.4, 2.5][k], y: 0.4, z: [-0.6, -0.9, -5.0, -4.2, -6.0][k], w: 0.5, h: 1.0 + luck(k) * 0.5, d: 0.5, turn: k * 31, roll: 12, round: 0.06, color: "ice" }); }
        }
    }
    end_model(); name
}
fn land_sky(l, far) {
    if far { let c = [["#3c2a78", "#ff9fc0"], ["#2c3f8c", "#ffd08a"], ["#120c33", "#4b2f8a"], ["#1c2560", "#7de0d0"]][l]; sky(c[0], c[1]); haze(c[1], 14, 34); return; }
    let c = [["#58b8f0", "#dff6d8"], ["#6a9cf0", "#ffd9b0"], ["#181040", "#3f2f80"], ["#7fb8f0", "#f0f6ff"]][l]; sky(c[0], c[1]); haze(c[1], 15, 36);
}
// What a place is known for, standing at 0, about 3 high
fn prop_model(kind) {
    let name = "prop " + kind;
    if !model(name) { return name; }
    switch kind {
        "gate" => { for s in [-1.25, 1.25] { put_rock(s, 1.3, 0, 0.7, 2.6, 0.7, "rock", 0); lamp3(s, 2.95, 0, 0.42); } put_wood(0, 2.45, 0, 2.6, 0.26, 0.3, "wood2"); for k in 0..5 { put_wood(-0.8 + k * 0.4, 0.95, 0, 0.26, 1.7, 0.12, "wood"); } for k in [0.5, 1.4] { put_wood(0, k, 0.08, 1.9, 0.16, 0.1, "wood2"); } put_egg(0.6, 0.95, 0.18, 0.18, 0.18, "gold"); for k in 0..7 { put_egg(-1.4 + k * 0.46, 2.65 + sin(k) * 0.12, 0.1, 0.55, 0.42, if k % 3 == 1 { "rose" } else { "leaves" }); } }
        "pond" => { solid_can(#{ x: 0, y: 0.05, z: 0, w: 4.3, h: 0.14, round: 0.06, color: "rock" }); solid_can(#{ x: 0, y: 0.1, z: 0, w: 3.8, h: 0.12, color: "water" }); for k in 0..9 { let a = k * 0.7; put_egg(sin(a) * 2.05, 0.18, cos(a) * 2.05, 0.6, 0.4, "rock"); } for k in 0..3 { solid_can(#{ x: -0.9 + k * 0.9, y: 0.19, z: 0.3 - (k % 2) * 0.9, w: 0.75, h: 0.06, color: "leaves" }); put_egg(-0.9 + k * 0.9, 0.32, 0.3 - (k % 2) * 0.9, 0.3, 0.24, "rose"); } }
        "hut" => { put_can(0, 0.8, 0, 2.2, 1.6, "cream", 0.94); solid_can(#{ x: 0, y: 2.2, z: 0, w: 3.0, h: 1.5, top: 0.08, color: "red" }); solid_ball(#{ x: 0, y: 0.62, z: 1.06, w: 0.72, h: 1.2, d: 0.16, color: "wood2" }); for s in [-0.68, 0.68] { put_lamp(s, 1.05, 0.88, 0.34, "glowy"); } put_can(0.75, 2.4, -0.3, 0.34, 1.2, "rock"); for k in 0..3 { put_egg(0.8 + k * 0.14, 3.2 + k * 0.38, -0.3, 0.4 + k * 0.14, 0.34 + k * 0.1, "light"); } }
        "caps" => { for s in [[0, 0, 2.7], [-1.35, 0.5, 1.5], [1.35, 0.3, 1.8], [0.55, 1.05, 0.95]] { put_can(s[0], s[2] * 0.42, s[1], s[2] * 0.3, s[2] * 0.85, "cream", 0.8); solid_ball(#{ x: s[0], y: s[2] * 0.9, z: s[1], w: s[2] * 0.95, h: s[2] * 0.62, d: s[2] * 0.95, color: if s[2] > 1.6 { "red" } else { "orange" } }); for k in 0..5 { let a = k * 1.25 + 0.4; put_egg(s[0] + sin(a) * s[2] * 0.29, s[2] * 1.09, s[1] + cos(a) * s[2] * 0.29, s[2] * 0.15, s[2] * 0.12, "light"); } } }
        "nest" => { for k in 0..5 { solid_ball(#{ x: 0, y: 0.45 + k * 0.48, z: 0, w: 1.6 + sin(k * 0.78 + 0.3) * 0.9, h: 0.72, d: 1.6 + sin(k * 0.78 + 0.3) * 0.9, color: if k % 2 == 0 { "gold" } else { "orange" } }); } solid_ball(#{ x: 0, y: 0.85, z: 1.12, w: 0.7, h: 0.75, d: 0.25, color: "dark" }); for k in 0..4 { let a = k * 1.7; put_egg(sin(a) * 1.8, 1.3 + k * 0.42, cos(a) * 0.8 + 0.5, 0.26, 0.24, "gold"); put_egg(sin(a) * 1.8, 1.48 + k * 0.42, cos(a) * 0.8 + 0.42, 0.22, 0.12, "light"); } }
        "mill" => { put_can(0, 1.4, 0, 1.9, 2.8, "cream", 0.72); solid_can(#{ x: 0, y: 3.15, z: 0, w: 1.75, h: 0.9, top: 0.1, color: "canvas2" }); solid_ball(#{ x: 0, y: 0.55, z: 0.85, w: 0.6, h: 1.1, d: 0.2, color: "wood2" }); put_lamp(0, 1.75, 0.72, 0.36, "glowy"); for k in 0..4 { solid_block(#{ x: sin(k * 1.571 + 0.5) * 0.95, y: 2.75 + cos(k * 1.571 + 0.5) * 0.95, z: 0.98, w: 0.42, h: 1.6, d: 0.06, roll: (k * 1.571 + 0.5) * -57.3, round: 0.03, color: if k % 2 == 0 { "red" } else { "light" } }); } put_egg(0, 2.75, 1.02, 0.3, 0.3, "gold"); }
        "arch" => { for k in 0..7 { let a = (k - 3) * 0.48; solid_block(#{ x: sin(a) * 1.7, y: cos(a) * 1.9 + 0.55, z: 0, w: 1.0, h: 0.85, d: 0.95, roll: a * -57.3, round: 0.2, color: "rock", look: "rock" }); } for s in [-1.75, 1.75] { put_rock(s, 0.4, 0, 1.0, 1.0, 1.0, "rock", 10); } for k in 0..5 { put_egg(-1.2 + k * 0.6, 2.95 - abs(k - 2) * 0.24, 0.2, 0.5, 0.3, "grass2"); } }
        "camp" => { for k in 0..3 { solid_can(#{ x: 1.3, y: 0.1, z: 0.7, w: 0.16, h: 0.9, tilt: 90, turn: k * 60, color: "wood2", look: "wood" }); } put_egg(1.3, 0.42, 0.7, 0.5, 0.42, "iron"); put_wood(1.3, 1.6, -0.9, 0.12, 3.2, 0.12, "wood"); solid_block(#{ x: 1.85, y: 2.75, z: -0.9, w: 1.1, h: 0.7, d: 0.05, round: 0.03, color: "orange" }); solid_star(#{ x: 1.85, y: 2.75, z: -0.85, w: 0.46, h: 0.46, d: 0.05, color: "light" }); }
        "bridge" => { for s in [-2.2, 2.2] { put_rock(s, 0.8, 0, 1.2, 1.6, 1.4, "rock2", 0); for z in [-0.5, 0.5] { put_wood(s * 0.86, 2.0, z, 0.14, 1.1, 0.14, "wood2"); } } for k in 0..11 { let t = k / 10.0; let x = -1.75 + t * 3.5; let y = 1.6 - sin(t * 3.14159) * 0.55; put_wood(x, y, 0, 0.28, 0.09, 1.1, "wood"); for z in [-0.5, 0.5] { put_egg(x, y + 0.82, z, 0.13, 0.13, "orange"); } } }
        "teapot" => { put_egg(0, 1.35, 0, 2.9, 2.4, "rose"); put_can(0, 2.55, 0, 1.3, 0.2, "light"); put_egg(0, 2.85, 0, 0.42, 0.42, "gold"); solid_can(#{ x: 1.7, y: 1.75, z: 0, w: 0.5, h: 1.5, roll: -42, top: 0.7, color: "rose" }); for k in 0..6 { let a = k * 0.52 - 1.3; put_egg(-1.45 - cos(a) * 0.55, 1.5 + sin(a) * 0.75, 0, 0.3, 0.3, "light"); } for k in 0..5 { put_egg(-0.9 + k * 0.45, 1.35, 1.32 - abs(k - 2) * 0.13, 0.3, 0.3, "light"); } }
        "stairs" => { for k in 0..6 { solid_block(#{ x: -1.5 + k * 0.6, y: 0.25 + k * 0.24, z: 0, w: 0.64, h: 0.5 + k * 0.48, d: 1.5, round: 0.05, color: if k % 2 == 0 { "violet" } else { "sky" } }); } lamp3(1.5, 3.35, 0, 0.44); for s in [-0.6, 0.6] { put_can(-1.8, 0.6, s, 0.16, 1.2, "gold"); put_egg(-1.8, 1.25, s, 0.3, 0.3, "gold"); } }
        "flags" => { for s in [-1.6, 1.6] { put_wood(s, 1.6, 0, 0.16, 3.2, 0.16, "wood"); put_egg(s, 3.25, 0, 0.32, 0.32, "gold"); } for k in 0..9 { let t = k / 8.0; let y = 3.0 - sin(t * 3.14159) * 0.6; solid_block(#{ x: -1.5 + t * 3.0, y: y - 0.22, z: 0, w: 0.3, h: 0.42, d: 0.04, roll: (t - 0.5) * 30, round: 0.02, color: ["red", "gold", "sky", "mint", "violet"][k % 5] }); } solid_ball(#{ x: 0, y: 0.1, z: -0.3, w: 2.6, h: 1.2, d: 1.6, color: "rock", look: "rock" }); solid_block(#{ x: 0.1, y: 1.15, z: 0.1, w: 0.6, h: 0.6, d: 0.06, roll: 45, color: "red" }); }
        "ladder" => { put_rock(0, 1.6, -0.9, 2.6, 3.4, 1.3, "rock2", 0); solid_can(#{ x: 0, y: 3.36, z: -0.9, w: 2.4, h: 0.24, round: 0.1, color: "grass2" }); for s in [-0.4, 0.4] { solid_block(#{ x: s, y: 1.75, z: 0.1, w: 0.12, h: 3.8, d: 0.12, tilt: -10, color: "wood", look: "wood" }); } for k in 0..8 { solid_block(#{ x: 0, y: 0.35 + k * 0.42, z: 0.35 - k * 0.075, w: 0.8, h: 0.1, d: 0.1, color: "wood2" }); } }
        "boat" => { solid_can(#{ x: 0, y: 0.05, z: 0, w: 5.0, h: 0.12, color: "water" }); solid_ball(#{ x: 0, y: 0.5, z: 0, w: 2.9, h: 1.1, d: 1.3, color: "red" }); solid_ball(#{ x: 0, y: 0.78, z: 0, w: 2.5, h: 0.6, d: 1.0, color: "wood2" }); put_wood(0, 1.9, 0, 0.12, 2.4, 0.12, "wood"); for k in 0..5 { bl(0.12 + (1.3 - k * 0.24) / 2.0, 1.25 + k * 0.36, 0, 1.3 - k * 0.24, 0.35, 0.05, if k % 2 == 0 { "light" } else { "sky" }); } lamp3(-1.25, 1.35, 0, 0.32); }
        "door" => { solid_block(#{ x: 0, y: 1.6, z: 0, w: 2.1, h: 3.2, d: 0.4, round: 0.1, color: "violet" }); solid_block(#{ x: 0, y: 1.5, z: 0.12, w: 1.6, h: 2.8, d: 0.35, round: 0.08, color: "mint" }); for y in [0.85, 2.1] { for s in [-0.38, 0.38] { solid_block(#{ x: s, y: y, z: 0.27, w: 0.55, h: 0.95, d: 0.1, round: 0.05, color: mix("mint", "light", 0.3) }); } } put_egg(0.62, 1.45, 0.4, 0.24, 0.24, "gold"); solid_block(#{ x: 0, y: 0.08, z: 0.5, w: 2.6, h: 0.16, d: 1.2, round: 0.05, color: "rock" }); for s in [-1.45, 1.45] { lamp3(s, 2.5, 0.2, 0.44); } }
        "clock" => { solid_block(#{ x: 0, y: 1.6, z: 0, w: 1.7, h: 3.2, d: 1.1, round: 0.08, color: "copper" }); solid_can(#{ x: 0, y: 3.55, z: 0, w: 2.2, h: 0.9, top: 0.05, color: "violet" }); solid_can(#{ x: 0, y: 2.35, z: 0.56, w: 1.35, h: 0.12, tilt: 90, color: "light" }); solid_block(#{ x: 0.0, y: 2.55, z: 0.66, w: 0.09, h: 0.45, d: 0.04, color: "dark" }); solid_block(#{ x: 0.15, y: 2.3, z: 0.66, w: 0.4, h: 0.09, d: 0.04, roll: -20, color: "dark" }); solid_block(#{ x: 0, y: 0.95, z: 0.52, w: 0.9, h: 1.1, d: 0.1, color: "dark" }); solid_can(#{ x: 0.12, y: 0.75, z: 0.6, w: 0.42, h: 0.08, tilt: 90, color: "gold" }); for s in [-1.35, 1.4] { solid_can(#{ x: s, y: 0.5, z: 0.4, w: 1.0, h: 0.2, tilt: 90, color: "gold" }); solid_can(#{ x: s, y: 0.5, z: 0.46, w: 0.4, h: 0.2, tilt: 90, color: "copper" }); } }
        "books" => { put_wood(0, 1.7, -0.3, 3.2, 3.4, 0.6, "wood2"); for r in 0..4 { put_wood(0, 0.12 + r * 0.8, 0.05, 3.2, 0.1, 0.8, "wood"); for k in 0..11 { let h = 0.5 + luck(k + r * 13) * 0.16; solid_block(#{ x: -1.35 + k * 0.27, y: 0.17 + r * 0.8 + h / 2.0, z: 0.12, w: 0.21, h: h, d: 0.45, round: 0.02, color: ["red", "sky", "gold", "mint", "violet", "orange", "rose"][(k * 3 + r) % 7] }); } } lamp3(0, 3.75, 0, 0.44); }
        "wheel" => { put_can(0, 0.15, 0, 3.8, 0.3, "canvas2"); put_can(0, 0.34, 0, 3.4, 0.1, "ice"); put_can(0, 1.6, 0, 0.5, 2.6, "gold"); solid_can(#{ x: 0, y: 3.1, z: 0, w: 4.2, h: 1.2, top: 0.05, color: "red" }); for k in 0..10 { let a = k * 0.628; put_egg(sin(a) * 1.95, 2.55, cos(a) * 1.95, 0.5, 0.42, if k % 2 == 0 { "light" } else { "gold" }); } for k in 0..5 { let a = k * 1.257 + 0.3; let x = sin(a) * 1.25; let z = cos(a) * 1.25; put_can(x, 1.4, z, 0.08, 2.2, "metal"); put_egg(x, 1.1, z, 0.7, 0.55, ["rose", "sky", "mint", "orange", "violet"][k]); put_egg(x + 0.28, 1.45, z, 0.36, 0.36, ["rose", "sky", "mint", "orange", "violet"][k]); } }
        "whale" => { solid_can(#{ x: 0, y: 0.04, z: 0, w: 5.4, h: 0.12, color: "ice" }); solid_ball(#{ x: -0.2, y: 0.65, z: 0, w: 3.7, h: 2.0, d: 2.2, color: "sky" }); solid_ball(#{ x: -0.2, y: 0.3, z: 0.25, w: 3.3, h: 1.2, d: 2.0, color: mix("sky", "light", 0.6) }); solid_can(#{ x: 1.75, y: 1.15, z: 0, w: 0.5, h: 1.3, roll: -50, color: "sky" }); for s in [-1, 1] { solid_ball(#{ x: 2.3, y: 1.75, z: s * 0.36, w: 0.9, h: 0.26, d: 0.6, turn: s * -30, color: "sky" }); } put_egg(-1.25, 0.95, 0.88, 0.26, 0.28, "dark"); put_egg(-1.28, 1.0, 1.0, 0.09, 0.1, "light"); for k in 0..4 { put_egg(-0.6 + (k % 2) * 0.3, 2.0 + k * 0.28, 0, 0.34 - k * 0.03, 0.34, "light"); } }
        _ => { put_can(0, 0.3, 0, 2.6, 0.6, "rock"); put_can(0, 1.9, 0, 0.9, 2.8, "light", 0.75); for k in 0..3 { put_can(0, 1.0 + k * 0.85, 0, 0.92 - k * 0.07, 0.3, "red"); } put_can(0, 3.35, 0, 1.3, 0.16, "iron"); put_lamp(0, 3.8, 0, 0.8, "glowy"); solid_can(#{ x: 0, y: 4.4, z: 0, w: 1.4, h: 0.6, top: 0.05, color: "red" }); solid_ball(#{ x: 0, y: 0.95, z: 0.5, w: 0.5, h: 0.9, d: 0.2, color: "wood2" }); }
    }
    end_model(); name
}
fn draw_land(p, who, walking) {
    let l = look_now(p);
    land_sky(l, p.land == 4);
    solid_model(land_model(l), #{ x: 0, y: 0, z: 0 });
    solid_model(prop_model(p.prop), #{ x: 0.35, y: 0, z: -3.4, turn: -8, size: 0.95 });
    // (Its tent is a model of its own, and one model can't be made inside another)
    if p.prop == "camp" { solid_model(tent_model(0), #{ x: -0.41, y: 0, z: -3.65, turn: 16, size: 1.1 }); }
    let goos = content("goos"); let n = who.len();
    for i in 0..n {
        let x = (i - (n - 1) / 2.0) * 1.35; let step = if walking { abs(wave(5.0, i * 1.3)) * 0.16 } else { 0.0 };
        person(who[i], x, step, 0.6 + (i % 2) * 0.5, if who[i] == "marrow" { 1.25 } else { 1.08 }, if walking { x * -6.0 + wave(1.2, i) * 14.0 } else { x * -6.0 }, if walking && i == 1 { "joy" } else { "happy" }, goos[who[i]]);
    }
    if l == 3 { for k in 0..22 { let t = (this.time * 0.13 + luck(k * 3)) % 1.0; put_egg(-4.0 + luck(k * 5 + 1) * 8.0 + wave(0.7, k) * 0.3, 5.0 - t * 5.2, -2.5 + luck(k + 7) * 4.5, 0.09, 0.09, "light"); } }
    else if l == 2 || p.land == 4 { for k in 0..9 { put_lamp(-3.4 + luck(k + 5) * 6.8 + wave(0.5, k) * 0.4, 0.8 + luck(k + 8) * 2.6 + wave(0.8, k * 2) * 0.3, -2.0 + luck(k + 2) * 3.0, 0.07, "#b8fff0"); } }
    else { for k in 0..4 { let a = this.time * (0.5 + k * 0.07) + k * 2.0; let x = sin(a) * (1.8 + k * 0.5); let y = 2.3 + k * 0.35 + wave(2.0, k) * 0.2; let z = -1.2 - k * 0.4; solid_ball(#{ x: x, y: y, z: z + 0.02, w: 0.05, h: 0.24, d: 0.05, color: "dark" }); for s in [-1, 1] { let turn = s * (30 + wave(14.0, k) * 35); let c = ["gold", "rose", "sky", "light"][k]; solid_ball(#{ x: x + s * 0.1, y: y + 0.06, z: z, w: 0.2, h: 0.2, d: 0.03, turn: turn, color: c }); solid_ball(#{ x: x + s * 0.08, y: y - 0.08, z: z, w: 0.14, h: 0.14, d: 0.03, turn: turn, color: mix(c, "dark", 0.2) }); } } }
}

/* ---- Small pictures, each in a box from its top left ---- */

fn draw_skill(s, x, y, w) {
    switch s {
        0 => { triangle(x + w * 0.3, y + w * 0.06, w * 0.7, w * 0.86, "climbc"); triangle(x, y + w * 0.34, w * 0.6, w * 0.58, mix("climbc", "ink", 0.3)); triangle(x + w * 0.53, y + w * 0.06, w * 0.24, w * 0.28, "light"); }
        1 => { rect(x + w * 0.28, y + w * 0.02, w * 0.44, w * 0.16, w * 0.06, "ink"); rect(x + w * 0.16, y + w * 0.16, w * 0.68, w * 0.62, w * 0.2, "gold"); oval(x + w * 0.34, y + w * 0.28, w * 0.32, w * 0.4, "light"); rect(x + w * 0.2, y + w * 0.78, w * 0.6, w * 0.16, w * 0.06, "ink"); }
        2 => { sign("drop", x + w * 0.1, y, w * 0.8, w, "fire3"); sign("drop", x + w * 0.28, y + w * 0.36, w * 0.44, w * 0.58, "fire1"); }
        _ => { sign("shield", x + w * 0.04, y + w * 0.02, w * 0.92, w * 0.96, "nervec"); sign("star", x + w * 0.26, y + w * 0.22, w * 0.48, w * 0.48, "gold"); }
    }
}
fn draw_mat(m, x, y, s) {
    let o = |a, b, w, h, c| oval(x + a * s, y + b * s, w * s, h * s, c);
    let r = |a, b, w, h, q, c| rect(x + a * s, y + b * s, w * s, h * s, q * s, c);
    switch m {
        "twine" => { ring(x + 0.08 * s, y + 0.1 * s, 0.76 * s, 0.76 * s, 0.17 * s, "#e0a24e"); ring(x + 0.24 * s, y + 0.26 * s, 0.44 * s, 0.44 * s, 0.05 * s, "#9c6428"); tube([[x + 0.7 * s, y + 0.7 * s], [x + 0.93 * s, y + 0.9 * s]], 0.12 * s, "#e0a24e"); }
        "berry" => { o.call(0.06, 0.38, 0.5, 0.52, "red"); o.call(0.44, 0.4, 0.5, 0.52, "#c8386e"); o.call(0.25, 0.12, 0.48, 0.48, "rose"); sign("leaf", x + 0.44 * s, y, 0.36 * s, 0.32 * s, "leaves", 30); }
        "copper" => { r.call(0.06, 0.5, 0.56, 0.34, 0.06, "copper"); r.call(0.4, 0.5, 0.54, 0.34, 0.06, mix("copper", "ink", 0.2)); r.call(0.22, 0.2, 0.56, 0.34, 0.06, mix("copper", "light", 0.25)); }
        "honey" => { r.call(0.16, 0.28, 0.68, 0.64, 0.2, "#ffb52e"); r.call(0.2, 0.08, 0.6, 0.22, 0.07, "wood"); r.call(0.27, 0.48, 0.46, 0.25, 0.06, "light"); }
        "crystal" => { rect(x + 0.36 * s, y + 0.06 * s, 0.28 * s, 0.84 * s, 0.09 * s, "violet"); rect(x + 0.1 * s, y + 0.3 * s, 0.24 * s, 0.58 * s, 0.08 * s, "#c9a6ff", -14); rect(x + 0.66 * s, y + 0.34 * s, 0.24 * s, 0.54 * s, 0.08 * s, "#7a5cf0", 14); }
        "glowcap" => { r.call(0.38, 0.46, 0.24, 0.46, 0.08, "light"); o.call(0.06, 0.08, 0.88, 0.54, "glowcap"); o.call(0.22, 0.2, 0.18, 0.15, "light"); o.call(0.56, 0.18, 0.2, 0.17, "light"); }
        "wool" => { for p in [[0.04, 0.34], [0.46, 0.34], [0.24, 0.12], [0.26, 0.48]] { o.call(p[0], p[1], 0.5, 0.44, "#c9d6ff"); } o.call(0.3, 0.32, 0.42, 0.38, "light"); }
        _ => { sign("leaf", x + 0.04 * s, y + 0.2 * s, 0.6 * s, 0.6 * s, "mint", -30); sign("leaf", x + 0.36 * s, y + 0.06 * s, 0.6 * s, 0.6 * s, "#7be8d0", 25); o.call(0.4, 0.64, 0.2, 0.2, "light"); }
    }
}
fn draw_meal(m, x, y, s) {
    let o = |a, b, w, h, c| oval(x + a * s, y + b * s, w * s, h * s, c);
    switch m {
        "buns" => { o.call(0.04, 0.4, 0.52, 0.46, "#e89a4c"); o.call(0.44, 0.4, 0.52, 0.46, "#e89a4c"); o.call(0.24, 0.14, 0.52, 0.46, "#f2b066"); o.call(0.42, 0.2, 0.16, 0.14, "red"); o.call(0.22, 0.48, 0.14, 0.12, "rose"); o.call(0.64, 0.48, 0.14, 0.12, "rose"); }
        "cakes" => { for k in 0..3 { rect(x + 0.1 * s, y + (0.62 - k * 0.2) * s, 0.8 * s, 0.22 * s, 0.1 * s, if k % 2 == 0 { "#f0b45e" } else { "#ffcf7a" }); } sign("drop", x + 0.28 * s, y + 0.12 * s, 0.3 * s, 0.36 * s, "#ff9d1e"); }
        "soup" => { o.call(0.04, 0.3, 0.92, 0.6, "canvas2"); o.call(0.11, 0.3, 0.78, 0.26, "glowcap"); o.call(0.3, 0.04, 0.1, 0.22, "light"); o.call(0.54, 0.0, 0.1, 0.24, "light"); }
        _ => { ring(x + 0.6 * s, y + 0.38 * s, 0.36 * s, 0.38 * s, 0.09 * s, "red"); rect(x + 0.08 * s, y + 0.28 * s, 0.68 * s, 0.62 * s, 0.16 * s, "red"); o.call(0.14, 0.2, 0.56, 0.22, "#7a4a30"); o.call(0.24, 0.2, 0.18, 0.12, "light"); sign("leaf", x + 0.4 * s, y + 0.02 * s, 0.26 * s, 0.26 * s, "mint", 20); }
    }
}
fn draw_gear(k, x, y, s) {
    let o = |a, b, w, h, c| oval(x + a * s, y + b * s, w * s, h * s, c);
    let r = |a, b, w, h, q, c| rect(x + a * s, y + b * s, w * s, h * s, q * s, c);
    switch k {
        "rope" => { for k in 0..3 { r.call(0.1, 0.22 + k * 0.2, 0.8, 0.22, 0.11, if k % 2 == 0 { "orange" } else { "#ffb673" }); } tube([[x + 0.8 * s, y + 0.3 * s], [x + 0.94 * s, y + 0.14 * s], [x + 0.7 * s, y + 0.06 * s]], 0.09 * s, "orange"); }
        "boots" => { for k in 0..2 { r.call(0.08 + k * 0.44, 0.12, 0.26, 0.62, 0.08, "red"); r.call(0.08 + k * 0.44, 0.52, 0.42, 0.28, 0.1, "red"); r.call(0.06 + k * 0.44, 0.76, 0.46, 0.12, 0.03, "ink"); r.call(0.06 + k * 0.44, 0.1, 0.3, 0.12, 0.05, "light"); } }
        "hooks" => { for k in 0..2 { r.call(0.2 + k * 0.4, 0.3, 0.11, 0.62, 0.05, "wood"); ring(x + (0.04 + k * 0.4) * s, y + 0.06 * s, 0.42 * s, 0.42 * s, 0.1 * s, "metal"); r.call(0.02 + k * 0.4, 0.28, 0.17, 0.24, 0.02, "tile2"); } o.call(0.2, 0.52, 0.12, 0.12, "violet"); o.call(0.6, 0.52, 0.12, 0.12, "violet"); }
        "candle" => { r.call(0.34, 0.36, 0.32, 0.46, 0.06, "light"); sign("drop", x + 0.36 * s, y + 0.02 * s, 0.28 * s, 0.38 * s, "fire2"); r.call(0.14, 0.78, 0.72, 0.13, 0.06, "copper"); ring(x + 0.72 * s, y + 0.62 * s, 0.24 * s, 0.24 * s, 0.06 * s, "copper"); }
        "lantern" => { ring(x + 0.3 * s, y, 0.4 * s, 0.32 * s, 0.06 * s, "copper"); r.call(0.24, 0.16, 0.52, 0.14, 0.05, "copper"); r.call(0.2, 0.28, 0.6, 0.5, 0.12, "glowy"); o.call(0.38, 0.36, 0.24, 0.34, "fire2"); r.call(0.18, 0.77, 0.64, 0.16, 0.05, "copper"); }
        "beam" => { sign("gem", x + 0.18 * s, y + 0.04 * s, 0.64 * s, 0.56 * s, "violet"); o.call(0.36, 0.18, 0.28, 0.24, "light"); r.call(0.3, 0.56, 0.4, 0.14, 0.04, "copper"); r.call(0.4, 0.66, 0.2, 0.28, 0.06, "wood"); }
        "scarf" => { r.call(0.1, 0.16, 0.8, 0.26, 0.12, "red"); r.call(0.52, 0.3, 0.26, 0.6, 0.06, "red"); r.call(0.52, 0.46, 0.26, 0.1, 0.0, "light"); r.call(0.52, 0.68, 0.26, 0.1, 0.0, "light"); r.call(0.26, 0.17, 0.1, 0.24, 0.0, "light"); }
        "quilt" => { for a in 0..3 { for b in 0..3 { r.call(0.08 + a * 0.28, 0.1 + b * 0.28, 0.27, 0.27, 0.05, ["mint", "gold", "leaves"][(a + b) % 3]); } } }
        "stove" => { r.call(0.14, 0.3, 0.72, 0.52, 0.1, "iron"); r.call(0.6, 0.02, 0.15, 0.32, 0.04, "iron"); r.call(0.26, 0.42, 0.48, 0.28, 0.08, "fire2"); sign("drop", x + 0.38 * s, y + 0.4 * s, 0.24 * s, 0.3 * s, "fire1"); r.call(0.2, 0.8, 0.12, 0.14, 0.02, "iron"); r.call(0.68, 0.8, 0.12, 0.14, 0.02, "iron"); }
        "whistle" => { o.call(0.08, 0.3, 0.6, 0.58, "gold"); r.call(0.36, 0.3, 0.58, 0.24, 0.05, "gold"); o.call(0.24, 0.46, 0.27, 0.27, "ink"); ring(x + 0.02 * s, y + 0.12 * s, 0.28 * s, 0.28 * s, 0.05 * s, "red"); }
        "drum" => { r.call(0.12, 0.28, 0.76, 0.6, 0.12, "sky"); o.call(0.1, 0.14, 0.8, 0.34, "light"); r.call(0.12, 0.76, 0.76, 0.12, 0.05, "gold"); line(x + 0.62 * s, y + 0.24 * s, x + 0.92 * s, y + 0.04 * s, 0.06 * s, "wood"); }
        _ => { r.call(0.14, 0.04, 0.09, 0.92, 0.04, "wood"); r.call(0.22, 0.1, 0.68, 0.5, 0.05, "violet"); sign("star", x + 0.38 * s, y + 0.16 * s, 0.36 * s, 0.36 * s, "gold"); r.call(0.22, 0.56, 0.68, 0.08, 0.02, "gold"); }
    }
}
// A thing that was found. Its shape and its color together make it what it is
fn draw_find(f, x, y, s) {
    let c = f[2]; let deep = mix(c, "ink", 0.35); let pale = mix(c, "light", 0.55);
    let o = |a, b, w, h, q| oval(x + a * s, y + b * s, w * s, h * s, q);
    let r = |a, b, w, h, u, q| rect(x + a * s, y + b * s, w * s, h * s, u * s, q);
    let g = |n, a, b, w, h, q| sign(n, x + a * s, y + b * s, w * s, h * s, q);
    switch f[1] {
        "key" => { ring(x + 0.06 * s, y + 0.06 * s, 0.46 * s, 0.46 * s, 0.13 * s, c); line(x + 0.44 * s, y + 0.46 * s, x + 0.86 * s, y + 0.88 * s, 0.12 * s, c); line(x + 0.7 * s, y + 0.74 * s, x + 0.84 * s, y + 0.6 * s, 0.09 * s, c); }
        "boot" => { r.call(0.28, 0.06, 0.36, 0.68, 0.1, c); r.call(0.28, 0.5, 0.62, 0.34, 0.14, c); r.call(0.24, 0.8, 0.68, 0.12, 0.04, "ink"); r.call(0.24, 0.05, 0.44, 0.15, 0.06, pale); }
        "letter" => { r.call(0.06, 0.2, 0.88, 0.62, 0.06, "light"); line(x + 0.1 * s, y + 0.25 * s, x + 0.5 * s, y + 0.55 * s, 0.045 * s, c); line(x + 0.9 * s, y + 0.25 * s, x + 0.5 * s, y + 0.55 * s, 0.045 * s, c); g.call("heart", 0.38, 0.44, 0.24, 0.24, "red"); }
        "umbrella" => { r.call(0.47, 0.3, 0.06, 0.58, 0.02, "wood"); o.call(0.06, 0.1, 0.88, 0.64, c); for k in 0..3 { o.call(0.08 + k * 0.29, 0.4, 0.27, 0.2, pale); } ring(x + 0.32 * s, y + 0.76 * s, 0.21 * s, 0.2 * s, 0.05 * s, "wood"); }
        "jar" => { r.call(0.16, 0.24, 0.68, 0.7, 0.18, "#d5efff"); r.call(0.23, 0.46, 0.54, 0.42, 0.13, c); r.call(0.22, 0.08, 0.56, 0.2, 0.06, "wood"); g.call("star", 0.38, 0.52, 0.24, 0.24, "light"); }
        "bell" => { o.call(0.24, 0.08, 0.52, 0.5, c); r.call(0.2, 0.32, 0.6, 0.4, 0.05, c); r.call(0.08, 0.68, 0.84, 0.14, 0.06, deep); o.call(0.4, 0.78, 0.2, 0.18, "ink"); }
        "pebble" => { o.call(0.08, 0.26, 0.84, 0.62, c); goo(#{ x: x + 0.24 * s, y: y + 0.32 * s, size: 0.5 * s, color: c, body: false, loose: 0, mood: "happy" }); }
        "cup" => { ring(x + 0.62 * s, y + 0.34 * s, 0.34 * s, 0.36 * s, 0.09 * s, deep); r.call(0.1, 0.22, 0.66, 0.66, 0.15, c); o.call(0.14, 0.16, 0.58, 0.2, "light"); g.call("heart", 0.31, 0.46, 0.26, 0.26, "light"); }
        "knot" => { ring(x + 0.06 * s, y + 0.2 * s, 0.52 * s, 0.52 * s, 0.13 * s, c); ring(x + 0.42 * s, y + 0.2 * s, 0.52 * s, 0.52 * s, 0.13 * s, deep); line(x + 0.36 * s, y + 0.66 * s, x + 0.2 * s, y + 0.94 * s, 0.12 * s, c); line(x + 0.62 * s, y + 0.66 * s, x + 0.8 * s, y + 0.94 * s, 0.12 * s, deep); }
        "teapot" => { ring(x, y + 0.36 * s, 0.36 * s, 0.36 * s, 0.09 * s, deep); line(x + 0.72 * s, y + 0.64 * s, x + 0.94 * s, y + 0.36 * s, 0.12 * s, deep); o.call(0.16, 0.28, 0.66, 0.6, c); r.call(0.3, 0.2, 0.38, 0.12, 0.05, "light"); o.call(0.42, 0.06, 0.15, 0.15, "gold"); }
        "spoon" => { line(x + 0.44 * s, y + 0.5 * s, x + 0.86 * s, y + 0.92 * s, 0.1 * s, c); o.call(0.06, 0.04, 0.5, 0.54, c); o.call(0.14, 0.13, 0.32, 0.34, deep); }
        "shell" => { for k in 0..5 { let a = (k - 2) * 0.42; tube([[x + 0.5 * s, y + 0.82 * s], [x + (0.5 + sin(a) * 0.36) * s, y + (0.82 - cos(a) * 0.58) * s]], 0.2 * s, if k % 2 == 0 { c } else { pale }); } o.call(0.32, 0.7, 0.36, 0.22, deep); }
        "kite" => { rect(x + 0.23 * s, y + 0.1 * s, 0.54 * s, 0.54 * s, 0.05 * s, c, 45); line(x + 0.5 * s, y + 0.04 * s, x + 0.5 * s, y + 0.7 * s, 0.03 * s, "light"); tube([[x + 0.5 * s, y + 0.76 * s], [x + 0.36 * s, y + 0.86 * s], [x + 0.56 * s, y + 0.97 * s]], 0.06 * s, "gold"); }
        "vane" => { r.call(0.46, 0.4, 0.08, 0.54, 0.02, "iron"); g.call("arrow", 0.08, 0.06, 0.84, 0.44, c); r.call(0.26, 0.86, 0.48, 0.1, 0.04, "iron"); }
        "ladder" => { for a in [0.2, 0.68] { r.call(a, 0.06, 0.12, 0.88, 0.04, "wood"); } for k in 0..3 { r.call(0.2, 0.16 + k * 0.27, 0.6, 0.12, 0.04, if k == 0 { "gold" } else { c }); } }
        "spyglass" => { rect(x + 0.04 * s, y + 0.5 * s, 0.42 * s, 0.24 * s, 0.05 * s, deep, -32); rect(x + 0.36 * s, y + 0.26 * s, 0.5 * s, 0.34 * s, 0.06 * s, c, -32); oval(x + 0.7 * s, y + 0.12 * s, 0.2 * s, 0.36 * s, "#cdeeff"); }
        "knob" => { r.call(0.18, 0.08, 0.64, 0.84, 0.12, "violet"); o.call(0.27, 0.2, 0.46, 0.46, c); o.call(0.36, 0.28, 0.17, 0.15, "light"); o.call(0.44, 0.74, 0.12, 0.12, "ink"); }
        "drip" => { g.call("drop", 0.16, 0.04, 0.68, 0.9, c); oval(x + 0.32 * s, y + 0.5 * s, 0.16 * s, 0.24 * s, "light"); }
        "mask" => { r.call(0.06, 0.26, 0.88, 0.42, 0.2, c); o.call(0.18, 0.36, 0.24, 0.2, "ink"); o.call(0.58, 0.36, 0.24, 0.2, "ink"); g.call("petal", 0.36, 0.0, 0.28, 0.36, "gold"); g.call("drop", 0.4, 0.6, 0.2, 0.26, pale); }
        "crystal" => { rect(x + 0.35 * s, y + 0.04 * s, 0.3 * s, 0.88 * s, 0.1 * s, c); rect(x + 0.08 * s, y + 0.34 * s, 0.26 * s, 0.56 * s, 0.08 * s, pale, -16); rect(x + 0.66 * s, y + 0.34 * s, 0.26 * s, 0.56 * s, 0.08 * s, deep, 16); }
        "boat" => { triangle(x + 0.46 * s, y + 0.04 * s, 0.42 * s, 0.56 * s, "light"); triangle(x + 0.12 * s, y + 0.2 * s, 0.32 * s, 0.4 * s, pale); r.call(0.04, 0.62, 0.92, 0.18, 0.08, c); r.call(0.18, 0.7, 0.64, 0.22, 0.1, c); }
        "clock" => { for a in [0.1, 0.62] { o.call(a, 0.04, 0.28, 0.24, "gold"); } o.call(0.1, 0.14, 0.8, 0.8, c); o.call(0.2, 0.24, 0.6, 0.6, "light"); line(x + 0.5 * s, y + 0.54 * s, x + 0.5 * s, y + 0.34 * s, 0.05 * s, "ink"); line(x + 0.5 * s, y + 0.54 * s, x + 0.65 * s, y + 0.6 * s, 0.05 * s, "ink"); }
        "book" => { r.call(0.14, 0.08, 0.72, 0.84, 0.07, c); r.call(0.2, 0.82, 0.64, 0.08, 0.02, "light"); r.call(0.14, 0.08, 0.13, 0.84, 0.04, deep); g.call("star", 0.38, 0.26, 0.36, 0.36, "gold"); }
        "globe" => { r.call(0.2, 0.72, 0.6, 0.2, 0.06, "wood"); o.call(0.12, 0.06, 0.76, 0.74, "#d5efff"); triangle(x + 0.32 * s, y + 0.24 * s, 0.36 * s, 0.4 * s, "leaves2"); o.call(0.22, 0.58, 0.56, 0.18, "light"); for p in [[0.28, 0.24], [0.64, 0.2], [0.68, 0.44], [0.24, 0.46]] { o.call(p[0], p[1], 0.07, 0.07, c); } }
        "mitten" => { r.call(0.26, 0.08, 0.48, 0.62, 0.22, c); oval(x + 0.06 * s, y + 0.36 * s, 0.34 * s, 0.24 * s, c); r.call(0.22, 0.68, 0.56, 0.22, 0.06, "light"); g.call("heart", 0.38, 0.28, 0.26, 0.26, "light"); }
        "ticket" => { rect(x + 0.06 * s, y + 0.26 * s, 0.88 * s, 0.48 * s, 0.08 * s, c, -8); g.call("star", 0.34, 0.33, 0.32, 0.32, "light"); o.call(0.0, 0.48, 0.15, 0.15, "panel"); o.call(0.85, 0.37, 0.15, 0.15, "panel"); }
        "bottle" => { r.call(0.36, 0.04, 0.28, 0.14, 0.04, "wood"); r.call(0.38, 0.14, 0.24, 0.3, 0.05, "#bfe4f8"); r.call(0.2, 0.36, 0.6, 0.58, 0.18, "#bfe4f8"); r.call(0.26, 0.6, 0.48, 0.28, 0.12, c); tube([[x + 0.34 * s, y + 0.52 * s], [x + 0.5 * s, y + 0.46 * s], [x + 0.66 * s, y + 0.52 * s]], 0.05 * s, "light"); }
        "ember" => { o.call(0.12, 0.42, 0.76, 0.48, "iron"); g.call("drop", 0.24, 0.02, 0.52, 0.72, "fire3"); g.call("drop", 0.36, 0.28, 0.28, 0.42, "fire1"); }
        "ribbon" => { tube([[x + 0.1 * s, y + 0.2 * s], [x + 0.5 * s, y + 0.1 * s], [x + 0.4 * s, y + 0.5 * s], [x + 0.85 * s, y + 0.5 * s], [x + 0.75 * s, y + 0.88 * s]], 0.17 * s, c, "violet"); }
        "hat" => { o.call(0.02, 0.56, 0.96, 0.3, deep); r.call(0.22, 0.16, 0.56, 0.56, 0.16, c); r.call(0.22, 0.52, 0.56, 0.13, 0.02, "ink"); g.call("star", 0.38, 0.24, 0.26, 0.26, "gold"); }
        "acorn" => { g.call("drop", 0.2, 0.3, 0.6, 0.66, c); r.call(0.12, 0.24, 0.76, 0.3, 0.14, "wood2"); r.call(0.45, 0.06, 0.1, 0.22, 0.03, "wood2"); }
        "button" => { o.call(0.08, 0.08, 0.84, 0.84, c); ring(x + 0.17 * s, y + 0.17 * s, 0.66 * s, 0.66 * s, 0.05 * s, deep); for p in [[0.34, 0.34], [0.54, 0.34], [0.34, 0.54], [0.54, 0.54]] { o.call(p[0], p[1], 0.12, 0.12, "ink"); } }
        "feather" => { g.call("petal", 0.24, 0.02, 0.52, 0.82, c); line(x + 0.5 * s, y + 0.2 * s, x + 0.46 * s, y + 0.96 * s, 0.05 * s, "light"); }
        "marble" => { o.call(0.12, 0.12, 0.76, 0.76, c); tube([[x + 0.28 * s, y + 0.6 * s], [x + 0.5 * s, y + 0.42 * s], [x + 0.72 * s, y + 0.56 * s]], 0.1 * s, "violet"); o.call(0.28, 0.24, 0.18, 0.15, "light"); }
        "sock" => { r.call(0.34, 0.06, 0.34, 0.62, 0.08, c); rect(x + 0.1 * s, y + 0.52 * s, 0.58 * s, 0.34 * s, 0.16 * s, c); r.call(0.32, 0.05, 0.38, 0.16, 0.05, "light"); r.call(0.34, 0.32, 0.34, 0.08, 0.0, "gold"); }
        "bow" => { sign("drop", x + 0.02 * s, y + 0.2 * s, 0.5 * s, 0.58 * s, c, 90); sign("drop", x + 0.48 * s, y + 0.2 * s, 0.5 * s, 0.58 * s, c, -90); o.call(0.38, 0.36, 0.24, 0.26, deep); }
        _ => g.call(f[1], 0.05, 0.05, 0.9, 0.9, c)
    }
}

/* ---- Over the scene ---- */

// What a goo wears, drawn on its flat face so it's never known by color alone
fn dress(k, x, y, s) {
    let o = |a, b, w, h, c| oval(x + a * s, y + b * s, w * s, h * s, c);
    let r = |a, b, w, h, q, c| rect(x + a * s, y + b * s, w * s, h * s, q * s, c);
    switch k {
        "nib" => { for a in [0.2, 0.53] { ring(x + a * s, y + 0.38 * s, 0.28 * s, 0.28 * s, 0.035 * s, "ink"); } r.call(0.46, 0.5, 0.09, 0.03, 0.01, "ink"); }
        "dumpling" => { for a in [0.22, 0.4, 0.56] { o.call(a, -0.12, 0.26, 0.26, "light"); } r.call(0.28, 0.02, 0.46, 0.14, 0.04, "light"); }
        "wick" => { r.call(0.24, 0.0, 0.52, 0.24, 0.12, "sky"); r.call(0.2, 0.16, 0.6, 0.1, 0.05, "light"); o.call(0.42, -0.1, 0.16, 0.16, "light"); }
        "thistle" => { sign("drop", x + 0.12 * s, y - 0.04 * s, 0.2 * s, 0.28 * s, "light", -24); sign("drop", x + 0.68 * s, y - 0.04 * s, 0.2 * s, 0.28 * s, "light", 24); }
        "button" => { ring(x + 0.12 * s, y + 0.04 * s, 0.76 * s, 0.76 * s, 0.05 * s, fade("ink", 0.0)); tube([[x + 0.16 * s, y + 0.42 * s], [x + 0.24 * s, y + 0.1 * s], [x + 0.5 * s, y + 0.02 * s], [x + 0.76 * s, y + 0.1 * s], [x + 0.84 * s, y + 0.42 * s]], 0.06 * s, "ink"); r.call(0.07, 0.36, 0.16, 0.24, 0.07, "sky"); r.call(0.77, 0.36, 0.16, 0.24, 0.07, "sky"); }
        "marrow" => { r.call(0.12, 0.76, 0.76, 0.15, 0.07, "red"); r.call(0.6, 0.8, 0.16, 0.2, 0.05, "red"); }
        "fidget" => { sign("drop", x + 0.24 * s, y - 0.06 * s, 0.26 * s, 0.26 * s, "red", 90); sign("drop", x + 0.5 * s, y - 0.06 * s, 0.26 * s, 0.26 * s, "red", -90); o.call(0.44, 0.01, 0.12, 0.12, "gold"); }
        "plum" => { for k in 0..4 { sign("flower", x + (0.16 + k * 0.17) * s, y + (0.06 - (k % 3 % 2) * 0.05) * s, 0.19 * s, 0.19 * s, ["rose", "light", "gold", "sky"][k]); } }
        "kettle" => { r.call(0.3, -0.16, 0.4, 0.27, 0.04, "ink"); r.call(0.2, 0.07, 0.6, 0.08, 0.04, "ink"); r.call(0.3, 0.02, 0.4, 0.05, 0.0, "red"); }
        "skitter" => { r.call(0.2, -0.02, 0.6, 0.26, 0.13, "orange"); r.call(0.16, 0.17, 0.68, 0.07, 0.03, "ink"); o.call(0.42, 0.0, 0.16, 0.16, "glowy"); }
        "hush" => { ring(x + 0.22 * s, y - 0.12 * s, 0.56 * s, 0.18 * s, 0.05 * s, "gold"); }
        _ => { r.call(0.47, -0.06, 0.06, 0.16, 0.02, "leaves"); sign("leaf", x + 0.24 * s, y - 0.16 * s, 0.26 * s, 0.2 * s, "leaves", -20); sign("leaf", x + 0.5 * s, y - 0.16 * s, 0.26 * s, 0.2 * s, "leaves", 20); }
    }
}
fn face(k, x, y, s, mood, about) { goo(#{ name: "f " + k, x: x, y: y, size: s, color: about.color, mood: mood, eyes: about.eyes }); dress(k, x, y, s); }
fn top(title) {
    let b = back_spot(); rect(b.x, b.y, b.w, b.h, 0.045, paint("shade"));
    sign("arrow", b.x + 0.042, b.y + 0.018, 0.064, 0.064, "light", 180);
    if title != "" { let w = min(title.len() * 0.0295 + 0.12, 0.74); rect(0.2, 0.03, w, 0.1, 0.048, paint("shade")); text(title, 0.2 + w / 2.0, 0.082, fits(title, w - 0.05, 0.052), "light"); }
}
// A sheet of glass over the camp, for lists
fn sheet(color) { rect(-2.0, -0.6, 5.0, 2.9, 0.0, color); }
fn night_sheet() { sheet("#1f1748"); for k in 0..5 { glow([0.0, 0.62, 0.1, 0.7, 0.3][k], [0.1, 0.35, 0.8, 1.15, 1.35][k], 0.5, 0.4, 0.5, ["#5a3fae66", "#a04a9a50", "#2f6fae55", "#7a4fd050", "#c0607050"][k]); } for k in 0..26 { let t = 0.4 + wave(0.8, k) * 0.3; plain_oval(luck(k * 3) * 1.0, luck(k * 5 + 1) * 1.55, 0.006, 0.006, fade("light", t)); } }

fn draw() {
    switch this.mode {
        "camp" => { this.draw_camp(); if !this.talking() && !this.fin { this.draw_camp_words(); } }
        "map" => this.draw_map(),
        "plan" => this.draw_plan(),
        "team" => this.draw_team(),
        "home" => this.draw_home(),
        "lands" => this.draw_lands(),
        "walk" => this.draw_walk(),
        "cook" => this.draw_cook(),
        "gear" => this.draw_gears(),
        "shelf" => this.draw_shelf(),
        _ => this.draw_goos()
    }
    this.draw_note(if this.mode == "camp" { 0.17 } else if this.mode == "cook" || this.mode == "gear" { 0.27 } else { 0.145 });
    if this.fin { draw_card(#{ title: "You found them!", good: true, goo: "orange", mood: "joy", says: "And there's more, beyond the map" }, [["fin", "Open Her Maps"]]); sign("crown", 0.43, card_top() + 0.13, 0.14, 0.11, "gold"); }
    this.draw_talk();
}

/* ---- Camp ---- */

fn next_words() {
    let won = this.won();
    if this.teams.len() > 0 { for t in this.teams { if is_home(t) { return names_of(t.who) + " are home!"; } } }
    if won == 0 && this.teams.len() == 0 { return "Tap the map to plan a trip"; }
    if won == 0 { return "Try a walk while they're out"; }
    if this.story_done() { return "Places reached: " + (won + this.keeps.len()); }
    "Captain Marigold's trail: " + won + " of " + story_places()
}
fn draw_camp_words() {
    let words = this.next_words(); let w = min(words.len() * 0.0225 + 0.15, 0.94);
    rect(0.5 - w / 2.0, 0.035, w, 0.095, 0.046, paint("shade")); sign("star", 0.5 - w / 2.0 + 0.02, 0.052, 0.06, 0.06, "gold"); text(words, 0.5 + 0.035, 0.084, fits(words, w - 0.12, 0.045), "light");
    for b in camp_boxes() {
        let w = b.label.len() * 0.021 + 0.055; let x = b.x + b.w / 2.0; let y = b.y + if b.id == "cook" { 0.055 } else { 0.005 };
        rect(x - w / 2.0, y - 0.03, w, 0.06, 0.03, "#1d1538b8"); text(b.label, x, y + 0.002, 0.036, "light");
        let mark = if b.id == "map" { this.won() == 0 && this.teams.len() == 0 } else if b.id == "gear" { this.worn_out() } else { false };
        if mark { oval(x + w / 2.0 - 0.02, y - 0.045, 0.036, 0.036, "bad"); text("!", x + w / 2.0 - 0.002, y - 0.026, 0.032, "light"); }
    }
    // The three places for teams
    let goos = content("goos"); let tents = this.tents();
    rect(-2.0, 1.105, 5.0, 1.2, 0.0, "#1d1538e6");
    for i in 0..3 {
        let b = slot_box(i); let mid = b.x + b.w / 2.0;
        if i < this.teams.len() {
            let t = this.teams[i]; let home = is_home(t);
            rect(b.x, b.y, b.w, b.h, 0.035, if home { "gold" } else { "panel" });
            let n = t.who.len(); let s = 0.092;
            for k in 0..n { face(t.who[k], mid - n * s / 2.0 + k * s + 0.002, b.y + 0.027 - if home { abs(wave(4.0, k)) * 0.012 } else { 0.0 }, s * 0.95, if home { "joy" } else { "happy" }, goos[t.who[k]]); }
            if home { text("Welcome home!", mid, b.y + 0.165, 0.037, "ink"); text("Unpack", mid, b.y + 0.212, 0.036, "bad"); }
            else {
                text(t.p.name, mid, b.y + 0.15, fits(t.p.name, b.w - 0.03, 0.034), "ink");
                bar(t.gone * 1.0 / t.long, b.x + 0.02, b.y + 0.17, b.w - 0.04, 0.034, "good");
                text(span(home_guess(t)), mid, b.y + 0.223, 0.034, "soft");
                let fresh = unread(t); if fresh > 0 { let q = b.x + b.w - 0.075; rect(q, b.y - 0.022 + wave(3.0, i) * 0.004, 0.085, 0.062, 0.012, "light"); line(q + 0.01, b.y - 0.012, q + 0.042, b.y + 0.014, 0.005, "red"); line(q + 0.075, b.y - 0.012, q + 0.042, b.y + 0.014, 0.005, "red"); }
            }
        } else {
            rect(b.x, b.y, b.w, b.h, 0.035, if i < tents { "#ffffff2e" } else { "#ffffff14" });
            let c = if i < tents { ["canvas0", "canvas1", "canvas2"][i] } else { "off" };
            triangle(mid - 0.07, b.y + 0.03, 0.14, 0.11, c); triangle(mid - 0.024, b.y + 0.066, 0.048, 0.074, "dark");
            if i < tents { text("Room for", mid, b.y + 0.172, 0.034, "light"); text("a team", mid, b.y + 0.21, 0.034, "light"); }
            else { let more = [3, 11][i - 1] - this.won(); text(if i == 1 || tents == 2 { more + " more places" } else { "Later" }, mid, b.y + 0.19, 0.032, "#c9c2ec"); }
        }
    }
    for s in this.spots() { if s.id == "trip" { draw_button(s, "Plan a Trip"); } if s.id == "walk" { draw_button(s, "Take a Walk", "go", true); } }
}
fn worn_out() { for k in this.gear.keys() { if this.gear[k].wear >= 3 { return true; } } false }

/* ---- The map ---- */

fn paper(l) { ["#bfe9c9", "#ffd2c4", "#3a2d74", "#d6e8ff", "#46336f"][l] }
// A painted land: washes of color, then little trees, rocks, crystals, or pines
fn draw_paper(l) {
    let base = paper(l);
    rect(-2.0, -0.6, 5.0, 2.9, 0.0, base);
    let wash = [["#7fd0a0", "#e6f2a0", "#8ad8dc"], ["#ff9f98", "#ffe59e", "#c9a4e8"], ["#6a4fd0", "#2f8fae", "#a04fb8"], ["#9cc8ff", "#ffffff", "#c4b8ff"], ["#8f4fb8", "#e07fa0", "#3f5fc0"]][l];
    for k in 0..7 { glow([-0.1, 0.5, 0.1, 0.62, 0.0, 0.55, 0.2][k], [0.1, 0.2, 0.5, 0.62, 0.85, 1.0, 1.25][k], 0.55, 0.42, 0.45, fade(wash[k % 3], 0.62)); }
}
fn doodle(l, kind, x, y, s, n) {
    let sway = wave(0.8, n) * s * 0.03;
    switch l {
        0 => { if kind < 7 { plain_rect(x - s * 0.06, y + s * 0.1, s * 0.12, s * 0.4, "#8a6a4c"); oval(x - s * 0.42 + sway, y - s * 0.45, s * 0.84, s * 0.72, if kind % 2 == 0 { "#4fae6c" } else { "#7cc860" }); oval(x - s * 0.2 + sway, y - s * 0.72, s * 0.56, s * 0.52, if kind % 2 == 0 { "#6cc27e" } else { "#98d874" }); } else { for k in 0..3 { line(x + (k - 1) * s * 0.18, y + s * 0.2, x + (k - 1) * s * 0.3 + sway, y - s * 0.15, s * 0.07, "#4fae6c"); } } }
        1 => { if kind < 7 { rect(x - s * 0.4, y - s * 0.05, s * 0.8, s * 0.42, s * 0.14, "#d08a78"); rect(x - s * 0.3, y - s * 0.4, s * 0.6, s * 0.42, s * 0.14, "#e2a08a"); rect(x - s * 0.2, y - s * 0.7, s * 0.4, s * 0.38, s * 0.13, "#f0b89c"); } else { sign("cloud", x - s * 0.5 + sway * 3.0, y - s * 0.4, s, s * 0.7, "light"); } }
        2 => { if kind < 5 { rect(x - s * 0.08, y - s * 0.1, s * 0.16, s * 0.45, s * 0.05, "#c8f5ea"); oval(x - s * 0.36, y - s * 0.42, s * 0.72, s * 0.44, "glowcap"); glow(x - s * 0.7, y - s * 0.7, s * 1.4, s * 1.2, 0.5, "#5ff0c830"); } else if kind < 8 { sign("gem", x - s * 0.3, y - s * 0.35, s * 0.6, s * 0.6, "#b48cff"); } else { triangle(x - s * 0.4, y - s * 0.5, s * 0.8, s * 0.8, "#5b48a0"); } }
        3 => { if kind < 6 { plain_rect(x - s * 0.05, y + s * 0.2, s * 0.1, s * 0.2, "#8a6a7c"); triangle(x - s * 0.36, y - s * 0.25, s * 0.72, s * 0.52, "#6aa8b8"); triangle(x - s * 0.28, y - s * 0.6, s * 0.56, s * 0.5, "#8cc4d0"); } else { oval(x - s * 0.5, y - s * 0.2, s, s * 0.5, "light"); } }
        _ => { sign(["star", "moon", "cloud"][kind % 3], x - s * 0.25, y - s * 0.25 + sway, s * 0.5, s * 0.5, ["#ffd98a", "#e8d8ff", "#8f78c8"][kind % 3]); }
    }
}
// A place on the map: what it's known for, on a button of its land's color
fn draw_pin(p, x, y, s) {
    let c = ["#2f9e6c", "#d8644e", "#6b4fd8", "#3f8fd8", "#b84f90"][this.land];
    if p.open { oval(x - s * 0.52, y - s * 0.52, s * 1.04, s * 1.04, "light"); oval(x - s * 0.44, y - s * 0.44, s * 0.88, s * 0.88, c); } else { oval(x - s * 0.36, y - s * 0.36, s * 0.72, s * 0.72, fade("off", 0.8)); text("?", x, y + 0.003, s * 0.5, "light"); return; }
    this.draw_badge_of(p.prop, x - s * 0.29, y - s * 0.29, s * 0.58);
    if p.won { oval(x + s * 0.2, y - s * 0.56, s * 0.4, s * 0.4, "light"); sign("check", x + s * 0.25, y - s * 0.51, s * 0.3, s * 0.3, "good"); }
}
fn draw_badge_of(prop, x, y, s) {
    let o = |a, b, w, h, c| plain_oval(x + a * s, y + b * s, w * s, h * s, c);
    let r = |a, b, w, h, c| rect(x + a * s, y + b * s, w * s, h * s, 0.08 * s, c);
    let g = |n, a, b, w, h, c| sign(n, x + a * s, y + b * s, w * s, h * s, c);
    switch prop {
        "gate" => { r.call(0.06, 0.14, 0.16, 0.8, "light"); r.call(0.78, 0.14, 0.16, 0.8, "light"); for k in 0..3 { r.call(0.28 + k * 0.17, 0.34, 0.11, 0.6, "gold"); } r.call(0.06, 0.16, 0.88, 0.14, "light"); }
        "pond" => { g.call("drop", 0.05, 0.1, 0.5, 0.72, "light"); g.call("drop", 0.5, 0.32, 0.42, 0.6, "#bfe8ff"); }
        "hut" | "camp" => { plain_triangle(x, y + 0.04 * s, s, 0.56 * s, "gold"); r.call(0.16, 0.5, 0.68, 0.46, "light"); r.call(0.4, 0.62, 0.22, 0.34, "ink"); }
        "caps" => { r.call(0.38, 0.45, 0.24, 0.5, "light"); g.call("cloud", 0.0, 0.02, 1.0, 0.66, "#ff7a86"); o.call(0.26, 0.24, 0.16, 0.16, "light"); o.call(0.58, 0.2, 0.18, 0.18, "light"); }
        "nest" => { for k in 0..3 { r.call(0.18 - (k % 2) * 0.1, 0.12 + k * 0.27, 0.64 + (k % 2) * 0.2, 0.25, if k % 2 == 0 { "gold" } else { "#ff9d3e" }); } o.call(0.4, 0.46, 0.2, 0.2, "ink"); }
        "mill" => { r.call(0.34, 0.4, 0.32, 0.56, "light"); for k in 0..4 { let a = k * 1.571 + 0.6 + this.time * 0.4; line(x + 0.5 * s, y + 0.38 * s, x + (0.5 + sin(a) * 0.42) * s, y + (0.38 + cos(a) * 0.42) * s, 0.12 * s, "gold"); } }
        "arch" => { for k in 0..5 { let a = (k - 2) * 0.62; o.call(0.36 + sin(a) * 0.38, 0.48 - cos(a) * 0.4, 0.28, 0.28, "light"); } r.call(0.0, 0.52, 0.24, 0.42, "light"); r.call(0.76, 0.52, 0.24, 0.42, "light"); }
        "bridge" => { tube([[x, y + 0.36 * s], [x + 0.5 * s, y + 0.66 * s], [x + s, y + 0.36 * s]], 0.1 * s, "gold"); for k in 0..4 { r.call(0.1 + k * 0.22, 0.58 + (k % 3 % 2) * 0.06, 0.14, 0.24, "light"); } }
        "teapot" => draw_find(["", "teapot", "light"], x, y, s),
        "stairs" => { for k in 0..4 { r.call(0.02 + k * 0.24, 0.72 - k * 0.2, 0.25, 0.24 + k * 0.2, if k % 2 == 0 { "light" } else { "gold" }); } }
        "flags" => { r.call(0.2, 0.04, 0.1, 0.92, "light"); r.call(0.28, 0.08, 0.62, 0.42, "gold"); }
        "ladder" => draw_find(["", "ladder", "light"], x, y, s),
        "boat" => draw_find(["", "boat", "#ff8a7a"], x, y, s),
        "door" => { r.call(0.2, 0.02, 0.6, 0.94, "light"); r.call(0.28, 0.1, 0.44, 0.86, "gold"); o.call(0.56, 0.48, 0.12, 0.12, "ink"); }
        "clock" => draw_find(["", "clock", "gold"], x, y, s),
        "books" => draw_find(["", "book", "#ff7a86"], x, y, s),
        "wheel" => { ring(x + 0.05 * s, y + 0.05 * s, 0.9 * s, 0.9 * s, 0.12 * s, "light"); for k in 0..5 { let a = k * 1.257; o.call(0.4 + sin(a) * 0.3, 0.4 + cos(a) * 0.3, 0.2, 0.2, ["gold", "#ff7a86", "#9fe8ff", "gold", "#d0b0ff"][k]); } }
        "whale" => { g.call("drop", 0.0, 0.16, 0.8, 0.9, "#bfe8ff"); o.call(0.2, 0.6, 0.1, 0.1, "ink"); g.call("heart", 0.6, 0.0, 0.4, 0.4, "#bfe8ff"); }
        _ => { r.call(0.34, 0.34, 0.32, 0.62, "light"); r.call(0.34, 0.54, 0.32, 0.14, "red"); g.call("sun", 0.2, -0.06, 0.6, 0.6, "gold"); }
    }
}
// What's painted under a map's places: a river from edge to edge, and the rings of its hills
fn map_paint(l) {
    let c = [["#7cc6d6", "#a4dbe2", "#7fbf92"], ["#f7b98c", "#ffd3a6", "#e58d80"], ["#2f8f9c", "#4fc4c0", "#6f5cb8"], ["#a3d0f2", "#d2ebfb", "#9fb8e4"], ["#6a5ab8", "#8f7fdc", "#8d68b4"]][l];
    let hills = [[0.2, 0.4], [0.86, 0.36], [0.13, 1.04], [0.8, 1.17]];
    for h in 0..4 {
        let x = hills[h][0] + luck(h + l * 7) * 0.08; let y = hills[h][1] + luck(h + l * 11) * 0.06;
        for k in 0..2 {
            let size = 0.055 + k * 0.055; let n = 13 + k * 10;
            for i in 0..n { let a = i * 6.2832 / n; let far = size * (1.0 + sin(a * 2.0 + h * 2.1 + l) * 0.16 + sin(a * 3.0 + h) * 0.08); plain_oval(x + sin(a) * far * 1.25 - 0.005, y + cos(a) * far - 0.005, 0.01, 0.01, c[2]); }
        }
    }
    // (In flat dabs close together: a tube is shaded piece by piece, which makes a snake of a river)
    for part in 0..2 { let w = [0.08, 0.046][part]; let n = [40, 62][part]; for k in 0..n { let t = k * 8.2 / n; plain_oval(-0.06 + t * 0.14 - w / 2.0, 0.62 + l * 0.05 + sin(t * 1.15 + l * 1.7) * 0.13 - t * 0.012 - w / 2.0, w, w, c[part]); } }
}
fn draw_map() {
    let l = this.land;
    draw_paper(l); map_paint(l);
    let n = 0; for d in this.deco { doodle(l, d[0], d[1], d[2], d[3], n); n += 1; }
    // The trail between places, in dots
    let last = [0.5, 1.33];
    if l < 4 {
        for p in this.places {
            let far = distance(last[0], last[1], p.x, p.y); let steps = (far / 0.036).to_int();
            for k in 2..max(steps - 1, 2) { let t = k * 1.0 / steps; plain_oval(last[0] + (p.x - last[0]) * t - 0.006 + sin(t * 3.14) * 0.03, last[1] + (p.y - last[1]) * t - 0.006, 0.012, 0.012, if p.open { "#ffffffd0" } else { "#ffffff50" }); }
            last = [p.x, p.y];
        }
    }
    for p in this.places {
        let s = 0.125 + if p.open && !p.won { wave(2.0, p.n) * 0.004 } else { 0.0 };
        this.draw_pin(p, p.x, p.y, s);
        if !p.open { continue; }
        let size = 0.032; let w = p.name.len() * size * 0.59 + 0.045;
        let x = limit(p.x, w / 2.0 + 0.012, 0.988 - w / 2.0);
        rect(x - w / 2.0, p.y + 0.066, w, 0.082, 0.026, if p.won { "#1d1538a8" } else { "#1d1538e0" }); text(p.name, x, p.y + 0.09, size, "light"); text(span(p.mins * 60.0), x, p.y + 0.127, 0.029, if p.won { "#d8d0f8" } else { "gold" });
    }
    // Teams on their way, at the place they're heading for and back again
    let goos = content("goos");
    for t in this.teams {
        if t.p.land != l || is_home(t) { continue; }
        let to = t.p; let part = t.gone * 1.0 / t.long; let along = if part < 0.5 { part * 2.0 } else { 2.0 - part * 2.0 };
        let x = 0.5 + (to.x - 0.5) * along; let y = 1.33 + (to.y - 0.06 - 1.33) * along;
        for k in 0..t.who.len() { face(t.who[k], x - 0.035 + (k - (t.who.len() - 1) / 2.0) * 0.05, y - 0.035 - abs(wave(4.0, k)) * 0.008, 0.07, "happy", goos[t.who[k]]); }
    }
    rect(0.39, 1.31, 0.22, 0.062, 0.03, paint("shade")); text("Camp", 0.5, 1.343, 0.038, "light");
    top(content("lands")[l].name);
    text(content("lands")[l].says, 0.5, 0.185, 0.038, if l == 2 || l == 4 { "light" } else { "ink" });
    rect(-2.0, 1.4, 5.0, 1.0, 0.0, "#1d1538e6");
    for k in 0..5 {
        let x = 0.03 + k * 0.19; let on = this.land_open(k);
        rect(x, 1.42, 0.18, 0.14, 0.032, if k == l { "button" } else if on { "#ffffff30" } else { "#ffffff14" });
        if on { doodle(if k == 4 { 4 } else { k }, 0, x + 0.09, 1.482, 0.085, k + 60); } else { rect(x + 0.066, 1.472, 0.048, 0.038, 0.008, "off"); ring(x + 0.072, 1.448, 0.036, 0.044, 0.008, "off"); }
        let name = ["Hollow", "Stacks", "Glow", "White", "Beyond"][k]; text(name, x + 0.09, 1.538, 0.029, if on { "light" } else { "#b8b0dc" });
    }
}

/* ---- Picking a team ---- */

fn draw_pips(n, x, y, w, color) { let s = w / 10.0; for k in 0..10 { rect(x + k * s + s * 0.08, y, s * 0.84, s * 0.84, s * 0.26, if k < n { color } else { "tile2" }); } }
fn draw_plan() {
    let p = this.here; let goos = content("goos"); let fc = this.fc;
    scene_view(0.255, 0.415, 12.0);
    this.draw_land(p, this.picked, false);
    top(p.name);
    rect(-2.0, 0.445, 5.0, 2.0, 0.0, "panel");
    rect(0.72, 0.36, 0.25, 0.068, 0.034, paint("shade")); text(span(fc.long), 0.845, 0.396, 0.04, "gold");
    // What it asks for, and what this team has of it
    let asked = []; for i in 0..4 { if p.asks[i] > 0 { asked.push(i); } }
    let w = (0.94 - (asked.len() - 1) * 0.015) / asked.len();
    for k in 0..asked.len() {
        let i = asked[k]; let x = 0.03 + k * (w + 0.015); let ok = fc.have[i] >= p.asks[i];
        rect(x, 0.465, w, 0.115, 0.03, if ok { "#cdeed2" } else { "tile" });
        let size = min(w * 0.3, 0.078); draw_skill(i, x + 0.012, 0.522 - size / 2.0, size);
        let left = x + size + 0.02; let room = w - size - 0.03;
        text_left(skill_name(i), left, 0.497, fits(skill_name(i), room * 0.88, 0.034), "soft");
        text_left(fc.have[i] + " of " + p.asks[i], left, 0.545, fits(fc.have[i] + " of " + p.asks[i], room, 0.052), if ok { "good" } else { "ink" });
        if ok && w > 0.25 { sign("check", x + w - 0.05, 0.475, 0.036, 0.036, "good"); }
    }
    let plus = []; if fc.pals > 0 { plus.push("Friends +" + fc.pals); } if fc.known > 0 { plus.push("Knowing the way +" + fc.known); } if p.land == 4 || this.is_new(p.n) { if plus.len() == 0 { plus.push("A new place. " + content("goos")[this.goos[0].k].name + " can't wait"); } }
    let line = ""; for a in plus { line += (if line == "" { "" } else { "   " }) + a; }
    if line == "" { line = "Been there. Always good for " + content("mats")[p.mats.keys()[0]].to_lower(); }
    text(line, 0.5, 0.622, fits(line, 0.9, 0.036), if fc.pals + fc.known > 0 { "nervec" } else { "soft" });
    // Everyone, with what they'd add here
    for i in 0..this.goos.len() {
        let g = this.goos[i]; let b = goo_box(i, this.goos.len()); let on = this.picked.contains(g.k); let a = goos[g.k];
        rect(b.x, b.y, b.w, b.h, 0.028, if on { "gold" } else if g.out { "tile2" } else { "tile" });
        if on { rect(b.x + 0.007, b.y + 0.007, b.w - 0.014, b.h - 0.014, 0.023, "#fff2c4"); }
        if this.goos.len() > 4 {
            // (Many of them, so the face is on the left and large numbers on the right)
            let s = skills_of(a, g.xp); let n = asked.len(); let f = min(b.h * 0.84, 0.112); let two = n > 3; let rows = if two { 2 } else { n };
            face(g.k, b.x + 0.004, b.y + (b.h - f) / 2.0, f, if g.out { "asleep" } else if on { "joy" } else { "happy" }, a);
            let left = b.x + f + 0.012; let room = b.x + b.w - left - 0.006;
            if g.out { text("Away", left + room / 2.0, b.y + b.h / 2.0, 0.036, "soft"); }
            else { for k in 0..n { let high = b.h / rows; let e = min(high * 0.78, if two { 0.03 } else { 0.05 }); let x = left + if two && k % 2 == 1 { room / 2.0 } else { 0.0 } + if two { 0.0 } else { 0.004 }; let y = b.y + high * ((if two { k / 2 } else { k }) + 0.5); draw_skill(asked[k], x, y - e / 2.0, e); text_left("" + s[asked[k]], x + e + 0.005, y + 0.002, min(high * 0.95, if two { 0.04 } else { 0.056 }), if s[asked[k]] > 0 { "ink" } else { "soft" }); } }
            for o in this.picked { if o != g.k && this.bond(o, g.k) > 0 { sign("heart", b.x + 0.004, b.y + 0.004, 0.036, 0.036, if this.bond(o, g.k) == 2 { "red" } else { "rose" }); break; } }
            continue;
        }
        let big = b.w / 0.15; face(g.k, b.x + 0.029 * big, b.y + 0.022 * big, 0.092 * big, if g.out { "asleep" } else if on { "joy" } else { "happy" }, a);
        let s = skills_of(a, g.xp); let n = asked.len(); let q = b.w / n;
        if g.out { text("Away", b.x + b.w / 2.0, b.y + b.h - 0.033, 0.032, "soft"); }
        else { for k in 0..n { let z = b.x + q * k + q / 2.0; let e = min(q * 0.45, 0.032 * big); draw_skill(asked[k], z - e * 1.02, b.y + b.h - 0.033 * big - e / 2.0, e); text_left("" + s[asked[k]], z + e * 0.12, b.y + b.h - 0.031 * big, min(q * 0.62, 0.036 * big), "ink"); } }
        for o in this.picked { if o != g.k && this.bond(o, g.k) > 0 { sign("heart", b.x + b.w - 0.044, b.y + 0.004, 0.04, 0.04, if this.bond(o, g.k) == 2 { "red" } else { "rose" }); break; } }
    }
    // What to carry
    let list = this.things(); let kinds = content("gear");
    if list.len() == 0 { text("Nothing to pack yet. Make gear at camp.", 0.5, 1.13, 0.036, "soft"); }
    for i in 0..list.len() {
        let b = thing_box(i, list.len()); let k = list[i][1]; let gear = list[i][0] == "pack";
        let on = if gear { this.packed.contains(k) } else { this.meal == k };
        rect(b.x, b.y, b.w, b.h, 0.024, if on { "gold" } else { "tile" });
        if gear { draw_gear(k, b.x + 0.008, b.y + 0.02, 0.07); let s = kinds[k].skill; draw_skill(s, b.x + 0.083, b.y + 0.014, 0.034); text("+" + this.gear_adds(k, kinds[k]), b.x + 0.1, b.y + 0.077, 0.042, "ink"); }
        else { draw_meal(k, b.x + 0.008, b.y + 0.02, 0.07); draw_skill(content("meals")[k].skill, b.x + 0.083, b.y + 0.014, 0.034); text("+2", b.x + 0.1, b.y + 0.077, 0.042, "ink"); }
        if on { sign("check", b.x + b.w - 0.034, b.y + b.h - 0.034, 0.036, 0.036, "good"); }
    }
    if this.picked.len() > 0 { let line = "Carrying " + this.packed.len() + " of " + this.pack_room(); if list.len() <= 7 { text(line, 0.5, 1.215, 0.032, "soft"); } }
    // The forecast
    rect(0.03, 1.305, 0.94, 0.135, 0.035, "light");
    if this.picked.len() < 2 { text(if this.free_goos() < 2 { "Two goos have to be home first" } else { "Pick two or three goos" }, 0.5, 1.372, 0.044, "soft"); }
    else {
        text_left("All the way", 0.055, 1.337, 0.036, "ink"); draw_pips(fc.sure, 0.3, 1.321, 0.43, if fc.sure >= 8 { "good" } else if fc.sure >= 5 { "gold" } else { "bad" }); text(if fc.sure == 10 { "Certain" } else { fc.sure + " in 10" }, 0.85, 1.338, 0.04, if fc.sure >= 5 { "good" } else { "bad" });
        text_left("Extra find", 0.055, 1.402, 0.036, "ink"); draw_pips(fc.extra, 0.3, 1.386, 0.43, "sky"); text(fc.extra + " in 10", 0.85, 1.403, 0.04, "soft");
    }
    draw_button(#{ x: 0.03, y: 1.455, w: 0.94, h: 0.115 }, "Send Them Off", "go", this.why_not() == "");
}

/* ---- Postcards ---- */

// Covers all but a window of the scene, as a card's edge does
fn window(x, y, w, h, color) { rect(-2.0, -0.6, 5.0, y + 0.6, 0.0, color); rect(-2.0, y + h, 5.0, 2.4 - y - h, 0.0, color); rect(-2.0, y - 0.01, x + 2.0, h + 0.02, 0.0, color); rect(x + w, y - 0.01, 3.0 - x - w, h + 0.02, 0.0, color); }
fn draw_team() {
    let t = this.teams[this.open]; let goos = content("goos"); let n = cards_in(t); let home = is_home(t);
    scene_view(0.4, 0.8, 8.0);
    this.draw_land(t.p, t.who, !home);
    window(0.075, 0.19, 0.85, 0.7, "#2a1f5a");
    top(t.p.name);
    frame(0.045, 0.16, 0.91, 0.76, 0.02, 0.034, "light");
    // How far along they are
    let part = min(t.gone * 1.0 / t.long, 1.0);
    if n == 0 {
        rect(0.045, 0.95, 0.91, 0.27, 0.04, "light");
        text("On their way", 0.5, 1.02, 0.056, "ink"); text("The first postcard comes in " + span(t.cards[0].at - t.gone), 0.5, 1.085, 0.04, "soft");
        bar(part, 0.12, 1.14, 0.76, 0.034, "good");
        text(if home { "They're home!" } else { "Home in " + span(home_guess(t)) }, 0.5, 1.29, 0.042, "light");
        return;
    }
    let c = t.cards[this.card]; let about = goos[c.who];
    // The stamp and its postmark
    rect(0.755, 0.2, 0.15, 0.17, 0.008, "light"); rect(0.767, 0.212, 0.126, 0.146, 0.006, about.color); face(c.who, 0.785, 0.24, 0.09, "joy", about);
    for k in 0..3 { ring(0.665 + k * 0.012, 0.27 + k * 0.012, 0.13 - k * 0.024, 0.13 - k * 0.024, 0.005, "#ffffffc0"); }
    let asks = c.ask >= 0 && c.picked < 0 && !home;
    rect(0.045, 0.94, 0.91, if asks { 0.31 } else { 0.4 }, 0.04, "light");
    text_box(c.says, 0.09, 0.965, 0.82, 0.17, 0.056, "ink");
    text_right("from " + about.name, 0.9, 1.175, 0.042, mix(about.color, "ink", 0.35));
    if asks {
        let q = content("choices")[c.ask];
        rect(0.06, 1.27, 0.4, 0.15, 0.04, "tile"); text(q.stay, 0.26, 1.345, fits(q.stay, 0.36, 0.042), "ink");
        rect(0.48, 1.27, 0.46, 0.15, 0.04, "go"); text(q.other, 0.71, 1.318, fits(q.other, 0.42, 0.042), "light"); let e = effect_of(q); text(e, 0.71, 1.375, fits(e, 0.42, 0.036), "light");
    } else {
        let line = if c.ask >= 0 { if c.picked == 1 { (if demo() { "The answer: " } else { "You said: " }) + content("choices")[c.ask].other } else { if demo() { "It was left to them, and they went on" } else { "You left it to them, and they went on" } } } else { "" };
        if c.ask >= 0 && c.picked == 0 { line = (if demo() { "The answer: " } else { "You said: " }) + content("choices")[c.ask].stay; }
        text(line, 0.5, 1.25, fits(line, 0.84, 0.036), "good"); bar(part, 0.12, 1.29, 0.76, 0.028, "good");
    }
    if this.card > 0 { rect(0.03, 1.45, 0.2, 0.11, 0.045, "#ffffff30"); sign("arrow", 0.1, 1.475, 0.06, 0.06, "light", 180); }
    if this.card < n - 1 { rect(0.77, 1.45, 0.2, 0.11, 0.045, "#ffffff30"); sign("arrow", 0.84, 1.475, 0.06, 0.06, "light"); }
    text(if home { "They're home!" } else { "Home in " + span(home_guess(t)) }, 0.5, 1.485, 0.044, "light"); text("Postcard " + (this.card + 1) + " of " + n, 0.5, 1.535, 0.032, "#c9c2ec");
}

/* ---- Home again ---- */

fn draw_home() {
    let u = this.unpack[this.at]; let goos = content("goos");
    camera(0, 4.4, 10.4, 0, 0.55, 1.0, 36); dusk_sky();
    camp_ground(); camp_things(this.won() + this.curios.len());
    for i in 0..this.tents() { let at = tent_at(i); solid_model(tent_model(i), #{ x: at[0], y: 0, z: at[1], turn: at[2], size: 1.12 }); }
    this.draw_fire(0.0, 0.0, 1.0);
    let who = this.picked; let n = who.len();
    for i in 0..n { person(who[i], (i - (n - 1) / 2.0) * 1.15, 0.05 + abs(wave(4.2, i)) * if u.what == "story" && !u.good { 0.03 } else { 0.2 }, 3.6 + (i % 2) * 0.3, 0.95, (i - 1) * -8, if u.what == "story" && !u.good { "sleepy" } else { "joy" }, goos[who[i]]); }
    // Their bag, open, and what comes out of it
    let g = grow("item " + this.at);
    if u.what != "story" {
        let s = 0.3 * g; let y = 0.33 - s / 2.0 + wave(1.6, 0) * 0.008;
        glow(0.14, 0.04, 0.72, 0.6, 0.5, "#ffe9a870"); if u.what == "find" { for k in 0..8 { let a = k * 0.785 + this.time * 0.3; line(0.5 + sin(a) * 0.2, 0.33 + cos(a) * 0.2, 0.5 + sin(a) * 0.27, 0.33 + cos(a) * 0.27, 0.014, "#ffe9a8a0"); } }
        switch u.what {
            "find" => { oval(0.5 - s * 0.62, y - s * 0.12, s * 1.24, s * 1.24, "#ffffffe8"); draw_find(u.find, 0.5 - s * 0.42, y + s * 0.08, s * 0.84); }
            "mats" => { let list = u.mats.keys(); let m = list.len(); for k in 0..m { let z = 0.5 + (k - (m - 1) / 2.0) * 0.3; oval(z - 0.125 * g, 0.33 - 0.125 * g, 0.25 * g, 0.25 * g, "#ffffffe8"); draw_mat(list[k], z - 0.08 * g, 0.24, 0.16 * g); rect(z - 0.06, 0.435, 0.12, 0.062, 0.03, "good"); text("+" + u.mats[list[k]], z, 0.468, 0.044, "light"); } }
            "meet" => face(u.k, 0.5 - s / 2.0, y, s, "joy", goos[u.k]),
            "level" => { face(u.k, 0.5 - s / 2.0, y, s, "joy", goos[u.k]); sign("star", 0.62, y - 0.02, 0.1 * g, 0.1 * g, "gold"); }
            "friends" => { face(u.a, 0.5 - s * 0.95, y + 0.02, s * 0.85, "joy", goos[u.a]); face(u.b, 0.5 + s * 0.1, y + 0.02, s * 0.85, "joy", goos[u.b]); sign("heart", 0.5 - 0.055 * g, y - 0.05 + wave(3.0, 1) * 0.01, 0.11 * g, 0.11 * g, "red"); }
            "worn" => { oval(0.5 - s * 0.62, y - s * 0.12, s * 1.24, s * 1.24, "#ffffffe8"); draw_gear(u.kind, 0.5 - s * 0.4, y + s * 0.1, s * 0.8); }
            "tent" => { triangle(0.5 - s * 0.6, y, s * 1.2, s * 0.95, ["canvas0", "canvas1", "canvas2"][this.tents() - 1]); triangle(0.5 - s * 0.2, y + s * 0.34, s * 0.4, s * 0.61, "dark"); }
            "land" => { oval(0.5 - s * 0.66, y - s * 0.16, s * 1.32, s * 1.32, paper(u.land)); doodle(u.land, 0, 0.45, 0.32, s * 0.55, 1); doodle(u.land, 8, 0.56, 0.37, s * 0.4, 2); }
            _ => { oval(0.5 - s * 0.62, y - s * 0.12, s * 1.24, s * 1.24, "#ffffffe8"); tube([[0.42, 0.4], [0.47, 0.32], [0.53, 0.36], [0.58, 0.26]], 0.022, "gold"); }
        }
    }
    rect(0.04, 1.1, 0.92, 0.46, 0.06, paint("shade")); rect(0.055, 1.115, 0.89, 0.43, 0.05, "panel");
    text(u.title, 0.5, 1.175, fits(u.title, 0.82, 0.062), if u.what == "story" && !u.good { "nervec" } else { "good" });
    text_box(u.says, 0.1, 1.215, 0.8, 0.14, 0.046, "ink");
    for k in 0..this.unpack.len() { plain_oval(0.5 - this.unpack.len() * 0.0125 + k * 0.025, 1.385, 0.015, 0.015, if k == this.at { "button" } else { "tile2" }); }
    draw_button(#{ x: 0.2, y: 1.43, w: 0.6, h: 0.1 }, if this.at < this.unpack.len() - 1 { "Next" } else { "Back to Camp" });
}

/* ---- Walks ---- */

fn draw_lands() {
    night_sheet(); top("Take a Walk");
    text("Pick a land, and bring home what grows there", 0.5, 0.24, 0.038, "light");
    for l in 0..5 {
        let y = 0.33 + l * 0.22; let on = this.land_open(l);
        rect(0.08, y, 0.84, 0.19, 0.05, if on { paper(l) } else { "#ffffff18" });
        if !on { text("A land not found yet", 0.5, y + 0.097, 0.042, "#b8b0dc"); continue; }
        for k in 0..3 { doodle(l, [0, 8, 3][k], 0.16 + k * 0.075, y + 0.1 + (k % 2) * 0.02, 0.095, k); }
        let ink = if l == 2 || l == 4 { "light" } else { "ink" };
        text_left(content("lands")[l].name, 0.38, y + 0.065, 0.05, ink);
        if l < 4 { let k = 0; for m in kinds_for(l) { draw_mat(m, 0.38 + k * 0.09, y + 0.1, 0.07); k += 1; } } else { text_left("Anything at all", 0.38, y + 0.13, 0.038, ink); }
    }
}
fn draw_walk() {
    let w = this.walk; let l = w.land; let goos = content("goos");
    draw_paper(l);
    for k in 0..26 { let side = if k % 2 == 0 { 0.035 + luck(k) * 0.05 } else { 0.965 - luck(k) * 0.05 }; doodle(l, (luck(k * 7) * 10.0).to_int(), side, 0.3 + k * 0.041, 0.075, k); }
    // Roads: dashes along a gentle bend, with a sun for each bit of daylight
    let road_ink = if l == 2 { "#ffffffb0" } else { "#5a4a86c0" };
    for r in -1..6 {
        for c in 0..if r < 0 { 1 } else { 3 } {
            let from = this.walk_place(r, c); let here = r == w.r && (r < 0 || c == w.c) && w.move == ();
            for road in if r < 0 { w.first } else { w.stops[r][c].roads } {
                let to = this.walk_place(r + 1, road[0]); let old = r < w.r;
                let bend = ((r * 7 + c * 3 + road[0] * 5 + 9) % 3 - 1) * 0.035;
                let ink = if here { "#ff8a3d" } else if old { fade(road_ink, 0.2) } else { road_ink };
                let steps = 7;
                for k in 1..steps { let t = k * 1.0 / steps; let u = t + 0.075; let bx = sin(t * 3.14) * bend; let bu = sin(u * 3.14) * bend; line(from[0] + (to[0] - from[0]) * t + bx, from[1] + (to[1] - from[1]) * t, from[0] + (to[0] - from[0]) * u + bu, from[1] + (to[1] - from[1]) * u, if here { 0.013 } else { 0.009 }, ink); }
                if old { continue; }
                let mx = (from[0] + to[0]) / 2.0 + bend; let my = (from[1] + to[1]) / 2.0; let n = road[1];
                rect(mx - 0.014 - n * 0.0125, my - 0.02, 0.028 + n * 0.025, 0.04, 0.02, "#1d1538d8");
                for k in 0..n { plain_oval(mx - n * 0.0125 + k * 0.025 + 0.0025, my - 0.01, 0.02, 0.02, "gold"); }
            }
        }
    }
    // Stops
    for r in 0..6 { for c in 0..3 {
        let s = w.stops[r][c]; let been = r <= w.r; let took = been && w.trail.len() > 0 && r <= w.r && ((r == w.r && c == w.c) || w.trail.contains([r, c]));
        let next = false; if r == w.r + 1 && w.move == () && !w.asks { for road in this.walk_roads() { if road[0] == c { next = road[1] <= w.light; } } }
        let q = if next { 0.108 + wave(3.0, c) * 0.004 } else { 0.094 };
        oval(s.x - q / 2.0, s.y - q / 2.0, q, q, if next { "button" } else { "#ffffffd8" }); oval(s.x - q * 0.42, s.y - q * 0.42, q * 0.84, q * 0.84, if took { "gold" } else if been { "tile2" } else { "light" });
        if took { continue; }
        let e = q * 0.6;
        switch s.kind {
            "good" => { draw_mat(s.g, s.x - e * 0.62, s.y - e * 0.55, e); oval(s.x + 0.012, s.y + 0.004, 0.044, 0.044, "good"); text("" + s.n, s.x + 0.034, s.y + 0.027, 0.036, "light"); }
            "gift" => { rect(s.x - e * 0.42, s.y - e * 0.26, e * 0.84, e * 0.66, 0.008, "rose"); rect(s.x - e * 0.09, s.y - e * 0.26, e * 0.18, e * 0.66, 0.0, "light"); rect(s.x - e * 0.5, s.y - e * 0.34, e, e * 0.2, 0.006, "red"); sign("heart", s.x - e * 0.2, s.y - e * 0.62, e * 0.4, e * 0.34, "red"); }
            "rest" => { sign("sun", s.x - e * 0.62, s.y - e * 0.55, e * 0.9, e * 0.9, "gold"); text("+2", s.x + 0.016, s.y + 0.022, 0.036, "ink"); }
            "ask" => { goo(#{ x: s.x - e * 0.5, y: s.y - e * 0.5, size: e, color: ["mint", "violet", "orange"][s.ask % 3], mood: "worried", loose: 0.4 }); oval(s.x + 0.014, s.y - 0.046, 0.036, 0.036, "bad"); text("?", s.x + 0.032, s.y - 0.027, 0.032, "light"); }
            _ => sign("flower", s.x - e * 0.5, s.y - e * 0.5, e, e, "rose")
        }
    } }
    // The flag at the end, and the camp at the start
    rect(0.488, 0.175, 0.016, 0.125, 0.006, "wood"); rect(0.5, 0.18 + wave(3.0, 0) * 0.002, 0.11, 0.064, 0.012, "red"); sign("star", 0.532, 0.187, 0.046, 0.046, "gold"); oval(0.455, 0.283, 0.08, 0.026, "#1d153850");
    triangle(0.42, 1.305, 0.16, 0.09, "canvas0"); triangle(0.475, 1.335, 0.05, 0.06, "dark");
    // You, with two friends behind
    let at = this.walk_place(w.r, w.c); let mood = "happy";
    if w.move != () { let a = this.walk_place(w.move[0], w.move[1]); let b = this.walk_place(w.move[2], w.move[3]); at = [a[0] + (b[0] - a[0]) * w.t, a[1] + (b[1] - a[1]) * w.t - abs(sin(w.t * 9.42)) * 0.025]; mood = "joy"; }
    if w.end == "" { for k in 0..w.pals.len() { face(w.pals[k], glide("pal x" + k, at[0] + if k == 0 { -0.085 } else { 0.03 }), glide("pal y" + k, at[1] - 0.03), 0.065, mood, goos[w.pals[k]]); } }
    goo(#{ name: "walker", x: at[0] - 0.05, y: at[1] - 0.075, size: 0.1, color: "hero", mood: if w.end == "dark" { "sleepy" } else { mood } });
    // Daylight, and how much the flag still takes
    top("");
    let need = if w.r > 5 || w.end != "" { 0 } else if w.r < 0 { let low = 99; for road in w.first { low = min(low, road[1] + w.need[0][road[0]]); } low } else if w.move != () { -1 } else { w.need[w.r][w.c] };
    rect(0.2, 0.03, 0.4, 0.1, 0.048, paint("shade")); sign("sun", 0.215, 0.044, 0.072, 0.072, "gold"); text_left("" + w.light, 0.3, 0.083, 0.062, "light");
    if need > 0 { text_left("Flag: " + need, 0.4, 0.084, 0.04, if need <= w.light { "#b8f0c0" } else { "#ffb0b0" }); }
    let k = 0; for g in kinds_for(l) { let x = 0.62 + k * 0.18; rect(x, 0.03, 0.17, 0.1, 0.045, paint("shade")); draw_mat(g, x + 0.015, 0.048, 0.064); text("" + (w.got[g] ?? 0), x + 0.122, 0.083, 0.05, "light"); k += 1; }
    if w.asks { let q = content("snags")[w.stops[w.r][w.c].ask]; rect(0.03, 1.25, 0.94, 0.33, 0.05, "panel"); text_box(q.says, 0.08, 1.27, 0.84, 0.12, 0.05, "ink"); draw_button(#{ x: 0.05, y: 1.43, w: 0.42, h: 0.13 }, "Walk On", paint("off"), true); rect(0.5, 1.43, 0.45, 0.13, 0.055, "go"); text(q.other, 0.725, 1.472, 0.042, "light"); text("1 daylight, 4 goods", 0.725, 1.522, 0.033, "light"); }
    else if w.end == "" && w.r < 0 { hint("Tap where to go. Suns are daylight.", 1.47); }
    else if w.end == "" { hint(if need > w.light { "Not enough daylight for the flag" } else { "Reach the flag before dark" }, 1.47); }
    if w.end == "dark" { rect(-2.0, -0.6, 5.0, 2.9, 0.0, "#140c3a90"); }
    if w.end != "" { let n = 0; for g in w.got.keys() { n += w.got[g]; } let card = #{ title: if w.end == "flag" { "A lovely walk!" } else { "Home by moonlight" }, good: true, goo: "hero", mood: if w.end == "flag" { "joy" } else { "sleepy" }, says: if w.end == "flag" { if demo() { counted(n, "thing") + " carried home" } else { "You carried " + counted(n, "thing") + " home" } } else { "Half of it fell out on the way: " + n + " left" } }; if w.end == "flag" { card.stars = w.stars; } draw_card(card, [["done", "Back to Camp"], ["more", "Again"]]); }
}

/* ---- Cooking ---- */

fn draw_stock(y) {
    let names = mats_order(); let list = []; for m in names { if this.mats[m] != () { list.push(m); } }
    let w = min(0.94 / list.len(), 0.16); let left = 0.5 - w * list.len() / 2.0;
    for k in 0..list.len() { let x = left + k * w; rect(x + 0.004, y, w - 0.008, 0.08, 0.026, "#ffffff28"); draw_mat(list[k], x + 0.008, y + 0.016, min(w * 0.44, 0.05)); text("" + this.mats[list[k]], x + w * 0.73, y + 0.043, min(w * 0.33, 0.042), "light"); }
}
fn draw_pot(y, color) {
    glow(0.05, y - 0.15, 0.9, 0.75, 0.5, "#ff9a4a60");
    for k in 0..6 { let up = (this.time * (0.9 + k * 0.1) + k * 0.31) % 1.0; let s = 0.12 * (1.0 - up * 0.6); sign("drop", 0.24 + k * 0.09 + wave(4.0, k) * 0.006, y + 0.47 - up * 0.12, s, s * 1.4, ["fire2", "fire1", "fire3"][k % 3]); }
    for a in [0.13, 0.8] { ring(a, y + 0.09, 0.08, 0.11, 0.022, "iron"); }
    rect(0.17, y + 0.03, 0.66, 0.42, 0.18, "iron");
    // (Light on its side, and the fire's below)
    glow(0.2, y + 0.24, 0.6, 0.24, 0.4, "#ff8a3a70"); plain_rect(0.215, y + 0.12, 0.035, 0.2, 0.017, fade("light", 0.16)); plain_rect(0.265, y + 0.12, 0.012, 0.12, 0.006, fade("light", 0.1));
    rect(0.14, y, 0.72, 0.085, 0.042, mix("iron", "light", 0.2));
    pool(0.18, y + 0.006, 0.64, 0.062, 0.03, color);
    for k in 0..5 { let t = (this.time * (0.5 + k * 0.07) + k * 0.21) % 1.0; let s = 0.03 + (k % 3) * 0.012; oval(0.25 + k * 0.11, y + 0.02 - t * 0.12, s, s, fade(color, 0.8 * (1.0 - t))); }
}
fn draw_cook() {
    night_sheet(); top("The Pot");
    this.draw_stock(0.165);
    let meals = content("meals"); let mats = content("mats");
    let tone = switch if this.cook == () { "" } else { this.cook.kind } { "buns" => "rose", "cakes" => "gold", "soup" => "glowcap", "cocoa" => "#9a6240", _ => "orange" };
    let y = if this.cook == () { 0.46 } else { 0.6 };
    this.draw_pot(y, tone);
    let k = this.goo_at_home("dumpling"); if k { face("dumpling", 0.72, y - 0.19, 0.16, "joy", content("goos").dumpling); }
    if this.cook == () {
        let i = 0;
        for m in ["buns", "cakes", "soup", "cocoa"] {
            let b = meal_box(i); let a = meals[m]; let have = this.mats[a.cost] ?? 0; let ok = have >= meal_need(); i += 1;
            rect(b.x, b.y, b.w, b.h, 0.045, if ok { "panel" } else { "#c9c1e8" });
            draw_meal(m, b.x + 0.02, b.y + 0.02, 0.125);
            text_left(a.name, b.x + 0.16, b.y + 0.05, fits(a.name, 0.27, 0.042), "ink");
            draw_skill(a.skill, b.x + 0.16, b.y + 0.083, 0.042); text_left("+2 on a trip", b.x + 0.21, b.y + 0.106, 0.034, "soft");
            rect(b.x + 0.02, b.y + 0.17, 0.2, 0.075, 0.03, if ok { "good" } else { "off" }); draw_mat(a.cost, b.x + 0.032, b.y + 0.18, 0.054); text("" + min(have, 99) + " of 3", b.x + 0.152, b.y + 0.209, 0.034, "light");
            text("Have " + (this.meals[m] ?? 0), b.x + 0.33, b.y + 0.21, 0.038, "ink");
        }
        return;
    }
    let c = this.cook;
    if c.done {
        for k in 0..c.made { let g = grow("dish " + k); draw_meal(c.kind, 0.5 - c.made * 0.12 + k * 0.24 + 0.02, 0.33, 0.2 * g); }
        text(if c.made == 3 { "Perfect! Three helpings" } else if c.made == 2 { "Tasty! Two helpings" } else { "A bit lumpy. One helping" }, 0.5, 1.29, 0.056, "light");
        draw_button(#{ x: 0.2, y: 1.4, w: 0.6, h: 0.14 }, "Into the Basket"); return;
    }
    // A slide with a spoon going to and fro. Stir while it's over the warm part
    rect(0.08, 1.17, 0.84, 0.11, 0.05, paint("shade"));
    let wide = this.zone_wide(); let from = max(c.zone - wide, 0.0); let to = min(c.zone + wide, 1.0);
    rect(0.1 + from * 0.8, 1.185, (to - from) * 0.8, 0.08, 0.035, "good"); sign("star", 0.1 + c.zone * 0.8 - 0.025, 1.2, 0.05, 0.05, "gold");
    let x = 0.1 + this.needle_at() * 0.8; rect(x - 0.011, 1.145, 0.022, 0.16, 0.01, "light"); oval(x - 0.03, 1.115, 0.06, 0.06, "gold");
    line(0.4 + this.needle_at() * 0.2, 0.36, 0.5, 0.67, 0.024, "wood"); 
    for k in 0..3 { oval(0.4 + k * 0.075, 1.075, 0.046, 0.046, if k < c.tries { "gold" } else { "#ffffff40" }); }
    draw_button(#{ x: 0.12, y: 1.36, w: 0.76, h: 0.18 }, "Stir!");
    if c.tries == 0 { hint("Stir while the spoon is over the green", 0.31); }
}
fn goo_at_home(k) { let i = this.place_in(k); i >= 0 && !this.goos[i].out }

/* ---- Gear ---- */

fn draw_gears() {
    night_sheet(); top("The Workbench");
    this.draw_stock(0.165);
    let kinds = content("gear"); let i = 0;
    for r in 0..4 { draw_skill(r, 0.06, 0.32 + r * 0.195, 0.1); text(skill_name(r), 0.11, 0.443 + r * 0.195, 0.03, "light"); }
    for k in gear_order() {
        let b = gear_box(i); i += 1; let g = this.gear[k]; let on = this.sel == k; let can = this.can_pay(this.cost_of(k));
        rect(b.x, b.y, b.w, b.h, 0.035, if on { "gold" } else if g != () { "panel" } else { "#a79fd0" });
        if on { rect(b.x + 0.008, b.y + 0.008, b.w - 0.016, b.h - 0.016, 0.029, "#fff2c4"); }
        draw_gear(k, b.x + 0.065, b.y + 0.014, 0.115);
        text("+" + kinds[k].adds, b.x + 0.21, b.y + 0.045, 0.042, "ink");
        if g != () { for j in 0..g.n { oval(b.x + 0.015, b.y + 0.018 + j * 0.034, 0.027, 0.027, "good"); } }
        if can && (g == () || g.n < 3) { oval(b.x + b.w - 0.052, b.y + 0.075, 0.042, 0.042, "good"); plain_rect(b.x + b.w - 0.042, b.y + 0.093, 0.022, 0.006, "light"); plain_rect(b.x + b.w - 0.034, b.y + 0.085, 0.006, 0.022, "light"); }
        text(kinds[k].name, b.x + b.w / 2.0, b.y + 0.155, fits(kinds[k].name, b.w - 0.02, 0.034), "ink");
        if g != () && g.wear > 0 { for j in 0..3 { plain_oval(b.x + 0.04 + j * 0.02 + 0.145, b.y + 0.122, 0.013, 0.013, if j < g.wear { "bad" } else { "tile2" }); } }
    }
    rect(0.03, 1.085, 0.94, 0.49, 0.05, "panel");
    if this.stitch >= 0 {
        text("Mend it: follow the holes with your needle", 0.5, 1.12, 0.036, "soft");
        for i in 0..6 { let a = stitch_at(i); if i > 0 && i < this.stitch + 0 { let b = stitch_at(i - 1); line(b[0], b[1], a[0], a[1], 0.014, "red"); } }
        for i in 0..6 { let a = stitch_at(i); let now = i == this.stitch; let q = if now { 0.082 + wave(4.0, 0) * 0.006 } else { 0.05 }; oval(a[0] - q / 2.0, a[1] - q / 2.0, q, q, if i < this.stitch { "red" } else if now { "gold" } else { "tile2" }); if now { oval(a[0] - 0.014, a[1] - 0.014, 0.028, 0.028, "ink"); } }
        draw_gear(this.sel, 0.42, 1.4, 0.15);
        return;
    }
    if this.sel == "" { text("Pick something to make or mend", 0.5, 1.3, 0.044, "soft"); text("Each goo carries one thing", 0.5, 1.365, 0.036, "soft"); return; }
    let a = kinds[this.sel]; let g = this.gear[this.sel];
    draw_gear(this.sel, 0.06, 1.11, 0.14);
    text_left(a.name, 0.23, 1.14, 0.052, "ink");
    let worn = g != () && g.wear >= 3;
    let line = "+" + a.adds + " " + skill_name(a.skill).to_lower() + if g == () { "" } else if worn { ". Worn out: helps 1 less" } else { (if demo() { ". At camp: " } else { ". You have " }) + g.n }; text_left(line, 0.23, 1.2, fits(line, 0.7, 0.038), if worn { "bad" } else { "soft" });
    let full = g != () && g.n >= 3;
    if !full {
        let cost = this.cost_of(this.sel); let x = 0.07;
        for m in cost.keys() { let have = this.mats[m] ?? 0; let ok = have >= cost[m]; rect(x, 1.285, 0.42, 0.11, 0.035, if ok { "#cdeed2" } else { "tile" }); draw_mat(m, x + 0.015, 1.298, 0.08); text_left(min(have, 999) + " of " + cost[m], x + 0.11, 1.342, 0.044, if ok { "good" } else { "ink" }); if ok { sign("check", x + 0.35, 1.315, 0.05, 0.05, "good"); } x += 0.44; }
        draw_button(#{ x: 0.5, y: 1.43, w: 0.46, h: 0.13 }, if g == () { "Make It" } else { "Make Another" }, "button", this.can_pay(cost));
    } else { text("Three is plenty", 0.73, 1.495, 0.042, "soft"); }
    if g != () && g.wear > 0 { draw_button(#{ x: 0.04, y: 1.43, w: 0.43, h: 0.13 }, "Mend", "go", true); } else if g != () { text("Good as new", 0.25, 1.495, 0.042, "good"); }
}

/* ---- The shelf ---- */

fn draw_shelf() {
    night_sheet(); top(if this.page == 0 { "The Shelf" } else { "From Beyond" });
    let list = this.shelf_list(); let have = 0; for f in list { if f != () { have += 1; } }
    if this.keeps.len() > 0 { rect(0.66, 0.03, 0.31, 0.1, 0.048, "button"); text(if this.page == 0 { "Beyond" } else { "First Shelf" }, 0.815, 0.082, 0.044, "light"); }
    else { rect(0.72, 0.03, 0.25, 0.1, 0.048, paint("shade")); text(have + " of 42", 0.845, 0.082, 0.046, "light"); }
    for r in 0..7 { rect(0.03, 0.3 + r * 0.163, 0.94, 0.026, 0.012, "#c9b8ffb0"); rect(0.03, 0.165 + r * 0.163, 0.94, 0.137, 0.02, "#ffffff10"); }
    for i in 0..list.len() {
        let b = shelf_box(i); let f = list[i];
        if f == () { oval(b.x + 0.03, b.y + 0.03, 0.086, 0.086, "#ffffff14"); text("?", b.x + 0.073, b.y + 0.075, 0.05, "#ffffff50"); continue; }
        let on = this.sel == "" + i; if on { glow(b.x - 0.02, b.y - 0.02, 0.18, 0.18, 0.4, "#ffe08a"); }
        draw_find(f, b.x + 0.022, b.y + 0.014 - if on { abs(wave(3.0, 0)) * 0.012 } else { 0.0 }, 0.104);
    }
    rect(0.03, 1.36, 0.94, 0.21, 0.045, "panel");
    let at = if this.sel == "" { -1 } else { parse_int(this.sel) };
    if at >= 0 && at < list.len() && list[at] != () { let f = list[at]; draw_find(f, 0.06, 1.39, 0.15); text_left(f[0], 0.24, 1.42, fits(f[0], 0.7, 0.052), "ink"); text_left(f[3], 0.24, 1.505, fits(f[3], 0.7, 0.04), "soft"); }
    else { text(if have == 0 { "What your teams find is kept here" } else { "Tap a find to look closer" }, 0.5, 1.468, 0.044, "soft"); }
}

/* ---- Everyone ---- */

fn draw_goos() {
    night_sheet(); top(if demo() { "The Explorers" } else { "Your Explorers" });
    let goos = content("goos"); let order = content("order");
    rect(0.72, 0.03, 0.25, 0.1, 0.048, paint("shade")); text(this.goos.len() + " of 12", 0.845, 0.082, 0.046, "light");
    for i in 0..12 {
        let b = face_box(i); 
        if i >= this.goos.len() { rect(b.x, b.y, b.w, b.h, 0.035, "#ffffff16"); goo(#{ x: b.x + 0.05, y: b.y + 0.035, size: 0.115, color: "#6a5aa8", mood: "none", loose: 0.3 }); text("?", b.x + b.w / 2.0, b.y + 0.1, 0.06, "#c9c2ec"); text("Not met", b.x + b.w / 2.0, b.y + 0.185, 0.034, "#c9c2ec"); continue; }
        let g = this.goos[i]; let a = goos[g.k]; let on = this.sel == g.k;
        rect(b.x, b.y, b.w, b.h, 0.035, if on { "gold" } else { "panel" });
        face(g.k, b.x + 0.047, b.y + 0.033, 0.12, if on { "joy" } else if g.out { "asleep" } else { "happy" }, a);
        text(a.name, b.x + b.w / 2.0, b.y + 0.188, fits(a.name, b.w - 0.02, 0.038), "ink");
        rect(b.x + 0.01, b.y + 0.012, 0.045, 0.045, 0.022, "nervec"); text("" + level_of(g.xp), b.x + 0.0325, b.y + 0.036, 0.034, "light");
    }
    rect(0.03, 0.9, 0.94, 0.67, 0.05, "panel");
    if this.sel == "" { text("Tap a goo to get to know them", 0.5, 1.22, 0.046, "soft"); return; }
    let a = goos[this.sel]; let g = this.goos[this.place_in(this.sel)]; let traits = content("traits");
    text_left(a.name, 0.07, 0.95, 0.058, "ink"); text_right(if g.out { "Out on a trip" } else { g.trips + if g.trips == 1 { " trip" } else { " trips" } }, 0.93, 0.95, 0.038, "soft");
    text_left(a.about, 0.07, 1.007, fits(a.about, 0.86, 0.037), "soft");
    let s = skills_of(a, g.xp);
    for i in 0..4 { let x = 0.06 + i * 0.222; rect(x, 1.04, 0.212, 0.095, 0.03, if s[i] > 0 { "tile" } else { "#ebe6fb" }); draw_skill(i, x + 0.014, 1.055, 0.062); text_left("" + s[i], x + 0.095, 1.079, 0.05, "ink"); text_left(skill_name(i), x + 0.095, 1.116, 0.024, "soft"); }
    for i in 0..2 { let q = traits[a.traits[i]]; let y = 1.153 + i * 0.105; rect(0.06, y, 0.88, 0.095, 0.03, "#fff2c4"); text_left(q[0], 0.085, y + 0.032, 0.039, "ink"); text_left(q[1], 0.085, y + 0.071, fits(q[1], 0.83, 0.032), "soft"); }
    // Friends
    let list = []; for o in this.goos { let n = this.bond(this.sel, o.k); if o.k != this.sel && n > 0 { list.push([o.k, n]); } }
    if list.len() == 0 { text("No close friends yet. Four trips together does it.", 0.5, 1.46, 0.035, "soft"); }
    else { text_left("Friends", 0.07, 1.46, 0.038, "ink"); for i in 0..min(list.len(), 7) { let x = 0.23 + i * 0.1; face(list[i][0], x, 1.405, 0.085, "happy", goos[list[i][0]]); sign("heart", x + 0.055, 1.475, 0.036, 0.036, if list[i][1] == 2 { "red" } else { "rose" }); if list[i][1] == 2 { sign("heart", x + 0.025, 1.482, 0.03, 0.03, "red"); } } }
    let lv = level_of(g.xp); let steps = [0, 3, 7, 13, 21, 32];
    if lv < 6 { bar((g.xp - steps[lv - 1]) * 1.0 / (steps[lv] - steps[lv - 1]), 0.24, 1.528, 0.62, 0.024, "nervec"); text_left("Level " + lv, 0.07, 1.54, 0.034, "soft"); } else { text("As wise as they come", 0.5, 1.54, 0.034, "good"); }
}
