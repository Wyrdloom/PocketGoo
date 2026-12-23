// Echo: watch the pattern, then repeat it. It gets one longer each round.
// `pattern` is the pads in order, and `at` how far along it's being shown or repeated.

fn start(puzzle) { #{ pattern: [random(4)], at: 0, showing: true, wait: 0.7, lit: -1, light: 0.0, over: false } }

fn pads() { [[0.02, 0.02], [0.51, 0.02], [0.02, 0.51], [0.51, 0.51]] }

fn names() { ["Circle", "Star", "Heart", "Leaf"] }

fn spots() {
    let list = [];
    for i in 0..4 { list.push(#{ id: "" + i, x: pads()[i][0], y: pads()[i][1], w: 0.47, h: 0.47, label: names()[i] }); }
    list
}

fn pace() { max(0.55 - this.pattern.len() * 0.02, 0.25) }

fn light_up(i, time) { this.lit = i; this.light = time; sound("pad" + (i + 1)); }

fn on_spot(id) {
    if this.showing || this.over { return false; }
    let i = parse_int(id);
    if this.pattern[this.at] != i {
        this.over = true;
        this.lit = this.pattern[this.at];
        this.light = 1.0;
        shake(0.8);
        sound("wrong");
        return true;
    }
    this.light_up(i, 0.25);
    this.at += 1;
    if this.at == this.pattern.len() {
        this.pattern.push(random(4));
        this.at = 0;
        this.showing = true;
        this.wait = 1.0;
    }
    true
}

fn on_key(key) { if ["1", "2", "3", "4"].contains(key) { this.on_spot("" + (parse_int(key) - 1)); true } else { false } }

fn on_frame(seconds) {
    if this.light > 0.0 { this.light -= seconds; if this.light <= 0.0 { this.lit = -1; } }
    if this.over { return this.light > 0.0; }
    if this.showing {
        this.wait -= seconds;
        if this.wait <= 0.0 {
            if this.at == this.pattern.len() { this.showing = false; this.at = 0; } else {
                this.light_up(this.pattern[this.at], this.pace() * 0.75);
                this.at += 1;
                this.wait = this.pace();
            }
        }
    }
    this.showing || this.light > 0.0
}

fn score() { this.pattern.len() - 1 }

fn finished() { if this.over { "It was " + names()[this.pattern[this.at]].to_lower() + ". You repeated " + this.score() + "." } else { false } }

fn status() { if this.over { "" } else if this.showing { "Watch and listen" } else { "Your turn: " + this.at + " of " + this.pattern.len() } }

fn draw() {
    let colors = ["pad1", "pad2", "pad3", "pad4"];
    let shapes = ["circle", "star", "heart", "leaf"];
    for i in 0..4 {
        let p = pads()[i];
        let on = this.lit == i;
        if on { glow(p[0] - 0.01, p[1] - 0.01, 0.49, 0.49, 0.05, colors[i]); }
        rect(p[0], p[1], 0.47, 0.47, 0.05, if on { mix(colors[i], "#ffffff", 0.55) } else { colors[i] });
        let size = glide("pad" + i, if on { 0.27 } else { 0.2 });
        picture(shapes[i], p[0] + 0.235 - size / 2, p[1] + 0.235 - size / 2, size, size, if on { "ink" } else { "#ffffffcc" });
    }
}
