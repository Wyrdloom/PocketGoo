// What a game's demo needs, whatever the game. Its on_frame begins with `if demo() { this.demo_frame(seconds); }` and gives
// true, and its demo_frame with `if this.demo_waits(seconds) { return; }`: then it's time for the next step. `auto` is how the
// demo goes: `n` counts the games it began, `wait` the seconds until its next step, `aim` is what it's about to press, `held`
// what it carries, and `say` the words of its banner once a game is over.

// Which of its levels a demo plays, in turn. A game has its own
fn demo_tour() { [0] }

// A game of its own, from the start, whatever was being played
fn demo_open(n) {
    let tour = demo_tour();
    let fresh = start(demo_level(tour[n % tour.len()]));
    for key in this.keys() { this.remove(key); }
    for key in fresh.keys() { this[key] = fresh[key]; }
    this.auto = #{ n: n, wait: 1.2, time: 1.2, aim: (), held: (), say: "" };
}

// Whether there's nothing to do yet
fn demo_waits(seconds) {
    if this.auto == () { this.demo_open(0); return true; }
    this.auto.wait -= seconds;
    if this.auto.wait <= 0.0 {
        if this.auto.say == "" { return false; }
        this.demo_open(this.auto.n + 1);
    } else if this.auto.held != () {
        let part = 1.0 - this.auto.wait / this.auto.time;
        part = part * part * (3.0 - 2.0 * part);
        this.auto.held.dx = this.auto.by[0] * part; this.auto.held.dy = this.auto.by[1] * part;
    }
    true
}

// Shows what it's about to press for a moment, and carries something that far, which then waits to be set down
fn demo_aims(aim, seconds) { this.auto.aim = aim; this.auto.wait = seconds; this.auto.time = seconds; }
fn demo_carries(id, dx, dy, seconds) { this.auto.held = #{ id: id, dx: 0.0, dy: 0.0 }; this.auto.by = [dx, dy]; this.auto.time = seconds; this.auto.wait = seconds; }
// What's being dragged, by a finger or by the demo
fn carried() { if demo() { if this.auto == () { () } else { this.auto.held } } else { drag() } }

// A game is over: its last words, with a cheer
fn demo_ends(words) { this.auto.aim = (); this.auto.held = (); this.auto.say = words; this.auto.wait = 4.5; fireworks(["#ffd23f", "#ff77ae", "#4fc3f0", "#7ed957"], 0.35); }

/* ---- Playing like an ordinary person ---- */
// A demo is competent, and the average person watching should still be able to do better. It thinks for a while, not the same
// each time, and now and then makes a choice that's reasonable but weaker than it could be, never one that looks broken. All of
// it is by random(), so a seed gives the same demo again, and none of it happens outside a demo, so rivals and hints are as
// good as ever. A game gives its own `chance` of a slip and picks the weaker choice. These are called as this.fn()

// Whether this choice is to be a weaker one. Two never come right after one, so it doesn't look lost
fn demo_slips(chance) {
    if !demo() { return false; }
    if (this.slip_rest ?? 0) > 0 { this.slip_rest -= 1; return false; }
    if random() >= chance { return false; }
    this.slip_rest = 2;
    true
}
// A moment to think, about `seconds` or longer, and now and then a good deal longer
fn demo_ponder(seconds) {
    if !demo() { return seconds; }
    let long = seconds * (0.9 + random() * 0.8);
    if random() < 0.15 { long += seconds * (0.8 + random()); }
    long
}
// How far off an aim or a touch is: most often a little, at most `much` to either side
fn demo_off(much) { if demo() { (random() + random() - 1.0) * much } else { 0.0 } }

/* ---- Lining up a shot, for demos and computer players ---- */
// How an aim gets from `from` to `to` as a person lines one up: it swings past by `swing`, comes back a little short, and
// settles. `t` goes from 0 to 1, and at 1 it's exactly `to`, so what's shot is what was planned
fn lined_up(from, to, swing, t) {
    let ease = |k| { let k = limit(k, 0.0, 1.0); k * k * (3.0 - 2.0 * k) };
    let over = to + swing; let short = to - swing * 0.35;
    if t >= 1.0 { to }
    else if t < 0.45 { from + (over - from) * ease.call(t / 0.45) }
    else if t < 0.58 { over }
    else if t < 0.8 { over + (short - over) * ease.call((t - 0.58) / 0.22) }
    else if t < 0.86 { short }
    else { short + (to - short) * ease.call((t - 0.86) / 0.14) }
}
// How a shot's strength builds: up past what's wanted by a little, and then back to it. From 0 to 1, as `t` does
fn built_up(from, to, t) {
    let ease = |k| { let k = limit(k, 0.0, 1.0); k * k * (3.0 - 2.0 * k) };
    let over = min(to + 0.08, 1.0);
    if t >= 1.0 { to }
    else if t < 0.7 { from + (over - from) * ease.call(t / 0.7) }
    else { over + (to - over) * ease.call((t - 0.7) / 0.3) }
}

// A ring that closes in on what's about to be pressed, seen on any color (as in game/watch.rs)
fn demo_ring(x, y, w, h, round) {
    let part = if this.auto.time > 0.0 { 1.0 - this.auto.wait / this.auto.time } else { 1.0 };
    let g = 0.008 + 0.03 * (1.0 - min(part * 2.5, 1.0));
    frame(x - g, y - g, w + g * 2.0, h + g * 2.0, round + g, 0.016, "#1b1236");
    frame(x - g + 0.003, y - g + 0.003, w + g * 2.0 - 0.006, h + g * 2.0 - 0.006, round + g - 0.003, 0.01, "#ffe45c");
}

// A demo that follows a plan. `auto.plan` is what's still to do: ["spot", id] presses a button, ["line", points] draws with a
// finger, each point as a part of the game's paper(), ["tap", x, y] presses a place in the view, and ["wait", seconds]. True
// when it's all done. The buttons are pressed by on_spot, and the paper by on_press, on_move, and on_release
fn demo_plays(seconds) {
    if this.demo_waits(seconds) { return false; }
    if this.auto.plan.len() == 0 { return true; }
    let step = this.auto.plan[0];
    switch step[0] {
        "wait" => { this.auto.plan.remove(0); this.auto.wait = step[1]; }
        "spot" => {
            if this.auto.aim == () { this.auto.ring = spot_named(this.spots(), step[1]); if this.auto.ring == () { this.auto.plan.remove(0); } else { this.demo_aims(step[1], 0.5); } }
            else { this.auto.plan.remove(0); this.demo_aims((), 0.25); this.on_spot(step[1]); }
        }
        "tap" => {
            if this.auto.aim == () { this.auto.ring = #{ x: step[1] - 0.05, y: step[2] - 0.05, w: 0.1, h: 0.1 }; this.demo_aims("tap", 0.7); }
            else { this.auto.plan.remove(0); this.demo_aims((), 0.3); this.on_press(step[1], step[2]); this.on_release(step[1], step[2]); }
        }
        _ => {
            // (As far as a hand goes in this time, through every point on the way)
            let p = paper(); let all = step[1]; let k = this.auto.at ?? 0;
            let at = |n| [p.x + all[n][0] * p.size, p.y + all[n][1] * p.size];
            if k == 0 { let to = at.call(0); this.auto.tip = to; this.auto.at = 1; this.on_press(to[0], to[1]); return false; }
            let left = seconds * 0.8;
            while k < all.len() {
                let to = at.call(k); let far = distance(this.auto.tip[0], this.auto.tip[1], to[0], to[1]);
                if far > left { let part = left / far; this.auto.tip = [mix_of(this.auto.tip[0], to[0], part), mix_of(this.auto.tip[1], to[1], part)]; break; }
                left -= far; k += 1; this.auto.tip = to; this.on_move(to[0], to[1]);
            }
            this.auto.at = k;
            if k == all.len() { this.on_release(this.auto.tip[0], this.auto.tip[1]); this.auto.plan.remove(0); this.auto.at = 0; this.auto.wait = 0.3; }
        }
    }
    false
}
fn mix_of(a, b, part) { a + (b - a) * part }
// A smooth line through some points
fn demo_curve(points) {
    let all = []; let n = points.len();
    for i in 0..n - 1 {
        let a = points[max(i - 1, 0)]; let b = points[i]; let c = points[i + 1]; let d = points[min(i + 2, n - 1)];
        for k in 0..7 {
            let t = k / 7.0; let one = [];
            for j in 0..2 { one.push(0.5 * (2.0 * b[j] + (c[j] - a[j]) * t + (2.0 * a[j] - 5.0 * b[j] + 4.0 * c[j] - d[j]) * t * t + (3.0 * b[j] - a[j] - 3.0 * c[j] + d[j]) * t * t * t)); }
            all.push(one);
        }
    }
    all.push(points[n - 1]);
    all
}
// A game with a map of levels: opens the next of the demo's, and at a level's end shows the card, then presses on. True while
// it's busy with that. `ended` says whether the level's card is up
fn demo_trek(seconds, ended) {
    if this.auto == () { this.demo_level_on(0); return true; }
    if this.talk.len() > 0 { this.hush(); }
    if this.demo_waits(seconds) { return true; }
    if !ended { return false; }
    if this.auto.aim == "on" { this.demo_level_on(this.auto.n + 1); }
    else if this.auto.aim == "end" { let all = this.trek_end_spots(); this.auto.ring = all[0]; this.demo_aims("on", 0.8); }
    else { this.demo_aims("end", 3.2); }
    true
}
fn demo_level_on(n) { let tour = demo_tour(); this.demo_open(n); this.trek_play(tour[n % tour.len()]); this.hush(); }
// Where a finger rests on the view, and how hard it presses
fn draw_finger(x, y, down) {
    let w = 0.12 - 0.025 * down;
    plain_oval(x - w / 2.0, y - w / 2.0, w, w, fade("#ffffff", 0.25 + 0.4 * down));
    ring(x - w / 2.0, y - w / 2.0, w, w, 0.009, "#1b1236"); ring(x - w / 2.0 + 0.008, y - w / 2.0 + 0.008, w - 0.016, w - 0.016, 0.006, "#ffe45c");
}

// What such a demo is about to press, or its brush, wet with a color
fn draw_demo_plan(color) {
    if !demo() || this.auto == () { return; }
    if this.auto.aim != () && this.auto.aim != "end" { let b = this.auto.ring; this.demo_ring(b.x, b.y, b.w, b.h, min(min(b.w, b.h) * 0.4, 0.05)); }
    else if (this.auto.at ?? 0) > 0 { draw_brush(this.auto.tip[0], this.auto.tip[1], color); }
}
// A paintbrush whose tip is at a place
fn draw_brush(x, y, color) {
    plain_oval(x - 0.03, y - 0.012, 0.075, 0.03, "#1d153830");
    tube([[x + 0.03, y - 0.05], [x + 0.13, y - 0.19]], 0.026, "#3f6fd8");
    tube([[x + 0.022, y - 0.036], [x + 0.036, y - 0.058]], 0.034, "#dfe4f0");
    sign("drop", x - 0.022, y - 0.045, 0.05, 0.062, color, 215);
}

// How a demo's game ended, on a ribbon whose middle is at `y`
fn demo_words(words, y) {
    let g = min(grow("demo " + words), 1.05);
    let w = 0.9 * g; let h = if words.len() > 26 { 0.17 } else { 0.12 };
    plain_rect(0.5 - w / 2.0 + 0.004, y - h / 2.0 + 0.012, w, h, 0.05, "#1d153840");
    rect(0.5 - w / 2.0, y - h / 2.0, w, h, 0.05, "#3a2a6e");
    if g < 0.6 { return; }
    for s in [-1, 1] { sign("star", 0.5 + s * 0.385 - 0.035, y - 0.035, 0.07, 0.07, "#ffc83d", s * 12.0 * wave(1.2, 0.0)); }
    if words.len() > 26 { text_box(words, 0.18, y - h / 2.0 + 0.015, 0.64, h - 0.03, 0.052, "#ffffff"); } else { text(words, 0.5, y + 0.002, fits(words, 0.64, 0.058), "#ffffff"); }
}
// The same for a demo of this file's, which the game's drawing ends with
fn demo_banner(y) { if demo() && this.auto != () && this.auto.say != "" { demo_words(this.auto.say, y + 0.06); } }

/* ---- For a land that's shown well under way, with next_press() ---- */

// Puts the game where content("demo")[i] says. `plan` is what's done next, one after another: the names of spots, or moves
fn watch_set(i) { let to = content("demo")[i]; for key in to.keys() { this[key] = to[key]; } this.plan = []; this.acts = 0; }

// The next thing in the plan, or () when it's all done. A spot that isn't there is passed over
fn from_plan() {
    let there = ();
    while (this.plan ?? []).len() > 0 {
        let next = this.plan.remove(0);
        if type_of(next) != "string" { return next; }
        if there == () { there = this.spots(); }
        for s in there { if s.id == next { return ["spot", next]; } }
    }
    ()
}
