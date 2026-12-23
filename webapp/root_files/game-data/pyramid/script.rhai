// Pyramid: take away pairs of cards that add up to 13. `pyramid` is the 28 cards by row, -1 once they're gone.
// `picked` is the id of the card chosen, `p` and its place, or `w` for the pile's.

fn start(puzzle) {
    let cards = deck();
    let pyramid = [];
    for i in 0..28 { pyramid.push(cards.pop()); }
    #{ pyramid: pyramid, stock: cards, waste: [], passes: setting("passes"), picked: "", taken: 0 }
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

fn spots() {
    let list = [];
    for place in 0..28 {
        if this.is_open(place) {
            let b = box(place);
            list.push(#{ id: "p" + place, x: b.x, y: b.y, w: b.w, h: b.h, label: card_name(this.pyramid[place]) + (if this.picked == "p" + place { ", chosen" } else { "" }) });
        }
    }
    if this.stock.len() > 0 || (this.passes > 1 && this.waste.len() > 0) { list.push(#{ id: "s", x: 0.34, y: 0.79, w: 0.134, h: 0.187, label: if this.stock.len() > 0 { "Pile, " + this.stock.len() + " cards" } else { "Turn the pile over" } }); }
    if this.waste.len() > 0 { list.push(#{ id: "w", x: 0.526, y: 0.79, w: 0.134, h: 0.187, label: card_name(this.waste[this.waste.len() - 1]) + (if this.picked == "w" { ", chosen" } else { "" }) }); }
    list
}

fn worth(id) { (if id == "w" { this.waste[this.waste.len() - 1] } else { this.pyramid[parse_int(id.sub_string(1))] }) % 13 + 1 }

fn take(id) {
    let b = if id == "w" { #{ x: 0.526, y: 0.79, w: 0.134, h: 0.187 } } else { box(parse_int(id.sub_string(1))) };
    burst(b.x + b.w / 2, b.y + b.h / 2, "glow", 12);
    if id == "w" { this.waste.pop(); } else { this.pyramid[parse_int(id.sub_string(1))] = -1; this.taken += 1; }
}

fn on_spot(id) {
    this.dealt = id == "s";
    if id == "s" {
        this.picked = "";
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
        sound("home");
        return true;
    }
    if this.picked == id { this.picked = ""; return "keep"; }
    if this.picked != "" && this.worth(id) + this.worth(this.picked) == 13 {
        this.take(id);
        this.take(this.picked);
        this.picked = "";
        sound("home");
        return true;
    }
    this.picked = id;
    sound("move");
    "keep"
}

fn finished() { this.taken == 28 }

// Whether anything can still be taken without the pile.
fn can_pair() {
    let have = [];
    for spot in this.spots() { if spot.id != "s" { have.push(this.worth(spot.id)); } }
    for a in 0..have.len() {
        if have[a] == 13 { return true; }
        for b in a + 1..have.len() { if have[a] + have[b] == 13 { return true; } }
    }
    false
}

fn status() {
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
}
