/* ---- Somebody at the door, with something to ask ---- */
// Goos who drop by with a question, for a game that goes on. Each has two answers, both of them good for something, and may
// come back later because of what they were told. They wait as long as it takes, and nothing is lost by leaving them there.
//
// content("callers") has them: #{ id, who: one of content("people"), says, picks: two of #{ says, cost, gives, n, reply: what's
// said once it's picked }, star: from which star on, after: "band 0" for one who only comes after the first answer to "band",
// has: something that must be there first, once: true for one who never asks again }. What an answer gives is "coins", "later"
// (coins a while after, when `back` is said), or something of the game's own, which it does in caller_gives and names in
// caller_words. Costs and coins are for a beginner, and grow by caller_worth.
//
// These use `caller`, `met`, `owed`, `call_in`, and `last_call`, and what coins use. Set them to (), [], [], 40.0, and -1 in
// start. A game saved before it had callers does without them.
//
// Put `if this.asking() { return this.caller_spots(); }` in spots, and the button from caller_button(x, y) among the rest;
// `if this.caller_spot(id) { return "keep"; }` in on_spot; `if this.caller_key(key) { return true; }` in on_key, where nothing
// else is open; `if this.callers_frame(seconds) { return true; }` in on_frame; and draw_caller_button(x, y) and draw_caller().

fn caller_gives(what, n) { }
fn caller_words(what, n) { ["gem", ""] }
fn caller_fits(caller) { true }
// (Not before there's anything to see, or while the first steps are being learned)
fn caller_ready() { this.goal > 1 }
fn caller_worth() { max(this.avg / 250.0, 1.0) }
fn caller_coins(n) { max((n * this.caller_worth() / 5.0).round().to_int() * 5, if n > 0 { 5 } else { 0 }) }

fn asking() { this.caller != () && this.caller.open }
fn caller_now() { content("callers")[this.caller.n] }

// True while somebody is being listened to, when everything else keeps still
fn callers_frame(seconds) {
    if this.met == () { this.met = []; this.owed = []; this.call_in = 40.0; this.last_call = -1; }
    if this.asking() { return true; }
    let i = this.owed.len() - 1;
    while i >= 0 {
        this.owed[i].left -= seconds;
        if this.owed[i].left <= 0.0 { let due = this.owed.remove(i); this.coins += due.n; this.say_so(due.says + " +" + short(due.n)); rise("+" + short(due.n), 0.5, 0.34, 0.06, paint("gold")); sound("coins"); }
        i -= 1;
    }
    if this.caller != () || !this.caller_ready() { return false; }
    this.call_in -= seconds;
    if this.call_in > 0.0 { return false; }
    this.call_in = 30.0;
    let n = this.next_caller();
    if n < 0 { return false; }
    this.caller = #{ n: n, open: false, on: 0 };
    if this.met.len() == 0 { this.say_so("Someone has a question"); }
    sound("bell");
    false
}
// Somebody new, or else one who was here before but not just now
fn next_caller() {
    let all = content("callers"); let fresh = []; let old = [];
    for i in 0..all.len() {
        let c = all[i];
        if (c.star ?? 0) > (this.star ?? 0) || (c.after != () && !this.met.contains(c.after)) || !this.caller_fits(c) { continue; }
        if !this.met.contains(c.id + " 0") && !this.met.contains(c.id + " 1") { fresh.push(i); }
        else if c.once != true && i != this.last_call { old.push(i); }
    }
    if fresh.len() > 0 { fresh[random(fresh.len())] } else if old.len() > 0 { old[random(old.len())] } else { -1 }
}

fn caller_button(x, y) { if this.caller == () { () } else { #{ id: "caller", x: x, y: y, w: 0.106, h: 0.106, label: content("people")[this.caller_now().who].who + " has a question" } } }
fn caller_pick_words(pick) {
    let n = pick.n ?? 0;
    switch pick.gives { "coins" => ["", "+" + short(this.caller_coins(n))], "later" => ["", short(this.caller_coins(n)) + " later"], _ => this.caller_words(pick.gives, n) }
}
fn caller_spots() {
    let y = view_height() - 0.3;
    let picks = this.caller_now().picks;
    let all = [#{ id: "caller later", x: 0.84, y: y - 0.5, w: 0.12, h: 0.1, label: "Let them wait" }];
    for i in 0..2 {
        let cost = this.caller_coins(picks[i].cost ?? 0);
        all.push(#{ id: "answer " + i, x: 0.03 + i * 0.475, y: y, w: 0.465, h: 0.25, label: picks[i].says + ", " + this.caller_pick_words(picks[i])[1] + if picks[i].gives == "coins" || picks[i].gives == "later" { " coins" } else { "" } + if cost > 0 { ", costs " + counted(cost, "coin") } else { "" } });
    }
    all
}
fn answer_caller(i) {
    let c = this.caller_now(); let pick = c.picks[i];
    if !this.spend(this.caller_coins(pick.cost ?? 0)) { return; }
    let coins = this.caller_coins(pick.n ?? 0);
    this.say_so(pick.reply);
    switch pick.gives {
        "coins" => { this.coins += coins; rise("+" + short(coins), 0.5, 0.34, 0.06, paint("gold")); sound("coins"); }
        "later" => { this.owed.push(#{ left: 75.0, n: coins, says: pick.back }); sound("gift"); }
        _ => { this.caller_gives(pick.gives, pick.n ?? 0); sound("gift"); }
    }
    burst(0.5, 0.32, paint("gold"), 16);
    if !this.met.contains(c.id + " " + i) { this.met.push(c.id + " " + i); }
    this.last_call = this.caller.n;
    this.caller = ();
    this.call_in = 80.0 + random() * 50.0;
}
fn caller_spot(id) {
    if this.caller == () { return false; }
    switch id {
        "caller" => { this.caller.open = true; sound("open"); }
        "caller later" => { this.caller.open = false; sound("tap"); }
        "answer 0" => this.answer_caller(0),
        "answer 1" => this.answer_caller(1),
        _ => return false
    }
    true
}
// C opens it, the arrows go between the answers, and Enter gives one
fn caller_key(key) {
    if this.caller == () { return false; }
    if !this.caller.open { if key != "c" { return false; } this.keys = true; return this.caller_spot("caller"); }
    switch key {
        "ArrowLeft" | "ArrowUp" => { this.caller.on = 0; this.keys = true; }
        "ArrowRight" | "ArrowDown" => { this.caller.on = 1; this.keys = true; }
        "Enter" | " " => this.answer_caller(this.caller.on),
        "Backspace" | "Escape" | "c" => { this.caller_spot("caller later"); }
        _ => return false
    }
    true
}

fn caller_look(size, x, y) { let who = content("people")[this.caller_now().who]; who.name = "caller"; who.x = x; who.y = y; who.size = size; who }
fn draw_caller_button(x, y) {
    if this.caller == () { return; }
    let s = 0.106 * grow("caller" + this.met.len()); let d = (0.106 - s) / 2.0; let bob = abs(wave(3.0, 0.0)) * 0.006;
    rect(x + d, y + d, s, s, 0.034 * s / 0.106, paint("light"));
    let who = this.caller_look(s * 0.76, x + d + s * 0.12, y + d + s * 0.17 - bob);
    goo_wearing(who, who.wears ?? []);
    plain_oval(x + 0.07, y - 0.018 - bob, 0.05, 0.05, paint("gold")); text("?", x + 0.095, y + 0.008 - bob, 0.042, paint("ink"));
}
fn draw_caller() {
    if !this.asking() { return; }
    let high = view_height(); let c = this.caller_now(); let y = high - 0.3;
    // (Past the view each way, for full screen)
    plain_rect(-2.0, -2.0, 5.0, high + 4.0, fade(paint("ink"), 0.35));
    let who = this.caller_look(0.27, 0.05, y - 0.5); let wears = who.wears ?? [];
    if wears.len() > 0 { goo_wearing(who, wears); who.goo = false; }
    who.says = c.says; who.y = y - 0.284; who.h = 0.262; who.more = false; who.right = false; who.box = paint("light"); who.ink = paint("ink");
    speech(who);
    let spots = this.caller_spots();
    rect(spots[0].x, spots[0].y, 0.12, 0.1, 0.045, paint("shade")); sign("cross", spots[0].x + 0.035, spots[0].y + 0.025, 0.05, 0.05, paint("light"));
    for i in 0..2 {
        let b = spots[i + 1]; let pick = c.picks[i];
        let down = if pressing(b.id) { 0.005 } else { 0.0 };
        if this.caller.on == i && this.keys == true { rect(b.x - 0.008, b.y - 0.008, b.w + 0.016, b.h + 0.016, 0.05, paint("gold")); }
        rect(b.x + down, b.y + down, b.w - down * 2.0, b.h - down * 2.0, 0.045, paint("light"));
        let mid = b.x + b.w / 2.0; let ink = paint("ink");
        text(pick.says, mid, b.y + 0.06, fits(pick.says, b.w - 0.04, 0.046), ink);
        // What it brings, on a bar of its own, and what it costs under it
        let what = this.caller_pick_words(pick); let cost = this.caller_coins(pick.cost ?? 0);
        let line = b.y + if cost > 0 { 0.125 } else { 0.155 };
        rect(b.x + 0.025, line - 0.036, b.w - 0.05, 0.072, 0.034, paint("shade"));
        let size = fits(what[1], b.w - 0.15, 0.042); let wide = what[1].len() * size * 0.52 + 0.06; let from = mid - wide / 2.0;
        if what[0] == "" { plain_oval(from, line - 0.024, 0.048, 0.048, paint("gold")); } else { sign(what[0], from, line - 0.024, 0.048, 0.048, paint("gold")); }
        text_left(what[1], from + 0.058, line + 0.002, size, paint("light"));
        if cost > 0 { let w = coins_wide(cost, 0.04); text_left("for", mid - w / 2.0 - 0.045, b.y + 0.207, 0.036, ink); coins_text(cost, mid - w / 2.0 + 0.02, b.y + 0.207, 0.04, if this.coins < cost { paint("bad") } else { ink }); }
    }
}

// What a demo says to a caller: the first answer, if there are coins for it
fn watch_answer() { ["spot", if this.coins >= this.caller_coins(this.caller_now().picks[0].cost ?? 0) { "answer 0" } else { "answer 1" }] }
