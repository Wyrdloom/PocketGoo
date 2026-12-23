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

fn draw() {
    text_box(this.set.question, 0.05, 0.03, 0.9, 0.15, 0.068, "ink");
    for i in 0..2 {
        let y = 0.22 + i * 0.36;
        let done = this.picked >= 0;
        rect(0.05, y, 0.9, 0.32, 0.04, if !done { "card" } else if i == this.right() { "good" } else if i == this.picked { "missed" } else { "card" });
        text_box(this.pair[i].name, 0.1, y + 0.03, 0.8, if done { 0.15 } else { 0.26 }, 0.085, "ink");
        if done { text("" + this.pair[i].value + " " + this.set.unit, 0.5, y + 0.24, 0.07 * grow("v" + i + this.pair[i].name), "ink"); }
    }
}
