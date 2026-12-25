// Mancala. Bowls 0 to 5 are yours, from the top down, and 6 is your home at the bottom. 7 to 12 go up the other side, and 13
// is the other home at the top. `bowls` has the numbers of the goos in each. While somebody sows, `hand` has those still
// carried, `over_at` is the bowl they're over, and `beat` the seconds until the next one drops.

fn start(puzzle) {
    let bowls = [];
    let n = 0;
    for i in 0..14 { let b = []; if i != 6 && i != 13 { for k in 0..4 { b.push(n); n += 1; } } bowls.push(b); }
    #{ bowls: bowls, hand: [], over_at: 0, beat: 0.0, turn: 1, wait: 0.6, won: 0, over: false, says: "", quip: "", quip_left: 0.0, met: false }
}
fn home_of(side) { if side == 1 { 6 } else { 13 } }
fn is_own(bowl, side) { if side == 1 { bowl < 6 } else { bowl > 6 && bowl < 13 } }

/* ---- Playing ---- */

fn can_scoop(bowl) { !this.over && this.hand.is_empty() && is_own(bowl, this.turn) && this.bowls[bowl].len() > 0 }
fn scoop(bowl) {
    this.hand = this.bowls[bowl];
    this.bowls[bowl] = [];
    this.over_at = bowl;
    this.beat = 0.42;
    this.says = "";
    sound("scoop");
}

// Drops the next one, and minds what happens when it was the last
fn drop_one() {
    let to = (this.over_at + 1) % 14;
    if to == home_of(3 - this.turn) { to = (to + 1) % 14; }
    this.over_at = to;
    this.bowls[to].push(this.hand.shift());
    this.beat = if this.hand.len() > 9 { 0.13 } else { 0.21 };
    sound(if to == home_of(this.turn) { "home" } else { "d" + (to % 6) });
    if !this.hand.is_empty() { return; }
    let again = to == home_of(this.turn);
    this.wait = 0.7;
    if again {
        this.says = if this.turn == 1 && rival() != () { "Home! Go again" } else { side_does(this.turn, "go", "goes") + " again" };
        sound("again");
        if this.turn == 2 { this.rival_says("again"); }
    } else if is_own(to, this.turn) && this.bowls[to].len() == 1 && this.bowls[12 - to].len() > 0 {
        let got = this.bowls[12 - to] + this.bowls[to];
        this.bowls[12 - to] = [];
        this.bowls[to] = [];
        this.bowls[home_of(this.turn)] += got;
        this.says = "Caught " + got.len() + "!";
        this.wait = 1.0;
        sound("catch");
        look();
        let p = place(12 - to);
        let at = on_screen(p[0], 0.5, p[1]);
        burst(at.x, at.y, side_look(this.turn).color, 16);
        this.rival_says(if this.turn == 2 { "catch" } else { "ouch" });
    }
    if !again { this.turn = 3 - this.turn; }
    this.check_end();
}

fn left(side) { let n = 0; for i in 0..6 { n += this.bowls[i + (side - 1) * 7].len(); } n }
fn check_end() {
    if this.left(1) > 0 && this.left(2) > 0 { return; }
    // Whoever still has some brings them home
    for i in 0..13 { if i != 6 { let to = if i < 6 { 6 } else { 13 }; this.bowls[to] += this.bowls[i]; this.bowls[i] = []; } }
    let by = this.bowls[6].len() - this.bowls[13].len();
    this.over = true;
    this.won = if by > 0 { 1 } else if by < 0 { 2 } else { 0 };
    this.quip = "";
    this.rival_says(if this.won == 2 { "win" } else { "lose" });
    sound(if this.won == 2 && rival() != () { "lose" } else { "win" });
    this.wait = 1.4;
}

fn on_frame(seconds) {
    if demo() && this.over && this.wait <= 0.0 { return this.demo_again(seconds); }
    let more = this.rival_frame(seconds);
    if !this.met { this.met = true; this.rival_says("start"); return true; }
    if !this.hand.is_empty() {
        this.beat -= seconds;
        if this.beat <= 0.0 { this.drop_one(); }
        return true;
    }
    if this.wait > 0.0 { this.wait -= seconds; if this.wait > 0.0 && (!this.rivals_turn() || this.over) { return true; } }
    if demo() && !this.over { this.demo_scoops(seconds); return true; }
    if this.over || !this.rivals_turn() { return more; }
    let bowl = this.think();
    if bowl != () && this.wait <= 0.0 { this.scoop(bowl); }
    true
}

/* ---- The rival ---- */
// Sprig scoops whatever looks fun, Granny Marl looks at your answer too, and the King some turns further. A position is all
// 14 counts, from the side whose turn it is.

fn think() {
    let skill = if demo() { 3 } else { level().skill };
    let shift = (this.turn - 1) * 7;
    let at = [];
    for i in 0..14 { at.push(this.bowls[(i + shift) % 14].len()); }
    if skill == 1 && this.wait > 0.0 { return (); }
    let how = switch skill { 1 => #{ ahead: 1, now: 60, most: 60, near: 7 }, 2 => #{ ahead: 2, now: 6, most: 200, near: 1.2 }, _ => #{ ahead: 9, now: 7, most: 620, near: 0 } };
    let found = this.look_ahead("sow", "steps_from", at, how);
    if !found.done { return (); }
    pick(found.steps)[0] + shift
}
fn steps_from(at) {
    let all = [];
    for from in 0..6 {
        let n = at[from];
        if n == 0 { continue; }
        let b = at;
        b[from] = 0;
        let to = from;
        // (Once around is 13 bowls)
        if n > 12 { let around = n / 13; for i in 0..13 { b[i] += around; } n -= around * 13; }
        for i in 0..n { to += 1; if to == 13 { to = 0; } b[to] += 1; }
        if to < 6 && b[to] == 1 && b[12 - to] > 0 { b[6] += b[12 - to] + 1; b[to] = 0; b[12 - to] = 0; }
        let mine = b[0] + b[1] + b[2] + b[3] + b[4] + b[5];
        let theirs = b[7] + b[8] + b[9] + b[10] + b[11] + b[12];
        let by = b[6] - b[13];
        if mine == 0 || theirs == 0 { all.push([from, b, (by + mine - theirs) * 50, "over"]); }
        else if to == 6 { all.push([from, b, by + (mine - theirs) * 0.1 + 0.5, "again"]); }
        else { all.push([from, b.extract(7) + b.extract(0, 7), by + (mine - theirs) * 0.1]); }
    }
    all
}

/* ---- What can be pressed ---- */

fn spots() {
    let all = [];
    if this.over || !this.hand.is_empty() || this.rivals_turn() { return all; }
    look(); let half = press_half();
    for i in 0..13 {
        if !this.can_scoop(i) { continue; }
        let p = place(i);
        let at = on_screen(p[0], 0.2, p[1]);
        all.push(#{ id: "b" + i, x: at.x - half[0], y: at.y - half[1], w: half[0] * 2.0, h: half[1] * 2.0, label: "Bowl " + (i % 7 + 1) + ", " + counted(this.bowls[i].len(), "goo") + if this.goes_again(i) { ", go again" } else { "" } });
    }
    all
}
fn goes_again(i) { let n = this.bowls[i].len(); n > 0 && (i + n - home_of(this.turn)) % 13 == 0 }
fn on_spot(id) {
    let bowl = parse_int(id.sub_string(1));
    if this.rivals_turn() || !this.can_scoop(bowl) { return false; }
    this.scoop(bowl);
    true
}
fn on_key(key) {
    if key.len() != 1 || !"123456".contains(key) { return false; }
    this.on_spot("b" + if this.turn == 1 { parse_int(key) - 1 } else { 13 - parse_int(key) })
}

/* ---- Telling ---- */

fn finished() {
    if demo() || !this.over || this.wait > 0.0 { return false; }
    let a = this.bowls[6].len();
    let b = this.bowls[13].len();
    if this.won == 0 { return "A draw, 24 goos each."; }
    #{ won: this.won == 1 || rival() == (), text: side_does(this.won, "win", "wins") + ", " + max(a, b) + " to " + min(a, b) + "!" }
}
fn told() {
    if this.over { return "Everybody's home"; }
    let whose = if this.rivals_turn() { side_look(2).who + " is thinking…" } else if !demo() && rival() != () { "Your turn" } else { side_look(this.turn).who + "'s turn" };
    if !this.hand.is_empty() { return if this.hand.len() == 1 { "One to go" } else { this.hand.len() + " to go" }; }
    if this.says != "" && (this.wait > 0.0 || !this.rivals_turn()) { if this.says.contains("again") { this.says } else { this.says + " " + whose } } else { whose }
}
fn status() { if this.over { "" } else { this.told() } }
fn score() { this.bowls[6].len() }

/* ---- Drawing ---- */

// Half of how wide and high a bowl's place to press is
fn press_half() { if on_side() { [0.1, 0.18] } else { [0.18, 0.082] } }
// With room beside the view, the board lies on its side, larger, with your bowls in front and your home at the right
fn on_side() { spare()[0] > 0.7 }
fn look() { if on_side() { camera(-11.0, 17.0, 0, 0.7, 0, 0, 15.7); } else { camera(0, 17.0, 11.6, 0, 0, -0.3, 23.4); } }
// The middle of a bowl or a home, as [x, z]
fn place(i) { if i == 6 { [0.0, 4.75] } else if i == 13 { [0.0, -4.75] } else if i < 6 { [-1.45, -3.1 + i * 1.24] } else { [1.45, 3.1 - (i - 7) * 1.24] } }
// Where the k-th goo of a bowl sits, from its middle, and how high
fn seat(i, k) {
    if i == 6 || i == 13 { let n = k % 16; let row = n / 8; return [(n % 8 - 3.5) * 0.53 + row * 0.24 - 0.12, bed() + 0.12 + (k / 16) * 0.36, (row - 0.62) * 0.52]; }
    let n = k % 7;
    let up = bed() + 0.12 + (k / 7) * 0.36;
    if n == 6 { return [0.0, up, -0.06]; }
    let a = n * 1.0472 + (k / 7) * 0.5 + i;
    [sin(a) * 0.62, up, cos(a) * 0.27 - 0.07]
}

// How far below the board's top the bowls go, and half of how wide and deep one is
fn bed() { -0.46 }
fn half(i) { if i == 6 || i == 13 { [2.45, 0.7] } else { [1.1, 0.56] } }

fn oval_rim(name, wide, deep) {
    if !track(name) { return; }
    for k in 0..=40 { let a = k * 0.15708; track_point(sin(a) * wide, 0, cos(a) * deep); }
    end_track();
}
// A bowl's inside, around 0, 0, 0: dark walls that lean in, lighter toward the rim, and a round bed
fn hollow(name, i, color) {
    if !model(name) { return; }
    let h = half(i);
    let n = if i == 6 { 44 } else { 30 };
    let turn = 6.283185 / n;
    for k in 0..n {
        let a = k * turn;
        for part in 0..2 {
            let y = bed() * (0.25 + part * 0.5);
            let far = 1.0 - part * 0.09;
            let nx = sin(a) * h[1]; let nz = cos(a) * h[0];
            let long = ((cos(a) * h[0]) ** 2 + (sin(a) * h[1]) ** 2).sqrt() * turn * 1.12;
            solid_block(#{ x: sin(a) * h[0] * far, y: y, z: cos(a) * h[1] * far, w: long, h: abs(bed()) * 0.54, d: 0.07, turn: atan(nx, nz) * 57.29578, color: mix(color, "pit", 0.5 + part * 0.27) });
        }
    }
    solid_can(#{ y: bed(), w: h[0] * 1.9, d: h[1] * 1.9, h: 0.06, color: mix(color, "pit", 0.62) });
    end_model();
}

// Stone with holes: thin slices across the board, each as wide as the holes leave it
fn cut_stone() {
    if !model("cut stone") { return; }
    let deep = 0.075;
    let n = 154;
    for k in 0..n {
        let z = (k + 0.5 - n / 2.0) * deep;
        let from = -3.0;
        for col in [-1, 1] {
            let hole = ();
            for i in if abs(z) > 3.8 { [6, 13] } else if col < 0 { [0, 1, 2, 3, 4, 5] } else { [7, 8, 9, 10, 11, 12] } {
                let p = place(i); let h = half(i);
                let off = abs(z - p[1]) / h[1];
                if off < 1.0 { let wide = h[0] * (1.0 - off * off).sqrt(); hole = [p[0] - wide, p[0] + wide]; }
            }
            if hole != () && hole[0] > from { let w = hole[0] - from; solid_block(#{ x: from + w / 2.0, y: -0.33, z: z, w: w, h: 0.66, d: deep + 0.002, round: 0, color: "stone" }); from = hole[1]; }
        }
        solid_block(#{ x: (from + 3.0) / 2.0, y: -0.33, z: z, w: 3.0 - from, h: 0.66, d: deep + 0.002, round: 0, color: "stone" });
    }
    end_model();
}

fn draw_board(foe) {
    oval_rim("rim bowl", 1.12, 0.58);
    oval_rim("rim home", 2.47, 0.72);
    cut_stone();
    hollow("hollow blue", 0, "blue"); hollow("hollow " + foe, 7, foe);
    hollow("deep blue", 6, "blue"); hollow("deep " + foe, 6, foe);
    if model("edge") {
        // A glass frame with a step carved in it, on four round feet, on a flat rock
        for side in [-1, 1] {
            solid_block(#{ x: side * 3.14, y: -0.3, w: 0.36, h: 0.94, d: 12.2, round: 0.13, color: "edge", look: "jelly" });
            solid_block(#{ z: side * 5.92, y: -0.3, w: 6.6, h: 0.94, d: 0.36, round: 0.13, color: "edge", look: "jelly" });
            solid_block(#{ x: side * 3.22, y: -0.72, w: 0.5, h: 0.24, d: 12.5, round: 0.1, color: "gold" });
            solid_block(#{ z: side * 6.0, y: -0.72, w: 6.9, h: 0.24, d: 0.5, round: 0.1, color: "gold" });
            for end in [-1, 1] {
                solid_ball(#{ x: side * 3.14, y: 0.2, z: end * 5.92, size: 0.56, color: "gold" });
                solid_ball(#{ x: side * 2.9, y: -1.05, z: end * 5.7, w: 0.9, h: 0.7, d: 0.9, color: "edge" });
            }
        }
        // Gems and gold set in the stone, down its middle and around it
        for i in 0..5 {
            let z = (i - 2) * 1.24;
            solid_can(#{ y: 0.0, z: z, w: 0.46, h: 0.05, round: 0.02, color: "gold" });
            solid_ball(#{ y: 0.03, z: z, w: 0.32, h: 0.24, d: 0.32, color: ["g0", "g1", "g3", "g4", "g5"][i] });
            if i < 4 { solid_block(#{ y: 0.0, z: z + 0.62, w: 0.05, h: 0.03, d: 0.6, round: 0.01, color: "gold" }); }
        }
        for side in [-1, 1] {
            solid_block(#{ x: side * 2.84, y: 0.0, w: 0.05, h: 0.03, d: 11.2, round: 0.01, color: "gold" });
            solid_block(#{ y: 0.0, z: side * 5.6, w: 5.7, h: 0.03, d: 0.05, round: 0.01, color: "gold" });
            for end in [-1, 1] { solid_star(#{ x: side * 2.5, y: 0.0, z: end * 3.95, w: 0.3, h: 0.3, d: 0.05, tilt: -90, color: "gold" }); }
        }
        solid_block(#{ y: -1.6, z: 0.1, w: 8.3, h: 0.7, d: 13.6, round: 0.3, color: "slab", look: "rock" });
        end_model();
    }
    for c in ["blue", foe] {
        if model("rim " + c) { solid_track("rim bowl", #{ wide: 0, rail: 0.15, color: mix(c, "#ffffff", 0.12) }); end_model(); }
        if model("home " + c) { solid_track("rim home", #{ wide: 0, rail: 0.2, color: mix(c, "#ffffff", 0.12) }); end_model(); }
    }
    solid_model("cut stone", #{});
    solid_model("edge", #{});
    for i in 0..14 {
        let p = place(i);
        let c = if i < 7 { "blue" } else { foe };
        let home = i == 6 || i == 13;
        solid_model((if home { "deep " } else { "hollow " }) + c, #{ x: p[0], y: 0, z: p[1] });
        solid_model((if home { "home " } else { "rim " }) + c, #{ x: p[0], y: 0.02, z: p[1] });
    }
}
fn draw_garden() {
    if model("garden") {
        solid_block(#{ y: -0.95, w: 60, h: 0.6, d: 60, color: "ground", look: "grass" });
        for i in 0..46 {
            let side = if i % 2 == 0 { -1 } else { 1 };
            let x = side * (3.5 + luck(i) * 5.0);
            let z = -9.5 + luck(i + 70) * 18.0;
            if i % 9 == 0 { solid_tree(#{ x: x + side * 1.2, y: -0.65, z: z, w: 1.5, h: 1.1, color: "ground", seed: i, kind: "leafy" }); continue; }
            let c = ["light", "gold", "petal"][i % 3];
            for k in 0..5 { let a = k * 1.2566; solid_ball(#{ x: x + cos(a) * 0.15, y: -0.55, z: z + sin(a) * 0.15, w: 0.2, h: 0.1, d: 0.2, color: c }); }
            solid_ball(#{ x: x, y: -0.5, z: z, w: 0.15, h: 0.13, d: 0.15, color: if c == "gold" { "light" } else { "gold" } });
        }
        end_model();
    }
    solid_model("garden", #{ y: -1.05 });
}

fn draw_little(id, i, k, glad, carried) {
    let p = place(i);
    let s = if carried { let a = k * 1.0472; [sin(a) * min(k, 1) * 0.45, 1.5 + (k / 7) * 0.4, cos(a) * min(k, 1) * 0.35] } else { seat(i, k) };
    let x = glide("x" + id, p[0] + s[0]);
    let z = glide("z" + id, p[1] + s[2]);
    let far = abs(x - p[0] - s[0]) + abs(z - p[1] - s[2]);
    // (It hops over the rim on its way)
    let y = glide("y" + id, s[1]) + if carried { 0.0 } else { min(far, 1.4) * 0.55 };
    let mood = if carried { "surprised" } else if far > 0.3 { "joy" } else if glad { "joy" } else { ["happy", "happy", "sleepy"][id % 3] };
    solid_goo(#{ name: "goo" + id, x: x, y: y, z: z, size: 0.62, color: "g" + id % 6, mood: mood, eyes: if id % 7 == 0 { "one" } else { "round" }, clear: 0.3, turn: (id * 47 % 50) - if on_side() { 115 } else { 25 } });
}

fn draw() {
    look();
    sky("sky", "low");
    let foe = side_look(2);
    draw_garden();
    draw_board(foe.color);
    let idle = !this.over && this.hand.is_empty() && !this.rivals_turn();
    for i in 0..14 {
        let b = this.bowls[i];
        let glad = this.over && this.won > 0 && i == home_of(this.won);
        for k in 0..b.len() { draw_little(b[k], i, k, glad, false); }
    }
    for k in 0..this.hand.len() { draw_little(this.hand[k], this.over_at, k, false, true); }
    // (A demo shows which bowl it means to scoop)
    if demo() && this.demo_bowl != () {
        let p = place(this.demo_bowl);
        let at = on_screen(p[0], 0.2, p[1]);
        let w = 0.008 * wave(3.0, 0.0);
        let half = press_half();
        frame(at.x - half[0] - w, at.y - half[1] - w, (half[0] + w) * 2.0, (half[1] + w) * 2.0, 0.08, 0.011, "gold");
    }
    // How many are in each bowl, on its outer edge
    for i in 0..13 {
        if i == 6 { continue; }
        let p = place(i);
        let out = if i < 6 { -1 } else { 1 };
        let at = on_screen(p[0] + out * 1.12, 0.1, p[1]);
        let can = idle && this.can_scoop(i);
        let r = 0.034 + if can { 0.003 * wave(2.0, i * 0.4) } else { 0.0 };
        let c = if i < 6 { "blue" } else { foe.color };
        oval(at.x - r, at.y - r, r * 2.0, r * 2.0, if can { "light" } else { "shade" });
        if can { ring(at.x - r, at.y - r, r * 2.0, r * 2.0, 0.007, c); }
        text("" + this.bowls[i].len(), at.x, at.y + 0.002, 0.042, if can { "ink" } else { "light" });
        if can && level().skill == 1 && this.goes_again(i) { let g = 0.06 + 0.006 * wave(3.0, i); sign("star", at.x + out * 0.005 - g / 2.0, at.y - 0.066 - g / 2.0, g, g, "gold"); }
    }
    this.draw_rivals(0.02, this.told(), [glide("n1", this.bowls[6].len()).round().to_int(), glide("n2", this.bowls[13].len()).round().to_int()]);
}

/* ---- A demo ---- */
// Both sides play as the King of Gloom does, showing each bowl they mean to scoop first, one game after another for ever

fn rival() { let n = if demo() { 2 } else { level().rival }; if n == () { () } else { content("rivals")[n] } }
fn rivals_turn() { this.turn == 2 && (demo() || level().rival != ()) }
fn side_look(side) {
    let foe = rival();
    if side == 1 { #{ who: if foe == () || demo() { "Blue" } else { "You" }, color: "blue", eyes: "round" } } else { foe ?? #{ who: "Red", color: "red", eyes: "slits", hat: "flower", hat_color: "#ffd23f" } }
}

fn demo_scoops(seconds) {
    if this.demo_bowl == () {
        let bowl = this.think();
        if bowl != () { this.demo_bowl = bowl; this.demo_t = 0.0; }
        return;
    }
    this.demo_t += seconds;
    if this.demo_t >= 1.1 { let bowl = this.demo_bowl; this.demo_bowl = (); if this.can_scoop(bowl) { this.scoop(bowl); } }
}
// Everybody stays home to be looked at for a while, and then the goos go back to their bowls
fn demo_again(seconds) {
    let more = this.rival_frame(seconds);
    if this.demo_rest == () { this.demo_rest = 0.0; fireworks(["gold", "light", "blue"], 0.5); }
    this.demo_rest += seconds;
    if this.demo_rest < 4.0 { return true; }
    let games = (this.demo_games ?? 0) + 1;
    let fresh = start(0);
    for key in fresh.keys() { this[key] = fresh[key]; }
    this.demo_games = games; this.demo_rest = (); this.demo_bowl = ();
    // (Each side starts in turn)
    this.turn = 1 + games % 2;
    true
}
