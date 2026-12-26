// Goo Curling. The ice lies flat: x goes from -2.4 to 2.4 across, and z from 0, where a goo is let go, to about -18 behind the
// target. Side 1 is you, or blue, and side 2 the rival, or red.
//
// `phase` is ready (who goes, for a moment), aim, slide, count (the points of a round), or next. `goos` are those on the ice,
// each what roll() takes with a `side` and an `id`. A round is one after the other, `thrown` of them so far, and `first` is
// the side that began it. What slides moves in steps of 0.02 seconds whatever the frames are like, so the computer can try a
// slide out beforehand, in slide_on, exactly as it will be. `plan` is what it means to do.
//
// An arena may have walls, posts [x, z, wide] that bounce, patches [x, z, half wide, half deep, how much they slow], windy,
// a gate, pools [x, z, wide], targets [x, z, scale], and moves, the places its target goes to in turn.

fn versus() { #{ title: "Goo Curling", cup: "The Frosty Cup", cup_says: "Eight rinks and a story", solo_says: "Any rink, three goos", two_says: "Take turns on one phone", pick: "Choose a rink", two_tips: "Take turns, four goos each. Pass the phone, or use two controllers." } }

fn start(puzzle) {
    let game = #{
        v: 1, vs: new_versus(), talk: [], said: 0, told: [], phase: "aim", goos: [], gone: [], turn: 1, first: 1, thrown: 0, round: 0, points: [0, 0], rounds: [],
        aim: 0.0, power: 0.0, pull: (), keyed: false, clock: 0.0, late: 0.0, wait: 0.0, breath: 0.0, sweep: 0, sweeping: false, may_sweep: false, now: (), wind: 0.0, step: 0,
        plan: (), cam: [-7.4, 5.6, -14.6, 40.0], counted: [], shown: 0, joy: [0.0, 0.0], says: "", next_id: 0, brush: 0.0, knocked: 0.0
    };
    game.set_scene();
    game
}
// A few goos on the ice behind the menu
fn set_scene() {
    this.goos = [];
    for g in [[0.1, -14.8, 1], [-0.75, -14.2, 2], [0.95, -15.7, 2], [0.5, -12.3, 1], [-0.4, -10.4, 1]] { this.goos.push(this.new_goo(g[0], g[1], g[2])); }
    this.phase = "aim"; this.thrown = 0; this.power = 0.0; this.points = [0, 0]; this.gone = []; this.turn = 1; this.now = ();
}
fn new_goo(x, z, side) { this.next_id += 1; #{ x: x, y: 0.31, z: z, vx: 0.0, vy: 0.0, vz: 0.0, size: 0.62, side: side, id: this.next_id, rest: true, on: true } }

/* ---- A match ---- */

fn match_begins() {
    this.points = [0, 0]; this.rounds = []; this.round = 0; this.clock = 0.0; this.late = 0.0;
    this.first = 1 + random(2);
    this.new_round();
}
fn round_goos() { if this.round > 2 { 2 } else { setting("goos") } }
fn new_round() {
    this.round += 1; this.thrown = 0; this.goos = []; this.gone = []; this.now = (); this.step = 0; this.counted = []; this.shown = 0;
    if this.round > 1 { this.first = 3 - this.first; }
    this.next_turn();
    this.wait = 2.0;
}
fn next_turn() {
    this.turn = if this.thrown % 2 == 0 { this.first } else { 3 - this.first };
    this.phase = "ready"; this.wait = 0.7; this.aim = 0.0; this.power = 0.0; this.pull = (); this.now = (); this.plan = ();
    this.breath = setting("breath"); this.sweep = 0; this.sweeping = false; this.may_sweep = false;
    let windy = this.vs_arena().windy;
    if windy != () { let blow = 0.35 + random() * 0.65; this.wind = windy * blow * if this.wind > 0.0 { -1.0 } else { 1.0 }; } else { this.wind = 0.0; }
}
fn computers_turn() { demo() || this.turn == 2 && !this.vs_two() }

// Where the targets are, as [x, z, scale]. One that moves goes on after each goo, so this is where it is for the one that's
// thrown now, and target_next where it will be after it
fn targets_at(step) {
    let a = this.vs_arena();
    if a.moves != () { let at = a.moves[step % a.moves.len()]; return [[at[0] * 1.0, at[1] * 1.0, 1.0]]; }
    a.targets ?? [[0.0, -15.0, 1.0]]
}

fn send_goo(aim, power) {
    let fast = speed_of(power);
    let goo = this.new_goo(0.0, 0.0, this.turn);
    goo.vx = sin(aim) * fast; goo.vz = -cos(aim) * fast; goo.rest = false;
    this.goos.push(goo); this.now = goo.id; this.phase = "slide"; this.pull = (); this.knocked = 0.0;
    sound("slide");
}
fn speed_of(power) { 3.4 + power * 5.0 }

/* ---- Sliding ---- */

// What balls roll on: the ice, and what stands on it. Made again when the game is opened
fn lay() {
    let n = this.vs.arena;
    if !new_course("rink", n + 1) { return; }
    let a = content("arenas")[n];
    let solids = [#{ x: 0, y: -0.5, z: -8, w: 30, h: 1, d: 60, kind: "ice" }];
    if a.walls != () { for side in [-1, 1] { solids.push(#{ x: side * 2.65, y: 0.3, z: -8, w: 0.5, h: 1, d: 30, kind: "wall" }); } }
    for p in a.posts ?? [] { solids.push(#{ form: "can", x: p[0], y: 0.4, z: p[1], w: p[2], h: 1, kind: "post" }); }
    if a.gate != () { solids.push(#{ form: "can", x: -1.45, y: 0.4, z: -11.2, w: 1.3, h: 1.2, kind: "wall", slide: [2.9, 0, 0], every: gate_time() }); }
    course("rink", n + 1, #{ pull: 20, solids: solids, kinds: #{ ice: #{ slow: 0.75, bounce: 0.0 }, wall: #{ slow: 0.0, bounce: 0.75 }, post: #{ slow: 0.0, bounce: 0.9, kick: 2.0 } } });
}
fn gate_time() { 5.0 }

// How a rink treats what slides over it, for slide_on
fn rink_now() { let a = this.vs_arena(); #{ wind: this.wind, patches: a.patches ?? [], pools: a.pools ?? [], walls: a.walls != () } }

// Slides goos on by a moment. `sweep` is (), or [the id of the one that's swept, -1 to 1 for the side it leans to]. One that
// leaves the ice gets `out`: side, back, or water. Only what moves, and what's close to it, is worked out.
fn slide_on(goos, rink, time, seconds, sweep) {
    let live = []; let where = []; let reach = 0.7 + seconds * 9.0;
    let moving = [];
    for i in 0..goos.len() { if !goos[i].rest { moving.push(i); } }
    if moving.len() == 0 { return goos; }
    for i in 0..goos.len() {
        let g = goos[i];
        let near = !g.rest;
        if !near { for m in moving { let o = goos[m]; if abs(o.x - g.x) < reach && abs(o.z - g.z) < reach { near = true; break; } } }
        if near { live.push(g); where.push(i); }
    }
    live = live.roll("rink", time, seconds, true);
    for k in 0..live.len() {
        let g = live[k];
        let fast = distance(0, 0, g.vx, g.vz);
        if fast > 0.05 {
            let along = 0.0; let across = 0.0;
            for p in rink.patches { let dx = (g.x - p[0]) / p[2]; let dz = (g.z - p[1]) / p[3]; if dx * dx + dz * dz < 1.0 { along -= p[4]; } }
            if sweep != () && sweep[0] == g.id { along += 0.36; across = sweep[1] * 0.26; }
            let by = max(1.0 + along * seconds / fast, 0.0);
            g.vx = g.vx * by - g.vz / fast * across * seconds + rink.wind * seconds; g.vz = g.vz * by + g.vx / fast * across * seconds;
        }
        if abs(g.x) > 2.5 && !rink.walls { g.out = "side"; }
        if g.z < -17.9 { g.out = "back"; }
        for p in rink.pools { if distance(g.x, g.z, p[0], p[1]) < p[2] { g.out = "water"; } }
        // (One that stops before the line has no part in the round)
        if g.rest && g.z > -7.6 { g.out = "short"; }
        goos[where[k]] = g;
    }
    goos
}

fn is_still() { for g in this.goos { if !g.rest { return false; } } true }

fn sliding(seconds) {
    this.lay();
    let rink = this.rink_now();
    this.late += seconds;
    let goos = this.goos;
    while this.late >= 0.02 {
        this.late -= 0.02; this.clock += 0.02;
        let sweep = ();
        if this.sweeping && this.breath > 0.0 { this.breath -= 0.02; sweep = [this.now, this.sweep]; }
        goos = slide_on(goos, rink, this.clock, 0.02, sweep);
        let bump = 0.0; let spring = false;
        for g in goos { if (g.hit ?? 0.0) > bump { bump = g.hit; spring = g.touch == "post"; } }
        if bump > 0.35 {
            sound(if spring { "boing" } else { "knock" });
            if bump > 1.6 && !spring { shake(min(bump * 0.07, 0.35)); }
            this.knocked = 1.0;
        }
        let kept = [];
        for g in goos {
            if g.out == () { kept.push(g); continue; }
            g.left = 1.0; this.gone.push(g);
            sound(if g.out == "water" { "splash" } else { "out" });
            if g.id == this.now && this.thrown < 90 { this.says = switch g.out { "water" => "Splash!", "short" => "Too short", "back" => "Too far", _ => "Off the ice" }; }
        }
        goos = kept;
    }
    this.goos = goos;
}

/* ---- Points ---- */

// Who scores at each target, and with which goos: [side, their ids]. In an extra round only the closest goo counts, wherever
// it lies, so that one seldom ends without a point
fn worth(goos, targets) { worth(goos, targets, 1.0) }
fn worth(goos, targets, wide) {
    let all = [];
    for t in targets {
        let list = [];
        for g in goos { let d = distance(g.x, g.z, t[0], t[1]); if d < (1.9 * t[2] + 0.31) * wide { list.push([d, g.side, g.id]); } }
        if list.len() == 0 { continue; }
        list.sort(|a, b| if a[0] < b[0] { -1 } else if a[0] > b[0] { 1 } else { 0 });
        let side = list[0][1]; let ids = [];
        for one in list { if one[1] != side { break; } ids.push(one[2]); }
        all.push([side, ids]);
    }
    all
}

fn end_round() {
    this.counted = [];
    let extra = this.round > 2;
    for one in worth(this.goos, this.targets_at(this.step), if extra { 9.0 } else { 1.0 }) { for id in one[1] { this.counted.push([one[0], id]); if extra { break; } } }
    this.shown = 0; this.phase = "count"; this.wait = 1.0;
}
fn count_on() {
    if this.shown < this.counted.len() {
        let one = this.counted[this.shown];
        this.shown += 1; this.points[one[0] - 1] += 1; this.joy[one[0] - 1] = 1.5;
        sound("point");
        this.look();
        for g in this.goos { if g.id == one[1] { rise_at("+1", g.x, 0.9, g.z, 0.1, "star"); } }
        this.wait = if this.shown == this.counted.len() { 1.8 } else { 0.55 };
        return;
    }
    if this.shown == 0 { this.shown = 1; this.counted = []; this.wait = 0.9; if this.says == "" { this.says = "Nobody scores"; return; } }
    this.rounds.push([this.points[0], this.points[1]]);
    let by = this.points[0] - this.points[1];
    if this.round >= 2 && (by != 0 || this.round >= 5) {
        let side = if by > 0 { 1 } else if by < 0 { 2 } else { 0 };
        sound(if side == 1 || this.vs_two() { "win" } else { "lose" }); if side == 1 || this.vs_two() { sound("cheer"); }
        this.match_over(side, if this.round > 2 { 1 } else if by > 1 { 3 } else { 2 }, "" + max(this.points[0], this.points[1]) + " to " + min(this.points[0], this.points[1]) + if this.round > 2 { ", after an extra round" } else { "" });
        return;
    }
    this.says = "";
    this.new_round();
}

/* ---- Moments ---- */

fn on_frame(seconds) {
    this.brush += seconds;
    for s in 0..2 { this.joy[s] = max(this.joy[s] - seconds, 0.0); }
    this.knocked = max(this.knocked - seconds, 0.0);
    for i in 0..this.gone.len() { this.gone[i].left -= seconds * 0.8; }
    if this.gone.len() > 0 && this.gone[0].left <= 0.0 { this.gone.remove(0); }
    this.move_camera(seconds);
    if this.vs_frame(seconds) { return true; }
    // (The gate goes on by itself)
    if this.phase != "slide" { this.clock += seconds; }
    switch this.phase {
        "ready" => { this.wait -= seconds; if this.wait <= 0.0 { this.phase = "aim"; if this.computers_turn() { this.begin_plan(); } } }
        "aim" => if this.computers_turn() { this.think(seconds); } else { this.aim_by_keys(seconds); },
        "slide" => {
            this.who_sweeps(seconds);
            this.sliding(seconds);
            if this.is_still() { this.phase = "rest"; this.wait = 0.7; this.sweeping = false; sound("rest"); this.react(); }
        }
        "rest" => { this.wait -= seconds; if this.wait <= 0.0 {
            this.says = "";
            this.thrown += 1; this.step += 1;
            if this.vs_arena().moves != () { sound("move"); }
            if this.thrown >= this.round_goos() * 2 { this.end_round(); } else { this.next_turn(); }
        } }
        "count" => { this.wait -= seconds; if this.wait <= 0.0 { this.count_on(); } }
    }
    true
}

// What the goo that slid made of it
fn react() {
    for one in worth(this.goos, this.targets_at(this.step + 1)) { if one[1].contains(this.now) { this.joy[this.turn - 1] = 1.2; if this.turn == 1 || this.vs_two() { sound("cheer"); } if this.says == "" { this.says = pick(["Right in there!", "Lovely!", "Closest now!", "What a slide!"]); } return; } }
}

fn aim_by_keys(seconds) {
    let two = this.vs_two();
    let turn = 0.0; let more = 0.0;
    if pressed(this.turn, two, "ArrowLeft") { turn -= 1.0; } if pressed(this.turn, two, "ArrowRight") { turn += 1.0; }
    if pressed(this.turn, two, "ArrowUp") { more += 1.0; } if pressed(this.turn, two, "ArrowDown") { more -= 1.0; }
    if turn == 0.0 && more == 0.0 { this.brisk = 0.0; return; }
    // (Slowly at first, so a tap is a small step)
    this.brisk = min((this.brisk ?? 0.0) + seconds * 1.4, 1.0);
    this.keyed = true;
    if this.power < 0.05 { this.power = 0.5; }
    let by = seconds * (0.15 + this.brisk * 0.85);
    this.aim = limit(this.aim + turn * by * 0.13, -0.19, 0.19);
    this.power = limit(this.power + more * by * 0.42, 0.05, 1.0);
}
// Whether the one whose turn it is holds a key: with two controllers, each has their own
fn pressed(side, two, key) { held(key) || held("2:" + key) }

fn who_sweeps(seconds) {
    this.sweeping = false;
    let mine = (); for g in this.goos { if g.id == this.now { mine = g; } }
    if mine == () || mine.rest || this.breath <= 0.0 { return; }
    if this.computers_turn() {
        // It slides a little softly, then its sweepers bring the goo up to the way it meant it to go, and keep it there
        let plan = this.plan;
        if plan == () || plan.pace.len() == 0 || mine.z > -1.2 { return; }
        let want = (); for p in plan.pace { if p[0] < mine.z { break; } want = p; }
        if want == () { return; }
        // (What it misjudged about the slide it misjudges here too, but for the part it notices)
        let blind = 1.0 - plan.sweeps.sees;
        let slow = want[1] * (1.0 + plan.miss[1] * blind) - distance(0, 0, mine.vx, mine.vz);
        let off = want[2] - plan.miss[0] * blind * mine.z - mine.x;
        plan.busy = slow > if plan.busy ?? false { 0.02 } else { plan.sweeps.slack };
        this.plan = plan;
        this.sweeping = plan.busy;
        this.sweep = if off > 0.05 { 1 } else if off < -0.05 { -1 } else { 0 };
    } else {
        let two = this.vs_two();
        let press = pressed(this.turn, two, "Enter") || pressed(this.turn, two, " ");
        let side = 0; if pressed(this.turn, two, "ArrowLeft") { side -= 1; } if pressed(this.turn, two, "ArrowRight") { side += 1; }
        let touch = fingers();
        if touch.len() > 0 {
            press = true;
            this.look();
            let at = on_screen(mine.x, 0.3, mine.z);
            if at != () { let by = touch[0].x - at.x; side = if by > 0.1 { 1 } else if by < -0.1 { -1 } else { 0 }; }
        }
        // (The press that let it go isn't the first one of the brooms)
        if !press && side == 0 { this.may_sweep = true; }
        if this.may_sweep && (press || side != 0) { this.sweeping = true; this.sweep = side; }
    }
    if this.sweeping && this.brush > 0.16 { this.brush = 0.0; sound("sweep"); }
}

/* ---- The computer ---- */

// It tries slides out, a few steps in each frame, and takes the one that leaves the ice best for whoever's turn it is, then does it as well as it
// can: `off` is how far to the side it may miss at the target, and `pace` how much too hard or soft it may be. `sweeps` is how
// its sweepers help: `soft` is how much slower it slides for them, `slack` how much too slow the goo gets before they start,
// and `sees` how much of its own miss they put right, from 0 to 1
fn begin_plan() {
    let foe = this.vs_foe();
    let all = [];
    let after = this.targets_at(this.step + 1);
    let phases = if this.vs_arena().gate != () { [0.0, 0.5] } else { [0.0] };
    for t in after {
        for dx in [0.0, -0.45, 0.45] { for more in [0.0, 0.18, -0.22] { for f in phases { all.push(aim_for(t[0] + dx, t[1], more, f)); } } }
    }
    // Knocking away what's in the way, straight or a little to the side of it
    let others = [];
    for g in this.goos { if g.side != this.turn { let near = 99.0; for t in after { near = min(near, distance(g.x, g.z, t[0], t[1])); } others.push([near, g.x, g.z]); } }
    others.sort(|a, b| if a[0] < b[0] { -1 } else if a[0] > b[0] { 1 } else { 0 });
    let knocks = [];
    for i in 0..min(others.len(), 3) { let o = others[i]; for dx in [0.0, 0.2, -0.2] { for more in [1.0, 2.0] { knocks.push(aim_for(o[1] + dx, o[2], more, phases[(i + 1) % phases.len()])); } } }
    // The sharper ones look at more, the likeliest first
    let list = [];
    for i in 0..max(all.len(), knocks.len()) { if i < all.len() { list.push(all[i]); } if i < knocks.len() { list.push(knocks[i]); } }
    if list.len() > foe.tries { list.truncate(foe.tries); }
    this.plan = #{ list: list, at: 0, best: (), run: (), left: max(foe.tries - list.len(), 0), chosen: (), wait: 0.6, sweeps: foe.sweeps, pace: [] };
}
// How to slide so as to stop at a place, or that much faster than so: [aim, power, when, as a part of the gate's way]
fn aim_for(x, z, more, when) {
    let far = distance(0, 0, x, z); let v = 2.0;
    // (What it goes in all, from a speed: it loses 0.75 a second, and 0.12 of its speed)
    let low = 2.0; let high = 9.0;
    for i in 0..14 { v = (low + high) / 2.0; if v / 0.12 - 52.1 * ln(1.0 + 0.16 * v) < far { low = v; } else { high = v; } }
    #{ aim: atan(x, -z), power: limit((v + more - 3.4) / 5.0, 0.0, 1.0), when: when }
}

fn think(seconds) {
    let plan = this.plan;
    if plan == () { this.begin_plan(); return; }
    plan.wait -= seconds;
    if plan.chosen == () {
        this.lay();
        let rink = this.rink_now(); let budget = 40;
        let targets = this.targets_at(this.step + 1);
        while budget > 0 && plan.chosen == () {
            if plan.run == () {
                if plan.at >= plan.list.len() {
                    if plan.left > 0 && plan.best != () {
                        // Small changes to the best so far
                        let b = plan.best.shot; let k = plan.left; plan.left -= 1;
                        plan.list.push(#{ aim: b.aim + [0.0, 0.011, -0.011, 0.02, -0.02][k % 5], power: limit(b.power + [0.0, 0.02, -0.02, 0.045][k / 5 % 4], 0.0, 1.0), when: b.when });
                    } else { plan.chosen = plan.best.shot; break; }
                }
                let shot = plan.list[plan.at]; let v = speed_of(shot.power);
                let goos = this.goos; goos.push(#{ x: 0.0, y: 0.31, z: 0.0, vx: sin(shot.aim) * v, vy: 0.0, vz: -cos(shot.aim) * v, size: 0.62, side: this.turn, id: -1, rest: false, on: true });
                plan.run = #{ goos: goos, time: shot.when * gate_time(), pace: [] };
            }
            let run = plan.run; let goos = run.goos; let still = false;
            while budget > 0 && !still {
                budget -= 1; run.time += 0.1;
                goos = slide_on(goos, rink, run.time, 0.1, ());
                still = true;
                let k = 0;
                while k < goos.len() { let g = goos[k]; if g.out != () { goos.remove(k); continue; } if !g.rest { still = false; } if g.id == -1 && budget % 2 == 0 { run.pace.push([g.z, distance(0, 0, g.vx, g.vz), g.x]); } k += 1; }
            }
            run.goos = goos; plan.run = run;
            if still {
                let is_worth = value(goos, targets, this.turn);
                if plan.best == () || is_worth > plan.best.worth { plan.best = #{ shot: plan.list[plan.at], worth: is_worth, pace: run.pace }; }
                plan.at += 1; plan.run = ();
            }
        }
        this.plan = plan;
        return;
    }
    if plan.miss == () {
        let foe = this.vs_foe();
        plan.miss = [bell() * foe.off / 15.0, bell() * foe.pace];
        plan.pace = plan.best.pace;
    }
    // It lines up as a person does: the aim swings past and back, and then the pull builds
    let to_aim = plan.chosen.aim + plan.miss[0]; let to_power = limit((speed_of(plan.chosen.power) * (1.0 + plan.miss[1]) - plan.sweeps.soft - 3.4) / 5.0, 0.0, 1.0);
    if plan.shown == () { plan.from = this.aim; plan.shown = 0.0; }
    plan.shown += seconds;
    this.aim = limit(lined_up(plan.from, to_aim, if this.thrown % 2 == 0 { 0.065 } else { -0.065 }, plan.shown / 1.6), -0.19, 0.19);
    this.power = if plan.shown < 1.4 { 0.25 * limit(plan.shown / 0.3, 0.0, 1.0) } else { built_up(0.25, to_power, (plan.shown - 1.4) / 0.9) };
    this.plan = plan;
    if plan.wait < -0.5 && plan.shown >= 2.6 {
        if this.vs_arena().gate != () { let now = this.clock / gate_time(); let off = (now - plan.chosen.when) - (now - plan.chosen.when).floor(); if off > 0.02 { return; } }
        this.send_goo(to_aim, to_power);
    }
}
// A number around 0, seldom beyond 2
fn bell() { (random() + random() + random() + random() - 2.0) * 1.7 }
// How good the ice is for side 2: the points it would have, and a little for each goo that's close
fn value(goos, targets, side) {
    let sum = 0.0;
    for one in worth(goos, targets) { let n = one[1].len() * 1.0; sum += if one[0] == side { n } else { -n }; }
    for g in goos { let near = 99.0; for t in targets { near = min(near, distance(g.x, g.z, t[0], t[1])); } let by = exp(-near * 0.9) * 0.9; sum += if g.side == side { by } else { -by }; }
    sum
}

/* ---- Presses and keys ---- */

fn spots() { if this.vs_away() { return this.vs_spots(); } [#{ id: "hold", x: 0.02, y: 0.17, w: 0.11, h: 0.11, label: "Stop for a moment" }] }
fn on_spot(id) { if this.vs_spot(id) { if this.vs.screen == "menu" { this.set_scene(); } if id.starts_with("arena") { this.wind = 0.0; this.step = 0; } return true; } false }

fn may_aim() { !this.vs_away() && this.phase == "aim" && !this.computers_turn() }
fn on_press(x, y) {
    if this.vs_away() { return false; }
    if this.may_aim() { this.pull = [x, y]; this.keyed = false; this.power = 0.0; }
    true
}
fn on_move(x, y) {
    if !this.may_aim() || this.pull == () { return false; }
    let down = y - this.pull[1]; let over = x - this.pull[0];
    this.power = limit((down - 0.04) / 0.42, 0.0, 1.0);
    this.aim = limit(-over * 0.42, -0.19, 0.19);
    true
}
fn on_release(x, y) {
    if !this.may_aim() || this.pull == () { return false; }
    this.pull = ();
    if this.power > 0.03 { this.may_sweep = true; this.send_goo(this.aim, this.power); } else { this.power = 0.0; }
    true
}
fn on_key(key) {
    if this.vs_key(key) { return true; }
    if this.vs_away() { return false; }
    let k = if key.starts_with("2:") { key.sub_string(2) } else { key };
    if k == "Enter" || k == " " {
        if this.may_aim() && this.power > 0.03 { this.may_sweep = false; this.send_goo(this.aim, this.power); }
        return true;
    }
    is_steering(k)
}

fn finished() { false }
fn status() { "" }

/* ---- Where it's seen from ---- */

fn look() { let c = this.cam; camera(0, c[1], c[0], 0, 0, c[2], c[3]); }
fn move_camera(seconds) {
    let to = [6.4, 8.2, -6.0, 34.0];
    if this.vs.screen == "menu" || this.vs.screen == "pick" || this.vs.screen == "map" { to = [-7.4, 5.6, -14.6, 40.0]; }
    else if this.vs.screen == "over" { to = [5.0, 9.4, -13.0, 34.0]; }
    else if this.phase == "count" { to = [-9.8, 10.2, -14.7, 33.0]; }
    else if this.phase == "slide" || this.phase == "rest" {
        let z = -15.0;
        for g in this.goos { if g.id == this.now { z = min(g.z, 0.0); } }
        z = max(z, -14.4);
        let part = -z / 14.4;
        to = [z + 6.4 - part * 0.8, 8.2 - part * 0.8, min(z - 6.0 + part * 5.4, -6.0), 34.0];
    }
    let by = min(seconds * if this.phase == "slide" { 7.0 } else { 3.2 }, 1.0);
    for i in 0..4 { this.cam[i] += (to[i] - this.cam[i]) * by; }
}

/* ---- Drawing ---- */

fn goo_look(side) { this.vs_look(side) }

fn make_rink(n) {
    if !model("rink" + n) { return; }
    let a = content("arenas")[n];
    let deep = mix(a.ice, a.ring, 0.35);
    // Snow all around, and the ice laid into it
    solid_block(#{ x: 0, y: -0.62, z: -9, w: 60, h: 1, d: 70, color: "snow" });
    solid_block(#{ x: 0, y: -0.09, z: -8.2, w: 5.5, h: 0.16, d: 21.6, round: 0.07, color: deep });
    solid_block(#{ x: 0, y: -0.05, z: -8.2, w: 5.1, h: 0.1, d: 21.2, color: a.ice });
    for k in 0..5 { put_box(-2.0 + k * 1.0, 0.001, -8.2, 0.46, 0.002, 21.2, mix(a.ice, "#ffffff", 0.1)); }
    // Marks that brooms and runners left, which shine a little
    for k in 0..34 { let x = -2.2 + luck(k + n * 50) * 4.4; let z = 1.8 - luck(k * 3 + n * 7) * 20.0; solid_block(#{ x: x, y: 0.0025, z: z, w: 0.018, h: 0.002, d: 0.5 + luck(k * 5) * 1.5, turn: (luck(k * 7 + n) - 0.5) * 70, color: mix(a.ice, "#ffffff", 0.55) }); }
    // Frost along both sides, thicker here and there, and a large snowflake frozen into the ice before the target
    let frost = mix(a.ice, "#ffffff", 0.42);
    for side in [-1, 1] { for k in 0..43 { let w = 0.36 + luck(k * 3 + n * 11 + side * 60) * 0.42; put_can(side * 2.55, 0.004, 2.1 - k * 0.5, w * 1.5, 0.004, frost); } put_box(side * 2.45, 0.004, -8.2, 0.2, 0.004, 21.1, frost); }
    let flake = mix(a.ice, "#ffffff", 0.36);
    for k in 0..6 {
        let an = k * 1.0472; let turn = k * 60.0;
        solid_block(#{ x: sin(an) * 0.78, y: 0.004, z: -4.1 + cos(an) * 0.78, w: 0.1, h: 0.002, d: 1.36, turn: turn, color: flake });
        for f in [[0.72, 0.42], [1.12, 0.3]] { for side in [-1, 1] { let bend = an + side * 0.87; solid_block(#{ x: sin(an) * f[0] + sin(bend) * f[1] * 0.5, y: 0.004, z: -4.1 + cos(an) * f[0] + cos(bend) * f[1] * 0.5, w: 0.075, h: 0.002, d: f[1], turn: turn + side * 50.0, color: flake }); } }
    }
    // The lines: where a goo is let go, and the one it has to pass
    put_box(0, 0.004, -0.0, 5.1, 0.004, 0.07, a.ring); put_box(0, 0.004, -7.6, 5.1, 0.004, 0.13, a.core);
    put_box(0, 0.003, -11.0, 0.05, 0.003, 13.0, fade(a.ring, 0.6));
    for p in a.patches ?? [] {
        if p[4] > 0.0 {
            solid_ball(#{ x: p[0], y: 0.0, z: p[1], w: p[2] * 2.0, h: 0.08, d: p[3] * 2.0, color: "#b9640f" }); put_egg(p[0] - 0.2, 0.012, p[1] - 0.25, p[2] * 0.9, 0.075, "#d98a2c");
            for k in 0..5 { let an = k * 1.257 + p[0]; put_egg(p[0] + sin(an) * p[2] * 0.86, 0.0, p[1] + cos(an) * p[3] * 0.86, p[2] * 0.75, 0.066, "#b9640f"); }
        } else {
            solid_ball(#{ x: p[0], y: 0.0, z: p[1], w: p[2] * 2.0, h: 0.02, d: p[3] * 2.0, color: "#58c4ff" });
            for k in 0..3 { for side in [-1, 1] { solid_block(#{ x: p[0] + side * 0.14, y: 0.013, z: p[1] + 0.8 - k * 0.8, w: 0.1, h: 0.012, d: 0.48, turn: side * 40, color: "#ffffff" }); } }
        }
    }
    for p in a.pools ?? [] {
        put_can(p[0], 0.0, p[1], p[2] * 2.0 + 0.24, 0.025, "#ffffff"); put_can(p[0], 0.008, p[1], p[2] * 2.0, 0.03, "#1469a8"); put_can(p[0] + 0.05, 0.018, p[1] + 0.05, p[2] * 1.6, 0.02, "#0d4f8a");
        for k in 0..5 { let an = k * 1.257 + p[1]; solid_block(#{ x: p[0] + sin(an) * (p[2] + 0.24), y: 0.004, z: p[1] + cos(an) * (p[2] + 0.24), w: 0.025, h: 0.005, d: 0.36, turn: an * 57.3 + 16, color: "#ffffff" }); }
    }
    if a.gate != () { put_box(0, 0.005, -11.2, 4.6, 0.005, 0.1, mix(a.ice, a.ring, 0.5)); }
    // Its sides: a low bank of snow, or springy walls
    for side in [-1, 1] {
        if a.walls != () { solid_block(#{ x: side * 2.62, y: 0.13, z: -8.2, w: 0.3, h: 0.5, d: 21.6, round: 0.13, color: a.color }); solid_block(#{ x: side * 2.62, y: 0.39, z: -8.2, w: 0.1, h: 0.03, d: 21.2, color: mix(a.color, "#ffffff", 0.6) }); }
        else { for k in 0..13 { let s = 0.75 + luck(k + n * 9 + side * 40) * 0.5; put_egg(side * (2.86 + s * 0.12), -0.12, 1.6 - k * 1.7, s, 0.42 * s, "#ffffff"); } }
    }
    for k in 0..5 { put_egg(-2.4 + k * 1.2, -0.1, -19.2, 1.4, 0.55, "#ffffff"); }
    // What stands around it
    for i in 0..22 {
        let side = if i % 2 == 0 { 1 } else { -1 };
        let x = side * (4.1 + luck(i * 3 + n * 31) * 4.6); let z = 3.0 - (i / 2) * 2.6 + luck(i * 7 + n) * 1.2;
        let s = 0.8 + luck(i * 11 + n) * 0.7;
        // (Behind the benches, where there are any)
        if z < -5.5 && z > -17.5 { x += side * 2.9; }
        put_egg(x + 0.4, -0.22, z + 0.3, 2.4 * s, 0.5, "#ffffff");
        switch n {
            1 if i % 3 == 0 => grow_toadstool(x, -0.05, z, 1.1 * s, a.color),
            5 | 7 if i % 3 == 0 => grow_crystals(x, -0.1, z, 1.1 * s, if i % 2 == 0 { "#a77bff" } else { "#7fd0ff" }, "glow"),
            6 if i % 3 == 0 => grow_crystals(x, -0.1, z, 1.2 * s, "#9fe0ff", "jelly"),
            _ => { solid_tree(#{ x: x, y: -0.05, z: z, w: 1.5 * s, h: 2.7 * s, color: if n == 2 { ["#d9772a", "#e8a33a", "#c8502a"][i % 3] } else { "leaves" }, trunk: "wood", kind: if n == 2 { "leafy" } else { "pine" }, seed: i + n * 30 }); }
        }
    }
    // Lanterns along the ice
    for k in 0..5 { for side in [-1, 1] { let z = 0.6 - k * 4.4; put_can(side * 3.35, 0.4, z, 0.1, 1.0, "wood"); put_box(side * 3.35, 0.95, z, 0.32, 0.07, 0.32, a.color, 0.02); put_lamp(side * 3.35, 1.12, z, 0.24, "#ffe08a"); put_can(side * 3.35, 1.3, z, 0.38, 0.16, a.color, 0.2); } }
    end_model();
}

// Those who came to watch, on benches in the snow on both sides of the target, and behind it
fn draw_crowd(a) {
    let two = this.vs_two(); let over = this.vs.screen == "over";
    let glad = if over { if this.vs.winner == 1 || two { 1.0 } else { 0.2 } } else if this.joy[0] > 0.0 || two && this.joy[1] > 0.0 { 1.0 } else if this.joy[1] > 0.0 { 0.2 } else { 0.0 };
    let sad = this.phase == "rest" && glad == 0.0 && this.gone.len() > 0 && (this.turn == 1 || two);
    for s in [-1, 1] { draw_stand(#{ x: s * 4.15, y: -0.12, z: -12.0, turn: -s * 90, seats: 9, rows: 2, size: 0.8, color: a.color, glad: glad, sad: sad, key: this.vs.arena * 3 + s + 1 }); }
    draw_stand(#{ x: 0, y: -0.12, z: -20.3, seats: 6, rows: 2, size: 0.8, color: a.color, glad: glad, sad: sad, key: this.vs.arena * 3 + 1 });
}

fn draw_target(t, name, seen) {
    let a = this.vs_arena(); let s = t[2];
    let x = t[0]; let z = t[1];
    if !seen { solid_can(#{ x: x, y: 0.004, z: z, w: 3.8 * s, h: 0.004, color: fade(a.ring, 0.3) }); solid_can(#{ x: x, y: 0.006, z: z, w: 3.4 * s, h: 0.004, color: fade(a.ice, 0.5) }); return; }
    let rings = [[3.8, a.ring], [2.9, "#ffffff"], [1.9, a.core], [0.95, "#ffffff"], [0.36, a.ring]];
    for i in 0..5 { solid_can(#{ x: x, y: 0.004 + i * 0.003, z: z, w: rings[i][0] * s, h: 0.01, color: rings[i][1] }); }
}

fn draw_goo(g, mood, y, size) {
    let look = this.vs_look(g.side);
    let fast = distance(0, 0, g.vx, g.vz);
    // A curling stone of dark glass with a band in its side's color, dotted for the second side, and the goo that rides on it
    solid_can(#{ x: g.x, y: y - 0.17 * size, z: g.z, w: 0.62 * size, h: 0.24 * size, round: 0.09 * size, color: "#33415f" });
    solid_can(#{ x: g.x, y: y - 0.165 * size, z: g.z, w: 0.645 * size, h: 0.085 * size, round: 0.03, color: look.color });
    if g.side == 2 { for k in 0..6 { let an = k * 1.0472 + g.id; put_ball(g.x + sin(an) * 0.31 * size, y - 0.165 * size, g.z + cos(an) * 0.31 * size, 0.085 * size, "#ffffff"); } }
    solid_goo(#{ name: "goo " + g.id, x: g.x, y: y - 0.06 * size, z: g.z, size: 0.55 * size, color: look.color, eyes: look.eyes, wears: look.wears, mood: mood, tilt: -14, turn: if fast > 0.4 && g.id != this.now { g.x * 60 } else { 0 }, loose: 1.2 });
}

// Two of its friends with brooms, who run ahead of it
fn draw_sweepers() {
    let g = (); for one in this.goos { if one.id == this.now { g = one; } }
    let look = this.vs_look(this.turn);
    let at = [0.0, 0.0];
    if this.phase == "slide" && g != () && !g.rest { at = [g.x, g.z]; } else if this.phase == "slide" || this.phase == "rest" { return; }
    let busy = this.sweeping;
    for k in 0..2 {
        let side = if k == 0 { -1.0 } else { 1.0 };
        let near = busy && (this.sweep == 0 || this.sweep == side);
        let x = glide("sweeper x" + k, at[0] + side * if near { 0.62 } else { 1.05 }); let z = glide("sweeper z" + k, at[1] - if near { 0.95 } else { 0.3 });
        let rub = if near { sin(this.brush * 40.0 + k * 1.6) * 0.17 } else { 0.0 };
        solid_goo(#{ name: "sweeper " + k, x: x, y: 0.0, z: z, size: 0.44, color: look.color, eyes: look.eyes, mood: if this.breath <= 0.0 { "sleepy" } else if near { "angry" } else { "happy" }, turn: -side * 70, wears: ["beanie"] });
        // The broom, down on the ice or over the shoulder
        let bx = x - side * if near { 0.48 } else { 0.24 } + rub;
        solid_can(#{ x: (x + bx) / 2.0, y: if near { 0.3 } else { 0.42 }, z: z - 0.12, w: 0.045, h: 0.72, roll: if near { side * 42 } else { side * 12 }, color: "wood", seed: 3 });
        if near { solid_block(#{ x: bx - side * 0.05, y: 0.05, z: z - 0.12, w: 0.3, h: 0.09, d: 0.16, round: 0.03, color: "#ffd23e" });
            for i in 0..3 { put_ball(bx + sin(this.clock * 17.0 + i * 2.1) * 0.3, 0.06 + i * 0.03, z - 0.3 - i * 0.06, 0.05, "#ffffff"); } }
        else { solid_block(#{ x: x - side * 0.17, y: 0.8, z: z - 0.12, w: 0.24, h: 0.13, d: 0.12, round: 0.03, roll: side * 12, color: "#ffd23e" }); }
    }
}

fn draw() {
    let a = this.vs_arena(); let n = this.vs.arena;
    this.look();
    sky(a.sky[0], a.sky[1]); haze(a.sky[1], 24, 48); sunlight(-0.55, 0.62, 0.35, a.sun ?? 0.8);
    make_rink(n);
    solid_model("rink" + n, #{});
    this.draw_crowd(a);
    // (After the last goo of a round, the target stays where it is)
    let playing = !(this.vs.screen == "menu" || this.vs.screen == "pick" || this.vs.screen == "map");
    let here = if this.phase == "count" || this.vs.screen == "over" { this.step } else { this.step + 1 };
    if !playing { here = 0; }
    let targets = this.targets_at(here);
    if a.moves != () { let t = targets[0]; targets[0] = [glide("target x", t[0]), glide("target z", t[1]), t[2]]; if playing && this.phase != "count" && this.vs.screen != "over" && this.thrown < this.round_goos() * 2 - 1 { this.draw_target(this.targets_at(here + 1)[0], "", false); } }
    for t in targets { this.draw_target(t, "", true); }
    for p in a.posts ?? [] {
        let hit = this.knocked > 0.75 && this.phase == "slide";
        put_can(p[0], 0.2, p[1], p[2] * 0.62, 0.44, "#fff1dc"); solid_ball(#{ x: p[0], y: 0.44, z: p[1], w: p[2] * if hit { 1.5 } else { 1.32 }, h: 0.42, d: p[2] * if hit { 1.5 } else { 1.32 }, color: a.color });
        for k in 0..5 { let an = k * 1.257 + 0.4; put_egg(p[0] + sin(an) * p[2] * 0.4, 0.57, p[1] + cos(an) * p[2] * 0.4, 0.15, 0.08, "#ffffff"); }
    }
    if a.gate != () {
        this.lay();
        for m in course_now("rink", this.clock) {
            solid_ball(#{ x: m.x, y: 0.6, z: m.z, size: 1.34, color: "#ffffff", roll: m.x * 60 });
            solid_goo(#{ name: "snowball", x: m.x, y: 0.12, z: m.z + 0.3, size: 0.95, body: false, loose: 0, color: "#ffffff", mood: "sleepy", clear: 0 });
        }
    }
    if a.windy != () {
        for k in 0..3 { for side in [-1, 1] {
            let z = -3.2 - k * 5.2; let x = side * 2.95; let blow = if playing { this.wind / a.windy } else { 0.6 };
            put_can(x, 0.75, z, 0.07, 1.7, "#ffffff"); put_ball(x, 1.63, z, 0.14, "star");
            let way = if blow < 0.0 { -1.0 } else { 1.0 }; let long = 0.25 + abs(blow) * 0.65;
            for i in 0..4 { solid_block(#{ x: x + way * long * (i + 0.5) / 4.0, y: 1.38 - i * (1.0 - abs(blow)) * 0.12 + wave(5.0, -i * 0.9 + k) * 0.03, z: z, w: long / 4.0 + 0.02, h: 0.34 - i * 0.05, d: 0.03, color: if i % 2 == 0 { a.core } else { "#ffffff" } }); }
        } }
    }
    for g in this.goos {
        let fast = distance(0, 0, g.vx, g.vz);
        let mood = if g.rest { if this.phase == "count" || this.joy[g.side - 1] > 0.0 { let mine = this.counted.some(|c| c[1] == g.id); if mine || this.joy[g.side - 1] > 0.0 { "joy" } else { "worried" } } else { "" } } else if g.id == this.now && this.knocked <= 0.0 { if fast > 3.5 { "surprised" } else { "joy" } } else { "dizzy" };
        let hop = if this.phase == "count" { let up = 0.0; for i in 0..this.shown { if i < this.counted.len() && this.counted[i][1] == g.id { up = abs(wave(5.0, i)) * 0.16; } } up } else { 0.0 };
        this.draw_goo(g, mood, 0.31 + hop, 1.0);
    }
    for g in this.gone {
        // It hops off into the snow, or sinks for a moment
        let part = 1.0 - g.left;
        if g.out == "water" { g.vx = 0.0; g.vz = 0.0; this.draw_goo(g, "surprised", 0.31 - part * 0.9, max(1.0 - part * 0.5, 0.1)); }
        else { g.x += (if g.x > 0.0 { 1.0 } else { -1.0 }) * part * if g.out == "side" { 1.0 } else { 3.4 - abs(g.x) }; if g.out == "back" { g.z -= part * 0.6; } this.draw_goo(g, if g.out == "short" { "sleepy" } else { "dizzy" }, 0.31 + sin(part * 3.1416) * 0.8, 1.0 - part * 0.15); }
    }
    if playing && this.vs.screen != "over" && this.phase != "count" {
        if this.phase == "ready" || this.phase == "aim" {
            let back = this.power * 1.5;
            this.draw_goo(#{ x: -sin(this.aim) * back, z: 0.35 + cos(this.aim) * back, vx: 0.0, vz: 0.0, side: this.turn, id: -5 }, if this.power > 0.75 { "surprised" } else if this.power > 0.0 { "angry" } else { "happy" }, 0.31, 1.0);
            if this.power > 0.0 { this.draw_aim(); }
        }
        this.draw_sweepers();
    }
    if playing { this.draw_words(); }
    this.draw_vs();
}

// The way it will set off, in arrows that fade out before the target
fn draw_aim() {
    let look = this.vs_look(this.turn);
    for k in 0..12 {
        let far = 1.0 + k * 0.85 + (this.clock * 1.4) % 0.85; let x = sin(this.aim) * far; let z = -cos(this.aim) * far;
        for side in [-1, 1] { solid_block(#{ x: x + side * 0.1, y: 0.02, z: z, w: 0.09, h: 0.02, d: 0.36, turn: -this.aim * 57.3 + side * 40, color: fade(look.color, 0.95 - k * 0.07) }); }
    }
}

fn draw_words() {
    let high = view_height();
    let over = this.vs.screen == "over";
    this.draw_vs_sides(0.025, this.points, if this.phase == "count" || over { 0 } else { this.turn });
    if over { return; }
    // How many goos each has left
    for side in 1..=2 {
        let gone = 0; for i in 0..this.thrown + if this.phase == "slide" || this.phase == "rest" { 1 } else { 0 } { if (if i % 2 == 0 { this.first } else { 3 - this.first }) == side { gone += 1; } }
        let all = this.round_goos();
        for i in 0..all { let x = if side == 1 { 0.17 + i * 0.045 } else { 0.83 - i * 0.045 }; oval(x - 0.017, 0.147, 0.034, 0.034, if i < all - gone { this.vs_look(side).color } else { "#10224a60" }); if side == 2 && i < all - gone { plain_oval(x - 0.006, 0.158, 0.012, 0.012, "light"); } }
    }
    draw_hold(spot_named(this.spots(), "hold") ?? #{ x: 0.02, y: 0.17, w: 0.11, h: 0.11 });
    if this.vs_arena().windy != () && this.phase != "count" { let far = abs(this.wind) / this.vs_arena().windy; rect(0.365, 0.14, 0.27, 0.07, 0.035, "shade"); sign("arrow", 0.378, 0.149, 0.052, 0.052, "star", if this.wind > 0.0 { 0 } else { 180 }); text_left(if far > 0.75 { "Strong" } else if far > 0.5 { "Fresh" } else { "Light" }, 0.45, 0.177, 0.042, "light"); }
    this.draw_small_map();
    if this.talking() { return; }
    let look = this.vs_look(this.turn);
    if this.phase == "ready" && this.thrown == 0 {
        let words = if this.round > 2 { "Two more each" } else { "Round " + this.round + " of 2" };
        rect(0.14, high * 0.4, 0.72, 0.24, 0.07, "shade");
        text(words, 0.5, high * 0.4 + 0.085, 0.085, "star"); text(this.vs_does(this.first, "slide first", "slides first"), 0.5, high * 0.4 + 0.175, 0.052, "light");
    } else if this.phase == "aim" && !this.computers_turn() {
        this.draw_gauge();
        if this.power <= 0.0 { hint(if this.vs_two() { look.who + ": pull back and let go" } else { "Pull back, and let go" }, high - 0.06); }
        else if this.pull == () { hint("Enter slides it", high - 0.06); }
    } else if this.phase == "aim" { hint(look.who + " takes aim", high - 0.06); if this.power > 0.0 { this.draw_gauge(); } }
    else if this.phase == "slide" && !this.computers_turn() {
        bar(this.breath / setting("breath"), 0.25, high - 0.1, 0.5, 0.05, if this.breath > 1.0 { "good" } else { "bad" });
        if !this.sweeping { hint(if this.breath <= 0.0 { "Your sweepers are worn out" } else { "Hold to sweep, left or right of it to lean" }, high - 0.17); }
    }
    if this.says != "" && (this.phase == "rest" || this.phase == "count") { let size = fits(this.says, 0.8, 0.09); let w = this.says.len() * size * 0.56 + 0.12; let g = grow("says" + this.thrown + this.phase); rect(0.5 - w / 2.0 * g, high * 0.72 - 0.075, w * g, 0.15, 0.07, "shade"); text(this.says, 0.5, high * 0.72 + 0.002, size * g, "star"); }
}

// How far it will go, with a small target where it would stop close to the middle
fn draw_gauge() {
    let y = 0.52; let h = 0.72; let x = 0.035;
    rect(x, y, 0.085, h, 0.042, "shade");
    let t = this.targets_at(this.step + 1)[0]; let need = aim_for(t[0], t[1], 0.0, 0.0).power; let front = aim_for(0.0, -7.8, 0.0, 0.0).power;
    let at = |p| y + h - 0.03 - p * (h - 0.06);
    // Too soft, near the target, and hard enough to knock
    plain_rect(x + 0.03, at.call(front), 0.025, front * (h - 0.06), "#ffffff30");
    plain_rect(x + 0.03, at.call(min(need + 0.055, 1.0)), 0.025, 0.115 * (h - 0.06), "good");
    plain_rect(x + 0.03, at.call(1.0), 0.025, max(1.0 - need - 0.055, 0.0) * (h - 0.06), "#ff8f4a90");
    let mid = at.call(need);
    oval(x + 0.017, mid - 0.025, 0.05, 0.05, "light"); plain_oval(x + 0.027, mid - 0.015, 0.03, 0.03, this.vs_arena().core); plain_oval(x + 0.036, mid - 0.006, 0.012, 0.012, "light");
    let now = at.call(this.power);
    sign("arrow", x + 0.085, now - 0.04, 0.08, 0.08, "star", 180);
}

// The target from above, since it's far away
fn draw_small_map() {
    if this.phase == "count" || this.phase == "rest" { return; }
    let a = this.vs_arena(); let x = 0.755; let y = 0.205; let w = 0.215; let h = 0.335; let s = w / 5.4;
    let px = |v| x + w / 2.0 + v * s; let pz = |v| y + h - 0.012 + (v + 9.6) * s;
    rect(x - 0.012, y - 0.012, w + 0.024, h + 0.024, 0.03, "shade"); plain_rect(x, y, w, h, a.ice);
    let targets = this.targets_at(this.step + 1);
    for t in targets { for r in [[1.9, a.ring], [1.45, "#ffffff"], [0.95, a.core], [0.47, "#ffffff"], [0.18, a.ring]] { let q = r[0] * t[2] * s; plain_oval(px.call(t[0]) - q, pz.call(t[1]) - q, q * 2.0, q * 2.0, r[1]); } }
    if a.moves != () && this.thrown < this.round_goos() * 2 - 1 { let t = this.targets_at(this.step + 2)[0]; let q = 1.9 * s; ring(px.call(t[0]) - q, pz.call(t[1]) - q, q * 2.0, q * 2.0, 0.005, a.ring); }
    for p in a.pools ?? [] { let q = p[2] * s; if p[1] < -9.8 { plain_oval(px.call(p[0]) - q, pz.call(p[1]) - q, q * 2.0, q * 2.0, "#1469a8"); } }
    for p in a.patches ?? [] { if p[1] < -10.6 { plain_oval(px.call(p[0]) - p[2] * s, pz.call(p[1]) - p[3] * s, p[2] * 2.0 * s, p[3] * 2.0 * s, "#d98324"); } }
    for p in a.posts ?? [] { let q = p[2] * 0.6 * s; plain_oval(px.call(p[0]) - q, pz.call(p[1]) - q, q * 2.0, q * 2.0, a.color); }
    for g in this.goos { if g.z < -9.7 && g.z > -17.6 { let q = 0.34 * s; oval(px.call(g.x) - q, pz.call(g.z) - q, q * 2.0, q * 2.0, this.vs_look(g.side).color); if g.side == 2 { plain_oval(px.call(g.x) - 0.004, pz.call(g.z) - 0.004, 0.008, 0.008, "light"); } } }
    // Where the arrows point
    if this.phase == "aim" && !this.computers_turn() && this.power > 0.0 { let k = tan(this.aim); line(px.call(k * 9.8), pz.call(-9.8), px.call(k * 16.8), pz.call(-16.8), 0.006, "#1f2b4d90"); }
}
