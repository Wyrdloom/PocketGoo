// Brick Splat: keep the ball up with the paddle and break every brick. `bricks` holds the hits each one still takes.

// A made wall, the same on its left as on its right. `r` counts from its top row, and `c` from its side to its middle.
fn make(plan) {
    let rows = level().rows + (if plan.shape == "full" { 0 } else { 1 });
    let turn = random(4);
    let some = [];
    for i in 0..rows * 4 { some.push(random() < 0.68); }
    let bricks = [];
    for r in 0..rows {
        let half = [];
        for c in 0..4 {
            let there = switch plan.shape {
                "checks" => (r + c + turn) % 2 == 0 || r == turn,
                "arch" => r < 2 || c < 2 - turn % 2 || (r < 3 && c < 3),
                "diamond" => abs(r - rows / 2) + (3 - c) < 4,
                "steps" => c >= r - 1 || c == 0 && turn > 1,
                "bowl" => 3 - c >= rows - 2 - r || c == 0,
                "stripes" => r % 3 != 1 || c % 2 == turn % 2,
                "posts" => c % 2 == turn % 2 || r == 0,
                "windows" => !((r == 1 || r == 3) && (c == 1 || c == 3 && turn > 1)),
                "scattered" => some[r * 4 + c],
                _ => true
            };
            half.push(if there { 1 } else { 0 });
        }
        let row = half;
        for c in 0..4 { row.push(half[3 - c]); }
        bricks.push(row);
    }
    // Some take two hits: a row's worth for each of the level's, in one of a few places
    let left = level().tough * 8;
    let from = random(3);
    for i in 0..rows {
        let r = switch from { 0 => i, 1 => rows - 1 - i, _ => (rows / 2 + i) % rows };
        for c in 0..4 { if left > 0 && bricks[r][c] == 1 { bricks[r][c] = 2; bricks[r][7 - c] = 2; left -= 2; } }
    }
    let count = 0;
    for row in bricks { for b in row { if b > 0 { count += 1; } } }
    if count < level().rows * 5 { return (); }
    #{ bricks: bricks }
}

// Every new game has a wall of its own.
fn start(puzzle) {
    let bricks = make_level(1, puzzle.seed).bricks;
    let all = 0;
    for row in bricks { for b in row { if b > 0 { all += 1; } } }
    #{ bricks: bricks, all: all, paddle: 0.5, ball: #{ x: 0.5, y: 1.1, dx: 0.0, dy: 0.0 }, held: true, lives: setting("lives"), broken: 0 }
}

fn size() { 0.022 }

fn half() { level().paddle / 2 }

fn launch() {
    if !this.held { return; }
    this.held = false;
    this.ball.dx = (random() - 0.5) * 0.5;
    this.ball.dy = -level().speed;
}

fn on_press(x, y) { this.paddle = limit(x, this.half(), 1.0 - this.half()); true }

fn on_move(x, y) { this.on_press(x, y) }

fn on_release(x, y) { this.launch(); true }

fn on_key(key) { if key == " " || key == "Enter" || key == "ArrowUp" { this.launch(); return true; } false }

fn on_frame(seconds) {
    let way = (if held("ArrowRight") { 1.0 } else { 0.0 }) - (if held("ArrowLeft") { 1.0 } else { 0.0 });
    this.paddle = limit(this.paddle + way * seconds * 1.3, this.half(), 1.0 - this.half());
    if this.held {
        this.ball.x = this.paddle;
        this.ball.y = 1.14 - size();
        return true;
    }
    for part in 0..3 { this.step(seconds / 3); if this.held { break; } }
    true
}

fn step(seconds) {
    let r = size();
    let ball = this.ball;
    ball.x += ball.dx * seconds;
    ball.y += ball.dy * seconds;
    if ball.x < r && ball.dx < 0.0 { ball.dx = -ball.dx; sound("wall"); }
    if ball.x > 1.0 - r && ball.dx > 0.0 { ball.dx = -ball.dx; sound("wall"); }
    if ball.y < r && ball.dy < 0.0 { ball.dy = -ball.dy; sound("wall"); }
    // Where it lands on the paddle is the way it goes.
    if ball.dy > 0.0 && ball.y > 1.14 - r && ball.y < 1.19 && abs(ball.x - this.paddle) < this.half() + r {
        let lean = limit((ball.x - this.paddle) / this.half(), -1.0, 1.0) * 1.05;
        let speed = min(level().speed * (1.0 + this.broken * 0.008), level().speed * 1.5);
        ball.dx = sin(lean) * speed;
        ball.dy = -cos(lean) * speed;
        sound("paddle");
    }
    let row = ((ball.y - 0.1) / 0.06).floor().to_int();
    for y in max(row - 1, 0)..min(row + 2, this.bricks.len()) {
        for x in 0..8 {
            if this.bricks[y][x] == 0 { continue; }
            let left = 0.02 + x * 0.12;
            let top = 0.1 + y * 0.06;
            let dx = ball.x - limit(ball.x, left, left + 0.12);
            let dy = ball.y - limit(ball.y, top, top + 0.06);
            if dx * dx + dy * dy > r * r { continue; }
            // Off its side, or its top or bottom, whichever it's more past.
            if abs(dx) > abs(dy) { if dx * ball.dx < 0.0 { ball.dx = -ball.dx; } } else if dy * ball.dy < 0.0 || dy == 0.0 { ball.dy = -ball.dy; }
            this.bricks[y][x] -= 1;
            if this.bricks[y][x] == 0 { this.broken += 1; }
            if this.bricks[y][x] == 0 { burst(left + 0.06, top + 0.03, ["goo1", "goo2", "goo3", "goo4", "goo5", "goo6"][y % 6], 9); } else { shake(0.25); }
            sound("brick");
            this.ball = ball;
            return;
        }
    }
    if ball.y > 1.35 {
        this.lives -= 1;
        this.held = true;
        ball.dx = 0.0;
        ball.dy = 0.0;
        shake(0.7);
        sound("miss");
    }
    this.ball = ball;
}

fn score() { this.broken * 10 }

fn finished() {
    if this.lives == 0 { return "Out of balls."; }
    this.broken == this.all
}

fn status() { "Balls: " + this.lives + (if this.held { ". Tap to serve" } else { "" }) }

fn draw() {
    // (The sides and top that it bounces off, which a wide screen would hide)
    tube([[-0.016, 4], [-0.016, -0.016], [1.016, -0.016], [1.016, 4]], 0.024, fade("#b9c4ff", 0.6));
    // Goo bubbles hanging in the air, faint enough that the ball always stands out
    let far = [[0.14, 0.62, 0.15], [0.83, 0.5, 0.11], [0.62, 0.78, 0.19], [0.3, 0.9, 0.09], [0.9, 0.95, 0.13]];
    for i in 0..far.len() {
        let b = far[i];
        oval(b[0] - b[2] / 2 + 0.012 * wave(0.4, i * 1.7), b[1] - b[2] / 2 + 0.02 * wave(0.55, i * 2.3), b[2], b[2], fade("#b9c4ff", 0.13));
    }
    let colors = ["goo1", "goo2", "goo3", "goo4", "goo5", "goo6"];
    for y in 0..this.bricks.len() {
        for x in 0..8 {
            if this.bricks[y][x] == 0 { continue; }
            // Tough ones are stone until the first hit, and goo inside.
            if this.bricks[y][x] > 1 { rect(0.024 + x * 0.12, 0.104 + y * 0.06, 0.112, 0.052, 0.012, "tough"); } else { pool(0.023 + x * 0.12, 0.103 + y * 0.06, 0.114, 0.054, 0.02, colors[y % 6]); }
        }
    }
    tube([[this.paddle - this.half() + 0.0225, 1.1625], [this.paddle + this.half() - 0.0225, 1.1625]], 0.045, "paddle");
    // The balls still to come wait in the goo that swallows a missed one
    for i in 0..this.lives - 1 {
        goo(#{ name: "wait" + i, x: 0.05 + i * 0.1, y: 1.195 + 0.006 * wave(1.1, i * 1.9), size: 0.08, color: "ball" });
    }
    pool(-0.02, 1.245 + 0.004 * wave(0.7, 0.0), 1.04, 3.0, 0.03, fade("#b06cf0", 0.72));
    let mood = if this.lives == 0 { "dizzy" } else if this.ball.dy > 0 && this.ball.y > 0.95 && abs(this.ball.x - this.paddle) > this.half() { "worried" } else { "" };
    goo(#{ name: "ball", x: this.ball.x - size() * 1.3, y: this.ball.y - size() * 1.3, size: size() * 2.6, color: "ball", mood: mood, foot: 0, loose: 0.4 });
}
