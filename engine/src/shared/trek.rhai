/* ---- A way through a game: pages of levels on a map, levels without end after them, and one a day ---- */
// The game writes journey(), which gives #{ pages: ["The Meadow", "The Pier"], each: 10, names: [...], wild: "Encore" },
// with a name for every level or none, and begin(n), which sets level n up. Numbers past the last page's are levels
// without end, and 0 is today's. It may also have called: "Hole" (what a level is, in place of Level), daily: false for a
// game with none each day (and no diary), no wild when the levels past the last just count on, back: "Back" for a button that closes the map, more: "More holes" for the button after the
// last level (wild's own name, without it), and low: 0.15 for room the game
// uses between the stops and the buttons. `each` is a list when the pages have different numbers of levels, and `names` may be
// the name of the content's list of levels, such as "levels", when each of those has a name.
// The state has `trek: new_trek()` and `diary: new_diary()`. When its screen is "map", spots() gives this.trek_spots(), on_spot(id) answers with this.trek_spot(id), on_key(key) with
// `if this.trek.screen != "play" { return this.trek_key(key); }`, and draw() ends with this.draw_trek().

fn new_trek() { #{ screen: "play", page: 0, level: 1, reached: 1, stars: [], day: 0 } }
// How many levels a page has, the number of its first, and how many all pages have
fn trek_each(page) { let each = journey().each; if type_of(each) == "array" { each[page] } else { each } }
fn trek_first(page) { let each = journey().each; if type_of(each) != "array" { return page * each + 1; } let n = 1; for i in 0..page { n += each[i]; } n }
fn trek_last() { let j = journey(); if type_of(j.each) == "array" { trek_first(j.pages.len()) - 1 } else { j.pages.len() * j.each } }
// What a page's levels are called. A game whose names are elsewhere writes its own
fn trek_names(page) {
    let names = journey().names; let first = trek_first(page) - 1; let many = trek_each(page);
    switch type_of(names) { "()" => (), "string" => content(names).extract(first, many).map(|l| l.name), _ => names.extract(first, many) }
}
fn on_map() { this.trek.screen == "map" }
fn trek_page(n) { let page = journey().pages.len() - 1; while page > 0 && n < trek_first(page) { page -= 1; } page }

// What a level is called, for its badge: Today, Level 4, or Encore 2
fn trek_name() { let n = this.trek.level; let last = trek_last(); if n == 0 { "Today" } else if n > last && journey().wild != () { journey().wild + " " + (n - last) } else { (journey().called ?? "Level") + " " + n } }
// The same with a name of its own, for the levels that have one: 4. The Long Way
fn trek_title(name) { let n = this.trek.level; if n > 0 && n <= trek_last() { n + ". " + name } else { this.trek_name() } }

// The next level is made ahead, a try each frame, while a card or the map is up, so opening it doesn't stop the picture. For
// a game whose made levels follow its last one: on_frame calls it, and goes on while it's true
fn trek_ahead() {
    let n = switch this.trek.screen { "end" => this.trek.level + 1, "home" | "map" => this.trek.reached, _ => 0 };
    n > trek_last() && !try_level(n - trek_last())
}
fn trek_play(n) {
    this.trek.screen = "play"; this.trek.level = n;
    if n == 0 { this.trek.day = today(); }
    this.begin(n);
    "fresh"
}
// The map for a game that had none and only counted its levels: `level` is the one it's on, `won` whether that's just been won, and
// `sum` the stars won so far, which go to the latest levels, with one at least for each
fn trek_from(level, won, sum) {
    let trek = new_trek(); trek.level = level; trek.reached = if won { level + 1 } else { level };
    for i in 1..trek.reached { trek.stars.push(1); sum -= 1; }
    for i in 0..trek.stars.len() { let more = limit(sum, 0, 2); trek.stars[trek.stars.len() - 1 - i] += more; sum -= more; }
    trek
}
fn open_trek() { this.trek.screen = "map"; let n = if this.trek.level == 0 { this.trek.reached } else { this.trek.level }; this.trek.page = trek_page(n); }

// A level is done, with 1 to 3 stars. The best is kept, so trying one again never takes anything away
fn trek_won(stars) {
    let n = this.trek.level;
    if n == 0 { this.keep_day(this.trek.day, if stars > 1 { 2 } else { 1 }); return; }
    while this.trek.stars.len() < n { this.trek.stars.push(0); }
    this.trek.stars[n - 1] = max(this.trek.stars[n - 1], stars);
    this.trek.reached = max(this.trek.reached, n + 1);
}

// Every star won so far
fn trek_total() { let n = 0; for s in this.trek.stars { n += s; } n }

// The end of a level: its buttons, what they do, and its card, which for today's has the streak under it
fn trek_buttons() { if this.trek.level == 0 { [["map", "Map"], ["again", "Again"]] } else { [["on", if this.trek.level == trek_last() { let j = journey(); j.more ?? j.wild ?? "Next" } else { "Next" }], ["again", "Again"], ["map", "Map"]] } }
fn trek_end_spots() { day_card_spots(this.trek_buttons(), this.trek.level == 0) }
fn draw_trek_end(card) { this.draw_day_card(card, this.trek_buttons(), this.trek.level == 0); }
// The end card of a level or a round, which is higher for today's, to leave room for the week under it
fn day_card_spots(buttons, daily) {
    let all = card_spots(buttons);
    if daily { for i in 0..all.len() { all[i].y -= 0.16; } }
    all
}
fn draw_day_card(card, buttons, daily) {
    if !daily { draw_card(card, buttons); return; }
    let y = card_top() - 0.16;
    draw_card_at(card, buttons, day_card_spots(buttons, true), y);
    this.draw_streak(y + 0.75, card.goo ?? paint("good"));
}

fn trek_map() {
    let j = journey(); let page = this.trek.page; let n = trek_each(page); let low = j.low ?? 0.0;
    #{ title: j.pages[page], places: map_places(n, 0.2, 0.36, 0.6, view_height() - 0.68 - low), names: trek_names(page), each: j.called, stars: this.trek.stars, reached: min(this.trek.reached, trek_last()), now: this.trek.reached, first: trek_first(page) }
}
fn trek_spots() {
    let h = view_height(); let last = trek_last(); let next = this.trek.reached; let all = []; let j = journey();
    for s in map_spots(this.trek_map()) { if s.id != "close" { all.push(s); } }
    if this.trek.page > 0 { all.push(#{ id: "before", x: 0.03, y: 0.03, w: 0.13, h: 0.13, label: "The page before" }); }
    if this.trek.page < j.pages.len() - 1 { all.push(#{ id: "after", x: 0.84, y: 0.03, w: 0.13, h: 0.13, label: "The next page" }); }
    // (Three buttons go closer to the sides, so what to play next has room for its words)
    let daily = j.daily ?? true; let three = daily && j.back != (); let x = if three { 0.03 } else { 0.05 }; let right = if three { 0.63 } else if daily { 0.57 } else { 0.95 };
    if j.back != () { let w = if daily { 0.2 } else { 0.28 }; all.push(#{ id: "shut", x: x, y: h - 0.165, w: w, h: 0.13, label: j.back }); x += w + if three { 0.02 } else { 0.03 }; }
    all.push(#{ id: "play", x: x, y: h - 0.165, w: right - x, h: 0.13, label: "Play " + if next > last && j.wild != () { j.wild + " " + (next - last) } else { (j.called ?? "level").to_lower() + " " + next } });
    if daily { all.push(#{ id: "today", x: if three { 0.65 } else { 0.6 }, y: h - 0.165, w: if three { 0.32 } else { 0.35 }, h: 0.13, label: "Play today's, the same for everybody" }); }
    all
}
// What a spot of the map or of the end card does, or false when it's neither
fn trek_spot(id) {
    if this.on_map() {
        sound("tap");
        switch id {
            "before" => { this.trek.page = max(this.trek.page - 1, 0); return "keep"; }
            "after" => { this.trek.page = min(this.trek.page + 1, journey().pages.len() - 1); return "keep"; }
            "play" => return this.trek_play(this.trek.reached),
            "today" => return this.trek_play(0),
            "shut" => { this.trek.screen = "play"; return "keep"; }
            _ => { let n = map_choice(this.trek_map(), id); return if n > 0 { this.trek_play(n) } else { false }; }
        }
    }
    switch id {
        "map" => { sound("tap"); this.open_trek(); return "keep"; }
        "again" => { sound("tap"); return this.trek_play(this.trek.level); }
        "on" => { sound("tap"); return this.trek_play(this.trek.level + 1); }
        _ => {}
    }
    false
}
// Keys on the map and on the end card: Space or Enter for the main button, the arrows for the pages, T for today's, and M to go back, or R and M
// for the end card's other two
fn trek_key(key) {
    if this.talking() { return false; }
    let act = key == " " || key == "Enter"; let page = this.trek.page; let j = journey();
    let id = switch this.trek.screen {
        "map" => if act { "play" } else if key == "m" && j.back != () { "shut" } else if key == "t" && (j.daily ?? true) { "today" } else if key == "ArrowLeft" && page > 0 { "before" } else if key == "ArrowRight" && page < j.pages.len() - 1 { "after" } else { "" },
        "end" => if act { this.trek_buttons()[0][0] } else if key == "r" { "again" } else if key == "m" { "map" } else { "" },
        _ => ""
    };
    if id == "" { false } else { this.on_spot(id) }
}
fn draw_trek() {
    let map = this.trek_map();
    rect(0.18, 0.035, 0.64, 0.12, 0.05, paint("shade"));
    text(map.title, 0.5, 0.096, fits(map.title, 0.58, 0.066), paint("light"));
    draw_map_stars(map, 0.34, 0.175);
    level_map(#{ places: map.places, first: map.first, stars: map_page_stars(map), open: map_open(map), now: if this.trek.reached > trek_last() { -1 } else { this.trek.reached - map.first }, size: 0.14, path: paint("path"), paint: paint("button"), closed: paint("closed"), star: paint("star"), ink: theme().button_ink ?? paint("light") });
    for s in this.trek_spots() {
        switch s.id {
            "before" | "after" => { rect(s.x, s.y, s.w, s.h, 0.045, paint("shade")); sign("arrow", s.x + 0.032, s.y + 0.032, 0.066, 0.066, paint("light"), if s.id == "before" { 180 } else { 0 }); }
            // (Beside two others, a long name goes without its "Play", so it isn't written small)
            "play" => draw_button(s, if s.w < 0.4 && s.label.len() > 14 { s.label.sub_string(5) } else { s.label }),
            "shut" => draw_button(s, s.label, paint("off"), true),
            "today" => {
                draw_button(s, "", paint("good"), true);
                sign(if this.day_went(today()) > 0 { "check" } else { "sun" }, s.x + 0.025, s.y + 0.032, 0.066, 0.066, paint("star")); text("Today", s.x + 0.215, s.y + 0.066, 0.054, paint("light"));
            }
            _ => {}
        }
    }
}

// A demo of a game with a map and a card at the end of each level. on_frame() starts with
// `if demo() && this.demo_trek(seconds, 5, this.phase != "play") { return true; }`, where 5 is the level it begins with and the last says whether
// a card is up. It sets that level up, waits at each card and goes on, every other time by way of the map. True when there's nothing more to do.
fn demo_trek(seconds, first, over) {
    if this.auto == () {
        this.auto = #{ on: "", t: 0.0, cards: 0 };
        this.trek = new_trek(); this.trek.reached = first;
        for i in 1..first { this.trek.stars.push(3 - i % 2); }
        this.trek_play(first);
        return true;
    }
    if this.talking() {
        if this.auto.on != "talk" + this.said { this.auto.on = "talk" + this.said; this.auto.t = 0.0; }
        this.auto.t += seconds;
        if this.auto.t > 2.4 { this.go_on(); }
        return true;
    }
    let on = if this.on_map() { "map" } else if over { "card" } else { "play" };
    if this.auto.on != on { this.auto.on = on; this.auto.t = 0.0; if on == "card" { this.auto.cards += 1; } }
    this.auto.t += seconds;
    if on == "map" { if this.auto.t > 2.5 { this.on_spot("play"); } return true; }
    if on == "card" && this.auto.t > 3.5 {
        let spots = this.spots();
        // (It begins again before the levels get too hard to do well)
        if this.trek.level >= first + 6 { this.auto = (); return true; }
        if spots.len() > 0 { this.on_spot(if this.auto.cards % 2 == 1 && this.trek.stars.len() >= this.trek.level { "map" } else { spots[0].id }); return true; }
    }
    false
}

// For one without a map: true once a demo has shown the end of a game for `long` seconds, when it's time to go on
fn demo_wait(seconds, over, long) {
    if !over { this.auto.t = 0.0; return false; }
    this.auto.t += seconds;
    this.auto.t > long
}
// Everything as it is at the very start, but for `auto`
fn demo_fresh() { let auto = this.auto ?? #{ t: 0.0 }; this.clear(); this.mixin(start(())); this.auto = auto; }

// For the watch_start() of a demo: a level far past the last page's, which the player won't open next, with no story before it. It's
// one of the first 300, whose tries a recipe can know, so nobody waits for it
fn trek_away() {
    this.hush();
    this.trek_play(trek_last() + 100 + random(180));
    this.hush();
}
// What a demo does about the end card, at the start of the game's next_press(), or () while a level is played
fn trek_demo() { this.trek_demo(this.trek.screen == "end") }
// The same for a game that knows by itself whether its card is up
fn trek_demo(ended) {
    if !ended { this.end_seen = false; return (); }
    if this.end_seen != true { this.end_seen = true; return ["wait", 2.5]; }
    #{ act: ["spot", "on"], aim: 0.6, rest: 1.0 }
}
