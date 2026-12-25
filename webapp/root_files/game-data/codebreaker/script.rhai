// Codebreaker: every letter of a quote was swapped for another. Work out which is which.
// `guess` has the letter you think each code letter stands for, and `at` the code letter chosen.
// `right` is the places of words that are all right, which show on the first two levels.
// `tip` is the code letter a hint is about, and `says` what it says.

fn start(puzzle) {
    let game = #{ text: puzzle.text, by: puzzle.by, answer: puzzle.solution, guess: #{}, given: puzzle.given, at: "", places: [], right: [], tip: "", says: "", hints: 0 };
    for code in puzzle.given { game.guess[code] = puzzle.solution[code]; }
    // Lays the words out in lines that fit.
    let across = 14;
    let row = 0;
    let col = 0; let nth = 0;
    for word in puzzle.text.split(" ") {
        if col > 0 && col + word.len() > across { row += 1; col = 0; }
        for i in 0..word.len() { game.places.push(#{ code: word.sub_string(i, 1), row: row, col: col + i, word: nth }); }
        col += word.len() + 1; nth += 1;
    }
    for place in game.places { if game.at == "" && place.code in puzzle.solution && !puzzle.given.contains(place.code) { game.at = place.code; } }
    game
}

fn spot_of(place) { #{ x: 0.01 + place.col * 0.07, y: 0.02 + place.row * 0.15, w: 0.07, h: 0.13 } }

fn spots() {
    let list = [];
    let i = 0;
    for place in this.places {
        if place.code in this.answer {
            let s = spot_of(place);
            let guess = if place.code in this.guess { this.guess[place.code] } else { "" };
            list.push(#{ id: "" + i, x: s.x, y: s.y, w: s.w, h: s.h, label: "Code " + place.code + (if guess == "" { ", no guess" } else { ", guessed " + guess }) });
        }
        i += 1;
    }
    list
}

fn on_spot(id) { this.says = ""; this.at = this.places[parse_int(id)].code; "keep" }

// How often a code letter comes up
fn count(code) { let n = 0; for place in this.places { if place.code == code { n += 1; } } n }

// A hint shows a wrong guess, or the letter that's used most of those without one. Pressed again, it gives that one away
fn hint() {
    if this.tip != "" && this.tip == this.at {
        let code = this.tip; let letter = this.answer[code];
        for other in this.guess.keys() { if this.guess[other] == letter { this.guess.remove(other); } }
        this.guess[code] = letter; this.given.push(code);
        this.tip = ""; this.says = code + " stands for " + letter + ".";
        sound("type"); this.check_words(); this.next();
        return true;
    }
    let best = ""; let most = 0;
    for code in this.answer.keys() {
        if code in this.guess {
            if this.guess[code] != this.answer[code] { best = code; most = 0; break; }
        } else { let n = this.count(code); if n > most { most = n; best = code; } }
    }
    if best == "" { return false; }
    this.hints = (this.hints ?? 0) + 1;
    this.at = best; this.tip = best;
    let place = ""; let letter = this.answer[best];
    this.says = if most == 0 { best + " doesn't stand for " + this.guess[best] + ". Hint again tells you." } else { best + " comes up " + (if most == 1 { "once" } else if most == 2 { "twice" } else { counted(most, "time") }) + ". It's a " + (if "AEIOU".contains(letter) { "vowel" } else { "consonant" }) + "." };
    sound("idea");
    "keep"
}

// Finds the words that are all right now, and cheers for a new one. The hardest level doesn't tell
fn check_words() {
    if (level().given ?? 0) < 2 { return; }
    let wrong = [];
    for p in this.places { if p.code in this.answer && (!(p.code in this.guess) || this.guess[p.code] != this.answer[p.code]) && !wrong.contains(p.word ?? -1) { wrong.push(p.word ?? -1); } }
    let all = []; let new_one = false;
    for i in 0..this.places.len() {
        let p = this.places[i];
        if p.word == () || !(p.code in this.answer) || wrong.contains(p.word) { continue; }
        all.push(i);
        if !(this.right ?? []).contains(i) { new_one = true; let s = spot_of(p); burst(s.x + s.w / 2, s.y + 0.04, "given", 6); }
    }
    this.right = all;
    if new_one { sound("idea"); }
}

// On to the next code letter with no guess.
fn next() {
    let past = false;
    for turn in 0..2 {
        for place in this.places {
            if past && place.code in this.answer && !(place.code in this.guess) { this.at = place.code; return; }
            if place.code == this.at { past = true; }
        }
    }
}

fn on_button(id) {
    if id == "hint" { return this.hint(); }
    this.says = "";
    if this.at == "" || this.given.contains(this.at) { return false; }
    if id == "back" {
        if !(this.at in this.guess) { return false; }
        this.guess.remove(this.at); this.check_words();
        return true;
    }
    let letter = id.to_upper();
    // A letter can stand for only one other, so it leaves the last place it was used.
    for code in this.guess.keys() {
        if this.guess[code] == letter {
            if this.given.contains(code) { return false; }
            this.guess.remove(code);
        }
    }
    this.guess[this.at] = letter;
    sound("type");
    this.check_words();
    this.next();
    true
}

// What a demo does: the letter that's used most, as a hint finds it, and then what it stands for
fn watch_key() { this.by + this.places.len() }
fn next_press() {
    if this.tip == "" { this.hint(); this.hints = 0; return ["wait", 1.2]; }
    let code = this.tip;
    if this.typed == code { this.tip = ""; return (); }
    this.typed = code;
    #{ act: ["spot", this.answer[code].to_lower()], aim: 0.6, rest: 0.4 }
}

fn finished() {
    for place in this.places {
        if place.code in this.answer && (!(place.code in this.guess) || this.guess[place.code] != this.answer[place.code]) { return false; }
    }
    #{ won: true, text: "Cracked it! " + this.by + "." + with_hints(this.hints) }
}

fn status() {
    if this.says != () && this.says != "" { return this.says; }
    for place in this.places { if place.code in this.answer && !(place.code in this.guess) { return (if this.at == "" { "" } else { let n = this.count(this.at); this.at + " comes up " + (if n == 1 { "once" } else if n == 2 { "twice" } else { counted(n, "time") }) + ". " }) + "By " + this.by; } }
    if this.finished() == false { "Every letter has a guess, but it isn't right yet." } else { "" }
}

fn lit(id) { id != "hint" && id.to_upper() in this.guess.values() }

fn draw() {
    rect(0.0, 0.0, 1.0, 0.945, 0.035, "paper");
    let right = this.right ?? []; let i = -1;
    for place in this.places {
        i += 1;
        let s = spot_of(place);
        let x = s.x + s.w / 2;
        if !(place.code in this.answer) { text(place.code, x, s.y + 0.045, 0.06, "ink"); continue; }
        let given = this.given.contains(place.code);
        plain_rect(s.x + 0.003, s.y, s.w - 0.006, 0.08, if place.code == this.at { "chosen" } else if given || right.contains(i) { "given" } else { "cell" });
        plain_rect(s.x + 0.003, s.y + 0.08, s.w - 0.006, 0.005, "ink");
        if place.code in this.guess { text(this.guess[place.code], x, s.y + 0.043, 0.062 * grow("" + place.code + this.guess[place.code]), if given { "ink" } else { "own" }); }
        text(place.code, x, s.y + 0.108, 0.036, "code");
    }
    // A goo that reads along, where the words leave it room
    let low = 0.0;
    for place in this.places { low = max(low, spot_of(place).y + 0.13); }
    let size = min(0.24, 0.92 - low);
    if size > 0.1 { goo(#{ name: "reader", x: 0.95 - size, y: 0.925 - size, size: size, color: "reader", mood: if this.at in this.guess { "joy" } else { "" } }); }
}

// On a phone held sideways: the words, then the letters beside them
fn sideways() { [[0.0, 0.0, 1.0, 0.95], [0.0, 0.96, 1.0, 0.41]] }
