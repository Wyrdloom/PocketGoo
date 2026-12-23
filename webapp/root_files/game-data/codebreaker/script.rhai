// Codebreaker: every letter of a quote was swapped for another. Work out which is which.
// `guess` has the letter you think each code letter stands for, and `at` the code letter chosen.

fn start(puzzle) {
    let game = #{ text: puzzle.text, by: puzzle.by, answer: puzzle.solution, guess: #{}, given: puzzle.given, at: "", places: [] };
    for code in puzzle.given { game.guess[code] = puzzle.solution[code]; }
    // Lays the words out in lines that fit.
    let across = 14;
    let row = 0;
    let col = 0;
    for word in puzzle.text.split(" ") {
        if col > 0 && col + word.len() > across { row += 1; col = 0; }
        for i in 0..word.len() { game.places.push(#{ code: word.sub_string(i, 1), row: row, col: col + i }); }
        col += word.len() + 1;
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

fn on_spot(id) { this.at = this.places[parse_int(id)].code; "keep" }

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
    if this.at == "" || this.given.contains(this.at) { return false; }
    if id == "back" {
        if !(this.at in this.guess) { return false; }
        this.guess.remove(this.at);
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
    this.next();
    true
}

fn finished() {
    for place in this.places {
        if place.code in this.answer && (!(place.code in this.guess) || this.guess[place.code] != this.answer[place.code]) { return false; }
    }
    #{ won: true, text: "Cracked it! " + this.by + "." }
}

fn status() {
    for place in this.places { if place.code in this.answer && !(place.code in this.guess) { return "By " + this.by; } }
    if this.finished() == false { "Every letter has a guess, but it isn't right yet." } else { "" }
}

fn lit(id) { id.to_upper() in this.guess.values() }

fn draw() {
    rect(0.0, 0.0, 1.0, 0.945, 0.035, "paper");
    for place in this.places {
        let s = spot_of(place);
        let x = s.x + s.w / 2;
        if !(place.code in this.answer) { text(place.code, x, s.y + 0.045, 0.06, "ink"); continue; }
        let given = this.given.contains(place.code);
        plain_rect(s.x + 0.003, s.y, s.w - 0.006, 0.08, if place.code == this.at { "chosen" } else if given { "given" } else { "cell" });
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
