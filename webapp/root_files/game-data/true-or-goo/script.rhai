// True or Goo: a goo tells something, and you swipe its card right for true or left for goo.
// The first screen, the rounds, today's ten, and what's known are shared with Close Enough (`topic_...`). A fact in `content` is
// [true or false, what's said, why]. `q` is the one that's told now, `picked` what was answered, and `tug` how far the card is
// pulled to a side. What's written down when an answer is given is `marks`, true for a right one.

fn theme() { #{ button: "#d9537a", panel: "#fff9f2", good: "#23925a", shade: "#1f1642dc", off: "#7f76a8" } }
fn start(puzzle) {
    let game = #{ v: 1, tops: new_topics(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, time: 0.0, q: #{}, marks: [], phase: "ask", picked: false, shown: 0.0, tug: 0.0, grip: (), crowd: false };
    game.tell("start");
    game
}
fn topic_round() { 10 }
fn topic_ask(question) {
    let fact = question_of(question);
    if this.tops.at == 0 { this.marks = []; }
    this.q = #{ at: question, teller: topic_of(question)[0], good: fact[0], says: fact[1], why: fact[2] };
    this.phase = "ask"; this.shown = 0.0; this.tug = 0.0; this.grip = ();
    sound("deal");
}
fn right_ones() { let n = 0; for m in this.marks { if m { n += 1; } } n }
fn topic_done() {
    let n = this.right_ones();
    sound("won"); fireworks(["star", "hero", "splat"], 0.35);
    if this.topics_have() == topics_count() { this.tell("all"); }
    if n > 8 { 3 } else if n > 5 { 2 } else { 1 }
}

fn was_right() { this.picked == this.q.good }
fn answer(choice) {
    this.picked = choice; this.phase = "told"; this.shown = 0.0; this.grip = ();
    let ok = this.was_right();
    this.marks.push(ok);
    this.topic_learn(this.q.at, ok);
    if ok { sound("right"); sound("cheer"); burst(0.5, 0.62, "star", 22); } else { sound("splat"); shake(0.45); }
}

/* ---- Pressing ---- */

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.grip != () && fingers().len() == 0 { this.grip = (); }
    this.time += seconds;
    if this.talk_frame(seconds) { return true; }
    this.shown += seconds;
    if this.grip == () && this.tug != 0.0 { this.tug *= max(1.0 - seconds * 12.0, 0.0); if abs(this.tug) < 0.002 { this.tug = 0.0; } }
    true
}
// On a phone held sideways: the card, and beside it how it goes, whoever tells it (part 2, on the stage), their words, and the buttons
fn sideways() {
    if this.talking() || this.topics_home() || this.tops.screen == "end" { return (); }
    [[0.03, 0.575, 0.94, 0.675], [0.03, 0.025, 0.94, 0.12], [0.03, 9.0, 0.94, 0.62], [0.03, 0.483, 0.94, 0.085], [0.03, 1.262, 0.94, 0.215]]
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.topics_home() { return this.topic_spots(); }
    if this.tops.screen == "end" { return this.topic_end_spots(); }
    let all = [#{ id: "home", x: 0.03, y: 0.03, w: 0.11, h: 0.11, label: "The topics" }];
    if this.phase == "ask" {
        all.push(#{ id: "goo", x: 0.04, y: 1.29, w: 0.35, h: 0.165, label: "It's goo" });
        all.push(#{ id: "true", x: 0.61, y: 1.29, w: 0.35, h: 0.165, label: "It's true" });
    } else { all.push(#{ id: "next", x: 0.38, y: 1.29, w: 0.58, h: 0.165, label: if this.tops.at > 8 { "See how you did" } else { "Next" } }); }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.tops.screen == "play" {
        switch id {
            "goo" => { this.answer(false); return "keep"; }
            "true" => { this.answer(true); return "keep"; }
            "next" => { this.topic_on(); return "keep"; }
            _ => {}
        }
    }
    if this.topic_spot(id) { "keep" } else { false }
}
fn on_press(x, y) {
    if this.talking() || this.tops.screen != "play" { return false; }
    if this.phase == "ask" { this.grip = x; return true; }
    // (A card just answered isn't turned away unread by a second tap)
    if this.shown > 0.6 { this.topic_on(); return "keep"; }
    false
}
fn on_move(x, y) { if this.grip == () { return false; } this.tug = limit((x - this.grip) / 0.3, -1.4, 1.4); true }
fn on_release(x, y) {
    if this.grip == () { return false; }
    this.grip = ();
    if abs(this.tug) > 0.72 { this.answer(this.tug > 0.0); return "keep"; }
    true
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() || this.topics_home() { return false; }
    if key == "Escape" { return this.on_spot("home"); }
    if this.tops.screen != "play" { return false; }
    if this.phase == "ask" { return switch key { "ArrowLeft" => this.on_spot("goo"), "ArrowRight" => this.on_spot("true"), _ => false }; }
    if key == "Enter" || key == " " { this.on_spot("next") } else { false }
}
fn status() { if this.tops.screen != "play" || this.talking() { "" } else if this.phase == "ask" { if demo() { "True or goo? " + this.q.says } else { this.q.says + " True or goo?" } } else { (if this.was_right() { "Right! " } else { "No. " }) + (if this.q.good { "It's true. " } else { "It's goo. " }) + this.q.why } }
fn finished() { false }
fn share() {
    if this.tops.screen != "end" || this.tops.topic != -2 { return ""; }
    let row = ""; for m in this.marks { row += if m { "🟢" } else { "🟣" }; }
    "Today's True or Goo: " + this.right_ones() + " of 10\n" + row
}

/* ---- A demo ---- */
// It reads a fact and swipes its card, and is fooled once a round, to show the splat
fn watch_key() { this.topic_key() }
fn next_press() {
    if this.talking() { return (); }
    let next = this.topic_demo(); if next != () { return next; }
    let now = "" + this.tops.at + this.phase;
    if this.seen != now {
        this.seen = now;
        let words = if this.phase == "ask" { this.q.says } else { this.q.why };
        return ["wait", 0.8 + words.len() * 0.035];
    }
    if this.phase == "told" { return ["spot", "next"]; }
    let yes = if this.tops.at == 4 { !this.q.good } else { this.q.good };
    // (Mostly by swiping, and now and then by the buttons)
    if this.tops.at % 4 == 2 { return ["spot", if yes { "true" } else { "goo" }]; }
    ["pull", 0.5, 0.9, if yes { 0.84 } else { 0.16 }, 0.9]
}

/* ---- Drawing ---- */

// Words in lines of so many letters at most
fn in_lines(words, most) { let all = []; let line = ""; for w in words.split(" ") { if line != "" && line.len() + w.len() + 1 > most { all.push(line); line = w; } else { line += if line == "" { w } else { " " + w }; } } all.push(line); all }

fn draw() {
    let home = this.topics_home();
    let key = if home || this.q.teller == () { "science" } else { this.q.teller };
    let color = topic_look(key);
    this.draw_stage(key, color);
    if home { rect(-1.6, -0.5, 4.2, 2.6, 0.0, "#1f164277"); }
    if home {
        this.draw_topics_title("True or Goo", "#35c4c0", "wizard_hat");
        this.draw_topics("Today's ten", "Done for today", "hero");
        this.draw_talk(); return;
    }
    if this.tops.screen == "end" {
        let n = this.right_ones(); let missed = 10 - n;
        this.draw_day_card(#{ title: n + " of 10", good: true, stars: if n > 8 { 3 } else if n > 5 { 2 } else { 1 }, goo: "hero", mood: if n > 5 { "joy" } else { "happy" }, says: if demo() { "Sorting truth from goo" } else if missed == 0 { "Nobody fools you!" } else if missed == 1 { "The one you missed will come back" } else { "The " + missed + " you missed will come back" } }, this.topic_end_buttons(), this.tops.topic == -2);
        this.draw_talk(); return;
    }
    this.draw_marks();
    this.draw_card_now(color);
    this.draw_below();
}

// A little theater, and whoever tells the story
fn draw_stage(key, color) {
    let over = this.tops.screen == "end";
    let up = glide("up", if !over { 0.0 } else if this.tops.topic == -2 { 1.75 } else { 1.0 });
    // (The stage is larger, and in its own part, when they're side by side)
    let part = shown_part(2);
    if part == () { camera(0, 1.7, 9.0, 0, -1.05 - up * 1.75, 0, 45); }
    else { let x = (0.5 - part[0] - part[2] / 2.0) * 5.1; let y = (part[1] + part[3] / 2.0 - 0.21) * 4.0; camera(x, 1.7 + y, 9.0, x, y - 1.05, 0, 33); }
    sky(mix(color, "#1a1240", 0.72), mix(color, "#2a1c5c", 0.4)); sunlight(-0.35, 0.8, 0.6, 0.95);
    if model("theater") {
        solid_block(#{ y: -0.4, z: 0, w: 22, h: 0.8, d: 9, color: "#6d5bb8", look: "stone" });
        solid_block(#{ y: -6.8, z: 0, w: 22, h: 12, d: 8.9, color: "#3a2c78" });
        solid_block(#{ y: 0.02, z: 4.45, w: 22, h: 0.16, d: 0.2, round: 0.08, color: "#ffd34d" });
        for i in 0..11 { let x = (i - 5) * 0.62; solid_ball(#{ x: x, y: 0.12, z: 4.4, size: 0.2, color: "#fff0b0", look: "glow" }); }
        for side in [-1, 1] {
            for i in 0..6 { solid_can(#{ x: side * (1.9 + i * 0.36), y: 2.4, z: -1.2 - (i % 2) * 0.2, w: 0.5, h: 5.4, color: if i % 2 == 0 { "#c23a6a" } else { "#a82c5c" } }); }
            solid_block(#{ x: side * 2.7, y: 1.5, z: -0.98, w: 2.0, h: 0.16, d: 0.24, round: 0.08, color: "#ffd34d" });
        }
        for i in 0..14 { solid_ball(#{ x: (i - 6.5) * 0.52, y: 4.1 - (i % 2) * 0.12, z: -0.9, w: 0.62, h: 0.8, d: 0.4, color: if i % 2 == 0 { "#c23a6a" } else { "#a82c5c" } }); }
        end_model();
    }
    solid_model("theater", #{});
    solid_block(#{ y: 2.4, z: -2.6, w: 10, h: 6, d: 0.2, color: mix(color, "#ffffff", 0.18) });
    for i in 0..9 { let a = i * 0.7; solid_star(#{ x: (luck(i) - 0.5) * 4.0, y: 1.2 + luck(i + 5) * 2.6, z: -2.4, w: 0.28, h: 0.28, d: 0.08, roll: 12 * wave(0.7, a), color: "#fff0b0" }); }
    if !this.topics_home() { this.draw_audience(over); }
    if over {
        // (Some of them take a bow)
        let i = 0;
        for who in ["animals", "science", "past", "home"] {
            let look = topic_look(who); let x = (i - 1.5) * 0.98;
            solid_goo(#{ name: "bow" + who, x: x, y: max(wave(5.0, i * 1.3), 0.0) * 0.2, z: 0.6, w: 0.92, h: 0.9, turn: x * -8, color: look, wears: content("tellers")[who].wears, mood: "joy" });
            i += 1;
        }
        return;
    }
    if this.topics_home() { return; }
    let teller = content("tellers")[key];
    let told = this.phase == "told"; let ok = told && this.was_right();
    let hop = if told && !ok { abs(sin(this.shown * 9.0)) * 0.22 * max(1.6 - this.shown, 0.0) } else { 0.0 };
    let mood = if !told { if (this.time % 5.0) < 0.8 { "joy" } else { "happy" } } else if !ok { "joy" } else if this.q.good { "happy" } else { "surprised" };
    solid_goo(#{ name: "teller" + key, y: 1.0 + hop, z: 0.4, w: 1.75, h: 1.7, turn: 9 * wave(0.6, 0.0), color: color, wears: teller.wears, mood: mood });
    solid_can(#{ y: 0.5, z: 0.4, w: 2.4, h: 1.0, round: 0.1, color: "#ffd34d" });
}
// Those who watch from both sides of the stage, still while there's something to read
fn draw_audience(over) {
    let places = []; let first = if over { 2.5 } else { 1.62 };
    for s in [-1, 1] { for i in 0..7 { places.push([s * (first + i * 0.6), 0.0, 0.15 - (i % 2) * 0.55, s * -28.0]); } }
    let told = this.phase == "told" && this.shown < 2.6;
    draw_fans(places, #{ size: 0.72, flags: false, glad: if over || told && this.was_right() { 1.0 } else { 0.0 }, sad: !over && told && !this.was_right(), key: if over { 2 } else { 1 } });
}
fn topic_look(key) { for t in content("topics") { if t[0] == key { return t[2]; } } "hero" }

fn draw_marks() {
    draw_topics_button();
    rect(0.16, 0.045, 0.81, 0.08, 0.04, paint("shade"));
    for i in 0..10 {
        let x = 0.2 + i * 0.081;
        if i < this.marks.len() { let g = 0.054 * grow("mark" + i + this.marks[i]); plain_oval(x - g / 2.0, 0.085 - g / 2.0, g, g, if this.marks[i] { "right" } else { "splat" }); sign(if this.marks[i] { "check" } else { "drop" }, x - g * 0.32, 0.085 - g * 0.32, g * 0.64, g * 0.64, "light"); }
        else { plain_oval(x - 0.015, 0.07, 0.03, 0.03, if i == this.tops.at { "star" } else { fade("light", 0.3) }); }
    }
}

// The card, tilted as it's pulled, with what it would say on that side. Once answered it turns over to why
fn draw_card_now(color) {
    let told = this.phase == "told";
    let turned = if told { limit(this.shown / 0.36, 0.0, 1.0) } else { 0.0 };
    let wide = if told { max(abs(cos(turned * 3.14159)), 0.03) } else { 1.0 };
    let back = told && turned > 0.5;
    let pull = this.tug; let tilt = pull * 9.0;
    let pop = 0.86 + 0.14 * grow("card" + this.tops.topic + "-" + this.tops.at + "-" + this.tops.day);
    let cx = 0.5 + pull * 0.2; let cy = 0.915 + abs(pull) * 0.02 - 0.0;
    let w = 0.86 * wide * pop; let h = 0.62 * pop;
    let ok = told && this.was_right();
    lift(0.02);
    let edge = if back { if ok { "right" } else { "splat" } } else if pull > 0.1 { mix(color, "true", min(pull, 1.0)) } else if pull < -0.1 { mix(color, "goo", min(0.0 - pull, 1.0)) } else { color };
    rect(cx - w / 2.0, cy - h / 2.0, w, h, 0.06 * wide, edge, tilt);
    rect(cx - w / 2.0 + 0.016 * wide, cy - h / 2.0 + 0.016, w - 0.032 * wide, h - 0.032, 0.048 * wide, "paper", tilt);
    lift(0);
    let a = tilt * 3.14159 / 180.0;
    if !back {
        if wide < 0.5 { return; }
        let words = this.q.says; let n = words.len();
        let size = (if n < 32 { 0.092 } else if n < 55 { 0.08 } else { 0.07 }) * pop;
        let lines = in_lines(words, (1.36 / size).to_int());
        for i in 0..lines.len() {
            let y = (i - (lines.len() - 1) / 2.0) * size * 1.24;
            text(lines[i], cx - sin(a) * y, cy + cos(a) * y, min(size, fits(lines[i], 0.78, size)), "ink", tilt);
        }
        // What letting go here would say
        let much = limit((abs(pull) - 0.25) * 2.2, 0.0, 1.0);
        if much > 0.0 { let yes = pull > 0.0; let g = 0.05 * much; let x = cx + (if yes { -0.25 } else { 0.25 }); rect(x - 0.15, 0.6, 0.3, 0.115, 0.05, fade(if yes { "true" } else { "goo" }, much), if yes { -10 } else { 10 }); text(if yes { "True" } else { "Goo" }, x, 0.66, 0.075, fade("light", much), if yes { -10 } else { 10 }); }
        return;
    }
    if wide < 0.7 { return; }
    // Goo runs down over a story that wasn't true
    if !this.q.good {
        let run = min((this.shown - 0.18) * 2.4, 1.0);
        for i in 0..7 { let x = 0.13 + i * 0.123; let long = (0.03 + luck(i + 2) * 0.075) * run; tube([[x, 0.635], [x, 0.65 + long]], 0.055, "splat"); }
        pool(0.075, 0.6, 0.85, 0.075, 0.036, "splat");
    } else { rect(0.075, 0.606, 0.85, 0.075, 0.036, "true"); }
    let g = 0.6 + 0.4 * grow("verdict" + this.tops.at + "-" + this.marks.len());
    rect(0.5 - 0.2 * g, 0.665 - 0.062 * g, 0.4 * g, 0.124 * g, 0.055 * g, if this.q.good { "true" } else { "goo" }, -4);
    sign(if this.q.good { "check" } else { "drop" }, 0.5 - 0.16 * g, 0.665 - 0.03 * g, 0.068 * g, 0.068 * g, "light", -4);
    text(if this.q.good { "True!" } else { "Goo!" }, 0.5 + 0.045 * g, 0.669, 0.086 * g, "light", -4);
    text_box(this.q.says, 0.12, 0.765, 0.76, 0.14, 0.048, fade("ink", 0.62));
    plain_rect(0.3, 0.925, 0.4, 0.005, 0.002, fade("ink", 0.15));
    text_box(this.q.why, 0.115, 0.945, 0.77, 0.235, 0.064, "ink");
}

// You, between the two answers, and the splat when one was wrong
fn draw_below() {
    let told = this.phase == "told"; let ok = told && this.was_right();
    let x = if told { 0.1 } else { 0.41 };
    x = glide("hero x", x);
    goo(#{ name: "me", x: x, y: 1.285, size: 0.18, color: "hero", mood: if ok { "joy" } else if told { if this.shown < 1.4 { "dizzy" } else { "happy" } } else { "happy" }, look_x: if told { 0.6 } else { this.tug }, look_y: if told { 0.0 } else { -0.7 } });
    if told && !ok {
        let s = min(this.shown * 7.0, 1.0); let c = fade("splat", 0.94);
        for i in 0..3 { let px = x + 0.045 + i * 0.045; tube([[px, 1.31], [px, 1.325 + (0.02 + luck(i) * 0.04) * min(this.shown + 0.3, 1.6)]], 0.03 * s, c); }
        pool(x + 0.09 - 0.085 * s, 1.31 - 0.032 * s, 0.17 * s, 0.062 * s, 0.031 * s, c);
        for i in 0..5 { let d = (0.02 + luck(i + 4) * 0.02) * s; sign("drop", x + 0.09 + (i - 2) * 0.05 * s - d / 2.0, 1.262 - sin(i * 0.78) * 0.03 * s, d, d * 1.2, c); }
    }
    for s in this.spots() {
        if s.id == "goo" { rect(s.x, s.y, s.w, s.h, 0.06, "goo"); sign("drop", s.x + 0.035, s.y + 0.045, 0.07, 0.078, "light"); text("Goo", s.x + 0.215, s.y + 0.086, 0.076, "light"); }
        if s.id == "true" { rect(s.x, s.y, s.w, s.h, 0.06, "true"); sign("check", s.x + 0.03, s.y + 0.045, 0.075, 0.075, "light"); text("True", s.x + 0.22, s.y + 0.086, 0.076, "light"); }
        if s.id == "next" { draw_button(s, if this.tops.at > 8 { "How did I do?" } else { "Next" }); }
    }
    // What the one who told it says to that
    let teller = content("tellers")[this.q.teller];
    let line = if told { teller.lines[if this.q.good { if ok { 2 } else { 3 } } else if ok { 0 } else { 1 }] } else { teller.who };
    let pop = if told { grow("line" + this.tops.at + "-" + this.marks.len()) } else { 1.0 };
    let size = 0.046 * pop; let w = line.len() * size * 0.56 + 0.07;
    rect(0.5 - w / 2.0, 0.522 - 0.036 * pop, w, 0.072 * pop, 0.036 * pop, if told { "paper" } else { paint("shade") });
    text(line, 0.5, 0.525, size, if told { "ink" } else { "light" });
}
