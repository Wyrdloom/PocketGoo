// Brick Splat: keep the balls up with the paddle and break the wall. A wall is rows of eight letters in `content.walls`:
//   1 a goo brick   2 stone, which takes two hits   # rock, which never breaks   g one with a gift in it
//   * one that bursts and takes its neighbors along   f a friend asleep, who joins in as another ball   . nothing
// `slide` lists the rows that go from side to side, `boss` is how many hits the grumpy one below the wall takes, and `speed`
// is the ball's. In `cells` the letters are numbers: 0 nothing, 1, 2, 3 rock, 4 gift, 5 bursting, 6 a friend.

fn theme() { #{ button: "button", panel: "#fffffff2", ink: "#2b2340", shade: "#17143fd0", path: "#b9c4ff", closed: "#6b67a8" } }
fn journey() { #{ pages: ["The Goo Garden", "The Stone Shelf", "The Rock Pools", "The King's Wall"], each: 6, names: "walls", called: "Wall", wild: "Wild Wall", more: "Wild Walls" } }

fn top() { 0.145 }
fn paddle_y() { 1.32 }
fn low() { 1.52 }
fn size() { 0.022 }
fn balls_each() { 3 }

fn start(puzzle) {
    let game = #{ trek: new_trek(), diary: new_diary(), cells: [], slide: [], speed: 0.8, paddle: 0.5, balls: [], held: true, lives: 3, lost: 0, went_on: false, phase: "play", wait: 0.0, time: 0.0, gifts: [], last_gift: "", wide: 0.0, big: 0.0, slow: 0.0, small: 0.0, net: false, run: 0, best_run: 0, dull: 0, boss: (), blobs: [], won: 0, serves: 0 };
    game.trek.screen = "play";
    game.begin(1);
    game
}

fn begin(n) {
    let wall = if n == 0 { make_level(trek_last() + 6, today()) } else { make_level(n) };
    this.cells = [];
    for row in wall.rows { let cells = []; for letter in row.to_chars() { cells.push(switch letter { '1' => 1, '2' => 2, '#' => 3, 'g' => 4, '*' => 5, 'f' => 6, _ => 0 }); } this.cells.push(cells); }
    this.slide = wall.slide ?? [];
    // (The later the wall, the livelier the ball)
    this.speed = wall.speed * (1.0 + limit((n - 4) / 20.0, 0.0, 1.0) * 0.25);
    let hits = wall.boss ?? 0;
    this.boss = if hits > 0 { #{ x: 0.5, y: top() + this.cells.len() * 0.06 + 0.135, hits: hits, most: hits, hurt: 0.0, throws: 2.5, at: 0.0, act: "", left: 0.0, step: 0, mended: 0, to: 0.5 } } else { () };
    // (From the thirteenth wall on, a small grumpy one looks in on the walls that have no big one)
    this.imp_in = if n > 12 && hits == 0 { 3.5 } else { -1.0 }; this.stuck = 0.0;
    this.paddle = 0.5; this.lives = balls_each(); this.lost = 0; this.went_on = false; this.phase = "play"; this.wait = 0.0; this.time = 0.0;
    this.gifts = []; this.last_gift = ""; this.wide = 0.0; this.big = 0.0; this.slow = 0.0; this.small = 0.0; this.net = false; this.blobs = [];
    this.run = 0; this.best_run = 0; this.dull = 0; this.won = 0;
    this.hold_ball();
}

/* ---- Made walls ---- */

// A made wall, the same on its left as on its right. `r` counts from its top row, and `c` from its side to its middle.
fn make(plan) {
    let hard = plan.hard;
    let count = 4 + (hard * 2.5).round().to_int() + random(2);
    let turn = random(4);
    let half = [];
    for r in 0..count {
        let row = [];
        for c in 0..4 {
            let there = switch plan.shape {
                "checks" => (r + c + turn) % 2 == 0 || r == turn,
                "arch" => r < 2 || c < 2 - turn % 2 || (r < 3 && c < 3),
                "diamond" => abs(r - count / 2) + (3 - c) < 4,
                "steps" => c >= r - 1 || c == 0 && turn > 1,
                "bowl" => 3 - c >= count - 2 - r || c == 0,
                "stripes" => r % 3 != 1 || c % 2 == turn % 2,
                "posts" => c % 2 == turn % 2 || r == 0,
                "windows" => !((r == 1 || r == 3) && (c == 1 || c == 3 && turn > 1)),
                "scattered" => random() < 0.68,
                _ => true
            };
            row.push(if there { "1" } else { "." });
        }
        half.push(row);
    }
    // Some of them are something else: always a gift or two, and more stone, bursting ones, friends, and rocks further on
    let extras = ["g"];
    if random() < 0.6 { extras.push("*"); }
    if random() < 0.5 { extras.push("f"); }
    for i in 0..random(3) + (hard * 5.0).to_int() { extras.push("2"); }
    if plan.twist == "rocks" { extras.push("#"); if hard > 0.6 { extras.push("#"); } }
    for what in extras {
        for t in 0..12 { let r = random(count); let c = random(4); if half[r][c] == "1" { half[r][c] = what; break; } }
    }
    let bricks = 0;
    let rows = [];
    for row in half { let line = ""; for c in 0..4 { line += row[c]; if row[c] != "." && row[c] != "#" { bricks += 2; } } for c in 0..4 { line += row[3 - c]; } rows.push(line); }
    if bricks < 18 { return (); }
    let wall = #{ rows: rows, speed: 0.84 + hard * 0.2, slide: [] };
    if plan.twist == "slides" { for r in 0..count { if r % 2 == turn % 2 { rows[r] = "." + rows[r].sub_string(1, 6) + "."; wall.slide.push(r); } } wall.rows = rows; }
    if plan.twist == "boss" { wall.boss = 5 + (hard * 5.0).to_int(); }
    wall
}

/* ---- The paddle ---- */

fn half() { 0.13 * (if this.wide > 0.0 { 1.5 } else { 1.0 }) * (if this.small > 0.0 { 0.62 - this.late() * 0.12 } else { 1.0 }) * (1.06 - 0.12 * limit(this.speed - 0.7, 0.0, 0.5) * 2.0) }

fn hold_ball() { this.held = true; this.serves += 1; this.balls = [#{ x: this.paddle, y: paddle_y() - size() - 0.022, dx: 0.0, dy: 0.0, who: 0, n: this.serves }]; }

fn launch() {
    if !this.held || this.phase != "play" { return; }
    this.held = false;
    this.dull = 0;
    let lean = (random() - 0.5) * 0.7;
    this.balls[0].dx = sin(lean) * this.speed;
    this.balls[0].dy = -cos(lean) * this.speed;
    sound("paddle");
}

fn to_x(x) { if (this.stuck ?? 0.0) > 0.0 { return; } let half = this.half(); this.paddle = limit(x, half, 1.0 - half); }

fn on_press(x, y) { if this.trek.screen != "play" { return false; } this.to_x(x); true }
fn on_move(x, y) { if this.trek.screen != "play" { return false; } this.to_x(x); true }
fn on_release(x, y) { if this.trek.screen != "play" { return false; } this.launch(); true }

fn on_key(key) {
    if this.trek.screen == "out" { return if key == " " || key == "Enter" { this.on_spot("more") } else if key == "r" { this.on_spot("again") } else if key == "m" { this.on_spot("map") } else { false }; }
    if this.trek.screen != "play" { return this.trek_key(key); }
    switch key {
        " " | "Enter" | "ArrowUp" => { this.launch(); true }
        "m" => { if this.phase != "play" { return false; } this.open_trek(); "keep" }
        "ArrowLeft" | "ArrowRight" => true,
        _ => false
    }
}

fn spots() {
    switch this.trek.screen {
        "map" => this.trek_spots(),
        "end" => this.trek_end_spots(),
        "out" => card_spots(out_buttons()),
        _ => if this.phase == "play" { [#{ id: "map", x: 0.03, y: 0.025, w: 0.1, h: 0.095, label: "Map of walls" }] } else { [] }
    }
}
fn out_buttons() { [["more", "Keep Going"], ["again", "Again", "Begin this wall again"], ["map", "Map"]] }

fn on_spot(id) {
    if id == "more" && this.trek.screen == "out" {
        // The wall stays as it is, for one star
        sound("tap");
        this.trek.screen = "play"; this.phase = "play"; this.lives = balls_each(); this.went_on = true;
        this.gifts = []; this.blobs = []; this.small = 0.0; this.stuck = 0.0;
        this.hold_ball();
        return "keep";
    }
    this.trek_spot(id)
}

/* ---- Moving ---- */

fn slid(row) { if this.slide.contains(row) { 0.1 * sin(this.time * 0.9 + row * 1.3) } else { 0.0 } }

fn bricks_left() { let n = 0; for row in this.cells { for c in row { if c != 0 && c != 3 { n += 1; } } } n }

fn on_frame(seconds) {
    seconds = min(seconds, 0.05);
    if demo() {
        if this.demo_trek(seconds, 4, this.trek.screen == "end" || this.trek.screen == "out") { return true; }
        if this.trek.screen == "play" && this.phase == "play" { this.demo_slide(seconds); }
    }
    if this.trek.screen != "play" { return true; }
    this.time += seconds;
    let way = (if held("ArrowRight") { 1.0 } else { 0.0 }) - (if held("ArrowLeft") { 1.0 } else { 0.0 });
    this.to_x(this.paddle + way * seconds * 1.3);
    this.wide = max(this.wide - seconds, 0.0); this.big = max(this.big - seconds, 0.0); this.slow = max(this.slow - seconds, 0.0); this.small = max(this.small - seconds, 0.0);
    if this.phase == "won" {
        this.wait -= seconds;
        for i in 0..this.balls.len() { this.balls[i].y += (0.75 - this.balls[i].y) * min(seconds * 2.0, 1.0); }
        if this.wait <= 0.0 { this.trek.screen = "end"; return "fresh"; }
        return true;
    }
    this.stuck = max((this.stuck ?? 0.0) - seconds, 0.0);
    this.look_in(seconds);
    this.move_boss(seconds);
    this.fall(seconds);
    if this.held { this.balls[0].x = this.paddle; this.balls[0].y = paddle_y() - size() - 0.022; return true; }
    let pace = seconds * if this.slow > 0.0 { 0.65 } else { 1.0 };
    for part in 0..3 { for i in 0..this.balls.len() { this.step(i, pace / 3.0); } }
    let before = this.balls.len();
    this.balls.retain(|ball| ball.y < low());
    if this.balls.len() < before { burst(this.paddle, 1.46, "pool", 8); }
    if this.balls.len() == 0 {
        this.lives -= 1; this.lost += 1; this.run = 0;
        shake(0.6);
        sound("miss");
        if this.lives == 0 { this.trek.screen = "out"; } else { this.hold_ball(); }
        return true;
    }
    if this.bricks_left() == 0 && (this.boss == () || this.boss.imp == true) { this.win(); }
    true
}

fn win() {
    this.phase = "won";
    this.wait = 1.1;
    this.won = if this.went_on { 1 } else { max(3 - this.lost, 1) };
    this.trek_won(this.won);
    fireworks(["goo1", "goo3", "goo4", "goo5"], 0.5);
    sound("win");
}

// A ball never goes level for ever, nor straight up and down between a rock and the paddle
fn steady(ball) {
    let across = this.speed * 0.12;
    if abs(ball.dx) < across { ball.dx = if ball.x < 0.5 { across } else { -across }; }
    let least = this.speed * 0.24;
    if abs(ball.dy) < least { ball.dy = if ball.dy < 0.0 { -least } else { least }; }
    ball
}

fn step(i, seconds) {
    let r = size() * if this.big > 0.0 { 1.6 } else { 1.0 };
    let ball = this.balls[i];
    ball.x += ball.dx * seconds;
    ball.y += ball.dy * seconds;
    if ball.x < r && ball.dx < 0.0 { ball.dx = -ball.dx; sound("wall"); }
    if ball.x > 1.0 - r && ball.dx > 0.0 { ball.dx = -ball.dx; sound("wall"); }
    if ball.y < top() - 0.015 + r && ball.dy < 0.0 { ball.dy = -ball.dy; sound("wall"); }
    // Where it lands on the paddle is the way it goes. A little past the edge still counts
    let half = this.half();
    if ball.dy > 0.0 && ball.y > paddle_y() - 0.022 - r && ball.y < paddle_y() + 0.03 && abs(ball.x - this.paddle) < half + r * 1.4 {
        let lean = limit((ball.x - this.paddle) / half, -1.0, 1.0) * 1.0;
        // After three times with nothing hit, it goes for what's left by itself
        this.dull += 1;
        // (Every other time, since rock may be in the way of it)
        if this.dull > 3 && this.dull % 2 == 0 { let to = this.nearest(ball); if to != () { lean = limit(atan((to[0] - ball.x) / max(ball.y - to[1], 0.1)), -1.1, 1.1); } }
        ball.dx = sin(lean) * this.speed;
        ball.dy = -cos(lean) * this.speed;
        this.run = 0;
        sound("paddle");
        // And after a good while, a brick that nothing gets to gives up by itself
        if this.dull > 8 { let to = this.nearest(ball); if to != () && this.bricks_left() > 0 { let y = ((to[1] - top()) / 0.06).to_int(); this.balls[i] = ball; this.hit(y, ((to[0] - 0.02 - this.slid(y)) / 0.12).to_int(), true); this.dull = 4; rise("Poof!", limit(to[0], 0.12, 0.88), to[1] + 0.06, 0.07, "#ffffff"); return; } }
    } else if this.net && ball.dy > 0.0 && ball.y > 1.42 {
        this.net = false;
        ball.dy = -abs(ball.dy);
        burst(ball.x, 1.42, "goo5", 16);
        rise("Saved!", limit(ball.x, 0.15, 0.85), 1.34, 0.075, "#ffffff");
        sound("bounce");
    }
    if this.boss != () {
        let dx = ball.x - this.boss.x; let dy = ball.y - this.boss.y; let far = sqrt(dx * dx + dy * dy);
        if far < (if this.boss.imp == true { 0.058 } else { 0.095 }) + r && far > 0.0 && dx * ball.dx + dy * ball.dy < 0.0 {
            let nx = dx / far; let ny = dy / far; let into = ball.dx * nx + ball.dy * ny;
            ball.dx -= 2.0 * into * nx; ball.dy -= 2.0 * into * ny;
            ball = this.steady(ball);
            this.dull = 0;
            // (The lid is under it. From above, and from the side, there's a way past)
            if this.boss.act == "lid" && ny > 0.45 { sound("rock"); shake(0.12); burst(ball.x, ball.y, "gold", 5); if this.boss.told != true { this.boss.told = true; rise("Go around the lid!", 0.5, 0.95, 0.07, "#ffffff"); } }
            else { this.hit_boss(); }
        }
    }
    let row = ((ball.y - top()) / 0.06).floor().to_int();
    for y in max(row - 1, 0)..min(row + 2, this.cells.len()) {
        let shift = this.slid(y);
        let col = ((ball.x - 0.02 - shift) / 0.12).floor().to_int();
        for x in max(col - 1, 0)..min(col + 2, 8) {
            let cell = this.cells[y][x];
            if cell == 0 { continue; }
            let left = 0.02 + x * 0.12 + shift;
            let high = top() + y * 0.06;
            let dx = ball.x - limit(ball.x, left, left + 0.12);
            let dy = ball.y - limit(ball.y, high, high + 0.06);
            if dx * dx + dy * dy > r * r { continue; }
            // Off its side, or its top or bottom, whichever it's more past. A big one goes right through all but rock
            if this.big <= 0.0 || cell == 3 {
                if abs(dx) > abs(dy) { if dx * ball.dx < 0.0 { ball.dx = -ball.dx; } } else if dy * ball.dy < 0.0 || dy == 0.0 { ball.dy = -ball.dy; }
                ball = this.steady(ball);
            }
            this.balls[i] = ball;
            this.hit(y, x, this.big > 0.0);
            return;
        }
    }
    this.balls[i] = ball;
}

// The nearest thing still to be hit, as [x, y]
fn nearest(ball) {
    if this.boss != () && this.boss.imp != true && this.bricks_left() == 0 { return [this.boss.x, this.boss.y]; }
    let best = (); let near = 9.0;
    for y in 0..this.cells.len() { for x in 0..8 { let cell = this.cells[y][x]; if cell != 0 && cell != 3 { let at = [0.08 + x * 0.12 + this.slid(y), top() + 0.03 + y * 0.06]; let far = distance(ball.x, ball.y, at[0], at[1]); if far < near { near = far; best = at; } } } }
    best
}

fn hit(y, x, whole) {
    let cell = this.cells[y][x];
    if cell == 3 { sound("rock"); return; }
    this.dull = 0;
    if cell == 2 && !whole { this.cells[y][x] = 1; shake(0.2); sound("rock"); return; }
    // One that bursts takes those around it along, and any of them that burst go on with it
    let todo = [[y, x]];
    let n = 0;
    while n < todo.len() {
        let at = todo[n]; n += 1;
        let here = this.cells[at[0]][at[1]];
        if here == 0 || here == 3 { continue; }
        this.cells[at[0]][at[1]] = 0;
        this.run += 1;
        let cx = 0.08 + at[1] * 0.12 + this.slid(at[0]); let cy = top() + 0.03 + at[0] * 0.06;
        burst(cx, cy, "goo" + (at[0] % 6 + 1), 8);
        if here == 4 { this.gifts.push(#{ kind: this.next_gift(), x: cx, y: cy }); }
        if here == 6 { this.wake(cx, cy); }
        if here == 5 {
            shake(0.45); sound("boom"); burst(cx, cy, "gold", 26);
            for r in max(at[0] - 1, 0)..min(at[0] + 2, this.cells.len()) { for c in max(at[1] - 1, 0)..min(at[1] + 2, 8) { if this.cells[r][c] != 0 { todo.push([r, c]); } } }
        }
        if this.run == 6 || this.run == 12 || this.run == 20 {
            rise("" + this.run + " in a row!", 0.5, 0.8, 0.09, "gold");
            if this.run == 12 { this.gifts.push(#{ kind: this.next_gift(), x: cx, y: cy }); }
        }
    }
    this.best_run = max(this.best_run, this.run);
    sound("brick" + (min(this.run, 12) / 2 + 1));
}

fn wake(x, y) {
    this.serves += 1;
    this.balls.push(#{ x: x, y: y, dx: this.speed * (if x < 0.5 { 0.5 } else { -0.5 }), dy: this.speed * 0.86, who: 1 + this.serves % 3, n: this.serves });
    rise("A friend!", limit(x, 0.17, 0.83), y, 0.075, "#ffffff");
    sound("friend");
}

/* ---- Gifts, and what the grumpy one throws ---- */

fn next_gift() {
    let all = ["many", "wide", "big", "slow", "net"];
    let last = this.last_gift; let net = this.net;
    all.retain(|kind| kind != last && !(kind == "net" && net));
    this.last_gift = pick(all);
    this.last_gift
}

fn fall(seconds) {
    for i in 0..this.gifts.len() { this.gifts[i].y += seconds * 0.36; }
    for i in 0..this.blobs.len() {
        this.blobs[i].y += seconds * this.drop_speed(); this.blobs[i].x += (this.blobs[i].dx ?? 0.0) * seconds;
        // A ball pops one on its way
        for ball in this.balls { if abs(ball.x - this.blobs[i].x) < 0.055 && abs(ball.y - this.blobs[i].y) < 0.06 { burst(this.blobs[i].x, this.blobs[i].y, "gloom", 14); sound("bounce"); this.blobs[i].y = 9.0; break; } }
    }
    let half = this.half() + 0.03;
    for i in 0..this.gifts.len() {
        let gift = this.gifts[i];
        if gift.y > paddle_y() - 0.05 && gift.y < paddle_y() + 0.05 && abs(gift.x - this.paddle) < half { this.gifts[i].y = 9.0; this.catch_gift(gift.kind); }
    }
    for i in 0..this.blobs.len() {
        let blob = this.blobs[i];
        if blob.y > paddle_y() - 0.04 && blob.y < paddle_y() + 0.03 && abs(blob.x - this.paddle) < half - 0.02 {
            this.blobs[i].y = 9.0; this.small = 5.0 + this.late() * 3.0; this.wide = 0.0; if this.late() > 0.0 { this.stuck = 0.25 + this.late() * 0.5; }
            burst(blob.x, paddle_y(), "gloom", 18); shake(0.3); sound("miss");
            rise(if (this.stuck ?? 0.0) > 0.0 { "Stuck!" } else { "Squashed!" }, limit(this.paddle, 0.18, 0.82), 1.22, 0.075, "#ffffff");
        }
    }
    this.gifts.retain(|gift| gift.y < low());
    this.blobs.retain(|blob| blob.y < low());
}

fn catch_gift(kind) {
    sound("gift");
    burst(this.paddle, paddle_y() - 0.02, "gold", 18);
    let says = switch kind {
        "many" => {
            // Two more fly off from a ball in the air, or from the paddle
            let from = this.balls[0];
            let y = min(from.y, paddle_y() - 0.06);
            for s in [-1, 1] { if this.balls.len() < 6 { this.serves += 1; this.balls.push(#{ x: limit(from.x, 0.05, 0.95), y: y, dx: this.speed * 0.45 * s, dy: -this.speed * 0.89, who: 0, n: this.serves }); } }
            // (With one still on the paddle, that one waits no longer)
            if this.held { this.launch(); }
            "More balls!"
        }
        "wide" => { this.wide = 14.0; this.small = 0.0; "Wide!" }
        "big" => { this.big = 7.0; "Big ball!" }
        "slow" => { this.slow = 10.0; "Slow!" }
        _ => { this.net = true; "A net!" }
    };
    rise(says, limit(this.paddle, 0.2, 0.8), 1.2, 0.085, "#ffffff");
}

// How far along the later walls are, from 0 on the eighth to 1 on the twentieth and after it
fn late() { if this.trek.level == 0 { 0.0 } else { limit((this.trek.level - 8) / 12.0, 0.0, 1.0) } }
// The small one comes back a while after it's been sent off
fn look_in(seconds) {
    if this.held || (this.imp_in ?? -1.0) < 0.0 || this.boss != () { return; }
    this.imp_in = max(this.imp_in - seconds, 0.0);
    if this.imp_in > 0.0 { return; }
    this.boss = #{ imp: true, x: 0.5, y: top() + this.cells.len() * 0.06 + 0.1, hits: 1, most: 1, hurt: 0.0, throws: 1.2, at: random() * 6.0, act: "", left: 0.0, step: 0, mended: 0, to: 0.5 };
    this.imp_in = 6.0; sound("warn");
}

fn move_boss(seconds) {
    if this.boss == () { return; }
    // The more it's been hit, the more it hurries
    let b = this.boss; let cross = 1.0 - b.hits * 1.0 / b.most;
    b.at = (b.at ?? this.time * 0.75) + seconds * (0.7 + cross * 0.6) * if (b.act ?? "") == "" { 1.0 } else { 0.35 };
    b.x = 0.5 + 0.33 * sin(b.at);
    this.boss = b;
    this.boss.hurt = max(this.boss.hurt - seconds, 0.0);
    if this.held { return; }
    this.boss.throws -= seconds;
    if (b.act ?? "") == "" {
        if this.boss.throws > 0.0 { return; }
        // The next thing it does, always shown for a moment first
        let all = this.boss_does(); let step = b.step ?? 0; let act = all[step % all.len()];
        if act == "mend" && (this.bricks_left() == 0 || (b.mended ?? 0) > 2) { act = "aim"; }
        this.boss.step = step + 1; this.boss.act = act; this.boss.to = this.paddle; this.boss.told = false;
        this.boss.left = switch act { "lid" => 3.2, "mend" => 1.4, _ => 0.85 };
        sound("warn");
        return;
    }
    this.boss.left -= seconds;
    if this.boss.left > 0.0 { return; }
    switch b.act {
        "aim" => this.throw_to(b.to),
        "fan" => for to in fan(b.to) { this.throw_to(to); }
        "mend" => this.mend_one(),
        _ => {}
    }
    this.boss.act = ""; this.boss.throws = (3.0 - cross * 1.2) * (1.0 - this.late() * 0.65);
}
// Each grumpy one has ways of its own, and one more when it's half beaten
fn boss_does() {
    if this.boss.imp == true { return if this.late() < 0.6 { ["aim", "aim", "fan"] } else { ["fan", "aim"] }; }
    let n = this.trek.level;
    let all = if n == 6 { ["aim"] } else if n == 12 { ["aim", "lid"] } else if n == 18 { ["aim", "mend"] } else { ["fan", "lid", "aim", "mend"] };
    if this.boss.hits * 2 <= this.boss.most { all.push("fan"); }
    all
}
// Two at once: one at the paddle, and one beside it toward the middle, so the way out is along the wall or far across
fn fan(to) { [to, to + if to > 0.5 { -0.27 } else { 0.27 }] }
fn drop_speed() { 0.42 + this.late() * 0.2 }
fn throw_to(x) {
    let y = this.boss.y + 0.1;
    this.blobs.push(#{ x: this.boss.x, y: y, dx: (limit(x, 0.05, 0.95) - this.boss.x) / ((paddle_y() - y) / this.drop_speed()) });
    sound("throw");
}
// Puts one brick back, in a place where one was
fn mend_one() {
    let open = []; let wall = if this.trek.level == 0 { () } else { make_level(this.trek.level) }; if wall == () { return; }
    for y in 0..this.cells.len() { let row = wall.rows[y].to_chars(); for x in 0..8 { if this.cells[y][x] == 0 && row[x] != '.' && !this.balls.some(|b| abs(b.x - 0.08 - x * 0.12) < 0.12 && abs(b.y - top() - 0.03 - y * 0.06) < 0.1) { open.push([y, x]); } } }
    if open.len() == 0 { return; }
    let at = open[random(open.len())]; this.cells[at[0]][at[1]] = 1; this.boss.mended = (this.boss.mended ?? 0) + 1;
    burst(0.08 + at[1] * 0.12, top() + 0.03 + at[0] * 0.06, "gloom", 14); sound("friend");
}

fn hit_boss() {
    if this.boss.hurt > 0.25 { return; }
    this.boss.hurt = 0.5;
    // Caught while it winds up, it takes two and lets the thing go
    let act = this.boss.act ?? ""; let caught = act == "aim" || act == "fan" || act == "mend";
    this.boss.hits -= if caught { 2 } else { 1 };
    if caught { this.boss.act = ""; this.boss.throws = 3.0; if this.boss.hits > 0 { rise("Caught it out!", 0.5, this.boss.y + 0.16, 0.08, "gold"); } }
    shake(0.35);
    burst(this.boss.x, this.boss.y, "gloom", 20);
    sound("boom");
    if this.boss.hits <= 0 {
        if this.boss.imp != true { fireworks(["gloom", "gold", "goo4", "goo5"], this.boss.y); }
        if this.boss.imp == true { rise("Shoo!", limit(this.boss.x, 0.2, 0.8), this.boss.y + 0.1, 0.08, "gold"); this.boss = (); return; }
        rise("Off it goes!", 0.5, this.boss.y + 0.15, 0.1, "gold");
        this.boss = ();
        this.blobs = [];
    }
}

fn finished() { false }

fn status() {
    if this.trek.screen != "play" || this.phase != "play" { return ""; }
    if this.held { return "Slide to move, and let go to serve"; }
    let n = this.bricks_left();
    if n > 0 { "" + n + (if n == 1 { " brick left" } else { " bricks left" }) } else { "Now the grumpy one!" }
}

fn share() {
    if this.trek.screen != "end" { return ""; }
    let line = ""; for i in 0..3 { line += if i < this.won { "⭐" } else { "▫️" }; }
    "Brick Splat, " + (if this.trek.level == 0 { date_of(this.trek.day).name } else { this.trek_name() }) + "\n" + line
}

/* ---- A demo ---- */

// Under where the next ball comes down, a little off its middle so that it goes for the closest brick. Gifts are fetched when there's time
fn demo_slide(seconds) {
    let half = this.half(); let floor = paddle_y() - 0.022 - size();
    let to = 0.5; let left = 9.0; let ball = ();
    for b in this.balls { if b.dy > 0.0 && b.y < floor { let t = (floor - b.y) / b.dy; if t < left { left = t; ball = b; } } }
    if this.held {
        // (It takes aim for a moment before it serves)
        let near = this.nearest(this.balls[0]); if near != () { to = near[0]; }
        this.auto.serve = (this.auto.serve ?? 0.0) + seconds;
        if this.auto.serve > 1.0 { this.auto.serve = 0.0; this.launch(); }
    } else if ball != () {
        // Off the walls on the way
        let x = ball.x + ball.dx * left - size(); let wide = 1.0 - size() * 2.0;
        x = abs(x) % (wide * 2.0); if x > wide { x = wide * 2.0 - x; } x += size();
        let goal = this.nearest(#{ x: x, y: floor });
        let lean = if goal == () { 0.0 } else { limit(atan((goal[0] - x) / max(floor - goal[1], 0.1)), -0.75, 0.75) };
        to = x - lean * half;
    }
    if left > 0.45 { for g in this.gifts { let t = (paddle_y() - g.y) / 0.36; if t < 0.9 && t > -0.1 && (abs(g.x - to) / 1.5 + 0.1 < left - t || left > 5.0) { to = g.x; } } }
    for b in this.blobs { if b.y > 0.95 && b.y < paddle_y() + 0.03 && abs(b.x - to) < half + 0.03 { to = if b.x > to { b.x - half - 0.04 } else { b.x + half + 0.04 }; if ball != () && left < 0.4 { to = limit(to, ball.x + ball.dx * left - half, ball.x + ball.dx * left + half); } } }
    this.to_x(this.paddle + limit(to - this.paddle, -1.7 * seconds, 1.7 * seconds));
}

/* ---- Drawing ---- */

fn colors() { ["goo1", "goo2", "goo3", "goo4", "goo5", "goo6"] }

fn draw_gift(kind, x, y) {
    let s = 0.062 + 0.004 * wave(3.0, x * 9.0);
    glow(x - 0.055, y - 0.055, 0.11, 0.11, 0.04, fade("gold", 0.6));
    oval(x - s / 2.0, y - s / 2.0, s, s, "#ffffffe8");
    switch kind {
        "many" => { for d in [[-0.011, 0.007], [0.011, 0.007], [0.0, -0.011]] { plain_oval(x + d[0] - 0.009, y + d[1] - 0.009, 0.018, 0.018, "ball"); } }
        "wide" => tube([[x - 0.017, y], [x + 0.017, y]], 0.017, "paddle"),
        "big" => sign("star", x - 0.021, y - 0.022, 0.042, 0.042, "goo2"),
        "slow" => sign("moon", x - 0.018, y - 0.019, 0.036, 0.038, "goo6"),
        _ => sign("shield", x - 0.018, y - 0.02, 0.036, 0.04, "goo5")
    }
}

fn draw() {
    if this.on_map() { this.draw_trek(); return; }
    // The garden at night behind it all: a moon, stars, and hills one before another, all darker than any goo
    let page = if this.trek.level > 0 { (this.trek.level - 1) / 6 % 3 } else { 1 }; let tint = ["#5b6cff", "#b05cff", "#2fb0c8"][page];
    for i in 0..4 { let w = 0.34 + i * 0.2; plain_oval(0.72 - w / 2.0, 0.74 - w / 2.0, w, w, fade(tint, 0.07)); } plain_oval(0.6, 0.62, 0.24, 0.24, fade("#d8dcff", 0.13)); for b in [[0.65, 0.68, 0.05], [0.74, 0.74, 0.035], [0.69, 0.78, 0.028]] { plain_oval(b[0], b[1], b[2], b[2], fade("#1a1450", 0.12)); }
    for i in 0..18 { let s = 0.003 + (i % 3) * 0.0015; plain_oval(luck(i + 3) * 1.8 - 0.4, 0.45 + luck(i + 40) * 0.6, s, s, fade("#ffffff", 0.3 + wave(0.7, i) * 0.12)); }
    for k in 0..3 { let color = mix(tint, "#120c38", 0.6 + k * 0.13); for i in -3..6 { let w = 0.5 + luck(i + k * 11 + 9) * 0.35; plain_oval(i * 0.32 + k * 0.13 - 0.25, 1.12 + k * 0.1 + luck(i + k * 7 + 20) * 0.06, w, 0.9, color); } }
    // (The sides and top that it bounces off, which a wide screen would hide)
    tube([[-0.016, 4], [-0.016, top() - 0.03], [1.016, top() - 0.03], [1.016, 4]], 0.024, fade("#b9c4ff", 0.6));
    // Goo bubbles hanging in the air, faint enough that the ball always stands out
    let far = [[0.14, 0.72, 0.15], [0.83, 0.6, 0.11], [0.62, 0.92, 0.19], [0.3, 1.05, 0.09], [0.9, 1.1, 0.13]];
    for i in 0..far.len() {
        let b = far[i];
        oval(b[0] - b[2] / 2 + 0.012 * wave(0.4, i * 1.7), b[1] - b[2] / 2 + 0.02 * wave(0.55, i * 2.3), b[2], b[2], fade("#b9c4ff", 0.13));
    }
    let colors = colors();
    for y in 0..this.cells.len() {
        let shift = this.slid(y);
        if this.slide.contains(y) { plain_rect(0.02, top() + y * 0.06 + 0.028, 0.96, 0.004, fade("#b9c4ff", 0.35)); }
        for x in 0..8 {
            let cell = this.cells[y][x];
            if cell == 0 { continue; }
            let px = 0.02 + x * 0.12 + shift; let py = top() + y * 0.06;
            switch cell {
                // Stone until the first hit, and goo inside. Rock is darker, with bolts
                2 => rect(px + 0.004, py + 0.004, 0.112, 0.052, 0.012, "tough"),
                3 => { rect(px + 0.004, py + 0.004, 0.112, 0.052, 0.006, "rock"); for s in [0.014, 0.096] { plain_oval(px + s, py + 0.025, 0.01, 0.01, "#b8b4cc"); } }
                4 => { pool(px + 0.003, py + 0.003, 0.114, 0.054, 0.02, colors[y % 6]); plain_rect(px + 0.052, py + 0.006, 0.016, 0.048, "gold"); plain_rect(px + 0.006, py + 0.022, 0.108, 0.014, "gold"); sign("flower", px + 0.041, py + 0.01, 0.038, 0.038, "gold"); }
                5 => { let s = 0.004 * wave(3.0, x + y); rect(px + 0.004, py + 0.004, 0.112, 0.052, 0.024, "bomb"); sign("sun", px + 0.036 - s, py + 0.006 - s, 0.048 + s * 2.0, 0.048 + s * 2.0, "gold"); }
                6 => { oval(px + 0.028, py - 0.002, 0.064, 0.064, fade("#ffffff", 0.35)); goo(#{ name: "asleep" + y + "-" + x, x: px + 0.036, y: py + 0.007, size: 0.048, color: "friend" + (x % 3 + 1), mood: "asleep", foot: 0, loose: 0.3 }); }
                _ => pool(px + 0.003, py + 0.003, 0.114, 0.054, 0.02, colors[y % 6])
            }
        }
    }
    if this.boss != () {
        let b = this.boss;
        let s = (if b.imp == true { 0.125 } else { 0.215 }) - 0.02 * b.hurt;
        let act = b.act ?? ""; let wind = if act == "aim" || act == "fan" { 0.85 - b.left } else { 0.0 };
        s *= 1.0 + wind * 0.22;
        if wind > 0.0 {
            // Where it's about to throw, as dots that lead there
            for to in if act == "aim" { [b.to] } else { fan(b.to) } { let x = limit(to, 0.05, 0.95); for k in 1..9 { let part = k / 9.0; let w = 0.014; plain_oval(b.x + (x - b.x) * part - w / 2.0, b.y + 0.1 + (paddle_y() - b.y - 0.1) * part - w / 2.0, w, w, fade("#ffffff", 0.75)); } sign("cross", x - 0.025, paddle_y() - 0.085, 0.05, 0.05, "#ffffff"); }
        }
        if act == "mend" { for k in 0..5 { let a = this.time * 5.0 + k * 1.2566; sign("star", b.x + cos(a) * 0.15 - 0.018, b.y + sin(a) * 0.09 - 0.018, 0.036, 0.036, "gold"); } }
        let mood = if b.hurt > 0.0 { "dizzy" } else if act != "" { "surprised" } else { "angry" };
        goo_wearing(#{ name: "boss", x: b.x - s / 2.0, y: b.y - s / 2.0, size: s, color: "gloom", mood: mood, foot: 0.4 }, if this.trek.level == trek_last() { ["crown"] } else { ["horns"] });
        if act == "lid" { let up = min((3.2 - b.left) * 5.0, 1.0); tube([[b.x - 0.115 * up, b.y + 0.05], [b.x - 0.07 * up, b.y + 0.085], [b.x, b.y + 0.098], [b.x + 0.07 * up, b.y + 0.085], [b.x + 0.115 * up, b.y + 0.05]], 0.026, "rock"); plain_oval(b.x - 0.014, b.y + 0.093, 0.028, 0.028, "gold"); }
        if b.imp != true { for i in 0..b.most { let w = 0.022; plain_oval(b.x + (i - b.most / 2.0 + 0.5) * w - 0.008, b.y + 0.118, 0.016, 0.016, if i < b.hits { "gold" } else { "#ffffff40" }); } }
    }
    for gift in this.gifts { draw_gift(gift.kind, gift.x, gift.y); }
    for blob in this.blobs { oval(blob.x - 0.026, blob.y - 0.034, 0.052, 0.066, "gloom"); sign("cross", blob.x - 0.014, blob.y - 0.012, 0.028, 0.028, "#ffffff"); }
    let half = glide("half", this.half());
    if this.net { tube([[0.01, 1.425], [0.99, 1.425]], 0.014 + 0.003 * wave(2.0, 0.0), "goo5"); }
    tube([[this.paddle - half + 0.0225, paddle_y()], [this.paddle + half - 0.0225, paddle_y()]], 0.045, if this.small > 0.0 { "gloom" } else { "paddle" });
    if this.wide > 0.0 && this.wide < 3.0 { bar(this.wide / 3.0, this.paddle - 0.06, paddle_y() + 0.03, 0.12, 0.016, "paddle"); }
    // The balls still to come wait in the goo that swallows a missed one
    for i in 0..this.lives - 1 { goo(#{ name: "wait" + i, x: 0.05 + i * 0.1, y: 1.385 + 0.006 * wave(1.1, i * 1.9), size: 0.08, color: "ball" }); }
    pool(-0.02, 1.44 + 0.004 * wave(0.7, 0.0), 1.04, 3.0, 0.03, fade("pool", 0.72));
    for ball in this.balls {
        let s = size() * (if this.big > 0.0 { 4.2 } else { 2.7 });
        if this.big > 0.0 { glow(ball.x - s, ball.y - s, s * 2.0, s * 2.0, 0.05, fade("goo2", 0.7)); }
        let mood = if this.phase == "won" { "joy" } else if ball.dy > 0.0 && ball.y > 1.12 && abs(ball.x - this.paddle) > half { "worried" } else { "" };
        goo(#{ name: "ball" + ball.n, x: ball.x - s / 2.0, y: ball.y - s / 2.0, size: s, color: if ball.who == 0 { "ball" } else { "friend" + ball.who }, mood: mood, foot: 0, loose: 0.4 });
    }
    // The top: the map, which wall it is, and the stars still to be had
    rect(0.03, 0.025, 0.1, 0.085, 0.03, paint("shade")); for i in 0..3 { plain_oval(0.05 + i * 0.022, 0.078 - (i % 2) * 0.022, 0.016, 0.016, if i == 2 { "gold" } else { "#ffffff" }); }
    let name = if this.trek.level > 0 && this.trek.level <= trek_last() { this.trek_title(content("walls")[this.trek.level - 1].name) } else { this.trek_name() };
    badge(name, 0.15, 0.025, 0.55);
    star_badge(if this.went_on { 1 } else { max(3 - this.lost, 1) }, 0.72, 0.025, 0.25);
    if this.held && this.phase == "play" && this.trek.screen == "play" { hint(if this.boss != () { "Hit the grumpy one, and dodge what it throws" } else { "Slide, and let go to serve" }, 1.14); }
    if this.trek.screen == "end" { this.draw_trek_end(#{ title: ["Wall down!", "Well splatted!", "Not a ball lost!"][this.won - 1], good: true, stars: this.won, goo: "ball", says: if this.best_run > 5 { counted(this.best_run, "brick") + " in one go" } else { () } }); }
    if this.trek.screen == "out" { draw_card(#{ title: "Out of balls", good: false, goo: "ball", mood: "dizzy", says: "Keep going, and the wall stays as it is" }, out_buttons()); }
}
