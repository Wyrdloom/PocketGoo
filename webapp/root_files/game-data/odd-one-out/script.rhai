// Odd One Out: one blob is a little different. `odds` is which still have to be found, `kinds` how each differs, and `odd`
// the first of them. Every sixth round is a party, with three to find. Later crowds come in mixed colors, or never stand
// still. `run` is how many in a row were found without a wrong tap: from five on, each counts twice.

fn start(puzzle) {
    let game = #{ round: 0, left: 10.0, odd: 0, odds: [], kinds: #{}, across: 2, color: 0, crowd: "", wrong: -1, points: 0, found: 0, run: 0, slow: 0.0, over: false };
    game.deal();
    game
}

fn deal() {
    this.round += 1;
    let party = this.round % 6 == 0;
    this.across = min(2 + this.round / 3, 6);
    let all = this.across * this.across;
    this.crowd = if this.round < 8 || party { "" } else { ["", "mixed", "moving"][this.round % 3] };
    // New ways to differ come in as the rounds go by
    let ways = min(4 + this.round / 3, 8);
    this.odds = [];
    this.kinds = #{};
    let from = random(ways);
    for n in 0..if party { 3 } else { 1 } {
        let i = random(all);
        while this.odds.contains(i) { i = (i + 1) % all; }
        let kind = (from + n * 3) % ways;
        // (In a crowd of mixed colors a paler one can't be told)
        if kind == 0 && this.crowd == "mixed" { kind = 1; }
        this.odds.push(i);
        this.kinds["" + i] = kind;
    }
    this.odd = this.odds[0];
    this.color = random(5);
    this.wrong = -1;
    this.slow = 0.0;
    // Less time as it goes, though never less than anyone needs.
    this.left = min(this.left + if party { 5.0 } else { 1.5 }, if party { 12.0 } else { max(10.0 - this.round * 0.2, 5.0) });
}

fn spot_box(i, across) {
    let size = 0.94 / across;
    #{ x: 0.03 + (i % across) * size, y: 0.13 + (i / across) * size, w: size, h: size }
}

fn spots() {
    let says = ["Paler blob", "Smaller blob", "Tilted blob", "Blob with one eye", "Sad blob", "Blob with a bow", "Blob looking up", "Sleepy blob"];
    let list = [];
    for i in 0..this.across * this.across {
        let b = spot_box(i, this.across);
        list.push(#{ id: "" + i, x: b.x, y: b.y, w: b.w, h: b.h, label: if this.odds.contains(i) { says[this.kinds["" + i]] } else { "Blob" } });
    }
    list
}

fn on_spot(id) {
    if this.over { return false; }
    let i = parse_int(id);
    let b = spot_box(i, this.across);
    if this.odds.contains(i) {
        this.odds.remove(this.odds.index_of(i));
        this.found += 1;
        this.run += 1;
        let worth = if this.run > 5 { 2 } else { 1 };
        this.points += worth;
        let quick = this.slow < 1.6;
        if quick { this.left += 0.4; }
        burst(b.x + b.w / 2, b.y + b.h / 2, "goo" + (this.color + 1), if quick { 34 } else { 20 });
        rise((if quick { "Quick! " } else { "" }) + "+" + worth, limit(b.x + b.w / 2, 0.2, 0.8), max(b.y, 0.16), if quick { 0.075 } else { 0.06 }, "ink");
        if this.run == 6 { rise("On a roll: x2", 0.5, 0.55, 0.11, "ink"); sound("roll"); } else { sound("right" + min((this.run - 1) % 6 + 1, 6)); }
        this.slow = 0.0;
        if this.odds.is_empty() { this.deal(); } else { this.odd = this.odds[0]; }
    } else {
        // (One that was found already is no mistake)
        if ("" + i) in this.kinds { return false; }
        this.wrong = i;
        this.run = 0;
        this.left = max(this.left - 2.0, 0.0);
        rise("-2 seconds", limit(b.x + b.w / 2, 0.22, 0.78), max(b.y, 0.16), 0.06, "ink");
        shake(0.5);
        sound("wrong");
    }
    true
}

fn on_frame(seconds) {
    if demo() { this.demo_frame(seconds); }
    if this.over { return false; }
    if !demo() || this.auto.say == "" { this.left -= seconds; }
    this.slow += seconds;
    if this.left <= 0.0 { this.over = true; sound("end"); }
    true
}

fn score() { this.points }

fn finished() { if this.over { "Time's up! You found " + this.found + "." } else { false } }

fn status() { if this.over { "" } else if this.round % 6 == 0 { "Party! " + this.odds.len() + " to find" } else { "Round " + this.round } }

fn draw() {
    let colors = ["goo1", "goo2", "goo3", "goo4", "goo5"];
    rect(0.03, 0.02, 0.62, 0.05, 0.025, "track");
    if this.left > 0.2 { rect(0.03, 0.02, 0.62 * min(this.left / 11.5, 1.0), 0.05, 0.025, if this.left < 3.0 { "low" } else { "time" }); }
    // The run: five stars to fill, and then every one counts twice
    if this.run > 5 { let g = 0.004 * wave(2.0, 0.0); rect(0.68 - g, 0.012 - g, 0.29 + g * 2.0, 0.066 + g * 2.0, 0.033, "found"); text("x2  run " + this.run, 0.825, 0.047, 0.042, "ink"); } else {
        for i in 0..5 { sign("star", 0.69 + i * 0.056, 0.02, 0.05, 0.05, if i < this.run { "found" } else { "track" }); }
    }
    let party = this.round % 6 == 0;
    if party { let words = if this.odds.len() == 1 { "Party! One more" } else { "Party! Find all " + this.odds.len() }; rect(0.28, 0.078, 0.44, 0.052, 0.026, "found"); text(words, 0.5, 0.105, 0.04, "ink"); }
    // The differences shrink as the rounds go by.
    let much = max(1.0 - this.round * 0.025, 0.4);
    for i in 0..this.across * this.across {
        let b = spot_box(i, this.across);
        let odd = this.odds.contains(i);
        let kind = if odd { this.kinds["" + i] } else { -1 };
        let done = !odd && ("" + i) in this.kinds;
        let size = b.w * (if kind == 1 { 0.84 - 0.2 * much } else { 0.84 });
        size *= grow("r" + this.round + "-" + i);
        let color = colors[if this.crowd == "mixed" { (i * 7 + i / this.across + this.color) % 5 } else { this.color }];
        if kind == 0 { color = mix(color, "#ffffff", 0.18 + 0.3 * much); }
        let x = b.x + (b.w - size) / 2;
        let y = b.y + (b.h - size) / 2;
        if this.crowd == "moving" && !this.over { x += b.w * 0.07 * wave(0.5, i * 1.7); y += b.h * 0.07 * wave(0.4, i * 2.9 + 1.0); }
        let mood = if done { "joy" } else if kind == 4 { "sad" } else if kind == 7 { "sleepy" } else if !this.over { "" } else if odd { "joy" } else { "sleepy" };
        // (None has a name, so none blinks or sways, which would look like the odd one)
        let how = #{ x: x, y: y, size: size, color: color, turn: if kind == 2 { 14 + 22 * much } else { 0 }, eyes: if kind == 3 { "one" } else { "round" }, mood: mood };
        if kind == 6 { how.look_y = -1.0; how.look_x = 0.0; }
        goo_wearing(how, if kind == 5 || done { ["bow"] } else { [] });
        if this.wrong == i { line(b.x + b.w * 0.15, b.y + b.h * 0.15, b.x + b.w * 0.85, b.y + b.h * 0.85, 0.014, "ink"); }
        if this.over && odd {
            let g = b.w * 0.02 * wave(3.0, 0.0);
            ring(b.x - g, b.y - g, b.w + g * 2.0, b.h + g * 2.0, 0.022, "found");
            sign("star", b.x + b.w * 0.76, b.y - b.h * 0.02, b.w * 0.24, b.h * 0.24, "found", 14.0 * wave(1.5, 1.0));
        }
    }
    if demo() { this.demo_marks(); }
}

/* ---- A demo ---- */
fn demo_frame(seconds) {
    if this.demo_waits(seconds) { return; }
    if this.round > 30 { this.demo_ends("30 rounds, " + counted(this.points, "point") + "!"); return; }
    if this.auto.aim != this.odd { this.demo_aims(this.odd, 0.55 + random() * 0.35); return; }
    this.on_spot("" + this.odd);
    this.demo_aims((), 0.4);
}
// What it's about to press, and how it went
fn demo_marks() {
    let i = if this.auto == () { () } else { this.auto.aim };
    if i != () { let c = spot_box(i, this.across); this.demo_ring(c.x + c.w * 0.03, c.y + c.h * 0.03, c.w * 0.94, c.h * 0.94, c.w * 0.3); }
    this.demo_banner(0.52);
}
