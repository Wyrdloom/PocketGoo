/* ---- Questions by topic: a first screen with today's round, the topics, and how many of each somebody knows ---- */
// The game's content has `topics`, each [key, name, color, something to wear], and a list of questions under each key.
// The state has `tops: new_topics()` and `diary: new_diary()`. The game writes topic_round(), how many questions a round
// has, topic_ask(question), which shows one, and topic_done(), how many stars the round won, 1 to 3.
// `tops.screen` is home, play, or end. A question is [topic, place in its list]. `known` has a letter for each question of a
// topic: 0 for one that never came, 1 for one that's known, and 2 for one to ask again.

fn new_topics() { #{ screen: "home", topic: -1, list: [], at: 0, day: 0, known: #{} } }
fn topics_home() { this.tops.screen == "home" }
fn topic_of(question) { content("topics")[question[0]] }
fn question_of(question) { content(topic_of(question)[0])[question[1]] }
fn topic_note(question) { let known = this.tops.known[topic_of(question)[0]] ?? ""; if question[1] < known.len() { known.sub_string(question[1], 1) } else { "0" } }
fn topic_learn(question, knows) {
    let key = topic_of(question)[0]; let i = question[1];
    let known = this.tops.known[key] ?? "";
    while known.len() <= i { known += "0"; }
    this.tops.known[key] = known.sub_string(0, i) + (if knows { "1" } else { "2" }) + known.sub_string(i + 1);
}
// How many of a topic are known, and of all of them
fn topic_have(key) { let known = this.tops.known[key] ?? ""; let n = 0; for i in 0..known.len() { if known.sub_string(i, 1) == "1" { n += 1; } } min(n, content(key).len()) }
fn topics_have() { let n = 0; for t in content("topics") { n += this.topic_have(t[0]); } n }
fn topics_count() { let n = 0; for t in content("topics") { n += content(t[0]).len(); } n }

// A round of one topic, or of all with -1: up to three that were missed, then those that never came, then the others
fn topic_pick(topic) {
    let missed = []; let fresh = []; let rest = []; let topics = content("topics");
    // (A demo never gives away today's round, or the player's)
    let held = if demo() { topic_daily(today()).map(|q| "" + q) + demo_held() } else { [] };
    for t in 0..topics.len() {
        if topic >= 0 && t != topic { continue; }
        for i in 0..content(topics[t][0]).len() { let q = [t, i]; if held.contains("" + q) { continue; } switch this.topic_note(q) { "2" => missed.push(q), "0" => fresh.push(q), _ => rest.push(q) } }
    }
    let n = topic_round();
    missed = shuffled(missed);
    let some = min(missed.len(), min(3, n));
    shuffled((missed.extract(0, some) + shuffled(fresh) + missed.extract(some) + shuffled(rest)).extract(0, n))
}
// The round of a day, the same for everybody. Every question comes once before any comes twice
fn topic_daily(day) {
    let topics = content("topics"); let all = topics_count(); let n = topic_round(); let list = [];
    // (A step with nothing in common with how many there are visits them all)
    let step = all * 2 / 5 + 1;
    loop { let a = all; let b = step; while b > 0 { let c = a % b; a = b; b = c; } if a == 1 { break; } step += 1; }
    for i in 0..n {
        let at = ((day * n + i) * step) % all; let t = 0;
        while at >= content(topics[t][0]).len() { at -= content(topics[t][0]).len(); t += 1; }
        list.push([t, at]);
    }
    list
}
// Begins a round: a topic's place, -1 for all of them, or -2 for today's
fn topic_play(topic) {
    this.tops.topic = topic; this.tops.at = 0; this.tops.screen = "play";
    if topic == -2 { this.tops.day = today(); }
    this.tops.list = if topic == -2 { topic_daily(this.tops.day) } else { this.topic_pick(topic) };
    this.topic_ask(this.tops.list[0]);
}
fn topic_on() {
    this.tops.at += 1;
    if this.tops.at < this.tops.list.len() { this.topic_ask(this.tops.list[this.tops.at]); return; }
    this.tops.screen = "end";
    let stars = this.topic_done();
    if this.tops.topic == -2 { this.keep_day(this.tops.day, if stars > 1 { 2 } else { 1 }); }
}
fn topic_name() { switch this.tops.topic { -2 => "Today", -1 => "A bit of everything", _ => content("topics")[this.tops.topic][1] } }

// The buttons of the first screen and of a round's end, and what they do: false for an id that's none of them
fn topic_spots() {
    let all = [#{ id: "today", x: 0.04, y: 0.215, w: 0.92, h: 0.145, label: "Play today's round, the same for everybody" }];
    let topics = content("topics");
    for i in 0..=topics.len() {
        let one = #{ id: "topic" + i, x: 0.04 + (i % 2) * 0.467, y: 0.723 + (i / 2) * 0.19, w: 0.453, h: 0.178 };
        one.label = if i < topics.len() { topics[i][1] + ", " + this.topic_have(topics[i][0]) + " of " + content(topics[i][0]).len() + " known" } else { "A bit of everything" };
        all.push(one);
    }
    all
}
fn topic_end_buttons() { if this.tops.topic == -2 { [["home", "Topics"], ["more", "More"]] } else { [["more", "Another"], ["home", "Topics"]] } }
fn topic_end_spots() { day_card_spots(this.topic_end_buttons(), this.tops.topic == -2) }
fn topic_spot(id) {
    switch id {
        "today" => this.topic_play(-2),
        "home" => { this.tops.screen = "home"; }
        "more" => this.topic_play(max(this.tops.topic, -1)),
        _ => {
            if !id.starts_with("topic") { return false; }
            let i = parse_int(id.sub_string(5));
            this.topic_play(if i < content("topics").len() { i } else { -1 });
        }
    }
    sound("tap");
    true
}
// For the game's watch_key(): sets aside the round the player has open, which a demo's first call sees. Every new game
// passes, since no two give the same
fn topic_key() {
    if this.tops.screen == "play" { demo_hold(this.tops.list.map(|q| "" + q)); }
    "" + random(1000000000)
}
// For the game's next_press(), outside a round: looks over the topics and picks one, and lets a round's end be seen
fn topic_demo() {
    if this.tops.screen == "play" { return (); }
    if this.seen != this.tops.screen { this.seen = this.tops.screen; return ["wait", if this.seen == "home" { 1.5 } else { 4.5 }]; }
    if this.seen == "end" { return "next"; }
    ["spot", "topic" + random(content("topics").len() + 1)]
}
// The game's name at the top of the first screen, with a goo of a color in a hat, and how many questions are known
fn draw_topics_title(name, color, hat) {
    rect(0.04, 0.035, 0.92, 0.16, 0.055, paint("shade"));
    goo(#{ name: "topics host", x: 0.065, y: 0.048, size: 0.14, color: color, mood: "happy" });
    worn_picture(hat, 0.09, 0.004, 0.09, "");
    text(name, 0.58, 0.09, fits(name, 0.68, 0.084), paint("light"));
    text(if demo() { "" + topics_count() + " questions" } else { "You know " + this.topics_have() + " of " + topics_count() }, 0.58, 0.159, 0.04, paint("star"));
}
// The button back to the topics, for a spot at 0.03, 0.03, 0.11 wide
fn draw_topics_button() { rect(0.03, 0.03, 0.11, 0.11, 0.032, paint("button")); sign("arrow", 0.052, 0.052, 0.066, 0.066, paint("light"), 180); }
// The first screen under that, which has the view to 0.2 down. `ready` and `done` are what the button for today says
fn draw_topics(ready, done, color) {
    let topics = content("topics");
    this.draw_streak(0.378, color);
    for s in this.topic_spots() {
        if s.id == "today" { let did = this.day_went(today()) > 0; draw_today(s, if did { done } else { ready }, did); continue; }
        let i = parse_int(s.id.sub_string(5));
        let name = if i < topics.len() { topics[i][1] } else { "Everything" };
        rect(s.x, s.y, s.w, s.h, 0.042, paint("shade"));
        let have = if i < topics.len() { this.topic_have(topics[i][0]) } else { this.topics_have() };
        let of = if i < topics.len() { content(topics[i][0]).len() } else { topics_count() };
        let look = if i < topics.len() { topics[i][2] } else { color };
        goo(#{ name: "topic" + i, x: s.x + 0.014, y: s.y + 0.04, size: 0.125, color: look, mood: if have == of { "joy" } else { "happy" } });
        let wears = if have == of { "crown" } else if i < topics.len() { topics[i][3] } else { "party_hat" };
        worn_picture(wears, s.x + 0.037, s.y + 0.004, 0.08, "");
        text(name, s.x + 0.295, s.y + 0.057, fits(name, 0.29, 0.046), paint("light"));
        rect(s.x + 0.155, s.y + 0.097, 0.28, 0.022, 0.011, "#00000055");
        if have > 0 { rect(s.x + 0.155, s.y + 0.097, max(0.28 * have / of, 0.022), 0.022, 0.011, look); }
        text("" + have + " of " + of, s.x + 0.295, s.y + 0.146, 0.033, paint("light"));
    }
}
