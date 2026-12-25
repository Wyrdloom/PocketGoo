// Finish the Picture: one squiggle a day, the same for everybody, and the player draws the rest. The paper, its tools, the
// links, and the album of twelve are the shared sketch's, and the streak is the shared days'. A picture is #{ day, lines }: the
// squiggle itself isn't kept, since its day tells which one it is. `screen` is "paint", "album", or "show".

fn start(puzzle) {
    #{ screen: "paint", day: -1, kept: -1, art: new_sketch(), diary: new_diary(), pictures: [], gone: (), shown: (), seen: -1, play: 0.0, code: "", idea: 0, idea_time: 0.0, look: [0.0, 0.6], time: 0.0, note: "", note_time: 0.0, talk: [], said: 0, told: [] }
}
fn theme() { #{ button: "go", shade: "shade", panel: "panel" } }
fn day_now() { if this.day < 0 { today() } else { this.day } }

/* ---- Squiggles ---- */

fn day_dice(day, sides, which) { ((day * 7919 + which * 104729 + 31) % 1000003 * 48271 % 2147483647) % sides }
// (Every squiggle comes once before any comes again, each time turned another way)
fn squiggle_of(day) { let all = content("squiggles"); all[abs(day * 7) % all.len()] }
fn squiggle_line(day) {
    let q = squiggle_of(day); let turn = day_dice(day, 4, 1) * 1.5707963 + (day_dice(day, 21, 2) - 10) * 0.012; let flip = if day_dice(day, 2, 3) == 0 { 1.0 } else { -1.0 };
    let size = 0.5 + day_dice(day, 10, 4) * 0.012; let cx = 0.5 + (day_dice(day, 21, 5) - 10) * 0.007; let cy = 0.48 + (day_dice(day, 21, 6) - 10) * 0.006;
    let all = [];
    for p in q.line { let x = p[0] * flip * size; let y = p[1] * size; all.push([cx + x * cos(turn) - y * sin(turn), cy + x * sin(turn) + y * cos(turn)]); }
    stroke("line", 11, 4, all)
}
fn ideas_of(day) { squiggle_of(day).ideas }
fn whole(one) { squiggle_line(one.day) + if one.lines == "" { "" } else { " " + one.lines } }
fn when(day) { let d = date_of(day); if day == today() { "Today" } else if day == today() - 1 { "Yesterday" } else { d.name } }

/* ---- What the shared paper and album ask ---- */

fn sketch_sizes() { [1, 3, 7] }
fn sketch_room() { #{ letters: 5500, things: 5200 } }
fn gallery_label(one) { "from " + when(one.day).to_lower() }
fn gallery_show(one, x, y, size) { draw_framed(one, x, y, size, #{ most: 540 }); }

/* ---- Drawing on it ---- */

fn paper() { #{ x: 0.055, y: 0.225, size: 0.89 } }
fn on_paper(x, y) { let p = paper(); [(x - p.x) / p.size, (y - p.y) / p.size] }
fn on_press(x, y) {
    if this.talking() || this.screen != "paint" { return false; }
    let at = on_paper(x, y);
    if at[0] < -0.03 || at[0] > 1.03 || at[1] < -0.03 || at[1] > 1.03 { return false; }
    this.sketch_down(at); this.look = [at[0] * 2.0 - 1.0, 0.3 + at[1] * 0.7];
    true
}
fn on_move(x, y) {
    if this.screen != "paint" || this.art.line.len() == 0 { return false; }
    let at = on_paper(x, y); this.look = [limit(at[0] * 2.0 - 1.0, -1.0, 1.0), limit(0.3 + at[1] * 0.7, 0.3, 1.0)];
    this.sketch_move(at)
}
fn on_release(x, y) { if this.art.line.len() > 0 { this.sketch_up(); this.full_words(); } "keep" }
fn full_words() { if this.art.full { this.art.full = false; this.say_so("This paper is full. Press Done!"); } }

// Another day's squiggle, on a clean paper. What was drawn on this one comes along nowhere, so it asks for Done or Clean first
fn go_to(day) {
    let day = limit(day, today() - 6, today());
    if day == this.day_now() { return; }
    if this.art.lines.len() > 0 && !this.is_kept() { this.say_so("Press Done or Clean first"); sound("no"); return; }
    this.day = if day == today() { -1 } else { day };
    this.sketch_set([]); this.idea = 0; this.idea_time = 0.0; this.kept = -1; sound("tap");
}
fn now_one() { #{ day: this.day_now(), lines: this.art.all } }
fn is_kept() { this.is_kept_from(this.day_now()) }
fn finish() {
    this.sketch_dry();
    if this.sketch_empty() { this.say_so("Draw something on it first"); sound("no"); return; }
    let one = this.now_one();
    // (Done again only shows it again)
    for i in 0..this.pictures.len() { if this.pictures[i] == one { this.see(one, i); return; } }
    // (Whoever drew today's has drawn, even with an album that's full)
    if one.day == today() { this.keep_day(one.day, 2); }
    if !this.gallery_hang(one) { this.screen = "album"; return; }
    fireworks(["star", "mim", "pip"], 0.4);
    this.see(one, this.pictures.len() - 1);
}
fn see(one, i) { this.shown = one; this.seen = i; this.screen = "show"; this.play = 0.0; this.code = picture_code(one); }

/* ---- A picture as a link: its day, and its strokes ---- */

fn picture_code(one) { let l = link_letters(); sketch_link(l.sub_string(one.day / 4096 % 64, 1) + l.sub_string(one.day / 64 % 64, 1) + l.sub_string(one.day % 64, 1), one.lines.split(" ")) }
fn read_picture(code) {
    if code.len() < 11 { return (); }
    let day = 0; for i in 0..3 { let n = link_letters().index_of(code.sub_string(i, 1)); if n < 0 { return (); } day = day * 64 + n; }
    // (Nobody has drawn tomorrow's yet, but it may be tomorrow already where they are)
    if day > today() + 1 && today() > 0 { return (); }
    let lines = sketch_read(code, 3);
    if lines == () { () } else { #{ day: day, lines: sketch_join(lines) } }
}
fn link() { if this.screen == "show" { this.code } else { "" } }
fn open_link(code) {
    let one = read_picture(code);
    if one == () { return false; }
    this.talk = []; this.see(one, -1); this.say_so("Somebody sent you this picture!");
    "keep"
}
fn today_over() { this.screen == "show" && this.seen >= 0 && this.shown.day == today() }
// The way to today's for the page. A drawing begun on another day's stays until it's finished
fn to_today() { this.talk = []; this.screen = "paint"; this.shown = (); this.code = ""; this.go_to(today()); "" }
fn share() { if this.screen == "show" { "I finished the squiggle of " + date_of(this.shown.day).name + " on Pocket Goo. What do you see in it?" } else { "" } }

/* ---- Time and buttons ---- */

fn on_frame(seconds) {
    if demo() { this.demo_frame(seconds); }
    if this.talk_frame(seconds) { return true; }
    this.time += seconds; this.note_frame(seconds); this.mind_day();
    this.idea_time = max(this.idea_time - seconds, 0.0);
    if !this.told.contains("start") && this.time > 0.8 { this.tell("start"); }
    if this.screen == "show" { if this.play < 1.0 { this.play = min(this.play + seconds / 3.0, 1.0); if this.play >= 1.0 { sound("ooh"); } } else { this.play = min(this.play + seconds, 20.0); } }
    else if this.screen == "paint" { this.sketch_frame(seconds); }
    true
}
// A new day brings its own squiggle, but what's on the paper stays with the day it was begun on (`kept`)
fn mind_day() {
    if this.day >= 0 || this.kept == today() { return; }
    if this.kept >= 0 && this.art.lines.len() > 0 { if this.is_kept_from(this.kept) { this.sketch_set([]); } else { this.day = this.kept; return; } }
    this.kept = today(); this.idea = 0;
}
fn is_kept_from(day) { this.pictures.contains(#{ day: day, lines: this.art.all }) }

fn spot(id, x, y, w, h, label) { #{ id: id, x: x, y: y, w: w, h: h, label: label } }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.screen == "album" {
        let all = [spot("back", 0.03, 0.03, 0.13, 0.095, "Back to drawing")];
        for s in this.gallery_spots() { all.push(s); }
        return all;
    }
    if this.screen == "show" {
        let all = [spot("album", 0.03, 1.46, 0.3, 0.09, if this.seen < 0 { "Close it" } else { "Your album" }), spot("again", 0.35, 1.46, 0.3, 0.09, "Watch it again")];
        all.push(if this.seen < 0 { spot("mine", 0.67, 1.46, 0.3, 0.09, "Draw your own from the same squiggle") } else { spot("down", 0.67, 1.46, 0.3, 0.09, "Take it down") });
        if this.seen >= 0 { all.push(spot("on", 0.72, 0.03, 0.25, 0.09, "Draw on")); } else { all.push(spot("hang", 0.72, 0.03, 0.25, 0.09, "Hang it in your album")); }
        return all;
    }
    let all = [spot("album", 0.02, 0.02, 0.2, 0.085, "Your album"), spot("undo", 0.235, 0.02, 0.17, 0.085, "Undo"), spot("clean", 0.42, 0.02, 0.17, 0.085, "Clean paper"), spot("idea", 0.605, 0.02, 0.13, 0.085, "Whisper an idea"), spot("done", 0.75, 0.02, 0.23, 0.085, "Done")];
    if this.day_now() > today() - 6 { all.push(spot("earlier", 0.2, 0.12, 0.1, 0.085, "The squiggle of the day before")); }
    if this.day_now() < today() { all.push(spot("later", 0.7, 0.12, 0.1, 0.085, "The squiggle of the next day")); }
    for s in sketch_spots(1.14) { all.push(s); }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.screen == "paint" && this.sketch_spot(id) { return "keep"; }
    if this.gallery_spot(id) { return "keep"; }
    switch id {
        "album" => { this.sketch_dry(); this.screen = if this.screen == "show" && this.seen < 0 { "paint" } else { "album" }; this.shown = (); this.code = ""; }
        "back" => { this.screen = "paint"; }
        "undo" => { return if this.sketch_undo() { "keep" } else { false }; }
        "clean" => { return if this.sketch_clean() { "keep" } else { false }; }
        "idea" => { let all = ideas_of(this.day_now()); this.idea = this.idea % all.len() + 1; this.idea_time = 6.0; sound("idea"); return "keep"; }
        "done" => { this.finish(); return "keep"; }
        "earlier" => { this.go_to(this.day_now() - 1); return "keep"; }
        "later" => { this.go_to(this.day_now() + 1); return "keep"; }
        "again" => { this.play = 0.0; }
        "hang" => { if this.gallery_hang(this.shown) { this.seen = this.pictures.len() - 1; } return "keep"; }
        "down" => { this.gallery_down(this.seen); this.screen = "album"; this.shown = (); this.code = ""; return "keep"; }
        "on" | "mine" => {
            let one = this.shown;
            if this.art.lines.len() > 0 && !this.is_kept() { this.screen = "paint"; this.shown = (); this.code = ""; this.say_so("Finish this one first"); sound("no"); return "keep"; }
            this.sketch_set(if id == "on" { one.lines.split(" ") } else { [] });
            this.day = if one.day == today() { -1 } else { one.day }; this.idea = 0; this.screen = "paint"; this.shown = (); this.code = "";
        }
        _ => { return false; }
    }
    sound("tap");
    "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.screen == "paint" {
        if this.sketch_key(key) { this.full_words(); return true; }
        if key == "i" { this.on_spot("idea"); return true; }
        if key == "f" { this.finish(); return true; }
    } else if key == "Escape" { this.on_spot(if this.screen == "show" { "album" } else { "back" }); return true; }
    false
}
fn finished() { false }
fn status() { "" }

/* ---- Drawing ---- */

fn draw_framed(one, x, y, size, how) {
    let rim = size * 0.03;
    rect(x - rim, y - rim + size * 0.012, size + rim * 2.0, size + rim * 2.0, size * 0.045, "#0a2c3470");
    rect(x - rim, y - rim, size + rim * 2.0, size + rim * 2.0, size * 0.045, mix("star", "#ffffff", 0.35));
    plain_rect(x, y, size, size, "#fffdfa");
    drawing(whole(one), x, y, size, content("inks"), "#fffdfa", how);
}
fn guess(day, who) { let ideas = ideas_of(day); ideas[(day_dice(day, ideas.len(), 7) + who * 2) % ideas.len()] }
fn names() { ["mim", "ost", "pip"] }

fn draw_paint() {
    let p = paper(); let day = this.day_now();
    // Mim and Pip look over the top of the paper
    let busy = this.art.line.len() > 0;
    for i in 0..2 { goo(#{ name: "over" + i, x: if i == 0 { 0.045 } else { 0.825 }, y: 0.112 + wave(1.4, i * 2.0) * 0.004, size: 0.13, color: if i == 0 { "mim" } else { "pip" }, mood: if busy { "surprised" } else { "happy" }, look_x: this.look[0], look_y: this.look[1] }); }
    rect(p.x - 0.022, p.y - 0.01, p.size + 0.044, p.size + 0.034, 0.04, "#0a2c3470"); rect(p.x - 0.022, p.y - 0.022, p.size + 0.044, p.size + 0.044, 0.04, mix("star", "#ffffff", 0.35));
    plain_rect(p.x, p.y, p.size, p.size, "#fffdfa");
    let mine = this.sketch_all();
    drawing(squiggle_line(day) + if mine == "" { "" } else { " " + mine }, p.x, p.y, p.size, content("inks"), "#fffdfa", #{ most: 6400 });
    this.draw_sketch_pen(p.x, p.y, p.size);
    if this.sketch_empty() && !busy { text("What could this be?", 0.5, p.y + p.size - 0.06, 0.05, fade("ink", 0.55)); }
    draw_button(spot("", 0.02, 0.02, 0.2, 0.085, ""), "Album", "calm", true);
    draw_button(spot("", 0.235, 0.02, 0.17, 0.085, ""), "Undo", "calm", this.art.back.len() > 0);
    draw_button(spot("", 0.42, 0.02, 0.17, 0.085, ""), "Clean", "calm", this.art.lines.len() > 0);
    draw_button(spot("", 0.605, 0.02, 0.13, 0.085, ""), "", "calm", true);
    let g = 0.052 + changed("idea", this.idea) * 0.012; oval(0.67 - g / 2.0, 0.056 - g / 2.0, g, g, "star"); rect(0.657, 0.076, 0.026, 0.017, 0.006, "#d7dbe8");
    draw_button(spot("", 0.75, 0.02, 0.23, 0.085, ""), "Done", "go", this.art.lines.len() > 0);
    rect(0.2, 0.12, 0.6, 0.085, 0.042, "shade");
    text(when(day), 0.5, 0.164, fits(when(day), 0.36, 0.05), "light");
    if day > today() - 6 { sign("arrow", 0.225, 0.137, 0.052, 0.052, "star", 180); }
    if day < today() { sign("arrow", 0.723, 0.137, 0.052, 0.052, "star"); }
    if this.idea_time > 0.0 && this.idea > 0 { let words = "Maybe " + ideas_of(day)[this.idea - 1] + "?"; rect(0.13, p.y + 0.02, 0.74, 0.095, 0.045, "shade"); text(words, 0.5, p.y + 0.069, fits(words, 0.68, 0.052), "star"); }
    this.draw_sketch_tools(1.14);
    this.draw_note(1.06);
}
fn draw_album() {
    rect(0.03, 0.03, 0.13, 0.095, 0.045, "shade"); sign("arrow", 0.064, 0.047, 0.062, 0.062, "light", 180);
    text("Your album", 0.52, 0.08, 0.07, "light");
    this.draw_gallery();
    text(if this.pictures.len() == 0 { "Pictures you finish hang here" } else { "Streak: " + this.streak_words() + ". Best: " + this.diary.best }, 0.5, 1.525, 0.042, "light");
    this.draw_note(0.13);
}
fn draw_show() {
    let one = this.shown; let done = this.play >= 1.0; let after = max(this.play - 1.0, 0.0);
    text_left(when(one.day), 0.05, 0.078, fits(when(one.day), 0.6, 0.064), "light");
    draw_framed(one, 0.125, 0.155, 0.75, #{ part: min(this.play, 1.0), most: 6000 });
    draw_button(spot("", 0.72, 0.03, 0.25, 0.09, ""), if this.seen < 0 { "Hang it" } else { "Draw on" }, if this.seen < 0 { "good" } else { "calm" }, true);
    // The three of them guess, one after the other
    let who = (after / 3.4).to_int() % 3; let round = day_dice(one.day, 4, 8);
    for i in 0..3 {
        let says = done && i == who;
        goo(#{ name: "looks" + i, x: 0.04 + i * 0.125, y: 0.945 - if says { 0.02 + abs(wave(5.0, 0.0)) * 0.012 } else { 0.0 }, size: 0.125, color: names()[i], mood: if says { "joy" } else if done { "happy" } else { "surprised" }, look_x: 0.3, look_y: -1.0 });
    }
    rect(0.43, 0.935, 0.54, 0.15, 0.045, "panel");
    let says = content("says")[(round * 3 + who) % 12];
    let words = if !done { "Ooh, what is it?" } else { says[1] };
    for i in 0..3 { words.replace("{" + ["a", "b", "c"][i] + "}", guess(one.day, i)); }
    words = words.sub_string(0, 1).to_upper() + words.sub_string(1);
    if done { text_left(says[0], 0.455, 0.963, 0.034, "go"); }
    text_box(words, 0.45, 0.975, 0.5, 0.105, 0.042, "ink");
    if this.seen >= 0 { this.draw_streak(1.115, "hero"); }
    else { rect(0.04, 1.13, 0.92, 0.24, 0.05, "shade"); text_box("What do you see in the same squiggle? Draw your own, and compare.", 0.09, 1.15, 0.82, 0.2, 0.055, "light"); }
    draw_button(spot("", 0.03, 1.46, 0.3, 0.09, ""), if this.seen < 0 { "Close" } else { "Album" }, "off", true);
    draw_button(spot("", 0.35, 1.46, 0.3, 0.09, ""), "Watch again", "calm", true);
    if this.seen < 0 { draw_button(spot("", 0.67, 1.46, 0.3, 0.09, ""), "Draw mine", "go", true); } else { draw_button(spot("", 0.67, 1.46, 0.3, 0.09, ""), "Take down", "off", true); }
    this.draw_note(0.9);
}
fn draw() {
    if this.screen == "album" { this.draw_album(); } else if this.screen == "show" { this.draw_show(); } else { this.draw_paint(); }
    this.draw_demo_plan(content("inks")[this.art.color]);
    this.draw_talk();
}

/* ---- A demo: it finishes squiggles of long ago, never the ones of today or tomorrow ---- */
fn demo_frame(seconds) {
    if this.auto != () && !this.demo_plays(seconds) { return; }
    let n = if this.auto == () { 0 } else { this.auto.n + 1 };
    if n % 6 == 0 { this.demo_open(n); this.told.push("start"); }
    let all = demo_pictures().filter(|one| one[0] != squiggle_of(today()).name && one[0] != squiggle_of(today() + 1).name);
    let one = all[n % all.len()];
    // (A day whose squiggle is this one, the right way up)
    let day = 9000 + n * 40; while squiggle_of(day).name != one[0] || day_dice(day, 4, 1) != 0 || day_dice(day, 2, 3) != 0 { day += 1; }
    this.sketch_set([]); this.day = day; this.idea = 0;
    let plan = [["wait", 1.2], ["spot", "idea"], ["wait", 1.2]];
    let was = ["", -1, -1];
    for s in one[1] {
        if s[0] != was[0] { plan.push(["spot", "brush_" + s[0]]); }
        if s[1] != was[1] { plan.push(["spot", "ink" + s[1]]); }
        if s[2] != was[2] { plan.push(["spot", "wide" + s[2]]); }
        was = s;
        plan.push(["line", on_squiggle(day, if s.len() > 4 { s[3] } else { demo_curve(s[3]) })]);
    }
    this.auto.n = n; this.auto.plan = plan + [["wait", 0.8], ["spot", "done"], ["wait", 12.5], ["spot", "album"], ["wait", 2.0], ["spot", "back"]];
}
// Points around a squiggle, turned and placed as it is on its day
fn on_squiggle(day, points) {
    let turn = (day_dice(day, 21, 2) - 10) * 0.012; let size = 0.5 + day_dice(day, 10, 4) * 0.012; let cx = 0.5 + (day_dice(day, 21, 5) - 10) * 0.007; let cy = 0.48 + (day_dice(day, 21, 6) - 10) * 0.006;
    points.map(|p| [cx + (p[0] * cos(turn) - p[1] * sin(turn)) * size, cy + (p[0] * sin(turn) + p[1] * cos(turn)) * size])
}
// What some squiggles turn into: their strokes as [brush, color, width, points], and a fifth for one with corners
fn demo_pictures() {
    let dot = |x, y| [[x, y], [x + 0.012, y + 0.004]];
    let sun = |x, y| [[x, y - 0.11], [x + 0.1, y - 0.04], [x + 0.08, y + 0.08], [x - 0.06, y + 0.09], [x - 0.11, y - 0.02], [x, y - 0.11]];
    [
        ["spiral", [["goo", 1, 2, [[-0.6, 0.47], [-0.4, 0.43], [-0.1, 0.42], [0.25, 0.43], [0.5, 0.36], [0.62, 0.12], [0.66, -0.02]]], ["goo", 1, 0, [[0.64, -0.05], [0.6, -0.22]]], ["goo", 1, 0, [[0.68, -0.04], [0.76, -0.2]]], ["beads", 11, 1, dot.call(0.6, -0.24)], ["beads", 11, 1, dot.call(0.77, -0.22)], ["beads", 2, 1, [[-0.22, -0.1], [-0.1, -0.24], [0.08, -0.26], [0.24, -0.14], [0.3, 0.04]]], ["goo", 3, 2, [[-0.76, 0.57], [-0.3, 0.55], [0.3, 0.57], [0.76, 0.55]]], ["beads", 6, 2, [[-0.6, 0.55], [-0.2, 0.53], [0.2, 0.55], [0.6, 0.54]]]]],
        ["zigzag", [["fill", 4, 1, [[-0.5, 0.17], [-0.3, -0.17], [-0.1, 0.18], [0.1, -0.17], [0.3, 0.18], [0.5, -0.17], [0.72, 0.2], [0.72, 0.5], [-0.72, 0.5], [-0.72, 0.4]], 1], ["fill", 2, 1, sun.call(-0.5, -0.42)], ["goo", 9, 1, [[-0.36, -0.03], [-0.3, 0.02], [-0.24, -0.04]]], ["goo", 9, 1, [[0.04, -0.03], [0.1, 0.02], [0.16, -0.04]]], ["goo", 3, 2, [[-0.75, 0.55], [-0.3, 0.46], [0.2, 0.54], [0.75, 0.46]]], ["fill", 6, 1, [[-0.1, 0.5], [-0.08, 0.3], [0.03, 0.24], [0.14, 0.3], [0.17, 0.5], [-0.1, 0.5]]], ["beads", 11, 1, dot.call(-0.02, 0.36)], ["beads", 11, 1, dot.call(0.08, 0.36)], ["goo", 10, 0, [[0.3, -0.45], [0.36, -0.5], [0.42, -0.45], [0.48, -0.5], [0.54, -0.45]]]]],
        ["cloud", [["beads", 9, 2, [[-0.34, 0.02], [-0.1, -0.16], [0.12, -0.04], [0.32, 0.0]]], ["goo", 10, 1, [[-0.42, 0.13], [-0.3, 0.27], [-0.1, 0.24], [0.1, 0.29], [0.3, 0.24], [0.44, 0.07]]], ["fill", 11, 1, [[0.36, -0.13], [0.52, -0.2], [0.66, -0.08], [0.63, 0.1], [0.46, 0.12], [0.36, -0.12]]], ["line", 11, 2, [[-0.22, 0.27], [-0.23, 0.46]]], ["line", 11, 2, [[0.18, 0.28], [0.2, 0.46]]], ["beads", 9, 1, dot.call(0.5, -0.05)], ["beads", 9, 1, dot.call(0.59, -0.04)], ["goo", 3, 2, [[-0.76, 0.55], [-0.2, 0.52], [0.3, 0.55], [0.76, 0.52]]], ["fill", 2, 1, sun.call(-0.58, -0.44)]]],
        ["bump", [["fill", 3, 1, [[-0.29, 0.17], [-0.23, 0.02], [-0.17, -0.1], [-0.09, -0.19], [0.0, -0.23], [0.09, -0.19], [0.17, -0.1], [0.23, 0.02], [0.29, 0.17], [-0.29, 0.18]]], ["goo", 7, 2, [[0.3, 0.17], [0.42, 0.12], [0.52, -0.02], [0.57, -0.06]]], ["beads", 11, 1, dot.call(0.57, -0.09)], ["goo", 7, 2, [[-0.18, 0.26], [-0.2, 0.36]]], ["goo", 7, 2, [[0.16, 0.26], [0.18, 0.36]]], ["beads", 2, 2, [[-0.1, -0.06], [0.0, -0.12], [0.1, -0.06]]], ["beads", 2, 2, [[-0.16, 0.09], [0.0, 0.05], [0.16, 0.09]]], ["goo", 4, 2, [[-0.76, 0.5], [-0.4, 0.44], [0.0, 0.5], [0.4, 0.44], [0.76, 0.5]]], ["fill", 2, 1, sun.call(0.5, -0.46)]]]
    ]
}

// On a phone held sideways: the paper, then the buttons and the brushes beside it
fn sideways() {
    if this.talking() || this.screen != "paint" { return (); }
    [[0.03, 0.11, 0.94, 1.02], [0.01, 0.01, 0.98, 0.1], [0.02, 1.135, 0.96, 0.29]]
}
