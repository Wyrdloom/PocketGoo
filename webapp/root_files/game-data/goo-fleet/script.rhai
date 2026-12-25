// Goo Fleet. `fleets` has each side's boats, #{ len, row, col, down }, and `tries` what each side knows of the other's sea:
// 0 not tried, 1 a miss, 2 a hit, 3 part of a boat that's all splashed. A rival only ever looks at its own `tries`.
// `phase` is "hide" (a side hides its boats), "pass" (the screen goes to `turn`), or "play".

fn size() { 8 }

fn start(puzzle) {
    let boats = content("boats");
    #{ fleets: [hidden(boats), hidden(boats)], tries: [table(8, 8, 0), table(8, 8, 0)], phase: "hide", turn: 1, ball: (), wait: 0.0, plan: (), says: "", won: 0, over: false, quip: "", quip_left: 0.0, met: false, picked: -1 }
}

/* ---- Boats ---- */

fn cells_of(b) { let all = []; for i in 0..b.len { all.push(if b.down { [b.row + i, b.col] } else { [b.row, b.col + i] }); } all }
fn fits_in(b, others) {
    if b.row < 0 || b.col < 0 || (if b.down { b.row } else { b.col }) + b.len > size() || b.row >= size() || b.col >= size() { return false; }
    let own = cells_of(b);
    for o in others { for c in cells_of(o) { if own.contains(c) { return false; } } }
    true
}
// Boats anywhere they fit
fn hidden(lengths) {
    let all = [];
    for len in lengths {
        let b = #{ len: len, down: random(2) == 0, row: 0, col: 0 };
        loop {
            b.row = random(if b.down { size() - len + 1 } else { size() });
            b.col = random(if b.down { size() } else { size() - len + 1 });
            if fits_in(b, all) { break; }
        }
        all.push(b);
    }
    all
}
// Puts a boat as close as it fits to where it's wanted
fn move_boat(i, b) {
    let fleet = this.fleets[this.turn - 1];
    let others = fleet; others.remove(i);
    let best = (); let least = 100;
    for row in 0..size() { for col in 0..size() {
        let try_it = b; try_it.row = row; try_it.col = col;
        let far = abs(row - b.row) + abs(col - b.col);
        if far < least && fits_in(try_it, others) { least = far; best = try_it; }
    } }
    if best == () || best == fleet[i] { sound("no"); return false; }
    this.fleets[this.turn - 1][i] = best;
    sound("turn");
    true
}
fn is_down(side, b) { let t = this.tries[2 - side]; for c in cells_of(b) { if t[c[0]][c[1]] != 3 { return false; } } true }
fn afloat(side) { let n = 0; for b in this.fleets[side - 1] { if !this.is_down(side, b) { n += 1; } } n }

/* ---- Playing ---- */

fn two() { !demo() && level().rival == () }
// (A demo is against Captain Murk, the hardest, whatever level is picked, and side 1 is a goo too)
fn rival() { let n = if demo() { 2 } else { level().rival }; if n == () { () } else { content("rivals")[n] } }
fn rivals_turn() { rival() != () && this.turn == 2 }
fn side_look(side) {
    let foe = rival();
    if side == 1 { #{ who: if foe == () || demo() { "Blue" } else { "You" }, color: "blue", eyes: "round" } } else { foe ?? #{ who: "Red", color: "red", eyes: "slits", hat: "flower", hat_color: "#ffd23f" } }
}
fn ready() {
    sound("turn");
    this.picked = -1;
    if this.phase == "hide" && two() && this.turn == 1 { this.turn = 2; this.phase = "pass"; return; }
    if this.phase == "hide" { this.turn = 1; this.phase = if two() { "pass" } else { "play" }; return; }
    // (The one who looks now hides boats first, when that wasn't done)
    this.phase = if this.met { "play" } else { this.met = true; "hide" };
}
fn throw_at(row, col) {
    this.ball = #{ row: row, col: col, t: 0.0 };
    this.says = "";
    sound("throw");
}
fn land() {
    let me = this.turn - 1;
    let row = this.ball.row; let col = this.ball.col;
    this.ball = ();
    this.plan = ();
    this.wait = 1.05;
    let hit = ();
    for b in this.fleets[1 - me] { if cells_of(b).contains([row, col]) { hit = b; } }
    this.look();
    let at = on_screen(sea_x(3 - this.turn) + col - 3.5, 0.2, row - 3.5);
    let foe = side_look(3 - this.turn);
    if hit == () { this.tries[me][row][col] = 1; this.says = "Splash! Only water"; sound("miss"); burst(at.x, at.y, "foam", 10); return; }
    this.tries[me][row][col] = 2;
    burst(at.x, at.y, foe.color, 18);
    let all = true;
    for c in cells_of(hit) { if this.tries[me][c[0]][c[1]] == 0 { all = false; } }
    if !all { this.says = "A hit!"; sound(if this.rivals_turn() { "ouch" } else { "hit" }); if random(3) == 0 { this.rival_says(if this.turn == 2 { "hit" } else { "ouch" }); } return; }
    for c in cells_of(hit) { this.tries[me][c[0]][c[1]] = 3; }
    this.says = "That's a whole boat!";
    this.wait = 1.5;
    sound("sunk"); shake(0.2);
    if this.afloat(3 - this.turn) > 0 { this.rival_says(if this.turn == 2 { "sunk" } else { "ouch" }); return; }
    this.over = true;
    this.won = this.turn;
    this.quip = "";
    this.rival_says(if this.won == 2 { "win" } else { "lose" });
    sound(if this.won == 2 && !two() { "lose" } else { "win" });
}

/* ---- A demo: it plays by itself, both sides as well as Captain Murk ---- */
// Side 1 shuffles, turns a boat, and carries one over before it's ready. Each throw is marked for a second first. A won
// game stays in sight a while, and then another begins, for ever.

fn demo_begin() {
    let games = if this.auto == () { 0 } else { this.auto.games + 1 };
    let next = start(());
    for key in next.keys() { this[key] = next[key]; }
    this.auto = #{ games: games, step: 0, t: 0.0, at: (), press: "", carry: (), by: [0, 0], cheered: false };
}
fn demo_next() { this.auto.step += 1; this.auto.t = 0.0; this.auto.press = ""; this.auto.carry = (); }
// Somewhere a few squares off that a boat fits, so it's worth watching it go
fn demo_place(i) {
    let fleet = this.fleets[0];
    let b = fleet[i];
    let others = fleet; others.remove(i);
    let all = [];
    for row in 0..size() { for col in 0..size() {
        let try_it = b; try_it.row = row; try_it.col = col;
        let far = abs(row - b.row) + abs(col - b.col);
        if far >= 2 && far <= 6 && fits_in(try_it, others) { all.push(try_it); }
    } }
    if all.len() == 0 { b } else { pick(all) }
}
fn demo_hide(seconds) {
    this.auto.t += seconds;
    let t = this.auto.t;
    switch this.auto.step {
        0 => { if t > 0.8 { this.auto.press = "mix"; } if t > 1.6 { this.on_spot("mix"); this.demo_next(); } }
        1 => { this.picked = 1; if t > 1.1 { this.on_spot("boat1"); this.demo_next(); } }
        2 => {
            if this.auto.carry == () { let to = this.demo_place(3); this.picked = 3; this.auto.carry = 3; this.auto.to = to; this.auto.by = [0, 0]; }
            let b = this.fleets[0][3];
            let part = limit((t - 0.6) / 0.9, 0.0, 1.0); part = part * part * (3.0 - 2.0 * part);
            this.auto.by = [(this.auto.to.col - b.col) * part, (this.auto.to.row - b.row) * part];
            if t > 1.8 { this.move_boat(3, this.auto.to); this.demo_next(); }
        }
        _ => { if t > 0.6 { this.picked = -1; this.auto.press = "ready"; } if t > 1.6 { this.auto.press = ""; this.ready(); } }
    }
}
fn demo_frame(seconds) {
    if this.auto == () { this.demo_begin(); }
    this.rival_frame(seconds);
    if !this.met { this.met = true; this.rival_says("start"); return true; }
    if this.ball != () { this.ball.t += seconds * 1.7; if this.ball.t >= 1.0 { this.land(); this.auto.t = 0.0; } return true; }
    if this.over {
        if !this.auto.cheered { this.auto.cheered = true; fireworks(["gold", "foam", side_look(this.won).color], 0.45); }
        this.wait = max(this.wait - seconds, 0.0);
        this.auto.t += seconds;
        if this.auto.t > 5.0 { this.demo_begin(); }
        return true;
    }
    if this.wait > 0.0 {
        this.wait -= seconds;
        if this.wait <= 0.0 { this.turn = 3 - this.turn; this.says = ""; this.wait = 0.0; this.plan = (); }
        return true;
    }
    if this.phase == "hide" { this.demo_hide(seconds); return true; }
    if this.auto.at != () {
        this.auto.t += seconds;
        if this.auto.t >= 1.0 { this.throw_at(this.auto.at[0], this.auto.at[1]); this.auto.at = (); }
        return true;
    }
    if this.plan == () { this.plan = #{ left: 0.35 }; }
    this.plan.left -= seconds;
    let to = this.think();
    if to != () && this.plan.left <= 0.0 { this.auto.at = to; this.auto.t = 0.0; sound("turn"); }
    true
}

fn on_frame(seconds) {
    if demo() { return this.demo_frame(seconds); }
    let more = this.rival_frame(seconds);
    if !two() && !this.met { this.met = true; this.rival_says("start"); return true; }
    if this.ball != () { this.ball.t += seconds * 1.7; if this.ball.t >= 1.0 { this.land(); } return true; }
    if this.wait > 0.0 {
        this.wait -= seconds;
        if this.wait <= 0.0 && !this.over { this.turn = 3 - this.turn; this.says = ""; this.wait = 0.0; if two() { this.phase = "pass"; } else if this.turn == 2 { this.plan = #{ left: 0.7 }; } }
        return true;
    }
    if this.over || this.phase != "play" || !this.rivals_turn() { return more; }
    if this.plan == () { this.plan = #{ left: 0.7 }; }
    this.plan.left -= seconds;
    let to = this.think();
    if to != () && this.plan.left <= 0.0 { this.throw_at(to[0], to[1]); }
    true
}

/* ---- The rival ---- */
// Sprig throws anywhere, and beside a hit when he remembers. The Skipper always follows a hit along its line. The Captain
// counts every way the boats left could lie, a length each frame, and throws where most of them would be.

fn lengths_left() {
    // (Which boats are splashed is told to everybody)
    let all = [];
    for b in this.fleets[2 - this.turn] { if !this.is_down(3 - this.turn, b) { all.push(b.len); } }
    all
}
fn beside_hits(t) {
    let all = [];
    let straight = [];
    for r in 0..size() { for c in 0..size() {
        if t[r][c] != 2 { continue; }
        for w in [[0, 1], [1, 0], [0, -1], [-1, 0]] {
            let y = r + w[0]; let x = c + w[1];
            if y < 0 || x < 0 || y >= size() || x >= size() || t[y][x] != 0 { continue; }
            all.push([y, x]);
            let by = r - w[0]; let bx = c - w[1];
            if by >= 0 && bx >= 0 && by < size() && bx < size() && t[by][bx] == 2 { straight.push([y, x]); }
        }
    } }
    if straight.len() > 0 { straight } else { all }
}
fn think() {
    let t = this.tries[this.turn - 1];
    let skill = if demo() { 3 } else { level().skill };
    if skill < 3 {
        if this.plan.left > 0.0 { return (); }
        let near = beside_hits(t);
        if near.len() > 0 && (skill == 2 || random(2) == 0) { return pick(near); }
        let open = [];
        for r in 0..size() { for c in 0..size() { if t[r][c] == 0 { open.push([r, c]); } } }
        return pick(open);
    }
    if this.plan.chart == () { this.plan.chart = table(8, 8, 0); this.plan.lengths = this.lengths_left(); this.plan.hits = t.some(|row| row.contains(2)); }
    if this.plan.lengths.len() > 0 {
        let len = this.plan.lengths.pop();
        let chart = this.plan.chart;
        for down in [false, true] { for a in 0..size() {
            let line = []; for b in 0..size() { line.push(if down { t[b][a] } else { t[a][b] }); }
            for from in 0..=size() - len {
                let part = line.extract(from, len);
                if part.contains(1) || part.contains(3) { continue; }
                let hits = 0; for v in part { if v == 2 { hits += 1; } }
                // (While a boat is found but not finished, only what would finish it counts)
                if this.plan.hits && hits == 0 { continue; }
                let worth = if hits == 0 { 1 } else { 12 ** hits };
                for i in 0..len { if part[i] == 0 { if down { chart[from + i][a] += worth; } else { chart[a][from + i] += worth; } } }
            }
        } }
        this.plan.chart = chart;
        return ();
    }
    let best = []; let most = 0;
    for r in 0..size() { for c in 0..size() {
        let v = this.plan.chart[r][c];
        if t[r][c] != 0 || v < most { continue; }
        if v > most { most = v; best = []; }
        best.push([r, c]);
    } }
    if this.plan.left > 0.0 { () } else { pick(best) }
}

/* ---- Places ---- */

// Whose eyes the screen is for: the side that plays, or you
fn viewer() { if two() { this.turn } else { 1 } }
// The side whose sea the camera is over. The other one is on the little chart
fn shown() {
    let me = this.viewer();
    if this.phase == "hide" || (this.phase == "pass" && !this.met) { me } else if two() || this.over { 3 - me } else { 3 - this.turn }
}
// The two seas lie side by side, a square of each 1 across, and the camera glides from one to the other
fn sea_x(side) { if side == 1 { 0.0 } else { 14.0 } }
fn across() { 9.1 }
fn slant() { 0.8 }
fn middle() { 0.69 }
fn look() {
    let x = glide("over sea", sea_x(this.shown()));
    let z = (0.8 - middle()) * across() / slant();
    camera_flat(x, 16.0, z + 12.0, x, 0, z, across());
}
// Where a square is on the screen once the camera rests, and how large
fn cell_box(row, col, down, over) {
    let s = 1.0 / across();
    #{ x: 0.5 + (col - 4) * s, y: middle() + (row - 4) * s * slant(), w: over * s, h: down * s * slant() }
}

fn buttons() { [#{ id: "mix", x: 0.05, y: 1.41, w: 0.4, h: 0.13, label: "Shuffle" }, #{ id: "ready", x: 0.5, y: 1.41, w: 0.45, h: 0.13, label: "Ready" }] }
fn cell_name(r, c) { "ABCDEFGH".sub_string(r, 1) + (c + 1) }
fn spots() {
    let all = [];
    if this.over { return all; }
    if this.phase == "pass" { return [pass_spot(side_look(this.turn))]; }
    if this.phase == "hide" {
        let fleet = this.fleets[this.turn - 1];
        // (The squares under boats are only there while one is dragged, to be dropped on)
        let under = [];
        if drag() == () { for b in fleet { for c in cells_of(b) { under.push(c); } } }
        for r in 0..size() { for c in 0..size() { if under.contains([r, c]) { continue; } let p = cell_box(r, c, 1, 1); p.id = "at" + r + c; p.label = cell_name(r, c) + ", water"; all.push(p); } }
        for i in 0..fleet.len() { let b = fleet[i]; let p = cell_box(b.row, b.col, if b.down { b.len } else { 1 }, if b.down { 1 } else { b.len }); p.id = "boat" + i; p.drag = true; p.label = "Boat of " + b.len + " at " + cell_name(b.row, b.col) + ", turn it"; all.push(p); }
        return all + buttons();
    }
    if this.rivals_turn() || this.ball != () || this.wait > 0.0 { return all; }
    let t = this.tries[this.turn - 1];
    for r in 0..size() { for c in 0..size() { if t[r][c] == 0 { let p = cell_box(r, c, 1, 1); p.id = "at" + r + c; p.label = cell_name(r, c); all.push(p); } } }
    all
}
fn on_spot(id) {
    if id == "ready" { this.ready(); return true; }
    if id == "mix" { this.fleets[this.turn - 1] = hidden(content("boats")); sound("turn"); return true; }
    if id.starts_with("boat") {
        let i = parse_int(id.sub_string(4));
        let b = this.fleets[this.turn - 1][i];
        b.down = !b.down;
        this.picked = i;
        this.move_boat(i, b);
        return true;
    }
    if this.phase == "hide" {
        // (A boat that was tapped goes to the next square tapped, for those who don't drag)
        if this.picked < 0 { return false; }
        return this.on_drop("boat" + this.picked, id);
    }
    if this.phase != "play" || this.ball != () || this.wait > 0.0 || this.rivals_turn() { return false; }
    let r = parse_int(id.sub_string(2, 1)); let c = parse_int(id.sub_string(3, 1));
    if this.tries[this.turn - 1][r][c] != 0 { return false; }
    this.throw_at(r, c);
    true
}
fn on_drop(id, over) {
    if this.phase != "hide" || !id.starts_with("boat") || !(over.starts_with("at") || over.starts_with("boat")) { return false; }
    let i = parse_int(id.sub_string(4));
    this.picked = i;
    let b = this.fleets[this.turn - 1][i];
    let to = if over.starts_with("at") { [parse_int(over.sub_string(2, 1)), parse_int(over.sub_string(3, 1))] } else { let o = this.fleets[this.turn - 1][parse_int(over.sub_string(4))]; [o.row, o.col] };
    // (Its middle goes under the finger)
    if b.down { b.row = limit(to[0] - (b.len - 1) / 2, 0, size() - b.len); b.col = to[1]; } else { b.col = limit(to[1] - (b.len - 1) / 2, 0, size() - b.len); b.row = to[0]; }
    this.move_boat(i, b)
}
fn on_key(key) {
    if this.over { return false; }
    if key == "r" && this.phase != "play" { this.ready(); return true; }
    if key == "s" && this.phase == "hide" { return this.on_spot("mix"); }
    false
}

/* ---- Telling ---- */

fn finished() {
    if demo() || !this.over || this.wait > 0.0 { return false; }
    let left = this.afloat(this.won);
    let kept = left + if left == 1 { " boat" } else { " boats" } + " still dry.";
    #{ won: this.won == 1 || two(), text: side_does(this.won, "win, with ", "wins, with ") + kept }
}
fn told() {
    if this.over { return if demo() { side_does(this.won, "win!", "wins!") } else { "The whole fleet is wet!" }; }
    let who = side_look(this.turn).who;
    if this.phase == "pass" { return "Pass the phone to " + who; }
    if this.phase == "hide" { return if demo() { who + " hides the boats" } else if two() { who + ", hide your boats" } else { "Hide your boats" }; }
    if this.says != "" { return this.says; }
    if demo() { return if this.phase == "hide" { who + " hides the boats" } else { who + " is aiming…" }; }
    if this.rivals_turn() { return who + " is aiming…"; }
    if two() { who + ", throw a balloon" } else { "Throw a balloon" }
}
fn status() { if this.over { "" } else { this.told() } }

/* ---- Drawing ---- */

// The shape of a raft from its stern to its bow, wider than a line by `out`
fn raft_line(name, len, out) {
    if !track(name) { return; }
    let long = len - 1.0;
    for k in 0..=10 { let a = 1.5708 + k * 0.31416; track_point(cos(a) * (0.28 + out) - 0.06, 0, sin(a) * (0.29 + out)); }
    track_point(long - 0.05, 0, -0.29 - out);
    track_point(long + 0.24 + out * 0.6, 0, -0.17 - out * 0.5);
    track_point(long + 0.37 + out, 0, 0);
    track_point(long + 0.24 + out * 0.6, 0, 0.17 + out * 0.5);
    track_point(long - 0.05, 0, 0.29 + out);
    track_point(-0.06, 0, 0.29 + out);
    end_track();
}
// A blown-up raft for so many goos, from its stern at 0, 0, 0 to the right
fn raft(name, len, color, wet) {
    raft_line("raft" + len, len, 0.0);
    if !model(name) { return; }
    let side = if wet { mix("hull", "water", 0.45) } else { "hull" };
    solid_track("raft" + len, #{ wide: 0, rail: 0.2, color: side });
    solid_block(#{ x: (len - 1.0) / 2.0, y: -0.04, w: len - 0.42, h: 0.1, d: 0.52, round: 0.04, color: mix(color, "ink", if wet { 0.6 } else { 0.35 }) });
    // Bands around it, and a knob on its bow
    for k in 0..len { for z in [-1, 1] { solid_ball(#{ x: k, y: 0.05, z: z * 0.3, w: 0.2, h: 0.2, d: 0.2, color: color }); } }
    solid_ball(#{ x: len - 0.66, y: 0.11, size: 0.16, color: "gold" });
    end_model();
}

fn draw_boat(i, side, b, dx, dz) {
    let look = side_look(side);
    let t = this.tries[2 - side];
    let wet = this.is_down(side, b);
    let name = "raft" + b.len + look.color + if wet { "wet" } else { "" };
    raft(name, b.len, look.color, wet);
    let moved = dx != 0.0 || dz != 0.0;
    let bob = wave(1.1, i * 1.7) * 0.03 + if moved { 0.35 } else if wet { -0.06 } else { 0.0 };
    let x = sea_x(side) + b.col - 3.5 + dx; let z = b.row - 3.5 + dz;
    // (A raft that lies down the sea has its bow toward the player)
    solid_model(name, #{ x: x, y: 0.12 + bob, z: z, turn: if b.down { -90 } else { 0 }, roll: wave(0.9, i) * 1.5 });
    if this.phase == "hide" && this.picked == i && !moved {
        for k in 0..b.len { solid_can(#{ x: x + if b.down { 0.0 } else { k }, y: 0.03, z: z + if b.down { k } else { 0.0 }, w: 0.98, h: 0.02, color: fade("gold", 0.5) }); }
    }
    let glad = this.over && this.won == side;
    for k in 0..b.len {
        let r = b.row + if b.down { k } else { 0 }; let c = b.col + if b.down { 0 } else { k };
        let hit = t[r][c] >= 2;
        solid_goo(#{ name: "crew" + side + i + "-" + k, x: x + if b.down { 0.0 } else { k }, y: 0.12 + bob, z: z + if b.down { k } else { 0.0 } + 0.02, tilt: -24, size: 0.58, color: if hit { mix(look.color, "#ffffff", 0.4) } else { look.color }, eyes: look.eyes, turn: ((k * 37 + i * 23) % 24) - 12, mood: if hit { if wet { "dizzy" } else { "surprised" } } else if glad { "joy" } else { "" } });
        if hit { solid_ball(#{ x: x + 0.05 + if b.down { 0.0 } else { k }, y: 0.7 + bob, z: z - 0.2 + if b.down { k } else { 0.0 }, w: 0.36, h: 0.14, d: 0.32, color: fade("ball", 0.8), look: "jelly" }); }
    }
}

fn circle_line(name, wide) { if !track(name) { return; } for k in 0..=24 { let a = k * 0.2618; track_point(sin(a) * wide, 0, cos(a) * wide); } end_track(); }

// The shallow sea around a side's square of it: a sandy bed, reefs, a rope with floats, and lines between its squares
fn scenery() {
    circle_line("ripple", 0.27);
    circle_line("aim", 0.42);
    if model("miss") { solid_track("ripple", #{ wide: 0, rail: 0.13, color: "foam" }); solid_ball(#{ w: 0.16, h: 0.09, d: 0.16, color: "foam" }); end_model(); }
    if model("aim") { solid_track("aim", #{ wide: 0, rail: 0.08, color: "gold" }); end_model(); }
    if model("splash") {
        for k in 0..9 { let a = k * 0.698; solid_ball(#{ x: cos(a) * 0.33, y: 0.05, z: sin(a) * 0.33, w: 0.2, h: 0.2 + (k % 3) * 0.07, d: 0.2, color: "foam" }); }
        end_model();
    }
    if model("reef") {
        solid_block(#{ y: -1.5, w: 14, h: 0.6, d: 24, color: "bed" });
        for i in 0..70 {
            let x = (luck(i) - 0.5) * 13.6; let z = (luck(i + 100) - 0.5) * 19.0;
            let size = 0.3 + luck(i + 200) * 0.5;
            if i % 5 == 0 { for k in 0..4 { solid_stalk(#{ x: x + (k - 1.5) * 0.12, y: -1.2, z: z + luck(k + i) * 0.2, w: 0.1, h: 0.45 + luck(i + k * 9) * 0.3, top: 0.3, lean_x: (k - 1.5) * 0.12, color: if i % 2 == 0 { "weed" } else { "coral" } }); } }
            else { solid_ball(#{ x: x, y: -1.15, z: z, w: size * 1.3, h: size * 0.6, d: size, turn: i * 50, color: if i % 3 == 0 { "coral" } else { "rock" }, look: "stone" }); }
        }
        end_model();
    }
    if model("ropes") {
        for k in 0..=32 { let at = -4.08 + k * 0.255; for side in [-1, 1] {
            let c = if k % 4 < 2 { "float" } else { "hull" };
            solid_ball(#{ x: at, y: 0.05, z: side * 4.08, size: 0.25, color: c });
            solid_ball(#{ x: side * 4.08, y: 0.05, z: at, size: 0.25, color: c });
        } }
        for x in [-1, 1] { for z in [-1, 1] {
            solid_can(#{ x: x * 4.1, y: 0.14, z: z * 4.1, w: 0.62, h: 0.34, round: 0.12, color: "float" });
            solid_can(#{ x: x * 4.1, y: 0.45, z: z * 4.1, w: 0.34, h: 0.4, top: 0.5, round: 0.06, color: "hull" });
            solid_ball(#{ x: x * 4.1, y: 0.72, z: z * 4.1, size: 0.22, color: "gold" });
        } }
        for k in 1..8 { solid_block(#{ x: k - 4, y: 0.0, w: 0.035, h: 0.02, d: 8, round: 0, color: "line" }); solid_block(#{ z: k - 4, y: 0.0, w: 8, h: 0.02, d: 0.035, round: 0, color: "line" }); }
        end_model();
    }
}

fn draw_sea(side, show_all) {
    let x0 = sea_x(side);
    // (It goes on past the outer side, for a wide screen)
    let out = if side == 1 { -14.0 } else { 14.0 };
    solid_model("reef", #{ x: x0 }); solid_model("reef", #{ x: x0 + out });
    if side == 1 { solid_block(#{ x: 7.0, y: -0.61, w: 56, h: 1.2, d: 24, round: 0, color: fade("water", 0.3), look: "water" }); }
    solid_model("ropes", #{ x: x0 });
    if this.phase == "pass" { return; }
    let t = this.tries[2 - side];
    let held = if this.phase == "hide" { drag() } else { () };
    let fleet = this.fleets[side - 1];
    for i in 0..fleet.len() {
        if !show_all && !this.is_down(side, fleet[i]) { continue; }
        let mine = held != () && held.id == "boat" + i;
        let dx = if mine { held.dx * across() } else { 0.0 }; let dz = if mine { held.dy * across() / slant() } else { 0.0 };
        // (A demo carries it there itself)
        if side == 1 && this.phase == "hide" && this.auto != () && this.auto.carry == i { dx = this.auto.by[0] * 1.0; dz = this.auto.by[1] * 1.0; }
        this.draw_boat(i, side, fleet[i], dx, dz);
    }
    let look = side_look(side);
    for r in 0..size() { for c in 0..size() {
        let v = t[r][c];
        if v == 1 { solid_model("miss", #{ x: x0 + c - 3.5, y: 0.05, z: r - 3.5, size: 1.0 + 0.06 * wave(0.9, r + c) }); }
        else if v == 2 && !show_all {
            // Somebody looks up from a splash
            let g = grow("hit" + side + r + c + if this.auto == () { "" } else { "." + this.auto.games });
            solid_model("splash", #{ x: x0 + c - 3.5, y: 0.0, z: r - 3.5, size: g });
            solid_goo(#{ name: "found" + side + r + "-" + c, x: x0 + c - 3.5, y: -0.05, z: r - 3.5, tilt: -24, size: 0.66 * g, color: look.color, eyes: look.eyes, mood: "surprised" });
        }
    } }
    if this.auto != () && this.auto.at != () && this.turn != side {
        solid_model("aim", #{ x: x0 + this.auto.at[1] - 3.5, y: 0.08, z: this.auto.at[0] - 3.5, size: 1.1 + 0.12 * wave(5.0, 0) });
    }
    if this.ball != () && this.turn != side {
        let p = this.ball.t;
        let tx = x0 + this.ball.col - 3.5; let tz = this.ball.row - 3.5;
        solid_model("aim", #{ x: tx, y: 0.08, z: tz });
        let from = if this.turn == this.viewer() { 7.0 } else { -7.0 };
        solid_ball(#{ x: tx * p + x0 * (1.0 - p), y: 0.5 + sin(p * 3.14159) * 2.6 * (1.0 - p * 0.3), z: from + (tz - from) * p, w: 0.62, h: 0.7 + 0.08 * wave(9, 0), d: 0.62, color: "ball", look: "jelly" });
    }
}

// The other sea, small: where its boats are, if they're the viewer's own, and what was tried
fn draw_chart(side, x, y, wide, show_all) {
    let s = wide / size();
    tray(x, y, wide, wide, "chart", "frame");
    let look = side_look(side);
    let t = this.tries[2 - side];
    for b in this.fleets[side - 1] {
        let down = this.is_down(side, b);
        if !show_all && !down { continue; }
        let bx = x + (b.col + 0.5) * s; let by = y + (b.row + 0.5) * s;
        tube([[bx, by], [bx + if b.down { 0.0 } else { (b.len - 1) * s }, by + if b.down { (b.len - 1) * s } else { 0.0 }]], s * 0.86, if down { "off" } else { look.color });
    }
    for r in 0..size() { for c in 0..size() {
        let cx = x + (c + 0.5) * s; let cy = y + (r + 0.5) * s;
        if t[r][c] == 1 { oval(cx - s * 0.16, cy - s * 0.16, s * 0.32, s * 0.32, "foam"); }
        else if t[r][c] >= 2 { sign("cross", cx - s * 0.36, cy - s * 0.36, s * 0.72, s * 0.72, if show_all { "light" } else { look.color }); }
    } }
}

// The boats of a side that are still hiding, and those that aren't
fn draw_list(side, x, y) {
    text_left(if two() || demo() { side_look(side).who + "'s boats" } else if side == 1 { "Your boats" } else { "Boats to find" }, x, y, 0.042, "light");
    let look = side_look(side);
    let at = [[0, 0], [0, 1], [1, 1], [0, 2], [1, 2]];
    let s = 0.056;
    let fleet = this.fleets[side - 1];
    for i in 0..fleet.len() {
        let b = fleet[i];
        let down = this.is_down(side, b);
        let bx = x + 0.03 + at[i][0] * 0.27; let by = y + 0.08 + at[i][1] * 0.092;
        tube([[bx, by], [bx + (b.len - 1) * s, by]], s * 0.84, if down { "off" } else { "hull" });
        for k in 0..b.len { if down { sign("cross", bx + k * s - s * 0.25, by - s * 0.25, s * 0.5, s * 0.5, "ink"); } else { oval(bx + k * s - s * 0.24, by - s * 0.24, s * 0.48, s * 0.48, look.color); } }
    }
}

fn draw() {
    let me = this.viewer();
    let shown = this.shown();
    this.look();
    scenery();
    for side in 1..=2 { this.draw_sea(side, side == me || this.over); }
    let marks = [this.afloat(1) + " afloat", this.afloat(2) + " afloat"];
    if this.phase == "pass" {
        // Nobody's boats show while the phone changes hands
        draw_pass(side_look(this.turn));
        this.draw_rivals(0.02, "No peeking!", marks);
        return;
    }
    if this.phase == "hide" {
        rect(0.12, 1.24, 0.76, 0.1, 0.05, "shade");
        text("Drag to move, tap to turn", 0.5, 1.292, 0.048, "light");
        let b = buttons();
        draw_button(b[0], "Shuffle", "off", true);
        draw_button(b[1], "Ready!", "button", true);
        if this.auto != () { for p in b { if this.auto.press == p.id { frame(p.x - 0.012, p.y - 0.012, p.w + 0.024, p.h + 0.024, 0.05, 0.012, "gold"); } } }
    } else {
        rect(0.4, 1.2, 0.575, 0.37, 0.05, "shade");
        this.draw_chart(3 - shown, 0.045, 1.22, 0.33, 3 - shown == me || this.over);
        this.draw_list(shown, 0.44, 1.258);
    }
    this.draw_rivals(0.02, this.told(), marks);
}
