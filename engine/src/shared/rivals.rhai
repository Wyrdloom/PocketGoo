/* ---- Two sides with faces: you against a rival, or two people at one screen ---- */
// A level's `rival` is a place in the game's `rivals` content, or none for two people. A rival has who, color, eyes, a hat
// (a sign's name) and hat_color, and lines: what it says, a list for each thing that happens, such as start, good, win, and
// lose. Side 1 is you, or blue, and side 2 the rival, or red. The state has turn, over, quip: "", and quip_left: 0.0, and with
// met: false the rival begins with a "start" line.

fn rival() { let n = level().rival; if n == () { () } else { content("rivals")[n] } }
fn rivals_turn() { level().rival != () && this.turn == 2 }
fn side_look(side) {
    let foe = rival();
    if side == 1 { #{ who: if foe == () || demo() { "Blue" } else { "You" }, color: if has_color("blue") { "blue" } else { "#2f8bff" }, eyes: "round" } } else { foe ?? #{ who: "Red", color: if has_color("red") { "red" } else { "#e5483f" }, eyes: "slits", hat: "flower", hat_color: "#ffd23f" } }
}
// Words such as "You win" and "Sprig wins"
fn side_does(side, you, they) { let who = side_look(side).who; who + " " + if who == "You" { you } else { they } }

// The rival says one of its lines about something, if it has any. Then rival_frame, in on_frame, is true while that shows
fn rival_says(part) {
    let foe = rival();
    if foe == () { return; }
    let all = foe.lines[part];
    if all != () && all.len() > 0 { this.quip = pick(all); this.quip_left = 1.6 + this.quip.len() * 0.045; }
}
fn rival_frame(seconds) {
    if this.met == false { this.met = true; this.rival_says("start"); }
    if this.quip_left > 0.0 { this.quip_left -= seconds; if this.quip_left <= 0.0 { this.quip = ""; } }
    this.quip_left > 0.0
}

// A goo of a side with its hat, in a box as for goo(). `more` has anything else for the goo
fn side_goo(look, name, x, y, size, more) {
    let it = #{ name: name, x: x, y: y, size: size, color: look.color, eyes: look.eyes ?? "round" };
    it += more;
    goo(it);
    if look.hat != () { let s = size * 0.44; sign(look.hat, x + (size - s) / 2.0, y - s * 0.56, s, s, look.hat_color ?? "#ffffff"); }
}

// A goo of a side on its square of a board, in a box as for goo(). The rival's keep their hats on, so no side is known by color
// alone
fn side_piece(side, it) {
    let look = side_look(side);
    it.color = look.color; it.eyes = look.eyes ?? "round";
    if look.hat != () { it.y += it.h * 0.12; it.h *= 0.88; }
    goo(it);
    if look.hat != () { let w = it.w * 0.42; let h = it.h * 0.42; sign(look.hat, it.x + (it.w - w) / 2.0, it.y - h * 0.45, w, h, look.hat_color ?? "#ffffff"); }
}

// Both sides across the view, 0.24 high: what the rival says or `words`, then who plays and a mark for each, such as points
fn draw_rivals(y, words, marks) {
    let foe = side_look(2);
    if (this.quip ?? "") != "" {
        rect(0.03, y, 0.94, 0.076, 0.036, paint("panel"));
        plain_rect(0.862, y + 0.058, 0.03, 0.03, 0.004, paint("panel"), 45);
        text(this.quip, 0.5, y + 0.04, fits(this.quip, 0.94, 0.042), paint("ink"));
    } else if words != "" { let size = fits(words, 0.86, 0.04); let w = min(words.len() * size * 0.55 + 0.09, 0.94); rect(0.5 - w / 2.0, y + 0.004, w, 0.068, 0.034, paint("shade")); text(words, 0.5, y + 0.04, size, paint("light")); }
    for side in 1..=2 {
        let look = if side == 1 { side_look(1) } else { foe };
        let on = side == this.turn && !this.over;
        let x = if side == 1 { 0.03 } else { 0.515 };
        let at = y + 0.12;
        rect(x, at, 0.455, 0.104, 0.05, if on { look.color } else { paint("shade") });
        if on { frame(x, at, 0.455, 0.104, 0.05, 0.007, fade("#ffffff", 0.75)); }
        let hop = if on { abs(wave(3.0, 0)) * 0.012 } else { 0.0 };
        let mood = if this.over { if this.won == side { "joy" } else if this.won == 0 { "happy" } else { "sad" } } else if side == 2 && (this.quip ?? "") != "" { "joy" } else { "" };
        side_goo(look, "side " + side, if side == 1 { x + 0.008 } else { x + 0.322 }, at - 0.03 - hop, 0.125, #{ mood: mood, look_x: if side == 1 { 0.7 } else { -0.7 }, look_y: 0.3 });
        let mark = "" + marks[side - 1];
        let mid = if side == 1 { x + 0.292 } else { x + 0.163 };
        if mark == "" { text(look.who, mid, at + 0.054, fits(look.who, 0.28, 0.046), "#ffffff"); }
        else {
            text(look.who, mid, at + 0.03, fits(look.who, 0.28, 0.034), "#ffffff");
            text(mark, mid, at + 0.071, fits(mark, 0.28, 0.048), "#ffffff");
        }
    }
}

// The card between two people's turns, so nobody sees what the other chose: whoever is next presses its button, whose spot is
// pass_spot. Draw nothing secret while it shows. `look` is a side's, such as side_look(2) or this.vs_look(2)
fn pass_spot(look) { #{ id: "ready", x: 0.2, y: view_height() / 2.0 + 0.18, w: 0.6, h: 0.15, label: look.who + " is ready" } }
fn draw_pass(look) {
    let y = view_height() / 2.0 - 0.8;
    rect(0.08, y + 0.32, 0.84, 0.88, 0.08, paint("panel"));
    text("Pass the phone to", 0.5, y + 0.43, 0.056, paint("ink"));
    text(look.who, 0.5, y + 0.51, 0.085, look.color);
    let at = y + 0.62 - abs(wave(2.5, 0)) * 0.02;
    if look.wears != () { goo_wearing(#{ name: "next", x: 0.34, y: at, size: 0.32, color: look.color, eyes: look.eyes ?? "round", mood: "joy" }, look.wears); }
    else { side_goo(look, "next", 0.34, at, 0.32, #{ mood: "joy" }); }
    draw_button(pass_spot(look), "I'm " + look.who, look.color, true);
}
