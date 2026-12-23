// Five a Day: five questions, four answers each. The first answer in the content is the right one.

fn start(puzzle) {
    let list = shuffled(content("questions"));
    list.truncate(setting("rounds"));
    let asked = [];
    for item in list { asked.push(#{ question: item.name, right: item.answers[0], answers: shuffled(item.answers) }); }
    #{ asked: asked, round: 0, picked: "", right: 0 }
}

fn now() { this.asked[this.round] }

fn spots() {
    let list = [];
    if this.picked != "" { return list; }
    let answers = this.now().answers;
    for i in 0..answers.len() { list.push(#{ id: answers[i], x: 0.05, y: 0.32 + i * 0.165, w: 0.9, h: 0.145, label: answers[i] }); }
    list
}

fn on_spot(id) {
    this.picked = id;
    if id == this.now().right { this.right += 1; burst(0.5, 0.39 + this.now().answers.index_of(id) * 0.165, "good", 24); sound("right"); } else { shake(0.4); sound("wrong"); }
    true
}

fn on_key(key) {
    if this.picked != "" || !["1", "2", "3", "4"].contains(key) { return false; }
    this.on_spot(this.now().answers[parse_int(key) - 1])
}

fn shows(id) { this.picked != "" && this.round + 1 < this.asked.len() }

fn on_button(id) { this.round += 1; this.picked = ""; true }

fn score() { this.right }

fn finished() {
    if this.picked == "" || this.round + 1 < this.asked.len() { return false; }
    #{ won: true, text: "You got " + this.right + " of " + this.asked.len() + "." }
}

fn status() { "Question " + (this.round + 1) + " of " + this.asked.len() + (if this.picked == "" { "" } else if this.picked == this.now().right { ". Right!" } else { ". It's " + this.now().right }) }

fn draw() {
    let now = this.now();
    // Who's asking: it watches the answers, and minds how it goes
    let said = this.picked != "";
    goo(#{ name: "host", x: 0.76, y: 0.045, size: 0.21, color: "host", mood: if !said { "" } else if this.picked == now.right { "joy" } else { "sad" } });
    rect(0.04, 0.03, 0.68, 0.25, 0.05, "paper");
    sign("arrow", 0.685, 0.13, 0.07, 0.07, "paper");
    text_box(now.question, 0.065, 0.045, 0.63, 0.22, 0.068, "ink");
    for i in 0..now.answers.len() {
        let y = 0.32 + i * 0.165;
        let answer = now.answers[i];
        let fill = if this.picked == "" { "card" } else if answer == now.right { "good" } else if answer == this.picked { "missed" } else { "card" };
        let x = glide("a" + i, if this.picked == "" || answer == now.right || answer == this.picked { 0.0 } else { 0.03 });
        rect(0.05 + x, y, 0.9 - x * 2, 0.145, 0.03, fill);
        oval(0.07 + x, y + 0.024, 0.094, 0.094, "goo" + (i + 1));
        if said && answer == now.right { sign("check", 0.088 + x, y + 0.042, 0.058, 0.058, "#ffffff"); } else if said && answer == this.picked { sign("cross", 0.09 + x, y + 0.044, 0.054, 0.054, "#ffffff"); } else { text(["A", "B", "C", "D"][i], 0.117 + x, y + 0.073, 0.06, "#ffffff"); }
        text_box(answer, 0.185, y + 0.01, 0.73, 0.125, 0.065, "ink");
    }
}
