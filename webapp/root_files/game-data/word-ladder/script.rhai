// Word Ladder: change one letter at a time to get from one word to another.
// `steps` is the words so far, and `typed` the next one.

fn start(puzzle) {
    #{ from: puzzle.from.to_upper(), to: puzzle.to.to_upper(), best: puzzle.steps, answer: puzzle.solution, steps: [puzzle.from.to_upper()], typed: "", says: "", hints: 0 }
}

fn last() { this.steps[this.steps.len() - 1] }

fn differ(a, b) {
    let count = 0;
    for i in 0..a.len() { if a.sub_string(i, 1) != b.sub_string(i, 1) { count += 1; } }
    count
}

fn enter() {
    let word = this.typed;
    this.typed = "";
    if word.len() < this.from.len() { this.typed = word; this.says = "That needs " + this.from.len() + " letters."; return; }
    if differ(word, this.last()) != 1 { this.says = word + " isn't one letter away from " + this.last() + "."; shake(0.4); sound("no"); return; }
    if this.steps.contains(word) { this.says = "You've already used " + word + "."; shake(0.4); sound("no"); return; }
    if !is_word(word.to_lower()) { this.says = word + " isn't in the word list."; shake(0.4); sound("no"); return; }
    this.steps.push(word);
    burst(0.5, 0.08 + min(this.steps.len() - 1, 4) * 0.125, "changed", 14);
    sound("step");
}

fn on_button(id) {
    this.says = "";
    switch id {
        "enter" => this.enter(),
        "back" => {
            if this.typed != "" { this.typed = this.typed.sub_string(0, this.typed.len() - 1); }
            else if this.steps.len() > 1 { this.steps.pop(); }
        }
        _ => {
            if this.typed.len() < this.from.len() { this.typed += id.to_upper(); }
            if this.typed.len() == this.from.len() { this.enter(); }
        }
    }
    true
}

fn finished() {
    if this.last() != this.to { return false; }
    let took = this.steps.len() - 1;
    #{ won: true, text: if took <= this.best { "Solved in " + took + " steps. It can't be done in fewer!" } else { "Solved in " + took + " steps. It can be done in " + this.best + "." } }
}

fn status() { if this.says != "" { this.says } else { "Get from " + this.from + " to " + this.to + ". Steps: " + (this.steps.len() - 1) + ". Fewest: " + this.best } }

fn tiles(word, y, size, fill, before) {
    let count = this.from.len();
    let left = 0.5 - count * size / 2;
    for i in 0..count {
        let x = left + i * size;
        let letter = if i < word.len() { word.sub_string(i, 1) } else { "" };
        let changed = before != "" && letter != "" && before.sub_string(i, 1) != letter;
        rect(x + size * 0.05, y + size * 0.05, size * 0.9, size * 0.9, size * 0.14, if changed { "changed" } else { fill });
        if letter != "" { text(letter, x + size / 2, y + size * 0.53, size * 0.56 * grow("" + i + letter + before + fill), "ink"); }
    }
}

fn draw() {
    let size = 0.125;
    // The newest five steps fit.
    let from = max(this.steps.len() - 5, 0);
    let y = 0.02;
    // The ladder the words are the rungs of, and who's climbing down it
    let half = this.to.len() * size / 2 + 0.035;
    for side in [-1, 1] { rect(0.5 + side * half - 0.016, 0.0, 0.032, 0.945, 0.016, "rail"); }
    for i in 0..7 { plain_rect(0.5 - half, 0.08 + i * size, half * 2, 0.02, 0.008, "rung"); }
    let at = if this.last() == this.to { 0.02 + (min(this.steps.len(), 5) - 1) * size } else { 0.02 + (min(this.steps.len(), 5)) * size };
    goo(#{ name: "climber", x: 0.5 - half - 0.155, y: glide("climber", at), size: 0.125, color: "climber" });
    for i in from..this.steps.len() {
        this.tiles(this.steps[i], glide("s" + i, y), size, if i == 0 { "end" } else { "tile" }, if i > 0 { this.steps[i - 1] } else { "" });
        y += size;
    }
    if this.last() != this.to {
        this.tiles(this.typed, y, size, "blank", "");
        this.tiles(this.to, 0.8, size, "end", "");
        if from > 0 { text_left("" + from + " more", 0.02, 0.05, 0.04, "ink"); }
    }
}
