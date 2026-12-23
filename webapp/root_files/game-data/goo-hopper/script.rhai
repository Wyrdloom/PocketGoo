// Goo Hopper: hop from ledge to ledge. Everything is in the view's units, and `far` is how far the blob has come.

fn start(puzzle) {
    let game = #{ far: 0.0, y: 0.7, up: 0.0, hops: 0, ledges: [#{ x: -0.3, w: 1.5, y: 0.8 }], over: false, squash: 0.0 };
    game.build();
    game
}

fn speed() { min(setting("speed") + this.far * 0.012, setting("fastest")) }

// Adds ledges ahead, each within reach of the one before.
fn build() {
    loop {
        let last = this.ledges[this.ledges.len() - 1];
        if last.x + last.w > this.far + 2.2 { break; }
        let hard = min(this.far / 40.0, 1.0);
        let gap = this.speed() * (0.3 + random() * (0.25 + hard * 0.3));
        let y = limit(last.y + (random() - 0.5) * 0.3, 0.5, 0.95);
        this.ledges.push(#{ x: last.x + last.w + gap, w: 0.75 - hard * 0.35 + random() * 0.3, y: y });
    }
    while this.ledges[0].x + this.ledges[0].w < this.far - 0.5 { this.ledges.remove(0); }
}

fn hop() {
    if this.over || this.hops > 1 { return false; }
    this.up = -setting("hop");
    this.hops += 1;
    this.squash = 1.0;
    burst(0.25, this.y + 0.05, if this.hops == 1 { "grass" } else { "#ffffff" }, 6);
    sound(if this.hops == 1 { "hop" } else { "again" });
    true
}

fn on_press(x, y) { this.hop() }

fn on_key(key) { if key == " " || key == "ArrowUp" || key == "Enter" { this.hop() } else { false } }

fn on_frame(seconds) {
    if this.over { return false; }
    this.far += this.speed() * seconds;
    let was = this.y;
    this.up += setting("gravity") * seconds;
    this.y += this.up * seconds;
    this.squash = max(this.squash - seconds * 5.0, 0.0);
    // The blob is always this far across, and its middle has to be over a ledge to land.
    let at = this.far + 0.25;
    for ledge in this.ledges {
        if at > ledge.x - 0.03 && at < ledge.x + ledge.w + 0.03 && was <= ledge.y + 0.015 && this.y >= ledge.y && this.up > 0.0 {
            if this.up > 0.4 { this.squash = 0.6; }
            this.y = ledge.y;
            this.up = 0.0;
            this.hops = 0;
        }
    }
    // Walking off a ledge uses up the first hop.
    if this.hops == 0 && this.up > 0.12 { this.hops = 1; }
    if this.y > 1.35 { this.over = true; shake(0.8); sound("splat"); }
    this.build();
    true
}

fn score() { (this.far * 5.0).to_int() }

fn finished() { if this.over { "Splat! You hopped " + this.score() + " meters." } else { false } }

fn status() { if this.far < 0.6 { "Tap to hop. Tap again in the air to hop higher." } else { "" } }

fn draw() {
    for i in 0..4 {
        let x = i * 0.45 - (this.far * 0.15) % 0.45;
        plain_oval(x - 0.35, 0.85 + (i % 2) * 0.05, 0.75, 0.7, "hill");
    }
    for ledge in this.ledges {
        let x = ledge.x - this.far;
        if x > 1.05 { continue; }
        rect(x, ledge.y + 0.055, ledge.w, 1.4 - ledge.y, 0.03, "dirt");
        rect(x - 0.01, ledge.y + 0.05, ledge.w + 0.02, 0.055, 0.025, "grass");
    }
    let wide = 0.12 * (1.0 + (if this.hops == 0 { this.squash * 0.25 } else { -this.squash * 0.15 }));
    let high = 0.0144 / wide;
    picture("goo", 0.25 - wide / 2, this.y + 0.055 - high, wide, high, "goo", limit(this.up * 12.0, -20.0, 20.0));
}
