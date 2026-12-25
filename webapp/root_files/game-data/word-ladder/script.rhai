// Word Ladder: change one letter at a time to get from one word to another.
// `steps` is the words so far, and `typed` the next one. `tip` is a hint for the word it was asked at: first which letter to
// change, and then what to. `slot` is the letter that was tapped to change, or -1.

fn start(puzzle) {
    #{ from: puzzle.from.to_upper(), to: puzzle.to.to_upper(), best: puzzle.steps, answer: puzzle.solution, steps: [puzzle.from.to_upper()], typed: "", says: "", hints: 0, tip: (), looking: false, slot: -1 }
}

// A letter of the last word can be tapped, and then only what it becomes is typed
fn spots() {
    if this.last() == this.to { return []; }
    let count = this.to.len(); let y = 0.02 + (min(this.steps.len(), 5) - 1) * 0.125; let all = [];
    for i in 0..count { all.push(#{ id: "slot" + i, x: 0.5 - count * 0.0625 + i * 0.125, y: y, w: 0.125, h: 0.25, label: "Change " + this.last().sub_string(i, 1) + ", letter " + (i + 1) }); }
    all
}
fn on_spot(id) {
    let i = parse_int(id.sub_string(4));
    this.slot = if this.slot == i { -1 } else { i };
    this.typed = ""; this.says = if this.slot < 0 { "" } else { "What does the " + this.last().sub_string(i, 1) + " become?" };
    sound("step");
    "keep"
}

fn last() { this.steps[this.steps.len() - 1] }

fn differ(a, b) {
    let count = 0;
    for i in 0..a.len() { if a.sub_string(i, 1) != b.sub_string(i, 1) { count += 1; } }
    count
}

// Every common word one letter away, for the search: [the step, the word]
fn words_from(word) {
    if word == this.to { return true; }
    let known = content("words"); let low = word.to_lower(); let all = [];
    for i in 0..low.len() {
        let before = low.sub_string(0, i); let after = low.sub_string(i + 1);
        for letter in "abcdefghijklmnopqrstuvwxyz" { let next = before + letter + after; if next != low && is_word(next) && known.contains(next) { let big = next.to_upper(); all.push([big, big]); } }
    }
    all
}

// The first press says which letter to change, and the second what to
fn hint() {
    if this.tip != () && this.tip.word == this.last() {
        if this.tip.more { return; }
        this.tip.more = true; this.hints += 1;
        this.says = "Make it " + this.tip.next.sub_string(this.tip.at, 1) + ".";
        sound("idea");
        return;
    }
    this.looking = true;
    this.says = "Let me think...";
}

// A little of the search each frame, so nothing waits for it
fn on_frame(seconds) {
    if this.looking != true { return false; }
    let found = this.search("ladder to " + this.to, "words_from", this.last(), 12);
    if !found.done { return true; }
    this.looking = false;
    if found.left < 1 { this.says = "I know no way on from " + this.last() + ". Take it back with Del."; sound("no"); return true; }
    let next = found.steps[0][0]; let at = 0;
    while next.sub_string(at, 1) == this.last().sub_string(at, 1) { at += 1; }
    this.tip = #{ word: this.last(), next: next, at: at, more: false };
    this.hints = (this.hints ?? 0) + 1;
    this.says = "Change the " + ["first", "second", "third", "fourth", "fifth"][at] + " letter. " + found.left + (if found.left == 1 { " step to go." } else { " steps to go." });
    sound("idea");
    true
}

fn enter() {
    let word = this.typed;
    this.typed = "";
    if word.len() < this.from.len() { this.typed = word; this.says = "That needs " + counted(this.from.len(), "letter") + "."; return; }
    if differ(word, this.last()) != 1 { this.says = word + " isn't one letter away from " + this.last() + "."; shake(0.4); sound("no"); return; }
    if this.steps.contains(word) { this.says = "You've already used " + word + "."; shake(0.4); sound("no"); return; }
    if !is_word(word.to_lower()) { this.says = word + " isn't in the word list."; shake(0.4); sound("no"); return; }
    this.steps.push(word);
    this.slot = -1;
    burst(0.5, 0.08 + min(this.steps.len() - 1, 4) * 0.125, "changed", 14);
    sound("step");
}

fn on_button(id) {
    this.says = "";
    if id == "hint" { this.typed = ""; this.hint(); return true; }
    this.looking = false;
    switch id {
        "enter" => this.enter(),
        "back" => {
            if (this.slot ?? -1) >= 0 { this.slot = -1; }
            else if this.typed != "" { this.typed = this.typed.sub_string(0, this.typed.len() - 1); }
            else if this.steps.len() > 1 { this.steps.pop(); }
        }
        _ => {
            let i = this.slot ?? -1; let last = this.last();
            if i >= 0 {
                if last.sub_string(i, 1) == id.to_upper() { this.says = "It's " + id.to_upper() + " already."; sound("no"); return true; }
                this.typed = last.sub_string(0, i) + id.to_upper() + last.sub_string(i + 1);
                this.enter();
                return true;
            }
            if this.typed.len() < this.from.len() { this.typed += id.to_upper(); }
            if this.typed.len() == this.from.len() { this.enter(); }
        }
    }
    true
}

// What a demo does: which letter to change, as a hint says it, and then the word
fn next_press() {
    let at = this.answer.map(|w| w.to_upper()); let i = at.index_of(this.last());
    let next = at[if at[0] == this.from { i + 1 } else { i - 1 }];
    if this.tip == () || this.tip.word != this.last() {
        let k = 0; while next.sub_string(k, 1) == this.last().sub_string(k, 1) { k += 1; }
        this.tip = #{ word: this.last(), next: next, at: k, more: true };
        this.says = "Change the " + ["first", "second", "third", "fourth", "fifth"][k] + " letter.";
        return ["wait", 1.3];
    }
    // Now by tapping the letter, and now by typing the whole word
    if this.steps.len() % 2 == 1 || (this.slot ?? -1) >= 0 {
        if (this.slot ?? -1) < 0 { return #{ act: ["spot", "slot" + this.tip.at], aim: 0.5, rest: 0.3 }; }
        return #{ act: ["spot", next.sub_string(this.slot, 1).to_lower()], aim: 0.4, rest: 0.1 };
    }
    #{ act: ["spot", next.sub_string(this.typed.len(), 1).to_lower()], aim: 0.3, rest: 0.1 }
}

fn finished() {
    if this.last() != this.to { return false; }
    let took = this.steps.len() - 1;
    #{ won: true, text: "Solved in " + counted(took, "step") + (if this.hints > 0 { " and " + this.hints + (if this.hints == 1 { " hint" } else { " hints" }) } else { "" }) + (if took <= this.best { ". It can't be done in fewer!" } else { ". It can be done in " + this.best + "." }) }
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
    goo(#{ name: "climber", x: 0.5 - half - 0.155, y: glide("climber", at), size: 0.125, color: "climber", mood: if this.last() == this.to { "joy" } else if this.looking == true { "surprised" } else { "" } });
    for i in from..this.steps.len() {
        this.tiles(this.steps[i], glide("s" + i, y), size, if i == 0 { "end" } else { "tile" }, if i > 0 { this.steps[i - 1] } else { "" });
        y += size;
    }
    if this.last() != this.to {
        this.tiles(this.typed, y, size, "blank", "");
        // The letter that was tapped, between the ones that stay
        let slot = this.slot ?? -1;
        if slot >= 0 {
            let left = 0.5 - this.to.len() * size / 2; let by = 0.004 * wave(1.6, 0);
            for i in 0..this.to.len() { if i != slot { text(this.last().sub_string(i, 1), left + (i + 0.5) * size, y + size * 0.53, size * 0.5, fade("ink", 0.5)); } }
            frame(left + slot * size - by, y - by, size + by * 2.0, size + by * 2.0, size * 0.16, 0.012, "changed");
        }
        // The letter a hint is about
        if this.tip != () && this.tip.word == this.last() && this.typed == "" && (slot < 0 || slot == this.tip.at) {
            let x = 0.5 - this.to.len() * size / 2 + this.tip.at * size; let by = 0.004 * wave(1.6, 0);
            frame(x - by, y - by, size + by * 2.0, size + by * 2.0, size * 0.16, 0.012, "changed");
            text(if this.tip.more { this.tip.next.sub_string(this.tip.at, 1) } else { "?" }, x + size / 2, y + size * 0.53, size * 0.5, fade("ink", 0.55));
        }
        this.tiles(this.to, 0.8, size, "end", "");
        // Letters that are in place already get a check
        for i in 0..this.to.len() { if this.last().sub_string(i, 1) == this.to.sub_string(i, 1) { let x = 0.5 - this.to.len() * size / 2 + (i + 1) * size; let g = 0.05 * grow("in" + i + this.last()); oval(x - 0.018 - g / 2, 0.822 - g / 2, g, g, "rail"); plain_sign("check", x - 0.018 - g * 0.35, 0.822 - g * 0.35, g * 0.7, g * 0.7, "keytext"); } }
        if from > 0 { text_left("" + from + " more", 0.02, 0.05, 0.04, "ink"); }
    }
}

// On a phone held sideways: the ladder, then the letters beside it
fn sideways() { [[0.0, 0.0, 1.0, 0.95], [0.0, 0.95, 1.0, 0.405]] }
