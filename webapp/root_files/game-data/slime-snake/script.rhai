// Slime Snake: eat, grow, and keep off the hedges and yourself. `body` is the cells it covers, head first, as [row, col].
// Each field has hedges of its own (`content.fields`, each piece as row, col, how many rows, and how many cols). When enough
// berries are eaten a burrow opens. It leads to the next field, or the snake can stay, where each berry then counts double.

fn start(puzzle) {
    let game = #{ body: [], way: [0, 1], turns: [], food: [], wait: 0.4, grown: 0, over: false, from: (), field: 0, ate: 0, hearts: 3, stuck: false, late: false, gold: (), left: 0, hole: (), hedges: [], round: false, trips: 0, steps: 0 };
    game.next_field();
    game
}

fn size() { 16 }

// How many berries open the burrow
fn enough() { 7 }

fn field_of(n) {
    let all = content("fields");
    all[if n <= all.len() { n - 1 } else { 1 + (n - all.len() - 1) % (all.len() - 1) }]
}

fn next_field() {
    this.field += 1;
    let field = field_of(this.field);
    this.hedges = [];
    // Once every field was seen they come again, turned over
    let over = (this.field - 1) / content("fields").len();
    for h in field.hedges {
        let r = if over % 2 == 1 { size() - h[0] - h[2] } else { h[0] };
        let c = if over / 2 % 2 == 1 { size() - h[1] - h[3] } else { h[1] };
        this.hedges.push([r, c, h[2], h[3]]);
    }
    this.round = field.round ?? false;
    this.body = [[8, 5], [8, 4], [8, 3]];
    this.way = [0, 1];
    this.turns = [];
    this.wait = 0.9;
    this.ate = 0;
    this.stuck = false;
    this.late = false;
    this.gold = ();
    this.hole = ();
    this.trips += 1;
    this.feed();
}

fn hedged(at) { for h in this.hedges { if at[0] >= h[0] && at[0] < h[0] + h[2] && at[1] >= h[1] && at[1] < h[1] + h[3] { return true; } } false }

fn outside(at) { at[0] < 0 || at[1] < 0 || at[0] >= size() || at[1] >= size() }

fn wrapped(at) { [(at[0] + size()) % size(), (at[1] + size()) % size()] }

// What it can't go through: a hedge, or the fence around a field that has one
fn blocked(at) { if this.outside(at) { !this.round } else { this.hedged(at) } }

fn free_place(edge) {
    loop {
        let at = [edge + random(size() - edge * 2), edge + random(size() - edge * 2)];
        if !this.hedged(at) && !this.body.contains(at) && at != this.food && at != this.hole && (this.gold == () || at != this.gold) { return at; }
    }
}

fn feed() { this.food = []; this.food = this.free_place(0); }

// Takes a turn at the next step. Two can wait, so quick turns aren't lost.
fn turn(way) {
    let last = if this.turns.len() > 0 { this.turns[this.turns.len() - 1] } else { this.way };
    if this.turns.len() > 1 || way == last || way == [-last[0], -last[1]] { return false; }
    // (Off a hedge it bumped into, only toward where there's room)
    if this.stuck && this.blocked([this.body[0][0] + way[0], this.body[0][1] + way[1]]) { return false; }
    this.turns.push(way);
    true
}

fn on_key(key) {
    switch key {
        "ArrowUp" | "w" => this.turn([-1, 0]),
        "ArrowDown" | "s" => this.turn([1, 0]),
        "ArrowLeft" | "a" => this.turn([0, -1]),
        "ArrowRight" | "d" => this.turn([0, 1]),
        _ => return false,
    }
    true
}

fn on_press(x, y) { this.from = [x, y]; true }

fn swiped(x, y) {
    if this.from == () { return false; }
    let dx = x - this.from[0];
    let dy = y - this.from[1];
    if max(abs(dx), abs(dy)) < 0.06 { return false; }
    this.turn(if abs(dx) > abs(dy) { [0, if dx > 0.0 { 1 } else { -1 }] } else { [if dy > 0.0 { 1 } else { -1 }, 0] });
    this.from = [x, y];
    true
}

fn on_move(x, y) { this.swiped(x, y) }

// A tap with no swipe turns toward the place tapped, across the way it's going.
fn on_release(x, y) {
    if this.from != () && abs(x - this.from[0]) + abs(y - this.from[1]) < 0.02 {
        let cell = 1.0 / size();
        let dx = x - (this.body[0][1] + 0.5) * cell;
        let dy = y - (this.body[0][0] + 0.5) * cell;
        let last = if this.turns.len() > 0 { this.turns[this.turns.len() - 1] } else { this.way };
        this.turn(if last[0] == 0 { [if dy > 0.0 { 1 } else { -1 }, 0] } else { [0, if dx > 0.0 { 1 } else { -1 }] });
    }
    this.from = ();
    true
}

fn pace() { max((if demo() { 0.12 } else { level().pace }) - (this.field - 1) * 0.007 - this.ate * 0.0015, 0.075) }

fn hurt() {
    this.hearts -= 1;
    this.turns = [];
    shake(0.8);
    sound("splat");
    if this.hearts == 0 { this.over = true; }
}

fn say_at(words, at, color) { let cell = 1.0 / size(); rise(words, limit((at[1] + 0.5) * cell, 0.12, 0.88), limit(at[0] * cell, 0.08, 0.95), 0.07, color); }

fn on_frame(seconds) {
    if demo() { this.demo_on(seconds); }
    if this.over { return false; }
    // After a bump it holds still until there's a new way to go
    if this.stuck { if this.turns.len() == 0 { return true; } this.stuck = false; this.wait = 0.0; }
    this.wait -= seconds;
    if this.wait > 0.0 { return true; }
    let way = if this.turns.len() > 0 { this.turns[0] } else { this.way };
    let head = [this.body[0][0] + way[0], this.body[0][1] + way[1]];
    let wall = this.blocked(head);
    let crossed = !wall && this.outside(head);
    if crossed { head = wrapped(head); }
    let bitten = if wall { -1 } else { this.body.index_of(head) };
    // (The tail moves out of the way)
    if bitten == this.body.len() - 1 { bitten = -1; }
    // A moment more to turn away at the very last
    if (wall || bitten > 0) && !this.late { this.late = true; this.wait += 0.14; return true; }
    this.late = false;
    this.way = way;
    if this.turns.len() > 0 { this.turns.remove(0); }
    if wall {
        this.hurt();
        this.stuck = !this.over;
        this.say_at("Bump!", this.body[0], "berry");
        return true;
    }
    this.wait += this.pace();
    if bitten > 0 {
        // It bites its tail off there, and goes on shorter
        let cell = 1.0 / size();
        for i in bitten..this.body.len() { if i % 2 == 0 { burst((this.body[i][1] + 0.5) * cell, (this.body[i][0] + 0.5) * cell, "slime2", 5); } }
        this.body.truncate(bitten);
        this.hurt();
        this.say_at("Ouch!", head, "berry");
        if this.over { return true; }
    }
    let ate = head == this.food;
    let gold = this.gold != () && head == this.gold;
    if !ate && !gold && bitten <= 0 { this.body.pop(); }
    this.body.insert(0, head);
    if crossed { this.trips += 1; }
    if this.hole != () && head == this.hole {
        burst((head[1] + 0.5) / size(), (head[0] + 0.5) / size(), "sun", 24);
        sound("on");
        if this.hearts < 3 { this.hearts += 1; }
        this.next_field();
        rise(field_of(this.field).name, 0.5, 0.36, 0.085, "#ffffff");
        return true;
    }
    if ate {
        this.ate += 1;
        let worth = if this.hole == () { 1 } else { 2 };
        this.grown += worth;
        burst((head[1] + 0.5) / size(), (head[0] + 0.5) / size(), "berry", 14);
        if worth > 1 { this.say_at("+2", head, "#ffffff"); }
        sound("eat");
        this.feed();
        if this.ate == enough() { this.hole = this.free_place(2); sound("open"); this.say_at("A way on!", this.hole, "#ffffff"); }
        if this.ate % 3 == 0 && this.gold == () { this.gold = this.free_place(1); this.left = 46; }
    }
    if gold {
        this.gold = ();
        this.grown += 3;
        burst((head[1] + 0.5) / size(), (head[0] + 0.5) / size(), "sun", 20);
        this.say_at("+3", head, "sun");
        sound("gold");
    } else if this.gold != () {
        this.left -= 1;
        if this.left <= 0 { this.gold = (); } else if this.field > 2 && this.left % 5 == 0 {
            // A golden one hops about in the later fields
            let to = [this.gold[0] + random(3) - 1, this.gold[1] + random(3) - 1];
            if !this.outside(to) && !this.hedged(to) && !this.body.contains(to) && to != this.food && to != this.hole { this.gold = to; }
        }
    }
    true
}

fn score() { this.grown }

fn status() {
    if this.stuck { "Turn to go on" } else if this.hole != () { "The burrow is open. Berries count double while you stay" } else { let n = enough() - this.ate; "" + n + (if n == 1 { " berry" } else { " berries" }) + " to the way on" }
}

fn finished() { if this.over && !demo() { "Dizzy! You ate " + this.grown + " and got to field " + this.field + "." } else { false } }

/* ---- A demo ---- */

// It begins in the second field, takes the shortest way to a berry, to a golden one that's close enough, or to the burrow, and starts again after the last field
fn demo_on(seconds) {
    if this.auto == () || this.field > 8 || this.demo_wait(seconds, this.over, 3.0) { this.demo_fresh(); this.auto = #{ t: 0.0 }; this.next_field(); }
    if this.over || this.turns.len() > 0 || this.wait - seconds > 0.0 && !this.stuck { return; }
    let head = this.body[0]; let full = [];
    for r in 0..16 { let row = []; for c in 0..16 { row.push(false); } full.push(row); }
    for h in this.hedges { for r in h[0]..h[0] + h[2] { for c in h[1]..h[1] + h[3] { full[r][c] = true; } } }
    // (What will be gone by the time it's there isn't in the way)
    let many = this.body.len();
    for i in 1..many { let b = this.body[i]; if many - i >= abs(b[0] - head[0]) + abs(b[1] - head[1]) { full[b[0]][b[1]] = true; } }
    // Straight back is no way to go
    let back = [head[0] - this.way[0], head[1] - this.way[1]]; if !this.outside(back) { full[back[0]][back[1]] = true; }
    let goals = [];
    if this.gold != () && abs(this.gold[0] - head[0]) + abs(this.gold[1] - head[1]) < this.left - 4 { goals.push(this.gold); }
    if this.hole != () { goals.push(this.hole); } else { goals.push(this.food); }
    // (With no way to any of those, it goes after its own tail)
    goals.push(this.body[many - 1]); full[this.body[many - 1][0]][this.body[many - 1][1]] = false;
    let on = ();
    for goal in goals {
        let steps = route(full, head, goal);
        if steps.len() > 1 { on = [steps[1][0] - head[0], steps[1][1] - head[1]]; break; }
    }
    if on == () { for w in [this.way, [this.way[1], this.way[0]], [-this.way[1], -this.way[0]]] { let to = [head[0] + w[0], head[1] + w[1]]; if !this.outside(to) && !full[to[0]][to[1]] { on = w; break; } } }
    if on != () { this.turn(on); }
}

// Each part slides from square to square. (Named anew when it comes out of the other side or a burrow, so it doesn't slide there)
fn place_of(i, at) { let name = "" + this.trips + "-" + i; [glide("r" + name, at[0]), glide("c" + name, at[1])] }

fn draw_berry(at, size_now, color) {
    let cell = 1.0 / size();
    let bob = wave(2.2, at[1] * 0.4) * 0.05;
    picture("berry", (at[1] + 0.52 - size_now * 0.5 - bob / 2.0) * cell, (at[0] + 0.47 - size_now * 0.5 - bob) * cell, cell * (0.96 * size_now + bob), cell * (size_now + bob), color);
}

fn draw() {
    let cell = 1.0 / size();
    tray(0.0, 0.0, 1.0, 1.0, "grass", if this.round { fade("#ffffff", 0.4) } else { "rim" });
    for row in 0..size() { for col in 0..size() { if (row + col) % 2 == 0 { plain_rect(col * cell, row * cell, cell, cell, "check"); } } }
    // Clover in patches, a few pebbles, and the fence's shadow along the top and left
    for i in 0..9 { let x = 0.08 + luck(i * 3 + 1) * 0.8; let y = 0.08 + luck(i * 5 + 2) * 0.8; for k in 0..5 { let s = 0.045 + luck(i + k * 7) * 0.06; plain_oval(x + (luck(i * 3 + k) - 0.5) * 0.12 - s / 2.0, y + (luck(i * 7 + k) - 0.5) * 0.09 - s / 2.0, s, s * 0.85, "#3f8f2f1c"); } }
    for i in 0..14 { let x = 0.04 + luck(i * 11 + 4) * 0.9; let y = 0.04 + luck(i * 13 + 6) * 0.9; let s = 0.011 + luck(i) * 0.008; plain_oval(x + 0.002, y + 0.004, s * 1.4, s, "#24501a40"); plain_oval(x, y, s * 1.4, s, "#d9dccb"); plain_oval(x + s * 0.2, y + s * 0.1, s * 0.7, s * 0.35, "#ffffff90"); }
    if !this.round { for k in 0..3 { plain_rect(0.0, 0.0, 1.0, 0.012 + k * 0.009, "#1d402a18"); plain_rect(0.0, 0.0, 0.01 + k * 0.007, 1.0, "#1d402a14"); } }
    // Tufts of grass that bend in the wind, and a few small white flowers
    for row in 0..size() {
        for col in 0..size() {
            let kind = (row * 37 + col * 61 + row * col * 7) % 23;
            let x = (col + 0.5) * cell;
            let y = (row + 0.5) * cell;
            if kind < 2 {
                let bend = wave(1.3, col * 0.6 + row * 0.3) * 7.0;
                for b in -1..2 { plain_sign("leaf", x + (b * 0.17 - 0.09) * cell + bend * 0.004 * cell, y - (if b == 0 { 0.3 } else { 0.2 }) * cell, cell * 0.18, cell * 0.52, "tuft", b * 24.0 + bend); }
            } else if kind == 5 {
                plain_sign("flower", x - cell * 0.2, y - cell * 0.2, cell * 0.4, cell * 0.4, "daisy", wave(0.7, col + row) * 10.0);
                plain_oval(x - cell * 0.08, y - cell * 0.08, cell * 0.16, cell * 0.16, "sun");
            }
        }
    }
    // The shadows of clouds, drifting over the field
    for c in [[0.24, 0.2, 0.42], [0.62, 0.62, 0.5]] { plain_sign("cloud", c[0] + 0.12 * wave(0.11, c[0] * 9.0) - c[2] / 2, c[1] + 0.04 * wave(0.07, c[1] * 5.0) - c[2] * 0.25, c[2], c[2] * 0.5, "#24501a1c"); }
    if this.round { for i in 0..size() { for side in [[i, 0, 90], [i, 15, 270], [0, i, 180], [15, i, 0]] { if i % 3 == 1 { plain_sign("petal", (side[1] + 0.3) * cell, (side[0] + 0.3) * cell, cell * 0.4, cell * 0.4, fade("#ffffff", 0.45 + 0.25 * wave(1.6, i)), side[2]); } } } }
    if this.hole != () {
        let x = (this.hole[1] + 0.5) * cell;
        let y = (this.hole[0] + 0.5) * cell;
        let pop = grow("hole" + this.field) * (1.0 + 0.06 * wave(2.0, 0.0));
        glow(x - cell * 1.1, y - cell * 1.1, cell * 2.2, cell * 2.2, 0.05, fade("sun", 0.7));
        oval(x - cell * 0.78 * pop, y - cell * 0.66 * pop, cell * 1.56 * pop, cell * 1.32 * pop, "soil");
        plain_oval(x - cell * 0.52 * pop, y - cell * 0.42 * pop, cell * 1.04 * pop, cell * 0.84 * pop, "burrow");
    }
    for b in if this.gold == () { [this.food] } else { [this.food, this.gold] } { plain_oval((b[1] + 0.2) * cell, (b[0] + 0.72) * cell, cell * 0.76, cell * 0.3, "#1d402a38"); }
    draw_berry(this.food, 1.0, "berry");
    // (It flickers before it goes)
    if this.gold != () && (this.left > 12 || this.left % 2 == 0) { let to = [glide("gold r", this.gold[0]), glide("gold c", this.gold[1])]; glow((to[1] - 0.3) * cell, (to[0] - 0.3) * cell, cell * 1.6, cell * 1.6, 0.04, fade("sun", 0.8)); draw_berry(to, 1.2, "sun"); }
    this.draw_hedges(cell);
    let count = this.body.len();
    // (Its shadow, on the grass)
    for i in 1..count { let b = this.body[i]; plain_oval((b[1] + 0.12) * cell, (b[0] + 0.34) * cell, cell * 0.96, cell * 0.72, "#1d402a22"); }
    // Its head and tail slide while the rest keeps to its squares, so its corners stay square. Out of one side and in at the
    // other, it's drawn as two.
    let along = [];
    for i in 0..count {
        let at = if i == 0 { this.place_of("head", this.body[0]) } else if i == count - 1 { this.place_of("tail", this.body[i]) } else { this.body[i] };
        if i > 0 && abs(this.body[i][0] - this.body[i - 1][0]) + abs(this.body[i][1] - this.body[i - 1][1]) > 1 {
            if along.len() > 1 { tube(along, cell * 0.82, "slime", "slime2"); }
            along = [];
        }
        along.push([(at[1] + 0.5) * cell, (at[0] + 0.5) * cell]);
    }
    if along.len() > 1 { tube(along, cell * 0.82, "slime", "slime2"); }
    let head = this.place_of("head", this.body[0]);
    let near = distance(this.body[0][1], this.body[0][0], this.food[1], this.food[0]) < 2.5;
    let mood = if this.over || this.stuck { "dizzy" } else if this.late { "worried" } else if changed("ate", this.grown) > 0.0 { "joy" } else if near { "surprised" } else { "" };
    goo(#{ name: "head" + this.trips, x: head[1] * cell - cell * 0.2, y: head[0] * cell - cell * 0.2, size: cell * 1.4, color: "slime", mood: mood, look_x: this.way[1], look_y: this.way[0], foot: 0, loose: 0.3 });
    // Below the field: hearts, its name, and the berries still to eat
    for i in 0..3 { let s = 0.056 * if i < this.hearts { grow("heart" + i + "-" + this.hearts / 3) } else { 0.85 }; sign("heart", 0.055 + i * 0.062 - s / 2.0, 1.075 - s / 2.0, s, s, if i < this.hearts { "berry" } else { "#1d402a50" }); }
    let name = "" + this.field + ". " + field_of(this.field).name;
    text(name, 0.47, 1.077, fits(name, 0.4, 0.05), "ink");
    for i in 0..enough() { let on = i < this.ate; let s = if on { 0.036 } else { 0.026 }; plain_oval(0.71 + i * 0.043 - s / 2.0, 1.075 - s / 2.0, s, s, if on { "berry" } else { "#1d402a50" }); }
}

// Hedges: clipped bushes that stand up from the grass, dark at the foot and light on top, with a flower here and there
fn draw_hedges(cell) {
    for h in this.hedges {
        let x = h[1] * cell; let y = h[0] * cell; let w = h[3] * cell; let d = h[2] * cell;
        rect(x + cell * 0.12, y + cell * 0.3, w + cell * 0.06, d - cell * 0.06, cell * 0.42, "#1d402a4c");
        rect(x + cell * 0.03, y + cell * 0.08, w - cell * 0.06, d - cell * 0.08, cell * 0.4, mix("hedge", "#0c2418", 0.35));
        // (Its leafy edge, then its top)
        for r in 0..h[2] { for c in 0..h[3] { if r > 0 && r < h[2] - 1 && c > 0 && c < h[3] - 1 { continue; } let n = (h[0] + r) * 7 + (h[1] + c) * 3; for k in 0..4 { let s = cell * (0.5 + luck(n + k * 5) * 0.12); let a = k % 2; let b = k / 2; plain_oval((h[1] + c + 0.02 + a * 0.44) * cell, (h[0] + r - 0.1 + b * 0.4) * cell, s, s, mix("hedge", "hedge2", 0.25 + luck(n + k * 3) * 0.3)); } } }
        rect(x + cell * 0.14, y, w - cell * 0.28, d - cell * 0.3, cell * 0.3, mix("hedge", "hedge2", 0.5));
        for r in 0..h[2] { for c in 0..h[3] {
            let n = (h[0] + r) * 7 + (h[1] + c) * 3;
            let x = (h[1] + c + 0.5) * cell;
            let y = (h[0] + r + 0.4) * cell;
            for k in 0..3 { plain_sign("leaf", x + (luck(n + k * 31) - 0.75) * cell * 0.7, y + (luck(n + k * 17 + 5) - 0.75) * cell * 0.6, cell * 0.34, cell * 0.34, if k == 1 { "hedge3" } else { "hedge2" }, luck(n + k) * 360.0); }
            if n % 5 == 0 { plain_sign("flower", x - cell * 0.2, y - cell * 0.2, cell * 0.4, cell * 0.4, "#ffd9ec"); plain_oval(x - cell * 0.06, y - cell * 0.06, cell * 0.12, cell * 0.12, "sun"); }
        } }
    }
}
