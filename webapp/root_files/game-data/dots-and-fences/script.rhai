// Dots and Fences. Gardens are numbered row by row. Fences are too: first those that lie across, `size` to a row, and then
// those that go down, `size + 1` to a row. `fences` and `gardens` say whose each is, 0 for nobody's, and `sides` how many
// fences each garden has.

fn start(puzzle) {
    let n = level().size;
    let fences = []; fences.pad(2 * n * (n + 1), 0);
    let gardens = []; gardens.pad(n * n, 0);
    #{ size: n, fences: fences, gardens: gardens, sides: gardens, turn: 1, wait: 0.5, last: -1, row: 0, won: 0, over: false, quip: "", quip_left: 0.0, met: false }
}

// The one or two gardens beside a fence, and the four fences around a garden
fn beside(n, f) {
    let all = [];
    let lying = n * (n + 1);
    if f < lying { if f >= n { all.push(f - n); } if f < n * n { all.push(f); } }
    else { let k = f - lying; let row = k / (n + 1); let col = k % (n + 1); if col > 0 { all.push(row * n + col - 1); } if col < n { all.push(row * n + col); } }
    all
}
fn around_garden(n, g) { let down = n * (n + 1) + g / n * (n + 1) + g % n; [g, g + n, down, down + 1] }

/* ---- Playing ---- */

fn build(f) {
    let n = this.size;
    this.fences[f] = this.turn;
    this.last = f;
    let closed = 0;
    for g in beside(n, f) {
        this.sides[g] += 1;
        if this.sides[g] == 4 {
            this.gardens[g] = this.turn;
            closed += 1;
            // The goo comes over from its side's place at the top
            glide_from("gx" + g, if this.turn == 1 { 0.03 } else { 0.84 }); glide_from("gy" + g, 0.12);
            let at = garden_box(n, g);
            burst(at.x + at.w / 2.0, at.y + at.w / 2.0, side_look(this.turn).color, 10);
        }
    }
    this.row = if closed > 0 { this.row + closed } else { 0 };
    if closed == 0 {
        sound(if this.turn == 1 { "build" } else { "theirs" });
        this.turn = 3 - this.turn;
        this.wait = 0.55;
        return;
    }
    sound(if this.turn == 1 || rival() == () { "claim" } else { "lost" });
    this.wait = 0.4;
    if this.gardens.contains(0) {
        if this.row == 1 || this.row == 5 { this.rival_says(if this.turn == 1 { "ouch" } else if this.row == 5 { "many" } else { "claim" }); }
        return;
    }
    this.over = true;
    let by = this.count(1) - this.count(2);
    this.won = if by > 0 { 1 } else if by < 0 { 2 } else { 0 };
    this.quip = "";
    this.rival_says(if this.won == 2 { "win" } else { "lose" });
    sound(if this.won == 2 && rival() != () { "lose" } else { "win" });
    this.wait = 0.9;
}
fn count(side) { let n = 0; for g in this.gardens { if g == side { n += 1; } } n }

fn on_frame(seconds) {
    if demo() { return this.demo_frame(seconds); }
    let more = this.rival_frame(seconds);
    if !this.met { this.met = true; this.rival_says("start"); return true; }
    if this.wait > 0.0 { this.wait -= seconds; more = true; }
    if this.over || !this.rivals_turn() { return more; }
    let f = this.think();
    if f >= 0 && this.wait <= 0.0 { this.build(f); }
    true
}

/* ---- The demo ---- */
// The game plays itself: each side's fence shows under its color for a moment before it's built, and a new game follows
// each one, with the other side starting it.

// A demo is Blue against the King of Gloom, both as good as the King. (These replace the shared ones.)
fn skill() { if demo() { 3 } else { level().skill } }
fn rival() { if demo() { return content("rivals")[2]; } let n = level().rival; if n == () { () } else { content("rivals")[n] } }
fn rivals_turn() { this.turn == 2 && rival() != () }
fn side_look(side) {
    let foe = rival();
    if side == 1 { #{ who: if foe == () || demo() { "Blue" } else { "You" }, color: if has_color("blue") { "blue" } else { "#2f8bff" }, eyes: "round" } } else { foe ?? #{ who: "Red", color: if has_color("red") { "red" } else { "#e5483f" }, eyes: "slits", hat: "flower", hat_color: "#ffd23f" } }
}

fn demo_new(first) {
    let fresh = start(());
    for key in fresh.keys() { this[key] = fresh[key]; }
    // (The biggest board, whichever was being played)
    let n = 5;
    this.size = n;
    let fences = []; fences.pad(2 * n * (n + 1), 0);
    let gardens = []; gardens.pad(n * n, 0);
    this.fences = fences; this.gardens = gardens; this.sides = gardens;
    this.turn = first; this.wait = 0.0; this.demo_on = true; this.demo_first = first; this.demo_pick = -1; this.demo_wait = 1.2; this.met = true;
    this.rival_says("start");
}
fn demo_frame(seconds) {
    if this.demo_on != true { this.demo_new(1); }
    this.rival_frame(seconds);
    if this.demo_pick >= 0 {
        this.demo_wait -= seconds;
        if this.demo_wait <= 0.0 { let f = this.demo_pick; this.demo_pick = -1; this.build(f); this.demo_wait = if this.over { 4.0 } else { 0.35 }; }
        return true;
    }
    this.demo_wait -= seconds;
    if this.over { if this.demo_wait <= 0.0 { this.demo_new(3 - this.demo_first); } return true; }
    // (It thinks while the last move is still being looked at)
    let f = this.think();
    if f >= 0 && this.demo_wait <= 0.0 { this.demo_pick = f; this.demo_wait = if this.row > 0 { 0.7 } else { 1.0 }; }
    true
}

/* ---- The rival ---- */
// Everybody closes a garden when they can, and Sprig sometimes forgets. While there are fences that give nothing away, Granny
// Marl takes any of those unless her mind wanders, and the King looks ahead to who will run out of them. After that it's all rows: opening one gives
// it away, and the King may leave the end of a row, so that the other side has to open the next.

fn think() {
    let n = this.size;
    let skill = skill();
    if this.wait > 0.0 && skill < 3 { return -1; }
    let open = [];
    let closing = [];
    let safe = [];
    for f in 0..this.fences.len() {
        if this.fences[f] != 0 { continue; }
        open.push(f);
        let most = 0;
        for g in beside(n, f) { most = max(most, this.sides[g]); }
        if most == 3 { closing.push(f); } else if most < 2 { safe.push(f); }
    }
    if skill == 1 {
        if closing.len() > 0 && random(5) > 0 { return pick(closing); }
        return if safe.len() > 0 && random(3) > 0 { pick(safe) } else { pick(open) };
    }
    if closing.len() > 0 {
        if skill == 3 && safe.is_empty() { let f = this.leave_some(closing); if f >= 0 { return f; } }
        if skill < 3 || closing.len() == 1 { return closing[0]; }
        // The shorter piece first, so there's an end left to think about
        let best = closing[0]; let least = 1000;
        for f in closing { let long = this.piece(f); if long < least { least = long; best = f; } }
        return best;
    }
    if safe.len() > 0 {
        if skill == 3 && safe.len() <= 11 {
            let found = this.look_ahead("fences", "steps_from", [this.fences.map(|f| if f == 0 { 0 } else { 1 }), this.sides], #{ ahead: 11, now: 6, most: 800 });
            return if found.done { pick(found.steps)[0] } else { -1 };
        }
        return pick(if skill == 2 && random(9) == 0 { open } else { safe });
    }
    // Opens what costs the least, which Granny Marl only guesses at
    let rows = rows_of(n, this.fences, this.sides);
    if rows.is_empty() { return pick(open); }
    let best = rows[0];
    let least = 1000;
    for i in 0..rows.len() {
        let rest = rows; rest.remove(i);
        let cost = if skill == 3 { gives(rows[i], opening(rest)) } else { rows[i].long + random(2) };
        if cost < least { least = cost; best = rows[i]; }
    }
    // (Two gardens are opened between them, so the end of the row can't be left over)
    if skill == 3 && best.long == 2 { for f in around_garden(n, best.has[0]) { if this.fences[f] == 0 && beside(n, f).contains(best.has[1]) { return f; } } }
    pick(best.open)
}

// Rows of gardens with two fences each, side by side with nothing between them: #{ long, ring, has, open }. A ring has no ends
fn rows_of(n, fences, sides) {
    let all = [];
    let seen = [];
    seen.pad(sides.len(), false);
    for g in 0..sides.len() {
        if seen[g] || sides[g] != 2 { continue; }
        let has = [g]; seen[g] = true;
        let open = [];
        let ring = true;
        let k = 0;
        while k < has.len() {
            for f in around_garden(n, has[k]) {
                if fences[f] != 0 { continue; }
                if !open.contains(f) { open.push(f); }
                let next = -1;
                for b in beside(n, f) { if b != has[k] { next = b; } }
                if next < 0 || sides[next] != 2 { ring = false; } else if !seen[next] { seen[next] = true; has.push(next); }
            }
            k += 1;
        }
        all.push(#{ long: has.len(), ring: ring && has.len() > 3, has: has, open: open });
    }
    all.sort(|a, b| a.long - b.long + (if a.ring { 1 } else { 0 }) - if b.ring { 1 } else { 0 });
    all
}
// How many more the other side gets when a row is opened for it, where `rest` is what opening the ones left is worth to
// whoever has to. It takes them all, or leaves the last two (four of a ring) to make this side open again
fn gives(row, rest) {
    let all = row.long + rest;
    if row.long < 3 { return all; }
    let left = if row.ring { 8 } else { 4 };
    max(all, row.long - left - rest)
}
// What it's worth to have to open these rows, the shortest first
fn opening(rows) {
    let worth = 0;
    for i in 0..rows.len() { worth = -gives(rows[rows.len() - 1 - i], worth); }
    worth
}

// How many gardens follow one after another from a fence that closes one
fn piece(f) {
    let n = this.size;
    let sides = this.sides;
    let long = 0;
    while f >= 0 {
        let next = -1;
        for g in beside(n, f) {
            sides[g] += 1;
            if sides[g] == 4 { long += 1; } else if sides[g] == 3 { for o in around_garden(n, g) { if o != f && this.fences[o] == 0 { next = o; } } }
        }
        f = next;
    }
    long
}

// A fence that leaves the end of the row being taken, when it's better to have the other side open the next one. -1 when it isn't
fn leave_some(closing) {
    let n = this.size;
    // What this row still has, taken one after another
    let fences = this.fences;
    let sides = this.sides;
    let order = [];
    let more = true;
    while more {
        more = false;
        for f in 0..fences.len() {
            if fences[f] != 0 { continue; }
            let ends = 0;
            for g in beside(n, f) { if sides[g] == 3 { ends += 1; } }
            if ends > 0 { order.push([f, ends]); fences[f] = 1; for g in beside(n, f) { sides[g] += 1; } more = true; break; }
        }
    }
    let rest = opening(rows_of(n, fences, sides));
    let gardens = 0;
    for g in 0..sides.len() { if sides[g] == 4 && this.sides[g] < 4 { gardens += 1; } }
    let ring = closing.len() == 2 && gardens == 4 && order.len() == 3;
    if ring && rest < -4 { return order_middle(n, this.fences, this.sides); }
    if gardens == 2 && closing.len() == 1 && rest < -2 {
        // The far end of the two: the last open fence of the second garden
        let far = -1;
        for g in beside(n, closing[0]) { if this.sides[g] != 3 { far = g; } }
        if far < 0 { return -1; }
        for f in around_garden(n, far) { if f != closing[0] && this.fences[f] == 0 { return f; } }
    }
    -1
}
// Of four in a row that are closed at both ends, the fence in the middle, which leaves two pairs
fn order_middle(n, fences, sides) {
    for f in 0..fences.len() { if fences[f] == 0 { let b = beside(n, f); if b.len() == 2 && sides[b[0]] == 2 && sides[b[1]] == 2 { return f; } } }
    -1
}

// For look_ahead: the fences that give nothing away, until there are none. Then who has to open a row pays for it
fn steps_from(at) {
    let n = this.size;
    let safe = [];
    for f in 0..at[0].len() { if at[0][f] == 0 && beside(n, f).all(|g| at[1][g] < 2) { safe.push(f); } }
    let all = [];
    for f in safe {
        let fences = at[0]; fences[f] = 1;
        let sides = at[1];
        for g in beside(n, f) { sides[g] += 1; }
        let left = false;
        for o in safe { if o != f && beside(n, o).all(|g| sides[g] < 2) { left = true; break; } }
        if left { all.push([f, [fences, sides], 0]); } else { all.push([f, [fences, sides], -opening(rows_of(n, fences, sides)), "over"]); }
    }
    all
}

/* ---- What can be pressed ---- */

fn top() { 0.305 }
fn step_of(n) { 0.9 / n }
fn garden_box(n, g) { let s = step_of(n); #{ x: 0.05 + g % n * s, y: top() + g / n * s, w: s, h: s } }
// The two ends of a fence
fn ends(n, f) {
    let s = step_of(n);
    let lying = n * (n + 1);
    if f < lying { let x = 0.05 + f % n * s; let y = top() + f / n * s; [x, y, x + s, y] }
    else { let k = f - lying; let x = 0.05 + k % (n + 1) * s; let y = top() + k / (n + 1) * s; [x, y, x, y + s] }
}
fn spots() {
    let all = [];
    if demo() || this.over || this.rivals_turn() { return all; }
    let n = this.size;
    let s = step_of(n);
    for f in 0..this.fences.len() {
        if this.fences[f] != 0 { continue; }
        let e = ends(n, f);
        let lies = e[1] == e[3];
        let row = if lies { f / n } else { (f - n * (n + 1)) / (n + 1) };
        let col = if lies { f % n } else { (f - n * (n + 1)) % (n + 1) };
        let long = s * 0.6; let wide = s * 0.4;
        all.push(#{ id: "f" + f, aim: true, x: (e[0] + e[2]) / 2.0 - if lies { long } else { wide } / 2.0, y: (e[1] + e[3]) / 2.0 - if lies { wide } else { long } / 2.0, w: if lies { long } else { wide }, h: if lies { wide } else { long },
            label: (if lies { "Across, row " } else { "Down, row " }) + (row + 1) + ", number " + (col + 1) });
    }
    all
}
fn on_spot(id) {
    let f = parse_int(id.sub_string(1));
    if this.over || this.rivals_turn() || this.fences[f] != 0 { return false; }
    this.build(f);
    true
}

/* ---- Telling ---- */

fn finished() {
    if demo() || !this.over || this.wait > 0.0 { return false; }
    let a = this.count(1);
    let b = this.count(2);
    if this.won == 0 { return "A draw, " + a + " gardens each."; }
    #{ won: this.won == 1 || rival() == (), text: side_does(this.won, "win", "wins") + ", " + max(a, b) + " to " + min(a, b) + "!" }
}
fn told() {
    if this.over { return "Every garden is taken"; }
    if this.rivals_turn() { return side_look(2).who + if this.row > 0 { " builds again…" } else { " is thinking…" }; }
    if demo() { return side_look(this.turn).who + "'s turn" + if this.row > 0 { " again" } else { "" }; }
    (if rival() == () { side_look(this.turn).who + "'s turn" } else { "Your turn" }) + if this.row > 0 { " again" } else { "" }
}
fn status() { if this.over { "" } else { this.told() + ". " + side_look(1).who + " " + this.count(1) + ", " + side_look(2).who + " " + this.count(2) } }

/* ---- Drawing ---- */

fn draw() {
    let n = this.size;
    let s = step_of(n);
    let looks = [side_look(1), side_look(2)];
    tray(0.03, top() - 0.02, 0.94, 0.94, "floor", "frame");
    for g in 0..n * n {
        let c = garden_box(n, g);
        let whose = this.gardens[g];
        let green = if (g / n + g % n) % 2 == 0 { "grass" } else { "grass2" };
        rect(c.x + 0.012, c.y + 0.012, s - 0.024, s - 0.024, 0.025, if whose == 0 { green } else { mix(looks[whose - 1].color, "#ffffff", 0.55) });
        if whose == 0 {
            // A flower waits for whoever moves in
            let p = s * 0.17;
            let x = c.x + s * (0.25 + 0.4 * luck(g + 3)); let y = c.y + s * (0.25 + 0.4 * luck(g + 40));
            sign("flower", x + 0.002 * wave(0.8, g), y, p, p, ["petal", "light", "gold"][g % 3]);
        }
    }
    // Open places, then what's built
    let may = !this.over && (demo() || !this.rivals_turn());
    let long = this.fences.len();
    for f in 0..long {
        let e = ends(n, f);
        if this.fences[f] == 0 { for k in 1..5 { let t = k / 5.0; let r = if may { 0.0055 } else { 0.004 }; plain_oval(e[0] + (e[2] - e[0]) * t - r, e[1] + (e[3] - e[1]) * t - r, r * 2.0, r * 2.0, "gap"); } }
    }
    // The fence a finger is at, to build on letting go
    // (In a demo, the fence about to be built)
    let at = if demo() { if this.demo_pick != () && this.demo_pick >= 0 { #{ id: "f" + this.demo_pick } } else { () } } else { aimed() };
    if at != () && may {
        let e = ends(n, parse_int(at.id.sub_string(1))); let color = looks[this.turn - 1].color;
        line(e[0], e[1], e[2], e[3], 0.075, fade("#ffffff", 0.85)); line(e[0], e[1], e[2], e[3], 0.042, fade(color, 0.75));
    }
    for f in 0..long {
        let whose = this.fences[f];
        if whose == 0 { continue; }
        let e = ends(n, f);
        let g = grow("f" + f);
        let mx = (e[0] + e[2]) / 2.0; let my = (e[1] + e[3]) / 2.0;
        let hx = (e[2] - e[0]) / 2.0 * g; let hy = (e[3] - e[1]) / 2.0 * g;
        if f == this.last && !this.over { line(mx - hx, my - hy, mx + hx, my + hy, 0.052, fade("gold", 0.8)); }
        let color = mix(looks[whose - 1].color, "#ffffff", 0.2);
        tube([[mx - hx, my - hy], [mx + hx, my + hy]], 0.026, color);
        // Blue's fences have round knobs, and the other side's have bars across
        for k in [-0.45, 0.0, 0.45] { let x = mx + hx * k; let y = my + hy * k; if whose == 1 { oval(x - 0.0165, y - 0.0165, 0.033, 0.033, color); } else { rect(x - if hy == 0.0 { 0.007 } else { 0.021 }, y - if hy == 0.0 { 0.021 } else { 0.007 }, if hy == 0.0 { 0.014 } else { 0.042 }, if hy == 0.0 { 0.042 } else { 0.014 }, 0.006, color); } }
    }
    for i in 0..(n + 1) * (n + 1) { oval(0.05 + i % (n + 1) * s - 0.021, top() + i / (n + 1) * s - 0.021, 0.042, 0.042, "post"); }
    for g in 0..n * n {
        let whose = this.gardens[g];
        if whose == 0 { continue; }
        let c = garden_box(n, g);
        let w = s * 0.6;
        let look = looks[whose - 1];
        let x = glide("gx" + g, c.x + s * 0.2); let y = glide("gy" + g, c.y + s * 0.24);
        let far = min(abs(x - c.x - s * 0.2) + abs(y - c.y - s * 0.24), 1.0);
        lift(0.004 + far * 0.05);
        let mood = if this.over && this.won > 0 { if whose == this.won { "joy" } else { "sad" } } else if far > 0.02 { "joy" } else { ["", "", "sleepy"][g % 3] };
        side_goo(look, "g" + g, x, y - abs(sin(far * 9.0)) * 0.03, w, #{ mood: mood, loose: 0.8 });
        lift(0);
    }
    this.draw_rivals(0.02, this.told(), [this.count(1), this.count(2)]);
}
