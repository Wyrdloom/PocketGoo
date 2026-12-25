// Pyramid: take away pairs of cards that add up to 13. `pyramid` is the 28 cards by row, -1 once they're gone.
// `picked` is the id of the card chosen, `p` and its place, or `w` for the pile's.

// `run` is the pairs taken since the pile was last touched, and `hint` the ids a hint points at.

fn start(puzzle) {
    let game = ();
    for attempt in 0..20 { game = deal_out(); if game != () { break; } }
    // (Which has never been needed)
    if game == () { let cards = deck(); game = #{ pyramid: cards.extract(0, 28), stock: cards.extract(28), way: [] }; }
    #{ pyramid: game.pyramid, stock: game.stock, way: game.way, waste: [], passes: setting("passes"), picked: "", taken: 0, run: 0, hint: [], hints: 0 }
}

// A deal that can be won: it's played through with blank cards, which get their faces as they're taken. `way` is how.
fn deal_out() {
    // Each pair that makes 13, and the kings
    let sets = [];
    for r in 0..6 { let suits = shuffled([0, 1, 2, 3]); for s in 0..4 { sets.push([s * 13 + r, suits[s] * 13 + 11 - r]); } }
    for s in 0..4 { sets.push([s * 13 + 12]); }
    sets = shuffled(sets);
    let pyramid = []; pyramid.pad(28, -2);
    let pile = []; pile.pad(24, -2);
    let gone = []; gone.pad(28, false);
    let waste = []; let dealt = 0; let left = 28; let way = [];
    while left > 0 {
        let open = [];
        for place in 0..28 { let row = row_of(place); if !gone[place] && (row == 6 || (gone[place + row + 1] && gone[place + row + 2])) { open.push(place); } }
        if waste.len() > 0 { open.push(100 + waste[waste.len() - 1]); }
        let set = sets[sets.len() - 1];
        if open.len() < set.len() || (dealt < 24 && random(100) < 40) {
            if dealt == 24 { return (); }
            waste.push(dealt); dealt += 1; way.push(["s"]);
            continue;
        }
        sets.pop();
        open = shuffled(open);
        let step = [];
        for n in 0..set.len() {
            let at = open[n];
            if at >= 100 { pile[at - 100] = set[n]; waste.pop(); step.push("w"); } else { pyramid[at] = set[n]; gone[at] = true; left -= 1; step.push("p" + at); }
        }
        way.push(step);
    }
    // What was never needed goes into the rest of the pile
    let rest = []; for set in sets { rest += set; }
    rest = shuffled(rest);
    for i in 0..24 { if pile[i] == -2 { pile[i] = rest.pop(); } }
    pile.reverse();
    #{ pyramid: pyramid, stock: pile, way: way }
}

// The place of the first card in a row.
fn first(row) { row * (row + 1) / 2 }

fn row_of(place) { let row = 0; while first(row + 1) <= place { row += 1; } row }

fn is_open(place) {
    if this.pyramid[place] < 0 { return false; }
    let row = row_of(place);
    row == 6 || (this.pyramid[place + row + 1] < 0 && this.pyramid[place + row + 2] < 0)
}

fn box(place) {
    let row = row_of(place);
    #{ x: 0.5 - (row + 1) * 0.0705 + (place - first(row)) * 0.141 + 0.0035, y: 0.015 + row * 0.092, w: 0.134, h: 0.187 }
}

// On a phone held sideways: the pyramid, and beside it the stars, the pile, and the hint
fn sideways() { [[0.005, 0.005, 0.99, 0.755], [0.72, 0.84, 0.24, 0.09], [0.325, 0.775, 0.35, 0.215], [0.04, 0.82, 0.24, 0.13]] }
fn spots() {
    let list = [];
    for place in 0..28 {
        if this.is_open(place) {
            let b = box(place);
            list.push(#{ id: "p" + place, x: b.x, y: b.y, w: b.w, h: b.h, label: card_name(this.pyramid[place]) + (if this.picked == "p" + place { ", chosen" } else { "" }) });
        }
    }
    if this.stock.len() > 0 || (this.passes > 1 && this.waste.len() > 0) { list.push(#{ id: "s", x: 0.34, y: 0.79, w: 0.134, h: 0.187, label: if this.stock.len() > 0 { "Pile, " + counted(this.stock.len(), "card") } else { "Turn the pile over" } }); }
    if this.waste.len() > 0 { list.push(#{ id: "w", x: 0.526, y: 0.79, w: 0.134, h: 0.187, label: card_name(this.waste[this.waste.len() - 1]) + (if this.picked == "w" { ", chosen" } else { "" }) }); }
    list.push(#{ id: "hint", x: 0.05, y: 0.83, w: 0.22, h: 0.11, label: "Hint" });
    list
}

fn worth(id) { (if id == "w" { this.waste[this.waste.len() - 1] } else { this.pyramid[parse_int(id.sub_string(1))] }) % 13 + 1 }

fn take(id) {
    let b = if id == "w" { #{ x: 0.526, y: 0.79, w: 0.134, h: 0.187 } } else { box(parse_int(id.sub_string(1))) };
    burst(b.x + b.w / 2, b.y + b.h / 2, "glow", 12);
    if id == "w" { this.waste.pop(); } else { this.pyramid[parse_int(id.sub_string(1))] = -1; this.taken += 1; }
}

// Two cards that go together now, or a king: one the deal was made with if it can be, or else any
fn pair() {
    let can = []; for spot in this.spots() { if spot.id != "s" && spot.id != "hint" { can.push(spot.id); } }
    if this.way != () { for step in this.way { if step != ["s"] { let all = true; let sum = 0; for id in step { if can.contains(id) { sum += this.worth(id); } else { all = false; break; } } if all && sum == 13 { return step; } } } }
    for a in 0..can.len() {
        if this.worth(can[a]) == 13 { return [can[a]]; }
        for b in a + 1..can.len() { if this.worth(can[a]) + this.worth(can[b]) == 13 { return [can[a], can[b]]; } }
    }
    []
}

fn on_key(key) { if key == "h" { this.on_spot("hint") } else { false } }

fn on_spot(id) {
    if id == "hint" {
        this.hint = this.pair();
        if this.hint.is_empty() { this.hint = ["s"]; }
        this.hints = (this.hints ?? 0) + 1;
        sound("move");
        return "keep";
    }
    this.hint = [];
    this.dealt = id == "s";
    if id == "s" {
        this.picked = "";
        this.run = 0;
        if this.stock.len() > 0 { this.waste.push(this.stock.pop()); } else {
            this.passes -= 1;
            while this.waste.len() > 0 { this.stock.push(this.waste.pop()); }
        }
        sound("deal");
        return true;
    }
    if this.worth(id) == 13 {
        this.take(id);
        this.picked = "";
        this.cheer(id);
        sound("home");
        return true;
    }
    if this.picked == id { this.picked = ""; return "keep"; }
    if this.picked != "" && this.worth(id) + this.worth(this.picked) == 13 {
        this.take(id);
        this.take(this.picked);
        this.picked = "";
        this.cheer(id);
        sound("home");
        return true;
    }
    // (Two that don't go together show what they make)
    if this.picked != "" {
        let sum = this.worth(id) + this.worth(this.picked);
        let b = if id == "w" { #{ x: 0.526, y: 0.79 } } else { box(parse_int(id.sub_string(1))) };
        rise("" + this.worth(this.picked) + " + " + this.worth(id) + " = " + sum, limit(b.x + 0.067, 0.2, 0.8), max(b.y, 0.1), 0.055, "glow");
    }
    this.picked = id;
    sound("move");
    "keep"
}

// Three or more without the pile
fn cheer(id) {
    this.run = (this.run ?? 0) + 1;
    if this.run < 3 { return; }
    let b = if id == "w" { #{ x: 0.526, y: 0.79 } } else { box(parse_int(id.sub_string(1))) };
    rise("" + this.run + " in a row!", limit(b.x + 0.067, 0.22, 0.78), max(b.y, 0.1), 0.06 + min(this.run, 8) * 0.004, "glow");
}

fn finished() {
    if demo() || this.taken < 28 { return false; }
    let used = setting("passes") - this.passes;
    #{ won: true, text: "The pyramid is gone, " + ["before the pile ran out. All 3 stars!", "on the second time through the pile. 2 stars!", "on the last time through the pile. 1 star!"][limit(used, 0, 2)] }
}

// Whether anything can still be taken without the pile.
fn can_pair() {
    let have = [];
    for spot in this.spots() { if spot.id != "s" && spot.id != "hint" { have.push(this.worth(spot.id)); } }
    for a in 0..have.len() {
        if have[a] == 13 { return true; }
        for b in a + 1..have.len() { if have[a] + have[b] == 13 { return true; } }
    }
    false
}

// What goes with a card, by what it's worth
fn needs(n) { let m = 13 - n; switch m { 1 => "an ace", 8 => "an 8", 11 => "a jack", 12 => "a queen", _ => "a " + m } }
fn status() {
    if this.picked != "" { return "That one is " + this.worth(this.picked) + ". It needs " + needs(this.worth(this.picked)) + "."; }
    if this.stock.len() == 0 && this.passes < 2 && !this.can_pair() { return "No pairs are left. Undo, or deal again."; }
    "Cards left: " + (28 - this.taken) + ". Pile: " + this.stock.len()
}

fn draw() {
    for place in 0..28 {
        if this.pyramid[place] < 0 { continue; }
        let b = box(place);
        lift(0.0);
        playing_card(this.pyramid[place], b.x, b.y, b.w, b.h);
        if !this.is_open(place) { plain_rect(b.x, b.y, b.w, b.h, 0.013, "shade"); }
        if this.hint != () && this.hint.contains("p" + place) { frame(b.x, b.y, b.w, b.h, 0.013, 0.01 + 0.005 * wave(1.4, 0), "glow"); }
        if this.picked == "p" + place { frame(b.x, b.y, b.w, b.h, 0.013, 0.014, "glow"); }
    }
    if this.stock.len() > 0 { card_back(0.34, 0.79, 0.134, 0.187); } else {
        dent(0.34, 0.79, 0.134, 0.187, 0.014, "slot");
        if this.passes > 1 { ring(0.373, 0.85, 0.067, 0.067, 0.01, "ink"); }
    }
    if this.waste.len() > 0 {
        if this.waste.len() > 1 { playing_card(this.waste[this.waste.len() - 2], 0.526, 0.79, 0.134, 0.187); }
        move_card(this.waste[this.waste.len() - 1], 0.526, 0.79, 0.134, 0.187, if this.dealt == true { 0.34 } else { 0.526 }, 0.79);
        if this.picked == "w" { frame(0.526, 0.79, 0.134, 0.187, 0.013, 0.014, "glow"); }
    } else { dent(0.526, 0.79, 0.134, 0.187, 0.014, "slot"); }
    if this.hint != () { for id in this.hint { if !id.starts_with("p") { frame(if id == "s" { 0.34 } else { 0.526 }, 0.79, 0.134, 0.187, 0.013, 0.01 + 0.005 * wave(1.4, 0), "glow"); } } }
    rect(0.05, 0.83, 0.22, 0.11, 0.04, "tool");
    text("Hint", 0.16, 0.888, 0.055, "tooltext");
    // The stars that clearing it now would give
    for i in 0..3 { sign("star", 0.73 + i * 0.075, 0.85, 0.07, 0.07, if i < this.passes { "glow" } else { "shade" }); }
    if demo() && this.taken == 28 {
        rect(0.08, 0.28, 0.84, 0.22, 0.05, "tool");
        text("The pyramid is gone!", 0.5, 0.36, 0.068, "tooltext");
        text("All 3 stars", 0.5, 0.44, 0.05, "glow");
    }
}

/* ---- A demo: it follows the way the deal was made, showing each choice before it takes it ---- */
fn on_frame(seconds) {
    if !demo() { return false; }
    // (From a fresh deal, whatever was on the table when Demo was pressed)
    if this.auto == () { this.demo_deal(); return true; }
    this.demo_turn(seconds);
    true
}

fn demo_deal() {
    let game = start(());
    game.auto = #{ t: 0.0, at: 0, stage: 0, hinted: false };
    this = game;
}

fn demo_turn(seconds) {
    this.auto.t += seconds;
    if this.taken == 28 {
        if this.auto.stage != 9 { this.auto.stage = 9; this.auto.t = 0.0; fireworks(["glow", "ink"], 0.4); sound("home"); }
        if this.auto.t > 4.0 { this.demo_deal(); }
        return;
    }
    let step = this.way[this.auto.at];
    let pile = step == ["s"];
    switch this.auto.stage {
        0 => {
            if this.auto.t < 0.45 { return; }
            this.auto.t = 0.0;
            if !this.auto.hinted && !pile {
                // Once a deal it asks for a hint, and takes what it points at
                this.on_spot("hint");
                this.hint = step; this.auto.hinted = true; this.auto.stage = 1;
            } else if step.len() == 2 {
                this.on_spot(step[0]); this.auto.stage = 2;
            } else {
                this.hint = step; this.auto.stage = 2;
            }
        }
        1 => {
            if this.auto.t < 1.1 { return; }
            this.auto.t = 0.0; this.auto.stage = if step.len() == 2 { 2 } else { 3 };
            if step.len() == 2 { this.on_spot(step[0]); }
        }
        _ => {
            if this.auto.t < (if pile { 0.35 } else { 0.7 }) { return; }
            this.auto.t = 0.0; this.auto.stage = 0;
            this.on_spot(step[step.len() - 1]);
            this.auto.at += 1;
        }
    }
}
