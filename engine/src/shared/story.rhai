/* ---- Somebody talking ---- */
// `tale` in the game's content has the lines of each part, as [who, words], and `people` how each one looks.

fn talking() { this.talk != () && this.talk.len() > 0 }

// Each part is told once, so trying a level again doesn't repeat it
fn tell(part) {
    let lines = content("tale")[part];
    if this.told == () { this.told = []; }
    if lines == () || this.told.contains(part) { return; }
    this.told.push(part);
    this.say_lines(lines);
}
fn say_lines(lines) { this.talk = lines; this.said = 0; line_begins(); this.stick = (); if this.pull == () || type_of(this.pull) == "array" { this.pull = [0.0, 0.0]; } }
fn hush() { this.talk = []; this.said = 0; }

// (So a tap meant for the game doesn't take a line away unread)
fn go_on() {
    if line_lasted() < 0.4 { return; }
    this.said += 1; line_begins();
    sound("tap");
    if this.said >= this.talk.len() { this.hush(); }
}

// For the start of on_frame: true while somebody talks, when everything else keeps still
fn talk_frame(seconds) { this.talking() }

fn talk_spots() { let high = view_height(); [#{ id: "next", x: 0.0, y: 0.0, w: 1.0, h: high - 0.14, label: "Go on" }, #{ id: "skip", x: 0.75, y: high - 0.13, w: 0.21, h: 0.09, label: "Skip this part of the story" }] }

// For the start of on_spot and on_key: true when it was about the story
fn talk_spot(id) { if !this.talking() { return false; } if id == "next" { this.go_on(); } else if id == "skip" { sound("tap"); this.hush(); } else { return false; } true }
fn talk_key(key) {
    if !this.talking() { return false; }
    if key == " " || key == "Enter" { this.go_on(); } else if key == "r" || key == "Escape" { sound("tap"); this.hush(); } else { return false; }
    true
}

fn draw_talk() {
    if !this.talking() { return; }
    let high = view_height();
    let line = this.talk[this.said];
    let who = content("people")[line[0]];
    if who.right == () { who.right = line[0] != "you"; }
    // (In a demo the computer plays the hero, a blue goo, so nobody watching is "You")
    if demo() && (line[0] == "you" || who.who == "You") { who.who = "Blue"; }
    if who.mood == () { who.mood = "happy"; }
    who.name = "talk " + line[0]; who.says = line[1]; who.y = high - 0.47; who.h = 0.31; who.box = paint("light"); who.ink = paint("ink");
    // (One with clothes is drawn first, wearing them, and the box with what they say comes over it)
    if (who.wears ?? []).len() > 0 {
        let look = who; look.size = 0.27; look.x = if who.right { 0.68 } else { 0.05 }; look.y = who.y - 0.216;
        goo_wearing(look, who.wears); who.goo = false;
    }
    speech(who);
    rect(0.75, high - 0.13, 0.21, 0.09, 0.045, paint("shade"));
    text("Skip", 0.855, high - 0.083, 0.043, paint("light"));
    for i in 0..this.talk.len() { plain_oval(0.07 + i * 0.045, high - 0.098, 0.025, 0.025, if i == this.said { paint("light") } else { paint("shade") }); }
}
