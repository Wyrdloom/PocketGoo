/* ---- Logic boards: a map of boards solved by thinking, with no clock to beat, hints that say why, and undo ---- */
// A game's start is new_logic() with its own state added. Its make, begin, on_frame, spots, on_spot, and on_key only call
// logic_board, logic_begin, logic_frame, logic_spots, logic_spot, and logic_key. It writes set_up(text, way), which reads
// a level's letters, turned or seen from the other side by `way` (0 to 7), is_done(), find_step(), which gives a hint as
// #{ why, says, set, look }, do_step(tip), take_back(step), words_now(), host_joy(), board_key(key), more_spots(), and
// other_spot(id). `past` is every step so far, `tip` the hint that shows, and `spent` the seconds it has taken.

fn new_logic() {
    #{ v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, setup: 0, past: [], hints: 0, tip: (), says: "", says_time: 0.0, spent: 0.0, times: [], fastest: false, won: 0, end: 0.0, pick: -1 }
}
// A board past the last level: one that was worked out beforehand, and later on seen from its other sides
fn logic_board(plan) { let n = plan.number - trek_last() - 1; if n < 0 { n = plan.number; } logic_at(n) }
fn logic_at(n) { let all = content("more"); let k = all.len(); #{ text: all[n % k], way: (n / k) % 8 } }
fn logic_begin(n) {
    let one = if n == 0 { logic_at(this.trek.day * 83 + 7) } else if n <= trek_last() { #{ text: content("levels")[n - 1], way: 0 } } else { make_level(n) };
    if n == 0 { one.way = (this.trek.day / content("more").len() + 5) % 8; }
    this.setup += 1; this.past = []; this.hints = 0; this.tip = (); this.says = ""; this.says_time = 0.0; this.spent = 0.0; this.won = 0; this.end = 0.0; this.pick = -1;
    this.set_up(one.text, one.way);
    if n > trek_last() { this.tell("wild"); } else if n > 0 { this.tell("level" + n); }
}
// Where a square goes when a board is seen from its other side: [column, row] of one that's w by h
fn logic_turned(x, y, w, h, way) { if way % 2 == 1 { x = w - 1 - x; } if way / 2 % 2 == 1 { y = h - 1 - y; } if way >= 4 { [y, x] } else { [x, y] } }

fn logic_say(words) { this.says = words; this.says_time = 3.2; }
fn logic_stars() { if this.hints == 0 { 3 } else if this.hints <= 3 { 2 } else { 1 } }
// After every step. The win is kept here at once, and its card comes a moment later
fn logic_after() {
    this.tip = ();
    if this.won > 0 || !this.is_done() { return; }
    this.won = this.logic_stars(); this.end = 1.7; this.pick = -1; this.says_time = 0.0;
    let n = this.trek.level; let took = max(this.spent.to_int(), 1);
    this.fastest = false;
    if n > 0 {
        while this.times.len() < n { this.times.push(0); }
        if this.times[n - 1] == 0 || took < this.times[n - 1] { this.fastest = this.times[n - 1] > 0; this.times[n - 1] = took; }
    }
    this.trek_won(this.won);
    sound("all"); fireworks(["star", "hero", "light", "star"], 0.62);
}
fn logic_undo() {
    if this.won > 0 || this.past.len() == 0 { return false; }
    this.take_back(this.past.pop()); this.tip = (); this.says_time = 0.0; sound("back");
    true
}
fn logic_all_back() {
    if this.won > 0 || this.past.len() == 0 { return false; }
    while this.past.len() > 0 { this.take_back(this.past.pop()); }
    this.tip = (); this.says_time = 0.0; sound("back");
    true
}
// The first press shows where to look and why, and the second does it
fn logic_hint() {
    if this.won > 0 { return false; }
    if this.tip != () { let tip = this.tip; this.do_step(tip); return true; }
    let tip = this.find_step(); if tip == () { return false; }
    this.tip = tip; this.hints += 1; this.says_time = 0.0; sound("idea");
    true
}

fn logic_frame(seconds) {
    if this.talk_frame(seconds) || this.trek.screen != "play" { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    if this.won == 0 { this.spent += seconds; return true; }
    this.end -= seconds;
    if this.end <= 0.0 { this.trek.screen = "end"; sound("win"); if this.trek.level == trek_last() { this.tell("end"); } }
    true
}

// `first` is what goes before Undo in the row of buttons, as riddle_row has them
fn logic_spots(first) {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    if this.won > 0 { return []; }
    let none = this.past.len() == 0;
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }];
    for s in riddle_row(first + [["undo", 1, "Undo", "Take back a step", none], ["again", 1, "Again", "Take back every step", none], ["hint", 1.2, if this.tip != () { "Do it" } else { "Hint" }, if this.tip != () { "Do what the hint says" } else { "Show where to look, and why" }]]) { all.push(s); }
    all + this.more_spots()
}
// For sideways(): the board, then the top, the game's own parts, and the row of buttons beside it
fn logic_sideways(board, own) {
    if this.trek.screen != "play" || this.talking() { return (); }
    [board, [0.02, 0.02, 0.96, 0.275]] + own + [[0.02, view_height() - 0.17, 0.96, 0.15]]
}
fn logic_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.trek.screen != "play" { return this.trek_spot(id); }
    if this.won > 0 { return false; }
    let done = switch id { "map" => { return this.trek_spot(id); } "undo" => this.logic_undo(), "again" => this.logic_all_back(), "hint" => this.logic_hint(), _ => this.other_spot(id) };
    if done { "keep" } else { false }
}
fn logic_key(key) {
    if this.talk_key(key) { return true; }
    if this.trek.screen != "play" { return this.trek_key(key); }
    if this.talking() { return false; }
    if this.won > 0 { return true; }
    switch key { "z" => this.logic_spot("undo"), "r" => this.logic_spot("again"), "h" => this.logic_spot("hint"), "m" => this.logic_spot("map"), _ => this.board_key(key) }
}

// The top: the map, the level, the clock, and the stars it would give. Below it the host, who says what a hint is about
fn draw_logic_top(color) {
    draw_riddle_top(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 }, this.trek_name(), minutes(this.spent), this.logic_stars());
    let tip = this.tip; let words = if this.won > 0 { host_joy() } else if tip != () { tip.says } else if this.says_time > 0.0 { this.says } else { this.words_now() };
    goo(#{ name: "host", x: 0.03, y: 0.165, size: 0.125, color: color, mood: if this.won > 0 { "joy" } else if tip != () && tip.why == "mistake" { "worried" } else { "happy" }, look_x: 0.5, look_y: if tip != () { 1.0 } else { 0.3 } });
    plain_rect(0.166, 0.205, 0.03, 0.03, 0.005, paint("panel"), 45);
    rect(0.176, 0.163, 0.794, 0.125, 0.035, paint("panel"));
    text_box(words, 0.196, 0.168, 0.754, 0.115, 0.041, paint("ink"));
}
fn draw_logic_bottom() {
    if this.trek.screen == "end" {
        if this.talking() { this.draw_talk(); return; }
        let n = this.trek.level;
        let says = "It took " + minutes(this.spent) + (if this.fastest { ", your fastest yet" } else if n > 0 && n <= this.times.len() && this.times[n - 1] < this.spent.to_int() { ". Your fastest is " + minutes(this.times[n - 1]) } else { "" }) + ".";
        if this.won < 3 { says += if this.won == 2 { " 3 stars take no hints." } else { " 2 stars take 3 hints at most." }; }
        this.draw_trek_end(#{ title: ["Well done!", "Lovely work!", "All by yourself!"][this.won - 1], good: true, stars: this.won, goo: "hero", says: says });
        return;
    }
    if this.won == 0 && !this.talking() { draw_riddle_row(this.spots().filter(|s| ["notes", "undo", "again", "hint"].contains(s.id)), #{ hint: paint("good") }, if this.tip != () { "hint" } else { "" }); }
    this.draw_talk();
}

// For the watch_start() and next_press() of a demo: every step is shown as a hint shows it, with why, and then it's done. The
// game has step_press(tip), the press for a step, or () for one that's done at once, such as many squares marked together
fn logic_demo() {
    let next = this.trek_demo();
    if next != () { return next; }
    if this.won > 0 { return ["wait", 0.5]; }
    if this.tip == () { this.tip = this.find_step(); return if this.tip == () { "next" } else { ["wait", if this.past.len() < 5 { 1.8 } else { 1.0 }] }; }
    let press = this.step_press(this.tip);
    if press != () { return #{ act: press, aim: 0.45, rest: 0.35 }; }
    this.do_step(this.tip);
    ["wait", 0.5]
}
