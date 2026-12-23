// Odd One Out: one blob is a little different. `odd` is which, and `kind` how it differs.

fn start(puzzle) {
    let game = #{ round: 0, left: 10.0, odd: 0, across: 2, kind: 0, color: 0, wrong: -1, over: false };
    game.deal();
    game
}

fn deal() {
    this.round += 1;
    this.across = min(2 + this.round / 3, 6);
    this.odd = random(this.across * this.across);
    this.kind = random(5);
    this.color = random(5);
    this.wrong = -1;
    // Less time as it goes, though never less than anyone needs.
    this.left = min(this.left + 1.5, max(10.0 - this.round * 0.25, 4.0));
}

fn box(i) { spot_box(i, this.across) }

fn spot_box(i, across) {
    let size = 0.94 / across;
    #{ x: 0.03 + (i % across) * size, y: 0.09 + (i / across) * size, w: size, h: size }
}

fn spots() {
    let list = [];
    for i in 0..this.across * this.across {
        let b = this.box(i);
        list.push(#{ id: "" + i, x: b.x, y: b.y, w: b.w, h: b.h, label: if i == this.odd { ["Paler blob", "Smaller blob", "Tilted blob", "Blob with one eye", "Sad blob"][this.kind] } else { "Blob" } });
    }
    list
}

fn on_spot(id) {
    if this.over { return false; }
    let i = parse_int(id);
    if i == this.odd { let b = spot_box(i, this.across); burst(b.x + b.w / 2, b.y + b.h / 2, "goo" + (this.color + 1), 24); sound("right"); this.deal(); } else {
        this.wrong = i;
        this.left = max(this.left - 2.0, 0.0);
        shake(0.5);
        sound("wrong");
    }
    true
}

fn on_frame(seconds) {
    if this.over { return false; }
    this.left -= seconds;
    if this.left <= 0.0 { this.over = true; sound("end"); }
    true
}

fn score() { this.round - 1 }

fn finished() { if this.over { "Time's up! You found " + this.score() + "." } else { false } }

fn draw() {
    let colors = ["goo1", "goo2", "goo3", "goo4", "goo5"];
    rect(0.03, 0.02, 0.94, 0.045, 0.02, "track");
    if this.left > 0.2 { rect(0.03, 0.02, 0.94 * this.left / 11.5, 0.045, 0.02, if this.left < 3.0 { "low" } else { "time" }); }
    for i in 0..this.across * this.across {
        let b = this.box(i);
        let odd = i == this.odd;
        // The differences shrink as the rounds go by.
        let much = max(1.0 - this.round * 0.03, 0.4);
        let size = b.w * (if odd && this.kind == 1 { 0.84 - 0.2 * much } else { 0.84 });
        size *= grow("r" + this.round + "-" + i);
        let color = colors[this.color];
        if odd && this.kind == 0 { color = mix(color, "#ffffff", 0.18 + 0.3 * much); }
        // (None has a name, so none blinks or sways, which would look like the odd one)
        goo(#{ x: b.x + (b.w - size) / 2, y: b.y + (b.h - size) / 2, size: size, color: color, turn: if odd && this.kind == 2 { 14 + 22 * much } else { 0 }, eyes: if odd && this.kind == 3 { "one" } else { "round" }, mood: if odd && this.kind == 4 { "sad" } else if !this.over { "" } else if odd { "joy" } else { "sleepy" } });
        if this.wrong == i { line(b.x + b.w * 0.15, b.y + b.h * 0.15, b.x + b.w * 0.85, b.y + b.h * 0.85, 0.014, "ink"); }
        if this.over && odd {
            let g = b.w * 0.02 * wave(3.0, 0.0);
            ring(b.x - g, b.y - g, b.w + g * 2.0, b.h + g * 2.0, 0.022, "found");
            sign("star", b.x + b.w * 0.76, b.y - b.h * 0.02, b.w * 0.24, b.h * 0.24, "found", 14.0 * wave(1.5, 1.0));
        }
    }
}
