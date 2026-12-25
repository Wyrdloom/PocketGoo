// Goo Duel. The board is 5 squares across and 7 deep, and a place is [row, column] from the far left. Side 1 is you, or blue, at the
// near end, and side 2 the rival, or red, at the far one. An arena's `rows` are its far three rows and the middle one, and the near
// ones are the same turned half around, so neither side has an advantage:
// . floor, # a wall, w a pool (nobody steps in, only leaps over), i ice (a step slides on), u d l r a belt that carries whoever ends on
// it, / and \ a mirror that turns a jet, 1 2 3 a sprinkler that goes off with that move, and h where a heart lies.
//
// A move is [what, which way], with ways 0 up, 1 right, 2 down, 3 left: step, leap, jet, ring, and shield. Each but step can be used
// once a round. A round is three moves from each side, chosen in secret and played at the same time by beat(), which treats both alike.
//
// `phase` is plan (side `turn` chooses), pass (the phone goes to `turn`), wait (the goo still thinks), show (beat `beat` plays, `t`
// seconds in), or done. The goo's moves are chosen from the board at the start of a round, before yours: `mind` never has them.

const WAYS = [[-1, 0], [0, 1], [1, 0], [0, -1]];

fn versus() { #{ title: "Goo Duel", cup: "The Splash Cup", cup_says: "Eight courts and a story", solo_says: "Any court, three goos", two_says: "Choose in secret", pick: "Choose a court", two_tips: "Choose your moves, then pass the phone. No peeking!" } }

fn start(puzzle) {
    let game = #{ v: 1, vs: new_versus(), talk: [], said: 0, told: [], phase: "done", world: (), plans: [[], []], turn: 1, choice: "step", round: 1, beat: 0, t: 0.0, now: (), mind: (), played: 0, heard: 0, time: 0.0 };
    game.world = new_world(0);
    game
}
fn new_world(arena) { #{ at: [[6, 2], [0, 2]], hearts: [3, 3], gift: true, tide: false } }

/* ---- The rules ---- */

fn turned(k) { switch k { "u" => "d", "d" => "u", "l" => "r", "r" => "l", _ => k } }
fn rows_of(n) {
    let half = content("arenas")[n].rows; let all = half;
    for i in 1..4 { let row = half[3 - i]; let back = ""; for k in 0..5 { back += turned(row.sub_string(4 - k, 1)); } all.push(back); }
    all
}
fn tile(rows, r, c) { if r < 0 || c < 0 || r > 6 || c > 4 { "#" } else { rows[r].sub_string(c, 1) } }
fn can_stand(rows, r, c) { !["#", "w", "/", "\\"].contains(tile(rows, r, c)) }

// Where a step or a leap ends, with nobody in the way
fn landing(rows, at, move_) {
    let d = [[-1, 0], [0, 1], [1, 0], [0, -1]][move_[1]];
    let r = at[0] + d[0]; let c = at[1] + d[1];
    if move_[0] == "leap" {
        if can_stand(rows, r + d[0], c + d[1]) { return [r + d[0], c + d[1]]; }
        return if can_stand(rows, r, c) { [r, c] } else { at };
    }
    if !can_stand(rows, r, c) { return at; }
    while tile(rows, r, c) == "i" && can_stand(rows, r + d[0], c + d[1]) { r += d[0]; c += d[1]; }
    [r, c]
}
// The squares a jet goes over, around mirrors, until a wall or `other`
fn jet_path(rows, at, way, other) {
    let path = []; let r = at[0]; let c = at[1];
    for k in 0..14 {
        let d = [[-1, 0], [0, 1], [1, 0], [0, -1]][way]; r += d[0]; c += d[1];
        let t = tile(rows, r, c);
        if t == "#" { break; }
        path.push([r, c]);
        if [r, c] == other || [r, c] == at { break; }
        if t == "/" { way = [1, 0, 3, 2][way]; } else if t == "\\" { way = [3, 2, 1, 0][way]; }
    }
    path
}

// One move from each side at once, `n` from 0 to 2. Gives the world after it, and what there is to see
fn beat(rows, world, moves, n) {
    let from = world.at; let hearts = world.hearts; let hurt = [false, false]; let shield = [moves[0][0] == "shield", moves[1][0] == "shield"];
    // They step and leap. Whoever wants the same square, or the other's, bumps and stays
    let to = [from[0], from[1]];
    for s in 0..2 { if moves[s][0] == "step" || moves[s][0] == "leap" { to[s] = landing(rows, from[s], moves[s]); } }
    let bump = false;
    if to[0] == to[1] || (to[0] == from[1] && to[1] == from[0]) { to = [from[0], from[1]]; bump = true; }
    // They splash, from where they are now
    let jets = [(), ()]; let rings = [false, false]; let back = [false, false]; let push = [to[0], to[1]]; let wet = [false, false];
    for s in 0..2 {
        let o = 1 - s;
        if moves[s][0] == "jet" {
            let path = jet_path(rows, to[s], moves[s][1], to[o]); jets[s] = path;
            if path.len() > 0 && path[path.len() - 1] == to[o] { if shield[o] { hurt[s] = true; back[s] = true; } else { hurt[o] = true; } }
        } else if moves[s][0] == "ring" {
            rings[s] = true;
            let dr = to[o][0] - to[s][0]; let dc = to[o][1] - to[s][1];
            if abs(dr) <= 1 && abs(dc) <= 1 {
                if !shield[o] { hurt[o] = true; }
                // A shield doesn't stop the push
                let r = to[o][0] + dr; let c = to[o][1] + dc;
                if can_stand(rows, r, c) { push[o] = [r, c]; } else if tile(rows, r, c) == "w" { wet[o] = true; hurt[o] = true; }
            }
        }
    }
    // Belts carry them, and sprinklers go off
    let ends = [push[0], push[1]];
    for s in 0..2 { let k = "urdl".index_of(tile(rows, push[s][0], push[s][1])); if k >= 0 { let d = [[-1, 0], [0, 1], [1, 0], [0, -1]][k]; if can_stand(rows, push[s][0] + d[0], push[s][1] + d[1]) { ends[s] = [push[s][0] + d[0], push[s][1] + d[1]]; } } }
    if ends[0] == ends[1] || (ends[0] == push[1] && ends[1] == push[0]) { ends = [push[0], push[1]]; }
    // Late in a match, the tide comes over the edge of the court with the third move
    let rain = [false, false]; let got = 0; let tide = world.tide == true && n == 2; let gift = world.gift;
    for s in 0..2 {
        let t = tile(rows, ends[s][0], ends[s][1]);
        if (t == "" + (n + 1) || (tide && at_edge(ends[s]))) && !shield[s] { hurt[s] = true; rain[s] = true; }
        if t == "h" && gift { got = s + 1; gift = false; }
    }
    for s in 0..2 { if hurt[s] { hearts[s] -= 1; } }
    if got > 0 && hearts[got - 1] > 0 { hearts[got - 1] = min(hearts[got - 1] + 1, 3); }
    #{ world: #{ at: ends, hearts: hearts, gift: gift, tide: world.tide == true }, from: from, to: to, push: push, bump: bump, jets: jets, rings: rings, back: back, shield: shield, hurt: hurt, wet: wet, rain: rain, got: got }
}
fn at_edge(at) { at[0] == 0 || at[0] == 6 || at[1] == 0 || at[1] == 4 }
// Only the world after three moves
fn play_out(rows, world, a, b) { for n in 0..3 { world = beat(rows, world, [a[n], b[n]], n).world; if world.hearts[0] <= 0 || world.hearts[1] <= 0 { break; } } world }

/* ---- A match ---- */

fn match_begins() { this.world = new_world(this.vs.arena); this.round = 1; this.played = 0; this.round_begins(); }
fn arena_rows() { if this.rows == () || this.rows[0] != this.vs.arena { this.rows = [this.vs.arena, rows_of(this.vs.arena)]; } this.rows[1] }
fn round_begins() {
    this.plans = [[], []]; this.turn = 1; this.choice = "step"; this.beat = 0; this.t = 0.0; this.now = ();
    if this.round % 2 == 1 { this.world.gift = true; }
    this.world.tide = this.round >= 4;
    this.phase = if this.vs_two() && this.round > 1 { "pass" } else { "plan" };
    this.hand = ();
    if !this.vs_two() { this.mind = new_mind(this.arena_rows(), this.world, this.vs_foe()); }
}
fn lock_in() {
    if this.phase != "plan" || this.plans[this.turn - 1].len() < 3 { return false; }
    sound("go");
    if this.vs_two() && this.turn == 1 { this.turn = 2; this.phase = "pass"; this.choice = "step"; return true; }
    this.phase = if this.vs_two() || this.mind.done { "show" } else { "wait" };
    if this.phase == "show" { this.show_begins(); }
    true
}
fn show_begins() { if !this.vs_two() { this.plans[1] = this.mind.plan; } this.phase = "show"; this.beat = 0; this.t = 0.0; this.heard = 0; this.now = beat(this.arena_rows(), this.world, [this.plans[0][0], this.plans[1][0]], 0); }

// Where a side is after the moves it has chosen, if nobody gets in its way
fn ghost() { let at = this.world.at[this.turn - 1]; let rows = this.arena_rows(); let n = 0; for m in this.plans[this.turn - 1] { at = beat(rows, #{ at: [at, [-9, -9]], hearts: [9, 9], gift: false }, [m, ["rest", 0]], n).world.at[0]; n += 1; } at }
fn may(what) { let all = this.plans[this.turn - 1]; if all.len() >= 3 { return false; } what == "step" || !all.some(|m| m[0] == what) }
fn add(what, way) {
    if !this.may(what) { sound("bump"); return false; }
    this.plans[this.turn - 1].push([what, way]); sound("card"); this.played += 1;
    if !this.may(this.choice) || what != "step" { this.choice = "step"; }
    true
}

fn on_frame(seconds) {
    this.time += seconds;
    // A demo leaves whatever was going on, and the shared code starts its own matches, against the hardest goo
    if demo() && this.demoing != true { this.demoing = true; this.vs.screen = "menu"; this.talk = []; }
    if this.vs_frame(seconds) { return true; }
    if !this.vs_two() && this.mind != () && !this.mind.done { this.think(40); }
    if this.phase == "wait" && this.mind.done { this.show_begins(); }
    if demo() && this.phase == "plan" { this.demo_moves(seconds); }
    if this.phase == "show" {
        this.t += seconds;
        let e = this.now; let cues = [];
        // What's heard, in its time
        if this.heard == 0 && this.t > 0.35 { this.heard = 1; for s in 0..2 { switch this.plans[s][this.beat][0] { "step" => sound("step"), "leap" => sound("leap"), "shield" => sound("shield"), _ => {} } } if e.bump { sound("bump"); } }
        if this.heard == 1 && this.t > 0.95 { this.heard = 2; if e.jets[0] != () || e.jets[1] != () { sound("jet"); } if e.rings[0] || e.rings[1] { sound("ring"); shake(0.15); } }
        if this.heard == 2 && this.t > 1.25 { this.heard = 3; if e.back[0] || e.back[1] { sound("shield"); } if e.hurt[0] || e.hurt[1] { sound("hurt"); if e.hurt[1] || this.vs_two() { sound("cheer"); } } if e.got > 0 { sound("heart"); } }
        if this.t >= 1.95 {
            this.world = e.world; this.t = 0.0; this.heard = 0; this.beat += 1;
            let h = this.world.hearts;
            if h[0] <= 0 || h[1] <= 0 || (this.beat == 3 && this.round >= 8) { this.finish(); }
            else if this.beat == 3 { this.round += 1; this.round_begins(); }
            else { this.now = beat(this.arena_rows(), this.world, [this.plans[0][this.beat], this.plans[1][this.beat]], this.beat); }
        }
    }
    true
}
fn finish() {
    let h = this.world.hearts; this.phase = "done"; this.now = ();
    let side = if h[0] > h[1] { 1 } else if h[1] > h[0] { 2 } else { 0 };
    let left = max(max(h[0], h[1]), 0);
    sound(if side == 1 || (side == 2 && this.vs_two()) { "win" } else { "lose" });
    this.match_over(side, max(left, 1), if side == 0 { "Both just as wet" } else { "" + left + if left == 1 { " heart" } else { " hearts" } + " left, in " + this.round + if this.round == 1 { " round" } else { " rounds" } });
}

/* ---- The goo's own choice ---- */
// It makes up some plans for itself and some for the other side, only from the board that both can see, plays them out against each
// other in its head, and takes the one that does best on average. All of its luck is drawn here, before anything is chosen, so
// nothing the other side does while choosing can change it.

fn new_mind(rows, world, foe) {
    let mine = []; let yours = [];
    for i in 0..foe.plans { mine.push(some_plan(rows, world.at[1])); }
    for i in 0..foe.guesses { yours.push(some_plan(rows, world.at[0])); }
    #{ rows: rows, world: world, mine: mine, yours: yours, worth: mine.map(|p| 0.0), good: yours.map(|p| 0.0), keep: foe.keeps, i: 0, sift: foe.keeps < foe.guesses, slip: random() < foe.slips, any: (random() * mine.len()).to_int(), done: false, plan: () }
}
fn some_plan(rows, at) {
    let plan = []; let left = ["leap", "jet", "jet", "ring", "shield"];
    for n in 0..3 {
        let what = if random() < 0.42 || left.len() == 0 { "step" } else { left[(random() * left.len()).to_int()] };
        left = left.filter(|w| w != what);
        let way = (random() * 4.0).to_int(); let m = [what, way];
        if what == "step" || what == "leap" { for k in 0..4 { m = [what, (way + k) % 4]; if landing(rows, at, m) != at { break; } } at = landing(rows, at, m); }
        plan.push(m);
    }
    plan
}
// How well a world is for side 2
fn worth_of(w) {
    let a = w.hearts[1]; let b = w.hearts[0];
    let good = (a - b) * 10.0; if b <= 0 && a > 0 { good += 25.0; } if a <= 0 && b > 0 { good -= 25.0; }
    // (The middle has more ways out)
    good + (abs(w.at[0][0] - 3) + abs(w.at[0][1] - 2) - abs(w.at[1][0] - 3) - abs(w.at[1][1] - 2)) * 0.3
}
fn think(budget) {
    let m = this.mind;
    while budget > 0 && !m.done {
        budget -= 1;
        if m.sift {
            // First, which of the other side's plans are good ones, against a few of its own
            let few = min(6, m.mine.len()); let g = m.i / few;
            if g >= m.yours.len() {
                let best = [];
                for k in 0..m.keep { let top = 0; for j in 1..m.good.len() { if m.good[j] > m.good[top] { top = j; } } best.push(m.yours[top]); m.good[top] = -999999.0; }
                m.yours = best; m.sift = false; m.i = 0; continue;
            }
            m.good[g] -= worth_of(play_out(m.rows, m.world, m.yours[g], m.mine[m.i % few])); m.i += 1;
        } else {
            let k = m.i / m.yours.len();
            if k >= m.mine.len() {
                let top = 0; for j in 1..m.worth.len() { if m.worth[j] > m.worth[top] { top = j; } }
                m.plan = m.mine[if m.slip { m.any } else { top }]; m.done = true; break;
            }
            m.worth[k] += worth_of(play_out(m.rows, m.world, m.yours[m.i % m.yours.len()], m.mine[k])); m.i += 1;
        }
    }
    this.mind = m;
}

/* ---- A demo ---- */
// Blue's moves are chosen as a goo's are, from the board at the start of the round turned half around, and then put in one at a
// time, as a person would
fn demo_moves(seconds) {
    if this.hand == () {
        let w = this.world; let turn = |at| [6 - at[0], 4 - at[1]];
        let world = #{ at: [turn.call(w.at[1]), turn.call(w.at[0])], hearts: [w.hearts[1], w.hearts[0]], gift: w.gift, tide: w.tide };
        this.hand = #{ mind: new_mind(this.arena_rows(), world, this.vs_foe()), wait: 1.2 };
    }
    if !this.hand.mind.done {
        if !this.mind.done { return; }
        let red = this.mind; this.mind = this.hand.mind; this.think(40); this.hand.mind = this.mind; this.mind = red;
        return;
    }
    this.hand.wait -= seconds;
    if this.hand.wait > 0.0 { return; }
    this.hand.wait = 0.65;
    let n = this.plans[0].len();
    if n == 3 { this.lock_in(); return; }
    let m = this.hand.mind.plan[n];
    if m[0] == "ring" || m[0] == "shield" || this.choice != m[0] { this.choose(m[0]); }
    else { this.add(m[0], (m[1] + 2) % 4); }
}

/* ---- Presses and keys ---- */

fn tricks() { [["step", "arrow", "Step"], ["leap", "bolt", "Leap"], ["jet", "drop", "Jet"], ["ring", "sun", "Splash"], ["shield", "shield", "Shield"]] }
fn sign_of(what) { for t in tricks() { if t[0] == what { return t[1]; } } "star" }
fn name_of(m) { let name = ""; for t in tricks() { if t[0] == m[0] { name = t[2]; } } name + if ["step", "leap", "jet"].contains(m[0]) { " " + ["up", "right", "down", "left"][m[1]] } else { "" } }
fn hold_spot() { #{ id: "hold", x: 0.02, y: 0.215, w: 0.1, h: 0.1, label: "Stop for a moment" } }

// Where a trick can go from where the side will be: [way, the square to press]
fn choices() {
    let rows = this.arena_rows(); let at = this.ghost(); let all = [];
    if !this.may(this.choice) || ["ring", "shield"].contains(this.choice) { return all; }
    for way in 0..4 {
        if this.choice == "jet" { let path = jet_path(rows, at, way, [-9, -9]); if path.len() > 0 { all.push([way, path[0]]); } }
        else { let to = landing(rows, at, [this.choice, way]); if to != at { all.push([way, to]); } }
    }
    all
}
fn spots() {
    if this.vs_away() { return this.vs_spots(); }
    if this.phase == "pass" { return [pass_spot(this.vs_look(this.turn)), this.hold_spot()]; }
    let all = [this.hold_spot()];
    if this.phase != "plan" { return all; }
    look();
    for c in this.choices() { let p = on_screen(sx(c[1][1]), 0.0, sz(c[1][0])); all.push(#{ id: "way" + c[0], x: p.x - 0.075, y: p.y - 0.058, w: 0.15, h: 0.116, label: name_of([this.choice, c[0]]) }); }
    let k = 0; for t in tricks() { all.push(#{ id: "do " + t[0], x: 0.025 + k * 0.192, y: 1.265, w: 0.182, h: 0.2, label: t[2], button: true }); k += 1; }
    let n = this.plans[this.turn - 1].len();
    if n > 0 { all.push(#{ id: "undo", x: 0.025, y: 1.105, w: 0.17, h: 0.13, label: "Take back the last move" }); }
    if n == 3 { all.push(#{ id: "go", x: 0.74, y: 1.105, w: 0.235, h: 0.13, label: "Go" }); }
    all
}
fn on_spot(id) {
    if this.vs_spot(id) { return true; }
    if this.phase == "pass" && id == "ready" { sound("tap"); this.phase = "plan"; return true; }
    if this.phase != "plan" { return false; }
    if id == "go" { return this.lock_in(); }
    if id == "undo" { this.plans[this.turn - 1].pop(); sound("back"); return true; }
    if id.starts_with("way") { return this.add(this.choice, parse_int(id.sub_string(3))); }
    if id.starts_with("do ") { this.choose(id.sub_string(3)); return true; }
    false
}
fn choose(what) {
    if !this.may(what) { sound("bump"); return; }
    // A splash and a shield go no way, so they're chosen at once
    if what == "ring" || what == "shield" { this.add(what, 0); } else { sound("tap"); this.choice = what; }
}
fn on_key(key) {
    if this.vs_key(key) { return true; }
    if this.vs_away() { return false; }
    let k = if key.starts_with("2:") { key.sub_string(2) } else { key };
    if this.phase == "pass" { if k == "Enter" || k == " " { return this.on_spot("ready"); } return false; }
    if this.phase != "plan" { return is_steering(k); }
    let way = ["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft"].index_of(k); if way < 0 { way = ["w", "d", "s", "a"].index_of(k); }
    if way >= 0 { if this.choices().some(|c| c[0] == way) { return this.add(this.choice, way); } sound("bump"); return true; }
    if "12345".contains(k) { this.choose(tricks()[parse_int(k) - 1][0]); return true; }
    if k == "n" {
        // The next trick that's still there
        let names = tricks().map(|t| t[0]); let i = names.index_of(this.choice);
        for j in 1..5 { let what = names[(i + j) % 5]; if this.may(what) { this.choice = what; break; } } sound("tap"); return true;
    }
    if k == "u" || k == "Backspace" { if this.plans[this.turn - 1].len() > 0 { return this.on_spot("undo"); } return true; }
    if k == "Enter" || k == " " { if this.plans[this.turn - 1].len() == 3 { return this.lock_in(); } if ["ring", "shield"].contains(this.choice) { this.choose(this.choice); return true; } sound("bump"); return true; }
    false
}
fn finished() { false }
fn status() { "" }

/* ---- Drawing ---- */

fn sx(c) { c - 2.0 }
fn sz(r) { r - 3.0 }
fn look() { camera(0, 15.0, 9.55, 0, 0, 1.72, 27.2); }

fn make_court(n) {
    if !model("court" + n) { return; }
    let a = content("arenas")[n]; let rows = rows_of(n); let edge = mix(a.block, "#ffffff", 0.3);
    solid_block(#{ x: 0, y: -1.6, z: 0, w: 40, h: 1, d: 44, color: a.ground, look: a.look });
    solid_block(#{ x: 0, y: -0.62, z: 0, w: 5.7, h: 1.1, d: 7.7, round: 0.22, color: a.block }); solid_block(#{ x: 0, y: -0.14, z: 0, w: 5.42, h: 0.2, d: 7.42, round: 0.09, color: edge });
    for r in 0..7 { for c in 0..5 {
        let t = tile(rows, r, c); let x = sx(c); let z = sz(r); let floor = if (r + c) % 2 == 0 { mix(a.floor, "#ffffff", 0.3) } else { a.floor };
        switch t {
            "w" => { put_box(x, -0.045, z, 0.98, 0.05, 0.98, edge, 0.02); solid_block(#{ x: x, y: -0.01, z: z, w: 0.84, h: 0.06, d: 0.84, round: 0.03, color: "#2f9fe8", look: "water" }); }
            "i" => { put_box(x, -0.03, z, 0.97, 0.1, 0.97, "#a4e2ff", 0.04); for k in 0..2 { solid_block(#{ x: x - 0.12 + k * 0.22, y: 0.021, z: z + 0.04 - k * 0.08, w: 0.035, h: 0.004, d: 0.42, turn: 30, color: "#ffffff" }); } }
            _ => put_box(x, -0.03, z, 0.97, 0.1, 0.97, floor, 0.04)
        }
        switch t {
            "#" => { put_box(x, 0.24, z, 0.86, 0.6, 0.86, a.block, 0.12); put_box(x, 0.54, z, 0.6, 0.05, 0.6, edge, 0.05); }
            "/" | "\\" => { let turn = if t == "/" { 45 } else { -45 }; solid_block(#{ x: x, y: 0.28, z: z, w: 1.02, h: 0.56, d: 0.16, turn: turn, round: 0.05, color: "#c88a2e" }); solid_block(#{ x: x, y: 0.3, z: z, w: 0.88, h: 0.42, d: 0.2, turn: turn, round: 0.03, color: "#e4f6ff" }); }
            "1" | "2" | "3" => { put_can(x, 0.035, z, 0.7, 0.05, "#3c5a86"); let k = parse_int(t); for i in 0..k { let an = i * 6.283 / k; let far = if k == 1 { 0.0 } else { 0.16 }; put_can(x + sin(an) * far, 0.07, z - cos(an) * far, 0.17, 0.05, "#ffffff"); } }
            _ => {}
        }
    } }
    // What stands around
    for i in 0..18 {
        let turn = if i % 2 == 0 { 1.0 } else { -1.0 }; let k = i / 2; let s = 0.6 + luck(k * 7 + n) * 0.5; let x = turn * (5.4 + luck(k * 3 + n * 5) * 1.0); let z = turn * (-4.4 + k * 1.05);
        switch a.around {
            "trees" => solid_tree(#{ x: x, y: -1.1, z: z, w: 1.3 * s, h: 1.6 * s, color: "leaves", trunk: "wood", seed: i + n * 30 }),
            "pines" => solid_tree(#{ x: x, y: -1.1, z: z, w: 1.1 * s, h: 1.9 * s, kind: "pine", color: "#3f8f6a", trunk: "wood", seed: i + n * 30 }),
            "crystals" => grow_crystals(x, -1.1, z, 0.9 * s, if k % 2 == 0 { "#a77bff" } else { "#5fd8ff" }, "glow"),
            "caps" => grow_toadstool(x, -1.1, z, 0.9 * s, if k % 2 == 0 { "#ff7f9f" } else { "#ffb84a" }),
            _ => solid_ball(#{ x: x, y: -1.0, z: z, w: 1.0 * s, h: 0.7 * s, d: 0.9 * s, color: a.ground, look: "rock" })
        }
    }
    end_model();
}

// Those who watch, on benches on both sides of the court. They know no more than what's shown, so they give no plan away
fn draw_crowd(a) {
    let two = this.vs_two(); let glad = 0.0; let sad = false;
    if this.vs.screen == "over" { glad = if this.vs.winner == 1 || two { 1.0 } else { 0.2 }; }
    else if this.phase == "show" && this.t > 1.05 { let hurt = this.now.hurt; if hurt[1] || two && hurt[0] { glad = 1.0; } else if hurt[0] { sad = true; } }
    for s in [-1, 1] { draw_stand(#{ x: s * 3.4, y: -1.1, z: 0.2, turn: -s * 90, seats: 8, rows: 2, size: 0.74, color: mix(a.block, "#ffffff", 0.35), glad: glad, sad: sad, key: this.vs.arena * 2 + (s + 1) / 2 }); }
}

// A smooth part from 0 to 1, between two moments
fn part(t, from, to) { let p = limit((t - from) / (to - from), 0.0, 1.0); p * p * (3.0 - 2.0 * p) }
fn between(a, b, p) { [a[0] + (b[0] - a[0]) * p, a[1] + (b[1] - a[1]) * p] }

fn draw_side(s) {
    let look = this.vs_look(s + 1); let w = this.world; let at = [w.at[s][0] * 1.0, w.at[s][1] * 1.0]; let up = 0.0; let mood = "happy"; let shaken = 0.0;
    if this.phase == "show" {
        let e = this.now; let t = this.t; let m = this.plans[s][this.beat];
        let p = part(t, 0.3, 0.75); at = between(e.from[s], e.to[s], p);
        if m[0] == "leap" { up = sin(p * 3.1416) * 0.9; } else if m[0] == "step" { up = abs(sin(p * 3.1416)) * 0.22; }
        // They meant to go to the same square, and bounce off each other
        if e.bump && (m[0] == "step" || m[0] == "leap") { let d = [[-1, 0], [0, 1], [1, 0], [0, -1]][m[1]]; let by = sin(part(t, 0.3, 0.75) * 3.1416) * 0.42; at = [e.from[s][0] + d[0] * by, e.from[s][1] + d[1] * by]; }
        if e.push[s] != e.to[s] { let q = part(t, 1.05, 1.35); at = between(at, e.push[s], q); up += sin(q * 3.1416) * 0.4; }
        if e.world.at[s] != e.push[s] { at = between(at, e.world.at[s], part(t, 1.4, 1.75)); }
        if e.hurt[s] && t > 1.05 { mood = "dizzy"; shaken = sin(t * 40.0) * 0.06 * max(1.7 - t, 0.0); } else if e.hurt[1 - s] && t > 1.05 { mood = "joy"; } else if m[0] == "jet" && t > 0.7 && t < 1.2 { mood = "surprised"; }
        if e.shield[s] && t > 0.3 { let q = part(t, 0.3, 0.55) * (1.0 - part(t, 1.6, 1.9)); if q > 0.02 { solid_ball(#{ x: sx(at[1]), y: 0.42, z: sz(at[0]), size: 1.25 * q, color: fade("#8fe4ff", 0.42), look: "jelly" }); } }
        if e.rings[s] { let q = limit((t - 0.9) / 0.5, 0.0, 1.0); if q > 0.0 && q < 1.0 { for k in 0..16 { let an = k * 0.3927; let far = 0.4 + q * 1.15; put_ball(sx(at[1]) + sin(an) * far, 0.12 + sin(q * 3.1416) * 0.55, sz(at[0]) + cos(an) * far, 0.3 * (1.0 - q * 0.6), if k % 2 == 0 { look.color } else { mix(look.color, "#ffffff", 0.5) }); } } }
        if e.jets[s] != () {
            // A row of drops runs along its way, and back again off a shield
            let path = [e.to[s]]; for q in e.jets[s] { path.push(q); } if e.back[s] { let n = path.len(); for k in 1..n { path.push(path[n - 1 - k]); } }
            let head = (t - 0.85) / 0.5 * path.len();
            for k in 0..14 { let far = head - k * 0.22; if far < 0.0 || far > path.len() - 1.0 || head > path.len() + 3.0 { continue; } let i = min(far.to_int(), path.len() - 2); let q = between(path[i], path[i + 1], far - i); put_ball(sx(q[1]), 0.36 + sin(k * 1.7) * 0.05, sz(q[0]), 0.34 - k * 0.014, if k % 2 == 0 { look.color } else { mix(look.color, "#ffffff", 0.45) }); }
        }
        if (e.hurt[s] || e.wet[s]) && t > 1.05 && t < 1.55 { let q = (t - 1.05) / 0.5; for k in 0..10 { let an = k * 0.6283; put_ball(sx(at[1]) + sin(an) * q * 0.7, 0.5 + sin(q * 3.1416) * 0.6, sz(at[0]) + cos(an) * q * 0.7, 0.16 * (1.0 - q * 0.5), "#8fdcff"); } }
    } else if this.phase == "done" { let h = w.hearts; mood = if h[s] > h[1 - s] { "joy" } else if h[s] < h[1 - s] { "sad" } else { "happy" }; }
    solid_goo(#{ name: "fencer " + s, x: sx(at[1]) + shaken, y: 0.02 + up, z: sz(at[0]), size: 0.82, color: look.color, eyes: look.eyes, wears: look.wears, mood: mood, turn: if s == 0 { 12 } else { -12 }, tilt: -34 });
}

fn draw_card_of(m, x, y, w, h, color, hidden) {
    rect(x, y, w, h, 0.028, if m == () || hidden { "#ffffff24" } else { "#ffffff" });
    if m == () { return; }
    if hidden { text("?", x + w / 2.0, y + h / 2.0, h * 0.6, "#ffffffb0"); return; }
    rect(x + 0.007, y + 0.007, w - 0.014, h - 0.014, 0.022, color);
    let s = min(w, h) * 0.6; let ways = ["step", "leap", "jet"].contains(m[0]); let mid = x + w / 2.0;
    if m[0] == "step" { sign("arrow", mid - s / 2.0, y + (h - s) / 2.0, s, s, "#ffffff", m[1] * 90 - 90); return; }
    if ways { let q = s * 0.86; sign(sign_of(m[0]), mid - q * 0.98, y + (h - q) / 2.0, q, q, "#ffffff"); let k = s * 0.7; sign("arrow", mid + q * 0.08, y + (h - k) / 2.0, k, k, "star", m[1] * 90 - 90); }
    else { sign(sign_of(m[0]), mid - s / 2.0, y + (h - s) / 2.0, s, s, "#ffffff"); }
}

fn draw_hearts(s, x, y) { for k in 0..3 { sign("heart", x + k * 0.062, y, 0.056, 0.056, if this.shown_hearts(s) > k { "red" } else { "#ffffff50" }); } }
fn shown_hearts(s) { if this.phase == "show" && this.t > 1.15 { this.now.world.hearts[s] } else { this.world.hearts[s] } }

fn draw() {
    let a = this.vs_arena(); let n = this.vs.arena; let high = view_height(); let rows = this.arena_rows();
    look(); sky(a.sky[0], a.sky[1]); sunlight(-0.4, 0.8, 0.35, 0.85);
    make_court(n); solid_model("court" + n, #{});
    this.draw_crowd(a);
    let playing = this.phase == "show"; let beat_now = if playing { this.beat + 1 } else { 0 };
    for r in 0..7 { for c in 0..5 {
        let t = tile(rows, r, c); let x = sx(c); let z = sz(r);
        let k = "urdl".index_of(t);
        if k >= 0 { let d = [[-1, 0], [0, 1], [1, 0], [0, -1]][k]; put_box(x, 0.025, z, 0.86, 0.03, 0.86, "#41506e", 0.01); for j in 0..3 { let q = (this.time * 0.55 + j / 3.0) % 1.0 - 0.5; for side in [-1, 1] { solid_block(#{ x: x + d[1] * q * 0.76 + side * abs(d[0]) * 0.13, y: 0.05, z: z + d[0] * q * 0.76 + side * abs(d[1]) * 0.13, w: 0.34, h: 0.02, d: 0.09, turn: side * [-40, 50, 40, -50][k], color: "#ffd23e" }); } } }
        if t == "h" && this.world.gift && !(playing && this.now.got > 0 && this.t > 1.2) { solid_can(#{ x: x, y: 0.04, z: z, w: 0.62, h: 0.03, color: fade("#ffffff", 0.7) }); let p = on_screen(x, 0.3, z); sign("heart", p.x - 0.045, p.y - 0.045 + wave(2.0, 0) * 0.006, 0.09, 0.09, "red"); }
        // A sprinkler whose move it is
        if beat_now > 0 && t == "" + beat_now && this.t > 1.0 { let q = min((this.t - 1.0) / 0.7, 1.0); for j in 0..9 { let an = j * 0.698 + r; put_ball(x + sin(an) * q * 0.42, 0.15 + sin(q * 3.1416) * 0.9, z + cos(an) * q * 0.42, 0.13, "#8fdcff"); } }
    } }
    if this.world.tide == true && this.vs.screen != "menu" {
        // The tide waits around the court, and comes in with the third move
        let q = if playing && this.beat == 2 { part(this.t, 0.95, 1.25) * (1.0 - part(this.t, 1.6, 1.95)) } else { 0.0 };
        for r in 0..7 { for c in 0..5 { if at_edge([r, c]) { solid_block(#{ x: sx(c), y: 0.03 + q * 0.12, z: sz(r), w: 0.98, h: 0.03 + q * 0.24, d: 0.98, round: 0.01, color: fade("#4fb8ff", 0.3 + q * 0.4 + wave(2.0, r + c) * 0.05) }); } } }
    }
    let planning = this.phase == "plan" && !this.vs_away();
    if planning {
        // Where the trick can go, and where the side will be
        let look = this.vs_look(this.turn); let g = this.ghost(); let from = this.world.at[this.turn - 1];
        for c in this.choices() {
            let x = sx(c[1][1]); let z = sz(c[1][0]); let by = 0.8 + wave(3.0, 0) * 0.05;
            solid_can(#{ x: x, y: 0.05, z: z, w: by, h: 0.03, color: fade("#ffd23e", 0.8) }); solid_can(#{ x: x, y: 0.06, z: z, w: by * 0.8, h: 0.03, color: fade("#ffffff", 0.55) });
            if this.choice == "jet" { for q in jet_path(rows, g, c[0], [-9, -9]) { put_ball(sx(q[1]), 0.2, sz(q[0]), 0.13, look.color); } }
        }
        if this.plans[this.turn - 1].len() > 0 { let at = from; let k = 0; for m in this.plans[this.turn - 1] { let to = beat(rows, #{ at: [at, [-9, -9]], hearts: [9, 9], gift: false }, [m, ["rest", 0]], k).world.at[0]; for j in 1..5 { put_ball(sx(at[1] + (to[1] - at[1]) * j / 5.0), 0.12, sz(at[0] + (to[0] - at[0]) * j / 5.0), 0.11, look.color); } at = to; k += 1; } }
        if g != from { solid_goo(#{ name: "ghost", x: sx(g[1]), y: 0.02, z: sz(g[0]), size: 0.6, color: mix(look.color, "#ffffff", 0.5), eyes: look.eyes, mood: "happy", clear: 1.0, turn: 12, tilt: -34 }); }
    }
    this.draw_side(1); this.draw_side(0);
    if this.vs.screen == "menu" || this.vs.screen == "pick" || this.vs.screen == "map" { this.draw_vs(); return; }
    this.draw_panel(planning);
    this.draw_vs();
}

fn draw_panel(planning) {
    let high = view_height(); let two = this.vs_two();
    this.draw_vs_sides(0.03, ["", ""], if this.phase == "plan" || this.phase == "pass" { this.turn } else { 0 });
    this.draw_hearts(0, 0.09, 0.145); this.draw_hearts(1, 0.72, 0.145);
    if this.vs.screen == "over" { return; }
    let words = if this.round >= 8 { "Last round" } else { "Round " + this.round }; rect(0.39, 0.146, 0.22, 0.06, 0.03, "shade"); text(words, 0.5, 0.177, 0.036, "light");
    draw_hold(this.hold_spot());
    if this.talking() { return; }
    if this.phase == "pass" { draw_pass(this.vs_look(this.turn)); return; }
    rect(-1.6, 1.085, 4.2, high, 0.05, "shade");
    if this.phase == "plan" {
        let look = this.vs_look(this.turn); let plan = this.plans[this.turn - 1];
        for k in 0..3 { let on = k == plan.len(); let x = 0.215 + k * 0.173; draw_card_of(if k < plan.len() { plan[k] } else { () }, x, 1.105, 0.163, 0.13, look.color, false); if on { frame(x, 1.105, 0.163, 0.13, 0.028, 0.007, "star"); } if k >= plan.len() { text("" + (k + 1), x + 0.0815, 1.172, 0.06, "#ffffff70"); } }
        for b in this.spots() {
            if b.id == "undo" { rect(b.x, b.y, b.w, b.h, 0.045, "off"); text("Undo", b.x + b.w / 2.0, b.y + b.h / 2.0 + 0.002, 0.046, "light"); }
            if b.id == "go" { draw_button(b, "Go!", "good", true); }
            if b.id.starts_with("do ") {
                let what = b.id.sub_string(3); let can = this.may(what); let on = this.choice == what && can;
                rect(b.x, b.y, b.w, b.h, 0.04, if on { "star" } else { "#ffffff2c" }); rect(b.x + 0.008, b.y + 0.008, b.w - 0.016, b.h - 0.016, 0.033, if can { mix("night", look.color, if on { 0.75 } else { 0.35 }) } else { "#ffffff14" });
                sign(sign_of(what), b.x + 0.046, b.y + 0.026, 0.09, 0.09, if can { "light" } else { "#ffffff48" });
                let name = tricks().filter(|t| t[0] == what)[0][2]; text(name, b.x + b.w / 2.0, b.y + 0.156, 0.04, if can { "light" } else { "#ffffff60" });
            }
        }
        let n = plan.len();
        let says = if n == 3 { "Press Go when it looks right" } else if n == 2 && this.world.tide == true { "The edge floods on move 3!" } else { #{ step: "Step to a square beside " + (if demo() { "Blue" } else { "you" }), leap: "Leap two squares, over anything", jet: "Spray a straight line, any way", ring: "Splashes all around you", shield: "Sends a jet back" }[this.choice] };
        text(says, 0.5, 1.525, 0.042, "light");
    } else if this.phase == "show" || this.phase == "wait" {
        // Both sides' cards, each face down until it's played
        for s in 0..2 {
            let look = this.vs_look(s + 1); let y = 1.12 + s * 0.2;
            this.vs_goo(s + 1, "card goo" + s, 0.06, y + 0.015, 0.14, "happy");
            for k in 0..3 { let x = 0.25 + k * 0.24; let on = this.phase == "show" && k == this.beat; let hop = if on { 0.012 } else { 0.0 }; draw_card_of(if this.phase == "wait" { ["rest", 0] } else { this.plans[s][k] }, x, y - hop, 0.22, 0.17, look.color, this.phase == "wait" || k > this.beat); if on { frame(x, y - hop, 0.22, 0.17, 0.028, 0.009, "star"); } }
        }
        let says = if this.phase == "wait" { this.vs_foe().who + " is still thinking" } else { this.says_now() };
        text(says, 0.5, 1.545, fits(says, 0.9, 0.044), "light");
    }
}
// What just happened, in words
fn says_now() {
    let e = this.now;
    if this.t < 0.9 { return "Move " + (this.beat + 1) + " of 3"; }
    if e.back[0] || e.back[1] { return "The shield sends it back!"; }
    if e.hurt[0] && e.hurt[1] { return "Both are soaked!"; }
    for s in 0..2 { if e.wet[s] { return this.vs_does(s + 1, "fall into the pool!", "falls into the pool!"); } if e.rain[s] && tile(this.arena_rows(), e.world.at[s][0], e.world.at[s][1]) != "" + (this.beat + 1) { return this.vs_does(s + 1, "get caught by the tide!", "gets caught by the tide!"); } if e.rain[s] { return this.vs_does(s + 1, "stand on a sprinkler!", "stands on a sprinkler!"); } if e.hurt[s] { return this.vs_does(s + 1, "get splashed!", "gets splashed!"); } }
    if e.got > 0 { return this.vs_does(e.got, "find a heart!", "finds a heart!"); }
    if e.bump { return "Bump! They wanted the same square"; }
    "Move " + (this.beat + 1) + " of 3"
}
