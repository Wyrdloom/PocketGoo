/* ---- A way through a game: pages of levels on a map, levels without end after them, and one a day ---- */
// The game writes journey(), which gives #{ pages: ["The Meadow", "The Pier"], each: 10, names: [...], wild: "Encore" },
// with a name for every level or none, and begin(n), which sets level n up. Numbers past the last page's are levels
// without end, and 0 is today's. It may also have called: "Hole" (what a level is, in place of Level), daily: false for a
// game with none each day (and no diary), back: "Back" for a button that closes the map, more: "More holes" for the button after the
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
fn trek_name() { let n = this.trek.level; let last = trek_last(); if n == 0 { "Today" } else if n > last { journey().wild + " " + (n - last) } else { (journey().called ?? "Level") + " " + n } }
// The same with a name of its own, for the levels that have one: 4. The Long Way
fn trek_title(name) { let n = this.trek.level; if n > 0 && n <= trek_last() { n + ". " + name } else { this.trek_name() } }

fn trek_play(n) {
    this.trek.screen = "play"; this.trek.level = n;
    if n == 0 { this.trek.day = today(); }
    this.begin(n);
    "fresh"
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
fn trek_buttons() { if this.trek.level == 0 { [["map", "Map"], ["again", "Again"]] } else { [["on", if this.trek.level == trek_last() { let j = journey(); j.more ?? j.wild } else { "Next" }], ["again", "Again"], ["map", "Map"]] } }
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
    rect(0.06, y, 0.88, 0.72, 0.07, paint("shade")); rect(0.08, y + 0.02, 0.84, 0.68, 0.055, paint("panel"));
    text(card.title, 0.5, y + 0.1, fits(card.title, 0.74, 0.075), paint("good"));
    let wears = card.wears ?? [];
    if card.goo != () { goo_wearing(#{ name: "card goo", x: 0.145, y: y + 0.17 + if wears.len() > 0 { 0.02 } else { 0.0 }, size: 0.22, color: card.goo, mood: card.mood ?? "joy" }, wears); }
    for i in 0..3 { let g = (if i < card.stars { grow("card star" + i) } else { 1.0 }) * 0.136; sign("star", 0.485 + i * 0.145 - g / 2.0, y + 0.285 - g / 2.0, g, g, if i < card.stars { paint("star") } else { fade(paint("off"), 0.4) }); }
    if card.says != () { text(card.says, 0.5, y + 0.455, fits(card.says, 0.76, 0.046), paint("ink")); }
    let spots = day_card_spots(buttons, true);
    for i in 0..spots.len() { draw_button(spots[i], buttons[i][1], if i == 0 { paint("button") } else { paint("off") }, true); }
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
    let daily = j.daily ?? true; let x = 0.05; let right = if daily { 0.57 } else { 0.95 };
    if j.back != () { let w = if daily { 0.2 } else { 0.28 }; all.push(#{ id: "shut", x: x, y: h - 0.165, w: w, h: 0.13, label: j.back }); x += w + 0.03; }
    all.push(#{ id: "play", x: x, y: h - 0.165, w: right - x, h: 0.13, label: "Play " + if next > last { j.wild + " " + (next - last) } else { (j.called ?? "level").to_lower() + " " + next } });
    if daily { all.push(#{ id: "today", x: 0.6, y: h - 0.165, w: 0.35, h: 0.13, label: "Play today's, the same for everybody" }); }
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
// Keys on the map and on the end card: Space or Enter for the main button, the arrows for the pages, and T for today's, or R and M
// for the end card's other two
fn trek_key(key) {
    if this.talking() { return false; }
    let act = key == " " || key == "Enter"; let page = this.trek.page; let j = journey();
    let id = switch this.trek.screen {
        "map" => if act { "play" } else if key == "t" && (j.daily ?? true) { "today" } else if key == "ArrowLeft" && page > 0 { "before" } else if key == "ArrowRight" && page < j.pages.len() - 1 { "after" } else { "" },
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
            "play" => draw_button(s, s.label),
            "shut" => draw_button(s, s.label, paint("off"), true),
            "today" => {
                draw_button(s, "", paint("good"), true);
                sign(if this.day_went(today()) > 0 { "check" } else { "sun" }, s.x + 0.025, s.y + 0.032, 0.066, 0.066, paint("star")); text("Today", s.x + 0.215, s.y + 0.066, 0.054, paint("light"));
            }
            _ => {}
        }
    }
}
