// Echo: watch four goos sing, then sing it back. The song gets one longer each round, and some rounds have a twist.
// `pattern` is the singers in order, and `at` how far along it's being shown or repeated. `seat` is where each singer
// stands, `hearts` the slips still to spare, and `twist` what's different this round.

fn start(puzzle) {
    #{ pattern: if demo() { [random(4), random(4), random(4)] } else { [random(4)] }, at: 0, showing: true, wait: 0.9, lit: -1, light: 0.0, over: false, seat: [0, 1, 2, 3], hearts: 3, twist: "", clean: 0, moving: 0.0, again: false }
}

fn names() { ["Circle", "Star", "Heart", "Leaf"] }
fn places() { [[0.02, 0.15], [0.51, 0.15], [0.02, 0.64], [0.51, 0.64]] }
fn hats() { ["", "party_hat", "bow", "beanie", "crown", "wizard_hat"] }

fn spots() {
    let list = [];
    // (In the order they stand, for the arrow keys)
    for place in 0..4 { let i = this.seat.index_of(place); let p = places()[place]; list.push(#{ id: "" + i, x: p[0], y: p[1], w: 0.47, h: 0.47, label: names()[i] }); }
    list
}

// The first four rounds are plain, then every other one has a twist: two singers change places after the song, it's sung
// back from the end, or it's sung without a sound.
fn twist_of(round) { if round < 5 || round % 2 == 0 { "" } else { ["swap", "back", "hush"][(round - 5) / 2 % 3] } }

fn round() { this.pattern.len() }
fn pace() { max(0.55 - this.pattern.len() * 0.02, 0.25) }
// The singer that's wanted now
fn wanted() { this.pattern[if this.twist == "back" { this.pattern.len() - 1 - this.at } else { this.at }] }

fn light_up(i, time, sings) { this.lit = i; this.light = time; if sings { sound("pad" + (i + 1)); } }

fn on_spot(id) {
    if this.showing || this.over || this.moving > 0.0 { return false; }
    let i = parse_int(id);
    if this.wanted() != i { this.slip(); return true; }
    this.light_up(i, 0.25, true);
    this.at += 1;
    if this.at < this.pattern.len() { return true; }
    // The whole song
    this.clean += 1;
    let done = this.round();
    if this.clean >= 5 && this.hearts < 3 { this.hearts += 1; this.clean = 0; rise("A heart back!", 0.5, 0.62, 0.08, "ink"); }
    let p = places()[this.seat[i]];
    burst(p[0] + 0.235, p[1] + 0.235, "pad" + (i + 1), if done % 5 == 0 { 40 } else { 16 });
    if done % 5 == 0 { sound("encore"); fireworks(["pad1", "pad2", "pad3", "pad4"], 0.62); rise("" + done + " in a row!", 0.5, 0.5, 0.11, "ink"); }
    this.pattern.push(random(4));
    this.twist = twist_of(this.round());
    this.listen(if done % 5 == 0 { 1.9 } else { 1.1 });
    this.again = false;
    true
}

// The song from the start
fn listen(wait) { this.at = 0; this.showing = true; this.wait = wait; }

// A wrong one costs a heart, and the right one shows itself. Then the song is sung once more
fn slip() {
    this.hearts -= 1;
    this.clean = 0;
    this.light_up(this.wanted(), 1.0, false);
    shake(0.6);
    sound("wrong");
    if this.hearts == 0 { this.over = true; return; }
    this.again = true;
    this.listen(1.7);
}

// Two singers change places, which they keep
fn trade() {
    let a = random(4); let b = (a + 1 + random(3)) % 4;
    let was = this.seat[a];
    this.seat[a] = this.seat[b];
    this.seat[b] = was;
    this.moving = 0.7;
    sound("swap");
}

// The keys go by where the singers stand
fn on_key(key) { if ["1", "2", "3", "4"].contains(key) { this.on_spot("" + this.seat.index_of(parse_int(key) - 1)); true } else { false } }

fn on_frame(seconds) {
    if demo() { this.demo_frame(seconds); }
    if this.light > 0.0 { this.light -= seconds; if this.light <= 0.0 { this.lit = -1; } }
    if this.over { return this.light > 0.0; }
    if this.moving > 0.0 { this.moving -= seconds; }
    if this.showing {
        this.wait -= seconds;
        if this.wait <= 0.0 {
            if this.at == this.pattern.len() {
                this.showing = false;
                this.at = 0;
                if this.twist == "swap" { this.trade(); }
            } else {
                this.light_up(this.pattern[this.at], this.pace() * 0.75, this.twist != "hush");
                this.at += 1;
                this.wait = this.pace();
            }
        }
    }
    this.showing || this.light > 0.0 || this.moving > 0.0 || demo()
}

fn score() { this.pattern.len() - 1 }

fn finished() { if this.over { "It was " + names()[this.wanted()].to_lower() + ". Your longest song was " + this.score() + "." } else { false } }

// What to do now, in a few words
fn words() {
    if this.over { "What a show!" }
    else if this.showing { if this.again { "Listen once more" } else { switch this.twist { "swap" => "Watch who moves", "back" => "Next: backward!", "hush" => "Shh, no sound", _ => "Watch and listen" } } }
    else if this.moving > 0.0 { "They trade places!" }
    else if this.twist == "back" { "From the end!" }
    else if demo() { "Singing it back" }
    else if demo() { "Singing it back" } else { "Your turn" }
}

fn status() { if this.over { "" } else { "Round " + this.round() + ". " + this.words() + (if this.showing { "" } else { ": " + this.at + " of " + this.pattern.len() }) + ". Hearts: " + this.hearts } }

// A note in the air, swaying
fn rise_note(x, y, n) {
    let sway = wave(n * 2.0, 0.6) * 0.01;
    tube([[x + 0.022 + sway, y + 0.05], [x + 0.026 + sway, y - 0.01], [x + 0.05 + sway, y + 0.004]], 0.009, "ink");
    oval(x - 0.006 + sway, y + 0.04, 0.032, 0.026, "ink");
}

fn draw() {
    // The top: hearts, what to do, and how much of the song is sung
    rect(0.02, 0.015, 0.96, 0.115, 0.05, "panel");
    for i in 0..3 { sign("heart", 0.05 + i * 0.062, 0.045, 0.054, 0.052, if i < this.hearts { "pad1" } else { "gone" }); }
    let long = this.pattern.len();
    text(this.words(), 0.61, 0.054, fits(this.words(), 0.6, 0.052), "ink");
    let step = min(0.034, 0.66 / long);
    for i in 0..long { let x = 0.61 + (i - (long - 1) / 2.0) * step; let s = step * 0.62; plain_oval(x - s / 2.0, 0.103 - s / 2.0, s, s, if this.at > i { "ink" } else { "gone" }); }

    let colors = ["pad1", "pad2", "pad3", "pad4"];
    let shapes = ["circle", "star", "heart", "leaf"];
    // Hats for the band, one more every four rounds
    let dressed = this.score() / 4;
    for i in 0..4 {
        let p = places()[this.seat[i]];
        let px = glide("px" + i, p[0]);
        let py = glide("py" + i, p[1]);
        let on = this.lit == i;
        if on { glow(px - 0.01, py - 0.01, 0.49, 0.49, 0.05, colors[i]); }
        rect(px, py, 0.47, 0.47, 0.05, if on { mix(colors[i], "#ffffff", 0.55) } else { colors[i] });
        // A goo that sings its note, with its own sign on it
        let size = glide("pad" + i, if on { 0.38 } else { 0.31 });
        let x = px + 0.235 - size / 2;
        let y = py + 0.44 - size;
        let hat = hats()[(dressed + 3 - i) / 4 % 6];
        goo_wearing(#{ name: "singer" + i, x: x, y: y, size: size, color: mix(colors[i], "#ffffff", 0.35), mood: if on && this.over { "surprised" } else if on { "joy" } else if this.over { "sad" } else { "" }, eyes: ["round", "one", "slits", "round"][i] }, if hat == "" { [] } else { [hat] });
        picture(shapes[i], x + size * 0.41, y + size * 0.77, size * 0.18, size * 0.18, if on { "ink" } else { "#ffffff" }, 0);
        if on && this.twist != "hush" { for n in 0..2 { rise_note(px + 0.07 + n * 0.29, py + 0.1 + n * 0.03, n); } }
    }
    this.demo_banner(0.57);
}

/* ---- A demo ---- */
fn demo_frame(seconds) {
    if this.auto != () && this.auto.say == "" && (this.showing || this.moving > 0.0) { this.auto.wait = 0.6; return; }
    if this.demo_waits(seconds) { return; }
    let last = this.at + 1 == this.pattern.len();
    this.on_spot("" + this.wanted());
    this.auto.wait = 0.42;
    if last && this.score() == 12 { this.showing = false; this.demo_ends("A song of 12, note for note!"); }
}
