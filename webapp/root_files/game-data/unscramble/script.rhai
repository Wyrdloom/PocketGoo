// Unscramble: make words from a handful of letters.
// `picked` is the letters used in the word being made, by their place.

fn start(puzzle) {
    #{ letters: puzzle.letters, words: puzzle.solution, full: puzzle.word, found: [], picked: [], says: "", goal: max(5, (puzzle.solution.len() * level().share).to_int()) }
}

fn word() {
    let word = "";
    for i in this.picked { word += this.letters[i]; }
    word
}

fn spots() {
    let list = [];
    let count = this.letters.len();
    let size = 0.96 / count;
    for i in 0..count {
        if !this.picked.contains(i) { list.push(#{ id: "" + i, x: 0.02 + i * size + 0.005, y: 0.86, w: size - 0.01, h: size - 0.01, label: this.letters[i] }); }
    }
    list
}

fn on_spot(id) {
    this.picked.push(parse_int(id));
    this.says = "";
    sound("pick");
    true
}

fn enter() {
    let word = this.word();
    this.picked = [];
    if word.len() < 3 { this.says = "Words need at least 3 letters."; return; }
    if this.found.contains(word) { this.says = "You've already found " + word + "."; return; }
    if !this.words.contains(word.to_lower()) { this.says = word + " isn't in the word list."; shake(0.4); sound("no"); return; }
    this.found.push(word);
    this.says = if word.len() == this.letters.len() { "All the letters! " + word + "." } else { word + "!" };
    burst(0.5, 0.3, "tile", 16);
    rise(word, 0.5, 0.62, 0.09, "ink");
    sound("word");
}

fn on_button(id) {
    this.says = "";
    switch id {
        "enter" => this.enter(),
        "back" => { if this.picked.len() == 0 { return false; } this.picked.pop(); }
        "mix" => {
            let was = this.letters;
            this.letters = shuffled(this.letters);
            this.picked = [];
        }
    }
    true
}

fn on_key(key) {
    for i in 0..this.letters.len() {
        if this.letters[i] == key.to_upper() && !this.picked.contains(i) { return this.on_spot("" + i); }
    }
    false
}

fn finished() {
    if this.found.len() < this.goal { return false; }
    #{ won: true, text: "That's " + this.found.len() + " words! All the letters make " + this.full.to_upper() + "." }
}

fn status() { if this.says != "" { this.says } else { "Words: " + this.found.len() + " of " + this.goal } }

fn draw() {
    rect(0.02, 0.02, 0.96, 0.6, 0.03, "list");
    // A place for every word still to find, which fills with goo
    let across = if this.goal > 16 { 3 } else { 2 };
    let rows = (max(this.goal, this.found.len()) + across - 1) / across;
    let w = 0.92 / across;
    let h = min(0.112, 0.56 / rows);
    for i in 0..rows * across {
        let x = 0.04 + (i % across) * w + 0.008;
        let y = 0.04 + (0.56 - rows * h) / 2 + (i / across) * h + 0.005;
        if i < this.found.len() {
            let g = grow("w" + i);
            pool(x + (w - 0.016) * (1.0 - g) / 2, y, (w - 0.016) * g, h - 0.01, h * 0.3, ["goo1", "goo2", "goo3", "goo4"][i % 4]);
            text(this.found[i], x + w / 2 - 0.008, y + h * 0.46, min(h * 0.56, 0.055) * g, "ink");
        } else if i < this.goal { dent(x, y, w - 0.016, h - 0.01, h * 0.3, "blank"); }
    }
    let count = this.letters.len();
    let size = 0.96 / count;
    for i in 0..count {
        let x = 0.02 + i * size;
        dent(x + 0.006, 0.68, size - 0.012, size - 0.012, 0.02, "blank");
    }
    // Each letter slides between its own place and its place in the word.
    for i in 0..count {
        let at = this.picked.index_of(i);
        let x = glide("x" + i, 0.02 + (if at >= 0 { at } else { i }) * size);
        let y = glide("y" + i, if at >= 0 { 0.68 } else { 0.86 });
        goo(#{ name: "letter" + i, x: x + 0.002, y: y - size * 0.04, w: size - 0.004, h: size, color: ["tile", "goo1", "goo3", "goo2", "goo4"][i % 5], mood: "happy", face: 0.56, clear: 0.15 });
        text(this.letters[i], x + size / 2, y + size * 0.62, size * 0.52, "ink");
    }
}
