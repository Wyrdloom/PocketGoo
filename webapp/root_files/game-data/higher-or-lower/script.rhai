// Higher or Lower: two things, one question. `pair` is the two being compared, and `picked` the answer given.

fn start(puzzle) {
    let game = #{ round: 0, right: 0, pair: [], set: #{}, picked: -1, asked: [] };
    game.ask();
    game
}

fn ask() {
    let sets = content("sets");
    // Each round takes the next kind of question, so they don't repeat too soon.
    if this.round == 0 { this.asked = shuffled(sets); }
    this.set = this.asked[this.round % this.asked.len()];
    let kind = this.set.name;
    let list = shuffled(content("items").filter(|item| item.set == kind));
    this.pair = [list[0], list[1]];
    this.round += 1;
    this.picked = -1;
}

fn right() { if this.pair[0].value > this.pair[1].value { 0 } else { 1 } }

fn spots() {
    let list = [];
    for i in 0..2 { list.push(#{ id: "" + i, x: 0.05, y: 0.22 + i * 0.36, w: 0.9, h: 0.32, label: this.pair[i].name }); }
    if this.picked >= 0 { [] } else { list }
}

fn on_spot(id) {
    this.picked = parse_int(id);
    if this.picked == this.right() { this.right += 1; burst(0.5, 0.38 + this.picked * 0.36, "good", 26); sound("right"); } else { shake(0.4); sound("wrong"); }
    true
}

fn shows(id) { this.picked >= 0 && this.round < setting("rounds") }

fn on_button(id) { this.ask(); true }

fn score() { this.right }

fn finished() {
    if this.picked < 0 || this.round < setting("rounds") { return false; }
    #{ won: true, text: "You got " + this.right + " of " + this.round + "." }
}

fn status() { "Question " + this.round + " of " + setting("rounds") + (if this.picked < 0 { "" } else if this.picked == this.right() { ". Right!" } else { ". Not this time" }) }

// What a card is about: a mountain, a planet, a tower, an atom, or a globe, in a box of its own
fn about(set, x, y, s, i) {
    switch set {
        "mountains" => {
            sign("arrow", x + s * 0.36, y + s * 0.22, s * 0.6, s * 0.6, "hill2", -90);
            sign("arrow", x, y + s * 0.06, s * 0.78, s * 0.78, "hill", -90);
            plain_sign("arrow", x + s * 0.28, y + s * 0.08, s * 0.22, s * 0.22, "#ffffff", -90);
            sign("cloud", x + s * (0.5 + 0.06 * wave(0.6, i)), y + s * 0.02, s * 0.4, s * 0.26, "#ffffffd0");
        }
        "planets" => {
            let bob = wave(0.9, i * 1.5) * s * 0.03;
            oval(x + s * 0.17, y + s * 0.17 + bob, s * 0.66, s * 0.66, if i == 0 { "planet" } else { "planet2" });
            ring(x - s * 0.02, y + s * 0.38 + bob, s * 1.04, s * 0.26, s * 0.045, "band");
            sign("star", x + s * 0.82, y + s * 0.04, s * 0.18, s * 0.18, "star", wave(1.2, i) * 14.0);
        }
        "buildings" => {
            rect(x + s * 0.06, y + s * 0.4, s * 0.34, s * 0.54, s * 0.03, "tower2");
            rect(x + s * 0.34, y + s * 0.12, s * 0.38, s * 0.82, s * 0.03, "tower");
            rect(x + s * 0.68, y + s * 0.52, s * 0.28, s * 0.42, s * 0.03, "tower2");
            for r in 0..5 { for c in 0..2 { plain_rect(x + s * (0.41 + c * 0.14), y + s * (0.2 + r * 0.14), s * 0.09, s * 0.08, if wave(0.5, r * 2.3 + c * 1.7 + i) > -0.4 { "window" } else { "dark" }); } }
        }
        "elements" => {
            ring(x + s * 0.02, y + s * 0.3, s * 0.96, s * 0.4, s * 0.03, "orbit");
            ring(x + s * 0.3, y + s * 0.02, s * 0.4, s * 0.96, s * 0.03, "orbit");
            oval(x + s * 0.34, y + s * 0.34, s * 0.32, s * 0.32, "core");
            let a = wave(0.5, i) * 180.0;
            oval(x + s * (0.44 + 0.48 * cos(a)), y + s * (0.44 + 0.2 * sin(a)), s * 0.12, s * 0.12, "planet");
            oval(x + s * (0.44 + 0.2 * sin(a)), y + s * (0.44 + 0.48 * cos(a)), s * 0.12, s * 0.12, "planet");
        }
        _ => {
            oval(x + s * 0.08, y + s * 0.08, s * 0.84, s * 0.84, "planet");
            plain_sign("cloud", x + s * 0.2, y + s * 0.2, s * 0.4, s * 0.26, "land", 12);
            plain_sign("leaf", x + s * 0.5, y + s * 0.44, s * 0.26, s * 0.38, "land", 24);
            plain_oval(x + s * 0.24, y + s * 0.62, s * 0.16, s * 0.1, "land");
        }
    }
}

fn draw() {
    let said = this.picked >= 0;
    goo(#{ name: "host", x: 0.79, y: 0.02, size: 0.17, color: "host", mood: if !said { "" } else if this.picked == this.right() { "joy" } else { "sad" } });
    rect(0.05, 0.02, 0.69, 0.165, 0.045, "paper");
    sign("arrow", 0.71, 0.075, 0.06, 0.06, "paper");
    text_box(this.set.question, 0.085, 0.032, 0.61, 0.135, 0.056, "ink");
    for i in 0..2 {
        let y = 0.22 + i * 0.36;
        let done = this.picked >= 0;
        rect(0.05, y, 0.9, 0.32, 0.04, if !done { "card" } else if i == this.right() { "good" } else if i == this.picked { "missed" } else { "card" });
        if done && i == this.right() { sign("crown", 0.04, y - 0.03, 0.12, 0.1, "#f7b916", -14); }
        about(this.set.name, 0.085, y + 0.075, 0.17, i);
        text_box(this.pair[i].name, 0.29, y + 0.03, 0.62, if done { 0.15 } else { 0.26 }, 0.085, "ink");
        if done { text("" + this.pair[i].value + " " + this.set.unit, 0.6, y + 0.24, 0.07 * grow("v" + i + this.pair[i].name), "ink"); }
    }
    if !said { oval(0.45, 0.5, 0.1, 0.1, "host"); text("or", 0.5, 0.551, 0.052, "ink"); }
}
