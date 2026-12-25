// Deck of Goos: climb the King's castle, fifteen floors in three wings, with a deck of cards that gets better on the way.
// `mode` is what's on the screen: home, doors, battle, prize (a card to choose), charms (one of three), shop, rest, odd (somebody
// with something to choose), pick (a card of your deck to improve, take out, or copy), fallen, landing, and won. `over_it` is a page that
// lies over it: "deck" or "book". `run` is the climb you're on, and `known` what stays when it ends. Home, a climb
// waits: `paused` is the mode it goes on in.
//
// A card is its name in the game's content, with a + when it's improved. What it does is a list, `fx`, of things such as ["hit", 6],
// which do_card() plays and words_of() tells. In a battle, a card in `hand`, `pile`, or `heap` is [name, size, number]: two alike of
// one size squish into one of the next size, which does twice as much for the rest of the battle. `number` is only its own for gliding.
// A foe has a `cycle` of plans in the same words, and its `plan` is always shown before it's done.

fn start(puzzle) {
    #{ mode: "home", over_it: "", told: [], talk: [], said: 0, quiet: 0.0, wait: 0.0, chosen: "", look_at: "",
       known: #{ sparks: 0, best: 0, wins: 0, crown: 0, crown_at: 0, bag: 0, falls: 0 },
       run: (), b: (), prize: (), doors: [], stall: [], odd: (), pick: (), kind: "", gift: "none", lost: 0, paused: "" }
}
fn theme() { #{ button: "blue" } }

/* ---- Cards ---- */
fn is_better(c) { c.ends_with("+") }
fn plain_name(c) { if is_better(c) { c.sub_string(0, c.len() - 1) } else { c } }
fn card_of(c) {
    let d = content("card " + plain_name(c));
    if is_better(c) { d.fx = d.up; if d.upcost != () { d.cost = d.upcost; } d.name += "+"; }
    d
}
fn times_of(size) { [1, 1, 2, 4, 8, 16][min(size, 5)] }
fn has_fx(d, kind) { for f in d.fx { if f[0] == kind { return true; } } false }
fn needs_foe(d) { for f in d.fx { if ["hit", "bump", "rush", "party", "goop", "sleepy", "tickle", "double"].contains(f[0]) { return true; } } false }
fn sign_of(kind) { switch kind { "hit" | "all" | "bump" | "rush" | "party" | "grow" => "bolt", "bubble" | "guard" | "nest" | "keep" => "shield", "goop" | "goopall" | "double" | "mist" => "petal", "sleepy" | "sleepyall" | "nap" => "moon", "tickle" | "tickleall" => "flower", "mend" => "heart", "pep" => "sun", "thorns" => "leaf", "drops" => "drop", "junk" => "cloud", _ => "star" } }
fn color_of(kind) { switch sign_of(kind) { "bolt" => "hit", "shield" => "guard", "petal" => "goop", "moon" => "sleep", "flower" => "tickle", "heart" => "heart", "sun" => "gold", "leaf" => "thorn", "drop" => "drop", _ => "odd" } }
// How much a part of a card does at a size, before pep and the rest
fn much(f, size) {
    if ["hit", "all", "bubble", "goop", "goopall", "mend", "pep", "thorns", "bump", "grow", "rush", "nest", "mist", "party"].contains(f[0]) { f[1] * times_of(size) } else { (f[1] ?? 1) + size - 1 }
}
// What a hit of yours comes to now. In a battle, pep and sleepiness count
fn hit_now(n) { if this.mode != "battle" { return n; } let y = this.b.you; n += y.pep; if y.sleepy > 0 { n = n * 2 / 3; } max(n, 0) }
fn words_of(d, size, number) {
    let all = [];
    for f in d.fx {
        let n = much(f, size); let turns = if n == 1 { " turn" } else { " turns" };
        all.push(switch f[0] {
            "hit" => "Hit " + this.hit_now(n + this.grown(number)) + if f.len() > 2 { ", " + counted(f[2], "time") } else { "" },
            "all" => "Hit everyone for " + this.hit_now(n),
            "bump" => "Hit as hard as your bubble" + (if n > 1 { ", times " + n } else { "" }) + (if this.mode == "battle" { " (" + this.hit_now(this.b.you.bubble * n) + ")" } else { "" }),
            "rush" => "Hit " + n + " for each card you play this turn" + (if this.mode == "battle" { " (" + this.hit_now((this.b.played + 1) * n) + ")" } else { "" }),
            "party" => "Hit " + n + " for each squish in this battle" + (if this.mode == "battle" { " (" + this.hit_now(this.b.squishes * n) + ")" } else { "" }),
            "grow" => "Hits " + n + " harder each time you play it",
            "bubble" => "+" + n + " bubble",
            "keep" => "Your bubble lasts into the next turn",
            "draw" => if n == 1 { "Take a card" } else { "Take " + counted(n, "card") },
            "drops" => if n == 1 { "+1 drop" } else { "+" + counted(n, "drop") },
            "sleepy" => "Make it sleepy for " + n + turns,
            "sleepyall" => "Make everyone sleepy for " + n + turns,
            "tickle" => "Tickle it for " + n + turns,
            "tickleall" => "Tickle everyone for " + n + turns,
            "goop" => "Put " + n + " goop on it",
            "goopall" => "Put " + n + " goop on everyone",
            "double" => "Doubles the goop on it",
            "mend" => "Mend " + counted(n, "heart"),
            "pep" => "+" + n + " pep: every hit does that much more",
            "thorns" => "+" + n + " thorns: whoever hits you takes that much",
            "nest" => "+" + n + " bubble at the start of each turn",
            "spring" => if n == 1 { "One more card each turn" } else { n + " more cards each turn" },
            "mist" => "+" + n + " goop on everyone each turn",
            "twin" => "Puts a copy of the last card you played in your hand",
            "extra" => "One more squish this turn",
            "sweep" => "Does nothing. Playing it sweeps it away",
            _ => f[0]
        });
    }
    let words = ""; for w in all { words += w + ". "; }
    if d.once == true { words += "Once a battle."; }
    words.trim();
    words
}
fn grown(number) { if this.mode != "battle" || number < 0 { 0 } else { this.b.grown["" + number] ?? 0 } }

/* ---- What you know, and the climb ---- */
fn opened(kind) { let all = []; for one in content("opens") { if one[0] <= this.known.sparks && one[1] == kind { all.push(one[2]); } } all }
fn next_open() { for one in content("opens") { if one[0] > this.known.sparks { return one; } } () }
fn bags() { let all = [0]; for n in this.opened("bag") { all.push(n); } all }
fn has(charm) { this.run != () && this.run.charms.contains(charm) }
fn wing() { min((this.run.floor - 1) / 5, 2) }
fn wing_name(n) { ["The Cellars", "The Great Halls", "The High Towers"][n] }
fn new_climb() {
    let bag = content("bags")[this.known.bag];
    this.run = #{ bag: this.known.bag, crown: this.known.crown_at, floor: 1, hp: 60, most: 60, coins: 40, deck: bag.deck, charms: [], falls: 0, squished: 0, cheered: 0, tidy: 0 };
    this.b = ();
    this.gain_charm(bag.charm);
    this.tell("start");
    this.open_doors();
}
fn mend(n) { let was = this.run.hp; this.run.hp = limit(this.run.hp + n, 1, this.run.most).to_int(); this.run.hp - was }
fn gain_charm(id) {
    this.run.charms.push(id);
    let d = content("charm " + id);
    if d.most != () { this.run.most += d.most; this.run.hp += d.most; }
}
// A charm you don't have, or () when you have them all
fn some_charms(count) {
    let all = []; for id in content("charms") + this.opened("charm") { if !this.run.charms.contains(id) { all.push(id); } }
    all = shuffled(all);
    if all.len() > count { all.truncate(count); }
    all
}
fn some_cards(count, luck_too) {
    let all = [];
    for id in content("cards") + this.opened("card") {
        let rare = content("card " + id).rare ?? 1;
        // (Rare ones are more likely higher up)
        let tickets = [0, 6, 3 + this.wing(), 1 + this.wing()][rare];
        for n in 0..tickets { all.push(id); }
    }
    let out = [];
    while out.len() < count { let id = pick(all); let taken = false; for o in out { if plain_name(o) == id { taken = true; } } if !taken { out.push(id + if random(100) < luck_too + this.wing() * 8 { "+" } else { "" }); } }
    out
}

/* ---- Doors ---- */
fn open_doors() {
    this.mode = "doors"; this.b = (); this.chosen = "";
    let step = (this.run.floor - 1) % 5; let w = this.wing();
    if step == 4 { this.doors = [#{ kind: "keeper", foes: [["cook"], ["clock"], ["king"]][w] }]; if w == 2 { this.tell("king"); } return; }
    let groups = shuffled(content("groups")[w].easy.filter(|g| step > 0 || g.len() < 3));
    let gifts = shuffled(["coins", "heart", "none"]);
    let fight = #{ kind: "fight", foes: groups[0], gift: gifts[0] };
    this.doors = switch step {
        0 => [fight, #{ kind: "fight", foes: groups[1], gift: gifts[1] }],
        1 => [fight, #{ kind: "odd" }],
        2 => [fight, #{ kind: "hard", foes: pick(content("groups")[w].hard) }, #{ kind: "shop" }],
        _ => [fight, #{ kind: "odd" }, #{ kind: "rest" }]
    };
    if step == 1 && this.has("lantern") { this.doors.push(#{ kind: "shop" }); }
}
fn door_title(d) { switch d.kind { "fight" => "A battle", "hard" => "A hard battle", "keeper" => ["The Cook", "The Clock", "The King"][this.wing()], "shop" => "A stall", "rest" => "A warm fire", _ => "Somebody" } }
fn door_says(d) {
    if d.foes != () {
        let names = []; for f in d.foes { let name = content("foe " + f).name; if !names.contains(name) { names.push(name); } }
        let words = ""; for i in 0..names.len() { let n = 0; for f in d.foes { if content("foe " + f).name == names[i] { n += 1; } } words += (if i > 0 { " and " } else { "" }) + (if n > 1 { n + " " + names[i] + "s" } else { names[i] }); }
        return words;
    }
    switch d.kind { "shop" => if demo() { "Spend buttons" } else { "Spend your buttons" }, "rest" => "Mend, or improve a card", _ => "Who could it be?" }
}
fn door_gift(d) { switch d.kind { "hard" => "+ a charm", "keeper" => if this.run.floor < 15 { "+ a charm" } else { "" }, "fight" => switch d.gift { "coins" => "+ 15 buttons", "heart" => "+ 8 hearts", _ => "" }, _ => "" } }
fn go_in(i) {
    let d = this.doors[i];
    sound("door");
    this.gift = d.gift ?? "none"; this.kind = d.kind;
    switch d.kind {
        "shop" => { this.fill_stall(); this.mode = "shop"; this.chosen = ""; }
        "rest" => { this.mode = "rest"; }
        "odd" => { let all = content("odds"); this.odd = random(all.len()); this.mode = "odd"; }
        _ => this.begin_battle(d.foes)
    }
}
fn next_floor() {
    if this.run.floor % 5 == 0 { this.mode = "landing"; this.run.hp = this.run.most; this.run.floor += 1; this.known.best = max(this.known.best, this.run.floor - 1); sound("won"); this.tell("landing" + this.wing()); return; }
    this.run.floor += 1;
    this.known.best = max(this.known.best, this.run.floor - 1);
    this.open_doors();
}

/* ---- Battles ---- */
fn begin_battle(kinds) {
    // (Crowns give foes more hearts, and every second one a stronger hit. The first and third give the most hearts, so each is harder than the last)
    let foes = []; let more = [0, 22, 18, 32, 34, 46][limit(this.run.crown, 0, 5)] + ((this.run.floor - 1) % 5) * 4;
    for i in 0..kinds.len() {
        let d = content("foe " + kinds[i]); let hp = d.hp * (100 + more) / 100 + random(3);
        foes.push(#{ k: kinds[i], hp: hp, most: hp, bubble: d.bubble ?? 0, pep: this.run.crown / 2, thorns: d.thorns ?? 0, sleepy: 0, tickle: 0, goop: 0, at: if d.first == 1 { 0 } else { random(d.cycle.len()) }, plan: [], hurt: 0.0 });
    }
    // (Two of a kind don't do the same thing at the same time)
    for i in 1..foes.len() { if foes[i].k == foes[i - 1].k { foes[i].at = foes[i - 1].at + 1; } }
    let pile = []; let n = 0; for c in this.run.deck { pile.push([c, 1, n]); n += 1; }
    this.b = #{ foes: foes, pile: shuffled(pile), hand: [], heap: [], next: n, turn: 0, drops: 0, played: 0, squishes: 0, squish_left: 1, grown: #{}, last: [], phase: "you", aim: 0, pick: -1, act: (), t: 0.0, line: [], ouch: 0.0,
        you: #{ bubble: 0, pep: if this.has("pepper") { 1 } else { 0 }, thorns: if this.has("twig") { 2 } else { 0 }, sleepy: 0, tickle: 0, goop: 0, nest: 0, spring: 0, mist: 0, keep: false } };
    if this.has("bell") { for i in 0..foes.len() { this.b.foes[i].tickle = 1; } }
    this.mode = "battle";
    this.tell("battle");
    this.new_turn();
}
fn up_foes() { let all = []; for i in 0..this.b.foes.len() { if this.b.foes[i].hp > 0 { all.push(i); } } all }
fn new_turn() {
    let b = this.b;
    b.turn += 1; b.phase = "you"; b.played = 0; b.squish_left = if this.has("mitten") { 2 } else { 1 }; b.pick = -1; b.act = ();
    b.drops = 3 + if b.turn == 1 && this.has("crown") { 1 } else { 0 };
    if b.you.keep { b.you.keep = false; } else { b.you.bubble = if this.has("cork") { min(b.you.bubble, 6) } else { 0 }; }
    if b.turn == 1 && this.has("thimble") { b.you.bubble += 8; }
    b.you.bubble += b.you.nest;
    for i in 0..b.foes.len() {
        let f = b.foes[i]; let d = content("foe " + f.k);
        if f.hp <= 0 { continue; }
        f.plan = d.cycle[f.at % d.cycle.len()]; f.at += 1;
        // (After ten turns the gloom gathers, so no battle goes on forever)
        if b.turn > 10 { f.pep += 2; }
        if b.you.mist > 0 { f.goop += b.you.mist; }
        b.foes[i] = f;
    }
    this.b = b;
    if b.you.goop > 0 { this.hurt_you(b.you.goop, true); this.b.you.goop -= 1; if this.run.hp <= 0 { return; } }
    this.take(5 + b.you.spring + if b.turn == 1 && this.has("button") { 2 } else { 0 });
    this.aim_somewhere();
}
fn aim_somewhere() { if this.b.foes[this.b.aim].hp <= 0 { let up = this.up_foes(); if up.len() > 0 { this.b.aim = up[0]; } } }
fn take(count) {
    for n in 0..count {
        if this.b.hand.len() >= 10 { return; }
        if this.b.pile.len() == 0 { if this.b.heap.len() == 0 { return; } this.b.pile = shuffled(this.b.heap); this.b.heap = []; }
        this.b.hand.push(this.b.pile.pop());
    }
    sound("draw");
}
fn foe_spot(i) { let p = this.place_of(i); this.look_battle(); on_screen(p[0], p[1] * 0.6, p[2]) }
fn say_at(i, words, color) { let s = if i < 0 { #{ x: 0.25, y: 0.7 } } else { this.foe_spot(i) }; if s != () { rise(words, limit(s.x, 0.14, 0.86), s.y, 0.06, color); } }
// A foe takes this much. Goop goes past its bubble
fn hurt_foe(i, n, past) {
    let f = this.b.foes[i];
    if f.hp <= 0 { return; }
    if !past { let stop = min(f.bubble, n); f.bubble -= stop; n -= stop; }
    f.hp = max(f.hp - n, 0); f.hurt = 1.0;
    this.b.foes[i] = f;
    this.say_at(i, if n > 0 { "-" + n } else { "Blocked" }, if past { "goop" } else if n > 0 { "light" } else { "guard" });
    if f.hp == 0 {
        this.run.cheered += 1; sound("cheer");
        let s = this.foe_spot(i); if s != () { burst(s.x, s.y, "gold", 16); }
        if this.has("acorn") { this.mend(2); }
    }
    this.aim_somewhere();
}
fn hit_foe(i, n) {
    if this.b.foes[i].hp <= 0 { return; }
    n = this.hit_now(n);
    if this.b.foes[i].tickle > 0 { n = n * 3 / 2; }
    this.hurt_foe(i, n, false);
    if this.b.foes[i].thorns > 0 { this.hurt_you(this.b.foes[i].thorns, false); }
}
fn hurt_you(n, past) {
    if !past { let stop = min(this.b.you.bubble, n); this.b.you.bubble -= stop; n -= stop; }
    if n > 0 { this.run.hp = max(this.run.hp - n, 0); this.b.ouch = 1.0; this.say_at(-1, "-" + n, "hit"); sound("ouch"); } else { this.say_at(-1, "Blocked", "guard"); sound("block"); }
    if this.run.hp == 0 && this.b.phase != "lost" { this.b.phase = "lost"; this.b.line = []; this.wait = 0.9; }
}
// All that a card does, at a foe
fn do_card(d, size, number, at) {
    for f in d.fx {
        let n = much(f, size); let y = this.b.you;
        switch f[0] {
            "hit" => { for k in 0..(if f.len() > 2 { f[2] } else { 1 }) { this.hit_foe(at, n + this.grown(number)); } }
            "all" => { for i in this.up_foes() { this.hit_foe(i, n); } }
            "bump" => this.hit_foe(at, y.bubble * n),
            "rush" => this.hit_foe(at, (this.b.played + 1) * n),
            "party" => this.hit_foe(at, this.b.squishes * n),
            "grow" => { this.b.grown["" + number] = this.grown(number) + n; }
            "bubble" => { this.b.you.bubble += n; }
            "keep" => { this.b.you.keep = true; }
            "draw" => this.take(n),
            "drops" => { this.b.drops += n; }
            "sleepy" => { this.b.foes[at].sleepy += n; }
            "sleepyall" => { for i in this.up_foes() { this.b.foes[i].sleepy += n; } }
            "tickle" => { this.b.foes[at].tickle += n; }
            "tickleall" => { for i in this.up_foes() { this.b.foes[i].tickle += n; } }
            "goop" => { this.b.foes[at].goop += n + if this.has("boots") { 1 } else { 0 }; }
            "goopall" => { for i in this.up_foes() { this.b.foes[i].goop += n + if this.has("boots") { 1 } else { 0 }; } }
            "double" => { this.b.foes[at].goop *= 1 + n; }
            "mend" => { this.mend(n); this.say_at(-1, "+" + n, "heart"); }
            "pep" => { this.b.you.pep += n; }
            "thorns" => { this.b.you.thorns += n; }
            "nest" => { this.b.you.nest += n; }
            "spring" => { this.b.you.spring += n; }
            "mist" => { this.b.you.mist += n; }
            "twin" => if this.b.last.len() > 0 { for k in 0..n { if this.b.hand.len() < 10 { this.b.hand.push([this.b.last[0], this.b.last[1], this.b.next]); this.b.next += 1; } } }
            "extra" => { this.b.squish_left += 1; }
            _ => {}
        }
        if this.b.phase == "lost" { return; }
    }
}
fn can_afford(i) { card_of(this.b.hand[i][0]).cost <= this.b.drops }
fn play_card(i, at) {
    let card = this.b.hand[i]; let d = card_of(card[0]);
    if d.cost > this.b.drops { sound("no"); this.say_at(-1, "Not enough drops", "drop"); return; }
    this.b.drops -= d.cost; this.b.hand.remove(i); this.b.pick = -1;
    this.b.act = #{ who: -1, at: at, hit: needs_foe(d) }; this.b.t = 0.0;
    sound(if has_fx(d, "hit") || has_fx(d, "all") || has_fx(d, "bump") || has_fx(d, "rush") || has_fx(d, "party") { "hit" } else { "cast" });
    this.do_card(d, card[1], card[2], at);
    if card[0] != "grumble" && !has_fx(d, "twin") { this.b.last = card; }
    this.b.played += 1;
    if d.once != true { this.b.heap.push(card); }
    if this.has("drum") && this.b.played % 4 == 0 { for i in this.up_foes() { this.hurt_foe(i, 5, false); } }
    if this.b.phase == "you" && this.up_foes().len() == 0 { this.win_battle(); }
}
fn alike(i, j) { let a = this.b.hand[i]; let c = this.b.hand[j]; i != j && a[0] == c[0] && a[1] == c[1] && a[1] < 5 && a[0] != "grumble" }
fn can_squish(i, j) { this.b.squish_left > 0 && this.alike(i, j) }
fn squish(i, j) {
    let a = this.b.hand[i]; let into = this.b.hand[j];
    this.b.hand[j] = [into[0], into[1] + 1, into[2]];
    let both = this.grown(a[2]) + this.grown(into[2]); if both > 0 { this.b.grown["" + into[2]] = both; }
    this.b.hand.remove(i);
    this.b.squish_left -= 1; this.b.squishes += 1; this.run.squished += 1; this.b.pick = if i < j { j - 1 } else { j };
    let p = this.hand_places()[this.b.pick]; burst(p.x + p.w / 2.0, p.y + 0.1, "gold", 16); rise("Squish!", 0.5, 1.0, 0.075, "gold");
    sound("squish");
    if this.has("sponge") { this.b.you.bubble += 4; }
    if this.has("magnet") { this.take(1); }
}
fn end_turn() {
    this.b.pick = -1; this.b.phase = "foes"; this.b.act = (); this.b.t = 0.0; sound("tap");
    for card in this.b.hand { this.b.heap.push(card); }
    this.b.hand = [];
    this.b.you.sleepy = max(this.b.you.sleepy - 1, 0); this.b.you.tickle = max(this.b.you.tickle - 1, 0);
    this.b.line = this.up_foes(); this.wait = 0.25;
}
fn foe_hits(f, n) { n += f.pep; if f.sleepy > 0 { n = n * 2 / 3; } if this.b.you.tickle > 0 { n = n * 3 / 2; } n }
fn foe_does(i) {
    this.b.foes[i].bubble = content("foe " + this.b.foes[i].k).bubble ?? 0;
    let goop = this.b.foes[i].goop;
    if goop > 0 { this.b.foes[i].goop -= 1; this.hurt_foe(i, goop, true); if this.b.foes[i].hp <= 0 { return; } }
    let grumbles = 0;
    for p in this.b.foes[i].plan {
        let n = p[1];
        switch p[0] {
            "hit" => {
                this.b.act = #{ who: i, at: -1, hit: true }; this.b.t = 0.0;
                for k in 0..(if p.len() > 2 { p[2] } else { 1 }) {
                    this.hurt_you(this.foe_hits(this.b.foes[i], n), false);
                    if this.b.you.thorns > 0 { this.hurt_foe(i, this.b.you.thorns, false); }
                    if this.b.phase == "lost" || this.b.foes[i].hp <= 0 { return; }
                }
            }
            "guard" => { this.b.foes[i].bubble += n; sound("block"); }
            "pep" => { this.b.foes[i].pep += n; this.say_at(i, "Grrr!", "gold"); sound("cast"); }
            "mend" => { this.b.foes[i].hp = min(this.b.foes[i].hp + n, this.b.foes[i].most); this.say_at(i, "+" + n, "heart"); }
            "sleepy" => { this.b.you.sleepy += n; this.say_at(-1, "Sleepy", "sleep"); sound("cast"); }
            "tickle" => { this.b.you.tickle += n; this.say_at(-1, "Tickled", "tickle"); sound("cast"); }
            "goop" => { this.b.you.goop += n; this.say_at(-1, "Goop!", "goop"); sound("cast"); }
            "junk" => { for k in 0..n { this.b.heap.push(["grumble", 1, this.b.next]); this.b.next += 1; } this.say_at(-1, "Grumble, grumble", "odd"); sound("cast"); }
            _ => {}
        }
        if p[0] != "hit" { this.b.act = #{ who: i, at: i, hit: false }; this.b.t = 0.0; }
    }
}
fn win_battle() {
    this.b.phase = "won"; this.b.line = []; this.b.pick = -1; this.wait = 1.0; sound("won");
    this.known.sparks += switch this.kind { "keeper" => 4, "hard" => 2, _ => 1 };
}
// What the foes would take from you if you ended your turn now
fn coming() {
    let n = 0; let bubble = this.b.you.bubble;
    for i in this.up_foes() { let f = this.b.foes[i]; if f.goop >= f.hp { continue; } for p in f.plan { if p[0] == "hit" { n += this.after_tickle(f, p[1]) * if p.len() > 2 { p[2] } else { 1 }; } } }
    max(n - bubble, 0)
}
// (You shake off a turn of tickles before they act)
fn after_tickle(f, n) { n += f.pep; if f.sleepy > 0 { n = n * 2 / 3; } if this.b.you.tickle > 1 { n = n * 3 / 2; } n }

fn after_battle() {
    let kind = this.kind;
    let coins = switch kind { "keeper" => 45, "hard" => 28, _ => 13 + random(5) } + if this.gift == "coins" { 15 } else { 0 };
    if this.has("purse") { coins += 6; }
    this.run.coins += coins;
    if this.gift == "heart" { this.mend(8); }
    if this.has("honey") { this.mend(4); }
    if kind == "keeper" && this.run.floor == 15 { this.finish_climb(); return; }
    this.prize = #{ cards: this.some_cards(3, if kind == "fight" { 6 } else { 35 }), coins: coins, charms: if kind == "fight" { [] } else { this.some_charms(if kind == "keeper" { 3 } else { 1 }) } };
    this.chosen = "";
    if this.prize.charms.len() == 1 { this.gain_charm(this.prize.charms[0]); }
    this.mode = "prize"; this.b = ();
}
fn finish_climb() {
    this.mode = "won"; this.b = (); this.known.wins += 1; this.known.best = 15;
    if this.run.crown == this.known.crown && this.known.crown < 5 { this.known.crown += 1; }
    fireworks(["gold", "hit", "guard", "goop"], 0.4); sound("won");
    this.tell("end");
}
// Falling costs half your buttons. The deck and the charms stay, and you get up with more hearts
fn fall() {
    this.mode = "fallen"; this.b = (); this.run.falls += 1; this.known.falls += 1;
    this.lost = this.run.coins / 2;
    this.run.coins -= this.lost; this.run.most += 6; this.run.hp = this.run.most; this.run.floor = this.wing() * 5 + 1;
    sound("fall"); this.tell("fall");
}

/* ---- Rests, stalls, and somebody ---- */
fn fill_stall() {
    let cards = this.some_cards(3, 15); let charm = this.some_charms(1);
    let cheap = if this.has("key") { 70 } else { 100 };
    this.stall = [];
    for c in cards { this.stall.push(#{ kind: "card", id: c, price: ([0, 38, 55, 75][content("card " + plain_name(c)).rare ?? 1] + if is_better(c) { 15 } else { 0 }) * cheap / 100, sold: false }); }
    if charm.len() > 0 { this.stall.push(#{ kind: "charm", id: charm[0], price: 95 * cheap / 100, sold: false }); }
    this.stall.push(#{ kind: "tidy", id: "tidy", price: (40 + this.run.tidy * 15) * cheap / 100, sold: false });
    this.stall.push(#{ kind: "soup", id: "soup", price: 25 * cheap / 100, sold: false });
}
fn buy(i) {
    let s = this.stall[i];
    if s.sold { return; }
    if s.price > this.run.coins { sound("no"); rise("Not enough buttons", 0.5, 1.3, 0.05, "light"); return; }
    if s.kind == "tidy" { this.pick = #{ what: "tidy", price: s.price, at: i, back: "shop" }; this.mode = "pick"; this.chosen = ""; return; }
    this.run.coins -= s.price; this.stall[i].sold = true; sound("coin");
    switch s.kind { "card" => { this.run.deck.push(s.id); } "charm" => this.gain_charm(s.id), _ => { this.mend(20); } }
    this.chosen = "";
}
fn choose_for(what, back) { this.pick = #{ what: what, price: 0, at: -1, back: back }; this.mode = "pick"; this.chosen = ""; }
fn may_pick(c) { this.pick.what != "better" || !is_better(c) }
fn do_pick(c) {
    let at = this.run.deck.index_of(c);
    switch this.pick.what { "better" => { this.run.deck[at] = c + "+"; } "copy" => { this.run.deck.push(c); } _ => { this.run.deck.remove(at); } }
    sound("cast"); burst(0.5, 0.5, "gold", 24);
    if this.pick.back == "shop" { this.run.coins -= this.pick.price; this.run.tidy += 1; this.stall[this.pick.at].sold = true; this.mode = "shop"; this.chosen = ""; return; }
    this.next_floor();
}
// What a choice of somebody's does: a list as for a card
fn do_odd(all) {
    let turn_to = "";
    for f in all {
        switch f[0] {
            "coins" => { this.run.coins = max(this.run.coins + f[1], 0); sound("coin"); }
            "mend" => { this.mend(f[1]); sound("cast"); }
            "most" => { this.run.most += f[1]; this.run.hp += f[1]; sound("cast"); }
            "card" => { this.run.deck.push(f[1]); sound("draw"); }
            "charm" => { let c = this.some_charms(1); if c.len() > 0 { this.gain_charm(c[0]); rise(content("charm " + c[0]).name + "!", 0.5, 0.6, 0.07, "gold"); } sound("cast"); }
            "better" | "tidy" | "copy" => { turn_to = f[0]; }
            _ => {}
        }
    }
    if turn_to != "" { this.choose_for(turn_to, ""); } else { this.next_floor(); }
}
fn odd_can(o) { for f in o[2] { if f[0] == "coins" && f[1] < 0 && this.run.coins + f[1] < 0 { return false; } } true }

/* ---- Time ---- */
fn on_frame(seconds) {
    if !demo() { return this.play_frame(seconds); }
    // (From a fresh start, whatever was on when Demo was pressed)
    if this.auto == () { this.demo_begin(); return true; }
    this.play_frame(seconds);
    this.demo_turn(seconds);
    true
}
fn play_frame(seconds) {
    if this.talk_frame(seconds) { return true; }
    if this.mode != "battle" { return false; }
    let busy = false;
    for i in 0..this.b.foes.len() { if this.b.foes[i].hurt > 0.0 { this.b.foes[i].hurt = max(this.b.foes[i].hurt - seconds * 3.0, 0.0); busy = true; } }
    if this.b.ouch > 0.0 { this.b.ouch = max(this.b.ouch - seconds * 2.5, 0.0); busy = true; }
    if this.b.act != () { this.b.t += seconds; if this.b.t > 0.5 { this.b.act = (); } busy = true; }
    if this.wait > 0.0 { this.wait -= seconds; return true; }
    if this.b.phase == "won" { this.after_battle(); return true; }
    if this.b.phase == "lost" { this.fall(); return true; }
    if this.b.phase == "foes" {
        if this.b.line.len() > 0 { let i = this.b.line.remove(0); if this.b.foes[i].hp > 0 { this.foe_does(i); if this.b.phase == "foes" { this.wait = 0.6; } } }
        else if this.up_foes().len() == 0 { this.win_battle(); }
        else {
            for i in this.up_foes() { this.b.foes[i].sleepy = max(this.b.foes[i].sleepy - 1, 0); this.b.foes[i].tickle = max(this.b.foes[i].tickle - 1, 0); }
            this.new_turn();
        }
        return true;
    }
    busy
}

/* ---- Places on the screen ---- */
// (With more than six cards in hand they're wide and short, in two rows, so every name can be read)
fn hand_places() {
    let n = this.b.hand.len(); let all = [];
    if n > 6 {
        let across = max((n + 1) / 2, 4); let step = min(0.965 / across, 0.241); let w = step - 0.008;
        for i in 0..n { let row = i / across; let here = if row == 0 { min(across, n) } else { n - across }; all.push(#{ x: 0.504 - here * step / 2.0 + (i % across) * step, y: 1.125 + row * 0.16, w: w, h: 0.148, show: w }); }
        return all;
    }
    let w = 0.186; let step = if n < 2 { 0.0 } else { min(w + 0.007, (0.965 - w) / (n - 1)) };
    let left = 0.5 - (step * (n - 1) + w) / 2.0;
    for i in 0..n { all.push(#{ x: left + i * step, y: 1.135, w: w, h: w * 1.42, show: if i + 1 == n { w } else { min(step, w) } }); }
    all
}
fn three(i, n) { let w = 0.306; let gap = 0.02; #{ x: 0.5 - (n * w + (n - 1) * gap) / 2.0 + i * (w + gap), w: w } }
// The cards of your deck, each once, with how many
fn deck_kinds() {
    let names = []; let counts = [];
    for c in this.run.deck { let at = names.index_of(c); if at < 0 { names.push(c); counts.push(1); } else { counts[at] += 1; } }
    #{ names: names, counts: counts }
}
fn grid_place(i, n) {
    let cols = if n <= 20 { 5 } else if n <= 30 { 6 } else { 8 }; let step = 0.96 / cols; let w = step - 0.012;
    #{ x: 0.02 + 0.006 + (i % cols) * step, y: 0.155 + (i / cols) * (w * 1.42 + 0.014), w: w }
}
fn book_kinds() { let all = content("cards"); for one in content("opens") { if one[1] == "card" { all.push(one[2]); } } all }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.over_it != "" {
        let all = [#{ id: "shut", x: 0.3, y: 1.46, w: 0.4, h: 0.115, label: "Back", key: "b" }];
        let names = if this.over_it == "deck" { this.deck_kinds().names } else { this.book_kinds() };
        for i in 0..names.len() { let p = grid_place(i, names.len()); all.push(#{ id: "d" + i, x: p.x, y: p.y, w: p.w, h: p.w * 1.42, label: card_of(names[i]).name }); }
        if this.over_it == "deck" && this.mode != "battle" { all.push(#{ id: "home", x: 0.735, y: 1.47, w: 0.235, h: 0.095, label: "Home. This climb waits for you" }); }
        return all;
    }
    let all = [];
    if this.mode != "home" && this.mode != "won" && this.mode != "fallen" && this.mode != "pick" { all.push(#{ id: "deck", x: 0.8, y: 0.012, w: 0.185, h: 0.09, label: "Your deck, " + counted(this.run.deck.len(), "card"), key: "b" }); }
    switch this.mode {
        "home" => {
            if this.run != () { all.push(#{ id: "back", x: 0.2, y: 1.215, w: 0.6, h: 0.15, label: "Go on with your climb, at floor " + this.run.floor }); all.push(#{ id: "climb", x: 0.04, y: 1.4, w: 0.45, h: 0.11, label: "New climb, in place of this one" }); }
            else { all.push(#{ id: "climb", x: 0.2, y: 1.215, w: 0.6, h: 0.15, label: "Climb the castle" }); }
            all.push(#{ id: "book", x: if this.run != () { 0.51 } else { 0.27 }, y: 1.4, w: if this.run != () { 0.45 } else { 0.46 }, h: 0.11, label: "Book of cards", key: "b" });
            let bags = this.bags();
            if bags.len() > 1 { for i in 0..bags.len() { let p = this.three(i, bags.len()); all.push(#{ id: "bag" + bags[i], x: p.x, y: 0.93, w: p.w, h: 0.25, label: content("bags")[bags[i]].name }); } }
            if this.known.wins > 0 { all.push(#{ id: "crown", x: 0.25, y: 0.815, w: 0.5, h: 0.095, label: "How hard: " + this.crown_name() + ". Tap to change" }); }
        }
        "doors" => { let n = this.doors.len(); for i in 0..n { let p = this.three(i, n); all.push(#{ id: "in" + i, x: p.x, y: 1.02, w: p.w, h: 0.52, label: this.door_title(this.doors[i]) + ": " + door_says(this.doors[i]) + " " + this.door_gift(this.doors[i]) }); } }
        "battle" => {
            if this.b.phase != "you" { return all; }
            let p = this.hand_places();
            for i in this.up_foes() { let s = this.foe_box(i); all.push(#{ id: "e" + i, x: s.x, y: s.y, w: s.w, h: s.h, label: content("foe " + this.b.foes[i].k).name + ", " + counted(this.b.foes[i].hp, "heart") + ", will " + this.plan_words(this.b.foes[i]) }); }
            if this.b.pick >= 0 { all.push(#{ id: "field", x: 0.03, y: 0.945, w: 0.94, h: 0.155, label: "Play " + card_of(this.b.hand[this.b.pick][0]).name }); }
            for i in 0..p.len() { let c = this.b.hand[i]; let d = card_of(c[0]); all.push(#{ id: "h" + i, x: p[i].x, y: p[i].y, w: p[i].show, h: p[i].h + 0.011, label: d.name + (if c[1] > 1 { ", squished " + (c[1] - 1) + (if c[1] == 2 { " time" } else { " times" }) } else { "" }) + ", " + d.cost + (if d.cost == 1 { " drop. " } else { " drops. " }) + this.words_of(d, c[1], c[2]), key: "" + (i + 1) % 10, drag: true }); }
            all.push(#{ id: "end", x: 0.62, y: 1.455, w: 0.355, h: 0.12, label: "End turn", key: "e" });
        }
        "prize" => {
            let c = this.prize.charms;
            if c.len() == 3 { for i in 0..3 { let p = this.three(i, 3); all.push(#{ id: "charm" + i, x: p.x, y: 0.55, w: p.w, h: 0.56, label: content("charm " + c[i]).name + ". " + content("charm " + c[i]).says }); } return all; }
            for i in 0..3 { let p = this.three(i, 3); let d = card_of(this.prize.cards[i]); all.push(#{ id: "take" + i, x: p.x, y: 0.55, w: p.w, h: 0.5, label: "Take " + d.name + ", " + counted(d.cost, "drop") + ". " + this.words_of(d, 1, -1) }); }
            all.push(#{ id: "pass", x: 0.27, y: 1.3, w: 0.46, h: 0.12, label: "No, thank you", key: "n" });
        }
        "shop" => {
            for i in 0..this.stall.len() { let s = this.stall[i]; if !s.sold { let p = this.stall_place(i); all.push(#{ id: "buy" + i, x: p.x, y: p.y, w: p.w, h: p.h, label: this.stall_name(s) + " for " + counted(s.price, "button") + ". " + this.stall_says(s) }); } }
            all.push(#{ id: "on", x: 0.3, y: 1.46, w: 0.4, h: 0.115, label: "Go on", key: "n" });
        }
        "rest" => { all.push(#{ id: "mend", x: 0.05, y: 1.05, w: 0.43, h: 0.4, label: "Rest and mend " + counted(this.rest_much(), "heart") }); all.push(#{ id: "better", x: 0.52, y: 1.05, w: 0.43, h: 0.4, label: "Improve a card" }); }
        "odd" => { let o = content("odds")[this.odd]; for i in 0..o.choices.len() { if this.odd_can(o.choices[i]) { all.push(#{ id: "odd" + i, x: 0.07, y: 1.06 + i * 0.165, w: 0.86, h: 0.145, label: o.choices[i][0] + ": " + o.choices[i][1] }); } } }
        "pick" => {
            let names = this.deck_kinds().names;
            for i in 0..names.len() { if this.may_pick(names[i]) { let p = grid_place(i, names.len()); all.push(#{ id: "d" + i, x: p.x, y: p.y, w: p.w, h: p.w * 1.42, label: card_of(names[i]).name }); } }
            if this.chosen != "" { all.push(#{ id: "do", x: 0.52, y: 1.46, w: 0.44, h: 0.115, label: this.pick_verb() + " " + card_of(this.chosen).name }); }
            all.push(#{ id: "back", x: 0.04, y: 1.46, w: 0.44, h: 0.115, label: if this.pick.back == "shop" { "Back" } else { "Leave them all" }, key: "n" });
        }
        "landing" => all.push(#{ id: "up", x: 0.25, y: 1.3, w: 0.5, h: 0.14, label: "Climb on" }),
        "fallen" => { all.push(#{ id: "up", x: 0.2, y: 1.24, w: 0.6, h: 0.14, label: "Climb again from the landing" }); all.push(#{ id: "leave", x: 0.29, y: 1.41, w: 0.42, h: 0.1, label: "End this climb" }); }
        "won" => all.push(#{ id: "leave", x: 0.25, y: 1.36, w: 0.5, h: 0.14, label: "Go home" }),
        _ => {}
    }
    all
}
fn number_in(id, from) { parse_int(id.sub_string(from)) }
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id == "shut" { this.over_it = ""; this.look_at = ""; sound("tap"); return "keep"; }
    if id == "deck" || id == "book" { this.over_it = id; this.look_at = ""; sound("draw"); return "keep"; }
    if id == "leave" { this.over_it = ""; this.run = (); this.b = (); this.mode = "home"; sound("door"); return "keep"; }
    if id == "home" { this.over_it = ""; this.paused = this.mode; this.mode = "home"; sound("door"); return "keep"; }
    if this.over_it != "" { let i = this.number_in(id, 1); this.look_at = (if this.over_it == "deck" { this.deck_kinds().names } else { this.book_kinds() })[i]; sound("tap"); return "keep"; }
    switch this.mode {
        "home" => {
            if id == "climb" { sound("door"); this.new_climb(); }
            else if id == "back" { this.mode = this.paused; sound("door"); }
            else if id == "crown" { this.known.crown_at = ((this.known.crown_at) + 1) % (this.known.crown + 1); sound("tap"); }
            else { this.known.bag = this.number_in(id, 3); sound("tap"); }
        }
        "doors" => this.go_in(this.number_in(id, 2)),
        "battle" => {
            if this.b.phase != "you" { return false; }
            if id == "end" { this.end_turn(); return "keep"; }
            let p = this.b.pick;
            if id == "field" { this.play_card(p, this.b.aim); return "keep"; }
            let i = this.number_in(id, 1);
            if id.starts_with("e") { this.b.aim = i; if p >= 0 { this.play_card(p, i); } else { sound("tap"); } return "keep"; }
            if p == i { this.play_card(i, this.b.aim); }
            else if p >= 0 && this.can_squish(p, i) { this.squish(p, i); }
            else { this.b.pick = i; sound("tap"); }
        }
        "prize" => {
            if id == "pass" { this.next_floor(); return "keep"; }
            if id.starts_with("charm") { this.gain_charm(this.prize.charms[this.number_in(id, 5)]); this.prize.charms = []; sound("cast"); return "keep"; }
            this.run.deck.push(this.prize.cards[this.number_in(id, 4)]); sound("draw"); this.next_floor();
        }
        "shop" => if id == "on" { sound("door"); this.next_floor(); } else { this.buy(this.number_in(id, 3)); }
        "rest" => if id == "mend" { this.mend(this.rest_much()); sound("cast"); this.next_floor(); } else { this.choose_for("better", ""); }
        "odd" => this.do_odd(content("odds")[this.odd].choices[this.number_in(id, 3)][2]),
        "pick" => {
            if id == "back" { sound("tap"); if this.pick.back == "shop" { this.mode = "shop"; } else { this.next_floor(); } }
            else if id == "do" { this.do_pick(this.chosen); }
            else { this.chosen = this.deck_kinds().names[this.number_in(id, 1)]; sound("tap"); }
        }
        "landing" | "fallen" => { sound("door"); this.open_doors(); }
        _ => { return false; }
    }
    "keep"
}
fn on_drop(id, over) {
    if this.mode != "battle" || this.b.phase != "you" || !id.starts_with("h") || this.over_it != "" { return false; }
    let i = this.number_in(id, 1);
    if over.starts_with("e") && over != "end" { this.b.aim = this.number_in(over, 1); this.play_card(i, this.b.aim); return "keep"; }
    if over.starts_with("h") { let j = this.number_in(over, 1); if this.can_squish(i, j) { this.squish(i, j); } else { this.b.pick = i; if this.alike(i, j) { this.say_at(-1, "One squish a turn", "light"); } } return "keep"; }
    // (Let go anywhere above the cards, it's played too)
    let d = drag(); let high = this.hand_places()[i].y + if d == () { 0.0 } else { d.dy };
    if over == "field" || high < 0.98 { this.play_card(i, this.b.aim); } else { this.b.pick = i; }
    "keep"
}
fn on_key(key) { this.talk_key(key) }
fn rest_much() { this.run.most * (if this.has("teacup") { 55 } else { 35 }) / 100 }
fn pick_verb() { switch this.pick.what { "better" => "Improve", "copy" => "Copy", _ => "Take out" } }
fn crown_name() { let n = this.known.crown_at; if n == 0 { "As it is" } else { "Crown " + n } }

fn finished() { false }
fn score() { this.known.best }
fn status() {
    if this.mode == "home" { return "Best climb: floor " + this.known.best + " of 15"; }
    let words = "Floor " + this.run.floor + ". ";
    if this.mode == "battle" { return words + counted(this.run.hp, "heart") + ", " + this.b.you.bubble + " bubble, " + counted(this.b.drops, "drop") + ". " + this.b.foes.filter(|f| f.hp > 0).map(|f| content("foe " + f.k).name + " " + f.hp).reduce(|a, f| if a == () { f } else { a + ", " + f }, ()); }
    words + switch this.mode { "doors" => "Choose a door", "prize" => "Choose a prize", "shop" => "A stall", "rest" => "A warm fire", "odd" => "Somebody is here", "pick" => this.pick_verb() + " a card", "landing" => "A landing. Everything is mended", "fallen" => (if demo() { "Blue" } else { "You" }) + " slid down to the landing", _ => "The castle is awake!" }
}

/* ---- The castle ---- */
fn look_battle() { camera(0.0, 4.7, 9.4, 0.0, -0.95, 0.2, 35.0); }
fn look_room() { camera(0.0, 3.3, 8.6, 0.0, 0.1, -1.0, 38.0); }
// Where a foe stands, as [x, how tall it is, z]
fn place_of(i) {
    let n = this.b.foes.len(); let size = content("foe " + this.b.foes[i].k).size * 1.3; let off = i - (n - 1) / 2.0;
    [off * [0.0, 0.0, 2.15, 1.72][n], size, -1.3 + abs(off) * 0.35]
}
fn foe_box(i) {
    let p = this.place_of(i); this.look_battle(); let head = on_screen(p[0], p[1] * 1.05, p[2]); let foot = on_screen(p[0], 0.0, p[2]);
    if head == () || foot == () { return #{ x: 0.0, y: 0.0, w: 0.1, h: 0.1 }; }
    let w = [0.4, 0.4, 0.4, 0.31][this.b.foes.len()]; let x = limit(foot.x, w / 2.0 + 0.01, 0.99 - w / 2.0);
    #{ x: x - w / 2.0, y: max(head.y - 0.1, 0.115), w: w, h: foot.y - max(head.y - 0.1, 0.115) + 0.09, mid: x, foot: foot.y }
}
fn style(w) {
    [#{ wall: "#4d5f78", stone: "#66788f", floor: "#5a6b80", rug: "#2f8f8a", trim: "#d9b26a", lamp: "#ffb45e", low: "#33415c", sky: "#1c2540" },
     #{ wall: "#6b3f6e", stone: "#875a86", floor: "#7a5568", rug: "#b8304f", trim: "#ffc83d", lamp: "#ffd98a", low: "#4a2a55", sky: "#2c1840" },
     #{ wall: "#3f4a8a", stone: "#6472b5", floor: "#5867a8", rug: "#5b3fb5", trim: "#cfe0ff", lamp: "#a8d8ff", low: "#5a5fb0", sky: "#141a4a" }][w]
}
fn draw_room(w) {
    let s = style(w);
    if model("room" + w) {
        solid_block(#{ x: 0, y: -0.25, z: 0, w: 13, h: 0.5, d: 14, color: s.floor, look: "stone" });
        solid_block(#{ x: 0, y: 0.02, z: 1.0, w: 3.3, h: 0.06, d: 11, round: 0.03, color: s.rug });
        for k in [-1, 1] { solid_block(#{ x: k * 1.5, y: 0.035, z: 1.0, w: 0.12, h: 0.06, d: 11, round: 0.02, color: s.trim }); }
        // The far wall: with a round window, or open to the sky in the towers
        if w < 2 {
            solid_block(#{ x: 0, y: 3.4, z: -4.6, w: 13, h: 7, d: 0.6, color: s.wall, look: "stone" });
            for k in 0..5 { let x = (k - 2) * 1.95; solid_block(#{ x: x, y: 0.35, z: -4.2, w: 1.7, h: 0.7, d: 0.3, round: 0.08, color: s.stone, look: "stone" }); }
        } else {
            solid_block(#{ x: 0, y: 0.5, z: -4.4, w: 13, h: 1.0, d: 0.5, color: s.wall, look: "stone" });
            for k in 0..7 { solid_block(#{ x: (k - 3) * 1.5, y: 1.25, z: -4.4, w: 0.8, h: 0.6, d: 0.55, round: 0.06, color: s.stone, look: "stone" }); }
        }
        for side in [-1, 1] {
            for k in 0..3 {
                let x = side * 3.45; let z = -3.6 + k * 2.7;
                solid_can(#{ x: x, y: 0.2, z: z, w: 1.05, h: 0.4, round: 0.08, color: s.stone, look: "stone" });
                solid_can(#{ x: x, y: 2.5, z: z, w: 0.72, h: 4.6, top: 0.92, color: s.stone, look: "stone" });
                solid_can(#{ x: x, y: 4.7, z: z, w: 1.1, h: 0.4, round: 0.1, color: s.trim });
                solid_block(#{ x: x - side * 0.42, y: 1.75, z: z, w: 0.14, h: 0.4, d: 0.14, color: s.trim });
                solid_ball(#{ x: x - side * 0.44, y: 2.12, z: z, w: 0.26, h: 0.4, d: 0.26, color: s.lamp, look: "glow" });
            }
        }
        if w == 0 {
            for side in [-1, 1] { for k in 0..3 { let x = side * (2.35 + luck(k + side) * 0.3); let z = -3.7 + k * 0.62; solid_can(#{ x: x, y: 0.45 + (if k == 1 { 0.0 } else { 0.0 }), z: z, w: 0.72, h: 0.9, round: 0.12, color: "#a5673a", look: "wood" }); for y in [0.22, 0.68] { solid_can(#{ x: x, y: y, z: z, w: 0.76, h: 0.07, color: "#4a4f60" }); } } }
            for k in 0..3 { solid_block(#{ x: (k - 1) * 1.5, y: 3.0, z: -4.2, w: 1.1, h: 0.1, d: 0.4, color: "#a5673a", look: "wood" }); for j in 0..3 { solid_can(#{ x: (k - 1) * 1.5 + (j - 1) * 0.32, y: 3.24, z: -4.2, w: 0.2, h: 0.38, top: 0.6, round: 0.05, color: ["#5fc27a", "#e2705a", "#e8c155", "#6fa8e8"][(k * 3 + j) % 4], look: "jelly" }); } }
        } else if w == 1 {
            solid_can(#{ x: 0, y: 3.5, z: -4.28, w: 2.3, h: 0.14, tilt: 90, color: s.trim }); solid_can(#{ x: 0, y: 3.5, z: -4.24, w: 2.0, h: 0.16, tilt: 90, color: "#ffe6ad", look: "glow" });
            for a in [0, 90] { solid_block(#{ x: 0, y: 3.5, z: -4.12, w: 0.09, h: 2.1, d: 0.05, roll: a, color: s.trim }); }
            for side in [-1, 1] { solid_block(#{ x: side * 1.95, y: 2.9, z: -4.24, w: 0.85, h: 2.6, d: 0.08, round: 0.03, color: s.rug }); solid_block(#{ x: side * 1.95, y: 1.58, z: -4.22, w: 0.6, h: 0.6, d: 0.08, roll: 45, color: s.rug }); solid_star(#{ x: side * 1.95, y: 3.0, z: -4.14, size: 0.55, d: 0.1, color: s.trim }); }
        }
        end_model();
    }
    sky(s.sky, s.low); haze(s.low, 13.0, 30.0);
    if w == 2 { solid_ball(#{ x: 1.6, y: 4.1, z: -12.0, size: 2.6, color: "#fff3c8", look: "glow" }); for k in 0..26 { solid_ball(#{ x: (luck(k) - 0.5) * 15.0, y: 1.6 + luck(k + 40) * 7.0, z: -14.0, size: 0.06 + abs(wave(1.0 + luck(k), k)) * 0.05, color: "#ffffff", look: "glow" }); } sunlight(0.3, 0.8, 0.5, 0.75); } else { sunlight(-0.35, 0.85, 0.5, 0.85); }
    solid_model("room" + w, #{ x: 0, y: 0, z: 0 });
    for k in 0..7 { let t = (this.time_now() * 0.05 + luck(k)) % 1.0; solid_ball(#{ x: (luck(k + 3) - 0.5) * 6.0, y: 0.4 + t * 3.6, z: -2.0 + luck(k + 7) * 3.0, size: 0.045, color: fade(s.lamp, sin(t * 3.14)), look: "glow" }); }
}
fn time_now() { wave(0.05, 0) * 40.0 + 40.0 }
// (A see-through goo in a see-through bubble isn't drawn, so in there it's solid)
fn draw_you(x, z, size, turn, mood, y) {
    let bag = content("bags")[if this.run == () || this.mode == "home" { this.known.bag } else { this.run.bag }]; let wears = bag.wears ?? []; if !wears.contains("backpack") { wears.push("backpack"); }
    solid_goo(#{ name: "you", x: x, y: y, z: z, size: size, turn: turn, color: bag.goo, mood: mood, wears: wears, clear: if this.mode == "battle" && this.b.you.bubble > 0 { 0.0 } else { 0.5 } });
}
fn draw_foe_goo(k, name, x, y, z, turn, mood, white, clear) { let d = content("foe " + k); solid_goo(#{ name: name, x: x, y: y, z: z, size: d.size * 1.3, turn: turn, color: if white { "light" } else { d.color }, eyes: d.eyes, mood: mood, wears: d.wears, clear: clear }); }

/* ---- Drawing cards ---- */
fn card_look(d) { color_of(d.fx[if d.fx[0][0] == "sweep" { 0 } else { 0 }][0]) }
// A card of a deck. Wide ones have their words on them
fn draw_one(c, size, number, x, y, w, live) {
    let d = card_of(c); let tall = w > 0.25; let h = w * if tall { 1.62 } else { 1.42 }; let color = card_look(d); let f = d.fx[0]; let round = w * 0.12;
    rect(x, y, w, h, round, if size > 1 { "gold" } else if is_better(c) { "#ffe9a8" } else { "panel" });
    let e = w * 0.045; let art = if tall { h * 0.52 } else { h - e * 2.0 };
    rect(x + e, y + e, w - e * 2.0, h - e * 2.0, round * 0.75, if tall { "panel" } else { color });
    if tall { rect(x + e, y + e, w - e * 2.0, art, round * 0.75, color); }
    let mid = x + w / 2.0; let cy = y + e + art * if tall { 0.5 } else { 0.43 };
    plain_oval(mid - w * 0.36, cy - w * 0.34, w * 0.72, w * 0.68, fade("#ffffff", 0.22));
    let s = w * 0.56;
    if f[0] == "all" || f[0] == "goopall" || f[0] == "tickleall" { for k in [-1, 1] { sign(sign_of(f[0]), mid - s * 0.33 + k * w * 0.2, cy - s * 0.42, s * 0.66, s * 0.66, fade("#ffffff", 0.75)); } }
    sign(sign_of(f[0]), mid - s / 2.0, cy - s / 2.0, s, s, "light");
    // The second thing it does, small
    if d.fx.len() > 1 { let t = d.fx[1]; plain_oval(x + w * 0.66, y + w * 0.09, w * 0.26, w * 0.26, "panel"); plain_sign(sign_of(t[0]), x + w * 0.695, y + w * 0.125, w * 0.19, w * 0.19, color_of(t[0])); }
    let words = this.main_number(d, size, number);
    if words != "" { text(words, mid, cy + w * 0.03, w * if words.len() > 3 { 0.27 } else { 0.36 }, "ink"); }
    if tall {
        let name_y = y + e + art - w * 0.09;
        plain_rect(x + e, name_y - w * 0.085, w - e * 2.0, w * 0.17, w * 0.03, fade("#17103a", 0.55));
        text(d.name, mid, name_y + 0.001, fits(d.name, w * 0.86, w * 0.16), if is_better(c) { "gold" } else { "light" });
    } else { draw_card_name(c, d.name, x + e, w - e * 2.0, y + h - e); }
    plain_oval(x - w * 0.03, y - w * 0.03, w * 0.31, w * 0.31, "ink"); plain_sign("drop", x + w * 0.0, y - w * 0.015, w * 0.25, w * 0.26, "drop"); text(d.cost, x + w * 0.125, y + w * 0.145, w * 0.2, "light");
    if size > 1 { rect(mid - w * 0.24, y - w * 0.09, w * 0.48, w * 0.2, w * 0.1, "gold"); text("x" + times_of(size), mid, y + w * 0.013, w * 0.18, "ink"); }
    if tall { text_box(this.words_of(d, size, number), x + w * 0.06, y + e + art + w * 0.03, w * 0.88, h - art - e * 2.0 - w * 0.05, w * 0.125, "ink"); }
    if !live { plain_rect(x, y, w, h, round, fade("#17103a", 0.5)); }
}
// The words in the middle of a card: what its first part comes to now
fn main_number(d, size, number) {
    let f = d.fx[0]; let n = much(f, size); let here = this.mode == "battle";
    let own = if ["hit", "all"].contains(f[0]) { this.hit_now(n + this.grown(number)) } else if ["keep", "double", "twin", "sweep"].contains(f[0]) { "" } else if f[0] == "bump" && here { this.hit_now(this.b.you.bubble * n) } else if f[0] == "rush" && here { this.hit_now((this.b.played + 1) * n) } else if f[0] == "party" && here { this.hit_now(this.b.squishes * n) } else { n };
    "" + own + if f.len() > 2 { "x" + f[2] } else { "" }
}
// A card's name in a dark strip at its foot, on two lines when it's long
fn draw_card_name(c, name, x, w, foot) {
    let at = if name.len() > 8 { name.index_of(" ") } else { -1 }; let color = if is_better(c) { "gold" } else { "light" };
    let high = if at > 0 { 0.056 } else { 0.034 };
    plain_rect(x, foot - high, w, high, 0.007, fade("#17103a", 0.6));
    if at > 0 { let one = name.sub_string(0, at); let two = name.sub_string(at + 1); let size = min(fits(one, w * 0.96, 0.031), fits(two, w * 0.96, 0.031)); text(one, x + w / 2.0, foot - 0.041, size, color); text(two, x + w / 2.0, foot - 0.014, size, color); }
    else { text(name, x + w / 2.0, foot - 0.016, fits(name, w * 0.96, 0.034), color); }
}
// A card of a full hand: wide and short
fn draw_wide(c, size, number, x, y, w, h, live) {
    let d = card_of(c); let kind = d.fx[0][0]; let color = card_look(d); let e = 0.007;
    rect(x, y, w, h, 0.022, if size > 1 { "gold" } else if is_better(c) { "#ffe9a8" } else { "panel" });
    rect(x + e, y + e, w - e * 2.0, h - e * 2.0, 0.016, color);
    let words = this.main_number(d, size, number); let mid = x + w * 0.56; let cy = y + 0.046; let s = 0.082;
    plain_oval(mid - 0.05, cy - 0.04, 0.1, 0.08, fade("#ffffff", 0.22));
    sign(sign_of(kind), mid - s / 2.0, cy - s / 2.0, s, s, "light");
    if words != "" { text(words, mid, cy + 0.004, if words.len() > 3 { 0.044 } else { 0.054 }, "ink"); }
    if d.fx.len() > 1 { let t = d.fx[1][0]; plain_oval(x + w - 0.048, y + 0.01, 0.038, 0.038, "panel"); plain_sign(sign_of(t), x + w - 0.043, y + 0.015, 0.028, 0.028, color_of(t)); }
    draw_card_name(c, d.name, x + e, w - e * 2.0, y + h - e);
    plain_oval(x - 0.004, y - 0.004, 0.052, 0.052, "ink"); plain_sign("drop", x + 0.001, y - 0.001, 0.042, 0.044, "drop"); text(d.cost, x + 0.022, y + 0.026, 0.034, "light");
    if size > 1 { rect(x + 0.002, y + 0.05, 0.058, 0.036, 0.018, "gold"); text("x" + times_of(size), x + 0.031, y + 0.069, 0.032, "ink"); }
    if !live { plain_rect(x, y, w, h, 0.022, fade("#17103a", 0.5)); }
}
fn draw_charm(id, x, y, w) {
    let d = content("charm " + id);
    rect(x, y, w, w, w * 0.3, "panel"); plain_oval(x + w * 0.1, y + w * 0.1, w * 0.8, w * 0.8, fade(d.color, 0.25)); sign(d.sign, x + w * 0.2, y + w * 0.2, w * 0.6, w * 0.6, d.color);
}
fn draw_button_sign(x, y, w) { oval(x, y, w, w, "gold"); for a in [-1, 1] { for c in [-1, 1] { plain_oval(x + w * (0.44 + a * 0.13), y + w * (0.44 + c * 0.13), w * 0.12, w * 0.12, "#a8741c"); } } }

/* ---- The top row: hearts, buttons, floor, deck ---- */
fn draw_top() {
    let r = this.run;
    rect(0.015, 0.014, 0.3, 0.075, 0.037, "shade");
    let part = glide("hp", r.hp * 1.0) / r.most;
    rect(0.075, 0.03, 0.225, 0.043, 0.021, "#3a2f60"); if part > 0.08 { rect(0.075, 0.03, 0.225 * min(part, 1.0), 0.043, 0.021, "heart"); }
    sign("heart", 0.014, 0.01, 0.08, 0.08, "heart"); text(r.hp + "/" + r.most, 0.19, 0.053, 0.036, "light");
    rect(0.33, 0.014, 0.17, 0.075, 0.037, "shade"); draw_button_sign(0.342, 0.026, 0.05); text(r.coins, 0.44, 0.053, 0.042, "light");
    rect(0.515, 0.014, 0.27, 0.075, 0.037, "shade"); text("Floor " + r.floor + " of 15", 0.65, 0.053, 0.036, "light");
    rect(0.8, 0.014, 0.185, 0.075, 0.037, "blue"); rect(0.822, 0.026, 0.034, 0.048, 0.006, "panel", -8); rect(0.836, 0.027, 0.034, 0.048, 0.006, "gold", 8); text(r.deck.len(), 0.926, 0.053, 0.044, "light");
}
fn draw_charms_row(y) { let n = this.run.charms.len(); let w = min(0.068, 0.94 / max(n, 1) - 0.008); for i in 0..n { draw_charm(this.run.charms[i], 0.02 + i * (w + 0.008), y, w); } }

/* ---- A battle ---- */
fn plan_words(f) {
    let words = "";
    for p in f.plan {
        let n = p[1];
        words += (if words == "" { "" } else { " and " }) + switch p[0] { "hit" => "hit for " + this.after_tickle(f, n) + if p.len() > 2 { " " + counted(p[2], "time") } else { "" }, "guard" => "put on " + n + " bubble", "pep" => "get " + n + " pep", "sleepy" => "make you sleepy", "tickle" => "tickle you", "goop" => "goop you for " + n, "junk" => "grumble at your cards", "mend" => "mend " + n, _ => "nap" };
    }
    words
}
fn draw_marks(all, x, y, s) {
    let i = 0; for m in all { if m[1] > 0 { let w = s * 1.75; let at = x + (i % 3) * w * 1.04; let top = y + (i / 3) * s * 1.1; rect(at, top, w, s, s / 2.0, "shade"); plain_sign(sign_of(m[0]), at + s * 0.12, top + s * 0.1, s * 0.8, s * 0.8, color_of(m[0])); text(m[1], at + s * 1.28, top + s * 0.54, s * 0.8, "light"); i += 1; } }
}
fn draw_battle() {
    let b = this.b; this.look_battle(); this.draw_room(this.wing());
    let part = if b.act == () { 0.0 } else { let t = min(b.t / 0.5, 1.0); sin(t * 3.1416) };
    for i in 0..b.foes.len() {
        let f = b.foes[i]; let p = this.place_of(i);
        if f.hp <= 0 { this.draw_foe_goo(f.k, "foe" + i, p[0] * 1.5 + (if p[0] < 0.0 { -1.0 } else { 1.0 }), abs(wave(5.0, i)) * 0.3, -3.1, 0.0, "joy", false, 0.4); continue; }
        let dx = 0.0; let dz = 0.0; let up = 0.0;
        if b.act != () && b.act.who == i { if b.act.hit { dx = (-0.9 - p[0]) * part * 0.7; dz = (2.1 - p[2]) * part * 0.7; up = part * 0.4; } else { up = part * 0.45; } }
        let mood = if f.hurt > 0.4 { "surprised" } else if f.sleepy > 0 { "asleep" } else if f.tickle > 0 { "joy" } else if f.k == "king" && f.hp * 2 < f.most { "sad" } else { "angry" };
        this.draw_foe_goo(f.k, "foe" + i, p[0] + dx + wave(40.0, i) * f.hurt * 0.08, up, p[2] + dz - f.hurt * 0.25, -p[0] * 7.0, mood, f.hurt > 0.75, if f.bubble > 0 { 0.0 } else { 0.4 });
        if f.bubble > 0 { solid_ball(#{ x: p[0] + dx, y: p[1] * 0.5 + up, z: p[2] + dz, size: p[1] * 1.5, color: fade("guard", 0.28) }); }
        if f.goop > 0 { for k in 0..4 { let a = k * 1.57 + wave(0.6, i); solid_ball(#{ x: p[0] + sin(a) * p[1] * 0.5, y: 0.1, z: p[2] + cos(a) * p[1] * 0.5, w: 0.34, h: 0.2, color: "goop", look: "jelly" }); } }
    }
    let dx = 0.0; let dz = 0.0; let up = 0.0;
    if b.act != () && b.act.who < 0 { if b.act.hit { let p = this.place_of(b.act.at); dx = (p[0] + 0.9) * part * 0.75; dz = (p[2] - 2.2) * part * 0.75; up = part * 0.6; } else { up = part * 0.5; } }
    let you_x = -0.9;
    this.draw_you(you_x + dx, 2.3 + dz + b.ouch * 0.25, 1.05, 160.0, if b.phase == "lost" { "dizzy" } else if b.phase == "won" { "joy" } else if b.ouch > 0.3 { "surprised" } else { "happy" }, up + if b.phase == "won" { abs(wave(6.0, 0)) * 0.4 } else { 0.0 });
    if b.you.bubble > 0 { solid_ball(#{ x: you_x + dx, y: 0.5 + up, z: 2.3 + dz, size: 1.6, color: fade("guard", 0.28) }); }

    /* Over the scene */
    if this.talking() { return; }
    this.look_battle();
    let up_now = this.up_foes(); let picked = if b.pick >= 0 { card_of(b.hand[b.pick][0]) } else { () };
    for i in up_now {
        let f = b.foes[i]; let s = this.foe_box(i); let mid = s.mid;
        // What it does next
        if b.phase == "you" {
            let n = f.plan.len(); let w = s.w / 2.0 - 0.005; let wide = 0.0; let parts = [];
            for p in f.plan { let words = switch p[0] { "hit" => "" + this.after_tickle(f, p[1]) + if p.len() > 2 { "x" + p[2] } else { "" }, "nap" => "", _ => "" + p[1] }; let one = 0.07 + words.len() * 0.024; parts.push([p[0], words, one]); wide += one; }
            let x = mid - wide / 2.0; let top = s.y;
            rect(x - 0.008, top, wide + 0.016, 0.078, 0.036, if f.plan[0][0] == "hit" || (n > 1 && f.plan[1][0] == "hit") { "bad" } else { "shade" });
            for q in parts { plain_sign(sign_of(q[0]), x + 0.004, top + 0.01, 0.057, 0.057, if q[0] == "hit" || q[0] == "mend" { "light" } else { color_of(q[0]) }); text(q[1], x + 0.062 + q[1].len() * 0.012, top + 0.041, 0.048, "light"); x += q[2]; }
        }
        let w = [0.3, 0.3, 0.27, 0.215][b.foes.len()]; let y = s.foot + 0.018;
        rect(mid - w / 2.0, y, w, 0.046, 0.023, "shade"); let part = glide("foe hp" + i, f.hp * 1.0) / f.most; if part > 0.08 { rect(mid - w / 2.0 + 0.004, y + 0.004, (w - 0.008) * min(part, 1.0), 0.038, 0.019, "heart"); }
        text(f.hp, mid, y + 0.025, 0.038, "light");
        if f.bubble > 0 { sign("shield", mid - w / 2.0 - 0.03, y - 0.018, 0.075, 0.08, "guard"); text(f.bubble, mid - w / 2.0 + 0.007, y + 0.02, 0.036, "light"); }
        draw_marks([["pep", f.pep], ["thorns", f.thorns], ["sleepy", f.sleepy], ["tickle", f.tickle], ["goop", f.goop]], mid - w / 2.0 - 0.01, y + 0.05, if b.foes.len() > 2 { 0.04 } else { 0.047 });
        if i == b.aim && up_now.len() > 1 && b.phase == "you" { let d = abs(wave(3.0, 0)) * 0.006; frame(s.x + 0.012 - d, s.y - 0.012 - d, s.w - 0.024 + d * 2, s.h + 0.02 + d * 2, 0.04, 0.007, if picked != () && needs_foe(picked) { "gold" } else { fade("light", 0.5) }); }
    }
    // You
    let foot = on_screen(you_x, 0.0, 2.3);
    if foot != () {
        if b.you.bubble > 0 { sign("shield", foot.x - 0.2, foot.y - 0.12, 0.1, 0.105, "guard"); text(b.you.bubble, foot.x - 0.15, foot.y - 0.07, 0.046, "light"); }
        draw_marks([["pep", b.you.pep], ["thorns", b.you.thorns], ["sleepy", b.you.sleepy], ["tickle", b.you.tickle], ["goop", b.you.goop], ["nest", b.you.nest], ["mist", b.you.mist], ["draw", b.you.spring]], 0.55, foot.y - 0.035, 0.05);
        if b.phase == "you" { let n = this.coming(); if n > 0 { rect(foot.x + 0.13, foot.y - 0.1, 0.2, 0.062, 0.031, "bad"); plain_sign("heart", foot.x + 0.142, foot.y - 0.092, 0.046, 0.046, "light"); text("-" + n, foot.x + 0.25, foot.y - 0.067, 0.044, "light"); } }
    }
    this.draw_top();

    if b.phase == "you" { this.draw_hand(picked); }
    else if b.phase == "won" { badge("Cheered up!", 0.3, 1.0, 0.4); }
}
fn draw_hand(picked) {
    let b = this.b; let p = this.hand_places(); let held = drag();
    if picked != () {
        let c = b.hand[b.pick]; let can = picked.cost <= b.drops;
        rect(0.03, 0.945, 0.94, 0.155, 0.045, "panel"); this.draw_part_line(picked, 0.05, 0.968);
        text_box(this.words_of(picked, c[1], c[2]), 0.05, 1.0, if can { 0.63 } else { 0.88 }, 0.09, 0.039, "ink");
        if can { rect(0.72, 0.968, 0.23, 0.108, 0.045, "good"); text("Play", 0.835, 1.023, 0.056, "light"); } else { text("Not enough drops", 0.93 - 0.17, 0.974, 0.034, "bad"); }
    } else { hint(if this.pair_now() { "Two alike! Tap one, then the other" } else { "Tap a card" }, 1.0); }
    for i in 0..p.len() {
        let c = b.hand[i]; let d = card_of(c[0]); let q = p[i]; let up = if i == b.pick { if p.len() > 6 { 0.012 } else { 0.03 } } else { 0.0 };
        if i == b.pick && p.len() > 6 { rect(q.x - 0.008, q.y - up - 0.008, q.w + 0.016, q.h + 0.016, 0.028, "light"); }
        let x = glide("card x" + c[2], q.x); let y = q.y - up; let is_held = held != () && held.id == "h" + i;
        if is_held { x = q.x + held.dx; y = q.y + held.dy; glide_from("card x" + c[2], x); lift(0.03); }
        if b.pick >= 0 && this.can_squish(b.pick, i) { let g = 0.008 + abs(wave(4.0, 0)) * 0.006; rect(x - g, y - g, q.w + g * 2, q.h + g * 2, 0.03, "gold"); }
        if p.len() > 6 { this.draw_wide(c[0], c[1], c[2], x, y, q.w, q.h, d.cost <= b.drops || i == b.pick); } else { this.draw_one(c[0], c[1], c[2], x, y, q.w, d.cost <= b.drops || i == b.pick); }
        if b.pick >= 0 && this.can_squish(b.pick, i) { let low = y + if p.len() > 6 { 0.046 } else { 0.1 }; rect(x + 0.008, low, q.w - 0.016, 0.052, 0.026, "gold"); text("Squish", x + q.w / 2.0, low + 0.027, 0.042, "ink"); }
        lift(0);
    }
    // Drops, squishes, and the end of the turn
    for i in 0..max(b.drops, 3) { sign("drop", 0.03 + i * 0.075, 1.465, 0.08, 0.09, if i < b.drops { "drop" } else { "off" }); }
    let x = 0.05 + max(b.drops, 3) * 0.075;
    if x < 0.5 { rect(x, 1.478, 0.6 - x, 0.066, 0.033, "shade"); text(if b.squish_left > 0 { b.squish_left + " squish" } else { "Squished" }, x + (0.6 - x) / 2.0, 1.512, 0.037, if b.squish_left > 0 { "gold" } else { "light" }); }
    draw_button(#{ x: 0.62, y: 1.455, w: 0.355, h: 0.12 }, "End Turn", if this.can_play_any() { "blue" } else { "good" }, true);
}

fn draw_part_line(d, x, y) { text_left(d.name, x + 0.005, y + 0.012, 0.045, "ink"); }
fn can_play_any() { for i in 0..this.b.hand.len() { if this.can_afford(i) { return true; } } false }
fn pair_now() { if this.b.squish_left < 1 { return false; } for i in 0..this.b.hand.len() { for j in 0..i { if this.alike(i, j) { return true; } } } false }

/* ---- The other screens ---- */
fn draw_title(words, says, y) { rect(0.06, y, 0.88, if says == "" { 0.11 } else { 0.165 }, 0.045, "shade"); text(words, 0.5, y + 0.056, fits(words, 0.8, 0.066), "light"); if says != "" { text(says, 0.5, y + 0.122, fits(says, 0.82, 0.041), "gold"); } }
fn draw_doors() {
    this.look_room(); this.draw_room(this.wing()); let n = this.doors.len(); let s = style(this.wing());
    for i in 0..n {
        let x = (i - (n - 1) / 2.0) * [0.0, 0.0, 2.3, 2.05, 1.6][n]; let d = this.doors[i]; let color = switch d.kind { "fight" => "#8a5a36", "hard" => "#a03348", "keeper" => "#7a35b0", "shop" => "#2f8f6a", "rest" => "#d9823a", _ => "#3f78c0" };
        solid_block(#{ x: x, y: 1.05, z: -3.75, w: 1.6, h: 2.1, d: 0.3, round: 0.1, color: s.stone, look: "stone" }); solid_can(#{ x: x, y: 2.1, z: -3.75, w: 1.6, h: 0.3, tilt: 90, color: s.stone, look: "stone" });
        solid_block(#{ x: x, y: 0.95, z: -3.58, w: 1.16, h: 1.9, d: 0.12, round: 0.05, color: color, look: "wood" }); solid_can(#{ x: x, y: 1.9, z: -3.58, w: 1.16, h: 0.12, tilt: 90, color: color, look: "wood" });
        solid_ball(#{ x: x + 0.4, y: 0.95, z: -3.45, size: 0.15, color: "gold" });
        solid_ball(#{ x: x, y: 2.95, z: -3.6, size: 0.24, color: s.lamp, look: "glow" });
    }
    this.draw_you(0.0, 1.7, 1.15, 180.0 + wave(0.7, 0) * 30.0, "happy", 0.0);
    if this.talking() { return; }
    this.draw_top();
    draw_title(wing_name(this.wing()), "Floor " + this.run.floor + (if n == 1 { ". Somebody important is home" } else { ". Which door?" }), 0.11);
    for i in 0..n {
        let d = this.doors[i]; let p = this.three(i, n); let y = 1.02;
        rect(p.x, y, p.w, 0.52, 0.045, "panel"); let mid = p.x + p.w / 2.0;
        let color = switch d.kind { "fight" => "hit", "hard" => "bad", "keeper" => "king", "shop" => "good", "rest" => "#e8862e", _ => "blue" };
        rect(p.x + 0.012, y + 0.012, p.w - 0.024, 0.07, 0.034, color); text(this.door_title(d), mid, y + 0.049, fits(this.door_title(d), p.w - 0.05, 0.043), "light");
        if d.foes != () { let k = d.foes.len(); let size = [0.0, 0.17, 0.13, 0.1][k]; for j in 0..k { let f = content("foe " + d.foes[j]); goo(#{ name: "door" + i + "-" + j, x: mid + (j - k / 2.0) * size * 1.02, y: y + 0.255 - size, size: size, color: f.color, eyes: f.eyes, mood: "angry" }); } }
        else if d.kind == "rest" { sign("bolt", mid - 0.03, y + 0.1, 0.06, 0.07, "gold"); sign("petal", mid - 0.07, y + 0.1, 0.14, 0.15, "#ff8a3d"); }
        else if d.kind == "shop" { draw_button_sign(mid - 0.07, y + 0.105, 0.14); }
        else { text("?", mid, y + 0.18, 0.15, "blue"); }
        text_box(door_says(d), p.x + 0.02, y + 0.272, p.w - 0.04, 0.12, 0.041, "ink");
        let gift = this.door_gift(d); if gift != "" { rect(p.x + 0.015, y + 0.42, p.w - 0.03, 0.075, 0.035, "gold"); text(gift, mid, y + 0.459, fits(gift, p.w - 0.05, 0.038), "ink"); }
    }
}
fn draw_prize() {
    this.look_room(); this.draw_room(this.wing()); this.draw_you(0.0, 1.3, 1.1, 0.0, "joy", 0.0); this.draw_top();
    let c = this.prize.charms;
    if c.len() == 3 {
        draw_title("Choose a charm", "It helps you for the whole climb", 0.2);
        for i in 0..3 { let p = this.three(i, 3); let d = content("charm " + c[i]); rect(p.x, 0.55, p.w, 0.56, 0.05, "panel"); draw_charm(c[i], p.x + 0.06, 0.575, p.w - 0.12); text(d.name, p.x + p.w / 2.0, 0.81, fits(d.name, p.w - 0.03, 0.042), "ink"); text_box(d.says, p.x + 0.02, 0.85, p.w - 0.04, 0.23, 0.04, "ink"); }
        return;
    }
    draw_title("Take a card?", "+" + counted(this.prize.coins, "button"), 0.2);
    if c.len() == 1 { let d = content("charm " + c[0]); rect(0.05, 0.395, 0.9, 0.12, 0.045, "panel"); draw_charm(c[0], 0.065, 0.405, 0.1); text_box(d.name + ": " + d.says, 0.18, 0.405, 0.75, 0.1, 0.04, "ink"); }
    for i in 0..3 { let p = this.three(i, 3); this.draw_one(this.prize.cards[i], 1, -1, p.x, 0.55, p.w, true); }
    rect(0.1, 1.09, 0.8, 0.075, 0.037, "shade"); text((if demo() { "Blue's" } else { "Your" }) + " deck has " + counted(this.run.deck.len(), "card"), 0.5, 1.129, 0.041, "light");
    draw_button(#{ x: 0.27, y: 1.3, w: 0.46, h: 0.12 }, "No, Thank You", "off", true);
}
fn stall_place(i) { if i < 3 { let p = this.three(i, 3); #{ x: p.x, y: 0.3, w: p.w, h: 0.59 } } else { #{ x: 0.05, y: 0.92 + (i - 3) * 0.172, w: 0.9, h: 0.155 } } }
fn stall_name(s) { switch s.kind { "card" => card_of(s.id).name, "charm" => content("charm " + s.id).name, "tidy" => "Tidy up", _ => "Hot soup" } }
fn stall_says(s) { switch s.kind { "card" => this.words_of(card_of(s.id), 1, -1), "charm" => content("charm " + s.id).says, "tidy" => "Take a card out of your deck.", _ => "Mend 20 hearts." } }
fn draw_price(price, mid, y) { let can = price <= this.run.coins; rect(mid - 0.085, y, 0.17, 0.066, 0.033, if can { "good" } else { "off" }); draw_button_sign(mid - 0.072, y + 0.011, 0.044); text(price, mid + 0.025, y + 0.035, 0.042, "light"); }
fn draw_shop_room() {
    this.look_room(); this.draw_room(this.wing()); this.draw_top();
    draw_title("The Stall", "Buttons are money here", 0.105);
    for i in 0..this.stall.len() {
        let s = this.stall[i]; let p = this.stall_place(i);
        if s.sold { rect(p.x, p.y, p.w, if i < 3 { 0.5 } else { p.h }, 0.045, "shade"); text("Sold", p.x + p.w / 2.0, p.y + (if i < 3 { 0.25 } else { p.h / 2.0 }), 0.05, "light"); continue; }
        if i < 3 { this.draw_one(s.id, 1, -1, p.x, p.y, p.w, true); this.draw_price(s.price, p.x + p.w / 2.0, p.y + 0.515); continue; }
        rect(p.x, p.y, p.w, p.h, 0.045, "panel");
        if s.kind == "charm" { draw_charm(s.id, p.x + 0.02, p.y + 0.02, 0.115); } else { plain_oval(p.x + 0.02, p.y + 0.02, 0.115, 0.115, fade(if s.kind == "tidy" { "odd" } else { "heart" }, 0.25)); sign(if s.kind == "tidy" { "cross" } else { "heart" }, p.x + 0.043, p.y + 0.043, 0.07, 0.07, if s.kind == "tidy" { "odd" } else { "heart" }); }
        text(this.stall_name(s), p.x + 0.16 + this.stall_name(s).len() * 0.0125, p.y + 0.04, 0.045, "ink"); text_box(this.stall_says(s), p.x + 0.155, p.y + 0.066, 0.53, 0.08, 0.036, "ink");
        this.draw_price(s.price, p.x + 0.795, p.y + 0.045);
    }
    draw_button(#{ x: 0.3, y: 1.46, w: 0.4, h: 0.115 }, "Go On", "blue", true);
}
fn draw_rest() {
    this.look_room(); this.draw_room(this.wing());
    for k in 0..5 { let a = k * 1.257; solid_can(#{ x: sin(a) * 0.3, y: 0.12, z: -0.6 + cos(a) * 0.3, w: 0.16, h: 0.75, tilt: 78, turn: k * 72, color: "#8a5530", look: "wood" }); }
    for k in 0..3 { solid_ball(#{ x: (k - 1) * 0.2, y: 0.45 + abs(wave(5.0, k)) * 0.08, z: -0.6, w: 0.36, h: 0.75 - abs(k - 1) * 0.25 + wave(7.0, k) * 0.08, color: ["#ff8a3d", "#ffd35e", "#ff6b3d"][k], look: "glow" }); }
    this.draw_you(-1.15, 0.2, 1.1, 50.0, "sleepy", 0.0); solid_goo(#{ name: "tuck", x: 1.15, y: 0, z: 0.0, size: 1.05, turn: -50, color: "#4aa89a", mood: "happy", wears: ["monocle", "moustache"] });
    this.draw_top(); draw_title("A Warm Fire", "Tuck saved " + (if demo() { "Blue" } else { "you" }) + " a seat", 0.11);
    for i in 0..2 { let x = [0.05, 0.52][i]; rect(x, 1.05, 0.43, 0.4, 0.05, "panel"); sign(["heart", "star"][i], x + 0.135, 1.07, 0.16, 0.16, ["heart", "gold"][i]); text(["Rest", "Improve"][i], x + 0.215, 1.275, 0.058, "ink"); text_box(["Mend " + counted(this.rest_much(), "heart"), "Make a card better for good"][i], x + 0.03, 1.31, 0.37, 0.12, 0.041, "ink"); }
}
fn draw_odd() {
    let o = content("odds")[this.odd];
    this.look_room(); this.draw_room(this.wing()); this.draw_you(-1.2, 0.5, 1.05, 60.0, "happy", 0.0);
    solid_goo(#{ name: "odd" + this.odd, x: 0.85, y: 0, z: -0.3, size: 1.45, turn: -25, color: o.color, mood: "happy", wears: o.wears });
    this.draw_top(); draw_title(o.who, "", 0.11);
    rect(0.05, 0.86, 0.9, 0.165, 0.05, "panel"); plain_rect(0.66, 0.845, 0.035, 0.035, 0.004, "panel", 45); text_box(o.says, 0.08, 0.875, 0.84, 0.135, 0.048, "ink");
    for i in 0..o.choices.len() { let c = o.choices[i]; let y = 1.06 + i * 0.165; let can = this.odd_can(c); rect(0.07, y, 0.86, 0.145, 0.045, if can { "blue" } else { "off" }); text(c[0], 0.5, y + 0.048, 0.05, "light"); text(if can { c[1] } else { "Not enough buttons" }, 0.5, y + 0.104, fits(c[1], 0.8, 0.039), "#e6eeff"); }
}
fn draw_grid(names, counts, marked) {
    for i in 0..names.len() {
        let p = grid_place(i, names.len()); let on = names[i] == marked;
        if on { rect(p.x - 0.009, p.y - 0.009, p.w + 0.018, p.w * 1.42 + 0.018, 0.028, "gold"); }
        this.draw_one(names[i], 1, -1, p.x, p.y, p.w, this.mode != "pick" || this.over_it != "" || this.may_pick(names[i]));
        if counts.len() > 0 && counts[i] > 1 { let low = p.y + p.w * 1.42 - if card_of(names[i]).name.len() > 8 { 0.116 } else { 0.094 }; plain_oval(p.x + p.w - 0.05, low, 0.056, 0.056, "gold"); text(counts[i], p.x + p.w - 0.022, low + 0.029, 0.04, "ink"); }
    }
}
fn draw_pick() {
    this.look_room(); this.draw_room(this.wing()); plain_rect(-1.6, -0.5, 4.2, 2.6, 0.0, "shade");
    let k = this.deck_kinds();
    text(this.pick_verb() + " a card" + if this.pick.what == "tidy" && this.pick.price == 0 { "" } else { "" }, 0.5, 0.08, 0.07, "light");
    this.draw_grid(k.names, k.counts, this.chosen);
    if this.chosen != "" { this.draw_words(this.chosen, if this.pick.what == "better" { this.chosen + "+" } else { "" }); }
    draw_button(#{ x: 0.04, y: 1.46, w: 0.44, h: 0.115 }, if this.pick.back == "shop" { "Back" } else { "Leave Them All" }, "off", true);
    if this.chosen != "" { draw_button(#{ x: 0.52, y: 1.46, w: 0.44, h: 0.115 }, this.pick_verb(), "good", true); }
}
// What a card does, and what it would do when it's better
fn draw_words(c, better) {
    let d = card_of(c); rect(0.03, 1.27, 0.94, 0.17, 0.045, "panel");
    if better == "" { this.draw_part_line(d, 0.055, 1.292); text_box(this.words_of(d, 1, -1), 0.055, 1.326, 0.89, 0.105, 0.042, "ink"); return; }
    let e = card_of(better); text_box(d.name + " (" + d.cost + "): " + this.words_of(d, 1, -1), 0.05, 1.28, 0.42, 0.15, 0.036, "ink"); sign("arrow", 0.473, 1.33, 0.05, 0.05, "good"); text_box(e.name + " (" + e.cost + "): " + this.words_of(e, 1, -1), 0.535, 1.28, 0.42, 0.15, 0.036, "good");
}
fn draw_over() {
    plain_rect(-1.6, -0.5, 4.2, 2.6, 0.0, "#17103af2");
    let deck = this.over_it == "deck"; let known = content("cards") + this.opened("card");
    if deck { let k = this.deck_kinds(); text(if demo() { "Blue's Deck" } else { "Your Deck" }, 0.5, 0.075, 0.07, "light"); this.draw_grid(k.names, k.counts, this.look_at); }
    else {
        let all = this.book_kinds(); text("Book of Cards", 0.5, 0.055, 0.062, "light");
        let next = this.next_open(); let words = if next == () { if demo() { "Everything is open" } else { "You've opened everything" } } else { "Next: " + (switch next[1] { "card" => "a card", "charm" => "a charm", _ => content("bags")[next[2]].name }) + ", in " + (next[0] - this.known.sparks) + (if next[0] - this.known.sparks == 1 { " battle" } else { " battles" }) };
        text(words, 0.5, 0.115, 0.04, "gold");
        for i in 0..all.len() { let p = grid_place(i, all.len()); if known.contains(all[i]) { if all[i] == this.look_at { rect(p.x - 0.007, p.y - 0.007, p.w + 0.014, p.w * 1.42 + 0.014, 0.02, "gold"); } this.draw_one(all[i], 1, -1, p.x, p.y, p.w, true); } else { rect(p.x, p.y, p.w, p.w * 1.42, 0.014, "#3b3263"); sign("star", p.x + p.w * 0.25, p.y + p.w * 0.45, p.w * 0.5, p.w * 0.5, "off"); } }
    }
    if this.look_at != "" && (deck || known.contains(this.look_at)) { this.draw_words(this.look_at, ""); }
    else if deck { let n = this.run.charms.len(); let w = min(0.11, 0.92 / max(n, 1) - 0.01); for i in 0..n { draw_charm(this.run.charms[i], 0.04 + i * (w + 0.01), 1.3, w); } }
    draw_button(#{ x: 0.3, y: 1.46, w: 0.4, h: 0.115 }, "Back", "blue", true);
    if deck && this.mode != "battle" { rect(0.735, 1.47, 0.235, 0.095, 0.04, "off"); text("Home", 0.8525, 1.52, 0.042, "light"); }
}
// The castle from outside, with a light in every floor you've been to
fn draw_castle(lit, high) {
    camera(0.0, 3.4, 13.0, 0.0, high, 0.0, 36.0);
    sky("#191445", "#7a4fb5"); haze("#5a3f9a", 18.0, 44.0); sunlight(-0.5, 0.6, 0.6, 0.7);
    if model("castle") {
        solid_ball(#{ x: 0, y: -3.2, z: -1, w: 15, h: 7.2, d: 11, color: "#4f9a62", look: "grass" });
        let wall = "#8f7fc4"; let roof = "#5b35a8";
        for t in [[0.0, 1.55, 6.1, -0.6], [-1.75, 1.1, 3.6, 0.0], [1.75, 1.1, 4.5, -0.1]] {
            solid_can(#{ x: t[0], y: t[2] / 2.0 + 0.2, z: t[3], w: t[1] * 1.15, h: t[2], top: 0.9, color: wall, look: "stone" });
            solid_can(#{ x: t[0], y: t[2] + 0.3, z: t[3], w: t[1] * 1.35, h: 0.3, round: 0.06, color: "#b3a4e0", look: "stone" });
            solid_can(#{ x: t[0], y: t[2] + 1.15, z: t[3], w: t[1] * 1.4, h: 1.5, top: 0, color: roof }); solid_ball(#{ x: t[0], y: t[2] + 1.95, z: t[3], size: 0.2, color: "gold" });
        }
        solid_block(#{ x: 0, y: 0.9, z: 0.55, w: 3.4, h: 1.6, d: 0.7, color: wall, look: "stone" }); for k in 0..6 { solid_block(#{ x: (k - 2.5) * 0.6, y: 1.8, z: 0.55, w: 0.36, h: 0.3, d: 0.75, round: 0.04, color: "#b3a4e0", look: "stone" }); }
        solid_block(#{ x: 0, y: 0.7, z: 0.93, w: 0.9, h: 1.1, d: 0.1, color: "#6a4028", look: "wood" }); solid_can(#{ x: 0, y: 1.25, z: 0.93, w: 0.9, h: 0.1, tilt: 90, color: "#6a4028", look: "wood" });
        end_model();
    }
    solid_model("castle", #{ x: 0, y: 0, z: 0 });
    for i in 0..15 { let w = i / 5; let k = i % 5; let x = [-1.75, 1.75, 0.0][w]; let y = [1.05, 1.15, 2.5][w] + k * [0.55, 0.7, 0.72][w]; let z = [0.0, -0.1, -0.6][w] + [0.62, 0.62, 0.86][w] - k * 0.015; let on = i < lit; solid_ball(#{ x: x, y: y, z: z, w: 0.26, h: 0.36, d: 0.08, color: if on { "#ffd97a" } else { "#3a2f6e" }, look: if on { "glow" } else { "plain" } }); }
    for k in 0..18 { solid_ball(#{ x: (luck(k) - 0.5) * 17.0, y: 3.0 + luck(k + 40) * 8.0, z: -9.0, size: 0.05 + abs(wave(1.0 + luck(k), k)) * 0.04, color: "#ffffff", look: "glow" }); }
}
fn draw_home() {
    this.draw_castle(this.known.best, 1.9);
    this.draw_you(0.0, 3.6, 1.0, 180.0 + wave(0.6, 0) * 50.0, "happy", 0.0);
    draw_title("Deck of Goos", if this.known.wins > 0 { "The King played " + this.known.wins + (if this.known.wins == 1 { " time" } else { " times" }) } else if this.known.best > 0 { "Best climb: floor " + this.known.best + " of 15" } else { "Fifteen floors, and a King who won't come down" }, 0.03);
    if this.known.wins > 0 { draw_button(#{ x: 0.25, y: 0.815, w: 0.5, h: 0.095 }, "Hard: " + this.crown_name(), "king", true); }
    let bags = this.bags();
    if bags.len() > 1 { for i in 0..bags.len() { let p = this.three(i, bags.len()); let b = content("bags")[bags[i]]; let on = bags[i] == this.known.bag; rect(p.x, 0.93, p.w, 0.25, 0.045, if on { "gold" } else { "panel" }); goo(#{ name: "bag" + i, x: p.x + p.w / 2.0 - 0.055, y: 0.945, size: 0.11, color: b.goo }); text(if demo() && b.name == "Your Bag" { "Blue's Bag" } else { b.name }, p.x + p.w / 2.0, 1.085, 0.04, "ink"); text_box(b.says, p.x + 0.015, 1.105, p.w - 0.03, 0.07, 0.033, "ink"); } }
    let waits = this.run != ();
    draw_button(#{ x: 0.2, y: 1.215, w: 0.6, h: 0.15 }, if waits { "On to Floor " + this.run.floor } else { "Climb" }, "good", true);
    if waits { draw_button(#{ x: 0.04, y: 1.4, w: 0.45, h: 0.11 }, "New Climb", "off", true); }
    draw_button(#{ x: if waits { 0.51 } else { 0.27 }, y: 1.4, w: if waits { 0.45 } else { 0.46 }, h: 0.11 }, "Book of Cards", "blue", true);
}
fn draw_between() {
    let up = this.mode != "fallen";
    if this.mode == "won" { this.draw_castle(15, 1.9); this.draw_you(-0.8, 2.3, 1.2, 20.0, "joy", abs(wave(5.0, 0)) * 0.25); solid_goo(#{ name: "king", x: 0.8, y: 0, z: 2.2, size: 1.5, turn: -20, color: "king", mood: "joy", wears: ["crown", "cape"] }); }
    else {
        this.look_room(); this.draw_room(this.wing());
        for k in 0..7 { solid_block(#{ x: 1.6, y: 0.12 + k * 0.24, z: -1.2 - k * 0.42, w: 1.9, h: 0.24 + k * 0.02, d: 0.5, round: 0.04, color: style(this.wing()).stone, look: "stone" }); }
        this.draw_you(-0.5, 0.6, 1.25, 0.0, if up { "joy" } else { "dizzy" }, if up { abs(wave(4.0, 0)) * 0.2 } else { 0.0 });
    }
    if this.talking() { return; }
    if this.mode == "won" {
        draw_title("The Castle Is Awake!", "The King beaten at cards, on floor 15", 0.03);
        rect(0.1, 1.1, 0.8, 0.21, 0.05, "panel"); let r = this.run; text(r.cheered + " foes cheered up, " + r.squished + " squishes", 0.5, 1.15, 0.042, "ink"); text(if r.falls == 0 { "Without a single fall" } else { r.falls + (if r.falls == 1 { " fall" } else { " falls" }) + " on the way" }, 0.5, 1.205, 0.042, "ink"); text("Crown " + this.known.crown + " is open, for a harder climb", 0.5, 1.26, 0.038, "king");
        draw_button(#{ x: 0.25, y: 1.36, w: 0.5, h: 0.14 }, "Go Home", "good", true); return;
    }
    this.draw_top();
    if this.mode == "landing" { draw_title("A Landing!", "All " + (if demo() { "Blue's" } else { "your" }) + " hearts are mended", 0.14); rect(0.08, 1.06, 0.84, 0.17, 0.05, "panel"); text_box(if demo() { "A fall only slides back to here." } else { "If you fall, you only slide back to here." }, 0.12, 1.075, 0.76, 0.14, 0.048, "ink"); draw_button(#{ x: 0.25, y: 1.3, w: 0.5, h: 0.14 }, "Climb On", "good", true); return; }
    draw_title("Whoops, a Slide!", "Down to " + if this.wing() == 0 { "the front door" } else { "the last landing" }, 0.14);
    rect(0.05, 0.995, 0.9, 0.2, 0.05, "panel"); text(if demo() { "Blue keeps the deck and the charms." } else { "You keep your deck and your charms." }, 0.5, 1.045, 0.041, "ink"); text("+6 hearts, from getting up again", 0.5, 1.095, 0.041, "good"); text("-" + counted((this.lost), "button") + ", lost on the way down", 0.5, 1.145, 0.041, "bad");
    draw_button(#{ x: 0.2, y: 1.24, w: 0.6, h: 0.14 }, "Climb Again", "good", true); draw_button(#{ x: 0.29, y: 1.41, w: 0.42, h: 0.1 }, "End This Climb", "off", true);
}
fn draw() {
    switch this.mode { "home" => this.draw_home(), "doors" => this.draw_doors(), "battle" => this.draw_battle(), "prize" => this.draw_prize(), "shop" => this.draw_shop_room(), "rest" => this.draw_rest(), "odd" => this.draw_odd(), "pick" => this.draw_pick(), _ => this.draw_between() }
    if this.over_it != "" { this.draw_over(); }
    if demo() { this.draw_aim(); }
    this.draw_talk();
}

/* ---- A demo: it climbs the castle at the highest crown, a bag after another, and points at each choice before it makes it ---- */
fn demo_begin() {
    let game = start(());
    // (Everything is open, and it plays the hardest there is)
    game.known.sparks = 90; game.known.crown = 5; game.known.crown_at = 5;
    game.auto = #{ t: 0.0, aim: "", climbs: 0, home: 0, looked: false, peek: 0 };
    this = game;
}

fn demo_turn(seconds) {
    this.auto.t += seconds;
    if this.talking() {
        this.auto.aim = "";
        if this.auto.t > 2.0 { this.auto.t = 0.0; this.go_on(); }
        return;
    }
    if this.mode == "battle" && this.over_it == "" && (this.b.phase != "you" || this.wait > 0.0 || this.b.act != ()) { this.auto.t = 0.0; this.auto.aim = ""; return; }
    if this.auto.aim == "" {
        let rest = switch this.mode { "battle" => 0.3, "won" | "landing" | "fallen" => 3.0, _ => 0.7 };
        if this.auto.t < rest { return; }
        this.auto.aim = this.demo_choose(); this.auto.t = 0.0;
        return;
    }
    if this.auto.t < (if this.mode == "battle" { 0.65 } else { 1.0 }) { return; }
    let id = this.auto.aim;
    this.auto.aim = ""; this.auto.t = 0.0;
    this.on_spot(id);
}

// A gold frame around what it's about to press
fn draw_aim() {
    if this.auto == () || this.auto.aim == "" || this.talking() { return; }
    for s in this.spots() {
        if s.id == this.auto.aim { frame(s.x - 0.006, s.y - 0.006, s.w + 0.012, s.h + 0.012, 0.035, 0.009 + abs(wave(3.0, 0)) * 0.004, "gold"); return; }
    }
}

// How good a card is to have
fn demo_rank(c) {
    let all = ["grumble", "poke", "bubble", "breath", "tea", "coat", "bump", "quick", "hop", "shoo", "jump", "bop", "glue", "tickle", "dew", "slide", "scarf", "sprout", "roll", "spit", "splat", "bigbubble", "sneeze", "wrap", "laugh", "stew", "twin", "elbow", "party", "rush", "snowball", "pep", "flop", "mist", "spring", "mirror", "nest", "swamp", "fountain", "brave", "rain"];
    let at = all.index_of(plain_name(c));
    (if at < 0 { 9 } else { at }) * 2 + if is_better(c) { 6 } else { 0 }
}
// What a card in hand is worth now, against a foe, with so much coming at you
fn demo_worth(card, foe, need) {
    let d = card_of(card[0]); let size = card[1]; let b = this.b; let you = b.you;
    let many = this.up_foes().len(); let hp = foe.hp + foe.bubble; let early = min(hp / 25.0, 3.0);
    let sum = 0.0;
    for f in d.fx {
        let n = much(f, size); let kind = f[0]; let hit = -1;
        switch kind {
            "hit" => { hit = (n + you.pep + this.grown(card[2])) * if f.len() > 2 { f[2] } else { 1 }; }
            "all" => { hit = n + you.pep; }
            "bump" => { hit = you.bubble * n + you.pep; }
            "rush" => { hit = (b.played + 1) * n + you.pep; }
            "party" => { hit = b.squishes * n + you.pep; }
            _ => {}
        }
        if hit >= 0 {
            if foe.tickle > 0 { hit = hit * 3 / 2; }
            sum += (min(hit, hp) + if hit >= hp { 8 } else { 0 }) * if kind == "all" { many } else { 1 } * 1.0;
            continue;
        }
        sum += switch kind {
            "bubble" => min(n, max(need, 0)) * 1.15,
            "goop" => min(n * 2, hp) * 1.0,
            "goopall" => min(n * 2, hp) * many * 1.0,
            "tickle" | "tickleall" => 3.0,
            "sleepy" | "sleepyall" => if need > 0 { 4.0 } else { 1.0 },
            "pep" => n * 4.0 * early,
            "thorns" => n * 2.0 * early,
            "nest" => n * 1.8 * early,
            "mist" => n * 3.5 * early * many,
            "spring" => 5.0 * early,
            "draw" => 3.0 * n,
            "drops" => 12.0,
            "mend" => n * 1.0,
            "extra" | "twin" => 3.0,
            "sweep" => 0.5,
            _ => 0.0
        };
    }
    sum
}
fn demo_fight() {
    let b = this.b; let hand = b.hand;
    // Two alike squish, the best pair first
    if b.squish_left > 0 {
        let best = -1; let one = -1; let two = -1;
        for i in 0..hand.len() { for j in 0..i { if this.alike(i, j) { let worth = demo_rank(hand[i][0]) + hand[i][1] * 20; if worth > best { best = worth; one = i; two = j; } } } }
        if one >= 0 { return if b.pick == one { "h" + two } else if b.pick == two { "h" + one } else { "h" + one }; }
    }
    // The foe with the least hearts goes first
    let at = -1; let coming = 0;
    for i in this.up_foes() {
        if at < 0 || b.foes[i].hp < b.foes[at].hp { at = i; }
        for p in b.foes[i].plan { if p[0] == "hit" { coming += this.after_tickle(b.foes[i], p[1]) * if p.len() > 2 { p[2] } else { 1 }; } }
    }
    let need = coming - b.you.bubble;
    let best = 0.2; let card = -1;
    for i in 0..hand.len() {
        if !this.can_afford(i) { continue; }
        let worth = this.demo_worth(hand[i], b.foes[at], need) / max(card_of(hand[i][0]).cost * 1.0, 0.3);
        if worth > best { best = worth; card = i; }
    }
    if card < 0 { "end" } else if b.pick == card { "e" + at } else { "h" + card }
}
fn demo_choose() {
    let auto = this.auto;
    // A look at the deck or the book: a card of it, and back
    if this.over_it != "" {
        this.auto.peek += 1;
        return if this.auto.peek == 1 { "d3" } else { "shut" };
    }
    let run = this.run;
    let share = if run == () { 1.0 } else { run.hp * 1.0 / run.most };
    switch this.mode {
        "home" => {
            this.auto.home += 1;
            let bags = this.bags(); let bag = bags[auto.climbs % bags.len()];
            if this.auto.home == 1 { this.auto.peek = 0; return "book"; }
            if this.auto.home == 2 { return "bag" + bag; }
            "climb"
        }
        "doors" => {
            if !this.auto.looked && run.floor >= 2 { this.auto.looked = true; this.auto.peek = 0; return "deck"; }
            let best = -1; let at = 0;
            for i in 0..this.doors.len() {
                let want = switch this.doors[i].kind {
                    "rest" => if share < 0.8 { 9 } else { 6 },
                    "hard" => if share > 0.75 { 8 } else { 0 },
                    "shop" => if run.coins > 75 { 7 } else { 1 },
                    "odd" => 5,
                    _ => if share < 0.4 { 2 } else { 6 }
                };
                if want >= best { best = want; at = i; }
            }
            "in" + at
        }
        "battle" => this.demo_fight(),
        "prize" => {
            if this.prize.charms.len() == 3 { return "charm0"; }
            let best = -1; let at = 0;
            for i in 0..3 { let c = this.prize.cards[i]; let worth = demo_rank(c) + if run.deck.contains(c) { 12 } else { 0 }; if worth > best { best = worth; at = i; } }
            if demo_rank(this.prize.cards[at]) > 20 && run.deck.len() < 22 { "take" + at } else { "pass" }
        }
        "shop" => {
            for i in 0..this.stall.len() {
                let s = this.stall[i];
                if s.sold || s.price > run.coins { continue; }
                if (s.kind == "charm" || s.kind == "tidy") || (s.kind == "card" && demo_rank(s.id) > 50) || (s.kind == "soup" && share < 0.6) { return "buy" + i; }
            }
            "on"
        }
        "rest" => if share < 0.6 { "mend" } else { "better" },
        "odd" => { let o = content("odds")[this.odd]; for i in 0..o.choices.len() { if this.odd_can(o.choices[i]) { return "odd" + i; } } "odd0" }
        "pick" => {
            if this.chosen != "" { return "do"; }
            let names = this.deck_kinds().names; let best = -1000; let at = -1;
            for i in 0..names.len() {
                if !this.may_pick(names[i]) { continue; }
                let worth = if this.pick.what == "tidy" { -demo_rank(names[i]) } else { demo_rank(names[i]) };
                if worth > best { best = worth; at = i; }
            }
            if at < 0 { "back" } else { "d" + at }
        }
        "won" => { this.auto.climbs += 1; this.auto.home = 0; this.auto.looked = false; "leave" }
        _ => "up"
    }
}
