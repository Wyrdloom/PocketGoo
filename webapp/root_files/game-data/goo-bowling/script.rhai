// Goo Bowling. The lane lies along Z, with the goo near the front and the pins at the far end. What stands and falls is moved
// by the engine's `tumble`, in steps of one size. A trick lane in `content.lanes` is a list of parts, each with its kind first:
//   pin x z up          a pin, on something so high        pins x z rows         a triangle of them, its tip at the front
//   wall x z w h d      a block that stays                 post x z size bounce  a round one, which kicks with a bounce over 1
//   door x z w to every a block that slides there and back row x z to_x to_z n   dominoes from one place to another
//   tower x z wide high cans in a pile                     crate x z size        a heavy box
//   jump x z w          a slope to fly off                 gap z d               no lane there
//   rails z to_z        walls along both sides             wind push             sideways, all along the lane

fn step() { 0.016666667 }
fn half_wide() { 1.9 }
fn home() { 7.6 }
fn front_pin() { -11.0 }
// Where the lane ends, and the front of the padded wall on the other side of the pit
fn lane_end() { -15.1 }
fn pad() { -17.75 }

fn start(puzzle) {
    let me = #{ screen: "menu", mode: "ten", talk: [], told: [], said: 0, time: 0.0, over: 0.0, phase: "aim", x: 0.0, aim: 0.0, power: 0.6, trick: "", sling: (), keys: false, lean: 0.0, goos: [], things: [], solids: [], doors: [], now: (), taken: 0,
        players: [], turn: 0, keys_aim: false, charging: false, charge_way: 1.0, frame: 0, rolled: 0.0, hush: 0.0, note: "", note_time: 0.0, think: 0.0, plan: (), before: [], friends: 1, foe: 0, best: 0, beaten: 0,
        lane: 1, reached: 1, stars: [], page: 0, thrown: 0, won: 0, last_x: 0.0, look: [0.0, 0.0], split_done: false, hurt: 0.0, showing: false, calm: 0.0 };
    me.begin_ten(1, 0);
    me.screen = "menu";
    me
}

/* ---- Scoring ---- */

// The rolls of each of ten frames, from all of a player's rolls
fn frames_of(rolls) {
    let all = []; let i = 0;
    for f in 0..10 {
        if i >= rolls.len() { break; }
        if f == 9 { all.push(rolls.extract(i)); break; }
        if rolls[i] == 10 { all.push([10]); i += 1; } else { all.push(rolls.extract(i, 2)); i += 2; }
    }
    all
}
// The score after each frame, as far as it's known: a strike counts the next two rolls too, and a spare the next one
fn sums_of(rolls) {
    let all = []; let i = 0; let sum = 0;
    for f in 0..10 {
        if i >= rolls.len() { break; }
        let strike = rolls[i] == 10;
        let need = if strike || (i + 1 < rolls.len() && rolls[i] + rolls[i + 1] == 10) { 3 } else { 2 };
        if i + need > rolls.len() { break; }
        for k in 0..need { sum += rolls[i + k]; }
        all.push(sum);
        i += if strike { 1 } else { 2 };
    }
    all
}
fn total_of(rolls) { let all = sums_of(rolls); if all.len() == 0 { let n = 0; for r in rolls { n += r; } n } else { all[all.len() - 1] } }
// Whether a frame is over, from its rolls and which one it is
fn frame_done(rolls, f) {
    let n = rolls.len();
    if n == 0 { return false; }
    if f < 9 { return n == 2 || rolls[0] == 10; }
    if n == 3 { return true; }
    n == 2 && rolls[0] + rolls[1] < 10
}
fn mark_of(frame, k, f) {
    let r = frame[k];
    if r == 10 && (k == 0 || (f == 9 && (frame[k - 1] == 10 || (k == 2 && frame[0] + frame[1] == 10)))) { return "X"; }
    if k > 0 && frame[k - 1] + r == 10 && !(f == 9 && k == 2 && frame[0] != 10) && !(k == 2 && frame[1] == 10) { return "/"; }
    if r == 0 { "-" } else { "" + r }
}

/* ---- Setting up ---- */

fn new_player(kind, i) {
    let looks = [["You", "hero", "round"], ["Orange", "second", "one"], ["Green", "third", "slits"], ["Purple", "fourth", "round"]];
    if kind == "foe" { let f = content("foes")[i]; #{ name: f.name, color: f.color, eyes: f.eyes, foe: i, rolls: [], tricks: ["big", "split", "sticky"] } }
    else { #{ name: looks[i][0], color: looks[i][1], eyes: looks[i][2], foe: -1, rolls: [], tricks: ["big", "split", "sticky"] } }
}
// Ten pins, for so many friends, or against one of the computer's goos (1 to 3)
fn begin_ten(friends, foe) {
    this.mode = "ten"; this.screen = "play"; this.friends = friends; this.foe = foe;
    this.players = [];
    for i in 0..friends { this.players.push(new_player("you", i)); }
    if friends > 1 || demo() { this.players[0].name = "Blue"; }
    if foe > 0 { this.players.push(new_player("foe", foe - 1)); }
    this.turn = 0; this.frame = 0;
    this.now = #{ theme: "alley", parts: [["pins", 0, front_pin(), 4]], tricks: [], name: "Ten Pins" };
    this.set_up();
    this.next_roll();
}
// Those without end come from the lane maker, each from a seed that a bot cleared it with every time (see the test
// `prints_the_lanes_that_can_be_cleared`). Past the last of those they come again, with left and right the other way round
fn lane_of(n) {
    let hand = content("lanes").len(); let good = content("cleared");
    if n <= hand { return make_level(n); }
    let i = n - hand - 1; let k = i % good.len();
    let lane = make_level(k + 1, good[k]);
    if (i / good.len()) % 2 == 1 { for j in 0..lane.parts.len() { let p = lane.parts[j]; if ["pin", "pins", "wall", "post", "tower", "crate", "wind"].contains(p[0]) { lane.parts[j][1] = -p[1]; } } }
    lane
}
fn begin_lane(n) {
    this.mode = "lane"; this.screen = "play"; this.lane = n; this.thrown = 0; this.won = 0;
    this.now = lane_of(n);
    this.players = [new_player("you", 0)]; this.turn = 0;
    this.set_up();
    this.next_roll();
    if n > content("lanes").len() { this.tell("wild"); } else { this.tell("lane" + n); }
}

fn add_pin(x, y, z) { this.things.push(#{ form: "pin", show: "pin", x: x * 1.0, y: y + 0.6, z: z * 1.0, w: 0.42, h: 1.2, weight: 1.5, bounce: 0.35, grip: 0.5, n: this.things.len(), up: 1.0, asleep: true, home: [x * 1.0, y + 0.6, z * 1.0] }); }
fn add_solid(x, y, z, w, h, d, map) { map.x = x * 1.0; map.y = y * 1.0; map.z = z * 1.0; map.w = w; map.h = h; map.d = d; this.solids.push(map); }

fn set_up() {
    this.things = []; this.solids = []; this.doors = []; this.goos = [];
    // The lane, in pieces when there's a gap in it
    let from = 10.0; let gaps = [];
    for p in this.now.parts { if p[0] == "gap" { gaps.push(p); } }
    gaps.sort(|a, b| if a[1] > b[1] { -1 } else { 1 });
    let ends = []; for g in gaps { ends.push([from, g[1] + g[2] / 2.0]); from = g[1] - g[2] / 2.0; }
    ends.push([from, lane_end()]);
    for e in ends { this.add_solid(0, -0.25, (e[0] + e[1]) / 2.0, half_wide() * 2.0, 0.5, e[0] - e[1], #{ show: "lane", grip: 0.35, bounce: 0.1 }); }
    // What's beside it, and behind the pins
    for s in [-1, 1] { this.add_solid(s * 3.0, 0.0, -3.5, 0.4, 1.4, 29.0, #{ show: "side", bounce: 0.3 }); }
    this.add_solid(0, 1.2, pad() - 0.3, 6.4, 5.0, 0.6, #{ show: "back", bounce: 0.0, grip: 0.0 });
    for p in this.now.parts { this.place(p); }
}
fn place(p) {
    switch p[0] {
        "pin" => this.add_pin(p[1], if p.len() > 3 { p[3] * 1.0 } else { 0.0 }, p[2]),
        "pins" => for r in 0..p[3] { for i in 0..=r { this.add_pin(p[1] + (i - r / 2.0) * 0.94, 0.0, p[2] - r * 0.82); } },
        "wall" => this.add_solid(p[1], p[4] / 2.0, p[2], p[3], p[4], p[5], #{ show: "wall", bounce: 0.35 }),
        "post" => this.add_solid(p[1], 0.6, p[2], p[3], 1.2, p[3], #{ form: "can", show: "post", bounce: p[4] }),
        "door" => { this.doors.push([this.solids.len(), p[1], p[4], p[5]]); this.add_solid(p[1], 0.65, p[2], p[3], 1.3, 0.4, #{ show: "door", bounce: 0.4 }); }
        "row" => for i in 0..p[5] {
            let t = i * 1.0 / (p[5] - 1);
            this.things.push(#{ form: "block", show: "domino", x: p[1] + (p[3] - p[1]) * t, y: 0.62, z: p[2] + (p[4] - p[2]) * t, w: 0.75, h: 1.24, d: 0.2, turn: atan(p[3] - p[1], p[4] - p[2]) * 57.29578, weight: 0.7, grip: 0.5, n: this.things.len(), up: 1.0, asleep: true });
        },
        "tower" => for r in 0..p[4] { for i in 0..(p[3] - r) { this.things.push(#{ form: "can", show: "can", x: p[1] + (i - (p[3] - r - 1) / 2.0) * 0.72, y: 0.4 + r * 0.8, z: p[2] * 1.0, w: 0.66, h: 0.8, weight: 0.35, n: this.things.len(), up: 1.0, asleep: true }); } },
        "crate" => this.things.push(#{ form: "block", show: "crate", x: p[1] * 1.0, y: p[3] / 2.0, z: p[2] * 1.0, w: p[3], h: p[3], d: p[3], weight: p[3] * p[3] * p[3] * 2.4, n: this.things.len(), up: 1.0, asleep: true }),
        "jump" => { this.add_solid(p[1], 0.12, p[2], p[3], 0.3, 3.0, #{ show: "jump", tilt: 13.0, grip: 0.3, bounce: 0.0 }); }
        "rails" => for s in [-1, 1] { this.add_solid(s * (half_wide() + 0.12), 0.35, (p[1] + p[2]) / 2.0, 0.24, 0.9, abs(p[1] - p[2]), #{ show: "rail", bounce: 0.75 }); },
        "king" => { this.add_pin(p[1], 0.0, p[2]); let i = this.things.len() - 1; this.things[i].king = true; this.things[i].w = 0.85; this.things[i].h = 1.9; this.things[i].y = 0.95; this.things[i].home[1] = 0.95; this.things[i].weight = 3.2; }
        _ => {}
    }
}

// What's still standing gets up straight, what fell is cleared away, and it's time to aim
fn next_roll() {
    this.phase = "aim"; this.goos = []; this.rolled = 0.0; this.sling = (); this.lean = 0.0; this.split_done = false; this.think = 0.0; this.plan = (); this.calm = 0.0; this.hurt = 0.0;
    this.look = [0.0, 0.0];
    if this.mode == "ten" {
        // (Each roll begins in the middle, as the last one may have been somebody else's. On a trick lane it stays, to try a little to the side)
        this.x = 0.0; this.aim = 0.0;
        let me = this.players[this.turn];
        let all = frames_of(me.rolls);
        let f = this.frame;
        let these = if f < all.len() { all[f] } else { [] };
        let sum = 0; for r in these { sum += r; }
        // (In the last frame, ten down puts them all up again)
        if these.len() == 0 || (sum % 10 == 0 && sum > 0) { this.set_up(); } else { this.tidy(); }
    } else { this.tidy(); }
    this.taken = this.standing();
    if this.trick != "" && !this.tricks().contains(this.trick) { this.trick = ""; }
}
fn tidy() {
    let left = [];
    for t in this.things {
        if t.show == "pin" && fallen(t) { continue; }
        if t.show == "pin" { t = this.upright(t, t.home); }
        left.push(t);
    }
    let pins = left.filter(|t| t.show == "pin");
    // Everything but the pins is put back as it was
    this.set_up();
    this.things = this.things.filter(|t| t.show != "pin") + pins;
}
fn upright(t, at) { t.x = at[0]; t.y = at[1]; t.z = at[2]; t.held_at = (); t.turn = 0.0; t.tilt = 0.0; t.roll = 0.0; t.vx = 0.0; t.vy = 0.0; t.vz = 0.0; t.sx = 0.0; t.sy = 0.0; t.sz = 0.0; t.up = 1.0; t.asleep = true; t.hit = 0.0; t }
fn fallen(t) { t.up < 0.75 || t.y < t.home[1] - 0.25 }
fn standing() { let n = 0; for t in this.things { if t.show == "pin" && !fallen(t) { n += 1; } } n }
fn tricks() { if this.mode == "ten" { this.players[this.turn].tricks } else { this.now.tricks } }
fn is_foe() { this.mode == "ten" && this.players[this.turn].foe >= 0 }

/* ---- Rolling ---- */

fn throw_speed(power) { 9.0 + power * 10.0 }
// How big a goo rolls: smaller at ten pins, where strikes would come too easily
fn goo_size() { if this.trick == "big" { 1.25 } else if this.mode == "ten" { 0.7 } else { 0.86 } }
fn throw_goo() {
    let v = throw_speed(this.power);
    let ten = this.mode == "ten"; let size = this.goo_size();
    let vx = sin(this.aim) * v; let vz = -cos(this.aim) * v;
    this.goos = [#{ form: "ball", show: "goo", x: this.x, y: size / 2.0, z: home(), vx: vx, vy: 0.0, vz: vz, sx: vz / size * 2.0, sy: 0.0, sz: -vx / size * 2.0, size: size, w: size, weight: if this.trick == "big" { 16.0 } else if ten { 4.0 } else { 7.0 }, bounce: 0.2, grip: 0.4, sticky: this.trick == "sticky", hit: 0.0 }];
    this.phase = "roll"; this.rolled = 0.0; this.over = 0.0; this.calm = 0.0; this.thrown += 1; this.hurt = 0.0;
    if this.mode == "ten" && this.trick != "" { let left = []; for t in this.players[this.turn].tricks { if t != this.trick { left.push(t); } } this.players[this.turn].tricks = left; }
    sound(if this.trick == "" { "throw" } else { this.trick });
}
fn split_now() {
    if this.phase != "roll" || this.trick != "split" || this.split_done || this.goos.len() != 1 || this.rolled < 0.1 { return false; }
    this.split_done = true;
    let b = this.goos[0]; let two = [];
    for s in [-1, 1] { let c = b; c.size = 0.66; c.w = 0.66; c.h = 0.66; c.d = 0.66; c.weight = 4.5; c.x += s * 0.36; c.vx += s * 2.0; c.y = max(b.y - 0.1, 0.33); c.held_at = (); two.push(c); }
    this.goos = two;
    sound("split"); true
}

fn moving_solids(time) {
    let all = this.solids;
    for d in this.doors { let a = time / d[3] * 6.283185; all[d[0]].x = d[1] + (d[2] - d[1]) * (0.5 - 0.5 * cos(a)); all[d[0]].vx = (d[2] - d[1]) * 0.5 * sin(a) * 6.283185 / d[3]; }
    all
}
fn wind_now() { let w = 0.0; for p in this.now.parts { if p[0] == "wind" { w += p[1]; } } w }

fn one_step() {
    let dt = step();
    this.time += dt; this.rolled += dt;
    // It leans a little the way you do, until it meets something
    if this.lean != 0.0 && this.hurt == 0.0 {
        for i in 0..this.goos.len() { let g = this.goos[i]; if g.z > front_pin() - 3.0 && g.y > -0.2 { g.vx += this.lean * 3.4 * dt; g.sz = -g.vx / g.size * 2.0; this.goos[i] = g; } }
    }
    if this.trick == "split" && !this.split_done && this.goos.len() > 0 && this.goos[0].z < -4.0 { this.split_now(); }
    let wind = this.wind_now();
    let list = this.goos + this.things;
    if wind != 0.0 && !(this.goos.len() > 0 && this.goos[0].z < front_pin() + 1.0) { for i in 0..this.goos.len() { list[i].vx += wind * dt; } }
    list = tumble(list, #{ floor: -1.1, pull: 22, solids: this.moving_solids(this.time) }, dt);
    // Past the end of the lane there's a pit, and what lands in it stays: the pad behind it takes all the speed out
    for i in 0..list.len() { if list[i].z < lane_end() && list[i].vz > 0.0 { list[i].vz = 0.0; } }
    let n = this.goos.len(); let was = this.standing();
    this.goos = list.extract(0, n); this.things = list.extract(n);
    let hit = 0.0;
    for g in this.goos { if g.hit > hit { hit = g.hit; } if g.touch >= n && g.touch < list.len() && g.hit > 1.0 && this.hurt == 0.0 { this.hurt = this.rolled; } }
    if hit > 2.0 { sound(if hit > 6.0 { "crash" } else { "knock" }); }
    let now = this.standing();
    if now < was { sound("pin"); }
    if this.mode == "lane" && now == 0 && this.won == 0 { this.keep_lane(); }
    // It's over once all of it lies still, or after a while
    let still = true;
    for g in this.goos { if g.z > lane_end() && g.y > -0.5 && distance(0, 0, g.vx, g.vz) > 0.35 { still = false; } }
    for t in this.things { if !t.asleep && t.y > -0.5 && t.up > 0.2 { still = false; } }
    this.calm = if still { this.calm + dt } else { 0.0 };
    if (this.calm > 0.6 && this.rolled > 1.2) || this.rolled > 9.0 { this.rolled_out(); }
}

fn rolled_out() {
    let fell = this.taken - this.standing();
    this.phase = "after"; this.hush = 1.5;
    if this.mode == "lane" {
        let left = this.standing();
        // (A demo doesn't stay on a lane that won't come down)
        if left == 0 || this.won > 0 || demo() && this.thrown >= 5 { this.lane_done(); return; }
        this.say(if fell == 0 { pick(content("misses")) } else { left + " to go!" });
        this.hush = 0.9;
        return;
    }
    let p = this.players[this.turn];
    p.rolls.push(fell);
    let these = frames_of(p.rolls)[this.frame];
    let k = these.len() - 1;
    let m = mark_of(these, k, this.frame);
    if m == "X" { this.say("Strike!"); sound("strike"); sound("cheer"); fireworks(["star", "hero", "second", "light"], 0.5); if this.trick == "" && p.tricks.len() < 3 { for t in ["big", "split", "sticky"] { if !p.tricks.contains(t) { p.tricks.push(t); break; } } } }
    else if m == "/" { this.say("Spare!"); sound("spare"); sound("cheer"); fireworks(["star", "light"], 0.5); }
    else { this.say(if fell == 0 { pick(content("misses")) } else { fell + if fell == 1 { " pin" } else { " pins" } }); }
    this.players[this.turn] = p;
    if this.frame == 9 && this.turn == this.players.len() - 1 && frame_done(these, 9) { this.keep_game(); }
}
fn say(words) { this.note = words; this.note_time = 1.6; }

fn go_on_playing() {
    if this.mode == "lane" { this.next_roll(); return; }
    let these = frames_of(this.players[this.turn].rolls)[this.frame];
    if frame_done(these, this.frame) {
        this.turn += 1;
        if this.turn >= this.players.len() { this.turn = 0; this.frame += 1; }
        if this.frame >= 10 { this.game_done(); return; }
    }
    this.next_roll();
}
fn game_done() {
    this.show_wait = 5.0;
    this.frame = 9; this.turn = 0; this.screen = "end"; this.phase = "done"; sound("win"); sound("cheer");
    this.keep_game();
    if this.foe > 0 && this.beats_foe() { this.tell("beat" + this.foe); }
}
fn beats_foe() { total_of(this.players[0].rolls) > total_of(this.players[1].rolls) }
// A score, and a lane's stars, are kept as soon as they're certain, so nothing pressed before the end card can lose them
fn keep_game() {
    if this.friends == 1 { this.best = max(this.best, total_of(this.players[0].rolls)); }
    if this.foe > 0 && this.beats_foe() { this.beaten = max(this.beaten, this.foe); }
}
fn stars_for(n) { let s = this.now.stars; if n <= s[0] { 3 } else if n <= s[1] { 2 } else { 1 } }
fn keep_lane() {
    this.won = if this.standing() > 0 { 1 } else { this.stars_for(this.thrown) };
    while this.stars.len() < this.lane { this.stars.push(0); }
    this.stars[this.lane - 1] = max(this.stars[this.lane - 1], this.won);
    this.reached = max(this.reached, this.lane + 1);
}
fn lane_done() {
    this.show_wait = 4.0;
    if this.won == 0 { this.keep_lane(); }
    this.screen = "end"; this.phase = "done"; sound("win"); sound("cheer"); fireworks(["star", "hero", "second", "light"], 0.5);
    if this.lane == content("lanes").len() { this.tell("end"); }
}
// After a good many goos it's fine to go on
fn may_go_on() { this.mode == "lane" && this.phase == "aim" && this.thrown >= this.now.stars[1] + 2 }

/* ---- Time ---- */

fn on_frame(seconds) {
    if demo() { return this.demo_frame(seconds); }
    if this.talk_frame(seconds) { return true; }
    if this.screen != "play" { return false; }
    this.play_frame(seconds)
}
fn play_frame(seconds) {
    this.note_time = max(this.note_time - seconds, 0.0);
    if this.phase == "aim" {
        this.time += seconds;
        if demo() { this.demo_aims(seconds); return true; }
        if this.is_foe() { this.foe_aims(seconds); return true; }
        // Held keys move and turn it a little at a time
        let move = 0.0; if this.held_way("ArrowLeft") || pressing("left") { move -= 1.0; } if this.held_way("ArrowRight") || pressing("right") { move += 1.0; }
        if move != 0.0 { if this.keys_aim { this.aim = limit(this.aim + move * seconds * 0.16, -0.3, 0.3); } else { this.x = limit(this.x + move * seconds * 1.7, -1.35, 1.35); } }
        if this.charging { this.power = this.power + seconds * 0.8 * this.charge_way; if this.power >= 1.0 { this.power = 1.0; this.charge_way = -1.0; } if this.power <= 0.0 { this.power = 0.0; this.charge_way = 1.0; } }
        return true;
    }
    if this.phase == "roll" {
        let lean = 0.0;
        if !this.is_foe() && !demo() {
            if this.held_way("ArrowLeft") { lean -= 1.0; } if this.held_way("ArrowRight") { lean += 1.0; }
            for f in fingers() { lean = if f.x < 0.4 { -1.0 } else if f.x > 0.6 { 1.0 } else { 0.0 }; }
        } else if this.plan != () { lean = if demo() { this.demo_leans() } else { this.foe_leans() }; }
        this.lean = lean;
        this.over = min(this.over + seconds, 0.07);
        while this.over >= step() && this.phase == "roll" { this.over -= step(); this.one_step(); }
        this.follow(seconds);
        return true;
    }
    if this.phase == "after" { this.hush -= seconds; this.follow(seconds); if this.hush <= 0.0 { this.go_on_playing(); } return true; }
    false
}
fn held_way(key) { held(key) || held("2:" + key) }
fn follow(seconds) {
    // The view goes along with the goo, and stops short of the pins to see them fall
    let far = 0.0; if this.goos.len() > 0 { far = limit(home() - this.goos[0].z, 0.0, 13.2); }
    if this.phase == "after" || this.look[0] > far { far = this.look[0]; }
    this.look[0] += (far - this.look[0]) * min(seconds * 6.0, 1.0);
}

/* ---- The computer's goos ---- */

fn foe_aims(seconds) {
    let f = content("foes")[this.players[this.turn].foe];
    if this.plan == () { this.was_at = [this.x, this.aim, this.power]; this.think = 0.0; this.plan = this.good_roll(f.off); let some = this.players[this.turn].tricks; this.trick = ""; if some.len() > 0 && this.standing() < 10 && this.standing() > 1 && random() < f.trick { this.trick = pick(some); } }
    this.think += seconds;
    this.line_up(this.think);
    if this.think > 2.8 { this.x = this.plan[0]; this.aim = this.plan[1]; this.power = this.plan[2]; this.throw_goo(); }
}
// A goo lines up as a person does: it steps across, swings its aim past and back, and then builds up its strength
fn line_up(t) {
    // (A game kept from before has no note of where it began)
    if this.was_at == () { this.was_at = [this.x, this.aim, this.power]; }
    let plan = this.plan; let was = this.was_at;
    let part = limit(t / 0.8, 0.0, 1.0); part = part * part * (3.0 - 2.0 * part);
    this.x = was[0] + (plan[0] - was[0]) * part;
    this.aim = limit(lined_up(was[1], plan[1], if plan[0] > 0.0 { -0.09 } else { 0.09 }, (t - 0.4) / 1.5), -0.3, 0.3);
    this.power = if t < 1.8 { 0.0 } else { built_up(0.0, plan[2], (t - 1.8) / 0.8) };
}
// Some of them lean too, back toward where they meant to go
fn foe_leans() { this.leans_by(content("foes")[this.players[this.turn].foe].leans) }
fn leans_by(much) {
    if much == 0.0 || this.goos.len() != 1 { return 0.0; }
    let g = this.goos[0]; if g.vz > -2.0 { return 0.0; }
    let miss = g.x + g.vx * (g.z - this.plan[4]) / -g.vz - this.plan[3];
    if abs(miss) < 0.06 { 0.0 } else { if miss > 0.0 { -much } else { much } }
}
// Where to stand, which way, and how hard, to hit what's left. `off` is how far wrong it may be
fn good_roll(off) {
    let left = this.things.filter(|t| t.show == "pin" && !fallen(t));
    let wrong = || (random() + random() - 1.0) * off;
    if left.len() == 0 { return [0.0, 0.0, 0.7, 0.0, 0.0]; }
    let x = 0.0; let to_x = 0.0; let z = front_pin() + 0.6;
    if left.len() >= 9 { let s = if random(2) == 0 { 1.0 } else { -1.0 }; x = s * 0.75; }
    else {
        // The one in front, a little to the side the others are on
        let best = left[0]; let mid = 0.0;
        for t in left { mid += t.x / left.len(); if t.z > best.z + 0.1 || (abs(t.z - best.z) <= 0.1 && abs(t.x - mid) < abs(best.x - mid)) { best = t; } }
        to_x = best.x - limit(mid - best.x, -0.34, 0.34) * 0.6; z = best.z + 0.5;
        x = limit(to_x * 0.5, -1.2, 1.2);
    }
    let true_x = to_x; to_x += wrong.call();
    [x, atan(to_x - x, home() - z), limit(0.72 + wrong.call() * 0.3, 0.3, 1.0), true_x, z]
}

/* ---- A demo ---- */
// Both sides of ten pins roll a little worse than Rolla does, with a poor one now and then, and then some trick lanes, and so
// on for ever. Each roll shows where it's aimed for a second first, starts a little wide, and is leaned back in, so that it curves

// The goo in the middle, whose aim a demo's is near
fn demo_foe() { 1 }
fn demo_match() {
    this.trick = ""; this.charging = false; this.keys = false; this.note_time = 0.0; this.lanes_left = 0;
    this.begin_ten(1, this.demo_foe() + 1);
    this.players[0].name = "Blue";
}
// The lanes made by hand, the liveliest first, and then those without end
fn demo_lane(k) { let order = [11, 5, 8, 2, 12, 9, 4, 6, 10, 7, 3, 1]; if k < order.len() { order[k] } else { k + 1 } }
fn demo_begin_lane() {
    this.trick = "";
    this.begin_lane(demo_lane(this.lanes_shown));
    this.players[0].name = "Blue";
    this.lanes_shown += 1; this.lanes_left -= 1;
}
fn demo_frame(seconds) {
    if this.demo_run != true { this.demo_run = true; this.lanes_shown = 0; this.demo_match(); }
    else if this.screen == "play" { this.play_frame(seconds); }
    else {
        this.show_wait -= seconds;
        if this.show_wait <= 0.0 {
            if this.screen == "end" && this.mode == "ten" {
                // The map of the trick lanes shows for a moment, on the way to some of them
                let n = demo_lane(this.lanes_shown);
                this.reached = max(this.reached, n); this.page = limit((n - 1) / lanes_each(), 0, lane_pages() - 1);
                this.lanes_left = 3; this.screen = "map"; this.show_wait = 2.0;
            } else if this.screen == "map" || this.screen == "end" && this.lanes_left > 0 { this.demo_begin_lane(); }
            else { this.demo_match(); }
        }
    }
    // (Nobody is there to read the story)
    if this.talking() { this.hush(); }
    true
}
fn demo_aims(seconds) {
    if this.plan == () { this.was_at = [this.x, this.aim, this.power]; this.trick = ""; this.plan = this.demo_plan(); this.think = 0.0; this.demo_hold = 2.4 + this.demo_ponder(0.4); }
    this.think += seconds;
    let plan = this.plan;
    if this.think > 0.3 && this.trick != plan[5] { this.trick = plan[5]; if this.trick != "" { sound(this.trick); } }
    // It lines up, and then keeps still to be looked at
    this.line_up(this.think);
    // (A door that slides is waited for)
    if this.think > this.demo_hold && (this.think > 9.0 || this.doors_open(plan)) { this.throw_goo(); }
}
// Whether every door will be out of the way once the goo gets to it
fn doors_open(plan) {
    let pace = throw_speed(plan[2]);
    for d in this.doors {
        let s = this.solids[d[0]]; let far = home() - s.z;
        let at = d[1] + (d[2] - d[1]) * (0.5 - 0.5 * cos((this.time + far / pace) / d[3] * 6.283185));
        if abs(plan[0] + tan(plan[1]) * far - at) <= s.w / 2.0 + 0.55 { return false; }
    }
    true
}
// [where to stand, which way, how hard, where it should get to, how far down, the trick, where leaning may begin]
fn demo_plan() {
    // (A poor roll is one that's further off, as anybody's is now and then)
    let off = content("foes")[this.demo_foe()].off * if this.demo_slips(0.2) { 1.6 } else { 0.8 };
    let wrong = || (random() + random() - 1.0) * off;
    let left = this.things.filter(|t| t.show == "pin" && !fallen(t));
    if left.len() == 0 { return [0.0, 0.0, 0.7, 0.0, front_pin(), "", 7.6]; }
    let mid = 0.0; for t in left { mid += t.x / left.len(); }
    let wide = 0.0; for t in left { wide = max(wide, abs(t.x - mid)); }
    let best = left[0]; for t in left { if t.z - abs(t.x) * 0.1 > best.z - abs(best.x) * 0.1 { best = t; } }
    let ten = this.mode == "ten"; let full = ten && left.len() >= 9;
    let some = this.tricks(); let trick = "";
    if full { let want = if this.frame == 1 { "sticky" } else if this.frame == 3 { "big" } else if this.frame == 5 { "split" } else { "" }; if some.contains(want) { trick = want; } }
    else if left.len() > 1 && wide > 0.9 && some.contains("split") { trick = "split"; }
    else if left.len() > 1 && some.contains("big") { trick = "big"; }
    else if (left.len() > 2 || ten && left.len() > 1) && some.contains("sticky") { trick = "sticky"; }
    let side = if random(2) == 0 { 1.0 } else { -1.0 };
    let x = 0.0; let to = 0.0; let z = best.z + 0.5;
    if full { x = side * 0.75; to = side * 0.12; }
    else if ten { to = best.x - limit(mid - best.x, -0.34, 0.34) * 0.6; x = limit(to * 0.5 + side * 0.4, -1.2, 1.2); }
    else {
        // A trick lane: a new place to stand after each miss
        x = if this.thrown == 0 && left.len() >= 9 { 0.75 } else { (random() + random() - 1.0) * 1.2 };
        to = best.x + limit(mid - best.x, -0.3, 0.3) * 0.7;
    }
    if trick == "split" { to = mid; }
    to += wrong.call() * if ten { 1.0 } else { 0.5 };
    // Ten pins has nothing in the way, so it can start wide and curve back. (Halves can't be leaned)
    let wide_of = if ten && trick != "split" { if x > to { -0.55 } else { 0.55 } } else { 0.0 };
    let aim = limit(atan(to + wide_of - x, home() - z), -0.3, 0.3);
    // Around what stands in the way: past it on the open side first, then over to the pin
    let past = 7.6;
    for s in this.solids {
        if (s.show == "wall" || s.show == "post") && s.z > best.z {
            let half = s.w / 2.0 + 0.5;
            if abs(x + tan(aim) * (home() - s.z) - s.x) < half {
                let by = if abs(s.x) < 0.2 { side } else if s.x > 0.0 { -1.0 } else { 1.0 };
                by = limit(s.x + by * (half + 0.12), -1.7, 1.7);
                x = limit(by, -1.35, 1.35); aim = atan(by - x, home() - s.z); past = s.z + 0.2;
            }
        }
    }
    let power = if past < 7.0 { 0.45 } else if ten { 0.85 } else { 0.75 };
    [x, aim, limit(power + wrong.call() * 0.2, 0.3, 1.0), to, z, trick, past]
}
fn demo_leans() {
    if this.goos.len() != 1 || this.goos[0].z >= this.plan[6] || this.goos[0].z <= this.plan[4] { return 0.0; }
    // (It leans back in less than the best do, so a curve doesn't always come all the way)
    this.leans_by(0.6)
}

/* ---- Pressing things ---- */

fn lanes_each() { 6 }
fn lane_pages() { content("lanes").len() / lanes_each() }
fn map_data() {
    let first = this.page * lanes_each() + 1; let names = [];
    for i in 0..lanes_each() { names.push(content("lanes")[first - 1 + i].name); }
    #{ title: ["Seaside Lanes", "Gloomy Lanes"][this.page], places: map_places(lanes_each(), 0.22, 0.36, 0.56, view_height() - 0.72), names: names, stars: this.stars, reached: min(this.reached, content("lanes").len()), now: this.reached, first: first, each: "Lane", size: 0.15 }
}
fn end_buttons() {
    if this.mode == "ten" { [["again", "Again"], ["menu", "Menu"]] }
    else { [["on", if this.lane == content("lanes").len() { "The Long Hall" } else { "Next Lane" }], ["again", "Again"], ["map", "Map"]] }
}
fn spots() {
    let h = view_height();
    if this.talking() { return talk_spots(); }
    if this.screen == "end" { return card_spots(this.end_buttons()); }
    if this.screen == "menu" {
        let all = [#{ id: "alone", x: 0.06, y: 0.5, w: 0.88, h: 0.13, label: "Ten pins, alone" }];
        for i in 0..3 { let f = content("foes")[i]; all.push(#{ id: "foe" + (i + 1), x: 0.06 + i * 0.3, y: 0.71, w: 0.28, h: 0.24, label: "Ten pins against " + f.name + ", " + f.about }); }
        for i in 2..5 { all.push(#{ id: "friends" + i, x: 0.06 + (i - 2) * 0.3, y: 1.03, w: 0.28, h: 0.13, label: "Ten pins for " + counted(i, "friend") + ", taking turns" }); }
        all.push(#{ id: "lanes", x: 0.06, y: h - 0.22, w: 0.88, h: 0.15, label: "Trick lanes" });
        return all;
    }
    if this.screen == "map" {
        let all = [];
        for s in map_spots(this.map_data()) { if s.id != "close" { all.push(s); } }
        if this.page > 0 { all.push(#{ id: "before", x: 0.03, y: 0.03, w: 0.13, h: 0.13, label: "The page before" }); }
        if this.page < lane_pages() - 1 { all.push(#{ id: "after", x: 0.84, y: 0.03, w: 0.13, h: 0.13, label: "The next page" }); }
        all.push(#{ id: "menu", x: 0.05, y: h - 0.17, w: 0.28, h: 0.13, label: "Back to the menu" });
        let n = content("lanes").len();
        all.push(#{ id: "play", x: 0.36, y: h - 0.17, w: 0.59, h: 0.13, label: if this.reached > n { "The Long Hall, lanes without end" } else { "Play lane " + this.reached } });
        return all;
    }
    let all = [#{ id: "menu", x: 0.03, y: 0.03, w: 0.11, h: 0.11, label: if this.mode == "ten" { "The menu" } else { "The map" } }];
    if this.phase == "aim" && (!this.is_foe() || demo()) {
        let some = this.tricks();
        for i in 0..some.len() { all.push(#{ id: "trick " + some[i], x: 0.5 + (i - some.len() / 2.0) * 0.2 + 0.01, y: h - 0.16, w: 0.18, h: 0.14, label: trick_name(some[i]) + if this.trick == some[i] { ", chosen" } else { "" } }); }
        if this.may_go_on() { all.push(#{ id: "leave", x: 0.27, y: 0.17, w: 0.46, h: 0.09, label: "Go on to the next lane, with one star" }); }
    }
    all
}
fn trick_name(t) { switch t { "big" => "Puff up", "split" => "Split", _ => "Sticky" } }

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id.starts_with("trick ") { let t = id.sub_string(6); this.trick = if this.trick == t { "" } else { t }; sound(if this.trick == "" { "tap" } else { t }); return "keep"; }
    if this.screen == "map" {
        let n = map_choice(this.map_data(), id);
        if n > 0 { sound("tap"); this.begin_lane(n); return "fresh"; }
    }
    sound("tap");
    switch id {
        "alone" => { this.begin_ten(1, 0); this.tell("first"); return "fresh"; }
        "foe1" | "foe2" | "foe3" => { let n = parse_int(id.sub_string(3)); this.begin_ten(1, n); this.tell(id); return "fresh"; }
        "friends2" | "friends3" | "friends4" => { this.begin_ten(parse_int(id.sub_string(7)), 0); return "fresh"; }
        "lanes" => { this.page = limit((this.reached - 1) / lanes_each(), 0, lane_pages() - 1); this.screen = "map"; this.tell("map"); return "keep"; }
        "menu" => { if this.screen == "play" && this.mode == "lane" { this.page = limit((this.lane - 1) / lanes_each(), 0, lane_pages() - 1); this.screen = "map"; } else { this.screen = "menu"; } return "keep"; }
        "map" => { this.page = limit((this.lane - 1) / lanes_each(), 0, lane_pages() - 1); this.screen = "map"; return "keep"; }
        "before" => { this.page -= 1; return "keep"; }
        "after" => { this.page += 1; return "keep"; }
        "play" => { this.begin_lane(this.reached); return "fresh"; }
        "on" => { this.begin_lane(this.lane + 1); return "fresh"; }
        "again" => { if this.mode == "ten" { this.begin_ten(this.friends, this.foe); } else { this.begin_lane(this.lane); } return "fresh"; }
        "leave" => { this.lane_done(); return "keep"; }
        _ => {}
    }
    false
}

// A finger that goes sideways moves the goo, and one that goes up rolls it: further is faster, and its lean is the way
fn on_press(x, y) {
    if this.screen != "play" { return false; }
    if this.phase == "roll" { this.split_now(); return true; }
    if this.phase != "aim" || this.is_foe() { return true; }
    this.sling = #{ x: x, y: y, at: this.x, way: "", dx: 0.0, dy: 0.0 }; this.keys = false; this.charging = false;
    true
}
fn on_move(x, y) {
    if this.sling == () || this.phase != "aim" { return false; }
    let s = this.sling;
    s.dx = x - s.x; s.dy = s.y - y;
    if s.way == "" && distance(0, 0, s.dx, s.dy) > 0.035 { s.way = if abs(s.dx) > abs(s.dy) { "side" } else { "up" }; }
    if s.way == "side" {
        this.x = limit(s.at + s.dx * 5.0, -1.35, 1.35);
        // (Going up from there aims, without lifting the finger)
        if s.dy > 0.06 && s.dy > abs(s.dx) * 0.8 { s.way = "up"; s.x = x; s.y = y; s.dx = 0.0; s.dy = 0.0; }
    }
    if s.way == "up" { this.power = limit((s.dy - 0.05) / 0.4, 0.0, 1.0); this.aim = limit(atan(s.dx, max(s.dy, 0.05)) * 0.36, -0.3, 0.3); }
    this.sling = s;
    true
}
fn on_release(x, y) {
    if this.sling == () { return false; }
    let s = this.sling; this.sling = ();
    if s.way == "up" && s.dy > 0.07 && this.phase == "aim" { this.throw_goo(); }
    true
}
fn on_key(full) {
    let key = if full.starts_with("2:") { full.sub_string(2) } else { full };
    if this.talk_key(key) { return true; }
    let act = key == " " || key == "Enter";
    if this.screen == "menu" { if act { return this.on_spot("alone"); } if key == "t" { return this.on_spot("lanes"); } return false; }
    if this.screen == "end" { if act { return this.on_spot(this.end_buttons()[0][0]); } if key == "r" { return this.on_spot("again"); } if key == "Escape" { return this.on_spot(if this.mode == "ten" { "menu" } else { "map" }); } return false; }
    if this.screen == "map" {
        if act { return this.on_spot("play"); }
        if key == "ArrowLeft" && this.page > 0 { return this.on_spot("before"); }
        if key == "ArrowRight" && this.page < lane_pages() - 1 { return this.on_spot("after"); }
        if key == "Escape" { return this.on_spot("menu"); }
        return false;
    }
    if key == "Escape" { return this.on_spot("menu"); }
    if this.phase == "roll" { return if act { this.split_now() } else { is_steering(key) }; }
    if this.phase != "aim" || this.is_foe() { return false; }
    let some = this.tricks(); let n = ["1", "2", "3"].index_of(key);
    if n >= 0 && n < some.len() { return this.on_spot("trick " + some[n]); }
    // Up and down go between where it stands and which way it looks. Space starts the strength going, and stops it
    if key == "ArrowUp" { this.keys = true; this.keys_aim = true; return true; }
    if key == "ArrowDown" { this.keys = true; this.keys_aim = false; return true; }
    if act { this.keys = true; if this.charging { this.charging = false; this.throw_goo(); } else { this.charging = true; this.charge_way = 1.0; this.power = 0.0; } return true; }
    if is_steering(key) { this.keys = true; return true; }
    false
}

fn status() {
    if this.screen != "play" { return ""; }
    if this.mode == "lane" { return "Lane " + this.lane + ", " + this.now.name + ". Pins: " + this.standing() + ". Goos rolled: " + this.thrown; }
    let p = this.players[this.turn];
    p.name + (if p.name == "You" { "r turn. Frame " } else { "'s turn. Frame " }) + (this.frame + 1) + ". Score: " + total_of(p.rolls)
}
fn finished() { false }
fn share() {
    if this.mode == "ten" && this.screen == "end" { return "I scored " + total_of(this.players[0].rolls) + " in Goo Bowling!"; }
    let sum = 0; for s in this.stars { sum += s; }
    if sum > 0 { counted(sum, "star") + " on the trick lanes of Goo Bowling!" } else if this.best > 0 { "My best in Goo Bowling is " + this.best + "!" } else { "" }
}

/* ---- Lanes without end ---- */

fn make(plan) {
    let parts = [];
    let kinds = if plan.one == plan.two { [plan.one] } else { [plan.one, plan.two] }; let pins = plan.pins.round().to_int();
    let sort = plan.sort;
    // Where the pins are
    if sort == "triangle" { parts.push(["pins", (random() - 0.5) * 1.2, -11.0, if pins > 7 { 4 } else { 3 }]); }
    else if sort == "apart" { for s in [-1, 1] { let n = pins / 2; for i in 0..min(n, 3) { parts.push(["pin", s * (1.45 - (i % 2) * 0.55), -10.5 - i * 0.9]); } } }
    else if sort == "line" { let s = if random(2) == 0 { 1.0 } else { -1.0 }; for i in 0..min(pins, 6) { parts.push(["pin", s * (i * 0.42 - 1.1), -9.5 - i * 1.0]); } }
    else { let taken = []; for k in 0..40 { if taken.len() >= pins { break; } let x = random() * 3.0 - 1.5; let z = -9.0 - random() * 5.5; let ok = true; for t in taken { if distance(t[0], t[1], x, z) < 0.85 { ok = false; } } if ok { taken.push([x, z]); parts.push(["pin", x, z]); } } }
    // What's in the way
    let z = 3.0;
    for k in kinds {
        let side = if random(2) == 0 { 1.0 } else { -1.0 };
        switch k {
            "door" => { parts.push(["door", -1.0, z, 1.3, 1.0, 3.4 - plan.hard * 1.2]); z -= 3.4; }
            "post" => { parts.push(["post", side * random() * 0.9, z, 0.6, 0.7]); z -= 2.8; }
            "spring" => { parts.push(["post", side * (0.95 + random() * 0.4), z, 0.6, 1.25]); parts.push(["post", -side * (0.95 + random() * 0.4), z - 2.4, 0.6, 1.25]); z -= 4.6; }
            "wall" => { parts.push(["wall", side * 1.15, z, 1.5, 1.0, 0.4]); z -= 2.8; }
            "tower" => { parts.push(["tower", side * 0.7, z, 3, 2 + random(2)]); z -= 2.8; }
            "crate" => { parts.push(["crate", side * 0.8, z, 0.9]); z -= 2.6; }
            "wind" => parts.push(["wind", side * (1.2 + plan.hard * 1.4)]),
            "none" => {}
            "rails" => parts.push(["rails", 9, -15]),
            "jump" => { parts.push(["jump", 0, z - 1.0, 3.8]); parts.push(["gap", z - 4.3, 2.2]); z -= 6.5; }
            _ => {}
        }
    }
    let count = 0; for p in parts { count += if p[0] == "pin" { 1 } else if p[0] == "pins" { p[3] * (p[3] + 1) / 2 } else { 0 }; }
    #{ name: pick(content("halls")), theme: pick(["pier", "gloom", "alley"]), parts: parts, tricks: if plan.sort == "apart" && plan.trick != "split" { ["split", plan.trick] } else { [plan.trick] }, stars: [2 + count / 5, 4 + count / 3] }
}

/* ---- Drawing ---- */

fn look_here() {
    let far = this.look[0];
    camera(0, 4.7 - far * 0.03, 13.6 - far, 0, 0.1, 2.0 - far * 1.02, 37);
}
fn hall_of(theme) { content("themes")[theme] }

fn draw() {
    if this.screen == "menu" { this.draw_menu(); this.draw_talk(); return; }
    if this.screen == "map" { this.draw_lane_map(); this.draw_talk(); return; }
    let t = hall_of(this.now.theme);
    this.look_here();
    sky(t.sky[0], t.sky[1]); haze(t.sky[1], 30, 70);
    sunlight(t.sun[0], t.sun[1], t.sun[2], t.sun[3]);
    if model("hall " + this.now.theme) { this.draw_hall(t); end_model(); }
    solid_model("hall " + this.now.theme, #{ x: 0, y: 0, z: 0 });
    this.draw_crowd(t);
    this.draw_lane(t);
    this.draw_things(t);
    this.draw_goos(t);
    this.draw_words(t);
    this.draw_talk();
}

fn draw_hall(t) {
    if this.now.theme == "pier" {
        solid_block(#{ x: 0, y: -2.4, z: -20, w: 90, h: 1, d: 90, color: "#2f9fd0", look: "water" });
        for s in [-1, 1] {
            for i in 0..7 { solid_can(#{ x: s * 3.5, y: -0.9, z: 9 - i * 4.5, w: 0.4, h: 3.0, round: 0.08, color: "#f4f8ff" }); solid_ball(#{ x: s * 3.5, y: 0.85, z: 9 - i * 4.5, size: 0.46, color: if i % 2 == 0 { "#ff8a5c" } else { "#ffd84a" }, look: "glow" }); }
            for i in 0..4 { let z = 4 - i * 7.5; let x = s * (8.0 + i * 1.3); solid_ball(#{ x: x, y: -2.0, z: z, w: 7, h: 2.6, d: 5.5, color: "#f4dc9c", look: "sand" }); grow_palm(x, -0.8, z, 1.2, 4.2, -s * 0.8); }
            solid_block(#{ x: s * 6.0, y: -1.6, z: -11 - s * 3.0, w: 2.6, h: 0.7, d: 1.1, round: 0.3, color: if s < 0 { "#ff6f61" } else { "#ffffff" } }); solid_can(#{ x: s * 6.0, y: -0.1, z: -11 - s * 3.0, w: 0.12, h: 2.6, color: "#c98a50" }); solid_can(#{ x: s * 6.0 + 0.45, y: 0.2, z: -11 - s * 3.0, w: 1.5, h: 2.0, top: 0.02, sides: 6, color: "#ffffff" });
        }
    } else {
        // A hall: a floor beside the lane, walls, and lights along them
        solid_block(#{ x: 0, y: -1.6, z: -4, w: 26, h: 1, d: 44, color: t.floor, look: if this.now.theme == "gloom" { "stone" } else { "plain" } });
        for s in [-1, 1] {
            solid_block(#{ x: s * 8.2, y: 3, z: -6, w: 0.8, h: 10, d: 44, color: t.wall, look: if this.now.theme == "gloom" { "stone" } else { "plain" } });
            for i in 0..6 {
                let z = 6 - i * 5.0;
                if this.now.theme == "gloom" { solid_can(#{ x: s * 6.6, y: 2, z: z, w: 1.1, h: 7, color: "#6d58a0", look: "stone" }); solid_can(#{ x: s * 5.6, y: 2.5, z: z, w: 0.4, h: 0.5, top: 1.3, color: "#3b2c5c" }); solid_can(#{ x: s * 5.6, y: 3.05, z: z, w: 0.36, h: 0.7, top: 0.05, color: "#ff9a3a", look: "glow" }); }
                else { solid_block(#{ x: s * 7.6, y: 2.4, z: z, w: 0.2, h: 0.3, d: 3.6, round: 0.12, color: ["#ff5fa8", "#5fe0ff", "#ffd84a"][i % 3], look: "glow" }); solid_block(#{ x: s * 7.6, y: 3.6, z: z, w: 0.2, h: 0.16, d: 3.6, round: 0.08, color: ["#5fe0ff", "#ffd84a", "#ff5fa8"][i % 3], look: "glow" }); solid_star(#{ x: s * 7.5, y: 1.0, z: z, w: 1.1, h: 1.1, d: 0.2, turn: -s * 90, color: t.lamp, look: "glow" }); }
            }
        }
    }
    // The front, where the goos wait
    solid_block(#{ x: 0, y: -0.3, z: 11.8, w: 6.4, h: 0.6, d: 3.6, round: 0.1, color: t.edge });
    // The house over the pins
    for s in [-1, 1] { solid_block(#{ x: s * 3.35, y: 1.1, z: -14.7, w: 0.5, h: 4.6, d: 10.2, round: 0.12, color: t.edge }); }
    solid_block(#{ x: 0, y: 4.1, z: -9.7, w: 7.2, h: 1.5, d: 0.6, round: 0.25, color: t.sign });
    for i in 0..5 { solid_star(#{ x: (i - 2) * 1.3, y: 4.1, z: -9.36, w: 0.8, h: 0.8, d: 0.14, color: if i % 2 == 0 { t.lamp } else { "#ffffff" }, look: "glow" }); }
    solid_block(#{ x: 0, y: 1.2, z: pad() - 1.9, w: 6.4, h: 5.2, d: 0.6, color: t.dark });
    // (A gallery over the pit, with a rail, and floors for the benches along the lane)
    solid_block(#{ x: 0, y: -0.2, z: pad() - 0.95, w: 6.2, h: 2.0, d: 1.3, color: mix(t.dark, t.sign, 0.25) });
    solid_block(#{ x: 0, y: 0.98, z: pad() - 0.3, w: 6.1, h: 0.62, d: 0.18, round: 0.08, color: t.edge }); solid_block(#{ x: 0, y: 1.32, z: pad() - 0.3, w: 6.2, h: 0.12, d: 0.26, round: 0.05, color: t.lamp, look: "glow" });
    for s in [-1, 1] { solid_block(#{ x: s * 4.45, y: -0.55, z: -1.8, w: 2.3, h: 1.1, d: 16.6, round: 0.08, color: mix(t.edge, t.dark, 0.35) }); }
    // The pit at the end of the lane, with a soft pad on the wall behind it
    solid_block(#{ x: 0, y: -1.2, z: (lane_end() + pad()) / 2.0, w: 6.0, h: 0.2, d: lane_end() - pad() + 0.2, color: mix(t.dark, "#000000", 0.45) });
    solid_block(#{ x: 0, y: -0.62, z: lane_end() - 0.03, w: 5.6, h: 0.96, d: 0.06, color: mix(t.dark, "#000000", 0.25) });
    for i in 0..6 { solid_block(#{ x: (i - 2.5) * 0.93, y: -0.4, z: pad() - 0.12, w: 0.91, h: 1.4, d: 0.26, round: 0.12, color: if i % 2 == 0 { t.sign } else { mix(t.sign, t.dark, 0.35) } }); }
    // A sunburst on the wall behind the pins, and lamps up the sides, so the pins stand out against something
    for i in 0..9 { let a = (i - 4) * 0.36; solid_block(#{ x: sin(a) * 2.6, y: 0.9 + cos(a) * 2.6, z: pad() - 1.58, w: 0.62, h: 3.2, d: 0.04, roll: a * 57.29578, color: mix(t.dark, t.sign, if i % 2 == 0 { 0.62 } else { 0.4 }) }); }
    solid_can(#{ x: 0, y: 1.1, z: pad() - 1.54, w: 2.7, h: 0.1, tilt: 90, color: mix(t.dark, t.lamp, 0.8), look: "glow" }); solid_can(#{ x: 0, y: 1.1, z: pad() - 1.48, w: 2.2, h: 0.1, tilt: 90, color: mix(t.dark, t.sign, 0.75) });
    for s in [-1, 1] { for i in 0..3 { solid_block(#{ x: s * 3.05, y: 1.0, z: -10.6 - i * 2.2, w: 0.1, h: 2.8, d: 0.16, round: 0.04, color: if i % 2 == 0 { t.lamp } else { t.trim }, look: "glow" }); } }
    for s in [-1, 1] { solid_block(#{ x: s * 3.0, y: 0.0, z: -3.5, w: 0.4, h: 1.4, d: 29, round: 0.1, color: t.edge }); for i in 0..14 { solid_ball(#{ x: s * 3.0, y: 0.74, z: 10 - i * 2.0, size: 0.17, color: if i % 2 == 0 { t.lamp } else { "#ffffff" }, look: "glow" }); } }
}

// Those who came to watch: on benches along the lane, and in a gallery over the pit, where they see the pins fall
fn cheering() {
    if this.screen == "end" { return 1.0; }
    if this.note_time <= 0.0 || this.phase == "roll" { return 0.0; }
    let left = this.standing();
    if left == 0 || this.note == "Strike!" || this.note == "Spare!" { 1.0 } else { (this.taken - left) * 0.08 }
}
fn draw_crowd(t) {
    let glad = this.cheering(); let sad = this.phase == "after" && this.note_time > 0.0 && glad == 0.0;
    for s in [-1, 1] {
        for k in 0..2 { draw_stand(#{ x: s * 4.0, y: 0.0, z: -5.4 + k * 8.4, turn: s * -90, seats: 8 - k * 2, rows: 2, size: 0.85, color: t.trim, glad: glad, sad: sad, key: k * 2 + s + 3 }); }
    }
    draw_stand(#{ x: 0, y: 0.72, z: pad() - 0.85, seats: 6, rows: 1, size: 0.86, gap: 0.92, full: 1.0, steps: false, glad: glad, sad: sad, key: 9 });
}

fn draw_lane(t) {
    for i in 0..this.solids.len() {
        let s = this.solids[i];
        switch s.show {
            "lane" => {
                solid_block(#{ x: s.x, y: s.y, z: s.z, w: s.w, h: s.h, d: s.d, round: 0.05, color: t.lane });
                // (Narrow boards, no two next to each other alike, with a groove between)
                for k in 0..9 { solid_block(#{ x: (k - 4) * 0.39, y: 0.0015, z: s.z, w: 0.372, h: 0.006, d: s.d - 0.06, color: mix(t.lane, if k % 2 == 0 { "#ffffff" } else { t.floor }, 0.06 + luck(k + 3) * 0.13) }); }
                for k in [-1, 1] { solid_block(#{ x: k * 1.82, y: 0.004, z: s.z, w: 0.1, h: 0.012, d: s.d - 0.1, color: t.trim, look: "glow" }); }
            }
            "wall" => { solid_block(#{ x: s.x, y: s.y, z: s.z, w: s.w, h: s.h, d: s.d, round: 0.08, color: "#ff7a5c" }); solid_block(#{ x: s.x, y: s.y + s.h / 2.0, z: s.z, w: s.w + 0.06, h: 0.12, d: s.d + 0.06, round: 0.05, color: "#ffffff" }); }
            "post" => {
                let c = if s.bounce > 1.0 { "#ff5fa8" } else { "#5f7af0" };
                solid_can(#{ x: s.x, y: s.y, z: s.z, w: s.w, h: s.h, round: 0.1, color: c }); solid_can(#{ x: s.x, y: 0.75, z: s.z, w: s.w + 0.12, h: 0.2, round: 0.08, color: "#ffffff" });
                if s.bounce > 1.0 { solid_star(#{ x: s.x, y: s.y + s.h / 2.0 + 0.02, z: s.z, w: s.w * 0.8, h: s.w * 0.8, d: 0.08, tilt: -90, color: "#ffd84a" }); }
            }
            "rail" => solid_block(#{ x: s.x, y: s.y, z: s.z, w: s.w, h: s.h, d: s.d, round: 0.1, color: fade("#ffd84a", 0.55), look: "jelly" }),
            "jump" => { solid_block(#{ x: s.x, y: s.y, z: s.z, w: s.w, h: s.h, d: 3.0, tilt: s.tilt, round: 0.04, color: "#ffb52e" }); for k in 0..3 { for e in [-1, 1] { solid_block(#{ x: s.x + e * 0.2, y: 0.33 + (0.8 - k * 0.8) * -0.23, z: s.z + 0.8 - k * 0.8, w: 0.55, h: 0.03, d: 0.15, tilt: s.tilt, turn: e * -40, color: "#ffffff" }); } } }
            _ => {}
        }
    }
    let now = this.moving_solids(this.time);
    for d in this.doors { let s = now[d[0]]; solid_block(#{ x: s.x, y: s.y, z: s.z, w: s.w, h: s.h, d: s.d, round: 0.12, color: "#35b5a0" }); solid_goo(#{ name: "door" + d[0], x: s.x, y: 0.3, z: s.z + 0.2, size: 0.7, body: false, loose: 0, color: "#35b5a0", mood: "happy" }); solid_block(#{ x: (d[1] + d[2]) / 2.0, y: 0.01, z: d[3] * 0.0 + s.z, w: abs(d[2] - d[1]) + s.w, h: 0.03, d: 0.14, color: "#1d6a68" }); }
    for p in this.now.parts { if p[0] == "wind" { for i in 0..9 { let part = (this.time * 0.5 + luck(i)) % 1.0; let way = if p[1] > 0.0 { 1.0 } else { -1.0 }; solid_block(#{ x: way * (part * 5.0 - 2.5), y: 0.5 + luck(i + 9) * 1.4, z: 5 - luck(i + 20) * 15.0, w: 0.9, h: 0.03, d: 0.05, round: 0.015, color: fade("#ffffff", 0.75 * sin(part * 3.14)) }); } } }
    // Where the first pin of ten stands, and marks to aim by
    if this.look[0] < 9.0 { for i in 0..5 { let x = (i - 2) * 0.6; for e in [-1, 1] { solid_block(#{ x: x + e * 0.07, y: 0.012, z: 1.2 - abs(i - 2) * -0.45, w: 0.07, h: 0.012, d: 0.34, turn: e * 24, color: t.mark }); } } }
}

fn draw_things(t) {
    for i in 0..this.things.len() {
        let g = this.things[i];
        if g.y < -1.0 || (this.phase == "after" && this.mode == "ten" && false) { continue; }
        let at = #{ x: g.x, y: g.y, z: g.z, turn: g.turn ?? 0.0, tilt: g.tilt ?? 0.0, roll: g.roll ?? 0.0 };
        switch g.show {
            "pin" => {
                let kind = if g.king == true { "king pin" } else { "pin " + this.now.theme };
                if model(kind) { this.pin_model(t, g.king == true); end_model(); }
                solid_model(kind, at);
                if g.up > 0.75 { let near = this.phase == "roll" && this.goos.len() > 0 && this.goos[0].z < -2.0; let big = if g.king == true { 1.5 } else { 0.72 }; solid_goo(#{ name: "face" + g.n, x: g.x + sin(at.turn * 0.01745) * 0.0, y: g.y + if g.king == true { -0.05 } else { -0.12 }, z: g.z + if g.king == true { 0.38 } else { 0.185 }, size: big * 0.62, body: false, loose: 0, color: "light", mood: if near { "surprised" } else if g.king == true { "angry" } else { "happy" } }); }
            }
            "domino" => { at.w = g.w; at.h = g.h; at.d = g.d; at.round = 0.05; at.color = ["#ff7a5c", "#ffc83d", "#4fc07a", "#4aa8f5", "#a37af0"][g.n % 5]; solid_block(at); }
            "can" => { at.w = g.w; at.h = g.h; at.round = 0.05; at.color = ["#e8ecf8", "#7fd0f0"][g.n % 2]; solid_can(at); at.w = g.w + 0.02; at.h = 0.36; at.color = ["#ff6f61", "#3f7fe0", "#ffc83d"][g.n % 3]; solid_can(at); }
            "crate" => { at.w = g.w; at.h = g.h; at.d = g.d; at.round = 0.1; at.color = "#b98af0"; solid_block(at); at.w = g.w + 0.03; at.h = 0.2; at.d = g.d + 0.03; at.color = "#ffffff"; solid_block(at); }
            _ => {}
        }
    }
}
fn pin_model(t, king) {
    let c = if king { "#e05fa8" } else { "#fdfdff" }; let k = if king { 1.58 } else { 1.0 }; let w = if king { 2.0 } else { 1.0 };
    solid_can(#{ y: -0.54 * k, w: 0.27 * w, h: 0.12, round: 0.03, color: c });
    solid_ball(#{ y: -0.24 * k, w: 0.42 * w, h: 0.72 * k, d: 0.42 * w, color: c });
    solid_can(#{ y: 0.14 * k, w: 0.24 * w, h: 0.42 * k, top: 0.8, color: c });
    solid_ball(#{ y: 0.42 * k, w: 0.25 * w, h: 0.36 * k, d: 0.25 * w, color: c });
    for i in 0..2 { solid_can(#{ y: (0.13 + i * 0.09) * k, w: (0.262 - i * 0.012) * w, h: 0.045 * k, round: 0.02, color: if king { "#ffc83d" } else { t.stripe } }); }
    if king { solid_can(#{ y: 0.98, w: 0.5, h: 0.2, top: 1.15, color: "#ffc02e" }); for i in 0..5 { let a = i * 1.2566; solid_ball(#{ x: sin(a) * 0.27, y: 1.13, z: cos(a) * 0.27, size: 0.14, color: "#ff5f8f" }); } }
}

fn my_color() { this.players[this.turn].color }
fn goo_look(g, i) {
    let p = this.players[this.turn]; let fast = distance(0, 0, g.vx, g.vz);
    let since = this.rolled - this.hurt; let squash = if this.hurt > 0.0 && since >= 0.0 && since < 0.45 { sin(since * 14.0) * (1.0 - since / 0.45) * 0.3 } else { 0.0 };
    #{ name: "goo" + this.turn + i, x: g.x, y: g.y - g.size / 2.0, z: g.z, w: g.size * (1.12 + squash), h: g.size * (1.06 - squash), foot: 0, color: p.color, eyes: p.eyes, turn: 180 - atan(g.vx, max(-g.vz, 0.1)) * 57.3, tilt: this.tilt_of(g, fast), mood: if fast > 1.0 { "joy" } else { "happy" }, marks: if this.trick == "sticky" { "spots" } else { () }, mark: "#caff5a" }
}
// It rolls, face over and over
fn tilt_of(g, fast) { if this.phase == "aim" { 0.0 } else { let far = home() - g.z; (far / (g.size * 0.5) * 57.3 * 0.5) % 360.0 } }
fn put_goo(map) { if map.marks == () { map.remove("marks"); map.remove("mark"); } solid_goo(map); }

fn draw_goos(t) {
    if this.phase == "aim" {
        let size = this.goo_size() * (1.0 + (if this.sling != () && this.sling.way == "up" { this.power * -0.08 } else { 0.0 }));
        let me = this.goo_look(#{ x: this.x, y: size / 2.0, z: home(), vx: 0.0, vz: -1.0, size: size }, 0);
        me.h = me.h * 1.05; me.turn = 180 - this.aim * 57.3; put_goo(me);
        // The way it will go, as far as it's sure: dots that move along
        for i in 0..11 { let d = 1.0 + ((i + (this.time * 1.6) % 1.0)) * 0.85; solid_ball(#{ x: this.x + sin(this.aim) * d, y: 0.05, z: home() - cos(this.aim) * d, w: 0.17, h: 0.05, d: 0.17, color: mix("#ffffff", this.my_color(), i / 11.0), look: "glow" }); }
        if this.trick == "split" { for s in [-1, 1] { solid_ball(#{ x: this.x + s * 0.62, y: 0.2, z: home() + 0.1, size: 0.26, color: this.my_color() }); } }
        return;
    }
    if this.phase == "roll" || this.phase == "after" { for i in 0..this.goos.len() { let g = this.goos[i]; if g.y > -1.0 { put_goo(this.goo_look(g, i)); } } }
}

/* ---- Words ---- */

fn draw_words(t) {
    let h = view_height();
    if this.screen == "end" { this.draw_end(); return; }
    if this.mode == "ten" { this.draw_sheet(); } else {
        rect(0.17, 0.03, 0.8, 0.12, 0.05, "shade");
        text_left(this.now.name, 0.21, 0.072, fits(this.now.name, 0.42, 0.05), "light"); text_left("Lane " + this.lane, 0.21, 0.118, 0.034, "#d8e4ff");
        let now = this.stars_for(max(this.thrown + if this.phase == "aim" { 1 } else { 0 }, 1)); for i in 0..3 { sign("star", 0.76 + i * 0.062, 0.042, 0.054, 0.054, if i < now { "star" } else { "#6a6488" }); }
        text(this.standing() + if this.standing() == 1 { " pin left" } else { " pins left" }, 0.85, 0.123, 0.034, "light");
    }
    let b = this.spots();
    for s in b {
        if s.id == "menu" { if this.mode == "ten" { rect(s.x, s.y, s.w, s.h, 0.032, "button_blue"); for i in 0..3 { rect(s.x + 0.028, s.y + 0.031 + i * 0.02, 0.054, 0.011, 0.005, "light"); } } else { draw_map_button(s); } }
        if s.id == "leave" { draw_button(s, "Go on with one star", "off", true); }
        if s.id.starts_with("trick ") {
            let k = s.id.sub_string(6); let on = this.trick == k;
            rect(s.x, s.y, s.w, s.h, 0.045, if on { "#ffd84a" } else { "shade" }); let ink = if on { "ink" } else { "light" }; let c = this.my_color(); let x = s.x + s.w / 2.0; let y = s.y + 0.052;
            switch k { "big" => goo(#{ name: "tb", x: x - 0.045, y: y - 0.045, size: 0.09, color: c, foot: 0 }), "split" => for e in [-1, 1] { goo(#{ name: "ts" + e, x: x + e * 0.03 - 0.026, y: y - 0.026, size: 0.052, color: c, foot: 0 }); }, _ => goo(#{ name: "tk", x: x - 0.035, y: y - 0.035, size: 0.07, color: c, foot: 0, marks: "spots", mark: "#caff5a" }) }
            text(trick_name(k), x, s.y + 0.118, fits(trick_name(k), s.w - 0.02, 0.036), ink);
        }
    }
    if this.note_time > 0.0 { let g = grow("note" + this.thrown + this.note); let big = this.note == "Strike!" || this.note == "Spare!"; let size = if big { 0.15 } else { 0.07 }; let wide = min(this.note.len() * size * 0.56 + 0.1, 0.94); rect(0.5 - wide / 2.0 * g, 0.5 - size * 0.8 * g, wide * g, size * 1.6 * g, 0.05, if big { "#ff4f8f" } else { "shade" }); text(this.note, 0.5, 0.5, fits(this.note, 0.86, size) * g, "light"); }
    if this.phase != "aim" { return; }
    if demo() || this.is_foe() { if this.think > 0.3 { rect(0.9, 0.55, 0.06, 0.5, 0.03, "shade"); let p = 0.48 * this.power; rect(0.91, 1.04 - p, 0.04, p, 0.02, if this.power > 0.8 { "#ff5f4f" } else { "#7fe08a" }); } if this.mode == "ten" { hint(this.players[this.turn].name + " rolls", h - 0.3); } return; }
    let sling = this.sling != () && this.sling.way == "up";
    if sling || this.charging { rect(0.9, 0.55, 0.06, 0.5, 0.03, "shade"); let p = 0.48 * this.power; rect(0.91, 1.04 - p, 0.04, p, 0.02, if this.power > 0.8 { "#ff5f4f" } else { "#7fe08a" }); }
    let who = if this.players.len() > 1 { this.players[this.turn].name + if this.players[this.turn].name == "You" { "r turn" } else { "'s turn" } } else { "" };
    if this.keys { hint(if this.charging { "Space to roll" } else if this.keys_aim { "Aim with left and right" } else { "Up to aim, Space to roll" }, h - 0.25); }
    else if this.thrown < 2 && !this.talking() { hint(if sling { "Let go to roll" } else { "Slide up to roll" }, h - 0.25); }
    else if who != "" && this.sling == () { hint(who, h - 0.25); }
}

// The score sheet: ten frames across, for whoever's turn it is, and a line for each of the others
fn draw_sheet() {
    let p = this.players[this.turn]; let all = frames_of(p.rolls); let sums = sums_of(p.rolls);
    rect(0.155, 0.02, 0.83, 0.155, 0.035, "shade");
    let w = 0.079;
    for f in 0..10 {
        let x = 0.165 + f * w; let wide = if f == 9 { w + 0.018 } else { w };
        rect(x, 0.03, wide - 0.006, 0.09, 0.012, if f == this.frame { "#ffffff" } else { "#c9cfe8" });
        if f < all.len() { let rolls = all[f]; let n = if f == 9 { 3 } else { 2 }; for k in 0..rolls.len() { let place = if f < 9 && rolls[k] == 10 { 1 } else { k }; text(mark_of(rolls, k, f), x + (place + 0.5) * (wide - 0.006) / n, 0.053, 0.034, if rolls[k] == 10 { "#d02a6a" } else { "ink" }); } }
        if f < sums.len() { text("" + sums[f], x + wide / 2.0 - 0.003, 0.095, 0.03, "#3a3a78"); }
    }
    // Whose goo it is, and everybody's score
    let n = this.players.len(); let each = 0.81 / n;
    for i in 0..n { let q = this.players[i]; let x = 0.165 + i * each; if i == this.turn && n > 1 { rect(x, 0.126, each - 0.01, 0.043, 0.02, "#ffffff3a"); } oval(x + 0.012, 0.133, 0.03, 0.03, q.color); let words = q.name + " " + total_of(q.rolls); text_left(words, x + 0.052, 0.149, fits(words, each - 0.07, 0.034), "light"); }
}

fn draw_end() {
    if this.mode == "lane" {
        draw_card(#{ title: if this.won > 1 { "All down!" } else { "Lane done" }, good: true, stars: this.won, goo: "hero", says: (if demo() { "Blue" } else { "You" }) + " rolled " + this.thrown + if this.thrown == 1 { " goo" } else { " goos" } + if this.won < 3 { ". Three stars take " + this.now.stars[0] } else { "" } }, this.end_buttons());
        return;
    }
    let mine = total_of(this.players[0].rolls); let best = 0; let who = 0;
    for i in 0..this.players.len() { let n = total_of(this.players[i].rolls); if n > best { best = n; who = i; } }
    let same = 0; for p in this.players { if total_of(p.rolls) == best { same += 1; } }
    let title = if this.players.len() == 1 { (if demo() { "Blue" } else { "You" }) + " scored " + mine } else if same > 1 { "It's a tie!" } else if this.foe > 0 && !demo() { if who == 0 { "You win!" } else { this.players[1].name + " wins" } } else { this.players[who].name + " wins!" };
    let says = if this.players.len() == 1 { if mine >= this.best { if demo() { "A new best" } else { "Your best yet" } } else { (if demo() { "The best is " } else { "Your best is " }) + this.best } } else { let w = ""; for i in 0..this.players.len() { w += (if i > 0 { ", " } else { "" }) + this.players[i].name + " " + total_of(this.players[i].rolls); } w };
    draw_card(#{ title: title, good: this.foe == 0 || who == 0 || demo(), goo: this.players[who].color, says: says }, this.end_buttons());
}

// You and three pins on the lane, with the crowd behind, above the menu's buttons
fn draw_menu_hall(t) {
    camera(0, 3.4, 15.4, 0, -1.9, 7.0, 37);
    sky(t.sky[0], t.sky[1]); haze(t.sky[1], 30, 70); sunlight(t.sun[0], t.sun[1], t.sun[2], t.sun[3]);
    if model("hall " + this.now.theme) { this.draw_hall(t); end_model(); }
    solid_model("hall " + this.now.theme, #{ x: 0, y: 0, z: 0 });
    this.draw_crowd(t); this.draw_lane(t);
    if model("pin " + this.now.theme) { this.pin_model(t, false); end_model(); }
    for i in 0..3 {
        let x = 0.55 + i * 0.62; let z = 7.2 - (i % 2) * 0.7; let sway = wave(1.4, i * 1.3) * 4.0;
        solid_model("pin " + this.now.theme, #{ x: x, y: 0.6, z: z, roll: sway });
        solid_goo(#{ name: "menu pin" + i, x: x, y: 0.48, z: z + 0.185, size: 0.45, body: false, loose: 0, color: "light", mood: "surprised" });
    }
    solid_goo(#{ name: "roller", x: -1.2 + wave(0.8, 0) * 0.12, y: abs(wave(2.4, 0.6)) * 0.12, z: 7.4, size: 1.35, color: "hero", mood: "joy", look_x: 0.6 });
}
fn draw_menu() {
    // The hall itself, with its crowd, under the choices
    let h = view_height(); let t = hall_of(this.now.theme);
    this.draw_menu_hall(t);
    text("Goo Bowling", 0.503, 0.118, 0.115, "#1d1446b0"); text("Goo Bowling", 0.5, 0.11, 0.115, "light");
    rect(0.025, 0.465, 0.95, h - 0.5, 0.07, "#1d1446d0");
    for s in this.spots() {
        if s.id == "alone" { draw_button(s, "Ten Pins", "button_blue", true); }
        if s.id == "lanes" { draw_button(s, "Trick Lanes", "#ff4f8f", true); }
        if s.id.starts_with("foe") { let i = parse_int(s.id.sub_string(3)); let f = content("foes")[i - 1]; rect(s.x, s.y, s.w, s.h, 0.05, "light"); goo(#{ name: "foe" + i, x: s.x + 0.075, y: s.y + 0.02, size: 0.13, color: f.color, eyes: f.eyes, wears: () }); if this.beaten >= i { sign("check", s.x + 0.215, s.y + 0.015, 0.05, 0.05, "good"); } text(f.name, s.x + 0.14, s.y + 0.2, 0.05, "ink"); }
        if s.id.starts_with("friends") { let n = parse_int(s.id.sub_string(7)); rect(s.x, s.y, s.w, s.h, 0.045, "light"); let c = ["hero", "second", "third", "fourth"]; for k in 0..n { goo(#{ name: "fr" + n + k, x: s.x + 0.14 - n * 0.031 + k * 0.062, y: s.y + 0.012, size: 0.062, color: c[k], loose: 0.3 }); } text(counted(n, "friend"), s.x + 0.14, s.y + 0.1, 0.04, "ink"); }
    }
    text("Against the computer", 0.5, 0.678, 0.042, "light"); text("On one screen, taking turns", 0.5, 1.0, 0.042, "light");
    if this.best > 0 { text((if demo() { "Best: " } else { "Your best: " }) + this.best, 0.5, 1.235, 0.045, "#ffe89a"); }
}
fn draw_lane_map() {
    // The pier or the hall these lanes are in, seen from up high
    let was = this.now.theme; this.now.theme = if this.page == 0 { "pier" } else { "gloom" };
    let t = hall_of(this.now.theme);
    camera(0, 9.5, 17.0, 0, 0, -1.0, 40);
    sky(t.sky[0], t.sky[1]); haze(t.sky[1], 30, 70); sunlight(t.sun[0], t.sun[1], t.sun[2], t.sun[3]);
    if model("hall " + this.now.theme) { this.draw_hall(t); end_model(); }
    solid_model("hall " + this.now.theme, #{ x: 0, y: 0, z: 0 });
    solid_block(#{ x: 0, y: -0.25, z: -2.0, w: 3.6, h: 0.5, d: 26.0, round: 0.05, color: t.lane });
    this.draw_crowd(t);
    this.now.theme = was;
    plain_rect(-1.6, -0.6, 4.2, view_height() + 1.2, "#101a3c40");
    let map = this.map_data();
    rect(0.18, 0.035, 0.64, 0.12, 0.05, "shade"); text(map.title, 0.5, 0.096, fits(map.title, 0.58, 0.066), "light");
    draw_map_stars(map, 0.34, 0.175);
    level_map(#{ places: map.places, first: map.first, stars: map_page_stars(map), open: map_open(map), now: this.reached - map.first, size: 0.15, path: "light", paint: "button_blue", closed: "off", star: "star", ink: "light" });
    for i in 0..map.places.len() { if map.first + i <= this.reached { let p = map.places[i]; let n = map.names[i]; let w = n.len() * 0.0205 + 0.04; rect(limit(p[0] - w / 2.0, 0.01, 0.99 - w), p[1] + 0.105, w, 0.048, 0.022, "shade"); text(n, limit(p[0], 0.01 + w / 2.0, 0.99 - w / 2.0), p[1] + 0.13, 0.034, "light"); } }
    for s in this.spots() { switch s.id { "before" | "after" => { rect(s.x, s.y, s.w, s.h, 0.045, "shade"); sign("arrow", s.x + 0.032, s.y + 0.032, 0.066, 0.066, "light", if s.id == "before" { 180 } else { 0 }); } "menu" => draw_button(s, "Menu", "off", true), "play" => draw_button(s, if this.reached > content("lanes").len() { "The Long Hall" } else { "Play Lane " + this.reached }, "button_blue", true), _ => {} } }
}
