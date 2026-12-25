// Backgammon. Goos 0 to 14 are side 1's, and 15 to 29 side 2's. `places` has the goos on each of 26 places as side 1 counts
// them: 1 to 24 are the road, with side 1's home at 1 to 6, 25 is where side 1 starts again after a hit, and 0 where side 2
// does. Side 2 counts the other way: its place p is 25 - p. `off` has who is home and done with.
// Dice come from `chance`, a number each roll changes, so undoing never gives another roll. No rival ever looks at it.

fn start(puzzle) {
    let places = []; for i in 0..26 { places.push([]); }
    let n = 0;
    for side in 1..=2 { for part in [[24, 2], [13, 5], [8, 3], [6, 5]] { for k in 0..part[1] { places[if side == 1 { part[0] } else { 25 - part[0] }].push(n); n += 1; } } }
    #{ places: places, off: [[], []], turn: 0, dice: [], rolled: [], rolls: 0, chance: random(1000000) + 1, picked: -1, wait: 0.8, stuck: false, over: false, won: 0, quip: "", quip_left: 0.0, met: false }
}

/* ---- Rules, as the side to move counts: `me` and `foe` have how many on each place, 0 off and 25 out ---- */

fn counts(side) {
    let all = []; for i in 0..26 { all.push(0); }
    all[0] = this.off[side - 1].len();
    for p in 0..26 {
        let here = this.places[p];
        if here.is_empty() || (here[0] < 15) != (side == 1) { continue; }
        all[if side == 1 { p } else { 25 - p }] = here.len();
    }
    all
}
// Where a goo at `from` lands with a die, or -1
fn lands(me, foe, from, die) {
    if me[from] == 0 || (me[25] > 0 && from != 25) { return -1; }
    let to = from - die;
    if to > 0 { return if foe[25 - to] > 1 { -1 } else { to }; }
    // Off the board, once everybody is home: with the exact number, or when nobody is farther away
    for p in 7..=25 { if me[p] > 0 { return -1; } }
    if to < 0 { for p in from + 1..=6 { if me[p] > 0 { return -1; } } }
    0
}
// Whether so many dice can all be used
fn can_use(me, foe, dice) {
    if dice.is_empty() { return true; }
    let seen = -1;
    for d in 0..dice.len() {
        let die = dice[d];
        if die == seen { continue; }
        seen = die;
        let rest = dice; rest.remove(d);
        for from in 1..26 {
            if me[from] == 0 { continue; }
            let to = lands(me, foe, from, die);
            if to < 0 { continue; }
            if rest.is_empty() { return true; }
            let m = me; let f = foe;
            m[from] -= 1; m[to] += 1;
            if to > 0 && f[25 - to] == 1 { f[25 - to] = 0; f[25] += 1; }
            if can_use(m, f, rest) { return true; }
        }
    }
    false
}
// All a side can do, as [from, to, die]. As many dice as can be used must be, and the larger if it's only one
fn steps_of(me, foe, dice) {
    let all = [];
    let seen = -1;
    for d in 0..dice.len() {
        let die = dice[d];
        if die == seen { continue; }
        seen = die;
        for from in 1..26 { if me[from] > 0 { let to = lands(me, foe, from, die); if to >= 0 { all.push([from, to, die]); } } }
    }
    if dice.len() != 2 || dice[0] == dice[1] || all.is_empty() { return all; }
    let good = all.filter(|s| {
        let m = me; let f = foe;
        m[s[0]] -= 1; m[s[1]] += 1;
        if s[1] > 0 && f[25 - s[1]] == 1 { f[25 - s[1]] = 0; f[25] += 1; }
        can_use(m, f, [if s[2] == dice[0] { dice[1] } else { dice[0] }])
    });
    if !good.is_empty() { return good; }
    let large = all.filter(|s| s[2] == max(dice[0], dice[1]));
    if large.is_empty() { all } else { large }
}
fn steps_now() { steps_of(this.counts(this.turn), this.counts(3 - this.turn), this.dice) }

/* ---- Turns ---- */

fn die() { this.chance = (this.chance * 1103515245 + 12345) % 2147483648; (this.chance / 65536) % 6 + 1 }
fn roll() {
    let a = this.die(); let b = this.die();
    // (One die each says who starts, so never the same)
    if this.turn == 0 { while a == b { b = this.die(); } this.turn = if a > b { 1 } else { 2 }; }
    else { this.turn = 3 - this.turn; }
    this.rolled = [a, b];
    this.dice = if a == b { [a, a, a, a] } else { [a, b] };
    this.rolls += 1;
    this.picked = -1;
    this.wait = 0.8;
    sound("roll");
    if a == b && random(2) == 0 { this.rival_double(); }
    this.stuck = this.steps_now().is_empty();
    if this.stuck { this.wait = 1.9; if this.rivals_turn() { this.rival_says("stuck"); } }
}
fn rival_double() { if this.rivals_turn() { this.rival_says("double"); } }
fn step(from, to, die) {
    let side = this.turn;
    let at = |p| if side == 1 { p } else { 25 - p };
    let here = this.places[if side == 1 { from } else { 25 - from }];
    let id = here.pop();
    this.places[if side == 1 { from } else { 25 - from }] = here;
    if to == 0 { this.off[side - 1].push(id); sound("off"); }
    else {
        let p = if side == 1 { to } else { 25 - to };
        let there = this.places[p];
        if !there.is_empty() && (there[0] < 15) != (side == 1) {
            this.places[if side == 1 { 0 } else { 25 }].push(there[0]);
            there = [];
            sound("hit"); shake(0.12);
            this.rival_says(if side == 2 { "hit" } else { "ouch" });
        } else { sound("step"); }
        there.push(id);
        this.places[p] = there;
    }
    this.dice.remove(this.dice.index_of(die));
    this.picked = -1;
    this.wait = if this.rivals_turn() || demo() { 0.45 } else { 0.0 };
    if this.off[side - 1].len() == 15 {
        this.over = true; this.won = side; this.quip = ""; this.wait = 1.0;
        this.rival_says(if side == 2 { "win" } else { "lose" });
        sound(if this.rivals_turn() { "lose" } else { "win" });
        return;
    }
    if this.dice.is_empty() { this.wait = 0.6; } else if this.steps_now().is_empty() { this.stuck = true; this.wait = 1.3; }
}

fn on_frame(seconds) {
    if demo() && this.over && this.wait <= 0.0 { return this.demo_again(seconds); }
    let more = this.rival_frame(seconds);
    if !this.met { this.met = true; this.rival_says("start"); return true; }
    if this.wait > 0.0 { this.wait -= seconds; return true; }
    if this.over { return more; }
    if this.turn == 0 || this.dice.is_empty() || this.stuck { this.stuck = false; this.dice = []; this.roll(); return true; }
    if demo() { this.demo_moves(seconds); return true; }
    if !this.rivals_turn() { return more; }
    let to = this.think();
    if to != () { this.step(to[0], to[1], to[2]); }
    true
}

/* ---- The rivals ---- */
// Sprig walks anybody anywhere, but loves to send one back. The others look at every way to use the dice, and play what's
// worth the most: Granny Marl counts how far there is to go, safe places, and goos left alone, and the King also how
// likely each of those is to be hit, walls, and who is stuck behind them.

fn think() {
    let me = this.counts(this.turn); let foe = this.counts(3 - this.turn);
    let steps = steps_of(me, foe, this.dice);
    let skill = if demo() { 3 } else { level().skill };
    if skill == 1 {
        let hits = steps.filter(|s| s[1] > 0 && foe[25 - s[1]] == 1);
        return pick(if hits.is_empty() || random(3) == 0 { steps } else { hits });
    }
    let found = this.look_ahead("walk", "steps_from", [me, foe, this.dice, skill], #{ ahead: 1, now: 1, most: 400 });
    if !found.done { return (); }
    let best = found.steps[0][0];
    // (Only what the rules allow, whatever it found)
    for s in steps { if s == best { return best; } }
    steps[0]
}
fn steps_from(at) {
    let me = at[0]; let foe = at[1]; let dice = at[2]; let skill = at[3];
    let steps = steps_of(me, foe, dice);
    if steps.is_empty() { return [[[0, 0, 0], [foe, me, [], skill], worth(me, foe, skill)]]; }
    let all = [];
    for s in steps {
        let m = me; let f = foe; let rest = dice;
        m[s[0]] -= 1; m[s[1]] += 1;
        if s[1] > 0 && f[25 - s[1]] == 1 { f[25 - s[1]] = 0; f[25] += 1; }
        rest.remove(rest.index_of(s[2]));
        if m[0] == 15 { all.push([s, [f, m, [], skill], 1000.0, "over"]); }
        else if rest.is_empty() { all.push([s, [f, m, [], skill], worth(m, f, skill)]); }
        // (Going from the back first and from the front first come to the same, so it's only asked about once)
        else { all.push([s, [m, f, rest, skill], 0.0, "again"]); }
    }
    all
}
// How good it is for `me` that `foe` rolls next, in steps of the road
fn worth(me, foe, skill) {
    let mine = 0; let theirs = 0;
    let last = 0; let far = 0;
    for p in 1..26 { if me[p] > 0 { mine += p * me[p]; last = p; } if foe[p] > 0 { theirs += p * foe[p]; far = p; } }
    let worth = (theirs - mine) * 1.0 + me[0] * 1.0;
    // Past each other, it's only a race
    if last + far < 25 { return worth; }
    let chance = [0, 11, 12, 14, 15, 15, 17, 6, 6, 5, 3, 2, 3];
    let home = [0, 1.0, 2.5, 4.0, 6.0, 7.5, 6.5, 6.0, 3.0, 2.0, 1.5, 1.0, 1.0, 1.0, 1.0, 1.0, 1.5, 2.0, 3.0, 3.0, 5.0, 5.0, 3.0, 2.0, 0.0, 0.0];
    let closed = 0;
    for p in 1..7 { if foe[p] > 1 { closed += 1; } }
    let wall = 0; let longest = 0;
    for p in 1..25 {
        let n = me[p];
        if n > 1 {
            worth += if skill == 2 { 2.0 } else { home[p] };
            wall += 1;
            if wall > longest { longest = wall; }
            if n > 3 { worth -= (n - 3) * if skill == 2 { 0.7 } else { 1.5 }; }
            continue;
        }
        wall = 0;
        if n == 0 { continue; }
        if skill == 2 { if far > 25 - p { worth -= 4.0; } continue; }
        // Somebody alone: from everywhere the others could come from, how many of 36 rolls hit
        let miss = 1.0;
        for d in 1..13 { let q = 25 - p + d; if q <= 25 && foe[q] > 0 { miss *= 1.0 - chance[d] / 36.0; } }
        worth -= (1.0 - miss) * ((25 - p) * 0.5 + 2.0 + closed * 1.5);
    }
    if skill == 2 { return worth + foe[25] * 3.0; }
    // Walls hold those behind them, and somebody out has to get through my home
    if longest > 2 && far > 12 { worth += (longest - 2) * (longest - 1) * 1.6; }
    let shut = 0;
    for p in 1..7 { if me[p] > 1 { shut += 1; } }
    worth + foe[25] * (2.0 + shut * shut * 0.9) - me[25] * (2.0 + closed * closed * 0.9)
}

/* ---- The board, on its side for a phone ---- */
// Side 1's road starts at the lower left, 24, goes up to 13, across, and from 12 down to 1 at the lower right.
// Between 18 and 19 on the left, and 7 and 6 on the right, are the clouds where goos start again, and the dice.

fn across() { 12.4 }
fn slant() { 0.8 }
fn look() { camera_flat(0, 16.0, 12.0, 0, 0, 0, across()); }
fn to_x(x) { 0.5 + x / across() }
fn to_y(z) { 0.8 + z * slant() / across() }
fn row_deep() { 1.2 }
fn row_z(p) { let r = if p > 12 { p - 13 } else { 12 - p }; -7.55 + r * row_deep() + if r > 5 { 1.5 } else { 0.0 } }
fn bar_z() { -7.55 + 5.5 * row_deep() + 0.75 }
fn off_z() { 8.85 }
// Where the k-th of so many stands on a place, x, y, and z
fn stand(p, k, many) {
    if p == 0 || p == 25 { return [(if p == 0 { -1 } else { 1 }) * (4.9 - (k % 3) * 0.95), 0.42 + (k / 3) * 0.5, bar_z() - 0.05]; }
    let step = 1.04;
    // (After five they climb on top)
    let x = 5.15 - (k % 5) * step - (k / 5) * 0.5;
    [if p > 12 { -x } else { x }, 0.12 + (k / 5) * 0.62, row_z(p) + (k / 5) * 0.1]
}
fn rest(side, k) { [(if side == 1 { 1 } else { -1 }) * (5.3 - (k % 8) * 0.62), 0.05, off_z() + (k / 8) * 0.7] }

fn place_box(p) {
    if p == 0 || p == 25 { let x = if p == 0 { 0.03 } else { 0.67 }; return #{ x: x, y: to_y(bar_z()) - 0.055, w: 0.3, h: 0.1 }; }
    let h = row_deep() * slant() / across();
    #{ x: if p > 12 { 0.045 } else { 0.51 }, y: to_y(row_z(p)) - h / 2.0 - 0.008, w: 0.445, h: h }
}
fn off_box(side) { #{ x: if side == 1 { 0.51 } else { 0.03 }, y: to_y(off_z()) - 0.06, w: 0.46, h: 0.15 } }
fn as_place(p) { if this.turn == 1 { p } else { 25 - p } }
fn box_to(to) { if to == 0 { off_box(this.turn) } else { place_box(this.as_place(to)) } }

fn spots() {
    if this.over || this.wait > 0.0 || this.turn == 0 || this.dice.is_empty() || this.rivals_turn() { return []; }
    let steps = this.steps_now();
    let held = drag();
    let from = if held != () && held.id.starts_with("p") { parse_int(held.id.sub_string(1)) } else { this.picked };
    let all = []; let taken = [];
    for s in steps { if s[0] == from && !taken.contains(s[1]) { taken.push(s[1]); let b = this.box_to(s[1]); b.id = "to" + s[1]; b.aim = true; b.label = if s[1] == 0 { "Home, off the board" } else { "To place " + s[1] }; all.push(b); } }
    let seen = [];
    for s in steps { if !seen.contains(s[0]) && !taken.contains(s[0]) { seen.push(s[0]); let b = place_box(this.as_place(s[0])); b.id = "p" + s[0]; b.drag = true; b.label = if s[0] == 25 { "Goo in the clouds" } else { "Goo on place " + s[0] }; all.push(b); } }
    all
}
fn on_spot(id) {
    if this.wait > 0.0 || this.rivals_turn() || this.over { return false; }
    if id.starts_with("to") { return this.walk(this.picked, parse_int(id.sub_string(2))); }
    if !id.starts_with("p") { return false; }
    let from = parse_int(id.sub_string(1));
    let ends = [];
    for s in this.steps_now() { if s[0] == from && !ends.contains(s[1]) { ends.push(s[1]); } }
    if ends.is_empty() { return false; }
    if ends.len() == 1 { return this.walk(from, ends[0]); }
    this.picked = if this.picked == from { -1 } else { from };
    sound("pick");
    "keep"
}
fn on_drop(id, over) { if !id.starts_with("p") || !over.starts_with("to") { false } else { this.walk(parse_int(id.sub_string(1)), parse_int(over.sub_string(2))) } }
fn walk(from, to) {
    if this.wait > 0.0 || this.rivals_turn() || this.over { return false; }
    // (Off the board with the smaller die that does it)
    let best = ();
    for s in this.steps_now() { if s[0] == from && s[1] == to && (best == () || s[2] < best[2]) { best = s; } }
    if best == () { return false; }
    this.step(best[0], best[1], best[2]);
    true
}

/* ---- Telling ---- */

fn left(side) { let c = this.counts(side); let n = 0; for p in 1..26 { n += p * c[p]; } n }
fn finished() {
    if demo() || !this.over || this.wait > 0.0 { return false; }
    let kept = 15 - this.off[2 - this.won].len();
    #{ won: this.won == 1 || !this.rivals_play(), text: side_does(this.won, "win", "wins") + ", with " + kept + (if kept == 1 { " goo" } else { " goos" }) + " still out there." }
}
fn rivals_play() { level().rival != () }
fn told() {
    if this.over { return "Everybody is home!"; }
    if this.turn == 0 { return "Who starts?"; }
    let who = side_look(this.turn).who;
    if this.stuck { return who + if who == "You" { " have nowhere to go" } else { " has nowhere to go" }; }
    if this.rivals_turn() { return who + " is thinking…"; }
    if this.picked >= 0 { return "Where to?"; }
    if this.rolls == 1 && this.wait > 0.0 { return side_does(this.turn, "start", "starts"); }
    if this.counts(this.turn)[25] > 0 { return "Back in from the clouds first"; }
    if demo() || rival() == () { who + "'s turn" } else { "Your turn" }
}
fn status() { if this.over { "" } else { this.told() } }

/* ---- Drawing ---- */

fn draw_place() {
    if model("board") {
        solid_block(#{ y: -2.4, w: 40, h: 1, d: 60, color: "ground", look: "grass" });
        for i in 0..26 {
            // Mushrooms that glow, above and below the board
            let x = (luck(i) - 0.5) * 12.0; let z = if i % 2 == 0 { -10.0 - luck(i + 40) * 2.5 } else { 11.4 + luck(i + 40) * 2.0 };
            let s = 0.5 + luck(i + 80) * 0.7;
            solid_can(#{ x: x, y: -1.9 + s * 0.4, z: z, w: s * 0.35, h: s * 0.9, color: "stem" });
            solid_ball(#{ x: x, y: -1.9 + s * 0.9, z: z, w: s * 1.2, h: s * 0.7, d: s * 1.2, color: if i % 3 == 0 { "glow" } else { "cap" } });
        }
        let top = -8.5; let foot = 9.95;
        let mid = (top + foot) / 2.0; let deep = foot - top;
        solid_block(#{ y: -1.5, z: mid, w: 12.9, h: 0.9, d: deep + 1.4, round: 0.3, color: "slab", look: "rock" });
        solid_block(#{ y: -0.45, z: mid, w: 12.0, h: 0.7, d: deep, round: 0.1, color: "board" });
        for side in [-1, 1] { solid_block(#{ x: side * 6.0, y: -0.25, z: mid, w: 0.34, h: 1.1, d: deep + 0.3, round: 0.14, color: "edge", look: "jelly" }); }
        for z in [top, 8.0, foot] { solid_block(#{ y: -0.25, z: z, w: 12.3, h: if z == 8.0 { 0.8 } else { 1.1 }, d: 0.3, round: 0.13, color: "edge", look: "jelly" }); }
        solid_block(#{ y: -0.2, z: 9.0, w: 0.26, h: 0.6, d: 1.9, round: 0.1, color: "edge", look: "jelly" });
        for x in [-1, 1] { for z in [top, foot] { solid_ball(#{ x: x * 6.0, y: 0.35, z: z, size: 0.6, color: "gold" }); } }
        // The road's places: spikes of candy glass, set in the board
        for p in 1..25 {
            let z = row_z(p); let s = if p > 12 { -1 } else { 1 };
            solid_can(#{ x: s * 3.1, y: -0.1, z: z, w: 0.3, h: 5.4, d: 1.06, top: 0.12, roll: s * 90, color: if p % 2 == 0 { "road1" } else { "road2" } });
            solid_ball(#{ x: s * 0.4, y: -0.06, z: z, size: 0.2, color: "gold" });
        }
        // A bank of clouds across the middle
        for i in 0..15 { let x = -5.4 + i * 0.77; solid_ball(#{ x: x, y: 0.0, z: bar_z() + (i % 2) * 0.16 - 0.05, w: 1.25, h: 0.62 + (i % 3) * 0.1, d: 1.25, color: "bar" }); }
        end_model();
    }
    solid_model("board", #{});
}
fn make_die(n) {
    if !model("die" + n) { return; }
    solid_block(#{ w: 1, h: 1, d: 1, round: 0.2, color: "light" });
    // The number on top, and others on the sides that show
    let sides = [n, n % 6 + 1, (n + 2) % 6 + 1];
    if sides[1] == 7 - n { sides[1] = (n + 1) % 6 + 1; }
    if sides[2] == 7 - n || sides[2] == sides[1] { sides[2] = (n + 3) % 6 + 1; }
    for k in 0..3 { for p in pip_places(sides[k]) {
        let a = p[0] * 0.25; let b = p[1] * 0.25;
        let c = if sides[k] == 1 { "red" } else { "ink" };
        if k == 0 { solid_ball(#{ x: a, y: 0.49, z: b, w: 0.2, h: 0.07, d: 0.2, color: c }); }
        else if k == 1 { solid_ball(#{ x: a, y: b, z: 0.49, w: 0.2, h: 0.2, d: 0.07, color: c }); }
        else { solid_ball(#{ x: 0.49, y: a, z: b, w: 0.07, h: 0.2, d: 0.2, color: c }); }
    } }
    end_model();
}
fn draw_dice() {
    if this.rolled.is_empty() { return; }
    let g = 1.0 - changed("rolls", this.rolls);
    let used = if this.rolled[0] == this.rolled[1] { 4 - this.dice.len() } else { 0 };
    for k in 0..2 {
        let n = this.rolled[k];
        make_die(n);
        let gone = if this.rolled[0] == this.rolled[1] { used >= (k + 1) * 2 } else { !this.dice.contains(n) };
        let side = if this.turn == 1 { 1 } else { -1 };
        let x = (k - 0.5) * 1.35 + side * (1.0 - g) * 5.0;
        solid_model("die" + n, #{ x: x, y: 0.8 + abs(sin(g * 9.42)) * (1.0 - g) * 1.8 - if gone { 0.4 } else { 0.0 }, z: bar_z(), turn: (k * 30 - 12) + (1.0 - g) * 500, tilt: (1.0 - g) * 620, size: glide("die" + k, if gone { 0.6 } else { 0.95 }) });
    }
    // (Four of a kind: how many are left)
    if this.rolled[0] == this.rolled[1] && this.dice.len() > 0 && g > 0.9 { let at = on_screen(0, 0.8, bar_z() + 1.0); let w = 0.1; rect(at.x - w / 2.0, at.y - 0.022, w, 0.044, 0.022, "shade"); text("×" + this.dice.len(), at.x, at.y + 0.001, 0.034, "light"); }
}
fn draw_goo(id, to, up, glad, lit, looks) {
    let side = if id < 15 { 1 } else { 2 };
    let l = looks[side - 1];
    let x = glide("x" + id, to[0]); let z = glide("z" + id, to[2]);
    let far = abs(x - to[0]) + abs(z - to[2]);
    let y = glide("y" + id, to[1]) + min(far, 2.4) * 0.6 + up;
    let it = #{ name: "goo" + id, x: x, y: y, z: z, size: 1.06, tilt: -16, color: l.color, eyes: l.eyes, mood: if far > 0.4 { "surprised" } else if glad { "joy" } else { ["happy", "", "happy", "sleepy"][id % 4] }, turn: (id * 47 % 30) - 15 };
    // (The other side wears spots, so color isn't all that tells them apart)
    if side == 2 { it.marks = "spots"; it.mark = "light"; }
    if lit { it.glow = 0.25; }
    solid_goo(it);
}

fn draw() {
    look();
    draw_place();
    let looks = [side_look(1), side_look(2)];
    let mine = !this.over && this.wait <= 0.0 && this.turn > 0 && !this.dice.is_empty() && (demo() || !this.rivals_turn());
    let steps = if mine { this.steps_now() } else { [] };
    let held = drag();
    let from = if held != () && held.id.starts_with("p") { parse_int(held.id.sub_string(1)) } else { this.picked };
    let can = []; let goals = [];
    for s in steps { let p = this.as_place(s[0]); if !can.contains(p) { can.push(p); } if s[0] == from && !goals.contains(s[1]) { goals.push(s[1]); } }
    for p in 0..26 {
        let here = this.places[p];
        for k in 0..here.len() {
            let to = stand(p, k, here.len());
            let top = k == here.len() - 1 && can.contains(p);
            let own = top && from >= 0 && p == this.as_place(from);
            if top { solid_can(#{ x: to[0], y: to[1] - 0.02, z: to[2], w: 1.2, h: 0.08, round: 0.03, color: if own { "light" } else { "gold" } }); }
            if own && held != () { draw_goo(here[k], [to[0] + held.dx * across(), to[1] + 0.8, to[2] + held.dy * across() / slant()], 0.0, false, true, looks); continue; }
            draw_goo(here[k], to, if own { 0.5 } else if top { abs(wave(2.2, p)) * 0.12 } else { 0.0 }, false, top, looks);
        }
    }
    for side in 1..=2 { for k in 0..this.off[side - 1].len() { let id = this.off[side - 1][k]; draw_goo(id, rest(side, k), 0.0, true, false, looks); } }
    // Where the one that's picked can go, and where letting go now would put it
    let onto = if held != () { held.over ?? "" } else { (aimed() ?? #{ id: "" }).id ?? "" };
    for to in goals {
        let at = if to == 0 { rest(this.turn, min(this.off[this.turn - 1].len(), 14)) } else { let p = this.as_place(to); let n = this.places[p].len(); let foe = n == 1 && (this.places[p][0] < 15) != (this.turn == 1); stand(p, if foe { 0 } else { n }, n) };
        solid_can(#{ x: at[0], y: at[1] + 0.06, z: at[2], w: if onto == "to" + to { 1.4 } else { 1.0 + 0.12 * wave(3.0, 0) }, h: if onto == "to" + to { 0.24 } else { 0.14 }, round: 0.06, color: if onto == "to" + to { "light" } else { mix("gold", "light", 0.3 + 0.3 * wave(3.0, 0)) } });
    }
    this.draw_dice();
    this.draw_rivals(0.012, this.told(), ["" + this.left(1) + " to go", "" + this.left(2) + " to go"]);
}

/* ---- A demo ---- */
// Both sides play as the King of Gloom does. Each goo is picked, with where it can go lit up, before it walks, and one
// game follows another for ever

fn rival() { let n = if demo() { 2 } else { level().rival }; if n == () { () } else { content("rivals")[n] } }
fn rivals_turn() { this.turn == 2 && (demo() || level().rival != ()) }
fn side_look(side) {
    let foe = rival();
    if side == 1 { #{ who: if foe == () || demo() { "Blue" } else { "You" }, color: "blue", eyes: "round" } } else { foe ?? #{ who: "Red", color: "red", eyes: "slits", hat: "flower", hat_color: "#ffd23f" } }
}

fn demo_moves(seconds) {
    if this.demo_move == () {
        let to = this.think();
        if to != () { this.demo_move = to; this.demo_t = 0.0; }
        return;
    }
    this.demo_t += seconds;
    let to = this.demo_move;
    if this.demo_t >= 0.2 && this.picked != to[0] { this.picked = to[0]; sound("pick"); }
    if this.demo_t < 1.2 { return; }
    this.demo_move = ();
    // (Only what the rules still allow)
    for s in this.steps_now() { if s == to { this.step(s[0], s[1], s[2]); return; } }
    this.picked = -1;
}
// The winners stay to be looked at for a while, and then everybody walks back to where they start
fn demo_again(seconds) {
    this.rival_frame(seconds);
    if this.demo_rest == () { this.demo_rest = 0.0; fireworks(["gold", "light", "blue"], 0.5); }
    this.demo_rest += seconds;
    if this.demo_rest < 4.0 { return true; }
    let fresh = start(0);
    for key in fresh.keys() { this[key] = fresh[key]; }
    this.demo_rest = (); this.demo_move = ();
    true
}
