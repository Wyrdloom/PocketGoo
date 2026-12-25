// Goo League. Two teams of five goos fling a sticky ball through each other's hoop.
//
// The pitch is 9 wide (x) and 14 long (z). Side 0 is the player's: its hoop is at the near end (z 13.3), and it flings toward the
// far one (z 0.7). `men` has both teams, 0 to 4 and 5 to 9, and `ball` is held (`at` says by whom), flying (`fly`), or loose.
// `step` moves the match on by a moment. Each goo thinks five times a second (`decide`), and in between `men.walk` moves everybody
// natively. Times such as `think`, `cool`, and `trick` are moments of the match's own clock, `at`.
//
// Nothing about a result is settled beforehand: a fling goes wide because it was far off, hurried, or flung by somebody tired,
// and it's stopped by whoever stands in its way. The three shouts only change where goos stand and what they try.

fn start(puzzle) {
    let game = #{
        phase: "home", time: 0.0, told: [], talk: [], said: 0, quiet: 0.0, note: "", note_time: 0.0, look_at: "noodle",
        first: 0, second: 0, kit: 0, trim: 7, marks: 0, shape: 0, sign: 0,
        have: [], goos: #{}, friends: #{}, five: ["noodle", "bop", "gumdrop", "tock", "swerve"], move: "big",
        season: 1, division: 0, tide: 0, round: 0, played: 0, table: [], clubs: [], cup: (), cups: [], places: [], won_ever: 0,
        cheers: 0, need: 8, built: [], todo: [], offers: [], joining: "", last: (),
        men: [], ball: #{ x: 4.5, y: 0.5, z: 7.0, at: -1, fly: (), vx: 0.0, vy: 0.0, vz: 0.0, by: 0, safe: 0.0 }, score: [0, 0], left: 0.0, play: "wait", wait: 0.0, shouts: ["pass", "pass"], breath: 0.0, plan: "pass", plan_in: 0.0,
        charge: [0.0, 0.0], moves: ["big", "wall"], big: (), wall: [0.0, 0.0], sling: [0.0, 0.0], itch: 3.0, hot: [0.0, 0.0], swapped: false, out: -1, ended: #{}, on_pitch: [],
        stats: [], had: 0.0, flung: 90.0, extra: 0.0, gold: false, fast: false, fx: [], foe: (), foe_id: "", foe_power: 0.0, bond: [], shout_time: #{ push: 0.0, hold: 0.0, pass: 0.0 }, kicks: 0, old_fame: [], scorer: 0, back_to: "on", flip: false, at: 0.0, passed: -9.0
    };
    for id in ["noodle", "bop", "gumdrop", "dumpling", "tock", "sunny", "swerve"] { game.join(id, 0); }
    game.new_season();
    game.tell("start");
    game
}

fn theme() { #{ panel: "panel", ink: "ink", light: "light", star: "star", good: "good", bad: "bad", button: "button", off: "off", shade: "shade" } }

fn pitch() { [".........", ".........", ".........", ".........", ".........", ".........", ".........", ".........", ".........", ".........", ".........", ".........", ".........", "........."] }
fn hoop_z(side) { if side == 0 { 0.7 } else { 13.3 } }
fn ahead(side) { if side == 0 { -1.0 } else { 1.0 } }
fn shout_name(s) { switch s { "push" => "Push Up", "hold" => "Hold", _ => "Pass Around" } }
// Which shout does well against another
fn answer_to(s) { switch s { "push" => "hold", "hold" => "pass", _ => "push" } }
fn move_name(m) { switch m { "big" => "Big Gloop", "wall" => "Goo Wall", _ => "Slingshot" } }
fn move_about(m) { switch m { "big" => "All five cling together and roll over everybody.", "wall" => "A wall of goo shuts your hoop for 8 seconds.", _ => "The next fling is long, fast, and straight." } }
fn pair(a, b) { if a < b { a + " " + b } else { b + " " + a } }

fn the_division() { content("divisions")[this.division] }
fn team_name() { content("firsts")[this.first] + " " + content("seconds")[this.second] }
fn my_color() { content("kits")[this.kit] }
fn my_trim() { content("kits")[this.trim] }
fn has_room(id) { this.built.contains(id) }

/* ---- Goos and seasons ---- */

fn join(id, better) {
    let s = content("goos")[id].s;
    this.have.push(id);
    this.goos[id] = #{ f: min(s[0] + better, 9), d: min(s[1] + better, 9), g: min(s[2] + better, 9), mood: 2, fresh: 1.0, xp: 0, goals: 0, games: 0 };
}

fn new_season() {
    this.round = 0;
    this.table = [];
    for i in 0..8 { this.table.push([0, 0, 0, 0, 0, 0]); }
    this.clubs = if this.division < 4 { this.the_division().clubs } else {
        // (The Open League has any seven of them, others each season, with the hardest last)
        let all = content("clubs").keys();
        let some = [];
        let i = this.season * 5;
        while some.len() < 7 { let c = all[i % all.len()]; if !some.contains(c) { some.push(c); } i += 3 + this.season % 2 * 2; if i > this.season * 5 + 400 { i += 1; } }
        some
    };
}

// How good a team of this season's is, from 1 to 10
fn power_of(i) { this.the_division().power - 0.4 + i * 0.13 + if this.division == 4 { min(this.tide * 0.25, 2.5) } else { 0.0 } }

// The places in the table, best first, as numbers of teams. 7 is the player's.
fn standing() {
    let all = [];
    for i in [7, 6, 5, 4, 3, 2, 1, 0] {
        let t = this.table[i];
        let worth = t[0] * 10000 + (t[4] - t[5]) * 100 + t[4];
        let k = 0;
        while k < all.len() && all[k][1] >= worth { k += 1; }
        all.insert(k, [i, worth]);
    }
    let order = [];
    for a in all { order.push(a[0]); }
    order
}
fn my_place() { this.standing().index_of(7) + 1 }

fn put_result(i, own, other) {
    let t = this.table[i];
    t[0] += if own > other { 3 } else if own == other { 1 } else { 0 };
    if own > other { t[1] += 1; } else if own == other { t[2] += 1; } else { t[3] += 1; }
    t[4] += own; t[5] += other;
    this.table[i] = t;
}

// The other matches of a round, played out of sight by how good each team is
fn play_others(round) {
    for k in 1..4 {
        let a = (round + k) % 7;
        let b = (round - k + 7) % 7;
        let better = (this.power_of(a) - this.power_of(b)) * 0.07;
        let goals = [0, 0];
        for i in 0..6 { if random() < 0.4 + better { goals[0] += 1; } if random() < 0.4 - better { goals[1] += 1; } }
        this.put_result(a, goals[0], goals[1]);
        this.put_result(b, goals[1], goals[0]);
    }
}

fn next_foe() { if this.cup != () { this.cup.foes[this.cup.round] } else { this.clubs[min(this.round, 6)] } }
fn next_power() { if this.cup != () { this.the_division().power + 0.1 + this.cup.round * 0.2 + if this.division == 4 { min(this.tide * 0.25, 2.5) } else { 0.0 } } else { this.power_of(min(this.round, 6)) } }
fn match_title() { if this.cup != () { "Color Cup, " + ["first round", "semi-final", "final"][this.cup.round] } else { this.the_division().name + ", match " + (this.round + 1) + " of 7" } }
fn moves_open() { if this.played >= 6 { ["big", "wall", "sling"] } else if this.played >= 2 { ["big", "wall"] } else { ["big"] } }

// How good a goo would be today, for choosing who plays
fn worth_now(id) { let g = this.goos[id]; (g.f + g.d + g.g) / 3.0 + (g.mood - 2) * 0.4 - (1.0 - g.fresh) * 3.0 }
fn pick_for_me() {
    let all = [];
    for id in this.have { let w = this.worth_now(id); let k = 0; while k < all.len() && all[k][1] >= w { k += 1; } all.insert(k, [id, w]); }
    this.five = [];
    for i in 0..5 { this.five.push(all[i][0]); }
}

// How far apart two colors look
fn unlike(a, b) { let far = 0.0; for k in 0..3 { let d = parse_int(a.sub_string(1 + k * 2, 2), 16) - parse_int(b.sub_string(1 + k * 2, 2), 16); far += d * d * [2, 4, 3][k]; } far.sqrt() }
// What the other team wears, so nobody can take it for the player's
fn clear_of(club) {
    let own = this.my_color();
    for c in [club.c1, club.c2, "#f4f4ff", "#3a3f6a"] { if unlike(c, own) > 260.0 { return c; } }
    "#3a3f6a"
}

/* ---- A match ---- */

fn open_match() {
    let id = this.next_foe();
    let club = content("clubs")[id];
    club.c1 = this.clear_of(club); this.foe = club; this.foe_id = id; this.foe_power = this.next_power();
    this.men = [];
    // (The best with the ball go in front, and whoever holds on best stays by the hoop)
    let line = [];
    for w in this.five { let g = this.goos[w]; let v = g.g + g.d * 0.2 - g.f; let k = 0; while k < line.len() && line[k][1] >= v { k += 1; } line.insert(k, [w, v]); }
    for i in 0..5 { this.men.push(this.my_man(line[i][0], i)); }
    for i in 0..5 {
        let seed = this.season * 40 + this.round * 5 + i;
        let v = [];
        for k in 0..3 { v.push(limit(this.foe_power + club.lean[k] + (luck(seed * 3 + k) - 0.5) * 1.2 + if k == 2 && i == 0 { 0.5 } else if k == 0 && i > 2 { 0.4 } else { 0.0 }, 1.0, 12.0)); }
        let p = blank_man("foe" + i, 1, i);
        p.f = v[0]; p.d = v[1]; p.g = v[2];
        p.q = if i > 4 - club.qs.len() { club.qs[4 - i] } else { "" };
        this.men.push(p);
    }
    this.cheer_up();
    this.on_pitch = this.five; this.ended = #{};
    this.score = [0, 0]; this.left = setting("match_seconds") * 1.0; this.play = "wait"; this.shouts = ["pass", club.style]; this.breath = 0.0; this.plan = club.style; this.plan_in = 14.0;
    this.charge = [0.15, 0.1]; this.moves = [this.move, club.move]; this.big = (); this.wall = [0.0, 0.0]; this.sling = [0.0, 0.0]; this.itch = 3.0; this.hot = [0.0, 0.0];
    this.swapped = false; this.out = -1; this.flung = 90.0; this.stats = [#{ shots: 0, passes: 0, steals: 0, saves: 0 }, #{ shots: 0, passes: 0, steals: 0, saves: 0 }];
    this.extra = 0.0; this.gold = false; this.fx = []; this.shout_time = #{ push: 0.0, hold: 0.0, pass: 0.0 }; this.at = 0.0; this.passed = -9.0; this.kicks = 0; this.old_fame = [];
    this.find_bonds();
    this.line_up(0);
    this.phase = "match";
}

fn blank_man(who, side, role) { #{ who: who, side: side, role: role, x: 4.5, z: 7.0, to: (), pace: 0.0, size: 0.62, turn: 0.0, held_up: 0.0, near: 0.15, f: 3.0, d: 3.0, g: 3.0, q: "", e: 1.0, out: false, cool: 0.0, trick: 0.0, think: role * 0.05, thin: false, leap: -9.0, fame: 0.0, goals: 0, run: 0.0 } }
fn my_man(id, role) {
    let g = this.goos[id];
    let p = blank_man(id, 0, role);
    let up = (g.mood - 2) * 0.4;
    p.f = g.f + up; p.d = g.d + up; p.g = g.g + up; p.e = g.fresh; p.q = content("goos")[id].q;
    p
}
// One cheery goo lifts its whole team
fn cheer_up() { for s in 0..2 { let has = false; for i in s * 5..s * 5 + 5 { if this.men[i].q == "cheer" { has = true; } } if has { for i in s * 5..s * 5 + 5 { this.men[i].f += 0.45; this.men[i].d += 0.45; this.men[i].g += 0.45; } } } }
// How well each two of the player's five know each other, from 0 to 5
fn find_bonds() { this.bond = []; for i in 0..5 { for j in 0..5 { this.bond.push(if i == j { 0.0 } else { (this.friends[pair(this.men[i].who, this.men[j].who)] ?? 0.0) * 1.0 }); } } }

// Everybody at home, and the ball in the middle for one side
fn line_up(side) {
    for i in 0..10 {
        let r = i % 5;
        let s = i / 5;
        let f = [-5.2, -3.4, -2.6, -1.3, -1.0][r];
        if s == side && r == 4 { f = -0.1; }
        this.men[i].x = [4.5, 2.4, 6.6, 2.9, 4.5][r] * 1.0; this.men[i].z = 7.0 + f * ahead(s);
        this.men[i].to = (); this.men[i].out = false; this.men[i].think = this.at + 0.1 + i * 0.02; this.men[i].thin = false; this.men[i].turn = if s == 0 { 180.0 } else { 0.0 };
    }
    this.big = ();
    this.take(side * 5 + 4);
}

fn take(i) {
    let p = this.men[i];
    if this.ball.at < 0 && this.ball.by != p.side || this.ball.at >= 0 && this.men[this.ball.at].side != p.side { this.had = 0.0; }
    this.ball.at = i; this.ball.fly = (); this.ball.by = p.side; this.ball.x = p.x; this.ball.z = p.z; this.ball.y = 0.6;
    this.men[i].out = false; this.men[i].think = this.at + 0.18; this.men[i].run = 0.0;
}
fn let_loose(vx, vy, vz) { this.ball.at = -1; this.ball.fly = (); this.ball.vx = vx; this.ball.vy = vy; this.ball.vz = vz; this.ball.safe = 0.25; }

// A skill as it is this moment: tired goos do worse, some wake up late, and some love a loud crowd
// (Its map isn't handed over, since a function gets a copy of what it's given)
fn now(q, e, side, skill) {
    let v = skill - (1.0 - e) * 1.8;
    if q == "late" { v += if this.left < 30.0 { 2.2 } else if this.left > 60.0 { -1.0 } else { 0.0 }; }
    else if q == "show" && this.hot[side] > this.at { v += 2.0; }
    max(v, 0.5)
}

fn say_on(i, words, color) { this.fx.push(#{ kind: "say", x: this.men[i].x, z: this.men[i].z, t: 0.0, words: words, color: color }); }

fn step(dt) {
    this.at += dt; this.left -= dt; this.had += dt;
    this.shout_time[this.shouts[0]] += dt;
    if this.breath > 0.0 { this.breath -= dt; }
    this.charge[0] = min(this.charge[0] + dt * if this.has_room("drums") { 0.019 } else { 0.015 }, 1.0);
    this.charge[1] = min(this.charge[1] + dt * 0.015, 1.0);
    this.foe_coach(dt);
    // (From either end by turns, so neither side is always first)
    this.flip = !this.flip;
    let at = this.at;
    for k in 0..10 {
        let i = if this.flip { 9 - k } else { k };
        if this.men[i].think <= at { this.decide(i); if this.play != "on" { return; } }
    }
    this.men.walk(pitch(), dt);
    if this.big != () { this.roll_on(dt); if this.play != "on" { return; } }
    this.move_ball(dt);
}

// Somebody on the floor for a moment, who's in nobody's way until then
fn floor_it(i, time) { this.men[i].out = true; this.men[i].pace = 0.0; this.men[i].think = this.at + time; }

/* ---- What each goo does ---- */

fn decide(i) {
    let p = this.men[i];
    let s = p.side;
    let shout = this.shouts[s];
    // (A goo that stands still catches its breath. Pushing up is the hardest work)
    let effort = if p.to != () { switch shout { "push" => 0.0068, "hold" => 0.004, _ => 0.005 } } else { 0.001 };
    if p.q == "steady" { effort *= 0.5; }
    p.e = max(p.e - effort * 0.2, 0.1);
    this.men[i].e = p.e;
    this.men[i].out = false;
    this.men[i].think = this.at + 0.2;
    if this.big != () && this.big.side == s { return; }
    let way = ahead(s);
    let b = this.ball;
    let pace = (1.75 + 0.12 * this.now(p.q, p.e, p.side, p.d)) * (0.72 + 0.28 * p.e);
    if b.at == i { this.with_ball(i, p, pace); return; }
    let ours = if b.at >= 0 { b.at / 5 == s } else { b.fly != () && b.fly.side == s };
    let bf = (b.z - 7.0) * way;
    let to = ();
    if b.fly != () && b.fly.kind == "pass" && b.fly.to == i { to = [b.fly.tx, b.fly.tz]; pace *= 1.1; }
    else if ours { to = this.support(p.role, s, shout, bf); }
    else {
        // The ones closest to the ball go for it, and the rest keep between their own hoop and somebody
        let line = this.men.near(b.x, b.z, s);
        let before = 0;
        while before < line.len() && line[before][0] != i { before += 1; }
        if b.at < 0 && b.fly == () {
            if before < 2 || before == 2 && p.q == "snag" { to = [b.x + b.vx * 0.25, b.z + b.vz * 0.25]; pace *= 1.08; }
        } else {
            let press = switch shout { "push" => 2, "hold" => if bf < 0.5 { 1 } else { 0 }, _ => 1 };
            if before < press && (p.role != 0 || bf < -3.2) {
                to = [b.x, b.z - way * 0.12];
                pace *= if shout == "push" { 1.16 } else { 1.04 };
                if b.at >= 0 && p.cool <= this.at && line[before][1] < 0.92 + (if p.q == "reach" { 0.25 } else { 0.0 }) { this.tackle(i, b.at); if this.men[i].out || this.ball.at == i { return; } }
            }
        }
        if to == () { to = this.mark(p.role, s, shout, b.x, b.z, bf); }
    }
    this.men[i].to = [limit(to[0], 0.45, 8.55), limit(to[1], 0.45, 13.55)];
    this.men[i].pace = pace;
}

// Where to be when somebody on the same side has the ball
fn support(role, side, shout, bf) {
    let way = ahead(side);
    if role == 0 { return [4.5 + (this.ball.x - 4.5) * 0.3, 7.0 + way * limit(bf - 5.0, -5.4, if shout == "push" { -1.6 } else { -3.4 })]; }
    let base = [0.0, -1.0, 0.2, 2.2, 3.4][role];
    let f = limit(base + bf * 0.55 + switch shout { "push" => 1.5, "hold" => if role > 3 { 0.4 } else { -1.8 }, _ => if role > 2 { 0.7 } else { -0.8 } }, -4.6, 5.3);
    let wide = switch shout { "push" => 0.85, "hold" => 0.9, _ => 1.25 };
    let x = 4.5 + [0.0, -2.2, 2.2, -2.5, 1.3][role] * wide;
    // Of three places, the one with the most room
    let best = [x, 7.0 + way * f];
    let most = -1.0;
    for k in 0..3 {
        let cx = limit(x + [0.0, 1.3, -1.3][k], 0.7, 8.3);
        let cz = 7.0 + way * (f + [0.0, -0.8, 0.7][k]);
        let close = this.men.near(cx, cz, 1 - side);
        let room = if close.len() > 0 { min(close[0][1], 1.6) } else { 1.6 };
        if room > most + 0.25 { most = room; best = [cx, cz]; }
    }
    best
}

// Where to be when the others have it
fn mark(role, side, shout, bx, bz, bf) {
    let way = ahead(side);
    let home = 7.0 - way * 6.0;
    if role == 0 { return [4.5 + (bx - 4.5) * 0.22, 7.0 - way * (if shout == "push" { 4.5 } else { limit(5.6 - max(bf, -1.0) * 0.1, 4.9, 5.7) })]; }
    if shout == "hold" {
        // A line across the way to the hoop, and one goo left in front for when it's won back
        if role == 4 { return [6.2, 7.0 + way * 0.9]; }
        let k = [0.0, -1.0, 1.0, 0.0][role];
        let part = if bf < -2.0 { 0.42 } else { 0.55 };
        let mx = bx + (4.5 - bx) * part;
        let mz = bz + (home - bz) * part;
        return [mx + k * 1.15, limit(mz, 1.6, 12.4)];
    }
    // Somebody of theirs, from the other end of the pitch
    let k = (1 - side) * 5 + [0, 4, 3, 2, 1][role];
    let ox = this.men[k].x;
    let oz = this.men[k].z;
    let part = if shout == "push" { 0.12 } else { 0.32 };
    [ox + (4.5 - ox) * part + (bx - ox) * 0.14, oz + (home - oz) * part + (bz - oz) * 0.1]
}

// How far off a fling may go, as a spread around the hoop's middle
fn spread(skill, d, near) { (0.2 + d * 0.105 * (1.32 - skill * 0.075)) * (if near > 1.7 && d < 4.5 { 0.8 } else { 1.0 + max(1.1 - near, 0.0) * 0.55 }) }
fn good_from(f) { let t = limit((f + 7.0) / 14.0, 0.0, 1.0); 0.26 + 0.5 * t * t * t }

fn with_ball(i, p, pace) {
    let s = p.side;
    let way = ahead(s);
    let gz = hoop_z(s);
    let d = distance(p.x, p.z, 4.5, gz);
    let shout = this.shouts[s];
    if this.sling[s] > this.at { this.sling[s] = 0.0; this.shoot(i, p, d, 9.0, true); return; }
    let around = this.men.near(p.x, p.z, 1 - s);
    let near = if around.len() > 0 { around[0][1] } else { 9.0 };
    let dodge = 0.0;
    for a in around { if a[1] > 2.4 { break; } if (this.men[a[0]].z - p.z) * way > -0.2 { dodge += (if this.men[a[0]].x > p.x { -1.0 } else { 1.0 }) * (2.4 - a[1]); } }
    let lane = 0.0;
    for o in this.men.in_way(p.x, p.z, 4.5, gz, 0.9, 1 - s) { if o[1] > 0.02 { lane += if o[1] * d < 1.5 || d * (1.0 - o[1]) < 1.6 { 1.0 } else { 0.15 }; } }
    let r = 0.62 / spread(this.now(p.q, p.e, s, p.f), d, near);
    let clean = r * r / (r * r + 1.1);
    let quick = this.at - this.passed < 0.8;
    let shot = clean * (1.0 - min(lane * if quick { 0.14 } else { 0.24 }, 0.8));
    if this.wall[1 - s] > this.at { shot *= 0.15; }
    let f = (p.z - 7.0) * way;
    // Nobody may keep it for ever: the longer a side has had it, the more anybody feels like flinging
    // (Nor may a match go long without a fling from anybody)
    let dull = max(this.flung - this.left - 14.0, 0.0);
    let tired_of_it = max(this.had - 8.0, 0.0) * 0.05 + dull * 0.02;
    let want = switch shout { "push" => shot * 1.12 + 0.02, "hold" => shot, _ => if shot > 0.28 { shot * 1.05 } else { shot * 0.75 } } + if d < 6.5 { tired_of_it } else { 0.0 } - max(d - 3.5, 0.0) * 0.06;
    let keep = good_from(f + 1.3) - (if near < 1.3 { (1.3 - near) * (0.22 - this.now(p.q, p.e, p.side, p.g) * 0.012) } else { 0.0 }) + switch shout { "push" => 0.05, "hold" => 0.02, _ => -0.02 } - tired_of_it * 0.6 - max(p.run - 1.6, 0.0) * 0.06;
    let best = -1;
    let most = max(want, keep);
    if p.run > (if shout == "pass" { 0.3 } else { 0.5 }) || p.run > 0.1 && near < 0.9 {
        for j in s * 5..s * 5 + 5 {
            if j == i { continue; }
            if this.men[j].out { continue; }
            let mx = this.men[j].x;
            let mz = this.men[j].z;
            let away = distance(mx, mz, p.x, p.z);
            if away < 1.3 || away > 7.5 { continue; }
            let mf = (mz - 7.0) * way;
            let close = this.men.near(mx, mz, 1 - s);
            let room = if close.len() > 0 { min(close[0][1], 2.0) } else { 2.0 };
            let stop = 0.0;
            for o in this.men.in_way(p.x, p.z, mx, mz, 0.75, 1 - s) { if o[1] > 0.06 && o[1] < 0.95 { stop += 0.3; } }
            let friend = if s == 0 { this.bond[(i % 5) * 5 + j % 5] } else { 1.2 };
            let safe = limit(0.98 - away * 0.022 - stop + friend * 0.03, 0.05, 1.0);
            let v = safe * (good_from(mf) + room * 0.045) - (1.0 - safe) * 0.14 + switch shout { "push" => if mf > f { 0.03 } else { -0.04 }, "hold" => if mf > f + 2.0 { 0.03 } else { -0.02 }, _ => (room - min(near, 2.0)) * 0.05 };
            if v > most { most = v; best = j; }
        }
    }
    if best >= 0 { this.pass_to(i, p, best); return; }
    if want >= keep && want > 0.12 || d < 1.35 || (this.had > 14.0 || dull > 8.0) && d < 7.5 { this.shoot(i, p, d, near, false); return; }
    // Carry it on, around whoever is in front
    this.men[i].run = p.run + 0.2;
    let tx = limit(p.x + limit(dodge, -1.6, 1.6) + (4.5 - p.x) * (if f > 2.0 { 0.45 } else { 0.1 }), 0.6, 8.4);
    this.men[i].to = [tx, limit(p.z + way * (if near < 0.9 { 1.0 } else { 1.8 }), 0.6, 13.4)];
    this.men[i].pace = pace * if p.q == "big" { 0.94 } else { 0.86 };
}

fn wobble() { (random() + random() + random() - 1.5) * 2.0 }

fn pass_to(i, p, j) {
    let m = this.men[j];
    let s = p.side;
    let away = distance(m.x, m.z, p.x, p.z);
    let long = away / (6.6 + this.now(p.q, p.e, p.side, p.f) * 0.18);
    let friend = if s == 0 { this.bond[(i % 5) * 5 + j % 5] } else { 1.2 };
    let miss = (0.06 + away * 0.05) * (1.35 - this.now(p.q, p.e, p.side, p.f) * 0.07 - friend * 0.09);
    // (Ahead of somebody who's running)
    let lead = if m.to != () { let w = max(distance(m.x, m.z, m.to[0], m.to[1]), 0.01); let by = min(m.pace * long * 0.8, w); [(m.to[0] - m.x) / w * by, (m.to[1] - m.z) / w * by] } else { [0.0, 0.0] };
    this.ball.at = -1;
    this.ball.fly = #{ kind: "pass", by: i, to: j, side: s, friend: friend, x: p.x, y: 0.7, z: p.z, tx: limit(m.x + lead[0] + wobble() * miss, 0.4, 8.6), ty: 0.6, tz: limit(m.z + lead[1] + wobble() * miss, 0.4, 13.6), t: 0.0, long: long, arc: 0.12 + max(away - 3.0, 0.0) * 0.25, bend: if p.q == "curve" { 0.7 } else { 0.0 }, sure: false, ok: false, quick: false, tried: [] };
    this.men[i].turn = atan(m.x - p.x, m.z - p.z) * 57.29578;
    this.men[j].think = this.at;
    sound("fling");
}

fn shoot(i, p, d, near, sure) {
    let s = p.side;
    let gz = hoop_z(s);
    let wide = if sure { 0.12 + d * 0.016 } else { spread(this.now(p.q, p.e, s, p.f), d, near) };
    let ex = wobble() * wide;
    let ey = wobble() * wide * 0.6;
    this.ball.at = -1;
    this.ball.fly = #{ kind: "shot", by: i, to: -1, side: s, friend: 0.0, x: p.x, y: 0.75, z: p.z, tx: 4.5 + ex, ty: max(2.05 + ey, 0.5), tz: gz, t: 0.0, long: max(d / (if sure { 13.0 } else { 7.4 }), 0.22), arc: if sure { 0.35 } else { 0.25 + d * 0.13 }, bend: if p.q == "curve" { 0.8 } else { 0.0 }, sure: sure, quick: this.at - this.passed < 1.0, ok: ex * ex + ey * ey < 0.38, tried: [] };
    this.men[i].turn = atan(4.5 - p.x, gz - p.z) * 57.29578;
    this.men[i].leap = this.at; this.men[i].think = this.at + 0.4;
    this.stats[s].shots += 1;
    this.flung = this.left;
    sound(if sure { "big" } else { "fling" });
}

fn tackle(i, h) {
    let p = this.men[i];
    let o = this.men[h];
    this.men[i].cool = this.at + 0.85;
    if this.big != () && this.big.side == o.side { this.knock(i, o, 0.9); return; }
    // Some have a trick for this, now and then
    if o.trick <= this.at && (o.q == "hop" || o.q == "split") {
        this.men[h].trick = this.at + 9.0; this.men[h].leap = this.at; this.floor_it(i, 0.8);
        this.say_on(h, if o.q == "hop" { "Boing!" } else { "Split!" }, "light");
        if o.q == "split" { this.fx.push(#{ kind: "half", x: p.x, z: p.z, t: 0.0, words: "", color: "", who: h }); }
        return;
    }
    let chance = 0.24 + (this.now(p.q, p.e, p.side, p.g) - this.now(o.q, o.e, o.side, o.g)) * 0.045 + (if this.shouts[p.side] == "hold" && this.shouts[o.side] == "push" { 0.15 } else if this.shouts[p.side] == "push" { 0.03 } else if this.shouts[o.side] == "pass" { -0.13 } else { 0.0 }) - (if o.q == "stick" { 0.18 } else { 0.0 }) + (if p.q == "sneak" { 0.08 } else { 0.0 });
    if random() < limit(chance, 0.08, 0.8) {
        this.floor_it(h, 0.7); this.men[i].fame += 1.0;
        this.stats[p.side].steals += 1;
        this.charge[p.side] = min(this.charge[p.side] + 0.07, 1.0);
        sound("steal");
        if random() < 0.6 { this.take(i); this.say_on(i, "Got it!", if p.side == 0 { "mint" } else { "light" }); }
        else { let a = random() * 6.28; this.let_loose(sin(a) * 2.6, 3.0, cos(a) * 2.6); }
    } else { this.floor_it(i, if o.q == "big" { 1.1 } else { 0.55 }); }
}
fn knock(i, from, time) {
    let p = this.men[i];
    if p.out { return; }
    this.floor_it(i, time);
    let a = max(distance(p.x, p.z, from.x, from.z), 0.1);
    this.men[i].x = limit(p.x + (p.x - from.x) / a * 0.5, 0.4, 8.6); this.men[i].z = limit(p.z + (p.z - from.z) / a * 0.5, 0.4, 13.6);
}

/* ---- The ball ---- */

fn move_ball(dt) {
    let b = this.ball;
    if b.at >= 0 { let p = this.men[b.at]; this.ball.x = p.x; this.ball.z = p.z; this.ball.y = 0.6; return; }
    if b.fly != () { this.fly_on(b.fly, dt); return; }
    if b.safe > 0.0 { this.ball.safe = b.safe - dt; }
    b.vy -= 11.0 * dt;
    b.x += b.vx * dt; b.y += b.vy * dt; b.z += b.vz * dt;
    if b.y < 0.22 { b.y = 0.22; let k = if b.vy < -1.2 { 0.8 } else { 1.0 - dt * 2.5 }; b.vy = if b.vy < -1.2 { b.vy * -0.55 } else { 0.0 }; b.vx *= k; b.vz *= k; }
    if b.x < 0.3 || b.x > 8.7 { b.x = limit(b.x, 0.3, 8.7); b.vx *= -0.7; }
    if b.z < 0.3 || b.z > 13.7 { b.z = limit(b.z, 0.3, 13.7); b.vz *= -0.7; }
    this.ball.x = b.x; this.ball.y = b.y; this.ball.z = b.z; this.ball.vx = b.vx; this.ball.vy = b.vy; this.ball.vz = b.vz;
    if this.ball.safe > 0.0 || b.y > 1.3 { return; }
    for o in this.men.near(b.x, b.z, "") {
        if o[1] > 0.92 { break; }
        let q = if o[1] > 0.56 { this.men[o[0]].q } else { "snag" };
        if q == "snag" || q == "reach" { this.take(o[0]); sound("catch"); return; }
    }
}

fn fly_on(y, dt) {
    y.t += dt / y.long;
    let t = min(y.t, 1.0);
    let hump = 4.0 * t * (1.0 - t);
    let bx = y.x + (y.tx - y.x) * t + y.bend * hump;
    let by = y.y + (y.ty - y.y) * t + y.arc * hump;
    let bz = y.z + (y.tz - y.z) * t;
    this.ball.x = bx; this.ball.y = by; this.ball.z = bz;
    this.ball.fly.t = y.t;
    let s = y.side;
    if !y.sure {
        for a in this.men.near(bx, bz, 1 - s) {
            let j = a[0];
            let off = a[1];
            if off > 1.45 { break; }
            if y.tried.contains(j) { continue; }
            let o = this.men[j];
            let long = if o.q == "reach" { 0.4 } else { 0.0 };
            let keeps = y.kind == "shot" && abs(bz - y.tz) < 1.5;
            if off > (if keeps { 1.05 } else { 0.58 }) + long || by > (if keeps { 3.2 } else { 1.2 }) + long { continue; }
            this.ball.fly.tried.push(j);
            let g = this.now(o.q, o.e, o.side, o.g);
            let chance = if y.kind == "shot" { (if keeps { if o.role == 0 { 0.5 } else { 0.27 } } else { 0.13 }) + g * 0.026 } else { 0.1 + g * 0.032 - y.friend * 0.035 + if o.q == "sneak" { 0.22 } else { 0.0 } + if this.shouts[o.side] == "push" { 0.37 } else { 0.0 } };
            if y.bend > 0.0 { chance *= 0.6; }
            // (Right after a pass, nobody is set yet)
            if y.quick { chance *= 0.3; }
            // (A side that holds is slow to come out, so somebody with time to look finds the gap)
            if this.shouts[s] == "pass" && this.shouts[o.side] == "hold" { chance *= 0.75; }
            if random() > chance { if y.kind == "shot" { this.men[j].leap = this.at; } continue; }
            this.men[j].leap = this.at;
            this.charge[o.side] = min(this.charge[o.side] + 0.06, 1.0);
            if y.kind == "shot" { this.stats[o.side].saves += 1; this.men[j].fame += 1.6; this.say_on(j, if keeps { "Saved!" } else { "Blocked!" }, if o.side == 0 { "mint" } else { "light" }); }
            else { this.stats[o.side].steals += 1; this.men[j].fame += 1.0; }
            this.fx.push(#{ kind: "arm", x: o.x, z: o.z, t: 0.0, words: "", color: "", who: j, bx: bx, by: by, bz: bz });
            sound("steal");
            if y.kind == "shot" && random() < 0.45 { let a = (random() - 0.5) * 2.0; this.let_loose(a * 3.0, 2.0, ahead(o.side) * (1.5 + random() * 2.0)); } else { this.take(j); }
            return;
        }
    }
    if y.t < 1.0 { return; }
    if y.kind == "shot" {
        let d = distance(y.x, y.z, y.tx, y.tz);
        if this.wall[1 - s] > this.at && abs(y.tx - 4.5) < 1.6 {
            this.stats[1 - s].saves += 1; sound("steal");
            this.fx.push(#{ kind: "say", x: 4.5, z: y.tz, t: 0.0, words: "Splat!", color: "light" });
            this.take((1 - s) * 5);
            return;
        }
        if y.ok { this.goal(s, y.by); return; }
        sound("rim");
        this.let_loose(wobble() * 1.8, 1.0, ahead(s) * -(1.2 + random() * 2.6));
        return;
    }
    // Whoever is closest to where a pass comes down has it
    let best = -1;
    let least = 1.05;
    for o in this.men.near(bx, bz, "") { if o[1] > 1.6 { break; } let a = o[1] - (if o[0] == y.to { 0.45 } else { 0.0 }) - if this.men[o[0]].q == "reach" { 0.3 } else { 0.0 }; if a < least { least = a; best = o[0]; } }
    if best < 0 { this.let_loose((y.tx - y.x) / y.long * 0.35, 1.0, (y.tz - y.z) / y.long * 0.35); return; }
    this.take(best);
    sound("catch");
    if this.men[best].side == s { this.stats[s].passes += 1; this.passed = this.at; this.men[y.by].fame += 0.15; this.charge[s] = min(this.charge[s] + 0.022, 1.0); }
}

fn goal(s, by) {
    this.score[s] += 1; this.kicks += 1;
    this.men[by].goals += 1; this.men[by].fame += 3.0;
    this.hot[s] = this.at + 20.0;
    this.charge[1 - s] = min(this.charge[1 - s] + 0.12, 1.0);
    this.play = "cheer"; this.wait = 2.4; this.big = (); if s == 0 { sound("cheer"); }
    this.wall = [0.0, 0.0];
    for i in 0..10 { this.men[i].thin = false; this.men[i].out = false; }
    this.fx.push(#{ kind: "goal", x: 4.5, z: hoop_z(s), t: 0.0, words: "", color: "", side: s });
    sound(if s == 0 { "goal" } else { "gulp" });
    this.scorer = by;
}

/* ---- Big moves ---- */

fn use_move(s) {
    if this.charge[s] < 1.0 || this.play != "on" || this.big != () { return false; }
    this.charge[s] = 0.0;
    sound("big");
    switch this.moves[s] {
        "wall" => { this.wall[s] = this.at + 8.0; }
        "sling" => { this.sling[s] = this.at + 6.0; if this.ball.at >= 0 && this.men[this.ball.at].side == s { this.men[this.ball.at].think = this.at; } }
        _ => {
            let who = this.ball.at;
            if who < 0 || this.men[who].side != s { let least = 99.0; for i in s * 5 + 1..s * 5 + 5 { let a = distance(this.men[i].x, this.men[i].z, this.ball.x, this.ball.z); if a < least { least = a; who = i; } } }
            this.big = #{ side: s, who: who, left: 5.0 };
            for i in s * 5..s * 5 + 5 { this.men[i].thin = true; this.men[i].out = false; }
        }
    }
    this.fx.push(#{ kind: "move", x: 4.5, z: 7.0, t: 0.0, words: move_name(this.moves[s]) + "!", color: "", side: s });
    true
}

// Everybody clings to one goo, which rolls over whoever is in the way
fn roll_on(dt) {
    let g = this.big;
    let s = g.side;
    let p = this.men[g.who];
    this.big.left = g.left - dt;
    let b = this.ball;
    let has = b.at == g.who;
    let gz = hoop_z(s);
    let to = if has { [4.5, gz] } else { [b.x, b.z] };
    this.men[g.who].to = to;
    this.men[g.who].pace = 3.1 + p.d * 0.08;
    for i in s * 5..s * 5 + 5 { if i != g.who { this.men[i].to = [p.x, p.z]; this.men[i].pace = 4.6; } }
    for j in 5 - s * 5..10 - s * 5 { let o = this.men[j]; if distance(o.x, o.z, p.x, p.z) < 0.95 { this.knock(j, p, 1.1); if b.at == j { this.take(g.who); has = true; } } }
    if !has && b.fly == () && b.at < 0 && distance(b.x, b.z, p.x, p.z) < 1.0 { this.take(g.who); has = true; }
    if !has && b.at >= 0 && this.men[b.at].side == s { this.take(g.who); has = true; }
    let d = distance(p.x, p.z, 4.5, gz);
    if has && d < 2.3 || this.big.left <= 0.0 {
        this.big = ();
        for i in s * 5..s * 5 + 5 { this.men[i].thin = false; }
        if has { this.shoot(g.who, p, d, 2.0, false); }
    }
}

/* ---- The other team's coach ---- */

fn foe_coach(dt) {
    this.plan_in -= dt;
    if this.plan_in <= 0.0 && this.shouts[1] != this.plan { this.shouts[1] = this.plan; sound("shout"); }
    if this.plan_in <= 0.0 {
        let wit = [0.15, 0.3, 0.45, 0.6, 0.65][this.division];
        let more = this.score[1] - this.score[0];
        this.plan_in = 11.0 + random() * 7.0;
        this.plan = if this.left < 32.0 && more < 0 { "push" } else if this.left < 26.0 && more > 0 { "hold" } else if random() < wit { answer_to(this.shouts[0]) } else if random() < 0.55 { this.foe.style } else { pick(["push", "hold", "pass"]) };
        // (The first change comes at once, then each is planned ahead, so a lookout can see it coming)
    }
    if this.charge[1] >= 1.0 {
        this.itch -= dt;
        if this.itch > 0.0 { return; }
        let has = this.ball.at >= 5;
        let good = switch this.moves[1] { "wall" => this.ball.at >= 0 && !has && this.ball.z < 5.0, _ => has };
        if good && this.use_move(1) { this.itch = 1.0 + random() * 8.0; }
    }
}

fn shout(what) {
    if this.play == "wait" { this.shouts[0] = what; this.play = "on"; sound("whistle"); return; }
    if this.shouts[0] == what || this.breath > 0.0 { return; }
    this.shouts[0] = what; this.breath = 3.0;
    sound("shout");
}

fn swap_in(id) {
    let i = this.out;
    if i < 0 || this.swapped || this.on_pitch.contains(id) { return; }
    let p = this.men[i];
    this.ended[p.who] = p.e;
    this.men[i] = this.my_man(id, p.role);
    for k in ["x", "z", "turn"] { this.men[i][k] = p[k]; }
    this.on_pitch.push(id);
    this.swapped = true; this.out = -1; this.play = this.back_to;
    this.old_fame.push([p.who, p.fame, p.goals]);
    this.find_bonds();
    sound("shout");
}

/* ---- After a match ---- */

fn end_match() {
    let own = this.score[0];
    let other = this.score[1];
    // A cup match needs a winner: whoever flung more is let through, and the player's team when that's even too
    let won = own > other || this.cup != () && own == other && this.stats[0].shots >= this.stats[1].shots;
    let drawn = own == other && this.cup == ();
    this.played += 1;
    let fame = this.old_fame;
    for i in 0..5 { let p = this.men[i]; fame.push([p.who, p.fame, p.goals]); this.ended[p.who] = p.e; }
    let star = fame[0];
    for f in fame { if f[1] > star[1] { star = f; } this.goos[f[0]].goals += f[2]; }
    let grew = [];
    for id in this.have {
        let g = this.goos[id];
        if this.on_pitch.contains(id) {
            g.games += 1; g.xp += 1;
            g.mood = limit(g.mood + (if won { 1 } else if drawn { 0 } else { -1 }) + (if id == star[0] { 1 } else { 0 }), if this.has_room("snack") { 2 } else { 0 }, 4);
            g.fresh = limit(this.ended[id] + if this.has_room("nap") { 0.62 } else { 0.46 }, 0.5, 1.0);
            // (Playing teaches too: a little to everybody, and more to the one who did best)
            if id == star[0] || g.xp >= 3 {
                if g.xp >= 3 { g.xp = 0; }
                let k = pick(["f", "d", "g"]);
                if g[k] < 10 { g[k] += 1; grew.push([id, k]); }
            }
        } else { g.fresh = 1.0; if g.mood < 2 { g.mood += 1; } }
        this.goos[id] = g;
    }
    for i in 0..this.on_pitch.len() { for j in i + 1..this.on_pitch.len() { this.befriend(this.on_pitch[i], this.on_pitch[j], 0.25); } }
    let most = "hold";
    for k in ["push", "pass"] { if this.shout_time[k] > this.shout_time[most] { most = k; } }
    let got = (if won { 3 } else if drawn { 2 } else { 1 }) + min(own, 3);
    this.cheers += got;
    if won { this.won_ever += 1; }
    this.last = #{ won: won, drawn: drawn, own: own, other: other, star: star[0], grew: grew, got: got, foe: this.foe_id, cup: this.cup != (), most: most };
    this.todo = ["train"];
    if this.cup != () {
        if won { this.cup.round += 1; if this.cup.round > 2 { this.todo.push("cup won"); } } else { this.cup.again += 1; }
    } else {
        this.put_result(7, own, other);
        this.put_result(this.round, other, own);
        this.play_others(this.round);
        this.places.push(this.my_place());
        this.round += 1;
        if this.round > 6 { this.todo.push("season"); }
    }
    for j in content("joins") { if this.played >= j[0] && !this.have.contains(j[1]) { this.todo.push("join"); this.joining = j[1]; break; } }
    if this.cheers >= this.need && this.built.len() < content("rooms").len() { this.todo.push("build"); }
    this.make_offers();
    this.phase = "after";
    this.men = []; this.fx = [];
    this.fast = false;
    sound(if won { "win" } else if drawn { "shout" } else { "lose" });
}

fn befriend(a, b, much) { let k = pair(a, b); this.friends[k] = min((this.friends[k] ?? 0.0) + much * if this.has_room("bench") { 2.0 } else { 1.0 }, 5.0); }

// Three things to train, each different. The goos in them are drawn by lot, those who know less more often
fn make_offers() {
    let kinds = shuffled(["f", "d", "g", "friends", if random() < 0.5 { "picnic" } else { "rest" }]);
    this.offers = [];
    for kind in kinds {
        if this.offers.len() == 3 { break; }
        let who = [];
        if kind == "picnic" || kind == "rest" { this.offers.push(#{ kind: kind, who: who }); continue; }
        let all = shuffled(this.have);
        let many = if kind == "friends" { 2 } else if this.has_room("gym") { 3 } else { 2 };
        for id in all { if who.len() < many && (kind == "friends" || this.goos[id][kind] < 10) { who.push(id); } }
        if kind == "friends" && (this.friends[pair(who[0], who[1])] ?? 0.0) >= 5.0 { kind = "picnic"; who = []; }
        if who.len() == 0 && kind != "picnic" { continue; }
        this.offers.push(#{ kind: kind, who: who });
    }
    if this.offers.len() == 0 { this.offers.push(#{ kind: "picnic", who: [] }); }
}
fn offer_words(kind) { switch kind { "f" => ["Fling Practice", "Better flings and passes"], "d" => ["Races", "Quicker on the pitch"], "g" => ["Tug of War", "Better at stealing and holding on"], "friends" => ["A Day Together", "Friends pass better to each other"], "picnic" => ["Picnic", "Everybody's mood goes up"], _ => ["Day Off", "Everybody is rested"] } }

fn train(k) {
    if k >= this.offers.len() { return; }
    let o = this.offers[k];
    switch o.kind {
        "picnic" => for id in this.have { this.goos[id].mood = min(this.goos[id].mood + 1, 4); },
        "rest" => for id in this.have { this.goos[id].fresh = 1.0; },
        "friends" => this.befriend(o.who[0], o.who[1], 1.5),
        _ => for id in o.who { this.goos[id][o.kind] = min(this.goos[id][o.kind] + 1, 10); }
    }
    sound("grow");
    this.next_thing();
}

fn next_thing() {
    if this.todo.len() == 0 {
        this.phase = "home";
        if this.won_ever > 0 { this.tell("first"); }
        return;
    }
    let t = this.todo.remove(0);
    this.phase = t;
    if t == "season" { this.end_season(); }
    if t == "cup won" { this.win_cup(); }
}

// The top two go up. Everybody else keeps all they have, and has another season
fn end_season() {
    let place = this.my_place();
    let up = place <= 2;
    this.last = #{ place: place, up: up, division: this.division, order: this.standing(), table: this.table, clubs: this.clubs, season: this.season };
    this.places = [];
    this.season += 1;
    if up && this.division >= 3 { this.start_cup(); }
    else if up { this.division += 1; }
    if this.division == 4 && !up && place > 5 { this.tide = max(this.tide - 1, 0); }
    this.new_season();
    this.cheers += if up { 6 } else { 3 };
    sound(if up { "win" } else { "shout" });
}
fn start_cup() {
    let foes = [];
    if this.division == 3 { foes = ["masters", "glimmer", "royals"]; }
    else { for i in [1, 3, 6] { foes.push(this.clubs[i]); } }
    this.cup = #{ round: 0, foes: foes, again: 0 };
}
fn win_cup() {
    this.cups.push(if this.cup.again == 0 { "gold" } else { "silver" });
    this.last = #{ again: this.cup.again, first: this.division == 3 };
    this.cup = ();
    this.cheers += 10;
    if this.division == 3 { this.division = 4; this.new_season(); } else { this.tide += 1; }
    sound("win");
}

fn leave_season() {
    this.next_thing();
    if this.division > 0 && this.division < 4 { this.tell("up" + this.division); }
    if this.cup != () { this.tell("cup"); }
}

fn build(id) {
    if this.built.contains(id) { return; }
    this.built.push(id);
    this.need += 9 + this.built.len() * 2;
    sound("grow");
    this.next_thing();
}
fn rooms_left() { let all = []; for r in content("rooms") { if !this.built.contains(r.id) && all.len() < 3 { all.push(r); } } all }

/* ---- Time ---- */

fn on_frame(seconds) {
    this.time += seconds;
    if this.talk_frame(seconds) { return true; }
    this.note_frame(seconds);
    if this.phase != "match" { return true; }
    let k = 0;
    while k < this.fx.len() { this.fx[k].t += seconds; if this.fx[k].t >= 1.3 { this.fx.remove(k); } else { k += 1; } }
    if this.play == "wait" || this.play == "swap" { return true; }
    if this.fast { seconds *= 2.0; }
    if this.play == "cheer" || this.play == "over" {
        this.wait -= seconds;
        this.party(seconds);
        if this.wait <= 0.0 {
            if this.play == "over" { this.end_match(); }
            else if this.gold || this.left <= 0.0 { this.play = "over"; this.wait = 2.6; sound("whistle"); }
            else { this.play = "on"; this.line_up(if this.scorer < 5 { 1 } else { 0 }); }
        }
        return true;
    }
    // A fling that's going in slows down on the way
    let y = this.ball.fly;
    if y != () && y.kind == "shot" && y.ok && y.t > 0.3 && !this.fast && this.wall[1 - y.side] <= this.at { seconds *= 0.36; }
    // (In small steps, so nothing passes through anybody when time goes faster)
    while seconds > 0.0 && this.play == "on" {
        this.step(min(seconds, 0.05));
        seconds -= 0.05;
        // (A fling in the air when time runs out still counts)
        if this.left <= 0.0 && this.play == "on" && (this.ball.fly == () || this.ball.fly.kind != "shot") {
            if this.cup != () && this.score[0] == this.score[1] && !this.gold { this.gold = true; this.left = 40.0; this.say_so("Golden goo! The next goal wins"); sound("whistle"); }
            else { this.play = "over"; this.wait = 2.6; sound("whistle"); }
        }
    }
    true
}

// Hops of joy for one side, and a sad shuffle home for the other
fn party(seconds) {
    if this.play == "over" { return; }
    let s = if this.scorer < 5 { 0 } else { 1 };
    let to = this.men[this.scorer];
    for i in 0..10 {
        if i == this.scorer { this.men[i].to = [4.5, 7.0 + ahead(s) * 3.0]; this.men[i].pace = 2.0; }
        else if i / 5 == s { this.men[i].to = [to.x, to.z]; this.men[i].pace = 2.6; }
        else { this.men[i].to = [2.0 + (i % 5) * 1.25, 7.0 - ahead(1 - s) * 2.4]; this.men[i].pace = 1.3; }
    }
    this.men.walk(pitch(), min(seconds, 0.1));
}

/* ---- What can be pressed ---- */

fn home_buttons() {
    let club = content("clubs")[this.next_foe()];
    [#{ id: "play", x: 0.05, y: 1.27, w: 0.9, h: 0.155, label: "Play " + club.name },
     #{ id: "table", x: 0.05, y: 1.445, w: 0.29, h: 0.115, label: "Table" },
     #{ id: "goos", x: 0.355, y: 1.445, w: 0.29, h: 0.115, label: "Your goos" },
     #{ id: "kit", x: 0.66, y: 1.445, w: 0.29, h: 0.115, label: "Name, colors, and badge" }]
}
fn shout_button(k) { #{ id: ["push", "hold", "pass"][k], x: 0.025 + k * 0.2, y: 1.39, w: 0.19, h: 0.185, label: ["Push Up: run forward and press them", "Hold: stay back and guard the hoop", "Pass Around: spread out and find the gap"][k] } }
fn move_button() { #{ id: "move", x: 0.785, y: 1.37, w: 0.195, h: 0.205, label: "Your big move" } }
fn swap_button() { #{ id: "swap", x: 0.63, y: 1.425, w: 0.145, h: 0.15, label: "Swap a goo" } }
fn fast_button() { #{ id: "fast", x: 0.845, y: 0.19, w: 0.13, h: 0.085, label: "Faster" } }
fn start_shout(k) { #{ id: ["push", "hold", "pass"][k], x: 0.05 + k * 0.305, y: 1.17, w: 0.29, h: 0.36, label: "Start with " + shout_name(["push", "hold", "pass"][k]) } }
fn team_card(i) { #{ x: 0.03 + (i % 3) * 0.315, y: 0.385 + (i / 3) * 0.226, w: 0.305, h: 0.216 } }
fn third(i, y, h) { #{ x: 0.03 + i * 0.315, y: y, w: 0.305, h: h } }
fn swatch(row, i, n) { let w = 0.92 / n; #{ x: 0.04 + i * w, y: [0.0, 0.0, 0.84, 0.955, 1.07, 1.185, 1.3][row], w: w - 0.008, h: 0.1 } }
fn done_button() { #{ id: "done", x: 0.2, y: 1.44, w: 0.6, h: 0.125, label: "Done" } }

fn spots() {
    if this.talking() { return talk_spots(); }
    let all = [];
    switch this.phase {
        "home" => { return this.home_buttons(); }
        "team" | "goos" => {
            let team = this.phase == "team";
            if team { all.push(#{ id: "go", x: 0.52, y: 1.455, w: 0.45, h: 0.125, label: "To the pitch" }); all.push(#{ id: "auto", x: 0.25, y: 1.455, w: 0.26, h: 0.125, label: "Pick five for me" }); }
            all.push(#{ id: "back", x: 0.03, y: 1.455, w: 0.21, h: 0.125, label: "Back" });
            for i in 0..this.have.len() {
                let id = this.have[i];
                let s = team_card(i);
                let g = this.goos[id];
                let c = content("goos")[id];
                s.id = "goo " + id;
                s.label = c.name + ", " + c.quirk + ", fling " + g.f + ", dash " + g.d + ", grip " + g.g + ", " + (g.fresh * 100.0).round().to_int() + "% rested" + if team { if this.five.contains(id) { ", playing" } else { ", on the bench" } } else { "" };
                all.push(s);
            }
            if team { let m = this.moves_open(); for i in 0..m.len() { let s = third(i, 1.3, 0.14); s.id = "move " + m[i]; s.label = move_name(m[i]) + ": " + move_about(m[i]); all.push(s); } }
        }
        "table" => { all.push(#{ id: "back", x: 0.3, y: 1.44, w: 0.4, h: 0.125, label: "Back" }); }
        "kit" => {
            all.push(done_button());
            for k in 0..2 { for d in 0..2 { all.push(#{ id: "name " + k + " " + d, x: 0.04 + k * 0.47 + d * 0.35, y: 0.07, w: 0.1, h: 0.1, label: (if d == 0 { "Last " } else { "Next " }) + if k == 0 { "first word" } else { "second word" } }); } }
            let c = [[2, "kit", 10], [3, "trim", 10], [4, "marks", 7], [5, "shape", 8], [6, "sign", 8]];
            for r in c { for i in 0..r[2] { let s = swatch(r[0], i, r[2]); s.id = r[1] + " " + i; s.label = switch r[1] { "kit" => "Color ", "trim" => "Second color ", "marks" => "Pattern ", "shape" => "Badge ", _ => "Sign " } + (i + 1); all.push(s); } }
        }
        "after" | "season" | "cup won" => { all.push(done_button()); all[0].label = "Go on"; }
        "train" => for i in 0..this.offers.len() { let o = this.offers[i]; let w = offer_words(o.kind); let s = #{ id: "train " + i, x: 0.05, y: 0.31 + i * 0.4, w: 0.9, h: 0.375, label: w[0] + ". " + w[1] }; for id in o.who { s.label += ", " + content("goos")[id].name; } all.push(s); },
        "join" => { all.push(#{ id: "welcome", x: 0.35, y: 1.4, w: 0.6, h: 0.14, label: "Welcome!" }); all.push(#{ id: "later", x: 0.05, y: 1.4, w: 0.28, h: 0.14, label: "Not yet" }); }
        "build" => { let r = this.rooms_left(); for i in 0..r.len() { all.push(#{ id: "room " + r[i].id, x: 0.05, y: 0.44 + i * 0.36, w: 0.9, h: 0.335, label: r[i].name + ": " + r[i].about }); } }
        "match" => {
            if this.play == "wait" { for k in [1, 0, 2] { all.push(start_shout(k)); } return all; }
            if this.play == "swap" {
                for i in 0..5 { all.push(#{ id: "out " + i, x: 0.03 + i * 0.19, y: 0.36, w: 0.18, h: 0.4, label: "Take off " + content("goos")[this.men[i].who].name + ", " + (this.men[i].e * 100.0).round().to_int() + "% rested" }); }
                let n = 0;
                if this.out >= 0 { for id in this.have { if !this.on_pitch.contains(id) { let s = bench_spot(n); s.id = "in " + id; s.label = "Bring on " + content("goos")[id].name; all.push(s); n += 1; } } }
                all.push(#{ id: "back", x: 0.3, y: 1.44, w: 0.4, h: 0.125, label: "Never mind" });
                return all;
            }
            if this.play == "over" { return all; }
            for k in 0..3 { all.push(shout_button(k)); }
            if !this.swapped && this.have.len() > 5 { all.push(swap_button()); }
            all.push(move_button());
            all.push(fast_button());
        }
        _ => {}
    }
    all
}
fn bench_spot(n) { #{ x: 0.03 + (n % 4) * 0.2375, y: 0.88 + (n / 4) * 0.27, w: 0.2275, h: 0.26 } }

fn on_spot(id) {
    if this.talk_spot(id) { return true; }
    if this.talking() { return false; }
    let part = id.split(" ");
    switch this.phase {
        "home" => {
            sound("tap");
            switch id { "play" => { this.phase = "team"; this.look_at = this.five[0]; } "table" => { this.phase = "table"; } "goos" => { this.phase = "goos"; } "kit" => { this.phase = "kit"; } _ => return false }
        }
        "team" | "goos" => {
            sound("tap");
            switch part[0] {
                "back" => { this.phase = "home"; while this.five.len() < 5 { for w in this.have { if this.five.len() < 5 && !this.five.contains(w) { this.five.push(w); } } } }
                "go" => { if this.five.len() < 5 { sound("no"); this.say_so("Pick five goos to play"); } else { if !this.moves_open().contains(this.move) { this.move = "big"; } this.open_match(); } }
                "auto" => this.pick_for_me(),
                "move" => { this.move = part[1]; }
                "goo" => {
                    let w = part[1];
                    this.look_at = w;
                    if this.phase == "team" {
                        let k = this.five.index_of(w);
                        if k >= 0 { this.five.remove(k); } else if this.five.len() < 5 { this.five.push(w); } else { sound("no"); this.say_so("Take somebody out first"); }
                    }
                }
                _ => return false
            }
        }
        "table" => { sound("tap"); this.phase = "home"; }
        "kit" => {
            sound("tap");
            switch part[0] {
                "done" => { this.phase = "home"; }
                "name" => { let by = if part[2] == "0" { 7 } else { 1 }; if part[1] == "0" { this.first = (this.first + by) % 8; } else { this.second = (this.second + by) % 8; } }
                "kit" => { let n = parse_int(part[1]); if n == this.trim { this.trim = this.kit; } this.kit = n; }
                "trim" => { let n = parse_int(part[1]); if n == this.kit { this.kit = this.trim; } this.trim = n; }
                "marks" => { this.marks = parse_int(part[1]); }
                "shape" => { this.shape = parse_int(part[1]); }
                "sign" => { this.sign = parse_int(part[1]); }
                _ => return false
            }
        }
        "after" | "cup won" => { sound("tap"); let was = this.phase; let first = this.last.first ?? false; this.next_thing(); if was == "cup won" && first { this.tell("end"); } }
        "season" => { sound("tap"); this.leave_season(); }
        "train" => this.train(parse_int(part[1])),
        "join" => { if id == "welcome" { this.join(this.joining, max((this.the_division().power - 3.8).round().to_int(), 0)); sound("win"); } else { sound("tap"); } this.next_thing(); }
        "build" => this.build(part[1]),
        "match" => {
            switch part[0] {
                "push" | "hold" | "pass" => this.shout(id),
                "swap" => { if this.swapped { return false; } sound("tap"); this.back_to = this.play; this.play = "swap"; this.out = -1; }
                "out" => { sound("tap"); this.out = parse_int(part[1]); }
                "in" => this.swap_in(part[1]),
                "back" => { sound("tap"); this.play = this.back_to; }
                "move" => { if !this.use_move(0) { sound("no"); if this.charge[0] < 1.0 { this.say_so("Still filling up"); } } }
                "fast" => { sound("tap"); this.fast = !this.fast; }
                _ => return false
            }
        }
        _ => return false
    }
    true
}

fn on_key(key) {
    if this.talking() { return this.talk_key(if key == "Backspace" || key == "e" { "r" } else { key }); }
    if key == "Backspace" || key == "Escape" { if this.phase == "team" || this.phase == "goos" || this.phase == "table" || this.phase == "match" && this.play == "swap" { return this.on_spot("back"); } if this.phase == "kit" { return this.on_spot("done"); } return false; }
    if key == "e" && (this.phase == "team" || this.phase == "goos" || this.phase == "table" || this.phase == "match" && this.play == "swap") { return this.on_spot("back"); }
    if this.phase != "match" || this.play == "swap" { return false; }
    switch key {
        "1" => this.shout("push"),
        "2" => this.shout("hold"),
        "3" => this.shout("pass"),
        "q" => if this.play != "over" && !this.swapped && this.have.len() > 5 { return this.on_spot("swap"); },
        "e" => if this.play == "on" { return this.on_spot("move"); },
        "f" => { this.fast = !this.fast; }
        _ => return false
    }
    true
}

fn finished() { false }
fn status() { if this.cup != () { "Color Cup" } else { "Season " + this.season + ", " + this.the_division().name } }

/* ---- The demo ---- */

// A club in the middle of its years, with a few rooms built and more goos to choose from
fn watch_start() {
    this.hush(); this.told = ["start", "first", "up1", "up2", "up3", "cup", "end"];
    for j in content("joins") { if this.have.len() < 11 && !this.have.contains(j[1]) { this.join(j[1], 1); } }
    this.division = 1 + random(3); this.season = this.division + 1 + random(2); this.played = 20; this.won_ever = 11;
    let need = this.the_division().power;
    for id in this.have { let g = this.goos[id]; for k in ["f", "d", "g"] { g[k] = limit(((g[k] + need) / 2.0 + 0.9).round().to_int(), 1, 10); } g.mood = 2 + random(3); g.fresh = 0.75 + random() * 0.25; this.goos[id] = g; }
    this.kit = random(10); this.trim = (this.kit + 1 + random(9)) % 10; this.first = random(8); this.second = random(8); this.shape = random(8); this.sign = random(8);
    for r in shuffled(content("rooms")).extract(0, 1 + this.division) { this.built.push(r.id); }
    this.need = 9 + this.built.len() * 4; this.cheers = this.need - 5;
    this.new_season();
    for i in 0..2 + random(4) { this.put_result(7, 1 + random(3), random(3)); this.put_result(i, random(2), random(3)); this.play_others(i); this.places.push(this.my_place()); this.round = i + 1; }
    this.shown = 0;
}
fn shows(id) { for s in this.spots() { if s.id == id { return true; } } false }
fn next_press() {
    switch this.phase {
        "home" => {
            if this.matched == true { return "next"; }
            this.shown += 1;
            if this.shown == 1 { return ["wait", 1.6]; }
            return #{ act: ["spot", ["table", "kit", "play"][min(this.shown - 2, 2)]], aim: 0.8, rest: 0.4 };
        }
        "table" => { return #{ act: ["spot", "back"], aim: 2.4, rest: 0.4 }; }
        "kit" => { this.shown += 1; return #{ act: ["spot", switch this.shown { 4 => "marks " + random(7), 5 => "sign " + random(8), _ => "done" }], aim: 0.9, rest: 0.5 }; }
        "team" => {
            // The best of those who are rested, and a big move that suits them
            this.shown += 1;
            if this.shown < 10 { this.shown = 10; return #{ act: ["spot", "auto"], aim: 1.4, rest: 0.8 }; }
            if this.shown == 11 { let m = this.moves_open(); return #{ act: ["spot", "move " + m[random(m.len())]], aim: 0.9, rest: 0.5 }; }
            return #{ act: ["spot", "go"], aim: 0.9, rest: 0.6 };
        }
        "match" => return this.next_shout(),
        "train" => {
            let best = 0; let most = -1;
            for i in 0..this.offers.len() { let n = 0; for w in this.offers[i].who { if this.five.contains(w) { n += 1; } } if n > most { most = n; best = i; } }
            return #{ act: ["spot", "train " + best], aim: 1.8, rest: 0.6 };
        }
        "join" => { return #{ act: ["spot", "welcome"], aim: 2.0, rest: 0.5 }; }
        "build" => { let r = this.rooms_left(); return #{ act: ["spot", "room " + r[random(r.len())].id], aim: 2.0, rest: 1.0 }; }
    }
    // After a match, a season, or a cup
    this.matched = true;
    #{ act: ["spot", "done"], aim: 3.0, rest: 0.5 }
}
fn next_shout() {
    // Each shout beats one and loses to another
    let want = answer_to(this.shouts[1]);
    if this.play == "wait" { return #{ act: ["spot", want], aim: 1.6, rest: 0.4 }; }
    if this.play == "swap" {
        if this.out < 0 { let least = 0; for i in 1..5 { if this.men[i].e < this.men[least].e { least = i; } } return #{ act: ["spot", "out " + least], aim: 0.9, rest: 0.4 }; }
        let best = ""; let most = -99.0; for id in this.have { if !this.on_pitch.contains(id) { let w = this.worth_now(id); if w > most { most = w; best = id; } } }
        return #{ act: ["spot", "in " + best], aim: 0.9, rest: 0.4 };
    }
    if this.play != "on" { return (); }
    if this.shouts[0] != want && this.breath <= 0.0 { return #{ act: ["spot", want], aim: 0.6, rest: 0.4 }; }
    if this.charge[0] >= 1.0 && this.big == () {
        let has = this.ball.at >= 0 && this.ball.at < 5;
        if if this.moves[0] == "wall" { this.ball.at >= 5 && this.ball.z > 8.5 } else { has } { return #{ act: ["spot", "move"], aim: 0.25, rest: 0.6 }; }
    }
    if this.left < 45.0 && this.shows("swap") { return #{ act: ["spot", "swap"], aim: 0.6, rest: 0.4 }; }
    if this.left < 38.0 && !this.fast { return #{ act: ["spot", "fast"], aim: 0.5, rest: 0.3 }; }
    ()
}

/* ---- Drawing: small things ---- */

fn draw_badge(shape, mark, c1, c2, x, y, s) {
    plain_sign(shape, x - s * 0.06, y - s * 0.05, s * 1.12, s * 1.12, "light");
    sign(shape, x, y, s, s, c1);
    sign(mark, x + s * 0.29, y + s * 0.28, s * 0.42, s * 0.42, c2);
}
fn my_badge(x, y, s) { draw_badge(content("shapes")[this.shape], content("signs")[this.sign], this.my_color(), this.my_trim(), x, y, s); }
fn club_badge(c, x, y, s) { draw_badge(c.badge[0], c.badge[1], c.c1, c.c2, x, y, s); }

// A picture for each shout, so it never takes reading
fn shout_sign(what, x, y, s, color) {
    switch what {
        "push" => for k in 0..2 { tube([[x + s * 0.14, y + s * (0.52 + k * 0.36)], [x + s * 0.5, y + s * (0.16 + k * 0.36)], [x + s * 0.86, y + s * (0.52 + k * 0.36)]], s * 0.17, color, color, 0.0); },
        "hold" => plain_sign("shield", x + s * 0.06, y, s * 0.88, s, color),
        _ => {
            tube([[x + s * 0.16, y + s * 0.76], [x + s * 0.5, y + s * 0.2], [x + s * 0.84, y + s * 0.76]], s * 0.08, color, color, 0.0);
            for p in [[0.16, 0.76], [0.5, 0.2], [0.84, 0.76]] { plain_oval(x + s * (p[0] - 0.16), y + s * (p[1] - 0.16), s * 0.32, s * 0.32, color); }
        }
    }
}
fn move_sign(m) { switch m { "big" => "cloud", "wall" => "shield", _ => "bolt" } }
fn skill_sign(k) { switch k { "f" => "star", "d" => "bolt", _ => "shield" } }
fn skill_color(k) { switch k { "f" => "#ffb02e", "d" => "#38c0f0", _ => "#5fce6a" } }

// Screens with goos in rows: the scene is as wide as the view, so a solid goo can stand anywhere on it
fn flat_stage(top, low) { camera_flat(0, 0, 10, 0, 0, 0, 1); sky(top, low); }
// (No clouds behind small words)
fn plain_back(color) { solid_block(#{ x: 0, y: 0, z: -3, w: 9, h: 9, d: 0.1, color: color }); }
fn goo_at(id, x, foot, size, mood) {
    let c = content("goos")[id];
    solid_goo(#{ name: "at " + id, x: x - 0.5, y: 0.8 - foot, z: 0, w: c.w * size, h: c.h * size, color: c.color, mood: mood, wears: c.wears });
}
fn mood_of(g) { if g.fresh < 0.62 { "sleepy" } else { ["sad", "worried", "happy", "happy", "joy"][g.mood] } }

/* ---- Drawing: the stadium ---- */

fn look_from() {
    let z = glide("eye", 7.0 + (this.ball.z - 7.0) * 0.32);
    camera(4.5, 10.6, z + 11.6, 4.5, 0.0, z + 0.2, 37);
}

fn draw_ground() {
    let l = this.the_division();
    sky(l.sky, l.sky2);
    let name = "ground " + this.division;
    if model(name) {
        if this.division == 0 || this.division == 4 { solid_block(#{ x: 4.5, y: -0.75, z: 6, w: 110, h: 0.9, d: 110, color: l.grass, look: "grass" }); }
        else { solid_block(#{ x: 4.5, y: -1.0, z: 6, w: 130, h: 0.9, d: 130, color: l.grass, look: "water", flow: 0.3 }); }
        solid_block(#{ x: 4.5, y: -0.3, z: 7, w: 18, h: 0.4, d: 22, round: 0.3, color: mix(l.stand, "#ffffff", 0.35), look: "plain" });
        solid_block(#{ x: 4.5, y: -0.08, z: 7, w: 9.7, h: 0.22, d: 14.7, round: 0.08, color: l.line });
        for k in 0..7 { solid_block(#{ x: 4.5, y: -0.05, z: 1.0 + k * 2.0, w: 9.3, h: 0.2, d: 2.0, color: if k % 2 == 0 { mix(l.turf, "#ffffff", 0.1) } else { l.turf2 } }); }
        solid_can(#{ x: 4.5, y: 0.045, z: 7, w: 3.1, h: 0.02, color: l.line }); solid_can(#{ x: 4.5, y: 0.05, z: 7, w: 2.86, h: 0.022, color: l.turf2 });
        solid_block(#{ x: 4.5, y: 0.05, z: 7, w: 9.2, h: 0.02, d: 0.12, color: l.line });
        solid_can(#{ x: 4.5, y: 0.054, z: 7, w: 0.5, h: 0.026, color: l.line });
        for z in [0.7, 13.3] { solid_can(#{ x: 4.5, y: 0.042, z: z, w: 3.4, h: 0.014, color: l.line }); solid_can(#{ x: 4.5, y: 0.046, z: z, w: 3.16, h: 0.016, color: l.turf }); }
        // Boards around it, and steps for the crowd
        for s in [-1, 1] {
            for k in 0..7 { solid_block(#{ x: 4.5 + s * 5.05, y: 0.22, z: 1.0 + k * 2.0, w: 0.2, h: 0.56, d: 1.94, round: 0.07, color: if k % 2 == 0 { l.stand } else { l.stand2 } }); }
            for r in 0..l.rows { solid_block(#{ x: 4.5 + s * (5.9 + r * 0.85), y: 0.05 + r * 0.24, z: 6.6, w: 0.84, h: 0.5 + r * 0.48, d: 15.4, round: 0.08, color: if r % 2 == 0 { l.stand2 } else { l.stand } }); }
        }
        for k in 0..5 { solid_block(#{ x: 0.9 + k * 1.8, y: 0.22, z: -0.55, w: 1.74, h: 0.56, d: 0.2, round: 0.07, color: if k % 2 == 0 { l.stand2 } else { l.stand } }); }
        for r in 0..l.rows + 1 { solid_block(#{ x: 4.5, y: 0.05 + r * 0.24, z: -1.4 - r * 0.85, w: 10.6, h: 0.5 + r * 0.48, d: 0.84, round: 0.08, color: if r % 2 == 0 { l.stand2 } else { l.stand } }); }
        // Lamps on tall posts
        for p in [[-1.4, -1.9], [10.4, -1.9]] {
            solid_can(#{ x: p[0], y: 2.4, z: p[1], w: 0.26, h: 5.0, top: 0.6, color: "steel" });
            solid_block(#{ x: p[0], y: 5.0, z: p[1], w: 1.7, h: 0.9, d: 0.24, tilt: 14, round: 0.12, color: "steel" });
            for k in 0..3 { solid_ball(#{ x: p[0] - 0.5 + k * 0.5, y: 4.98, z: p[1] + 0.16, size: 0.4, color: "#fff6c8", look: "glow" }); }
        }
        if this.division == 0 { for k in 0..12 { let side = if k % 2 == 0 { -1 } else { 1 }; solid_tree(#{ x: 4.5 + side * (10.4 + luck(k) * 2.5), y: -0.3, z: -6.0 + k * 1.5, w: 2.4, h: 3.4, color: if k % 3 == 0 { "#7cc44a" } else { "#4fae4a" }, trunk: "#84604f", seed: k + 1 }); } for k in 0..6 { solid_tree(#{ x: -2.0 + k * 2.7, y: -0.3, z: -6.5 - luck(k + 30) * 2.0, w: 2.6, h: 3.6, color: if k % 2 == 0 { "#5fbf4a" } else { "#46a552" }, trunk: "#84604f", seed: k + 21 }); } }
        else { for k in 0..14 { let side = if k % 2 == 0 { -1 } else { 1 }; let x = 4.5 + side * (12.0 + luck(k) * 5.0); let z = -9.0 + k * 1.7; solid_can(#{ x: x, y: -0.5, z: z, w: 1.6 + luck(k + 9), h: 0.12, color: mix(l.turf, "#ffffff", 0.15) }); solid_ball(#{ x: x + 0.2, y: -0.25, z: z, size: 0.5, color: l.stand2, look: "jelly" }); } }
        end_model();
    }
    solid_model(name, #{ x: 0, y: 0, z: 0 });
}

fn draw_hoop(z, color, side) {
    let name = "hoop " + color;
    if model(name) {
        solid_can(#{ x: 0, y: 0.1, z: 0, w: 0.8, h: 0.2, round: 0.06, color: mix(color, "#000000", 0.25) });
        solid_can(#{ x: 0, y: 0.72, z: 0, w: 0.2, h: 1.3, color: "light" });
        for k in 0..18 { let a = k * 0.349066; solid_can(#{ x: sin(a) * 0.76, y: 2.05 + cos(a) * 0.76, z: 0, w: 0.2, h: 0.3, roll: 90.0 - a * 57.29578, round: 0.05, color: if k % 3 == 0 { "#ffffff" } else { color } }); }
        end_model();
    }
    solid_model(name, #{ x: 4.5, y: 0.03, z: z });
    if this.wall[side] > this.at {
        let g = min((this.wall[side] - this.at) * 3.0, 1.0) * grow("wall " + side + " " + this.kicks);
        solid_goo(#{ name: "wall " + side, x: 4.5, y: 0.0, z: z + ahead(side) * 0.45, w: 3.7 * g + 0.01, h: 3.1 * g + 0.01, color: color, mood: "angry", eyes: if side == 0 { "round" } else { this.foe.eyes }, clear: 0.9 });
    }
}

// The crowd, which grows with the team's cheers, five goos at a time, and many of them in its colors
fn draw_crowd() {
    let l = this.the_division(); let my = this.my_color(); let trim = this.my_trim();
    let over = this.play == "over"; let glad = if this.play == "cheer" && this.scorer < 5 || over && this.score[0] > this.score[1] { 1.0 } else if over { 0.3 } else { 0.08 };
    let map = #{ size: 0.76, colors: [my, trim, "#ffd45a", my, "#ff8fb0", trim, "#7fc8ff"], glad: glad, sad: this.play == "cheer" && this.scorer >= 5 };
    let most = limit(7 + this.cheers / 3, 7, 30); let n = 0; let sides = []; let back = [];
    for r in 0..min(l.rows, 3) {
        for k in 0..3 { for s in [-1, 1] { if n < most { n += 1; for i in 0..5 { sides.push([4.5 + s * (5.9 + r * 0.85), 0.3 + r * 0.48, 1.8 + k * 4.9 + (i - 2) * 0.95, s * -62.0]); } } } }
        for k in 0..2 { if n < most { n += 1; for i in 0..5 { back.push([2.0 + k * 5.0 + (i - 2) * 0.95, 0.3 + r * 0.48, -1.4 - r * 0.85, 0.0]); } } }
    }
    // (Two crowds, as one holds no more than 120)
    map.key = 1; draw_fans(sides, map);
    if !back.is_empty() { map.key = 2; draw_fans(back, map); }
}

fn mood_in(i, p) {
    if this.play == "cheer" { return if (this.scorer < 5) == (i < 5) { "joy" } else { "sad" }; }
    if this.play == "over" { let d = this.score[0] - this.score[1]; return if d == 0 { "happy" } else if (d > 0) == (i < 5) { "joy" } else { "sad" }; }
    if p.out { "dizzy" } else if this.at - p.leap < 0.45 { "surprised" } else if p.e < 0.38 { "sleepy" } else if this.ball.at == i { "happy" } else if p.q == "late" && this.left > 60.0 { "sleepy" } else { "happy" }
}

fn draw_men() {
    let own = this.my_color();
    let trim = this.my_trim();
    let marks = content("marks")[this.marks];
    let c1 = this.foe.c1;
    for i in 0..10 {
        let p = this.men[i];
        let x = p.x;
        let z = p.z;
        let hop = if this.at - p.leap < 0.45 { sin((this.at - p.leap) / 0.45 * 3.14159) * if p.role == 0 { 1.0 } else { 0.7 } } else if this.play == "cheer" && (this.scorer < 5) == (i < 5) { abs(sin(this.time * 9.0 + i)) * 0.5 } else { 0.0 };
        // (Turned a little toward the player, so there's always a face to see)
        let turn = glide("turn " + i, limit(((p.turn + 540.0) % 360.0) - 180.0, -105.0, 105.0));
        let big = this.big != () && this.big.side == p.side;
        let grown = glide("grown " + i, if big { if this.big.who == i { 2.1 } else { 0.62 } } else { 1.0 });
        if i < 5 {
            let c = content("goos")[p.who];
            solid_can(#{ x: x, y: 0.07, z: z, w: 0.95 * min(grown, 1.6), h: 0.02, color: if this.ball.at == i { "#ffffffd0" } else { fade(own, 0.55) } });
            solid_goo(#{ name: "man " + p.who, x: x, y: 0.05 + hop, z: z, w: c.w * grown * 1.18, h: c.h * grown * 1.18, turn: turn, tilt: -14, color: own, marks: marks, mark: trim, mood: this.mood_in(i, p), wears: c.wears });
        } else {
            solid_goo(#{ name: "man " + i, x: x, y: 0.05 + hop, z: z, w: 0.92 * grown, h: 0.94 * grown, turn: turn, tilt: -14, color: c1, marks: this.foe.marks, mark: this.foe.c2, eyes: this.foe.eyes, mood: this.mood_in(i, p), wears: this.foe.wears });
        }
    }
    // The ball, with a trail of drops behind a fling
    let b = this.ball;
    if b.at >= 0 { let p = this.men[b.at]; let g = if this.big != () && this.big.who == b.at { 1.0 } else { 0.0 }; let a = glide("held", p.turn) / 57.29578; b.x = p.x + sin(a) * (0.4 + g * 0.6); b.z = p.z + cos(a) * (0.4 + g * 0.6) + 0.1; b.y = 0.55 + g * 0.5 + abs(sin(this.time * 7.0)) * 0.08; }
    solid_ball(#{ x: b.x, y: b.y + 0.05, z: b.z, size: 0.46, color: "ball", look: "glow" });
    if b.fly != () { let y = b.fly; for k in 1..6 { let t = y.t - k * 0.05; if t < 0.0 { break; } let hump = 4.0 * t * (1.0 - t); solid_ball(#{ x: y.x + (y.tx - y.x) * t + y.bend * hump, y: y.y + (y.ty - y.y) * t + y.arc * hump, z: y.z + (y.tz - y.z) * t, size: 0.34 - k * 0.045, color: fade("ball", 0.75), look: "jelly" }); } }
    for f in this.fx {
        if f.kind == "arm" && f.t < 0.35 { let p = this.men[f.who]; let color = if f.who < 5 { own } else { c1 }; for k in 1..6 { let t = k / 6.0; solid_ball(#{ x: p.x + (f.bx - p.x) * t, y: 0.6 + (f.by - 0.6) * t, z: p.z + (f.bz - p.z) * t, size: 0.34 - k * 0.025, color: color, look: "jelly" }); } }
        if f.kind == "half" { let s = 0.5 * (1.0 - f.t / 1.3); solid_goo(#{ name: "half", x: f.x, y: 0.05, z: f.z, size: 0.2 + s, color: if f.who < 5 { own } else { c1 }, mood: "surprised" }); }
    }
    // You, beside the pitch
    let glad = this.play == "cheer" && this.scorer < 5;
    solid_goo(#{ name: "coach", x: 9.05, y: 0.05 + if glad { abs(sin(this.time * 10.0)) * 0.6 } else { 0.0 }, z: glide("coach", limit(this.ball.z, 3.0, 11.0)), size: 0.8, turn: -50, color: "hero", mood: if glad { "joy" } else if this.play == "cheer" { "worried" } else { "happy" }, wears: ["headphones"] });
}

fn draw_match() {
    this.look_from();
    this.draw_ground();
    this.draw_crowd();
    let c1 = this.foe.c1;
    this.draw_hoop(13.3, this.my_color(), 0);
    this.draw_hoop(0.7, c1, 1);
    this.draw_men();
    for f in this.fx {
        if f.kind == "say" { let at = on_screen(f.x, 1.3 + f.t * 0.8, f.z); let see = limit((1.3 - f.t) * 3.0, 0.0, 1.0); let w = f.words.len() * 0.028 + 0.05; let x = limit(at.x, 0.17, 0.83); rect(x - w / 2.0, at.y - 0.036, w, 0.07, 0.035, fade("#1d1440", 0.8 * see)); text(f.words, x, at.y, 0.05, fade(f.color, see)); }
        if f.kind == "goal" && f.t < 0.05 { let at = on_screen(4.5, 2.0, f.z); burst(at.x, limit(at.y, 0.2, 1.2), if f.side == 0 { "gold" } else { c1 }, 26); }
    }
    if this.play == "on" && this.ball.at >= 0 && this.ball.at < 5 { let p = this.men[this.ball.at]; let at = on_screen(p.x, 1.45, p.z); if at != () { let name = content("goos")[p.who].name; rect(at.x - 0.075, at.y - 0.05, 0.15, 0.05, 0.025, "shade"); text(name, at.x, at.y - 0.024, fits(name, 0.13, 0.034), "light"); } }
    this.draw_top();
    if this.play == "cheer" { let w = if this.scorer < 5 { "Goal!" } else { "They score" }; let g = grow("goal " + this.kicks); let ours = this.scorer < 5; rect(0.5 - 0.4 * g, 0.42, 0.8 * g, if ours { 0.27 } else { 0.19 }, 0.07, fade(if ours { this.my_color() } else { this.foe.c1 }, 0.95)); rect(0.5 - 0.385 * g, 0.435, 0.77 * g, if ours { 0.24 } else { 0.16 }, 0.058, "#1d1440e0"); text(w, 0.5, 0.52, (if this.scorer < 5 { 0.17 } else { 0.1 }) * g, "light"); if this.scorer < 5 { let n = this.men[this.scorer]; text(content("goos")[n.who].name, 0.5, 0.64, 0.062 * g, "gold"); if this.wait > 2.3 { fireworks(["gold", this.my_color()], 0.35); } } }
    if this.play == "over" { let g = grow("time " + this.played); rect(0.5 - 0.31 * g, 0.42, 0.62 * g, 0.2, 0.07, "#1d1440e0"); text("Time!", 0.5, 0.52, 0.15 * grow("time " + this.played), "light"); }
    for f in this.fx { if f.kind == "move" { let k = min(f.t * 5.0, 1.0); rect(0.1, 0.29, 0.8 * k, 0.12, 0.06, if f.side == 0 { this.my_color() } else { c1 }); if k >= 1.0 { text(f.words, 0.5, 0.352, 0.075, if f.side == 0 && this.kit == 7 { "ink" } else { "light" }); } } }
    this.draw_note(1.27);
    if this.play == "wait" { this.draw_before(); }
    else if this.play == "swap" { this.draw_swap(); }
    else { this.draw_bar(); }
}

// Who's playing, the score, the time, and what each side is shouting
fn draw_top() {
    rect(0.03, 0.025, 0.94, 0.125, 0.06, "shade");
    this.my_badge(0.05, 0.043, 0.085);
    club_badge(this.foe, 0.865, 0.043, 0.085);
    let hit = changed("score " + this.score[0], this.score[0]);
    text(this.score[0] + " - " + this.score[1], 0.5, 0.074, 0.085, "light");
    let left = max(this.left, 0.0);
    text(if this.gold { "Next goal wins" } else { minutes(left.ceiling()) }, 0.5, 0.127, 0.037, if left < 15.0 { "gold" } else { "light" });
    for s in 0..2 {
        let x = if s == 0 { 0.03 } else { 0.55 };
        rect(x, 0.158, 0.42, 0.066, 0.033, this.shouts[s]);
        shout_sign(this.shouts[s], x + 0.02, 0.169, 0.044, "light");
        text((if s == 0 { if demo() { "Us: " } else { "You: " } } else { "Them: " }) + shout_name(this.shouts[s]), x + 0.24, 0.193, 0.031, "light");
    }
    for s in 0..2 { bar(this.charge[s], if s == 0 { 0.15 } else { 0.66 }, 0.095, 0.19, 0.022, "gold"); }
    if this.has_room("tower") && this.plan != this.shouts[1] && this.play == "on" { rect(0.55, 0.23, 0.28, 0.052, 0.026, "shade"); text("Next: " + shout_name(this.plan), 0.69, 0.257, 0.029, "light"); }
}

fn draw_bar() {
    if this.play == "over" { return; }
    for k in 0..3 {
        let b = shout_button(k);
        let on = this.shouts[0] == b.id;
        rect(b.x, b.y, b.w, b.h, 0.045, if on { b.id } else if this.breath > 0.0 { "off" } else { "shade" });
        if on { frame(b.x, b.y, b.w, b.h, 0.045, 0.01, "light"); }
        shout_sign(b.id, b.x + 0.055, b.y + 0.016, 0.08, "light");
        // ("Pass Around" on two lines, so it's as large as the others)
        text_box(shout_name(b.id), b.x + 0.01, b.y + 0.098, b.w - 0.02, 0.078, 0.037, "light");
    }
    if !this.swapped && this.have.len() > 5 {
        let b = swap_button();
        rect(b.x, b.y, b.w, b.h, 0.045, "shade");
        sign("arrow", b.x + 0.025, b.y + 0.015, 0.06, 0.05, "mint"); sign("arrow", b.x + 0.06, b.y + 0.052, 0.06, 0.05, "#ff9aa8", 180);
        text("Swap", b.x + b.w / 2.0, b.y + 0.125, 0.036, "light");
    }
    let b = move_button();
    let ready = this.charge[0] >= 1.0;
    let m = this.moves[0];
    let s = if ready { 0.008 * wave(5.0, 0.0) } else { 0.0 };
    if ready { glow(b.x - 0.04, b.y - 0.04, b.w + 0.08, b.h + 0.08, 0.05, fade("gold", 0.8)); }
    oval(b.x - s, b.y - s, 0.195 + s * 2.0, 0.195 + s * 2.0, if ready { "gold" } else { "shade" });
    if !ready { bar(this.charge[0], b.x + 0.025, b.y + 0.122, 0.145, 0.024, "gold"); }
    sign(move_sign(m), b.x + 0.06, b.y + 0.035, 0.075, 0.075, if ready { "push" } else { "off" });
    if ready { let w = move_name(m); text(w, b.x + 0.0975, b.y + 0.138, fits(w, 0.165, 0.033), "ink"); }
    let f = fast_button();
    rect(f.x, f.y + 0.045, f.w, f.h - 0.02, 0.03, if this.fast { "good" } else { "shade" });
    for k in 0..2 { triangle_right(f.x + 0.032 + k * 0.034, f.y + 0.062, 0.031, "light"); }
}
fn triangle_right(x, y, s, color) { tube([[x, y], [x + s * 0.7, y + s * 0.5], [x, y + s]], s * 0.32, color, color, 0.0); }

// Before it begins: who they are, and which shout to start with
fn draw_before() {
    let c = this.foe;
    rect(0.05, 0.25, 0.9, 0.29, 0.05, "shade");
    club_badge(c, 0.08, 0.285, 0.15);
    text(c.name, 0.6, 0.305, fits(c.name, 0.6, 0.06), "light");
    text_box(c.line, 0.27, 0.335, 0.65, 0.1, 0.037, "light");
    text("They like to " + shout_name(c.style), 0.6, 0.462, 0.04, "gold");
    text("Coach: " + c.coach, 0.6, 0.508, 0.034, fade("light", 0.8));
    rect(0.03, 0.985, 0.94, 0.57, 0.05, "shade");
    text("Shout something to start", 0.5, 1.035, 0.05, "light");
    text("Each is good against one of the others", 0.5, 1.085, 0.036, fade("light", 0.8));
    let order = ["push", "pass", "hold"];
    for i in 0..3 {
        let what = ["push", "hold", "pass"][i];
        let b = start_shout(i);
        rect(b.x, b.y, b.w, b.h, 0.045, what);
        shout_sign(what, b.x + 0.09, b.y + 0.025, 0.11, "light");
        text(shout_name(what), b.x + b.w / 2.0, b.y + 0.17, 0.04, "light");
        let beats = switch what { "push" => "pass", "hold" => "push", _ => "hold" };
        text("Beats", b.x + b.w / 2.0, b.y + 0.225, 0.032, fade("light", 0.85));
        rect(b.x + 0.02, b.y + 0.25, b.w - 0.04, 0.085, 0.03, "#00000040");
        shout_sign(beats, b.x + 0.035, b.y + 0.268, 0.048, "light");
        text(shout_name(beats), b.x + 0.18, b.y + 0.293, fits(shout_name(beats), 0.17, 0.034), "light");
    }
}

fn draw_swap() {
    rect(0.0, 0.25, 1.0, 1.35, 0.05, "deep");
    text(if this.out < 0 { "Who needs a rest?" } else { "Who comes on for " + content("goos")[this.men[this.out].who].name + "?" }, 0.5, 0.305, 0.052, "light");
    for i in 0..5 {
        let p = this.men[i];
        let s = #{ x: 0.03 + i * 0.19, y: 0.36, w: 0.18, h: 0.4 };
        rect(s.x, s.y, s.w, s.h, 0.035, if this.out == i { "push" } else { "#ffffff24" });
        goo(#{ name: "off " + p.who, x: s.x + 0.025, y: s.y + 0.05, size: 0.13, color: content("goos")[p.who].color, mood: if p.e < 0.4 { "sleepy" } else { "happy" } });
        let n = content("goos")[p.who].name;
        text(n, s.x + 0.09, s.y + 0.225, fits(n, 0.16, 0.036), "light");
        bar(p.e, s.x + 0.02, s.y + 0.26, 0.14, 0.03, if p.e < 0.4 { "bad" } else { "good" });
        text((p.e * 100.0).round().to_int() + "%", s.x + 0.09, s.y + 0.335, 0.05, "light");
        if this.ball.at == i { plain_oval(s.x + 0.135, s.y + 0.015, 0.03, 0.03, "ball"); }
    }
    text(if this.out < 0 { "On the bench" } else { "Tap one to bring on" }, 0.5, 0.825, 0.042, "light");
    let n = 0;
    for id in this.have {
        if this.on_pitch.contains(id) { continue; }
        let s = bench_spot(n); n += 1;
        let c = content("goos")[id];
        let g = this.goos[id];
        rect(s.x, s.y, s.w, s.h, 0.035, if this.out >= 0 { "good" } else { "#ffffff24" });
        goo(#{ name: "bench " + id, x: s.x + 0.012, y: s.y + 0.02, size: 0.1, color: c.color, mood: mood_of(g) });
        text(c.name, s.x + 0.165, s.y + 0.045, fits(c.name, 0.108, 0.036), "light");
        text(c.quirk, s.x + 0.165, s.y + 0.09, fits(c.quirk, 0.108, 0.034), "gold");
        bar(g.fresh, s.x + 0.02, s.y + 0.135, s.w - 0.04, 0.026, if g.fresh < 0.6 { "bad" } else { "mint" });
        this.draw_skills(g, s.x + 0.012, s.y + 0.18, 0.068);
    }
    draw_button(#{ x: 0.3, y: 1.44, w: 0.4, h: 0.125 }, "Never mind", "button", true);
}
fn draw_skills(g, x, y, step) { let k = 0; for w in ["f", "d", "g"] { sign(skill_sign(w), x + k * step, y, 0.036, 0.036, skill_color(w)); text("" + g[w], x + k * step + 0.036 + (step - 0.036) / 2.0, y + 0.02, 0.036, "light"); k += 1; } }

/* ---- Drawing: the clubhouse ---- */

fn draw_club() {
    camera(0, 6.6, 13.5, 0, 1.0, 0.1, 40);
    let l = this.the_division();
    sky(l.sky, l.sky2);
        let own = this.my_color();
    let trim = this.my_trim();
    if model("yard " + this.division + " " + this.built.len() + " " + this.kit + " " + this.trim) {
        solid_block(#{ x: 0, y: -0.5, z: 0, w: 120, h: 1.0, d: 120, color: if this.division == 0 { l.grass } else { mix(l.grass, "#4fae5a", 0.35) }, look: "grass" });
        solid_can(#{ x: 0, y: 0.0, z: 2.4, w: 7.4, h: 0.12, round: 0.05, color: mix(l.stand2, "#ffffff", 0.45) });
        solid_can(#{ x: 0, y: 0.03, z: 2.4, w: 6.7, h: 0.12, round: 0.05, color: l.turf });
        // The clubhouse: a round house of goo, with a floor more for each two rooms
        let floors = min(1 + this.built.len() / 2, 3);
        for f in 0..floors {
            let w = 3.7 - f * 0.55;
            let y = f * 1.25;
            solid_can(#{ x: 0, y: y + 0.62, z: -2.6, w: w, h: 1.25, round: 0.2, color: if f % 2 == 0 { "#fff6ff" } else { mix(trim, "#ffffff", 0.55) } });
            solid_can(#{ x: 0, y: y + 1.24, z: -2.6, w: w + 0.3, h: 0.2, round: 0.08, color: own });
            for k in -1..2 { if f == 0 && k == 0 { continue; } let a = k * 0.62; solid_can(#{ x: sin(a) * w * 0.5, y: y + 0.68, z: -2.6 + cos(a) * w * 0.5, w: 0.6 - f * 0.07, h: 0.1, tilt: 90, turn: a * 57.3, color: "#ffe9a0", look: "glow" }); }
        }
        let top = floors * 1.25;
        solid_ball(#{ x: 0, y: top + 0.02, z: -2.6, w: 3.6 - floors * 0.5, h: 1.9, d: 3.6 - floors * 0.5, color: own, look: "jelly" });
        solid_can(#{ x: 0, y: top + 1.6, z: -2.6, w: 0.09, h: 1.6, color: "steel" });
        solid_block(#{ x: 0, y: 0.5, z: -0.73, w: 0.86, h: 1.0, d: 0.14, round: 0.3, color: mix(own, "#000000", 0.35) });
        for s in [-1, 1] { solid_can(#{ x: s * 0.72, y: 0.5, z: -0.62, w: 0.12, h: 1.0, color: trim }); solid_ball(#{ x: s * 0.72, y: 1.08, z: -0.62, size: 0.26, color: "#fff1b0", look: "glow" }); }
        for k in 0..12 { let side = if k % 2 == 0 { -1 } else { 1 }; solid_tree(#{ x: side * (6.6 + luck(k) * 3.6), y: 0, z: -7.5 + k * 0.7, w: 2.0, h: 3.0, color: if k % 3 == 0 { "#7cc44a" } else { "#4fae4a" }, trunk: "#84604f", seed: k + 1 }); }
        for k in 0..6 { solid_tree(#{ x: -5.0 + k * 2.0, y: 0, z: -7.6 - luck(k + 50), w: 2.2, h: 3.2, color: if k % 2 == 0 { "#5fbf4a" } else { "#46a552" }, trunk: "#84604f", seed: k + 41 }); }
        for i in 0..6 { this.draw_room(content("rooms")[i], [[-3.9, -0.6], [3.9, -0.6], [-3.6, 2.0], [3.6, 2.0], [-3.1, -3.6], [3.1, -3.6]][i]); }
        for i in 0..min(this.cups.len(), 6) { let x = -1.25 + i * 0.5; let gold = if this.cups[i] == "gold" { "#ffc83d" } else { "#dfe6f2" }; solid_can(#{ x: x, y: 0.12, z: 0.1, w: 0.36, h: 0.24, color: "#5a4a8a" }); solid_can(#{ x: x, y: 0.42, z: 0.1, w: 0.2, h: 0.36, top: 1.9, color: gold }); }
        end_model();
    }
    solid_model("yard " + this.division + " " + this.built.len() + " " + this.kit + " " + this.trim, #{ x: 0, y: 0, z: 0 });
    let top = min(1 + this.built.len() / 2, 3) * 1.25;
    solid_block(#{ x: 0.5, y: top + 2.08, z: -2.6, w: 0.95, h: 0.6, d: 0.05, round: 0.04, turn: wave(2.0, 0.0) * 14.0, color: trim }); solid_star(#{ x: 0.5, y: top + 2.08, z: -2.54, w: 0.4, h: 0.4, d: 0.06, turn: wave(2.0, 0.0) * 14.0, color: own });
    // The team throws the ball about
    let n = this.have.len();
    let beat = (this.time * 0.8).floor().to_int();
    let t = this.time * 0.8 - beat;
    let to = (beat * 5 + 5) % n;
    let from = (beat * 5) % n;
    let all = [];
    for i in 0..n { let a = i * 6.2832 / n + 0.3; let r = if i % 2 == 0 { 2.55 } else { 1.75 }; all.push([sin(a) * r * 1.15, 2.4 + cos(a) * r * 0.85]); }
    for i in 0..n {
        let id = this.have[i];
        let c = content("goos")[id];
        let g = this.goos[id];
        let hop = if i == to && t > 0.75 { sin((t - 0.75) * 12.56) * 0.5 } else { 0.0 };
        let look = if i == to { all[from] } else { all[to] };
        solid_goo(#{ name: "yard " + id, x: all[i][0], y: 0.1 + hop, z: all[i][1], w: c.w, h: c.h, turn: glide("yard turn " + id, limit(atan(look[0] - all[i][0], look[1] - all[i][1]) * 57.3, -70.0, 70.0)), color: c.color, mood: mood_of(g), wears: c.wears });
    }
    let a = all[from]; let b = all[to];
    if n > 1 { solid_ball(#{ x: a[0] + (b[0] - a[0]) * t, y: 0.9 + sin(t * 3.14159) * 1.1, z: a[1] + (b[1] - a[1]) * t, size: 0.36, color: "ball", look: "glow" }); }
    solid_goo(#{ name: "coach home", x: -1.7, y: 0.03, z: 0.2, size: 0.85, turn: 25, color: "hero", mood: "happy", wears: ["headphones"] });
}

// A room's own little place in the yard, or a patch where it could go
fn draw_room(r, at) {
    let x = at[0];
    let z = at[1];
    if !this.built.contains(r.id) {
        solid_can(#{ x: x, y: 0.02, z: z, w: 1.5, h: 0.08, round: 0.03, color: "#cfc8e8" });
        solid_can(#{ x: x, y: 0.35, z: z, w: 0.07, h: 0.6, color: "steel" }); solid_ball(#{ x: x, y: 0.7, z: z, size: 0.22, color: r.color });
        return;
    }
    solid_can(#{ x: x, y: 0.03, z: z, w: 2.0, h: 0.12, round: 0.04, color: mix(r.color, "#ffffff", 0.5) });
    switch r.id {
        "gym" => { solid_block(#{ x: x, y: 1.25, z: z, w: 1.5, h: 0.12, d: 0.12, color: "steel" }); for s in [-1, 1] { solid_can(#{ x: x + s * 0.7, y: 0.65, z: z, w: 0.12, h: 1.25, color: r.color }); } for k in 0..3 { solid_ball(#{ x: x - 0.35 + k * 0.35, y: 0.75 + k % 2 * 0.15, z: z, size: 0.32, color: ["#ffd23d", "#ff6f9f", "#5fce6a"][k] }); solid_can(#{ x: x - 0.35 + k * 0.35, y: 1.08, z: z, w: 0.03, h: 0.35, color: "light" }); } }
        "nap" => { for s in [-1, 1] { solid_can(#{ x: x + s * 0.8, y: 0.55, z: z, w: 0.12, h: 1.1, color: "steel" }); } solid_ball(#{ x: x, y: 0.5, z: z, w: 1.6, h: 0.42, d: 0.7, color: r.color }); solid_ball(#{ x: x - 0.45, y: 0.72, z: z, w: 0.5, h: 0.26, d: 0.45, color: "light" }); solid_ball(#{ x: x, y: 1.75, z: z - 0.2, w: 1.7, h: 0.7, d: 1.1, color: "#6f78d0", look: "jelly" }); }
        "snack" => { solid_block(#{ x: x, y: 0.4, z: z + 0.2, w: 1.5, h: 0.7, d: 0.5, round: 0.12, color: r.color }); for s in [-1, 1] { solid_can(#{ x: x + s * 0.7, y: 0.85, z: z, w: 0.09, h: 1.6, color: "light" }); } for k in 0..5 { solid_block(#{ x: x - 0.68 + k * 0.34, y: 1.65, z: z + 0.1, w: 0.34, h: 0.12, d: 1.1, tilt: 16, round: 0.04, color: if k % 2 == 0 { "light" } else { r.color } }); } for k in 0..3 { solid_can(#{ x: x - 0.4 + k * 0.4, y: 0.85, z: z + 0.25, w: 0.18, h: 0.22, top: 1.4, color: ["#ffd23d", "#8f5ac8", "#5fce6a"][k] }); } }
        "drums" => { for k in 0..3 { let s = 0.8 - k * 0.14; solid_can(#{ x: x - 0.55 + k * 0.58, y: 0.1 + s * 0.45, z: z + (k % 2) * 0.35, w: s, h: s * 0.9, round: 0.04, color: ["#ff5f5a", "#ffc83d", "#38b0e8"][k] }); solid_can(#{ x: x - 0.55 + k * 0.58, y: 0.12 + s * 0.9, z: z + (k % 2) * 0.35, w: s + 0.05, h: 0.07, color: "light" }); } }
        "bench" => { solid_block(#{ x: x, y: 0.42, z: z, w: 1.6, h: 0.16, d: 0.55, round: 0.07, color: r.color }); solid_block(#{ x: x, y: 0.8, z: z - 0.26, w: 1.6, h: 0.42, d: 0.12, round: 0.07, color: r.color }); for s in [-1, 1] { solid_can(#{ x: x + s * 0.62, y: 0.2, z: z, w: 0.14, h: 0.36, color: "light" }); solid_ball(#{ x: x + s * 0.9, y: 0.25, z: z + 0.45, size: 0.34, color: if s < 0 { "#ff6f9f" } else { "#ffd23d" } }); } }
        _ => { solid_can(#{ x: x, y: 1.2, z: z, w: 0.7, h: 2.3, top: 0.7, color: mix(r.color, "#ffffff", 0.4) }); solid_can(#{ x: x, y: 2.4, z: z, w: 1.2, h: 0.14, color: r.color }); solid_ball(#{ x: x, y: 2.75, z: z, size: 0.62, color: "#fff1b0", look: "glow" }); solid_can(#{ x: x, y: 3.25, z: z, w: 1.1, h: 0.5, top: 0.05, color: r.color }); }
    }
}

fn draw_home() {
    this.draw_club();
    rect(0.03, 0.025, 0.94, 0.16, 0.06, "shade");
    this.my_badge(0.055, 0.045, 0.115);
    let name = this.team_name();
    text(name, 0.56, 0.077, fits(name, 0.7, 0.066), "light");
    text(if this.cup != () { "In the Color Cup" } else if this.round == 0 { "Season " + this.season + " is about to begin" } else { nth(this.my_place()) + " of 8 in the " + this.the_division().name }, 0.56, 0.138, 0.04, "gold");
    badge("heart", "heart", this.cheers + " cheers", 0.03, 0.2, 0.36);
    if this.built.len() < 6 { badge("Next room at " + this.need, 0.57, 0.2, 0.4); }
    if this.talking() { return; }
    let club = content("clubs")[this.next_foe()];
    let b = this.home_buttons();
    rect(b[0].x, b[0].y, b[0].w, b[0].h, 0.055, "good");
    club_badge(club, 0.09, 1.292, 0.11);
    text(this.match_title(), 0.56, 1.308, fits(this.match_title(), 0.66, 0.038), "light");
    text("Play " + club.name, 0.56, 1.37, fits("Play " + club.name, 0.68, 0.062), "light");
    draw_button(b[1], "Table"); draw_button(b[2], "Goos"); draw_button(b[3], "Kit");
}
fn nth(n) { "" + n + switch n { 1 => "st", 2 => "nd", 3 => "rd", _ => "th" } }

/* ---- Drawing: the other screens ---- */

fn draw_team() {
    let team = this.phase == "team";
    flat_stage("#2d2168", "#6a4fc0"); plain_back("#4a35a2");
    if team {
        let c = content("clubs")[this.next_foe()];
        club_badge(c, 0.04, 0.035, 0.11);
        text_left("Against " + c.name, 0.19, 0.06, fits("Against " + c.name, 0.76, 0.055), "light");
        text_left("They like to " + shout_name(c.style) + ". " + shout_name(answer_to(c.style)) + " beats that.", 0.19, 0.115, 0.032, "gold");
    } else { text(if demo() { "The Goos" } else { "Your goos" }, 0.5, 0.075, 0.07, "light"); }
    // The one tapped last, in words
    let id = this.look_at;
    let c = content("goos")[id];
    rect(0.03, 0.165, 0.94, 0.205, 0.045, "#ffffff22");
    goo_at(id, 0.13, 0.345, 0.155, mood_of(this.goos[id]));
    text_left(c.name + ", " + c.quirk, 0.25, 0.202, 0.045, "light");
    text_left(c.about, 0.25, 0.25, fits(c.about, 0.7, 0.036), "light");
    let pal = ""; let most = 0.99;
    for w in this.have { if w != id { let f = this.friends[pair(id, w)] ?? 0.0; if f > most { most = f; pal = w; } } }
    let moods = ["Sad", "A bit down", "Happy", "Very happy", "Full of joy"][this.goos[id].mood];
    text_left(moods + ", " + (this.goos[id].fresh * 100.0).round().to_int() + "% rested", 0.25, 0.294, 0.034, "mint");
    if pal == "" { text_left("No close friend yet", 0.25, 0.336, 0.034, fade("light", 0.75)); }
    else { sign("heart", 0.25, 0.317, 0.036, 0.036, "heart"); text_left("Best friend: " + content("goos")[pal].name + ", " + most.floor().to_int() + " of 5 hearts", 0.295, 0.336, 0.034, "light"); }
    for i in 0..this.have.len() {
        let id = this.have[i];
        let s = team_card(i);
        let g = this.goos[id];
        let c = content("goos")[id];
        let on = team && this.five.contains(id);
        rect(s.x, s.y, s.w, s.h, 0.035, if on { "#46c27a34" } else { "#ffffff1e" });
        if on { frame(s.x, s.y, s.w, s.h, 0.035, 0.009, "mint"); sign("check", s.x + s.w - 0.056, s.y + 0.012, 0.045, 0.045, "mint"); }
        goo_at(id, s.x + 0.075, s.y + 0.148, 0.105, mood_of(g));
        text_left(c.name, s.x + 0.138, s.y + 0.075, fits(c.name, 0.128, 0.036), "light");
        text_left(c.quirk, s.x + 0.138, s.y + 0.115, fits(c.quirk, 0.135, 0.03), "gold");
        bar(g.fresh, s.x + 0.138, s.y + 0.135, 0.15, 0.02, if g.fresh < 0.62 { "bad" } else { "mint" });
        this.draw_skills(g, s.x + 0.018, s.y + 0.166, 0.093);
    }
    if team {
        let m = this.moves_open();
        for i in 0..3 {
            let s = third(i, 1.3, 0.14);
            if i >= m.len() { rect(s.x, s.y, s.w, s.h, 0.035, "#ffffff14"); text("After match " + [0, 2, 6][i], s.x + s.w / 2.0, s.y + 0.072, 0.033, fade("light", 0.7)); continue; }
            let on = this.move == m[i];
            rect(s.x, s.y, s.w, s.h, 0.035, if on { "gold" } else { "shade" });
            sign(move_sign(m[i]), s.x + 0.015, s.y + 0.04, 0.055, 0.055, if on { "push" } else { "gold" });
            text(move_name(m[i]), s.x + 0.185, s.y + 0.04, fits(move_name(m[i]), 0.2, 0.034), if on { "ink" } else { "light" });
            text_box(switch m[i] { "big" => "Roll over them all", "wall" => "Shut your hoop", _ => "One sure long fling" }, s.x + 0.08, s.y + 0.055, 0.215, 0.08, 0.027, if on { "ink" } else { "light" });
        }
        draw_button(#{ x: 0.52, y: 1.455, w: 0.45, h: 0.125 }, "To the pitch", "good", this.five.len() == 5);
        draw_button(#{ x: 0.25, y: 1.455, w: 0.26, h: 0.125 }, "Pick for me", "button", true);
    } else {
        for k in 0..3 { let w = ["f", "d", "g"][k]; sign(skill_sign(w), 0.1 + k * 0.29, 1.34, 0.05, 0.05, skill_color(w)); text_left(["Fling", "Dash", "Grip"][k], 0.16 + k * 0.29, 1.366, 0.042, "light"); }
    }
    draw_button(#{ x: 0.03, y: 1.455, w: 0.21, h: 0.125 }, "Back", "off", true);
    this.draw_note(1.21);
}

fn draw_table() {
    flat_stage("#1f2a6a", "#4a7fd0");
    let cup = this.cup != ();
    text(if cup { "Color Cup" } else { this.the_division().name }, 0.5, 0.075, 0.07, "light");
    if cup {
        for i in 0..3 {
            let c = content("clubs")[this.cup.foes[i]];
            let y = 0.2 + i * 0.32;
            rect(0.05, y, 0.9, 0.28, 0.05, if i == this.cup.round { "#ffffff40" } else { "shade" });
            text_left(["First round", "Semi-final", "Final"][i], 0.3, y + 0.06, 0.045, "gold");
            club_badge(c, 0.09, y + 0.06, 0.16);
            text_left(c.name, 0.3, y + 0.13, fits(c.name, 0.5, 0.055), "light");
            text_left(if i < this.cup.round { if demo() { "Beaten" } else { "You beat them" } } else if i == this.cup.round { "Up next" } else { "Waiting" }, 0.3, y + 0.2, 0.038, "light");
            if i < this.cup.round { sign("check", 0.82, y + 0.09, 0.09, 0.09, "mint"); }
        }
        text("Lost one? Train once, and play it again.", 0.5, 1.22, 0.04, "light");
    } else { this.draw_rows(this.standing(), this.table, this.clubs, 0.14); text(if this.division == 4 { "The top two play for the Color Cup" } else if this.division == 3 { "The top two play for the Color Cup" } else { "The top two go up to the " + content("divisions")[this.division + 1].name }, 0.5, 1.29, 0.038, "gold"); if this.round < 7 { text("Next: " + content("clubs")[this.clubs[this.round]].name, 0.5, 1.36, 0.042, "light"); } }
    draw_button(#{ x: 0.3, y: 1.44, w: 0.4, h: 0.125 }, "Back");
}
fn draw_rows(order, table, clubs, y0) {
    for k in 0..4 { text(["W", "D", "L", "Points"][k], [0.62, 0.7, 0.78, 0.89][k], y0 + 0.022, 0.034, fade("light", 0.8)); }
    for i in 0..8 {
        let n = order[i];
        let t = table[n];
        let y = y0 + 0.05 + i * 0.132;
        rect(0.03, y, 0.94, 0.122, 0.035, if n == 7 { "good" } else if i < 2 { "#ffc83d50" } else { "shade" });
        text("" + (i + 1), 0.075, y + 0.062, 0.046, "light");
        if n == 7 { this.my_badge(0.115, y + 0.018, 0.085); } else { club_badge(content("clubs")[clubs[n]], 0.115, y + 0.018, 0.085); }
        let name = if n == 7 { this.team_name() } else { content("clubs")[clubs[n]].name };
        text_left(name, 0.22, y + 0.062, fits(name, 0.36, 0.044), "light");
        for k in 0..3 { text("" + t[k + 1], [0.62, 0.7, 0.78][k], y + 0.062, 0.042, "light"); }
        text("" + t[0], 0.89, y + 0.062, 0.052, "light");
    }
}

fn draw_kit() {
    flat_stage("#2d2168", "#8a5fd0");
    for k in 0..2 {
        let x = 0.04 + k * 0.47;
        rect(x, 0.07, 0.45, 0.1, 0.045, "shade");
        for d in 0..2 { let bx = x + d * 0.35; rect(bx, 0.07, 0.1, 0.1, 0.045, "button"); if d == 0 { tube([[bx + 0.06, 0.1], [bx + 0.038, 0.12], [bx + 0.06, 0.14]], 0.012, "light", "light", 0.0); } else { tube([[bx + 0.04, 0.1], [bx + 0.062, 0.12], [bx + 0.04, 0.14]], 0.012, "light", "light", 0.0); } }
        let w = if k == 0 { content("firsts")[this.first] } else { content("seconds")[this.second] };
        text(w, x + 0.225, 0.121, fits(w, 0.24, 0.052), "light");
    }
    let marks = content("marks");
    for i in 0..3 {
        let id = this.five[min(i, this.five.len() - 1)];
        let c = content("goos")[id];
        solid_goo(#{ name: "kit " + i, x: [0.0, -0.3, 0.3][i], y: [0.06, 0.13, 0.13][i], z: [0.2, 0, 0][i], w: c.w * [0.35, 0.27, 0.27][i], h: c.h * [0.35, 0.27, 0.27][i], turn: [0, 18, -18][i], color: this.my_color(), marks: marks[this.marks], mark: this.my_trim(), mood: "joy", wears: c.wears });
    }
    this.my_badge(0.415, 0.187, 0.17);
    for r in [[2, "Color"], [3, "Second color"], [4, "Pattern"], [5, "Badge"], [6, "Sign"]] {
        let n = [0, 0, 10, 10, 7, 8, 8][r[0]];
        let now = [0, 0, this.kit, this.trim, this.marks, this.shape, this.sign][r[0]];
        for i in 0..n {
            let s = swatch(r[0], i, n);
            rect(s.x, s.y, s.w, s.h, 0.025, if r[0] < 4 { content("kits")[i] } else if r[0] == 4 { "#ffffff26" } else { "shade" });
            let cx = s.x + s.w / 2.0;
            switch r[0] {
                4 => { if i == 0 { text("Plain", cx, s.y + 0.051, 0.036, "light"); } else { solid_goo(#{ x: cx - 0.5, y: 0.8 - s.y - 0.092, z: 0, size: 0.082, color: this.my_color(), marks: marks[i], mark: this.my_trim(), mood: "none" }); } }
                5 => sign(content("shapes")[i], cx - 0.036, s.y + 0.014, 0.072, 0.072, this.my_color()),
                6 => sign(content("signs")[i], cx - 0.033, s.y + 0.017, 0.066, 0.066, this.my_trim()),
                _ => {}
            }
            if i == now { frame(s.x - 0.004, s.y - 0.004, s.w + 0.008, s.h + 0.008, 0.028, 0.011, "light"); if r[0] < 4 { sign("check", cx - 0.024, s.y + 0.026, 0.048, 0.048, if i == 7 { "ink" } else { "light" }); } }
        }
    }
    draw_button(done_button(), "Done", "good", true);
}

fn draw_after() {
    let r = this.last;
    let club = content("clubs")[r.foe];
    if r.won { flat_stage("#2a4fa8", "#7ad0a0"); } else if r.drawn { flat_stage("#3a3f8a", "#8a8fd8"); } else { flat_stage("#2d2558", "#6a6aa8"); }
    text(if r.won { if demo() { "A win!" } else { "You won!" } } else if r.drawn { "A draw" } else { "They won this one" }, 0.5, 0.1, if r.won { 0.11 } else { 0.08 }, "light");
    rect(0.1, 0.18, 0.8, 0.2, 0.06, "shade");
    this.my_badge(0.14, 0.215, 0.13); club_badge(club, 0.73, 0.215, 0.13);
    text(r.own + " - " + r.other, 0.5, 0.283, 0.13, "light");
    // What it was made of
    let rows = [["Flings", "shots"], ["Passes", "passes"], ["Steals", "steals"], ["Saves", "saves"]];
    rect(0.1, 0.405, 0.8, 0.32, 0.05, "shade");
    for i in 0..4 { let y = 0.447 + i * 0.079; let a = this.stats[0][rows[i][1]]; let b = this.stats[1][rows[i][1]]; text(rows[i][0], 0.5, y, 0.042, fade("light", 0.85)); text("" + a, 0.22, y, 0.052, if a > b { "gold" } else { "light" }); text("" + b, 0.78, y, 0.052, if b > a { "gold" } else { "light" }); }
    let star = r.star;
    let c = content("goos")[star];
    rect(0.05, 0.75, 0.9, 0.42, 0.05, "#ffffff22");
    goo_at(star, 0.24, 1.13, 0.3, "joy");
    text("Goo of the match", 0.65, 0.81, 0.042, "gold");
    text(c.name, 0.65, 0.875, 0.075, "light");
    let y = 0.955;
    for g in r.grew { if y > 1.13 { break; } sign(skill_sign(g[1]), 0.44, y - 0.02, 0.042, 0.042, skill_color(g[1])); text_left(content("goos")[g[0]].name + " +1 " + switch g[1] { "f" => "fling", "d" => "dash", _ => "grip" }, 0.5, y, 0.042, "light"); y += 0.057; }
    let style = club.style;
    let says = if r.won { "+" + r.got + " cheers from the crowd" } else if r.most == answer_to(style) { "Right idea. A bit more training will do it." } else { "They like to " + shout_name(style) + ". Try " + shout_name(answer_to(style)) + "." };
    text_box(says, 0.06, 1.2, 0.88, 0.12, 0.046, "light");
    if r.cup && !r.won { text(if demo() { "It's played again after training" } else { "You can play it again after training" }, 0.5, 1.36, 0.042, "gold"); }
    draw_button(done_button(), "Go on", "good", true);
}

fn draw_train() {
    flat_stage("#1f6a6a", "#7ad08a"); plain_back("#2b8a7c");
    text("Until the next match", 0.5, 0.1, 0.07, "light");
    text("Choose one", 0.5, 0.185, 0.05, "gold");
    for i in 0..this.offers.len() {
        let o = this.offers[i];
        let w = offer_words(o.kind);
        let y = 0.31 + i * 0.4;
        rect(0.05, y, 0.9, 0.375, 0.05, "#0a203050");
        let icon = switch o.kind { "friends" => "heart", "picnic" => "sun", "rest" => "moon", _ => skill_sign(o.kind) };
        let color = switch o.kind { "friends" => "heart", "picnic" => "gold", "rest" => "#a9b4ff", _ => skill_color(o.kind) };
        sign(icon, 0.08, y + 0.03, 0.075, 0.075, color);
        text_left(w[0], 0.18, y + 0.055, 0.056, "light");
        text_left(w[1], 0.18, y + 0.108, fits(w[1], 0.74, 0.036), fade("light", 0.85));
        let who = o.who;
        if who.len() == 0 { who = this.have.extract(i % 2, 5); }
        let n = who.len();
        for k in 0..n {
            let x = 0.5 + (k - (n - 1) / 2.0) * if n > 3 { 0.17 } else { 0.28 };
            goo_at_named(who[k], "train " + i + " ", x, y + 0.315, if n > 3 { 0.12 } else { 0.15 }, if o.kind == "rest" { "asleep" } else { "joy" });
            if o.who.len() > 0 { let id = who[k]; text(content("goos")[id].name + if o.kind == "friends" { "" } else { " " + this.goos[id][o.kind] + " to " + min(this.goos[id][o.kind] + 1, 10) }, x, y + 0.345, 0.034, "light"); }
        }
    }
}
fn goo_at_named(id, before, x, foot, size, mood) { let c = content("goos")[id]; solid_goo(#{ name: before + id, x: x - 0.5, y: 0.8 - foot, z: 0, w: c.w * size, h: c.h * size, color: c.color, mood: mood, wears: c.wears }); }

fn draw_join() {
    let c = content("goos")[this.joining];
    flat_stage("#a83f8a", "#ffc08a");
    text("Somebody at the door", 0.5, 0.11, 0.07, "light");
    goo_at(this.joining, 0.5, 0.86, 0.55 + changed("knock", (this.time * 0.5).floor().to_int()) * 0.02, "happy");
    rect(0.07, 0.93, 0.86, 0.4, 0.05, "panel");
    text("\"Can I play too?\"", 0.5, 0.995, 0.055, "ink");
    text(c.name + ", " + c.quirk, 0.5, 1.07, 0.056, "button");
    text_box(c.about, 0.12, 1.1, 0.76, 0.1, 0.042, "ink");
    let up = max((this.the_division().power - 3.8).round().to_int(), 0);
    for k in 0..3 { let w = ["f", "d", "g"][k]; sign(skill_sign(w), 0.17 + k * 0.25, 1.235, 0.055, 0.055, skill_color(w)); text_left("" + min(c.s[k] + up, 9) + " " + ["fling", "dash", "grip"][k], 0.235 + k * 0.25, 1.264, 0.038, "ink"); }
    draw_button(#{ x: 0.35, y: 1.4, w: 0.6, h: 0.14 }, "Welcome!", "good", true);
    draw_button(#{ x: 0.05, y: 1.4, w: 0.28, h: 0.14 }, "Not yet", "off", true);
}

fn draw_build() {
    flat_stage("#3a4fa8", "#ffb08a");
    text("The crowd chipped in!", 0.5, 0.1, 0.07, "light");
    text("What should the clubhouse have next?", 0.5, 0.2, 0.046, "gold");
    goo_at(this.have[this.played % this.have.len()], 0.5, 0.41, 0.18, "joy");
    let r = this.rooms_left();
    for i in 0..r.len() {
        let y = 0.44 + i * 0.36;
        rect(0.05, y, 0.9, 0.335, 0.05, "shade");
        rect(0.08, y + 0.04, 0.25, 0.25, 0.06, fade(r[i].color, 0.45));
        sign(r[i].sign, 0.125, y + 0.085, 0.16, 0.16, r[i].color);
        text_left(r[i].name, 0.37, y + 0.1, 0.06, "light");
        text_box(r[i].about, 0.36, y + 0.14, 0.56, 0.14, 0.042, "light");
    }
}

fn draw_season() {
    let r = this.last;
    if r.up { flat_stage("#2a4fa8", "#ffd07a"); } else { flat_stage("#3a3f8a", "#8ab0d8"); }
    let what = content("divisions")[r.division];
    text(if r.up { nth(r.place) + " place!" } else { if demo() { nth(r.place) + " place" } else { "You came " + nth(r.place) } }, 0.5, 0.09, 0.09, "light");
    text(if r.up && r.division >= 3 { "That's a place in the Color Cup" } else if r.up { "Up to the " + content("divisions")[r.division + 1].name } else { "Everybody stays and has another season" }, 0.5, 0.165, 0.043, "gold");
    this.draw_rows(r.order, r.table, r.clubs, 0.2);
    draw_button(done_button(), "Go on", "good", true);
}

fn draw_cup() {
    flat_stage("#5a2a9a", "#ffb05a");
    text("The Color Cup is yours!", 0.5, 0.11, 0.075, "light");
    let gold = if this.last.again == 0 { "#ffc83d" } else { "#dfe6f2" };
    solid_can(#{ x: 0, y: 0.02, z: 0, w: 0.3, h: 0.08, round: 0.02, color: "#4a2f8a" });
    solid_can(#{ x: 0, y: 0.1, z: 0, w: 0.07, h: 0.12, color: gold });
    solid_can(#{ x: 0, y: 0.27, z: 0, w: 0.17, h: 0.26, top: 1.8, round: 0.02, color: gold });
    for s in [-1, 1] { for k in 0..7 { let a = k * 0.45 - 1.35; solid_ball(#{ x: s * (0.13 + cos(a) * 0.075), y: 0.28 + sin(a) * 0.08, z: 0, size: 0.032, color: gold }); } }
    solid_star(#{ x: 0, y: 0.28, z: 0.16, w: 0.12, h: 0.12, d: 0.03, color: "#ff6f9f" });
    let five = this.five;
    for i in 0..min(five.len(), 5) { goo_at(five[i], 0.14 + i * 0.18, 1.02 + abs(i - 2) * -0.02 + abs(wave(4.0, i)) * -0.03, 0.18, "joy"); }
    text_box(if this.last.again == 0 { "Gold, without losing once" } else { "Silver. Win one without losing, and it's gold" }, 0.08, 1.08, 0.84, 0.12, 0.05, "light");
    text(if this.last.first { "The Open League goes on for ever" } else { "The next season will be a little harder" }, 0.5, 1.28, 0.042, "light");
    draw_button(done_button(), "Go on", "good", true);
}

fn draw() {
    switch this.phase {
        "match" => this.draw_match(),
        "team" | "goos" => this.draw_team(),
        "table" => this.draw_table(),
        "kit" => this.draw_kit(),
        "after" => this.draw_after(),
        "train" => this.draw_train(),
        "join" => this.draw_join(),
        "build" => this.draw_build(),
        "season" => this.draw_season(),
        "cup won" => this.draw_cup(),
        _ => this.draw_home()
    }
    this.draw_talk();
}
