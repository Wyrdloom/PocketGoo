// Goo Hotel. Every guest gets a room, from what each one wants and can't stand. `plan` is a hotel: f floors with c rooms each,
// feats (what's in each room, or -1, and -2 for a room that's shut), cast (which guests), clues, and answer (each guest's
// room). Rooms count from the left, from the ground floor up. A clue is [what, guest, other]: about its guest's own room, floor,
// nofloor, end, noend, has, hasnt, by, and about two guests' rooms, next, gap, apart, over, higher, same, other.
//
// A set of rooms is a number with a part for each room. What's known is one such set for each guest, and `learn` narrows
// them until nothing more follows. A hotel is only made when that leads to one room for everybody, so nobody ever guesses.

fn theme() { #{ button: "#e2557f", good: "#2f9e55", star: "#ffc83d", path: "#ffe9b0", shade: "#1b1236d8" } }
fn journey() { let pages = []; for l in content("hotels") { pages.push(l.name); } #{ pages: pages, each: 10, called: "Night", wild: "Late Check-In", more: "Late check-ins" } }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, time: 0.0, setup: 0,
        plan: #{}, land: 0, at: [], marks: [], pencil: false, chosen: -1, moves: 0, hints: 0, tip: (), won: 0, end: 0.0, says: "", says_time: 0.0
    };
    game.trek.screen = "map";
    game.load(1);
    game.tell("start");
    game
}

/* ---- Reasoning ---- */

fn is_own(what) { what in #{ floor: 0, nofloor: 0, end: 0, noend: 0, has: 0, hasnt: 0, by: 0 } }
fn rooms_of(g) { let all = 0; for r in 0..g.feats.len() { if g.feats[r] > -2 { all += 1 << r; } } all }
fn without(all, some) { all ^ (all & some) }
fn one_bit(m) { m != 0 && (m & (m - 1)) == 0 }
fn which(m) { for i in 0..16 { if m == 1 << i { return i; } } -1 }
// The rooms a guest's own wish leaves
fn own_rooms(g, clue) {
    let all = 0; let x = clue[2];
    for r in 0..g.feats.len() {
        let c = r % g.c; let edge = c == 0 || c == g.c - 1;
        if switch clue[0] { "floor" => r / g.c == x, "nofloor" => r / g.c != x, "end" => edge, "noend" => !edge, "has" => g.feats[r] == x, "by" => (c > 0 && g.feats[r - 1] == x) || (c < g.c - 1 && g.feats[r + 1] == x), _ => g.feats[r] != x } { all += 1 << r; }
    }
    all
}
// Whether two rooms go together, for a wish about somebody else
fn fits_together(g, what, a, b) {
    if a == b { return false; }
    let fa = a / g.c; let fb = b / g.c; let beside = fa == fb && abs(a - b) == 1;
    switch what { "next" => beside, "gap" => fa == fb && abs(a - b) == 2, "apart" => !beside, "over" => a - b == g.c, "higher" => fa > fb, "same" => fa == fb, _ => fa != fb }
}
// For each kind of wish and each room, the rooms that go with it: first for the other guest, then for the one who wishes
fn tables(g) {
    let n = g.f * g.c; let all = #{};
    for what in ["next", "gap", "apart", "over", "higher", "same", "other"] {
        let to = []; let from = [];
        for a in 0..n { let x = 0; let y = 0; for b in 0..n { if fits_together(g, what, a, b) { x += 1 << b; } if fits_together(g, what, b, a) { y += 1 << b; } } to.push(x); from.push(y); }
        all[what] = [to, from];
    }
    all
}
fn spread(table, rooms) { let all = 0; let r = 0; while rooms != 0 { if (rooms & 1) != 0 { all |= table[r]; } rooms = rooms >> 1; r += 1; } all }

// Narrows down what's known until nothing more follows
fn learn(g, t, known) {
    let pairs = [];
    for clue in g.clues { if is_own(clue[0]) { known[clue[1]] &= own_rooms(g, clue); } else { pairs.push([t[clue[0]], clue[1], clue[2]]); } }
    settle(known, pairs)
}
// The same, for wishes about others alone, each as [tables, who, whom]
fn settle(known, pairs) { narrowed(known, pairs) }
fn all_rooms(g) { let all = []; let m = rooms_of(g); for i in g.cast { all.push(m); } all }
fn is_known(known) { for m in known { if !one_bit(m) { return false; } } true }

/* ---- Making a hotel ---- */

fn size_of(n) {
    if n <= 2 { [1, 3, 0] } else if n <= 4 { [2, 2, 0] } else if n <= 9 { [2, 3, 0] } else if n == 10 { [3, 2, 0] }
    else if n <= 13 { [2, 3, 0] } else if n <= 16 { [3, 3, 2] } else if n <= 20 { [3, 3, 1] }
    else if n <= 30 { [3, 3, 0] } else if n <= 33 { [3, 3, 0] } else if n <= 37 { [4, 3, 2] } else if n <= 40 { [4, 3, 1] }
    else { [[3, 3, 0], [4, 3, 1], [3, 3, 1], [4, 3, 0]][n % 4] }
}
// The kinds of wishes there are by then, with what's new in each hotel
fn kinds_by(n) {
    let all = ["has", "apart"];
    if n > 1 { all.push("end"); }
    if n > 2 { all.push("floor"); }
    if n > 5 { all.push("hasnt"); }
    if n > 10 { all += ["next", "nofloor"]; }
    if n > 14 { all.push("by"); }
    if n > 20 { all += ["over", "higher"]; }
    if n > 24 { all.push("gap"); }
    if n > 30 { all += ["same", "other", "noend"]; }
    all
}
fn make(plan) {
    let n = plan.number; let size = size_of(n);
    let g = #{ f: size[0], c: size[1], feats: [], cast: [], clues: [], answer: [] };
    let many = g.f * g.c;
    let picked = shuffled([0, 1, 2, 3, 4, 5]); let kinds = picked.extract(0, if many > 8 { 5 } else if many > 4 { 4 } else { 3 });
    for r in 0..many { g.feats.push(if random(100) < 72 { kinds[random(kinds.len())] } else { -1 }); }
    let shut = size[2];
    while shut > 0 { let r = random(many); if g.feats[r] != -2 { g.feats[r] = -2; shut -= 1; } }
    let open = []; for r in 0..many { if g.feats[r] != -2 { open.push(r); } }
    // Those who can't stand each other come together
    let foes = content("foes"); let start = random(foes.len());
    let cast = []; for i in 0..foes.len() { let p = foes[(start + i) % foes.len()]; if cast.len() + 2 <= open.len() { cast += p; } }
    if cast.len() < open.len() { for i in shuffled([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]) { if cast.len() < open.len() && !cast.contains(i) { cast.push(i); } } }
    // The King only stays in the last hotel
    if n <= 30 { for i in 0..cast.len() { if cast[i] == 11 { for k in 0..11 { if !cast.contains(k) { cast[i] = k; break; } } } } }
    if cast.contains(11) && n <= 30 { return (); }
    g.cast = shuffled(cast);
    let t = tables(g);
    let pairs = [];
    for p in foes { let a = g.cast.index_of(p[0]); let b = g.cast.index_of(p[1]); if a >= 0 && b >= 0 { pairs.push([a, b]); } }
    for i in 0..30 { g.answer = shuffled(open); if !pairs.some(|p| fits_together(g, "next", g.answer[p[0]], g.answer[p[1]])) { break; } if i == 29 { return (); } }
    for p in pairs { g.clues.push(["apart", p[0], p[1]]); }
    // Every wish that's true of the answer, in a random order with those about others first later on
    let can = kinds_by(n); let pool = []; let about = if n > 20 { 0.45 } else if n > 10 { 0.3 } else { 0.0 };
    for a in 0..g.cast.len() {
        let r = g.answer[a]; let feat = g.feats[r];
        if can.contains("has") && feat >= 0 && !content("never")[g.cast[a]].contains(feat) { pool.push([random() + 0.15, ["has", a, feat]]); }
        if can.contains("hasnt") { let other = kinds[random(kinds.len())]; if other != feat { pool.push([random() + 0.1, ["hasnt", a, other]]); } }
        // (What's new comes first on its own nights)
        if can.contains("by") { for s in [-1, 1] { let c = r % g.c + s; if c >= 0 && c < g.c && g.feats[r + s] >= 0 && !content("never")[g.cast[a]].contains(g.feats[r + s]) { pool.push([random() - if n < 20 { 0.5 } else { 0.0 }, ["by", a, g.feats[r + s]]]); } } }
        if g.f > 1 {
            if can.contains("floor") { pool.push([random() + 0.15, ["floor", a, r / g.c]]); }
            if can.contains("nofloor") && g.f > 2 { let x = random(g.f); if x != r / g.c { pool.push([random() + 0.1, ["nofloor", a, x]]); } }
        }
        if g.c > 2 { let edge = r % g.c == 0 || r % g.c == g.c - 1; if can.contains(if edge { "end" } else { "noend" }) { pool.push([random() + 0.1, [if edge { "end" } else { "noend" }, a, 0]]); } }
        for b in 0..g.cast.len() {
            if a == b { continue; }
            for what in ["next", "gap", "over", "higher", "same", "other"] { if can.contains(what) && (g.f > 1 || what == "next") && fits_together(g, what, r, g.answer[b]) && random(100) < #{ next: 60, gap: 60, over: 60, higher: 25, same: 25, other: 15 }[what] { pool.push([random() - about - if what == "gap" && n < 30 { 0.4 } else { 0.0 }, [what, a, b]]); } }
        }
    }
    pool.sort(|x, y| if x[0] < y[0] { -1 } else if x[0] > y[0] { 1 } else { 0 });
    let base = all_rooms(g); let known = learn(g, t, base); let left = 0;
    // (The wishes about others so far. Those about a guest's own room are in `known` already)
    let two = []; for c in g.clues { two.push([t[c[0]], c[1], c[2]]); }
    for m in known { left += bits(m); }
    for p in pool {
        if left == g.cast.len() { break; }
        let clue = p[1];
        if g.clues.filter(|k| k[1] == clue[1]).len() >= 3 || g.clues.some(|k| k[1] == clue[1] && (k[0] == clue[0] || (is_own(k[0]) && is_own(clue[0]) && (k[0] == "has" || clue[0] == "has" || (k[0].contains("floor") && clue[0].contains("floor"))))))  { continue; }
        if !is_own(clue[0]) && g.clues.some(|k| !is_own(k[0]) && ((k[1] == clue[1] && k[2] == clue[2]) || (k[1] == clue[2] && k[2] == clue[1]))) { continue; }
        // It only counts when it says something new
        let next = known; let a = clue[1];
        if is_own(clue[0]) { next[a] &= own_rooms(g, clue); if next[a] == known[a] { continue; } }
        else {
            let both = t[clue[0]]; let b = clue[2];
            if (known[a] & spread(both[1], known[b])) == known[a] && (known[b] & spread(both[0], known[a])) == known[b] { continue; }
            two.push([both, a, b]);
        }
        g.clues.push(clue);
        known = settle(next, two); left = 0; for m in known { left += bits(m); }
    }
    if left != g.cast.len() { return (); }
    // Whatever isn't needed goes, so each wish counts
    let masks = []; for c in g.clues { masks.push(if is_own(c[0]) { own_rooms(g, c) } else { -1 }); }
    let i = g.clues.len() - 1;
    while i >= pairs.len() {
        let clue = g.clues.remove(i); let mask = masks.remove(i);
        let all = base; let two = [];
        for k in 0..masks.len() { let c = g.clues[k]; if masks[k] >= 0 { all[c[1]] &= masks[k]; } else { two.push([t[c[0]], c[1], c[2]]); } }
        if !is_known(settle(all, two)) { g.clues.insert(i, clue); masks.insert(i, mask); }
        i -= 1;
    }
    g
}
fn bits(m) { let n = 0; while m != 0 { m &= m - 1; n += 1; } n }

/* ---- Playing ---- */

// On some nights everybody is in a room already, but the keys were mixed up
fn is_mixed(n) { n > 14 && if n <= trek_last() { n % 10 == 5 } else { n % 4 == 1 } }
// Mixes the keys up: guests three by three each have the next one's. Two swaps sort out three of them
fn mix_up() {
    let answer = this.plan.answer; let n = answer.len(); let threes = min(n / 3, 3);
    this.at = answer;
    for k in 0..threes { for j in 0..3 { this.at[k * 3 + j] = answer[k * 3 + (j + 1) % 3]; } }
    this.least = threes * 2;
}
// How many moves and hints there were beyond the fewest it takes
fn spent() { this.moves + this.hints - (this.least ?? this.at.len()) }
fn stars_now() { let over = this.spent(); if over <= 1 { 3 } else if over <= this.at.len() / 2 + 1 { 2 } else { 1 } }

fn load(n) {
    this.plan = if n == 0 { make_level(34, today()) } else { make_level(n) };
    this.land = if n == 0 { today() % 4 } else if n > trek_last() { (n - trek_last() - 1) % 4 } else { trek_page(n) };
    this.at = []; this.marks = []; for i in this.plan.cast { this.at.push(-1); this.marks.push(0); }
    this.least = this.at.len();
    if is_mixed(n) { this.mix_up(); }
    this.chosen = -1; this.moves = 0; this.hints = 0; this.tip = (); this.won = 0; this.end = 0.0; this.setup += 1; this.pencil = false; this.says_time = 0.0;
}
fn begin(n) {
    this.load(n);
    if n > trek_last() { this.tell("wild"); }
    else if n > 1 && n % 10 == 1 { this.tell("land" + this.land); }
    if is_mixed(n) { this.tell("mixed"); }
}
fn guest_in(room) { this.at.index_of(room) }
fn who(i) { content("guests")[this.plan.cast[i]] }

// How a wish stands: 1 it's met, 2 it isn't, and 0 while nobody can tell
fn stands(clue) {
    let a = this.at[clue[1]];
    if is_own(clue[0]) { return if a < 0 { 0 } else if (own_rooms(this.plan, clue) & (1 << a)) != 0 { 1 } else { 2 }; }
    let b = this.at[clue[2]];
    if a < 0 || b < 0 { 0 } else if fits_together(this.plan, clue[0], a, b) { 1 } else { 2 }
}
// How a guest feels: 2 when a wish of its own isn't met, 1 when all are, and 0 before that
fn feels(i) {
    if this.at[i] < 0 { return 0; }
    let all = 1;
    for clue in this.plan.clues { if clue[1] == i { let s = this.stands(clue); if s == 2 { return 2; } if s == 0 { all = 0; } } }
    all
}

fn put(i, room) {
    if this.won > 0 || this.plan.feats[room] == -2 || this.at[i] == room { return false; }
    let other = this.guest_in(room);
    if other >= 0 { this.at[other] = this.at[i]; }
    this.at[i] = room; this.moves += 1; this.tip = (); this.chosen = -1; this.marks[i] = 0;
    sound("door");
    let feels = this.feels(i);
    let p = this.room_box(room);
    if feels == 2 { sound("oh"); rise("?", p.x + p.w * 0.3, p.y + p.h * 0.3, 0.08, "bad"); } else { sound("glad"); burst(p.x + p.w / 2.0, p.y + p.h / 2.0, this.who(i).color, 14); }
    if !this.at.contains(-1) {
        if this.at == this.plan.answer {
            this.won = this.stars_now();
            this.trek_won(this.won); this.end = 2.2; sound("win"); fireworks(["star", "good", "button", "light"], 0.3);
        } else { this.say("Everybody's in, but somebody isn't happy."); }
    }
    true
}
fn send_out(i) { if this.won > 0 || this.at[i] < 0 { return false; } this.at[i] = -1; this.tip = (); this.chosen = i; sound("back"); true }
fn say(words) { this.says = words; this.says_time = 3.0; }

/* ---- Hints ---- */

fn floor_name(g, x) { if x == 0 { "ground floor" } else if x == g.f - 1 { "top floor" } else { ["", "second", "third"][x] + " floor" } }
fn wish(clue) {
    let g = this.plan; let words = content("wishes")[clue[0]];
    let other = if is_own(clue[0]) { if clue[0].contains("floor") { floor_name(g, clue[2]) } else if clue[0].contains("has") || clue[0] == "by" { content("feats")[clue[2]] } else { "" } } else { this.who(clue[2]).name };
    let cut = words.index_of("*");
    if cut < 0 { words } else { words.sub_string(0, cut) + other + words.sub_string(cut + 1) }
}
fn list_rooms(m) { let all = []; for r in 0..16 { if (m & (1 << r)) != 0 { all.push(r + 1); } } let words = ""; for i in 0..all.len() { words += (if i == 0 { "" } else if i == all.len() - 1 { " or " } else { ", " }) + all[i]; } words }

// The next guest whose room follows from what's certain, with why: the wishes that leave no other room
fn find_next() {
    let g = this.plan; let t = tables(g); let n = g.cast.len(); let known = all_rooms(g); let why = [];
    for i in 0..n { why.push([]); if this.at[i] >= 0 { known[i] = 1 << this.at[i]; } }
    for clue in g.clues { if is_own(clue[0]) && this.at[clue[1]] < 0 { let m = own_rooms(g, clue); if (known[clue[1]] & m) != known[clue[1]] { known[clue[1]] &= m; why[clue[1]].push([m, this.wish(clue)]); } } }
    for round in 0..40 {
        let taken = 0; for m in known { if one_bit(m) { taken |= m; } }
        // Found, once a guest who's still outside has one room left
        for i in 0..n { if this.at[i] < 0 && one_bit(known[i]) {
            // (Only the reasons it takes)
            let reasons = why[i]; let k = reasons.len() - 1;
            while k >= 0 && reasons.len() > 1 { let m = without(rooms_of(g), without(taken, known[i])); for j in 0..reasons.len() { if j != k { m &= reasons[j][0]; } } if m == known[i] { reasons.remove(k); } k -= 1; }
            let lines = []; for r in reasons { for k in 1..r.len() { if r[k] != "" && !lines.contains(r[k]) { lines.push(r[k]); } } }
            if lines.len() == 0 { lines.push("has the only room that's left"); }
            return #{ guest: i, room: which(known[i]), lines: lines, wrong: false };
        } }
        // (Rooms that are taken go once nobody else is certain, so a reason never rests on something not said yet)
        let fewer = false;
        for i in 0..n { if !one_bit(known[i]) && (known[i] & taken) != 0 { known[i] = without(known[i], taken); fewer = true; } }
        if fewer { continue; }
        let going = false;
        for clue in g.clues {
            if is_own(clue[0]) { continue; }
            for side in 0..2 {
                let a = clue[1 + side]; let b = clue[2 - side];
                if this.at[a] >= 0 { continue; }
                let m = spread(t[clue[0]][1 - side], known[b]); let to = known[a] & m;
                if to != known[a] {
                    known[a] = to; going = true;
                    let words = if side == 0 { this.wish(clue) } else { this.who(clue[1]).name + " " + this.wish(clue) };
                    let also = if this.at[b] < 0 { this.who(b).name + " fits only in " + list_rooms(known[b]) } else { "" };
                    why[a].push([m, words, also]);
                }
            }
        }
        if going { continue; }
        for r in 0..g.feats.len() { let can = -1; let many = 0; for i in 0..n { if (known[i] & (1 << r)) != 0 { can = i; many += 1; } } if many == 1 && !one_bit(known[can]) { known[can] = 1 << r; why[can] = [[1 << r, "is the only one who can take room " + (r + 1)]]; going = true; break; } }
        if !going { break; }
    }
    ()
}
fn hint_now() {
    if this.won > 0 { return false; }
    if this.tip != () { let t = this.tip; if t.wrong { this.send_out(t.guest); this.chosen = -1; } else { this.put(t.guest, t.room); } return true; }
    this.pencil = false;
    // Somebody in the wrong room comes out first: one whose wish isn't met, if there is one
    let wrong = -1;
    for i in 0..this.at.len() { if this.at[i] >= 0 && this.at[i] != this.plan.answer[i] && (wrong < 0 || this.feels(i) == 2) { wrong = i; } }
    this.hints += 1; sound("idea");
    if wrong >= 0 {
        let lines = []; for clue in this.plan.clues { if clue[1] == wrong && this.stands(clue) == 2 { lines.push(this.wish(clue)); } }
        if lines.len() == 0 { lines.push("fits here so far, but then the others won't"); }
        this.tip = #{ guest: wrong, room: this.at[wrong], lines: lines, wrong: true };
    } else { this.tip = this.find_next(); }
    if this.tip != () { this.chosen = this.tip.guest; }
    true
}

/* ---- Time and input ---- */

fn on_frame(seconds) {
    this.time += seconds;
    if this.on_map() { return true; }
    if this.talk_frame(seconds) { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    if this.won > 0 && this.trek.screen == "play" { this.end -= seconds; if this.end <= 0.0 { this.trek.screen = "end"; if this.trek.level == trek_last() { this.tell("end"); } } }
    true
}

fn row() {
    let hint = if this.tip == () { "Hint" } else if this.tip.wrong { "Take out" } else { "Do it" };
    let all = riddle_row([["again", 1, "Empty", "Ask everybody to come out again", !this.at.some(|r| r >= 0)], ["maybe", 1.1, "Maybe", if this.pencil { "Stop marking rooms" } else { "Mark rooms a guest might take" }], ["hint", 1.3, hint, if this.tip == () { "Show the next room that's certain, and why" } else { "Do what the hint says" }]]);
    // (Held sideways they're wider, and lie under what a guest wants)
    let b = beside(); if b > 0.0 { let a = side_at(b); for i in 0..all.len() { all[i].x = a[0] + all[i].x * a[1]; all[i].w *= a[1]; all[i].y = 1.375; all[i].h = 0.195; } }
    all
}
fn map_spot() { let b = beside(); if b == 0.0 { #{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" } } else { let a = side_at(b); #{ id: "map", x: a[0] + 0.03 * a[1], y: 0.025, w: 0.195, h: 0.195, label: "The map" } } }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    let all = [];
    if this.won > 0 { return [map_spot()]; }
    let at = hotel_at(); let k = at[1];
    all.push(#{ id: "street", x: at[0], y: at[2] + 0.94 * k, w: k, h: 0.22 * k, label: "The street outside" });
    let g = this.plan;
    for r in 0..g.feats.len() {
        if g.feats[r] == -2 { continue; }
        let b = this.room_box_at(at, r); let i = this.guest_in(r);
        b.id = "r" + r; b.drag = i >= 0;
        b.label = "Room " + (r + 1) + ", " + floor_name(g, r / g.c) + (if g.feats[r] >= 0 { ", with " + content("feats")[g.feats[r]] } else { "" }) + if i >= 0 { ", " + this.who(i).name + if this.feels(i) == 2 { ", who isn't happy" } else { "" } } else { ", empty" };
        all.push(b);
    }
    for i in 0..this.at.len() { if this.at[i] < 0 { let p = this.wait_place(at, i); all.push(#{ id: "g" + i, x: p.x - 0.066 * k, y: p.y - 0.115 * k, w: 0.132 * k, h: 0.13 * k, drag: true, label: this.who(i).name + ", " + this.wishes(i) }); } }
    all.push(map_spot());
    all += this.row();
    all
}
fn wishes(i) { let words = ""; for clue in this.plan.clues { if clue[1] == i { words += this.wish(clue) + ". "; } } words }
fn guest_of(id) { let n = id.sub_string(1).parse_int(); if id.starts_with("g") { n } else { this.guest_in(n) } }
fn is_place(id, letter) { id.len() < 4 && id.len() > 1 && id.starts_with(letter) }

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.trek.screen != "play" || id == "map" { return this.trek_spot(id); }
    if this.won > 0 { return false; }
    switch id {
        "again" => { let n = 0; for i in 0..this.at.len() { if this.at[i] >= 0 { this.at[i] = -1; n += 1; } } if n == 0 { return false; } this.chosen = -1; this.tip = (); sound("back"); }
        "maybe" => { this.pencil = !this.pencil; sound("tap"); if this.pencil && this.chosen < 0 { this.say("Pick a guest, then tap rooms to mark"); } }
        "hint" => return if this.hint_now() { "keep" } else { false },
        "street" => { if this.chosen >= 0 && this.at[this.chosen] >= 0 { this.send_out(this.chosen); } else if this.chosen >= 0 { this.chosen = -1; } else { return false; } }
        _ => {
            if is_place(id, "g") { let i = this.guest_of(id); this.tip = (); this.chosen = if this.chosen == i { -1 } else { i }; sound("tap"); return "keep"; }
            let r = id.sub_string(1).parse_int(); let i = this.guest_in(r);
            if this.pencil && this.chosen >= 0 && i < 0 { this.marks[this.chosen] ^= 1 << r; sound("tap"); return "keep"; }
            if this.chosen >= 0 && this.chosen != i { return if this.put(this.chosen, r) { "keep" } else { false }; }
            if i < 0 { this.say("Pick a guest first"); return "keep"; }
            this.tip = (); this.chosen = if this.chosen == i { -1 } else { i }; sound("tap");
        }
    }
    "keep"
}
fn on_drop(id, over) {
    if this.won > 0 || !(is_place(id, "g") || is_place(id, "r")) { return false; }
    let i = this.guest_of(id); if i < 0 { return false; }
    if is_place(over, "r") { let r = over.sub_string(1).parse_int(); if this.put(i, r) { return "keep"; } this.chosen = i; return "keep"; }
    if this.at[i] >= 0 { this.send_out(i); } else { this.chosen = i; }
    "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.trek.screen != "play" { return this.trek_key(key); }
    if this.talking() { return false; }
    switch key {
        "h" => this.on_spot("hint"),
        "n" => this.on_spot("maybe"),
        "r" => this.on_spot("again"),
        "m" => this.on_spot("map"),
        "z" | "Backspace" => if this.won == 0 && this.chosen >= 0 { this.on_spot("street") } else { false },
        _ => false
    }
}

// What a demo does next: a guest whose room is certain, with why, and then in it goes. On a mixed-up night it's one whose wish
// isn't met
fn watch_start() { this.trek_away(); }
fn next_press() {
    let next = this.trek_demo();
    if next != () { return next; }
    if this.won > 0 { return ["wait", 0.5]; }
    if this.tip == () {
        let wrong = -1;
        for i in 0..this.at.len() { if this.at[i] >= 0 && this.at[i] != this.plan.answer[i] && (wrong < 0 || this.feels(i) == 2) { wrong = i; } }
        this.tip = if wrong < 0 { this.find_next() } else {
            let lines = []; for clue in this.plan.clues { if clue[1] == wrong { lines.push(this.wish(clue)); } }
            if lines.is_empty() { lines.push("has to make room for the others"); }
            #{ guest: wrong, room: this.plan.answer[wrong], lines: lines, wrong: false }
        };
        this.chosen = this.tip.guest;
        return ["wait", 1.4];
    }
    let from = this.at[this.tip.guest];
    #{ act: ["carry", if from < 0 { "g" + this.tip.guest } else { "r" + from }, "r" + this.tip.room], aim: 0.9, rest: 0.8 }
}

fn status() {
    if this.on_map() { return ""; }
    let n = 0; for r in this.at { if r >= 0 { n += 1; } }
    this.trek_name() + ". " + n + " of " + this.at.len() + " guests in their rooms"
}
fn finished() { false }
fn share() { if this.trek.screen == "end" { "All " + counted(this.at.len(), "guest") + " are happy tonight, in " + counted(this.moves, "move") + (if this.hints > 0 { " and " + this.hints + if this.hints == 1 { " hint" } else { " hints" } } else { "" }) + ", in Goo Hotel!" } else { counted(this.trek_total(), "star") + " in Goo Hotel!" } }

/* ---- Drawing ---- */

// How much there is on each side of the view, in views, when it's enough to use, as on a phone held sideways. Then the hotel is
// larger and at the left, and everything that's said and pressed is at the right
fn beside() { let b = spare()[0]; if b < 0.75 { 0.0 } else { min(b, 1.2) } }
// Where the hotel is on the view: [left, times as large, top]
fn hotel_at() { let b = beside(); if b == 0.0 { [0.0, 1.0, 0.0] } else { let k = min((b * 2.0 + 0.98) * 0.52, 1.45); [0.01 - b, k, 1.585 - 1.16 * k] } }
// The same for what's at the right: [left, times as wide]
fn side_at(b) { let k = b * 2.0 + 0.96 - min((b * 2.0 + 0.98) * 0.52, 1.45); k = min(k, 1.62); [0.99 + b - k, k] }
fn look_at() {
    if this.on_map() || beside() == 0.0 { camera_flat(0, 11.4, 22.0, 0, 1.6, 0, 10); return; }
    // (It looks at a place beside the hotel, so the hotel is where hotel_at says)
    let a = hotel_at(); let x = ((0.5 - a[0]) / a[1] - 0.5) * 10.0; let up = (0.8 - (0.8 - a[2]) / a[1]) * 10.0;
    camera_flat(x, 11.4 + up * 0.9135, 22.0 - up * 0.4068, x, 1.6 + up * 0.9135, up * -0.4068, 10.0 / a[1]);
}
fn room_wide(g) { [0, 4.0, 3.9, 2.85][g.c] }
fn room_high(g) { [0, 3.2, 2.75, 2.3, 1.78][g.f] }
fn room_place(g, r) { [(r % g.c - (g.c - 1) / 2.0) * room_wide(g), r / g.c * room_high(g) + 0.15] }
// Where a room is seen (the camera never moves, so this is worked out by hand: 10 across, tipped by a little)
fn on_view(x, y, z) { seen_at(hotel_at(), x, y, z) }
fn seen_at(at, x, y, z) { let up = 0.9135; let down = 0.4068; #{ x: at[0] + (0.5 + x / 10.0) * at[1], y: at[2] + (0.8 - ((y - 1.6) * up - z * down) / 10.0) * at[1] } }
fn room_box(r) { this.room_box_at(hotel_at(), r) }
fn room_box_at(at, r) { let g = this.plan; let p = room_place(g, r); let w = room_wide(g); let k = at[1]; let x = at[0] + (0.5 + (p[0] - w / 2.0) / 10.0) * k; let y = at[2] + (0.8 - (p[1] + room_high(g) - 1.6) * 0.09135) * k; #{ x: x + 0.004, y: y + 0.004, w: w * 0.1 * k - 0.008, h: room_high(g) * 0.09135 * k - 0.008 } }
// Where a guest waits in the street: each has its own place, in two rows when there are many
fn wait_at(i) { let n = this.at.len(); let two = n > 6; let each = if two { (n + 1) / 2 } else { n }; let row = if two && i >= each { 1 } else { 0 }; let many = if row == 1 { n - each } else { each }; let c = i - row * each; [(c - (many - 1) / 2.0) * min(1.6, 9.2 / each) + (if two { row * 0.4 - 0.2 } else { 0.0 }), 0.0, if two { 2.5 + row * 2.5 } else { 3.6 }] }
fn wait_place(at, i) { let p = this.wait_at(i); seen_at(at, p[0], 0.0, p[2]) }

fn draw() {
    let land = if this.on_map() { this.trek.page } else { this.land };
    let look = content("hotels")[land];
    this.look_at();
    sky(look.sky[0], look.sky[1]); sunlight(-0.45, 0.75, 0.6, 0.72);
    let wide = beside() > 0.0; let town = (if wide { "wide town" } else { "town" }) + land;
    if model(town) { draw_town(look, land, wide); end_model(); }
    solid_model(town, #{ x: 0, y: 0, z: 0 });
    if this.on_map() {
        // The hotel stands behind its map, with a light in every window
        if model("front" + land) { draw_front(look, land); end_model(); }
        solid_model("front" + land, #{ x: 0, y: 0, z: 0 });
        plain_rect(-2.0, -1.0, 5.0, 4.0, "#1b123648");
        this.draw_trek(); this.draw_talk(); return;
    }
    let g = this.plan; let lit = 0; for r in this.at { if r >= 0 { lit += 1 << r; } }
    if model("hotel", this.setup * 8192 + lit) { this.draw_hotel(look, land, lit); end_model(); }
    solid_model("hotel", #{ x: 0, y: 0, z: 0 });
    // (Fires sway, so they aren't part of it)
    if model("fire") { draw_flames(0.0, 0.0, 0.0, 1.0); end_model(); }
    let s = min(1.0, room_high(g) * 0.44); for r in 0..g.feats.len() { if g.feats[r] == 1 { let p = room_place(g, r); solid_model("fire", #{ x: p[0] + room_wide(g) * 0.27, y: p[1] + 0.06 + 0.16 * s, z: -1.03, size: 0.46 * s * (1.0 + wave(5.1, r) * 0.07), sway: 0.09 }); } }
    let sign = on_view(0.0, room_high(g) * g.f + 0.15 + 0.32, 0.55); text("HOTEL", sign.x, sign.y, 0.056 * hotel_at()[1], if this.at.contains(-1) { "#ffb0c8" } else { "#ffe066" });
    this.draw_guests();
    this.draw_marks();
    if this.trek.screen == "end" { if !this.talking() { this.draw_trek_end(#{ title: ["Good night!", "Sleep well!", "Sweet dreams!"][this.won - 1], good: true, stars: this.won, goo: "hero", says: "In " + counted(this.moves, "move") + if this.hints > 0 { " and " + this.hints + if this.hints == 1 { " hint" } else { " hints" } } else { "" } + if this.won < 3 { ". Fewer earn more stars." } else { "." } }); } this.draw_talk(); return; }
    if this.talking() { this.draw_talk(); return; }
    this.draw_words();
}

// The street with its lamps, and the hills behind
fn draw_town(look, land, wide) {
    solid_block(#{ x: 0, y: -0.5, z: 3.0, w: 60, h: 1, d: 6.4, color: look.street, look: "stone" });
    solid_block(#{ x: 0, y: -0.53, z: -6.2, w: 60, h: 1, d: 12, color: look.grass, look: "grass" });
    for z in [0.0, 6.2] { solid_block(#{ x: 0, y: 0.0, z: z, w: 60, h: 0.2, d: 0.24, round: 0.05, color: mix(look.street, "#ffffff", 0.5) }); }
    solid_block(#{ x: 0, y: -0.53, z: 15.0, w: 60, h: 1, d: 18, color: look.grass, look: "grass" });
    for i in 0..if wide { 12 } else { 9 } { let x = i * 3.4 - 13.6; solid_ball(#{ x: x, y: -1.0, z: -9.0 - luck(i) * 3.0, w: 6.0 + luck(i + 5) * 3.0, h: 5.0 + luck(i + 3 + land) * 5.0, d: 4.0, color: mix(look.grass, look.sky[1], 0.35 + luck(i) * 0.2), look: "grass" }); }
    for s in [-1, 1] {
        solid_can(#{ x: s * 4.72, y: 1.1, z: 1.7, w: 0.14, h: 2.2, color: "#3a3358" }); solid_ball(#{ x: s * 4.72, y: 2.35, z: 1.7, size: 0.5, color: "#ffe08a", look: "glow" });
        for i in 0..3 { let x = s * (6.0 + i * 1.7); if land == 1 { grow_palm(x, 0.0, -1.0 + i * 0.7, 1.0, 3.4 + i * 0.4, s * 0.5); } else if land == 2 { solid_tree(#{ x: x, y: 0, z: -1.0 + i * 0.7, w: 1.7, h: 3.6 + i * 0.5, color: look.tree, trunk: "#6a4a3c", seed: i + 3, kind: "pine" }); } else { solid_tree(#{ x: x, y: 0, z: -1.0 + i * 0.7, w: 2.1, h: 3.2 + i * 0.4, color: look.tree, trunk: "#6a4a3c", seed: i * 3 + land }); } }
        put_bush(s * 4.75, 0.2, 0.5, 0.7, 0.8, look.tree);
    }
}
// Three rows of rounded shingles that lean back from the front, over a ledge
fn shingles(w, y, color, other) {
    put_box(0, y + 0.13, -1.0, w + 0.66, 0.27, 2.66, mix(color, "#1b1236", 0.3), 0.08); put_box(0, y + 0.27, -1.0, w + 0.76, 0.08, 2.76, mix(other, "#ffffff", 0.4), 0.03);
    let n = max((w / 0.62).round().to_int(), 6);
    for r in 0..3 {
        let wide = w + 0.4 - r * 0.32; put_box(0, y + 0.42 + r * 0.24, -1.1 - r * 0.07, wide - 0.1, 0.26, 2.2 - r * 0.3, mix(color, "#1b1236", 0.35), 0.04);
        for i in 0..n { let x = ((i + 0.5) / n - 0.5) * wide; let c = if (i + r) % 3 == 0 { mix(color, "#ffffff", 0.22) } else if (i + r) % 3 == 1 { color } else { mix(color, "#1b1236", 0.14) }; solid_block(#{ x: x, y: y + 0.45 + r * 0.24, z: 0.08 - r * 0.24, w: wide / n * 0.95, h: 0.32, d: 0.09, tilt: -32, round: 0.09, color: c }); }
    }
}
// Each hotel has a roof of its own: a pudding with icing and cherries, waves with a great shell, snow with icicles, and dark spires
fn draw_roof(look, land, w, y) {
    let sides = [-1, 1];
    if land == 1 {
        // Round tiles with a pearl in each end, a shell in the middle, and starfish
        put_box(0, y + 0.05, -1.0, w + 0.66, 0.14, 2.6, "#ffffff", 0.05);
        let n = 8; let each = (w + 0.5) / n; for i in 0..n { let x = (i - (n - 1) / 2.0) * each; let c = if i % 2 == 0 { look.roof } else { "#ffffff" }; solid_can(#{ x: x, y: y + 0.55, z: -0.9, w: each * 1.03, h: 2.3, tilt: 90, round: 0.07, color: c }); solid_can(#{ x: x, y: y + 0.55, z: 0.25, w: each * 0.66, h: 0.06, tilt: 90, color: if i % 2 == 0 { "#ffd0a8" } else { "#5fd0d8" } }); put_ball(x, y + 0.55, 0.3, each * 0.24, "#ffffff"); }
        for i in 0..9 { let a = (i - 4) * 0.36; solid_ball(#{ x: sin(a) * 0.62, y: y + 1.12 + cos(a) * 0.56, z: -0.35, w: 0.32, h: 1.1, d: 0.3, roll: a.to_degrees(), color: if i % 2 == 0 { "#ffd0dc" } else { "#ff9fb8" } }); } put_egg(0, y + 1.13, -0.16, 0.66, 0.36, 0.4, "#ffe6ee"); put_ball(0, y + 1.24, 0.06, 0.26, "#ffffff");
        for s in sides { solid_star(#{ x: s * w * 0.36, y: y + 1.34, z: -0.25, w: 0.78, h: 0.78, d: 0.2, roll: s * 14, color: "#ffb52e" }); for k in 0..3 { put_ball(s * w * 0.36 + (k - 1) * 0.1, y + 1.34 + (k % 2) * 0.08, -0.13, 0.06, "#fff2b0"); } }
        return;
    }
    shingles(w, y, if land == 3 { "#5a3f9a" } else { look.roof }, if land == 3 { look.roof } else { look.wall });
    let top = y + 1.02;
    if land == 2 {
        // Deep snow, icicles along the ledge, two windows with roofs of their own, and a chimney
        for i in 0..9 { put_egg((i - 4) * w * 0.112, top + 0.06, -1.0, w * 0.2, 0.42 + (i % 2) * 0.1, 1.9, "#f4f9ff"); }
        let n = (w / 0.36).to_int(); for i in 0..n { let long = 0.16 + luck(i * 3) * 0.3; let x = ((i + 0.5) / n - 0.5) * (w + 0.6); put_egg(x, y + 0.31, 0.34, 0.46, 0.15, 0.22, "#f4f9ff"); if abs(x) > 1.65 { solid_can(#{ x: x, y: y + 0.24 - long / 2.0, z: 0.4, w: 0.13, h: long, top: 0, roll: 180, color: "#cfeaff" }); } }
        for s in sides { let x = s * w * 0.34; put_box(x, y + 0.86, -0.15, 0.7, 0.66, 0.6, look.wall, 0.03); put_box(x, y + 0.84, 0.16, 0.46, 0.46, 0.05, "#ffffff", 0.03); solid_block(#{ x: x, y: y + 0.84, z: 0.18, w: 0.36, h: 0.36, d: 0.05, color: "#ffe08a", look: "glow" }); put_box(x, y + 0.84, 0.215, 0.04, 0.36, 0.02, "#ffffff"); put_box(x, y + 0.84, 0.215, 0.36, 0.04, 0.02, "#ffffff"); for q in sides { solid_block(#{ x: x + q * 0.24, y: y + 1.3, z: -0.1, w: 0.64, h: 0.12, d: 0.86, roll: q * 38, round: 0.03, color: look.roof }); solid_block(#{ x: x + q * 0.23, y: y + 1.4, z: -0.1, w: 0.62, h: 0.13, d: 0.82, roll: q * 38, round: 0.06, color: "#f4f9ff" }); } }
        put_box(w * 0.14, top + 0.42, -1.3, 0.5, 0.9, 0.5, "#b5647a", 0.03); put_box(w * 0.14, top + 0.86, -1.3, 0.62, 0.13, 0.62, "#ffffff", 0.05); return;
    }
    if land == 3 {
        // Spires in two parts with six sides, a lit window in each, and an iron fence between them
        for i in 0..3 { let x = (i - 1) * w * 0.36; let k = if i == 1 { 1.25 } else { 1.0 }; solid_can(#{ x: x, y: top + 0.1 * k, z: -0.8, w: 0.74 * k, h: 0.66 * k, sides: 6, turn: 30, color: look.wall }); solid_can(#{ x: x, y: top + 0.46 * k, z: -0.8, w: 1.06 * k, h: 0.12, sides: 6, turn: 30, color: look.roof }); solid_can(#{ x: x, y: top + 0.68 * k, z: -0.8, w: 0.96 * k, h: 0.36 * k, top: 0.5, sides: 6, turn: 30, color: "#5a3f9a" }); solid_can(#{ x: x, y: top + 1.13 * k, z: -0.8, w: 0.48 * k, h: 0.56 * k, top: 0.05, sides: 6, turn: 30, color: "#7552bc" }); put_ball(x, top + 1.44 * k, -0.8, 0.16, look.roof);
            solid_block(#{ x: x, y: top + 0.1 * k, z: -0.8 + 0.33 * k, w: 0.2 * k, h: 0.3 * k, d: 0.06, round: 0.02, color: "#ffe08a", look: "glow" }); solid_can(#{ x: x, y: top + 0.25 * k, z: -0.8 + 0.33 * k, w: 0.2 * k, h: 0.06, tilt: 90, color: "#ffe08a", look: "glow" }); }
        let n = (w / 0.34).to_int(); for i in 0..n { let x = ((i + 0.5) / n - 0.5) * (w - 0.3); put_can(x, top + 0.12, -0.28, 0.05, 0.34, "#2b2050"); solid_can(#{ x: x, y: top + 0.34, z: -0.28, w: 0.12, h: 0.14, top: 0, sides: 6, color: look.roof }); } put_rod(0, top + 0.18, -0.28, 0.05, w - 0.3, "#2b2050", 0, 90); return;
    }
    // Icing that runs down over the shingles, a cherry on each swirl, and sprinkles
    put_box(0, top + 0.05, -1.05, w - 0.35, 0.26, 1.75, "#fff4f8", 0.12);
    let n = (w / 0.5).to_int(); for i in 0..n { let long = 0.24 + luck(i * 5 + 2) * 0.3; let x = ((i + 0.5) / n - 0.5) * (w - 0.6); solid_block(#{ x: x, y: top + 0.08 - long / 2.0, z: -0.22 + long * 0.32, w: 0.34, h: long + 0.16, d: 0.14, tilt: -32, round: 0.07, color: "#fff4f8" }); put_box(x + 0.06, top + 0.19, -0.5 - (i % 3) * 0.3, 0.16, 0.05, 0.05, ["#8fd0f0", "#ffd27a", "#a8e08a"][i % 3], 0.02); }
    for i in 0..3 { let x = (i - 1) * w * 0.34; let k = if i == 1 { 1.25 } else { 1.0 }; for r in 0..3 { solid_can(#{ x: x + (r % 2) * 0.03, y: top + (0.26 + r * 0.2) * k, z: -0.85, w: (0.86 - r * 0.25) * k, h: 0.24 * k, top: 0.8, round: 0.09 * k, color: if r % 2 == 0 { "#ffffff" } else { "#ffdbe8" } }); } put_ball(x, top + 0.92 * k, -0.85, 0.36 * k, "#e8304f"); put_ball(x - 0.07, top + 1.0 * k, -0.7, 0.07, "#ffffff"); solid_stalk(#{ x: x, y: top + 1.06 * k, z: -0.85, w: 0.05, h: 0.3, lean_x: 0.1, color: "#5a9a4a" }); }
}
// The hotel cut open, with a room for everybody. `lit` are the rooms with somebody in
fn draw_hotel(look, land, lit) {
    let g = this.plan; let w = room_wide(g); let h = room_high(g); let whole = w * g.c; let high = h * g.f + 0.15;
    stand_box(0.0, 0.0, -1.0, whole + 0.5, 0.15, 2.7, look.wall);
    for r in 0..g.feats.len() {
        let p = room_place(g, r); let x = p[0]; let y = p[1]; let on = (lit & (1 << r)) != 0; let shut = g.feats[r] == -2;
        let paper = look.papers[(r * 2 + r / g.c) % look.papers.len()];
        solid_block(#{ x: x, y: y + h / 2.0, z: -2.05, w: w, h: h, d: 0.2, color: if on { mix(paper, "#fff2c8", 0.35) } else if shut { "#4d4866" } else { mix(paper, "#221a4a", 0.36) } });
        // Stripes on the wallpaper
        if !shut { for i in 0..5 { solid_block(#{ x: x + (i - 2) * w * 0.19, y: y + h / 2.0, z: -1.94, w: w * 0.07, h: h - 0.1, d: 0.03, color: if on { mix(paper, "#ffffff", 0.6) } else { mix(paper, "#2a2258", 0.22) } }); } }
        solid_block(#{ x: x, y: y + 0.03, z: -1.0, w: w - 0.12, h: 0.06, d: 2.0, color: if on { "#c98a5a" } else { "#8a6274" }, look: "wood" });
        if on { solid_ball(#{ x: x, y: y + h - 0.3, z: -1.1, size: 0.26, color: "#fff0a8", look: "glow" }); solid_can(#{ x: x, y: y + h - 0.1, z: -1.1, w: 0.05, h: 0.2, color: "#3a3358" }); }
        if shut { for s in [-1, 1] { solid_block(#{ x: x, y: y + h / 2.0, z: 0.05, w: w * 0.95, h: 0.24, d: 0.08, roll: s * 32, color: "#b98a5a", look: "wood" }); } }
        else if g.feats[r] >= 0 { draw_feat(g.feats[r], x + w * 0.27, y + 0.06, -1.15, min(1.0, h * 0.44), on); }
    }
    // Walls and floors between
    for i in 0..g.c + 1 { solid_block(#{ x: (i - g.c / 2.0) * w, y: high / 2.0, z: -1.0, w: if i == 0 || i == g.c { 0.3 } else { 0.14 }, h: high, d: 2.2, round: 0.04, color: look.wall }); }
    for i in 0..g.f + 1 { solid_block(#{ x: 0, y: 0.15 + i * h - 0.04, z: -1.0, w: whole + 0.3, h: 0.16, d: 2.24, round: 0.05, color: mix(look.wall, "#ffffff", 0.25) }); }
    draw_roof(look, land, whole, high);
    // Its sign, with a lamp for each guest who's in
    solid_block(#{ x: 0, y: high + 0.35, z: 0.45, w: 3.0, h: 0.72, d: 0.16, round: 0.12, color: "#2b2050" });
    let n = g.cast.len(); let many = bits(lit);
    for i in 0..n { solid_ball(#{ x: (i - (n - 1) / 2.0) * 2.6 / n, y: high + 0.76, z: 0.5, size: 0.19, color: if i < many { "#ffe066" } else { "#5a5080" }, look: if i < many { "glow" } else { "plain" } }); }
}
// What a room has: a bath, a fire, a piano, a telescope, a fish tank, or a plant. `s` is its size
fn draw_feat(kind, x, y, z, s, on) {
    // (Pieces of it, placed and sized in parts of `s`)
    let block = |a, b, c, w, h, d, color| put_box(x + a * s, y + b * s, z + c * s, w * s, h * s, d * s, color, min(w, min(h, d)) * s * 0.22);
    let ball = |a, b, c, w, h, d, color| put_egg(x + a * s, y + b * s, z + c * s, w * s, h * s, d * s, color);
    let can = |a, b, c, w, h, color| put_can(x + a * s, y + b * s, z + c * s, w * s, h * s, color);
    let rod = |a, b, c, w, h, color, roll| put_rod(x + a * s, y + b * s, z + c * s, w * s, h * s, color, 0, roll);
    let disc = |a, b, c, w, h, color| solid_can(#{ x: x + a * s, y: y + b * s, z: z + c * s, w: w * s, h: h * s, tilt: 90, round: h * s * 0.2, color: color });
    switch kind {
        0 => {
            // A tub on gold feet with a rolled rim, foam, a tap, and a duck
            for q in [-1, 1] { ball.call(q * 0.4, 0.09, 0.2, 0.17, 0.19, 0.2, "#ffc83d"); }
            solid_can(#{ x: x, y: y + 0.36 * s, z: z, w: 1.02 * s, d: 0.62 * s, h: 0.46 * s, top: 1.14, round: 0.08 * s, color: "#ffffff" }); solid_can(#{ x: x, y: y + 0.6 * s, z: z, w: 1.26 * s, d: 0.8 * s, h: 0.1 * s, round: 0.04 * s, color: "#ffffff" }); solid_can(#{ x: x, y: y + 0.635 * s, z: z, w: 1.06 * s, d: 0.62 * s, h: 0.05 * s, color: "#6fd0f5" }); solid_can(#{ x: x, y: y + 0.4 * s, z: z, w: 1.115 * s, d: 0.7 * s, h: 0.07 * s, color: "#8fb8ff" });
            for i in 0..6 { ball.call((i - 3.2) * 0.14, 0.7 + (i % 2) * 0.07, 0.08 - (i % 3) * 0.08, 0.24, 0.22, 0.24, if i % 2 == 0 { "#ffffff" } else { "#dff6ff" }); }
            can.call(0.5, 0.8, -0.1, 0.09, 0.42, "#ffc83d"); rod.call(0.42, 1.0, -0.1, 0.085, 0.22, "#ffc83d", 90); can.call(0.33, 0.96, -0.1, 0.1, 0.1, "#ffc83d"); ball.call(0.56, 1.03, -0.1, 0.13, 0.09, 0.13, "#ff6a6a");
            ball.call(0.3, 0.74, 0.17, 0.2, 0.14, 0.15, "#ffd93d"); ball.call(0.24, 0.85, 0.17, 0.13, 0.13, 0.13, "#ffd93d"); ball.call(0.17, 0.84, 0.17, 0.09, 0.05, 0.08, "#ff8a2a");
        }
        1 => {
            // A brick fireplace with an arch, a shelf with a clock and candles, and logs on irons
            block.call(0, 0.56, -0.32, 1.1, 1.12, 0.42, "#e8c8b0"); block.call(0, 0.42, -0.1, 0.66, 0.76, 0.06, "#2a1420");
            for r in 0..7 { for q in [-1, 1] { block.call(q * (0.44 + (r % 2) * 0.012), 0.08 + r * 0.15, -0.08, 0.25 - (r % 2) * 0.03, 0.135, 0.13, if (r + q) % 3 == 0 { "#c9685a" } else { "#b5564a" }); } }
            for i in 0..5 { let a = (i - 2) * 0.42; solid_block(#{ x: x + sin(a) * 0.4 * s, y: y + (0.58 + cos(a) * 0.36) * s, z: z - 0.06 * s, w: 0.17 * s, h: 0.2 * s, d: 0.16 * s, round: 0.02 * s, roll: a.to_degrees(), color: if i == 2 { "#ffd9a0" } else { "#c9685a" } }); }
            block.call(0, 1.16, -0.2, 1.34, 0.11, 0.6, "#7a4a30"); block.call(0, 0.03, 0.05, 1.2, 0.07, 0.56, "#8f86a8");
            block.call(0, 1.32, -0.22, 0.26, 0.22, 0.14, "#5a3aa8"); disc.call(0, 1.33, -0.14, 0.17, 0.04, "#fff7e0"); for q in [-1, 1] { can.call(q * 0.46, 1.3, -0.2, 0.09, 0.2, "#fff7e0"); ball.call(q * 0.46, 1.44, -0.2, 0.07, 0.11, 0.07, "#ffb52e"); }
            for i in 0..2 { rod.call(0, 0.16 + i * 0.09, 0.1, 0.11, 0.54, "#8a5636", 80 + i * 20); } for q in [-1, 1] { can.call(q * 0.24, 0.13, 0.16, 0.05, 0.2, "#3a3358"); ball.call(q * 0.24, 0.25, 0.16, 0.08, 0.08, 0.08, "#ffc83d"); }
        }
        2 => {
            // An upright piano: black and white keys, a candle at each side, music on its stand, and a stool
            let wood = "#5a3550"; block.call(0, 0.62, -0.3, 1.16, 1.1, 0.34, wood); block.call(0, 1.18, -0.28, 1.26, 0.08, 0.44, "#7a4a68"); block.call(0, 0.32, -0.12, 0.96, 0.36, 0.04, "#7a4a68"); block.call(0, 0.05, -0.2, 1.2, 0.1, 0.52, "#7a4a68");
            for q in [-1, 1] { block.call(q * 0.54, 0.3, 0.12, 0.1, 0.54, 0.1, wood); block.call(q * 0.55, 0.62, 0.04, 0.09, 0.17, 0.42, wood); block.call(q * 0.42, 0.98, -0.1, 0.06, 0.05, 0.12, "#ffc83d"); can.call(q * 0.42, 1.06, -0.06, 0.06, 0.14, "#fff7e0"); ball.call(q * 0.42, 1.16, -0.06, 0.06, 0.09, 0.06, "#ffb52e"); }
            block.call(0, 0.56, 0.04, 1.06, 0.07, 0.4, wood); for i in 0..9 { block.call((i - 4) * 0.112, 0.62, 0.08, 0.104, 0.07, 0.3, "#ffffff"); } for i in 0..8 { if i % 7 != 2 && i != 6 { block.call((i - 3.5) * 0.112, 0.665, 0.02, 0.055, 0.06, 0.18, "#1b1236"); } }
            block.call(0, 0.8, -0.09, 0.5, 0.04, 0.09, "#ffc83d"); for q in [-1, 1] { block.call(q * 0.115, 0.95, -0.09, 0.22, 0.28, 0.025, "#fff7e0"); for i in 0..3 { block.call(q * 0.115, 0.88 + i * 0.07, -0.074, 0.16, 0.012, 0.012, "#5a3550"); } }
            for i in 0..3 { can.call(-0.1 + i * 0.1, 0.09, 0.1, 0.05, 0.05, "#ffc83d"); }
        }
        3 => {
            // A telescope on three legs: a tube in two parts with gold rings, a lens, and a small finder on top
            can.call(0.02, 0.62, 0, 0.13, 0.14, "#ffc83d"); for a in [-1, 0, 1] { solid_block(#{ x: x + (0.02 + a * 0.19) * s, y: y + 0.29 * s, z: z + (if a == 0 { -0.16 } else { 0.1 }) * s, w: 0.08 * s, h: 0.64 * s, d: 0.07 * s, round: 0.02 * s, roll: -a * 31, color: "#8a5636" }); ball.call(0.02 + a * 0.36, 0.03, if a == 0 { -0.24 } else { 0.14 }, 0.1, 0.07, 0.1, "#3a3358"); }
            rod.call(0.06, 0.84, 0, 0.3, 0.74, "#4f8ff0", 52.0); rod.call(-0.32, 0.545, 0, 0.18, 0.3, "#3a62c0", 52.0); rod.call(-0.45, 0.445, 0, 0.23, 0.09, "#1b1236", 52.0);
            for q in [[-0.23, 0.33], [0.06, 0.32], [0.32, 0.38]] { rod.call(0.06 + q[0], 0.84 + q[0] * 0.78, 0, q[1], 0.09, "#ffc83d", 52.0); } rod.call(0.41, 1.115, 0, 0.29, 0.05, "#bff0ff", 52.0);
            rod.call(-0.1, 1.0, 0, 0.09, 0.36, "#ffe08a", 52.0); solid_star(#{ x: x + 0.1 * s, y: y + 0.87 * s, z: z + 0.17 * s, w: 0.17 * s, h: 0.17 * s, d: 0.05 * s, color: "#ffffff" });
        }
        4 => {
            // A fish tank: a frame around the water, pebbles, weeds that sway up, a castle, and two fish with fins
            block.call(0, 0.16, -0.1, 1.08, 0.3, 0.6, "#7a4a30"); for q in [-1, 1] { block.call(q * 0.25, 0.17, 0.2, 0.44, 0.2, 0.04, "#9a6444"); ball.call(q * 0.08, 0.17, 0.23, 0.06, 0.06, 0.06, "#ffc83d"); } block.call(0, 0.34, -0.1, 1.16, 0.08, 0.68, "#3a3358");
            block.call(0, 0.73, -0.1, 1.02, 0.7, 0.5, "#58c8f0"); block.call(0, 1.1, -0.1, 1.12, 0.09, 0.62, "#3a3358"); block.call(0, 0.98, 0.155, 1.0, 0.03, 0.02, "#dff8ff"); for q in [-1, 1] { block.call(q * 0.52, 0.73, 0.15, 0.06, 0.7, 0.06, "#3a3358"); }
            for i in 0..8 { ball.call((i - 3.5) * 0.125, 0.43, 0.16, 0.15, 0.11, 0.09, ["#ffd98a", "#ff9ec4", "#fff4d8"][i % 3]); } for i in 0..2 { for k in 0..4 { ball.call(0.33 + i * 0.12 + (k % 2) * 0.04, 0.5 + k * (0.1 - i * 0.02), 0.17, 0.07, 0.15, 0.06, ["#3fbf6a", "#6fe08a"][i]); } }
            block.call(-0.32, 0.53, 0.17, 0.2, 0.2, 0.08, "#c98be0"); for q in [-1, 0, 1] { block.call(-0.32 + q * 0.08, 0.65, 0.17, 0.05, 0.06, 0.08, "#c98be0"); } disc.call(-0.32, 0.5, 0.21, 0.09, 0.02, "#5a3a78");
            for i in 0..2 { let a = [-0.2, 0.18][i]; let b = [0.86, 0.76][i]; let c = ["#ff8a2a", "#ff5fa0"][i]; let q = [1, -1][i]; ball.call(a, b, 0.18, 0.25, 0.17, 0.09, c); ball.call(a, b, 0.19, 0.06, 0.16, 0.085, "#ffffff"); for k in [-1, 1] { solid_ball(#{ x: x + (a - q * 0.15) * s, y: y + (b + k * 0.045) * s, z: z + 0.18 * s, w: 0.14 * s, h: 0.07 * s, d: 0.05 * s, roll: q * k * 35, color: c }); } ball.call(a + q * 0.08, b + 0.02, 0.225, 0.045, 0.045, 0.02, "#1b1236"); ball.call(a, b + 0.09, 0.18, 0.12, 0.07, 0.04, c); }
        }
        _ => {
            // A plant in a striped pot on a saucer: wide leaves with a pale rib, and a flower with petals
            can.call(0, 0.03, 0, 0.62, 0.06, "#ffffff"); solid_can(#{ x: x, y: y + 0.23 * s, z: z, w: 0.42 * s, h: 0.38 * s, top: 1.35, color: "#e0704a" }); can.call(0, 0.42, 0, 0.64, 0.1, "#f08a5e"); can.call(0, 0.26, 0, 0.51, 0.06, "#ffe0a8"); can.call(0, 0.465, 0, 0.52, 0.03, "#4a2f3a");
            for i in 0..7 { let a = (i - 3) * 0.42; let far = 0.34 + (i % 2) * 0.1; let up = 0.5 + cos(a) * far; let c = if i % 2 == 0 { "#3fae5a" } else { "#62cf72" }; solid_ball(#{ x: x + sin(a) * far * s, y: y + up * s, z: z + (if i % 2 == 0 { -0.06 } else { 0.08 }) * s, w: 0.23 * s, h: 0.72 * s, d: 0.1 * s, roll: a.to_degrees(), color: c }); solid_ball(#{ x: x + sin(a) * far * s, y: y + up * s, z: z + (if i % 2 == 0 { -0.02 } else { 0.12 }) * s, w: 0.035 * s, h: 0.62 * s, d: 0.05 * s, roll: a.to_degrees(), color: "#c9f5b0" }); }
            can.call(0, 0.82, 0.14, 0.05, 0.6, "#3fae5a"); for i in 0..6 { let a = i * 1.047; ball.call(sin(a) * 0.12, 1.16 + cos(a) * 0.12, 0.17, 0.17, 0.17, 0.08, "#ff7fa8"); } ball.call(0, 1.16, 0.21, 0.13, 0.13, 0.08, "#ffd84a");
        }
    }
}
fn draw_front(look, land) {
    stand_box(0.0, 0.0, -2.2, 7.4, 9.0, 1.6, look.wall);
    for f in 0..5 { for c in 0..4 { let x = (c - 1.5) * 1.75; let y = 1.0 + f * 1.75; stand_box(x, y - 0.1, -1.38, 1.1, 1.3, 0.14, mix(look.wall, "#ffffff", 0.5)); let on = luck(f * 5 + c + land * 3) > 0.35; put_box(x, y + 0.55, -1.28, 0.86, 1.06, 0.06, if on { "#ffd97a" } else { "#3a2f6a" });
        // (A cross in each window, a sill with flowers, and curtains where somebody's in)
        put_box(x, y + 0.55, -1.24, 0.06, 1.06, 0.05, "#ffffff"); put_box(x, y + 0.68, -1.24, 0.86, 0.06, 0.05, "#ffffff"); put_box(x, y - 0.06, -1.18, 1.2, 0.12, 0.34, "#ffffff", 0.04);
        if on { for q in [-1, 1] { solid_block(#{ x: x + q * 0.33, y: y + 0.62, z: -1.23, w: 0.22, h: 0.9, d: 0.06, round: 0.03, color: look.roof }); } } else { put_box(x, y + 0.05, -1.1, 0.96, 0.16, 0.2, "#c9705a", 0.03); for q in 0..4 { put_ball(x + (q - 1.5) * 0.23, y + 0.19, -1.08, 0.22, ["#ff8fb8", "#ffe08a", "#ffffff"][(q + f) % 3]); } }
    } }
    draw_roof(look, land, 7.0, 9.0);
}

fn draw_guests() {
    let g = this.plan; let held = drag(); let moving = -1; let seen = hotel_at(); let k = seen[1];
    if held != () && this.won == 0 && (is_place(held.id, "g") || is_place(held.id, "r")) { moving = this.guest_of(held.id); }
    let small = min(1.32, min(room_high(g) * 0.66, room_wide(g) * 0.5));
    for i in 0..this.at.len() {
        let who = this.who(i); let r = this.at[i]; let size = if r >= 0 { small } else { 1.24 }; let p = this.wait_at(i); let feels = this.feels(i);
        if r >= 0 { let q = room_place(g, r); p = [q[0] - (if g.feats[r] >= 0 { room_wide(g) * 0.17 } else { 0.0 }), q[1] + 0.07, -0.55]; }
        let n = "" + this.setup + " " + i;
        let mood = if this.won > 0 { "joy" } else if feels == 2 { "angry" } else if r >= 0 && feels == 1 { who.settled } else { who.mood };
        if moving == i { p = [p[0] + held.dx * 10.0 / k, p[1] + 0.3 - held.dy * 10.0 / 0.9135 / k, 2.2]; mood = "surprised"; for a in ["x", "y", "z"] { glide_from(a + n, p[["x", "y", "z"].index_of(a)]); } }
        let x = glide("x" + n, p[0] * 1.0); let y = glide("y" + n, p[1] * 1.0); let z = glide("z" + n, p[2] * 1.0);
        let hop = if this.won > 0 { abs(wave(3.0 + i * 0.2, i)) * 0.16 } else if this.chosen == i && moving != i { abs(wave(2.4, 0)) * 0.12 } else { 0.0 };
        let map = #{ name: "guest " + n, x: x, y: y + hop, z: z, size: glide("s" + n, size), color: who.color, mood: mood, wears: who.wears, eyes: who.eyes ?? "round", clear: who.clear ?? 0.6 };
        if who.glow != () { map.glow = who.glow; }
        if who.marks != () { map.marks = who.marks; map.mark = who.mark; }
        solid_goo(map);
        if this.chosen == i { solid_can(#{ x: x, y: y + 0.02, z: z, w: size * 1.15, h: 0.05, color: "#ffe066", look: "glow" }); }
        if r >= 0 && moving != i { this.live(who.does, seen, i, x, y, z, size); }
    }
}
// What each guest gets up to in its room, once it's in
fn live(does, seen, i, x, y, z, s) {
    let k = seen[1]; let t = this.time * 0.6 + i * 0.37;
    for n in 0..3 {
        let u = (t + n * 0.333) % 1.0; let side = ((n % 2) * 2 - 1) * (0.35 + 0.1 * n) * s; let up = y + s * (0.7 + u * 0.75); let fade_by = 1.0 - u;
        let p = seen_at(seen, x + side + sin(u * 6.0 + n) * 0.08, up, z + 0.3); let d = (0.034 * fade_by + 0.008) * k;
        switch does {
            "snow" => { let q = seen_at(seen, x + side * 1.3, y + s * (1.5 - u * 1.4), z + 0.3); plain_sign("flower", q.x - 0.012 * k, q.y - 0.012 * k, 0.024 * k, 0.024 * k, "#e8faff", t * 90.0); }
            "spark" => plain_oval(p.x - d / 3.0, p.y - d / 3.0, d * 0.66, d * 0.66, ["#ffb52e", "#ff6a2a", "#ffe066"][n]),
            "notes" => { plain_oval(p.x - 0.01 * k, p.y, 0.018 * k, 0.014 * k, "#fff2a8"); line(p.x + 0.007 * k, p.y + 0.006 * k, p.x + 0.007 * k, p.y - 0.026 * k, 0.004 * k, "#fff2a8"); }
            "zzz" => text("z", p.x + 0.02 * k, p.y, (0.018 + u * 0.03) * k, fade("#e6dcff", fade_by)),
            "hearts" => sign("heart", p.x - d / 2.0, p.y - d / 2.0, d, d, "#ff6fa0"),
            "leaves" => plain_sign("leaf", p.x - d / 2.0, p.y - d / 2.0, d, d, "#9fe66a", u * 200.0),
            "bubbles" => ring(p.x - d / 2.0, p.y - d / 2.0, d, d, 0.004 * k, "#c8f6ff"),
            "stars" => plain_sign("star", p.x - d / 2.0, p.y - d / 2.0, d, d, "#ffe066", u * 120.0),
            _ => plain_sign("cloud", p.x - d / 2.0, p.y - d / 2.0, d * 1.2, d, fade("#8f6fc0", fade_by))
        }
    }
}

// Room numbers, marks, what a hint points at, and those who aren't happy
fn draw_marks() {
    let g = this.plan; let playing = this.trek.screen == "play" && this.won == 0; let at = hotel_at(); let z = at[1];
    for r in 0..g.feats.len() {
        let b = this.room_box_at(at, r);
        if g.feats[r] == -2 { continue; }
        rect(b.x + 0.008 * z, b.y + 0.01 * z, 0.052 * z, 0.042 * z, 0.014 * z, "#1b1236c0"); text("" + (r + 1), b.x + 0.034 * z, b.y + 0.032 * z, 0.034 * z, "#ffe9b0");
        if !playing { continue; }
        let k = 0;
        for i in 0..this.at.len() { if this.at[i] < 0 && (this.marks[i] & (1 << r)) != 0 { let q = 0.05 * z; goo(#{ name: "mark" + i + " " + r, x: b.x + (0.066 + (k % 4) * 0.046) * z, y: b.y + (0.008 + (k / 4) * 0.045) * z, size: q, color: this.who(i).color, eyes: this.who(i).eyes ?? "round", loose: 0 }); k += 1; } }
        let i = this.guest_in(r);
        if i >= 0 && this.feels(i) == 2 { sign("cross", b.x + b.w - 0.056 * z, b.y + 0.01 * z, 0.046 * z, 0.046 * z, "bad"); } else if i >= 0 && this.feels(i) == 1 { sign("heart", b.x + b.w - 0.054 * z, b.y + 0.012 * z, 0.042 * z, 0.042 * z, "#ff6fa0"); }
        if this.tip != () && this.tip.room == r { let w = (0.012 + 0.004 * wave(2.0, 0)) * z; frame(b.x, b.y, b.w, b.h, 0.02, w, if this.tip.wrong { "bad" } else { "star" }); }
        else if this.chosen >= 0 && i < 0 { frame(b.x + 0.004, b.y + 0.004, b.w - 0.008, b.h - 0.008, 0.018, 0.005, "#ffffff70"); }
    }
}

fn draw_words() {
    let g = this.plan; let used = this.moves + this.hints; let b = beside(); if b > 0.0 { this.draw_side(side_at(b), used); return; }
    draw_map_button(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 });
    badge(this.trek_name(), 0.17, 0.03, 0.3); badge("Moves " + used, 0.485, 0.03, 0.24);
    star_badge(this.stars_now(), 0.74, 0.03, 0.23);
    if this.won > 0 { hint("Good night, everybody!", 1.3); return; }
    draw_riddle_row(this.row(), #{ hint: "good", maybe: if this.pencil { paint("button") } else { paint("shade") } }, if this.tip != () { "hint" } else { "" });
    let b = spot_named(this.row(), "maybe"); goo(#{ name: "maybe", x: b.x + b.w / 2.0 - 0.033, y: b.y + 0.014, size: 0.066, color: "star", mood: "worried", loose: 0.4 });
    // What the chosen guest wants, or the hint's reasons
    let y = 1.175;
    if this.chosen < 0 { hint(this.what_to_do(), 1.3); return; }
    let who = this.who(this.chosen); let lines = this.lines_now();
    rect(0.03, y, 0.94, 0.245, 0.04, paint("shade")); rect(0.038, y + 0.008, 0.924, 0.229, 0.034, paint("panel"));
    let step = min(0.056, 0.155 / lines.len());
    text_left(who.name + this.title_end(), 0.07, y + 0.046, 0.046, mix(who.color, "#1b1236", 0.6));
    for i in 0..lines.len() {
        let l = lines[i]; let at = y + 0.097 + i * step; let s = l[0] % 3; let own = l[0] < 3;
        if s == 1 { sign("check", 0.062, at - 0.017, 0.034, 0.034, "good"); } else if s == 2 { sign("cross", 0.062, at - 0.017, 0.034, 0.034, "bad"); } else { plain_oval(0.07, at - 0.009, 0.018, 0.018, if own { who.color } else { "#b8b0d0" }); }
        text_left(l[1], 0.108, at, fits(l[1], 0.83, min(0.042, step * 0.84)), if own { "ink" } else { "#6d6286" });
    }
}
fn what_to_do() { if this.says_time > 0.0 { this.says } else if this.at.contains(-1) { "Tap a guest to hear its wishes" } else if this.moves == 0 { "The keys are mixed up. Who has the wrong room?" } else { "Tap a guest to see what's wrong" } }
fn title_end() { if this.tip == () { "" } else if this.tip.wrong { " can't stay here" } else { " goes in room " + (this.tip.room + 1) } }
// What's said about whoever is chosen, up to five lines, each with how it stands (3 more when it's somebody else's wish)
fn lines_now() {
    let g = this.plan; let lines = [];
    if this.tip != () { for l in this.tip.lines { lines.push([if this.tip.wrong { 2 } else { 1 }, l]); } }
    else {
        for clue in g.clues { if clue[1] == this.chosen { lines.push([this.stands(clue), this.wish(clue)]); } }
        for clue in g.clues { if !is_own(clue[0]) && clue[2] == this.chosen { lines.push([this.stands(clue) + 3, this.who(clue[1]).name + " " + this.wish(clue)]); } }
        if lines.len() == 0 { lines.push([3, "is happy anywhere"]); }
    }
    if lines.len() > 5 { lines.truncate(5); }
    lines
}
// All of that beside the hotel, on a phone held sideways: [left, times as wide]
fn draw_side(a, used) {
    let k = a[1]; let l = a[0] + 0.03 * k; let w = 0.94 * k; let mid = l + w / 2.0;
    draw_map_button(map_spot());
    let x = l + 0.225; let room = (w - 0.265) / 3.1;
    rect(x, 0.055, room * 1.15, 0.135, 0.066, paint("shade")); text(this.trek_name(), x + room * 0.575, 0.125, fits(this.trek_name(), room * 1.15 - 0.06, 0.076), paint("light")); x += room * 1.15 + 0.02;
    rect(x, 0.055, room * 0.95, 0.135, 0.066, paint("shade")); text("Moves " + used, x + room * 0.475, 0.125, fits("Moves " + used, room * 0.95 - 0.06, 0.076), paint("light")); x += room * 0.95 + 0.02;
    rect(x, 0.055, room, 0.135, 0.066, paint("shade")); let stars = this.stars_now(); let step = (room - 0.04) / 3.0; let size = min(step * 0.92, 0.108);
    for i in 0..3 { sign("star", x + 0.02 + step * (i + 0.5) - size / 2.0, 0.122 - size / 2.0, size, size, if i < stars { paint("star") } else { fade(paint("light"), 0.22) }); }
    if this.won > 0 { side_hint("Good night, everybody!", mid, w); return; }
    for s in this.row() {
        if this.tip != () && s.id == "hint" { let by = 0.01 + 0.008 * wave(1.2, 0); rect(s.x - by, s.y - by, s.w + by * 2.0, s.h + by * 2.0, 0.072, paint("star")); }
        rect(s.x, s.y, s.w, s.h, 0.065, if s.id == "hint" { "good" } else if s.id == "maybe" && this.pencil { paint("button") } else { paint("shade") });
        let ink = if s.off { fade(paint("light"), 0.35) } else { paint("light") }; let y = s.y + s.h / 2.0;
        // (Its sign before its word)
        let size = fits(s.says, s.w - 0.15, 0.068); let from = s.x + s.w / 2.0 - (s.says.len() * size * 0.62 + 0.1) / 2.0;
        if s.id == "maybe" { goo(#{ name: "maybe", x: from - 0.008, y: y - 0.047, size: 0.088, color: "star", mood: "worried", loose: 0.4 }); } else { riddle_sign(s.id, from + 0.037, y, ink); }
        text(s.says, from + 0.1 + s.says.len() * size * 0.31, y + 0.003, size, ink);
    }
    if this.chosen < 0 { side_hint(this.what_to_do(), mid, w); return; }
    // Whoever is chosen, large, and what it wants
    let who = this.who(this.chosen); let lines = this.lines_now(); let n = lines.len(); let step = 0.115; let high = 0.36 + n * step; let y = 0.79 - high / 2.0;
    rect(l, y, w, high, 0.065, paint("shade")); rect(l + 0.012, y + 0.012, w - 0.024, high - 0.024, 0.054, paint("panel"));
    let look = #{ name: "chosen " + this.plan.cast[this.chosen], x: l + 0.06, y: y + 0.085, size: 0.2, color: who.color, eyes: who.eyes ?? "round", loose: 0.5, mood: if this.feels(this.chosen) == 2 { "angry" } else { "happy" } };
    goo_wearing(look, who.wears ?? []);
    let title = who.name + this.title_end(); text_left(title, l + 0.31, y + 0.2, fits(title, w - 0.36, 0.092), mix(who.color, "#1b1236", 0.6));
    let size = 0.074; for line in lines { size = fits(line[1], w - 0.2, size); }
    for i in 0..n {
        let line = lines[i]; let at = y + 0.375 + i * step; let s = line[0] % 3; let own = line[0] < 3;
        if s == 1 { sign("check", l + 0.05, at - 0.033, 0.066, 0.066, "good"); } else if s == 2 { sign("cross", l + 0.05, at - 0.033, 0.066, 0.066, "bad"); } else { plain_oval(l + 0.066, at - 0.017, 0.034, 0.034, if own { who.color } else { "#b8b0d0" }); }
        text_left(line[1], l + 0.145, at, size, if own { "ink" } else { "#6d6286" });
    }
}
fn side_hint(words, x, w) { let size = fits(words, w - 0.12, 0.074); let wide = min(words.len() * size * 0.54 + 0.12, w); rect(x - wide / 2.0, 0.715, wide, 0.15, 0.072, paint("shade")); text(words, x, 0.792, size, paint("light")); }
