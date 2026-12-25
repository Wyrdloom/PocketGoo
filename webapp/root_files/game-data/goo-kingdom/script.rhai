// Goo Kingdom. After Goo Realms: the King has gone home, and somebody has to mend the Goo Lands.
//
// A season goes: `court` (two requests, one after the other, with `reply` after each answer), `send` (friends to the lands,
// with `job` to choose what they do there), then `turn`, which adds it all up. What's in store is always in the order
// food, cheer, stone, color. Nothing runs below 0 and nothing ends the game: a land just asks for help.
//
// In the `ask_` lists of `content`, each request has `who`, `says`, and `answers`. An answer `does` something to the four stores, has a `lean`
// (all: ask everybody, you: decide yourself, king: be kind to the King, merry: the silly way), says what comes of it in
// `then`, and may give `sets` (what's remembered), `later` ([seasons, a request or a piece of news]), and `joins` (a friend).
// A request's `from` is how many lands must be open (5 is after the story), `needs` what must be remembered, `led` means it
// only comes from another answer, and `once` that it never comes back.

fn start(puzzle) {
    let game = #{
        phase: "court", season: 0, have: [52, 48, 46, 46], open: 1,
        lands: [new_land(8), new_land(0), new_land(0), new_land(0)],
        team: ["sprig", "pebble"], jobs: #{}, picked: "sprig", at: 0,
        line: [], ask: (), reply: (), second: false,
        seen: #{}, flags: [], later: [[1, "king1"]], mem: [], lean: #{ all: 0, you: 0, king: 0, merry: 0 }, answered: 0,
        ends: [], ended: "", back: "", book: -1, page: 0, law_year: -1, wish: (), wishes: [], decorated: 0,
        told: [], talk: [], said: 0, quiet: 0.0, wait: 0.0, events: [], sum: [0, 0, 0, 0], gift: (), before: "", spin: 0.0, marks: [], places: [], fin: 0
    };
    game.tell("start");
    game.call_court();
    game
}
fn new_land(p) { #{ p: p, law: -1, sad: -1, deco: 0, came: 0 } }

fn theme() { #{ panel: "panel", ink: "ink", light: "light", star: "star", good: "good", bad: "bad", button: "button", off: "off", shade: "shade" } }

fn goods() { ["food", "cheer", "stone", "color"] }
fn time_of_year(n) { ["Spring", "Summer", "Autumn", "Winter"][n % 4] }
fn step_of(land) { min(land.p / 20, 5) }
fn person(who) { content("people")[who] }
// What somebody wears, as the crown goes to whoever you chose
fn wears_of(who, wears) {
    if this.ended == "" { return wears; }
    if who == "king" { return if this.ended == "king" { ["crown", "cape"] } else { wears }; }
    if this.ended == "you" && who == "you" { return ["crown", "backpack"]; }
    if this.ended == "merry" && who == ["boing", "moss", "sprig", "you", "bog", "thorn"][this.season % 6] { return ["crown"]; }
    wears
}
fn card_top() { 0.84 }
fn restored() { let sum = 0; for l in this.lands { sum += min(l.p, 100); } sum / 400.0 }

/* ---- Who comes to ask ---- */

// The requests are in several lists, by land and by what leads to them
fn ask_lists() { ["ask_king", "ask_woods", "ask_ruins", "ask_swamp", "ask_castle", "ask_laws", "ask_after"] }
fn request(id) { for list in ask_lists() { let r = spot_named(content(list), id); if r != () { return r; } } () }

// Two for each season: first whoever was going to come back, then others by chance
fn call_court() {
    this.line = [];
    let left = [];
    let who = [];
    for l in this.later {
        if l[0] <= this.season && this.line.len() < 2 && !l[1].starts_with("n_") { this.line.push(l[1]); who.push(request(l[1]).who); } else { left.push(l); }
    }
    this.later = left;
    let from = if this.ended != "" { 5 } else { this.open };
    while this.line.len() < 2 {
        // (New ones first, those about the land that has just opened more often, and old ones again when none are left)
        let fresh = [];
        let old = [];
        for list in ask_lists() { for r in content(list) {
            if r.led == true || (r.from ?? 1) > from || who.contains(r.who) || this.line.contains(r.id) { continue; }
            if !this.knows(r.needs ?? []) { continue; }
            let was = this.seen[r.id];
            if was == () {
                fresh.push(r.id);
                if (r.from ?? 1) == from || r.needs != () || r.answers[0].joins != () { fresh.push(r.id); fresh.push(r.id); }
            } else if r.once != true { old.push([was, r.id]); }
        } }
        let id = "";
        if fresh.len() > 0 { id = pick(fresh); }
        else if old.len() > 0 { old.sort(|a, b| a[0] - b[0]); id = old[random(min(old.len(), 6))][1]; }
        else { break; }
        this.line.push(id);
        who.push(request(id).who);
    }
    this.next_ask();
}
fn knows(needs) { for n in needs { if !this.flags.contains(n) { return false; } } true }

fn next_ask() {
    this.reply = ();
    if this.line.len() == 0 { this.begin_send(); return; }
    let id = this.line.remove(0);
    this.second = this.line.len() == 0;
    this.ask = request(id);
    // (They remember what you told them the last time)
    this.before = "";
    for m in this.mem { if m[0] == this.ask.who { this.before = m[1]; } }
    this.phase = "court";
    sound("come");
}

// A law, as something to answer
fn ask_law(i, back) {
    let w = content("laws")[i];
    let answers = [];
    for l in w.laws { answers.push(#{ says: l.says, does: l.does, lean: l.lean, then: l.then }); }
    this.ask = #{ id: "law", who: w.who, says: w.says, answers: answers, law: i };
    this.back = back;
    this.reply = ();
    this.phase = "court";
    sound("come");
}

// What to do with the crown. The answers are the ones you've given most.
fn ask_crown() {
    let c = content("crown");
    let answers = [];
    for lean in this.ways() { answers.push(#{ says: c.answers[lean].says, does: [0, 0, 0, 0], lean: lean, then: c.answers[lean].then }); }
    this.ask = #{ id: "crown", who: c.who, says: c.says, answers: [answers[0], answers[1]] };
    this.reply = ();
    this.phase = "court";
}
// The four ways to rule, with the one you use most first. Being kind to the King counts double, as it's asked less often.
fn weight(lean) { this.lean[lean] * if lean == "king" { 5 } else { 2 } }
fn ways() { let all = [["king", this.weight("king")], ["all", this.weight("all")], ["you", this.weight("you")], ["merry", this.weight("merry")]]; all.sort(|a, b| b[1] - a[1]); let names = []; for w in all { names.push(w[0]); } names }

fn add(does) {
    for i in 0..4 { this.have[i] = limit(this.have[i] + does[i], 0, 100); }
}

fn answer(k) {
    let ask = this.ask;
    let a = ask.answers[k];
    this.reply = #{ says: a.then, does: if ask.law == () { a.does } else { [0, 0, 0, 0] }, words: a.says, joins: a.joins ?? "", lean: a.lean };
    this.quiet = 0.0;
    this.phase = "reply";
    if ask.id == "crown" { this.lean[a.lean] += 1; this.ended = a.lean; sound("win"); return; }
    if ask.law != () {
        let land = this.lands[ask.law];
        let names = content("laws")[ask.law].laws;
        if land.law >= 0 { this.forget("law_" + names[land.law].id); }
        this.lands[ask.law].law = k;
        this.flags.push("law_" + names[k].id);
        this.lean[a.lean] += 1;
        sound("law");
        return;
    }
    this.lean[a.lean] += 1;
    this.answered += 1;
    this.add(a.does);
    this.seen[ask.id] = this.season;
    for f in a.sets ?? [] { if !this.flags.contains(f) { this.flags.push(f); } }
    if a.later != () { this.later.push([this.season + a.later[0], a.later[1]]); }
    if a.joins != () && !this.team.contains(a.joins) { this.team.push(a.joins); }
    // (The last thing you said to each of them, for the book)
    let left = [];
    for m in this.mem { if m[0] != ask.who { left.push(m); } }
    left.insert(0, [ask.who, a.says, this.season]);
    this.mem = left;
    sound("yes");
}
fn forget(flag) { let left = []; for f in this.flags { if f != flag { left.push(f); } } this.flags = left; }

fn after_reply() {
    if (this.quiet ?? 1.0) < 0.35 { return; }
    sound("page");
    let id = this.ask.id;
    if id == "crown" { this.begin_end(); return; }
    if id == "law" { if this.back == "send" { this.begin_send(); } else { this.next_season(); } return; }
    this.next_ask();
}

/* ---- Sending friends out ---- */

fn begin_send() {
    this.phase = "send";
    this.ask = (); this.reply = ();
    this.back = "";
    this.pick_next();
    if this.season == 0 { this.tell("send"); }
}
fn pick_next() { this.picked = ""; for w in this.team { if this.jobs[w] == () { this.picked = w; return; } } }

fn mends(who, lands) {
    // How much one friend mends: more when everybody's cheerful, and less without anything to mend with
    let much = if who == "pebble" { 14.0 } else if who == "dither" { 7.0 } else { 10.0 };
    much * this.spirit()
}
fn spirit() { if this.have[1] >= 70 { 1.25 } else if this.have[1] < 25 { 0.8 } else { 1.0 } }
fn brings(who, good, which) {
    let best = content("helpers")[who].best;
    let much = if which == 0 { 11.0 } else { 4.0 };
    if best == goods()[good] { much *= 1.6; } else if best == "both" { much *= 0.7; }
    (much * this.spirit()).round().to_int()
}

// What a job does: to the stores, and to the land
fn job_does(who, i, what, have) {
    let land = content("lands")[i];
    let does = [0, 0, 0, 0];
    let mend = 0;
    let both = who == "dither" && what != "help";
    if what == "mend" || both && this.lands[i].p < 100 {
        let pay = min(have[2], have[3]) >= 5;
        if pay { does[2] -= 5; does[3] -= 5; }
        mend = (this.mends(who, i) * if pay { 1.0 } else { 0.65 }).round().to_int();
    }
    if what == "gather" || both { does[land.good] += this.brings(who, land.good, 0); does[land.second] += this.brings(who, land.second, 1); }
    if what == "deco" { does[2] -= 8; does[3] -= 8; does[1] += 10; }
    if what == "help" { does[this.lands[i].sad] += 12; does[1] += 3; }
    if who == "king" { does[1] += 3; }
    #{ does: does, mend: mend }
}

// What a season does with the friends sent as they are now: the same sum for what's shown before and what happens after
fn add_up() {
    let have = this.have;
    let does = [0, 0, 0, 0];
    let mend = [0, 0, 0, 0];
    let deco = [0, 0, 0, 0];
    let helped = [false, false, false, false];
    let out = 0;
    for who in this.team {
        let job = this.jobs[who];
        if job == () { continue; }
        out += 1;
        let d = this.job_does(who, job[0], job[1], have);
        for g in 0..4 { does[g] += d.does[g]; have[g] = limit(have[g] + d.does[g], 0, 100); }
        mend[job[0]] += d.mend;
        if job[1] == "deco" { deco[job[0]] += 1; }
        if job[1] == "help" { helped[job[0]] = true; }
    }
    does[1] += (this.team.len() - out) * 2;
    let steps = 0;
    let lands = content("lands");
    let laws = content("laws");
    for i in 0..this.open {
        let l = this.lands[i];
        steps += step_of(l);
        if l.sad < 0 || helped[i] { does[lands[i].good] += step_of(l); } else { does[1] -= 3; }
        if l.law >= 0 { let w = laws[i].laws[l.law].does; for g in 0..4 { does[g] += w[g]; } }
    }
    // (Everybody eats, color fades a little, and the more there is of anything, the harder it is to keep)
    does[0] -= 2 + steps / 2 + this.have[0] / 14;
    does[1] -= 2 + this.have[1] / 5;
    does[2] -= this.have[2] / 16;
    does[3] -= this.open + this.have[3] / 16;
    #{ does: does, mend: mend, deco: deco, helped: helped }
}

fn end_season() {
    let sum = this.add_up();
    let lands = content("lands");
    this.marks = [];
    let events = [];
    for i in 0..4 {
        let was = step_of(this.lands[i]);
        let p = this.lands[i].p;
        if sum.mend[i] > 0 {
            this.lands[i].p = min(p + sum.mend[i], 100);
            this.marks.push([i, "+" + (this.lands[i].p - p), "star"]);
        }
        if sum.deco[i] > 0 { this.lands[i].deco += sum.deco[i]; this.decorated += sum.deco[i]; this.marks.push([i, "Lovely!", "star"]); }
        if sum.helped[i] { this.lands[i].sad = -1; this.marks.push([i, "Thank you!", "light"]); }
        let now = step_of(this.lands[i]);
        this.lands[i].came = max(now - was, 0);
        if was < 2 && now >= 2 { events.push(["law", i]); }
        if was < 3 && now >= 3 && i < 3 && this.open == i + 1 { events.push(["open", i + 1]); }
        if was < 5 && now >= 5 { events.push(["done", i]); }
    }
    this.add(sum.does);
    this.sum = sum.does;
    this.season += 1;
    this.jobs = #{};
    this.events = events;
    this.trouble();
    this.wait = 0.0;
    this.phase = "turn";
    sound(if this.marks.len() > 0 { "mend" } else { "turn" });
}

// A store that has run out leaves one land in need of help, until somebody goes there or there's plenty again
fn trouble() {
    let sad = [];
    for i in 0..4 {
        let s = this.lands[i].sad;
        if s >= 0 && this.have[s] >= 40 { this.lands[i].sad = -1; s = -1; }
        if s >= 0 { sad.push(s); }
    }
    if this.season < 3 { return; }
    for g in 0..4 {
        if this.have[g] > 8 || sad.contains(g) { continue; }
        for k in 0..this.open {
            let i = (k + this.season) % this.open;
            if this.lands[i].sad < 0 { this.lands[i].sad = g; this.events.push(["sad", g]); sound("sad"); return; }
        }
    }
}

// After the sum: what's new in the lands, one thing after another, and then the next season
fn next_season() {
    while this.events.len() > 0 {
        let e = this.events.remove(0);
        switch e[0] {
            "law" => { this.ask_law(e[1], "turn"); return; }
            "open" => {
                this.open = e[1] + 1;
                this.lands[e[1]].p = 6;
                if e[1] == 2 && !this.team.contains("glim") { this.team.push("glim"); this.later.push([this.season + 2, "glim_king"]); }
                if e[1] == 3 { this.later.push([this.season + 1, "king3"]); this.later.push([this.season + 2, "king_join"]); this.later.push([this.season + 4, "king4"]); }
                this.tell("open" + e[1]);
            }
            "done" => { this.tell("done" + e[1]); fireworks(["star", "hero", "pie", "teal"], 0.5); sound("win"); }
            "sad" => { this.tell("sad" + e[1]); }
            _ => {}
        }
        if this.talking() { this.phase = "news"; return; }
    }
    if this.ended == "" && this.restored() >= 0.999 { this.phase = "news"; this.tell("crown"); if this.talking() { return; } this.ask_crown(); return; }
    this.end_year();
    let left = [];
    let lines = [];
    for l in this.later {
        let n = content("news")[l[1]];
        if n != () && l[0] <= this.season && lines.len() == 0 { lines.push([n.who, n.says]); this.add(n.does); this.gift = n.does; } else { left.push(l); }
    }
    this.later = left;
    this.call_court();
    if lines.len() > 0 { this.say_lines(lines); }
}

// More to say, or to do, as the talking stops
fn hush() {
    this.talk = []; this.said = 0; this.gift = ();
    if this.phase == "news" { if this.ended == "" && this.events.len() == 0 && this.restored() >= 0.999 { this.ask_crown(); } else { this.next_season(); } }
    else if this.phase == "ride" { this.phase = "fin"; this.fin = 0; sound("win"); fireworks(["star", "hero", "pie", "teal"], 0.45); }
}

/* ---- The end of the story, and what comes after ---- */

fn begin_end() {
    if !this.ends.contains(this.ended) { this.ends.push(this.ended); }
    let lines = [];
    let e = content("ends")[this.ended];
    for l in e.scene { lines.push([l[0], put_number(l[1], this.lean[this.ended])]); }
    // (What became of what you chose, two or three of them)
    let more = 0;
    for a in content("after") { if more < 3 && this.knows(a[0]) && spoke(lines, a[1]) == false { lines.insert(lines.len() - 1, [a[1], a[2]]); more += 1; } }
    this.phase = "ride";
    this.say_lines(lines);
}
fn spoke(lines, who) { for l in lines { if l[0] == who { return true; } } false }
fn put_number(words, n) { let at = words.index_of("{n}"); if at < 0 { return words; } words.sub_string(0, at) + n + words.sub_string(at + 3) }

fn go_on_without_end() {
    this.phase = "news";
    this.told.push("crown");
    this.new_wish();
    this.tell("on");
    if !this.talking() { this.next_season(); }
}

// The story again from its beginning, with the endings found so far kept
fn tell_again() {
    let ends = this.ends;
    let first = start(());
    for k in first.keys() { this[k] = first[k]; }
    this.ends = ends;
}

fn new_wish() { let all = content("wishes"); let n = this.wishes.len(); this.wish = all[n % all.len()]; this.wish.year = this.season / 4; this.decorated = 0; }
fn wish_met() {
    let w = this.wish;
    switch w.kind {
        "have" => this.have[w.good] >= w.n,
        "deco" => this.decorated >= w.n,
        "calm" => { for l in this.lands { if l.sad >= 0 { return false; } } true }
        _ => { for h in this.have { if h < w.n { return false; } } true }
    }
}
fn end_year() {
    if this.ended == "" || this.season % 4 != 0 { return; }
    if this.wish != () && this.wish.year < this.season / 4 {
        let won = this.wish_met();
        this.wishes.push(won);
        if won { this.have[1] = min(this.have[1] + 10, 100); fireworks(["star", "hero", "pie", "teal"], 0.4); sound("win"); }
    }
    this.new_wish();
}

/* ---- What can be pressed ---- */

fn high() { view_height() }

// Held sideways, with enough room on each side of the view, the scene is larger and at the left, and what's said and chosen is
// larger and at the right. Those are placed as on an upright phone, and the functions named side_ put them there, by
// [where the view's left edge goes, times as large, times as large as the scene is, where the scene's middle is]
fn side_at() {
    let b = spare()[0]; if b < 0.75 { return [0.0, 1.0, 1.0, 0.5]; }
    b = min(b, 1.2); let all = b * 2.0 + 1.0; let k = min(all * 0.47, 1.37); let scene = all - k;
    [1.0 + b - k, k, scene, scene / 2.0 - b]
}
// What's in the upper part of the view goes from its top down, and all else from its foot up
fn side_y(a, y) { if y < 0.5 { y * a[1] } else { 1.6 - (1.6 - y) * a[1] } }
fn side_spot(a, s) { let k = a[1]; if k == 1.0 { return s; } s.x = a[0] + s.x * k; s.y = side_y(a, s.y); s.w *= k; s.h *= k; s }
fn on_spot_box(a) { if a[1] == 1.0 { #{ id: "on", x: 0.0, y: 0.26, w: 1.0, h: this.high() - 0.27, label: "Go on" } } else { #{ id: "on", x: a[3] - a[2] / 2.0 + 0.02, y: 0.02, w: a[2] + a[1] - 0.04, h: 1.56, label: "Go on" } } }
fn side_rect(a, x, y, w, h, round, color) { let k = a[1]; if k == 1.0 { rect(x, y, w, h, round, color); return; } rect(a[0] + x * k, side_y(a, y), w * k, h * k, round * k, color); }
fn side_plain_rect(a, x, y, w, h, color) { let k = a[1]; if k == 1.0 { plain_rect(x, y, w, h, color); return; } plain_rect(a[0] + x * k, side_y(a, y), w * k, h * k, color); }
fn side_oval(a, x, y, w, h, color) { let k = a[1]; if k == 1.0 { oval(x, y, w, h, color); return; } oval(a[0] + x * k, side_y(a, y), w * k, h * k, color); }
fn side_sign(a, kind, x, y, w, h, color) { let k = a[1]; if k == 1.0 { sign(kind, x, y, w, h, color); return; } sign(kind, a[0] + x * k, side_y(a, y), w * k, h * k, color); }
fn side_plain_sign(a, kind, x, y, w, h, color) { let k = a[1]; if k == 1.0 { plain_sign(kind, x, y, w, h, color); return; } plain_sign(kind, a[0] + x * k, side_y(a, y), w * k, h * k, color); }
fn side_line(a, x, y, to_x, to_y, w, color) { let k = a[1]; if k == 1.0 { line(x, y, to_x, to_y, w, color); return; } line(a[0] + x * k, side_y(a, y), a[0] + to_x * k, side_y(a, to_y), w * k, color); }
fn side_text(a, words, x, y, size, color) { let k = a[1]; if k == 1.0 { text(words, x, y, size, color); return; } text(words, a[0] + x * k, side_y(a, y), size * k, color); }
fn side_text_left(a, words, x, y, size, color) { let k = a[1]; if k == 1.0 { text_left(words, x, y, size, color); return; } text_left(words, a[0] + x * k, side_y(a, y), size * k, color); }
fn side_text_box(a, words, x, y, w, h, size, color) { let k = a[1]; if k == 1.0 { text_box(words, x, y, w, h, size, color); return; } text_box(words, a[0] + x * k, side_y(a, y), w * k, h * k, size * k, color); }
fn side_goo(a, look) { let k = a[1]; if k == 1.0 { goo(look); return; } look.x = a[0] + look.x * k; look.y = side_y(a, look.y); look.size *= k; goo(look); }
fn side_good(a, g, x, y, size) { if a[1] == 1.0 { draw_good(g, x, y, size); return; } draw_good(g, a[0] + x * a[1], side_y(a, y), size * a[1]); }
fn side_lean(a, lean, x, y, size) { if a[1] == 1.0 { draw_lean(lean, x, y, size); return; } draw_lean(lean, a[0] + x * a[1], side_y(a, y), size * a[1]); }
fn side_hammer(a, x, y, size) { if a[1] == 1.0 { draw_hammer(x, y, size); return; } draw_hammer(a[0] + x * a[1], side_y(a, y), size * a[1]); }
fn side_badge(a, kind, color, words, x, y, w) {
    if a[1] == 1.0 { badge(kind, color, words, x, y, w); return; }
    side_rect(a, x, y, w, 0.085, 0.042, "shade"); side_sign(a, kind, x + 0.018, y + 0.014, 0.057, 0.057, color); side_text(a, words, x + 0.085 + (w - 0.1) / 2.0, y + 0.044, fits(words, w - 0.11, 0.048), "light");
}
fn side_hint(a, words, y) {
    if a[1] == 1.0 { hint(words, y); return; }
    let size = min(0.046, 1.5 / words.len()); let w = words.len() * size * 0.53 + 0.09;
    side_rect(a, 0.5 - w / 2.0, y - 0.044, w, 0.088, 0.044, "shade"); side_text(a, words, 0.5, y + 0.002, size, "light");
}
fn side_button(a, b, words) { side_button(a, b, words, "button", true); }
fn side_button(a, b, words, color, on) {
    if a[1] == 1.0 { draw_button(b, words, color, on); return; }
    side_rect(a, b.x, b.y, b.w, b.h, min(b.h * 0.42, 0.055), if on { color } else { "off" });
    side_text(a, words, b.x + b.w / 2.0, b.y + b.h / 2.0 + 0.002, fits(words, b.w - 0.05, min(b.h * 0.46, 0.056)), if on && color == "button" { paint("button_ink") } else { "light" });
}
// The dark board under what's chosen from, from a height down to the foot of the view
fn side_board(a, y, h) { if a[1] == 1.0 { rect(-1.5, y, 4.0, h, 0.05, "bark"); } else { rect(a[0] - 0.01, side_y(a, y) - 0.01, 3.0, 2.0, 0.07, "bark"); } }
// The camera, moved so what it would show in the middle of an upright view at the height `from` is `k` times as large, in the
// scene's middle, at the height `to`
fn side_camera(x, y, z, to_y, to_z, angle, k, middle, from, to) {
    let up = y - to_y; let back = z - to_z; let far = hypot(up, back); let half = tan(angle / 2.0 / 57.29578) / k; let wide = half * 2.0 * far;
    let dx = (0.5 - middle) * wide; let lift = (to - 0.8 - (from - 0.8) * k) * wide; let dy = lift * back / far; let dz = -lift * up / far;
    camera(x + dx, y + dy, z + dz, x + dx, to_y + dy, to_z + dz, atan(half) * 57.29578 * 2.0);
}
fn book_spot() { #{ id: "book", x: 0.86, y: 0.135, w: 0.115, h: 0.105, label: "The book" } }
fn answer_y(n) { if n == 2 { 1.19 } else { 1.115 } }

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.book >= 0 { return this.book_spots(); }
    let all = []; let a = side_at();
    switch this.phase {
        "court" => {
            let list = this.ask.answers;
            for k in 0..list.len() { all.push(side_spot(a, #{ id: "a" + k, x: 0.03, y: answer_y(list.len()) + k * 0.157, w: 0.94, h: 0.147, label: list[k].says + hint_words(list[k], this.ask.law != ()) })); }
            if this.ask.id != "law" && this.ask.id != "crown" { all.push(side_spot(a, book_spot())); }
        }
        "reply" => all.push(this.on_spot_box(a)),
        "turn" => all.push(this.on_spot_box(a)),
        "send" | "job" => {
            this.know_places(a);
            if this.phase == "job" {
                for j in this.jobs_here() { all.push(side_spot(a, #{ id: j.id, x: j.x, y: j.y, w: j.w, h: j.h, label: j.label })); }
            } else {
                for i in 0..this.team.len() { let c = this.card_at(i); let job = this.jobs[this.team[i]]; all.push(side_spot(a, #{ id: "h" + i, x: c[0], y: c[1], w: c[2], h: c[3], label: person(this.team[i]).who + if job == () { ", at home" } else { ", in the " + content("lands")[job[0]].short } })); }
                all.push(side_spot(a, #{ id: "end", x: 0.3, y: 1.455, w: 0.67, h: 0.125, label: "End the season" }));
                all.push(side_spot(a, #{ id: "clear", x: 0.03, y: 1.455, w: 0.25, h: 0.125, label: "Call everybody home" }));
            }
            for i in 0..this.open { let p = this.places[i]; all.push(#{ id: "land" + i, x: p[0], y: p[1], w: p[2], h: p[3], label: this.land_words(i) }); }
            all.push(side_spot(a, book_spot()));
        }
        "fin" => { return card_spots([["on", "Go on"], ["again", "Again", "Tell the story again"]]); }
        _ => {}
    }
    all
}
fn land_words(i) { let l = this.lands[i]; content("lands")[i].name + ", " + if l.p >= 100 { "mended" } else { l.p + " of 100 mended" } + if l.sad >= 0 { ", needs help" } else { "" } }
fn hint_words(a, law) { let words = ""; for g in 0..4 { if a.does[g] != 0 { words += ", " + goods()[g] + " " + if a.does[g] > 0 { "+" } else { "" } + a.does[g]; } } if law { words + ", each season" } else { words } }
fn card_at(i) { let many = this.team.len(); let n = max(many, 4); let w = (0.94 - (n - 1) * 0.012) / n; [0.5 - (many * (w + 0.012) - 0.012) / 2.0 + i * (w + 0.012), 1.215, w, 0.225] }

// What the friend you picked can do in the land you tapped
fn jobs_here() {
    let l = this.lands[this.at];
    let land = content("lands")[this.at];
    let who = this.picked;
    let all = [];
    if l.p < 100 { all.push(["mend", "Mend it"]); } else if this.ended != "" { all.push(["deco", "Decorate it"]); }
    all.push(["gather", land.gather]);
    if l.sad >= 0 { all.insert(0, ["help", "Help them"]); }
    let list = [];
    let n = all.len();
    let y = if n == 3 { 1.13 } else if n == 2 { 1.2 } else { 1.27 };
    for k in 0..n {
        let d = this.job_does(who, this.at, all[k][0], this.have);
        list.push(#{ id: all[k][0], words: all[k][1], does: d.does, mend: d.mend, x: 0.03, y: y + k * 0.122, w: 0.94, h: 0.113, label: all[k][1] + hint_words(d, false) + if d.mend > 0 { ", mends " + d.mend } else { "" } });
    }
    list.push(#{ id: "back", words: "Back", does: [0, 0, 0, 0], mend: 0, x: 0.03, y: 1.505, w: 0.25, h: 0.085, label: "Back" });
    list
}

fn give_job(what) {
    if this.picked == "" { return; }
    this.jobs[this.picked] = [this.at, what];
    this.phase = "send";
    this.pick_next();
    sound("send");
}

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.book >= 0 { return this.book_press(id); }
    switch this.phase {
        "court" => if id.starts_with("a") { this.answer(parse_int(id.sub_string(1))); } else if id == "book" { this.open_book(); },
        "reply" => this.after_reply(),
        "turn" => { if this.wait < 0.5 { return false; } this.next_season(); }
        "send" | "job" => {
            if id.starts_with("land") {
                let i = parse_int(id.sub_string(4));
                if this.picked == "" { this.picked = this.who_is_in(i); }
                this.at = i; this.phase = "job"; sound("tap");
            }
            else if id.starts_with("h") && id.len() == 2 { let who = this.team[parse_int(id.sub_string(1))]; if this.jobs[who] == () && this.picked == who { return false; } this.jobs[who] = (); this.picked = who; sound("tap"); }
            else if id == "end" { this.end_season(); }
            else if id == "clear" { this.jobs = #{}; this.pick_next(); sound("tap"); }
            else if id == "back" { this.phase = "send"; this.pick_next(); sound("tap"); }
            else if id == "book" { this.open_book(); }
            else { this.give_job(id); }
        }
        "fin" => if id == "again" { this.tell_again(); } else { this.go_on_without_end(); },
        _ => { return false; }
    }
    "keep"
}
// Whoever was sent to a land, or else the first friend, for when everybody has something to do
fn who_is_in(i) { for w in this.team { let j = this.jobs[w]; if j != () && j[0] == i { return w; } } this.team[0] }

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.book >= 0 { if key == "b" || key == "Escape" || key == "Backspace" { this.book = -1; sound("page"); return true; } return false; }
    if key == "b" && ["send", "job", "court"].contains(this.phase) && (this.phase != "court" || this.ask.law == () && this.ask.id != "crown") { this.open_book(); return true; }
    if key == "e" && this.phase == "send" { this.end_season(); return true; }
    if (key == "Escape" || key == "Backspace") && this.phase == "job" { this.phase = "send"; this.pick_next(); sound("tap"); return true; }
    false
}

fn on_frame(seconds) {
    this.spin += seconds * if this.phase == "ride" || this.phase == "fin" { 34.0 } else { 14.0 };
    if this.spin > 360.0 { this.spin -= 360.0; }
    if this.talk_frame(seconds) { return true; }
    if this.phase == "reply" { this.quiet += seconds; return true; }
    if this.phase == "fin" { return true; }
    if this.phase == "turn" {
        if this.wait == 0.0 { this.show_marks(); }
        this.wait += seconds;
        if this.wait > 2.6 { this.next_season(); }
        return true;
    }
    this.phase == "court"
}
fn show_marks() {
    look_map(side_at());
    let at = [0, 0, 0, 0];
    for m in this.marks { let l = content("lands")[m[0]]; rise_at(m[1], l.x, 1.0 + at[m[0]] * 0.8, l.z, 0.075, m[2]); at[m[0]] += 1; }
}

fn finished() { false }
fn status() { "" }

/* ---- The scene by the Goo-Go-Round, where everybody comes to ask ---- */

// (Snow covers the ground deeper than it covers a tree)
fn season_ground(color, n) { if n % 4 == 3 { mix(color, "#eef4ff", 0.88) } else { season_color(color, n) } }
fn season_color(color, n) { switch n % 4 { 0 => color, 1 => mix(color, "#ffe04a", 0.12), 2 => mix(color, "#e8902f", 0.34), _ => mix(color, "#eef4ff", 0.62) } }
fn leaf_color(k, n) { switch n % 4 { 0 => if k % 3 == 0 { "#9be05a" } else { "#5cc048" }, 1 => if k % 2 == 0 { "#4faa3f" } else { "#6cc04a" }, 2 => ["#f0902f", "#e8603a", "#f5c03a"][k % 3], _ => if k % 2 == 0 { "#dfeaf8" } else { "#c9dcef" } } }
fn pale(color, part) { mix("gray", color, part) }

fn draw_court(a) {
    let part = this.restored();
    let glow = glide("all", part);
    let ride = this.phase == "ride" || this.phase == "fin";
    // (Closer to the Goo-Go-Round at the end)
    let near = glide("near", if ride { 1.0 } else { 0.0 });
    if a[1] == 1.0 { camera(0, 2.9 - near * 0.3, 8.4 - near * 2.1, 0, -0.28 + near * 0.5, 0, 36 + near * 3.0); }
    else { let k = min(a[2] * 0.82, 1.4); let on = 1.0 - near; side_camera(0.0, 2.9 - near * 0.3, 8.4 - near * 2.1, -0.28 + near * 0.5, 0.0, 36.0 + near * 3.0, 1.0 + (k - 1.0) * on, 0.5 + (a[3] - 0.5) * on, 0.55, 0.55 + 0.33 * on); }
    sky(mix("graysky", "sky", 0.25 + glow * 0.75), mix("grayhaze", "haze", 0.25 + glow * 0.75));
    let n = this.season;
    let name = "court";
    let version = n % 4 + 4 * (part * 20.0).to_int() + 100 * this.open;
    if model(name, version) {
        let ground = season_ground("#6cc04a", n);
        solid_block(#{ x: 0, y: -0.6, z: -8, w: 60, h: 1.2, d: 44, color: if n % 4 == 3 { ground } else { mix("gray", ground, 0.15 + part * 0.85) }, look: "grass" });
        // Color begins here, where people meet
        solid_can(#{ x: 0, y: -0.02, z: 0.0, w: 8.5 + part * 9.0, h: 0.14, round: 0.05, color: ground, look: "grass" });
        // The four lands, far off, each as mended as it is
        for i in 0..4 { this.draw_far(i, [-5.4, 5.6, -3.9, 4.1][i], [0.0, 0.0, 0.9, 1.1][i], [-9.0, -9.0, -16.0, -16.0][i], n); }
        for k in 0..7 {
            let x = [-3.9, 3.95, -4.9, 5.1, -6.4, 6.6, -3.1][k];
            let z = [-2.2, -2.6, -4.4, -4.6, -2.8, -2.0, -6.0][k];
            solid_tree(#{ x: x, y: 0, z: z, w: 1.5 + luck(k) * 0.5, h: 2.2 + luck(k + 3) * 0.7, color: pale(leaf_color(k, n), limit(part * 2.2 + 0.35 - k * 0.12, 0.0, 1.0)), trunk: "wood", seed: k + 1 });
        }
        for k in 0..26 { let x = (luck(k) - 0.5) * 9.0; let z = luck(k + 40) * 3.4 - 1.6; if abs(x) < 2.6 && z > -0.4 { continue; } if n % 4 != 3 { solid_ball(#{ x: x, y: 0.13, z: z, size: 0.1 + luck(k + 9) * 0.05, color: ["pie", "gold", "light", "pinkcap", "hero"][k % 5] }); } }
        // The stump you sit on, and the stone everybody stands on
        solid_can(#{ x: -1.42, y: 0.2, z: 0.7, w: 1.05, h: 0.4, top: 0.92, color: "wood", look: "wood" });
        solid_can(#{ x: -1.42, y: 0.41, z: 0.7, w: 0.94, h: 0.04, color: "#e8c48c" });
        solid_can(#{ x: 1.15, y: 0.07, z: 0.75, w: 1.7, h: 0.16, round: 0.05, color: "#c9c2d8", look: "rock" });
        end_model();
    }
    solid_model(name, #{});
    this.draw_round(0.0, 0.05, -2.9, 0.86, this.phase == "ride" || this.phase == "fin");
}

// A land on the horizon
fn draw_far(i, x, up, z, n) {
    let land = content("lands")[i];
    let part = if i < this.open { limit(this.lands[i].p / 100.0, 0.0, 1.0) } else { 0.0 };
    let c = pale(season_ground(land.ground, n), part);
    solid_ball(#{ x: x, y: -0.4 + up, z: z, w: 8.0, h: 3.6, d: 5.0, color: c, look: "grass" });
    switch i {
        0 => for k in 0..6 { solid_tree(#{ x: x - 2.4 + k * 0.95, y: up + 0.9 - abs(k - 2.5) * 0.18, z: z + 1.0 - (k % 2) * 0.7, w: 1.3, h: 1.9, color: pale(leaf_color(k, n), part), trunk: "wood", seed: k + 20 }); },
        1 => for k in 0..5 { let h = if part >= 0.2 * k + 0.1 { 1.7 } else { 0.5 + luck(k) * 0.5 }; solid_can(#{ x: x - 1.8 + k * 0.85, y: up + 1.0 + h / 2.0, z: z + 0.9, w: 0.36, h: h, color: pale("cream", 0.3 + part * 0.7), look: "stone" }); if h > 1.5 { solid_block(#{ x: x - 1.8 + k * 0.85, y: up + 1.05 + h, z: z + 0.9, w: 0.56, h: 0.16, d: 0.5, color: pale("cream", part) }); } },
        2 => for k in 0..5 { let h = 0.9 + luck(k + 2) * 0.8; solid_can(#{ x: x - 2.2 + k * 1.05, y: up + 1.0 + h / 2.0, z: z + 1.2, w: 0.24, h: h, color: "cream" }); solid_ball(#{ x: x - 2.2 + k * 1.05, y: up + 1.0 + h, z: z + 1.2, w: 1.1, h: 0.7, color: pale(["teal", "glowy", "purple"][k % 3], part) }); },
        _ => { solid_block(#{ x: x, y: up + 1.7, z: z + 0.6, w: 1.9, h: 2.0, d: 1.0, color: pale("#a493d6", 0.2 + part * 0.8), look: "stone" }); for k in 0..3 { let tx = x - 1.2 + k * 1.2; let h = [2.6, 3.8, 3.0][k]; solid_can(#{ x: tx, y: up + 1.0 + h / 2.0, z: z + 0.8, w: 0.85, h: h, color: pale("#b3a2e2", 0.2 + part * 0.8), look: "stone" }); solid_can(#{ x: tx, y: up + 1.4 + h, z: z + 0.8, w: 1.1, h: 0.9, top: 0, color: pale("purple", part) }); } }
    }
}

// The Goo-Go-Round that Digby and Granny Marl dug up: a round floor, a striped pole and roof, a horn, a star, and its seats
fn draw_round(x, y, z, size, ride) {
    if model("round floor") {
        solid_can(#{ y: 0.12, w: 3.4, h: 0.24, round: 0.05, color: "#c98a4a", look: "wood" });
        solid_can(#{ y: 0.25, w: 3.1, h: 0.05, color: "#f2cf94" });
        for k in 0..5 { let h = 0.5; solid_can(#{ y: 0.5 + k * h, w: 0.42, h: h, color: if k % 2 == 0 { "light" } else { "pie" } }); }
        for k in 0..8 { let a = k * 0.7854; solid_can(#{ x: sin(a) * 1.42, y: 1.42, z: cos(a) * 1.42, w: 0.07, h: 2.35, color: "gold" }); }
        // The roof, in stripes
        solid_can(#{ y: 2.66, w: 3.5, h: 0.16, round: 0.05, color: "gold" });
        solid_can(#{ y: 3.16, w: 3.44, h: 0.9, top: 0.06, color: "light" });
        for k in 0..8 { let a = k * 45.0; let r = a / 57.29578; solid_block(#{ x: sin(r) * 0.86, y: 3.19, z: cos(r) * 0.86, w: 0.58, h: 0.05, d: 1.66, turn: a, tilt: 28.5, round: 0.02, color: if k % 2 == 0 { "pie" } else { "hero" } }); }
        solid_star(#{ y: 3.98, w: 0.62, h: 0.62, d: 0.2, color: "gold", look: "glow" });
        for k in 0..8 { let a = (k + 0.5) * 0.7854; solid_ball(#{ x: sin(a) * 1.74, y: 2.6, z: cos(a) * 1.74, size: 0.17, color: if k % 2 == 0 { "glowy" } else { "pinkcap" }, look: "glow" }); }
        // The snail, with its saddle
        solid_ball(#{ x: 0.98, y: 0.62, z: 0.1, w: 0.42, h: 0.66, d: 0.66, color: "#e8954a" });
        solid_ball(#{ x: 0.98, y: 0.64, z: 0.1, w: 0.46, h: 0.34, d: 0.34, color: "cream" });
        solid_block(#{ x: 0.98, y: 0.36, z: 0.2, w: 0.3, h: 0.2, d: 1.0, round: 0.1, color: "#f0c890" });
        solid_ball(#{ x: 0.98, y: 0.62, z: 0.72, size: 0.28, color: "#f0c890" });
        // The little moon that was saved for somebody
        for k in 0..7 { let a = -1.9 + k * 0.633; solid_ball(#{ x: -0.98, y: 0.74 - cos(a) * 0.42, z: sin(a) * 0.46, size: 0.2 + (3 - abs(k - 3)) * 0.055, color: "gold" }); }
        // Two cups to sit in
        for k in [-1, 1] { solid_can(#{ x: 0.0, y: 0.48, z: k * 1.0, w: 0.52, h: 0.42, top: 1.4, round: 0.05, color: if k > 0 { "teal" } else { "pinkcap" } }); }
        end_model();
    }
    solid_model("round floor", #{ x: x, y: y, z: z, turn: this.spin, size: size });
    if this.ended == "all" {
        // The crown hangs up here for everybody
        if model("round crown") {
            solid_can(#{ y: 0.14, w: 0.82, h: 0.28, top: 1.12, round: 0.04, color: "gold" });
            for k in 0..6 { let a = k * 1.047; solid_can(#{ x: sin(a) * 0.4, y: 0.42, z: cos(a) * 0.4, w: 0.2, h: 0.36, top: 0, color: "gold" }); solid_ball(#{ x: sin(a) * 0.43, y: 0.16, z: cos(a) * 0.43, size: 0.12, color: ["pie", "hero", "teal"][k % 3] }); }
            end_model();
        }
        solid_model("round crown", #{ x: x, y: y + 3.5 * size, z: z, turn: this.spin, size: size });
    }
    if ride {
        // (Whoever it was saved for is in the moon at last)
        let who = ["king", "marl", "sprig", "you"];
        let all = content("people");
        for k in 0..4 {
            let a = (this.spin + [-90.0, 90.0, 180.0, 0.0][k]) / 57.29578;
            let p = all[who[k]];
            solid_goo(#{ name: "ride " + who[k], x: x + sin(a) * 1.0 * size, y: y + ([0.52, 0.94, 0.66, 0.66][k] + wave(2.0, k * 1.5) * 0.04) * size, z: z + cos(a) * 1.0 * size, size: 0.66 * size, turn: sin(a) * 60.0, color: p.color, mood: "joy", wears: this.wears_of(who[k], p.wears) });
        }
    }
}

fn draw_people() {
    let all = content("people");
    let ask = this.ask;
    let busy = this.phase == "court" || this.phase == "reply";
    let pals = if this.phase == "ride" || this.phase == "fin" { [] } else { this.team };
    if pals.len() > 0 { solid_goo(#{ name: "you", x: -1.42, y: 0.43, z: 0.7, size: 1.0, turn: 34, color: "hero", mood: if this.phase == "reply" { "joy" } else { "happy" }, look_x: 0.7, wears: this.wears_of("you", ["backpack"]) }); }
    for k in 0..min(pals.len(), 6) {
        let p = all[pals[k]];
        if ask != () && ask.who == pals[k] { continue; }
        solid_goo(#{ name: "pal " + pals[k], x: [-2.55, -3.05, 2.75, -2.15, 3.3, 2.35][k], y: 0.05, z: [-0.5, 0.5, -0.9, -1.3, -0.1, -1.7][k], size: 0.62, turn: [30, 40, -30, 20, -40, -20][k], color: p.color, mood: p.mood ?? "happy", wears: this.wears_of(pals[k], p.wears) });
    }
    if this.phase == "ride" || this.phase == "fin" {
        if this.ended == "merry" { solid_goo(#{ name: "birthday", x: -1.42, y: 0.43 + abs(wave(4.2, 0)) * 0.3, z: 0.7, size: 1.05, turn: 24, color: all.boing.color, mood: "joy", eyes: all.boing.eyes ?? "round", wears: ["crown", "cape"] }); }
        for k in 0..7 { if k == 2 && this.ended == "merry" { continue; } let w = ["moss", "pebble", "glim", "thorn", "spout", "dither", "bog"][k]; let p = all[w]; solid_goo(#{ name: "crowd " + w, x: [-2.35, 2.35, -1.75, 1.85, 2.7, -2.75, 1.05][k], y: 0.05 + abs(wave(3.0 + k * 0.2, k)) * 0.14, z: [-0.7, -0.5, 0.45, 0.35, -1.7, -1.8, 0.95][k], size: 0.82, turn: [30, -30, 25, -25, -40, 40, -14][k], color: p.color, mood: "joy", eyes: p.eyes ?? "round", wears: if this.ended == "merry" { ["party_hat"] } else { this.wears_of(w, p.wears) } }); }
        return;
    }
    // (While somebody else is talking, nobody has come up yet)
    if !busy || ask == () || this.talking() { return; }
    // Each walks up from the right, and the next one waits
    let p = all[ask.who];
    let near = grow("came " + this.season + ask.id);
    let mood = if this.phase == "reply" { "joy" } else { p.mood ?? "happy" };
    let hop = if this.phase == "reply" { abs(wave(4.5, 0)) * 0.16 } else { 0.0 };
    let map = #{ name: "guest " + ask.who, x: 1.15 + (1.0 - near) * 3.4, y: 0.16 + hop, z: 0.75, size: if ["bog", "grub", "king", "clank"].contains(ask.who) { 1.42 } else if ["pip", "digby", "tack"].contains(ask.who) { 1.08 } else { 1.24 }, turn: -26, color: p.color, mood: mood, eyes: p.eyes ?? "round", wears: if ask.id == "king4" || ask.id == "crown" { ["crown", "cape"] } else { this.wears_of(ask.who, p.wears) } };
    solid_goo(map);
    if ask.who == "bog" { for k in 0..3 { solid_goo(#{ name: "bit" + k, x: 2.25 + k * 0.42, y: 0.05, z: 0.95 - k * 0.35, size: 0.42, turn: -30, color: p.color, mood: mood }); } }
    if this.line.len() > 0 { let q = all[request(this.line[0]).who]; solid_goo(#{ name: "next", x: 3.05, y: 0.05, z: -0.35, size: 0.86, turn: -40, color: q.color, mood: q.mood ?? "happy", eyes: q.eyes ?? "round", wears: q.wears }); }
}

/* ---- The map of the lands ---- */

fn look_map(a) { if a[1] == 1.0 { camera(0, 13.4, 8.7, 0, 0, 0.62, 33); } else { side_camera(0.0, 13.4, 8.7, 0.0, 0.62, 33.0, map_size(a), a[3], 0.72, 0.8); } }
fn map_size(a) { if a[1] == 1.0 { 1.0 } else { min(a[2] * 0.96, 1.6) } }
// Where the lands are on the view, found again when a phone was turned
fn know_places(a) { if this.places.len() == 0 || (this.places_at ?? 0.5) != a[3] { this.find_places(a); if (this.places_at ?? 0.5) != a[3] { this.places_at = a[3]; } } }

fn find_places(a) {
    look_map(a); let k = map_size(a);
    let all = [];
    for l in content("lands") {
        let from = on_screen(l.x - l.r, 0.3, l.z - l.r * 0.9);
        let to = on_screen(l.x + l.r, 0.3, l.z + l.r * 0.85);
        let c = on_screen(l.x, 0.3, l.z);
        let w = limit(to.x - from.x, 0.3 * k, 0.43 * k);
        let edge = if k == 1.0 { [0.02, 0.98] } else { [a[3] - 0.48 * k, a[3] + 0.48 * k] };
        all.push([limit(c.x - w / 2.0, edge[0], edge[1] - w), from.y, w, to.y - from.y]);
    }
    this.places = all;
}

fn draw_map(a) {
    look_map(a);
    let glow = glide("all", this.restored());
    let n = this.season;
    sky("sky", "haze");
    solid_block(#{ x: 0, y: -0.9, z: 0, w: 90, h: 1.0, d: 70, color: mix("graysea", "sea", 0.2 + glow * 0.8), look: "water", flow: this.spin / 40.0 });
    if model("middle", n % 4) {
        solid_can(#{ x: 0, y: -0.2, z: -0.1, w: 2.5, h: 0.8, top: 0.92, round: 0.1, color: "sand" });
        solid_can(#{ x: 0, y: 0.1, z: -0.1, w: 2.25, h: 0.34, round: 0.08, color: season_ground("#6cc04a", n), look: "grass" });
        // Bridges from the middle to each land
        for i in 0..4 {
            let l = content("lands")[i];
            let a = atan(l.x, l.z + 0.1);
            for k in 0..6 { let far = 1.0 + k * 0.17; solid_block(#{ x: sin(a) * far, y: 0.16 + sin(k * 0.628) * 0.12, z: cos(a) * far - 0.1, w: 0.42, h: 0.08, d: 0.15, turn: a * 57.29578, round: 0.02, color: "#b98350", look: "wood" }); }
        }
        end_model();
    }
    solid_model("middle", #{});
    this.draw_round(0.0, 0.26, -0.1, 0.44, false);
    for i in 0..4 { this.draw_land(i, n); }
    if this.phase == "turn" || this.phase == "news" { return; }
    let people = content("people");
    // The friends who've been sent, each in front of their land
    let count = [0, 0, 0, 0];
    for who in this.team {
        let job = this.jobs[who];
        let home = this.team_place(who);
        let x = home[0]; let z = home[1];
        if job != () { let l = content("lands")[job[0]]; x = l.x - 0.75 + count[job[0]] * 0.72; z = l.z + 1.25 - (count[job[0]] % 2) * 0.2; count[job[0]] += 1; }
        let p = people[who];
        solid_goo(#{ name: "sent " + who, x: glide("sx " + who, x), y: 0.36, z: glide("sz " + who, z), size: 0.68, turn: 0, tilt: -22, color: p.color, mood: if job == () { p.mood ?? "happy" } else { "joy" }, wears: this.wears_of(who, p.wears) });
    }
}
fn team_place(who) { for i in 0..this.team.len() { if this.team[i] == who { let a = i * 1.047 - 1.57; return [sin(a) * 0.98, 0.14 + abs(cos(a)) * 0.72]; } } [0.0, 0.8] }

// How far from its heart a land's color has spread, from 0 to 1
fn spread(p) { if p <= 0 { 0.0 } else { 0.2 + min(p, 100) * 0.008 } }

fn draw_land(i, n) {
    let land = content("lands")[i];
    let l = this.lands[i];
    let open = i < this.open;
    let part = glide("land" + i, if open { spread(l.p) } else { 0.0 });
    let lobes = [[0.0, 0.0, 1.0], [-0.42, 0.3, 0.66], [0.46, 0.24, 0.62], [0.1, -0.46, 0.64]];
    if model("base" + i, n % 4) {
        for k in 0..4 {
            let o = lobes[k];
            let x = land.x + o[0] * land.r * if i % 2 == 0 { 1.0 } else { -1.0 };
            let z = land.z + o[1] * land.r;
            let w = o[2] * land.r * 2.0;
            solid_can(#{ x: x, y: -0.22, z: z, w: w * 1.04, h: 0.72, top: 0.95, round: 0.1, color: pale(land.shore, 0.55) });
            solid_can(#{ x: x, y: 0.12, z: z, w: w * 0.95, h: 0.3 + k * 0.004, round: 0.09, color: season_ground("gray", n), look: "grass" });
        }
        end_model();
    }
    solid_model("base" + i, #{});
    if part > 0.01 {
        let c = season_ground(land.ground, n);
        for k in 0..4 { let o = lobes[k]; solid_can(#{ x: land.x + o[0] * land.r * part * if i % 2 == 0 { 1.0 } else { -1.0 }, y: 0.15, z: land.z + o[1] * land.r * part, w: o[2] * land.r * 1.9 * part, h: 0.33 + k * 0.004, round: 0.09, color: c, look: "grass" }); }
    }
    let shade = (part * 24.0).to_int();
    if model("on" + i, shade * 100 + (n % 4) * 10 + min(l.deco, 9)) { this.draw_things(i, part, n, l.deco); end_model(); }
    solid_model("on" + i, #{});
    // Whoever has moved back in
    let homes = [[-0.5, 0.12], [0.62, 0.3], [0.1, 0.62], [-0.2, -0.3], [0.75, -0.25], [-0.85, 0.42]];
    if open { for k in 0..step_of(l) { solid_goo(#{ name: "local" + i + k, x: land.x + homes[k][0] * 1.35 + wave(0.35, i * 2 + k * 1.7) * 0.16, y: 0.33, z: land.z + homes[k][1] * 1.4 + wave(0.27, i + k * 2.1) * 0.1, size: 0.34, tilt: -20, color: ["hero", "pie", "gold", "pinkcap", "teal", "orangecap"][(k + i) % 6], mood: if l.sad >= 0 { "sad" } else { "happy" } }); } }
    let cloud = glide("cloud" + i, if open { 0.0 } else { 1.0 });
    if cloud > 0.02 { for k in 0..7 { let a = k * 0.9 + i; let far = if k == 0 { 0.0 } else { 1.05 + luck(k) * 0.3 }; let s = (1.7 + luck(k + 5) * 0.7) * cloud; solid_ball(#{ x: land.x + sin(a) * far * (1.6 - cloud * 0.6) + wave(0.3, k) * 0.08, y: 1.0 + luck(k + 2) * 0.3, z: land.z + cos(a) * far * (1.5 - cloud * 0.6), w: s, h: s * 0.62, d: s * 0.8, color: if k % 2 == 0 { "#d5d6e2" } else { "#c3c5d4" } }); } }
}

fn mushroom(x, z, s, cap, part) {
    solid_can(#{ x: x, y: 0.3 + 0.24 * s, z: z, w: 0.46 * s, h: 0.5 * s, top: 0.86, round: 0.05, color: pale("cream", 0.3 + part * 0.7) });
    solid_ball(#{ x: x, y: 0.3 + 0.55 * s, z: z, w: 0.98 * s, h: 0.62 * s, color: pale(cap, part) });
    if part > 0.5 { for k in 0..4 { let a = k * 1.4 + 0.4; solid_ball(#{ x: x + sin(a) * 0.3 * s, y: 0.3 + 0.8 * s, z: z + cos(a) * 0.26 * s, size: 0.13 * s, color: "light" }); } solid_block(#{ x: x, y: 0.3 + 0.17 * s, z: z + 0.22 * s, w: 0.17 * s, h: 0.28 * s, d: 0.06, round: 0.03, color: "wood" }); }
}
fn cottage(x, z, s, wall, roof, part) {
    if part < 0.5 { solid_block(#{ x: x, y: 0.4, z: z, w: 0.6 * s, h: 0.24, d: 0.5 * s, turn: 8, color: "stonegray", look: "stone" }); solid_block(#{ x: x + 0.2, y: 0.58, z: z, w: 0.2, h: 0.2, d: 0.4 * s, turn: 8, color: "stonegray", look: "stone" }); return; }
    solid_block(#{ x: x, y: 0.3 + 0.25 * s, z: z, w: 0.62 * s, h: 0.52 * s, d: 0.56 * s, round: 0.04, color: wall });
    solid_can(#{ x: x, y: 0.3 + 0.72 * s, z: z, w: 0.98 * s, h: 0.52 * s, top: 0.05, color: roof });
    solid_block(#{ x: x - 0.1 * s, y: 0.3 + 0.16 * s, z: z + 0.28 * s, w: 0.17 * s, h: 0.3 * s, d: 0.05, round: 0.03, color: "wood" });
    solid_block(#{ x: x + 0.15 * s, y: 0.3 + 0.28 * s, z: z + 0.28 * s, w: 0.14 * s, h: 0.14 * s, d: 0.05, round: 0.02, color: "glowy", look: "glow" });
}

// What stands on a land. Each thing has its color once the color has spread that far.
fn draw_things(i, part, n, deco) {
    let land = content("lands")[i];
    let lit = |far| if part * 1.12 >= far { 1.0 } else { 0.0 };
    let r = land.r;
    switch i {
        0 => {
            for k in 0..13 {
                let a = 0.45 + k * 0.51; let far = if k % 3 == 0 { 0.62 } else { 0.86 + luck(k) * 0.06 };
                if cos(a) * far > 0.5 { continue; }
                solid_tree(#{ x: land.x + sin(a) * far * r, y: 0.28, z: land.z + cos(a) * far * r * 0.92, w: 0.85 + luck(k + 3) * 0.3, h: 1.2 + luck(k + 6) * 0.45, color: pale(leaf_color(k, n), lit.call(far)), trunk: "wood", seed: k + 1 });
            }
            mushroom(land.x - 0.15, land.z - 0.35, 1.25, "redcap", lit.call(0.1));
            mushroom(land.x + 1.05, land.z + 0.1, 0.95, "orangecap", lit.call(0.5));
            mushroom(land.x - 1.15, land.z + 0.25, 0.9, "pinkcap", lit.call(0.62));
            for k in 0..8 { let a = k * 0.8; let far = 0.42 + luck(k + 8) * 0.3; solid_ball(#{ x: land.x + sin(a) * far * r, y: 0.36, z: land.z + cos(a) * far * r, size: 0.13, color: pale(["pie", "gold", "light"][k % 3], lit.call(far)) }); }
        }
        1 => {
            // A bath in the middle, columns around it, and houses with round roofs
            solid_can(#{ x: land.x, y: 0.36, z: land.z - 0.15, w: 1.5, h: 0.24, round: 0.05, color: pale("cream", 0.35 + lit.call(0.1) * 0.65), look: "stone" });
            solid_can(#{ x: land.x, y: 0.46, z: land.z - 0.15, w: 1.2, h: 0.1, color: pale("#49c4e8", lit.call(0.1)), look: "jelly" });
            for k in 0..9 {
                let a = k * 0.698 + 0.35; let far = 0.8;
                if cos(a) > 0.72 { continue; }
                let on = lit.call(0.35 + k * 0.07);
                let h = if on > 0.5 { 0.9 } else { 0.3 + luck(k) * 0.35 };
                let x = land.x + sin(a) * far * r; let z = land.z + cos(a) * far * r * 0.92;
                solid_can(#{ x: x, y: 0.28 + h / 2.0, z: z, w: 0.26, h: h, top: 0.84, color: pale("cream", 0.35 + on * 0.65) });
                solid_can(#{ x: x, y: 0.34, z: z, w: 0.42, h: 0.12, color: pale("cream", 0.35 + on * 0.65) });
                if on > 0.5 { solid_can(#{ x: x, y: 0.31 + h, z: z, w: 0.34, h: 0.09, round: 0.02, color: "gold" }); solid_ball(#{ x: x, y: 0.42 + h, z: z, size: 0.17, color: ["teal", "hero", "orangecap"][k % 3] }); }
            }
            for k in 0..3 { let on = lit.call([0.45, 0.6, 0.75][k]); let x = land.x + [-1.15, 1.15, 0.75][k]; let z = land.z + [0.5, 0.35, -1.05][k]; if on > 0.5 { solid_block(#{ x: x, y: 0.55, z: z, w: 0.62, h: 0.5, d: 0.56, round: 0.04, color: "cream" }); solid_ball(#{ x: x, y: 0.8, z: z, w: 0.72, h: 0.62, color: ["teal", "hero", "orangecap"][k] }); solid_block(#{ x: x, y: 0.48, z: z + 0.28, w: 0.18, h: 0.3, d: 0.05, round: 0.04, color: "wood" }); } else { cottage(x, z, 0.9, "cream", "teal", 0.0); } }
        }
        2 => {
            for k in 0..3 { solid_can(#{ x: land.x + [-0.75, 0.8, 0.1][k], y: 0.34, z: land.z + [0.35, 0.1, -0.85][k], w: [0.95, 0.8, 1.0][k], h: 0.06, color: pale("#3fd0c0", lit.call([0.4, 0.45, 0.5][k])), look: "jelly" }); }
            for k in 0..9 {
                let a = k * 0.7 + 0.2; let far = if k % 2 == 0 { 0.84 } else { 0.55 };
                if cos(a) * far > 0.62 { continue; }
                let on = lit.call(far); let s = 0.7 + luck(k + 1) * 0.5; let x = land.x + sin(a) * far * r; let z = land.z + cos(a) * far * r * 0.92;
                solid_can(#{ x: x, y: 0.28 + 0.4 * s, z: z, w: 0.17 * s, h: 0.85 * s, color: pale("cream", 0.4 + on * 0.6) });
                solid_ball(#{ x: x, y: 0.28 + 0.85 * s, z: z, w: 0.82 * s, h: 0.46 * s, color: pale(["#58e0d0", "#c07cff", "#ff8fd0"][k % 3], on), look: if on > 0.5 { "glow" } else { "plain" } });
            }
            for k in 0..4 { let on = lit.call(0.3 + k * 0.17); let x = land.x + [-0.3, 1.25, -1.35, 0.55][k]; let z = land.z + [0.65, 0.65, -0.35, -1.35][k]; solid_can(#{ x: x, y: 0.7, z: z, w: 0.08, h: 0.85, color: "wood" }); solid_ball(#{ x: x, y: 1.17, z: z, size: 0.26, color: pale("glowy", on), look: if on > 0.5 { "glow" } else { "plain" } }); }
            for k in 0..2 { cottage(land.x + [0.15, -1.1][k], land.z + [-0.1, -0.95][k], 1.0 - k * 0.15, "#d9f0dc", ["purple", "teal"][k], lit.call([0.12, 0.7][k])); }
        }
        _ => {
            // The castle goes up again tower by tower
            let on = lit.call(0.12);
            solid_block(#{ x: land.x, y: 0.85, z: land.z - 0.5, w: 1.5, h: 1.15, d: 0.9, color: pale("#a493d6", 0.2 + on * 0.8), look: "stone" });
            solid_block(#{ x: land.x, y: 0.62, z: land.z - 0.02, w: 0.46, h: 0.66, d: 0.12, round: 0.1, color: "#3f2f5f" });
            for k in 0..5 {
                let t = lit.call([0.3, 0.42, 0.55, 0.68, 0.8][k]); let x = land.x + [0.0, -0.85, 0.85, -1.45, 1.45][k]; let z = land.z + [-0.65, -0.35, -0.35, 0.35, 0.35][k];
                let h = if t > 0.5 { [2.3, 1.7, 1.7, 1.05, 1.05][k] } else { [1.3, 0.8, 0.6, 0.4, 0.55][k] };
                solid_can(#{ x: x, y: 0.28 + h / 2.0, z: z, w: 0.52, h: h, color: pale("#b3a2e2", 0.2 + t * 0.8), look: "stone" });
                if t > 0.5 { solid_can(#{ x: x, y: 0.28 + h + 0.27, z: z, w: 0.72, h: 0.6, top: 0.03, color: ["purple", "pinkcap", "teal", "gold", "gold"][k] }); solid_ball(#{ x: x, y: 0.28 + h + 0.6, z: z, size: 0.12, color: "gold" }); solid_block(#{ x: x, y: 0.28 + h * 0.7, z: z + 0.25, w: 0.12, h: 0.18, d: 0.05, color: "glowy", look: "glow" }); }
            }
            for k in 0..6 { let far = 0.86; let a = 2.1 + k * 0.42; solid_tree(#{ x: land.x + sin(a) * far * r, y: 0.28, z: land.z + cos(a) * far * r * 0.92, w: 0.62, h: 1.15, kind: "pine", color: pale(if n % 4 == 3 { "#dfeaf8" } else { "#6f5fc0" }, lit.call(0.7)), trunk: "wood", seed: k + 60 }); }
            if on > 0.5 { solid_block(#{ x: land.x, y: 0.33, z: land.z + 0.75, w: 0.44, h: 0.06, d: 1.4, round: 0.02, color: "pie" }); }
        }
    }
    // What was put up for show, after the story
    for k in 0..min(deco, 9) {
        let a = k * 0.72 - 1.0; let x = land.x + sin(a) * r * 0.72; let z = land.z + 0.25 + cos(a) * r * 0.6; let c = ["pie", "gold", "hero", "pinkcap", "teal"][k % 5];
        solid_can(#{ x: x, y: 0.75, z: z, w: 0.05, h: 0.95, color: "light" });
        if k % 2 == 0 { for q in 0..3 { solid_ball(#{ x: x + [-0.13, 0.13, 0.0][q], y: 1.25 + [0.0, 0.03, 0.18][q], z: z, w: 0.25, h: 0.3, color: ["pie", "gold", "hero"][q] }); } } else { solid_block(#{ x: x + 0.18, y: 1.1, z: z, w: 0.36, h: 0.24, d: 0.04, color: c }); }
    }
}

/* ---- Words, meters, and buttons ---- */

fn draw_good(g, x, y, size) { picture(goods()[g], x, y, size, size); }
fn signed(n) { if n > 0 { "+" + n } else { "" + n } }

fn draw_top(a) {
    let sum = if this.phase == "send" || this.phase == "job" { this.add_up().does } else { () };
    for g in 0..4 {
        let x = 0.022 + g * 0.241;
        let v = glide("have" + g, this.have[g] * 1.0);
        side_rect(a, x, 0.02, 0.232, 0.1, 0.035, "shade");
        side_good(a, g, x + 0.012, 0.031, 0.055);
        side_text(a, "" + v.round().to_int(), x + if sum == () { 0.142 } else { 0.105 }, 0.06, 0.05, "light");
        if sum != () { side_text(a, signed(sum[g]), x + 0.182, 0.061, 0.037, if sum[g] < 0 { "#ff9aa5" } else { "#9df0b2" }); }
        side_rect(a, x + 0.016, 0.097, 0.2, 0.014, 0.007, "#00000060");
        if v > 3.0 { side_plain_rect(a, x + 0.016, 0.097, 0.2 * v / 100.0, 0.014, if this.have[g] <= 15 { "#ff7b88" } else if g == 0 { "#ff8f7a" } else if g == 1 { "gold" } else if g == 2 { "#b9c4dc" } else { "#ff8fcf" }); }
    }
    let name = time_of_year(this.season) + ", year " + (this.season / 4 + 1);
    side_badge(a, ["flower", "sun", "leaf", "star"][this.season % 4], ["#ff9fc8", "gold", "#ff9a4a", "#cfe8ff"][this.season % 4], name, 0.022, 0.14, 0.42);
    if this.wish != () && this.phase == "send" { side_rect(a, 0.022, 0.233, 0.8, 0.062, 0.03, "shade"); side_sign(a, if this.wish_met() { "check" } else { "star" }, 0.036, 0.242, 0.044, 0.044, if this.wish_met() { "#9df0b2" } else { "gold" }); side_text(a, this.wish.says, 0.452, 0.265, fits(this.wish.says, 0.7, 0.036), "light"); }
}
fn draw_book_button(a) {
    let b = book_spot();
    side_rect(a, b.x, b.y, b.w, b.h, 0.03, "button");
    side_rect(a, b.x + 0.02, b.y + 0.022, 0.075, 0.062, 0.008, "cream");
    side_plain_rect(a, b.x + 0.055, b.y + 0.022, 0.005, 0.062, "#b98350");
    for k in 0..3 { side_plain_rect(a, b.x + 0.027, b.y + 0.033 + k * 0.015, 0.022, 0.005, "off"); side_plain_rect(a, b.x + 0.066, b.y + 0.033 + k * 0.015, 0.022, 0.005, "off"); }
}

// What something does, as pictures with numbers, in a row that begins at x or ends there
fn draw_does(a, does, x, y, size, ends_there, ink) {
    let long = 0.0;
    for d in does { if d != 0 { long += does_wide(d, size); } }
    let at = if ends_there { x - long } else { x };
    for g in 0..4 { if does[g] != 0 { side_good(a, g, at, y - size / 2.0, size); side_text_left(a, signed(does[g]), at + size * 1.12, y + 0.002, size * 0.92, if ink { if does[g] > 0 { "good" } else { "bad" } } else if does[g] > 0 { "#9df0b2" } else { "#ffb0b8" }); at += does_wide(does[g], size); } }
    long
}
fn does_wide(d, size) { size * (1.42 + 0.56 * signed(d).len()) }
fn all_wide(does, size) { let w = 0.0; for d in does { if d != 0 { w += does_wide(d, size); } } w }
fn lean_sign(lean) { switch lean { "all" => "flower", "you" => "shield", "king" => "crown", _ => "star" } }
fn lean_color(lean) { switch lean { "all" => "#e85fa0", "you" => "#2f7de0", "king" => "#8b4fd8", _ => "#e89a1f" } }
fn draw_lean(lean, x, y, size) { sign(lean_sign(lean), x, y, size, size, lean_color(lean)); }

fn draw_said(a, who, says) {
    let p = person(who);
    let y = 0.79;
    side_rect(a, 0.03, y, 0.94, 0.3, 0.05, p.color);
    side_rect(a, 0.042, y + 0.012, 0.916, 0.276, 0.04, "#fffdf6");
    let w = min(p.who.len() * 0.029 + 0.08, 0.55);
    side_rect(a, 0.93 - w, y - 0.042, w, 0.076, 0.036, p.color);
    side_text(a, p.who, 0.93 - w / 2.0, y - 0.002, 0.044, "light");
    side_text_box(a, says, 0.08, y + 0.035, 0.84, 0.235, 0.05, "ink");
}

fn draw_answers(a) {
    let list = this.ask.answers;
    let law = this.ask.law != ();
    for k in 0..list.len() {
        let one = list[k];
        let y = answer_y(list.len()) + k * 0.157;
        side_rect(a, 0.03, y, 0.94, 0.147, 0.045, "panel");
        side_lean(a, one.lean, 0.052, y + 0.041, 0.065);
        let plain = one.does == [0, 0, 0, 0] && one.joins == ();
        side_text_left(a, one.says, 0.138, y + if plain { 0.075 } else { 0.046 }, min(0.047, 1.56 / one.says.len()), "ink");
        let x = 0.14 + draw_does(a, one.does, 0.14, y + 0.105, 0.043, false, true);
        if law { side_text_left(a, "each season", x + 0.005, y + 0.106, 0.036, "off"); }
        if one.joins != () { side_sign(a, "heart", x, y + 0.085, 0.042, 0.042, "pie"); side_text_left(a, "joins you", x + 0.052, y + 0.106, 0.036, "off"); x += 0.23; }
        if one.later != () { side_oval(a, x, y + 0.085, 0.042, 0.042, "off"); side_line(a, x + 0.021, y + 0.106, x + 0.021, y + 0.093, 0.005, "light"); side_line(a, x + 0.021, y + 0.106, x + 0.03, y + 0.106, 0.005, "light"); side_text_left(a, "more to come", x + 0.052, y + 0.106, 0.036, "off"); }
    }
}

fn draw_reply(a) {
    let r = this.reply;
    draw_said(a, this.ask.who, r.says);
    side_rect(a, 0.1, 1.125, 0.8, 0.085, 0.042, "shade");
    side_text(a, if demo() { r.words } else { "You: " + r.words }, 0.5, 1.169, min(0.042, 1.36 / (r.words.len() + 5)), "light");
    let w = all_wide(r.does, 0.075);
    if w > 0.0 { side_rect(a, 0.5 - w / 2.0 - 0.03, 1.235, w + 0.05, 0.12, 0.055, "shade"); draw_does(a, r.does, 0.5 - w / 2.0, 1.295, 0.075, false, false); }
    else if r.joins != "" || this.ask.law != () || this.ask.id == "crown" { side_hint(a, if this.ask.law != () { "It's a law from today" } else { "So that's settled" }, 1.29); }
    side_button(a, #{ x: 0.2, y: 1.41, w: 0.6, h: 0.13 }, if r.joins != "" { "Welcome!" } else { "Go on" });
}

// A label and a bar for each land
fn draw_labels(a) {
    this.know_places(a);
    let m = min(map_size(a), 1.35);
    let lands = content("lands");
    for i in 0..4 {
        let p = this.places[i];
        let x = p[0] + p[2] / 2.0;
        let l = this.lands[i];
        if i >= this.open { let y = p[1] + p[3] * 0.42; if m == 1.0 { badge("cloud", "light", "Later", x - 0.13, y, 0.26); } else { rect(x - 0.13 * m, y, 0.26 * m, 0.085 * m, 0.042 * m, "shade"); sign("cloud", x - 0.112 * m, y + 0.014 * m, 0.057 * m, 0.057 * m, "light"); text("Later", x + 0.035 * m, y + 0.044 * m, 0.048 * m, "light"); } continue; }
        let here = this.phase == "job" && this.at == i;
        let name = lands[i].name;
        if i == 3 { if this.flags.contains("room_name") { name = "Castle of Room"; } else if this.flags.contains("home_name") { name = "Home"; } else if this.flags.contains("wobbly_name") { name = "Wobbly Castle"; } }
        let y = p[1] + p[3] - 0.055 * m;
        // (Above the panel, when it reaches that far)
        if m == 1.0 && this.phase == "job" { y = min(y, this.jobs_here()[0].y - 0.27); }
        rect(x - 0.205 * m, y, 0.41 * m, (if l.p < 100 { 0.09 } else { 0.062 }) * m, 0.03 * m, if here { "button" } else { "shade" });
        text(name, x, y + 0.031 * m, fits(name, 0.36, 0.041) * m, "light");
        if l.p < 100 {
            rect(x - 0.17 * m, y + 0.062 * m, 0.34 * m, 0.014 * m, 0.007 * m, "#00000070");
            let v = glide("bar" + i, l.p * 1.0);
            if v > 2.0 { plain_rect(x - 0.17 * m, y + 0.062 * m, 0.34 * m * v / 100.0, 0.014 * m, "#9df0b2"); }
            for k in 1..5 { plain_rect(x - 0.17 * m + k * 0.068 * m, y + 0.062 * m, 0.003 * m, 0.014 * m, "#ffffff90"); }
        }
        if l.sad >= 0 {
            // Somebody needs help here
            let b = (0.13 + abs(wave(2.2, i)) * 0.006) * m;
            let ty = p[1] + 0.01 * m;
            rect(x - b / 2.0, ty, b, b * 0.86, 0.04 * m, "light");
            draw_good(l.sad, x - 0.047 * m, ty + 0.018 * m, 0.075 * m);
            text("!", x + 0.043 * m, ty + 0.057 * m, 0.08 * m, "bad");
        }
    }
    if this.phase == "send" || this.phase == "job" {
        // What each friend who's out is going to do
        look_map(a);
        let count = [0, 0, 0, 0];
        for who in this.team {
            let job = this.jobs[who];
            if job == () { continue; }
            let l = lands[job[0]];
            let at = on_screen(l.x - 0.75 + count[job[0]] * 0.72, 1.15, l.z + 1.25 - (count[job[0]] % 2) * 0.2);
            count[job[0]] += 1;
            oval(at.x - 0.028 * m, at.y - 0.034 * m, 0.056 * m, 0.056 * m, "light");
            switch job[1] {
                "gather" => draw_good(l.good, at.x - 0.019 * m, at.y - 0.025 * m, 0.038 * m),
                "help" => plain_sign("heart", at.x - 0.018 * m, at.y - 0.023 * m, 0.036 * m, 0.036 * m, "pie"),
                "deco" => plain_sign("flower", at.x - 0.019 * m, at.y - 0.025 * m, 0.038 * m, 0.038 * m, "#e85fa0"),
                _ => draw_hammer(at.x - 0.019 * m, at.y - 0.025 * m, 0.038 * m)
            }
        }
    }
}
fn draw_hammer(x, y, s) { rect(x + s * 0.42, y + s * 0.3, s * 0.17, s * 0.7, s * 0.05, "wood", 0.0); rect(x + s * 0.12, y + s * 0.05, s * 0.76, s * 0.34, s * 0.08, "#7f8aa5"); }

fn draw_send(a) {
    side_board(a, 1.19, 1.6);
    let helpers = content("helpers");
    let lands = content("lands");
    for i in 0..this.team.len() {
        let who = this.team[i];
        let c = this.card_at(i);
        let p = person(who);
        let job = this.jobs[who];
        let on = this.picked == who;
        side_rect(a, c[0], c[1], c[2], c[3], 0.035, if on { "gold" } else if job == () { "panel" } else { "#d9d2ea" });
        let size = min(c[2] * 0.66, 0.115);
        side_goo(a, #{ name: "card " + who, x: c[0] + c[2] / 2.0 - size / 2.0, y: c[1] + 0.016, size: size, color: p.color, mood: if job == () { p.mood ?? "happy" } else { "joy" } });
        side_text(a, p.who, c[0] + c[2] / 2.0, c[1] + 0.155, fits(p.who, c[2] - 0.004, 0.037), "ink");
        if job == () { this.draw_best(a, helpers[who].best, c[0] + c[2] / 2.0, c[1] + 0.195); } else { side_text(a, lands[job[0]].short, c[0] + c[2] / 2.0, c[1] + 0.195, 0.032, "#5b4a80"); }
    }
    let left = 0;
    for w in this.team { if this.jobs[w] == () { left += 1; } }
    side_button(a, #{ x: 0.03, y: 1.455, w: 0.25, h: 0.125 }, "All home", "#7a63b0", left < this.team.len());
    side_button(a, #{ x: 0.3, y: 1.455, w: 0.67, h: 0.125 }, if left == 0 { "End the season" } else if left == this.team.len() { "Rest this season" } else { "End, " + left + " at home" }, if left == 0 { "good" } else { "button" }, true);
    if left > 0 && !this.talking() && this.picked != "" && this.wish == () { side_hint(a, "Tap a land for " + person(this.picked).who, 0.276); }
}
// What a friend is best at, as a small picture
fn draw_best(a, best, x, y) {
    if best == "both" { side_hammer(a, x - 0.045, y - 0.02, 0.038); side_good(a, 3, x + 0.007, y - 0.02, 0.038); return; }
    let g = goods().index_of(best);
    if g >= 0 { side_good(a, g, x - 0.04, y - 0.02, 0.038); } else { side_hammer(a, x - 0.04, y - 0.02, 0.038); }
    side_plain_sign(a, "star", x + 0.006, y - 0.016, 0.03, 0.03, "#e89a1f");
}

fn draw_job(a) {
    let list = this.jobs_here();
    let top = list[0].y - 0.16;
    side_board(a, top, 1.8);
    let p = person(this.picked);
    side_goo(a, #{ name: "job goo", x: 0.035, y: top + 0.022, size: 0.12, color: p.color, mood: "happy" });
    side_text_left(a, p.who + ", in the " + content("lands")[this.at].short, 0.18, top + 0.055, 0.047, "light");
    side_text_left(a, content("helpers")[this.picked].about, 0.18, top + 0.108, 0.036, "#d9ccf5");
    for j in list {
        if j.id == "back" { side_button(a, j, "Back", "#7a63b0", true); continue; }
        side_rect(a, j.x, j.y, j.w, j.h, 0.04, "panel");
        switch j.id { "mend" => side_hammer(a, 0.055, j.y + 0.026, 0.06), "help" => side_sign(a, "heart", 0.055, j.y + 0.026, 0.06, 0.06, "pie"), "deco" => side_sign(a, "flower", 0.055, j.y + 0.026, 0.06, 0.06, "#e85fa0"), _ => side_good(a, content("lands")[this.at].good, 0.055, j.y + 0.026, 0.06) }
        side_text_left(a, j.words, 0.135, j.y + if j.mend > 0 { 0.038 } else { 0.058 }, 0.043, "ink");
        if j.mend > 0 { side_text_left(a, "mends " + j.mend + " of 100", 0.135, j.y + 0.08, 0.034, "off"); }
        draw_does(a, j.does, 0.955, j.y + 0.058, 0.044, true, true);
    }
    let l = this.lands[this.at];
    if l.law >= 0 { let w = content("laws")[this.at].laws[l.law].says; side_text_left(a, "The law: " + w, 0.31, 1.548, min(0.034, 1.1 / (w.len() + 9)), "#d9ccf5"); }
}

/* ---- The book: who remembers what, the laws, and how you rule ---- */

fn open_book() { this.book = 0; this.page = 0; sound("page"); }
fn book_spots() {
    let all = [];
    for k in 0..3 { all.push(#{ id: "t" + k, x: 0.05 + k * 0.302, y: 0.115, w: 0.294, h: 0.095, label: ["Friends", "Laws", "You"][k] }); }
    if this.book == 0 && this.mem.len() > 6 { all.push(#{ id: "page", x: 0.6, y: 1.42, w: 0.34, h: 0.11, label: "More friends" }); }
    if this.book == 1 && this.can_change() { for i in 0..4 { if this.lands[i].law >= 0 { all.push(#{ id: "change" + i, x: 0.68, y: 0.465 + i * 0.255, w: 0.25, h: 0.085, label: "Change the law in the " + content("lands")[i].short }); } } }
    all.push(#{ id: "close", x: 0.06, y: 1.42, w: if this.book == 0 && this.mem.len() > 6 { 0.52 } else { 0.88 }, h: 0.11, label: "Close the book" });
    all
}
fn can_change() { this.phase == "send" && this.law_year != this.season / 4 }
fn book_press(id) {
    if id == "close" { this.book = -1; sound("page"); }
    else if id == "page" { this.page = (this.page + 1) % ((this.mem.len() + 5) / 6); sound("page"); }
    else if id.starts_with("change") { this.book = -1; this.law_year = this.season / 4; this.have[1] = max(this.have[1] - 6, 0); this.ask_law(parse_int(id.sub_string(6)), "send"); }
    else if id.starts_with("t") { let k = parse_int(id.sub_string(1)); if k == this.book { return false; } this.book = k; this.page = 0; sound("page"); }
    else { return false; }
    "keep"
}

fn draw_book() {
    plain_rect(-2.0, -0.5, 5.0, 3.0, "#1a1033a8");
    rect(0.02, 0.09, 0.96, 1.47, 0.05, "#7a4a86");
    rect(0.035, 0.2, 0.93, 1.345, 0.04, "#fffaf0");
    for k in 0..3 { rect(0.05 + k * 0.302, 0.115, 0.294, 0.1, 0.03, if this.book == k { "#fffaf0" } else { "#a677b4" }); text(["Friends", "Laws", "You"][k], 0.197 + k * 0.302, 0.163, 0.045, if this.book == k { "ink" } else { "light" }); }
    let soft = "#6d5f80";
    switch this.book {
        0 => {
            text("What they remember", 0.5, 0.265, 0.05, "ink");
            if this.mem.len() == 0 { text_box("Nobody has asked you for anything yet.", 0.12, 0.5, 0.76, 0.2, 0.045, soft); }
            let from = this.page * 6;
            for k in 0..6 {
                if from + k >= this.mem.len() { break; }
                let m = this.mem[from + k];
                let p = person(m[0]);
                let y = 0.315 + k * 0.18;
                rect(0.06, y, 0.88, 0.168, 0.035, "#f1e6fa");
                goo(#{ name: "mem " + m[0], x: 0.078, y: y + 0.022, size: 0.122, color: p.color, mood: p.mood ?? "happy", eyes: p.eyes ?? "round" });
                text_left(p.who, 0.225, y + 0.043, 0.042, "ink");
                text_right(time_of_year(m[2]) + ", year " + (m[2] / 4 + 1), 0.915, y + 0.043, 0.03, soft);
                text_left("You said, \"" + m[1] + "\"", 0.225, y + 0.108, min(0.037, 1.33 / (m[1].len() + 12)), soft);
            }
            if this.mem.len() > 6 { draw_button(#{ x: 0.6, y: 1.42, w: 0.34, h: 0.11 }, "More", "#7a63b0", true); }
        }
        1 => {
            text("The laws", 0.5, 0.265, 0.05, "ink");
            let laws = content("laws");
            let lands = content("lands");
            for i in 0..4 {
                let y = 0.315 + i * 0.255;
                let l = this.lands[i];
                rect(0.06, y, 0.88, 0.24, 0.035, "#f1e6fa");
                text_left(lands[i].name, 0.09, y + 0.045, 0.042, "ink");
                if l.law < 0 { text_left(if i < this.open { "No law yet. Mend it a little more." } else { "Nobody lives here yet." }, 0.09, y + 0.125, 0.037, soft); continue; }
                let w = laws[i].laws[l.law];
                draw_lean(w.lean, 0.088, y + 0.095, 0.05);
                text_left(w.says, 0.152, y + 0.121, min(0.042, 1.4 / w.says.len()), "ink");
                let end = draw_does([0.0, 1.0], w.does, 0.09, y + 0.19, 0.04, false, true);
                text_left("each season", 0.095 + end, y + 0.191, 0.034, soft);
                if this.can_change() { draw_button(#{ x: 0.68, y: 0.468 + i * 0.255, w: 0.25, h: 0.075 }, "Change", "button", true); }
            }
            text(if this.can_change() { "One change a year, for 6 cheer" } else { "Laws can change once a year, as you send friends out" }, 0.5, 1.365, 0.034, soft);
        }
        _ => {
            text("How you do things", 0.5, 0.265, 0.05, "ink");
            let names = #{ all: "You ask everybody", you: "You make up your mind", king: "You're kind to the King", merry: "You choose the silly way" };
            let most = 1;
            for w in this.ways() { most = max(most, this.weight(w)); }
            let k = 0;
            for w in this.ways() {
                let y = 0.32 + k * 0.125;
                draw_lean(w, 0.075, y + 0.012, 0.07);
                text_left(names[w], 0.17, y + 0.03, 0.041, "ink");
                text_right("" + this.lean[w], 0.92, y + 0.03, 0.041, "ink");
                rect(0.17, y + 0.065, 0.75, 0.024, 0.012, "#e2d5ee");
                if this.weight(w) > 0 { plain_rect(0.17, y + 0.065, 0.75 * this.weight(w) / most, 0.024, lean_color(w)); }
                k += 1;
            }
            text_box(if this.ended == "" { "When all four lands are mended, the two at the top decide what becomes of the crown." } else { "Wishes come true: " + this.wishes_met() + " of " + this.wishes.len() + "." }, 0.09, 0.825, 0.82, 0.09, 0.037, soft);
            text("Endings you've found", 0.5, 0.965, 0.045, "ink");
            let ends = content("ends");
            let i = 0;
            for w in ["king", "all", "you", "merry"] {
                let x = 0.06 + (i % 2) * 0.445; let y = 1.01 + (i / 2) * 0.19; let got = this.ends.contains(w);
                rect(x, y, 0.435, 0.175, 0.035, if got { "#f1e6fa" } else { "#e9e4ec" });
                if got { draw_lean(w, x + 0.182, y + 0.02, 0.07); } else { text("?", x + 0.2175, y + 0.062, 0.08, "off"); }
                let name = if got { ends[w].name } else { "Not yet" };
                text(name, x + 0.2175, y + 0.133, fits(name, 0.4, 0.038), if got { "ink" } else { "off" });
                i += 1;
            }
        }
    }
    draw_button(#{ x: 0.06, y: 1.42, w: if this.book == 0 && this.mem.len() > 6 { 0.52 } else { 0.88 }, h: 0.11 }, "Close");
}
fn wishes_met() { let n = 0; for w in this.wishes { if w { n += 1; } } n }

fn draw() {
    // (Worked out once, for everything beside the scene)
    let a = side_at();
    let map = ["send", "job", "turn", "news"].contains(this.phase);
    if map { this.draw_map(a); } else { this.draw_court(a); this.draw_people(); }
    if this.phase == "fin" {
        let e = content("ends")[this.ended];
        let who = if this.ended == "king" { "king" } else if this.ended == "merry" { "boing" } else { "you" };
        draw_card(#{ title: e.name, good: true, says: " ", goo: person(who).color, }, [["on", "Go on"], ["again", "Again"]]);
        if this.ended != "all" { worn_picture("crown", 0.447, 0.972 + wave(1.6, 0) * 0.003, 0.106, ""); }
        text_box(e.line, 0.14, 1.247, 0.72, 0.112, 0.043, "ink");
        return;
    }
    if this.phase != "ride" { this.draw_top(a); }
    if map { this.draw_labels(a); }
    if !this.talking() {
        switch this.phase {
            "court" => {
                if this.before != "" && this.ask.id != "law" && this.ask.id != "crown" { let words = "Last time: \"" + this.before + "\""; let size = min(0.036, 1.3 / words.len()); let w = words.len() * size * 0.57 + 0.05; side_rect(a, 0.022, 0.24, w, 0.062, 0.03, "shade"); side_text(a, words, 0.022 + w / 2.0, 0.272, size, "light"); }
                draw_said(a, this.ask.who, this.ask.says); this.draw_answers(a); }
            "reply" => this.draw_reply(a),
            "send" => this.draw_send(a),
            "job" => this.draw_job(a),
            "turn" => {
                // What the season brought
                let words = time_of_year(this.season - 1) + " is over";
                side_rect(a, 0.12, 1.21, 0.76, if all_wide(this.sum, 0.06) > 0.0 { 0.24 } else { 0.12 }, 0.06, "shade");
                side_text(a, words, 0.5, 1.275, 0.062, "light");
                draw_does(a, this.sum, 0.5 - all_wide(this.sum, 0.06) / 2.0, 1.38, 0.06, false, false);
            }
            _ => {}
        }
        if this.phase == "send" || this.phase == "job" || this.phase == "court" && this.ask.id != "law" && this.ask.id != "crown" { draw_book_button(a); }
    }
    if this.gift != () && this.talking() { let w = all_wide(this.gift, 0.06); rect(0.5 - w / 2.0 - 0.03, 0.3, w + 0.05, 0.1, 0.05, "shade"); draw_does([0.0, 1.0], this.gift, 0.5 - w / 2.0, 0.35, 0.06, false, false); }
    this.draw_talk();
    if this.book >= 0 && !this.talking() { this.draw_book(); }
}

/* ---- A demo ---- */
// Two seasons of a kingdom that's half mended: whoever comes to ask is answered, and the friends are sent where they're needed

fn watch_start() { this.watch_set(random(2)); this.acts = this.season; this.call_court(); }
fn next_press() {
    switch this.phase {
        "court" => {
            // The answer that helps most with what there's least of
            let list = this.ask.answers; let best = 0; let most = -999;
            for k in 0..list.len() { let n = 0; for i in 0..4 { let much = (list[k].does ?? [0, 0, 0, 0])[i]; n += much * (110 - this.have[i]) / 20; } if n > most { most = n; best = k; } }
            #{ act: ["spot", "a" + best], aim: 3.6 }
        }
        "reply" | "turn" => { if this.phase == "turn" && this.season >= this.acts + 2 && this.wait >= 3.0 { "next" } else { #{ act: ["press", 0.5, if this.phase == "turn" { 1.3 } else { 1.47 }], aim: 2.8 } } }
        "send" => {
            if this.picked == "" { return #{ act: ["spot", "end"], aim: 1.2 }; }
            // A land that needs mending, and one more to gather in
            let to = 0; let least = 100;
            for i in 0..this.open { let n = this.lands[i].p; for w in this.jobs.values() { if w != () && w[0] == i { n += 30; } } if n < least { least = n; to = i; } }
            ["spot", "land" + to]
        }
        "job" => {
            let all = this.jobs_here();
            #{ act: ["spot", if this.jobs.len() % 3 == 2 { "gather" } else { all[0].id }], aim: 1.2 }
        }
        "news" => (),
        _ => "next"
    }
}
