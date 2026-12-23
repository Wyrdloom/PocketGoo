// Stack Up: drop each swinging block on the one below. What hangs over is cut off.
// `blocks` is the tower from the bottom, each with its left side and width. `falling` is the piece cut off last.

fn start(puzzle) {
    #{ blocks: [#{ x: 0.25, w: 0.5 }], x: 0.0, w: 0.5, way: 1.0, view: 0.0, falling: (), perfect: 0, over: false }
}

fn tall() { 0.075 }

fn speed() { min(0.45 + this.blocks.len() * 0.018, 1.15) }

fn drop() {
    if this.over { return false; }
    let on = this.blocks[this.blocks.len() - 1];
    let left = max(this.x, on.x);
    let right = min(this.x + this.w, on.x + on.w);
    let y = this.blocks.len();
    if right - left <= 0.005 {
        this.falling = #{ x: this.x, w: this.w, y: y, down: 0.0, speed: 0.0, n: y };
        this.over = true;
        sound("miss");
        return true;
    }
    // Close enough is a perfect drop, which loses nothing, and three in a row grow the block back a little.
    if abs(this.x - on.x) < setting("close") {
        this.perfect += 1;
        this.x = on.x;
        this.w = on.w;
        if this.perfect % 3 == 0 {
            this.w = min(this.w + 0.04, 0.5);
            this.x = limit(this.x - 0.02, 0.0, 1.0 - this.w);
        }
        sound("perfect");
    } else {
        this.perfect = 0;
        let cut = if this.x < on.x { #{ x: this.x, w: on.x - this.x } } else { #{ x: right, w: this.x + this.w - right } };
        this.falling = #{ x: cut.x, w: cut.w, y: y, down: 0.0, speed: 0.0, n: y };
        this.x = left;
        this.w = right - left;
        sound("drop");
    }
    this.blocks.push(#{ x: this.x, w: this.w });
    // The next one comes from the other side.
    this.way = -this.way;
    this.x = if this.way > 0.0 { -this.w * 0.5 } else { 1.0 - this.w * 0.5 };
    true
}

fn on_press(x, y) { this.drop() }

fn on_key(key) { if key == " " || key == "Enter" || key == "ArrowDown" { this.drop() } else { false } }

fn on_frame(seconds) {
    if this.falling != () {
        this.falling.speed += seconds * 4.0;
        this.falling.down += this.falling.speed * seconds;
        if this.falling.down > 1.4 { this.falling = (); }
    }
    let want = max((this.blocks.len() - 7) * tall(), 0.0);
    this.view += (want - this.view) * min(seconds * 6.0, 1.0);
    if this.over { return this.falling != (); }
    this.x += this.speed() * this.way * seconds;
    if this.x + this.w * 0.5 > 1.0 && this.way > 0.0 { this.way = -1.0; }
    if this.x + this.w * 0.5 < 0.0 && this.way < 0.0 { this.way = 1.0; }
    true
}

fn score() { this.blocks.len() - 1 }

fn finished() { if this.over { "Down it comes. You stacked " + this.score() + "." } else { false } }

fn status() { if this.perfect > 1 { "Perfect, " + this.perfect + " in a row!" } else if this.perfect == 1 { "Perfect!" } else { "" } }

fn block(x, w, y, n) {
    let colors = ["goo1", "goo2", "goo3", "goo4", "goo5", "goo6"];
    rect(x, y, w, tall(), min(0.015, w / 2), colors[n % 6]);
}

fn draw() {
    let ground = 1.18 + this.view;
    rect(-0.02, ground + tall(), 1.04, 0.3, "ground");
    let from = max((this.view / tall()).to_int() - 2, 0);
    for n in from..this.blocks.len() { block(this.blocks[n].x, this.blocks[n].w, ground - n * tall(), n); }
    if this.falling != () { block(this.falling.x, this.falling.w, ground - this.falling.y * tall() + this.falling.down, this.falling.n); }
    if !this.over { block(this.x, this.w, ground - this.blocks.len() * tall(), this.blocks.len()); }
}
