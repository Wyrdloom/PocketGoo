/* ---- A match between two sides: a cup against goos with names, one match against any of them, or two people ---- */
// For a game with places to play in and goos to play against. The game's content has
//   arenas: [#{ name, says, sign, color }], with whatever else the game keeps about each,
//   foes: [#{ who, says, color, eyes, wears }], where says is how hard it is, and the first three can be picked for one match,
//   cup: [[foe, arena, prize]], the cup's matches, each with something to wear for the first one who wins it,
//   and for its story, people, and tale with c1, c2, and so on for before each match, and end.
//   and sleepy: the easiest a goo gets, with the same numbers as the foes have. Whoever loses twice in a row to the same goo in the
//   cup finds it easier each time, down to this (or to the first foe, where there's none), until they win. So nobody is stuck.
// It writes versus(), which gives #{ title, cup, pick: "Choose a rink", cup_says, solo_says, two_says, two_tips }, and
// match_begins(), which sets a match up, in this.vs.arena, against this.vs.foe when this.vs.mode is "solo" or "cup", and between
// two people when it's "two". Side 1 is you, or blue, and side 2 the rival, or red. At its end it calls
// this.match_over(side, stars, words): who won (0 for nobody), 1 to 3 stars, and how it went in a few words.
// The state has vs: new_versus(). on_frame begins with `if this.vs_frame(seconds) { return true; }`, spots() with
// `if this.vs_away() { return this.vs_spots(); }`, on_spot(id) with `if this.vs_spot(id) { return true; }`, on_key(key) with
// `if this.vs_key(key) { return true; }`, and draw() ends with this.draw_vs(). A spot with the id hold stops for a moment.
// For a demo (\"demo\": true in game.json), the computer must play side 1 too while demo() is true. Matches against the
// hardest goo then start by themselves, one place after another.

fn new_versus() { #{ screen: "menu", mode: "solo", arena: 0, foe: 0, round: 0, stars: [], hats: [""], hat: "", winner: 0, won_stars: 0, says: "", wait: 0.0, prize: "" } }
fn vs_color(name) { if has_color(name) { name } else { #{ blue: "#2f8bff", red: "#ff5a4f", night: "#16244c" }[name] } }
fn vs_two() { this.vs.mode == "two" }
fn vs_arena() { content("arenas")[this.vs.arena] }
fn vs_foe() { let foe = content("foes")[this.vs.foe]; let by = this.vs_eased(); if by == 0 { foe } else { vs_between(foe, vs_easiest(), by / 4.0) } }
// How much easier the cup's goo is by now, from 0 to 4. `vs.lost` is how many matches in a row were lost to each
fn vs_lost() { let lost = this.vs.lost; if lost == () || this.vs.foe >= lost.len() { 0 } else { lost[this.vs.foe] } }
fn vs_eased() { if this.vs.mode == "cup" && !demo() { limit(this.vs_lost() - 1, 0, 4) } else { 0 } }
fn vs_easiest() { try { return content("sleepy"); } catch { return content("foes")[0]; } }
// A foe whose numbers are part of the way to another's
fn vs_between(foe, other, part) {
    for key in foe.keys() {
        let a = foe[key]; let b = other[key];
        if type_of(a) == "map" && type_of(b) == "map" { foe[key] = vs_between(a, b, part); }
        else if type_of(a) == "f64" && b != () { foe[key] = a + (b - a) * part; }
        else if type_of(a) == "i64" && b != () { foe[key] = (a + (b - a) * part).round().to_int(); }
    }
    foe
}
// Whether something else than the match shows, so the match keeps still
fn vs_away() { this.vs.screen != "play" || this.talking() }

// How a side looks: who, color, eyes, and wears
fn vs_look(side) {
    if side == 1 { return #{ who: if this.vs_two() || demo() { "Blue" } else { "You" }, color: vs_color("blue"), eyes: "round", wears: if this.vs.hat == "" { [] } else { [this.vs.hat] } }; }
    if this.vs_two() { #{ who: "Red", color: vs_color("red"), eyes: "slits", wears: ["bow"] } } else { this.vs_foe() }
}
// Words such as "You win" and "Pip wins"
fn vs_does(side, you, they) { let who = this.vs_look(side).who; who + " " + if who == "You" { you } else { they } }

fn vs_start() { this.vs.screen = "play"; this.vs.winner = 0; this.vs.prize = ""; this.vs.news = if this.vs_eased() > 0 { 4.0 } else { 0.0 }; this.match_begins(); }
fn vs_round(n) {
    let one = content("cup")[n];
    this.vs.round = n; this.vs.mode = "cup"; this.vs.foe = one[0]; this.vs.arena = one[1];
    this.vs_start();
    this.tell("c" + (n + 1));
}
fn match_over(side, stars, words) {
    this.vs.screen = "over"; this.vs.winner = side; this.vs.won_stars = 0; this.vs.says = words; this.vs.wait = 0.9;
    if this.vs.mode == "cup" {
        // (The third star is for beating it wide awake)
        if this.vs_eased() > 0 { stars = min(stars, 2); }
        let lost = this.vs.lost ?? []; while lost.len() <= this.vs.foe { lost.push(0); }
        if side == 1 { lost[this.vs.foe] = 0; } else if side == 2 { lost[this.vs.foe] = min(lost[this.vs.foe] + 1, 9); }
        this.vs.lost = lost;
    }
    if side == 1 && this.vs.mode == "cup" {
        let n = this.vs.round;
        let first = n >= this.vs.stars.len();
        while this.vs.stars.len() <= n { this.vs.stars.push(0); }
        this.vs.stars[n] = max(this.vs.stars[n], stars);
        let prize = content("cup")[n][2];
        if !this.vs.hats.contains(prize) { this.vs.hats.push(prize); this.vs.hat = prize; this.vs.prize = prize; }
        if first && n == content("cup").len() - 1 { this.tell("end"); }
    }
    if side == 1 { this.vs.won_stars = stars; }
    if side == 1 || this.vs_two() { fireworks([paint("star"), vs_color("blue"), vs_color("red")], 0.45); }
}

// A match with nobody to press anything: against the cup's last goo, and then at the next place
fn vs_demo(seconds) {
    // (Whatever was on when Demo was pressed, such as a match between two people, gives way to one of its own)
    if !(this.vs.demoing ?? false) { this.vs.demoing = true; this.vs.screen = "menu"; this.talk = []; }
    if this.vs.screen == "hold" { this.vs.screen = "play"; }
    if this.vs.screen == "play" { return false; }
    if this.vs.screen == "over" {
        this.vs.wait -= seconds;
        if this.vs.wait > -3.0 { return true; }
        this.vs.arena = (this.vs.arena + 1) % content("arenas").len();
    }
    this.vs.mode = "solo"; this.vs.foe = content("cup")[content("cup").len() - 1][0];
    this.vs_start();
    true
}

fn vs_frame(seconds) {
    if demo() { return this.vs_demo(seconds); }
    if this.talk_frame(seconds) { return true; }
    if this.vs.screen == "play" { this.vs.news = max((this.vs.news ?? 0.0) - seconds, 0.0); return false; }
    this.vs.wait = max(this.vs.wait - seconds, 0.0);
    true
}

fn vs_map() {
    let cup = content("cup"); let foes = content("foes"); let arenas = content("arenas"); let next = min(this.vs.stars.len() + 1, cup.len());
    #{ title: versus().cup, places: map_places(cup.len(), 0.16, 0.42, 0.68, view_height() - 0.74), names: cup.map(|c| foes[c[0]].who + " at " + arenas[c[1]].name), stars: this.vs.stars, reached: next, now: next, each: "Match" }
}
fn vs_over_buttons() {
    if this.vs_two() { return [["again", "Again"], ["menu", "Menu"]]; }
    if this.vs.mode == "cup" {
        if this.vs.winner != 1 { return [["again", "Try again"], ["menu", "Menu"]]; }
        return if this.vs.round < content("cup").len() - 1 { [["next", "Next match"], ["menu", "Menu"]] } else { [["cup", "The cup"], ["menu", "Menu"]] };
    }
    [["again", "Again"], ["pick", "Change"]]
}

fn vs_spots() {
    if this.talking() { return talk_spots(); }
    let all = []; let high = view_height(); let words = versus();
    switch this.vs.screen {
        "menu" => {
            let y = high * 0.41;
            all.push(#{ id: "cup", x: 0.1, y: y, w: 0.8, h: 0.17, label: words.cup });
            all.push(#{ id: "solo", x: 0.1, y: y + 0.2, w: 0.8, h: 0.17, label: "Play a goo" });
            all.push(#{ id: "two", x: 0.1, y: y + 0.4, w: 0.8, h: 0.17, label: "Two players" });
            if this.vs.hats.len() > 1 { all.push(#{ id: "hat", x: 0.3, y: y + 0.61, w: 0.4, h: 0.29, label: "Change what you wear" }); }
        }
        "pick" => {
            let arenas = content("arenas"); let rows = (arenas.len() + 1) / 2; let h = (high - 0.76) / rows;
            for i in 0..arenas.len() { all.push(#{ id: "arena" + i, x: 0.03 + (i % 2) * 0.475, y: 0.15 + (i / 2) * h, w: 0.465, h: h - 0.012, label: arenas[i].name + ". " + arenas[i].says }); }
            if !this.vs_two() { for i in 0..3 { let f = content("foes")[i]; all.push(#{ id: "foe" + i, x: 0.03 + i * 0.317, y: high - 0.59, w: 0.306, h: 0.38, label: f.who + ", " + f.says }); } }
            all.push(#{ id: "play", x: 0.36, y: high - 0.18, w: 0.61, h: 0.14, label: "Play" });
            all.push(#{ id: "menu", x: 0.03, y: high - 0.18, w: 0.3, h: 0.14, label: "Back" });
        }
        "map" => all = map_spots(this.vs_map()),
        "hold" => { let y = high / 2.0 - 0.08; all.push(#{ id: "shut", x: 0.14, y: y, w: 0.72, h: 0.16, label: "Keep playing" }); all.push(#{ id: "menu", x: 0.14, y: y + 0.2, w: 0.72, h: 0.13, label: "Leave the match" }); }
        "over" => if this.vs.wait <= 0.0 { all = card_spots(this.vs_over_buttons()); }
    }
    all
}

// What a press of a menu, a map, or the end card does. True when it was one of these
fn vs_spot(id) {
    if this.talk_spot(id) { return true; }
    if this.vs.screen == "play" { if id != "hold" { return false; } sound("tap"); this.vs.screen = "hold"; return true; }
    sound("tap");
    switch id {
        "cup" => { this.vs.screen = "map"; }
        "solo" | "two" => { this.vs.mode = id; this.vs.screen = "pick"; if this.vs.foe > 2 { this.vs.foe = 2; } }
        "pick" => { this.vs.screen = "pick"; }
        "play" => this.vs_start(),
        "again" => if this.vs.mode == "cup" { this.vs_round(this.vs.round); } else { this.vs_start(); },
        "next" => this.vs_round(this.vs.round + 1),
        "shut" => { this.vs.screen = "play"; }
        "hat" => { let i = this.vs.hats.index_of(this.vs.hat); this.vs.hat = this.vs.hats[(i + 1) % this.vs.hats.len()]; }
        "menu" | "close" => { this.vs.screen = "menu"; }
        _ => {
            if this.vs.screen == "map" { let n = map_choice(this.vs_map(), id); if n > 0 { this.vs_round(n - 1); } }
            else if id.starts_with("arena") { this.vs.arena = parse_int(id.sub_string(5)); }
            else if id.starts_with("foe") { this.vs.foe = parse_int(id.sub_string(3)); }
        }
    }
    true
}
fn vs_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if ["p", "Escape", "r", "2:p", "2:r"].contains(key) { if this.vs.screen == "play" { this.vs.screen = "hold"; return true; } if this.vs.screen == "hold" { this.vs.screen = "play"; return true; } }
    false
}

/* What shows */

fn vs_goo(side, name, x, y, size, mood) { let look = this.vs_look(side); goo_wearing(#{ name: name, x: x, y: y, size: size, color: look.color, eyes: look.eyes, mood: mood, look_x: if side == 1 { 0.6 } else { -0.6 } }, look.wears); }
// A box in a list that's chosen or not
fn vs_box(b, on) { rect(b.x, b.y, b.w, b.h, 0.035, if on { paint("star") } else { "#ffffff24" }); rect(b.x + 0.01, b.y + 0.01, b.w - 0.02, b.h - 0.02, 0.028, if on { mix(vs_color("night"), "#ffffff", 0.16) } else { mix(vs_color("night"), "#ffffff", 0.07) }); }
// The button that stops for a moment
fn draw_hold(b) { let x = b.x + b.w / 2.0; let y = b.y + b.h / 2.0; oval(x - 0.036, y - 0.036, 0.072, 0.072, paint("shade")); for k in 0..2 { plain_rect(x - 0.014 + k * 0.017, y - 0.015, 0.011, 0.03, paint("light")); } }

// Both sides across the top: who, a mark for each, and whose turn it is (0 for nobody's)
fn draw_vs_sides(y, marks, turn) {
    for side in 1..=2 {
        let look = this.vs_look(side); let on = side == turn;
        let x = if side == 1 { 0.03 } else { 0.515 };
        rect(x, y, 0.455, 0.104, 0.05, if on { look.color } else { paint("shade") });
        if on { frame(x, y, 0.455, 0.104, 0.05, 0.007, fade("#ffffff", 0.8)); }
        this.vs_goo(side, "top " + side, if side == 1 { x + 0.012 } else { x + 0.328 }, y - 0.018 - if on { abs(wave(3.0, 0)) * 0.012 } else { 0.0 }, 0.115, "happy");
        let mid = if side == 1 { x + 0.235 } else { x + 0.22 };
        text(look.who, mid, y + 0.054, fits(look.who, 0.2, 0.046), "#ffffff");
        text("" + marks[side - 1], if side == 1 { x + 0.395 } else { x + 0.06 }, y + 0.054, 0.066, paint(if on { "light" } else { "star" }));
    }
}

fn draw_vs() {
    let high = view_height(); let night = vs_color("night");
    switch this.vs.screen {
        "play" => if (this.vs.news ?? 0.0) > 0.0 && !this.talking() {
            let says = this.vs_look(2).who + " is a little sleepy today"; let see = min(this.vs.news * 2.0, 1.0);
            rect(0.1, high * 0.3, 0.8, 0.1, 0.05, fade(night, 0.88 * see)); text(says, 0.5, high * 0.3 + 0.052, fits(says, 0.72, 0.05), fade("#ffffff", see));
        }
        "menu" => this.draw_vs_menu(),
        "pick" => this.draw_vs_pick(),
        "map" => {
            rect(-1.6, -0.6, 4.2, high + 1.2, 0.0, fade(night, 0.86));
            let map = this.vs_map(); draw_map_of(map);
            let cup = content("cup"); let foes = content("foes");
            for i in 0..cup.len() { let who = foes[cup[i][0]].who; text(who, map.places[i][0], map.places[i][1] + 0.112, 0.034, paint("light")); }
        }
        "hold" => { rect(-1.6, -0.6, 4.2, high + 1.2, 0.0, fade(night, 0.72)); text("Stopped for a moment", 0.5, high / 2.0 - 0.2, 0.07, paint("light")); let s = this.vs_spots(); if s.len() > 1 && s[0].id == "shut" { draw_button(s[0], "Keep playing"); draw_button(s[1], "Leave the match", paint("off"), true); } }
        "over" => if this.vs.wait <= 0.4 && !this.talking() {
            let won = this.vs.winner; let good = won == 1 || (won > 0 && this.vs_two());
            let look = this.vs_look(if won == 0 { 1 } else { won });
            let card = #{ title: if won == 0 { "A draw!" } else { this.vs_does(won, "win!", "wins!") }, good: good, goo: look.color, mood: if won == 0 { "happy" } else { "joy" }, says: if this.vs.prize != "" { "You won something to wear: " + worn_name(this.vs.prize).to_lower() } else { this.vs.says }, wears: look.wears };
            if !this.vs_two() && good { card.stars = this.vs.won_stars; }
            draw_card(card, this.vs_over_buttons());
        }
    }
    this.draw_talk();
}
fn draw_vs_menu() {
    let high = view_height(); let words = versus();
    // (Nothing dims the game behind it: the words have a shadow of their own, and the buttons are solid)
    let big = fits(words.title, 0.94, 0.15); let shade = vs_color("night");
    for d in [[-0.006, -0.004], [0.006, -0.004], [-0.006, 0.006], [0.006, 0.006], [0.0, 0.013]] { text(words.title, 0.5 + d[0], high * 0.115 + d[1], big, shade); }
    text(words.title, 0.5, high * 0.115, big, paint("light"));
    this.vs_goo(1, "menu you", 0.16, high * 0.195, 0.27, "joy");
    let foe = content("foes")[2]; goo_wearing(#{ name: "menu foe", x: 0.57, y: high * 0.195, size: 0.27, color: foe.color, eyes: foe.eyes, mood: "happy", look_x: -0.6 }, foe.wears);
    let won = this.vs.stars.len(); let all = content("cup").len();
    for b in this.vs_spots() {
        if b.id == "hat" { rect(b.x, b.y, b.w, b.h, 0.05, paint("shade")); this.vs_goo(1, "hat you", 0.415, b.y + 0.055, 0.17, "happy"); let says = if this.vs.hat == "" { "Wearing nothing" } else { worn_name(this.vs.hat) }; text(says, 0.5, b.y + 0.255, fits(says, 0.36, 0.038), paint("light")); continue; }
        if !["cup", "solo", "two"].contains(b.id) { continue; }
        rect(b.x, b.y, b.w, b.h, 0.06, if b.id == "cup" { paint("button") } else { paint("shade") });
        sign(#{ cup: "crown", solo: "star", two: "heart" }[b.id], b.x + 0.04, b.y + 0.035, 0.1, 0.1, if b.id == "two" { vs_color("red") } else { paint("star") });
        text_left(#{ cup: words.cup, solo: "Play a goo", two: "Two players" }[b.id], b.x + 0.18, b.y + 0.065, 0.062, paint("light"));
        let says = #{ cup: if won == 0 { words.cup_says } else { "" + won + " of " + all + " won" }, solo: words.solo_says, two: words.two_says }[b.id];
        text_left(says, b.x + 0.18, b.y + 0.12, fits(says, 0.58, 0.038), "#ffffffd0");
    }
}
fn draw_vs_pick() {
    let high = view_height(); let words = versus();
    rect(-1.6, -0.6, 4.2, high + 1.2, 0.0, fade(vs_color("night"), 0.9));
    text(words.pick, 0.5, 0.08, 0.07, paint("light"));
    for b in this.vs_spots() {
        if b.id.starts_with("arena") {
            let i = parse_int(b.id.sub_string(5)); let a = content("arenas")[i];
            vs_box(b, i == this.vs.arena);
            let size = min(b.h - 0.05, 0.13);
            rect(b.x + 0.024, b.y + (b.h - size) / 2.0, size, size, 0.03, a.color); sign(a.sign, b.x + 0.024 + size * 0.2, b.y + (b.h - size * 0.6) / 2.0, size * 0.6, size * 0.6, "#ffffff");
            let x = b.x + size + 0.04; let w = b.w - size - 0.055;
            text_box(a.name, x, b.y + b.h * 0.12, w, b.h * 0.34, 0.044, paint("light"));
            text_box(a.says, x, b.y + b.h * 0.46, w, b.h * 0.42, 0.035, "#ffffffc8");
        } else if b.id.starts_with("foe") {
            let i = parse_int(b.id.sub_string(3)); let f = content("foes")[i]; let on = i == this.vs.foe;
            vs_box(b, on);
            goo_wearing(#{ name: b.id, x: b.x + b.w / 2.0 - 0.095, y: b.y + 0.06, size: 0.19, color: f.color, eyes: f.eyes, mood: if on { "joy" } else { "happy" } }, f.wears);
            text(f.who, b.x + b.w / 2.0, b.y + 0.285, fits(f.who, b.w - 0.03, 0.046), paint("light"));
            text(f.says, b.x + b.w / 2.0, b.y + 0.335, 0.036, paint("star"));
        } else { draw_button(b, b.label, if b.id == "play" { paint("button") } else { paint("off") }, true); }
    }
    if this.vs_two() {
        let y = high - 0.59;
        rect(0.03, y, 0.94, 0.38, 0.04, "#ffffff1c");
        this.vs_goo(1, "two one", 0.05, y + 0.1, 0.2, "joy"); this.vs_goo(2, "two two", 0.75, y + 0.1, 0.2, "joy");
        text_box(words.two_tips, 0.26, y + 0.04, 0.48, 0.3, 0.045, paint("light"));
    }
}
