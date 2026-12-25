// Unscramble: make words from a handful of letters.
// `picked` is the letters used in the word being made, by their place. `tip` is a word a hint is about, and how many of its
// letters show. The word with every letter counts as three.

fn start(puzzle) {
    #{ letters: puzzle.letters, words: puzzle.solution, full: puzzle.word, found: [], picked: [], says: "", tip: (), hints: 0, goal: max(5, (puzzle.solution.len() * level().share).to_int()) }
}

fn word() {
    let word = "";
    for i in this.picked { word += this.letters[i]; }
    word
}

// On a phone held sideways: the words, and beside them the letters over the buttons
fn sideways() { [[0.02, 0.0, 0.96, 0.63], [0.0, 0.65, 1.0, 0.36], [0.02, 1.02, 0.96, 0.17]] }
fn spots() {
    let list = [];
    let count = this.letters.len();
    let size = 0.96 / count;
    for i in 0..count {
        // (One in the word goes back when it's tapped)
        let at = this.picked.index_of(i);
        list.push(#{ id: "" + i, x: 0.02 + (if at < 0 { i } else { at }) * size + 0.005, y: if at < 0 { 0.86 } else { 0.68 }, w: size - 0.01, h: size - 0.01, label: this.letters[i] + if at < 0 { "" } else { ", in your word" } });
    }
    list
}

fn on_spot(id) {
    let at = this.picked.index_of(parse_int(id));
    if at >= 0 { this.picked.remove(at); } else { this.picked.push(parse_int(id)); }
    this.says = "";
    sound("pick");
    true
}

// The words found as they fill the places, with two stars after the one that has every letter
fn filled() {
    let all = [];
    for word in this.found { all.push(word); if word.len() == this.letters.len() { all.push("*"); all.push("*"); } }
    all
}

// The start of a word that's still to find, a letter more each time
fn hint() {
    if this.tip == () || this.tip.show + 1 >= this.tip.word.len() {
        let got = this.found;
        let left = this.words.filter(|w| !got.contains(w.to_upper()));
        if this.tip != () { let was = this.tip.word; left = left.filter(|w| w.to_upper() != was); }
        let easy = left.filter(|w| w.len() < 6);
        if left.is_empty() { return false; }
        this.tip = #{ word: pick(if easy.is_empty() { left } else { easy }).to_upper(), show: 0 };
    }
    this.tip.show += 1;
    this.hints = (this.hints ?? 0) + 1;
    this.says = counted(this.tip.word.len(), "letter") + ", starting with " + this.tip.word.sub_string(0, this.tip.show) + ".";
    sound("pick");
    true
}

fn enter() {
    let word = this.word();
    this.picked = [];
    if word.len() < 3 { this.says = "Words need at least 3 letters."; return; }
    if this.found.contains(word) { this.says = "You've already found " + word + "."; return; }
    // (A game that was saved has the words that were known then, and there may be more now)
    if !this.words.contains(word.to_lower()) && !is_word(word) { this.says = word + " isn't in the word list."; shake(0.4); sound("no"); return; }
    this.found.push(word);
    let whole = word.len() == this.letters.len();
    if this.tip != () && this.tip.word == word { this.tip = (); }
    this.says = if whole { "All the letters! " + word + " counts as three." } else { word + "!" };
    burst(0.5, 0.3, "tile", if whole { 50 } else { 8 + word.len() * 3 });
    if whole { fireworks(["goo1", "goo2", "goo3", "goo4"], 0.4); }
    rise(word, 0.5, 0.62, 0.06 + word.len() * 0.008, "ink");
    sound(if whole { "whole" } else { "word" });
}

fn on_button(id) {
    this.says = "";
    switch id {
        "enter" => this.enter(),
        "back" => { if this.picked.len() == 0 { return false; } this.picked.pop(); }
        "hint" => { return this.hint(); }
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

// What a demo does: one word after another, with all the letters for the third
fn watch_key() { this.full }
fn next_press() {
    if this.want == () || this.found.contains(this.want) {
        let got = this.found; let left = this.words.filter(|w| !got.contains(w.to_upper())); let long = left.filter(|w| w.len() > 3);
        if long.is_empty() { long = left; }
        this.want = if got.len() == 2 { this.full.to_upper() } else { long[got.len() * 7 % long.len()].to_upper() };
        return ["wait", 0.7];
    }
    let n = this.picked.len();
    if n == this.want.len() { return #{ act: ["spot", "enter"], aim: 0.4, rest: 0.7 }; }
    for i in 0..this.letters.len() { if !this.picked.contains(i) && this.letters[i] == this.want.sub_string(n, 1) { return #{ act: ["spot", "" + i], aim: 0.25, rest: 0.08 }; } }
}

fn finished() {
    if this.filled().len() < this.goal { return false; }
    #{ won: true, text: "That's " + counted(this.found.len(), "word") + (if this.hints > 0 { ", with " + this.hints + (if this.hints == 1 { " hint" } else { " hints" }) } else { "" }) + "! All the letters make " + this.full.to_upper() + "." }
}

fn status() { if this.says != "" { this.says } else { "Words: " + this.filled().len() + " of " + this.goal } }

fn draw() {
    rect(0.02, 0.02, 0.96, 0.6, 0.03, "list");
    // A place for every word still to find, which fills with goo
    let across = if this.goal > 16 { 3 } else { 2 };
    let filled = this.filled();
    let rows = (max(this.goal, filled.len()) + across - 1) / across;
    let w = 0.92 / across;
    let h = min(0.112, 0.56 / rows);
    for i in 0..rows * across {
        let x = 0.04 + (i % across) * w + 0.008;
        let y = 0.04 + (0.56 - rows * h) / 2 + (i / across) * h + 0.005;
        if i < filled.len() {
            let g = grow("w" + i);
            pool(x + (w - 0.016) * (1.0 - g) / 2, y, (w - 0.016) * g, h - 0.01, h * 0.3, ["goo1", "goo2", "goo3", "goo4"][i % 4]);
            if filled[i] == "*" { let s = min(h * 0.6, 0.06) * g; sign("star", x + w / 2 - 0.008 - s / 2, y + h * 0.46 - s / 2, s, s, "tile"); } else { text(filled[i], x + w / 2 - 0.008, y + h * 0.46, min(h * 0.56, 0.055) * g, "ink"); }
        } else if i < this.goal {
            dent(x, y, w - 0.016, h - 0.01, h * 0.3, "blank");
            // What a hint gave away, with a line for each letter that's missing
            if i == filled.len() && this.tip != () {
                let long = this.tip.word.len(); let step = min(0.036, (w - 0.03) / long);
                for k in 0..long { let at = x + w / 2 - 0.008 + (k - (long - 1) / 2.0) * step; if k < this.tip.show { text(this.tip.word.sub_string(k, 1), at, y + h * 0.46, min(h * 0.56, 0.05), "ink"); } else { plain_rect(at - step * 0.36, y + h * 0.62, step * 0.72, 0.005, 0.002, "faint"); } }
            }
        }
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
