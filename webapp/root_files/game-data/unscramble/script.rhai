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
    if this.found.len() == 0 { text("Your words go here", 0.5, 0.32, 0.05, "faint"); }
    let i = 0;
    for word in this.found {
        text(word, 0.18 + (i % 3) * 0.32, 0.07 + (i / 3) * 0.062, 0.05, "ink");
        i += 1;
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
        rect(x + 0.006, y, size - 0.012, size - 0.012, 0.02, "tile");
        text(this.letters[i], x + size / 2, y + size * 0.48, size * 0.6, "ink");
    }
}
